// [Alien pure view (rust) | 46 fns, 0 structs | 0 effectful]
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
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

/// Test whether static data label `lbl` names an immutable startup-initialized `.data` constant safe to read speculatively.
// local
fn xa_be_a64_peep_const_data_lbl_p(lbl: Val) -> Val {
    if stringp(lbl) {
        al_or(
            if (lbl.len() >= 5) {
                {
                    let p5 = (&lbl[0..5] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
                    ((p5 == "xsym_") || ((p5 == "xstr_") || (p5 == "xbig_")))
                }
            } else {
                None
            },
            || (
                (lbl.len() >= 3) &&
                ((&lbl[0..3] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "xq_")
            )
        )
    } else {
        None
    }
}

/// Return the destination GPR `d` (`0..28`, `d != 16`) if `ins` is a pure non-faulting non-flag-setting op reading no `x16`, else `-1`.
// local
fn xa_be_a64_peep_csel_op_dst(ins: Val) -> Val {
    let op = head(ins);
    let d = nth(1, ins);
    if (!(numberp(d) && (d >= 0) && (d <= 28) && (!(d == 16)))) {
        -1
    } else {
        let __xar_case_k = op;
        if __xar_case_k == sym("movz") || __xar_case_k == sym("movn") || __xar_case_k == sym("adr-lbl") || __xar_case_k == sym("adr-lbl-add") {
            d
        } else if __xar_case_k == sym("adr-ldr-x") {
            if al_truthy(&(xa_be_a64_peep_const_data_lbl_p(nth(2, ins)))) {
                d
            } else {
                -1
            }
        } else if __xar_case_k == sym("mov-rr") || __xar_case_k == sym("neg-r") || __xar_case_k == sym("mvn-r") || __xar_case_k == sym("add-i") || __xar_case_k == sym("sub-i") || __xar_case_k == sym("add-i12") || __xar_case_k == sym("sub-i12") || __xar_case_k == sym("and-bm") || __xar_case_k == sym("orr-bm") || __xar_case_k == sym("eor-bm") || __xar_case_k == sym("ubfm") || __xar_case_k == sym("sbfm") {
            let s = nth(2, ins);
            if ((s >= 0) && (s < 31) && (!(s == 16))) {
                d
            } else {
                -1
            }
        } else if __xar_case_k == sym("add-r") || __xar_case_k == sym("sub-r") || __xar_case_k == sym("and-r") || __xar_case_k == sym("orr-r") || __xar_case_k == sym("eor-r") || __xar_case_k == sym("bic-r") || __xar_case_k == sym("orn-r") || __xar_case_k == sym("add-r-lsl") || __xar_case_k == sym("sub-r-lsl") {
            let a = nth(2, ins);
            let b = nth(3, ins);
            if ((a >= 0) && (a < 31) && (!(a == 16)) && (b >= 0) && (b < 31) && (!(b == 16))) {
                d
            } else {
                -1
            }
        } else {
            -1
        }
    }
}

/// Classify a pure `csel` diamond arm as `'zero`, `'one`, `'neg1`, `(cons 'reg s)`, or `'op`.
// local
fn xa_be_a64_peep_csel_kind(ins: Val) -> Val {
    let op = head(ins);
    if (al_eq(op, sym("movz")) && (nth(3, ins) == 0) && (nth(2, ins) == 0)) {
        sym("zero")
    } else if (al_eq(op, sym("movz")) && (nth(3, ins) == 0) && (nth(2, ins) == 1)) {
        sym("one")
    } else if (al_eq(op, sym("movn")) && (nth(3, ins) == 0) && (nth(2, ins) == 0)) {
        sym("neg1")
    } else if al_eq(op, sym("mov-rr")) {
        cons(sym("reg"), nth(2, ins))
    } else {
        sym("op")
    }
}

/// Rewrite the destination GPR of a `csel-op-dst`-verified instruction to `nd` (`16`).
// local
fn xa_be_a64_peep_csel_retgt(ins: Val, nd: Val) -> Val {
    cons(head(ins), cons(nd, tail(tail(ins))))
}

/// Build a branchless `csel`/`csinc`/`csinv`/`cset` sequence computing `ins-t` when `cc` holds else `ins-f` into `d`, or nil.
// local
fn xa_be_a64_peep_csel_pair(d: Val, ins_t: Val, ins_f: Val, cc: Val, x16_dead: Val) -> Val {
    let kt = xa_be_a64_peep_csel_kind(ins_t);
    let kf = xa_be_a64_peep_csel_kind(ins_f);
    let inv = xa_be_a64_invert_cc(cc);
    if inv.is_none() {
        None
    } else if (al_eq(kt, sym("one")) && al_eq(kf, sym("zero"))) {
        vec![vec![sym("cset"), d, cc]]
    } else if (al_eq(kt, sym("zero")) && al_eq(kf, sym("one"))) {
        vec![vec![sym("cset"), d, inv]]
    } else if (al_eq(kt, sym("neg1")) && al_eq(kf, sym("zero"))) {
        vec![vec![sym("csinv"), d, 31, 31, inv]]
    } else if (al_eq(kt, sym("zero")) && al_eq(kf, sym("neg1"))) {
        vec![vec![sym("csinv"), d, 31, 31, cc]]
    } else if (pairp(kt) && pairp(kf)) {
        vec![vec![sym("csel"), d, tail(kt), tail(kf), cc]]
    } else if (pairp(kt) && al_eq(kf, sym("zero"))) {
        vec![vec![sym("csel"), d, tail(kt), 31, cc]]
    } else if (al_eq(kt, sym("zero")) && pairp(kf)) {
        vec![vec![sym("csel"), d, 31, tail(kf), cc]]
    } else if (pairp(kt) && al_eq(kf, sym("one"))) {
        vec![vec![sym("csinc"), d, tail(kt), 31, cc]]
    } else if (al_eq(kt, sym("one")) && pairp(kf)) {
        vec![vec![sym("csinc"), d, tail(kf), 31, inv]]
    } else if (pairp(kt) && al_eq(kf, sym("neg1"))) {
        vec![vec![sym("csinv"), d, tail(kt), 31, cc]]
    } else if (al_eq(kt, sym("neg1")) && pairp(kf)) {
        vec![vec![sym("csinv"), d, tail(kf), 31, inv]]
    } else if al_eq(kf, sym("zero")) {
        vec![ins_t, vec![sym("csel"), d, d, 31, cc]]
    } else if al_eq(kt, sym("zero")) {
        vec![ins_f, vec![sym("csel"), d, 31, d, cc]]
    } else if al_eq(kf, sym("one")) {
        vec![ins_t, vec![sym("csinc"), d, d, 31, cc]]
    } else if al_eq(kt, sym("one")) {
        vec![ins_f, vec![sym("csinc"), d, d, 31, inv]]
    } else if al_eq(kf, sym("neg1")) {
        vec![ins_t, vec![sym("csinv"), d, d, 31, cc]]
    } else if al_eq(kt, sym("neg1")) {
        vec![ins_f, vec![sym("csinv"), d, d, 31, inv]]
    } else if pairp(kf) {
        if (!(tail(kf) == d)) {
            vec![ins_t, vec![sym("csel"), d, d, tail(kf), cc]]
        } else if al_truthy(&(x16_dead)) {
            vec![xa_be_a64_peep_csel_retgt(ins_t, 16), vec![sym("csel"), d, 16, tail(kf), cc]]
        } else {
            None
        }
    } else if pairp(kt) {
        if (!(tail(kt) == d)) {
            vec![ins_f, vec![sym("csel"), d, tail(kt), d, cc]]
        } else if al_truthy(&(x16_dead)) {
            vec![xa_be_a64_peep_csel_retgt(ins_f, 16), vec![sym("csel"), d, tail(kt), 16, cc]]
        } else {
            None
        }
    } else if al_truthy(&(x16_dead)) {
        vec![xa_be_a64_peep_csel_retgt(ins_t, 16), ins_f, vec![sym("csel"), d, 16, d, cc]]
    } else {
        None
    }
}

/// Fold zero-scratch skip-1 conditional updates and full 4/5-instruction non-faulting diamonds (`bcond`, `cbz`/`cbnz`,
/// `tbz`/`tbnz`) into branchless `csel`/`csinc`/`csinv`/`cset` sequences while strictly preserving NZCV, `x16` hygiene, and refcounts.
// local
fn xa_be_a64_peep_fold_select_ex(br: Val, r1: Val, tgt: Val, ref_m: Val, back_m: Val, flag_m: Val, x16_ok_p: Val) -> Val {
    let op = head(br);
    if r1.is_none() {
        None
    } else if (al_eq(op, sym("bcond")) && al_truthy(&(xa_be_a64_peep_leading_lbl_p(tail(r1), tgt)))) {
        let sel0 = xa_be_a64_peep_branch_select(br, r1, tgt);
        if sel0.is_none() {
            None
        } else {
            cons(vec![sel0], tail(r1))
        }
    } else if (al_truthy(&(xa_be_a64_peep_local_lbl_p(tgt))) &&
        (ref_m.get(tgt) == 1) &&
        (!back_m.contains_key(tgt)) &&
        pairp(tail(r1)) &&
        al_eq(head(head(tail(r1))), sym("b")) &&
        pairp(tail(tail(r1))) &&
        al_eq(head(head(tail(tail(r1)))), sym("lbl")) &&
        (nth(1, head(tail(tail(r1)))) == tgt) &&
        pairp(tail(tail(tail(r1))))) {
        let ins_f = head(r1);
        let lj = nth(1, head(tail(r1)));
        let r3 = tail(tail(tail(r1)));
        let ins_t = head(r3);
        let tail_2 = tail(r3);
        if ((tgt == lj) || (!(al_truthy(&(xa_be_a64_peep_leading_lbl_p(tail_2, lj)))))) {
            None
        } else {
            let d = xa_be_a64_peep_csel_op_dst(ins_f);
            if ((d < 0) || (!(xa_be_a64_peep_csel_op_dst(ins_t) == d))) {
                None
            } else {
                let cond_ok = (if al_eq(op, sym("bcond")) { (if (xa_be_a64_cc_code(nth(1, br)) < 14) { cons(None, nth(1, br)) } else { None }) } else { (if (al_eq(op, sym("cbz")) || al_eq(op, sym("cbnz"))) { {
                    let r = nth(1, br);
                    if ((r >= 0) &&
                        (r <= 28) &&
                        (!(r == 16)) &&
                        al_truthy(&(xa_be_a64_peep_flags_dead_next_p(tail_2, flag_m, 16)))) {
                        cons(vec![sym("cmp-i"), r, 0], (if al_eq(op, sym("cbz")) { "eq" } else { "ne" }))
                    } else {
                        None
                    }
                } } else { (if (al_eq(op, sym("tbz")) || al_eq(op, sym("tbnz"))) { {
                    let r = nth(1, br);
                    let bit = nth(2, br);
                    if ((r >= 0) &&
                        (r <= 28) &&
                        (!(r == 16)) &&
                        (bit >= 0) &&
                        (bit <= 63) &&
                        al_truthy(&(xa_be_a64_peep_flags_dead_next_p(tail_2, flag_m, 16)))) {
                        cons(
                            vec![sym("tst-bm"), r, (al_wrap((64 - bit)) & 63), 0],
                            (if al_eq(op, sym("tbz")) { "eq" } else { "ne" })
                        )
                    } else {
                        None
                    }
                } } else { None }) }) });
                if cond_ok.is_none() {
                    None
                } else {
                    let pre_cmp = head(cond_ok);
                    let cc = tail(cond_ok);
                    let x16_dead = xa_be_a64_peep_x16_dead_tail_p(tail_2, x16_ok_p, 12);
                    let seq = xa_be_a64_peep_csel_pair(d, ins_t, ins_f, cc, x16_dead);
                    if seq.is_none() {
                        None
                    } else {
                        cons((if pre_cmp.is_none() { seq } else { cons(pre_cmp, seq) }), tail_2)
                    }
                }
            }
        }
    } else {
        None
    }
}

/// Replace a branch over one register-only assignment with the corresponding conditional select.
/// The fallthrough assignment is not an independent entry point; the join label and NZCV stay intact.
pub fn xa_be_a64_peep_branch_select(br: Val, rest: Val, tgt: Val) -> Val {
    if (al_eq(head(br), sym("bcond")) &&
        pairp(rest) &&
        al_truthy(&(xa_be_a64_peep_leading_lbl_p(tail(rest), tgt))) &&
        (xa_be_a64_cc_code(nth(1, br)) < 14)) {
        let ins = head(rest);
        let op = head(ins);
        let d = nth(1, ins);
        let s = nth(2, ins);
        let cc = nth(1, br);
        let __xar_case_k = op;
        if __xar_case_k == sym("mov-rr") || __xar_case_k == sym("neg-r") || __xar_case_k == sym("mvn-r") || __xar_case_k == sym("add-i") {
            if ((d < 31) && (s < 31) && ((!(al_eq(op, sym("add-i")))) || (nth(3, ins) == 1))) {
                vec![
                    {
                        let __xar_case_k_2 = op;
                        if __xar_case_k_2 == sym("mov-rr") {
                            sym("csel")
                        } else if __xar_case_k_2 == sym("neg-r") {
                            sym("csneg")
                        } else if __xar_case_k_2 == sym("mvn-r") {
                            sym("csinv")
                        } else {
                            sym("csinc")
                        }
                    },
                    d,
                    d,
                    s,
                    cc
                ]
            } else {
                None
            }
        } else if __xar_case_k == sym("movn") || __xar_case_k == sym("movz") {
            if ((d < 31) && (nth(3, ins) == 0) && ((s == 0) || (al_eq(op, sym("movz")) && (s == 1)))) {
                vec![
                    (if al_eq(op, sym("movn")) { sym("csinv") } else { (if (s == 1) { sym("csinc") } else { sym("csel") }) }),
                    d,
                    d,
                    31,
                    cc
                ]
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

/// Exact key-value intersection of two association lists `a1` and `a2`.
pub fn xa_be_a64_peep_al_isect(a1: Val, a2: Val, acc: Val) -> Val {
    if (a1.is_none() || a2.is_none()) {
        acc
    } else {
        let p = head(a1);
        let hit = xa_be_a64_peep_al_get(head(p), a2);
        if ((!hit.is_none()) && (hit == tail(p))) {
            xa_be_a64_peep_al_isect(tail(a1), a2, cons(p, acc))
        } else {
            xa_be_a64_peep_al_isect(tail(a1), a2, acc)
        }
    }
}

/// Intersect two constant-fact alists `(reg . int|'nz)`, preserving exact constants and joining distinct non-zero facts to `'nz`.
pub fn xa_be_a64_peep_const_isect(c1: Val, c2: Val, acc: Val) -> Val {
    if (c1.is_none() || c2.is_none()) {
        acc
    } else {
        let p = head(c1);
        let k = head(p);
        let v1 = tail(p);
        let v2 = xa_be_a64_peep_al_get(k, c2);
        if v2.is_none() {
            xa_be_a64_peep_const_isect(tail(c1), c2, acc)
        } else if (v1 == v2) {
            xa_be_a64_peep_const_isect(tail(c1), c2, cons(p, acc))
        } else if ((al_eq(v1, sym("nz")) || (numberp(v1) && (!(v1 == 0)))) &&
            (al_eq(v2, sym("nz")) || (numberp(v2) && (!(v2 == 0))))) {
            xa_be_a64_peep_const_isect(tail(c1), c2, cons(cons(k, sym("nz")), acc))
        } else {
            xa_be_a64_peep_const_isect(tail(c1), c2, acc)
        }
    }
}

/// Read-only key presence check for single-key alists (`const-m`, `tag-m`).
pub fn xa_be_a64_peep_al_has_key_p(k: Val, al: Val) -> Val {
    if al.is_none() {
        None
    } else if (head(head(al)) == k) {
        true
    } else {
        xa_be_a64_peep_al_has_key_p(k, tail(al))
    }
}

/// Tail-recursive single-key filter for `const-m`/`tag-m`.
pub fn xa_be_a64_peep_al_del_key_loop(k: Val, al: Val, acc: Val) -> Val {
    if al.is_none() {
        acc
    } else {
        let p = head(al);
        if (head(p) == k) {
            xa_be_a64_peep_al_del_key_loop(k, tail(al), acc)
        } else {
            xa_be_a64_peep_al_del_key_loop(k, tail(al), cons(p, acc))
        }
    }
}

/// Remove key `k` from a single-key alist without allocating when `k` is absent.
pub fn xa_be_a64_peep_al_del_key(k: Val, al: Val) -> Val {
    if (al.is_none() || (!(al_truthy(&(xa_be_a64_peep_al_has_key_p(k, al)))))) {
        al
    } else {
        xa_be_a64_peep_al_del_key_loop(k, al, None)
    }
}

/// Kill GPR `d` from `(const-m . tag-m)` pair `kt`.
pub fn xa_be_a64_peep_kt_kill(d: Val, kt: Val) -> Val {
    if ((d >= 31) || (head(kt).is_none() && tail(kt).is_none())) {
        kt
    } else {
        cons(xa_be_a64_peep_al_del_key(d, head(kt)), xa_be_a64_peep_al_del_key(d, tail(kt)))
    }
}

/// Kill `d` and optionally bind `(d . cval)` in `const-m` and `(d . tval)` in `tag-m`.
pub fn xa_be_a64_peep_kt_set(d: Val, cval: Val, tval: Val, kt: Val) -> Val {
    if (d >= 31) {
        kt
    } else {
        let c0 = xa_be_a64_peep_al_del_key(d, head(kt));
        let t0 = xa_be_a64_peep_al_del_key(d, tail(kt));
        let c1 = (if cval.is_none() { c0 } else { cons(cons(d, cval), c0) });
        let t1 = (if tval.is_none() { t0 } else { cons(cons(d, tval), t0) });
        cons(c1, t1)
    }
}

/// Filter `tag-m` across a call (`bl`): callee-saved `x19..x25` preserve their low 3 tag bits even across copying GC.
pub fn xa_be_a64_peep_tag_keep_cs(tm: Val, acc: Val) -> Val {
    if tm.is_none() {
        acc
    } else {
        let p = head(tm);
        let r = head(p);
        if ((r >= 19) && (r <= 25)) {
            xa_be_a64_peep_tag_keep_cs(tail(tm), cons(p, acc))
        } else {
            xa_be_a64_peep_tag_keep_cs(tail(tm), acc)
        }
    }
}

/// Update `(const-m . tag-m)` across a `bl` call (clearing `const-m` and caller-saved `tag-m`, preserving callee-saved `tag-m`).
pub fn xa_be_a64_peep_kt_bl(kt: Val) -> Val {
    if tail(kt).is_none() {
        cons(None, None)
    } else {
        cons(None, xa_be_a64_peep_tag_keep_cs(tail(kt), None))
    }
}

/// Single-pass check returning bitmask of whether `x16` (bit 0) and/or `x17` (bit 1) are upward-exposed after any label in `xs`.
pub fn xa_be_a64_peep_regs1617_ue_loop(xs: Val, in16: Val, in17: Val, ue: Val) -> Val {
    if (xs.is_none() || (ue == 3)) {
        ue
    } else {
        let ins = head(xs);
        let op = head(ins);
        if al_eq(op, sym("lbl")) {
            xa_be_a64_peep_regs1617_ue_loop(tail(xs), ((ue & 1) == 0), ((ue & 2) == 0), ue)
        } else if ((!al_truthy(&(in16))) && (!al_truthy(&(in17)))) {
            xa_be_a64_peep_regs1617_ue_loop(tail(xs), None, None, ue)
        } else if (al_eq(op, sym("bl")) || al_eq(op, sym("ret")) || al_eq(op, sym("brk"))) {
            xa_be_a64_peep_regs1617_ue_loop(tail(xs), None, None, ue)
        } else if (al_eq(op, sym("b")) ||
            al_eq(op, sym("b-far")) ||
            al_eq(op, sym("bcond")) ||
            al_eq(op, sym("bcond-far")) ||
            al_eq(op, sym("stp-pre")) ||
            al_eq(op, sym("ldp-post")) ||
            al_eq(op, sym("nop"))) {
            xa_be_a64_peep_regs1617_ue_loop(tail(xs), in16, in17, ue)
        } else if (al_eq(op, sym("cbz")) ||
            al_eq(op, sym("cbnz")) ||
            al_eq(op, sym("cbz-far")) ||
            al_eq(op, sym("cbnz-far")) ||
            al_eq(op, sym("tbz")) ||
            al_eq(op, sym("tbnz")) ||
            al_eq(op, sym("tbz-far")) ||
            al_eq(op, sym("tbnz-far"))) {
            let r = head(tail(ins));
            let u16 = (if al_truthy(&(in16)) { (r == 16) } else { None });
            let u17 = (if al_truthy(&(in17)) { (r == 17) } else { None });
            let ue1 = (ue | ((if al_truthy(&(u16)) { 1 } else { 0 }) | (if al_truthy(&(u17)) { 2 } else { 0 })));
            xa_be_a64_peep_regs1617_ue_loop(tail(xs), (if al_truthy(&(in16)) { (!al_truthy(&(u16))) } else { None }), (if al_truthy(&(in17)) { (!al_truthy(&(u17))) } else { None }), ue1)
        } else {
            let n16 = (if (!al_truthy(&(in16))) { None } else { (if al_truthy(&(xa_be_a64_peep_kills_gpr_p(ins, 16))) { None } else { (if al_truthy(&(xa_be_a64_peep_not_reads_gpr_p(ins, 16))) { true } else { sym("ue") }) }) });
            let n17 = (if (!al_truthy(&(in17))) { None } else { (if al_truthy(&(xa_be_a64_peep_kills_gpr_p(ins, 17))) { None } else { (if al_truthy(&(xa_be_a64_peep_not_reads_gpr_p(ins, 17))) { true } else { sym("ue") }) }) });
            let ue1 = (ue | ((if al_eq(n16, sym("ue")) { 1 } else { 0 }) | (if al_eq(n17, sym("ue")) { 2 } else { 0 })));
            xa_be_a64_peep_regs1617_ue_loop(tail(xs), al_eq(n16, true), al_eq(n17, true), ue1)
        }
    }
}

/// Check whether GPR `reg` (`16` or `17`) is ever upward-exposed (read before written) after any label in `xs`.
pub fn xa_be_a64_peep_reg_ue_p(xs: Val, reg: Val, in_blk: Val) -> Val {
    if xs.is_none() {
        None
    } else {
        let ins = head(xs);
        let op = head(ins);
        if al_eq(op, sym("lbl")) {
            xa_be_a64_peep_reg_ue_p(tail(xs), reg, true)
        } else if (!al_truthy(&(in_blk))) {
            xa_be_a64_peep_reg_ue_p(tail(xs), reg, None)
        } else if (al_truthy(&(xa_be_a64_peep_kills_gpr_p(ins, reg))) ||
            al_eq(op, sym("bl")) ||
            al_eq(op, sym("ret")) ||
            al_eq(op, sym("brk"))) {
            xa_be_a64_peep_reg_ue_p(tail(xs), reg, None)
        } else if (al_eq(op, sym("b")) ||
            al_eq(op, sym("b-far")) ||
            al_eq(op, sym("bcond")) ||
            al_eq(op, sym("bcond-far")) ||
            al_eq(op, sym("stp-pre")) ||
            al_eq(op, sym("ldp-post")) ||
            al_eq(op, sym("nop"))) {
            xa_be_a64_peep_reg_ue_p(tail(xs), reg, in_blk)
        } else if (al_eq(op, sym("cbz")) ||
            al_eq(op, sym("cbnz")) ||
            al_eq(op, sym("cbz-far")) ||
            al_eq(op, sym("cbnz-far")) ||
            al_eq(op, sym("tbz")) ||
            al_eq(op, sym("tbnz")) ||
            al_eq(op, sym("tbz-far")) ||
            al_eq(op, sym("tbnz-far"))) {
            if (nth(1, ins) == reg) {
                true
            } else {
                xa_be_a64_peep_reg_ue_p(tail(xs), reg, in_blk)
            }
        } else if al_truthy(&(xa_be_a64_peep_not_reads_gpr_p(ins, reg))) {
            xa_be_a64_peep_reg_ue_p(tail(xs), reg, in_blk)
        } else {
            true
        }
    }
}

/// Check whether `x16` is ever upward-exposed (read before written) after any label in `xs`.
pub fn xa_be_a64_peep_x16_ue_p(xs: Val, in_blk: Val) -> Val {
    xa_be_a64_peep_reg_ue_p(xs, 16, in_blk)
}

/// Prove `x16` is dead in straight-line `tail` (assuming `x16-ok-p` proves `x16` is never upward-exposed at any label).
pub fn xa_be_a64_peep_x16_dead_tail_p(xs: Val, x16_ok_p: Val, fuel: Val) -> Val {
    if (!al_truthy(&(x16_ok_p))) {
        None
    } else if (xs.is_none() || (fuel <= 0)) {
        None
    } else {
        let ins = head(xs);
        let op = head(ins);
        if (al_truthy(&(xa_be_a64_peep_kills_gpr_p(ins, 16))) ||
            al_eq(op, sym("lbl")) ||
            al_eq(op, sym("b")) ||
            al_eq(op, sym("b-far")) ||
            al_eq(op, sym("bl")) ||
            al_eq(op, sym("ret")) ||
            al_eq(op, sym("brk"))) {
            true
        } else if (al_eq(op, sym("bcond")) ||
            al_eq(op, sym("bcond-far")) ||
            al_eq(op, sym("stp-pre")) ||
            al_eq(op, sym("ldp-post")) ||
            al_eq(op, sym("nop"))) {
            xa_be_a64_peep_x16_dead_tail_p(tail(xs), x16_ok_p, al_wrap((fuel - 1)))
        } else if (al_eq(op, sym("cbz")) ||
            al_eq(op, sym("cbnz")) ||
            al_eq(op, sym("cbz-far")) ||
            al_eq(op, sym("cbnz-far")) ||
            al_eq(op, sym("tbz")) ||
            al_eq(op, sym("tbnz")) ||
            al_eq(op, sym("tbz-far")) ||
            al_eq(op, sym("tbnz-far"))) {
            if (nth(1, ins) == 16) {
                None
            } else {
                xa_be_a64_peep_x16_dead_tail_p(tail(xs), x16_ok_p, al_wrap((fuel - 1)))
            }
        } else if al_truthy(&(xa_be_a64_peep_not_reads_gpr_p(ins, 16))) {
            xa_be_a64_peep_x16_dead_tail_p(tail(xs), x16_ok_p, al_wrap((fuel - 1)))
        } else {
            None
        }
    }
}

/// Statically evaluate `cmp c, imm` (`0 <= imm <= 4095`, signed fixnum `c`) under ARMv8 condition `cc`; returns `'t`, `'f`, or `'unk`.
pub fn xa_be_a64_peep_eval_cmp_cc(cc: Val, c: Val, imm: Val) -> Val {
    if ((cc == "eq") || (cc == "e")) {
        if (c == imm) {
            true
        } else {
            sym("f")
        }
    } else if (cc == "ne") {
        if (!(c == imm)) {
            true
        } else {
            sym("f")
        }
    } else if ((cc == "lt") || (cc == "l")) {
        if (c < imm) {
            true
        } else {
            sym("f")
        }
    } else if (cc == "ge") {
        if (c >= imm) {
            true
        } else {
            sym("f")
        }
    } else if (cc == "le") {
        if (c <= imm) {
            true
        } else {
            sym("f")
        }
    } else if ((cc == "gt") || (cc == "g")) {
        if (c > imm) {
            true
        } else {
            sym("f")
        }
    } else if ((cc == "cc") || (cc == "lo") || (cc == "b")) {
        if ((c >= 0) && (c < imm)) {
            true
        } else {
            sym("f")
        }
    } else if ((cc == "cs") || (cc == "hs") || (cc == "ae")) {
        if ((c < 0) || (c >= imm)) {
            true
        } else {
            sym("f")
        }
    } else if ((cc == "ls") || (cc == "be")) {
        if ((c >= 0) && (c <= imm)) {
            true
        } else {
            sym("f")
        }
    } else if ((cc == "hi") || (cc == "a")) {
        if ((c < 0) || (c > imm)) {
            true
        } else {
            sym("f")
        }
    } else {
        sym("unk")
    }
}

/// Skip an optional `(b L_out)` before leading `(lbl L_out)` so un-inverted `b.le L_in; b L_out; L_out:` matches range fusion.
pub fn xa_be_a64_peep_range_skip_b(tail_2: Val, l_out: Val) -> Val {
    if (pairp(tail_2) &&
        al_eq(head(head(tail_2)), sym("b")) &&
        (nth(1, head(tail_2)) == l_out) &&
        al_truthy(&(xa_be_a64_peep_leading_lbl_p(tail(tail_2), l_out)))) {
        tail(tail_2)
    } else {
        tail_2
    }
}

/// Try signed range-check fusion on `(cmp-i r lo)` + `r1` with active `copy-m` substitution on the second compare
/// (handling direct `b.lt L_out`, un-inverted `b.ge L_mid; b L_out; L_mid:`, closed `[lo, hi]`, and half-open `[lo, hi)`):
/// 1) `cmp r, lo; b.lt L_out; cmp r, hi; b.le L_in; [b L_out]; L_out:` -> `sub x16, r, lo; cmp x16, hi-lo; b.ls L_in`
/// 2) `cmp r, lo; b.lt L_out; cmp r, hi; b.gt L_out`                   -> `sub x16, r, lo; cmp x16, hi-lo; b.hi L_out`
/// 3) `cmp r, lo; b.lt L_out; cmp r, hi; b.lt L_in; [b L_out]; L_out:` -> `sub x16, r, lo; cmp x16, hi-lo; b.cc L_in`
/// 4) `cmp r, lo; b.lt L_out; cmp r, hi; b.ge L_out`                   -> `sub x16, r, lo; cmp x16, hi-lo; b.cs L_out`
/// Valid for all 64-bit signed `r` when `0 <= lo <= hi <= 4095` (`lo < hi` for half-open), NZCV flags and `x16` are dead.
// local
fn xa_be_a64_peep_fold_range_cm(r: Val, lo: Val, r1: Val, ref_m: Val, flag_m: Val, x16_ok_p: Val, copy_m: Val) -> Val {
    if ((!al_truthy(&(x16_ok_p))) ||
        (r < 0) ||
        (r > 28) ||
        (r == 16) ||
        (lo < 0) ||
        (lo > 4095) ||
        (!(pairp(r1) && pairp(tail(r1)) && pairp(tail(tail(r1)))))) {
        None
    } else {
        let b1 = head(r1);
        let s1 = (if (al_eq(head(b1), sym("bcond")) && ((nth(1, b1) == "lt") || (nth(1, b1) == "l"))) { cons(nth(2, b1), tail(r1)) } else { (if (al_eq(head(b1), sym("bcond")) &&
            (nth(1, b1) == "ge") &&
            al_eq(head(nth(1, r1)), sym("b")) &&
            al_eq(head(nth(2, r1)), sym("lbl")) &&
            (nth(1, nth(2, r1)) == nth(2, b1)) &&
            (ref_m.get(nth(2, b1)) == 1)) { cons(nth(1, nth(1, r1)), tail(tail(tail(r1)))) } else { None }) });
        if (s1.is_none() || (!(pairp(tail(s1)) && pairp(tail(tail(s1)))))) {
            None
        } else {
            let l_out = head(s1);
            let after1 = tail(s1);
            let c2 = head(after1);
            let b2 = nth(1, after1);
            let tail0 = tail(tail(after1));
            if (al_eq(head(c2), sym("cmp-i")) &&
                (xa_be_a64_peep_cp_reg(nth(1, c2), copy_m) == r) &&
                al_truthy(&({
                    let hi = nth(2, c2);
                    ((hi >= lo) && (hi <= 4095))
                })) &&
                al_eq(head(b2), sym("bcond"))) {
                let hi = nth(2, c2);
                let cc2 = nth(1, b2);
                let l_tgt = nth(2, b2);
                let tail1 = xa_be_a64_peep_range_skip_b(tail0, l_out);
                if ((cc2 == "le") &&
                    al_truthy(&(xa_be_a64_peep_leading_lbl_p(tail1, l_out))) &&
                    al_truthy(&(xa_be_a64_peep_flags_dead_both_p(tail1, l_tgt, flag_m))) &&
                    al_truthy(&(xa_be_a64_peep_x16_dead_tail_p(tail1, x16_ok_p, 12)))) {
                    cons(
                        vec![sym("sub-i"), 16, r, lo],
                        cons(vec![sym("cmp-i"), 16, al_wrap((hi - lo))], cons(vec![sym("bcond"), "ls", l_tgt], tail1))
                    )
                } else if (((cc2 == "gt") || (cc2 == "g")) &&
                    (l_tgt == l_out) &&
                    al_truthy(&(xa_be_a64_peep_flags_dead_both_p(tail0, l_out, flag_m))) &&
                    al_truthy(&(xa_be_a64_peep_x16_dead_tail_p(tail0, x16_ok_p, 12)))) {
                    cons(
                        vec![sym("sub-i"), 16, r, lo],
                        cons(vec![sym("cmp-i"), 16, al_wrap((hi - lo))], cons(vec![sym("bcond"), "hi", l_out], tail0))
                    )
                } else if ((hi > lo) &&
                    ((cc2 == "lt") || (cc2 == "l")) &&
                    al_truthy(&(xa_be_a64_peep_leading_lbl_p(tail1, l_out))) &&
                    al_truthy(&(xa_be_a64_peep_flags_dead_both_p(tail1, l_tgt, flag_m))) &&
                    al_truthy(&(xa_be_a64_peep_x16_dead_tail_p(tail1, x16_ok_p, 12)))) {
                    cons(
                        vec![sym("sub-i"), 16, r, lo],
                        cons(vec![sym("cmp-i"), 16, al_wrap((hi - lo))], cons(vec![sym("bcond"), "cc", l_tgt], tail1))
                    )
                } else if ((hi > lo) &&
                    (cc2 == "ge") &&
                    (l_tgt == l_out) &&
                    al_truthy(&(xa_be_a64_peep_flags_dead_both_p(tail0, l_out, flag_m))) &&
                    al_truthy(&(xa_be_a64_peep_x16_dead_tail_p(tail0, x16_ok_p, 12)))) {
                    cons(
                        vec![sym("sub-i"), 16, r, lo],
                        cons(vec![sym("cmp-i"), 16, al_wrap((hi - lo))], cons(vec![sym("bcond"), "cs", l_out], tail0))
                    )
                } else {
                    None
                }
            } else {
                None
            }
        }
    }
}

/// Public wrapper for signed range-check fusion with empty `copy-m`.
pub fn xa_be_a64_peep_fold_range(r: Val, lo: Val, r1: Val, ref_m: Val, flag_m: Val, x16_ok_p: Val) -> Val {
    xa_be_a64_peep_fold_range_cm(r, lo, r1, ref_m, flag_m, x16_ok_p, None)
}

/// Record/intersect forward-only incoming edge state `(copy and slot ext const tag csig mvclr)` at local label `tgt`.
/// Strip `x16`/`x17` from every register-tracked map to preserve strict intra-block scratch register discipline.
pub fn xa_be_a64_peep_record_edge(tgt: Val, copy_m: Val, and_m: Val, slot_m: Val, ext_m: Val, kt: Val, cmp_sig: Val, mvclr_p: Val, back_m: Val, edge_m: Val) -> Val {
    if ((!al_truthy(&(xa_be_a64_peep_local_lbl_p(tgt)))) || back_m.contains_key(tgt)) {
        edge_m
    } else {
        let cm0 = if copy_m.is_none() {
            None
        } else {
            xa_be_a64_peep_al_del_copy(17, xa_be_a64_peep_al_del_copy(16, copy_m, None), None)
        };
        let am0 = if and_m.is_none() {
            None
        } else {
            xa_be_a64_peep_al_del_and(17, xa_be_a64_peep_al_del_and(16, and_m, None), None)
        };
        let sm0 = if slot_m.is_none() {
            None
        } else {
            xa_be_a64_peep_al_del_slot_reg(17, xa_be_a64_peep_al_del_slot_reg(16, slot_m, None), None)
        };
        let em0 = if ext_m.is_none() {
            None
        } else {
            xa_be_a64_peep_al_del_ext(17, xa_be_a64_peep_al_del_ext(16, ext_m, None), None)
        };
        let kc0 = xa_be_a64_peep_al_del_key(17, xa_be_a64_peep_al_del_key(16, head(kt)));
        let kt0 = xa_be_a64_peep_al_del_key(17, xa_be_a64_peep_al_del_key(16, tail(kt)));
        let cs0 = xa_be_a64_peep_csig_kill(17, xa_be_a64_peep_csig_kill(16, cmp_sig));
        if (!edge_m.contains_key(tgt)) {
            map_put(edge_m, tgt, vec![cm0, am0, sm0, em0, kc0, kt0, cs0, mvclr_p])
        } else {
            let prev = edge_m.get(tgt);
            map_put(edge_m, tgt, vec![
                xa_be_a64_peep_al_isect(nth(0, prev), cm0, None),
                xa_be_a64_peep_al_isect(nth(1, prev), am0, None),
                xa_be_a64_peep_al_isect(nth(2, prev), sm0, None),
                xa_be_a64_peep_al_isect(nth(3, prev), em0, None),
                xa_be_a64_peep_const_isect(nth(4, prev), kc0, None),
                xa_be_a64_peep_al_isect(nth(5, prev), kt0, None),
                (if (nth(6, prev) == cs0) { cs0 } else { None }),
                (if al_truthy(&(nth(7, prev))) { mvclr_p } else { None })
            ])
        }
    }
}

/// Derive branch-sensitive `(taken-kt . fall-kt)` for `(bcond cc tgt)` using `cmp-sig` and `and-m`.
pub fn xa_be_a64_peep_refine_bcond(cc: Val, cmp_sig: Val, and_m: Val, kt: Val) -> Val {
    if cmp_sig.is_none() {
        cons(kt, kt)
    } else {
        let ci = nth(0, cmp_sig);
        let cop = head(ci);
        if (al_eq(cop, sym("cmp-i")) && (nth(1, ci) < 31)) {
            let r = nth(1, ci);
            let imm = nth(2, ci);
            let am_hit = if ((imm >= 0) && (imm <= 7) && (!and_m.is_none())) {
                xa_be_a64_peep_al_get(r, and_m)
            } else {
                None
            };
            let tag_base = if (pairp(am_hit) &&
                    al_eq(nth(1, am_hit), sym("and-bm")) &&
                    (nth(2, am_hit) == 0) &&
                    (nth(3, am_hit) == 2)) {
                nth(0, am_hit)
            } else {
                -1
            };
            let eq_kt0 = xa_be_a64_peep_kt_set(r, imm, (imm & 7), kt);
            let eq_kt = if (tag_base >= 0) {
                xa_be_a64_peep_kt_set(tag_base, xa_be_a64_peep_al_get(tag_base, head(eq_kt0)), imm, eq_kt0)
            } else {
                eq_kt0
            };
            let ne_kt = if ((imm == 0) && (xa_be_a64_peep_al_get(r, head(kt))).is_none()) {
                xa_be_a64_peep_kt_set(r, sym("nz"), xa_be_a64_peep_al_get(r, tail(kt)), kt)
            } else {
                kt
            };
            if ((cc == "eq") || (cc == "e")) {
                cons(eq_kt, ne_kt)
            } else if (cc == "ne") {
                cons(ne_kt, eq_kt)
            } else {
                cons(kt, kt)
            }
        } else if (al_eq(cop, sym("tst-bm")) && (nth(1, ci) < 31) && (nth(2, ci) == 0) && (nth(3, ci) == 2)) {
            let r = nth(1, ci);
            let z_kt = xa_be_a64_peep_kt_set(r, xa_be_a64_peep_al_get(r, head(kt)), 0, kt);
            if ((cc == "eq") || (cc == "e")) {
                cons(z_kt, kt)
            } else if (cc == "ne") {
                cons(kt, z_kt)
            } else {
                cons(kt, kt)
            }
        } else {
            cons(kt, kt)
        }
    }
}

/// Single-pass O(n) forward AArch64 peephole optimizer with forward-edge state intersection (`edge-m`),
/// branch-sensitive `const-m`/`tag-m` propagation, static branch folding, signed range-check fusion,
/// `[x28+224]` clear tracking, and `fpd-env` x29-derived alias tracking.
/// `cfg` is `(vec ref-m flag-m ret1-m back-m sv-m x16-ok-p)`.
pub fn xa_be_a64_peep_run_r6(xs: Val, cfg: Val, safe_slot_min: Val, fpd_env: Val, fpd: Val, copy_m: Val, and_m: Val, slot_m0: Val, qslot_m0: Val, ext_m: Val, kt: Val, cmp_sig: Val, mvclr_p: Val, edge_m: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else {
        let ins0 = head(xs);
        let ins = (if copy_m.is_none() { ins0 } else { xa_be_a64_peep_copy_prop(ins0, copy_m) });
        let r1 = tail(xs);
        let op = head(ins);
        let fpd_hit = (if (!(fpd == 0)) { xa_be_a64_peep_fpd_store_hit_p(ins, fpd) } else { None });
        let slot_m = (if al_truthy(&(fpd_hit)) { None } else { slot_m0 });
        let qslot_m = (if al_truthy(&(fpd_hit)) { None } else { qslot_m0 });
        let fpd1 = (if fpd_env.is_none() { 0 } else { xa_be_a64_peep_fpd_step(ins, fpd, fpd_env, safe_slot_min) });
        let __xar_case_k = op;
        if __xar_case_k == sym("lbl") {
            let lbl = head(tail(ins));
            let ref_m = cfg[0];
            let back_m = cfg[3];
            let fall_p = (
                acc.is_none() ||
                (!(al_truthy(&({
                    let __xar_case_k_2 = head(head(acc));
                    if __xar_case_k_2 == sym("b") || __xar_case_k_2 == sym("b-far") || __xar_case_k_2 == sym("ret") || __xar_case_k_2 == sym("brk") || __xar_case_k_2 == sym("br") {
                        true
                    } else {
                        None
                    }
                }))))
            );
            let acc1 = xa_be_a64_peep_trim_acc_lbl(acc, lbl);
            if (al_truthy(&(xa_be_a64_peep_local_lbl_p(lbl))) && (!ref_m.contains_key(lbl))) {
                xa_be_a64_peep_run_r6(r1, cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qslot_m, ext_m, kt, cmp_sig, mvclr_p, edge_m, acc1)
            } else if (al_truthy(&(xa_be_a64_peep_local_lbl_p(lbl))) &&
                (!back_m.contains_key(lbl)) &&
                edge_m.contains_key(lbl)) {
                let ec = edge_m.get(lbl);
                let cm_in = if al_truthy(&(fall_p)) {
                    xa_be_a64_peep_al_isect(copy_m, nth(0, ec), None)
                } else {
                    nth(0, ec)
                };
                let am_in = if al_truthy(&(fall_p)) {
                    xa_be_a64_peep_al_isect(and_m, nth(1, ec), None)
                } else {
                    nth(1, ec)
                };
                let sm_in = if al_truthy(&(fall_p)) {
                    xa_be_a64_peep_al_isect(slot_m, nth(2, ec), None)
                } else {
                    nth(2, ec)
                };
                let em_in = if al_truthy(&(fall_p)) {
                    xa_be_a64_peep_al_isect(ext_m, nth(3, ec), None)
                } else {
                    nth(3, ec)
                };
                let kc_in = if al_truthy(&(fall_p)) {
                    xa_be_a64_peep_const_isect(head(kt), nth(4, ec), None)
                } else {
                    nth(4, ec)
                };
                let kt_in = if al_truthy(&(fall_p)) {
                    xa_be_a64_peep_al_isect(tail(kt), nth(5, ec), None)
                } else {
                    nth(5, ec)
                };
                let cs_in = if al_truthy(&(fall_p)) {
                    (if (cmp_sig == nth(6, ec)) { cmp_sig } else { None })
                } else {
                    nth(6, ec)
                };
                let mv_in = if al_truthy(&(fall_p)) {
                    (if al_truthy(&(mvclr_p)) { nth(7, ec) } else { None })
                } else {
                    nth(7, ec)
                };
                xa_be_a64_peep_run_r6(r1, cfg, safe_slot_min, fpd_env, fpd1, cm_in, am_in, sm_in, None, em_in, cons(kc_in, kt_in), cs_in, mv_in, edge_m, cons(ins, acc1))
            } else {
                xa_be_a64_peep_run_r6(r1, cfg, safe_slot_min, fpd_env, fpd1, None, None, None, None, None, cons(None, None), None, None, edge_m, cons(ins, acc1))
            }
        } else if __xar_case_k == sym("mov-rr") {
            let d = head(tail(ins));
            let s = nth(2, ins);
            let fmo = if ((d < 31) && (s < 31) && (!(d == 29)) && (!(d == s)) && pairp(r1)) {
                {
                    let f0 = xa_be_a64_peep_fold_mov_op(d, s, head(r1));
                    if (!f0.is_none()) {
                        f0
                    } else {
                        xa_be_a64_peep_fold_mov_mem(d, s, head(r1), tail(r1))
                    }
                }
            } else {
                None
            };
            let fmc = if (fmo.is_none() && (d < 31) && (s < 31) && (!(d == 29)) && (!(d == s))) {
                xa_be_a64_peep_fold_mov_cmp_br(d, s, r1, cfg[2])
            } else {
                None
            };
            if (d == s) {
                xa_be_a64_peep_run_r6(r1, cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qslot_m, ext_m, kt, cmp_sig, mvclr_p, edge_m, acc)
            } else if (!fmo.is_none()) {
                xa_be_a64_peep_run_r6(cons(fmo, tail(r1)), cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qslot_m, ext_m, kt, cmp_sig, mvclr_p, edge_m, acc)
            } else if (!fmc.is_none()) {
                xa_be_a64_peep_run_r6(fmc, cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qslot_m, ext_m, kt, cmp_sig, mvclr_p, edge_m, acc)
            } else if ((d < 31) && (!(d == 29)) && pairp(r1) && al_truthy(&(xa_be_a64_peep_kills_gpr_p(head(r1), d)))) {
                xa_be_a64_peep_run_r6(r1, cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qslot_m, ext_m, kt, cmp_sig, mvclr_p, edge_m, acc)
            } else if ((d < 31) &&
                (s < 31) &&
                (!copy_m.is_none()) &&
                al_truthy(&({
                    let c1 = xa_be_a64_peep_al_get(d, copy_m);
                    let c2 = xa_be_a64_peep_al_get(s, copy_m);
                    (((!c1.is_none()) && (c1 == s)) || ((!c2.is_none()) && (c2 == d)))
                }))) {
                xa_be_a64_peep_run_r6(r1, cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qslot_m, ext_m, kt, cmp_sig, mvclr_p, edge_m, acc)
            } else if ((d < 31) && (s < 31)) {
                let cm1 = cons(
                    cons(d, s),
                    (if copy_m.is_none() { None } else { xa_be_a64_peep_al_del_copy(d, copy_m, None) })
                );
                let am1 = (if and_m.is_none() { None } else { xa_be_a64_peep_al_del_and(d, and_m, None) });
                let fp_ref = (s == 29);
                let sm1 = (if al_truthy(&(fp_ref)) { None } else { (if slot_m.is_none() { None } else { xa_be_a64_peep_al_del_slot_reg(d, slot_m, None) }) });
                let qsm1 = (if al_truthy(&(fp_ref)) { None } else { qslot_m });
                let sext = (if ext_m.is_none() { None } else { xa_be_a64_peep_al_get(s, ext_m) });
                let em0 = (if ext_m.is_none() { None } else { xa_be_a64_peep_al_del_ext(d, ext_m, None) });
                let em1 = (if sext.is_none() { em0 } else { cons(cons(d, sext), em0) });
                let sc = (if head(kt).is_none() { None } else { xa_be_a64_peep_al_get(s, head(kt)) });
                let st = (if tail(kt).is_none() { None } else { xa_be_a64_peep_al_get(s, tail(kt)) });
                let kt1 = xa_be_a64_peep_kt_set(d, sc, st, kt);
                let cs1 = xa_be_a64_peep_csig_kill(d, cmp_sig);
                xa_be_a64_peep_run_r6(r1, cfg, safe_slot_min, fpd_env, fpd1, cm1, am1, sm1, qsm1, em1, kt1, cs1, mvclr_p, edge_m, cons(ins, acc))
            } else {
                xa_be_a64_peep_run_r6(r1, cfg, safe_slot_min, fpd_env, fpd1, None, None, None, None, None, cons(None, None), None, None, edge_m, cons(ins, acc))
            }
        } else if __xar_case_k == sym("b") {
            let tgt = head(tail(ins));
            let back_m = cfg[3];
            if al_truthy(&(xa_be_a64_peep_leading_lbl_p(r1, tgt))) {
                xa_be_a64_peep_run_r6(r1, cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qslot_m, ext_m, kt, cmp_sig, mvclr_p, edge_m, acc)
            } else if (pairp(acc) &&
                al_truthy(&({
                    let op0 = head(head(acc));
                    if (al_eq(op0, sym("bcond")) ||
                            al_eq(op0, sym("cbz")) ||
                            al_eq(op0, sym("cbnz")) ||
                            al_eq(op0, sym("tbz")) ||
                            al_eq(op0, sym("tbnz"))) {
                        xa_be_a64_peep_leading_lbl_p(r1, xa_be_a64_peep_br_tgt(head(acc)))
                    } else {
                        None
                    }
                }))) {
                let inv = xa_be_a64_peep_invert_br(head(acc), tgt);
                let em1 = xa_be_a64_peep_record_edge(tgt, copy_m, and_m, slot_m, ext_m, kt, cmp_sig, mvclr_p, back_m, edge_m);
                if (!inv.is_none()) {
                    xa_be_a64_peep_run_r6(r1, cfg, safe_slot_min, fpd_env, fpd1, None, None, None, None, None, cons(None, None), None, None, em1, cons(inv, tail(acc)))
                } else {
                    xa_be_a64_peep_run_r6(r1, cfg, safe_slot_min, fpd_env, fpd1, None, None, None, None, None, cons(None, None), None, None, em1, cons(ins, acc))
                }
            } else {
                let em1 = xa_be_a64_peep_record_edge(tgt, copy_m, and_m, slot_m, ext_m, kt, cmp_sig, mvclr_p, back_m, edge_m);
                xa_be_a64_peep_run_r6(r1, cfg, safe_slot_min, fpd_env, fpd1, None, None, None, None, None, cons(None, None), None, None, em1, cons(ins, acc))
            }
        } else {
            xa_be_a64_peep_run_r6_g2(cfg, safe_slot_min, fpd_env, copy_m, and_m, ext_m, kt, cmp_sig, mvclr_p, edge_m, acc, ins, r1, op, slot_m, qslot_m, fpd1)
        }
    }
}

/// Dispatch group 2 of `xa-be-a64-peep-run-r6` covering the `bcond cbz cbnz tbz tbnz` arm, split out to
/// respect the function size cap; unmatched keys fall through to `xa-be-a64-peep-run-r6-g3`.
// local
fn xa_be_a64_peep_run_r6_g2(cfg: Val, safe_slot_min: Val, fpd_env: Val, copy_m: Val, and_m: Val, ext_m: Val, kt: Val, cmp_sig: Val, mvclr_p: Val, edge_m: Val, acc: Val, ins: Val, r1: Val, op: Val, slot_m: Val, qslot_m: Val, fpd1: Val) -> Val {
    let __xar_case_k = op;
    if __xar_case_k == sym("bcond") || __xar_case_k == sym("cbz") || __xar_case_k == sym("cbnz") || __xar_case_k == sym("tbz") || __xar_case_k == sym("tbnz") {
        let tgt = xa_be_a64_peep_br_tgt(ins);
        let ref_m = cfg[0];
        let flag_m = cfg[1];
        let r1s = xa_be_a64_peep_skip_unref_lbls(r1, ref_m);
        let back_m = cfg[3];
        let select_ex = xa_be_a64_peep_fold_select_ex(ins, r1, tgt, ref_m, back_m, flag_m, cfg[5]);
        let stat = (if (al_eq(op, sym("cbz")) || al_eq(op, sym("cbnz"))) { {
            let cv = (if head(kt).is_none() { None } else { xa_be_a64_peep_al_get(nth(1, ins), head(kt)) });
            if cv.is_none() {
                sym("unk")
            } else if (cv == 0) {
                if al_eq(op, sym("cbz")) {
                    true
                } else {
                    sym("f")
                }
            } else {
                if al_eq(op, sym("cbz")) {
                    sym("f")
                } else {
                    true
                }
            }
        } } else { (if (al_eq(op, sym("tbz")) || al_eq(op, sym("tbnz"))) { {
            let r = nth(1, ins);
            let bit = nth(2, ins);
            let cv = (if head(kt).is_none() { None } else { xa_be_a64_peep_al_get(r, head(kt)) });
            let tv = (if ((bit <= 2) && (!tail(kt).is_none())) { xa_be_a64_peep_al_get(r, tail(kt)) } else { None });
            if (numberp(cv) && ((bit <= 59) || (bit == 63))) {
                let set_p = (if (bit == 63) { (cv < 0) } else { (!((cv & al_wrap((1 << (bit & 63)))) == 0)) });
                if al_eq(op, sym("tbnz")) {
                    if al_truthy(&(set_p)) {
                        true
                    } else {
                        sym("f")
                    }
                } else if al_truthy(&(set_p)) {
                    sym("f")
                } else {
                    true
                }
            } else if (!tv.is_none()) {
                let set_p = (!((tv & al_wrap((1 << (bit & 63)))) == 0));
                if al_eq(op, sym("tbnz")) {
                    if al_truthy(&(set_p)) {
                        true
                    } else {
                        sym("f")
                    }
                } else if al_truthy(&(set_p)) {
                    sym("f")
                } else {
                    true
                }
            } else {
                sym("unk")
            }
        } } else { (if (al_eq(op, sym("bcond")) && (!cmp_sig.is_none()) && al_eq(head(nth(0, cmp_sig)), sym("cmp-i"))) { {
            let ci = nth(0, cmp_sig);
            let r = nth(1, ci);
            let imm = nth(2, ci);
            let cc = nth(1, ins);
            let cv = (if head(kt).is_none() { None } else { xa_be_a64_peep_al_get(r, head(kt)) });
            let tv = (if tail(kt).is_none() { None } else { xa_be_a64_peep_al_get(r, tail(kt)) });
            if numberp(cv) {
                xa_be_a64_peep_eval_cmp_cc(cc, cv, imm)
            } else if (al_eq(cv, sym("nz")) && (imm == 0) && ((cc == "eq") || (cc == "e"))) {
                sym("f")
            } else if (al_eq(cv, sym("nz")) && (imm == 0) && (cc == "ne")) {
                true
            } else if ((!tv.is_none()) && (!((imm & 7) == tv)) && ((cc == "eq") || (cc == "e"))) {
                sym("f")
            } else if ((!tv.is_none()) && (!((imm & 7) == tv)) && (cc == "ne")) {
                true
            } else {
                sym("unk")
            }
        } } else { sym("unk") }) }) });
        if al_eq(stat, sym("f")) {
            xa_be_a64_peep_run_r6(r1, cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qslot_m, ext_m, kt, cmp_sig, mvclr_p, edge_m, acc)
        } else if al_eq(stat, true) {
            xa_be_a64_peep_run_r6(cons(vec![sym("b"), tgt], r1), cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qslot_m, ext_m, kt, cmp_sig, mvclr_p, edge_m, acc)
        } else if (!select_ex.is_none()) {
            xa_be_a64_peep_run_r6(xa_append_fast(head(select_ex), tail(select_ex)), cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qslot_m, ext_m, kt, cmp_sig, mvclr_p, edge_m, acc)
        } else if al_truthy(&(xa_be_a64_peep_leading_lbl_p(r1, tgt))) {
            xa_be_a64_peep_run_r6(r1, cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qslot_m, ext_m, kt, cmp_sig, mvclr_p, edge_m, acc)
        } else if (pairp(r1s) &&
            al_eq(head(head(r1s)), sym("b")) &&
            al_truthy(&(xa_be_a64_peep_leading_lbl_p(tail(r1s), tgt)))) {
            let tgt2 = nth(1, head(r1s));
            let inv = xa_be_a64_peep_invert_br(ins, tgt2);
            if (!inv.is_none()) {
                if al_truthy(&(xa_be_a64_peep_leading_lbl_p(tail(r1s), tgt2))) {
                    xa_be_a64_peep_run_r6(tail(r1s), cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qslot_m, ext_m, kt, cmp_sig, mvclr_p, edge_m, acc)
                } else {
                    xa_be_a64_peep_run_r6(cons(inv, tail(r1s)), cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qslot_m, ext_m, kt, cmp_sig, mvclr_p, edge_m, acc)
                }
            } else {
                let em1 = xa_be_a64_peep_record_edge(tgt, copy_m, and_m, slot_m, ext_m, kt, cmp_sig, mvclr_p, back_m, edge_m);
                xa_be_a64_peep_run_r6(r1, cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qslot_m, ext_m, kt, cmp_sig, mvclr_p, em1, cons(ins, acc))
            }
        } else {
            let ref_pr = (if al_eq(op, sym("cbz")) { {
                let r = nth(1, ins);
                cons(
                    xa_be_a64_peep_kt_set(r, 0, 0, kt),
                    if (xa_be_a64_peep_al_get(r, head(kt))).is_none() {
                        xa_be_a64_peep_kt_set(r, sym("nz"), xa_be_a64_peep_al_get(r, tail(kt)), kt)
                    } else {
                        kt
                    }
                )
            } } else { (if al_eq(op, sym("cbnz")) { {
                let r = nth(1, ins);
                cons(
                    if (xa_be_a64_peep_al_get(r, head(kt))).is_none() {
                        xa_be_a64_peep_kt_set(r, sym("nz"), xa_be_a64_peep_al_get(r, tail(kt)), kt)
                    } else {
                        kt
                    },
                    xa_be_a64_peep_kt_set(r, 0, 0, kt)
                )
            } } else { (if al_eq(op, sym("bcond")) { xa_be_a64_peep_refine_bcond(nth(1, ins), cmp_sig, and_m, kt) } else { cons(kt, kt) }) }) });
            let em1 = xa_be_a64_peep_record_edge(tgt, copy_m, and_m, slot_m, ext_m, head(ref_pr), cmp_sig, mvclr_p, back_m, edge_m);
            xa_be_a64_peep_run_r6(r1, cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qslot_m, ext_m, tail(ref_pr), cmp_sig, mvclr_p, em1, cons(ins, acc))
        }
    } else {
        xa_be_a64_peep_run_r6_g3(cfg, safe_slot_min, fpd_env, copy_m, and_m, ext_m, kt, cmp_sig, mvclr_p, edge_m, acc, ins, r1, op, slot_m, qslot_m, fpd1)
    }
}

/// Dispatch group 3 of `xa-be-a64-peep-run-r6` covering the `cmp-i` through `cmp-r tst-r cmp-r-lsl cmp-r-lsr cmp-r...` arms, split out to
/// respect the function size cap; unmatched keys fall through to `xa-be-a64-peep-run-r6-g4`.
// local
fn xa_be_a64_peep_run_r6_g3(cfg: Val, safe_slot_min: Val, fpd_env: Val, copy_m: Val, and_m: Val, ext_m: Val, kt: Val, cmp_sig: Val, mvclr_p: Val, edge_m: Val, acc: Val, ins: Val, r1: Val, op: Val, slot_m: Val, qslot_m: Val, fpd1: Val) -> Val {
    let __xar_case_k = op;
    if __xar_case_k == sym("cmp-i") {
        let r = head(tail(ins));
        let imm = nth(2, ins);
        let flag_m = cfg[1];
        let next_bcond = (pairp(r1) && al_eq(head(head(r1)), sym("bcond")));
        let st_br = if (al_truthy(&(next_bcond)) && (r < 31) && ((!head(kt).is_none()) || (!tail(kt).is_none()))) {
            {
                let cv = (if head(kt).is_none() { None } else { xa_be_a64_peep_al_get(r, head(kt)) });
                let tv = (if tail(kt).is_none() { None } else { xa_be_a64_peep_al_get(r, tail(kt)) });
                if ((!cv.is_none()) || (!tv.is_none())) {
                    let cc1 = nth(1, head(r1));
                    let raw = (if numberp(cv) { xa_be_a64_peep_eval_cmp_cc(cc1, cv, imm) } else { (if (al_eq(cv, sym("nz")) && (imm == 0) && ((cc1 == "eq") || (cc1 == "e"))) { sym("f") } else { (if (al_eq(cv, sym("nz")) && (imm == 0) && (cc1 == "ne")) { true } else { (if ((!tv.is_none()) && (!((imm & 7) == tv)) && ((cc1 == "eq") || (cc1 == "e"))) { sym("f") } else { (if ((!tv.is_none()) && (!((imm & 7) == tv)) && (cc1 == "ne")) { true } else { sym("unk") }) }) }) }) });
                    if (al_eq(raw, sym("f")) && al_truthy(&(xa_be_a64_peep_flags_dead_next_p(tail(r1), flag_m, 16)))) {
                        sym("f")
                    } else if (al_eq(raw, true) &&
                        al_truthy(&({
                            let btgt = nth(2, head(r1));
                            ((!al_truthy(&(xa_be_a64_peep_local_lbl_p(btgt)))) || flag_m.contains_key(btgt))
                        }))) {
                        true
                    } else {
                        sym("unk")
                    }
                } else {
                    sym("unk")
                }
            }
        } else {
            sym("unk")
        };
        let rng = if (al_truthy(&(next_bcond)) && al_eq(st_br, sym("unk"))) {
            xa_be_a64_peep_fold_range_cm(r, imm, r1, cfg[0], flag_m, cfg[5], copy_m)
        } else {
            None
        };
        if al_eq(st_br, sym("f")) {
            xa_be_a64_peep_run_r6(tail(r1), cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qslot_m, ext_m, kt, cmp_sig, mvclr_p, edge_m, acc)
        } else if al_eq(st_br, true) {
            xa_be_a64_peep_run_r6(cons(vec![sym("b"), nth(2, head(r1))], tail(r1)), cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qslot_m, ext_m, kt, cmp_sig, mvclr_p, edge_m, acc)
        } else if (!rng.is_none()) {
            xa_be_a64_peep_run_r6(rng, cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qslot_m, ext_m, kt, cmp_sig, mvclr_p, edge_m, acc)
        } else if ((imm == 0) &&
            (r < 31) &&
            pairp(r1) &&
            al_eq(head(head(r1)), sym("bcond")) &&
            al_truthy(&({
                let cc1 = nth(1, head(r1));
                (
                    (cc1 == "eq") ||
                    (
                        (cc1 == "e") ||
                        (
                            (cc1 == "ne") ||
                            (
                                (cc1 == "lt") ||
                                (
                                    (cc1 == "l") ||
                                    (
                                        (cc1 == "ge") ||
                                        (
                                            (cc1 == "ls") ||
                                            (
                                                (cc1 == "be") ||
                                                (
                                                    (cc1 == "hi") ||
                                                    (
                                                        (cc1 == "a") ||
                                                        (
                                                            (cc1 == "cc") ||
                                                            ((cc1 == "lo") || ((cc1 == "b") || ((cc1 == "cs") || ((cc1 == "hs") || (cc1 == "ae")))))
                                                        )
                                                    )
                                                )
                                            )
                                        )
                                    )
                                )
                            )
                        )
                    )
                )
            }))) {
            let cc1 = nth(1, head(r1));
            let tgt1 = nth(2, head(r1));
            if ((cc1 == "cc") || (cc1 == "lo") || (cc1 == "b")) {
                if al_truthy(&(xa_be_a64_peep_flags_dead_next_p(tail(r1), flag_m, 16))) {
                    xa_be_a64_peep_run_r6(tail(r1), cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qslot_m, ext_m, kt, cmp_sig, mvclr_p, edge_m, acc)
                } else {
                    xa_be_a64_peep_run_r6(r1, cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qslot_m, ext_m, kt, vec![ins, r, -1], mvclr_p, edge_m, cons(ins, acc))
                }
            } else if ((cc1 == "cs") || (cc1 == "hs") || (cc1 == "ae")) {
                if ((!al_truthy(&(xa_be_a64_peep_local_lbl_p(tgt1)))) || flag_m.contains_key(tgt1)) {
                    xa_be_a64_peep_run_r6(cons(vec![sym("b"), tgt1], tail(r1)), cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qslot_m, ext_m, kt, cmp_sig, mvclr_p, edge_m, acc)
                } else {
                    xa_be_a64_peep_run_r6(r1, cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qslot_m, ext_m, kt, vec![ins, r, -1], mvclr_p, edge_m, cons(ins, acc))
                }
            } else if al_truthy(&(xa_be_a64_peep_flags_dead_both_p(tail(r1), tgt1, flag_m))) {
                let br1 = (if ((cc1 == "eq") || (cc1 == "e") || (cc1 == "ls") || (cc1 == "be")) { vec![sym("cbz"), r, tgt1] } else { (if ((cc1 == "ne") || (cc1 == "hi") || (cc1 == "a")) { vec![sym("cbnz"), r, tgt1] } else { (if ((cc1 == "lt") || (cc1 == "l")) { vec![sym("tbnz"), r, 63, tgt1] } else { vec![sym("tbz"), r, 63, tgt1] }) }) });
                xa_be_a64_peep_run_r6(cons(br1, tail(r1)), cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qslot_m, ext_m, kt, cmp_sig, mvclr_p, edge_m, acc)
            } else {
                xa_be_a64_peep_run_r6(r1, cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qslot_m, ext_m, kt, vec![ins, r, -1], mvclr_p, edge_m, cons(ins, acc))
            }
        } else if ((!cmp_sig.is_none()) && (nth(0, cmp_sig) == ins)) {
            xa_be_a64_peep_run_r6(r1, cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qslot_m, ext_m, kt, cmp_sig, mvclr_p, edge_m, acc)
        } else {
            xa_be_a64_peep_run_r6(r1, cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qslot_m, ext_m, kt, vec![ins, r, -1], mvclr_p, edge_m, cons(ins, acc))
        }
    } else if __xar_case_k == sym("tst-bm") {
        if ((nth(3, ins) == 0) &&
            (head(tail(ins)) < 31) &&
            pairp(r1) &&
            al_eq(head(head(r1)), sym("bcond")) &&
            ((nth(1, head(r1)) == "eq") || (nth(1, head(r1)) == "ne")) &&
            al_truthy(&(xa_be_a64_peep_flags_dead_both_p(tail(r1), nth(2, head(r1)), cfg[1])))) {
            let tb = vec![
                (if (nth(1, head(r1)) == "eq") { sym("tbz") } else { sym("tbnz") }),
                nth(1, ins),
                (al_wrap((64 - nth(2, ins))) & 63),
                nth(2, head(r1))
            ];
            xa_be_a64_peep_run_r6(cons(tb, tail(r1)), cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qslot_m, ext_m, kt, cmp_sig, mvclr_p, edge_m, acc)
        } else if ((!cmp_sig.is_none()) && (nth(0, cmp_sig) == ins)) {
            xa_be_a64_peep_run_r6(r1, cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qslot_m, ext_m, kt, cmp_sig, mvclr_p, edge_m, acc)
        } else {
            xa_be_a64_peep_run_r6(r1, cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qslot_m, ext_m, kt, vec![ins, nth(1, ins), -1], mvclr_p, edge_m, cons(ins, acc))
        }
    } else if __xar_case_k == sym("cmn-i") || __xar_case_k == sym("cmp-i12") || __xar_case_k == sym("cmn-i12") || __xar_case_k == sym("tst-bm0") {
        if ((!cmp_sig.is_none()) && (nth(0, cmp_sig) == ins)) {
            xa_be_a64_peep_run_r6(r1, cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qslot_m, ext_m, kt, cmp_sig, mvclr_p, edge_m, acc)
        } else {
            xa_be_a64_peep_run_r6(r1, cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qslot_m, ext_m, kt, vec![ins, nth(1, ins), -1], mvclr_p, edge_m, cons(ins, acc))
        }
    } else if __xar_case_k == sym("cmp-r") || __xar_case_k == sym("tst-r") || __xar_case_k == sym("cmp-r-lsl") || __xar_case_k == sym("cmp-r-lsr") || __xar_case_k == sym("cmp-r-asr") || __xar_case_k == sym("tst-r-lsl") || __xar_case_k == sym("tst-r-lsr") || __xar_case_k == sym("tst-r-asr") {
        if ((!cmp_sig.is_none()) && (nth(0, cmp_sig) == ins)) {
            xa_be_a64_peep_run_r6(r1, cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qslot_m, ext_m, kt, cmp_sig, mvclr_p, edge_m, acc)
        } else {
            xa_be_a64_peep_run_r6(r1, cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qslot_m, ext_m, kt, vec![ins, nth(1, ins), nth(2, ins)], mvclr_p, edge_m, cons(ins, acc))
        }
    } else {
        xa_be_a64_peep_run_r6_g4(cfg, safe_slot_min, fpd_env, copy_m, and_m, ext_m, kt, cmp_sig, mvclr_p, edge_m, acc, ins, r1, op, slot_m, qslot_m, fpd1)
    }
}

/// Dispatch group 4 of `xa-be-a64-peep-run-r6` covering the `add-i sub-i` through `ubfm sbfm` arms, split out to
/// respect the function size cap; unmatched keys fall through to `xa-be-a64-peep-run-r6-g5`.
// local
fn xa_be_a64_peep_run_r6_g4(cfg: Val, safe_slot_min: Val, fpd_env: Val, copy_m: Val, and_m: Val, ext_m: Val, kt: Val, cmp_sig: Val, mvclr_p: Val, edge_m: Val, acc: Val, ins: Val, r1: Val, op: Val, slot_m: Val, qslot_m: Val, fpd1: Val) -> Val {
    let __xar_case_k = op;
    if __xar_case_k == sym("add-i") || __xar_case_k == sym("sub-i") {
        let retgt = xa_be_a64_peep_try_retarget(ins, r1);
        if ((nth(1, ins) == nth(2, ins)) && (nth(3, ins) == 0)) {
            xa_be_a64_peep_run_r6(r1, cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qslot_m, ext_m, kt, cmp_sig, mvclr_p, edge_m, acc)
        } else if (!retgt.is_none()) {
            xa_be_a64_peep_run_r6(cons(retgt, tail(r1)), cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qslot_m, ext_m, kt, cmp_sig, mvclr_p, edge_m, acc)
        } else {
            let aa = (if pairp(r1) { xa_be_a64_peep_fold_add_add(ins, head(r1)) } else { None });
            if al_eq(aa, sym("nop")) {
                xa_be_a64_peep_run_r6(tail(r1), cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qslot_m, ext_m, kt, cmp_sig, mvclr_p, edge_m, acc)
            } else if (!aa.is_none()) {
                xa_be_a64_peep_run_r6(cons(aa, tail(r1)), cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qslot_m, ext_m, kt, cmp_sig, mvclr_p, edge_m, acc)
            } else {
                let folded = (if pairp(r1) { xa_be_a64_peep_fold_add_load(ins, head(r1)) } else { None });
                if (!folded.is_none()) {
                    xa_be_a64_peep_run_r6(cons(folded, tail(r1)), cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qslot_m, ext_m, kt, cmp_sig, mvclr_p, edge_m, acc)
                } else {
                    let d = nth(1, ins);
                    let rn = nth(2, ins);
                    let imm = nth(3, ins);
                    let sig = if ((d < 31) && (rn < 31) && (!(d == rn)) && (!(rn == 29))) {
                        vec![rn, op, imm]
                    } else {
                        None
                    };
                    let cur = (if (sig.is_none() || and_m.is_none()) { None } else { xa_be_a64_peep_al_get(d, and_m) });
                    if ((!sig.is_none()) && (cur == sig)) {
                        xa_be_a64_peep_run_r6(r1, cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qslot_m, ext_m, kt, cmp_sig, mvclr_p, edge_m, acc)
                    } else {
                        let cm1 = if ((d < 31) && (!copy_m.is_none())) {
                            xa_be_a64_peep_al_del_copy(d, copy_m, None)
                        } else {
                            copy_m
                        };
                        let am0 = if ((d < 31) && (!and_m.is_none())) {
                            xa_be_a64_peep_al_del_and(d, and_m, None)
                        } else {
                            and_m
                        };
                        let am1 = (if sig.is_none() { am0 } else { cons(cons(d, sig), am0) });
                        let em1 = if ((d < 31) && (!ext_m.is_none())) {
                            xa_be_a64_peep_al_del_ext(d, ext_m, None)
                        } else {
                            ext_m
                        };
                        let fp_ref = (rn == 29);
                        let sm1 = (if al_truthy(&(fp_ref)) { None } else { (if ((d < 31) && (!slot_m.is_none())) { xa_be_a64_peep_al_del_slot_reg(d, slot_m, None) } else { slot_m }) });
                        let qsm1 = (if al_truthy(&(fp_ref)) { None } else { qslot_m });
                        let kt1 = xa_be_a64_peep_kt_kill(d, kt);
                        let cs1 = xa_be_a64_peep_csig_kill(d, cmp_sig);
                        xa_be_a64_peep_run_r6(r1, cfg, safe_slot_min, fpd_env, fpd1, cm1, am1, sm1, qsm1, em1, kt1, cs1, mvclr_p, edge_m, cons(ins, acc))
                    }
                }
            }
        }
    } else if __xar_case_k == sym("ubfm") || __xar_case_k == sym("sbfm") {
        let d = nth(1, ins);
        let rn = nth(2, ins);
        let immr = nth(3, ins);
        let imms = nth(4, ins);
        let is_lsl = (al_eq(op, sym("ubfm")) && ((immr >= 1) && (imms == al_wrap((immr - 1)))));
        let lsl_k = (if al_truthy(&(is_lsl)) { al_wrap((64 - immr)) } else { 0 });
        let retgt = xa_be_a64_peep_try_retarget(ins, r1);
        let sh_alu = if (retgt.is_none() && pairp(r1)) {
            xa_be_a64_peep_fold_shift_alu_ex(ins, head(r1), tail(r1))
        } else {
            None
        };
        if (!retgt.is_none()) {
            xa_be_a64_peep_run_r6(cons(retgt, tail(r1)), cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qslot_m, ext_m, kt, cmp_sig, mvclr_p, edge_m, acc)
        } else if ((immr == 0) &&
            (d < 31) &&
            (rn < 31) &&
            (!ext_m.is_none()) &&
            al_truthy(&(xa_be_a64_peep_ext_redundant_p(xa_be_a64_peep_al_get(rn, ext_m), al_eq(op, sym("sbfm")), imms)))) {
            if (d == rn) {
                xa_be_a64_peep_run_r6(r1, cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qslot_m, ext_m, kt, cmp_sig, mvclr_p, edge_m, acc)
            } else {
                xa_be_a64_peep_run_r6(cons(vec![sym("mov-rr"), d, rn], r1), cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qslot_m, ext_m, kt, cmp_sig, mvclr_p, edge_m, acc)
            }
        } else if (al_truthy(&(is_lsl)) &&
            (d < 31) &&
            (rn < 31) &&
            pairp(r1) &&
            al_eq(head(head(r1)), sym("and-bm")) &&
            (nth(1, head(r1)) < 31) &&
            (nth(2, head(r1)) == d) &&
            (nth(3, head(r1)) >= 1) &&
            (nth(4, head(r1)) == al_wrap((nth(3, head(r1)) - 1))) &&
            (al_wrap((64 - nth(3, head(r1)))) <= lsl_k)) {
            let d2 = nth(1, head(r1));
            xa_be_a64_peep_run_r6(if (d2 == d) {
                cons(ins, tail(r1))
            } else {
                cons(ins, cons(vec![sym("mov-rr"), d2, d], tail(r1)))
            }, cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qslot_m, ext_m, kt, cmp_sig, mvclr_p, edge_m, acc)
        } else if (al_truthy(&(is_lsl)) &&
            (d < 31) &&
            (rn < 31) &&
            pairp(r1) &&
            (al_eq(head(head(r1)), sym("sbfm")) || al_eq(head(head(r1)), sym("ubfm"))) &&
            (nth(1, head(r1)) == d) &&
            (nth(2, head(r1)) == d) &&
            (nth(3, head(r1)) >= lsl_k) &&
            (nth(4, head(r1)) == 63)) {
            xa_be_a64_peep_run_r6(cons(
                vec![head(head(r1)), d, rn, al_wrap((nth(3, head(r1)) - lsl_k)), al_wrap((63 - lsl_k))],
                tail(r1)
            ), cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qslot_m, ext_m, kt, cmp_sig, mvclr_p, edge_m, acc)
        } else if (al_eq(op, sym("sbfm")) &&
            (imms == 63) &&
            (d < 31) &&
            (rn < 31) &&
            pairp(r1) &&
            al_eq(head(head(r1)), sym("sbfm")) &&
            (nth(1, head(r1)) == d) &&
            (nth(2, head(r1)) == d) &&
            (nth(3, head(r1)) == 0) &&
            (al_wrap((immr + nth(4, head(r1)))) <= 63)) {
            xa_be_a64_peep_run_r6(cons(vec![sym("sbfm"), d, rn, immr, al_wrap((immr + nth(4, head(r1))))], tail(r1)), cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qslot_m, ext_m, kt, cmp_sig, mvclr_p, edge_m, acc)
        } else if ((al_eq(op, sym("ubfm")) || al_eq(op, sym("sbfm"))) &&
            (imms == 63) &&
            (d < 31) &&
            (rn < 31) &&
            pairp(r1) &&
            al_eq(head(head(r1)), sym("and-bm")) &&
            (nth(1, head(r1)) == d) &&
            (nth(2, head(r1)) == d) &&
            (nth(3, head(r1)) == 0) &&
            (al_wrap((immr + nth(4, head(r1)))) <= 63)) {
            xa_be_a64_peep_run_r6(cons(vec![sym("ubfm"), d, rn, immr, al_wrap((immr + nth(4, head(r1))))], tail(r1)), cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qslot_m, ext_m, kt, cmp_sig, mvclr_p, edge_m, acc)
        } else if (!sh_alu.is_none()) {
            xa_be_a64_peep_run_r6(cons(sh_alu, tail(r1)), cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qslot_m, ext_m, kt, cmp_sig, mvclr_p, edge_m, acc)
        } else {
            let cm1 = if ((d < 31) && (!copy_m.is_none())) {
                xa_be_a64_peep_al_del_copy(d, copy_m, None)
            } else {
                copy_m
            };
            let am1 = if ((d < 31) && (!and_m.is_none())) {
                xa_be_a64_peep_al_del_and(d, and_m, None)
            } else {
                and_m
            };
            let sm1 = if ((d < 31) && (!slot_m.is_none())) {
                xa_be_a64_peep_al_del_slot_reg(d, slot_m, None)
            } else {
                slot_m
            };
            let em0 = if ((d < 31) && (!ext_m.is_none())) {
                xa_be_a64_peep_al_del_ext(d, ext_m, None)
            } else {
                ext_m
            };
            let em1 = if ((immr == 0) && (d < 31)) {
                cons(cons(d, cons((if al_eq(op, sym("sbfm")) { sym("sext") } else { sym("zext") }), imms)), em0)
            } else {
                em0
            };
            let kt1 = if (al_truthy(&(is_lsl)) && (lsl_k >= 3)) {
                xa_be_a64_peep_kt_set(d, None, 0, kt)
            } else {
                xa_be_a64_peep_kt_kill(d, kt)
            };
            let cs1 = xa_be_a64_peep_csig_kill(d, cmp_sig);
            xa_be_a64_peep_run_r6(r1, cfg, safe_slot_min, fpd_env, fpd1, cm1, am1, sm1, qslot_m, em1, kt1, cs1, mvclr_p, edge_m, cons(ins, acc))
        }
    } else {
        xa_be_a64_peep_run_r6_g5(cfg, safe_slot_min, fpd_env, copy_m, and_m, ext_m, kt, cmp_sig, mvclr_p, edge_m, acc, ins, r1, op, slot_m, qslot_m, fpd1)
    }
}

/// Dispatch group 5 of `xa-be-a64-peep-run-r6` covering the `and-bm and-bm0` through `cmp-sp cmp-r-asr63 ccmp-i fcmp-d fcmp-s` arms, split out to
/// respect the function size cap; unmatched keys fall through to `xa-be-a64-peep-run-r6-g6`.
// local
fn xa_be_a64_peep_run_r6_g5(cfg: Val, safe_slot_min: Val, fpd_env: Val, copy_m: Val, and_m: Val, ext_m: Val, kt: Val, cmp_sig: Val, mvclr_p: Val, edge_m: Val, acc: Val, ins: Val, r1: Val, op: Val, slot_m: Val, qslot_m: Val, fpd1: Val) -> Val {
    let __xar_case_k = op;
    if __xar_case_k == sym("and-bm") || __xar_case_k == sym("and-bm0") {
        let d = nth(1, ins);
        let rn = nth(2, ins);
        let immr = nth(3, ins);
        let imms = nth(4, ins);
        let retgt = xa_be_a64_peep_try_retarget(ins, r1);
        if (!retgt.is_none()) {
            xa_be_a64_peep_run_r6(cons(retgt, tail(r1)), cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qslot_m, ext_m, kt, cmp_sig, mvclr_p, edge_m, acc)
        } else if (al_eq(op, sym("and-bm")) &&
            (immr == 0) &&
            (d < 31) &&
            (rn < 31) &&
            (!ext_m.is_none()) &&
            al_truthy(&(xa_be_a64_peep_ext_redundant_p(xa_be_a64_peep_al_get(rn, ext_m), None, imms)))) {
            if (d == rn) {
                xa_be_a64_peep_run_r6(r1, cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qslot_m, ext_m, kt, cmp_sig, mvclr_p, edge_m, acc)
            } else {
                xa_be_a64_peep_run_r6(cons(vec![sym("mov-rr"), d, rn], r1), cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qslot_m, ext_m, kt, cmp_sig, mvclr_p, edge_m, acc)
            }
        } else if ((d < 31) && (rn < 31)) {
            let sig = vec![rn, op, immr, imms];
            let cur = (if and_m.is_none() { None } else { xa_be_a64_peep_al_get(d, and_m) });
            if (cur == sig) {
                xa_be_a64_peep_run_r6(r1, cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qslot_m, ext_m, kt, cmp_sig, mvclr_p, edge_m, acc)
            } else {
                let cm1 = (if copy_m.is_none() { None } else { xa_be_a64_peep_al_del_copy(d, copy_m, None) });
                let am0 = (if and_m.is_none() { None } else { xa_be_a64_peep_al_del_and(d, and_m, None) });
                let am1 = (if (d == rn) { am0 } else { cons(cons(d, sig), am0) });
                let sm1 = (if slot_m.is_none() { None } else { xa_be_a64_peep_al_del_slot_reg(d, slot_m, None) });
                let em0 = (if ext_m.is_none() { None } else { xa_be_a64_peep_al_del_ext(d, ext_m, None) });
                let em1 = if (al_eq(op, sym("and-bm")) && (immr == 0)) {
                    cons(cons(d, cons(sym("zext"), imms)), em0)
                } else {
                    em0
                };
                let rt = if (al_eq(op, sym("and-bm")) && (immr == 0) && (imms == 2) && (!tail(kt).is_none())) {
                    xa_be_a64_peep_al_get(rn, tail(kt))
                } else {
                    None
                };
                let kt1 = if (!rt.is_none()) {
                    xa_be_a64_peep_kt_set(d, rt, rt, kt)
                } else {
                    xa_be_a64_peep_kt_kill(d, kt)
                };
                let cs1 = xa_be_a64_peep_csig_kill(d, cmp_sig);
                xa_be_a64_peep_run_r6(r1, cfg, safe_slot_min, fpd_env, fpd1, cm1, am1, sm1, qslot_m, em1, kt1, cs1, mvclr_p, edge_m, cons(ins, acc))
            }
        } else if (d < 31) {
            let cm1 = (if copy_m.is_none() { None } else { xa_be_a64_peep_al_del_copy(d, copy_m, None) });
            let am1 = (if and_m.is_none() { None } else { xa_be_a64_peep_al_del_and(d, and_m, None) });
            let sm1 = (if slot_m.is_none() { None } else { xa_be_a64_peep_al_del_slot_reg(d, slot_m, None) });
            let em0 = (if ext_m.is_none() { None } else { xa_be_a64_peep_al_del_ext(d, ext_m, None) });
            let em1 = if (al_eq(op, sym("and-bm")) && (immr == 0)) {
                cons(cons(d, cons(sym("zext"), imms)), em0)
            } else {
                em0
            };
            let kt1 = xa_be_a64_peep_kt_kill(d, kt);
            let cs1 = xa_be_a64_peep_csig_kill(d, cmp_sig);
            xa_be_a64_peep_run_r6(r1, cfg, safe_slot_min, fpd_env, fpd1, cm1, am1, sm1, qslot_m, em1, kt1, cs1, mvclr_p, edge_m, cons(ins, acc))
        } else {
            xa_be_a64_peep_run_r6(r1, cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qslot_m, ext_m, kt, cmp_sig, mvclr_p, edge_m, cons(ins, acc))
        }
    } else if __xar_case_k == sym("mul") {
        let retgt = xa_be_a64_peep_try_retarget(ins, r1);
        let ma = (if (retgt.is_none() && pairp(r1)) { xa_be_a64_peep_fold_mul_add(ins, head(r1)) } else { None });
        if (!retgt.is_none()) {
            xa_be_a64_peep_run_r6(cons(retgt, tail(r1)), cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qslot_m, ext_m, kt, cmp_sig, mvclr_p, edge_m, acc)
        } else if (!ma.is_none()) {
            xa_be_a64_peep_run_r6(cons(ma, tail(r1)), cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qslot_m, ext_m, kt, cmp_sig, mvclr_p, edge_m, acc)
        } else {
            let d = nth(1, ins);
            let cm1 = if ((d < 31) && (!copy_m.is_none())) {
                xa_be_a64_peep_al_del_copy(d, copy_m, None)
            } else {
                copy_m
            };
            let am1 = if ((d < 31) && (!and_m.is_none())) {
                xa_be_a64_peep_al_del_and(d, and_m, None)
            } else {
                and_m
            };
            let sm1 = if ((d < 31) && (!slot_m.is_none())) {
                xa_be_a64_peep_al_del_slot_reg(d, slot_m, None)
            } else {
                slot_m
            };
            let em1 = if ((d < 31) && (!ext_m.is_none())) {
                xa_be_a64_peep_al_del_ext(d, ext_m, None)
            } else {
                ext_m
            };
            let kt1 = xa_be_a64_peep_kt_kill(d, kt);
            let cs1 = xa_be_a64_peep_csig_kill(d, cmp_sig);
            xa_be_a64_peep_run_r6(r1, cfg, safe_slot_min, fpd_env, fpd1, cm1, am1, sm1, qslot_m, em1, kt1, cs1, mvclr_p, edge_m, cons(ins, acc))
        }
    } else if __xar_case_k == sym("ldur-x") {
        let retgt = xa_be_a64_peep_try_retarget(ins, r1);
        if (!retgt.is_none()) {
            xa_be_a64_peep_run_r6(cons(retgt, tail(r1)), cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qslot_m, ext_m, kt, cmp_sig, mvclr_p, edge_m, acc)
        } else {
            let rt = nth(1, ins);
            let rn = nth(2, ins);
            let off = nth(3, ins);
            if ((rn == 29) && (rt < 31) && (off < 0) && (off >= safe_slot_min)) {
                let cached = (if slot_m.is_none() { None } else { xa_be_a64_peep_al_get(off, slot_m) });
                if ((!cached.is_none()) && (cached == rt)) {
                    xa_be_a64_peep_run_r6(r1, cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qslot_m, ext_m, kt, cmp_sig, mvclr_p, edge_m, acc)
                } else if (!cached.is_none()) {
                    xa_be_a64_peep_run_r6(cons(vec![sym("mov-rr"), rt, cached], r1), cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qslot_m, ext_m, kt, cmp_sig, mvclr_p, edge_m, acc)
                } else {
                    let cm1 = (if copy_m.is_none() { None } else { xa_be_a64_peep_al_del_copy(rt, copy_m, None) });
                    let am1 = (if and_m.is_none() { None } else { xa_be_a64_peep_al_del_and(rt, and_m, None) });
                    let sm0 = if slot_m.is_none() {
                        None
                    } else {
                        xa_be_a64_peep_al_del_slot_reg(rt, xa_be_a64_peep_al_del_slot_off(off, slot_m, None), None)
                    };
                    let sm1 = (if (rt == 29) { sm0 } else { cons(cons(off, rt), sm0) });
                    let em1 = (if ext_m.is_none() { None } else { xa_be_a64_peep_al_del_ext(rt, ext_m, None) });
                    let kt1 = xa_be_a64_peep_kt_kill(rt, kt);
                    let cs1 = xa_be_a64_peep_csig_kill(rt, cmp_sig);
                    xa_be_a64_peep_run_r6(r1, cfg, safe_slot_min, fpd_env, fpd1, cm1, am1, sm1, qslot_m, em1, kt1, cs1, mvclr_p, edge_m, cons(ins, acc))
                }
            } else {
                let cm1 = if ((rt < 31) && (!copy_m.is_none())) {
                    xa_be_a64_peep_al_del_copy(rt, copy_m, None)
                } else {
                    copy_m
                };
                let am1 = if ((rt < 31) && (!and_m.is_none())) {
                    xa_be_a64_peep_al_del_and(rt, and_m, None)
                } else {
                    and_m
                };
                let sm1 = if ((rt < 31) && (!slot_m.is_none())) {
                    xa_be_a64_peep_al_del_slot_reg(rt, slot_m, None)
                } else {
                    slot_m
                };
                let em1 = if ((rt < 31) && (!ext_m.is_none())) {
                    xa_be_a64_peep_al_del_ext(rt, ext_m, None)
                } else {
                    ext_m
                };
                let kt1 = xa_be_a64_peep_kt_kill(rt, kt);
                let cs1 = xa_be_a64_peep_csig_kill(rt, cmp_sig);
                xa_be_a64_peep_run_r6(r1, cfg, safe_slot_min, fpd_env, fpd1, cm1, am1, sm1, qslot_m, em1, kt1, cs1, mvclr_p, edge_m, cons(ins, acc))
            }
        }
    } else if __xar_case_k == sym("stur-x") {
        let rt = nth(1, ins);
        let rn = nth(2, ins);
        let off = nth(3, ins);
        if (!(rn == 29)) {
            xa_be_a64_peep_run_r6(r1, cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qslot_m, ext_m, kt, cmp_sig, None, edge_m, cons(ins, acc))
        } else if ((off < 0) && (off >= safe_slot_min)) {
            let cached = (if slot_m.is_none() { None } else { xa_be_a64_peep_al_get(off, slot_m) });
            if ((rt < 31) && (!cached.is_none()) && (cached == rt)) {
                xa_be_a64_peep_run_r6(r1, cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qslot_m, ext_m, kt, cmp_sig, mvclr_p, edge_m, acc)
            } else {
                let sm0 = (if slot_m.is_none() { None } else { xa_be_a64_peep_al_del_slot_overlap(off, 8, slot_m, None) });
                let sm1 = (if ((rt < 31) && (!(rt == 29))) { cons(cons(off, rt), sm0) } else { sm0 });
                xa_be_a64_peep_run_r6(r1, cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, sm1, None, ext_m, kt, cmp_sig, mvclr_p, edge_m, cons(ins, acc))
            }
        } else {
            xa_be_a64_peep_run_r6(r1, cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, None, None, ext_m, kt, cmp_sig, mvclr_p, edge_m, cons(ins, acc))
        }
    } else if __xar_case_k == sym("ldur-q") {
        let rt = nth(1, ins);
        let rn = nth(2, ins);
        let off = nth(3, ins);
        if ((rn == 29) && (off < 0) && (off >= safe_slot_min)) {
            let cached = (if qslot_m.is_none() { None } else { xa_be_a64_peep_al_get(off, qslot_m) });
            if ((!cached.is_none()) && (cached == rt)) {
                xa_be_a64_peep_run_r6(r1, cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qslot_m, ext_m, kt, cmp_sig, mvclr_p, edge_m, acc)
            } else if (!cached.is_none()) {
                let qsm1 = xa_be_a64_peep_al_del_slot_reg(rt, qslot_m, None);
                xa_be_a64_peep_run_r6(r1, cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qsm1, ext_m, kt, cmp_sig, mvclr_p, edge_m, cons(vec![sym("v-mov"), rt, cached], acc))
            } else {
                let qsm0 = if qslot_m.is_none() {
                    None
                } else {
                    xa_be_a64_peep_al_del_slot_reg(rt, xa_be_a64_peep_al_del_slot_off(off, qslot_m, None), None)
                };
                let qsm1 = cons(cons(off, rt), qsm0);
                xa_be_a64_peep_run_r6(r1, cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qsm1, ext_m, kt, cmp_sig, mvclr_p, edge_m, cons(ins, acc))
            }
        } else {
            let qsm1 = (if qslot_m.is_none() { None } else { xa_be_a64_peep_al_del_slot_reg(rt, qslot_m, None) });
            xa_be_a64_peep_run_r6(r1, cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qsm1, ext_m, kt, cmp_sig, mvclr_p, edge_m, cons(ins, acc))
        }
    } else if __xar_case_k == sym("stur-q") {
        let rt = nth(1, ins);
        let rn = nth(2, ins);
        let off = nth(3, ins);
        if (!(rn == 29)) {
            xa_be_a64_peep_run_r6(r1, cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qslot_m, ext_m, kt, cmp_sig, None, edge_m, cons(ins, acc))
        } else if ((off < 0) && (off >= safe_slot_min)) {
            let cached = (if qslot_m.is_none() { None } else { xa_be_a64_peep_al_get(off, qslot_m) });
            if ((!cached.is_none()) && (cached == rt)) {
                xa_be_a64_peep_run_r6(r1, cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qslot_m, ext_m, kt, cmp_sig, mvclr_p, edge_m, acc)
            } else {
                let qsm0 = if qslot_m.is_none() {
                    None
                } else {
                    xa_be_a64_peep_al_del_slot_overlap(off, 16, qslot_m, None)
                };
                let qsm1 = cons(cons(off, rt), qsm0);
                xa_be_a64_peep_run_r6(r1, cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, None, qsm1, ext_m, kt, cmp_sig, mvclr_p, edge_m, cons(ins, acc))
            }
        } else {
            xa_be_a64_peep_run_r6(r1, cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, None, None, ext_m, kt, cmp_sig, mvclr_p, edge_m, cons(ins, acc))
        }
    } else if __xar_case_k == sym("cmp-sp") || __xar_case_k == sym("cmp-r-asr63") || __xar_case_k == sym("ccmp-i") || __xar_case_k == sym("fcmp-d") || __xar_case_k == sym("fcmp-s") {
        xa_be_a64_peep_run_r6(r1, cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qslot_m, ext_m, kt, None, mvclr_p, edge_m, cons(ins, acc))
    } else {
        xa_be_a64_peep_run_r6_g6(cfg, safe_slot_min, fpd_env, copy_m, and_m, ext_m, kt, cmp_sig, mvclr_p, edge_m, acc, ins, r1, op, slot_m, qslot_m, fpd1)
    }
}

/// Dispatch group 6 of `xa-be-a64-peep-run-r6` covering the `bcond-far cbz-far cbnz-far tbz-far tb...` through `add-r add-r-lsl` arms, split out to
/// respect the function size cap; unmatched keys fall through to `xa-be-a64-peep-run-r6-g7`.
// local
fn xa_be_a64_peep_run_r6_g6(cfg: Val, safe_slot_min: Val, fpd_env: Val, copy_m: Val, and_m: Val, ext_m: Val, kt: Val, cmp_sig: Val, mvclr_p: Val, edge_m: Val, acc: Val, ins: Val, r1: Val, op: Val, slot_m: Val, qslot_m: Val, fpd1: Val) -> Val {
    let __xar_case_k = op;
    if __xar_case_k == sym("bcond-far") || __xar_case_k == sym("cbz-far") || __xar_case_k == sym("cbnz-far") || __xar_case_k == sym("tbz-far") || __xar_case_k == sym("tbnz-far") {
        xa_be_a64_peep_run_r6(r1, cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qslot_m, ext_m, kt, cmp_sig, mvclr_p, edge_m, cons(ins, acc))
    } else if __xar_case_k == sym("ldr-d") || __xar_case_k == sym("ldur-d") || __xar_case_k == sym("ldr-s") || __xar_case_k == sym("ldur-s") || __xar_case_k == sym("ldr-q") || __xar_case_k == sym("ldr-rd") || __xar_case_k == sym("ldr-rs") || __xar_case_k == sym("ldr-rq") || __xar_case_k == sym("fadd-d") || __xar_case_k == sym("fsub-d") || __xar_case_k == sym("fmul-d") || __xar_case_k == sym("fdiv-d") || __xar_case_k == sym("fsqrt-d") || __xar_case_k == sym("fmadd-d") || __xar_case_k == sym("fmsub-d") || __xar_case_k == sym("fcsel-d") || __xar_case_k == sym("fmov-dd") || __xar_case_k == sym("fmov-dx") || __xar_case_k == sym("scvtf-dx") || __xar_case_k == sym("fadd-s") || __xar_case_k == sym("fsub-s") || __xar_case_k == sym("fmul-s") || __xar_case_k == sym("fdiv-s") || __xar_case_k == sym("fsqrt-s") || __xar_case_k == sym("fmadd-s") || __xar_case_k == sym("fmsub-s") || __xar_case_k == sym("fcvt-ds") || __xar_case_k == sym("fcvt-sd") || __xar_case_k == sym("fmov-ss") || __xar_case_k == sym("fmov-sx") || __xar_case_k == sym("fcvt-sh") || __xar_case_k == sym("fcvt-hs") || __xar_case_k == sym("v-fcvtl-h") || __xar_case_k == sym("v-fcvtl2-h") || __xar_case_k == sym("v-fcvtn-h") || __xar_case_k == sym("v-fcvtn2-h") || __xar_case_k == sym("cnt-8b") || __xar_case_k == sym("addv-8b") || __xar_case_k == sym("v-mov") || __xar_case_k == sym("v-fcvtl") || __xar_case_k == sym("v-fcvtl2") || __xar_case_k == sym("v-sxtl") || __xar_case_k == sym("v-addp-d") || __xar_case_k == sym("v-faddp-d") || __xar_case_k == sym("v-dup-s") || __xar_case_k == sym("v-dup-d") || __xar_case_k == sym("v-movi0") || __xar_case_k == sym("fmov-di") || __xar_case_k == sym("v-rev32") || __xar_case_k == sym("v-sha1c") || __xar_case_k == sym("v-sha1p") || __xar_case_k == sym("v-sha1m") || __xar_case_k == sym("v-sha1su0") || __xar_case_k == sym("v-sha1h") || __xar_case_k == sym("v-sha1su1") || __xar_case_k == sym("v-sha256h") || __xar_case_k == sym("v-sha256h2") || __xar_case_k == sym("v-sha256su0") || __xar_case_k == sym("v-sha256su1") || __xar_case_k == sym("v-smull-h8") || __xar_case_k == sym("v-smull2-h8") || __xar_case_k == sym("v-smull-s4") || __xar_case_k == sym("v-smull2-s4") || __xar_case_k == sym("v-addp-s4") || __xar_case_k == sym("v-saddlp-s4") {
        let qsm1 = if qslot_m.is_none() {
            None
        } else {
            xa_be_a64_peep_al_del_slot_reg(nth(1, ins), qslot_m, None)
        };
        xa_be_a64_peep_run_r6(r1, cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qsm1, ext_m, kt, cmp_sig, mvclr_p, edge_m, cons(ins, acc))
    } else if __xar_case_k == sym("v-add") || __xar_case_k == sym("v-sub") || __xar_case_k == sym("v-mul") || __xar_case_k == sym("v-mla") || __xar_case_k == sym("v-smin") || __xar_case_k == sym("v-smax") || __xar_case_k == sym("v-cmeq") || __xar_case_k == sym("v-cmgt") || __xar_case_k == sym("v-fadd") || __xar_case_k == sym("v-fsub") || __xar_case_k == sym("v-fmul") || __xar_case_k == sym("v-fdiv") || __xar_case_k == sym("v-fsqrt") || __xar_case_k == sym("v-fmla") || __xar_case_k == sym("v-fmls") || __xar_case_k == sym("v-fcmeq") || __xar_case_k == sym("v-fcmgt") || __xar_case_k == sym("v-orr") || __xar_case_k == sym("v-and") || __xar_case_k == sym("v-eor") || __xar_case_k == sym("v-bsl") || __xar_case_k == sym("v-ushr") || __xar_case_k == sym("v-usra") || __xar_case_k == sym("v-addv") || __xar_case_k == sym("v-sminv") || __xar_case_k == sym("v-smaxv") || __xar_case_k == sym("v-dup-gpr") || __xar_case_k == sym("v-dup-elt") {
        let qsm1 = if qslot_m.is_none() {
            None
        } else {
            xa_be_a64_peep_al_del_slot_reg(nth(2, ins), qslot_m, None)
        };
        xa_be_a64_peep_run_r6(r1, cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qsm1, ext_m, kt, cmp_sig, mvclr_p, edge_m, cons(ins, acc))
    } else if __xar_case_k == sym("ldp-d-off") || __xar_case_k == sym("ldp-q-off") {
        let qsm0 = if qslot_m.is_none() {
            None
        } else {
            xa_be_a64_peep_al_del_slot_reg(nth(1, ins), qslot_m, None)
        };
        let qsm1 = (if qsm0.is_none() { None } else { xa_be_a64_peep_al_del_slot_reg(nth(2, ins), qsm0, None) });
        xa_be_a64_peep_run_r6(r1, cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qsm1, ext_m, kt, cmp_sig, mvclr_p, edge_m, cons(ins, acc))
    } else if __xar_case_k == sym("ldp-off") {
        let r0 = nth(1, ins);
        let r2 = nth(2, ins);
        let cm0 = if ((r0 < 31) && (!copy_m.is_none())) {
            xa_be_a64_peep_al_del_copy(r0, copy_m, None)
        } else {
            copy_m
        };
        let cm1 = (if ((r2 < 31) && (!cm0.is_none())) { xa_be_a64_peep_al_del_copy(r2, cm0, None) } else { cm0 });
        let am0 = if ((r0 < 31) && (!and_m.is_none())) {
            xa_be_a64_peep_al_del_and(r0, and_m, None)
        } else {
            and_m
        };
        let am1 = (if ((r2 < 31) && (!am0.is_none())) { xa_be_a64_peep_al_del_and(r2, am0, None) } else { am0 });
        let sm0 = if ((r0 < 31) && (!slot_m.is_none())) {
            xa_be_a64_peep_al_del_slot_reg(r0, slot_m, None)
        } else {
            slot_m
        };
        let sm1 = if ((r2 < 31) && (!sm0.is_none())) {
            xa_be_a64_peep_al_del_slot_reg(r2, sm0, None)
        } else {
            sm0
        };
        let em0 = if ((r0 < 31) && (!ext_m.is_none())) {
            xa_be_a64_peep_al_del_ext(r0, ext_m, None)
        } else {
            ext_m
        };
        let em1 = (if ((r2 < 31) && (!em0.is_none())) { xa_be_a64_peep_al_del_ext(r2, em0, None) } else { em0 });
        let kt1 = xa_be_a64_peep_kt_kill(r2, xa_be_a64_peep_kt_kill(r0, kt));
        let cs1 = xa_be_a64_peep_csig_kill(r2, xa_be_a64_peep_csig_kill(r0, cmp_sig));
        xa_be_a64_peep_run_r6(r1, cfg, safe_slot_min, fpd_env, fpd1, cm1, am1, sm1, qslot_m, em1, kt1, cs1, mvclr_p, edge_m, cons(ins, acc))
    } else if __xar_case_k == sym("adr-str-x") {
        let d = nth(2, ins);
        let cm1 = if ((d < 31) && (!copy_m.is_none())) {
            xa_be_a64_peep_al_del_copy(d, copy_m, None)
        } else {
            copy_m
        };
        let am1 = if ((d < 31) && (!and_m.is_none())) {
            xa_be_a64_peep_al_del_and(d, and_m, None)
        } else {
            and_m
        };
        let sm1 = if ((d < 31) && (!slot_m.is_none())) {
            xa_be_a64_peep_al_del_slot_reg(d, slot_m, None)
        } else {
            slot_m
        };
        let em1 = if ((d < 31) && (!ext_m.is_none())) {
            xa_be_a64_peep_al_del_ext(d, ext_m, None)
        } else {
            ext_m
        };
        let kt1 = xa_be_a64_peep_kt_kill(d, kt);
        let cs1 = xa_be_a64_peep_csig_kill(d, cmp_sig);
        xa_be_a64_peep_run_r6(r1, cfg, safe_slot_min, fpd_env, fpd1, cm1, am1, sm1, qslot_m, em1, kt1, cs1, None, edge_m, cons(ins, acc))
    } else if __xar_case_k == sym("str-x") {
        let rt = nth(1, ins);
        let rn = nth(2, ins);
        let off = nth(3, ins);
        if ((rt == 31) && (rn == 28) && (off == 224)) {
            if al_truthy(&(mvclr_p)) {
                xa_be_a64_peep_run_r6(r1, cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qslot_m, ext_m, kt, cmp_sig, true, edge_m, acc)
            } else {
                xa_be_a64_peep_run_r6(r1, cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qslot_m, ext_m, kt, cmp_sig, true, edge_m, cons(ins, acc))
            }
        } else if (rn == 29) {
            xa_be_a64_peep_run_r6(r1, cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, None, None, ext_m, kt, cmp_sig, mvclr_p, edge_m, cons(ins, acc))
        } else {
            xa_be_a64_peep_run_r6(r1, cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qslot_m, ext_m, kt, cmp_sig, None, edge_m, cons(ins, acc))
        }
    } else if __xar_case_k == sym("str-w") || __xar_case_k == sym("stur-w") || __xar_case_k == sym("str-h") || __xar_case_k == sym("stur-h") || __xar_case_k == sym("str-b") || __xar_case_k == sym("stur-b") || __xar_case_k == sym("str-d") || __xar_case_k == sym("stur-d") || __xar_case_k == sym("str-s") || __xar_case_k == sym("stur-s") || __xar_case_k == sym("str-q") {
        if (!(nth(2, ins) == 29)) {
            xa_be_a64_peep_run_r6(r1, cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qslot_m, ext_m, kt, cmp_sig, None, edge_m, cons(ins, acc))
        } else {
            xa_be_a64_peep_run_r6(r1, cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, None, None, ext_m, kt, cmp_sig, mvclr_p, edge_m, cons(ins, acc))
        }
    } else if __xar_case_k == sym("str-rx") || __xar_case_k == sym("str-rw") || __xar_case_k == sym("str-rh") || __xar_case_k == sym("str-rb") || __xar_case_k == sym("str-rd") || __xar_case_k == sym("str-rs") || __xar_case_k == sym("str-rq") {
        if ((nth(2, ins) == 29) || (nth(3, ins) == 29)) {
            xa_be_a64_peep_run_r6(r1, cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, None, None, ext_m, kt, cmp_sig, None, edge_m, cons(ins, acc))
        } else {
            xa_be_a64_peep_run_r6(r1, cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qslot_m, ext_m, kt, cmp_sig, None, edge_m, cons(ins, acc))
        }
    } else if __xar_case_k == sym("stp-off") || __xar_case_k == sym("stp-d-off") || __xar_case_k == sym("stp-q-off") {
        if (!(nth(3, ins) == 29)) {
            xa_be_a64_peep_run_r6(r1, cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qslot_m, ext_m, kt, cmp_sig, None, edge_m, cons(ins, acc))
        } else {
            xa_be_a64_peep_run_r6(r1, cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, None, None, ext_m, kt, cmp_sig, mvclr_p, edge_m, cons(ins, acc))
        }
    } else if __xar_case_k == sym("movz") || __xar_case_k == sym("movn") {
        let retgt = xa_be_a64_peep_try_retarget(ins, r1);
        if (!retgt.is_none()) {
            xa_be_a64_peep_run_r6(cons(retgt, tail(r1)), cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qslot_m, ext_m, kt, cmp_sig, mvclr_p, edge_m, acc)
        } else {
            let d = nth(1, ins);
            let imm = nth(2, ins);
            let hw = nth(3, ins);
            let cval = if (hw == 0) {
                (if al_eq(op, sym("movz")) { imm } else { al_wrap((-1 - imm)) })
            } else {
                None
            };
            let has_movk = (pairp(r1) && (al_eq(head(head(r1)), sym("movk")) && (nth(1, head(r1)) == d)));
            let cur_c = if ((!al_truthy(&(has_movk))) && (!cval.is_none()) && (d < 31) && (!head(kt).is_none())) {
                xa_be_a64_peep_al_get(d, head(kt))
            } else {
                None
            };
            let sig = (if ((d < 31) && (!(d == 29))) { vec![-1, op, imm, hw] } else { None });
            let cur = (if (sig.is_none() || and_m.is_none()) { None } else { xa_be_a64_peep_al_get(d, and_m) });
            if (((!sig.is_none()) && (cur == sig)) ||
                ((!al_truthy(&(has_movk))) && (!cval.is_none()) && numberp(cur_c) && (cur_c == cval))) {
                xa_be_a64_peep_run_r6(r1, cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qslot_m, ext_m, kt, cmp_sig, mvclr_p, edge_m, acc)
            } else {
                let cm1 = if ((d < 31) && (!copy_m.is_none())) {
                    xa_be_a64_peep_al_del_copy(d, copy_m, None)
                } else {
                    copy_m
                };
                let am0 = if ((d < 31) && (!and_m.is_none())) {
                    xa_be_a64_peep_al_del_and(d, and_m, None)
                } else {
                    and_m
                };
                let am1 = (if sig.is_none() { am0 } else { cons(cons(d, sig), am0) });
                let sm1 = if ((d < 31) && (!slot_m.is_none())) {
                    xa_be_a64_peep_al_del_slot_reg(d, slot_m, None)
                } else {
                    slot_m
                };
                let em0 = if ((d < 31) && (!ext_m.is_none())) {
                    xa_be_a64_peep_al_del_ext(d, ext_m, None)
                } else {
                    ext_m
                };
                let mext = if (d < 31) {
                    if al_eq(op, sym("movz")) {
                        xa_be_a64_peep_movz_ext(imm, hw)
                    } else {
                        xa_be_a64_peep_movn_ext(imm, hw)
                    }
                } else {
                    None
                };
                let em1 = (if mext.is_none() { em0 } else { cons(cons(d, mext), em0) });
                let kt1 = if ((!al_truthy(&(has_movk))) && (!cval.is_none())) {
                    xa_be_a64_peep_kt_set(d, cval, (cval & 7), kt)
                } else {
                    xa_be_a64_peep_kt_kill(d, kt)
                };
                let cs1 = xa_be_a64_peep_csig_kill(d, cmp_sig);
                xa_be_a64_peep_run_r6(r1, cfg, safe_slot_min, fpd_env, fpd1, cm1, am1, sm1, qslot_m, em1, kt1, cs1, mvclr_p, edge_m, cons(ins, acc))
            }
        }
    } else if __xar_case_k == sym("add-r") || __xar_case_k == sym("add-r-lsl") {
        let rx = (if pairp(r1) { xa_be_a64_peep_fold_addr_rx(ins, head(r1), tail(r1)) } else { None });
        if (!rx.is_none()) {
            xa_be_a64_peep_run_r6(cons(rx, tail(r1)), cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qslot_m, ext_m, kt, cmp_sig, mvclr_p, edge_m, acc)
        } else {
            let retgt = xa_be_a64_peep_try_retarget(ins, r1);
            if (!retgt.is_none()) {
                xa_be_a64_peep_run_r6(cons(retgt, tail(r1)), cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qslot_m, ext_m, kt, cmp_sig, mvclr_p, edge_m, acc)
            } else {
                let d = nth(1, ins);
                let cm1 = if ((d < 31) && (!copy_m.is_none())) {
                    xa_be_a64_peep_al_del_copy(d, copy_m, None)
                } else {
                    copy_m
                };
                let am1 = if ((d < 31) && (!and_m.is_none())) {
                    xa_be_a64_peep_al_del_and(d, and_m, None)
                } else {
                    and_m
                };
                let fp_ref = ((nth(2, ins) == 29) || (nth(3, ins) == 29));
                let sm1 = (if al_truthy(&(fp_ref)) { None } else { (if ((d < 31) && (!slot_m.is_none())) { xa_be_a64_peep_al_del_slot_reg(d, slot_m, None) } else { slot_m }) });
                let qsm1 = (if al_truthy(&(fp_ref)) { None } else { qslot_m });
                let em1 = if ((d < 31) && (!ext_m.is_none())) {
                    xa_be_a64_peep_al_del_ext(d, ext_m, None)
                } else {
                    ext_m
                };
                let kt1 = xa_be_a64_peep_kt_kill(d, kt);
                let cs1 = xa_be_a64_peep_csig_kill(d, cmp_sig);
                xa_be_a64_peep_run_r6(r1, cfg, safe_slot_min, fpd_env, fpd1, cm1, am1, sm1, qsm1, em1, kt1, cs1, mvclr_p, edge_m, cons(ins, acc))
            }
        }
    } else {
        xa_be_a64_peep_run_r6_g7(cfg, safe_slot_min, fpd_env, copy_m, and_m, ext_m, kt, cmp_sig, mvclr_p, edge_m, acc, ins, r1, op, slot_m, qslot_m, fpd1)
    }
}

/// Dispatch group 7 of `xa-be-a64-peep-run-r6` covering the `movk add-i12 sub-i12 adds-i subs-i ad...` through `bl` arms, split out to
/// respect the function size cap; it also holds the original fallback.
// local
fn xa_be_a64_peep_run_r6_g7(cfg: Val, safe_slot_min: Val, fpd_env: Val, copy_m: Val, and_m: Val, ext_m: Val, kt: Val, cmp_sig: Val, mvclr_p: Val, edge_m: Val, acc: Val, ins: Val, r1: Val, op: Val, slot_m: Val, qslot_m: Val, fpd1: Val) -> Val {
    let __xar_case_k = op;
    if __xar_case_k == sym("movk") || __xar_case_k == sym("add-i12") || __xar_case_k == sym("sub-i12") || __xar_case_k == sym("adds-i") || __xar_case_k == sym("subs-i") || __xar_case_k == sym("adds-i12") || __xar_case_k == sym("subs-i12") || __xar_case_k == sym("sub-r") || __xar_case_k == sym("adds-r") || __xar_case_k == sym("subs-r") || __xar_case_k == sym("add-r-lsr") || __xar_case_k == sym("add-r-asr") || __xar_case_k == sym("sub-r-lsl") || __xar_case_k == sym("sub-r-lsr") || __xar_case_k == sym("sub-r-asr") || __xar_case_k == sym("and-r") || __xar_case_k == sym("bic-r") || __xar_case_k == sym("orr-r") || __xar_case_k == sym("eor-r") || __xar_case_k == sym("orn-r") || __xar_case_k == sym("and-r-lsl") || __xar_case_k == sym("and-r-lsr") || __xar_case_k == sym("and-r-asr") || __xar_case_k == sym("orr-r-lsl") || __xar_case_k == sym("orr-r-lsr") || __xar_case_k == sym("orr-r-asr") || __xar_case_k == sym("eor-r-lsl") || __xar_case_k == sym("eor-r-lsr") || __xar_case_k == sym("eor-r-asr") || __xar_case_k == sym("smulh") || __xar_case_k == sym("umulh") || __xar_case_k == sym("sdiv") || __xar_case_k == sym("udiv") || __xar_case_k == sym("udiv32") || __xar_case_k == sym("madd") || __xar_case_k == sym("msub") || __xar_case_k == sym("orr-bm") || __xar_case_k == sym("orr-bm0") || __xar_case_k == sym("eor-bm") || __xar_case_k == sym("eor-bm0") || __xar_case_k == sym("lslv") || __xar_case_k == sym("lsrv") || __xar_case_k == sym("asrv") || __xar_case_k == sym("rorv") || __xar_case_k == sym("rorv32") || __xar_case_k == sym("ror-i32") || __xar_case_k == sym("ror-i64") || __xar_case_k == sym("rbit") || __xar_case_k == sym("clz") || __xar_case_k == sym("rev") || __xar_case_k == sym("rev32") || __xar_case_k == sym("neg-r") || __xar_case_k == sym("mvn-r") || __xar_case_k == sym("cset") || __xar_case_k == sym("csel") || __xar_case_k == sym("csinc") || __xar_case_k == sym("csinv") || __xar_case_k == sym("csneg") || __xar_case_k == sym("adr-lbl") || __xar_case_k == sym("adr-lbl-add") || __xar_case_k == sym("adr-ldr-x") || __xar_case_k == sym("fmov-xd") || __xar_case_k == sym("fmov-xs") || __xar_case_k == sym("fcvtzs-xd") || __xar_case_k == sym("v-umov-b") || __xar_case_k == sym("v-umov-h") || __xar_case_k == sym("v-umov-s") || __xar_case_k == sym("v-umov-d") || __xar_case_k == sym("v-smov-b") || __xar_case_k == sym("v-smov-h") || __xar_case_k == sym("v-smov-s") || __xar_case_k == sym("ldr-x") || __xar_case_k == sym("ldr-w") || __xar_case_k == sym("ldur-w") || __xar_case_k == sym("ldrsw-x") || __xar_case_k == sym("ldursw-x") || __xar_case_k == sym("ldr-h") || __xar_case_k == sym("ldur-h") || __xar_case_k == sym("ldrsh-x") || __xar_case_k == sym("ldursh-x") || __xar_case_k == sym("ldr-b") || __xar_case_k == sym("ldur-b") || __xar_case_k == sym("ldrsb-x") || __xar_case_k == sym("ldursb-x") || __xar_case_k == sym("ldr-rx") || __xar_case_k == sym("ldr-rw") || __xar_case_k == sym("ldrsw-rx") || __xar_case_k == sym("ldr-rh") || __xar_case_k == sym("ldrsh-rx") || __xar_case_k == sym("ldr-rb") || __xar_case_k == sym("ldrsb-rx") {
        let retgt = (if al_eq(op, sym("movk")) { None } else { xa_be_a64_peep_try_retarget(ins, r1) });
        if (!retgt.is_none()) {
            xa_be_a64_peep_run_r6(cons(retgt, tail(r1)), cfg, safe_slot_min, fpd_env, fpd1, copy_m, and_m, slot_m, qslot_m, ext_m, kt, cmp_sig, mvclr_p, edge_m, acc)
        } else {
            let d = nth(1, ins);
            let cm1 = if ((d < 31) && (!copy_m.is_none())) {
                xa_be_a64_peep_al_del_copy(d, copy_m, None)
            } else {
                copy_m
            };
            let am1 = if ((d < 31) && (!and_m.is_none())) {
                xa_be_a64_peep_al_del_and(d, and_m, None)
            } else {
                and_m
            };
            let fp_ref = al_or(
                if al_truthy(&({
                        let __xar_case_k_2 = op;
                        if __xar_case_k_2 == sym("add-i12") || __xar_case_k_2 == sym("sub-i12") || __xar_case_k_2 == sym("adds-i") || __xar_case_k_2 == sym("subs-i") || __xar_case_k_2 == sym("adds-i12") || __xar_case_k_2 == sym("subs-i12") || __xar_case_k_2 == sym("sub-r") || __xar_case_k_2 == sym("adds-r") || __xar_case_k_2 == sym("subs-r") || __xar_case_k_2 == sym("add-r-lsr") || __xar_case_k_2 == sym("add-r-asr") || __xar_case_k_2 == sym("sub-r-lsl") || __xar_case_k_2 == sym("sub-r-lsr") || __xar_case_k_2 == sym("sub-r-asr") {
                            true
                        } else {
                            None
                        }
                    })) {
                    (nth(2, ins) == 29)
                } else {
                    None
                },
                || if al_truthy(&({
                        let __xar_case_k_2 = op;
                        if __xar_case_k_2 == sym("adds-r") || __xar_case_k_2 == sym("subs-r") || __xar_case_k_2 == sym("add-r-lsr") || __xar_case_k_2 == sym("add-r-asr") || __xar_case_k_2 == sym("sub-r-lsl") || __xar_case_k_2 == sym("sub-r-lsr") || __xar_case_k_2 == sym("sub-r-asr") {
                            true
                        } else {
                            None
                        }
                    })) {
                    (nth(3, ins) == 29)
                } else {
                    None
                }
            );
            let sm1 = (if al_truthy(&(fp_ref)) { None } else { (if ((d < 31) && (!slot_m.is_none())) { xa_be_a64_peep_al_del_slot_reg(d, slot_m, None) } else { slot_m }) });
            let qsm1 = (if al_truthy(&(fp_ref)) { None } else { qslot_m });
            let em0 = if ((d < 31) && (!ext_m.is_none())) {
                xa_be_a64_peep_al_del_ext(d, ext_m, None)
            } else {
                ext_m
            };
            let oext = (if (!(d < 31)) { None } else { (if al_eq(op, sym("csel")) { xa_be_a64_peep_join_ext(
                xa_be_a64_peep_reg_ext(nth(2, ins), ext_m),
                xa_be_a64_peep_reg_ext(nth(3, ins), ext_m)
            ) } else { xa_be_a64_peep_op_ext(op) }) });
            let em1 = (if oext.is_none() { em0 } else { cons(cons(d, oext), em0) });
            let kt1 = xa_be_a64_peep_kt_kill(d, kt);
            let cs1 = if al_truthy(&(xa_be_a64_peep_flag_sink_p(op))) {
                None
            } else {
                xa_be_a64_peep_csig_kill(d, cmp_sig)
            };
            xa_be_a64_peep_run_r6(r1, cfg, safe_slot_min, fpd_env, fpd1, cm1, am1, sm1, qsm1, em1, kt1, cs1, mvclr_p, edge_m, cons(ins, acc))
        }
    } else if __xar_case_k == sym("bl") {
        let tgt = head(tail(ins));
        let sv_m = cfg[4];
        let mv1 = al_or(
            xa_be_a64_peep_rt_sv_p(tgt),
            || ((!sv_m.is_none()) && ((!(al_eq(sv_m, true))) && sv_m.contains_key(tgt)))
        );
        xa_be_a64_peep_run_r6(r1, cfg, safe_slot_min, fpd_env, fpd1, None, None, None, None, None, xa_be_a64_peep_kt_bl(kt), None, mv1, edge_m, cons(ins, acc))
    } else {
        xa_be_a64_peep_run_r6(r1, cfg, safe_slot_min, fpd_env, fpd1, None, None, None, None, None, cons(None, None), None, None, edge_m, cons(ins, acc))
    }
}

/// Single-pass O(n) local peephole optimizer core wrapper delegating to `xa-be-a64-peep-run-r6`.
pub fn xa_be_a64_peep_run_loop(xs: Val, ref_m: Val, flag_m: Val, ret1_m: Val, safe_slot_min: Val, has_jtbl_p: Val, fpd_env: Val, fpd: Val, copy_m: Val, and_m: Val, slot_m0: Val, qslot_m0: Val, ext_m: Val, cmp_sig: Val, mvclr_p: Val, acc: Val) -> Val {
    xa_be_a64_peep_run_r6(xs, vec![
        ref_m,
        flag_m,
        ret1_m,
        HashMap::new(),
        (if al_eq(has_jtbl_p, true) { None } else { has_jtbl_p }),
        (!(al_truthy(&(xa_be_a64_peep_x16_ue_p(xs, None)))))
    ], safe_slot_min, fpd_env, fpd, copy_m, and_m, slot_m0, qslot_m0, ext_m, cons(None, None), cmp_sig, mvclr_p, HashMap::new(), acc)
}

/// Single-pass O(n) local peephole optimizer over lowered AArch64 IR tracking copies, CSE, frame slots, Q-slots, extensions, and NZCV cmp-sig.
/// With slot forwarding on (`safe-slot-min < 0`) a pre-scan fixes which registers may hold x29-derived addresses at each label.
pub fn xa_be_a64_peep_run(xs: Val, info: Val, safe_slot_min: Val, has_jtbl_p: Val, copy_m: Val, and_m: Val, slot_m: Val, qslot_m: Val, ext_m: Val, cmp_sig: Val, acc: Val) -> Val {
    xa_be_a64_peep_run_r6(xs, vec![
        nth(0, info),
        nth(1, info),
        nth(2, info),
        HashMap::new(),
        None,
        (!(al_truthy(&(xa_be_a64_peep_x16_ue_p(xs, None)))))
    ], safe_slot_min, xa_be_a64_peep_fpd_env(xs, safe_slot_min), 0, copy_m, and_m, slot_m, qslot_m, ext_m, cons(None, None), cmp_sig, None, HashMap::new(), acc)
}

/// Convert GPR index `0..28` to its 29-bit fixnum liveness bitmask (returns 0 for `x29`/`x30`/`x31`).
pub fn xa_be_a64_peep_gbit(r: i64) -> i64 {
    if ((r >= 0) && (r <= 28)) {
        al_wrap((1 << (r & 63)))
    } else {
        0
    }
}

/// Check whether string `s` begins with ASCII prefix `pfx` without allocating substrings.
pub fn xa_be_a64_str_pfx_loop(s: Val, pfx: Val, i: Val, n: Val) -> Val {
    if (i >= n) {
        true
    } else if (al_at(s, i) == al_at(pfx, i)) {
        xa_be_a64_str_pfx_loop(s, pfx, al_wrap((i + 1)), n)
    } else {
        None
    }
}

/// Fast zero-alloc string prefix check used to identify 8-byte-aligned static data symbols.
pub fn xa_be_a64_str_pfx_p(s: Val, pfx: Val) -> Val {
    let np = pfx.len();
    (if (s.len() >= np) { xa_be_a64_str_pfx_loop(s, pfx, 0, np) } else { None })
}

/// Identify static `.data` labels guaranteed 8-byte aligned so `adr-lbl + ldr/str/add` can fuse safely.
/// Uses exact names for `rt_*` globals (never prefix-matching code labels like `rt_gc_run` or `rt_cli_file_arg`).
pub fn xa_be_a64_peep_aligned8_lbl_p(lbl: Val) -> Val {
    if (!stringp(lbl)) {
        None
    } else {
        let n = lbl.len();
        if (n < 3) {
            None
        } else {
            match al_at(lbl, 0) {
                120 => {
                    match al_at(lbl, 1) {
                        115 => {
                            al_or(xa_be_a64_str_pfx_p(lbl, "xsym_"), || xa_be_a64_str_pfx_p(lbl, "xstr_"))
                        }
                        98 => {
                            al_or(xa_be_a64_str_pfx_p(lbl, "xbig_"), || xa_be_a64_str_pfx_p(lbl, "xba_d"))
                        }
                        113 => {
                            xa_be_a64_str_pfx_p(lbl, "xq_")
                        }
                        112 => {
                            xa_be_a64_str_pfx_p(lbl, "xpc_")
                        }
                        99 => {
                            xa_be_a64_str_pfx_p(lbl, "xclo_")
                        }
                        97 => {
                            ((lbl == "xa_bss_base") || ((lbl == "xa_exports_table") || (lbl == "xa_prof_table")))
                        }
                        _ => {
                            None
                        }
                    }
                }
                114 => {
                    if ((n < 8) || (!(al_at(lbl, 1) == 116)) || (!(al_at(lbl, 2) == 95))) {
                        None
                    } else {
                        match al_at(lbl, 3) {
                            97 => {
                                match n {
                                    13 => {
                                        (lbl == "rt_actor_lock")
                                    }
                                    16 => {
                                        (lbl == "rt_actor_buckets")
                                    }
                                    18 => {
                                        (lbl == "rt_arena_epoch_gen")
                                    }
                                    _ => {
                                        None
                                    }
                                }
                            }
                            99 => {
                                match n {
                                    11 => {
                                        ((lbl == "rt_cli_argc") || ((lbl == "rt_cli_argv") || (lbl == "rt_cli_envp")))
                                    }
                                    12 => {
                                        (lbl == "rt_conn_pend")
                                    }
                                    13 => {
                                        (lbl == "rt_cpend_next")
                                    }
                                    15 => {
                                        (lbl == "rt_const_frozen")
                                    }
                                    16 => {
                                        (lbl == "rt_cli_call_args")
                                    }
                                    _ => {
                                        None
                                    }
                                }
                            }
                            100 => {
                                ((n == 16) && ((lbl == "rt_dead_thr_head") || (lbl == "rt_dead_thr_lock")))
                            }
                            102 => {
                                (
                                    ((n == 17) && (lbl == "rt_ffi_state_root")) ||
                                    ((n == 22) && (lbl == "rt_ffi_handle_next_gen"))
                                )
                            }
                            104 => {
                                match n {
                                    10 => {
                                        (lbl == "rt_hs_next")
                                    }
                                    11 => {
                                        (lbl == "rt_hs_slots")
                                    }
                                    12 => {
                                        ((lbl == "rt_hash_seed") || (lbl == "rt_has_sse42"))
                                    }
                                    13 => {
                                        (lbl == "rt_has_sha_ni")
                                    }
                                    15 => {
                                        (lbl == "rt_has_avx2_fma")
                                    }
                                    _ => {
                                        None
                                    }
                                }
                            }
                            106 => {
                                ((n == 13) && (lbl == "rt_jit_symtab"))
                            }
                            108 => {
                                match n {
                                    12 => {
                                        (lbl == "rt_listen_fd")
                                    }
                                    14 => {
                                        (lbl == "rt_listen_port")
                                    }
                                    _ => {
                                        None
                                    }
                                }
                            }
                            109 => {
                                match n {
                                    11 => {
                                        (lbl == "rt_mmap_tab")
                                    }
                                    14 => {
                                        (lbl == "rt_mon_fl_lock")
                                    }
                                    15 => {
                                        ((lbl == "rt_mon_freelist") || (lbl == "rt_msg_slab_cnt"))
                                    }
                                    16 => {
                                        ((lbl == "rt_msg_slab_head") || (lbl == "rt_msg_slab_lock"))
                                    }
                                    17 => {
                                        (lbl == "rt_main_stk_limit")
                                    }
                                    19 => {
                                        (lbl == "rt_multicore_active")
                                    }
                                    _ => {
                                        None
                                    }
                                }
                            }
                            110 => {
                                match n {
                                    10 => {
                                        (lbl == "rt_node_id")
                                    }
                                    14 => {
                                        (lbl == "rt_nur_rsv_end")
                                    }
                                    15 => {
                                        (lbl == "rt_nur_rsv_base")
                                    }
                                    16 => {
                                        (lbl == "rt_next_local_id")
                                    }
                                    _ => {
                                        None
                                    }
                                }
                            }
                            111 => {
                                ((n == 15) && (lbl == "rt_opt_sbworker"))
                            }
                            112 => {
                                match n {
                                    11 => {
                                        ((lbl == "rt_perm_end") || ((lbl == "rt_perm_ptr") || (lbl == "rt_proc_tab")))
                                    }
                                    12 => {
                                        (
                                            (lbl == "rt_peer_lock") ||
                                            ((lbl == "rt_perm_lock") || ((lbl == "rt_pool_lock") || (lbl == "rt_proc_lock")))
                                        )
                                    }
                                    14 => {
                                        (
                                            (lbl == "rt_pool_inited") ||
                                            ((lbl == "rt_pool_l0_gen") || ((lbl == "rt_pool_l0_job") || (lbl == "rt_pool_l1_job")))
                                        )
                                    }
                                    15 => {
                                        (
                                            (lbl == "rt_peer_buckets") ||
                                            (
                                                (lbl == "rt_pool_l0_done") ||
                                                ((lbl == "rt_pool_l0_lock") || ((lbl == "rt_pool_l1_done") || (lbl == "rt_pool_l1_lock")))
                                            )
                                        )
                                    }
                                    16 => {
                                        (
                                            (lbl == "rt_pool_fut_head") ||
                                            (
                                                (lbl == "rt_pool_fut_lock") ||
                                                (
                                                    (lbl == "rt_pool_fut_ring") ||
                                                    ((lbl == "rt_pool_fut_tail") || ((lbl == "rt_pool_nworkers") || (lbl == "rt_pool_wake_seq")))
                                                )
                                            )
                                        )
                                    }
                                    18 => {
                                        (
                                            (lbl == "rt_pool_l0_scratch") ||
                                            ((lbl == "rt_pool_l1_helpers") || (lbl == "rt_proc_generation"))
                                        )
                                    }
                                    21 => {
                                        ((lbl == "rt_pool_l0_inline_job") || (lbl == "rt_pool_l1_inline_job"))
                                    }
                                    _ => {
                                        None
                                    }
                                }
                            }
                            114 => {
                                match n {
                                    14 => {
                                        (lbl == "rt_remote_pend")
                                    }
                                    18 => {
                                        (lbl == "rt_rl_stdin_poison")
                                    }
                                    _ => {
                                        None
                                    }
                                }
                            }
                            115 => {
                                match n {
                                    10 => {
                                        (lbl == "rt_shm_tab")
                                    }
                                    11 => {
                                        (lbl == "rt_sym_lock")
                                    }
                                    12 => {
                                        ((lbl == "rt_semi_size") || (lbl == "rt_str_empty"))
                                    }
                                    14 => {
                                        (lbl == "rt_sym_buckets")
                                    }
                                    17 => {
                                        (lbl == "rt_shm_generation")
                                    }
                                    19 => {
                                        (lbl == "rt_static_roots_end")
                                    }
                                    21 => {
                                        (lbl == "rt_static_roots_start")
                                    }
                                    _ => {
                                        None
                                    }
                                }
                            }
                            116 => {
                                ((n == 15) && (lbl == "rt_tcp_conn_cnt"))
                            }
                            117 => {
                                match n {
                                    12 => {
                                        (lbl == "rt_uring_tab")
                                    }
                                    13 => {
                                        (lbl == "rt_ux_fd_lock")
                                    }
                                    14 => {
                                        (lbl == "rt_unix_fd_tab")
                                    }
                                    16 => {
                                        (lbl == "rt_user_cli_list")
                                    }
                                    19 => {
                                        (lbl == "rt_ux_fd_generation")
                                    }
                                    _ => {
                                        None
                                    }
                                }
                            }
                            118 => {
                                match n {
                                    8 => {
                                        (lbl == "rt_val_t")
                                    }
                                    16 => {
                                        (lbl == "rt_val_empty_str")
                                    }
                                    _ => {
                                        None
                                    }
                                }
                            }
                            119 => {
                                ((n == 13) && (lbl == "rt_weak_swept"))
                            }
                            120 => {
                                match n {
                                    13 => {
                                        (lbl == "rt_xf_blk_cnt")
                                    }
                                    14 => {
                                        ((lbl == "rt_xf_blk_head") || (lbl == "rt_xf_blk_lock"))
                                    }
                                    _ => {
                                        None
                                    }
                                }
                            }
                            _ => {
                                None
                            }
                        }
                    }
                }
                _ => {
                    None
                }
            }
        }
    }
}

/// Identify known noreturn runtime error labels (reads at most `x0`, never returns to caller).
pub fn xa_be_a64_peep_noreturn_trap_p(lbl: Val) -> Val {
    (
        stringp(lbl) &&
        (
            (lbl.len() >= 9) &&
            (
                (al_at(lbl, 0) == 114) &&
                (
                    (al_at(lbl, 1) == 116) &&
                    (
                        (lbl == "rt_sb_stack_err") ||
                        (
                            (lbl == "rt_sandbox_fuel_err") ||
                            (
                                (lbl == "rt_err_type") ||
                                (
                                    (lbl == "rt_err_pair") ||
                                    (
                                        (lbl == "rt_err_not_num") ||
                                        (
                                            (lbl == "rt_err_i64_val") ||
                                            (
                                                (lbl == "rt_prim_oob") ||
                                                (
                                                    (lbl == "rt_div_zero") ||
                                                    (
                                                        (lbl == "rt_err_arity") ||
                                                        (
                                                            (lbl == "rt_err_i64raw_ovf") ||
                                                            ((lbl == "rt_sb_cap_err") || ((lbl == "rt_gc_oom") || (lbl == "rt_err_catch_depth")))
                                                        )
                                                    )
                                                )
                                            )
                                        )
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

/// Compute the 29-bit GPR use mask of `(bl lbl)`, honoring noreturn traps, `rt_tail_guard_chk` (`x0, x11`), and exact
/// per-callee argument masks in `call-use-m` while always preserving GC roots `x19..x22`, `x26..x28` (`x23..x25` if `ladr-p`).
pub fn xa_be_a64_peep_bl_use(lbl: Val, bl_use: Val, trap_live: Val, call_use_m: Val) -> Val {
    if al_truthy(&(xa_be_a64_peep_noreturn_trap_p(lbl))) {
        trap_live
    } else if ((!call_use_m.is_none()) && call_use_m.contains_key(lbl)) {
        let v = call_use_m.get(lbl);
        ((bl_use & 536346624) | (if pairp(v) { head(v) } else { v }))
    } else if (lbl == "rt_tail_guard_chk") {
        (trap_live | 2048)
    } else {
        bl_use
    }
}

/// Return packed 58-bit fixnum `(use-mask | (def-mask << 29))` for one AArch64 IR instruction (zero allocation).
pub fn xa_be_a64_peep_live_ud(ins: Val, bl_use: Val, trap_live: Val, call_use_m: Val) -> Val {
    let op = head(ins);
    let __xar_case_k = op;
    if __xar_case_k == sym("lbl") || __xar_case_k == sym("b") || __xar_case_k == sym("b-far") || __xar_case_k == sym("bcond") || __xar_case_k == sym("bcond-far") || __xar_case_k == sym("ret") || __xar_case_k == sym("dmb-oshld") || __xar_case_k == sym("dmb-osh") || __xar_case_k == sym("dmb-ishld") || __xar_case_k == sym("dmb-ish") || __xar_case_k == sym("dsb-ish") || __xar_case_k == sym("dsb-ishst") || __xar_case_k == sym("dsb-sy") || __xar_case_k == sym("isb") || __xar_case_k == sym("wfi") || __xar_case_k == sym("yield") || __xar_case_k == sym("clrex") || __xar_case_k == sym("nop") || __xar_case_k == sym("align8") || __xar_case_k == sym("align16") || __xar_case_k == sym("align32") || __xar_case_k == sym("brk") || __xar_case_k == sym("fadd-d") || __xar_case_k == sym("fsub-d") || __xar_case_k == sym("fmul-d") || __xar_case_k == sym("fdiv-d") || __xar_case_k == sym("fsqrt-d") || __xar_case_k == sym("fmadd-d") || __xar_case_k == sym("fmsub-d") || __xar_case_k == sym("fcmp-d") || __xar_case_k == sym("fcsel-d") || __xar_case_k == sym("fmov-dd") || __xar_case_k == sym("fadd-s") || __xar_case_k == sym("fsub-s") || __xar_case_k == sym("fmul-s") || __xar_case_k == sym("fdiv-s") || __xar_case_k == sym("fsqrt-s") || __xar_case_k == sym("fmadd-s") || __xar_case_k == sym("fmsub-s") || __xar_case_k == sym("fcmp-s") || __xar_case_k == sym("fmov-ss") || __xar_case_k == sym("fcvt-ds") || __xar_case_k == sym("fcvt-sd") || __xar_case_k == sym("fcvt-sh") || __xar_case_k == sym("fcvt-hs") || __xar_case_k == sym("v-fcvtl-h") || __xar_case_k == sym("v-fcvtl2-h") || __xar_case_k == sym("v-fcvtn-h") || __xar_case_k == sym("v-fcvtn2-h") || __xar_case_k == sym("cnt-8b") || __xar_case_k == sym("addv-8b") || __xar_case_k == sym("v-mov") || __xar_case_k == sym("v-fcvtl") || __xar_case_k == sym("v-fcvtl2") || __xar_case_k == sym("v-sxtl") || __xar_case_k == sym("v-addp-d") || __xar_case_k == sym("v-faddp-d") || __xar_case_k == sym("v-dup-s") || __xar_case_k == sym("v-dup-d") || __xar_case_k == sym("v-movi0") || __xar_case_k == sym("fmov-di") || __xar_case_k == sym("v-add") || __xar_case_k == sym("v-sub") || __xar_case_k == sym("v-mul") || __xar_case_k == sym("v-mla") || __xar_case_k == sym("v-smin") || __xar_case_k == sym("v-smax") || __xar_case_k == sym("v-cmeq") || __xar_case_k == sym("v-cmgt") || __xar_case_k == sym("v-fadd") || __xar_case_k == sym("v-fsub") || __xar_case_k == sym("v-fmul") || __xar_case_k == sym("v-fdiv") || __xar_case_k == sym("v-fsqrt") || __xar_case_k == sym("v-fmla") || __xar_case_k == sym("v-fmls") || __xar_case_k == sym("v-fcmeq") || __xar_case_k == sym("v-fcmgt") || __xar_case_k == sym("v-orr") || __xar_case_k == sym("v-and") || __xar_case_k == sym("v-eor") || __xar_case_k == sym("v-bsl") || __xar_case_k == sym("v-rev32") || __xar_case_k == sym("v-sha1c") || __xar_case_k == sym("v-sha1p") || __xar_case_k == sym("v-sha1m") || __xar_case_k == sym("v-sha1su0") || __xar_case_k == sym("v-sha1h") || __xar_case_k == sym("v-sha1su1") || __xar_case_k == sym("v-sha256h") || __xar_case_k == sym("v-sha256h2") || __xar_case_k == sym("v-sha256su0") || __xar_case_k == sym("v-sha256su1") || __xar_case_k == sym("v-smull-h8") || __xar_case_k == sym("v-smull2-h8") || __xar_case_k == sym("v-smull-s4") || __xar_case_k == sym("v-smull2-s4") || __xar_case_k == sym("v-addp-s4") || __xar_case_k == sym("v-saddlp-s4") || __xar_case_k == sym("v-ushr") || __xar_case_k == sym("v-usra") || __xar_case_k == sym("v-addv") || __xar_case_k == sym("v-sminv") || __xar_case_k == sym("v-smaxv") || __xar_case_k == sym("v-dup-elt") {
        0
    } else if __xar_case_k == sym("movz") || __xar_case_k == sym("movn") || __xar_case_k == sym("adr-lbl") || __xar_case_k == sym("adr-lbl-add") || __xar_case_k == sym("adr-ldr-x") || __xar_case_k == sym("cset") || __xar_case_k == sym("mrs-cntvct") || __xar_case_k == sym("mrs-tpidr") || __xar_case_k == sym("mrs-ctr-el0") || __xar_case_k == sym("mrs-sysreg") || __xar_case_k == sym("fmov-xd") || __xar_case_k == sym("fmov-xs") || __xar_case_k == sym("fcvtzs-xd") || __xar_case_k == sym("v-umov-b") || __xar_case_k == sym("v-umov-h") || __xar_case_k == sym("v-umov-s") || __xar_case_k == sym("v-umov-d") || __xar_case_k == sym("v-smov-b") || __xar_case_k == sym("v-smov-h") || __xar_case_k == sym("v-smov-s") {
        al_wrap((xa_be_a64_peep_gbit(head(tail(ins))) << 29))
    } else if __xar_case_k == sym("movk") {
        xa_be_a64_peep_gbit(head(tail(ins)))
    } else if __xar_case_k == sym("mov-rr") || __xar_case_k == sym("mvn-r") || __xar_case_k == sym("neg-r") || __xar_case_k == sym("clz") || __xar_case_k == sym("rbit") || __xar_case_k == sym("rev") || __xar_case_k == sym("rev32") || __xar_case_k == sym("ror-i32") || __xar_case_k == sym("ror-i64") || __xar_case_k == sym("add-i") || __xar_case_k == sym("sub-i") || __xar_case_k == sym("add-i12") || __xar_case_k == sym("sub-i12") || __xar_case_k == sym("adds-i") || __xar_case_k == sym("subs-i") || __xar_case_k == sym("adds-i12") || __xar_case_k == sym("subs-i12") || __xar_case_k == sym("and-bm") || __xar_case_k == sym("and-bm0") || __xar_case_k == sym("orr-bm") || __xar_case_k == sym("orr-bm0") || __xar_case_k == sym("eor-bm") || __xar_case_k == sym("eor-bm0") || __xar_case_k == sym("ubfm") || __xar_case_k == sym("sbfm") || __xar_case_k == sym("ldr-x") || __xar_case_k == sym("ldur-x") || __xar_case_k == sym("ldr-w") || __xar_case_k == sym("ldur-w") || __xar_case_k == sym("ldrsw-x") || __xar_case_k == sym("ldursw-x") || __xar_case_k == sym("ldr-h") || __xar_case_k == sym("ldur-h") || __xar_case_k == sym("ldrsh-x") || __xar_case_k == sym("ldursh-x") || __xar_case_k == sym("ldr-b") || __xar_case_k == sym("ldur-b") || __xar_case_k == sym("ldrsb-x") || __xar_case_k == sym("ldursb-x") || __xar_case_k == sym("ldar-x") || __xar_case_k == sym("ldar-w") || __xar_case_k == sym("ldar-h") || __xar_case_k == sym("ldar-b") || __xar_case_k == sym("ldaxr-x") || __xar_case_k == sym("ldaxr-w") || __xar_case_k == sym("ldaxr-h") || __xar_case_k == sym("ldaxr-b") {
        (xa_be_a64_peep_gbit(nth(2, ins)) | al_wrap((xa_be_a64_peep_gbit(head(tail(ins))) << 29)))
    } else if __xar_case_k == sym("add-r") || __xar_case_k == sym("sub-r") || __xar_case_k == sym("adds-r") || __xar_case_k == sym("subs-r") || __xar_case_k == sym("add-ext") || __xar_case_k == sym("sub-ext") || __xar_case_k == sym("add-r-lsl") || __xar_case_k == sym("add-r-lsr") || __xar_case_k == sym("add-r-asr") || __xar_case_k == sym("sub-r-lsl") || __xar_case_k == sym("sub-r-lsr") || __xar_case_k == sym("sub-r-asr") || __xar_case_k == sym("and-r") || __xar_case_k == sym("bic-r") || __xar_case_k == sym("orr-r") || __xar_case_k == sym("eor-r") || __xar_case_k == sym("orn-r") || __xar_case_k == sym("and-r-lsl") || __xar_case_k == sym("and-r-lsr") || __xar_case_k == sym("and-r-asr") || __xar_case_k == sym("orr-r-lsl") || __xar_case_k == sym("orr-r-lsr") || __xar_case_k == sym("orr-r-asr") || __xar_case_k == sym("eor-r-lsl") || __xar_case_k == sym("eor-r-lsr") || __xar_case_k == sym("eor-r-asr") || __xar_case_k == sym("mul") || __xar_case_k == sym("smulh") || __xar_case_k == sym("umulh") || __xar_case_k == sym("sdiv") || __xar_case_k == sym("udiv") || __xar_case_k == sym("udiv32") || __xar_case_k == sym("lslv") || __xar_case_k == sym("lsrv") || __xar_case_k == sym("asrv") || __xar_case_k == sym("rorv") || __xar_case_k == sym("rorv32") || __xar_case_k == sym("csel") || __xar_case_k == sym("csinc") || __xar_case_k == sym("csinv") || __xar_case_k == sym("csneg") || __xar_case_k == sym("ldr-rx") || __xar_case_k == sym("ldr-rw") || __xar_case_k == sym("ldrsw-rx") || __xar_case_k == sym("ldr-rh") || __xar_case_k == sym("ldrsh-rx") || __xar_case_k == sym("ldr-rb") || __xar_case_k == sym("ldrsb-rx") || __xar_case_k == sym("stlxr-x") || __xar_case_k == sym("stlxr-w") || __xar_case_k == sym("stlxr-h") || __xar_case_k == sym("stlxr-b") {
        ((xa_be_a64_peep_gbit(nth(2, ins)) | xa_be_a64_peep_gbit(nth(3, ins))) | al_wrap((xa_be_a64_peep_gbit(head(tail(ins))) << 29)))
    } else if __xar_case_k == sym("casal-x") || __xar_case_k == sym("casal-w") || __xar_case_k == sym("casal-h") || __xar_case_k == sym("casal-b") {
        ((xa_be_a64_peep_gbit(head(tail(ins))) | (xa_be_a64_peep_gbit(nth(2, ins)) | xa_be_a64_peep_gbit(nth(3, ins)))) | al_wrap((xa_be_a64_peep_gbit(head(tail(ins))) << 29)))
    } else if __xar_case_k == sym("ldaddal-x") || __xar_case_k == sym("ldaddal-w") || __xar_case_k == sym("ldaddal-h") || __xar_case_k == sym("ldaddal-b") || __xar_case_k == sym("swpal-x") || __xar_case_k == sym("swpal-w") || __xar_case_k == sym("swpal-h") || __xar_case_k == sym("swpal-b") || __xar_case_k == sym("ldsetal-x") || __xar_case_k == sym("ldsetal-w") || __xar_case_k == sym("ldclral-x") || __xar_case_k == sym("ldclral-w") {
        ((xa_be_a64_peep_gbit(head(tail(ins))) | xa_be_a64_peep_gbit(nth(3, ins))) | al_wrap((xa_be_a64_peep_gbit(nth(2, ins)) << 29)))
    } else if __xar_case_k == sym("madd") || __xar_case_k == sym("msub") {
        ((xa_be_a64_peep_gbit(nth(2, ins)) | (xa_be_a64_peep_gbit(nth(3, ins)) | xa_be_a64_peep_gbit(nth(4, ins)))) | al_wrap((xa_be_a64_peep_gbit(head(tail(ins))) << 29)))
    } else if __xar_case_k == sym("cmp-i") || __xar_case_k == sym("cmn-i") || __xar_case_k == sym("cmp-i12") || __xar_case_k == sym("cmn-i12") || __xar_case_k == sym("ccmp-i") || __xar_case_k == sym("tst-bm") || __xar_case_k == sym("tst-bm0") || __xar_case_k == sym("cbz") || __xar_case_k == sym("cbnz") || __xar_case_k == sym("cbz-far") || __xar_case_k == sym("cbnz-far") || __xar_case_k == sym("tbz") || __xar_case_k == sym("tbnz") || __xar_case_k == sym("tbz-far") || __xar_case_k == sym("tbnz-far") || __xar_case_k == sym("dc-cvau") || __xar_case_k == sym("dc-cvac") || __xar_case_k == sym("dc-civac") || __xar_case_k == sym("dc-ivac") || __xar_case_k == sym("ic-ivau") || __xar_case_k == sym("msr-tpidr") || __xar_case_k == sym("msr-sysreg") || __xar_case_k == sym("br") {
        xa_be_a64_peep_gbit(head(tail(ins)))
    } else if __xar_case_k == sym("cmp-r") || __xar_case_k == sym("cmp-r-asr63") || __xar_case_k == sym("cmp-r-lsl") || __xar_case_k == sym("cmp-r-lsr") || __xar_case_k == sym("cmp-r-asr") || __xar_case_k == sym("tst-r") || __xar_case_k == sym("tst-r-lsl") || __xar_case_k == sym("tst-r-lsr") || __xar_case_k == sym("tst-r-asr") || __xar_case_k == sym("str-x") || __xar_case_k == sym("stur-x") || __xar_case_k == sym("str-w") || __xar_case_k == sym("stur-w") || __xar_case_k == sym("str-h") || __xar_case_k == sym("stur-h") || __xar_case_k == sym("str-b") || __xar_case_k == sym("stur-b") || __xar_case_k == sym("stlr-x") || __xar_case_k == sym("stlr-w") || __xar_case_k == sym("stlr-h") || __xar_case_k == sym("stlr-b") {
        (xa_be_a64_peep_gbit(head(tail(ins))) | xa_be_a64_peep_gbit(nth(2, ins)))
    } else if __xar_case_k == sym("cmp-sp") || __xar_case_k == sym("fmov-dx") || __xar_case_k == sym("fmov-sx") || __xar_case_k == sym("scvtf-dx") || __xar_case_k == sym("ldr-d") || __xar_case_k == sym("ldur-d") || __xar_case_k == sym("ldr-s") || __xar_case_k == sym("ldur-s") || __xar_case_k == sym("ldr-q") || __xar_case_k == sym("ldur-q") || __xar_case_k == sym("str-d") || __xar_case_k == sym("stur-d") || __xar_case_k == sym("str-s") || __xar_case_k == sym("stur-s") || __xar_case_k == sym("str-q") || __xar_case_k == sym("stur-q") {
        xa_be_a64_peep_gbit(nth(2, ins))
    } else if __xar_case_k == sym("ldr-rd") || __xar_case_k == sym("ldr-rs") || __xar_case_k == sym("ldr-rq") || __xar_case_k == sym("str-rd") || __xar_case_k == sym("str-rs") || __xar_case_k == sym("str-rq") {
        (xa_be_a64_peep_gbit(nth(2, ins)) | xa_be_a64_peep_gbit(nth(3, ins)))
    } else if __xar_case_k == sym("str-rx") || __xar_case_k == sym("str-rw") || __xar_case_k == sym("str-rh") || __xar_case_k == sym("str-rb") {
        (xa_be_a64_peep_gbit(head(tail(ins))) | (xa_be_a64_peep_gbit(nth(2, ins)) | xa_be_a64_peep_gbit(nth(3, ins))))
    } else if __xar_case_k == sym("adr-str-x") {
        (xa_be_a64_peep_gbit(head(tail(ins))) | al_wrap((xa_be_a64_peep_gbit(nth(2, ins)) << 29)))
    } else if __xar_case_k == sym("ldp-off") {
        (xa_be_a64_peep_gbit(nth(3, ins)) | al_wrap(((xa_be_a64_peep_gbit(head(tail(ins))) | xa_be_a64_peep_gbit(nth(2, ins))) << 29)))
    } else if __xar_case_k == sym("ldp-post") {
        (xa_be_a64_peep_gbit(nth(3, ins)) | al_wrap(((xa_be_a64_peep_gbit(head(tail(ins))) | (xa_be_a64_peep_gbit(nth(2, ins)) | xa_be_a64_peep_gbit(nth(3, ins)))) << 29)))
    } else if __xar_case_k == sym("stp-off") || __xar_case_k == sym("stp-pre") {
        (xa_be_a64_peep_gbit(head(tail(ins))) | (xa_be_a64_peep_gbit(nth(2, ins)) | xa_be_a64_peep_gbit(nth(3, ins))))
    } else if __xar_case_k == sym("stp-d-off") || __xar_case_k == sym("ldp-d-off") || __xar_case_k == sym("stp-q-off") || __xar_case_k == sym("ldp-q-off") || __xar_case_k == sym("v-dup-gpr") {
        xa_be_a64_peep_gbit(nth(3, ins))
    } else if __xar_case_k == sym("bl") {
        let lbl = head(tail(ins));
        let v = if ((!call_use_m.is_none()) && call_use_m.contains_key(lbl)) {
            call_use_m.get(lbl)
        } else {
            None
        };
        let dmask = (if pairp(v) { al_wrap((tail(v) << 29)) } else { 140736951484416 });
        (xa_be_a64_peep_bl_use(lbl, bl_use, trap_live, call_use_m) | dmask)
    } else if __xar_case_k == sym("blr") {
        ((bl_use | xa_be_a64_peep_gbit(head(tail(ins)))) | 140736951484416)
    } else if __xar_case_k == sym("svc") {
        536871231
    } else {
        536870911
    }
}

/// Check whether `ins` is a pure single-GPR-defining instruction safe to delete when its destination `0..25` is dead.
pub fn xa_be_a64_peep_pure_dce_p(ins: Val) -> Val {
    let op = head(ins);
    let __xar_case_k = op;
    if __xar_case_k == sym("mov-rr") || __xar_case_k == sym("movz") || __xar_case_k == sym("movn") || __xar_case_k == sym("movk") || __xar_case_k == sym("add-i") || __xar_case_k == sym("sub-i") || __xar_case_k == sym("add-i12") || __xar_case_k == sym("sub-i12") || __xar_case_k == sym("add-r") || __xar_case_k == sym("sub-r") || __xar_case_k == sym("add-r-lsl") || __xar_case_k == sym("add-r-lsr") || __xar_case_k == sym("add-r-asr") || __xar_case_k == sym("sub-r-lsl") || __xar_case_k == sym("sub-r-lsr") || __xar_case_k == sym("sub-r-asr") || __xar_case_k == sym("and-r") || __xar_case_k == sym("bic-r") || __xar_case_k == sym("orr-r") || __xar_case_k == sym("eor-r") || __xar_case_k == sym("orn-r") || __xar_case_k == sym("and-r-lsl") || __xar_case_k == sym("and-r-lsr") || __xar_case_k == sym("and-r-asr") || __xar_case_k == sym("orr-r-lsl") || __xar_case_k == sym("orr-r-lsr") || __xar_case_k == sym("orr-r-asr") || __xar_case_k == sym("eor-r-lsl") || __xar_case_k == sym("eor-r-lsr") || __xar_case_k == sym("eor-r-asr") || __xar_case_k == sym("and-bm") || __xar_case_k == sym("and-bm0") || __xar_case_k == sym("orr-bm") || __xar_case_k == sym("orr-bm0") || __xar_case_k == sym("eor-bm") || __xar_case_k == sym("eor-bm0") || __xar_case_k == sym("mul") || __xar_case_k == sym("smulh") || __xar_case_k == sym("umulh") || __xar_case_k == sym("madd") || __xar_case_k == sym("msub") || __xar_case_k == sym("lslv") || __xar_case_k == sym("lsrv") || __xar_case_k == sym("asrv") || __xar_case_k == sym("rorv") || __xar_case_k == sym("rorv32") || __xar_case_k == sym("ror-i32") || __xar_case_k == sym("ror-i64") || __xar_case_k == sym("ubfm") || __xar_case_k == sym("sbfm") || __xar_case_k == sym("rbit") || __xar_case_k == sym("clz") || __xar_case_k == sym("rev") || __xar_case_k == sym("rev32") || __xar_case_k == sym("neg-r") || __xar_case_k == sym("mvn-r") || __xar_case_k == sym("cset") || __xar_case_k == sym("csel") || __xar_case_k == sym("csinc") || __xar_case_k == sym("csinv") || __xar_case_k == sym("csneg") || __xar_case_k == sym("adr-lbl") || __xar_case_k == sym("adr-lbl-add") || __xar_case_k == sym("fmov-xd") || __xar_case_k == sym("fmov-xs") || __xar_case_k == sym("fcvtzs-xd") || __xar_case_k == sym("v-umov-b") || __xar_case_k == sym("v-umov-h") || __xar_case_k == sym("v-umov-s") || __xar_case_k == sym("v-umov-d") || __xar_case_k == sym("v-smov-b") || __xar_case_k == sym("v-smov-h") || __xar_case_k == sym("v-smov-s") {
        let d = nth(1, ins);
        ((d >= 0) && (d <= 25))
    } else {
        None
    }
}

/// Check whether `ins` can be retargeted to a new destination GPR `0..25` by replacing `(nth 1 ins)` (never `x26..x28`).
pub fn xa_be_a64_peep_retargetable_p(ins: Val) -> Val {
    let op = head(ins);
    let __xar_case_k = op;
    if __xar_case_k == sym("mov-rr") || __xar_case_k == sym("movz") || __xar_case_k == sym("movn") || __xar_case_k == sym("add-i") || __xar_case_k == sym("sub-i") || __xar_case_k == sym("add-i12") || __xar_case_k == sym("sub-i12") || __xar_case_k == sym("adds-i") || __xar_case_k == sym("subs-i") || __xar_case_k == sym("adds-i12") || __xar_case_k == sym("subs-i12") || __xar_case_k == sym("add-r") || __xar_case_k == sym("sub-r") || __xar_case_k == sym("adds-r") || __xar_case_k == sym("subs-r") || __xar_case_k == sym("add-r-lsl") || __xar_case_k == sym("add-r-lsr") || __xar_case_k == sym("add-r-asr") || __xar_case_k == sym("sub-r-lsl") || __xar_case_k == sym("sub-r-lsr") || __xar_case_k == sym("sub-r-asr") || __xar_case_k == sym("and-r") || __xar_case_k == sym("bic-r") || __xar_case_k == sym("orr-r") || __xar_case_k == sym("eor-r") || __xar_case_k == sym("orn-r") || __xar_case_k == sym("and-r-lsl") || __xar_case_k == sym("and-r-lsr") || __xar_case_k == sym("and-r-asr") || __xar_case_k == sym("orr-r-lsl") || __xar_case_k == sym("orr-r-lsr") || __xar_case_k == sym("orr-r-asr") || __xar_case_k == sym("eor-r-lsl") || __xar_case_k == sym("eor-r-lsr") || __xar_case_k == sym("eor-r-asr") || __xar_case_k == sym("and-bm") || __xar_case_k == sym("and-bm0") || __xar_case_k == sym("orr-bm") || __xar_case_k == sym("orr-bm0") || __xar_case_k == sym("eor-bm") || __xar_case_k == sym("eor-bm0") || __xar_case_k == sym("mul") || __xar_case_k == sym("smulh") || __xar_case_k == sym("umulh") || __xar_case_k == sym("sdiv") || __xar_case_k == sym("udiv") || __xar_case_k == sym("udiv32") || __xar_case_k == sym("madd") || __xar_case_k == sym("msub") || __xar_case_k == sym("lslv") || __xar_case_k == sym("lsrv") || __xar_case_k == sym("asrv") || __xar_case_k == sym("rorv") || __xar_case_k == sym("rorv32") || __xar_case_k == sym("ror-i32") || __xar_case_k == sym("ror-i64") || __xar_case_k == sym("ubfm") || __xar_case_k == sym("sbfm") || __xar_case_k == sym("rbit") || __xar_case_k == sym("clz") || __xar_case_k == sym("rev") || __xar_case_k == sym("rev32") || __xar_case_k == sym("neg-r") || __xar_case_k == sym("mvn-r") || __xar_case_k == sym("cset") || __xar_case_k == sym("csel") || __xar_case_k == sym("csinc") || __xar_case_k == sym("csinv") || __xar_case_k == sym("csneg") || __xar_case_k == sym("adr-lbl") || __xar_case_k == sym("adr-lbl-add") || __xar_case_k == sym("adr-ldr-x") || __xar_case_k == sym("fmov-xd") || __xar_case_k == sym("fmov-xs") || __xar_case_k == sym("fcvtzs-xd") || __xar_case_k == sym("v-umov-b") || __xar_case_k == sym("v-umov-h") || __xar_case_k == sym("v-umov-s") || __xar_case_k == sym("v-umov-d") || __xar_case_k == sym("v-smov-b") || __xar_case_k == sym("v-smov-h") || __xar_case_k == sym("v-smov-s") || __xar_case_k == sym("ldr-x") || __xar_case_k == sym("ldur-x") || __xar_case_k == sym("ldr-w") || __xar_case_k == sym("ldur-w") || __xar_case_k == sym("ldrsw-x") || __xar_case_k == sym("ldursw-x") || __xar_case_k == sym("ldr-h") || __xar_case_k == sym("ldur-h") || __xar_case_k == sym("ldrsh-x") || __xar_case_k == sym("ldursh-x") || __xar_case_k == sym("ldr-b") || __xar_case_k == sym("ldur-b") || __xar_case_k == sym("ldrsb-x") || __xar_case_k == sym("ldursb-x") || __xar_case_k == sym("ldr-rx") || __xar_case_k == sym("ldr-rw") || __xar_case_k == sym("ldrsw-rx") || __xar_case_k == sym("ldr-rh") || __xar_case_k == sym("ldrsh-rx") || __xar_case_k == sym("ldr-rb") || __xar_case_k == sym("ldrsb-rx") {
        let d = nth(1, ins);
        ((d >= 0) && (d <= 25))
    } else {
        None
    }
}

/// Partition `ir` into basic blocks `(bid rev-insns buse bdef succ-lbls exit-live fallthrough-p)`,
/// computing `buse`/`bdef` incrementally in one pass and tracking local `adr-lbl` (catch handlers) without a pre-scan.
/// When `raw-mv-p` is true, `(ret)` always preserves `x0..x7` (`536346879`) even if `(str-x 31 28 224)` ran earlier.
pub fn xa_be_a64_peep_split_blks_ex(xs: Val, bid: Val, cur_rev: Val, cur_nonlbl: Val, seen_clr: Val, buse: Val, bdef: Val, bl_use: Val, trap_live: Val, call_use_m: Val, raw_mv_p: Val, has_ladr: Val, lbl_m: Val, acc: Val) -> Val {
    if xs.is_none() {
        let acc1 = if cur_rev.is_none() {
            acc
        } else {
            cons(vec![bid, cur_rev, buse, bdef, None, 536870911, None], acc)
        };
        vec![acc1, lbl_m, has_ladr]
    } else {
        let ins = head(xs);
        let r1 = tail(xs);
        let op = head(ins);
        let __xar_case_k = op;
        if __xar_case_k == sym("lbl") {
            let l = nth(1, ins);
            if al_truthy(&(cur_nonlbl)) {
                let nbid = al_wrap((bid + 1));
                xa_be_a64_peep_split_blks_ex(r1, nbid, vec![ins], None, None, 0, 0, bl_use, trap_live, call_use_m, raw_mv_p, has_ladr, map_put(lbl_m, l, nbid), cons(vec![bid, cur_rev, buse, bdef, None, 0, true], acc))
            } else {
                xa_be_a64_peep_split_blks_ex(r1, bid, cons(ins, cur_rev), None, seen_clr, buse, bdef, bl_use, trap_live, call_use_m, raw_mv_p, has_ladr, map_put(lbl_m, l, bid), acc)
            }
        } else if __xar_case_k == sym("b") || __xar_case_k == sym("b-far") {
            xa_be_a64_peep_split_blks_ex(r1, al_wrap((bid + 1)), None, None, None, 0, 0, bl_use, trap_live, call_use_m, raw_mv_p, has_ladr, lbl_m, cons(vec![bid, cons(ins, cur_rev), buse, bdef, vec![nth(1, ins)], 0, None], acc))
        } else if __xar_case_k == sym("bcond") || __xar_case_k == sym("bcond-far") || __xar_case_k == sym("cbz") || __xar_case_k == sym("cbz-far") || __xar_case_k == sym("cbnz") || __xar_case_k == sym("cbnz-far") || __xar_case_k == sym("tbz") || __xar_case_k == sym("tbz-far") || __xar_case_k == sym("tbnz") || __xar_case_k == sym("tbnz-far") {
            let ud = xa_be_a64_peep_live_ud(ins, bl_use, trap_live, call_use_m);
            let buse1 = (buse | ((ud & 536870911) & (536870911 ^ bdef)));
            let tgt = if (al_eq(op, sym("tbz")) ||
                    al_eq(op, sym("tbz-far")) ||
                    al_eq(op, sym("tbnz")) ||
                    al_eq(op, sym("tbnz-far"))) {
                nth(3, ins)
            } else {
                nth(2, ins)
            };
            xa_be_a64_peep_split_blks_ex(r1, al_wrap((bid + 1)), None, None, None, 0, 0, bl_use, trap_live, call_use_m, raw_mv_p, has_ladr, lbl_m, cons(vec![bid, cons(ins, cur_rev), buse1, bdef, vec![tgt], 0, true], acc))
        } else if __xar_case_k == sym("ret") {
            let ex = (if (al_truthy(&(seen_clr)) && (!al_truthy(&(raw_mv_p)))) { 536346625 } else { 536346879 });
            xa_be_a64_peep_split_blks_ex(r1, al_wrap((bid + 1)), None, None, None, 0, 0, bl_use, trap_live, call_use_m, raw_mv_p, has_ladr, lbl_m, cons(vec![bid, cons(ins, cur_rev), buse, bdef, None, ex, None], acc))
        } else if __xar_case_k == sym("brk") {
            xa_be_a64_peep_split_blks_ex(r1, al_wrap((bid + 1)), None, None, None, 0, 0, bl_use, trap_live, call_use_m, raw_mv_p, has_ladr, lbl_m, cons(vec![bid, cons(ins, cur_rev), buse, bdef, None, 0, None], acc))
        } else if __xar_case_k == sym("br") {
            let u = xa_be_a64_peep_gbit(nth(1, ins));
            let buse1 = (buse | (u & (536870911 ^ bdef)));
            xa_be_a64_peep_split_blks_ex(r1, al_wrap((bid + 1)), None, None, None, 0, 0, bl_use, trap_live, call_use_m, raw_mv_p, has_ladr, lbl_m, cons(vec![bid, cons(ins, cur_rev), buse1, bdef, None, 536870911, None], acc))
        } else {
            let ud = xa_be_a64_peep_live_ud(ins, bl_use, trap_live, call_use_m);
            let u = (ud & 536870911);
            let d = (ud >> 29);
            let buse1 = (buse | (u & (536870911 ^ bdef)));
            let bdef1 = (bdef | d);
            let ladr1 = if al_truthy(&(has_ladr)) {
                has_ladr
            } else {
                al_or(
                    (if al_eq(op, sym("adr-lbl")) { xa_be_a64_peep_local_lbl_p(nth(2, ins)) } else { None }),
                    || if (al_eq(op, sym("bl")) || al_eq(op, sym("u64-lbl")) || al_eq(op, sym("addr"))) {
                        xa_be_a64_peep_local_lbl_p(head(tail(ins)))
                    } else {
                        None
                    }
                )
            };
            let sc1 = (if (al_eq(op, sym("str-x")) && (nth(2, ins) == 28) && (nth(3, ins) == 224)) { (nth(1, ins) == 31) } else { (if (al_eq(op, sym("bl")) || al_eq(op, sym("blr"))) { None } else { seen_clr }) });
            xa_be_a64_peep_split_blks_ex(r1, bid, cons(ins, cur_rev), true, sc1, buse1, bdef1, bl_use, trap_live, call_use_m, raw_mv_p, ladr1, lbl_m, acc)
        }
    }
}

/// Legacy single-ABI wrapper for `xa-be-a64-peep-split-blks-ex` (`raw-mv-p = nil`).
pub fn xa_be_a64_peep_split_blks(xs: Val, bid: Val, cur_rev: Val, cur_nonlbl: Val, seen_clr: Val, buse: Val, bdef: Val, bl_use: Val, trap_live: Val, call_use_m: Val, has_ladr: Val, lbl_m: Val, acc: Val) -> Val {
    xa_be_a64_peep_split_blks_ex(xs, bid, cur_rev, cur_nonlbl, seen_clr, buse, bdef, bl_use, trap_live, call_use_m, None, has_ladr, lbl_m, acc)
}

