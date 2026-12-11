// [Alien pure view (rust) | 157 fns, 0 structs | 0 effectful]
fn cons<A, B, A0: Into<A>, B0: Into<B>>(a: A0, b: B0) -> (A, B) { (a.into(), b.into()) }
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
fn al_mod(a: i64, b: i64) -> i64 { let m = a % b; if m != 0 && ((m < 0) != (b < 0)) { m + b } else { m } } // floored
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

/// Lookup integer key `k` in peephole alist `al`, returning its cdr or nil.
pub fn xa_be_x64_peep_al_get(k: Val, al: Val) -> Val {
    if al.is_none() {
        None
    } else if (head(head(al)) == k) {
        tail(head(al))
    } else {
        xa_be_x64_peep_al_get(k, tail(al))
    }
}

/// Return true if GPR `r` appears as destination or source in register-copy alist `al`.
pub fn xa_be_x64_peep_al_has_copy_p(r: Val, al: Val) -> Val {
    if al.is_none() {
        None
    } else if ((head(head(al)) == r) || (tail(head(al)) == r)) {
        true
    } else {
        xa_be_x64_peep_al_has_copy_p(r, tail(al))
    }
}

/// Tail-recursively filter register-copy cache entries involving GPR `r`.
pub fn xa_be_x64_peep_al_del_copy_loop(r: Val, al: Val, acc: Val) -> Val {
    if al.is_none() {
        acc
    } else {
        let p = head(al);
        xa_be_x64_peep_al_del_copy_loop(r, tail(al), (if ((head(p) == r) || (tail(p) == r)) { acc } else { cons(p, acc) }))
    }
}

/// Remove all register-copy cache entries involving GPR `r` (zero-alloc when absent).
pub fn xa_be_x64_peep_al_del_copy(r: Val, al: Val, acc: Val) -> Val {
    if (acc.is_none() && (!(al_truthy(&(xa_be_x64_peep_al_has_copy_p(r, al)))))) {
        al
    } else {
        xa_be_x64_peep_al_del_copy_loop(r, al, acc)
    }
}

/// Return true if GPR `r` appears as result or input in cached `and`-mask alist `al`.
pub fn xa_be_x64_peep_al_has_and_p(r: Val, al: Val) -> Val {
    if al.is_none() {
        None
    } else if ((head(head(al)) == r) || (head(tail(head(al))) == r)) {
        true
    } else {
        xa_be_x64_peep_al_has_and_p(r, tail(al))
    }
}

/// Tail-recursively filter cached `and`-mask facts involving GPR `r`.
pub fn xa_be_x64_peep_al_del_and_loop(r: Val, al: Val, acc: Val) -> Val {
    if al.is_none() {
        acc
    } else {
        let p = head(al);
        xa_be_x64_peep_al_del_and_loop(r, tail(al), (if ((head(p) == r) || (head(tail(p)) == r)) { acc } else { cons(p, acc) }))
    }
}

/// Remove all cached `and`-mask facts involving GPR `r` (zero-alloc when absent).
pub fn xa_be_x64_peep_al_del_and(r: Val, al: Val, acc: Val) -> Val {
    if (acc.is_none() && (!(al_truthy(&(xa_be_x64_peep_al_has_and_p(r, al)))))) {
        al
    } else {
        xa_be_x64_peep_al_del_and_loop(r, al, acc)
    }
}

/// Return true if any stack-slot cache entry currently maps to GPR `r`.
pub fn xa_be_x64_peep_al_has_slot_reg_p(r: Val, al: Val) -> Val {
    if al.is_none() {
        None
    } else if (tail(head(al)) == r) {
        true
    } else {
        xa_be_x64_peep_al_has_slot_reg_p(r, tail(al))
    }
}

/// Tail-recursively filter stack-slot cache entries whose cached value resides in GPR `r`.
pub fn xa_be_x64_peep_al_del_slot_reg_loop(r: Val, al: Val, acc: Val) -> Val {
    if al.is_none() {
        acc
    } else {
        let p = head(al);
        xa_be_x64_peep_al_del_slot_reg_loop(r, tail(al), (if (tail(p) == r) { acc } else { cons(p, acc) }))
    }
}

/// Find another live GPR aliased to `r` in copy alist `cm`, or -1.
// local
fn xa_be_x64_peep_copy_peer(r: Val, cm: Val) -> Val {
    if cm.is_none() {
        -1
    } else if (head(head(cm)) == r) {
        tail(head(cm))
    } else if (tail(head(cm)) == r) {
        head(head(cm))
    } else {
        xa_be_x64_peep_copy_peer(r, tail(cm))
    }
}

/// Rewrite stack-slot entries cached in `r` to peer GPR `p`.
// local
fn xa_be_x64_peep_al_xfer_slot_loop(r: Val, p: Val, al: Val, acc: Val) -> Val {
    if al.is_none() {
        acc
    } else {
        let e = head(al);
        xa_be_x64_peep_al_xfer_slot_loop(r, p, tail(al), cons((if (tail(e) == r) { cons(head(e), p) } else { e }), acc))
    }
}

/// Transfer stack-slot entries cached in `r` to a live copy peer in `cm`, else drop them (zero-alloc when absent).
// local
fn xa_be_x64_peep_al_xfer_slot_reg(r: Val, cm: Val, sm: Val) -> Val {
    if (sm.is_none() || (!(al_truthy(&(xa_be_x64_peep_al_has_slot_reg_p(r, sm)))))) {
        sm
    } else {
        let p = (if cm.is_none() { -1 } else { xa_be_x64_peep_copy_peer(r, cm) });
        if ((p >= 0) && (!(p == 4)) && (!(p == 5))) {
            xa_be_x64_peep_al_xfer_slot_loop(r, p, sm, None)
        } else {
            xa_be_x64_peep_al_del_slot_reg_loop(r, sm, None)
        }
    }
}

/// Invalidate stack-slot cache entries whose cached value resides in GPR `r` (zero-alloc when absent).
pub fn xa_be_x64_peep_al_del_slot_reg(r: Val, al: Val, acc: Val) -> Val {
    if (acc.is_none() && (!(al_truthy(&(xa_be_x64_peep_al_has_slot_reg_p(r, al)))))) {
        al
    } else {
        xa_be_x64_peep_al_del_slot_reg_loop(r, al, acc)
    }
}

/// Return true if frame offset `off` is present in stack-slot cache `al`.
pub fn xa_be_x64_peep_al_has_slot_off_p(off: Val, al: Val) -> Val {
    if al.is_none() {
        None
    } else if (head(head(al)) == off) {
        true
    } else {
        xa_be_x64_peep_al_has_slot_off_p(off, tail(al))
    }
}

/// Tail-recursively filter the stack-slot cache entry for frame offset `off`.
pub fn xa_be_x64_peep_al_del_slot_off_loop(off: Val, al: Val, acc: Val) -> Val {
    if al.is_none() {
        acc
    } else {
        let p = head(al);
        xa_be_x64_peep_al_del_slot_off_loop(off, tail(al), (if (head(p) == off) { acc } else { cons(p, acc) }))
    }
}

/// Invalidate the stack-slot cache entry for frame offset `off` (zero-alloc when absent).
pub fn xa_be_x64_peep_al_del_slot_off(off: Val, al: Val, acc: Val) -> Val {
    if (acc.is_none() && (!(al_truthy(&(xa_be_x64_peep_al_has_slot_off_p(off, al)))))) {
        al
    } else {
        xa_be_x64_peep_al_del_slot_off_loop(off, al, acc)
    }
}

/// Invalidate cached stack-slot entries whose `[k, k+w)` byte range overlaps `[off, off+w)`.
pub fn xa_be_x64_peep_al_del_slot_overlap(off: Val, w: Val, al: Val, acc: Val) -> Val {
    if al.is_none() {
        acc
    } else {
        let p = head(al);
        let k = head(p);
        if ((al_wrap((k + w)) > off) && (k < al_wrap((off + w)))) {
            xa_be_x64_peep_al_del_slot_overlap(off, w, tail(al), acc)
        } else {
            xa_be_x64_peep_al_del_slot_overlap(off, w, tail(al), cons(p, acc))
        }
    }
}

/// Drops leading local labels that no jump references (fallthrough-only block entries) from an IR suffix
/// (`ref-m` is the `(referenced-labels . flag-users)` pair of `xa-be-x64-peep-label-info`).
pub fn xa_be_x64_peep_skip_unref_lbls(xs: Val, ref_m: Val) -> Val {
    if (pairp(xs) &&
        (head(head(xs)) == 0) &&
        al_truthy(&(xa_be_x64_peep_local_lbl_p(nth(1, head(xs))))) &&
        (!(head(ref_m).contains_key(nth(1, head(xs)))))) {
        xa_be_x64_peep_skip_unref_lbls(tail(xs), ref_m)
    } else {
        xs
    }
}

/// Return true if `lbl` is a function-local label (numeric ID or `.L`-prefixed string).
pub fn xa_be_x64_peep_local_lbl_p(lbl: Val) -> Val {
    (
        numberp(lbl) ||
        (stringp(lbl) && ((lbl.len() >= 2) && ((al_at(lbl, 0) == 46) && (al_at(lbl, 1) == 76))))
    )
}

/// Record a predecessor fact once. Any disagreement (including an unknown input) is absorbing.
// local
fn xa_be_x64_peep_note_pred(m: Val, lbl: Val, fact: Val) -> Val {
    let old = m.get(lbl);
    if al_eq(old, sym("bad")) {
        m
    } else if old.is_none() {
        map_put(m, lbl, fact)
    } else if (old == fact) {
        m
    } else {
        map_put(m, lbl, sym("bad"))
    }
}

/// A single predecessor can supply either a slot store or a register copy, never both.
// local
fn xa_be_x64_peep_pred_fact(ins: Val) -> Val {
    if ins.is_none() {
        sym("bad")
    } else if ((head(ins) == 3) && (head(tail(ins)) == 5) && (nth(2, ins) < 0) && (!(nth(3, ins) == 5))) {
        cons(sym("slot"), cons(nth(2, ins), nth(3, ins)))
    } else if (head(ins) == 1) {
        let d = head(tail(ins));
        let src = nth(2, ins);
        if ((d == src) || (d == 4) || (d == 5) || (src == 4) || (src == 5)) {
            sym("bad")
        } else {
            cons(sym("copy"), cons(d, src))
        }
    } else {
        sym("bad")
    }
}

/// Collect refs, flags, back edges, and a uniform predecessor fact for each local target.
/// A target with mixed or unknown inputs gets no fact, just as with separate store/copy tables.
/// The labels already passed live in a bit table over the span of the fixnum labels `xs` defines when `seen` starts
/// empty and the span is at most 65536 (`xa-be-x64-peep-label-info-bs`), else in the `seen` map.
pub fn xa_be_x64_peep_label_info_r2(xs: Val, ref_m: Val, flag_m: Val, seen: Val, back_m: Val, pred_m: Val, prev_ins: Val) -> Val {
    let rg = (if (seen.len() == 0) { xa_be_x64_peep_def_lbl_span(xs, 0, 0, None) } else { None });
    if (rg.is_none() || (al_wrap((tail(rg) - head(rg))) > 65535)) {
        xa_be_x64_peep_label_info_m(xs, ref_m, flag_m, seen, back_m, pred_m, prev_ins)
    } else {
        xa_be_x64_peep_label_info_bs(xs, ref_m, flag_m, vec![0; (al_wrap((al_wrap((tail(rg) - head(rg))) + 1))) as usize], head(rg), tail(rg), seen, back_m, pred_m, prev_ins)
    }
}

/// `(lo . hi)` of the fixnum labels that label instructions of `xs` define, or nil when there are none.
pub fn xa_be_x64_peep_def_lbl_span(xs: Val, lo: Val, hi: Val, found: Val) -> Val {
    if xs.is_none() {
        if al_truthy(&(found)) {
            cons(lo, hi)
        } else {
            None
        }
    } else {
        let ins = head(xs);
        if ((head(ins) == 0) && numberp(head(tail(ins)))) {
            let l = head(tail(ins));
            if al_truthy(&(found)) {
                xa_be_x64_peep_def_lbl_span(tail(xs), (if (l < lo) { l } else { lo }), (if (l > hi) { l } else { hi }), true)
            } else {
                xa_be_x64_peep_def_lbl_span(tail(xs), l, l, true)
            }
        } else {
            xa_be_x64_peep_def_lbl_span(tail(xs), lo, hi, found)
        }
    }
}

/// xa-be-x64-peep-label-info-m with the passed fixnum labels `lo..hi` marked in slot `l - lo` of `sb`, filled in place
/// (other labels go to the `seen` map).
// local
// !unique: sb: !i64-vec
fn xa_be_x64_peep_label_info_bs(xs: Val, ref_m: Val, flag_m: Val, sb: Vec<i64>, lo: i64, hi: i64, seen: Val, back_m: Val, pred_m: Val, prev_ins: Val) -> Val {
    if xs.is_none() {
        vec![ref_m, flag_m, back_m, pred_m]
    } else {
        let ins = head(xs);
        let rest = tail(xs);
        let op = head(ins);
        match op {
            0 => {
                let l = head(tail(ins));
                let in_p = (numberp(l) && ((l >= lo) && (l <= hi)));
                xa_be_x64_peep_label_info_bs(rest, ref_m, if al_truthy(&(xa_be_x64_peep_flags_dead_next_p(rest, None, 8))) {
                    map_put(flag_m, l, true)
                } else {
                    flag_m
                }, (if al_truthy(&(in_p)) { i64_vec_set(sb, al_wrap((l - lo)), 1) } else { sb }), lo, hi, (if al_truthy(&(in_p)) { seen } else { map_put(seen, l, true) }), back_m, pred_m, None)
            }
            51 | 191 => {
                xa_be_x64_peep_label_info_bs(rest, ref_m, flag_m, sb, lo, hi, seen, back_m, pred_m, prev_ins)
            }
            5 | 6 | 7 | 8 => {
                let jcc = (op <= 6);
                let l = (if al_truthy(&(jcc)) { nth(2, ins) } else { head(tail(ins)) });
                let pred1 = if al_truthy(&(xa_be_x64_peep_local_lbl_p(l))) {
                    xa_be_x64_peep_note_pred(pred_m, l, (if al_truthy(&(jcc)) { sym("bad") } else { xa_be_x64_peep_pred_fact(prev_ins) }))
                } else {
                    pred_m
                };
                let seen_p = if (numberp(l) && (l >= lo) && (l <= hi)) {
                    (al_vec_ref(sb, al_wrap((l - lo))) == 1)
                } else {
                    seen.contains_key(l)
                };
                xa_be_x64_peep_label_info_bs(rest, (if ref_m.contains_key(l) { ref_m } else { map_put(ref_m, l, true) }), flag_m, sb, lo, hi, seen, (if al_truthy(&(seen_p)) { map_put(back_m, l, true) } else { back_m }), pred1, None)
            }
            15 | 16 | 17 | 47 => {
                let l = (if (op <= 16) { nth(2, ins) } else { head(tail(ins)) });
                let pred1 = if al_truthy(&(xa_be_x64_peep_local_lbl_p(l))) {
                    xa_be_x64_peep_note_pred(pred_m, l, sym("bad"))
                } else {
                    pred_m
                };
                xa_be_x64_peep_label_info_bs(rest, (if ref_m.contains_key(l) { ref_m } else { map_put(ref_m, l, true) }), flag_m, sb, lo, hi, seen, map_put(back_m, l, true), pred1, None)
            }
            _ => {
                xa_be_x64_peep_label_info_bs(rest, ref_m, flag_m, sb, lo, hi, seen, back_m, pred_m, ins)
            }
        }
    }
}

/// xa-be-x64-peep-label-info-r2 with every passed label in the `seen` map.
// local
fn xa_be_x64_peep_label_info_m(xs: Val, ref_m: Val, flag_m: Val, seen: Val, back_m: Val, pred_m: Val, prev_ins: Val) -> Val {
    if xs.is_none() {
        vec![ref_m, flag_m, back_m, pred_m]
    } else {
        let ins = head(xs);
        let rest = tail(xs);
        let op = head(ins);
        match op {
            0 => {
                let l = head(tail(ins));
                xa_be_x64_peep_label_info_m(rest, ref_m, if al_truthy(&(xa_be_x64_peep_flags_dead_next_p(rest, None, 8))) {
                    map_put(flag_m, l, true)
                } else {
                    flag_m
                }, map_put(seen, l, true), back_m, pred_m, None)
            }
            51 | 191 => {
                xa_be_x64_peep_label_info_m(rest, ref_m, flag_m, seen, back_m, pred_m, prev_ins)
            }
            5 | 6 | 7 | 8 => {
                let jcc = (op <= 6);
                let l = (if al_truthy(&(jcc)) { nth(2, ins) } else { head(tail(ins)) });
                let pred1 = if al_truthy(&(xa_be_x64_peep_local_lbl_p(l))) {
                    xa_be_x64_peep_note_pred(pred_m, l, (if al_truthy(&(jcc)) { sym("bad") } else { xa_be_x64_peep_pred_fact(prev_ins) }))
                } else {
                    pred_m
                };
                xa_be_x64_peep_label_info_m(rest, (if ref_m.contains_key(l) { ref_m } else { map_put(ref_m, l, true) }), flag_m, seen, (if seen.contains_key(l) { map_put(back_m, l, true) } else { back_m }), pred1, None)
            }
            15 | 16 | 17 | 47 => {
                let l = (if (op <= 16) { nth(2, ins) } else { head(tail(ins)) });
                let pred1 = if al_truthy(&(xa_be_x64_peep_local_lbl_p(l))) {
                    xa_be_x64_peep_note_pred(pred_m, l, sym("bad"))
                } else {
                    pred_m
                };
                xa_be_x64_peep_label_info_m(rest, (if ref_m.contains_key(l) { ref_m } else { map_put(ref_m, l, true) }), flag_m, seen, map_put(back_m, l, true), pred1, None)
            }
            _ => {
                xa_be_x64_peep_label_info_m(rest, ref_m, flag_m, seen, back_m, pred_m, ins)
            }
        }
    }
}

/// Single-pass IR label scan collecting referenced labels, flag-discarding label entries, and backward/indirect
/// targets (`back-m`), returning `(list ref-m flag-m back-m)` so forward-only labels can safely intersect `copy-m`.
pub fn xa_be_x64_peep_label_info_ex(xs: Val, ref_m: Val, flag_m: Val, seen: Val, back_m: Val) -> Val {
    let r = xa_be_x64_peep_label_info_r2(xs, ref_m, flag_m, seen, back_m, HashMap::new(), None);
    vec![nth(0, r), nth(1, r), nth(2, r)]
}

/// Collect referenced labels and independently prove which label entries discard incoming flags.
pub fn xa_be_x64_peep_label_info(xs: Val, ref_m: Val, flag_m: Val) -> Val {
    let r = xa_be_x64_peep_label_info_ex(xs, ref_m, flag_m, HashMap::new(), HashMap::new());
    cons(nth(0, r), nth(1, r))
}

/// Follow copy-m chains (max 4 hops) to find the canonical GPR holding the same value as r.
pub fn xa_be_x64_peep_copy_root(r: Val, copy_m: Val, fuel: Val) -> Val {
    if (copy_m.is_none() || (fuel <= 0)) {
        r
    } else {
        let hit = xa_be_x64_peep_al_get(r, copy_m);
        if hit.is_none() {
            r
        } else {
            xa_be_x64_peep_copy_root(hit, copy_m, al_wrap((fuel - 1)))
        }
    }
}

/// Substitute READ-ONLY GPR source operands of `ins` using `copy-m` so redundant copies become dead.
/// Never substitutes into destination/RMW operands, never places rsp/r12 in a SIB index, never substitutes rbp
/// (copy-m excludes rsp/rbp), and never rewrites `mov-ripr` to source r11 (far JIT invariant).
pub fn xa_be_x64_peep_subst_ins(ins: Val, copy_m: Val) -> Val {
    if copy_m.is_none() {
        ins
    } else {
        let op = head(ins);
        match op {
            1 => {
                let d = nth(1, ins);
                let s = nth(2, ins);
                let s1 = xa_be_x64_peep_copy_root(s, copy_m, 4);
                if (s1 == s) {
                    ins
                } else {
                    vec![1, d, s1]
                }
            }
            10 | 13 => {
                let r = nth(1, ins);
                let r1 = xa_be_x64_peep_copy_root(r, copy_m, 4);
                if (r1 == r) {
                    ins
                } else {
                    vec![op, r1, nth(2, ins)]
                }
            }
            22 | 28 => {
                let a = nth(1, ins);
                let b = nth(2, ins);
                let a1 = xa_be_x64_peep_copy_root(a, copy_m, 4);
                let b1 = xa_be_x64_peep_copy_root(b, copy_m, 4);
                if ((a1 == a) && (b1 == b)) {
                    ins
                } else {
                    vec![op, a1, b1]
                }
            }
            2 | 14 | 38 | 135 | 143 | 245 => {
                let b = nth(2, ins);
                let b1 = (if (b == 5) { 5 } else { xa_be_x64_peep_copy_root(b, copy_m, 4) });
                if (b1 == b) {
                    ins
                } else {
                    vec![op, nth(1, ins), b1, nth(3, ins)]
                }
            }
            3 | 39 | 136 | 144 => {
                let b = nth(1, ins);
                let v = nth(3, ins);
                let b1 = (if (b == 5) { 5 } else { xa_be_x64_peep_copy_root(b, copy_m, 4) });
                let v1 = xa_be_x64_peep_copy_root(v, copy_m, 4);
                if ((b1 == b) && (v1 == v)) {
                    ins
                } else {
                    vec![op, b1, nth(2, ins), v1]
                }
            }
            148 => {
                let b = nth(2, ins);
                let idx = nth(3, ins);
                let b1 = (if (b == 5) { 5 } else { xa_be_x64_peep_copy_root(b, copy_m, 4) });
                let i0 = xa_be_x64_peep_copy_root(idx, copy_m, 4);
                let i1 = (if ((i0 & 7) == 4) { idx } else { i0 });
                if ((b1 == b) && (i1 == idx)) {
                    ins
                } else {
                    vec![148, nth(1, ins), b1, i1, nth(4, ins), nth(5, ins)]
                }
            }
            40 | 42 | 44 | 187 | 120 | 246 | 247 => {
                let b = nth(2, ins);
                let idx = nth(3, ins);
                let b1 = (if (b == 5) { 5 } else { xa_be_x64_peep_copy_root(b, copy_m, 4) });
                let i0 = xa_be_x64_peep_copy_root(idx, copy_m, 4);
                let i1 = (if ((i0 & 7) == 4) { idx } else { i0 });
                if ((b1 == b) && (i1 == idx)) {
                    ins
                } else {
                    let t4 = tail(tail(tail(tail(ins))));
                    if pairp(t4) {
                        vec![op, nth(1, ins), b1, i1, head(t4)]
                    } else {
                        vec![op, nth(1, ins), b1, i1]
                    }
                }
            }
            41 | 43 | 45 | 188 | 248 => {
                let b = nth(1, ins);
                let idx = nth(2, ins);
                let v = nth(3, ins);
                let b1 = (if (b == 5) { 5 } else { xa_be_x64_peep_copy_root(b, copy_m, 4) });
                let i0 = xa_be_x64_peep_copy_root(idx, copy_m, 4);
                let i1 = (if ((i0 & 7) == 4) { idx } else { i0 });
                let v1 = xa_be_x64_peep_copy_root(v, copy_m, 4);
                if ((b1 == b) && (i1 == idx) && (v1 == v)) {
                    ins
                } else {
                    let t4 = tail(tail(tail(tail(ins))));
                    if pairp(t4) {
                        vec![op, b1, i1, v1, head(t4)]
                    } else {
                        vec![op, b1, i1, v1]
                    }
                }
            }
            23 | 24 | 25 | 26 | 27 | 37 | 56 | 69 | 78 | 189 | 79 | 92 | 139 => {
                let d = nth(1, ins);
                let s = nth(2, ins);
                if ((op == 27) && (d == s)) {
                    ins
                } else {
                    let s1 = xa_be_x64_peep_copy_root(s, copy_m, 4);
                    if (s1 == s) {
                        ins
                    } else {
                        vec![op, d, s1]
                    }
                }
            }
            77 => {
                let s = nth(2, ins);
                let s1 = xa_be_x64_peep_copy_root(s, copy_m, 4);
                if (s1 == s) {
                    ins
                } else {
                    vec![77, nth(1, ins), s1, nth(3, ins)]
                }
            }
            76 => {
                let s = nth(3, ins);
                let s1 = xa_be_x64_peep_copy_root(s, copy_m, 4);
                if (s1 == s) {
                    ins
                } else {
                    vec![76, nth(1, ins), nth(2, ins), s1]
                }
            }
            145 => {
                let s = nth(3, ins);
                let s1 = xa_be_x64_peep_copy_root(s, copy_m, 4);
                if (s1 == s) {
                    ins
                } else {
                    vec![145, nth(1, ins), nth(2, ins), s1]
                }
            }
            71 => {
                let v = nth(2, ins);
                let v1 = xa_be_x64_peep_copy_root(v, copy_m, 4);
                if (v1 == v) {
                    ins
                } else {
                    vec![71, nth(1, ins), v1]
                }
            }
            17 => {
                let v = nth(2, ins);
                let v0 = xa_be_x64_peep_copy_root(v, copy_m, 4);
                let v1 = (if (v0 == 11) { v } else { v0 });
                if (v1 == v) {
                    ins
                } else {
                    vec![17, nth(1, ins), v1]
                }
            }
            _ => {
                ins
            }
        }
    }
}

/// Preserve a non-nested base flag fact (`cmp-ri`/`cmp-rr`/`test-ri`/`test-rr`) across a flag-free def of GPR `d`.
pub fn xa_be_x64_peep_base_flags_on_def(lf: Val, d: Val) -> Val {
    if (lf.is_none() || al_eq(head(lf), sym("logic"))) {
        None
    } else {
        let __xar_case_k = head(lf);
        if __xar_case_k == sym("cmp-ri") || __xar_case_k == sym("test-ri") {
            if (nth(1, lf) == d) {
                None
            } else {
                lf
            }
        } else if __xar_case_k == sym("cmp-rr") || __xar_case_k == sym("test-rr") {
            if ((nth(1, lf) == d) || (nth(2, lf) == d)) {
                None
            } else {
                lf
            }
        } else {
            None
        }
    }
}

/// Preserve non-logic `last-flags` (`cmp-ri`/`cmp-rr`/`test-ri`/`test-rr`/`setcc`) across flag-free defs that do not
/// modify any compared register; `'logic` is invalidated to preserve existing `test`-after-`mov` expectations.
pub fn xa_be_x64_peep_flags_on_def(last_flags: Val, d: Val) -> Val {
    if (last_flags.is_none() || al_eq(head(last_flags), sym("logic"))) {
        None
    } else if al_eq(head(last_flags), sym("setcc")) {
        let b1 = xa_be_x64_peep_base_flags_on_def(nth(1, last_flags), d);
        if (nth(2, last_flags) == d) {
            b1
        } else {
            vec![sym("setcc"), b1, nth(2, last_flags), nth(3, last_flags)]
        }
    } else {
        xa_be_x64_peep_base_flags_on_def(last_flags, d)
    }
}

/// Upsert `(r . v)` into `const-m`, removing any prior binding for `r` (and skipping rsp/rbp).
pub fn xa_be_x64_peep_const_set(r: Val, v: Val, const_m: Val) -> Val {
    if ((r == 4) || (r == 5)) {
        const_m
    } else {
        cons(
            cons(r, v),
            (if const_m.is_none() { None } else { xa_be_x64_peep_al_del_const(r, const_m, None) })
        )
    }
}

/// Statically evaluate `(5 cc tgt)` against `last-flags` and `const-m`; returns `'taken`, `'not-taken`, or nil.
pub fn xa_be_x64_peep_static_jcc(cc: Val, last_flags: Val, const_m: Val) -> Val {
    let lf = (if (last_flags.is_none() || const_m.is_none()) { None } else { (if al_eq(head(last_flags), sym("setcc")) { nth(1, last_flags) } else { last_flags }) });
    if lf.is_none() {
        None
    } else {
        let tag = head(lf);
        if ((al_eq(tag, sym("test-rr")) && (nth(1, lf) == nth(2, lf))) || al_eq(tag, sym("logic"))) {
            let k = xa_be_x64_peep_al_get((if al_eq(tag, sym("logic")) { tail(lf) } else { nth(1, lf) }), const_m);
            if k.is_none() {
                None
            } else if (k == 0) {
                match cc {
                    "e" => {
                        sym("taken")
                    }
                    "ne" => {
                        sym("not-taken")
                    }
                    _ => {
                        None
                    }
                }
            } else if (al_eq(k, sym("nz")) || (numberp(k) && (!(k == 0)))) {
                match cc {
                    "e" => {
                        sym("not-taken")
                    }
                    "ne" => {
                        sym("taken")
                    }
                    _ => {
                        None
                    }
                }
            } else {
                None
            }
        } else if al_eq(tag, sym("cmp-ri")) {
            let imm = nth(2, lf);
            let k = xa_be_x64_peep_al_get(nth(1, lf), const_m);
            if (al_eq(k, sym("nz")) && (imm == 0)) {
                match cc {
                    "e" => {
                        sym("not-taken")
                    }
                    "ne" => {
                        sym("taken")
                    }
                    _ => {
                        None
                    }
                }
            } else if (numberp(k) && al_truthy(&(xa_be_x64_i32_fits(k))) && al_truthy(&(xa_be_x64_i32_fits(imm)))) {
                match cc {
                    "e" => {
                        if (k == imm) {
                            sym("taken")
                        } else {
                            sym("not-taken")
                        }
                    }
                    "ne" => {
                        if (k == imm) {
                            sym("not-taken")
                        } else {
                            sym("taken")
                        }
                    }
                    "l" => {
                        if (k < imm) {
                            sym("taken")
                        } else {
                            sym("not-taken")
                        }
                    }
                    "le" => {
                        if (k <= imm) {
                            sym("taken")
                        } else {
                            sym("not-taken")
                        }
                    }
                    "g" => {
                        if (k > imm) {
                            sym("taken")
                        } else {
                            sym("not-taken")
                        }
                    }
                    "ge" => {
                        if (k >= imm) {
                            sym("taken")
                        } else {
                            sym("not-taken")
                        }
                    }
                    _ => {
                        None
                    }
                }
            } else {
                None
            }
        } else {
            None
        }
    }
}

/// Refine `const-m` along the taken and fallthrough edges of `(5 cc tgt)` using `last-flags` (`cmp-ri`, `test-rr`,
/// `logic`, and `setcc+movzx` boolean flags); returns `(cons taken-const-m fall-const-m)`.
pub fn xa_be_x64_peep_branch_consts(cc: Val, last_flags: Val, const_m: Val) -> Val {
    if last_flags.is_none() {
        cons(const_m, const_m)
    } else {
        let is_sc = al_eq(head(last_flags), sym("setcc"));
        let base_lf = (if al_truthy(&(is_sc)) { nth(1, last_flags) } else { last_flags });
        let inv = xa_be_x64_invert_cc(cc);
        let tk0 = if al_truthy(&(is_sc)) {
            {
                let sr = nth(2, last_flags);
                let scc = nth(3, last_flags);
                if (cc == scc) {
                    xa_be_x64_peep_const_set(sr, 1, const_m)
                } else if (inv == scc) {
                    xa_be_x64_peep_const_set(sr, 0, const_m)
                } else {
                    const_m
                }
            }
        } else {
            const_m
        };
        let fl0 = if al_truthy(&(is_sc)) {
            {
                let sr = nth(2, last_flags);
                let scc = nth(3, last_flags);
                if (cc == scc) {
                    xa_be_x64_peep_const_set(sr, 0, const_m)
                } else if (inv == scc) {
                    xa_be_x64_peep_const_set(sr, 1, const_m)
                } else {
                    const_m
                }
            }
        } else {
            const_m
        };
        if base_lf.is_none() {
            cons(tk0, fl0)
        } else {
            let tag = head(base_lf);
            if al_eq(tag, sym("cmp-ri")) {
                let r = nth(1, base_lf);
                let imm = nth(2, base_lf);
                if (cc == "e") {
                    cons(
                        xa_be_x64_peep_const_set(r, imm, tk0),
                        (if (imm == 0) { xa_be_x64_peep_const_set(r, sym("nz"), fl0) } else { fl0 })
                    )
                } else if (cc == "ne") {
                    cons(
                        (if (imm == 0) { xa_be_x64_peep_const_set(r, sym("nz"), tk0) } else { tk0 }),
                        xa_be_x64_peep_const_set(r, imm, fl0)
                    )
                } else {
                    cons(tk0, fl0)
                }
            } else if ((al_eq(tag, sym("test-rr")) && (nth(1, base_lf) == nth(2, base_lf))) ||
                al_eq(tag, sym("logic"))) {
                let r = (if al_eq(tag, sym("logic")) { tail(base_lf) } else { nth(1, base_lf) });
                if (cc == "e") {
                    cons(xa_be_x64_peep_const_set(r, 0, tk0), xa_be_x64_peep_const_set(r, sym("nz"), fl0))
                } else if (cc == "ne") {
                    cons(xa_be_x64_peep_const_set(r, sym("nz"), tk0), xa_be_x64_peep_const_set(r, 0, fl0))
                } else {
                    cons(tk0, fl0)
                }
            } else {
                cons(tk0, fl0)
            }
        }
    }
}

/// Drop a dead `cmp`/`test` immediately at the head of reversed `acc` after folding a statically not-taken `jcc`,
/// provided RFLAGS is dead in `r1`.
pub fn xa_be_x64_peep_trim_dead_cmp(acc: Val, r1: Val, flag_m: Val) -> Val {
    if (pairp(acc) &&
        al_truthy(&({
            let op0 = head(head(acc));
            ((op0 == 10) || ((op0 == 13) || ((op0 == 22) || (op0 == 28))))
        })) &&
        al_truthy(&(xa_be_x64_peep_flags_dead_next_p(r1, flag_m, 12)))) {
        tail(acc)
    } else {
        acc
    }
}

/// Skip unreachable straight-line non-label instructions immediately following a statically folded unconditional jump.
pub fn xa_be_x64_peep_skip_dead_to_lbl(xs: Val) -> Val {
    if xs.is_none() {
        None
    } else if (head(head(xs)) == 0) {
        xs
    } else {
        xa_be_x64_peep_skip_dead_to_lbl(tail(xs))
    }
}

/// Recognize complete arithmetic flag overwrites and AIR ABI calls/returns/indirect tailcalls, which pass no flags.
/// Return true if `op` overwrites RFLAGS without reading it (O(1) jump-table dispatch).
pub fn xa_be_x64_peep_flag_sink_p(op: Val) -> Val {
    match op {
        9 | 10 | 11 | 12 | 13 | 21 | 22 | 23 | 24 | 25 | 26 | 27 | 28 | 31 | 32 | 33 | 59 | 60 | 69 | 91 | 163 => {
            true
        }
        _ => {
            None
        }
    }
}

/// Allow straight-line copies and address calculations between a zero and its flag overwrite.
pub fn xa_be_x64_peep_flag_transp_p(op: Val) -> Val {
    match op {
        0 | 1 | 2 | 3 | 4 | 14 | 15 | 16 | 17 | 18 | 19 | 20 | 34 | 35 | 36 | 38 | 39 | 40 | 41 | 42 | 43 | 44 | 187 | 45 | 188 | 51 | 191 | 56 | 70 | 71 | 245 | 246 | 247 | 248 | 79 | 80 | 81 | 92 | 93 | 94 | 95 | 96 | 97 | 98 | 114 | 115 | 120 | 135 | 136 | 141 | 142 | 143 | 144 | 145 | 148 | 150 | 151 | 152 | 168 | 180 | 181 | 192 | 193 | 194 | 195 | 196 | 197 | 198 | 199 | 200 | 201 | 202 | 203 | 204 | 205 | 206 | 208 | 209 | 210 | 211 | 212 | 213 | 214 | 215 | 216 | 217 | 218 | 219 | 220 | 221 | 222 | 223 | 224 | 225 | 226 => {
            true
        }
        _ => {
            None
        }
    }
}

/// Look through a bounded run of transparent instructions or to a separately proven jump target or non-local tailcall.
pub fn xa_be_x64_peep_flags_dead_next_p(rest: Val, flag_m: Val, fuel: Val) -> Val {
    if (rest.is_none() || (fuel <= 0)) {
        None
    } else {
        let ins = head(rest);
        let op = head(ins);
        if al_truthy(&(xa_be_x64_peep_flag_sink_p(op))) {
            (!al_truthy(&(xa_peep_nop_p(ins))))
        } else if ((op == 7) || (op == 8)) {
            let tgt = nth(1, ins);
            (
                (!al_truthy(&(xa_be_x64_peep_local_lbl_p(tgt)))) ||
                ((!flag_m.is_none()) && flag_m.contains_key(tgt))
            )
        } else if al_truthy(&(xa_be_x64_peep_flag_transp_p(op))) {
            xa_be_x64_peep_flags_dead_next_p(tail(rest), flag_m, al_wrap((fuel - 1)))
        } else {
            None
        }
    }
}

/// Check whether target-lbl appears among consecutive leading labels or align16 NOPs of xs.
pub fn xa_be_x64_peep_leading_lbl_p(xs: Val, target_lbl: Val) -> Val {
    if xs.is_none() {
        None
    } else {
        let ins = head(xs);
        let op = head(ins);
        if (op == 0) {
            if (nth(1, ins) == target_lbl) {
                true
            } else {
                xa_be_x64_peep_leading_lbl_p(tail(xs), target_lbl)
            }
        } else if ((op == 51) || (op == 191)) {
            xa_be_x64_peep_leading_lbl_p(tail(xs), target_lbl)
        } else {
            None
        }
    }
}

/// Strictly check whether ins1 unconditionally overwrites GPR d without reading d.
pub fn xa_be_x64_peep_overwrites_gpr_p(ins1: Val, d: Val) -> Val {
    let op1 = head(ins1);
    if (op1 == 1) {
        ((nth(1, ins1) == d) && (!(nth(2, ins1) == d)))
    } else if (op1 == 4) {
        (nth(1, ins1) == d)
    } else if (op1 == 2) {
        ((nth(1, ins1) == d) && (!(nth(2, ins1) == d)))
    } else if (op1 == 14) {
        ((nth(1, ins1) == d) && (!(nth(2, ins1) == d)))
    } else if ((op1 == 27) || (op1 == 163)) {
        ((nth(1, ins1) == d) && (nth(2, ins1) == d))
    } else {
        None
    }
}

/// Clean up fallthrough jmp/jcc or jcc-over-jmp at the tail of acc immediately before label lbl.
pub fn xa_be_x64_peep_trim_acc_lbl(acc: Val, lbl: Val) -> Val {
    if acc.is_none() {
        acc
    } else {
        let p0 = head(acc);
        let op0 = head(p0);
        if ((op0 == 7) && (nth(1, p0) == lbl)) {
            xa_be_x64_peep_trim_acc_lbl(tail(acc), lbl)
        } else if ((op0 == 5) && (nth(2, p0) == lbl)) {
            xa_be_x64_peep_trim_acc_lbl(tail(acc), lbl)
        } else if ((op0 == 7) &&
            pairp(tail(acc)) &&
            (head(head(tail(acc))) == 5) &&
            (nth(2, head(tail(acc))) == lbl) &&
            al_truthy(&(xa_be_x64_peep_local_lbl_p(nth(1, p0))))) {
            cons(vec![5, xa_be_x64_invert_cc(nth(1, head(tail(acc)))), nth(1, p0)], tail(tail(acc)))
        } else {
            acc
        }
    }
}

/// Return true if `op` defines a single destination GPR in operand slot 1 (O(1) jump-table dispatch).
pub fn xa_be_x64_peep_single_gpr_def_p(op: Val) -> Val {
    match op {
        1 | 2 | 4 | 11 | 12 | 14 | 15 | 16 | 23 | 24 | 25 | 26 | 27 | 29 | 30 | 31 | 32 | 33 | 34 | 35 | 36 | 37 | 38 | 40 | 42 | 44 | 187 | 245 | 246 | 247 | 56 | 57 | 58 | 61 | 62 | 67 | 69 | 70 | 77 | 78 | 189 | 80 | 84 | 93 | 120 | 132 | 135 | 137 | 183 | 138 | 207 | 139 | 141 | 143 | 148 => {
            true
        }
        _ => {
            None
        }
    }
}

/// Return true if an x86-64 IR opcode is a bitwise logic op (`and`/`or`/`xor` reg or imm) that sets ZF/SF on its result.
pub fn xa_be_x64_peep_logic_op_p(op: Val) -> Val {
    ((op == 25) || ((op == 26) || ((op == 27) || ((op == 31) || ((op == 32) || (op == 33))))))
}

/// Return true if an x86-64 IR opcode is an `add`/`sub` reg or imm op that sets flags on its result.
pub fn xa_be_x64_peep_addsub_op_p(op: Val) -> Val {
    ((op == 11) || ((op == 12) || ((op == 23) || (op == 24))))
}

/// Fold `(14 r base disp)` + load OR scale-0 `lea-sib` consuming `r` and overwriting `r`.
pub fn xa_be_x64_peep_fold_lea_load(ins: Val, ins1: Val) -> Val {
    let r = nth(1, ins);
    let base = nth(2, ins);
    let disp = nth(3, ins);
    let op1 = head(ins1);
    if (((op1 == 40) ||
            (op1 == 42) ||
            (op1 == 44) ||
            (op1 == 187) ||
            (op1 == 120) ||
            (op1 == 246) ||
            (op1 == 247)) &&
        (nth(1, ins1) == r) &&
        (nth(2, ins1) == r) &&
        (!(nth(3, ins1) == r)) &&
        al_truthy(&(xa_be_x64_sib_regs_ok_p(base, nth(3, ins1))))) {
        let t4 = tail(tail(tail(tail(ins1))));
        let disp2 = (if pairp(t4) { head(t4) } else { 0 });
        let sum_2 = (disp + disp2);
        if (al_truthy(&(xa_be_x64_i32_fits(sum_2))) && (!((base == 5) && (sum_2 < 0)))) {
            if (sum_2 == 0) {
                vec![op1, r, base, nth(3, ins1)]
            } else {
                vec![op1, r, base, nth(3, ins1), sum_2]
            }
        } else {
            None
        }
    } else if (((op1 == 2) || (op1 == 38) || (op1 == 135) || (op1 == 143) || (op1 == 245)) &&
        (nth(1, ins1) == r) &&
        (nth(2, ins1) == r)) {
        let sum_2 = (disp + nth(3, ins1));
        if (al_truthy(&(xa_be_x64_i32_fits(sum_2))) && (!((base == 5) && (sum_2 < 0)))) {
            vec![op1, r, base, sum_2]
        } else {
            None
        }
    } else if ((op1 == 148) && (nth(1, ins1) == r) && (nth(4, ins1) == 0)) {
        let b2 = nth(2, ins1);
        let i2 = nth(3, ins1);
        let sum_2 = (disp + nth(5, ins1));
        if (!al_truthy(&(xa_be_x64_i32_fits(sum_2)))) {
            None
        } else if ((i2 == r) &&
            (!(b2 == r)) &&
            (!((base & 7) == 4)) &&
            (!(((b2 == 5) || (base == 5)) && (sum_2 < 0)))) {
            vec![148, r, b2, base, 0, sum_2]
        } else if ((b2 == r) &&
            (!(i2 == r)) &&
            (!((i2 & 7) == 4)) &&
            (!(((base == 5) || (i2 == 5)) && (sum_2 < 0)))) {
            vec![148, r, base, i2, 0, sum_2]
        } else {
            None
        }
    } else {
        None
    }
}

/// Retarget an address calculation copied back to its base when the next instruction kills the temporary.
pub fn xa_be_x64_peep_fold_lea_copy(ins: Val, rest: Val) -> Val {
    let mv = head(rest);
    let tmp = nth(1, ins);
    let base = nth(2, ins);
    if ((head(mv) == 1) &&
        (nth(1, mv) == base) &&
        (nth(2, mv) == tmp) &&
        (!(base == tmp)) &&
        (!((base == 4) || (base == 5) || (tmp == 4) || (tmp == 5))) &&
        pairp(tail(rest))) {
        let kill = head(tail(rest));
        let k_op = head(kill);
        if (((k_op == 1) || (k_op == 4) || (k_op == 14)) &&
            (nth(1, kill) == tmp) &&
            ((k_op == 4) || (!(nth(2, kill) == tmp)))) {
            vec![14, base, base, nth(3, ins)]
        } else {
            None
        }
    } else {
        None
    }
}

/// Intersect two alists keyed by integer, keeping only exact `(k . v)` pairs equal in both (`copy-m`/`slot-m`/`const-m`).
pub fn xa_be_x64_peep_al_isect(a1: Val, a2: Val, acc: Val) -> Val {
    if (a1.is_none() || a2.is_none()) {
        acc
    } else {
        let p = head(a1);
        let hit = xa_be_x64_peep_al_get(head(p), a2);
        if ((!hit.is_none()) && (hit == tail(p))) {
            xa_be_x64_peep_al_isect(tail(a1), a2, cons(p, acc))
        } else {
            xa_be_x64_peep_al_isect(tail(a1), a2, acc)
        }
    }
}

/// Intersect two `copy-m` alists, keeping only exact `(dst . src)` register equalities present in both.
pub fn xa_be_x64_peep_copy_isect(cm1: Val, cm2: Val, acc: Val) -> Val {
    xa_be_x64_peep_al_isect(cm1, cm2, acc)
}

/// Extract the back-edge map from a bare map/nil or the peephole configuration vector.
pub fn xa_be_x64_peep_cfg_bm(cfg: Val) -> Val {
    if vecp(cfg) {
        cfg[0]
    } else {
        cfg
    }
}

/// Record `(list copy-m slot-m const-m)` along a forward local edge to `tgt` into `edge-cm` (intersecting on join).
pub fn xa_be_x64_peep_record_edge_ex(tgt: Val, copy_m: Val, slot_m: Val, const_m: Val, back_m: Val, edge_cm: Val) -> Val {
    let bm = xa_be_x64_peep_cfg_bm(back_m);
    if (bm.is_none() || (!al_truthy(&(xa_be_x64_peep_local_lbl_p(tgt)))) || bm.contains_key(tgt)) {
        edge_cm
    } else {
        let prev = edge_cm.get(tgt);
        if prev.is_none() {
            map_put(edge_cm, tgt, vec![copy_m, slot_m, const_m])
        } else if (head(prev).is_none() && head(tail(prev)).is_none() && (nth(2, prev)).is_none()) {
            edge_cm
        } else {
            map_put(edge_cm, tgt, vec![
                xa_be_x64_peep_al_isect(head(prev), copy_m, None),
                xa_be_x64_peep_al_isect(head(tail(prev)), slot_m, None),
                xa_be_x64_peep_al_isect(nth(2, prev), const_m, None)
            ])
        }
    }
}

/// Backwards-compatible forward-edge recorder carrying `copy-m` only.
pub fn xa_be_x64_peep_record_edge(tgt: Val, copy_m: Val, back_m: Val, edge_cm: Val) -> Val {
    xa_be_x64_peep_record_edge_ex(tgt, copy_m, None, None, back_m, edge_cm)
}

/// Return true if key `r` is bound in constant-reg alist `al`.
pub fn xa_be_x64_peep_al_has_const_p(r: Val, al: Val) -> Val {
    if al.is_none() {
        None
    } else if (head(head(al)) == r) {
        true
    } else {
        xa_be_x64_peep_al_has_const_p(r, tail(al))
    }
}

/// Tail-recursively filter constant-reg binding `r` from `const-m`.
pub fn xa_be_x64_peep_al_del_const_loop(r: Val, al: Val, acc: Val) -> Val {
    if al.is_none() {
        acc
    } else {
        let p = head(al);
        xa_be_x64_peep_al_del_const_loop(r, tail(al), (if (head(p) == r) { acc } else { cons(p, acc) }))
    }
}

/// Remove any constant-reg binding for `r` from `const-m` (zero-alloc when absent).
pub fn xa_be_x64_peep_al_del_const(r: Val, al: Val, acc: Val) -> Val {
    if (acc.is_none() && (!(al_truthy(&(xa_be_x64_peep_al_has_const_p(r, al)))))) {
        al
    } else {
        xa_be_x64_peep_al_del_const_loop(r, al, acc)
    }
}

/// Return true for single-value AIR runtime helpers guaranteed to return with `gs:[224] == 0`.
pub fn xa_be_x64_peep_rt_sv_p(lbl: Val) -> Val {
    if stringp(lbl) {
        if (lbl.len() >= 6) {
            if (al_at(lbl, 0) == 114) {
                if (al_at(lbl, 1) == 116) {
                    if (al_at(lbl, 2) == 95) {
                        {
                            match al_at(lbl, 3) {
                                97 => {
                                    ((lbl == "rt_add2") || (lbl == "rt_add2_fold"))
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
                                                                        ((lbl == "rt_b_map_put") || ((lbl == "rt_b_reverse") || (lbl == "rt_b_substring")))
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
                                    (lbl == "rt_fbip_reverse")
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

/// Fold `(148 r base idx sc disp)` (`lea-sib`) + following load `(2/38/135 r r disp2)` into one direct SIB load.
pub fn xa_be_x64_peep_fold_leasib_load(ins: Val, ins1: Val) -> Val {
    let r = nth(1, ins);
    let base = nth(2, ins);
    let idx = nth(3, ins);
    let sc = nth(4, ins);
    let op1 = head(ins1);
    let sop = (if ((op1 == 2) && (sc == 3)) { 44 } else { (if ((op1 == 2) && (sc == 0)) { 187 } else { (if ((op1 == 135) && (sc == 2)) { 42 } else { (if ((op1 == 135) && (sc == 0)) { 247 } else { (if ((op1 == 245) && (sc == 0)) { 246 } else { (if ((op1 == 38) && (sc == 0)) { 40 } else { 0 }) }) }) }) }) });
    if ((!(sop == 0)) &&
        (nth(1, ins1) == r) &&
        (nth(2, ins1) == r) &&
        al_truthy(&(xa_be_x64_sib_regs_ok_p(base, idx)))) {
        let sum_2 = (nth(5, ins) + nth(3, ins1));
        if (al_truthy(&(xa_be_x64_i32_fits(sum_2))) && (!(((base == 5) || (idx == 5)) && (sum_2 < 0)))) {
            if (sum_2 == 0) {
                vec![sop, r, base, idx]
            } else {
                vec![sop, r, base, idx, sum_2]
            }
        } else {
            None
        }
    } else {
        None
    }
}

/// Return true when `(1 d s)` immediately precedes `(7 tgt)`, `(8 tgt)`, or `(0 tgt)` (past markers) whose
/// precomputed `pred-m` entry relies on that copy edge (including post-`subst-ins` `copy-root` sources), so
/// rewriting `(1 d s)` to `(4 d sc)` would break R1 copy tracking.
// local
fn xa_be_x64_peep_pred_copy_p(d: i64, s: i64, xs: Val, copy_m: Val, back_m: Val) -> Val {
    if (xs.is_none() || (!vecp(back_m)) || (back_m.len() <= 1)) {
        None
    } else if al_truthy(&({
        let op = head(head(xs));
        ((op == 51) || (op == 191))
    })) {
        xa_be_x64_peep_pred_copy_p(d, s, tail(xs), copy_m, back_m)
    } else {
        let ins = head(xs);
        let op = head(ins);
        let pm = back_m[1];
        if (!pm.is_none()) {
            if ((op == 7) || (op == 8) || (op == 0)) {
                {
                    let fact = pm.get(head(tail(ins)));
                    if pairp(fact) {
                        if al_eq(head(fact), sym("copy")) {
                            {
                                let fd = head(tail(fact));
                                let fs = tail(tail(fact));
                                (
                                    ((fd == d) && ((fs == s) || (xa_be_x64_peep_copy_root(fs, copy_m, 4) == s))) ||
                                    ((op == 0) && ((fs == d) && ((fd == s) || (xa_be_x64_peep_copy_root(fd, copy_m, 4) == s))))
                                )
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
        } else {
            None
        }
    }
}

/// Return true when register `d` feeds a nearby fixnum tag guard (`or`/`test`/`and` with 7) before being
/// overwritten or crossing control flow, so `(1 d s)` keeps its copy link for R1 verification.
// local
fn xa_be_x64_peep_feeds_fx_guard_p(d: i64, xs: Val, fuel: i64) -> Val {
    if (xs.is_none() || (fuel <= 0)) {
        None
    } else {
        let ins = head(xs);
        let op = head(ins);
        if ((op == 25) && ((nth(1, ins) == d) || (nth(2, ins) == d))) {
            true
        } else if (((op == 13) || (op == 31)) && (nth(1, ins) == d) && (nth(2, ins) == 7)) {
            true
        } else if ((op == 0) ||
            (op == 5) ||
            (op == 6) ||
            (op == 7) ||
            (op == 8) ||
            (op == 9) ||
            (op == 21) ||
            (op == 75) ||
            (op == 186)) {
            None
        } else if al_truthy(&(xa_be_x64_peep_overwrites_gpr_p(ins, d))) {
            None
        } else {
            xa_be_x64_peep_feeds_fx_guard_p(d, tail(xs), al_wrap((fuel - 1)))
        }
    }
}

/// Forward streaming x86-64 peephole with constant-reg propagation (`const-m`), copy propagation (including
/// exact intersection across forward-only local CFG edges via `back-m`/`edge-cm`), redundant cmp/test/mov/reload/store
/// elimination, 3-op mov+add/lea+add -> lea/lea-sib, lea-sib+load -> SIB load, lea-rip+mov-rm -> mov-rrip, and branch cleanup.
pub fn xa_be_x64_peep_run_ex(xs: Val, ref_m: Val, safe_slot_min: Val, has_jtbl_p: Val, copy_m: Val, and_m: Val, slot_m: Val, const_m: Val, last_flags: Val, back_m: Val, edge_cm: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else {
        let ins0 = head(xs);
        let ins = xa_be_x64_peep_subst_ins(ins0, copy_m);
        let r1 = tail(xs);
        let op = head(ins);
        match op {
            0 => {
                xa_be_x64_peep_arm_0(ins, r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, const_m, last_flags, back_m, edge_cm, acc)
            }
            51 | 191 => {
                xa_be_x64_peep_run_ex(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, const_m, last_flags, back_m, edge_cm, cons(ins, acc))
            }
            1 => {
                xa_be_x64_peep_arm_1(ins, r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, const_m, last_flags, back_m, edge_cm, acc)
            }
            2 => {
                xa_be_x64_peep_arm_2(ins, r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, const_m, last_flags, back_m, edge_cm, acc)
            }
            _ => {
                xa_be_x64_peep_run_ex_tail(ins, op, r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, const_m, last_flags, back_m, edge_cm, acc)
            }
        }
    }
}

/// Dispatch remaining (less-common) opcode arms of `xa-be-x64-peep-run-ex` to keep the main dispatcher under 150 LOC.
pub fn xa_be_x64_peep_run_ex_tail(ins: Val, op: Val, r1: Val, ref_m: Val, safe_slot_min: Val, has_jtbl_p: Val, copy_m: Val, and_m: Val, slot_m: Val, const_m: Val, last_flags: Val, back_m: Val, edge_cm: Val, acc: Val) -> Val {
    match op {
        3 => {
            let base = head(tail(ins));
            let off = nth(2, ins);
            let r = nth(3, ins);
            if (!(base == 5)) {
                let rc = (if const_m.is_none() { None } else { xa_be_x64_peep_al_get(r, const_m) });
                let km1 = (if const_m.is_none() { None } else { xa_be_x64_peep_al_del_const(-1, const_m, None) });
                if (numberp(rc) && al_truthy(&(xa_be_x64_i32_fits(rc)))) {
                    xa_be_x64_peep_run_ex(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, km1, last_flags, back_m, edge_cm, cons(vec![142, base, off, rc], acc))
                } else {
                    xa_be_x64_peep_run_ex(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, km1, last_flags, back_m, edge_cm, cons(ins, acc))
                }
            } else if ((off < 0) && (off >= safe_slot_min)) {
                let cached = (if slot_m.is_none() { None } else { xa_be_x64_peep_al_get(off, slot_m) });
                if ((!cached.is_none()) && (cached == r)) {
                    xa_be_x64_peep_run_ex(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, const_m, last_flags, back_m, edge_cm, acc)
                } else {
                    let sm0 = (if slot_m.is_none() { None } else { xa_be_x64_peep_al_del_slot_overlap(off, 8, slot_m, None) });
                    let sm1 = (if (r == 5) { sm0 } else { cons(cons(off, r), sm0) });
                    xa_be_x64_peep_run_ex(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, sm1, const_m, last_flags, back_m, edge_cm, cons(ins, acc))
                }
            } else {
                xa_be_x64_peep_run_ex(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, None, const_m, last_flags, back_m, edge_cm, cons(ins, acc))
            }
        }
        4 => {
            let r = head(tail(ins));
            let imm = nth(2, ins);
            let cur_k = (if const_m.is_none() { None } else { xa_be_x64_peep_al_get(r, const_m) });
            if ((!cur_k.is_none()) && (cur_k == imm)) {
                xa_be_x64_peep_run_ex(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, const_m, last_flags, back_m, edge_cm, acc)
            } else {
                let cm1 = (if copy_m.is_none() { None } else { xa_be_x64_peep_al_del_copy(r, copy_m, None) });
                let am1 = (if and_m.is_none() { None } else { xa_be_x64_peep_al_del_and(r, and_m, None) });
                let sm1 = xa_be_x64_peep_al_xfer_slot_reg(r, copy_m, slot_m);
                let km0 = (if const_m.is_none() { None } else { xa_be_x64_peep_al_del_const(r, const_m, None) });
                let km1 = (if ((r == 4) || (r == 5)) { km0 } else { cons(cons(r, imm), km0) });
                if ((imm == 0) && al_truthy(&(xa_be_x64_peep_flags_dead_next_p(r1, tail(ref_m), 8)))) {
                    xa_be_x64_peep_run_ex(r1, ref_m, safe_slot_min, has_jtbl_p, cm1, am1, sm1, km1, cons(sym("logic"), r), back_m, edge_cm, cons(vec![163, r, r], acc))
                } else {
                    xa_be_x64_peep_run_ex(r1, ref_m, safe_slot_min, has_jtbl_p, cm1, am1, sm1, km1, xa_be_x64_peep_flags_on_def(last_flags, r), back_m, edge_cm, cons(ins, acc))
                }
            }
        }
        5 => {
            xa_be_x64_peep_arm_5(ins, r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, const_m, last_flags, back_m, edge_cm, acc)
        }
        6 => {
            let ecm1 = xa_be_x64_peep_record_edge_ex(nth(2, ins), copy_m, slot_m, const_m, back_m, edge_cm);
            xa_be_x64_peep_run_ex(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, const_m, last_flags, back_m, ecm1, cons(ins, acc))
        }
        7 => {
            if al_truthy(&(xa_be_x64_peep_leading_lbl_p(r1, head(tail(ins))))) {
                xa_be_x64_peep_run_ex(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, const_m, last_flags, back_m, edge_cm, acc)
            } else if (pairp(acc) &&
                (head(head(acc)) == 5) &&
                al_truthy(&(xa_be_x64_peep_local_lbl_p(head(tail(ins))))) &&
                al_truthy(&(xa_be_x64_peep_leading_lbl_p(r1, nth(2, head(acc)))))) {
                let inv = vec![5, xa_be_x64_invert_cc(nth(1, head(acc))), head(tail(ins))];
                let ecm1 = xa_be_x64_peep_record_edge_ex(head(tail(ins)), copy_m, slot_m, const_m, back_m, edge_cm);
                xa_be_x64_peep_run_ex(r1, ref_m, safe_slot_min, has_jtbl_p, None, None, None, None, None, back_m, ecm1, cons(inv, tail(acc)))
            } else {
                let ecm1 = xa_be_x64_peep_record_edge_ex(head(tail(ins)), copy_m, slot_m, const_m, back_m, edge_cm);
                xa_be_x64_peep_run_ex(r1, ref_m, safe_slot_min, has_jtbl_p, None, None, None, None, None, back_m, ecm1, cons(ins, acc))
            }
        }
        8 => {
            let ecm1 = xa_be_x64_peep_record_edge_ex(head(tail(ins)), copy_m, slot_m, const_m, back_m, edge_cm);
            xa_be_x64_peep_run_ex(r1, ref_m, safe_slot_min, has_jtbl_p, None, None, None, None, None, back_m, ecm1, cons(ins, acc))
        }
        10 => {
            let r = head(tail(ins));
            let imm = nth(2, ins);
            if ((!last_flags.is_none()) &&
                al_eq(head(last_flags), sym("cmp-ri")) &&
                (nth(1, last_flags) == r) &&
                (nth(2, last_flags) == imm)) {
                xa_be_x64_peep_run_ex(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, const_m, last_flags, back_m, edge_cm, acc)
            } else {
                xa_be_x64_peep_run_ex(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, const_m, vec![sym("cmp-ri"), r, imm], back_m, edge_cm, cons(ins, acc))
            }
        }
        13 => {
            let r = head(tail(ins));
            let imm = nth(2, ins);
            if ((!last_flags.is_none()) &&
                al_eq(head(last_flags), sym("test-ri")) &&
                (nth(1, last_flags) == r) &&
                (nth(2, last_flags) == imm)) {
                xa_be_x64_peep_run_ex(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, const_m, last_flags, back_m, edge_cm, acc)
            } else {
                xa_be_x64_peep_run_ex(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, const_m, vec![sym("test-ri"), r, imm], back_m, edge_cm, cons(ins, acc))
            }
        }
        22 => {
            let a = head(tail(ins));
            let b = nth(2, ins);
            let bc = (if const_m.is_none() { None } else { xa_be_x64_peep_al_get(b, const_m) });
            if (numberp(bc) && al_truthy(&(xa_be_x64_i32_fits(bc)))) {
                xa_be_x64_peep_run_ex(cons(vec![10, a, bc], r1), ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, const_m, last_flags, back_m, edge_cm, acc)
            } else if ((!last_flags.is_none()) &&
                al_eq(head(last_flags), sym("cmp-rr")) &&
                (nth(1, last_flags) == a) &&
                (nth(2, last_flags) == b)) {
                xa_be_x64_peep_run_ex(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, const_m, last_flags, back_m, edge_cm, acc)
            } else {
                xa_be_x64_peep_run_ex(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, const_m, vec![sym("cmp-rr"), a, b], back_m, edge_cm, cons(ins, acc))
            }
        }
        28 => {
            let a = head(tail(ins));
            let b = nth(2, ins);
            if ((!last_flags.is_none()) &&
                (a == b) &&
                al_eq(head(last_flags), sym("logic")) &&
                (tail(last_flags) == a)) {
                xa_be_x64_peep_run_ex(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, const_m, last_flags, back_m, edge_cm, acc)
            } else if ((!last_flags.is_none()) &&
                al_eq(head(last_flags), sym("test-rr")) &&
                (((nth(1, last_flags) == a) && (nth(2, last_flags) == b)) ||
                    ((nth(1, last_flags) == b) && (nth(2, last_flags) == a)))) {
                xa_be_x64_peep_run_ex(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, const_m, last_flags, back_m, edge_cm, acc)
            } else {
                xa_be_x64_peep_run_ex(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, const_m, vec![sym("test-rr"), a, b], back_m, edge_cm, cons(ins, acc))
            }
        }
        15 => {
            let r = head(tail(ins));
            let lbl = nth(2, ins);
            let fold = (
                pairp(r1) &&
                (
                    (head(head(r1)) == 2) &&
                    ((nth(1, head(r1)) == r) && ((nth(2, head(r1)) == r) && (nth(3, head(r1)) == 0)))
                )
            );
            let cm1 = (if copy_m.is_none() { None } else { xa_be_x64_peep_al_del_copy(r, copy_m, None) });
            let am1 = (if and_m.is_none() { None } else { xa_be_x64_peep_al_del_and(r, and_m, None) });
            let sm1 = xa_be_x64_peep_al_xfer_slot_reg(r, copy_m, slot_m);
            let km1 = (if const_m.is_none() { None } else { xa_be_x64_peep_al_del_const(r, const_m, None) });
            let lf1 = xa_be_x64_peep_flags_on_def(last_flags, r);
            xa_be_x64_peep_run_ex((if al_truthy(&(fold)) { tail(r1) } else { r1 }), ref_m, safe_slot_min, has_jtbl_p, cm1, am1, sm1, km1, lf1, back_m, edge_cm, cons((if al_truthy(&(fold)) { vec![16, r, lbl] } else { ins }), acc))
        }
        14 => {
            xa_be_x64_peep_arm_14(ins, r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, const_m, last_flags, back_m, edge_cm, acc)
        }
        148 => {
            let fls = (if pairp(r1) { xa_be_x64_peep_fold_leasib_load(ins, head(r1)) } else { None });
            let d = (if fls.is_none() { head(tail(ins)) } else { nth(1, fls) });
            let cm1 = (if copy_m.is_none() { None } else { xa_be_x64_peep_al_del_copy(d, copy_m, None) });
            let am1 = (if and_m.is_none() { None } else { xa_be_x64_peep_al_del_and(d, and_m, None) });
            let sm1 = if (fls.is_none() && ((nth(2, ins) == 5) || (nth(3, ins) == 5))) {
                None
            } else {
                xa_be_x64_peep_al_xfer_slot_reg(d, copy_m, slot_m)
            };
            let km1 = (if const_m.is_none() { None } else { xa_be_x64_peep_al_del_const(d, const_m, None) });
            let lf1 = xa_be_x64_peep_flags_on_def(last_flags, d);
            xa_be_x64_peep_run_ex((if fls.is_none() { r1 } else { tail(r1) }), ref_m, safe_slot_min, has_jtbl_p, cm1, am1, sm1, km1, lf1, back_m, edge_cm, cons((if fls.is_none() { ins } else { fls }), acc))
        }
        145 => {
            xa_be_x64_peep_arm_145(ins, r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, const_m, last_flags, back_m, edge_cm, acc)
        }
        _ => {
            xa_be_x64_peep_run_ex_tail_b(ins, op, r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, const_m, last_flags, back_m, edge_cm, acc)
        }
    }
}

/// Sign-extend an integer immediate `v` to sub-64-bit AIR width `wty` ("i8"/"i16"/"i32"), matching `movsx`
/// (normalizes negative `mod` remainders so negative fixnums and BigInts match 2's-complement bit truncation).
pub fn xa_be_x64_fold_trunc_imm(v: Val, wty: Val) -> Val {
    if (wty == "i8") {
        let b = al_mod(v, 256);
        let u = (if (b < 0) { (b + 256) } else { b });
        if (u >= 128) {
            (u - 256)
        } else {
            u
        }
    } else if (wty == "i16") {
        let b = al_mod(v, 65536);
        let u = (if (b < 0) { (b + 65536) } else { b });
        if (u >= 32768) {
            (u - 65536)
        } else {
            u
        }
    } else if (wty == "i32") {
        let b = al_mod(v, 4294967296);
        let u = (if (b < 0) { (b + 4294967296) } else { b });
        if (u >= 2147483648) {
            (u - 4294967296)
        } else {
            u
        }
    } else {
        v
    }
}

/// True when `op` is a narrow memory store whose width (8/16/32) is at most `w`, so it only reads the low bits.
// local
fn xa_be_x64_peep_narrow_store_p(op: Val, w: Val) -> Val {
    (((op == 39) && (w >= 8)) || (((op == 144) && (w >= 16)) || ((op == 136) && (w >= 32))))
}

/// True when GPR `d` is neither a multi-value return register (rax/rcx/rdx/r8) nor callee-saved/frame/stack reg.
// local
fn xa_be_x64_peep_dead_at_ret_p(d: Val) -> Val {
    (
        (!(d == 0)) &&
        (
            (!(d == 1)) &&
            (
                (!(d == 2)) &&
                (
                    (!(d == 8)) &&
                    (
                        (!(d == 3)) &&
                        (
                            (!(d == 4)) &&
                            ((!(d == 5)) && ((!(d == 12)) && ((!(d == 13)) && ((!(d == 14)) && (!(d == 15))))))
                        )
                    )
                )
            )
        )
    )
}

/// True when GPR `d` is immediately dead (overwritten without being read, or function returns with d dead) in `xs`.
// local
fn xa_be_x64_peep_dead_after_p(d: Val, xs: Val, fuel: i64) -> Val {
    if (xs.is_none() || (fuel <= 0)) {
        None
    } else {
        let ins = head(xs);
        let op = head(ins);
        if (op == 21) {
            xa_be_x64_peep_dead_at_ret_p(d)
        } else if (op == 4) {
            if (head(tail(ins)) == d) {
                true
            } else {
                xa_be_x64_peep_dead_after_p(d, tail(xs), al_wrap((fuel - 1)))
            }
        } else if (((op == 27) || (op == 163)) && (head(tail(ins)) == nth(2, ins))) {
            if (head(tail(ins)) == d) {
                true
            } else {
                xa_be_x64_peep_dead_after_p(d, tail(xs), al_wrap((fuel - 1)))
            }
        } else if ((op == 1) ||
            (op == 2) ||
            (op == 14) ||
            (op == 38) ||
            (op == 135) ||
            (op == 143) ||
            (op == 245)) {
            if ((head(tail(ins)) == d) && (!(nth(2, ins) == d))) {
                true
            } else if (nth(2, ins) == d) {
                None
            } else {
                xa_be_x64_peep_dead_after_p(d, tail(xs), al_wrap((fuel - 1)))
            }
        } else if ((op == 40) ||
            (op == 42) ||
            (op == 44) ||
            (op == 148) ||
            (op == 187) ||
            (op == 246) ||
            (op == 247)) {
            if ((head(tail(ins)) == d) && (!(nth(2, ins) == d)) && (!(nth(3, ins) == d))) {
                true
            } else if ((nth(2, ins) == d) || (nth(3, ins) == d)) {
                None
            } else {
                xa_be_x64_peep_dead_after_p(d, tail(xs), al_wrap((fuel - 1)))
            }
        } else if ((op == 10) ||
            (op == 11) ||
            (op == 12) ||
            (op == 13) ||
            (op == 31) ||
            (op == 32) ||
            (op == 33) ||
            (op == 34) ||
            (op == 35) ||
            (op == 36)) {
            if ((head(tail(ins)) == d) || (!(numberp(nth(2, ins))))) {
                None
            } else {
                xa_be_x64_peep_dead_after_p(d, tail(xs), al_wrap((fuel - 1)))
            }
        } else if ((op == 39) || (op == 136) || (op == 144) || (op == 3)) {
            if ((head(tail(ins)) == d) || (nth(3, ins) == d)) {
                None
            } else {
                xa_be_x64_peep_dead_after_p(d, tail(xs), al_wrap((fuel - 1)))
            }
        } else if (op == 150) {
            xa_be_x64_peep_dead_after_p(d, tail(xs), al_wrap((fuel - 1)))
        } else if (op == 142) {
            if (head(tail(ins)) == d) {
                None
            } else {
                xa_be_x64_peep_dead_after_p(d, tail(xs), al_wrap((fuel - 1)))
            }
        } else {
            None
        }
    }
}

/// Try to eliminate `(189 d s)` + `(1 r d)` (e.g. `tzcnt rsi, rcx; mov rcx, rsi`) by targeting `r` directly and
/// substituting straight-line uses of `d` -> `r` until `d` dies (ret/overwrite) before `r` is modified.
/// Returns the rewritten tail `(cons (list 189 r s) rest')` or nil.
// local
fn xa_be_x64_peep_tzcnt_coal(d: Val, s: Val, r: Val, rest: Val, fuel: i64, acc: Val) -> Val {
    if (rest.is_none() || (fuel <= 0)) {
        None
    } else {
        let ins = head(rest);
        let op = head(ins);
        if ((op == 21) && al_truthy(&(xa_be_x64_peep_dead_at_ret_p(d)))) {
            xa_rev_prepend(cons(ins, acc), tail(rest))
        } else if ((op == 0) ||
            (op == 5) ||
            (op == 6) ||
            (op == 7) ||
            (op == 8) ||
            (op == 9) ||
            (op == 59) ||
            (op == 60)) {
            None
        } else if ((op == 4) && (!(head(tail(ins)) == r))) {
            if (head(tail(ins)) == d) {
                xa_rev_prepend(acc, rest)
            } else {
                xa_be_x64_peep_tzcnt_coal(d, s, r, tail(rest), al_wrap((fuel - 1)), cons(ins, acc))
            }
        } else if (((op == 57) || (op == 58) || (op == 67)) &&
            (!(d == 1)) &&
            (!(r == 1)) &&
            (!(head(tail(ins)) == r)) &&
            (!(head(tail(ins)) == d))) {
            xa_be_x64_peep_tzcnt_coal(d, s, r, tail(rest), al_wrap((fuel - 1)), cons(ins, acc))
        } else if (((op == 34) || (op == 35) || (op == 36) || (op == 11) || (op == 12)) &&
            (!(head(tail(ins)) == r)) &&
            (!(head(tail(ins)) == d))) {
            xa_be_x64_peep_tzcnt_coal(d, s, r, tail(rest), al_wrap((fuel - 1)), cons(ins, acc))
        } else if ((op == 1) && (!(head(tail(ins)) == r)) && (!(head(tail(ins)) == d))) {
            let s2 = (if (nth(2, ins) == d) { r } else { nth(2, ins) });
            xa_be_x64_peep_tzcnt_coal(d, s, r, tail(rest), al_wrap((fuel - 1)), cons(vec![1, head(tail(ins)), s2], acc))
        } else if (((op == 23) || (op == 24) || (op == 25) || (op == 26) || (op == 27)) &&
            (!(head(tail(ins)) == r)) &&
            (!(head(tail(ins)) == d))) {
            let s2 = (if (nth(2, ins) == d) { r } else { nth(2, ins) });
            xa_be_x64_peep_tzcnt_coal(d, s, r, tail(rest), al_wrap((fuel - 1)), cons(vec![op, head(tail(ins)), s2], acc))
        } else if (((op == 188) || (op == 45)) && (!(nth(1, ins) == d)) && (!(nth(2, ins) == d))) {
            let sv = (if (nth(3, ins) == d) { r } else { nth(3, ins) });
            let nins = if pairp(tail(tail(tail(tail(ins))))) {
                vec![op, nth(1, ins), nth(2, ins), sv, nth(4, ins)]
            } else {
                vec![op, nth(1, ins), nth(2, ins), sv]
            };
            xa_be_x64_peep_tzcnt_coal(d, s, r, tail(rest), al_wrap((fuel - 1)), cons(nins, acc))
        } else if ((op == 148) && (!(head(tail(ins)) == r)) && (!(head(tail(ins)) == d))) {
            let b = (if (nth(2, ins) == d) { r } else { nth(2, ins) });
            let ix = (if (nth(3, ins) == d) { r } else { nth(3, ins) });
            if (ix == 4) {
                None
            } else {
                xa_be_x64_peep_tzcnt_coal(d, s, r, tail(rest), al_wrap((fuel - 1)), cons(vec![148, head(tail(ins)), b, ix, nth(4, ins), nth(5, ins)], acc))
            }
        } else {
            None
        }
    }
}

/// `(145 w d s)` arm: drop redundant movsx before narrow stores (or 8-bit `and 255`) by forwarding `s` directly.
pub fn xa_be_x64_peep_arm_145(ins: Val, r1: Val, ref_m: Val, safe_slot_min: Val, has_jtbl_p: Val, copy_m: Val, and_m: Val, slot_m: Val, const_m: Val, last_flags: Val, back_m: Val, edge_cm: Val, acc: Val) -> Val {
    let w = head(tail(ins));
    let d = nth(2, ins);
    let s = nth(3, ins);
    let sk = xa_be_x64_peep_145_skip(w, d, s, r1, acc, ref_m);
    if (!sk.is_none()) {
        xa_be_x64_peep_run_ex((if al_eq(sk, sym("drop2")) { tail(r1) } else { r1 }), ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, const_m, last_flags, back_m, edge_cm, acc)
    } else if (pairp(r1) &&
        (!(s == 4)) &&
        (!(s == 5)) &&
        al_truthy(&(xa_be_x64_peep_narrow_store_p(head(head(r1)), w))) &&
        (nth(3, head(r1)) == d) &&
        (!(nth(1, head(r1)) == d))) {
        let st_ins = head(r1);
        let nst = vec![head(st_ins), nth(1, st_ins), nth(2, st_ins), s];
        if al_truthy(&(xa_be_x64_peep_dead_after_p(d, tail(r1), 4))) {
            xa_be_x64_peep_run_ex(cons(nst, tail(r1)), ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, const_m, last_flags, back_m, edge_cm, acc)
        } else {
            let cm1 = (if copy_m.is_none() { None } else { xa_be_x64_peep_al_del_copy(d, copy_m, None) });
            let am1 = (if and_m.is_none() { None } else { xa_be_x64_peep_al_del_and(d, and_m, None) });
            let sm1 = xa_be_x64_peep_al_xfer_slot_reg(d, copy_m, slot_m);
            let km1 = (if const_m.is_none() { None } else { xa_be_x64_peep_al_del_const(d, const_m, None) });
            let lf1 = xa_be_x64_peep_flags_on_def(last_flags, d);
            xa_be_x64_peep_run_ex(cons(nst, tail(r1)), ref_m, safe_slot_min, has_jtbl_p, cm1, am1, sm1, km1, lf1, back_m, edge_cm, cons(ins, acc))
        }
    } else {
        let cm1 = (if copy_m.is_none() { None } else { xa_be_x64_peep_al_del_copy(d, copy_m, None) });
        let am1 = (if and_m.is_none() { None } else { xa_be_x64_peep_al_del_and(d, and_m, None) });
        let sm1 = xa_be_x64_peep_al_xfer_slot_reg(d, copy_m, slot_m);
        let km1 = (if const_m.is_none() { None } else { xa_be_x64_peep_al_del_const(d, const_m, None) });
        let lf1 = xa_be_x64_peep_flags_on_def(last_flags, d);
        xa_be_x64_peep_run_ex(r1, ref_m, safe_slot_min, has_jtbl_p, cm1, am1, sm1, km1, lf1, back_m, edge_cm, cons(ins, acc))
    }
}

/// `(189 d s)` arm: coalesce `(189 d s)` + `(1 r d)` into `(189 r s)` when `d` dies before `r` changes.
pub fn xa_be_x64_peep_arm_189(ins: Val, r1: Val, ref_m: Val, safe_slot_min: Val, has_jtbl_p: Val, copy_m: Val, and_m: Val, slot_m: Val, const_m: Val, last_flags: Val, back_m: Val, edge_cm: Val, acc: Val) -> Val {
    let d = head(tail(ins));
    let s = nth(2, ins);
    let coal = if (pairp(r1) &&
            (head(head(r1)) == 1) &&
            (nth(2, head(r1)) == d) &&
            al_truthy(&({
                let r = head(tail(head(r1)));
                ((!(r == d)) && ((!(r == 4)) && (!(r == 5))))
            }))) {
        xa_be_x64_peep_tzcnt_coal(d, s, head(tail(head(r1))), tail(r1), 12, None)
    } else {
        None
    };
    if (!coal.is_none()) {
        let r = head(tail(head(r1)));
        let acc0 = if (pairp(acc) &&
                (head(head(acc)) == 163) &&
                (head(tail(head(acc))) == d) &&
                (nth(2, head(acc)) == d)) {
            tail(acc)
        } else {
            acc
        };
        let acc1 = (if (r == s) { acc0 } else { cons(vec![163, r, r], acc0) });
        let cm1 = if copy_m.is_none() {
            None
        } else {
            xa_be_x64_peep_al_del_copy(r, xa_be_x64_peep_al_del_copy(d, copy_m, None), None)
        };
        let am1 = if and_m.is_none() {
            None
        } else {
            xa_be_x64_peep_al_del_and(r, xa_be_x64_peep_al_del_and(d, and_m, None), None)
        };
        let sm1 = if slot_m.is_none() {
            None
        } else {
            xa_be_x64_peep_al_del_slot_reg(r, xa_be_x64_peep_al_del_slot_reg(d, slot_m, None), None)
        };
        let km1 = if const_m.is_none() {
            None
        } else {
            xa_be_x64_peep_al_del_const(r, xa_be_x64_peep_al_del_const(d, const_m, None), None)
        };
        xa_be_x64_peep_run_ex(coal, ref_m, safe_slot_min, has_jtbl_p, cm1, am1, sm1, km1, None, back_m, edge_cm, cons(vec![189, r, s], acc1))
    } else {
        let cm1 = (if copy_m.is_none() { None } else { xa_be_x64_peep_al_del_copy(d, copy_m, None) });
        let am1 = (if and_m.is_none() { None } else { xa_be_x64_peep_al_del_and(d, and_m, None) });
        let sm1 = (if slot_m.is_none() { None } else { xa_be_x64_peep_al_del_slot_reg(d, slot_m, None) });
        let km1 = (if const_m.is_none() { None } else { xa_be_x64_peep_al_del_const(d, const_m, None) });
        xa_be_x64_peep_run_ex(r1, ref_m, safe_slot_min, has_jtbl_p, cm1, am1, sm1, km1, None, back_m, edge_cm, cons(ins, acc))
    }
}

/// Fold `(34 d k)` (`shl d, k`, k in 1..3) + optional `(11 d imm)` / `(14 t d imm)` + optional independent
/// stack reload `(2 tmp 5 off)` + `(148 dst b idx 0 disp2)` into one scaled `lea-sib` `(148 dst b d k disp)`
/// when `d` (and `t`) and flags are dead after the `lea-sib`. Returns `(cons emitted-list rest)` or nil.
// local
fn xa_be_x64_peep_fold_shl_leasib(ins: Val, r1: Val, ref_m: Val) -> Val {
    let d = head(tail(ins));
    let k = nth(2, ins);
    if (r1.is_none() || (!numberp(k)) || (k < 1) || (k > 3) || (d == 4) || (d == 5)) {
        None
    } else {
        let ins1 = head(r1);
        let op1 = head(ins1);
        if ((op1 == 148) && (nth(4, ins1) == 0)) {
            let dst = nth(1, ins1);
            let b = nth(2, ins1);
            let i = nth(3, ins1);
            let disp = nth(5, ins1);
            let other = (if ((i == d) && (!(b == d))) { b } else { (if ((b == d) && (!(i == d))) { i } else { -1 }) });
            let r2 = tail(r1);
            if ((other >= 0) &&
                (!((other == 5) && (disp < 0))) &&
                ((dst == d) || al_truthy(&(xa_be_x64_peep_dead_after_p(d, r2, 8)))) &&
                al_truthy(&(xa_be_x64_peep_flags_dead_next_p(r2, tail(ref_m), 16)))) {
                cons(vec![vec![148, dst, other, d, k, disp]], r2)
            } else {
                None
            }
        } else if (pairp(tail(r1)) &&
            (((op1 == 11) && (head(tail(ins1)) == d)) ||
                ((op1 == 14) && (nth(2, ins1) == d) && (!(head(tail(ins1)) == 4)) && (!(head(tail(ins1)) == 5))))) {
            let treg = head(tail(ins1));
            let imm = (if (op1 == 11) { nth(2, ins1) } else { nth(3, ins1) });
            let m1 = head(tail(r1));
            let skip_ld = (
                (head(m1) == 2) &&
                (
                    (nth(2, m1) == 5) &&
                    (
                        (!(head(tail(m1)) == d)) &&
                        ((!(head(tail(m1)) == treg)) && (pairp(tail(tail(r1))) && (head(head(tail(tail(r1)))) == 148)))
                    )
                )
            );
            let ins2 = (if al_truthy(&(skip_ld)) { head(tail(tail(r1))) } else { m1 });
            let r3 = (if al_truthy(&(skip_ld)) { tail(tail(tail(r1))) } else { tail(tail(r1)) });
            if (!((head(ins2) == 148) && (nth(4, ins2) == 0))) {
                None
            } else {
                let dst = nth(1, ins2);
                let b = nth(2, ins2);
                let i = nth(3, ins2);
                let sum_2 = (imm + nth(5, ins2));
                let other = (if ((i == treg) && (!(b == treg)) && (!(b == d))) { b } else { (if ((b == treg) && (!(i == treg)) && (!(i == d))) { i } else { -1 }) });
                if ((other >= 0) &&
                    al_truthy(&(xa_be_x64_i32_fits(sum_2))) &&
                    (!((other == 5) && (sum_2 < 0))) &&
                    ((!al_truthy(&(skip_ld))) || ((!(head(tail(m1)) == other)) && (!(head(tail(m1)) == dst)))) &&
                    ((dst == d) || al_truthy(&(xa_be_x64_peep_dead_after_p(d, r3, 8)))) &&
                    ((treg == d) || (dst == treg) || al_truthy(&(xa_be_x64_peep_dead_after_p(treg, r3, 8)))) &&
                    al_truthy(&(xa_be_x64_peep_flags_dead_next_p(r3, tail(ref_m), 16)))) {
                    cons(
                        if al_truthy(&(skip_ld)) {
                            vec![m1, vec![148, dst, other, d, k, sum_2]]
                        } else {
                            vec![vec![148, dst, other, d, k, sum_2]]
                        },
                        r3
                    )
                } else {
                    None
                }
            }
        } else {
            None
        }
    }
}

/// True when `(31 d 65535)` immediately after `(143 d base disp)` is dead because `d` only feeds a 16-bit/8-bit
/// store `(144/39 sb sd d)` (with `sb != d`) across up to 2 pure address instructions, then `d` and flags are dead.
// local
fn xa_be_x64_peep_u16_store_dead_mask_p(d: Val, xs: Val, ref_m: Val, fuel: i64) -> Val {
    if (xs.is_none() || (fuel <= 0)) {
        None
    } else {
        let ins = head(xs);
        let op = head(ins);
        if (((op == 144) || (op == 39)) && (nth(3, ins) == d) && (!(nth(1, ins) == d))) {
            if al_truthy(&(xa_be_x64_peep_dead_after_p(d, tail(xs), 10))) {
                xa_be_x64_peep_flags_dead_next_p(tail(xs), tail(ref_m), 32)
            } else {
                None
            }
        } else if (((op == 14) || (op == 148)) &&
            (!(nth(1, ins) == d)) &&
            (!(nth(2, ins) == d)) &&
            ((op == 14) || (!(nth(3, ins) == d)))) {
            xa_be_x64_peep_u16_store_dead_mask_p(d, tail(xs), ref_m, al_wrap((fuel - 1)))
        } else {
            None
        }
    }
}

/// `(143 d base disp)` arm: drop dead `(31 d 65535)` mask when `d` only feeds a 16-bit/8-bit store.
// local
fn xa_be_x64_peep_arm_143(ins: Val, r1: Val, ref_m: Val, safe_slot_min: Val, has_jtbl_p: Val, copy_m: Val, and_m: Val, slot_m: Val, const_m: Val, last_flags: Val, back_m: Val, edge_cm: Val, acc: Val) -> Val {
    let d = head(tail(ins));
    let drop_mask = if (!(d == 4)) {
        if (!(d == 5)) {
            if pairp(r1) {
                if (head(head(r1)) == 31) {
                    if (head(tail(head(r1))) == d) {
                        if (nth(2, head(r1)) == 65535) {
                            xa_be_x64_peep_u16_store_dead_mask_p(d, tail(r1), ref_m, 3)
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
    let cm1 = (if copy_m.is_none() { None } else { xa_be_x64_peep_al_del_copy(d, copy_m, None) });
    let am1 = (if and_m.is_none() { None } else { xa_be_x64_peep_al_del_and(d, and_m, None) });
    let sm1 = (if slot_m.is_none() { None } else { xa_be_x64_peep_al_del_slot_reg(d, slot_m, None) });
    let km1 = (if const_m.is_none() { None } else { xa_be_x64_peep_al_del_const(d, const_m, None) });
    let lf1 = xa_be_x64_peep_flags_on_def(last_flags, d);
    xa_be_x64_peep_run_ex((if al_truthy(&(drop_mask)) { tail(r1) } else { r1 }), ref_m, safe_slot_min, has_jtbl_p, cm1, am1, sm1, km1, lf1, back_m, edge_cm, cons(ins, acc))
}

/// `(34 d k)` arm: fold shift + optional add/lea + optional stack reload + scale-0 `lea-sib` into one scaled `lea-sib`.
// local
fn xa_be_x64_peep_arm_34(ins: Val, r1: Val, ref_m: Val, safe_slot_min: Val, has_jtbl_p: Val, copy_m: Val, and_m: Val, slot_m: Val, const_m: Val, last_flags: Val, back_m: Val, edge_cm: Val, acc: Val) -> Val {
    let fl = xa_be_x64_peep_fold_shl_leasib(ins, r1, ref_m);
    if (!fl.is_none()) {
        xa_be_x64_peep_run_ex(xa_append_fast(head(fl), tail(fl)), ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, const_m, last_flags, back_m, edge_cm, acc)
    } else {
        let d = head(tail(ins));
        let cm1 = (if copy_m.is_none() { None } else { xa_be_x64_peep_al_del_copy(d, copy_m, None) });
        let am1 = (if and_m.is_none() { None } else { xa_be_x64_peep_al_del_and(d, and_m, None) });
        let sm1 = (if slot_m.is_none() { None } else { xa_be_x64_peep_al_del_slot_reg(d, slot_m, None) });
        let km1 = (if const_m.is_none() { None } else { xa_be_x64_peep_al_del_const(d, const_m, None) });
        xa_be_x64_peep_run_ex(r1, ref_m, safe_slot_min, has_jtbl_p, cm1, am1, sm1, km1, None, back_m, edge_cm, cons(ins, acc))
    }
}

/// Continuation of `xa-be-x64-peep-run-ex-tail`: remaining opcode arms.
pub fn xa_be_x64_peep_run_ex_tail_b(ins: Val, op: Val, r1: Val, ref_m: Val, safe_slot_min: Val, has_jtbl_p: Val, copy_m: Val, and_m: Val, slot_m: Val, const_m: Val, last_flags: Val, back_m: Val, edge_cm: Val, acc: Val) -> Val {
    match op {
        76 => {
            let d = nth(2, ins);
            let cm1 = (if copy_m.is_none() { None } else { xa_be_x64_peep_al_del_copy(d, copy_m, None) });
            let am1 = (if and_m.is_none() { None } else { xa_be_x64_peep_al_del_and(d, and_m, None) });
            let sm1 = (if slot_m.is_none() { None } else { xa_be_x64_peep_al_del_slot_reg(d, slot_m, None) });
            let km1 = (if const_m.is_none() { None } else { xa_be_x64_peep_al_del_const(d, const_m, None) });
            let lf1 = xa_be_x64_peep_flags_on_def(last_flags, d);
            xa_be_x64_peep_run_ex(r1, ref_m, safe_slot_min, has_jtbl_p, cm1, am1, sm1, km1, lf1, back_m, edge_cm, cons(ins, acc))
        }
        140 => {
            let d = nth(2, ins);
            let cm1 = (if copy_m.is_none() { None } else { xa_be_x64_peep_al_del_copy(d, copy_m, None) });
            let am1 = (if and_m.is_none() { None } else { xa_be_x64_peep_al_del_and(d, and_m, None) });
            let sm1 = (if slot_m.is_none() { None } else { xa_be_x64_peep_al_del_slot_reg(d, slot_m, None) });
            let km1 = (if const_m.is_none() { None } else { xa_be_x64_peep_al_del_const(d, const_m, None) });
            let lf0 = xa_be_x64_peep_flags_on_def(last_flags, d);
            if (pairp(r1) && (head(head(r1)) == 141) && (nth(1, head(r1)) == d) && (!(d == 4)) && (!(d == 5))) {
                xa_be_x64_peep_run_ex(tail(r1), ref_m, safe_slot_min, has_jtbl_p, cm1, am1, sm1, km1, vec![sym("setcc"), lf0, d, head(tail(ins))], back_m, edge_cm, cons(head(r1), cons(ins, acc)))
            } else {
                xa_be_x64_peep_run_ex(r1, ref_m, safe_slot_min, has_jtbl_p, cm1, am1, sm1, km1, lf0, back_m, edge_cm, cons(ins, acc))
            }
        }
        150 => {
            let off = head(tail(ins));
            let imm = nth(2, ins);
            if ((off == 224) && (imm == 0)) {
                if (!(xa_be_x64_peep_al_get(-1, const_m)).is_none()) {
                    xa_be_x64_peep_run_ex(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, const_m, last_flags, back_m, edge_cm, acc)
                } else {
                    xa_be_x64_peep_run_ex(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, cons(cons(-1, true), const_m), last_flags, back_m, edge_cm, cons(ins, acc))
                }
            } else if ((off >= 217) && (off <= 231)) {
                let km1 = (if const_m.is_none() { None } else { xa_be_x64_peep_al_del_const(-1, const_m, None) });
                xa_be_x64_peep_run_ex(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, km1, last_flags, back_m, edge_cm, cons(ins, acc))
            } else {
                xa_be_x64_peep_run_ex(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, const_m, last_flags, back_m, edge_cm, cons(ins, acc))
            }
        }
        71 => {
            let off = head(tail(ins));
            let r = nth(2, ins);
            if ((off == 224) && (!const_m.is_none()) && (xa_be_x64_peep_al_get(r, const_m) == 0)) {
                let km1 = if (!(xa_be_x64_peep_al_get(-1, const_m)).is_none()) {
                    const_m
                } else {
                    cons(cons(-1, true), const_m)
                };
                xa_be_x64_peep_run_ex(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, km1, last_flags, back_m, edge_cm, cons(ins, acc))
            } else if ((off >= 217) && (off <= 231)) {
                let km1 = (if const_m.is_none() { None } else { xa_be_x64_peep_al_del_const(-1, const_m, None) });
                xa_be_x64_peep_run_ex(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, km1, last_flags, back_m, edge_cm, cons(ins, acc))
            } else {
                xa_be_x64_peep_run_ex(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, const_m, last_flags, back_m, edge_cm, cons(ins, acc))
            }
        }
        17 => {
            let cm1 = (if copy_m.is_none() { None } else { xa_be_x64_peep_al_del_copy(11, copy_m, None) });
            let am1 = (if and_m.is_none() { None } else { xa_be_x64_peep_al_del_and(11, and_m, None) });
            let sm1 = (if slot_m.is_none() { None } else { xa_be_x64_peep_al_del_slot_reg(11, slot_m, None) });
            let km1 = (if const_m.is_none() { None } else { xa_be_x64_peep_al_del_const(11, const_m, None) });
            let lf1 = xa_be_x64_peep_flags_on_def(last_flags, 11);
            xa_be_x64_peep_run_ex(r1, ref_m, safe_slot_min, has_jtbl_p, cm1, am1, sm1, km1, lf1, back_m, edge_cm, cons(ins, acc))
        }
        79 | 94 | 95 | 97 | 114 | 168 | 196 | 197 | 210 => {
            xa_be_x64_peep_run_ex(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, const_m, last_flags, back_m, edge_cm, cons(ins, acc))
        }
        41 | 43 | 45 | 188 | 211 | 248 => {
            let km1 = (if const_m.is_none() { None } else { xa_be_x64_peep_al_del_const(-1, const_m, None) });
            if ((head(tail(ins)) == 5) || (nth(2, ins) == 5)) {
                xa_be_x64_peep_run_ex(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, None, km1, last_flags, back_m, edge_cm, cons(ins, acc))
            } else {
                xa_be_x64_peep_run_ex(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, km1, last_flags, back_m, edge_cm, cons(ins, acc))
            }
        }
        142 => {
            let base = head(tail(ins));
            let off = nth(2, ins);
            if (!(base == 5)) {
                let km1 = (if const_m.is_none() { None } else { xa_be_x64_peep_al_del_const(-1, const_m, None) });
                xa_be_x64_peep_run_ex(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, km1, last_flags, back_m, edge_cm, cons(ins, acc))
            } else if ((off < 0) && (off >= safe_slot_min)) {
                let sm1 = (if slot_m.is_none() { None } else { xa_be_x64_peep_al_del_slot_overlap(off, 8, slot_m, None) });
                xa_be_x64_peep_run_ex(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, sm1, const_m, last_flags, back_m, edge_cm, cons(ins, acc))
            } else {
                xa_be_x64_peep_run_ex(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, None, const_m, last_flags, back_m, edge_cm, cons(ins, acc))
            }
        }
        39 | 136 | 144 | 96 | 98 | 115 => {
            if (!(head(tail(ins)) == 5)) {
                let km1 = (if const_m.is_none() { None } else { xa_be_x64_peep_al_del_const(-1, const_m, None) });
                xa_be_x64_peep_run_ex(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, km1, last_flags, back_m, edge_cm, cons(ins, acc))
            } else {
                xa_be_x64_peep_run_ex(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, None, const_m, last_flags, back_m, edge_cm, cons(ins, acc))
            }
        }
        25 | 26 | 27 | 31 | 32 | 33 => {
            let d = head(tail(ins));
            let cm1 = (if copy_m.is_none() { None } else { xa_be_x64_peep_al_del_copy(d, copy_m, None) });
            let am1 = (if and_m.is_none() { None } else { xa_be_x64_peep_al_del_and(d, and_m, None) });
            let sm1 = (if slot_m.is_none() { None } else { xa_be_x64_peep_al_del_slot_reg(d, slot_m, None) });
            let zself = ((op == 27) && (d == nth(2, ins)));
            let km0 = (if const_m.is_none() { None } else { xa_be_x64_peep_al_del_const(d, const_m, None) });
            let km1 = (if (al_truthy(&(zself)) && (!(d == 4)) && (!(d == 5))) { cons(cons(d, 0), km0) } else { km0 });
            xa_be_x64_peep_run_ex(r1, ref_m, safe_slot_min, has_jtbl_p, cm1, am1, sm1, km1, (if al_truthy(&(xa_peep_nop_p(ins))) { None } else { cons(sym("logic"), d) }), back_m, edge_cm, cons((if al_truthy(&(zself)) { vec![163, d, d] } else { ins }), acc))
        }
        11 | 12 => {
            xa_be_x64_peep_arm_11_12(ins, op, r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, const_m, last_flags, back_m, edge_cm, acc)
        }
        143 => {
            xa_be_x64_peep_arm_143(ins, r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, const_m, last_flags, back_m, edge_cm, acc)
        }
        16 | 38 | 40 | 42 | 44 | 187 | 245 | 246 | 247 | 56 | 70 | 80 | 84 | 93 | 120 | 132 | 135 | 141 => {
            let d = head(tail(ins));
            let cm1 = (if copy_m.is_none() { None } else { xa_be_x64_peep_al_del_copy(d, copy_m, None) });
            let am1 = (if and_m.is_none() { None } else { xa_be_x64_peep_al_del_and(d, and_m, None) });
            let sm1 = (if slot_m.is_none() { None } else { xa_be_x64_peep_al_del_slot_reg(d, slot_m, None) });
            let km1 = (if const_m.is_none() { None } else { xa_be_x64_peep_al_del_const(d, const_m, None) });
            let lf1 = xa_be_x64_peep_flags_on_def(last_flags, d);
            xa_be_x64_peep_run_ex(r1, ref_m, safe_slot_min, has_jtbl_p, cm1, am1, sm1, km1, lf1, back_m, edge_cm, cons(ins, acc))
        }
        77 => {
            let d = head(tail(ins));
            let s = nth(2, ins);
            let imm = nth(3, ins);
            let sc = if ((!(d == 4)) &&
                    (!(d == 5)) &&
                    (!(s == 4)) &&
                    (!(s == 5)) &&
                    (!((s & 7) == 4)) &&
                    al_truthy(&(xa_be_x64_peep_flags_dead_next_p(r1, tail(ref_m), 8)))) {
                xa_be_x64_mul_lea_sc(imm)
            } else {
                0
            };
            if (sc > 0) {
                xa_be_x64_peep_run_ex(cons(vec![148, d, s, s, sc, 0], r1), ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, const_m, last_flags, back_m, edge_cm, acc)
            } else {
                let cm1 = (if copy_m.is_none() { None } else { xa_be_x64_peep_al_del_copy(d, copy_m, None) });
                let am1 = (if and_m.is_none() { None } else { xa_be_x64_peep_al_del_and(d, and_m, None) });
                let sm1 = xa_be_x64_peep_al_xfer_slot_reg(d, copy_m, slot_m);
                let km1 = (if const_m.is_none() { None } else { xa_be_x64_peep_al_del_const(d, const_m, None) });
                xa_be_x64_peep_run_ex(r1, ref_m, safe_slot_min, has_jtbl_p, cm1, am1, sm1, km1, None, back_m, edge_cm, cons(ins, acc))
            }
        }
        189 => {
            xa_be_x64_peep_arm_189(ins, r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, const_m, last_flags, back_m, edge_cm, acc)
        }
        34 => {
            xa_be_x64_peep_arm_34(ins, r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, const_m, last_flags, back_m, edge_cm, acc)
        }
        23 | 24 | 29 | 30 | 35 | 36 | 37 | 57 | 58 | 61 | 62 | 67 | 69 | 78 | 137 | 183 | 138 | 207 | 139 | 163 => {
            let d = head(tail(ins));
            let cm1 = (if copy_m.is_none() { None } else { xa_be_x64_peep_al_del_copy(d, copy_m, None) });
            let am1 = (if and_m.is_none() { None } else { xa_be_x64_peep_al_del_and(d, and_m, None) });
            let sm1 = xa_be_x64_peep_al_xfer_slot_reg(d, copy_m, slot_m);
            let km0 = (if const_m.is_none() { None } else { xa_be_x64_peep_al_del_const(d, const_m, None) });
            let km1 = if ((op == 163) && (d == nth(2, ins)) && (!(d == 4)) && (!(d == 5))) {
                cons(cons(d, 0), km0)
            } else {
                km0
            };
            xa_be_x64_peep_run_ex(r1, ref_m, safe_slot_min, has_jtbl_p, cm1, am1, sm1, km1, None, back_m, edge_cm, cons(ins, acc))
        }
        9 => {
            let tgt = head(tail(ins));
            let sv_hit = al_or(
                xa_be_x64_peep_rt_sv_p(tgt),
                || if vecp(back_m) {
                    if (back_m.len() > 3) {
                        {
                            let svm = back_m[3];
                            ((!svm.is_none()) && svm.contains_key(tgt))
                        }
                    } else {
                        None
                    }
                } else {
                    None
                }
            );
            let km1 = (if al_truthy(&(sv_hit)) { vec![cons(-1, true)] } else { None });
            xa_be_x64_peep_run_ex(r1, ref_m, safe_slot_min, has_jtbl_p, None, None, None, km1, None, back_m, edge_cm, cons(ins, acc))
        }
        _ => {
            xa_be_x64_peep_run_ex(r1, ref_m, safe_slot_min, has_jtbl_p, None, None, None, None, None, back_m, edge_cm, cons(ins, acc))
        }
    }
}

/// `(0 lbl)` arm: drop unreferenced local labels and refresh alias/const/slot state at join points from edge records.
pub fn xa_be_x64_peep_arm_0(ins: Val, r1: Val, ref_m: Val, safe_slot_min: Val, has_jtbl_p: Val, copy_m: Val, and_m: Val, slot_m: Val, const_m: Val, last_flags: Val, back_m: Val, edge_cm: Val, acc: Val) -> Val {
    let lbl = head(tail(ins));
    let fall_p = if pairp(acc) {
        {
            let pop = head(head(acc));
            (!((pop == 7) || (pop == 8) || (pop == 21) || (pop == 60)))
        }
    } else {
        None
    };
    let acc1 = xa_be_x64_peep_trim_acc_lbl(acc, lbl);
    let bm = xa_be_x64_peep_cfg_bm(back_m);
    if ((!al_truthy(&(has_jtbl_p))) &&
        al_truthy(&(xa_be_x64_peep_local_lbl_p(lbl))) &&
        (!head(ref_m).contains_key(lbl))) {
        xa_be_x64_peep_run_ex(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, const_m, last_flags, back_m, edge_cm, cons(ins, acc1))
    } else if ((!bm.is_none()) &&
        (!bm.contains_key(lbl)) &&
        al_truthy(&(xa_be_x64_peep_local_lbl_p(lbl))) &&
        edge_cm.contains_key(lbl)) {
        let ec = edge_cm.get(lbl);
        let ec_cm = nth(0, ec);
        let ec_sm = nth(1, ec);
        let ec_km = nth(2, ec);
        let cm_in = (if al_truthy(&(fall_p)) { xa_be_x64_peep_al_isect(copy_m, ec_cm, None) } else { ec_cm });
        let sm_in = (if al_truthy(&(fall_p)) { xa_be_x64_peep_al_isect(slot_m, ec_sm, None) } else { ec_sm });
        let km_in = (if al_truthy(&(fall_p)) { xa_be_x64_peep_al_isect(const_m, ec_km, None) } else { ec_km });
        xa_be_x64_peep_run_ex(r1, ref_m, safe_slot_min, has_jtbl_p, cm_in, None, sm_in, km_in, None, back_m, edge_cm, cons(ins, acc1))
    } else if (vecp(back_m) &&
        al_truthy(&(xa_be_x64_peep_local_lbl_p(lbl))) &&
        (!back_m[2].contains_key(lbl))) {
        let fact = back_m[1].get(lbl);
        let ps = (if (pairp(fact) && al_eq(head(fact), sym("slot"))) { tail(fact) } else { None });
        let sm_in = if (pairp(ps) &&
                (head(ps) >= safe_slot_min) &&
                ((!al_truthy(&(fall_p))) ||
                    al_truthy(&({
                        let h = xa_be_x64_peep_al_get(head(ps), slot_m);
                        ((!h.is_none()) && (h == tail(ps)))
                    })))) {
            vec![ps]
        } else {
            None
        };
        let pc = (if (pairp(fact) && al_eq(head(fact), sym("copy"))) { tail(fact) } else { None });
        let cm_in = if (pairp(pc) &&
                ((!al_truthy(&(fall_p))) ||
                    al_truthy(&({
                        let h1 = xa_be_x64_peep_al_get(head(pc), copy_m);
                        let h2 = xa_be_x64_peep_al_get(tail(pc), copy_m);
                        (((!h1.is_none()) && (h1 == tail(pc))) || ((!h2.is_none()) && (h2 == head(pc))))
                    })))) {
            vec![pc]
        } else {
            None
        };
        xa_be_x64_peep_run_ex(r1, ref_m, safe_slot_min, has_jtbl_p, cm_in, None, sm_in, None, None, back_m, edge_cm, cons(ins, acc1))
    } else {
        xa_be_x64_peep_run_ex(r1, ref_m, safe_slot_min, has_jtbl_p, None, None, None, None, None, back_m, edge_cm, cons(ins, acc1))
    }
}

/// `(1 d s)` mov-rr arm: see earlier commit for full behavior comment.
pub fn xa_be_x64_peep_arm_1(ins: Val, r1: Val, ref_m: Val, safe_slot_min: Val, has_jtbl_p: Val, copy_m: Val, and_m: Val, slot_m: Val, const_m: Val, last_flags: Val, back_m: Val, edge_cm: Val, acc: Val) -> Val {
    let d = head(tail(ins));
    let s = nth(2, ins);
    let sc = (if const_m.is_none() { None } else { xa_be_x64_peep_al_get(s, const_m) });
    let fcl = if (pairp(r1) && (!(d == 4)) && (!(d == 5)) && (!(d == s))) {
        xa_be_x64_peep_fold_lea_load(vec![14, d, s, 0], head(r1))
    } else {
        None
    };
    let cs = (if fcl.is_none() { xa_be_x64_peep_try_comm_swap(d, s, r1, ref_m) } else { None });
    if (d == s) {
        xa_be_x64_peep_run_ex(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, const_m, last_flags, back_m, edge_cm, acc)
    } else if (!fcl.is_none()) {
        xa_be_x64_peep_run_ex(cons(fcl, tail(r1)), ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, const_m, last_flags, back_m, edge_cm, acc)
    } else if (!cs.is_none()) {
        xa_be_x64_peep_run_ex(cons(cs, tail(tail(r1))), ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, const_m, last_flags, back_m, edge_cm, acc)
    } else if ((!(d == 4)) &&
        (!(d == 5)) &&
        (!(d == 11)) &&
        (!(s == 4)) &&
        (!(s == 5)) &&
        (!(s == 11)) &&
        (!(d == s)) &&
        pairp(r1) &&
        (head(head(r1)) == 2) &&
        (head(tail(head(r1))) == 11) &&
        (nth(2, head(r1)) == 5) &&
        pairp(tail(r1)) &&
        al_truthy(&({
            let i2 = head(tail(r1));
            if ((head(i2) == 23) ||
                    (head(i2) == 25) ||
                    (head(i2) == 26) ||
                    (head(i2) == 27) ||
                    (head(i2) == 37)) {
                if (head(tail(i2)) == d) {
                    (if (nth(2, i2) == 11) { xa_be_x64_peep_dead_after_p(11, tail(tail(r1)), 10) } else { None })
                } else {
                    None
                }
            } else {
                None
            }
        }))) {
        let ld = head(r1);
        let alu = head(tail(r1));
        let r3 = tail(tail(r1));
        xa_be_x64_peep_run_ex(cons(vec![2, d, 5, nth(3, ld)], cons(vec![head(alu), d, s], r3)), ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, const_m, last_flags, back_m, edge_cm, acc)
    } else if ((s == 11) &&
        (!(d == 4)) &&
        (!(d == 5)) &&
        (!(d == 11)) &&
        pairp(r1) &&
        (head(head(r1)) == 33) &&
        (nth(1, head(r1)) == d) &&
        pairp(tail(r1)) &&
        (head(head(tail(r1))) == 190) &&
        al_truthy(&({
            let rmw = head(tail(r1));
            if (nth(3, rmw) == d) {
                if (!(nth(1, rmw) == d)) {
                    if (!(nth(2, rmw) == d)) {
                        if (!(nth(1, rmw) == 11)) {
                            if (!(nth(2, rmw) == 11)) {
                                if al_truthy(&(xa_be_x64_peep_dead_after_p(d, tail(tail(r1)), 6))) {
                                    xa_be_x64_peep_dead_after_p(11, tail(tail(r1)), 6)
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
        }))) {
        let xor_i = head(r1);
        let rmw = head(tail(r1));
        let nxor = vec![33, 11, nth(2, xor_i)];
        let nrmw = vec![190, nth(1, rmw), nth(2, rmw), 11, nth(4, rmw), nth(5, rmw)];
        xa_be_x64_peep_run_ex(cons(nxor, cons(nrmw, tail(tail(r1)))), ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, const_m, last_flags, back_m, edge_cm, acc)
    } else if ((!(d == 4)) &&
        (!(d == 5)) &&
        pairp(r1) &&
        al_truthy(&(xa_be_x64_peep_overwrites_gpr_p(head(r1), d)))) {
        xa_be_x64_peep_run_ex(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, const_m, last_flags, back_m, edge_cm, acc)
    } else if (pairp(r1) && (head(head(r1)) == 31) && (nth(1, head(r1)) == d)) {
        let ins1 = head(r1);
        let imm = nth(2, ins1);
        let r2 = tail(r1);
        let cur_and = (if and_m.is_none() { None } else { xa_be_x64_peep_al_get(d, and_m) });
        let next_cmp_p = if (!cur_and.is_none()) {
            if (head(cur_and) == s) {
                if (tail(cur_and) == imm) {
                    if pairp(r2) {
                        {
                            let op2 = head(head(r2));
                            (
                                ((op2 == 10) && (nth(1, head(r2)) == d)) ||
                                ((op2 == 22) && ((nth(1, head(r2)) == d) || (nth(2, head(r2)) == d)))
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
        };
        if al_truthy(&(next_cmp_p)) {
            xa_be_x64_peep_run_ex(r2, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, const_m, None, back_m, edge_cm, acc)
        } else {
            let cm1 = (if copy_m.is_none() { None } else { xa_be_x64_peep_al_del_copy(d, copy_m, None) });
            let am1 = cons(
                cons(d, cons(s, imm)),
                (if and_m.is_none() { None } else { xa_be_x64_peep_al_del_and(d, and_m, None) })
            );
            let sm1 = xa_be_x64_peep_al_xfer_slot_reg(d, copy_m, slot_m);
            let km1 = (if const_m.is_none() { None } else { xa_be_x64_peep_al_del_const(d, const_m, None) });
            xa_be_x64_peep_run_ex(r2, ref_m, safe_slot_min, has_jtbl_p, cm1, am1, sm1, km1, cons(sym("logic"), d), back_m, edge_cm, cons(ins1, cons(ins, acc)))
        }
    } else if ((!copy_m.is_none()) &&
        al_truthy(&({
            let c1 = xa_be_x64_peep_al_get(d, copy_m);
            let c2 = xa_be_x64_peep_al_get(s, copy_m);
            (((!c1.is_none()) && (c1 == s)) || ((!c2.is_none()) && (c2 == d)))
        }))) {
        xa_be_x64_peep_run_ex(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, const_m, last_flags, back_m, edge_cm, acc)
    } else if ((!(d == 4)) &&
        (!(d == 5)) &&
        numberp(sc) &&
        al_truthy(&(xa_be_x64_i32_fits(sc))) &&
        (!(al_truthy(&(xa_be_x64_peep_feeds_fx_guard_p(d, r1, 4))))) &&
        (!(al_truthy(&(xa_be_x64_peep_pred_copy_p(d, s, r1, copy_m, back_m)))))) {
        xa_be_x64_peep_run_ex(cons(vec![4, d, sc], r1), ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, const_m, last_flags, back_m, edge_cm, acc)
    } else if ((!(d == 4)) &&
        (!(s == 4)) &&
        (!(d == 5)) &&
        (!(s == 5)) &&
        pairp(r1) &&
        ((head(head(r1)) == 11) || (head(head(r1)) == 12)) &&
        (nth(1, head(r1)) == d) &&
        al_truthy(&({
            let disp = (if (head(head(r1)) == 11) { nth(2, head(r1)) } else { al_wrap((0 - nth(2, head(r1)))) });
            if al_truthy(&(xa_be_x64_i32_fits(disp))) {
                xa_be_x64_peep_flags_dead_next_p(tail(r1), tail(ref_m), 16)
            } else {
                None
            }
        }))) {
        let disp = (if (head(head(r1)) == 11) { nth(2, head(r1)) } else { al_wrap((0 - nth(2, head(r1)))) });
        if (disp == 0) {
            xa_be_x64_peep_run_ex(cons(ins, tail(r1)), ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, const_m, last_flags, back_m, edge_cm, acc)
        } else {
            let cm_post = (if copy_m.is_none() { None } else { xa_be_x64_peep_al_del_copy(d, copy_m, None) });
            xa_be_x64_peep_run_ex(cons(vec![14, d, s, disp], tail(r1)), ref_m, safe_slot_min, has_jtbl_p, cm_post, and_m, slot_m, const_m, last_flags, back_m, edge_cm, acc)
        }
    } else if ((!(d == 4)) &&
        (!(s == 4)) &&
        (!(d == 5)) &&
        (!(s == 5)) &&
        pairp(r1) &&
        (head(head(r1)) == 23) &&
        (nth(1, head(r1)) == d) &&
        al_truthy(&({
            let raw_r2 = nth(2, head(r1));
            let cm_d = (if copy_m.is_none() { None } else { xa_be_x64_peep_al_del_copy(d, copy_m, None) });
            let r2 = xa_be_x64_peep_copy_root(raw_r2, cm_d, 4);
            if (!(raw_r2 == d)) {
                if (!(r2 == d)) {
                    if (!(r2 == 4)) {
                        if (!(r2 == 5)) {
                            if ((!((r2 & 7) == 4)) || (!((s & 7) == 4))) {
                                xa_be_x64_peep_flags_dead_next_p(tail(r1), tail(ref_m), 8)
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
        }))) {
        let cm_d = (if copy_m.is_none() { None } else { xa_be_x64_peep_al_del_copy(d, copy_m, None) });
        let r2 = xa_be_x64_peep_copy_root(nth(2, head(r1)), cm_d, 4);
        let swp = ((r2 & 7) == 4);
        let lb = (if al_truthy(&(swp)) { r2 } else { s });
        let li = (if al_truthy(&(swp)) { s } else { r2 });
        xa_be_x64_peep_run_ex(cons(vec![148, d, lb, li, 0, 0], tail(r1)), ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, const_m, last_flags, back_m, edge_cm, acc)
    } else if ((!(d == 4)) &&
        (!(s == 4)) &&
        (!(d == 5)) &&
        (!(s == 5)) &&
        (!((s & 7) == 4)) &&
        pairp(r1) &&
        (head(head(r1)) == 34) &&
        (nth(1, head(r1)) == d) &&
        (nth(2, head(r1)) == 1) &&
        al_truthy(&(xa_be_x64_peep_flags_dead_next_p(tail(r1), tail(ref_m), 8)))) {
        xa_be_x64_peep_run_ex(cons(vec![148, d, s, s, 0, 0], tail(r1)), ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, const_m, last_flags, back_m, edge_cm, acc)
    } else {
        let cm0 = (if copy_m.is_none() { None } else { xa_be_x64_peep_al_del_copy(d, copy_m, None) });
        let cm1 = (if ((d == 4) || (d == 5) || (s == 4) || (s == 5)) { cm0 } else { cons(cons(d, s), cm0) });
        let am1 = (if and_m.is_none() { None } else { xa_be_x64_peep_al_del_and(d, and_m, None) });
        let sm1 = xa_be_x64_peep_al_xfer_slot_reg(d, copy_m, slot_m);
        let km1 = (if const_m.is_none() { None } else { xa_be_x64_peep_al_del_const(d, const_m, None) });
        let lf1 = xa_be_x64_peep_flags_on_def(last_flags, d);
        xa_be_x64_peep_run_ex(r1, ref_m, safe_slot_min, has_jtbl_p, cm1, am1, sm1, km1, lf1, back_m, edge_cm, cons(ins, acc))
    }
}

/// `(2 r base off)` load arm.
pub fn xa_be_x64_peep_arm_2(ins: Val, r1: Val, ref_m: Val, safe_slot_min: Val, has_jtbl_p: Val, copy_m: Val, and_m: Val, slot_m: Val, const_m: Val, last_flags: Val, back_m: Val, edge_cm: Val, acc: Val) -> Val {
    let r = head(tail(ins));
    let base = nth(2, ins);
    let off = nth(3, ins);
    let sp_p = ((base == 5) && ((off < 0) && (off >= safe_slot_min)));
    let cached = if (al_truthy(&(sp_p)) && (!slot_m.is_none())) {
        xa_be_x64_peep_al_get(off, slot_m)
    } else {
        None
    };
    if ((!cached.is_none()) && (cached == r)) {
        xa_be_x64_peep_run_ex(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, const_m, last_flags, back_m, edge_cm, acc)
    } else if (!cached.is_none()) {
        xa_be_x64_peep_run_ex(cons(vec![1, r, cached], r1), ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, const_m, last_flags, back_m, edge_cm, acc)
    } else {
        let cm1 = (if copy_m.is_none() { None } else { xa_be_x64_peep_al_del_copy(r, copy_m, None) });
        let am1 = (if and_m.is_none() { None } else { xa_be_x64_peep_al_del_and(r, and_m, None) });
        let sm0 = xa_be_x64_peep_al_xfer_slot_reg(r, copy_m, if (al_truthy(&(sp_p)) && (!slot_m.is_none())) {
            xa_be_x64_peep_al_del_slot_off(off, slot_m, None)
        } else {
            slot_m
        });
        let sm1 = (if (al_truthy(&(sp_p)) && (!(r == 5))) { cons(cons(off, r), sm0) } else { sm0 });
        let km1 = (if const_m.is_none() { None } else { xa_be_x64_peep_al_del_const(r, const_m, None) });
        let lf1 = xa_be_x64_peep_flags_on_def(last_flags, r);
        xa_be_x64_peep_run_ex(r1, ref_m, safe_slot_min, has_jtbl_p, cm1, am1, sm1, km1, lf1, back_m, edge_cm, cons(ins, acc))
    }
}

/// `(5 cc tgt)` jcc arm.
pub fn xa_be_x64_peep_arm_5(ins: Val, r1: Val, ref_m: Val, safe_slot_min: Val, has_jtbl_p: Val, copy_m: Val, and_m: Val, slot_m: Val, const_m: Val, last_flags: Val, back_m: Val, edge_cm: Val, acc: Val) -> Val {
    let cc = head(tail(ins));
    let tgt = nth(2, ins);
    let jtbl_fn_p = if al_truthy(&(has_jtbl_p)) {
        has_jtbl_p
    } else {
        al_or(
            if vecp(back_m) {
                if (back_m.len() > 2) {
                    {
                        let r0 = back_m[2];
                        ((!r0.is_none()) && (r0.len() > 0))
                    }
                } else {
                    None
                }
            } else {
                None
            },
            || (vecp(back_m) && ((back_m.len() > 4) && (!back_m[4].is_none())))
        )
    };
    let st_jcc = if ((!al_truthy(&(jtbl_fn_p))) && al_truthy(&(xa_be_x64_peep_local_lbl_p(tgt)))) {
        xa_be_x64_peep_static_jcc(cc, last_flags, const_m)
    } else {
        None
    };
    if al_eq(st_jcc, sym("not-taken")) {
        let acc1 = xa_be_x64_peep_trim_dead_cmp(acc, r1, tail(ref_m));
        xa_be_x64_peep_run_ex(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, const_m, (if al_eq(acc1, acc) { last_flags } else { None }), back_m, edge_cm, acc1)
    } else if al_eq(st_jcc, sym("taken")) {
        if al_truthy(&(xa_be_x64_peep_leading_lbl_p(r1, tgt))) {
            xa_be_x64_peep_run_ex(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, const_m, last_flags, back_m, edge_cm, acc)
        } else {
            let ecm1 = xa_be_x64_peep_record_edge_ex(tgt, copy_m, slot_m, const_m, back_m, edge_cm);
            xa_be_x64_peep_run_ex(xa_be_x64_peep_skip_dead_to_lbl(r1), ref_m, safe_slot_min, has_jtbl_p, None, None, None, None, None, back_m, ecm1, cons(vec![7, tgt], acc))
        }
    } else {
        let r1s = (if al_truthy(&(has_jtbl_p)) { r1 } else { xa_be_x64_peep_skip_unref_lbls(r1, ref_m) });
        if al_truthy(&(xa_be_x64_peep_leading_lbl_p(r1, tgt))) {
            xa_be_x64_peep_run_ex(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, const_m, last_flags, back_m, edge_cm, acc)
        } else if (pairp(r1s) &&
            (head(head(r1s)) == 7) &&
            al_truthy(&(xa_be_x64_peep_local_lbl_p(nth(1, head(r1s))))) &&
            al_truthy(&(xa_be_x64_peep_leading_lbl_p(tail(r1s), tgt)))) {
            let bc = xa_be_x64_peep_branch_consts(cc, last_flags, const_m);
            let tk_km = head(bc);
            let fl_km = tail(bc);
            let tgt2 = nth(1, head(r1s));
            let inv = vec![5, xa_be_x64_invert_cc(cc), tgt2];
            let drop_inv = xa_be_x64_peep_leading_lbl_p(tail(r1s), tgt2);
            let ecm1 = if al_truthy(&(drop_inv)) {
                edge_cm
            } else {
                xa_be_x64_peep_record_edge_ex(tgt2, copy_m, slot_m, fl_km, back_m, edge_cm)
            };
            xa_be_x64_peep_run_ex(tail(r1s), ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, (if al_truthy(&(drop_inv)) { const_m } else { tk_km }), last_flags, back_m, ecm1, (if al_truthy(&(drop_inv)) { acc } else { cons(inv, acc) }))
        } else {
            let bc = xa_be_x64_peep_branch_consts(cc, last_flags, const_m);
            let tk_km = head(bc);
            let fl_km = tail(bc);
            let ecm1 = xa_be_x64_peep_record_edge_ex(tgt, copy_m, slot_m, tk_km, back_m, edge_cm);
            xa_be_x64_peep_run_ex(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, fl_km, last_flags, back_m, ecm1, cons(ins, acc))
        }
    }
}

/// `(14 d base disp)` lea-disp arm.
pub fn xa_be_x64_peep_arm_14(ins: Val, r1: Val, ref_m: Val, safe_slot_min: Val, has_jtbl_p: Val, copy_m: Val, and_m: Val, slot_m: Val, const_m: Val, last_flags: Val, back_m: Val, edge_cm: Val, acc: Val) -> Val {
    let folded = if pairp(r1) {
        al_or(xa_be_x64_peep_fold_lea_copy(ins, r1), || xa_be_x64_peep_fold_lea_load(ins, head(r1)))
    } else {
        None
    };
    if (!folded.is_none()) {
        let r = nth(1, folded);
        let cm1 = (if copy_m.is_none() { None } else { xa_be_x64_peep_al_del_copy(r, copy_m, None) });
        let am1 = (if and_m.is_none() { None } else { xa_be_x64_peep_al_del_and(r, and_m, None) });
        let fp_esc = ((head(folded) == 148) && ((nth(2, folded) == 5) || (nth(3, folded) == 5)));
        let sm1 = (if al_truthy(&(fp_esc)) { None } else { xa_be_x64_peep_al_xfer_slot_reg(r, copy_m, slot_m) });
        let km1 = (if const_m.is_none() { None } else { xa_be_x64_peep_al_del_const(r, const_m, None) });
        let lf1 = xa_be_x64_peep_flags_on_def(last_flags, r);
        xa_be_x64_peep_run_ex(tail(r1), ref_m, safe_slot_min, has_jtbl_p, cm1, am1, sm1, km1, lf1, back_m, edge_cm, cons(folded, acc))
    } else if (pairp(r1) &&
        al_truthy(&({
            let d = head(tail(ins));
            let base = nth(2, ins);
            let ins1 = head(r1);
            if (!(d == 4)) {
                if (!(d == 5)) {
                    if (!(base == 4)) {
                        if (!(base == 5)) {
                            if ((head(ins1) == 11) || (head(ins1) == 12)) {
                                if (nth(1, ins1) == d) {
                                    {
                                        let sum_2 = (nth(3, ins) + (if (head(ins1) == 11) { nth(2, ins1) } else { al_wrap((0 - nth(2, ins1))) }));
                                        if al_truthy(&(xa_be_x64_i32_fits(sum_2))) {
                                            xa_be_x64_peep_flags_dead_next_p(tail(r1), tail(ref_m), 8)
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
            } else {
                None
            }
        }))) {
        let d = head(tail(ins));
        let base = nth(2, ins);
        let ins1 = head(r1);
        let sum_2 = (nth(3, ins) + (if (head(ins1) == 11) { nth(2, ins1) } else { al_wrap((0 - nth(2, ins1))) }));
        if ((sum_2 == 0) && (d == base)) {
            xa_be_x64_peep_run_ex(tail(r1), ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, const_m, None, back_m, edge_cm, acc)
        } else if (sum_2 == 0) {
            let cm_post = (if copy_m.is_none() { None } else { xa_be_x64_peep_al_del_copy(d, copy_m, None) });
            xa_be_x64_peep_run_ex(cons(vec![1, d, base], tail(r1)), ref_m, safe_slot_min, has_jtbl_p, cm_post, and_m, slot_m, const_m, None, back_m, edge_cm, acc)
        } else {
            let cm_post = (if copy_m.is_none() { None } else { xa_be_x64_peep_al_del_copy(d, copy_m, None) });
            xa_be_x64_peep_run_ex(cons(vec![14, d, base, sum_2], tail(r1)), ref_m, safe_slot_min, has_jtbl_p, cm_post, and_m, slot_m, const_m, None, back_m, edge_cm, acc)
        }
    } else if (pairp(r1) &&
        (head(head(r1)) == 23) &&
        (nth(1, head(r1)) == head(tail(ins))) &&
        al_truthy(&({
            let d = head(tail(ins));
            let base = nth(2, ins);
            let raw_r2 = nth(2, head(r1));
            let cm_d = (if copy_m.is_none() { None } else { xa_be_x64_peep_al_del_copy(d, copy_m, None) });
            let r2 = xa_be_x64_peep_copy_root(raw_r2, cm_d, 4);
            if (!(d == 4)) {
                if (!(d == 5)) {
                    if (!(base == 4)) {
                        if (!(base == 5)) {
                            if (!(raw_r2 == d)) {
                                if (!(r2 == d)) {
                                    if (!(r2 == 4)) {
                                        if (!(r2 == 5)) {
                                            if ((!((r2 & 7) == 4)) || (!((base & 7) == 4))) {
                                                xa_be_x64_peep_flags_dead_next_p(tail(r1), tail(ref_m), 8)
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
            } else {
                None
            }
        }))) {
        let d = head(tail(ins));
        let base = nth(2, ins);
        let cm_d = (if copy_m.is_none() { None } else { xa_be_x64_peep_al_del_copy(d, copy_m, None) });
        let r2 = xa_be_x64_peep_copy_root(nth(2, head(r1)), cm_d, 4);
        let swp = ((r2 & 7) == 4);
        let lb = (if al_truthy(&(swp)) { r2 } else { base });
        let li = (if al_truthy(&(swp)) { base } else { r2 });
        xa_be_x64_peep_run_ex(cons(vec![148, d, lb, li, 0, nth(3, ins)], tail(r1)), ref_m, safe_slot_min, has_jtbl_p, cm_d, and_m, slot_m, const_m, None, back_m, edge_cm, acc)
    } else {
        let d = head(tail(ins));
        let cm1 = (if copy_m.is_none() { None } else { xa_be_x64_peep_al_del_copy(d, copy_m, None) });
        let am1 = (if and_m.is_none() { None } else { xa_be_x64_peep_al_del_and(d, and_m, None) });
        let sm1 = if ((nth(2, ins) == 5) && (nth(3, ins) < 0)) {
            None
        } else {
            xa_be_x64_peep_al_xfer_slot_reg(d, copy_m, slot_m)
        };
        let km1 = (if const_m.is_none() { None } else { xa_be_x64_peep_al_del_const(d, const_m, None) });
        let lf1 = xa_be_x64_peep_flags_on_def(last_flags, d);
        xa_be_x64_peep_run_ex(r1, ref_m, safe_slot_min, has_jtbl_p, cm1, am1, sm1, km1, lf1, back_m, edge_cm, cons(ins, acc))
    }
}

/// `(11 d k)` / `(12 d k)` add-ri/sub-ri arm.
pub fn xa_be_x64_peep_arm_11_12(ins: Val, op: Val, r1: Val, ref_m: Val, safe_slot_min: Val, has_jtbl_p: Val, copy_m: Val, and_m: Val, slot_m: Val, const_m: Val, last_flags: Val, back_m: Val, edge_cm: Val, acc: Val) -> Val {
    let d = head(tail(ins));
    let d_root = if (copy_m.is_none() || (d == 4) || (d == 5)) {
        d
    } else {
        xa_be_x64_peep_copy_root(d, copy_m, 4)
    };
    let disp0 = (if (op == 11) { nth(2, ins) } else { al_wrap((0 - nth(2, ins))) });
    if ((!(d == 4)) &&
        (!(d == 5)) &&
        pairp(r1) &&
        ((head(head(r1)) == 11) || (head(head(r1)) == 12)) &&
        (nth(1, head(r1)) == d) &&
        al_truthy(&({
            let op1 = head(head(r1));
            let d2 = (if (op1 == 11) { nth(2, head(r1)) } else { al_wrap((0 - nth(2, head(r1)))) });
            let delta = al_wrap((disp0 + d2));
            if (delta >= -2147483647) {
                if (delta <= 2147483647) {
                    xa_be_x64_peep_flags_dead_next_p(tail(r1), tail(ref_m), 8)
                } else {
                    None
                }
            } else {
                None
            }
        }))) {
        let op1 = head(head(r1));
        let d2 = (if (op1 == 11) { nth(2, head(r1)) } else { al_wrap((0 - nth(2, head(r1)))) });
        let delta = al_wrap((disp0 + d2));
        if (delta == 0) {
            xa_be_x64_peep_run_ex(tail(r1), ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, const_m, None, back_m, edge_cm, acc)
        } else {
            let folded = (if (delta > 0) { vec![11, d, delta] } else { vec![12, d, al_wrap((0 - delta))] });
            xa_be_x64_peep_run_ex(cons(folded, tail(r1)), ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, const_m, None, back_m, edge_cm, acc)
        }
    } else if ((!(d_root == d)) &&
        (!(d_root == 4)) &&
        (!(d_root == 5)) &&
        (!(disp0 == 0)) &&
        al_truthy(&(xa_be_x64_i32_fits(disp0))) &&
        al_truthy(&(xa_be_x64_peep_flags_dead_next_p(r1, tail(ref_m), 8)))) {
        let cm_post = (if copy_m.is_none() { None } else { xa_be_x64_peep_al_del_copy(d, copy_m, None) });
        xa_be_x64_peep_run_ex(cons(vec![14, d, d_root, disp0], r1), ref_m, safe_slot_min, has_jtbl_p, cm_post, and_m, slot_m, const_m, last_flags, back_m, edge_cm, acc)
    } else {
        let cm1 = (if copy_m.is_none() { None } else { xa_be_x64_peep_al_del_copy(d, copy_m, None) });
        let am1 = (if and_m.is_none() { None } else { xa_be_x64_peep_al_del_and(d, and_m, None) });
        let sm1 = xa_be_x64_peep_al_xfer_slot_reg(d, copy_m, slot_m);
        let km1 = (if const_m.is_none() { None } else { xa_be_x64_peep_al_del_const(d, const_m, None) });
        xa_be_x64_peep_run_ex(r1, ref_m, safe_slot_min, has_jtbl_p, cm1, am1, sm1, km1, None, back_m, edge_cm, cons(ins, acc))
    }
}

/// Backwards-compatible 9-argument entry point for direct selftests and callers without an initial `const-m`.
pub fn xa_be_x64_peep_run(xs: Val, ref_m: Val, safe_slot_min: Val, has_jtbl_p: Val, copy_m: Val, and_m: Val, slot_m: Val, last_flags: Val, acc: Val) -> Val {
    xa_be_x64_peep_run_ex(xs, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, None, last_flags, None, None, acc)
}

/// Scan all blocks of an AIR function and return `(has-switch-p . has-fp-get-p)` for peephole safety bounds.
pub fn xa_be_x64_fn_has_jtbl_or_fp_p(blks: Val, i: Val, n: Val, has_sw: Val, has_fp: Val) -> Val {
    if (i >= n) {
        cons(has_sw, has_fp)
    } else {
        let blk = xa_air_v_blk_at(blks, i);
        let tm = xa_air_blk_term(blk);
        let sw1 = if al_truthy(&(has_sw)) {
            has_sw
        } else {
            ((!tm.is_none()) && (xa_air_term_op(tm).to_string() == "switch"))
        };
        let fp1 = if al_truthy(&(has_fp)) {
            has_fp
        } else {
            xa_be_x64_blk_has_fp_get_p(xa_air_blk_insts(blk), 0, xa_air_v_ninsts(xa_air_blk_insts(blk)))
        };
        xa_be_x64_fn_has_jtbl_or_fp_p(blks, al_wrap((i + 1)), n, sw1, fp1)
    }
}

/// Return true if any instruction in a block is `l.fp.get`, which may alias stack slots via raw frame pointers.
pub fn xa_be_x64_blk_has_fp_get_p(insts: Val, i: Val, n: Val) -> Val {
    if (i >= n) {
        None
    } else if al_truthy(&({
        let op = xa_air_inst_op(xa_air_v_inst_at(insts, i));
        (al_eq(op, sym("l.fp.get")) || (op == "l.fp.get"))
    })) {
        true
    } else {
        xa_be_x64_blk_has_fp_get_p(insts, al_wrap((i + 1)), n)
    }
}

/// Collect `(47 lbl)` data-table relocation labels appended between `d-old` and `d-new` into `ref-m`.
pub fn xa_be_x64_peep_collect_data_lbls(d_new: Val, d_old: Val, ref_m: Val) -> Val {
    if (d_new.is_none() || al_eq(d_new, d_old)) {
        ref_m
    } else {
        let it = head(d_new);
        if (pairp(it) && (head(it) == 47)) {
            let l = nth(1, it);
            xa_be_x64_peep_collect_data_lbls(tail(d_new), d_old, (if ref_m.contains_key(l) { ref_m } else { map_put(ref_m, l, true) }))
        } else {
            xa_be_x64_peep_collect_data_lbls(tail(d_new), d_old, ref_m)
        }
    }
}

/// Scan a block's instructions for direct user calls and record `flbl -> declared-arity` (0..5) in `m`.
pub fn xa_be_x64_collect_blk_arities(insts: Val, i: Val, n: Val, fn_lbl_map: Val, m: Val) -> Val {
    if (i >= n) {
        m
    } else {
        let ins = xa_air_v_inst_at(insts, i);
        let op0 = xa_air_inst_op(ins);
        let op = (if stringp(op0) { op0 } else { (if symbolp(op0) { symbol_to_string(op0) } else { op0.to_string() }) });
        if ((op.len() > 0) && (al_at(op, 0) == 99) && ((op == "call") || (op == "call.u"))) {
            let cname = xa_air_v_callee_name(xa_air_inst_args(ins));
            let h = (if (cname.is_none() || fn_lbl_map.is_none()) { None } else { fn_lbl_map.get(cname) });
            if ((!h.is_none()) && numberp(nth(2, h)) && (nth(2, h) >= 0) && (nth(2, h) <= 5)) {
                xa_be_x64_collect_blk_arities(insts, al_wrap((i + 1)), n, fn_lbl_map, map_put(m, nth(0, h), nth(2, h)))
            } else {
                xa_be_x64_collect_blk_arities(insts, al_wrap((i + 1)), n, fn_lbl_map, m)
            }
        } else {
            xa_be_x64_collect_blk_arities(insts, al_wrap((i + 1)), n, fn_lbl_map, m)
        }
    }
}

/// Collect declared fixed arities (0..5) of direct user callees/tailcallees referenced by one function.
pub fn xa_be_x64_collect_fn_arities(blks: Val, i: Val, n: Val, fn_lbl_map: Val, m: Val) -> Val {
    if ((i >= n) || fn_lbl_map.is_none()) {
        m
    } else {
        let blk = xa_air_v_blk_at(blks, i);
        let insts = xa_air_blk_insts(blk);
        let m1 = xa_be_x64_collect_blk_arities(insts, 0, xa_air_v_ninsts(insts), fn_lbl_map, m);
        let tm = xa_air_blk_term(blk);
        if tm.is_none() {
            xa_be_x64_collect_fn_arities(blks, al_wrap((i + 1)), n, fn_lbl_map, m1)
        } else {
            let top0 = xa_air_term_op(tm);
            let top = (if stringp(top0) { top0 } else { (if symbolp(top0) { symbol_to_string(top0) } else { top0.to_string() }) });
            if ((top.len() > 0) && (al_at(top, 0) == 116) && ((top == "tailcall") || (top == "tailcall.u"))) {
                let cname = xa_air_v_callee_name(xa_air_term_args(tm));
                let h = (if cname.is_none() { None } else { fn_lbl_map.get(cname) });
                if ((!h.is_none()) && numberp(nth(2, h)) && (nth(2, h) >= 0) && (nth(2, h) <= 5)) {
                    xa_be_x64_collect_fn_arities(blks, al_wrap((i + 1)), n, fn_lbl_map, map_put(m1, nth(0, h), nth(2, h)))
                } else {
                    xa_be_x64_collect_fn_arities(blks, al_wrap((i + 1)), n, fn_lbl_map, m1)
                }
            } else {
                xa_be_x64_collect_fn_arities(blks, al_wrap((i + 1)), n, fn_lbl_map, m1)
            }
        }
    }
}

/// Frame facts `fr` for xa-air-ra-resolve-parcopy-fp: nil when the function has SIMD values (their 16-byte XMM moves
/// go through the frame scratch), else `(list "xmm15")` when the RA target reserves the free FP scratch `xmm15` (SysV
/// and Android x86-64), or `(list nil)` (Win64, where `xmm15` is callee-saved and only `r11` may break FP cycles).
pub fn xa_be_x64_parcopy_fpo(fr: Val) -> Val {
    if al_truthy(&(xa_be_x64_fr_has_simd(fr))) {
        None
    } else if al_truthy(&(xa_be_x64_xmm_free_p(fr, 15))) {
        vec!["xmm15"]
    } else {
        vec![None]
    }
}

/// Resolves the x86-64 parallel copy `pairs` of a call, entry, result or syscall setup with the frame facts of `fr`, so
/// its cycles break through registers instead of frame scratch slots (xa-air-ra-resolve-parcopy-fp).
pub fn xa_be_x64_resolve_parcopy_fr(pairs: Val, fr: Val) -> Val {
    xa_air_ra_resolve_parcopy_fp(pairs, "r11", xa_be_x64_parcopy_fpo(fr))
}

/// Count all references (branches, jumps, calls, RIP-relative loads/stores, jump-table `.quad`) to each label.
// local
fn xa_be_x64_ext_lbl_refs(xs: Val, m: Val) -> Val {
    if xs.is_none() {
        m
    } else {
        let ins = head(xs);
        let op = head(ins);
        if ((op == 5) || (op == 6) || (op == 15) || (op == 16) || (op == 180)) {
            let l = nth(2, ins);
            xa_be_x64_ext_lbl_refs(tail(xs), map_put(m, l, al_wrap(((if m.contains_key(l) { m.get(l) } else { 0 }) + 1))))
        } else if ((op == 7) || (op == 8) || (op == 9) || (op == 17) || (op == 47)) {
            let l = nth(1, ins);
            xa_be_x64_ext_lbl_refs(tail(xs), map_put(m, l, al_wrap(((if m.contains_key(l) { m.get(l) } else { 0 }) + 1))))
        } else {
            xa_be_x64_ext_lbl_refs(tail(xs), m)
        }
    }
}

/// True when `xs` contains an indirect register jump (`op 60` `jmp-r`), so CFG/label passes fail closed.
// local
fn xa_be_x64_ext_has_indirect_p(xs: Val) -> Val {
    if xs.is_none() {
        None
    } else if (head(head(xs)) == 60) {
        true
    } else {
        xa_be_x64_ext_has_indirect_p(tail(xs))
    }
}

/// Convert unsigned 16-bit constant `k` (`0..65535`) to its sign-extended 64-bit value.
// local
fn xa_be_x64_ext_sext16(k: Val) -> Val {
    if (k >= 32768) {
        (k - 65536)
    } else {
        k
    }
}

/// True when `ins` is a straight-line op that neither reads nor writes GPR `r` (safe inside a u16-skip prefix).
// local
fn xa_be_x64_ext_indep_ins_p(ins: Val, r: Val) -> Val {
    let op = head(ins);
    if ((op == 51) || (op == 191)) {
        true
    } else if ((op == 1) ||
        (op == 2) ||
        (op == 14) ||
        (op == 22) ||
        (op == 26) ||
        (op == 28) ||
        (op == 38) ||
        (op == 135) ||
        (op == 143) ||
        (op == 245)) {
        ((!(head(tail(ins)) == r)) && (!(nth(2, ins) == r)))
    } else if ((op == 4) || (op == 10) || (op == 31) || (op == 141)) {
        (!(head(tail(ins)) == r))
    } else if (op == 140) {
        (!(nth(2, ins) == r))
    } else {
        None
    }
}

/// Skip an `r`-independent prefix before `(10 r K)` allowing forward join labels `(0 L)` whose every reference in
/// `lrc-m` originates inside the skipped prefix (zero external predecessors). Returns `(cons rev-prefix tail)` or nil.
// local
fn xa_be_x64_ext_skip_u16(r: Val, xs: Val, lt_m: Val, lrc_m: Val, in_m: Val, pend_m: Val, fuel: i64, acc: Val) -> Val {
    if (xs.is_none() || (fuel <= 0)) {
        None
    } else {
        let ins = head(xs);
        let op = head(ins);
        if ((op == 10) && (head(tail(ins)) == r)) {
            if (pend_m.len() == 0) {
                cons(acc, xs)
            } else {
                None
            }
        } else if (op == 0) {
            let l = nth(1, ins);
            if (in_m.contains_key(l) &&
                (in_m.get(l) == (if lrc_m.contains_key(l) { lrc_m.get(l) } else { 0 }))) {
                xa_be_x64_ext_skip_u16(r, tail(xs), lt_m, lrc_m, in_m, (if pend_m.contains_key(l) { map_del(pend_m, l) } else { pend_m }), al_wrap((fuel - 1)), cons(ins, acc))
            } else {
                None
            }
        } else if ((op == 5) || (op == 6)) {
            let l = nth(2, ins);
            let in1 = map_put(in_m, l, al_wrap(((if in_m.contains_key(l) { in_m.get(l) } else { 0 }) + 1)));
            let dead_p = xa_be_x64_pp_dead_at_tgt_p(r, l, lt_m, true);
            let p1 = (if al_truthy(&(dead_p)) { pend_m } else { map_put(pend_m, l, true) });
            xa_be_x64_ext_skip_u16(r, tail(xs), lt_m, lrc_m, in1, p1, al_wrap((fuel - 1)), cons(ins, acc))
        } else if al_truthy(&(xa_be_x64_ext_indep_ins_p(ins, r))) {
            xa_be_x64_ext_skip_u16(r, tail(xs), lt_m, lrc_m, in_m, pend_m, al_wrap((fuel - 1)), cons(ins, acc))
        } else {
            None
        }
    }
}

/// Fold `(143 r b d) (31 r 65535)` across an internal-only join prefix into signed 16-bit equality `cmp`s.
// local
fn xa_be_x64_ext_try_u16_join(ins: Val, r1: Val, lt_m: Val, lrc_m: Val) -> Val {
    let r = head(tail(ins));
    if ((r == 4) ||
        (r == 5) ||
        r1.is_none() ||
        (!(head(head(r1)) == 31)) ||
        (!(head(tail(head(r1))) == r)) ||
        (!(nth(2, head(r1)) == 65535)) ||
        tail(r1).is_none() ||
        (!(al_truthy(&(xa_be_x64_pp_flags_dead_p(tail(r1), 16)))))) {
        None
    } else {
        let sk = xa_be_x64_ext_skip_u16(r, tail(r1), lt_m, lrc_m, HashMap::new(), HashMap::new(), 28, None);
        if sk.is_none() {
            None
        } else {
            let pre_rev = head(sk);
            let c2 = tail(sk);
            let ci = head(c2);
            if (!((head(ci) == 10) &&
                (head(tail(ci)) == r) &&
                numberp(nth(2, ci)) &&
                (nth(2, ci) >= 0) &&
                (nth(2, ci) <= 65535) &&
                pairp(tail(c2)) &&
                ((head(head(tail(c2))) == 5) || (head(head(tail(c2))) == 6)) &&
                ((head(tail(head(tail(c2)))) == "e") || (head(tail(head(tail(c2)))) == "ne")) &&
                al_truthy(&(xa_be_x64_pp_dead_at_tgt_p(r, nth(2, head(tail(c2))), lt_m, true))) &&
                al_truthy(&(xa_be_x64_pp_flags_dead_p(lt_m.get(nth(2, head(tail(c2)))), 16))))) {
                None
            } else {
                let sk1 = xa_be_x64_ext_sext16(nth(2, ci));
                let j1 = head(tail(c2));
                let r3 = tail(tail(c2));
                let mid = xa_append_fast(pre_rev, vec![ins]);
                if (al_truthy(&(xa_be_x64_pp_overwrites_soon_p(r, r3, lt_m, 12))) &&
                    al_truthy(&(xa_be_x64_pp_flags_dead_p(r3, 16)))) {
                    cons(cons(j1, cons(vec![10, r, sk1], mid)), r3)
                } else if (pairp(r3) &&
                    (head(head(r3)) == 10) &&
                    (head(tail(head(r3))) == r) &&
                    numberp(nth(2, head(r3))) &&
                    (nth(2, head(r3)) >= 0) &&
                    (nth(2, head(r3)) <= 65535) &&
                    pairp(tail(r3)) &&
                    ((head(head(tail(r3))) == 5) || (head(head(tail(r3))) == 6)) &&
                    ((head(tail(head(tail(r3)))) == "e") || (head(tail(head(tail(r3)))) == "ne")) &&
                    al_truthy(&(xa_be_x64_pp_dead_at_tgt_p(r, nth(2, head(tail(r3))), lt_m, true))) &&
                    al_truthy(&(xa_be_x64_pp_flags_dead_p(lt_m.get(nth(2, head(tail(r3)))), 16))) &&
                    al_truthy(&(xa_be_x64_pp_flags_dead_p(tail(tail(r3)), 16))) &&
                    al_truthy(&(xa_be_x64_pp_overwrites_soon_p(r, tail(tail(r3)), lt_m, 16)))) {
                    cons(
                        cons(
                            head(tail(r3)),
                            cons(vec![10, r, xa_be_x64_ext_sext16(nth(2, head(r3)))], cons(j1, cons(vec![10, r, sk1], mid)))
                        ),
                        tail(tail(r3))
                    )
                } else {
                    None
                }
            }
        }
    }
}

/// Scan from `(143 r1 b1 d1) (31 r1 65535)` to a matching `(143 r2 b2 d2) (31 r2 65535) (22 r1/r2) (jcc e/ne)`
/// rewriting any intermediate `(10 r1 K) (140 e/ne t)` to signed `sext16(K)` and dropping both `and 0xffff` masks.
// local
fn xa_be_x64_ext_scan_u16_pair(r1: Val, xs: Val, lt_m: Val, fuel: i64, acc: Val) -> Val {
    if (xs.is_none() || (fuel <= 0)) {
        None
    } else {
        let ins = head(xs);
        let op = head(ins);
        let rest = tail(xs);
        if ((op == 143) &&
            (!(head(tail(ins)) == r1)) &&
            (!(head(tail(ins)) == 4)) &&
            (!(head(tail(ins)) == 5)) &&
            (!(nth(2, ins) == r1)) &&
            pairp(rest) &&
            (head(head(rest)) == 31) &&
            (head(tail(head(rest))) == head(tail(ins))) &&
            (nth(2, head(rest)) == 65535) &&
            pairp(tail(rest)) &&
            (head(head(tail(rest))) == 22) &&
            pairp(tail(tail(rest))) &&
            ((head(head(tail(tail(rest)))) == 5) || (head(head(tail(tail(rest)))) == 6)) &&
            ((head(tail(head(tail(tail(rest))))) == "e") || (head(tail(head(tail(tail(rest))))) == "ne"))) {
            let r2 = head(tail(ins));
            let cmpi = head(tail(rest));
            let jcc = head(tail(tail(rest)));
            let tail_2 = tail(tail(tail(rest)));
            let ca = head(tail(cmpi));
            let cb = nth(2, cmpi);
            if ((((ca == r1) && (cb == r2)) || ((ca == r2) && (cb == r1))) &&
                al_truthy(&(xa_be_x64_pp_flags_dead_p(tail_2, 16))) &&
                al_truthy(&(xa_be_x64_pp_flags_dead_p(lt_m.get(nth(2, jcc)), 16))) &&
                al_truthy(&(xa_be_x64_pp_dead_at_tgt_p(r1, nth(2, jcc), lt_m, true))) &&
                al_truthy(&(xa_be_x64_pp_dead_at_tgt_p(r2, nth(2, jcc), lt_m, true))) &&
                al_truthy(&(xa_be_x64_pp_overwrites_soon_p(r1, tail_2, lt_m, 16))) &&
                al_truthy(&(xa_be_x64_pp_overwrites_soon_p(r2, tail_2, lt_m, 16)))) {
                cons(cons(jcc, cons(cmpi, cons(ins, acc))), tail_2)
            } else {
                None
            }
        } else if ((op == 10) &&
            (head(tail(ins)) == r1) &&
            numberp(nth(2, ins)) &&
            (nth(2, ins) >= 0) &&
            (nth(2, ins) <= 65535) &&
            pairp(rest) &&
            (head(head(rest)) == 140) &&
            ((head(tail(head(rest))) == "e") || (head(tail(head(rest))) == "ne")) &&
            (!(nth(2, head(rest)) == r1)) &&
            al_truthy(&(xa_be_x64_pp_flags_dead_p(tail(rest), 16)))) {
            xa_be_x64_ext_scan_u16_pair(r1, tail(rest), lt_m, al_wrap((fuel - 2)), cons(head(rest), cons(vec![10, r1, xa_be_x64_ext_sext16(nth(2, ins))], acc)))
        } else if (((op == 5) || (op == 6)) &&
            al_truthy(&(xa_be_x64_pp_dead_at_tgt_p(r1, nth(2, ins), lt_m, true)))) {
            xa_be_x64_ext_scan_u16_pair(r1, rest, lt_m, al_wrap((fuel - 1)), cons(ins, acc))
        } else if al_truthy(&(xa_be_x64_ext_indep_ins_p(ins, r1))) {
            xa_be_x64_ext_scan_u16_pair(r1, rest, lt_m, al_wrap((fuel - 1)), cons(ins, acc))
        } else {
            None
        }
    }
}

/// Try folding paired `movswq + and 65535` equality comparisons (`r1 == r2`) without either 65535 mask.
// local
fn xa_be_x64_ext_try_u16_pair(ins: Val, r1: Val, lt_m: Val) -> Val {
    let r = head(tail(ins));
    if ((r == 4) ||
        (r == 5) ||
        r1.is_none() ||
        (!(head(head(r1)) == 31)) ||
        (!(head(tail(head(r1))) == r)) ||
        (!(nth(2, head(r1)) == 65535)) ||
        tail(r1).is_none() ||
        (!(al_truthy(&(xa_be_x64_pp_flags_dead_p(tail(r1), 16)))))) {
        None
    } else {
        xa_be_x64_ext_scan_u16_pair(r, tail(r1), lt_m, 24, vec![ins])
    }
}

/// Fold `(148 tmp b i 0 d0)` (`lea [b+i+d0]`) into indexed 64-bit/8-bit load/store `(187/188/40/41)` when `tmp` dies.
// local
fn xa_be_x64_ext_try_lea_mem(ins: Val, r1: Val, lt_m: Val) -> Val {
    if (r1.is_none() || (!(nth(4, ins) == 0))) {
        None
    } else {
        let tmp = nth(1, ins);
        let b = nth(2, ins);
        let ix = nth(3, ins);
        let d0 = nth(5, ins);
        let i1 = head(r1);
        let op1 = head(i1);
        let r2 = tail(r1);
        if ((tmp == 4) || (tmp == 5) || (ix == 4)) {
            None
        } else if ((op1 == 38) &&
            (nth(2, i1) == tmp) &&
            (!(tmp == b)) &&
            (!(tmp == ix)) &&
            (!(head(tail(i1)) == tmp)) &&
            (!(head(tail(i1)) == b)) &&
            (!(head(tail(i1)) == ix)) &&
            pairp(r2) &&
            (head(head(r2)) == 34) &&
            (head(tail(head(r2))) == head(tail(i1))) &&
            pairp(tail(r2)) &&
            (head(head(tail(r2))) == 38) &&
            (head(tail(head(tail(r2)))) == tmp) &&
            (nth(2, head(tail(r2))) == tmp) &&
            al_truthy(&(xa_be_x64_i32_fits((d0 + nth(3, i1))))) &&
            al_truthy(&(xa_be_x64_i32_fits((d0 + nth(3, head(tail(r2))))))) &&
            (!((b == 5) && (((d0 + nth(3, i1)) < 0) || ((d0 + nth(3, head(tail(r2)))) < 0))))) {
            cons(
                vec![
                    vec![40, tmp, b, ix, (d0 + nth(3, head(tail(r2))))],
                    head(r2),
                    vec![40, head(tail(i1)), b, ix, (d0 + nth(3, i1))]
                ],
                tail(tail(r2))
            )
        } else if (((op1 == 2) || (op1 == 38)) &&
            (nth(2, i1) == tmp) &&
            al_truthy(&(xa_be_x64_i32_fits((d0 + nth(3, i1))))) &&
            (!((b == 5) && ((d0 + nth(3, i1)) < 0))) &&
            ((head(tail(i1)) == tmp) || al_truthy(&(xa_be_x64_pp_overwrites_soon_p(tmp, r2, lt_m, 12))))) {
            cons(vec![vec![(if (op1 == 2) { 187 } else { 40 }), head(tail(i1)), b, ix, (d0 + nth(3, i1))]], r2)
        } else if (((op1 == 3) || (op1 == 39)) &&
            (nth(1, i1) == tmp) &&
            (!(nth(3, i1) == tmp)) &&
            al_truthy(&(xa_be_x64_i32_fits((d0 + nth(2, i1))))) &&
            (!((b == 5) && ((d0 + nth(2, i1)) < 0))) &&
            al_truthy(&(xa_be_x64_pp_overwrites_soon_p(tmp, r2, lt_m, 12)))) {
            cons(vec![vec![(if (op1 == 3) { 188 } else { 41 }), b, ix, nth(3, i1), (d0 + nth(2, i1))]], r2)
        } else {
            None
        }
    }
}

/// Linear pass for extended u16-mask elision and `lea` + indexed load/store folding.
// local
fn xa_be_x64_ext_u16_lea_loop(xs: Val, lt_m: Val, lrc_m: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else {
        let ins = head(xs);
        let op = head(ins);
        let r1 = tail(xs);
        if ((op == 143) && (!(xa_be_x64_ext_try_u16_join(ins, r1, lt_m, lrc_m)).is_none())) {
            let m = xa_be_x64_ext_try_u16_join(ins, r1, lt_m, lrc_m);
            xa_be_x64_ext_u16_lea_loop(tail(m), lt_m, lrc_m, append(head(m), acc))
        } else if ((op == 148) && (!(xa_be_x64_ext_try_lea_mem(ins, r1, lt_m)).is_none())) {
            let m = xa_be_x64_ext_try_lea_mem(ins, r1, lt_m);
            xa_be_x64_ext_u16_lea_loop(tail(m), lt_m, lrc_m, append(head(m), acc))
        } else {
            xa_be_x64_ext_u16_lea_loop(r1, lt_m, lrc_m, cons(ins, acc))
        }
    }
}

/// Second linear pass for paired `movswq + and 65535` equality comparisons (after internal-join u16 folding).
// local
fn xa_be_x64_ext_u16_pair_loop(xs: Val, lt_m: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else {
        let ins = head(xs);
        let op = head(ins);
        let r1 = tail(xs);
        if ((op == 143) && (!(xa_be_x64_ext_try_u16_pair(ins, r1, lt_m)).is_none())) {
            let m = xa_be_x64_ext_try_u16_pair(ins, r1, lt_m);
            xa_be_x64_ext_u16_pair_loop(tail(m), lt_m, append(head(m), acc))
        } else {
            xa_be_x64_ext_u16_pair_loop(r1, lt_m, cons(ins, acc))
        }
    }
}

/// Bitmask of GPRs overwritten by `ins` (65535 for calls/unknown ops so range facts stay conservative).
// local
fn xa_be_x64_ext_def_mask(ins: Val) -> Val {
    let op = head(ins);
    match op {
        0 | 3 | 5 | 6 | 7 | 8 | 10 | 13 | 18 | 20 | 21 | 22 | 28 | 39 | 41 | 43 | 45 | 50 | 51 | 71 | 75 | 136 | 142 | 144 | 186 | 188 | 190 | 191 | 210 | 211 | 248 => {
            0
        }
        17 => {
            2048
        }
        1 | 2 | 4 | 11 | 12 | 14 | 15 | 16 | 19 | 23 | 24 | 25 | 26 | 27 | 29 | 30 | 31 | 32 | 33 | 34 | 35 | 36 | 37 | 38 | 40 | 42 | 44 | 56 | 57 | 58 | 61 | 62 | 67 | 69 | 70 | 77 | 78 | 80 | 84 | 93 | 120 | 132 | 135 | 137 | 138 | 207 | 139 | 141 | 143 | 148 | 163 | 183 | 187 | 189 | 245 | 246 | 247 => {
            al_wrap((1 << (nth(1, ins) & 63)))
        }
        76 | 140 | 145 => {
            al_wrap((1 << (nth(2, ins) & 63)))
        }
        52 => {
            4
        }
        63 | 64 | 65 | 66 | 238 => {
            5
        }
        _ => {
            65535
        }
    }
}

/// Clear bit `r` from a 16-bit GPR mask.
// local
fn xa_be_x64_ext_clr(m: Val, r: Val) -> Val {
    (m & (65535 ^ al_wrap((1 << (r & 63)))))
}

/// Update straight-line `(u8 . (u16 . lo))` value-range bitmasks across `ins` (reset at labels/calls).
// local
fn xa_be_x64_ext_step_u16m(ins: Val, u8: Val, u16: Val, lo: Val) -> Val {
    let op = head(ins);
    if ((op == 0) || (op == 9) || (op == 59) || (op == 60)) {
        vec![0, 0, 0]
    } else if ((op == 38) || (op == 40)) {
        let b = al_wrap((1 << (head(tail(ins)) & 63)));
        vec![(u8 | b), (u16 | b), (lo | b)]
    } else if ((op == 31) && numberp(nth(2, ins)) && (nth(2, ins) >= 0) && (nth(2, ins) <= 65535)) {
        let d = head(tail(ins));
        let b = al_wrap((1 << (d & 63)));
        let k = nth(2, ins);
        vec![
            (if (k <= 255) { (u8 | b) } else { xa_be_x64_ext_clr(u8, d) }),
            (u16 | b),
            (if (k <= 60000) { (lo | b) } else { xa_be_x64_ext_clr(lo, d) })
        ]
    } else if ((op == 34) && (nth(2, ins) == 8) && (!((u8 & al_wrap((1 << (head(tail(ins)) & 63)))) == 0))) {
        let d = head(tail(ins));
        let b = al_wrap((1 << (d & 63)));
        vec![xa_be_x64_ext_clr(u8, d), (u16 | b), xa_be_x64_ext_clr(lo, d)]
    } else if ((op == 25) &&
        (!((u16 & al_wrap((1 << (head(tail(ins)) & 63)))) == 0)) &&
        (!((u16 & al_wrap((1 << (nth(2, ins) & 63)))) == 0))) {
        let d = head(tail(ins));
        vec![xa_be_x64_ext_clr(u8, d), (u16 | al_wrap((1 << (d & 63)))), xa_be_x64_ext_clr(lo, d)]
    } else if ((op == 33) &&
        (nth(2, ins) == 65535) &&
        (!((u16 & al_wrap((1 << (head(tail(ins)) & 63)))) == 0))) {
        let d = head(tail(ins));
        vec![xa_be_x64_ext_clr(u8, d), (u16 | al_wrap((1 << (d & 63)))), xa_be_x64_ext_clr(lo, d)]
    } else if ((op == 32) &&
        numberp(nth(2, ins)) &&
        (nth(2, ins) >= 0) &&
        (nth(2, ins) <= 65535) &&
        (!((u16 & al_wrap((1 << (head(tail(ins)) & 63)))) == 0))) {
        let d = head(tail(ins));
        vec![xa_be_x64_ext_clr(u8, d), (u16 | al_wrap((1 << (d & 63)))), xa_be_x64_ext_clr(lo, d)]
    } else if (op == 1) {
        let d = head(tail(ins));
        let s = nth(2, ins);
        let bd = al_wrap((1 << (d & 63)));
        let bs = al_wrap((1 << (s & 63)));
        vec![
            (if ((u8 & bs) == 0) { xa_be_x64_ext_clr(u8, d) } else { (u8 | bd) }),
            (if ((u16 & bs) == 0) { xa_be_x64_ext_clr(u16, d) } else { (u16 | bd) }),
            (if ((lo & bs) == 0) { xa_be_x64_ext_clr(lo, d) } else { (lo | bd) })
        ]
    } else if ((op == 14) &&
        numberp(nth(3, ins)) &&
        (nth(3, ins) >= 0) &&
        (nth(3, ins) <= 4096) &&
        (!((lo & al_wrap((1 << (nth(2, ins) & 63)))) == 0))) {
        let d = head(tail(ins));
        let b = al_wrap((1 << (d & 63)));
        vec![xa_be_x64_ext_clr(u8, d), (u16 | b), xa_be_x64_ext_clr(lo, d)]
    } else {
        let km = (65535 ^ xa_be_x64_ext_def_mask(ins));
        vec![(u8 & km), (u16 & km), (lo & km)]
    }
}

/// Fold 16-bit byte-swap `(shr v 8) | ((shl v 8) & 0xff00)` into `(1 a v) (138 a) (35 a 16)` when `v` is proven u16.
// local
fn xa_be_x64_ext_bs16_loop(xs: Val, lt_m: Val, lrc: Val, u8: Val, u16: Val, lo: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else {
        let ins = head(xs);
        let op = head(ins);
        let r1 = tail(xs);
        if ((op == 28) &&
            (head(tail(ins)) == nth(2, ins)) &&
            pairp(r1) &&
            ((head(head(r1)) == 5) || (head(head(r1)) == 6)) &&
            (head(tail(head(r1))) == "s") &&
            pairp(tail(r1)) &&
            (head(head(tail(r1))) == 10) &&
            (head(tail(head(tail(r1)))) == head(tail(ins))) &&
            numberp(nth(2, head(tail(r1)))) &&
            (nth(2, head(tail(r1))) >= 0) &&
            (nth(2, head(tail(r1))) <= 60000) &&
            pairp(tail(tail(r1))) &&
            ((head(head(tail(tail(r1)))) == 5) || (head(head(tail(tail(r1)))) == 6)) &&
            (head(tail(head(tail(tail(r1))))) == "g")) {
            let b = al_wrap((1 << (head(tail(ins)) & 63)));
            xa_be_x64_ext_bs16_loop(tail(tail(tail(r1))), lt_m, lrc, u8, (u16 | b), (lo | b), cons(head(tail(tail(r1))), cons(head(tail(r1)), cons(head(r1), cons(ins, acc)))))
        } else if ((op == 10) &&
            numberp(nth(2, ins)) &&
            (nth(2, ins) >= 65535) &&
            (!((u16 & al_wrap((1 << (head(tail(ins)) & 63)))) == 0)) &&
            pairp(r1) &&
            ((head(head(r1)) == 5) || (head(head(r1)) == 6)) &&
            (head(tail(head(r1))) == "a") &&
            al_truthy(&(xa_be_x64_pp_flags_dead_p(tail(r1), 16)))) {
            xa_be_x64_ext_bs16_loop(tail(r1), lt_m, lrc, u8, u16, lo, acc)
        } else if ((op == 56) &&
            (!(head(tail(ins)) == nth(2, ins))) &&
            (!(xa_be_x64_ext_match_csum_fold(ins, r1, lrc)).is_none())) {
            let mf = xa_be_x64_ext_match_csum_fold(ins, r1, lrc);
            let res = nth(0, mf);
            let oth = nth(1, mf);
            let has_cl = nth(4, mf);
            xa_be_x64_ext_bs16_loop(nth(2, mf), lt_m, lrc, (if al_truthy(&(has_cl)) { 0 } else { xa_be_x64_ext_clr(xa_be_x64_ext_clr(u8, res), oth) }), if al_truthy(&(has_cl)) {
                al_wrap((1 << (res & 63)))
            } else {
                (xa_be_x64_ext_clr(u16, oth) | al_wrap((1 << (res & 63))))
            }, (if al_truthy(&(has_cl)) { 0 } else { xa_be_x64_ext_clr(xa_be_x64_ext_clr(lo, res), oth) }), append(nth(3, mf), acc))
        } else if ((op == 1) &&
            (!(head(tail(ins)) == nth(2, ins))) &&
            (!(head(tail(ins)) == 4)) &&
            (!(head(tail(ins)) == 5)) &&
            (!((u16 & al_wrap((1 << (nth(2, ins) & 63)))) == 0)) &&
            pairp(r1) &&
            (head(r1) == vec![35, head(tail(ins)), 8]) &&
            pairp(tail(r1)) &&
            (head(tail(r1)) == vec![34, nth(2, ins), 8]) &&
            pairp(tail(tail(r1))) &&
            (head(tail(tail(r1))) == vec![31, nth(2, ins), 65280]) &&
            pairp(tail(tail(tail(r1)))) &&
            (head(tail(tail(tail(r1)))) == vec![25, head(tail(ins)), nth(2, ins)]) &&
            al_truthy(&(xa_be_x64_pp_overwrites_soon_p(nth(2, ins), tail(tail(tail(tail(r1)))), lt_m, 20))) &&
            al_truthy(&(xa_be_x64_pp_flags_dead_p(tail(tail(tail(tail(r1)))), 16)))) {
            let a = head(tail(ins));
            let v = nth(2, ins);
            xa_be_x64_ext_bs16_loop(tail(tail(tail(tail(r1)))), lt_m, lrc, xa_be_x64_ext_clr(u8, a), (u16 | al_wrap((1 << (a & 63)))), xa_be_x64_ext_clr(lo, a), cons(vec![35, a, 16], cons(vec![138, a], cons(vec![1, a, v], acc))))
        } else if ((op == 1) &&
            (!(head(tail(ins)) == nth(2, ins))) &&
            (!(head(tail(ins)) == 4)) &&
            (!(head(tail(ins)) == 5)) &&
            (!((u16 & al_wrap((1 << (nth(2, ins) & 63)))) == 0)) &&
            pairp(r1) &&
            (head(r1) == vec![35, head(tail(ins)), 8]) &&
            pairp(tail(r1)) &&
            (head(head(tail(r1))) == 1) &&
            (nth(2, head(tail(r1))) == nth(2, ins)) &&
            al_truthy(&({
                let a = head(tail(ins));
                let v = nth(2, ins);
                let b = head(tail(head(tail(r1))));
                let r3 = tail(tail(r1));
                if (!(b == a)) {
                    if (!(b == v)) {
                        if (!(b == 4)) {
                            if (!(b == 5)) {
                                if pairp(r3) {
                                    if (head(r3) == vec![34, b, 8]) {
                                        if pairp(tail(r3)) {
                                            if (head(tail(r3)) == vec![31, b, 65280]) {
                                                if pairp(tail(tail(r3))) {
                                                    if (head(tail(tail(r3))) == vec![25, a, b]) {
                                                        if al_truthy(&(xa_be_x64_pp_overwrites_soon_p(b, tail(tail(tail(r3))), lt_m, 20))) {
                                                            xa_be_x64_pp_flags_dead_p(tail(tail(tail(r3))), 16)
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
                        } else {
                            None
                        }
                    } else {
                        None
                    }
                } else {
                    None
                }
            }))) {
            let a = head(tail(ins));
            let v = nth(2, ins);
            let tail_2 = tail(tail(tail(tail(tail(r1)))));
            xa_be_x64_ext_bs16_loop(tail_2, lt_m, lrc, xa_be_x64_ext_clr(u8, a), (u16 | al_wrap((1 << (a & 63)))), xa_be_x64_ext_clr(lo, a), cons(vec![35, a, 16], cons(vec![138, a], cons(vec![1, a, v], acc))))
        } else {
            let st = xa_be_x64_ext_step_u16m(ins, u8, u16, lo);
            xa_be_x64_ext_bs16_loop(r1, lt_m, lrc, nth(0, st), nth(1, st), nth(2, st), cons(ins, acc))
        }
    }
}

/// Match 4-instruction 16-bit fold step `(1 dst src) (31 dst 65535) (35 src 16) (23 dst src)`; returns `(rev-4 . tail)`.
// local
fn xa_be_x64_ext_match_f16(xs: Val, dst: Val, src: Val) -> Val {
    if (pairp(xs) &&
        (head(xs) == vec![1, dst, src]) &&
        pairp(tail(xs)) &&
        (head(tail(xs)) == vec![31, dst, 65535]) &&
        pairp(tail(tail(xs))) &&
        (head(tail(tail(xs))) == vec![35, src, 16]) &&
        pairp(tail(tail(tail(xs)))) &&
        (head(tail(tail(tail(xs)))) == vec![23, dst, src])) {
        cons(
            vec![head(tail(tail(tail(xs)))), head(tail(tail(xs))), head(tail(xs)), head(xs)],
            tail(tail(tail(tail(xs))))
        )
    } else {
        None
    }
}

/// Match full 64->16-bit 1's-complement fold `(56 d s) (35 s 32) (23 d s)` + 3x `f16` steps (+ optional `xor 0xffff`
/// and single-reference `jne L; mov s, 65535; (0 L)` clamp). Returns `(list res other tail rev has-cl)` or nil.
// local
fn xa_be_x64_ext_match_csum_fold(ins: Val, r1: Val, lrc: Val) -> Val {
    let d = head(tail(ins));
    let s = nth(2, ins);
    if (!(pairp(r1) &&
        (head(r1) == vec![35, s, 32]) &&
        pairp(tail(r1)) &&
        (head(tail(r1)) == vec![23, d, s]))) {
        None
    } else {
        let p0 = vec![head(tail(r1)), head(r1), ins];
        let m1 = xa_be_x64_ext_match_f16(tail(tail(r1)), s, d);
        if m1.is_none() {
            None
        } else {
            let m2 = xa_be_x64_ext_match_f16(tail(m1), d, s);
            if m2.is_none() {
                None
            } else {
                let m3 = xa_be_x64_ext_match_f16(tail(m2), s, d);
                if m3.is_none() {
                    None
                } else {
                    let acc0 = append(head(m3), append(head(m2), append(head(m1), p0)));
                    let t0 = tail(m3);
                    let has_x = (pairp(t0) && (head(t0) == vec![33, s, 65535]));
                    let acc1 = (if al_truthy(&(has_x)) { cons(head(t0), acc0) } else { acc0 });
                    let t1 = (if al_truthy(&(has_x)) { tail(t0) } else { t0 });
                    let has_cl = if al_truthy(&(has_x)) {
                        (
                            pairp(t1) &&
                            (
                                ((head(head(t1)) == 5) || (head(head(t1)) == 6)) &&
                                (
                                    (head(tail(head(t1))) == "ne") &&
                                    (
                                        pairp(tail(t1)) &&
                                        (
                                            (head(tail(t1)) == vec![4, s, 65535]) &&
                                            (
                                                pairp(tail(tail(t1))) &&
                                                (
                                                    (head(tail(tail(t1))) == vec![0, nth(2, head(t1))]) &&
                                                    ((if lrc.contains_key(nth(2, head(t1))) { lrc.get(nth(2, head(t1))) } else { 0 }) == 1)
                                                )
                                            )
                                        )
                                    )
                                )
                            )
                        )
                    } else {
                        None
                    };
                    if al_truthy(&(has_cl)) {
                        vec![
                            s,
                            d,
                            tail(tail(tail(t1))),
                            cons(head(tail(tail(t1))), cons(head(tail(t1)), cons(head(t1), acc1))),
                            true
                        ]
                    } else {
                        vec![s, d, t1, acc1, None]
                    }
                }
            }
        }
    }
}

/// Fold `(4 m 4294967295)` (`0xffffffff`) followed by 1..2 32-bit zero-extension masks (`(1 d s) (26 d m)` and/or
/// `(26 m s2)`) into zero-extending 32-bit `mov r32, r32` (`56`), dropping `(4 m 0xffffffff)` when `m` dies.
// local
fn xa_be_x64_ext_try_zext32(ins: Val, r1: Val, lt_m: Val) -> Val {
    let m = head(tail(ins));
    if ((m == 4) || (m == 5) || (!(nth(2, ins) == 4294967295)) || r1.is_none()) {
        None
    } else {
        let i1 = head(r1);
        let r2 = tail(r1);
        if ((head(i1) == 1) &&
            (!(head(tail(i1)) == m)) &&
            (!(nth(2, i1) == m)) &&
            (!(head(tail(i1)) == 4)) &&
            (!(head(tail(i1)) == 5)) &&
            pairp(r2) &&
            (head(head(r2)) == 26) &&
            (head(tail(head(r2))) == head(tail(i1))) &&
            (nth(2, head(r2)) == m) &&
            al_truthy(&(xa_be_x64_pp_flags_dead_p(tail(r2), 16)))) {
            let d = head(tail(i1));
            let s = nth(2, i1);
            let tail_2 = tail(r2);
            let p2 = xa_be_x64_ext_scan_zext32_second(m, tail_2, lt_m, 4, None);
            if (!p2.is_none()) {
                cons(xa_append_fast(head(p2), vec![vec![56, d, s]]), tail(p2))
            } else if al_truthy(&(xa_be_x64_pp_overwrites_soon_p(m, tail_2, lt_m, 12))) {
                cons(vec![vec![56, d, s]], tail_2)
            } else {
                None
            }
        } else if ((head(i1) == 26) &&
            (head(tail(i1)) == m) &&
            (!(nth(2, i1) == m)) &&
            al_truthy(&(xa_be_x64_pp_flags_dead_p(r2, 16)))) {
            cons(vec![vec![56, m, nth(2, i1)]], r2)
        } else {
            None
        }
    }
}

/// Scan up to `fuel` `m`-free instructions for `(26 m s2)` (flags dead afterward) to replace with `(56 m s2)`.
// local
fn xa_be_x64_ext_scan_zext32_second(m: Val, xs: Val, lt_m: Val, fuel: i64, acc: Val) -> Val {
    if (xs.is_none() || (fuel <= 0)) {
        None
    } else {
        let ins = head(xs);
        let op = head(ins);
        let rest = tail(xs);
        if ((op == 26) &&
            (head(tail(ins)) == m) &&
            (!(nth(2, ins) == m)) &&
            al_truthy(&(xa_be_x64_pp_flags_dead_p(rest, 16)))) {
            cons(cons(vec![56, m, nth(2, ins)], acc), rest)
        } else if (((op == 35) || (op == 34) || (op == 36) || (op == 11) || (op == 12)) &&
            (!(head(tail(ins)) == m))) {
            xa_be_x64_ext_scan_zext32_second(m, rest, lt_m, al_wrap((fuel - 1)), cons(ins, acc))
        } else if (((op == 23) || (op == 24) || (op == 25) || (op == 27) || (op == 1)) &&
            (!(head(tail(ins)) == m)) &&
            (!(nth(2, ins) == m))) {
            xa_be_x64_ext_scan_zext32_second(m, rest, lt_m, al_wrap((fuel - 1)), cons(ins, acc))
        } else {
            None
        }
    }
}

/// Fold `(4 m 0xffffffff)` + `and` into `(56 d s)` and drop local duplicate `(22 a b) (5/6 cc trap)` bounds checks.
// local
fn xa_be_x64_ext_zext_dup_loop(xs: Val, lt_m: Val, p_a: Val, p_b: Val, p_cc: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else {
        let ins = head(xs);
        let op = head(ins);
        let r1 = tail(xs);
        if ((op == 4) && (!(xa_be_x64_ext_try_zext32(ins, r1, lt_m)).is_none())) {
            let m = xa_be_x64_ext_try_zext32(ins, r1, lt_m);
            xa_be_x64_ext_zext_dup_loop(tail(m), lt_m, -1, -1, "", append(head(m), acc))
        } else if ((op == 22) &&
            pairp(r1) &&
            ((head(head(r1)) == 5) || (head(head(r1)) == 6)) &&
            al_truthy(&(xa_be_x64_sp_trap_lbl_p(nth(2, head(r1)), lt_m)))) {
            let a = head(tail(ins));
            let b = nth(2, ins);
            let cc = head(tail(head(r1)));
            if ((a == p_a) &&
                (b == p_b) &&
                (cc == p_cc) &&
                al_truthy(&(xa_be_x64_pp_flags_dead_p(tail(r1), 16)))) {
                xa_be_x64_ext_zext_dup_loop(tail(r1), lt_m, p_a, p_b, p_cc, acc)
            } else {
                xa_be_x64_ext_zext_dup_loop(tail(r1), lt_m, a, b, cc, cons(head(r1), cons(ins, acc)))
            }
        } else if ((op == 0) ||
            (op == 5) ||
            (op == 6) ||
            (op == 7) ||
            (op == 8) ||
            (op == 9) ||
            (op == 21) ||
            (op == 59) ||
            (op == 60)) {
            xa_be_x64_ext_zext_dup_loop(r1, lt_m, -1, -1, "", cons(ins, acc))
        } else {
            let dm = xa_be_x64_ext_def_mask(ins);
            let keep = (
                (p_a >= 0) &&
                (((dm & al_wrap((1 << (p_a & 63)))) == 0) && ((dm & al_wrap((1 << (p_b & 63)))) == 0))
            );
            xa_be_x64_ext_zext_dup_loop(r1, lt_m, (if al_truthy(&(keep)) { p_a } else { -1 }), (if al_truthy(&(keep)) { p_b } else { -1 }), (if al_truthy(&(keep)) { p_cc } else { "" }), cons(ins, acc))
        }
    }
}

/// Extended post-liveness micro-peepholes for `single-ret-p` functions (u16-join/pair, lea+mem, bs16, zext32, dup-cmp).
/// Fails closed if the function contains any indirect register jump (`op 60`).
pub fn xa_be_x64_pp_ext_pass(ir: Val) -> Val {
    if (ir.is_none() || al_truthy(&(xa_be_x64_ext_has_indirect_p(ir)))) {
        ir
    } else {
        let lt1 = xa_be_x64_pp_lbl_tails(ir, HashMap::new());
        let lrc1 = xa_be_x64_ext_lbl_refs(ir, HashMap::new());
        let ir1 = xa_be_x64_ext_u16_lea_loop(ir, lt1, lrc1, None);
        let lt2 = xa_be_x64_pp_lbl_tails(ir1, HashMap::new());
        let ir2 = xa_be_x64_ext_u16_pair_loop(ir1, lt2, None);
        let lt3 = xa_be_x64_pp_lbl_tails(ir2, HashMap::new());
        let lrc3 = xa_be_x64_ext_lbl_refs(ir2, HashMap::new());
        let ir3 = xa_be_x64_ext_bs16_loop(ir2, lt3, lrc3, 0, 0, 0, None);
        let lt4 = xa_be_x64_pp_lbl_tails(ir3, HashMap::new());
        xa_be_x64_ext_zext_dup_loop(ir3, lt4, -1, -1, "", None)
    }
}

/// Mark every `[rbp+off]` slot touched by non-64-bit, address-taking, or overlapping accesses as ineligible.
/// Fails closed (`nil`) if any body op writes `rbp`/`rsp` or reads/escapes `rbp` (5) or `rsp` (4) outside epilogue.
// local
fn xa_be_x64_sp_scan_rbp(xs: Val, bad_m: Val, offs_m: Val) -> Val {
    if xs.is_none() {
        cons(bad_m, offs_m)
    } else {
        let ins = head(xs);
        let op = head(ins);
        if ((op == 2) && (nth(2, ins) == 5)) {
            if ((head(tail(ins)) == 5) || (head(tail(ins)) == 4)) {
                None
            } else {
                let off = nth(3, ins);
                xa_be_x64_sp_scan_rbp(tail(xs), (if ((off >= -8) || (!((off & 7) == 0))) { map_put(bad_m, off, true) } else { bad_m }), map_put(offs_m, off, al_wrap(((if offs_m.contains_key(off) { offs_m.get(off) } else { 0 }) + 1))))
            }
        } else if (((op == 3) || (op == 142)) && (nth(1, ins) == 5)) {
            if ((op == 3) && ((nth(3, ins) == 5) || (nth(3, ins) == 4))) {
                None
            } else {
                let off = nth(2, ins);
                xa_be_x64_sp_scan_rbp(tail(xs), (if ((off >= -8) || (!((off & 7) == 0))) { map_put(bad_m, off, true) } else { bad_m }), map_put(offs_m, off, al_wrap(((if offs_m.contains_key(off) { offs_m.get(off) } else { 0 }) + 1))))
            }
        } else if ((ins == vec![18, 5]) ||
            (ins == vec![19, 5]) ||
            (ins == vec![1, 5, 4]) ||
            (ins == vec![1, 4, 5])) {
            xa_be_x64_sp_scan_rbp(tail(xs), bad_m, offs_m)
        } else if (al_truthy(&(xa_be_x64_sp_mentions_reg_p(ins, 5))) ||
            al_truthy(&(xa_be_x64_sp_mentions_reg_p(ins, 4)))) {
            None
        } else {
            xa_be_x64_sp_scan_rbp(tail(xs), bad_m, offs_m)
        }
    }
}

/// True when `ins` uses GPR `r` in any explicit operand position (conservative `t` on unknown ops).
// local
fn xa_be_x64_sp_mentions_reg_p(ins: Val, r: Val) -> Val {
    let op = head(ins);
    if ((op == 0) ||
        (op == 5) ||
        (op == 6) ||
        (op == 7) ||
        (op == 8) ||
        (op == 9) ||
        (op == 20) ||
        (op == 21) ||
        (op == 50) ||
        (op == 51) ||
        (op == 52) ||
        (op == 75) ||
        (op == 186) ||
        (op == 191)) {
        None
    } else if ((op == 1) ||
        (op == 2) ||
        (op == 14) ||
        (op == 22) ||
        (op == 23) ||
        (op == 24) ||
        (op == 25) ||
        (op == 26) ||
        (op == 27) ||
        (op == 28) ||
        (op == 29) ||
        (op == 30) ||
        (op == 37) ||
        (op == 38) ||
        (op == 56) ||
        (op == 69) ||
        (op == 77) ||
        (op == 78) ||
        (op == 135) ||
        (op == 139) ||
        (op == 143) ||
        (op == 245) ||
        (op == 163) ||
        (op == 189)) {
        ((nth(1, ins) == r) || (nth(2, ins) == r))
    } else if ((op == 3) ||
        (op == 39) ||
        (op == 72) ||
        (op == 73) ||
        (op == 74) ||
        (op == 136) ||
        (op == 144)) {
        ((nth(1, ins) == r) || (nth(3, ins) == r))
    } else if ((op == 4) ||
        (op == 10) ||
        (op == 11) ||
        (op == 12) ||
        (op == 13) ||
        (op == 15) ||
        (op == 16) ||
        (op == 18) ||
        (op == 19) ||
        (op == 31) ||
        (op == 32) ||
        (op == 33) ||
        (op == 34) ||
        (op == 35) ||
        (op == 36) ||
        (op == 57) ||
        (op == 58) ||
        (op == 61) ||
        (op == 62) ||
        (op == 63) ||
        (op == 64) ||
        (op == 65) ||
        (op == 66) ||
        (op == 238) ||
        (op == 67) ||
        (op == 70) ||
        (op == 137) ||
        (op == 138) ||
        (op == 207) ||
        (op == 141) ||
        (op == 142) ||
        (op == 183)) {
        (nth(1, ins) == r)
    } else if ((op == 40) ||
        (op == 41) ||
        (op == 42) ||
        (op == 43) ||
        (op == 44) ||
        (op == 45) ||
        (op == 120) ||
        (op == 148) ||
        (op == 187) ||
        (op == 188) ||
        (op == 190) ||
        (op == 246) ||
        (op == 247) ||
        (op == 248)) {
        ((nth(1, ins) == r) || ((nth(2, ins) == r) || (nth(3, ins) == r)))
    } else if ((op == 76) || (op == 145)) {
        ((nth(2, ins) == r) || (nth(3, ins) == r))
    } else if ((op == 17) || (op == 140)) {
        (nth(2, ins) == r)
    } else {
        true
    }
}

/// Index instructions into a vector and map each local label `(0 L)` to its vector index.
// local
fn xa_be_x64_sp_index_ir(xs: Val, idx: Val, lbl_m: Val, acc: Val) -> Val {
    if xs.is_none() {
        cons(apply(vec, reverse(acc)), lbl_m)
    } else {
        let ins = head(xs);
        let lm1 = (if (head(ins) == 0) { map_put(lbl_m, nth(1, ins), idx) } else { lbl_m });
        xa_be_x64_sp_index_ir(tail(xs), al_wrap((idx + 1)), lm1, cons(ins, acc))
    }
}

/// Count definitions of each callee-saved GPR (`3, 12, 13, 14, 15`) across `v` (outside prologue/epilogue saves and direct calls).
// local
fn xa_be_x64_sp_cs_defs(v: Val, i: Val, n: Val, save_off_m: Val, cnt_m: Val, idx_m: Val) -> Val {
    if (i >= n) {
        cons(cnt_m, idx_m)
    } else {
        let ins = al_vec_ref(v, i);
        let op = head(ins);
        if ((op == 9) || ((op == 2) && (nth(2, ins) == 5) && save_off_m.contains_key(nth(3, ins)))) {
            xa_be_x64_sp_cs_defs(v, al_wrap((i + 1)), n, save_off_m, cnt_m, idx_m)
        } else {
            let dm = (xa_be_x64_ext_def_mask(ins) & 61448);
            if (dm == 0) {
                xa_be_x64_sp_cs_defs(v, al_wrap((i + 1)), n, save_off_m, cnt_m, idx_m)
            } else {
                let c1 = xa_be_x64_sp_add_cs_bits(dm, cnt_m, vec![3, 12, 13, 14, 15]);
                let ix1 = xa_be_x64_sp_set_cs_idx(dm, i, idx_m, vec![3, 12, 13, 14, 15]);
                xa_be_x64_sp_cs_defs(v, al_wrap((i + 1)), n, save_off_m, c1, ix1)
            }
        }
    }
}

/// Increment def counts for callee-saved regs set in bitmask `dm`.
// local
fn xa_be_x64_sp_add_cs_bits(dm: Val, m: Val, rs: Val) -> Val {
    if rs.is_none() {
        m
    } else {
        let r = head(rs);
        xa_be_x64_sp_add_cs_bits(dm, if ((dm & al_wrap((1 << (r & 63)))) == 0) {
            m
        } else {
            map_put(m, r, al_wrap(((if m.contains_key(r) { m.get(r) } else { 0 }) + 1)))
        }, tail(rs))
    }
}

/// Record instruction index `i` for callee-saved regs set in bitmask `dm`.
// local
fn xa_be_x64_sp_set_cs_idx(dm: Val, i: Val, m: Val, rs: Val) -> Val {
    if rs.is_none() {
        m
    } else {
        let r = head(rs);
        xa_be_x64_sp_set_cs_idx(dm, i, (if ((dm & al_wrap((1 << (r & 63)))) == 0) { m } else { map_put(m, r, i) }), tail(rs))
    }
}

/// Exact 2-state `(idx . dirty)` BFS from `store-idx + 1` proving zero writes to callee-saved reg `xreg` occur on
/// any CFG path from `store-idx` to any load `(2 _ 5 off)` (stopping at re-definition `store-idx`, `ret`, or traps).
// local
fn xa_be_x64_sp_x_clean_p(v: Val, n: Val, lbl_m: Val, store_idx: Val, off: Val, xreg: Val, work: Val, vis: Val) -> Val {
    if work.is_none() {
        true
    } else {
        let st = head(work);
        let i = head(st);
        let dirty = tail(st);
        let key = (al_wrap((i << 1)) | dirty);
        let rest = tail(work);
        if ((i < 0) || (i >= n) || (i == store_idx) || vis.contains_key(key)) {
            xa_be_x64_sp_x_clean_p(v, n, lbl_m, store_idx, off, xreg, rest, vis)
        } else {
            let vis1 = map_put(vis, key, true);
            let ins = al_vec_ref(v, i);
            let op = head(ins);
            if ((dirty == 1) && (op == 2) && (nth(2, ins) == 5) && (nth(3, ins) == off)) {
                None
            } else if ((op == 60) || (op == 59) || (op == 46) || (op == 47) || (op == 48) || (op == 49)) {
                None
            } else if (op == 21) {
                xa_be_x64_sp_x_clean_p(v, n, lbl_m, store_idx, off, xreg, rest, vis1)
            } else if (((op == 7) || (op == 8)) && al_truthy(&(xa_be_x64_noreturn_rt_p(nth(1, ins))))) {
                xa_be_x64_sp_x_clean_p(v, n, lbl_m, store_idx, off, xreg, rest, vis1)
            } else if ((op == 9) && al_truthy(&(xa_be_x64_noreturn_rt_p(nth(1, ins))))) {
                xa_be_x64_sp_x_clean_p(v, n, lbl_m, store_idx, off, xreg, rest, vis1)
            } else if ((op == 7) || (op == 8)) {
                let tgt = (if lbl_m.contains_key(nth(1, ins)) { lbl_m.get(nth(1, ins)) } else { -1 });
                if (tgt < 0) {
                    None
                } else {
                    xa_be_x64_sp_x_clean_p(v, n, lbl_m, store_idx, off, xreg, cons(cons(tgt, dirty), rest), vis1)
                }
            } else if ((op == 5) || (op == 6)) {
                let tgt = nth(2, ins);
                if al_truthy(&(xa_be_x64_noreturn_rt_p(tgt))) {
                    xa_be_x64_sp_x_clean_p(v, n, lbl_m, store_idx, off, xreg, cons(cons(al_wrap((i + 1)), dirty), rest), vis1)
                } else if lbl_m.contains_key(tgt) {
                    xa_be_x64_sp_x_clean_p(v, n, lbl_m, store_idx, off, xreg, cons(cons(lbl_m.get(tgt), dirty), cons(cons(al_wrap((i + 1)), dirty), rest)), vis1)
                } else {
                    None
                }
            } else {
                let writes_x = ((!(op == 9)) && (!((xa_be_x64_ext_def_mask(ins) & al_wrap((1 << (xreg & 63)))) == 0)));
                let d1 = (if al_truthy(&(writes_x)) { 1 } else { dirty });
                xa_be_x64_sp_x_clean_p(v, n, lbl_m, store_idx, off, xreg, cons(cons(al_wrap((i + 1)), d1), rest), vis1)
            }
        }
    }
}

/// Inspect spill slot `off` in body vector `v`: returns `(list kind store-idx base-r x-r disp)` where `kind` is
/// `'remat` (delete store, emit `lea disp(base-r, x-r, 1)`) or `'fold` (fold `base-r` into store), or nil.
// local
fn xa_be_x64_sp_check_add_slot(v: Val, n: Val, lbl_m: Val, lt_m: Val, off: Val, cs_cnt: Val, cs_idx: Val) -> Val {
    let st = xa_be_x64_sp_scan_slot_uses(v, 0, n, lt_m, off, -1, 0, -1, 0);
    if (st.is_none() || (!(nth(1, st) == 1)) || (nth(3, st) <= 0) || (nth(2, st) < 0)) {
        None
    } else {
        let sidx = nth(0, st);
        let base_r = nth(2, st);
        if ((sidx <= 0) ||
            (!((if cs_cnt.contains_key(base_r) { cs_cnt.get(base_r) } else { 0 }) == 1)) ||
            (cs_idx.get(base_r) >= sidx)) {
            None
        } else {
            let sins = al_vec_ref(v, sidx);
            let pins = al_vec_ref(v, al_wrap((sidx - 1)));
            if (!((head(sins) == 3) &&
                (nth(1, sins) == 5) &&
                (nth(2, sins) == off) &&
                (head(pins) == 14) &&
                (head(tail(pins)) == nth(3, sins)) &&
                (!(nth(2, pins) == 4)) &&
                (!(nth(2, pins) == 5)) &&
                (!(nth(2, pins) == base_r)) &&
                (!(head(tail(pins)) == 4)) &&
                (!(head(tail(pins)) == 5)) &&
                al_truthy(&(xa_be_x64_i32_fits(nth(3, pins)))) &&
                al_truthy(&(xa_be_x64_pp_overwrites_soon_p(
                    nth(3, sins),
                    xa_be_x64_sp_vec_tail(v, al_wrap((sidx + 1)), n, None),
                    lt_m,
                    32
                ))))) {
                None
            } else {
                let xr = nth(2, pins);
                let disp = nth(3, pins);
                if (((xr == 3) || (xr == 12) || (xr == 13) || (xr == 14) || (xr == 15)) &&
                    al_truthy(&(xa_be_x64_sp_x_clean_p(v, n, lbl_m, sidx, off, xr, vec![cons(al_wrap((sidx + 1)), 0)], HashMap::new())))) {
                    vec![sym("remat"), sidx, base_r, xr, disp]
                } else if (nth(3, st) >= 2) {
                    vec![sym("fold"), sidx, base_r, xr, disp]
                } else {
                    None
                }
            }
        }
    }
}

/// Build a short tail list of up to 40 instructions from `v` starting at `i` for dead-register/flag checks.
// local
fn xa_be_x64_sp_vec_tail(v: Val, i: Val, n: Val, acc: Val) -> Val {
    if ((i >= n) || (xa_list_len(acc) >= 40)) {
        reverse(acc)
    } else {
        xa_be_x64_sp_vec_tail(v, al_wrap((i + 1)), n, cons(al_vec_ref(v, i), acc))
    }
}

/// Scan all stores and loads of `[rbp+off]` in `v`, verifying every load is `(2 d 5 off) (23 d B)` with same `B`.
// local
fn xa_be_x64_sp_scan_slot_uses(v: Val, i: Val, n: Val, lt_m: Val, off: Val, sidx: Val, scnt: Val, base_r: Val, lcnt: Val) -> Val {
    if (i >= n) {
        vec![sidx, scnt, base_r, lcnt]
    } else {
        let ins = al_vec_ref(v, i);
        let op = head(ins);
        if ((op == 3) && (nth(1, ins) == 5) && (nth(2, ins) == off)) {
            xa_be_x64_sp_scan_slot_uses(v, al_wrap((i + 1)), n, lt_m, off, i, al_wrap((scnt + 1)), base_r, lcnt)
        } else if ((op == 142) && (nth(1, ins) == 5) && (nth(2, ins) == off)) {
            None
        } else if ((op == 2) && (nth(2, ins) == 5) && (nth(3, ins) == off)) {
            if (al_wrap((i + 1)) >= n) {
                None
            } else {
                let nxt = al_vec_ref(v, al_wrap((i + 1)));
                let d = head(tail(ins));
                let b = nth(2, nxt);
                if ((head(nxt) == 23) &&
                    (head(tail(nxt)) == d) &&
                    (!(b == d)) &&
                    ((b == 3) || (b == 12) || (b == 13) || (b == 14) || (b == 15)) &&
                    ((base_r < 0) || (base_r == b)) &&
                    al_truthy(&(xa_be_x64_pp_flags_dead_p(xa_be_x64_sp_vec_tail(v, al_wrap((i + 2)), n, None), 40)))) {
                    xa_be_x64_sp_scan_slot_uses(v, al_wrap((i + 2)), n, lt_m, off, sidx, scnt, b, al_wrap((lcnt + 1)))
                } else {
                    None
                }
            }
        } else {
            xa_be_x64_sp_scan_slot_uses(v, al_wrap((i + 1)), n, lt_m, off, sidx, scnt, base_r, lcnt)
        }
    }
}

/// Collect eligible `'remat` / `'fold` plans across candidate spill offsets `ks` (`off -> plan`).
// local
fn xa_be_x64_sp_collect_add_plans(ks: Val, bad_m: Val, cs_floor: Val, v: Val, n: Val, lbl_m: Val, lt_m: Val, cs_cnt: Val, cs_idx: Val, acc: Val) -> Val {
    if ks.is_none() {
        acc
    } else {
        let off = head(ks);
        if ((off >= cs_floor) || bad_m.contains_key(off)) {
            xa_be_x64_sp_collect_add_plans(tail(ks), bad_m, cs_floor, v, n, lbl_m, lt_m, cs_cnt, cs_idx, acc)
        } else {
            let pl = xa_be_x64_sp_check_add_slot(v, n, lbl_m, lt_m, off, cs_cnt, cs_idx);
            xa_be_x64_sp_collect_add_plans(tail(ks), bad_m, cs_floor, v, n, lbl_m, lt_m, cs_cnt, cs_idx, (if pl.is_none() { acc } else { map_put(acc, off, pl) }))
        }
    }
}

/// Apply `'remat` and `'fold` plans (`off -> (list kind sidx base-r xr disp)`) to `v`, returning rewritten IR list.
// local
fn xa_be_x64_sp_apply_add_plans(v: Val, i: Val, n: Val, plans: Val, sidx_m: Val, acc: Val) -> Val {
    if (i >= n) {
        reverse(acc)
    } else {
        let ins = al_vec_ref(v, i);
        let op = head(ins);
        if sidx_m.contains_key(al_wrap((i + 1))) {
            let pl = sidx_m.get(al_wrap((i + 1)));
            let kind = nth(0, pl);
            let sins = al_vec_ref(v, al_wrap((i + 1)));
            if al_eq(kind, sym("remat")) {
                xa_be_x64_sp_apply_add_plans(v, al_wrap((i + 2)), n, plans, sidx_m, acc)
            } else {
                xa_be_x64_sp_apply_add_plans(v, al_wrap((i + 2)), n, plans, sidx_m, cons(sins, cons(vec![148, head(tail(ins)), nth(2, pl), nth(3, pl), 0, nth(4, pl)], acc)))
            }
        } else if ((op == 2) && (nth(2, ins) == 5) && plans.contains_key(nth(3, ins))) {
            let pl = plans.get(nth(3, ins));
            let kind = nth(0, pl);
            let d = head(tail(ins));
            if al_eq(kind, sym("remat")) {
                xa_be_x64_sp_apply_add_plans(v, al_wrap((i + 2)), n, plans, sidx_m, cons(vec![148, d, nth(2, pl), nth(3, pl), 0, nth(4, pl)], acc))
            } else {
                xa_be_x64_sp_apply_add_plans(v, al_wrap((i + 2)), n, plans, sidx_m, cons(ins, acc))
            }
        } else {
            xa_be_x64_sp_apply_add_plans(v, al_wrap((i + 1)), n, plans, sidx_m, cons(ins, acc))
        }
    }
}

/// Index `plans` by `sidx -> plan` for O(1) lookup at `(sidx - 1)`.
// local
fn xa_be_x64_sp_plans_by_sidx(ks: Val, plans: Val, acc: Val) -> Val {
    if ks.is_none() {
        acc
    } else {
        let pl = plans.get(head(ks));
        xa_be_x64_sp_plans_by_sidx(tail(ks), plans, map_put(acc, nth(1, pl), pl))
    }
}

/// Rematerialize or base-fold single-def `[rbp+off]` spills whose every load immediately adds an entry-constant GPR.
// local
fn xa_be_x64_remat_add_spills(ir: Val) -> Val {
    let sp = xa_be_x64_fcs_split_pro(ir, None);
    if sp.is_none() {
        ir
    } else {
        let saves = nth(1, sp);
        let sm = xa_be_x64_fcs_save_maps(saves, HashMap::new(), HashMap::new());
        let cs_floor = xa_be_x64_sp_min_off(saves, -8);
        let scan = xa_be_x64_sp_scan_rbp(nth(2, sp), HashMap::new(), HashMap::new());
        if scan.is_none() {
            ir
        } else {
            let ix = xa_be_x64_sp_index_ir(nth(2, sp), 0, HashMap::new(), None);
            let v = head(ix);
            let lbl_m = tail(ix);
            let n = v.len();
            let lt_m = xa_be_x64_pp_lbl_tails(nth(2, sp), HashMap::new());
            let cd = xa_be_x64_sp_cs_defs(v, 0, n, tail(sm), HashMap::new(), HashMap::new());
            let plans = xa_be_x64_sp_collect_add_plans(map_keys(tail(scan)), head(scan), cs_floor, v, n, lbl_m, lt_m, head(cd), tail(cd), HashMap::new());
            if (plans.len() == 0) {
                ir
            } else {
                let sidx_m = xa_be_x64_sp_plans_by_sidx(map_keys(plans), plans, HashMap::new());
                let nb = xa_be_x64_sp_apply_add_plans(v, 0, n, plans, sidx_m, None);
                xa_rev_prepend(nth(0, sp), nb)
            }
        }
    }
}

/// Minimum negative rbp offset among prologue `saves`, or `cur` when empty.
// local
fn xa_be_x64_sp_min_off(saves: Val, cur: Val) -> Val {
    if saves.is_none() {
        cur
    } else {
        let o = head(head(saves));
        xa_be_x64_sp_min_off(tail(saves), (if (o < cur) { o } else { cur }))
    }
}

/// Extract `(hdr . sub-k)` from reversed prologue prefix `pro-rev`, or nil when not an NHR `sub rsp, K` prologue.
// local
fn xa_be_x64_sp_pro_nhr_info(pro_rev: Val, hdr: Val, sub_k: Val) -> Val {
    if pro_rev.is_none() {
        if (numberp(hdr) && ((hdr & -256) == 1515870720) && numberp(sub_k) && (sub_k >= 48)) {
            cons(hdr, sub_k)
        } else {
            None
        }
    } else {
        let ins = head(pro_rev);
        let op = head(ins);
        if (op == 20) {
            xa_be_x64_sp_pro_nhr_info(tail(pro_rev), nth(1, ins), sub_k)
        } else if ((op == 12) && (nth(1, ins) == 4) && numberp(nth(2, ins))) {
            xa_be_x64_sp_pro_nhr_info(tail(pro_rev), hdr, nth(2, ins))
        } else {
            xa_be_x64_sp_pro_nhr_info(tail(pro_rev), hdr, sub_k)
        }
    }
}

/// Verify every `(21)` (`ret`) in framed body `xs` is directly preceded by `(1 4 5) (19 5)`, with zero indirect jumps
/// (`op 60`) and zero external non-noreturn `op 7`/`8` tail-jumps.
// local
fn xa_be_x64_sp_all_framed_rets_p(xs: Val, lbl_m: Val, prev2: Val, prev1: Val) -> Val {
    if xs.is_none() {
        true
    } else {
        let ins = head(xs);
        let op = head(ins);
        if (op == 60) {
            None
        } else if (((op == 7) || (op == 8)) &&
            (!(lbl_m.contains_key(nth(1, ins)))) &&
            (!(al_truthy(&(xa_be_x64_noreturn_rt_p(nth(1, ins))))))) {
            None
        } else if ((op == 21) && (!((prev2 == vec![1, 4, 5]) && (prev1 == vec![19, 5])))) {
            None
        } else {
            xa_be_x64_sp_all_framed_rets_p(tail(xs), lbl_m, prev1, ins)
        }
    }
}

/// BFS from index 0 proving zero load `(2 _ 5 off)` is reachable before a store `(3/142 5 off _)`.
/// Fails closed on indirect control flow (`op 59`/`60`) or inline data (`46..49`).
// local
fn xa_be_x64_sp_def_before_use_p(v: Val, n: Val, lbl_m: Val, off: Val, work: Val, vis: Val) -> Val {
    if work.is_none() {
        true
    } else {
        let i = head(work);
        let rest = tail(work);
        if ((i < 0) || (i >= n) || vis.contains_key(i)) {
            xa_be_x64_sp_def_before_use_p(v, n, lbl_m, off, rest, vis)
        } else {
            let vis1 = map_put(vis, i, true);
            let ins = al_vec_ref(v, i);
            let op = head(ins);
            if ((op == 2) && (nth(2, ins) == 5) && (nth(3, ins) == off)) {
                None
            } else if ((op == 60) || (op == 59) || (op == 46) || (op == 47) || (op == 48) || (op == 49)) {
                None
            } else if (((op == 3) || (op == 142)) && (nth(1, ins) == 5) && (nth(2, ins) == off)) {
                xa_be_x64_sp_def_before_use_p(v, n, lbl_m, off, rest, vis1)
            } else if (op == 21) {
                xa_be_x64_sp_def_before_use_p(v, n, lbl_m, off, rest, vis1)
            } else if (((op == 7) || (op == 8) || (op == 9)) && al_truthy(&(xa_be_x64_noreturn_rt_p(nth(1, ins))))) {
                xa_be_x64_sp_def_before_use_p(v, n, lbl_m, off, rest, vis1)
            } else if ((op == 7) || (op == 8)) {
                let tgt = (if lbl_m.contains_key(nth(1, ins)) { lbl_m.get(nth(1, ins)) } else { -1 });
                if (tgt < 0) {
                    None
                } else {
                    xa_be_x64_sp_def_before_use_p(v, n, lbl_m, off, cons(tgt, rest), vis1)
                }
            } else if ((op == 5) || (op == 6)) {
                let tgt = nth(2, ins);
                if al_truthy(&(xa_be_x64_noreturn_rt_p(tgt))) {
                    xa_be_x64_sp_def_before_use_p(v, n, lbl_m, off, cons(al_wrap((i + 1)), rest), vis1)
                } else if lbl_m.contains_key(tgt) {
                    xa_be_x64_sp_def_before_use_p(v, n, lbl_m, off, cons(lbl_m.get(tgt), cons(al_wrap((i + 1)), rest)), vis1)
                } else {
                    None
                }
            } else {
                xa_be_x64_sp_def_before_use_p(v, n, lbl_m, off, cons(al_wrap((i + 1)), rest), vis1)
            }
        }
    }
}

/// First unused 8-byte save slot in `(-16 -24 -32 -40 -48)` absent from `used-offs` and within `sub-k`.
// local
fn xa_be_x64_sp_free_save_slot(cands: Val, used_offs: Val, min_off: Val) -> Val {
    if cands.is_none() {
        None
    } else if ((head(cands) >= min_off) && (!used_offs.contains_key(head(cands)))) {
        head(cands)
    } else {
        xa_be_x64_sp_free_save_slot(tail(cands), used_offs, min_off)
    }
}

/// Pick the highest-access clean spill slot `off < -48` with `>= 4` accesses and def-before-use proven.
// local
fn xa_be_x64_sp_pick_hot_slot(ks: Val, bad_m: Val, offs_m: Val, v: Val, n: Val, lbl_m: Val, best_off: Val, best_cnt: Val) -> Val {
    if ks.is_none() {
        best_off
    } else {
        let off = head(ks);
        let cnt = offs_m.get(off);
        if ((off < -48) &&
            (!bad_m.contains_key(off)) &&
            (cnt >= 4) &&
            (cnt > best_cnt) &&
            al_truthy(&(xa_be_x64_sp_def_before_use_p(v, n, lbl_m, off, vec![0], HashMap::new())))) {
            xa_be_x64_sp_pick_hot_slot(tail(ks), bad_m, offs_m, v, n, lbl_m, off, cnt)
        } else {
            xa_be_x64_sp_pick_hot_slot(tail(ks), bad_m, offs_m, v, n, lbl_m, best_off, best_cnt)
        }
    }
}

/// Rewrite body replacing `[rbp+off]` accesses with free callee-saved GPR `reg` and inserting `(2 reg 5 save-off)`
/// before every `(1 4 5) (19 5) (21)` epilogue.
// local
fn xa_be_x64_sp_rewrite_body(xs: Val, off: Val, reg: Val, save_off: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else {
        let ins = head(xs);
        let op = head(ins);
        if ((ins == vec![1, 4, 5]) &&
            pairp(tail(xs)) &&
            (head(tail(xs)) == vec![19, 5]) &&
            pairp(tail(tail(xs))) &&
            (head(tail(tail(xs))) == vec![21])) {
            xa_be_x64_sp_rewrite_body(tail(tail(tail(xs))), off, reg, save_off, cons(vec![21], cons(vec![19, 5], cons(vec![1, 4, 5], cons(vec![2, reg, 5, save_off], acc)))))
        } else if ((op == 2) && (nth(2, ins) == 5) && (nth(3, ins) == off)) {
            let d = head(tail(ins));
            xa_be_x64_sp_rewrite_body(tail(xs), off, reg, save_off, (if (d == reg) { acc } else { cons(vec![1, d, reg], acc) }))
        } else if ((op == 3) && (nth(1, ins) == 5) && (nth(2, ins) == off)) {
            let s = nth(3, ins);
            xa_be_x64_sp_rewrite_body(tail(xs), off, reg, save_off, (if (s == reg) { acc } else { cons(vec![1, reg, s], acc) }))
        } else if ((op == 142) && (nth(1, ins) == 5) && (nth(2, ins) == off)) {
            let k = nth(3, ins);
            xa_be_x64_sp_rewrite_body(tail(xs), off, reg, save_off, cons(
                if ((k == 0) && al_truthy(&(xa_be_x64_pp_flags_dead_p(tail(xs), 16)))) {
                    vec![163, reg, reg]
                } else {
                    vec![4, reg, k]
                },
                acc
            ))
        } else {
            xa_be_x64_sp_rewrite_body(tail(xs), off, reg, save_off, cons(ins, acc))
        }
    }
}

/// Patch reversed prologue prefix updating `(20 hdr)` to `new-hdr` and appending `(3 5 save-off reg)`.
// local
fn xa_be_x64_sp_patch_pro(pro_rev: Val, new_hdr: Val, save_off: Val, reg: Val, acc: Val) -> Val {
    if pro_rev.is_none() {
        cons(vec![3, 5, save_off, reg], reverse(acc))
    } else {
        let ins = head(pro_rev);
        xa_be_x64_sp_patch_pro(tail(pro_rev), new_hdr, save_off, reg, cons((if (head(ins) == 20) { vec![20, new_hdr] } else { ins }), acc))
    }
}

/// Map GPR id in `{3, 12, 13, 14, 15}` to its NHR name string.
// local
fn xa_be_x64_sp_cs_name(r: Val) -> Val {
    if (r == 3) {
        "rbx"
    } else if (r == 12) {
        "r12"
    } else if (r == 13) {
        "r13"
    } else if (r == 14) {
        "r14"
    } else if (r == 15) {
        "r15"
    } else {
        None
    }
}

/// Convert prologue `(off . r)` saves plus `(save-off . reg)` to `(reg-name . off)` pairs for `xa-be-x64-nhr-hdr-tag`.
// local
fn xa_be_x64_sp_saves_to_named(saves: Val, acc: Val) -> Val {
    if saves.is_none() {
        acc
    } else {
        let sv = head(saves);
        xa_be_x64_sp_saves_to_named(tail(saves), cons(cons(xa_be_x64_sp_cs_name(tail(sv)), head(sv)), acc))
    }
}

/// Cleanup immediate register copies introduced by spill promotion into `reg` (e.g. `mov reg, r11; mov [b+d], r11`).
// local
fn xa_be_x64_sp_cleanup_reg(xs: Val, reg: Val, lt_m: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else {
        let ins = head(xs);
        let op = head(ins);
        let r1 = tail(xs);
        if ((op == 2) &&
            (!(head(tail(ins)) == reg)) &&
            (!(head(tail(ins)) == 4)) &&
            (!(head(tail(ins)) == 5)) &&
            pairp(r1) &&
            (head(r1) == vec![1, reg, head(tail(ins))]) &&
            al_truthy(&(xa_be_x64_pp_overwrites_soon_p(head(tail(ins)), tail(r1), lt_m, 12)))) {
            xa_be_x64_sp_cleanup_reg(tail(r1), reg, lt_m, cons(vec![2, reg, nth(2, ins), nth(3, ins)], acc))
        } else if ((ins == vec![1, 11, reg]) &&
            pairp(r1) &&
            (head(head(r1)) == 3) &&
            (nth(3, head(r1)) == 11) &&
            (!(nth(1, head(r1)) == 11)) &&
            al_truthy(&(xa_be_x64_pp_overwrites_soon_p(11, tail(r1), lt_m, 12)))) {
            xa_be_x64_sp_cleanup_reg(tail(r1), reg, lt_m, cons(vec![3, nth(1, head(r1)), nth(2, head(r1)), reg], acc))
        } else if ((op == 1) &&
            (nth(2, ins) == reg) &&
            (!(head(tail(ins)) == reg)) &&
            (!(head(tail(ins)) == 4)) &&
            (!(head(tail(ins)) == 5)) &&
            pairp(r1) &&
            ((head(head(r1)) == 23) || (head(head(r1)) == 11)) &&
            (head(tail(head(r1))) == head(tail(ins))) &&
            ((head(head(r1)) == 11) || (!(nth(2, head(r1)) == head(tail(ins))))) &&
            pairp(tail(r1)) &&
            (head(tail(r1)) == vec![1, reg, head(tail(ins))]) &&
            al_truthy(&(xa_be_x64_pp_overwrites_soon_p(head(tail(ins)), tail(tail(r1)), lt_m, 12)))) {
            xa_be_x64_sp_cleanup_reg(tail(tail(r1)), reg, lt_m, cons(vec![head(head(r1)), reg, nth(2, head(r1))], acc))
        } else {
            xa_be_x64_sp_cleanup_reg(r1, reg, lt_m, cons(ins, acc))
        }
    }
}

/// Find the first completely unused callee-saved GPR in `cands` absent from `used-mask`.
// local
fn xa_be_x64_sp_find_free_cs(cands: Val, used_mask: Val) -> Val {
    if cands.is_none() {
        None
    } else if ((used_mask & al_wrap((1 << (head(cands) & 63)))) == 0) {
        head(cands)
    } else {
        xa_be_x64_sp_find_free_cs(tail(cands), used_mask)
    }
}

/// Collect bitmask of callee-saved GPRs referenced in framed body `xs` (ignoring frame-pointer push/pop/mov).
// local
fn xa_be_x64_sp_used_cs_mask(xs: Val, acc: Val) -> Val {
    if xs.is_none() {
        acc
    } else {
        let ins = head(xs);
        if ((ins == vec![18, 5]) ||
            (ins == vec![19, 5]) ||
            (ins == vec![1, 5, 4]) ||
            (ins == vec![1, 4, 5]) ||
            (head(ins) == 20)) {
            xa_be_x64_sp_used_cs_mask(tail(xs), acc)
        } else {
            xa_be_x64_sp_used_cs_mask(tail(xs), (acc | xa_be_x64_crf_ins_cs_mask(ins)))
        }
    }
}

/// Collect bitmask of callee-saved GPRs already saved in prologue `saves` (`(off . reg)` pairs).
// local
fn xa_be_x64_sp_saves_mask(saves: Val, acc: Val) -> Val {
    if saves.is_none() {
        acc
    } else {
        xa_be_x64_sp_saves_mask(tail(saves), (acc | al_wrap((1 << (tail(head(saves)) & 63)))))
    }
}

/// Promote the hottest clean def-before-use `[rbp+off]` spill slot into a completely unused NHR callee-saved GPR.
// local
fn xa_be_x64_promote_one_spill(ir: Val) -> Val {
    let sp = xa_be_x64_fcs_split_pro(ir, None);
    if sp.is_none() {
        ir
    } else {
        let pro_rev = nth(0, sp);
        let saves = nth(1, sp);
        let body = nth(2, sp);
        let nhr_info = xa_be_x64_sp_pro_nhr_info(pro_rev, None, None);
        let ix = xa_be_x64_sp_index_ir(body, 0, HashMap::new(), None);
        if (nhr_info.is_none() ||
            (!(al_truthy(&(xa_be_x64_sp_all_framed_rets_p(body, tail(ix), None, None)))))) {
            ir
        } else {
            let used_cs = xa_be_x64_sp_used_cs_mask(body, xa_be_x64_sp_saves_mask(saves, 0));
            let free_r = xa_be_x64_sp_find_free_cs(vec![13, 12, 3, 14, 15], used_cs);
            if free_r.is_none() {
                ir
            } else {
                let scan = xa_be_x64_sp_scan_rbp(body, HashMap::new(), HashMap::new());
                if scan.is_none() {
                    ir
                } else {
                    let sm = xa_be_x64_fcs_save_maps(saves, HashMap::new(), HashMap::new());
                    let used_offs = xa_be_x64_sp_merge_keys(map_keys(tail(scan)), tail(sm));
                    let save_off = xa_be_x64_sp_free_save_slot(vec![-16, -24, -32, -40, -48], used_offs, al_wrap((-8 - tail(nhr_info))));
                    if save_off.is_none() {
                        ir
                    } else {
                        let hot_off = xa_be_x64_sp_pick_hot_slot(map_keys(tail(scan)), head(scan), tail(scan), head(ix), head(ix).len(), tail(ix), None, 0);
                        if hot_off.is_none() {
                            ir
                        } else {
                            let nsaves = cons(cons(save_off, free_r), saves);
                            let new_hdr = xa_be_x64_nhr_hdr_tag(xa_be_x64_sp_saves_to_named(nsaves, None));
                            let npro_rev = xa_be_x64_sp_patch_pro(pro_rev, new_hdr, save_off, free_r, None);
                            let nb0 = xa_be_x64_sp_rewrite_body(body, hot_off, free_r, save_off, None);
                            let nb1 = xa_be_x64_sp_cleanup_reg(nb0, free_r, xa_be_x64_pp_lbl_tails(nb0, HashMap::new()), None);
                            xa_rev_prepend(npro_rev, nb1)
                        }
                    }
                }
            }
        }
    }
}

/// Insert every key of list `ks` into map `m` with value `t`.
// local
fn xa_be_x64_sp_merge_keys(ks: Val, m: Val) -> Val {
    if ks.is_none() {
        m
    } else {
        xa_be_x64_sp_merge_keys(tail(ks), map_put(m, head(ks), true))
    }
}

/// Maximum numeric local label in `xs` (used to mint guaranteed-fresh local labels without `cmod`).
// local
fn xa_be_x64_sp_max_lbl(xs: Val, cur: Val) -> Val {
    if xs.is_none() {
        cur
    } else {
        let ins = head(xs);
        xa_be_x64_sp_max_lbl(tail(xs), if ((head(ins) == 0) && numberp(nth(1, ins)) && (nth(1, ins) > cur)) {
            nth(1, ins)
        } else {
            cur
        })
    }
}

/// True when `xs` starts with a straight-line noreturn trap jump/call `(5/6 "ne" L_trap)` where `L_trap` jumps
/// directly to a noreturn runtime trap (`rt_prim_oob`, etc.).
// local
fn xa_be_x64_sp_trap_lbl_p(lbl: Val, lt_m: Val) -> Val {
    if al_truthy(&(xa_be_x64_noreturn_rt_p(lbl))) {
        true
    } else if (!lt_m.contains_key(lbl)) {
        None
    } else {
        let tail_2 = lt_m.get(lbl);
        if pairp(tail_2) {
            if ((head(head(tail_2)) == 7) || (head(head(tail_2)) == 9)) {
                xa_be_x64_noreturn_rt_p(nth(1, head(tail_2)))
            } else {
                None
            }
        } else {
            None
        }
    }
}

/// Bitmask of callee-saved GPRs in `rs` whose total non-epilogue def count in `cs-cnt` is exactly 1.
// local
fn xa_be_x64_sp_single_cs_mask(cs_cnt: Val, rs: Val, acc: Val) -> Val {
    if rs.is_none() {
        acc
    } else {
        let r = head(rs);
        xa_be_x64_sp_single_cs_mask(cs_cnt, tail(rs), if (cs_cnt.contains_key(r) && (cs_cnt.get(r) == 1)) {
            (acc | al_wrap((1 << (r & 63))))
        } else {
            acc
        })
    }
}

/// Collect `(cs . mask)` alignment checks `(13 r K) (5/6 "ne" L_trap)` proven in the straight-line entry block
/// ONLY after `cs`'s unique def (`single-m`) has already executed (`seen-def`), or via an unmodified `src -> cs` copy.
// local
fn xa_be_x64_sp_entry_tests(xs: Val, lt_m: Val, single_m: Val, seen_def: Val, src_of_cs: Val, acc: Val) -> Val {
    if xs.is_none() {
        acc
    } else {
        let ins = head(xs);
        let op = head(ins);
        let r1 = tail(xs);
        if (op == 0) {
            acc
        } else if ((op == 1) &&
            (!(head(tail(ins)) == nth(2, ins))) &&
            (!((single_m & al_wrap((1 << (head(tail(ins)) & 63)))) == 0))) {
            let cs = head(tail(ins));
            let src = nth(2, ins);
            let cb = al_wrap((1 << (cs & 63)));
            let sm1 = map_put(xa_be_x64_sp_drop_src_map(map_keys(src_of_cs), cb, src_of_cs), src, cs);
            xa_be_x64_sp_entry_tests(r1, lt_m, single_m, (seen_def | cb), sm1, acc)
        } else if ((op == 13) &&
            numberp(nth(2, ins)) &&
            pairp(r1) &&
            ((head(head(r1)) == 5) || (head(head(r1)) == 6)) &&
            (head(tail(head(r1))) == "ne") &&
            al_truthy(&(xa_be_x64_sp_trap_lbl_p(nth(2, head(r1)), lt_m)))) {
            let r = head(tail(ins));
            let k = nth(2, ins);
            let cs = (if (!((seen_def & al_wrap((1 << (r & 63)))) == 0)) { r } else { (if src_of_cs.contains_key(r) { src_of_cs.get(r) } else { -1 }) });
            xa_be_x64_sp_entry_tests(tail(r1), lt_m, single_m, seen_def, src_of_cs, if (cs >= 0) {
                map_put(acc, cs, ((if acc.contains_key(cs) { acc.get(cs) } else { 0 }) | k))
            } else {
                acc
            })
        } else if ((op == 7) || (op == 8) || (op == 9) || (op == 21) || (op == 59) || (op == 60)) {
            acc
        } else if (((op == 5) || (op == 6)) && (!(al_truthy(&(xa_be_x64_sp_trap_lbl_p(nth(2, ins), lt_m)))))) {
            acc
        } else {
            let dm = xa_be_x64_ext_def_mask(ins);
            xa_be_x64_sp_entry_tests(r1, lt_m, single_m, (seen_def | (dm & single_m)), xa_be_x64_sp_drop_src_map(map_keys(src_of_cs), dm, src_of_cs), acc)
        }
    }
}

/// Drop any `src -> cs` entry in `m` whose `src` register is overwritten by `dm`.
// local
fn xa_be_x64_sp_drop_src_map(ks: Val, dm: Val, m: Val) -> Val {
    if ks.is_none() {
        m
    } else {
        let k = head(ks);
        xa_be_x64_sp_drop_src_map(tail(ks), dm, (if ((dm & al_wrap((1 << (k & 63)))) == 0) { m } else { map_del(m, k) }))
    }
}

/// Drop dominated redundant `(13 cs K) (5/6 "ne" L_trap)` alignment checks after entry when `(proven & K) == K`.
// local
fn xa_be_x64_sp_drop_dom_tests(xs: Val, lt_m: Val, proven: Val, seen_lbl: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else {
        let ins = head(xs);
        let op = head(ins);
        let r1 = tail(xs);
        if (op == 0) {
            xa_be_x64_sp_drop_dom_tests(r1, lt_m, proven, true, cons(ins, acc))
        } else if (al_truthy(&(seen_lbl)) &&
            (op == 13) &&
            proven.contains_key(head(tail(ins))) &&
            numberp(nth(2, ins)) &&
            ((proven.get(head(tail(ins))) & nth(2, ins)) == nth(2, ins)) &&
            pairp(r1) &&
            ((head(head(r1)) == 5) || (head(head(r1)) == 6)) &&
            (head(tail(head(r1))) == "ne") &&
            al_truthy(&(xa_be_x64_sp_trap_lbl_p(nth(2, head(r1)), lt_m))) &&
            al_truthy(&(xa_be_x64_pp_flags_dead_p(tail(r1), 16)))) {
            xa_be_x64_sp_drop_dom_tests(tail(r1), lt_m, proven, seen_lbl, acc)
        } else {
            xa_be_x64_sp_drop_dom_tests(r1, lt_m, proven, seen_lbl, cons(ins, acc))
        }
    }
}

/// Eliminate redundant post-entry `(test cs, K; jne trap)` checks already proved in the straight-line entry block.
// local
fn xa_be_x64_drop_entry_dom_tests(ir: Val) -> Val {
    let sp = xa_be_x64_fcs_split_pro(ir, None);
    if sp.is_none() {
        ir
    } else {
        let body = nth(2, sp);
        let sm = xa_be_x64_fcs_save_maps(nth(1, sp), HashMap::new(), HashMap::new());
        let ix = xa_be_x64_sp_index_ir(body, 0, HashMap::new(), None);
        let cd = xa_be_x64_sp_cs_defs(head(ix), 0, head(ix).len(), tail(sm), HashMap::new(), HashMap::new());
        let single_m = xa_be_x64_sp_single_cs_mask(head(cd), vec![3, 12, 13, 14, 15], 0);
        let lt_m = xa_be_x64_pp_lbl_tails(body, HashMap::new());
        let proven = xa_be_x64_sp_entry_tests(body, lt_m, single_m, 0, HashMap::new(), HashMap::new());
        if (proven.len() == 0) {
            ir
        } else {
            xa_rev_prepend(nth(0, sp), xa_be_x64_sp_drop_dom_tests(body, lt_m, proven, None, None))
        }
    }
}

/// True when `(0 lbl)` appears somewhere ahead in `xs` (ensures forward-only diamond threading).
// local
fn xa_be_x64_sp_lbl_ahead_p(lbl: Val, xs: Val) -> Val {
    if xs.is_none() {
        None
    } else if ((head(head(xs)) == 0) && (nth(1, head(xs)) == lbl)) {
        true
    } else {
        xa_be_x64_sp_lbl_ahead_p(lbl, tail(xs))
    }
}

/// Thread a fast-path diamond branch `(1 d1 A) (24 d1 B) (31 d1 M) (3 5 off B) (10 d1 K) (5 "l" L_join)` past
/// `L_join`'s identical re-test `(0 L_join) (1 d2 A) (2 tmp 5 off) (24 d2 tmp) (31 d2 M) (10 d2 K) (5 "ge" L_full)`
/// directly to a fresh label right after `(5 "ge" L_full)` when `d2`, `tmp`, and flags die afterward.
// local
fn xa_be_x64_sp_thread_diamond(xs: Val, lt_m: Val, next_lbl: Val, ins_m: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else {
        let ins = head(xs);
        let op = head(ins);
        let r1 = tail(xs);
        if ((op == 0) && ins_m.contains_key(nth(1, ins))) {
            let nlbl = ins_m.get(nth(1, ins));
            let i1 = head(r1);
            let i2 = head(tail(r1));
            let i3 = head(tail(tail(r1)));
            let i4 = head(tail(tail(tail(r1))));
            let i5 = head(tail(tail(tail(tail(r1)))));
            let i6 = head(tail(tail(tail(tail(tail(r1))))));
            let tail_2 = tail(tail(tail(tail(tail(tail(r1))))));
            xa_be_x64_sp_thread_diamond(tail_2, lt_m, next_lbl, map_del(ins_m, nth(1, ins)), cons(vec![0, nlbl], cons(i6, cons(i5, cons(i4, cons(i3, cons(i2, cons(i1, cons(ins, acc)))))))))
        } else if ((op == 1) &&
            pairp(r1) &&
            (head(head(r1)) == 24) &&
            (head(tail(head(r1))) == head(tail(ins))) &&
            pairp(tail(r1)) &&
            (head(head(tail(r1))) == 31) &&
            (head(tail(head(tail(r1)))) == head(tail(ins))) &&
            pairp(tail(tail(r1))) &&
            (head(head(tail(tail(r1)))) == 3) &&
            (nth(1, head(tail(tail(r1)))) == 5) &&
            (nth(3, head(tail(tail(r1)))) == nth(2, head(r1))) &&
            pairp(tail(tail(tail(r1)))) &&
            (head(head(tail(tail(tail(r1))))) == 10) &&
            (head(tail(head(tail(tail(tail(r1)))))) == head(tail(ins))) &&
            pairp(tail(tail(tail(tail(r1))))) &&
            ((head(head(tail(tail(tail(tail(r1)))))) == 5) || (head(head(tail(tail(tail(tail(r1)))))) == 6)) &&
            (head(tail(head(tail(tail(tail(tail(r1))))))) == "l")) {
            let a = nth(2, ins);
            let b = nth(2, head(r1));
            let m = nth(2, head(tail(r1)));
            let off = nth(2, head(tail(tail(r1))));
            let k = nth(2, head(tail(tail(tail(r1)))));
            let jcc = head(tail(tail(tail(tail(r1)))));
            let ljoin = nth(2, jcc);
            let jt = if ((!(a == b)) &&
                    (!(a == head(tail(ins)))) &&
                    (!(b == head(tail(ins)))) &&
                    (!(a == 5)) &&
                    (!(b == 5)) &&
                    (!ins_m.contains_key(ljoin)) &&
                    lt_m.contains_key(ljoin) &&
                    al_truthy(&(xa_be_x64_sp_lbl_ahead_p(ljoin, tail(tail(tail(tail(tail(r1))))))))) {
                lt_m.get(ljoin)
            } else {
                None
            };
            if (pairp(jt) &&
                pairp(tail(jt)) &&
                pairp(tail(tail(jt))) &&
                pairp(tail(tail(tail(jt)))) &&
                pairp(tail(tail(tail(tail(jt))))) &&
                pairp(tail(tail(tail(tail(tail(jt)))))) &&
                al_truthy(&({
                    let t1 = head(jt);
                    let t2 = head(tail(jt));
                    let t3 = head(tail(tail(jt)));
                    let t4 = head(tail(tail(tail(jt))));
                    let t5 = head(tail(tail(tail(tail(jt)))));
                    let t6 = head(tail(tail(tail(tail(tail(jt))))));
                    let after = tail(tail(tail(tail(tail(tail(jt))))));
                    if (head(t1) == 1) {
                        if (nth(2, t1) == a) {
                            if (head(t2) == 2) {
                                if (nth(2, t2) == 5) {
                                    if (nth(3, t2) == off) {
                                        if (!(head(tail(t2)) == head(tail(t1)))) {
                                            if (head(t3) == 24) {
                                                if (head(tail(t3)) == head(tail(t1))) {
                                                    if (nth(2, t3) == head(tail(t2))) {
                                                        if (head(t4) == 31) {
                                                            if (head(tail(t4)) == head(tail(t1))) {
                                                                if (nth(2, t4) == m) {
                                                                    if (head(t5) == 10) {
                                                                        if (head(tail(t5)) == head(tail(t1))) {
                                                                            if (nth(2, t5) == k) {
                                                                                if ((head(t6) == 5) || (head(t6) == 6)) {
                                                                                    if (head(tail(t6)) == "ge") {
                                                                                        if al_truthy(&(xa_be_x64_pp_overwrites_soon_p(head(tail(t1)), after, lt_m, 16))) {
                                                                                            if al_truthy(&(xa_be_x64_pp_overwrites_soon_p(head(tail(t2)), after, lt_m, 16))) {
                                                                                                xa_be_x64_pp_flags_dead_p(after, 16)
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
                            } else {
                                None
                            }
                        } else {
                            None
                        }
                    } else {
                        None
                    }
                }))) {
                let nlbl = next_lbl;
                xa_be_x64_sp_thread_diamond(tail(tail(tail(tail(tail(r1))))), lt_m, al_wrap((next_lbl + 1)), map_put(ins_m, ljoin, nlbl), cons(
                    vec![head(jcc), "l", nlbl],
                    cons(
                        head(tail(tail(tail(r1)))),
                        cons(head(tail(tail(r1))), cons(head(tail(r1)), cons(head(r1), cons(ins, acc))))
                    )
                ))
            } else {
                xa_be_x64_sp_thread_diamond(r1, lt_m, next_lbl, ins_m, cons(ins, acc))
            }
        } else {
            xa_be_x64_sp_thread_diamond(r1, lt_m, next_lbl, ins_m, cons(ins, acc))
        }
    }
}

/// Exact CFG BFS proving GPR `r` is never read before being overwritten or returned from index `start` in `v`.
/// Fails closed on indirect control flow (`op 59`/`60`), inline data (`46..49`), and non-scratch regs at `ret`.
// local
fn xa_be_x64_sp_reg_dead_bfs(v: Val, n: Val, lbl_m: Val, r: Val, save_off_m: Val, work: Val, vis: Val) -> Val {
    if work.is_none() {
        true
    } else {
        let i = head(work);
        let rest = tail(work);
        if ((i < 0) || (i >= n) || vis.contains_key(i)) {
            xa_be_x64_sp_reg_dead_bfs(v, n, lbl_m, r, save_off_m, rest, vis)
        } else {
            let vis1 = map_put(vis, i, true);
            let ins = al_vec_ref(v, i);
            let op = head(ins);
            if ((op == 60) || (op == 59) || (op == 46) || (op == 47) || (op == 48) || (op == 49)) {
                None
            } else if (op == 21) {
                if ((r == 10) || (r == 11)) {
                    xa_be_x64_sp_reg_dead_bfs(v, n, lbl_m, r, save_off_m, rest, vis1)
                } else {
                    None
                }
            } else if (((op == 7) || (op == 8) || (op == 9)) && al_truthy(&(xa_be_x64_noreturn_rt_p(nth(1, ins))))) {
                xa_be_x64_sp_reg_dead_bfs(v, n, lbl_m, r, save_off_m, rest, vis1)
            } else if ((op == 7) || (op == 8)) {
                let tgt = (if lbl_m.contains_key(nth(1, ins)) { lbl_m.get(nth(1, ins)) } else { -1 });
                if (tgt < 0) {
                    None
                } else {
                    xa_be_x64_sp_reg_dead_bfs(v, n, lbl_m, r, save_off_m, cons(tgt, rest), vis1)
                }
            } else if ((op == 5) || (op == 6)) {
                let tgt = nth(2, ins);
                if al_truthy(&(xa_be_x64_noreturn_rt_p(tgt))) {
                    xa_be_x64_sp_reg_dead_bfs(v, n, lbl_m, r, save_off_m, cons(al_wrap((i + 1)), rest), vis1)
                } else if lbl_m.contains_key(tgt) {
                    xa_be_x64_sp_reg_dead_bfs(v, n, lbl_m, r, save_off_m, cons(lbl_m.get(tgt), cons(al_wrap((i + 1)), rest)), vis1)
                } else {
                    None
                }
            } else if (op == 9) {
                if ((r == 3) || (r == 12) || (r == 13) || (r == 14) || (r == 15)) {
                    xa_be_x64_sp_reg_dead_bfs(v, n, lbl_m, r, save_off_m, cons(al_wrap((i + 1)), rest), vis1)
                } else {
                    None
                }
            } else if (((op == 1) ||
                    (op == 2) ||
                    (op == 14) ||
                    (op == 38) ||
                    (op == 135) ||
                    (op == 143) ||
                    (op == 245)) &&
                (head(tail(ins)) == r) &&
                (!(nth(2, ins) == r))) {
                xa_be_x64_sp_reg_dead_bfs(v, n, lbl_m, r, save_off_m, rest, vis1)
            } else if (((op == 40) ||
                    (op == 42) ||
                    (op == 44) ||
                    (op == 120) ||
                    (op == 148) ||
                    (op == 187) ||
                    (op == 246) ||
                    (op == 247)) &&
                (head(tail(ins)) == r) &&
                (!(nth(2, ins) == r)) &&
                (!(nth(3, ins) == r))) {
                xa_be_x64_sp_reg_dead_bfs(v, n, lbl_m, r, save_off_m, rest, vis1)
            } else if ((op == 4) && (head(tail(ins)) == r)) {
                xa_be_x64_sp_reg_dead_bfs(v, n, lbl_m, r, save_off_m, rest, vis1)
            } else if (((op == 27) || (op == 163)) && (head(tail(ins)) == r) && (nth(2, ins) == r)) {
                xa_be_x64_sp_reg_dead_bfs(v, n, lbl_m, r, save_off_m, rest, vis1)
            } else if ((ins == vec![1, 4, 5]) || (ins == vec![19, 5])) {
                xa_be_x64_sp_reg_dead_bfs(v, n, lbl_m, r, save_off_m, cons(al_wrap((i + 1)), rest), vis1)
            } else if (!((xa_be_x64_crf_ins_cs_mask(ins) & al_wrap((1 << (r & 63)))) == 0)) {
                None
            } else {
                xa_be_x64_sp_reg_dead_bfs(v, n, lbl_m, r, save_off_m, cons(al_wrap((i + 1)), rest), vis1)
            }
        }
    }
}

/// Fold `(148 r B X 0 D1) (142 r 0 0) (11 X D2) (163 c c) (148 r X B 0 0) (136 r 0 c)` into `(136 r (D2-D1) c)`
/// using exact CFG deadness for callee-saved `X`, plus local duplicate `[rbp+off]` reload and `add+lea` folding.
/// Clause (b) requires non-nil `bad-m` (proving zero `rbp`/`rsp` escapes) and `off` absent from `bad-m`.
// local
fn xa_be_x64_sp_post_polish(v: Val, i: Val, n: Val, lbl_m: Val, lt_m: Val, bad_m: Val, acc: Val) -> Val {
    if (i >= n) {
        reverse(acc)
    } else {
        let ins = al_vec_ref(v, i);
        let op = head(ins);
        if ((op == 148) &&
            (nth(4, ins) == 0) &&
            (al_wrap((i + 5)) < n) &&
            al_truthy(&({
                let r = head(tail(ins));
                let b = nth(2, ins);
                let x = nth(3, ins);
                let d1 = nth(5, ins);
                let st1 = al_vec_ref(v, al_wrap((i + 1)));
                let addi = al_vec_ref(v, al_wrap((i + 2)));
                let zro = al_vec_ref(v, al_wrap((i + 3)));
                let lea2 = al_vec_ref(v, al_wrap((i + 4)));
                let st2 = al_vec_ref(v, al_wrap((i + 5)));
                if (head(st1) == 142) {
                    if (nth(1, st1) == r) {
                        if (nth(2, st1) == 0) {
                            if (head(addi) == 11) {
                                if (head(tail(addi)) == x) {
                                    if (head(zro) == 163) {
                                        if (head(tail(zro)) == nth(2, zro)) {
                                            if (!(head(tail(zro)) == r)) {
                                                if (head(lea2) == 148) {
                                                    if (head(tail(lea2)) == r) {
                                                        if (nth(4, lea2) == 0) {
                                                            if (nth(5, lea2) == 0) {
                                                                if (((nth(2, lea2) == x) && (nth(3, lea2) == b)) || ((nth(2, lea2) == b) && (nth(3, lea2) == x))) {
                                                                    if (head(st2) == 136) {
                                                                        if (nth(1, st2) == r) {
                                                                            if (nth(2, st2) == 0) {
                                                                                if (nth(3, st2) == head(tail(zro))) {
                                                                                    if (!(r == b)) {
                                                                                        if (!(r == x)) {
                                                                                            if ((x == 3) || (x == 12) || (x == 13) || (x == 14) || (x == 15)) {
                                                                                                if al_truthy(&(xa_be_x64_i32_fits((nth(2, addi) - d1)))) {
                                                                                                    if al_truthy(&(xa_be_x64_sp_reg_dead_bfs(v, n, lbl_m, x, None, vec![al_wrap((i + 6))], HashMap::new()))) {
                                                                                                        xa_be_x64_pp_flags_dead_p(xa_be_x64_sp_vec_tail(v, al_wrap((i + 6)), n, None), 16)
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
            }))) {
            let r = head(tail(ins));
            let d1 = nth(5, ins);
            let st1 = al_vec_ref(v, al_wrap((i + 1)));
            let d2 = nth(2, al_vec_ref(v, al_wrap((i + 2))));
            let zro = al_vec_ref(v, al_wrap((i + 3)));
            xa_be_x64_sp_post_polish(v, al_wrap((i + 6)), n, lbl_m, lt_m, bad_m, cons(vec![136, r, (d2 - d1), head(tail(zro))], cons(zro, cons(st1, cons(ins, acc)))))
        } else if ((!bad_m.is_none()) &&
            (op == 2) &&
            (nth(2, ins) == 5) &&
            (al_wrap((i + 5)) < n) &&
            al_truthy(&({
                let d = head(tail(ins));
                let off = nth(3, ins);
                let i1 = al_vec_ref(v, al_wrap((i + 1)));
                let i2 = al_vec_ref(v, al_wrap((i + 2)));
                let i3 = al_vec_ref(v, al_wrap((i + 3)));
                let i4 = al_vec_ref(v, al_wrap((i + 4)));
                let i5 = al_vec_ref(v, al_wrap((i + 5)));
                if (!bad_m.contains_key(off)) {
                    if (!(d == 11)) {
                        if (!(d == 4)) {
                            if (!(d == 5)) {
                                if (head(i1) == 31) {
                                    if (head(tail(i1)) == d) {
                                        if (head(i2) == 2) {
                                            if (nth(2, i2) == 5) {
                                                if (!(head(tail(i2)) == d)) {
                                                    if (!(head(tail(i2)) == 11)) {
                                                        if (head(i3) == 148) {
                                                            if (head(tail(i3)) == 11) {
                                                                if (nth(3, i3) == d) {
                                                                    if (!(nth(2, i3) == d)) {
                                                                        if (!(nth(2, i3) == 4)) {
                                                                            if (!(nth(2, i3) == 5)) {
                                                                                if (!(nth(2, i3) == 11)) {
                                                                                    if (head(i4) == 144) {
                                                                                        if (nth(1, i4) == 11) {
                                                                                            if (nth(3, i4) == head(tail(i2))) {
                                                                                                if (i5 == ins) {
                                                                                                    xa_be_x64_pp_flags_dead_p(xa_be_x64_sp_vec_tail(v, al_wrap((i + 6)), n, None), 16)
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
            }))) {
            let d = head(tail(ins));
            let i1 = al_vec_ref(v, al_wrap((i + 1)));
            let i2 = al_vec_ref(v, al_wrap((i + 2)));
            let i3 = al_vec_ref(v, al_wrap((i + 3)));
            let i4 = al_vec_ref(v, al_wrap((i + 4)));
            xa_be_x64_sp_post_polish(v, al_wrap((i + 6)), n, lbl_m, lt_m, bad_m, cons(
                i4,
                cons(
                    vec![148, 11, nth(2, i3), 11, nth(4, i3), nth(5, i3)],
                    cons(i2, cons(vec![31, 11, nth(2, i1)], cons(vec![1, 11, d], cons(ins, acc))))
                )
            ))
        } else if ((op == 11) &&
            (!(head(tail(ins)) == 4)) &&
            (!(head(tail(ins)) == 5)) &&
            (!(xa_be_x64_sp_try_add_lea_fold(v, i, n, lt_m)).is_none())) {
            let m = xa_be_x64_sp_try_add_lea_fold(v, i, n, lt_m);
            xa_be_x64_sp_post_polish(v, tail(m), n, lbl_m, lt_m, bad_m, append(head(m), acc))
        } else {
            xa_be_x64_sp_post_polish(v, al_wrap((i + 1)), n, lbl_m, lt_m, bad_m, cons(ins, acc))
        }
    }
}

/// Scan up to 5 `r`-free ops after `(11 r imm1)` for `(148 r b r 0 imm2)` (folding `imm1` into the `lea` disp).
// local
fn xa_be_x64_sp_try_add_lea_fold(v: Val, i: Val, n: Val, lt_m: Val) -> Val {
    let ins = al_vec_ref(v, i);
    let r = head(tail(ins));
    let imm1 = nth(2, ins);
    if (!(al_truthy(&(xa_be_x64_pp_flags_dead_p(xa_be_x64_sp_vec_tail(v, al_wrap((i + 1)), n, None), 16))))) {
        None
    } else {
        xa_be_x64_sp_scan_add_lea(v, al_wrap((i + 1)), n, r, imm1, lt_m, 5, None)
    }
}

/// Helper walk for `xa-be-x64-sp-try-add-lea-fold`.
// local
fn xa_be_x64_sp_scan_add_lea(v: Val, j: Val, n: Val, r: Val, imm1: Val, lt_m: Val, fuel: i64, acc: Val) -> Val {
    if ((j >= n) || (fuel <= 0)) {
        None
    } else {
        let ins = al_vec_ref(v, j);
        let op = head(ins);
        if ((op == 148) &&
            (head(tail(ins)) == r) &&
            (nth(4, ins) == 0) &&
            (((nth(3, ins) == r) && (!(nth(2, ins) == r))) || ((nth(2, ins) == r) && (!(nth(3, ins) == r)))) &&
            al_truthy(&({
                let b = (if (nth(3, ins) == r) { nth(2, ins) } else { nth(3, ins) });
                let d2 = (imm1 + nth(5, ins));
                (if al_truthy(&(xa_be_x64_i32_fits(d2))) { (!((b == 5) && (d2 < 0))) } else { None })
            }))) {
            let b = (if (nth(3, ins) == r) { nth(2, ins) } else { nth(3, ins) });
            cons(cons(vec![148, r, b, r, 0, (imm1 + nth(5, ins))], acc), al_wrap((j + 1)))
        } else if (((op == 4) || (op == 10) || (op == 11) || (op == 12)) && (!(head(tail(ins)) == r))) {
            xa_be_x64_sp_scan_add_lea(v, al_wrap((j + 1)), n, r, imm1, lt_m, al_wrap((fuel - 1)), cons(ins, acc))
        } else if ((op == 22) && (!(head(tail(ins)) == r)) && (!(nth(2, ins) == r))) {
            xa_be_x64_sp_scan_add_lea(v, al_wrap((j + 1)), n, r, imm1, lt_m, al_wrap((fuel - 1)), cons(ins, acc))
        } else if (((op == 5) || (op == 6)) && al_truthy(&(xa_be_x64_sp_trap_lbl_p(nth(2, ins), lt_m)))) {
            xa_be_x64_sp_scan_add_lea(v, al_wrap((j + 1)), n, r, imm1, lt_m, al_wrap((fuel - 1)), cons(ins, acc))
        } else {
            None
        }
    }
}

/// Framed `no-tc`+`noguard` spill optimization: base-add remat/fold, free NHR cs promotion, redundant diamond threading,
/// entry-dominated alignment-check elision, and post-polish (dead-cs lea-delta, dup-reload, add+lea).
/// Fails closed if `ir` contains any indirect register jump (`op 60`).
pub fn xa_be_x64_framed_raw_opt(ir: Val, allow_p: Val) -> Val {
    if (ir.is_none() || (!al_truthy(&(allow_p))) || al_truthy(&(xa_be_x64_ext_has_indirect_p(ir)))) {
        ir
    } else {
        let ir1 = xa_be_x64_remat_add_spills(ir);
        let ir2 = xa_be_x64_promote_one_spill(ir1);
        let ir3 = xa_be_x64_drop_entry_dom_tests(ir2);
        let lt = xa_be_x64_pp_lbl_tails(ir3, HashMap::new());
        let mx = al_wrap((xa_be_x64_sp_max_lbl(ir3, 100000) + 1));
        let ir4 = xa_be_x64_sp_thread_diamond(ir3, lt, mx, HashMap::new(), None);
        let sp4 = xa_be_x64_fcs_split_pro(ir4, None);
        let sc4 = if sp4.is_none() {
            None
        } else {
            xa_be_x64_sp_scan_rbp(nth(2, sp4), HashMap::new(), HashMap::new())
        };
        let bad4 = (if sc4.is_none() { None } else { head(sc4) });
        let ix = xa_be_x64_sp_index_ir(ir4, 0, HashMap::new(), None);
        let lt4 = xa_be_x64_pp_lbl_tails(ir4, HashMap::new());
        xa_be_x64_sp_post_polish(head(ix), 0, head(ix).len(), tail(ix), lt4, bad4, None)
    }
}

/// Fold `(23 d s)` (`add d, s`) into a directly following `[d+disp]` load or store as a scale-1 SIB op when `d` and flags die.
pub fn xa_be_x64_lv_fold_add_sib(d: Val, s: Val, o0: Val, l0: Val) -> Val {
    if ((d == 4) || (d == 5) || (s == 4) || (s == 5) || (!((l0 & 65536) == 0))) {
        None
    } else {
        let op0 = head(o0);
        let d_dead = ((l0 & al_wrap((1 << (d & 63)))) == 0);
        if (((op0 == 11) || (op0 == 12)) &&
            (nth(1, o0) == d) &&
            al_truthy(&({
                let dp = (if (op0 == 11) { nth(2, o0) } else { al_wrap((0 - nth(2, o0))) });
                xa_be_x64_i32_fits(dp)
            }))) {
            vec![148, d, d, s, 0, (if (op0 == 11) { nth(2, o0) } else { al_wrap((0 - nth(2, o0))) })]
        } else if ((op0 == 14) &&
            (nth(2, o0) == d) &&
            ((nth(1, o0) == d) || al_truthy(&(d_dead))) &&
            (!(nth(1, o0) == 4)) &&
            (!(nth(1, o0) == 5)) &&
            al_truthy(&(xa_be_x64_i32_fits(nth(3, o0))))) {
            vec![148, nth(1, o0), d, s, 0, nth(3, o0)]
        } else if (((op0 == 2) || (op0 == 38)) &&
            (nth(2, o0) == d) &&
            ((nth(1, o0) == d) || al_truthy(&(d_dead))) &&
            al_truthy(&(xa_be_x64_i32_fits(nth(3, o0))))) {
            let nop = (if (op0 == 2) { 187 } else { 40 });
            let dp = nth(3, o0);
            if (dp == 0) {
                vec![nop, nth(1, o0), d, s]
            } else {
                vec![nop, nth(1, o0), d, s, dp]
            }
        } else if (((op0 == 3) || (op0 == 39)) &&
            (nth(1, o0) == d) &&
            al_truthy(&(d_dead)) &&
            (!(nth(3, o0) == d)) &&
            al_truthy(&(xa_be_x64_i32_fits(nth(2, o0))))) {
            let nop = (if (op0 == 3) { 188 } else { 41 });
            let dp = nth(2, o0);
            if (dp == 0) {
                vec![nop, d, s, nth(3, o0)]
            } else {
                vec![nop, d, s, nth(3, o0), dp]
            }
        } else {
            None
        }
    }
}

/// Fold `(34 a k)` (k in 1..3) into following `(23 d b)`, `(148 d b i 0 disp)`, or (k=3) `(187/188)` scaled SIB op.
pub fn xa_be_x64_lv_fold_shl_add(a: Val, k: Val, o0: Val, l0: Val) -> Val {
    if ((!numberp(k)) || (k < 1) || (k > 3) || (a == 4) || (a == 5) || (!((l0 & 65536) == 0))) {
        None
    } else {
        let op0 = head(o0);
        let ad = ((l0 & al_wrap((1 << (a & 63)))) == 0);
        if (op0 == 23) {
            let d = nth(1, o0);
            let b = nth(2, o0);
            if ((d == 4) || (d == 5) || (b == 4) || (b == 5) || (d == b)) {
                None
            } else if (d == a) {
                vec![148, a, b, a, k, 0]
            } else if ((b == a) && al_truthy(&(ad))) {
                vec![148, d, d, a, k, 0]
            } else {
                None
            }
        } else if ((op0 == 148) && (nth(4, o0) == 0) && ((nth(1, o0) == a) || al_truthy(&(ad)))) {
            let b = nth(2, o0);
            let ix = nth(3, o0);
            let other = (if ((ix == a) && (!(b == a))) { b } else { (if ((b == a) && (!(ix == a))) { ix } else { -1 }) });
            if ((other < 0) || (other == 5)) {
                None
            } else {
                vec![148, nth(1, o0), other, a, k, nth(5, o0)]
            }
        } else if ((k == 3) && (op0 == 187) && ((nth(1, o0) == a) || al_truthy(&(ad)))) {
            let b = nth(2, o0);
            let ix = nth(3, o0);
            let dp = xa_idx_disp(o0);
            let other = (if ((ix == a) && (!(b == a))) { b } else { (if ((b == a) && (!(ix == a))) { ix } else { -1 }) });
            if ((other < 0) || (other == 5)) {
                None
            } else if (dp == 0) {
                vec![44, nth(1, o0), other, a]
            } else {
                vec![44, nth(1, o0), other, a, dp]
            }
        } else if ((k == 3) && (op0 == 188) && al_truthy(&(ad)) && (!(nth(3, o0) == a))) {
            let b = nth(1, o0);
            let ix = nth(2, o0);
            let dp = xa_idx_disp(o0);
            let other = (if ((ix == a) && (!(b == a))) { b } else { (if ((b == a) && (!(ix == a))) { ix } else { -1 }) });
            if ((other < 0) || (other == 5)) {
                None
            } else if (dp == 0) {
                vec![45, other, a, nth(3, o0)]
            } else {
                vec![45, other, a, nth(3, o0), dp]
            }
        } else {
            None
        }
    }
}

/// Fold `(148 d b idx sc disp1)` into a directly following displacement add/lea or matching-scale SIB load/store.
pub fn xa_be_x64_lv_fold_leasib(ins: Val, o0: Val, l0: Val) -> Val {
    let d = nth(1, ins);
    let b = nth(2, ins);
    let ix = nth(3, ins);
    let sc = nth(4, ins);
    let dp1 = nth(5, ins);
    let op0 = head(o0);
    let d_dead = ((l0 & al_wrap((1 << (d & 63)))) == 0);
    if ((b == 5) || (ix == 4) || (ix == 5)) {
        None
    } else if (((op0 == 11) || (op0 == 12)) && (nth(1, o0) == d) && ((l0 & 65536) == 0)) {
        let sum_2 = (dp1 + (if (op0 == 11) { nth(2, o0) } else { al_wrap((0 - nth(2, o0))) }));
        if al_truthy(&(xa_be_x64_i32_fits(sum_2))) {
            vec![148, d, b, ix, sc, sum_2]
        } else {
            None
        }
    } else if ((op0 == 14) &&
        (nth(2, o0) == d) &&
        ((nth(1, o0) == d) || al_truthy(&(d_dead))) &&
        (!(nth(1, o0) == 4)) &&
        (!(nth(1, o0) == 5)) &&
        al_truthy(&(xa_be_x64_i32_fits((dp1 + nth(3, o0)))))) {
        vec![148, nth(1, o0), b, ix, sc, (dp1 + nth(3, o0))]
    } else if (((op0 == 2) || (op0 == 38) || (op0 == 135) || (op0 == 245)) &&
        (nth(2, o0) == d) &&
        ((nth(1, o0) == d) || al_truthy(&(d_dead))) &&
        al_truthy(&(xa_be_x64_i32_fits((dp1 + nth(3, o0)))))) {
        let sum_2 = (dp1 + nth(3, o0));
        let nop = (if ((op0 == 2) && (sc == 3)) { 44 } else { (if ((op0 == 2) && (sc == 0)) { 187 } else { (if ((op0 == 38) && (sc == 0)) { 40 } else { (if ((op0 == 245) && (sc == 0)) { 246 } else { (if ((op0 == 135) && (sc == 2)) { 42 } else { (if ((op0 == 135) && (sc == 0)) { 247 } else { 0 }) }) }) }) }) });
        if (nop == 0) {
            None
        } else if (sum_2 == 0) {
            vec![nop, nth(1, o0), b, ix]
        } else {
            vec![nop, nth(1, o0), b, ix, sum_2]
        }
    } else if (((op0 == 3) || (op0 == 39) || (op0 == 136)) &&
        (nth(1, o0) == d) &&
        al_truthy(&(d_dead)) &&
        (!(nth(3, o0) == d)) &&
        al_truthy(&(xa_be_x64_i32_fits((dp1 + nth(2, o0)))))) {
        let sum_2 = (dp1 + nth(2, o0));
        let nop = (if ((op0 == 3) && (sc == 3)) { 45 } else { (if ((op0 == 3) && (sc == 0)) { 188 } else { (if ((op0 == 39) && (sc == 0)) { 41 } else { (if ((op0 == 136) && (sc == 2)) { 43 } else { (if ((op0 == 136) && (sc == 0)) { 248 } else { 0 }) }) }) }) });
        if (nop == 0) {
            None
        } else if (sum_2 == 0) {
            vec![nop, b, ix, nth(3, o0)]
        } else {
            vec![nop, b, ix, nth(3, o0), sum_2]
        }
    } else {
        None
    }
}

/// Match 1..2 consecutive integer `jcc` ops whose targets keep `r` dead for `shl`+`cmp` chain elision.
// local
fn xa_be_x64_lv_shl_cmp_jccs(r: Val, xs: Val, ls: Val, lbl_to_bid: Val, live_in_m: Val, jn: Val, acc: Val) -> Val {
    if ((jn > 0) &&
        pairp(xs) &&
        al_truthy(&({
            let x = head(xs);
            if ((head(x) == 5) || (head(x) == 6)) {
                if al_truthy(&(xa_be_x64_invertible_cc_p(nth(1, x)))) {
                    {
                        let tin = xa_be_x64_lv_tgt_in(nth(2, x), lbl_to_bid, live_in_m);
                        ((tin >= 0) && ((tin & al_wrap((1 << (r & 63)))) == 0))
                    }
                } else {
                    None
                }
            } else {
                None
            }
        }))) {
        xa_be_x64_lv_shl_cmp_jccs(r, tail(xs), tail(ls), lbl_to_bid, live_in_m, al_wrap((jn - 1)), cons(head(xs), acc))
    } else {
        vec![acc, xs, ls]
    }
}

/// Match 1..8 `(10 r K_i)` + `jcc` comparisons right after zero-extended load + `shl r, k` (k in 1..3) with `r` dead at
/// every exit, returning `(list rev-rewritten live-after tail-out tail-lives)` or nil.
pub fn xa_be_x64_lv_shl_cmp_chain(r: Val, k: Val, mask: Val, xs: Val, ls: Val, lbl_to_bid: Val, live_in_m: Val, n: Val, acc: Val) -> Val {
    if ((n <= 0) || xs.is_none()) {
        None
    } else {
        let x = head(xs);
        let lx = head(ls);
        if ((head(x) == 10) &&
            (nth(1, x) == r) &&
            al_truthy(&({
                let imm = nth(2, x);
                (numberp(imm) && ((imm >= 0) && ((imm & mask) == 0)))
            }))) {
            let ncmp = vec![10, r, (nth(2, x) >> (k & 63))];
            if ((lx & al_wrap((1 << (r & 63)))) == 0) {
                if (tail(xs).is_none() ||
                    (!((head(head(tail(xs))) == 5) || (head(head(tail(xs))) == 6))) ||
                    al_truthy(&(xa_be_x64_invertible_cc_p(nth(1, head(tail(xs))))))) {
                    vec![cons(ncmp, acc), lx, tail(xs), tail(ls)]
                } else {
                    None
                }
            } else {
                let jr = xa_be_x64_lv_shl_cmp_jccs(r, tail(xs), tail(ls), lbl_to_bid, live_in_m, 2, cons(ncmp, acc));
                if al_eq(nth(1, jr), tail(xs)) {
                    None
                } else {
                    xa_be_x64_lv_shl_cmp_chain(r, k, mask, nth(1, jr), nth(2, jr), lbl_to_bid, live_in_m, al_wrap((n - 1)), nth(0, jr))
                }
            }
        } else {
            None
        }
    }
}

