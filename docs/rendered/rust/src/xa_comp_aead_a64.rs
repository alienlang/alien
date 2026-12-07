// [Alien pure view (rust) | 57 fns, 0 structs | 0 effectful]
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
fn al_mod(a: i64, b: i64) -> i64 { let m = a % b; if m != 0 && ((m < 0) != (b < 0)) { m + b } else { m } } // floored

/// Emit `dst = SubWord(src)` for a 32-bit word: broadcast it to all four columns so ShiftRows is the identity, then
/// AESE against the zero key in v6 (clobbers v7).
// local
fn xa_a64ae_subword(acc: Val, dst: Val, src: Val) -> Val {
    let __th_1 = acc;
    let __th_2 = cons(vec![sym("v-dup-gpr"), sym("s4"), 7, src], __th_1);
    let __th_3 = cons(vec![sym("v-aese"), 7, 6], __th_2);
    cons(vec![sym("v-umov-s"), dst, 7, 0], __th_3)
}

/// Store 32-bit words from registers `regs` to consecutive `[sp + off]` slots.
// local
fn xa_a64ae_store_words(acc: Val, regs: Val, off: Val) -> Val {
    if regs.is_none() {
        acc
    } else {
        xa_a64ae_store_words(cons(vec![sym("str-w"), head(regs), 31, off], acc), tail(regs), (off + 4))
    }
}

/// Load 32-bit words from `[base + off]` into registers `regs`.
// local
fn xa_a64ae_load_words(acc: Val, regs: Val, base: Val, off: Val) -> Val {
    if regs.is_none() {
        acc
    } else {
        xa_a64ae_load_words(cons(vec![sym("ldr-w"), head(regs), base, off], acc), tail(regs), base, (off + 4))
    }
}

/// Apply the FIPS 197 prefix chain `w[0] ^= t; w[i] ^= w[i-1]` over registers `regs`.
// local
fn xa_a64ae_chain(acc: Val, prev: Val, regs: Val) -> Val {
    if regs.is_none() {
        acc
    } else {
        xa_a64ae_chain(cons(vec![sym("eor-r"), head(regs), head(regs), prev], acc), head(regs), tail(regs))
    }
}

/// Emit one expansion step: `t` = SubWord(`src`) (rotated with rcon when `rcon` > 0), chain over `regs`, store at
/// `[sp + off]` (uses x9, x10).
// local
fn xa_a64ae_exp_step(acc: Val, src: Val, rcon: Val, regs: Val, off: Val) -> Val {
    let a0 = xa_a64ae_subword(acc, 9, src);
    let a1 = if (rcon > 0) {
        {
            let __th_1 = a0;
            let __th_2 = cons(vec![sym("ror-i32"), 9, 9, 8], __th_1);
            let __th_3 = cons(vec![sym("movz"), 10, rcon, 0], __th_2);
            cons(vec![sym("eor-r"), 9, 9, 10], __th_3)
        }
    } else {
        a0
    };
    xa_a64ae_store_words(xa_a64ae_chain(a1, 9, regs), regs, off)
}

/// AES-128 schedule rounds from words x1..x4 into `[sp + off]`.
// local
fn xa_a64ae_exp128_loop(acc: Val, rcons: Val, off: Val) -> Val {
    if rcons.is_none() {
        acc
    } else {
        xa_a64ae_exp128_loop(xa_a64ae_exp_step(acc, 4, head(rcons), vec![1, 2, 3, 4], off), tail(rcons), (off + 16))
    }
}

/// AES-256 schedule rounds from words x1..x8: even keys from SubWord(RotWord(w7)) + rcon, odd keys from SubWord(w3).
// local
fn xa_a64ae_exp256_loop(acc: Val, rcons: Val, off: Val) -> Val {
    let a1 = xa_a64ae_exp_step(acc, 8, head(rcons), vec![1, 2, 3, 4], off);
    if tail(rcons).is_none() {
        a1
    } else {
        xa_a64ae_exp256_loop(xa_a64ae_exp_step(a1, 4, 0, vec![5, 6, 7, 8], (off + 16)), tail(rcons), (off + 32))
    }
}

/// Load round keys rk[i..nr] from `[sp + 16 * i]` into v(16 + i).
// local
fn xa_a64ae_load_keys(acc: Val, i: Val, nr: Val) -> Val {
    if (i > nr) {
        acc
    } else {
        xa_a64ae_load_keys(cons(vec![sym("ldr-q"), (16 + i), 31, (16 * i)], acc), (i + 1), nr)
    }
}

/// Expand the AES key at `[x11]` (`nr` = 10: 16 bytes, 14: 32 bytes) into `[sp + 0..]` and v16..v(16 + nr).
/// Clobbers x1..x10, v6 and v7.
// local
fn xa_a64ae_expand(acc: Val, nr: Val) -> Val {
    let a0 = cons(vec![sym("v-movi0"), 6], acc);
    xa_a64ae_load_keys(if (nr == 14) {
        xa_a64ae_exp256_loop(xa_a64ae_store_words(xa_a64ae_load_words(a0, vec![1, 2, 3, 4, 5, 6, 7, 8], 11, 0), vec![1, 2, 3, 4, 5, 6, 7, 8], 0), vec![1, 2, 4, 8, 16, 32, 64], 32)
    } else {
        xa_a64ae_exp128_loop(xa_a64ae_store_words(xa_a64ae_load_words(a0, vec![1, 2, 3, 4], 11, 0), vec![1, 2, 3, 4], 0), vec![1, 2, 4, 8, 16, 32, 64, 128, 27, 54], 16)
    }, 0, nr)
}

/// Apply AES rounds r..nr to block register `b` (AESE + AESMC pairs, final AESE + EOR with rk[nr]).
// local
fn xa_a64ae_enc1_loop(acc: Val, b: Val, r: Val, nr: Val) -> Val {
    if (r == (nr - 1)) {
        cons(vec![sym("v-eor"), b, b, (16 + nr)], cons(vec![sym("v-aese"), b, (16 + r)], acc))
    } else {
        xa_a64ae_enc1_loop(cons(vec![sym("v-aesmc"), b, b], cons(vec![sym("v-aese"), b, (16 + r)], acc)), b, (r + 1), nr)
    }
}

/// Encrypt block register `b` in place with `nr` rounds.
// local
fn xa_a64ae_enc1(acc: Val, b: Val, nr: Val) -> Val {
    xa_a64ae_enc1_loop(acc, b, 0, nr)
}

/// Apply AES rounds r..nr to the 4 independent blocks v0..v3, keeping fusible AESE/AESMC pairs adjacent.
// local
fn xa_a64ae_enc4_loop(acc: Val, r: Val, nr: Val) -> Val {
    if (r == (nr - 1)) {
        let __th_1 = acc;
        let __th_2 = cons(vec![sym("v-aese"), 0, (16 + r)], __th_1);
        let __th_3 = cons(vec![sym("v-aese"), 1, (16 + r)], __th_2);
        let __th_4 = cons(vec![sym("v-aese"), 2, (16 + r)], __th_3);
        let __th_5 = cons(vec![sym("v-aese"), 3, (16 + r)], __th_4);
        let __th_6 = cons(vec![sym("v-eor"), 0, 0, (16 + nr)], __th_5);
        let __th_7 = cons(vec![sym("v-eor"), 1, 1, (16 + nr)], __th_6);
        let __th_8 = cons(vec![sym("v-eor"), 2, 2, (16 + nr)], __th_7);
        cons(vec![sym("v-eor"), 3, 3, (16 + nr)], __th_8)
    } else {
        xa_a64ae_enc4_loop({
            let __th_1 = acc;
            let __th_2 = cons(vec![sym("v-aese"), 0, (16 + r)], __th_1);
            let __th_3 = cons(vec![sym("v-aesmc"), 0, 0], __th_2);
            let __th_4 = cons(vec![sym("v-aese"), 1, (16 + r)], __th_3);
            let __th_5 = cons(vec![sym("v-aesmc"), 1, 1], __th_4);
            let __th_6 = cons(vec![sym("v-aese"), 2, (16 + r)], __th_5);
            let __th_7 = cons(vec![sym("v-aesmc"), 2, 2], __th_6);
            let __th_8 = cons(vec![sym("v-aese"), 3, (16 + r)], __th_7);
            cons(vec![sym("v-aesmc"), 3, 3], __th_8)
        }, (r + 1), nr)
    }
}

/// Start a 128x128 product of block register `a` by H power `h`: v4 = a.lo*h.lo, v5 = a.hi*h.hi,
/// v6 = a.hi*h.lo ^ a.lo*h.hi (clobbers `a` and v7).
// local
fn xa_a64ae_mul_first(acc: Val, a: Val, h: Val) -> Val {
    let __th_1 = acc;
    let __th_2 = cons(vec![sym("v-pmull"), 4, a, h], __th_1);
    let __th_3 = cons(vec![sym("v-pmull2"), 5, a, h], __th_2);
    let __th_4 = cons(vec![sym("v-ext"), a, a, a, 8], __th_3);
    let __th_5 = cons(vec![sym("v-pmull"), 6, a, h], __th_4);
    let __th_6 = cons(vec![sym("v-pmull2"), 7, a, h], __th_5);
    cons(vec![sym("v-eor"), 6, 6, 7], __th_6)
}

/// Accumulate a further product `a * h` into v4/v5/v6 (clobbers `a` and v7).
// local
fn xa_a64ae_mul_acc(acc: Val, a: Val, h: Val) -> Val {
    let __th_1 = acc;
    let __th_2 = cons(vec![sym("v-pmull"), 7, a, h], __th_1);
    let __th_3 = cons(vec![sym("v-eor"), 4, 4, 7], __th_2);
    let __th_4 = cons(vec![sym("v-pmull2"), 7, a, h], __th_3);
    let __th_5 = cons(vec![sym("v-eor"), 5, 5, 7], __th_4);
    let __th_6 = cons(vec![sym("v-ext"), a, a, a, 8], __th_5);
    let __th_7 = cons(vec![sym("v-pmull"), 7, a, h], __th_6);
    let __th_8 = cons(vec![sym("v-eor"), 6, 6, 7], __th_7);
    let __th_9 = cons(vec![sym("v-pmull2"), 7, a, h], __th_8);
    cons(vec![sym("v-eor"), 6, 6, 7], __th_9)
}

/// Reduce the 256-bit product (lo v4, hi v5, middle v6) into `out`: fold word 3 then word 2 by 0x87 (v15).
// local
fn xa_a64ae_reduce(acc: Val, out: Val) -> Val {
    let __th_1 = acc;
    let __th_2 = cons(vec![sym("v-ext"), 7, 4, 5, 8], __th_1);
    let __th_3 = cons(vec![sym("v-eor"), 6, 6, 7], __th_2);
    let __th_4 = cons(vec![sym("v-pmull2"), 7, 5, 15], __th_3);
    let __th_5 = cons(vec![sym("v-eor"), 6, 6, 7], __th_4);
    let __th_6 = cons(vec![sym("v-pmull2"), 7, 6, 15], __th_5);
    let __th_7 = cons(vec![sym("v-zip1-d"), out, 4, 6], __th_6);
    cons(vec![sym("v-eor"), out, out, 7], __th_7)
}

/// GHASH one raw block in v0 into X (v8): X = (X ^ rbit(v0)) * H.
// local
fn xa_a64ae_hash1(acc: Val) -> Val {
    xa_a64ae_reduce(xa_a64ae_mul_first({
        let __th_1 = acc;
        let __th_2 = cons(vec![sym("v-rbit"), 0, 0], __th_1);
        cons(vec![sym("v-eor"), 0, 0, 8], __th_2)
    }, 0, 11), 8)
}

/// GHASH 4 raw blocks v0..v3 with one reduction: X = (X ^ C0) * H^4 ^ C1 * H^3 ^ C2 * H^2 ^ C3 * H.
// local
fn xa_a64ae_hash4(acc: Val) -> Val {
    let a0 = {
        let __th_1 = acc;
        let __th_2 = cons(vec![sym("v-rbit"), 0, 0], __th_1);
        let __th_3 = cons(vec![sym("v-rbit"), 1, 1], __th_2);
        let __th_4 = cons(vec![sym("v-rbit"), 2, 2], __th_3);
        let __th_5 = cons(vec![sym("v-rbit"), 3, 3], __th_4);
        cons(vec![sym("v-eor"), 0, 0, 8], __th_5)
    };
    let a1 = xa_a64ae_mul_acc(xa_a64ae_mul_first(a0, 0, 14), 1, 13);
    xa_a64ae_reduce(xa_a64ae_mul_acc(xa_a64ae_mul_acc(a1, 2, 12), 3, 11), 8)
}

/// Copy `cnt` (1..15) bytes from `[src]` into the zeroed `[sp + 240]` block and load it into v0. The up-counting
/// frame index x16 = 240 + i < 240 + cnt bounds every stack store to the block (clobbers `src`, `cnt`, x16, x17).
// local
fn xa_a64ae_partial(acc: Val, lbl: Val, src: Val, cnt: Val) -> Val {
    let __th_1 = acc;
    let __th_2 = cons(vec![sym("str-x"), 31, 31, 240], __th_1);
    let __th_3 = cons(vec![sym("str-x"), 31, 31, 248], __th_2);
    let __th_4 = cons(vec![sym("movz"), 16, 240, 0], __th_3);
    let __th_5 = cons(vec![sym("sub-i"), src, src, 240], __th_4);
    let __th_6 = cons(vec![sym("add-i"), cnt, cnt, 240], __th_5);
    let __th_7 = cons(vec![sym("lbl"), lbl], __th_6);
    let __th_8 = cons(vec![sym("ldr-rb"), 17, src, 16, 0], __th_7);
    let __th_9 = cons(vec![sym("str-rb"), 17, 31, 16, 0], __th_8);
    let __th_10 = cons(vec![sym("add-i"), 16, 16, 1], __th_9);
    let __th_11 = cons(vec![sym("cmp-r"), 16, cnt], __th_10);
    let __th_12 = cons(vec![sym("bcond"), "lo", lbl], __th_11);
    cons(vec![sym("ldr-q"), 0, 31, 240], __th_12)
}

/// GHASH `len` bytes at `[ptr]` (4-block aggregated, then 1-block, then zero-padded partial) into X; label prefix
/// `p` must be unique per call site. Clobbers `ptr` and `len` (the partial-block copy leaves them biased, not at
/// the buffer end), so callers reload them before reuse.
// local
fn xa_a64ae_hash_buf(acc: Val, p: Val, ptr: Val, len_2: Val) -> Val {
    let a0 = {
        let __th_1 = acc;
        let __th_2 = cons(vec![sym("lbl"), concat(p, "4")], __th_1);
        let __th_3 = cons(vec![sym("cmp-i"), len_2, 64], __th_2);
        let __th_4 = cons(vec![sym("bcond"), "lo", concat(p, "1")], __th_3);
        let __th_5 = cons(vec![sym("ldr-q"), 0, ptr, 0], __th_4);
        let __th_6 = cons(vec![sym("ldr-q"), 1, ptr, 16], __th_5);
        let __th_7 = cons(vec![sym("ldr-q"), 2, ptr, 32], __th_6);
        let __th_8 = cons(vec![sym("ldr-q"), 3, ptr, 48], __th_7);
        let __th_9 = cons(vec![sym("add-i"), ptr, ptr, 64], __th_8);
        cons(vec![sym("sub-i"), len_2, len_2, 64], __th_9)
    };
    let a1 = {
        let __th_1 = xa_a64ae_hash4(a0);
        let __th_2 = cons(vec![sym("b"), concat(p, "4")], __th_1);
        let __th_3 = cons(vec![sym("lbl"), concat(p, "1")], __th_2);
        let __th_4 = cons(vec![sym("cmp-i"), len_2, 16], __th_3);
        let __th_5 = cons(vec![sym("bcond"), "lo", concat(p, "r")], __th_4);
        let __th_6 = cons(vec![sym("ldr-q"), 0, ptr, 0], __th_5);
        let __th_7 = cons(vec![sym("add-i"), ptr, ptr, 16], __th_6);
        cons(vec![sym("sub-i"), len_2, len_2, 16], __th_7)
    };
    let a2 = {
        let __th_1 = xa_a64ae_hash1(a1);
        let __th_2 = cons(vec![sym("b"), concat(p, "1")], __th_1);
        let __th_3 = cons(vec![sym("lbl"), concat(p, "r")], __th_2);
        cons(vec![sym("cbz"), len_2, concat(p, "d")], __th_3)
    };
    cons(
        vec![sym("lbl"), concat(p, "d")],
        xa_a64ae_hash1(xa_a64ae_partial(a2, concat(p, "c"), ptr, len_2))
    )
}

/// Advance the CTR state and write the next big-endian counter block into `b`.
// local
fn xa_a64ae_ctr_next(acc: Val, b: Val) -> Val {
    let __th_1 = acc;
    let __th_2 = cons(vec![sym("v-add"), sym("s4"), 9, 9, 10], __th_1);
    cons(vec![sym("v-rev32"), b, 9], __th_2)
}

/// Emit the leaf prologue: frame, d8..d15 saves, ctx in x15, key schedule for `nr` rounds.
// local
fn xa_a64ae_gcm_prologue(acc: Val, nr: Val) -> Val {
    xa_a64ae_expand({
        let __th_1 = acc;
        let __th_2 = cons(vec![sym("sub-i"), 31, 31, 352], __th_1);
        let __th_3 = cons(vec![sym("stp-d-off"), 8, 9, 31, 36], __th_2);
        let __th_4 = cons(vec![sym("stp-d-off"), 10, 11, 31, 38], __th_3);
        let __th_5 = cons(vec![sym("stp-d-off"), 12, 13, 31, 40], __th_4);
        let __th_6 = cons(vec![sym("stp-d-off"), 14, 15, 31, 42], __th_5);
        let __th_7 = cons(vec![sym("mov-rr"), 15, 0], __th_6);
        cons(vec![sym("ldr-x"), 11, 15, 0], __th_7)
    }, nr)
}

/// Emit GCM setup: G, H^1..H^4, J0, E(K, J0) at `[sp + 256]`, CTR state, increment, zero X, ctx fields in x2..x9.
// local
fn xa_a64ae_gcm_setup(acc: Val, nr: Val) -> Val {
    let a0 = {
        let __th_1 = xa_a64ae_enc1({
            let __th_1 = acc;
            let __th_2 = cons(vec![sym("movz"), 9, 135, 0], __th_1);
            let __th_3 = cons(vec![sym("v-dup-gpr"), sym("d2"), 15, 9], __th_2);
            cons(vec![sym("v-movi0"), 0], __th_3)
        }, 0, nr);
        let __th_2 = cons(vec![sym("v-rbit"), 11, 0], __th_1);
        cons(vec![sym("v-mov"), 0, 11], __th_2)
    };
    let a1 = xa_a64ae_reduce(xa_a64ae_mul_first(a0, 0, 11), 12);
    let a2 = xa_a64ae_reduce(xa_a64ae_mul_first(cons(vec![sym("v-mov"), 0, 12], a1), 0, 11), 13);
    let a3 = xa_a64ae_reduce(xa_a64ae_mul_first(cons(vec![sym("v-mov"), 0, 13], a2), 0, 11), 14);
    let a4 = {
        let __th_1 = a3;
        let __th_2 = cons(vec![sym("ldr-x"), 2, 15, 8], __th_1);
        let __th_3 = cons(vec![sym("ldr-x"), 10, 2, 0], __th_2);
        let __th_4 = cons(vec![sym("ldr-w"), 11, 2, 8], __th_3);
        let __th_5 = cons(vec![sym("str-x"), 10, 31, 240], __th_4);
        let __th_6 = cons(vec![sym("str-w"), 11, 31, 248], __th_5);
        let __th_7 = cons(vec![sym("movz"), 12, 256, 1], __th_6);
        let __th_8 = cons(vec![sym("str-w"), 12, 31, 252], __th_7);
        let __th_9 = cons(vec![sym("ldr-q"), 9, 31, 240], __th_8);
        cons(vec![sym("v-mov"), 0, 9], __th_9)
    };
    let __th_1 = xa_a64ae_enc1(a4, 0, nr);
    let __th_2 = cons(vec![sym("str-q"), 0, 31, 256], __th_1);
    let __th_3 = cons(vec![sym("v-rev32"), 9, 9], __th_2);
    let __th_4 = cons(vec![sym("v-movi0"), 10], __th_3);
    let __th_5 = cons(vec![sym("movz"), 12, 1, 0], __th_4);
    let __th_6 = cons(vec![sym("v-ins-s"), 10, 12, 3], __th_5);
    let __th_7 = cons(vec![sym("v-movi0"), 8], __th_6);
    let __th_8 = cons(vec![sym("ldr-x"), 3, 15, 16], __th_7);
    let __th_9 = cons(vec![sym("ldr-x"), 4, 15, 24], __th_8);
    let __th_10 = cons(vec![sym("ldr-x"), 5, 15, 32], __th_9);
    let __th_11 = cons(vec![sym("ldr-x"), 6, 15, 40], __th_10);
    let __th_12 = cons(vec![sym("ldr-x"), 7, 15, 48], __th_11);
    let __th_13 = cons(vec![sym("ldr-x"), 8, 15, 56], __th_12);
    cons(vec![sym("ldr-x"), 9, 15, 64], __th_13)
}

/// Emit the 4-block and 1-block CTR loops (x10 = in, x11 = remaining, x12 = out); seal hashes each ciphertext group.
// local
fn xa_a64ae_gcm_ctr_bulk(acc: Val, nr: Val, p: Val) -> Val {
    let a0 = {
        let __th_1 = acc;
        let __th_2 = cons(vec![sym("lbl"), concat(p, "_ctr")], __th_1);
        let __th_3 = cons(vec![sym("mov-rr"), 10, 5], __th_2);
        let __th_4 = cons(vec![sym("mov-rr"), 11, 6], __th_3);
        let __th_5 = cons(vec![sym("mov-rr"), 12, 7], __th_4);
        let __th_6 = cons(vec![sym("lbl"), concat(p, "_b4")], __th_5);
        let __th_7 = cons(vec![sym("cmp-i"), 11, 64], __th_6);
        cons(vec![sym("bcond"), "lo", concat(p, "_b1")], __th_7)
    };
    let a1 = xa_a64ae_ctr_next(xa_a64ae_ctr_next(xa_a64ae_ctr_next(xa_a64ae_ctr_next(a0, 0), 1), 2), 3);
    let a2 = {
        let __th_1 = xa_a64ae_enc4_loop(a1, 0, nr);
        let __th_2 = cons(vec![sym("ldr-q"), 4, 10, 0], __th_1);
        let __th_3 = cons(vec![sym("ldr-q"), 5, 10, 16], __th_2);
        let __th_4 = cons(vec![sym("ldr-q"), 6, 10, 32], __th_3);
        let __th_5 = cons(vec![sym("ldr-q"), 7, 10, 48], __th_4);
        let __th_6 = cons(vec![sym("v-eor"), 0, 0, 4], __th_5);
        let __th_7 = cons(vec![sym("v-eor"), 1, 1, 5], __th_6);
        let __th_8 = cons(vec![sym("v-eor"), 2, 2, 6], __th_7);
        let __th_9 = cons(vec![sym("v-eor"), 3, 3, 7], __th_8);
        let __th_10 = cons(vec![sym("str-q"), 0, 12, 0], __th_9);
        let __th_11 = cons(vec![sym("str-q"), 1, 12, 16], __th_10);
        let __th_12 = cons(vec![sym("str-q"), 2, 12, 32], __th_11);
        let __th_13 = cons(vec![sym("str-q"), 3, 12, 48], __th_12);
        let __th_14 = cons(vec![sym("add-i"), 10, 10, 64], __th_13);
        let __th_15 = cons(vec![sym("add-i"), 12, 12, 64], __th_14);
        let __th_16 = cons(vec![sym("sub-i"), 11, 11, 64], __th_15);
        cons(vec![sym("cbnz"), 9, concat(p, "_b4")], __th_16)
    };
    let a3 = {
        let __th_1 = xa_a64ae_hash4(a2);
        let __th_2 = cons(vec![sym("b"), concat(p, "_b4")], __th_1);
        let __th_3 = cons(vec![sym("lbl"), concat(p, "_b1")], __th_2);
        let __th_4 = cons(vec![sym("cmp-i"), 11, 16], __th_3);
        cons(vec![sym("bcond"), "lo", concat(p, "_rem")], __th_4)
    };
    let a4 = {
        let __th_1 = xa_a64ae_enc1(xa_a64ae_ctr_next(a3, 0), 0, nr);
        let __th_2 = cons(vec![sym("ldr-q"), 4, 10, 0], __th_1);
        let __th_3 = cons(vec![sym("v-eor"), 0, 0, 4], __th_2);
        let __th_4 = cons(vec![sym("str-q"), 0, 12, 0], __th_3);
        let __th_5 = cons(vec![sym("add-i"), 10, 10, 16], __th_4);
        let __th_6 = cons(vec![sym("add-i"), 12, 12, 16], __th_5);
        let __th_7 = cons(vec![sym("sub-i"), 11, 11, 16], __th_6);
        cons(vec![sym("cbnz"), 9, concat(p, "_b1")], __th_7)
    };
    cons(vec![sym("b"), concat(p, "_b1")], xa_a64ae_hash1(a4))
}

/// Emit the 1..15 byte CTR tail: keystream at `[sp + 240]`, ciphertext copy zero-padded at `[sp + 272]` for seal. The
/// up-counting frame index x16 = 240 + i < 240 + x11 (x17 = x16 + 32) bounds every stack access to those blocks.
// local
fn xa_a64ae_gcm_ctr_tail(acc: Val, nr: Val, p: Val) -> Val {
    let a0 = {
        let __th_1 = xa_a64ae_enc1(xa_a64ae_ctr_next({
            let __th_1 = acc;
            let __th_2 = cons(vec![sym("lbl"), concat(p, "_rem")], __th_1);
            cons(vec![sym("cbz"), 11, concat(p, "_pdone")], __th_2)
        }, 0), 0, nr);
        let __th_2 = cons(vec![sym("str-q"), 0, 31, 240], __th_1);
        let __th_3 = cons(vec![sym("str-x"), 31, 31, 272], __th_2);
        let __th_4 = cons(vec![sym("str-x"), 31, 31, 280], __th_3);
        let __th_5 = cons(vec![sym("movz"), 16, 240, 0], __th_4);
        let __th_6 = cons(vec![sym("sub-i"), 10, 10, 240], __th_5);
        let __th_7 = cons(vec![sym("sub-i"), 12, 12, 240], __th_6);
        let __th_8 = cons(vec![sym("add-i"), 11, 11, 240], __th_7);
        let __th_9 = cons(vec![sym("lbl"), concat(p, "_rlp")], __th_8);
        let __th_10 = cons(vec![sym("ldr-rb"), 13, 10, 16, 0], __th_9);
        let __th_11 = cons(vec![sym("ldr-rb"), 14, 31, 16, 0], __th_10);
        let __th_12 = cons(vec![sym("eor-r"), 13, 13, 14], __th_11);
        let __th_13 = cons(vec![sym("str-rb"), 13, 12, 16, 0], __th_12);
        let __th_14 = cons(vec![sym("add-i"), 17, 16, 32], __th_13);
        let __th_15 = cons(vec![sym("str-rb"), 13, 31, 17, 0], __th_14);
        let __th_16 = cons(vec![sym("add-i"), 16, 16, 1], __th_15);
        let __th_17 = cons(vec![sym("cmp-r"), 16, 11], __th_16);
        let __th_18 = cons(vec![sym("bcond"), "lo", concat(p, "_rlp")], __th_17);
        let __th_19 = cons(vec![sym("cbnz"), 9, concat(p, "_ok")], __th_18);
        cons(vec![sym("ldr-q"), 0, 31, 272], __th_19)
    };
    let __th_1 = xa_a64ae_hash1(a0);
    let __th_2 = cons(vec![sym("lbl"), concat(p, "_pdone")], __th_1);
    cons(vec![sym("cbnz"), 9, concat(p, "_ok")], __th_2)
}

/// Emit the length block, tag computation, seal store / open constant-time compare, and the common epilogue, which
/// restores d8..d15 and then zeroes v0..v7, v16..v31 and the key schedule / scratch frame [sp + 0, 288).
// local
fn xa_a64ae_gcm_final(acc: Val, p: Val) -> Val {
    let a0 = {
        let __th_1 = acc;
        let __th_2 = cons(vec![sym("lbl"), concat(p, "_len")], __th_1);
        let __th_3 = cons(vec![sym("ldr-x"), 13, 15, 24], __th_2);
        let __th_4 = cons(vec![sym("ldr-x"), 14, 15, 40], __th_3);
        let __th_5 = cons(vec![sym("ubfm"), 13, 13, 61, 60], __th_4);
        let __th_6 = cons(vec![sym("ubfm"), 14, 14, 61, 60], __th_5);
        let __th_7 = cons(vec![sym("rev"), 13, 13], __th_6);
        let __th_8 = cons(vec![sym("rev"), 14, 14], __th_7);
        let __th_9 = cons(vec![sym("str-x"), 13, 31, 240], __th_8);
        let __th_10 = cons(vec![sym("str-x"), 14, 31, 248], __th_9);
        cons(vec![sym("ldr-q"), 0, 31, 240], __th_10)
    };
    let __th_1 = xa_a64ae_hash1(a0);
    let __th_2 = cons(vec![sym("v-rbit"), 0, 8], __th_1);
    let __th_3 = cons(vec![sym("ldr-q"), 1, 31, 256], __th_2);
    let __th_4 = cons(vec![sym("v-eor"), 0, 0, 1], __th_3);
    let __th_5 = cons(vec![sym("cbz"), 9, concat(p, "_st")], __th_4);
    let __th_6 = cons(vec![sym("ldr-q"), 1, 8, 0], __th_5);
    let __th_7 = cons(vec![sym("v-eor"), 0, 0, 1], __th_6);
    let __th_8 = cons(vec![sym("v-umov-d"), 13, 0, 0], __th_7);
    let __th_9 = cons(vec![sym("v-umov-d"), 14, 0, 1], __th_8);
    let __th_10 = cons(vec![sym("orr-r"), 13, 13, 14], __th_9);
    let __th_11 = cons(vec![sym("cbz"), 13, concat(p, "_ctr")], __th_10);
    let __th_12 = cons(vec![sym("movz"), 0, 0, 0], __th_11);
    let __th_13 = cons(vec![sym("b"), concat(p, "_ret")], __th_12);
    let __th_14 = cons(vec![sym("lbl"), concat(p, "_st")], __th_13);
    let __th_15 = cons(vec![sym("str-q"), 0, 8, 0], __th_14);
    let __th_16 = cons(vec![sym("lbl"), concat(p, "_ok")], __th_15);
    let __th_17 = cons(vec![sym("movz"), 0, 1, 0], __th_16);
    let __th_18 = cons(vec![sym("lbl"), concat(p, "_ret")], __th_17);
    let __th_19 = cons(vec![sym("ldp-d-off"), 8, 9, 31, 36], __th_18);
    let __th_20 = cons(vec![sym("ldp-d-off"), 10, 11, 31, 38], __th_19);
    let __th_21 = cons(vec![sym("ldp-d-off"), 12, 13, 31, 40], __th_20);
    let __th_22 = cons(vec![sym("ldp-d-off"), 14, 15, 31, 42], __th_21);
    let __th_23 = xa_a64ae_wipe_tail(288, __th_22);
    let __th_24 = cons(vec![sym("add-i"), 31, 31, 352], __th_23);
    let __th_25 = cons(vec![sym("str-x"), 31, 28, 224], __th_24);
    cons(vec![sym("ret")], __th_25)
}

/// Emit a complete AES-GCM leaf at label `lbl` for `nr` rounds with local label prefix `p`.
/// Flow: AAD hash; open hashes the ciphertext, verifies, then runs CTR; seal runs CTR + hash, then the tag.
// local
fn xa_a64ae_gcm_ir(lbl: Val, nr: Val, p: Val) -> Val {
    let a0 = xa_a64ae_gcm_setup(xa_a64ae_gcm_prologue(vec![vec![sym("lbl"), lbl]], nr), nr);
    let a1 = cons(vec![sym("cbz"), 9, concat(p, "_ctr")], xa_a64ae_hash_buf(a0, concat(p, "_aad"), 3, 4));
    let a2 = {
        let __th_1 = a1;
        let __th_2 = cons(vec![sym("mov-rr"), 10, 5], __th_1);
        cons(vec![sym("mov-rr"), 11, 6], __th_2)
    };
    let a3 = cons(vec![sym("b"), concat(p, "_len")], xa_a64ae_hash_buf(a2, concat(p, "_auth"), 10, 11));
    let a4 = xa_a64ae_gcm_ctr_tail(xa_a64ae_gcm_ctr_bulk(a3, nr, p), nr, p);
    reverse(xa_a64ae_gcm_final(a4, p))
}

/// Zero v0..v7 and v16..v31, then store v0 over the frame `[sp + 0, n)` (round keys and scratch blocks), so no key
/// schedule, keystream or GHASH state survives a leaf's return.
// local
fn xa_a64ae_wipe_tail(n: Val, acc: Val) -> Val {
    xa_a64ae_wipe_frame(xa_a64ae_zero_vregs(acc, vec![0, 1, 2, 3, 4, 5, 6, 7, 16, 17, 18, 19, 20, 21, 22, 23, 24, 25, 26, 27, 28, 29, 30, 31]), 0, n)
}

/// Emit zero stores of v0 over `[sp + off, n)` in 16-byte steps.
// local
fn xa_a64ae_wipe_frame(acc: Val, off: Val, n: Val) -> Val {
    if (off >= n) {
        acc
    } else {
        xa_a64ae_wipe_frame(cons(vec![sym("str-q"), 0, 31, off], acc), (off + 16), n)
    }
}

/// Emit `rt_aead_aes128_ecb_hw(x0 = ctx {key, in, out}) -> 0` at label `lbl` (uses v0, v6, v7, v16..v26 only; the
/// registers and the 176-byte key schedule frame are zeroed before return).
// local
fn xa_a64ae_ecb_ir(lbl: Val) -> Val {
    let a0 = xa_a64ae_expand({
        let __th_1 = vec![vec![sym("lbl"), lbl]];
        let __th_2 = cons(vec![sym("sub-i"), 31, 31, 176], __th_1);
        cons(vec![sym("ldr-x"), 11, 0, 0], __th_2)
    }, 10);
    reverse(
        {
            let __th_1 = xa_a64ae_enc1({
                let __th_1 = a0;
                let __th_2 = cons(vec![sym("ldr-x"), 12, 0, 8], __th_1);
                cons(vec![sym("ldr-q"), 0, 12, 0], __th_2)
            }, 0, 10);
            let __th_2 = cons(vec![sym("ldr-x"), 13, 0, 16], __th_1);
            let __th_3 = cons(vec![sym("str-q"), 0, 13, 0], __th_2);
            let __th_4 = xa_a64ae_wipe_tail(176, __th_3);
            let __th_5 = cons(vec![sym("add-i"), 31, 31, 176], __th_4);
            let __th_6 = cons(vec![sym("movz"), 0, 0, 0], __th_5);
            let __th_7 = cons(vec![sym("str-x"), 31, 28, 224], __th_6);
            cons(vec![sym("ret")], __th_7)
        }
    )
}

/// Little-endian 32-bit word of the bytes of `s` at `off..off+3`, zero past the end.
// local
fn xa_a64ae_str_u32(s: Val, off: Val) -> Val {
    let b0 = (if (off < s.len()) { al_at(s, off) } else { 0 });
    let b1 = (if ((off + 1) < s.len()) { al_at(s, (off + 1)) } else { 0 });
    let b2 = (if ((off + 2) < s.len()) { al_at(s, (off + 2)) } else { 0 });
    let b3 = (if ((off + 3) < s.len()) { al_at(s, (off + 3)) } else { 0 });
    (b0 + (256 * (b1 + (256 * (b2 + (256 * b3))))))
}

/// Materialize the NUL-terminated string `s` at `[sp + off..]` with movz/movk + str-w (uses x12).
// local
fn xa_a64ae_stack_str(acc: Val, s: Val, off: Val) -> Val {
    if (off > s.len()) {
        acc
    } else {
        xa_a64ae_stack_str(cons(vec![sym("str-w"), 12, 31, off], xa_be_a64_emit_imm64_onto(12, xa_a64ae_str_u32(s, off), acc)), s, (off + 4))
    }
}

/// Emit `rt_aead_hw_probe(x0) -> flags` at label `lbl`: 1 = portable, bit 5 (32) = NEON ChaCha20 keystream leaf
/// (baseline Advanced SIMD), bit 1 (2) = AESE + PMULL usable. Walks the saved envp (an exact `ALIEN_NO_HW_AEAD=1`
/// forces 1) and then the auxv after it for AT_HWCAP (16) bits 3 (AES) and 4 (PMULL). A zero `rt_cli_envp` (C-main
/// embeddings) reports the portable path.
// local
fn xa_a64ae_probe_ir(lbl: Val) -> Val {
    let a0 = xa_a64ae_stack_str(cons(vec![sym("sub-i"), 31, 31, 32], vec![vec![sym("lbl"), lbl]]), "ALIEN_NO_HW_AEAD=1", 0);
    reverse(
        {
            let __th_1 = a0;
            let __th_2 = cons(vec![sym("adr-lbl"), 9, "rt_cli_envp"], __th_1);
            let __th_3 = cons(vec![sym("ldr-x"), 9, 9, 0], __th_2);
            let __th_4 = cons(vec![sym("movz"), 0, 1, 0], __th_3);
            let __th_5 = cons(vec![sym("cbz"), 9, ".La_aeadp_ret"], __th_4);
            let __th_6 = cons(vec![sym("lbl"), ".La_aeadp_env"], __th_5);
            let __th_7 = cons(vec![sym("ldr-x"), 10, 9, 0], __th_6);
            let __th_8 = cons(vec![sym("add-i"), 9, 9, 8], __th_7);
            let __th_9 = cons(vec![sym("cbz"), 10, ".La_aeadp_aux0"], __th_8);
            let __th_10 = cons(vec![sym("add-i"), 11, 31, 0], __th_9);
            let __th_11 = cons(vec![sym("lbl"), ".La_aeadp_cmp"], __th_10);
            let __th_12 = cons(vec![sym("ldr-b"), 12, 10, 0], __th_11);
            let __th_13 = cons(vec![sym("ldr-b"), 13, 11, 0], __th_12);
            let __th_14 = cons(vec![sym("cmp-r"), 12, 13], __th_13);
            let __th_15 = cons(vec![sym("bcond"), "ne", ".La_aeadp_env"], __th_14);
            let __th_16 = cons(vec![sym("cbz"), 13, ".La_aeadp_ret"], __th_15);
            let __th_17 = cons(vec![sym("add-i"), 10, 10, 1], __th_16);
            let __th_18 = cons(vec![sym("add-i"), 11, 11, 1], __th_17);
            let __th_19 = cons(vec![sym("b"), ".La_aeadp_cmp"], __th_18);
            let __th_20 = cons(vec![sym("lbl"), ".La_aeadp_aux0"], __th_19);
            let __th_21 = cons(vec![sym("movz"), 0, 33, 0], __th_20);
            let __th_22 = cons(vec![sym("lbl"), ".La_aeadp_aux"], __th_21);
            let __th_23 = cons(vec![sym("ldr-x"), 10, 9, 0], __th_22);
            let __th_24 = cons(vec![sym("ldr-x"), 11, 9, 8], __th_23);
            let __th_25 = cons(vec![sym("add-i"), 9, 9, 16], __th_24);
            let __th_26 = cons(vec![sym("cbz"), 10, ".La_aeadp_ret"], __th_25);
            let __th_27 = cons(vec![sym("cmp-i"), 10, 16], __th_26);
            let __th_28 = cons(vec![sym("bcond"), "ne", ".La_aeadp_aux"], __th_27);
            let __th_29 = cons(vec![sym("tbz"), 11, 3, ".La_aeadp_ret"], __th_28);
            let __th_30 = cons(vec![sym("tbz"), 11, 4, ".La_aeadp_ret"], __th_29);
            let __th_31 = cons(vec![sym("movz"), 0, 35, 0], __th_30);
            let __th_32 = cons(vec![sym("lbl"), ".La_aeadp_ret"], __th_31);
            let __th_33 = cons(vec![sym("add-i"), 31, 31, 32], __th_32);
            let __th_34 = cons(vec![sym("str-x"), 31, 28, 224], __th_33);
            cons(vec![sym("ret")], __th_34)
        }
    )
}

/// Emit `x = rotl(x, n)` on 4 lanes through the temporary `t` (rotate by 16 is one REV32 on halfwords).
// local
fn xa_a64cc_rot(acc: Val, x: Val, t: Val, n: Val) -> Val {
    if (n == 16) {
        cons(vec![sym("v-rev32-h"), x, x], acc)
    } else {
        let __th_1 = acc;
        let __th_2 = cons(vec![sym("v-shl-s4"), t, x, n], __th_1);
        let __th_3 = cons(vec![sym("v-sri-s4"), t, x, (32 - n)], __th_2);
        cons(vec![sym("v-mov"), x, t], __th_3)
    }
}

/// Emit `w[x] += w[y]` (4 lanes) for every quarter round in `qs`.
// local
fn xa_a64cc_adds(acc: Val, qs: Val, x: Val, y: Val) -> Val {
    if qs.is_none() {
        acc
    } else {
        xa_a64cc_adds(cons(vec![sym("v-add"), sym("s4"), nth(x, head(qs)), nth(x, head(qs)), nth(y, head(qs))], acc), tail(qs), x, y)
    }
}

/// Emit `w[z] ^= w[x]` for every quarter round in `qs`.
// local
fn xa_a64cc_eors(acc: Val, qs: Val, z: Val, x: Val) -> Val {
    if qs.is_none() {
        acc
    } else {
        xa_a64cc_eors(cons(vec![sym("v-eor"), nth(z, head(qs)), nth(z, head(qs)), nth(x, head(qs))], acc), tail(qs), z, x)
    }
}

/// Rotate word `z` of every quarter round in `qs` by `n`, each through its own temporary from v`t`.
// local
fn xa_a64cc_rots(acc: Val, qs: Val, z: Val, n: Val, t: Val) -> Val {
    if qs.is_none() {
        acc
    } else {
        xa_a64cc_rots(xa_a64cc_rot(acc, nth(z, head(qs)), t, n), tail(qs), z, n, (t + 1))
    }
}

/// Emit one ChaCha20 step `w[x] += w[y]; w[z] ^= w[x]; w[z] <<<= n` for every quarter round in `qs` (temporaries
/// v16..v19).
// local
fn xa_a64cc_step(acc: Val, qs: Val, x: Val, y: Val, z: Val, n: Val) -> Val {
    xa_a64cc_rots(xa_a64cc_eors(xa_a64cc_adds(acc, qs, x, y), qs, z, x), qs, z, n, 16)
}

/// Emit the 4 quarter rounds `qs` (each (a b c d) word registers) interleaved step by step.
// local
fn xa_a64cc_qr4(acc: Val, qs: Val) -> Val {
    let a0 = xa_a64cc_step(acc, qs, 0, 1, 3, 16);
    let a1 = xa_a64cc_step(a0, qs, 2, 3, 1, 12);
    let a2 = xa_a64cc_step(a1, qs, 0, 1, 3, 8);
    xa_a64cc_step(a2, qs, 2, 3, 1, 7)
}

/// Emit one double round: 4 column quarter rounds, then 4 diagonal ones.
// local
fn xa_a64cc_dround(acc: Val) -> Val {
    xa_a64cc_qr4(xa_a64cc_qr4(acc, vec![vec![0, 4, 8, 12], vec![1, 5, 9, 13], vec![2, 6, 10, 14], vec![3, 7, 11, 15]]), vec![vec![0, 5, 10, 15], vec![1, 6, 11, 12], vec![2, 7, 8, 13], vec![3, 4, 9, 14]])
}

/// Emit `[sp + off] = splat(w9)` through v16.
// local
fn xa_a64cc_splat(acc: Val, off: Val) -> Val {
    let __th_1 = acc;
    let __th_2 = cons(vec![sym("v-dup-gpr"), sym("s4"), 16, 9], __th_1);
    cons(vec![sym("str-q"), 16, 31, off], __th_2)
}

/// Emit the splats of the 32-bit words at `[base + 4 i]`, i = 0.., into frame slots from `off`.
// local
fn xa_a64cc_splat_words(acc: Val, base: Val, i: Val, n: Val, off: Val) -> Val {
    if (i >= n) {
        acc
    } else {
        xa_a64cc_splat_words(xa_a64cc_splat(cons(vec![sym("ldr-w"), 9, base, (4 * i)], acc), (off + (16 * i))), base, (i + 1), n, off)
    }
}

/// Emit the sigma constant splats into frame slots 0..3.
// local
fn xa_a64cc_sigma(acc: Val, ws: Val, i: Val) -> Val {
    if ws.is_none() {
        acc
    } else {
        xa_a64cc_sigma(xa_a64cc_splat(xa_be_a64_emit_imm64_onto(9, head(ws), acc), (16 * i)), tail(ws), (i + 1))
    }
}

/// Emit the frame setup: sigma, key, counter lanes (c, c + 1, c + 2, c + 3), nonce and the counter step (x15 = ctx).
// local
fn xa_a64cc_setup(acc: Val) -> Val {
    let a0 = xa_a64cc_sigma(acc, vec![1634760805, 857760878, 2036477234, 1797285236], 0);
    let a1 = xa_a64cc_splat_words(cons(vec![sym("ldr-x"), 10, 15, 0], a0), 10, 0, 8, 64);
    let a2 = {
        let __th_1 = a1;
        let __th_2 = cons(vec![sym("ldr-w"), 9, 15, 16], __th_1);
        let __th_3 = cons(vec![sym("v-dup-gpr"), sym("s4"), 16, 9], __th_2);
        let __th_4 = cons(vec![sym("v-movi0"), 17], __th_3);
        let __th_5 = cons(vec![sym("movz"), 10, 1, 0], __th_4);
        let __th_6 = cons(vec![sym("v-ins-s"), 17, 10, 1], __th_5);
        let __th_7 = cons(vec![sym("movz"), 10, 2, 0], __th_6);
        let __th_8 = cons(vec![sym("v-ins-s"), 17, 10, 2], __th_7);
        let __th_9 = cons(vec![sym("movz"), 10, 3, 0], __th_8);
        let __th_10 = cons(vec![sym("v-ins-s"), 17, 10, 3], __th_9);
        let __th_11 = cons(vec![sym("v-add"), sym("s4"), 16, 16, 17], __th_10);
        cons(vec![sym("str-q"), 16, 31, 192], __th_11)
    };
    let a3 = xa_a64cc_splat_words(cons(vec![sym("ldr-x"), 10, 15, 8], a2), 10, 0, 3, 208);
    xa_a64cc_splat(cons(vec![sym("movz"), 9, 4, 0], a3), 256)
}

/// Emit `v_i (+)= [sp + 16 i]` for words i..15: a load when `add` is nil, else a feed-forward add through v16.
// local
fn xa_a64cc_words(acc: Val, i: Val, add: Val) -> Val {
    if (i > 15) {
        acc
    } else {
        xa_a64cc_words(if al_truthy(&(add)) {
            {
                let __th_1 = acc;
                let __th_2 = cons(vec![sym("ldr-q"), 16, 31, (16 * i)], __th_1);
                cons(vec![sym("v-add"), sym("s4"), i, i, 16], __th_2)
            }
        } else {
            cons(vec![sym("ldr-q"), i, 31, (16 * i)], acc)
        }, (i + 1), add)
    }
}

/// Emit the XOR + store of block rows v(20 + b), b = 0..3, at byte offset `64 b + off`.
// local
fn xa_a64cc_out_rows(acc: Val, off: Val, b: Val) -> Val {
    if (b > 3) {
        acc
    } else {
        xa_a64cc_out_rows({
            let __th_1 = acc;
            let __th_2 = cons(vec![sym("ldr-q"), 24, 10, (off + (64 * b))], __th_1);
            let __th_3 = cons(vec![sym("v-eor"), 24, 24, (20 + b)], __th_2);
            cons(vec![sym("str-q"), 24, 11, (off + (64 * b))], __th_3)
        }, off, (b + 1))
    }
}

/// Emit the transpose of words 4g..4g+3 into 4 block rows and their XOR into `[x11 + 64 b + 16 g]` from `[x10 ..]`.
// local
fn xa_a64cc_out_group(acc: Val, g: Val) -> Val {
    let w = (4 * g);
    let off = (16 * g);
    let a0 = {
        let __th_1 = acc;
        let __th_2 = cons(vec![sym("v-zip1-s4"), 16, w, (w + 1)], __th_1);
        let __th_3 = cons(vec![sym("v-zip2-s4"), 17, w, (w + 1)], __th_2);
        let __th_4 = cons(vec![sym("v-zip1-s4"), 18, (w + 2), (w + 3)], __th_3);
        let __th_5 = cons(vec![sym("v-zip2-s4"), 19, (w + 2), (w + 3)], __th_4);
        let __th_6 = cons(vec![sym("v-zip1-d"), 20, 16, 18], __th_5);
        let __th_7 = cons(vec![sym("v-zip2-d"), 21, 16, 18], __th_6);
        let __th_8 = cons(vec![sym("v-zip1-d"), 22, 17, 19], __th_7);
        cons(vec![sym("v-zip2-d"), 23, 17, 19], __th_8)
    };
    xa_a64cc_out_rows(a0, off, 0)
}

/// Emit zero stores of v16 over the 288-byte frame from `[sp + off]`.
// local
fn xa_a64cc_wipe(acc: Val, off: Val) -> Val {
    if (off >= 288) {
        acc
    } else {
        xa_a64cc_wipe(cons(vec![sym("str-q"), 16, 31, off], acc), (off + 16))
    }
}

/// Emit `rt_aead_chacha20_avx2` (AArch64 NEON keystream contract) at label `lbl`.
// local
fn xa_a64cc_ir(lbl: Val) -> Val {
    let a0 = {
        let __th_1 = vec![vec![sym("lbl"), lbl]];
        let __th_2 = cons(vec![sym("ldr-x"), 12, 0, 32], __th_1);
        let __th_3 = cons(vec![sym("cmp-i"), 12, 256], __th_2);
        let __th_4 = cons(vec![sym("bcond"), "lo", ".La_cc_zero"], __th_3);
        let __th_5 = cons(vec![sym("ldr-x"), 9, 0, 16], __th_4);
        let __th_6 = cons(vec![sym("movz"), 10, 1, 2], __th_5);
        let __th_7 = cons(vec![sym("cmp-r"), 9, 10], __th_6);
        let __th_8 = cons(vec![sym("bcond"), "hs", ".La_cc_zero"], __th_7);
        let __th_9 = cons(vec![sym("sub-r"), 10, 10, 9], __th_8);
        let __th_10 = cons(vec![sym("ubfm"), 10, 10, 58, 57], __th_9);
        let __th_11 = cons(vec![sym("cmp-r"), 12, 10], __th_10);
        let __th_12 = cons(vec![sym("bcond"), "hi", ".La_cc_zero"], __th_11);
        let __th_13 = cons(vec![sym("sub-i"), 31, 31, 352], __th_12);
        let __th_14 = cons(vec![sym("stp-d-off"), 8, 9, 31, 36], __th_13);
        let __th_15 = cons(vec![sym("stp-d-off"), 10, 11, 31, 38], __th_14);
        let __th_16 = cons(vec![sym("stp-d-off"), 12, 13, 31, 40], __th_15);
        let __th_17 = cons(vec![sym("stp-d-off"), 14, 15, 31, 42], __th_16);
        cons(vec![sym("mov-rr"), 15, 0], __th_17)
    };
    let a1 = {
        let __th_1 = xa_a64cc_setup(a0);
        let __th_2 = cons(vec![sym("ldr-x"), 10, 15, 24], __th_1);
        let __th_3 = cons(vec![sym("ldr-x"), 11, 15, 40], __th_2);
        let __th_4 = cons(vec![sym("movz"), 13, 0, 0], __th_3);
        let __th_5 = cons(vec![sym("lbl"), ".La_cc_lp"], __th_4);
        let __th_6 = cons(vec![sym("cmp-i"), 12, 256], __th_5);
        cons(vec![sym("bcond"), "lo", ".La_cc_done"], __th_6)
    };
    let a2 = {
        let __th_1 = xa_a64cc_dround({
            let __th_1 = xa_a64cc_words(a1, 0, None);
            let __th_2 = cons(vec![sym("movz"), 14, 10, 0], __th_1);
            cons(vec![sym("lbl"), ".La_cc_rnd"], __th_2)
        });
        let __th_2 = cons(vec![sym("sub-i"), 14, 14, 1], __th_1);
        cons(vec![sym("cbnz"), 14, ".La_cc_rnd"], __th_2)
    };
    let a3 = xa_a64cc_out_group(xa_a64cc_out_group(xa_a64cc_out_group(xa_a64cc_out_group(xa_a64cc_words(a2, 0, true), 0), 1), 2), 3);
    let a4 = {
        let __th_1 = a3;
        let __th_2 = cons(vec![sym("ldr-q"), 16, 31, 192], __th_1);
        let __th_3 = cons(vec![sym("ldr-q"), 17, 31, 256], __th_2);
        let __th_4 = cons(vec![sym("v-add"), sym("s4"), 16, 16, 17], __th_3);
        let __th_5 = cons(vec![sym("str-q"), 16, 31, 192], __th_4);
        let __th_6 = cons(vec![sym("add-i"), 10, 10, 256], __th_5);
        let __th_7 = cons(vec![sym("add-i"), 11, 11, 256], __th_6);
        let __th_8 = cons(vec![sym("sub-i"), 12, 12, 256], __th_7);
        let __th_9 = cons(vec![sym("add-i"), 13, 13, 256], __th_8);
        let __th_10 = cons(vec![sym("b"), ".La_cc_lp"], __th_9);
        let __th_11 = cons(vec![sym("lbl"), ".La_cc_done"], __th_10);
        cons(vec![sym("v-movi0"), 16], __th_11)
    };
    reverse(
        {
            let __th_1 = xa_a64ae_zero_vregs(xa_a64cc_wipe(a4, 0), vec![0, 1, 2, 3, 4, 5, 6, 7, 17, 18, 19, 20, 21, 22, 23, 24]);
            let __th_2 = cons(vec![sym("ldp-d-off"), 8, 9, 31, 36], __th_1);
            let __th_3 = cons(vec![sym("ldp-d-off"), 10, 11, 31, 38], __th_2);
            let __th_4 = cons(vec![sym("ldp-d-off"), 12, 13, 31, 40], __th_3);
            let __th_5 = cons(vec![sym("ldp-d-off"), 14, 15, 31, 42], __th_4);
            let __th_6 = cons(vec![sym("add-i"), 31, 31, 352], __th_5);
            let __th_7 = cons(vec![sym("mov-rr"), 0, 13], __th_6);
            let __th_8 = cons(vec![sym("str-x"), 31, 28, 224], __th_7);
            let __th_9 = cons(vec![sym("ret")], __th_8);
            let __th_10 = cons(vec![sym("lbl"), ".La_cc_zero"], __th_9);
            let __th_11 = cons(vec![sym("movz"), 0, 0, 0], __th_10);
            let __th_12 = cons(vec![sym("str-x"), 31, 28, 224], __th_11);
            cons(vec![sym("ret")], __th_12)
        }
    )
}

/// Rotating working-state register roles (i0 i1 i2 i3 i4) of double round `d` (period 5).
// local
fn xa_a64ae_sha512_roles(d: Val) -> Val {
    nth(
        al_mod(d, 5),
        vec![
            vec![0, 1, 2, 3, 4],
            vec![3, 0, 4, 2, 1],
            vec![2, 3, 1, 4, 0],
            vec![4, 2, 0, 1, 3],
            vec![1, 4, 3, 0, 2]
        ]
    )
}

/// Message register holding words 2(d + k) and 2(d + k) + 1.
// local
fn xa_a64ae_sha512_wreg(d: Val, k: Val) -> Val {
    (24 + al_mod((d + k), 8))
}

/// Emit double round `d` (rounds 2d, 2d + 1): add K + W, SHA512H / SHA512H2, and for d < 32 the SHA512SU0 / SHA512SU1
/// expansion of the message pair used 8 double rounds later (K table base in x4).
// local
fn xa_a64ae_sha512_dround(acc: Val, d: Val) -> Val {
    let r = xa_a64ae_sha512_roles(d);
    let i0 = nth(0, r);
    let i1 = nth(1, r);
    let i2 = nth(2, r);
    let i3 = nth(3, r);
    let i4 = nth(4, r);
    let w0 = xa_a64ae_sha512_wreg(d, 0);
    let w1 = xa_a64ae_sha512_wreg(d, 1);
    let w2 = xa_a64ae_sha512_wreg(d, 7);
    let w3 = xa_a64ae_sha512_wreg(d, 4);
    let w4 = xa_a64ae_sha512_wreg(d, 5);
    let su = (d < 32);
    let a0 = {
        let __th_1 = acc;
        let __th_2 = cons(vec![sym("ldr-q"), 16, 4, (16 * d)], __th_1);
        let __th_3 = cons(vec![sym("v-add"), sym("d2"), 5, 16, w0], __th_2);
        let __th_4 = cons(vec![sym("v-ext"), 6, i2, i3, 8], __th_3);
        let __th_5 = cons(vec![sym("v-ext"), 5, 5, 5, 8], __th_4);
        let __th_6 = cons(vec![sym("v-ext"), 7, i1, i2, 8], __th_5);
        cons(vec![sym("v-add"), sym("d2"), i3, i3, 5], __th_6)
    };
    let a1 = if al_truthy(&(su)) {
        {
            let __th_1 = a0;
            let __th_2 = cons(vec![sym("v-ext"), 5, w3, w4, 8], __th_1);
            cons(vec![sym("v-sha512su0"), w0, w1], __th_2)
        }
    } else {
        a0
    };
    let a2 = cons(vec![sym("v-sha512h"), i3, 6, 7], a1);
    let a3 = (if al_truthy(&(su)) { cons(vec![sym("v-sha512su1"), w0, w2, 5], a2) } else { a2 });
    let __th_1 = a3;
    let __th_2 = cons(vec![sym("v-add"), sym("d2"), i4, i1, i3], __th_1);
    cons(vec![sym("v-sha512h2"), i3, i1, i0], __th_2)
}

/// Emit double rounds d..39.
// local
fn xa_a64ae_sha512_drounds(acc: Val, d: Val) -> Val {
    if (d > 39) {
        acc
    } else {
        xa_a64ae_sha512_drounds(xa_a64ae_sha512_dround(acc, d), (d + 1))
    }
}

/// Load message pair i..7 from `[x1 + 16 i]` into v(24 + i) and byte-reverse each 64-bit word.
// local
fn xa_a64ae_load_wq(acc: Val, i: Val) -> Val {
    if (i > 7) {
        acc
    } else {
        xa_a64ae_load_wq({
            let __th_1 = acc;
            let __th_2 = cons(vec![sym("ldr-q"), (24 + i), 1, (16 * i)], __th_1);
            cons(vec![sym("v-rev64"), (24 + i), (24 + i)], __th_2)
        }, (i + 1))
    }
}

/// Emit `movi vN.2d, #0` for each register in `regs`.
// local
fn xa_a64ae_zero_vregs(acc: Val, regs: Val) -> Val {
    if regs.is_none() {
        acc
    } else {
        xa_a64ae_zero_vregs(cons(vec![sym("v-movi0"), head(regs)], acc), tail(regs))
    }
}

/// Emit `rt_sha512_blocks_hw` at label `lbl`; the scratch vector registers are zeroed before return.
// local
fn xa_a64ae_sha512_ir(lbl: Val) -> Val {
    let a0 = {
        let __th_1 = vec![vec![sym("lbl"), lbl]];
        let __th_2 = cons(vec![sym("ldr-q"), 20, 0, 0], __th_1);
        let __th_3 = cons(vec![sym("ldr-q"), 21, 0, 16], __th_2);
        let __th_4 = cons(vec![sym("ldr-q"), 22, 0, 32], __th_3);
        let __th_5 = cons(vec![sym("ldr-q"), 23, 0, 48], __th_4);
        let __th_6 = cons(vec![sym("mov-rr"), 4, 3], __th_5);
        cons(vec![sym("lbl"), ".La_sha512_blk"], __th_6)
    };
    let a1 = xa_a64ae_load_wq(a0, 0);
    let a2 = {
        let __th_1 = a1;
        let __th_2 = cons(vec![sym("add-i"), 1, 1, 128], __th_1);
        let __th_3 = cons(vec![sym("v-mov"), 0, 20], __th_2);
        let __th_4 = cons(vec![sym("v-mov"), 1, 21], __th_3);
        let __th_5 = cons(vec![sym("v-mov"), 2, 22], __th_4);
        cons(vec![sym("v-mov"), 3, 23], __th_5)
    };
    let a3 = {
        let __th_1 = xa_a64ae_sha512_drounds(a2, 0);
        let __th_2 = cons(vec![sym("v-add"), sym("d2"), 20, 20, 0], __th_1);
        let __th_3 = cons(vec![sym("v-add"), sym("d2"), 21, 21, 1], __th_2);
        let __th_4 = cons(vec![sym("v-add"), sym("d2"), 22, 22, 2], __th_3);
        let __th_5 = cons(vec![sym("v-add"), sym("d2"), 23, 23, 3], __th_4);
        let __th_6 = cons(vec![sym("sub-i"), 2, 2, 1], __th_5);
        let __th_7 = cons(vec![sym("cbnz"), 2, ".La_sha512_blk"], __th_6);
        let __th_8 = cons(vec![sym("str-q"), 20, 0, 0], __th_7);
        let __th_9 = cons(vec![sym("str-q"), 21, 0, 16], __th_8);
        let __th_10 = cons(vec![sym("str-q"), 22, 0, 32], __th_9);
        cons(vec![sym("str-q"), 23, 0, 48], __th_10)
    };
    reverse(
        {
            let __th_1 = xa_a64ae_zero_vregs(a3, vec![0, 1, 2, 3, 4, 5, 6, 7, 16, 20, 21, 22, 23, 24, 25, 26, 27, 28, 29, 30, 31]);
            let __th_2 = cons(vec![sym("movz"), 0, 1, 0], __th_1);
            let __th_3 = cons(vec![sym("str-x"), 31, 28, 224], __th_2);
            cons(vec![sym("ret")], __th_3)
        }
    )
}

/// Emit `rt_sha512_hw_probe(x0) -> flags` at label `lbl`: 1 = portable, 3 = SHA512H usable. Walks the saved envp (an
/// exact `ALIEN_NO_HW_SHA=1` forces 1) and then the auxv after it for AT_HWCAP (16) bit 21 (SHA512).
// local
fn xa_a64ae_sha_probe_ir(lbl: Val) -> Val {
    let a0 = xa_a64ae_stack_str(cons(vec![sym("sub-i"), 31, 31, 32], vec![vec![sym("lbl"), lbl]]), "ALIEN_NO_HW_SHA=1", 0);
    reverse(
        {
            let __th_1 = a0;
            let __th_2 = cons(vec![sym("adr-lbl"), 9, "rt_cli_envp"], __th_1);
            let __th_3 = cons(vec![sym("ldr-x"), 9, 9, 0], __th_2);
            let __th_4 = cons(vec![sym("movz"), 0, 1, 0], __th_3);
            let __th_5 = cons(vec![sym("cbz"), 9, ".La_shap_ret"], __th_4);
            let __th_6 = cons(vec![sym("lbl"), ".La_shap_env"], __th_5);
            let __th_7 = cons(vec![sym("ldr-x"), 10, 9, 0], __th_6);
            let __th_8 = cons(vec![sym("add-i"), 9, 9, 8], __th_7);
            let __th_9 = cons(vec![sym("cbz"), 10, ".La_shap_aux"], __th_8);
            let __th_10 = cons(vec![sym("add-i"), 11, 31, 0], __th_9);
            let __th_11 = cons(vec![sym("lbl"), ".La_shap_cmp"], __th_10);
            let __th_12 = cons(vec![sym("ldr-b"), 12, 10, 0], __th_11);
            let __th_13 = cons(vec![sym("ldr-b"), 13, 11, 0], __th_12);
            let __th_14 = cons(vec![sym("cmp-r"), 12, 13], __th_13);
            let __th_15 = cons(vec![sym("bcond"), "ne", ".La_shap_env"], __th_14);
            let __th_16 = cons(vec![sym("cbz"), 13, ".La_shap_ret"], __th_15);
            let __th_17 = cons(vec![sym("add-i"), 10, 10, 1], __th_16);
            let __th_18 = cons(vec![sym("add-i"), 11, 11, 1], __th_17);
            let __th_19 = cons(vec![sym("b"), ".La_shap_cmp"], __th_18);
            let __th_20 = cons(vec![sym("lbl"), ".La_shap_aux"], __th_19);
            let __th_21 = cons(vec![sym("ldr-x"), 10, 9, 0], __th_20);
            let __th_22 = cons(vec![sym("ldr-x"), 11, 9, 8], __th_21);
            let __th_23 = cons(vec![sym("add-i"), 9, 9, 16], __th_22);
            let __th_24 = cons(vec![sym("cbz"), 10, ".La_shap_ret"], __th_23);
            let __th_25 = cons(vec![sym("cmp-i"), 10, 16], __th_24);
            let __th_26 = cons(vec![sym("bcond"), "ne", ".La_shap_aux"], __th_25);
            let __th_27 = cons(vec![sym("tbz"), 11, 21, ".La_shap_ret"], __th_26);
            let __th_28 = cons(vec![sym("movz"), 0, 3, 0], __th_27);
            let __th_29 = cons(vec![sym("lbl"), ".La_shap_ret"], __th_28);
            let __th_30 = cons(vec![sym("add-i"), 31, 31, 32], __th_29);
            let __th_31 = cons(vec![sym("str-x"), 31, 28, 224], __th_30);
            cons(vec![sym("ret")], __th_31)
        }
    )
}

/// Hand-written AArch64 IR for the `a64-aead-hw` runtime stub `fname`, labelled `lbl`; raises for unknown names.
pub fn xa_a64_aead_leaf_ir(fname: Val, lbl: Val) -> Val {
    if (fname == "rt_aead_hw_probe") {
        xa_a64ae_probe_ir(lbl)
    } else if (fname == "rt_aead_aes128_ecb_hw") {
        xa_a64ae_ecb_ir(lbl)
    } else if (fname == "rt_aead_aes128_gcm_hw") {
        xa_a64ae_gcm_ir(lbl, 10, ".La_g128")
    } else if (fname == "rt_aead_aes256_gcm_hw") {
        xa_a64ae_gcm_ir(lbl, 14, ".La_g256")
    } else if (fname == "rt_aead_chacha20_avx2") {
        xa_a64cc_ir(lbl)
    } else if (fname == "rt_sha512_hw_probe") {
        xa_a64ae_sha_probe_ir(lbl)
    } else if (fname == "rt_sha512_blocks_hw") {
        xa_a64ae_sha512_ir(lbl)
    } else {
        panic!("{}", concat("xa-a64-aead-leaf-ir: unknown AEAD leaf ", fname));
    }
}

