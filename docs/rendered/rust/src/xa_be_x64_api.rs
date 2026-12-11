// [Alien pure view (rust) | 249 fns, 0 structs | 4 effectful]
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
fn al_vec_ref<T: Clone>(v: impl AsRef<[T]>, i: i64) -> T { let s = v.as_ref(); let k = if i < 0 { (s.len() as i64) + i } else { i }; s[k as usize].clone() }
fn al_div(a: i64, b: i64) -> i64 { let q = a / b; if a % b != 0 && ((a < 0) != (b < 0)) { q - 1 } else { q } } // floored
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

/// Classify a hoistable stub move as `(list kind dst read-key)`: kind 'reg (GPR destination) or 'slot (8-byte
/// `[rbp + off]` destination below the GC count header), read-key the GPR id or slot offset it reads (nil for an
/// immediate). Only non-faulting, flag-free moves qualify; anything else is nil.
pub fn xa_be_x64_sh_mov_info(ins: Val) -> Val {
    let op = head(ins);
    match op {
        1 => {
            let d = nth(1, ins);
            let s = nth(2, ins);
            if ((d == 4) || (d == 5) || (d == 12) || (d == 13) || (d == s) || (s == 4) || (s == 5)) {
                None
            } else {
                vec![sym("reg"), d, s]
            }
        }
        2 => {
            let d = nth(1, ins);
            let off = nth(3, ins);
            if ((nth(2, ins) == 5) &&
                (off < -8) &&
                ((off & 7) == 0) &&
                (!(d == 4)) &&
                (!(d == 5)) &&
                (!(d == 12)) &&
                (!(d == 13))) {
                vec![sym("reg"), d, off]
            } else {
                None
            }
        }
        3 => {
            let off = nth(2, ins);
            let s = nth(3, ins);
            if ((nth(1, ins) == 5) && (off < -8) && ((off & 7) == 0) && (!(s == 4)) && (!(s == 5))) {
                vec![sym("slot"), off, s]
            } else {
                None
            }
        }
        4 => {
            let d = nth(1, ins);
            if ((d == 4) || (d == 5) || (d == 12) || (d == 13)) {
                None
            } else {
                vec![sym("reg"), d, None]
            }
        }
        142 => {
            let off = nth(2, ins);
            if ((nth(1, ins) == 5) && (off < -8) && ((off & 7) == 0)) {
                vec![sym("slot"), off, None]
            } else {
                None
            }
        }
        _ => {
            None
        }
    }
}

/// Return `(cons moves lt)` when the instructions from index `i` are 1..2 hoistable moves then `(7 lt)` to a local
/// label, else nil.
pub fn xa_be_x64_sh_stub(iv: Val, i: Val, n: Val, k: Val, acc: Val) -> Val {
    if (i >= n) {
        None
    } else {
        let ins = al_vec_ref(iv, i);
        let op = head(ins);
        if (op == 7) {
            let lt = nth(1, ins);
            if ((k > 0) && al_truthy(&(xa_be_x64_peep_local_lbl_p(lt)))) {
                cons(reverse(acc), lt)
            } else {
                None
            }
        } else if (k >= 2) {
            None
        } else if xa_be_x64_sh_mov_info(ins).is_none() {
            None
        } else {
            xa_be_x64_sh_stub(iv, al_wrap((i + 1)), n, al_wrap((k + 1)), cons(ins, acc))
        }
    }
}

/// True when the access `[disp, disp + w)` overlaps the 8-byte slot at `off`.
pub fn xa_be_x64_sh_overlap_p(disp: Val, w: Val, off: Val) -> Val {
    ((disp < al_wrap((off + 8))) && (al_wrap((disp + w)) > off))
}

/// Classify how `ins` touches the 8-byte frame slot `[rbp + off]`: 'kill (exact full overwrite, or the frame teardown
/// `mov rsp, rbp` after which no slot is read), 'use (any read, partial or wide overlap, rbp-based address escape or
/// copy, rbp as a SIB base or index, indirect call, arena call, or, when `groot` marks a counted GC-root slot, any
/// call: every call is a GC safepoint that scans counted slots), or nil (no interaction).
pub fn xa_be_x64_sh_slot_touch(ins: Val, off: Val, groot: Val) -> Val {
    let op = head(ins);
    match op {
        1 => {
            if (!(nth(2, ins) == 5)) {
                None
            } else if (nth(1, ins) == 4) {
                sym("kill")
            } else {
                sym("use")
            }
        }
        3 | 142 => {
            if (nth(1, ins) == 5) {
                let d = nth(2, ins);
                if (d == off) {
                    sym("kill")
                } else if al_truthy(&(xa_be_x64_sh_overlap_p(d, 8, off))) {
                    sym("use")
                } else {
                    None
                }
            } else {
                None
            }
        }
        39 | 136 | 144 | 96 | 115 | 98 | 151 | 107 | 122 | 128 => {
            if ((nth(1, ins) == 5) && al_truthy(&(xa_be_x64_sh_overlap_p(nth(2, ins), 32, off)))) {
                sym("use")
            } else {
                None
            }
        }
        2 | 38 | 135 | 143 | 95 | 114 | 81 | 97 | 111 | 126 | 134 | 171 | 106 | 121 | 127 => {
            if ((nth(2, ins) == 5) && al_truthy(&(xa_be_x64_sh_overlap_p(nth(3, ins), 32, off)))) {
                sym("use")
            } else {
                None
            }
        }
        14 => {
            if (nth(2, ins) == 5) {
                sym("use")
            } else {
                None
            }
        }
        148 | 40 | 42 | 44 | 187 | 196 | 197 | 210 | 120 => {
            if ((nth(2, ins) == 5) || (nth(3, ins) == 5)) {
                sym("use")
            } else {
                None
            }
        }
        41 | 43 | 45 | 188 | 190 | 211 => {
            if ((nth(1, ins) == 5) || (nth(2, ins) == 5)) {
                sym("use")
            } else {
                None
            }
        }
        72 | 73 | 74 => {
            if (nth(1, ins) == 5) {
                sym("use")
            } else {
                None
            }
        }
        9 => {
            let tgt = nth(1, ins);
            if (al_truthy(&(groot)) || (!stringp(tgt)) || (string_find(tgt, "arena", 0) >= 0)) {
                sym("use")
            } else {
                None
            }
        }
        54 | 55 | 59 | 243 | 244 => {
            sym("use")
        }
        _ => {
            None
        }
    }
}

/// True when the `pause` at index `i` is the unreachable tail of a noreturn trap call (any other `pause`, such as a
/// spin-wait hint, falls through like an ordinary instruction).
pub fn xa_be_x64_sh_pause_exit_p(iv: Val, i: Val) -> Val {
    if (i > 0) {
        {
            let p = al_vec_ref(iv, al_wrap((i - 1)));
            (if (head(p) == 9) { xa_be_x64_gcd_noreturn_lbl_p(nth(1, p)) } else { None })
        }
    } else {
        None
    }
}

/// At a function exit or noreturn transfer reading GPR mask `mask`, a raw slot is dead and a register is dead unless
/// read; a counted GC-root slot ('groot) is not, since the frame may still be scanned (only the teardown kills it).
pub fn xa_be_x64_sh_exit_ok_p(kind: Val, dst: Val, mask: Val) -> Val {
    if al_eq(kind, sym("slot")) {
        true
    } else if al_eq(kind, sym("groot")) {
        None
    } else {
        ((mask & al_wrap((1 << (dst & 63)))) == 0)
    }
}

/// Pop the next unvisited path start from `wl` and walk it, or succeed when every path is proven.
// local
// !unique: seen: !map
fn xa_be_x64_sh_dead_p(iv: Val, n: Val, lbl_pos: Val, kind: Val, dst: Val, call_arity_m: Val, wl: Val, seen: HashMap<Val, Val>, budget: Val) -> Val {
    if wl.is_none() {
        true
    } else if seen.contains_key(head(wl)) {
        xa_be_x64_sh_dead_p(iv, n, lbl_pos, kind, dst, call_arity_m, tail(wl), seen, budget)
    } else {
        xa_be_x64_sh_dead_walk(iv, n, lbl_pos, kind, dst, call_arity_m, xa_be_x64_sh_path_body(iv, n, head(wl)), tail(wl), map_put(seen, head(wl), true), budget)
    }
}

/// First instruction index of a path starting at `s`: a path start at a label (already marked covered) begins at the
/// instruction after it.
pub fn xa_be_x64_sh_path_body(iv: Val, n: Val, s: Val) -> Val {
    if ((s < n) && (head(al_vec_ref(iv, s)) == 0)) {
        al_wrap((s + 1))
    } else {
        s
    }
}

/// Forward walk from index `i` proving that location `dst` ('reg GPR id or 'slot rbp offset) is overwritten before any
/// read on every path or the function exits; local branch targets join the worklist `wl`. The shared instruction
/// budget, unknown transfers and missing labels fail closed (nil).
// local
// !unique: seen: !map
fn xa_be_x64_sh_dead_walk(iv: Val, n: Val, lbl_pos: Val, kind: Val, dst: Val, call_arity_m: Val, i: Val, wl: Val, seen: HashMap<Val, Val>, budget: Val) -> Val {
    if ((budget <= 0) || (i >= n)) {
        None
    } else {
        let ins = al_vec_ref(iv, i);
        let op = head(ins);
        let b1 = al_wrap((budget - 1));
        match op {
            0 => {
                if seen.contains_key(i) {
                    xa_be_x64_sh_dead_p(iv, n, lbl_pos, kind, dst, call_arity_m, wl, seen, b1)
                } else {
                    xa_be_x64_sh_dead_walk(iv, n, lbl_pos, kind, dst, call_arity_m, al_wrap((i + 1)), wl, map_put(seen, i, true), b1)
                }
            }
            51 | 191 => {
                xa_be_x64_sh_dead_walk(iv, n, lbl_pos, kind, dst, call_arity_m, al_wrap((i + 1)), wl, seen, b1)
            }
            5 | 6 => {
                let tgt = nth(2, ins);
                let ti = lbl_pos.get(tgt);
                if (!ti.is_none()) {
                    xa_be_x64_sh_dead_walk(iv, n, lbl_pos, kind, dst, call_arity_m, al_wrap((i + 1)), cons(ti, wl), seen, b1)
                } else if al_truthy(&(xa_be_x64_peep_local_lbl_p(tgt))) {
                    None
                } else if ((al_eq(kind, sym("slot")) || al_eq(kind, sym("groot"))) && (!(tgt == "rt_sb_stack_err"))) {
                    None
                } else if al_truthy(&(xa_be_x64_sh_exit_ok_p(kind, dst, (if (tgt == "rt_sb_stack_err") { 13360 } else { 65535 })))) {
                    xa_be_x64_sh_dead_walk(iv, n, lbl_pos, kind, dst, call_arity_m, al_wrap((i + 1)), wl, seen, b1)
                } else {
                    None
                }
            }
            7 | 8 => {
                let tgt = nth(1, ins);
                let ti = lbl_pos.get(tgt);
                if (!ti.is_none()) {
                    xa_be_x64_sh_dead_p(iv, n, lbl_pos, kind, dst, call_arity_m, cons(ti, wl), seen, b1)
                } else if al_truthy(&(xa_be_x64_peep_local_lbl_p(tgt))) {
                    None
                } else if al_truthy(&(xa_be_x64_sh_exit_ok_p(kind, dst, (49160 | xa_be_x64_lv_call_use_mask(tgt, call_arity_m))))) {
                    xa_be_x64_sh_dead_p(iv, n, lbl_pos, kind, dst, call_arity_m, wl, seen, b1)
                } else {
                    None
                }
            }
            21 => {
                if (al_eq(kind, sym("groot")) || al_truthy(&(xa_be_x64_sh_exit_ok_p(kind, dst, 61759)))) {
                    xa_be_x64_sh_dead_p(iv, n, lbl_pos, kind, dst, call_arity_m, wl, seen, b1)
                } else {
                    None
                }
            }
            60 => {
                None
            }
            75 => {
                if al_truthy(&(xa_be_x64_sh_pause_exit_p(iv, i))) {
                    xa_be_x64_sh_dead_p(iv, n, lbl_pos, kind, dst, call_arity_m, wl, seen, b1)
                } else {
                    xa_be_x64_sh_dead_walk(iv, n, lbl_pos, kind, dst, call_arity_m, al_wrap((i + 1)), wl, seen, b1)
                }
            }
            _ => {
                if (al_eq(kind, sym("slot")) || al_eq(kind, sym("groot"))) {
                    let tc = xa_be_x64_sh_slot_touch(ins, dst, al_eq(kind, sym("groot")));
                    if al_eq(tc, sym("use")) {
                        None
                    } else if al_eq(tc, sym("kill")) {
                        xa_be_x64_sh_dead_p(iv, n, lbl_pos, kind, dst, call_arity_m, wl, seen, b1)
                    } else {
                        xa_be_x64_sh_dead_walk(iv, n, lbl_pos, kind, dst, call_arity_m, al_wrap((i + 1)), wl, seen, b1)
                    }
                } else {
                    let bit = al_wrap((1 << (dst & 63)));
                    let u = xa_be_x64_lv_step(ins, 0, None, None, call_arity_m, 61759);
                    let a = xa_be_x64_lv_step(ins, 131071, None, None, call_arity_m, 61759);
                    if (!((u & bit) == 0)) {
                        None
                    } else if ((a & bit) == 0) {
                        xa_be_x64_sh_dead_p(iv, n, lbl_pos, kind, dst, call_arity_m, wl, seen, b1)
                    } else {
                        xa_be_x64_sh_dead_walk(iv, n, lbl_pos, kind, dst, call_arity_m, al_wrap((i + 1)), wl, seen, b1)
                    }
                }
            }
        }
    }
}

/// True when every destination of `moves` is dead at instruction index `start`; slot destinations at or above `gc-lo`
/// (the counted GC-root region) are walked as 'groot.
pub fn xa_be_x64_sh_moves_dead_p(moves: Val, iv: Val, n: Val, lbl_pos: Val, start: Val, call_arity_m: Val, gc_lo: Val) -> Val {
    if moves.is_none() {
        true
    } else {
        let mi = xa_be_x64_sh_mov_info(head(moves));
        let k0 = head(mi);
        let k = (if (al_eq(k0, sym("slot")) && (nth(1, mi) >= gc_lo)) { sym("groot") } else { k0 });
        if al_truthy(&(xa_be_x64_sh_dead_p(iv, n, lbl_pos, k, nth(1, mi), call_arity_m, vec![start], HashMap::new(), 96))) {
            xa_be_x64_sh_moves_dead_p(tail(moves), iv, n, lbl_pos, start, call_arity_m, gc_lo)
        } else {
            None
        }
    }
}

/// Lowest offset of the counted GC-root slot region `[rbp - 8 * (count + 1), rbp - 16]` of a framed function, read from
/// its prologue `push rbp; mov rbp, rsp; push count`; fail-closed (every slot counted) when no such prologue is found or
/// the count header `[rbp - 8]` is ever written.
pub fn xa_be_x64_sh_gc_lo(iv: Val, n: Val) -> Val {
    let pidx = xa_be_x64_sh_find_push(iv, 0, (if (n < 16) { n } else { 16 }));
    if ((pidx < 0) ||
        (al_wrap((pidx + 2)) >= n) ||
        (!(al_truthy(&(xa_be_x64_rtc_ins3_p(al_vec_ref(iv, al_wrap((pidx + 1))), 1, 5, 4))))) ||
        (!(head(al_vec_ref(iv, al_wrap((pidx + 2)))) == 20)) ||
        (!(numberp(nth(1, al_vec_ref(iv, al_wrap((pidx + 2))))))) ||
        (nth(1, al_vec_ref(iv, al_wrap((pidx + 2)))) < 0) ||
        al_truthy(&(xa_be_x64_sh_hdr_written_p(iv, al_wrap((pidx + 3)), n)))) {
        -1000000000
    } else {
        al_wrap((-8 - al_wrap((8 * nth(1, al_vec_ref(iv, al_wrap((pidx + 2))))))))
    }
}

/// Index of the first frame push `push rbp` in `iv` before index `lim`, or -1.
pub fn xa_be_x64_sh_find_push(iv: Val, i: Val, lim: Val) -> Val {
    if (i >= lim) {
        -1
    } else if al_truthy(&(xa_be_x64_gs_push_rbp_p(al_vec_ref(iv, i)))) {
        i
    } else {
        xa_be_x64_sh_find_push(iv, al_wrap((i + 1)), lim)
    }
}

/// True when some instruction from index `i` stores to (any byte of) the count header `[rbp - 8]`.
pub fn xa_be_x64_sh_hdr_written_p(iv: Val, i: Val, n: Val) -> Val {
    if (i >= n) {
        None
    } else if al_truthy(&({
        let ins = al_vec_ref(iv, i);
        match head(ins) {
            3 | 142 | 39 | 136 | 144 | 96 | 115 | 98 | 151 | 107 | 122 | 128 => {
                (if (nth(1, ins) == 5) { xa_be_x64_sh_overlap_p(nth(2, ins), 32, -8) } else { None })
            }
            _ => {
                None
            }
        }
    })) {
        true
    } else {
        xa_be_x64_sh_hdr_written_p(iv, al_wrap((i + 1)), n)
    }
}

/// GPR read mask of a cmp/test flag setter (ops 10/13 read one register, 22/28 two), or -1 for any other op.
pub fn xa_be_x64_sh_flag_src_mask(ins: Val) -> Val {
    match head(ins) {
        10 | 13 => {
            al_wrap((1 << (nth(1, ins) & 63)))
        }
        22 | 28 => {
            (al_wrap((1 << (nth(1, ins) & 63))) | al_wrap((1 << (nth(2, ins) & 63))))
        }
        _ => {
            -1
        }
    }
}

/// Static branch prediction for hoisting: true when the `jcc cc` after flag setter `fs` is predicted taken. Against a
/// constant (`cmp-ri`) or zero (`test r, r`), equality is predicted false (`ne` taken) and signed orderings taken; a
/// tag/bit-mask test is predicted clean (`e` taken, `ne` not); sign/overflow traps are predicted clear. Register
/// pair equality/ordering and unsigned range checks have no prior and are never hoisted.
pub fn xa_be_x64_sh_hot_arm_p(fs: Val, cc: Val) -> Val {
    let op = head(fs);
    let zero_test = ((op == 28) && (nth(1, fs) == nth(2, fs)));
    let mask_test = ((op == 13) || ((op == 28) && (!al_truthy(&(zero_test)))));
    let vs_const = (if (op == 10) { true } else { zero_test });
    let k = xa_be_x64_sh_cc_class(cc);
    if (k == 4) {
        true
    } else if al_truthy(&(mask_test)) {
        (k == 1)
    } else if (!al_truthy(&(vs_const))) {
        None
    } else {
        ((k == 2) || (k == 3))
    }
}

/// Classify a condition-code string by its bytes: 1 `e`, 2 `ne`, 3 signed ordering (`g`/`ge`/`l`/`le`), 4 `ns`/`no`,
/// 0 anything else.
pub fn xa_be_x64_sh_cc_class(cc: Val) -> Val {
    let n = cc.len();
    if (n == 1) {
        let c0 = al_at(cc, 0);
        if (c0 == 101) {
            1
        } else if ((c0 == 103) || (c0 == 108)) {
            3
        } else {
            0
        }
    } else if (n == 2) {
        let c0 = al_at(cc, 0);
        let c1 = al_at(cc, 1);
        if ((c0 == 110) && (c1 == 101)) {
            2
        } else if (((c0 == 103) || (c0 == 108)) && (c1 == 101)) {
            3
        } else if ((c0 == 110) && ((c1 == 115) || (c1 == 111))) {
            4
        } else {
            0
        }
    } else {
        0
    }
}

/// GPR write mask of hoistable `moves`.
pub fn xa_be_x64_sh_moves_wmask(moves: Val, acc: Val) -> Val {
    if moves.is_none() {
        acc
    } else {
        let mi = xa_be_x64_sh_mov_info(head(moves));
        xa_be_x64_sh_moves_wmask(tail(moves), (if al_eq(head(mi), sym("reg")) { (acc | al_wrap((1 << (nth(1, mi) & 63)))) } else { acc }))
    }
}

/// Location keys (GPR ids 0..15 and negative slot offsets) that `moves` read or write, prepended onto `acc`.
pub fn xa_be_x64_sh_locs(moves: Val, acc: Val) -> Val {
    if moves.is_none() {
        acc
    } else {
        let mi = xa_be_x64_sh_mov_info(head(moves));
        let a1 = cons(nth(1, mi), acc);
        xa_be_x64_sh_locs(tail(moves), (if (nth(2, mi)).is_none() { a1 } else { cons(nth(2, mi), a1) }))
    }
}

/// True when any key in `ks` is in `m`.
pub fn xa_be_x64_sh_any_key_p(ks: Val, m: Val) -> Val {
    if ks.is_none() {
        None
    } else if m.contains_key(head(ks)) {
        true
    } else {
        xa_be_x64_sh_any_key_p(tail(ks), m)
    }
}

/// Add every key in `ks` to `m`.
pub fn xa_be_x64_sh_put_keys(ks: Val, m: Val) -> Val {
    if ks.is_none() {
        m
    } else {
        xa_be_x64_sh_put_keys(tail(ks), map_put(m, head(ks), true))
    }
}

/// Map each local label to its instruction index.
// local
// !unique: m: !map
fn xa_be_x64_sh_lbl_pos(iv: Val, i: Val, n: Val, m: HashMap<Val, Val>) -> HashMap<Val, Val> {
    if (i >= n) {
        m
    } else {
        let ins = al_vec_ref(iv, i);
        xa_be_x64_sh_lbl_pos(iv, al_wrap((i + 1)), n, if ((head(ins) == 0) && al_truthy(&(xa_be_x64_peep_local_lbl_p(nth(1, ins))))) {
            map_put(m, nth(1, ins), i)
        } else {
            m
        })
    }
}

/// Map every label defined in `iv` from index `i` onward (both local labels and non-local intra-function labels such as
/// switch `xjta_*` / `xjtd_*` blocks) so CFG walks never mistake an internal target for an external exit.
// local
// !unique: m: !map
fn xa_be_x64_sh_body_lbl_pos(iv: Val, i: Val, n: Val, m: HashMap<Val, Val>) -> HashMap<Val, Val> {
    if (i >= n) {
        m
    } else {
        let ins = al_vec_ref(iv, i);
        xa_be_x64_sh_body_lbl_pos(iv, al_wrap((i + 1)), n, (if (head(ins) == 0) { map_put(m, nth(1, ins), i) } else { m }))
    }
}

/// True when `iv` from index `i` contains `(140 "e" _)` (`sete`), the idiom that can seed fixnum-flag implications.
pub fn xa_be_x64_sh_has_sete_p(iv: Val, i: Val, n: Val) -> Val {
    if (i >= n) {
        None
    } else if al_truthy(&({
        let ins = al_vec_ref(iv, i);
        ((head(ins) == 140) && (nth(1, ins) == "e"))
    })) {
        true
    } else {
        xa_be_x64_sh_has_sete_p(iv, al_wrap((i + 1)), n)
    }
}

/// True when any move in `moves` stores a register into a frame slot (`mov [rbp + off], r`): alien-ir-verify carries
/// fixnum provenance ('fx) through every aligned rbp slot, counted GC root or raw area alike, and a reload restores
/// it, so such a store must stay below the fixnum-proving `test r, 7`.
pub fn xa_be_x64_sh_moves_reg_store_p(moves: Val) -> Val {
    if moves.is_none() {
        None
    } else if al_truthy(&({
        let ins = head(moves);
        ((head(ins) == 3) && (nth(1, ins) == 5))
    })) {
        true
    } else {
        xa_be_x64_sh_moves_reg_store_p(tail(moves))
    }
}

/// True when any move in `moves` copies or stores a register (`mov-rr` / `mov-mr`): only those can read the witness
/// register an implied `test f, f` guard proves, since a slot load or an immediate never reads a register.
pub fn xa_be_x64_sh_moves_read_reg_p(moves: Val) -> Val {
    if moves.is_none() {
        None
    } else if al_truthy(&({
        let op = head(head(moves));
        ((op == 1) || (op == 3))
    })) {
        true
    } else {
        xa_be_x64_sh_moves_read_reg_p(tail(moves))
    }
}

/// True when the straight-line code from index `i` back toward the block start definitely writes register `r` (a
/// plain move, load, lea, cmov or ALU write) or calls out before reaching any `(141 f)` that could complete a `sete`
/// idiom for flag `f`: alien-ir-verify kills an implication `(f . w)` on every write of `f` or `w` and on every call,
/// so with `r` = `f`, or `r` = a would-be witness `w`, no implied proof through it reaches the following `test f, f`.
/// A label, a transfer or `(141 f)` ends the scan with nil (an implication may reach the test).
pub fn xa_be_x64_sh_reg_killed_p(iv: Val, i: Val, r: Val, f: Val) -> Val {
    if (i < 0) {
        None
    } else {
        let ins = al_vec_ref(iv, i);
        let op = head(ins);
        if ((op == 0) || (op == 5) || (op == 6) || (op == 7) || (op == 8) || (op == 21) || (op == 60)) {
            None
        } else if (op == 141) {
            if (nth(1, ins) == f) {
                None
            } else {
                xa_be_x64_sh_reg_killed_p(iv, al_wrap((i - 1)), r, f)
            }
        } else if ((op == 9) || (op == 59)) {
            true
        } else if ((op == 76) && (nth(2, ins) == r)) {
            true
        } else if (((op == 1) ||
                (op == 2) ||
                (op == 4) ||
                (op == 14) ||
                (op == 11) ||
                (op == 12) ||
                (op == 23) ||
                (op == 24) ||
                (op == 25) ||
                (op == 26) ||
                (op == 27) ||
                (op == 31) ||
                (op == 32) ||
                (op == 33) ||
                (op == 34) ||
                (op == 35) ||
                (op == 36) ||
                (op == 37)) &&
            (nth(1, ins) == r)) {
            true
        } else {
            xa_be_x64_sh_reg_killed_p(iv, al_wrap((i - 1)), r, f)
        }
    }
}

/// True when every register a `mov-rr` / `mov-mr` in `moves` reads is killed before the flag test at `fi`
/// (xa-be-x64-sh-reg-killed-p), so none of them can be the witness of an implied proof on flag `f`.
pub fn xa_be_x64_sh_srcs_killed_p(moves: Val, iv: Val, fi: Val, f: Val) -> Val {
    if moves.is_none() {
        true
    } else if al_truthy(&({
        let ins = head(moves);
        let op = head(ins);
        (
            ((op == 1) || (op == 3)) &&
            (!(al_truthy(&(xa_be_x64_sh_reg_killed_p(iv, al_wrap((fi - 1)), (if (op == 1) { nth(2, ins) } else { nth(3, ins) }), f)))))
        )
    })) {
        None
    } else {
        xa_be_x64_sh_srcs_killed_p(tail(moves), iv, fi, f)
    }
}

/// True when inserting `moves` before flag setter `iv[fi]` would split a multi-instruction fixnum guard (`or + test 7`,
/// `mov-rm + test 7`, `and 7 + test/cmp 0`), move a register store above a fixnum-proving `test r, 7`, or move a
/// register copy/store above the `test f, f; jne` of a function holding the `sete` idiom when an implied fixnum proof
/// may reach it through a register the move reads: only the `ne` edge carries one (alien-ir-verify
/// xav-impl-guard-edge; `je` is never a hot arm of `test f, f`), and none survives an in-block write of `f` or of the
/// witness (xa-be-x64-sh-reg-killed-p).
pub fn xa_be_x64_sh_guard_hazard_p(iv: Val, fi: Val, moves: Val, has_sete_p: Val) -> Val {
    let fs = al_vec_ref(iv, fi);
    let op = head(fs);
    let prev = (if (fi > 0) { al_vec_ref(iv, al_wrap((fi - 1))) } else { None });
    let pop = (if prev.is_none() { -1 } else { head(prev) });
    if ((op == 13) && (nth(2, fs) == 7)) {
        if ((pop == 25) && (nth(1, prev) == nth(1, fs))) {
            true
        } else {
            if ((pop == 2) && (nth(1, prev) == nth(1, fs)) && (nth(2, prev) == 5)) {
                true
            } else {
                xa_be_x64_sh_moves_reg_store_p(moves)
            }
        }
    } else if (((op == 28) && (nth(1, fs) == nth(2, fs))) || ((op == 10) && (nth(2, fs) == 0))) {
        if ((pop == 31) && (nth(1, prev) == nth(1, fs)) && (nth(2, prev) == 7)) {
            true
        } else {
            if al_truthy(&(has_sete_p)) {
                if (op == 28) {
                    if (nth(1, al_vec_ref(iv, al_wrap((fi + 1)))) == "ne") {
                        if al_truthy(&(xa_be_x64_sh_moves_read_reg_p(moves))) {
                            (
                                (!(al_truthy(&(xa_be_x64_sh_reg_killed_p(iv, al_wrap((fi - 1)), nth(1, fs), nth(1, fs)))))) &&
                                (!(al_truthy(&(xa_be_x64_sh_srcs_killed_p(moves, iv, fi, nth(1, fs))))))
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
    } else {
        None
    }
}

/// Index of the first local label after the entry label (the end of the straight-line entry prefix), or `n`.
pub fn xa_be_x64_sh_first_lbl(iv: Val, i: Val, n: Val) -> Val {
    if (i >= n) {
        n
    } else if ((head(al_vec_ref(iv, i)) == 0) &&
        al_truthy(&(xa_be_x64_peep_local_lbl_p(nth(1, al_vec_ref(iv, i)))))) {
        i
    } else {
        xa_be_x64_sh_first_lbl(iv, al_wrap((i + 1)), n)
    }
}

/// Collect rewrites `(list flag-idx jcc-idx moves lt)` for every `cmp/test; (5 cc Ls)` past the entry prefix whose
/// stub moves leave the flag setter's inputs intact, preserve fixnum-guard R1 patterns, and are dead on fall-through.
/// A candidate touching a location an earlier accepted candidate touches is skipped, so rewrites stay independent.
pub fn xa_be_x64_sh_collect(iv: Val, i: Val, n: Val, lbl_pos: Val, call_arity_m: Val, safe_min: Val, gc_lo: Val, has_sete_p: Val, touched: Val, acc: Val) -> Val {
    if (i >= n) {
        reverse(acc)
    } else {
        let ins = al_vec_ref(iv, i);
        if ((head(ins) == 5) && al_truthy(&(xa_be_x64_peep_local_lbl_p(nth(2, ins))))) {
            let fs = al_vec_ref(iv, al_wrap((i - 1)));
            let fm = if al_truthy(&(xa_be_x64_sh_hot_arm_p(fs, nth(1, ins)))) {
                xa_be_x64_sh_flag_src_mask(fs)
            } else {
                -1
            };
            let si = (if (fm < 0) { None } else { lbl_pos.get(nth(2, ins)) });
            let sb = (if si.is_none() { None } else { xa_be_x64_sh_stub(iv, al_wrap((si + 1)), n, 0, None) });
            let ks = (if sb.is_none() { None } else { xa_be_x64_sh_locs(head(sb), None) });
            if ((!sb.is_none()) &&
                (!(tail(sb) == nth(2, ins))) &&
                (!lbl_pos.get(tail(sb)).is_none()) &&
                ((fm & xa_be_x64_sh_moves_wmask(head(sb), 0)) == 0) &&
                al_truthy(&(xa_be_x64_sh_moves_safe_p(head(sb), safe_min))) &&
                (!(al_truthy(&(xa_be_x64_sh_guard_hazard_p(iv, al_wrap((i - 1)), head(sb), has_sete_p))))) &&
                (!(al_truthy(&(xa_be_x64_sh_any_key_p(ks, touched))))) &&
                al_truthy(&(xa_be_x64_sh_moves_dead_p(head(sb), iv, n, lbl_pos, al_wrap((i + 1)), call_arity_m, gc_lo)))) {
                xa_be_x64_sh_collect(iv, al_wrap((i + 1)), n, lbl_pos, call_arity_m, safe_min, gc_lo, has_sete_p, xa_be_x64_sh_put_keys(ks, touched), cons(vec![al_wrap((i - 1)), i, head(sb), tail(sb)], acc))
            } else {
                xa_be_x64_sh_collect(iv, al_wrap((i + 1)), n, lbl_pos, call_arity_m, safe_min, gc_lo, has_sete_p, touched, acc)
            }
        } else {
            xa_be_x64_sh_collect(iv, al_wrap((i + 1)), n, lbl_pos, call_arity_m, safe_min, gc_lo, has_sete_p, touched, acc)
        }
    }
}

/// Rebuild the IR inserting each candidate's moves before its flag setter (`ins-m`) and retargeting its branch (`tgt-m`).
pub fn xa_be_x64_sh_apply(iv: Val, i: Val, n: Val, ins_m: Val, tgt_m: Val, acc: Val) -> Val {
    if (i >= n) {
        reverse(acc)
    } else {
        let ins = al_vec_ref(iv, i);
        let pre = ins_m.get(i);
        let acc1 = (if pre.is_none() { acc } else { xa_rev_prepend(pre, acc) });
        let nt = tgt_m.get(i);
        xa_be_x64_sh_apply(iv, al_wrap((i + 1)), n, ins_m, tgt_m, cons((if nt.is_none() { ins } else { vec![5, nth(1, ins), nt] }), acc1))
    }
}

/// Index candidate rewrites as `(cons flag-idx -> moves, jcc-idx -> lt)` maps.
pub fn xa_be_x64_sh_maps(cands: Val, ins_m: Val, tgt_m: Val) -> Val {
    if cands.is_none() {
        cons(ins_m, tgt_m)
    } else {
        let c = head(cands);
        xa_be_x64_sh_maps(tail(cands), map_put(ins_m, nth(0, c), nth(2, c)), map_put(tgt_m, nth(1, c), nth(3, c)))
    }
}

/// True when every slot destination among `moves` lies at or above `safe-min` (slots below it may be aliased).
pub fn xa_be_x64_sh_moves_safe_p(moves: Val, safe_min: Val) -> Val {
    if moves.is_none() {
        true
    } else if al_truthy(&({
        let mi = xa_be_x64_sh_mov_info(head(moves));
        (al_eq(head(mi), sym("slot")) && (nth(1, mi) < safe_min))
    })) {
        None
    } else {
        xa_be_x64_sh_moves_safe_p(tail(moves), safe_min)
    }
}

/// True when the stub starting after a label at `xs` is 1..2 hoistable moves then a jump to a local label.
pub fn xa_be_x64_sh_stub_list_p(xs: Val, k: Val) -> Val {
    if xs.is_none() {
        None
    } else if (head(head(xs)) == 7) {
        (if (k > 0) { xa_be_x64_peep_local_lbl_p(nth(1, head(xs))) } else { None })
    } else if (k >= 2) {
        None
    } else if xa_be_x64_sh_mov_info(head(xs)).is_none() {
        None
    } else {
        xa_be_x64_sh_stub_list_p(tail(xs), al_wrap((k + 1)))
    }
}

/// Branch-site edge-stub hoisting over one function's IR; declined when the frame pointer escapes (`l.fp.get`), when
/// the function exits an arena or installs a catch handler, and for slot stores below `safe-min` (alloca region).
pub fn xa_be_x64_stub_hoist(ir: Val, has_fp_get_p: Val, call_arity_m: Val, safe_min: Val) -> Val {
    if (ir.is_none() || al_truthy(&(has_fp_get_p))) {
        ir
    } else {
        let pf = xa_be_x64_steady_prescan(ir, None, None, None, 0);
        if (((pf & 1) == 1) && ((pf & 4) == 0)) {
            xa_be_x64_stub_hoist_run(ir, call_arity_m, safe_min)
        } else {
            ir
        }
    }
}

/// Stub-hoisting machinery for a function whose prechecks passed: label map, candidate collection, rewrite and
/// join-reload forwarding.
pub fn xa_be_x64_stub_hoist_run(ir: Val, call_arity_m: Val, safe_min: Val) -> Val {
    if ir.is_none() {
        ir
    } else {
        let iv = xa_air_list_to_vec(ir);
        let n = iv.len();
        let body0 = xa_be_x64_gs_skip_lbls(iv, 0, n);
        let lbl_pos = xa_be_x64_sh_body_lbl_pos(iv, body0, n, HashMap::new());
        let start = xa_be_x64_sh_first_lbl(iv, 1, n);
        let cands = if (start >= n) {
            None
        } else {
            xa_be_x64_sh_collect(iv, al_wrap((start + 1)), n, lbl_pos, call_arity_m, safe_min, xa_be_x64_sh_gc_lo(iv, n), xa_be_x64_sh_has_sete_p(iv, body0, n), HashMap::new(), None)
        };
        if cands.is_none() {
            ir
        } else {
            let ms = xa_be_x64_sh_maps(cands, HashMap::new(), HashMap::new());
            xa_be_x64_join_reload_fwd(xa_be_x64_sh_apply(iv, 0, n, head(ms), tail(ms), None))
        }
    }
}

/// The register `r` with `[rbp + off] == r` guaranteed on the edge leaving index `j` (a store at `j`, or a store at
/// `j - 1` followed by a register-only cmp/test at `j`), or nil.
pub fn xa_be_x64_jrf_fact(iv: Val, j: Val, off: Val) -> Val {
    if (j < 0) {
        None
    } else {
        let ins = al_vec_ref(iv, j);
        if ((head(ins) == 3) && (nth(1, ins) == 5) && (nth(2, ins) == off)) {
            nth(3, ins)
        } else if ((xa_be_x64_sh_flag_src_mask(ins) >= 0) && (j > 0)) {
            let p = al_vec_ref(iv, al_wrap((j - 1)));
            if ((head(p) == 3) && (nth(1, p) == 5) && (nth(2, p) == off)) {
                nth(3, p)
            } else {
                None
            }
        } else {
            None
        }
    }
}

/// Collect, per local label, the list of predecessor facts for jumps (`r`, or 'bad), and mark labels whose address
/// escapes (RIP-relative use or data reference) as 'bad.
// local
// !unique: m: !map
fn xa_be_x64_jrf_preds(iv: Val, i: Val, n: Val, lbl_pos: Val, m: HashMap<Val, Val>) -> HashMap<Val, Val> {
    if (i >= n) {
        m
    } else {
        let ins = al_vec_ref(iv, i);
        let op = head(ins);
        let l = (if ((op == 5) || (op == 6) || (op == 15) || (op == 16)) { nth(2, ins) } else { (if ((op == 7) || (op == 8) || (op == 17) || (op == 47)) { nth(1, ins) } else { None }) });
        if (l.is_none() || (!lbl_pos.contains_key(l))) {
            xa_be_x64_jrf_preds(iv, al_wrap((i + 1)), n, lbl_pos, m)
        } else {
            let tgt = lbl_pos.get(l);
            let first = xa_be_x64_gs_skip_lbls(iv, tgt, n);
            let ld = (if (first < n) { al_vec_ref(iv, first) } else { None });
            let off = (if (pairp(ld) && (head(ld) == 2) && (nth(2, ld) == 5)) { nth(3, ld) } else { None });
            let f = (if off.is_none() { sym("bad") } else { (if ((op == 5) || (op == 6) || (op == 7) || (op == 8)) { xa_be_x64_jrf_fact(iv, al_wrap((i - 1)), off) } else { sym("bad") }) });
            let old = m.get(l);
            xa_be_x64_jrf_preds(iv, al_wrap((i + 1)), n, lbl_pos, map_put(m, l, cons((if f.is_none() { sym("bad") } else { f }), (if old.is_none() { None } else { old }))))
        }
    }
}

/// True when every element of `fs` is the register `r`.
pub fn xa_be_x64_jrf_all_p(fs: Val, r: Val) -> Val {
    if fs.is_none() {
        true
    } else if (head(fs) == r) {
        xa_be_x64_jrf_all_p(tail(fs), r)
    } else {
        None
    }
}

/// Rewrite pass: for each label run starting a reload `(2 d 5 off)`, forward the agreed register when the fall-through
/// predecessor (if any) and every jump predecessor store the same register to the slot.
pub fn xa_be_x64_jrf_rw(iv: Val, i: Val, n: Val, pm: Val, acc: Val) -> Val {
    if (i >= n) {
        reverse(acc)
    } else {
        let ins = al_vec_ref(iv, i);
        if ((head(ins) == 2) &&
            (nth(2, ins) == 5) &&
            (i > 0) &&
            (head(al_vec_ref(iv, al_wrap((i - 1)))) == 0)) {
            let ls = xa_be_x64_jrf_run_lbls(iv, al_wrap((i - 1)), None);
            let lstart = al_wrap((i - xa_list_len(ls)));
            let prev = (if (lstart > 0) { al_vec_ref(iv, al_wrap((lstart - 1))) } else { None });
            let falls = (pairp(prev) && (!al_truthy(&(xa_be_x64_jrf_term_p(prev)))));
            let ff = if al_truthy(&(falls)) {
                xa_be_x64_jrf_fact(iv, al_wrap((lstart - 1)), nth(3, ins))
            } else {
                None
            };
            let jf = xa_be_x64_jrf_label_facts(ls, pm, None);
            let r = (if al_eq(jf, sym("bad")) { None } else { (if al_truthy(&(falls)) { ff } else { (if pairp(jf) { head(jf) } else { None }) }) });
            if ((!r.is_none()) &&
                (!(al_eq(jf, sym("bad")))) &&
                al_truthy(&(xa_be_x64_jrf_all_p(jf, r))) &&
                (!(r == 4)) &&
                (!(r == 5)) &&
                (!(r == 11))) {
                xa_be_x64_jrf_rw(iv, al_wrap((i + 1)), n, pm, (if (r == nth(1, ins)) { acc } else { cons(vec![1, nth(1, ins), r], acc) }))
            } else {
                xa_be_x64_jrf_rw(iv, al_wrap((i + 1)), n, pm, cons(ins, acc))
            }
        } else {
            xa_be_x64_jrf_rw(iv, al_wrap((i + 1)), n, pm, cons(ins, acc))
        }
    }
}

/// Labels of the run of consecutive label instructions ending at index `j` (scanning backwards).
pub fn xa_be_x64_jrf_run_lbls(iv: Val, j: Val, acc: Val) -> Val {
    if ((j >= 0) && (head(al_vec_ref(iv, j)) == 0)) {
        xa_be_x64_jrf_run_lbls(iv, al_wrap((j - 1)), cons(nth(1, al_vec_ref(iv, j)), acc))
    } else {
        acc
    }
}

/// True when `ins` never falls through (unconditional jump, return or indirect jump). A `pause` is treated as
/// falling through, which only forgoes forwarding after an unreachable trap tail.
pub fn xa_be_x64_jrf_term_p(ins: Val) -> Val {
    match head(ins) {
        7 | 8 | 21 | 60 => {
            true
        }
        _ => {
            None
        }
    }
}

/// Concatenate the jump-predecessor facts of labels `ls`; 'bad when any label is non-local or has a bad fact.
pub fn xa_be_x64_jrf_label_facts(ls: Val, pm: Val, acc: Val) -> Val {
    if ls.is_none() {
        acc
    } else if (!al_truthy(&(xa_be_x64_peep_local_lbl_p(head(ls))))) {
        sym("bad")
    } else {
        let fs = pm.get(head(ls));
        if al_truthy(&(xa_be_x64_jrf_any_bad_p(fs))) {
            sym("bad")
        } else {
            xa_be_x64_jrf_label_facts(tail(ls), pm, xa_append_fast(fs, acc))
        }
    }
}

/// True when the fact list `fs` contains 'bad.
pub fn xa_be_x64_jrf_any_bad_p(fs: Val) -> Val {
    if fs.is_none() {
        None
    } else if al_eq(head(fs), sym("bad")) {
        true
    } else {
        xa_be_x64_jrf_any_bad_p(tail(fs))
    }
}

/// Join-reload forwarding over a function's IR.
pub fn xa_be_x64_join_reload_fwd(ir: Val) -> Val {
    let iv = xa_air_list_to_vec(ir);
    let n = iv.len();
    let lbl_pos = xa_be_x64_sh_lbl_pos(iv, 0, n, HashMap::new());
    let pm = xa_be_x64_jrf_preds(iv, 0, n, lbl_pos, HashMap::new());
    xa_be_x64_jrf_rw(iv, 0, n, pm, None)
}

/// True when `ins` is the 3-field instruction `(op a b)` over fixnum operands (no generic list equality).
pub fn xa_be_x64_rtc_ins3_p(ins: Val, op: Val, a: Val, b: Val) -> Val {
    ((head(ins) == op) && ((nth(1, ins) == a) && (nth(2, ins) == b)))
}

/// True for the MV-marker clear `mov qword gs:[224], 0`.
pub fn xa_be_x64_rtc_mv_clear_p(ins: Val) -> Val {
    ((head(ins) == 150) && ((nth(1, ins) == 224) && (nth(2, ins) == 0)))
}

/// Return the epilogue instructions starting `xs` (callee-saved restores from rbp slots, `mov rsp, rbp; pop rbp`)
/// when they end in `ret`, as `(cons epi-list rest-after-ret)`, else nil.
pub fn xa_be_x64_rtc_epi(xs: Val, k: Val, acc: Val) -> Val {
    if xs.is_none() {
        None
    } else if ((k < 5) &&
        (head(head(xs)) == 2) &&
        (nth(2, head(xs)) == 5) &&
        (nth(3, head(xs)) < 0) &&
        al_truthy(&({
            let r = nth(1, head(xs));
            ((r == 3) || ((r == 12) || ((r == 13) || ((r == 14) || (r == 15)))))
        }))) {
        xa_be_x64_rtc_epi(tail(xs), al_wrap((k + 1)), cons(head(xs), acc))
    } else if (al_truthy(&(xa_be_x64_rtc_ins3_p(head(xs), 1, 4, 5))) &&
        pairp(tail(xs)) &&
        (head(nth(1, xs)) == 19) &&
        (nth(1, nth(1, xs)) == 5) &&
        pairp(tail(tail(xs))) &&
        (head(nth(2, xs)) == 21)) {
        cons(reverse(cons(vec![19, 5], cons(vec![1, 4, 5], acc))), tail(tail(tail(xs))))
    } else {
        None
    }
}

/// One combined list scan deciding the steady-state peephole passes for a function, returned as a bit mask:
/// 1 a stub-hoisting candidate (a predicted-taken `cmp/test; jcc` targets a hoistable stub), 2 a convertible runtime
/// call-then-return, 4 an arena call or catch-frame push (stub hoisting declined), 8 a frame-address escape (rbp-based
/// `lea`) or catch-frame push (tail-call conversion declined).
pub fn xa_be_x64_steady_prescan(xs: Val, prev: Val, stubs: Val, jccs: Val, flags: Val) -> Val {
    if xs.is_none() {
        if (pairp(jccs) &&
            pairp(stubs) &&
            al_truthy(&(xa_be_x64_sh_any_key_p(jccs, xa_be_x64_sh_put_keys(stubs, HashMap::new()))))) {
            (flags | 1)
        } else {
            flags
        }
    } else {
        let ins = head(xs);
        let op = head(ins);
        if (op == 0) {
            xa_be_x64_steady_prescan(tail(xs), ins, if (al_truthy(&(xa_be_x64_peep_local_lbl_p(nth(1, ins)))) &&
                    al_truthy(&(xa_be_x64_sh_stub_list_p(tail(xs), 0)))) {
                cons(nth(1, ins), stubs)
            } else {
                stubs
            }, jccs, flags)
        } else if (op == 5) {
            xa_be_x64_steady_prescan(tail(xs), ins, stubs, if (pairp(prev) &&
                    (xa_be_x64_sh_flag_src_mask(prev) >= 0) &&
                    al_truthy(&(xa_be_x64_peep_local_lbl_p(nth(2, ins)))) &&
                    al_truthy(&(xa_be_x64_sh_hot_arm_p(prev, nth(1, ins))))) {
                cons(nth(2, ins), jccs)
            } else {
                jccs
            }, flags)
        } else if (op == 9) {
            let tgt = nth(1, ins);
            let f1 = (if ((!stringp(tgt)) || (!(string_find(tgt, "arena", 0) < 0))) { (flags | 4) } else { flags });
            let f2 = if (((f1 & 2) == 0) &&
                    al_truthy(&(xa_be_x64_peep_rt_sv_p(tgt))) &&
                    (!(xa_be_x64_rtc_epi(if (pairp(tail(xs)) && al_truthy(&(xa_be_x64_rtc_mv_clear_p(nth(1, xs))))) {
                        tail(tail(xs))
                    } else {
                        tail(xs)
                    }, 0, None)).is_none())) {
                (f1 | 2)
            } else {
                f1
            };
            xa_be_x64_steady_prescan(tail(xs), ins, stubs, jccs, f2)
        } else if ((op == 71) && (nth(1, ins) == 208)) {
            xa_be_x64_steady_prescan(tail(xs), ins, stubs, jccs, (flags | 12))
        } else if al_truthy(&(xa_be_x64_sh_rbp_escape_p(ins))) {
            xa_be_x64_steady_prescan(tail(xs), ins, stubs, jccs, (flags | 12))
        } else {
            xa_be_x64_steady_prescan(tail(xs), ins, stubs, jccs, flags)
        }
    }
}

/// True when `ins` lets the frame address escape: an rbp-based `lea` (base or SIB index), a register copy of rbp other
/// than the teardown `mov rsp, rbp`, or rbp stored to memory or thread context.
pub fn xa_be_x64_sh_rbp_escape_p(ins: Val) -> Val {
    match head(ins) {
        14 => {
            (nth(2, ins) == 5)
        }
        148 => {
            ((nth(2, ins) == 5) || (nth(3, ins) == 5))
        }
        1 => {
            ((nth(2, ins) == 5) && (!(nth(1, ins) == 4)))
        }
        3 | 39 | 41 | 43 | 45 | 188 | 190 | 72 | 73 | 74 | 76 | 136 | 144 | 145 => {
            (nth(3, ins) == 5)
        }
        17 | 56 | 71 | 79 => {
            (nth(2, ins) == 5)
        }
        _ => {
            None
        }
    }
}

/// Run the steady-state peephole passes a prescan mask selected: stub hoisting (with join-reload forwarding), then
/// the runtime tail-call conversion. Declined wholesale when the frame pointer escapes (`l.fp.get`) and in sandbox or
/// module-less builds.
pub fn xa_be_x64_steady_peep(ir: Val, fr: Val, has_fp_get_p: Val, call_arity_m: Val, safe_min: Val, cmod_out: Val) -> Val {
    if (ir.is_none() ||
        al_truthy(&(has_fp_get_p)) ||
        cmod_out.is_none() ||
        al_truthy(&(xa_cmod_sandbox_p(cmod_out)))) {
        ir
    } else {
        let pf = xa_be_x64_steady_prescan(ir, None, None, None, 0);
        let ir1 = if (((pf & 1) == 1) && ((pf & 4) == 0)) {
            xa_be_x64_stub_hoist_run(ir, call_arity_m, safe_min)
        } else {
            ir
        };
        if (((pf & 2) == 2) &&
            ((pf & 8) == 0) &&
            (!(xa_be_x64_fr_alloca_base(fr) < 0)) &&
            al_truthy(&(xa_be_x64_rt_tailcall_any_p(ir1)))) {
            xa_be_x64_rt_tailcall(ir1, None)
        } else {
            ir1
        }
    }
}

/// True when `xa-be-x64-rt-tailcall` would rewrite some call of `xs` (its first rewrite site is the first position
/// passing the same test), so a list without one is kept as is.
pub fn xa_be_x64_rt_tailcall_any_p(xs: Val) -> Val {
    if xs.is_none() {
        None
    } else if al_truthy(&({
        let ins = head(xs);
        if (head(ins) == 9) {
            if al_truthy(&(xa_be_x64_peep_rt_sv_p(nth(1, ins)))) {
                {
                    let r1 = if (pairp(tail(xs)) && al_truthy(&(xa_be_x64_rtc_mv_clear_p(nth(1, xs))))) {
                        tail(tail(xs))
                    } else {
                        tail(xs)
                    };
                    (!(xa_be_x64_rtc_epi(r1, 0, None)).is_none())
                }
            } else {
                None
            }
        } else {
            None
        }
    })) {
        true
    } else {
        xa_be_x64_rt_tailcall_any_p(tail(xs))
    }
}

/// Rewrite every eligible runtime call-then-return into a tail jump.
pub fn xa_be_x64_rt_tailcall(xs: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else {
        let ins = head(xs);
        if ((head(ins) == 9) && al_truthy(&(xa_be_x64_peep_rt_sv_p(nth(1, ins))))) {
            let r1 = if (pairp(tail(xs)) && al_truthy(&(xa_be_x64_rtc_mv_clear_p(nth(1, xs))))) {
                tail(tail(xs))
            } else {
                tail(xs)
            };
            let ep = xa_be_x64_rtc_epi(r1, 0, None);
            if ep.is_none() {
                xa_be_x64_rt_tailcall(tail(xs), cons(ins, acc))
            } else {
                xa_be_x64_rt_tailcall(tail(ep), cons(vec![7, nth(1, ins)], xa_rev_prepend(head(ep), acc)))
            }
        } else {
            xa_be_x64_rt_tailcall(tail(xs), cons(ins, acc))
        }
    }
}

/// True when `ins` may grow the stack: a call, push, push-imm, `sub rsp`, `add rsp` with a negative or unknown
/// immediate, or any other instruction writing rsp (fail closed).
pub fn xa_be_x64_gs_grow_p(ins: Val) -> Val {
    let op = head(ins);
    match op {
        9 | 59 | 18 | 20 => {
            true
        }
        12 => {
            (nth(1, ins) == 4)
        }
        11 => {
            ((nth(1, ins) == 4) && (!(numberp(nth(2, ins)) && (nth(2, ins) >= 0))))
        }
        72 | 73 => {
            (nth(3, ins) == 4)
        }
        76 | 140 | 145 => {
            (nth(2, ins) == 4)
        }
        1 | 2 | 4 | 14 | 15 | 16 | 19 | 23 | 24 | 25 | 26 | 27 | 29 | 30 | 31 | 32 | 33 | 34 | 35 | 36 | 37 | 38 | 40 | 42 | 44 | 187 | 56 | 57 | 58 | 61 | 62 | 67 | 69 | 70 | 77 | 78 | 189 | 80 | 84 | 93 | 120 | 132 | 135 | 137 | 183 | 138 | 207 | 139 | 141 | 143 | 148 | 163 | 177 => {
            (nth(1, ins) == 4)
        }
        _ => {
            None
        }
    }
}

/// Worklist walk over instruction indices reachable from the entry without crossing a frame push `(18 5)`: true when
/// none of them grows the stack and every transfer is understood (body labels, external error/tail exits, returns).
// local
// !unique: seen: !map
fn xa_be_x64_gs_reach_ok_p(iv: Val, n: Val, lbl_pos: Val, wl: Val, seen: HashMap<Val, Val>, budget: Val) -> Val {
    if wl.is_none() {
        true
    } else if seen.contains_key(head(wl)) {
        xa_be_x64_gs_reach_ok_p(iv, n, lbl_pos, tail(wl), seen, budget)
    } else {
        xa_be_x64_gs_reach_walk(iv, n, lbl_pos, xa_be_x64_sh_path_body(iv, n, head(wl)), tail(wl), map_put(seen, head(wl), true), budget)
    }
}

/// Straight-line part of `xa-be-x64-gs-reach-ok-p` from index `i`; a label already covered ends the path.
// local
// !unique: seen: !map
fn xa_be_x64_gs_reach_walk(iv: Val, n: Val, lbl_pos: Val, i: Val, wl: Val, seen: HashMap<Val, Val>, budget: Val) -> Val {
    if ((budget <= 0) || (i >= n)) {
        None
    } else {
        let ins = al_vec_ref(iv, i);
        let op = head(ins);
        let b1 = al_wrap((budget - 1));
        if (op == 0) {
            if seen.contains_key(i) {
                xa_be_x64_gs_reach_ok_p(iv, n, lbl_pos, wl, seen, b1)
            } else {
                xa_be_x64_gs_reach_walk(iv, n, lbl_pos, al_wrap((i + 1)), wl, map_put(seen, i, true), b1)
            }
        } else if al_truthy(&(xa_be_x64_gs_push_rbp_p(ins))) {
            xa_be_x64_gs_reach_ok_p(iv, n, lbl_pos, wl, seen, b1)
        } else if al_truthy(&(xa_be_x64_gs_grow_p(ins))) {
            None
        } else if ((op == 5) || (op == 6)) {
            let tgt = nth(2, ins);
            let ti = lbl_pos.get(tgt);
            if (!ti.is_none()) {
                xa_be_x64_gs_reach_walk(iv, n, lbl_pos, al_wrap((i + 1)), cons(ti, wl), seen, b1)
            } else if al_truthy(&(xa_be_x64_peep_local_lbl_p(tgt))) {
                None
            } else {
                xa_be_x64_gs_reach_walk(iv, n, lbl_pos, al_wrap((i + 1)), wl, seen, b1)
            }
        } else if ((op == 7) || (op == 8)) {
            let tgt = nth(1, ins);
            let ti = lbl_pos.get(tgt);
            if (!ti.is_none()) {
                xa_be_x64_gs_reach_ok_p(iv, n, lbl_pos, cons(ti, wl), seen, b1)
            } else if al_truthy(&(xa_be_x64_peep_local_lbl_p(tgt))) {
                None
            } else {
                xa_be_x64_gs_reach_ok_p(iv, n, lbl_pos, wl, seen, b1)
            }
        } else if ((op == 21) || ((op == 75) && al_truthy(&(xa_be_x64_sh_pause_exit_p(iv, i))))) {
            xa_be_x64_gs_reach_ok_p(iv, n, lbl_pos, wl, seen, b1)
        } else if (op == 60) {
            None
        } else {
            xa_be_x64_gs_reach_walk(iv, n, lbl_pos, al_wrap((i + 1)), wl, seen, b1)
        }
    }
}

/// Collect the indices of every frame push `(18 5)` in `iv`, requiring each to be followed by `mov rbp, rsp`;
/// returns -1 on a malformed frame push.
pub fn xa_be_x64_gs_pushes(iv: Val, i: Val, n: Val, acc: Val) -> Val {
    if (i >= n) {
        acc
    } else if al_truthy(&(xa_be_x64_gs_push_rbp_p(al_vec_ref(iv, i)))) {
        if ((al_wrap((i + 1)) < n) &&
            al_truthy(&(xa_be_x64_rtc_ins3_p(al_vec_ref(iv, al_wrap((i + 1))), 1, 5, 4)))) {
            xa_be_x64_gs_pushes(iv, al_wrap((i + 1)), n, cons(i, acc))
        } else {
            -1
        }
    } else {
        xa_be_x64_gs_pushes(iv, al_wrap((i + 1)), n, acc)
    }
}

/// True when the flags register is dead at index `i`: every forward path rewrites RFLAGS before a conditional
/// branch, cmov, setcc or carry use reads them (bounded; unknown transfers fail closed).
// local
// !unique: seen: !map
fn xa_be_x64_gs_flags_dead_p(iv: Val, n: Val, lbl_pos: Val, wl: Val, seen: HashMap<Val, Val>, budget: Val) -> Val {
    if wl.is_none() {
        true
    } else if seen.contains_key(head(wl)) {
        xa_be_x64_gs_flags_dead_p(iv, n, lbl_pos, tail(wl), seen, budget)
    } else {
        xa_be_x64_gs_flags_walk(iv, n, lbl_pos, xa_be_x64_sh_path_body(iv, n, head(wl)), tail(wl), map_put(seen, head(wl), true), budget)
    }
}

/// Straight-line part of `xa-be-x64-gs-flags-dead-p` from index `i`; a label already covered ends the path.
// local
// !unique: seen: !map
fn xa_be_x64_gs_flags_walk(iv: Val, n: Val, lbl_pos: Val, i: Val, wl: Val, seen: HashMap<Val, Val>, budget: Val) -> Val {
    if ((budget <= 0) || (i >= n)) {
        None
    } else {
        let ins = al_vec_ref(iv, i);
        let op = head(ins);
        let b1 = al_wrap((budget - 1));
        if (op == 0) {
            if seen.contains_key(i) {
                xa_be_x64_gs_flags_dead_p(iv, n, lbl_pos, wl, seen, b1)
            } else {
                xa_be_x64_gs_flags_walk(iv, n, lbl_pos, al_wrap((i + 1)), wl, map_put(seen, i, true), b1)
            }
        } else if ((op == 51) || (op == 191)) {
            xa_be_x64_gs_flags_walk(iv, n, lbl_pos, al_wrap((i + 1)), wl, seen, b1)
        } else if ((op == 5) || (op == 6) || (op == 60)) {
            None
        } else if ((op == 7) || (op == 8)) {
            let tgt = nth(1, ins);
            let ti = lbl_pos.get(tgt);
            if (!ti.is_none()) {
                xa_be_x64_gs_flags_dead_p(iv, n, lbl_pos, cons(ti, wl), seen, b1)
            } else if al_truthy(&(xa_be_x64_peep_local_lbl_p(tgt))) {
                None
            } else {
                xa_be_x64_gs_flags_dead_p(iv, n, lbl_pos, wl, seen, b1)
            }
        } else if ((op == 21) || ((op == 75) && al_truthy(&(xa_be_x64_sh_pause_exit_p(iv, i))))) {
            xa_be_x64_gs_flags_dead_p(iv, n, lbl_pos, wl, seen, b1)
        } else {
            let u = xa_be_x64_lv_step(ins, 0, None, None, None, 61759);
            let a = xa_be_x64_lv_step(ins, 131071, None, None, None, 61759);
            if (!((u & 65536) == 0)) {
                None
            } else if ((a & 65536) == 0) {
                xa_be_x64_gs_flags_dead_p(iv, n, lbl_pos, wl, seen, b1)
            } else {
                xa_be_x64_gs_flags_walk(iv, n, lbl_pos, al_wrap((i + 1)), wl, seen, b1)
            }
        }
    }
}

/// True when r11 and RFLAGS are dead at every frame-push index in `ps`.
pub fn xa_be_x64_gs_clobber_ok_p(ps: Val, iv: Val, n: Val, lbl_pos: Val) -> Val {
    if ps.is_none() {
        true
    } else {
        let lc = xa_be_x64_gs_local_clobber(iv, head(ps), n, None, None, 24);
        if al_eq(lc, sym("live")) {
            None
        } else if ((!(al_eq(lc, sym("dead")))) &&
            (!(al_truthy(&(xa_be_x64_sh_dead_p(iv, n, lbl_pos, sym("reg"), 11, None, vec![head(ps)], HashMap::new(), 512)))))) {
            None
        } else if ((!(al_eq(lc, sym("dead")))) &&
            (!(al_truthy(&(xa_be_x64_gs_flags_dead_p(iv, n, lbl_pos, vec![head(ps)], HashMap::new(), 512)))))) {
            None
        } else {
            xa_be_x64_gs_clobber_ok_p(tail(ps), iv, n, lbl_pos)
        }
    }
}

/// Straight-line r11/RFLAGS check from frame push index `i`: 'dead once both are written before any read, 'live on a
/// read first, 'unknown at control flow, a label or after `k` instructions (the caller then runs the CFG walks).
pub fn xa_be_x64_gs_local_clobber(iv: Val, i: Val, n: Val, r11_done: Val, fl_done: Val, k: Val) -> Val {
    if ((i >= n) || (k <= 0)) {
        sym("unknown")
    } else {
        let ins = al_vec_ref(iv, i);
        let op = head(ins);
        if al_truthy(&({
            match op {
                0 | 5 | 6 | 7 | 8 | 21 | 51 | 191 | 60 | 75 => {
                    true
                }
                _ => {
                    None
                }
            }
        })) {
            sym("unknown")
        } else {
            let u = xa_be_x64_lv_step(ins, 0, None, None, None, 61759);
            let a = xa_be_x64_lv_step(ins, 131071, None, None, None, 61759);
            if ((!al_truthy(&(r11_done))) && (!((u & 2048) == 0))) {
                sym("live")
            } else if ((!al_truthy(&(fl_done))) && (!((u & 65536) == 0))) {
                sym("live")
            } else {
                let r1 = (if al_truthy(&(r11_done)) { r11_done } else { ((a & 2048) == 0) });
                let f1 = (if al_truthy(&(fl_done)) { fl_done } else { ((a & 65536) == 0) });
                if (al_truthy(&(r1)) && al_truthy(&(f1))) {
                    sym("dead")
                } else {
                    xa_be_x64_gs_local_clobber(iv, al_wrap((i + 1)), n, r1, f1, al_wrap((k - 1)))
                }
            }
        }
    }
}

/// Rebuild `iv` from index `i` (dropping the entry guard at `g0 .. g0 + 2`) with the fast guard before each frame push.
pub fn xa_be_x64_gs_rebuild(iv: Val, i: Val, n: Val, g0: Val, acc: Val) -> Val {
    if (i >= n) {
        reverse(acc)
    } else if ((i >= g0) && (i < al_wrap((g0 + 3)))) {
        xa_be_x64_gs_rebuild(iv, al_wrap((i + 1)), n, g0, acc)
    } else if al_truthy(&(xa_be_x64_gs_push_rbp_p(al_vec_ref(iv, i)))) {
        xa_be_x64_gs_rebuild(iv, al_wrap((i + 1)), n, g0, cons(
            al_vec_ref(iv, i),
            cons(vec![5, "be", "rt_sb_stack_err"], cons(vec![22, 4, 11], cons(vec![70, 11, 504], acc)))
        ))
    } else {
        xa_be_x64_gs_rebuild(iv, al_wrap((i + 1)), n, g0, cons(al_vec_ref(iv, i), acc))
    }
}

/// Cheap list precheck for guard sinking: the entry labels are followed by the fast guard, something other than the
/// frame push comes next, and some frame push exists later.
pub fn xa_be_x64_gs_precheck(xs: Val) -> Val {
    if xs.is_none() {
        None
    } else if (head(head(xs)) == 0) {
        xa_be_x64_gs_precheck(tail(xs))
    } else {
        if pairp(tail(xs)) {
            if pairp(tail(tail(xs))) {
                if pairp(tail(tail(tail(xs)))) {
                    if al_truthy(&(xa_be_x64_gs_fast_guard_p(head(xs), nth(1, xs), nth(2, xs)))) {
                        if (!(al_truthy(&(xa_be_x64_gs_push_rbp_p(nth(3, xs)))))) {
                            xa_be_x64_gs_has_push_p(tail(tail(tail(xs))))
                        } else {
                            None
                        }
                    } else {
                        None
                    }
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

/// True when `xs` contains a frame push `(18 5)`.
pub fn xa_be_x64_gs_has_push_p(xs: Val) -> Val {
    if xs.is_none() {
        None
    } else if al_truthy(&(xa_be_x64_gs_push_rbp_p(head(xs)))) {
        true
    } else {
        xa_be_x64_gs_has_push_p(tail(xs))
    }
}

/// True for a frame push `push rbp` `(18 5)`.
pub fn xa_be_x64_gs_push_rbp_p(ins: Val) -> Val {
    ((head(ins) == 18) && (nth(1, ins) == 5))
}

/// True when `a b c` are the 3-instruction fast stack guard `mov r11, gs:[504]; cmp rsp, r11; jbe rt_sb_stack_err`.
pub fn xa_be_x64_gs_fast_guard_p(a: Val, b: Val, c: Val) -> Val {
    if al_truthy(&(xa_be_x64_rtc_ins3_p(a, 70, 11, 504))) {
        if al_truthy(&(xa_be_x64_rtc_ins3_p(b, 22, 4, 11))) {
            ((head(c) == 5) && ((nth(2, c) == "rt_sb_stack_err") && (nth(1, c) == "be")))
        } else {
            None
        }
    } else {
        None
    }
}

/// Index of the first non-label instruction of `iv` from `i`.
pub fn xa_be_x64_gs_skip_lbls(iv: Val, i: Val, n: Val) -> Val {
    if ((i < n) && (head(al_vec_ref(iv, i)) == 0)) {
        xa_be_x64_gs_skip_lbls(iv, al_wrap((i + 1)), n)
    } else {
        i
    }
}

/// Sink a function's entry fast guard onto its frame pushes when that leaves some path guard-free (outside sandbox
/// builds); otherwise return `ir` unchanged.
pub fn xa_be_x64_guard_sink(ir: Val, cmod: Val) -> Val {
    if (ir.is_none() ||
        cmod.is_none() ||
        al_truthy(&(xa_cmod_sandbox_p(cmod))) ||
        (!al_truthy(&(xa_be_x64_gs_precheck(ir))))) {
        ir
    } else if al_truthy(&(xa_be_x64_gs_traps_only_p(ir))) {
        xa_be_x64_gs_sink_list(ir, None, None)
    } else {
        xa_be_x64_guard_sink_cfg(ir)
    }
}

/// True when every stack-growing instruction of `xs` sits inside a trap frame `push rbp; mov rbp, rsp; call trap;
/// pause` (a frameless function whose only growth is its noreturn trap paths): there r11 and RFLAGS are dead at the
/// frame push (the trap call clobbers both and never returns), so the guard moves without any CFG walk.
pub fn xa_be_x64_gs_traps_only_p(xs: Val) -> Val {
    if xs.is_none() {
        true
    } else if al_truthy(&(xa_be_x64_gs_push_rbp_p(head(xs)))) {
        if al_truthy(&(xa_be_x64_fgs_trap_frame_p(xs))) {
            xa_be_x64_gs_traps_only_p(tail(tail(tail(tail(xs)))))
        } else {
            None
        }
    } else if al_truthy(&(xa_be_x64_gs_grow_p(head(xs)))) {
        None
    } else {
        xa_be_x64_gs_traps_only_p(tail(xs))
    }
}

/// True when `xs` starts with a trap frame `(18 5) (1 5 4) (9 trap) (75)` calling a noreturn runtime trap.
pub fn xa_be_x64_fgs_trap_frame_p(xs: Val) -> Val {
    if pairp(tail(xs)) {
        if al_truthy(&(xa_be_x64_rtc_ins3_p(nth(1, xs), 1, 5, 4))) {
            if pairp(tail(tail(xs))) {
                if (head(nth(2, xs)) == 9) {
                    if al_truthy(&(xa_be_x64_gcd_noreturn_lbl_p(nth(1, nth(2, xs))))) {
                        (pairp(tail(tail(tail(xs)))) && (head(nth(3, xs)) == 75))
                    } else {
                        None
                    }
                } else {
                    None
                }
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

/// Rebuild list `xs` without its entry guard (the first one seen, after the entry labels) and with the fast guard in
/// front of every frame push, onto reversed `acc`.
pub fn xa_be_x64_gs_sink_list(xs: Val, dropped: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else if ((!al_truthy(&(dropped))) && (head(head(xs)) == 70)) {
        xa_be_x64_gs_sink_list(tail(tail(tail(xs))), true, acc)
    } else if al_truthy(&(xa_be_x64_gs_push_rbp_p(head(xs)))) {
        xa_be_x64_gs_sink_list(tail(xs), dropped, cons(
            head(xs),
            cons(vec![5, "be", "rt_sb_stack_err"], cons(vec![22, 4, 11], cons(vec![70, 11, 504], acc)))
        ))
    } else {
        xa_be_x64_gs_sink_list(tail(xs), dropped, cons(head(xs), acc))
    }
}

/// Guard sinking for functions with framed regions: CFG walks prove that no stack growth is reachable before a frame
/// push and that r11 and RFLAGS are dead at every frame push.
pub fn xa_be_x64_guard_sink_cfg(ir: Val) -> Val {
    if ir.is_none() {
        ir
    } else {
        let iv = xa_air_list_to_vec(ir);
        let n = iv.len();
        let g0 = xa_be_x64_gs_skip_lbls(iv, 0, n);
        if (!((al_wrap((g0 + 3)) < n) &&
            al_truthy(&(xa_be_x64_gs_fast_guard_p(al_vec_ref(iv, g0), al_vec_ref(iv, al_wrap((g0 + 1))), al_vec_ref(iv, al_wrap((g0 + 2)))))) &&
            (!(al_truthy(&(xa_be_x64_gs_push_rbp_p(al_vec_ref(iv, al_wrap((g0 + 3)))))))))) {
            ir
        } else {
            let ps = xa_be_x64_gs_pushes(iv, al_wrap((g0 + 3)), n, None);
            if ((!pairp(ps)) || (xa_list_len(ps) > 64)) {
                ir
            } else {
                let lbl_pos = xa_be_x64_sh_body_lbl_pos(iv, al_wrap((g0 + 3)), n, HashMap::new());
                if (al_truthy(&(xa_be_x64_gs_reach_ok_p(iv, n, lbl_pos, vec![al_wrap((g0 + 3))], HashMap::new(), 4096))) &&
                    al_truthy(&(xa_be_x64_gs_clobber_ok_p(ps, iv, n, lbl_pos)))) {
                    xa_be_x64_gs_rebuild(iv, 0, n, g0, None)
                } else {
                    ir
                }
            }
        }
    }
}

/// Counts the `(blk-ref name ...)` operands naming each block anywhere in the worklist of operand trees, so a block
/// reached by any branch, switch arm or handler edge other than the one being examined is never treated as single-entry.
// local
fn xa_be_x64_nzc_refs(stk: Val, m: Val) -> Val {
    if stk.is_none() {
        m
    } else if (!pairp(head(stk))) {
        xa_be_x64_nzc_refs(tail(stk), m)
    } else if (al_eq(head(head(stk)), sym("blk-ref")) && pairp(tail(head(stk)))) {
        let nm = nth(1, head(stk));
        xa_be_x64_nzc_refs(cons(tail(tail(head(stk))), tail(stk)), map_put(m, nm, al_wrap(((if m.contains_key(nm) { m.get(nm) } else { 0 }) + 1))))
    } else {
        xa_be_x64_nzc_refs(cons(head(head(stk)), cons(tail(head(stk)), tail(stk))), m)
    }
}

/// Pushes every instruction's and terminator's args of blocks i..n-1 onto acc, the worklist xa-be-x64-nzc-refs scans.
// local
fn xa_be_x64_nzc_all_forms(blks: Val, i: Val, n: Val, acc: Val) -> Val {
    if (i >= n) {
        acc
    } else {
        let b = xa_air_v_blk_at(blks, i);
        let insts = xa_air_blk_insts(b);
        let tm = xa_air_blk_term(b);
        xa_be_x64_nzc_all_forms(blks, al_wrap((i + 1)), n, xa_be_x64_nzc_insts_forms(insts, 0, xa_air_v_ninsts(insts), (if tm.is_none() { acc } else { cons(xa_air_term_args(tm), acc) })))
    }
}

/// Pushes the operand lists of instructions i..n-1 of one block onto acc.
// local
fn xa_be_x64_nzc_insts_forms(insts: Val, i: Val, n: Val, acc: Val) -> Val {
    if (i >= n) {
        acc
    } else {
        xa_be_x64_nzc_insts_forms(insts, al_wrap((i + 1)), n, cons(xa_air_inst_args(xa_air_v_inst_at(insts, i)), acc))
    }
}

/// Maps every single-destination instruction's SSA name to that instruction (AIR-L defines each name once).
// local
fn xa_be_x64_nzc_defs(blks: Val, i: Val, n: Val, m: Val) -> Val {
    if (i >= n) {
        m
    } else {
        let insts = xa_air_blk_insts(xa_air_v_blk_at(blks, i));
        xa_be_x64_nzc_defs(blks, al_wrap((i + 1)), n, xa_be_x64_nzc_defs_insts(insts, 0, xa_air_v_ninsts(insts), m))
    }
}

/// Adds the single-destination definitions of instructions i..n-1 to m.
// local
fn xa_be_x64_nzc_defs_insts(insts: Val, i: Val, n: Val, m: Val) -> Val {
    if (i >= n) {
        m
    } else {
        let ins = xa_air_v_inst_at(insts, i);
        let ds = xa_air_inst_dsts(ins);
        xa_be_x64_nzc_defs_insts(insts, al_wrap((i + 1)), n, if (pairp(ds) && tail(ds).is_none()) {
            map_put(m, xa_air_v_dst_name(head(ds)), ins)
        } else {
            m
        })
    }
}

/// Splits an `l.ne`/`l.eq` of an i64 variable and an integer immediate (either order) into (var-name . k), else nil.
// local
fn xa_be_x64_nzc_var_imm(args: Val, valtbl: Val) -> Val {
    let a = nth(0, args);
    let b = nth(1, args);
    if (al_eq(xa_air_v_op_tag(a), sym("var")) &&
        al_eq(xa_air_v_op_tag(b), sym("imm-i")) &&
        ((xa_air_v_op_type(a, valtbl)).to_string() == "i64")) {
        cons(xa_air_v_op_arg1(a), xa_air_v_op_arg1(b))
    } else if (al_eq(xa_air_v_op_tag(b), sym("var")) &&
        al_eq(xa_air_v_op_tag(a), sym("imm-i")) &&
        ((xa_air_v_op_type(b, valtbl)).to_string() == "i64")) {
        cons(xa_air_v_op_arg1(b), xa_air_v_op_arg1(a))
    } else {
        None
    }
}

/// True when `v` is `(l.val.bits p)` of a proven fixnum `p` (low 3 bits zero, so `v != 0` iff `(v >> 3) != 0`).
// local
fn xa_be_x64_nzc_fix_bits_p(v: Val, defs: Val, valtbl: Val) -> Val {
    let vd = defs.get(v);
    let vargs = if ((!vd.is_none()) && (xa_air_inst_op(vd).to_string() == "l.val.bits")) {
        xa_air_inst_args(vd)
    } else {
        None
    };
    let p = if (pairp(vargs) && al_eq(xa_air_v_op_tag(head(vargs)), sym("var"))) {
        xa_air_v_op_arg1(head(vargs))
    } else {
        None
    };
    let vt = (if p.is_none() { None } else { valtbl.get(p) });
    let fs = (if pairp(vt) { nth(2, vt) } else { None });
    let pd = (if p.is_none() { None } else { defs.get(p) });
    if (!p.is_none()) {
        al_or(
            xa_air_v_has_fact_p(fs, "fix"),
            || ((!pd.is_none()) && (xa_air_inst_op(pd).to_string() == "l.fix.word"))
        )
    } else {
        None
    }
}

/// True when i64 instruction `ins` computes zero exactly when var v equals k: `v ^ k`, `v - k`, `v + (-k)`,
/// `~v` for k = -1, or `(l.sar v 3)` when `v-fix-p` proves low 3 bits of `v` zero (`k = 0`).
// local
fn xa_be_x64_nzc_diff_p(ins: Val, v: Val, k: Val, v_fix_p: Val) -> Val {
    let op = xa_air_inst_op(ins).to_string();
    let args = xa_air_inst_args(ins);
    let a = nth(0, args);
    let b = nth(1, args);
    let a_v = (al_eq(xa_air_v_op_tag(a), sym("var")) && (xa_air_v_op_arg1(a) == v));
    let b_v = (al_eq(xa_air_v_op_tag(b), sym("var")) && (xa_air_v_op_arg1(b) == v));
    let a_k = (al_eq(xa_air_v_op_tag(a), sym("imm-i")) && (xa_air_v_op_arg1(a) == k));
    let b_k = (al_eq(xa_air_v_op_tag(b), sym("imm-i")) && (xa_air_v_op_arg1(b) == k));
    if (!(xa_air_v_dst_type(head(xa_air_inst_dsts(ins))).to_string() == "i64")) {
        None
    } else if (op == "l.xor") {
        al_or(
            (if al_truthy(&(a_v)) { b_k } else { None }),
            || (if al_truthy(&(b_v)) { a_k } else { None })
        )
    } else if (op == "l.sub") {
        (if al_truthy(&(a_v)) { b_k } else { None })
    } else if (op == "l.add") {
        al_or(
            if al_truthy(&(a_v)) {
                (al_eq(xa_air_v_op_tag(b), sym("imm-i")) && ((xa_air_v_op_arg1(b) + k) == 0))
            } else {
                None
            },
            || if al_truthy(&(b_v)) {
                (al_eq(xa_air_v_op_tag(a), sym("imm-i")) && ((xa_air_v_op_arg1(a) + k) == 0))
            } else {
                None
            }
        )
    } else if (op == "l.not") {
        (if al_truthy(&(a_v)) { (k == -1) } else { None })
    } else if (op == "l.sar") {
        if al_truthy(&(v_fix_p)) {
            if al_truthy(&(a_v)) {
                (al_eq(xa_air_v_op_tag(b), sym("imm-i")) && (xa_air_v_op_arg1(b) == 3))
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

/// Scans the instructions of a single-entry block in which v != k holds, adding to res the destination of each i64
/// `l.ctz` whose operand is v (k = 0) or an earlier value of the block that is zero only when v = k.
// local
fn xa_be_x64_nzc_scan(insts: Val, i: Val, n: Val, v: Val, k: Val, v_fix_p: Val, nzs: Val, res: Val) -> Val {
    if (i >= n) {
        res
    } else {
        let ins = xa_air_v_inst_at(insts, i);
        let ds = xa_air_inst_dsts(ins);
        let d = (if (pairp(ds) && tail(ds).is_none()) { head(ds) } else { None });
        let args = xa_air_inst_args(ins);
        let a = (if pairp(args) { head(args) } else { None });
        if d.is_none() {
            xa_be_x64_nzc_scan(insts, al_wrap((i + 1)), n, v, k, v_fix_p, nzs, res)
        } else if ((xa_air_inst_op(ins).to_string() == "l.ctz") &&
            al_eq(xa_air_v_op_tag(a), sym("var")) &&
            (xa_air_v_dst_type(d).to_string() == "i64") &&
            nzs.contains_key(xa_air_v_op_arg1(a))) {
            xa_be_x64_nzc_scan(insts, al_wrap((i + 1)), n, v, k, v_fix_p, nzs, map_put(res, xa_air_v_dst_name(d), true))
        } else if al_truthy(&(xa_be_x64_nzc_diff_p(ins, v, k, v_fix_p))) {
            xa_be_x64_nzc_scan(insts, al_wrap((i + 1)), n, v, k, v_fix_p, map_put(nzs, xa_air_v_dst_name(d), true), res)
        } else {
            xa_be_x64_nzc_scan(insts, al_wrap((i + 1)), n, v, k, v_fix_p, nzs, res)
        }
    }
}

/// For block i ending in `br c T F` with c = `v != k` (or `v == k`), scans the arm where v != k when that arm is not
/// the entry block, is not the other arm too, and has exactly one incoming reference (this branch).
// local
fn xa_be_x64_nzc_blk(blks: Val, i: Val, defs: Val, refs: Val, valtbl: Val, entry: Val, res: Val) -> Val {
    let tm = xa_air_blk_term(xa_air_v_blk_at(blks, i));
    let targs = (if (!tm.is_none()) { xa_air_term_args(tm) } else { None });
    let c = (if pairp(targs) { head(targs) } else { None });
    let cdef = if ((!tm.is_none()) &&
            (xa_air_term_op(tm).to_string() == "br") &&
            al_eq(xa_air_v_op_tag(c), sym("var")) &&
            defs.contains_key(xa_air_v_op_arg1(c))) {
        defs.get(xa_air_v_op_arg1(c))
    } else {
        None
    };
    let cop = (if cdef.is_none() { "" } else { xa_air_inst_op(cdef).to_string() });
    let vk = if ((cop == "l.ne") || (cop == "l.eq")) {
        xa_be_x64_nzc_var_imm(xa_air_inst_args(cdef), valtbl)
    } else {
        None
    };
    let tn = (if vk.is_none() { None } else { xa_air_v_op_arg1(nth(1, targs)) });
    let fn_ = (if vk.is_none() { None } else { xa_air_v_op_arg1(nth(2, targs)) });
    let sn = (if (cop == "l.ne") { tn } else { fn_ });
    if (vk.is_none() ||
        (!stringp(tn)) ||
        (!stringp(fn_)) ||
        (tn == fn_) ||
        (sn == entry) ||
        (!refs.contains_key(sn)) ||
        (!(refs.get(sn) == 1))) {
        res
    } else {
        xa_be_x64_nzc_target(blks, 0, xa_air_v_nblks(blks), sn, head(vk), tail(vk), (if (tail(vk) == 0) { xa_be_x64_nzc_fix_bits_p(head(vk), defs, valtbl) } else { None }), res)
    }
}

/// Finds block sn and scans it with v != k known (an initial nonzero set {v} when k = 0).
// local
fn xa_be_x64_nzc_target(blks: Val, j: Val, n: Val, sn: Val, v: Val, k: Val, v_fix_p: Val, res: Val) -> Val {
    if (j >= n) {
        res
    } else if (xa_air_blk_name(xa_air_v_blk_at(blks, j)) == sn) {
        let insts = xa_air_blk_insts(xa_air_v_blk_at(blks, j));
        xa_be_x64_nzc_scan(insts, 0, xa_air_v_ninsts(insts), v, k, v_fix_p, (if (k == 0) { map_put(HashMap::new(), v, true) } else { HashMap::new() }), res)
    } else {
        xa_be_x64_nzc_target(blks, al_wrap((j + 1)), n, sn, v, k, v_fix_p, res)
    }
}

/// Applies xa-be-x64-nzc-blk to blocks i..n-1.
// local
fn xa_be_x64_nzc_blks(blks: Val, i: Val, n: Val, defs: Val, refs: Val, valtbl: Val, entry: Val, res: Val) -> Val {
    if (i >= n) {
        res
    } else {
        xa_be_x64_nzc_blks(blks, al_wrap((i + 1)), n, defs, refs, valtbl, entry, xa_be_x64_nzc_blk(blks, i, defs, refs, valtbl, entry, res))
    }
}

/// True when some instruction of blocks i..n-1 is an `l.ctz` (so functions without one skip the analysis).
// local
fn xa_be_x64_nzc_has_ctz_p(blks: Val, i: Val, n: Val) -> Val {
    if (i >= n) {
        None
    } else if al_truthy(&(xa_be_x64_nzc_insts_ctz_p(xa_air_blk_insts(xa_air_v_blk_at(blks, i)), 0, xa_air_v_ninsts(xa_air_blk_insts(xa_air_v_blk_at(blks, i)))))) {
        true
    } else {
        xa_be_x64_nzc_has_ctz_p(blks, al_wrap((i + 1)), n)
    }
}

/// True when one of instructions i..n-1 is an `l.ctz`.
// local
fn xa_be_x64_nzc_insts_ctz_p(insts: Val, i: Val, n: Val) -> Val {
    if (i >= n) {
        None
    } else if ((xa_air_inst_op(xa_air_v_inst_at(insts, i))).to_string() == "l.ctz") {
        true
    } else {
        xa_be_x64_nzc_insts_ctz_p(insts, al_wrap((i + 1)), n)
    }
}

/// Map of the `l.ctz` destinations whose i64 operand is nonzero on every path: the ctz sits in the sole successor
/// reached when a dominating `v != k` branch holds, and its operand is v (k = 0) or a value zero only at v = k.
/// Returns nil for functions without l.ctz. The x86-64 backend then emits a bare tzcnt (op 189).
pub fn xa_be_x64_nz_ctz_map(air_fn: Val) -> Val {
    let blks = xa_air_fn_blocks(air_fn);
    let n = xa_air_v_nblks(blks);
    if ((n == 0) || (!(al_truthy(&(xa_be_x64_nzc_has_ctz_p(blks, 0, n)))))) {
        None
    } else {
        let refs = xa_be_x64_nzc_refs(xa_be_x64_nzc_all_forms(blks, 0, n, None), HashMap::new());
        let defs = xa_be_x64_nzc_defs(blks, 0, n, HashMap::new());
        xa_be_x64_nzc_blks(blks, 0, n, defs, refs, xa_air_fn_valtbl(air_fn), xa_air_blk_name(xa_air_v_blk_at(blks, 0)), HashMap::new())
    }
}

/// True when ctx (slot 14, xa-be-x64-nz-ctz-map) proves the source of the `l.ctz` with destination d0 nonzero.
pub fn xa_be_x64_nz_ctz_p(ctx: Val, d0: Val) -> Val {
    let m = (if (ctx.len() > 14) { al_at(ctx, 14) } else { None });
    ((!m.is_none()) && m.contains_key(xa_air_v_dst_name(d0)))
}

/// MIR ALU opcode (23 add, 24 sub, 25 or, 26 and, 27 xor) of an i64 combine whose one operand is var w (the left
/// one for sub), or 0.
// local
fn xa_be_x64_rmw_op(ins: Val, w: Val) -> Val {
    let op = xa_air_inst_op(ins).to_string();
    let args = xa_air_inst_args(ins);
    let a = nth(0, args);
    let b = nth(1, args);
    let a_w = (al_eq(xa_air_v_op_tag(a), sym("var")) && (xa_air_v_op_arg1(a) == w));
    let b_w = (al_eq(xa_air_v_op_tag(b), sym("var")) && (xa_air_v_op_arg1(b) == w));
    let code = (if (op == "l.add") { 23 } else { (if (op == "l.sub") { 24 } else { (if (op == "l.or") { 25 } else { (if (op == "l.and") { 26 } else { (if (op == "l.xor") { 27 } else { 0 }) }) }) }) });
    if ((code == 0) || (al_truthy(&(a_w)) && al_truthy(&(b_w)))) {
        0
    } else if (code == 24) {
        if al_truthy(&(a_w)) {
            24
        } else {
            0
        }
    } else if (al_truthy(&(a_w)) || al_truthy(&(b_w))) {
        code
    } else {
        0
    }
}

/// True for the AIR-L ops that may sit between the fused load and its combine: register-only and unable to trap,
/// store or call, so delaying the load past them changes nothing.
// local
fn xa_be_x64_rmw_pure_p(ins: Val) -> Val {
    xa_air_rt_in_list_p(
        xa_air_inst_op(ins).to_string(),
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
            "l.not",
            "l.neg",
            "l.ctz",
            "l.clz",
            "l.popcnt",
            "l.eq",
            "l.ne",
            "l.lt",
            "l.le",
            "l.gt",
            "l.ge",
            "l.ult",
            "l.ule",
            "l.ugt",
            "l.uge",
            "l.zext",
            "l.sext",
            "l.trunc"
        ]
    )
}

/// Index of the combine using w within the next `fuel` instructions after i (all pure until then), or -1.
// local
fn xa_be_x64_rmw_find_op(insts: Val, k: Val, n: Val, w: Val, fuel: Val) -> Val {
    if ((k >= n) || (fuel <= 0)) {
        -1
    } else if (xa_be_x64_rmw_op(xa_air_v_inst_at(insts, k), w) > 0) {
        k
    } else if al_truthy(&(xa_be_x64_rmw_pure_p(xa_air_v_inst_at(insts, k)))) {
        xa_be_x64_rmw_find_op(insts, al_wrap((k + 1)), n, w, al_wrap((fuel - 1)))
    } else {
        -1
    }
}

/// GPR of var operand o under the function's allocation, or -1 when it is not a register-resident var.
// local
fn xa_be_x64_rmw_gpr(o: Val, ctx: Val) -> Val {
    if al_eq(xa_air_v_op_tag(o), sym("var")) {
        xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(o), al_at(ctx, 2), al_at(ctx, 3), al_at(ctx, 4)))
    } else {
        -1
    }
}

/// True when `ins` is a plain i64 `l.load`/`l.store` whose first two non-type operands are vars named p and o.
// local
fn xa_be_x64_rmw_mem_p(ins: Val, opname: Val, p: Val, o: Val) -> Val {
    let args = xa_air_inst_args(ins);
    (
        (xa_air_inst_op(ins).to_string() == opname) &&
        (
            al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")) &&
            (
                (xa_air_v_op_arg1(head(args)).to_string() == "i64") &&
                (
                    al_eq(xa_air_v_op_tag(nth(1, args)), sym("var")) &&
                    (
                        al_eq(xa_air_v_op_tag(nth(2, args)), sym("var")) &&
                        (
                            p.is_none() ||
                            ((xa_air_v_op_arg1(nth(1, args)) == p) && (xa_air_v_op_arg1(nth(2, args)) == o))
                        )
                    )
                )
            )
        )
    )
}

/// Records one fusible triple starting at load index i of a block in m: the load and combine are skipped and the
/// store becomes `(op [b+i], x)`. Requires single-use i64 results, the combine directly before the store, the same
/// register-resident base/offset vars on both memory ops, and only pure ops between load and combine.
// local
fn xa_be_x64_rmw_at(insts: Val, i: Val, n: Val, ctx: Val, m: Val) -> Val {
    let ld = xa_air_v_inst_at(insts, i);
    let ds = xa_air_inst_dsts(ld);
    if (!(pairp(ds) &&
        tail(ds).is_none() &&
        (xa_air_v_dst_type(head(ds)).to_string() == "i64") &&
        al_truthy(&(xa_be_x64_rmw_mem_p(ld, "l.load", None, None))))) {
        m
    } else {
        let w = xa_air_v_dst_name(head(ds));
        let args = xa_air_inst_args(ld);
        let p = xa_air_v_op_arg1(nth(1, args));
        let o = xa_air_v_op_arg1(nth(2, args));
        let k = if (xa_be_x64_use_cnt(al_at(ctx, 8), w) == 1) {
            xa_be_x64_rmw_find_op(insts, al_wrap((i + 1)), n, w, 8)
        } else {
            -1
        };
        let a = (if (k >= 0) { xa_air_v_inst_at(insts, k) } else { None });
        let ads = (if a.is_none() { None } else { xa_air_inst_dsts(a) });
        let nw = if (pairp(ads) && tail(ads).is_none() && (xa_air_v_dst_type(head(ads)).to_string() == "i64")) {
            xa_air_v_dst_name(head(ads))
        } else {
            None
        };
        let s = if ((!nw.is_none()) && (al_wrap((k + 1)) < n)) {
            xa_air_v_inst_at(insts, al_wrap((k + 1)))
        } else {
            None
        };
        let sv = (if s.is_none() { None } else { nth(3, xa_air_inst_args(s)) });
        let bg = xa_be_x64_rmw_gpr(nth(1, args), ctx);
        let ig = xa_be_x64_rmw_gpr(nth(2, args), ctx);
        if (!((!s.is_none()) &&
            al_truthy(&(xa_be_x64_rmw_mem_p(s, "l.store", p, o))) &&
            al_eq(xa_air_v_op_tag(sv), sym("var")) &&
            (xa_air_v_op_arg1(sv) == nw) &&
            (xa_be_x64_use_cnt(al_at(ctx, 8), nw) == 1) &&
            (al_truthy(&(xa_be_x64_sib_regs_ok_p(bg, ig))) || al_truthy(&(xa_be_x64_sib_regs_ok_p(ig, bg)))))) {
            m
        } else {
            let aargs = xa_air_inst_args(a);
            let x = if (al_eq(xa_air_v_op_tag(head(aargs)), sym("var")) && (xa_air_v_op_arg1(head(aargs)) == w)) {
                nth(1, aargs)
            } else {
                head(aargs)
            };
            let swap = (!(al_truthy(&(xa_be_x64_sib_regs_ok_p(bg, ig)))));
            if (!(al_eq(xa_air_v_op_tag(x), sym("var")) ||
                (al_eq(xa_air_v_op_tag(x), sym("imm-i")) &&
                    al_truthy(&(xa_be_x64_i32_fits(xa_air_v_op_arg1(x))))))) {
                m
            } else {
                map_put(map_put(map_put(m, concat("s:", w), true), concat("s:", nw), true), concat("r:", nw), vec![
                    (if al_truthy(&(swap)) { ig } else { bg }),
                    (if al_truthy(&(swap)) { bg } else { ig }),
                    x,
                    xa_be_x64_rmw_op(a, w)
                ])
            }
        }
    }
}

/// Scans instructions i..n-1 of one block for fusible read-modify-write triples.
// local
fn xa_be_x64_rmw_insts(insts: Val, i: Val, n: Val, ctx: Val, m: Val) -> Val {
    if (i >= n) {
        m
    } else {
        xa_be_x64_rmw_insts(insts, al_wrap((i + 1)), n, ctx, xa_be_x64_rmw_at(insts, i, n, ctx, m))
    }
}

/// Scans blocks i..n-1.
// local
fn xa_be_x64_rmw_blks(blks: Val, i: Val, n: Val, ctx: Val, m: Val) -> Val {
    if (i >= n) {
        m
    } else {
        let insts = xa_air_blk_insts(xa_air_v_blk_at(blks, i));
        xa_be_x64_rmw_blks(blks, al_wrap((i + 1)), n, ctx, xa_be_x64_rmw_insts(insts, 0, xa_air_v_ninsts(insts), ctx, m))
    }
}

/// Map of the fused read-modify-write triples of a function (keys "s:<load or combine dst>" are skipped,
/// "r:<combine dst>" gives the store's `(base-gpr idx-gpr x-operand alu-op)`), or nil when there is none.
pub fn xa_be_x64_rmw_map(air_fn: Val, ctx: Val) -> Val {
    let blks = xa_air_fn_blocks(air_fn);
    let m = xa_be_x64_rmw_blks(blks, 0, xa_air_v_nblks(blks), ctx, HashMap::new());
    if (m.len() == 0) {
        None
    } else {
        m
    }
}

/// True for the ALU opcodes a read-modify-write (190) may name.
pub fn xa_be_x64_rmw_alu_p(op: Val) -> Val {
    (numberp(op) && ((!f64p(op)) && ((op >= 23) && (op <= 27))))
}

/// The fusion entry of AIR instruction ins (ctx slot 15): 'skip for a fused load or combine, the store's entry for a
/// fused store, else nil.
pub fn xa_be_x64_rmw_entry(ctx: Val, ins: Val) -> Val {
    let m = (if (ctx.len() > 15) { al_at(ctx, 15) } else { None });
    if m.is_none() {
        None
    } else {
        let ds = xa_air_inst_dsts(ins);
        if (pairp(ds) && tail(ds).is_none() && m.contains_key(concat("s:", xa_air_v_dst_name(head(ds))))) {
            sym("skip")
        } else if (ds.is_none() &&
            (xa_air_inst_op(ins).to_string() == "l.store") &&
            pairp(tail(tail(tail(xa_air_inst_args(ins))))) &&
            al_eq(xa_air_v_op_tag(nth(3, xa_air_inst_args(ins))), sym("var"))) {
            m.get(concat("r:", xa_air_v_op_arg1(nth(3, xa_air_inst_args(ins)))))
        } else {
            None
        }
    }
}

/// True when one of instructions i..j-1 (below n) belongs to a fused read-modify-write triple, so no lookahead
/// fusion may consume it (its load or combine is skipped and its store reads the operands' registers).
pub fn xa_be_x64_rmw_near_p(ctx: Val, insts: Val, i: Val, j: Val, n: Val) -> Val {
    if ((i >= j) || (i >= n) || (!(ctx.len() > 15)) || (al_at(ctx, 15)).is_none()) {
        None
    } else if (!(xa_be_x64_rmw_entry(ctx, xa_air_v_inst_at(insts, i))).is_none()) {
        true
    } else {
        xa_be_x64_rmw_near_p(ctx, insts, al_wrap((i + 1)), j, n)
    }
}

/// Emits a fused store `(190 b i x 0 op)`, loading an immediate or spilled combine operand into r11 first.
pub fn xa_be_x64_emit_rmw(e: Val, ctx: Val, st: Val) -> Val {
    let x = nth(2, e);
    let xg = xa_be_x64_rmw_gpr(x, ctx);
    if (xg >= 0) {
        xa_be_x64_emit(vec![190, nth(0, e), nth(1, e), xg, 0, nth(3, e)], st)
    } else {
        let __th_1 = st;
        let __th_2 = xa_be_x64_load_op_gpr(
            x,
            11,
            al_at(ctx, 2),
            al_at(ctx, 3),
            al_at(ctx, 4),
            None,
            al_at(ctx, 1),
            __th_1
        );
        xa_be_x64_emit(vec![190, nth(0, e), nth(1, e), 11, 0, nth(3, e)], __th_2)
    }
}

/// Map each block id to the ids of its distinct CFG predecessors (terminator and `h.catch.enter` successors).
// !unique: acc: !map, -> !map
pub fn xa_be_x64_pred_sets(blks: Val, b: Val, nb: Val, bmap: Val, acc: HashMap<Val, Val>) -> HashMap<Val, Val> {
    if (b >= nb) {
        acc
    } else {
        xa_be_x64_pred_sets(blks, al_wrap((b + 1)), nb, bmap, xa_be_x64_pred_add(b, xa_air_opt_blk_succs(xa_air_v_blk_at(blks, b), bmap), acc))
    }
}

/// Record block `b` as a predecessor of every successor id in `ss`.
// !unique: acc: !map, -> !map
pub fn xa_be_x64_pred_add(b: Val, ss: Val, acc: HashMap<Val, Val>) -> HashMap<Val, Val> {
    if ss.is_none() {
        acc
    } else {
        xa_be_x64_pred_add(b, tail(ss), map_put(acc, head(ss), cons(b, acc.get(head(ss)))))
    }
}

/// Layout align map with fallthrough-only blocks marked `'ft`; skipped when no non-entry block is a loop header.
pub fn xa_be_x64_ft_align_m(ord: Val, blks: Val, bmap: Val, align_m: Val) -> Val {
    let nb = xa_air_v_nblks(blks);
    if ((nb <= 1) || (!(al_truthy(&(xa_be_x64_blks_has_lh_p(blks, 1, nb)))))) {
        align_m
    } else {
        xa_be_x64_ft_align_loop(ord, None, xa_be_x64_pred_sets(blks, 0, nb, bmap, HashMap::new()), align_m)
    }
}

/// Walk the layout order `ord` (previous block id `prev`) marking fallthrough-only blocks with no align record.
pub fn xa_be_x64_ft_align_loop(ord: Val, prev: Val, pc: Val, align_m: Val) -> Val {
    if ord.is_none() {
        align_m
    } else {
        let bid = head(ord);
        let ps = (if pc.contains_key(bid) { pc.get(bid) } else { None });
        let ft = (
            (!prev.is_none()) &&
            (
                pairp(ps) &&
                (
                    tail(ps).is_none() &&
                    ((head(ps) == prev) && (align_m.is_none() || (!align_m.contains_key(bid))))
                )
            )
        );
        xa_be_x64_ft_align_loop(tail(ord), bid, pc, if al_truthy(&(ft)) {
            map_put((if align_m.is_none() { HashMap::new() } else { align_m }), bid, sym("ft"))
        } else {
            align_m
        })
    }
}

/// Emit prologue, entry parameter setup, and lowered hot+cold blocks into one x86-64 IR instruction list with optional
/// `sv-m` and `td`, finishing with stack-guard sinking onto the function's frame pushes.
pub fn xa_be_x64_emit_fn_body_sv_td(air_l_fn: Val, ra_res: Val, loc_map: Val, vmap: Val, fr: Val, fn_lbl_map: Val, data_map: Val, fn_lbl: Val, entry_aliases: Val, noguard_p: Val, blk_lbl_map: Val, bmap: Val, use_cnt_m: Val, bjoin_m: Val, emit_ord: Val, target: Val, clo_self_vids: Val, cmod1: Val, sv_m: Val, td: Val) -> Val {
    let blks = xa_air_fn_blocks(air_l_fn);
    let fscan_fl = (if (fr.len() > 26) { al_at(fr, 26) } else { None });
    let has_sw = if fscan_fl.is_none() {
        head(xa_be_x64_fn_has_jtbl_or_fp_p(blks, 0, xa_air_v_nblks(blks), None, None))
    } else {
        (!((fscan_fl & 8) == 0))
    };
    let has_fp_get = if fscan_fl.is_none() {
        tail(xa_be_x64_fn_has_jtbl_or_fp_p(blks, 0, xa_air_v_nblks(blks), None, None))
    } else {
        (!((fscan_fl & 4) == 0))
    };
    let jbl_res = if al_truthy(&(has_sw)) {
        xa_be_x64_alloc_jtbl_blk_lbls(
            air_l_fn,
            emit_ord,
            bmap,
            bjoin_m,
            vec![
                fn_lbl_map,
                data_map,
                loc_map,
                vmap,
                fr,
                ra_res,
                blk_lbl_map,
                bmap,
                use_cnt_m,
                bjoin_m,
                None,
                None,
                None,
                td
            ],
            cmod1
        )
    } else {
        cons(None, cmod1)
    };
    let jtbl_blk_m = head(jbl_res);
    let cmod2 = tail(jbl_res);
    let layout = xa_air_opt_loop_layout(emit_ord, blks, bmap, None, None);
    let ctx0 = vec![
        fn_lbl_map,
        data_map,
        loc_map,
        vmap,
        fr,
        ra_res,
        blk_lbl_map,
        bmap,
        use_cnt_m,
        bjoin_m,
        xa_be_x64_ft_align_m(head(layout), blks, bmap, tail(layout)),
        xa_be_x64_save_plan_map(xa_air_ra_res_save_plan(ra_res), HashMap::new()),
        jtbl_blk_m,
        td,
        xa_be_x64_nz_ctz_map(air_l_fn),
        None
    ];
    let ctx = vec_set(ctx0, 15, xa_be_x64_rmw_map(air_l_fn, ctx0));
    let st0 = vec![None, None, xa_dws_x64_reset(cmod2)];
    let st1 = xa_be_x64_emit_prologue_opts(fn_lbl, entry_aliases, noguard_p, fr, st0);
    let st2 = xa_be_x64_emit_entry_params(air_l_fn, ra_res, loc_map, vmap, fr, target, clo_self_vids, st1);
    let st3 = xa_be_x64_lower_blks_loop(head(layout), air_l_fn, ctx, st2);
    let dbg_m = xa_dws_x64_map(st3);
    let cold_ir = reverse(nth(1, st3));
    let ir_raw = xa_rev_prepend(nth(0, st3), cold_ir);
    let cold_first = (if cold_ir.is_none() { None } else { head(cold_ir) });
    let cold_set0 = xa_be_x64_cold_lbl_set(head(layout), blks, bjoin_m, blk_lbl_map, None);
    let gcd_cold_m = if (pairp(cold_first) && (head(cold_first) == 0)) {
        map_put((if cold_set0.is_none() { HashMap::new() } else { cold_set0 }), nth(1, cold_first), true)
    } else {
        cold_set0
    };
    let call_ar_m = if (((if fscan_fl.is_none() { 17 } else { fscan_fl }) & 17) == 0) {
        None
    } else {
        xa_be_x64_collect_fn_arities(blks, 0, xa_air_v_nblks(blks), fn_lbl_map, HashMap::new())
    };
    let isr_p = xa_air_v_has_attr_p(xa_air_fn_attrs(air_l_fn), "isr");
    let mv_ret_p = (xa_be_x64_ret_gpr_count(xa_air_fn_rets(air_l_fn), 0) >= 2);
    let ir_peep = if al_truthy(&(isr_p)) {
        ir_raw
    } else {
        xa_be_x64_peephole_sv_ex(
            ir_raw,
            fr,
            has_sw,
            has_fp_get,
            cmod1,
            nth(2, st3),
            cold_first,
            call_ar_m,
            sv_m,
            mv_ret_p
        )
    };
    let ir_rcs = if al_truthy(&(isr_p)) {
        ir_peep
    } else {
        xa_be_x64_remap_callee_saved_ex(ir_peep, fr, clo_self_vids, has_fp_get, call_ar_m, mv_ret_p)
    };
    let ir_gcd = if al_truthy(&(isr_p)) {
        xa_be_x64_trim_frame(ir_rcs, fr)
    } else {
        xa_be_x64_gcd(xa_be_x64_trim_frame(ir_rcs, fr), fr, cmod1, nth(2, st3), gcd_cold_m)
    };
    let ccw_res = if al_truthy(&(isr_p)) {
        cons(ir_gcd, nth(2, st3))
    } else {
        xa_be_x64_cold_call_wrap(
            ir_gcd,
            air_l_fn,
            fr,
            gcd_cold_m,
            clo_self_vids,
            has_sw,
            has_fp_get,
            call_ar_m,
            nth(2, st3)
        )
    };
    let sw_res = if al_truthy(&(isr_p)) {
        ccw_res
    } else {
        xa_be_x64_shrink_wrap_ex(
            head(ccw_res),
            air_l_fn,
            fr,
            fn_lbl,
            noguard_p,
            sv_m,
            use_cnt_m,
            tail(ccw_res)
        )
    };
    let fx_res = xa_be_x64_fix_ext_jcc(head(sw_res), fr, tail(sw_res), (!(al_eq(ir_rcs, ir_peep))));
    let ir_dead = xa_be_x64_drop_dead_blks(head(fx_res), None);
    let ir_clean = if al_truthy(&(isr_p)) {
        ir_dead
    } else {
        xa_be_x64_compact_raw_frame(ir_dead, air_l_fn, fr, noguard_p, has_fp_get)
    };
    xa_dws_x64_finish_fn(
        xa_be_x64_guard_sink(ir_clean, tail(fx_res)),
        dbg_m,
        fn_lbl,
        air_l_fn,
        loc_map,
        vmap,
        fr,
        (!(al_eq(ir_rcs, ir_peep))),
        (!(al_eq(ir_clean, ir_dead))),
        tail(fx_res)
    )
}

/// Emit prologue, entry parameter setup, and lowered hot+cold blocks into one x86-64 IR instruction list with optional `sv-m`.
pub fn xa_be_x64_emit_fn_body_sv(air_l_fn: Val, ra_res: Val, loc_map: Val, vmap: Val, fr: Val, fn_lbl_map: Val, data_map: Val, fn_lbl: Val, entry_aliases: Val, noguard_p: Val, blk_lbl_map: Val, bmap: Val, use_cnt_m: Val, bjoin_m: Val, emit_ord: Val, target: Val, clo_self_vids: Val, cmod1: Val, sv_m: Val) -> Val {
    xa_be_x64_emit_fn_body_sv_td(air_l_fn, ra_res, loc_map, vmap, fr, fn_lbl_map, data_map, fn_lbl, entry_aliases, noguard_p, blk_lbl_map, bmap, use_cnt_m, bjoin_m, emit_ord, target, clo_self_vids, cmod1, sv_m, None)
}

/// Emit prologue, entry parameter setup, and lowered hot+cold blocks into one x86-64 IR instruction list.
pub fn xa_be_x64_emit_fn_body_ex(air_l_fn: Val, ra_res: Val, loc_map: Val, vmap: Val, fr: Val, fn_lbl_map: Val, data_map: Val, fn_lbl: Val, entry_aliases: Val, noguard_p: Val, blk_lbl_map: Val, bmap: Val, use_cnt_m: Val, bjoin_m: Val, emit_ord: Val, target: Val, clo_self_vids: Val, cmod1: Val) -> Val {
    xa_be_x64_emit_fn_body_sv(air_l_fn, ra_res, loc_map, vmap, fr, fn_lbl_map, data_map, fn_lbl, entry_aliases, noguard_p, blk_lbl_map, bmap, use_cnt_m, bjoin_m, emit_ord, target, clo_self_vids, cmod1, None)
}

/// Split a counted frame's IR at the end of its prologue: entry labels, optional stack guard, push rbp,
/// mov rbp, rsp, push-i N-TOT, the saved-root pushes ROOTS, exactly N-TOT - |ROOTS| nil pushes, then an optional
/// sub rsp. Returns (reversed-prefix-with-push-i-of-|ROOTS| raw-sub rest), or nil for any other shape.
pub fn xa_be_x64_gcd_split(xs: Val, n_tot: Val, roots: Val, k: Val, phase: Val, acc: Val) -> Val {
    if xs.is_none() {
        None
    } else {
        let ins = head(xs);
        match phase {
            0 => {
                if (head(ins) == 0) {
                    xa_be_x64_gcd_split(tail(xs), n_tot, roots, k, 0, cons(ins, acc))
                } else if (ins == vec![70, 11, 504]) {
                    xa_be_x64_gcd_split(tail(xs), n_tot, roots, k, 0, cons(ins, acc))
                } else if (ins == vec![22, 4, 11]) {
                    xa_be_x64_gcd_split(tail(xs), n_tot, roots, k, 0, cons(ins, acc))
                } else if (ins == vec![5, "be", "rt_sb_stack_err"]) {
                    xa_be_x64_gcd_split(tail(xs), n_tot, roots, k, 0, cons(ins, acc))
                } else if (ins == vec![18, 5]) {
                    xa_be_x64_gcd_split(tail(xs), n_tot, roots, k, 1, cons(ins, acc))
                } else {
                    None
                }
            }
            1 => {
                if (ins == vec![1, 5, 4]) {
                    xa_be_x64_gcd_split(tail(xs), n_tot, roots, k, 2, cons(ins, acc))
                } else {
                    None
                }
            }
            2 => {
                if (ins == vec![20, n_tot]) {
                    xa_be_x64_gcd_split(tail(xs), n_tot, roots, k, 3, cons(vec![20, k], acc))
                } else {
                    None
                }
            }
            3 => {
                if (!roots.is_none()) {
                    if (ins == vec![18, xa_be_x64_gpr_id(head(roots))]) {
                        xa_be_x64_gcd_split(tail(xs), n_tot, tail(roots), k, 3, cons(ins, acc))
                    } else {
                        None
                    }
                } else {
                    xa_be_x64_gcd_skip_nils(xs, al_wrap((n_tot - k)), acc)
                }
            }
            _ => {
                None
            }
        }
    }
}

/// Drop exactly n nil pushes (push-i 7) and an optional following sub rsp (see xa-be-x64-gcd-split).
pub fn xa_be_x64_gcd_skip_nils(xs: Val, n: Val, acc: Val) -> Val {
    if (n > 0) {
        if ((!xs.is_none()) && (head(xs) == vec![20, 7])) {
            xa_be_x64_gcd_skip_nils(tail(xs), al_wrap((n - 1)), acc)
        } else {
            None
        }
    } else if ((!xs.is_none()) &&
        (head(head(xs)) == 12) &&
        (nth(1, head(xs)) == 4) &&
        numberp(nth(2, head(xs)))) {
        vec![acc, nth(2, head(xs)), tail(xs)]
    } else {
        vec![acc, 0, xs]
    }
}

/// True when `lbl` is a machine-checked fatal runtime trap emitted by `xa-be-x64-emit-trap-call*` or fuel tick
/// that never returns to the instruction after `call` (so the trailing `pause` is an unreachable exit for `xa-gcd-run`).
pub fn xa_be_x64_gcd_noreturn_lbl_p(lbl: Val) -> Val {
    (
        stringp(lbl) &&
        (
            (
                (lbl.len() > 7) &&
                ((&lbl[0..7] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "rt_err_")
            ) ||
            (
                (lbl == "rt_prim_oob") ||
                (
                    (lbl == "rt_prim_oob_val") ||
                    (
                        (lbl == "rt_div_zero") ||
                        (
                            (lbl == "rt_sb_cap_err") ||
                            (
                                (lbl == "rt_sb_stack_err") ||
                                (
                                    (lbl == "rt_sandbox_fuel_err") ||
                                    ((lbl == "rt_gc_oom") || ((lbl == "rt_fatal_str") || (lbl == "rt_b_error")))
                                )
                            )
                        )
                    )
                )
            )
        )
    )
}

/// Produce a 1-to-1 same-index shadow instruction list for `xa-gcd-run` where any `(75)` (`pause`) immediately after
/// a fatal trap call becomes `(46 0)` (an unreachable exit event in `xa-gcd-fwd`), preventing GC-slot liveness from
/// bleeding backward from unrelated cold blocks through `pause` to function entry.
pub fn xa_be_x64_gcd_mark_traps(xs: Val, prev_trap_p: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else {
        let ins = head(xs);
        let op = head(ins);
        if (al_truthy(&(prev_trap_p)) && (op == 75)) {
            xa_be_x64_gcd_mark_traps(tail(xs), None, cons(vec![46, 0], acc))
        } else {
            xa_be_x64_gcd_mark_traps(tail(xs), (if (op == 9) { xa_be_x64_gcd_noreturn_lbl_p(nth(1, ins)) } else { None }), cons(ins, acc))
        }
    }
}

/// True when any planned dynamic GC count store falls inside hot code (`idx < cold-idx`).
pub fn xa_be_x64_gcd_has_hot_plan_p(plan: Val, cold_idx: Val) -> Val {
    if plan.is_none() {
        None
    } else if (head(head(plan)) < cold_idx) {
        true
    } else {
        xa_be_x64_gcd_has_hot_plan_p(tail(plan), cold_idx)
    }
}

/// Split the hot prefix `0 .. cold-idx - 1` into basic blocks `(vec bid max-plan succs ft-p has-ind)`
/// and `lbl -> bid` map, recording the largest planned GC count store inside each hot block.
pub fn xa_be_x64_gcd_hot_blks(xs: Val, i: Val, cold_idx: Val, plan: Val, bid: Val, cur_mp: Val, cur_succ: Val, cur_ind: Val, has_ins: Val, lbl_m: Val, acc: Val) -> Val {
    if (xs.is_none() || (i >= cold_idx)) {
        let acc1 = if al_truthy(&(has_ins)) {
            cons(vec![bid, cur_mp, cur_succ, None, cur_ind], acc)
        } else {
            acc
        };
        cons(xa_air_list_to_vec(reverse(acc1)), lbl_m)
    } else {
        let ins = head(xs);
        let op = head(ins);
        let p_hit = (pairp(plan) && (head(head(plan)) == i));
        let mp1 = (if al_truthy(&(p_hit)) { xa_be_x64_max2(cur_mp, nth(2, head(plan))) } else { cur_mp });
        let plan1 = (if al_truthy(&(p_hit)) { tail(plan) } else { plan });
        if (op == 0) {
            if (!al_truthy(&(has_ins))) {
                xa_be_x64_gcd_hot_blks(tail(xs), al_wrap((i + 1)), cold_idx, plan1, bid, mp1, cur_succ, cur_ind, None, map_put(lbl_m, nth(1, ins), bid), acc)
            } else {
                let nbid = al_wrap((bid + 1));
                xa_be_x64_gcd_hot_blks(tail(xs), al_wrap((i + 1)), cold_idx, plan1, nbid, 0, None, None, None, map_put(lbl_m, nth(1, ins), nbid), cons(vec![bid, cur_mp, cur_succ, true, cur_ind], acc))
            }
        } else if ((op == 5) || (op == 6)) {
            xa_be_x64_gcd_hot_blks(tail(xs), al_wrap((i + 1)), cold_idx, plan1, bid, mp1, cons(nth(2, ins), cur_succ), cur_ind, true, lbl_m, acc)
        } else if ((op == 7) || (op == 8)) {
            xa_be_x64_gcd_hot_blks(tail(xs), al_wrap((i + 1)), cold_idx, plan1, al_wrap((bid + 1)), 0, None, None, None, lbl_m, cons(vec![bid, mp1, cons(nth(1, ins), cur_succ), None, cur_ind], acc))
        } else if ((op == 21) || (op == 46)) {
            xa_be_x64_gcd_hot_blks(tail(xs), al_wrap((i + 1)), cold_idx, plan1, al_wrap((bid + 1)), 0, None, None, None, lbl_m, cons(vec![bid, mp1, cur_succ, None, cur_ind], acc))
        } else if (op == 60) {
            xa_be_x64_gcd_hot_blks(tail(xs), al_wrap((i + 1)), cold_idx, plan1, al_wrap((bid + 1)), 0, None, None, None, lbl_m, cons(vec![bid, mp1, cur_succ, None, true], acc))
        } else {
            xa_be_x64_gcd_hot_blks(tail(xs), al_wrap((i + 1)), cold_idx, plan1, bid, mp1, cur_succ, cur_ind, true, lbl_m, acc)
        }
    }
}

/// Return true if any label in `succs` resolves in `lbl-m` to a hot block id `<= bid` (a hot back-edge).
pub fn xa_be_x64_gcd_has_back_p(succs: Val, bid: Val, lbl_m: Val) -> Val {
    if succs.is_none() {
        None
    } else if al_truthy(&({
        let tbid = lbl_m.get(head(succs));
        ((!tbid.is_none()) && (tbid <= bid))
    })) {
        true
    } else {
        xa_be_x64_gcd_has_back_p(tail(succs), bid, lbl_m)
    }
}

/// Seed `in-loop` with every hot block containing a direct hot back-edge (`tbid <= bid`).
pub fn xa_be_x64_gcd_seed_back(blks: Val, i: Val, nb: Val, lbl_m: Val, m: Val) -> Val {
    if (i >= nb) {
        m
    } else {
        let b = al_vec_ref(blks, i);
        xa_be_x64_gcd_seed_back(blks, al_wrap((i + 1)), nb, lbl_m, if al_truthy(&(xa_be_x64_gcd_has_back_p(al_at(b, 2), i, lbl_m))) {
            map_put(m, i, true)
        } else {
            m
        })
    }
}

/// Return true if any label in `succs` targets a block marked in `in-loop`.
pub fn xa_be_x64_gcd_succ_in_loop_p(succs: Val, lbl_m: Val, in_loop: Val) -> Val {
    if succs.is_none() {
        None
    } else if al_truthy(&({
        let tbid = lbl_m.get(head(succs));
        ((!tbid.is_none()) && in_loop.contains_key(tbid))
    })) {
        true
    } else {
        xa_be_x64_gcd_succ_in_loop_p(tail(succs), lbl_m, in_loop)
    }
}

/// One backward sweep marking every hot block that can reach a hot back-edge (excluding indirect jump-table
/// dispatch targets whose arms exit without looping).
pub fn xa_be_x64_gcd_loop_sweep(blks: Val, i: Val, nb: Val, lbl_m: Val, in_loop: Val, chg: Val) -> Val {
    if (i < 0) {
        cons(in_loop, chg)
    } else if in_loop.contains_key(i) {
        xa_be_x64_gcd_loop_sweep(blks, al_wrap((i - 1)), nb, lbl_m, in_loop, chg)
    } else {
        let b = al_vec_ref(blks, i);
        let reach = al_or(
            if al_truthy(&(al_at(b, 3))) {
                ((al_wrap((i + 1)) < nb) && in_loop.contains_key(al_wrap((i + 1))))
            } else {
                None
            },
            || xa_be_x64_gcd_succ_in_loop_p(al_at(b, 2), lbl_m, in_loop)
        );
        if al_truthy(&(reach)) {
            xa_be_x64_gcd_loop_sweep(blks, al_wrap((i - 1)), nb, lbl_m, map_put(in_loop, i, true), true)
        } else {
            xa_be_x64_gcd_loop_sweep(blks, al_wrap((i - 1)), nb, lbl_m, in_loop, chg)
        }
    }
}

/// Iterate backward hot-loop reachability to a fixed point (capped at 24 sweeps; returns nil on non-convergence).
pub fn xa_be_x64_gcd_loop_fix(blks: Val, nb: Val, lbl_m: Val, in_loop: Val, iter: Val) -> Val {
    if (iter >= 24) {
        None
    } else {
        let r = xa_be_x64_gcd_loop_sweep(blks, al_wrap((nb - 1)), nb, lbl_m, in_loop, None);
        if al_truthy(&(tail(r))) {
            xa_be_x64_gcd_loop_fix(blks, nb, lbl_m, head(r), al_wrap((iter + 1)))
        } else {
            head(r)
        }
    }
}

/// Raise floor `fl` to cover every planned GC count store that sits in a block reaching a hot loop back-edge.
pub fn xa_be_x64_gcd_max_loop_plan(blks: Val, i: Val, nb: Val, in_loop: Val, fl: Val) -> Val {
    if (i >= nb) {
        fl
    } else {
        let b = al_vec_ref(blks, i);
        let mp = al_at(b, 1);
        xa_be_x64_gcd_max_loop_plan(blks, al_wrap((i + 1)), nb, in_loop, (if ((mp > fl) && in_loop.contains_key(i)) { mp } else { fl }))
    }
}

/// Compute a loop-safe prologue GC count floor so hot loops never execute per-iteration `[rbp-8]` count stores.
pub fn xa_be_x64_gcd_safe_floor(body_gcd: Val, cold_idx: Val, plan: Val, fl: Val, n_tot: Val) -> Val {
    if (!(al_truthy(&(xa_be_x64_gcd_has_hot_plan_p(plan, cold_idx))))) {
        fl
    } else {
        let hb = xa_be_x64_gcd_hot_blks(body_gcd, 0, cold_idx, plan, 0, 0, None, None, None, HashMap::new(), None);
        let blks = head(hb);
        let lbl_m = tail(hb);
        let nb = blks.len();
        let seed = xa_be_x64_gcd_seed_back(blks, 0, nb, lbl_m, HashMap::new());
        if (seed.len() == 0) {
            fl
        } else {
            let in_loop = xa_be_x64_gcd_loop_fix(blks, nb, lbl_m, seed, 0);
            if in_loop.is_none() {
                n_tot
            } else {
                xa_be_x64_gcd_max_loop_plan(blks, 0, nb, in_loop, fl)
            }
        }
    }
}

/// Filter a dynamic GC count plan for a raised prologue floor `fl2`, dropping entries already covered by `fl2`
/// and clearing fill bits for slots `< fl2` already nil-filled in the prologue.
pub fn xa_be_x64_gcd_filter_plan(plan: Val, fl2: Val, clear_m: Val, acc: Val) -> Val {
    if plan.is_none() {
        reverse(acc)
    } else {
        let p = head(plan);
        let cnt = nth(2, p);
        if (cnt <= fl2) {
            xa_be_x64_gcd_filter_plan(tail(plan), fl2, clear_m, acc)
        } else {
            xa_be_x64_gcd_filter_plan(tail(plan), fl2, clear_m, cons(vec![nth(0, p), (nth(1, p) & clear_m), cnt], acc))
        }
    }
}

/// Running GC slot counts for a counted -O2 frame (see xa-gcd-run): the prologue pushes the saved-root count instead
/// of n-tot and reserves the remaining GC slots without nil-filling them; count stores and nil fills precede the
/// safepoints that need them. Returns IR unchanged when the prologue has another shape or the pass declines.
pub fn xa_be_x64_gcd(ir: Val, fr: Val, cmod_in: Val, cmod_out: Val, cold_first: Val) -> Val {
    if ((!al_truthy(&(xa_be_x64_fr_counted_p(fr)))) ||
        al_truthy(&(xa_be_x64_fr_frameless_p(fr))) ||
        (!al_truthy(&(xa_cmod_o2_p(cmod_out))))) {
        ir
    } else {
        let n_tot = xa_be_x64_fr_n_tot(fr);
        let roots = xa_be_x64_fr_saved_roots(fr);
        let k = xa_list_len(roots);
        let sp = (if (k < n_tot) { xa_be_x64_gcd_split(ir, n_tot, roots, k, 0, None) } else { None });
        let body_gcd = (if sp.is_none() { None } else { xa_be_x64_gcd_mark_traps(nth(2, sp), None, None) });
        let cold_idx = (if sp.is_none() { 1073741824 } else { xa_be_x64_gcd_cold_idx(nth(2, sp), cold_first, 0) });
        let dyn_ = if sp.is_none() {
            None
        } else {
            xa_gcd_run_ex(
                vec![body_gcd],
                n_tot,
                k,
                xa_cmod_xcmdata(cmod_out),
                xa_cmod_xcmdata(cmod_in),
                HashMap::new(),
                cold_idx
            )
        };
        if dyn_.is_none() {
            ir
        } else {
            let fl0 = nth(2, dyn_);
            let plan0 = nth(1, dyn_);
            let ekill = nth(3, dyn_);
            let fl = xa_be_x64_gcd_safe_floor(body_gcd, cold_idx, plan0, fl0, n_tot);
            let init0 = head(dyn_);
            let initm = if (fl == fl0) {
                init0
            } else {
                (((xa_gcd_lowmask(fl) & (ekill ^ -1)) | init0) & (xa_gcd_lowmask(k) ^ -1))
            };
            let fullm = (xa_gcd_lowmask(n_tot) & (xa_gcd_lowmask(k) ^ -1));
            if ((fl >= n_tot) && (initm == fullm)) {
                ir
            } else {
                let plan = (if (fl >= n_tot) { None } else { (if (fl == fl0) { plan0 } else { xa_be_x64_gcd_filter_plan(plan0, fl, (xa_gcd_lowmask(fl) ^ -1), None) }) });
                let sub = al_wrap((al_wrap((8 * al_wrap((n_tot - k)))) + nth(1, sp)));
                let pre = xa_be_x64_gcd_set_count(nth(0, sp), k, fl, None);
                let acc = (if (sub > 0) { cons(vec![12, 4, sub], pre) } else { pre });
                reverse(xa_gcd_rewrite(nth(2, sp), None, 0, plan, xa_gcd_emit_fills(initm, 0, acc)))
            }
        }
    }
}

/// Index in XS of the first label instruction matching COLD-SPEC (a single `(0 lbl)` instruction or a map of cold
/// label names -> t) that starts the out-of-line cold code, or a huge index when absent.
pub fn xa_be_x64_gcd_cold_idx(xs: Val, cold_spec: Val, i: Val) -> Val {
    if (xs.is_none() || cold_spec.is_none()) {
        1073741824
    } else if pairp(cold_spec) {
        if (!(al_eq(head(cold_spec), 0))) {
            1073741824
        } else if (al_eq(head(head(xs)), 0) && (head(xs) == cold_spec)) {
            i
        } else {
            xa_be_x64_gcd_cold_idx(tail(xs), cold_spec, al_wrap((i + 1)))
        }
    } else if (cold_spec.len() == 0) {
        1073741824
    } else if (al_eq(head(head(xs)), 0) && cold_spec.contains_key(nth(1, head(xs)))) {
        i
    } else {
        xa_be_x64_gcd_cold_idx(tail(xs), cold_spec, al_wrap((i + 1)))
    }
}

/// Replace the prologue header push-i of the split prefix (a reversed list holding exactly one (20 k)) by the count
/// xa-gcd-run chose (k in running mode, the largest needed count in static mode).
pub fn xa_be_x64_gcd_set_count(xs: Val, k: Val, c: Val, acc: Val) -> Val {
    if (k == c) {
        xs
    } else if xs.is_none() {
        reverse(acc)
    } else if (head(xs) == vec![20, k]) {
        xa_rev_prepend(acc, cons(vec![20, c], tail(xs)))
    } else {
        xa_be_x64_gcd_set_count(tail(xs), k, c, cons(head(xs), acc))
    }
}

/// Emit a function body via `xa-be-x64-emit-fn-body-ex` with boolean-join jump threading disabled.
pub fn xa_be_x64_emit_fn_body(air_l_fn: Val, ra_res: Val, loc_map: Val, vmap: Val, fr: Val, fn_lbl_map: Val, data_map: Val, fn_lbl: Val, entry_aliases: Val, noguard_p: Val, blk_lbl_map: Val, bmap: Val, use_cnt_m: Val, emit_ord: Val, target: Val, clo_self_vids: Val, cmod1: Val) -> Val {
    xa_be_x64_emit_fn_body_ex(air_l_fn, ra_res, loc_map, vmap, fr, fn_lbl_map, data_map, fn_lbl, entry_aliases, noguard_p, blk_lbl_map, bmap, use_cnt_m, None, emit_ord, target, clo_self_vids, cmod1)
}

/// Scan one AIR-L function's block terminators for single-value return eligibility, returning `(cons ok-p tail-dep-lbls)`.
pub fn xa_be_x64_sv_scan_blks(blks: Val, i: Val, n: Val, fn_lbl_map: Val, deps: Val) -> Val {
    if (i >= n) {
        cons(true, deps)
    } else {
        let blk = xa_air_v_blk_at(blks, i);
        let tm = xa_air_blk_term(blk);
        if tm.is_none() {
            xa_be_x64_sv_scan_blks(blks, al_wrap((i + 1)), n, fn_lbl_map, deps)
        } else {
            let top0 = xa_air_term_op(tm);
            let top = (if stringp(top0) { top0 } else { (if symbolp(top0) { symbol_to_string(top0) } else { top0.to_string() }) });
            let targs = xa_air_term_args(tm);
            if (top == "ret") {
                if (xa_list_len(targs) > 1) {
                    cons(None, None)
                } else {
                    xa_be_x64_sv_scan_blks(blks, al_wrap((i + 1)), n, fn_lbl_map, deps)
                }
            } else if ((top == "tailcall") || (top == "tailcall.u")) {
                let flbl = xa_be_x64_fn_lbl(xa_air_v_callee_name(targs), fn_lbl_map);
                xa_be_x64_sv_scan_blks(blks, al_wrap((i + 1)), n, fn_lbl_map, cons(flbl, deps))
            } else if (top == "tailcall.rt") {
                let rnm = xa_air_v_callee_name(targs);
                if al_truthy(&(xa_be_x64_peep_rt_sv_p(rnm))) {
                    xa_be_x64_sv_scan_blks(blks, al_wrap((i + 1)), n, fn_lbl_map, deps)
                } else {
                    cons(None, None)
                }
            } else if ((top == "tailcall.clo") || (top == "h.catch-ret")) {
                cons(None, None)
            } else {
                xa_be_x64_sv_scan_blks(blks, al_wrap((i + 1)), n, fn_lbl_map, deps)
            }
        }
    }
}

/// Initial optimistic scan over `funcs`, returning `(cons sv-map dep-alist)` for greatest-fixpoint single-value pruning.
pub fn xa_be_x64_sv_init_loop(funcs: Val, fn_lbl_map: Val, sv_m: Val, deps: Val) -> Val {
    if funcs.is_none() {
        cons(sv_m, deps)
    } else {
        let fn_ = head(funcs);
        let blks = xa_air_fn_blocks(fn_);
        let flbl = xa_be_x64_fn_lbl(xa_air_fn_name(fn_), fn_lbl_map);
        let sr = if al_truthy(&(xa_air_fn_no_sv_clear_p(fn_))) {
            cons(None, None)
        } else {
            xa_be_x64_sv_scan_blks(blks, 0, xa_air_v_nblks(blks), fn_lbl_map, None)
        };
        if al_truthy(&(head(sr))) {
            xa_be_x64_sv_init_loop(tail(funcs), fn_lbl_map, map_put(sv_m, flbl, true), (if tail(sr).is_none() { deps } else { cons(cons(flbl, tail(sr)), deps) }))
        } else {
            xa_be_x64_sv_init_loop(tail(funcs), fn_lbl_map, sv_m, deps)
        }
    }
}

/// Check whether every tailcall dependency label in `ds` remains present in `sv-m`.
pub fn xa_be_x64_sv_deps_ok_p(ds: Val, sv_m: Val) -> Val {
    if ds.is_none() {
        true
    } else if (!sv_m.contains_key(head(ds))) {
        None
    } else {
        xa_be_x64_sv_deps_ok_p(tail(ds), sv_m)
    }
}

/// One pruning pass of greatest-fixpoint single-value analysis over `deps`, returning `(list sv-m1 next-deps changed-p)`.
pub fn xa_be_x64_sv_prune_pass(deps: Val, sv_m: Val, keep: Val, chg: Val) -> Val {
    if deps.is_none() {
        vec![sv_m, keep, chg]
    } else {
        let ent = head(deps);
        let flbl = head(ent);
        if (!sv_m.contains_key(flbl)) {
            xa_be_x64_sv_prune_pass(tail(deps), sv_m, keep, chg)
        } else if al_truthy(&(xa_be_x64_sv_deps_ok_p(tail(ent), sv_m))) {
            xa_be_x64_sv_prune_pass(tail(deps), sv_m, cons(ent, keep), chg)
        } else {
            xa_be_x64_sv_prune_pass(tail(deps), map_del(sv_m, flbl), keep, true)
        }
    }
}

/// Iterate single-value tailcall pruning to a fixed point.
pub fn xa_be_x64_sv_fixpoint(deps: Val, sv_m: Val) -> Val {
    let pr = xa_be_x64_sv_prune_pass(deps, sv_m, None, None);
    if al_truthy(&(nth(2, pr))) {
        xa_be_x64_sv_fixpoint(nth(1, pr), nth(0, pr))
    } else {
        nth(0, pr)
    }
}

/// Compute the exact set of module function labels guaranteed to return with `gs:[224] == 0`.
pub fn xa_be_x64_compute_sv_lbls(funcs: Val, fn_lbl_map: Val) -> Val {
    let ir = xa_be_x64_sv_init_loop(funcs, fn_lbl_map, HashMap::new(), None);
    if tail(ir).is_none() {
        head(ir)
    } else {
        xa_be_x64_sv_fixpoint(tail(ir), head(ir))
    }
}

/// Classify a call for transitive GC analysis. Only explicit, audited runtime
/// entries qualify; an instruction-level `nogc` hint is not a transitive proof.
// local
fn xa_be_x64_nogc_call_deps(op: Val, args: Val, attrs: Val, deps: Val) -> Val {
    let callee = xa_air_v_callee_name(args);
    if (callee.is_none() || al_truthy(&(xa_air_v_has_attr_p(attrs, "safepoint")))) {
        None
    } else if al_truthy(&(xa_air_v_call_op_p(op))) {
        cons(callee, (if al_eq(deps, true) { None } else { deps }))
    } else if (al_truthy(&(xa_be_x64_rt_nogc_p(callee))) &&
        (!(al_truthy(&(string_eq_at(callee, 0, "rt_arena_"))))) &&
        (!((op == "tailcall.rt") && al_truthy(&(xa_be_x64_rt_variadic_p(callee)))))) {
        deps
    } else {
        None
    }
}

/// Scan one block's instructions. Dependencies are t (none yet), a nonempty
/// list of callees, or nil for a locally unproved function.
// local
fn xa_be_x64_nogc_inst_deps(insts: Val, i: Val, n: Val, deps: Val) -> Val {
    if (deps.is_none() || (i >= n)) {
        deps
    } else {
        let ins = xa_air_v_inst_at(insts, i);
        let op = xa_air_inst_op(ins).to_string();
        let d1 = (if (al_truthy(&(xa_air_v_call_op_p(op))) || (op == "call.rt")) { xa_be_x64_nogc_call_deps(op, xa_air_inst_args(ins), xa_air_inst_attrs(ins), deps) } else { (if ((op == "h.const") || (op == "h.refine")) { deps } else { (if al_truthy(&(string_eq_at(op, 0, "v."))) { deps } else { (if (al_truthy(&(string_eq_at(op, 0, "l."))) &&
            (!((op == "l.alloc") ||
                (op == "l.alloc.fill") ||
                (op == "l.gc.poll") ||
                (op == "l.sys") ||
                (op == "l.store.wb")))) { deps } else { None }) }) }) });
        xa_be_x64_nogc_inst_deps(insts, al_wrap((i + 1)), n, d1)
    }
}

/// Scan every block, including cold overflow paths and tail jumps that leave
/// no MIR safepoint in this frame but can still allocate in the destination.
// local
fn xa_be_x64_nogc_blk_deps(blocks: Val, i: Val, n: Val, deps: Val) -> Val {
    if (deps.is_none() || (i >= n)) {
        deps
    } else {
        let blk = xa_air_v_blk_at(blocks, i);
        let ins = xa_air_blk_insts(blk);
        let tm = xa_air_blk_term(blk);
        let op = xa_air_term_op(tm).to_string();
        let args = xa_air_term_args(tm);
        let d1 = (if al_truthy(&(xa_air_v_has_attr_p(xa_air_blk_attrs(blk), "handler"))) { None } else { (if (al_truthy(&(xa_air_v_call_op_p(op))) || (op == "tailcall.rt")) { xa_be_x64_nogc_call_deps(op, args, xa_air_term_attrs(tm), deps) } else { (if ((op == "ret") || (op == "jump") || (op == "br") || (op == "switch") || (op == "unreachable")) { deps } else { (if ((op == "trap") && (!(xa_air_v_op_arg1(head(args)).to_string() == "user"))) { deps } else { None }) }) }) });
        xa_be_x64_nogc_blk_deps(blocks, al_wrap((i + 1)), n, xa_be_x64_nogc_inst_deps(ins, 0, xa_air_v_ninsts(ins), d1))
    }
}

/// Collect optimistic candidates and edges. Calls to missing or GC-capable
/// functions are rejected by pruning, while closed recursive cycles survive.
// local
fn xa_be_x64_nogc_init(funcs: Val, candidates: Val, edges: Val) -> Val {
    if funcs.is_none() {
        cons(candidates, edges)
    } else {
        let fn_ = head(funcs);
        let nm = xa_air_fn_name(fn_);
        let blocks = xa_air_fn_blocks(fn_);
        let deps = xa_be_x64_nogc_blk_deps(blocks, 0, xa_air_v_nblks(blocks), true);
        xa_be_x64_nogc_init(tail(funcs), (if al_truthy(&(deps)) { map_put(candidates, nm, true) } else { candidates }), (if pairp(deps) { cons(cons(nm, deps), edges) } else { edges }))
    }
}

/// Prove transitive no-GC over the functions actually supplied to this backend
/// invocation. External callees (including other XAO shards) remain unknown.
pub fn xa_be_x64_compute_nogc_fns(funcs: Val) -> Val {
    let init = xa_be_x64_nogc_init(funcs, HashMap::new(), None);
    xa_be_x64_map_or_nil(xa_be_x64_sv_fixpoint(tail(init), head(init)))
}

/// Whitelist non-allocating runtime entries that never read/write `r12`/`r13` (neither inline nor out-of-line)
/// and never require GC-rooted argv staging.
pub fn xa_be_x64_rt_nhr_p(callee: Val) -> Val {
    if al_truthy(&(xa_be_x64_rt_nogc_p(callee))) {
        (
            (!(al_truthy(&(string_eq_at(callee, 0, "rt_arena_"))))) &&
            (
                (!al_truthy(&(xa_be_x64_rt_variadic_p(callee)))) &&
                (
                    (!(callee == "rt_rem_slot")) &&
                    (
                        (!(callee == "rt_b_recv_stash_put")) &&
                        (
                            (!(callee == "rt_ffi_memset")) &&
                            (
                                (!(callee == "rt_fatal_str")) &&
                                (
                                    (!(callee == "rt_w1d_in_nursery")) &&
                                    (
                                        (!(callee == "rt_w1d_vec_writable")) &&
                                        (
                                            (!(callee == "rt_w1d_strbuf_writable")) &&
                                            (
                                                (!(callee == "rt_b_equal")) &&
                                                (
                                                    (!(callee == "rt_equal_bool")) &&
                                                    (
                                                        (!(callee == "rt_b_map_get")) &&
                                                        (
                                                            (!(callee == "rt_b_map_has")) &&
                                                            (
                                                                (!(callee == "rt_b_map_get_raw")) &&
                                                                (
                                                                    (!(callee == "rt_b_map_has_raw")) &&
                                                                    (
                                                                        (!(callee == "rt_b_map_get_sym_raw")) &&
                                                                        (
                                                                            (!(callee == "rt_b_map_has_sym_raw")) &&
                                                                            (
                                                                                (!(callee == "rt_map_get_str_range")) &&
                                                                                (
                                                                                    (!(callee == "rt_b_fx_add")) &&
                                                                                    (
                                                                                        (!(callee == "rt_b_fx_sub")) &&
                                                                                        ((!(callee == "rt_b_fx_mul")) && ((!(callee == "rt_b_fx_div")) && (!(callee == "rt_b_fx_mod"))))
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
    } else {
        None
    }
}

/// Names of the raw-ABI module leaves (`no-tc`, such as Alien-S `call-leaf` targets) among the functions being compiled.
pub fn xa_be_x64_leaf_fns(funcs: Val, m: Val) -> Val {
    if funcs.is_none() {
        m
    } else if al_truthy(&(xa_air_v_has_attr_p(xa_air_fn_attrs(head(funcs)), "no-tc"))) {
        xa_be_x64_leaf_fns(tail(funcs), map_put(m, xa_air_fn_name(head(funcs)), true))
    } else {
        xa_be_x64_leaf_fns(tail(funcs), m)
    }
}

/// A non-safepoint `call.rt` (site `nogc` hint, no GC/alloc/io effects) to a `no-tc` leaf compiled in the same module:
/// the callee runs without an Alien thread context, so it cannot reach the collector, and the caller's analysis may
/// treat the site as an ordinary call-graph edge whose callee body is then checked transitively.
pub fn xa_be_x64_leaf_call_p(op: Val, callee: Val, attrs: Val, leaf_m: Val) -> Val {
    if (!leaf_m.is_none()) {
        if (op == "call.rt") {
            if leaf_m.contains_key(callee) {
                if pairp(attrs) {
                    {
                        let ng = xa_air_v_get_attr(attrs, "nogc");
                        (
                            (!ng.is_none()) &&
                            ((!tail(ng).is_none()) && ((tail(xa_air_v_attr_eff_mask(attrs, 0, None)) & 28) == 0))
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
}

/// Classify a call for transitive no-heap-regs analysis (strictly stronger than `nogc`: rejects heap-reg RT helpers
/// and variadic staging calls so `r12`/`r13` can be unlocked as callee-saved GPRs in uncounted frames).
// local
fn xa_be_x64_nhr_call_deps(op: Val, args: Val, attrs: Val, deps: Val, leaf_m: Val) -> Val {
    let callee = xa_air_v_callee_name(args);
    if (callee.is_none() || al_truthy(&(xa_air_v_has_attr_p(attrs, "safepoint")))) {
        None
    } else if al_truthy(&(xa_air_v_call_op_p(op))) {
        cons(callee, (if al_eq(deps, true) { None } else { deps }))
    } else if al_truthy(&(xa_be_x64_rt_nhr_p(callee))) {
        deps
    } else if al_truthy(&(xa_be_x64_leaf_call_p(op, callee, attrs, leaf_m))) {
        cons(callee, (if al_eq(deps, true) { None } else { deps }))
    } else {
        None
    }
}

/// Scan one block's instructions for no-heap-regs eligibility (excluding alloc, GC, WB, syscall, hp/hl, and fp.get).
// local
fn xa_be_x64_nhr_inst_deps(insts: Val, i: Val, n: Val, deps: Val, leaf_m: Val) -> Val {
    if (deps.is_none() || (i >= n)) {
        deps
    } else {
        let ins = xa_air_v_inst_at(insts, i);
        let op = xa_air_inst_op(ins).to_string();
        let d1 = (if (al_truthy(&(xa_air_v_call_op_p(op))) || (op == "call.rt")) { xa_be_x64_nhr_call_deps(op, xa_air_inst_args(ins), xa_air_inst_attrs(ins), deps, leaf_m) } else { (if ((op == "h.const") || (op == "h.refine")) { deps } else { (if al_truthy(&(string_eq_at(op, 0, "v."))) { deps } else { (if (al_truthy(&(string_eq_at(op, 0, "l."))) &&
            (!((op == "l.alloc") ||
                (op == "l.alloc.fill") ||
                (op == "l.gc.poll") ||
                (op == "l.sys") ||
                (op == "l.store.wb") ||
                (op == "l.fp.get") ||
                (op == "l.arena.enter") ||
                (op == "l.arena.exit") ||
                (op == "l.hp.get") ||
                (op == "l.hp.set") ||
                (op == "l.hl.get") ||
                (op == "l.hl.set")))) { deps } else { None }) }) }) });
        xa_be_x64_nhr_inst_deps(insts, al_wrap((i + 1)), n, d1, leaf_m)
    }
}

/// Scan all blocks of one function for no-heap-regs eligibility (rejecting handlers, user traps, and non-nhr calls).
// local
fn xa_be_x64_nhr_blk_deps(blocks: Val, i: Val, n: Val, deps: Val, leaf_m: Val) -> Val {
    if (deps.is_none() || (i >= n)) {
        deps
    } else {
        let blk = xa_air_v_blk_at(blocks, i);
        let ins = xa_air_blk_insts(blk);
        let tm = xa_air_blk_term(blk);
        let op = xa_air_term_op(tm).to_string();
        let args = xa_air_term_args(tm);
        let d1 = (if al_truthy(&(xa_air_v_has_attr_p(xa_air_blk_attrs(blk), "handler"))) { None } else { (if (al_truthy(&(xa_air_v_call_op_p(op))) || (op == "tailcall.rt")) { xa_be_x64_nhr_call_deps(op, args, xa_air_term_attrs(tm), deps, leaf_m) } else { (if ((op == "ret") || (op == "jump") || (op == "br") || (op == "switch") || (op == "unreachable")) { deps } else { (if ((op == "trap") && (!(xa_air_v_op_arg1(head(args)).to_string() == "user"))) { deps } else { None }) }) }) });
        xa_be_x64_nhr_blk_deps(blocks, al_wrap((i + 1)), n, xa_be_x64_nhr_inst_deps(ins, 0, xa_air_v_ninsts(ins), d1, leaf_m), leaf_m)
    }
}

/// Collect optimistic no-heap-regs candidates and call-graph edges across `funcs` for GFP pruning.
// local
fn xa_be_x64_nhr_init(funcs: Val, candidates: Val, edges: Val, leaf_m: Val) -> Val {
    if funcs.is_none() {
        cons(candidates, edges)
    } else {
        let fn_ = head(funcs);
        let nm = xa_air_fn_name(fn_);
        let blocks = xa_air_fn_blocks(fn_);
        let deps = xa_be_x64_nhr_blk_deps(blocks, 0, xa_air_v_nblks(blocks), true, leaf_m);
        xa_be_x64_nhr_init(tail(funcs), (if al_truthy(&(deps)) { map_put(candidates, nm, true) } else { candidates }), (if pairp(deps) { cons(cons(nm, deps), edges) } else { edges }), leaf_m)
    }
}

/// Prove transitive no-heap-regs over `funcs`: functions in the returned map never read/write `r12`/`r13`
/// directly or transitively (even across mutual recursion) and can unlock `r12`/`r13` as callee-saved GPRs.
pub fn xa_be_x64_compute_nhr_fns(funcs: Val) -> Val {
    let init = xa_be_x64_nhr_init(funcs, HashMap::new(), None, xa_be_x64_leaf_fns(funcs, HashMap::new()));
    xa_be_x64_map_or_nil(xa_be_x64_sv_fixpoint(tail(init), head(init)))
}

/// Build a hoisted `(nhr-fns . nhr-target)` context once per module/chunk (or nil when no function qualifies).
pub fn xa_be_x64_mk_nhr_ctx(funcs: Val, target: Val) -> Val {
    if (target.is_none() || (!(xa_air_ra_tgt_name(target) == "x86-64"))) {
        None
    } else {
        let nhr = xa_be_x64_compute_nhr_fns(funcs);
        if nhr.is_none() {
            None
        } else {
            cons(nhr, xa_air_ra_target_x64_for_nhr(target))
        }
    }
}

/// True when every callee name in `deps` equals `self-nm` (for single-function self-only no-heap-regs checks).
// local
fn xa_be_x64_nhr_all_self_p(deps: Val, self_nm: Val) -> Val {
    if deps.is_none() {
        true
    } else if (head(deps) == self_nm) {
        xa_be_x64_nhr_all_self_p(tail(deps), self_nm)
    } else {
        None
    }
}

/// Single-function no-heap-regs check for callers without module-wide facts: succeeds on leaf, RT-nhr-only,
/// or purely self-recursive functions.
pub fn xa_be_x64_fn_local_nhr_p(air_fn: Val) -> Val {
    let blocks = xa_air_fn_blocks(air_fn);
    let deps = xa_be_x64_nhr_blk_deps(blocks, 0, xa_air_v_nblks(blocks), true, None);
    if deps.is_none() {
        None
    } else if al_eq(deps, true) {
        true
    } else {
        xa_be_x64_nhr_all_self_p(deps, xa_air_fn_name(air_fn))
    }
}

/// Initial IPRA state `(vec leaf-m name-m lbl-m callee-m)` (no-tc no-heap-regs leaves; callee name and label -> mask;
/// leaves called from inside the module), or nil.
pub fn xa_be_x64_ipra_init(funcs: Val, nhr_ctx: Val) -> Val {
    let nhr = (if pairp(nhr_ctx) { head(nhr_ctx) } else { None });
    if (!al_truthy(&(xa_cmod_map_p(nhr)))) {
        None
    } else {
        let leaf_m = xa_be_x64_ipra_leaf_set(funcs, nhr, HashMap::new());
        if (leaf_m.len() == 0) {
            None
        } else {
            vec![leaf_m, HashMap::new(), HashMap::new(), xa_be_x64_ipra_callees(funcs, leaf_m, HashMap::new())]
        }
    }
}

/// Leaves in `leaf-m` that some function in `funcs` reaches through a raw leaf call (xa-be-x64-leaf-call-p).
pub fn xa_be_x64_ipra_callees(funcs: Val, leaf_m: Val, m: Val) -> Val {
    if funcs.is_none() {
        m
    } else {
        let blocks = xa_air_fn_blocks(head(funcs));
        xa_be_x64_ipra_callees(tail(funcs), leaf_m, xa_be_x64_ipra_callees_blks(blocks, 0, xa_air_v_nblks(blocks), leaf_m, m))
    }
}

/// Block walk of xa-be-x64-ipra-callees.
pub fn xa_be_x64_ipra_callees_blks(blocks: Val, i: Val, n: Val, leaf_m: Val, m: Val) -> Val {
    if (i >= n) {
        m
    } else {
        let insts = xa_air_blk_insts(xa_air_v_blk_at(blocks, i));
        xa_be_x64_ipra_callees_blks(blocks, al_wrap((i + 1)), n, leaf_m, xa_be_x64_ipra_callees_insts(insts, 0, xa_air_v_ninsts(insts), leaf_m, m))
    }
}

/// Instruction walk of xa-be-x64-ipra-callees.
pub fn xa_be_x64_ipra_callees_insts(insts: Val, j: Val, n: Val, leaf_m: Val, m: Val) -> Val {
    if (j >= n) {
        m
    } else {
        let ins = xa_air_v_inst_at(insts, j);
        let args = xa_air_inst_args(ins);
        let callee = (if pairp(args) { xa_air_v_callee_name(args) } else { None });
        xa_be_x64_ipra_callees_insts(insts, al_wrap((j + 1)), n, leaf_m, if (stringp(callee) &&
                al_truthy(&(xa_be_x64_leaf_call_p(xa_air_inst_op(ins).to_string(), callee, xa_air_inst_attrs(ins), leaf_m)))) {
            map_put(m, callee, true)
        } else {
            m
        })
    }
}

/// True when `m` is a non-empty map (a module-wide fact set rather than a tag like 'local).
pub fn xa_cmod_map_p(m: Val) -> Val {
    ((!m.is_none()) && ((!symbolp(m)) && ((!pairp(m)) && (m.len() > 0))))
}

/// Names of the `no-tc` functions in `funcs` that the no-heap-regs analysis proved (their r12/r13 are saved) and
/// whose parameters and results are all integers or raw pointers (an FP/SIMD value crosses the call in XMM registers,
/// which the narrowed clobbers never list).
pub fn xa_be_x64_ipra_leaf_set(funcs: Val, nhr: Val, m: Val) -> Val {
    if funcs.is_none() {
        m
    } else if (al_truthy(&(xa_air_v_has_attr_p(xa_air_fn_attrs(head(funcs)), "no-tc"))) &&
        nhr.contains_key(xa_air_fn_name(head(funcs))) &&
        al_truthy(&(xa_be_x64_ipra_int_params_p(xa_air_fn_params(head(funcs))))) &&
        al_truthy(&(xa_be_x64_ipra_int_tys_p(xa_air_fn_rets(head(funcs)))))) {
        xa_be_x64_ipra_leaf_set(tail(funcs), nhr, map_put(m, xa_air_fn_name(head(funcs)), true))
    } else {
        xa_be_x64_ipra_leaf_set(tail(funcs), nhr, m)
    }
}

/// True for the integer and raw-pointer AIR types that travel in GPRs only.
pub fn xa_be_x64_ipra_int_ty_p(ty: Val) -> Val {
    let t0 = (if stringp(ty) { ty } else { ty.to_string() });
    (
        (t0 == "i64") ||
        ((t0 == "i32") || ((t0 == "i16") || ((t0 == "i8") || ((t0 == "b1") || (t0 == "ptr")))))
    )
}

/// True when every type in the list is an integer or raw pointer type.
pub fn xa_be_x64_ipra_int_tys_p(tys: Val) -> Val {
    if tys.is_none() {
        true
    } else if al_truthy(&(xa_be_x64_ipra_int_ty_p(head(tys)))) {
        xa_be_x64_ipra_int_tys_p(tail(tys))
    } else {
        None
    }
}

/// True when every `(name type)` parameter has an integer or raw pointer type.
pub fn xa_be_x64_ipra_int_params_p(ps: Val) -> Val {
    if ps.is_none() {
        true
    } else if (pairp(head(ps)) &&
        pairp(tail(head(ps))) &&
        al_truthy(&(xa_be_x64_ipra_int_ty_p(nth(1, head(ps)))))) {
        xa_be_x64_ipra_int_params_p(tail(ps))
    } else {
        None
    }
}

/// True when every call argument is an integer literal or an integer/pointer variable.
pub fn xa_be_x64_ipra_int_args_p(args: Val, valtbl: Val) -> Val {
    if args.is_none() {
        true
    } else if al_eq(xa_air_v_op_tag(head(args)), sym("imm-i")) {
        xa_be_x64_ipra_int_args_p(tail(args), valtbl)
    } else if (al_eq(xa_air_v_op_tag(head(args)), sym("var")) &&
        al_truthy(&(xa_be_x64_ipra_int_ty_p(xa_air_v_op_type(head(args), valtbl))))) {
        xa_be_x64_ipra_int_args_p(tail(args), valtbl)
    } else {
        None
    }
}

/// True when every `(name type)` destination has an integer or raw pointer type.
pub fn xa_be_x64_ipra_int_dsts_p(ds: Val) -> Val {
    if ds.is_none() {
        true
    } else if al_truthy(&(xa_be_x64_ipra_int_ty_p(xa_air_v_dst_type(head(ds))))) {
        xa_be_x64_ipra_int_dsts_p(tail(ds))
    } else {
        None
    }
}

/// Records the clobber mask of a just-compiled leaf under its name and every entry label of its IR.
pub fn xa_be_x64_ipra_record(ipra: Val, fn_: Val, ir: Val) -> Val {
    if (ipra.is_none() || (!ipra[0].contains_key(xa_air_fn_name(fn_)))) {
        ipra
    } else {
        let mask = xa_be_x64_ipra_ir_mask(ir, xa_be_x64_ipra_own_lbls(ir, HashMap::new()), ipra[2], 0);
        if (mask < 0) {
            ipra
        } else {
            vec![
                ipra[0],
                map_put(ipra[1], xa_air_fn_name(fn_), mask),
                xa_be_x64_ipra_put_lbls(ir, mask, ipra[2]),
                ipra[3]
            ]
        }
    }
}

/// String labels defined in a function's IR (its entry label and aliases).
pub fn xa_be_x64_ipra_own_lbls(ir: Val, m: Val) -> Val {
    if ir.is_none() {
        m
    } else if ((head(head(ir)) == 0) && stringp(nth(1, head(ir)))) {
        xa_be_x64_ipra_own_lbls(tail(ir), map_put(m, nth(1, head(ir)), true))
    } else {
        xa_be_x64_ipra_own_lbls(tail(ir), m)
    }
}

/// Maps every string label defined in `ir` to `mask`.
pub fn xa_be_x64_ipra_put_lbls(ir: Val, mask: Val, m: Val) -> Val {
    if ir.is_none() {
        m
    } else if ((head(head(ir)) == 0) && stringp(nth(1, head(ir)))) {
        xa_be_x64_ipra_put_lbls(tail(ir), mask, map_put(m, nth(1, head(ir)), mask))
    } else {
        xa_be_x64_ipra_put_lbls(tail(ir), mask, m)
    }
}

/// Mask contribution of a call or jump target: local numeric labels and the function's own labels add nothing, a
/// no-return runtime error entry never comes back, a recorded leaf adds its mask, anything else is unknown (-1).
pub fn xa_be_x64_ipra_tgt_mask(tgt: Val, own: Val, lbl_m: Val) -> Val {
    if numberp(tgt) {
        0
    } else if (!stringp(tgt)) {
        -1
    } else if own.contains_key(tgt) {
        0
    } else if al_truthy(&(xa_be_x64_noreturn_rt_p(tgt))) {
        0
    } else if lbl_m.contains_key(tgt) {
        lbl_m.get(tgt)
    } else {
        -1
    }
}

/// GPRs (read or) written by one final IR instruction for IPRA, or -1 when it is outside the audited set or writes
/// an FP/SIMD register.
pub fn xa_be_x64_ipra_ins_mask(ins: Val, own: Val, lbl_m: Val) -> Val {
    let op = head(ins);
    match op {
        9 => {
            xa_be_x64_ipra_tgt_mask(nth(1, ins), own, lbl_m)
        }
        5 | 6 => {
            xa_be_x64_ipra_tgt_mask(nth(2, ins), own, lbl_m)
        }
        7 | 8 => {
            xa_be_x64_ipra_tgt_mask(nth(1, ins), own, lbl_m)
        }
        20 | 21 | 75 => {
            0
        }
        18 | 19 | 57 => {
            al_wrap((1 << (nth(1, ins) & 63)))
        }
        79 | 92 => {
            -1
        }
        _ => {
            xa_be_x64_ccw_ins_gpr_mask(ins)
        }
    }
}

/// Union of the instruction masks of `ir` restricted to the caller-saved GPRs (callee-saved ones are restored by
/// every function's own frame), or -1 as soon as one instruction is unknown.
pub fn xa_be_x64_ipra_ir_mask(ir: Val, own: Val, lbl_m: Val, acc: Val) -> Val {
    if ir.is_none() {
        (acc & 4039)
    } else {
        let m = xa_be_x64_ipra_ins_mask(head(ir), own, lbl_m);
        if (m < 0) {
            -1
        } else {
            xa_be_x64_ipra_ir_mask(tail(ir), own, lbl_m, (acc | m))
        }
    }
}

/// Caller-saved allocatable GPR names by register number (r11 is the reserved scratch and never allocated).
pub fn xa_be_x64_ipra_gpr_name(r: Val) -> Val {
    match r {
        0 => {
            "rax"
        }
        1 => {
            "rcx"
        }
        2 => {
            "rdx"
        }
        6 => {
            "rsi"
        }
        7 => {
            "rdi"
        }
        8 => {
            "r8"
        }
        9 => {
            "r9"
        }
        10 => {
            "r10"
        }
        _ => {
            None
        }
    }
}

/// Register names for the bits of `mask` among `regs`.
pub fn xa_be_x64_ipra_mask_names(regs: Val, mask: Val, acc: Val) -> Val {
    if regs.is_none() {
        reverse(acc)
    } else if ((mask & al_wrap((1 << (head(regs) & 63)))) == 0) {
        xa_be_x64_ipra_mask_names(tail(regs), mask, acc)
    } else {
        xa_be_x64_ipra_mask_names(tail(regs), mask, cons(xa_be_x64_ipra_gpr_name(head(regs)), acc))
    }
}

/// Mask of the first `n` SysV integer argument registers (rdi rsi rdx rcx r8 r9), written by the call setup.
pub fn xa_be_x64_ipra_arg_mask(n: Val) -> Val {
    match n {
        0 => {
            0
        }
        1 => {
            128
        }
        2 => {
            192
        }
        3 => {
            196
        }
        4 => {
            198
        }
        5 => {
            454
        }
        _ => {
            966
        }
    }
}

/// Narrow the MIR clobbers of every eligible raw leaf call (see xa-be-x64-ipra-site-mask) in `mir` (the
/// xa-be-x64-build-mir-nogc result). MIR block i and instruction j mirror AIR block i, instruction j.
pub fn xa_be_x64_ipra_apply(mir: Val, air_fn: Val, ipra_m: Val) -> Val {
    let blocks = xa_air_fn_blocks(air_fn);
    if (ipra_m.is_none() ||
        (ipra_m.len() == 0) ||
        al_truthy(&(xa_air_ra_blocks_have_handler_p(blocks, 0, xa_air_v_nblks(blocks))))) {
        mir
    } else {
        let mfn = nth(0, mir);
        cons(
            vec_set(
                mfn,
                3,
                xa_be_x64_ipra_apply_blks(blocks, 0, xa_air_v_nblks(blocks), xa_air_ra_mfn_blks(mfn), ipra_m, xa_air_fn_valtbl(air_fn))
            ),
            tail(mir)
        )
    }
}

/// Rewrites the MIR blocks for xa-be-x64-ipra-apply, returning the updated block vector.
pub fn xa_be_x64_ipra_apply_blks(blocks: Val, i: Val, n: Val, mblks: Val, ipra_m: Val, valtbl: Val) -> Val {
    if (i >= n) {
        mblks
    } else {
        let insts = xa_air_blk_insts(xa_air_v_blk_at(blocks, i));
        let mb = al_vec_ref(mblks, i);
        let ms = xa_air_ra_mblk_minsts(mb);
        let ms1 = xa_be_x64_ipra_apply_insts(insts, 0, xa_air_v_ninsts(insts), ms, ipra_m, valtbl);
        xa_be_x64_ipra_apply_blks(blocks, al_wrap((i + 1)), n, (if al_eq(ms1, ms) { mblks } else { vec_set(mblks, i, vec_set(mb, 4, ms1)) }), ipra_m, valtbl)
    }
}

/// Replaces each eligible call minst by a plain (non-call) instruction with the narrowed explicit clobbers, returning
/// the updated instruction vector.
pub fn xa_be_x64_ipra_apply_insts(insts: Val, j: Val, n: Val, minsts: Val, ipra_m: Val, valtbl: Val) -> Val {
    if (j >= n) {
        minsts
    } else {
        let mi = al_vec_ref(minsts, j);
        let mask = xa_be_x64_ipra_site_mask(xa_air_v_inst_at(insts, j), mi, ipra_m, valtbl);
        xa_be_x64_ipra_apply_insts(insts, al_wrap((j + 1)), n, if (mask >= 0) {
            vec_set(
                minsts,
                j,
                xa_air_ra_mk_minst(
                    mi[0],
                    mi[1],
                    mi[2],
                    cons("flags", xa_be_x64_ipra_mask_names(vec![0, 1, 2, 6, 7, 8, 9, 10], mask, None)),
                    0
                )
            )
        } else {
            minsts
        }, ipra_m, valtbl)
    }
}

/// Clobbered GPR mask of an eligible site, or -1: a `nogc` call.rt (no GC/alloc/io effects) with at most six
/// integer/pointer arguments and results to a recorded leaf, whose MIR is a plain call (flag 2 only: no safepoint,
/// cold-call or other bits). Clearing that flag only changes the allocator's crossing and clobber sets: frame layout,
/// stack alignment and frameless decisions come from the AIR scan (xa-be-x64-scan-fn-frame), which still sees the call.
pub fn xa_be_x64_ipra_site_mask(ins: Val, mi: Val, ipra_m: Val, valtbl: Val) -> Val {
    let args = xa_air_inst_args(ins);
    let callee = (if pairp(args) { xa_air_v_callee_name(args) } else { None });
    if (stringp(callee) &&
        ipra_m.contains_key(callee) &&
        (mi[4] == 2) &&
        (xa_list_len(tail(args)) <= 6) &&
        al_truthy(&(xa_be_x64_ipra_int_args_p(tail(args), valtbl))) &&
        al_truthy(&(xa_be_x64_ipra_int_dsts_p(xa_air_inst_dsts(ins)))) &&
        al_truthy(&(xa_be_x64_leaf_call_p(xa_air_inst_op(ins).to_string(), callee, xa_air_inst_attrs(ins), ipra_m)))) {
        (ipra_m.get(callee) | (1 | xa_be_x64_ipra_arg_mask(xa_list_len(tail(args)))))
    } else {
        -1
    }
}

/// Compile one AIR-L function with optional module-wide single-value, GC, and no-heap-regs facts.
pub fn xa_be_x64_compile_fn_with_facts_nhr(air_l_fn: Val, fn_lbl_map: Val, data_map: Val, cmod: Val, fast_ra_p: Val, check_p: Val, target: Val, sv_m: Val, nogc_fns: Val, nhr_ctx: Val) -> Val {
    xa_be_x64_compile_fn_with_facts_ipra(air_l_fn, fn_lbl_map, data_map, cmod, fast_ra_p, check_p, target, sv_m, nogc_fns, nhr_ctx, None)
}

/// As xa-be-x64-compile-fn-with-facts-nhr, also narrowing the clobbers of raw leaf calls to the callee masks in `ipra-m`.
pub fn xa_be_x64_compile_fn_with_facts_ipra(air_l_fn: Val, fn_lbl_map: Val, data_map: Val, cmod: Val, fast_ra_p: Val, check_p: Val, target: Val, sv_m: Val, nogc_fns: Val, nhr_ctx: Val, ipra_m: Val) -> Val {
    let wide_site = xa_be_x64_wide_abi_site(air_l_fn);
    if wide_site.is_none() {
        xa_be_x64_compile_fn_ra_sv_td_ipra(air_l_fn, fn_lbl_map, data_map, cmod, fast_ra_p, check_p, target, sv_m, None, nogc_fns, nhr_ctx, ipra_m)
    } else {
        xa_air_err(concat("x64 SIMD: 256-bit vector crosses a function boundary as ", concat(wide_site, concat(" in ", xa_air_fn_name(air_l_fn).to_string()))))
    }
}

/// Compile one AIR-L function with optional module-wide single-value and GC facts (using local no-heap-regs check).
// local
fn xa_be_x64_compile_fn_with_facts(air_l_fn: Val, fn_lbl_map: Val, data_map: Val, cmod: Val, fast_ra_p: Val, check_p: Val, target: Val, sv_m: Val, nogc_fns: Val) -> Val {
    xa_be_x64_compile_fn_with_facts_nhr(air_l_fn, fn_lbl_map, data_map, cmod, fast_ra_p, check_p, target, sv_m, nogc_fns, sym("local"))
}

/// Compile one AIR-L function to x86-64 IR, returning an error value (fail closed) when a 256-bit vector would cross
/// a function boundary, which the SysV lowering cannot carry; otherwise `xa-be-x64-compile-fn-ra` does the work.
pub fn xa_be_x64_compile_fn_with_tgt(air_l_fn: Val, fn_lbl_map: Val, data_map: Val, cmod: Val, fast_ra_p: Val, check_p: Val, target: Val) -> Val {
    xa_be_x64_compile_fn_with_facts(air_l_fn, fn_lbl_map, data_map, cmod, fast_ra_p, check_p, target, None, None)
}

/// An empty map as nil, so the boolean-join consumers (all nil-guarded) skip their per-branch lookups.
pub fn xa_be_x64_map_or_nil(m: Val) -> Val {
    if (m.len() == 0) {
        None
    } else {
        m
    }
}

/// MIR build (with the `nogc-fns` callee set) plus allocation `(air-fn mir-res ra-res)`: small constants live across a
/// safepoint are first cloned at their uses (xa-air-ra-remat-presplit); if the allocator still spills one, the function
/// is re-lowered once with the spilled constants rematerialized (xa-air-ra-remat-fn) when that keeps the frame no
/// larger. The O(N) fast allocator does neither.
pub fn xa_be_x64_ra_remat(air_fn0: Val, fast_ra_p: Val, check_p: Val, target: Val, nogc_fns: Val) -> Val {
    xa_be_x64_ra_remat_ipra(air_fn0, fast_ra_p, check_p, target, nogc_fns, None)
}

/// xa-be-x64-ra-remat with the raw leaf call clobbers narrowed by `ipra-m` (callee name -> clobbered GPR mask). A
/// function holding a dual-width AVX2 select (xa-air-opt-lv-avx2-p) whose allocation leaves a 256-bit instruction
/// without a register-resident lowering (the fast allocator, or xa-be-x64-wide-unlowered-p: a spilled vector, or a
/// load / store whose base and offset both spilled) is allocated again with every select sent to its 128-bit arm
/// (xa-air-opt-lv-avx2-strip-fn), so it never fails to compile.
pub fn xa_be_x64_ra_remat_ipra(air_fn00: Val, fast_ra_p: Val, check_p: Val, target: Val, nogc_fns: Val, ipra_m: Val) -> Val {
    let dual = xa_air_opt_lv_avx2_p(air_fn00);
    let r = if (al_truthy(&(dual)) && al_truthy(&(fast_ra_p))) {
        None
    } else {
        xa_be_x64_ra_remat_core(air_fn00, fast_ra_p, check_p, target, nogc_fns, ipra_m)
    };
    if (al_truthy(&(dual)) &&
        (r.is_none() ||
            al_truthy(&(xa_be_x64_wide_unlowered_p(nth(0, r), nth(1, nth(1, r)), xa_air_ra_res_loc_map(nth(2, r))))))) {
        xa_be_x64_ra_remat_core(xa_air_opt_lv_avx2_strip_fn(air_fn00), fast_ra_p, check_p, target, nogc_fns, ipra_m)
    } else {
        r
    }
}

/// xa-be-x64-ra-remat-ipra without the AVX2 retry: the function's product tags are legalized for GC-root rule R1
/// first (xa-air-l-r1w-fn), then its vector offsets fold into SIB displacements (xa-be-x64-vsib-fold-fn).
pub fn xa_be_x64_ra_remat_core(air_fn00: Val, fast_ra_p: Val, check_p: Val, target: Val, nogc_fns: Val, ipra_m: Val) -> Val {
    let air_fn0 = xa_be_x64_vsib_fold_fn(xa_air_l_r1w_fn(air_fn00));
    let air_fn = (if al_truthy(&(fast_ra_p)) { air_fn0 } else { xa_air_ra_remat_presplit(air_fn0, target) });
    let mir0 = xa_be_x64_ipra_apply(xa_be_x64_build_mir_nogc(air_fn, target, nogc_fns), air_fn, ipra_m);
    let ra0 = if al_truthy(&(fast_ra_p)) {
        xa_air_ra_allocate_fast_opts(nth(0, mir0), target, check_p)
    } else {
        xa_air_ra_allocate_opts(nth(0, mir0), target, check_p)
    };
    let fn1 = if al_truthy(&(fast_ra_p)) {
        None
    } else {
        xa_air_ra_remat_fn(air_fn, nth(0, mir0), ra0, target)
    };
    if fn1.is_none() {
        vec![air_fn, mir0, ra0]
    } else {
        let mir1 = xa_be_x64_ipra_apply(xa_be_x64_build_mir_nogc(fn1, target, nogc_fns), fn1, ipra_m);
        let ra1 = xa_air_ra_allocate_opts(nth(0, mir1), target, check_p);
        if al_truthy(&(xa_air_ra_remat_better_p(ra0, ra1))) {
            vec![fn1, mir1, ra1]
        } else {
            vec![air_fn, mir0, ra0]
        }
    }
}

/// Lower one ABI-checked AIR-L function with optional module-wide `sv-m`, target descriptor `td`, `nogc-fns`, and
/// `nhr-ctx` (`(nhr-fns . nhr-target)`, `('local . nhr-target)` / `'local` for self-only check, or `nil`).
pub fn xa_be_x64_compile_fn_ra_sv_td_nhr(air_l_fn0: Val, fn_lbl_map: Val, data_map: Val, cmod: Val, fast_ra_p: Val, check_p: Val, target0: Val, sv_m: Val, td: Val, nogc_fns: Val, nhr_ctx: Val) -> Val {
    xa_be_x64_compile_fn_ra_sv_td_ipra(air_l_fn0, fn_lbl_map, data_map, cmod, fast_ra_p, check_p, target0, sv_m, td, nogc_fns, nhr_ctx, None)
}

/// Attach internal proof metadata once per module compilation, never under a user function's string key.
pub fn xa_be_x64_fpx_label_map(labels: Val) -> Val {
    let m = (if labels.is_none() { HashMap::new() } else { labels });
    if m.contains_key(sym("xa-fpx-preconditions")) {
        m
    } else {
        map_put(m, sym("xa-fpx-preconditions"), xa_be_x64_fpx_user_table())
    }
}

/// Legalize before RA. Only the private full-runtime XAO label map carries the trusted proof key.
pub fn xa_be_x64_compile_fn_ra_sv_td_ipra(air_l_fn0: Val, fn_lbl_map: Val, data_map: Val, cmod: Val, fast_ra_p: Val, check_p: Val, target0: Val, sv_m: Val, td: Val, nogc_fns: Val, nhr_ctx: Val, ipra_m: Val) -> Val {
    let rt = if al_truthy(&(fn_lbl_map)) {
        fn_lbl_map.get(sym("xa-fpx-runtime-preconditions"))
    } else {
        None
    };
    let p = if al_truthy(&(rt)) {
        rt
    } else {
        (if al_truthy(&(fn_lbl_map)) { fn_lbl_map.get(sym("xa-fpx-preconditions")) } else { None })
    };
    xa_be_x64_compile_fn_legalized(xa_be_x64_legalize_fpx(air_l_fn0, p, (!rt.is_none())), fn_lbl_map, data_map, cmod, fast_ra_p, check_p, target0, sv_m, td, nogc_fns, nhr_ctx, ipra_m)
}

/// Shared post-legalization backend. Runtime callers must apply their trusted whole-module context first.
pub fn xa_be_x64_compile_fn_legalized(air_l_fn0: Val, fn_lbl_map: Val, data_map: Val, cmod: Val, fast_ra_p: Val, check_p: Val, target0: Val, sv_m: Val, td: Val, nogc_fns: Val, nhr_ctx: Val, ipra_m: Val) -> Val {
    if (al_truthy(&(xa_air_v_has_attr_p(xa_air_fn_attrs(air_l_fn0), "x64-hw-leaf"))) &&
        (td.is_none() || (!al_truthy(&(xa_tgt_windows_p(td)))))) {
        xa_x64_compile_media_leaf(xa_air_fn_name(air_l_fn0), cmod)
    } else if ((xa_air_fn_name(air_l_fn0) == "rt_sha1_blocks_shani") &&
        al_truthy(&(xa_air_v_has_attr_p(xa_air_fn_attrs(air_l_fn0), "hw-sha1"))) &&
        al_truthy(&(xa_air_v_has_attr_p(xa_air_fn_attrs(air_l_fn0), "noguard"))) &&
        (td.is_none() || (!al_truthy(&(xa_tgt_windows_p(td)))))) {
        let bl = xa_be_x64_reserve_blk_lbls(2, cmod);
        xa_air_ok(
            vec![
                xa_be_x64_sha1_hw_ir(
                    xa_be_x64_fn_lbl("rt_sha1_blocks_shani", fn_lbl_map),
                    head(bl),
                    al_wrap((head(bl) + 1))
                ),
                tail(bl),
                vec![0, 0, 0, sym("fast"), (if al_truthy(&(check_p)) { vec![None, 0, true, 0] } else { None })]
            ]
        )
    } else {
        let fn0_name = xa_air_fn_name(air_l_fn0);
        let nhr_tag = (if pairp(nhr_ctx) { head(nhr_ctx) } else { nhr_ctx });
        let nhr_tgt = (if pairp(nhr_ctx) { tail(nhr_ctx) } else { None });
        let is_nhr = if (!al_truthy(&(fast_ra_p))) {
            if (!al_truthy(&(xa_cmod_sandbox_p(cmod)))) {
                if (xa_air_ra_tgt_name(target0) == "x86-64") {
                    (if al_eq(nhr_tag, sym("local")) { xa_be_x64_fn_local_nhr_p(air_l_fn0) } else { (if nhr_tag.is_none() { None } else { nhr_tag.contains_key(fn0_name) }) })
                } else {
                    None
                }
            } else {
                None
            }
        } else {
            None
        };
        let target = if al_truthy(&(is_nhr)) {
            (if nhr_tgt.is_none() { xa_air_ra_target_x64_for_nhr(target0) } else { nhr_tgt })
        } else {
            target0
        };
        let eff_nogc = (if (!al_truthy(&(is_nhr))) { nogc_fns } else { (if nogc_fns.is_none() { map_put(HashMap::new(), fn0_name, true) } else { (if nogc_fns.contains_key(fn0_name) { nogc_fns } else { map_put(nogc_fns, fn0_name, true) }) }) });
        let rm = xa_be_x64_ra_remat_ipra(air_l_fn0, fast_ra_p, check_p, target, eff_nogc, ipra_m);
        let air_l_fn = nth(0, rm);
        let mir_res = nth(1, rm);
        let mfn = nth(0, mir_res);
        let vmap = nth(1, mir_res);
        let vrep_m = nth(2, mir_res);
        let bmap = nth(3, mir_res);
        let clo_self_vids = nth(4, mir_res);
        let ra_res = nth(2, rm);
        let ra_chk = if al_truthy(&(check_p)) {
            xa_air_ra_check_result(mfn, target, ra_res)
        } else {
            vec![true, None]
        };
        if (nth(0, ra_chk)).is_none() {
            xa_air_err(concat("Post-RA check failed in ", concat(xa_air_fn_name(air_l_fn), concat(": ", xa_be_x64_join_errs(nth(1, ra_chk))))))
        } else {
            let fname = xa_air_fn_name(air_l_fn);
            let fn_lbl = xa_be_x64_fn_lbl(fname, fn_lbl_map);
            let fattrs = xa_air_fn_attrs(air_l_fn);
            let noguard_p = xa_air_v_has_attr_p(fattrs, "noguard");
            let entry_aliases = xa_be_x64_fn_entry_aliases(fattrs, None);
            let blks = xa_air_fn_blocks(air_l_fn);
            let nblks = xa_air_v_nblks(blks);
            let bl_res = xa_be_x64_reserve_blk_lbls(nblks, cmod);
            let blk_lbl_map = head(bl_res);
            let cmod1 = tail(bl_res);
            let loc_map = xa_air_ra_res_loc_map(ra_res);
            let use_cnt_m = xa_be_x64_count_fn_uses(blks, nblks, vmap, xa_air_ra_mfn_vregs(mfn).len());
            let bjoin_m = xa_be_x64_map_or_nil(xa_be_x64_build_bool_joins(blks, 0, nblks, use_cnt_m, HashMap::new()));
            let emit_ord = xa_be_x64_partition_cold_order_ex(xa_air_ra_res_order(ra_res), blks, bjoin_m, None, None);
            let fr0 = xa_be_x64_fr_with_scratch(
                xa_be_x64_build_frame_opts(air_l_fn, mfn, ra_res, vrep_m, sym("try-frameless")),
                target
            );
            let res0 = xa_be_x64_emit_fn_body_sv_td(air_l_fn, ra_res, loc_map, vmap, fr0, fn_lbl_map, data_map, fn_lbl, entry_aliases, noguard_p, blk_lbl_map, bmap, use_cnt_m, bjoin_m, emit_ord, target, clo_self_vids, cmod1, sv_m, td);
            let need_retry = if al_truthy(&(xa_be_x64_fr_frameless_p(fr0))) {
                xa_be_x64_ir_uses_neg_rbp_p(head(res0))
            } else {
                None
            };
            let fr = if al_truthy(&(need_retry)) {
                xa_be_x64_fr_with_scratch(
                    xa_be_x64_build_frame_opts(air_l_fn, mfn, ra_res, vrep_m, sym("force-frame")),
                    target
                )
            } else {
                fr0
            };
            let res1 = if al_truthy(&(need_retry)) {
                xa_be_x64_emit_fn_body_sv_td(air_l_fn, ra_res, loc_map, vmap, fr, fn_lbl_map, data_map, fn_lbl, entry_aliases, noguard_p, blk_lbl_map, bmap, use_cnt_m, bjoin_m, emit_ord, target, clo_self_vids, cmod1, sv_m, td)
            } else {
                res0
            };
            let ir_list = head(res1);
            let new_cmod = tail(res1);
            let n_vregs = xa_air_ra_mfn_vregs(mfn).len();
            let n_gc_slots = xa_be_x64_fr_n_tot(fr);
            let tot_bytes = xa_be_x64_fr_tot_bytes(fr);
            let pushi0 = xa_be_x64_ir_first_pushi(ir_list);
            let n_gc_min = if (numberp(pushi0) && (pushi0 < n_gc_slots) && al_truthy(&(xa_cmod_o2_p(cmod1)))) {
                xa_list_len(xa_be_x64_fr_saved_roots(fr))
            } else {
                n_gc_slots
            };
            let min_guard = (if al_truthy(&(xa_be_x64_fr_frameless_p(fr))) { 0 } else { al_wrap((tot_bytes + 16)) });
            let chk = if al_truthy(&(check_p)) {
                xa_be_x64_check_ir_full(ir_list, xa_be_x64_fr_counted_p(fr), n_gc_min, noguard_p, min_guard)
            } else {
                cons(true, None)
            };
            if head(chk).is_none() {
                xa_air_err(concat("Post-emission IR check failed in ", concat(fname, concat(": ", xa_be_x64_join_errs(tail(chk))))))
            } else {
                xa_air_ok(
                    vec![
                        ir_list,
                        new_cmod,
                        vec![
                            n_vregs,
                            n_gc_slots,
                            tot_bytes,
                            xa_air_ra_res_mode(ra_res),
                            if al_truthy(&(check_p)) {
                                vec![xa_be_x64_fr_counted_p(fr), n_gc_min, noguard_p, min_guard]
                            } else {
                                None
                            }
                        ]
                    ]
                )
            }
        }
    }
}

/// Re-run the post-emission check on a checked function's peepholed IR, the instructions the assembler encodes, with
/// the frame facts its compile meta carries; nil when it passes, else the diagnostic (also when the facts are absent).
pub fn xa_be_x64_final_ir_err(fname: Val, ir: Val, meta: Val) -> Val {
    let ca = xa_nth_safe(4, meta);
    let chk = if pairp(ca) {
        xa_be_x64_check_ir_full(ir, nth(0, ca), nth(1, ca), nth(2, ca), nth(3, ca))
    } else {
        cons(None, vec!["no post-emission frame facts"])
    };
    if al_truthy(&(head(chk))) {
        None
    } else {
        concat("Post-peephole IR check failed in ", concat(fname, concat(": ", xa_be_x64_join_errs(tail(chk)))))
    }
}

/// Lower one ABI-checked AIR-L function with optional module-wide single-value map `sv-m` and target descriptor `td`.
pub fn xa_be_x64_compile_fn_ra_sv_td(air_l_fn0: Val, fn_lbl_map: Val, data_map: Val, cmod: Val, fast_ra_p: Val, check_p: Val, target: Val, sv_m: Val, td: Val, nogc_fns: Val) -> Val {
    xa_be_x64_compile_fn_ra_sv_td_nhr(air_l_fn0, fn_lbl_map, data_map, cmod, fast_ra_p, check_p, target, sv_m, td, nogc_fns, sym("local"))
}

/// Lower one ABI-checked AIR-L function with optional module-wide single-value map `sv-m`.
pub fn xa_be_x64_compile_fn_ra_sv(air_l_fn: Val, fn_lbl_map: Val, data_map: Val, cmod: Val, fast_ra_p: Val, check_p: Val, target: Val, sv_m: Val) -> Val {
    xa_be_x64_compile_fn_ra_sv_td(air_l_fn, fn_lbl_map, data_map, cmod, fast_ra_p, check_p, target, sv_m, None, None)
}

/// Lower one ABI-checked AIR-L function: MIR build, full or fast RA, optional post-RA check, optimistic frameless
/// emission with automatic framed retry on negative-rbp access, and IR check.
pub fn xa_be_x64_compile_fn_ra(air_l_fn: Val, fn_lbl_map: Val, data_map: Val, cmod: Val, fast_ra_p: Val, check_p: Val, target: Val) -> Val {
    xa_be_x64_compile_fn_ra_sv(air_l_fn, fn_lbl_map, data_map, cmod, fast_ra_p, check_p, target, None)
}

/// Compile one AIR-L function to x86-64 IR using the default x86-64 RA target descriptor and caller-chosen check flags.
pub fn xa_be_x64_compile_fn_opts(air_l_fn: Val, fn_lbl_map: Val, data_map: Val, cmod: Val, fast_ra_p: Val, check_p: Val) -> Val {
    xa_be_x64_compile_fn_with_tgt(air_l_fn, fn_lbl_map, data_map, cmod, fast_ra_p, check_p, xa_air_ra_target_x64())
}

/// Compile one AIR-L function to x86-64 IR with post-RA and post-emission checks enabled.
pub fn xa_be_x64_compile_fn(air_l_fn: Val, fn_lbl_map: Val, data_map: Val, cmod: Val, fast_ra_p: Val) -> Val {
    xa_be_x64_compile_fn_opts(air_l_fn, fn_lbl_map, data_map, cmod, fast_ra_p, true)
}

/// Build a lookup map from AIR module `(data name kind payload)` entries for constant lowering.
pub fn xa_be_x64_build_data_map_loop(entries: Val, dm: Val) -> Val {
    if entries.is_none() {
        dm
    } else {
        let d = head(entries);
        xa_be_x64_build_data_map_loop(tail(entries), map_put(dm, (nth(0, d)).to_string(), vec![(nth(1, d)).to_string(), nth(2, d)]))
    }
}

/// `(qid . cm)` for the quote of data label `lbl`: one shared quote per `vec` or finite `f64` label so out-of-line
/// and every inlined `h.const` load the same `eq`-identical object; `pair`/`map` data get one per reference.
pub fn xa_be_x64_data_quote(kind: Val, lbl: Val, payload: Val, cm: Val) -> Val {
    if ((kind == "vec") ||
        ((kind == "f64") &&
            f64p(payload) &&
            xa_be_x64_float_special_bits(f64_to_str(payload)).is_none())) {
        let hit = xa_cmod_quote_lbl_get(lbl, payload, cm);
        if hit.is_none() {
            xa_cmod_add_quote_lbl(lbl, payload, xa_be_x64_norm_qval(payload), cm)
        } else {
            cons(hit, cm)
        }
    } else {
        xa_cmod_add_quote(xa_be_x64_norm_qval(payload), cm)
    }
}

/// Compile each function with the same module facts, while threading updated intern tables and, for raw-ABI leaves,
/// the interprocedural clobber facts (`ipra`, see xa-be-x64-ipra-init) that later call sites in the module reuse. The
/// caller peepholes the returned IR, so checked builds also check that peepholed form (xa-be-x64-final-ir-err).
// local
fn xa_be_x64_compile_mod_loop_facts(funcs: Val, fn_lbl_map: Val, data_map: Val, cmod: Val, fast_ra_p: Val, check_p: Val, target: Val, sv_m: Val, nogc_fns: Val, nhr_ctx: Val, ipra: Val, acc: Val) -> Val {
    if funcs.is_none() {
        xa_air_ok(vec![reverse(acc), cmod])
    } else {
        let res = xa_be_x64_compile_fn_with_facts_ipra(head(funcs), fn_lbl_map, data_map, cmod, fast_ra_p, check_p, target, sv_m, nogc_fns, nhr_ctx, (if ipra.is_none() { None } else { ipra[1] }));
        if al_truthy(&(xa_air_err_p(res))) {
            res
        } else {
            let payload = tail(res);
            let fn_ir = nth(0, payload);
            let cmod1 = nth(1, payload);
            let e = if al_truthy(&(check_p)) {
                xa_be_x64_final_ir_err(xa_air_fn_name(head(funcs)), xa_peephole_for_mod(fn_ir, cmod1), nth(2, payload))
            } else {
                None
            };
            if al_truthy(&(e)) {
                xa_air_err(e)
            } else {
                xa_be_x64_compile_mod_loop_facts(tail(funcs), fn_lbl_map, data_map, cmod1, fast_ra_p, check_p, target, sv_m, nogc_fns, nhr_ctx, xa_be_x64_ipra_record(ipra, head(funcs), fn_ir), cons(xa_be_x64_ipra_align(ipra, head(funcs), fn_ir), acc))
            }
        }
    }
}

/// Starts each raw module leaf that other module functions call on a 32-byte boundary (`align32`, op 191): small hot
/// leaves at a 48 mod 64 start measurably starve the front end; entry points called only from outside stay packed.
pub fn xa_be_x64_ipra_align(ipra: Val, fn_: Val, ir: Val) -> Val {
    if (ipra.is_none() || (!ipra[3].contains_key(xa_air_fn_name(fn_)))) {
        ir
    } else {
        cons(vec![191], ir)
    }
}

/// Compute the GC and no-heap-regs facts once for all functions supplied to the module backend.
pub fn xa_be_x64_compile_mod_loop_tgt_sv(funcs: Val, fn_lbl_map: Val, data_map: Val, cmod: Val, fast_ra_p: Val, check_p: Val, target: Val, sv_m: Val, acc: Val) -> Val {
    let nhr_ctx = xa_be_x64_mk_nhr_ctx(funcs, target);
    xa_be_x64_compile_mod_loop_facts(funcs, xa_be_x64_fpx_label_map(fn_lbl_map), data_map, cmod, fast_ra_p, check_p, target, sv_m, xa_be_x64_compute_nogc_fns(funcs), nhr_ctx, (if al_truthy(&(fast_ra_p)) { None } else { xa_be_x64_ipra_init(funcs, nhr_ctx) }), acc)
}

/// Compile every function in an AIR-L module sequentially using a hoisted target descriptor.
pub fn xa_be_x64_compile_mod_loop_tgt(funcs: Val, fn_lbl_map: Val, data_map: Val, cmod: Val, fast_ra_p: Val, check_p: Val, target: Val, acc: Val) -> Val {
    xa_be_x64_compile_mod_loop_tgt_sv(funcs, fn_lbl_map, data_map, cmod, fast_ra_p, check_p, target, None, acc)
}

/// Compile every function in an AIR-L module sequentially while threading updated cmod intern tables.
pub fn xa_be_x64_compile_mod_loop_opts(funcs: Val, fn_lbl_map: Val, data_map: Val, cmod: Val, fast_ra_p: Val, check_p: Val, acc: Val) -> Val {
    xa_be_x64_compile_mod_loop_tgt_sv(funcs, fn_lbl_map, data_map, cmod, fast_ra_p, check_p, xa_air_ra_target_x64(), xa_be_x64_compute_sv_lbls(funcs, fn_lbl_map), acc)
}

/// Compile a module's function list with post-RA and post-emission checks enabled.
pub fn xa_be_x64_compile_mod_loop(funcs: Val, fn_lbl_map: Val, data_map: Val, cmod: Val, fast_ra_p: Val, acc: Val) -> Val {
    xa_be_x64_compile_mod_loop_opts(funcs, fn_lbl_map, data_map, cmod, fast_ra_p, true, acc)
}

/// Verify and compile an entire AIR-L module to x86-64 IR lists with explicit privilege and check flags.
pub fn xa_be_x64_compile_mod_full_opts(air_l_mod: Val, fn_lbl_map: Val, cmod: Val, fast_ra_p: Val, allow_priv_p: Val, verify_p: Val, check_p: Val) -> Val {
    let vres = if al_truthy(&(verify_p)) {
        xa_air_verify_mod_opts(air_l_mod, allow_priv_p)
    } else {
        vec![true, None]
    };
    if (nth(0, vres)).is_none() {
        xa_air_err(concat("AIR module verification failed: ", xa_be_x64_join_errs(nth(1, vres))))
    } else {
        let dm = xa_be_x64_build_data_map_loop(xa_air_mod_data(air_l_mod), HashMap::new());
        xa_be_x64_compile_mod_loop_opts(xa_air_mod_funcs(air_l_mod), fn_lbl_map, dm, cmod, fast_ra_p, check_p, None)
    }
}

/// Verify and compile an AIR-L module with checks enabled and configurable privileged-op permission.
pub fn xa_be_x64_compile_mod_opts(air_l_mod: Val, fn_lbl_map: Val, cmod: Val, fast_ra_p: Val, allow_priv_p: Val) -> Val {
    xa_be_x64_compile_mod_full_opts(air_l_mod, fn_lbl_map, cmod, fast_ra_p, allow_priv_p, true, true)
}

/// Public entry point to verify and compile a standard (non-privileged) AIR-L module to x86-64 IR.
pub fn xa_be_x64_compile_mod(air_l_mod: Val, fn_lbl_map: Val, cmod: Val, fast_ra_p: Val) -> Val {
    xa_be_x64_compile_mod_opts(air_l_mod, fn_lbl_map, cmod, fast_ra_p, None)
}

/// Emit a verified AIR-L fixture as ELF64 so tests can inspect the module
/// backend (exercising module-wide nogc propagation).
// !caps: (!io !fs-rw)
pub fn xa_be_x64_nogc_fixture_cli() -> Val {
    let args = xa_obj_cli_after_dd(sys_argv());
    let parsed = xa_air_parse_str(read_file(head(args)));
    let md = (if al_truthy(&(xa_air_err_p(parsed))) { panic!("{}", tail(parsed)) } else { tail(parsed) });
    let cm = xa_cmod_new();
    let r = xa_be_x64_compile_mod_opts(md, HashMap::new(), cm, None, true);
    let irs = (if al_truthy(&(xa_air_err_p(r))) { panic!("{}", tail(r)) } else { head(tail(r)) });
    let code = xa_norm_insts(xa_obj_flatten_irs_rev(irs, None));
    let defs = xa_obj_x64_collect_defs(code, HashMap::new());
    let exts = xa_obj_x64_collect_exts(code, defs, HashMap::new(), None);
    let obj = xa_emit_x64_obj_bundle(code, None, 0, None, exts, None);
    xa_obj_write_file(head(tail(args)), xa_obj_elf_emit(obj));
    0
}

/// Compile an AIR-L module form + raw x86-64 driver + data forms into a standalone Linux x86-64 ELF64 binary.
pub fn xa_be_x64_emit_air_raw_elf(forms: Val) -> Val {
    let pr = xa_air_parse_mod(head(forms));
    let unit = if (al_truthy(&(head(pr))) && al_truthy(&(nth(3, forms)))) {
        xa_air_rt_link_fixture(tail(pr))
    } else {
        cons(tail(pr), HashMap::new())
    };
    let cr = if al_truthy(&(head(pr))) {
        xa_be_x64_compile_mod_opts(head(unit), tail(unit), xa_cmod_new(), None, true)
    } else {
        xa_air_err(concat("parse: ", tail(pr).to_string()))
    };
    if al_truthy(&(xa_air_err_p(cr))) {
        panic!("{}", concat("xa-be-x64-emit-air-raw-elf: ", tail(cr).to_string()));
    } else {
        let drv = xa_norm_insts(head(tail(forms)));
        let dat = xa_append_fast(
            xa_norm_insts(nth(2, forms)),
            xa_norm_insts(reverse(xa_cmod_xcmdata(nth(1, tail(cr)))))
        );
        let code = xa_append_fast(drv, xa_norm_insts(xa_obj_flatten_irs_rev(nth(0, tail(cr)), None)));
        xa_emit_elf_packed(code, dat, 0)
    }
}

/// Build the external-symbol map (host runtime name -> absolute address) from the `rt_jit_symtab` alist.
pub fn xa_be_x64_jit_ext_tbl(symalist: Val, tbl: Val) -> Val {
    if symalist.is_none() {
        tbl
    } else {
        let ent = head(symalist);
        xa_be_x64_jit_ext_tbl(tail(symalist), map_put(tbl, head(ent), tail(ent)))
    }
}

/// Seed the assembler's global label table with host symbols not shadowed by a unit-local label, so a forward
/// reference to a local definition can never be pre-bound to a same-named runtime address.
pub fn xa_be_x64_jit_seed_tbl(symalist: Val, local_lbls: Val, tbl: Val) -> Val {
    if symalist.is_none() {
        tbl
    } else {
        let ent = head(symalist);
        xa_be_x64_jit_seed_tbl(tail(symalist), local_lbls, (if local_lbls.contains_key(head(ent)) { tbl } else { xa_lbl_put(head(ent), tail(ent), tbl) }))
    }
}

/// Look up an external host symbol address, failing closed on names missing from `rt_jit_symtab`.
pub fn xa_be_x64_jit_lookup_ext(sym_2: Val, ext_tbl: Val) -> Val {
    let hit = ext_tbl.get(sym_2);
    if hit.is_none() {
        panic!("{}", concat("Unknown x86-64 JIT symbol: ", sym_2.to_string()));
    } else {
        hit
    }
}

/// True iff a rel32/RIP-relative reference from anywhere inside the 32 MiB (+64 KiB) JIT buffer at `jitvbase`
/// reaches `addr` without signed 32-bit displacement overflow.
pub fn xa_be_x64_jit_rel32_safe_p(addr: Val, jitvbase: Val) -> Val {
    (((addr - (jitvbase + 33619968)) >= -2147483648) && ((addr - jitvbase) <= 2147483647))
}

/// Record every string label defined in a normalized IR/data list (numeric labels stay function-local).
pub fn xa_be_x64_jit_collect_lbls(insts: Val, tbl: Val) -> Val {
    if insts.is_none() {
        tbl
    } else {
        let ins = head(insts);
        if (pairp(ins) && (head(ins) == 0) && stringp(nth(1, ins))) {
            xa_be_x64_jit_collect_lbls(tail(insts), map_put(tbl, nth(1, ins), true))
        } else {
            xa_be_x64_jit_collect_lbls(tail(insts), tbl)
        }
    }
}

/// Record the string labels of every normalized function IR in `irs`.
pub fn xa_be_x64_jit_collect_irs_lbls(irs: Val, tbl: Val) -> Val {
    if irs.is_none() {
        tbl
    } else {
        xa_be_x64_jit_collect_irs_lbls(tail(irs), xa_be_x64_jit_collect_lbls(head(irs), tbl))
    }
}

/// Add to `need` every string label that a label-referencing opcode in the normalized list `insts` names and the unit
/// does not define: `jmp`/`jmps`/`call`/`mov-ripr`/`quad-label` keep it in slot 1, `jcc`/`jccs`/`lea-rip`/`mov-rrip`
/// in slot 2 (exactly the forms `xa-be-x64-jit-rw-ins` and `xa-be-x64-jit-rewrite-data` resolve against the host).
pub fn xa_be_x64_jit_need_lbls(insts: Val, local_lbls: Val, need: Val) -> Val {
    if insts.is_none() {
        need
    } else {
        let ins = head(insts);
        let lbl = {
            match head(ins) {
                7 | 8 | 9 | 17 | 47 => {
                    nth(1, ins)
                }
                5 | 6 | 15 | 16 | 180 => {
                    nth(2, ins)
                }
                _ => {
                    None
                }
            }
        };
        xa_be_x64_jit_need_lbls(tail(insts), local_lbls, if (stringp(lbl) && (!local_lbls.contains_key(lbl)) && (!need.contains_key(lbl))) {
            map_put(need, lbl, true)
        } else {
            need
        })
    }
}

/// Collect the external labels referenced by every normalized function IR in `irs`.
pub fn xa_be_x64_jit_need_irs(irs: Val, local_lbls: Val, need: Val) -> Val {
    if irs.is_none() {
        need
    } else {
        xa_be_x64_jit_need_irs(tail(irs), local_lbls, xa_be_x64_jit_need_lbls(head(irs), local_lbls, need))
    }
}

/// Bind the host symbols a unit references to their `rt_jit_symtab` addresses in one pass over the alist. Only names in
/// `need` are inserted (a later duplicate wins, as in a full-table build), so a unit pays one hash probe per host
/// symbol instead of two full 1,100+ entry map builds; the result is both the external table and the assembler seed.
pub fn xa_be_x64_jit_ext_need(symalist: Val, need: Val, tbl: Val) -> Val {
    if symalist.is_none() {
        tbl
    } else {
        let ent = head(symalist);
        xa_be_x64_jit_ext_need(tail(symalist), need, (if need.contains_key(head(ent)) { map_put(tbl, head(ent), tail(ent)) } else { tbl }))
    }
}

/// Normalize every function IR in `irs` to numeric opcodes, preserving order.
pub fn xa_be_x64_jit_norm_irs(irs: Val, acc: Val) -> Val {
    if irs.is_none() {
        reverse(acc)
    } else {
        xa_be_x64_jit_norm_irs(tail(irs), cons(xa_norm_insts(head(irs)), acc))
    }
}

/// External target of a label operand: a string label not defined by the unit itself, else nil.
pub fn xa_be_x64_jit_ext_target(lbl: Val, local_lbls: Val) -> Val {
    if (stringp(lbl) && (!local_lbls.contains_key(lbl))) {
        lbl
    } else {
        None
    }
}

/// Clear the hot and cold code accumulators of an xa-cmod. Plain functions stand in for `xa-cmod-upd` here: that
/// macro is defined in a later module, which the single-pass Stage-0 VM cannot expand inside this file.
pub fn xa_be_x64_cmod_reset_code(mod_: Val) -> Val {
    cons(None, cons(None, tail(tail(mod_))))
}

/// Clear only the hot code accumulator of an xa-cmod, keeping its cold code, id counter, and metadata.
pub fn xa_be_x64_cmod_reset_hot(mod_: Val) -> Val {
    cons(None, tail(mod_))
}

/// Set the pure flag (metadata slot 20) and `xcmo2` (slot 21) of an xa-cmod, as for sandboxed JIT modules.
pub fn xa_be_x64_cmod_set_pure_o2(mod_: Val, o2val: Val) -> Val {
    xa_cmod_with_v(mod_, map_put(map_put(tail(tail(tail(mod_))), 20, true), 21, o2val))
}

/// First veneer id at or after `id` whose `.Ljit_ven_<id>` label collides with no unit-local or external label.
pub fn xa_be_x64_jit_free_ven_id(id: Val, local_lbls: Val, ext_tbl: Val) -> Val {
    let vlbl = concat(".Ljit_ven_", id.to_string());
    if (local_lbls.contains_key(vlbl) || ext_tbl.contains_key(vlbl)) {
        xa_be_x64_jit_free_ven_id(al_wrap((id + 1)), local_lbls, ext_tbl)
    } else {
        id
    }
}

/// Return (label next-id ven-map ven-rev) for the deduplicated register-free far veneer
/// `jmp qword ptr [rip + 2]; ud2; .quad addr` (`FF 25 02 00 00 00 0F 0B` = 796855659068007935 LE + 8-byte addr).
/// Preserves every GPR (including r11 live into rt_tail_guard / rt_tail_guard_chk), flags, and stack.
pub fn xa_be_x64_jit_add_veneer(sym_2: Val, jc: Val, next_id: Val, ven_map: Val, ven_rev: Val) -> Val {
    let hit = ven_map.get(sym_2);
    if (!hit.is_none()) {
        vec![hit, next_id, ven_map, ven_rev]
    } else {
        let addr = xa_be_x64_jit_lookup_ext(sym_2, nth(1, jc));
        let vid = xa_be_x64_jit_free_ven_id(next_id, nth(0, jc), nth(1, jc));
        let vlbl = concat(".Ljit_ven_", vid.to_string());
        let ven_rev2 = cons(vec![46, addr], cons(vec![46, 796855659068007935], cons(vec![0, vlbl], ven_rev)));
        vec![vlbl, al_wrap((vid + 1)), map_put(ven_map, sym_2, vlbl), ven_rev2]
    }
}

/// Rewrite one branch (`op`/`cc` prefix + external `ext`) as a rel32 form when near, else through a far veneer;
/// short rel8 forms are widened since external targets are never within rel8 range.
pub fn xa_be_x64_jit_rw_branch(wop: Val, cc: Val, ext: Val, jc: Val, next_id: Val, ven_map: Val, ven_rev: Val, acc: Val) -> Val {
    let addr = xa_be_x64_jit_lookup_ext(ext, nth(1, jc));
    if al_truthy(&(xa_be_x64_jit_rel32_safe_p(addr, nth(2, jc)))) {
        vec![
            cons((if cc.is_none() { vec![wop, ext] } else { vec![wop, cc, ext] }), acc),
            next_id,
            ven_map,
            ven_rev
        ]
    } else {
        let vr = xa_be_x64_jit_add_veneer(ext, jc, next_id, ven_map, ven_rev);
        let vlbl = nth(0, vr);
        vec![
            cons((if cc.is_none() { vec![wop, vlbl] } else { vec![wop, cc, vlbl] }), acc),
            nth(1, vr),
            nth(2, vr),
            nth(3, vr)
        ]
    }
}

/// Rewrite one normalized instruction against the JIT link context `jc` = (local-lbls ext-tbl jitvbase), returning
/// (acc next-id ven-map ven-rev): far `lea-rip`/`mov-rrip` become `movabs` (+ load), far `mov-ripr` stores go
/// through r11, and external `quad-label` words become absolute quads.
pub fn xa_be_x64_jit_rw_ins(ins: Val, jc: Val, next_id: Val, ven_map: Val, ven_rev: Val, acc: Val) -> Val {
    let op = head(ins);
    let local_lbls = nth(0, jc);
    let ext_tbl = nth(1, jc);
    let jitvbase = nth(2, jc);
    if ((op == 7) || (op == 8) || (op == 9)) {
        let ext = xa_be_x64_jit_ext_target(nth(1, ins), local_lbls);
        if ext.is_none() {
            vec![cons(ins, acc), next_id, ven_map, ven_rev]
        } else {
            xa_be_x64_jit_rw_branch((if (op == 9) { 9 } else { 7 }), None, ext, jc, next_id, ven_map, ven_rev, acc)
        }
    } else if ((op == 5) || (op == 6)) {
        let ext = xa_be_x64_jit_ext_target(nth(2, ins), local_lbls);
        if ext.is_none() {
            vec![cons(ins, acc), next_id, ven_map, ven_rev]
        } else {
            xa_be_x64_jit_rw_branch(5, nth(1, ins), ext, jc, next_id, ven_map, ven_rev, acc)
        }
    } else if ((op == 15) || (op == 16)) {
        let ext = xa_be_x64_jit_ext_target(nth(2, ins), local_lbls);
        if ext.is_none() {
            vec![cons(ins, acc), next_id, ven_map, ven_rev]
        } else {
            let addr = xa_be_x64_jit_lookup_ext(ext, ext_tbl);
            let reg = nth(1, ins);
            if al_truthy(&(xa_be_x64_jit_rel32_safe_p(addr, jitvbase))) {
                vec![cons(ins, acc), next_id, ven_map, ven_rev]
            } else if (op == 15) {
                vec![cons(vec![4, reg, addr], acc), next_id, ven_map, ven_rev]
            } else {
                vec![cons(vec![2, reg, reg, 0], cons(vec![4, reg, addr], acc)), next_id, ven_map, ven_rev]
            }
        }
    } else if (op == 17) {
        let ext = xa_be_x64_jit_ext_target(nth(1, ins), local_lbls);
        if ext.is_none() {
            vec![cons(ins, acc), next_id, ven_map, ven_rev]
        } else {
            let addr = xa_be_x64_jit_lookup_ext(ext, ext_tbl);
            let reg = nth(2, ins);
            if al_truthy(&(xa_be_x64_jit_rel32_safe_p(addr, jitvbase))) {
                vec![cons(ins, acc), next_id, ven_map, ven_rev]
            } else if (reg == 11) {
                panic!("{}", "x86-64 JIT far mov-ripr from r11 unsupported");
            } else {
                vec![cons(vec![3, 11, 0, reg], cons(vec![4, 11, addr], acc)), next_id, ven_map, ven_rev]
            }
        }
    } else if (op == 180) {
        let ext = xa_be_x64_jit_ext_target(nth(2, ins), local_lbls);
        if ext.is_none() {
            vec![cons(ins, acc), next_id, ven_map, ven_rev]
        } else {
            let addr = xa_be_x64_jit_lookup_ext(ext, ext_tbl);
            let reg = nth(1, ins);
            if al_truthy(&(xa_be_x64_jit_rel32_safe_p(addr, jitvbase))) {
                vec![cons(ins, acc), next_id, ven_map, ven_rev]
            } else {
                vec![cons(vec![81, reg, 11, 0], cons(vec![4, 11, addr], acc)), next_id, ven_map, ven_rev]
            }
        }
    } else if (op == 47) {
        let ext = xa_be_x64_jit_ext_target(nth(1, ins), local_lbls);
        if ext.is_none() {
            vec![cons(ins, acc), next_id, ven_map, ven_rev]
        } else {
            vec![cons(vec![46, xa_be_x64_jit_lookup_ext(ext, ext_tbl)], acc), next_id, ven_map, ven_rev]
        }
    } else {
        vec![cons(ins, acc), next_id, ven_map, ven_rev]
    }
}

/// Rewrite normalized function IR, threading veneer state only for opcodes with possible external references.
pub fn xa_be_x64_jit_rw_loop(insts: Val, jc: Val, next_id: Val, ven_map: Val, ven_rev: Val, acc: Val) -> Val {
    if insts.is_none() {
        vec![reverse(acc), next_id, ven_map, ven_rev]
    } else {
        let ins = head(insts);
        match head(ins) {
            5 | 6 | 7 | 8 | 9 | 15 | 16 | 17 | 47 | 180 => {
                let r = xa_be_x64_jit_rw_ins(ins, jc, next_id, ven_map, ven_rev, acc);
                xa_be_x64_jit_rw_loop(tail(insts), jc, nth(1, r), nth(2, r), nth(3, r), nth(0, r))
            }
            _ => {
                xa_be_x64_jit_rw_loop(tail(insts), jc, next_id, ven_map, ven_rev, cons(ins, acc))
            }
        }
    }
}

/// Resolve external `quad-label` words in JIT data to absolute host addresses (all data references are absolute).
pub fn xa_be_x64_jit_rewrite_data(dforms: Val, local_lbls: Val, ext_tbl: Val, acc: Val) -> Val {
    if dforms.is_none() {
        reverse(acc)
    } else {
        let ins = head(dforms);
        let ext = (if (head(ins) == 47) { xa_be_x64_jit_ext_target(nth(1, ins), local_lbls) } else { None });
        xa_be_x64_jit_rewrite_data(tail(dforms), local_lbls, ext_tbl, cons((if ext.is_none() { ins } else { vec![46, xa_be_x64_jit_lookup_ext(ext, ext_tbl)] }), acc))
    }
}

/// Rewrite and stream each function IR into `sst` (per-function numeric label scopes), threading veneer state;
/// returns (sst next-id ven-map ven-rev).
pub fn xa_be_x64_jit_stream_irs(irs: Val, jc: Val, next_id: Val, ven_map: Val, ven_rev: Val, sst: Val) -> Val {
    if irs.is_none() {
        vec![sst, next_id, ven_map, ven_rev]
    } else {
        let rw = xa_be_x64_jit_rw_loop(head(irs), jc, next_id, ven_map, ven_rev, None);
        xa_be_x64_jit_stream_irs(tail(irs), jc, nth(1, rw), nth(2, rw), nth(3, rw), xa_stream_add_fn_ir(nth(0, rw), nth(2, jc), sst))
    }
}

/// Link user, init, and top-level IR plus data into a W^X JIT package at `jitvbase`: user functions precede
/// `xa_init_program` (the backtrace symbolization bound), top-level code and far veneers follow it. The host-symbol
/// table holds only the externals the unit references (per call, so nothing is shared or stale across threads or
/// units); it doubles as the assembler seed since no referenced external is a unit-local label.
pub fn xa_be_x64_emit_jit(u_irs: Val, init_ir: Val, top_irs: Val, udata: Val, symalist: Val, jitvbase: Val) -> Val {
    let u_n = xa_be_x64_jit_norm_irs(u_irs, None);
    let init_n = xa_norm_insts(init_ir);
    let top_n = xa_be_x64_jit_norm_irs(top_irs, None);
    let udata_n = xa_norm_insts(udata);
    let local_lbls = {
        let __th_1 = HashMap::new();
        let __th_2 = xa_be_x64_jit_collect_irs_lbls(u_n, __th_1);
        let __th_3 = xa_be_x64_jit_collect_lbls(init_n, __th_2);
        let __th_4 = xa_be_x64_jit_collect_irs_lbls(top_n, __th_3);
        xa_be_x64_jit_collect_lbls(udata_n, __th_4)
    };
    let need = {
        let __th_1 = HashMap::new();
        let __th_2 = xa_be_x64_jit_need_irs(u_n, local_lbls, __th_1);
        let __th_3 = xa_be_x64_jit_need_lbls(init_n, local_lbls, __th_2);
        let __th_4 = xa_be_x64_jit_need_irs(top_n, local_lbls, __th_3);
        xa_be_x64_jit_need_lbls(udata_n, local_lbls, __th_4)
    };
    let ext_tbl = if (need.len() == 0) {
        HashMap::new()
    } else {
        xa_be_x64_jit_ext_need(symalist, need, HashMap::new())
    };
    let jc = vec![local_lbls, ext_tbl, jitvbase];
    let sst0 = xa_stream_new(0, ext_tbl);
    let r1 = xa_be_x64_jit_stream_irs(u_n, jc, 0, HashMap::new(), None, sst0);
    let r2 = xa_be_x64_jit_stream_irs(vec![init_n], jc, nth(1, r1), nth(2, r1), nth(3, r1), nth(0, r1));
    let r3 = xa_be_x64_jit_stream_irs(top_n, jc, nth(1, r2), nth(2, r2), nth(3, r2), nth(0, r2));
    let ven_rev = nth(3, r3);
    let sst4 = if ven_rev.is_none() {
        nth(0, r3)
    } else {
        xa_stream_add_ir(reverse(ven_rev), jitvbase, nth(0, r3))
    };
    xa_stream_finish_jit(sst4, xa_be_x64_jit_rewrite_data(udata_n, local_lbls, ext_tbl, None), jitvbase)
}

/// Synthesize the JIT unit's `xa_init_program`: frame-sized gs:[504] stack check, sandbox fuel tick, counted frame,
/// symbol/bigint/quote init, the rt_w2s_jit_init_freeze hook (non-sandbox units: a multicore CLI unit's constants go
/// to the perm heap before any top-level form runs), then a call to the post-init top-level function (no standalone
/// const freeze or sandbox-worker skip: those belong to the host binary); returns (cmod . peepholed-ir).
pub fn xa_be_x64_jit_init_program_ir(cmod: Val, top_fn: Val, fn_lbl_map: Val) -> Val {
    let initregs = vec![3, 14, 15];
    let ctx0 = make_xa_fnctx("", "", None, None, 0, 0, None, None, None, None, None, initregs, 0, None);
    let qmod0 = xa_be_x64_cmod_reset_code(cmod);
    let rq = xa_init_quotes_loop(reverse(xa_cmod_xcmquos(qmod0)), ctx0, qmod0);
    let qmod1 = tail(rq);
    let quocode = reverse(xa_cmod_xcmcode(qmod1));
    let smod2 = xa_be_x64_cmod_reset_hot(qmod1);
    let objpfx = xa_cmod_xcmobjpfx(smod2);
    let nslots0 = al_wrap((3 + xa_fnctx_xfcmaxslot(head(rq))));
    let nslots = (if ((nslots0 & 1) == 0) { al_wrap((nslots0 + 1)) } else { nslots0 });
    let sb_p = xa_cmod_sandbox_p(smod2);
    let _sb_fchk = if (al_truthy(&(sb_p)) && (nslots > 4096)) {
        panic!("{}", "Sandbox frame size limit exceeded")
    } else {
        true
    };
    let sg_st = xa_be_x64_emit_stack_guard(
        al_wrap((8 * al_wrap((nslots + 4)))),
        vec![vec![vec![0, "xa_init_program"]], None, smod2]
    );
    let b0 = nth(0, sg_st);
    let smod3 = nth(2, sg_st);
    let b1 = if al_truthy(&(sb_p)) {
        xa_asm(b0, mov_rgs(11, 328), sub_ri(11, 1), mov_gsr(328, 11), jcc("l", "rt_sandbox_fuel_err"))
    } else {
        b0
    };
    let b2 = xa_rt_pro_with(nslots, 0, b1);
    let b3 = xa_init_syms_buf(reverse(xa_cmod_xcmsymord(smod3)), objpfx, b2);
    let b4 = xa_init_bigs_buf(reverse(xa_cmod_xcmbigord(smod3)), objpfx, b3);
    let b5 = xa_rev_prepend(quocode, b4);
    let b5f = (if al_truthy(&(sb_p)) { b5 } else { xa_asm(b5, call("rt_w2s_jit_init_freeze")) });
    let b6 = if xa_cmod_xcmtops(smod3).is_none() {
        b5f
    } else {
        xa_asm(b5f, call(xa_be_x64_fn_lbl(top_fn, fn_lbl_map)))
    };
    let b7 = xa_rt_epi_onto(b6);
    cons(smod3, xa_peephole_for_mod(reverse(b7), smod3))
}

/// Compile AIR-L functions to peepholed x86-64 IR lists one after another (`o2-peep-p`: the AOT O2 peephole used for
/// non-sandbox user code, else the module peephole), threading cmod intern tables; returns (irs . cmod).
pub fn xa_be_x64_jit_compile_irs_seq(funcs: Val, fn_lbl_map: Val, data_map: Val, cmod: Val, fast_ra_p: Val, check_p: Val, o2_peep_p: Val, target: Val, nogc_fns: Val, nhr_ctx: Val, acc: Val) -> Val {
    if funcs.is_none() {
        cons(reverse(acc), cmod)
    } else {
        let res = xa_be_x64_compile_fn_with_facts_nhr(head(funcs), fn_lbl_map, data_map, cmod, fast_ra_p, check_p, target, None, nogc_fns, nhr_ctx);
        if al_truthy(&(xa_air_err_p(res))) {
            panic!("{}", tail(res));
        } else {
            let payload = tail(res);
            let cmod1 = xa_be_x64_cmod_reset_hot(nth(1, payload));
            let ir = nth(0, payload);
            let opt = (if al_truthy(&(o2_peep_p)) { xa_peephole_o2(ir) } else { xa_peephole_for_mod(ir, cmod1) });
            xa_be_x64_jit_compile_irs_seq(tail(funcs), fn_lbl_map, data_map, cmod1, fast_ra_p, check_p, o2_peep_p, target, nogc_fns, nhr_ctx, cons(opt, acc))
        }
    }
}

/// Label-id span reserved for each parallel JIT codegen chunk (chunk k counts up from `id0 + (k+1) * span`), so worker
/// labels never collide; a chunk that would outgrow it fails closed in `xa-be-x64-jit-par-merge`.
pub fn xa_be_x64_jit_par_span() -> Val {
    10000000
}

/// Worker cmod for one chunk: the fork-time module (its intern maps resolve what earlier code interned) with empty code,
/// cold code, intern order lists, quotes and data, and the chunk's private label-id base.
pub fn xa_be_x64_jit_par_cmod(mod_: Val, base_id: Val) -> Val {
    let v = tail(tail(tail(mod_)));
    cons(
        None,
        cons(
            None,
            cons(
                base_id,
                map_put(map_put(map_put(map_put(map_put(v, 7, None), 9, None), 11, None), 12, None), 13, None)
            )
        )
    )
}

/// `pmap-vec` worker: compile one contiguous chunk of functions in order, exactly as the sequential loop would from the
/// fork-time module; returns #(irs symord strord bigord quos data cold base-id final-id), the lists holding only
/// what the chunk added (newest first).
pub fn xa_be_x64_jit_par_chunk(task: Val) -> Val {
    let r = xa_be_x64_jit_compile_irs_seq(al_at(task, 1), al_at(task, 3), al_at(task, 4), al_at(task, 2), al_at(task, 5), al_at(task, 6), al_at(task, 7), xa_air_ra_target_x64(), al_at(task, 8), al_at(task, 9), None);
    let cm = tail(r);
    vec![
        head(r),
        xa_cmod_xcmsymord(cm),
        xa_cmod_xcmstrord(cm),
        xa_cmod_xcmbigord(cm),
        xa_cmod_xcmquos(cm),
        xa_cmod_xcmdata(cm),
        xa_cmod_xcmcold(cm),
        al_at(task, 0),
        xa_cmod_xcmid(cm)
    ]
}

/// Build the contiguous, order-preserving chunk tasks from the chunk lists of `xa-be-x64-jit-par-split`.
pub fn xa_be_x64_jit_par_tasks(chunks: Val, k: Val, id0: Val, cmod: Val, fn_lbl_map: Val, data_map: Val, fast_ra_p: Val, check_p: Val, o2_peep_p: Val, nogc_fns: Val, nhr_ctx: Val, acc: Val) -> Val {
    if chunks.is_none() {
        xa_air_list_to_vec(reverse(acc))
    } else {
        let base = al_wrap((id0 + al_wrap((al_wrap((k + 1)) * xa_be_x64_jit_par_span()))));
        xa_be_x64_jit_par_tasks(tail(chunks), al_wrap((k + 1)), id0, cmod, fn_lbl_map, data_map, fast_ra_p, check_p, o2_peep_p, nogc_fns, nhr_ctx, cons(
            vec![
                base,
                head(chunks),
                xa_be_x64_jit_par_cmod(cmod, base),
                fn_lbl_map,
                data_map,
                fast_ra_p,
                check_p,
                o2_peep_p,
                nogc_fns,
                nhr_ctx
            ],
            acc
        ))
    }
}

/// Codegen cost proxy of one AIR-L function: its instruction count plus one per block.
pub fn xa_be_x64_jit_fn_weight_loop(blks: Val, i: Val, n: Val, acc: Val) -> Val {
    if (i >= n) {
        acc
    } else {
        xa_be_x64_jit_fn_weight_loop(blks, al_wrap((i + 1)), n, al_wrap((acc + al_wrap((1 + xa_air_v_ninsts(xa_air_blk_insts(xa_air_v_blk_at(blks, i))))))))
    }
}

/// Weights of `funcs` in order.
pub fn xa_be_x64_jit_fn_weights(funcs: Val, acc: Val) -> Val {
    if funcs.is_none() {
        reverse(acc)
    } else {
        let blks = xa_air_fn_blocks(head(funcs));
        xa_be_x64_jit_fn_weights(tail(funcs), cons(xa_be_x64_jit_fn_weight_loop(blks, 0, xa_air_v_nblks(blks), 0), acc))
    }
}

/// Index of the first chunk boundary `j*wt/k` (j <= k) that cumulative weight `c` has not reached.
pub fn xa_be_x64_jit_par_next_j(c: Val, k: Val, wt: Val, j: Val) -> Val {
    if ((j < k) && (al_wrap((c * k)) >= al_wrap((j * wt)))) {
        xa_be_x64_jit_par_next_j(c, k, wt, al_wrap((j + 1)))
    } else {
        j
    }
}

/// Cut `funcs` (weights `ws`, total `wt`) into at most `k` contiguous non-empty chunks of about `wt/k` weight each,
/// closing a chunk once the running weight `c` passes the next boundary; deterministic in the input alone.
pub fn xa_be_x64_jit_par_split(funcs: Val, ws: Val, k: Val, wt: Val, c: Val, j: Val, cur: Val, acc: Val) -> Val {
    if funcs.is_none() {
        reverse((if cur.is_none() { acc } else { cons(reverse(cur), acc) }))
    } else {
        let c1 = al_wrap((c + head(ws)));
        let cur1 = cons(head(funcs), cur);
        if ((j < k) && (al_wrap((c1 * k)) >= al_wrap((j * wt)))) {
            xa_be_x64_jit_par_split(tail(funcs), tail(ws), k, wt, c1, xa_be_x64_jit_par_next_j(c1, k, wt, j), None, cons(reverse(cur1), acc))
        } else {
            xa_be_x64_jit_par_split(tail(funcs), tail(ws), k, wt, c1, j, cur1, acc)
        }
    }
}

/// Sum of a weight list.
pub fn xa_be_x64_jit_sum(ws: Val, acc: Val) -> Val {
    if ws.is_none() {
        acc
    } else {
        xa_be_x64_jit_sum(tail(ws), al_wrap((acc + head(ws))))
    }
}

/// Fold one chunk's new intern entries (`fwd`, oldest first) into the module table `tbl` and order list `mord`: a key
/// that an earlier chunk already interned keeps the module's id, and the chunk's label (`pfx` + id) for it is mapped to
/// the module label in `ren`, exactly the dedup a sequential compile performs; returns (tbl mord ren).
pub fn xa_be_x64_jit_par_merge_ord(fwd: Val, pfx: Val, mod_: Val, tbl: Val, mord: Val, ren: Val) -> Val {
    if fwd.is_none() {
        vec![tbl, mord, ren]
    } else {
        let it = head(fwd);
        let hit = xa_sb_get_val(tail(it), tbl);
        if hit.is_none() {
            xa_be_x64_jit_par_merge_ord(tail(fwd), pfx, mod_, xa_sb_put(tail(it), head(it), tbl), cons(it, mord), ren)
        } else {
            xa_be_x64_jit_par_merge_ord(tail(fwd), pfx, mod_, tbl, mord, map_put(ren, xa_obj_sym(pfx, head(it), mod_), xa_obj_sym(pfx, hit, mod_)))
        }
    }
}

/// The renamed label operand of one IR instruction (label-bearing opcodes as in `xa-be-x64-jit-need-lbls`, symbolic or
/// numeric), or nil when it carries no label from `ren`.
pub fn xa_be_x64_jit_par_ren_lbl(ins: Val, ren: Val) -> Val {
    let op = (if numberp(head(ins)) { head(ins) } else { xa_op_id(head(ins)) });
    match op {
        7 | 8 | 9 | 17 | 47 => {
            ren.get(nth(1, ins))
        }
        5 | 6 | 15 | 16 => {
            ren.get(nth(2, ins))
        }
        _ => {
            None
        }
    }
}

/// True when some instruction of `insts` references a label renamed in `ren`.
pub fn xa_be_x64_jit_par_ren_hit_p(insts: Val, ren: Val) -> Val {
    if insts.is_none() {
        None
    } else if (xa_be_x64_jit_par_ren_lbl(head(insts), ren)).is_none() {
        xa_be_x64_jit_par_ren_hit_p(tail(insts), ren)
    } else {
        true
    }
}

/// Rewrite the label operands of `insts` through `ren` (renamed instructions come out in numeric-opcode form).
pub fn xa_be_x64_jit_par_ren_insts(insts: Val, ren: Val, acc: Val) -> Val {
    if insts.is_none() {
        reverse(acc)
    } else {
        let ins = head(insts);
        let nl = xa_be_x64_jit_par_ren_lbl(ins, ren);
        let op = (if numberp(head(ins)) { head(ins) } else { xa_op_id(head(ins)) });
        xa_be_x64_jit_par_ren_insts(tail(insts), ren, cons(
            (if nl.is_none() { ins } else { (if al_truthy(&({
                match op {
                    7 | 8 | 9 | 17 | 47 => {
                        true
                    }
                    _ => {
                        None
                    }
                }
            })) { cons(op, cons(nl, tail(tail(ins)))) } else { cons(op, cons(nth(1, ins), cons(nl, tail(tail(tail(ins)))))) }) }),
            acc
        ))
    }
}

/// Apply `ren` to each function IR of a chunk, copying only the IRs that reference a renamed label.
pub fn xa_be_x64_jit_par_ren_irs(irs: Val, ren: Val, acc: Val) -> Val {
    if irs.is_none() {
        reverse(acc)
    } else {
        xa_be_x64_jit_par_ren_irs(tail(irs), ren, cons(
            if al_truthy(&(xa_be_x64_jit_par_ren_hit_p(head(irs), ren))) {
                xa_be_x64_jit_par_ren_insts(head(irs), ren, None)
            } else {
                head(irs)
            },
            acc
        ))
    }
}

/// Merge chunk results in chunk order into the fork-time module `mod`: intern entries are deduplicated and renamed as
/// above, quotes, data and cold code are prepended chunk by chunk, so the module and every IR match what the
/// sequential loop produces up to label names; returns (irs . cmod) with the id counter past every chunk's span.
pub fn xa_be_x64_jit_par_merge(res_vec: Val, idx: Val, mod_: Val, syms: Val, symord: Val, strs: Val, strord: Val, bigs: Val, bigord: Val, quos: Val, data: Val, cold: Val, irs_rev: Val) -> Val {
    if (idx >= res_vec.len()) {
        let v = tail(tail(tail(mod_)));
        cons(
            reverse(irs_rev),
            cons(
                None,
                cons(
                    cold,
                    cons(
                        al_wrap((xa_cmod_xcmid(mod_) + al_wrap((al_wrap((idx + 1)) * xa_be_x64_jit_par_span())))),
                        map_put(map_put(map_put(map_put(map_put(map_put(map_put(map_put(v, 6, syms), 7, symord), 8, strs), 9, strord), 10, bigs), 11, bigord), 12, quos), 13, data)
                    )
                )
            )
        )
    } else {
        let res = al_at(res_vec, idx);
        if (al_at(res, 8) >= al_wrap((al_at(res, 7) + xa_be_x64_jit_par_span()))) {
            panic!("{}", "x86-64 JIT parallel codegen: chunk label-id span exhausted");
        } else {
            let ms = xa_be_x64_jit_par_merge_ord(reverse(al_at(res, 1)), "xsym_", mod_, syms, symord, HashMap::new());
            let mt = xa_be_x64_jit_par_merge_ord(reverse(al_at(res, 2)), "xstr_", mod_, strs, strord, nth(2, ms));
            let mb = xa_be_x64_jit_par_merge_ord(reverse(al_at(res, 3)), "xbig_", mod_, bigs, bigord, nth(2, mt));
            let ren = nth(2, mb);
            let dup_p = (ren.len() > 0);
            let cirs = if al_truthy(&(dup_p)) {
                xa_be_x64_jit_par_ren_irs(al_at(res, 0), ren, None)
            } else {
                al_at(res, 0)
            };
            let cdata = if al_truthy(&(dup_p)) {
                xa_be_x64_jit_par_ren_insts(al_at(res, 5), ren, None)
            } else {
                al_at(res, 5)
            };
            xa_be_x64_jit_par_merge(res_vec, al_wrap((idx + 1)), mod_, nth(0, ms), nth(1, ms), nth(0, mt), nth(1, mt), nth(0, mb), nth(1, mb), xa_append_fast(al_at(res, 4), quos), xa_append_fast(cdata, data), xa_append_fast(al_at(res, 6), cold), xa_rev_prepend(cirs, irs_rev))
        }
    }
}

/// Compile `n` (>= the parallel threshold) non-sandbox functions as up to `k` weight-balanced contiguous chunks over
/// `pmap-vec` (the pool claims chunks dynamically; the runtime runs them inline inside an `xa-jit-call`, a sandbox or a
/// non-main thread), then merge them deterministically. Quoted data labels are registered on the parent module first,
/// so chunks never build a second quote object for a label another chunk also references.
pub fn xa_be_x64_jit_par_compile_irs(funcs: Val, n: Val, fn_lbl_map: Val, data_map: Val, cmod0: Val, fast_ra_p: Val, check_p: Val, o2_peep_p: Val) -> Val {
    let cmod = xa_cmod_prereg_quote_dm(data_map, cmod0);
    let ws = xa_be_x64_jit_fn_weights(funcs, None);
    let k = xa_be_x64_jit_par_nchunks(n);
    let chunks = xa_be_x64_jit_par_split(funcs, ws, k, xa_be_x64_jit_sum(ws, 0), 0, 1, None, None);
    let tasks = xa_be_x64_jit_par_tasks(chunks, 0, xa_cmod_xcmid(cmod), cmod, fn_lbl_map, data_map, fast_ra_p, check_p, o2_peep_p, xa_be_x64_compute_nogc_fns(funcs), xa_be_x64_mk_nhr_ctx(funcs, xa_air_ra_target_x64()), None);
    let res_vec = pmap_vec(xa_be_x64_jit_par_chunk, tasks);
    xa_be_x64_jit_par_merge(res_vec, 0, cmod, xa_cmod_xcmsyms(cmod), xa_cmod_xcmsymord(cmod), xa_cmod_xcmstrs(cmod), xa_cmod_xcmstrord(cmod), xa_cmod_xcmbigs(cmod), xa_cmod_xcmbigord(cmod), xa_cmod_xcmquos(cmod), xa_cmod_xcmdata(cmod), xa_cmod_xcmcold(cmod), None)
}

/// Chunk count for `n` functions: about three functions per chunk, between 8 and 24, so the 8-thread pool can balance.
pub fn xa_be_x64_jit_par_nchunks(n: Val) -> Val {
    let k = al_wrap(al_div(n, 3));
    if (k < 8) {
        8
    } else if (k > 24) {
        24
    } else {
        k
    }
}

/// Compile AIR-L functions to peepholed x86-64 IR lists, returning (irs . cmod). From 24 functions, non-sandbox units
/// fan out over parallel chunk workers whose deterministic merge yields the sequential loop's IRs and module tables up
/// to label names (so the linked package bytes are identical); sandbox units and smaller lists stay sequential.
pub fn xa_be_x64_jit_compile_irs(funcs: Val, fn_lbl_map: Val, data_map: Val, cmod: Val, fast_ra_p: Val, check_p: Val, o2_peep_p: Val, target: Val, acc: Val) -> Val {
    let n = (if (acc.is_none() && xa_cmod_sandbox_p(cmod).is_none()) { xa_list_len(funcs) } else { 0 });
    if (n >= 24) {
        xa_be_x64_jit_par_compile_irs(funcs, n, fn_lbl_map, data_map, cmod, fast_ra_p, check_p, o2_peep_p)
    } else {
        xa_be_x64_jit_compile_irs_seq(funcs, fn_lbl_map, data_map, cmod, fast_ra_p, check_p, o2_peep_p, target, xa_be_x64_compute_nogc_fns(funcs), xa_be_x64_mk_nhr_ctx(funcs, target), acc)
    }
}

/// Lower a prepared cmod through AIR (full H/L optimization, or verify-only with fast RA and post-RA checks for
/// sandboxes) to x86-64 and link a W^X JIT package; the top-level function and its lifted lambdas are split past
/// `xa_init_program` exactly like the AOT layout so top-level quotes and backtraces behave identically.
pub fn xa_be_x64_compile_jit_from_cmod(cmod0: Val, symalist: Val, jitvbase: Val) -> Val {
    let top_fn = xa_air_pick_top_fn(xa_cmod_xcmfuns(cmod0), 0);
    let fn_lbl_map0 = xa_air_build_fn_lbl_map(cmod0, top_fn);
    let lr = xa_air_l_lower_mod_cmod_opts(cmod0, top_fn, vec!["jit", true, None]);
    let hmod = (if al_truthy(&(xa_air_err_p(lr))) { panic!("{}", tail(lr)) } else { tail(lr) });
    let data_map = xa_air_build_data_map_loop(xa_air_mod_data(hmod), HashMap::new());
    let sb = (!xa_cmod_sandbox_p(cmod0).is_none());
    let lmod = if al_truthy(&(sb)) {
        xa_air_opt_verify_hmod(true, hmod)
    } else {
        xa_air_opt_compile_hmod(None, hmod)
    };
    let lfuncs = xa_air_mod_funcs(lmod);
    let fn_lbl_map = xa_air_reg_lifted_lams_loop(lfuncs, fn_lbl_map0, 0);
    let cmod0b = xa_air_emit_lam_clos(lfuncs, fn_lbl_map, top_fn, cmod0);
    let target = xa_air_ra_target_x64();
    let f_sp = xa_air_split_top_fn(lfuncs, top_fn, xa_cmod_xcmfuns(cmod0b), None, None);
    let upr = xa_be_x64_jit_compile_irs(head(f_sp), fn_lbl_map, data_map, cmod0b, sb, sb, (!al_truthy(&(sb))), target, None);
    let tpr = xa_be_x64_jit_compile_irs(tail(f_sp), fn_lbl_map, data_map, tail(upr), sb, sb, None, target, None);
    let ipr = xa_be_x64_jit_init_program_ir(tail(tpr), top_fn, fn_lbl_map);
    xa_be_x64_emit_jit(head(upr), tail(ipr), head(tpr), xa_build_user_data(head(ipr)), symalist, jitvbase)
}

/// Run the x86-64 JIT front end over raw Alien forms on the whole program (user macros, std prelude, scan, &rest
/// lowering, export uniqueness, function caps, uniqueness, shake, fixparams and type inference), so every checked
/// error is raised before any codegen; returns `(cmod . uforms)` with the user-macro-expanded forms.
// !caps: (!jit !io !try)
pub fn xa_be_x64_jit_frontend(forms: Val) -> Val {
    let upm = xa_expand_user_macros_pm(forms, None, None);
    let uforms = head(upm);
    let mforms = xa_mod_localize_gen_privs(
        xa_prep_forms_with(
            uforms,
            al_or(xa_forms_use_std_p(vec![uforms]), || xa_air_rest_apply_plp_p(uforms))
        ),
        tail(upm)
    );
    let no_tc = xa_cli_no_typecheck_p();
    let strict_tc = xa_cli_strict_types_p();
    let mod0a = xa_cmod_new();
    let mod0 = if (al_truthy(&(no_tc)) || al_truthy(&(strict_tc))) {
        xa_cmod_set_o2(mod0a, vec![None, None, None, xa_cflags_with_tc(None, no_tc, strict_tc)])
    } else {
        mod0a
    };
    let mod1r = xa_scan_top_loop_pre(mforms, mod0);
    let _ffi = xa_ffi_validate_mod(mod1r);
    let mod1 = xa_rstl_lower_cmod(mod1r);
    let mod1s = xa_shake_mod(xa_check_unique_mod(xa_check_fn_caps_mod(xa_check_jit_export_uniq(mod1), None)), None);
    let mod1f = xa_infer_fixparams(mod1s);
    let mod1ty = xa_infer_types_mod(mod1f);
    cons(mod1ty, uforms)
}

/// Compile raw Alien forms (user macros, std prelude, scan, shake, fixparam and type inference) into an x86-64
/// AIR W^X JIT package linked against the host runtime symbols in `symalist`.
// !caps: (!jit !io !try)
pub fn xa_be_x64_compile_jit(forms: Val, symalist: Val, jitvbase: Val) -> Val {
    xa_be_x64_compile_jit_from_cmod(head(xa_be_x64_jit_frontend(forms)), symalist, jitvbase)
}

/// Hardened sandbox front end (AST shape/cost budget, purity, no defmacro, no std redefinition, static caps) that
/// compiles untrusted forms into a fuel-ticked x86-64 AIR W^X JIT package. Macros expand once, under the node
/// budget, and the scan takes that output as is: a second expansion would rerun trait Pass A over its own
/// `__xat_` helpers and reject them. The defmacro expander's scratch unit compiles only the functions its walker and
/// user macros reach (`xa-umac-scratch-shake`), and when its helpers shadow builtins its generated code calls them by
/// their `__xa_b_` aliases (`xa-umac-shield-forms`).
// !caps: !io
pub fn xa_be_x64_compile_jit_sandbox(forms0: Val, symalist: Val, jitvbase: Val, caps: Val) -> Val {
    let forms = xa_norm_vec_lits(forms0);
    let mscratch = xa_macro_scratch_caps_p(caps);
    let _dchk = (if al_truthy(&(mscratch)) { true } else { xa_sbx_check_depth(forms) });
    let _chk = xa_check_no_internal_ops(forms);
    let _pchk = xa_check_pure_syntax(forms);
    let _sbok = (if al_truthy(&(mscratch)) { true } else { xa_sb_validate_ast(forms) });
    let _nchk = xa_mod_chk_nested_modimp(forms);
    let mforms = (if al_truthy(&(xa_mod_has_forms_p(forms))) { xa_expand_modules(forms) } else { forms });
    let _nomac = if al_truthy(&(xa_umac_has_defmacro_p(mforms))) {
        panic!("{}", "defmacro is not supported inside xa-jit-sandbox; pre-expand macros first")
    } else {
        true
    };
    let expanded = xa_expand_macros_lim(mforms, (if al_truthy(&(mscratch)) { 0 } else { 20000 }));
    let _dchk2 = (if al_truthy(&(mscratch)) { true } else { xa_sbx_check_depth(expanded) });
    let _nstd = xa_sb_check_no_std_redef(expanded);
    let snames = xa_prep_shadow_names(expanded, None);
    let uforms = if (al_truthy(&(mscratch)) && (!snames.is_none())) {
        xa_umac_shield_forms(expanded, snames)
    } else {
        expanded
    };
    let stdforms = xa_prep_std_forms_sn(snames);
    let pforms = xa_append_fast(stdforms, uforms);
    let cspec = xa_sandbox_caps_spec(caps);
    let cf = xa_cflags_with_tc(
        vec![None, cspec, true],
        xa_cli_no_typecheck_direct_p(),
        xa_cli_strict_types_direct_p()
    );
    let mod0a = xa_cmod_new();
    let mod0 = xa_be_x64_cmod_set_pure_o2(mod0a, vec![None, None, None, cf]);
    let mod1 = xa_rstl_lower_cmod(xa_scan_top_loop_pre(pforms, mod0));
    let mod1u = xa_check_unique_mod(xa_check_fn_caps_mod(xa_check_jit_export_uniq(mod1), true));
    let mod1s = if al_truthy(&(mscratch)) {
        xa_umac_scratch_shake(mod1u, uforms, stdforms)
    } else {
        xa_shake_mod(mod1u, None)
    };
    let mod1c = xa_check_caps_mod(xa_check_fn_caps_mod(mod1s, true));
    let mod1f = xa_infer_fixparams(mod1c);
    let mod1ty = xa_infer_types_mod(mod1f);
    xa_be_x64_compile_jit_from_cmod(mod1ty, symalist, jitvbase)
}

