// [Alien pure view (rust) | 31 fns, 0 structs | 0 effectful]
// Alien semantics helpers used below
// al_truthy(v): false only for nil (0, "", empty vec are true); al_or(a, f): first non-nil
// al_eq(a, b): identity (numbers by value); al_equal: structural; al_at(v, i): string -> byte, i < 0 counts from the end
// al_vec_ref(v, i): negative i counts from the end, out of range is an error
// al_map_get_or(m, k, d): lookup preserving nil; al_map_fold(fn, init, m): unordered entry fold; al_vec_get_or(v, i, d): safe indexed get; al_list_head_or(xs, d): head or default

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

/// Copy `cnt` (1..15) bytes from `[src]` into the zeroed `[sp + 240]` block and load it into v0 (advances `src`,
/// consumes `cnt`, uses x16 and x17).
// local
fn xa_a64ae_partial(acc: Val, lbl: Val, src: Val, cnt: Val) -> Val {
    let __th_1 = acc;
    let __th_2 = cons(vec![sym("str-x"), 31, 31, 240], __th_1);
    let __th_3 = cons(vec![sym("str-x"), 31, 31, 248], __th_2);
    let __th_4 = cons(vec![sym("add-i"), 16, 31, 240], __th_3);
    let __th_5 = cons(vec![sym("lbl"), lbl], __th_4);
    let __th_6 = cons(vec![sym("ldr-b"), 17, src, 0], __th_5);
    let __th_7 = cons(vec![sym("str-b"), 17, 16, 0], __th_6);
    let __th_8 = cons(vec![sym("add-i"), src, src, 1], __th_7);
    let __th_9 = cons(vec![sym("add-i"), 16, 16, 1], __th_8);
    let __th_10 = cons(vec![sym("sub-i"), cnt, cnt, 1], __th_9);
    let __th_11 = cons(vec![sym("cbnz"), cnt, lbl], __th_10);
    cons(vec![sym("ldr-q"), 0, 31, 240], __th_11)
}

/// GHASH `len` bytes at `[ptr]` (4-block aggregated, then 1-block, then zero-padded partial) into X; label prefix
/// `p` must be unique per call site (advances `ptr`, consumes `len`).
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

/// Emit the 1..15 byte CTR tail: keystream at `[sp + 240]`, ciphertext copy zero-padded at `[sp + 272]` for seal.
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
        let __th_5 = cons(vec![sym("add-i"), 16, 31, 240], __th_4);
        let __th_6 = cons(vec![sym("add-i"), 17, 31, 272], __th_5);
        let __th_7 = cons(vec![sym("lbl"), concat(p, "_rlp")], __th_6);
        let __th_8 = cons(vec![sym("ldr-b"), 13, 10, 0], __th_7);
        let __th_9 = cons(vec![sym("ldr-b"), 14, 16, 0], __th_8);
        let __th_10 = cons(vec![sym("eor-r"), 13, 13, 14], __th_9);
        let __th_11 = cons(vec![sym("str-b"), 13, 12, 0], __th_10);
        let __th_12 = cons(vec![sym("str-b"), 13, 17, 0], __th_11);
        let __th_13 = cons(vec![sym("add-i"), 10, 10, 1], __th_12);
        let __th_14 = cons(vec![sym("add-i"), 12, 12, 1], __th_13);
        let __th_15 = cons(vec![sym("add-i"), 16, 16, 1], __th_14);
        let __th_16 = cons(vec![sym("add-i"), 17, 17, 1], __th_15);
        let __th_17 = cons(vec![sym("sub-i"), 11, 11, 1], __th_16);
        let __th_18 = cons(vec![sym("cbnz"), 11, concat(p, "_rlp")], __th_17);
        let __th_19 = cons(vec![sym("cbnz"), 9, concat(p, "_ok")], __th_18);
        cons(vec![sym("ldr-q"), 0, 31, 272], __th_19)
    };
    let __th_1 = xa_a64ae_hash1(a0);
    let __th_2 = cons(vec![sym("lbl"), concat(p, "_pdone")], __th_1);
    cons(vec![sym("cbnz"), 9, concat(p, "_ok")], __th_2)
}

/// Emit the length block, tag computation, seal store / open constant-time compare, and the common epilogue.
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
    let __th_23 = cons(vec![sym("add-i"), 31, 31, 352], __th_22);
    let __th_24 = cons(vec![sym("str-x"), 31, 28, 224], __th_23);
    cons(vec![sym("ret")], __th_24)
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

/// Emit `rt_aead_aes128_ecb_hw(x0 = ctx {key, in, out}) -> 0` at label `lbl` (uses v0, v6, v7, v16..v26 only).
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
            let __th_4 = cons(vec![sym("add-i"), 31, 31, 176], __th_3);
            let __th_5 = cons(vec![sym("movz"), 0, 0, 0], __th_4);
            let __th_6 = cons(vec![sym("str-x"), 31, 28, 224], __th_5);
            cons(vec![sym("ret")], __th_6)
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

/// Emit `rt_aead_hw_probe(x0) -> flags` at label `lbl`: 1 = portable, 3 = AESE + PMULL usable. Walks the saved
/// envp (an exact `ALIEN_NO_HW_AEAD=1` forces 1) and then the auxv after it for AT_HWCAP (16) bits 3 (AES) and
/// 4 (PMULL). A zero `rt_cli_envp` (C-main embeddings) reports the portable path.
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
            let __th_9 = cons(vec![sym("cbz"), 10, ".La_aeadp_aux"], __th_8);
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
            let __th_20 = cons(vec![sym("lbl"), ".La_aeadp_aux"], __th_19);
            let __th_21 = cons(vec![sym("ldr-x"), 10, 9, 0], __th_20);
            let __th_22 = cons(vec![sym("ldr-x"), 11, 9, 8], __th_21);
            let __th_23 = cons(vec![sym("add-i"), 9, 9, 16], __th_22);
            let __th_24 = cons(vec![sym("cbz"), 10, ".La_aeadp_ret"], __th_23);
            let __th_25 = cons(vec![sym("cmp-i"), 10, 16], __th_24);
            let __th_26 = cons(vec![sym("bcond"), "ne", ".La_aeadp_aux"], __th_25);
            let __th_27 = cons(vec![sym("tbz"), 11, 3, ".La_aeadp_ret"], __th_26);
            let __th_28 = cons(vec![sym("tbz"), 11, 4, ".La_aeadp_ret"], __th_27);
            let __th_29 = cons(vec![sym("movz"), 0, 3, 0], __th_28);
            let __th_30 = cons(vec![sym("lbl"), ".La_aeadp_ret"], __th_29);
            let __th_31 = cons(vec![sym("add-i"), 31, 31, 32], __th_30);
            let __th_32 = cons(vec![sym("str-x"), 31, 28, 224], __th_31);
            cons(vec![sym("ret")], __th_32)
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
    } else {
        panic!("{}", concat("xa-a64-aead-leaf-ir: unknown AEAD leaf ", fname));
    }
}

