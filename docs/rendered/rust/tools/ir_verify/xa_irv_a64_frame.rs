// [Alien pure view (rust) | 17 fns, 0 structs | 0 effectful]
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
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

/// True when GPR `r` (0..30) holds a frame, TC or catch-record pointer of unknown offset (`unk-m`, `ctop-m`, `ccand-m`,
/// `crec-m`).
// local
fn xav_a64_unk_ptr_reg_p(r: i64, st: Vec<Val>) -> bool {
    (
        (r >= 0) &&
        (
            (r < 31) &&
            (!(((al_at(st, 16) | (al_at(st, 17) | (al_at(st, 18) | al_at(st, 19)))) & xav_bit(r)) == 0))
        )
    )
}

/// True when GPR `r` is the TC register x28 or an exact TC pointer (`tc-ptrs`).
// local
fn xav_a64_tc_reg_p(r: i64, st: Vec<Val>) -> bool {
    ((r == 28) || (al_at(st, 14)).contains_key(r))
}

/// True when register-offset address register `r` points into a frame (sp, x29 or an exact stack pointer) or the thread
/// context (x28 or an exact TC pointer), or is an unknown-offset frame, TC or catch-record pointer: the word such a load
/// reads is unknown, so it may hold a saved frame link or a private TC word.
// local
fn xav_a64_frame_addr_reg_p(r: i64, st: Vec<Val>) -> bool {
    if (r == 31) {
        true
    } else {
        if (r == 29) {
            true
        } else {
            al_or(
                xav_a64_tc_reg_p(r, st),
                || (if (al_at(st, 15)).contains_key(r) { true } else { xav_a64_unk_ptr_reg_p(r, st) })
            )
        }
    }
}

/// True when TC bytes `[lo, hi)` lie inside one plain-data range of the thread context, which never holds an address:
/// the GC counters [144, 176), extra-argc [200, 208), mv-count [216, 224), mv-roots [232, 264), the sandbox mode, fuel
/// and memory budget [320, 344), the capability mask [496, 504), extra-args [512, 8704) and the arena depth
/// [65496, 65504). Every other byte may hold a pointer: the TC base 0, the catch top 208, the multi-value marker 224
/// (the caller's frame pointer), the xa-try / sandbox unwind record [344, 400) (the host x29, sp and catch address),
/// the stack limit 504, the catch-record and arena stacks.
// local
fn xav_a64_tc_plain_span_p(lo: i64, hi: i64) -> bool {
    (
        (lo < hi) &&
        (
            ((lo >= 144) && (hi <= 176)) ||
            (
                ((lo >= 200) && (hi <= 208)) ||
                (
                    ((lo >= 216) && (hi <= 224)) ||
                    (
                        ((lo >= 232) && (hi <= 264)) ||
                        (
                            ((lo >= 320) && (hi <= 344)) ||
                            (
                                ((lo >= 496) && (hi <= 504)) ||
                                (((lo >= 512) && (hi <= 8704)) || ((lo >= 65496) && (hi <= 65504)))
                            )
                        )
                    )
                )
            )
        )
    )
}

/// True when immediate-offset load `ins` (GPR or FP/SIMD, single, pair or acquire) through a TC base at exact offset
/// `toff` reads only plain-data TC bytes over its whole width (xav-a64-tc-plain-span-p).
// local
fn xav_a64_tc_plain_load_p(ins: Vec<Val>, toff: i64) -> bool {
    let lo = al_wrap((toff + xav_a64_load_off(ins)));
    xav_a64_tc_plain_span_p(lo, al_wrap((lo + xav_a64_load_width(head(ins)))))
}

/// Return incoming Tier-2 stack-argument byte count `8 * M-IN` for MIR entry `fent` when `lmod` is present (so
/// `xav-tier2-verify-mod` validates `M-IN` against the bound AIR-L signature and every caller's out-slot stores),
/// or 0 otherwise.
pub fn xav_t2_fn_in_bytes(fent: Val, lmod: Val) -> i64 {
    if (lmod.is_none() || (!(pairp(fent) && (xav_list_len(fent) == 7)))) {
        0
    } else {
        let t2 = xav_t2_find_section(nth(6, fent));
        if (pairp(t2) &&
            (xav_list_len(t2) == 7) &&
            al_truthy(&(fixnump(nth(3, t2)))) &&
            (nth(3, t2) > 0) &&
            (nth(3, t2) <= 4096)) {
            al_wrap((8 * nth(3, t2)))
        } else {
            0
        }
    }
}

/// Build `fn-name -> t2-in-bytes` map across MIR entries `fents` when `lmod` is present (empty map otherwise).
pub fn xav_t2_in_bytes_map(fents: Val, lmod: Val, acc: Val) -> Val {
    if (lmod.is_none() || (!pairp(fents))) {
        acc
    } else {
        let fe = head(fents);
        let nb = xav_t2_fn_in_bytes(fe, lmod);
        xav_t2_in_bytes_map(tail(fents), lmod, (if ((nb > 0) && stringp(nth(0, fe))) { map_put(acc, nth(0, fe), nb) } else { acc }))
    }
}

/// Why load `ins` (GPR or FP/SIMD, single, pair, register-offset or acquire) may read an address that no register map
/// follows: 1 a saved frame link (the own saved x29 `[fp, fp+8)` while the frame record is pushed, any word of the
/// caller's frame at or above the entry sp outside the verified `[0, t2-in-b)` Tier-2 incoming stack-argument window,
/// a stale word below sp, where a returned callee's frame record holds this function's x29, any word through x29 of an
/// unframed function, the caller's frame record, or through an unknown-offset frame, TC or catch-record pointer, or a
/// register-offset load with a frame base or index); 2 a private thread-context word (TC bytes outside the plain-data
/// ranges of xav-a64-tc-plain-span-p, such as the multi-value marker [x28 + 224] that holds the caller's frame pointer,
/// or a register-offset load with an x28 or TC pointer base or index); 0 neither.
// local
fn xav_a64_link_load_kind(ins: Vec<Val>, st: Vec<Val>, t2_in_b: i64) -> i64 {
    let op = head(ins);
    let w = xav_a64_load_width(op);
    let di = xav_a64_dyn_index(ins);
    if (w == 0) {
        0
    } else if (di >= 0) {
        let b = xav_i2(ins);
        let ix = (if (di < 31) { di } else { -1 });
        if (al_truthy(&(xav_a64_tc_reg_p(b, st))) || ((ix >= 0) && al_truthy(&(xav_a64_tc_reg_p(ix, st))))) {
            2
        } else if (al_truthy(&(xav_a64_frame_addr_reg_p(b, st))) ||
            ((ix >= 0) && al_truthy(&(xav_a64_frame_addr_reg_p(ix, st))))) {
            1
        } else {
            0
        }
    } else {
        let b = if (al_eq(op, sym("ldp-off")) ||
                al_eq(op, sym("ldp-post")) ||
                al_eq(op, sym("ldp-d-off")) ||
                al_eq(op, sym("ldp-q-off"))) {
            xav_i3(ins)
        } else {
            xav_i2(ins)
        };
        let off = xav_a64_load_off(ins);
        let (is_stk, boff) = xav_a64_stk_base_off(b, st);
        let (is_tc, toff) = xav_a64_tc_base_off(b, al_at(st, 14));
        if al_truthy(&(is_stk)) {
            let lo = al_wrap((boff + off));
            let hi = al_wrap((lo + w));
            if (((hi > 0) && ((lo < 0) || (hi > t2_in_b))) ||
                (lo < al_at(st, 0)) ||
                (al_truthy(&(al_at(st, 2))) && (lo < al_wrap((al_at(st, 3) + 8))) && (hi > al_at(st, 3)))) {
                1
            } else {
                0
            }
        } else if al_truthy(&(is_tc)) {
            if al_truthy(&(xav_a64_tc_plain_load_p(ins, toff))) {
                0
            } else {
                2
            }
        } else if ((b == 29) || al_truthy(&(xav_a64_unk_ptr_reg_p(b, st)))) {
            1
        } else {
            0
        }
    }
}

/// True when load `ins` may read a saved frame link or a private thread-context word (xav-a64-link-load-kind), a stack,
/// frame or TC address that no register map follows.
pub fn xav_a64_link_load_p(ins: Vec<Val>, st: Vec<Val>, t2_in_b: i64) -> bool {
    (!(xav_a64_link_load_kind(ins, st, t2_in_b) == 0))
}

/// GPR mask (x0..x28) that the frame-link taint marks as unknown-offset frame pointers after `ins`, or 0: every GPR a
/// load that may read a saved frame link or a private TC word (xav-a64-link-load-p) writes, so the loaded word can be
/// neither written through, stored, moved into an FP/SIMD register nor returned.
pub fn xav_a64_link_taint_mask(ins: Vec<Val>, st: Vec<Val>, wmask: i64, t2_in_b: i64) -> i64 {
    if ((!((wmask & 536870911) == 0)) && al_truthy(&(xav_a64_link_load_p(ins, st, t2_in_b)))) {
        (wmask & 536870911)
    } else {
        0
    }
}

/// True when `op` loads an FP/SIMD register (single, pair or register-offset).
// local
fn xav_a64_fp_load_op_p(op: Val) -> bool {
    let __xar_case_k = op;
    if __xar_case_k == sym("ldr-d") || __xar_case_k == sym("ldur-d") || __xar_case_k == sym("ldr-s") || __xar_case_k == sym("ldur-s") || __xar_case_k == sym("ldr-q") || __xar_case_k == sym("ldur-q") || __xar_case_k == sym("ldr-rd") || __xar_case_k == sym("ldr-rs") || __xar_case_k == sym("ldr-rq") || __xar_case_k == sym("ldp-d-off") || __xar_case_k == sym("ldp-q-off") {
        true
    } else {
        None
    }
}

/// Return true when `op` is a D4a privileged AArch64 ISA instruction allowed in non-strict MIR and rejected under `--strict-unpriv`.
pub fn xav_a64_d4a_priv_op_p(op: Val) -> bool {
    let __xar_case_k = op;
    if __xar_case_k == sym("mrs-sysreg") || __xar_case_k == sym("msr-sysreg") || __xar_case_k == sym("hvc") || __xar_case_k == sym("smc") || __xar_case_k == sym("wfi") || __xar_case_k == sym("dc-cvac") || __xar_case_k == sym("dc-civac") || __xar_case_k == sym("dc-ivac") || __xar_case_k == sym("ic-ivau") {
        true
    } else {
        None
    }
}

/// True when 15-bit AArch64 sysreg encoding `enc` is in the 27-entry D4a allowlist with read (`ro` or `rw`) access.
// local
fn xav_a64_sysreg_readable_p(enc: i64) -> bool {
    match enc {
        16389 | 16432 | 16944 | 17984 | 17986 | 17987 | 18011 | 18016 | 18018 | 18019 | 18020 | 18021 | 18022 | 18023 | 22816 | 22817 | 24320 | 24322 | 24344 | 24345 | 24346 => {
            true
        }
        _ => {
            None
        }
    }
}

/// True when 15-bit AArch64 sysreg encoding `enc` is in the 27-entry D4a allowlist with write (`wo` or `rw`) access.
// local
fn xav_a64_sysreg_writable_p(enc: i64) -> bool {
    match enc {
        16944 | 17985 | 17987 | 18009 | 18013 | 18014 | 18015 | 18017 | 18019 | 18020 | 18021 | 18022 | 18023 | 24344 | 24345 | 24346 => {
            true
        }
        _ => {
            None
        }
    }
}

/// Validate operand shape, bounds, sysreg allowlist, read/write direction, and x28 exclusion for a D4a AArch64 op.
pub fn xav_a64_chk_d4a_op(ins: Vec<Val>, fn_name: String, idx: i64) -> String {
    let op = head(ins);
    let n = xav_list_len(ins);
    let __xar_case_k = op;
    if __xar_case_k == sym("mrs-sysreg") {
        if (!((n == 3) &&
            al_truthy(&(xav_a64_gpr30_p(xav_i1(ins)))) &&
            al_truthy(&(xav_a64_fx_p(xav_i2(ins)))) &&
            (xav_i2(ins) >= 0) &&
            (xav_i2(ins) <= 65535))) {
            concat(fn_name, "@", idx.to_string(), ": invalid mrs-sysreg operands")
        } else if (!al_truthy(&(xav_a64_sysreg_readable_p(xav_i2(ins))))) {
            concat(fn_name, "@", idx.to_string(), ": disallowed mrs-sysreg encoding: ", xav_i2(ins).to_string())
        } else {
            ""
        }
    } else if __xar_case_k == sym("msr-sysreg") {
        if (!((n == 3) &&
            al_truthy(&(xav_a64_reg31_p(xav_i1(ins)))) &&
            al_truthy(&(xav_a64_fx_p(xav_i2(ins)))) &&
            (xav_i2(ins) >= 0) &&
            (xav_i2(ins) <= 65535))) {
            concat(fn_name, "@", idx.to_string(), ": invalid msr-sysreg operands")
        } else if (xav_i1(ins) == 28) {
            concat(fn_name, "@", idx.to_string(), ": forbidden msr-sysreg from x28")
        } else if (!al_truthy(&(xav_a64_sysreg_writable_p(xav_i2(ins))))) {
            concat(fn_name, "@", idx.to_string(), ": disallowed msr-sysreg encoding: ", xav_i2(ins).to_string())
        } else {
            ""
        }
    } else if __xar_case_k == sym("hvc") || __xar_case_k == sym("smc") {
        if ((n == 2) &&
            al_truthy(&(xav_a64_fx_p(xav_i1(ins)))) &&
            (xav_i1(ins) >= 0) &&
            (xav_i1(ins) <= 65535)) {
            ""
        } else {
            concat(fn_name, "@", idx.to_string(), ": invalid ", op.to_string(), " immediate")
        }
    } else if __xar_case_k == sym("wfi") {
        if (n == 1) {
            ""
        } else {
            concat(fn_name, "@", idx.to_string(), ": unexpected operand on wfi")
        }
    } else if __xar_case_k == sym("dc-cvac") || __xar_case_k == sym("dc-civac") || __xar_case_k == sym("dc-ivac") || __xar_case_k == sym("ic-ivau") {
        if ((n == 2) && al_truthy(&(xav_a64_gpr30_p(xav_i1(ins))))) {
            ""
        } else {
            concat(fn_name, "@", idx.to_string(), ": invalid ", op.to_string(), " register operand")
        }
    } else {
        concat(fn_name, "@", idx.to_string(), ": unknown D4a privileged opcode: ", op.to_string())
    }
}

/// Per-instruction policy of the AArch64 step: reject D4a privileged ops under `--strict-unpriv`, refuse any FP/SIMD
/// load that may read a saved frame link or a private TC word, then run `xav-a64-check-inst-policy`. "" or why.
pub fn xav_a64_inst_policy_err(ins: Vec<Val>, st: Vec<Val>, fn_entries: XaiStrSet, local_lbls: XaiStrSet, strict_p: bool, fn_name: String, idx: i64, t2_in_b: i64) -> String {
    let k = if al_truthy(&(xav_a64_fp_load_op_p(head(ins)))) {
        xav_a64_link_load_kind(ins, st, t2_in_b)
    } else {
        0
    };
    if (al_truthy(&(strict_p)) && al_truthy(&(xav_a64_d4a_priv_op_p(head(ins))))) {
        concat(fn_name, "@", idx.to_string(), ": forbidden privileged/system instruction under --strict-unpriv: ", head(ins).to_string())
    } else if (k == 1) {
        concat(fn_name, "@", idx.to_string(), ": saved frame link escapes into an FP/SIMD register")
    } else if (k == 2) {
        concat(fn_name, "@", idx.to_string(), ": private thread-context word escapes into an FP/SIMD register")
    } else {
        xav_a64_check_inst_policy(ins, st, fn_entries, local_lbls, strict_p, fn_name, idx)
    }
}

/// Result check at a function exit `what`: at `ret` the result x0 may not hold a frame, stack, TC or catch-record pointer,
/// which its caller would take as a plain value and could write through (its own frame record and saved x30 included).
/// Tail branches pass x0..x7 as arguments, which no call checks (no arity is known here), and compiled code leaves dead
/// catch-chain and stack addresses in x1..x17 at its exits. "" or why.
pub fn xav_a64_exit_ptr_err(st: Vec<Val>, what: String) -> String {
    if ((what == "ret") && (!((1 & xav_a64_all_ptr_mask(st)) == 0))) {
        concat(what, " returns a frame/stack/TC pointer in x0")
    } else {
        ""
    }
}

