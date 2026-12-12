// [Alien pure view (rust) | 63 fns, 0 structs | 0 effectful]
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
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

/// Regression: GPR moves to or from the 16-byte FP parcopy temps (`mem-16tmp`/`mem-simd`) lower to 8-byte `ldur`/`stur`
/// instead of being dropped, so mixed GPR/FP cycles closed through shared raw slots deliver every value.
pub fn xa_be_a64_parcopy_mixed_selftest() -> Val {
    let fr = vec![
        sym("a64-frame"),
        None,
        None,
        0,
        0,
        0,
        0,
        None,
        None,
        None,
        None,
        map_put(map_put(HashMap::new(), 0, -96), 1, -104),
        -32,
        -48,
        -64,
        -80,
        112,
        HashMap::new(),
        None,
        HashMap::new(),
        None,
        None,
        None,
        None,
        None,
        HashMap::new()
    ];
    let s0 = vec![None, None, None];
    let c1 = vec![cons("d3", vec![sym("raw-slot"), 0]), cons(vec![sym("raw-slot"), 0], "x5"), cons("x5", "d3")];
    let c2 = vec![cons("x5", vec![sym("raw-slot"), 0]), cons(vec![sym("raw-slot"), 0], "d3"), cons("d3", "x5")];
    let c3 = vec![
        cons("x5", vec![sym("raw-slot"), 1]),
        cons(vec![sym("raw-slot"), 1], "d2"),
        cons("d2", vec![sym("raw-slot"), 0]),
        cons(vec![sym("raw-slot"), 0], "x5"),
        cons("x6", "x7"),
        cons("x7", "x6")
    ];
    if (head(xa_be_a64_mov_xloc(cons(sym("gpr"), 5), cons(sym("mem-16tmp"), -32), fr, s0)) == vec![vec![sym("ldur-x"), 5, 29, -32]]) {
        if (head(xa_be_a64_mov_xloc(cons(sym("mem-16tmp"), -48), cons(sym("gpr"), 6), fr, s0)) == vec![vec![sym("stur-x"), 6, 29, -48]]) {
            if (head(xa_be_a64_mov_xloc(cons(sym("gpr"), 7), cons(sym("mem-simd"), -64), fr, s0)) == vec![vec![sym("ldur-x"), 7, 29, -64]]) {
                if (head(xa_be_a64_mov_xloc(cons(sym("mem-simd"), -80), cons(sym("gpr"), 8), fr, s0)) == vec![vec![sym("stur-x"), 8, 29, -80]]) {
                    if al_truthy(&(xa_be_a64_pcmix_run(c1, fr))) {
                        (if al_truthy(&(xa_be_a64_pcmix_run(c2, fr))) { xa_be_a64_pcmix_run(c3, fr) } else { None })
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

/// Peephole a single `and-bm x9, x10, #1; cmp x9, #0` test followed by `tail` (and a `.Lc0` flag-dead exit).
pub fn xa_be_a64_cmp0_tst_case(tail_2: Val) -> Val {
    xa_be_a64_peephole(
        append(
            vec![vec![sym("lbl"), "cmp0_fn"], vec![sym("and-bm"), 9, 10, 0, 0], vec![sym("cmp-i"), 9, 0]],
            tail_2
        )
    )
}

/// Regression: the forward pass drops label 34's repeated `cmp x9, x23` (its only edge already set those flags), so
/// the backward pass must keep `lsl + cmp + b.le 34` unfused: a swapped `cmp-r-lsl` would invert what 34's reader sees.
pub fn xa_be_a64_shcmp_reuse_selftest() -> Val {
    let out = xa_be_a64_peephole(
        vec![
            vec![sym("lbl"), "shcmp_reuse"],
            vec![sym("ldur-x"), 4, 19, 3],
            vec![sym("ubfm"), 9, 4, 61, 60],
            vec![sym("cmp-r"), 9, 23],
            vec![sym("bcond"), "le", 34],
            vec![sym("movn"), 0, 63, 0],
            vec![sym("b"), 44],
            vec![sym("lbl"), 34],
            vec![sym("cmp-r"), 9, 23],
            vec![sym("bcond"), "lt", 35],
            vec![sym("movn"), 0, 31, 0],
            vec![sym("b"), 44],
            vec![sym("lbl"), 35],
            vec![sym("movz"), 0, 8, 0],
            vec![sym("lbl"), 44],
            vec![sym("ret")]
        ]
    );
    if ((!(al_truthy(&(xa_be_a64_ir_has_op_p(out, sym("cmp-r-lsl")))))) &&
        al_truthy(&(xa_be_a64_ir_has_exact_op_p(out, vec![sym("cmp-r"), 9, 23]))) &&
        al_truthy(&(xa_be_a64_ir_has_exact_op_p(out, vec![sym("bcond"), "le", 34])))) {
        true
    } else {
        panic!("{}", concat("a64 shifted-compare flag-reuse selftest failed: ", format_sexp(out)));
    }
}

/// Regression: `and-bm d; cmp-i d 0` -> `tst-bm` clears C (cmp #0 leaves C=1), so it must not fire before a
/// carry-dependent reader (b.hi/b.ls/b.hs/b.lo, cset/csel) or a branch whose local target reads the flags.
pub fn xa_be_a64_cmp0_tst_selftest() -> Val {
    let exit_tail = vec![
        vec![sym("movz"), 0, 1, 0],
        vec![sym("ret")],
        vec![sym("lbl"), ".Lc0"],
        vec![sym("movz"), 0, 2, 0],
        vec![sym("ret")]
    ];
    let r_hi = xa_be_a64_cmp0_tst_case(cons(vec![sym("bcond"), "hi", ".Lc0"], exit_tail));
    let r_ls = xa_be_a64_cmp0_tst_case(cons(vec![sym("bcond"), "ls", ".Lc0"], exit_tail));
    let r_hs = xa_be_a64_cmp0_tst_case(cons(vec![sym("bcond"), "hs", ".Lc0"], exit_tail));
    let r_lo = xa_be_a64_cmp0_tst_case(cons(vec![sym("bcond"), "lo", ".Lc0"], exit_tail));
    let r_cset = xa_be_a64_cmp0_tst_case(vec![vec![sym("cset"), 0, "hs"], vec![sym("ret")]]);
    let r_csel = xa_be_a64_cmp0_tst_case(vec![vec![sym("csel"), 0, 1, 2, "hi"], vec![sym("ret")]]);
    let r_tgt = xa_be_a64_cmp0_tst_case(vec![
        vec![sym("bcond"), "gt", ".Lc1"],
        vec![sym("movz"), 0, 1, 0],
        vec![sym("ret")],
        vec![sym("lbl"), ".Lc1"],
        vec![sym("cset"), 0, "hi"],
        vec![sym("ret")]
    ]);
    let r_gt = xa_be_a64_cmp0_tst_case(cons(vec![sym("bcond"), "gt", ".Lc0"], exit_tail));
    let r_cs_ne = xa_be_a64_cmp0_tst_case(vec![vec![sym("cset"), 0, "ne"], vec![sym("ret")]]);
    let bad = (if al_truthy(&(xa_be_a64_ir_has_op_p(r_hi, sym("tst-bm")))) { sym("hi") } else { (if al_truthy(&(xa_be_a64_ir_has_op_p(r_ls, sym("tst-bm")))) { sym("ls") } else { (if al_truthy(&(xa_be_a64_ir_has_op_p(r_hs, sym("tst-bm")))) { sym("hs") } else { (if al_truthy(&(xa_be_a64_ir_has_op_p(r_lo, sym("tst-bm")))) { sym("lo") } else { (if al_truthy(&(xa_be_a64_ir_has_op_p(r_cset, sym("tst-bm")))) { sym("cset-hs") } else { (if al_truthy(&(xa_be_a64_ir_has_op_p(r_csel, sym("tst-bm")))) { sym("csel-hi") } else { (if al_truthy(&(xa_be_a64_ir_has_op_p(r_tgt, sym("tst-bm")))) { sym("target-hi") } else { (if (!(al_truthy(&(xa_be_a64_ir_has_exact_op_p(r_gt, vec![sym("tst-bm"), 10, 0, 0]))))) { sym("gt-fold") } else { (if (!(r_cs_ne == vec![vec![sym("lbl"), "cmp0_fn"], vec![sym("and-bm"), 0, 10, 0, 0], vec![sym("ret")]])) { sym("cset-ne-fold") } else { None }) }) }) }) }) }) }) }) });
    if bad.is_none() {
        true
    } else {
        panic!("{}", concat("a64 cmp0->tst carry selftest failed: ", format_sexp(vec![bad, r_hi, r_ls, r_hs, r_lo, r_cset, r_csel, r_tgt, r_gt, r_cs_ne])));
    }
}

/// Add one write to each of `k` consecutive 8-byte frame slots starting at offset `off` in the write-count map `m`.
pub fn xa_be_a64_r11_nil_bump(m: Val, off: Val, k: Val) -> Val {
    if (k <= 0) {
        m
    } else {
        let c = m.get(off);
        xa_be_a64_r11_nil_bump(map_put(m, off, (if c.is_none() { 1 } else { al_wrap((c + 1)) })), al_wrap((off + 8)), al_wrap((k - 1)))
    }
}

/// Record the slots one entry nil-init store writes for nil GPR `nreg` and address scratch `areg` (`16`/`17`);
/// returns `(cons m abase)`, or nil for a form, register or out-of-range immediate the prologue must never emit.
// local
fn xa_be_a64_r11_nil_mark_reg(ins: Val, m: Val, abase: Val, nreg: Val, areg: Val) -> Val {
    let op = head(ins);
    if (al_eq(op, sym("stur-x")) &&
        (nth(1, ins) == nreg) &&
        (nth(2, ins) == 29) &&
        (nth(3, ins) >= -256) &&
        (nth(3, ins) <= 255)) {
        cons(xa_be_a64_r11_nil_bump(m, nth(3, ins), 1), abase)
    } else if (al_eq(op, sym("stp-off")) &&
        (nth(1, ins) == nreg) &&
        (nth(2, ins) == nreg) &&
        (nth(3, ins) == 29) &&
        (nth(4, ins) >= -64) &&
        (nth(4, ins) <= 63)) {
        cons(xa_be_a64_r11_nil_bump(m, al_wrap((nth(4, ins) * 8)), 2), abase)
    } else if (al_eq(op, sym("stp-q-off")) &&
        (nth(1, ins) == 31) &&
        (nth(2, ins) == 31) &&
        (nth(3, ins) == 29) &&
        (nth(4, ins) >= -64) &&
        (nth(4, ins) <= 63)) {
        cons(xa_be_a64_r11_nil_bump(m, al_wrap((nth(4, ins) * 16)), 4), abase)
    } else if (al_eq(op, sym("sub-i")) && (nth(1, ins) == areg) && (nth(2, ins) == 29)) {
        cons(m, al_wrap((0 - nth(3, ins))))
    } else if (al_eq(op, sym("str-x")) &&
        (nth(1, ins) == nreg) &&
        (nth(2, ins) == areg) &&
        (!abase.is_none())) {
        cons(xa_be_a64_r11_nil_bump(m, al_wrap((abase + nth(3, ins))), 1), abase)
    } else {
        None
    }
}

/// Record the slots one entry nil-init store writes, tracking the `x17 = x29 - k` base of large offsets; returns
/// `(cons m x17)`, or nil for a form, register or out-of-range immediate the prologue must never emit.
pub fn xa_be_a64_r11_nil_mark(ins: Val, m: Val, x17: Val) -> Val {
    xa_be_a64_r11_nil_mark_reg(ins, m, x17, 16, 17)
}

/// Walk emitted nil-init instructions for nil GPR `nreg` and address scratch `areg`, requiring broadcast before `stp-q`.
// local
fn xa_be_a64_r11_nil_walk_reg(xs: Val, m: Val, abase: Val, dup: Val, nreg: Val, areg: Val) -> Val {
    if xs.is_none() {
        m
    } else if (head(xs) == vec![sym("v-dup-gpr"), sym("d2"), 31, nreg]) {
        xa_be_a64_r11_nil_walk_reg(tail(xs), m, abase, true, nreg, areg)
    } else if (al_eq(head(head(xs)), sym("stp-q-off")) && (!al_truthy(&(dup)))) {
        None
    } else {
        let r = xa_be_a64_r11_nil_mark_reg(head(xs), m, abase, nreg, areg);
        if r.is_none() {
            None
        } else {
            xa_be_a64_r11_nil_walk_reg(tail(xs), head(r), tail(r), dup, nreg, areg)
        }
    }
}

/// Walk emitted nil-init instructions in order, requiring the nil broadcast before any vector pair store.
/// Returns the slot write-count map, or nil when any instruction is rejected.
pub fn xa_be_a64_r11_nil_walk(xs: Val, m: Val, x17: Val, dup: Val) -> Val {
    xa_be_a64_r11_nil_walk_reg(xs, m, x17, dup, 16, 17)
}

/// True when counted slots `idx..lim-1` each have exactly one write in `m`.
pub fn xa_be_a64_r11_nil_once_p(m: Val, idx: Val, lim: Val) -> Val {
    if (idx >= lim) {
        true
    } else if (m.get(xa_be_a64_gc_slot_off(idx)) == 1) {
        xa_be_a64_r11_nil_once_p(m, al_wrap((idx + 1)), lim)
    } else {
        None
    }
}

/// True when nil initialization of slots `idx..lim-1` (both `x16` and `x17` nil-register paths) writes each slot once
/// and nothing else: no `N % 4` tail is missed and no store lands past the counted frame.
pub fn xa_be_a64_r11_nil_exact_p(idx: Val, lim: Val) -> Val {
    let m16 = xa_be_a64_r11_nil_walk_reg(reverse(nth(0, xa_be_a64_init_nil_slots(idx, lim, vec![None, None, None]))), HashMap::new(), None, None, 16, 17);
    let m17 = xa_be_a64_r11_nil_walk_reg(reverse(nth(0, xa_be_a64_init_nil_slots_reg(17, idx, lim, vec![None, None, None]))), HashMap::new(), None, None, 17, 16);
    if (!m16.is_none()) {
        if (m16.len() == al_wrap((lim - idx))) {
            if al_truthy(&(xa_be_a64_r11_nil_once_p(m16, idx, lim))) {
                if (!m17.is_none()) {
                    if (m17.len() == al_wrap((lim - idx))) {
                        xa_be_a64_r11_nil_once_p(m17, idx, lim)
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

/// Check every root-slot start `idx..9` against every frame size from `lim` through 140 (past the 127-slot imm7 edge).
pub fn xa_be_a64_r11_nil_sweep(idx: Val, lim: Val) -> Val {
    if (idx > 9) {
        true
    } else if (lim > 140) {
        xa_be_a64_r11_nil_sweep(al_wrap((idx + 1)), al_wrap((idx + 1)))
    } else if al_truthy(&(xa_be_a64_r11_nil_exact_p(idx, lim))) {
        xa_be_a64_r11_nil_sweep(idx, al_wrap((lim + 1)))
    } else {
        None
    }
}

/// Build `n` placeholder instructions so latch-search bounds can be exercised.
pub fn xa_be_a64_r11_nops(n: Val, acc: Val) -> Val {
    if (n <= 0) {
        acc
    } else {
        xa_be_a64_r11_nops(al_wrap((n - 1)), cons(vec![sym("nop")], acc))
    }
}

/// Exercise branch-to-select acceptance for every arm form and each rejection guard (al/nv, cbz, non-unit or SP
/// adds, shifted or wide constants, SP destinations and arms longer than one instruction).
pub fn xa_be_a64_r11_select_edge_p() -> Val {
    let j = vec![vec![sym("lbl"), 12]];
    (
        (xa_be_a64_peep_branch_select(vec![sym("bcond"), "lt", 12], cons(vec![sym("mov-rr"), 3, 4], j), 12) == vec![sym("csel"), 3, 3, 4, "lt"]) &&
        (
            (xa_be_a64_peep_branch_select(vec![sym("bcond"), "hi", 12], cons(vec![sym("neg-r"), 3, 4], j), 12) == vec![sym("csneg"), 3, 3, 4, "hi"]) &&
            (
                (xa_be_a64_peep_branch_select(vec![sym("bcond"), "vs", 12], cons(vec![sym("mvn-r"), 3, 3], j), 12) == vec![sym("csinv"), 3, 3, 3, "vs"]) &&
                (
                    (xa_be_a64_peep_branch_select(vec![sym("bcond"), "mi", 12], cons(vec![sym("movz"), 5, 0, 0], j), 12) == vec![sym("csel"), 5, 5, 31, "mi"]) &&
                    (
                        (xa_be_a64_peep_branch_select(vec![sym("bcond"), "pl", 12], cons(vec![sym("movz"), 5, 1, 0], j), 12) == vec![sym("csinc"), 5, 5, 31, "pl"]) &&
                        (
                            (xa_be_a64_peep_branch_select(
                                vec![sym("bcond"), "ne", 12],
                                vec![vec![sym("mov-rr"), 3, 4], vec![sym("lbl"), 13], vec![sym("lbl"), 12]],
                                12
                            ) == vec![sym("csel"), 3, 3, 4, "ne"]) &&
                            (
                                (xa_be_a64_peep_branch_select(vec![sym("bcond"), "al", 12], cons(vec![sym("mov-rr"), 3, 4], j), 12)).is_none() &&
                                (
                                    (xa_be_a64_peep_branch_select(vec![sym("bcond"), "nv", 12], cons(vec![sym("mov-rr"), 3, 4], j), 12)).is_none() &&
                                    (
                                        (xa_be_a64_peep_branch_select(vec![sym("cbz"), 3, 12], cons(vec![sym("mov-rr"), 3, 4], j), 12)).is_none() &&
                                        (
                                            (xa_be_a64_peep_branch_select(vec![sym("bcond"), "eq", 12], cons(vec![sym("add-i"), 3, 4, 2], j), 12)).is_none() &&
                                            (
                                                (xa_be_a64_peep_branch_select(
                                                    vec![sym("bcond"), "eq", 12],
                                                    cons(vec![sym("add-i"), 3, 31, 1], j),
                                                    12
                                                )).is_none() &&
                                                (
                                                    (xa_be_a64_peep_branch_select(vec![sym("bcond"), "eq", 12], cons(vec![sym("mov-rr"), 31, 4], j), 12)).is_none() &&
                                                    (
                                                        (xa_be_a64_peep_branch_select(vec![sym("bcond"), "eq", 12], cons(vec![sym("movz"), 3, 1, 1], j), 12)).is_none() &&
                                                        (
                                                            (xa_be_a64_peep_branch_select(vec![sym("bcond"), "eq", 12], cons(vec![sym("movz"), 3, 2, 0], j), 12)).is_none() &&
                                                            (
                                                                (xa_be_a64_peep_branch_select(vec![sym("bcond"), "eq", 12], cons(vec![sym("movn"), 3, 1, 0], j), 12)).is_none() &&
                                                                (
                                                                    (xa_be_a64_peep_branch_select(vec![sym("bcond"), "eq", 12], cons(vec![sym("sub-i"), 3, 4, 1], j), 12)).is_none() &&
                                                                    (xa_be_a64_peep_branch_select(
                                                                        vec![sym("bcond"), "eq", 12],
                                                                        vec![vec![sym("mov-rr"), 3, 4], vec![sym("add-i"), 3, 3, 1], vec![sym("lbl"), 12]],
                                                                        12
                                                                    )).is_none()
                                                                )
                                                            )
                                                        )
                                                    )
                                                )
                                            )
                                        )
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

/// Exercise loop rotation for cbz tests and terminator predecessors, and its al, compare-fuel, foreign-label,
/// latch-adjacency and latch-distance guards.
pub fn xa_be_a64_r11_rotate_edge_p() -> Val {
    let cbz_ir = vec![
        vec![sym("lbl"), "f"],
        vec![sym("movz"), 0, 3, 0],
        vec![sym("lbl"), 10],
        vec![sym("cbz"), 0, 12],
        vec![sym("lbl"), 11],
        vec![sym("sub-i"), 0, 0, 1],
        vec![sym("b"), 10],
        vec![sym("lbl"), 12],
        vec![sym("ret")]
    ];
    let cbz_out = vec![
        vec![sym("lbl"), "f"],
        vec![sym("movz"), 0, 3, 0],
        vec![sym("b"), 10],
        vec![sym("lbl"), 11],
        vec![sym("sub-i"), 0, 0, 1],
        vec![sym("lbl"), 10],
        vec![sym("cbnz"), 0, 11],
        vec![sym("lbl"), 12],
        vec![sym("ret")]
    ];
    let ret_ir = vec![
        vec![sym("lbl"), "f"],
        vec![sym("ret")],
        vec![sym("lbl"), 10],
        vec![sym("cmp-i"), 0, 3],
        vec![sym("bcond"), "ge", 12],
        vec![sym("lbl"), 11],
        vec![sym("add-i"), 0, 0, 1],
        vec![sym("b"), 10],
        vec![sym("lbl"), 12],
        vec![sym("ret")]
    ];
    let ret_out = vec![
        vec![sym("lbl"), "f"],
        vec![sym("ret")],
        vec![sym("lbl"), 11],
        vec![sym("add-i"), 0, 0, 1],
        vec![sym("lbl"), 10],
        vec![sym("cmp-i"), 0, 3],
        vec![sym("bcond"), "lt", 11],
        vec![sym("lbl"), 12],
        vec![sym("ret")]
    ];
    let al_ir = vec![
        vec![sym("lbl"), "f"],
        vec![sym("lbl"), 10],
        vec![sym("cmp-i"), 0, 3],
        vec![sym("bcond"), "al", 12],
        vec![sym("lbl"), 11],
        vec![sym("add-i"), 0, 0, 1],
        vec![sym("b"), 10],
        vec![sym("lbl"), 12],
        vec![sym("ret")]
    ];
    let fuel_ir = vec![
        vec![sym("lbl"), "f"],
        vec![sym("lbl"), 10],
        vec![sym("cmp-i"), 0, 3],
        vec![sym("cmp-i"), 1, 3],
        vec![sym("tst-r"), 0, 1],
        vec![sym("bcond"), "ge", 12],
        vec![sym("lbl"), 11],
        vec![sym("b"), 10],
        vec![sym("lbl"), 12],
        vec![sym("ret")]
    ];
    let ext_ir = vec![
        vec![sym("lbl"), "f"],
        vec![sym("lbl"), 10],
        vec![sym("cmp-i"), 0, 3],
        vec![sym("bcond"), "ge", 12],
        vec![sym("lbl"), 11],
        vec![sym("lbl"), "g"],
        vec![sym("b"), 10],
        vec![sym("lbl"), 12],
        vec![sym("ret")]
    ];
    let gap_ir = vec![
        vec![sym("lbl"), "f"],
        vec![sym("lbl"), 10],
        vec![sym("cmp-i"), 0, 3],
        vec![sym("bcond"), "ge", 12],
        vec![sym("lbl"), 11],
        vec![sym("b"), 10],
        vec![sym("nop")],
        vec![sym("lbl"), 12],
        vec![sym("ret")]
    ];
    let far_ir = cons(
        vec![sym("lbl"), "f"],
        cons(
            vec![sym("lbl"), 10],
            cons(
                vec![sym("cbz"), 0, 12],
                cons(
                    vec![sym("lbl"), 11],
                    xa_be_a64_r11_nops(96, vec![vec![sym("b"), 10], vec![sym("lbl"), 12], vec![sym("ret")]])
                )
            )
        )
    );
    (
        (xa_be_a64_peep_rotate_loops(cbz_ir, None) == cbz_out) &&
        (
            (xa_be_a64_peep_rotate_loops(ret_ir, None) == ret_out) &&
            (
                (xa_be_a64_peep_rotate_loops(al_ir, None) == al_ir) &&
                (
                    (xa_be_a64_peep_rotate_loops(fuel_ir, None) == fuel_ir) &&
                    (
                        (xa_be_a64_peep_rotate_loops(ext_ir, None) == ext_ir) &&
                        (
                            (xa_be_a64_peep_rotate_loops(gap_ir, None) == gap_ir) &&
                            (xa_be_a64_peep_rotate_loops(far_ir, None) == far_ir)
                        )
                    )
                )
            )
        )
    )
}

/// Exercise address folding across an independent load against aliasing middles (writes to an address component,
/// index reads of the temporary, stores), a stored address, nonzero displacements and a shift/width mismatch.
pub fn xa_be_a64_r11_addr_edge_p() -> Val {
    let adr = vec![sym("add-r"), 13, 8, 12];
    let mem = vec![sym("ldur-x"), 15, 13, 0];
    (
        (xa_be_a64_peep_bwd_fold_addr_middle(adr, vec![sym("ldur-x"), 14, 9, 8], mem, 0) == vec![sym("ldr-rx"), 15, 8, 12, 0]) &&
        (
            (xa_be_a64_peep_bwd_fold_addr_middle(adr, vec![sym("ldur-x"), 12, 9, 8], mem, 0)).is_none() &&
            (
                (xa_be_a64_peep_bwd_fold_addr_middle(adr, vec![sym("ldur-x"), 13, 9, 8], mem, 0)).is_none() &&
                (
                    (xa_be_a64_peep_bwd_fold_addr_middle(adr, vec![sym("ldr-rx"), 14, 9, 13, 1], mem, 0)).is_none() &&
                    (
                        (xa_be_a64_peep_bwd_fold_addr_middle(adr, vec![sym("str-x"), 14, 9, 8], mem, 0)).is_none() &&
                        (
                            (xa_be_a64_peep_bwd_fold_addr_middle(
                                adr,
                                vec![sym("ldur-x"), 14, 9, 8],
                                vec![sym("stur-x"), 13, 13, 0],
                                0
                            )).is_none() &&
                            (
                                (xa_be_a64_peep_bwd_fold_addr_middle(
                                    adr,
                                    vec![sym("ldur-x"), 14, 9, 8],
                                    vec![sym("ldur-x"), 15, 13, 8],
                                    0
                                )).is_none() &&
                                (xa_be_a64_peep_bwd_fold_addr_middle(
                                    vec![sym("add-r-lsl"), 13, 8, 12, 2],
                                    vec![sym("ldur-x"), 14, 9, 8],
                                    mem,
                                    0
                                )).is_none()
                            )
                        )
                    )
                )
            )
        )
    )
}

/// Exercise adjacent frame reload removal against register, width, pair-slot, header-word and alloca-floor mismatches.
pub fn xa_be_a64_r11_reload_edge_p() -> Val {
    let keep = vec![
        vec![sym("stur-x"), 0, 29, -24],
        vec![sym("ldur-x"), 1, 29, -24],
        vec![sym("stur-w"), 2, 29, -32],
        vec![sym("ldur-x"), 2, 29, -32],
        vec![sym("stp-off"), 3, 4, 29, -6],
        vec![sym("ldur-x"), 3, 29, -40],
        vec![sym("stur-x"), 5, 29, -8],
        vec![sym("ldur-x"), 5, 29, -8],
        vec![sym("stur-x"), 6, 29, -72],
        vec![sym("ldur-x"), 6, 29, -72],
        vec![sym("ret")]
    ];
    let drop = vec![
        vec![sym("stp-off"), 3, 3, 29, -6],
        vec![sym("ldur-x"), 3, 29, -40],
        vec![sym("ldur-x"), 3, 29, -48],
        vec![sym("ret")]
    ];
    (
        (xa_be_a64_peep_final_reloads(keep, -64, None) == keep) &&
        (xa_be_a64_peep_final_reloads(drop, -64, None) == vec![vec![sym("stp-off"), 3, 3, 29, -6], vec![sym("ret")]])
    )
}

/// Exhaustive and edge-case checks for the R5 late peepholes; returns the name of the first failing family, or nil.
pub fn xa_be_a64_r11_peep_edge_selftest() -> Val {
    if (!(al_truthy(&(xa_be_a64_r11_nil_sweep(0, 0))))) {
        "nil-init sweep"
    } else if (!(al_truthy(&(xa_be_a64_r11_nil_exact_p(0, 257))) &&
        al_truthy(&(xa_be_a64_r11_nil_exact_p(3, 300))) &&
        al_truthy(&(xa_be_a64_r11_nil_exact_p(119, 127))) &&
        al_truthy(&(xa_be_a64_r11_nil_exact_p(122, 140))) &&
        al_truthy(&(xa_be_a64_r11_nil_exact_p(126, 131))) &&
        al_truthy(&(xa_be_a64_r11_nil_exact_p(127, 135))))) {
        "nil-init edges"
    } else if (!al_truthy(&(xa_be_a64_r11_select_edge_p()))) {
        "branch-select"
    } else if (!al_truthy(&(xa_be_a64_r11_rotate_edge_p()))) {
        "loop rotation"
    } else if (!al_truthy(&(xa_be_a64_r11_addr_edge_p()))) {
        "address folding"
    } else if (!al_truthy(&(xa_be_a64_r11_reload_edge_p()))) {
        "frame reloads"
    } else {
        None
    }
}

/// Round 6 AArch64 selftest covering branch-sensitive const/tag propagation, signed range-check fusion,
/// 3-insn mul+pure+add -> madd, movz sinking, CFG [x28+224] MV-clear DSE, sibling TCO, and cold-call shrink-wrapping.
pub fn xa_be_a64_r6_codegen_selftest() -> Val {
    let _branch_sensitive_const_tag_vals = xa_be_a64_r6_codegen_selftest_branch_sensitive_const_tag();
    let kt_out = head(_branch_sensitive_const_tag_vals);
    let tag_out = nth(1, _branch_sensitive_const_tag_vals);
    let rng_out = nth(2, _branch_sensitive_const_tag_vals);
    let rng2_out = nth(3, _branch_sensitive_const_tag_vals);
    let rng_bad_out = nth(4, _branch_sensitive_const_tag_vals);
    let madd_out = nth(5, _branch_sensitive_const_tag_vals);
    let sink_out = nth(6, _branch_sensitive_const_tag_vals);
    let mv_fwd_out = nth(7, _branch_sensitive_const_tag_vals);
    let mv_bwd_out = nth(8, _branch_sensitive_const_tag_vals);
    let mv_keep_out = nth(9, _branch_sensitive_const_tag_vals);
    let fr_tco = nth(10, _branch_sensitive_const_tag_vals);
    let tco_out = nth(11, _branch_sensitive_const_tag_vals);
    let tco_esc_out = xa_be_a64_r6_codegen_selftest_tco_esc_out(fr_tco);
    let _cold_call_shrink_wrap_vals = xa_be_a64_r6_codegen_selftest_cold_call_shrink_wrap(kt_out, tag_out, rng_out, rng2_out, rng_bad_out, madd_out, sink_out, mv_fwd_out, mv_bwd_out, mv_keep_out, fr_tco, tco_out, tco_esc_out);
    let ok_kt = head(_cold_call_shrink_wrap_vals);
    let ok_tag = nth(1, _cold_call_shrink_wrap_vals);
    let ok_rng = nth(2, _cold_call_shrink_wrap_vals);
    let ok_rng2 = nth(3, _cold_call_shrink_wrap_vals);
    let ok_rng_bad = nth(4, _cold_call_shrink_wrap_vals);
    let ok_madd = nth(5, _cold_call_shrink_wrap_vals);
    let ok_sink = nth(6, _cold_call_shrink_wrap_vals);
    let ok_mv = nth(7, _cold_call_shrink_wrap_vals);
    let ok_tco = nth(8, _cold_call_shrink_wrap_vals);
    let ok_cc = nth(9, _cold_call_shrink_wrap_vals);
    let ok_adv = nth(10, _cold_call_shrink_wrap_vals);
    if (al_truthy(&(ok_kt)) &&
        al_truthy(&(ok_tag)) &&
        al_truthy(&(ok_rng)) &&
        al_truthy(&(ok_rng2)) &&
        al_truthy(&(ok_rng_bad)) &&
        al_truthy(&(ok_madd)) &&
        al_truthy(&(ok_sink)) &&
        al_truthy(&(ok_mv)) &&
        al_truthy(&(ok_tco)) &&
        al_truthy(&(ok_cc)) &&
        al_truthy(&(ok_adv))) {
        true
    } else {
        panic!("{}", concat("a64 R6 codegen selftest failed: ", format_sexp(
    vec![
        sym("kt"),
        ok_kt,
        sym("tag"),
        ok_tag,
        sym("rng"),
        ok_rng,
        sym("rng2"),
        ok_rng2,
        sym("rbad"),
        ok_rng_bad,
        sym("madd"),
        ok_madd,
        sym("sink"),
        ok_sink,
        sym("mv"),
        ok_mv,
        sym("tco"),
        ok_tco,
        sym("cc"),
        ok_cc,
        sym("adv"),
        ok_adv
    ]
)));
    }
}

/// Check segment of `xa-be-a64-r6-codegen-selftest`: Branch-sensitive const/tag folding + negative back-edge check
/// Evaluates bindings `kt-ir` through `tco-out` in order and returns the list (kt-out tag-out rng-out rng2-out rng-bad-out madd-out sink-out mv-fwd-out mv-bwd-out mv-keep-out fr-tco tco-out) consumed by later checks.
// local
fn xa_be_a64_r6_codegen_selftest_branch_sensitive_const_tag() -> Val {
    let kt_ir = vec![
        vec![sym("lbl"), "r6_kt"],
        vec![sym("cbz"), 0, 10],
        vec![sym("cmp-i"), 0, 0],
        vec![sym("bcond"), "eq", 20],
        vec![sym("ret")],
        vec![sym("lbl"), 10],
        vec![sym("movz"), 0, 0, 0],
        vec![sym("cbz"), 0, 20],
        vec![sym("movz"), 0, 9, 0],
        vec![sym("lbl"), 20],
        vec![sym("ret")]
    ];
    let kt_out = xa_be_a64_peephole(kt_ir);
    let tag_ir = vec![
        vec![sym("lbl"), "r6_tag"],
        vec![sym("and-bm"), 1, 19, 0, 2],
        vec![sym("cmp-i"), 1, 1],
        vec![sym("bcond"), "ne", 10],
        vec![sym("bl"), "rt_b_cons"],
        vec![sym("cmp-i"), 19, 7],
        vec![sym("bcond"), "eq", 10],
        vec![sym("movz"), 0, 1, 0],
        vec![sym("ret")],
        vec![sym("lbl"), 10],
        vec![sym("movz"), 0, 7, 0],
        vec![sym("ret")]
    ];
    let tag_out = xa_be_a64_peephole(tag_ir);
    let rng_ir = vec![
        vec![sym("lbl"), "r6_rng"],
        vec![sym("cmp-i"), 0, 384],
        vec![sym("bcond"), "lt", 20],
        vec![sym("cmp-i"), 0, 456],
        vec![sym("bcond"), "le", 30],
        vec![sym("lbl"), 20],
        vec![sym("movz"), 0, 7, 0],
        vec![sym("ret")],
        vec![sym("lbl"), 30],
        vec![sym("movz"), 0, 8, 0],
        vec![sym("ret")]
    ];
    let rng_out = xa_be_a64_peephole(rng_ir);
    let rng2_ir = vec![
        vec![sym("lbl"), "r6_rng2"],
        vec![sym("cmp-i"), 2, 776],
        vec![sym("bcond"), "ge", 10],
        vec![sym("b"), 20],
        vec![sym("lbl"), 10],
        vec![sym("cmp-i"), 2, 976],
        vec![sym("bcond"), "le", 30],
        vec![sym("lbl"), 20],
        vec![sym("movz"), 0, 7, 0],
        vec![sym("ret")],
        vec![sym("lbl"), 30],
        vec![sym("movz"), 0, 8, 0],
        vec![sym("ret")]
    ];
    let rng2_out = xa_be_a64_peephole(rng2_ir);
    let rng_bad_ir = vec![
        vec![sym("lbl"), "r6_rng_bad"],
        vec![sym("movz"), 16, 99, 0],
        vec![sym("cmp-i"), 0, 384],
        vec![sym("bcond"), "lt", 20],
        vec![sym("cmp-i"), 0, 456],
        vec![sym("bcond"), "le", 30],
        vec![sym("lbl"), 20],
        vec![sym("mov-rr"), 0, 16],
        vec![sym("ret")],
        vec![sym("lbl"), 30],
        vec![sym("mov-rr"), 0, 16],
        vec![sym("ret")]
    ];
    let rng_bad_out = xa_be_a64_peephole(rng_bad_ir);
    let madd_ir = vec![
        vec![sym("lbl"), "r6_madd"],
        vec![sym("mul"), 9, 2, 3],
        vec![sym("sub-i"), 10, 10, 384],
        vec![sym("add-r"), 0, 9, 10],
        vec![sym("str-x"), 31, 28, 224],
        vec![sym("ret")]
    ];
    let madd_out = xa_be_a64_peephole(madd_ir);
    let sink_ir = vec![
        vec![sym("lbl"), "r6_sink"],
        vec![sym("movz"), 0, 16, 0],
        vec![sym("cbz"), 1, 10],
        vec![sym("mov-rr"), 0, 2],
        vec![sym("ret")],
        vec![sym("lbl"), 10],
        vec![sym("mov-rr"), 1, 0],
        vec![sym("mov-rr"), 0, 2],
        vec![sym("bl"), "rt_b_vec_ref"],
        vec![sym("ret")]
    ];
    let sink_out = xa_be_a64_peephole(sink_ir);
    let mv_fwd_ir = vec![
        vec![sym("lbl"), "r6_mvf"],
        vec![sym("cbz"), 0, 10],
        vec![sym("str-x"), 31, 28, 224],
        vec![sym("b"), 20],
        vec![sym("lbl"), 10],
        vec![sym("bl"), "rt_b_cons"],
        vec![sym("lbl"), 20],
        vec![sym("str-x"), 31, 28, 224],
        vec![sym("ret")]
    ];
    let mv_fwd_out = xa_be_a64_peep_mvclr_opt(mv_fwd_ir, None);
    let mv_bwd_ir = vec![
        vec![sym("lbl"), "r6_mvb"],
        vec![sym("bl"), "xfn_foo"],
        vec![sym("str-x"), 31, 28, 224],
        vec![sym("bl"), "xfn_bar"],
        vec![sym("str-x"), 31, 28, 224],
        vec![sym("ret")]
    ];
    let mv_bwd_out = xa_be_a64_peep_mvclr_opt(mv_bwd_ir, None);
    let mv_keep_ir = vec![
        vec![sym("lbl"), "r6_mvk"],
        vec![sym("str-x"), 31, 28, 224],
        vec![sym("bl"), "xfn_mv"],
        vec![sym("ldr-x"), 16, 28, 224],
        vec![sym("ret")]
    ];
    let mv_keep_out = xa_be_a64_peep_mvclr_opt(mv_keep_ir, None);
    let fr_tco = vec![
        sym("fr"),
        true,
        None,
        1,
        0,
        1,
        0,
        None,
        vec![cons("x19", -16)],
        None,
        None,
        None,
        0,
        0,
        0,
        0,
        16,
        None,
        None,
        None,
        None,
        0,
        0,
        None,
        0,
        None
    ];
    let tco_ir = vec![
        vec![sym("lbl"), "r6_tco"],
        vec![sym("stp-pre"), 29, 30, 31, -2],
        vec![sym("mov-rr"), 29, 31],
        vec![sym("bl"), "rt_b_cons"],
        vec![sym("str-x"), 31, 28, 224],
        vec![sym("ldur-x"), 19, 29, -16],
        vec![sym("mov-rr"), 31, 29],
        vec![sym("ldp-post"), 29, 30, 31, 2],
        vec![sym("ret")]
    ];
    let tco_out = xa_be_a64_peep_sibling_tco(tco_ir, fr_tco, None, None);
    vec![
        kt_out,
        tag_out,
        rng_out,
        rng2_out,
        rng_bad_out,
        madd_out,
        sink_out,
        mv_fwd_out,
        mv_bwd_out,
        mv_keep_out,
        fr_tco,
        tco_out
    ]
}

/// Runs `tco-esc-ir` (an escaping `x29`) and `tco-raise-ir` (a runtime callee that can raise, whose backtrace needs the
/// caller's frame) through the sibling TCO for `xa-be-a64-r6-codegen-selftest`, returning both outputs appended.
// local
fn xa_be_a64_r6_codegen_selftest_tco_esc_out(fr_tco: Val) -> Val {
    let tco_esc_ir = vec![
        vec![sym("lbl"), "r6_tco_esc"],
        vec![sym("stp-pre"), 29, 30, 31, -2],
        vec![sym("mov-rr"), 29, 31],
        vec![sym("add-i"), 0, 29, 16],
        vec![sym("bl"), "rt_b_cons"],
        vec![sym("mov-rr"), 31, 29],
        vec![sym("ldp-post"), 29, 30, 31, 2],
        vec![sym("ret")]
    ];
    let tco_raise_ir = vec![
        vec![sym("lbl"), "r6_tco_raise"],
        vec![sym("stp-pre"), 29, 30, 31, -2],
        vec![sym("mov-rr"), 29, 31],
        vec![sym("bl"), "rt_b_vec_ref"],
        vec![sym("str-x"), 31, 28, 224],
        vec![sym("ldur-x"), 19, 29, -16],
        vec![sym("mov-rr"), 31, 29],
        vec![sym("ldp-post"), 29, 30, 31, 2],
        vec![sym("ret")]
    ];
    let tco_esc_out = xa_be_a64_peep_sibling_tco(tco_esc_ir, fr_tco, None, None);
    xa_append_fast(tco_esc_out, xa_be_a64_peep_sibling_tco(tco_raise_ir, fr_tco, None, None))
}

/// Check segment of `xa-be-a64-r6-codegen-selftest`: Cold-call shrink-wrap (positive frameless hot path + negative cold-setup cs-write guard)
/// Evaluates bindings `cc-ok-ir` through `ok-adv` in order and returns the list (ok-kt ok-tag ok-rng ok-rng2 ok-rng-bad ok-madd ok-sink ok-mv ok-tco ok-cc ok-adv) consumed by later checks.
// local
fn xa_be_a64_r6_codegen_selftest_cold_call_shrink_wrap(kt_out: Val, tag_out: Val, rng_out: Val, rng2_out: Val, rng_bad_out: Val, madd_out: Val, sink_out: Val, mv_fwd_out: Val, mv_bwd_out: Val, mv_keep_out: Val, fr_tco: Val, tco_out: Val, tco_esc_out: Val) -> Val {
    let cc_ok_ir = vec![
        vec![sym("lbl"), "r6_cc_ok"],
        vec![sym("stp-pre"), 29, 30, 31, -2],
        vec![sym("mov-rr"), 29, 31],
        vec![sym("sub-i"), 31, 31, 16],
        vec![sym("movz"), 16, 1, 0],
        vec![sym("stur-x"), 16, 29, -8],
        vec![sym("stur-x"), 19, 29, -16],
        vec![sym("mov-rr"), 19, 0],
        vec![sym("cbz"), 1, 10],
        vec![sym("mov-rr"), 0, 19],
        vec![sym("str-x"), 31, 28, 224],
        vec![sym("ldur-x"), 19, 29, -16],
        vec![sym("mov-rr"), 31, 29],
        vec![sym("ldp-post"), 29, 30, 31, 2],
        vec![sym("ret")],
        vec![sym("lbl"), 10],
        vec![sym("mov-rr"), 0, 19],
        vec![sym("bl"), "rt_b_char_code_at"],
        vec![sym("add-r"), 0, 0, 19],
        vec![sym("str-x"), 31, 28, 224],
        vec![sym("ldur-x"), 19, 29, -16],
        vec![sym("mov-rr"), 31, 29],
        vec![sym("ldp-post"), 29, 30, 31, 2],
        vec![sym("ret")]
    ];
    let cc_ok_out = xa_be_a64_cold_call_sw(cc_ok_ir, fr_tco, None, None, None, xa_cmod_new());
    let cc_bad_ir = vec![
        vec![sym("lbl"), "r6_cc_bad"],
        vec![sym("stp-pre"), 29, 30, 31, -2],
        vec![sym("mov-rr"), 29, 31],
        vec![sym("sub-i"), 31, 31, 16],
        vec![sym("movz"), 16, 1, 0],
        vec![sym("stur-x"), 16, 29, -8],
        vec![sym("stur-x"), 19, 29, -16],
        vec![sym("mov-rr"), 19, 0],
        vec![sym("cbz"), 1, 10],
        vec![sym("mov-rr"), 0, 19],
        vec![sym("ldur-x"), 19, 29, -16],
        vec![sym("mov-rr"), 31, 29],
        vec![sym("ldp-post"), 29, 30, 31, 2],
        vec![sym("ret")],
        vec![sym("lbl"), 10],
        vec![sym("add-i"), 19, 19, 8],
        vec![sym("mov-rr"), 0, 19],
        vec![sym("bl"), "rt_b_char_code_at"],
        vec![sym("mov-rr"), 0, 19],
        vec![sym("ldur-x"), 19, 29, -16],
        vec![sym("mov-rr"), 31, 29],
        vec![sym("ldp-post"), 29, 30, 31, 2],
        vec![sym("ret")]
    ];
    let cc_bad_out = xa_be_a64_cold_call_sw(cc_bad_ir, fr_tco, None, None, None, xa_cmod_new());
    let x16_edge_ir = vec![
        vec![sym("lbl"), "r6_x16e"],
        vec![sym("movz"), 16, 7, 0],
        vec![sym("cbz"), 0, 10],
        vec![sym("ret")],
        vec![sym("lbl"), 10],
        vec![sym("movz"), 16, 7, 0],
        vec![sym("mov-rr"), 0, 16],
        vec![sym("ret")]
    ];
    let x16_edge_out = xa_be_a64_peephole(x16_edge_ir);
    let cc_x16_ir = vec![
        vec![sym("lbl"), "r6_cc_x16"],
        vec![sym("stp-pre"), 29, 30, 31, -2],
        vec![sym("mov-rr"), 29, 31],
        vec![sym("sub-i"), 31, 31, 16],
        vec![sym("movz"), 16, 7, 0],
        vec![sym("stur-x"), 16, 29, -8],
        vec![sym("mul"), 0, 0, 16],
        vec![sym("cbz"), 1, 10],
        vec![sym("str-x"), 31, 28, 224],
        vec![sym("mov-rr"), 31, 29],
        vec![sym("ldp-post"), 29, 30, 31, 2],
        vec![sym("ret")],
        vec![sym("lbl"), 10],
        vec![sym("bl"), "rt_b_char_code_at"],
        vec![sym("str-x"), 31, 28, 224],
        vec![sym("mov-rr"), 31, 29],
        vec![sym("ldp-post"), 29, 30, 31, 2],
        vec![sym("ret")]
    ];
    let cc_x16_out = xa_be_a64_cold_call_sw(cc_x16_ir, fr_tco, None, None, None, xa_cmod_new());
    let inv_flag_m = map_put(HashMap::new(), 20, vec![sym("ret"), None, None, true, None]);
    let inv_flag_bad = xa_be_a64_sw_parse_inv_split(
        10,
        vec![vec![sym("bcond"), "le", 20], vec![sym("cmp-i"), 0, 5], vec![sym("bcond"), "eq", 20]],
        0,
        None,
        None,
        0,
        inv_flag_m
    );
    let mv_ft_ir = vec![
        vec![sym("lbl"), "r6_mvft"],
        vec![sym("cbz"), 0, 10],
        vec![sym("bl"), "xfn_maybe_mv"],
        vec![sym("lbl"), 10],
        vec![sym("str-x"), 31, 28, 224],
        vec![sym("ret")]
    ];
    let mv_ft_out = xa_be_a64_peep_mvclr_opt(mv_ft_ir, None);
    let ren0 = map_put(map_put(HashMap::new(), 0, 10), 3, 11);
    let st_ret = xa_be_a64_sw_build_direct_stub(
        vec![sym("ret"), None, None, true, None],
        HashMap::new(),
        ren0,
        0,
        None
    );
    let st_tail = xa_be_a64_sw_build_direct_stub(
        vec![sym("tail"), None, "xfn_g", None, None],
        HashMap::new(),
        ren0,
        0,
        None
    );
    let ok_kt = if (!(al_truthy(&(xa_be_a64_ir_has_exact_op_p(kt_out, vec![sym("cmp-i"), 0, 0]))))) {
        if (!(al_truthy(&(xa_be_a64_ir_has_exact_op_p(kt_out, vec![sym("movz"), 0, 0, 0]))))) {
            xa_be_a64_ir_has_exact_op_p(kt_out, vec![sym("b"), 20])
        } else {
            None
        }
    } else {
        None
    };
    let ok_tag = (!(al_truthy(&(xa_be_a64_ir_has_exact_op_p(tag_out, vec![sym("cmp-i"), 19, 7])))));
    let ok_rng = if al_truthy(&(xa_be_a64_ir_has_exact_op_p(rng_out, vec![sym("sub-i"), 16, 0, 384]))) {
        xa_be_a64_ir_has_exact_op_p(rng_out, vec![sym("cmp-i"), 16, 72])
    } else {
        None
    };
    let ok_rng2 = if al_truthy(&(xa_be_a64_ir_has_exact_op_p(rng2_out, vec![sym("sub-i"), 16, 2, 776]))) {
        xa_be_a64_ir_has_exact_op_p(rng2_out, vec![sym("cmp-i"), 16, 200])
    } else {
        None
    };
    let ok_rng_bad = (!(al_truthy(&(xa_be_a64_ir_has_exact_op_p(rng_bad_out, vec![sym("sub-i"), 16, 0, 384])))));
    let ok_madd = xa_be_a64_ir_has_exact_op_p(madd_out, vec![sym("madd"), 0, 2, 3, 10]);
    let ok_sink = if al_truthy(&(xa_be_a64_ir_has_exact_op_p(sink_out, vec![sym("movz"), 1, 16, 0]))) {
        (!(al_truthy(&(xa_be_a64_ir_has_exact_op_p(sink_out, vec![sym("movz"), 0, 16, 0])))))
    } else {
        None
    };
    let ok_mv = (
        (xa_be_a64_ir_count_op_loop(mv_fwd_out, sym("str-x"), 0) == 1) &&
        (
            (xa_be_a64_ir_count_op_loop(mv_bwd_out, sym("str-x"), 0) == 1) &&
            (xa_be_a64_ir_count_op_loop(mv_keep_out, sym("str-x"), 0) == 1)
        )
    );
    let ok_tco = if al_truthy(&(xa_be_a64_ir_has_exact_op_p(tco_out, vec![sym("b"), "rt_b_cons"]))) {
        if (!(al_truthy(&(xa_be_a64_ir_has_op_p(tco_out, sym("bl")))))) {
            if al_truthy(&(xa_be_a64_ir_has_exact_op_p(tco_esc_out, vec![sym("bl"), "rt_b_cons"]))) {
                if al_truthy(&(xa_be_a64_ir_has_exact_op_p(tco_esc_out, vec![sym("bl"), "rt_b_vec_ref"]))) {
                    (!(al_truthy(&(xa_be_a64_ir_has_exact_op_p(tco_esc_out, vec![sym("b"), "rt_b_vec_ref"])))))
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
    let ok_cc = if (!(nth(1, cc_ok_out) == vec![sym("stp-pre"), 29, 30, 31, -2])) {
        if al_truthy(&(xa_be_a64_ir_has_op_p(cc_ok_out, sym("stp-pre")))) {
            (cc_bad_out == cc_bad_ir)
        } else {
            None
        }
    } else {
        None
    };
    let ok_adv = if al_truthy(&(xa_be_a64_ir_has_exact_op_p(x16_edge_out, vec![sym("movz"), 0, 7, 0]))) {
        if (cc_x16_out == cc_x16_ir) {
            if inv_flag_bad.is_none() {
                if (xa_be_a64_ir_count_op_loop(mv_ft_out, sym("str-x"), 0) == 1) {
                    if al_truthy(&(xa_be_a64_ir_has_exact_op_p(st_ret, vec![sym("mov-rr"), 0, 10]))) {
                        if (!(al_truthy(&(xa_be_a64_ir_has_exact_op_p(st_ret, vec![sym("mov-rr"), 3, 11]))))) {
                            if al_truthy(&(xa_be_a64_ir_has_exact_op_p(st_tail, vec![sym("mov-rr"), 0, 10]))) {
                                xa_be_a64_ir_has_exact_op_p(st_tail, vec![sym("mov-rr"), 3, 11])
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
    vec![ok_kt, ok_tag, ok_rng, ok_rng2, ok_rng_bad, ok_madd, ok_sink, ok_mv, ok_tco, ok_cc, ok_adv]
}

/// Scan instructions after an AArch64 unwind landing pad to confirm `x19..x22` are reloaded from
/// `[x29, -16..-40]` before the first `bl` call.
pub fn xa_be_a64_pad_reloads_roots_scan(xs: Val, mask: Val) -> Val {
    if xs.is_none() {
        (mask == 15)
    } else if al_eq(head(head(xs)), sym("bl")) {
        (mask == 15)
    } else if (head(xs) == vec![sym("ldur-x"), 19, 29, -16]) {
        xa_be_a64_pad_reloads_roots_scan(tail(xs), (mask | 1))
    } else if (head(xs) == vec![sym("ldur-x"), 20, 29, -24]) {
        xa_be_a64_pad_reloads_roots_scan(tail(xs), (mask | 2))
    } else if (head(xs) == vec![sym("ldur-x"), 21, 29, -32]) {
        xa_be_a64_pad_reloads_roots_scan(tail(xs), (mask | 4))
    } else if (head(xs) == vec![sym("ldur-x"), 22, 29, -40]) {
        xa_be_a64_pad_reloads_roots_scan(tail(xs), (mask | 8))
    } else {
        xa_be_a64_pad_reloads_roots_scan(tail(xs), mask)
    }
}

/// Locate unwind landing pad `lbl` in trampoline IR and verify `x19..x22` reload before any `bl`.
pub fn xa_be_a64_pad_reloads_roots_p(ir: Val, lbl: Val) -> Val {
    if ir.is_none() {
        None
    } else if (head(ir) == vec![sym("lbl"), lbl]) {
        xa_be_a64_pad_reloads_roots_scan(tail(ir), 0)
    } else {
        xa_be_a64_pad_reloads_roots_p(tail(ir), lbl)
    }
}

/// Verify Round-12 AArch64 codegen wins (`ccmp-i` encoding/checker, monotonic `ccmp-i`/`csel` MV receive,
/// non-faulting diamond-to-`csel` folding with RAW/`x16`/NZCV/refcount guards, and known-condition jump threading).
pub fn xa_be_a64_r12_selftest() -> Val {
    let w_ccmp_eq = xa_be_a64_inst_word(vec![sym("ccmp-i"), 17, 1, 4, "eq"], 0, HashMap::new());
    let w_ccmp_gt = xa_be_a64_inst_word(vec![sym("ccmp-i"), 17, 2, 4, "gt"], 0, HashMap::new());
    let chk_ok = head(xa_be_a64_check_ir_full(
        vec![vec![sym("lbl"), "f"], vec![sym("ccmp-i"), 17, 1, 4, "eq"], vec![sym("ret")]],
        None,
        0,
        true,
        0
    ));
    let chk_bad_imm = (head(xa_be_a64_check_ir_full(
        vec![vec![sym("lbl"), "f"], vec![sym("ccmp-i"), 17, 32, 4, "eq"], vec![sym("ret")]],
        None,
        0,
        true,
        0
    ))).is_none();
    let chk_bad_nzcv = (head(xa_be_a64_check_ir_full(
        vec![vec![sym("lbl"), "f"], vec![sym("ccmp-i"), 17, 1, 16, "eq"], vec![sym("ret")]],
        None,
        0,
        true,
        0
    ))).is_none();
    let fr_mv = vec![
        sym("a64-frame"),
        true,
        None,
        2,
        0,
        3,
        2,
        vec!["x19", "x20"],
        None,
        None,
        None,
        HashMap::new(),
        -48,
        -64,
        -80,
        -96,
        96,
        HashMap::new(),
        None,
        HashMap::new(),
        None,
        0,
        0,
        HashMap::new(),
        32,
        HashMap::new()
    ];
    let mv3_ir = reverse(
        nth(
            0,
            xa_be_a64_emit_mv_gpr_recv_core(
                vec!["x0", "x1", "x2"],
                vec![cons(sym("gpr"), 0), cons(sym("gpr"), 1), cons(sym("gpr"), 2)],
                vec![true, true, true],
                fr_mv,
                None,
                vec![None, None, xa_cmod_new()]
            )
        )
    );
    let mv4s_ir = reverse(
        nth(
            0,
            xa_be_a64_emit_mv_gpr_recv_core(
                vec!["x0", "x1", "x2", "x3"],
                vec![cons(sym("gpr"), 0), cons(sym("gpr"), 1), cons(sym("gpr"), 2), cons(sym("gpr"), 3)],
                vec![true, None, true, true],
                fr_mv,
                None,
                vec![None, None, xa_cmod_new()]
            )
        )
    );
    let mv3_ok = if al_truthy(&(xa_be_a64_ir_has_exact_op_p(mv3_ir, vec![sym("ldp-off"), 17, 16, 28, 27]))) {
        if al_truthy(&(xa_be_a64_ir_has_exact_op_p(mv3_ir, vec![sym("ccmp-i"), 17, 1, 4, "eq"]))) {
            if al_truthy(&(xa_be_a64_ir_has_exact_op_p(mv3_ir, vec![sym("ccmp-i"), 17, 2, 4, "gt"]))) {
                if (xa_be_a64_ir_count_op_loop(mv3_ir, sym("csel"), 0) == 2) {
                    if (!(al_truthy(&(xa_be_a64_ir_has_op_p(mv3_ir, sym("bcond")))))) {
                        if al_truthy(&(xa_be_a64_ir_has_exact_op_p(mv4s_ir, vec![sym("ldp-off"), 17, 16, 28, 27]))) {
                            if al_truthy(&(xa_be_a64_ir_has_exact_op_p(mv4s_ir, vec![sym("ccmp-i"), 17, 2, 4, "eq"]))) {
                                if al_truthy(&(xa_be_a64_ir_has_exact_op_p(mv4s_ir, vec![sym("ccmp-i"), 17, 3, 4, "gt"]))) {
                                    (
                                        (xa_be_a64_ir_count_op_loop(mv4s_ir, sym("csel"), 0) == 2) &&
                                        (!(al_truthy(&(xa_be_a64_ir_has_op_p(mv4s_ir, sym("bcond"))))))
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
            } else {
                None
            }
        } else {
            None
        }
    } else {
        None
    };
    let dia_bool = xa_be_a64_peephole(
        vec![
            vec![sym("cmp-r"), 1, 2],
            vec![sym("bcond"), "eq", 10],
            vec![sym("movz"), 0, 7, 0],
            vec![sym("b"), 11],
            vec![sym("lbl"), 10],
            vec![sym("adr-ldr-x"), 0, "xsym_t"],
            vec![sym("lbl"), 11],
            vec![sym("ret")]
        ]
    );
    let dia_alu = xa_be_a64_peephole(
        vec![
            vec![sym("cmp-i"), 1, 0],
            vec![sym("bcond"), "gt", 10],
            vec![sym("add-i"), 0, 0, 8],
            vec![sym("b"), 11],
            vec![sym("lbl"), 10],
            vec![sym("sub-i"), 0, 0, 8],
            vec![sym("lbl"), 11],
            vec![sym("ret")]
        ]
    );
    let dia_cbz = xa_be_a64_peephole(
        vec![
            vec![sym("cbz"), 1, 10],
            vec![sym("mov-rr"), 0, 2],
            vec![sym("b"), 11],
            vec![sym("lbl"), 10],
            vec![sym("mov-rr"), 0, 3],
            vec![sym("lbl"), 11],
            vec![sym("ret")]
        ]
    );
    let dia_heap_no = xa_be_a64_peephole(
        vec![
            vec![sym("cmp-i"), 1, 0],
            vec![sym("bcond"), "eq", 10],
            vec![sym("movz"), 0, 7, 0],
            vec![sym("b"), 11],
            vec![sym("lbl"), 10],
            vec![sym("ldur-x"), 0, 2, 7],
            vec![sym("lbl"), 11],
            vec![sym("ret")]
        ]
    );
    let dia_nzcv_no = xa_be_a64_peephole(
        vec![
            vec![sym("cmp-i"), 4, 5],
            vec![sym("cbz"), 1, 10],
            vec![sym("mov-rr"), 0, 2],
            vec![sym("b"), 11],
            vec![sym("lbl"), 10],
            vec![sym("mov-rr"), 0, 3],
            vec![sym("lbl"), 11],
            vec![sym("csel"), 0, 0, 4, "eq"],
            vec![sym("ret")]
        ]
    );
    let dia_ok = if al_truthy(&(xa_be_a64_ir_has_op_p(dia_bool, sym("csel")))) {
        if (!(al_truthy(&(xa_be_a64_ir_has_op_p(dia_bool, sym("bcond")))))) {
            if al_truthy(&(xa_be_a64_ir_has_op_p(dia_alu, sym("csel")))) {
                if (!(al_truthy(&(xa_be_a64_ir_has_op_p(dia_alu, sym("bcond")))))) {
                    if al_truthy(&(xa_be_a64_ir_has_exact_op_p(dia_cbz, vec![sym("csel"), 0, 3, 2, "eq"]))) {
                        if (!(al_truthy(&(xa_be_a64_ir_has_op_p(dia_cbz, sym("cbz")))))) {
                            if (!(al_truthy(&(xa_be_a64_ir_has_op_p(dia_heap_no, sym("csel")))))) {
                                if al_truthy(&(xa_be_a64_ir_has_op_p(dia_heap_no, sym("cbz")))) {
                                    xa_be_a64_ir_has_op_p(dia_nzcv_no, sym("cbz"))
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
    let thr_ir = xa_be_a64_peep_thread_jmps(
        vec![
            vec![sym("cbnz"), 0, 10],
            vec![sym("cbz"), 0, 10],
            vec![sym("ret")],
            vec![sym("lbl"), 10],
            vec![sym("cbz"), 0, 20],
            vec![sym("lbl"), 11],
            vec![sym("movz"), 0, 1, 0],
            vec![sym("ret")],
            vec![sym("lbl"), 20],
            vec![sym("movz"), 0, 2, 0],
            vec![sym("ret")]
        ]
    );
    let thr_bp_ir = xa_be_a64_peep_thread_jmps_bp(
        vec![
            vec![sym("tbnz"), 23, 63, 10],
            vec![sym("tbnz"), 23, 63, 30],
            vec![sym("tbnz"), 23, 63, 40],
            vec![sym("ret")],
            vec![sym("lbl"), 10],
            vec![sym("tbnz"), 23, 63, 20],
            vec![sym("ret")],
            vec![sym("lbl"), 30],
            vec![sym("tbnz"), 23, 63, 20],
            vec![sym("ret")],
            vec![sym("lbl"), 40],
            vec![sym("tbnz"), 23, 63, 10],
            vec![sym("ret")],
            vec![sym("lbl"), 20],
            vec![sym("ret")]
        ],
        map_put(HashMap::new(), 10, true)
    );
    let thr_ok = if al_truthy(&(xa_be_a64_ir_has_exact_op_p(thr_ir, vec![sym("cbnz"), 0, 11]))) {
        if al_truthy(&(xa_be_a64_ir_has_exact_op_p(thr_ir, vec![sym("cbz"), 0, 20]))) {
            if al_truthy(&(xa_be_a64_ir_has_exact_op_p(thr_bp_ir, vec![sym("tbnz"), 23, 63, 10]))) {
                if al_truthy(&(xa_be_a64_ir_has_exact_op_p(thr_bp_ir, vec![sym("tbnz"), 23, 63, 20]))) {
                    xa_be_a64_ir_has_exact_op_p(thr_bp_ir, vec![sym("tbnz"), 23, 63, 40])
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
    let sm_out = xa_be_a64_peephole(
        vec![
            vec![sym("movz"), 5, 7, 0],
            vec![sym("cbnz"), 9, 11],
            vec![sym("and-r"), 5, 8, 19],
            vec![sym("b"), 12],
            vec![sym("lbl"), 13],
            vec![sym("sub-i"), 5, 0, 1],
            vec![sym("lbl"), 11],
            vec![sym("lbl"), 12],
            vec![sym("ret")]
        ]
    );
    let sm_rev = xa_be_a64_peephole(
        vec![
            vec![sym("movz"), 5, 7, 0],
            vec![sym("cbnz"), 9, 11],
            vec![sym("and-r"), 5, 8, 19],
            vec![sym("b"), 12],
            vec![sym("lbl"), 13],
            vec![sym("sub-i"), 5, 0, 1],
            vec![sym("lbl"), 12],
            vec![sym("lbl"), 11],
            vec![sym("ret")]
        ]
    );
    let sm_ent = xa_be_a64_peephole(
        vec![
            vec![sym("lbl"), 11],
            vec![sym("add-r"), 0, 0, 5],
            vec![sym("cbz"), 0, 12],
            vec![sym("movz"), 5, 7, 0],
            vec![sym("cbnz"), 9, 11],
            vec![sym("movz"), 5, 9, 0],
            vec![sym("lbl"), 12],
            vec![sym("ret")]
        ]
    );
    let sm_ok = (
        (xa_be_a64_ir_index_exact(sm_out, vec![sym("movz"), 5, 7, 0], 0) >= 0) &&
        (
            (xa_be_a64_ir_index_exact(sm_out, vec![sym("movz"), 5, 7, 0], 0) < xa_be_a64_ir_index_exact(sm_out, vec![sym("cbnz"), 9, 12], 0)) &&
            (
                (xa_be_a64_ir_index_exact(sm_rev, vec![sym("movz"), 5, 7, 0], 0) >= 0) &&
                (
                    (xa_be_a64_ir_index_exact(sm_rev, vec![sym("movz"), 5, 7, 0], 0) < xa_be_a64_ir_index_exact(sm_rev, vec![sym("cbnz"), 9, 11], 0)) &&
                    (xa_be_a64_ir_index_exact(sm_ent, vec![sym("movz"), 5, 7, 0], 0) > xa_be_a64_ir_index_exact(sm_ent, vec![sym("add-r"), 0, 0, 5], 0))
                )
            )
        )
    );
    if ((w_ccmp_eq == 4198566436) &&
        (w_ccmp_gt == 4198681124) &&
        al_truthy(&(chk_ok)) &&
        al_truthy(&(chk_bad_imm)) &&
        al_truthy(&(chk_bad_nzcv)) &&
        al_truthy(&(mv3_ok)) &&
        al_truthy(&(dia_ok)) &&
        al_truthy(&(thr_ok)) &&
        al_truthy(&(sm_ok))) {
        true
    } else {
        panic!("{}", concat("a64 r12 selftest failed: ", format_sexp(
    vec![
        sym("weq"),
        w_ccmp_eq,
        sym("wgt"),
        w_ccmp_gt,
        sym("chk"),
        chk_ok,
        sym("bimm"),
        chk_bad_imm,
        sym("bnzcv"),
        chk_bad_nzcv,
        sym("mv3"),
        mv3_ok,
        sym("dia"),
        dia_ok,
        sym("thr"),
        thr_ok,
        sym("sm"),
        sm_ok,
        sym("dbool"),
        dia_bool,
        sym("dalu"),
        dia_alu,
        sym("dcbz"),
        dia_cbz,
        sym("dheap"),
        dia_heap_no,
        sym("dnzcv"),
        dia_nzcv_no,
        sym("smout"),
        sm_out,
        sym("smrev"),
        sm_rev,
        sym("sment"),
        sm_ent
    ]
)));
    }
}

/// Decode the low word of a small ELF fixture's 64-bit header field using the Stage-0 reader primitives.
// local
fn xa_be_a64_test_read_u32(s: Val, i: Val) -> Val {
    (al_at(s, i) | (al_wrap((al_at(s, al_wrap((i + 1))) << 8)) | (al_wrap((al_at(s, al_wrap((i + 2))) << 16)) | al_wrap((al_at(s, al_wrap((i + 3))) << 24)))))
}

/// Exercise file/memory sizes and a data relocation to a moved standalone buffer.
// local
fn xa_be_a64_acr_bss_selftest() -> Val {
    let forms = vec![vec![sym("lbl"), "_start"]];
    let ch = xa_be_a64_stream_finish_chunk(xa_be_a64_stream_add_fn_ir(forms, 0, xa_be_a64_stream_new(0, None)));
    let rt_data = vec![vec![sym("lbl"), "rt_unix_fd_tab"], vec![sym("zeros"), 32768]];
    let user_data = vec![vec![sym("lbl"), "ptr"], vec![sym("addr"), "rt_unix_fd_tab"]];
    let elf = xa_be_a64_link_acr_packed(vec![ch], rt_data, user_data);
    let s = xa_chunks_to_bytes(tail(elf));
    let data_off = xa_be_a64_test_read_u32(s, 128);
    let data_va = xa_be_a64_test_read_u32(s, 136);
    (
        (xa_be_a64_test_read_u32(s, 152) == 8) &&
        (
            (xa_be_a64_test_read_u32(s, 160) == 32784) &&
            (
                (s.len() == al_wrap((data_off + 8))) &&
                (xa_be_a64_test_read_u32(s, data_off) == al_wrap((data_va + 16)))
            )
        )
    )
}

/// Exercise a split pair, both GPR dependencies, and the signed scaled offset limits.
// local
fn xa_be_a64_r16_pair_selftest() -> Val {
    let split = vec![
        vec![sym("ldur-x"), 1, 29, -16],
        vec![sym("add-i"), 5, 2, 1],
        vec![sym("add-i"), 6, 1, 2],
        vec![sym("ldur-x"), 2, 29, -8]
    ];
    let blocked = vec![
        vec![sym("ldur-x"), 1, 29, -16],
        vec![sym("add-i"), 5, 1, 1],
        vec![sym("add-i"), 6, 2, 2],
        vec![sym("ldur-x"), 2, 29, -8]
    ];
    let out_of_range = vec![
        vec![sym("ldr-x"), 1, 0, 512],
        vec![sym("movz"), 4, 1, 0],
        vec![sym("movz"), 5, 1, 0],
        vec![sym("ldr-x"), 2, 0, 520]
    ];
    let base_changed = vec![
        vec![sym("str-x"), 1, 3, 0],
        vec![sym("add-i"), 3, 3, 8],
        vec![sym("movz"), 4, 1, 0],
        vec![sym("str-x"), 2, 3, 8]
    ];
    (
        (xa_be_a64_peep_pair_ldst(split, None) == vec![vec![sym("add-i"), 5, 2, 1], vec![sym("ldp-off"), 1, 2, 29, -2], vec![sym("add-i"), 6, 1, 2]]) &&
        (
            (xa_be_a64_peep_pair_ldst(blocked, None) == blocked) &&
            (
                (xa_be_a64_peep_pair_ldst(base_changed, None) == base_changed) &&
                (
                    (xa_be_a64_peep_pair_ldst(out_of_range, None) == out_of_range) &&
                    (xa_be_a64_peep_pair_ldst(
                        vec![
                            vec![sym("ldr-x"), 1, 0, 512],
                            vec![sym("movz"), 4, 1, 0],
                            vec![sym("movz"), 5, 1, 0],
                            vec![sym("ldr-x"), 2, 0, 504]
                        ],
                        None
                    ) == vec![vec![sym("movz"), 4, 1, 0], vec![sym("movz"), 5, 1, 0], vec![sym("ldp-off"), 2, 1, 0, 63]])
                )
            )
        )
    )
}

/// Place one branch at an exact signed displacement and check both streaming and non-streaming layout.
// local
fn xa_be_a64_r16_branch_limit(op: Val, far_op: Val, limit: Val, delta: Val) -> Val {
    let bit_p = al_eq(op, sym("tbz"));
    let br = (if al_truthy(&(bit_p)) { vec![op, 0, 63, 2] } else { vec![op, 0, 2] });
    let forms = if (delta < 0) {
        vec![
            vec![sym("lbl"), 2],
            vec![sym("ret")],
            vec![sym("zeros"), al_wrap((al_wrap((0 - delta)) - 4))],
            br,
            vec![sym("ret")]
        ]
    } else {
        vec![br, vec![sym("zeros"), al_wrap((delta - 4))], vec![sym("lbl"), 2], vec![sym("ret")]]
    };
    let layout = xa_be_a64_fn_layout_fixpoint(forms, 0, 4194304, HashMap::new(), None);
    let raw = xa_be_a64_layout_code_fixpoint(forms, 0, 4194304);
    let expected = (if ((delta >= al_wrap((0 - limit))) && (delta < limit)) { op } else { far_op });
    let pos = (if (delta < 0) { 3 } else { 0 });
    (
        al_eq(head(nth(pos, nth(4, layout))), expected) &&
        al_eq(head(nth(pos, nth(2, raw))), expected)
    )
}

/// Check both endpoints, and require a second layout round when a long CBZ pushes TBZ out of range.
// local
fn xa_be_a64_r16_branch_selftest() -> Val {
    let cascade = vec![
        vec![sym("tbz"), 0, 63, 1],
        vec![sym("cbnz"), 1, 2],
        vec![sym("zeros"), 32756],
        vec![sym("lbl"), 1],
        vec![sym("ret")],
        vec![sym("zeros"), 1048576],
        vec![sym("lbl"), 2],
        vec![sym("ret")]
    ];
    let wide = nth(4, xa_be_a64_fn_layout_fixpoint(cascade, 0, 4194304, HashMap::new(), None));
    let wide_raw = nth(2, xa_be_a64_layout_code_fixpoint(cascade, 0, 4194304));
    if al_truthy(&(xa_be_a64_r16_branch_limit(sym("tbz"), sym("tbz-far"), 32768, 32764))) {
        if al_truthy(&(xa_be_a64_r16_branch_limit(sym("tbz"), sym("tbz-far"), 32768, 32768))) {
            if al_truthy(&(xa_be_a64_r16_branch_limit(sym("tbz"), sym("tbz-far"), 32768, -32768))) {
                if al_truthy(&(xa_be_a64_r16_branch_limit(sym("tbz"), sym("tbz-far"), 32768, -32772))) {
                    if al_truthy(&(xa_be_a64_r16_branch_limit(sym("cbnz"), sym("cbnz-far"), 1048576, 1048572))) {
                        if al_truthy(&(xa_be_a64_r16_branch_limit(sym("cbnz"), sym("cbnz-far"), 1048576, 1048576))) {
                            if al_truthy(&(xa_be_a64_r16_branch_limit(sym("cbnz"), sym("cbnz-far"), 1048576, -1048576))) {
                                if al_truthy(&(xa_be_a64_r16_branch_limit(sym("cbnz"), sym("cbnz-far"), 1048576, -1048580))) {
                                    (
                                        (head(wide) == vec![sym("tbz-far"), 0, 63, 1]) &&
                                        ((head(tail(wide)) == vec![sym("cbnz-far"), 1, 2]) && (wide_raw == wide))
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

/// Verify `xa-be-a64-cold-call-sw` never clobbers a later entry-copy source register (`x1..x7`)
/// when remapping an earlier callee-saved register (e.g. `(mov-rr 19 0) (mov-rr 20 7)`).
pub fn xa_be_a64_ccsw_ec_clobber_selftest() -> Val {
    let fr2 = vec![
        sym("a64-frame"),
        None,
        None,
        0,
        0,
        0,
        0,
        None,
        vec![cons("x19", -16), cons("x20", -24)],
        None,
        None,
        None,
        -48,
        -64,
        -80,
        -96,
        32,
        None,
        None,
        None,
        None,
        0,
        0,
        None,
        24,
        None,
        0,
        None
    ];
    let fr3 = vec![
        sym("a64-frame"),
        None,
        None,
        0,
        0,
        0,
        0,
        None,
        vec![cons("x19", -16), cons("x20", -24), cons("x21", -32)],
        None,
        None,
        None,
        -48,
        -64,
        -80,
        -96,
        32,
        None,
        None,
        None,
        None,
        0,
        0,
        None,
        32,
        None,
        0,
        None
    ];
    let body = vec![
        vec![sym("add-i"), 8, 1, 1],
        vec![sym("add-i"), 9, 2, 1],
        vec![sym("add-i"), 10, 3, 1],
        vec![sym("add-i"), 11, 4, 1],
        vec![sym("add-i"), 12, 4, 2],
        vec![sym("add-r"), 13, 8, 9],
        vec![sym("add-r"), 14, 10, 11],
        vec![sym("add-r"), 15, 12, 13],
        vec![sym("add-r"), 0, 14, 15],
        vec![sym("cbnz"), 1, 99]
    ];
    let ir2 = xa_append_fast(
        vec![
            vec![sym("lbl"), "ccsw_ec2"],
            vec![sym("stp-pre"), 29, 30, 31, -2],
            vec![sym("mov-rr"), 29, 31],
            vec![sym("sub-i"), 31, 31, 32],
            vec![sym("stur-x"), 31, 29, -8],
            vec![sym("stur-x"), 19, 29, -16],
            vec![sym("stur-x"), 20, 29, -24],
            vec![sym("mov-rr"), 19, 0],
            vec![sym("mov-rr"), 20, 7]
        ],
        xa_append_fast(
            body,
            vec![
                vec![sym("add-r"), 0, 19, 20],
                vec![sym("str-x"), 31, 28, 224],
                vec![sym("ldur-x"), 19, 29, -16],
                vec![sym("ldur-x"), 20, 29, -24],
                vec![sym("mov-rr"), 31, 29],
                vec![sym("ldp-post"), 29, 30, 31, 2],
                vec![sym("ret")],
                vec![sym("lbl"), 99],
                vec![sym("mov-rr"), 0, 19],
                vec![sym("mov-rr"), 1, 20],
                vec![sym("bl"), "rt_add2"],
                vec![sym("add-r"), 0, 0, 19],
                vec![sym("add-r"), 0, 0, 20],
                vec![sym("str-x"), 31, 28, 224],
                vec![sym("ldur-x"), 19, 29, -16],
                vec![sym("ldur-x"), 20, 29, -24],
                vec![sym("mov-rr"), 31, 29],
                vec![sym("ldp-post"), 29, 30, 31, 2],
                vec![sym("ret")]
            ]
        )
    );
    let out2 = xa_be_a64_cold_call_sw(ir2, fr2, None, None, None, xa_cmod_new());
    let ok2 = if al_truthy(&(xa_be_a64_ir_has_exact_op_p(out2, vec![sym("mov-rr"), 6, 0]))) {
        if (!(al_truthy(&(xa_be_a64_ir_has_exact_op_p(out2, vec![sym("mov-rr"), 7, 0]))))) {
            if (!(al_truthy(&(xa_be_a64_ir_has_exact_op_p(out2, vec![sym("mov-rr"), 6, 7]))))) {
                xa_be_a64_ir_has_exact_op_p(out2, vec![sym("add-r"), 0, 6, 7])
            } else {
                None
            }
        } else {
            None
        }
    } else {
        None
    };
    let ir3 = xa_append_fast(
        vec![
            vec![sym("lbl"), "ccsw_ec3"],
            vec![sym("stp-pre"), 29, 30, 31, -2],
            vec![sym("mov-rr"), 29, 31],
            vec![sym("sub-i"), 31, 31, 32],
            vec![sym("stur-x"), 31, 29, -8],
            vec![sym("stur-x"), 19, 29, -16],
            vec![sym("stur-x"), 20, 29, -24],
            vec![sym("stur-x"), 21, 29, -32],
            vec![sym("mov-rr"), 19, 0],
            vec![sym("mov-rr"), 20, 7],
            vec![sym("mov-rr"), 21, 7]
        ],
        xa_append_fast(
            body,
            vec![
                vec![sym("add-r"), 0, 19, 20],
                vec![sym("add-r"), 0, 0, 21],
                vec![sym("str-x"), 31, 28, 224],
                vec![sym("ldur-x"), 19, 29, -16],
                vec![sym("ldur-x"), 20, 29, -24],
                vec![sym("ldur-x"), 21, 29, -32],
                vec![sym("mov-rr"), 31, 29],
                vec![sym("ldp-post"), 29, 30, 31, 2],
                vec![sym("ret")],
                vec![sym("lbl"), 99],
                vec![sym("mov-rr"), 0, 19],
                vec![sym("mov-rr"), 1, 20],
                vec![sym("bl"), "rt_add2"],
                vec![sym("add-r"), 0, 0, 21],
                vec![sym("str-x"), 31, 28, 224],
                vec![sym("ldur-x"), 19, 29, -16],
                vec![sym("ldur-x"), 20, 29, -24],
                vec![sym("ldur-x"), 21, 29, -32],
                vec![sym("mov-rr"), 31, 29],
                vec![sym("ldp-post"), 29, 30, 31, 2],
                vec![sym("ret")]
            ]
        )
    );
    let out3 = xa_be_a64_cold_call_sw(ir3, fr3, None, None, None, xa_cmod_new());
    let ok3 = if (!(al_truthy(&(xa_be_a64_ir_has_exact_op_p(out3, vec![sym("mov-rr"), 7, 0]))))) {
        if al_truthy(&(xa_be_a64_ir_has_exact_op_p(out3, vec![sym("mov-rr"), 6, 0]))) {
            xa_be_a64_ir_has_exact_op_p(out3, vec![sym("mov-rr"), 5, 7])
        } else {
            None
        }
    } else {
        None
    };
    (if al_truthy(&(ok2)) { ok3 } else { None })
}

/// Comprehensive AArch64 backend self-test covering ARMv8 word encodings, 2-segment & packed ELF64,
/// full/fast RA, peephole, bitmask N=0, branch widening/fusion, atomics, trampolines, and runtime shaker.
pub fn xa_be_a64_selftest() -> Val {
    let _encoder_bit_pattern_spot_vals = xa_be_a64_selftest_encoder_bit_pattern_spot();
    let lmod = head(_encoder_bit_pattern_spot_vals);
    let cmod0 = nth(1, _encoder_bit_pattern_spot_vals);
    let fmap = nth(2, _encoder_bit_pattern_spot_vals);
    let irs = nth(3, _encoder_bit_pattern_spot_vals);
    let ir_arith = nth(4, _encoder_bit_pattern_spot_vals);
    let ir_reg = nth(5, _encoder_bit_pattern_spot_vals);
    let mfr = nth(6, _encoder_bit_pattern_spot_vals);
    let mfn = nth(7, _encoder_bit_pattern_spot_vals);
    let cas_ir = nth(8, _encoder_bit_pattern_spot_vals);
    let _raw_string_data_records_vals = xa_be_a64_selftest_raw_string_data_records(cmod0, fmap, cas_ir);
    let bad_chk = head(_raw_string_data_records_vals);
    let bad_big = nth(1, _raw_string_data_records_vals);
    let bad_stl = nth(2, _raw_string_data_records_vals);
    let bad_ord = nth(3, _raw_string_data_records_vals);
    let m4b_sys_ok = nth(4, _raw_string_data_records_vals);
    let ir_al = nth(5, _raw_string_data_records_vals);
    let ir_fl = nth(6, _raw_string_data_records_vals);
    let ir_sy = nth(7, _raw_string_data_records_vals);
    let tr_ir = nth(8, _raw_string_data_records_vals);
    let tr_stubs = nth(9, _raw_string_data_records_vals);
    let _audit_backstops_root_gating_vals = xa_be_a64_selftest_audit_backstops_root_gating(cmod0, fmap, mfr, m4b_sys_ok, ir_al, ir_fl, ir_sy, tr_ir, tr_stubs);
    let shk_u = head(_audit_backstops_root_gating_vals);
    let m4b_ok = nth(1, _audit_backstops_root_gating_vals);
    let lim_ok = nth(2, _audit_backstops_root_gating_vals);
    let er_nojit = nth(3, _audit_backstops_root_gating_vals);
    let gate_ok = nth(4, _audit_backstops_root_gating_vals);
    let rx_vm = nth(5, _audit_backstops_root_gating_vals);
    let rx_lm = nth(6, _audit_backstops_root_gating_vals);
    let rx_l64 = nth(7, _audit_backstops_root_gating_vals);
    let rx_l32 = nth(8, _audit_backstops_root_gating_vals);
    let rx_l1 = nth(9, _audit_backstops_root_gating_vals);
    let rx_lf64 = nth(10, _audit_backstops_root_gating_vals);
    let rx_s64 = nth(11, _audit_backstops_root_gating_vals);
    let rx_s32 = nth(12, _audit_backstops_root_gating_vals);
    let rx_d16 = nth(13, _audit_backstops_root_gating_vals);
    let rx_sc3 = nth(14, _audit_backstops_root_gating_vals);
    let shift_ok = nth(15, _audit_backstops_root_gating_vals);
    let _r3_checks_combined_rt_vals = xa_be_a64_selftest_r3_checks_combined_rt(shk_u, rx_l64, rx_l32, rx_l1, rx_lf64, rx_s64, rx_s32, rx_d16, rx_sc3);
    let rx_ok = head(_r3_checks_combined_rt_vals);
    let cbz_lbls = nth(1, _r3_checks_combined_rt_vals);
    let w_cbz = nth(2, _r3_checks_combined_rt_vals);
    let w_cbnz = nth(3, _r3_checks_combined_rt_vals);
    let w_cbz_far = nth(4, _r3_checks_combined_rt_vals);
    let bad_cbz = nth(5, _r3_checks_combined_rt_vals);
    let widen_cbz = nth(6, _r3_checks_combined_rt_vals);
    let rt_full_pr = nth(7, _r3_checks_combined_rt_vals);
    let rt_shk_pr = nth(8, _r3_checks_combined_rt_vals);
    let r3_mod = nth(9, _r3_checks_combined_rt_vals);
    let _r4_perf_codegen_checks_vals = xa_be_a64_selftest_r4_perf_codegen_checks(lmod, cmod0, fmap, irs, ir_arith, ir_reg, mfn, tr_ir, cbz_lbls, w_cbz, w_cbnz, w_cbz_far, bad_cbz, widen_cbz, rt_full_pr, rt_shk_pr, r3_mod);
    let ir_leaf_ok = head(_r4_perf_codegen_checks_vals);
    let ir_leaf_fr = nth(1, _r4_perf_codegen_checks_vals);
    let ir_mem = nth(2, _r4_perf_codegen_checks_vals);
    let lf_id_2p = nth(3, _r4_perf_codegen_checks_vals);
    let r4_ok = nth(4, _r4_perf_codegen_checks_vals);
    let r3_ok = nth(5, _r4_perf_codegen_checks_vals);
    let sb_tr_ir = nth(6, _r4_perf_codegen_checks_vals);
    let ir_clo = nth(4, irs);
    let abi_f64str = xa_be_a64_rt_abi("rt_f64_to_str_raw");
    let bm0 = xa_be_a64_encode_bitmask(6148914691236517205);
    let imm_bm0 = reverse(xa_be_a64_emit_imm64_onto(0, 6148914691236517205, None));
    let _r5_irs_vals = xa_be_a64_selftest_r5_irs(cmod0, mfr, rx_vm, rx_lm);
    let peep_out = head(_r5_irs_vals);
    let sd16_ir = nth(1, _r5_irs_vals);
    let ovf_add_r = nth(2, _r5_irs_vals);
    let addc_neg_r = nth(3, _r5_irs_vals);
    let fma_ir = nth(4, _r5_irs_vals);
    let r5_mod = nth(5, _r5_irs_vals);
    let r5_irs = nth(6, _r5_irs_vals);
    let ir_r5_tst = nth(0, r5_irs);
    let r5_ok = xa_be_a64_selftest_r5_ok(cmod0, er_nojit, sb_tr_ir, ir_clo, abi_f64str, bm0, imm_bm0, peep_out, sd16_ir, ovf_add_r, addc_neg_r, fma_ir, r5_mod, r5_irs, ir_r5_tst);
    let _adversarial_audit_regressions_bjoin_vals = xa_be_a64_selftest_adversarial_audit_regressions_bjoin(cmod0, sb_tr_ir);
    let r15_ok = head(_adversarial_audit_regressions_bjoin_vals);
    let adv_ok = nth(1, _adversarial_audit_regressions_bjoin_vals);
    if (al_truthy(&(xa_be_a64_far_unconditional_selftest())) &&
        al_truthy(&(xa_be_a64_neon_selftest())) &&
        al_truthy(&(xa_be_a64_w256_selftest())) &&
        al_truthy(&(xa_be_a64_scalar_dens_selftest())) &&
        al_truthy(&(xa_be_a64_opt_codegen_selftest())) &&
        al_truthy(&(xa_be_a64_p4_codegen_selftest())) &&
        al_truthy(&(xa_be_a64_r2_codegen_selftest())) &&
        al_truthy(&(xa_be_a64_r3_codegen_selftest())) &&
        al_truthy(&(xa_be_a64_cmp0_tst_selftest())) &&
        al_truthy(&(xa_be_a64_shcmp_reuse_selftest())) &&
        al_truthy(&(xa_be_a64_r12_selftest())) &&
        al_truthy(&(xa_be_a64_ccsw_ec_clobber_selftest())) &&
        stringp(xa_be_a64_leaf_selftest()) &&
        head(bad_chk).is_none() &&
        head(bad_big).is_none() &&
        head(bad_stl).is_none() &&
        head(bad_ord).is_none() &&
        al_truthy(&(m4b_ok)) &&
        al_truthy(&(lim_ok)) &&
        al_truthy(&(gate_ok)) &&
        al_truthy(&(rx_ok)) &&
        al_truthy(&(shift_ok)) &&
        al_truthy(&(r3_ok)) &&
        al_truthy(&(r4_ok)) &&
        al_truthy(&(r5_ok)) &&
        al_truthy(&(adv_ok))) {
        true
    } else {
        panic!("{}", concat("a64 selftest failed: ", format_sexp(
    vec![
        sym("m4b"),
        m4b_ok,
        sym("lim"),
        lim_ok,
        sym("gate"),
        gate_ok,
        sym("rx"),
        rx_ok,
        sym("shift"),
        shift_ok,
        sym("r3"),
        r3_ok,
        sym("r4"),
        r4_ok,
        sym("r5"),
        r5_ok,
        sym("r15"),
        r15_ok,
        sym("wcbz"),
        w_cbz,
        sym("wcbnz"),
        w_cbnz,
        sym("wcfar"),
        w_cbz_far,
        sym("badcbz"),
        head(bad_cbz),
        sym("widen"),
        xa_be_a64_ir_has_op_p(nth(2, widen_cbz), sym("cbz-far")),
        sym("reg-stp"),
        xa_be_a64_ir_has_op_p(ir_reg, sym("stp-pre")),
        sym("leaf-stp"),
        xa_be_a64_ir_has_op_p(ir_leaf_ok, sym("stp-pre")),
        sym("lfr-stp"),
        xa_be_a64_ir_has_op_p(ir_leaf_fr, sym("stp-pre")),
        sym("lfid"),
        lf_id_2p,
        sym("c0id"),
        xa_cmod_xcmid(cmod0),
        sym("arith-csel"),
        xa_be_a64_ir_has_op_p(ir_arith, sym("csel")),
        sym("leaf-csel"),
        xa_be_a64_ir_has_op_p(ir_leaf_ok, sym("csel")),
        sym("leaf-ir"),
        ir_leaf_ok,
        sym("mem-ir"),
        ir_mem,
        sym("w64"),
        xa_be_a64_inst_word(vec![sym("ldr-rx"), 0, 1, 2, 1], 0, HashMap::new()),
        sym("w32"),
        xa_be_a64_inst_word(vec![sym("ldrsw-rx"), 0, 1, 2, 1], 0, HashMap::new()),
        sym("ws64"),
        xa_be_a64_inst_word(vec![sym("str-rx"), 0, 1, 2, 0], 0, HashMap::new()),
        sym("l64"),
        rx_l64,
        sym("l32"),
        rx_l32,
        sym("l1"),
        rx_l1,
        sym("lf64"),
        rx_lf64,
        sym("s64"),
        rx_s64,
        sym("s32"),
        rx_s32,
        sym("d16"),
        rx_d16,
        sym("sc3"),
        rx_sc3
    ]
)));
    }
}

/// Verify AArch64 `raw-mv` peephole/liveness/RCS invariants: `(str-x 31 28 224)` after an unknown call must NEVER kill
/// live `x1..x7` return lanes, enable `ret1-m` `fold-mov-cmp-br`, or narrow the RCS/peephole `ret` exit-live masks.
/// Every case also runs the legacy (`raw-mv-p = nil`) path and requires it to differ, so no check passes vacuously.
pub fn xa_be_a64_raw_mv_peep_selftest() -> Val {
    let dce_ir = vec![
        vec![sym("lbl"), "rmv_dce"],
        vec![sym("bl"), "xfn_rmv_callee"],
        vec![sym("str-x"), 31, 28, 224],
        vec![sym("movz"), 1, 5, 0],
        vec![sym("movz"), 2, 7, 0],
        vec![sym("ret")]
    ];
    let dce_rmv = xa_be_a64_peephole_core_sv_ex(dce_ir, -1000000000, true, None, None, true);
    let dce_sv = xa_be_a64_peephole_core_sv_ex(dce_ir, -1000000000, true, None, None, None);
    let r1_ir = vec![
        vec![sym("lbl"), "rmv_ret1"],
        vec![sym("mov-rr"), 1, 0],
        vec![sym("cmp-i"), 1, 0],
        vec![sym("bcond"), "eq", 10],
        vec![sym("movz"), 1, 9, 0],
        vec![sym("ret")],
        vec![sym("lbl"), 10],
        vec![sym("str-x"), 31, 28, 224],
        vec![sym("ret")]
    ];
    let r1_rmv = xa_be_a64_peephole_core_sv_ex(r1_ir, -1000000000, true, None, None, true);
    let r1_sv = xa_be_a64_peephole_core_sv_ex(r1_ir, -1000000000, true, None, None, None);
    let ex_ir = vec![
        vec![sym("lbl"), "rmv_ex"],
        vec![sym("bl"), "xfn_rmv_callee"],
        vec![sym("str-x"), 31, 28, 224],
        vec![sym("ret")]
    ];
    let pb_rmv = head(nth(
        0,
        xa_be_a64_peep_split_blks_ex(
            ex_ir,
            0,
            None,
            None,
            None,
            0,
            0,
            477630463,
            477626369,
            None,
            true,
            None,
            HashMap::new(),
            None
        )
    ));
    let pb_sv = head(nth(
        0,
        xa_be_a64_peep_split_blks_ex(
            ex_ir,
            0,
            None,
            None,
            None,
            0,
            0,
            477630463,
            477626369,
            None,
            None,
            None,
            HashMap::new(),
            None
        )
    ));
    let rb_rmv = head(head(xa_be_a64_rcs_split_blks_ex(ex_ir, 0, None, None, None, 0, 0, 0, None, true, HashMap::new(), None)));
    let rb_sv = head(head(xa_be_a64_rcs_split_blks_ex(ex_ir, 0, None, None, None, 0, 0, 0, None, None, HashMap::new(), None)));
    if al_truthy(&(xa_be_a64_ir_has_exact_op_p(dce_rmv, vec![sym("movz"), 1, 5, 0]))) {
        if al_truthy(&(xa_be_a64_ir_has_exact_op_p(dce_rmv, vec![sym("movz"), 2, 7, 0]))) {
            if (!(al_truthy(&(xa_be_a64_ir_has_exact_op_p(dce_sv, vec![sym("movz"), 1, 5, 0]))))) {
                if al_truthy(&(xa_be_a64_ir_has_exact_op_p(r1_rmv, vec![sym("mov-rr"), 1, 0]))) {
                    (
                        (!(al_truthy(&(xa_be_a64_ir_has_exact_op_p(r1_sv, vec![sym("mov-rr"), 1, 0]))))) &&
                        (
                            (nth(5, pb_rmv) == 536346879) &&
                            (
                                (nth(5, pb_sv) == 536346625) &&
                                ((nth(5, rb_rmv) == 536346879) && (nth(5, rb_sv) == 536346625))
                            )
                        )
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
}

/// Check segment of `xa-be-a64-selftest`: Encoder bit-pattern spot checks
/// Evaluates bindings `_r16-pair` through `_e4d` in order and returns the list (lmod cmod0 fmap irs ir-arith ir-reg mfr mfn cas-ir) consumed by later checks.
// local
fn xa_be_a64_selftest_encoder_bit_pattern_spot() -> Val {
    let _r16_pair = if al_truthy(&(xa_be_a64_r16_pair_selftest())) {
        true
    } else {
        panic!("{}", "a64 R16 pairing selftest failed")
    };
    let _r16_branch = if al_truthy(&(xa_be_a64_r16_branch_selftest())) {
        true
    } else {
        panic!("{}", "a64 R16 branch range selftest failed")
    };
    let _raw_mv_peep = if al_truthy(&(xa_be_a64_raw_mv_peep_selftest())) {
        true
    } else {
        panic!("{}", "a64 raw-mv peephole selftest failed")
    };
    let _acr_bss_check = if al_truthy(&(xa_be_a64_acr_bss_selftest())) {
        true
    } else {
        panic!("{}", "a64 ACR BSS layout selftest failed")
    };
    let _tail_frame_check = xa_be_x64_tail_frame_selftest(true);
    let _local_peep_check = if al_truthy(&(xa_be_a64_r5_local_peep_selftest())) {
        true
    } else {
        panic!("{}", "a64 R5 local peephole selftest failed")
    };
    let _pc_mixed_check = if al_truthy(&(xa_be_a64_parcopy_mixed_selftest())) {
        true
    } else {
        panic!("{}", "a64 mixed GPR/FP parcopy selftest failed")
    };
    let _cmp0_tst_check = xa_be_a64_cmp0_tst_selftest();
    let _p9_peep_check = xa_be_a64_p9_peep_selftest();
    let _rotate_check = xa_be_a64_rotate_selftest();
    let _mmio_check = xa_be_a64_mmio_selftest();
    let _r11_peep_fail = xa_be_a64_r11_peep_edge_selftest();
    let _r11_peep_check = if _r11_peep_fail.is_none() {
        true
    } else {
        panic!("{}", concat("a64 R11 peephole edge selftest failed: ", _r11_peep_fail))
    };
    let _r6_check = if al_truthy(&(xa_be_a64_r6_codegen_selftest())) {
        true
    } else {
        panic!("{}", "a64 R6 codegen selftest failed")
    };
    let w_ret = xa_be_a64_inst_word(vec![sym("ret")], 4194480, None);
    let w_svc = xa_be_a64_inst_word(vec![sym("svc"), 0], 4194480, None);
    let w_cmp_asr63 = xa_be_a64_inst_word(vec![sym("cmp-r-asr63"), 16, 0], 4194480, None);
    let w_cmpsp = xa_be_a64_inst_word(vec![sym("cmp-sp"), 31, 16], 4194480, None);
    let w_cnt = xa_be_a64_inst_word(vec![sym("cnt-8b"), 31, 31], 4194480, None);
    let w_addext = xa_be_a64_inst_word(vec![sym("add-ext"), 31, 31, 16], 4194480, None);
    let w_subext = xa_be_a64_inst_word(vec![sym("sub-ext"), 31, 31, 16], 4194480, None);
    let w_brk = xa_be_a64_inst_word(vec![sym("brk"), 1], 4194480, None);
    let w_dccvau = xa_be_a64_inst_word(vec![sym("dc-cvau"), 16], 4194480, None);
    let w_icivau = xa_be_a64_inst_word(vec![sym("ic-ivau"), 16], 4194480, None);
    let w_ctr = xa_be_a64_inst_word(vec![sym("mrs-ctr-el0"), 11], 4194480, None);
    let lbls_t = map_put(HashMap::new(), "t", cons(4259840, None));
    let w_adrp = xa_be_a64_adrp_words(0, "t", 4194480, lbls_t);
    let enc_ok = (
        (w_ret == 3596551104) &&
        (
            (w_svc == 3556769793) &&
            (
                (w_cmp_asr63 == 3951099423) &&
                (
                    (w_cmpsp == 3945817087) &&
                    (
                        (w_cnt == 237001727) &&
                        (
                            (w_addext == 2335204351) &&
                            (
                                (w_subext == 3408946175) &&
                                (
                                    (w_brk == 3558866976) &&
                                    (
                                        (w_dccvau == 3574299440) &&
                                        (
                                            (w_icivau == 3574297904) &&
                                            ((w_ctr == 3577413675) && ((head(w_adrp) == 2415919232) && (tail(w_adrp) == 2432696320)))
                                        )
                                    )
                                )
                            )
                        )
                    )
                )
            )
        )
    );
    let _e1 = if al_truthy(&(enc_ok)) {
        None
    } else {
        panic!("{}", concat("enc-ok failed: cmp-asr63=", w_cmp_asr63.to_string()))
    };
    let raw_elf = xa_be_a64_emit_raw_elf(
        vec![
            vec![sym("label"), "_start"],
            vec![sym("movz"), 0, 42, 0],
            vec![sym("movz"), 8, 93, 0],
            vec![sym("svc"), 0],
            vec![sym("ret")]
        ]
    );
    let seg2_elf = xa_be_a64_emit_elf(
        vec![
            vec![sym("lbl"), "_start"],
            vec![sym("adr-lbl"), 0, "msg"],
            vec![sym("movz"), 0, 0, 0],
            vec![sym("movz"), 8, 94, 0],
            vec![sym("svc"), 0]
        ],
        vec![vec![sym("lbl"), "msg"], vec![sym("bytes"), "ok"], vec![sym("zeros"), 6]],
        0
    );
    let _e2 = if ((head(raw_elf) > 120) &&
            (head(seg2_elf) > 176) &&
            (head(seg2_elf) < 65536) &&
            (xa_be_a64_data_seg_layout(290001, 4194304) == cons(290016, 4549856)) &&
            (xa_be_a64_data_seg_layout(65536, 4194304) == cons(65536, 4259840))) {
        None
    } else {
        panic!("{}", "elf size check failed")
    };
    let pr = xa_air_parse_str(xa_be_a64_selftest_src());
    let hmod = if al_truthy(&(head(pr))) {
        tail(pr)
    } else {
        panic!("{}", concat("selftest parse error: ", tail(pr)))
    };
    let lr = xa_air_h2l_mod(hmod);
    let lmod = (if al_truthy(&(xa_air_err_p(lr))) { panic!("{}", tail(lr)) } else { tail(lr) });
    let cmod0 = xa_cmod_new();
    let fmap = map_put(map_put(map_put(map_put(map_put(map_put(map_put(map_put(map_put(map_put(HashMap::new(), "reg_fixes", vec!["xfn_reg_fixes", "xclo_reg_fixes", 3]), "m3_features", vec!["xfn_m3_features", "xclo_m3_features", 2]), "tail_fp_swap", vec!["xfn_tail_fp_swap", "xclo_tail_fp_swap", 2]), "tail_fp_target", vec!["xfn_tail_fp_target", "xclo_tail_fp_target", 2]), "sys_demo", vec!["xfn_sys_demo", "xclo_sys_demo", 3]), "arena_catch_mv", vec!["xfn_arena_catch_mv", "xclo_arena_catch_mv", 2]), "simd_mem", vec!["xfn_simd_mem", "xclo_simd_mem", 2]), "fp10_mix", vec!["xfn_fp10_mix", "xclo_fp10_mix", 11]), "arith_ops", vec!["xfn_arith_ops", "xclo_arith_ops", 4]), "helper", vec!["xfn_helper", "xclo_helper", 7]);
    let cr_full = xa_be_a64_compile_mod_opts(lmod, fmap, cmod0, None, None);
    let cr_fast = xa_be_a64_compile_mod_opts(lmod, fmap, cmod0, true, None);
    let _full_chk = (if al_truthy(&(xa_air_err_p(cr_full))) { panic!("{}", tail(cr_full)) } else { None });
    let _fast_chk = (if al_truthy(&(xa_air_err_p(cr_fast))) { panic!("{}", tail(cr_fast)) } else { None });
    let pr_priv = xa_air_parse_str(xa_be_a64_selftest_priv_src());
    let priv_mod = if al_truthy(&(head(pr_priv))) {
        tail(pr_priv)
    } else {
        panic!("{}", concat("priv parse error: ", tail(pr_priv)))
    };
    let cr_priv = xa_be_a64_compile_mod_opts(priv_mod, fmap, cmod0, None, true);
    let _priv_chk = (if al_truthy(&(xa_air_err_p(cr_priv))) { panic!("{}", tail(cr_priv)) } else { None });
    let irs = nth(0, tail(cr_full));
    let pirs = nth(0, tail(cr_priv));
    let ir_arith = nth(1, irs);
    let ir_reg = nth(8, irs);
    let ir_sys = nth(0, pirs);
    let ir_ok = if al_truthy(&(xa_be_a64_ir_has_op_p(ir_arith, sym("smulh")))) {
        if al_truthy(&(xa_be_a64_ir_has_op_p(ir_arith, sym("cmp-r-asr63")))) {
            if al_truthy(&(xa_be_a64_ir_has_lbl_ref_p(ir_arith, "rt_sb_stack_err"))) {
                if al_truthy(&(xa_be_a64_ir_has_op_p(ir_arith, sym("fadd-d")))) {
                    if al_truthy(&(xa_be_a64_ir_has_op_p(ir_arith, sym("fcvtzs-xd")))) {
                        if al_truthy(&(xa_be_a64_ir_has_op_p(ir_sys, sym("svc")))) {
                            if al_truthy(&(xa_be_a64_ir_has_lbl_def_p(ir_sys, "my_sys_alias"))) {
                                if (!(al_truthy(&(xa_be_a64_ir_has_lbl_ref_p(ir_sys, "rt_sb_stack_err"))))) {
                                    if al_truthy(&(xa_be_a64_ir_has_exact_op_p(ir_reg, vec![sym("fmov-dx"), 30, 17]))) {
                                        (
                                            (!(al_truthy(&(xa_be_a64_ir_has_exact_op_p(ir_reg, vec![sym("fmov-dx"), 30, 16]))))) &&
                                            (xa_be_a64_ir_count_op_loop(ir_reg, sym("fcvt-ds"), 0) == 1)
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
    let _e3 = (if al_truthy(&(ir_ok)) { None } else { panic!("{}", "ir-ok check failed") });
    let mfr = vec![
        sym("a64-frame"),
        None,
        None,
        0,
        0,
        0,
        0,
        None,
        None,
        None,
        None,
        map_put(HashMap::new(), 0, -32),
        -48,
        -64,
        -80,
        -96,
        96,
        HashMap::new(),
        None,
        HashMap::new(),
        None,
        0,
        0,
        HashMap::new(),
        None,
        HashMap::new()
    ];
    let mfn = xa_air_mk_fn("m", None, None, None, None, None, HashMap::new(), None, HashMap::new(), None);
    let cvt_vm = map_put(map_put(HashMap::new(), "fx", 1), "d", 0);
    let cvt_lm = map_put(map_put(HashMap::new(), 1, "d0"), 0, vec![sym("raw-slot"), 0]);
    let cvt_ctx = vec![
        fmap,
        HashMap::new(),
        cvt_lm,
        cvt_vm,
        mfr,
        None,
        HashMap::new(),
        HashMap::new(),
        HashMap::new(),
        None
    ];
    let cvt_ins = xa_air_mk_inst(
        vec![vec!["d", "i64"]],
        "l.cvt.i64.f64",
        vec![vec![sym("var"), "fx"]],
        None,
        None,
        None
    );
    let cvt_ir = reverse(nth(0, xa_be_a64_lower_inst(cvt_ins, 0, mfn, cvt_ctx, vec![None, None, cmod0])));
    let cvt_ok = if al_truthy(&(xa_be_a64_ir_has_exact_op_p(cvt_ir, vec![sym("adds-i"), 31, 17, 1]))) {
        (!(al_truthy(&(xa_be_a64_ir_has_exact_op_p(cvt_ir, vec![sym("adds-i"), 17, 17, 1])))))
    } else {
        None
    };
    let _e4a = if al_truthy(&(cvt_ok)) {
        None
    } else {
        panic!("{}", "l.cvt.i64.f64 spilled dst check failed")
    };
    let cas_vm = map_put(map_put(map_put(map_put(map_put(HashMap::new(), "n", 4), "o", 3), "p", 2), "ok", 1), "d", 0);
    let cas_lm = map_put(map_put(map_put(map_put(map_put(HashMap::new(), 4, "x3"), 3, "x2"), 2, "x11"), 1, "x1"), 0, "x0");
    let cas_ir = reverse(
        nth(
            0,
            xa_be_a64_emit_atomic(
                "cas",
                "i64",
                vec![vec!["d", "i64"], vec!["ok", "b1"]],
                vec![vec![sym("var"), "p"], vec![sym("i"), 0], vec![sym("var"), "o"], vec![sym("var"), "n"]],
                cas_lm,
                cas_vm,
                mfr,
                HashMap::new(),
                vec![None, None, cmod0]
            )
        )
    );
    let cas_ok = (
        (!(al_truthy(&(xa_be_a64_ir_has_exact_op_p(cas_ir, vec![sym("stur-x"), 11, 29, -48]))))) &&
        (
            (!(al_truthy(&(xa_be_a64_ir_has_exact_op_p(cas_ir, vec![sym("stur-x"), 11, 29, -64]))))) &&
            (
                (!(al_truthy(&(xa_be_a64_ir_has_exact_op_p(cas_ir, vec![sym("stur-x"), 11, 29, -80]))))) &&
                (!(al_truthy(&(xa_be_a64_ir_has_exact_op_p(cas_ir, vec![sym("str-x"), 11, 31, 0])))))
            )
        )
    );
    let _e4b = (if al_truthy(&(cas_ok)) { None } else { panic!("{}", "l.cas x11 preservation check failed") });
    let lep_st = xa_be_a64_load_extra_params(true, None, mfr, vec![None, None, cmod0]);
    let _e4c = if al_truthy(&(xa_be_a64_ir_has_exact_op_p(nth(0, lep_st), vec![sym("str-x"), 31, 28, 200]))) {
        None
    } else {
        panic!("{}", "load-extra-params stale [x28+200] check failed")
    };
    let qf_r = xa_be_a64_init_qval(f64(1.5), 0, 0, cmod0, None);
    let qv_r = xa_be_a64_init_qval(xa_be_a64_norm_qval(vec![10, vec![20, 30]]), 0, 0, cmod0, None);
    let _e4d = if (pairp(nth(2, qf_r)) &&
            al_truthy(&({
                let qfi = head(nth(2, qf_r));
                (al_eq(head(qfi), sym("adr-lbl-add")) && ((nth(1, qfi) == 0) && (nth(3, qfi) == 5)))
            })) &&
            (nth(0, qv_r) >= 4)) {
        None
    } else {
        panic!("{}", "init-qval f64/nested-vec check failed")
    };
    vec![lmod, cmod0, fmap, irs, ir_arith, ir_reg, mfr, mfn, cas_ir]
}

/// Check segment of `xa-be-a64-selftest`: Raw string .data records (rt_d_w2p_proc_task "/proc/self/task/" is 16 bytes) must end 8...
/// Evaluates bindings `sg17-ir` through `tr-stubs` in order and returns the list (bad-chk bad-big bad-stl bad-ord m4b-sys-ok ir-al ir-fl ir-sy tr-ir tr-stubs) consumed by later checks.
// local
fn xa_be_a64_selftest_raw_string_data_records(cmod0: Val, fmap: Val, cas_ir: Val) -> Val {
    let sg17_ir = reverse(nth(0, xa_be_a64_store_gpr(cons(sym("mem"), -300), 17, vec![None, None, cmod0])));
    let _e4e = if (al_truthy(&(xa_be_a64_ir_has_exact_op_p(sg17_ir, vec![sym("str-x"), 16, 31, 0]))) &&
            al_truthy(&(xa_be_a64_ir_has_exact_op_p(sg17_ir, vec![sym("ldr-x"), 16, 31, 0]))) &&
            al_truthy(&(xa_be_a64_ir_has_exact_op_p(sg17_ir, vec![sym("str-x"), 17, 16, 0])))) {
        None
    } else {
        panic!("{}", "store-gpr x17 deep-slot x16 save/restore check failed")
    };
    let _e4f = if (al_truthy(&(xa_be_a64_ir_has_exact_op_p(cas_ir, vec![sym("stp-pre"), 14, 15, 31, -2]))) &&
            al_truthy(&(xa_be_a64_ir_has_exact_op_p(cas_ir, vec![sym("ldp-post"), 14, 15, 31, 2]))) &&
            (!(al_truthy(&(xa_be_a64_ir_has_exact_op_p(cas_ir, vec![sym("stur-x"), 14, 29, -80])))))) {
        None
    } else {
        panic!("{}", "emit-atomic t2/t3 stack save check failed")
    };
    let sp_off_ir = reverse(xa_be_a64_emit_store_off_onto(sym("x"), 17, 31, -300, 31, None));
    let _e4g = if al_truthy(&(xa_be_a64_ir_has_exact_op_p(sp_off_ir, vec![sym("sub-i"), 15, 31, 284]))) {
        None
    } else {
        panic!("{}", "emit-store-off-onto rn=31 offset adjust check failed")
    };
    let _e4h = if (al_truthy(&(xa_be_a64_raw_str_align_ok_p(24))) && al_truthy(&(xa_be_a64_bclo_align_ok_p()))) {
        None
    } else {
        panic!("{}", "raw string / static closure .data 8-byte alignment check failed")
    };
    let bad_chk = xa_be_a64_check_ir_opts(vec![vec![sym("lbl"), "f"], vec![sym("ret")]], None, 0, None);
    let bad_big = xa_be_a64_check_ir_opts(
        vec![vec![sym("lbl"), "f"], vec![sym("movz"), 0, 184467440737095516160i128, 0], vec![sym("ret")]],
        None,
        0,
        true
    );
    let bad_stl = xa_be_a64_check_ir_opts(
        vec![vec![sym("lbl"), "f"], vec![sym("stlxr-x"), 8, 8, 9], vec![sym("ret")]],
        None,
        0,
        true
    );
    let bad_ord = xa_be_a64_check_ir_opts(
        vec![
            vec![sym("lbl"), "f"],
            vec![sym("mov-rr"), 29, 31],
            vec![sym("stp-pre"), 29, 30, 31, -2],
            vec![sym("ret")]
        ],
        true,
        0,
        true
    );
    let m4b_sys_ok = (
        (xa_be_a64_sys_num("fchmod") == 52) &&
        (
            (xa_be_a64_sys_num("fchmodat") == 53) &&
            (
                (xa_be_a64_sys_num("prctl") == 167) &&
                (
                    (xa_be_a64_sys_num("accept4") == 242) &&
                    (
                        (xa_be_a64_sys_num("prlimit64") == 261) &&
                        (
                            (xa_be_a64_sys_num("seccomp") == 277) &&
                            ((xa_be_a64_sys_num("statx") == 291) && (xa_be_a64_sys_num("close_range") == 436))
                        )
                    )
                )
            )
        )
    );
    let m4b_src = "(air-module m4b_a64_mod (attrs privileged)\n              (func m4b_alloca_fn ((n i64)) -> (i64)\n                (attrs (effects read write) (caps))\n                (block entry ((n i64))\n                  (= (buf0 ptr) (l.alloca (i 24)))\n                  (= (buf1 ptr) (l.alloca (i 16)))\n                  (l.store (type i64) buf0 (i 0) n)\n                  (l.store (type i64) buf1 (i 0) (i 9))\n                  (= (v0 i64) (l.load (type i64) buf0 (i 0)))\n                  (= (v1 i64) (l.load (type i64) buf1 (i 0)))\n                  (= (a0 i64) (l.ptr.to.i64 buf0))\n                  (= (a1 i64) (l.ptr.to.i64 buf1))\n                  (= (s0 i64) (l.add v0 v1))\n                  (= (s1 i64) (l.xor a0 a1))\n                  (= (out i64) (l.add s0 s1))\n                  (ret out)))\n              (func m4b_flush_fn ((p i64) (n i64)) -> (i64)\n                (attrs (effects sync) (caps))\n                (block entry ((p i64) (n i64))\n                  (l.icache.flush p n)\n                  (ret n)))\n              (func m4b_sys_fn ((p i64)) -> (i64)\n                (attrs (effects read write trap div sync) (caps io))\n                (block entry ((p i64))\n                  (= (buf ptr) (l.alloca (i 256)))\n                  (= (bi i64) (l.ptr.to.i64 buf))\n                  (= (s0 i64) (l.sys (sym prctl) (i 0) (i 0) (i 0) (i 0) (i 0)))\n                  (= (s1 i64) (l.sys (sym statx) (i -100) p (i 0) (i 0) bi))\n                  (= (s2 i64) (l.sys (sym seccomp) (i 0) (i 0) (i 0)))\n                  (= (r0 i64) (l.add s0 s1))\n                  (= (out i64) (l.add r0 s2))\n                  (ret out))))";
    let m4b_pr = xa_air_parse_str(m4b_src);
    let m4b_mod = if al_truthy(&(head(m4b_pr))) {
        tail(m4b_pr)
    } else {
        panic!("{}", concat("m4b a64 parse: ", tail(m4b_pr)))
    };
    let m4b_cr = xa_be_a64_compile_mod_opts(m4b_mod, fmap, cmod0, None, true);
    let _m4b_chk = (if al_truthy(&(xa_air_err_p(m4b_cr))) { panic!("{}", tail(m4b_cr)) } else { None });
    let m4b_irs = nth(0, tail(m4b_cr));
    let ir_al = nth(0, m4b_irs);
    let ir_fl = nth(1, m4b_irs);
    let ir_sy = nth(2, m4b_irs);
    let tr_ir = xa_be_a64_trampoline_ir();
    let tr_stubs = vec![
        vec![sym("lbl"), "rt_sigaction_ign_pipe"],
        vec![sym("ret")],
        vec![sym("lbl"), "rt_init_main_stk"],
        vec![sym("ret")],
        vec![sym("lbl"), "rt_w1s_init_heap"],
        vec![sym("ret")],
        vec![sym("lbl"), "rt_intern_buf"],
        vec![sym("ret")],
        vec![sym("lbl"), "xa_init_program"],
        vec![sym("ret")],
        vec![sym("lbl"), "rt_freeze_const_globals"],
        vec![sym("ret")],
        vec![sym("lbl"), "rt_w1s_str_from_cstr"],
        vec![sym("ret")],
        vec![sym("lbl"), "rt_b_cons"],
        vec![sym("ret")],
        vec![sym("lbl"), "rt_sandbox_worker_main"],
        vec![sym("ret")],
        vec![sym("lbl"), "rt_find_export"],
        vec![sym("ret")],
        vec![sym("lbl"), "rt_b_string_to_number"],
        vec![sym("ret")],
        vec![sym("lbl"), "rt_b_parse_lisp"],
        vec![sym("ret")],
        vec![sym("lbl"), "rt_cli_args_list"],
        vec![sym("ret")],
        vec![sym("lbl"), "rt_b_car"],
        vec![sym("ret")],
        vec![sym("lbl"), "rt_b_cdr"],
        vec![sym("ret")],
        vec![sym("lbl"), "rt_b_reverse"],
        vec![sym("ret")],
        vec![sym("lbl"), "rt_apply_list"],
        vec![sym("ret")],
        vec![sym("lbl"), "rt_b_format_sexp"],
        vec![sym("ret")],
        vec![sym("lbl"), "rt_write_cstr"],
        vec![sym("ret")],
        vec![sym("lbl"), "rt_gc_run"],
        vec![sym("ret")],
        vec![sym("lbl"), "rt_err_notfn"],
        vec![sym("ret")],
        vec![sym("lbl"), "rt_err_arity"],
        vec![sym("ret")],
        vec![sym("lbl"), "rt_err_arity_clo"],
        vec![sym("ret")],
        vec![sym("lbl"), "rt_err_type"],
        vec![sym("ret")],
        vec![sym("lbl"), "rt_err_i64_val"],
        vec![sym("ret")],
        vec![sym("lbl"), "rt_err_not_vec"],
        vec![sym("ret")],
        vec![sym("lbl"), "rt_sb_stack_err"],
        vec![sym("ret")],
        vec![sym("lbl"), "rt_err_catch_depth"],
        vec![sym("ret")],
        vec![sym("lbl"), "rt_arena_unwind_to"],
        vec![sym("ret")],
        vec![sym("lbl"), "rt_arena_unwind_to_depth"],
        vec![sym("ret")],
        vec![sym("lbl"), "rt_b_vec"],
        vec![sym("ret")],
        vec![sym("lbl"), "rt_fatal_str"],
        vec![sym("ret")],
        vec![sym("lbl"), "rt_cli_file_arg"],
        vec![sym("ret")],
        vec![sym("lbl"), "rt_cli_aln_file_arg"],
        vec![sym("ret")],
        vec![sym("lbl"), "rt_cli_aln_manifest"],
        vec![sym("ret")],
        vec![sym("lbl"), "rt_cli_env_telemetry"],
        vec![sym("ret")],
        vec![sym("lbl"), "rt_cli_validate_flags"],
        vec![sym("ret")],
        vec![sym("lbl"), "rt_cli_run_repl"],
        vec![sym("ret")],
        vec![sym("lbl"), "rt_cli_run_comp_daemon"],
        vec![sym("ret")],
        vec![sym("lbl"), "rt_cli_emit_result"],
        vec![sym("ret")],
        vec![sym("lbl"), "rt_print_profile"],
        vec![sym("ret")],
        vec![sym("lbl"), "rt_w2s_jit_cli_exec"],
        vec![sym("ret")],
        vec![sym("lbl"), "rt_w2s_jit_cli_cleanup"],
        vec![sym("ret")]
    ];
    vec![bad_chk, bad_big, bad_stl, bad_ord, m4b_sys_ok, ir_al, ir_fl, ir_sy, tr_ir, tr_stubs]
}

/// Check segment of `xa-be-a64-selftest`: Audit backstops, root gating, and reg-offset loadx/storex checks
/// Evaluates bindings `tr-elf` through `shift-ok` in order and returns the list (shk-u m4b-ok lim-ok er-nojit gate-ok rx-vm rx-lm rx-l64 rx-l32 rx-l1 rx-lf64 rx-s64 rx-s32 rx-d16 rx-sc3 shift-ok) consumed by later checks.
// local
fn xa_be_a64_selftest_audit_backstops_root_gating(cmod0: Val, fmap: Val, mfr: Val, m4b_sys_ok: Val, ir_al: Val, ir_fl: Val, ir_sy: Val, tr_ir: Val, tr_stubs: Val) -> Val {
    let tr_elf = xa_be_a64_emit_elf(
        xa_append_fast(tr_ir, tr_stubs),
        xa_append_fast(
            xa_be_a64_rt_data_for(None),
            vec![
                vec![sym("lbl"), "xa_exports_table"],
                vec![sym("u64"), 0],
                vec![sym("u64"), 0],
                vec![sym("u64"), 0],
                vec![sym("lbl"), "xa_prof_table"],
                vec![sym("u64"), 0]
            ]
        ),
        0
    );
    let shk_u_pr = xa_air_parse_str("(air-module shk_u (func f ((a val) (b val)) -> (val) (attrs (effects read write alloc) (caps)) (block entry ((a val) (b val)) (= (p val) (call.rt (sym rt_b_cons) a b)) (ret p))))");
    let shk_u = (if al_truthy(&(head(shk_u_pr))) { tail(shk_u_pr) } else { panic!("{}", "shk_u parse") });
    let shk_rt = xa_be_a64_shake_rt_fns(shk_u, xa_air_rt_core_mod("aarch64"), None);
    let shk_fns = xa_air_mod_funcs(shk_rt);
    let m4b_ok = if al_truthy(&(m4b_sys_ok)) {
        if al_truthy(&(xa_be_a64_ir_has_op_p(ir_al, sym("stp-pre")))) {
            if al_truthy(&(xa_be_a64_ir_has_op_p(ir_al, sym("sub-i")))) {
                if al_truthy(&(head(xa_be_a64_check_ir_opts(ir_al, None, 0, None)))) {
                    if al_truthy(&(xa_be_a64_ir_has_op_p(ir_fl, sym("mrs-ctr-el0")))) {
                        if al_truthy(&(xa_be_a64_ir_has_op_p(ir_fl, sym("dc-cvau")))) {
                            if al_truthy(&(xa_be_a64_ir_has_op_p(ir_fl, sym("dsb-ish")))) {
                                if al_truthy(&(xa_be_a64_ir_has_op_p(ir_fl, sym("ic-ivau")))) {
                                    if al_truthy(&(xa_be_a64_ir_has_op_p(ir_fl, sym("isb")))) {
                                        if al_truthy(&(head(xa_be_a64_check_ir_opts(ir_fl, None, 0, None)))) {
                                            if al_truthy(&(xa_be_a64_ir_has_op_p(ir_sy, sym("svc")))) {
                                                if al_truthy(&(head(xa_be_a64_check_ir_opts(ir_sy, None, 0, None)))) {
                                                    if al_truthy(&(xa_be_a64_ir_has_lbl_def_p(tr_ir, "rt_call_clo"))) {
                                                        if al_truthy(&(xa_be_a64_ir_has_lbl_def_p(tr_ir, "rt_tail_guard"))) {
                                                            if al_truthy(&(xa_be_a64_ir_has_lbl_def_p(tr_ir, "rt_tail_guard_chk"))) {
                                                                if al_truthy(&(xa_be_a64_ir_has_lbl_def_p(tr_ir, "rt_call_clo_vec"))) {
                                                                    if al_truthy(&(xa_be_a64_ir_has_lbl_def_p(tr_ir, "rt_clone_thread"))) {
                                                                        if al_truthy(&(xa_be_a64_ir_has_lbl_def_p(tr_ir, "rt_jit_invoke_tramp"))) {
                                                                            if al_truthy(&(xa_be_a64_ir_has_lbl_def_p(tr_ir, "rt_sb_longjmp"))) {
                                                                                if al_truthy(&(xa_be_a64_ir_has_lbl_def_p(tr_ir, "rt_b_xa_try"))) {
                                                                                    if al_truthy(&(xa_be_a64_ir_has_lbl_def_p(tr_ir, "rt_try_catch"))) {
                                                                                        if al_truthy(&(xa_be_a64_ir_has_lbl_def_p(tr_ir, "rt_unwind_return"))) {
                                                                                            if (head(tr_elf) > 176) {
                                                                                                if al_truthy(&(nth(3, xa_be_a64_rt_abi("rt_b_i64_vec_ref")))) {
                                                                                                    if (nth(1, xa_be_a64_rt_abi("rt_call_clo_vec")) == 2) {
                                                                                                        if (nth(1, xa_be_a64_rt_abi("rt_clone_thread")) == 4) {
                                                                                                            if (nth(1, xa_be_a64_rt_abi("rt_jit_invoke_tramp")) == 7) {
                                                                                                                if (nth(1, xa_be_a64_rt_abi("rt_sb_longjmp")) == 1) {
                                                                                                                    if (!((xa_air_rt_find_fn(shk_fns, "rt_b_cons")).is_none())) {
                                                                                                                        if (!((xa_air_rt_find_fn(shk_fns, "rt_gc_run")).is_none())) {
                                                                                                                            if (xa_air_rt_find_fn(shk_fns, "rt_b_reverse")).is_none() {
                                                                                                                                if al_truthy(&(xa_be_a64_ir_has_exact_op_p(tr_ir, vec![sym("movz"), 17, 65520, 0]))) {
                                                                                                                                    if al_truthy(&(xa_be_a64_ir_has_exact_op_p(tr_ir, vec![sym("movk"), 17, 253, 1]))) {
                                                                                                                                        if al_truthy(&(xa_be_a64_ir_has_exact_op_p(tr_ir, vec![sym("str-x"), 17, 16, 4040]))) {
                                                                                                                                            if al_truthy(&(xa_be_a64_ir_has_exact_op_p(tr_ir, vec![sym("mov-rr"), 17, 31]))) {
                                                                                                                                                if al_truthy(&(xa_be_a64_ir_has_exact_op_p(tr_ir, vec![sym("cmp-r"), 16, 17]))) {
                                                                                                                                                    if (!(al_truthy(&(xa_be_a64_ir_has_exact_op_p(tr_ir, vec![sym("cmp-r"), 16, 31]))))) {
                                                                                                                                                        if al_truthy(&(xa_be_a64_ir_has_lbl_def_p(tr_ir, ".La_ccv_nomv"))) {
                                                                                                                                                            if al_truthy(&(xa_be_a64_ir_has_lbl_def_p(tr_ir, ".La_ccv_stk_ok"))) {
                                                                                                                                                                if al_truthy(&(xa_be_a64_ir_has_lbl_def_p(tr_ir, ".La_cli_chk_raw"))) {
                                                                                                                                                                    if al_truthy(&(xa_be_a64_ir_has_lbl_def_p(xa_be_a64_rt_data_for(None), "rt_opt_sbworker"))) {
                                                                                                                                                                        xa_be_a64_ir_has_exact_op_p(
                                                                                                                                                                            tail(xa_be_a64_init_program_ir(cmod0, "helper", fmap)),
                                                                                                                                                                            vec![sym("bcond"), "ne", ".La_skip_top"]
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
    };
    let lim_ok = if al_truthy(&(xa_be_a64_mv_off_ok_p(11))) {
        if (!al_truthy(&(xa_be_a64_mv_off_ok_p(12)))) {
            if al_truthy(&(xa_be_a64_fp_ret_count_ok_p(8))) {
                if (!al_truthy(&(xa_be_a64_fp_ret_count_ok_p(9)))) {
                    if al_truthy(&(xa_be_a64_extra_arg_slot_ok_p(1023, sym("gpr")))) {
                        if (!(al_truthy(&(xa_be_a64_extra_arg_slot_ok_p(1024, sym("gpr")))))) {
                            if al_truthy(&(xa_be_a64_extra_arg_slot_ok_p(1022, sym("simd")))) {
                                (!(al_truthy(&(xa_be_a64_extra_arg_slot_ok_p(1023, sym("simd"))))))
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
    let er_nojit = xa_be_a64_extra_roots(cmod0, None, None);
    let er_jit = xa_be_a64_extra_roots(cmod0, None, true);
    let stubs_nj = xa_be_a64_unused_jit_cli_stubs(shk_rt);
    let gate_ok = if (!(al_truthy(&(xa_be_a64_in_list_p("rt_sandbox_worker_main", er_nojit))))) {
        if (!(al_truthy(&(xa_be_a64_in_list_p("rt_w2s_jit_cli_exec", er_nojit))))) {
            if (!(al_truthy(&(xa_be_a64_in_list_p("rt_w2s_jit_cli_cleanup", er_nojit))))) {
                if al_truthy(&(xa_be_a64_in_list_p("rt_cli_file_arg", er_nojit))) {
                    if al_truthy(&(xa_be_a64_in_list_p("rt_cli_aln_file_arg", er_nojit))) {
                        if al_truthy(&(xa_be_a64_in_list_p("rt_cli_emit_result", er_nojit))) {
                            if al_truthy(&(xa_be_a64_in_list_p("rt_b_format_sexp", er_nojit))) {
                                if al_truthy(&(xa_be_a64_in_list_p("rt_b_parse_lisp", er_nojit))) {
                                    if al_truthy(&(xa_be_a64_in_list_p("rt_cli_args_list", er_nojit))) {
                                        if al_truthy(&(xa_be_a64_in_list_p("rt_sandbox_worker_main", er_jit))) {
                                            if al_truthy(&(xa_be_a64_in_list_p("rt_w2s_jit_cli_exec", er_jit))) {
                                                if al_truthy(&(xa_be_a64_in_list_p("rt_w2s_jit_cli_cleanup", er_jit))) {
                                                    if al_truthy(&(xa_be_a64_ir_has_lbl_def_p(stubs_nj, "rt_sandbox_worker_main"))) {
                                                        if al_truthy(&(xa_be_a64_ir_has_lbl_def_p(stubs_nj, "rt_w2s_jit_cli_exec"))) {
                                                            xa_be_a64_ir_has_lbl_def_p(stubs_nj, "rt_w2s_jit_cli_cleanup")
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
    };
    let rx_vm = map_put(map_put(map_put(HashMap::new(), "v", 2), "i", 1), "b", 0);
    let rx_lm = map_put(map_put(map_put(HashMap::new(), 2, "x2"), 1, "x1"), 0, "x0");
    let rx_l64 = reverse(
        nth(
            0,
            xa_be_a64_emit_loadx(
                cons(sym("gpr"), 2),
                vec![
                    vec![sym("imm-type"), "i64"],
                    vec![sym("var"), "b"],
                    vec![sym("var"), "i"],
                    vec![sym("imm-i"), 8],
                    vec![sym("imm-i"), 0]
                ],
                "i64",
                rx_lm,
                rx_vm,
                mfr,
                HashMap::new(),
                vec![None, None, cmod0]
            )
        )
    );
    let rx_l32 = reverse(
        nth(
            0,
            xa_be_a64_emit_loadx(
                cons(sym("gpr"), 2),
                vec![
                    vec![sym("imm-type"), "i32"],
                    vec![sym("var"), "b"],
                    vec![sym("var"), "i"],
                    vec![sym("imm-i"), 4],
                    vec![sym("imm-i"), 0]
                ],
                "i32",
                rx_lm,
                rx_vm,
                mfr,
                HashMap::new(),
                vec![None, None, cmod0]
            )
        )
    );
    let rx_l1 = reverse(
        nth(
            0,
            xa_be_a64_emit_loadx(
                cons(sym("gpr"), 2),
                vec![
                    vec![sym("imm-type"), "i64"],
                    vec![sym("var"), "b"],
                    vec![sym("var"), "i"],
                    vec![sym("imm-i"), 1],
                    vec![sym("imm-i"), 0]
                ],
                "i64",
                rx_lm,
                rx_vm,
                mfr,
                HashMap::new(),
                vec![None, None, cmod0]
            )
        )
    );
    let rx_lf64 = reverse(
        nth(
            0,
            xa_be_a64_emit_loadx(
                cons(sym("fpr"), 0),
                vec![
                    vec![sym("imm-type"), "f64"],
                    vec![sym("var"), "b"],
                    vec![sym("var"), "i"],
                    vec![sym("imm-i"), 8],
                    vec![sym("imm-i"), 0]
                ],
                "f64",
                rx_lm,
                rx_vm,
                mfr,
                HashMap::new(),
                vec![None, None, cmod0]
            )
        )
    );
    let rx_s64 = reverse(
        nth(
            0,
            xa_be_a64_emit_storex(
                vec![
                    vec![sym("imm-type"), "i64"],
                    vec![sym("var"), "b"],
                    vec![sym("var"), "i"],
                    vec![sym("imm-i"), 8],
                    vec![sym("imm-i"), 0],
                    vec![sym("var"), "v"]
                ],
                HashMap::new(),
                rx_lm,
                rx_vm,
                mfr,
                HashMap::new(),
                vec![None, None, cmod0]
            )
        )
    );
    let rx_s32 = reverse(
        nth(
            0,
            xa_be_a64_emit_storex(
                vec![
                    vec![sym("imm-type"), "i32"],
                    vec![sym("var"), "b"],
                    vec![sym("var"), "i"],
                    vec![sym("imm-i"), 4],
                    vec![sym("imm-i"), 0],
                    vec![sym("var"), "v"]
                ],
                HashMap::new(),
                rx_lm,
                rx_vm,
                mfr,
                HashMap::new(),
                vec![None, None, cmod0]
            )
        )
    );
    let rx_d16 = reverse(
        nth(
            0,
            xa_be_a64_emit_loadx(
                cons(sym("gpr"), 2),
                vec![
                    vec![sym("imm-type"), "i64"],
                    vec![sym("var"), "b"],
                    vec![sym("var"), "i"],
                    vec![sym("imm-i"), 8],
                    vec![sym("imm-i"), 16]
                ],
                "i64",
                rx_lm,
                rx_vm,
                mfr,
                HashMap::new(),
                vec![None, None, cmod0]
            )
        )
    );
    let rx_sc3 = reverse(
        nth(
            0,
            xa_be_a64_emit_loadx(
                cons(sym("gpr"), 2),
                vec![
                    vec![sym("imm-type"), "i64"],
                    vec![sym("var"), "b"],
                    vec![sym("var"), "i"],
                    vec![sym("imm-i"), 3],
                    vec![sym("imm-i"), 0]
                ],
                "i64",
                rx_lm,
                rx_vm,
                mfr,
                HashMap::new(),
                vec![None, None, cmod0]
            )
        )
    );
    let shift_b = vec![sym("var"), "b"];
    let shift_d = cons(sym("gpr"), 2);
    let shift_5 = vec![sym("imm-i"), 5];
    let shift_st = vec![None, None, cmod0];
    let shift_ok = (
        (head(xa_be_a64_emit_shift(
            "shl",
            "i64",
            shift_d,
            shift_b,
            shift_5,
            rx_lm,
            rx_vm,
            mfr,
            HashMap::new(),
            shift_st
        )) == vec![vec![sym("ubfm"), 2, 0, 59, 58]]) &&
        (
            (head(xa_be_a64_emit_shift(
                "shr",
                "i64",
                shift_d,
                shift_b,
                shift_5,
                rx_lm,
                rx_vm,
                mfr,
                HashMap::new(),
                shift_st
            )) == vec![vec![sym("ubfm"), 2, 0, 5, 63]]) &&
            (
                (head(xa_be_a64_emit_shift(
                    "sar",
                    "i64",
                    shift_d,
                    shift_b,
                    shift_5,
                    rx_lm,
                    rx_vm,
                    mfr,
                    HashMap::new(),
                    shift_st
                )) == vec![vec![sym("sbfm"), 2, 0, 5, 63]]) &&
                (
                    (head(xa_be_a64_emit_shift(
                        "sar",
                        "i8",
                        shift_d,
                        shift_b,
                        shift_5,
                        rx_lm,
                        rx_vm,
                        mfr,
                        HashMap::new(),
                        shift_st
                    )) == vec![
                        vec![sym("sbfm"), 2, 2, 0, 7],
                        vec![sym("sbfm"), 2, 2, 5, 63],
                        vec![sym("sbfm"), 2, 2, 0, 7],
                        vec![sym("mov-rr"), 2, 0]
                    ]) &&
                    (head(xa_be_a64_emit_shift(
                        "shl",
                        "i64",
                        shift_d,
                        shift_b,
                        vec![sym("imm-i"), 64],
                        rx_lm,
                        rx_vm,
                        mfr,
                        HashMap::new(),
                        shift_st
                    )) == vec![vec![sym("mov-rr"), 2, 0]])
                )
            )
        )
    );
    vec![
        shk_u,
        m4b_ok,
        lim_ok,
        er_nojit,
        gate_ok,
        rx_vm,
        rx_lm,
        rx_l64,
        rx_l32,
        rx_l1,
        rx_lf64,
        rx_s64,
        rx_s32,
        rx_d16,
        rx_sc3,
        shift_ok
    ]
}

/// Check segment of `xa-be-a64-selftest`: R3 checks: combined rt APIs, 2-pass frameless leaf, cbz/cbnz + far, csel, 8B memcpy/mem...
/// Evaluates bindings `rx-ok` through `r3-mod` in order and returns the list (rx-ok cbz-lbls w-cbz w-cbnz w-cbz-far bad-cbz widen-cbz rt-full-pr rt-shk-pr r3-mod) consumed by later checks.
// local
fn xa_be_a64_selftest_r3_checks_combined_rt(shk_u: Val, rx_l64: Val, rx_l32: Val, rx_l1: Val, rx_lf64: Val, rx_s64: Val, rx_s32: Val, rx_d16: Val, rx_sc3: Val) -> Val {
    let rx_ok = if (xa_be_a64_inst_word(vec![sym("ldr-rx"), 0, 1, 2, 1], 0, HashMap::new()) == 4167202848) {
        if (xa_be_a64_inst_word(vec![sym("ldrsw-rx"), 0, 1, 2, 1], 0, HashMap::new()) == 3097655328) {
            if (xa_be_a64_inst_word(vec![sym("str-rx"), 0, 1, 2, 0], 0, HashMap::new()) == 4163004448) {
                if al_truthy(&(xa_be_a64_ir_has_exact_op_p(rx_l64, vec![sym("ldr-rx"), 2, 0, 1, 1]))) {
                    if (xa_list_len(rx_l64) == 1) {
                        if al_truthy(&(xa_be_a64_ir_has_exact_op_p(rx_l32, vec![sym("ldrsw-rx"), 2, 0, 1, 1]))) {
                            if (xa_be_a64_ir_count_op_loop(rx_l32, sym("sbfm"), 0) == 0) {
                                if al_truthy(&(xa_be_a64_ir_has_exact_op_p(rx_l1, vec![sym("ldr-rx"), 2, 0, 1, 0]))) {
                                    if al_truthy(&(xa_be_a64_ir_has_exact_op_p(rx_lf64, vec![sym("ldr-rd"), 0, 0, 1, 1]))) {
                                        if al_truthy(&(xa_be_a64_ir_has_exact_op_p(rx_s64, vec![sym("str-rx"), 2, 0, 1, 1]))) {
                                            if (xa_list_len(rx_s64) == 1) {
                                                if al_truthy(&(xa_be_a64_ir_has_exact_op_p(rx_s32, vec![sym("str-rw"), 2, 0, 1, 1]))) {
                                                    if (xa_list_len(rx_s32) == 1) {
                                                        if al_truthy(&(xa_be_a64_ir_has_exact_op_p(rx_d16, vec![sym("add-i"), 16, 0, 16]))) {
                                                            if al_truthy(&(xa_be_a64_ir_has_exact_op_p(rx_d16, vec![sym("ldr-rx"), 2, 16, 1, 1]))) {
                                                                if (!(al_truthy(&(xa_be_a64_ir_has_op_p(rx_sc3, sym("ldr-rx")))))) {
                                                                    if al_truthy(&(head(xa_be_a64_check_ir_opts(
                                                                            cons(vec![sym("lbl"), "f"], xa_append_fast(rx_l64, vec![vec![sym("ret")]])),
                                                                            None,
                                                                            0,
                                                                            true
                                                                        )))) {
                                                                        if al_truthy(&(head(xa_be_a64_check_ir_opts(
                                                                                cons(vec![sym("lbl"), "f"], xa_append_fast(rx_l32, vec![vec![sym("ret")]])),
                                                                                None,
                                                                                0,
                                                                                true
                                                                            )))) {
                                                                            head(xa_be_a64_check_ir_opts(
                                                                                cons(vec![sym("lbl"), "f"], xa_append_fast(rx_s64, vec![vec![sym("ret")]])),
                                                                                None,
                                                                                0,
                                                                                true
                                                                            ))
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
    };
    let cbz_lbls = map_put(HashMap::new(), "t", cons(4194488, true));
    let w_cbz = xa_be_a64_inst_word(vec![sym("cbz"), 0, "t"], 4194480, cbz_lbls);
    let w_cbnz = xa_be_a64_inst_word(vec![sym("cbnz"), 1, "t"], 4194480, cbz_lbls);
    let w_cbz_far = xa_be_a64_cbz_far_words(None, 0, "t", 4194480, cbz_lbls);
    let bad_cbz = xa_be_a64_check_ir_opts(
        vec![vec![sym("lbl"), "f"], vec![sym("cbz"), 31, "f"], vec![sym("ret")]],
        None,
        0,
        true
    );
    let widen_cbz = xa_be_a64_layout_code_fixpoint(
        vec![
            vec![sym("lbl"), "s"],
            vec![sym("cbz"), 0, "far"],
            vec![sym("zeros"), 1048580],
            vec![sym("lbl"), "far"],
            vec![sym("ret")]
        ],
        0,
        0
    );
    let rt_full_pr = xa_air_rt_full_mod_and_lbl_map("aarch64");
    let rt_shk_pr = xa_air_rt_shaken_mod_and_lbl_map_opts("aarch64", shk_u, None, None);
    let r3_src = "(air-module r3_test (attrs privileged)\n              (func leaf_ok ((x i64) (y i64) (flag b1)) -> (i64)\n                (attrs (effects) (caps))\n                (block entry ((x i64) (y i64) (flag b1))\n                  (br flag (bt) (bf)))\n                (block bt ()\n                  (= (z i64) (l.add x y))\n                  (= (c b1) (l.eq z (i 0)))\n                  (br c (bz) (bnz)))\n                (block bf ()\n                  (= (s i64) (l.select flag (i 42) (i 0)))\n                  (ret s))\n                (block bz ()\n                  (ret (i 1)))\n                (block bnz ()\n                  (ret z)))\n              (func leaf_need_frame ((x ptr) (y i64)) -> (i64)\n                (attrs (effects read) (caps))\n                (block entry ((x ptr) (y i64))\n                  (= (h i64) (l.loadx (type i64) x y (i 3) (i 0)))\n                  (= (c b1) (l.eq h (i 0)))\n                  (br c (bt) (bf)))\n                (block bt ()\n                  (ret (i 7)))\n                (block bf ()\n                  (ret h)))\n              (func leaf_mulh ((x i64) (y i64)) -> (i64)\n                (attrs (effects) (caps))\n                (block entry ((x i64) (y i64))\n                  (= (h0 i64) (l.mulh x y))\n                  (= (h1 i64) (l.umulh x y))\n                  (= (s i64) (l.add h0 h1))\n                  (ret s)))\n              (func tbz_demo ((x i64) (y i64)) -> (i64)\n                (attrs (effects) (caps))\n                (block entry ((x i64) (y i64))\n                  (= (m0 i64) (l.and x (i 8)))\n                  (= (c0 b1) (l.ne m0 (i 0)))\n                  (br c0 (bset) (bclr)))\n                (block bset ()\n                  (= (m1 i64) (l.and y (i 16)))\n                  (= (c1 b1) (l.eq m1 (i 0)))\n                  (br c1 (b1set) (b1clr)))\n                (block bclr ()\n                  (ret (i 0)))\n                (block b1set ()\n                  (ret (i 1)))\n                (block b1clr ()\n                  (ret (i 2))))\n              (func mem_ops ((d ptr) (s ptr) (n i64)) -> (i64)\n                (attrs (effects read write) (caps))\n                (block entry ((d ptr) (s ptr) (n i64))\n                  (l.memcpy d s n)\n                  (l.memset d (i 65) n)\n                  (ret n))))";
    let r3_pr = xa_air_parse_str(r3_src);
    let r3_mod = if al_truthy(&(head(r3_pr))) {
        tail(r3_pr)
    } else {
        panic!("{}", concat("r3 parse: ", tail(r3_pr)))
    };
    vec![rx_ok, cbz_lbls, w_cbz, w_cbnz, w_cbz_far, bad_cbz, widen_cbz, rt_full_pr, rt_shk_pr, r3_mod]
}

/// Check segment of `xa-be-a64-selftest`: R4 perf & codegen checks:
/// Evaluates bindings `r3-fmap` through `sb-tr-ir` in order and returns the list (ir-leaf-ok ir-leaf-fr ir-mem lf-id-2p r4-ok r3-ok sb-tr-ir) consumed by later checks.
// local
fn xa_be_a64_selftest_r4_perf_codegen_checks(lmod: Val, cmod0: Val, fmap: Val, irs: Val, ir_arith: Val, ir_reg: Val, mfn: Val, tr_ir: Val, cbz_lbls: Val, w_cbz: Val, w_cbnz: Val, w_cbz_far: Val, bad_cbz: Val, widen_cbz: Val, rt_full_pr: Val, rt_shk_pr: Val, r3_mod: Val) -> Val {
    let r3_fmap = map_put(map_put(map_put(map_put(map_put(HashMap::new(), "mem_ops", vec!["xfn_mem_ops", "xclo_mem_ops", 3]), "tbz_demo", vec!["xfn_tbz_demo", "xclo_tbz_demo", 2]), "leaf_mulh", vec!["xfn_leaf_mulh", "xclo_leaf_mulh", 2]), "leaf_need_frame", vec!["xfn_leaf_need_frame", "xclo_leaf_need_frame", 2]), "leaf_ok", vec!["xfn_leaf_ok", "xclo_leaf_ok", 3]);
    let r3_cr = xa_be_a64_compile_mod_opts(r3_mod, r3_fmap, cmod0, None, true);
    let _r3_chk = (if al_truthy(&(xa_air_err_p(r3_cr))) { panic!("{}", tail(r3_cr)) } else { None });
    let r3_irs = nth(0, tail(r3_cr));
    let ir_leaf_ok = nth(0, r3_irs);
    let ir_leaf_fr = nth(1, r3_irs);
    let ir_leaf_mulh = nth(2, r3_irs);
    let ir_tbz = nth(3, r3_irs);
    let ir_mem = nth(4, r3_irs);
    let lf_fn = nth(1, xa_air_mod_funcs(r3_mod));
    let lf_2p = xa_be_a64_compile_fn_opts(lf_fn, r3_fmap, HashMap::new(), cmod0, None, true);
    let lf_id_2p = xa_cmod_xcmid(nth(1, tail(lf_2p)));
    let ir_helper = nth(0, irs);
    let skip_forms = vec![
        vec![sym("lbl"), "s"],
        vec![sym("bcond"), "eq", "e"],
        vec![sym("zeros"), 4096],
        vec![sym("lbl"), "e"],
        vec![sym("ret")]
    ];
    let skip_lay = xa_be_a64_layout_code_fixpoint(skip_forms, 0, 0);
    let w_tbz = xa_be_a64_inst_word(vec![sym("tbz"), 0, 3, "t"], 4194480, cbz_lbls);
    let w_tbnz = xa_be_a64_inst_word(vec![sym("tbnz"), 1, 35, "t"], 4194480, cbz_lbls);
    let w_tbz_far = xa_be_a64_tbz_far_words(None, 0, 3, "t", 4194480, cbz_lbls);
    let bad_tbz = xa_be_a64_check_ir_opts(
        vec![vec![sym("lbl"), "f"], vec![sym("tbz"), 0, 64, "f"], vec![sym("ret")]],
        None,
        0,
        true
    );
    let bad_numlbl = xa_be_a64_check_ir_opts(
        vec![vec![sym("lbl"), "f"], vec![sym("b"), 999999], vec![sym("ret")]],
        None,
        0,
        true
    );
    let widen_tbz = xa_be_a64_layout_code_fixpoint(
        vec![
            vec![sym("lbl"), "s"],
            vec![sym("tbz"), 0, 3, "far"],
            vec![sym("zeros"), 32772],
            vec![sym("lbl"), "far"],
            vec![sym("ret")]
        ],
        0,
        0
    );
    let lbl_new_r = xa_be_a64_new_lbl(".Ltst_", vec![None, None, cmod0]);
    let blk_lbl_r = xa_be_a64_alloc_blk_lbls(0, 2, HashMap::new(), cmod0);
    let xao_tbz_loc = xa_be_a64_enc_text_xao(
        vec![
            vec![sym("lbl"), "fn_t"],
            vec![sym("lbl"), 12345],
            vec![sym("tbz"), 0, 3, 12345],
            vec![sym("ret")]
        ]
    );
    let xao_tbz_ext = xa_be_a64_enc_text_xao(vec![vec![sym("lbl"), "fn_e"], vec![sym("tbnz"), 1, 33, "ext_tgt"], vec![sym("ret")]]);
    let mh_vm = map_put(map_put(map_put(HashMap::new(), "b", 2), "a", 1), "d", 0);
    let mh_lm = map_put(map_put(map_put(HashMap::new(), 2, vec![sym("raw-slot"), 2]), 1, vec![sym("raw-slot"), 1]), 0, vec![sym("raw-slot"), 0]);
    let mh_fr = vec![
        sym("a64-frame"),
        None,
        None,
        0,
        0,
        0,
        0,
        None,
        None,
        None,
        None,
        map_put(map_put(map_put(HashMap::new(), 2, -32), 1, -24), 0, -16),
        -48,
        -64,
        -80,
        -96,
        96,
        HashMap::new(),
        None,
        HashMap::new(),
        None,
        0,
        0,
        HashMap::new(),
        None,
        HashMap::new()
    ];
    let mh_ctx = vec![
        fmap,
        HashMap::new(),
        mh_lm,
        mh_vm,
        mh_fr,
        None,
        HashMap::new(),
        HashMap::new(),
        HashMap::new(),
        None
    ];
    let mh_ins = xa_air_mk_inst(
        vec![vec!["d", "i64"]],
        "l.umulh",
        vec![vec![sym("var"), "a"], vec![sym("var"), "b"]],
        None,
        None,
        None
    );
    let mh_ir = reverse(nth(0, xa_be_a64_lower_inst(mh_ins, 0, mfn, mh_ctx, vec![None, None, cmod0])));
    let mir_no_hnd = xa_be_a64_build_mir(nth(0, xa_air_mod_funcs(r3_mod)), xa_air_ra_target_a64());
    let mir_w_hnd = xa_be_a64_build_mir(nth(4, xa_air_mod_funcs(lmod)), xa_air_ra_target_a64());
    let r4_ok = if al_eq(nth(2, skip_lay), skip_forms) {
        if numberp(head(lbl_new_r)) {
            if numberp(head(blk_lbl_r).get(0)) {
                if numberp(head(blk_lbl_r).get(1)) {
                    if (nth(2, xao_tbz_loc) == vec![cons("fn_t", 0)]) {
                        if (nth(3, xao_tbz_loc)).is_none() {
                            if (nth(3, xao_tbz_ext) == vec![vec!["TEXT_REL_A64_JUMP26", 4, "ext_tgt"]]) {
                                if head(bad_tbz).is_none() {
                                    if head(bad_numlbl).is_none() {
                                        if (w_tbz == 907542592) {
                                            if (w_tbnz == 3071803457) {
                                                if (head(w_tbz_far) == 924319808) {
                                                    if (tail(w_tbz_far) == 335544321) {
                                                        if al_truthy(&(xa_be_a64_ir_has_op_p(nth(2, widen_tbz), sym("tbz-far")))) {
                                                            if (!(al_truthy(&(xa_be_a64_ir_has_op_p(ir_leaf_mulh, sym("stp-pre")))))) {
                                                                if al_truthy(&(xa_be_a64_ir_has_op_p(ir_leaf_mulh, sym("smulh")))) {
                                                                    if al_truthy(&(xa_be_a64_ir_has_op_p(ir_leaf_mulh, sym("umulh")))) {
                                                                        if (!(al_truthy(&(xa_be_a64_ir_has_op_p(ir_leaf_mulh, sym("stur-x")))))) {
                                                                            if al_truthy(&(xa_be_a64_ir_has_exact_op_p(mh_ir, vec![sym("ldur-x"), 16, 29, -24]))) {
                                                                                if al_truthy(&(xa_be_a64_ir_has_exact_op_p(mh_ir, vec![sym("ldur-x"), 17, 29, -32]))) {
                                                                                    if al_truthy(&(xa_be_a64_ir_has_exact_op_p(mh_ir, vec![sym("umulh"), 16, 16, 17]))) {
                                                                                        if al_truthy(&(xa_be_a64_ir_has_exact_op_p(mh_ir, vec![sym("stur-x"), 16, 29, -16]))) {
                                                                                            if (xa_list_len(mh_ir) == 4) {
                                                                                                if (!(al_truthy(&(xa_be_a64_ir_has_exact_op_p(mh_ir, vec![sym("stur-x"), 11, 29, -48]))))) {
                                                                                                    if al_truthy(&(xa_be_a64_ir_has_exact_op_p(ir_leaf_ok, vec![sym("str-x"), 31, 28, 224]))) {
                                                                                                        if al_truthy(&(xa_be_a64_ir_has_exact_op_p(ir_helper, vec![sym("str-x"), 16, 28, 224]))) {
                                                                                                            if al_truthy(&(xa_be_a64_ir_has_op_p(ir_helper, sym("stp-off")))) {
                                                                                                                if al_truthy(&(xa_be_a64_ir_has_op_p(ir_helper, sym("ldp-off")))) {
                                                                                                                    if (!(al_truthy(&(xa_be_a64_ir_has_op_p(ir_tbz, sym("and-bm")))))) {
                                                                                                                        if al_truthy(&(xa_be_a64_ir_has_op_p(ir_tbz, sym("tbnz")))) {
                                                                                                                            if al_truthy(&(xa_be_a64_ir_has_op_p(ir_tbz, sym("tbz")))) {
                                                                                                                                if al_truthy(&(xa_be_a64_ir_has_exact_op_p(tr_ir, vec![sym("movz"), 21, 64, 1]))) {
                                                                                                                                    ((!((nth(0, mir_no_hnd)).is_none())) && (!((nth(0, mir_w_hnd)).is_none())))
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
    };
    let r3_ok = if (w_cbz == 3019898944) {
        if (w_cbnz == 3036676161) {
            if (head(w_cbz_far) == 3036676160) {
                if (tail(w_cbz_far) == 335544321) {
                    if head(bad_cbz).is_none() {
                        if al_truthy(&(xa_be_a64_ir_has_op_p(nth(2, widen_cbz), sym("cbz-far")))) {
                            if tail(rt_full_pr).contains_key("rt_call_clo_vec") {
                                if (!((xa_air_rt_find_fn(xa_air_mod_funcs(head(rt_shk_pr)), "rt_b_cons")).is_none())) {
                                    if tail(rt_shk_pr).contains_key("rt_gc_entry") {
                                        if (!(al_truthy(&(xa_be_a64_ir_has_op_p(ir_reg, sym("stp-pre")))))) {
                                            if (!(al_truthy(&(xa_be_a64_ir_has_op_p(ir_leaf_ok, sym("stp-pre")))))) {
                                                if al_truthy(&(xa_be_a64_ir_has_op_p(ir_leaf_fr, sym("stp-pre")))) {
                                                    if (lf_id_2p == (xa_cmod_xcmid(cmod0) + 3)) {
                                                        if al_truthy(&(al_or(
                                                                xa_be_a64_ir_has_op_p(ir_leaf_ok, sym("cbz")),
                                                                || xa_be_a64_ir_has_op_p(ir_leaf_ok, sym("cbnz"))
                                                            ))) {
                                                            if al_truthy(&(xa_be_a64_ir_has_op_p(ir_arith, sym("csel")))) {
                                                                if al_truthy(&(xa_be_a64_ir_has_op_p(ir_leaf_ok, sym("csel")))) {
                                                                    if al_truthy(&(xa_be_a64_ir_has_exact_op_p(ir_leaf_ok, vec![sym("csel"), 0, 16, 31, "ne"]))) {
                                                                        if al_truthy(&(xa_be_a64_ir_has_op_p(ir_mem, sym("ldr-x")))) {
                                                                            if al_truthy(&(xa_be_a64_ir_has_op_p(ir_mem, sym("str-x")))) {
                                                                                if al_truthy(&(xa_be_a64_ir_has_op_p(ir_mem, sym("cbz")))) {
                                                                                    if al_truthy(&(xa_be_a64_ir_has_op_p(ir_mem, sym("subs-i")))) {
                                                                                        if al_truthy(&(xa_be_a64_ir_has_op_p(ir_mem, sym("ldr-b")))) {
                                                                                            if al_truthy(&(xa_be_a64_ir_has_op_p(ir_mem, sym("str-b")))) {
                                                                                                if al_truthy(&(xa_be_a64_rt_nogc_p("rt_b_lt"))) {
                                                                                                    if al_truthy(&(xa_be_a64_rt_nogc_p("rt_b_gt"))) {
                                                                                                        if al_truthy(&(xa_be_a64_rt_nogc_p("rt_b_le"))) {
                                                                                                            if al_truthy(&(xa_be_a64_rt_nogc_p("rt_b_ge"))) {
                                                                                                                if al_truthy(&(xa_be_a64_rt_nogc_p("rt_b_num_eq"))) {
                                                                                                                    if al_truthy(&(xa_be_a64_rt_nogc_p("rt_b_nth"))) {
                                                                                                                        if al_truthy(&(xa_be_a64_rt_nogc_p("rt_f64_both"))) {
                                                                                                                            if al_truthy(&(xa_be_a64_rt_nogc_p("rt_big_cmp_abs"))) {
                                                                                                                                if al_truthy(&(xa_be_a64_rt_nogc_p("rt_el_core"))) {
                                                                                                                                    if al_truthy(&(xa_be_a64_rt_nogc_p("rt_ryu_ent_mv"))) {
                                                                                                                                        if al_truthy(&(xa_be_a64_rt_nogc_p("rt_ffi_read_i64_fx"))) {
                                                                                                                                            if al_truthy(&(xa_be_a64_rt_nogc_p("rt_ffi_read_leb128_to"))) {
                                                                                                                                                if al_truthy(&(xa_be_a64_rt_nogc_p("rt_b_f64_vec_dot_u"))) {
                                                                                                                                                    if al_truthy(&(xa_be_a64_rt_nogc_p("rt_b_f64_vec_sum_u"))) {
                                                                                                                                                        (
                                                                                                                                                            (!al_truthy(&(xa_be_a64_rt_nogc_p("rt_fbip_f64_vec_axpy_u")))) &&
                                                                                                                                                            (
                                                                                                                                                                (!al_truthy(&(xa_be_a64_rt_nogc_p("rt_b_int")))) &&
                                                                                                                                                                (
                                                                                                                                                                    (!al_truthy(&(xa_be_a64_rt_nogc_p("rt_b_f64_to_int")))) &&
                                                                                                                                                                    (
                                                                                                                                                                        (!al_truthy(&(xa_be_a64_rt_nogc_p("rt_b_string_to_number")))) &&
                                                                                                                                                                        (
                                                                                                                                                                            (!al_truthy(&(xa_be_a64_rt_nogc_p("rt_b_string_ref")))) &&
                                                                                                                                                                            (!al_truthy(&(xa_be_a64_rt_nogc_p("rt_b_elt"))))
                                                                                                                                                                        )
                                                                                                                                                                    )
                                                                                                                                                                )
                                                                                                                                                            )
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
    };
    let sb_tr_ir = xa_be_a64_tramp_sb_ir();
    vec![ir_leaf_ok, ir_leaf_fr, ir_mem, lf_id_2p, r4_ok, r3_ok, sb_tr_ir]
}

/// Runs bindings `peep-in` through `r5-irs` of `xa-be-a64-selftest` in order and returns the list (peep-out sd16-ir ovf-add-r addc-neg-r fma-ir r5-mod r5-irs) consumed by later checks.
// local
fn xa_be_a64_selftest_r5_irs(cmod0: Val, mfr: Val, rx_vm: Val, rx_lm: Val) -> Val {
    let peep_in = vec![
        vec![sym("lbl"), "fn"],
        vec![sym("mov-rr"), 0, 0],
        vec![sym("add-i"), 1, 1, 0],
        vec![sym("sub-i"), 2, 2, 0],
        vec![sym("b"), 10],
        vec![sym("lbl"), 10],
        vec![sym("stur-x"), 2, 29, -16],
        vec![sym("ldur-x"), 3, 29, -16],
        vec![sym("mov-rr"), 3, 2],
        vec![sym("mov-rr"), 2, 3],
        vec![sym("stur-x"), 4, 29, -24],
        vec![sym("ldur-x"), 4, 29, -24],
        vec![sym("stur-x"), 31, 29, -16],
        vec![sym("ldur-x"), 0, 29, -16],
        vec![sym("ret")]
    ];
    let peep_out = xa_be_a64_peephole(peep_in);
    let sd16_ir = reverse(
        nth(
            0,
            xa_be_a64_emit_storex(
                vec![
                    vec![sym("imm-type"), "i64"],
                    vec![sym("var"), "b"],
                    vec![sym("var"), "i"],
                    vec![sym("imm-i"), 8],
                    vec![sym("imm-i"), 16],
                    vec![sym("var"), "v"]
                ],
                HashMap::new(),
                rx_lm,
                rx_vm,
                mfr,
                HashMap::new(),
                vec![None, None, cmod0]
            )
        )
    );
    let ovf_add_r = xa_be_a64_emit_alu_ovf_core(
        sym("add-ovf"),
        cons(sym("gpr"), 0),
        None,
        None,
        vec![sym("var"), "b"],
        vec![sym("imm-i"), 42],
        rx_lm,
        rx_vm,
        mfr,
        HashMap::new(),
        vec![None, None, cmod0]
    );
    let addc_neg_r = xa_be_a64_emit_alu_ovf_core(
        sym("add-c"),
        cons(sym("gpr"), 0),
        None,
        None,
        vec![sym("var"), "b"],
        vec![sym("imm-i"), -1],
        rx_lm,
        rx_vm,
        mfr,
        HashMap::new(),
        vec![None, None, cmod0]
    );
    let fma_vm = map_put(map_put(map_put(map_put(HashMap::new(), "c", 3), "b", 2), "a", 1), "d", 0);
    let fma_lm = map_put(map_put(map_put(map_put(HashMap::new(), 3, vec![sym("raw-slot"), 0]), 2, "d2"), 1, "d1"), 0, "d0");
    let fma_ir = reverse(
        nth(
            0,
            xa_be_a64_emit_fma(
                cons(sym("gpr"), -1),
                "f64",
                vec![sym("var"), "a"],
                vec![sym("var"), "b"],
                vec![sym("var"), "c"],
                fma_lm,
                fma_vm,
                mfr,
                HashMap::new(),
                vec![None, None, cmod0]
            )
        )
    );
    let r5_src = "(air-module r5_mod (attrs privileged)\n              (func r5_tst ((x i64)) -> (i64)\n                (attrs (effects) (caps))\n                (block entry ((x i64))\n                  (= (m i64) (l.and x (i 255)))\n                  (= (c b1) (l.eq m (i 0)))\n                  (br c (bz) (bnz)))\n                (block bz () (ret (i 1)))\n                (block bnz () (ret (i 2))))\n              (func r5_mcp24 ((d ptr) (s ptr)) -> (i64)\n                (attrs (effects read write) (caps))\n                (block entry ((d ptr) (s ptr))\n                  (l.memcpy d s (i 24))\n                  (ret (i 24))))\n              (func r5_mcp_big ((d ptr) (s ptr)) -> (i64)\n                (attrs (effects read write) (caps))\n                (block entry ((d ptr) (s ptr))\n                  (l.memcpy d s (i 1152921504606846976))\n                  (ret (i 0))))\n              (func r5_f64str ((f f64)) -> (val)\n                (attrs (effects read write alloc move hp trap div) (caps))\n                (block entry ((f f64))\n                  (= (s val) (call.rt (sym rt_f64_to_str_raw) f))\n                  (ret s)))\n              (func r5_trap_leaf ((x val)) -> (val)\n                (attrs (effects trap noreturn) (caps))\n                (block entry ((x val))\n                  (= (ok b1) (l.eq (i 1) (i 0)))\n                  (br ok (bok) (btp)))\n                (block bok () (ret x))\n                (block btp () (attrs cold) (trap (sym i64) x))))";
    let r5_pr = xa_air_parse_str(r5_src);
    let r5_mod = if al_truthy(&(head(r5_pr))) {
        tail(r5_pr)
    } else {
        panic!("{}", concat("r5 parse: ", tail(r5_pr)))
    };
    let r5_fmap = map_put(map_put(map_put(map_put(map_put(HashMap::new(), "r5_trap_leaf", vec!["xfn_r5_trap_leaf", "xclo_r5_trap_leaf", 1]), "r5_f64str", vec!["xfn_r5_f64str", "xclo_r5_f64str", 1]), "r5_mcp_big", vec!["xfn_r5_mcp_big", "xclo_r5_mcp_big", 2]), "r5_mcp24", vec!["xfn_r5_mcp24", "xclo_r5_mcp24", 2]), "r5_tst", vec!["xfn_r5_tst", "xclo_r5_tst", 1]);
    let r5_cr = xa_be_a64_compile_mod_opts(r5_mod, r5_fmap, cmod0, None, true);
    let _r5_chk = (if al_truthy(&(xa_air_err_p(r5_cr))) { panic!("{}", tail(r5_cr)) } else { None });
    let r5_irs = nth(0, tail(r5_cr));
    vec![peep_out, sd16_ir, ovf_add_r, addc_neg_r, fma_ir, r5_mod, r5_irs]
}

/// Check segment of `xa-be-a64-selftest`: The packed writer leaves no zero padding between the code and data segments.
/// Evaluates bindings `ir-r5-mcp` through `r5-ok` in order and returns `r5-ok`.
// local
fn xa_be_a64_selftest_r5_ok(cmod0: Val, er_nojit: Val, sb_tr_ir: Val, ir_clo: Val, abi_f64str: Val, bm0: Val, imm_bm0: Val, peep_out: Val, sd16_ir: Val, ovf_add_r: Val, addc_neg_r: Val, fma_ir: Val, r5_mod: Val, r5_irs: Val, ir_r5_tst: Val) -> Val {
    let ir_r5_mcp = nth(1, r5_irs);
    let ir_r5_mcp_big = nth(2, r5_irs);
    let ir_r5_f64 = nth(3, r5_irs);
    let ir_r5_trap = nth(4, r5_irs);
    let shk_f64 = xa_be_a64_shake_rt_fns(r5_mod, xa_air_rt_full_mod("aarch64"), None);
    let r1_src = "(air-module a64_r1_fixes\n              (func r1_cret ((a0 val) (a1 val)) -> (val)\n                (attrs (effects read write move hp trap noreturn) (caps))\n                (block entry ((a0 val) (a1 val))\n                  (h.catch-ret a0 a1)))\n              (func r1_udiv8 ((a i8) (b i8)) -> (i8)\n                (attrs (effects trap) (caps))\n                (block entry ((a i8) (b i8))\n                  (= (q i8) (l.udiv a b))\n                  (ret q)))\n              (func r1_urem16 ((a i16) (b i16)) -> (i16)\n                (attrs (effects trap) (caps))\n                (block entry ((a i16) (b i16))\n                  (= (r i16) (l.urem a b))\n                  (ret r)))\n              (func r1_udiv32 ((a i32) (b i32)) -> (i32)\n                (attrs (effects trap) (caps))\n                (block entry ((a i32) (b i32))\n                  (= (q i32) (l.udiv a b))\n                  (ret q))))";
    let r1_pr = xa_air_parse_str(r1_src);
    let r1_mod = if al_truthy(&(head(r1_pr))) {
        tail(r1_pr)
    } else {
        panic!("{}", concat("r1 parse: ", tail(r1_pr)))
    };
    let r1_fmap = map_put(map_put(map_put(map_put(HashMap::new(), "r1_udiv32", vec!["xfn_r1_udiv32", "xclo_r1_udiv32", 2]), "r1_urem16", vec!["xfn_r1_urem16", "xclo_r1_urem16", 2]), "r1_udiv8", vec!["xfn_r1_udiv8", "xclo_r1_udiv8", 2]), "r1_cret", vec!["xfn_r1_cret", "xclo_r1_cret", 2]);
    let r1_cr = xa_be_a64_compile_mod_opts(r1_mod, r1_fmap, cmod0, None, true);
    let _r1_chk = (if al_truthy(&(xa_air_err_p(r1_cr))) { panic!("{}", tail(r1_cr)) } else { None });
    let r1_irs = nth(0, tail(r1_cr));
    let ir_r1_cr = nth(0, r1_irs);
    let ir_r1_u8 = nth(1, r1_irs);
    let ir_r1_r16 = nth(2, r1_irs);
    let ir_r1_u32 = nth(3, r1_irs);
    let r1_auw_idx = xa_be_a64_ir_index_exact(ir_r1_cr, vec![sym("bl"), "rt_arena_unwind_to"], 0);
    let r1_mvc_idx = xa_be_a64_ir_index_exact(ir_r1_cr, vec![sym("str-x"), 16, 28, 216], 0);
    let r1_mvm_idx = xa_be_a64_ir_index_exact(ir_r1_cr, vec![sym("str-x"), 16, 28, 224], 0);
    let wb_only_pr = xa_air_parse_str("(air-module wb_only_a64\n                (func wb ((p val) (v val)) -> (val)\n                  (attrs (effects write) (caps))\n                  (block entry ((p val) (v val))\n                    (l.store.wb (type val) p (i 7) v)\n                    (ret p))))");
    let wb_only_mod = if al_truthy(&(head(wb_only_pr))) {
        tail(wb_only_pr)
    } else {
        panic!("{}", concat("wb parse: ", tail(wb_only_pr)))
    };
    let wb_only_refs = xa_be_a64_shake_scan_mod_fns(xa_air_mod_funcs(wb_only_mod), None);
    let r1_ok = if (r1_auw_idx >= 0) {
        if (r1_auw_idx < r1_mvc_idx) {
            if (r1_auw_idx < r1_mvm_idx) {
                if al_truthy(&(xa_be_a64_in_list_p("rt_rem_slot", wb_only_refs))) {
                    (
                        (xa_be_a64_ir_index_op(ir_r1_u8, sym("udiv"), 0) >= 0) &&
                        (
                            (xa_be_a64_ir_index_op(ir_r1_u8, sym("udiv"), 0) < xa_be_a64_ir_index_op(ir_r1_u8, sym("sbfm"), 0)) &&
                            (
                                (xa_be_a64_ir_index_op(ir_r1_r16, sym("msub"), 0) >= 0) &&
                                (
                                    (xa_be_a64_ir_index_op(ir_r1_r16, sym("msub"), 0) < xa_be_a64_ir_index_op(ir_r1_r16, sym("sbfm"), 0)) &&
                                    (
                                        (xa_be_a64_ir_index_op(ir_r1_u32, sym("udiv"), 0) >= 0) &&
                                        (xa_be_a64_ir_index_op(ir_r1_u32, sym("udiv"), 0) < xa_be_a64_ir_index_op(ir_r1_u32, sym("sbfm"), 0))
                                    )
                                )
                            )
                        )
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
    };
    let btbl_a64 = xa_be_a64_x86data_to_a64_loop(
        vec![vec![0, "xa_exports_table"], vec![46, 0], vec![46, 1112817986], vec![46, 0]],
        None
    );
    let pk_sst = xa_be_a64_stream_add_fn_ir(
        vec![
            vec![sym("lbl"), "_start"],
            vec![sym("lbl"), 1],
            vec![sym("adr-lbl"), 0, "msg"],
            vec![sym("cbz"), 0, 1],
            vec![sym("bcond"), "eq", "ext_miss"],
            vec![sym("movz"), 8, 93, 0],
            vec![sym("svc"), 0]
        ],
        0,
        xa_be_a64_stream_new(0, None)
    );
    let pk_ch0 = xa_be_a64_stream_finish_chunk(pk_sst);
    let pk_ch1 = xa_be_a64_stream_finish_chunk(
        xa_be_a64_stream_add_fn_ir(
            vec![vec![sym("lbl"), "ext_miss"], vec![sym("ret")]],
            0,
            xa_be_a64_stream_new(0, None)
        )
    );
    let pk_elf = xa_be_a64_par_merge_packed(
        vec![pk_ch0, pk_ch1],
        vec![vec![sym("lbl"), "msg"], vec![sym("bytes"), "ok"], vec![sym("zeros"), 6]],
        0
    );
    let r5_ok = if al_truthy(&(xa_be_a64_packed_far_unconditional_selftest())) {
        if al_truthy(&(xa_be_a64_ir_has_exact_op_p(sb_tr_ir, vec![sym("ldur-x"), 0, 29, -240]))) {
            if al_truthy(&(xa_be_a64_ir_has_exact_op_p(sb_tr_ir, vec![sym("bl"), "rt_arena_unwind_to_depth"]))) {
                if (!(al_truthy(&(xa_be_a64_ir_has_exact_op_p(sb_tr_ir, vec![sym("bl"), "rt_arena_unwind_to"]))))) {
                    if al_truthy(&(xa_be_a64_in_list_p("rt_arena_unwind_to_depth", er_nojit))) {
                        if al_truthy(&(xa_be_a64_ir_has_exact_op_p(ir_clo, vec![sym("blr"), 16]))) {
                            if al_truthy(&(xa_be_a64_ir_has_exact_op_p(ir_clo, vec![sym("bl"), "rt_call_clo"]))) {
                                if (nth(1, abi_f64str) == 1) {
                                    if (nth(2, abi_f64str)).is_none() {
                                        if (nth(3, abi_f64str) == true) {
                                            if (!((xa_air_rt_find_fn(xa_air_mod_funcs(shk_f64), "rt_f64_to_str_raw")).is_none())) {
                                                if (!((xa_air_rt_find_fn(xa_air_mod_funcs(shk_f64), "rt_ryu_format")).is_none())) {
                                                    if (xa_be_a64_inst_word(vec![sym("madd"), 0, 1, 2, 3], 0, HashMap::new()) == 2600602656) {
                                                        if (!bm0.is_none()) {
                                                            if (nth(0, bm0) == 0) {
                                                                if (xa_list_len(imm_bm0) == 1) {
                                                                    if al_truthy(&(xa_be_a64_ir_has_op_p(imm_bm0, sym("orr-bm0")))) {
                                                                        if al_truthy(&(xa_be_a64_ir_has_exact_op_p(peep_out, vec![sym("mov-rr"), 3, 2]))) {
                                                                            if (!(al_truthy(&(xa_be_a64_ir_has_exact_op_p(peep_out, vec![sym("mov-rr"), 0, 0]))))) {
                                                                                if (!(al_truthy(&(xa_be_a64_ir_has_exact_op_p(peep_out, vec![sym("mov-rr"), 2, 3]))))) {
                                                                                    if (!(al_truthy(&(xa_be_a64_ir_has_exact_op_p(peep_out, vec![sym("add-i"), 1, 1, 0]))))) {
                                                                                        if (!(al_truthy(&(xa_be_a64_ir_has_exact_op_p(peep_out, vec![sym("b"), 10]))))) {
                                                                                            if (!(al_truthy(&(xa_be_a64_ir_has_exact_op_p(peep_out, vec![sym("ldur-x"), 4, 29, -24]))))) {
                                                                                                if al_truthy(&(xa_be_a64_ir_has_exact_op_p(peep_out, vec![sym("stur-x"), 31, 29, -16]))) {
                                                                                                    if al_truthy(&(xa_be_a64_ir_has_exact_op_p(peep_out, vec![sym("ldur-x"), 0, 29, -16]))) {
                                                                                                        if al_truthy(&(xa_be_a64_ir_has_exact_op_p(sd16_ir, vec![sym("add-i"), 16, 0, 16]))) {
                                                                                                            if al_truthy(&(xa_be_a64_ir_has_exact_op_p(sd16_ir, vec![sym("str-rx"), 2, 16, 1, 1]))) {
                                                                                                                if al_truthy(&(xa_be_a64_ir_has_op_p(reverse(nth(0, tail(ovf_add_r))), sym("adds-i")))) {
                                                                                                                    if (!(al_truthy(&(xa_be_a64_ir_has_op_p(reverse(nth(0, tail(addc_neg_r))), sym("subs-i")))))) {
                                                                                                                        if (!(al_truthy(&(xa_be_a64_ir_has_op_p(fma_ir, sym("stur-d")))))) {
                                                                                                                            if al_truthy(&(xa_be_a64_ir_has_exact_op_p(fma_ir, vec![sym("fmadd-d"), 30, 1, 2, 30]))) {
                                                                                                                                if al_truthy(&(xa_be_a64_ir_has_op_p(ir_r5_tst, sym("tst-bm")))) {
                                                                                                                                    if (!(al_truthy(&(xa_be_a64_ir_has_op_p(ir_r5_tst, sym("and-bm")))))) {
                                                                                                                                        if al_truthy(&(xa_be_a64_ir_has_op_p(ir_r5_mcp, sym("ldp-off")))) {
                                                                                                                                            if al_truthy(&(xa_be_a64_ir_has_op_p(ir_r5_mcp, sym("stp-off")))) {
                                                                                                                                                if al_truthy(&(xa_be_a64_ir_has_op_p(ir_r5_mcp, sym("ldr-x")))) {
                                                                                                                                                    if al_truthy(&(xa_be_a64_ir_has_op_p(ir_r5_mcp, sym("str-x")))) {
                                                                                                                                                        if (!(al_truthy(&(xa_be_a64_ir_has_op_p(ir_r5_mcp, sym("cmp-i")))))) {
                                                                                                                                                            if al_truthy(&(xa_be_a64_ir_has_op_p(ir_r5_mcp_big, sym("cmp-i")))) {
                                                                                                                                                                if al_truthy(&(xa_be_a64_ir_has_exact_op_p(ir_r5_f64, vec![sym("bl"), "rt_f64_to_str_raw"]))) {
                                                                                                                                                                    if al_truthy(&(xa_be_a64_ir_has_exact_op_p(ir_r5_trap, vec![sym("stp-pre"), 29, 30, 31, -2]))) {
                                                                                                                                                                        if al_truthy(&(xa_be_a64_ir_has_exact_op_p(ir_r5_trap, vec![sym("mov-rr"), 29, 31]))) {
                                                                                                                                                                            if al_truthy(&(xa_be_a64_ir_has_exact_op_p(ir_r5_trap, vec![sym("bl"), "rt_err_i64_val"]))) {
                                                                                                                                                                                if al_truthy(&(xa_be_a64_ir_has_exact_op_p(ir_r5_trap, vec![sym("brk"), 0]))) {
                                                                                                                                                                                    if (!((xa_air_rt_find_fn(xa_air_mod_funcs(shk_f64), "rt_print_backtrace")).is_none())) {
                                                                                                                                                                                        if (!((xa_air_rt_find_fn(xa_air_mod_funcs(shk_f64), "rt_bt_scan_any")).is_none())) {
                                                                                                                                                                                            if (!((xa_air_rt_find_fn(xa_air_mod_funcs(shk_f64), "rt_bt_scan_tbl")).is_none())) {
                                                                                                                                                                                                if (nth(2, btbl_a64) == vec![sym("u64"), 1112817986]) {
                                                                                                                                                                                                    (if (head(pk_elf) > 176) { (if (head(pk_elf) < 65536) { r1_ok } else { None }) } else { None })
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
    r5_ok
}

/// Check segment of `xa-be-a64-selftest`: Adversarial audit regressions (bjoin live-edge fusion, cmp-i 0 flag lookahead)
/// Evaluates bindings `bj-pr` through `adv-ok` in order and returns the list (r15-ok adv-ok) consumed by later checks.
// local
fn xa_be_a64_selftest_adversarial_audit_regressions_bjoin(cmod0: Val, sb_tr_ir: Val) -> Val {
    let bj_pr = xa_air_parse_str("(air-module bj_mod (attrs privileged)\n                     (func bj_bug ((a i64) (b i64)) -> (i64)\n                       (attrs (effects div) (caps))\n                       (block entry ((a i64) (b i64))\n                         (= (c b1) (l.lt a b))\n                         (jump (j c)))\n                       (block j ((p b1))\n                         (br p (exit c) (retry)))\n                       (block retry ()\n                         (= (t1 b1) (l.eq a a))\n                         (jump (j t1)))\n                       (block exit ((res b1))\n                         (= (z i64) (l.zext res))\n                         (ret z))))");
    let bj_mod = if al_truthy(&(head(bj_pr))) {
        tail(bj_pr)
    } else {
        panic!("{}", concat("a64 bj parse: ", tail(bj_pr)))
    };
    let bj_fmap = map_put(HashMap::new(), "bj_bug", vec!["xfn_bj_bug", "xclo_bj_bug", 2]);
    let bj_cr = xa_be_a64_compile_mod_opts(bj_mod, bj_fmap, cmod0, None, true);
    let bj_ir = (if al_truthy(&(xa_air_err_p(bj_cr))) { None } else { nth(0, nth(0, tail(bj_cr))) });
    let fl_peep = xa_be_a64_peephole(
        vec![
            vec![sym("cmp-i"), 0, 0],
            vec![sym("bcond"), "eq", 10],
            vec![sym("mov-rr"), 2, 3],
            vec![sym("csel"), 2, 1, 0, "eq"],
            vec![sym("lbl"), 10]
        ]
    );
    let bigf_pr = xa_air_parse_str("(air-module bigf_mod (attrs privileged)\n                       (func bigf_alloca ((x i64)) -> (i64)\n                         (attrs (effects read write) (caps))\n                         (block entry ((x i64))\n                           (= (buf ptr) (l.alloca (i 8192)))\n                           (l.store (type i64) buf (i 0) x)\n                           (= (v i64) (l.load (type i64) buf (i 0)))\n                           (ret v))))");
    let bigf_mod = if al_truthy(&(head(bigf_pr))) {
        tail(bigf_pr)
    } else {
        panic!("{}", concat("a64 bigf parse: ", tail(bigf_pr)))
    };
    let bigf_fmap = map_put(HashMap::new(), "bigf_alloca", vec!["xfn_bigf_alloca", "xclo_bigf_alloca", 1]);
    let bigf_cr = xa_be_a64_compile_mod_opts(bigf_mod, bigf_fmap, cmod0, None, true);
    let bigf_ir = (if al_truthy(&(xa_air_err_p(bigf_cr))) { None } else { nth(0, nth(0, tail(bigf_cr))) });
    let try_tr_ir = xa_be_a64_tramp_try_ir();
    let bad_sg_fast = xa_be_a64_check_ir_full(
        vec![
            vec![sym("lbl"), "f"],
            vec![sym("ldr-x"), 16, 28, 504],
            vec![sym("cmp-sp"), 31, 16],
            vec![sym("bcond"), "ls", "rt_sb_stack_err"],
            vec![sym("ret")]
        ],
        None,
        0,
        None,
        8208
    );
    let bad_sg_small = xa_be_a64_check_ir_full(
        vec![
            vec![sym("lbl"), "f"],
            vec![sym("ldr-x"), 16, 28, 504],
            vec![sym("cbz"), 16, ".Lsg_0"],
            vec![sym("movz"), 17, 4112, 0],
            vec![sym("adds-r"), 16, 16, 17],
            vec![sym("bcond"), "cs", "rt_sb_stack_err"],
            vec![sym("cmp-sp"), 31, 16],
            vec![sym("bcond"), "ls", "rt_sb_stack_err"],
            vec![sym("lbl"), ".Lsg_0"],
            vec![sym("ret")]
        ],
        None,
        0,
        None,
        8208
    );
    let bad_sg_skip = xa_be_a64_check_ir_full(
        vec![
            vec![sym("lbl"), "f"],
            vec![sym("ldr-x"), 16, 28, 504],
            vec![sym("cbz"), 16, ".Lwrong"],
            vec![sym("movz"), 17, 8208, 0],
            vec![sym("adds-r"), 16, 16, 17],
            vec![sym("bcond"), "cs", "rt_sb_stack_err"],
            vec![sym("cmp-sp"), 31, 16],
            vec![sym("bcond"), "ls", "rt_sb_stack_err"],
            vec![sym("lbl"), ".Lsg_0"],
            vec![sym("ret")]
        ],
        None,
        0,
        None,
        8208
    );
    let ok_sg_big = xa_be_a64_check_ir_full(
        vec![
            vec![sym("lbl"), "f"],
            vec![sym("ldr-x"), 16, 28, 504],
            vec![sym("cbz"), 16, ".Lsg_0"],
            vec![sym("movz"), 17, 8208, 0],
            vec![sym("adds-r"), 16, 16, 17],
            vec![sym("bcond"), "cs", "rt_sb_stack_err"],
            vec![sym("cmp-sp"), 31, 16],
            vec![sym("bcond"), "ls", "rt_sb_stack_err"],
            vec![sym("lbl"), ".Lsg_0"],
            vec![sym("ret")]
        ],
        None,
        0,
        None,
        8208
    );
    let r15_ok = if al_truthy(&(xa_be_a64_pad_reloads_roots_p(try_tr_ir, "rt_try_catch"))) {
        if al_truthy(&(xa_be_a64_pad_reloads_roots_p(sb_tr_ir, "rt_sb_catch_a64"))) {
            if al_truthy(&(xa_be_a64_ir_has_exact_op_p(sb_tr_ir, vec![sym("add-i12"), 10, 28, 16]))) {
                if al_truthy(&(xa_be_a64_ir_has_exact_op_p(sb_tr_ir, vec![sym("add-i"), 10, 10, 1088]))) {
                    if al_truthy(&(xa_be_a64_ir_has_exact_op_p(sb_tr_ir, vec![sym("add-i12"), 11, 28, 17]))) {
                        if (!al_truthy(&(xa_air_err_p(bigf_cr)))) {
                            if al_truthy(&(xa_be_a64_ir_has_exact_op_p(bigf_ir, vec![sym("adds-r"), 16, 16, 17]))) {
                                if al_truthy(&(xa_be_a64_ir_has_exact_op_p(bigf_ir, vec![sym("bcond"), "cs", "rt_sb_stack_err"]))) {
                                    if al_truthy(&(xa_be_a64_ir_has_exact_op_p(bigf_ir, vec![sym("cmp-sp"), 31, 16]))) {
                                        if al_truthy(&(xa_be_a64_ir_has_exact_op_p(bigf_ir, vec![sym("bcond"), "ls", "rt_sb_stack_err"]))) {
                                            if head(bad_sg_fast).is_none() {
                                                if head(bad_sg_small).is_none() {
                                                    (if head(bad_sg_skip).is_none() { head(ok_sg_big) } else { None })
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
    };
    let adv_ok = if (!al_truthy(&(xa_air_err_p(bj_cr)))) {
        if al_truthy(&(xa_be_a64_ir_has_op_p(bj_ir, sym("cset")))) {
            if al_truthy(&(xa_be_a64_ir_has_exact_op_p(fl_peep, vec![sym("cmp-i"), 0, 0]))) {
                r15_ok
            } else {
                None
            }
        } else {
            None
        }
    } else {
        None
    };
    vec![r15_ok, adv_ok]
}

/// Counts of the 64-bit rotates `(ror-i64 rd rn k)` in an AArch64 IR list, in order.
// local
fn xa_be_a64_st_ror64_cnts(ir: Val, acc: Val) -> Val {
    if ir.is_none() {
        reverse(acc)
    } else if (pairp(head(ir)) && al_eq(head(head(ir)), sym("ror-i64"))) {
        xa_be_a64_st_ror64_cnts(tail(ir), cons(nth(3, head(ir)), acc))
    } else {
        xa_be_a64_st_ror64_cnts(tail(ir), acc)
    }
}

/// The rotate idiom of `xa-be-x64-rot-selftest-src` lowers to one `ror xd, xn, #(64-k)` (EXTR, full and fast RA)
/// and the near misses (BigInt shift counts included, Neon 98cef53d MEDIUM-1) get none; the EXTR words match GNU
/// objdump and clang for sample registers and counts.
pub fn xa_be_a64_rotate_selftest() -> Val {
    let pr = xa_air_parse_str(xa_be_x64_rot_selftest_src());
    let full = if al_truthy(&(head(pr))) {
        xa_be_a64_compile_mod_opts(tail(pr), HashMap::new(), xa_cmod_new(), None, true)
    } else {
        xa_air_err("rot parse")
    };
    let fast = if al_truthy(&(head(pr))) {
        xa_be_a64_compile_mod_opts(tail(pr), HashMap::new(), xa_cmod_new(), true, true)
    } else {
        xa_air_err("rot parse")
    };
    let fi = (if al_truthy(&(xa_air_err_p(full))) { None } else { nth(0, tail(full)) });
    let ai = (if al_truthy(&(xa_air_err_p(fast))) { None } else { nth(0, tail(fast)) });
    if ((!al_truthy(&(xa_air_err_p(full)))) &&
        (!al_truthy(&(xa_air_err_p(fast)))) &&
        (xa_be_a64_st_ror64_cnts(nth(0, fi), None) == vec![33]) &&
        (xa_be_a64_st_ror64_cnts(nth(1, fi), None) == vec![1]) &&
        (xa_be_a64_st_ror64_cnts(nth(2, fi), None) == vec![57]) &&
        (xa_be_a64_st_ror64_cnts(nth(0, ai), None) == vec![33]) &&
        (xa_be_a64_st_ror64_cnts(nth(2, ai), None) == vec![57]) &&
        (xa_be_a64_st_ror64_cnts(nth(3, fi), None)).is_none() &&
        (xa_be_a64_st_ror64_cnts(nth(4, fi), None)).is_none() &&
        (xa_be_a64_st_ror64_cnts(nth(5, fi), None)).is_none() &&
        (xa_be_a64_st_ror64_cnts(nth(6, fi), None)).is_none() &&
        (xa_be_a64_st_ror64_cnts(nth(7, fi), None)).is_none() &&
        (xa_be_a64_st_ror64_cnts(nth(8, fi), None)).is_none() &&
        (xa_be_a64_st_ror64_cnts(nth(9, fi), None)).is_none() &&
        (xa_be_a64_st_ror64_cnts(nth(8, ai), None)).is_none() &&
        (xa_be_a64_st_ror64_cnts(nth(9, ai), None)).is_none() &&
        (xa_be_a64_inst_word(vec![sym("ror-i64"), 0, 1, 33], 0, None) == 2478933024) &&
        (xa_be_a64_inst_word(vec![sym("ror-i64"), 28, 28, 1], 0, None) == 2480670620) &&
        (xa_be_a64_inst_word(vec![sym("ror-i64"), 5, 30, 63], 0, None) == 2480865221) &&
        (xa_be_a64_inst_word(vec![sym("ror-i64"), 17, 16, 32], 0, None) == 2479915537)) {
        true
    } else {
        panic!("{}", "a64 selftest: 64-bit rotate idiom (ror/EXTR) regression");
    }
}

/// Count non-x29/non-x28 64-bit loads (`ldr-x`/`ldur-x`) or stores (`str-x`/`stur-x`) in an AArch64 IR list.
// local
fn xa_be_a64_st_nonfp_mem_cnt(ir: Val, store_p: Val, n: Val) -> Val {
    if ir.is_none() {
        n
    } else {
        let ins = head(ir);
        let op = head(ins);
        let rn = (if (pairp(tail(ins)) && pairp(tail(tail(ins)))) { nth(2, ins) } else { -1 });
        let hit = if al_truthy(&(if al_truthy(&(store_p)) {
                (al_eq(op, sym("str-x")) || al_eq(op, sym("stur-x")))
            } else {
                (al_eq(op, sym("ldr-x")) || al_eq(op, sym("ldur-x")))
            })) {
            ((!(rn == 29)) && (!(rn == 28)))
        } else {
            None
        };
        xa_be_a64_st_nonfp_mem_cnt(tail(ir), store_p, (if al_truthy(&(hit)) { al_wrap((n + 1)) } else { n }))
    }
}

/// Verify AArch64 lowering, non-pairing volatile guard, and barrier encodings for MMIO ops and hardware I/O fences.
pub fn xa_be_a64_mmio_selftest() -> Val {
    let pr = xa_air_parse_str(xa_be_x64_mmio_selftest_src());
    let full = if al_truthy(&(head(pr))) {
        xa_be_a64_compile_mod_opts(tail(pr), HashMap::new(), xa_cmod_new(), None, true)
    } else {
        xa_air_err("mmio parse")
    };
    let fast = if al_truthy(&(head(pr))) {
        xa_be_a64_compile_mod_opts(tail(pr), HashMap::new(), xa_cmod_new(), true, true)
    } else {
        xa_air_err("mmio parse")
    };
    let fi = (if al_truthy(&(xa_air_err_p(full))) { None } else { nth(0, tail(full)) });
    let ai = (if al_truthy(&(xa_air_err_p(fast))) { None } else { nth(0, tail(fast)) });
    let rw32 = (if fi.is_none() { None } else { nth(0, fi) });
    let rw64 = (if fi.is_none() { None } else { nth(1, fi) });
    let pair64 = (if fi.is_none() { None } else { nth(2, fi) });
    let leg = (if fi.is_none() { None } else { nth(3, fi) });
    let rw32_f = (if ai.is_none() { None } else { nth(0, ai) });
    let rw64_f = (if ai.is_none() { None } else { nth(1, ai) });
    if ((!al_truthy(&(xa_air_err_p(full)))) &&
        (!al_truthy(&(xa_air_err_p(fast)))) &&
        (al_truthy(&(xa_be_a64_ir_has_op_p(rw32, sym("str-w")))) ||
            al_truthy(&(xa_be_a64_ir_has_op_p(rw32, sym("stur-w"))))) &&
        (al_truthy(&(xa_be_a64_ir_has_op_p(rw32, sym("ldr-w")))) ||
            al_truthy(&(xa_be_a64_ir_has_op_p(rw32, sym("ldur-w"))))) &&
        al_truthy(&(xa_be_a64_ir_has_op_p(rw32, sym("dmb-osh")))) &&
        al_truthy(&(xa_be_a64_ir_has_op_p(rw32, sym("dmb-oshld")))) &&
        (!(al_truthy(&(xa_be_a64_ir_has_op_p(rw32, sym("dmb-ish")))))) &&
        (!(al_truthy(&(xa_be_a64_ir_has_op_p(rw32, sym("dmb-ishld")))))) &&
        (!(al_truthy(&(xa_be_a64_ir_has_op_p(rw32, sym("dsb-sy")))))) &&
        al_truthy(&(xa_be_a64_ir_has_op_p(rw32_f, sym("dmb-osh")))) &&
        al_truthy(&(xa_be_a64_ir_has_op_p(rw32_f, sym("dmb-oshld")))) &&
        (!(al_truthy(&(xa_be_a64_ir_has_op_p(rw32_f, sym("dmb-ish")))))) &&
        (!(al_truthy(&(xa_be_a64_ir_has_op_p(rw32_f, sym("dmb-ishld")))))) &&
        (!(al_truthy(&(xa_be_a64_ir_has_op_p(rw32_f, sym("dsb-sy")))))) &&
        al_truthy(&(xa_be_a64_ir_has_op_p(rw64, sym("dsb-sy")))) &&
        al_truthy(&(xa_be_a64_ir_has_op_p(rw64_f, sym("dsb-sy")))) &&
        (!(al_truthy(&(xa_be_a64_ir_has_op_p(rw64, sym("dmb-osh")))))) &&
        (!(al_truthy(&(xa_be_a64_ir_has_op_p(rw64, sym("dmb-oshld")))))) &&
        (!(al_truthy(&(xa_be_a64_ir_has_op_p(rw64, sym("dmb-ish")))))) &&
        (!(al_truthy(&(xa_be_a64_ir_has_op_p(rw64, sym("dmb-ishld")))))) &&
        (!(al_truthy(&(xa_be_a64_ir_has_op_p(rw64, sym("stp-off")))))) &&
        (xa_be_a64_st_nonfp_mem_cnt(rw64, true, 0) == 2) &&
        (xa_be_a64_st_nonfp_mem_cnt(rw64, None, 0) == 2) &&
        (!(al_truthy(&(xa_be_a64_ir_has_op_p(pair64, sym("ldp-off")))))) &&
        (xa_be_a64_st_nonfp_mem_cnt(pair64, None, 0) == 2) &&
        al_truthy(&(xa_be_a64_ir_has_op_p(leg, sym("dmb-ish")))) &&
        (!(al_truthy(&(xa_be_a64_ir_has_op_p(leg, sym("dmb-osh")))))) &&
        (!(al_truthy(&(xa_be_a64_ir_has_op_p(leg, sym("dmb-oshld")))))) &&
        (!(al_truthy(&(xa_be_a64_ir_has_op_p(leg, sym("dmb-ishld")))))) &&
        (!(al_truthy(&(xa_be_a64_ir_has_op_p(leg, sym("dsb-sy")))))) &&
        al_truthy(&(xa_be_a64_rcs_known_op_p(sym("dmb-oshld")))) &&
        al_truthy(&(xa_be_a64_rcs_known_op_p(sym("dmb-osh")))) &&
        (xa_be_a64_chk_one_inst(vec![sym("dmb-oshld")], 0, None)).is_none() &&
        (xa_be_a64_chk_one_inst(vec![sym("dmb-osh")], 0, None)).is_none() &&
        (xa_be_a64_chk_one_inst(vec![sym("dsb-sy")], 0, None)).is_none() &&
        (xa_be_a64_inst_word(vec![sym("dmb-oshld")], 0, None) == 3573756351) &&
        (xa_be_a64_inst_word(vec![sym("dmb-osh")], 0, None) == 3573756863) &&
        (xa_be_a64_inst_word(vec![sym("dmb-ishld")], 0, None) == 3573758399) &&
        (xa_be_a64_inst_word(vec![sym("dmb-ish")], 0, None) == 3573758911) &&
        (xa_be_a64_inst_word(vec![sym("dsb-sy")], 0, None) == 3573759903)) {
        true
    } else {
        panic!("{}", "a64 selftest: MMIO volatile load/store and hardware I/O fence regression");
    }
}

/// AIR-L fixture of one function `nm` whose cold block holds the call instruction text `call` (defining `r`), with
/// `x` and `y` live across it; `blk-attr` is the cold block's attribute text (`cold`, or `handler` for the negative).
pub fn xa_be_a64_w13a_fn_src(nm: Val, call: Val, blk_attr: Val) -> Val {
    concat("(func ", concat(nm, concat(" ((x val) (y val) (n i64)) -> (val) (attrs (effects read write alloc move hp trap div)) ", concat("(block entry ((x val) (y val) (n i64)) (= (c b1) (l.eq n (i 0))) (br c slow fast)) ", concat("(block slow () (attrs ", concat(blk_attr, concat(") ", concat(call, concat(" (jump j r)) ", concat("(block fast () (jump j y)) ", "(block j ((p val)) (= (lp i64) (l.val.bits p)) (= (s i64) (l.add lp n)) (= (q val) (l.fix.word s)) (ret x)))"))))))))))
}

/// Parsed AIR-L function of xa-be-a64-w13a-fn-src.
pub fn xa_be_a64_w13a_fn(nm: Val, call: Val, blk_attr: Val) -> Val {
    tail(xa_air_parse_func(head(xa_std_parse_lisp(xa_be_a64_w13a_fn_src(nm, call, blk_attr)))))
}

/// MIR flags of the first instruction named `op` across the MIR blocks `blks` from block `i`, or -1.
pub fn xa_be_a64_w13a_op_flags(blks: Val, i: Val, op: Val) -> Val {
    if (i >= blks.len()) {
        -1
    } else {
        let r = xa_be_a64_w13a_op_flags_insts((al_vec_ref(blks, i))[4], 0, op);
        if (r >= 0) {
            r
        } else {
            xa_be_a64_w13a_op_flags(blks, al_wrap((i + 1)), op)
        }
    }
}

/// MIR flags of the first instruction named `op` in minsts from `j`, or -1.
pub fn xa_be_a64_w13a_op_flags_insts(ms: Val, j: Val, op: Val) -> Val {
    if (j >= ms.len()) {
        -1
    } else if ((al_vec_ref(ms, j))[0] == op) {
        (al_vec_ref(ms, j))[4]
    } else {
        xa_be_a64_w13a_op_flags_insts(ms, al_wrap((j + 1)), op)
    }
}

/// MIR flags of the call `op` of fixture function `f` built with NHR callee map `nhr-m`.
pub fn xa_be_a64_w13a_call_flags(f: Val, op: Val, nhr_m: Val) -> Val {
    let mir = xa_be_a64_build_mir_with_scan_nhr(f, xa_air_ra_target_a64(), HashMap::new(), nhr_m);
    xa_be_a64_w13a_op_flags((nth(0, mir))[3], 0, op)
}

/// True when the call `op` of `f` is (`want-p`) or is not a MIR cold safepoint (flag 256).
pub fn xa_be_a64_w13a_csp_is_p(f: Val, op: Val, nhr_m: Val, want_p: Val) -> Val {
    let fl = xa_be_a64_w13a_call_flags(f, op, nhr_m);
    if (fl >= 0) {
        (if al_truthy(&(want_p)) { ((fl & 259) == 259) } else { ((fl & 256) == 0) })
    } else {
        None
    }
}

/// MIR conversion checks: a safepoint `call.rt` / `call` in a cold block becomes a cold safepoint; a `nogc` runtime
/// call, a `call.clo`, an NHR-demoted call, a hot-block call and any call of a function with a handler block stay
/// ordinary. Returns nil or the first failing label.
pub fn xa_be_a64_w13a_mir_checks() -> Val {
    let rt = xa_be_a64_w13a_fn("f_rt", "(= (r val) (call.rt (sym rt_add2) x y))", "cold");
    let ng = xa_be_a64_w13a_fn("f_ng", "(= (r val) (call.rt (sym rt_b_ge) x y))", "cold");
    let cl = xa_be_a64_w13a_fn("f_cl", "(= (r val) (call.clo y x))", "cold");
    let us = xa_be_a64_w13a_fn("f_us", "(= (r val) (call (sym g) x y))", "cold");
    let hd = xa_be_a64_w13a_fn("f_hd", "(= (r val) (call.rt (sym rt_add2) x y))", "handler");
    let ht = xa_be_a64_w13a_fn("f_ht", "(= (r val) (call.rt (sym rt_add2) x y))", "loop-header");
    if (!(al_truthy(&(xa_be_a64_w13a_csp_is_p(rt, "call.rt", None, true))))) {
        "cold call.rt is not a cold safepoint"
    } else if (!(al_truthy(&(xa_be_a64_w13a_csp_is_p(us, "call", None, true))))) {
        "cold call is not a cold safepoint"
    } else if (!(al_truthy(&(xa_be_a64_w13a_csp_is_p(ng, "call.rt", None, None))))) {
        "nogc call.rt became a cold safepoint"
    } else if (!(al_truthy(&(xa_be_a64_w13a_csp_is_p(cl, "call.clo", None, None))))) {
        "call.clo became a cold safepoint"
    } else if (!(al_truthy(&(xa_be_a64_w13a_csp_is_p(us, "call", map_put(HashMap::new(), "g", true), None))))) {
        "NHR-demoted call became a cold safepoint"
    } else if al_truthy(&(xa_be_a64_cold_csp_ok_p(hd))) {
        "handler function admitted cold safepoints"
    } else if (!(al_truthy(&(xa_be_a64_w13a_csp_is_p(ht, "call.rt", None, None))))) {
        "hot-block call became a cold safepoint"
    } else if (!(al_truthy(&(xa_air_ra_tgt_cold_calls_p(xa_air_ra_target_a64()))) &&
        al_truthy(&(xa_air_ra_tgt_cold_calls_p(xa_air_ra_target_x64()))) &&
        (!al_truthy(&(xa_air_ra_tgt_cold_calls_p(xa_air_ra_target_x64_nhr())))))) {
        "loop-exit cold-call target predicate"
    } else {
        None
    }
}

/// Instruction list of the compiled fixture function `f` (checked; `fast-p` selects the O(N) allocator), or nil on a
/// compile error.
pub fn xa_be_a64_w13a_compile(f: Val, fast_p: Val) -> Val {
    let r = xa_be_a64_compile_fn_with_tgt(
        f,
        HashMap::new(),
        HashMap::new(),
        xa_cmod_new(),
        fast_p,
        true,
        xa_air_ra_target_a64()
    );
    if al_truthy(&(xa_air_err_p(r))) {
        None
    } else {
        nth(0, tail(r))
    }
}

/// Emission and evidence checks on the compiled `f_rt` fixture: the cold block saves every value live across the call,
/// reloads it after the result capture and scrubs its GC slot, and the `csp-v1` evidence records the frame, every call
/// and the site. Returns nil or the first failing label.
pub fn xa_be_a64_w13a_emit_checks() -> Val {
    let f_rt = xa_be_a64_w13a_fn("f_rt", "(= (r val) (call.rt (sym rt_add2) x y))", "cold");
    let ir = xa_be_a64_w13a_compile(f_rt, None);
    let ir_fast = xa_be_a64_w13a_compile(f_rt, true);
    let v = (if ir.is_none() { vec![] } else { xa_air_list_to_vec(ir) });
    let ev = (if ir.is_none() { "" } else { xa_be_a64_csp_ev_text(v) });
    let pr = xa_std_parse_lisp(ev);
    if ir.is_none() {
        "f_rt fixture failed to compile"
    } else if ir_fast.is_none() {
        "f_rt fixture failed to compile (and pass the post-RA check) with the O(N) allocator"
    } else if (string_find(ev, "(site ", 0) < 0) {
        concat("no site record in the evidence: ", ev)
    } else if (string_find(ev, "(call \"rt_add2\") 1)", 0) < 0) {
        concat("rt_add2 call record missing: ", ev)
    } else if (!(pairp(pr) && (xa_list_len(head(pr)) >= 7))) {
        concat("evidence does not parse: ", ev)
    } else if (string_find(xa_be_a64_mir_dump_ev(None, ir), " (ev 1 (csp-v1 ", 0) < 0) {
        "dump evidence element shape"
    } else if (!(xa_be_a64_mir_dump_root() == "xa-air-a64-mir-dump-v2")) {
        "dump root is not -v2"
    } else if (string_find(
        xa_be_a64_mir_dump_head("a64-alien-s", None, None),
        "(xa-air-a64-mir-dump-v2 \"a64-alien-s\" nil nil",
        0
    ) < 0) {
        "Typed Alien-S dump head"
    } else if al_truthy(&(xa_be_a64_csp_mode_ok_p(xa_cmod_new(), true, None))) {
        "fast-RA / sandbox compile admitted cold safepoints"
    } else if al_truthy(&(xa_be_a64_csp_mode_ok_p(
        xa_cmod_new(),
        None,
        xa_sb_put("__acr_b_self", vec!["rt_acr_self", "rt_acr_clo_self", 0], HashMap::new())
    ))) {
        "ACR compile admitted cold safepoints"
    } else if (!(al_truthy(&(xa_be_a64_csp_mode_ok_p(xa_cmod_new(), None, None))))) {
        "stock compile refused cold safepoints"
    } else {
        None
    }
}

/// Evidence fixture: a counted frame (N = 3), a saved x1 around `bl rt_add2` with reload and scrub, and a noreturn trap.
pub fn xa_be_a64_w13a_ev_fixture() -> Val {
    vec![
        vec![sym("lbl"), "f"],
        vec![sym("stp-pre"), 29, 30, 31, -2],
        vec![sym("mov-rr"), 29, 31],
        vec![sym("sub-i"), 31, 31, 32],
        vec![sym("movz"), 16, 3, 0],
        vec![sym("stp-off"), 19, 16, 29, -2],
        vec![sym("movz"), 16, 7, 0],
        vec![sym("stp-off"), 16, 16, 29, -4],
        vec![sym("cbz"), 0, 9],
        vec![sym("stur-x"), 1, 29, -32],
        vec![sym("mov-rr"), 0, 19],
        vec![sym("bl"), "rt_add2"],
        vec![sym("mov-rr"), 2, 0],
        vec![sym("ldur-x"), 1, 29, -32],
        vec![sym("movz"), 16, 7, 0],
        vec![sym("stur-x"), 16, 29, -32],
        vec![sym("mov-rr"), 0, 1],
        vec![sym("ldur-x"), 19, 29, -16],
        vec![sym("mov-rr"), 31, 29],
        vec![sym("ldp-post"), 29, 30, 31, 2],
        vec![sym("ret")],
        vec![sym("lbl"), 9],
        vec![sym("bl"), "rt_err_type"],
        vec![sym("brk"), 0]
    ]
}

/// Producer checks on the hand fixture: frame `(N . PEND)`, call origins and the recognized `val` site.
pub fn xa_be_a64_w13a_ev_checks() -> Val {
    let v = xa_air_list_to_vec(xa_be_a64_w13a_ev_fixture());
    let ev = xa_be_a64_csp_ev_text(v);
    let want = concat("(csp-v1 3 7 (imap) (def) (use) (calls (11 (call \"rt_add2\") 1) (22 (rt trap) 0))", " (site 11 (plan (\"x1\" val -32))))");
    if (ev == want) {
        None
    } else {
        concat("fixture evidence ", ev, " != ", want)
    }
}

/// W13-A selftest: MIR conversion, emission, producer evidence and the AArch64 RA cold-safepoint group; t on success,
/// else an error naming the first failing check.
pub fn xa_be_a64_w13a_csp_selftest() -> Val {
    let e1 = xa_be_a64_w13a_mir_checks();
    if (!e1.is_none()) {
        panic!("{}", concat("w13a csp selftest (MIR): ", e1));
    } else {
        let e2 = xa_be_a64_w13a_emit_checks();
        if (!e2.is_none()) {
            panic!("{}", concat("w13a csp selftest (emit): ", e2));
        } else {
            let e3 = xa_be_a64_w13a_ev_checks();
            if (!e3.is_none()) {
                panic!("{}", concat("w13a csp selftest (evidence): ", e3));
            } else {
                true
            }
        }
    }
}

/// Minimal dual-width `lv-avx2` AIR-L module (`f64` add map) for `xa-be-a64-w256-selftest`.
// local
fn xa_be_a64_w256_selftest_src() -> Val {
    concat("(air-module a64_w256\n", "  (func w256_add ((d val ((kind f64-vec))) (a val ((kind f64-vec))) (b val ((kind f64-vec))) (n i64)) -> (val)\n", "    (attrs (effects read write div sync) loop-opt)\n", "    (block entry ((d val ((kind f64-vec))) (a val ((kind f64-vec))) (b val ((kind f64-vec))) (n i64))\n", "      (= (l4 i64) (l.sub n (i 4)))\n      (= (l2 i64) (l.sub n (i 2)))\n      (jump sel))\n", "    (block sel () (attrs lv-avx2)\n      (= (hx b1) (l.cpu.has (sym avx2-fma)))\n      (br hx (h4 (i 0)) (h2 (i 0))))\n", "    (block h4 ((i4 i64)) (attrs loop-header)\n      (= (c4 b1) (l.le i4 l4))\n      (br c4 b4 vz))\n", "    (block b4 ()\n      (= (s4 i64) (l.shl i4 (i 3)))\n      (= (o4 i64) (l.add s4 (i 11)))\n", "      (= (va (vec f64 4)) (v.load (type (vec f64 4)) a o4))\n      (= (vb (vec f64 4)) (v.load (type (vec f64 4)) b o4))\n", "      (= (vr (vec f64 4)) (v.add va vb))\n      (v.store (type (vec f64 4)) d o4 vr)\n", "      (= (n4 i64) (l.add i4 (i 4)))\n      (jump h4 n4))\n", "    (block vz ()\n      (v.zeroupper)\n      (jump done i4))\n", "    (block h2 ((i2 i64)) (attrs loop-header)\n      (= (c2 b1) (l.le i2 l2))\n      (br c2 b2 (done i2)))\n", "    (block b2 ()\n      (= (s2 i64) (l.shl i2 (i 3)))\n      (= (o2 i64) (l.add s2 (i 11)))\n", "      (= (va2 (vec f64 2)) (v.load (type (vec f64 2)) a o2))\n      (= (vb2 (vec f64 2)) (v.load (type (vec f64 2)) b o2))\n", "      (= (vr2 (vec f64 2)) (v.add va2 vb2))\n      (v.store (type (vec f64 2)) d o2 vr2)\n", "      (= (n2 i64) (l.add i2 (i 2)))\n      (jump h2 n2))\n", "    (block done ((ix i64))\n      (ret d))))\n")
}

/// Mismatched-exit `lv-avx2` fixture (vz exits to `done`, h2 exits to `done2`): must fail closed to 128-bit strip.
// local
fn xa_be_a64_w256_bad_exit_src() -> Val {
    concat("(air-module a64_w256_bad\n", "  (func w256_bad ((d val ((kind f64-vec))) (a val ((kind f64-vec))) (n i64)) -> (val)\n", "    (attrs (effects read write div sync) loop-opt)\n", "    (block entry ((d val ((kind f64-vec))) (a val ((kind f64-vec))) (n i64))\n", "      (= (l4 i64) (l.sub n (i 4)))\n      (= (l2 i64) (l.sub n (i 2)))\n      (jump sel))\n", "    (block sel () (attrs lv-avx2)\n      (= (hx b1) (l.cpu.has (sym avx2-fma)))\n      (br hx (h4 (i 0)) (h2 (i 0))))\n", "    (block h4 ((i4 i64)) (attrs loop-header)\n      (= (c4 b1) (l.le i4 l4))\n      (br c4 b4 vz))\n", "    (block b4 ()\n      (= (s4 i64) (l.shl i4 (i 3)))\n      (= (o4 i64) (l.add s4 (i 11)))\n", "      (= (va (vec f64 4)) (v.load (type (vec f64 4)) a o4))\n", "      (v.store (type (vec f64 4)) d o4 va)\n      (= (n4 i64) (l.add i4 (i 4)))\n      (jump h4 n4))\n", "    (block vz ()\n      (v.zeroupper)\n      (jump done i4))\n", "    (block h2 ((i2 i64)) (attrs loop-header)\n      (= (c2 b1) (l.le i2 l2))\n      (br c2 b2 (done2 i2)))\n", "    (block b2 ()\n      (= (s2 i64) (l.shl i2 (i 3)))\n      (= (o2 i64) (l.add s2 (i 11)))\n", "      (= (va2 (vec f64 2)) (v.load (type (vec f64 2)) a o2))\n", "      (v.store (type (vec f64 2)) d o2 va2)\n      (= (n2 i64) (l.add i2 (i 2)))\n      (jump h2 n2))\n", "    (block done ((ix i64))\n      (ret d))\n", "    (block done2 ((iy i64))\n      (ret a))))\n")
}

/// Preheader-chained `lv-avx2` fixture with intra-header `(len-of d2)` param fact and `v.div` f32 fixture.
// local
fn xa_be_a64_w256_lenof_src() -> Val {
    concat("(air-module a64_w256_lf\n", "  (func w256_lf ((d val ((kind f64-vec))) (a val ((kind f64-vec))) (n i64)) -> (val)\n", "    (attrs (effects read write div sync) loop-opt)\n", "    (block entry ((d val ((kind f64-vec))) (a val ((kind f64-vec))) (n i64))\n", "      (= (l4 i64) (l.sub n (i 4))) (= (l2 i64) (l.sub n (i 2))) (jump sel))\n", "    (block sel () (attrs lv-avx2) (= (hx b1) (l.cpu.has (sym avx2-fma))) (br hx p4 p2))\n", "    (block p4 () (jump (h4 (i 0) d)))\n", "    (block h4 ((i4 i64 ((len-of d4))) (d4 val ((kind f64-vec)))) (attrs loop-header) (= (c4 b1) (l.le i4 l4)) (br c4 b4 vz))\n", "    (block b4 () (= (s4 i64) (l.shl i4 (i 3))) (= (o4 i64) (l.add s4 (i 11))) (= (va (vec f64 4)) (v.load (type (vec f64 4)) a o4)) (v.store (type (vec f64 4)) d4 o4 va) (= (n4 i64) (l.add i4 (i 4))) (jump (h4 n4 d4)))\n", "    (block vz () (v.zeroupper) (jump (done i4)))\n", "    (block p2 () (jump (h2 (i 0) d)))\n", "    (block h2 ((i2 i64 ((len-of d2))) (d2 val ((kind f64-vec)))) (attrs loop-header) (= (c2 b1) (l.le i2 l2)) (br c2 b2 (done i2)))\n", "    (block b2 () (= (s2 i64) (l.shl i2 (i 3))) (= (o2 i64) (l.add s2 (i 11))) (= (va2 (vec f64 2)) (v.load (type (vec f64 2)) a o2)) (v.store (type (vec f64 2)) d2 o2 va2) (= (n2 i64) (l.add i2 (i 2))) (jump (h2 n2 d2)))\n", "    (block done ((ix i64)) (ret d)))\n", "  (func f32_vdiv ((d val ((kind f32-vec))) (a val ((kind f32-vec))) (b val ((kind f32-vec)))) -> (val)\n", "    (attrs (effects read write) loop-opt)\n", "    (block entry ((d val ((kind f32-vec))) (a val ((kind f32-vec))) (b val ((kind f32-vec))))\n", "      (= (va (vec f32 4)) (v.load (type (vec f32 4)) a (i 11))) (= (vb (vec f32 4)) (v.load (type (vec f32 4)) b (i 11)))\n", "      (= (vr (vec f32 4)) (v.div va vb)) (v.store (type (vec f32 4)) d (i 11) vr) (ret d))))\n")
}

/// Self-test for AArch64 dual-128-bit NEON legalization (`xa-be-a64-neon-w256-fn`), `f32` quieting, and `ldp`/`stp q`.
pub fn xa_be_a64_w256_selftest() -> Val {
    let fwd = xa_be_a64_peep_pair_ldst_ex(
        vec![
            vec![sym("add-i"), 2, 1, 16],
            vec![sym("ldr-rq"), 0, 20, 1, 0],
            vec![sym("ldr-rq"), 1, 20, 2, 0]
        ],
        None,
        None
    );
    let rev = xa_be_a64_peep_pair_ldst_ex(
        vec![
            vec![sym("add-i"), 2, 1, 16],
            vec![sym("ldr-rq"), 0, 20, 2, 0],
            vec![sym("ldr-rq"), 1, 20, 1, 0]
        ],
        None,
        None
    );
    let dup_ld = xa_be_a64_peep_pair_ldst_ex(
        vec![
            vec![sym("add-i"), 2, 1, 16],
            vec![sym("ldr-rq"), 0, 20, 1, 0],
            vec![sym("ldr-rq"), 0, 20, 2, 0]
        ],
        None,
        None
    );
    let dup_st = xa_be_a64_peep_pair_ldst_ex(
        vec![
            vec![sym("add-i"), 2, 1, 16],
            vec![sym("str-rq"), 0, 19, 1, 0],
            vec![sym("str-rq"), 0, 19, 2, 0]
        ],
        None,
        None
    );
    let clob = xa_be_a64_peep_pair_ldst_ex(
        vec![
            vec![sym("add-i"), 2, 1, 16],
            vec![sym("add-i"), 1, 1, 8],
            vec![sym("ldr-rq"), 0, 20, 1, 0],
            vec![sym("ldr-rq"), 1, 20, 2, 0]
        ],
        None,
        None
    );
    let clob_ldp = xa_be_a64_peep_pair_ldst_ex(
        vec![
            vec![sym("add-i"), 2, 1, 16],
            vec![sym("ldp-post"), 5, 6, 1, 16],
            vec![sym("ldr-rq"), 0, 20, 1, 0],
            vec![sym("ldr-rq"), 1, 20, 2, 0]
        ],
        None,
        None
    );
    let clob_stp = xa_be_a64_peep_pair_ldst_ex(
        vec![
            vec![sym("add-i"), 2, 1, 16],
            vec![sym("stp-pre"), 5, 6, 1, -16],
            vec![sym("ldr-rq"), 0, 20, 1, 0],
            vec![sym("ldr-rq"), 1, 20, 2, 0]
        ],
        None,
        None
    );
    let vol = xa_be_a64_peep_pair_ldst_ex(
        vec![
            vec![sym("add-i"), 2, 1, 16],
            vec![sym("ldr-rq"), 0, 20, 1, 0],
            vec![sym("ldr-rq"), 1, 20, 2, 0]
        ],
        None,
        true
    );
    let live16 = xa_be_a64_peep_pair_ldst_ex(
        vec![
            vec![sym("add-i"), 2, 1, 16],
            vec![sym("movz"), 16, 42, 0],
            vec![sym("ldr-rq"), 0, 20, 1, 0],
            vec![sym("ldr-rq"), 1, 20, 2, 0],
            vec![sym("add-r"), 0, 0, 16],
            vec![sym("ret")]
        ],
        None,
        None
    );
    let live16_br = xa_be_a64_peep_pair_ldst_ex(
        vec![
            vec![sym("add-i"), 2, 1, 16],
            vec![sym("movz"), 16, 42, 0],
            vec![sym("ldr-rq"), 0, 20, 1, 0],
            vec![sym("ldr-rq"), 1, 20, 2, 0],
            vec![sym("b"), ".Luse16"],
            vec![sym("lbl"), ".Luse16"],
            vec![sym("add-r"), 0, 0, 16],
            vec![sym("ret")]
        ],
        None,
        None
    );
    let dead16_ok = xa_be_a64_peep_pair_ldst_ex(
        vec![
            vec![sym("add-i"), 2, 1, 16],
            vec![sym("movz"), 16, 42, 0],
            vec![sym("ldr-rq"), 0, 20, 1, 0],
            vec![sym("ldr-rq"), 1, 20, 2, 0],
            vec![sym("movz"), 16, 99, 0],
            vec![sym("add-r"), 0, 0, 16],
            vec![sym("ret")]
        ],
        None,
        None
    );
    let pr = xa_air_parse_str(xa_be_a64_w256_selftest_src());
    let fn0 = (if al_truthy(&(head(pr))) { head(xa_air_mod_funcs(tail(pr))) } else { None });
    let fn1 = (if fn0.is_none() { None } else { xa_be_a64_neon_w256_fn(fn0) });
    let bpr = xa_air_parse_str(xa_be_a64_w256_bad_exit_src());
    let bfn0 = (if al_truthy(&(head(bpr))) { head(xa_air_mod_funcs(tail(bpr))) } else { None });
    let bfn1 = (if bfn0.is_none() { None } else { xa_be_a64_neon_w256_fn(bfn0) });
    let b_strip = (if bfn1.is_none() { None } else { (xa_air_blk_name(xa_air_fn_blocks(bfn1)[1]) == "sel") });
    let b_no_h4 = (if bfn1.is_none() { None } else { xa_air_fn_blkidx(bfn1).get("h4").is_none() });
    let lpr = xa_air_parse_str(xa_be_a64_w256_lenof_src());
    let lf0 = (if al_truthy(&(head(lpr))) { nth(0, xa_air_mod_funcs(tail(lpr))) } else { None });
    let lf1 = (if lf0.is_none() { None } else { xa_be_a64_neon_w256_fn(lf0) });
    let lp2 = if lf1.is_none() {
        None
    } else {
        {
            let pi = xa_air_fn_blkidx(lf1).get("p2");
            if numberp(pi) {
                al_vec_ref(xa_air_fn_blocks(lf1), pi)
            } else {
                None
            }
        }
    };
    let lf_ok = (
        (!lp2.is_none()) &&
        (xa_air_v_param_facts(head(xa_air_blk_params(lp2))) == vec![vec!["len-of", xa_air_v_param_name(nth(1, xa_air_blk_params(lp2)))]])
    );
    let dv0 = (if al_truthy(&(head(lpr))) { nth(1, xa_air_mod_funcs(tail(lpr))) } else { None });
    let dv1 = (if dv0.is_none() { None } else { xa_be_a64_neon_f32_quiet_fn(dv0) });
    let dv_ok = (
        (!dv1.is_none()) &&
        (xa_air_blk_insts(xa_air_fn_blocks(dv1)[0]).len() > xa_air_blk_insts(xa_air_fn_blocks(dv0)[0]).len())
    );
    let cr = if fn0.is_none() {
        xa_air_err("parse")
    } else {
        xa_be_a64_compile_mod_opts(tail(pr), HashMap::new(), xa_cmod_new(), None, true)
    };
    let ir = (if al_truthy(&(xa_air_err_p(cr))) { None } else { head(nth(0, tail(cr))) });
    let ok = if (fwd == vec![
            vec![sym("add-i"), 2, 1, 16],
            vec![sym("add-r"), 16, 20, 1],
            vec![sym("ldp-q-off"), 0, 1, 16, 0]
        ]) {
        if (rev == vec![
                vec![sym("add-i"), 2, 1, 16],
                vec![sym("add-r"), 16, 20, 1],
                vec![sym("ldp-q-off"), 1, 0, 16, 0]
            ]) {
            if (dup_ld == vec![
                    vec![sym("add-i"), 2, 1, 16],
                    vec![sym("ldr-rq"), 0, 20, 1, 0],
                    vec![sym("ldr-rq"), 0, 20, 2, 0]
                ]) {
                if (dup_st == vec![
                        vec![sym("add-i"), 2, 1, 16],
                        vec![sym("add-r"), 16, 19, 1],
                        vec![sym("stp-q-off"), 0, 0, 16, 0]
                    ]) {
                    if (clob == vec![
                            vec![sym("add-i"), 2, 1, 16],
                            vec![sym("add-i"), 1, 1, 8],
                            vec![sym("ldr-rq"), 0, 20, 1, 0],
                            vec![sym("ldr-rq"), 1, 20, 2, 0]
                        ]) {
                        if (clob_ldp == vec![
                                vec![sym("add-i"), 2, 1, 16],
                                vec![sym("ldp-post"), 5, 6, 1, 16],
                                vec![sym("ldr-rq"), 0, 20, 1, 0],
                                vec![sym("ldr-rq"), 1, 20, 2, 0]
                            ]) {
                            if (clob_stp == vec![
                                    vec![sym("add-i"), 2, 1, 16],
                                    vec![sym("stp-pre"), 5, 6, 1, -16],
                                    vec![sym("ldr-rq"), 0, 20, 1, 0],
                                    vec![sym("ldr-rq"), 1, 20, 2, 0]
                                ]) {
                                if (vol == vec![
                                        vec![sym("add-i"), 2, 1, 16],
                                        vec![sym("ldr-rq"), 0, 20, 1, 0],
                                        vec![sym("ldr-rq"), 1, 20, 2, 0]
                                    ]) {
                                    if (live16 == vec![
                                            vec![sym("add-i"), 2, 1, 16],
                                            vec![sym("movz"), 16, 42, 0],
                                            vec![sym("ldr-rq"), 0, 20, 1, 0],
                                            vec![sym("ldr-rq"), 1, 20, 2, 0],
                                            vec![sym("add-r"), 0, 0, 16],
                                            vec![sym("ret")]
                                        ]) {
                                        if (live16_br == vec![
                                                vec![sym("add-i"), 2, 1, 16],
                                                vec![sym("movz"), 16, 42, 0],
                                                vec![sym("ldr-rq"), 0, 20, 1, 0],
                                                vec![sym("ldr-rq"), 1, 20, 2, 0],
                                                vec![sym("b"), ".Luse16"],
                                                vec![sym("lbl"), ".Luse16"],
                                                vec![sym("add-r"), 0, 0, 16],
                                                vec![sym("ret")]
                                            ]) {
                                            if (dead16_ok == vec![
                                                    vec![sym("add-i"), 2, 1, 16],
                                                    vec![sym("movz"), 16, 42, 0],
                                                    vec![sym("add-r"), 16, 20, 1],
                                                    vec![sym("ldp-q-off"), 0, 1, 16, 0],
                                                    vec![sym("movz"), 16, 99, 0],
                                                    vec![sym("add-r"), 0, 0, 16],
                                                    vec![sym("ret")]
                                                ]) {
                                                if (!fn1.is_none()) {
                                                    if (!al_truthy(&(xa_air_opt_lv_avx2_p(fn1)))) {
                                                        if (!bfn1.is_none()) {
                                                            if (!al_truthy(&(xa_air_opt_lv_avx2_p(bfn1)))) {
                                                                if al_truthy(&(b_strip)) {
                                                                    if al_truthy(&(b_no_h4)) {
                                                                        if al_truthy(&(lf_ok)) {
                                                                            if al_truthy(&(dv_ok)) {
                                                                                if (!ir.is_none()) {
                                                                                    if al_truthy(&(xa_be_a64_ir_has_op_p(ir, sym("ldp-q-off")))) {
                                                                                        if al_truthy(&(xa_be_a64_ir_has_op_p(ir, sym("stp-q-off")))) {
                                                                                            xa_be_a64_ir_has_op_p(ir, sym("v-fadd"))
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
    };
    if al_truthy(&(ok)) {
        true
    } else {
        panic!("{}", concat("w256 selftest: ", format_sexp(
    vec![
        sym("pr"),
        head(pr),
        sym("fn1"),
        (!fn1.is_none()),
        sym("avx2"),
        (if al_truthy(&(fn1)) { xa_air_opt_lv_avx2_p(fn1) } else { sym("no") }),
        sym("bpr"),
        head(bpr),
        sym("b-no-h4"),
        b_no_h4,
        sym("lf-ok"),
        lf_ok,
        sym("dv-ok"),
        dv_ok,
        sym("clob-ldp"),
        clob_ldp,
        sym("clob-stp"),
        clob_stp,
        sym("cr"),
        (if al_truthy(&(xa_air_err_p(cr))) { cr } else { sym("ok") }),
        sym("ldp"),
        (if al_truthy(&(ir)) { xa_be_a64_ir_has_op_p(ir, sym("ldp-q-off")) } else { None }),
        sym("stp"),
        (if al_truthy(&(ir)) { xa_be_a64_ir_has_op_p(ir, sym("stp-q-off")) } else { None }),
        sym("fadd"),
        (if al_truthy(&(ir)) { xa_be_a64_ir_has_op_p(ir, sym("v-fadd")) } else { None })
    ]
)));
    }
}

/// Self-test for branchless boolean/select compaction, tail-diamond hoisting, suffix-aware epilogue merging,
/// dual-imm/x17 store pairing, 1-bit compare merging, narrow-load mask unscaling, and multi-array idx11 sharing.
pub fn xa_be_a64_scalar_dens_selftest() -> Val {
    let cset_orr = xa_be_a64_peep_post(
        vec![
            vec![sym("lbl"), "f1"],
            vec![sym("cmp-i"), 0, 1],
            vec![sym("cset"), 23, "eq"],
            vec![sym("adds-r"), 2, 0, 1],
            vec![sym("cset"), 9, "vs"],
            vec![sym("orr-r"), 23, 23, 9],
            vec![sym("mov-rr"), 0, 23],
            vec![sym("ret")]
        ]
    );
    let cset_and_neg = xa_be_a64_peep_post(
        vec![
            vec![sym("lbl"), "f2"],
            vec![sym("cmp-i"), 0, 1],
            vec![sym("cset"), 9, "eq"],
            vec![sym("and-r"), 1, 1, 9],
            vec![sym("mov-rr"), 0, 1],
            vec![sym("ret")]
        ]
    );
    let cset_tst = xa_be_a64_peep_post(
        vec![
            vec![sym("lbl"), "f3"],
            vec![sym("cmp-i"), 0, 1],
            vec![sym("cset"), 4, "eq"],
            vec![sym("cmp-i"), 2, 3],
            vec![sym("cset"), 9, "lt"],
            vec![sym("tst-r"), 4, 9],
            vec![sym("bcond"), "eq", 10],
            vec![sym("movz"), 0, 1, 0],
            vec![sym("ret")],
            vec![sym("lbl"), 10],
            vec![sym("movz"), 0, 2, 0],
            vec![sym("ret")]
        ]
    );
    let cset_sink = xa_be_a64_peep_post(
        vec![
            vec![sym("lbl"), "f4"],
            vec![sym("cmp-r"), 2, 3],
            vec![sym("cset"), 9, "cc"],
            vec![sym("ubfm"), 2, 2, 61, 60],
            vec![sym("cbnz"), 9, 10],
            vec![sym("bl"), "rt_prim_oob"],
            vec![sym("brk"), 0],
            vec![sym("lbl"), 10],
            vec![sym("mov-rr"), 0, 2],
            vec![sym("ret")]
        ]
    );
    let cmp1b = xa_be_a64_peep_post(
        vec![
            vec![sym("lbl"), "f5"],
            vec![sym("cmp-i"), 0, 65],
            vec![sym("bcond"), "eq", 10],
            vec![sym("cmp-i"), 0, 97],
            vec![sym("bcond"), "eq", 10],
            vec![sym("movz"), 0, 0, 0],
            vec![sym("ret")],
            vec![sym("lbl"), 10],
            vec![sym("movz"), 0, 1, 0],
            vec![sym("ret")]
        ]
    );
    let cmp1b_neg = xa_be_a64_peep_post(
        vec![
            vec![sym("lbl"), "f6"],
            vec![sym("cmp-i"), 0, 65],
            vec![sym("bcond"), "eq", 10],
            vec![sym("cmp-i"), 0, 68],
            vec![sym("bcond"), "eq", 10],
            vec![sym("movz"), 0, 0, 0],
            vec![sym("ret")],
            vec![sym("lbl"), 10],
            vec![sym("movz"), 0, 1, 0],
            vec![sym("ret")]
        ]
    );
    let td = xa_be_a64_peep_post(
        vec![
            vec![sym("lbl"), "f7"],
            vec![sym("cbz"), 0, 10],
            vec![sym("mov-rr"), 1, 2],
            vec![sym("b"), 11],
            vec![sym("lbl"), 10],
            vec![sym("neg-r"), 2, 2],
            vec![sym("mov-rr"), 1, 2],
            vec![sym("lbl"), 11],
            vec![sym("mov-rr"), 0, 1],
            vec![sym("ret")]
        ]
    );
    let epi_mix = xa_be_a64_peep_pair_ldst(
        vec![
            vec![sym("lbl"), "xfn_em"],
            vec![sym("cbz"), 0, 10],
            vec![sym("str-x"), 31, 28, 224],
            vec![sym("mov-rr"), 31, 29],
            vec![sym("ldp-post"), 29, 30, 31, 2],
            vec![sym("ret")],
            vec![sym("lbl"), 10],
            vec![sym("movz"), 0, 7, 0],
            vec![sym("mov-rr"), 31, 29],
            vec![sym("ldp-post"), 29, 30, 31, 2],
            vec![sym("ret")]
        ],
        None
    );
    let st2_ok = xa_be_a64_peep_pair_ldst(
        vec![
            vec![sym("lbl"), "f8"],
            vec![sym("movz"), 16, 1, 0],
            vec![sym("stur-x"), 16, 0, 0],
            vec![sym("movz"), 16, 2, 0],
            vec![sym("stur-x"), 16, 0, 8],
            vec![sym("movz"), 17, 0, 0],
            vec![sym("ret")]
        ],
        None
    );
    let st2_tc_neg = xa_be_a64_peep_pair_ldst(
        vec![
            vec![sym("lbl"), "f9"],
            vec![sym("movz"), 16, 1, 0],
            vec![sym("str-x"), 16, 28, 216],
            vec![sym("movz"), 16, 2, 0],
            vec![sym("str-x"), 16, 28, 224],
            vec![sym("movz"), 17, 0, 0],
            vec![sym("ret")]
        ],
        None
    );
    let idx11 = xa_be_a64_peep_post(
        vec![
            vec![sym("lbl"), "f10"],
            vec![sym("add-i"), 16, 20, 11],
            vec![sym("ldr-rd"), 0, 16, 0, 0],
            vec![sym("add-i"), 16, 21, 11],
            vec![sym("ldr-rd"), 1, 16, 0, 0],
            vec![sym("fadd-d"), 0, 0, 1],
            vec![sym("add-i"), 16, 22, 11],
            vec![sym("str-rd"), 0, 16, 0, 0],
            vec![sym("movz"), 16, 0, 0],
            vec![sym("ret")]
        ]
    );
    let unsc_bm = xa_be_a64_peep_post(
        vec![
            vec![sym("lbl"), "f11"],
            vec![sym("ldr-rb"), 9, 2, 3, 0],
            vec![sym("ubfm"), 9, 9, 61, 60],
            vec![sym("and-bm"), 9, 9, 55, 1],
            vec![sym("cmp-i"), 9, 1024],
            vec![sym("bcond"), "ne", 10],
            vec![sym("movz"), 0, 1, 0],
            vec![sym("ret")],
            vec![sym("lbl"), 10],
            vec![sym("movz"), 0, 0, 0],
            vec![sym("ret")]
        ]
    );
    let unsc_b63_neg = xa_be_a64_peep_post(
        vec![
            vec![sym("lbl"), "f11b"],
            vec![sym("ldrsw-x"), 9, 2, 0],
            vec![sym("ubfm"), 9, 9, 61, 60],
            vec![sym("tst-bm"), 9, 1, 0],
            vec![sym("bcond"), "mi", 10],
            vec![sym("movz"), 0, 1, 0],
            vec![sym("ret")],
            vec![sym("lbl"), 10],
            vec![sym("movz"), 0, 0, 0],
            vec![sym("ret")]
        ]
    );
    let mul3 = xa_be_a64_peep_post(
        vec![
            vec![sym("lbl"), "f12"],
            vec![sym("ubfm"), 9, 0, 62, 61],
            vec![sym("sub-r"), 9, 9, 0],
            vec![sym("mov-rr"), 0, 9],
            vec![sym("movz"), 9, 0, 0],
            vec![sym("ret")]
        ]
    );
    let cs_id = xa_be_a64_peep_post(
        vec![
            vec![sym("lbl"), "f13"],
            vec![sym("csel"), 0, 2, 2, "eq"],
            vec![sym("orr-r"), 0, 0, 0],
            vec![sym("ret")]
        ]
    );
    let movk_neg = xa_be_a64_peep_post(
        vec![
            vec![sym("lbl"), "f14"],
            vec![sym("movz"), 13, 1, 0],
            vec![sym("movk"), 13, 1, 1],
            vec![sym("cmp-i"), 1, 2],
            vec![sym("cset"), 14, "lt"],
            vec![sym("and-r"), 9, 13, 14],
            vec![sym("mov-rr"), 0, 9],
            vec![sym("ret")]
        ]
    );
    let unk_neg = xa_be_a64_peep_post(
        vec![
            vec![sym("lbl"), "f15"],
            vec![sym("movz"), 13, 1, 0],
            vec![sym("crc32cx"), 13, 13, 1],
            vec![sym("cmp-i"), 1, 2],
            vec![sym("cset"), 14, "lt"],
            vec![sym("and-r"), 9, 13, 14],
            vec![sym("mov-rr"), 0, 9],
            vec![sym("ret")]
        ]
    );
    let msr_neg = xa_be_a64_peep_post(
        vec![
            vec![sym("lbl"), "f16"],
            vec![sym("cmp-r"), 2, 3],
            vec![sym("cset"), 9, "cc"],
            vec![sym("msr-sysreg"), 2, 0],
            vec![sym("cbnz"), 9, 10],
            vec![sym("bl"), "rt_prim_oob"],
            vec![sym("brk"), 0],
            vec![sym("lbl"), 10],
            vec![sym("mov-rr"), 0, 2],
            vec![sym("ret")]
        ]
    );
    let x30_sink_neg = xa_be_a64_peep_post(
        vec![
            vec![sym("lbl"), "f17"],
            vec![sym("and-bm"), 9, 30, 0, 0],
            vec![sym("mov-rr"), 30, 0],
            vec![sym("cbnz"), 9, 10],
            vec![sym("movz"), 0, 1, 0],
            vec![sym("ret")],
            vec![sym("lbl"), 10],
            vec![sym("movz"), 0, 2, 0],
            vec![sym("ret")]
        ]
    );
    let x29_sink_neg = xa_be_a64_peep_post(
        vec![
            vec![sym("lbl"), "f18"],
            vec![sym("and-bm"), 9, 29, 0, 0],
            vec![sym("ldp-post"), 29, 30, 31, 2],
            vec![sym("cbnz"), 9, 10],
            vec![sym("movz"), 0, 1, 0],
            vec![sym("ret")],
            vec![sym("lbl"), 10],
            vec![sym("movz"), 0, 2, 0],
            vec![sym("ret")]
        ]
    );
    let stppre_b1_neg = xa_be_a64_peep_post(
        vec![
            vec![sym("lbl"), "f19"],
            vec![sym("movz"), 1, 1, 0],
            vec![sym("stp-pre"), 5, 6, 1, -16],
            vec![sym("cmp-i"), 2, 3],
            vec![sym("cset"), 9, "eq"],
            vec![sym("orr-r"), 0, 1, 9],
            vec![sym("ret")]
        ]
    );
    let stppre_and_neg = xa_be_a64_peep_post(
        vec![
            vec![sym("lbl"), "f20"],
            vec![sym("and-bm"), 9, 1, 0, 0],
            vec![sym("stp-pre"), 5, 6, 1, -16],
            vec![sym("cbnz"), 9, 10],
            vec![sym("movz"), 0, 1, 0],
            vec![sym("ret")],
            vec![sym("lbl"), 10],
            vec![sym("movz"), 0, 2, 0],
            vec![sym("ret")]
        ]
    );
    let stppre_idx_neg = xa_be_a64_peep_post(
        vec![
            vec![sym("lbl"), "f21"],
            vec![sym("add-i"), 16, 20, 11],
            vec![sym("ldr-rd"), 0, 16, 1, 0],
            vec![sym("stp-pre"), 5, 6, 1, -16],
            vec![sym("add-i"), 16, 21, 11],
            vec![sym("ldr-rd"), 1, 16, 1, 0],
            vec![sym("fadd-d"), 0, 0, 1],
            vec![sym("movz"), 16, 0, 0],
            vec![sym("ret")]
        ]
    );
    let c16_hdr_neg = xa_be_a64_peep_pair_ldst(
        vec![
            vec![sym("lbl"), "f22"],
            vec![sym("ldur-x"), 16, 29, -40],
            vec![sym("stur-x"), 16, 29, -16],
            vec![sym("ldur-x"), 16, 29, -32],
            vec![sym("stur-x"), 16, 29, -8],
            vec![sym("movz"), 16, 0, 0],
            vec![sym("movz"), 17, 0, 0],
            vec![sym("ret")]
        ],
        None
    );
    let x18_bl_neg = xa_be_a64_peep_post(
        vec![
            vec![sym("lbl"), "f23"],
            vec![sym("movz"), 18, 1, 0],
            vec![sym("bl"), "foo"],
            vec![sym("cmp-i"), 2, 3],
            vec![sym("cset"), 9, "eq"],
            vec![sym("orr-r"), 0, 18, 9],
            vec![sym("ret")]
        ]
    );
    let ok = if al_truthy(&(xa_be_a64_ir_has_exact_op_p(cset_orr, vec![sym("csinc"), 23, 23, 31, "vc"]))) {
        if (!(al_truthy(&(xa_be_a64_ir_has_op_p(cset_and_neg, sym("csel")))))) {
            if al_truthy(&(xa_be_a64_ir_has_exact_op_p(cset_tst, vec![sym("ccmp-i"), 4, 0, 4, "lt"]))) {
                if (!(al_truthy(&(xa_be_a64_ir_has_op_p(cset_sink, sym("cset")))))) {
                    if al_truthy(&(xa_be_a64_ir_has_exact_op_p(cset_sink, vec![sym("bcond"), "cc", 10]))) {
                        if al_truthy(&(xa_be_a64_ir_has_exact_op_p(cmp1b, vec![sym("orr-bm"), 16, 0, 59, 0]))) {
                            if al_truthy(&(xa_be_a64_ir_has_exact_op_p(cmp1b, vec![sym("cmp-i"), 16, 97]))) {
                                if (!(al_truthy(&(xa_be_a64_ir_has_op_p(cmp1b_neg, sym("orr-bm")))))) {
                                    if al_truthy(&(xa_be_a64_ir_has_exact_op_p(td, vec![sym("cbnz"), 0, 10]))) {
                                        if (!(al_truthy(&(xa_be_a64_ir_has_op_p(td, sym("b")))))) {
                                            if al_truthy(&(xa_be_a64_ir_has_exact_op_p(epi_mix, vec![sym("lbl"), ".Ltm_xfn_em_0"]))) {
                                                if al_truthy(&(xa_be_a64_ir_has_exact_op_p(epi_mix, vec![sym("b"), ".Ltm_xfn_em_0"]))) {
                                                    if al_truthy(&(xa_be_a64_ir_has_exact_op_p(st2_ok, vec![sym("stp-off"), 17, 16, 0, 0]))) {
                                                        if (!(al_truthy(&(xa_be_a64_ir_has_op_p(st2_tc_neg, sym("stp-off")))))) {
                                                            if al_truthy(&(xa_be_a64_ir_has_exact_op_p(idx11, vec![sym("add-i"), 16, 0, 11]))) {
                                                                if al_truthy(&(xa_be_a64_ir_has_exact_op_p(idx11, vec![sym("ldr-rd"), 1, 21, 16, 0]))) {
                                                                    if al_truthy(&(xa_be_a64_ir_has_exact_op_p(idx11, vec![sym("str-rd"), 0, 22, 16, 0]))) {
                                                                        if (!(al_truthy(&(xa_be_a64_ir_has_op_p(unsc_bm, sym("ubfm")))))) {
                                                                            if al_truthy(&(xa_be_a64_ir_has_exact_op_p(unsc_bm, vec![sym("and-bm"), 9, 9, 58, 1]))) {
                                                                                if al_truthy(&(xa_be_a64_ir_has_exact_op_p(unsc_bm, vec![sym("cmp-i"), 9, 128]))) {
                                                                                    if al_truthy(&(xa_be_a64_ir_has_exact_op_p(unsc_b63_neg, vec![sym("tst-bm"), 9, 1, 0]))) {
                                                                                        if al_truthy(&(xa_be_a64_ir_has_exact_op_p(mul3, vec![sym("add-r-lsl"), 0, 0, 0, 1]))) {
                                                                                            if (cs_id == vec![vec![sym("lbl"), "f13"], vec![sym("mov-rr"), 0, 2], vec![sym("ret")]]) {
                                                                                                if (!(al_truthy(&(xa_be_a64_ir_has_op_p(movk_neg, sym("csel")))))) {
                                                                                                    if (!(al_truthy(&(xa_be_a64_ir_has_op_p(unk_neg, sym("csel")))))) {
                                                                                                        if al_truthy(&(xa_be_a64_ir_has_op_p(msr_neg, sym("cset")))) {
                                                                                                            (
                                                                                                                (!(al_truthy(&(xa_be_a64_ir_has_op_p(x30_sink_neg, sym("tbnz")))))) &&
                                                                                                                (
                                                                                                                    (!(al_truthy(&(xa_be_a64_ir_has_op_p(x29_sink_neg, sym("tbnz")))))) &&
                                                                                                                    (
                                                                                                                        (!(al_truthy(&(xa_be_a64_ir_has_op_p(stppre_b1_neg, sym("csinc")))))) &&
                                                                                                                        (
                                                                                                                            (!(al_truthy(&(xa_be_a64_ir_has_op_p(stppre_and_neg, sym("tbnz")))))) &&
                                                                                                                            (
                                                                                                                                (!(al_truthy(&(xa_be_a64_ir_has_exact_op_p(stppre_idx_neg, vec![sym("add-i"), 16, 1, 11]))))) &&
                                                                                                                                (
                                                                                                                                    (!(al_truthy(&(xa_be_a64_ir_has_op_p(c16_hdr_neg, sym("stp-off")))))) &&
                                                                                                                                    (!(al_truthy(&(xa_be_a64_ir_has_op_p(x18_bl_neg, sym("csinc"))))))
                                                                                                                                )
                                                                                                                            )
                                                                                                                        )
                                                                                                                    )
                                                                                                                )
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
    };
    if al_truthy(&(ok)) {
        true
    } else {
        panic!("{}", concat("a64 scalar-dens selftest failed: ", format_sexp(
    vec![
        sym("orr"),
        cset_orr,
        sym("and-neg"),
        cset_and_neg,
        sym("tst"),
        cset_tst,
        sym("sink"),
        cset_sink,
        sym("c1b"),
        cmp1b,
        sym("c1b-neg"),
        cmp1b_neg,
        sym("td"),
        td,
        sym("epi"),
        epi_mix,
        sym("st2"),
        st2_ok,
        sym("st2-neg"),
        st2_tc_neg,
        sym("idx11"),
        idx11,
        sym("unsc"),
        unsc_bm,
        sym("mul3"),
        mul3,
        sym("cs-id"),
        cs_id
    ]
)));
    }
}

/// Unit & adversarial tests for AArch64 mul.ovf strength reduction, tbz/cbz loop rotation, chunk-local external
/// branch veneer reuse, ubfiz/cset-csel/cset-cbz/and-cmp0/tail-merge peepholes, and NEON i64x2/f64x2 reduce.
pub fn xa_be_a64_opt_codegen_selftest() -> Val {
    let src = "(air-module opt_cg\n                (func mul8_ovf ((x i64)) -> (i64)\n                  (attrs (effects) (caps))\n                  (block entry ((x i64))\n                    (= ((p i64) (ov b1)) (l.mul.ovf x (i 8)))\n                    (br ov (bov) (bok)))\n                  (block bov () (ret (i -1)))\n                  (block bok () (ret p)))\n                (func mulm1_ovf ((x i64)) -> (i64)\n                  (attrs (effects) (caps))\n                  (block entry ((x i64))\n                    (= ((p i64) (ov b1)) (l.mul.ovf x (i -1)))\n                    (br ov (bov) (bok)))\n                  (block bov () (ret (i 0)))\n                  (block bok () (ret p)))\n                (func mul0_ovf ((x i64)) -> (i64)\n                  (attrs (effects) (caps))\n                  (block entry ((x i64))\n                    (= ((p i64) (ov b1)) (l.mul.ovf x (i 0)))\n                    (br ov (bov) (bok)))\n                  (block bov () (ret (i -1)))\n                  (block bok () (ret p)))\n                (func mul1_ovf ((x i64)) -> (i64)\n                  (attrs (effects) (caps))\n                  (block entry ((x i64))\n                    (= ((p i64) (ov b1)) (l.mul.ovf x (i 1)))\n                    (br ov (bov) (bok)))\n                  (block bov () (ret (i -1)))\n                  (block bok () (ret p)))\n                (func mul3_ovf ((x i64)) -> (i64)\n                  (attrs (effects) (caps))\n                  (block entry ((x i64))\n                    (= ((p i64) (ov b1)) (l.mul.ovf x (i 3)))\n                    (br ov (bov) (bok)))\n                  (block bov () (ret (i 0)))\n                  (block bok () (ret p)))\n                (func red_v2 ((a (vec i64 2)) (b (vec f64 2))) -> (f64)\n                  (attrs (effects) (caps))\n                  (block entry ((a (vec i64 2)) (b (vec f64 2)))\n                    (= (m i64) (v.reduce (sym mul) (type (vec i64 2)) a))\n                    (= (d f64) (v.reduce (sym mul) (type (vec f64 2)) b))\n                    (= (fm f64) (l.cvt.f64.i64 m))\n                    (= (r f64) (l.fadd fm d))\n                    (ret r))))";
    let pr = xa_air_parse_str(src);
    let m = if al_truthy(&(head(pr))) {
        tail(pr)
    } else {
        panic!("{}", concat("opt-cg parse: ", tail(pr)))
    };
    let fm = map_put(map_put(map_put(map_put(map_put(map_put(HashMap::new(), "red_v2", vec!["xfn_red_v2", "xclo_red_v2", 2]), "mul3_ovf", vec!["xfn_mul3_ovf", "xclo_mul3_ovf", 1]), "mul1_ovf", vec!["xfn_mul1_ovf", "xclo_mul1_ovf", 1]), "mul0_ovf", vec!["xfn_mul0_ovf", "xclo_mul0_ovf", 1]), "mulm1_ovf", vec!["xfn_mulm1_ovf", "xclo_mulm1_ovf", 1]), "mul8_ovf", vec!["xfn_mul8_ovf", "xclo_mul8_ovf", 1]);
    let cr = xa_be_a64_compile_mod_opts(m, fm, xa_cmod_new(), None, true);
    let _chk = (if al_truthy(&(xa_air_err_p(cr))) { panic!("{}", tail(cr)) } else { None });
    let irs = nth(0, tail(cr));
    let ir_m8 = nth(0, irs);
    let ir_mm1 = nth(1, irs);
    let ir_m0 = nth(2, irs);
    let ir_m1 = nth(3, irs);
    let ir_m3 = nth(4, irs);
    let ir_rv = nth(5, irs);
    let vfn1 = vec![vec![sym("lbl"), "f1"], vec![sym("bcond"), "ls", "rt_sb_stack_err"], vec![sym("ret")]];
    let vfn2 = vec![vec![sym("lbl"), "f2"], vec![sym("bcond"), "ls", "rt_sb_stack_err"], vec![sym("ret")]];
    let s0 = xa_be_a64_stream_new(0, HashMap::new());
    let s1 = xa_be_a64_stream_add_fn_ir(vfn1, 4194304, s0);
    let s2 = xa_be_a64_stream_add_fn_ir(vfn2, 4194304, s1);
    let s_far0 = vec![950000, nth(1, s1), None, None, 0, None];
    let s_far1 = xa_be_a64_stream_add_fn_ir(vfn2, 4194304, s_far0);
    let ven_ok = (
        (nth(0, s1) == 12) &&
        (
            (nth(0, s2) == 20) &&
            (
                (nth(0, s_far1) == 950012) &&
                (
                    (nth(1, s1)).contains_key(".L_a64ven_rt_sb_stack_err") &&
                    (!(al_truthy(&(xa_be_a64_ir_has_op_p(nth(5, s1), ".L_a64ven_rt_sb_stack_err")))))
                )
            )
        )
    );
    let rot_ir = xa_be_a64_rot_run(
        vec![
            vec![sym("lbl"), "rf"],
            vec![sym("movz"), 0, 0, 0],
            vec![sym("lbl"), 10],
            vec![sym("tbz"), 1, 63, 20],
            vec![sym("add-i"), 1, 1, 1],
            vec![sym("b"), 10],
            vec![sym("lbl"), 20],
            vec![sym("ret")]
        ]
    );
    let p_ubf = xa_be_a64_peephole(
        vec![
            vec![sym("lbl"), "pu"],
            vec![sym("ubfm"), 0, 0, 61, 60],
            vec![sym("and-bm"), 0, 0, 0, 7],
            vec![sym("ret")]
        ]
    );
    let p_m17 = xa_be_a64_peephole(
        vec![
            vec![sym("lbl"), "pm"],
            vec![sym("mov-rr"), 17, 16],
            vec![sym("stur-x"), 17, 29, -16],
            vec![sym("ret")]
        ]
    );
    let p_epi = xa_be_a64_peephole(
        vec![
            vec![sym("lbl"), "pe"],
            vec![sym("cbz"), 0, 10],
            vec![sym("adr-ldr-x"), 0, "xsym_a"],
            vec![sym("ret")],
            vec![sym("lbl"), 10],
            vec![sym("adr-ldr-x"), 0, "xsym_a"],
            vec![sym("ret")]
        ]
    );
    let p_xq = xa_be_a64_peephole(
        vec![
            vec![sym("lbl"), "px"],
            vec![sym("cbz"), 0, 10],
            vec![sym("adr-ldr-x"), 0, "xq_0"],
            vec![sym("ret")],
            vec![sym("lbl"), 10],
            vec![sym("adr-ldr-x"), 0, "xq_0"],
            vec![sym("ret")]
        ]
    );
    let pp_cneg = xa_be_a64_post_peep(
        vec![
            vec![sym("lbl"), "pc"],
            vec![sym("cmp-i"), 1, 0],
            vec![sym("neg-r"), 4, 1],
            vec![sym("cset"), 3, "lt"],
            vec![sym("cmp-i"), 3, 0],
            vec![sym("csel"), 1, 4, 1, "ne"],
            vec![sym("mov-rr"), 0, 1],
            vec![sym("str-x"), 31, 28, 224],
            vec![sym("ret")]
        ],
        HashMap::new(),
        None,
        None
    );
    let pp_ubw = xa_be_a64_post_peep(
        vec![
            vec![sym("lbl"), "pw"],
            vec![sym("ubfm"), 2, 0, 0, 31],
            vec![sym("stur-w"), 2, 1, 32],
            vec![sym("str-x"), 31, 28, 224],
            vec![sym("ret")]
        ],
        HashMap::new(),
        None,
        None
    );
    let pp_ubw_mv = xa_be_a64_post_peep(
        vec![
            vec![sym("lbl"), "pw2"],
            vec![sym("ubfm"), 2, 0, 0, 31],
            vec![sym("stur-w"), 2, 1, 32],
            vec![sym("str-x"), 31, 28, 224],
            vec![sym("ret")]
        ],
        HashMap::new(),
        None,
        true
    );
    let ok = if al_truthy(&(xa_be_a64_ir_has_exact_op_p(ir_m8, vec![sym("cmp-r-asr"), 0, 16, 3]))) {
        if (!(al_truthy(&(xa_be_a64_ir_has_op_p(ir_m8, sym("smulh")))))) {
            if (!(al_truthy(&(xa_be_a64_ir_has_op_p(ir_m8, sym("stp-pre")))))) {
                if al_truthy(&(xa_be_a64_ir_has_exact_op_p(ir_mm1, vec![sym("subs-r"), 0, 31, 0]))) {
                    if (!(al_truthy(&(xa_be_a64_ir_has_op_p(ir_mm1, sym("smulh")))))) {
                        if (!(al_truthy(&(xa_be_a64_ir_has_op_p(ir_m0, sym("cmp-r")))))) {
                            if (!(al_truthy(&(xa_be_a64_ir_has_op_p(ir_m0, sym("smulh")))))) {
                                if (xa_be_a64_ir_count_op_loop(ir_m0, sym("bcond"), 0) == 1) {
                                    if (!(al_truthy(&(xa_be_a64_ir_has_op_p(ir_m1, sym("cmp-r")))))) {
                                        if (!(al_truthy(&(xa_be_a64_ir_has_op_p(ir_m1, sym("smulh")))))) {
                                            if (xa_be_a64_ir_count_op_loop(ir_m1, sym("bcond"), 0) == 1) {
                                                if (!(al_truthy(&(xa_be_a64_ir_has_op_p(ir_m3, sym("stp-pre")))))) {
                                                    if al_truthy(&(xa_be_a64_ir_has_op_p(ir_rv, sym("v-umov-d")))) {
                                                        if al_truthy(&(xa_be_a64_ir_has_op_p(ir_rv, sym("v-dup-d")))) {
                                                            if (!(al_truthy(&(xa_be_a64_ir_has_op_p(ir_rv, sym("stur-q")))))) {
                                                                if al_truthy(&(ven_ok)) {
                                                                    if al_truthy(&(xa_be_a64_ir_has_exact_op_p(rot_ir, vec![sym("tbnz"), 1, 63, 10]))) {
                                                                        if al_truthy(&(xa_be_a64_ir_has_exact_op_p(p_ubf, vec![sym("ubfm"), 0, 0, 61, 4]))) {
                                                                            if (!(al_truthy(&(xa_be_a64_ir_has_op_p(p_ubf, sym("and-bm")))))) {
                                                                                if al_truthy(&(xa_be_a64_ir_has_exact_op_p(p_m17, vec![sym("stur-x"), 16, 29, -16]))) {
                                                                                    if (xa_be_a64_ir_count_op_loop(p_epi, sym("adr-ldr-x"), 0) == 1) {
                                                                                        if (xa_be_a64_ir_count_op_loop(p_xq, sym("adr-ldr-x"), 0) == 2) {
                                                                                            if al_truthy(&(xa_be_a64_ir_has_exact_op_p(pp_cneg, vec![sym("csneg"), 1, 1, 1, "ge"]))) {
                                                                                                if (!(al_truthy(&(xa_be_a64_ir_has_op_p(pp_cneg, sym("cset")))))) {
                                                                                                    if al_truthy(&(xa_be_a64_ir_has_exact_op_p(pp_ubw, vec![sym("stur-w"), 0, 1, 32]))) {
                                                                                                        if (!(al_truthy(&(xa_be_a64_ir_has_op_p(pp_ubw, sym("ubfm")))))) {
                                                                                                            xa_be_a64_ir_has_op_p(pp_ubw_mv, sym("ubfm"))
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
    if al_truthy(&(ok)) {
        true
    } else {
        panic!("{}", concat("a64 opt-codegen selftest failed: ", format_sexp(
    vec![
        sym("m8"),
        ir_m8,
        sym("mm1"),
        ir_mm1,
        sym("m3"),
        ir_m3,
        sym("rv"),
        ir_rv,
        sym("ven"),
        ven_ok,
        sym("rot"),
        rot_ir,
        sym("ubf"),
        p_ubf,
        sym("m17"),
        p_m17,
        sym("epi"),
        p_epi,
        sym("xq"),
        p_xq,
        sym("cneg"),
        pp_cneg,
        sym("ubw"),
        pp_ubw,
        sym("mv"),
        pp_ubw_mv
    ]
)));
    }
}

