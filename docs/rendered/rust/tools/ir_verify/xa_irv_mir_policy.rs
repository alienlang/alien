// [Alien pure view (rust) | 58 fns, 0 structs | 0 effectful]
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
            if (al_truthy(&(fixnump(imm))) && (imm >= 0) && (imm <= 2147483646)) {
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
            if (al_truthy(&(fixnump(m))) && (m >= 0) && (m <= 2147483646)) {
                (map_put(ubnds, d, al_wrap((m + 1))), (um | xav_bitm(d)))
            } else {
                xav_ubnd_del_reg(ubnds, um, d)
            }
        }
        35 => {
            let d = xav_i1(ins);
            let imm = xav_i2(ins);
            let k = (if al_truthy(&(fixnump(imm))) { (imm & 63) } else { 0 });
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
            al_truthy(&(fixnump(xav_i1(ins1)))) &&
            (xav_i1(ins1) >= 0) &&
            (xav_i1(ins1) < 16) &&
            al_truthy(&(fixnump(xav_i2(ins1)))) &&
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
                        num,
                        al_at(st, 13)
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
/// Dispatches on byte 3 after confirming the "rt_" prefix for O(1) lookup with zero list allocation. Excludes the
/// raw-pointer runtime-internal helpers (rt_call_clo_vec, rt_big_cmp_abs, rt_cstr_to_num, rt_crc32c_hw, rt_el_core,
/// rt_ryu_ent_mv, rt_sha256_blocks_shani, rt_vref_f64s, rt_vref_i64s) and rt_error, which user MIR never calls.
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
                (lbl == "rt_bad_ret")
            }
            99 => {
                ((lbl == "rt_call_clo") || ((lbl == "rt_cmp") || (lbl == "rt_cmp_i")))
            }
            100 => {
                ((lbl == "rt_div_zero") || (lbl == "rt_div2"))
            }
            101 => {
                (lbl == "rt_equal_bool")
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
                (lbl == "rt_rem_slot")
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
            }
            116 => {
                ((lbl == "rt_tail_guard") || ((lbl == "rt_tail_guard_chk") || (lbl == "rt_type_err")))
            }
            117 => {
                ((lbl == "rt_unwind_return") || (lbl == "rt_u64_to_val"))
            }
            118 => {
                ((lbl == "rt_val_to_i64") || (lbl == "rt_val_to_raw_i64"))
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

/// Public ACR runtime entrypoints emitted by `src/xa_acr_pass.aln` for `--acr` user MIR: the exact audited
/// node/recv/tcp names (excluding the internal raw-pointer TCP, node frame, mailbox, scheduler, slab, uring,
/// reactor, ctx, tc and desc helpers such as rt_acr_tcp_read_core or rt_acr_recv_mbox_impl).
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
                ((lbl == "rt_acr_node_connect") || (lbl == "rt_acr_node_listen"))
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
                (
                    (lbl == "rt_acr_recv") ||
                    (
                        (lbl == "rt_acr_recv_timeout") ||
                        (
                            (lbl == "rt_acr_recv_mbox_raw") ||
                            ((lbl == "rt_acr_recv_f64_vec") || (lbl == "rt_acr_recv_i64_vec"))
                        )
                    )
                )
            }
            115 => {
                (
                    (lbl == "rt_acr_spawn") ||
                    ((lbl == "rt_acr_send") || ((lbl == "rt_acr_send_move") || (lbl == "rt_acr_self")))
                )
            }
            116 => {
                (if (lbl == "rt_acr_trap_exit") { true } else { xav_amir_rt_acr_tcp_allow_p(lbl) })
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

/// Exact public ACR TCP entrypoints (IPv4 and IPv6) emitted by `src/xa_acr_pass.aln`.
// local
fn xav_amir_rt_acr_tcp_allow_p(lbl: String) -> bool {
    (
        (lbl == "rt_acr_tcp_accept") ||
        (
            (lbl == "rt_acr_tcp_close") ||
            (
                (lbl == "rt_acr_tcp_connect") ||
                (
                    (lbl == "rt_acr_tcp_listen") ||
                    (
                        (lbl == "rt_acr_tcp_listen_reuseport") ||
                        (
                            (lbl == "rt_acr_tcp_owner_cas") ||
                            (
                                (lbl == "rt_acr_tcp_read") ||
                                (
                                    (lbl == "rt_acr_tcp_sendfile") ||
                                    (
                                        (lbl == "rt_acr_tcp_write") ||
                                        (
                                            (lbl == "rt_acr_tcp6_connect") ||
                                            ((lbl == "rt_acr_tcp6_listen") || (lbl == "rt_acr_tcp6_listen_reuseport"))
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

/// Tier A FFI allowlist: the exact `rt_ffi_*` entrypoints the compiler emits for user MIR (src/xa_comp_mac.aln,
/// src/xa_air_lower*.aln, src/xa_be_x64*.aln), dispatched in O(1) on byte 7, so a new internal FFI helper (`*_raw`,
/// `*_slow`, cleanup, trap or sandbox-cap routines) is never user-callable by accident.
// local
fn xav_amir_rt_ffi_allow_p(lbl: String) -> bool {
    if (lbl.len() < 9) {
        None
    } else {
        match al_at(lbl, 7) {
            97 => {
                (lbl == "rt_ffi_alloc_buf")
            }
            98 => {
                ((lbl == "rt_ffi_bool_to_val") || (lbl == "rt_ffi_box_f64"))
            }
            99 => {
                (
                    (lbl == "rt_ffi_cleanup_pop_one") ||
                    (
                        (lbl == "rt_ffi_cleanup_unwind") ||
                        (
                            (lbl == "rt_ffi_clear_last_err") ||
                            ((lbl == "rt_ffi_copy_at") || (lbl == "rt_ffi_cstr_to_val"))
                        )
                    )
                )
            }
            102 => {
                (
                    (lbl == "rt_ffi_f64_dot_norm_ptr") ||
                    (
                        (lbl == "rt_ffi_f64_dot_ptr") ||
                        ((lbl == "rt_ffi_find_json_special") || (lbl == "rt_ffi_free_buf"))
                    )
                )
            }
            105 => {
                (lbl == "rt_ffi_i64_to_val")
            }
            109 => {
                ((lbl == "rt_ffi_memcpy") || ((lbl == "rt_ffi_memeq") || (lbl == "rt_ffi_memset")))
            }
            110 => {
                (lbl == "rt_ffi_null_ptr")
            }
            112 => {
                (
                    (lbl == "rt_ffi_parse_f64_to") ||
                    ((lbl == "rt_ffi_parse_i64_to") || ((lbl == "rt_ffi_ptr_add") || (lbl == "rt_ffi_ptr_null_p")))
                )
            }
            114 => {
                (
                    (lbl == "rt_ffi_read_bytes") ||
                    (
                        (lbl == "rt_ffi_read_cstr") ||
                        (
                            (lbl == "rt_ffi_read_f64") ||
                            (
                                (lbl == "rt_ffi_read_f64_vec") ||
                                (
                                    (lbl == "rt_ffi_read_f64_vec_into") ||
                                    (
                                        (lbl == "rt_ffi_read_i32") ||
                                        (
                                            (lbl == "rt_ffi_read_i64") ||
                                            (
                                                (lbl == "rt_ffi_read_i64_fx") ||
                                                (
                                                    (lbl == "rt_ffi_read_i64_vec") ||
                                                    (
                                                        (lbl == "rt_ffi_read_leb128_to") ||
                                                        (
                                                            (lbl == "rt_ffi_read_str") ||
                                                            (
                                                                (lbl == "rt_ffi_read_u32") ||
                                                                (
                                                                    (lbl == "rt_ffi_read_u8") ||
                                                                    ((lbl == "rt_ffi_read_zigzag_array") || (lbl == "rt_ffi_read_zigzag_to"))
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
            115 => {
                (
                    (lbl == "rt_ffi_scan_copy_json_str") ||
                    (
                        (lbl == "rt_ffi_secret_alloc") ||
                        (
                            (lbl == "rt_ffi_set_last_err") ||
                            (
                                (lbl == "rt_ffi_set_last_err_val") ||
                                (
                                    (lbl == "rt_ffi_skip_json_ws") ||
                                    ((lbl == "rt_ffi_span_eq") || ((lbl == "rt_ffi_state_get") || (lbl == "rt_ffi_state_set")))
                                )
                            )
                        )
                    )
                )
            }
            117 => {
                (lbl == "rt_ffi_u64_to_val")
            }
            118 => {
                (
                    (lbl == "rt_ffi_val_to_bool") ||
                    (
                        (lbl == "rt_ffi_val_to_cstr_buf") ||
                        (
                            (lbl == "rt_ffi_val_to_f32") ||
                            (
                                (lbl == "rt_ffi_val_to_f64") ||
                                (
                                    (lbl == "rt_ffi_val_to_i32") ||
                                    ((lbl == "rt_ffi_val_to_i64") || ((lbl == "rt_ffi_val_to_u32") || (lbl == "rt_ffi_val_to_u64")))
                                )
                            )
                        )
                    )
                )
            }
            119 => {
                (
                    (lbl == "rt_ffi_write_bytes") ||
                    (
                        (lbl == "rt_ffi_write_f64") ||
                        (
                            (lbl == "rt_ffi_write_f64_vec") ||
                            (
                                (lbl == "rt_ffi_write_i32") ||
                                (
                                    (lbl == "rt_ffi_write_i64") ||
                                    (
                                        (lbl == "rt_ffi_write_i64_vec") ||
                                        (
                                            (lbl == "rt_ffi_write_leb128") ||
                                            (
                                                (lbl == "rt_ffi_write_u8") ||
                                                (
                                                    (lbl == "rt_ffi_write_zigzag") ||
                                                    ((lbl == "rt_ffi_write_zigzag_array") || (lbl == "rt_ffi_write_zigzag_from"))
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
            122 => {
                (lbl == "rt_ffi_zeroize")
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
        xav_amir_rt_ffi_allow_p(lbl)
    } else if al_truthy(&(string_eq_at(lbl, 0, "rt_acr_"))) {
        xav_amir_rt_acr_allow_p(lbl)
    } else {
        xav_amir_rt_core_allow_p(lbl)
    }
}

/// Tier A (default): true when `lbl` is an audited user-callable `rt_*` runtime entrypoint.
/// Rejects all `rt_pal_*`, `rt_gc_run`, `rt_old_alloc`, `rt_w1s_*`, `rt_w2s_*`, `rt_w2p_*`,
/// `rt_acr_reactor_*`, `rt_acr_slab_*`, `rt_acr_uring_*`, `rt_acr_ctx_*`, `rt_lib_*`, `rt_perm_*`,
/// `rt_clone_thread`, `rt_jit_invoke_tramp`, raw internal FFI/ACR/crypto helpers, and any uncatalogued symbol.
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

/// Tier B (`--strict-unpriv`): true when `lbl` names an unverified cross-unit symbol: a label outside `rt_*` and
/// outside this dump's function entries that carries an XAO object prefix, a cross-unit `xfn_`/`xfn:` entry, or a
/// bare exported closure `xclo:<name>` whose `xfn:<name>` this dump does not define.
pub fn xav_amir_strict_cross_unit_lbl_p(lbl: Val, fn_entries: XaiStrSet) -> bool {
    if (!stringp(lbl)) {
        None
    } else if al_truthy(&(string_eq_at(lbl, 0, "rt_"))) {
        None
    } else if fn_entries.contains_key(lbl) {
        None
    } else if (xav_amir_objpfx_len(lbl) > 0) {
        true
    } else if (al_truthy(&(string_eq_at(lbl, 0, "xfn_"))) || al_truthy(&(string_eq_at(lbl, 0, "xfn:")))) {
        true
    } else if al_truthy(&(string_eq_at(lbl, 0, "xclo:"))) {
        (!(fn_entries.contains_key(concat("xfn:", (&lbl[5..lbl.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */)))))
    } else {
        None
    }
}

/// Variadic `(rdi=argc, rsi=argv)` runtime helpers matching `xa-be-x64-rt-variadic-p`.
pub fn xav_amir_rt_variadic_p(lbl: String) -> bool {
    xav_rt_variadic_name_p(lbl)
}

/// True when any 8-byte aligned frame slot in `[lo, hi)` is tagged raw, uninitialized, or a dead call-clobbered spill.
// local
fn xav_amir_staged_slots_bad_p(rslots: XaiRslotsMap, lo: i64, hi: i64) -> bool {
    if (lo >= hi) {
        None
    } else if al_truthy(&({
        let v = xav_rs_get(rslots, lo);
        ((!v.is_none()) && ((!(al_eq(v, sym("nfx")))) && (!(al_eq(v, sym("fx"))))))
    })) {
        true
    } else {
        xav_amir_staged_slots_bad_p(rslots, al_wrap((lo + 8)), hi)
    }
}

/// Check staged-argument frame window for `(count-reg, base-reg)`: fails closed unless `count-reg` has a proven
/// unsigned upper bound `N = ub - 1`. When `N == 0`, `base-reg` is never dereferenced; when `N > 0`, `base-reg`
/// MUST be a tracked frame pointer at an aligned offset inside both the allocated stack `[rsp+8 .. -8)` and the
/// counted GC-slot window `[rbp - 8*(nslots+1) .. rbp - 8)` whose entire footprint `[off .. off + 8*N)` holds
/// initialized tagged values and stays strictly below `-8`.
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
            let end_off = al_wrap((rbp_off + al_wrap((8 * max_cnt))));
            if (rbp_off < al_wrap((al_at(st, 0) + 8))) {
                concat(fn_name, "@", idx.to_string(), ": staged-array base [rbp", rbp_off.to_string(), "] below allocated stack rsp for ", tgt)
            } else if ((rbp_off < gc_lo) || (rbp_off >= -8) || (!((rbp_off & 7) == 0))) {
                concat(fn_name, "@", idx.to_string(), ": staged-array base [rbp", rbp_off.to_string(), "] outside counted GC window for ", tgt)
            } else if (end_off > -8) {
                concat(fn_name, "@", idx.to_string(), ": staged-array footprint [rbp", rbp_off.to_string(), " + ", (al_wrap((8 * max_cnt))).to_string(), ") overlaps protected frame header for ", tgt)
            } else if al_truthy(&(xav_amir_staged_slots_bad_p(al_at(st, 6), rbp_off, end_off))) {
                concat(fn_name, "@", idx.to_string(), ": staged-array footprint [rbp", rbp_off.to_string(), "..", end_off.to_string(), ") contains raw/uninit slot for ", tgt)
            } else {
                ""
            }
        }
    }
}

/// Check one SysV/closure argument register `r` at a call/jmp to `tgt` (or indirect when `tgt` is nil).
// local
fn xav_amir_check_arg_reg(r: i64, fpm: XaiFpMap, dm: i64, tgt: Val, allow_frame_r: i64, allow_elbl_r: i64, allow_tc_r: i64, fn_name: String, idx: i64) -> String {
    let bit = xav_bitm(r);
    if ((!(r == allow_tc_r)) && fpm.contains_key(al_wrap((r + 16)))) {
        concat(fn_name, "@", idx.to_string(), ": thread-context pointer passed in ", xav_reg_name(r), " to ", (if tgt.is_none() { "<indirect>" } else { tgt.to_string() }))
    } else if (!((al_map_get_or(fpm, 36, 0) & bit) == 0)) {
        concat(fn_name, "@", idx.to_string(), ": local code label passed in ", xav_reg_name(r), " to ", (if tgt.is_none() { "<indirect>" } else { tgt.to_string() }))
    } else if ((!(r == allow_elbl_r)) && (!((al_map_get_or(fpm, 37, 0) & bit) == 0))) {
        concat(fn_name, "@", idx.to_string(), ": rip-relative label address passed in ", xav_reg_name(r), " to ", (if tgt.is_none() { "<indirect>" } else { tgt.to_string() }))
    } else if ((!(r == allow_frame_r)) && fpm.contains_key(r)) {
        concat(fn_name, "@", idx.to_string(), ": frame pointer passed in ", xav_reg_name(r), " to ", (if tgt.is_none() { "<indirect>" } else { tgt.to_string() }))
    } else if ((!((dm & bit) == 0)) && al_truthy(&(xav_amir_clob_arg_checked_p(tgt, r)))) {
        concat(fn_name, "@", idx.to_string(), ": call-clobbered register passed in ", xav_reg_name(r), " to ", tgt.to_string())
    } else {
        ""
    }
}

/// True when a call-clobbered dead register (state slot 13) in `r` must be rejected at a transfer to `tgt`: every
/// direct target but an indirect one (`nil`, whose arity is unknown), the published multi-value return registers
/// (checked through the slot-13 publication bad flag instead), r10 of rt_call_clo (an output there) and the
/// forwarded argument registers of rt_tail_guard (checked against the tail callee, xav-amir-tg-clob-err).
// local
fn xav_amir_clob_arg_checked_p(tgt: Val, r: i64) -> bool {
    if tgt.is_none() {
        None
    } else if (tgt == "<mv-return>") {
        None
    } else if (tgt == "rt_call_clo") {
        (!(r == 10))
    } else if (tgt == "rt_tail_guard") {
        (r == 11)
    } else {
        true
    }
}

/// Check every GPR set in `mask` (ascending register order) at a transfer to `tgt` with xav-amir-check-arg-reg.
pub fn xav_amir_check_mask_regs(mask: i64, r: i64, fpm: XaiFpMap, dm: i64, tgt: Val, allow_frame_r: i64, allow_elbl_r: i64, allow_tc_r: i64, fn_name: String, idx: i64) -> String {
    if ((mask == 0) || (r >= 16)) {
        ""
    } else if ((mask & 1) == 0) {
        xav_amir_check_mask_regs((mask >> 1), al_wrap((r + 1)), fpm, dm, tgt, allow_frame_r, allow_elbl_r, allow_tc_r, fn_name, idx)
    } else {
        let e = xav_amir_check_arg_reg(r, fpm, dm, tgt, allow_frame_r, allow_elbl_r, allow_tc_r, fn_name, idx);
        if (!(e == "")) {
            e
        } else {
            xav_amir_check_mask_regs((mask >> 1), al_wrap((r + 1)), fpm, dm, tgt, allow_frame_r, allow_elbl_r, allow_tc_r, fn_name, idx)
        }
    }
}

/// Check the first `n` SysV GPR argument registers (`rdi, rsi, rdx, rcx, r8, r9`) in exact order with zero list allocation.
// local
fn xav_amir_check_sysv_n(n: i64, fpm: XaiFpMap, dm: i64, tgt: Val, allow_frame_r: i64, allow_elbl_r: i64, allow_tc_r: i64, fn_name: String, idx: i64) -> String {
    if (n <= 0) {
        ""
    } else {
        let e1 = xav_amir_check_arg_reg(7, fpm, dm, tgt, allow_frame_r, allow_elbl_r, allow_tc_r, fn_name, idx);
        if ((!(e1 == "")) || (n <= 1)) {
            e1
        } else {
            let e2 = xav_amir_check_arg_reg(6, fpm, dm, tgt, allow_frame_r, allow_elbl_r, allow_tc_r, fn_name, idx);
            if ((!(e2 == "")) || (n <= 2)) {
                e2
            } else {
                let e3 = xav_amir_check_arg_reg(2, fpm, dm, tgt, allow_frame_r, allow_elbl_r, allow_tc_r, fn_name, idx);
                if ((!(e3 == "")) || (n <= 3)) {
                    e3
                } else {
                    let e4 = xav_amir_check_arg_reg(1, fpm, dm, tgt, allow_frame_r, allow_elbl_r, allow_tc_r, fn_name, idx);
                    if ((!(e4 == "")) || (n <= 4)) {
                        e4
                    } else {
                        let e5 = xav_amir_check_arg_reg(8, fpm, dm, tgt, allow_frame_r, allow_elbl_r, allow_tc_r, fn_name, idx);
                        if ((!(e5 == "")) || (n <= 5)) {
                            e5
                        } else {
                            xav_amir_check_arg_reg(9, fpm, dm, tgt, allow_frame_r, allow_elbl_r, allow_tc_r, fn_name, idx)
                        }
                    }
                }
            }
        }
    }
}

/// Check closure-call argument registers `(7, 6, 2, 10)` in exact order with zero list allocation.
// local
fn xav_amir_check_clo_regs(fpm: XaiFpMap, dm: i64, tgt: Val, allow_frame_r: i64, fn_name: String, idx: i64) -> String {
    let e = xav_amir_check_sysv_n(3, fpm, dm, tgt, allow_frame_r, -1, -1, fn_name, idx);
    if (!(e == "")) {
        e
    } else {
        xav_amir_check_arg_reg(10, fpm, dm, tgt, allow_frame_r, -1, -1, fn_name, idx)
    }
}

/// Check `rt_tail_guard` argument registers `(7, 6, 2, 1, 8, 9, 10, 0, 11)` in exact order with zero list allocation.
// local
fn xav_amir_check_tg_regs(fpm: XaiFpMap, dm: i64, tgt: Val, fn_name: String, idx: i64) -> String {
    let e = xav_amir_check_sysv_n(6, fpm, dm, tgt, -1, 11, -1, fn_name, idx);
    if (!(e == "")) {
        e
    } else {
        let e7 = xav_amir_check_arg_reg(10, fpm, dm, tgt, -1, 11, -1, fn_name, idx);
        if (!(e7 == "")) {
            e7
        } else {
            let e8 = xav_amir_check_arg_reg(0, fpm, dm, tgt, -1, 11, -1, fn_name, idx);
            if (!(e8 == "")) {
                e8
            } else {
                xav_amir_check_arg_reg(11, fpm, dm, tgt, -1, 11, -1, fn_name, idx)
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
                (nm == "rt_b_bits_to_f64") ||
                (nm == "rt_b_bytes_ascii_upcase") ||
                (nm == "rt_b_bytes_ascii_downcase") ||
                (nm == "rt_b_bytes_keccak_f1600") ||
                (nm == "rt_b_bytes_sha512") ||
                (nm == "rt_b_bytes_sha384")) {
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
                (nm == "rt_b_bytes_scan_atom") ||
                (nm == "rt_b_bytes_aes128_ecb_block")) {
                2
            } else if ((nm == "rt_b_bytes_patch_u32") ||
                (nm == "rt_b_bytes_write_file") ||
                (nm == "rt_b_bytes_find_byte") ||
                (nm == "rt_b_bytes_find_json_special") ||
                (nm == "rt_b_bytes_skip_json_ws") ||
                (nm == "rt_b_bytes_from_tvec") ||
                (nm == "rt_b_bytes_to_i64_vec") ||
                (nm == "rt_b_bytes_to_f64_vec") ||
                (nm == "rt_b_bytes_to_i32_vec") ||
                (nm == "rt_b_bytes_to_f32_vec") ||
                (nm == "rt_b_bytes_crc32c") ||
                (nm == "rt_b_bytes_keccak_absorb")) {
                3
            } else if ((nm == "rt_b_bytes_find_byte_in") ||
                (nm == "rt_b_bytes_xxh32") ||
                (nm == "rt_b_bytes_xxh64") ||
                (nm == "rt_b_bytes_xxh64_low") ||
                (nm == "rt_b_bytes_aes128_gcm_seal") ||
                (nm == "rt_b_bytes_aes128_gcm_open") ||
                (nm == "rt_b_bytes_aes256_gcm_seal") ||
                (nm == "rt_b_bytes_aes256_gcm_open") ||
                (nm == "rt_b_bytes_chacha20_poly1305_seal") ||
                (nm == "rt_b_bytes_chacha20_poly1305_open") ||
                (nm == "rt_b_bytes_keccak_sponge")) {
                4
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
            } else if ((nm == "rt_b_crc32c_str") || (nm == "rt_b_crc32c_u8_vec")) {
                4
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
                (nm == "rt_b_fixnump") ||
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
                (nm == "rt_b_f64_vec_sum_u") ||
                (nm == "rt_b_f32_vec_from_list") ||
                (nm == "rt_b_f32_vec_len") ||
                (nm == "rt_b_f32_vec_sum") ||
                (nm == "rt_b_f64_to_bits")) {
                1
            } else if ((nm == "rt_b_f64_vec_axpy") ||
                (nm == "rt_b_f64_vec_set") ||
                (nm == "rt_b_f32_vec_set") ||
                (nm == "rt_b_f64_beam_sort") ||
                (nm == "rt_b_f64_vec_dot_sel") ||
                (nm == "rt_b_f64_vec_mul_add1")) {
                3
            } else if al_truthy(&(xav_str_starts_with_p(nm, "rt_b_fd_"))) {
                xav_amir_rt_arity_fd(nm)
            } else if ((nm == "rt_b_f64_beam_reset") || (nm == "rt_b_f64_vec_mask_dot")) {
                4
            } else if ((nm == "rt_b_f64_vec_filter_sel") ||
                (nm == "rt_b_f64_vec_scatter_add") ||
                (nm == "rt_b_f32_vec_dot_at")) {
                5
            } else if ((nm == "rt_b_f64_beam_merge") ||
                (nm == "rt_b_f64_vec_mask_filter") ||
                (nm == "rt_b_f64_vec_scatter_add2") ||
                (nm == "rt_b_f32_beam_search") ||
                (nm == "rt_b_f32_beam_step") ||
                (nm == "rt_b_f32_vec_dot_batch") ||
                (nm == "rt_b_f32_vec_dot_rows") ||
                (nm == "rt_b_f32_vec_rng_select")) {
                6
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
            } else if ((nm == "rt_b_i32_vec_filter_sel") ||
                (nm == "rt_b_i32_vec_hist") ||
                (nm == "rt_b_i64_vec_radix_part8") ||
                (nm == "rt_b_i64_vec_hash_sum") ||
                (nm == "rt_b_i64_vec_ntt")) {
                4
            } else if ((nm == "rt_b_i32_vec_mask_range") || (nm == "rt_b_i32_vec_filter_range")) {
                5
            } else if (nm == "rt_b_i32_vec_pack_cond") {
                6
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

/// Exact SysV GPR arity (or -1) of the `rt_b_fd_*` file-descriptor and mmap helpers (`src/xa_air_rt_w1_fd.aln`,
/// `src/xa_air_rt_w1_uring.aln`), so a call reads exactly its argument registers rather than all six.
// local
fn xav_amir_rt_arity_fd(nm: String) -> i64 {
    if ((nm == "rt_b_fd_close") ||
        (nm == "rt_b_fd_size") ||
        (nm == "rt_b_fd_fdatasync") ||
        (nm == "rt_b_fd_fsync_dir") ||
        (nm == "rt_b_fd_munmap") ||
        (nm == "rt_b_fd_mmap_len")) {
        1
    } else if ((nm == "rt_b_fd_write_append") ||
        (nm == "rt_b_fd_ftruncate") ||
        (nm == "rt_b_fd_flock") ||
        (nm == "rt_b_fd_mmap_read_i64")) {
        2
    } else if ((nm == "rt_b_fd_open") ||
        (nm == "rt_b_fd_pread") ||
        (nm == "rt_b_fd_pwrite") ||
        (nm == "rt_b_fd_pread_u8") ||
        (nm == "rt_b_fd_fallocate") ||
        (nm == "rt_b_fd_fallocate_keep_size") ||
        (nm == "rt_b_fd_mmap_ro") ||
        (nm == "rt_b_fd_mmap_read_u8") ||
        (nm == "rt_b_fd_mmap_read_i64_vec") ||
        (nm == "rt_b_fd_mmap_read_f64_vec") ||
        (nm == "rt_b_fd_mmap_read_i32_vec") ||
        (nm == "rt_b_fd_mmap_read_f32_vec")) {
        3
    } else if (nm == "rt_b_fd_pwrite_u8") {
        5
    } else {
        -1
    }
}

/// Exact fixed arity for `rt_b_*` helpers (high char buckets 'l'..'x', mirroring `xa-be-x64-rt-fixed-arity-b-hi`).
// local
fn xav_amir_rt_arity_b_hi(nm: String, c5: i64) -> i64 {
    match c5 {
        108 => {
            if ((nm == "rt_b_len") || (nm == "rt_b_length") || (nm == "rt_b_list_to_vec")) {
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
            } else if ((nm == "rt_b_map_put") || (nm == "rt_b_map_fold")) {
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
                (nm == "rt_b_self")) {
                0
            } else if (nm == "rt_b_sys_fd_write_bytes") {
                4
            } else if (nm == "rt_b_strbuf_push_slice") {
                4
            } else if ((nm == "rt_b_substring") ||
                (nm == "rt_b_string_eq_at") ||
                (nm == "rt_b_string_find") ||
                (nm == "rt_b_slice") ||
                (nm == "rt_b_shm_ring_call") ||
                (nm == "rt_b_sys_fd_read_ptr") ||
                (nm == "rt_b_sys_fd_read_exact_ptr") ||
                (nm == "rt_b_sys_fd_write_ptr") ||
                (nm == "rt_b_strbuf_push_backref")) {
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
                (nm == "rt_b_strbufp") ||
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
                (nm == "rt_b_strbuf_new") ||
                (nm == "rt_b_sys_random_bytes") ||
                (nm == "rt_b_strbuf_len") ||
                (nm == "rt_b_strbuf_to_str") ||
                (nm == "rt_b_strbuf_clear")) {
                1
            } else {
                -1
            }
        }
        117 => {
            if (nm == "rt_b_uring_probe") {
                0
            } else if ((nm == "rt_b_uring_open") || (nm == "rt_b_uring_close")) {
                1
            } else if ((nm == "rt_b_uring_batch_pwrite_sync") || (nm == "rt_b_uring_ring_pread_u8")) {
                4
            } else if (nm == "rt_b_uring_ring_pwrite_sync") {
                5
            } else if ((nm == "rt_b_unix_read_line_bounded") ||
                (nm == "rt_b_unix_write_bounded") ||
                (nm == "rt_b_u8_vec_set") ||
                (nm == "rt_b_u8_vec_find") ||
                (nm == "rt_b_u8_vec_copy_str") ||
                (nm == "rt_b_uring_batch_pread_u8")) {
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
            } else if ((nm == "rt_b_u8_vec_adc_rows") || (nm == "rt_b_u8_vec_hamming_rows")) {
                6
            } else {
                -1
            }
        }
        118 => {
            if ((nm == "rt_b_vec_ref") || (nm == "rt_b_vec_make")) {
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

/// Exact SysV GPR arity (`0..6`, or `-1` if unknown) for Tier A `rt_ffi_*` helpers (matches `src/xa_air_rt_pal_ffi.aln`
/// and `src/xa_comp_mac.aln`; `rt_ffi_box_f64` takes its `f64` argument in `xmm0`, so its GPR arity is 0).
// local
fn xav_amir_rt_arity_ffi(nm: String) -> i64 {
    if (nm.len() < 9) {
        -1
    } else {
        match al_at(nm, 7) {
            97 => {
                if (nm == "rt_ffi_alloc_buf") {
                    1
                } else {
                    -1
                }
            }
            98 => {
                if (nm == "rt_ffi_box_f64") {
                    0
                } else if ((nm == "rt_ffi_bool_to_val") || (nm == "rt_ffi_bmi2_probe")) {
                    1
                } else {
                    -1
                }
            }
            99 => {
                if ((nm == "rt_ffi_cleanup_pop_one") || (nm == "rt_ffi_clear_last_err")) {
                    0
                } else if ((nm == "rt_ffi_cleanup_unwind") || (nm == "rt_ffi_cstr_to_val")) {
                    1
                } else if (nm == "rt_ffi_copy_at") {
                    5
                } else {
                    -1
                }
            }
            102 => {
                if (nm == "rt_ffi_free_buf") {
                    2
                } else if ((nm == "rt_ffi_f64_dot_norm_ptr") ||
                    (nm == "rt_ffi_f64_dot_ptr") ||
                    (nm == "rt_ffi_find_json_special")) {
                    3
                } else {
                    -1
                }
            }
            105 => {
                if (nm == "rt_ffi_i64_to_val") {
                    1
                } else {
                    -1
                }
            }
            108 => {
                if ((nm == "rt_ffi_leb128_dec_bmi2") || (nm == "rt_ffi_leb128_enc_bmi2")) {
                    5
                } else {
                    -1
                }
            }
            109 => {
                if ((nm == "rt_ffi_memcpy") || (nm == "rt_ffi_memset")) {
                    3
                } else if (nm == "rt_ffi_memeq") {
                    5
                } else {
                    -1
                }
            }
            110 => {
                if (nm == "rt_ffi_null_ptr") {
                    0
                } else {
                    -1
                }
            }
            112 => {
                if (nm == "rt_ffi_ptr_null_p") {
                    1
                } else if (nm == "rt_ffi_ptr_add") {
                    2
                } else if ((nm == "rt_ffi_parse_f64_to") || (nm == "rt_ffi_parse_i64_to")) {
                    5
                } else {
                    -1
                }
            }
            114 => {
                if ((nm == "rt_ffi_read_bytes") ||
                    (nm == "rt_ffi_read_cstr") ||
                    (nm == "rt_ffi_read_f64") ||
                    (nm == "rt_ffi_read_f64_vec") ||
                    (nm == "rt_ffi_read_i32") ||
                    (nm == "rt_ffi_read_i64") ||
                    (nm == "rt_ffi_read_i64_fx") ||
                    (nm == "rt_ffi_read_i64_vec") ||
                    (nm == "rt_ffi_read_str") ||
                    (nm == "rt_ffi_read_u32") ||
                    (nm == "rt_ffi_read_u8")) {
                    2
                } else if (nm == "rt_ffi_read_f64_vec_into") {
                    3
                } else if ((nm == "rt_ffi_read_leb128_to") ||
                    (nm == "rt_ffi_read_zigzag_array") ||
                    (nm == "rt_ffi_read_zigzag_to")) {
                    5
                } else {
                    -1
                }
            }
            115 => {
                if (nm == "rt_ffi_state_get") {
                    0
                } else if ((nm == "rt_ffi_secret_alloc") ||
                    (nm == "rt_ffi_set_last_err_val") ||
                    (nm == "rt_ffi_state_set")) {
                    1
                } else if (nm == "rt_ffi_set_last_err") {
                    2
                } else if ((nm == "rt_ffi_skip_json_ws") || (nm == "rt_ffi_span_eq")) {
                    3
                } else if (nm == "rt_ffi_scan_copy_json_str") {
                    6
                } else {
                    -1
                }
            }
            117 => {
                if (nm == "rt_ffi_u64_to_val") {
                    1
                } else {
                    -1
                }
            }
            118 => {
                if ((nm == "rt_ffi_val_to_bool") ||
                    (nm == "rt_ffi_val_to_cstr_buf") ||
                    (nm == "rt_ffi_val_to_f32") ||
                    (nm == "rt_ffi_val_to_f64") ||
                    (nm == "rt_ffi_val_to_i32") ||
                    (nm == "rt_ffi_val_to_i64") ||
                    (nm == "rt_ffi_val_to_u32") ||
                    (nm == "rt_ffi_val_to_u64")) {
                    1
                } else {
                    -1
                }
            }
            119 => {
                if ((nm == "rt_ffi_write_bytes") ||
                    (nm == "rt_ffi_write_f64") ||
                    (nm == "rt_ffi_write_f64_vec") ||
                    (nm == "rt_ffi_write_i32") ||
                    (nm == "rt_ffi_write_i64") ||
                    (nm == "rt_ffi_write_i64_vec") ||
                    (nm == "rt_ffi_write_u8")) {
                    3
                } else if ((nm == "rt_ffi_write_leb128") || (nm == "rt_ffi_write_zigzag")) {
                    4
                } else if ((nm == "rt_ffi_write_zigzag_array") || (nm == "rt_ffi_write_zigzag_from")) {
                    5
                } else {
                    -1
                }
            }
            122 => {
                if (nm == "rt_ffi_zeroize") {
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
}

/// Exact SysV GPR arity (`0..5`, or `-1` if unknown) for Tier A `rt_acr_*` helpers.
// local
fn xav_amir_rt_arity_acr(nm: String) -> i64 {
    if (nm.len() < 9) {
        -1
    } else if al_truthy(&(string_eq_at(nm, 7, "io_"))) {
        if ((nm == "rt_acr_io_read_line") || (nm == "rt_acr_io_sys_getcwd")) {
            0
        } else if ((nm == "rt_acr_io_proc_read_line") ||
            (nm == "rt_acr_io_proc_spawn") ||
            (nm == "rt_acr_io_proc_wait") ||
            (nm == "rt_acr_io_read_file") ||
            (nm == "rt_acr_io_sys_lstat") ||
            (nm == "rt_acr_io_sys_mkdir") ||
            (nm == "rt_acr_io_sys_readdir") ||
            (nm == "rt_acr_io_sys_readlink") ||
            (nm == "rt_acr_io_sys_stat") ||
            (nm == "rt_acr_io_sys_unlink")) {
            1
        } else if ((nm == "rt_acr_io_append_file") ||
            (nm == "rt_acr_io_proc_write") ||
            (nm == "rt_acr_io_sys_exec") ||
            (nm == "rt_acr_io_sys_rename") ||
            (nm == "rt_acr_io_write_file")) {
            2
        } else if ((nm == "rt_acr_io_bytes_write_file") || (nm == "rt_acr_io_shm_ring_call")) {
            3
        } else {
            -1
        }
    } else if al_truthy(&(string_eq_at(nm, 7, "tcp"))) {
        if ((nm == "rt_acr_tcp_close") ||
            (nm == "rt_acr_tcp_listen") ||
            (nm == "rt_acr_tcp_listen_reuseport") ||
            (nm == "rt_acr_tcp6_listen") ||
            (nm == "rt_acr_tcp6_listen_reuseport")) {
            1
        } else if (nm == "rt_acr_tcp_accept") {
            2
        } else if ((nm == "rt_acr_tcp_connect") ||
            (nm == "rt_acr_tcp6_connect") ||
            (nm == "rt_acr_tcp_read") ||
            (nm == "rt_acr_tcp_sendfile") ||
            (nm == "rt_acr_tcp_write")) {
            3
        } else if (nm == "rt_acr_tcp_owner_cas") {
            4
        } else {
            -1
        }
    } else if al_truthy(&(string_eq_at(nm, 7, "udp_"))) {
        if (nm == "rt_acr_udp_close") {
            1
        } else if ((nm == "rt_acr_udp_bind") || (nm == "rt_acr_udp_set_gro")) {
            2
        } else if ((nm == "rt_acr_udp_recv_from") || (nm == "rt_acr_udp_recv_gro")) {
            3
        } else if ((nm == "rt_acr_udp_recv_batch") || (nm == "rt_acr_udp_gro_split")) {
            4
        } else if ((nm == "rt_acr_udp_send_batch") || (nm == "rt_acr_udp_send_to")) {
            5
        } else if (nm == "rt_acr_udp_send_gso") {
            6
        } else {
            -1
        }
    } else if al_truthy(&(string_eq_at(nm, 7, "unix_"))) {
        if ((nm == "rt_acr_unix_accept") ||
            (nm == "rt_acr_unix_close") ||
            (nm == "rt_acr_unix_connect") ||
            (nm == "rt_acr_unix_listen") ||
            (nm == "rt_acr_unix_read_line")) {
            1
        } else if (nm == "rt_acr_unix_write") {
            2
        } else if ((nm == "rt_acr_unix_read_line_bounded") || (nm == "rt_acr_unix_write_bounded")) {
            3
        } else {
            -1
        }
    } else if ((nm == "rt_acr_poll") || (nm == "rt_acr_recv") || (nm == "rt_acr_self")) {
        0
    } else if ((nm == "rt_acr_demonitor") ||
        (nm == "rt_acr_force") ||
        (nm == "rt_acr_future") ||
        (nm == "rt_acr_link") ||
        (nm == "rt_acr_monitor") ||
        (nm == "rt_acr_monotonic_ns") ||
        (nm == "rt_acr_par_run") ||
        (nm == "rt_acr_pid_alive") ||
        (nm == "rt_acr_recv_f64_vec") ||
        (nm == "rt_acr_recv_i64_vec") ||
        (nm == "rt_acr_recv_mbox_raw") ||
        (nm == "rt_acr_recv_timeout") ||
        (nm == "rt_acr_trap_exit") ||
        (nm == "rt_acr_unlink")) {
        1
    } else if ((nm == "rt_acr_exit_signal") ||
        (nm == "rt_acr_node_listen") ||
        (nm == "rt_acr_pmap") ||
        (nm == "rt_acr_pmap_vec") ||
        (nm == "rt_acr_send") ||
        (nm == "rt_acr_send_move") ||
        (nm == "rt_acr_spawn")) {
        2
    } else if ((nm == "rt_acr_epoll_wait_fd") || (nm == "rt_acr_node_connect")) {
        3
    } else if (nm == "rt_acr_pfold") {
        4
    } else {
        -1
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
    } else if ((tgt.len() >= 9) && al_truthy(&(string_eq_at(tgt, 0, "rt_ffi_")))) {
        let ar = xav_amir_rt_arity_ffi(tgt);
        if (ar >= 0) {
            ar
        } else {
            6
        }
    } else if ((tgt.len() >= 9) && al_truthy(&(string_eq_at(tgt, 0, "rt_acr_")))) {
        let ar = xav_amir_rt_arity_acr(tgt);
        if (ar >= 0) {
            ar
        } else {
            6
        }
    } else if ((tgt.len() >= 9) && al_truthy(&(string_eq_at(tgt, 0, "rt_fbip_")))) {
        if ((tgt.len() >= 13) && al_truthy(&(string_eq_at(tgt, 8, "ffi_")))) {
            let ar = xav_amir_rt_arity_ffi(concat("rt_", (&tgt[8..tgt.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */)));
            if (ar >= 0) {
                ar
            } else {
                6
            }
        } else {
            let bn = concat("rt_b_", (&tgt[8..tgt.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */));
            let c5 = al_at(bn, 5);
            let ar = (if (c5 < 108) { xav_amir_rt_arity_b_lo(bn, c5) } else { xav_amir_rt_arity_b_hi(bn, c5) });
            if (ar >= 0) {
                ar
            } else {
                6
            }
        }
    } else if ((tgt == "rt_arena_enter") ||
        (tgt == "rt_arena_exit_mv") ||
        (tgt == "rt_f64_box") ||
        (tgt == "rt_f64_box_slow") ||
        (tgt == "rt_f64_to_str_raw") ||
        (tgt == "rt_sandbox_tick") ||
        (tgt == "rt_freeze_const_globals") ||
        (tgt == "rt_gc_entry") ||
        (tgt == "rt_prim_oob") ||
        (tgt == "rt_prim_oob_val")) {
        0
    } else if ((tgt == "rt_alloc") ||
        (tgt == "rt_alloc_slow") ||
        (tgt == "rt_arena_exit") ||
        (tgt == "rt_unwind_return") ||
        (tgt == "rt_bad_ret") ||
        (tgt == "rt_fatal_str") ||
        (tgt == "rt_w1d_in_nursery") ||
        (tgt == "rt_w1d_vec_writable") ||
        (tgt == "rt_w1d_strbuf_writable") ||
        (tgt == "rt_f64_unbox") ||
        (tgt == "rt_i64_to_val") ||
        (tgt == "rt_u64_to_val") ||
        (tgt == "rt_val_to_i64") ||
        (tgt == "rt_val_to_raw_i64") ||
        (tgt == "rt_neg") ||
        (tgt == "rt_fbip_reverse") ||
        (tgt == "rt_sb_longjmp") ||
        (tgt == "rt_aead_hw_probe") ||
        (tgt == "rt_aead_aes128_ecb_hw") ||
        (tgt == "rt_aead_aes128_gcm_hw") ||
        (tgt == "rt_aead_aes256_gcm_hw") ||
        (tgt == "rt_aead_chacha20_avx2")) {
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
        (tgt == "rt_vref_f64s") ||
        (tgt == "rt_vref_i64s") ||
        (tgt == "rt_fbip_f64_beam_pop")) {
        2
    } else if ((tgt == "rt_slice_chk") ||
        (tgt == "rt_str_range_to_str") ||
        (tgt == "rt_str_range_to_sym") ||
        (tgt == "rt_crc32c_hw") ||
        (tgt == "rt_sha256_blocks_shani")) {
        3
    } else if ((tgt == "rt_map_get_str_range") || (tgt == "rt_str_range_eq") || (tgt == "rt_clone_thread")) {
        4
    } else {
        6
    }
}

/// Check indirect `call-r` / `jmp-r` target register `treg` for frame-pointer, TC-pointer or call-clobbered dead targets
/// (local code labels in `treg` are already rejected by xav-amir-step-call / xav-amir-step-ctl).
// local
fn xav_amir_check_ind_tgt(treg: i64, fpm: XaiFpMap, dm: i64, fn_name: String, idx: i64) -> String {
    if ((fpm.len() == 0) && (dm == 0)) {
        ""
    } else if fpm.contains_key(al_wrap((treg + 16))) {
        concat(fn_name, "@", idx.to_string(), ": forbidden indirect transfer to thread-context pointer in ", xav_reg_name(treg))
    } else if fpm.contains_key(treg) {
        concat(fn_name, "@", idx.to_string(), ": forbidden indirect transfer to frame pointer in ", xav_reg_name(treg))
    } else if (!((dm & xav_bitm(treg)) == 0)) {
        concat(fn_name, "@", idx.to_string(), ": forbidden indirect transfer to call-clobbered register ", xav_reg_name(treg))
    } else {
        ""
    }
}

/// Proven `count - 1` bound of the staged-array count register `r` is positive (the base register may be read),
/// from the separate unsigned upper bounds `(ubnds, um)` of `st`.
// local
fn xav_amir_staged_cnt_pos_p(st: XaiAmirSt, r: i64) -> bool {
    ((!((al_at(st, 12) & xav_bitm(r)) == 0)) && ((al_at(st, 11)).get(r) > 1))
}

/// Live-on-entry GPR mask of a direct user callee `tgt` from the inter-procedural `fn-amasks` table (rt-tbls slot 7):
/// a function of the dump has its computed mask, any other callee (another unit, never verified here) every GPR but
/// rsp/rbp/r12/r13 (53199, fail closed).
// local
fn xav_amir_user_callee_mask(tgt: Val, rt_tbls: Vec<Val>) -> i64 {
    let amap = (if (xav_list_len(rt_tbls) >= 8) { nth(7, rt_tbls) } else { None });
    if ((!amap.is_none()) && amap.contains_key(tgt)) {
        amap.get(tgt)
    } else {
        53199
    }
}

/// Intra-procedural argument provenance check for direct `rt_*` calls/jumps, direct user calls/tail-jumps (against the
/// callee's live-on-entry mask) and indirect `call-r`/`jmp-r`. Enforces TC, local-code-label, exact-label,
/// frame-pointer and call-clobbered-dead rules (with audited exceptions for `rt_alloc_clo`, `rt_tail_guard`,
/// `rt_call_clo` and variadic staged arrays, rt_b_error included: a trap label is exempt only after those).
pub fn xav_amir_call_prov_err(op: i64, tgt: Val, st: XaiAmirSt, rt_tbls: Vec<Val>, fn_name: String, idx: i64) -> String {
    let fpm = al_at(st, 10);
    let dm = xav_cd_dead(al_at(st, 13));
    let clean = ((fpm.len() == 0) && (dm == 0));
    if ((op == 59) || (op == 60)) {
        if al_truthy(&(clean)) {
            ""
        } else if (!numberp(tgt)) {
            xav_amir_check_sysv_n(6, fpm, dm, None, -1, -1, -1, fn_name, idx)
        } else {
            let te = xav_amir_check_ind_tgt(tgt, fpm, dm, fn_name, idx);
            if (!(te == "")) {
                te
            } else {
                xav_amir_check_sysv_n(6, fpm, dm, None, -1, tgt, -1, fn_name, idx)
            }
        }
    } else if (!stringp(tgt)) {
        ""
    } else if (!(al_truthy(&(string_eq_at(tgt, 0, "rt_"))))) {
        if al_truthy(&(clean)) {
            ""
        } else {
            xav_amir_check_mask_regs(xav_amir_user_callee_mask(tgt, rt_tbls), 0, fpm, dm, tgt, -1, -1, -1, fn_name, idx)
        }
    } else if (tgt == "rt_arena_unwind_to") {
        concat(fn_name, "@", idx.to_string(), ": forbidden standalone call to rt_arena_unwind_to outside verified catch-arena-unwind block")
    } else if (tgt == "rt_call_clo") {
        let we = xav_amir_staged_window_err(st, 6, 2, tgt, fn_name, idx);
        if (!(we == "")) {
            we
        } else if al_truthy(&(clean)) {
            ""
        } else {
            xav_amir_check_clo_regs(fpm, dm, tgt, (if al_truthy(&(xav_amir_staged_cnt_pos_p(st, 6))) { 2 } else { -1 }), fn_name, idx)
        }
    } else if al_truthy(&(xav_rt_variadic_name_p(tgt))) {
        let we = xav_amir_staged_window_err(st, 7, 6, tgt, fn_name, idx);
        if (!(we == "")) {
            we
        } else if al_truthy(&(clean)) {
            ""
        } else {
            xav_amir_check_sysv_n(2, fpm, dm, tgt, (if al_truthy(&(xav_amir_staged_cnt_pos_p(st, 7))) { 6 } else { -1 }), -1, -1, fn_name, idx)
        }
    } else if al_truthy(&(xav_trap_label_p(tgt))) {
        ""
    } else if al_truthy(&(clean)) {
        ""
    } else if (tgt == "rt_alloc_clo") {
        xav_amir_check_sysv_n(4, fpm, dm, tgt, -1, 7, -1, fn_name, idx)
    } else if (tgt == "rt_tail_guard") {
        xav_amir_check_tg_regs(fpm, dm, tgt, fn_name, idx)
    } else if (tgt == "rt_tail_guard_chk") {
        let e0 = xav_amir_check_arg_reg(0, fpm, dm, tgt, -1, -1, -1, fn_name, idx);
        if (!(e0 == "")) {
            e0
        } else {
            xav_amir_check_arg_reg(11, fpm, dm, tgt, -1, -1, -1, fn_name, idx)
        }
    } else if (tgt == "rt_call_clo_vec") {
        xav_amir_check_clo_regs(fpm, dm, tgt, -1, fn_name, idx)
    } else {
        xav_amir_check_sysv_n(xav_amir_rt_arity(tgt), fpm, dm, tgt, -1, -1, -1, fn_name, idx)
    }
}

/// Check return registers at `ret` (`op 21`) so a callee cannot launder TC, frame, code-label or dead call-clobbered
/// provenance back to its caller in `rax` (non-`$f64`) or in the multi-value registers published in state slot 13.
pub fn xav_amir_ret_prov_err(st: XaiAmirSt, fn_name: String, idx: i64) -> String {
    let fpm = al_at(st, 10);
    let cd = al_at(st, 13);
    let dm = xav_cd_dead(cd);
    if ((fpm.len() == 0) && (cd == 0)) {
        ""
    } else {
        let mvraw = xav_cd_mv(cd);
        let mvk = (mvraw & 7);
        let e0 = if al_truthy(&(xav_str_ends_with_p(fn_name, "$f64"))) {
            ""
        } else {
            xav_amir_check_arg_reg(0, fpm, dm, "<return>", -1, -1, -1, fn_name, idx)
        };
        if (!(e0 == "")) {
            e0
        } else if (!((mvraw & 8) == 0)) {
            concat(fn_name, "@", idx.to_string(), ": call-clobbered register returned via published MV return")
        } else if (mvk < 2) {
            ""
        } else {
            xav_amir_check_mask_regs(xav_amir_mv_need_mask(mvk), 0, fpm, dm, "<mv-return>", -1, -1, -1, fn_name, idx)
        }
    }
}

/// GPR mask of the extra multi-value return registers a published count `k` makes the caller read: rdx for 2, rdx/rcx
/// for 3, rdx/rcx/r8 for 4 or more (the remaining values live in the GC-scanned mv-roots).
pub fn xav_amir_mv_need_mask(k: i64) -> i64 {
    if (k >= 4) {
        262
    } else if (k == 3) {
        6
    } else if (k == 2) {
        4
    } else {
        0
    }
}

/// Call-clobbered dead-register mask (state slot 13) after one non-call instruction: overwriting a register clears its
/// bit, a computation from a dead register propagates it, and a reload from a `'clob` frame spill sets it.
// local
fn xav_amir_clob_dead_mask(ins: Vec<Val>, prev_ins: Val, c0: i64, spill: bool, rsp: i64, framed: bool, rslots: XaiRslotsMap, fpm: XaiFpMap, rmask: i64, wmask: i64) -> i64 {
    let op = head(ins);
    let notw = ((wmask ^ 65535) & 65535);
    if ((op == 2) && (!al_truthy(&(spill)))) {
        (c0 & notw)
    } else if (op == 2) {
        let be = (if al_truthy(&(framed)) { xav_fp_base_ea(xav_i2(ins), rsp, framed, fpm) } else { None });
        let roff = (if numberp(be) { al_wrap((al_wrap((be + xav_i3(ins))) + 8)) } else { 1 });
        let clob_ld = (((roff & 7) == 0) && al_eq(xav_rs_get(rslots, roff), sym("clob")));
        if al_truthy(&(clob_ld)) {
            ((c0 & notw) | xav_bitm(xav_i1(ins)))
        } else {
            (c0 & notw)
        }
    } else if (c0 == 0) {
        0
    } else if ((op == 9) || (op == 59) || (wmask == 0)) {
        c0
    } else if ((op == 4) ||
        (op == 15) ||
        (op == 16) ||
        (op == 70) ||
        (op == 80) ||
        (op == 93) ||
        al_truthy(&(xav_amir_setcc_zext_p(ins, prev_ins))) ||
        (((op == 24) || (op == 27) || (op == 163)) && (xav_i1(ins) == xav_i2(ins)))) {
        (c0 & notw)
    } else if (op == 1) {
        if ((c0 & xav_bitm(xav_i2(ins))) == 0) {
            (c0 & notw)
        } else {
            ((c0 & notw) | xav_bitm(xav_i1(ins)))
        }
    } else if (op == 76) {
        if ((c0 & (xav_bitm(xav_i2(ins)) | xav_bitm(xav_i3(ins)))) == 0) {
            c0
        } else {
            (c0 | xav_bitm(xav_i2(ins)))
        }
    } else if (!((rmask & c0) == 0)) {
        ((c0 & notw) | wmask)
    } else {
        (c0 & notw)
    }
}

/// Multi-value publication word (state slot 13, `count | 8*bad`) after one non-call instruction: `(71 216 r)` and
/// `(150 216 imm)` set the count (from r's proven bound, else 4), `(71 224 r)` with r the caller's post-return rsp
/// publishes it (bad when a needed register is dead, xav-amir-mv-need-mask), a later dead write into a needed register
/// marks it bad, and `syscall` or `(150 224 0)` withdraws it.
// local
fn xav_amir_mv_pub_word(ins: Vec<Val>, mv0: i64, c1: i64, rsp: i64, framed: bool, fpm: XaiFpMap, ubnds: XaiIntIntMap, um: i64, wmask: i64) -> i64 {
    let op = head(ins);
    let mv0k = (mv0 & 7);
    let mv0bad = (mv0 & 8);
    let pub_p = ((op == 71) && ((xav_i1(ins) == 224) && (xav_fp_base_ea(xav_i2(ins), rsp, framed, fpm) == 8)));
    let chk_k = (if al_truthy(&(pub_p)) { (if (mv0k >= 2) { mv0k } else { 4 }) } else { mv0k });
    let need = xav_amir_mv_need_mask(chk_k);
    let bad_now = if ((need > 0) &&
            ((al_truthy(&(pub_p)) && (!((c1 & need) == 0))) ||
                ((mv0k > 1) && (!((c1 & (wmask & need)) == 0))))) {
        8
    } else {
        0
    };
    if ((op == 71) && (xav_i1(ins) == 216)) {
        let r = xav_i2(ins);
        let ub = if (al_truthy(&(fixnump(r))) && (r >= 0) && (r < 16) && (!((um & xav_bitm(r)) == 0))) {
            ubnds.get(r)
        } else {
            0
        };
        ((if (ub <= 0) { 4 } else { (if (al_wrap((ub - 1)) > 4) { 4 } else { al_wrap((ub - 1)) }) }) | mv0bad)
    } else if ((op == 150) && (xav_i1(ins) == 216)) {
        let iv = xav_i2(ins);
        ((if (!al_truthy(&(fixnump(iv)))) { 4 } else { (if (iv <= 1) { 0 } else { (if (iv > 4) { 4 } else { iv }) }) }) | mv0bad)
    } else if al_truthy(&(pub_p)) {
        (chk_k | (mv0bad | bad_now))
    } else if ((op == 53) || ((op == 150) && (xav_i1(ins) == 224) && (xav_i2(ins) == 0))) {
        0
    } else {
        (mv0k | (mv0bad | bad_now))
    }
}

/// True when `ins` spills a call-clobbered dead register (mask `c0`) into an aligned frame slot at or below rbp-16,
/// the store xav-amir-update-vkind tags `'clob` in rslots (and xav-amir-clob-dead-err allows).
pub fn xav_amir_clob_spill_p(ins: Vec<Val>, c0: i64, rsp: i64, framed: bool, fpm: XaiFpMap) -> bool {
    if (head(ins) == 3) {
        if al_truthy(&(framed)) {
            if (!(c0 == 0)) {
                if (!((c0 & xav_bitm(xav_i3(ins))) == 0)) {
                    {
                        let be = xav_fp_base_ea(xav_i1(ins), rsp, framed, fpm);
                        if numberp(be) {
                            {
                                let roff = al_wrap((al_wrap((be + xav_i2(ins))) + 8));
                                (((roff & 7) == 0) && (roff <= -16))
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
}

/// Advance the packed slot-13 word `cd` (xav-amir-mk-st: dead GPR mask, multi-value publication word, sticky
/// `'clob`-spill bit) across one non-call instruction, returning `cd` itself when nothing changed (the common case).
pub fn xav_amir_clob_dead_step(ins: Vec<Val>, prev_ins: Val, rsp: i64, framed: bool, rslots: XaiRslotsMap, fpm: XaiFpMap, cd: i64, ubnds: XaiIntIntMap, um: i64, rmask: i64, wmask: i64) -> i64 {
    let op = head(ins);
    if ((cd == 0) && (!((op == 71) || (op == 150)))) {
        cd
    } else {
        let c0 = xav_cd_dead(cd);
        let spill = (!((cd & 1048576) == 0));
        let c1 = if ((c0 == 0) && (!(al_truthy(&(spill)) && (op == 2)))) {
            0
        } else {
            xav_amir_clob_dead_mask(ins, prev_ins, c0, spill, rsp, framed, rslots, fpm, rmask, wmask)
        };
        let mv0 = xav_cd_mv(cd);
        let mv1 = if ((mv0 == 0) && (!((op == 71) || (op == 150)))) {
            0
        } else {
            xav_amir_mv_pub_word(ins, mv0, c1, rsp, framed, fpm, ubnds, um, wmask)
        };
        let sp1 = if (al_truthy(&(spill)) ||
                ((!(c0 == 0)) && al_truthy(&(xav_amir_clob_spill_p(ins, c0, rsp, framed, fpm))))) {
            1048576
        } else {
            0
        };
        if ((c1 == c0) && (mv1 == mv0) && (sp1 == (cd & 1048576))) {
            cd
        } else {
            xav_cd_pack(c1, mv1, sp1)
        }
    }
}

/// True when some 8-byte frame slot from `slot` (8-aligned) below the rbp-relative end `hi` is a `'clob` spill.
// local
fn xav_amir_clob_slots_p(rslots: XaiRslotsMap, slot: i64, hi: i64) -> bool {
    if (slot >= hi) {
        None
    } else if al_eq(xav_rs_get(rslots, slot), sym("clob")) {
        true
    } else {
        xav_amir_clob_slots_p(rslots, al_wrap((slot + 8)), hi)
    }
}

/// True when some 8-byte frame slot overlapping the rbp-relative byte range `[roff, roff + w)` is a `'clob` spill.
// local
fn xav_amir_clob_range_p(rslots: XaiRslotsMap, roff: i64, w: i64) -> bool {
    xav_amir_clob_slots_p(rslots, (roff & -8), al_wrap((roff + w)))
}

/// While some frame slot may hold a `'clob` spill (state slot 13 bit 20), only an aligned qword `mov` may touch it: a
/// reload (`2`, which marks its destination dead) or a full overwrite (`3`, `142`). A partial, vector, atomic, SIB, `pop`
/// or `rep movs` access, or a load through a frame address of unknown offset, could rebuild the dead value unmarked.
pub fn xav_amir_clob_slot_err(ins: Vec<Val>, mkind: i64, base: i64, disp: i64, width: i64, rsp: i64, framed: bool, fpm: XaiFpMap, rslots: XaiRslotsMap) -> String {
    let op = head(ins);
    if (!al_truthy(&(framed))) {
        ""
    } else if ((mkind == 6) || (mkind == 7)) {
        if ((xav_fp_base_ea(base, rsp, framed, fpm)).is_none() &&
            (xav_fp_base_ea((if (mkind == 6) { xav_i3(ins) } else { xav_i2(ins) }), rsp, framed, fpm)).is_none()) {
            ""
        } else {
            "SIB access through a frame address while a call-clobbered spill is live"
        }
    } else if ((op == 54) || (op == 55)) {
        if ((xav_fp_base_ea(6, rsp, framed, fpm)).is_none() &&
            (xav_fp_base_ea(7, rsp, framed, fpm)).is_none()) {
            ""
        } else {
            "rep movs over the frame while a call-clobbered spill is live"
        }
    } else if (op == 19) {
        if al_truthy(&(xav_amir_clob_range_p(rslots, al_wrap((rsp + 8)), 8))) {
            "pop of a call-clobbered spill slot"
        } else {
            ""
        }
    } else if ((mkind >= 1) && (mkind <= 5)) {
        let be = xav_fp_base_ea(base, rsp, framed, fpm);
        if al_eq(be, sym("raw")) {
            "frame access of unknown offset while a call-clobbered spill is live"
        } else if (!numberp(be)) {
            ""
        } else {
            let roff = al_wrap((al_wrap((be + disp)) + 8));
            if (!(al_truthy(&(xav_amir_clob_range_p(rslots, roff, width))))) {
                ""
            } else if (((op == 2) || (op == 3) || (op == 142)) && (width == 8) && ((roff & 7) == 0)) {
                ""
            } else {
                "partial, vector or atomic access to a call-clobbered spill slot"
            }
        }
    } else {
        ""
    }
}

/// Reject a dangerous use of a call-clobbered dead register (mask `c0`, state slot 13): a memory access through it, an escape
/// store (an aligned qword frame spill is allowed and tracked as `'clob`), an indirect branch, `rep movs` or `syscall`.
pub fn xav_amir_clob_dead_err(ins: Vec<Val>, mkind: i64, base: i64, rsp: i64, framed: bool, fpm: XaiFpMap, c0: i64) -> String {
    if (c0 == 0) {
        ""
    } else {
        let op = head(ins);
        let esc = xav_amir_escape_src(ins);
        let frame_spill_p = if (op == 3) {
            if al_truthy(&(framed)) {
                {
                    let be = xav_fp_base_ea(xav_i1(ins), rsp, framed, fpm);
                    if numberp(be) {
                        {
                            let roff = al_wrap((al_wrap((be + xav_i2(ins))) + 8));
                            (((roff & 7) == 0) && (roff <= -16))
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
        };
        if ((mkind >= 1) && (mkind <= 5) && (!((c0 & xav_bitm(base)) == 0))) {
            concat("memory access through call-clobbered register ", xav_reg_name(base))
        } else if ((mkind == 6) &&
            ((!((c0 & xav_bitm(xav_i2(ins))) == 0)) || (!((c0 & xav_bitm(xav_i3(ins))) == 0)))) {
            "SIB load through call-clobbered register"
        } else if ((mkind == 7) &&
            ((!((c0 & xav_bitm(xav_i1(ins))) == 0)) || (!((c0 & xav_bitm(xav_i2(ins))) == 0)))) {
            "SIB store through call-clobbered register"
        } else if ((esc >= 0) && (!al_truthy(&(frame_spill_p))) && (!((c0 & xav_bitm(esc)) == 0))) {
            concat("call-clobbered register ", xav_reg_name(esc), " escapes register file")
        } else if (((op == 54) || (op == 55)) && (!((c0 & 194) == 0))) {
            "rep movs through call-clobbered rcx/rsi/rdi"
        } else if ((op == 53) && (!((c0 & 1989) == 0))) {
            "call-clobbered register passed to syscall"
        } else {
            ""
        }
    }
}

/// Check a rt_tail_guard transfer at `idx` of `imap`: every register its guarded tail callee may read on entry (the
/// callee's live-on-entry mask when the same-block `lea-rip r11` names a user function, rax/rdi/rsi for the rt_b_apply
/// and rt_b_funcall dispatchers, otherwise rax/r10 plus the closure arity proven by a `(2 r clo 12) (10 r K)` check, all
/// six SysV arguments when unproven) must not be a call-clobbered dead register (r11 itself is checked as an argument).
pub fn xav_amir_tg_clob_err(st: XaiAmirSt, imap: XaiInstVec, rt_tbls: Vec<Val>, fn_name: String, idx: i64) -> String {
    let c0 = xav_cd_dead(al_at(st, 13));
    if (c0 == 0) {
        ""
    } else {
        let tg_lbl = xav_amir_tg_target(imap, al_wrap((idx - 1)), 12);
        let m = (if ((tg_lbl == "rt_b_apply") || (tg_lbl == "rt_b_funcall")) { 193 } else { (if (stringp(tg_lbl) && (!(al_truthy(&(string_eq_at(tg_lbl, 0, "rt_")))))) { (1 | xav_amir_user_callee_mask(tg_lbl, rt_tbls)) } else { (1025 | xav_amir_clo_arity_mask(imap, al_wrap((idx - 1)), 11)) }) });
        let bad = (c0 & (m & 63487));
        if (bad == 0) {
            ""
        } else {
            concat(fn_name, "@", idx.to_string(), ": call-clobbered register ", xav_reg_name(xav_first_bit_loop(bad, 0)), " forwarded through rt_tail_guard to ", (if stringp(tg_lbl) { tg_lbl } else { "<dynamic>" }))
        }
    }
}

