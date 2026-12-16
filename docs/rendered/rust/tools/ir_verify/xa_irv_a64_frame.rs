// [Alien pure view (rust) | 167 fns, 0 structs | 0 effectful]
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

/// Return true when `op` is in the narrow Typed Alien-S `l.isa` privileged AArch64 MIR allowlist (excludes TLBI and DAIF).
pub fn xav_a64_fs_priv_op_p(op: Val) -> bool {
    let __xar_case_k = op;
    if __xar_case_k == sym("mrs-sysreg") || __xar_case_k == sym("msr-sysreg") || __xar_case_k == sym("hvc") || __xar_case_k == sym("smc") || __xar_case_k == sym("wfi") || __xar_case_k == sym("dc-cvac") || __xar_case_k == sym("dc-civac") || __xar_case_k == sym("dc-ivac") || __xar_case_k == sym("ic-ivau") {
        true
    } else {
        None
    }
}

/// True when 15-bit AArch64 sysreg encoding `enc` is readable (`ro` or `rw`) in the exact 27-entry `xa-air-a64-sysreg-info` table.
// local
fn xav_a64_fs_sysreg_readable_p(enc: i64) -> bool {
    match enc {
        16389 | 16432 | 16944 | 17984 | 17986 | 17987 | 18011 | 18016 | 18018 | 18019 | 18020 | 18021 | 18022 | 18023 | 22816 | 22817 | 24320 | 24322 | 24344 | 24345 | 24346 => {
            true
        }
        _ => {
            None
        }
    }
}

/// True when 15-bit AArch64 sysreg encoding `enc` is writable (`wo` or `rw`) in the exact 27-entry `xa-air-a64-sysreg-info` table.
// local
fn xav_a64_fs_sysreg_writable_p(enc: i64) -> bool {
    match enc {
        16944 | 17985 | 17987 | 18009 | 18013 | 18014 | 18015 | 18017 | 18019 | 18020 | 18021 | 18022 | 18023 | 24344 | 24345 | 24346 => {
            true
        }
        _ => {
            None
        }
    }
}

/// True when 15-bit AArch64 sysreg encoding `enc` is in the 28-entry non-strict D4a allowlist (27 `xa-air-a64-sysreg-info` plus TTBR0_EL1 16640) with read access.
// local
fn xav_a64_sysreg_readable_p(enc: i64) -> bool {
    (if (enc == 16640) { true } else { xav_a64_fs_sysreg_readable_p(enc) })
}

/// True when 15-bit AArch64 sysreg encoding `enc` is in the 28-entry non-strict D4a allowlist (27 `xa-air-a64-sysreg-info` plus TTBR0_EL1 16640) with write access.
// local
fn xav_a64_sysreg_writable_p(enc: i64) -> bool {
    (if (enc == 16640) { true } else { xav_a64_fs_sysreg_writable_p(enc) })
}

/// Validate operand shape, bounds, sysreg allowlist, read/write direction, and x28 exclusion for a D4a AArch64 op;
/// reject every D4a op under plain `--strict-unpriv`, and permit only the narrow Typed Alien-S `l.isa` matrix under `--strict-unpriv --allow-priv-isa`.
pub fn xav_a64_chk_d4a_op(ins: Vec<Val>, fn_name: String, idx: i64, strict_p: bool, allow_priv: bool) -> String {
    if (al_truthy(&(strict_p)) && (!al_truthy(&(allow_priv)))) {
        concat(fn_name, "@", idx.to_string(), ": forbidden privileged/system instruction under --strict-unpriv: ", head(ins).to_string())
    } else if (al_truthy(&(strict_p)) &&
        al_truthy(&(allow_priv)) &&
        (!al_truthy(&(xav_a64_fs_priv_op_p(head(ins)))))) {
        concat(fn_name, "@", idx.to_string(), ": forbidden privileged/system instruction under --strict-unpriv --allow-priv-isa: ", head(ins).to_string())
    } else {
        let op = head(ins);
        let n = xav_list_len(ins);
        let fs_p = (if al_truthy(&(strict_p)) { allow_priv } else { None });
        let __xar_case_k = op;
        if __xar_case_k == sym("mrs-sysreg") {
            if (!((n == 3) &&
                al_truthy(&(xav_a64_gpr30_p(xav_i1(ins)))) &&
                al_truthy(&(xav_a64_fx_p(xav_i2(ins)))) &&
                (xav_i2(ins) >= 0) &&
                (xav_i2(ins) <= 65535))) {
                concat(fn_name, "@", idx.to_string(), ": invalid mrs-sysreg operands")
            } else if (!(al_truthy(&(if al_truthy(&(fs_p)) {
                xav_a64_fs_sysreg_readable_p(xav_i2(ins))
            } else {
                xav_a64_sysreg_readable_p(xav_i2(ins))
            })))) {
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
            } else if (!(al_truthy(&(if al_truthy(&(fs_p)) {
                xav_a64_fs_sysreg_writable_p(xav_i2(ins))
            } else {
                xav_a64_sysreg_writable_p(xav_i2(ins))
            })))) {
                concat(fn_name, "@", idx.to_string(), ": disallowed msr-sysreg encoding: ", xav_i2(ins).to_string())
            } else {
                ""
            }
        } else if __xar_case_k == sym("hvc") || __xar_case_k == sym("smc") {
            if (!((n == 2) &&
                al_truthy(&(xav_a64_fx_p(xav_i1(ins)))) &&
                (xav_i1(ins) >= 0) &&
                (xav_i1(ins) <= 65535))) {
                concat(fn_name, "@", idx.to_string(), ": invalid ", op.to_string(), " immediate")
            } else if (al_truthy(&(fs_p)) && (!(xav_i1(ins) == 0))) {
                concat(fn_name, "@", idx.to_string(), ": disallowed ", op.to_string(), " immediate under --allow-priv-isa (only #0 allowed): ", xav_i1(ins).to_string())
            } else {
                ""
            }
        } else if __xar_case_k == sym("wfi") {
            if (n == 1) {
                ""
            } else {
                concat(fn_name, "@", idx.to_string(), ": unexpected operand on wfi")
            }
        } else if __xar_case_k == sym("dc-cvac") || __xar_case_k == sym("dc-civac") || __xar_case_k == sym("dc-ivac") || __xar_case_k == sym("ic-ivau") {
            if (!((n == 2) && al_truthy(&(xav_a64_gpr30_p(xav_i1(ins)))))) {
                concat(fn_name, "@", idx.to_string(), ": invalid ", op.to_string(), " register operand")
            } else if (xav_i1(ins) == 28) {
                concat(fn_name, "@", idx.to_string(), ": forbidden ", op.to_string(), " from x28")
            } else if (al_eq(op, sym("dc-ivac")) && (xav_i1(ins) == 29)) {
                concat(fn_name, "@", idx.to_string(), ": forbidden dc-ivac from frame pointer x29")
            } else {
                ""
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

/// True when `tgt` is `rt_err_val`/`rt_err_i64_val` and `x0` holds a raw/unboxed/forged-tag value (`rr` bit 0).
pub fn xav_a64_gc_err_val_bad_p(tgt: Val, st: Vec<Val>) -> bool {
    (
        stringp(tgt) &&
        (((tgt == "rt_err_val") || (tgt == "rt_err_i64_val")) && (!((al_at(st, 4) & 1) == 0)))
    )
}

/// True when `st` proves `x0` holds an exact integer constant (`k48`) with a forged heap-pointer tag (`1..6`, excl. `nil`=7; `t` is `rt_val_t`).
// local
fn xav_a64_forged_val_p(st: Vec<Val>) -> bool {
    if (al_at(st, 13)).contains_key(0) {
        {
            let v = (al_at(st, 13)).get(0);
            let tg = (v & 7);
            (if al_truthy(&(xav_a64_k48_p(v))) { ((!(tg == 0)) && (!(v == 7))) } else { None })
        }
    } else {
        None
    }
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
    } else if ((tgt == "rt_err_i64_val") || (tgt == "rt_err_val")) {
        if (!((pm8 & 1) == 0)) {
            xav_a64_arg_bad_msg(1, pm_ptr, tgt, fn_name, idx)
        } else if al_truthy(&(xav_a64_forged_val_p(st))) {
            concat(fn_name, "@", idx.to_string(), ": forged tagged constant in x0 passed to ", tgt)
        } else {
            ""
        }
    } else if (pm8 == 0) {
        ""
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

/// True when `ins` is an own-stack `stp-pre r1 r2 31 -2` saving `x0..x15` (`rt_arena_unwind_to` or LL/SC atomic scratch
/// save/restore): `esc == 0` blocks tracked pointers and `xav-a64-mark-cd-stp` taints the pushed stack words with bit 8.
pub fn xav_a64_cd_stp_pre_p(ins: Vec<Val>) -> bool {
    if al_eq(head(ins), sym("stp-pre")) {
        if (xav_i3(ins) == 31) {
            if (xav_i4(ins) == -2) {
                if al_truthy(&(fixnump(xav_i1(ins)))) {
                    if al_truthy(&(fixnump(xav_i2(ins)))) {
                        ((xav_i1(ins) >= 0) && ((xav_i1(ins) < 16) && ((xav_i2(ins) >= 0) && (xav_i2(ins) < 16))))
                    } else {
                        None
                    }
                } else {
                    None
                }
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
        let allow_priv = ((ctx.len() > 11) && (!((al_at(ctx, 11)).is_none())));
        if (al_truthy(&(strict_p)) &&
            ((!al_truthy(&(allow_priv))) || (!al_truthy(&(xav_a64_fs_priv_op_p(op)))))) {
            concat(fn_name, "@", idx.to_string(), ": forbidden privileged/system instruction under --strict-unpriv: ", op.to_string())
        } else if (al_eq(op, sym("dc-ivac")) && al_truthy(&(xav_a64_frame_addr_reg_p(xav_i1(ins), st)))) {
            concat(fn_name, "@", idx.to_string(), ": forbidden dc-ivac from frame/stack/TC/unknown pointer x", xav_i1(ins).to_string())
        } else if ((al_eq(op, sym("msr-sysreg")) ||
                al_eq(op, sym("tlbi-aside1is")) ||
                al_eq(op, sym("tlbi-vae1is")) ||
                al_eq(op, sym("dc-cvac")) ||
                al_eq(op, sym("dc-civac")) ||
                al_eq(op, sym("ic-ivau"))) &&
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
/// mask, 1 for single-value or `(1 << K) - 1` for bound AIR-L `raw-mv`): non-`ret` exits reject any active MV publication;
/// `ret` rejects `mv-bad-pub` and checks every returned lane (`x0`, published MV lanes, forwarded overwritten lanes
/// `fwd-chk`, and `raw-mv` lanes) holds neither a tracked pointer nor a call-clobbered dead register (`cd-m`).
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
        let cm = (chk_m & al_at(st, 33));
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
                                                    (lbl == "rt_b_vec2") ||
                                                    (
                                                        (lbl == "rt_b_equal") ||
                                                        (
                                                            (lbl == "rt_b_str_eq") ||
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
                                    if (!((al_at(st, 14)).contains_key(r))) {
                                        if (!((al_at(st, 15)).contains_key(r))) {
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

/// True when a tracked stack/TC byte offset lies inside `[-10^9, 10^9]`, preventing 61-bit fixnum wraparound.
pub fn xav_a64_off_ok_p(x: i64) -> bool {
    ((x >= -1000000000) && (x <= 1000000000))
}

/// Add signed byte offsets `bo` and `delta`, returning `bo + delta` when both inputs and sum fit `[-10^9, 10^9]`, else nil.
pub fn xav_a64_off_add(bo: i64, delta: i64) -> Option<i64> {
    if (al_truthy(&(xav_a64_off_ok_p(bo))) && al_truthy(&(xav_a64_off_ok_p(delta)))) {
        let s = al_wrap((bo + delta));
        if al_truthy(&(xav_a64_off_ok_p(s))) {
            s
        } else {
            None
        }
    } else {
        None
    }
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

/// Exact signed 48-bit constant (`[-2^48, 2^48 - 1]`) written by `movz`/`movn` (`imm` in 0..65535, `hw` in 0..3),
/// or nil when bits 48..63 are neither all-0 nor all-1 (preventing 61-bit `fxshl` wrap on `hw = 3`).
pub fn xav_a64_movw_k48(op: Val, imm: i64, hw: i64) -> Option<i64> {
    if (!((imm >= 0) && (imm <= 65535) && (hw >= 0) && (hw <= 3))) {
        None
    } else {
        let lo = xav_a64_movw_lo(op, imm, hw);
        let hi = xav_a64_movw_hi(op, imm, hw);
        if (hi == 0) {
            lo
        } else if (hi == 65535) {
            al_wrap((lo - 281474976710656))
        } else {
            None
        }
    }
}

/// Exact signed 48-bit constant after `movk` (`imm` in 0..65535, `hw` in 0..3) onto prior `k48` value `old`, or nil
/// when the resulting 64-bit word leaves `[-2^48, 2^48 - 1]` (preventing 61-bit `fxshl` wrap on `hw = 3`).
pub fn xav_a64_movk_k48(old: i64, imm: i64, hw: i64) -> Option<i64> {
    if (!(al_truthy(&(xav_a64_k48_p(old))) && (imm >= 0) && (imm <= 65535) && (hw >= 0) && (hw <= 3))) {
        None
    } else {
        let lo0 = (old & 281474976710655);
        if (hw <= 2) {
            let sh = al_wrap((hw * 16));
            let lo = ((lo0 & (al_wrap((65535 << (sh & 63))) ^ 281474976710655)) | al_wrap((imm << (sh & 63))));
            if (old < 0) {
                al_wrap((lo - 281474976710656))
            } else {
                lo
            }
        } else if (imm == 0) {
            lo0
        } else if (imm == 65535) {
            al_wrap((lo0 - 281474976710656))
        } else {
            None
        }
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

/// Mark stack words `[nsp, nsp+8)` and `[nsp+8, nsp+16)` with `eslots` bit 8 for whichever registers of an own-stack
/// `stp-pre` save (`rt_arena_unwind_to` or LL/SC atomic scratch) held call-clobbered-dead values (`cd-m`), setting bit 31.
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

/// True when AIR-L operand `a` is a proven tagged fixnum for `l.select` (`(i 0)` or an SSA var already in `acc`).
// local
fn xav_a64_gc_lsel_arm_fix_p(a: Val, acc: XaiStrSet) -> bool {
    if (pairp(a) && (xav_air_id(head(a)) == "i") && pairp(tail(a)) && (nth(1, a) == 0)) {
        true
    } else {
        {
            let sn = xav_air_id(a);
            (stringp(sn) && acc.contains_key(sn))
        }
    }
}

/// True when `dst = rhs` is a `val`-typed `(l.select cond t-val f-val)` whose two value arms are both proven fixnums.
pub fn xav_a64_gc_lsel_fix_p(dst: Val, rhs: Val, acc: XaiStrSet) -> bool {
    if pairp(dst) {
        if pairp(tail(dst)) {
            if (xav_air_id(nth(1, dst)) == "val") {
                if pairp(rhs) {
                    if (xav_air_id(head(rhs)) == "l.select") {
                        if (xav_list_len(rhs) == 4) {
                            if al_truthy(&(xav_a64_gc_lsel_arm_fix_p(nth(2, rhs), acc))) {
                                xav_a64_gc_lsel_arm_fix_p(nth(3, rhs), acc)
                            } else {
                                None
                            }
                        } else {
                            None
                        }
                    } else {
                        None
                    }
                } else {
                    None
                }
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

/// True when any block in AIR-L block list `blks` carries a `(attrs ... handler ...)` clause.
// local
fn xav_a64_gc_any_handler_p(blks: Val) -> bool {
    if (!pairp(blks)) {
        None
    } else if al_truthy(&({
        let b = head(blks);
        let body = if (pairp(b) && (xav_air_id(head(b)) == "block") && (xav_list_len(b) >= 4)) {
            tail(tail(tail(b)))
        } else {
            None
        };
        if pairp(body) {
            if pairp(head(body)) {
                if (xav_air_id(head(head(body))) == "attrs") {
                    xav_a64_gc_attrs_has_p(tail(head(body)), "handler")
                } else {
                    None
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
        xav_a64_gc_any_handler_p(tail(blks))
    }
}

/// Build `(values entry-name bmap pred-cnt)` across AIR-L `blks` (counting incoming terminator/operand edges per block).
// local
fn xav_a64_gc_entry_cfg(blks: Val, entry: Val, bm: HashMap<Val, Val>, pc: XaiStrIntMap) -> (Val, HashMap<Val, Val>, XaiStrIntMap) {
    if (!pairp(blks)) {
        (entry, bm, pc)
    } else {
        let b = head(blks);
        if (pairp(b) && (xav_air_id(head(b)) == "block") && (xav_list_len(b) >= 4)) {
            let bn = xav_air_id(nth(1, b));
            let body = tail(tail(tail(b)));
            let tm = xav_a64_gc_last_elem(body);
            let pc1 = xav_a64_gc_inc_refs(xav_a64_gc_bparam_term_edges(tm), pc);
            xav_a64_gc_entry_cfg(tail(blks), (if entry.is_none() { bn } else { entry }), (if stringp(bn) { map_put(bm, bn, b) } else { bm }), pc1)
        } else {
            xav_a64_gc_entry_cfg(tail(blks), entry, bm, pc)
        }
    }
}

/// Increment incoming-edge counts in `pc` for each `(bname . args)` edge in `refs`.
// local
fn xav_a64_gc_inc_refs(refs: Vec<Val>, pc: XaiStrIntMap) -> XaiStrIntMap {
    if refs.is_none() {
        pc
    } else {
        let bn = head(head(refs));
        xav_a64_gc_inc_refs(tail(refs), (if stringp(bn) { map_put(pc, bn, al_wrap((al_map_get_or(pc, bn, 0) + 1))) } else { pc }))
    }
}

/// True when block `bn` in `bm` is a pure trap block with zero instructions before `(trap ...)`.
// local
fn xav_a64_gc_pure_trap_p(bm: HashMap<Val, Val>, bn: String) -> bool {
    let b = al_map_get_or(bm, bn, None);
    if (!(pairp(b) && (xav_list_len(b) >= 4))) {
        None
    } else {
        let body0 = tail(tail(tail(b)));
        let body = if (pairp(body0) && pairp(head(body0)) && (xav_air_id(head(head(body0))) == "attrs")) {
            tail(body0)
        } else {
            body0
        };
        (
            pairp(body) &&
            (tail(body).is_none() && (pairp(head(body)) && (xav_air_id(head(head(body))) == "trap")))
        )
    }
}

/// True when block body `insts` (excluding its terminator) contains no calls or catch-enter ops.
// local
fn xav_a64_gc_guard_body_pure_p(insts: Val) -> bool {
    if ((!pairp(insts)) || tail(insts).is_none()) {
        true
    } else {
        let it = head(insts);
        let rhs = if (pairp(it) && (xav_air_id(head(it)) == "=") && (xav_list_len(it) >= 3)) {
            nth(2, it)
        } else {
            it
        };
        let op = (if pairp(rhs) { xav_air_id(head(rhs)) } else { "" });
        if ((op == "call") ||
            (op == "call.u") ||
            (op == "call.clo") ||
            (op == "call.rt") ||
            (op == "h.catch.enter") ||
            (op == "l.catch.enter")) {
            None
        } else {
            xav_a64_gc_guard_body_pure_p(tail(insts))
        }
    }
}

/// Extract the plain block name of a zero-argument `br` target `ref` (`bname` or `(bname)`), else nil.
// local
fn xav_a64_gc_plain_bref(ref_: Val) -> Val {
    if pairp(ref_) {
        if tail(ref_).is_none() {
            xav_air_id(head(ref_))
        } else {
            None
        }
    } else {
        xav_air_id(ref_)
    }
}

/// Match `(= (cond-nm b1) (want-op (l.and (l.val.bits V) (i 7)) (i 0)))` in `defs`, returning SSA var `V` or nil.
// local
fn xav_a64_gc_match_fix_guard(defs: HashMap<Val, Val>, cond_nm: String, want_op: String) -> Val {
    let p1 = al_map_get_or(defs, cond_nm, None);
    if (!(pairp(p1) && (xav_air_id(head(p1)) == want_op) && (xav_list_len(p1) == 3))) {
        None
    } else {
        let a1 = nth(1, p1);
        let a2 = nth(2, p1);
        let mnm = (if (pairp(a2) && (xav_air_id(head(a2)) == "i") && (nth(1, a2) == 0)) { xav_air_id(a1) } else { (if (pairp(a1) && (xav_air_id(head(a1)) == "i") && (nth(1, a1) == 0)) { xav_air_id(a2) } else { None }) });
        let p2 = (if stringp(mnm) { al_map_get_or(defs, mnm, None) } else { None });
        if (!(pairp(p2) && (xav_air_id(head(p2)) == "l.and") && (xav_list_len(p2) == 3))) {
            None
        } else {
            let b1 = nth(1, p2);
            let b2 = nth(2, p2);
            let bnm = (if (pairp(b2) && (xav_air_id(head(b2)) == "i") && (nth(1, b2) == 7)) { xav_air_id(b1) } else { (if (pairp(b1) && (xav_air_id(head(b1)) == "i") && (nth(1, b1) == 7)) { xav_air_id(b2) } else { None }) });
            let p3 = (if stringp(bnm) { al_map_get_or(defs, bnm, None) } else { None });
            if (pairp(p3) && (xav_air_id(head(p3)) == "l.val.bits") && (xav_list_len(p3) == 2)) {
                xav_air_id(nth(1, p3))
            } else {
                None
            }
        }
    }
}

/// Collect `dnm -> rhs` map over non-terminator instructions of block body `insts`.
// local
fn xav_a64_gc_blk_defs(insts: Val, m: HashMap<Val, Val>) -> HashMap<Val, Val> {
    if ((!pairp(insts)) || tail(insts).is_none()) {
        m
    } else {
        let it = head(insts);
        let m1 = if (pairp(it) &&
                (xav_air_id(head(it)) == "=") &&
                (xav_list_len(it) >= 3) &&
                pairp(nth(1, it)) &&
                (!(pairp(head(nth(1, it)))))) {
            {
                let dnm = xav_air_id(head(nth(1, it)));
                if stringp(dnm) {
                    map_put(m, dnm, nth(2, it))
                } else {
                    m
                }
            }
        } else {
            m
        };
        xav_a64_gc_blk_defs(tail(insts), m1)
    }
}

/// Walk the straight-line single-predecessor entry trap-guard chain from `bn`, adding guarded fixnum vars to `acc`.
// local
fn xav_a64_gc_entry_guards_loop(bm: HashMap<Val, Val>, pc: XaiStrIntMap, bn: Val, vis: XaiStrSet, fuel: i64, acc: XaiStrSet) -> XaiStrSet {
    if ((fuel <= 0) || (!stringp(bn)) || vis.contains_key(bn) || (!bm.contains_key(bn))) {
        acc
    } else {
        let b = bm.get(bn);
        let body0 = tail(tail(tail(b)));
        let body = if (pairp(body0) && pairp(head(body0)) && (xav_air_id(head(head(body0))) == "attrs")) {
            tail(body0)
        } else {
            body0
        };
        let tm = xav_a64_gc_last_elem(body);
        if (!(al_truthy(&(xav_a64_gc_guard_body_pure_p(body))) &&
            pairp(tm) &&
            (xav_air_id(head(tm)) == "br") &&
            (xav_list_len(tm) == 4))) {
            acc
        } else {
            let cn = xav_air_id(nth(1, tm));
            let t0 = xav_a64_gc_plain_bref(nth(2, tm));
            let t1 = xav_a64_gc_plain_bref(nth(3, tm));
            let tr0 = (if stringp(t0) { xav_a64_gc_pure_trap_p(bm, t0) } else { None });
            let tr1 = (if stringp(t1) { xav_a64_gc_pure_trap_p(bm, t1) } else { None });
            let defs = if (stringp(cn) && (al_truthy(&(tr0)) || al_truthy(&(tr1)))) {
                xav_a64_gc_blk_defs(body, HashMap::new())
            } else {
                HashMap::new()
            };
            if (al_truthy(&(tr1)) && (!al_truthy(&(tr0))) && stringp(t0) && (al_map_get_or(pc, t0, 0) == 1)) {
                let v = (if stringp(cn) { xav_a64_gc_match_fix_guard(defs, cn, "l.eq") } else { None });
                xav_a64_gc_entry_guards_loop(bm, pc, t0, map_put(vis, bn, true), al_wrap((fuel - 1)), (if stringp(v) { map_put(acc, v, true) } else { acc }))
            } else if (al_truthy(&(tr0)) && (!al_truthy(&(tr1))) && stringp(t1) && (al_map_get_or(pc, t1, 0) == 1)) {
                let v = (if stringp(cn) { xav_a64_gc_match_fix_guard(defs, cn, "l.ne") } else { None });
                xav_a64_gc_entry_guards_loop(bm, pc, t1, map_put(vis, bn, true), al_wrap((fuel - 1)), (if stringp(v) { map_put(acc, v, true) } else { acc }))
            } else {
                acc
            }
        }
    }
}

/// Add entry-dominating fixnum trap-guard variables of AIR-L `blks` into `acc` (skipped when any `handler` block exists).
pub fn xav_a64_gc_entry_fix_guards(blks: Val, acc: XaiStrSet) -> XaiStrSet {
    if ((!pairp(blks)) || al_truthy(&(xav_a64_gc_any_handler_p(blks)))) {
        acc
    } else {
        let (entry, bm, pc) = xav_a64_gc_entry_cfg(blks, None, HashMap::new(), HashMap::new());
        if (stringp(entry) && (al_map_get_or(pc, entry, 0) == 0)) {
            xav_a64_gc_entry_guards_loop(bm, pc, entry, HashMap::new(), 16, acc)
        } else {
            acc
        }
    }
}

/// Save spilled `500+r` unsigned upper bounds into `7000+off` (`6000..6999`) across `x29` frame stores (`-1000 <= off < 0`).
pub fn xav_a64_sa_spoff_ub_store(op: Symbol, ins: Vec<Val>, so_in: Val, so_out: Val) -> Val {
    if so_in.is_none() {
        so_out
    } else if ((al_eq(op, sym("stur-x")) || al_eq(op, sym("str-x"))) &&
        (xav_i2(ins) == 29) &&
        (xav_i3(ins) < 0) &&
        (xav_i3(ins) >= -1000) &&
        al_truthy(&(fixnump(xav_i1(ins)))) &&
        so_in.contains_key(al_wrap((500 + xav_i1(ins))))) {
        map_put((if so_out.is_none() { HashMap::new() } else { so_out }), al_wrap((7000 + xav_i3(ins))), so_in.get(al_wrap((500 + xav_i1(ins)))))
    } else if (al_eq(op, sym("stp-off")) &&
        (xav_i3(ins) == 29) &&
        al_truthy(&(fixnump(xav_i4(ins)))) &&
        (xav_i4(ins) < 0) &&
        (xav_i4(ins) >= -125)) {
        let o1 = al_wrap((8 * xav_i4(ins)));
        let o2 = al_wrap((o1 + 8));
        let r1 = xav_i1(ins);
        let r2 = xav_i2(ins);
        let s1 = if (al_truthy(&(fixnump(r1))) && so_in.contains_key(al_wrap((500 + r1)))) {
            map_put((if so_out.is_none() { HashMap::new() } else { so_out }), al_wrap((7000 + o1)), so_in.get(al_wrap((500 + r1))))
        } else {
            so_out
        };
        if (al_truthy(&(fixnump(r2))) && so_in.contains_key(al_wrap((500 + r2)))) {
            map_put((if s1.is_none() { HashMap::new() } else { s1 }), al_wrap((7000 + o2)), so_in.get(al_wrap((500 + r2))))
        } else {
            s1
        }
    } else {
        so_out
    }
}

/// Record raw 1-byte unsigned load marker `550+d -> 1` (`0..255`, preserved only across `mov-rr`, cleared on any other op).
pub fn xav_a64_sa_step_u8idx(op: Symbol, ins: Vec<Val>, so_in: Val, so_out: Val) -> Val {
    let d = xav_i1(ins);
    if (!(al_truthy(&(fixnump(d))) && (d >= 0) && (d < 30))) {
        so_out
    } else if (al_eq(op, sym("ldr-b")) || al_eq(op, sym("ldur-b")) || al_eq(op, sym("ldr-rb"))) {
        map_put((if so_out.is_none() { HashMap::new() } else { so_out }), al_wrap((550 + d)), 1)
    } else if (al_eq(op, sym("mov-rr")) &&
        (!so_in.is_none()) &&
        al_truthy(&(fixnump(xav_i2(ins)))) &&
        so_in.contains_key(al_wrap((550 + xav_i2(ins))))) {
        map_put((if so_out.is_none() { HashMap::new() } else { so_out }), al_wrap((550 + d)), 1)
    } else {
        so_out
    }
}

/// Full fail-closed 10-element top summary for GPR return mask `rm` (taints every return lane, FP, TC, may-t5, sinks, TC & CS).
pub fn xav_a64_sa_top_sum(rm: i64) -> Vec<Val> {
    vec![
        (rm | (al_wrap((4294902015 << 8)) | (1099511627776 | 6597069766656))),
        1099511627775,
        1099511627775,
        1099511627775,
        1099511627775,
        (1048575 | (al_wrap((1023 << 20)) | al_wrap((65535 << 30)))),
        -281474976710657,
        8589934591,
        561850441793536,
        126100789566636031
    ]
}

/// Pointwise union of two 10-element function summaries (preserves exact TC-sink bits 33..50 only when both sides agree).
pub fn xav_a64_sa_sum_or(a: Vec<Val>, b: Vec<Val>) -> Vec<Val> {
    let ta = al_at(a, 7);
    let tb = al_at(b, 7);
    let ha = ((ta >> 51) & 255);
    let hb = ((tb >> 51) & 255);
    let tlo = (((ta & 8589934591) | (tb & 8589934591)) | al_wrap(((if (ha > hb) { ha } else { hb }) << 51)));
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
        t7,
        (al_at(a, 8) | al_at(b, 8)),
        (al_at(a, 9) | al_at(b, 9))
    ]
}

/// True when 1-source ALU opcode `op` reads `SP` (rather than `XZR`) for register operand `31`.
pub fn xav_a64_sa_alu1_sp_p(op: Symbol) -> bool {
    let __xar_case_k = op;
    if __xar_case_k == sym("mov-rr") || __xar_case_k == sym("add-i") || __xar_case_k == sym("sub-i") || __xar_case_k == sym("add-i12") || __xar_case_k == sym("sub-i12") || __xar_case_k == sym("adds-i") || __xar_case_k == sym("subs-i") {
        true
    } else {
        None
    }
}

/// Fail-closed top-summary fill for every function in `order` when the module fixpoint exhausts its step fuel.
pub fn xav_a64_sa_fail_closed(order: Vec<Val>, sums: HashMap<Val, Val>) -> (HashMap<Val, Val>, i64, i64, XaiIntIntMap, i64) {
    let top = xav_a64_sa_top_sum(255);
    (xav_list_fold(
        (|acc: HashMap<Val, Val>, nm| -> HashMap<Val, Val> {
            map_put(acc, nm, top)
        }),
        sums,
        order
    ), al_at(top, 0), 1023, map_put(HashMap::new(), -1, 1023), al_at(top, 9))
}

/// Update `tcm[30..58]` across `(ldp-off/ldp-post r1 r2 b imm)`, clearing overwritten `r1`/`r2` bits and restoring `380`.
pub fn xav_a64_sa_ldp_tcm(op: Symbol, r1: i64, r2: i64, b: i64, off: i64, sp_off: Val, tcm0: i64) -> i64 {
    let t1 = xav_a64_tcm_set_nt5(xav_a64_tcm_set_nt5(tcm0, r1, None), r2, None);
    if (al_eq(op, sym("ldp-off")) && (b == 29) && (!sp_off.is_none()) && sp_off.contains_key(380)) {
        if (sp_off.get(380) == off) {
            xav_a64_tcm_set_nt5(t1, r1, true)
        } else if (sp_off.get(380) == al_wrap((off + 8))) {
            xav_a64_tcm_set_nt5(t1, r2, true)
        } else {
            t1
        }
    } else {
        t1
    }
}

/// Scan backward from `j` down to `s` (stopping at any label, call, or write to `x1`) to find a spill `(stur-x 1 29 off)`
/// matching `off < 0` so a `:ok`/`:err` MV-discriminant clearing `x1` also clears its spilled frame copy.
pub fn xav_a64_sa_find_x1_spill(imap: Vec<Val>, s: i64, j: i64) -> i64 {
    if (j < s) {
        0
    } else {
        let ins = al_at(imap, j);
        let op = head(ins);
        if ((al_eq(op, sym("stur-x")) || al_eq(op, sym("str-x"))) &&
            (xav_i1(ins) == 1) &&
            (xav_i2(ins) == 29) &&
            al_truthy(&(fixnump(xav_i3(ins)))) &&
            (xav_i3(ins) < 0)) {
            xav_i3(ins)
        } else if (al_eq(op, sym("lbl")) ||
            al_eq(op, sym("bl")) ||
            al_eq(op, sym("blr")) ||
            al_eq(op, sym("b")) ||
            al_eq(op, sym("br")) ||
            al_eq(op, sym("ret"))) {
            0
        } else if (!((xav_a64_gpr_write_mask(ins) & 2) == 0)) {
            0
        } else {
            xav_a64_sa_find_x1_spill(imap, s, al_wrap((j - 1)))
        }
    }
}

/// Extract the effective TC store-sink mask from summary slot `tr` (using probed `tsink[0..7]` when bit 41 is set,
/// probed `tsink[8..15]` when bit 50 is set, preserving high slot count `hi-n` in bits 51..58, and falling back otherwise).
pub fn xav_a64_sa_tsink_mask(tr: i64) -> i64 {
    let lo = (if (!((tr & 2199023255552) == 0)) { ((tr >> 33) & 255) } else { (tr & 255) });
    let hi = if (!((tr & 1125899906842624) == 0)) {
        al_wrap((((tr >> 42) & 255) << 8))
    } else {
        (tr & 65280)
    };
    let hn = al_wrap((((tr >> 51) & 255) << 51));
    (lo | (hi | (hn | (tr & 8589869056))))
}

/// Update `sp-off` across generic `stp-off` frame-slot spills for `380` (`may-t5 == 0` slot), only recording `380` when
/// the spilled register actually carries `gen` (bit 10) AND `nt5` in `tcm`.
pub fn xav_a64_sa_generic_spoff(op: Symbol, ins: Vec<Val>, sp_off: Val, tcm: i64, p0: i64, p1: i64, p2: i64, p3: i64, p4: i64, p5: i64) -> Val {
    if (al_eq(op, sym("stp-off")) &&
        (xav_i3(ins) == 29) &&
        al_truthy(&(fixnump(xav_i4(ins)))) &&
        (xav_i4(ins) < 0)) {
        let o1 = al_wrap((8 * xav_i4(ins)));
        let o2 = al_wrap((o1 + 8));
        let r1 = xav_i1(ins);
        let r2 = xav_i2(ins);
        let k2 = if al_truthy(&(fixnump(r2))) {
            if al_truthy(&(xav_a64_tcm_nt5_p(tcm, r2))) {
                (!((xav_a64_p_get(r2, p0, p1, p2, p3, p4, p5) & 1024) == 0))
            } else {
                None
            }
        } else {
            None
        };
        let k1 = if al_truthy(&(fixnump(r1))) {
            if al_truthy(&(xav_a64_tcm_nt5_p(tcm, r1))) {
                (!((xav_a64_p_get(r1, p0, p1, p2, p3, p4, p5) & 1024) == 0))
            } else {
                None
            }
        } else {
            None
        };
        if al_truthy(&(k2)) {
            map_put((if sp_off.is_none() { HashMap::new() } else { sp_off }), 380, o2)
        } else if al_truthy(&(k1)) {
            map_put((if sp_off.is_none() { HashMap::new() } else { sp_off }), 380, o1)
        } else if ((!sp_off.is_none()) &&
            sp_off.contains_key(380) &&
            ((sp_off.get(380) == o1) || (sp_off.get(380) == o2))) {
            map_del(sp_off, 380)
        } else {
            sp_off
        }
    } else {
        sp_off
    }
}

/// True when `c` is an exact unshifted `xstr_* + 2` tagged-base marker (verified length, empty `bl == 0`, or unshifted `xstr_* + 2`).
pub fn xav_a64_sa_str_base_mark_p(c: i64) -> bool {
    ((c == -281474976720000) || ((c == -281474976710668) || (xav_a64_xstr_base_len(c) > 0)))
}

/// True when `c` is an exact unshifted tagged static object literal marker (`xstr_* + 2`, `xclo* + 4`, or merged vec-base).
pub fn xav_a64_sa_vec_base_mark_p(c: i64) -> bool {
    al_or(
        xav_a64_sa_str_base_mark_p(c),
        || al_or(xav_a64_sclo_mark_p(c), || (c == -281474976710669))
    )
}

/// True when GPR `r` (0..29) has been modified by ALU arithmetic on static provenance (`sp-off[395]` bit `r`).
pub fn xav_a64_sa_reg_shifted_p(sp_off: Val, r: i64) -> bool {
    (
        (!sp_off.is_none()) &&
        ((r >= 0) && ((r < 30) && (!((al_map_get_or(sp_off, 395, 0) & xav_bit(r)) == 0))))
    )
}

/// Update bit `b` (0..32) of `so[395]` (shifted GPRs `0..29`, TC-shifted `30`, unknown-stack-shifted `31`, any-slot-shifted `32`).
pub fn xav_a64_sa_sh_set(so: Val, b: i64, flag: bool) -> Val {
    let cur = (if so.is_none() { 0 } else { al_map_get_or(so, 395, 0) });
    if ((!al_truthy(&(flag))) && (cur == 0)) {
        so
    } else if al_truthy(&(flag)) {
        let nv = (cur | xav_bit(b));
        if (nv == cur) {
            so
        } else {
            map_put((if so.is_none() { HashMap::new() } else { so }), 395, nv)
        }
    } else {
        let nv = (cur & (xav_bit(b) ^ 8589934591));
        if (nv == cur) {
            so
        } else if (nv == 0) {
            let m = map_del(so, 395);
            if (m.len() == 0) {
                None
            } else {
                m
            }
        } else {
            map_put(so, 395, nv)
        }
    }
}

/// Track shifted-pointer state in `so-out[395]` across a 1-source GPR ALU op writing `d` from `sr` with provenance `v`.
pub fn xav_a64_sa_sh_alu1(op: Symbol, d: i64, sr: Val, v: i64, so_in: Val, so_out: Val) -> Val {
    if ((d < 0) || (d >= 30)) {
        so_out
    } else if (v == 0) {
        xav_a64_sa_sh_set(so_out, d, None)
    } else if al_eq(op, sym("mov-rr")) {
        xav_a64_sa_sh_set(so_out, d, (if al_truthy(&(fixnump(sr))) { xav_a64_sa_reg_shifted_p(so_in, sr) } else { None }))
    } else {
        xav_a64_sa_sh_set(so_out, d, true)
    }
}

/// Track shifted-pointer state in `so-out[395]` across a 2-source GPR ALU/`csel` op writing `d` with provenance `v`.
pub fn xav_a64_sa_sh_alu2(op: Symbol, d: i64, s1: Val, s2: Val, v: i64, so_in: Val, so_out: Val) -> Val {
    if ((d < 0) || (d >= 30)) {
        so_out
    } else if (v == 0) {
        xav_a64_sa_sh_set(so_out, d, None)
    } else if al_eq(op, sym("csel")) {
        xav_a64_sa_sh_set(so_out, d, al_or(
            (if al_truthy(&(fixnump(s1))) { xav_a64_sa_reg_shifted_p(so_in, s1) } else { None }),
            || (if al_truthy(&(fixnump(s2))) { xav_a64_sa_reg_shifted_p(so_in, s2) } else { None })
        ))
    } else {
        xav_a64_sa_sh_set(so_out, d, true)
    }
}

/// Track shifted-pointer state in `so-out[395]` across `movk d imm hw`.
pub fn xav_a64_sa_sh_movk(d: Val, so_out: Val, p0: i64, p1: i64, p2: i64, p3: i64, p4: i64, p5: i64) -> Val {
    if (al_truthy(&(fixnump(d))) &&
        (d >= 0) &&
        (d < 30) &&
        (!(xav_a64_p_get(d, p0, p1, p2, p3, p4, p5) == 0))) {
        xav_a64_sa_sh_set(so_out, d, true)
    } else {
        so_out
    }
}

/// Mark every 8-byte aligned frame word in `[w..hi)` (`w < 0`, `w >= -1000`) as shifted in `so` (`8000+w -> 1`).
// local
fn xav_a64_sa_sh_mark_span(so: Val, w: i64, hi: i64) -> Val {
    if ((w >= hi) || (w >= 0) || (w < -1000)) {
        so
    } else {
        xav_a64_sa_sh_mark_span(map_put(so, al_wrap((8000 + w)), 1), al_wrap((w + 8)), hi)
    }
}

/// Record per-slot (`7000..7999` + bit 32), unknown-stack (bit 31), or TC (bit 30) shifted-spill state for store `ins`.
/// Treats all FP/SIMD stores (`fp-st`) as shifted-tainted, covering fixed-offset, multi-word, sub-word, indexed, and atomic stores.
pub fn xav_a64_sa_sh_store(op: Symbol, ins: Vec<Val>, sp_rel: i64, spm: i64, tcm: i64, so_in: Val, so_out: Val) -> Val {
    let sh = (if so_in.is_none() { 0 } else { al_map_get_or(so_in, 395, 0) });
    let fp_st = al_or(
        xav_a64_fp_store_op_p(op),
        || (al_eq(op, sym("str-rd")) || (al_eq(op, sym("str-rs")) || al_eq(op, sym("str-rq"))))
    );
    let r1 = (if al_truthy(&(fp_st)) { -1 } else { xav_i1(ins) });
    let r2 = if (al_eq(op, sym("stp-off")) ||
            al_eq(op, sym("stp-pre")) ||
            al_truthy(&({
                let __xar_case_k = op;
                if __xar_case_k == sym("stlxr-x") || __xar_case_k == sym("stlxr-w") || __xar_case_k == sym("stlxr-h") || __xar_case_k == sym("stlxr-b") || __xar_case_k == sym("casal-x") || __xar_case_k == sym("casal-w") || __xar_case_k == sym("casal-h") || __xar_case_k == sym("casal-b") {
                    true
                } else {
                    None
                }
            }))) {
        xav_i2(ins)
    } else {
        -1
    };
    let h1 = if al_truthy(&(fp_st)) {
        fp_st
    } else {
        if al_truthy(&(fixnump(r1))) {
            ((r1 >= 0) && ((r1 < 30) && (!((sh & xav_bit(r1)) == 0))))
        } else {
            None
        }
    };
    let h2 = if al_truthy(&(fp_st)) {
        fp_st
    } else {
        if al_truthy(&(fixnump(r2))) {
            ((r2 >= 0) && ((r2 < 30) && (!((sh & xav_bit(r2)) == 0))))
        } else {
            None
        }
    };
    if (!(al_truthy(&(h1)) || al_truthy(&(h2)))) {
        so_out
    } else {
        let db = xav_a64_dyn_store_base(ins);
        if (db >= 0) {
            let di = xav_a64_dyn_index(ins);
            let sp_hit = (
                (db == 29) ||
                (
                    (db == 31) ||
                    (
                        ((db >= 0) && ((db < 31) && (!((spm & xav_bit(db)) == 0)))) ||
                        ((di == 29) || ((di == 31) || ((di >= 0) && ((di < 31) && (!((spm & xav_bit(di)) == 0))))))
                    )
                )
            );
            let tc_hit = (
                (db == 28) ||
                (
                    ((db >= 0) && ((db < 31) && (!((tcm & xav_bit(db)) == 0)))) ||
                    ((di == 28) || ((di >= 0) && ((di < 31) && (!((tcm & xav_bit(di)) == 0)))))
                )
            );
            let s1 = (if al_truthy(&(sp_hit)) { xav_a64_sa_sh_set(so_out, 31, true) } else { so_out });
            if al_truthy(&(tc_hit)) {
                xav_a64_sa_sh_set(s1, 30, true)
            } else {
                s1
            }
        } else {
            let (is_st, base, lo, hi) = xav_a64_store_span(ins);
            if (!al_truthy(&(is_st))) {
                so_out
            } else {
                let has_x = (
                    (base == 29) ||
                    (((base == 31) && (sp_rel <= 0)) || ((!so_in.is_none()) && so_in.contains_key(base)))
                );
                let xlo = (if (base == 29) { lo } else { (if (base == 31) { al_wrap((sp_rel + lo)) } else { (if al_truthy(&(has_x)) { al_wrap((so_in.get(base) + lo)) } else { 0 }) }) });
                let xhi = al_wrap((xlo + al_wrap((hi - lo))));
                let w0 = (xlo & -8);
                if (al_truthy(&(has_x)) && (xlo < 0) && (w0 >= -1000) && (xhi <= 0)) {
                    let s0 = xav_a64_sa_sh_set(so_out, 32, true);
                    if ((!al_truthy(&(fp_st))) &&
                        (al_eq(op, sym("stp-off")) || al_eq(op, sym("stp-pre"))) &&
                        ((xlo & 7) == 0)) {
                        let s1 = (if al_truthy(&(h1)) { map_put(s0, al_wrap((8000 + xlo)), 1) } else { s0 });
                        if (al_truthy(&(h2)) && (al_wrap((xlo + 8)) < 0)) {
                            map_put(s1, al_wrap((8008 + xlo)), 1)
                        } else {
                            s1
                        }
                    } else {
                        let s1 = xav_a64_sa_sh_mark_span(s0, w0, xhi);
                        if ((xlo & 7) == 0) {
                            s1
                        } else {
                            map_put(s1, al_wrap((8000 + xlo)), 1)
                        }
                    }
                } else if (al_truthy(&(has_x)) ||
                    (base == 31) ||
                    ((base >= 0) && (base < 31) && (!((spm & xav_bit(base)) == 0)))) {
                    xav_a64_sa_sh_set(so_out, 31, true)
                } else if ((base == 28) || ((base >= 0) && (base < 31) && (!((tcm & xav_bit(base)) == 0)))) {
                    xav_a64_sa_sh_set(so_out, 30, true)
                } else {
                    so_out
                }
            }
        }
    }
}

/// Mark every GPR written by generic op `ins` as shifted in `so1[395]` when its resulting provenance in `nv` is non-zero.
// local
fn xav_a64_sa_sh_gen_loop(w30: i64, nv: Vec<Val>, so: Val) -> Val {
    if (w30 == 0) {
        so
    } else {
        let r = xav_a64_first_bit(w30, 0);
        let v = xav_a64_p_get(r, al_at(nv, 0), al_at(nv, 1), al_at(nv, 2), al_at(nv, 3), al_at(nv, 4), al_at(nv, 5));
        xav_a64_sa_sh_gen_loop((w30 & al_wrap((w30 - 1))), nv, (if (v == 0) { so } else { xav_a64_sa_sh_set(so, r, true) }))
    }
}

/// Compute `(values so1 acc1 xk1)` for the `else` generic-instruction arm of `xav-a64-sa-blk-step`.
pub fn xav_a64_sa_blk_gen_post(op: Symbol, ins: Vec<Val>, imap: Vec<Val>, i: i64, is_ro: bool, sp_off: Val, sp_rel: i64, nv: Vec<Val>, st1: i64, tr1: i64, pk: i64, vb0: i64, x0k: i64, acc: Vec<Val>) -> Val {
    let st_m = ((st1 & 1023) | (if ((st1 & 2048) == 0) { 0 } else { 512 }));
    let tr_m = (if ((st1 & 2048) == 0) { tr1 } else { (tr1 | 4294967296) });
    let acc0a = (if (pk == 2) { xav_a64_sa_oc_record(acc, 1, vb0) } else { acc });
    let acc0 = (if (st_m == 0) { acc0a } else { map_put(acc0a, 5, (al_at(acc0a, 5) | st_m)) });
    let acc1 = (if (tr_m == 0) { acc0 } else { map_put(acc0, 7, xav_a64_sa_tr_or(al_at(acc0, 7), tr_m)) });
    let so0 = xav_a64_sa_step_u8idx(op, ins, sp_off, if al_truthy(&(is_ro)) {
        xav_a64_sa_step_ro_ubnd(op, ins, imap, i, sp_off, al_at(nv, 15))
    } else {
        al_at(nv, 15)
    });
    let so1 = xav_a64_sa_sh_generic(op, ins, sp_rel, al_at(nv, 9), al_at(nv, 10), sp_off, so0, nv);
    let xk1 = (if ((xav_a64_gpr_write_mask(ins) & 1) == 0) { x0k } else { -281474976710657 });
    (so1, acc1, xk1)
}

/// Track shifted-pointer state across generic `step-generic` instructions (`madd`, `fmov-xd`, `ldr-rx`, `stp-pre`, etc.).
pub fn xav_a64_sa_sh_generic(op: Symbol, ins: Vec<Val>, sp_rel: i64, spm: i64, tcm: i64, so_in: Val, so_out: Val, nv: Vec<Val>) -> Val {
    let s1 = xav_a64_sa_sh_store(op, ins, sp_rel, spm, tcm, so_in, so_out);
    let w30 = (xav_a64_gpr_write_mask(ins) & 1073741823);
    if (w30 == 0) {
        s1
    } else {
        xav_a64_sa_sh_gen_loop(w30, nv, s1)
    }
}

/// Compute `x0k` after a 1-source ALU op writing `d` from `sr` (propagating `sp-off[390]` on `mov-rr 0 1` across blocks).
pub fn xav_a64_sa_alu1_x0k(op: Symbol, d: i64, sr: Val, imap: Vec<Val>, i: i64, sp_off: Val, x0k: i64) -> i64 {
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
pub fn xav_a64_sa_ret_errk(x0k: i64, sp_off: Val) -> i64 {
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

/// Track shifted-pointer state across a memory load `(ldur-x/ldp d rb off)`: exact `[x29+off]` frame reloads check
/// per-slot `8000+off` (and overlapping aligned words, or bit 31), unknown stack checks bits 31|32, TC checks bit 30,
/// and heap loads always mark `d` shifted.
pub fn xav_a64_sa_sh_load_mem(d: Val, rb: Val, off: i64, v: i64, sp_rel: i64, spm: i64, tcm: i64, so_in: Val, so_out: Val) -> Val {
    if ((!al_truthy(&(fixnump(d)))) || (d < 0) || (d >= 30) || (v == 0)) {
        so_out
    } else {
        let sh = (if so_in.is_none() { 0 } else { al_map_get_or(so_in, 395, 0) });
        let has_x = if (rb == 29) {
            true
        } else {
            if ((rb == 31) && (sp_rel <= 0)) {
                true
            } else {
                if (!so_in.is_none()) {
                    (if al_truthy(&(fixnump(rb))) { so_in.contains_key(rb) } else { None })
                } else {
                    None
                }
            }
        };
        if al_truthy(&(has_x)) {
            let xlo = (if (rb == 29) { off } else { (if (rb == 31) { al_wrap((sp_rel + off)) } else { al_wrap((so_in.get(rb) + off)) }) });
            let w0 = (xlo & -8);
            if ((!((sh & 2147483648) == 0)) ||
                ((!so_in.is_none()) &&
                    (((xlo < 0) && (xlo >= -1000) && so_in.contains_key(al_wrap((8000 + xlo)))) ||
                        ((w0 < 0) && (w0 >= -1000) && so_in.contains_key(al_wrap((8000 + w0)))) ||
                        ((!((xlo & 7) == 0)) &&
                            (al_wrap((w0 + 8)) < 0) &&
                            (al_wrap((w0 + 8)) >= -1000) &&
                            so_in.contains_key(al_wrap((8008 + w0))))))) {
                xav_a64_sa_sh_set(so_out, d, true)
            } else {
                so_out
            }
        } else if ((rb == 31) ||
            (al_truthy(&(fixnump(rb))) && (rb >= 0) && (rb < 31) && (!((spm & xav_bit(rb)) == 0)))) {
            if (!((sh & 6442450944) == 0)) {
                xav_a64_sa_sh_set(so_out, d, true)
            } else {
                so_out
            }
        } else if ((rb == 28) ||
            (al_truthy(&(fixnump(rb))) && (rb >= 0) && (rb < 31) && (!((tcm & xav_bit(rb)) == 0)))) {
            if (!((sh & 1073741824) == 0)) {
                xav_a64_sa_sh_set(so_out, d, true)
            } else {
                so_out
            }
        } else {
            xav_a64_sa_sh_set(so_out, d, true)
        }
    }
}

/// Collect return-GPR shifted bits `0..7` for `r` in `ret-m` with both `sp-off[395]` bit `r` and non-zero provenance.
// local
fn xav_a64_sa_ret_sh_loop(r: i64, ret_m: i64, sh: i64, p0: i64, p1: i64, acc: i64) -> i64 {
    if (r >= 8) {
        acc
    } else {
        let rb = xav_bit(r);
        let hit = (
            (!((ret_m & rb) == 0)) &&
            ((!((sh & rb) == 0)) && (!(xav_a64_p_get(r, p0, p1, 0, 0, 0, 0) == 0)))
        );
        xav_a64_sa_ret_sh_loop(al_wrap((r + 1)), ret_m, sh, p0, p1, (if al_truthy(&(hit)) { (acc | rb) } else { acc }))
    }
}

/// Compute `sv[8]` bits `40..48` (`ret-sh-gpr` + `ret-sh-tc`) for a `ret` instruction.
pub fn xav_a64_sa_ret_sh_bits(p0: i64, p1: i64, tc: Val, sp_off: Val, ret_m: i64) -> i64 {
    let sh = (if sp_off.is_none() { 0 } else { al_map_get_or(sp_off, 395, 0) });
    if (sh == 0) {
        0
    } else {
        let g = xav_a64_sa_ret_sh_loop(0, ret_m, sh, p0, p1, 0);
        let tcb = (if ((!((sh & 1073741824) == 0)) && (!(xav_a64_sa_tc_out(tc) == 0))) { 256 } else { 0 });
        al_wrap(((g | tcb) << 40))
    }
}

/// OR `bits` into `acc[8]` when non-zero (returns `acc` unchanged when `bits == 0`).
pub fn xav_a64_sa_acc_sh(acc: Vec<Val>, bits: i64) -> Vec<Val> {
    if (bits == 0) {
        acc
    } else {
        map_put(acc, 8, (al_at(acc, 8) | bits))
    }
}

/// Loop over return GPRs `0..7` marking `r` shifted when callee shifted `x_r` or returned a caller-shifted input.
// local
fn xav_a64_sa_call_ret_sh_loop(r: i64, rsh: i64, sh_in: i64, g0: i64, g1: i64, np0: i64, np1: i64, acc: i64) -> i64 {
    if (r >= 8) {
        acc
    } else {
        let rb = xav_bit(r);
        let npr = xav_a64_p_get(r, np0, np1, 0, 0, 0, 0);
        let hit = if (!(npr == 0)) {
            if (!((rsh & rb) == 0)) {
                true
            } else {
                {
                    let dep = if (r < 5) {
                        ((g0 >> (al_wrap((r * 10)) & 63)) & 1023)
                    } else {
                        ((g1 >> (al_wrap((al_wrap((r - 5)) * 10)) & 63)) & 1023)
                    };
                    (!((dep & sh_in) == 0))
                }
            }
        } else {
            None
        };
        xav_a64_sa_call_ret_sh_loop(al_wrap((r + 1)), rsh, sh_in, g0, g1, np0, np1, (if al_truthy(&(hit)) { (acc | rb) } else { acc }))
    }
}

/// Compute 9-bit post-call shifted mask (`0..7` = return GPRs, bit `8` = TC-out) across a direct, tail, or `rt_*` call.
pub fn xav_a64_sa_call_ret_sh(sv: Val, rt_pm: i64, sp_off: Val, np0: i64, np1: i64, ntc: Val) -> i64 {
    if (!vecp(sv)) {
        if ((!(rt_pm == 0)) && (!((np0 & 4095) == 0))) {
            1
        } else {
            0
        }
    } else {
        let sh0 = (if sp_off.is_none() { 0 } else { al_map_get_or(sp_off, 395, 0) });
        let sh_in = ((sh0 & 255) | (if ((sh0 & 1073741824) == 0) { 0 } else { 768 }));
        let rsh = (if (sv.len() >= 9) { ((al_at(sv, 8) >> 40) & 511) } else { 0 });
        if ((rsh == 0) && (sh_in == 0)) {
            0
        } else {
            let g = xav_a64_sa_call_ret_sh_loop(0, rsh, sh_in, al_at(sv, 1), al_at(sv, 2), np0, np1, 0);
            let tco_dep = ((al_at(sv, 5) >> 10) & 1023);
            let tcb = if ((!(xav_a64_sa_tc_out(ntc) == 0)) && ((!((rsh & 256) == 0)) || (!((tco_dep & sh_in) == 0)))) {
                256
            } else {
                0
            };
            (g | tcb)
        }
    }
}

/// Apply 9-bit post-call shifted mask `out-sh` into `so[395]` (bits `0..7` directly; bit `8` sets spilled-shift bit 30).
pub fn xav_a64_sa_sh_apply_call(so: Val, out_sh: i64) -> Val {
    if (out_sh == 0) {
        so
    } else {
        let m = ((out_sh & 255) | (if ((out_sh & 256) == 0) { 0 } else { 1073741824 }));
        let cur = (if so.is_none() { 0 } else { al_map_get_or(so, 395, 0) });
        let nv = (cur | m);
        if (nv == cur) {
            so
        } else {
            map_put((if so.is_none() { HashMap::new() } else { so }), 395, nv)
        }
    }
}

/// Classify whether `(ldur-x d rb off)` cleanly reads a string length (`1`) or guarded tag-5 vector length (`2`), else `0`.
/// Rejects shifted bases (`sp-off[395]`), frame/TC bases, and locally generated non-object static addresses (`v0 & 1024`).
pub fn xav_a64_sa_str_len_ld_k(op: Symbol, off: i64, rb: Val, v0: i64, xlens: XaiStrIntMap, spm: i64, tcm: i64, sp_off: Val, imap: Vec<Val>, idx: i64) -> i64 {
    if (!(al_eq(op, sym("ldur-x")) &&
        al_truthy(&(fixnump(rb))) &&
        (rb >= 0) &&
        (rb < 28) &&
        (((spm | tcm) & xav_bit(rb)) == 0) &&
        (sp_off.is_none() || (!sp_off.contains_key(rb))) &&
        (!(al_truthy(&(xav_a64_sa_reg_shifted_p(sp_off, rb))))))) {
        0
    } else {
        let gen_p = (!((v0 & 1024) == 0));
        let bc = (if sp_off.is_none() { 0 } else { al_map_get_or(sp_off, al_wrap((300 + rb)), 0) });
        if ((off == 6) &&
            (xlens.len() > 0) &&
            ((!al_truthy(&(gen_p))) || al_truthy(&(xav_a64_sa_str_base_mark_p(bc))))) {
            1
        } else if ((off == 3) &&
            (idx > 5) &&
            al_truthy(&(xav_a64_sa_vec_len_guard_p(
                imap,
                al_wrap((idx - 1)),
                (if (al_wrap((idx - 24)) > 0) { al_wrap((idx - 24)) } else { 0 }),
                rb,
                None
            ))) &&
            ((!al_truthy(&(gen_p))) || al_truthy(&(xav_a64_sa_vec_base_mark_p(bc))))) {
            2
        } else {
            0
        }
    }
}

/// Record object-cleansed parameter bits (`1`: `oc-str` bits 0..9; `2`: `oc-vec` bits 10..19) into summary slot `acc[8]`.
pub fn xav_a64_sa_oc_record(acc: Vec<Val>, oc_k: i64, v0: i64) -> Vec<Val> {
    let p = (v0 & 1023);
    if ((oc_k == 0) || (p == 0)) {
        acc
    } else {
        let bits = (if (oc_k == 1) { p } else { al_wrap((p << 10)) });
        map_put(acc, 8, (al_at(acc, 8) | bits))
    }
}

/// Union all 10-bit parameter dependency lanes packed in summary words `w0` (lanes 0..4) and `w1` (lanes 5..7).
pub fn xav_a64_sa_sum_p10_union(w0: i64, w1: i64) -> i64 {
    let a = ((w0 & 1023) | (((w0 >> 10) & 1023) | (((w0 >> 20) & 1023) | (((w0 >> 30) & 1023) | ((w0 >> 40) & 1023)))));
    let b = ((w1 & 1023) | (((w1 >> 10) & 1023) | ((w1 >> 20) & 1023)));
    (a | b)
}

/// Finalize `res[8]` using the no-cleansing probe summary `rno`, keeping only `oc` params reaching a store or return.
pub fn xav_a64_sa_finalize_oc(res: Vec<Val>, rno: Vec<Val>) -> Vec<Val> {
    let oc0 = al_at(res, 8);
    let oc_s = (oc0 & 1023);
    let oc_v = ((oc0 >> 10) & 1023);
    let oc_all = (oc_s | oc_v);
    let rsh = (oc0 & 561850441793536);
    let oc_wr = ((al_at(rno, 5) & 1023) & oc_all);
    let ret_g = xav_a64_sa_sum_p10_union(al_at(rno, 1), al_at(rno, 2));
    let ret_f = (xav_a64_sa_sum_p10_union(al_at(rno, 3), al_at(rno, 4)) | ((al_at(rno, 5) >> 20) & 1023));
    let ret_tc = ((al_at(rno, 5) >> 10) & 1023);
    let oc_ret = ((ret_g | (ret_f | ret_tc)) & oc_all);
    let keep = (oc_wr | oc_ret);
    let rfp = (if ((ret_f & oc_all) == 0) { 0 } else { 562949953421312 });
    let rtc = (if ((ret_tc & oc_all) == 0) { 0 } else { 1125899906842624 });
    let oc1 = ((oc_s & keep) | (al_wrap(((oc_v & keep) << 10)) | (al_wrap((oc_wr << 20)) | (al_wrap((oc_ret << 30)) | (rsh | (rfp | rtc))))));
    if (oc1 == oc0) {
        res
    } else {
        map_put(res, 8, oc1)
    }
}

/// Fold `oc` from callee `sv[8]` across caller args `k..7` in summary pass, returning `(values bwr bret ns nv)`.
// local
fn xav_a64_sa_call_oc_loop(k: i64, oc_s: i64, oc_v: i64, oc_wr: i64, oc_ret: i64, p0: i64, p1: i64, sp_off: Val, no_oc: bool, bwr: i64, bret: i64, ns: i64, nv: i64) -> (i64, i64, i64, i64) {
    if (k >= 8) {
        (bwr, bret, ns, nv)
    } else {
        let kb = xav_bit(k);
        let in_s = (!((oc_s & kb) == 0));
        let in_v = (!((oc_v & kb) == 0));
        let in_wr = (!((oc_wr & kb) == 0));
        let in_ret = (!((oc_ret & kb) == 0));
        if (!((al_truthy(&(in_s)) || al_truthy(&(in_v))) && (al_truthy(&(in_wr)) || al_truthy(&(in_ret))))) {
            xav_a64_sa_call_oc_loop(al_wrap((k + 1)), oc_s, oc_v, oc_wr, oc_ret, p0, p1, sp_off, no_oc, bwr, bret, ns, nv)
        } else {
            let pk = xav_a64_p_get(k, p0, p1, 0, 0, 0, 0);
            let p10 = (pk & 1023);
            let gen_p = (!((pk & 1024) == 0));
            let ck = (if sp_off.is_none() { 0 } else { al_map_get_or(sp_off, al_wrap((300 + k)), 0) });
            let gen_bad = if al_truthy(&(gen_p)) {
                al_or(
                    (if al_truthy(&(in_s)) { (!al_truthy(&(xav_a64_sa_str_base_mark_p(ck)))) } else { None }),
                    || (if al_truthy(&(in_v)) { (!al_truthy(&(xav_a64_sa_vec_base_mark_p(ck)))) } else { None })
                )
            } else {
                None
            };
            let sh_p = if (!(p10 == 0)) {
                (if al_truthy(&(no_oc)) { no_oc } else { xav_a64_sa_reg_shifted_p(sp_off, k) })
            } else {
                None
            };
            let bk = ((if al_truthy(&(gen_bad)) { 1024 } else { 0 }) | (if al_truthy(&(sh_p)) { p10 } else { 0 }));
            let bwr1 = (if al_truthy(&(in_wr)) { (bwr | (bk & 1023)) } else { bwr });
            let bret1 = (if al_truthy(&(in_ret)) { (bret | bk) } else { bret });
            let ns1 = if ((!al_truthy(&(no_oc))) && al_truthy(&(in_s)) && (!al_truthy(&(sh_p)))) {
                (ns | p10)
            } else {
                ns
            };
            let nv1 = if ((!al_truthy(&(no_oc))) && al_truthy(&(in_v)) && (!al_truthy(&(sh_p)))) {
                (nv | p10)
            } else {
                nv
            };
            xav_a64_sa_call_oc_loop(al_wrap((k + 1)), oc_s, oc_v, oc_wr, oc_ret, p0, p1, sp_off, no_oc, bwr1, bret1, ns1, nv1)
        }
    }
}

/// Propagate callee `sv[8]` object-cleansing contract in summary pass, scoping store/return taint strictly to `oc-wr`/`oc-ret`.
pub fn xav_a64_sa_call_oc(sv: Val, p0: i64, p1: i64, fp0: i64, fp1: i64, fph: i64, tc: Val, sp_off: Val, np0: i64, np1: i64, nfp0: i64, nfp1: i64, ntc: Val, no_oc: bool, acc: Vec<Val>) -> (i64, i64, i64, i64, Option<(XaiIntIntMap, i64)>, Vec<Val>) {
    if (!(vecp(sv) && (sv.len() >= 9) && (!((al_at(sv, 8) & 1048575) == 0)))) {
        (np0, np1, nfp0, nfp1, ntc, acc)
    } else {
        let oc = al_at(sv, 8);
        let oc_s = (oc & 1023);
        let oc_v = ((oc >> 10) & 1023);
        let oc_wr = ((oc >> 20) & 1023);
        let oc_ret = ((oc >> 30) & 1023);
        let oc_eff = (oc_wr | oc_ret);
        if (oc_eff == 0) {
            (np0, np1, nfp0, nfp1, ntc, acc)
        } else {
            let (bwr0, bret0, ns0, nv0) = xav_a64_sa_call_oc_loop(0, oc_s, oc_v, oc_wr, oc_ret, p0, p1, sp_off, no_oc, 0, 0, 0, 0);
            let fp_in = if ((!((oc_eff & 256) == 0)) && ((!(fp0 == 0)) || (!(fp1 == 0)) || (!(fph == 0)))) {
                xav_a64_fp_caller_union(fp0, fp1, fph)
            } else {
                0
            };
            let tc_in = (if (!((oc_eff & 512) == 0)) { xav_a64_sa_tc_out(tc) } else { 0 });
            let tc_p10 = (tc_in & 1023);
            let tc_sh = if (!(tc_p10 == 0)) {
                if al_truthy(&(no_oc)) {
                    no_oc
                } else {
                    ((!sp_off.is_none()) && (!((al_map_get_or(sp_off, 395, 0) & 1073741824) == 0)))
                }
            } else {
                None
            };
            let tc_bad = ((tc_in & 1024) | (if al_truthy(&(tc_sh)) { tc_p10 } else { 0 }));
            let ns = if ((!al_truthy(&(no_oc))) && (!al_truthy(&(tc_sh))) && (!((oc_s & 512) == 0))) {
                (ns0 | tc_p10)
            } else {
                ns0
            };
            let nv = if ((!al_truthy(&(no_oc))) && (!al_truthy(&(tc_sh))) && (!((oc_v & 512) == 0))) {
                (nv0 | tc_p10)
            } else {
                nv0
            };
            let bwr = (bwr0 | ((if ((oc_wr & 256) == 0) { 0 } else { (fp_in & 1023) }) | (if ((oc_wr & 512) == 0) { 0 } else { (tc_bad & 1023) })));
            let bret = (bret0 | ((if ((oc_ret & 256) == 0) { 0 } else { fp_in }) | (if ((oc_ret & 512) == 0) { 0 } else { tc_bad })));
            let p5 = if (bret == 0) {
                0
            } else {
                (bret | (al_wrap((bret << 12)) | (al_wrap((bret << 24)) | (al_wrap((bret << 36)) | al_wrap((bret << 48))))))
            };
            let p3 = (if (bret == 0) { 0 } else { (bret | (al_wrap((bret << 12)) | al_wrap((bret << 24)))) });
            let t0 = (if (bret == 0) { np0 } else { (np0 | p5) });
            let t1 = (if (bret == 0) { np1 } else { (np1 | p3) });
            let tfp0 = (if ((!(bret == 0)) && (!((oc & 562949953421312) == 0))) { (nfp0 | p5) } else { nfp0 });
            let tfp1 = (if ((!(bret == 0)) && (!((oc & 562949953421312) == 0))) { (nfp1 | p3) } else { nfp1 });
            let ttc = if ((!(bret == 0)) && (!((oc & 1125899906842624) == 0))) {
                xav_a64_sa_tc_or_unk(ntc, bret)
            } else {
                ntc
            };
            let acc0 = (if (bwr == 0) { acc } else { map_put(acc, 5, (al_at(acc, 5) | bwr)) });
            let noc = (if al_truthy(&(no_oc)) { 0 } else { (ns | al_wrap((nv << 10))) });
            let acc1 = (if (noc == 0) { acc0 } else { map_put(acc0, 8, (al_at(acc0, 8) | noc)) });
            (t0, t1, tfp0, tfp1, ttc, acc1)
        }
    }
}

/// Compute bitmask of caller inputs `0..9` violating callee `sv[8]` unshifted static-object cleansing contract in main pass.
// local
fn xav_a64_sa_oc_bad_loop(k: i64, sa8: i64, oc_s: i64, oc_v: i64, consts: XaiIntIntMap, bad: i64) -> i64 {
    if (k >= 8) {
        bad
    } else {
        let kb = xav_bit(k);
        if ((sa8 & kb) == 0) {
            xav_a64_sa_oc_bad_loop(al_wrap((k + 1)), sa8, oc_s, oc_v, consts, bad)
        } else {
            let ck = al_map_get_or(consts, k, 0);
            let fail = (
                ((!((oc_s & kb) == 0)) && (!al_truthy(&(xav_a64_sa_str_base_mark_p(ck))))) ||
                ((!((oc_v & kb) == 0)) && (!al_truthy(&(xav_a64_sa_vec_base_mark_p(ck)))))
            );
            xav_a64_sa_oc_bad_loop(al_wrap((k + 1)), sa8, oc_s, oc_v, consts, (if al_truthy(&(fail)) { (bad | kb) } else { bad }))
        }
    }
}

/// Non-zero mask of caller inputs violating `sv[8]` object-cleansing contract (0 when satisfied or `sv[8] == 0`).
pub fn xav_a64_sa_oc_bad_mask(sv: Val, st: Vec<Val>, sa8: i64, fsa: i64, tcin: i64) -> i64 {
    if (!(vecp(sv) && (sv.len() >= 9) && (!((al_at(sv, 8) & 1048575) == 0)))) {
        0
    } else {
        let oc = al_at(sv, 8);
        let oc_s = (oc & 1023);
        let oc_v = ((oc >> 10) & 1023);
        let oc_all = (oc_s | oc_v);
        let b0 = xav_a64_sa_oc_bad_loop(0, sa8, oc_s, oc_v, al_at(st, 13), 0);
        let b1 = (if ((!(fsa == 0)) && (!((oc_all & 256) == 0))) { (b0 | 256) } else { b0 });
        if ((!(tcin == 0)) && (!((oc_all & 512) == 0))) {
            (b1 | 512)
        } else {
            b1
        }
    }
}

/// Effective store-sink mask of `sv` in `xav-a64-sa-param-store-err`: adds `oc` violation bits strictly within `oc-wr`.
pub fn xav_a64_sa_oc_hit(sv: Val, st: Vec<Val>, sa8: i64, fsa: i64, tcin_oc: i64, hit0: i64) -> i64 {
    if (!(hit0 == 0)) {
        hit0
    } else {
        let oc_w = (if (vecp(sv) && (sv.len() >= 9)) { ((al_at(sv, 8) >> 20) & 1023) } else { 0 });
        if (oc_w == 0) {
            0
        } else {
            (xav_a64_sa_oc_bad_mask(sv, st, sa8, fsa, tcin_oc) & oc_w)
        }
    }
}

/// Fail-closed return taint override for `xav-a64-call-sa-pack` when caller violates an `oc-ret` lane of callee `sv[8]`.
pub fn xav_a64_sa_oc_pack(sv: Val, st: Vec<Val>, sa8: i64, fsa: i64, tcin: i64, pack: i64) -> i64 {
    if (!(vecp(sv) && (sv.len() >= 9))) {
        pack
    } else {
        let oc = al_at(sv, 8);
        let oc_ret = ((oc >> 30) & 1023);
        if (oc_ret == 0) {
            pack
        } else {
            let tcin1 = if ((!((oc_ret & 512) == 0)) && al_truthy(&(xav_a64_tcf_has_sa_p(al_at(st, 24))))) {
                512
            } else {
                tcin
            };
            if ((xav_a64_sa_oc_bad_mask(sv, st, sa8, fsa, tcin1) & oc_ret) == 0) {
                pack
            } else {
                let fp_b = (if ((oc & 562949953421312) == 0) { 0 } else { al_wrap((4294902015 << 8)) });
                let tc_b = (if ((oc & 1125899906842624) == 0) { 0 } else { 1099511627776 });
                ((pack & 1152914907537080319) | (255 | (fp_b | tc_b)))
            }
        }
    }
}

/// Additional indirect-call `clo-stin` bits for an address-taken function `nv` whose `oc` params can reach a store.
pub fn xav_a64_sa_oc_ataken_stin(nv: Vec<Val>) -> i64 {
    if (nv.len() >= 9) {
        ((al_at(nv, 8) >> 20) & 1023)
    } else {
        0
    }
}

/// Preserve unshifted `xstr_*` (`-281474976720000`) or vec-object (`-281474976710669`) base marker across CFG merges
/// whenever every tainted incoming edge holds a matching unshifted base marker (clean edges `sa == 0` hold non-static values).
// local
fn xav_a64_merge_oc_loop(m: i64, saa: i64, sab: i64, ca: XaiIntIntMap, cb: XaiIntIntMap, acc: XaiIntIntMap) -> XaiIntIntMap {
    if (m == 0) {
        acc
    } else {
        let r = xav_a64_first_bit(m, 0);
        let m1 = (m & al_wrap((m - 1)));
        if acc.contains_key(r) {
            xav_a64_merge_oc_loop(m1, saa, sab, ca, cb, acc)
        } else {
            let rb = xav_bit(r);
            let ac = ((saa & rb) == 0);
            let bc = ((sab & rb) == 0);
            let va = al_map_get_or(ca, r, 0);
            let vb = al_map_get_or(cb, r, 0);
            let nv = (if ((al_truthy(&(ac)) || al_truthy(&(xav_a64_sa_str_base_mark_p(va)))) &&
                (al_truthy(&(bc)) || al_truthy(&(xav_a64_sa_str_base_mark_p(vb))))) { -281474976720000 } else { (if ((al_truthy(&(ac)) || al_truthy(&(xav_a64_sa_vec_base_mark_p(va)))) &&
                (al_truthy(&(bc)) || al_truthy(&(xav_a64_sa_vec_base_mark_p(vb))))) { -281474976710669 } else { 0 }) });
            xav_a64_merge_oc_loop(m1, saa, sab, ca, cb, (if (nv == 0) { acc } else { map_put(acc, r, nv) }))
        }
    }
}

/// Merge unshifted static-object base markers into `consts` for tainted registers whose paths are all clean or valid base markers.
pub fn xav_a64_merge_oc_consts(c: XaiIntIntMap, ca: XaiIntIntMap, cb: XaiIntIntMap, sa_a: i64, sa_b: i64) -> XaiIntIntMap {
    let saa = ((sa_a & 1073741823) | (sa_a >> 30));
    let sab = ((sa_b & 1073741823) | (sa_b >> 30));
    let m = (saa | sab);
    if (m == 0) {
        c
    } else {
        xav_a64_merge_oc_loop(m, saa, sab, ca, cb, c)
    }
}

/// Additional indirect-call `clo-gen` bits for an address-taken function `nv` whose `oc` params can reach a return.
pub fn xav_a64_sa_oc_ataken_gen(nv: Vec<Val>) -> i64 {
    let oc = (if (nv.len() >= 9) { al_at(nv, 8) } else { 0 });
    let oc_ret = ((oc >> 30) & 1023);
    if (oc_ret == 0) {
        0
    } else {
        (255 | ((if ((oc & 562949953421312) == 0) { 0 } else { al_wrap((4294902015 << 8)) }) | (if ((oc & 1125899906842624) == 0) { 0 } else { 1099511627776 })))
    }
}

/// Find the single `(lbl Lbody)` immediately above `idx` (within 6 insts, no call/branch/write to `didx`), returning `(values pos lbl)` or `(values -1 nil)`.
// local
fn xav_a64_bcs_bce_find_lbl(imap: Vec<Val>, j: i64, lim: i64, didx: i64) -> Val {
    if (j < lim) {
        (-1, None)
    } else {
        let ins = al_at(imap, j);
        let op = head(ins);
        if al_eq(op, sym("lbl")) {
            (j, xav_i1(ins))
        } else if al_truthy(&({
            let __xar_case_k = op;
            if __xar_case_k == sym("bl") || __xar_case_k == sym("blr") || __xar_case_k == sym("b") || __xar_case_k == sym("b-far") || __xar_case_k == sym("bcond") || __xar_case_k == sym("bcond-far") || __xar_case_k == sym("cbz") || __xar_case_k == sym("cbz-far") || __xar_case_k == sym("cbnz") || __xar_case_k == sym("cbnz-far") || __xar_case_k == sym("tbz") || __xar_case_k == sym("tbz-far") || __xar_case_k == sym("tbnz") || __xar_case_k == sym("tbnz-far") || __xar_case_k == sym("ret") || __xar_case_k == sym("br") || __xar_case_k == sym("brk") {
                true
            } else {
                None
            }
        })) {
            (-1, None)
        } else if (!((xav_a64_gpr_write_mask(ins) & xav_bit(didx)) == 0)) {
            (-1, None)
        } else {
            xav_a64_bcs_bce_find_lbl(imap, al_wrap((j - 1)), lim, didx)
        }
    }
}

/// True when any instruction in `imap[i..n)` reads `x29` or `sp` (`x31`) as a value operand outside prologue/epilogue
/// (`stp-pre 29 30 31 _`, `mov-rr 29 31`, `mov-rr 31 29`, `add-i/sub-i 31 31 _`), flag-only compares, or dead trap args.
// local
fn xav_a64_bcs_frame_esc_p(imap: Vec<Val>, i: i64, n: i64) -> bool {
    if (i >= n) {
        None
    } else {
        let ins = al_at(imap, i);
        let op = head(ins);
        let vrm = xav_a64_gpr_val_read_mask(ins);
        if ((vrm & 2684354560) == 0) {
            xav_a64_bcs_frame_esc_p(imap, al_wrap((i + 1)), n)
        } else {
            let safe = if (al_eq(op, sym("stp-pre")) &&
                    (xav_i1(ins) == 29) &&
                    (xav_i2(ins) == 30) &&
                    (xav_i3(ins) == 31) &&
                    (al_wrap((i + 1)) < n) &&
                    (al_at(imap, al_wrap((i + 1))) == vec![sym("mov-rr"), 29, 31])) {
                true
            } else {
                if (ins == vec![sym("mov-rr"), 29, 31]) {
                    true
                } else {
                    if (ins == vec![sym("mov-rr"), 31, 29]) {
                        true
                    } else {
                        al_or(
                            if al_truthy(&({
                                    let __xar_case_k = op;
                                    if __xar_case_k == sym("add-i") || __xar_case_k == sym("sub-i") || __xar_case_k == sym("add-i12") || __xar_case_k == sym("sub-i12") {
                                        true
                                    } else {
                                        None
                                    }
                                })) {
                                ((xav_i1(ins) == 31) && (xav_i2(ins) == 31))
                            } else {
                                None
                            },
                            || al_or(
                                {
                                    let __xar_case_k = op;
                                    if __xar_case_k == sym("cmp-r") || __xar_case_k == sym("cmp-sp") || __xar_case_k == sym("cmp-i") || __xar_case_k == sym("cmp-i12") || __xar_case_k == sym("cmn-i") || __xar_case_k == sym("cmn-i12") || __xar_case_k == sym("ccmp-i") || __xar_case_k == sym("tst-r") || __xar_case_k == sym("tst-r-lsl") || __xar_case_k == sym("tst-r-lsr") || __xar_case_k == sym("tst-r-asr") || __xar_case_k == sym("tst-bm") || __xar_case_k == sym("tst-bm0") {
                                        true
                                    } else {
                                        None
                                    }
                                },
                                || if al_eq(op, sym("mov-rr")) {
                                    if (xav_i2(ins) == 31) {
                                        if (al_wrap((i + 1)) < n) {
                                            if al_eq(head(al_at(imap, al_wrap((i + 1)))), sym("bl")) {
                                                xav_a64_trap_lbl_p(xav_i1(al_at(imap, al_wrap((i + 1)))))
                                            } else {
                                                None
                                            }
                                        } else {
                                            None
                                        }
                                    } else {
                                        None
                                    }
                                } else {
                                    None
                                }
                            )
                        )
                    }
                }
            };
            if al_truthy(&(safe)) {
                xav_a64_bcs_frame_esc_p(imap, al_wrap((i + 1)), n)
            } else {
                true
            }
        }
    }
}

/// True when `ins` may overwrite frame slot `[x29 + off .. x29 + off + 8)` (via `x29` write/overlap or any `sp`-based store).
// local
fn xav_a64_bcs_slot_clob_p(ins: Vec<Val>, off: i64) -> bool {
    if (!((xav_a64_gpr_write_mask(ins) & 536870912) == 0)) {
        true
    } else {
        let db = xav_a64_dyn_store_base(ins);
        if (db >= 0) {
            ((db == 29) || (db == 31))
        } else {
            let (is_st, base, lo, hi) = xav_a64_store_span(ins);
            if al_truthy(&(is_st)) {
                ((base == 31) || ((base == 29) && ((lo < al_wrap((off + 8))) && (hi > off))))
            } else {
                None
            }
        }
    }
}

/// True when `ins` neither performs an indirect branch/call nor overwrites `rstr` (or `[x29 + ssl]` when `ssl < 0`).
// local
fn xav_a64_bcs_bce_rstr_ok_p(ins: Vec<Val>, rstr: i64, ssl: i64) -> bool {
    let op = head(ins);
    if (!(al_eq(op, sym("br")))) {
        if (!(al_eq(op, sym("blr")))) {
            if (ssl < 0) {
                (!(al_truthy(&(xav_a64_bcs_slot_clob_p(ins, ssl)))))
            } else {
                ((xav_a64_gpr_write_mask(ins) & xav_bit(rstr)) == 0)
            }
        } else {
            None
        }
    } else {
        None
    }
}

/// True when every branch in `imap[i..n)` targeting `lbl` originates within one `(lo . hi)` interval in `ranges`.
// local
fn xav_a64_bcs_bce_in_ranges_p(p: i64, ranges: Vec<Val>) -> bool {
    if ranges.is_none() {
        None
    } else if ((p >= head(head(ranges))) && (p < tail(head(ranges)))) {
        true
    } else {
        xav_a64_bcs_bce_in_ranges_p(p, tail(ranges))
    }
}

/// Scan `imap[i..n)` ensuring every branch targeting `lbl` comes from an interval in `ranges` (zero direct/indirect side-entry).
// local
fn xav_a64_bcs_bce_lbl_closed_p(imap: Vec<Val>, i: i64, n: i64, lbl: Val, ranges: Vec<Val>, l2b: XaiStrIntMap, ind_blks: (Val, Val)) -> bool {
    if ((i == 0) &&
        al_truthy(&(xav_a64_bcs_ind_hit_p(imap, xav_lbl_key(lbl).to_string(), l2b, ind_blks)))) {
        None
    } else if (i >= n) {
        true
    } else {
        let ins = al_at(imap, i);
        let op = head(ins);
        let tg = {
            let __xar_case_k = op;
            if __xar_case_k == sym("b") || __xar_case_k == sym("b-far") {
                xav_i1(ins)
            } else if __xar_case_k == sym("bcond") || __xar_case_k == sym("bcond-far") || __xar_case_k == sym("cbz") || __xar_case_k == sym("cbz-far") || __xar_case_k == sym("cbnz") || __xar_case_k == sym("cbnz-far") {
                xav_i2(ins)
            } else if __xar_case_k == sym("tbz") || __xar_case_k == sym("tbz-far") || __xar_case_k == sym("tbnz") || __xar_case_k == sym("tbnz-far") {
                xav_i3(ins)
            } else {
                None
            }
        };
        if ((!tg.is_none()) && (tg == lbl) && (!(al_truthy(&(xav_a64_bcs_bce_in_ranges_p(i, ranges)))))) {
            None
        } else {
            xav_a64_bcs_bce_lbl_closed_p(imap, al_wrap((i + 1)), n, lbl, ranges, l2b, ind_blks)
        }
    }
}

/// Scan straight-line backward `imap[j..lim)` from `(ldur-x rl oreg 6)` for exact `(mov-rr rstr oreg)` with no label,
/// call, branch, or intervening write to `rstr` or `oreg`.
// local
fn xav_a64_bcs_bce_mov_oreg_p(imap: Vec<Val>, j: i64, lim: i64, rstr: i64, oreg: i64) -> bool {
    if (j < lim) {
        None
    } else {
        let ins = al_at(imap, j);
        let op = head(ins);
        if (ins == vec![sym("mov-rr"), rstr, oreg]) {
            true
        } else if al_truthy(&({
            let __xar_case_k = op;
            if __xar_case_k == sym("lbl") || __xar_case_k == sym("bl") || __xar_case_k == sym("blr") || __xar_case_k == sym("b") || __xar_case_k == sym("b-far") || __xar_case_k == sym("bcond") || __xar_case_k == sym("bcond-far") || __xar_case_k == sym("cbz") || __xar_case_k == sym("cbz-far") || __xar_case_k == sym("cbnz") || __xar_case_k == sym("cbnz-far") || __xar_case_k == sym("tbz") || __xar_case_k == sym("tbz-far") || __xar_case_k == sym("tbnz") || __xar_case_k == sym("tbnz-far") || __xar_case_k == sym("ret") || __xar_case_k == sym("br") || __xar_case_k == sym("brk") {
                true
            } else {
                None
            }
        })) {
            None
        } else if (!((xav_a64_gpr_write_mask(ins) & (xav_bit(rstr) | xav_bit(oreg))) == 0)) {
            None
        } else {
            xav_a64_bcs_bce_mov_oreg_p(imap, al_wrap((j - 1)), lim, rstr, oreg)
        }
    }
}

/// Scan straight-line backward `imap[j..lim)` from `(ldur-x/ldp-off iv-t 29 off)` for an unchanged save of `iv-t` to
/// `[x29 + off]`, returning the save index or `-1`.
// local
fn xav_a64_bcs_bce_find_save(imap: Vec<Val>, j: i64, lim: i64, iv_t: i64, off: i64, rstr: i64, ssl: i64) -> i64 {
    if (j < lim) {
        -1
    } else {
        let ins = al_at(imap, j);
        let op = head(ins);
        if (!(al_truthy(&(xav_a64_bcs_bce_rstr_ok_p(ins, rstr, ssl))))) {
            -1
        } else if ((al_eq(op, sym("stur-x")) || al_eq(op, sym("str-x"))) &&
            (xav_i2(ins) == 29) &&
            (xav_i3(ins) == off)) {
            if (xav_i1(ins) == iv_t) {
                j
            } else {
                -1
            }
        } else if (al_eq(op, sym("stp-off")) && (xav_i3(ins) == 29) && al_truthy(&(fixnump(xav_i4(ins))))) {
            let o0 = al_wrap((8 * xav_i4(ins)));
            if (o0 == off) {
                if (xav_i1(ins) == iv_t) {
                    j
                } else {
                    -1
                }
            } else if (al_wrap((o0 + 8)) == off) {
                if (xav_i2(ins) == iv_t) {
                    j
                } else {
                    -1
                }
            } else {
                xav_a64_bcs_bce_find_save(imap, al_wrap((j - 1)), lim, iv_t, off, rstr, ssl)
            }
        } else if al_truthy(&(xav_a64_bcs_slot_clob_p(ins, off))) {
            -1
        } else if al_truthy(&({
            let __xar_case_k = op;
            if __xar_case_k == sym("lbl") || __xar_case_k == sym("b") || __xar_case_k == sym("b-far") || __xar_case_k == sym("bcond") || __xar_case_k == sym("bcond-far") || __xar_case_k == sym("cbz") || __xar_case_k == sym("cbz-far") || __xar_case_k == sym("cbnz") || __xar_case_k == sym("cbnz-far") || __xar_case_k == sym("tbz") || __xar_case_k == sym("tbz-far") || __xar_case_k == sym("tbnz") || __xar_case_k == sym("tbnz-far") || __xar_case_k == sym("ret") || __xar_case_k == sym("br") || __xar_case_k == sym("brk") {
                true
            } else {
                None
            }
        })) {
            -1
        } else {
            xav_a64_bcs_bce_find_save(imap, al_wrap((j - 1)), lim, iv_t, off, rstr, ssl)
        }
    }
}

/// Scan backward `imap[j..lim)` from a cold backedge's `(add-i iv-t iv-t 8)` to its starting `(lbl Lc)`, ensuring no
/// fallthrough into `Lc`, no `rstr`/`ssl` write, no `br`/`blr`, and no `iv-t` write except verified spill-across-call.
// local
fn xav_a64_bcs_bce_cold_prefix(imap: Vec<Val>, j: i64, lim: i64, iv_t: i64, rstr: i64, ssl: i64, fesc: bool) -> i64 {
    if (j < lim) {
        -1
    } else {
        let ins = al_at(imap, j);
        let op = head(ins);
        if al_eq(op, sym("lbl")) {
            if ((j >= 1) &&
                al_truthy(&({
                    let __xar_case_k = head(al_at(imap, al_wrap((j - 1))));
                    if __xar_case_k == sym("b") || __xar_case_k == sym("b-far") || __xar_case_k == sym("ret") || __xar_case_k == sym("br") || __xar_case_k == sym("brk") {
                        true
                    } else {
                        None
                    }
                }))) {
                j
            } else {
                -1
            }
        } else if al_truthy(&({
            let __xar_case_k = op;
            if __xar_case_k == sym("b") || __xar_case_k == sym("b-far") || __xar_case_k == sym("ret") || __xar_case_k == sym("br") || __xar_case_k == sym("brk") || __xar_case_k == sym("blr") {
                true
            } else {
                None
            }
        })) {
            -1
        } else if (!(al_truthy(&(xav_a64_bcs_bce_rstr_ok_p(ins, rstr, ssl))))) {
            -1
        } else if ((xav_a64_gpr_write_mask(ins) & xav_bit(iv_t)) == 0) {
            xav_a64_bcs_bce_cold_prefix(imap, al_wrap((j - 1)), lim, iv_t, rstr, ssl, fesc)
        } else if ((!al_truthy(&(fesc))) &&
            al_eq(op, sym("ldur-x")) &&
            (xav_i1(ins) == iv_t) &&
            (xav_i2(ins) == 29) &&
            al_truthy(&(fixnump(xav_i3(ins)))) &&
            (xav_i3(ins) < 0)) {
            let sv = xav_a64_bcs_bce_find_save(imap, al_wrap((j - 1)), lim, iv_t, xav_i3(ins), rstr, ssl);
            if (sv < 0) {
                -1
            } else {
                xav_a64_bcs_bce_cold_prefix(imap, al_wrap((sv - 1)), lim, iv_t, rstr, ssl, fesc)
            }
        } else if ((!al_truthy(&(fesc))) &&
            al_eq(op, sym("ldp-off")) &&
            (xav_i3(ins) == 29) &&
            al_truthy(&(fixnump(xav_i4(ins)))) &&
            (xav_i4(ins) < 0) &&
            ((xav_i1(ins) == iv_t) || (xav_i2(ins) == iv_t)) &&
            (!(xav_i1(ins) == xav_i2(ins)))) {
            let o0 = al_wrap((8 * xav_i4(ins)));
            let off = (if (xav_i1(ins) == iv_t) { o0 } else { al_wrap((o0 + 8)) });
            let sv = xav_a64_bcs_bce_find_save(imap, al_wrap((j - 1)), lim, iv_t, off, rstr, ssl);
            if (sv < 0) {
                -1
            } else {
                xav_a64_bcs_bce_cold_prefix(imap, al_wrap((sv - 1)), lim, iv_t, rstr, ssl, fesc)
            }
        } else {
            -1
        }
    }
}

/// Scan straight-line backward `imap[j..lim)` from `(ldur-x iv-t 29 off)` for `(add-i iv-t iv-t 8) (stur-x iv-t 29 off)`
/// with no `rstr`/`ssl` write or conflicting store to `[x29 + off]`, returning the `add-i` index or `-1`.
// local
fn xav_a64_bcs_bce_slot_step(imap: Vec<Val>, j: i64, lim: i64, iv_t: i64, off: i64, rstr: i64, ssl: i64) -> i64 {
    if (j < lim) {
        -1
    } else {
        let ins = al_at(imap, j);
        let op = head(ins);
        if (!(al_truthy(&(xav_a64_bcs_bce_rstr_ok_p(ins, rstr, ssl))))) {
            -1
        } else if ((al_eq(op, sym("stur-x")) || al_eq(op, sym("str-x"))) &&
            (xav_i2(ins) == 29) &&
            (xav_i3(ins) == off)) {
            if ((xav_i1(ins) == iv_t) &&
                (j >= 1) &&
                (al_at(imap, al_wrap((j - 1))) == vec![sym("add-i"), iv_t, iv_t, 8])) {
                al_wrap((j - 1))
            } else {
                -1
            }
        } else if al_truthy(&(xav_a64_bcs_slot_clob_p(ins, off))) {
            -1
        } else if al_truthy(&({
            let __xar_case_k = op;
            if __xar_case_k == sym("lbl") || __xar_case_k == sym("b") || __xar_case_k == sym("b-far") || __xar_case_k == sym("bcond") || __xar_case_k == sym("bcond-far") || __xar_case_k == sym("cbz") || __xar_case_k == sym("cbz-far") || __xar_case_k == sym("cbnz") || __xar_case_k == sym("cbnz-far") || __xar_case_k == sym("tbz") || __xar_case_k == sym("tbz-far") || __xar_case_k == sym("tbnz") || __xar_case_k == sym("tbnz-far") || __xar_case_k == sym("ret") || __xar_case_k == sym("br") || __xar_case_k == sym("brk") {
                true
            } else {
                None
            }
        })) {
            -1
        } else {
            xav_a64_bcs_bce_slot_step(imap, al_wrap((j - 1)), lim, iv_t, off, rstr, ssl)
        }
    }
}

/// Scan backward `imap[j..lim)` from a BCE preheader `(b lhdr)` for an exact straight-line `(ldur-x rl r 6) (cmp-i rl k2)
/// (bcond "le" _)` (`k <= k2 < 4096`) length guard on `rstr`, straight-line copied `oreg`, or `[x29+ssl]` with `rstr` unwritten.
// local
fn xav_a64_bcs_bce_guard_scan(imap: Vec<Val>, j: i64, lim: i64, k: i64, rstr: i64, oreg: i64, ssl: i64) -> bool {
    if (j < lim) {
        None
    } else {
        let ins = al_at(imap, j);
        let op = head(ins);
        if (!(al_truthy(&(xav_a64_bcs_bce_rstr_ok_p(ins, rstr, ssl))))) {
            None
        } else if (al_eq(op, sym("bcond")) && (xav_i1(ins) == "le") && (j >= 2)) {
            let c1 = al_at(imap, al_wrap((j - 1)));
            let c2 = al_at(imap, al_wrap((j - 2)));
            if al_eq(head(c1), sym("cmp-i")) {
                if al_truthy(&(fixnump(xav_i2(c1)))) {
                    if (xav_i2(c1) >= k) {
                        if (xav_i2(c1) < 4096) {
                            if al_eq(head(c2), sym("ldur-x")) {
                                if (xav_i1(c2) == xav_i1(c1)) {
                                    if (xav_i3(c2) == 6) {
                                        if ((ssl < 0) || (!(xav_i1(c2) == rstr))) {
                                            if (ssl < 0) {
                                                ((j >= 3) && (al_at(imap, al_wrap((j - 3))) == vec![sym("ldur-x"), xav_i2(c2), 29, ssl]))
                                            } else {
                                                if (xav_i2(c2) == rstr) {
                                                    true
                                                } else {
                                                    if (oreg >= 0) {
                                                        if (xav_i2(c2) == oreg) {
                                                            xav_a64_bcs_bce_mov_oreg_p(imap, al_wrap((j - 3)), (if (al_wrap((j - 12)) > 0) { al_wrap((j - 12)) } else { 0 }), rstr, oreg)
                                                        } else {
                                                            None
                                                        }
                                                    } else {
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
                    } else {
                        None
                    }
                } else {
                    None
                }
            } else {
                None
            }
        } else if al_truthy(&({
            let __xar_case_k = op;
            if __xar_case_k == sym("lbl") || __xar_case_k == sym("bl") || __xar_case_k == sym("blr") || __xar_case_k == sym("b") || __xar_case_k == sym("b-far") || __xar_case_k == sym("bcond") || __xar_case_k == sym("bcond-far") || __xar_case_k == sym("cbz") || __xar_case_k == sym("cbz-far") || __xar_case_k == sym("cbnz") || __xar_case_k == sym("cbnz-far") || __xar_case_k == sym("tbz") || __xar_case_k == sym("tbz-far") || __xar_case_k == sym("tbnz") || __xar_case_k == sym("tbnz-far") || __xar_case_k == sym("ret") || __xar_case_k == sym("br") || __xar_case_k == sym("brk") {
                true
            } else {
                None
            }
        })) {
            None
        } else {
            xav_a64_bcs_bce_guard_scan(imap, al_wrap((j - 1)), lim, k, rstr, oreg, ssl)
        }
    }
}

/// True when `imap[0..jb)` has a preheader `(movz didx 0 0) ... (b lhdr)` guarded by `(ldur-x rl r 6) (cmp-i rl k2) (bcond "le" _)`.
// local
fn xav_a64_bcs_bce_pre_p(imap: Vec<Val>, jb: i64, didx: i64, k: i64, rstr: i64, oreg: i64, ssl: i64) -> bool {
    let n = imap.len();
    let has_z0 = if (jb >= 1) {
        if (al_at(imap, al_wrap((jb - 1))) == vec![sym("movz"), didx, 0, 0]) {
            true
        } else {
            if (jb >= 2) {
                if (al_at(imap, al_wrap((jb - 2))) == vec![sym("movz"), didx, 0, 0]) {
                    {
                        let m1 = al_at(imap, al_wrap((jb - 1)));
                        if ((xav_a64_gpr_write_mask(m1) & xav_bit(didx)) == 0) {
                            if al_truthy(&(xav_a64_bcs_bce_rstr_ok_p(m1, rstr, ssl))) {
                                (!(al_truthy(&({
                                    let __xar_case_k = head(m1);
                                    if __xar_case_k == sym("lbl") || __xar_case_k == sym("bl") || __xar_case_k == sym("blr") || __xar_case_k == sym("b") || __xar_case_k == sym("b-far") || __xar_case_k == sym("bcond") || __xar_case_k == sym("bcond-far") || __xar_case_k == sym("cbz") || __xar_case_k == sym("cbz-far") || __xar_case_k == sym("cbnz") || __xar_case_k == sym("cbnz-far") || __xar_case_k == sym("tbz") || __xar_case_k == sym("tbz-far") || __xar_case_k == sym("tbnz") || __xar_case_k == sym("tbnz-far") || __xar_case_k == sym("ret") || __xar_case_k == sym("br") || __xar_case_k == sym("brk") {
                                        true
                                    } else {
                                        None
                                    }
                                }))))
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
    } else {
        None
    };
    if ((!al_truthy(&(has_z0))) || (jb >= n)) {
        None
    } else {
        xav_a64_bcs_bce_guard_scan(imap, al_wrap((jb - 1)), (if (al_wrap((jb - 8)) > 0) { al_wrap((jb - 8)) } else { 0 }), k, rstr, oreg, ssl)
    }
}

/// Scan straight-line backward `imap[j..lim)` from a `bl` (stopping on any label, branch, or write to `iv-t`/`rstr`/`ssl`)
/// for `(add-i iv-t iv-t 8)`, returning its index or `-1`.
// local
fn xav_a64_bcs_bce_cs_step(imap: Vec<Val>, j: i64, lim: i64, iv_t: i64, rstr: i64, ssl: i64) -> i64 {
    if (j < lim) {
        -1
    } else {
        let ins = al_at(imap, j);
        let op = head(ins);
        if (ins == vec![sym("add-i"), iv_t, iv_t, 8]) {
            j
        } else if (!(al_truthy(&(xav_a64_bcs_bce_rstr_ok_p(ins, rstr, ssl))))) {
            -1
        } else if al_truthy(&({
            let __xar_case_k = op;
            if __xar_case_k == sym("lbl") || __xar_case_k == sym("b") || __xar_case_k == sym("b-far") || __xar_case_k == sym("bcond") || __xar_case_k == sym("bcond-far") || __xar_case_k == sym("cbz") || __xar_case_k == sym("cbz-far") || __xar_case_k == sym("cbnz") || __xar_case_k == sym("cbnz-far") || __xar_case_k == sym("tbz") || __xar_case_k == sym("tbz-far") || __xar_case_k == sym("tbnz") || __xar_case_k == sym("tbnz-far") || __xar_case_k == sym("ret") || __xar_case_k == sym("br") || __xar_case_k == sym("brk") {
                true
            } else {
                None
            }
        })) {
            -1
        } else if (!((xav_a64_gpr_write_mask(ins) & xav_bit(iv_t)) == 0)) {
            -1
        } else {
            xav_a64_bcs_bce_cs_step(imap, al_wrap((j - 1)), lim, iv_t, rstr, ssl)
        }
    }
}

/// Verify a cold backedge `(b lhdr)` at `imap[k]` computes `didx = (iv_t + 8) >> 3` from an untouched `iv_t` and `rstr`,
/// returning `(values c-start step-pos)` for its cold block or `(values -1 -1)`.
// local
fn xav_a64_bcs_bce_back_span(imap: Vec<Val>, k: i64, didx: i64, iv_t: i64, rstr: i64, ssl: i64, fesc: bool) -> (i64, i64) {
    let sp = (if ((k >= 2) && (al_at(imap, al_wrap((k - 1))) == vec![sym("sbfm"), didx, iv_t, 3, 63])) { al_wrap((k - 2)) } else { (if ((k >= 3) &&
        (al_at(imap, al_wrap((k - 1))) == vec![sym("mov-rr"), didx, iv_t]) &&
        (al_at(imap, al_wrap((k - 2))) == vec![sym("sbfm"), iv_t, iv_t, 3, 63])) { al_wrap((k - 3)) } else { (if ((k >= 4) &&
        (al_at(imap, al_wrap((k - 1))) == vec![sym("mov-rr"), didx, iv_t]) &&
        (al_at(imap, al_wrap((k - 3))) == vec![sym("sbfm"), iv_t, iv_t, 3, 63]) &&
        al_truthy(&({
            let m2 = al_at(imap, al_wrap((k - 2)));
            if ((xav_a64_gpr_write_mask(m2) & xav_bit(iv_t)) == 0) {
                if al_truthy(&(xav_a64_bcs_bce_rstr_ok_p(m2, rstr, ssl))) {
                    (!(al_truthy(&({
                        let __xar_case_k = head(m2);
                        if __xar_case_k == sym("lbl") || __xar_case_k == sym("bl") || __xar_case_k == sym("blr") || __xar_case_k == sym("b") || __xar_case_k == sym("b-far") || __xar_case_k == sym("bcond") || __xar_case_k == sym("bcond-far") || __xar_case_k == sym("cbz") || __xar_case_k == sym("cbz-far") || __xar_case_k == sym("cbnz") || __xar_case_k == sym("cbnz-far") || __xar_case_k == sym("tbz") || __xar_case_k == sym("tbz-far") || __xar_case_k == sym("tbnz") || __xar_case_k == sym("tbnz-far") || __xar_case_k == sym("ret") || __xar_case_k == sym("br") || __xar_case_k == sym("brk") {
                            true
                        } else {
                            None
                        }
                    }))))
                } else {
                    None
                }
            } else {
                None
            }
        }))) { al_wrap((k - 4)) } else { -1 }) }) });
    if (sp < 0) {
        (-1, -1)
    } else {
        let p = al_at(imap, sp);
        let st_pos = (if (p == vec![sym("add-i"), iv_t, iv_t, 8]) { sp } else { (if ((iv_t >= 19) &&
            (iv_t <= 25) &&
            al_eq(head(p), sym("bl")) &&
            al_truthy(&(xav_a64_bcs_bce_rstr_ok_p(p, rstr, ssl)))) { xav_a64_bcs_bce_cs_step(imap, al_wrap((sp - 1)), (if (al_wrap((sp - 24)) > 0) { al_wrap((sp - 24)) } else { 0 }), iv_t, rstr, ssl) } else { (if ((!al_truthy(&(fesc))) &&
            al_eq(head(p), sym("ldur-x")) &&
            (xav_i1(p) == iv_t) &&
            (xav_i2(p) == 29) &&
            al_truthy(&(fixnump(xav_i3(p)))) &&
            (xav_i3(p) < 0)) { xav_a64_bcs_bce_slot_step(imap, al_wrap((sp - 1)), (if (al_wrap((sp - 24)) > 0) { al_wrap((sp - 24)) } else { 0 }), iv_t, xav_i3(p), rstr, ssl) } else { -1 }) }) });
        if (st_pos < 0) {
            (-1, -1)
        } else {
            let cs = xav_a64_bcs_bce_cold_prefix(imap, al_wrap((st_pos - 1)), (if (al_wrap((st_pos - 120)) > 0) { al_wrap((st_pos - 120)) } else { 0 }), iv_t, rstr, ssl, fesc);
            if (cs < 0) {
                (-1, -1)
            } else {
                (cs, st_pos)
            }
        }
    }
}

/// Scan the inline loop body `imap[p..end)` (`lb-pos + 2 .. bj - 4`): reject any write to `iv-t` (unless exact inline
/// `(add-i iv-t iv-t 8) (sbfm didx iv-t 3 63) (b lhdr)`), any write to `rstr`/`ssl` (except `jb - 1` reload when `ssl < 0`),
/// any `br`/`blr`, and any internal label targeted from outside `[lb-pos .. bj]` or any jump table.
// local
fn xav_a64_bcs_bce_body_ok_p(imap: Vec<Val>, p: i64, end: i64, lb_pos: i64, bj: i64, jb: i64, lhdr: Val, didx: i64, iv_t: i64, rstr: i64, ssl: i64, l2b: XaiStrIntMap, ind_blks: (Val, Val)) -> bool {
    if (p >= end) {
        true
    } else {
        let ins = al_at(imap, p);
        let op = head(ins);
        if (al_eq(op, sym("br")) || al_eq(op, sym("blr"))) {
            None
        } else if (al_eq(op, sym("lbl")) &&
            (!(al_truthy(&(xav_a64_bcs_bce_lbl_closed_p(imap, 0, imap.len(), xav_i1(ins), vec![cons(lb_pos, bj)], l2b, ind_blks)))))) {
            None
        } else if ((!((ssl < 0) && (p == al_wrap((jb - 1))))) &&
            (!(al_truthy(&(xav_a64_bcs_bce_rstr_ok_p(ins, rstr, ssl)))))) {
            None
        } else if (!((xav_a64_gpr_write_mask(ins) & xav_bit(iv_t)) == 0)) {
            if ((al_wrap((p + 2)) < end) &&
                (ins == vec![sym("add-i"), iv_t, iv_t, 8]) &&
                (al_at(imap, al_wrap((p + 1))) == vec![sym("sbfm"), didx, iv_t, 3, 63]) &&
                (al_at(imap, al_wrap((p + 2))) == vec![sym("b"), lhdr])) {
                xav_a64_bcs_bce_body_ok_p(imap, al_wrap((p + 3)), end, lb_pos, bj, jb, lhdr, didx, iv_t, rstr, ssl, l2b, ind_blks)
            } else {
                None
            }
        } else {
            xav_a64_bcs_bce_body_ok_p(imap, al_wrap((p + 1)), end, lb_pos, bj, jb, lhdr, didx, iv_t, rstr, ssl, l2b, ind_blks)
        }
    }
}

/// Verify every jump into `lhdr` at `lh-pos` initializes `didx = 0` via a BCE preheader or comes from a verified cold
/// backedge block, and ensure every cold block is entered solely from inside the loop body or another cold block pre-step.
// local
fn xav_a64_bcs_bce_edges_ok_p(imap: Vec<Val>, k: i64, n: i64, lhdr: Val, lh_pos: i64, lb_pos: i64, bj: i64, didx: i64, lim_k: i64, rstr: i64, oreg: i64, ssl: i64, iv_t: i64, has_pre: bool, cspans: Vec<Val>, l2b: XaiStrIntMap, ind_blks: (Val, Val), fesc: bool) -> bool {
    if (k >= n) {
        if al_truthy(&(has_pre)) {
            {
                let allowed = cons(cons(al_wrap((lb_pos + 2)), al_wrap((bj - 4))), cspans);
                xav_list_fold(
                    (|ok: bool, sp| -> bool {
                        if al_truthy(&(ok)) {
                            xav_a64_bcs_bce_lbl_closed_p(imap, 0, n, xav_i1(al_at(imap, head(sp))), allowed, l2b, ind_blks)
                        } else {
                            None
                        }
                    }),
                    true,
                    cspans
                )
            }
        } else {
            None
        }
    } else {
        let ins = al_at(imap, k);
        let op = head(ins);
        let tg = {
            let __xar_case_k = op;
            if __xar_case_k == sym("b") || __xar_case_k == sym("b-far") {
                xav_i1(ins)
            } else if __xar_case_k == sym("bcond") || __xar_case_k == sym("bcond-far") || __xar_case_k == sym("cbz") || __xar_case_k == sym("cbz-far") || __xar_case_k == sym("cbnz") || __xar_case_k == sym("cbnz-far") {
                xav_i2(ins)
            } else if __xar_case_k == sym("tbz") || __xar_case_k == sym("tbz-far") || __xar_case_k == sym("tbnz") || __xar_case_k == sym("tbnz-far") {
                xav_i3(ins)
            } else {
                None
            }
        };
        if (tg.is_none() || (!(tg == lhdr))) {
            xav_a64_bcs_bce_edges_ok_p(imap, al_wrap((k + 1)), n, lhdr, lh_pos, lb_pos, bj, didx, lim_k, rstr, oreg, ssl, iv_t, has_pre, cspans, l2b, ind_blks, fesc)
        } else if (al_eq(op, sym("b")) &&
            (k < lh_pos) &&
            al_truthy(&(xav_a64_bcs_bce_pre_p(imap, k, didx, lim_k, rstr, oreg, ssl)))) {
            xav_a64_bcs_bce_edges_ok_p(imap, al_wrap((k + 1)), n, lhdr, lh_pos, lb_pos, bj, didx, lim_k, rstr, oreg, ssl, iv_t, true, cspans, l2b, ind_blks, fesc)
        } else if (al_eq(op, sym("b")) &&
            (k >= al_wrap((lb_pos + 2))) &&
            (k < al_wrap((bj - 4))) &&
            (k >= 2) &&
            (al_at(imap, al_wrap((k - 1))) == vec![sym("sbfm"), didx, iv_t, 3, 63]) &&
            (al_at(imap, al_wrap((k - 2))) == vec![sym("add-i"), iv_t, iv_t, 8])) {
            xav_a64_bcs_bce_edges_ok_p(imap, al_wrap((k + 1)), n, lhdr, lh_pos, lb_pos, bj, didx, lim_k, rstr, oreg, ssl, iv_t, has_pre, cspans, l2b, ind_blks, fesc)
        } else if al_eq(op, sym("b")) {
            let (cs, stp) = xav_a64_bcs_bce_back_span(imap, k, didx, iv_t, rstr, ssl, fesc);
            if (cs < 0) {
                None
            } else {
                xav_a64_bcs_bce_edges_ok_p(imap, al_wrap((k + 1)), n, lhdr, lh_pos, lb_pos, bj, didx, lim_k, rstr, oreg, ssl, iv_t, has_pre, cons(cons(cs, stp), cspans), l2b, ind_blks, fesc)
            }
        } else {
            None
        }
    }
}

/// True when `ldr-rb` at `imap[idx]` lies in a `-O2` loop-versioned BCE fast loop (`0 <= didx <= K < len(rstr)`)
/// entered solely via `(lbl lhdr) (cmp-i didx K) (bcond "le" lbody)` with `+1` tagged IV `iv_t = didx << 3`,
/// `(add-i base rstr 14)` inside the loop body, untouched `rstr`/`iv_t`, and zero direct or jump-table side-entry.
// local
fn xav_a64_bcs_bce_loop_p(imap: Vec<Val>, idx: i64, jb: i64, didx: i64, rstr: i64, oreg: i64, ssl: i64, l2b: XaiStrIntMap, ind_blks: (Val, Val)) -> bool {
    let (lb_pos, lbody) = xav_a64_bcs_bce_find_lbl(imap, al_wrap((idx - 1)), (if (al_wrap((idx - 6)) > 0) { al_wrap((idx - 6)) } else { 0 }), didx);
    let fesc = xav_a64_bcs_frame_esc_p(imap, 0, imap.len());
    if (((ssl < 0) && al_truthy(&(fesc))) ||
        (lb_pos < 2) ||
        (jb <= lb_pos) ||
        (jb >= idx) ||
        (al_wrap((lb_pos + 1)) >= imap.len()) ||
        (rstr == 18) ||
        (rstr == didx) ||
        (!(al_truthy(&({
            let __xar_case_k = head(al_at(imap, al_wrap((lb_pos - 1))));
            if __xar_case_k == sym("b") || __xar_case_k == sym("b-far") || __xar_case_k == sym("ret") || __xar_case_k == sym("br") || __xar_case_k == sym("brk") {
                true
            } else {
                None
            }
        }))))) {
        None
    } else {
        let u = al_at(imap, al_wrap((lb_pos + 1)));
        let iv_t = if (al_eq(head(u), sym("ubfm")) &&
                (xav_i2(u) == didx) &&
                (xav_i3(u) == 61) &&
                (xav_i4(u) == 60) &&
                al_truthy(&(fixnump(xav_i1(u)))) &&
                (xav_i1(u) >= 0) &&
                (xav_i1(u) < 28) &&
                (!(xav_i1(u) == 18)) &&
                (!(xav_i1(u) == didx)) &&
                (!(xav_i1(u) == rstr))) {
            xav_i1(u)
        } else {
            -1
        };
        let bj = if (iv_t >= 0) {
            xav_a64_bcs_sole_br(imap, 0, imap.len(), xav_lbl_key(lbody).to_string(), -1, l2b, ind_blks)
        } else {
            -1
        };
        if ((bj < 4) || (bj <= idx) || (al_wrap((bj - 4)) < al_wrap((lb_pos + 2)))) {
            None
        } else {
            let bi = al_at(imap, bj);
            let ci = al_at(imap, al_wrap((bj - 1)));
            let li = al_at(imap, al_wrap((bj - 2)));
            let fi = al_at(imap, al_wrap((bj - 3)));
            if al_eq(head(bi), sym("bcond")) {
                if (xav_i1(bi) == "le") {
                    if al_eq(head(ci), sym("cmp-i")) {
                        if (xav_i1(ci) == didx) {
                            if al_truthy(&(fixnump(xav_i2(ci)))) {
                                if (xav_i2(ci) >= 0) {
                                    if (xav_i2(ci) < 4096) {
                                        if al_eq(head(li), sym("lbl")) {
                                            if (!(al_truthy(&(xav_a64_bcs_ind_hit_p(imap, xav_lbl_key(xav_i1(li)).to_string(), l2b, ind_blks))))) {
                                                if (fi == vec![sym("sbfm"), didx, iv_t, 3, 63]) {
                                                    if (al_at(imap, al_wrap((bj - 4))) == vec![sym("add-i"), iv_t, iv_t, 8]) {
                                                        if al_truthy(&(xav_a64_bcs_bce_body_ok_p(imap, al_wrap((lb_pos + 2)), al_wrap((bj - 4)), lb_pos, bj, jb, xav_i1(li), didx, iv_t, rstr, ssl, l2b, ind_blks))) {
                                                            xav_a64_bcs_bce_edges_ok_p(imap, 0, imap.len(), xav_i1(li), al_wrap((bj - 2)), lb_pos, bj, didx, xav_i2(ci), rstr, oreg, ssl, iv_t, None, None, l2b, ind_blks, fesc)
                                                        } else {
                                                            None
                                                        }
                                                    } else {
                                                        None
                                                    }
                                                } else {
                                                    None
                                                }
                                            } else {
                                                None
                                            }
                                        } else {
                                            None
                                        }
                                    } else {
                                        None
                                    }
                                } else {
                                    None
                                }
                            } else {
                                None
                            }
                        } else {
                            None
                        }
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
}

/// True when no branch or address-taking op in `imap[k..n)` targets any label inside `(ecut..m]` (`lmap` stores `lbl + 1`).
// local
fn xav_a64_bcs_no_back_p(imap: Vec<Val>, k: i64, n: i64, ecut: i64, m: i64, lmap: XaiStrIntMap) -> bool {
    if (k >= n) {
        true
    } else {
        let ins = al_at(imap, k);
        let op = head(ins);
        let tg = xav_a64_bcs_br_tgt(ins);
        let ak = if al_truthy(&({
                let __xar_case_k = op;
                if __xar_case_k == sym("adr-lbl") || __xar_case_k == sym("adr-lbl-add") {
                    true
                } else {
                    None
                }
            })) {
            xav_lbl_key(xav_i2(ins))
        } else {
            None
        };
        let ti = (if stringp(tg) { al_map_get_or(lmap, tg, -1) } else { -1 });
        let ai = (if stringp(ak) { al_map_get_or(lmap, ak, -1) } else { -1 });
        if (((ti > ecut) && (ti <= al_wrap((m + 1)))) || ((ai > ecut) && (ai <= al_wrap((m + 1))))) {
            None
        } else {
            xav_a64_bcs_no_back_p(imap, al_wrap((k + 1)), n, ecut, m, lmap)
        }
    }
}

/// True when `imap[k..m)` is an acyclic forward-only prefix whose every path able to reach `idx` lands at `(lbl m)`
/// with zero indirect entries, so `(lbl m)` strictly dominates `idx`.
// local
fn xav_a64_bcs_fwd_dag_p(imap: Vec<Val>, k: i64, m: i64, lmap: XaiStrIntMap, reach: Option<XaiIntIntMap>, l2b: XaiStrIntMap, ind_blks: (Val, Val)) -> bool {
    if (k >= m) {
        true
    } else {
        let ins = al_at(imap, k);
        let op = head(ins);
        if al_eq(op, sym("br")) {
            None
        } else if al_eq(op, sym("lbl")) {
            let lk = xav_lbl_key(xav_i1(ins));
            if (stringp(lk) && (!(al_truthy(&(xav_a64_bcs_ind_hit_p(imap, lk, l2b, ind_blks)))))) {
                xav_a64_bcs_fwd_dag_p(imap, al_wrap((k + 1)), m, lmap, reach, l2b, ind_blks)
            } else {
                None
            }
        } else if al_truthy(&({
            let __xar_case_k = op;
            if __xar_case_k == sym("b") || __xar_case_k == sym("b-far") || __xar_case_k == sym("bcond") || __xar_case_k == sym("bcond-far") || __xar_case_k == sym("cbz") || __xar_case_k == sym("cbz-far") || __xar_case_k == sym("cbnz") || __xar_case_k == sym("cbnz-far") || __xar_case_k == sym("tbz") || __xar_case_k == sym("tbz-far") || __xar_case_k == sym("tbnz") || __xar_case_k == sym("tbnz-far") {
                true
            } else {
                None
            }
        })) {
            let tg = xav_a64_bcs_br_tgt(ins);
            if (stringp(tg) && al_truthy(&(xav_a64_trap_lbl_p(tg)))) {
                xav_a64_bcs_fwd_dag_p(imap, al_wrap((k + 1)), m, lmap, reach, l2b, ind_blks)
            } else if (reach.is_none() || tg.is_none()) {
                None
            } else {
                let ts = al_map_get_or(lmap, tg, -1);
                if ((ts >= 0) &&
                    ((!reach.contains_key(ts)) || ((ts > al_wrap((k + 1))) && (ts <= al_wrap((m + 1)))))) {
                    xav_a64_bcs_fwd_dag_p(imap, al_wrap((k + 1)), m, lmap, reach, l2b, ind_blks)
                } else {
                    None
                }
            }
        } else {
            xav_a64_bcs_fwd_dag_p(imap, al_wrap((k + 1)), m, lmap, reach, l2b, ind_blks)
        }
    }
}

/// Scan straight-line backward `[lim..j]` (stopping on any label, unconditional transfer, call, or write to `rstr`)
/// for `(ldur-x rstr 29 off)` (`off < 0`), returning `(values reload-pos off)` or `(values jb 0)`.
// local
fn xav_a64_bcs_find_ssl(imap: Vec<Val>, j: i64, lim: i64, jb: i64, rstr: i64) -> (i64, i64) {
    if (j < lim) {
        (jb, 0)
    } else {
        let ins = al_at(imap, j);
        let op = head(ins);
        if (al_eq(op, sym("ldur-x")) &&
            (xav_i1(ins) == rstr) &&
            (xav_i2(ins) == 29) &&
            al_truthy(&(fixnump(xav_i3(ins)))) &&
            (xav_i3(ins) < 0)) {
            (j, xav_i3(ins))
        } else if al_truthy(&({
            let __xar_case_k = op;
            if __xar_case_k == sym("lbl") || __xar_case_k == sym("b") || __xar_case_k == sym("b-far") || __xar_case_k == sym("bl") || __xar_case_k == sym("blr") || __xar_case_k == sym("ret") || __xar_case_k == sym("br") || __xar_case_k == sym("brk") {
                true
            } else {
                None
            }
        })) {
            (jb, 0)
        } else if (!((xav_a64_gpr_write_mask(ins) & xav_bit(rstr)) == 0)) {
            (jb, 0)
        } else {
            xav_a64_bcs_find_ssl(imap, al_wrap((j - 1)), lim, jb, rstr)
        }
    }
}

/// Find the first acyclic forward-only post-entry dominating merge `(lbl m)` in `(ecut..lim]` whose straight-line block
/// `[m+1..ecut2)` lies strictly before `jb` and `bstart`, returning `(values m ecut2)` or `(values -1 -1)`.
// local
fn xav_a64_bcs_post_dom(imap: Vec<Val>, k: i64, lim: i64, ecut: i64, n: i64, jb: i64, bstart: i64, lmap: XaiStrIntMap, reach: Option<XaiIntIntMap>, l2b: XaiStrIntMap, ind_blks: (Val, Val)) -> (i64, i64) {
    if (reach.is_none() || (k > lim)) {
        (-1, -1)
    } else {
        let ins = al_at(imap, k);
        if (al_eq(head(ins), sym("lbl")) &&
            al_truthy(&({
                let lk = xav_lbl_key(xav_i1(ins));
                (stringp(lk) && (!(al_truthy(&(xav_a64_bcs_ind_hit_p(imap, lk, l2b, ind_blks))))))
            })) &&
            al_truthy(&(xav_a64_bcs_fwd_dag_p(imap, ecut, k, lmap, reach, l2b, ind_blks))) &&
            al_truthy(&(xav_a64_bcs_no_back_p(imap, k, n, ecut, k, lmap)))) {
            let e2 = xav_a64_bcs_entry_cut(imap, al_wrap((k + 1)), n, lmap, reach);
            if ((e2 > al_wrap((k + 1))) && (e2 <= jb) && (e2 <= bstart)) {
                (k, e2)
            } else {
                (-1, -1)
            }
        } else {
            xav_a64_bcs_post_dom(imap, al_wrap((k + 1)), lim, ecut, n, jb, bstart, lmap, reach, l2b, ind_blks)
        }
    }
}

