// [Alien pure view (rust) | 36 fns, 0 structs | 0 effectful]
// Alien `int` is an exact integer; this Rust view spells it i128 (AlienInt): int arithmetic is checked and
// panics past the i128 range, and an integer literal outside it is a compile error.
pub type AlienInt = i128;
pub fn al_int_add(a: impl Into<AlienInt>, b: impl Into<AlienInt>) -> AlienInt {
    a.into().checked_add(b.into()).expect("Alien int overflow: exceeds the Rust view's i128 range")
}
pub fn al_int_sub(a: impl Into<AlienInt>, b: impl Into<AlienInt>) -> AlienInt {
    a.into().checked_sub(b.into()).expect("Alien int overflow: exceeds the Rust view's i128 range")
}
pub fn al_int_mul(a: impl Into<AlienInt>, b: impl Into<AlienInt>) -> AlienInt {
    a.into().checked_mul(b.into()).expect("Alien int overflow: exceeds the Rust view's i128 range")
}
// Alien `num` is any number: an exact integer or an f64; mixing the two in arithmetic or a comparison panics,
// as Alien raises a type error.
#[derive(Debug, Clone, Copy, PartialEq)]
pub enum AlienNum {
    Int(AlienInt),
    F64(f64),
}
impl From<i32> for AlienNum {
    fn from(x: i32) -> Self {
        AlienNum::Int(x as AlienInt)
    }
}
impl From<i64> for AlienNum {
    fn from(x: i64) -> Self {
        AlienNum::Int(x as AlienInt)
    }
}
impl From<i128> for AlienNum {
    fn from(x: i128) -> Self {
        AlienNum::Int(x)
    }
}
impl From<f64> for AlienNum {
    fn from(x: f64) -> Self {
        AlienNum::F64(x)
    }
}
impl PartialOrd for AlienNum {
    fn partial_cmp(&self, o: &Self) -> Option<std::cmp::Ordering> {
        match (self, o) {
            (AlienNum::Int(a), AlienNum::Int(b)) => a.partial_cmp(b),
            (AlienNum::F64(a), AlienNum::F64(b)) => a.partial_cmp(b),
            _ => panic!("Alien num comparison: cannot mix int and f64"),
        }
    }
}
impl std::fmt::Display for AlienNum {
    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        match self {
            AlienNum::Int(v) => write!(f, "{}", v),
            AlienNum::F64(v) => write!(f, "{:?}", v),
        }
    }
}
pub fn al_num_from<T: Into<AlienNum>>(x: T) -> AlienNum {
    x.into()
}
pub fn al_num_arith(a: AlienNum, b: AlienNum, op: char) -> AlienNum {
    match (a, b) {
        (AlienNum::Int(x), AlienNum::Int(y)) => AlienNum::Int(match op { '+' => al_int_add(x, y), '-' => al_int_sub(x, y), _ => al_int_mul(x, y) }),
        (AlienNum::F64(x), AlienNum::F64(y)) => AlienNum::F64(match op { '+' => x + y, '-' => x - y, _ => x * y }),
        _ => panic!("Alien num arithmetic: cannot mix int and f64 (Alien raises a type error)"),
    }
}
pub fn al_num_add(a: impl Into<AlienNum>, b: impl Into<AlienNum>) -> AlienNum {
    al_num_arith(a.into(), b.into(), '+')
}
impl std::ops::Add for AlienNum {
    type Output = AlienNum;
    fn add(self, o: AlienNum) -> AlienNum {
        al_num_arith(self, o, '+')
    }
}
pub fn al_num_sub(a: impl Into<AlienNum>, b: impl Into<AlienNum>) -> AlienNum {
    al_num_arith(a.into(), b.into(), '-')
}
impl std::ops::Sub for AlienNum {
    type Output = AlienNum;
    fn sub(self, o: AlienNum) -> AlienNum {
        al_num_arith(self, o, '-')
    }
}
pub fn al_num_mul(a: impl Into<AlienNum>, b: impl Into<AlienNum>) -> AlienNum {
    al_num_arith(a.into(), b.into(), '*')
}
impl std::ops::Mul for AlienNum {
    type Output = AlienNum;
    fn mul(self, o: AlienNum) -> AlienNum {
        al_num_arith(self, o, '*')
    }
}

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
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

/// Return true when `rt-tbls` carries the 7th-element `--strict-unpriv` policy flag (slot 5 is Wave-10 `mir-nhr`).
pub fn xav_rt_strict_unpriv_p(rt_tbls: Vec<Val>) -> bool {
    ((xav_list_len(rt_tbls) >= 7) && (!(nth(6, rt_tbls)).is_none()))
}

/// Construct `rt-tbls` with optional Tier B `--strict-unpriv` capability-free policy enabled (slot 5 = placeholder mir-nhr).
pub fn xav_make_rt_tables_opts(strict_unpriv: bool) -> Vec<Val> {
    append(xav_make_rt_tables(), vec![HashMap::new(), strict_unpriv])
}

/// Build the `xjtbl_* -> exact .data slot span` map from a function's 6th-element jump-table slot manifests.
pub fn xav_amir_build_jspan_map(jtbls: Val, acc: XaiStrIntMap) -> XaiStrIntMap {
    if (!pairp(jtbls)) {
        acc
    } else {
        let jt = head(jtbls);
        if (pairp(jt) && stringp(head(jt))) {
            xav_amir_build_jspan_map(tail(jtbls), map_put(acc, head(jt), xav_list_len(tail(jt))))
        } else {
            xav_amir_build_jspan_map(tail(jtbls), acc)
        }
    }
}

/// Delete a single register `r`'s exclusive unsigned upper bound from `(ubnds, um)` in O(1).
pub fn xav_ubnd_del_reg(ubnds: XaiIntIntMap, um: i64, r: i64) -> (XaiIntIntMap, i64) {
    let bit = xav_bitm(r);
    if ((um & bit) == 0) {
        (ubnds, um)
    } else {
        (map_del(ubnds, r), (um & (bit ^ 65535)))
    }
}

/// Delete every register whose bit is set in `kill` from `ubnds`, stopping as soon as `kill` reaches zero.
// local
fn xav_ubnd_del_kill_loop(ubnds: XaiIntIntMap, kill: i64, r: i64) -> XaiIntIntMap {
    if (kill == 0) {
        ubnds
    } else if ((kill & 1) == 0) {
        xav_ubnd_del_kill_loop(ubnds, (kill >> 1), al_wrap((r + 1)))
    } else {
        xav_ubnd_del_kill_loop(map_del(ubnds, r), (kill >> 1), al_wrap((r + 1)))
    }
}

/// Clear all unsigned upper bounds in bitmask `mask` from `(ubnds, um)`, skipping in O(1) when disjoint.
pub fn xav_ubnd_del_mask(ubnds: XaiIntIntMap, um: i64, mask: i64) -> (XaiIntIntMap, i64) {
    let kill = (um & mask);
    if (kill == 0) {
        (ubnds, um)
    } else {
        (xav_ubnd_del_kill_loop(ubnds, kill, 0), (um & (kill ^ 65535)))
    }
}

/// Tighten GPR `r`'s exclusive unsigned upper bound (`0 <= unsigned(r) < u`, `u > 0`) to `min(old, u)`.
pub fn xav_ubnd_tighten(ubnds: XaiIntIntMap, um: i64, r: i64, u: i64) -> (XaiIntIntMap, i64) {
    if ((r < 0) || (r >= 16) || (u <= 0)) {
        (ubnds, um)
    } else {
        let bit = xav_bitm(r);
        if (!((um & bit) == 0)) {
            let old = ubnds.get(r);
            if (u < old) {
                (map_put(ubnds, r, u), um)
            } else {
                (ubnds, um)
            }
        } else {
            (map_put(ubnds, r, u), (um | bit))
        }
    }
}

/// Compare active unsigned upper bounds for bitmask `m` across two maps without generic HAMT NaN scans.
// local
fn xav_ubnd_eq_loop(u1: XaiIntIntMap, u2: XaiIntIntMap, m: i64, r: i64) -> bool {
    if (m == 0) {
        true
    } else if ((m & 1) == 0) {
        xav_ubnd_eq_loop(u1, u2, (m >> 1), al_wrap((r + 1)))
    } else if (u1.get(r) == u2.get(r)) {
        xav_ubnd_eq_loop(u1, u2, (m >> 1), al_wrap((r + 1)))
    } else {
        None
    }
}

/// Fast pointer- and bitmask-first equality for separate `(ubnds, um)` pairs.
pub fn xav_ubnd_eq_p(u1: XaiIntIntMap, m1: i64, u2: XaiIntIntMap, m2: i64) -> bool {
    if (!(m1 == m2)) {
        None
    } else if ((m1 == 0) || al_eq(u1, u2)) {
        true
    } else {
        xav_ubnd_eq_loop(u1, u2, m1, 0)
    }
}

/// Update common keys in `acc` (started from `u1` with dropped keys removed) to `max(u1[r], u2[r])`.
// local
fn xav_ubnd_merge_common(acc: XaiIntIntMap, u2: XaiIntIntMap, common: i64, r: i64) -> XaiIntIntMap {
    if (common == 0) {
        acc
    } else if ((common & 1) == 0) {
        xav_ubnd_merge_common(acc, u2, (common >> 1), al_wrap((r + 1)))
    } else {
        let va = acc.get(r);
        let vb = u2.get(r);
        xav_ubnd_merge_common((if (vb > va) { map_put(acc, r, vb) } else { acc }), u2, (common >> 1), al_wrap((r + 1)))
    }
}

/// Merge two `(ubnds, um)` pairs at a CFG join (`max` on common registers, drop others), keeping `u1` eq when unchanged.
pub fn xav_ubnd_merge(u1: XaiIntIntMap, m1: i64, u2: XaiIntIntMap, m2: i64) -> (XaiIntIntMap, i64) {
    if ((m1 == m2) && al_eq(u1, u2)) {
        (u1, m1)
    } else {
        let common = (m1 & m2);
        if (common == 0) {
            ((if (m1 == 0) { u1 } else { (if (m2 == 0) { u2 } else { HashMap::new() }) }), 0)
        } else {
            let drop = (m1 & (common ^ 65535));
            let u1d = (if (drop == 0) { u1 } else { xav_ubnd_del_kill_loop(u1, drop, 0) });
            (xav_ubnd_merge_common(u1d, u2, common, 0), common)
        }
    }
}

/// Compute `1 << sh` for `sh` in `1..31` (logical right shift upper-bound width for `shr-ri`).
// local
fn xav_ubnd_pow2(sh: i64) -> i64 {
    al_wrap((1 << (sh & 63)))
}

/// Advance per-GPR exclusive unsigned upper bounds `(ubnds, um)` across one MIR instruction.
/// Opcodes verified against `src/xa_ir_asm.aln`: 1=mov-rr, 4=mov-ri, 10=cmp-ri, 13=test-ri (flag-only),
/// 24=sub-rr, 27=xor-rr, 31=and-ri, 35=shr-ri (logical), 36=sar-ri (signed, clears), 141=movzx-rb,
/// 163=xor-rr32. All other GPR writes clear via fail-closed `xav-gpr-write-superset`.
pub fn xav_ubnd_step_inst(ins: Vec<Val>, ubnds: XaiIntIntMap, um: i64) -> (XaiIntIntMap, i64) {
    let op = head(ins);
    match op {
        0 | 5 | 6 | 7 | 8 | 10 | 13 | 21 | 22 | 28 | 60 => {
            (ubnds, um)
        }
        4 => {
            let d = xav_i1(ins);
            let imm = xav_i2(ins);
            if (numberp(imm) && (imm >= 0) && (imm <= 2147483646)) {
                (map_put(ubnds, d, al_wrap((imm + 1))), (um | xav_bitm(d)))
            } else {
                xav_ubnd_del_reg(ubnds, um, d)
            }
        }
        24 | 27 | 163 => {
            let d = xav_i1(ins);
            if (d == xav_i2(ins)) {
                (map_put(ubnds, d, 1), (um | xav_bitm(d)))
            } else {
                xav_ubnd_del_reg(ubnds, um, d)
            }
        }
        1 => {
            let d = xav_i1(ins);
            let s = xav_i2(ins);
            if (!((um & xav_bitm(s)) == 0)) {
                (map_put(ubnds, d, ubnds.get(s)), (um | xav_bitm(d)))
            } else {
                xav_ubnd_del_reg(ubnds, um, d)
            }
        }
        31 => {
            let d = xav_i1(ins);
            let m = xav_i2(ins);
            if (numberp(m) && (m >= 0) && (m <= 2147483646)) {
                (map_put(ubnds, d, al_wrap((m + 1))), (um | xav_bitm(d)))
            } else {
                xav_ubnd_del_reg(ubnds, um, d)
            }
        }
        35 => {
            let d = xav_i1(ins);
            let imm = xav_i2(ins);
            let k = (if numberp(imm) { (imm & 63) } else { 0 });
            if ((k >= 33) && (k <= 63)) {
                (map_put(ubnds, d, xav_ubnd_pow2(al_wrap((64 - k)))), (um | xav_bitm(d)))
            } else {
                xav_ubnd_del_reg(ubnds, um, d)
            }
        }
        141 => {
            let d = xav_i1(ins);
            (map_put(ubnds, d, 256), (um | xav_bitm(d)))
        }
        9 | 59 | 53 => {
            xav_ubnd_del_mask(ubnds, um, 4039)
        }
        _ => {
            if (um == 0) {
                (ubnds, 0)
            } else {
                xav_ubnd_del_mask(ubnds, um, xav_gpr_write_superset(ins))
            }
        }
    }
}

/// Detect an adjacent `cmp-ri r, K` (`op 10`, `0 <= K < 2^31`) immediately followed by an unsigned conditional
/// jump (`op 5|6`, cc in ae/a/b/be/e) ending block `[s, e)` with distinct taken and fallthrough blocks.
/// Returns `(values target-blk reg exclusive-ubnd)`, or `(values -1 -1 0)` when no unsigned bound is proved.
pub fn xav_ubnd_branch_edge(imap: XaiInstVec, s: i64, e: i64, l2b: XaiStrIntMap, fall_blk: i64) -> Val {
    let i0 = al_wrap((e - 1));
    if (i0 < al_wrap((s + 1))) {
        (-1, -1, 0)
    } else {
        let ins0 = al_at(imap, i0);
        let ins1 = al_at(imap, al_wrap((i0 - 1)));
        let op0 = head(ins0);
        let op1 = head(ins1);
        if (!((op1 == 10) &&
            ((op0 == 5) || (op0 == 6)) &&
            numberp(xav_i1(ins1)) &&
            (xav_i1(ins1) >= 0) &&
            (xav_i1(ins1) < 16) &&
            numberp(xav_i2(ins1)) &&
            (xav_i2(ins1) >= 0) &&
            (xav_i2(ins1) <= 2147483646))) {
            (-1, -1, 0)
        } else {
            let r = xav_i1(ins1);
            let k = xav_i2(ins1);
            let cc = xav_i1(ins0);
            let tk = xav_lbl_key(xav_i2(ins0));
            let tblk = (if l2b.contains_key(tk) { l2b.get(tk) } else { -1 });
            if ((tblk < 0) || (tblk == fall_blk)) {
                (-1, -1, 0)
            } else if ((cc == "ae") && (k >= 1)) {
                (fall_blk, r, k)
            } else if (cc == "a") {
                (fall_blk, r, al_wrap((k + 1)))
            } else if ((cc == "b") && (k >= 1)) {
                (tblk, r, k)
            } else if (cc == "be") {
                (tblk, r, al_wrap((k + 1)))
            } else if (cc == "e") {
                (tblk, r, al_wrap((k + 1)))
            } else {
                (-1, -1, 0)
            }
        }
    }
}

/// Apply an unsigned upper-bound refinement `(r < u)` to outgoing edges targeting `tgt-blk`.
pub fn xav_ubnd_mark_edges(edges: XaiEdgeList, tgt_blk: i64, r: i64, u: i64, acc: XaiEdgeList) -> XaiEdgeList {
    if edges.is_none() {
        reverse(acc)
    } else {
        let ed = head(edges);
        let b = head(ed);
        let st = tail(ed);
        if (b == tgt_blk) {
            let (nub, num) = xav_ubnd_tighten(al_at(st, 11), al_at(st, 12), r, u);
            xav_ubnd_mark_edges(tail(edges), tgt_blk, r, u, cons(
                cons(
                    b,
                    xav_amir_mk_st(
                        al_at(st, 0),
                        al_at(st, 1),
                        al_at(st, 2),
                        al_at(st, 3),
                        al_at(st, 4),
                        al_at(st, 5),
                        al_at(st, 6),
                        al_at(st, 7),
                        al_at(st, 8),
                        al_at(st, 9),
                        al_at(st, 10),
                        nub,
                        num
                    )
                ),
                acc
            ))
        } else {
            xav_ubnd_mark_edges(tail(edges), tgt_blk, r, u, cons(ed, acc))
        }
    }
}

/// Locate the index of the `(44 dst base idx)` table-load instruction for a jump-table block ending at `e - 1`,
/// returning `(values load-idx tlbl)` or `(values -1 nil)`.
pub fn xav_amir_jtbl_load_site(imap: XaiInstVec, s: i64, cur: i64, dst_reg: i64, rem: i64) -> Val {
    if ((cur < s) || (rem < 0)) {
        (-1, None)
    } else {
        let ins = al_at(imap, cur);
        let op = head(ins);
        if ((op == 44) && (xav_i1(ins) == dst_reg)) {
            if ((cur > s) && (xav_list_len(ins) == 4)) {
                let i2 = al_at(imap, al_wrap((cur - 1)));
                if ((head(i2) == 15) &&
                    (xav_i1(i2) == xav_i2(ins)) &&
                    stringp(xav_i2(i2)) &&
                    al_truthy(&(xav_amir_user_ns_p(xav_i2(i2), "xjtbl_")))) {
                    (cur, xav_i2(i2))
                } else {
                    (-1, None)
                }
            } else {
                (-1, None)
            }
        } else if ((op == 9) || (op == 59) || (op == 53) || (op == 54) || (op == 55)) {
            (-1, None)
        } else if (!((xav_gpr_write_superset(ins) & xav_bitm(dst_reg)) == 0)) {
            (-1, None)
        } else {
            xav_amir_jtbl_load_site(imap, s, al_wrap((cur - 1)), dst_reg, al_wrap((rem - 1)))
        }
    }
}

/// Verify pre-step at a jump-table `(44 dst base idx)` load that `0 <= unsigned(idx) < span` holds in `st`.
pub fn xav_amir_jtbl_bounds_err(ins: Vec<Val>, st: XaiAmirSt, tlbl: String, span: i64, fn_name: String, idx: i64) -> String {
    let ireg = xav_i3(ins);
    let ubnds = al_at(st, 11);
    let um = al_at(st, 12);
    if (span <= 0) {
        concat(fn_name, "@", idx.to_string(), ": jump-table dispatch ", tlbl, " has non-positive span")
    } else if ((um & xav_bitm(ireg)) == 0) {
        concat(fn_name, "@", idx.to_string(), ": jump-table dispatch ", tlbl, " index ", xav_reg_name(ireg), " not proven in [0, ", span.to_string(), ")")
    } else if (ubnds.get(ireg) > span) {
        concat(fn_name, "@", idx.to_string(), ": jump-table dispatch ", tlbl, " index ", xav_reg_name(ireg), " bound ", ubnds.get(ireg).to_string(), " exceeds table span ", span.to_string())
    } else {
        ""
    }
}

/// Non-prefix runtime lowering/ABI helpers explicitly emitted by AIR/x86-64 lowering for unprivileged user MIR.
/// Dispatches on byte 3 after confirming the "rt_" prefix for O(1) lookup with zero list allocation.
// local
fn xav_amir_rt_core_allow_p(lbl: String) -> bool {
    if (lbl.len() < 6) {
        None
    } else {
        match al_at(lbl, 3) {
            97 => {
                (
                    (lbl == "rt_alloc") ||
                    (
                        (lbl == "rt_alloc_slow") ||
                        (
                            (lbl == "rt_alloc_clo") ||
                            (
                                (lbl == "rt_arena_enter") ||
                                (
                                    (lbl == "rt_arena_exit") ||
                                    (
                                        (lbl == "rt_arena_exit_mv") ||
                                        (
                                            (lbl == "rt_arena_unwind_to") ||
                                            ((lbl == "rt_arena_unwind_to_depth") || ((lbl == "rt_add2") || (lbl == "rt_add2_fold")))
                                        )
                                    )
                                )
                            )
                        )
                    )
                )
            }
            98 => {
                ((lbl == "rt_bad_ret") || (lbl == "rt_big_cmp_abs"))
            }
            99 => {
                (
                    (lbl == "rt_call_clo") ||
                    (
                        (lbl == "rt_call_clo_vec") ||
                        (
                            (lbl == "rt_cmp") ||
                            ((lbl == "rt_cmp_i") || ((lbl == "rt_cstr_to_num") || (lbl == "rt_crc32c_hw")))
                        )
                    )
                )
            }
            100 => {
                ((lbl == "rt_div_zero") || (lbl == "rt_div2"))
            }
            101 => {
                ((lbl == "rt_error") || ((lbl == "rt_equal_bool") || (lbl == "rt_el_core")))
            }
            102 => {
                (
                    (lbl == "rt_fx_ovf") ||
                    (
                        (lbl == "rt_fatal_str") ||
                        (
                            (lbl == "rt_f64_both") ||
                            (
                                (lbl == "rt_f64_box") ||
                                ((lbl == "rt_f64_box_slow") || ((lbl == "rt_f64_to_str_raw") || (lbl == "rt_f64_unbox")))
                            )
                        )
                    )
                )
            }
            103 => {
                (lbl == "rt_gc_oom")
            }
            105 => {
                (lbl == "rt_i64_to_val")
            }
            109 => {
                (
                    (lbl == "rt_mul2") ||
                    ((lbl == "rt_mul2_fold") || ((lbl == "rt_mod2") || (lbl == "rt_map_get_str_range")))
                )
            }
            110 => {
                (lbl == "rt_neg")
            }
            114 => {
                ((lbl == "rt_ryu_ent_mv") || (lbl == "rt_rem_slot"))
            }
            115 => {
                (
                    (lbl == "rt_sandbox_fuel_err") ||
                    (
                        (lbl == "rt_sandbox_tick") ||
                        (
                            (lbl == "rt_sb_cap_err") ||
                            (
                                (lbl == "rt_sb_stack_err") ||
                                (
                                    (lbl == "rt_sub2") ||
                                    (
                                        (lbl == "rt_sub2_fold") ||
                                        (
                                            (lbl == "rt_sha256_blocks_shani") ||
                                            (
                                                (lbl == "rt_slice_chk") ||
                                                (
                                                    (lbl == "rt_str_append2") ||
                                                    (
                                                        (lbl == "rt_str_range_eq") ||
                                                        ((lbl == "rt_str_range_to_str") || (lbl == "rt_str_range_to_sym"))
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
            116 => {
                ((lbl == "rt_tail_guard") || ((lbl == "rt_tail_guard_chk") || (lbl == "rt_type_err")))
            }
            117 => {
                ((lbl == "rt_unwind_return") || (lbl == "rt_u64_to_val"))
            }
            118 => {
                (
                    (lbl == "rt_val_to_i64") ||
                    ((lbl == "rt_val_to_raw_i64") || ((lbl == "rt_vref_f64s") || (lbl == "rt_vref_i64s")))
                )
            }
            119 => {
                (
                    (lbl == "rt_w1d_in_nursery") ||
                    ((lbl == "rt_w1d_vec_writable") || (lbl == "rt_w1d_strbuf_writable"))
                )
            }
            _ => {
                None
            }
        }
    }
}

/// Public ACR runtime entrypoints emitted by `src/xa_acr_pass.aln` for `--acr` user MIR
/// (excludes scheduler/slab/uring/reactor/ctx/tc/desc internals).
// local
fn xav_amir_rt_acr_allow_p(lbl: String) -> bool {
    if (lbl.len() < 10) {
        None
    } else {
        match al_at(lbl, 7) {
            100 => {
                (lbl == "rt_acr_demonitor")
            }
            101 => {
                ((lbl == "rt_acr_exit_signal") || (lbl == "rt_acr_epoll_wait_fd"))
            }
            102 => {
                ((lbl == "rt_acr_future") || (lbl == "rt_acr_force"))
            }
            105 => {
                string_eq_at(lbl, 0, "rt_acr_io_")
            }
            108 => {
                (lbl == "rt_acr_link")
            }
            109 => {
                ((lbl == "rt_acr_monitor") || (lbl == "rt_acr_monotonic_ns"))
            }
            110 => {
                string_eq_at(lbl, 0, "rt_acr_node_")
            }
            112 => {
                (
                    (lbl == "rt_acr_poll") ||
                    (
                        (lbl == "rt_acr_pid_alive") ||
                        (
                            (lbl == "rt_acr_pmap") ||
                            ((lbl == "rt_acr_pmap_vec") || ((lbl == "rt_acr_pfold") || (lbl == "rt_acr_par_run")))
                        )
                    )
                )
            }
            114 => {
                string_eq_at(lbl, 0, "rt_acr_recv")
            }
            115 => {
                (
                    (lbl == "rt_acr_spawn") ||
                    ((lbl == "rt_acr_send") || ((lbl == "rt_acr_send_move") || (lbl == "rt_acr_self")))
                )
            }
            116 => {
                al_or(string_eq_at(lbl, 0, "rt_acr_tcp"), || (lbl == "rt_acr_trap_exit"))
            }
            117 => {
                al_or(
                    string_eq_at(lbl, 0, "rt_acr_udp_"),
                    || al_or(string_eq_at(lbl, 0, "rt_acr_unix_"), || (lbl == "rt_acr_unlink"))
                )
            }
            _ => {
                None
            }
        }
    }
}

/// Tier A fast path for an `rt_*` string already cleared by `internal-unwind-p` and `rt-data-lbl-p`.
// local
fn xav_amir_rt_callable_fast_p(lbl: String) -> bool {
    if al_truthy(&(string_eq_at(lbl, 0, "rt_b_"))) {
        true
    } else if al_truthy(&(xav_trap_label_p(lbl))) {
        true
    } else if al_truthy(&(string_eq_at(lbl, 0, "rt_err_"))) {
        true
    } else if al_truthy(&(string_eq_at(lbl, 0, "rt_prim_"))) {
        true
    } else if al_truthy(&(string_eq_at(lbl, 0, "rt_fbip_"))) {
        true
    } else if al_truthy(&(string_eq_at(lbl, 0, "rt_ffi_"))) {
        true
    } else if al_truthy(&(string_eq_at(lbl, 0, "rt_acr_"))) {
        xav_amir_rt_acr_allow_p(lbl)
    } else {
        xav_amir_rt_core_allow_p(lbl)
    }
}

/// Tier A (default): true when `lbl` is an audited user-callable `rt_*` runtime entrypoint.
/// Rejects all `rt_pal_*`, `rt_gc_run`, `rt_old_alloc`, `rt_w1s_*`, `rt_w2s_*`, `rt_w2p_*`,
/// `rt_acr_reactor_*`, `rt_acr_slab_*`, `rt_acr_uring_*`, `rt_acr_ctx_*`, `rt_lib_*`, `rt_perm_*`,
/// `rt_clone_thread`, `rt_jit_invoke_tramp`, and any uncatalogued runtime symbol.
pub fn xav_amir_rt_callable_p(lbl: Val) -> bool {
    if (!stringp(lbl)) {
        None
    } else if (!(al_truthy(&(string_eq_at(lbl, 0, "rt_"))))) {
        true
    } else if al_truthy(&(xav_amir_internal_unwind_p(lbl))) {
        None
    } else if al_truthy(&(xav_amir_rt_data_lbl_p(lbl))) {
        None
    } else {
        xav_amir_rt_callable_fast_p(lbl)
    }
}

/// True when a `rt_b_*` or `rt_clo_*` suffix names an effectful builtin (IO/FS/Net/Exec/Actors/JIT/FFI).
/// Dispatches on the first byte of `suf` so pure builtins reject in 1-4 prefix checks.
// local
fn xav_amir_effectful_builtin_suffix_p(suf: String) -> bool {
    if (suf.len() == 0) {
        None
    } else {
        match al_at(suf, 0) {
            97 => {
                string_eq_at(suf, 0, "append_file")
            }
            98 => {
                string_eq_at(suf, 0, "bytes_write_file")
            }
            99 => {
                string_eq_at(suf, 0, "cli_args")
            }
            100 => {
                string_eq_at(suf, 0, "demonitor")
            }
            101 => {
                al_or(
                    string_eq_at(suf, 0, "exit_signal"),
                    || al_or(string_eq_at(suf, 0, "eval"), || string_eq_at(suf, 0, "exit"))
                )
            }
            102 => {
                al_or(
                    string_eq_at(suf, 0, "fd_"),
                    || al_or(
                        string_eq_at(suf, 0, "ffi_"),
                        || al_or(string_eq_at(suf, 0, "future"), || string_eq_at(suf, 0, "force"))
                    )
                )
            }
            103 => {
                string_eq_at(suf, 0, "getenv")
            }
            108 => {
                al_or(string_eq_at(suf, 0, "link"), || string_eq_at(suf, 0, "load"))
            }
            109 => {
                al_or(
                    string_eq_at(suf, 0, "mmap_"),
                    || al_or(string_eq_at(suf, 0, "monitor"), || string_eq_at(suf, 0, "monotonic_"))
                )
            }
            110 => {
                string_eq_at(suf, 0, "node_")
            }
            112 => {
                al_or(
                    string_eq_at(suf, 0, "proc_"),
                    || al_or(
                        string_eq_at(suf, 0, "print"),
                        || al_or(
                            string_eq_at(suf, 0, "pid_alive"),
                            || al_or(
                                string_eq_at(suf, 0, "par_run"),
                                || al_or(string_eq_at(suf, 0, "pmap"), || string_eq_at(suf, 0, "pfold"))
                            )
                        )
                    )
                )
            }
            114 => {
                al_or(string_eq_at(suf, 0, "read_"), || string_eq_at(suf, 0, "recv"))
            }
            115 => {
                al_or(
                    string_eq_at(suf, 0, "sys_"),
                    || al_or(
                        string_eq_at(suf, 0, "shm_"),
                        || al_or(
                            string_eq_at(suf, 0, "spawn"),
                            || al_or(
                                string_eq_at(suf, 0, "send"),
                                || al_or(string_eq_at(suf, 0, "self"), || string_eq_at(suf, 0, "sleep"))
                            )
                        )
                    )
                )
            }
            116 => {
                al_or(
                    string_eq_at(suf, 0, "tcp_"),
                    || al_or(string_eq_at(suf, 0, "tcp6_"), || string_eq_at(suf, 0, "trap_exit"))
                )
            }
            117 => {
                al_or(
                    string_eq_at(suf, 0, "udp_"),
                    || al_or(
                        string_eq_at(suf, 0, "unix_"),
                        || al_or(string_eq_at(suf, 0, "uring_"), || string_eq_at(suf, 0, "unlink"))
                    )
                )
            }
            119 => {
                al_or(string_eq_at(suf, 0, "write_"), || string_eq_at(suf, 0, "wall_"))
            }
            120 => {
                al_or(string_eq_at(suf, 0, "xa_jit_"), || string_eq_at(suf, 0, "xa_try"))
            }
            _ => {
                None
            }
        }
    }
}

/// Tier B fast path for an `rt_*` string already cleared by Tier A (`xav-amir-rt-callable-fast-p`).
// local
fn xav_amir_rt_strict_unpriv_fast_p(lbl: String) -> bool {
    if al_truthy(&(string_eq_at(lbl, 0, "rt_b_"))) {
        (!(al_truthy(&(xav_amir_effectful_builtin_suffix_p((&lbl[5..lbl.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */))))))
    } else if al_truthy(&(string_eq_at(lbl, 0, "rt_ffi_"))) {
        None
    } else if al_truthy(&(string_eq_at(lbl, 0, "rt_fbip_ffi_"))) {
        None
    } else if al_truthy(&(string_eq_at(lbl, 0, "rt_acr_"))) {
        None
    } else {
        true
    }
}

/// Tier B (`--strict-unpriv`): true when `lbl` is permitted in capability-free pure unprivileged MIR.
/// Rejects all `rt_ffi_*`, `rt_fbip_ffi_*`, `rt_acr_*`, and effectful `rt_b_*` entrypoints.
pub fn xav_amir_rt_strict_unpriv_p(lbl: Val) -> bool {
    if (!al_truthy(&(xav_amir_rt_callable_p(lbl)))) {
        None
    } else if (!stringp(lbl)) {
        None
    } else if (!(al_truthy(&(string_eq_at(lbl, 0, "rt_"))))) {
        true
    } else {
        xav_amir_rt_strict_unpriv_fast_p(lbl)
    }
}

/// Tier B (`--strict-unpriv`): true when static builtin closure `lbl` (`rt_clo_*`) is pure and may be materialized.
pub fn xav_amir_clo_strict_unpriv_p(lbl: Val) -> bool {
    if (!stringp(lbl)) {
        true
    } else if al_truthy(&(string_eq_at(lbl, 0, "rt_acr_clo_"))) {
        None
    } else if (!(al_truthy(&(string_eq_at(lbl, 0, "rt_clo_"))))) {
        true
    } else {
        (!(al_truthy(&(xav_amir_effectful_builtin_suffix_p((&lbl[7..lbl.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */))))))
    }
}

/// Variadic `(rdi=argc, rsi=argv)` runtime helpers matching `xa-be-x64-rt-variadic-p`.
pub fn xav_amir_rt_variadic_p(lbl: String) -> bool {
    xav_rt_variadic_name_p(lbl)
}

/// Check staged-argument frame window for `(count-reg, base-reg)`: fails closed unless `count-reg` has a proven
/// unsigned upper bound `N = ub - 1`. When `N == 0`, `base-reg` is never dereferenced; when `N > 0`, `base-reg`
/// MUST be a tracked frame pointer at an aligned offset inside the counted GC-slot window `[rbp - 8*(nslots+1) .. rbp - 8)`
/// whose entire non-wrapping footprint `[off .. off + 8*N)` stays strictly below `-8`.
// local
fn xav_amir_staged_window_err(st: XaiAmirSt, cnt_reg: i64, base_reg: i64, tgt: String, fn_name: String, idx: i64) -> String {
    let fpm = al_at(st, 10);
    let ubnds = al_at(st, 11);
    let um = al_at(st, 12);
    let flags = al_at(st, 2);
    let framed = xav_flag_pm(flags, 1);
    let has_pushi = xav_flag_pm(flags, 2);
    let nslots = al_at(st, 1);
    let be = (if (fpm.len() == 0) { None } else { al_map_get_or(fpm, base_reg, None) });
    if ((um & xav_bitm(cnt_reg)) == 0) {
        concat(fn_name, "@", idx.to_string(), ": staged-array count in ", xav_reg_name(cnt_reg), " has no proven upper bound for ", tgt)
    } else {
        let max_cnt = al_wrap((ubnds.get(cnt_reg) - 1));
        if (max_cnt <= 0) {
            ""
        } else if (be.is_none() || (!al_truthy(&(framed))) || (!al_truthy(&(has_pushi))) || (!numberp(be))) {
            concat(fn_name, "@", idx.to_string(), ": staged-array base in ", xav_reg_name(base_reg), " is not a counted frame pointer for ", tgt)
        } else {
            let rbp_off = al_wrap((be + 8));
            let gc_lo = al_wrap((-8 * al_wrap((nslots + 1))));
            if ((rbp_off < gc_lo) || (rbp_off >= -8) || (!((rbp_off & 7) == 0))) {
                concat(fn_name, "@", idx.to_string(), ": staged-array base [rbp", rbp_off.to_string(), "] outside counted GC window for ", tgt)
            } else if (al_wrap((rbp_off + al_wrap((8 * max_cnt)))) > -8) {
                concat(fn_name, "@", idx.to_string(), ": staged-array footprint [rbp", rbp_off.to_string(), " + ", (al_wrap((8 * max_cnt))).to_string(), ") overlaps protected frame header for ", tgt)
            } else {
                ""
            }
        }
    }
}

/// Check one SysV/closure argument register `r` at a call/jmp to `tgt` (or indirect when `tgt` is nil).
// local
fn xav_amir_check_arg_reg(r: i64, fpm: XaiFpMap, tgt: Val, allow_frame_r: i64, allow_elbl_r: i64, allow_tc_r: i64, fn_name: String, idx: i64) -> String {
    let bit = xav_bitm(r);
    if ((!(r == allow_tc_r)) && fpm.contains_key(al_wrap((r + 16)))) {
        concat(fn_name, "@", idx.to_string(), ": thread-context pointer passed in ", xav_reg_name(r), " to ", (if tgt.is_none() { "<indirect>" } else { tgt.to_string() }))
    } else if (!((al_map_get_or(fpm, 36, 0) & bit) == 0)) {
        concat(fn_name, "@", idx.to_string(), ": local code label passed in ", xav_reg_name(r), " to ", (if tgt.is_none() { "<indirect>" } else { tgt.to_string() }))
    } else if ((!(r == allow_elbl_r)) && (!((al_map_get_or(fpm, 37, 0) & bit) == 0))) {
        concat(fn_name, "@", idx.to_string(), ": rip-relative label address passed in ", xav_reg_name(r), " to ", (if tgt.is_none() { "<indirect>" } else { tgt.to_string() }))
    } else if ((!(r == allow_frame_r)) && fpm.contains_key(r)) {
        concat(fn_name, "@", idx.to_string(), ": frame pointer passed in ", xav_reg_name(r), " to ", (if tgt.is_none() { "<indirect>" } else { tgt.to_string() }))
    } else {
        ""
    }
}

/// Check the first `n` SysV GPR argument registers (`rdi, rsi, rdx, rcx, r8, r9`) in exact order with zero list allocation.
// local
fn xav_amir_check_sysv_n(n: i64, fpm: XaiFpMap, tgt: Val, allow_frame_r: i64, allow_elbl_r: i64, allow_tc_r: i64, fn_name: String, idx: i64) -> String {
    if (n <= 0) {
        ""
    } else {
        let e1 = xav_amir_check_arg_reg(7, fpm, tgt, allow_frame_r, allow_elbl_r, allow_tc_r, fn_name, idx);
        if ((!(e1 == "")) || (n <= 1)) {
            e1
        } else {
            let e2 = xav_amir_check_arg_reg(6, fpm, tgt, allow_frame_r, allow_elbl_r, allow_tc_r, fn_name, idx);
            if ((!(e2 == "")) || (n <= 2)) {
                e2
            } else {
                let e3 = xav_amir_check_arg_reg(2, fpm, tgt, allow_frame_r, allow_elbl_r, allow_tc_r, fn_name, idx);
                if ((!(e3 == "")) || (n <= 3)) {
                    e3
                } else {
                    let e4 = xav_amir_check_arg_reg(1, fpm, tgt, allow_frame_r, allow_elbl_r, allow_tc_r, fn_name, idx);
                    if ((!(e4 == "")) || (n <= 4)) {
                        e4
                    } else {
                        let e5 = xav_amir_check_arg_reg(8, fpm, tgt, allow_frame_r, allow_elbl_r, allow_tc_r, fn_name, idx);
                        if ((!(e5 == "")) || (n <= 5)) {
                            e5
                        } else {
                            xav_amir_check_arg_reg(9, fpm, tgt, allow_frame_r, allow_elbl_r, allow_tc_r, fn_name, idx)
                        }
                    }
                }
            }
        }
    }
}

/// Check closure-call argument registers `(7, 6, 2, 10)` in exact order with zero list allocation.
// local
fn xav_amir_check_clo_regs(fpm: XaiFpMap, tgt: Val, allow_frame_r: i64, fn_name: String, idx: i64) -> String {
    let e = xav_amir_check_sysv_n(3, fpm, tgt, allow_frame_r, -1, -1, fn_name, idx);
    if (!(e == "")) {
        e
    } else {
        xav_amir_check_arg_reg(10, fpm, tgt, allow_frame_r, -1, -1, fn_name, idx)
    }
}

/// Check `rt_tail_guard` argument registers `(7, 6, 2, 1, 8, 9, 10, 0, 11)` in exact order with zero list allocation.
// local
fn xav_amir_check_tg_regs(fpm: XaiFpMap, tgt: Val, fn_name: String, idx: i64) -> String {
    let e = xav_amir_check_sysv_n(6, fpm, tgt, -1, 11, -1, fn_name, idx);
    if (!(e == "")) {
        e
    } else {
        let e7 = xav_amir_check_arg_reg(10, fpm, tgt, -1, 11, -1, fn_name, idx);
        if (!(e7 == "")) {
            e7
        } else {
            let e8 = xav_amir_check_arg_reg(0, fpm, tgt, -1, 11, -1, fn_name, idx);
            if (!(e8 == "")) {
                e8
            } else {
                xav_amir_check_arg_reg(11, fpm, tgt, -1, 11, -1, fn_name, idx)
            }
        }
    }
}

/// Exact fixed arity for `rt_b_*` helpers (low char buckets 'a'..'i', mirroring `xa-be-x64-rt-fixed-arity-b-lo`).
// local
fn xav_amir_rt_arity_b_lo(nm: String, c5: i64) -> i64 {
    match c5 {
        97 => {
            if (nm == "rt_b_assoc") {
                2
            } else if (nm == "rt_b_append_file") {
                2
            } else if (nm == "rt_b_at") {
                2
            } else {
                -1
            }
        }
        98 => {
            if ((nm == "rt_b_bytes_byte") ||
                (nm == "rt_b_bytes_u32") ||
                (nm == "rt_b_bytes_u64") ||
                (nm == "rt_b_bytes_concat") ||
                (nm == "rt_b_bytes_crc32c")) {
                1
            } else if ((nm == "rt_b_bytes_u32_at") ||
                (nm == "rt_b_bytes_u64_at") ||
                (nm == "rt_b_bytes_i64_at") ||
                (nm == "rt_b_bytes_u16_at") ||
                (nm == "rt_b_bytes_u56_at") ||
                (nm == "rt_b_bytes_u16be_at") ||
                (nm == "rt_b_bytes_u32be_at") ||
                (nm == "rt_b_bytes_f64_at") ||
                (nm == "rt_b_bytes_f32_at") ||
                (nm == "rt_b_bytes_f64be_at") ||
                (nm == "rt_b_bytes_skip_ws") ||
                (nm == "rt_b_bytes_find_non_ascii") ||
                (nm == "rt_b_bytes_scan_atom")) {
                2
            } else if ((nm == "rt_b_bytes_patch_u32") ||
                (nm == "rt_b_bytes_write_file") ||
                (nm == "rt_b_bytes_find_byte")) {
                3
            } else {
                -1
            }
        }
        99 => {
            if (nm == "rt_b_cons") {
                2
            } else if (nm == "rt_b_char_code_at") {
                2
            } else if (nm == "rt_b_cli_args") {
                0
            } else if ((nm == "rt_b_car") ||
                (nm == "rt_b_cdr") ||
                (nm == "rt_b_cadr") ||
                (nm == "rt_b_cddr") ||
                (nm == "rt_b_caar") ||
                (nm == "rt_b_cdar") ||
                (nm == "rt_b_char_code")) {
                1
            } else {
                -1
            }
        }
        101 => {
            if ((nm == "rt_b_eq") || (nm == "rt_b_equal") || (nm == "rt_b_elt")) {
                2
            } else {
                -1
            }
        }
        102 => {
            if ((nm == "rt_b_functionp") ||
                (nm == "rt_b_futurep") ||
                (nm == "rt_b_f64p") ||
                (nm == "rt_b_f64_vecp") ||
                (nm == "rt_b_f32_vecp") ||
                (nm == "rt_b_f64") ||
                (nm == "rt_b_f64_to_int") ||
                (nm == "rt_b_f64_to_str") ||
                (nm == "rt_b_f64_sqrt") ||
                (nm == "rt_b_format_sexp") ||
                (nm == "rt_b_format_program") ||
                (nm == "rt_b_force") ||
                (nm == "rt_b_future") ||
                (nm == "rt_b_f64_vec_from_list") ||
                (nm == "rt_b_f64_vec_len") ||
                (nm == "rt_b_f64_vec_sum") ||
                (nm == "rt_b_f32_vec_from_list") ||
                (nm == "rt_b_f32_vec_len") ||
                (nm == "rt_b_f32_vec_sum")) {
                1
            } else if ((nm == "rt_b_f64_vec_axpy") || (nm == "rt_b_f64_vec_set") || (nm == "rt_b_f32_vec_set")) {
                3
            } else if (al_truthy(&(xav_str_starts_with_p(nm, "rt_b_fx"))) ||
                al_truthy(&(xav_str_starts_with_p(nm, "rt_b_f64_"))) ||
                al_truthy(&(xav_str_starts_with_p(nm, "rt_b_f32_")))) {
                2
            } else {
                -1
            }
        }
        103 => {
            if ((nm == "rt_b_gt") || (nm == "rt_b_ge") || (nm == "rt_b_get")) {
                2
            } else {
                -1
            }
        }
        104 => {
            if ((nm == "rt_b_hmac_sha256") || (nm == "rt_b_has")) {
                2
            } else {
                -1
            }
        }
        105 => {
            if ((nm == "rt_b_int") ||
                (nm == "rt_b_i64_vecp") ||
                (nm == "rt_b_i32_vecp") ||
                (nm == "rt_b_i64_vec_from_list") ||
                (nm == "rt_b_i64_vec_len") ||
                (nm == "rt_b_i64_vec_sum") ||
                (nm == "rt_b_i32_vec_from_list") ||
                (nm == "rt_b_i32_vec_len") ||
                (nm == "rt_b_i32_vec_sum")) {
                1
            } else if ((nm == "rt_b_i64_vec_set") || (nm == "rt_b_i32_vec_set")) {
                3
            } else if (al_truthy(&(xav_str_starts_with_p(nm, "rt_b_i64_vec_"))) ||
                al_truthy(&(xav_str_starts_with_p(nm, "rt_b_i32_vec_")))) {
                2
            } else {
                -1
            }
        }
        _ => {
            -1
        }
    }
}

/// Exact fixed arity for `rt_b_*` helpers (high char buckets 'l'..'x', mirroring `xa-be-x64-rt-fixed-arity-b-hi`).
// local
fn xav_amir_rt_arity_b_hi(nm: String, c5: i64) -> i64 {
    match c5 {
        108 => {
            if ((nm == "rt_b_len") || (nm == "rt_b_length")) {
                1
            } else if ((nm == "rt_b_lt") || (nm == "rt_b_le")) {
                2
            } else {
                -1
            }
        }
        109 => {
            if (nm == "rt_b_make_map") {
                0
            } else if (nm == "rt_b_monotonic_ns") {
                0
            } else if (nm == "rt_b_map_put") {
                3
            } else if ((nm == "rt_b_mapp") ||
                (nm == "rt_b_map_len") ||
                (nm == "rt_b_map_keys") ||
                (nm == "rt_b_map_from_pairs") ||
                (nm == "rt_b_mmap_file") ||
                (nm == "rt_b_monitor")) {
                1
            } else if ((nm == "rt_b_map_get") ||
                (nm == "rt_b_map_has") ||
                (nm == "rt_b_map_del") ||
                (nm == "rt_b_map_get_raw") ||
                (nm == "rt_b_map_has_raw") ||
                (nm == "rt_b_map_get_sym_raw") ||
                (nm == "rt_b_map_has_sym_raw") ||
                (nm == "rt_b_map_merge") ||
                (nm == "rt_b_member") ||
                (nm == "rt_b_make_pid")) {
                2
            } else {
                -1
            }
        }
        110 => {
            if (nm == "rt_b_nth") {
                2
            } else if ((nm == "rt_b_null") ||
                (nm == "rt_b_not") ||
                (nm == "rt_b_numberp") ||
                (nm == "rt_b_number_to_string")) {
                1
            } else if ((nm == "rt_b_num_eq") || (nm == "rt_b_node_listen")) {
                2
            } else if (nm == "rt_b_node_connect") {
                3
            } else {
                -1
            }
        }
        112 => {
            if (nm == "rt_b_pvec_new") {
                0
            } else if (nm == "rt_b_put") {
                3
            } else if (nm == "rt_b_pfold") {
                4
            } else if ((nm == "rt_b_pairp") ||
                (nm == "rt_b_pidp") ||
                (nm == "rt_b_parse_lisp") ||
                (nm == "rt_b_par_run") ||
                (nm == "rt_b_proc_spawn") ||
                (nm == "rt_b_proc_read_line") ||
                (nm == "rt_b_proc_wait") ||
                (nm == "rt_b_pvecp") ||
                (nm == "rt_b_pvec_len")) {
                1
            } else if ((nm == "rt_b_pmap") ||
                (nm == "rt_b_pmap_vec") ||
                (nm == "rt_b_proc_write") ||
                (nm == "rt_b_pvec_ref") ||
                (nm == "rt_b_pvec_push")) {
                2
            } else {
                -1
            }
        }
        114 => {
            if ((nm == "rt_b_read_line") || (nm == "rt_b_recv") || (nm == "rt_b_recv_stash_take")) {
                0
            } else if ((nm == "rt_b_reverse") ||
                (nm == "rt_b_read_file") ||
                (nm == "rt_b_sys_random_bytes") ||
                (nm == "rt_b_recv_timeout") ||
                (nm == "rt_b_recv_deadline") ||
                (nm == "rt_b_recv_mbox_raw") ||
                (nm == "rt_b_recv_stash_put")) {
                1
            } else {
                -1
            }
        }
        115 => {
            if ((nm == "rt_b_sys_argv") ||
                (nm == "rt_b_sys_time_ns") ||
                (nm == "rt_b_sys_getcwd") ||
                (nm == "rt_b_self") ||
                (nm == "rt_b_strbuf_new")) {
                0
            } else if (nm == "rt_b_sys_fd_write_bytes") {
                4
            } else if ((nm == "rt_b_substring") ||
                (nm == "rt_b_string_eq_at") ||
                (nm == "rt_b_string_find") ||
                (nm == "rt_b_slice") ||
                (nm == "rt_b_shm_ring_call") ||
                (nm == "rt_b_sys_fd_read_ptr") ||
                (nm == "rt_b_sys_fd_read_exact_ptr") ||
                (nm == "rt_b_sys_fd_write_ptr")) {
                3
            } else if ((nm == "rt_b_string_ref") ||
                (nm == "rt_b_string_join") ||
                (nm == "rt_b_spawn") ||
                (nm == "rt_b_send") ||
                (nm == "rt_b_sys_rename") ||
                (nm == "rt_b_sys_exec") ||
                (nm == "rt_b_sys_fd_read_bytes") ||
                (nm == "rt_b_slice_ref") ||
                (nm == "rt_b_slice_eq") ||
                al_truthy(&(xav_str_starts_with_p(nm, "rt_b_strbuf_push_")))) {
                2
            } else if ((nm == "rt_b_symbolp") ||
                (nm == "rt_b_stringp") ||
                (nm == "rt_b_slicep") ||
                (nm == "rt_b_string_length") ||
                (nm == "rt_b_slice_len") ||
                (nm == "rt_b_str") ||
                (nm == "rt_b_sym") ||
                (nm == "rt_b_string_downcase") ||
                (nm == "rt_b_string_to_symbol") ||
                (nm == "rt_b_symbol_to_string") ||
                (nm == "rt_b_string_to_number") ||
                (nm == "rt_b_sha256") ||
                (nm == "rt_b_sys_stat") ||
                (nm == "rt_b_sys_lstat") ||
                (nm == "rt_b_sys_readlink") ||
                (nm == "rt_b_sys_mkdir") ||
                (nm == "rt_b_sys_unlink") ||
                (nm == "rt_b_sys_readdir") ||
                (nm == "rt_b_slice_to_string") ||
                (nm == "rt_b_slice_to_symbol") ||
                (nm == "rt_b_shm_ring_attach") ||
                (nm == "rt_b_shm_ring_close") ||
                (nm == "rt_b_strbuf_len") ||
                (nm == "rt_b_strbuf_to_str")) {
                1
            } else {
                -1
            }
        }
        117 => {
            if ((nm == "rt_b_unix_read_line_bounded") ||
                (nm == "rt_b_unix_write_bounded") ||
                (nm == "rt_b_u8_vec_set") ||
                (nm == "rt_b_u8_vec_find")) {
                3
            } else if ((nm == "rt_b_unix_write") || (nm == "rt_b_u8_vec_make") || (nm == "rt_b_u8_vec_ref")) {
                2
            } else if ((nm == "rt_b_unix_listen") ||
                (nm == "rt_b_unix_accept") ||
                (nm == "rt_b_unix_connect") ||
                (nm == "rt_b_unix_read_line") ||
                (nm == "rt_b_unix_close") ||
                (nm == "rt_b_u8_vecp") ||
                (nm == "rt_b_u8_vec_from_list") ||
                (nm == "rt_b_u8_vec_len") ||
                (nm == "rt_b_u8_vec_sum")) {
                1
            } else {
                -1
            }
        }
        118 => {
            if (nm == "rt_b_vec_ref") {
                2
            } else if (nm == "rt_b_vec_set") {
                3
            } else if ((nm == "rt_b_vecp") || (nm == "rt_b_vec_len")) {
                1
            } else {
                -1
            }
        }
        119 => {
            if (nm == "rt_b_write_stdout") {
                1
            } else if ((nm == "rt_b_write_file") || (nm == "rt_b_write_elf_raw")) {
                2
            } else {
                -1
            }
        }
        120 => {
            if (nm == "rt_b_xa_try") {
                1
            } else if (nm == "rt_b_xa_jit_call") {
                3
            } else {
                -1
            }
        }
        _ => {
            -1
        }
    }
}

/// Return the fixed SysV argument count (`0..6`) for an `rt_*` target (using exact arity tables to avoid
/// false positives on dead scratch registers left by `h.catch.enter` or prior operations).
// local
fn xav_amir_rt_arity(tgt: String) -> i64 {
    if al_truthy(&(xav_trap_label_p(tgt))) {
        0
    } else if ((tgt.len() >= 6) && al_truthy(&(string_eq_at(tgt, 0, "rt_b_")))) {
        let c5 = al_at(tgt, 5);
        let ar = (if (c5 < 108) { xav_amir_rt_arity_b_lo(tgt, c5) } else { xav_amir_rt_arity_b_hi(tgt, c5) });
        if (ar >= 0) {
            ar
        } else {
            6
        }
    } else if ((tgt == "rt_arena_enter") ||
        (tgt == "rt_arena_exit_mv") ||
        (tgt == "rt_sandbox_tick") ||
        (tgt == "rt_acr_poll") ||
        (tgt == "rt_acr_self") ||
        (tgt == "rt_freeze_const_globals") ||
        (tgt == "rt_gc_entry")) {
        0
    } else if ((tgt == "rt_alloc") ||
        (tgt == "rt_alloc_slow") ||
        (tgt == "rt_arena_exit") ||
        (tgt == "rt_tail_guard_chk") ||
        (tgt == "rt_unwind_return") ||
        (tgt == "rt_bad_ret") ||
        (tgt == "rt_w1d_in_nursery") ||
        (tgt == "rt_w1d_vec_writable") ||
        (tgt == "rt_w1d_strbuf_writable") ||
        (tgt == "rt_f64_box") ||
        (tgt == "rt_f64_box_slow") ||
        (tgt == "rt_f64_unbox") ||
        (tgt == "rt_f64_to_str_raw") ||
        (tgt == "rt_i64_to_val") ||
        (tgt == "rt_u64_to_val") ||
        (tgt == "rt_val_to_i64") ||
        (tgt == "rt_val_to_raw_i64") ||
        (tgt == "rt_neg") ||
        (tgt == "rt_fbip_reverse") ||
        (tgt == "rt_ffi_alloc_buf")) {
        1
    } else if ((tgt == "rt_add2") ||
        (tgt == "rt_add2_fold") ||
        (tgt == "rt_sub2") ||
        (tgt == "rt_sub2_fold") ||
        (tgt == "rt_mul2") ||
        (tgt == "rt_mul2_fold") ||
        (tgt == "rt_div2") ||
        (tgt == "rt_mod2") ||
        (tgt == "rt_cmp") ||
        (tgt == "rt_cmp_i") ||
        (tgt == "rt_equal_bool") ||
        (tgt == "rt_str_append2") ||
        (tgt == "rt_rem_slot") ||
        (tgt == "rt_f64_both") ||
        (tgt == "rt_arena_unwind_to_depth") ||
        (tgt == "rt_cstr_to_num") ||
        (tgt == "rt_ffi_free_buf")) {
        2
    } else if ((tgt == "rt_fbip_map_put") ||
        (tgt == "rt_fbip_vec_set") ||
        (tgt == "rt_slice_chk") ||
        (tgt == "rt_str_range_to_str") ||
        (tgt == "rt_str_range_to_sym") ||
        (tgt == "rt_sha256_blocks_shani") ||
        (tgt == "rt_crc32c_hw")) {
        3
    } else if ((tgt == "rt_map_get_str_range") || (tgt == "rt_str_range_eq")) {
        4
    } else {
        6
    }
}

/// Check indirect `call-r` / `jmp-r` target register `treg` for frame-pointer or TC-pointer targets
/// (local code labels in `treg` are already rejected by xav-amir-step-call / xav-amir-step-ctl).
// local
fn xav_amir_check_ind_tgt(treg: i64, fpm: XaiFpMap, fn_name: String, idx: i64) -> String {
    if (fpm.len() == 0) {
        ""
    } else if fpm.contains_key(al_wrap((treg + 16))) {
        concat(fn_name, "@", idx.to_string(), ": forbidden indirect transfer to thread-context pointer in ", xav_reg_name(treg))
    } else if fpm.contains_key(treg) {
        concat(fn_name, "@", idx.to_string(), ": forbidden indirect transfer to frame pointer in ", xav_reg_name(treg))
    } else {
        ""
    }
}

/// Intra-procedural argument provenance check for direct `rt_*` calls/jumps and indirect `call-r`/`jmp-r`.
/// Enforces TC, local-code-label, exact-label, and frame-pointer rules (with audited exceptions for
/// `rt_arena_unwind_to`, `rt_alloc_clo`, `rt_tail_guard`, `rt_call_clo`, and variadic staged arrays).
pub fn xav_amir_call_prov_err(op: i64, tgt: Val, st: XaiAmirSt, fn_name: String, idx: i64) -> String {
    let fpm = al_at(st, 10);
    if ((op == 59) || (op == 60)) {
        if numberp(tgt) {
            xav_amir_check_ind_tgt(tgt, fpm, fn_name, idx)
        } else {
            ""
        }
    } else if ((!stringp(tgt)) || (!(al_truthy(&(string_eq_at(tgt, 0, "rt_")))))) {
        ""
    } else if al_truthy(&(xav_trap_label_p(tgt))) {
        ""
    } else if (tgt == "rt_arena_unwind_to") {
        concat(fn_name, "@", idx.to_string(), ": forbidden standalone call to rt_arena_unwind_to outside verified catch-arena-unwind block")
    } else if (tgt == "rt_call_clo") {
        let we = xav_amir_staged_window_err(st, 6, 2, tgt, fn_name, idx);
        if (!(we == "")) {
            we
        } else if (fpm.len() == 0) {
            ""
        } else {
            xav_amir_check_clo_regs(fpm, tgt, 2, fn_name, idx)
        }
    } else if al_truthy(&(xav_rt_variadic_name_p(tgt))) {
        let we = xav_amir_staged_window_err(st, 7, 6, tgt, fn_name, idx);
        if (!(we == "")) {
            we
        } else if (fpm.len() == 0) {
            ""
        } else {
            xav_amir_check_sysv_n(2, fpm, tgt, 6, -1, -1, fn_name, idx)
        }
    } else if (fpm.len() == 0) {
        ""
    } else if (tgt == "rt_alloc_clo") {
        xav_amir_check_sysv_n(4, fpm, tgt, -1, 7, -1, fn_name, idx)
    } else if (tgt == "rt_tail_guard") {
        xav_amir_check_tg_regs(fpm, tgt, fn_name, idx)
    } else if (tgt == "rt_call_clo_vec") {
        xav_amir_check_clo_regs(fpm, tgt, -1, fn_name, idx)
    } else {
        xav_amir_check_sysv_n(xav_amir_rt_arity(tgt), fpm, tgt, -1, -1, -1, fn_name, idx)
    }
}

