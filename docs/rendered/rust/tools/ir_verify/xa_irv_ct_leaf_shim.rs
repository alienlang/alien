// [Alien pure view (rust) | 73 fns, 0 structs | 0 effectful]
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
fn al_div(a: i64, b: i64) -> i64 { let q = a / b; if a % b != 0 && ((a < 0) != (b < 0)) { q - 1 } else { q } } // floored
fn al_mod(a: i64, b: i64) -> i64 { let m = a % b; if m != 0 && ((m < 0) != (b < 0)) { m + b } else { m } } // floored
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

/// Table of all 38 zero-copy C-ABI crypto exports: (c-sym fast-rt alien-export nargs).
pub fn xcl_shim_ops() -> Val {
    vec![
        vec!["alien_aes128_gcm_seal", "rt_zc_aes128_gcm_seal_ctx", "crypto_cabi/alien-aes128-gcm-seal", 12],
        vec!["alien_aes128_gcm_open", "rt_zc_aes128_gcm_open_ctx", "crypto_cabi/alien-aes128-gcm-open", 12],
        vec![
            "alien_aes128_gcm_open_noclobb",
            "rt_zc_aes128_gcm_open_noclobb_ctx",
            "crypto_cabi/alien-aes128-gcm-open-noclobb",
            12
        ],
        vec!["alien_aes256_gcm_seal", "rt_zc_aes256_gcm_seal_ctx", "crypto_cabi/alien-aes256-gcm-seal", 12],
        vec!["alien_aes256_gcm_open", "rt_zc_aes256_gcm_open_ctx", "crypto_cabi/alien-aes256-gcm-open", 12],
        vec![
            "alien_aes256_gcm_open_noclobb",
            "rt_zc_aes256_gcm_open_noclobb_ctx",
            "crypto_cabi/alien-aes256-gcm-open-noclobb",
            12
        ],
        vec![
            "alien_chacha20_poly1305_seal",
            "rt_zc_chacha20_poly1305_seal_ctx",
            "crypto_cabi/alien-chacha20-poly1305-seal",
            12
        ],
        vec![
            "alien_chacha20_poly1305_open",
            "rt_zc_chacha20_poly1305_open_ctx",
            "crypto_cabi/alien-chacha20-poly1305-open",
            12
        ],
        vec![
            "alien_chacha20_poly1305_open_noclobb",
            "rt_zc_chacha20_poly1305_open_noclobb_ctx",
            "crypto_cabi/alien-chacha20-poly1305-open-noclobb",
            12
        ],
        vec!["alien_sha256", "rt_zc_sha256_raw", "crypto_cabi/alien-sha256", 4],
        vec!["alien_hmac_sha256", "rt_zc_hmac_sha256_raw", "crypto_cabi/alien-hmac-sha256", 6],
        vec![
            "alien_hmac_sha256_trunc",
            "rt_zc_hmac_sha256_trunc_raw",
            "crypto_cabi/alien-hmac-sha256-trunc",
            6
        ],
        vec![
            "alien_aes128_ecb_block",
            "rt_zc_aes128_ecb_block_raw",
            "crypto_cabi/alien-aes128-ecb-block",
            6
        ],
        vec![
            "alien_aes256_ecb_block",
            "rt_zc_aes256_ecb_block_raw",
            "crypto_cabi/alien-aes256-ecb-block",
            6
        ],
        vec!["alien_chacha20_block", "rt_zc_chacha20_block_raw", "crypto_cabi/alien-chacha20-block", 7],
        vec![
            "alien_chacha20_hp_mask",
            "rt_zc_chacha20_hp_mask_raw",
            "crypto_cabi/alien-chacha20-hp-mask",
            6
        ],
        vec!["alien_chacha20_xor", "rt_zc_chacha20_xor_raw", "crypto_cabi/alien-chacha20-xor", 9],
        vec![
            "alien_aes128_ecb_ctx_init",
            "rt_zc_aes128_ecb_ctx_init",
            "crypto_cabi/alien-aes128-ecb-ctx-init",
            3
        ],
        vec![
            "alien_aes128_ecb_ctx_encrypt_block",
            "rt_zc_aes128_ecb_ctx_encrypt_block",
            "crypto_cabi/alien-aes128-ecb-ctx-encrypt-block",
            5
        ],
        vec![
            "alien_aes128_ecb_ctx_hp_mask",
            "rt_zc_aes128_ecb_ctx_hp_mask",
            "crypto_cabi/alien-aes128-ecb-ctx-hp-mask",
            5
        ],
        vec![
            "alien_aes128_ecb_ctx_wipe",
            "rt_zc_aes128_ecb_ctx_wipe",
            "crypto_cabi/alien-aes128-ecb-ctx-wipe",
            1
        ],
        vec![
            "alien_aes256_ecb_ctx_init",
            "rt_zc_aes256_ecb_ctx_init",
            "crypto_cabi/alien-aes256-ecb-ctx-init",
            3
        ],
        vec![
            "alien_aes256_ecb_ctx_encrypt_block",
            "rt_zc_aes256_ecb_ctx_encrypt_block",
            "crypto_cabi/alien-aes256-ecb-ctx-encrypt-block",
            5
        ],
        vec![
            "alien_aes256_ecb_ctx_hp_mask",
            "rt_zc_aes256_ecb_ctx_hp_mask",
            "crypto_cabi/alien-aes256-ecb-ctx-hp-mask",
            5
        ],
        vec![
            "alien_aes256_ecb_ctx_wipe",
            "rt_zc_aes256_ecb_ctx_wipe",
            "crypto_cabi/alien-aes256-ecb-ctx-wipe",
            1
        ],
        vec![
            "alien_aes128_gcm_ctx_init",
            "rt_zc_aes128_gcm_ctx_init",
            "crypto_cabi/alien-aes128-gcm-ctx-init",
            3
        ],
        vec![
            "alien_aes128_gcm_ctx_seal",
            "rt_zc_aes128_gcm_ctx_seal_ctx",
            "crypto_cabi/alien-aes128-gcm-ctx-seal",
            11
        ],
        vec![
            "alien_aes128_gcm_ctx_open",
            "rt_zc_aes128_gcm_ctx_open_ctx",
            "crypto_cabi/alien-aes128-gcm-ctx-open",
            11
        ],
        vec![
            "alien_aes128_gcm_ctx_open_noclobb",
            "rt_zc_aes128_gcm_ctx_open_noclobb_ctx",
            "crypto_cabi/alien-aes128-gcm-ctx-open-noclobb",
            11
        ],
        vec![
            "alien_aes128_gcm_ctx_wipe",
            "rt_zc_aes128_gcm_ctx_wipe",
            "crypto_cabi/alien-aes128-gcm-ctx-wipe",
            1
        ],
        vec![
            "alien_aes256_gcm_ctx_init",
            "rt_zc_aes256_gcm_ctx_init",
            "crypto_cabi/alien-aes256-gcm-ctx-init",
            3
        ],
        vec![
            "alien_aes256_gcm_ctx_seal",
            "rt_zc_aes256_gcm_ctx_seal_ctx",
            "crypto_cabi/alien-aes256-gcm-ctx-seal",
            11
        ],
        vec![
            "alien_aes256_gcm_ctx_open",
            "rt_zc_aes256_gcm_ctx_open_ctx",
            "crypto_cabi/alien-aes256-gcm-ctx-open",
            11
        ],
        vec![
            "alien_aes256_gcm_ctx_open_noclobb",
            "rt_zc_aes256_gcm_ctx_open_noclobb_ctx",
            "crypto_cabi/alien-aes256-gcm-ctx-open-noclobb",
            11
        ],
        vec![
            "alien_aes256_gcm_ctx_wipe",
            "rt_zc_aes256_gcm_ctx_wipe",
            "crypto_cabi/alien-aes256-gcm-ctx-wipe",
            1
        ],
        vec![
            "alien_hkdf_sha256_extract",
            "rt_zc_hkdf_sha256_extract_raw",
            "crypto_cabi/alien-hkdf-sha256-extract",
            6
        ],
        vec![
            "alien_hkdf_sha256_expand",
            "rt_zc_hkdf_sha256_expand_raw",
            "crypto_cabi/alien-hkdf-sha256-expand",
            6
        ],
        vec![
            "alien_hkdf_sha256_expand_label",
            "rt_zc_hkdf_sha256_expand_label_raw",
            "crypto_cabi/alien-hkdf-sha256-expand-label",
            8
        ]
    ]
}

/// Build single-source-of-truth HAMT map `base-c-sym -> op-row` directly from `xcl-shim-ops` (O(1) per lookup, zero duplication).
pub fn xcl_shim_ops_map() -> HashMap<Val, Val> {
    xav_list_fold(
        (|m: HashMap<Val, Val>, row| -> HashMap<Val, Val> {
            map_put(m, head(row), row)
        }),
        HashMap::new(),
        xcl_shim_ops()
    )
}

/// Linear fallback lookup for an entry in `xcl-shim-ops` by base C symbol name.
// local
fn xcl_shim_op_find_in(rows: Val, base: String) -> Val {
    if rows.is_none() {
        None
    } else if (caar(rows) == base) {
        head(rows)
    } else {
        xcl_shim_op_find_in(tail(rows), base)
    }
}

/// Resolve `base` against precomputed `xcl-shim-ops-map` `smap` (O(1)) or directly from `xcl-shim-ops` (single source of truth).
// local
fn xcl_shim_op_lookup(base: String, smap: Val) -> Val {
    if mapp(smap) {
        smap.get(base)
    } else {
        xcl_shim_op_find_in(xcl_shim_ops(), base)
    }
}

/// True when `v` is an incoming callee-saved register / link-register identity (`k == 7`, `v >= 23`).
pub fn xcl_cs_p(v: i64) -> bool {
    (((v & 7) == 7) && (v >= 23))
}

/// Encode incoming identity for register key `r`.
pub fn xcl_cs_id(r: i64) -> i64 {
    al_wrap((23 + al_wrap((8 * r))))
}

/// True when `v` is a verdict-tainted scalar (`22` raw or `30` tagged-fixnum).
pub fn xcl_verdict_p(v: i64) -> bool {
    ((v == 22) || (v == 30))
}

/// True when `v` is a `TCB_HI` pointer (plain `51` or offset-tagged `51 + 64*(off+1)`).
pub fn xcl_tcb_hi_p(v: i64) -> bool {
    ((v & 63) == 51)
}

/// Tag `TCB_HI` with exact byte offset `off >= 0`.
pub fn xcl_tcb_hi_with_off(off: i64) -> i64 {
    al_wrap((51 + al_wrap((64 * al_wrap((off + 1))))))
}

/// Extract exact TCB base offset from `TCB_HI(off)`, or -1 if untagged.
pub fn xcl_tcb_hi_off(v: i64) -> i64 {
    if (al_truthy(&(xcl_tcb_hi_p(v))) && (v > 51)) {
        al_wrap(((v >> 6) - 1))
    } else {
        -1
    }
}

/// Exact byte offset into TCB for effective address `ea` (`sub == 11` or offset-tagged `TCB_HI`), or -1.
pub fn xcl_ea_tcb_off(ea: Val) -> i64 {
    if (ea.is_none() || (!(al_at(ea, 0) == 2))) {
        -1
    } else {
        let d = al_at(ea, 1);
        let sub = al_at(ea, 2);
        if (sub == 11) {
            d
        } else if al_truthy(&(xcl_tcb_hi_p(sub))) {
            let bo = xcl_tcb_hi_off(sub);
            if (bo >= 0) {
                al_wrap((bo + d))
            } else {
                -1
            }
        } else {
            -1
        }
    }
}

/// Canonical 15-slot AArch64 `TC_SAVE_BUF` slot index (`0..14`, `buf_off = 8*slot`) -> exact TCB byte offset, or -1.
pub fn xcl_a64_tc_slot_tcb(slot: i64) -> i64 {
    match slot {
        0 => {
            208
        }
        1 => {
            63392
        }
        2 => {
            320
        }
        3 => {
            504
        }
        4 => {
            344
        }
        5 => {
            352
        }
        6 => {
            360
        }
        7 => {
            376
        }
        8 => {
            384
        }
        9 => {
            392
        }
        10 => {
            65496
        }
        11 => {
            200
        }
        12 => {
            216
        }
        13 => {
            224
        }
        14 => {
            70064
        }
        _ => {
            -1
        }
    }
}

/// Inverse of `xcl-a64-tc-slot-tcb`: exact TCB byte offset -> canonical `TC_SAVE_BUF` slot index `0..14`, or -1.
pub fn xcl_a64_tcb_to_slot(tcb_off: i64) -> i64 {
    match tcb_off {
        208 => {
            0
        }
        63392 => {
            1
        }
        320 => {
            2
        }
        504 => {
            3
        }
        344 => {
            4
        }
        352 => {
            5
        }
        360 => {
            6
        }
        376 => {
            7
        }
        384 => {
            8
        }
        392 => {
            9
        }
        65496 => {
            10
        }
        200 => {
            11
        }
        216 => {
            12
        }
        224 => {
            13
        }
        70064 => {
            14
        }
        _ => {
            -1
        }
    }
}

/// True when `d` is one of the 5 fast-path `TC_SAVE_BUF` byte offsets written unconditionally by `__xa_a64_tramp_entry`.
pub fn xcl_a64_fast_save_off_p(d: i64) -> bool {
    ((d == 16) || ((d == 24) || ((d == 80) || ((d == 96) || (d == 128)))))
}

/// Callee-saved register keys tracked for identity preservation on shim policy `pol` (excluding `x28=TCB` on `pk >= 7`,
/// `x29` caller FP on `pk == 8`, and `x19..x22` GC nil-cleared by `catch-f`/`catch-r`).
pub fn xcl_shim_cs_regs(arch: String, pol: Val) -> Val {
    let pk = al_at(pol, 0);
    let sub = (if (pol.len() > 2) { al_at(pol, 2) } else { None });
    if (pk < 4) {
        None
    } else if (arch == "aarch64") {
        if (pk == 7) {
            vec![19, 20, 21, 22, 23, 24, 25, 26, 27, 29, 30, 40, 41, 42, 43, 44, 45, 46, 47]
        } else if ((pk == 8) && (al_eq(sub, sym("catch-f")) || al_eq(sub, sym("catch-r")))) {
            vec![23, 24, 25, 26, 27, 30, 40, 41, 42, 43, 44, 45, 46, 47]
        } else if (pk == 8) {
            vec![19, 20, 21, 22, 23, 24, 25, 26, 27, 30, 40, 41, 42, 43, 44, 45, 46, 47]
        } else {
            vec![19, 20, 21, 22, 23, 24, 25, 26, 27, 28, 29, 30, 40, 41, 42, 43, 44, 45, 46, 47]
        }
    } else {
        vec![3, 5, 12, 13, 14, 15]
    }
}

/// Initial `(key . cs-id)` entry bindings for shim policy `pol`.
pub fn xcl_shim_cs_init(arch: String, pol: Val) -> Val {
    xcl_mapl(
        (|r| {
            cons(r, xcl_cs_id(r))
        }),
        xcl_shim_cs_regs(arch, pol)
    )
}

/// Verify every callee-saved register (and `x30`, plus special pointer identities `x28`/`x29`/`x9` on AArch64
/// `pk 7..8` helpers) still holds its exact incoming identity at exit.
pub fn xcl_shim_cs_check(cx: Val, i: i64, st: Val) -> Val {
    let pol = cx.get("pol");
    let pk = al_at(pol, 0);
    let bad = xcl_shim_cs_bad(st, xcl_shim_cs_regs(cx.get("arch"), pol), None);
    let cx1 = if bad.is_none() {
        cx
    } else {
        xcl_err_k(
            cx,
            i,
            "cs-id",
            concat("callee-saved/link register not preserved at shim exit: ", string_join(
                xcl_mapl(
                    (|k| {
                        xcl_kname(cx, k)
                    }),
                    bad
                ),
                ","
            ))
        )
    };
    if ((pk == 7) && ((!(xcl_rv(st, 28) == 11)) || (!(xcl_rv(st, 9) == 35)))) {
        xcl_err_k(cx1, i, "cs-sp", "special pointer register (x28/x9) not preserved at TC helper exit")
    } else if ((pk == 8) && ((!(xcl_rv(st, 28) == 11)) || (!(xcl_rv(st, 29) == 59)))) {
        xcl_err_k(
            cx1,
            i,
            "cs-sp",
            "special pointer register (x28/x29) not preserved at outlined helper exit"
        )
    } else {
        cx1
    }
}

/// Accumulate register keys in `ks` whose value in `st` does not equal `xcl-cs-id(k)`.
// local
fn xcl_shim_cs_bad(st: Val, ks: Val, acc: Val) -> Val {
    if ks.is_none() {
        reverse(acc)
    } else if (xcl_rv(st, head(ks)) == xcl_cs_id(head(ks))) {
        xcl_shim_cs_bad(st, tail(ks), acc)
    } else {
        xcl_shim_cs_bad(st, tail(ks), cons(head(ks), acc))
    }
}

/// Track exact canonical 15-slot `(buf_off, tcb_off)` transfers in `pk == 7` (`__xa_a64_tramp_tc_{save,rest}`):
/// `st[88]` holds the exact loaded canonical slot index `0..14` in `x16`; `st[87]` sets bit `s` ONLY when `x16`
/// is stored to the matching destination offset (`xcl-a64-tc-slot-tcb(s)` / `8*s`). Swapping any two slots fails.
pub fn xcl_shim_tc_helper_track(st_pre: Val, st_post: Val, ins: Val, sym_2: String) -> Val {
    let mem = al_at(ins, 4);
    let dsts = al_at(ins, 2);
    let zd = (if (al_at(ins, 8)).is_none() { None } else { al_at(ins, 8) });
    let srcs = al_at(ins, 3);
    let ea = (if mem.is_none() { None } else { xcl_ea(st_pre, mem) });
    let save_p = (sym_2 == "__xa_a64_tramp_tc_save");
    let rest_p = (sym_2 == "__xa_a64_tramp_tc_rest");
    if ((!ea.is_none()) &&
        (al_at(ea, 0) == 2) &&
        (al_at(mem, 4) == 1) &&
        (al_at(mem, 3) == 8) &&
        (dsts == vec![16])) {
        let sub = al_at(ea, 2);
        let d = al_at(ea, 1);
        if (al_truthy(&(save_p)) && ((sub == 11) || al_truthy(&(xcl_tcb_hi_p(sub))))) {
            xcl_set(st_post, 88, xcl_a64_tcb_to_slot(xcl_ea_tcb_off(ea)))
        } else if (al_truthy(&(rest_p)) && (sub == 35) && (d >= 0) && (d < 120) && ((d & 7) == 0)) {
            xcl_set(st_post, 88, (d >> 3))
        } else {
            xcl_set(st_post, 88, -1)
        }
    } else if ((!ea.is_none()) &&
        (al_at(ea, 0) == 2) &&
        (al_at(mem, 4) == 2) &&
        (al_at(mem, 3) == 8) &&
        (srcs == vec![16])) {
        let sub = al_at(ea, 2);
        let d = al_at(ea, 1);
        let tag = xcl_rv(st_pre, 88);
        if (al_truthy(&(save_p)) &&
            (sub == 35) &&
            (d >= 0) &&
            (d < 120) &&
            ((d & 7) == 0) &&
            (tag == (d >> 3))) {
            xcl_set(st_post, 87, (xcl_rv(st_post, 87) | al_wrap((1 << (tag & 63)))))
        } else if (al_truthy(&(rest_p)) &&
            ((sub == 11) || al_truthy(&(xcl_tcb_hi_p(sub)))) &&
            (tag >= 0) &&
            (tag < 15) &&
            (xcl_ea_tcb_off(ea) == xcl_a64_tc_slot_tcb(tag))) {
            xcl_set(st_post, 87, (xcl_rv(st_post, 87) | al_wrap((1 << (tag & 63)))))
        } else {
            st_post
        }
    } else if (al_truthy(&(xcl_int_in_p(16, dsts))) || al_truthy(&(xcl_int_in_p(16, zd)))) {
        xcl_set(st_post, 88, -1)
    } else {
        st_post
    }
}

/// Required `st[87]` progress bitmask at `ret` for each AArch64 `pk == 8` outlined trampoline helper subkind.
/// Bits 0..14: exact TC slot transfers; 16: x9[128]; 17: TCB[70040]; 18: TCB[344/70016]; 19: TCB[352/70024];
/// 20: TCB[360/70048]; 21: TCB[208]; 22: restore-complete; 23: entry-save-complete; 24..26: err/arena/unw cleanup.
pub fn xcl_shim_p8_req_mask(sub: Val) -> i64 {
    if al_eq(sub, sym("entry")) {
        12522508
    } else if al_eq(sub, sym("exit")) {
        5111808
    } else if al_eq(sub, sym("catch-f")) {
        120460300
    } else if al_eq(sub, sym("catch-r")) {
        123600896
    } else {
        -1
    }
}

/// Clear bitmask `bits` from `m`.
// local
fn xcl_bit_clr(m: i64, bits: i64) -> i64 {
    (m & (-1 ^ bits))
}

/// Invalidate the active `'tramp-entry` save-buffer token in cell `-3` if `[lo, end)` overlaps `[blo, blo+120)` or `[blo+128, blo+136)`.
pub fn xcl_shim_inval_sb_tok(st: Val, lo: i64, end: i64) -> Val {
    let bv3 = al_map_get_or(al_at(st, 1), -3, -1);
    let hit = if (xcl_k(bv3) == 5) {
        {
            let blo = xcl_splo(bv3);
            (
                ((lo < al_wrap((blo + 120))) && (end > blo)) ||
                ((lo < al_wrap((blo + 136))) && (end > al_wrap((blo + 128))))
            )
        }
    } else {
        None
    };
    if al_truthy(&(hit)) {
        vec![al_at(st, 0), map_del(al_at(st, 1), -3)]
    } else {
        st
    }
}

/// Validate a load of width `w` at byte offset `d` from `TC_SAVE_BUF (35)` under `pol`, returning an error string or nil.
pub fn xcl_shim_p8_buf_load_err(st: Val, pol: Val, d: i64, w: i64) -> Val {
    let pk = (if pol.is_none() { 0 } else { al_at(pol, 0) });
    let sub = (if ((!pol.is_none()) && (pol.len() > 2)) { al_at(pol, 2) } else { None });
    if (pk == 7) {
        if ((d >= 0) && (al_wrap((d + w)) <= 120)) {
            None
        } else {
            "TC save buffer load outside valid range"
        }
    } else if (!(pk == 8)) {
        "TC save buffer load outside valid range"
    } else if al_eq(sub, sym("entry")) {
        "TC save buffer load forbidden in outlined entry helper"
    } else if (!(((d >= 0) && (al_wrap((d + w)) <= 120)) || ((d >= 128) && (al_wrap((d + w)) <= 136)))) {
        "TC save buffer load outside valid range"
    } else if (al_eq(sub, sym("catch-f")) || (al_eq(sub, sym("exit")) && (!(xcl_rv(st, 85) == 1)))) {
        let fast_ok = al_or(
            (if (w == 8) { xcl_a64_fast_save_off_p(d) } else { None }),
            || if (w == 16) {
                if al_truthy(&(xcl_a64_fast_save_off_p(d))) {
                    xcl_a64_fast_save_off_p(al_wrap((d + 8)))
                } else {
                    None
                }
            } else {
                None
            }
        );
        if al_truthy(&(fast_ok)) {
            None
        } else if al_eq(sub, sym("exit")) {
            "non-fast-slot TC save buffer load without proven buf[128] != 0"
        } else {
            "TC save buffer load outside fast-path slots in catch_f"
        }
    } else {
        None
    }
}

/// Validate a `pk == 8` `'entry` store overlapping `[TCB+360..368)` (`TCB_TRAP_IP`): requires exact 8B `x11` (`catch_f`)
/// when `buf[128] == 0` (after 4 fast slots) and exact 8B `x12` (`catch_r`) when `buf[128] != 0` (after all 15 slots).
pub fn xcl_shim_p8_tcb360_store(st: Val, d: i64, w: i64, v: i64) -> Val {
    let fl = xcl_rv(st, 85);
    let m = xcl_rv(st, 87);
    if (!((d == 360) && (w == 8))) {
        cons(st, "partial or misaligned store to TCB trap IP [TCB+360]")
    } else if (fl == 3) {
        if (!(v == 155)) {
            cons(st, "outlined entry fast path (buf[128]==0) must store incoming x11 (catch_f) to TCB[360]")
        } else if (!((m & 5132) == 5132)) {
            cons(
                st,
                "outlined entry fast path must save all 4 fast TC slots before storing x11 (catch_f) to TCB[360]"
            )
        } else {
            cons(xcl_set(st, 87, (m | 1048576)), None)
        }
    } else if (fl == 1) {
        if (!(v == 219)) {
            cons(
                st,
                "outlined entry reentrant path (buf[128]!=0) must store incoming x12 (catch_r) to TCB[360]"
            )
        } else if (!((m & 32767) == 32767)) {
            cons(
                st,
                "outlined entry reentrant path must save all 15 TC slots before storing x12 (catch_r) to TCB[360]"
            )
        } else {
            cons(xcl_set(st, 87, (m | 1048576)), None)
        }
    } else {
        cons(st, "outlined entry must write buf[128] (0 or !=0) before storing catch handler to TCB[360]")
    }
}

/// Validate a `pk == 8` store to `TC_SAVE_BUF (35)`: allowed only in `'entry`, tracking exact `buf[128]` (`st[85]`)
/// and clearing overwritten slot bits (so only matching `xcl-shim-p8-track` TCB->buf transfers re-set them).
pub fn xcl_shim_p8_buf_store(st: Val, d: i64, w: i64, v: i64, pub_sc: bool, sub: Val) -> Val {
    let m0 = xcl_rv(st, 87);
    let fl = xcl_rv(st, 85);
    if (!(al_eq(sub, sym("entry")))) {
        cons(st, "TC save buffer store forbidden outside outlined entry helper")
    } else if ((d == 128) && (w == 8)) {
        if (v == xcl_pv(0)) {
            cons(xcl_set(xcl_set(st, 85, 3), 87, (xcl_bit_clr(m0, 1048576) | 8454144)), None)
        } else if ((v == 6) || (v == 14)) {
            let m1 = (xcl_bit_clr(m0, 9437184) | 65536);
            let m2 = (if ((m1 & 32767) == 32767) { (m1 | 8388608) } else { m1 });
            cons(xcl_set(xcl_set(st, 85, 1), 87, m2), None)
        } else {
            cons(
                xcl_set(xcl_set(st, 85, 2), 87, xcl_bit_clr(m0, 9502720)),
                "outlined entry buf[128] store must be an 8-byte exact 0 or nonzero flag"
            )
        }
    } else if ((d < 136) && (al_wrap((d + w)) > 128)) {
        cons(st, "outlined entry buf[128] store must be an 8-byte exact 0 or nonzero flag")
    } else if (!((d >= 0) && (al_wrap((d + w)) <= 120))) {
        cons(st, "TC save buffer store outside valid range")
    } else if (!(((d == 0) && ((v == 19) || al_truthy(&(pub_sc)))) ||
        ((d == 48) && (al_truthy(&(xcl_global_p(v))) || al_truthy(&(pub_sc)))) ||
        al_truthy(&(pub_sc)))) {
        cons(st, "invalid value stored to TC save buffer")
    } else {
        let s0 = (d >> 3);
        let s1 = (al_wrap((d + al_wrap((w - 1)))) >> 3);
        let smask = al_wrap((al_wrap((1 << (al_wrap((s1 + 1)) & 63))) - al_wrap((1 << (s0 & 63)))));
        let clr = (if (fl == 1) { (smask | 9437184) } else { smask });
        cons(xcl_set(st, 87, xcl_bit_clr(m0, clr)), None)
    }
}

/// Map an exact TCB control-store offset to its `pk == 8` progress bit for helper subkind `sub`, or 0.
// local
fn xcl_shim_p8_tcb_bit(sub: Val, to: i64) -> i64 {
    if (to == 70040) {
        131072
    } else if (to == 208) {
        if al_eq(sub, sym("catch-r")) {
            0
        } else {
            2097152
        }
    } else if al_eq(sub, sym("entry")) {
        if (to == 344) {
            262144
        } else if (to == 352) {
            524288
        } else {
            0
        }
    } else {
        if (to == 70016) {
            262144
        } else if (to == 70024) {
            524288
        } else if (al_eq(sub, sym("catch-r")) && (to == 70048)) {
            1048576
        } else {
            0
        }
    }
}

/// Track exact `TC_SAVE_BUF` slot transfers and TCB control stores in `pk == 8` (`__xa_a64_tramp_{entry,exit,catch_*}`).
pub fn xcl_shim_p8_track(st_pre: Val, st_post: Val, ins: Val, sub: Val) -> Val {
    let mem = al_at(ins, 4);
    let dsts = al_at(ins, 2);
    let zd = (if (al_at(ins, 8)).is_none() { None } else { al_at(ins, 8) });
    let srcs = al_at(ins, 3);
    let ea = (if mem.is_none() { None } else { xcl_ea(st_pre, mem) });
    let ent_p = al_eq(sub, sym("entry"));
    let rst_p = (al_eq(sub, sym("exit")) || al_eq(sub, sym("catch-f")));
    if ((!ea.is_none()) &&
        (al_at(ea, 0) == 2) &&
        (al_at(mem, 4) == 1) &&
        (al_at(mem, 3) == 8) &&
        (dsts == vec![16])) {
        let s = al_at(ea, 2);
        let d = al_at(ea, 1);
        if (al_truthy(&(ent_p)) && ((s == 11) || al_truthy(&(xcl_tcb_hi_p(s))))) {
            xcl_set(st_post, 88, xcl_a64_tcb_to_slot(xcl_ea_tcb_off(ea)))
        } else if (al_truthy(&(rst_p)) && (s == 35) && (d >= 0) && (d < 120) && ((d & 7) == 0)) {
            xcl_set(st_post, 88, (d >> 3))
        } else {
            xcl_set(st_post, 88, -1)
        }
    } else if ((!ea.is_none()) && (al_at(ea, 0) == 2) && (al_at(mem, 4) == 2) && (al_at(mem, 3) == 8)) {
        let s = al_at(ea, 2);
        let d = al_at(ea, 1);
        let tag = xcl_rv(st_pre, 88);
        let m0 = xcl_rv(st_post, 87);
        if (al_truthy(&(ent_p)) &&
            (s == 35) &&
            (d >= 0) &&
            (d < 120) &&
            ((d & 7) == 0) &&
            (srcs == vec![16]) &&
            (tag == (d >> 3))) {
            let m1 = (m0 | al_wrap((1 << (tag & 63))));
            xcl_set(st_post, 87, (if ((m1 & 32767) == 32767) { (m1 | 8388608) } else { m1 }))
        } else if ((s == 11) || al_truthy(&(xcl_tcb_hi_p(s)))) {
            let to = xcl_ea_tcb_off(ea);
            let cb = xcl_shim_p8_tcb_bit(sub, to);
            let sb = if (al_truthy(&(rst_p)) &&
                    (srcs == vec![16]) &&
                    (tag >= 0) &&
                    (tag < 15) &&
                    (to == xcl_a64_tc_slot_tcb(tag))) {
                al_wrap((1 << (tag & 63)))
            } else {
                0
            };
            let m1 = (m0 | (cb | sb));
            let m2 = if (al_eq(sub, sym("exit")) && (xcl_rv(st_pre, 85) == 3) && ((m1 & 2102284) == 2102284)) {
                (m1 | 4194304)
            } else {
                m1
            };
            if (m2 == m0) {
                st_post
            } else {
                xcl_set(st_post, 87, m2)
            }
        } else {
            st_post
        }
    } else if (al_truthy(&(xcl_int_in_p(16, dsts))) || al_truthy(&(xcl_int_in_p(16, zd)))) {
        xcl_set(st_post, 88, -1)
    } else {
        st_post
    }
}

/// True when decoded instruction map `im[0..n)` contains an allowlisted call with tag `want-ck`.
pub fn xcl_shim_has_call_kind_p(im: Val, i: i64, n: i64, want_ck: Val) -> bool {
    if (i >= n) {
        None
    } else if al_truthy(&({
        let ins = im.get(i);
        ((!ins.is_none()) && ((al_at(ins, 1) == 18) && al_eq(al_at(ins, 10), want_ck)))
    })) {
        true
    } else {
        xcl_shim_has_call_kind_p(im, al_wrap((i + 1)), n, want_ck)
    }
}

/// Resolve shim policy (vec pk 0 op-row) using optional precomputed `smap` (`xcl-shim-ops-map`), or nil.
pub fn xcl_shim_policy_with(arch: String, name: String, smap: Val) -> Val {
    if ((arch == "aarch64") &&
        ((name == "__xa_a64_tramp_tc_save") || (name == "__xa_a64_tramp_tc_rest"))) {
        vec![7, 0, None]
    } else if ((arch == "aarch64") && (name == "__xa_a64_tramp_entry")) {
        vec![8, 0, sym("entry")]
    } else if ((arch == "aarch64") && (name == "__xa_a64_tramp_exit")) {
        vec![8, 0, sym("exit")]
    } else if ((arch == "aarch64") && (name == "__xa_a64_tramp_catch_f")) {
        vec![8, 0, sym("catch-f")]
    } else if ((arch == "aarch64") && (name == "__xa_a64_tramp_catch_r")) {
        vec![8, 0, sym("catch-r")]
    } else if ((name.len() > 11) &&
        ((&name[0..11] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "xa_lf_fast_")) {
        let row = xcl_shim_op_lookup((&name[11..name.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */), smap);
        if row.is_none() {
            None
        } else {
            vec![5, 0, row]
        }
    } else if ((name.len() > 11) &&
        ((&name[0..11] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "xa_lf_slow_")) {
        let row = xcl_shim_op_lookup((&name[11..name.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */), smap);
        if row.is_none() {
            None
        } else {
            vec![6, 0, row]
        }
    } else {
        let row = xcl_shim_op_lookup(name, smap);
        if row.is_none() {
            None
        } else {
            vec![4, 0, row]
        }
    }
}

/// Resolve shim policy (vec pk 0 op-row) for a C-ABI shim or AArch64 TC/outlined trampoline helper, or nil.
pub fn xcl_shim_policy(arch: String, name: String) -> Val {
    xcl_shim_policy_with(arch, name, None)
}

/// List of all C-ABI shim symbol names (plus AArch64 TC and outlined trampoline helpers) for default `--ct-leaf` discovery.
pub fn xcl_shim_known_names(arch: String) -> Val {
    xcl_shim_known_loop(xcl_shim_ops(), if (arch == "aarch64") {
        vec![
            "__xa_a64_tramp_entry",
            "__xa_a64_tramp_exit",
            "__xa_a64_tramp_catch_f",
            "__xa_a64_tramp_catch_r",
            "__xa_a64_tramp_tc_save",
            "__xa_a64_tramp_tc_rest"
        ]
    } else {
        None
    })
}

/// Accumulate `(base xa_lf_fast_<base> xa_lf_slow_<base>)` for every row of `xcl-shim-ops`.
// local
fn xcl_shim_known_loop(rows: Val, acc: Val) -> Val {
    if rows.is_none() {
        acc
    } else {
        let b = caar(rows);
        xcl_shim_known_loop(tail(rows), cons(b, cons(concat("xa_lf_fast_", b), cons(concat("xa_lf_slow_", b), acc))))
    }
}

/// True when `v` is a `GLOBAL` pointer (plain `27` or catch-tagged `27 + 64*(ci+1)`).
pub fn xcl_global_p(v: i64) -> bool {
    ((v & 63) == 27)
}

/// Extract catch-handler instruction index from a catch-tagged `GLOBAL(ci)`, or -1 if untagged.
pub fn xcl_global_ci(v: i64) -> i64 {
    if (al_truthy(&(xcl_global_p(v))) && (v > 27)) {
        al_wrap(((v >> 6) - 1))
    } else {
        -1
    }
}

/// Tag `GLOBAL` with catch-handler instruction index `ci` (`ci >= 0`).
pub fn xcl_global_with_ci(ci: i64) -> i64 {
    al_wrap((27 + al_wrap((64 * al_wrap((ci + 1))))))
}

/// Build a section-scoped reverse map `(addr -> sym-name | 'dup)` over executable symbols in section `want-shndx`
/// (or all executable sections when `want-shndx < 0` on linked ELFs). Collisions record `'dup` fail-closed.
pub fn xcl_addr_sym_map_sec(syms: Val, want_shndx: i64) -> Val {
    al_map_fold((|acc, nm, e| {
        if (vecp(e) && ((want_shndx < 0) || ((e.len() > 3) && (al_at(e, 3) == want_shndx)))) {
            let a = al_at(e, 1);
            let prev = acc.get(a);
            let nv = (if prev.is_none() { nm } else { (if (prev == nm) { nm } else { sym("dup") }) });
            map_put(acc, a, nv)
        } else {
            acc
        }
    }), HashMap::new(), syms)
}

/// Backwards-compatible wrapper over `xcl-addr-sym-map-sec` without section filtering.
pub fn xcl_addr_sym_map(syms: Val) -> Val {
    xcl_addr_sym_map_sec(syms, -1)
}

/// Find section index matching `name` in ELF section header string table with strict bounds checking, or -1.
// local
fn xcl_find_sec_named(s: String, shoff: i64, shnum: i64, shstr_off: i64, i: i64, name: String) -> i64 {
    if (i >= shnum) {
        -1
    } else {
        let noff = bytes_u32_at(s, al_wrap((shoff + al_wrap((i * 64)))));
        let p = al_wrap((shstr_off + noff));
        if ((noff >= 0) && (p < s.len()) && (xcl_cstr(s, p) == name)) {
            i
        } else {
            xcl_find_sec_named(s, shoff, shnum, shstr_off, al_wrap((i + 1)), name)
        }
    }
}

/// Collect ALL `SHT_RELA` (and fail-closed `SHT_REL`) sections by their `sh_info` target section index, resolving
/// each `SHT_RELA` section via its own validated `sh_link` `SHT_SYMTAB` and validating all `sh_entsize == 24` fields.
/// Returns `(vec etype sec-map)` where `sec-map[shndx]` is the relocation list, `'bad`, or `'rel-bad`.
pub fn xcl_elf_text_relas(s: String, shoff: i64, shnum: i64, etype: i64) -> Val {
    let sym_idx = xcl_find_symtab(s, shoff, 0, shnum);
    if (sym_idx < 0) {
        vec![etype, HashMap::new()]
    } else {
        let ssh = xcl_shdr(s, shoff, sym_idx);
        let soff = al_at(ssh, 3);
        let ssz = al_at(ssh, 4);
        let sent = al_at(ssh, 7);
        if ((soff < 0) ||
            (ssz < 0) ||
            (!(sent == 24)) ||
            (!(al_mod(ssz, 24) == 0)) ||
            (al_wrap((soff + ssz)) > s.len())) {
            vec![etype, sym("bad")]
        } else {
            vec![etype, xcl_elf_sec_relas_loop(s, shoff, shnum, sym_idx, 0, HashMap::new())]
        }
    }
}

/// Walk all section headers 0..shnum-1, indexing every `SHT_RELA (4)` / `SHT_REL (9)` section by `sh_info` and
/// validating each `SHT_RELA`'s own `sh_link` symbol table and `sh_entsize == 24`.
// local
fn xcl_elf_sec_relas_loop(s: String, shoff: i64, shnum: i64, sym_idx: i64, i: i64, acc: Val) -> Val {
    if (i >= shnum) {
        acc
    } else {
        let sh = xcl_shdr(s, shoff, i);
        let sty = al_at(sh, 0);
        let roff = al_at(sh, 3);
        let rsz = al_at(sh, 4);
        let lk = al_at(sh, 5);
        let info = al_at(sh, 6);
        let rent = al_at(sh, 7);
        if (sty == 9) {
            xcl_elf_sec_relas_loop(s, shoff, shnum, sym_idx, al_wrap((i + 1)), map_put(acc, info, sym("rel-bad")))
        } else if (sty == 4) {
            let prev = acc.get(info);
            let lk_ok = ((lk >= 0) && ((lk < shnum) && (lk == sym_idx)));
            let lsh = (if al_truthy(&(lk_ok)) { xcl_shdr(s, shoff, lk) } else { None });
            let l_ok = if al_truthy(&(lk_ok)) {
                (
                    (al_at(lsh, 0) == 2) &&
                    (
                        (al_at(lsh, 7) == 24) &&
                        (
                            (al_at(lsh, 3) >= 0) &&
                            (
                                (al_at(lsh, 4) >= 0) &&
                                ((al_mod(al_at(lsh, 4), 24) == 0) && (al_wrap((al_at(lsh, 3) + al_at(lsh, 4))) <= s.len()))
                            )
                        )
                    )
                )
            } else {
                None
            };
            let r_ok = (
                (rent == 24) &&
                ((roff >= 0) && ((rsz >= 0) && ((al_mod(rsz, 24) == 0) && (al_wrap((roff + rsz)) <= s.len()))))
            );
            if (al_eq(prev, sym("bad")) ||
                al_eq(prev, sym("rel-bad")) ||
                (!al_truthy(&(l_ok))) ||
                (!al_truthy(&(r_ok)))) {
                xcl_elf_sec_relas_loop(s, shoff, shnum, sym_idx, al_wrap((i + 1)), map_put(acc, info, sym("bad")))
            } else {
                let rs = xcl_elf_rela_loop(s, roff, al_wrap(al_div(rsz, 24)), al_at(lsh, 3), al_wrap(al_div(al_at(lsh, 4), 24)), 0, None);
                xcl_elf_sec_relas_loop(s, shoff, shnum, sym_idx, al_wrap((i + 1)), map_put(acc, info, (if prev.is_none() { rs } else { xav_append_fast(prev, rs) })))
            }
        } else {
            xcl_elf_sec_relas_loop(s, shoff, shnum, sym_idx, al_wrap((i + 1)), acc)
        }
    }
}

/// Scan every `.rela.text` entry safely using `bytes-u32-at` (`r_type`, `r_sym`) and signed `bytes-i64-at` (`r_addend`).
// local
fn xcl_elf_rela_loop(s: String, roff: i64, rn: i64, soff: i64, sn: i64, i: i64, acc: Val) -> Val {
    if (i >= rn) {
        reverse(acc)
    } else {
        let e = al_wrap((roff + al_wrap((i * 24))));
        let off = bytes_u64_at(s, e);
        let rt = bytes_u32_at(s, al_wrap((e + 8)));
        let si = bytes_u32_at(s, al_wrap((e + 12)));
        let addend = bytes_i64_at(s, al_wrap((e + 16)));
        if (!(al_truthy(&(fixnump(off))) &&
            al_truthy(&(fixnump(addend))) &&
            (off >= 0) &&
            (si >= 0) &&
            (si < sn))) {
            xcl_elf_rela_loop(s, roff, rn, soff, sn, al_wrap((i + 1)), cons(vec![-1, rt, -1, -1, 0, 0], acc))
        } else {
            let se = al_wrap((soff + al_wrap((si * 24))));
            let st_type = (al_at(s, al_wrap((se + 4))) & 15);
            let st_shndx = bytes_u16_at(s, al_wrap((se + 6)));
            let st_val = bytes_u64_at(s, al_wrap((se + 8)));
            if (!al_truthy(&(fixnump(st_val)))) {
                xcl_elf_rela_loop(s, roff, rn, soff, sn, al_wrap((i + 1)), cons(vec![off, rt, -1, -1, 0, 0], acc))
            } else {
                xcl_elf_rela_loop(s, roff, rn, soff, sn, al_wrap((i + 1)), cons(vec![off, rt, st_type, st_shndx, st_val, addend], acc))
            }
        }
    }
}

/// Binary search `im[lo..hi]` (strictly sorted by byte offset `ins[11]`) for instruction containing `rel-off`, or -1.
// local
fn xcl_find_ins_bsearch(im: Val, lo: i64, hi: i64, rel_off: i64) -> i64 {
    if (lo > hi) {
        -1
    } else {
        let mid = (al_wrap((lo + hi)) >> 1);
        let ins = im.get(mid);
        let ioff = al_at(ins, 11);
        let ilen = al_at(ins, 0);
        if (rel_off < ioff) {
            xcl_find_ins_bsearch(im, lo, al_wrap((mid - 1)), rel_off)
        } else if (rel_off >= al_wrap((ioff + ilen))) {
            xcl_find_ins_bsearch(im, al_wrap((mid + 1)), hi, rel_off)
        } else {
            mid
        }
    }
}

/// Find the instruction index containing byte offset `rel-off` (`0 <= rel-off < size`) in O(1) exact / O(log N) interior, or -1.
// local
fn xcl_find_ins_at_off(im: Val, om: Val, n: i64, rel_off: i64) -> i64 {
    let exact = om.get(rel_off);
    if al_truthy(&(fixnump(exact))) {
        exact
    } else {
        xcl_find_ins_bsearch(im, 0, al_wrap((n - 1)), rel_off)
    }
}

/// Validate EVERY `SHT_RELA` relocation targeting `sym-shndx` overlapping `[addr, addr + size)` in an `ET_REL` object
/// (fail closed on any branch/call relocation, `SHT_REL`, symbol-targeted relocation, or unexpected type) and extract
/// intra-function catch leaders for slow shims (`pk == 6`). Returns `(vec catch-map catch-leaders errs)`.
pub fn xcl_shim_check_relas(rel_info: Val, sym_shndx: i64, im: Val, om: Val, n: i64, addr: i64, size: i64, arch: String, pk: i64, asym: Val) -> Val {
    if (rel_info.is_none() || (!vecp(rel_info))) {
        vec![HashMap::new(), None, None]
    } else {
        let etype = al_at(rel_info, 0);
        let sec_map = al_at(rel_info, 1);
        if (!(etype == 1)) {
            vec![HashMap::new(), None, None]
        } else if al_eq(sec_map, sym("bad")) {
            vec![HashMap::new(), None, vec![": corrupt relocation/symtab section in ET_REL object"]]
        } else if (sym_shndx < 0) {
            vec![HashMap::new(), None, None]
        } else {
            let relas = sec_map.get(sym_shndx);
            if al_eq(relas, sym("bad")) {
                vec![HashMap::new(), None, vec![": corrupt SHT_RELA section in ET_REL object"]]
            } else if al_eq(relas, sym("rel-bad")) {
                vec![
                    HashMap::new(),
                    None,
                    vec![": unsupported SHT_REL section targeting shim section (fail closed)"]
                ]
            } else {
                xcl_shim_rela_loop(relas, sym_shndx, im, om, n, addr, al_wrap((addr + size)), arch, pk, asym, HashMap::new(), HashMap::new(), None, None)
            }
        }
    }
}

/// Conservative byte width patched by ELF64 relocation type `rt` on `arch` (used for boundary-overlap detection).
// local
fn xcl_rela_patch_width(arch: String, rt: i64) -> i64 {
    if (rt == 0) {
        0
    } else if (arch == "aarch64") {
        if ((rt == 258) || (rt == 262) || ((rt >= 273) && (rt <= 313))) {
            4
        } else {
            8
        }
    } else if ((rt == 14) || (rt == 15)) {
        1
    } else if ((rt == 12) || (rt == 13)) {
        2
    } else if ((rt == 2) ||
        (rt == 3) ||
        (rt == 4) ||
        (rt == 9) ||
        (rt == 10) ||
        (rt == 11) ||
        (rt == 41) ||
        (rt == 42)) {
        4
    } else {
        8
    }
}

/// True when relocation `(rt, st-ty, st-sh)` at symbol-relative offset `rel-off` patches the exact allowed operand field
/// of decoded instruction `ins` (`ioff..ioff+ilen`) without straddling instructions or touching opcodes.
// local
fn xcl_shim_rela_field_ok_p(a64: bool, rt: i64, st_ty: i64, st_sh: i64, text_idx: i64, rel_off: i64, pwid: i64, ins: Val) -> bool {
    if (ins.is_none() || (!(st_ty == 3))) {
        None
    } else {
        let op = al_at(ins, 1);
        let mem = al_at(ins, 4);
        let txt = al_at(ins, 6);
        let ioff = al_at(ins, 11);
        let ilen = al_at(ins, 0);
        if (rel_off >= ioff) {
            if (al_wrap((rel_off + pwid)) <= al_wrap((ioff + ilen))) {
                if al_truthy(&(a64)) {
                    (
                        (rel_off == ioff) &&
                        (
                            (ilen == 4) &&
                            (
                                ((rt == 275) && ((op == 12) && (txt == "adrp"))) ||
                                ((rt == 277) && ((op == 11) && (txt == "add")))
                            )
                        )
                    )
                } else {
                    (
                        (rt == 2) &&
                        (
                            (pwid == 4) &&
                            (
                                (rel_off == al_wrap((al_wrap((ioff + ilen)) - 4))) &&
                                (
                                    (!mem.is_none()) &&
                                    (
                                        (al_at(mem, 0) == -2) &&
                                        (
                                            ((op == 12) || ((op == 1) || ((op == 0) && (txt == "mov")))) &&
                                            ((!(st_sh == text_idx)) || (op == 12))
                                        )
                                    )
                                )
                            )
                        )
                    )
                }
            } else {
                None
            }
        } else {
            None
        }
    }
}

/// Fold `SHT_RELA` records whose patch span `[roff, roff+pwid)` overlaps `[addr, end)`, validating each relocation.
// local
fn xcl_shim_rela_loop(relas: Val, text_idx: i64, im: Val, om: Val, n: i64, addr: i64, end: i64, arch: String, pk: i64, asym: Val, cm: Val, lset: Val, leaders: Val, errs: Val) -> Val {
    if relas.is_none() {
        vec![cm, leaders, reverse(errs)]
    } else {
        let r = head(relas);
        let roff = al_at(r, 0);
        let rt = al_at(r, 1);
        let st_ty = al_at(r, 2);
        let st_sh = al_at(r, 3);
        let st_val = al_at(r, 4);
        let addend = al_at(r, 5);
        let pwid = xcl_rela_patch_width(arch, rt);
        let rend = (if (roff < 0) { -1 } else { al_wrap((roff + pwid)) });
        if (roff < 0) {
            xcl_shim_rela_loop(tail(relas), text_idx, im, om, n, addr, end, arch, pk, asym, cm, lset, leaders, cons(": malformed SHT_RELA entry (out-of-range offset/sym/addend)", errs))
        } else if ((pwid <= 0) || (roff >= end) || (rend <= addr)) {
            xcl_shim_rela_loop(tail(relas), text_idx, im, om, n, addr, end, arch, pk, asym, cm, lset, leaders, errs)
        } else if ((roff < addr) || (rend > end)) {
            xcl_shim_rela_loop(tail(relas), text_idx, im, om, n, addr, end, arch, pk, asym, cm, lset, leaders, cons(
                concat(": SHT_RELA patch span [0x", xcl_hex(roff), "..0x", xcl_hex(rend), ") partially overlaps audited symbol boundary"),
                errs
            ))
        } else {
            let rel_off = al_wrap((roff - addr));
            let ii = xcl_find_ins_at_off(im, om, n, rel_off);
            let ins = (if (ii >= 0) { im.get(ii) } else { None });
            let op = (if ins.is_none() { -1 } else { al_at(ins, 1) });
            let a64 = (arch == "aarch64");
            let kind_ok = xcl_shim_rela_field_ok_p(a64, rt, st_ty, st_sh, text_idx, rel_off, pwid, ins);
            if (!al_truthy(&(kind_ok))) {
                xcl_shim_rela_loop(tail(relas), text_idx, im, om, n, addr, end, arch, pk, asym, cm, lset, leaders, cons(
                    concat("+0x", xcl_hex(rel_off), ": forbidden or unmodeled SHT_RELA relocation (type ", rt.to_string(), ", sym-type ", st_ty.to_string(), ") on op ", op.to_string()),
                    errs
                ))
            } else if (st_sh == text_idx) {
                let tgt = if al_truthy(&(a64)) {
                    al_wrap((st_val + addend))
                } else {
                    al_wrap((al_wrap((st_val + addend)) + 4))
                };
                let tnm = (if asym.is_none() { None } else { asym.get(tgt) });
                let in_fn = ((tgt > addr) && (tgt < end));
                let ti = (if al_truthy(&(in_fn)) { om.get(al_wrap((tgt - addr))) } else { None });
                if (!((pk == 6) || (pk == 8))) {
                    xcl_shim_rela_loop(tail(relas), text_idx, im, om, n, addr, end, arch, pk, asym, cm, lset, leaders, cons(concat("+0x", xcl_hex(rel_off), ": .text relocation forbidden outside slow shim"), errs))
                } else if (al_truthy(&(in_fn)) && (!ti.is_none())) {
                    let seen_p = lset.contains_key(ti);
                    xcl_shim_rela_loop(tail(relas), text_idx, im, om, n, addr, end, arch, pk, asym, map_put(cm, ii, ti), (if al_truthy(&(seen_p)) { lset } else { map_put(lset, ti, true) }), (if al_truthy(&(seen_p)) { leaders } else { cons(ti, leaders) }), errs)
                } else if (tnm == "rt_bad_ret") {
                    xcl_shim_rela_loop(tail(relas), text_idx, im, om, n, addr, end, arch, pk, asym, cm, lset, leaders, errs)
                } else {
                    xcl_shim_rela_loop(tail(relas), text_idx, im, om, n, addr, end, arch, pk, asym, cm, lset, leaders, cons(
                        concat("+0x", xcl_hex(rel_off), ": unallowlisted .text relocation target 0x", xcl_hex(tgt)),
                        errs
                    ))
                }
            } else {
                xcl_shim_rela_loop(tail(relas), text_idx, im, om, n, addr, end, arch, pk, asym, cm, lset, leaders, errs)
            }
        }
    }
}

/// Arity (`nargs` in {1, 3, 4, 5, 6, 7, 8, 9, 11, 12}) of a fast or slow C-ABI crypto shim policy `pol`, or 0.
pub fn xcl_shim_nargs(pol: Val) -> i64 {
    let pk = al_at(pol, 0);
    if (((pk == 5) || (pk == 6)) && (pol.len() > 2) && (!((al_at(pol, 2)).is_none()))) {
        nth(3, al_at(pol, 2))
    } else {
        0
    }
}

/// True when an incoming stack-arg read over `[lo, end)` is inside the exact caller stack-arg window for `pol`.
pub fn xcl_shim_stack_arg_ok_p(arch: String, pol: Val, lo: i64, end: i64) -> bool {
    let na = xcl_shim_nargs(pol);
    if (arch == "aarch64") {
        (
            (na > 8) &&
            (
                (lo >= 0) &&
                (
                    (end <= al_wrap((8 * al_wrap((na - 8))))) &&
                    (((lo & 7) == 0) && ((al_wrap((end - lo)) == 8) || (al_wrap((end - lo)) == 16)))
                )
            )
        )
    } else {
        (
            (na > 6) &&
            (
                (lo >= 8) &&
                (
                    (end <= al_wrap((8 + al_wrap((8 * al_wrap((na - 6))))))) &&
                    (((lo & 7) == 0) && (al_wrap((end - lo)) == 8))
                )
            )
        )
    }
}

/// Check whether an external branch (`op` in 3..5) to symbol `tnm` is exact-allowlisted for `pol`.
/// Returns -2 (allowed external transfer checking balanced sp + zero secrets), -3 (noreturn trap), or -1 (reject).
pub fn xcl_shim_ext_branch_kind(pol: Val, op: i64, tnm: Val) -> i64 {
    let pk = al_at(pol, 0);
    let row = (if (pol.len() > 2) { al_at(pol, 2) } else { None });
    if (tnm.is_none() || (!stringp(tnm)) || (pk < 4)) {
        -1
    } else if ((pk == 4) &&
        ((op == 3) || (op == 4)) &&
        (!row.is_none()) &&
        (tnm == concat("xa_lf_slow_", nth(0, row)))) {
        -2
    } else if ((pk == 5) && (op == 5) && (!row.is_none()) && (nth(3, row) <= 6) && (tnm == nth(1, row))) {
        -2
    } else if (((pk == 6) || (pk == 8)) && (tnm == "rt_err_catch_depth")) {
        -3
    } else {
        -1
    }
}

/// Check whether a direct `call`/`bl` to symbol `tnm` is exact-allowlisted for `pol`, returning its summary tag or nil.
/// Distinguishes AEAD `*_open` exports (`'export-open`), integer unboxing (`'ffi-unbox`), and AArch64 outlined helpers.
pub fn xcl_shim_call_kind(arch: String, pol: Val, tnm: Val) -> Val {
    let pk = al_at(pol, 0);
    let row = (if (pol.len() > 2) { al_at(pol, 2) } else { None });
    if (tnm.is_none() || (!stringp(tnm))) {
        None
    } else if ((pk == 5) && (!row.is_none()) && (nth(3, row) > 6) && (tnm == nth(1, row))) {
        sym("rt-zc")
    } else if ((pk == 8) && (arch == "aarch64")) {
        let sub = (if (pol.len() > 2) { al_at(pol, 2) } else { None });
        if al_eq(sub, sym("entry")) {
            None
        } else if ((tnm == "__xa_a64_tramp_tc_rest") && (al_eq(sub, sym("exit")) || al_eq(sub, sym("catch-r")))) {
            sym("tc-rest")
        } else if (((tnm == "rt_ffi_set_last_err_val") || (tnm == "rt_ffi_set_last_err_val_h")) &&
            (al_eq(sub, sym("catch-f")) || al_eq(sub, sym("catch-r")))) {
            sym("cleanup-err")
        } else if ((tnm == "rt_arena_unwind_to_depth") &&
            (al_eq(sub, sym("catch-f")) || al_eq(sub, sym("catch-r")))) {
            sym("cleanup-arena")
        } else if (tnm == "rt_ffi_cleanup_unwind") {
            sym("cleanup-unw")
        } else if ((tnm == "rt_lib_exit_maybe_trim") && al_eq(sub, sym("exit"))) {
            sym("cleanup-trim")
        } else {
            None
        }
    } else if (!(pk == 6)) {
        None
    } else if ((tnm == "rt_lib_enter") || (tnm == "rt_lib_attach_tc")) {
        sym("tc-init")
    } else if ((arch == "aarch64") && (tnm == "__xa_a64_tramp_tc_save")) {
        sym("tc-save")
    } else if ((arch == "aarch64") && (tnm == "__xa_a64_tramp_tc_rest")) {
        sym("tc-rest")
    } else if ((arch == "aarch64") && (tnm == "__xa_a64_tramp_entry")) {
        sym("tramp-entry")
    } else if ((arch == "aarch64") && (tnm == "__xa_a64_tramp_exit")) {
        sym("tramp-exit")
    } else if ((arch == "aarch64") && (tnm == "__xa_a64_tramp_catch_f")) {
        sym("tramp-catch-f")
    } else if ((arch == "aarch64") && (tnm == "__xa_a64_tramp_catch_r")) {
        sym("tramp-catch-r")
    } else if ((tnm == "rt_ffi_u64_to_val") || (tnm == "rt_ffi_i64_to_val")) {
        sym("ffi-box")
    } else if (tnm == "rt_ffi_val_to_i64") {
        sym("ffi-unbox")
    } else if ((!row.is_none()) && (tnm == nth(2, row))) {
        if (al_truthy(&(xav_str_ends_with_p(tnm, "-open"))) ||
            al_truthy(&(xav_str_ends_with_p(tnm, "-open-noclobb")))) {
            sym("export-open")
        } else {
            sym("export")
        }
    } else if ((tnm == "rt_ffi_set_last_err_val") || (tnm == "rt_ffi_set_last_err_val_h")) {
        sym("cleanup-err")
    } else if (tnm == "rt_arena_unwind_to_depth") {
        sym("cleanup-arena")
    } else if (tnm == "rt_ffi_cleanup_unwind") {
        sym("cleanup-unw")
    } else {
        None
    }
}

/// Fast integer membership in short register-key list `xs` (zero generic `equal` dispatch).
pub fn xcl_int_in_p(x: i64, xs: Val) -> bool {
    if xs.is_none() {
        None
    } else if (head(xs) == x) {
        true
    } else {
        xcl_int_in_p(x, tail(xs))
    }
}

/// True when any element of `xs` equals `a` or `b`.
// local
fn xcl_int_in2_p(a: i64, b: i64, xs: Val) -> bool {
    if xs.is_none() {
        None
    } else if ((head(xs) == a) || (head(xs) == b)) {
        true
    } else {
        xcl_int_in2_p(a, b, tail(xs))
    }
}

/// Check TC-free register discipline on `pk in {4, 5}`: forbid ALL reads, writes, or memory references of
/// `r15` (x86-64) or `x28`/`x18` (AArch64) with zero temporary list allocation.
pub fn xcl_shim_tc_reg_err(arch: String, pk: i64, ins: Val) -> Val {
    if (!((pk == 4) || (pk == 5))) {
        None
    } else {
        let mem = al_at(ins, 4);
        let ds = al_at(ins, 2);
        let ss = al_at(ins, 3);
        if (arch == "aarch64") {
            if (al_truthy(&(xcl_int_in2_p(28, 18, ds))) ||
                al_truthy(&(xcl_int_in2_p(28, 18, ss))) ||
                ((!mem.is_none()) &&
                    ((al_at(mem, 0) == 28) ||
                        (al_at(mem, 0) == 18) ||
                        (al_at(mem, 1) == 28) ||
                        (al_at(mem, 1) == 18)))) {
                "TC-free shim must not read or write x28/x18"
            } else {
                None
            }
        } else if (al_truthy(&(xcl_int_in_p(15, ds))) ||
            al_truthy(&(xcl_int_in_p(15, ss))) ||
            ((!mem.is_none()) && ((al_at(mem, 0) == 15) || (al_at(mem, 1) == 15)))) {
            "TC-free shim must not read or write r15"
        } else {
            None
        }
    }
}

/// Check register-preservation write-set contract on `pk == 7` (`x16/x17/flags`) and `pk == 8` `'entry`
/// (`x9..x12/x16/x17/flags`, matching caller `'tramp-entry` clobber summary) with zero list allocation.
pub fn xcl_shim_tc_helper_err(pol: Val, ins: Val) -> Val {
    let pk = al_at(pol, 0);
    let sub = (if (pol.len() > 2) { al_at(pol, 2) } else { None });
    let ds = al_at(ins, 2);
    let zd = (if (al_at(ins, 8)).is_none() { None } else { al_at(ins, 8) });
    if (pk == 7) {
        if (al_truthy(&(xcl_shim_dsts_p7_ok(ds))) && al_truthy(&(xcl_shim_dsts_p7_ok(zd)))) {
            None
        } else {
            "TC save/restore helper must only write x16/x17/flags"
        }
    } else if ((pk == 8) && al_eq(sub, sym("entry"))) {
        if (al_truthy(&(xcl_shim_dsts_p8e_ok(ds))) && al_truthy(&(xcl_shim_dsts_p8e_ok(zd)))) {
            None
        } else {
            "outlined tramp entry helper must only write x9..x12/x16/x17/flags"
        }
    } else {
        None
    }
}

/// True when every destination key in `ds` is in `{16, 17, 80}`.
// local
fn xcl_shim_dsts_p7_ok(ds: Val) -> bool {
    if ds.is_none() {
        true
    } else if al_truthy(&({
        let k = head(ds);
        ((k == 16) || ((k == 17) || (k == 80)))
    })) {
        xcl_shim_dsts_p7_ok(tail(ds))
    } else {
        None
    }
}

/// True when every destination key in `ds` is in `{9, 10, 11, 12, 16, 17, 80}`.
// local
fn xcl_shim_dsts_p8e_ok(ds: Val) -> bool {
    if ds.is_none() {
        true
    } else if al_truthy(&({
        let k = head(ds);
        (((k >= 9) && (k <= 12)) || ((k == 16) || ((k == 17) || (k == 80))))
    })) {
        xcl_shim_dsts_p8e_ok(tail(ds))
    } else {
        None
    }
}

/// Check whether falling off the end of symbol `sym` at `addr + size` is allowed (only `alien_<op>` -> `xa_lf_fast_<op>`).
pub fn xcl_shim_fallthrough_ok_p(cx: Val) -> bool {
    let pol = cx.get("pol");
    let pk = al_at(pol, 0);
    let row = (if (pol.len() > 2) { al_at(pol, 2) } else { None });
    let asym = cx.get("asym");
    (
        (pk == 4) &&
        (
            (!row.is_none()) &&
            (
                asym.is_none() ||
                (asym.get(al_wrap((cx.get("addr") + cx.get("size")))) == concat("xa_lf_fast_", nth(0, row)))
            )
        )
    )
}

/// Apply a caller-saved register clobber set (setting each key to `15` = UNDEF/clobbered) after an allowlisted call.
// local
fn xcl_shim_clobber(st: Val, ks: Val) -> Val {
    if ks.is_none() {
        st
    } else {
        xcl_shim_clobber(xcl_set(st, head(ks), 15), tail(ks))
    }
}

/// Check that none of `ks` hold a secret (`2`), clobbered (`15`), or (unless allowed) verdict (`22`/`30`) before a call.
// local
fn xcl_shim_arg_bad_p(st: Val, ks: Val, allow_vd: bool) -> bool {
    if ks.is_none() {
        None
    } else if al_truthy(&({
        let v = xcl_rv(st, head(ks));
        if (v == 2) {
            true
        } else {
            if (v == 15) {
                true
            } else {
                (if (!al_truthy(&(allow_vd))) { xcl_verdict_p(v) } else { None })
            }
        }
    })) {
        true
    } else {
        xcl_shim_arg_bad_p(st, tail(ks), allow_vd)
    }
}

/// All caller-saved GPRs + vector registers + flags for SysV x86-64 or AAPCS64.
// local
fn xcl_shim_call_clob(a64: bool) -> Val {
    if al_truthy(&(a64)) {
        xav_append_fast(
            vec![0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 30, 80],
            xav_append_fast(xcl_range(32, 40, None), xcl_range(48, 64, None))
        )
    } else {
        xav_append_fast(vec![0, 1, 2, 6, 7, 8, 9, 10, 11, 80], xcl_range(16, 80, None))
    }
}

/// Invalidate all frame cells (`c >= 0`) strictly below `sp-off` across a call (no red zone survives a call;
/// when `sp-ok` is false, drop all frame cells `c >= 0`). Preserves negative metadata cells `-1..-3` unless `-3` is below SP.
// local
fn xcl_shim_kill_below_sp(st: Val, sp_ok: bool, sp_off: i64) -> Val {
    let cm = al_at(st, 1);
    let cm1 = if (cm.len() == 0) {
        cm
    } else {
        al_map_fold((|acc, c: i64, v: i64| {
            if ((c >= 0) && ((!al_truthy(&(sp_ok))) || (xcl_coff(c) < sp_off))) {
                map_del(acc, c)
            } else if ((c == -3) && ((!al_truthy(&(sp_ok))) || ((xcl_k(v) == 5) && (xcl_splo(v) < sp_off)))) {
                map_del(acc, -3)
            } else {
                acc
            }
        }), cm, cm)
    };
    vec![al_at(st, 0), cm1]
}

/// Exact argument register keys read by a C-ABI export (`nargs` in {1, 3, 4, 5, 6, 7, 8, 9, 11, 12}).
// local
fn xcl_shim_export_arg_regs(a64: bool, pol: Val) -> Val {
    let na = xcl_shim_nargs(pol);
    if (na == 1) {
        if al_truthy(&(a64)) {
            vec![0]
        } else {
            vec![7]
        }
    } else if (na == 3) {
        if al_truthy(&(a64)) {
            vec![0, 1, 2]
        } else {
            vec![7, 6, 2]
        }
    } else if (na == 4) {
        if al_truthy(&(a64)) {
            vec![0, 1, 2, 3]
        } else {
            vec![7, 6, 2, 1]
        }
    } else if (na == 5) {
        if al_truthy(&(a64)) {
            vec![0, 1, 2, 3, 4]
        } else {
            vec![7, 6, 2, 1, 8]
        }
    } else if (na == 6) {
        if al_truthy(&(a64)) {
            vec![0, 1, 2, 3, 4, 5]
        } else {
            vec![7, 6, 2, 1, 8, 9]
        }
    } else if (na == 7) {
        if al_truthy(&(a64)) {
            vec![0, 1, 2, 3, 4, 5, 6]
        } else {
            vec![7, 6, 2, 1, 8, 9]
        }
    } else {
        if al_truthy(&(a64)) {
            vec![0, 1, 2, 3, 4, 5, 6, 7]
        } else {
            vec![7, 6, 2, 1, 8, 9]
        }
    }
}

/// Mark ONLY the 5 fast-path slots `{16, 24, 80, 96, 128}` of `TC_SAVE_BUF` `[lo, lo+136)` public `1` and record
/// the entry-called save-buffer base token in cell `-3` (leaving the 96 unwritten bytes absent/secret fail-closed).
// local
fn xcl_shim_tramp_entry_st(st: Val, lo: i64, fpv: i64, sp: i64, ci_f: i64, ci_r: i64) -> Val {
    let st0 = xav_list_fold(
        (|acc, off: i64| {
            let a = al_wrap((lo + off));
            xcl_cstore(acc, xcl_ckey(a), xcl_ckey(al_wrap((a + 7))), a, al_wrap((a + 8)), 1, true)
        }),
        st,
        vec![16, 24, 80, 96, 128]
    );
    let st1 = xcl_cput(xcl_cput(xcl_cput(st0, -1, fpv), -2, sp), -3, xcl_spv(lo, lo));
    xcl_set(xcl_set(st1, 86, ci_f), 88, ci_r)
}

/// True when `[lo, lo+120)` and `[lo+128, lo+136)` (excluding caller's `ret_off` at `[lo+120, lo+128)`) match the
/// active `'tramp-entry` token in cell `-3`, have all 5 fast-path slots public, and hold no secret/clobbered/verdict cells.
// local
fn xcl_shim_tramp_exit_ok(st: Val, lo: i64) -> bool {
    if (al_map_get_or(al_at(st, 1), -3, -1) == xcl_spv(lo, lo)) {
        if al_truthy(&(xav_list_all_p(
                (|off: i64| -> bool {
                    let cj = xcl_cjoin_range(st, xcl_ckey(al_wrap((lo + off))), xcl_ckey(al_wrap((lo + al_wrap((off + 7))))), 1);
                    ((!(cj == 2)) && ((!(cj == 15)) && (!al_truthy(&(xcl_verdict_p(cj))))))
                }),
                vec![16, 24, 80, 96, 128]
            ))) {
            al_map_fold((|ok: bool, c: i64, v: i64| -> bool {
                if al_truthy(&(ok)) {
                    if (((c >= xcl_ckey(lo)) && (c <= xcl_ckey(al_wrap((lo + 119))))) ||
                            ((c >= xcl_ckey(al_wrap((lo + 128)))) && (c <= xcl_ckey(al_wrap((lo + 135)))))) {
                        ((!(v == 2)) && ((!(v == 15)) && (!al_truthy(&(xcl_verdict_p(v))))))
                    } else {
                        true
                    }
                } else {
                    None
                }
            }), true, al_at(st, 1))
        } else {
            None
        }
    } else {
        None
    }
}

/// Execute an allowlisted direct `call`/`bl` (`op == 18`) inside a fast or slow shim: returns `(cons st1 errs)`.
/// Invalidates caller stack cells below call-site SP, sets clobbered caller-saved regs to `15` (UNDEF), preserves
/// secret verdict taint (`30`->`22`) across `'export-open`/`'ffi-unbox`, enforces exact args & `st[87]` progress.
pub fn xcl_shim_step_call(st: Val, ins: Val, cx: Val) -> Val {
    let arch = cx.get("arch");
    let a64 = (arch == "aarch64");
    let pol = cx.get("pol");
    let pk = al_at(pol, 0);
    let ck = al_at(ins, 10);
    let clob = xcl_shim_call_clob(a64);
    let sp_k = (if al_truthy(&(a64)) { 31 } else { 4 });
    let sp = xcl_rv(st, sp_k);
    let sp_off = (if (xcl_k(sp) == 5) { xcl_splo(sp) } else { 1 });
    let sp_ok = (
        (xcl_k(sp) == 5) &&
        (
            (sp_off == xcl_sphi(sp)) &&
            ((sp_off <= 0) && ((sp_off & 15) == (if al_truthy(&(a64)) { 0 } else { 8 })))
        )
    );
    let cs = xcl_sec_cells(st);
    let vec_ks = xcl_sec_keys(st, al_at(cx.get("av"), 2), None);
    let gpr_ks = xcl_sec_keys(st, xcl_range(0, (if al_truthy(&(a64)) { 31 } else { 16 }), vec![80]), None);
    let e0 = (if (!al_truthy(&(sp_ok))) { vec!["call with untracked, positive, or misaligned stack pointer"] } else { (if (!cs.is_none()) { vec!["secret left on stack across shim call"] } else { (if (!vec_ks.is_none()) { vec!["secret left in vector register across shim call"] } else { (if (!gpr_ks.is_none()) { vec!["secret left in GPR/flags across shim call"] } else { None }) }) }) });
    let st_k = xcl_shim_kill_below_sp(st, sp_ok, sp_off);
    if al_eq(ck, sym("rt-zc")) {
        let argk = (if al_truthy(&(a64)) { 0 } else { 7 });
        let av = xcl_rv(st, argk);
        let lo = (if (xcl_k(av) == 5) { xcl_splo(av) } else { 1 });
        let csz = al_wrap((8 * xcl_shim_nargs(pol)));
        let ctx_ok = if (csz > 0) {
            if (xcl_k(av) == 5) {
                if (xcl_splo(av) == xcl_sphi(av)) {
                    if al_truthy(&(sp_ok)) {
                        (
                            (lo >= sp_off) &&
                            (
                                (al_wrap((lo + csz)) <= 0) &&
                                (
                                    ((lo & 3) == 0) &&
                                    (xcl_k(xcl_cjoin_range(st_k, xcl_ckey(lo), xcl_ckey(al_wrap((lo + al_wrap((csz - 1))))), 1)) == 1)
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
        let e1 = if al_truthy(&(ctx_ok)) {
            e0
        } else {
            cons(
                concat("untracked, out-of-frame, frame-aliasing, or uninitialized/secret ", csz.to_string(), "B ctx passed to rt_zc_*"),
                e0
            )
        };
        let rv = if ((pol.len() > 2) &&
                (!((al_at(pol, 2)).is_none())) &&
                (al_truthy(&(xav_str_ends_with_p(nth(2, al_at(pol, 2)), "-open"))) ||
                    al_truthy(&(xav_str_ends_with_p(nth(2, al_at(pol, 2)), "-open-noclobb"))))) {
            22
        } else {
            1
        };
        let st1 = xcl_set(xcl_set(xcl_shim_clobber(st_k, clob), 0, rv), 87, 1);
        cons(xcl_set(st1, 81, -1), e1)
    } else if al_eq(ck, sym("tc-init")) {
        let st0 = xcl_set(xcl_set(xcl_shim_clobber(st_k, clob), 0, 11), 87, 1);
        let st1 = (if al_truthy(&(a64)) { st0 } else { xcl_set(xcl_set(st0, 2, 43), 85, 1) });
        cons(xcl_set(st1, 81, -1), e0)
    } else if (al_eq(ck, sym("tc-save")) || al_eq(ck, sym("tc-rest"))) {
        let sv = xcl_rv(st, 9);
        let sub = (if (pol.len() > 2) { al_at(pol, 2) } else { None });
        let is_p8_buf = (
            (pk == 8) &&
            (
                al_eq(ck, sym("tc-rest")) &&
                ((sv == 35) && (al_eq(sub, sym("exit")) || al_eq(sub, sym("catch-r"))))
            )
        );
        let p8_reent_ok = ((!al_truthy(&(is_p8_buf))) || ((!(al_eq(sub, sym("exit")))) || (xcl_rv(st, 85) == 1)));
        let lo = (if (xcl_k(sv) == 5) { xcl_splo(sv) } else { 1 });
        let buf_ok = if (xcl_rv(st, 28) == 11) {
            if al_truthy(&(is_p8_buf)) {
                is_p8_buf
            } else {
                if (xcl_k(sv) == 5) {
                    if (xcl_splo(sv) == xcl_sphi(sv)) {
                        if al_truthy(&(sp_ok)) {
                            ((lo >= sp_off) && ((al_wrap((lo + 120)) <= 0) && ((lo & 7) == 0)))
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
        };
        let rest_ok = if al_eq(ck, sym("tc-save")) {
            true
        } else {
            if al_truthy(&(is_p8_buf)) {
                is_p8_buf
            } else {
                if al_truthy(&(buf_ok)) {
                    {
                        let cj = xcl_cjoin_range(st_k, xcl_ckey(lo), xcl_ckey(al_wrap((lo + 119))), 1);
                        ((!(cj == 2)) && (!(cj == 15)))
                    }
                } else {
                    None
                }
            }
        };
        let e1 = (if (!al_truthy(&(buf_ok))) { cons("invalid x28 (must be TCB) or out-of-frame/unaligned x9 save buffer", e0) } else { (if (!al_truthy(&(p8_reent_ok))) { cons("__xa_a64_tramp_tc_rest called in __xa_a64_tramp_exit without proven buf[128] != 0", e0) } else { (if (!al_truthy(&(rest_ok))) { cons("uninitialized or secret save buffer passed to __xa_a64_tramp_tc_rest", e0) } else { e0 }) }) });
        let st0 = if (al_eq(ck, sym("tc-save")) && al_truthy(&(buf_ok)) && (!al_truthy(&(is_p8_buf)))) {
            xcl_shim_inval_sb_tok(xcl_cstore(st_k, xcl_ckey(lo), xcl_ckey(al_wrap((lo + 119))), lo, al_wrap((lo + 120)), 1, true), lo, al_wrap((lo + 120)))
        } else {
            st_k
        };
        let st0b = if (al_truthy(&(is_p8_buf)) && al_truthy(&(p8_reent_ok))) {
            xcl_set(st0, 87, (xcl_rv(st0, 87) | 4194304))
        } else {
            st0
        };
        let st1 = xcl_shim_clobber(st0b, vec![16, 17, 30, 80]);
        cons(xcl_set(st1, 81, -1), e1)
    } else if al_eq(ck, sym("tramp-entry")) {
        let sv = xcl_rv(st, 9);
        let fpv = xcl_rv(st, 29);
        let v11 = xcl_rv(st, 11);
        let v12 = xcl_rv(st, 12);
        let ci_f = xcl_global_ci(v11);
        let ci_r = xcl_global_ci(v12);
        let lo = (if (xcl_k(sv) == 5) { xcl_splo(sv) } else { 1 });
        let ok = if (xcl_rv(st, 28) == 11) {
            if (xcl_k(fpv) == 5) {
                if (xcl_k(sv) == 5) {
                    if (xcl_splo(sv) == xcl_sphi(sv)) {
                        if al_truthy(&(sp_ok)) {
                            (
                                (lo >= sp_off) &&
                                ((al_wrap((lo + 136)) <= 0) && (((lo & 7) == 0) && ((ci_f >= 0) && (ci_r >= 0))))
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
        };
        let e1 = if al_truthy(&(ok)) {
            e0
        } else {
            cons("invalid TCB/save-buf/catch-target args to __xa_a64_tramp_entry", e0)
        };
        let st2 = (if al_truthy(&(ok)) { xcl_shim_tramp_entry_st(st_k, lo, fpv, sp, ci_f, ci_r) } else { st_k });
        cons(xcl_set(xcl_shim_clobber(st2, vec![9, 10, 11, 12, 16, 17, 30, 80]), 81, -1), e1)
    } else if (al_eq(ck, sym("tramp-exit")) ||
        al_eq(ck, sym("tramp-catch-f")) ||
        al_eq(ck, sym("tramp-catch-r"))) {
        let sv = xcl_rv(st, 9);
        let lo = (if (xcl_k(sv) == 5) { xcl_splo(sv) } else { 1 });
        let buf_ok = if (xcl_rv(st, 28) == 11) {
            if (xcl_k(sv) == 5) {
                if (xcl_splo(sv) == xcl_sphi(sv)) {
                    if al_truthy(&(sp_ok)) {
                        if (lo >= sp_off) {
                            if (al_wrap((lo + 136)) <= 0) {
                                (if ((lo & 7) == 0) { xcl_shim_tramp_exit_ok(st_k, lo) } else { None })
                            } else {
                                None
                            }
                        } else {
                            None
                        }
                    } else {
                        None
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
        let arg_bad = (if (!(al_eq(ck, sym("tramp-exit")))) { xcl_shim_arg_bad_p(st, vec![0], None) } else { None });
        let e1 = (if (!al_truthy(&(buf_ok))) { cons("invalid TCB or uninitialized/corrupted save buffer passed to __xa_a64_tramp_exit/catch", e0) } else { (if al_truthy(&(arg_bad)) { cons("secret verdict or clobbered arg passed to __xa_a64_tramp_catch", e0) } else { e0 }) });
        let clob2 = (if al_eq(ck, sym("tramp-exit")) { clob } else { xav_append_fast(vec![19, 20, 21, 22], clob) });
        cons(xcl_set(xcl_shim_clobber(st_k, clob2), 81, -1), e1)
    } else if al_eq(ck, sym("ffi-unbox")) {
        let argk = (if al_truthy(&(a64)) { 0 } else { 7 });
        let av = xcl_rv(st, argk);
        let e1 = (if (av == 15) { cons("call-clobbered value passed to rt_ffi_val_to_i64", e0) } else { e0 });
        let rv = (if (al_truthy(&(xcl_verdict_p(av))) || (av == 2)) { 22 } else { 1 });
        cons(xcl_set(xcl_set(xcl_shim_clobber(st_k, clob), 0, rv), 81, -1), e1)
    } else if (al_eq(ck, sym("export-open")) || al_eq(ck, sym("export"))) {
        let e1 = if al_truthy(&(xcl_shim_arg_bad_p(st, xcl_shim_export_arg_regs(a64, pol), None))) {
            cons("secret verdict or clobbered arg passed to crypto export call", e0)
        } else {
            e0
        };
        let rv = (if al_eq(ck, sym("export-open")) { 30 } else { 1 });
        cons(xcl_set(xcl_set(xcl_shim_clobber(st_k, clob), 0, rv), 81, -1), e1)
    } else if al_eq(ck, sym("ffi-box")) {
        let e1 = if al_truthy(&(xcl_shim_arg_bad_p(st, (if al_truthy(&(a64)) { vec![0] } else { vec![7] }), None))) {
            cons("secret verdict or clobbered arg passed to public call", e0)
        } else {
            e0
        };
        cons(xcl_set(xcl_set(xcl_shim_clobber(st_k, clob), 0, 1), 81, -1), e1)
    } else if (al_eq(ck, sym("cleanup-err")) ||
        al_eq(ck, sym("cleanup-arena")) ||
        al_eq(ck, sym("cleanup-unw")) ||
        al_eq(ck, sym("cleanup-trim"))) {
        let aks = (if al_eq(ck, sym("cleanup-trim")) { None } else { (if al_eq(ck, sym("cleanup-arena")) { (if al_truthy(&(a64)) { vec![0, 1] } else { vec![7, 6] }) } else { (if al_truthy(&(a64)) { vec![0] } else { vec![7] }) }) });
        let e1 = if al_truthy(&(xcl_shim_arg_bad_p(st, aks, None))) {
            cons("secret verdict or clobbered arg passed to cleanup call", e0)
        } else {
            e0
        };
        let bit = (if al_eq(ck, sym("cleanup-err")) { 16777216 } else { (if al_eq(ck, sym("cleanup-arena")) { 33554432 } else { (if al_eq(ck, sym("cleanup-unw")) { 67108864 } else { 0 }) }) });
        let st1 = xcl_shim_clobber(st_k, clob);
        let st2 = (if ((pk == 8) && (bit > 0)) { xcl_set(st1, 87, (xcl_rv(st1, 87) | bit)) } else { st1 });
        cons(xcl_set(st2, 81, -1), e1)
    } else {
        cons(st_k, cons("unallowlisted call target in shim", e0))
    }
}

/// Propagate post-call throwing state to active slow-shim catch handler(s) in `st[86]` (and `st[88]` for A64 outlined entry).
pub fn xcl_shim_prop_catch(cx: Val, i: i64, ins: Val, st_post: Val) -> Val {
    let pol = cx.get("pol");
    let pk = al_at(pol, 0);
    let ck = al_at(ins, 10);
    let ci = xcl_rv(st_post, 86);
    let ci2 = xcl_rv(st_post, 88);
    if (!((pk == 6) &&
        al_truthy(&({
            let __xar_case_k = ck;
            if __xar_case_k == sym("ffi-box") || __xar_case_k == sym("ffi-unbox") || __xar_case_k == sym("export") || __xar_case_k == sym("export-open") || __xar_case_k == sym("cleanup-err") || __xar_case_k == sym("cleanup-arena") || __xar_case_k == sym("cleanup-unw") {
                true
            } else {
                None
            }
        })) &&
        (ci >= 0))) {
        cx
    } else {
        let a64 = (cx.get("arch") == "aarch64");
        let tfp = al_map_get_or(al_at(st_post, 1), -1, 1);
        let tsp = al_map_get_or(al_at(st_post, 1), -2, 1);
        if (!((xcl_k(tfp) == 5) && (xcl_k(tsp) == 5))) {
            xcl_err(cx, i, "throwing call with untracked TCB_TRAP_FP/SP for catch handler")
        } else {
            let st0 = xcl_set(xcl_set(st_post, 0, 1), 81, -1);
            let st1 = (if al_truthy(&(a64)) { st0 } else { xcl_set(xcl_set(st0, 5, tfp), 4, tsp) });
            let cx1 = xcl_prop(cx, ci, st1);
            if (al_truthy(&(a64)) && (ci2 >= 0) && (!(ci2 == ci))) {
                xcl_prop(cx1, ci2, st1)
            } else {
                cx1
            }
        }
    }
}

/// Verify the exact 3-instruction linear `arch_prctl(ARCH_SET_GS, old_gs)` syscall sequence at index `i`:
/// `mov $0x9e, %eax; mov $0x1001, %edi; syscall` with `rsi == OLD_GS (43)` and zero secrets.
// local
fn xcl_shim_step_syscall(st: Val, i: i64, cx: Val) -> Val {
    let im = cx.get("ins");
    let lead = cx.get("lead");
    let i1 = (if (i >= 1) { im.get(al_wrap((i - 1))) } else { None });
    let i2 = (if (i >= 2) { im.get(al_wrap((i - 2))) } else { None });
    let seq_ok = (
        (!i1.is_none()) &&
        (
            (!i2.is_none()) &&
            (
                (!lead.contains_key(i)) &&
                (
                    (!(lead.contains_key(al_wrap((i - 1))))) &&
                    (
                        (al_at(i2, 1) == 2) &&
                        (
                            (al_at(i2, 2) == vec![0]) &&
                            (
                                (al_at(i2, 9) == 158) &&
                                (
                                    (al_at(i1, 1) == 2) &&
                                    ((al_at(i1, 2) == vec![7]) && ((al_at(i1, 9) == 4097) && (xcl_rv(st, 6) == 43)))
                                )
                            )
                        )
                    )
                )
            )
        )
    );
    let cs = xcl_sec_cells(st);
    let vs = xcl_sec_keys(st, al_at(cx.get("av"), 2), None);
    let gs = xcl_sec_keys(st, xcl_range(0, 16, vec![80]), None);
    let st1 = xcl_set(xcl_shim_clobber(st, vec![0, 1, 11, 80]), 85, (if al_truthy(&(seq_ok)) { 0 } else { 2 }));
    if (!al_truthy(&(seq_ok))) {
        cons(st1, vec!["syscall must be exact linear arch_prctl(ARCH_SET_GS, old_gs)"])
    } else if ((!cs.is_none()) || (!vs.is_none()) || (!gs.is_none())) {
        cons(st1, vec!["secret live across arch_prctl syscall"])
    } else {
        cons(xcl_set(st1, 81, -1), None)
    }
}

/// Execute a validated `%gs:[disp32]` load or store (`op == 20`) inside a slow trampoline (`pk == 6`).
// local
fn xcl_shim_step_gs(st: Val, ins: Val, av: Val) -> Val {
    let mem = al_at(ins, 4);
    let dir = al_at(mem, 4);
    let disp = al_at(mem, 2);
    let ss = al_at(ins, 3);
    if (!(xcl_rv(st, 85) == 1)) {
        cons(st, vec!["%gs: access when %gs.base is not proven to be TCB"])
    } else if (dir == 1) {
        let lv = (if (disp == 0) { 11 } else { (if (disp == 208) { 19 } else { (if (disp == 344) { al_map_get_or(al_at(st, 1), -1, 1) } else { (if (disp == 352) { al_map_get_or(al_at(st, 1), -2, 1) } else { (if (disp == 360) { 27 } else { (if (disp == 70032) { 43 } else { 1 }) }) }) }) }) });
        xcl_finish(st, vec_set(ins, 4, None), lv, av, None)
    } else {
        let sv = (if ss.is_none() { xcl_pv(al_at(ins, 9)) } else { xcl_jkeys(st, ss, -1) });
        let r = xcl_store_ex(st, vec![2, disp, 11], 8, sv, xcl_rv(st, 4), 6);
        cons(head(r), (if tail(r).is_none() { None } else { vec![tail(r)] }))
    }
}

/// Execute shim-only ops `19..24` (`push imm8`, `%gs:` mov, `wrgsbase`/`syscall`/`lock xadd`, AArch64 `stp-pre`/`ldp-post`,
/// `ldaxr`/`stlxr`, `ldar`/`ldarb`). Fails closed whenever `pk` does not admit the opcode.
pub fn xcl_shim_step_op(st: Val, ins: Val, i: i64, cx: Val) -> Val {
    let op = al_at(ins, 1);
    let pol = cx.get("pol");
    let pk = al_at(pol, 0);
    let av = cx.get("av");
    let arch = cx.get("arch");
    let txt = al_at(ins, 6);
    if (op == 19) {
        if (!(pk == 6)) {
            cons(st, vec!["push imm8 is only permitted in slow trampolines"])
        } else {
            let sp = xcl_rv(st, 4);
            if (!((xcl_k(sp) == 5) && (xcl_splo(sp) == xcl_sphi(sp)))) {
                cons(st, vec!["push imm8 with untracked stack pointer"])
            } else {
                let o = al_wrap((xcl_splo(sp) - 8));
                xcl_finish(
                    xcl_set(st, 4, xcl_spv(o, o)),
                    vec![0, 0, None, None, vec![4, -1, 0, 8, 2, 1], -1, "", None, None, 0, None, 0],
                    xcl_pv(al_at(ins, 9)),
                    av,
                    None
                )
            }
        }
    } else if (op == 20) {
        if (!(pk == 6)) {
            cons(st, vec!["TC-free shim must not access %gs:"])
        } else {
            xcl_shim_step_gs(st, ins, av)
        }
    } else if (op == 21) {
        if (!(pk == 6)) {
            cons(st, vec!["TC-free shim must not execute wrgsbase/syscall/lock"])
        } else if (txt == "syscall") {
            xcl_shim_step_syscall(st, i, cx)
        } else if (txt == "wrgsbase") {
            let sv = xcl_rv(st, head(al_at(ins, 3)));
            if (!(sv == 43)) {
                cons(xcl_set(st, 85, 2), vec!["wrgsbase requires OLD_GS provenance from rt_lib_enter"])
            } else {
                cons(xcl_set(st, 85, 0), None)
            }
        } else if (txt == "rdgsbase") {
            if (!(xcl_rv(st, 85) == 0)) {
                cons(
                    st,
                    vec!["rdgsbase forbidden while Alien TCB is active or mixed on %gs.base (cannot forge OLD_GS)"]
                )
            } else {
                xcl_finish(st, vec_set(ins, 4, None), 43, av, None)
            }
        } else if (txt == "lock xadd") {
            let mem = al_at(ins, 4);
            let ea = xcl_ea(st, mem);
            let sv = xcl_rv(st, head(al_at(ins, 3)));
            let ok_m = if (al_at(ea, 0) == 2) {
                (if al_truthy(&(xcl_global_p(al_at(ea, 2)))) { (al_at(ea, 1) == 0) } else { None })
            } else {
                None
            };
            let ok_v = (
                (!al_truthy(&(xcl_verdict_p(sv)))) &&
                ((!(sv == 15)) && ((xcl_k(sv) == 1) || ((sv == 6) || ((sv == 14) || (sv == 38)))))
            );
            if (!al_truthy(&(ok_m))) {
                cons(st, vec!["lock xadd must target a public GLOBAL address"])
            } else if (!al_truthy(&(ok_v))) {
                cons(st, vec!["lock xadd operand must be a public scalar"])
            } else {
                xcl_finish(st, vec_set(ins, 4, None), 1, av, None)
            }
        } else {
            cons(st, vec![concat("unmodeled op 21: ", txt)])
        }
    } else if (op == 22) {
        if (!((pk == 5) || (pk == 6) || (pk == 8))) {
            cons(st, vec!["writeback stp/ldp is only permitted in shims"])
        } else {
            xcl_shim_step_a64_pair(st, ins, pol, arch)
        }
    } else if (op == 23) {
        if (!((pk == 6) || (pk == 8))) {
            cons(st, vec!["ldaxr/stlxr is only permitted in slow trampolines"])
        } else {
            let rn = head(al_at(ins, 3));
            let bv = xcl_rv(st, rn);
            let sv = (if pairp(tail(al_at(ins, 3))) { xcl_rv(st, head(tail(al_at(ins, 3)))) } else { 1 });
            let ok_v = (
                (!al_truthy(&(xcl_verdict_p(sv)))) &&
                ((!(sv == 15)) && ((xcl_k(sv) == 1) || ((sv == 6) || ((sv == 14) || (sv == 38)))))
            );
            if (!al_truthy(&(xcl_global_p(bv)))) {
                cons(st, vec!["ldaxr/stlxr must target a public GLOBAL address"])
            } else if (!al_truthy(&(ok_v))) {
                cons(st, vec!["stlxr operand must be a public scalar"])
            } else {
                xcl_finish(st, vec_set(ins, 4, None), 1, av, None)
            }
        }
    } else if (op == 24) {
        if (pk < 4) {
            cons(st, vec!["ldar/ldarb is only permitted in shims"])
        } else {
            let fe = xcl_a64_frame_err(st, ins, av);
            let ml = xcl_mload_ex(st, ins, None, pol, arch);
            let lv = head(ml);
            let err = (if al_truthy(&(fe)) { fe } else { tail(ml) });
            let e0 = (if err.is_none() { None } else { vec![err] });
            xcl_finish(st, vec_set(ins, 4, None), (if (lv == -1) { 1 } else { lv }), av, e0)
        }
    } else {
        cons(st, vec![concat("unmodeled shim op ", op.to_string())])
    }
}

/// Execute AArch64 64-bit GPR `stp-pre` (dir=2) or `ldp-post` (dir=1) using exact raw `(vec rt rt2)` in `ins[10]`,
/// enforcing 16-byte SP alignment, exact `xzr` (`31`) slot mapping, and frame / caller-stack-arg bounds.
// local
fn xcl_shim_step_a64_pair(st: Val, ins: Val, pol: Val, arch: String) -> Val {
    let mem = al_at(ins, 4);
    let dir = al_at(mem, 4);
    let imm = al_at(ins, 9);
    let pair = al_at(ins, 10);
    let pk = al_at(pol, 0);
    let sp = xcl_rv(st, 31);
    if (!(vecp(pair) && (al_at(mem, 0) == 31) && (xcl_k(sp) == 5) && (xcl_splo(sp) == xcl_sphi(sp)))) {
        cons(st, vec!["writeback stp/ldp with non-sp or untracked stack pointer"])
    } else {
        let cur = xcl_splo(sp);
        let nlo = al_wrap((cur + imm));
        let rt = al_at(pair, 0);
        let rt2 = al_at(pair, 1);
        if (!(((cur & 15) == 0) && ((nlo & 15) == 0) && (nlo <= 0))) {
            cons(st, vec!["writeback stp/ldp violates 16-byte SP alignment or entry_sp bound"])
        } else if (dir == 2) {
            if (imm >= 0) {
                cons(st, vec!["stp-pre must decrement sp"])
            } else {
                let st1 = xcl_set(st, 31, xcl_spv(nlo, nlo));
                let v0 = (if (rt == 31) { xcl_pv(0) } else { xcl_rv(st1, rt) });
                let v1 = (if (rt2 == 31) { xcl_pv(0) } else { xcl_rv(st1, rt2) });
                let r0 = xcl_store_pol(st1, vec![0, nlo, nlo], 8, v0, xcl_spv(nlo, nlo), pol);
                let r1 = xcl_store_pol(
                    head(r0),
                    vec![0, al_wrap((nlo + 8)), al_wrap((nlo + 8))],
                    8,
                    v1,
                    xcl_spv(nlo, nlo),
                    pol
                );
                let e0 = (if tail(r0).is_none() { None } else { vec![tail(r0)] });
                let e1 = (if tail(r1).is_none() { e0 } else { cons(tail(r1), e0) });
                cons(head(r1), e1)
            }
        } else {
            let rd_ok = if (imm > 0) {
                if (al_wrap((cur + 16)) <= 0) {
                    true
                } else {
                    xcl_shim_stack_arg_ok_p(arch, pol, cur, al_wrap((cur + 16)))
                }
            } else {
                None
            };
            if (!al_truthy(&(rd_ok))) {
                cons(st, vec!["ldp-post reads outside frame/stack-arg window or has non-positive imm"])
            } else {
                let in_arg = (al_wrap((cur + 16)) > 0);
                let v0a = (if al_truthy(&(in_arg)) { 1 } else { xcl_load_ex(st, vec![0, cur, cur], 8, None, pk) });
                let v1a = if al_truthy(&(in_arg)) {
                    1
                } else {
                    xcl_load_ex(st, vec![0, al_wrap((cur + 8)), al_wrap((cur + 8))], 8, None, pk)
                };
                let v0 = (if ((v0a == 6) && (!(pk == 6))) { 1 } else { v0a });
                let v1 = (if ((v1a == 6) && (!(pk == 6))) { 1 } else { v1a });
                let st1 = (if (rt == 31) { st } else { xcl_set(st, rt, v0) });
                let st2 = (if (rt2 == 31) { st1 } else { xcl_set(st1, rt2, v1) });
                cons(xcl_set(xcl_set(st2, 31, xcl_spv(nlo, nlo)), 81, -1), None)
            }
        }
    }
}

/// Decode x86-64 `%gs:`-prefixed 64-bit `[disp32]` `mov` / `movq` (`89`, `8b`, `c7`) as shim op `20`, or fail closed.
/// Rejects `0x66`/`0xF0`/`0xF2`/`0xF3` prefixes, non-REX.W partial-width forms, and any register base/index.
pub fn xcl_x86_gs_dec(code: String, p0: i64, q: i64, end: i64, pf: i64, rex: i64, b: i64) -> Val {
    if (!(pf == 8)) {
        xcl_bad(al_wrap((al_wrap((q - p0)) + 1)), "forbidden extra prefix with %gs:")
    } else if ((rex & 8) == 0) {
        xcl_bad(al_wrap((al_wrap((q - p0)) + 1)), "non-64-bit %gs: mov (REX.W required)")
    } else if (!((b == 137) || (b == 139) || (b == 199))) {
        xcl_bad(al_wrap((al_wrap((q - p0)) + 1)), "unmodeled %gs:-prefixed instruction")
    } else {
        let mr = xcl_modrm(code, al_wrap((q + 1)), end, rex);
        if (mr.is_none() || (al_at(mr, 1) == 3)) {
            xcl_bad(0, "truncated or register %gs: mov")
        } else {
            let isz = (if (b == 199) { 4 } else { 0 });
            let ip = al_wrap((al_wrap((q + 1)) + al_at(mr, 0)));
            let n = al_wrap((al_wrap((ip - p0)) + isz));
            let gk = al_at(mr, 2);
            let m = al_at(mr, 4);
            if (al_wrap((ip + isz)) > end) {
                xcl_bad(0, "truncated")
            } else if (!((al_at(m, 0) == -1) && (al_at(m, 1) == -1))) {
                xcl_bad(n, "%gs: mov must use absolute [disp32] addressing")
            } else if ((b == 199) && (!((gk & 7) == 0))) {
                xcl_bad(n, "unmodeled %gs: C7")
            } else if (b == 139) {
                xcl_ins(n, 20, vec![gk], None, xcl_memw(m, 8, 1), -1, "mov %gs:,r")
            } else if (b == 137) {
                xcl_ins(n, 20, None, vec![gk], xcl_memw(m, 8, 2), -1, "mov r,%gs:")
            } else {
                vec_set(xcl_ins(n, 20, None, None, xcl_memw(m, 8, 2), -1, "movq imm,%gs:"), 9, xcl_s32(code, ip))
            }
        }
    }
}

/// Decode x86-64 64-bit `lock xadd` (`f0 REX.W 0f c1 /r`) as shim op `21`, or fail closed.
pub fn xcl_x86_lock_dec(code: String, p0: i64, q: i64, end: i64, pf: i64, rex: i64) -> Val {
    if (!(pf == 16)) {
        xcl_bad(al_wrap((al_wrap((q - p0)) + 1)), "forbidden extra prefix with lock")
    } else if ((rex & 8) == 0) {
        xcl_bad(al_wrap((al_wrap((q - p0)) + 1)), "non-64-bit lock xadd (REX.W required)")
    } else if ((al_wrap((q + 1)) >= end) ||
        (!(al_at(code, q) == 15)) ||
        (!(al_at(code, al_wrap((q + 1))) == 193))) {
        xcl_bad(al_wrap((al_wrap((q - p0)) + 1)), "unmodeled lock-prefixed instruction")
    } else {
        let mr = xcl_modrm(code, al_wrap((q + 2)), end, rex);
        if (mr.is_none() || (al_at(mr, 1) == 3)) {
            xcl_bad(0, "truncated or register lock xadd")
        } else {
            let n = al_wrap((al_wrap((q - p0)) + al_wrap((2 + al_at(mr, 0)))));
            let gk = al_at(mr, 2);
            let m = al_at(mr, 4);
            xcl_ins(n, 21, vec![gk, 80], cons(gk, xcl_mregs(m)), xcl_memw(m, 8, 0), -1, "lock xadd")
        }
    }
}

