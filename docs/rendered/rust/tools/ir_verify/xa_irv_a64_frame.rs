// [Alien pure view (rust) | 48 fns, 0 structs | 0 effectful]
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
    let raw_lmod = xav_a64_csp_raw_lmod(lmod);
    if (raw_lmod.is_none() || (!(pairp(fent) && (xav_list_len(fent) == 7)))) {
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
/// a stale word below sp, where a returned callee's frame record holds this function's x29, an own stack word holding a
/// spilled dead scratch register (eslots bit 4, xav-a64-dead-spill-p), any word through x29 of an unframed function, the
/// caller's frame record, or through an unknown-offset frame, TC or catch-record pointer, or a register-offset load
/// with a frame base or index); 2 a private thread-context word (TC bytes outside the plain-data ranges of
/// xav-a64-tc-plain-span-p, such as the multi-value marker [x28 + 224] that holds the caller's frame pointer, or a
/// register-offset load with an x28 or TC pointer base or index); 0 neither.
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
                (al_truthy(&(al_at(st, 2))) && (lo < al_wrap((al_at(st, 3) + 8))) && (hi > al_at(st, 3))) ||
                al_truthy(&(xav_a64_word_bit_overlap_p(al_at(st, 23), lo, hi, 4)))) {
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
    if __xar_case_k == sym("mrs-sysreg") || __xar_case_k == sym("msr-sysreg") || __xar_case_k == sym("hvc") || __xar_case_k == sym("smc") || __xar_case_k == sym("wfi") || __xar_case_k == sym("dc-cvac") || __xar_case_k == sym("dc-civac") || __xar_case_k == sym("dc-ivac") || __xar_case_k == sym("ic-ivau") || __xar_case_k == sym("tlbi-aside1is") || __xar_case_k == sym("tlbi-vae1is") || __xar_case_k == sym("msr-daifset") || __xar_case_k == sym("msr-daifclr") {
        true
    } else {
        None
    }
}

/// True when 15-bit AArch64 sysreg encoding `enc` is in the 28-entry D4a allowlist with read (`ro` or `rw`) access.
// local
fn xav_a64_sysreg_readable_p(enc: i64) -> bool {
    match enc {
        16389 | 16432 | 16640 | 16944 | 17984 | 17986 | 17987 | 18011 | 18016 | 18018 | 18019 | 18020 | 18021 | 18022 | 18023 | 22816 | 22817 | 24320 | 24322 | 24344 | 24345 | 24346 => {
            true
        }
        _ => {
            None
        }
    }
}

/// True when 15-bit AArch64 sysreg encoding `enc` is in the 28-entry D4a allowlist with write (`wo` or `rw`) access.
// local
fn xav_a64_sysreg_writable_p(enc: i64) -> bool {
    match enc {
        16640 | 16944 | 17985 | 17987 | 18009 | 18013 | 18014 | 18015 | 18017 | 18019 | 18020 | 18021 | 18022 | 18023 | 24344 | 24345 | 24346 => {
            true
        }
        _ => {
            None
        }
    }
}

/// Validate operand shape, bounds, sysreg allowlist, read/write direction, and x28 exclusion for a D4a AArch64 op;
/// reject every D4a privileged/system opcode unconditionally under `--strict-unpriv` (reachable or dead blocks alike).
pub fn xav_a64_chk_d4a_op(ins: Vec<Val>, fn_name: String, idx: i64, strict_p: bool) -> String {
    if al_truthy(&(strict_p)) {
        concat(fn_name, "@", idx.to_string(), ": forbidden privileged/system instruction under --strict-unpriv: ", head(ins).to_string())
    } else {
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
        } else if __xar_case_k == sym("tlbi-aside1is") || __xar_case_k == sym("tlbi-vae1is") {
            if (!((n == 2) && al_truthy(&(xav_a64_gpr30_p(xav_i1(ins)))))) {
                concat(fn_name, "@", idx.to_string(), ": invalid ", op.to_string(), " register operand")
            } else if (xav_i1(ins) == 28) {
                concat(fn_name, "@", idx.to_string(), ": forbidden ", op.to_string(), " from x28")
            } else {
                ""
            }
        } else if __xar_case_k == sym("msr-daifset") || __xar_case_k == sym("msr-daifclr") {
            if (!((n == 2) &&
                al_truthy(&(xav_a64_fx_p(xav_i1(ins)))) &&
                (xav_i1(ins) >= 0) &&
                (xav_i1(ins) <= 15))) {
                concat(fn_name, "@", idx.to_string(), ": invalid ", op.to_string(), " immediate")
            } else if (!(xav_i1(ins) == 2)) {
                concat(fn_name, "@", idx.to_string(), ": disallowed ", op.to_string(), " immediate (only #2 IRQ mask allowed): ", xav_i1(ins).to_string())
            } else {
                ""
            }
        } else {
            concat(fn_name, "@", idx.to_string(), ": unknown D4a privileged opcode: ", op.to_string())
        }
    }
}

/// Scan one AArch64 MIR instruction list `insts` for D4a privileged/system opcodes in an unprivileged AIR-bound dump.
// local
fn xav_a64_unpriv_d4a_insts(insts: Val, fn_name: String, idx: i64) -> Option<String> {
    if insts.is_none() {
        None
    } else {
        let ins = head(insts);
        if (pairp(ins) && al_truthy(&(xav_a64_d4a_priv_op_p(head(ins))))) {
            concat(fn_name, "@", idx.to_string(), ": forbidden privileged/system instruction in unprivileged AIR-bound MIR: ", head(ins).to_string())
        } else {
            xav_a64_unpriv_d4a_insts(tail(insts), fn_name, al_wrap((idx + 1)))
        }
    }
}

/// Reject any D4a privileged/system opcode across all AArch64 MIR entries of an unprivileged AIR-bound dump.
pub fn xav_a64_check_unpriv_d4a_fns(mir_fns: Val) -> Option<String> {
    if mir_fns.is_none() {
        None
    } else {
        let fe = head(mir_fns);
        let e = if (pairp(fe) && (xav_list_len(fe) >= 5) && pairp(nth(4, fe))) {
            xav_a64_unpriv_d4a_insts(nth(4, fe), (nth(0, fe)).to_string(), 0)
        } else {
            None
        };
        if (!e.is_none()) {
            e
        } else {
            xav_a64_check_unpriv_d4a_fns(tail(mir_fns))
        }
    }
}

/// Resolve a base register to its exact `x28` TC offset if it is `x28` or in `tc-ptrs`, else `(values nil 0)`.
// local
fn xav_a64_tc_base_off(base: i64, tc_ptrs: XaiIntIntMap) -> (bool, i64) {
    if (base == 28) {
        (true, 0)
    } else if tc_ptrs.contains_key(base) {
        (true, tc_ptrs.get(base))
    } else {
        (None, 0)
    }
}

/// Verify heap/TC register (`x26`, `x27`, `x28`) and platform register (`x18`) write legality, returning
/// `(values err new-hp-rem)` where every bump of `x27` must prove `x27' <= x26` via `hp-cand` or `hp-rem`.
// local
fn xav_a64_check_reserved_writes(ins: Vec<Val>, st: Vec<Val>, wmask: i64, strict_p: bool, fn_name: String, idx: i64) -> (String, i64) {
    let op = head(ins);
    let hp_rem = al_at(st, 10);
    let consts = al_at(st, 13);
    let tc_ptrs = al_at(st, 14);
    let flags = al_at(st, 20);
    if (!((wmask & xav_bit(18)) == 0)) {
        (concat(fn_name, "@", idx.to_string(), ": forbidden write to platform register x18"), 0)
    } else if (!((wmask & xav_bit(28)) == 0)) {
        (concat(fn_name, "@", idx.to_string(), ": forbidden modification of TC register x28"), 0)
    } else if (!((wmask & xav_bit(26)) == 0)) {
        if ((!al_truthy(&(strict_p))) &&
            (al_eq(op, sym("ldr-x")) || al_eq(op, sym("ldur-x"))) &&
            (xav_i1(ins) == 26)) {
            let (is_tc, toff) = xav_a64_tc_base_off(xav_i2(ins), tc_ptrs);
            if (al_truthy(&(is_tc)) && (al_wrap((toff + xav_i3(ins))) == 70024)) {
                ("", 0)
            } else {
                (concat(fn_name, "@", idx.to_string(), ": forbidden modification of heap-limit register x26"), 0)
            }
        } else {
            (concat(fn_name, "@", idx.to_string(), ": forbidden modification of heap-limit register x26"), 0)
        }
    } else if (!((wmask & xav_bit(27)) == 0)) {
        if ((al_eq(op, sym("add-i")) || al_eq(op, sym("add-i12"))) &&
            (xav_i1(ins) == 27) &&
            (xav_i2(ins) == 27)) {
            let step = (if al_eq(op, sym("add-i12")) { al_wrap((xav_i3(ins) * 4096)) } else { xav_i3(ins) });
            if ((step <= 0) || (!((step & 7) == 0))) {
                (concat(fn_name, "@", idx.to_string(), ": unaligned or non-positive heap pointer bump on x27"), 0)
            } else if (step > hp_rem) {
                (concat(fn_name, "@", idx.to_string(), ": unchecked heap pointer bump on x27 without x26 limit proof"), 0)
            } else {
                ("", al_wrap((hp_rem - step)))
            }
        } else if ((al_eq(op, sym("add-r")) || al_eq(op, sym("add-ext"))) &&
            (xav_i1(ins) == 27) &&
            (xav_i2(ins) == 27) &&
            consts.contains_key(xav_i3(ins))) {
            let step = consts.get(xav_i3(ins));
            if ((step > 0) && ((step & 7) == 0) && (step <= hp_rem)) {
                ("", al_wrap((hp_rem - step)))
            } else {
                (concat(fn_name, "@", idx.to_string(), ": unchecked heap pointer bump on x27 without x26 limit proof"), 0)
            }
        } else if (al_eq(op, sym("mov-rr")) &&
            (xav_i1(ins) == 27) &&
            (xav_i2(ins) < 31) &&
            (!((al_at(st, 9) & xav_bit(xav_i2(ins))) == 0))) {
            ("", 0)
        } else if ((al_eq(op, sym("add-i")) || al_eq(op, sym("add-i12"))) &&
            (xav_i1(ins) == 27) &&
            (xav_i2(ins) == 0) &&
            (!((flags & 1) == 0))) {
            let step = (if al_eq(op, sym("add-i12")) { al_wrap((xav_i3(ins) * 4096)) } else { xav_i3(ins) });
            if ((step > 0) && ((step & 7) == 0) && (step <= hp_rem)) {
                ("", al_wrap((hp_rem - step)))
            } else {
                (concat(fn_name, "@", idx.to_string(), ": unaligned or unchecked batch bump on x27 after rt_alloc"), 0)
            }
        } else if (al_eq(op, sym("add-r")) &&
            (xav_i1(ins) == 27) &&
            (xav_i2(ins) == 0) &&
            (!((flags & 1) == 0)) &&
            consts.contains_key(xav_i3(ins))) {
            let step = consts.get(xav_i3(ins));
            if ((step > 0) && ((step & 7) == 0) && (step <= hp_rem)) {
                ("", al_wrap((hp_rem - step)))
            } else {
                (concat(fn_name, "@", idx.to_string(), ": unaligned or unchecked batch bump on x27 after rt_alloc"), 0)
            }
        } else if ((!al_truthy(&(strict_p))) &&
            (al_eq(op, sym("ldr-x")) || al_eq(op, sym("ldur-x"))) &&
            (xav_i1(ins) == 27)) {
            let (is_tc, toff) = xav_a64_tc_base_off(xav_i2(ins), tc_ptrs);
            if (al_truthy(&(is_tc)) && (al_wrap((toff + xav_i3(ins))) == 70016)) {
                ("", 0)
            } else {
                (concat(fn_name, "@", idx.to_string(), ": corrupted heap pointer x27"), 0)
            }
        } else {
            (concat(fn_name, "@", idx.to_string(), ": corrupted heap pointer x27"), 0)
        }
    } else {
        if (al_eq(op, sym("bl")) && (xav_i1(ins) == "rt_alloc")) {
            let k = (if consts.contains_key(0) { consts.get(0) } else { 0 });
            ("", (if ((k > 0) && (k <= 32768) && ((k & 7) == 0)) { k } else { 0 }))
        } else if (al_eq(op, sym("bl")) || al_eq(op, sym("blr"))) {
            ("", 0)
        } else {
            ("", hp_rem)
        }
    }
}

/// Per-instruction policy of the AArch64 step: reject D4a privileged ops under `--strict-unpriv`, reject TC/frame-derived
/// pointers passed to `msr-sysreg`/`tlbi-*`, refuse any FP/SIMD load that may read a saved frame link or a private TC word,
/// then run `xav-a64-check-inst-policy`. "" or why.
pub fn xav_a64_inst_policy_err(ins: Vec<Val>, st: Vec<Val>, fn_entries: XaiStrSet, local_lbls: XaiStrSet, strict_p: bool, fn_name: String, idx: i64, t2_in_b: i64) -> String {
    let k = if al_truthy(&(xav_a64_fp_load_op_p(head(ins)))) {
        xav_a64_link_load_kind(ins, st, t2_in_b)
    } else {
        0
    };
    if (al_truthy(&(strict_p)) && al_truthy(&(xav_a64_d4a_priv_op_p(head(ins))))) {
        concat(fn_name, "@", idx.to_string(), ": forbidden privileged/system instruction under --strict-unpriv: ", head(ins).to_string())
    } else if ((al_eq(head(ins), sym("msr-sysreg")) ||
            al_eq(head(ins), sym("tlbi-aside1is")) ||
            al_eq(head(ins), sym("tlbi-vae1is"))) &&
        (al_truthy(&(xav_a64_tc_reg_p(xav_i1(ins), st))) ||
            al_truthy(&(xav_a64_unk_ptr_reg_p(xav_i1(ins), st))))) {
        concat(fn_name, "@", idx.to_string(), ": forbidden ", head(ins).to_string(), " from TC/unknown pointer x", xav_i1(ins).to_string())
    } else if (k == 1) {
        concat(fn_name, "@", idx.to_string(), ": saved frame link escapes into an FP/SIMD register")
    } else if (k == 2) {
        concat(fn_name, "@", idx.to_string(), ": private thread-context word escapes into an FP/SIMD register")
    } else if (al_eq(head(ins), sym("bl")) && (!(xav_a64_unwind_deliver_err(xav_i1(ins), st) == ""))) {
        concat(fn_name, "@", idx.to_string(), ": ", xav_a64_unwind_deliver_err(xav_i1(ins), st))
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

/// unk-m of a catch-handler entry from throw state `st` (xav-a64-unwind-edges): every x1..x25 is an unknown-offset
/// pointer. The multi-value lanes x1..x7 are dead until a verified multi-value receive revives them (xav-a64-hdlv-post):
/// the thrower, the unwinder (whose rt_arena_unwind_to call may leave the popped record in x1) or this function may have
/// left anything there. x9 and x10 hold the popped record and its prev link (rt_unwind_return leaves the live outer
/// record in x10), x19..x25 what the thrower left, and the other caller-saved x8 and x11..x18 whatever the thrower or the
/// unwinder left: rt_arena_unwind_to leaves the TC pointer x28 + 61440 in x17, a thrower may leave x28 or its catcher's
/// x29 in any of them, and x16 is the handler address. Every x26/x27, and on a trap edge (`trap-p`, whose x0 is this
/// function's own) x0, that held a frame, stack, TC or catch pointer at the throw stays one.
pub fn xav_a64_hdl_unk_m(st: Vec<Val>, trap_p: bool) -> i64 {
    (67108862 | (xav_a64_all_ptr_mask(st) & (if al_truthy(&(trap_p)) { 268435201 } else { 268435200 })))
}

/// sa-m of a catch-handler entry: x16 (the handler address) and every x8..x27, and on a trap edge x0, that held a static
/// label address at the throw (a callee or a trap may leave it as it was).
pub fn xav_a64_hdl_sa_m(st: Vec<Val>, trap_p: bool) -> i64 {
    (65536 | (al_at(st, 25) & (if al_truthy(&(trap_p)) { 268435201 } else { 268435200 })))
}

/// hdlv of a catch-handler entry (xav-a64-hdlv-post): the dead lanes x1..x7 with FRESH (510), and as dead scratch every
/// x8 and x11..x17 that held no frame, stack, TC or catch pointer at the throw (xav-a64-dead-spill-p).
pub fn xav_a64_hdl_hdlv(st: Vec<Val>) -> i64 {
    (510 | xav_a64_dead_bits((260352 & (xav_a64_all_ptr_mask(st) ^ -1))))
}

/// GPR mask of the dead scratch registers x8 and x11..x17 that the facts `h` record (hdlv bit 51 for x8, bits 52..58 for
/// x11..x17).
// local
fn xav_a64_dead_m(h: i64) -> i64 {
    ((if ((h & xav_bit(51)) == 0) { 0 } else { 256 }) | al_wrap((((h >> 52) & 127) << 11)))
}

/// hdlv bits (51..58) recording the dead scratch registers of GPR mask `m` (its x8 and x11..x17, xav-a64-dead-m).
// local
fn xav_a64_dead_bits(m: i64) -> i64 {
    ((if ((m & 256) == 0) { 0 } else { xav_bit(51) }) | al_wrap((((m >> 11) & 127) << 52)))
}

/// True when `ins` spills a dead scratch register whole into an own stack word: a `str-x` / `stur-x` of a register in
/// the dead scratch set (xav-a64-dead-m) whose only pointer fact is its unknown-offset taint, through sp, x29 or an exact
/// stack pointer, to an aligned word at or above sp. The compiler's call staging saves and restores x11 around a TC
/// extra-argument store this way after a handler joins; the word is marked (eslots bit 4), its reloads stay dead
/// unknown-offset pointers (xav-a64-link-load-kind, xav-a64-hdlv-dead) and no other store of a dead register passes.
pub fn xav_a64_dead_spill_p(ins: Vec<Val>, st: Vec<Val>) -> bool {
    if (al_eq(head(ins), sym("str-x")) || al_eq(head(ins), sym("stur-x"))) {
        {
            let r = xav_i1(ins);
            if al_truthy(&(fixnump(r))) {
                if (r >= 0) {
                    if (r < 18) {
                        if (!((xav_a64_dead_m(al_at(st, 31)) & xav_bit(r)) == 0)) {
                            if (!((al_at(st, 16) & xav_bit(r)) == 0)) {
                                if (((al_at(st, 17) | (al_at(st, 18) | al_at(st, 19))) & xav_bit(r)) == 0) {
                                    if (!(al_at(st, 14)).contains_key(r)) {
                                        if (!(al_at(st, 15)).contains_key(r)) {
                                            if al_truthy(&(fixnump(xav_i2(ins)))) {
                                                if al_truthy(&(fixnump(xav_i3(ins)))) {
                                                    {
                                                        let (is_stk, boff) = xav_a64_stk_base_off(xav_i2(ins), st);
                                                        let w = al_wrap((boff + xav_i3(ins)));
                                                        (if al_truthy(&(is_stk)) { (((w & 7) == 0) && (w >= al_at(st, 0))) } else { None })
                                                    }
                                                } else {
                                                    None
                                                }
                                            } else {
                                                None
                                            }
                                        } else {
                                            None
                                        }
                                    } else {
                                        None
                                    }
                                } else {
                                    None
                                }
                            } else {
                                None
                            }
                        } else {
                            None
                        }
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

/// elig-m of a catch-handler entry: only x0, the delivered value, which on a trap edge is this function's own x0 and
/// eligible only if it was at the throw; a dead lane x1..x7 becomes eligible only when a verified receive revives it.
pub fn xav_a64_hdl_elig_m(st: Vec<Val>, trap_p: bool) -> i64 {
    if al_truthy(&(trap_p)) {
        (al_at(st, 22) & 1)
    } else {
        1
    }
}

/// True when `c` is an exact `consts` value (xav-a64-step-consts): a 64-bit word whose bits 48..63 all equal its sign,
/// which keeps it clear of the far-negative code-address markers.
pub fn xav_a64_k48_p(c: i64) -> bool {
    ((c >= -281474976710656) && (c < 281474976710656))
}

/// `consts` with GPR `rd` set to the 64-bit word of low 48 bits `lo` and high 16 bits `hi` when that word is exact
/// (xav-a64-k48-p: `hi` 0 or 65535, such as `movn rd 3 0`, -4, or a `movk rd 0 3` on a 48-bit constant), else
/// without `rd`.
pub fn xav_a64_put_k48(consts: XaiIntIntMap, rd: i64, lo: i64, hi: i64) -> XaiIntIntMap {
    if (hi == 0) {
        map_put(consts, rd, lo)
    } else if (hi == 65535) {
        map_put(consts, rd, al_wrap((lo - 281474976710656)))
    } else {
        map_del(consts, rd)
    }
}

/// Low 48 bits of the word `movz` / `movn` `op` writes from the 16-bit `imm` at halfword `hw`.
pub fn xav_a64_movw_lo(op: Val, imm: i64, hw: i64) -> i64 {
    let w = (if (hw <= 2) { al_wrap((imm << (al_wrap((hw * 16)) & 63))) } else { 0 });
    if al_eq(op, sym("movn")) {
        (w ^ 281474976710655)
    } else {
        w
    }
}

/// High 16 bits (48..63) of the word `movz` / `movn` `op` writes from the 16-bit `imm` at halfword `hw`.
pub fn xav_a64_movw_hi(op: Val, imm: i64, hw: i64) -> i64 {
    let w = (if (hw <= 2) { 0 } else { imm });
    if al_eq(op, sym("movn")) {
        (w ^ 65535)
    } else {
        w
    }
}

/// True when GPR `r` of `st` holds an exact constant (consts, slot 13, xav-a64-k48-p) whose low 3 bits are the closure
/// tag 4: a forged closure, which no allocation made and which a handler would dispatch as a delivered value.
// local
fn xav_a64_forged_clo_const_p(r: i64, st: Vec<Val>) -> bool {
    if (al_at(st, 13)).contains_key(r) {
        {
            let c = (al_at(st, 13)).get(r);
            (if al_truthy(&(xav_a64_k48_p(c))) { ((c & 7) == 4) } else { None })
        }
    } else {
        None
    }
}

/// Mask of the lanes x0..x7 of `st` from lane `r` on that hold a forged closure constant (xav-a64-forged-clo-const-p).
// local
fn xav_a64_forged_lanes(st: Vec<Val>, r: i64, acc: i64) -> i64 {
    if (r > 7) {
        acc
    } else {
        xav_a64_forged_lanes(st, al_wrap((r + 1)), (if al_truthy(&(xav_a64_forged_clo_const_p(r, st))) { (acc | xav_bit(r)) } else { acc }))
    }
}

/// "" or why branch or call target `tgt` hands a frame, stack, TC or catch pointer or a forged closure constant
/// (xav-a64-forged-clo-const-p) to a catch handler: rt_unwind_return delivers x0 as the caught value, which the handler
/// takes as a plain value it may dispatch as a closure, as a caller takes `ret`'s x0. Any other value is trusted like a
/// returned one (the call-boundary model; an ALU result may be a fixnum or a tagged fresh allocation).
pub fn xav_a64_unwind_deliver_err(tgt: Val, st: Vec<Val>) -> String {
    if (!(tgt == "rt_unwind_return")) {
        ""
    } else if (!((1 & xav_a64_all_ptr_mask(st)) == 0)) {
        "catch-return value x0 is a frame/stack/TC pointer"
    } else if al_truthy(&(xav_a64_forged_clo_const_p(0, st))) {
        "catch-return value x0 is a forged closure (an exact tag-4 constant)"
    } else {
        ""
    }
}

/// Unwind edges of a trap branch to `tgt` in state `st` (xav-a64-term-throw-edges): the delivered x0 is checked
/// (xav-a64-unwind-deliver-err), then the edge to the innermost own handler is a trap edge (x0 is this function's own).
pub fn xav_a64_trap_unwind_edges(st: Vec<Val>, tgt: Val, fn_name: String, idx: i64) -> (bool, Vec<Val>, String) {
    let de = xav_a64_unwind_deliver_err(tgt, st);
    if (de == "") {
        xav_a64_unwind_edges(st, al_at(st, 26), fn_name, idx, true)
    } else {
        (None, None, concat(fn_name, "@", idx.to_string(), ": ", de))
    }
}

/// Return the length of the exact atomic `h.catch-ret` unwind tail ending block `[s, e)`, or 0: the 5-instruction
/// `ldr-x 29 9 8; ldr-x 16 9 16; mov-rr 31 16; ldr-x 16 9 24; br 16`, or the 4-instruction form whose first two
/// loads the AArch64 peephole fused into `ldp-off 29 16 9 1` (the same two words [x9 + 8] and [x9 + 16]), which the
/// multi-value catch-return path emits after publishing its values.
// local
fn xav_a64_catch_unwind_len(imap: Vec<Val>, s: i64, e: i64) -> i64 {
    if (!((al_wrap((e - s)) >= 4) &&
        (al_at(imap, al_wrap((e - 3))) == vec![sym("mov-rr"), 31, 16]) &&
        (al_at(imap, al_wrap((e - 2))) == vec![sym("ldr-x"), 16, 9, 24]) &&
        (al_at(imap, al_wrap((e - 1))) == vec![sym("br"), 16]))) {
        0
    } else if ((al_wrap((e - s)) >= 5) &&
        (al_at(imap, al_wrap((e - 5))) == vec![sym("ldr-x"), 29, 9, 8]) &&
        (al_at(imap, al_wrap((e - 4))) == vec![sym("ldr-x"), 16, 9, 16])) {
        5
    } else if (al_at(imap, al_wrap((e - 4))) == vec![sym("ldp-off"), 29, 16, 9, 1]) {
        4
    } else {
        0
    }
}

/// "" or why the inline catch unwind tail (xav-a64-catch-unwind-len) of a block in state `st` may not transfer: x9 must
/// be a verified non-null catch top, no own record may still be installed, and the delivered values x0..x7 may hold no
/// frame, stack, TC or catch pointer and no forged closure constant (the handler revives them as plain values it may
/// dispatch once its count check passes).
pub fn xav_a64_catch_tail_err(st: Vec<Val>) -> String {
    let pm = (255 & xav_a64_all_ptr_mask(st));
    let fm = xav_a64_forged_lanes(st, 0, 0);
    if (!((!((al_at(st, 20) & 2) == 0)) && (!((al_at(st, 17) & xav_bit(9)) == 0)))) {
        "catch unwind tail without verified non-null catch-top in x9"
    } else if al_truthy(&(xav_a64_hstk_live_p(al_at(st, 26)))) {
        "catch unwind tail with own catch record still installed"
    } else if (!(pm == 0)) {
        concat("catch unwind tail delivers a frame/stack/TC pointer in x", (xav_first_bit_loop(pm, 0)).to_string())
    } else if (!(fm == 0)) {
        concat("catch unwind tail delivers a forged closure (an exact tag-4 constant) in x", (xav_first_bit_loop(fm, 0)).to_string())
    } else {
        ""
    }
}

/// Post-step hook of the AArch64 step (xav-a64-step-inst) on its post-state `nst`: a dead scratch spill
/// (xav-a64-dead-spill-p) marks its stack word (eslots bit 4) and the handler delivery facts advance (xav-a64-hdlv-post).
/// A call leaves x16 and x17, the reserved large-offset and veneer temporaries, as dead scratch: a runtime routine that
/// stores beyond [x28 + 32760] returns with a TC pointer such as x28 + 61440 in x17, and compiled code only overwrites
/// them or saves and restores them around a large-offset frame access.
pub fn xav_a64_step_post(ins: Vec<Val>, st: Vec<Val>, nst: Vec<Val>) -> Vec<Val> {
    let op = head(ins);
    let n1 = if al_truthy(&(xav_a64_dead_spill_p(ins, st))) {
        {
            let (_s, boff) = xav_a64_stk_base_off(xav_i2(ins), st);
            let w = al_wrap((boff + xav_i3(ins)));
            map_put(nst, 23, map_put(al_at(nst, 23), w, (al_map_get_or(al_at(nst, 23), w, 0) | 4)))
        }
    } else {
        nst
    };
    let n2 = xav_a64_hdlv_post(ins, st, n1);
    if (al_eq(op, sym("bl")) || al_eq(op, sym("blr"))) {
        map_put(map_put(n2, 16, (al_at(n2, 16) | 196608)), 31, (al_at(n2, 31) | xav_a64_dead_bits(196608)))
    } else {
        n2
    }
}

/// Handler delivery facts (state slot 31, `hdlv`), set at a catch-handler entry (xav-a64-hdl-hdlv) and only weakened
/// afterwards: bits 1..7 (DLV) the dead lanes x1..x7 still as the unwinder left them; 256 (FRESH) the multi-value count
/// [x28 + 216] and marker [x28 + 224] unchanged since entry; 512 (MKOK) the entry marker proven equal to x29 on this path;
/// 1024 (EQM) the flags hold `entry marker == x29`; 2048 (GTV) the flags satisfy `gt` only when the entry marker equals
/// x29 and the entry count exceeds J (bits 12..14); bits 15..32 x0..x17 holding the entry marker; bits 33..50 x0..x17
/// holding the entry count; bits 51..58 the dead scratch registers (xav-a64-dead-m, xav-a64-hdlv-dead). A merge ANDs the
/// delivery facts, which keeps each sound (J only shrinks; xav-a64-hdlv-merge). Every path into a user handler writes
/// the marker last: rt_unwind_return clears it and the inline multi-value catch unwind publishes the record's x29 with
/// the count after delivering its values in x0..x7, so `entry marker == x29` (this frame's x29) and `entry count > k`
/// prove lane k was delivered. A frame teardown or any x29 move (the post-state `nst` without its frame record pushed
/// and x29 set, or at another frame-pointer offset) ends the delivery facts, since the marker then no longer names this
/// frame.
pub fn xav_a64_hdlv_post(ins: Vec<Val>, st: Vec<Val>, nst: Vec<Val>) -> Vec<Val> {
    let h = al_at(st, 31);
    if ((h == 0) && (!(al_eq(head(ins), sym("ldr-x")))) && (!(al_eq(head(ins), sym("ldur-x"))))) {
        nst
    } else {
        let hl = if (al_truthy(&(al_at(nst, 1))) && al_truthy(&(al_at(nst, 2))) && (al_at(st, 3) == al_at(nst, 3))) {
            (h & 2251799813685247)
        } else {
            0
        };
        let n2 = map_put(nst, 31, ((if (hl == 0) { 0 } else { xav_a64_hdlv_next(ins, st, hl) }) | xav_a64_hdlv_dead(ins, st, h)));
        if ((!(hl == 0)) && al_truthy(&(xav_a64_hdlv_revive_p(ins, st, hl)))) {
            let d = xav_i1(ins);
            map_put(map_put(n2, 16, (al_at(n2, 16) & (xav_bit(d) ^ 2147483647))), 22, if al_truthy(&(xav_a64_elig_reg_p(xav_i3(ins), al_at(st, 22)))) {
                (al_at(n2, 22) | xav_bit(d))
            } else {
                al_at(n2, 22)
            })
        } else {
            n2
        }
    }
}

/// Dead scratch bits (hdlv 51..58) after `ins` from facts `h`: a write retires its registers, while a copy of a dead
/// register or a whole-word reload of a marked dead stack word (eslots bit 4) at or above sp into x8 or x11..x17 makes
/// the destination dead (a stale word below sp keeps its mark but grants no spill permission).
// local
fn xav_a64_hdlv_dead(ins: Vec<Val>, st: Vec<Val>, h: i64) -> i64 {
    let op = head(ins);
    let dm = xav_a64_dead_m(h);
    let d = (dm & (xav_a64_gpr_write_mask(ins) ^ -1));
    let rd = if ((al_eq(op, sym("ldr-x")) || al_eq(op, sym("ldur-x")) || al_eq(op, sym("mov-rr"))) &&
            al_truthy(&(fixnump(xav_i1(ins))))) {
        xav_i1(ins)
    } else {
        -1
    };
    xav_a64_dead_bits((if (!((rd >= 0) && (rd < 18) && al_truthy(&(fixnump(xav_i2(ins)))))) { d } else { (if al_eq(op, sym("mov-rr")) { if ((xav_i2(ins) < 18) && (!((dm & xav_bit(xav_i2(ins))) == 0))) {
        (d | xav_bit(rd))
    } else {
        d
    } } else { (if (!al_truthy(&(fixnump(xav_i3(ins))))) { d } else { {
        let (is_stk, boff) = xav_a64_stk_base_off(xav_i2(ins), st);
        let w = al_wrap((boff + xav_i3(ins)));
        if (al_truthy(&(is_stk)) && (w >= al_at(st, 0)) && ((al_map_get_or(al_at(st, 23), w, 0) & 4) == 4)) {
            (d | xav_bit(rd))
        } else {
            d
        }
    } }) }) }))
}

/// Handler delivery facts of a CFG join of states `a` and `b` (xav-a64-st-merge): the lane, count and flag facts hold
/// only when they hold on both edges (AND), and a register stays dead scratch when it is an unknown-offset pointer on an
/// edge and, on each edge, either dead scratch or no frame, stack, TC or catch pointer at all.
pub fn xav_a64_hdlv_merge(a: Vec<Val>, b: Vec<Val>) -> i64 {
    let ha = al_at(a, 31);
    let hb = al_at(b, 31);
    (((ha & hb) & 2251799813685247) | xav_a64_dead_bits(((al_at(a, 16) | al_at(b, 16)) & ((xav_a64_dead_m(ha) | (xav_a64_all_ptr_mask(a) ^ -1)) & (xav_a64_dead_m(hb) | (xav_a64_all_ptr_mask(b) ^ -1))))))
}

/// True when `ins` is the receive's `csel d k s "gt"` reviving dead lane k (1..7, still in DLV of `h`) into d: the flags
/// satisfy `gt` only when the entry marker equals x29 and the entry count exceeds J >= k (GTV), so a selected x_k holds
/// a delivered value, and s (the tagged nil selected otherwise) holds no pointer, static address or dead lane.
// local
fn xav_a64_hdlv_revive_p(ins: Vec<Val>, st: Vec<Val>, h: i64) -> bool {
    if al_eq(head(ins), sym("csel")) {
        if (xav_i4(ins) == "gt") {
            if (!((h & 2048) == 0)) {
                {
                    let d = xav_i1(ins);
                    let k = xav_i2(ins);
                    let s = xav_i3(ins);
                    if al_truthy(&(fixnump(d))) {
                        if (d >= 0) {
                            if (d < 31) {
                                if al_truthy(&(fixnump(k))) {
                                    if (k >= 1) {
                                        if (k <= ((h >> 12) & 7)) {
                                            if (!((h & xav_bit(k)) == 0)) {
                                                if al_truthy(&(fixnump(s))) {
                                                    ((s >= 0) && ((s < 31) && (((xav_a64_all_ptr_mask(st) | al_at(st, 25)) & xav_bit(s)) == 0)))
                                                } else {
                                                    None
                                                }
                                            } else {
                                                None
                                            }
                                        } else {
                                            None
                                        }
                                    } else {
                                        None
                                    }
                                } else {
                                    None
                                }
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
        } else {
            None
        }
    } else {
        None
    }
}

/// Handler delivery facts after `ins` from state `st` with facts `h` (xav-a64-hdlv-post): a call ends them; a write
/// retires the lanes and the marker/count registers it overwrites; a store overlapping TC [216, 232) ends FRESH; a load of
/// the marker or count while FRESH records its register (xav-a64-hdlv-loads); the flag facts follow xav-a64-hdlv-flags.
// local
fn xav_a64_hdlv_next(ins: Vec<Val>, st: Vec<Val>, h: i64) -> i64 {
    let wm = xav_a64_gpr_write_mask(ins);
    let dlv = (h & (254 & (wm ^ 2147483647)));
    let keep = ((wm ^ 2147483647) & 262143);
    let fresh = (!((h & 256) == 0));
    if ((dlv == 0) || al_eq(head(ins), sym("bl")) || al_eq(head(ins), sym("blr"))) {
        0
    } else {
        let (mr, cr) = xav_a64_hdlv_loads(ins, st, fresh, ((h >> 15) & keep), ((h >> 33) & keep));
        (dlv | (if (al_truthy(&(fresh)) && (!(al_truthy(&(xav_a64_hdlv_mv_store_p(ins, st)))))) {
            256
        } else {
            0
        } | ((h & 512) | (xav_a64_hdlv_flags(ins, st, h) | (al_wrap((mr << 15)) | al_wrap((cr << 33)))))))
    }
}

/// True when store `ins` may write the multi-value count or marker (TC bytes [216, 232) through x28 or a TC pointer).
// local
fn xav_a64_hdlv_mv_store_p(ins: Vec<Val>, st: Vec<Val>) -> bool {
    let (is_st, base, lo, hi) = xav_a64_store_span(ins);
    if al_truthy(&(is_st)) {
        {
            let (is_tc, toff) = xav_a64_tc_base_off(base, al_at(st, 14));
            if al_truthy(&(is_tc)) {
                ((al_wrap((toff + lo)) < 232) && (al_wrap((toff + hi)) > 216))
            } else {
                None
            }
        }
    } else {
        None
    }
}

/// Entry marker / count registers `(mr cr)` (x0..x17 masks, written registers already retired) after `ins`: while FRESH
/// a qword load of the marker [x28 + 224] or the count [x28 + 216] (ldr-x, ldur-x, or either half of an ldp-off with two
/// distinct destinations, through x28 or an exact TC pointer) records its destination.
// local
fn xav_a64_hdlv_loads(ins: Vec<Val>, st: Vec<Val>, fresh: Val, mr: i64, cr: i64) -> (i64, i64) {
    let op = head(ins);
    if (!(al_truthy(&(fresh)) &&
        (al_eq(op, sym("ldr-x")) ||
            al_eq(op, sym("ldur-x")) ||
            (al_eq(op, sym("ldp-off")) && (!(xav_i1(ins) == xav_i2(ins))))))) {
        (mr, cr)
    } else {
        let (is_tc, toff) = xav_a64_tc_base_off((if al_eq(op, sym("ldp-off")) { xav_i3(ins) } else { xav_i2(ins) }), al_at(st, 14));
        if (!al_truthy(&(is_tc))) {
            (mr, cr)
        } else {
            let t0 = al_wrap((toff + (if al_eq(op, sym("ldp-off")) { al_wrap((8 * xav_i4(ins))) } else { xav_i3(ins) })));
            let b1 = (if (xav_i1(ins) < 18) { xav_bit(xav_i1(ins)) } else { 0 });
            let b2 = (if (al_eq(op, sym("ldp-off")) && (xav_i2(ins) < 18)) { xav_bit(xav_i2(ins)) } else { 0 });
            ((mr | ((if (t0 == 224) { b1 } else { 0 }) | (if (t0 == 216) { b2 } else { 0 }))), (cr | ((if (t0 == 216) { b1 } else { 0 }) | (if (t0 == 208) { b2 } else { 0 }))))
        }
    }
}

/// Flag facts (EQM, GTV and J of xav-a64-hdlv-post, at their bit positions) after `ins`: `cmp-r m 29` (either order)
/// with an entry-marker m in the active frame gives EQM; `ccmp-i c j 4 cc` with an entry-count c gives GTV with J =
/// min(j, 7) when `cc` is "eq" under EQM or "gt" under GTV (a failed condition sets NZCV 4, so `gt` fails); `cmp-i c j`
/// does under MKOK; movz, mov-rr and csel set no flags and keep them; every other instruction clears them.
// local
fn xav_a64_hdlv_flags(ins: Vec<Val>, st: Vec<Val>, h: i64) -> i64 {
    let op = head(ins);
    let __xar_case_k = op;
    if __xar_case_k == sym("movz") || __xar_case_k == sym("mov-rr") || __xar_case_k == sym("csel") {
        (h & 31744)
    } else if __xar_case_k == sym("cmp-r") {
        let a = xav_i1(ins);
        let b = xav_i2(ins);
        let mr = (h >> 15);
        if (al_truthy(&(al_at(st, 1))) &&
            al_truthy(&(al_at(st, 2))) &&
            (((b == 29) && (a < 18) && (!((mr & xav_bit(a)) == 0))) ||
                ((a == 29) && (b < 18) && (!((mr & xav_bit(b)) == 0))))) {
            1024
        } else {
            0
        }
    } else if __xar_case_k == sym("ccmp-i") || __xar_case_k == sym("cmp-i") {
        let c = xav_i1(ins);
        let j = xav_i2(ins);
        if (al_truthy(&(fixnump(c))) &&
            (c < 18) &&
            (!(((h >> 33) & xav_bit(c)) == 0)) &&
            al_truthy(&(fixnump(j))) &&
            (j >= 0) &&
            al_truthy(&(if al_eq(op, sym("cmp-i")) {
                (!((h & 512) == 0))
            } else {
                (
                    (xav_i3(ins) == 4) &&
                    (
                        ((xav_i4(ins) == "eq") && (!((h & 1024) == 0))) ||
                        ((xav_i4(ins) == "gt") && (!((h & 2048) == 0)))
                    )
                )
            }))) {
            (2048 | al_wrap(((if (j < 7) { j } else { 7 }) << 12)))
        } else {
            0
        }
    } else {
        0
    }
}

/// xav-a64-refine-branch plus the receive's marker check: a `bcond` on flags holding `entry marker == x29` (EQM) proves
/// the marker on its "eq" edge (taken for `eq`, the fallthrough for `ne`), so MKOK lets the count compare revive lanes.
pub fn xav_a64_refine_branch_mv(imap: Vec<Val>, s: i64, e: i64, st: Vec<Val>) -> (Vec<Val>, Vec<Val>) {
    let (st_t, st_f) = xav_a64_refine_branch(imap, s, e, st);
    let ins0 = al_at(imap, al_wrap((e - 1)));
    if ((!(al_eq(head(ins0), sym("bcond")))) || ((al_at(st, 31) & 1024) == 0)) {
        (st_t, st_f)
    } else if (xav_i1(ins0) == "ne") {
        (st_t, xav_a64_st_set_bit(st_f, 31, 512))
    } else if (xav_i1(ins0) == "eq") {
        (xav_a64_st_set_bit(st_t, 31, 512), st_f)
    } else {
        (st_t, st_f)
    }
}

