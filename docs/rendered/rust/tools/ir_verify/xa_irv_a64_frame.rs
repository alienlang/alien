// [Alien pure view (rust) | 134 fns, 0 structs | 0 effectful]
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
            if (r == 30) {
                true
            } else {
                al_or(
                    xav_a64_tc_reg_p(r, st),
                    || (if (al_at(st, 15)).contains_key(r) { true } else { xav_a64_unk_ptr_reg_p(r, st) })
                )
            }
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

/// Count GPR (non-FP, non-SIMD) types in an AIR-L `(params ...)` or `(rets ...)` list, capped at 8 (`x0..x7`).
// local
fn xav_t2_a64_count_gprs(tys: Val, n: i64) -> i64 {
    if ((!pairp(tys)) || (n >= 8)) {
        n
    } else if (al_truthy(&(xav_t2_rep_fp_p(head(tys)))) || al_truthy(&(xav_t2_rep_simd_p(head(tys))))) {
        xav_t2_a64_count_gprs(tail(tys), n)
    } else {
        xav_t2_a64_count_gprs(tail(tys), al_wrap((n + 1)))
    }
}

/// Collect bound AIR-L `(values rmv-m t2-pm-map)` over MIR entries `fents`: `t2-pm-map` maps each bound MIR function to
/// its AIR-L declared GPR parameter mask `(1 << ng) - 1`, and `rmv-m` maps each bound AIR-L `raw-mv` function with
/// `K >= 2` GPR returns to `(1 << K) - 1` (never trusts dumped MIR `tier2-v1` headers; verified at every `ret`/tail).
// local
fn xav_t2_a64_air_maps_loop(fents: Val, pos_afns: Val, fmap: Val, rmv_m: XaiStrIntMap, pm_m: XaiStrIntMap) -> (XaiStrIntMap, XaiStrIntMap) {
    if (!pairp(fents)) {
        (rmv_m, pm_m)
    } else {
        let fe = head(fents);
        let pafn = (if pairp(pos_afns) { head(pos_afns) } else { None });
        let next_p = (if pairp(pos_afns) { tail(pos_afns) } else { None });
        let fn_name = (if (pairp(fe) && stringp(nth(0, fe))) { nth(0, fe) } else { None });
        if (!stringp(fn_name)) {
            xav_t2_a64_air_maps_loop(tail(fents), next_p, fmap, rmv_m, pm_m)
        } else {
            let (ok, _msg, afn) = xav_t2_bind_one_air_fn(fe, fn_name, fmap, pafn, true);
            if ((!al_truthy(&(ok))) || afn.is_none()) {
                xav_t2_a64_air_maps_loop(tail(fents), next_p, fmap, rmv_m, pm_m)
            } else {
                let parts = xav_t2_air_fn_parts(afn);
                let ng = (if parts.is_none() { 8 } else { xav_t2_a64_count_gprs(nth(0, parts), 0) });
                let pm = al_wrap((xav_bit(ng) - 1));
                let conv = (if parts.is_none() { "legacy" } else { xav_t2_air_conv(nth(2, parts)) });
                let kr = if ((!parts.is_none()) && al_truthy(&(xav_t2_conv_has_p(conv, "raw-mv")))) {
                    xav_t2_a64_count_gprs(nth(1, parts), 0)
                } else {
                    0
                };
                xav_t2_a64_air_maps_loop(tail(fents), next_p, fmap, (if (kr >= 2) { map_put(rmv_m, fn_name, al_wrap((xav_bit(kr) - 1))) } else { rmv_m }), map_put(pm_m, fn_name, pm))
            }
        }
    }
}

/// Build `(values rmv-m t2-pm-map)` from bound AIR-L module `lmod` (empty maps when `lmod` is absent).
pub fn xav_t2_a64_air_maps(fents: Val, lmod: Val) -> (XaiStrIntMap, XaiStrIntMap) {
    let afns = (if lmod.is_none() { None } else { xav_t2_lmod_funcs(lmod) });
    if (afns.is_none() || (!pairp(fents))) {
        (HashMap::new(), HashMap::new())
    } else {
        xav_t2_a64_air_maps_loop(fents, (if (xav_list_len(fents) == xav_list_len(afns)) { afns } else { None }), xav_t2_air_fn_map(afns, HashMap::new()), HashMap::new(), HashMap::new())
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
                (al_truthy(&(al_at(st, 2))) && (lo < al_wrap((al_at(st, 3) + 16))) && (hi > al_at(st, 3))) ||
                ((al_at(st, 21) < 0) && (lo < al_wrap((al_at(st, 21) + 16))) && (hi > al_at(st, 21))) ||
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
        } else if ((b == 29) || (b == 30) || al_truthy(&(xav_a64_unk_ptr_reg_p(b, st)))) {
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

/// Reject any own-frame stack load (GPR or FP/SIMD, single or pair, other than the verified epilogue/catch-spill
/// `ldp-post`) that reads stack bytes allocated in this frame and never written since (state slot 32). "" or why.
// local
fn xav_a64_unwritten_read_err(ins: Vec<Val>, st: Vec<Val>, fn_name: String, idx: i64) -> String {
    let u = al_at(st, 32);
    if u.is_none() {
        ""
    } else {
        let op = head(ins);
        let __xar_case_k = op;
        if __xar_case_k == sym("ldur-x") || __xar_case_k == sym("ldr-x") || __xar_case_k == sym("ldur-w") || __xar_case_k == sym("ldr-w") || __xar_case_k == sym("ldursw-x") || __xar_case_k == sym("ldrsw-x") || __xar_case_k == sym("ldur-h") || __xar_case_k == sym("ldr-h") || __xar_case_k == sym("ldursh-x") || __xar_case_k == sym("ldrsh-x") || __xar_case_k == sym("ldur-b") || __xar_case_k == sym("ldr-b") || __xar_case_k == sym("ldursb-x") || __xar_case_k == sym("ldrsb-x") || __xar_case_k == sym("ldur-d") || __xar_case_k == sym("ldr-d") || __xar_case_k == sym("ldur-s") || __xar_case_k == sym("ldr-s") || __xar_case_k == sym("ldur-q") || __xar_case_k == sym("ldr-q") || __xar_case_k == sym("ldp-off") || __xar_case_k == sym("ldp-post") || __xar_case_k == sym("ldp-d-off") || __xar_case_k == sym("ldp-q-off") || __xar_case_k == sym("ldar-x") || __xar_case_k == sym("ldar-w") || __xar_case_k == sym("ldar-h") || __xar_case_k == sym("ldar-b") || __xar_case_k == sym("ldaxr-x") || __xar_case_k == sym("ldaxr-w") || __xar_case_k == sym("ldaxr-h") || __xar_case_k == sym("ldaxr-b") {
            if ((ins == vec![sym("ldp-post"), 29, 30, 31, 2]) || (ins == vec![sym("ldp-post"), 9, 30, 31, 2])) {
                ""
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
                let w = xav_a64_load_width(op);
                let (is_stk, boff) = xav_a64_stk_base_off(b, st);
                if (!al_truthy(&(is_stk))) {
                    ""
                } else {
                    let lo = al_wrap((boff + off));
                    let hi = al_wrap((lo + w));
                    if al_truthy(&(xav_us_hit_p(u, lo, hi))) {
                        concat(fn_name, "@", idx.to_string(), ": read of unwritten stack bytes [", lo.to_string(), "..", hi.to_string(), ")")
                    } else {
                        ""
                    }
                }
            }
        } else {
            ""
        }
    }
}

/// Proven upper bound `N >= 0` of staged-array count GPR `r` (from `ubnds`/`um` and non-negative `consts <= 65536`),
/// or `-1` when `r` has no proven bound.
// local
fn xav_a64_staged_max_cnt(st: Vec<Val>, r: i64) -> i64 {
    let has_u = (!((al_at(st, 7) & xav_bit(r)) == 0));
    let u1 = (if al_truthy(&(has_u)) { al_wrap(((al_at(st, 6)).get(r) - 1)) } else { -1 });
    let has_c = (
        (al_at(st, 13)).contains_key(r) &&
        (((al_at(st, 13)).get(r) >= 0) && ((al_at(st, 13)).get(r) <= 65536))
    );
    let u2 = (if al_truthy(&(has_c)) { (al_at(st, 13)).get(r) } else { -1 });
    if (al_truthy(&(has_u)) && al_truthy(&(has_c))) {
        if (u1 < u2) {
            u1
        } else {
            u2
        }
    } else if al_truthy(&(has_u)) {
        u1
    } else if al_truthy(&(has_c)) {
        u2
    } else {
        -1
    }
}

/// Check the AArch64 staged-argument array `(cnt-reg = argc, base-reg = argv)` for variadic `rt_b_*` (`x0, x1`) and
/// `rt_call_clo` (`x1, x2`): `cnt-reg` must be non-pointer and live (not call-clobbered-dead) with a proven upper bound
/// `N`; when `N > 0`, `base-reg` must be an aligned own-frame stack pointer whose entire `[boff, boff + 8*N)` footprint
/// lies within `[sp, lim)`, avoids saved `x9`/`x30`, holds only written bytes (`us`) and contains no dead spill
/// (`eslots` bits 4 or 8). "" or why.
pub fn xav_a64_staged_window_err(st: Vec<Val>, cnt_reg: i64, base_reg: i64, tgt: String, fn_name: String, idx: i64) -> String {
    let pm = (xav_a64_all_ptr_mask(st) | al_at(st, 33));
    let max_cnt = xav_a64_staged_max_cnt(st, cnt_reg);
    if (!((pm & xav_bit(cnt_reg)) == 0)) {
        concat(fn_name, "@", idx.to_string(), ": frame/stack/TC pointer passed as staged-array count in x", cnt_reg.to_string(), " to ", tgt)
    } else if (max_cnt < 0) {
        concat(fn_name, "@", idx.to_string(), ": staged-array count in x", cnt_reg.to_string(), " has no proven upper bound for ", tgt)
    } else if (max_cnt <= 0) {
        ""
    } else {
        let (is_stk, boff) = xav_a64_stk_base_off(base_reg, st);
        if (!al_truthy(&(is_stk))) {
            concat(fn_name, "@", idx.to_string(), ": staged-array base in x", base_reg.to_string(), " is not a tracked own-stack pointer for ", tgt)
        } else {
            let end = al_wrap((boff + al_wrap((8 * max_cnt))));
            let lim = (if (al_truthy(&(al_at(st, 1))) || al_truthy(&(al_at(st, 2)))) { al_at(st, 3) } else { 0 });
            let x9s = al_at(st, 21);
            if (!((boff & 7) == 0)) {
                concat(fn_name, "@", idx.to_string(), ": staged-array base [", boff.to_string(), "] is not 8-byte aligned for ", tgt)
            } else if (boff < al_at(st, 0)) {
                concat(fn_name, "@", idx.to_string(), ": staged-array base [", boff.to_string(), "] below allocated stack sp for ", tgt)
            } else if (end > lim) {
                concat(fn_name, "@", idx.to_string(), ": staged-array footprint [", boff.to_string(), "..", end.to_string(), ") overlaps saved x29/x30 or caller frame for ", tgt)
            } else if ((x9s < 0) && (boff < al_wrap((x9s + 16))) && (end > x9s)) {
                concat(fn_name, "@", idx.to_string(), ": staged-array footprint [", boff.to_string(), "..", end.to_string(), ") overlaps saved x9/x30 spill for ", tgt)
            } else if al_truthy(&(xav_us_hit_p(al_at(st, 32), boff, end))) {
                concat(fn_name, "@", idx.to_string(), ": staged-array footprint [", boff.to_string(), "..", end.to_string(), ") contains unwritten stack bytes for ", tgt)
            } else if al_truthy(&(xav_a64_word_bit_overlap_p(al_at(st, 23), boff, end, 12))) {
                concat(fn_name, "@", idx.to_string(), ": staged-array footprint [", boff.to_string(), "..", end.to_string(), ") contains dead scratch spill for ", tgt)
            } else {
                ""
            }
        }
    }
}

/// Format the diagnostic for passing a pointer or call-clobbered dead register in `bad` (`x0..x30`) to `tgt`.
// local
fn xav_a64_arg_bad_msg(bad: i64, pm_ptr: i64, tgt: String, fn_name: String, idx: i64) -> String {
    let r = xav_first_bit_loop(bad, 0);
    concat(fn_name, "@", idx.to_string(), ": ", if (!((pm_ptr & xav_bit(r)) == 0)) {
        "frame/stack/TC pointer passed in x"
    } else {
        "call-clobbered dead register passed in x"
    }, r.to_string(), " to ", tgt)
}

/// Check argument pointer and call-clobbered-dead provenance for direct `rt_*` and user calls/tail branches on AArch64:
/// enforces staged-array windows on variadic `rt_b_*` and `rt_call_clo`, verified catch-top on `rt_arena_unwind_to`, and
/// rejects frame/stack/TC/catch pointers or call-clobbered dead values in active argument GPRs of fixed-arity `rt_*`
/// helpers and user callees (`ctx` holds `(vec arg-masks raw-mv-map cfgm)`). "" or why.
// local
fn xav_a64_rt_arg_err(tgt: String, st: Vec<Val>, ctx: Vec<Val>, fn_name: String, idx: i64) -> String {
    let pm_ptr = xav_a64_all_ptr_mask(st);
    let pm = (pm_ptr | (al_at(st, 33) & 2147483647));
    let pm8 = (pm & 255);
    if (!(al_truthy(&(xav_str_starts_with_p(tgt, "rt_"))))) {
        let pe = if (pm8 == 0) {
            ""
        } else {
            {
                let am = al_at(ctx, 0);
                let rmv_m = al_at(ctx, 1);
                let cfgm = al_at(ctx, 2);
                let t2_pm = al_at(ctx, 5);
                let has_t2 = ((!t2_pm.is_none()) && t2_pm.contains_key(tgt));
                let pm_cap = (if al_truthy(&(has_t2)) { t2_pm.get(tgt) } else { 255 });
                let need = (if (al_truthy(&(has_t2)) && (!rmv_m.is_none()) && rmv_m.contains_key(tgt)) { pm_cap } else { (if ((!am.is_none()) && am.contains_key(tgt)) { (am.get(tgt) & pm_cap) } else { (if (am.is_none() && (!cfgm.is_none()) && cfgm.contains_key(tgt)) { (if ((pm8 & pm_cap) == 0) { 0 } else { (xav_a64_arg_mask_for(tgt, cfgm) & pm_cap) }) } else { pm_cap }) }) });
                let bad = (pm8 & need);
                if (bad == 0) {
                    ""
                } else {
                    xav_a64_arg_bad_msg(bad, pm_ptr, tgt, fn_name, idx)
                }
            }
        };
        if (pe == "") {
            xav_a64_sa_param_store_err(tgt, st, ctx, fn_name, idx)
        } else {
            pe
        }
    } else if (tgt == "rt_call_clo") {
        let we = xav_a64_staged_window_err(st, 1, 2, tgt, fn_name, idx);
        if (!(we == "")) {
            we
        } else if (!((pm8 & 1) == 0)) {
            xav_a64_arg_bad_msg(1, pm_ptr, tgt, fn_name, idx)
        } else {
            xav_a64_sa_ind_disp_err(tgt, st, ctx, 1, 2, 0, fn_name, idx)
        }
    } else if al_truthy(&(xav_rt_variadic_name_p(tgt))) {
        let we = xav_a64_staged_window_err(st, 0, 1, tgt, fn_name, idx);
        if ((we == "") && ((tgt == "rt_b_funcall") || (tgt == "rt_b_apply"))) {
            xav_a64_sa_ind_disp_err(tgt, st, ctx, 0, 1, 1, fn_name, idx)
        } else {
            we
        }
    } else if (tgt == "rt_arena_unwind_to") {
        if ((!((al_at(st, 20) & 2) == 0)) && (!((al_at(st, 17) & 2) == 0))) {
            ""
        } else {
            concat(fn_name, "@", idx.to_string(), ": rt_arena_unwind_to called without verified non-null catch top in x1")
        }
    } else if (tgt == "rt_alloc_clo") {
        let bad = (pm8 & 15);
        if (bad == 0) {
            ""
        } else {
            xav_a64_arg_bad_msg(bad, pm_ptr, tgt, fn_name, idx)
        }
    } else if (tgt == "rt_tail_guard_chk") {
        let bad = (pm & 2049);
        if (bad == 0) {
            ""
        } else {
            xav_a64_arg_bad_msg(bad, pm_ptr, tgt, fn_name, idx)
        }
    } else if (pm8 == 0) {
        ""
    } else if (tgt == "rt_err_i64_val") {
        if ((pm8 & 1) == 0) {
            ""
        } else {
            xav_a64_arg_bad_msg(1, pm_ptr, tgt, fn_name, idx)
        }
    } else if ((tgt == "rt_tail_guard") ||
        (tgt == "rt_unwind_return") ||
        al_truthy(&(xav_a64_trap_lbl_p(tgt)))) {
        ""
    } else {
        let ar = xav_amir_rt_arity(tgt);
        let bad = (if (ar <= 0) { 0 } else { (pm8 & al_wrap((al_wrap((1 << (ar & 63))) - 1))) });
        if (bad == 0) {
            ""
        } else {
            xav_a64_arg_bad_msg(bad, pm_ptr, tgt, fn_name, idx)
        }
    }
}

/// True when a closure dispatcher of kind `k` (xav-a64-clo-disp-kind) receives a closure-eligible target: x0 eligible
/// (kind 1), or for the variadic kind 2 either argc x0 = 0 or `argv[0]` (x1 an exact stack pointer) an eligible word.
// local
fn xav_a64_clo_elig_ok_p(k: i64, st: Vec<Val>) -> bool {
    if (k == 1) {
        xav_a64_elig_reg_p(0, al_at(st, 22))
    } else {
        (
            ((al_at(st, 13)).contains_key(0) && ((al_at(st, 13)).get(0) == 0)) ||
            (
                (al_at(st, 15)).contains_key(1) &&
                ((al_map_get_or(al_at(st, 23), (al_at(st, 15)).get(1), 0) & 1) == 1)
            )
        )
    }
}

/// True when a closure dispatcher of kind `k` (xav-a64-clo-disp-kind) receives both a verified closure and a valid
/// staged-array window (used for `rt_tail_guard` targets).
pub fn xav_a64_clo_disp_ok_p(k: i64, st: Vec<Val>) -> bool {
    if al_truthy(&(xav_a64_clo_elig_ok_p(k, st))) {
        if (k == 1) {
            (
                (((xav_a64_all_ptr_mask(st) | al_at(st, 33)) & 1) == 0) &&
                (xav_a64_staged_window_err(st, 1, 2, "rt_call_clo", "", 0) == "")
            )
        } else {
            (xav_a64_staged_window_err(st, 0, 1, "rt_b_funcall", "", 0) == "")
        }
    } else {
        None
    }
}

/// Check `x0..x7` and guard-kind `x11` forwarded through a verified `rt_tail_guard` transfer (closure code word in `x10`
/// checks the guarded closure's arity mask; direct function entry in `x10` checks that callee's argument mask). "" or why.
// local
fn xav_a64_tg_arg_err(st: Vec<Val>, ctx: Vec<Val>, m10: i64, fn_name: String, idx: i64) -> String {
    let pm_ptr = xav_a64_all_ptr_mask(st);
    let pm = (pm_ptr | (al_at(st, 33) & 2147483647));
    let pm8 = (pm & 255);
    if (!((pm & 2048) == 0)) {
        xav_a64_arg_bad_msg(2048, pm_ptr, "rt_tail_guard", fn_name, idx)
    } else if (m10 == xav_a64_disp_mark(1)) {
        xav_a64_sa_ind_disp_err("rt_call_clo", st, ctx, 1, 2, 0, fn_name, idx)
    } else if (m10 == xav_a64_disp_mark(2)) {
        xav_a64_sa_ind_disp_err("rt_b_funcall", st, ctx, 0, 1, 1, fn_name, idx)
    } else if ((!((al_at(st, 12) & xav_bit(10)) == 0)) &&
        (!((al_at(st, 11) & xav_bit(9)) == 0)) &&
        al_truthy(&(xav_a64_env_wr_p(st, 10)))) {
        let am = if ((!(pm8 == 0)) || (!(al_at(al_at(ctx, 9), 4) == 0))) {
            xav_env_a_clo_use(al_at(ctx, 3), al_wrap((idx - 1)), 32, 10, true)
        } else {
            0
        };
        let bad = (pm8 & am);
        if (!(bad == 0)) {
            xav_a64_arg_bad_msg(bad, pm_ptr, "rt_tail_guard", fn_name, idx)
        } else {
            xav_a64_sa_ind_store_err(st, ctx, am, fn_name, idx, "rt_tail_guard")
        }
    } else {
        let tg = if (al_at(ctx, 3)).is_none() {
            None
        } else {
            xav_a64_blk_reg_src(al_at(ctx, 3), al_wrap((idx - 1)), 10, 256, true)
        };
        if stringp(tg) {
            xav_a64_rt_arg_err(tg, st, ctx, fn_name, idx)
        } else if (!(pm8 == 0)) {
            xav_a64_arg_bad_msg(pm8, pm_ptr, "rt_tail_guard", fn_name, idx)
        } else {
            xav_a64_sa_ind_store_err(st, ctx, 255, fn_name, idx, "rt_tail_guard")
        }
    }
}

/// Check a direct call or tail branch to a runtime routine or closure/environment sink (A7 + staged-array + pointer args).
pub fn xav_a64_sink_err(tgt: Val, st: Vec<Val>, fn_entries: XaiStrSet, ctx: Vec<Val>, fn_name: String, idx: i64) -> String {
    let consts = al_at(st, 13);
    if (!stringp(tgt)) {
        ""
    } else if (al_truthy(&(xav_a64_env_fn_p(tgt, fn_entries))) &&
        (!((tgt == fn_name) && al_truthy(&(xav_a64_env_en_p(st)))))) {
        concat(fn_name, "@", idx.to_string(), ": function ", tgt, " reads x9 as its closure environment but is entered ", xav_a64_env_entry_why(st, (tgt == fn_name)))
    } else if ((tgt == "rt_tail_guard") &&
        (al_map_get_or(consts, 10, 0) == xav_a64_env_entry_mark()) &&
        al_truthy(&(xav_a64_env_x9_ok_p(st)))) {
        concat(fn_name, "@", idx.to_string(), ": rt_tail_guard target x10 is the entry of another function that reads x9 as its closure", " environment, entered directly, not through the code word of its own closure")
    } else if (xav_a64_clo_disp_kind(tgt) > 0) {
        if (!(al_truthy(&(xav_a64_clo_elig_ok_p(xav_a64_clo_disp_kind(tgt), st))))) {
            concat(fn_name, "@", idx.to_string(), ": closure dispatcher ", tgt, " called with an unverified closure value in ", (if (xav_a64_clo_disp_kind(tgt) == 1) { "x0" } else { "argv[0]" }))
        } else {
            xav_a64_rt_arg_err(tgt, st, ctx, fn_name, idx)
        }
    } else if (tgt == "rt_alloc_clo") {
        let ae = xav_a64_rt_arg_err(tgt, st, ctx, fn_name, idx);
        if (!(ae == "")) {
            ae
        } else if (consts.contains_key(0) &&
            ((consts.get(0) == xav_a64_fn_entry_mark()) ||
                (consts.get(0) == xav_a64_env_entry_mark()) ||
                (consts.get(0) == xav_a64_self_entry_mark()))) {
            ""
        } else {
            concat(fn_name, "@", idx.to_string(), ": rt_alloc_clo code pointer x0 is not a verified function entry")
        }
    } else if ((tgt == "rt_tail_guard") &&
        (!((al_at(st, 12) & xav_bit(10)) == 0)) &&
        (!((al_at(st, 11) & xav_bit(9)) == 0)) &&
        (!(al_truthy(&(xav_a64_env_wr_p(st, 10)))))) {
        concat(fn_name, "@", idx.to_string(), ": rt_tail_guard through x10 with the code word of a guarded closure other than the", " closure environment x9 (mixed closure code word and environment)")
    } else if (tgt == "rt_tail_guard") {
        let m10 = al_map_get_or(consts, 10, 0);
        if (((!((al_at(st, 12) & xav_bit(10)) == 0)) &&
                (!((al_at(st, 11) & xav_bit(9)) == 0)) &&
                al_truthy(&(xav_a64_env_wr_p(st, 10)))) ||
            (m10 == xav_a64_fn_entry_mark()) ||
            ((m10 == xav_a64_self_entry_mark()) && al_truthy(&(xav_a64_env_en_p(st)))) ||
            ((m10 == xav_a64_disp_mark(1)) && al_truthy(&(xav_a64_clo_disp_ok_p(1, st)))) ||
            ((m10 == xav_a64_disp_mark(2)) && al_truthy(&(xav_a64_clo_disp_ok_p(2, st))))) {
            xav_a64_tg_arg_err(st, ctx, m10, fn_name, idx)
        } else {
            concat(fn_name, "@", idx.to_string(), ": rt_tail_guard target x10 is not a verified closure code word or function entry")
        }
    } else {
        xav_a64_rt_arg_err(tgt, st, ctx, fn_name, idx)
    }
}

/// True when `ins` is a whole-word GPR store (`str-x`, `stur-x`, `stp-off`) whose stored reg(s) hit `cd-m` and target
/// an own aligned stack word inside `[sp, lim)`.
pub fn xav_a64_cd_own_spill_p(ins: Vec<Val>, st: Vec<Val>) -> bool {
    let op = head(ins);
    if (al_eq(op, sym("str-x")) || al_eq(op, sym("stur-x")) || al_eq(op, sym("stp-off"))) {
        if al_truthy(&({
                let cd = al_at(st, 33);
                let r1 = xav_i1(ins);
                (
                    ((r1 >= 0) && ((r1 < 31) && (!((cd & xav_bit(r1)) == 0)))) ||
                    (
                        al_eq(op, sym("stp-off")) &&
                        ((xav_i2(ins) >= 0) && ((xav_i2(ins) < 31) && (!((cd & xav_bit(xav_i2(ins))) == 0))))
                    )
                )
            })) {
            {
                let (is_st, sb, lo, hi) = xav_a64_store_span(ins);
                if al_truthy(&(is_st)) {
                    if al_truthy(&(fixnump(sb))) {
                        {
                            let (is_stk, boff) = xav_a64_stk_base_off(sb, st);
                            let elo = al_wrap((boff + lo));
                            let ehi = al_wrap((boff + hi));
                            let lim = (if (al_truthy(&(al_at(st, 1))) || al_truthy(&(al_at(st, 2)))) { al_at(st, 3) } else { 0 });
                            if al_truthy(&(is_stk)) {
                                (((elo & 7) == 0) && ((elo >= al_at(st, 0)) && (ehi <= lim)))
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
        } else {
            None
        }
    } else {
        None
    }
}

/// Mark the own-stack words of a `cd`-dead whole-word GPR store with `eslots` bit 8 and set sticky bit 31 in `cd-m`.
// local
fn xav_a64_mark_cd_own(ins: Vec<Val>, st: Vec<Val>, nst: Vec<Val>) -> Vec<Val> {
    let (_s, sb, lo, _hi) = xav_a64_store_span(ins);
    let (_k, boff) = xav_a64_stk_base_off(sb, st);
    let cd = al_at(st, 33);
    let w0 = al_wrap((boff + lo));
    let es0 = al_at(nst, 23);
    let r1 = xav_i1(ins);
    let es1 = if ((r1 < 31) && (!((cd & xav_bit(r1)) == 0))) {
        map_put(es0, w0, (al_map_get_or(es0, w0, 0) | 8))
    } else {
        es0
    };
    let es2 = if (al_eq(head(ins), sym("stp-off")) &&
            (xav_i2(ins) < 31) &&
            (!((cd & xav_bit(xav_i2(ins))) == 0))) {
        map_put(es1, al_wrap((w0 + 8)), (al_map_get_or(es1, al_wrap((w0 + 8)), 0) | 8))
    } else {
        es1
    };
    if al_eq(es2, es0) {
        nst
    } else {
        map_put(map_put(nst, 23, es2), 33, (al_at(nst, 33) | 2147483648))
    }
}

/// Check whether a memory store attempts to leak a tracked TC/frame/stack/catch pointer or call-clobbered dead register
/// into unchecked memory (dead scratch or `cd`-dead registers may only be spilled whole to an own aligned stack word).
pub fn xav_a64_check_ptr_escape(ins: Vec<Val>, st: Vec<Val>, base: i64, lo: i64, fn_name: String, idx: i64) -> String {
    let op = head(ins);
    let vrm = {
        let __xar_case_k = op;
        if __xar_case_k == sym("casal-x") || __xar_case_k == sym("casal-w") || __xar_case_k == sym("casal-h") || __xar_case_k == sym("casal-b") {
            xav_a64_reg_bit(xav_i2(ins), None)
        } else {
            xav_a64_gpr_val_read_mask(ins)
        }
    };
    let pm = xav_a64_all_ptr_mask(st);
    let esc = (vrm & pm);
    let cd_esc = (vrm & al_at(st, 33));
    if ((esc == 0) && (cd_esc == 0)) {
        ""
    } else if ((esc == 0) &&
        (al_truthy(&(xav_a64_cd_stp_pre_p(ins))) || al_truthy(&(xav_a64_cd_own_spill_p(ins, st))))) {
        ""
    } else if (esc == 0) {
        concat(fn_name, "@", idx.to_string(), ": forbidden store of call-clobbered dead register to memory")
    } else {
        let tc_ptrs = al_at(st, 14);
        let crec_m = al_at(st, 19);
        let is_tc = ((base == 28) || tc_ptrs.contains_key(base));
        let tc_off = if al_truthy(&(is_tc)) {
            al_wrap(((if (base == 28) { 0 } else { tc_ptrs.get(base) }) + lo))
        } else {
            -1
        };
        let is_crec = if ((base < 31) && (!((crec_m & xav_bit(base)) == 0))) {
            true
        } else {
            (if al_truthy(&(is_tc)) { ((tc_off >= 8704) && (tc_off <= 8728)) } else { None })
        };
        if (al_eq(head(ins), sym("stp-pre")) && (ins == vec![sym("stp-pre"), 29, 30, 31, -2])) {
            ""
        } else if (al_eq(head(ins), sym("stp-pre")) &&
            (ins == vec![sym("stp-pre"), 9, 30, 31, -2]) &&
            (!((al_at(st, 20) & 2) == 0))) {
            ""
        } else if (al_eq(op, sym("str-x")) &&
            al_truthy(&(is_tc)) &&
            (tc_off == 224) &&
            ((al_at(st, 15)).contains_key(xav_i1(ins)) ||
                (xav_i1(ins) == 29) ||
                al_truthy(&(xav_a64_unk_ptr_reg_p(xav_i1(ins), st))))) {
            ""
        } else if (al_eq(op, sym("str-x")) &&
            al_truthy(&(is_tc)) &&
            (tc_off == 208) &&
            ((!(((crec_m | al_at(st, 17)) & xav_bit(xav_i1(ins))) == 0)) ||
                (tc_ptrs.contains_key(xav_i1(ins)) && (tc_ptrs.get(xav_i1(ins)) == 8704)))) {
            ""
        } else if (al_eq(op, sym("str-x")) &&
            al_truthy(&(is_crec)) &&
            (((lo == 0) && (!((al_at(st, 17) & xav_bit(xav_i1(ins))) == 0))) ||
                ((lo == 8) && (xav_i1(ins) == 29)) ||
                ((lo == 16) && (al_at(st, 15)).contains_key(xav_i1(ins))))) {
            ""
        } else if al_truthy(&(xav_a64_dead_spill_p(ins, st))) {
            ""
        } else if (al_eq(op, sym("stp-off")) &&
            al_truthy(&(is_crec)) &&
            (((lo == 0) && (xav_i2(ins) == 29) && (!((al_at(st, 17) & xav_bit(xav_i1(ins))) == 0))) ||
                ((lo == 16) &&
                    (al_at(st, 15)).contains_key(xav_i1(ins)) &&
                    (al_at(st, 13)).contains_key(xav_i2(ins)) &&
                    ((al_at(st, 13)).get(xav_i2(ins)) == xav_a64_code_lbl_mark())))) {
            ""
        } else {
            concat(fn_name, "@", idx.to_string(), ": forbidden store escaping TC/frame/stack pointer to memory")
        }
    }
}

/// True when `ins` is one of the 4 `h.catch-ret` `rt_arena_unwind_to` stack pushes saving `x0..x7` (`stp-pre r r+1 31 -2`).
pub fn xav_a64_cd_stp_pre_p(ins: Vec<Val>) -> bool {
    (
        al_eq(head(ins), sym("stp-pre")) &&
        (
            (xav_i3(ins) == 31) &&
            (
                (xav_i4(ins) == -2) &&
                (
                    ((xav_i1(ins) == 0) && (xav_i2(ins) == 1)) ||
                    (
                        ((xav_i1(ins) == 2) && (xav_i2(ins) == 3)) ||
                        (((xav_i1(ins) == 4) && (xav_i2(ins) == 5)) || ((xav_i1(ins) == 6) && (xav_i2(ins) == 7)))
                    )
                )
            )
        )
    )
}

/// Check a store through `sp` (31), `x29` (29), `x28` (28), `stk-ptrs`, `tc-ptrs`, `crec-m`, `unk-m`, `sa-m`, or `cd-m`
/// for below-SP writes, saved FP/LR/caller-frame clobber, private TC writes, non-x28 MV stores, and pointer escape.
pub fn xav_a64_check_store(ins: Vec<Val>, st: Vec<Val>, strict_p: bool, fn_name: String, idx: i64, in_pat: bool, raw_mv_p: bool) -> String {
    let op = head(ins);
    let __xar_case_k = op;
    if __xar_case_k == sym("movz") || __xar_case_k == sym("mov-rr") || __xar_case_k == sym("add-i") || __xar_case_k == sym("sub-i") || __xar_case_k == sym("cmp-i") || __xar_case_k == sym("cmp-r") || __xar_case_k == sym("ldur-x") || __xar_case_k == sym("ldr-x") || __xar_case_k == sym("ldp-off") || __xar_case_k == sym("lbl") || __xar_case_k == sym("bl") || __xar_case_k == sym("blr") || __xar_case_k == sym("tst-bm") || __xar_case_k == sym("and-bm") || __xar_case_k == sym("cset") || __xar_case_k == sym("movk") || __xar_case_k == sym("ubfm") || __xar_case_k == sym("sbfm") {
        ""
    } else {
        let tc_ptrs = al_at(st, 14);
        let stk_ptrs = al_at(st, 15);
        let unk_m = al_at(st, 16);
        let crec_m = al_at(st, 19);
        let dbase = xav_a64_dyn_store_base(ins);
        let didx = (if (dbase >= 0) { xav_a64_dyn_index(ins) } else { -1 });
        let sa_raw = al_at(st, 25);
        let sa_all = (if (sa_raw == 0) { 0 } else { ((sa_raw & 1073741823) | (sa_raw >> 30)) });
        if ((didx >= 0) && (didx < 31) && (!((sa_all & xav_bit(didx)) == 0))) {
            concat(fn_name, "@", idx.to_string(), ": forbidden store through static code/data label address x", didx.to_string())
        } else if ((didx >= 0) && (didx < 31) && (!((al_at(st, 33) & xav_bit(didx)) == 0))) {
            concat(fn_name, "@", idx.to_string(), ": forbidden store through call-clobbered dead register x", didx.to_string())
        } else if ((didx >= 0) && (didx < 31) && al_truthy(&(xav_a64_frame_ptr_reg_p(didx, st)))) {
            concat(fn_name, "@", idx.to_string(), ": forbidden indexed store with frame/stack/TC index x", didx.to_string())
        } else if (dbase >= 0) {
            if ((dbase < 31) && (!((sa_all & xav_bit(dbase)) == 0))) {
                concat(fn_name, "@", idx.to_string(), ": forbidden store through static code/data label address x", dbase.to_string())
            } else if ((dbase < 31) && (!((al_at(st, 33) & xav_bit(dbase)) == 0))) {
                concat(fn_name, "@", idx.to_string(), ": forbidden store through call-clobbered dead register x", dbase.to_string())
            } else if ((dbase == 31) || al_truthy(&(xav_a64_frame_ptr_reg_p(dbase, st)))) {
                concat(fn_name, "@", idx.to_string(), ": forbidden indexed/atomic store through frame/stack/TC base x", dbase.to_string())
            } else {
                xav_a64_check_ptr_escape(ins, st, dbase, 0, fn_name, idx)
            }
        } else {
            let (is_st, base, lo, hi) = xav_a64_store_span(ins);
            if (!al_truthy(&(is_st))) {
                ""
            } else if ((base >= 0) && (base < 31) && (!((sa_all & xav_bit(base)) == 0))) {
                concat(fn_name, "@", idx.to_string(), ": forbidden store through static code/data label address x", base.to_string())
            } else {
                let e_esc = xav_a64_check_ptr_escape(ins, st, base, lo, fn_name, idx);
                if (!(e_esc == "")) {
                    e_esc
                } else if (al_eq(op, sym("stp-pre")) && (ins == vec![sym("stp-pre"), 29, 30, 31, -2])) {
                    ""
                } else if (al_eq(op, sym("stp-pre")) && (base == 31)) {
                    let nsp = al_wrap((al_at(st, 0) + lo));
                    let lim = (if (al_truthy(&(al_at(st, 1))) || al_truthy(&(al_at(st, 2)))) { al_at(st, 3) } else { 0 });
                    if ((lo < 0) && ((nsp & 15) == 0) && (al_wrap((nsp + 16)) <= lim)) {
                        ""
                    } else {
                        concat(fn_name, "@", idx.to_string(), ": unbalanced or out-of-frame stp-pre on sp")
                    }
                } else if ((base == 31) || (base == 29) || stk_ptrs.contains_key(base)) {
                    if ((base == 29) && (!(al_truthy(&(al_at(st, 1)))))) {
                        concat(fn_name, "@", idx.to_string(), ": store through x29 in unframed function")
                    } else {
                        let (okb, boff) = xav_a64_stk_base_off(base, st);
                        let elo = al_wrap((boff + lo));
                        let ehi = al_wrap((boff + hi));
                        let lim = (if (al_truthy(&(al_at(st, 1))) || al_truthy(&(al_at(st, 2)))) { al_at(st, 3) } else { 0 });
                        if ((base == 31) && (!((al_at(st, 0) & 15) == 0))) {
                            concat(fn_name, "@", idx.to_string(), ": unaligned stack pointer sp on sp-relative store")
                        } else if (elo < al_at(st, 0)) {
                            concat(fn_name, "@", idx.to_string(), ": write below stack pointer sp at offset ", elo.to_string())
                        } else if (ehi > lim) {
                            concat(fn_name, "@", idx.to_string(), ": store overwrites saved x29/x30 or caller frame")
                        } else {
                            ""
                        }
                    }
                } else if ((base == 28) || tc_ptrs.contains_key(base)) {
                    let boff = (if (base == 28) { 0 } else { tc_ptrs.get(base) });
                    let elo = al_wrap((boff + lo));
                    let ehi = al_wrap((boff + hi));
                    if ((!(base == 28)) && (elo < 232) && (ehi > 216)) {
                        concat(fn_name, "@", idx.to_string(), ": forbidden MV count/marker store through non-x28 TC copy [x28 + ", elo.to_string(), "]")
                    } else if (al_truthy(&(raw_mv_p)) && (!(base == 28)) && (elo < 264) && (ehi > 216)) {
                        concat(fn_name, "@", idx.to_string(), ": raw-mv function must not write TC mv-count/mv-marker/mv-roots through non-x28 TC copy [x28 + ", elo.to_string(), "]")
                    } else if ((elo < 232) && (ehi > 216) && (!(al_eq(op, sym("str-x")) || al_eq(op, sym("stur-x"))))) {
                        concat(fn_name, "@", idx.to_string(), ": forbidden non-qword-GPR store to MV count/marker [x28 + ", elo.to_string(), "]")
                    } else if (!(al_truthy(&(xav_a64_tc_store_span_ok_p(elo, ehi, strict_p))))) {
                        concat(fn_name, "@", idx.to_string(), ": forbidden write to private TC slot [x28 + ", elo.to_string(), "]")
                    } else if ((elo < 336) && (ehi > 328) && (!(al_truthy(&(xav_a64_fuel_store_ok_p(ins, st, elo)))))) {
                        concat(fn_name, "@", idx.to_string(), ": sandbox fuel [x28 + 328] written with a value that is not the current", " fuel minus a positive immediate")
                    } else if ((elo < 8736) &&
                        (ehi > 8704) &&
                        (!(al_truthy(&(xav_a64_crec_store_ok_p(ins, al_wrap((elo - 8704)), st)))))) {
                        concat(fn_name, "@", idx.to_string(), ": unverified catch record field store at [x28 + ", elo.to_string(), "]")
                    } else if ((elo < 8736) && (ehi > 8704) && (!al_truthy(&(in_pat)))) {
                        concat(fn_name, "@", idx.to_string(), ": catch record field store outside the verified catch-enter sequence")
                    } else if ((elo < 216) &&
                        (ehi > 208) &&
                        ((!(elo == 208)) || (!(ehi == 216)) || (!(al_truthy(&(xav_a64_catch_top_src_ok_p(ins, st))))))) {
                        concat(fn_name, "@", idx.to_string(), ": catch top [x28 + 208] set to an unverified catch record")
                    } else if ((elo == 208) &&
                        (!al_truthy(&(in_pat))) &&
                        al_truthy(&(xav_a64_crec_install_src_p(xav_i1(ins), st)))) {
                        concat(fn_name, "@", idx.to_string(), ": catch record installed outside the verified catch-enter sequence")
                    } else {
                        ""
                    }
                } else if ((base < 31) && (!((crec_m & xav_bit(base)) == 0))) {
                    if (!(al_truthy(&(xav_a64_crec_store_ok_p(ins, lo, st))))) {
                        concat(fn_name, "@", idx.to_string(), ": unverified catch record field store at offset ", lo.to_string())
                    } else if (!al_truthy(&(in_pat))) {
                        concat(fn_name, "@", idx.to_string(), ": catch record field store outside the verified catch-enter sequence")
                    } else {
                        ""
                    }
                } else if ((base < 31) &&
                    ((base == 30) || (!(((unk_m | (al_at(st, 17) | al_at(st, 18))) & xav_bit(base)) == 0)))) {
                    concat(fn_name, "@", idx.to_string(), ": store through unknown-offset frame/TC pointer x", base.to_string())
                } else if ((base >= 0) && (base < 31) && (!((al_at(st, 33) & xav_bit(base)) == 0))) {
                    concat(fn_name, "@", idx.to_string(), ": forbidden store through call-clobbered dead register x", base.to_string())
                } else {
                    ""
                }
            }
        }
    }
}

/// Reject any memory load whose base or index register is call-clobbered-dead (`cd-m`, slot 33) or any FP/SIMD load
/// reading a stack word holding a spilled call-clobbered-dead register (`eslots` bit 8; sticky bit 31 in `cd-m`).
// local
fn xav_a64_cd_load_err(ins: Vec<Val>, st: Vec<Val>, fn_name: String, idx: i64) -> String {
    let cd = al_at(st, 33);
    if (cd == 0) {
        ""
    } else {
        let op = head(ins);
        let w = xav_a64_load_width(op);
        if (w == 0) {
            ""
        } else {
            let di = xav_a64_dyn_index(ins);
            let b = if ((di < 0) &&
                    (al_eq(op, sym("ldp-off")) ||
                        al_eq(op, sym("ldp-post")) ||
                        al_eq(op, sym("ldp-d-off")) ||
                        al_eq(op, sym("ldp-q-off")))) {
                xav_i3(ins)
            } else {
                xav_i2(ins)
            };
            if ((b >= 0) && (b < 31) && (!((cd & xav_bit(b)) == 0))) {
                concat(fn_name, "@", idx.to_string(), ": memory load through call-clobbered dead register x", b.to_string())
            } else if ((di >= 0) && (di < 31) && (!((cd & xav_bit(di)) == 0))) {
                concat(fn_name, "@", idx.to_string(), ": memory load through call-clobbered dead index register x", di.to_string())
            } else if ((di < 0) && (!((cd & 2147483648) == 0)) && al_truthy(&(xav_a64_fp_load_op_p(op)))) {
                let (is_stk, boff) = xav_a64_stk_base_off(b, st);
                let lo = al_wrap((boff + xav_a64_load_off(ins)));
                if (al_truthy(&(is_stk)) &&
                    al_truthy(&(xav_a64_word_bit_overlap_p(al_at(st, 23), lo, al_wrap((lo + w)), 8)))) {
                    concat(fn_name, "@", idx.to_string(), ": call-clobbered dead register escapes into an FP/SIMD register")
                } else {
                    ""
                }
            } else {
                ""
            }
        }
    }
}

/// Advance the AArch64 call-clobbered-dead GPR mask (state slot 33, `cd-m`, mirroring x86-64 slot 13; bit 31 is a
/// sticky marker that some `eslots` word holds a bit-8 `cd-m` spill): on `bl`/`blr`, EVERY caller-saved `x0..x15` is
/// marked dead unless overwritten by a guaranteed return lane (`x0`, except void `rt_arena_enter`/`rt_arena_unwind_to`,
/// plus AIR-L bound and `ret`-verified `raw-mv` GPR return lanes `rmv-m`), while callee-saved `cd-m` bits and bit 31 survive.
pub fn xav_a64_step_cd(ins: Vec<Val>, st: Vec<Val>, wmask: i64, rmv_m: XaiStrIntMap) -> i64 {
    let op = head(ins);
    let cd0 = al_at(st, 33);
    if (al_eq(op, sym("bl")) || al_eq(op, sym("blr"))) {
        let cd_hi = ((cd0 & 2147483648) | (cd0 & (262143 ^ 2147483647)));
        let tgt = (if al_eq(op, sym("bl")) { xav_i1(ins) } else { None });
        let ret_m = (if (!stringp(tgt)) { 1 } else { (if ((tgt == "rt_arena_enter") || (tgt == "rt_arena_unwind_to")) { 0 } else { (if rmv_m.contains_key(tgt) { rmv_m.get(tgt) } else { 1 }) }) });
        let cd_lo = (65535 & (ret_m ^ 65535));
        (cd_hi | cd_lo)
    } else if (cd0 == 0) {
        0
    } else if ((wmask & 2147483647) == 0) {
        cd0
    } else {
        let sp_bit = (cd0 & 2147483648);
        let cd_gpr = (cd0 & 2147483647);
        let cd_keep = (sp_bit | (cd_gpr & (wmask ^ 2147483647)));
        if (sp_bit == 0) {
            let __xar_case_k = op;
            if __xar_case_k == sym("movz") || __xar_case_k == sym("movn") || __xar_case_k == sym("adr-lbl") || __xar_case_k == sym("adr-lbl-add") || __xar_case_k == sym("adr-ldr-x") || __xar_case_k == sym("cset") || __xar_case_k == sym("ldr-x") || __xar_case_k == sym("ldur-x") || __xar_case_k == sym("ldp-off") || __xar_case_k == sym("ldp-post") || __xar_case_k == sym("ldr-w") || __xar_case_k == sym("ldur-w") || __xar_case_k == sym("ldrsw-x") || __xar_case_k == sym("ldursw-x") || __xar_case_k == sym("ldr-h") || __xar_case_k == sym("ldur-h") || __xar_case_k == sym("ldrsh-x") || __xar_case_k == sym("ldursh-x") || __xar_case_k == sym("ldr-b") || __xar_case_k == sym("ldur-b") || __xar_case_k == sym("ldrsb-x") || __xar_case_k == sym("ldursb-x") || __xar_case_k == sym("fmov-xd") || __xar_case_k == sym("fmov-xs") || __xar_case_k == sym("fcvtzs-xd") || __xar_case_k == sym("v-umov-b") || __xar_case_k == sym("v-umov-h") || __xar_case_k == sym("v-umov-s") || __xar_case_k == sym("v-umov-d") {
                cd_keep
            } else if __xar_case_k == sym("mov-rr") || __xar_case_k == sym("add-i") || __xar_case_k == sym("sub-i") || __xar_case_k == sym("add-i12") || __xar_case_k == sym("sub-i12") || __xar_case_k == sym("adds-i") || __xar_case_k == sym("subs-i") || __xar_case_k == sym("and-bm") || __xar_case_k == sym("orr-bm") || __xar_case_k == sym("eor-bm") || __xar_case_k == sym("ubfm") || __xar_case_k == sym("sbfm") || __xar_case_k == sym("neg-r") || __xar_case_k == sym("mvn-r") {
                let s = xav_i2(ins);
                if ((s >= 0) && (s < 31) && (!((cd_gpr & xav_bit(s)) == 0))) {
                    (cd_keep | (wmask & 2147483647))
                } else {
                    cd_keep
                }
            } else if __xar_case_k == sym("movk") {
                let s = xav_i1(ins);
                if ((s >= 0) && (s < 31) && (!((cd_gpr & xav_bit(s)) == 0))) {
                    (cd_keep | (wmask & 2147483647))
                } else {
                    cd_keep
                }
            } else if __xar_case_k == sym("add-r") || __xar_case_k == sym("sub-r") || __xar_case_k == sym("orr-r") || __xar_case_k == sym("eor-r") || __xar_case_k == sym("and-r") || __xar_case_k == sym("csel") || __xar_case_k == sym("mul") {
                let s1 = xav_i2(ins);
                let s2 = xav_i3(ins);
                if ((al_eq(op, sym("eor-r")) || al_eq(op, sym("sub-r"))) && (s1 == s2)) {
                    cd_keep
                } else if (((s1 >= 0) && (s1 < 31) && (!((cd_gpr & xav_bit(s1)) == 0))) ||
                    ((s2 >= 0) && (s2 < 31) && (!((cd_gpr & xav_bit(s2)) == 0)))) {
                    (cd_keep | (wmask & 2147483647))
                } else {
                    cd_keep
                }
            } else {
                if (!((xav_a64_gpr_val_read_mask(ins) & cd_gpr) == 0)) {
                    (cd_keep | (wmask & 2147483647))
                } else {
                    cd_keep
                }
            }
        } else if (al_eq(op, sym("ldp-post")) || al_eq(op, sym("ldp-off"))) {
            let (is_stk, boff) = xav_a64_stk_base_off(xav_i3(ins), st);
            if (!al_truthy(&(is_stk))) {
                cd_keep
            } else {
                let es = al_at(st, 23);
                let lo = al_wrap((boff + (if al_eq(op, sym("ldp-off")) { al_wrap((8 * xav_i4(ins))) } else { 0 })));
                let r1 = xav_i1(ins);
                let r2 = xav_i2(ins);
                let b1 = if ((r1 >= 0) &&
                        (r1 < 31) &&
                        al_truthy(&(xav_a64_word_bit_overlap_p(es, lo, al_wrap((lo + 8)), 8)))) {
                    xav_bit(r1)
                } else {
                    0
                };
                let b2 = if ((r2 >= 0) &&
                        (r2 < 31) &&
                        al_truthy(&(xav_a64_word_bit_overlap_p(es, al_wrap((lo + 8)), al_wrap((lo + 16)), 8)))) {
                    xav_bit(r2)
                } else {
                    0
                };
                (cd_keep | (b1 | b2))
            }
        } else if ((xav_a64_load_width(op) > 0) && (xav_a64_dyn_index(ins) < 0)) {
            let (is_stk, boff) = xav_a64_stk_base_off(xav_i2(ins), st);
            let lo = al_wrap((boff + xav_a64_load_off(ins)));
            if (al_truthy(&(is_stk)) &&
                al_truthy(&(xav_a64_word_bit_overlap_p(al_at(st, 23), lo, al_wrap((lo + xav_a64_load_width(op))), 8)))) {
                (cd_keep | (wmask & 2147483647))
            } else {
                cd_keep
            }
        } else if (cd_gpr == 0) {
            sp_bit
        } else if ((al_eq(op, sym("eor-r")) || al_eq(op, sym("sub-r"))) && (xav_i2(ins) == xav_i3(ins))) {
            cd_keep
        } else if (!((xav_a64_gpr_val_read_mask(ins) & cd_gpr) == 0)) {
            (cd_keep | (wmask & 2147483647))
        } else {
            cd_keep
        }
    }
}

/// Per-instruction policy of the AArch64 step: single opcode dispatch covering D4a privileged ops under `--strict-unpriv`,
/// unwritten stack reads, call-clobbered dead load bases/FP spills, FP/SIMD frame-link/TC loads, `rt_unwind_return`
/// delivery, and `xav-a64-check-inst-policy`. "" or why.
pub fn xav_a64_inst_policy_err(ins: Vec<Val>, st: Vec<Val>, fn_entries: XaiStrSet, local_lbls: XaiStrSet, strict_p: bool, fn_name: String, idx: i64, t2_in_b: i64, ctx: Vec<Val>) -> String {
    let op = head(ins);
    let __xar_case_k = op;
    if __xar_case_k == sym("movz") || __xar_case_k == sym("mov-rr") || __xar_case_k == sym("add-i") || __xar_case_k == sym("sub-i") || __xar_case_k == sym("cmp-i") || __xar_case_k == sym("cmp-r") || __xar_case_k == sym("lbl") || __xar_case_k == sym("stp-off") || __xar_case_k == sym("stur-x") || __xar_case_k == sym("str-x") || __xar_case_k == sym("stp-pre") || __xar_case_k == sym("tst-bm") || __xar_case_k == sym("and-bm") || __xar_case_k == sym("cset") || __xar_case_k == sym("movk") || __xar_case_k == sym("ubfm") || __xar_case_k == sym("sbfm") || __xar_case_k == sym("add-r") || __xar_case_k == sym("sub-r") || __xar_case_k == sym("orr-r") || __xar_case_k == sym("eor-r") || __xar_case_k == sym("and-r") || __xar_case_k == sym("mul") || __xar_case_k == sym("csel") || __xar_case_k == sym("add-i12") || __xar_case_k == sym("sub-i12") || __xar_case_k == sym("adds-i") || __xar_case_k == sym("subs-i") || __xar_case_k == sym("movn") || __xar_case_k == sym("neg-r") || __xar_case_k == sym("mvn-r") || __xar_case_k == sym("orr-bm") || __xar_case_k == sym("eor-bm") || __xar_case_k == sym("bic-r") {
        ""
    } else if __xar_case_k == sym("bl") || __xar_case_k == sym("blr") || __xar_case_k == sym("adr-lbl") || __xar_case_k == sym("adr-lbl-add") || __xar_case_k == sym("adr-ldr-x") || __xar_case_k == sym("adr-str-x") || __xar_case_k == sym("fmov-dx") || __xar_case_k == sym("fmov-sx") || __xar_case_k == sym("scvtf-dx") || __xar_case_k == sym("v-dup-gpr") {
        if (al_eq(op, sym("bl")) && (!(xav_a64_unwind_deliver_err(xav_i1(ins), st) == ""))) {
            concat(fn_name, "@", idx.to_string(), ": ", xav_a64_unwind_deliver_err(xav_i1(ins), st))
        } else {
            xav_a64_check_inst_policy(ins, st, fn_entries, local_lbls, strict_p, fn_name, idx, ctx)
        }
    } else if __xar_case_k == sym("ldur-x") || __xar_case_k == sym("ldr-x") || __xar_case_k == sym("ldur-w") || __xar_case_k == sym("ldr-w") || __xar_case_k == sym("ldursw-x") || __xar_case_k == sym("ldrsw-x") || __xar_case_k == sym("ldur-h") || __xar_case_k == sym("ldr-h") || __xar_case_k == sym("ldursh-x") || __xar_case_k == sym("ldrsh-x") || __xar_case_k == sym("ldur-b") || __xar_case_k == sym("ldr-b") || __xar_case_k == sym("ldursb-x") || __xar_case_k == sym("ldrsb-x") || __xar_case_k == sym("ldar-x") || __xar_case_k == sym("ldar-w") || __xar_case_k == sym("ldar-h") || __xar_case_k == sym("ldar-b") || __xar_case_k == sym("ldaxr-x") || __xar_case_k == sym("ldaxr-w") || __xar_case_k == sym("ldaxr-h") || __xar_case_k == sym("ldaxr-b") {
        let ue = (if (al_at(st, 32)).is_none() { "" } else { xav_a64_unwritten_read_err(ins, st, fn_name, idx) });
        let b = xav_i2(ins);
        if (!(ue == "")) {
            ue
        } else if ((b >= 0) && (b < 31) && (!((al_at(st, 33) & xav_bit(b)) == 0))) {
            concat(fn_name, "@", idx.to_string(), ": memory load through call-clobbered dead register x", b.to_string())
        } else {
            ""
        }
    } else if __xar_case_k == sym("ldp-off") || __xar_case_k == sym("ldp-post") {
        let ue = (if (al_at(st, 32)).is_none() { "" } else { xav_a64_unwritten_read_err(ins, st, fn_name, idx) });
        let b = xav_i3(ins);
        if (!(ue == "")) {
            ue
        } else if ((b >= 0) && (b < 31) && (!((al_at(st, 33) & xav_bit(b)) == 0))) {
            concat(fn_name, "@", idx.to_string(), ": memory load through call-clobbered dead register x", b.to_string())
        } else {
            ""
        }
    } else if __xar_case_k == sym("ldr-rx") || __xar_case_k == sym("ldr-rw") || __xar_case_k == sym("ldrsw-rx") || __xar_case_k == sym("ldr-rh") || __xar_case_k == sym("ldrsh-rx") || __xar_case_k == sym("ldr-rb") || __xar_case_k == sym("ldrsb-rx") {
        if (al_at(st, 33) == 0) {
            ""
        } else {
            xav_a64_cd_load_err(ins, st, fn_name, idx)
        }
    } else if __xar_case_k == sym("ldr-d") || __xar_case_k == sym("ldur-d") || __xar_case_k == sym("ldr-s") || __xar_case_k == sym("ldur-s") || __xar_case_k == sym("ldr-q") || __xar_case_k == sym("ldur-q") || __xar_case_k == sym("ldr-rd") || __xar_case_k == sym("ldr-rs") || __xar_case_k == sym("ldr-rq") || __xar_case_k == sym("ldp-d-off") || __xar_case_k == sym("ldp-q-off") {
        let ue = (if (al_at(st, 32)).is_none() { "" } else { xav_a64_unwritten_read_err(ins, st, fn_name, idx) });
        let ce = (if (al_at(st, 33) == 0) { "" } else { xav_a64_cd_load_err(ins, st, fn_name, idx) });
        let k = xav_a64_link_load_kind(ins, st, t2_in_b);
        if (!(ue == "")) {
            ue
        } else if (k == 1) {
            concat(fn_name, "@", idx.to_string(), ": saved frame link escapes into an FP/SIMD register")
        } else if (k == 2) {
            concat(fn_name, "@", idx.to_string(), ": private thread-context word escapes into an FP/SIMD register")
        } else if (!(ce == "")) {
            ce
        } else {
            ""
        }
    } else if __xar_case_k == sym("mrs-sysreg") || __xar_case_k == sym("msr-sysreg") || __xar_case_k == sym("hvc") || __xar_case_k == sym("smc") || __xar_case_k == sym("wfi") || __xar_case_k == sym("dc-cvac") || __xar_case_k == sym("dc-civac") || __xar_case_k == sym("dc-ivac") || __xar_case_k == sym("ic-ivau") || __xar_case_k == sym("tlbi-aside1is") || __xar_case_k == sym("tlbi-vae1is") || __xar_case_k == sym("msr-daifset") || __xar_case_k == sym("msr-daifclr") {
        if al_truthy(&(strict_p)) {
            concat(fn_name, "@", idx.to_string(), ": forbidden privileged/system instruction under --strict-unpriv: ", op.to_string())
        } else if ((al_eq(op, sym("msr-sysreg")) ||
                al_eq(op, sym("tlbi-aside1is")) ||
                al_eq(op, sym("tlbi-vae1is"))) &&
            (al_truthy(&(xav_a64_tc_reg_p(xav_i1(ins), st))) ||
                al_truthy(&(xav_a64_unk_ptr_reg_p(xav_i1(ins), st))))) {
            concat(fn_name, "@", idx.to_string(), ": forbidden ", op.to_string(), " from TC/unknown pointer x", xav_i1(ins).to_string())
        } else {
            ""
        }
    } else {
        ""
    }
}

/// Result and multi-value publication check at a function exit `what` (`ret-m` is the function's verified GPR return lane
/// mask, 1 for single-value or `(1 << K) - 1` for bound AIR-L `raw-mv`): non-`ret` exits reject any active MV publication
/// or forward (`mv-bad-pub`, `mv-pub-chk`, `mv-fwd`); `ret` rejects `mv-bad-pub`, checks every returned lane (`x0`,
/// published MV lanes, forwarded overwritten lanes `fwd-chk`, and `raw-mv` lanes) holds no tracked pointer, and checks
/// `x0`, published MV lanes, and `fwd-chk` lanes hold no call-clobbered dead register (enforcing `cd-m` on `raw-mv`
/// `x1..x7` awaits fixing the AArch64 peephole `seen-clr` DCE bug on `raw-mv` `ret`).
pub fn xav_a64_exit_ptr_err(st: Vec<Val>, what: String, ret_m: i64) -> String {
    if (!(what == "ret")) {
        if ((al_at(st, 20) & 98336) == 0) {
            ""
        } else {
            concat(what, " after unchecked multi-value marker [x28 + 224] publication")
        }
    } else {
        let fl = al_at(st, 20);
        let bad_pub = (((ret_m & 255) <= 1) && (!((fl & 32) == 0)));
        let pub_p = (!((fl & 32768) == 0));
        let k = (if al_truthy(&(pub_p)) { ((fl >> 6) & 15) } else { 0 });
        let pub_m = (if (!al_truthy(&(pub_p))) { 0 } else { (if ((k >= 1) && (k <= 8)) { al_wrap((xav_bit(k) - 1)) } else { 255 }) });
        let fwd_m = (if (!((fl & 65536) == 0)) { ((fl >> 17) & 255) } else { 0 });
        let mv_m = (pub_m | fwd_m);
        let chk_m = ((1 | (ret_m & 255)) | mv_m);
        let pm = (chk_m & xav_a64_all_ptr_mask(st));
        let cm = ((1 | mv_m) & al_at(st, 33));
        if (!(pm == 0)) {
            concat(what, " returns a frame/stack/TC pointer in x", (xav_first_bit_loop(pm, 0)).to_string())
        } else if (!(cm == 0)) {
            concat(what, " returns a call-clobbered dead register in x", (xav_first_bit_loop(cm, 0)).to_string())
        } else if al_truthy(&(bad_pub)) {
            "ret returns after unverified multi-value marker [x28 + 224] publication"
        } else {
            ""
        }
    }
}

/// Scan one AArch64 function `imap[i..n)` (`l2b` its local labels) for direct MV-marker publication (`str-x`/`stur-x` of
/// non-`xzr` to `[x28 + 224]`, non-jtbl non-catch-tail `br`, or tail branch to an MV dispatcher / unknown external) and
/// collect local tail-call targets `(values direct-pub tail-tgts)`.
// local
fn xav_a64_scan_mv_pub(imap: Vec<Val>, i: i64, n: i64, l2b: XaiStrIntMap, cfgm: HashMap<Val, Val>, pub_: bool, ttgts: Vec<Val>) -> (bool, Vec<Val>) {
    if (al_truthy(&(pub_)) || (i >= n)) {
        (pub_, ttgts)
    } else {
        let ins = al_at(imap, i);
        let op = head(ins);
        let __xar_case_k = op;
        if __xar_case_k == sym("str-x") || __xar_case_k == sym("stur-x") {
            if ((xav_i3(ins) == 224) && (!(xav_i1(ins) == 31))) {
                (true, ttgts)
            } else {
                xav_a64_scan_mv_pub(imap, al_wrap((i + 1)), n, l2b, cfgm, pub_, ttgts)
            }
        } else if __xar_case_k == sym("str-d") || __xar_case_k == sym("stur-d") || __xar_case_k == sym("str-s") || __xar_case_k == sym("stur-s") || __xar_case_k == sym("str-q") || __xar_case_k == sym("stur-q") || __xar_case_k == sym("stp-off") || __xar_case_k == sym("stp-d-off") || __xar_case_k == sym("stp-q-off") || __xar_case_k == sym("str-w") || __xar_case_k == sym("stur-w") || __xar_case_k == sym("str-h") || __xar_case_k == sym("stur-h") || __xar_case_k == sym("str-b") || __xar_case_k == sym("stur-b") {
            let (is_st, b, lo, hi) = xav_a64_store_span(ins);
            if (al_truthy(&(is_st)) && (b == 28) && (lo < 232) && (hi > 224)) {
                (true, ttgts)
            } else {
                xav_a64_scan_mv_pub(imap, al_wrap((i + 1)), n, l2b, cfgm, pub_, ttgts)
            }
        } else if __xar_case_k == sym("b") || __xar_case_k == sym("bcond") || __xar_case_k == sym("cbz") || __xar_case_k == sym("cbnz") || __xar_case_k == sym("tbz") || __xar_case_k == sym("tbnz") {
            let tgt = {
                let __xar_case_k_2 = op;
                if __xar_case_k_2 == sym("b") {
                    xav_i1(ins)
                } else if __xar_case_k_2 == sym("tbz") || __xar_case_k_2 == sym("tbnz") {
                    xav_i3(ins)
                } else {
                    xav_i2(ins)
                }
            };
            if (stringp(tgt) &&
                (!l2b.contains_key(xav_lbl_key(tgt))) &&
                (!al_truthy(&(xav_a64_trap_lbl_p(tgt))))) {
                let tg = if (tgt == "rt_tail_guard") {
                    xav_a64_blk_reg_src(imap, al_wrap((i - 1)), 10, 256, true)
                } else {
                    tgt
                };
                if ((!stringp(tg)) ||
                    (tg == "rt_call_clo") ||
                    (tg == "rt_b_funcall") ||
                    (tg == "rt_b_apply") ||
                    (tg == "rt_tail_guard")) {
                    (true, ttgts)
                } else if al_truthy(&(xav_str_starts_with_p(tg, "rt_"))) {
                    xav_a64_scan_mv_pub(imap, al_wrap((i + 1)), n, l2b, cfgm, pub_, ttgts)
                } else if (!cfgm.contains_key(tg)) {
                    (true, ttgts)
                } else {
                    xav_a64_scan_mv_pub(imap, al_wrap((i + 1)), n, l2b, cfgm, pub_, cons(tg, ttgts))
                }
            } else {
                xav_a64_scan_mv_pub(imap, al_wrap((i + 1)), n, l2b, cfgm, pub_, ttgts)
            }
        } else if __xar_case_k == sym("br") {
            if (al_truthy(&(xav_a64_match_jtbl_br_p(imap, i, xav_i1(ins)))) ||
                (xav_a64_catch_unwind_len(imap, (if (i > 5) { al_wrap((i - 5)) } else { 0 }), al_wrap((i + 1))) > 0)) {
                xav_a64_scan_mv_pub(imap, al_wrap((i + 1)), n, l2b, cfgm, pub_, ttgts)
            } else {
                (true, ttgts)
            }
        } else {
            xav_a64_scan_mv_pub(imap, al_wrap((i + 1)), n, l2b, cfgm, pub_, ttgts)
        }
    }
}

/// Collect initial `(values pub-set tail-edges)` across `cfgs` for module-wide O(1) MV-publication lookup.
// local
fn xav_a64_mv_pub_init(cfgs: Vec<Val>, cfgm: HashMap<Val, Val>, pubs: XaiStrSet, edges: Vec<Val>) -> (XaiStrSet, Vec<Val>) {
    if cfgs.is_none() {
        (pubs, edges)
    } else {
        let c = head(cfgs);
        let nm = head(c);
        let cfg = tail(c);
        if (!pairp(cfg)) {
            xav_a64_mv_pub_init(tail(cfgs), cfgm, map_put(pubs, nm, true), edges)
        } else {
            let (pub_, tt) = xav_a64_scan_mv_pub(nth(0, cfg), 0, (nth(0, cfg)).len(), nth(3, cfg), cfgm, None, None);
            xav_a64_mv_pub_init(tail(cfgs), cfgm, (if al_truthy(&(pub_)) { map_put(pubs, nm, true) } else { pubs }), (if (al_truthy(&(pub_)) || tt.is_none()) { edges } else { cons(cons(nm, tt), edges) }))
        }
    }
}

/// True when any target in `ts` is already in `pubs`.
// local
fn xav_a64_any_in_set_p(ts: Vec<Val>, pubs: XaiStrSet) -> bool {
    if ts.is_none() {
        None
    } else if pubs.contains_key(head(ts)) {
        true
    } else {
        xav_a64_any_in_set_p(tail(ts), pubs)
    }
}

/// One propagation pass over tail-call edges `edges` for `xav-a64-build-mv-pub-set`.
// local
fn xav_a64_mv_pub_pass(edges: Vec<Val>, pubs: XaiStrSet, rem: Vec<Val>, chg: bool) -> (XaiStrSet, Vec<Val>, bool) {
    if edges.is_none() {
        (pubs, rem, chg)
    } else {
        let e = head(edges);
        if al_truthy(&(xav_a64_any_in_set_p(tail(e), pubs))) {
            xav_a64_mv_pub_pass(tail(edges), map_put(pubs, head(e), true), rem, true)
        } else {
            xav_a64_mv_pub_pass(tail(edges), pubs, cons(e, rem), chg)
        }
    }
}

/// Fixpoint closure of `xav-a64-mv-pub-pass` (bounded by `k` rounds; fails closed by adding remaining edges on exhaustion).
// local
fn xav_a64_mv_pub_fix(edges: Vec<Val>, pubs: XaiStrSet, k: i64) -> XaiStrSet {
    if edges.is_none() {
        pubs
    } else if (k <= 0) {
        xav_list_fold(
            (|acc: XaiStrSet, e| -> XaiStrSet {
                map_put(acc, head(e), true)
            }),
            pubs,
            edges
        )
    } else {
        let (p2, r2, chg) = xav_a64_mv_pub_pass(edges, pubs, None, None);
        if al_truthy(&(chg)) {
            xav_a64_mv_pub_fix(r2, p2, al_wrap((k - 1)))
        } else {
            p2
        }
    }
}

/// Precompute once per module the set of AArch64 functions that may write a non-zero marker to `[x28 + 224]` directly or
/// through a chain of tail calls.
pub fn xav_a64_build_mv_pub_set(cfgs: Vec<Val>, cfgm: HashMap<Val, Val>) -> XaiStrSet {
    let (pubs, edges) = xav_a64_mv_pub_init(cfgs, cfgm, HashMap::new(), None);
    xav_a64_mv_pub_fix(edges, pubs, al_wrap((2 + xav_list_len(edges))))
}

/// True when function `imap[i..n)` loads the TC multi-value marker `[tc + 224]` (via `ldp-off _ _ _ 27` or
/// `ldr-x`/`ldur-x _ _ 224`), the only way `xav-a64-hdlv-revive-p` can ever revive call-clobbered MV lanes.
pub fn xav_a64_fn_reads_mv_p(imap: Vec<Val>, i: i64, n: i64) -> bool {
    if (i >= n) {
        None
    } else {
        let ins = al_at(imap, i);
        let op = head(ins);
        if (al_eq(op, sym("ldp-off")) && (xav_i4(ins) == 27)) {
            true
        } else if ((al_eq(op, sym("ldr-x")) || al_eq(op, sym("ldur-x"))) && (xav_i3(ins) == 224)) {
            true
        } else {
            xav_a64_fn_reads_mv_p(imap, al_wrap((i + 1)), n)
        }
    }
}

/// Helper returning true when `br r` at `imap[i]` is a verified jump-table dispatch (scanning back to block start).
// local
fn xav_a64_match_jtbl_br_p(imap: Vec<Val>, i: i64, r: Val) -> bool {
    let (jt, _l, _r) = xav_a64_match_jtbl_br(imap, (if (i > 16) { al_wrap((i - 16)) } else { 0 }), i, r);
    jt
}

/// Merge `flags` (slot 20, bits 0..24) at a CFG join: bits 0..4 (`after-rt-alloc`, `x9-ctop`, `x9-spilled`, `ztop`,
/// `mv-clean`) intersect; bits 5 (`mv-bad-pub`), 15 (`mv-pub-chk`), 16 (`mv-fwd`), and 17..24 (`fwd-chk`) union;
/// `mv-cnt` (bits 6..9) keeps max when `mv-pub-chk` holds else exact match; `cfp-reg` (bits 10..14) keeps match else 31.
pub fn xav_a64_flags_merge(fa: i64, fb: i64, same_x9s: bool) -> i64 {
    let lo0 = ((fa & fb) & 31);
    let lo1 = (if al_truthy(&(same_x9s)) { lo0 } else { (lo0 & (4 ^ 31)) });
    let bad = ((fa | fb) & 32);
    let pub_ = ((fa | fb) & 32768);
    let fwd = ((fa | fb) & 33488896);
    let ca = ((fa >> 6) & 15);
    let cb = ((fb >> 6) & 15);
    let cnt = (if (ca == cb) { ca } else { (if (!(pub_ == 0)) { (if (ca > cb) { ca } else { cb }) } else { 0 }) });
    let ra = ((fa >> 10) & 31);
    let rb = ((fb >> 10) & 31);
    let cr = (if (ra == rb) { ra } else { 31 });
    (lo1 | (bad | (pub_ | (fwd | (al_wrap((cnt << 6)) | al_wrap((cr << 10)))))))
}

/// True when `tgt` may publish `[x28 + 224] == caller.x29` using precomputed module set `mv-pub` and `cfgm`.
// local
fn xav_a64_tgt_may_mv_p(tgt: Val, mv_pub: XaiStrSet, cfgm: Val) -> bool {
    if (!stringp(tgt)) {
        true
    } else if ((tgt == "rt_call_clo") ||
        (tgt == "rt_b_funcall") ||
        (tgt == "rt_b_apply") ||
        (tgt == "rt_tail_guard")) {
        true
    } else if al_truthy(&(xav_str_starts_with_p(tgt, "rt_"))) {
        None
    } else if mv_pub.contains_key(tgt) {
        true
    } else if ((!cfgm.is_none()) && cfgm.contains_key(tgt)) {
        None
    } else {
        true
    }
}

/// Return true for single-value AIR runtime routines whose epilogue is guaranteed to leave `[x28 + 224] == 0`
/// (mirroring `xa-be-a64-peep-rt-sv-p` in the AArch64 backend).
// local
fn xav_a64_rt_mv_clr_p(lbl: Val) -> bool {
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
                                                                                        (lbl == "rt_b_map_get_id_sub") ||
                                                                                        (
                                                                                            (lbl == "rt_b_map_get_str_sub") ||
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
                                116 => {
                                    ((lbl == "rt_tail_guard_chk") || (lbl == "rt_tail_guard"))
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

/// Step must-clear `[x28 + 224] == 0` state `clr` over block `imap[i..e)` under candidate must-clear set `sv`:
/// returns `(values ok out-clr dead-p)` where `ok` is nil if a `ret` or non-trap tail branch fails must-clear.
// local
fn xav_a64_mv_clr_blk(imap: Vec<Val>, s: i64, i: i64, e: i64, l2b: XaiStrIntMap, sv: XaiStrSet, clr: bool) -> (bool, bool, bool) {
    if (i >= e) {
        (true, clr, None)
    } else {
        let ins = al_at(imap, i);
        let op = head(ins);
        let __xar_case_k = op;
        if __xar_case_k == sym("ret") {
            (clr, clr, true)
        } else if __xar_case_k == sym("brk") {
            (true, clr, true)
        } else if __xar_case_k == sym("bl") {
            let tgt = xav_i1(ins);
            if (stringp(tgt) && al_truthy(&(xav_a64_trap_lbl_p(tgt)))) {
                (true, clr, true)
            } else if (al_truthy(&(xav_a64_rt_mv_clr_p(tgt))) || (stringp(tgt) && sv.contains_key(tgt))) {
                xav_a64_mv_clr_blk(imap, s, al_wrap((i + 1)), e, l2b, sv, true)
            } else {
                xav_a64_mv_clr_blk(imap, s, al_wrap((i + 1)), e, l2b, sv, None)
            }
        } else if __xar_case_k == sym("blr") {
            xav_a64_mv_clr_blk(imap, s, al_wrap((i + 1)), e, l2b, sv, None)
        } else if __xar_case_k == sym("str-x") || __xar_case_k == sym("stur-x") {
            if (xav_i3(ins) == 224) {
                xav_a64_mv_clr_blk(imap, s, al_wrap((i + 1)), e, l2b, sv, ((xav_i1(ins) == 31) && (xav_i2(ins) == 28)))
            } else {
                xav_a64_mv_clr_blk(imap, s, al_wrap((i + 1)), e, l2b, sv, clr)
            }
        } else if __xar_case_k == sym("str-d") || __xar_case_k == sym("stur-d") || __xar_case_k == sym("str-s") || __xar_case_k == sym("stur-s") || __xar_case_k == sym("str-q") || __xar_case_k == sym("stur-q") || __xar_case_k == sym("stp-off") || __xar_case_k == sym("stp-d-off") || __xar_case_k == sym("stp-q-off") || __xar_case_k == sym("str-w") || __xar_case_k == sym("stur-w") || __xar_case_k == sym("str-h") || __xar_case_k == sym("stur-h") || __xar_case_k == sym("str-b") || __xar_case_k == sym("stur-b") {
            let (is_st, b, lo, hi) = xav_a64_store_span(ins);
            if (al_truthy(&(is_st)) && (b == 28) && (lo < 232) && (hi > 224)) {
                xav_a64_mv_clr_blk(imap, s, al_wrap((i + 1)), e, l2b, sv, None)
            } else {
                xav_a64_mv_clr_blk(imap, s, al_wrap((i + 1)), e, l2b, sv, clr)
            }
        } else if __xar_case_k == sym("b") || __xar_case_k == sym("bcond") || __xar_case_k == sym("cbz") || __xar_case_k == sym("cbnz") || __xar_case_k == sym("tbz") || __xar_case_k == sym("tbnz") {
            let tgt = {
                let __xar_case_k_2 = op;
                if __xar_case_k_2 == sym("b") {
                    xav_i1(ins)
                } else if __xar_case_k_2 == sym("tbz") || __xar_case_k_2 == sym("tbnz") {
                    xav_i3(ins)
                } else {
                    xav_i2(ins)
                }
            };
            if (stringp(tgt) &&
                (!l2b.contains_key(xav_lbl_key(tgt))) &&
                (!al_truthy(&(xav_a64_trap_lbl_p(tgt))))) {
                let tg = if (tgt == "rt_tail_guard") {
                    xav_a64_blk_reg_src(imap, al_wrap((i - 1)), 10, 256, true)
                } else {
                    tgt
                };
                if (stringp(tg) && (al_truthy(&(xav_a64_rt_mv_clr_p(tg))) || sv.contains_key(tg))) {
                    (true, clr, al_eq(op, sym("b")))
                } else {
                    (None, clr, true)
                }
            } else {
                (true, clr, al_eq(op, sym("b")))
            }
        } else if __xar_case_k == sym("br") {
            if (al_truthy(&(xav_a64_match_jtbl_br_p(imap, i, xav_i1(ins)))) ||
                (xav_a64_catch_unwind_len(imap, s, al_wrap((i + 1))) > 0)) {
                (true, clr, true)
            } else {
                (None, clr, true)
            }
        } else {
            xav_a64_mv_clr_blk(imap, s, al_wrap((i + 1)), e, l2b, sv, clr)
        }
    }
}

/// Propagate must-clear `out` to successor blocks `succs` (intersecting on revisit, seeding address-taken blocks as nil).
// local
fn xav_a64_mv_clr_push(succs: Vec<Val>, out: bool, addr: Vec<Val>, in_m: HashMap<Val, Val>, wl: Vec<Val>) -> (HashMap<Val, Val>, Vec<Val>) {
    if succs.is_none() {
        (in_m, wl)
    } else {
        let sb = head(succs);
        let v = (if al_truthy(&(xav_amir_has_blk_p(addr, sb))) { None } else { out });
        if (!in_m.contains_key(sb)) {
            xav_a64_mv_clr_push(tail(succs), out, addr, map_put(in_m, sb, v), cons(sb, wl))
        } else {
            let ov = in_m.get(sb);
            if (al_truthy(&(ov)) && (!al_truthy(&(v)))) {
                xav_a64_mv_clr_push(tail(succs), out, addr, map_put(in_m, sb, None), cons(sb, wl))
            } else {
                xav_a64_mv_clr_push(tail(succs), out, addr, in_m, wl)
            }
        }
    }
}

/// Forward must-clear worklist over one function's CFG `cfg` under candidate set `sv`.
// local
fn xav_a64_mv_clr_wl(wl: Vec<Val>, in_m: HashMap<Val, Val>, cfg: Vec<Val>, sv: XaiStrSet, fuel: i64) -> bool {
    if wl.is_none() {
        true
    } else if (fuel <= 0) {
        None
    } else {
        let b = head(wl);
        let imap = nth(0, cfg);
        let bmap = nth(1, cfg);
        let br = al_at(bmap, b);
        let (ok, out, dead) = xav_a64_mv_clr_blk(imap, head(br), head(br), tail(br), nth(3, cfg), sv, in_m.get(b));
        if (!al_truthy(&(ok))) {
            None
        } else if al_truthy(&(dead)) {
            xav_a64_mv_clr_wl(tail(wl), in_m, cfg, sv, al_wrap((fuel - 1)))
        } else {
            let succs = xav_a64_x9_succs(imap, bmap, b, nth(2, cfg), nth(3, cfg), nth(4, cfg), nth(5, cfg));
            let (m1, w1) = xav_a64_mv_clr_push(succs, out, nth(4, cfg), in_m, tail(wl));
            xav_a64_mv_clr_wl(w1, m1, cfg, sv, al_wrap((fuel - 1)))
        }
    }
}

/// Seed address-taken blocks (catch handlers) as nil in `in-m`/`wl` so must-clear checks handler paths too.
// local
fn xav_a64_mv_clr_seed(addr: Vec<Val>, in_m: HashMap<Val, Val>, wl: Vec<Val>) -> (HashMap<Val, Val>, Vec<Val>) {
    if addr.is_none() {
        (in_m, wl)
    } else {
        let b = head(addr);
        if in_m.contains_key(b) {
            xav_a64_mv_clr_seed(tail(addr), in_m, wl)
        } else {
            xav_a64_mv_clr_seed(tail(addr), map_put(in_m, b, None), cons(b, wl))
        }
    }
}

/// One greatest-fixpoint pruning pass over `cfgs` removing functions not proven to return with `[x28 + 224] == 0`.
/// After round 0 (`dirty` non-nil), only re-checks functions whose `tgts` (slot 6) intersect `dirty`.
// local
fn xav_a64_mv_clr_pass(cfgs: Vec<Val>, sv: XaiStrSet, dirty: Val, dropped: XaiStrSet) -> (XaiStrSet, XaiStrSet) {
    if cfgs.is_none() {
        (sv, dropped)
    } else {
        let c = head(cfgs);
        let nm = head(c);
        let cfg = tail(c);
        if (!sv.contains_key(nm)) {
            xav_a64_mv_clr_pass(tail(cfgs), sv, dirty, dropped)
        } else if ((!pairp(cfg)) || (nth(2, cfg) <= 0)) {
            xav_a64_mv_clr_pass(tail(cfgs), map_del(sv, nm), dirty, map_put(dropped, nm, true))
        } else if ((!dirty.is_none()) && (!(al_truthy(&(xav_a64_any_in_set_p(nth(6, cfg), dirty)))))) {
            xav_a64_mv_clr_pass(tail(cfgs), sv, dirty, dropped)
        } else {
            let (im0, wl0) = xav_a64_mv_clr_seed(nth(4, cfg), map_put(HashMap::new(), 0, None), vec![0]);
            if al_truthy(&(xav_a64_mv_clr_wl(wl0, im0, cfg, sv, al_wrap((32 + al_wrap((nth(2, cfg) * 8))))))) {
                xav_a64_mv_clr_pass(tail(cfgs), sv, dirty, dropped)
            } else {
                xav_a64_mv_clr_pass(tail(cfgs), map_del(sv, nm), dirty, map_put(dropped, nm, true))
            }
        }
    }
}

/// Greatest-fixpoint loop for `xav-a64-build-mv-clr-set` (fails closed to empty set on step exhaustion).
// local
fn xav_a64_mv_clr_fix(cfgs: Vec<Val>, sv: XaiStrSet, dirty: Val, k: i64) -> XaiStrSet {
    if (k <= 0) {
        HashMap::new()
    } else {
        let (sv2, dropped) = xav_a64_mv_clr_pass(cfgs, sv, dirty, HashMap::new());
        if (dropped.len() > 0) {
            xav_a64_mv_clr_fix(cfgs, sv2, dropped, al_wrap((k - 1)))
        } else {
            sv2
        }
    }
}

/// Precompute once per module `(vec mv-pub-set mv-clr-set mv-reads-set)`: functions that may publish `[x28 + 224]`,
/// functions proven (by greatest fixpoint) to return with `[x28 + 224] == 0` along every path (only when some function
/// reads `[x28 + 224]`), and functions containing a `[x28 + 224]` multi-value receive load.
pub fn xav_a64_build_mv_sets(cfgs: Vec<Val>, cfgm: HashMap<Val, Val>) -> Vec<Val> {
    let pubs = xav_a64_build_mv_pub_set(cfgs, cfgm);
    let rds = xav_list_fold(
        (|acc: XaiStrSet, c| -> XaiStrSet {
            if (pairp(tail(c)) &&
                al_truthy(&(xav_a64_fn_reads_mv_p(nth(0, tail(c)), 0, (nth(0, tail(c))).len())))) {
                map_put(acc, head(c), true)
            } else {
                acc
            }
        }),
        HashMap::new(),
        cfgs
    );
    if (rds.len() == 0) {
        vec![pubs, HashMap::new(), rds]
    } else {
        let cand = xav_list_fold(
            (|acc: XaiStrSet, c| -> XaiStrSet {
                if (pairp(tail(c)) && (!pubs.contains_key(head(c)))) {
                    map_put(acc, head(c), true)
                } else {
                    acc
                }
            }),
            HashMap::new(),
            cfgs
        );
        vec![pubs, xav_a64_mv_clr_fix(cfgs, cand, None, 16), rds]
    }
}

/// Update `flags` bits 4..24 (`mv-clean` [4], `mv-bad-pub` [5], `mv-cnt` [6..9], `cfp-reg` [10..14], `mv-pub-chk` [15],
/// `mv-fwd` [16], `fwd-chk` [17..24]) across one instruction: obligations stay sticky across non-clear calls, count
/// re-stores, and post-forward lane writes (`x0..x7` writes add to `fwd-chk`), clearing only on `[x28+224]=0` or a
/// proven `mv-clr`/`rt-mv-clr` call.
pub fn xav_a64_step_mv_flags(ins: Vec<Val>, st: Vec<Val>, f1: i64, wmask: i64, mv_sets: Vec<Val>, cfgm: Val) -> i64 {
    let op = head(ins);
    let cr0 = ((f1 >> 10) & 31);
    let cr1 = (if ((al_eq(op, sym("ldr-x")) || al_eq(op, sym("ldur-x"))) &&
        al_truthy(&(al_at(st, 1))) &&
        al_truthy(&(al_at(st, 2))) &&
        (xav_i2(ins) == 29) &&
        (xav_i3(ins) == 0) &&
        al_truthy(&(fixnump(xav_i1(ins)))) &&
        (xav_i1(ins) < 30)) { xav_i1(ins) } else { (if (al_eq(op, sym("ldp-post")) && (ins == vec![sym("ldp-post"), 29, 30, 31, 2])) { 31 } else { (if ((cr0 < 30) && (!((wmask & xav_bit(cr0)) == 0))) { 31 } else { cr0 }) }) });
    let f2 = (if (cr1 == cr0) { f1 } else { ((f1 & 67077119) | al_wrap((cr1 << 10))) });
    let w8 = (wmask & 255);
    let f2b = (if ((!((f2 & 65536) == 0)) && (!(w8 == 0))) { (f2 | al_wrap((w8 << 17))) } else { f2 });
    if al_eq(op, sym("blr")) {
        (f2b & (16 ^ 67108863))
    } else if al_eq(op, sym("bl")) {
        let tgt = xav_i1(ins);
        let mv_pub = al_at(mv_sets, 0);
        let mv_clr = al_at(mv_sets, 1);
        if (al_truthy(&(xav_a64_rt_mv_clr_p(tgt))) || (stringp(tgt) && mv_clr.contains_key(tgt))) {
            ((f2 & (33522656 ^ 67108863)) | 16)
        } else if ((!((f2b & 16) == 0)) && al_truthy(&(xav_a64_tgt_may_mv_p(tgt, mv_pub, cfgm)))) {
            (f2b & (16 ^ 67108863))
        } else {
            f2b
        }
    } else if ((al_eq(op, sym("str-x")) || al_eq(op, sym("stur-x"))) &&
        (xav_i2(ins) == 28) &&
        (xav_i3(ins) == 216)) {
        let r = xav_i1(ins);
        let k = if (al_truthy(&(fixnump(r))) && (al_at(st, 13)).contains_key(r)) {
            (al_at(st, 13)).get(r)
        } else {
            0
        };
        let kc = (if ((k >= 1) && (k <= 8)) { k } else { 0 });
        if (!((f2b & 65536) == 0)) {
            ((f2b & (960 ^ 67108863)) | (960 | 33423360))
        } else if ((f2b & 32768) == 0) {
            ((f2b & (33728 ^ 67108863)) | al_wrap((kc << 6)))
        } else {
            let ko = ((f2b >> 6) & 15);
            let kn = (if ((kc == 0) || (ko == 0)) { 15 } else { (if (kc > ko) { kc } else { ko }) });
            ((f2b & (960 ^ 67108863)) | al_wrap((kn << 6)))
        }
    } else if ((al_eq(op, sym("str-x")) || al_eq(op, sym("stur-x"))) &&
        (xav_i2(ins) == 28) &&
        (xav_i3(ins) == 224)) {
        let r = xav_i1(ins);
        let is_cfp = if ((!(al_truthy(&(al_at(st, 1))))) && (!(al_truthy(&(al_at(st, 2))))) && (r == 29)) {
            true
        } else {
            if al_truthy(&(al_at(st, 1))) {
                (if al_truthy(&(al_at(st, 2))) { ((cr0 < 30) && (r == cr0)) } else { None })
            } else {
                None
            }
        };
        if (r == 31) {
            ((f2 & (33522672 ^ 67108863)) | 16)
        } else if (al_truthy(&(is_cfp)) && (((f2 >> 6) & 15) > 0)) {
            ((f2 & (33488944 ^ 67108863)) | 32768)
        } else if (al_truthy(&(is_cfp)) &&
            ((al_at(st, 31) & 768) == 768) &&
            al_truthy(&({
                let ovw = (255 & ((al_at(st, 31) & 254) ^ 255));
                ((ovw & (xav_a64_all_ptr_mask(st) | al_at(st, 33))) == 0)
            }))) {
            let ovw = (255 & ((al_at(st, 31) & 254) ^ 255));
            ((f2 & (33522672 ^ 67108863)) | (65536 | al_wrap((ovw << 17))))
        } else {
            ((f2 & (33522672 ^ 67108863)) | 32)
        }
    } else {
        f2b
    }
}

/// Format the final AArch64 MIR failure message, mirroring x86-64 `xav-amir-mir-fail-msg`: when verification failed on
/// an unwritten-stack read while AIR-L Tier-2 evidence is present and itself fails, report the Tier-2 diagnostic so
/// layout/slot mismatches are never masked while staying strictly fail-closed.
pub fn xav_a64_mir_fail_msg(mir_fns: Vec<Val>, lmod: Val, v2_p: bool, mode: String, msg_m: String) -> String {
    if ((!lmod.is_none()) && (string_find(msg_m, ": read of unwritten stack bytes ", 0) >= 0)) {
        let (ok_t2, msg_t2) = xav_a64_tier2_verify_mod(mir_fns, lmod, v2_p);
        if al_truthy(&(ok_t2)) {
            concat("[", mode, " A64-MIR] ", msg_m)
        } else {
            concat("[", mode, " A64-MIR-T2] ", msg_t2)
        }
    } else {
        concat("[", mode, " A64-MIR] ", msg_m)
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
    let km = (if al_truthy(&(trap_p)) { 268435201 } else { 268435200 });
    let sa = al_at(st, 25);
    (65536 | ((sa & km) | al_wrap((((sa >> 30) & km) << 30))))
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
    } else if (!((1 & al_at(st, 33)) == 0)) {
        "catch-return value x0 is a call-clobbered dead register"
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
pub fn xav_a64_catch_unwind_len(imap: Vec<Val>, s: i64, e: i64) -> i64 {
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

/// Delivered multi-value lane bitmask (`x0..x(K-1)`) published by `[x28 + 216]` in `imap[s..e)`, or `255` when unknown.
// local
fn xav_a64_catch_deliv_mask(imap: Vec<Val>, s: i64, i: i64, acc: i64) -> i64 {
    if (i < s) {
        acc
    } else {
        let ins = al_at(imap, i);
        if (pairp(ins) &&
            (al_eq(head(ins), sym("str-x")) || al_eq(head(ins), sym("stur-x"))) &&
            (xav_i2(ins) == 28) &&
            (xav_i3(ins) == 216)) {
            let k = if (i > s) {
                xav_a64_blk_reg_src(imap, al_wrap((i - 1)), xav_i1(ins), 64, None)
            } else {
                None
            };
            if (al_truthy(&(fixnump(k))) && (k >= 1) && (k <= 8)) {
                al_wrap((xav_bit(k) - 1))
            } else {
                255
            }
        } else {
            xav_a64_catch_deliv_mask(imap, s, al_wrap((i - 1)), acc)
        }
    }
}

/// "" or why the inline catch unwind tail (xav-a64-catch-unwind-len) of block `[s, body-end)` in state `st` may not
/// transfer: x9 must be a verified non-null catch top, no own record may still be installed, `x0..x7` may hold no
/// frame/stack/TC/catch pointer or forged closure constant, and delivered lanes `x0..x(K-1)` may hold no
/// call-clobbered dead register.
pub fn xav_a64_catch_tail_err(st: Vec<Val>, imap: Vec<Val>, s: i64, body_end: i64) -> String {
    let pm = (255 & xav_a64_all_ptr_mask(st));
    let cm = (xav_a64_catch_deliv_mask(imap, s, al_wrap((body_end - 1)), 255) & al_at(st, 33));
    let fm = xav_a64_forged_lanes(st, 0, 0);
    if (!((!((al_at(st, 20) & 2) == 0)) && (!((al_at(st, 17) & xav_bit(9)) == 0)))) {
        "catch unwind tail without verified non-null catch-top in x9"
    } else if al_truthy(&(xav_a64_hstk_live_p(al_at(st, 26)))) {
        "catch unwind tail with own catch record still installed"
    } else if (!(pm == 0)) {
        concat("catch unwind tail delivers a frame/stack/TC pointer in x", (xav_first_bit_loop(pm, 0)).to_string())
    } else if (!(cm == 0)) {
        concat("catch unwind tail delivers a call-clobbered dead register in x", (xav_first_bit_loop(cm, 0)).to_string())
    } else if (!(fm == 0)) {
        concat("catch unwind tail delivers a forged closure (an exact tag-4 constant) in x", (xav_first_bit_loop(fm, 0)).to_string())
    } else {
        ""
    }
}

/// Mark stack words `[nsp, nsp+8)` and `[nsp+8, nsp+16)` with `eslots` bit 8 for whichever registers of an
/// `rt_arena_unwind_to` `stp-pre` save held call-clobbered-dead values (`cd-m`), setting sticky bit 31 in `cd-m`.
// local
fn xav_a64_mark_cd_stp(ins: Vec<Val>, st: Vec<Val>, nst: Vec<Val>) -> Vec<Val> {
    let cd = al_at(st, 33);
    let es0 = al_at(nst, 23);
    let nsp = al_at(nst, 0);
    let r1 = xav_i1(ins);
    let r2 = xav_i2(ins);
    let es1 = if (!((cd & xav_bit(r1)) == 0)) {
        map_put(es0, nsp, (al_map_get_or(es0, nsp, 0) | 8))
    } else {
        es0
    };
    let es2 = if (!((cd & xav_bit(r2)) == 0)) {
        map_put(es1, al_wrap((nsp + 8)), (al_map_get_or(es1, al_wrap((nsp + 8)), 0) | 8))
    } else {
        es1
    };
    if al_eq(es2, es0) {
        nst
    } else {
        map_put(map_put(nst, 23, es2), 33, (al_at(nst, 33) | 2147483648))
    }
}

/// Check whether a `raw-mv` function (`ret-m > 1`) may tail-transfer to `tgt` (must be in `rmv-m` covering `ret-m`).
pub fn xav_a64_rmv_tail_err(tgt: Val, rmv_m: XaiStrIntMap, ret_m: i64, fn_name: String, idx: i64) -> String {
    if ((ret_m <= 1) || (stringp(tgt) && al_truthy(&(xav_a64_trap_lbl_p(tgt))))) {
        ""
    } else if (stringp(tgt) && rmv_m.contains_key(tgt) && ((rmv_m.get(tgt) & ret_m) == ret_m)) {
        ""
    } else {
        concat(fn_name, "@", idx.to_string(), ": raw-mv function tail-transfers to target ", tgt.to_string(), " that does not return all required GPR lanes")
    }
}

/// Post-step hook of the AArch64 step (xav-a64-step-inst) on its post-state `nst`: a dead scratch spill
/// (xav-a64-dead-spill-p) marks its stack word (eslots bit 4), a call-clobbered-dead own-stack spill marks
/// its stack word (eslots bit 8), and handler/call MV delivery facts advance (xav-a64-hdlv-post). A call leaves x16/x17
/// as dead scratch and, when `mv-en` holds and `[x28 + 224]` was clean before the call (`flags` bit 4), seeds `hdlv`
/// `DLV` + `FRESH` for any dead `x1..x7` lanes so a verified multi-value receive cascade can revive them.
pub fn xav_a64_step_post(ins: Vec<Val>, st: Vec<Val>, nst: Vec<Val>, mv_en: bool) -> Vec<Val> {
    let op = head(ins);
    if ((al_at(st, 31) == 0) &&
        (!(al_truthy(&({
            let __xar_case_k = op;
            if __xar_case_k == sym("bl") || __xar_case_k == sym("blr") || __xar_case_k == sym("str-x") || __xar_case_k == sym("stur-x") || __xar_case_k == sym("stp-off") || __xar_case_k == sym("stp-pre") || __xar_case_k == sym("ldr-x") || __xar_case_k == sym("ldur-x") {
                true
            } else {
                None
            }
        }))))) {
        nst
    } else {
        let n0 = (if (al_at(st, 33) == 0) { nst } else { (if al_truthy(&(xav_a64_cd_stp_pre_p(ins))) { xav_a64_mark_cd_stp(ins, st, nst) } else { (if al_truthy(&(xav_a64_cd_own_spill_p(ins, st))) { xav_a64_mark_cd_own(ins, st, nst) } else { nst }) }) });
        let n1 = if al_truthy(&(xav_a64_dead_spill_p(ins, st))) {
            {
                let (_s, boff) = xav_a64_stk_base_off(xav_i2(ins), st);
                let w = al_wrap((boff + xav_i3(ins)));
                map_put(n0, 23, map_put(al_at(n0, 23), w, (al_map_get_or(al_at(n0, 23), w, 0) | 4)))
            }
        } else {
            n0
        };
        let n2 = xav_a64_hdlv_post(ins, st, n1);
        if (al_eq(op, sym("bl")) || al_eq(op, sym("blr"))) {
            let cd7 = if (al_truthy(&(mv_en)) && (!((al_at(st, 20) & 16) == 0))) {
                (al_at(n2, 33) & 254)
            } else {
                0
            };
            let h0 = (al_at(n2, 31) | xav_a64_dead_bits(196608));
            let h1 = (if (cd7 == 0) { h0 } else { ((cd7 | 256) | (h0 & (2251799813685247 ^ -1))) });
            map_put(map_put(n2, 16, (al_at(n2, 16) | 196608)), 31, h1)
        } else {
            n2
        }
    }
}

/// Handler delivery facts (state slot 31, `hdlv`), set at a catch-handler entry (xav-a64-hdl-hdlv) or after a cleared
/// multi-value call (xav-a64-step-post) and only weakened afterwards: bits 1..7 (DLV) the dead lanes x1..x7 still as
/// left; 256 (FRESH) the multi-value count [x28 + 216] and marker [x28 + 224] unchanged; 512 (MKOK) the entry marker
/// proven equal to x29 on this path; 1024 (EQM) the flags hold `entry marker == x29`; 2048 (GTV) the flags satisfy
/// `gt` only when the entry marker equals x29 and the entry count exceeds J (bits 12..14); bits 15..32 x0..x17 holding
/// the entry marker; bits 33..50 x0..x17 holding the entry count; bits 51..58 the dead scratch registers
/// (xav-a64-dead-m, xav-a64-hdlv-dead).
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
            let clr = (xav_bit(xav_i1(ins)) ^ 2147483647);
            map_put(map_put(map_put(n2, 16, (al_at(n2, 16) & clr)), 33, (al_at(n2, 33) & clr)), 22, if al_truthy(&(xav_a64_elig_reg_p(xav_i3(ins), al_at(st, 22)))) {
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
                                                    (
                                                        (s >= 0) &&
                                                        ((s < 31) && (((xav_a64_all_ptr_mask(st) | (al_at(st, 25) | al_at(st, 33))) & xav_bit(s)) == 0))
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

/// Return the unique `eslots` key `w < 0` with `sa` bit 2 set in `ea` and clear in `eb`, or `0` if none / multiple.
// local
fn xav_a64_disc_uniq_slot(ea: XaiIntIntMap, eb: XaiIntIntMap) -> i64 {
    al_map_fold((|acc: i64, k: i64, v: i64| -> i64 {
        if ((acc == 1) || (k >= 0) || ((v & 2) == 0) || (!((al_map_get_or(eb, k, 0) & 2) == 0))) {
            acc
        } else if (acc == 0) {
            k
        } else {
            1
        }
    }), 0, ea)
}

/// xav-a64-refine-branch plus the receive's marker check (EQM/MKOK), sound multi-value `x0`-discriminant clearing, and
/// tag-5 high-half (`clo-gen`) clearing when every address-taken closure's static `x0` return is proven `(x0 & 7) != 5`.
pub fn xav_a64_refine_branch_mv(imap: Vec<Val>, s: i64, e: i64, st: Vec<Val>, sa_info: Vec<Val>) -> (Vec<Val>, Vec<Val>) {
    let (st_t0, st_f0) = xav_a64_refine_branch(imap, s, e, st);
    let i0 = al_wrap((e - 1));
    let ins0 = al_at(imap, i0);
    let is_bc = al_eq(head(ins0), sym("bcond"));
    let cc = (if al_truthy(&(is_bc)) { xav_i1(ins0) } else { "" });
    let (dm, sw) = if (al_truthy(&(is_bc)) && ((cc == "eq") || (cc == "ne"))) {
    xav_a64_sa_disc_clear(imap, s, i0, st, al_at(sa_info, 0))
} else {
    (0, 0)
};
    let st_t1 = if (((!(dm == 0)) || (sw < 0)) && (cc == "eq")) {
        xav_a64_st_drop_sa_mask(st_t0, dm, sw)
    } else {
        st_t0
    };
    let st_f1 = if (((!(dm == 0)) || (sw < 0)) && (cc == "ne")) {
        xav_a64_st_drop_sa_mask(st_f0, dm, sw)
    } else {
        st_f0
    };
    let (tr, tk) = if (al_truthy(&(is_bc)) &&
        ((cc == "eq") || (cc == "ne")) &&
        ((!((al_at(st, 25) >> 30) == 0)) || ((al_at(st, 23)).len() > 0))) {
    xav_a64_tag_test_info(imap, s, i0)
} else {
    (-1, -1)
};
    let pr = if (al_truthy(&(is_bc)) &&
            ((cc == "eq") || (cc == "ne")) &&
            (tk < 0) &&
            (i0 >= al_wrap((s + 2))) &&
            (!((al_at(st, 25) >> 30) == 0)) &&
            al_truthy(&({
                let p1 = al_at(imap, al_wrap((i0 - 1)));
                let p2 = al_at(imap, al_wrap((i0 - 2)));
                (
                    al_eq(head(p1), sym("cmp-i")) &&
                    (
                        (xav_i1(p1) == 0) &&
                        (
                            (xav_i2(p1) == 7) &&
                            (
                                al_eq(head(p2), sym("bl")) &&
                                (stringp(xav_i1(p2)) && (al_at(sa_info, 6)).contains_key(xav_i1(p2)))
                            )
                        )
                    )
                )
            }))) {
        xav_a64_t5_pred_arg_reg(
            imap,
            al_wrap((i0 - 3)),
            (if (al_wrap((i0 - 10)) > s) { al_wrap((i0 - 10)) } else { s }),
            0
        )
    } else {
        -1
    };
    let st_t = (if (((tk == 5) || (tk == 1)) && (cc == "eq")) { xav_a64_st_drop_slot_from_ld(xav_a64_st_drop_hi(st_t1, tr), imap, al_wrap((i0 - 3)), tr, None) } else { (if ((pr >= 0) && (cc == "ne")) { xav_a64_st_drop_hi(st_t1, pr) } else { st_t1 }) });
    let st_f = (if (((tk == 5) || (tk == 1)) && (cc == "ne")) { xav_a64_st_drop_slot_from_ld(xav_a64_st_drop_hi(st_f1, tr), imap, al_wrap((i0 - 3)), tr, None) } else { (if ((pr >= 0) && (cc == "eq")) { xav_a64_st_drop_hi(st_f1, pr) } else { st_f1 }) });
    if ((!al_truthy(&(is_bc))) || ((al_at(st, 31) & 1024) == 0)) {
        (st_t, st_f)
    } else if (cc == "ne") {
        ((if ((al_at(st, 31) & 256) == 0) { st_t } else { xav_a64_st_set_bit(st_t, 20, 16) }), xav_a64_st_set_bit(st_f, 31, 512))
    } else if (cc == "eq") {
        (xav_a64_st_set_bit(st_t, 31, 512), (if ((al_at(st, 31) & 256) == 0) { st_f } else { xav_a64_st_set_bit(st_f, 20, 16) }))
    } else {
        (st_t, st_f)
    }
}

/// Return the GPR return-lane mask (`x0..x7`) of function `nm` (`255` for MV publishers, `rmv-m[nm]` for raw-mv, else 1).
// local
fn xav_a64_sa_fn_ret_m(nm: String, mv_sets: Vec<Val>, rmv_m: XaiStrIntMap) -> i64 {
    if (al_at(mv_sets, 0)).contains_key(nm) {
        255
    } else {
        al_map_get_or(rmv_m, nm, 1)
    }
}

/// Return the input GPR bitmask (`x0..x7`) whose static-label taint passes to `x0` for runtime field/element readers.
// local
fn xav_a64_rt_sa_pass_mask(lbl: Val) -> i64 {
    if (!(stringp(lbl) &&
        (lbl.len() >= 6) &&
        (al_at(lbl, 0) == 114) &&
        (al_at(lbl, 1) == 116) &&
        (al_at(lbl, 2) == 95))) {
        0
    } else {
        match al_at(lbl, 3) {
            98 => {
                if ((lbl == "rt_b_car") ||
                    (lbl == "rt_b_cdr") ||
                    (lbl == "rt_b_caar") ||
                    (lbl == "rt_b_cadr") ||
                    (lbl == "rt_b_cdar") ||
                    (lbl == "rt_b_cddr") ||
                    (lbl == "rt_b_vec_ref") ||
                    (lbl == "rt_b_at") ||
                    (lbl == "rt_b_elt") ||
                    (lbl == "rt_b_reverse") ||
                    (lbl == "rt_b_vecx_tail") ||
                    (lbl == "rt_b_vecx_take") ||
                    (lbl == "rt_b_vecx_drop") ||
                    (lbl == "rt_b_vecx_sub") ||
                    (lbl == "rt_b_map_get") ||
                    (lbl == "rt_b_map_get_raw") ||
                    (lbl == "rt_b_map_get_sym_raw") ||
                    (lbl == "rt_b_map_get_id_sub") ||
                    (lbl == "rt_b_map_get_str_sub") ||
                    (lbl == "rt_b_get") ||
                    (lbl == "rt_b_str") ||
                    (lbl == "rt_b_force")) {
                    1
                } else if ((lbl == "rt_b_nth") || (lbl == "rt_b_assoc") || (lbl == "rt_b_member")) {
                    2
                } else if ((lbl == "rt_b_append") || (lbl == "rt_b_vecx_append") || (lbl == "rt_b_vecx_push")) {
                    3
                } else {
                    0
                }
            }
            102 => {
                if (lbl == "rt_fbip_reverse") {
                    1
                } else {
                    0
                }
            }
            109 => {
                if (lbl == "rt_map_get_str_range") {
                    1
                } else {
                    0
                }
            }
            _ => {
                0
            }
        }
    }
}

/// Record address-taken closure targets (`xfn_*` with exact `rt_alloc_clo` arity or `-1`, or `xclo_*` with `-1`) from
/// `lbl` into `(ataken, ext-clo)`.
// local
fn xav_a64_sa_add_ataken(lbl: Val, ar: i64, cfgm: HashMap<Val, Val>, ataken: HashMap<Val, Val>, ext_clo: bool) -> (HashMap<Val, Val>, bool) {
    if (!stringp(lbl)) {
        (ataken, ext_clo)
    } else if cfgm.contains_key(lbl) {
        (xav_a64_sa_ataken_put(ataken, lbl, ar), ext_clo)
    } else if al_truthy(&(xav_sclo_lbl_p(lbl))) {
        let ls = xav_sclo_code_lbls(lbl);
        let res = xav_list_fold(
            (|acc, fn_: String| {
                if cfgm.contains_key(fn_) {
                    cons(xav_a64_sa_ataken_put(head(acc), fn_, -1), true)
                } else {
                    acc
                }
            }),
            cons(ataken, None),
            ls
        );
        (head(res), if al_truthy(&(ext_clo)) {
            ext_clo
        } else {
            ((!al_truthy(&(tail(res)))) && (!al_truthy(&(xav_sclo_same_unit_p(lbl)))))
        })
    } else {
        (ataken, ext_clo)
    }
}

/// Single linear scan of `imap[i..n)` returning `(values flags ataken ext-clo)`: bit 0 (`1`) = has `adr-lbl`/`adr-lbl-add`,
/// bit 1 (`2`) = has indirect call, bit 2 (`4`) = touches FP/SIMD, bit 3 (`8`) = RO-literal load op, bit 4 (`16`) =
/// direct self-recursion to `nm`, bit 5 (`32`) = calls `rt_w1d_vec_writable`.
// local
fn xav_a64_sa_scan_fn(imap: Vec<Val>, i: i64, n: i64, m: i64, nm: String, cfgm: HashMap<Val, Val>, ataken: HashMap<Val, Val>, ext_clo: bool) -> (i64, HashMap<Val, Val>, bool) {
    if (i >= n) {
        (m, ataken, ext_clo)
    } else {
        let ins = al_at(imap, i);
        let op = head(ins);
        if (al_eq(op, sym("adr-lbl")) || al_eq(op, sym("adr-lbl-add"))) {
            let lbl = xav_i2(ins);
            let ar = if (al_eq(op, sym("adr-lbl")) && (xav_i1(ins) == 0)) {
                xav_a64_sa_alloc_clo_arity(
                    imap,
                    al_wrap((i + 1)),
                    (if (al_wrap((i + 7)) < n) { al_wrap((i + 7)) } else { n }),
                    -1
                )
            } else {
                -1
            };
            let ro_adr = if (stringp(lbl) &&
                    ((al_eq(op, sym("adr-lbl")) && al_truthy(&(xav_amir_user_ns_p(lbl, "xba_dfk_")))) ||
                        (al_eq(op, sym("adr-lbl-add")) &&
                            (xav_i3(ins) == 2) &&
                            al_truthy(&(xav_amir_user_ns_p(lbl, "xstr_")))))) {
                64
            } else {
                0
            };
            let (at1, ex1) = xav_a64_sa_add_ataken(lbl, ar, cfgm, ataken, ext_clo);
            xav_a64_sa_scan_fn(imap, al_wrap((i + 1)), n, (m | (1 | ro_adr)), nm, cfgm, at1, ex1)
        } else {
            let m1 = {
                let __xar_case_k = op;
                if __xar_case_k == sym("lbl") || __xar_case_k == sym("mov-rr") || __xar_case_k == sym("movz") || __xar_case_k == sym("movn") || __xar_case_k == sym("movk") || __xar_case_k == sym("add-i") || __xar_case_k == sym("sub-i") || __xar_case_k == sym("add-i12") || __xar_case_k == sym("sub-i12") || __xar_case_k == sym("adds-i") || __xar_case_k == sym("subs-i") || __xar_case_k == sym("cmp-i") || __xar_case_k == sym("cmp-r") || __xar_case_k == sym("bcond") || __xar_case_k == sym("cbz") || __xar_case_k == sym("cbnz") || __xar_case_k == sym("tbz") || __xar_case_k == sym("tbnz") || __xar_case_k == sym("ldur-x") || __xar_case_k == sym("ldr-x") || __xar_case_k == sym("stur-x") || __xar_case_k == sym("str-x") || __xar_case_k == sym("stp-off") || __xar_case_k == sym("ldp-off") || __xar_case_k == sym("stp-pre") || __xar_case_k == sym("ldp-post") || __xar_case_k == sym("ret") || __xar_case_k == sym("and-bm") || __xar_case_k == sym("orr-bm") || __xar_case_k == sym("eor-bm") || __xar_case_k == sym("ubfm") || __xar_case_k == sym("sbfm") || __xar_case_k == sym("add-r") || __xar_case_k == sym("sub-r") || __xar_case_k == sym("orr-r") || __xar_case_k == sym("eor-r") || __xar_case_k == sym("and-r") || __xar_case_k == sym("bic-r") || __xar_case_k == sym("mul") || __xar_case_k == sym("sdiv") || __xar_case_k == sym("udiv") || __xar_case_k == sym("cset") || __xar_case_k == sym("csel") || __xar_case_k == sym("tst-bm") || __xar_case_k == sym("brk") || __xar_case_k == sym("nop") {
                    m
                } else if __xar_case_k == sym("blr") || __xar_case_k == sym("br") {
                    (m | 2)
                } else if __xar_case_k == sym("ldr-rb") || __xar_case_k == sym("ldr-rx") || __xar_case_k == sym("ldr-rw") || __xar_case_k == sym("ldr-rh") {
                    (m | 8)
                } else if __xar_case_k == sym("ldr-rd") || __xar_case_k == sym("ldur-d") || __xar_case_k == sym("ldr-d") {
                    (m | 12)
                } else if __xar_case_k == sym("bl") || __xar_case_k == sym("b") {
                    let tgt = xav_i1(ins);
                    let m0 = if ((tgt == "rt_call_clo") ||
                            (tgt == "rt_b_funcall") ||
                            (tgt == "rt_b_apply") ||
                            (tgt == "rt_tail_guard")) {
                        (m | 2)
                    } else {
                        m
                    };
                    let m2 = (if (tgt == nm) { (m0 | 16) } else { m0 });
                    if (al_eq(op, sym("bl")) && (tgt == "rt_w1d_vec_writable")) {
                        (m2 | 32)
                    } else {
                        m2
                    }
                } else {
                    if (((m & 4) == 0) &&
                        (al_truthy(&(xav_a64_fp_to_gpr_op_p(op))) ||
                            al_truthy(&(xav_a64_fp_store_op_p(op))) ||
                            (!(xav_a64_fp_dest_mask(ins) == 0)))) {
                        (m | 4)
                    } else {
                        m
                    }
                }
            };
            xav_a64_sa_scan_fn(imap, al_wrap((i + 1)), n, m1, nm, cfgm, ataken, ext_clo)
        }
    }
}

/// Reject a direct call or tail transfer to user callee `tgt` when a static-label-tainted argument (GPR `x0..x7` in
/// either `sa-m` half, FP, or TC word read by `tgt`) enters a parameter lane that `tgt` (or a transitive callee) stores through.
// local
fn xav_a64_sa_param_store_err(tgt: String, st: Vec<Val>, ctx: Vec<Val>, fn_name: String, idx: i64) -> String {
    let sa_raw = al_at(st, 25);
    let sa8 = (((sa_raw & 1073741823) | (sa_raw >> 30)) & 255);
    let fsa = (al_at(st, 28) & 4294902015);
    let tcf = al_at(st, 24);
    if ((sa8 == 0) && (fsa == 0) && (tcf.len() == 0)) {
        ""
    } else {
        let sv = al_map_get_or(al_at(al_at(ctx, 9), 0), tgt, None);
        let stin = (if sv.is_none() { 0 } else { (al_at(sv, 5) & 1023) });
        if (stin == 0) {
            ""
        } else {
            let tr = (if (sv.len() >= 8) { al_at(sv, 7) } else { 8589934591 });
            let tsink = xav_a64_sa_tsink_mask(tr);
            let tcin = if ((!((stin & 512) == 0)) && al_truthy(&(xav_a64_tcf_hits_rd_p(tcf, tsink)))) {
                512
            } else {
                0
            };
            let hit = ((sa8 | ((if (fsa == 0) { 0 } else { 256 }) | tcin)) & stin);
            if (hit == 0) {
                ""
            } else {
                xav_a64_sa_sink_msg(hit, tgt, fn_name, idx)
            }
        }
    }
}

/// Reject an indirect closure call (`blr`, closure tail `br`, or closure `rt_tail_guard`) when any active static-tainted
/// argument (`arg-mask` of `x0..x7`, FP, or TC) hits the closure store-through-parameter mask (exact target mask when `x9`
/// carries a local static closure `consts` marker `<= -281474976711000`, else arity-scoped `clo-astin` / `clo-stin`).
pub fn xav_a64_sa_ind_store_err(st: Vec<Val>, ctx: Vec<Val>, arg_mask: i64, fn_name: String, idx: i64, who: String) -> String {
    let sa_info = al_at(ctx, 9);
    let cstin0 = al_at(sa_info, 4);
    if (cstin0 == 0) {
        ""
    } else {
        let imap = al_at(ctx, 3);
        let c9 = al_map_get_or(al_at(st, 13), 9, 0);
        let sc_ok = xav_a64_sclo_mark_p(c9);
        let ar = if ((!al_truthy(&(sc_ok))) && vecp(imap)) {
            xav_a64_sa_ind_call_arity(
                imap,
                al_wrap((idx - 1)),
                (if (al_wrap((idx - 16)) > 0) { al_wrap((idx - 16)) } else { 0 })
            )
        } else {
            -1
        };
        let cstin = if al_truthy(&(sc_ok)) {
            al_wrap((-281474976711000 - c9))
        } else {
            xav_a64_sa_cstin_for(cstin0, al_at(sa_info, 5), ar)
        };
        if (cstin == 0) {
            ""
        } else {
            let sa_raw = al_at(st, 25);
            let sa8 = ((((sa_raw & 1073741823) | (sa_raw >> 30)) & 255) & arg_mask);
            let fsa = (if ((al_at(st, 28) & 4294902015) == 0) { 0 } else { 256 });
            let tcin = (if al_truthy(&(xav_a64_tcf_has_sa_p(al_at(st, 24)))) { 512 } else { 0 });
            let hit = ((sa8 | (fsa | tcin)) & cstin);
            if (hit == 0) {
                ""
            } else {
                xav_a64_sa_sink_msg(hit, who, fn_name, idx)
            }
        }
    }
}

/// Check whether any staged argument `j` in `0..narg-1` at `[boff + (skip + j)*8]` carries static-label taint (`eslots`
/// bit 2) into `cstin` (arg `j < 8` checked against bit `j`, extra arg `j >= 8` against TC bit 9).
// local
fn xav_a64_sa_staged_hit_p(es: XaiIntIntMap, boff: i64, skip: i64, j: i64, narg: i64, cstin: i64) -> bool {
    if (j >= narg) {
        None
    } else if (al_truthy(&((if (j < 8) { (!((cstin & xav_bit(j)) == 0)) } else { (!((cstin & 512) == 0)) }))) &&
        al_truthy(&(xav_a64_word_bit_overlap_p(
            es,
            al_wrap((boff + al_wrap((al_wrap((skip + j)) * 8)))),
            al_wrap((boff + al_wrap((al_wrap((al_wrap((skip + j)) + 1)) * 8)))),
            18
        )))) {
        true
    } else {
        xav_a64_sa_staged_hit_p(es, boff, skip, al_wrap((j + 1)), narg, cstin)
    }
}

/// Reject a closure dispatcher call (`rt_call_clo`, `rt_b_funcall`, `rt_b_apply`) when arity-scoped `clo-stin != 0` and
/// any staged argument word matching `clo-stin` (or FP/TC) carries static-label taint.
// local
fn xav_a64_sa_ind_disp_err(tgt: String, st: Vec<Val>, ctx: Vec<Val>, creg: i64, areg: i64, skip: i64, fn_name: String, idx: i64) -> String {
    let sa_info = al_at(ctx, 9);
    let cstin0 = al_at(sa_info, 4);
    if (cstin0 == 0) {
        ""
    } else {
        let has_k = ((al_at(st, 13)).contains_key(creg) && ((al_at(st, 13)).get(creg) >= 0));
        let k = (if al_truthy(&(has_k)) { (al_at(st, 13)).get(creg) } else { 8 });
        let narg = al_wrap((k - skip));
        let c0 = (if (tgt == "rt_call_clo") { al_map_get_or(al_at(st, 13), 0, 0) } else { (if ((al_at(st, 15)).contains_key(areg) && al_truthy(&(al_at(st, 1)))) { {
            let xo = al_wrap(((al_at(st, 15)).get(areg) - al_at(st, 3)));
            if ((xo < 0) && (xo >= -1000)) {
                al_map_get_or(al_at(st, 13), al_wrap((4000 + xo)), 0)
            } else {
                0
            }
        } } else { 0 }) });
        let sc_ok = xav_a64_sclo_mark_p(c0);
        let ar = if ((!al_truthy(&(sc_ok))) && (!(tgt == "rt_b_apply")) && al_truthy(&(has_k)) && (narg >= 0)) {
            narg
        } else {
            -1
        };
        let cstin = if al_truthy(&(sc_ok)) {
            al_wrap((-281474976711000 - c0))
        } else {
            xav_a64_sa_cstin_for(cstin0, al_at(sa_info, 5), ar)
        };
        if (cstin == 0) {
            ""
        } else {
            let fsa = (if ((al_at(st, 28) & 4294902015) == 0) { 0 } else { 256 });
            let tcin = (if al_truthy(&(xav_a64_tcf_has_sa_p(al_at(st, 24)))) { 512 } else { 0 });
            let hit0 = ((fsa | tcin) & cstin);
            if (!(hit0 == 0)) {
                xav_a64_sa_sink_msg(hit0, tgt, fn_name, idx)
            } else if (((cstin & 767) == 0) || (!(al_at(st, 15)).contains_key(areg))) {
                ""
            } else {
                let boff = (al_at(st, 15)).get(areg);
                let hit = if ((!(tgt == "rt_b_apply")) && al_truthy(&(has_k)) && (narg >= 0) && (narg <= 32)) {
                    xav_a64_sa_staged_hit_p(al_at(st, 23), boff, skip, 0, narg, cstin)
                } else {
                    if (narg > 0) {
                        if (!((cstin & 255) == 0)) {
                            xav_a64_word_bit_overlap_p(
                                al_at(st, 23),
                                al_wrap((boff + al_wrap((skip * 8)))),
                                al_wrap((boff + al_wrap(((if (k < 8) { k } else { 8 }) * 8)))),
                                18
                            )
                        } else {
                            None
                        }
                    } else {
                        None
                    }
                };
                if (!al_truthy(&(hit))) {
                    ""
                } else {
                    concat(fn_name, "@", idx.to_string(), ": forbidden static code/data label address in staged arguments to ", tgt, " (stores through parameter)")
                }
            }
        }
    }
}

/// Scan `imap[s..i)` backward up to 8 instructions for a constant `(movz r imm 0)` setting register `r`, or -1.
pub fn xav_a64_sa_find_movz(imap: Vec<Val>, j: i64, lim: i64, r: i64) -> i64 {
    if (j < lim) {
        -1
    } else {
        let ins = al_at(imap, j);
        if (al_eq(head(ins), sym("movz")) && (xav_i1(ins) == r) && (xav_i3(ins) == 0)) {
            xav_i2(ins)
        } else if (!((xav_a64_gpr_write_mask(ins) & xav_bit(r)) == 0)) {
            -1
        } else {
            xav_a64_sa_find_movz(imap, al_wrap((j - 1)), lim, r)
        }
    }
}

/// Union provenances of staged arguments `[boff + (skip + j)*8]` for `j < narg` matching sink mask `m10`.
// local
fn xav_a64_sa_staged_loop(sp_sa: Val, sp_unk: i64, boff: i64, skip: i64, j: i64, narg: i64, m10: i64, acc: i64) -> i64 {
    if (j >= narg) {
        acc
    } else {
        let hit = (if (j < 8) { (!((m10 & xav_bit(j)) == 0)) } else { (!((m10 & 512) == 0)) });
        xav_a64_sa_staged_loop(sp_sa, sp_unk, boff, skip, al_wrap((j + 1)), narg, m10, if al_truthy(&(hit)) {
            (acc | xav_a64_sa_stk_read(sp_sa, sp_unk, al_wrap((boff + al_wrap((al_wrap((skip + j)) * 8)))), 8))
        } else {
            acc
        })
    }
}

/// Compute exact staged-argument provenance hitting `m10` at a `rt_call_clo` / `rt_b_funcall` / `rt_b_apply` call,
/// falling back to `sp-all` when the staged count or base offset is unknown (or for `rt_b_apply`).
// local
fn xav_a64_sa_staged_prov(tgt: Val, imap: Vec<Val>, s: i64, i: i64, m10: i64, sp_sa: Val, sp_unk: i64, sp_off: Val) -> i64 {
    if ((m10 & 767) == 0) {
        0
    } else {
        let is_cc = (tgt == "rt_call_clo");
        let is_fc = (tgt == "rt_b_funcall");
        let creg = (if al_truthy(&(is_cc)) { 1 } else { 0 });
        let areg = (if al_truthy(&(is_cc)) { 2 } else { 1 });
        let skip = (if al_truthy(&(is_cc)) { 0 } else { 1 });
        let lim = (if (al_wrap((i - 8)) > s) { al_wrap((i - 8)) } else { s });
        let k = if (al_truthy(&(is_cc)) || al_truthy(&(is_fc))) {
            xav_a64_sa_find_movz(imap, al_wrap((i - 1)), lim, creg)
        } else {
            -1
        };
        if ((al_truthy(&(is_cc)) || al_truthy(&(is_fc))) &&
            (k >= skip) &&
            (k <= 32) &&
            (!sp_off.is_none()) &&
            sp_off.contains_key(areg)) {
            xav_a64_sa_staged_loop(sp_sa, sp_unk, sp_off.get(areg), skip, 0, al_wrap((k - skip)), m10, 0)
        } else if ((m10 & 255) == 0) {
            0
        } else {
            xav_a64_sa_stk_all(sp_sa, sp_unk)
        }
    }
}

/// Update `(sp-sa sp-unk tc stin)` across one store instruction `ins` with per-word pair precision (LOW-3) and downward
/// parameter-store sink tracking (`stin`). `sp-rel` is unboxed `sp - x29` (`<= 0` when known, `1` when unknown).
// local
fn xav_a64_sa_step_store(ins: Vec<Val>, p0: i64, p1: i64, p2: i64, p3: i64, p4: i64, p5: i64, fp0: i64, fp1: i64, fph: i64, spm: i64, tcm: i64, tc: Val, sp_sa: Val, sp_unk: i64, sp_rel: i64, sp_off: Val) -> (Val, i64, Val, i64) {
    let op = head(ins);
    let dbase = xav_a64_dyn_store_base(ins);
    if (dbase >= 0) {
        let didx = xav_a64_dyn_index(ins);
        let st_b = if ((dbase == 31) ||
                (dbase == 29) ||
                (dbase == 28) ||
                (!(((spm | tcm) & xav_a64_reg_bit(dbase, None)) == 0))) {
            0
        } else {
            xav_a64_p_get(dbase, p0, p1, p2, p3, p4, p5)
        };
        let st_i = (if ((didx >= 0) && (didx < 30)) { xav_a64_p_get(didx, p0, p1, p2, p3, p4, p5) } else { 0 });
        let st_m = (st_b | st_i);
        let dp = if al_truthy(&(xav_a64_fp_store_op_p(op))) {
            xav_a64_fp_get(xav_i1(ins), fp0, fp1, fph)
        } else {
            xav_a64_p_get(xav_i1(ins), p0, p1, p2, p3, p4, p5)
        };
        let is_sp = ((dbase == 31) || ((dbase == 29) || (!((spm & xav_a64_reg_bit(dbase, None)) == 0))));
        let is_tc = ((dbase == 28) || (!((tcm & xav_a64_reg_bit(dbase, None)) == 0)));
        (sp_sa, (if al_truthy(&(is_sp)) { (sp_unk | dp) } else { sp_unk }), (if al_truthy(&(is_tc)) { xav_a64_sa_tc_or_unk(tc, dp) } else { tc }), (st_m & 3071))
    } else {
        let (is_st, base, lo, _hi) = xav_a64_store_span(ins);
        if (!al_truthy(&(is_st))) {
            (sp_sa, sp_unk, tc, 0)
        } else {
            let is_fp = xav_a64_fp_store_op_p(op);
            let v1 = if al_truthy(&(is_fp)) {
                xav_a64_fp_get(xav_i1(ins), fp0, fp1, fph)
            } else {
                xav_a64_p_get(xav_i1(ins), p0, p1, p2, p3, p4, p5)
            };
            let is_pr = (
                al_eq(op, sym("stp-off")) ||
                (al_eq(op, sym("stp-pre")) || (al_eq(op, sym("stp-d-off")) || al_eq(op, sym("stp-q-off"))))
            );
            let v2 = if al_truthy(&(is_pr)) {
                if al_truthy(&(is_fp)) {
                    xav_a64_fp_get(xav_i2(ins), fp0, fp1, fph)
                } else {
                    xav_a64_p_get(xav_i2(ins), p0, p1, p2, p3, p4, p5)
                }
            } else {
                0
            };
            let vall = (v1 | v2);
            let is_sp_exact = ((base == 31) && (sp_rel <= 0));
            let is_x29 = if (base == 29) {
                true
            } else {
                if al_truthy(&(is_sp_exact)) {
                    is_sp_exact
                } else {
                    ((!sp_off.is_none()) && sp_off.contains_key(base))
                }
            };
            let xlo = (if (base == 29) { lo } else { (if al_truthy(&(is_sp_exact)) { al_wrap((sp_rel + lo)) } else { (if al_truthy(&(is_x29)) { al_wrap((sp_off.get(base) + lo)) } else { lo }) }) });
            if (al_truthy(&(is_x29)) &&
                (al_eq(op, sym("str-x")) ||
                    al_eq(op, sym("stur-x")) ||
                    al_eq(op, sym("str-d")) ||
                    al_eq(op, sym("stur-d")))) {
                (xav_a64_sa_stk_put(sp_sa, xlo, v1), sp_unk, tc, 0)
            } else if (al_truthy(&(is_x29)) &&
                (al_eq(op, sym("stp-off")) || al_eq(op, sym("stp-pre")) || al_eq(op, sym("stp-d-off")))) {
                (xav_a64_sa_stk_put(xav_a64_sa_stk_put(sp_sa, xlo, v1), al_wrap((xlo + 8)), v2), sp_unk, tc, 0)
            } else if (al_truthy(&(is_x29)) && (al_eq(op, sym("str-q")) || al_eq(op, sym("stur-q")))) {
                (xav_a64_sa_stk_put(xav_a64_sa_stk_put(sp_sa, xlo, v1), al_wrap((xlo + 8)), v1), sp_unk, tc, 0)
            } else if (al_truthy(&(is_x29)) && al_eq(op, sym("stp-q-off"))) {
                let s1 = xav_a64_sa_stk_put(xav_a64_sa_stk_put(sp_sa, xlo, v1), al_wrap((xlo + 8)), v1);
                let s2 = xav_a64_sa_stk_put(xav_a64_sa_stk_put(s1, al_wrap((xlo + 16)), v2), al_wrap((xlo + 24)), v2);
                (s2, sp_unk, tc, 0)
            } else if ((base == 31) ||
                al_truthy(&(is_x29)) ||
                ((base >= 0) && (base < 31) && (!((spm & xav_bit(base)) == 0)))) {
                (sp_sa, (sp_unk | vall), tc, 0)
            } else if ((base == 28) &&
                (lo >= 512) &&
                (lo < 8704) &&
                (al_eq(op, sym("str-x")) ||
                    al_eq(op, sym("stur-x")) ||
                    al_eq(op, sym("str-d")) ||
                    al_eq(op, sym("stur-d")))) {
                (sp_sa, sp_unk, xav_a64_sa_tc_put(tc, lo, v1), 0)
            } else if ((base == 28) &&
                (lo >= 512) &&
                (lo < 8696) &&
                (al_eq(op, sym("stp-off")) || al_eq(op, sym("stp-d-off")))) {
                (sp_sa, sp_unk, xav_a64_sa_tc_put(xav_a64_sa_tc_put(tc, lo, v1), al_wrap((lo + 8)), v2), 0)
            } else if ((base == 28) || ((base >= 0) && (base < 31) && (!((tcm & xav_bit(base)) == 0)))) {
                (sp_sa, sp_unk, xav_a64_sa_tc_or_unk(tc, vall), 0)
            } else {
                (sp_sa, sp_unk, tc, (xav_a64_p_get(base, p0, p1, p2, p3, p4, p5) & 3071))
            }
        }
    }
}

/// Advance state `(p0..p5, fp0, fp1, fph, spm, tcm, tc, sp-sa, sp-unk, sp-rel, sp-off)` across one generic non-control
/// instruction `ins`, returning `(values next-st-vec stin tcrd)`.
// local
fn xav_a64_sa_step_generic(ins: Vec<Val>, p0: i64, p1: i64, p2: i64, p3: i64, p4: i64, p5: i64, fp0: i64, fp1: i64, fph: i64, spm: i64, tcm: i64, tc: Val, sp_sa: Val, sp_unk: i64, sp_rel: i64, sp_off: Val, tc_probe: i64, xstr_b: bool) -> (Vec<Val>, i64, i64) {
    let op = head(ins);
    let w30 = (xav_a64_gpr_write_mask(ins) & 1073741823);
    let dm = xav_a64_fp_dest_mask(ins);
    let vrm = xav_a64_gpr_val_read_mask(ins);
    let spm1 = if (w30 == 0) {
        spm
    } else {
        {
            let s0 = ((spm & (w30 ^ 2147483647)) | 536870912);
            let s1 = (if (!((vrm & (spm & 2147483647)) == 0)) { (s0 | w30) } else { s0 });
            let z0 = (if (((w30 & 1) == 0) && (!((spm & 2147483648) == 0))) { 1 } else { 0 });
            let wr0 = ((spm >> 32) & 31);
            let wr = (if ((wr0 >= 31) || (!((w30 & (1 | xav_bit(wr0))) == 0))) { 31 } else { wr0 });
            let z11 = (if (((w30 & 2048) == 0) && (!((spm & 137438953472) == 0))) { 1 } else { 0 });
            let okw0 = ((spm >> 38) & 31);
            let okw = (if ((okw0 >= 31) || (!((w30 & xav_bit(okw0)) == 0))) { 31 } else { okw0 });
            (xav_a64_spm_pack(s1, z0, wr, z11, okw) | ((if ((w30 & 1) == 0) { (spm & 8796093022208) } else { 0 }) | (if ((w30 & 2) == 0) { (spm & 17592186044416) } else { 0 })))
        }
    };
    let tcm1 = if (w30 == 0) {
        tcm
    } else {
        {
            let tlo0 = (((tcm & 1073741823) & (w30 ^ 1073741823)) | 268435456);
            let tlo = (if (!(((vrm & 1073741823) & (tcm & 1073741823)) == 0)) { (tlo0 | w30) } else { tlo0 });
            let nhi = ((tcm >> 30) & ((w30 & 536870911) ^ 536870911));
            (tlo | al_wrap((nhi << 30)))
        }
    };
    let sr1 = if (al_eq(op, sym("stp-pre")) && (xav_i3(ins) == 31)) {
        (if (sp_rel <= 0) { al_wrap((sp_rel + al_wrap((8 * xav_i4(ins))))) } else { 1 })
    } else {
        sp_rel
    };
    let so1 = (if sp_off.is_none() { None } else { xav_a64_spoff_del_mask(sp_off, w30) });
    let w = xav_a64_load_width(op);
    let (gv, tr1) = (if (w30 == 0) { (0, 0) } else { (if al_truthy(&(xav_a64_fp_to_gpr_op_p(op))) { (xav_a64_fp_read_mask(xav_a64_fp_src_mask(ins), fp0, fp1, fph, 0), 0) } else { (if (w > 0) { {
    let di = xav_a64_dyn_index(ins);
    let b = if (al_eq(op, sym("ldp-off")) || al_eq(op, sym("ldp-post"))) {
        xav_i3(ins)
    } else {
        xav_i2(ins)
    };
    if (di >= 0) {
        let tc_p = (
            (b == 28) ||
            ((!((tcm & xav_a64_reg_bit(b, None)) == 0)) || (!((tcm & xav_a64_reg_bit(di, None)) == 0)))
        );
        ((if ((b == 31) ||
                (!((spm & xav_a64_reg_bit(b, None)) == 0)) ||
                (!((spm & xav_a64_reg_bit(di, None)) == 0))) {
            xav_a64_sa_stk_all(sp_sa, sp_unk)
        } else {
            0
        } | ((if al_truthy(&(tc_p)) { (512 | xav_a64_sa_tc_out(tc)) } else { 0 }) | ((if al_truthy(&(xstr_b)) { 0 } else { xav_a64_p_get(b, p0, p1, p2, p3, p4, p5) }) | xav_a64_p_get(di, p0, p1, p2, p3, p4, p5)))), (if al_truthy(&(tc_p)) { 4294967296 } else { 0 }))
    } else {
        xav_a64_sa_loadw(b, xav_a64_load_off(ins), w, p0, p1, p2, p3, p4, p5, spm, tcm, tc, sp_sa, sp_unk, sp_rel, sp_off, tc_probe)
    }
} } else { (xav_a64_p_read_mask((vrm & 1073741823), p0, p1, p2, p3, p4, p5, 0), 0) }) }) });
    let (sp1, su1, tc1, st1) = {
    let __xar_case_k = op;
    if __xar_case_k == sym("add-r") || __xar_case_k == sym("sub-r") || __xar_case_k == sym("orr-r") || __xar_case_k == sym("eor-r") || __xar_case_k == sym("and-r") || __xar_case_k == sym("csel") || __xar_case_k == sym("movk") || __xar_case_k == sym("mul") || __xar_case_k == sym("sdiv") || __xar_case_k == sym("udiv") || __xar_case_k == sym("madd") || __xar_case_k == sym("msub") || __xar_case_k == sym("add-r-lsl") || __xar_case_k == sym("add-r-lsr") || __xar_case_k == sym("add-r-asr") || __xar_case_k == sym("orr-r-lsl") || __xar_case_k == sym("add-ext") || __xar_case_k == sym("sub-ext") || __xar_case_k == sym("ldr-w") || __xar_case_k == sym("ldur-w") || __xar_case_k == sym("ldr-b") || __xar_case_k == sym("ldur-b") || __xar_case_k == sym("ldr-h") || __xar_case_k == sym("ldur-h") || __xar_case_k == sym("ldr-rx") || __xar_case_k == sym("ldr-rb") || __xar_case_k == sym("ldr-rd") || __xar_case_k == sym("ldur-d") || __xar_case_k == sym("ldr-d") || __xar_case_k == sym("fcmp-d") || __xar_case_k == sym("fadd-d") || __xar_case_k == sym("fsub-d") || __xar_case_k == sym("fmul-d") || __xar_case_k == sym("fdiv-d") || __xar_case_k == sym("fmov-dd") || __xar_case_k == sym("fmov-di") || __xar_case_k == sym("v-movi0") || __xar_case_k == sym("fmov-dx") || __xar_case_k == sym("fmov-xd") || __xar_case_k == sym("scvtf-dx") || __xar_case_k == sym("fcvtzs-xd") || __xar_case_k == sym("v-dup-gpr") {
        (sp_sa, sp_unk, tc, 0)
    } else {
        xav_a64_sa_step_store(ins, p0, p1, p2, p3, p4, p5, fp0, fp1, fph, spm, tcm, tc, sp_sa, sp_unk, sp_rel, sp_off)
    }
};
    let (q0, q1, q2, q3, q4, q5) = xav_a64_p_set_mask(w30, gv, p0, p1, p2, p3, p4, p5);
    if (dm == 0) {
        (vec![q0, q1, q2, q3, q4, q5, fp0, fp1, fph, spm1, tcm1, tc1, sp1, su1, sr1, so1], st1, tr1)
    } else if (al_eq(op, sym("ldp-d-off")) &&
        ((xav_i3(ins) == 29) ||
            ((xav_i3(ins) == 31) && (sp_rel <= 0)) ||
            ((!sp_off.is_none()) && sp_off.contains_key(xav_i3(ins))))) {
        let b = xav_i3(ins);
        let bo = (if (b == 29) { 0 } else { (if (b == 31) { sp_rel } else { sp_off.get(b) }) });
        let lo = al_wrap((bo + al_wrap((8 * xav_i4(ins)))));
        let v1 = xav_a64_sa_stk_read(sp_sa, sp_unk, lo, 8);
        let v2 = xav_a64_sa_stk_read(sp_sa, sp_unk, al_wrap((lo + 8)), 8);
        let (a0, a1, ah) = xav_a64_fp_set(xav_i1(ins), v1, fp0, fp1, fph);
        let (n0, n1, nh) = xav_a64_fp_set(xav_i2(ins), v2, a0, a1, ah);
        (vec![q0, q1, q2, q3, q4, q5, n0, n1, nh, spm1, tcm1, tc1, sp1, su1, sr1, so1], st1, tr1)
    } else {
        let (fv, tr2) = {
    let __xar_case_k = op;
    if __xar_case_k == sym("fmov-dx") || __xar_case_k == sym("fmov-sx") || __xar_case_k == sym("scvtf-dx") {
        (xav_a64_p_get(xav_i2(ins), p0, p1, p2, p3, p4, p5), 0)
    } else if __xar_case_k == sym("v-dup-gpr") {
        (xav_a64_p_get(xav_i3(ins), p0, p1, p2, p3, p4, p5), 0)
    } else if __xar_case_k == sym("ldr-d") || __xar_case_k == sym("ldur-d") || __xar_case_k == sym("ldr-s") || __xar_case_k == sym("ldur-s") || __xar_case_k == sym("ldr-q") || __xar_case_k == sym("ldur-q") || __xar_case_k == sym("ldr-rd") || __xar_case_k == sym("ldr-rs") || __xar_case_k == sym("ldr-rq") || __xar_case_k == sym("ldp-d-off") || __xar_case_k == sym("ldp-q-off") {
        let b = nth((if (al_eq(op, sym("ldp-d-off")) || al_eq(op, sym("ldp-q-off"))) { 3 } else { 2 }), ins);
        let di = xav_a64_dyn_index(ins);
        let ro_f64 = xav_a64_ro_sa_load_ok_p(ins, sp_off);
        if (al_truthy(&(ro_f64)) && (di < 0)) {
            (0, 0)
        } else if (di >= 0) {
            let tc_p = (
                (b == 28) ||
                ((!((tcm & xav_a64_reg_bit(b, None)) == 0)) || (!((tcm & xav_a64_reg_bit(di, None)) == 0)))
            );
            ((if ((b == 31) ||
                    (!((spm & xav_a64_reg_bit(b, None)) == 0)) ||
                    (!((spm & xav_a64_reg_bit(di, None)) == 0))) {
                xav_a64_sa_stk_all(sp_sa, sp_unk)
            } else {
                0
            } | ((if al_truthy(&(tc_p)) { (512 | xav_a64_sa_tc_out(tc)) } else { 0 }) | ((if al_truthy(&(ro_f64)) { 0 } else { xav_a64_p_get(b, p0, p1, p2, p3, p4, p5) }) | xav_a64_p_get(di, p0, p1, p2, p3, p4, p5)))), (if al_truthy(&(tc_p)) { 4294967296 } else { 0 }))
        } else {
            xav_a64_sa_loadw(b, xav_a64_load_off(ins), w, p0, p1, p2, p3, p4, p5, spm, tcm, tc, sp_sa, sp_unk, sp_rel, sp_off, tc_probe)
        }
    } else {
        (xav_a64_fp_read_mask(xav_a64_fp_src_mask(ins), fp0, fp1, fph, 0), 0)
    }
};
        let (n0, n1, nh) = xav_a64_fp_set_mask(dm, fv, fp0, fp1, fph);
        (vec![q0, q1, q2, q3, q4, q5, n0, n1, nh, spm1, tcm1, tc1, sp1, su1, sr1, so1], st1, (tr1 | tr2))
    }
}

/// Read `(values prov tcrd)` of a `w`-byte load from `[b + off]`: preserves full 12-bit provenance and records any
/// unwritten TC slot read bit into `tcrd`.
// local
fn xav_a64_sa_loadw(b: i64, off: i64, w: i64, p0: i64, p1: i64, p2: i64, p3: i64, p4: i64, p5: i64, spm: i64, tcm: i64, tc: Val, sp_sa: Val, sp_unk: i64, sp_rel: i64, sp_off: Val, tc_probe: i64) -> (i64, i64) {
    if (b == 29) {
        (xav_a64_sa_stk_read(sp_sa, sp_unk, off, w), 0)
    } else if ((b == 31) && (sp_rel <= 0)) {
        (xav_a64_sa_stk_read(sp_sa, sp_unk, al_wrap((sp_rel + off)), w), 0)
    } else if ((!sp_off.is_none()) && sp_off.contains_key(b)) {
        (xav_a64_sa_stk_read(sp_sa, sp_unk, al_wrap((sp_off.get(b) + off)), w), 0)
    } else if ((b == 31) || ((b >= 0) && (b < 31) && (!((spm & xav_bit(b)) == 0)))) {
        (xav_a64_sa_stk_all(sp_sa, sp_unk), 0)
    } else if (b == 28) {
        xav_a64_sa_tc_read_info(tc, off, w, tc_probe)
    } else if ((b >= 0) && (b < 31) && (!((tcm & xav_bit(b)) == 0))) {
        ((512 | xav_a64_sa_tc_out(tc)), 4294967296)
    } else {
        (xav_a64_p_get(b, p0, p1, p2, p3, p4, p5), 0)
    }
}

/// Update unboxed `sp-rel` (`sp - x29`, `<= 0` known or `1` unknown) and `sp-off` across a 1-source GPR/SP arithmetic op.
// local
fn xav_a64_sa_step_sp_alu(op: Symbol, ins: Vec<Val>, d: i64, sr: i64, sp_rel: i64, sp_off: Val, fn_fl: i64) -> (i64, Val) {
    if ((d == 29) && al_eq(op, sym("mov-rr")) && (sr == 31)) {
        (0, sp_off)
    } else if ((d == 31) && al_eq(op, sym("mov-rr")) && (sr == 29)) {
        (0, sp_off)
    } else if ((d == 31) &&
        (al_eq(op, sym("add-i")) ||
            al_eq(op, sym("sub-i")) ||
            al_eq(op, sym("add-i12")) ||
            al_eq(op, sym("sub-i12"))) &&
        (sr == 31) &&
        (sp_rel <= 0)) {
        (al_wrap((sp_rel + (if al_eq(op, sym("add-i")) { xav_i3(ins) } else { (if al_eq(op, sym("sub-i")) { al_wrap((0 - xav_i3(ins))) } else { (if al_eq(op, sym("add-i12")) { al_wrap((4096 * xav_i3(ins))) } else { al_wrap((-4096 * xav_i3(ins))) }) }) }))), sp_off)
    } else if (d == 31) {
        (1, sp_off)
    } else if ((al_eq(op, sym("mov-rr")) ||
            al_eq(op, sym("add-i")) ||
            al_eq(op, sym("sub-i")) ||
            al_eq(op, sym("add-i12")) ||
            al_eq(op, sym("sub-i12"))) &&
        ((sr == 29) ||
            ((sr == 31) && (sp_rel <= 0)) ||
            ((!sp_off.is_none()) && sp_off.contains_key(sr)))) {
        let bo = (if (sr == 29) { 0 } else { (if (sr == 31) { sp_rel } else { sp_off.get(sr) }) });
        let dl = (if al_eq(op, sym("mov-rr")) { 0 } else { (if al_eq(op, sym("add-i")) { xav_i3(ins) } else { (if al_eq(op, sym("sub-i")) { al_wrap((0 - xav_i3(ins))) } else { (if al_eq(op, sym("add-i12")) { al_wrap((4096 * xav_i3(ins))) } else { al_wrap((-4096 * xav_i3(ins))) }) }) }) });
        let s0 = (if sp_off.is_none() { None } else { xav_a64_spoff_del(sp_off, d) });
        (sp_rel, map_put((if s0.is_none() { HashMap::new() } else { s0 }), d, al_wrap((bo + dl))))
    } else if (al_eq(op, sym("sub-i")) &&
        (d == 0) &&
        (xav_i3(ins) == 5) &&
        al_truthy(&(fixnump(sr))) &&
        (sr >= 0) &&
        (sr < 19) &&
        (!sp_off.is_none()) &&
        sp_off.contains_key(al_wrap((100 + sr)))) {
        let v = sp_off.get(al_wrap((100 + sr)));
        let s0 = xav_a64_spoff_del(sp_off, 0);
        (sp_rel, map_put((if s0.is_none() { HashMap::new() } else { s0 }), 201, v))
    } else if ((al_eq(op, sym("add-i")) || al_eq(op, sym("add-i12"))) &&
        al_truthy(&(fixnump(d))) &&
        (d >= 0) &&
        (d < 30) &&
        al_truthy(&(fixnump(sr))) &&
        (!sp_off.is_none()) &&
        (!(xav_a64_xstr_step_add(op, ins, al_map_get_or(sp_off, al_wrap((300 + sr)), 0)) == 0))) {
        let nm = xav_a64_xstr_step_add(op, ins, al_map_get_or(sp_off, al_wrap((300 + sr)), 0));
        let s0 = xav_a64_spoff_del(sp_off, d);
        (sp_rel, map_put((if s0.is_none() { HashMap::new() } else { s0 }), al_wrap((300 + d)), nm))
    } else if (al_eq(op, sym("mov-rr")) &&
        al_truthy(&(fixnump(d))) &&
        (d >= 0) &&
        (d < 30) &&
        al_truthy(&(fixnump(sr))) &&
        (!sp_off.is_none()) &&
        sp_off.contains_key(al_wrap((300 + sr)))) {
        let s0 = xav_a64_spoff_del(sp_off, d);
        (sp_rel, map_put((if s0.is_none() { HashMap::new() } else { s0 }), al_wrap((300 + d)), sp_off.get(al_wrap((300 + sr)))))
    } else if ((!((fn_fl & 2) == 0)) &&
        al_eq(op, sym("mov-rr")) &&
        (d >= 19) &&
        (d <= 25) &&
        al_truthy(&(fixnump(sr))) &&
        (sr >= 0) &&
        (sr < 19)) {
        let s0 = xav_a64_spoff_del(sp_off, d);
        (sp_rel, map_put((if s0.is_none() { HashMap::new() } else { s0 }), al_wrap((100 + sr)), d))
    } else if sp_off.is_none() {
        (sp_rel, None)
    } else {
        (sp_rel, xav_a64_spoff_del(sp_off, d))
    }
}

/// Pack `(z0, wr-reg, z11, ok-wr)` into high bits of `spm` (bit 31 = `x0 == 0`; bits 32..36 = callee-saved reg `19..25`
/// proven writable when `x0 != 0`; bit 37 = `x11 == 0`; bits 38..42 = callee-saved reg already proven writable on all
/// paths reaching here), keeping low 31 bits `spm[0..30]` unchanged.
// local
fn xav_a64_spm_pack(spm31: i64, z0: i64, wr: i64, z11: i64, okw: i64) -> i64 {
    ((spm31 & 2147483647) | ((if (z0 == 0) { 0 } else { 2147483648 }) | (al_wrap(((wr & 31) << 32)) | ((if (z11 == 0) { 0 } else { 137438953472 }) | al_wrap(((okw & 31) << 38))))))
}

/// Update `spm`'s high `(z0, wr, z11, okw)` metadata across a GPR write to register `d`: `(movz 0 0 0)` or `(mov-rr 0 11)`
/// with `z11=1` sets `z0=1`; `(movz 0 1 0)` sets `wr=okw`; `(movz 11 0 0)` sets `z11=1`; `(cset 0 "ne")` after
/// `(cmp-i 0 0)` and `(and-r 0 0 _)` preserve `wr`.
// local
fn xav_a64_spm_meta_step(op: Symbol, ins: Vec<Val>, imap: Vec<Val>, s: i64, i: i64, spm: i64, d: i64) -> i64 {
    let z0 = (if ((spm & 2147483648) == 0) { 0 } else { 1 });
    let wr = ((spm >> 32) & 31);
    let z11 = (if ((spm & 137438953472) == 0) { 0 } else { 1 });
    let okw = ((spm >> 38) & 31);
    let okw1 = (if (d == okw) { 31 } else { okw });
    let nt5 = (spm & 8796093022208);
    let nt5_1 = (spm & 17592186044416);
    if (d == 0) {
        let nt5b = if (al_eq(op, sym("movz")) &&
                (xav_i3(ins) == 0) &&
                al_truthy(&(fixnump(xav_i2(ins)))) &&
                (!((xav_i2(ins) & 7) == 5)) &&
                (!((xav_i2(ins) & 7) == 1))) {
            8796093022208
        } else {
            0
        };
        ((nt5b | nt5_1) | (if (al_eq(op, sym("movz")) && (xav_i2(ins) == 0) && (xav_i3(ins) == 0)) { xav_a64_spm_pack(spm, 1, 31, z11, okw1) } else { (if (al_eq(op, sym("movz")) && (xav_i2(ins) == 1) && (xav_i3(ins) == 0)) { xav_a64_spm_pack(spm, 0, okw1, z11, okw1) } else { (if (al_eq(op, sym("mov-rr")) && (xav_i2(ins) == 11) && (z11 == 1)) { xav_a64_spm_pack(spm, 1, 31, z11, okw1) } else { (if (al_eq(op, sym("mov-rr")) &&
            al_truthy(&(fixnump(xav_i2(ins)))) &&
            (xav_i2(ins) >= 0) &&
            (xav_i2(ins) < 30) &&
            (xav_a64_sa_find_k48(
                imap,
                al_wrap((i - 1)),
                (if (al_wrap((i - 20)) > 0) { al_wrap((i - 20)) } else { 0 }),
                xav_i2(ins)
            ) == 0)) { xav_a64_spm_pack(spm, 1, 31, z11, okw1) } else { (if (al_eq(op, sym("cset")) &&
            (xav_i2(ins) == "ne") &&
            (wr < 31) &&
            (i > s) &&
            al_truthy(&({
                let pv = al_at(imap, al_wrap((i - 1)));
                (al_eq(head(pv), sym("cmp-i")) && ((xav_i1(pv) == 0) && (xav_i2(pv) == 0)))
            }))) { xav_a64_spm_pack(spm, 0, wr, z11, okw1) } else { (if (al_eq(op, sym("and-r")) && (wr < 31) && ((xav_i2(ins) == 0) || (xav_i3(ins) == 0))) { xav_a64_spm_pack(spm, 0, wr, z11, okw1) } else { xav_a64_spm_pack(spm, 0, 31, z11, okw1) }) }) }) }) }) }))
    } else if (d == 1) {
        (spm & 17592186044415)
    } else if (d == 11) {
        ((nt5 | nt5_1) | xav_a64_spm_pack(spm, z0, (if (d == wr) { 31 } else { wr }), (if (al_eq(op, sym("movz")) && (xav_i2(ins) == 0) && (xav_i3(ins) == 0)) { 1 } else { 0 }), okw1))
    } else if ((d == wr) || (d == okw)) {
        ((nt5 | nt5_1) | xav_a64_spm_pack(spm, z0, (if (d == wr) { 31 } else { wr }), z11, okw1))
    } else {
        spm
    }
}

/// Resolve `(values wr-reg wr-slot)` for `(bl "rt_w1d_vec_writable")` at `imap[i]` following `(sub-i 0 r 5)`:
/// returns `wr-reg` in `19..25` directly or via `sp-off[100+r]` alias, and `wr-slot < 0` when `sp-off[100+r]` names a
/// spilled `x29` frame slot.
// local
fn xav_a64_sa_bl_wr_info(tgt: Val, imap: Vec<Val>, s: i64, i: i64, sp_off: Val) -> (i64, i64) {
    if ((tgt == "rt_w1d_vec_writable") && (i > s)) {
        let pv = al_at(imap, al_wrap((i - 1)));
        if (al_eq(head(pv), sym("sub-i")) &&
            (xav_i1(pv) == 0) &&
            (xav_i3(pv) == 5) &&
            al_truthy(&(fixnump(xav_i2(pv))))) {
            let r = xav_i2(pv);
            if ((r >= 19) && (r <= 25)) {
                (r, 0)
            } else if ((!sp_off.is_none()) && sp_off.contains_key(201)) {
                let v = sp_off.get(201);
                if (v < 0) {
                    (31, v)
                } else {
                    (v, 0)
                }
            } else if ((r >= 0) && (r < 19) && (!sp_off.is_none()) && sp_off.contains_key(al_wrap((100 + r)))) {
                let v = sp_off.get(al_wrap((100 + r)));
                if (v < 0) {
                    (31, v)
                } else {
                    (v, 0)
                }
            } else {
                (31, 0)
            }
        } else {
            (31, 0)
        }
    } else {
        (31, 0)
    }
}

/// Return callee-saved register `v` (19..25) when `bl "rt_w1d_vec_writable"` at `imap[i]` directly follows `(sub-i 0 v 5)`;
/// else `31` (none).
pub fn xav_a64_sa_bl_wr_reg(tgt: Val, imap: Vec<Val>, s: i64, i: i64) -> i64 {
    let (wr, _sl) = xav_a64_sa_bl_wr_info(tgt, imap, s, i, None);
    wr
}

/// Step a non-tail `bl` or `blr` call in `xav-a64-sa-blk-step`, returning `(values call-vec acc1)`.
// local
fn xav_a64_sa_step_call(fctx: Vec<Val>, op: Symbol, ins: Vec<Val>, s: i64, i: i64, p0: i64, p1: i64, fp0: i64, fp1: i64, fph: i64, spm: i64, tcm: i64, tc: Val, sp_sa: Val, sp_unk: i64, sp_off: Val, acc: Vec<Val>) -> (Vec<Val>, Vec<Val>) {
    let imap = al_at(fctx, 0);
    let is_bl = al_eq(op, sym("bl"));
    let tgt = (if al_truthy(&(is_bl)) { xav_i1(ins) } else { None });
    let (_u, sv, rt_pm) = if al_truthy(&(is_bl)) {
    xav_a64_sa_resolve_tgt(tgt, al_at(fctx, 2), al_at(fctx, 3), al_at(fctx, 5), al_at(fctx, 7), imap, i)
} else {
    {
        let ar = xav_a64_sa_ind_call_arity(
            imap,
            al_wrap((i - 1)),
            (if (al_wrap((i - 16)) > s) { al_wrap((i - 16)) } else { s })
        );
        let cs = xav_a64_sa_cstin_for(al_at(fctx, 5), al_at(fctx, 7), ar);
        (None, vec![
            al_at(fctx, 3),
            0,
            0,
            0,
            0,
            cs,
            -281474976710657,
            (if ((cs & 512) == 0) { 0 } else { 8589934591 })
        ], 0)
    }
};
    let st_p = if al_truthy(&(is_bl)) {
        ((tgt == "rt_call_clo") || ((tgt == "rt_b_funcall") || (tgt == "rt_b_apply")))
    } else {
        None
    };
    let (np0a, np1, nfp0, nfp1, nfph, ntc, nstin, ptcr) = xav_a64_sa_call_effect(
    sv,
    rt_pm,
    p0,
    p1,
    fp0,
    fp1,
    fph,
    tc,
    st_p,
    if al_truthy(&(st_p)) {
        xav_a64_sa_staged_prov(tgt, imap, s, i, (if sv.is_none() { 0 } else { (al_at(sv, 5) & 1023) }), sp_sa, sp_unk, sp_off)
    } else {
        0
    },
    al_at(fctx, 6)
);
    let np0 = if (al_truthy(&(is_bl)) &&
            ((tgt == "rt_b_at") || (tgt == "rt_b_vec_ref")) &&
            ((p0 & 1023) == 0) &&
            ((!((spm & 8796093022208) == 0)) || al_truthy(&(xav_a64_tcm_nt5_p(tcm, 0))))) {
        0
    } else {
        np0a
    };
    let (wr, wsl) = (if al_truthy(&(is_bl)) { xav_a64_sa_bl_wr_info(tgt, imap, s, i, sp_off) } else { (31, 0) });
    let acc0 = (if (nstin == 0) { acc } else { map_put(acc, 5, (al_at(acc, 5) | nstin)) });
    let acc1 = (if (ptcr == 0) { acc0 } else { map_put(acc0, 7, (al_at(acc0, 7) | ptcr)) });
    let nt5 = if (vecp(sv) &&
            ((al_at(sv, 0) & 2199023255552) == 0) &&
            al_truthy(&(xav_a64_sa_in_nt5_p((al_at(sv, 1) & 1023), p0, p1, fp0, fp1, fph, tc, tcm)))) {
        8796093022208
    } else {
        0
    };
    let nt5_1 = if (vecp(sv) &&
            ((al_at(sv, 0) & 4398046511104) == 0) &&
            al_truthy(&(xav_a64_sa_in_nt5_p(((al_at(sv, 1) >> 10) & 1023), p0, p1, fp0, fp1, fph, tc, tcm)))) {
        17592186044416
    } else {
        0
    };
    let spm1 = (xav_a64_spm_pack(((spm & 1073217536) | 536870912), 0, wr, 0, ((spm >> 38) & 31)) | (nt5 | nt5_1));
    let nhi = (((tcm >> 30) & 536346624) | ((if ((!(nt5 == 0)) || ((np0 & 2047) == 0)) { 1 } else { 0 }) | (if ((!(nt5_1 == 0)) || (((np0 >> 12) & 2047) == 0)) { 2 } else { 0 })));
    let tcm1 = ((((tcm & 1073741823) & 1073217536) | 268435456) | al_wrap((nhi << 30)));
    let so0 = (if sp_off.is_none() { None } else { xav_a64_spoff_del_mask(sp_off, 524287) });
    let so1 = if (wsl < 0) {
        map_put((if so0.is_none() { HashMap::new() } else { so0 }), 200, wsl)
    } else {
        so0
    };
    (vec![np0, np1, nfp0, nfp1, nfph, spm1, tcm1, ntc, so1], acc1)
}

/// Step a terminator branch (`b`, `bcond`, `cbz`, `cbnz`, `tbz`, `tbnz`, `br`) in `xav-a64-sa-blk-step`, folding
/// direct or indirect tail transfers into `acc` and returning `(values st-out acc1 dead-p)`.
// local
fn xav_a64_sa_step_branch(fctx: Vec<Val>, op: Symbol, ins: Vec<Val>, s: i64, i: i64, p0: i64, p1: i64, p2: i64, p3: i64, p4: i64, p5: i64, fp0: i64, fp1: i64, fph: i64, spm: i64, tcm: i64, tc: Val, sp_sa: Val, sp_unk: i64, sp_rel: i64, sp_off: Val, x0k: i64, acc: Vec<Val>) -> (Vec<Val>, Vec<Val>, bool) {
    let imap = al_at(fctx, 0);
    let st_out = vec![p0, p1, p2, p3, p4, p5, fp0, fp1, fph, spm, tcm, tc, sp_sa, sp_unk, sp_rel, sp_off, x0k];
    if al_eq(op, sym("br")) {
        if (al_truthy(&(xav_a64_match_jtbl_br_p(imap, i, xav_i1(ins)))) ||
            (xav_a64_catch_unwind_len(imap, s, al_wrap((i + 1))) > 0)) {
            (st_out, acc, true)
        } else {
            let ar = xav_a64_sa_ind_call_arity(
                imap,
                al_wrap((i - 1)),
                (if (al_wrap((i - 16)) > s) { al_wrap((i - 16)) } else { s })
            );
            let cs = xav_a64_sa_cstin_for(al_at(fctx, 5), al_at(fctx, 7), ar);
            let (np0, np1, nfp0, nfp1, nfph, ntc, nstin, ptcr) = xav_a64_sa_call_effect(
    vec![
        al_at(fctx, 3),
        0,
        0,
        0,
        0,
        cs,
        -281474976710657,
        (if ((cs & 512) == 0) { 0 } else { 8589934591 })
    ],
    0,
    p0,
    p1,
    fp0,
    fp1,
    fph,
    tc,
    None,
    0,
    al_at(fctx, 6)
);
            let acc0 = (if (nstin == 0) { acc } else { map_put(acc, 5, (al_at(acc, 5) | nstin)) });
            let acc0b = (if (ptcr == 0) { acc0 } else { map_put(acc0, 7, (al_at(acc0, 7) | ptcr)) });
            let nt5 = (((al_at(fctx, 3) & 2199023255552) == 0) && ((np0 & 1023) == 0));
            let nt5_1 = (((al_at(fctx, 3) & 4398046511104) == 0) && (((np0 >> 12) & 1023) == 0));
            let acc1 = xav_a64_sa_acc_ret(
                np0,
                np1,
                nfp0,
                nfp1,
                nfph,
                ntc,
                -281474976710657,
                nt5,
                nt5_1,
                al_at(fctx, 4),
                acc0b
            );
            (st_out, acc1, true)
        }
    } else {
        let tgt = {
            let __xar_case_k = op;
            if __xar_case_k == sym("b") {
                xav_i1(ins)
            } else if __xar_case_k == sym("tbz") || __xar_case_k == sym("tbnz") {
                xav_i3(ins)
            } else {
                xav_i2(ins)
            }
        };
        if (stringp(tgt) &&
            (!(al_at(fctx, 1)).contains_key(xav_lbl_key(tgt))) &&
            (!al_truthy(&(xav_a64_trap_lbl_p(tgt))))) {
            let (_u, sv, rt_pm) = xav_a64_sa_resolve_tgt(tgt, al_at(fctx, 2), al_at(fctx, 3), al_at(fctx, 5), al_at(fctx, 7), imap, i);
            let st_p = ((tgt == "rt_call_clo") || ((tgt == "rt_b_funcall") || (tgt == "rt_b_apply")));
            let (np0, np1, nfp0, nfp1, nfph, ntc, nstin, ptcr) = xav_a64_sa_call_effect(
    sv,
    rt_pm,
    p0,
    p1,
    fp0,
    fp1,
    fph,
    tc,
    st_p,
    if al_truthy(&(st_p)) {
        xav_a64_sa_staged_prov(tgt, imap, s, i, (if sv.is_none() { 0 } else { (al_at(sv, 5) & 1023) }), sp_sa, sp_unk, sp_off)
    } else {
        0
    },
    al_at(fctx, 6)
);
            let acc0 = (if (nstin == 0) { acc } else { map_put(acc, 5, (al_at(acc, 5) | nstin)) });
            let acc0b = (if (ptcr == 0) { acc0 } else { map_put(acc0, 7, (al_at(acc0, 7) | ptcr)) });
            let tk = (if (vecp(sv) && (sv.len() >= 7)) { al_at(sv, 6) } else { -281474976710657 });
            let nt5 = if vecp(sv) {
                if ((al_at(sv, 0) & 2199023255552) == 0) {
                    xav_a64_sa_in_nt5_p((al_at(sv, 1) & 1023), p0, p1, fp0, fp1, fph, tc, tcm)
                } else {
                    None
                }
            } else {
                None
            };
            let nt5_1 = if vecp(sv) {
                if ((al_at(sv, 0) & 4398046511104) == 0) {
                    xav_a64_sa_in_nt5_p(((al_at(sv, 1) >> 10) & 1023), p0, p1, fp0, fp1, fph, tc, tcm)
                } else {
                    None
                }
            } else {
                None
            };
            let acc1 = xav_a64_sa_acc_ret(np0, np1, nfp0, nfp1, nfph, ntc, tk, nt5, nt5_1, al_at(fctx, 4), acc0b);
            (st_out, acc1, al_eq(op, sym("b")))
        } else {
            (st_out, acc, if al_eq(op, sym("b")) {
                (if stringp(tgt) { xav_a64_trap_lbl_p(tgt) } else { None })
            } else {
                None
            })
        }
    }
}

/// Step `(spm, sp-off, tcm)` across `(adr-lbl d lbl)` or `(adr-lbl-add d lbl add)` in `xav-a64-sa-blk-step`.
// local
fn xav_a64_sa_step_adr(op: Symbol, ins: Vec<Val>, imap: Vec<Val>, s: i64, i: i64, spm: i64, sp_off: Val, tcm: i64, xlens: XaiStrIntMap, fn_fl: i64) -> (i64, Val, i64) {
    let d = xav_i1(ins);
    let spm0 = if ((!((fn_fl & 2) == 0)) || (d == 0) || (d == 1) || (d == 11)) {
        xav_a64_spm_meta_step(op, ins, imap, s, i, spm, d)
    } else {
        spm
    };
    let nt_ok = (al_eq(op, sym("adr-lbl")) || ((!((xav_i3(ins) & 7) == 5)) && (!((xav_i3(ins) & 7) == 1))));
    let spm1 = (if (d == 0) { (if al_truthy(&(nt_ok)) { (spm0 | 8796093022208) } else { (spm0 & 26388279066623) }) } else { (if (d == 1) { (if al_truthy(&(nt_ok)) { (spm0 | 17592186044416) } else { (spm0 & 17592186044415) }) } else { spm0 }) });
    let so0 = (if sp_off.is_none() { None } else { xav_a64_spoff_del(sp_off, d) });
    let so1 = (if (al_eq(op, sym("adr-lbl-add")) &&
        al_truthy(&(fixnump(d))) &&
        (d >= 0) &&
        (d < 30) &&
        (xav_i3(ins) == 2) &&
        stringp(xav_i2(ins)) &&
        al_truthy(&(xav_amir_user_ns_p(xav_i2(ins), "xstr_")))) { {
        let bl = al_map_get_or(xlens, xav_i2(ins), -1);
        if ((bl > 0) && (bl <= 16777215)) {
            map_put((if so0.is_none() { HashMap::new() } else { so0 }), al_wrap((300 + d)), al_wrap((-281474976720000 - bl)))
        } else {
            so0
        }
    } } else { (if (al_eq(op, sym("adr-lbl")) &&
        al_truthy(&(fixnump(d))) &&
        (d >= 0) &&
        (d < 30) &&
        stringp(xav_i2(ins)) &&
        al_truthy(&(xav_amir_user_ns_p(xav_i2(ins), "xba_dfk_")))) { map_put((if so0.is_none() { HashMap::new() } else { so0 }), al_wrap((300 + d)), -281474976710667) } else { so0 }) });
    let tcm1 = (if al_truthy(&(fixnump(d))) { xav_a64_tcm_set_nt5(tcm, d, nt_ok) } else { tcm });
    (spm1, so1, tcm1)
}

/// Step one 2-source GPR ALU / `csel` instruction in `xav-a64-sa-blk-step`, returning `(values v spm1 tcm1 so1 xk1)`.
// local
fn xav_a64_sa_step_alu2(op: Val, ins: Vec<Val>, imap: Vec<Val>, s: i64, i: i64, d: i64, p0: i64, p1: i64, p2: i64, p3: i64, p4: i64, p5: i64, spm: i64, tcm: i64, sp_off: Val, x0k: i64, has_wr: bool) -> (i64, i64, i64, Val, i64) {
    let s1 = xav_i2(ins);
    let s2 = xav_i3(ins);
    let db = xav_bit(d);
    let k = (db ^ 2147483647);
    let bm = ((if (al_truthy(&(fixnump(s1))) && (s1 >= 0) && (s1 < 31)) { xav_bit(s1) } else { 0 }) | (if (al_truthy(&(fixnump(s2))) && (s2 >= 0) && (s2 < 31)) { xav_bit(s2) } else { 0 }));
    let v = (xav_a64_p_get(s1, p0, p1, p2, p3, p4, p5) | xav_a64_p_get(s2, p0, p1, p2, p3, p4, p5));
    let ns0 = ((spm & (k | 35182224605184)) | 536870912);
    let ns1 = (if ((!((spm & bm) == 0)) || (s1 == 31) || (s2 == 31)) { (ns0 | db) } else { ns0 });
    let ns = if (al_truthy(&(has_wr)) || (d == 0) || (d == 1) || (d == 11)) {
        xav_a64_spm_meta_step(op, ins, imap, s, i, ns1, d)
    } else {
        ns1
    };
    let nt0 = (((tcm & 1073741823) & k) | (268435456 | (tcm & 576460751229681664)));
    let tcm1 = xav_a64_sa_csel_tcm(
        op,
        d,
        s1,
        s2,
        p0,
        p1,
        p2,
        p3,
        p4,
        p5,
        (if (!(((tcm & 1073741823) & bm) == 0)) { (nt0 | db) } else { nt0 })
    );
    (v, ns, tcm1, (if sp_off.is_none() { None } else { xav_a64_spoff_del(sp_off, d) }), (if (d == 0) { -281474976710657 } else { x0k }))
}

/// Compute `x0k` after a 1-source ALU op writing `d` from `sr` (propagating `sp-off[390]` on `mov-rr 0 1` across blocks).
// local
fn xav_a64_sa_alu1_x0k(op: Symbol, d: i64, sr: Val, imap: Vec<Val>, i: i64, sp_off: Val, x0k: i64) -> i64 {
    if (!(d == 0)) {
        x0k
    } else if (al_eq(op, sym("mov-rr")) && (sr == 1) && (!sp_off.is_none()) && sp_off.contains_key(390)) {
        sp_off.get(390)
    } else if (al_eq(op, sym("mov-rr")) && al_truthy(&(fixnump(sr))) && (sr >= 0) && (sr < 30)) {
        xav_a64_sa_find_k48(
            imap,
            al_wrap((i - 1)),
            (if (al_wrap((i - 12)) > 0) { al_wrap((i - 12)) } else { 0 }),
            sr
        )
    } else {
        -281474976710657
    }
}

/// Resolve `x1` error-discriminant `x0` constant at `ret`: direct `x0k`, else `sp-off[391]` when `(391, 392, 393=0)` covers `x1`.
// local
fn xav_a64_sa_ret_errk(x0k: i64, sp_off: Val) -> i64 {
    if al_truthy(&(xav_a64_k48_p(x0k))) {
        x0k
    } else if ((!sp_off.is_none()) &&
        sp_off.contains_key(391) &&
        sp_off.contains_key(392) &&
        (al_map_get_or(sp_off, 393, 1) == 0) &&
        (!((sp_off.get(392) & 2) == 0))) {
        sp_off.get(391)
    } else {
        x0k
    }
}

/// Step provenance state across block `imap[i..e)` (where `fctx` is `(vec imap l2b sums clo-gen ret-m clo-stin tc-probe clo-astin)`),
/// accumulating return, downward-store, TC-read, and `x0`-discriminant summary into 8-vec `acc`.
// local
fn xav_a64_sa_blk_step(fctx: Vec<Val>, s: i64, i: i64, e: i64, p0: i64, p1: i64, p2: i64, p3: i64, p4: i64, p5: i64, fp0: i64, fp1: i64, fph: i64, spm: i64, tcm: i64, tc: Val, sp_sa: Val, sp_unk: i64, sp_rel: i64, sp_off: Val, x0k: i64, acc: Vec<Val>) -> (Vec<Val>, Vec<Val>, bool) {
    if (i >= e) {
        (vec![p0, p1, p2, p3, p4, p5, fp0, fp1, fph, spm, tcm, tc, sp_sa, sp_unk, sp_rel, sp_off, x0k], acc, None)
    } else {
        let imap = al_at(fctx, 0);
        let ins = al_at(imap, i);
        let op = head(ins);
        let fn_fl = al_at(fctx, 9);
        let is_ro = (!((fn_fl & 1) == 0));
        let has_wr = (!((fn_fl & 2) == 0));
        let __xar_case_k = op;
        if __xar_case_k == sym("lbl") || __xar_case_k == sym("cmp-i") || __xar_case_k == sym("cmp-r") || __xar_case_k == sym("tst-bm") || __xar_case_k == sym("cmp-sp") || __xar_case_k == sym("ccmp-i") || __xar_case_k == sym("nop") || __xar_case_k == sym("align32") || __xar_case_k == sym("fcmp-d") || __xar_case_k == sym("fcmp-s") || __xar_case_k == sym("cmn-i") || __xar_case_k == sym("cmn-r") || __xar_case_k == sym("tst-r") || __xar_case_k == sym("cmp-r-lsl") {
            xav_a64_sa_blk_step(fctx, s, al_wrap((i + 1)), e, p0, p1, p2, p3, p4, p5, fp0, fp1, fph, spm, tcm, tc, sp_sa, sp_unk, sp_rel, sp_off, x0k, acc)
        } else if __xar_case_k == sym("mov-rr") || __xar_case_k == sym("add-i") || __xar_case_k == sym("sub-i") || __xar_case_k == sym("and-bm") || __xar_case_k == sym("ubfm") || __xar_case_k == sym("sbfm") || __xar_case_k == sym("add-i12") || __xar_case_k == sym("sub-i12") || __xar_case_k == sym("adds-i") || __xar_case_k == sym("subs-i") || __xar_case_k == sym("orr-bm") || __xar_case_k == sym("eor-bm") || __xar_case_k == sym("neg-r") || __xar_case_k == sym("mvn-r") {
            let d = xav_i1(ins);
            let sr = xav_i2(ins);
            let (sr1, so1a) = xav_a64_sa_step_sp_alu(op, ins, d, sr, sp_rel, sp_off, fn_fl);
            let so1b = if (al_eq(op, sym("mov-rr")) && (d == 1)) {
                xav_a64_sa_alu1_spoff(op, imap, i, d, sr, so1a)
            } else {
                so1a
            };
            let so1 = if al_truthy(&(is_ro)) {
                xav_a64_sa_step_ro_ubnd(op, ins, imap, i, sp_off, so1b)
            } else {
                so1b
            };
            if (al_truthy(&(fixnump(d))) && (d >= 0) && (d < 30)) {
                let db = xav_bit(d);
                let k = (db ^ 2147483647);
                let sb = (if (al_truthy(&(fixnump(sr))) && (sr >= 0) && (sr < 31)) { xav_bit(sr) } else { 0 });
                let v = if (al_eq(op, sym("and-bm")) &&
                        (xav_i4(ins) <= 7) &&
                        (al_wrap((xav_i4(ins) + (al_wrap((64 - xav_i3(ins))) & 63))) < 12)) {
                    0
                } else {
                    xav_a64_p_get(sr, p0, p1, p2, p3, p4, p5)
                };
                let is_bm = (al_eq(op, sym("and-bm")) || (al_eq(op, sym("ubfm")) || al_eq(op, sym("sbfm"))));
                let ns0 = ((spm & (k | 35182224605184)) | 536870912);
                let ns1 = if ((!((spm & sb) == 0)) || ((sr == 31) && (!al_truthy(&(is_bm))))) {
                    (ns0 | db)
                } else {
                    ns0
                };
                let ns = if (al_truthy(&(has_wr)) || (d == 0) || (d == 1) || (d == 11)) {
                    xav_a64_spm_meta_step(op, ins, imap, s, i, ns1, d)
                } else {
                    ns1
                };
                let nt = if ((v == 0) &&
                        (((tcm & 1073741823) & (db | sb)) == 0) &&
                        ((d >= 29) || (!(((tcm >> 30) & db) == 0)))) {
                    tcm
                } else {
                    xav_a64_sa_alu1_tcm(op, ins, d, sr, v, is_bm, tcm)
                };
                let xk1 = xav_a64_sa_alu1_x0k(op, d, sr, imap, i, sp_off, x0k);
                if (v == xav_a64_p_get(d, p0, p1, p2, p3, p4, p5)) {
                    xav_a64_sa_blk_step(fctx, s, al_wrap((i + 1)), e, p0, p1, p2, p3, p4, p5, fp0, fp1, fph, ns, nt, tc, sp_sa, sp_unk, sr1, so1, xk1, acc)
                } else {
                    let (q0, q1, q2, q3, q4, q5) = xav_a64_p_set(d, v, p0, p1, p2, p3, p4, p5);
                    xav_a64_sa_blk_step(fctx, s, al_wrap((i + 1)), e, q0, q1, q2, q3, q4, q5, fp0, fp1, fph, ns, nt, tc, sp_sa, sp_unk, sr1, so1, xk1, acc)
                }
            } else {
                xav_a64_sa_blk_step(fctx, s, al_wrap((i + 1)), e, p0, p1, p2, p3, p4, p5, fp0, fp1, fph, spm, tcm, tc, sp_sa, sp_unk, sr1, so1, x0k, acc)
            }
        } else if __xar_case_k == sym("ldur-x") || __xar_case_k == sym("ldr-x") || __xar_case_k == sym("ldr-w") || __xar_case_k == sym("ldur-w") || __xar_case_k == sym("ldr-b") || __xar_case_k == sym("ldur-b") || __xar_case_k == sym("ldr-h") || __xar_case_k == sym("ldur-h") || __xar_case_k == sym("ldrsw-x") || __xar_case_k == sym("ldursw-x") {
            let d = xav_i1(ins);
            if (al_truthy(&(fixnump(d))) && (d >= 0) && (d < 30)) {
                let k = (xav_bit(d) ^ 2147483647);
                let w = (if (al_eq(op, sym("ldur-x")) || al_eq(op, sym("ldr-x"))) { 8 } else { xav_a64_load_width(op) });
                let off = if (al_eq(op, sym("ldur-x")) || al_eq(op, sym("ldr-x"))) {
                    xav_i3(ins)
                } else {
                    xav_a64_load_off(ins)
                };
                let ns0 = ((spm & (k | 35182224605184)) | 536870912);
                let spm1a = if (al_truthy(&(has_wr)) || (d == 0) || (d == 1) || (d == 11)) {
                    xav_a64_spm_meta_step(op, ins, imap, s, i, ns0, d)
                } else {
                    ns0
                };
                let tcm1a = (((tcm & 1073741823) & k) | (268435456 | (tcm & 576460751229681664)));
                let xk1 = (if (d == 0) { -281474976710657 } else { x0k });
                let (so1a, spm1, tcm1) = xav_a64_sa_ld_spoff(op, ins, d, off, sp_off, spm1a, tcm1a, has_wr);
                let so1 = if al_truthy(&(is_ro)) {
                    xav_a64_sa_step_ro_ubnd(op, ins, imap, i, sp_off, so1a)
                } else {
                    so1a
                };
                let (v, tr) = xav_a64_sa_loadw(xav_i2(ins), off, w, p0, p1, p2, p3, p4, p5, spm, tcm, tc, sp_sa, sp_unk, sp_rel, sp_off, al_at(fctx, 6));
                let acc1 = (if (tr == 0) { acc } else { map_put(acc, 7, (al_at(acc, 7) | tr)) });
                if (v == xav_a64_p_get(d, p0, p1, p2, p3, p4, p5)) {
                    xav_a64_sa_blk_step(fctx, s, al_wrap((i + 1)), e, p0, p1, p2, p3, p4, p5, fp0, fp1, fph, spm1, tcm1, tc, sp_sa, sp_unk, sp_rel, so1, xk1, acc1)
                } else {
                    let (q0, q1, q2, q3, q4, q5) = xav_a64_p_set(d, v, p0, p1, p2, p3, p4, p5);
                    xav_a64_sa_blk_step(fctx, s, al_wrap((i + 1)), e, q0, q1, q2, q3, q4, q5, fp0, fp1, fph, spm1, tcm1, tc, sp_sa, sp_unk, sp_rel, so1, xk1, acc1)
                }
            } else {
                xav_a64_sa_blk_step(fctx, s, al_wrap((i + 1)), e, p0, p1, p2, p3, p4, p5, fp0, fp1, fph, spm, tcm, tc, sp_sa, sp_unk, sp_rel, sp_off, x0k, acc)
            }
        } else if __xar_case_k == sym("stur-x") || __xar_case_k == sym("str-x") || __xar_case_k == sym("stp-off") || __xar_case_k == sym("str-d") || __xar_case_k == sym("stur-d") || __xar_case_k == sym("stp-d-off") || __xar_case_k == sym("str-w") || __xar_case_k == sym("stur-w") || __xar_case_k == sym("str-b") || __xar_case_k == sym("stur-b") || __xar_case_k == sym("str-h") || __xar_case_k == sym("stur-h") || __xar_case_k == sym("str-s") || __xar_case_k == sym("stur-s") || __xar_case_k == sym("str-q") || __xar_case_k == sym("stur-q") || __xar_case_k == sym("stp-q-off") || __xar_case_k == sym("str-rx") || __xar_case_k == sym("str-rb") || __xar_case_k == sym("str-rw") || __xar_case_k == sym("str-rd") || __xar_case_k == sym("str-rh") {
            let (sp1, su1, tc1, st1) = xav_a64_sa_step_store(ins, p0, p1, p2, p3, p4, p5, fp0, fp1, fph, spm, tcm, tc, sp_sa, sp_unk, sp_rel, sp_off);
            let st_m = ((st1 & 1023) | (if ((st1 & 2048) == 0) { 0 } else { 512 }));
            let acc0 = (if (st_m == 0) { acc } else { map_put(acc, 5, (al_at(acc, 5) | st_m)) });
            let acc1 = (if ((st1 & 2048) == 0) { acc0 } else { map_put(acc0, 7, (al_at(acc0, 7) | 4294967296)) });
            let so1 = xav_a64_sa_spoff_store(op, ins, sp_rel, sp_off, spm, tcm, p0, p1, p2, p3, p4, p5);
            xav_a64_sa_blk_step(fctx, s, al_wrap((i + 1)), e, p0, p1, p2, p3, p4, p5, fp0, fp1, fph, spm, tcm, tc1, sp1, su1, sp_rel, so1, x0k, acc1)
        } else if __xar_case_k == sym("bcond") || __xar_case_k == sym("b") || __xar_case_k == sym("cbz") || __xar_case_k == sym("cbnz") || __xar_case_k == sym("tbz") || __xar_case_k == sym("tbnz") || __xar_case_k == sym("br") {
            xav_a64_sa_step_branch(fctx, op, ins, s, i, p0, p1, p2, p3, p4, p5, fp0, fp1, fph, spm, tcm, tc, sp_sa, sp_unk, sp_rel, sp_off, x0k, acc)
        } else if __xar_case_k == sym("movz") || __xar_case_k == sym("movn") || __xar_case_k == sym("cset") {
            let d = xav_i1(ins);
            if (al_truthy(&(fixnump(d))) && (d >= 0) && (d < 30)) {
                let k = (xav_bit(d) ^ 2147483647);
                let so0 = (if sp_off.is_none() { None } else { xav_a64_spoff_del(sp_off, d) });
                let so1a = if ((d == 1) && al_eq(op, sym("movz")) && (xav_i3(ins) <= 2) && (xav_i2(ins) >= 256)) {
                    map_put((if so0.is_none() { HashMap::new() } else { so0 }), 390, al_wrap((xav_i2(ins) << (al_wrap((xav_i3(ins) * 16)) & 63))))
                } else {
                    so0
                };
                let so1 = if al_truthy(&(is_ro)) {
                    xav_a64_sa_step_ro_ubnd(op, ins, imap, i, sp_off, so1a)
                } else {
                    so1a
                };
                let ns0 = ((spm & (k | 35182224605184)) | 536870912);
                let spm1 = if (al_truthy(&(has_wr)) || (d == 0) || (d == 1) || (d == 11)) {
                    xav_a64_spm_meta_step(op, ins, imap, s, i, ns0, d)
                } else {
                    ns0
                };
                let tcm1 = if ((((tcm & 1073741823) & xav_bit(d)) == 0) &&
                        ((d >= 29) || (!(((tcm >> 30) & xav_bit(d)) == 0)))) {
                    tcm
                } else {
                    xav_a64_tcm_set_nt5((((tcm & 1073741823) & k) | (268435456 | (tcm & 576460751229681664))), d, true)
                };
                let xk1 = (if (d == 0) { xav_a64_sa_step_x0k(op, ins, x0k) } else { x0k });
                if (xav_a64_p_get(d, p0, p1, p2, p3, p4, p5) == 0) {
                    xav_a64_sa_blk_step(fctx, s, al_wrap((i + 1)), e, p0, p1, p2, p3, p4, p5, fp0, fp1, fph, spm1, tcm1, tc, sp_sa, sp_unk, sp_rel, so1, xk1, acc)
                } else {
                    let (q0, q1, q2, q3, q4, q5) = xav_a64_p_set(d, 0, p0, p1, p2, p3, p4, p5);
                    xav_a64_sa_blk_step(fctx, s, al_wrap((i + 1)), e, q0, q1, q2, q3, q4, q5, fp0, fp1, fph, spm1, tcm1, tc, sp_sa, sp_unk, sp_rel, so1, xk1, acc)
                }
            } else {
                xav_a64_sa_blk_step(fctx, s, al_wrap((i + 1)), e, p0, p1, p2, p3, p4, p5, fp0, fp1, fph, spm, tcm, tc, sp_sa, sp_unk, sp_rel, sp_off, x0k, acc)
            }
        } else if __xar_case_k == sym("bl") || __xar_case_k == sym("blr") {
            if (al_eq(op, sym("bl")) && stringp(xav_i1(ins)) && al_truthy(&(xav_a64_trap_lbl_p(xav_i1(ins))))) {
                (vec![p0, p1, p2, p3, p4, p5, fp0, fp1, fph, spm, tcm, tc, sp_sa, sp_unk, sp_rel, sp_off, x0k], acc, true)
            } else {
                let (cv, acc1) = xav_a64_sa_step_call(fctx, op, ins, s, i, p0, p1, fp0, fp1, fph, spm, tcm, tc, sp_sa, sp_unk, sp_off, acc);
                xav_a64_sa_blk_step(fctx, s, al_wrap((i + 1)), e, al_at(cv, 0), al_at(cv, 1), 0, (p3 & 1152640029630136320), p4, p5, al_at(cv, 2), al_at(cv, 3), al_at(cv, 4), al_at(cv, 5), al_at(cv, 6), al_at(cv, 7), sp_sa, sp_unk, sp_rel, al_at(cv, 8), -281474976710657, acc1)
            }
        } else if __xar_case_k == sym("ldp-off") || __xar_case_k == sym("ldp-post") {
            let r1 = xav_i1(ins);
            let r2 = xav_i2(ins);
            let b = xav_i3(ins);
            let off = (if al_eq(op, sym("ldp-off")) { al_wrap((8 * xav_i4(ins))) } else { 0 });
            let k = ((xav_a64_reg_bit(r1, None) | xav_a64_reg_bit(r2, None)) ^ 2147483647);
            let sr1 = if (al_eq(op, sym("ldp-post")) && (b == 31) && (sp_rel <= 0)) {
                al_wrap((sp_rel + al_wrap((8 * xav_i4(ins)))))
            } else {
                sp_rel
            };
            let so1 = xav_a64_sa_ldp_spoff(
                op,
                ins,
                (if sp_off.is_none() { None } else { xav_a64_spoff_del(xav_a64_spoff_del(sp_off, r1), r2) }),
                sp_off
            );
            let tcm1 = xav_a64_sa_ldp_tcm(
                op,
                r1,
                r2,
                b,
                off,
                sp_off,
                (((tcm & 1073741823) & k) | (268435456 | (tcm & 576460751229681664)))
            );
            let ns0 = ((spm & (k | 35182224605184)) | 536870912);
            let spm1 = if (al_truthy(&(has_wr)) ||
                    (r1 == 0) ||
                    (r2 == 0) ||
                    (r1 == 1) ||
                    (r2 == 1) ||
                    (r1 == 11) ||
                    (r2 == 11)) {
                xav_a64_spm_meta_step(op, ins, imap, s, i, xav_a64_spm_meta_step(op, ins, imap, s, i, ns0, r1), r2)
            } else {
                ns0
            };
            let xk1 = (if ((r1 == 0) || (r2 == 0)) { -281474976710657 } else { x0k });
            let (v1, tr1) = xav_a64_sa_loadw(b, off, 8, p0, p1, p2, p3, p4, p5, spm, tcm, tc, sp_sa, sp_unk, sp_rel, sp_off, al_at(fctx, 6));
            let (v2, tr2) = xav_a64_sa_loadw(b, al_wrap((off + 8)), 8, p0, p1, p2, p3, p4, p5, spm, tcm, tc, sp_sa, sp_unk, sp_rel, sp_off, al_at(fctx, 6));
            let acc1 = (if ((tr1 | tr2) == 0) { acc } else { map_put(acc, 7, (al_at(acc, 7) | (tr1 | tr2))) });
            let (a0, a1, a2, a3, a4, a5) = xav_a64_p_set(r1, v1, p0, p1, p2, p3, p4, p5);
            let (q0, q1, q2, q3, q4, q5) = xav_a64_p_set(r2, v2, a0, a1, a2, a3, a4, a5);
            xav_a64_sa_blk_step(fctx, s, al_wrap((i + 1)), e, q0, q1, q2, q3, q4, q5, fp0, fp1, fph, spm1, tcm1, tc, sp_sa, sp_unk, sr1, so1, xk1, acc1)
        } else if __xar_case_k == sym("add-r") || __xar_case_k == sym("sub-r") || __xar_case_k == sym("adds-r") || __xar_case_k == sym("subs-r") || __xar_case_k == sym("orr-r") || __xar_case_k == sym("eor-r") || __xar_case_k == sym("and-r") || __xar_case_k == sym("bic-r") || __xar_case_k == sym("mul") || __xar_case_k == sym("sdiv") || __xar_case_k == sym("udiv") || __xar_case_k == sym("lsl-r") || __xar_case_k == sym("lsr-r") || __xar_case_k == sym("asr-r") || __xar_case_k == sym("add-r-lsl") || __xar_case_k == sym("add-r-lsr") || __xar_case_k == sym("add-r-asr") || __xar_case_k == sym("sub-r-lsl") || __xar_case_k == sym("orr-r-lsl") || __xar_case_k == sym("add-ext") || __xar_case_k == sym("sub-ext") || __xar_case_k == sym("csel") {
            let d = xav_i1(ins);
            if (al_truthy(&(fixnump(d))) && (d >= 0) && (d < 30)) {
                let (v, ns, tcm1, so1, xk1) = xav_a64_sa_step_alu2(op, ins, imap, s, i, d, p0, p1, p2, p3, p4, p5, spm, tcm, sp_off, x0k, has_wr);
                if (v == xav_a64_p_get(d, p0, p1, p2, p3, p4, p5)) {
                    xav_a64_sa_blk_step(fctx, s, al_wrap((i + 1)), e, p0, p1, p2, p3, p4, p5, fp0, fp1, fph, ns, tcm1, tc, sp_sa, sp_unk, sp_rel, so1, xk1, acc)
                } else {
                    let (q0, q1, q2, q3, q4, q5) = xav_a64_p_set(d, v, p0, p1, p2, p3, p4, p5);
                    xav_a64_sa_blk_step(fctx, s, al_wrap((i + 1)), e, q0, q1, q2, q3, q4, q5, fp0, fp1, fph, ns, tcm1, tc, sp_sa, sp_unk, sp_rel, so1, xk1, acc)
                }
            } else {
                xav_a64_sa_blk_step(fctx, s, al_wrap((i + 1)), e, p0, p1, p2, p3, p4, p5, fp0, fp1, fph, spm, tcm, tc, sp_sa, sp_unk, sp_rel, sp_off, x0k, acc)
            }
        } else if __xar_case_k == sym("ret") {
            (vec![p0, p1, p2, p3, p4, p5, fp0, fp1, fph, spm, tcm, tc, sp_sa, sp_unk, sp_rel, sp_off, x0k], xav_a64_sa_acc_ret(
                p0,
                p1,
                fp0,
                fp1,
                fph,
                tc,
                xav_a64_sa_ret_errk(x0k, sp_off),
                (if (!((spm & 8796093022208) == 0)) { true } else { xav_a64_tcm_nt5_p(tcm, 0) }),
                (if (!((spm & 17592186044416) == 0)) { true } else { xav_a64_tcm_nt5_p(tcm, 1) }),
                al_at(fctx, 4),
                acc
            ), true)
        } else if __xar_case_k == sym("brk") {
            (vec![p0, p1, p2, p3, p4, p5, fp0, fp1, fph, spm, tcm, tc, sp_sa, sp_unk, sp_rel, sp_off, x0k], acc, true)
        } else if __xar_case_k == sym("adr-lbl") || __xar_case_k == sym("adr-lbl-add") {
            let d = xav_i1(ins);
            let (spm1, so1, tcm1) = xav_a64_sa_step_adr(op, ins, imap, s, i, spm, sp_off, tcm, al_at(fctx, 8), fn_fl);
            let (q0, q1, q2, q3, q4, q5) = xav_a64_p_set(d, 1024, p0, p1, p2, p3, p4, p5);
            xav_a64_sa_blk_step(fctx, s, al_wrap((i + 1)), e, q0, q1, q2, q3, q4, q5, fp0, fp1, fph, spm1, tcm1, tc, sp_sa, sp_unk, sp_rel, so1, (if (d == 0) { -281474976710657 } else { x0k }), acc)
        } else if __xar_case_k == sym("movk") {
            let d = xav_i1(ins);
            xav_a64_sa_blk_step(fctx, s, al_wrap((i + 1)), e, p0, p1, p2, p3, p4, p5, fp0, fp1, fph, if (al_truthy(&(fixnump(d))) && (al_truthy(&(has_wr)) || (d == 0) || (d == 1) || (d == 11))) {
                xav_a64_spm_meta_step(op, ins, imap, s, i, spm, d)
            } else {
                spm
            }, if (al_truthy(&(fixnump(d))) && (xav_i3(ins) == 0)) {
                xav_a64_tcm_set_nt5(tcm, d, None)
            } else {
                tcm
            }, tc, sp_sa, sp_unk, sp_rel, xav_a64_sa_movk_spoff(ins, d, sp_off), xav_a64_sa_step_x0k(op, ins, x0k), acc)
        } else {
            let (nv, st1, tr1) = xav_a64_sa_step_generic(ins, p0, p1, p2, p3, p4, p5, fp0, fp1, fph, spm, tcm, tc, sp_sa, sp_unk, sp_rel, sp_off, al_at(fctx, 6), if (al_eq(op, sym("ldr-rb")) ||
        al_eq(op, sym("ldr-rx")) ||
        al_eq(op, sym("ldr-rw")) ||
        al_eq(op, sym("ldr-rh"))) {
    xav_a64_ro_sa_load_ok_p(ins, sp_off)
} else {
    None
});
            let st_m = ((st1 & 1023) | (if ((st1 & 2048) == 0) { 0 } else { 512 }));
            let tr_m = (if ((st1 & 2048) == 0) { tr1 } else { (tr1 | 4294967296) });
            let acc0 = (if (st_m == 0) { acc } else { map_put(acc, 5, (al_at(acc, 5) | st_m)) });
            let acc1 = (if (tr_m == 0) { acc0 } else { map_put(acc0, 7, (al_at(acc0, 7) | tr_m)) });
            let so1 = if al_truthy(&(is_ro)) {
                xav_a64_sa_step_ro_ubnd(op, ins, imap, i, sp_off, al_at(nv, 15))
            } else {
                al_at(nv, 15)
            };
            let xk1 = (if ((xav_a64_gpr_write_mask(ins) & 1) == 0) { x0k } else { -281474976710657 });
            xav_a64_sa_blk_step(fctx, s, al_wrap((i + 1)), e, al_at(nv, 0), al_at(nv, 1), al_at(nv, 2), al_at(nv, 3), al_at(nv, 4), al_at(nv, 5), al_at(nv, 6), al_at(nv, 7), al_at(nv, 8), al_at(nv, 9), al_at(nv, 10), al_at(nv, 11), al_at(nv, 12), al_at(nv, 13), al_at(nv, 14), so1, xk1, acc1)
        }
    }
}

/// Join successor states `sv` into `in-m`, inserting changed blocks into ascending ready list `inq`.
// local
fn xav_a64_sa_push_q(succs: Vec<Val>, sv: Vec<Val>, in_m: HashMap<Val, Val>, inq: Vec<Val>) -> (HashMap<Val, Val>, Vec<Val>) {
    if succs.is_none() {
        (in_m, inq)
    } else {
        let sb = head(succs);
        if (!in_m.contains_key(sb)) {
            xav_a64_sa_push_q(tail(succs), sv, map_put(in_m, sb, sv), xav_a64_sa_ins_blk(sb, inq))
        } else {
            let ov = in_m.get(sb);
            if al_eq(ov, sv) {
                xav_a64_sa_push_q(tail(succs), sv, in_m, inq)
            } else {
                let n0 = (al_at(ov, 0) | al_at(sv, 0));
                let n1 = (al_at(ov, 1) | al_at(sv, 1));
                let n2 = (al_at(ov, 2) | al_at(sv, 2));
                let n3 = (al_at(ov, 3) | al_at(sv, 3));
                let n4 = (al_at(ov, 4) | al_at(sv, 4));
                let n5 = (al_at(ov, 5) | al_at(sv, 5));
                let nf0 = (al_at(ov, 6) | al_at(sv, 6));
                let nf1 = (al_at(ov, 7) | al_at(sv, 7));
                let nfh = (al_at(ov, 8) | al_at(sv, 8));
                let nsp0 = ((al_at(ov, 9) & 2147483647) | (al_at(sv, 9) & 2147483647));
                let z0_a = (!((al_at(ov, 9) & 2147483648) == 0));
                let z0_b = (!((al_at(sv, 9) & 2147483648) == 0));
                let nz0 = (if (al_truthy(&(z0_a)) && al_truthy(&(z0_b))) { 1 } else { 0 });
                let wr1 = ((al_at(ov, 9) >> 32) & 31);
                let wr2 = ((al_at(sv, 9) >> 32) & 31);
                let nwr = (if (wr1 == wr2) { wr1 } else { (if al_truthy(&(z0_a)) { wr2 } else { (if al_truthy(&(z0_b)) { wr1 } else { 31 }) }) });
                let nz11 = if ((!((al_at(ov, 9) & 137438953472) == 0)) && (!((al_at(sv, 9) & 137438953472) == 0))) {
                    1
                } else {
                    0
                };
                let okw1 = ((al_at(ov, 9) >> 38) & 31);
                let okw2 = ((al_at(sv, 9) >> 38) & 31);
                let nsp = (xav_a64_spm_pack(nsp0, nz0, nwr, nz11, (if (okw1 == okw2) { okw1 } else { 31 })) | ((al_at(ov, 9) & al_at(sv, 9)) & 26388279066624));
                let ntc0 = xav_a64_tcm_join(ov, sv);
                let ntc = xav_a64_sa_tc_join(al_at(ov, 11), al_at(sv, 11));
                let nsps = xav_a64_sa_stk_join(al_at(ov, 12), al_at(sv, 12));
                let nsu = (al_at(ov, 13) | al_at(sv, 13));
                let nsr = (if (al_at(ov, 14) == al_at(sv, 14)) { al_at(ov, 14) } else { 1 });
                let nso = if ((al_at(ov, 15)).is_none() &&
                        (al_at(sv, 15)).is_none() &&
                        (al_at(ov, 16) == -281474976710657) &&
                        (al_at(sv, 16) == -281474976710657)) {
                    None
                } else {
                    xav_a64_sa_merge_x1d(
                        xav_a64_spoff_join(al_at(ov, 15), al_at(sv, 15)),
                        al_at(ov, 15),
                        al_at(sv, 15),
                        ov,
                        sv
                    )
                };
                let nxk = (if (al_at(ov, 16) == al_at(sv, 16)) { al_at(ov, 16) } else { -281474976710657 });
                if ((n0 == al_at(ov, 0)) &&
                    (n1 == al_at(ov, 1)) &&
                    (n2 == al_at(ov, 2)) &&
                    (n3 == al_at(ov, 3)) &&
                    (n4 == al_at(ov, 4)) &&
                    (n5 == al_at(ov, 5)) &&
                    (nf0 == al_at(ov, 6)) &&
                    (nf1 == al_at(ov, 7)) &&
                    (nfh == al_at(ov, 8)) &&
                    (nsp == al_at(ov, 9)) &&
                    (ntc0 == al_at(ov, 10)) &&
                    (nsu == al_at(ov, 13)) &&
                    (nsr == al_at(ov, 14)) &&
                    (nxk == al_at(ov, 16)) &&
                    al_truthy(&(xav_a64_sa_tc_eq_p(ntc, al_at(ov, 11)))) &&
                    al_truthy(&(xav_a64_sa_stk_eq_p(nsps, al_at(ov, 12)))) &&
                    al_truthy(&(xav_a64_sa_stk_eq_p(nso, al_at(ov, 15))))) {
                    xav_a64_sa_push_q(tail(succs), sv, in_m, inq)
                } else {
                    xav_a64_sa_push_q(tail(succs), sv, map_put(in_m, sb, vec![n0, n1, n2, n3, n4, n5, nf0, nf1, nfh, nsp, ntc0, ntc, nsps, nsu, nsr, nso, nxk]), xav_a64_sa_ins_blk(sb, inq))
                }
            }
        }
    }
}

/// Clear provenance of register `r` (and optional frame slot `off` when `< 0`; record `okw = r` in `sv[9]` when `rec-ok`).
// local
fn xav_a64_sa_st_clear_reg(sv: Vec<Val>, r: i64, off: i64, rec_ok: bool) -> Vec<Val> {
    let (q0, q1, q2, q3, q4, q5) = xav_a64_p_set(
    r,
    0,
    al_at(sv, 0),
    al_at(sv, 1),
    al_at(sv, 2),
    al_at(sv, 3),
    al_at(sv, 4),
    al_at(sv, 5)
);
    let s9 = al_at(sv, 9);
    let s9b = if al_truthy(&(rec_ok)) {
        (xav_a64_spm_pack(s9, (if ((s9 & 2147483648) == 0) { 0 } else { 1 }), ((s9 >> 32) & 31), (if ((s9 & 137438953472) == 0) { 0 } else { 1 }), r) | (s9 & 8796093022208))
    } else {
        s9
    };
    vec![
        q0,
        q1,
        q2,
        q3,
        q4,
        q5,
        al_at(sv, 6),
        al_at(sv, 7),
        al_at(sv, 8),
        s9b,
        al_at(sv, 10),
        al_at(sv, 11),
        (if (off < 0) { xav_a64_sa_stk_put(al_at(sv, 12), off, 0) } else { al_at(sv, 12) }),
        al_at(sv, 13),
        al_at(sv, 14),
        al_at(sv, 15),
        al_at(sv, 16)
    ]
}

/// On the fallthrough edge of a block `[s, e)` ending in `cbz 0 _` when `wr-reg` in `sv[9]` or `sp-off[200]` proves
/// a register or spilled `x29` slot passed `rt_w1d_vec_writable`, clear its provenance.
// local
fn xav_a64_sa_ft_refine(imap: Vec<Val>, s: i64, e: i64, st_out: Vec<Val>) -> Vec<Val> {
    let ins = al_at(imap, al_wrap((e - 1)));
    let wr = ((al_at(st_out, 9) >> 32) & 31);
    let so = al_at(st_out, 15);
    let wsl = (if ((!so.is_none()) && so.contains_key(200)) { so.get(200) } else { 0 });
    if (al_eq(head(ins), sym("cbz")) && (xav_i1(ins) == 0) && (wr < 29)) {
        xav_a64_sa_st_clear_reg(st_out, wr, 0, true)
    } else if (al_eq(head(ins), sym("cbz")) && (xav_i1(ins) == 0) && (wsl < 0)) {
        xav_a64_sa_st_clear_reg(st_out, 31, wsl, None)
    } else {
        st_out
    }
}

/// Clear generated static-label bit 10 (`1024`) on every register in `rm` (preserving parameter/FP/TC dependency bits
/// 0..9) on summary state vector `sv`.
// local
fn xav_a64_p_clr_gen_mask(rm: i64, p0: i64, p1: i64, p2: i64, p3: i64, p4: i64, p5: i64) -> (i64, i64, i64, i64, i64, i64) {
    if (rm == 0) {
        (p0, p1, p2, p3, p4, p5)
    } else {
        let r = xav_a64_first_bit(rm, 0);
        let v = (xav_a64_p_get(r, p0, p1, p2, p3, p4, p5) & 1023);
        let (q0, q1, q2, q3, q4, q5) = xav_a64_p_set(r, v, p0, p1, p2, p3, p4, p5);
        xav_a64_p_clr_gen_mask((rm & al_wrap((rm - 1))), q0, q1, q2, q3, q4, q5)
    }
}

/// Clear bit 10 (`gen`) for every register in 30-bit mask `rm` and optional spilled `x29` slot `soff < 0` on `sv`.
// local
fn xav_a64_sa_st_clear_mask(sv: Vec<Val>, rm: i64, soff: i64) -> Vec<Val> {
    let m = (rm & 1073741823);
    let sp0 = al_at(sv, 12);
    let sp1 = if ((soff < 0) && (!sp0.is_none()) && sp0.contains_key(soff)) {
        map_put(sp0, soff, (sp0.get(soff) & 1023))
    } else {
        sp0
    };
    if ((m == 0) && al_eq(sp1, sp0)) {
        sv
    } else {
        let (q0, q1, q2, q3, q4, q5) = xav_a64_p_clr_gen_mask(m, al_at(sv, 0), al_at(sv, 1), al_at(sv, 2), al_at(sv, 3), al_at(sv, 4), al_at(sv, 5));
        vec![
            q0,
            q1,
            q2,
            q3,
            q4,
            q5,
            al_at(sv, 6),
            al_at(sv, 7),
            al_at(sv, 8),
            al_at(sv, 9),
            al_at(sv, 10),
            al_at(sv, 11),
            sp1,
            al_at(sv, 13),
            al_at(sv, 14),
            al_at(sv, 15),
            al_at(sv, 16)
        ]
    }
}

/// Summary-pass analog of `xav-a64-sa-disc-clear`: returns the register mask to clear on the `x0 == k-test` edge of
/// `(cmp-r 0 rc) (bcond "eq"/"ne" _)` when the preceding `(bl tgt)` returns tainted `x1` only at `x0 == k-err != k-test`.
// local
fn xav_a64_sa_disc_clear_sum(imap: Vec<Val>, s: i64, i0: i64, sums: HashMap<Val, Val>) -> i64 {
    if (i0 < al_wrap((s + 2))) {
        0
    } else {
        let ins1 = al_at(imap, al_wrap((i0 - 1)));
        if (!(al_eq(head(ins1), sym("cmp-r")))) {
            0
        } else {
            let a = xav_i1(ins1);
            let b = xav_i2(ins1);
            let rc = (if (a == 0) { b } else { (if (b == 0) { a } else { -1 }) });
            let k_test = if (rc >= 0) {
                xav_a64_sa_imm_before(imap, s, al_wrap((i0 - 1)), rc)
            } else {
                -281474976710657
            };
            if (!al_truthy(&(xav_a64_k48_p(k_test)))) {
                0
            } else {
                let lim = (if (al_wrap((i0 - 18)) > s) { al_wrap((i0 - 18)) } else { s });
                let bi = xav_a64_sa_disc_find_bl(imap, al_wrap((i0 - 2)), lim);
                if (bi < 0) {
                    0
                } else {
                    let tgt = xav_i1(al_at(imap, bi));
                    let sv = (if stringp(tgt) { al_map_get_or(sums, tgt, None) } else { None });
                    if (vecp(sv) &&
                        (sv.len() >= 7) &&
                        al_truthy(&(xav_a64_k48_p(al_at(sv, 6)))) &&
                        (!(al_at(sv, 6) == k_test))) {
                        let (rm, _so) = xav_a64_sa_disc_fwd(imap, al_wrap((bi + 1)), al_wrap((i0 - 1)), 2, 0, 0);
                        rm
                    } else {
                        0
                    }
                }
            }
        }
    }
}

/// Record `(tr & 7) != 1 && != 5` in `tcm[30..58]` on `sv` when `(and-bm t tr 0 2) (cmp-i t tk) (bcond "eq"/"ne" _)` proves
/// `(tr & 7) == tk != 1 && != 5` on this edge.
// local
fn xav_a64_sa_mark_nt5(sv: Vec<Val>, imap: Vec<Val>, s: i64, i0: i64, eq_edge: bool) -> Vec<Val> {
    if (!al_truthy(&(eq_edge))) {
        sv
    } else {
        let (tr, tk) = xav_a64_tag_test_info(imap, s, i0);
        if ((tr >= 0) && (tr < 29) && (tk >= 0) && (!((tk & 7) == 5)) && (!((tk & 7) == 1))) {
            let nt = xav_a64_tcm_set_nt5(al_at(sv, 10), tr, true);
            if (nt == al_at(sv, 10)) {
                sv
            } else {
                map_put(sv, 10, nt)
            }
        } else {
            sv
        }
    }
}

/// Return 1 if the edge `eq-edge` of `(bcond "eq"/"ne" _)` at `imap[i0]` proves `(x0 & 7) != 1` and `!= 5` via `(cmp-i 0 k)`
/// or `(and-bm t 0 0 2) (cmp-i t k)`, else 0.
// local
fn xav_a64_sa_edge_nt5_p(imap: Vec<Val>, s: i64, i0: i64, eq_edge: bool) -> bool {
    if al_truthy(&(eq_edge)) {
        if (i0 >= al_wrap((s + 1))) {
            {
                let p1 = al_at(imap, al_wrap((i0 - 1)));
                al_or(
                    if al_eq(head(p1), sym("cmp-i")) {
                        if (xav_i1(p1) == 0) {
                            if al_truthy(&(fixnump(xav_i2(p1)))) {
                                ((!((xav_i2(p1) & 7) == 5)) && (!((xav_i2(p1) & 7) == 1)))
                            } else {
                                None
                            }
                        } else {
                            None
                        }
                    } else {
                        None
                    },
                    || {
                        let (tr, tk) = xav_a64_tag_test_info(imap, s, i0);
                        ((tr == 0) && ((tk >= 0) && ((!((tk & 7) == 5)) && (!((tk & 7) == 1)))))
                    }
                )
            }
        } else {
            None
        }
    } else {
        None
    }
}

/// Full fail-closed 8-element top summary for GPR return mask `rm` (taints every return lane, FP, TC, may-t5, sinks & TC reads).
// local
fn xav_a64_sa_top_sum(rm: i64) -> Vec<Val> {
    vec![
        (rm | (al_wrap((4294902015 << 8)) | (1099511627776 | 6597069766656))),
        1099511627775,
        1099511627775,
        1099511627775,
        1099511627775,
        (1048575 | (al_wrap((1023 << 20)) | al_wrap((65535 << 30)))),
        -281474976710657,
        8589934591
    ]
}

/// Min-block-id worklist solver for `xav-a64-sa-eval-fn`: visits sequential diamond CFGs in 1 pass (never O(D^2) waves)
/// and cold-path loops without sweep exhaustion, failing closed to full return + store-sink summary on fuel exhaustion.
// local
fn xav_a64_sa_solve(inq: Vec<Val>, in_m: HashMap<Val, Val>, cfg: Vec<Val>, fctx: Vec<Val>, acc: Vec<Val>, fuel: i64) -> Vec<Val> {
    if inq.is_none() {
        acc
    } else if (fuel <= 0) {
        xav_a64_sa_top_sum(al_at(fctx, 4))
    } else {
        let b = head(inq);
        let inq1 = tail(inq);
        let imap = nth(0, cfg);
        let bmap = nth(1, cfg);
        let br = al_at(bmap, b);
        let sv = in_m.get(b);
        let (st_out, acc1, dead) = xav_a64_sa_blk_step(fctx, head(br), head(br), tail(br), al_at(sv, 0), al_at(sv, 1), al_at(sv, 2), al_at(sv, 3), al_at(sv, 4), al_at(sv, 5), al_at(sv, 6), al_at(sv, 7), al_at(sv, 8), al_at(sv, 9), al_at(sv, 10), al_at(sv, 11), al_at(sv, 12), al_at(sv, 13), al_at(sv, 14), al_at(sv, 15), al_at(sv, 16), acc);
        if al_truthy(&(dead)) {
            xav_a64_sa_solve(inq1, in_m, cfg, fctx, acc1, al_wrap((fuel - 1)))
        } else {
            let last_ins = al_at(imap, al_wrap((tail(br) - 1)));
            let lop = head(last_ins);
            let is_bc = al_eq(lop, sym("bcond"));
            let ft = al_wrap((b + 1));
            if (!(al_truthy(&(is_bc)) || al_eq(lop, sym("cbz")) || al_eq(lop, sym("cbnz")))) {
                let (m1, inq2) = xav_a64_sa_push_q(xav_a64_x9_succs(imap, bmap, b, nth(2, cfg), nth(3, cfg), nth(4, cfg), nth(5, cfg)), st_out, in_m, inq1);
                xav_a64_sa_solve(inq2, m1, cfg, fctx, acc1, al_wrap((fuel - 1)))
            } else {
                let z0_dead = (
                    al_eq(lop, sym("cbnz")) &&
                    ((xav_i1(last_ins) == 0) && (!((al_at(st_out, 9) & 2147483648) == 0)))
                );
                let succs = if (al_truthy(&(z0_dead)) && (ft < nth(2, cfg))) {
                    vec![ft]
                } else {
                    xav_a64_x9_succs(imap, bmap, b, nth(2, cfg), nth(3, cfg), nth(4, cfg), nth(5, cfg))
                };
                let bcc = (if al_truthy(&(is_bc)) { xav_i1(last_ins) } else { "" });
                let is_eq_ne = (if al_truthy(&(is_bc)) { ((bcc == "eq") || (bcc == "ne")) } else { None });
                let has_gen = (!(((al_at(st_out, 0) | (al_at(st_out, 1) | (al_at(st_out, 2) | (al_at(st_out, 3) | (al_at(st_out, 4) | al_at(st_out, 5)))))) & 1126174883218432) == 0));
                let dm0a = if (al_truthy(&(is_eq_ne)) && (!((al_at(st_out, 0) & 4194304) == 0))) {
                    xav_a64_sa_disc_clear_sum(imap, head(br), al_wrap((tail(br) - 1)), al_at(fctx, 2))
                } else {
                    0
                };
                let so_out = al_at(st_out, 15);
                let dm0 = if (al_truthy(&(is_eq_ne)) &&
                        al_truthy(&(has_gen)) &&
                        (!so_out.is_none()) &&
                        so_out.contains_key(391) &&
                        so_out.contains_key(392) &&
                        (al_wrap((tail(br) - 1)) >= al_wrap((head(br) + 2)))) {
                    {
                        let p1 = al_at(imap, al_wrap((tail(br) - 2)));
                        let dr = al_map_get_or(so_out, 393, 1);
                        if (al_eq(head(p1), sym("cmp-r")) && ((xav_i1(p1) == dr) || (xav_i2(p1) == dr))) {
                            let rc = (if (xav_i1(p1) == dr) { xav_i2(p1) } else { xav_i1(p1) });
                            let kt = if al_truthy(&(fixnump(rc))) {
                                xav_a64_sa_imm_before(imap, head(br), al_wrap((tail(br) - 2)), rc)
                            } else {
                                -281474976710657
                            };
                            if (al_truthy(&(xav_a64_k48_p(kt))) && (!(kt == so_out.get(391)))) {
                                (dm0a | so_out.get(392))
                            } else {
                                dm0a
                            }
                        } else {
                            dm0a
                        }
                    }
                } else {
                    dm0a
                };
                let d_off = (if (al_truthy(&(is_eq_ne)) && (!((dm0a & 2) == 0))) { xav_a64_sa_find_x1_spill(imap, head(br), al_wrap((tail(br) - 2))) } else { (if (al_truthy(&(is_eq_ne)) &&
                    al_truthy(&(has_gen)) &&
                    (!so_out.is_none()) &&
                    so_out.contains_key(380)) { {
                    let (tr, tk) = xav_a64_tag_test_info(imap, head(br), al_wrap((tail(br) - 1)));
                    if (((tk == 5) || (tk == 1)) &&
                        (al_wrap((tail(br) - 4)) >= head(br)) &&
                        al_truthy(&({
                            let p3 = al_at(imap, al_wrap((tail(br) - 4)));
                            (
                                (al_eq(head(p3), sym("stur-x")) || al_eq(head(p3), sym("str-x"))) &&
                                ((xav_i1(p3) == tr) && ((xav_i2(p3) == 29) && (xav_i3(p3) == so_out.get(380))))
                            )
                        }))) {
                        so_out.get(380)
                    } else {
                        0
                    }
                } } else { 0 }) });
                let tcm_out = al_at(st_out, 10);
                let dm = if (al_truthy(&(is_eq_ne)) && al_truthy(&(has_gen)) && (!((tcm_out >> 30) == 0))) {
                    {
                        let (tr, tk) = xav_a64_tag_test_info(imap, head(br), al_wrap((tail(br) - 1)));
                        if (((tk == 5) || (tk == 1)) && (tr >= 0) && (tr < 29)) {
                            let m1 = (if al_truthy(&(xav_a64_tcm_nt5_p(tcm_out, tr))) { (dm0 | xav_bit(tr)) } else { dm0 });
                            let m2 = if (al_wrap((tail(br) - 4)) >= head(br)) {
                                {
                                    let p3 = al_at(imap, al_wrap((tail(br) - 4)));
                                    if (al_eq(head(p3), sym("mov-rr")) &&
                                        (xav_i2(p3) == tr) &&
                                        al_truthy(&(fixnump(xav_i1(p3)))) &&
                                        al_truthy(&(xav_a64_tcm_nt5_p(tcm_out, xav_i1(p3))))) {
                                        (m1 | xav_bit(xav_i1(p3)))
                                    } else {
                                        m1
                                    }
                                }
                            } else {
                                m1
                            };
                            m2
                        } else {
                            dm0
                        }
                    }
                } else {
                    dm0
                };
                let is_ro = (!((al_at(fctx, 9) & 1) == 0));
                let st_ft0 = {
                    let f0 = if al_eq(lop, sym("cbz")) {
                        xav_a64_sa_ft_refine(imap, head(br), tail(br), st_out)
                    } else {
                        st_out
                    };
                    let f1 = if (((!(dm == 0)) || (d_off < 0)) && (bcc == "ne")) {
                        xav_a64_sa_st_clear_mask(f0, dm, d_off)
                    } else {
                        f0
                    };
                    let f2a = if (al_truthy(&(is_bc)) &&
                            (bcc == "ne") &&
                            (!((al_at(f1, 0) & 1024) == 0)) &&
                            al_truthy(&(xav_a64_sa_edge_nt5_p(imap, head(br), al_wrap((tail(br) - 1)), true)))) {
                        map_put(f1, 9, (al_at(f1, 9) | 8796093022208))
                    } else {
                        f1
                    };
                    let f2b = if (al_truthy(&(is_bc)) && al_truthy(&(has_gen)) && (bcc == "ne")) {
                        xav_a64_sa_eq_small_clear(f2a, imap, head(br), al_wrap((tail(br) - 1)), true)
                    } else {
                        f2a
                    };
                    let f2 = if (al_truthy(&(is_bc)) && al_truthy(&(has_gen)) && (bcc == "ne")) {
                        xav_a64_sa_mark_nt5(f2b, imap, head(br), al_wrap((tail(br) - 1)), true)
                    } else {
                        f2b
                    };
                    if (al_eq(lop, sym("cbnz")) && (xav_i1(last_ins) == 0) && ((al_at(f2, 9) & 2147483648) == 0)) {
                        map_put(f2, 9, (al_at(f2, 9) | 2147483648))
                    } else {
                        f2
                    }
                };
                let st_ft = if al_truthy(&(is_ro)) {
                    xav_a64_sa_refine_ro_ubnd(st_ft0, imap, head(br), al_wrap((tail(br) - 1)), None)
                } else {
                    st_ft0
                };
                let st_tk0 = (if (((!(dm == 0)) || (d_off < 0)) && (bcc == "eq")) { xav_a64_sa_st_clear_mask(st_out, dm, d_off) } else { (if (al_eq(lop, sym("cbz")) && (xav_i1(last_ins) == 0) && ((al_at(st_out, 9) & 2147483648) == 0)) { map_put(st_out, 9, (al_at(st_out, 9) | 2147483648)) } else { (if (al_eq(lop, sym("cbnz")) && (xav_i1(last_ins) == 0) && (((al_at(st_out, 9) >> 32) & 31) < 29)) { xav_a64_sa_st_clear_reg(st_out, ((al_at(st_out, 9) >> 32) & 31), 0, true) } else { (if (al_eq(lop, sym("cbnz")) &&
                    (xav_i1(last_ins) == 0) &&
                    (!so_out.is_none()) &&
                    so_out.contains_key(200) &&
                    (so_out.get(200) < 0)) { xav_a64_sa_st_clear_reg(st_out, 31, so_out.get(200), None) } else { st_out }) }) }) });
                let st_tk1 = if (al_truthy(&(is_bc)) &&
                        (bcc == "eq") &&
                        (!((al_at(st_tk0, 0) & 1024) == 0)) &&
                        al_truthy(&(xav_a64_sa_edge_nt5_p(imap, head(br), al_wrap((tail(br) - 1)), true)))) {
                    map_put(st_tk0, 9, (al_at(st_tk0, 9) | 8796093022208))
                } else {
                    st_tk0
                };
                let st_tk2 = if (al_truthy(&(is_bc)) && al_truthy(&(has_gen)) && (bcc == "eq")) {
                    xav_a64_sa_eq_small_clear(st_tk1, imap, head(br), al_wrap((tail(br) - 1)), true)
                } else {
                    st_tk1
                };
                let st_tk3 = if (al_truthy(&(is_bc)) && al_truthy(&(has_gen)) && (bcc == "eq")) {
                    xav_a64_sa_mark_nt5(st_tk2, imap, head(br), al_wrap((tail(br) - 1)), true)
                } else {
                    st_tk2
                };
                let st_tk = if al_truthy(&(is_ro)) {
                    xav_a64_sa_refine_ro_ubnd(st_tk3, imap, head(br), al_wrap((tail(br) - 1)), true)
                } else {
                    st_tk3
                };
                if (((!(al_eq(st_ft, st_out))) || (!(al_eq(st_tk, st_out)))) && (ft < nth(2, cfg))) {
                    let (m0, inq0) = xav_a64_sa_push_q(vec![ft], st_ft, in_m, inq1);
                    let other = (if (pairp(succs) && (head(succs) == ft)) { tail(succs) } else { (if (pairp(succs) && pairp(tail(succs)) && (head(tail(succs)) == ft)) { vec![head(succs)] } else { succs }) });
                    let (m1, inq2) = xav_a64_sa_push_q(other, st_tk, m0, inq0);
                    xav_a64_sa_solve(inq2, m1, cfg, fctx, acc1, al_wrap((fuel - 1)))
                } else {
                    let (m1, inq2) = xav_a64_sa_push_q(succs, st_tk, in_m, inq1);
                    xav_a64_sa_solve(inq2, m1, cfg, fctx, acc1, al_wrap((fuel - 1)))
                }
            }
        }
    }
}

/// Evaluate 8-element summary `(vec gen gout0 gout1 fout0 fout1 meta err-k tc-rd)` of `cfg` in linear time; when multiple
/// exact TC slots `512..568` are read without wildcard bit 32, prune slots proven never to reach any return/store/TC-out.
// local
fn xav_a64_sa_eval_fn(cfg: Vec<Val>, sums: HashMap<Val, Val>, clo_gen: i64, clo_stin: i64, clo_astin: XaiIntIntMap, ret_m: i64, has_fp: bool, xlens: XaiStrIntMap, fn_fl: i64) -> Vec<Val> {
    if ((!pairp(cfg)) || (nth(2, cfg) <= 0)) {
        vec![0, 0, 0, 0, 0, 0, -281474976710658, 0]
    } else {
        let p0 = 4504149450301441;
        let p1 = 2147745824;
        let fp0 = (if al_truthy(&(has_fp)) { 72075190519988480 } else { 0 });
        let fp1 = (if al_truthy(&(has_fp)) { 17596482060544 } else { 0 });
        let fph = (if al_truthy(&(has_fp)) { 4294901760 } else { 0 });
        let spm0 = xav_a64_spm_pack(536870912, 0, 31, 0, 31);
        let fctx = vec![nth(0, cfg), nth(3, cfg), sums, clo_gen, ret_m, clo_stin, 0, clo_astin, xlens, fn_fl];
        let acc0 = vec![0, 0, 0, 0, 0, 0, -281474976710658, 0];
        let tcm0 = 576460751498117120;
        let res = if (nth(2, cfg) == 1) {
            {
                let br = al_at(nth(1, cfg), 0);
                let (_st, acc1, _d) = xav_a64_sa_blk_step(fctx, head(br), head(br), tail(br), p0, p1, 0, 0, 0, 0, fp0, fp1, fph, spm0, tcm0, None, None, 0, 1, None, -281474976710657, acc0);
                acc1
            }
        } else {
            {
                let st0 = vec![p0, p1, 0, 0, 0, 0, fp0, fp1, fph, spm0, tcm0, None, None, 0, 1, None, -281474976710657];
                xav_a64_sa_solve(vec![0], map_put(HashMap::new(), 0, st0), cfg, fctx, acc0, al_wrap((256 + al_wrap((nth(2, cfg) * 48)))))
            }
        };
        let tr0 = al_at(res, 7);
        let tr8 = (tr0 & 255);
        let tr1 = if (((tr0 & 4294967296) == 0) && (!(tr8 == 0)) && (!((tr8 & al_wrap((tr8 - 1))) == 0))) {
            if (((al_at(res, 5) & 537395712) == 0) &&
                    (((al_at(res, 1) | (al_at(res, 2) | (al_at(res, 3) | al_at(res, 4)))) & 550293209600) == 0)) {
                ((tr0 & 8589934336) | 2199023255552)
            } else {
                {
                    let fctx2 = vec![nth(0, cfg), nth(3, cfg), sums, clo_gen, ret_m, clo_stin, 1, clo_astin, xlens, fn_fl];
                    let acc2 = vec![0, 0, 0, 0, 0, 0, -281474976710658, 0];
                    let pr = if (nth(2, cfg) == 1) {
                        {
                            let br = al_at(nth(1, cfg), 0);
                            let (_st, a1, _d) = xav_a64_sa_blk_step(fctx2, head(br), head(br), tail(br), 0, 0, 0, 0, 0, 0, 0, 0, 0, spm0, 268435456, None, None, 0, 1, None, -281474976710657, acc2);
                            a1
                        }
                    } else {
                        {
                            let st2 = vec![0, 0, 0, 0, 0, 0, 0, 0, 0, spm0, 268435456, None, None, 0, 1, None, -281474976710657];
                            xav_a64_sa_solve(vec![0], map_put(HashMap::new(), 0, st2), cfg, fctx2, acc2, al_wrap((256 + al_wrap((nth(2, cfg) * 48)))))
                        }
                    };
                    let u8 = xav_a64_sa_sum_used8(pr);
                    let s8 = (al_at(pr, 5) & 255);
                    (((tr0 & 8589934336) | (tr8 & u8)) | (2199023255552 | al_wrap(((tr8 & s8) << 33))))
                }
            }
        } else {
            tr0
        };
        let trh = ((tr0 >> 8) & 255);
        let tr2 = if (((tr0 & 4294967296) == 0) && (!(trh == 0))) {
            if ((al_at(res, 5) & 512) == 0) {
                (tr1 | 1125899906842624)
            } else {
                {
                    let fctx3 = vec![nth(0, cfg), nth(3, cfg), sums, clo_gen, ret_m, clo_stin, 2, clo_astin, xlens, fn_fl];
                    let acc3 = vec![0, 0, 0, 0, 0, 0, -281474976710658, 0];
                    let prh = if (nth(2, cfg) == 1) {
                        {
                            let br = al_at(nth(1, cfg), 0);
                            let (_st, a1, _d) = xav_a64_sa_blk_step(fctx3, head(br), head(br), tail(br), 0, 0, 0, 0, 0, 0, 0, 0, 0, spm0, 268435456, None, None, 0, 1, None, -281474976710657, acc3);
                            a1
                        }
                    } else {
                        {
                            let st3 = vec![0, 0, 0, 0, 0, 0, 0, 0, 0, spm0, 268435456, None, None, 0, 1, None, -281474976710657];
                            xav_a64_sa_solve(vec![0], map_put(HashMap::new(), 0, st3), cfg, fctx3, acc3, al_wrap((256 + al_wrap((nth(2, cfg) * 48)))))
                        }
                    };
                    let sh = (al_at(prh, 5) & 255);
                    (tr1 | (1125899906842624 | al_wrap(((trh & sh) << 42))))
                }
            }
        } else {
            tr1
        };
        if (tr2 == tr0) {
            res
        } else {
            map_put(res, 7, tr2)
        }
    }
}

/// Pointwise union of two 8-element function summaries (preserves exact TC-sink bits 33..50 only when both sides agree).
// local
fn xav_a64_sa_sum_or(a: Vec<Val>, b: Vec<Val>) -> Vec<Val> {
    let ta = al_at(a, 7);
    let tb = al_at(b, 7);
    let tlo = ((ta & 8589934591) | (tb & 8589934591));
    let pa = (!((ta & 2199023255552) == 0));
    let pb = (!((tb & 2199023255552) == 0));
    let qa = (!((ta & 1125899906842624) == 0));
    let qb = (!((tb & 1125899906842624) == 0));
    let t7a = if (al_truthy(&(pa)) && al_truthy(&(pb)) && ((tlo & 4294967296) == 0)) {
        (tlo | (2199023255552 | al_wrap(((((ta >> 33) & 255) | ((tb >> 33) & 255)) << 33))))
    } else {
        tlo
    };
    let t7 = if (al_truthy(&(qa)) && al_truthy(&(qb)) && ((tlo & 4294967296) == 0)) {
        (t7a | (1125899906842624 | al_wrap(((((ta >> 42) & 255) | ((tb >> 42) & 255)) << 42))))
    } else {
        t7a
    };
    vec![
        (al_at(a, 0) | al_at(b, 0)),
        (al_at(a, 1) | al_at(b, 1)),
        (al_at(a, 2) | al_at(b, 2)),
        (al_at(a, 3) | al_at(b, 3)),
        (al_at(a, 4) | al_at(b, 4)),
        (al_at(a, 5) | al_at(b, 5)),
        xav_a64_sa_errk_join(al_at(a, 6), al_at(b, 6)),
        t7
    ]
}

/// Fail-closed top-summary fill for every function in `order` when the module fixpoint exhausts its step fuel.
// local
fn xav_a64_sa_fail_closed(order: Vec<Val>, sums: HashMap<Val, Val>) -> (HashMap<Val, Val>, i64, i64, XaiIntIntMap) {
    let top = xav_a64_sa_top_sum(255);
    (xav_list_fold(
        (|acc: HashMap<Val, Val>, nm| -> HashMap<Val, Val> {
            map_put(acc, nm, top)
        }),
        sums,
        order
    ), al_at(top, 0), 1023, map_put(HashMap::new(), -1, 1023))
}

/// Amortized-O(1) callee-first FIFO worklist for module static-label summaries: runs in linear time on arbitrary DAG call
/// chains (e.g. 2,000+ deep), converges cyclic and self-recursive call graphs, and fails closed on fuel exhaustion.
// local
fn xav_a64_sa_wl(qf: Vec<Val>, qb: Vec<Val>, inq: XaiStrSet, cfgm: HashMap<Val, Val>, callers: HashMap<Val, Val>, sums: HashMap<Val, Val>, clo_gen: i64, clo_stin: i64, clo_astin: XaiIntIntMap, mv_sets: Vec<Val>, rmv_m: XaiStrIntMap, icall_ls: Vec<Val>, fpfns: XaiStrSet, ataken: HashMap<Val, Val>, order: Vec<Val>, wmeta: Vec<Val>, fuel: i64) -> (HashMap<Val, Val>, i64, i64, XaiIntIntMap) {
    if (qf.is_none() && qb.is_none()) {
        (sums, clo_gen, clo_stin, clo_astin)
    } else if (fuel <= 0) {
        xav_a64_sa_fail_closed(order, sums)
    } else if qf.is_none() {
        xav_a64_sa_wl(reverse(qb), None, inq, cfgm, callers, sums, clo_gen, clo_stin, clo_astin, mv_sets, rmv_m, icall_ls, fpfns, ataken, order, wmeta, fuel)
    } else {
        let nm = head(qf);
        let qf1 = tail(qf);
        let inq1 = map_del(inq, nm);
        let cfg = al_map_get_or(cfgm, nm, None);
        if ((!pairp(cfg)) || (nth(2, cfg) <= 0)) {
            xav_a64_sa_wl(qf1, qb, inq1, cfgm, callers, sums, clo_gen, clo_stin, clo_astin, mv_sets, rmv_m, icall_ls, fpfns, ataken, order, wmeta, al_wrap((fuel - 1)))
        } else {
            let old = al_map_get_or(sums, nm, None);
            let fn_fl = ((if (al_at(wmeta, 1)).contains_key(nm) { 1 } else { 0 }) | (if (al_at(wmeta, 2)).contains_key(nm) { 2 } else { 0 }));
            let raw = xav_a64_sa_eval_fn(cfg, sums, clo_gen, clo_stin, clo_astin, xav_a64_sa_fn_ret_m(nm, mv_sets, rmv_m), fpfns.contains_key(nm), al_at(wmeta, 0), fn_fl);
            let nv = (if old.is_none() { raw } else { xav_a64_sa_sum_or(old, raw) });
            if ((old.is_none() && al_truthy(&(xav_a64_sa_sum_zero_p(nv)))) ||
                ((!old.is_none()) && al_truthy(&(xav_a64_sa_sum_eq_p(nv, old))))) {
                xav_a64_sa_wl(qf1, qb, inq1, cfgm, callers, sums, clo_gen, clo_stin, clo_astin, mv_sets, rmv_m, icall_ls, fpfns, ataken, order, wmeta, al_wrap((fuel - 1)))
            } else {
                let has_at = (ataken.len() > 0);
                let cg1 = if ((!al_truthy(&(has_at))) || ataken.contains_key(nm)) {
                    (clo_gen | al_at(nv, 0))
                } else {
                    clo_gen
                };
                let st_m = (al_at(nv, 5) & 1023);
                let cs1 = (if ataken.contains_key(nm) { (clo_stin | st_m) } else { clo_stin });
                let ca1 = if (ataken.contains_key(nm) && (!(st_m == 0))) {
                    {
                        let ar = ataken.get(nm);
                        let ov = al_map_get_or(clo_astin, ar, 0);
                        let nv2 = (ov | st_m);
                        if (nv2 == ov) {
                            clo_astin
                        } else {
                            map_put(clo_astin, ar, nv2)
                        }
                    }
                } else {
                    clo_astin
                };
                let cs_wl = if (al_at(wmeta, 3)).contains_key(nm) {
                    cons(nm, al_map_get_or(callers, nm, None))
                } else {
                    al_map_get_or(callers, nm, None)
                };
                let (qb1, inq2) = xav_a64_sa_wl_enq(cs_wl, al_at(wmeta, 4), qb, inq1);
                let (qb2, inq3) = if (((!(cg1 == clo_gen)) || (!(cs1 == clo_stin)) || (!(al_eq(ca1, clo_astin)))) && pairp(icall_ls)) {
    xav_a64_sa_wl_enq(icall_ls, al_at(wmeta, 4), qb1, inq2)
} else {
    (qb1, inq2)
};
                xav_a64_sa_wl(qf1, qb2, inq3, cfgm, callers, map_put(sums, nm, nv), cg1, cs1, ca1, mv_sets, rmv_m, icall_ls, fpfns, ataken, order, wmeta, al_wrap((fuel - 1)))
            }
        }
    }
}

/// Collect `(values adr-fns icall-set fp-set ataken ext-clo t5-preds (vec ro-set selfrec wr-set))` across `cfgs`.
// local
fn xav_a64_sa_collect(cfgs: Vec<Val>, cfgm: HashMap<Val, Val>, adr_fns: Vec<Val>, icalls: XaiStrSet, fpfns: XaiStrSet, ataken: HashMap<Val, Val>, ext_clo: bool, t5p: XaiStrIntMap, ro_set: XaiStrSet, selfrec: XaiStrSet, wr_set: XaiStrSet) -> (Vec<Val>, XaiStrSet, XaiStrSet, HashMap<Val, Val>, bool, XaiStrIntMap, Vec<Val>) {
    if cfgs.is_none() {
        (adr_fns, icalls, fpfns, ataken, ext_clo, t5p, vec![ro_set, selfrec, wr_set])
    } else {
        let c = head(cfgs);
        let cfg = tail(c);
        if (!pairp(cfg)) {
            xav_a64_sa_collect(tail(cfgs), cfgm, adr_fns, icalls, fpfns, ataken, ext_clo, t5p, ro_set, selfrec, wr_set)
        } else {
            let nm = head(c);
            let tk = xav_a64_sa_t5_pred_kind(cfg);
            let (fl, at1, ex1) = xav_a64_sa_scan_fn(nth(0, cfg), 0, (nth(0, cfg)).len(), 0, nm, cfgm, ataken, ext_clo);
            xav_a64_sa_collect(tail(cfgs), cfgm, (if ((fl & 1) == 0) { adr_fns } else { cons(nm, adr_fns) }), (if ((fl & 2) == 0) { icalls } else { map_put(icalls, nm, true) }), (if ((fl & 4) == 0) { fpfns } else { map_put(fpfns, nm, true) }), at1, ex1, (if (tk == 0) { t5p } else { map_put(t5p, nm, tk) }), (if ((fl & 72) == 72) { map_put(ro_set, nm, true) } else { ro_set }), (if ((fl & 16) == 0) { selfrec } else { map_put(selfrec, nm, true) }), (if ((fl & 32) == 0) { wr_set } else { map_put(wr_set, nm, true) }))
        }
    }
}

/// Precompute once per module `(vec sums clo-gen icalls fpfns clo-stin clo-astin t5-preds ro-set has-tcout xstr-lens)`:
/// per-function static-label generation, pass-through transfer, arity-scoped closure sinks, bounded literal lengths, and flags.
pub fn xav_a64_build_sa_ret(cfgs: Vec<Val>, cfgm: HashMap<Val, Val>, mv_sets: Vec<Val>, rmv_m: XaiStrIntMap, mir_fns: Vec<Val>, lmod: Val) -> Vec<Val> {
    let (adr_fns, icalls, fpfns0, ataken, ext_clo, t5p, sets3) = xav_a64_sa_collect(cfgs, cfgm, None, HashMap::new(), HashMap::new(), HashMap::new(), None, HashMap::new(), HashMap::new(), HashMap::new(), HashMap::new());
    let ro_set = al_at(sets3, 0);
    let selfrec = al_at(sets3, 1);
    let wr_set = al_at(sets3, 2);
    if (adr_fns.is_none() && (!al_truthy(&(ext_clo)))) {
        vec![HashMap::new(), 0, icalls, fpfns0, 0, HashMap::new(), t5p, ro_set, None, HashMap::new()]
    } else {
        let (order0, callers) = xav_a64_cg_order_callers(cfgs, cfgm);
        let xlens = xav_a64_build_xstr_lens(mir_fns, lmod, ro_set);
        let icall_ls = map_keys(icalls);
        let (order, need) = xav_a64_sa_prune_order(order0, adr_fns, callers, cfgm, icalls, icall_ls, ataken, ext_clo);
        let wmeta = vec![xlens, ro_set, wr_set, selfrec, need];
        let fp_seeds = (if (fpfns0.len() == 0) { None } else { append(map_keys(fpfns0), icall_ls) });
        let fpfns1 = xav_list_fold(
            (|acc: XaiStrSet, nm| -> XaiStrSet {
                map_put(acc, nm, true)
            }),
            fpfns0,
            fp_seeds
        );
        let fpfns = (if fp_seeds.is_none() { fpfns1 } else { xav_a64_sa_fp_bfs(fp_seeds, None, callers, fpfns1) });
        let inq0 = xav_list_fold(
            (|acc: XaiStrSet, nm| -> XaiStrSet {
                map_put(acc, nm, true)
            }),
            HashMap::new(),
            order
        );
        let cg0 = (if al_truthy(&(ext_clo)) { al_at(xav_a64_sa_top_sum(255), 0) } else { 0 });
        let cs0 = (if al_truthy(&(ext_clo)) { 1023 } else { 0 });
        let ca0 = (if al_truthy(&(ext_clo)) { map_put(HashMap::new(), -1, 1023) } else { HashMap::new() });
        let (sums, clo_gen, clo_stin, clo_astin) = xav_a64_sa_wl(order, None, inq0, cfgm, callers, HashMap::new(), cg0, cs0, ca0, mv_sets, rmv_m, icall_ls, fpfns, ataken, order, wmeta, al_wrap((256 + al_wrap((32 * xav_list_len(order))))));
        let has_tco = if (!((clo_gen & 1099511627776) == 0)) {
            true
        } else {
            al_map_fold((|b: bool, _k, v: Vec<Val>| -> bool {
                (if al_truthy(&(b)) { b } else { (!((al_at(v, 0) & 1099511627776) == 0)) })
            }), None, sums)
        };
        vec![sums, clo_gen, icalls, fpfns, clo_stin, clo_astin, t5p, ro_set, has_tco, xlens]
    }
}

/// Packed 41-bit static-label taint returned by call `ins` (`bl` or `blr`) from state `st` and `ctx` in O(1): applies
/// the precomputed module summary (`sums`/`clo-gen`) and runtime field-reader pass-through (`xav-a64-rt-sa-pass-mask`)
/// to caller's tainted GPR, FP, and TC extra-argument inputs with zero per-call callee re-walks.
pub fn xav_a64_call_sa_pack(ins: Vec<Val>, st: Vec<Val>, ctx: Vec<Val>) -> i64 {
    let op = head(ins);
    let sa_info = al_at(ctx, 9);
    let sums = al_at(sa_info, 0);
    let clo_gen = al_at(sa_info, 1);
    if al_eq(op, sym("blr")) {
        clo_gen
    } else {
        let tgt = xav_i1(ins);
        if (!stringp(tgt)) {
            clo_gen
        } else if ((tgt == "rt_call_clo") || (tgt == "rt_b_funcall") || (tgt == "rt_b_apply")) {
            clo_gen
        } else if al_truthy(&(xav_str_starts_with_p(tgt, "rt_"))) {
            let pm = xav_a64_rt_sa_pass_mask(tgt);
            let sa_all = ((al_at(st, 25) & 1073741823) | (al_at(st, 25) >> 30));
            if ((!(pm == 0)) && (!((sa_all & pm) == 0))) {
                1
            } else {
                0
            }
        } else {
            let sv = al_map_get_or(sums, tgt, None);
            let fsa_cs = (al_at(st, 28) & 4294902015);
            let fp_keep = if ((!(fsa_cs == 0)) && (!(al_at(sa_info, 3)).contains_key(tgt))) {
                al_wrap((fsa_cs << 8))
            } else {
                0
            };
            if sv.is_none() {
                fp_keep
            } else {
                let sa_raw = al_at(st, 25);
                let t5_trap = (al_map_get_or(al_at(sa_info, 6), tgt, 0) == 2);
                let sa_hi = (if al_truthy(&(t5_trap)) { ((sa_raw >> 30) & 1073741822) } else { (sa_raw >> 30) });
                let sa8 = (((sa_raw & 1073741823) | sa_hi) & 255);
                let fin = (if (fsa_cs == 0) { 0 } else { 256 });
                let tcin = if al_truthy(&(xav_a64_tcf_hits_rd_p(
                        al_at(st, 24),
                        (if (sv.len() >= 8) { (al_at(sv, 7) & 8589934591) } else { 8589934591 })
                    ))) {
                    512
                } else {
                    0
                };
                let in10 = (sa8 | (fin | tcin));
                let x1_gen_only = if ((!((al_at(sv, 0) & 2) == 0)) && ((((al_at(sv, 1) >> 10) & 1023) & in10) == 0)) {
                    2199023255552
                } else {
                    0
                };
                let x0_hi = if ((!((al_at(sv, 0) & 1) == 0)) &&
                        (((al_at(sv, 1) & 1023) & in10) == 0) &&
                        ((al_at(sv, 0) & 2199023255552) == 0)) {
                    8796093022208
                } else {
                    0
                };
                let x1_hi = if ((!(x1_gen_only == 0)) && ((al_at(sv, 0) & 4398046511104) == 0)) {
                    4398046511104
                } else {
                    0
                };
                (x0_hi | (x1_hi | (x1_gen_only | (fp_keep | (xav_a64_sa_eval_sum(sv, in10) & 1152914907537080319)))))
            }
        }
    }
}

