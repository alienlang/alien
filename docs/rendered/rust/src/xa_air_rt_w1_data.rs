// [Alien pure view (rust) | 87 fns, 0 structs | 0 effectful]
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
fn al_vec_ref<T: Clone>(v: impl AsRef<[T]>, i: i64) -> T { let s = v.as_ref(); let k = if i < 0 { (s.len() as i64) + i } else { i }; s[k as usize].clone() }
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

/// Look up `key` in parallel lists `keys`/`vals`, returning `(t . val)` or `nil`.
// local
fn xa_air_rt_tmpl_lookup(key: Val, keys: Val, vals: Val) -> Val {
    if (keys.is_none() || vals.is_none()) {
        None
    } else if al_eq(head(keys), key) {
        cons(true, head(vals))
    } else {
        xa_air_rt_tmpl_lookup(key, tail(keys), tail(vals))
    }
}

/// Prepend reversed elements of `xs` onto `acc`.
// local
fn xa_air_rt_tmpl_rev_push(xs: Val, acc: Val) -> Val {
    if xs.is_none() {
        acc
    } else {
        xa_air_rt_tmpl_rev_push(tail(xs), cons(head(xs), acc))
    }
}

/// Explicit-stack tail-recursive walker for `xa-air-rt-tmpl-subst`.
/// `mode == 0`: walk list spine `xs`, accumulating reversed results in `acc`.
/// `mode == 1`: resume parent frame on `stk` with completed child value `xs`.
// local
fn xa_air_rt_tmpl_subst_loop(mode: Val, xs: Val, keys: Val, vals: Val, acc: Val, stk: Val) -> Val {
    if al_eq(mode, 1) {
        if stk.is_none() {
            xs
        } else {
            let fr = head(stk);
            xa_air_rt_tmpl_subst_loop(0, head(fr), keys, vals, cons(xs, tail(fr)), tail(stk))
        }
    } else {
        if xs.is_none() {
            xa_air_rt_tmpl_subst_loop(1, reverse(acc), keys, vals, None, stk)
        } else if (!pairp(xs)) {
            let hit = (if symbolp(xs) { xa_air_rt_tmpl_lookup(xs, keys, vals) } else { None });
            let tail_2 = (if hit.is_none() { xs } else { tail(hit) });
            xa_air_rt_tmpl_subst_loop(1, xa_air_rt_tmpl_rev_push(acc, tail_2), keys, vals, None, stk)
        } else {
            let h = head(xs);
            let tl = tail(xs);
            if (pairp(h) && al_eq(head(h), sym("$@")) && pairp(tail(h)) && tail(tail(h)).is_none()) {
                let hit = xa_air_rt_tmpl_lookup(head(tail(h)), keys, vals);
                if hit.is_none() {
                    xa_air_rt_tmpl_subst_loop(0, tl, keys, vals, cons(h, acc), stk)
                } else {
                    xa_air_rt_tmpl_subst_loop(0, tl, keys, vals, xa_air_rt_tmpl_rev_push(tail(hit), acc), stk)
                }
            } else if pairp(h) {
                xa_air_rt_tmpl_subst_loop(0, h, keys, vals, None, cons(cons(tl, acc), stk))
            } else if symbolp(h) {
                let hit = xa_air_rt_tmpl_lookup(h, keys, vals);
                xa_air_rt_tmpl_subst_loop(0, tl, keys, vals, cons((if hit.is_none() { h } else { tail(hit) }), acc), stk)
            } else {
                xa_air_rt_tmpl_subst_loop(0, tl, keys, vals, cons(h, acc), stk)
            }
        }
    }
}

/// Instantiate static quoted S-expression template `tmpl` by replacing symbols in `keys` with corresponding
/// values in `vals` and splicing lists at `($@ key)` markers.
pub fn xa_air_rt_tmpl_subst(tmpl: Val, keys: Val, vals: Val) -> Val {
    if pairp(tmpl) {
        xa_air_rt_tmpl_subst_loop(0, tmpl, keys, vals, None, None)
    } else if symbolp(tmpl) {
        let hit = xa_air_rt_tmpl_lookup(tmpl, keys, vals);
        if hit.is_none() {
            tmpl
        } else {
            tail(hit)
        }
    } else {
        tmpl
    }
}

/// Direct 1-hole template substitution avoiding `(list ...)` allocation at the call site.
pub fn xa_air_rt_tmpl_s1(tmpl: Val, k0: Val, v0: Val) -> Val {
    xa_air_rt_tmpl_subst(tmpl, cons(k0, None), cons(v0, None))
}

/// Direct 2-hole template substitution avoiding `(list ...)` allocation at the call site.
pub fn xa_air_rt_tmpl_s2(tmpl: Val, keys: Val, v0: Val, v1: Val) -> Val {
    xa_air_rt_tmpl_subst(tmpl, keys, vec![v0, v1])
}

/// Direct 3-hole template substitution avoiding `(list ...)` allocation at the call site.
pub fn xa_air_rt_tmpl_s3(tmpl: Val, keys: Val, v0: Val, v1: Val, v2: Val) -> Val {
    xa_air_rt_tmpl_subst(tmpl, keys, vec![v0, v1, v2])
}

/// Direct 4-hole template substitution avoiding `(list ...)` allocation at the call site.
pub fn xa_air_rt_tmpl_s4(tmpl: Val, keys: Val, v0: Val, v1: Val, v2: Val, v3: Val) -> Val {
    xa_air_rt_tmpl_subst(tmpl, keys, vec![v0, v1, v2, v3])
}

/// Builds the raw byte table of 256 pre-allocated 1-byte Alien string heap objects (255..0)
/// so rt_d_byte_strs serves zero-allocation single-byte strings for byte and slice indexing.
pub fn xa_air_rt_w1d_byte_strs_rev(b: Val, acc: Val) -> Val {
    if (b < 0) {
        acc
    } else {
        xa_air_rt_w1d_byte_strs_rev((b - 1), cons(
            16,
            cons(
                24,
                xa_air_rt_w1d_rep_rev(0, 6, cons(1, xa_air_rt_w1d_rep_rev(0, 7, cons(b, xa_air_rt_w1d_rep_rev(0, 7, acc)))))
            )
        ))
    }
}

/// Tail-recursively encodes 32-bit unsigned integers into reversed little-endian bytes for static tables.
pub fn xa_air_rt_w1d_u32s_to_le_rev(xs: Val, acc: Val) -> Val {
    if xs.is_none() {
        acc
    } else {
        let w = head(xs);
        let b0 = (w & 255);
        let b1 = ((w >> 8) & 255);
        let b2 = ((w >> 16) & 255);
        let b3 = ((w >> 24) & 255);
        xa_air_rt_w1d_u32s_to_le_rev(tail(xs), cons(b3, cons(b2, cons(b1, cons(b0, acc)))))
    }
}

/// Serializes a list of 32-bit unsigned constants (SHA-256 H0 and K) to little-endian raw data bytes.
pub fn xa_air_rt_w1d_u32s_to_le(xs: Val) -> Val {
    reverse(xa_air_rt_w1d_u32s_to_le_rev(xs, None))
}

/// Single bit-loop computing one entry of the Castagnoli CRC32C (0x82F63B78) lookup table.
// local
fn xa_air_rt_w1d_crc32c_bits(c: Val, k: Val) -> Val {
    if (k <= 0) {
        c
    } else {
        xa_air_rt_w1d_crc32c_bits((if ((c & 1) == 1) { ((c >> 1) ^ 2197175160) } else { (c >> 1) }), al_wrap((k - 1)))
    }
}

/// Builds the base 256-entry Castagnoli CRC32C table T0 in a fresh mutable i64-vec.
// local
fn xa_air_rt_w1d_crc32c_t0(i: Val, v: Val) -> Val {
    if (i >= 256) {
        v
    } else {
        xa_air_rt_w1d_crc32c_t0(al_wrap((i + 1)), i64_vec_set(v, i, xa_air_rt_w1d_crc32c_bits(i, 8)))
    }
}

/// Derives slicing-by-8 table T_k from T0 and T_{k-1}.
// local
fn xa_air_rt_w1d_crc32c_next(t0: Val, prev: Val, i: Val, out: Val) -> Val {
    if (i >= 256) {
        out
    } else {
        let p = al_vec_ref(prev, i);
        let nx = (al_vec_ref(t0, (p & 255)) ^ (p >> 8));
        xa_air_rt_w1d_crc32c_next(t0, prev, al_wrap((i + 1)), i64_vec_set(out, i, nx))
    }
}

/// Appends 256 u32 entries of one CRC32C table in little-endian order onto reversed byte list acc.
// local
fn xa_air_rt_w1d_crc32c_ser(tbl: Val, i: Val, acc: Val) -> Val {
    if (i >= 256) {
        acc
    } else {
        let w = al_vec_ref(tbl, i);
        let b0 = (w & 255);
        let b1 = ((w >> 8) & 255);
        let b2 = ((w >> 16) & 255);
        let b3 = ((w >> 24) & 255);
        xa_air_rt_w1d_crc32c_ser(tbl, al_wrap((i + 1)), cons(b3, cons(b2, cons(b1, cons(b0, acc)))))
    }
}

/// Builds all 8 slicing-by-8 Castagnoli CRC32C tables (T0..T7, 8192 bytes) for static .rodata.
// local
fn xa_air_rt_w1d_crc32c_s8_loop(t0: Val, cur: Val, k: Val, acc: Val) -> Val {
    let acc1 = xa_air_rt_w1d_crc32c_ser(cur, 0, acc);
    if (k >= 7) {
        reverse(acc1)
    } else {
        let nxt = xa_air_rt_w1d_crc32c_next(t0, cur, 0, vec![0; (256) as usize]);
        xa_air_rt_w1d_crc32c_s8_loop(t0, nxt, al_wrap((k + 1)), acc1)
    }
}

/// Returns the 8192-byte little-endian slicing-by-8 Castagnoli CRC32C table (T0..T7).
pub fn xa_air_rt_w1d_crc32c_s8_bytes() -> Val {
    let t0 = xa_air_rt_w1d_crc32c_t0(0, vec![0; (256) as usize]);
    xa_air_rt_w1d_crc32c_s8_loop(t0, t0, 0, None)
}

/// Builds one 8-byte row of rt_d_mask8_idx for 8-bit mask m: set bit positions 0..7 packed first, padded with 0.
// local
fn xa_air_rt_w1d_mask8_row(m: Val, bit: Val, cnt: Val, acc: Val) -> Val {
    if (bit >= 8) {
        xa_air_rt_w1d_mask8_pad(cnt, acc)
    } else if (!(((m >> (bit & 63)) & 1) == 0)) {
        xa_air_rt_w1d_mask8_row(m, al_wrap((bit + 1)), al_wrap((cnt + 1)), cons(bit, acc))
    } else {
        xa_air_rt_w1d_mask8_row(m, al_wrap((bit + 1)), cnt, acc)
    }
}

/// Pads a reversed mask8 row to 8 bytes with trailing 0s.
// local
fn xa_air_rt_w1d_mask8_pad(cnt: Val, acc: Val) -> Val {
    if (cnt >= 8) {
        acc
    } else {
        xa_air_rt_w1d_mask8_pad(al_wrap((cnt + 1)), cons(0, acc))
    }
}

/// Builds the 2048-byte static LUT rt_d_mask8_idx (256 x 8 bytes) for branchless AVX2 mask unpacking.
// local
fn xa_air_rt_w1d_mask8_bytes_loop(m: Val, acc: Val) -> Val {
    if (m >= 256) {
        reverse(acc)
    } else {
        xa_air_rt_w1d_mask8_bytes_loop(al_wrap((m + 1)), xa_air_rt_w1d_mask8_row(m, 0, 0, acc))
    }
}

/// Returns the 2048-byte static LUT rt_d_mask8_idx mapping each 8-bit mask to 8 packed lane indices.
pub fn xa_air_rt_w1d_mask8_bytes() -> Val {
    xa_air_rt_w1d_mask8_bytes_loop(0, None)
}

/// Tail-recursively zero-extends 32-bit constants to 64-bit little-endian bytes in reverse order.
pub fn xa_air_rt_w1d_u32s_to_u64_le_rev(xs: Val, acc: Val) -> Val {
    if xs.is_none() {
        acc
    } else {
        let w = head(xs);
        let b0 = (w & 255);
        let b1 = ((w >> 8) & 255);
        let b2 = ((w >> 16) & 255);
        let b3 = ((w >> 24) & 255);
        xa_air_rt_w1d_u32s_to_u64_le_rev(tail(xs), cons(0, cons(0, cons(0, cons(0, cons(b3, cons(b2, cons(b1, cons(b0, acc)))))))))
    }
}

/// Zero-extends SHA-256 round constants to 64-bit little-endian slots for unextended i64 loads.
pub fn xa_air_rt_w1d_u32s_to_u64_le(xs: Val) -> Val {
    reverse(xa_air_rt_w1d_u32s_to_u64_le_rev(xs, None))
}

/// Generates one unrolled Alien-S v2 SHA-256 compression round, reading bswapped input pairs
/// for rounds 0..15 or expanding the message schedule W[t] on the fly for rounds 16..63.
pub fn xa_air_rt_w1d_sha_round_form(idx: Val, is_sched: Val, stvars: Val) -> Val {
    let va = nth(0, stvars);
    let vb = nth(1, stvars);
    let vc = nth(2, stvars);
    let vd = nth(3, stvars);
    let ve = nth(4, stvars);
    let vf = nth(5, stvars);
    let vg = nth(6, stvars);
    let vh = nth(7, stvars);
    let koff = (idx * 8);
    let wbind = if al_truthy(&(is_sched)) {
        {
            let m15 = (-60 + (idx * 4));
            let m2 = (-8 + (idx * 4));
            let m16 = (-64 + (idx * 4));
            let m7 = (-28 + (idx * 4));
            xa_air_rt_tmpl_subst(vec![
                vec![
                    sym("x15"),
                    sym("i64"),
                    vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), sym("wp"), sym("$x0")]]
                ],
                vec![
                    sym("x2"),
                    sym("i64"),
                    vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), sym("wp"), sym("$x1")]]
                ],
                vec![
                    sym("w0"),
                    sym("i64"),
                    vec![
                        sym("+"),
                        vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), sym("wp"), sym("$x2")]],
                        vec![
                            sym("xor"),
                            vec![sym("rotr32"), sym("x15"), 7],
                            vec![sym("rotr32"), sym("x15"), 18],
                            vec![sym("shr"), sym("x15"), 3]
                        ],
                        vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), sym("wp"), sym("$x3")]],
                        vec![
                            sym("xor"),
                            vec![sym("rotr32"), sym("x2"), 17],
                            vec![sym("rotr32"), sym("x2"), 19],
                            vec![sym("shr"), sym("x2"), 10]
                        ]
                    ]
                ],
                vec![
                    sym("t1"),
                    sym("i64"),
                    vec![
                        sym("+"),
                        sym("$x4"),
                        vec![
                            sym("xor"),
                            vec![sym("rotr32"), sym("$x5"), 6],
                            vec![sym("rotr32"), sym("$x5"), 11],
                            vec![sym("rotr32"), sym("$x5"), 25]
                        ]
                    ]
                ]
            ], vec![sym("$x0"), sym("$x1"), sym("$x2"), sym("$x3"), sym("$x4"), sym("$x5")], vec![m15, m2, m16, m7, vh, ve])
        }
    } else {
        {
            let wexpr = (if (idx == 0) { vec![sym("shr"), sym("q01"), 32] } else { (if (idx == 1) { sym("q01") } else { (if (idx == 2) { vec![sym("shr"), sym("q23"), 32] } else { sym("q23") }) }) });
            xa_air_rt_tmpl_s3(vec![
                vec![sym("w0"), sym("i64"), sym("$x0")],
                vec![
                    sym("t1"),
                    sym("i64"),
                    vec![
                        sym("+"),
                        sym("$x1"),
                        vec![
                            sym("xor"),
                            vec![sym("rotr32"), sym("$x2"), 6],
                            vec![sym("rotr32"), sym("$x2"), 11],
                            vec![sym("rotr32"), sym("$x2"), 25]
                        ]
                    ]
                ]
            ], vec![sym("$x0"), sym("$x1"), sym("$x2")], wexpr, vh, ve)
        }
    };
    xa_air_rt_tmpl_subst(vec![
        sym("let*"),
        sym("$x0"),
        vec![sym("store"), sym("i32"), sym("wp"), sym("$x1"), vec![sym("trunc"), sym("i32"), sym("w0")]],
        vec![
            sym("set!"),
            sym("t1"),
            vec![
                sym("+"),
                sym("t1"),
                vec![sym("xor"), sym("$x2"), vec![sym("and"), sym("$x3"), vec![sym("xor"), sym("$x4"), sym("$x2")]]]
            ]
        ],
        vec![
            sym("set!"),
            sym("t1"),
            vec![sym("+"), sym("t1"), vec![sym("load"), sym("i64"), sym("kptr"), sym("$x5")], sym("w0")]
        ],
        vec![sym("set!"), sym("$x6"), vec![sym("+"), sym("$x6"), sym("t1")]],
        vec![
            sym("set!"),
            sym("t1"),
            vec![
                sym("+"),
                sym("t1"),
                vec![
                    sym("xor"),
                    vec![sym("rotr32"), sym("$x7"), 2],
                    vec![sym("rotr32"), sym("$x7"), 13],
                    vec![sym("rotr32"), sym("$x7"), 22]
                ]
            ]
        ],
        vec![
            sym("set!"),
            sym("$x8"),
            vec![
                sym("+"),
                sym("t1"),
                vec![
                    sym("or"),
                    vec![sym("and"), sym("$x7"), sym("$x9")],
                    vec![sym("and"), sym("$x10"), vec![sym("or"), sym("$x7"), sym("$x9")]]
                ]
            ]
        ]
    ], vec![
        sym("$x0"),
        sym("$x1"),
        sym("$x2"),
        sym("$x3"),
        sym("$x4"),
        sym("$x5"),
        sym("$x6"),
        sym("$x7"),
        sym("$x8"),
        sym("$x9"),
        sym("$x10")
    ], vec![wbind, (idx * 4), vg, ve, vf, koff, vd, va, vh, vb, vc])
}

/// Emits consecutive unrolled SHA-256 round forms while rotating the 8 state variable names each step.
pub fn xa_air_rt_w1d_sha_rounds_loop(idx: Val, n: Val, is_sched: Val, stvars: Val, acc: Val) -> Val {
    if (idx >= n) {
        reverse(acc)
    } else {
        let frm = xa_air_rt_w1d_sha_round_form(idx, is_sched, stvars);
        let nst = vec![
            nth(7, stvars),
            nth(0, stvars),
            nth(1, stvars),
            nth(2, stvars),
            nth(3, stvars),
            nth(4, stvars),
            nth(5, stvars),
            nth(6, stvars)
        ];
        xa_air_rt_w1d_sha_rounds_loop((idx + 1), n, is_sched, nst, cons(frm, acc))
    }
}

/// Constructs the noguard multi-block rt_w1d_sha256_blocks_scalar(st, blk, nblks) routine with 8x-unrolled
/// 64-round compression over a stack-allocated 264-byte message schedule scratch buffer wiped once on exit.
pub fn xa_air_rt_w1d_sha256_block_routine() -> Val {
    let stvars = vec![sym("a"), sym("b"), sym("c"), sym("d"), sym("e"), sym("f"), sym("g"), sym("h")];
    let stvars4 = vec![sym("e"), sym("f"), sym("g"), sym("h"), sym("a"), sym("b"), sym("c"), sym("d")];
    let r0_3 = xa_air_rt_w1d_sha_rounds_loop(0, 4, None, stvars, None);
    let r4_7 = xa_air_rt_w1d_sha_rounds_loop(0, 4, None, stvars4, None);
    let r_sched8 = xa_air_rt_w1d_sha_rounds_loop(0, 8, true, stvars, None);
    xa_air_rt_tmpl_s3(vec![sym("routine"), "rt_w1d_sha256_blocks_scalar", vec![vec![sym("st"), sym("ptr")], vec![sym("blk"), sym("i64")], vec![sym("nblks"), sym("i64")]], sym("->"), None, vec![sym("attrs"), sym("noguard"), sym("no-tc")], vec![sym("if"), vec![sym("<="), sym("nblks"), 0], vec![sym("ret")]], vec![
        sym("let"),
        vec![
            vec![sym("wbuf"), sym("ptr"), vec![sym("alloca"), 256]],
            vec![sym("stslot"), sym("ptr"), vec![sym("alloca"), 8]],
            vec![sym("bp"), sym("ptr"), vec![sym("i64->ptr"), sym("blk")]],
            vec![sym("nrem"), sym("i64"), sym("nblks")]
        ],
        vec![sym("store"), sym("i64"), sym("stslot"), 0, vec![sym("ptr->i64"), sym("st")]],
        vec![
            sym("while"),
            vec![sym(">"), sym("nrem"), 0],
            vec![
                sym("let*"),
                vec![
                    vec![
                        sym("stp0"),
                        sym("ptr"),
                        vec![sym("i64->ptr"), vec![sym("load"), sym("i64"), sym("stslot"), 0]]
                    ],
                    vec![
                        sym("kptr"),
                        sym("ptr"),
                        vec![sym("i64->ptr"), vec![sym("val->i64"), vec![sym("data"), "rt_d_sha_k64"]]]
                    ],
                    vec![sym("wp"), sym("ptr"), sym("wbuf")],
                    vec![
                        sym("a"),
                        sym("i64"),
                        vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), sym("stp0"), 0]]
                    ],
                    vec![
                        sym("b"),
                        sym("i64"),
                        vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), sym("stp0"), 4]]
                    ],
                    vec![
                        sym("c"),
                        sym("i64"),
                        vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), sym("stp0"), 8]]
                    ],
                    vec![
                        sym("d"),
                        sym("i64"),
                        vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), sym("stp0"), 12]]
                    ],
                    vec![
                        sym("e"),
                        sym("i64"),
                        vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), sym("stp0"), 16]]
                    ],
                    vec![
                        sym("f"),
                        sym("i64"),
                        vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), sym("stp0"), 20]]
                    ],
                    vec![
                        sym("g"),
                        sym("i64"),
                        vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), sym("stp0"), 24]]
                    ],
                    vec![
                        sym("h"),
                        sym("i64"),
                        vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), sym("stp0"), 28]]
                    ],
                    vec![sym("woff"), sym("i64"), 0]
                ],
                vec![
                    sym("progn"),
                    vec![
                        sym("while"),
                        vec![sym("<"), sym("woff"), 64],
                        vec![
                            sym("progn"),
                            vec![sym("set!"), sym("wp"), vec![sym("ptr+"), sym("wbuf"), sym("woff")]],
                            cons(sym("let"), sym("$x0")),
                            vec![sym("set!"), sym("wp"), vec![sym("ptr+"), sym("wbuf"), vec![sym("+"), sym("woff"), 16]]],
                            vec![sym("set!"), sym("kptr"), vec![sym("ptr+"), sym("kptr"), 32]],
                            cons(sym("let"), sym("$x1")),
                            vec![sym("set!"), sym("bp"), vec![sym("ptr+"), sym("bp"), 32]],
                            vec![sym("set!"), sym("kptr"), vec![sym("ptr+"), sym("kptr"), 32]],
                            vec![sym("set!"), sym("woff"), vec![sym("+"), sym("woff"), 32]]
                        ]
                    ],
                    vec![sym("set!"), sym("woff"), 64],
                    vec![
                        sym("while"),
                        vec![sym("<"), sym("woff"), 256],
                        vec![
                            sym("progn"),
                            vec![sym("set!"), sym("wp"), vec![sym("ptr+"), sym("wbuf"), sym("woff")]],
                            vec![sym("$@"), sym("$x2")],
                            vec![sym("set!"), sym("kptr"), vec![sym("ptr+"), sym("kptr"), 64]],
                            vec![sym("set!"), sym("woff"), vec![sym("+"), sym("woff"), 32]]
                        ]
                    ],
                    vec![
                        sym("let"),
                        vec![vec![sym("stp"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("load"), sym("i64"), sym("stslot"), 0]]]],
                        vec![
                            sym("store"),
                            sym("i32"),
                            sym("stp"),
                            0,
                            vec![
                                sym("trunc"),
                                sym("i32"),
                                vec![
                                    sym("+"),
                                    vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), sym("stp"), 0]],
                                    sym("a")
                                ]
                            ]
                        ],
                        vec![
                            sym("store"),
                            sym("i32"),
                            sym("stp"),
                            4,
                            vec![
                                sym("trunc"),
                                sym("i32"),
                                vec![
                                    sym("+"),
                                    vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), sym("stp"), 4]],
                                    sym("b")
                                ]
                            ]
                        ],
                        vec![
                            sym("store"),
                            sym("i32"),
                            sym("stp"),
                            8,
                            vec![
                                sym("trunc"),
                                sym("i32"),
                                vec![
                                    sym("+"),
                                    vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), sym("stp"), 8]],
                                    sym("c")
                                ]
                            ]
                        ],
                        vec![
                            sym("store"),
                            sym("i32"),
                            sym("stp"),
                            12,
                            vec![
                                sym("trunc"),
                                sym("i32"),
                                vec![
                                    sym("+"),
                                    vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), sym("stp"), 12]],
                                    sym("d")
                                ]
                            ]
                        ],
                        vec![
                            sym("store"),
                            sym("i32"),
                            sym("stp"),
                            16,
                            vec![
                                sym("trunc"),
                                sym("i32"),
                                vec![
                                    sym("+"),
                                    vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), sym("stp"), 16]],
                                    sym("e")
                                ]
                            ]
                        ],
                        vec![
                            sym("store"),
                            sym("i32"),
                            sym("stp"),
                            20,
                            vec![
                                sym("trunc"),
                                sym("i32"),
                                vec![
                                    sym("+"),
                                    vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), sym("stp"), 20]],
                                    sym("f")
                                ]
                            ]
                        ],
                        vec![
                            sym("store"),
                            sym("i32"),
                            sym("stp"),
                            24,
                            vec![
                                sym("trunc"),
                                sym("i32"),
                                vec![
                                    sym("+"),
                                    vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), sym("stp"), 24]],
                                    sym("g")
                                ]
                            ]
                        ],
                        vec![
                            sym("store"),
                            sym("i32"),
                            sym("stp"),
                            28,
                            vec![
                                sym("trunc"),
                                sym("i32"),
                                vec![
                                    sym("+"),
                                    vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), sym("stp"), 28]],
                                    sym("h")
                                ]
                            ]
                        ]
                    ],
                    vec![sym("set!"), sym("nrem"), vec![sym("-"), sym("nrem"), 1]]
                ]
            ]
        ],
        vec![
            sym("let"),
            vec![
                vec![sym("wbase"), sym("i64"), vec![sym("ptr->i64"), sym("wbuf")]],
                vec![sym("wi"), sym("i64"), 0]
            ],
            vec![
                sym("while"),
                vec![sym("<"), sym("wi"), 256],
                vec![
                    sym("store-rel"),
                    sym("i64"),
                    vec![sym("i64->ptr"), vec![sym("+"), sym("wbase"), sym("wi")]],
                    0,
                    0
                ],
                vec![sym("set!"), sym("wi"), vec![sym("+"), sym("wi"), 8]]
            ]
        ],
        vec![sym("fence")]
    ]], vec![sym("$x0"), sym("$x1"), sym("$x2")], cons(
        vec![
            vec![sym("q01"), sym("i64"), vec![sym("bswap64"), vec![sym("load"), sym("i64"), sym("bp"), 0]]],
            vec![sym("q23"), sym("i64"), vec![sym("bswap64"), vec![sym("load"), sym("i64"), sym("bp"), 8]]]
        ],
        r0_3
    ), cons(
        vec![
            vec![sym("q01"), sym("i64"), vec![sym("bswap64"), vec![sym("load"), sym("i64"), sym("bp"), 16]]],
            vec![sym("q23"), sym("i64"), vec![sym("bswap64"), vec![sym("load"), sym("i64"), sym("bp"), 24]]]
        ],
        r4_7
    ), r_sched8)
}

/// Builds a 256-byte 0/1 classification LUT (whitespace or S-exp delimiters) in reverse countdown order.
pub fn xa_air_rt_w1d_lut256_rev(i: Val, vals: Val, acc: Val) -> Val {
    if (i < 0) {
        acc
    } else {
        let v = (if al_truthy(&(xa_air_dual_str_mem_p(i, vals))) { 1 } else { 0 });
        xa_air_rt_w1d_lut256_rev((i - 1), vals, cons(v, acc))
    }
}

/// Builds 32-byte splat rows (one per byte value, in the order of the reversed list `rvals`) for the AVX2 byte
/// classifiers (rt_w1x_skip_ws_avx / rt_w1x_scan_atom_avx).
pub fn xa_air_rt_w1d_splats32_rev(rvals: Val, acc: Val) -> Val {
    if rvals.is_none() {
        acc
    } else {
        xa_air_rt_w1d_splats32_rev(tail(rvals), xa_air_rt_w1d_rep_rev(head(rvals), 32, acc))
    }
}

/// Builds the little-endian u64 table hmask[k] = 2^32 - 2^k (bits k..31), k = 0..32: ANDing a byte-match bitmask of
/// an overlapping final block with hmask[k] drops its first k (already scanned) bytes with no variable shift.
pub fn xa_air_rt_w1d_hmask_rev(k: Val, acc: Val) -> Val {
    if (k < 0) {
        acc
    } else {
        let w = (4294967296 - al_wrap((1 << (k & 63))));
        let b0 = (w & 255);
        let b1 = ((w >> 8) & 255);
        let b2 = ((w >> 16) & 255);
        let b3 = ((w >> 24) & 255);
        xa_air_rt_w1d_hmask_rev((k - 1), cons(b0, cons(b1, cons(b2, cons(b3, cons(0, cons(0, cons(0, cons(0, acc)))))))))
    }
}

/// Prepends n copies of byte b onto acc.
pub fn xa_air_rt_w1d_rep_rev(b: Val, n: Val, acc: Val) -> Val {
    if (n <= 0) {
        acc
    } else {
        xa_air_rt_w1d_rep_rev(b, (n - 1), cons(b, acc))
    }
}

/// Concatenates a list of routine-form lists in order; every shard aggregator uses it to splice its
/// per-part `def-` helpers back into one bundle `equal` to the original single quoted list.
pub fn xa_air_rt_w1d_concat(parts: Val) -> Val {
    xa_air_rt_w1d_concat_rev(reverse(parts), None)
}

/// Tail-recursive worker for xa-air-rt-w1d-concat: prepends each part, last to first, onto acc.
pub fn xa_air_rt_w1d_concat_rev(rparts: Val, acc: Val) -> Val {
    if rparts.is_none() {
        acc
    } else {
        xa_air_rt_w1d_concat_rev(tail(rparts), xa_append_fast(head(rparts), acc))
    }
}

/// Exports Wave 1 Data static (data ...) forms: canonical empty HAMT map, 256 single-byte strings,
/// SHA-256 H0/K tables, scanner LUTs, and data-structure error/formatting strings.
pub fn xa_air_rt_w1d_data() -> Val {
    let sha_k_vals = vec![
        1116352408,
        1899447441,
        3049323471,
        3921009573,
        961987163,
        1508970993,
        2453635748,
        2870763221,
        3624381080,
        310598401,
        607225278,
        1426881987,
        1925078388,
        2162078206,
        2614888103,
        3248222580,
        3835390401,
        4022224774,
        264347078,
        604807628,
        770255983,
        1249150122,
        1555081692,
        1996064986,
        2554220882,
        2821834349,
        2952996808,
        3210313671,
        3336571891,
        3584528711,
        113926993,
        338241895,
        666307205,
        773529912,
        1294757372,
        1396182291,
        1695183700,
        1986661051,
        2177026350,
        2456956037,
        2730485921,
        2820302411,
        3259730800,
        3345764771,
        3516065817,
        3600352804,
        4094571909,
        275423344,
        430227734,
        506948616,
        659060556,
        883997877,
        958139571,
        1322822218,
        1537002063,
        1747873779,
        1955562222,
        2024104815,
        2227730452,
        2361852424,
        2428436474,
        2756734187,
        3204031479,
        3329325298
    ];
    let raw_tables = xa_air_rt_tmpl_subst(vec![
        vec![
            sym("data"),
            "rt_d_empty_map_raw",
            "raw",
            vec![168, 24, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 7, 0, 0, 0, 0, 0, 0, 0]
        ],
        vec![sym("data"), "rt_d_byte_strs", "raw", sym("$x0")],
        vec![sym("data"), "rt_d_sha_h0", "raw", sym("$x1")],
        vec![sym("data"), "rt_d_sha_k", "raw", sym("$x2")],
        vec![sym("data"), "rt_d_sha_k64", "raw", sym("$x3")],
        vec![sym("data"), "rt_d_lut_ws", "raw", sym("$x4")],
        vec![sym("data"), "rt_d_lut_delim", "raw", sym("$x5")],
        vec![sym("data"), "rt_d_simd_ws", "raw", sym("$x6")],
        vec![sym("data"), "rt_d_simd_hmask", "raw", sym("$x7")],
        vec![sym("data"), "rt_d_simd_atom_k", "raw", sym("$x8")],
        vec![sym("data"), "rt_d_bit32", "raw", sym("$x9")],
        vec![sym("data"), "rt_d_hmac_consts", "raw", sym("$x10")],
        vec![sym("data"), "rt_d_crc32c_s8", "raw", sym("$x11")],
        vec![sym("data"), "rt_d_mask8_idx", "raw", sym("$x12")]
    ], vec![
        sym("$x0"),
        sym("$x1"),
        sym("$x2"),
        sym("$x3"),
        sym("$x4"),
        sym("$x5"),
        sym("$x6"),
        sym("$x7"),
        sym("$x8"),
        sym("$x9"),
        sym("$x10"),
        sym("$x11"),
        sym("$x12")
    ], vec![
        xa_air_rt_w1d_byte_strs_rev(255, None),
        xa_air_rt_w1d_u32s_to_le(vec![1779033703, 3144134277, 1013904242, 2773480762, 1359893119, 2600822924, 528734635, 1541459225]),
        xa_air_rt_w1d_u32s_to_le(sha_k_vals),
        xa_air_rt_w1d_u32s_to_u64_le(sha_k_vals),
        xa_air_rt_w1d_lut256_rev(255, vec![9, 10, 13, 32], None),
        xa_air_rt_w1d_lut256_rev(255, vec![9, 10, 13, 32, 34, 39, 40, 41, 44, 59, 96], None),
        xa_air_rt_w1d_splats32_rev(reverse(vec![9, 10, 13, 32]), None),
        xa_air_rt_w1d_hmask_rev(32, None),
        xa_air_rt_w1d_splats32_rev(reverse(vec![211, 59, 96]), None),
        xa_air_rt_w1d_u32s_to_le(vec![
            1,
            2,
            4,
            8,
            16,
            32,
            64,
            128,
            256,
            512,
            1024,
            2048,
            4096,
            8192,
            16384,
            32768,
            65536,
            131072,
            262144,
            524288,
            1048576,
            2097152,
            4194304,
            8388608,
            16777216,
            33554432,
            67108864,
            134217728,
            268435456,
            536870912,
            1073741824,
            2147483648
        ]),
        xa_air_rt_w1d_rep_rev(54, 16, xa_air_rt_w1d_rep_rev(92, 16, cons(128, xa_air_rt_w1d_rep_rev(0, 29, vec![3, 0])))),
        xa_air_rt_w1d_crc32c_s8_bytes(),
        xa_air_rt_w1d_mask8_bytes()
    ]);
    let strs = vec![
        vec![sym("data"), "rt_d_msg_not_map", "string", "Expected map\n"],
        vec![sym("data"), "rt_d_msg_not_slice", "string", "Expected slice\n"],
        vec![sym("data"), "rt_d_msg_depth", "string", "Maximum recursion depth exceeded\n"],
        vec![
            sym("data"),
            "rt_d_msg_i32_rng",
            "string",
            "i32 element out of range (expected -2147483648..2147483647)\n"
        ],
        vec![sym("data"), "rt_d_msg_u8_rng", "string", "u8 element out of range (expected 0..255)\n"],
        vec![sym("data"), "rt_d_msg_f32add_len", "string", "f32-vec-add length mismatch\n"],
        vec![sym("data"), "rt_d_msg_i32add_len", "string", "i32-vec-add length mismatch\n"],
        vec![sym("data"), "rt_d_msg_nul", "string", "Path contains interior NUL byte\n"],
        vec![sym("data"), "rt_d_msg_map_odd", "string", "map expects even number of key/value arguments\n"],
        vec![sym("data"), "rt_d_fmt_map_pfx", "string", "#<map:"],
        vec![sym("data"), "rt_d_fmt_pid_pfx", "string", "#<pid:"],
        vec![sym("data"), "rt_d_fmt_fut", "string", "#<future>"],
        vec![sym("data"), "rt_d_fmt_f64v_pfx", "string", "#<f64-vec:"],
        vec![sym("data"), "rt_d_fmt_i64v_pfx", "string", "#<i64-vec:"],
        vec![sym("data"), "rt_d_fmt_f32v_pfx", "string", "#<f32-vec:"],
        vec![sym("data"), "rt_d_fmt_i32v_pfx", "string", "#<i32-vec:"],
        vec![sym("data"), "rt_d_fmt_u8v_pfx", "string", "#<u8-vec:"],
        vec![sym("data"), "rt_d_fmt_eb_pfx", "string", "#<ext-bytes len="],
        vec![sym("data"), "rt_d_fmt_mb", "string", "#<mut-bytes>"],
        vec![sym("data"), "rt_d_msg_eb_nothash", "string", "ext-bytes: not-hashable\n"],
        vec![sym("data"), "rt_d_ef_strbuf", "string", "strbuf: expected builder, got "],
        vec![sym("data"), "rt_d_fmt_gt", "string", ">"],
        vec![sym("data"), "rt_d_fmt_squote", "string", "'"],
        vec![sym("data"), "rt_d_fmt_dotch", "string", "."],
        vec![sym("data"), "rt_d_fmt_bar", "string", "|"],
        vec![sym("data"), "rt_d_fmt_esc_nl", "string", "\\n"],
        vec![sym("data"), "rt_d_fmt_esc_tab", "string", "\\t"],
        vec![sym("data"), "rt_d_fmt_esc_cr", "string", "\\r"],
        vec![sym("data"), "rt_d_w1d_io", "string", "File I/O error\n"]
    ];
    xa_air_rt_w1d_concat(vec![
        raw_tables,
        strs,
        xa_air_rt_w1d_html_data(),
        xa_air_rt_w1d_aead_data(),
        xa_air_rt_w1d_blake2b_data(),
        xa_air_rt_w1d_sha1_data(),
        xa_air_rt_w1d_hmac_data(),
        xa_air_rt_w1d_modexp_data(),
        xa_air_rt_w1d_siv_data()
    ])
}

/// Table-driven builder for Group A error traps and val-returning noreturn error trampolines.
// local
fn xa_air_rt_w1d_err_build_loop(specs: Val, acc: Val) -> Val {
    if specs.is_none() {
        reverse(acc)
    } else {
        let sp = head(specs);
        let tag = nth(0, sp);
        let form = (if al_eq(tag, sym("fatal")) { xa_air_rt_tmpl_s2(vec![
            sym("routine"),
            sym("$x0"),
            None,
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard"), sym("noreturn")],
            vec![sym("tailcall"), "rt_fatal_str", vec![sym("data"), sym("$x1")]]
        ], vec![sym("$x0"), sym("$x1")], nth(1, sp), nth(2, sp)) } else { (if al_eq(tag, sym("expects")) { xa_air_rt_tmpl_s2(vec![
            sym("routine"),
            sym("$x0"),
            vec![vec![sym("w"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noreturn")],
            vec![sym("tailcall"), "rt_err_expects", vec![sym("data"), sym("$x1")], sym("w")]
        ], vec![sym("$x0"), sym("$x1")], nth(1, sp), nth(2, sp)) } else { (if al_eq(tag, sym("val")) { xa_air_rt_tmpl_s3(vec![
            sym("routine"),
            sym("$x0"),
            sym("$x1"),
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard"), sym("noreturn")],
            cons(sym("call-void"), sym("$x2")),
            vec![sym("ret"), vec![None]]
        ], vec![sym("$x0"), sym("$x1"), sym("$x2")], nth(1, sp), nth(2, sp), cons(nth(3, sp), nth(4, sp))) } else { nth(1, sp) }) }) });
        xa_air_rt_w1d_err_build_loop(tail(specs), cons(form, acc))
    }
}

/// Part 1 of the Group A helper routine bundle: error traps and val-returning noreturn error trampolines (30 routines).
// local
fn xa_air_rt_w1d_helper_part_01() -> Val {
    xa_air_rt_w1d_err_build_loop(vec![
        vec![sym("fatal"), "rt_err_not_map", "rt_d_msg_not_map"],
        vec![sym("fatal"), "rt_err_not_slice", "rt_d_msg_not_slice"],
        vec![sym("fatal"), "rt_err_depth", "rt_d_msg_depth"],
        vec![sym("fatal"), "rt_err_i32_rng", "rt_d_msg_i32_rng"],
        vec![sym("fatal"), "rt_err_u8_rng", "rt_d_msg_u8_rng"],
        vec![
            sym("raw"),
            vec![
                sym("routine"),
                "rt_err_vsz",
                vec![vec![sym("mx"), sym("i64")]],
                sym("->"),
                None,
                vec![sym("attrs"), sym("noguard"), sym("noreturn")],
                vec![sym("call-void"), "rt_restore_heap_regs"],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("mx"), 33554432],
                    vec![sym("tailcall"), "rt_fatal_str", vec![sym("data"), "rt_d_ef_vsz_33m"]]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("mx"), 134217724],
                    vec![sym("tailcall"), "rt_fatal_str", vec![sym("data"), "rt_d_ef_vsz_134m"]]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("mx"), 268435456],
                    vec![sym("tailcall"), "rt_fatal_str", vec![sym("data"), "rt_d_ef_vsz_268m"]]
                ],
                vec![sym("tailcall"), "rt_prim_oob"]
            ]
        ],
        vec![sym("expects"), "rt_err_not_f64", "rt_d_ef_f64"],
        vec![sym("expects"), "rt_err_not_i64v", "rt_d_ef_i64v"],
        vec![sym("expects"), "rt_err_not_f64v", "rt_d_ef_f64v"],
        vec![sym("expects"), "rt_err_not_f32v", "rt_d_ef_f32v"],
        vec![sym("expects"), "rt_err_not_i32v", "rt_d_ef_i32v"],
        vec![sym("expects"), "rt_err_not_u8v", "rt_d_ef_u8v"],
        vec![sym("fatal"), "rt_err_f32add_len", "rt_d_msg_f32add_len"],
        vec![sym("fatal"), "rt_err_i32add_len", "rt_d_msg_i32add_len"],
        vec![sym("fatal"), "rt_err_nul", "rt_d_msg_nul"],
        vec![sym("fatal"), "rt_err_io", "rt_d_w1d_io"],
        vec![sym("val"), "rt_w1d_err_not_map_val", None, "rt_err_not_map", None],
        vec![sym("val"), "rt_w1d_err_not_slice_val", None, "rt_err_not_slice", None],
        vec![sym("val"), "rt_w1d_err_not_str_val", None, "rt_err_not_str", None],
        vec![sym("val"), "rt_w1d_err_not_num_val", None, "rt_err_not_num", None],
        vec![
            sym("val"),
            "rt_w1d_err_not_i64v_val",
            vec![vec![sym("w"), sym("i64")]],
            "rt_err_not_i64v",
            vec![sym("w")]
        ],
        vec![
            sym("val"),
            "rt_w1d_err_not_f64v_val",
            vec![vec![sym("w"), sym("i64")]],
            "rt_err_not_f64v",
            vec![sym("w")]
        ],
        vec![
            sym("val"),
            "rt_w1d_err_not_f32v_val",
            vec![vec![sym("w"), sym("i64")]],
            "rt_err_not_f32v",
            vec![sym("w")]
        ],
        vec![
            sym("val"),
            "rt_w1d_err_not_i32v_val",
            vec![vec![sym("w"), sym("i64")]],
            "rt_err_not_i32v",
            vec![sym("w")]
        ],
        vec![
            sym("val"),
            "rt_w1d_err_not_u8v_val",
            vec![vec![sym("w"), sym("i64")]],
            "rt_err_not_u8v",
            vec![sym("w")]
        ],
        vec![sym("val"), "rt_w1d_err_i32_rng_val", None, "rt_err_i32_rng", None],
        vec![sym("val"), "rt_w1d_err_u8_rng_val", None, "rt_err_u8_rng", None],
        vec![
            sym("val"),
            "rt_w1d_err_len_type_val",
            vec![vec![sym("v"), sym("val")]],
            "rt_err_len_type",
            vec![sym("v")]
        ],
        vec![
            sym("val"),
            "rt_w1d_err_expects_val",
            vec![vec![sym("pfx"), sym("val")], vec![sym("w"), sym("i64")]],
            "rt_err_expects",
            vec![sym("pfx"), sym("w")]
        ],
        vec![
            sym("val"),
            "rt_w1d_err_vsz_val",
            vec![vec![sym("mx"), sym("i64")]],
            "rt_err_vsz",
            vec![sym("mx")]
        ]
    ], None)
}

/// Builds a range-checked integer lane unboxing routine (`rt_w1d_val_to_i32` / `rt_w1d_val_to_u8`).
// local
fn xa_air_rt_w1d_val_to_rng_routine(rname: Val, err: Val, lo: Val, hi: Val) -> Val {
    xa_air_rt_tmpl_s4(vec![
        sym("routine"),
        sym("$x0"),
        vec![vec![sym("x"), sym("val")]],
        sym("->"),
        vec![sym("i64")],
        vec![sym("attrs"), sym("noguard")],
        vec![
            sym("let"),
            vec![vec![sym("w"), sym("i64"), vec![sym("val->i64"), sym("x")]]],
            vec![
                sym("if"),
                vec![sym("!="), vec![sym("and"), sym("w"), 7], 0],
                vec![
                    sym("progn"),
                    vec![
                        sym("if"),
                        vec![sym("=="), vec![sym("and"), sym("w"), 7], 6],
                        vec![sym("call-void"), sym("$x1")],
                        vec![sym("call-void"), "rt_err_not_num"]
                    ],
                    vec![sym("ret"), 0]
                ]
            ],
            vec![
                sym("let"),
                vec![vec![sym("v"), sym("i64"), vec![sym("sar"), sym("w"), 3]]],
                vec![
                    sym("if"),
                    vec![sym("or"), vec![sym("<"), sym("v"), sym("$x2")], vec![sym(">"), sym("v"), sym("$x3")]],
                    vec![sym("progn"), vec![sym("call-void"), sym("$x1")], vec![sym("ret"), 0]]
                ],
                vec![sym("ret"), sym("v")]
            ]
        ]
    ], vec![sym("$x0"), sym("$x1"), sym("$x2"), sym("$x3")], rname, err, lo, hi)
}

/// Builds the shared exact single-rounding RNE BigInt -> IEEE float bit extraction block for f64 and f32.
// local
fn xa_air_rt_w1d_big_norm_rne(obj_expr: Val, zret: Val, rem_sym: Val, msh: Val, rmask: Val, rsh: Val, smask: Val, csh: Val, bias: Val, emax: Val, infb: Val, esh: Val, mmask: Val, neg_form: Val, ret_form: Val) -> Val {
    xa_air_rt_tmpl_subst(vec![
        sym("let*"),
        vec![
            vec![sym("obj"), sym("i64"), sym("$x0")],
            vec![sym("sign"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("obj")], 8]],
            vec![sym("nl"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("obj")], 16]],
            vec![sym("lbase"), sym("i64"), vec![sym("+"), sym("obj"), 24]]
        ],
        vec![
            sym("while"),
            vec![sym(">"), sym("nl"), 0],
            vec![
                sym("if"),
                vec![
                    sym("!="),
                    vec![
                        sym("zext"),
                        sym("i64"),
                        vec![
                            sym("load"),
                            sym("i32"),
                            vec![sym("i64->ptr"), sym("lbase")],
                            vec![sym("*"), vec![sym("-"), sym("nl"), 1], 4]
                        ]
                    ],
                    0
                ],
                vec![sym("break")],
                vec![sym("set!"), sym("nl"), vec![sym("-"), sym("nl"), 1]]
            ]
        ],
        vec![sym("if"), vec![sym("<="), sym("nl"), 0], sym("$x1")],
        vec![
            sym("let*"),
            vec![
                vec![sym("top_idx"), sym("i64"), vec![sym("-"), sym("nl"), 1]],
                vec![
                    sym("l0"),
                    sym("i64"),
                    vec![
                        sym("zext"),
                        sym("i64"),
                        vec![
                            sym("load"),
                            sym("i32"),
                            vec![sym("i64->ptr"), sym("lbase")],
                            vec![sym("*"), sym("top_idx"), 4]
                        ]
                    ]
                ],
                vec![sym("hi64"), sym("i64"), vec![sym("shl"), sym("l0"), 32]],
                vec![sym("lo32"), sym("i64"), 0],
                vec![sym("sticky"), sym("i64"), 0]
            ],
            vec![
                sym("if"),
                vec![sym(">="), sym("top_idx"), 1],
                vec![
                    sym("set!"),
                    sym("hi64"),
                    vec![
                        sym("or"),
                        sym("hi64"),
                        vec![
                            sym("zext"),
                            sym("i64"),
                            vec![
                                sym("load"),
                                sym("i32"),
                                vec![sym("i64->ptr"), sym("lbase")],
                                vec![sym("*"), vec![sym("-"), sym("top_idx"), 1], 4]
                            ]
                        ]
                    ]
                ]
            ],
            vec![
                sym("if"),
                vec![sym(">="), sym("top_idx"), 2],
                vec![
                    sym("set!"),
                    sym("lo32"),
                    vec![
                        sym("zext"),
                        sym("i64"),
                        vec![
                            sym("load"),
                            sym("i32"),
                            vec![sym("i64->ptr"), sym("lbase")],
                            vec![sym("*"), vec![sym("-"), sym("top_idx"), 2], 4]
                        ]
                    ]
                ]
            ],
            vec![
                sym("let"),
                vec![vec![sym("si"), sym("i64"), vec![sym("-"), sym("top_idx"), 2]]],
                vec![
                    sym("while"),
                    vec![sym(">"), sym("si"), 0],
                    vec![sym("set!"), sym("si"), vec![sym("-"), sym("si"), 1]],
                    vec![
                        sym("set!"),
                        sym("sticky"),
                        vec![
                            sym("or"),
                            sym("sticky"),
                            vec![
                                sym("zext"),
                                sym("i64"),
                                vec![sym("load"), sym("i32"), vec![sym("i64->ptr"), sym("lbase")], vec![sym("*"), sym("si"), 4]]
                            ]
                        ]
                    ]
                ]
            ],
            vec![
                sym("let*"),
                vec![
                    vec![sym("lz"), sym("i64"), vec![sym("clz"), sym("hi64")]],
                    vec![
                        sym("norm64"),
                        sym("i64"),
                        vec![
                            sym("if"),
                            vec![sym(">"), sym("lz"), 0],
                            vec![
                                sym("or"),
                                vec![sym("shl"), sym("hi64"), sym("lz")],
                                vec![sym("shr"), sym("lo32"), vec![sym("-"), 32, sym("lz")]]
                            ],
                            sym("hi64")
                        ]
                    ],
                    vec![
                        sym("rem_lo32"),
                        sym("i64"),
                        vec![
                            sym("if"),
                            vec![sym(">"), sym("lz"), 0],
                            vec![sym("and"), vec![sym("shl"), sym("lo32"), sym("lz")], 4294967295],
                            sym("lo32")
                        ]
                    ],
                    vec![
                        sym("exp"),
                        sym("i64"),
                        vec![sym("-"), vec![sym("+"), vec![sym("shl"), sym("top_idx"), 5], 31], sym("lz")]
                    ],
                    vec![sym("mant"), sym("i64"), vec![sym("shr"), sym("norm64"), sym("$x2")]],
                    vec![sym("$x3"), sym("i64"), vec![sym("and"), sym("norm64"), sym("$x4")]],
                    vec![sym("rnd"), sym("i64"), vec![sym("shr"), sym("$x3"), sym("$x5")]],
                    vec![
                        sym("stk"),
                        sym("i64"),
                        vec![
                            sym("or"),
                            vec![sym("and"), sym("$x3"), sym("$x6")],
                            vec![sym("or"), sym("rem_lo32"), sym("sticky")]
                        ]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), sym("rnd"), 0],
                    vec![
                        sym("if"),
                        vec![
                            sym("or"),
                            vec![sym("!="), sym("stk"), 0],
                            vec![sym("!="), vec![sym("and"), sym("mant"), 1], 0]
                        ],
                        vec![
                            sym("progn"),
                            vec![sym("set!"), sym("mant"), vec![sym("+"), sym("mant"), 1]],
                            vec![
                                sym("if"),
                                vec![sym("!="), vec![sym("shr"), sym("mant"), sym("$x7")], 0],
                                vec![
                                    sym("progn"),
                                    vec![sym("set!"), sym("mant"), vec![sym("shr"), sym("mant"), 1]],
                                    vec![sym("set!"), sym("exp"), vec![sym("+"), sym("exp"), 1]]
                                ]
                            ]
                        ]
                    ]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("bexp"), sym("i64"), vec![sym("+"), sym("exp"), sym("$x8")]],
                        vec![
                            sym("fbits"),
                            sym("i64"),
                            vec![
                                sym("if"),
                                vec![sym(">="), sym("bexp"), sym("$x9")],
                                sym("$x10"),
                                vec![
                                    sym("or"),
                                    vec![sym("shl"), sym("bexp"), sym("$x11")],
                                    vec![sym("and"), sym("mant"), sym("$x12")]
                                ]
                            ]
                        ]
                    ],
                    vec![sym("if"), vec![sym("<"), sym("sign"), 0], sym("$x13")],
                    sym("$x14")
                ]
            ]
        ]
    ], vec![
        sym("$x0"),
        sym("$x1"),
        sym("$x2"),
        sym("$x3"),
        sym("$x4"),
        sym("$x5"),
        sym("$x6"),
        sym("$x7"),
        sym("$x8"),
        sym("$x9"),
        sym("$x10"),
        sym("$x11"),
        sym("$x12"),
        sym("$x13"),
        sym("$x14")
    ], vec![
        obj_expr,
        zret,
        msh,
        rem_sym,
        rmask,
        rsh,
        smask,
        csh,
        bias,
        emax,
        infb,
        esh,
        mmask,
        neg_form,
        ret_form
    ])
}

/// Part 2 of the Group A helper routine bundle: sandbox charge, writability, BigInt/numeric conversions (10 routines).
// local
fn xa_air_rt_w1d_helper_part_02() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_w1d_sb_charge",
            vec![vec![sym("cost"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("tc"), sym("i64"), vec![sym("tc-load"), sym("base")]]],
                vec![
                    sym("if"),
                    vec![
                        sym("=="),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 320]], 0],
                        2
                    ],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("cur"),
                                sym("i64"),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 328]], 0]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("<"), sym("cur"), sym("cost")],
                            vec![
                                sym("progn"),
                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 328]], 0, -1],
                                vec![sym("call-void"), "rt_sandbox_fuel_err"],
                                vec![sym("ret")]
                            ]
                        ],
                        vec![
                            sym("store"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 328]],
                            0,
                            vec![sym("-"), sym("cur"), sym("cost")]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1d_in_nursery",
            vec![vec![sym("obj"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("ns"), sym("i64"), vec![sym("tc-load"), sym("nursery-start")]],
                    vec![sym("ab"), sym("i64"), vec![sym("tc-load"), sym("arena-base")]],
                    vec![
                        sym("lo"),
                        sym("i64"),
                        vec![sym("if"), vec![sym("u<"), sym("ns"), sym("ab")], sym("ab"), sym("ns")]
                    ],
                    vec![sym("ne"), sym("i64"), vec![sym("tc-load"), sym("nursery-end")]]
                ],
                vec![
                    sym("ret"),
                    vec![
                        sym("if"),
                        vec![sym("and"), vec![sym("u>="), sym("obj"), sym("lo")], vec![sym("u<"), sym("obj"), sym("ne")]],
                        1,
                        0
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1d_vec_writable",
            vec![vec![sym("obj"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("ns"), sym("i64"), vec![sym("tc-load"), sym("nursery-start")]],
                    vec![sym("ab"), sym("i64"), vec![sym("tc-load"), sym("arena-base")]],
                    vec![
                        sym("lo"),
                        sym("i64"),
                        vec![sym("if"), vec![sym("u<"), sym("ns"), sym("ab")], sym("ab"), sym("ns")]
                    ],
                    vec![sym("ne"), sym("i64"), vec![sym("tc-load"), sym("nursery-end")]]
                ],
                vec![
                    sym("if"),
                    vec![sym("and"), vec![sym("u>="), sym("obj"), sym("lo")], vec![sym("u<"), sym("obj"), sym("ne")]],
                    vec![sym("ret"), 1]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("or"),
                        vec![sym("!="), sym("ab"), 0],
                        vec![sym("!="), vec![sym("tc-load"), sym("arena-depth")], 0]
                    ],
                    vec![sym("ret"), 0]
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("sb"), sym("i64"), vec![sym("tc-load"), sym("sandbox")]]],
                    vec![
                        sym("if"),
                        vec![sym("and"), vec![sym("!="), sym("sb"), 0], vec![sym("!="), sym("sb"), 3]],
                        vec![sym("ret"), 0]
                    ],
                    vec![
                        sym("if"),
                        vec![
                            sym("and"),
                            vec![sym("u>="), sym("obj"), vec![sym("tc-load"), sym("old-start")]],
                            vec![sym("u<"), sym("obj"), vec![sym("tc-load"), sym("old-bump")]]
                        ],
                        vec![sym("ret"), 1]
                    ],
                    vec![sym("if"), vec![sym("!="), vec![sym("and"), sym("obj"), 4095], 16], vec![sym("ret"), 0]],
                    vec![
                        sym("let"),
                        vec![vec![sym("hdr"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("obj")], 0]]],
                        vec![
                            sym("ret"),
                            vec![
                                sym("if"),
                                vec![
                                    sym("and"),
                                    vec![sym("!="), vec![sym("and"), sym("hdr"), 4], 0],
                                    vec![sym("=="), vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("obj")], -8], 1],
                                    vec![
                                        sym("=="),
                                        vec![
                                            sym("load"),
                                            sym("i64"),
                                            vec![sym("i64->ptr"), vec![sym("+"), sym("obj"), vec![sym("shr"), sym("hdr"), 8]]],
                                            0
                                        ],
                                        0
                                    ]
                                ],
                                1,
                                0
                            ]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1d_alloc_big2",
            vec![vec![sym("sign"), sym("i64")], vec![sym("lo"), sym("i64")]],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("p"), sym("i64"), vec![sym("call"), "rt_alloc", 32]],
                    vec![sym("pp"), sym("ptr"), vec![sym("i64->ptr"), sym("p")]]
                ],
                vec![sym("store"), sym("i64"), sym("pp"), 0, 8240],
                vec![sym("store"), sym("i64"), sym("pp"), 8, sym("sign")],
                vec![sym("store"), sym("i64"), sym("pp"), 16, 2],
                vec![sym("store"), sym("i32"), sym("pp"), 24, vec![sym("trunc"), sym("i32"), sym("lo")]],
                vec![
                    sym("store"),
                    sym("i32"),
                    sym("pp"),
                    28,
                    vec![sym("trunc"), sym("i32"), vec![sym("shr"), sym("lo"), 32]]
                ],
                vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("p"), 6]]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1d_u64_to_val",
            vec![vec![sym("u"), sym("i64")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("if"),
                vec![sym("=="), vec![sym("shr"), sym("u"), 60], 0],
                vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), sym("u"), 3]]]
            ],
            vec![sym("tailcall"), "rt_w1d_alloc_big2", 1, sym("u")]
        ],
        vec![
            sym("routine"),
            "rt_w1d_i64_to_val",
            vec![vec![sym("x"), sym("i64")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("sx"), sym("i64"), vec![sym("shl"), sym("x"), 3]]],
                vec![
                    sym("if"),
                    vec![sym("=="), vec![sym("sar"), sym("sx"), 3], sym("x")],
                    vec![sym("ret"), vec![sym("fix-word"), sym("sx")]]
                ]
            ],
            vec![
                sym("if"),
                vec![sym(">"), sym("x"), 0],
                vec![sym("tailcall"), "rt_w1d_alloc_big2", 1, sym("x")],
                vec![sym("tailcall"), "rt_w1d_alloc_big2", -1, vec![sym("-"), 0, sym("x")]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1d_i128_to_val",
            vec![vec![sym("lo"), sym("i64")], vec![sym("hi"), sym("i64")]],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("if"),
                vec![sym("=="), sym("hi"), vec![sym("sar"), sym("lo"), 63]],
                vec![sym("tailcall"), "rt_w1d_i64_to_val", sym("lo")]
            ],
            vec![
                sym("let"),
                vec![
                    vec![sym("sign"), sym("i64"), 1],
                    vec![sym("mlo"), sym("i64"), sym("lo")],
                    vec![sym("mhi"), sym("i64"), sym("hi")]
                ],
                vec![
                    sym("if"),
                    vec![sym("<"), sym("hi"), 0],
                    vec![
                        sym("progn"),
                        vec![sym("set!"), sym("sign"), -1],
                        vec![
                            sym("let"),
                            vec![
                                vec![sym("nlo"), sym("i64"), vec![sym("xor"), sym("lo"), -1]],
                                vec![sym("nhi"), sym("i64"), vec![sym("xor"), sym("hi"), -1]]
                            ],
                            vec![sym("set!"), sym("mlo"), vec![sym("+"), sym("nlo"), 1]],
                            vec![
                                sym("set!"),
                                sym("mhi"),
                                vec![sym("+"), sym("nhi"), vec![sym("if"), vec![sym("u<"), sym("mlo"), sym("nlo")], 1, 0]]
                            ]
                        ]
                    ]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![
                            sym("nl"),
                            sym("i64"),
                            vec![
                                sym("if"),
                                vec![sym("=="), sym("mhi"), 0],
                                2,
                                vec![sym("if"), vec![sym("=="), vec![sym("shr"), sym("mhi"), 32], 0], 3, 4]
                            ]
                        ],
                        vec![
                            sym("totb"),
                            sym("i64"),
                            vec![sym("and"), vec![sym("+"), 24, vec![sym("*"), sym("nl"), 4], 7], -8]
                        ],
                        vec![sym("p"), sym("i64"), vec![sym("call"), "rt_alloc", sym("totb")]],
                        vec![sym("pp"), sym("ptr"), vec![sym("i64->ptr"), sym("p")]]
                    ],
                    vec![sym("store"), sym("i64"), sym("pp"), 0, vec![sym("or"), vec![sym("shl"), sym("totb"), 8], 48]],
                    vec![sym("store"), sym("i64"), sym("pp"), 8, sym("sign")],
                    vec![sym("store"), sym("i64"), sym("pp"), 16, sym("nl")],
                    vec![sym("store"), sym("i32"), sym("pp"), 24, vec![sym("trunc"), sym("i32"), sym("mlo")]],
                    vec![
                        sym("store"),
                        sym("i32"),
                        sym("pp"),
                        28,
                        vec![sym("trunc"), sym("i32"), vec![sym("shr"), sym("mlo"), 32]]
                    ],
                    vec![
                        sym("if"),
                        vec![sym(">"), sym("nl"), 2],
                        vec![sym("store"), sym("i32"), sym("pp"), 32, vec![sym("trunc"), sym("i32"), sym("mhi")]]
                    ],
                    vec![
                        sym("if"),
                        vec![sym(">"), sym("nl"), 3],
                        vec![
                            sym("store"),
                            sym("i32"),
                            sym("pp"),
                            36,
                            vec![sym("trunc"), sym("i32"), vec![sym("shr"), sym("mhi"), 32]]
                        ]
                    ],
                    vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("p"), 6]]]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1d_val_to_low_u64",
            vec![vec![sym("x"), sym("val")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("w"), sym("i64"), vec![sym("val->i64"), sym("x")]],
                    vec![sym("tg"), sym("i64"), vec![sym("and"), sym("w"), 7]]
                ],
                vec![sym("if"), vec![sym("=="), sym("tg"), 0], vec![sym("ret"), vec![sym("sar"), sym("w"), 3]]],
                vec![
                    sym("if"),
                    vec![sym("!="), sym("tg"), 6],
                    vec![sym("progn"), vec![sym("call-void"), "rt_err_not_num"], vec![sym("ret"), 0]]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("op"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("-"), sym("w"), 6]]],
                        vec![sym("sign"), sym("i64"), vec![sym("load"), sym("i64"), sym("op"), 8]],
                        vec![sym("nl"), sym("i64"), vec![sym("load"), sym("i64"), sym("op"), 16]]
                    ],
                    vec![sym("if"), vec![sym("<="), sym("nl"), 0], vec![sym("ret"), 0]],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("mag"),
                                sym("i64"),
                                vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), sym("op"), 24]]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym(">"), sym("nl"), 1],
                            vec![
                                sym("set!"),
                                sym("mag"),
                                vec![
                                    sym("or"),
                                    sym("mag"),
                                    vec![sym("shl"), vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), sym("op"), 28]], 32]
                                ]
                            ]
                        ],
                        vec![
                            sym("ret"),
                            vec![sym("if"), vec![sym("<"), sym("sign"), 0], vec![sym("-"), 0, sym("mag")], sym("mag")]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1d_val_to_i64_slow",
            vec![vec![sym("x"), sym("val")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let-mv"),
                vec![vec![sym("lane"), sym("i64")], vec![sym("ok"), sym("i64")]],
                vec![sym("call"), "rt_try_unbox_i64", sym("x")],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("ok"), 0],
                    vec![sym("progn"), vec![sym("call-void"), "rt_err_not_num"], vec![sym("ret"), 0]]
                ],
                vec![sym("ret"), sym("lane")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1d_val_to_i64",
            vec![vec![sym("x"), sym("val")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("w"), sym("i64"), vec![sym("val->i64"), sym("x")]]],
                vec![
                    sym("if"),
                    vec![sym("=="), vec![sym("and"), sym("w"), 7], 0],
                    vec![sym("ret"), vec![sym("sar"), sym("w"), 3]]
                ],
                vec![sym("tailcall"), "rt_w1d_val_to_i64_slow", vec![sym("i64->val"), sym("w")]]
            ]
        ]
    ]
}

/// Part 3 of the Group A helper routine bundle: range-checked i32/u8 unboxers, exact f64/f32 RNE converters,
/// index bounds and u64 decimal formatter (8 routines).
// local
fn xa_air_rt_w1d_helper_part_03() -> Val {
    xa_air_rt_tmpl_s4(vec![
        sym("$x0"),
        sym("$x1"),
        vec![
            sym("routine"),
            "rt_w1d_big_to_f64",
            vec![vec![sym("x"), sym("val")]],
            sym("->"),
            vec![sym("f64")],
            vec![sym("attrs"), sym("noguard")],
            sym("$x2")
        ],
        vec![
            sym("routine"),
            "rt_w1d_val_to_f64",
            vec![vec![sym("x"), sym("val")]],
            sym("->"),
            vec![sym("f64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("w"), sym("i64"), vec![sym("val->i64"), sym("x")]],
                    vec![sym("tg"), sym("i64"), vec![sym("and"), sym("w"), 7]]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("tg"), 0],
                    vec![sym("ret"), vec![sym("i64->f64"), vec![sym("sar"), sym("w"), 3]]]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("tg"), 5],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("hdr"),
                                sym("i64"),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("w"), 5]], 0]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("=="), vec![sym("and"), sym("hdr"), 248], 216],
                            vec![
                                sym("ret"),
                                vec![sym("load"), sym("f64"), vec![sym("i64->ptr"), vec![sym("-"), sym("w"), 5]], 8]
                            ]
                        ]
                    ]
                ],
                vec![sym("if"), vec![sym("=="), sym("tg"), 6], vec![sym("tailcall"), "rt_w1d_big_to_f64", sym("x")]],
                vec![sym("call-void"), "rt_err_not_f64", sym("w")],
                vec![sym("ret"), vec![sym("f"), 0.0]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1d_f64_box",
            vec![vec![sym("x"), sym("f64")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![sym("tailcall"), "rt_f64_box", sym("x")]
        ],
        vec![
            sym("routine"),
            "rt_w1d_val_to_f32_bits",
            vec![vec![sym("x"), sym("val")]],
            sym("->"),
            vec![sym("i32")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("w"), sym("i64"), vec![sym("val->i64"), sym("x")]],
                    vec![sym("tg"), sym("i64"), vec![sym("and"), sym("w"), 7]]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("tg"), 0],
                    vec![
                        sym("let"),
                        vec![vec![sym("v"), sym("i64"), vec![sym("sar"), sym("w"), 3]]],
                        vec![sym("if"), vec![sym("=="), sym("v"), 0], vec![sym("ret"), vec![sym("trunc"), sym("i32"), 0]]],
                        vec![
                            sym("let*"),
                            vec![
                                vec![sym("neg"), sym("i64"), vec![sym("if"), vec![sym("<"), sym("v"), 0], 1, 0]],
                                vec![
                                    sym("mag"),
                                    sym("i64"),
                                    vec![sym("if"), vec![sym("!="), sym("neg"), 0], vec![sym("-"), 0, sym("v")], sym("v")]
                                ],
                                vec![sym("lz"), sym("i64"), vec![sym("clz"), sym("mag")]],
                                vec![sym("norm64"), sym("i64"), vec![sym("shl"), sym("mag"), sym("lz")]],
                                vec![sym("exp"), sym("i64"), vec![sym("-"), 63, sym("lz")]],
                                vec![sym("mant"), sym("i64"), vec![sym("shr"), sym("norm64"), 40]],
                                vec![sym("rem40"), sym("i64"), vec![sym("and"), sym("norm64"), 1099511627775]],
                                vec![sym("rnd"), sym("i64"), vec![sym("shr"), sym("rem40"), 39]],
                                vec![sym("stk"), sym("i64"), vec![sym("and"), sym("rem40"), 549755813887]]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("!="), sym("rnd"), 0],
                                vec![
                                    sym("if"),
                                    vec![
                                        sym("or"),
                                        vec![sym("!="), sym("stk"), 0],
                                        vec![sym("!="), vec![sym("and"), sym("mant"), 1], 0]
                                    ],
                                    vec![
                                        sym("progn"),
                                        vec![sym("set!"), sym("mant"), vec![sym("+"), sym("mant"), 1]],
                                        vec![
                                            sym("if"),
                                            vec![sym("!="), vec![sym("shr"), sym("mant"), 24], 0],
                                            vec![
                                                sym("progn"),
                                                vec![sym("set!"), sym("mant"), vec![sym("shr"), sym("mant"), 1]],
                                                vec![sym("set!"), sym("exp"), vec![sym("+"), sym("exp"), 1]]
                                            ]
                                        ]
                                    ]
                                ]
                            ],
                            vec![
                                sym("let"),
                                vec![
                                    vec![
                                        sym("fbits"),
                                        sym("i64"),
                                        vec![
                                            sym("or"),
                                            vec![sym("shl"), vec![sym("+"), sym("exp"), 127], 23],
                                            vec![sym("and"), sym("mant"), 8388607]
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("!="), sym("neg"), 0],
                                    vec![sym("set!"), sym("fbits"), vec![sym("or"), sym("fbits"), 2147483648]]
                                ],
                                vec![sym("ret"), vec![sym("trunc"), sym("i32"), sym("fbits")]]
                            ]
                        ]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("tg"), 5],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("hdr"),
                                sym("i64"),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("w"), 5]], 0]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("=="), vec![sym("and"), sym("hdr"), 248], 216],
                            vec![
                                sym("ret"),
                                vec![
                                    sym("f32->bits"),
                                    vec![
                                        sym("f64->f32"),
                                        vec![sym("load"), sym("f64"), vec![sym("i64->ptr"), vec![sym("-"), sym("w"), 5]], 8]
                                    ]
                                ]
                            ]
                        ]
                    ]
                ],
                vec![sym("if"), vec![sym("=="), sym("tg"), 6], sym("$x3")],
                vec![sym("call-void"), "rt_err_not_num"],
                vec![sym("ret"), vec![sym("trunc"), sym("i32"), 0]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1d_idx_bounds",
            vec![vec![sym("idx"), sym("val")], vec![sym("n"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("wi"), sym("i64"), vec![sym("val->i64"), sym("idx")]]],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), sym("wi"), 7], 0],
                    vec![sym("progn"), vec![sym("call-void"), "rt_prim_oob"], vec![sym("ret"), 0]]
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("i"), sym("i64"), vec![sym("sar"), sym("wi"), 3]]],
                    vec![
                        sym("if"),
                        vec![sym("<"), sym("i"), 0],
                        vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), sym("n")]]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("or"), vec![sym("<"), sym("i"), 0], vec![sym(">="), sym("i"), sym("n")]],
                        vec![sym("progn"), vec![sym("call-void"), "rt_prim_oob"], vec![sym("ret"), 0]]
                    ],
                    vec![sym("ret"), sym("i")]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1d_u64_to_str",
            vec![vec![sym("u"), sym("i64")]],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("let"),
                vec![vec![sym("tmp"), sym("i64"), sym("u")], vec![sym("nd"), sym("i64"), 1]],
                vec![
                    sym("while"),
                    vec![sym("u>="), sym("tmp"), 10],
                    vec![sym("set!"), sym("nd"), vec![sym("+"), sym("nd"), 1]],
                    vec![sym("set!"), sym("tmp"), vec![sym("udiv"), sym("tmp"), 10]]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("out"), sym("val"), vec![sym("call"), "rt_str_alloc", sym("nd")]],
                        vec![sym("oo"), sym("i64"), vec![sym("-"), vec![sym("val->i64"), sym("out")], 2]],
                        vec![sym("rem"), sym("i64"), sym("u")],
                        vec![sym("idx"), sym("i64"), vec![sym("-"), sym("nd"), 1]]
                    ],
                    vec![
                        sym("while"),
                        vec![sym("u>="), sym("rem"), 10],
                        vec![
                            sym("store"),
                            sym("i8"),
                            vec![sym("i64->ptr"), vec![sym("+"), sym("oo"), 16]],
                            sym("idx"),
                            vec![sym("trunc"), sym("i8"), vec![sym("+"), vec![sym("urem"), sym("rem"), 10], 48]]
                        ],
                        vec![sym("set!"), sym("rem"), vec![sym("udiv"), sym("rem"), 10]],
                        vec![sym("set!"), sym("idx"), vec![sym("-"), sym("idx"), 1]]
                    ],
                    vec![
                        sym("store"),
                        sym("i8"),
                        vec![sym("i64->ptr"), vec![sym("+"), sym("oo"), 16]],
                        sym("idx"),
                        vec![sym("trunc"), sym("i8"), vec![sym("+"), sym("rem"), 48]]
                    ],
                    vec![sym("ret"), sym("out")]
                ]
            ]
        ]
    ], vec![sym("$x0"), sym("$x1"), sym("$x2"), sym("$x3")], xa_air_rt_w1d_val_to_rng_routine("rt_w1d_val_to_i32", "rt_err_i32_rng", -2147483648, 2147483647), xa_air_rt_w1d_val_to_rng_routine("rt_w1d_val_to_u8", "rt_err_u8_rng", 0, 255), xa_air_rt_w1d_big_norm_rne(vec![sym("-"), vec![sym("val->i64"), sym("x")], 6], vec![
        sym("let"),
        vec![
            vec![
                sym("zbits"),
                sym("i64"),
                vec![sym("if"), vec![sym("<"), sym("sign"), 0], -9223372036854775808, 0]
            ]
        ],
        vec![sym("ret"), vec![sym("bits->f64"), sym("zbits")]]
    ], sym("rem11"), 11, 2047, 10, 1023, 53, 1023, 2047, 9218868437227405312, 52, 4503599627370495, vec![sym("set!"), sym("fbits"), vec![sym("xor"), sym("fbits"), -9223372036854775808]], vec![sym("ret"), vec![sym("bits->f64"), sym("fbits")]]), xa_air_rt_w1d_big_norm_rne(vec![sym("-"), sym("w"), 6], vec![
        sym("ret"),
        vec![sym("trunc"), sym("i32"), vec![sym("if"), vec![sym("<"), sym("sign"), 0], -2147483648, 0]]
    ], sym("rem40"), 40, 1099511627775, 39, 549755813887, 24, 127, 255, 2139095040, 23, 8388607, vec![sym("set!"), sym("fbits"), vec![sym("or"), sym("fbits"), 2147483648]], vec![sym("ret"), vec![sym("trunc"), sym("i32"), sym("fbits")]]))
}

/// Table-driven builder for all 25 native wrapping 64-bit u64 ALU runtime fallback routines.
// local
fn xa_air_rt_w1d_u64_build_loop(specs: Val, acc: Val) -> Val {
    if specs.is_none() {
        reverse(acc)
    } else {
        let sp = tail(head(specs));
        let nm = nth(0, sp);
        let kind = nth(1, sp);
        let bin_binds = vec![
            vec![sym("ua"), sym("i64"), vec![sym("call"), "rt_w1d_val_to_low_u64", sym("a")]],
            vec![sym("ub"), sym("i64"), vec![sym("call"), "rt_w1d_val_to_low_u64", sym("b")]]
        ];
        let form = (if al_eq(kind, sym("un")) { xa_air_rt_tmpl_s3(vec![
            sym("routine"),
            sym("$x0"),
            vec![vec![sym("x"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![sym("tailcall"), sym("$x1"), sym("$x2")]
        ], vec![sym("$x0"), sym("$x1"), sym("$x2")], nm, nth(2, sp), nth(3, sp)) } else { (if al_eq(kind, sym("bin")) { xa_air_rt_tmpl_s3(vec![
            sym("routine"),
            sym("$x0"),
            vec![vec![sym("a"), sym("val")], vec![sym("b"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let*"),
                sym("$x1"),
                vec![sym("tailcall"), "rt_w1d_u64_to_val", vec![sym("$x2"), sym("ua"), sym("ub")]]
            ]
        ], vec![sym("$x0"), sym("$x1"), sym("$x2")], nm, bin_binds, nth(2, sp)) } else { (if al_eq(kind, sym("div")) { xa_air_rt_tmpl_s3(vec![
            sym("routine"),
            sym("$x0"),
            vec![vec![sym("a"), sym("val")], vec![sym("b"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let*"),
                sym("$x1"),
                vec![
                    sym("if"),
                    vec![sym("=="), sym("ub"), 0],
                    vec![sym("progn"), vec![sym("call-void"), "rt_div_zero"], vec![sym("ret"), vec![None]]]
                ],
                vec![sym("tailcall"), "rt_w1d_u64_to_val", vec![sym("$x2"), sym("ua"), sym("ub")]]
            ]
        ], vec![sym("$x0"), sym("$x1"), sym("$x2")], nm, bin_binds, nth(2, sp)) } else { (if al_eq(kind, sym("flag")) { xa_air_rt_tmpl_s3(vec![
            sym("routine"),
            sym("$x0"),
            vec![vec![sym("a"), sym("val")], vec![sym("b"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let*"),
                sym("$x1"),
                vec![sym("ret"), vec![sym("if"), sym("$x2"), vec![sym("fix-word"), 8], vec![sym("fix-word"), 0]]]
            ]
        ], vec![sym("$x0"), sym("$x1"), sym("$x2")], nm, bin_binds, nth(2, sp)) } else { (if al_eq(kind, sym("rot")) { xa_air_rt_tmpl_s3(vec![
            sym("routine"),
            sym("$x0"),
            vec![vec![sym("a"), sym("val")], vec![sym("b"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("ua"), sym("i64"), vec![sym("call"), "rt_w1d_val_to_low_u64", sym("a")]],
                    vec![
                        sym("k"),
                        sym("i64"),
                        vec![sym("and"), vec![sym("call"), "rt_w1d_val_to_low_u64", sym("b")], 63]
                    ]
                ],
                vec![
                    sym("tailcall"),
                    "rt_w1d_u64_to_val",
                    vec![
                        sym("or"),
                        vec![sym("$x1"), sym("ua"), sym("k")],
                        vec![sym("$x2"), sym("ua"), vec![sym("-"), 0, sym("k")]]
                    ]
                ]
            ]
        ], vec![sym("$x0"), sym("$x1"), sym("$x2")], nm, nth(2, sp), nth(3, sp)) } else { xa_air_rt_tmpl_s3(vec![
            sym("routine"),
            sym("$x0"),
            vec![vec![sym("a"), sym("val")], vec![sym("b"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let*"),
                sym("$x1"),
                vec![
                    sym("ret"),
                    vec![sym("if"), vec![sym("$x2"), sym("ua"), sym("ub")], vec![sym("true")], vec![None]]
                ]
            ]
        ], vec![sym("$x0"), sym("$x1"), sym("$x2")], nm, bin_binds, nth(2, sp)) }) }) }) }) });
        xa_air_rt_w1d_u64_build_loop(tail(specs), cons(form, acc))
    }
}

/// Part 4 of the Group A helper routine bundle: all 25 wrapping 64-bit u64 ALU/compare runtime fallbacks.
// local
fn xa_air_rt_w1d_helper_part_04() -> Val {
    xa_air_rt_w1d_u64_build_loop(vec![
        vec![
            sym("routine"),
            "rt_b_u64",
            sym("un"),
            "rt_w1d_u64_to_val",
            vec![sym("call"), "rt_w1d_val_to_low_u64", sym("x")]
        ],
        vec![
            sym("routine"),
            "rt_b_u64_to_i64",
            sym("un"),
            "rt_w1d_i64_to_val",
            vec![sym("call"), "rt_w1d_val_to_low_u64", sym("x")]
        ],
        vec![
            sym("routine"),
            "rt_b_u64_not",
            sym("un"),
            "rt_w1d_u64_to_val",
            vec![sym("xor"), vec![sym("call"), "rt_w1d_val_to_low_u64", sym("x")], -1]
        ],
        vec![
            sym("routine"),
            "rt_b_u64_bswap",
            sym("un"),
            "rt_w1d_u64_to_val",
            vec![sym("bswap64"), vec![sym("call"), "rt_w1d_val_to_low_u64", sym("x")]]
        ],
        vec![sym("routine"), "rt_b_u64_add", sym("bin"), sym("+")],
        vec![sym("routine"), "rt_b_u64_sub", sym("bin"), sym("-")],
        vec![sym("routine"), "rt_b_u64_mul", sym("bin"), sym("*")],
        vec![sym("routine"), "rt_b_u64_mulhi", sym("bin"), sym("umulh")],
        vec![sym("routine"), "rt_b_u64_div", sym("div"), sym("udiv")],
        vec![sym("routine"), "rt_b_u64_rem", sym("div"), sym("urem")],
        vec![
            sym("routine"),
            "rt_b_u64_add_carry",
            sym("flag"),
            vec![sym("u<"), vec![sym("+"), sym("ua"), sym("ub")], sym("ua")]
        ],
        vec![sym("routine"), "rt_b_u64_sub_borrow", sym("flag"), vec![sym("u<"), sym("ua"), sym("ub")]],
        vec![sym("routine"), "rt_b_u64_and", sym("bin"), sym("and")],
        vec![sym("routine"), "rt_b_u64_or", sym("bin"), sym("or")],
        vec![sym("routine"), "rt_b_u64_xor", sym("bin"), sym("xor")],
        vec![sym("routine"), "rt_b_u64_shl", sym("bin"), sym("shl")],
        vec![sym("routine"), "rt_b_u64_shr", sym("bin"), sym("shr")],
        vec![sym("routine"), "rt_b_u64_sar", sym("bin"), sym("sar")],
        vec![sym("routine"), "rt_b_u64_rotl", sym("rot"), sym("shl"), sym("shr")],
        vec![sym("routine"), "rt_b_u64_rotr", sym("rot"), sym("shr"), sym("shl")],
        vec![sym("routine"), "rt_b_u64_eq", sym("cmp"), sym("==")],
        vec![sym("routine"), "rt_b_u64_lt", sym("cmp"), sym("u<")],
        vec![sym("routine"), "rt_b_u64_le", sym("cmp"), sym("u<=")],
        vec![sym("routine"), "rt_b_u64_gt", sym("cmp"), sym("u>")],
        vec![sym("routine"), "rt_b_u64_ge", sym("cmp"), sym("u>=")]
    ], None)
}

/// Returns Wave 1 Data error traps, sandbox-tick/nursery checks, bounds validation,
/// and numeric/BigInt/f64/f32 value conversion helper routines.
pub fn xa_air_rt_w1d_helper_routines() -> Val {
    xa_air_rt_w1d_concat(vec![
        xa_air_rt_w1d_helper_part_01(),
        xa_air_rt_w1d_helper_part_02(),
        xa_air_rt_w1d_helper_part_03(),
        xa_air_rt_w1d_helper_part_04()
    ])
}

/// Builds an x86-64 elementwise kernel d[i] = x[i] OP y[i] (or x[i] OP s, s broadcast from the expression `bcast` over
/// the f64 param sc) over n lanes: four W-byte vector steps per iteration, single vector steps, then scalar lanes via
/// `tail`. W = 32 (AVX/AVX2, ending in vzeroupper) or 16 (SSE2); when `ret-res` is true, carries and returns `res` for
/// frameless tail-call dispatch. The 16-byte body is also the AArch64 arm (NEON).
pub fn xa_air_rt_w1d_x64_ew_routine(rname: Val, vop: Val, vt: Val, w: Val, sh_grp: Val, sh_vec: Val, msk: Val, esz: Val, bcast: Val, tail_2: Val, ret_res: Val) -> Val {
    let step = if al_truthy(&(bcast)) {
        xa_air_rt_tmpl_s2(vec![
            sym("vstore"),
            sym("$x0"),
            sym("d"),
            sym("off"),
            vec![sym("$x1"), vec![sym("vload"), sym("$x0"), sym("x"), sym("off")], sym("vs")]
        ], vec![sym("$x0"), sym("$x1")], vt, vop)
    } else {
        xa_air_rt_tmpl_s2(vec![
            sym("vstore"),
            sym("$x0"),
            sym("d"),
            sym("off"),
            vec![
                sym("$x1"),
                vec![sym("vload"), sym("$x0"), sym("x"), sym("off")],
                vec![sym("vload"), sym("$x0"), sym("y"), sym("off")]
            ]
        ], vec![sym("$x0"), sym("$x1")], vt, vop)
    };
    let s0 = xa_air_rt_w1d_x64_subst_off(step, 0);
    let s1 = xa_air_rt_w1d_x64_subst_off(step, w);
    let s2 = xa_air_rt_w1d_x64_subst_off(step, (2 * w));
    let s3 = xa_air_rt_w1d_x64_subst_off(step, (3 * w));
    let adv4 = if al_truthy(&(bcast)) {
        vec![
            vec![sym("set!"), sym("d"), vec![sym("ptr+"), sym("d"), sym("grp")]],
            vec![sym("set!"), sym("x"), vec![sym("ptr+"), sym("x"), sym("grp")]]
        ]
    } else {
        vec![
            vec![sym("set!"), sym("d"), vec![sym("ptr+"), sym("d"), sym("grp")]],
            vec![sym("set!"), sym("x"), vec![sym("ptr+"), sym("x"), sym("grp")]],
            vec![sym("set!"), sym("y"), vec![sym("ptr+"), sym("y"), sym("grp")]]
        ]
    };
    let adv1 = if al_truthy(&(bcast)) {
        vec![
            vec![sym("set!"), sym("d"), vec![sym("ptr+"), sym("d"), sym("vw")]],
            vec![sym("set!"), sym("x"), vec![sym("ptr+"), sym("x"), sym("vw")]]
        ]
    } else {
        vec![
            vec![sym("set!"), sym("d"), vec![sym("ptr+"), sym("d"), sym("vw")]],
            vec![sym("set!"), sym("x"), vec![sym("ptr+"), sym("x"), sym("vw")]],
            vec![sym("set!"), sym("y"), vec![sym("ptr+"), sym("y"), sym("vw")]]
        ]
    };
    let adve = if al_truthy(&(bcast)) {
        xa_air_rt_tmpl_s1(vec![
            vec![sym("set!"), sym("d"), vec![sym("ptr+"), sym("d"), sym("$x0")]],
            vec![sym("set!"), sym("x"), vec![sym("ptr+"), sym("x"), sym("$x0")]]
        ], sym("$x0"), esz)
    } else {
        xa_air_rt_tmpl_s1(vec![
            vec![sym("set!"), sym("d"), vec![sym("ptr+"), sym("d"), sym("$x0")]],
            vec![sym("set!"), sym("x"), vec![sym("ptr+"), sym("x"), sym("$x0")]],
            vec![sym("set!"), sym("y"), vec![sym("ptr+"), sym("y"), sym("$x0")]]
        ], sym("$x0"), esz)
    };
    let grp_loop = xa_air_rt_tmpl_subst(vec![
        sym("while"),
        vec![sym(">"), sym("k"), 0],
        sym("$x0"),
        sym("$x1"),
        sym("$x2"),
        sym("$x3"),
        vec![sym("$@"), sym("$x4")],
        vec![sym("set!"), sym("k"), vec![sym("-"), sym("k"), 1]]
    ], vec![sym("$x0"), sym("$x1"), sym("$x2"), sym("$x3"), sym("$x4")], vec![s0, s1, s2, s3, xa_air_rt_w1d_x64_subst_sym_list(adv4, sym("grp"), (4 * w))]);
    let vec_loop = xa_air_rt_tmpl_s2(vec![
        sym("while"),
        vec![sym(">"), sym("k"), 0],
        sym("$x0"),
        vec![sym("$@"), sym("$x1")],
        vec![sym("set!"), sym("k"), vec![sym("-"), sym("k"), 1]]
    ], vec![sym("$x0"), sym("$x1")], s0, xa_air_rt_w1d_x64_subst_sym_list(adv1, sym("vw"), w));
    let tail_loop = xa_air_rt_tmpl_s2(vec![
        sym("while"),
        vec![sym(">"), sym("k"), 0],
        sym("$x0"),
        vec![sym("$@"), sym("$x1")],
        vec![sym("set!"), sym("k"), vec![sym("-"), sym("k"), 1]]
    ], vec![sym("$x0"), sym("$x1")], tail_2, adve);
    let vs_bind = if al_truthy(&(bcast)) {
        xa_air_rt_tmpl_s2(vec![vec![sym("vs"), sym("$x0"), vec![sym("vbcast"), sym("$x0"), sym("$x1")]]], vec![sym("$x0"), sym("$x1")], vt, bcast)
    } else {
        None
    };
    let ret_form = (if al_truthy(&(ret_res)) { vec![sym("ret"), sym("res")] } else { vec![sym("ret")] });
    let rets = (if al_truthy(&(ret_res)) { vec![sym("val")] } else { None });
    let body = xa_air_rt_tmpl_subst(vec![
        vec![sym("set!"), sym("k"), vec![sym("shr"), sym("n"), sym("$x0")]],
        sym("$x1"),
        vec![sym("set!"), sym("k"), vec![sym("and"), vec![sym("shr"), sym("n"), sym("$x2")], 3]],
        sym("$x3"),
        vec![sym("$@"), sym("$x4")],
        vec![sym("set!"), sym("k"), vec![sym("and"), sym("n"), sym("$x5")]],
        sym("$x6"),
        sym("$x7")
    ], vec![sym("$x0"), sym("$x1"), sym("$x2"), sym("$x3"), sym("$x4"), sym("$x5"), sym("$x6"), sym("$x7")], vec![
        sh_grp,
        grp_loop,
        sh_vec,
        vec_loop,
        (if (w == 32) { vec![vec![sym("vzeroupper")]] } else { None }),
        msk,
        tail_loop,
        ret_form
    ]);
    let base_params = if al_truthy(&(bcast)) {
        vec![
            vec![sym("dp"), sym("i64")],
            vec![sym("xp"), sym("i64")],
            vec![sym("n"), sym("i64")],
            vec![sym("sc"), sym("f64")]
        ]
    } else {
        vec![
            vec![sym("dp"), sym("i64")],
            vec![sym("xp"), sym("i64")],
            vec![sym("yp"), sym("i64")],
            vec![sym("n"), sym("i64")]
        ]
    };
    let params = if al_truthy(&(ret_res)) {
        append(base_params, vec![vec![sym("res"), sym("val")]])
    } else {
        base_params
    };
    let binds = xa_air_rt_tmpl_s2(vec![
        vec![sym("d"), sym("ptr"), vec![sym("i64->ptr"), sym("dp")]],
        vec![sym("x"), sym("ptr"), vec![sym("i64->ptr"), sym("xp")]],
        vec![sym("$@"), sym("$x0")],
        vec![sym("k"), sym("i64"), 0],
        vec![sym("$@"), sym("$x1")]
    ], vec![sym("$x0"), sym("$x1")], if al_truthy(&(bcast)) {
        None
    } else {
        vec![vec![sym("y"), sym("ptr"), vec![sym("i64->ptr"), sym("yp")]]]
    }, vs_bind);
    xa_air_rt_tmpl_s4(vec![
        sym("routine"),
        sym("$x0"),
        sym("$x1"),
        sym("->"),
        sym("$x2"),
        vec![sym("attrs"), sym("noguard")],
        cons(sym("impl"), sym("$x3"))
    ], vec![sym("$x0"), sym("$x1"), sym("$x2"), sym("$x3")], rname, params, rets, xa_air_rt_tmpl_s2(cons(vec![sym("x86-64"), cons(sym("let"), sym("$x0"))], sym("$x1")), vec![sym("$x0"), sym("$x1")], cons(binds, body), if (w == 16) {
        xa_air_rt_tmpl_s2(vec![vec![sym("aarch64"), cons(sym("let"), sym("$x0"))], vec![sym("portable"), sym("$x1")]], vec![sym("$x0"), sym("$x1")], cons(binds, body), ret_form)
    } else {
        vec![vec![sym("portable"), ret_form]]
    }))
}

/// Replaces the OFF placeholder of a vector step template with a byte offset.
pub fn xa_air_rt_w1d_x64_subst_off(step: Val, off: Val) -> Val {
    xa_air_rt_w1d_x64_subst_sym(step, sym("off"), off)
}

/// Replaces symbol `from` with `to` throughout a nested statement template (explicit-stack tree walk).
pub fn xa_air_rt_w1d_x64_subst_sym(form: Val, from: Val, to: Val) -> Val {
    head(xa_air_rt_w1d_x64_subst_sym_list(vec![form], from, to))
}

/// Replaces symbol `from` with `to` in every form of a list of templates, rebuilding nested lists iteratively.
pub fn xa_air_rt_w1d_x64_subst_sym_list(forms: Val, from: Val, to: Val) -> Val {
    xa_air_rt_w1d_x64_subst_walk(vec![cons(forms, None)], from, to)
}

/// Explicit-stack tree rebuild for `xa-air-rt-w1d-x64-subst-sym-list`: each frame is (pending . done-reversed).
pub fn xa_air_rt_w1d_x64_subst_walk(stk: Val, from: Val, to: Val) -> Val {
    let fr = head(stk);
    let pending = head(fr);
    let done = tail(fr);
    if pending.is_none() {
        let built = reverse(done);
        if tail(stk).is_none() {
            built
        } else {
            let up = head(tail(stk));
            xa_air_rt_w1d_x64_subst_walk(cons(cons(head(up), cons(built, tail(up))), tail(tail(stk))), from, to)
        }
    } else if pairp(head(pending)) {
        xa_air_rt_w1d_x64_subst_walk(cons(cons(head(pending), None), cons(cons(tail(pending), done), tail(stk))), from, to)
    } else {
        let x = head(pending);
        xa_air_rt_w1d_x64_subst_walk(cons(cons(tail(pending), cons((if al_eq(x, from) { to } else { x }), done)), tail(stk)), from, to)
    }
}

/// Returns the generated x86-64 elementwise kernels (AVX2 and SSE2 variants) behind the f64/f32/i32 vector add/mul/
/// scale lane routines.
pub fn xa_air_rt_w1d_x64_ew_routines() -> Val {
    vec![
        xa_air_rt_w1d_x64_ew_routine("rt_w1x_f64_add_avx", sym("vadd"), vec![sym("vec"), sym("f64"), 4], 32, 4, 2, 3, 8, None, vec![
            sym("store"),
            sym("f64"),
            sym("d"),
            0,
            vec![
                sym("fadd"),
                vec![sym("load"), sym("f64"), sym("x"), 0],
                vec![sym("load"), sym("f64"), sym("y"), 0]
            ]
        ], true),
        xa_air_rt_w1d_x64_ew_routine("rt_w1x_f64_add_sse", sym("vadd"), vec![sym("vec"), sym("f64"), 2], 16, 3, 1, 1, 8, None, vec![
            sym("store"),
            sym("f64"),
            sym("d"),
            0,
            vec![
                sym("fadd"),
                vec![sym("load"), sym("f64"), sym("x"), 0],
                vec![sym("load"), sym("f64"), sym("y"), 0]
            ]
        ], true),
        xa_air_rt_w1d_x64_ew_routine("rt_w1x_f64_mul_avx", sym("vmul"), vec![sym("vec"), sym("f64"), 4], 32, 4, 2, 3, 8, None, vec![
            sym("store"),
            sym("f64"),
            sym("d"),
            0,
            vec![
                sym("fmul"),
                vec![sym("load"), sym("f64"), sym("x"), 0],
                vec![sym("load"), sym("f64"), sym("y"), 0]
            ]
        ], true),
        xa_air_rt_w1d_x64_ew_routine("rt_w1x_f64_mul_sse", sym("vmul"), vec![sym("vec"), sym("f64"), 2], 16, 3, 1, 1, 8, None, vec![
            sym("store"),
            sym("f64"),
            sym("d"),
            0,
            vec![
                sym("fmul"),
                vec![sym("load"), sym("f64"), sym("x"), 0],
                vec![sym("load"), sym("f64"), sym("y"), 0]
            ]
        ], true),
        xa_air_rt_w1d_x64_ew_routine("rt_w1x_f64_scale_avx", sym("vmul"), vec![sym("vec"), sym("f64"), 4], 32, 4, 2, 3, 8, sym("sc"), vec![
            sym("store"),
            sym("f64"),
            sym("d"),
            0,
            vec![sym("fmul"), vec![sym("load"), sym("f64"), sym("x"), 0], sym("sc")]
        ], None),
        xa_air_rt_w1d_x64_ew_routine("rt_w1x_f64_scale_sse", sym("vmul"), vec![sym("vec"), sym("f64"), 2], 16, 3, 1, 1, 8, sym("sc"), vec![
            sym("store"),
            sym("f64"),
            sym("d"),
            0,
            vec![sym("fmul"), vec![sym("load"), sym("f64"), sym("x"), 0], sym("sc")]
        ], None),
        xa_air_rt_w1d_x64_ew_routine("rt_w1x_f32_add_avx", sym("vadd"), vec![sym("vec"), sym("f32"), 8], 32, 5, 3, 7, 4, None, vec![
            sym("store"),
            sym("f32"),
            sym("d"),
            0,
            vec![
                sym("f32-add"),
                vec![sym("load"), sym("f32"), sym("x"), 0],
                vec![sym("load"), sym("f32"), sym("y"), 0]
            ]
        ], true),
        xa_air_rt_w1d_x64_ew_routine("rt_w1x_f32_add_sse", sym("vadd"), vec![sym("vec"), sym("f32"), 4], 16, 4, 2, 3, 4, None, vec![
            sym("store"),
            sym("f32"),
            sym("d"),
            0,
            vec![
                sym("f32-add"),
                vec![sym("load"), sym("f32"), sym("x"), 0],
                vec![sym("load"), sym("f32"), sym("y"), 0]
            ]
        ], true),
        xa_air_rt_w1d_x64_ew_routine("rt_w1x_f32_scale_avx", sym("vmul"), vec![sym("vec"), sym("f32"), 8], 32, 5, 3, 7, 4, vec![sym("f64->f32"), sym("sc")], vec![
            sym("store"),
            sym("f32"),
            sym("d"),
            0,
            vec![sym("f32-mul"), vec![sym("load"), sym("f32"), sym("x"), 0], vec![sym("f64->f32"), sym("sc")]]
        ], true),
        xa_air_rt_w1d_x64_ew_routine("rt_w1x_f32_scale_sse", sym("vmul"), vec![sym("vec"), sym("f32"), 4], 16, 4, 2, 3, 4, vec![sym("f64->f32"), sym("sc")], vec![
            sym("store"),
            sym("f32"),
            sym("d"),
            0,
            vec![sym("f32-mul"), vec![sym("load"), sym("f32"), sym("x"), 0], vec![sym("f64->f32"), sym("sc")]]
        ], true),
        xa_air_rt_w1d_x64_ew_routine("rt_w1x_i32_add_avx", sym("vadd"), vec![sym("vec"), sym("i32"), 8], 32, 5, 3, 7, 4, None, vec![
            sym("store"),
            sym("i32"),
            sym("d"),
            0,
            vec![
                sym("trunc"),
                sym("i32"),
                vec![
                    sym("+"),
                    vec![sym("sext"), sym("i64"), vec![sym("load"), sym("i32"), sym("x"), 0]],
                    vec![sym("sext"), sym("i64"), vec![sym("load"), sym("i32"), sym("y"), 0]]
                ]
            ]
        ], true),
        xa_air_rt_w1d_x64_ew_routine("rt_w1x_i32_add_sse", sym("vadd"), vec![sym("vec"), sym("i32"), 4], 16, 4, 2, 3, 4, None, vec![
            sym("store"),
            sym("i32"),
            sym("d"),
            0,
            vec![
                sym("trunc"),
                sym("i32"),
                vec![
                    sym("+"),
                    vec![sym("sext"), sym("i64"), vec![sym("load"), sym("i32"), sym("x"), 0]],
                    vec![sym("sext"), sym("i64"), vec![sym("load"), sym("i32"), sym("y"), 0]]
                ]
            ]
        ], true)
    ]
}

/// Names of the 16-byte SSE2 kernels whose x86-64 body is also their AArch64 (NEON) arm, unchanged.
pub fn xa_air_rt_w1d_a64_shared() -> Val {
    vec!["rt_w1x_f64_sum_sse", "rt_w1x_f64_dot_sse", "rt_w1x_f64_axpy_sse", "rt_w1x_f64_mul_add1_sse"]
}

/// Gives each routine form named in `names` an aarch64 `impl` arm equal to its x86-64 arm; others pass through. Raises
/// unless every name matched exactly one routine, so a rename cannot leave a kernel on its portable stub.
pub fn xa_air_rt_w1d_share_x64_arms(names: Val, forms: Val, acc: Val) -> Val {
    if forms.is_none() {
        if al_truthy(&(xa_air_rt_w1d_all_once_p(names, acc))) {
            reverse(acc)
        } else {
            panic!("{}", "xa-air-rt-w1d: a shared x86-64 kernel name matches no routine or several");
        }
    } else {
        let f = head(forms);
        xa_air_rt_w1d_share_x64_arms(names, tail(forms), cons(
            if al_truthy(&(xa_air_dual_str_mem_p(nth(1, f), names))) {
                xa_air_rt_w1d_add_a64_arm(f)
            } else {
                f
            },
            acc
        ))
    }
}

/// Number of routine forms in `forms` named `name`.
pub fn xa_air_rt_w1d_name_count(forms: Val, name: Val, n: Val) -> Val {
    if forms.is_none() {
        n
    } else {
        xa_air_rt_w1d_name_count(tail(forms), name, (if (nth(1, head(forms)) == name) { al_wrap((n + 1)) } else { n }))
    }
}

/// Whether every name in `names` names exactly one routine form in `forms`.
pub fn xa_air_rt_w1d_all_once_p(names: Val, forms: Val) -> Val {
    if names.is_none() {
        true
    } else if (!(xa_air_rt_w1d_name_count(forms, head(names), 0) == 1)) {
        None
    } else {
        xa_air_rt_w1d_all_once_p(tail(names), forms)
    }
}

/// Whether an `impl` arm list already has an arm for target symbol `tgt`.
pub fn xa_air_rt_w1d_has_arm_p(arms: Val, tgt: Val) -> Val {
    if arms.is_none() {
        None
    } else if (pairp(head(arms)) && al_eq(head(head(arms)), tgt)) {
        true
    } else {
        xa_air_rt_w1d_has_arm_p(tail(arms), tgt)
    }
}

/// Inserts `(aarch64 . S)` right after the `(x86-64 . S)` arm of a `(routine name params -> rets (attrs ...) (impl ...))`
/// form, raising if the form does not have that shape or already has an aarch64 arm.
pub fn xa_air_rt_w1d_add_a64_arm(f: Val) -> Val {
    let impl_ = nth(6, f);
    let x86 = (if (pairp(impl_) && al_eq(head(impl_), sym("impl"))) { nth(1, impl_) } else { None });
    if (!(pairp(x86) &&
        al_eq(head(x86), sym("x86-64")) &&
        (xa_list_len(f) == 7) &&
        (!(al_truthy(&(xa_air_rt_w1d_has_arm_p(tail(impl_), sym("aarch64")))))))) {
        panic!("{}", concat("xa-air-rt-w1d: cannot share the x86-64 arm of ", (nth(1, f)).to_string()));
    } else {
        vec![
            nth(0, f),
            nth(1, f),
            nth(2, f),
            nth(3, f),
            nth(4, f),
            nth(5, f),
            cons(sym("impl"), cons(x86, cons(cons(sym("aarch64"), tail(x86)), tail(tail(impl_)))))
        ]
    }
}

/// Builds one loaded/widened f64 vector operand for AVX2 (w=4) or NEON (w=2) reduction kernels.
// local
fn xa_air_rt_w1d_simd_red_load(p: Val, off: Val, f32_p: Val, w: Val) -> Val {
    if al_truthy(&(f32_p)) {
        xa_air_rt_tmpl_s3(vec![
            sym("vwiden"),
            vec![sym("vec"), sym("f64"), sym("$x0")],
            vec![sym("vload"), vec![sym("vec"), sym("f32"), sym("$x0")], sym("$x1"), sym("$x2")]
        ], vec![sym("$x0"), sym("$x1"), sym("$x2")], w, p, off)
    } else {
        xa_air_rt_tmpl_s3(vec![sym("vload"), vec![sym("vec"), sym("f64"), sym("$x0")], sym("$x1"), sym("$x2")], vec![sym("$x0"), sym("$x1"), sym("$x2")], w, p, off)
    }
}

/// Emits one reduction step `(set! acc ...)` per accumulator in `accs`, advancing byte offset by `stride`.
// local
fn xa_air_rt_w1d_simd_red_steps(accs: Val, off: Val, stride: Val, dot_p: Val, f32_p: Val, w: Val, r: Val) -> Val {
    if accs.is_none() {
        reverse(r)
    } else {
        let a = head(accs);
        let rhs = if al_truthy(&(dot_p)) {
            vec![
                sym("vfma"),
                xa_air_rt_w1d_simd_red_load(sym("ca"), off, f32_p, w),
                xa_air_rt_w1d_simd_red_load(sym("cb"), off, f32_p, w),
                a
            ]
        } else {
            vec![sym("vadd"), a, xa_air_rt_w1d_simd_red_load(sym("cur"), off, f32_p, w)]
        };
        xa_air_rt_w1d_simd_red_steps(tail(accs), al_wrap((off + stride)), stride, dot_p, f32_p, w, xa_air_rt_tmpl_s3(cons(vec![sym("set!"), sym("$x0"), sym("$x1")], sym("$x2")), vec![sym("$x0"), sym("$x1"), sym("$x2")], a, rhs, r))
    }
}

/// Emits pointer-advance statement(s) for 1-pointer (sum) or 2-pointer (dot) reduction loops.
// local
fn xa_air_rt_w1d_simd_red_adv(dot_p: Val, delta: Val) -> Val {
    if al_truthy(&(dot_p)) {
        xa_air_rt_tmpl_s1(vec![
            vec![sym("set!"), sym("ca"), vec![sym("ptr+"), sym("ca"), sym("$x0")]],
            vec![sym("set!"), sym("cb"), vec![sym("ptr+"), sym("cb"), sym("$x0")]]
        ], sym("$x0"), delta)
    } else {
        xa_air_rt_tmpl_s1(vec![vec![sym("set!"), sym("cur"), vec![sym("ptr+"), sym("cur"), sym("$x0")]]], sym("$x0"), delta)
    }
}

/// Emits `(acc (vec f64 w) (vzero (vec f64 w)))` bindings for every accumulator name in `names`.
// local
fn xa_air_rt_w1d_simd_vzero_binds(names: Val, w: Val, r: Val) -> Val {
    if names.is_none() {
        reverse(r)
    } else {
        let vt = vec![sym("vec"), sym("f64"), w];
        xa_air_rt_w1d_simd_vzero_binds(tail(names), w, xa_air_rt_tmpl_s3(cons(vec![sym("$x0"), sym("$x1"), vec![sym("vzero"), sym("$x1")]], sym("$x2")), vec![sym("$x0"), sym("$x1"), sym("$x2")], head(names), vt, r))
    }
}

/// Builds the horizontal-reduction and scalar tail for f64 (16B step + pair sum + 1 scalar) or f32 (hsum + scalar loop).
// local
fn xa_air_rt_w1d_simd_red_tail(dot_p: Val, f32_p: Val, x86_p: Val) -> Val {
    if al_truthy(&(f32_p)) {
        let hsum = if al_truthy(&(x86_p)) {
            vec![
                sym("let*"),
                vec![
                    vec![
                        sym("hi"),
                        vec![sym("vec"), sym("f64"), 2],
                        vec![sym("vget"), vec![sym("vec"), sym("f64"), 2], sym("y0"), 1]
                    ],
                    vec![
                        sym("lo"),
                        vec![sym("vec"), sym("f64"), 2],
                        vec![sym("vget"), vec![sym("vec"), sym("f64"), 2], sym("y0"), 0]
                    ]
                ],
                vec![sym("vzeroupper")],
                vec![
                    sym("set!"),
                    sym("acc"),
                    vec![
                        sym("fadd"),
                        vec![
                            sym("fadd"),
                            vec![
                                sym("fadd"),
                                vec![sym("fadd"), sym("acc"), vec![sym("vget"), sym("f64"), sym("lo"), 0]],
                                vec![sym("vget"), sym("f64"), sym("lo"), 1]
                            ],
                            vec![sym("vget"), sym("f64"), sym("hi"), 0]
                        ],
                        vec![sym("vget"), sym("f64"), sym("hi"), 1]
                    ]
                ]
            ]
        } else {
            vec![
                sym("set!"),
                sym("acc"),
                vec![
                    sym("fadd"),
                    vec![
                        sym("fadd"),
                        vec![
                            sym("fadd"),
                            vec![sym("fadd"), sym("acc"), vec![sym("vget"), sym("f64"), sym("a0"), 0]],
                            vec![sym("vget"), sym("f64"), sym("a0"), 1]
                        ],
                        vec![sym("vget"), sym("f64"), sym("b0"), 0]
                    ],
                    vec![sym("vget"), sym("f64"), sym("b0"), 1]
                ]
            ]
        };
        let sc_step = if al_truthy(&(dot_p)) {
            vec![
                sym("set!"),
                sym("acc"),
                vec![
                    sym("fadd"),
                    sym("acc"),
                    vec![
                        sym("fmul"),
                        vec![sym("f32->f64"), vec![sym("load"), sym("f32"), sym("ca"), 0]],
                        vec![sym("f32->f64"), vec![sym("load"), sym("f32"), sym("cb"), 0]]
                    ]
                ]
            ]
        } else {
            vec![
                sym("set!"),
                sym("acc"),
                vec![sym("fadd"), sym("acc"), vec![sym("f32->f64"), vec![sym("load"), sym("f32"), sym("cur"), 0]]]
            ]
        };
        xa_air_rt_tmpl_s3(vec![
            sym("$x0"),
            vec![
                sym("while"),
                vec![sym("<"), sym("k"), sym("m")],
                sym("$x1"),
                vec![sym("$@"), sym("$x2")],
                vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 1]]
            ],
            vec![sym("ret"), sym("acc")]
        ], vec![sym("$x0"), sym("$x1"), sym("$x2")], hsum, sc_step, xa_air_rt_w1d_simd_red_adv(dot_p, 4))
    } else {
        let v2_step = if al_truthy(&(dot_p)) {
            vec![
                sym("set!"),
                sym("x"),
                vec![
                    sym("vadd"),
                    sym("x"),
                    vec![
                        sym("vmul"),
                        vec![sym("vload"), vec![sym("vec"), sym("f64"), 2], sym("ca"), 0],
                        vec![sym("vload"), vec![sym("vec"), sym("f64"), 2], sym("cb"), 0]
                    ]
                ]
            ]
        } else {
            vec![
                sym("set!"),
                sym("x"),
                vec![sym("vadd"), sym("x"), vec![sym("vload"), vec![sym("vec"), sym("f64"), 2], sym("cur"), 0]]
            ]
        };
        let sc_step = if al_truthy(&(dot_p)) {
            vec![
                sym("if"),
                vec![sym("<"), sym("k"), sym("m")],
                vec![
                    sym("set!"),
                    sym("res"),
                    vec![
                        sym("fadd"),
                        sym("res"),
                        vec![
                            sym("fmul"),
                            vec![sym("load"), sym("f64"), sym("ca"), 0],
                            vec![sym("load"), sym("f64"), sym("cb"), 0]
                        ]
                    ]
                ]
            ]
        } else {
            vec![
                sym("if"),
                vec![sym("<"), sym("k"), sym("m")],
                vec![
                    sym("set!"),
                    sym("res"),
                    vec![sym("fadd"), sym("res"), vec![sym("load"), sym("f64"), sym("cur"), 0]]
                ]
            ]
        };
        let x_let = xa_air_rt_tmpl_s4(vec![
            sym("let"),
            vec![vec![sym("x"), vec![sym("vec"), sym("f64"), 2], sym("$x0")]],
            vec![
                sym("if"),
                vec![sym("<="), vec![sym("+"), sym("k"), 2], sym("m")],
                vec![
                    sym("progn"),
                    sym("$x1"),
                    vec![sym("$@"), sym("$x2")],
                    vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 2]]
                ]
            ],
            vec![
                sym("set!"),
                sym("res"),
                vec![
                    sym("fadd"),
                    vec![sym("vget"), sym("f64"), sym("x"), 0],
                    vec![sym("vget"), sym("f64"), sym("x"), 1]
                ]
            ],
            sym("$x3")
        ], vec![sym("$x0"), sym("$x1"), sym("$x2"), sym("$x3")], if al_truthy(&(x86_p)) {
            vec![sym("vadd"), sym("lo"), sym("hi")]
        } else {
            vec![sym("vadd"), sym("a0"), sym("b0")]
        }, v2_step, xa_air_rt_w1d_simd_red_adv(dot_p, 16), sc_step);
        vec![
            if al_truthy(&(x86_p)) {
                vec![
                    sym("let*"),
                    vec![
                        vec![
                            sym("hi"),
                            vec![sym("vec"), sym("f64"), 2],
                            vec![sym("vget"), vec![sym("vec"), sym("f64"), 2], sym("y0"), 1]
                        ],
                        vec![
                            sym("lo"),
                            vec![sym("vec"), sym("f64"), 2],
                            vec![sym("vget"), vec![sym("vec"), sym("f64"), 2], sym("y0"), 0]
                        ]
                    ],
                    vec![sym("vzeroupper")],
                    x_let
                ]
            } else {
                x_let
            },
            vec![sym("ret"), sym("res")]
        ]
    }
}

/// Parameterized builder for all four AVX2+FMA / NEON 4-accumulator reduction kernels
/// (`rt_w1x_f64_sum_avx`, `rt_w1x_f64_dot_avx`, `rt_w1x_f32_sum_avx`, `rt_w1x_f32_dot_avx`).
// local
fn xa_air_rt_w1d_simd_red_avx(rname: Val, dot_p: Val, f32_p: Val) -> Val {
    let pt = (if al_truthy(&(f32_p)) { sym("i64") } else { sym("ptr") });
    let params = if al_truthy(&(dot_p)) {
        xa_air_rt_tmpl_s1(vec![vec![sym("pa"), sym("$x0")], vec![sym("pb"), sym("$x0")], vec![sym("m"), sym("i64")]], sym("$x0"), pt)
    } else {
        xa_air_rt_tmpl_s1(vec![vec![sym("p"), sym("$x0")], vec![sym("m"), sym("i64")]], sym("$x0"), pt)
    };
    let p_binds = if al_truthy(&(dot_p)) {
        if al_truthy(&(f32_p)) {
            vec![
                vec![sym("ca"), sym("ptr"), vec![sym("i64->ptr"), sym("pa")]],
                vec![sym("cb"), sym("ptr"), vec![sym("i64->ptr"), sym("pb")]]
            ]
        } else {
            vec![vec![sym("ca"), sym("ptr"), sym("pa")], vec![sym("cb"), sym("ptr"), sym("pb")]]
        }
    } else {
        if al_truthy(&(f32_p)) {
            vec![vec![sym("cur"), sym("ptr"), vec![sym("i64->ptr"), sym("p")]]]
        } else {
            vec![vec![sym("cur"), sym("ptr"), sym("p")]]
        }
    };
    let r_bind = vec![
        if al_truthy(&(f32_p)) {
            vec![sym("acc"), sym("f64"), vec![sym("f"), 0.0]]
        } else {
            vec![sym("res"), sym("f64"), vec![sym("f"), 0.0]]
        }
    ];
    let st86 = (if al_truthy(&(f32_p)) { 16 } else { 32 });
    let sta64 = (if al_truthy(&(f32_p)) { 8 } else { 16 });
    let x86_binds = xa_air_rt_tmpl_s3(vec![
        vec![sym("$@"), sym("$x0")],
        vec![sym("$@"), sym("$x1")],
        vec![sym("k"), sym("i64"), 0],
        vec![sym("lim16"), sym("i64"), vec![sym("and"), sym("m"), -16]],
        vec![sym("lim32"), sym("i64"), vec![sym("and"), sym("m"), -32]],
        vec![sym("$@"), sym("$x2")]
    ], vec![sym("$x0"), sym("$x1"), sym("$x2")], xa_air_rt_w1d_simd_vzero_binds(vec![sym("y0"), sym("y1"), sym("y2"), sym("y3")], 4, None), p_binds, r_bind);
    let x86_body = xa_air_rt_tmpl_subst(vec![
        vec![
            sym("while"),
            vec![sym("<"), sym("k"), sym("lim32")],
            vec![sym("$@"), sym("$x0")],
            vec![sym("$@"), sym("$x1")],
            vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 32]]
        ],
        vec![
            sym("if"),
            vec![sym("<"), sym("k"), sym("lim16")],
            vec![
                sym("progn"),
                vec![sym("$@"), sym("$x2")],
                vec![sym("$@"), sym("$x3")],
                vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 16]]
            ]
        ],
        vec![sym("set!"), sym("y0"), vec![sym("vadd"), sym("y0"), sym("y1")]],
        vec![sym("set!"), sym("y2"), vec![sym("vadd"), sym("y2"), sym("y3")]],
        vec![sym("set!"), sym("y0"), vec![sym("vadd"), sym("y0"), sym("y2")]],
        vec![
            sym("while"),
            vec![sym("<="), vec![sym("+"), sym("k"), 4], sym("m")],
            vec![sym("$@"), sym("$x4")],
            vec![sym("$@"), sym("$x5")],
            vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 4]]
        ],
        vec![sym("$@"), sym("$x6")]
    ], vec![sym("$x0"), sym("$x1"), sym("$x2"), sym("$x3"), sym("$x4"), sym("$x5"), sym("$x6")], vec![
        xa_air_rt_w1d_simd_red_steps(vec![sym("y0"), sym("y1"), sym("y2"), sym("y3"), sym("y0"), sym("y1"), sym("y2"), sym("y3")], 0, st86, dot_p, f32_p, 4, None),
        xa_air_rt_w1d_simd_red_adv(dot_p, al_wrap((8 * st86))),
        xa_air_rt_w1d_simd_red_steps(vec![sym("y0"), sym("y1"), sym("y2"), sym("y3")], 0, st86, dot_p, f32_p, 4, None),
        xa_air_rt_w1d_simd_red_adv(dot_p, al_wrap((4 * st86))),
        xa_air_rt_w1d_simd_red_steps(vec![sym("y0")], 0, st86, dot_p, f32_p, 4, None),
        xa_air_rt_w1d_simd_red_adv(dot_p, st86),
        xa_air_rt_w1d_simd_red_tail(dot_p, f32_p, true)
    ]);
    let a64_binds = xa_air_rt_tmpl_s3(vec![
        vec![sym("$@"), sym("$x0")],
        vec![sym("$@"), sym("$x1")],
        vec![sym("k"), sym("i64"), 0],
        vec![sym("lim16"), sym("i64"), vec![sym("and"), sym("m"), -16]],
        vec![sym("$@"), sym("$x2")]
    ], vec![sym("$x0"), sym("$x1"), sym("$x2")], xa_air_rt_w1d_simd_vzero_binds(vec![sym("a0"), sym("b0"), sym("a1"), sym("b1"), sym("a2"), sym("b2"), sym("a3"), sym("b3")], 2, None), p_binds, r_bind);
    let a64_body = xa_air_rt_tmpl_subst(vec![
        vec![
            sym("while"),
            vec![sym("<"), sym("k"), sym("lim16")],
            vec![sym("$@"), sym("$x0")],
            vec![sym("$@"), sym("$x1")],
            vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 16]]
        ],
        vec![sym("set!"), sym("a0"), vec![sym("vadd"), sym("a0"), sym("a1")]],
        vec![sym("set!"), sym("b0"), vec![sym("vadd"), sym("b0"), sym("b1")]],
        vec![sym("set!"), sym("a2"), vec![sym("vadd"), sym("a2"), sym("a3")]],
        vec![sym("set!"), sym("b2"), vec![sym("vadd"), sym("b2"), sym("b3")]],
        vec![sym("set!"), sym("a0"), vec![sym("vadd"), sym("a0"), sym("a2")]],
        vec![sym("set!"), sym("b0"), vec![sym("vadd"), sym("b0"), sym("b2")]],
        vec![
            sym("while"),
            vec![sym("<="), vec![sym("+"), sym("k"), 4], sym("m")],
            vec![sym("$@"), sym("$x2")],
            vec![sym("$@"), sym("$x3")],
            vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 4]]
        ],
        vec![sym("$@"), sym("$x4")]
    ], vec![sym("$x0"), sym("$x1"), sym("$x2"), sym("$x3"), sym("$x4")], vec![
        xa_air_rt_w1d_simd_red_steps(vec![sym("a0"), sym("b0"), sym("a1"), sym("b1"), sym("a2"), sym("b2"), sym("a3"), sym("b3")], 0, sta64, dot_p, f32_p, 2, None),
        xa_air_rt_w1d_simd_red_adv(dot_p, al_wrap((8 * sta64))),
        xa_air_rt_w1d_simd_red_steps(vec![sym("a0"), sym("b0")], 0, sta64, dot_p, f32_p, 2, None),
        xa_air_rt_w1d_simd_red_adv(dot_p, al_wrap((2 * sta64))),
        xa_air_rt_w1d_simd_red_tail(dot_p, f32_p, None)
    ]);
    xa_air_rt_tmpl_s4(vec![
        sym("routine"),
        sym("$x0"),
        sym("$x1"),
        sym("->"),
        vec![sym("f64")],
        vec![sym("attrs"), sym("noguard")],
        vec![
            sym("impl"),
            vec![sym("x86-64"), cons(sym("let"), sym("$x2"))],
            vec![sym("aarch64"), cons(sym("let"), sym("$x3"))],
            vec![sym("portable"), vec![sym("ret"), vec![sym("f"), 0.0]]]
        ]
    ], vec![sym("$x0"), sym("$x1"), sym("$x2"), sym("$x3")], rname, params, cons(x86_binds, x86_body), cons(a64_binds, a64_body))
}

/// Emits SSE2 2-lane reduction step(s) for `rt_w1x_f64_sum_sse` and `rt_w1x_f64_dot_sse`.
// local
fn xa_air_rt_w1d_simd_sse_steps(accs: Val, off: Val, dot_p: Val, r: Val) -> Val {
    if accs.is_none() {
        reverse(r)
    } else {
        let a = head(accs);
        let rhs = if al_truthy(&(dot_p)) {
            xa_air_rt_tmpl_s2(vec![
                sym("vadd"),
                sym("$x0"),
                vec![
                    sym("vmul"),
                    vec![sym("vload"), vec![sym("vec"), sym("f64"), 2], sym("ca"), sym("$x1")],
                    vec![sym("vload"), vec![sym("vec"), sym("f64"), 2], sym("cb"), sym("$x1")]
                ]
            ], vec![sym("$x0"), sym("$x1")], a, off)
        } else {
            xa_air_rt_tmpl_s2(vec![
                sym("vadd"),
                sym("$x0"),
                vec![sym("vload"), vec![sym("vec"), sym("f64"), 2], sym("cur"), sym("$x1")]
            ], vec![sym("$x0"), sym("$x1")], a, off)
        };
        xa_air_rt_w1d_simd_sse_steps(tail(accs), al_wrap((off + 16)), dot_p, xa_air_rt_tmpl_s3(cons(vec![sym("set!"), sym("$x0"), sym("$x1")], sym("$x2")), vec![sym("$x0"), sym("$x1"), sym("$x2")], a, rhs, r))
    }
}

/// Parameterized builder for SSE2 4-accumulator f64 reduction kernels (`rt_w1x_f64_sum_sse` / `rt_w1x_f64_dot_sse`).
// local
fn xa_air_rt_w1d_simd_red_sse(rname: Val, dot_p: Val) -> Val {
    let params = if al_truthy(&(dot_p)) {
        vec![vec![sym("pa"), sym("ptr")], vec![sym("pb"), sym("ptr")], vec![sym("m"), sym("i64")]]
    } else {
        vec![vec![sym("p"), sym("ptr")], vec![sym("m"), sym("i64")]]
    };
    let p_binds = if al_truthy(&(dot_p)) {
        vec![vec![sym("ca"), sym("ptr"), sym("pa")], vec![sym("cb"), sym("ptr"), sym("pb")]]
    } else {
        vec![vec![sym("cur"), sym("ptr"), sym("p")]]
    };
    let binds = xa_air_rt_tmpl_s2(vec![
        vec![sym("$@"), sym("$x0")],
        vec![sym("$@"), sym("$x1")],
        vec![sym("k"), sym("i64"), 0],
        vec![sym("lim8"), sym("i64"), vec![sym("and"), sym("m"), -8]],
        vec![sym("res"), sym("f64"), vec![sym("f"), 0.0]]
    ], vec![sym("$x0"), sym("$x1")], xa_air_rt_w1d_simd_vzero_binds(vec![sym("x0"), sym("x1"), sym("x2"), sym("x3")], 2, None), p_binds);
    let sc_step = if al_truthy(&(dot_p)) {
        vec![
            sym("if"),
            vec![sym("<"), sym("k"), sym("m")],
            vec![
                sym("set!"),
                sym("res"),
                vec![
                    sym("fadd"),
                    sym("res"),
                    vec![
                        sym("fmul"),
                        vec![sym("load"), sym("f64"), sym("ca"), 0],
                        vec![sym("load"), sym("f64"), sym("cb"), 0]
                    ]
                ]
            ]
        ]
    } else {
        vec![
            sym("if"),
            vec![sym("<"), sym("k"), sym("m")],
            vec![
                sym("set!"),
                sym("res"),
                vec![sym("fadd"), sym("res"), vec![sym("load"), sym("f64"), sym("cur"), 0]]
            ]
        ]
    };
    xa_air_rt_tmpl_subst(vec![
        sym("routine"),
        sym("$x0"),
        sym("$x1"),
        sym("->"),
        vec![sym("f64")],
        vec![sym("attrs"), sym("noguard")],
        vec![
            sym("impl"),
            vec![
                sym("x86-64"),
                vec![
                    sym("let"),
                    sym("$x2"),
                    vec![
                        sym("while"),
                        vec![sym("<"), sym("k"), sym("lim8")],
                        vec![sym("$@"), sym("$x3")],
                        vec![sym("$@"), sym("$x4")],
                        vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 8]]
                    ],
                    vec![sym("set!"), sym("x0"), vec![sym("vadd"), sym("x0"), sym("x1")]],
                    vec![sym("set!"), sym("x2"), vec![sym("vadd"), sym("x2"), sym("x3")]],
                    vec![sym("set!"), sym("x0"), vec![sym("vadd"), sym("x0"), sym("x2")]],
                    vec![
                        sym("while"),
                        vec![sym("<="), vec![sym("+"), sym("k"), 2], sym("m")],
                        vec![sym("$@"), sym("$x5")],
                        vec![sym("$@"), sym("$x6")],
                        vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 2]]
                    ],
                    vec![
                        sym("set!"),
                        sym("res"),
                        vec![
                            sym("fadd"),
                            vec![sym("vget"), sym("f64"), sym("x0"), 0],
                            vec![sym("vget"), sym("f64"), sym("x0"), 1]
                        ]
                    ],
                    sym("$x7"),
                    vec![sym("ret"), sym("res")]
                ]
            ],
            vec![sym("portable"), vec![sym("ret"), vec![sym("f"), 0.0]]]
        ]
    ], vec![sym("$x0"), sym("$x1"), sym("$x2"), sym("$x3"), sym("$x4"), sym("$x5"), sym("$x6"), sym("$x7")], vec![
        rname,
        params,
        binds,
        xa_air_rt_w1d_simd_sse_steps(vec![sym("x0"), sym("x1"), sym("x2"), sym("x3")], 0, dot_p, None),
        xa_air_rt_w1d_simd_red_adv(dot_p, 64),
        xa_air_rt_w1d_simd_sse_steps(vec![sym("x0")], 0, dot_p, None),
        xa_air_rt_w1d_simd_red_adv(dot_p, 16),
        sc_step
    ])
}

/// Parts 1-6 of the register-resident SIMD kernel bundle: f64/f32 sum/dot (AVX2+NEON and SSE2) and f64 axpy.
// local
fn xa_air_rt_w1d_simd_part_01_06() -> Val {
    vec![xa_air_rt_w1d_simd_red_avx("rt_w1x_f64_sum_avx", None, None), xa_air_rt_w1d_simd_red_sse("rt_w1x_f64_sum_sse", None), xa_air_rt_w1d_simd_red_avx("rt_w1x_f64_dot_avx", true, None), xa_air_rt_w1d_simd_red_sse("rt_w1x_f64_dot_sse", true), vec![sym("routine"), "rt_w1x_f64_axpy_avx", vec![
        vec![sym("dp"), sym("i64")],
        vec![sym("px"), sym("i64")],
        vec![sym("py"), sym("i64")],
        vec![sym("nf"), sym("i64")],
        vec![sym("nu"), sym("i64")],
        vec![sym("sc"), sym("f64")],
        vec![sym("res"), sym("val")]
    ], sym("->"), vec![sym("val")], vec![sym("attrs"), sym("noguard")], vec![
        sym("impl"),
        vec![
            sym("x86-64"),
            vec![
                sym("let"),
                vec![
                    vec![sym("d"), sym("ptr"), vec![sym("i64->ptr"), sym("dp")]],
                    vec![sym("x"), sym("ptr"), vec![sym("i64->ptr"), sym("px")]],
                    vec![sym("y"), sym("ptr"), vec![sym("i64->ptr"), sym("py")]],
                    vec![
                        sym("vs"),
                        vec![sym("vec"), sym("f64"), 4],
                        vec![sym("vbcast"), vec![sym("vec"), sym("f64"), 4], sym("sc")]
                    ],
                    vec![sym("k"), sym("i64"), vec![sym("shr"), sym("nf"), 2]]
                ],
                vec![
                    sym("while"),
                    vec![sym(">"), sym("k"), 0],
                    vec![
                        sym("vstore"),
                        vec![sym("vec"), sym("f64"), 4],
                        sym("d"),
                        0,
                        vec![
                            sym("vfma"),
                            sym("vs"),
                            vec![sym("vload"), vec![sym("vec"), sym("f64"), 4], sym("x"), 0],
                            vec![sym("vload"), vec![sym("vec"), sym("f64"), 4], sym("y"), 0]
                        ]
                    ],
                    vec![
                        sym("vstore"),
                        vec![sym("vec"), sym("f64"), 4],
                        sym("d"),
                        32,
                        vec![
                            sym("vfma"),
                            sym("vs"),
                            vec![sym("vload"), vec![sym("vec"), sym("f64"), 4], sym("x"), 32],
                            vec![sym("vload"), vec![sym("vec"), sym("f64"), 4], sym("y"), 32]
                        ]
                    ],
                    vec![
                        sym("vstore"),
                        vec![sym("vec"), sym("f64"), 4],
                        sym("d"),
                        64,
                        vec![
                            sym("vfma"),
                            sym("vs"),
                            vec![sym("vload"), vec![sym("vec"), sym("f64"), 4], sym("x"), 64],
                            vec![sym("vload"), vec![sym("vec"), sym("f64"), 4], sym("y"), 64]
                        ]
                    ],
                    vec![
                        sym("vstore"),
                        vec![sym("vec"), sym("f64"), 4],
                        sym("d"),
                        96,
                        vec![
                            sym("vfma"),
                            sym("vs"),
                            vec![sym("vload"), vec![sym("vec"), sym("f64"), 4], sym("x"), 96],
                            vec![sym("vload"), vec![sym("vec"), sym("f64"), 4], sym("y"), 96]
                        ]
                    ],
                    vec![sym("set!"), sym("d"), vec![sym("ptr+"), sym("d"), 128]],
                    vec![sym("set!"), sym("x"), vec![sym("ptr+"), sym("x"), 128]],
                    vec![sym("set!"), sym("y"), vec![sym("ptr+"), sym("y"), 128]],
                    vec![sym("set!"), sym("k"), vec![sym("-"), sym("k"), 1]]
                ],
                vec![sym("set!"), sym("k"), vec![sym("and"), sym("nf"), 3]],
                vec![
                    sym("while"),
                    vec![sym(">"), sym("k"), 0],
                    vec![
                        sym("vstore"),
                        vec![sym("vec"), sym("f64"), 4],
                        sym("d"),
                        0,
                        vec![
                            sym("vfma"),
                            sym("vs"),
                            vec![sym("vload"), vec![sym("vec"), sym("f64"), 4], sym("x"), 0],
                            vec![sym("vload"), vec![sym("vec"), sym("f64"), 4], sym("y"), 0]
                        ]
                    ],
                    vec![sym("set!"), sym("d"), vec![sym("ptr+"), sym("d"), 32]],
                    vec![sym("set!"), sym("x"), vec![sym("ptr+"), sym("x"), 32]],
                    vec![sym("set!"), sym("y"), vec![sym("ptr+"), sym("y"), 32]],
                    vec![sym("set!"), sym("k"), vec![sym("-"), sym("k"), 1]]
                ],
                vec![sym("vzeroupper")],
                vec![sym("set!"), sym("k"), sym("nu")],
                vec![
                    sym("while"),
                    vec![sym(">"), sym("k"), 0],
                    vec![
                        sym("store"),
                        sym("f64"),
                        sym("d"),
                        0,
                        vec![
                            sym("fadd"),
                            vec![sym("fmul"), vec![sym("load"), sym("f64"), sym("x"), 0], sym("sc")],
                            vec![sym("load"), sym("f64"), sym("y"), 0]
                        ]
                    ],
                    vec![sym("set!"), sym("d"), vec![sym("ptr+"), sym("d"), 8]],
                    vec![sym("set!"), sym("x"), vec![sym("ptr+"), sym("x"), 8]],
                    vec![sym("set!"), sym("y"), vec![sym("ptr+"), sym("y"), 8]],
                    vec![sym("set!"), sym("k"), vec![sym("-"), sym("k"), 1]]
                ],
                vec![sym("ret"), sym("res")]
            ]
        ],
        vec![
            sym("aarch64"),
            vec![
                sym("let"),
                vec![
                    vec![sym("d"), sym("ptr"), vec![sym("i64->ptr"), sym("dp")]],
                    vec![sym("x"), sym("ptr"), vec![sym("i64->ptr"), sym("px")]],
                    vec![sym("y"), sym("ptr"), vec![sym("i64->ptr"), sym("py")]],
                    vec![
                        sym("vs"),
                        vec![sym("vec"), sym("f64"), 2],
                        vec![sym("vbcast"), vec![sym("vec"), sym("f64"), 2], sym("sc")]
                    ],
                    vec![sym("k"), sym("i64"), sym("nf")]
                ],
                vec![
                    sym("while"),
                    vec![sym(">"), sym("k"), 0],
                    vec![
                        sym("let*"),
                        vec![
                            vec![
                                sym("y0"),
                                vec![sym("vec"), sym("f64"), 2],
                                vec![sym("vload"), vec![sym("vec"), sym("f64"), 2], sym("y"), 0]
                            ],
                            vec![
                                sym("y1"),
                                vec![sym("vec"), sym("f64"), 2],
                                vec![sym("vload"), vec![sym("vec"), sym("f64"), 2], sym("y"), 16]
                            ],
                            vec![
                                sym("x0"),
                                vec![sym("vec"), sym("f64"), 2],
                                vec![sym("vload"), vec![sym("vec"), sym("f64"), 2], sym("x"), 0]
                            ],
                            vec![
                                sym("x1"),
                                vec![sym("vec"), sym("f64"), 2],
                                vec![sym("vload"), vec![sym("vec"), sym("f64"), 2], sym("x"), 16]
                            ],
                            vec![sym("r0"), vec![sym("vec"), sym("f64"), 2], vec![sym("vfma"), sym("vs"), sym("x0"), sym("y0")]],
                            vec![sym("r1"), vec![sym("vec"), sym("f64"), 2], vec![sym("vfma"), sym("vs"), sym("x1"), sym("y1")]]
                        ],
                        vec![sym("vstore"), vec![sym("vec"), sym("f64"), 2], sym("d"), 0, sym("r0")],
                        vec![sym("vstore"), vec![sym("vec"), sym("f64"), 2], sym("d"), 16, sym("r1")]
                    ],
                    vec![sym("set!"), sym("d"), vec![sym("ptr+"), sym("d"), 32]],
                    vec![sym("set!"), sym("x"), vec![sym("ptr+"), sym("x"), 32]],
                    vec![sym("set!"), sym("y"), vec![sym("ptr+"), sym("y"), 32]],
                    vec![sym("set!"), sym("k"), vec![sym("-"), sym("k"), 1]]
                ],
                vec![sym("set!"), sym("k"), sym("nu")],
                vec![
                    sym("while"),
                    vec![sym(">"), sym("k"), 0],
                    vec![
                        sym("store"),
                        sym("f64"),
                        sym("d"),
                        0,
                        vec![
                            sym("fadd"),
                            vec![sym("fmul"), vec![sym("load"), sym("f64"), sym("x"), 0], sym("sc")],
                            vec![sym("load"), sym("f64"), sym("y"), 0]
                        ]
                    ],
                    vec![sym("set!"), sym("d"), vec![sym("ptr+"), sym("d"), 8]],
                    vec![sym("set!"), sym("x"), vec![sym("ptr+"), sym("x"), 8]],
                    vec![sym("set!"), sym("y"), vec![sym("ptr+"), sym("y"), 8]],
                    vec![sym("set!"), sym("k"), vec![sym("-"), sym("k"), 1]]
                ],
                vec![sym("ret"), sym("res")]
            ]
        ],
        vec![sym("portable"), vec![sym("ret"), sym("res")]]
    ]], vec![
        sym("routine"),
        "rt_w1x_f64_axpy_sse",
        vec![
            vec![sym("dp"), sym("i64")],
            vec![sym("px"), sym("i64")],
            vec![sym("py"), sym("i64")],
            vec![sym("nu"), sym("i64")],
            vec![sym("sc"), sym("f64")],
            vec![sym("res"), sym("val")]
        ],
        sym("->"),
        vec![sym("val")],
        vec![sym("attrs"), sym("noguard")],
        vec![
            sym("impl"),
            vec![
                sym("x86-64"),
                vec![
                    sym("let"),
                    vec![
                        vec![sym("d"), sym("ptr"), vec![sym("i64->ptr"), sym("dp")]],
                        vec![sym("x"), sym("ptr"), vec![sym("i64->ptr"), sym("px")]],
                        vec![sym("y"), sym("ptr"), vec![sym("i64->ptr"), sym("py")]],
                        vec![
                            sym("vs"),
                            vec![sym("vec"), sym("f64"), 2],
                            vec![sym("vbcast"), vec![sym("vec"), sym("f64"), 2], sym("sc")]
                        ],
                        vec![sym("k"), sym("i64"), vec![sym("shr"), sym("nu"), 1]]
                    ],
                    vec![
                        sym("while"),
                        vec![sym(">"), sym("k"), 0],
                        vec![
                            sym("vstore"),
                            vec![sym("vec"), sym("f64"), 2],
                            sym("d"),
                            0,
                            vec![
                                sym("vadd"),
                                vec![sym("vmul"), vec![sym("vload"), vec![sym("vec"), sym("f64"), 2], sym("x"), 0], sym("vs")],
                                vec![sym("vload"), vec![sym("vec"), sym("f64"), 2], sym("y"), 0]
                            ]
                        ],
                        vec![sym("set!"), sym("d"), vec![sym("ptr+"), sym("d"), 16]],
                        vec![sym("set!"), sym("x"), vec![sym("ptr+"), sym("x"), 16]],
                        vec![sym("set!"), sym("y"), vec![sym("ptr+"), sym("y"), 16]],
                        vec![sym("set!"), sym("k"), vec![sym("-"), sym("k"), 1]]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("!="), vec![sym("and"), sym("nu"), 1], 0],
                        vec![
                            sym("store"),
                            sym("f64"),
                            sym("d"),
                            0,
                            vec![
                                sym("fadd"),
                                vec![sym("fmul"), vec![sym("load"), sym("f64"), sym("x"), 0], sym("sc")],
                                vec![sym("load"), sym("f64"), sym("y"), 0]
                            ]
                        ]
                    ],
                    vec![sym("ret"), sym("res")]
                ]
            ],
            vec![sym("portable"), vec![sym("ret"), sym("res")]]
        ]
    ], xa_air_rt_w1d_simd_red_avx("rt_w1x_f32_sum_avx", None, true), xa_air_rt_w1d_simd_red_avx("rt_w1x_f32_dot_avx", true, true)]
}

/// Part 7 of the register-resident SIMD kernel bundle assembled by xa-air-rt-w1d-x64-simd-routines:
/// `rt_w1x_i32_sum_avx` .. `rt_w1x_find_byte_avx` (3 routines), verbatim in template order.
// local
fn xa_air_rt_w1d_simd_part_07() -> Val {
    vec![vec![sym("routine"), "rt_w1x_i32_sum_avx", vec![vec![sym("p"), sym("i64")], vec![sym("n"), sym("i64")]], sym("->"), vec![sym("i64")], vec![sym("attrs"), sym("noguard")], vec![
        sym("impl"),
        vec![
            sym("x86-64"),
            vec![
                sym("let"),
                vec![
                    vec![
                        sym("s0"),
                        vec![sym("vec"), sym("i64"), 4],
                        vec![sym("vzero"), vec![sym("vec"), sym("i64"), 4]]
                    ],
                    vec![
                        sym("s1"),
                        vec![sym("vec"), sym("i64"), 4],
                        vec![sym("vzero"), vec![sym("vec"), sym("i64"), 4]]
                    ],
                    vec![
                        sym("s2"),
                        vec![sym("vec"), sym("i64"), 4],
                        vec![sym("vzero"), vec![sym("vec"), sym("i64"), 4]]
                    ],
                    vec![
                        sym("s3"),
                        vec![sym("vec"), sym("i64"), 4],
                        vec![sym("vzero"), vec![sym("vec"), sym("i64"), 4]]
                    ],
                    vec![sym("c"), sym("ptr"), vec![sym("i64->ptr"), sym("p")]],
                    vec![sym("k"), sym("i64"), vec![sym("shr"), sym("n"), 4]],
                    vec![sym("buf"), sym("ptr"), vec![sym("alloca"), 32]],
                    vec![sym("s"), sym("i64"), 0]
                ],
                vec![
                    sym("while"),
                    vec![sym(">"), sym("k"), 0],
                    vec![
                        sym("set!"),
                        sym("s0"),
                        vec![
                            sym("vadd"),
                            sym("s0"),
                            vec![
                                sym("vwiden"),
                                vec![sym("vec"), sym("i64"), 4],
                                vec![sym("vload"), vec![sym("vec"), sym("i32"), 4], sym("c"), 0]
                            ]
                        ]
                    ],
                    vec![
                        sym("set!"),
                        sym("s1"),
                        vec![
                            sym("vadd"),
                            sym("s1"),
                            vec![
                                sym("vwiden"),
                                vec![sym("vec"), sym("i64"), 4],
                                vec![sym("vload"), vec![sym("vec"), sym("i32"), 4], sym("c"), 16]
                            ]
                        ]
                    ],
                    vec![
                        sym("set!"),
                        sym("s2"),
                        vec![
                            sym("vadd"),
                            sym("s2"),
                            vec![
                                sym("vwiden"),
                                vec![sym("vec"), sym("i64"), 4],
                                vec![sym("vload"), vec![sym("vec"), sym("i32"), 4], sym("c"), 32]
                            ]
                        ]
                    ],
                    vec![
                        sym("set!"),
                        sym("s3"),
                        vec![
                            sym("vadd"),
                            sym("s3"),
                            vec![
                                sym("vwiden"),
                                vec![sym("vec"), sym("i64"), 4],
                                vec![sym("vload"), vec![sym("vec"), sym("i32"), 4], sym("c"), 48]
                            ]
                        ]
                    ],
                    vec![sym("set!"), sym("c"), vec![sym("ptr+"), sym("c"), 64]],
                    vec![sym("set!"), sym("k"), vec![sym("-"), sym("k"), 1]]
                ],
                vec![sym("set!"), sym("k"), vec![sym("and"), vec![sym("shr"), sym("n"), 2], 3]],
                vec![
                    sym("while"),
                    vec![sym(">"), sym("k"), 0],
                    vec![
                        sym("set!"),
                        sym("s0"),
                        vec![
                            sym("vadd"),
                            sym("s0"),
                            vec![
                                sym("vwiden"),
                                vec![sym("vec"), sym("i64"), 4],
                                vec![sym("vload"), vec![sym("vec"), sym("i32"), 4], sym("c"), 0]
                            ]
                        ]
                    ],
                    vec![sym("set!"), sym("c"), vec![sym("ptr+"), sym("c"), 16]],
                    vec![sym("set!"), sym("k"), vec![sym("-"), sym("k"), 1]]
                ],
                vec![
                    sym("vstore"),
                    vec![sym("vec"), sym("i64"), 4],
                    sym("buf"),
                    0,
                    vec![sym("vadd"), vec![sym("vadd"), sym("s0"), sym("s1")], vec![sym("vadd"), sym("s2"), sym("s3")]]
                ],
                vec![sym("vzeroupper")],
                vec![
                    sym("set!"),
                    sym("s"),
                    vec![
                        sym("+"),
                        vec![
                            sym("+"),
                            vec![sym("load"), sym("i64"), sym("buf"), 0],
                            vec![sym("load"), sym("i64"), sym("buf"), 8]
                        ],
                        vec![
                            sym("+"),
                            vec![sym("load"), sym("i64"), sym("buf"), 16],
                            vec![sym("load"), sym("i64"), sym("buf"), 24]
                        ]
                    ]
                ],
                vec![sym("set!"), sym("k"), vec![sym("and"), sym("n"), 3]],
                vec![
                    sym("while"),
                    vec![sym(">"), sym("k"), 0],
                    vec![
                        sym("set!"),
                        sym("s"),
                        vec![sym("+"), sym("s"), vec![sym("sext"), sym("i64"), vec![sym("load"), sym("i32"), sym("c"), 0]]]
                    ],
                    vec![sym("set!"), sym("c"), vec![sym("ptr+"), sym("c"), 4]],
                    vec![sym("set!"), sym("k"), vec![sym("-"), sym("k"), 1]]
                ],
                vec![sym("ret"), sym("s")]
            ]
        ],
        vec![
            sym("aarch64"),
            vec![
                sym("let"),
                vec![
                    vec![
                        sym("s0"),
                        vec![sym("vec"), sym("i64"), 2],
                        vec![sym("vzero"), vec![sym("vec"), sym("i64"), 2]]
                    ],
                    vec![
                        sym("s1"),
                        vec![sym("vec"), sym("i64"), 2],
                        vec![sym("vzero"), vec![sym("vec"), sym("i64"), 2]]
                    ],
                    vec![
                        sym("s2"),
                        vec![sym("vec"), sym("i64"), 2],
                        vec![sym("vzero"), vec![sym("vec"), sym("i64"), 2]]
                    ],
                    vec![
                        sym("s3"),
                        vec![sym("vec"), sym("i64"), 2],
                        vec![sym("vzero"), vec![sym("vec"), sym("i64"), 2]]
                    ],
                    vec![sym("c"), sym("ptr"), vec![sym("i64->ptr"), sym("p")]],
                    vec![sym("k"), sym("i64"), vec![sym("shr"), sym("n"), 3]],
                    vec![sym("s"), sym("i64"), 0]
                ],
                vec![
                    sym("while"),
                    vec![sym(">"), sym("k"), 0],
                    vec![
                        sym("set!"),
                        sym("s0"),
                        vec![
                            sym("vadd"),
                            sym("s0"),
                            vec![
                                sym("vwiden"),
                                vec![sym("vec"), sym("i64"), 2],
                                vec![sym("vload"), vec![sym("vec"), sym("i32"), 2], sym("c"), 0]
                            ]
                        ]
                    ],
                    vec![
                        sym("set!"),
                        sym("s1"),
                        vec![
                            sym("vadd"),
                            sym("s1"),
                            vec![
                                sym("vwiden"),
                                vec![sym("vec"), sym("i64"), 2],
                                vec![sym("vload"), vec![sym("vec"), sym("i32"), 2], sym("c"), 8]
                            ]
                        ]
                    ],
                    vec![
                        sym("set!"),
                        sym("s2"),
                        vec![
                            sym("vadd"),
                            sym("s2"),
                            vec![
                                sym("vwiden"),
                                vec![sym("vec"), sym("i64"), 2],
                                vec![sym("vload"), vec![sym("vec"), sym("i32"), 2], sym("c"), 16]
                            ]
                        ]
                    ],
                    vec![
                        sym("set!"),
                        sym("s3"),
                        vec![
                            sym("vadd"),
                            sym("s3"),
                            vec![
                                sym("vwiden"),
                                vec![sym("vec"), sym("i64"), 2],
                                vec![sym("vload"), vec![sym("vec"), sym("i32"), 2], sym("c"), 24]
                            ]
                        ]
                    ],
                    vec![sym("set!"), sym("c"), vec![sym("ptr+"), sym("c"), 32]],
                    vec![sym("set!"), sym("k"), vec![sym("-"), sym("k"), 1]]
                ],
                vec![
                    sym("set!"),
                    sym("s"),
                    vec![
                        sym("vred"),
                        sym("add"),
                        vec![sym("vadd"), vec![sym("vadd"), sym("s0"), sym("s1")], vec![sym("vadd"), sym("s2"), sym("s3")]]
                    ]
                ],
                vec![sym("set!"), sym("k"), vec![sym("and"), sym("n"), 7]],
                vec![
                    sym("while"),
                    vec![sym(">"), sym("k"), 0],
                    vec![
                        sym("set!"),
                        sym("s"),
                        vec![sym("+"), sym("s"), vec![sym("sext"), sym("i64"), vec![sym("load"), sym("i32"), sym("c"), 0]]]
                    ],
                    vec![sym("set!"), sym("c"), vec![sym("ptr+"), sym("c"), 4]],
                    vec![sym("set!"), sym("k"), vec![sym("-"), sym("k"), 1]]
                ],
                vec![sym("ret"), sym("s")]
            ]
        ],
        vec![sym("portable"), vec![sym("ret"), 0]]
    ]], vec![sym("routine"), "rt_w1x_eq_bytes", vec![
        vec![sym("pa"), sym("i64")],
        vec![sym("n"), sym("i64")],
        vec![sym("pb"), sym("i64")],
        vec![sym("lb"), sym("i64")]
    ], sym("->"), vec![sym("i64")], vec![sym("attrs"), sym("noguard")], vec![sym("impl"), vec![
        sym("x86-64"),
        vec![sym("if"), vec![sym("!="), sym("n"), sym("lb")], vec![sym("ret"), 0]],
        vec![sym("if"), vec![sym("=="), sym("pa"), sym("pb")], vec![sym("ret"), 1]],
        vec![
            sym("if"),
            vec![sym(">="), sym("n"), 16],
            vec![
                sym("let"),
                vec![
                    vec![sym("a"), sym("ptr"), vec![sym("i64->ptr"), sym("pa")]],
                    vec![sym("b"), sym("ptr"), vec![sym("i64->ptr"), sym("pb")]]
                ],
                vec![
                    sym("if"),
                    vec![sym("<="), sym("n"), 32],
                    vec![
                        sym("ret"),
                        vec![
                            sym("select"),
                            vec![
                                sym("=="),
                                vec![
                                    sym("and"),
                                    vec![
                                        sym("vmask"),
                                        vec![
                                            sym("veq"),
                                            vec![sym("vload"), vec![sym("vec"), sym("i8"), 16], sym("a"), 0],
                                            vec![sym("vload"), vec![sym("vec"), sym("i8"), 16], sym("b"), 0]
                                        ]
                                    ],
                                    vec![
                                        sym("vmask"),
                                        vec![
                                            sym("veq"),
                                            vec![sym("vload"), vec![sym("vec"), sym("i8"), 16], sym("a"), vec![sym("-"), sym("n"), 16]],
                                            vec![sym("vload"), vec![sym("vec"), sym("i8"), 16], sym("b"), vec![sym("-"), sym("n"), 16]]
                                        ]
                                    ]
                                ],
                                65535
                            ],
                            1,
                            0
                        ]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("and"),
                        vec![sym(">="), sym("n"), 64],
                        vec![
                            sym("!="),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_has_avx2_fma"]], 0],
                            0
                        ]
                    ],
                    vec![sym("tailcall"), "rt_w1x_eq_bytes_avx", sym("pa"), sym("pb"), sym("n")]
                ],
                vec![
                    sym("let"),
                    vec![
                        vec![sym("a0"), sym("ptr"), sym("a")],
                        vec![sym("b0"), sym("ptr"), sym("b")],
                        vec![sym("k"), sym("i64"), vec![sym("shr"), vec![sym("-"), sym("n"), 1], 5]]
                    ],
                    vec![
                        sym("if"),
                        vec![
                            sym("!="),
                            vec![
                                sym("and"),
                                vec![
                                    sym("vmask"),
                                    vec![
                                        sym("veq"),
                                        vec![sym("vload"), vec![sym("vec"), sym("i8"), 16], sym("a"), vec![sym("-"), sym("n"), 32]],
                                        vec![sym("vload"), vec![sym("vec"), sym("i8"), 16], sym("b"), vec![sym("-"), sym("n"), 32]]
                                    ]
                                ],
                                vec![
                                    sym("vmask"),
                                    vec![
                                        sym("veq"),
                                        vec![sym("vload"), vec![sym("vec"), sym("i8"), 16], sym("a"), vec![sym("-"), sym("n"), 16]],
                                        vec![sym("vload"), vec![sym("vec"), sym("i8"), 16], sym("b"), vec![sym("-"), sym("n"), 16]]
                                    ]
                                ]
                            ],
                            65535
                        ],
                        vec![sym("ret"), 0]
                    ],
                    vec![
                        sym("while"),
                        vec![sym(">"), sym("k"), 0],
                        vec![
                            sym("if"),
                            vec![
                                sym("!="),
                                vec![
                                    sym("and"),
                                    vec![
                                        sym("vmask"),
                                        vec![
                                            sym("veq"),
                                            vec![sym("vload"), vec![sym("vec"), sym("i8"), 16], sym("a"), 0],
                                            vec![sym("vload"), vec![sym("vec"), sym("i8"), 16], sym("b"), 0]
                                        ]
                                    ],
                                    vec![
                                        sym("vmask"),
                                        vec![
                                            sym("veq"),
                                            vec![sym("vload"), vec![sym("vec"), sym("i8"), 16], sym("a"), 16],
                                            vec![sym("vload"), vec![sym("vec"), sym("i8"), 16], sym("b"), 16]
                                        ]
                                    ]
                                ],
                                65535
                            ],
                            vec![sym("ret"), 0]
                        ],
                        vec![sym("set!"), sym("a"), vec![sym("ptr+"), sym("a"), 32]],
                        vec![sym("set!"), sym("b"), vec![sym("ptr+"), sym("b"), 32]],
                        vec![sym("set!"), sym("k"), vec![sym("-"), sym("k"), 1]]
                    ],
                    vec![sym("ret"), 1]
                ]
            ]
        ],
        vec![
            sym("let"),
            vec![
                vec![sym("a"), sym("ptr"), vec![sym("i64->ptr"), sym("pa")]],
                vec![sym("b"), sym("ptr"), vec![sym("i64->ptr"), sym("pb")]]
            ],
            vec![
                sym("if"),
                vec![sym(">="), sym("n"), 8],
                vec![
                    sym("ret"),
                    vec![
                        sym("select"),
                        vec![
                            sym("=="),
                            vec![
                                sym("or"),
                                vec![
                                    sym("xor"),
                                    vec![sym("load"), sym("i64"), sym("a"), 0],
                                    vec![sym("load"), sym("i64"), sym("b"), 0]
                                ],
                                vec![
                                    sym("xor"),
                                    vec![sym("load"), sym("i64"), sym("a"), vec![sym("-"), sym("n"), 8]],
                                    vec![sym("load"), sym("i64"), sym("b"), vec![sym("-"), sym("n"), 8]]
                                ]
                            ],
                            0
                        ],
                        1,
                        0
                    ]
                ]
            ],
            vec![
                sym("if"),
                vec![sym(">="), sym("n"), 4],
                vec![
                    sym("ret"),
                    vec![
                        sym("select"),
                        vec![
                            sym("=="),
                            vec![
                                sym("or"),
                                vec![
                                    sym("xor"),
                                    vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), sym("a"), 0]],
                                    vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), sym("b"), 0]]
                                ],
                                vec![
                                    sym("xor"),
                                    vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), sym("a"), vec![sym("-"), sym("n"), 4]]],
                                    vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), sym("b"), vec![sym("-"), sym("n"), 4]]]
                                ]
                            ],
                            0
                        ],
                        1,
                        0
                    ]
                ]
            ],
            vec![
                sym("if"),
                vec![sym(">="), sym("n"), 2],
                vec![
                    sym("ret"),
                    vec![
                        sym("select"),
                        vec![
                            sym("=="),
                            vec![
                                sym("or"),
                                vec![
                                    sym("xor"),
                                    vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i16"), sym("a"), 0]],
                                    vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i16"), sym("b"), 0]]
                                ],
                                vec![
                                    sym("xor"),
                                    vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i16"), sym("a"), vec![sym("-"), sym("n"), 2]]],
                                    vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i16"), sym("b"), vec![sym("-"), sym("n"), 2]]]
                                ]
                            ],
                            0
                        ],
                        1,
                        0
                    ]
                ]
            ],
            vec![
                sym("if"),
                vec![sym("=="), sym("n"), 1],
                vec![
                    sym("ret"),
                    vec![
                        sym("select"),
                        vec![
                            sym("=="),
                            vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("a"), 0]],
                            vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("b"), 0]]
                        ],
                        1,
                        0
                    ]
                ]
            ],
            vec![sym("ret"), 1]
        ]
    ], vec![sym("portable"), vec![sym("ret"), 0]]]]]
}

/// Part 7b of the register-resident SIMD kernel bundle assembled by xa-air-rt-w1d-x64-simd-routines:
/// `rt_w1x_find_byte_avx`, verbatim in template order.
// local
fn xa_air_rt_w1d_simd_part_07b() -> Val {
    vec![vec![sym("routine"), "rt_w1x_find_byte_avx", vec![
        vec![sym("sp"), sym("ptr")],
        vec![sym("start"), sym("i64")],
        vec![sym("slen"), sym("i64")],
        vec![sym("target"), sym("i64")]
    ], sym("->"), vec![sym("val")], vec![sym("attrs"), sym("noguard")], vec![sym("impl"), vec![sym("x86-64"), vec![
        sym("let*"),
        vec![
            vec![
                sym("tv"),
                vec![sym("vec"), sym("i8"), 32],
                vec![sym("vbcast"), vec![sym("vec"), sym("i8"), 32], sym("target")]
            ],
            vec![sym("cur"), sym("ptr"), vec![sym("ptr+"), sym("sp"), sym("start")]],
            vec![
                sym("m0"),
                sym("i64"),
                vec![
                    sym("vmask"),
                    vec![sym("veq"), vec![sym("vload"), vec![sym("vec"), sym("i8"), 32], sym("cur"), 0], sym("tv")]
                ]
            ]
        ],
        vec![
            sym("if"),
            vec![sym("!="), sym("m0"), 0],
            vec![
                sym("progn"),
                vec![sym("vzeroupper")],
                vec![
                    sym("ret"),
                    vec![
                        sym("fix-word"),
                        vec![sym("shl"), vec![sym("+"), sym("start"), vec![sym("ctz"), sym("m0")]], 3]
                    ]
                ]
            ]
        ],
        vec![
            sym("let"),
            vec![
                vec![
                    sym("m1"),
                    sym("i64"),
                    vec![
                        sym("vmask"),
                        vec![sym("veq"), vec![sym("vload"), vec![sym("vec"), sym("i8"), 32], sym("cur"), 32], sym("tv")]
                    ]
                ]
            ],
            vec![
                sym("if"),
                vec![sym("!="), sym("m1"), 0],
                vec![
                    sym("progn"),
                    vec![sym("vzeroupper")],
                    vec![
                        sym("ret"),
                        vec![
                            sym("fix-word"),
                            vec![sym("shl"), vec![sym("+"), vec![sym("+"), sym("start"), 32], vec![sym("ctz"), sym("m1")]], 3]
                        ]
                    ]
                ]
            ]
        ],
        vec![sym("set!"), sym("cur"), vec![sym("ptr+"), sym("cur"), 64]],
        vec![
            sym("if"),
            vec![sym("<="), vec![sym("+"), sym("start"), 96], sym("slen")],
            vec![
                sym("let"),
                vec![
                    vec![
                        sym("m2"),
                        sym("i64"),
                        vec![
                            sym("vmask"),
                            vec![sym("veq"), vec![sym("vload"), vec![sym("vec"), sym("i8"), 32], sym("cur"), 0], sym("tv")]
                        ]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), sym("m2"), 0],
                    vec![
                        sym("progn"),
                        vec![sym("vzeroupper")],
                        vec![
                            sym("ret"),
                            vec![
                                sym("fix-word"),
                                vec![sym("shl"), vec![sym("+"), vec![sym("+"), sym("start"), 64], vec![sym("ctz"), sym("m2")]], 3]
                            ]
                        ]
                    ]
                ],
                vec![sym("set!"), sym("cur"), vec![sym("ptr+"), sym("cur"), 32]]
            ]
        ],
        vec![
            sym("let"),
            vec![
                vec![
                    sym("k"),
                    sym("i64"),
                    vec![
                        sym("shr"),
                        vec![
                            sym("-"),
                            sym("slen"),
                            vec![sym("-"), vec![sym("ptr->i64"), sym("cur")], vec![sym("ptr->i64"), sym("sp")]]
                        ],
                        7
                    ]
                ]
            ],
            vec![
                sym("while"),
                vec![sym(">"), sym("k"), 0],
                vec![
                    sym("let*"),
                    vec![
                        vec![
                            sym("e01"),
                            vec![sym("vec"), sym("i8"), 32],
                            vec![
                                sym("vor"),
                                vec![sym("veq"), vec![sym("vload"), vec![sym("vec"), sym("i8"), 32], sym("cur"), 0], sym("tv")],
                                vec![sym("veq"), vec![sym("vload"), vec![sym("vec"), sym("i8"), 32], sym("cur"), 32], sym("tv")]
                            ]
                        ],
                        vec![
                            sym("e23"),
                            vec![sym("vec"), sym("i8"), 32],
                            vec![
                                sym("vor"),
                                vec![sym("veq"), vec![sym("vload"), vec![sym("vec"), sym("i8"), 32], sym("cur"), 64], sym("tv")],
                                vec![sym("veq"), vec![sym("vload"), vec![sym("vec"), sym("i8"), 32], sym("cur"), 96], sym("tv")]
                            ]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("!="), vec![sym("vmask"), vec![sym("vor"), sym("e01"), sym("e23")]], 0],
                        vec![
                            sym("progn"),
                            vec![
                                sym("if"),
                                vec![sym("=="), vec![sym("vmask"), sym("e01")], 0],
                                vec![sym("set!"), sym("cur"), vec![sym("ptr+"), sym("cur"), 64]]
                            ],
                            vec![sym("break")]
                        ]
                    ]
                ],
                vec![sym("set!"), sym("cur"), vec![sym("ptr+"), sym("cur"), 128]],
                vec![sym("set!"), sym("k"), vec![sym("-"), sym("k"), 1]]
            ]
        ],
        vec![
            sym("let"),
            vec![
                vec![
                    sym("pos"),
                    sym("i64"),
                    vec![sym("-"), vec![sym("ptr->i64"), sym("cur")], vec![sym("ptr->i64"), sym("sp")]]
                ]
            ],
            vec![
                sym("while"),
                vec![sym("<="), vec![sym("+"), sym("pos"), 32], sym("slen")],
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("m"),
                            sym("i64"),
                            vec![
                                sym("vmask"),
                                vec![
                                    sym("veq"),
                                    vec![sym("vload"), vec![sym("vec"), sym("i8"), 32], sym("sp"), sym("pos")],
                                    sym("tv")
                                ]
                            ]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("!="), sym("m"), 0],
                        vec![
                            sym("progn"),
                            vec![sym("vzeroupper")],
                            vec![
                                sym("ret"),
                                vec![sym("fix-word"), vec![sym("shl"), vec![sym("+"), sym("pos"), vec![sym("ctz"), sym("m")]], 3]]
                            ]
                        ]
                    ]
                ],
                vec![sym("set!"), sym("pos"), vec![sym("+"), sym("pos"), 32]]
            ],
            vec![
                sym("if"),
                vec![sym("<"), sym("pos"), sym("slen")],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("last"), sym("i64"), vec![sym("-"), sym("slen"), 32]],
                        vec![
                            sym("hm"),
                            sym("ptr"),
                            vec![sym("i64->ptr"), vec![sym("val->i64"), vec![sym("data"), "rt_d_simd_hmask"]]]
                        ],
                        vec![
                            sym("m"),
                            sym("i64"),
                            vec![
                                sym("and"),
                                vec![
                                    sym("vmask"),
                                    vec![
                                        sym("veq"),
                                        vec![sym("vload"), vec![sym("vec"), sym("i8"), 32], sym("sp"), sym("last")],
                                        sym("tv")
                                    ]
                                ],
                                vec![
                                    sym("load"),
                                    sym("i64"),
                                    sym("hm"),
                                    vec![sym("shl"), vec![sym("-"), sym("pos"), sym("last")], 3]
                                ]
                            ]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("!="), sym("m"), 0],
                        vec![
                            sym("progn"),
                            vec![sym("vzeroupper")],
                            vec![
                                sym("ret"),
                                vec![sym("fix-word"), vec![sym("shl"), vec![sym("+"), sym("last"), vec![sym("ctz"), sym("m")]], 3]]
                            ]
                        ]
                    ]
                ]
            ],
            vec![sym("vzeroupper")],
            vec![sym("ret"), vec![sym("i64->val"), -8]]
        ]
    ]], vec![sym("portable"), vec![sym("ret"), vec![sym("i64->val"), -8]]]]], vec![
        sym("routine"),
        "rt_w1x_find_non_ascii_avx",
        vec![vec![sym("sp"), sym("ptr")], vec![sym("pos"), sym("i64")], vec![sym("n"), sym("i64")]],
        sym("->"),
        vec![sym("val")],
        vec![sym("attrs"), sym("noguard")],
        vec![
            sym("impl"),
            vec![
                sym("x86-64"),
                vec![
                    sym("while"),
                    vec![sym("<="), vec![sym("+"), sym("pos"), 128], sym("n")],
                    vec![
                        sym("let*"),
                        vec![
                            vec![
                                sym("v01"),
                                vec![sym("vec"), sym("i8"), 32],
                                vec![
                                    sym("vor"),
                                    vec![sym("vload"), vec![sym("vec"), sym("i8"), 32], sym("sp"), sym("pos")],
                                    vec![sym("vload"), vec![sym("vec"), sym("i8"), 32], sym("sp"), vec![sym("+"), sym("pos"), 32]]
                                ]
                            ],
                            vec![
                                sym("v23"),
                                vec![sym("vec"), sym("i8"), 32],
                                vec![
                                    sym("vor"),
                                    vec![sym("vload"), vec![sym("vec"), sym("i8"), 32], sym("sp"), vec![sym("+"), sym("pos"), 64]],
                                    vec![sym("vload"), vec![sym("vec"), sym("i8"), 32], sym("sp"), vec![sym("+"), sym("pos"), 96]]
                                ]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("!="), vec![sym("vmask"), vec![sym("vor"), sym("v01"), sym("v23")]], 0],
                            vec![
                                sym("progn"),
                                vec![
                                    sym("if"),
                                    vec![sym("=="), vec![sym("vmask"), sym("v01")], 0],
                                    vec![sym("set!"), sym("pos"), vec![sym("+"), sym("pos"), 64]]
                                ],
                                vec![sym("break")]
                            ]
                        ]
                    ],
                    vec![sym("set!"), sym("pos"), vec![sym("+"), sym("pos"), 128]]
                ],
                vec![
                    sym("while"),
                    vec![sym("<="), vec![sym("+"), sym("pos"), 32], sym("n")],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("m"),
                                sym("i64"),
                                vec![sym("vmask"), vec![sym("vload"), vec![sym("vec"), sym("i8"), 32], sym("sp"), sym("pos")]]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("!="), sym("m"), 0],
                            vec![
                                sym("progn"),
                                vec![sym("vzeroupper")],
                                vec![
                                    sym("ret"),
                                    vec![sym("fix-word"), vec![sym("shl"), vec![sym("+"), sym("pos"), vec![sym("ctz"), sym("m")]], 3]]
                                ]
                            ]
                        ]
                    ],
                    vec![sym("set!"), sym("pos"), vec![sym("+"), sym("pos"), 32]]
                ],
                vec![
                    sym("if"),
                    vec![sym("<"), sym("pos"), sym("n")],
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("last"), sym("i64"), vec![sym("-"), sym("n"), 32]],
                            vec![
                                sym("m"),
                                sym("i64"),
                                vec![
                                    sym("shr"),
                                    vec![sym("vmask"), vec![sym("vload"), vec![sym("vec"), sym("i8"), 32], sym("sp"), sym("last")]],
                                    vec![sym("-"), sym("pos"), sym("last")]
                                ]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("!="), sym("m"), 0],
                            vec![
                                sym("progn"),
                                vec![sym("vzeroupper")],
                                vec![
                                    sym("ret"),
                                    vec![sym("fix-word"), vec![sym("shl"), vec![sym("+"), sym("pos"), vec![sym("ctz"), sym("m")]], 3]]
                                ]
                            ]
                        ]
                    ]
                ],
                vec![sym("vzeroupper")],
                vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), sym("n"), 3]]]
            ],
            vec![
                sym("portable"),
                vec![
                    sym("while"),
                    vec![sym("<"), sym("pos"), sym("n")],
                    vec![
                        sym("if"),
                        vec![
                            sym("u>="),
                            vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("sp"), sym("pos")]],
                            128
                        ],
                        vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), sym("pos"), 3]]]
                    ],
                    vec![sym("set!"), sym("pos"), vec![sym("+"), sym("pos"), 1]]
                ],
                vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), sym("n"), 3]]]
            ]
        ]
    ]]
}

/// Part 8 of the register-resident SIMD kernel bundle assembled by xa-air-rt-w1d-x64-simd-routines:
/// `rt_w1x_find_byte_sse`, verbatim in template order.
// local
fn xa_air_rt_w1d_simd_part_08() -> Val {
    vec![vec![sym("routine"), "rt_w1x_find_byte_sse", vec![
        vec![sym("sp"), sym("ptr")],
        vec![sym("start"), sym("i64")],
        vec![sym("slen"), sym("i64")],
        vec![sym("target"), sym("i64")]
    ], sym("->"), vec![sym("val")], vec![sym("attrs"), sym("noguard")], vec![sym("impl"), vec![sym("x86-64"), vec![
        sym("let"),
        vec![vec![sym("rem"), sym("i64"), vec![sym("-"), sym("slen"), sym("start")]]],
        vec![
            sym("if"),
            vec![sym("<"), sym("rem"), 8],
            vec![
                sym("let"),
                vec![vec![sym("pos"), sym("i64"), sym("start")]],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("pos"), sym("slen")],
                    vec![
                        sym("if"),
                        vec![
                            sym("=="),
                            vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("sp"), sym("pos")]],
                            sym("target")
                        ],
                        vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), sym("pos"), 3]]]
                    ],
                    vec![sym("set!"), sym("pos"), vec![sym("+"), sym("pos"), 1]]
                ],
                vec![sym("ret"), vec![sym("i64->val"), -8]]
            ]
        ],
        vec![
            sym("if"),
            vec![sym("<"), sym("rem"), 16],
            vec![
                sym("let*"),
                vec![
                    vec![sym("ones"), sym("i64"), 72340172838076673],
                    vec![sym("highs"), sym("i64"), -9187201950435737472],
                    vec![sym("pat"), sym("i64"), vec![sym("*"), sym("target"), sym("ones")]],
                    vec![
                        sym("x0"),
                        sym("i64"),
                        vec![sym("xor"), vec![sym("load"), sym("i64"), sym("sp"), sym("start")], sym("pat")]
                    ],
                    vec![
                        sym("hz0"),
                        sym("i64"),
                        vec![
                            sym("and"),
                            vec![sym("and"), vec![sym("-"), sym("x0"), sym("ones")], vec![sym("xor"), sym("x0"), -1]],
                            sym("highs")
                        ]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), sym("hz0"), 0],
                    vec![
                        sym("ret"),
                        vec![
                            sym("fix-word"),
                            vec![sym("shl"), vec![sym("+"), sym("start"), vec![sym("shr"), vec![sym("ctz"), sym("hz0")], 3]], 3]
                        ]
                    ]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("last8"), sym("i64"), vec![sym("-"), sym("slen"), 8]],
                        vec![
                            sym("x1"),
                            sym("i64"),
                            vec![sym("xor"), vec![sym("load"), sym("i64"), sym("sp"), sym("last8")], sym("pat")]
                        ],
                        vec![
                            sym("hz1"),
                            sym("i64"),
                            vec![
                                sym("and"),
                                vec![sym("and"), vec![sym("-"), sym("x1"), sym("ones")], vec![sym("xor"), sym("x1"), -1]],
                                sym("highs")
                            ]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("!="), sym("hz1"), 0],
                        vec![
                            sym("ret"),
                            vec![
                                sym("fix-word"),
                                vec![sym("shl"), vec![sym("+"), sym("last8"), vec![sym("shr"), vec![sym("ctz"), sym("hz1")], 3]], 3]
                            ]
                        ]
                    ],
                    vec![sym("ret"), vec![sym("i64->val"), -8]]
                ]
            ]
        ],
        vec![
            sym("let*"),
            vec![
                vec![
                    sym("tv"),
                    vec![sym("vec"), sym("i8"), 16],
                    vec![sym("vbcast"), vec![sym("vec"), sym("i8"), 16], sym("target")]
                ],
                vec![sym("cur"), sym("ptr"), vec![sym("ptr+"), sym("sp"), sym("start")]],
                vec![sym("k"), sym("i64"), vec![sym("shr"), sym("rem"), 5]]
            ],
            vec![
                sym("if"),
                vec![sym(">"), sym("k"), 0],
                vec![
                    sym("while"),
                    vec![sym("=="), 0, 0],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("m"),
                                sym("i64"),
                                vec![
                                    sym("or"),
                                    vec![
                                        sym("vmask"),
                                        vec![sym("veq"), vec![sym("vload"), vec![sym("vec"), sym("i8"), 16], sym("cur"), 0], sym("tv")]
                                    ],
                                    vec![
                                        sym("shl"),
                                        vec![
                                            sym("vmask"),
                                            vec![sym("veq"), vec![sym("vload"), vec![sym("vec"), sym("i8"), 16], sym("cur"), 16], sym("tv")]
                                        ],
                                        16
                                    ]
                                ]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("!="), sym("m"), 0],
                            vec![
                                sym("ret"),
                                vec![
                                    sym("fix-word"),
                                    vec![
                                        sym("shl"),
                                        vec![
                                            sym("+"),
                                            vec![sym("-"), vec![sym("ptr->i64"), sym("cur")], vec![sym("ptr->i64"), sym("sp")]],
                                            vec![sym("ctz"), sym("m")]
                                        ],
                                        3
                                    ]
                                ]
                            ]
                        ]
                    ],
                    vec![sym("set!"), sym("cur"), vec![sym("ptr+"), sym("cur"), 32]],
                    vec![sym("set!"), sym("k"), vec![sym("-"), sym("k"), 1]],
                    vec![sym("if"), vec![sym("=="), sym("k"), 0], vec![sym("break")]]
                ]
            ],
            vec![
                sym("let"),
                vec![
                    vec![
                        sym("pos"),
                        sym("i64"),
                        vec![sym("-"), vec![sym("ptr->i64"), sym("cur")], vec![sym("ptr->i64"), sym("sp")]]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("<="), vec![sym("+"), sym("pos"), 16], sym("slen")],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("m"),
                                sym("i64"),
                                vec![
                                    sym("vmask"),
                                    vec![sym("veq"), vec![sym("vload"), vec![sym("vec"), sym("i8"), 16], sym("cur"), 0], sym("tv")]
                                ]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("!="), sym("m"), 0],
                            vec![
                                sym("ret"),
                                vec![sym("fix-word"), vec![sym("shl"), vec![sym("+"), sym("pos"), vec![sym("ctz"), sym("m")]], 3]]
                            ]
                        ],
                        vec![sym("set!"), sym("pos"), vec![sym("+"), sym("pos"), 16]]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("<"), sym("pos"), sym("slen")],
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("last"), sym("i64"), vec![sym("-"), sym("slen"), 16]],
                            vec![
                                sym("hm"),
                                sym("ptr"),
                                vec![sym("i64->ptr"), vec![sym("val->i64"), vec![sym("data"), "rt_d_simd_hmask"]]]
                            ],
                            vec![
                                sym("m"),
                                sym("i64"),
                                vec![
                                    sym("and"),
                                    vec![
                                        sym("vmask"),
                                        vec![
                                            sym("veq"),
                                            vec![sym("vload"), vec![sym("vec"), sym("i8"), 16], sym("sp"), sym("last")],
                                            sym("tv")
                                        ]
                                    ],
                                    vec![
                                        sym("load"),
                                        sym("i64"),
                                        sym("hm"),
                                        vec![sym("shl"), vec![sym("-"), sym("pos"), sym("last")], 3]
                                    ]
                                ]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("!="), sym("m"), 0],
                            vec![
                                sym("ret"),
                                vec![sym("fix-word"), vec![sym("shl"), vec![sym("+"), sym("last"), vec![sym("ctz"), sym("m")]], 3]]
                            ]
                        ]
                    ]
                ],
                vec![sym("ret"), vec![sym("i64->val"), -8]]
            ]
        ]
    ]], vec![
        sym("aarch64"),
        vec![
            sym("if"),
            vec![sym(">"), vec![sym("+"), sym("start"), 16], sym("slen")],
            vec![
                sym("let"),
                vec![vec![sym("pos"), sym("i64"), sym("start")]],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("pos"), sym("slen")],
                    vec![
                        sym("if"),
                        vec![
                            sym("=="),
                            vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("sp"), sym("pos")]],
                            sym("target")
                        ],
                        vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), sym("pos"), 3]]]
                    ],
                    vec![sym("set!"), sym("pos"), vec![sym("+"), sym("pos"), 1]]
                ],
                vec![sym("ret"), vec![sym("i64->val"), -8]]
            ]
        ],
        vec![
            sym("let*"),
            vec![
                vec![
                    sym("tv"),
                    vec![sym("vec"), sym("i8"), 16],
                    vec![sym("vbcast"), vec![sym("vec"), sym("i8"), 16], sym("target")]
                ],
                vec![sym("cur"), sym("ptr"), vec![sym("ptr+"), sym("sp"), sym("start")]],
                vec![sym("k"), sym("i64"), vec![sym("shr"), vec![sym("-"), sym("slen"), sym("start")], 5]]
            ],
            vec![
                sym("while"),
                vec![sym(">"), sym("k"), 0],
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("e0"),
                            vec![sym("vec"), sym("i8"), 16],
                            vec![sym("veq"), vec![sym("vload"), vec![sym("vec"), sym("i8"), 16], sym("cur"), 0], sym("tv")]
                        ],
                        vec![
                            sym("e1"),
                            vec![sym("vec"), sym("i8"), 16],
                            vec![sym("veq"), vec![sym("vload"), vec![sym("vec"), sym("i8"), 16], sym("cur"), 16], sym("tv")]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("!="), vec![sym("vred"), sym("min"), vec![sym("vor"), sym("e0"), sym("e1")]], 0],
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("at"),
                                    sym("i64"),
                                    vec![sym("-"), vec![sym("ptr->i64"), sym("cur")], vec![sym("ptr->i64"), sym("sp")]]
                                ],
                                vec![sym("m0"), sym("i64"), vec![sym("vmask"), sym("e0")]]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("!="), sym("m0"), 0],
                                vec![
                                    sym("ret"),
                                    vec![sym("fix-word"), vec![sym("shl"), vec![sym("+"), sym("at"), vec![sym("ctz"), sym("m0")]], 3]]
                                ]
                            ],
                            vec![
                                sym("ret"),
                                vec![
                                    sym("fix-word"),
                                    vec![
                                        sym("shl"),
                                        vec![sym("+"), vec![sym("+"), sym("at"), 16], vec![sym("ctz"), vec![sym("vmask"), sym("e1")]]],
                                        3
                                    ]
                                ]
                            ]
                        ]
                    ]
                ],
                vec![sym("set!"), sym("cur"), vec![sym("ptr+"), sym("cur"), 32]],
                vec![sym("set!"), sym("k"), vec![sym("-"), sym("k"), 1]]
            ],
            vec![
                sym("let"),
                vec![
                    vec![
                        sym("pos"),
                        sym("i64"),
                        vec![sym("-"), vec![sym("ptr->i64"), sym("cur")], vec![sym("ptr->i64"), sym("sp")]]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("<="), vec![sym("+"), sym("pos"), 16], sym("slen")],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("e"),
                                vec![sym("vec"), sym("i8"), 16],
                                vec![sym("veq"), vec![sym("vload"), vec![sym("vec"), sym("i8"), 16], sym("cur"), 0], sym("tv")]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("!="), vec![sym("vred"), sym("min"), sym("e")], 0],
                            vec![
                                sym("ret"),
                                vec![
                                    sym("fix-word"),
                                    vec![sym("shl"), vec![sym("+"), sym("pos"), vec![sym("ctz"), vec![sym("vmask"), sym("e")]]], 3]
                                ]
                            ]
                        ],
                        vec![sym("set!"), sym("pos"), vec![sym("+"), sym("pos"), 16]]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("<"), sym("pos"), sym("slen")],
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("last"), sym("i64"), vec![sym("-"), sym("slen"), 16]],
                            vec![
                                sym("hm"),
                                sym("ptr"),
                                vec![sym("i64->ptr"), vec![sym("val->i64"), vec![sym("data"), "rt_d_simd_hmask"]]]
                            ],
                            vec![
                                sym("m"),
                                sym("i64"),
                                vec![
                                    sym("and"),
                                    vec![
                                        sym("vmask"),
                                        vec![
                                            sym("veq"),
                                            vec![sym("vload"), vec![sym("vec"), sym("i8"), 16], sym("sp"), sym("last")],
                                            sym("tv")
                                        ]
                                    ],
                                    vec![
                                        sym("load"),
                                        sym("i64"),
                                        sym("hm"),
                                        vec![sym("shl"), vec![sym("-"), sym("pos"), sym("last")], 3]
                                    ]
                                ]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("!="), sym("m"), 0],
                            vec![
                                sym("ret"),
                                vec![sym("fix-word"), vec![sym("shl"), vec![sym("+"), sym("last"), vec![sym("ctz"), sym("m")]], 3]]
                            ]
                        ]
                    ]
                ],
                vec![sym("ret"), vec![sym("i64->val"), -8]]
            ]
        ]
    ], vec![sym("portable"), vec![sym("ret"), vec![sym("i64->val"), -8]]]]]]
}

/// Builds the 4-splat whitespace classifier expression `(vor (vor (veq v k0) (veq v k1)) (vor (veq v k2) (veq v k3)))`.
// local
fn xa_air_rt_w1d_ws_pred(v: Val) -> Val {
    xa_air_rt_tmpl_s1(vec![
        sym("vor"),
        vec![sym("vor"), vec![sym("veq"), sym("$x0"), sym("k0")], vec![sym("veq"), sym("$x0"), sym("k1")]],
        vec![sym("vor"), vec![sym("veq"), sym("$x0"), sym("k2")], vec![sym("veq"), sym("$x0"), sym("k3")]]
    ], sym("$x0"), v)
}

/// Builds the shared 16-byte loop + masked overlapping tail arm of `rt_w1x_skip_ws_avx` for Windows SSE2 and AArch64 NEON.
// local
fn xa_air_rt_w1d_skip_ws_16b_arm(loop_check: Val) -> Val {
    let wp = xa_air_rt_w1d_ws_pred(sym("v"));
    xa_air_rt_tmpl_s2(vec![
        sym("let*"),
        vec![
            vec![
                sym("tb"),
                sym("ptr"),
                vec![sym("i64->ptr"), vec![sym("val->i64"), vec![sym("data"), "rt_d_simd_ws"]]]
            ],
            vec![
                sym("k0"),
                vec![sym("vec"), sym("i8"), 16],
                vec![sym("vload"), vec![sym("vec"), sym("i8"), 16], sym("tb"), 0]
            ],
            vec![
                sym("k1"),
                vec![sym("vec"), sym("i8"), 16],
                vec![sym("vload"), vec![sym("vec"), sym("i8"), 16], sym("tb"), 32]
            ],
            vec![
                sym("k2"),
                vec![sym("vec"), sym("i8"), 16],
                vec![sym("vload"), vec![sym("vec"), sym("i8"), 16], sym("tb"), 64]
            ],
            vec![
                sym("k3"),
                vec![sym("vec"), sym("i8"), 16],
                vec![sym("vload"), vec![sym("vec"), sym("i8"), 16], sym("tb"), 96]
            ],
            vec![sym("cur"), sym("ptr"), vec![sym("ptr+"), sym("sp"), sym("pos")]]
        ],
        vec![
            sym("while"),
            vec![sym("<="), vec![sym("+"), sym("pos"), 16], sym("slen")],
            sym("$x0"),
            vec![sym("set!"), sym("cur"), vec![sym("ptr+"), sym("cur"), 16]],
            vec![sym("set!"), sym("pos"), vec![sym("+"), sym("pos"), 16]]
        ],
        vec![
            sym("if"),
            vec![sym("<"), sym("pos"), sym("slen")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("last"), sym("i64"), vec![sym("-"), sym("slen"), 16]],
                    vec![
                        sym("hm"),
                        sym("ptr"),
                        vec![sym("i64->ptr"), vec![sym("val->i64"), vec![sym("data"), "rt_d_simd_hmask"]]]
                    ],
                    vec![
                        sym("v"),
                        vec![sym("vec"), sym("i8"), 16],
                        vec![sym("vload"), vec![sym("vec"), sym("i8"), 16], sym("sp"), sym("last")]
                    ],
                    vec![
                        sym("m"),
                        sym("i64"),
                        vec![
                            sym("and"),
                            vec![sym("xor"), vec![sym("vmask"), sym("$x1")], 65535],
                            vec![
                                sym("load"),
                                sym("i64"),
                                sym("hm"),
                                vec![sym("shl"), vec![sym("-"), sym("pos"), sym("last")], 3]
                            ]
                        ]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), sym("m"), 0],
                    vec![
                        sym("ret"),
                        vec![sym("fix-word"), vec![sym("shl"), vec![sym("+"), sym("last"), vec![sym("ctz"), sym("m")]], 3]]
                    ]
                ]
            ]
        ],
        vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), sym("slen"), 3]]]
    ], vec![sym("$x0"), sym("$x1")], loop_check, wp)
}

/// Part 8b of the register-resident SIMD kernel bundle: `rt_w1x_skip_ws_avx`.
// local
fn xa_air_rt_w1d_simd_part_08b() -> Val {
    let wp = xa_air_rt_w1d_ws_pred(sym("v"));
    xa_air_rt_tmpl_subst(vec![vec![sym("routine"), "rt_w1x_skip_ws_avx", vec![vec![sym("sp"), sym("ptr")], vec![sym("pos"), sym("i64")], vec![sym("slen"), sym("i64")]], sym("->"), vec![sym("val")], vec![sym("attrs"), sym("noguard")], vec![
        sym("impl"),
        vec![
            sym("x86-64"),
            vec![
                sym("let*"),
                vec![
                    vec![
                        sym("tb"),
                        sym("ptr"),
                        vec![sym("i64->ptr"), vec![sym("val->i64"), vec![sym("data"), "rt_d_simd_ws"]]]
                    ],
                    vec![
                        sym("k0"),
                        vec![sym("vec"), sym("i8"), 32],
                        vec![sym("vload"), vec![sym("vec"), sym("i8"), 32], sym("tb"), 0]
                    ],
                    vec![
                        sym("k1"),
                        vec![sym("vec"), sym("i8"), 32],
                        vec![sym("vload"), vec![sym("vec"), sym("i8"), 32], sym("tb"), 32]
                    ],
                    vec![
                        sym("k2"),
                        vec![sym("vec"), sym("i8"), 32],
                        vec![sym("vload"), vec![sym("vec"), sym("i8"), 32], sym("tb"), 64]
                    ],
                    vec![
                        sym("k3"),
                        vec![sym("vec"), sym("i8"), 32],
                        vec![sym("vload"), vec![sym("vec"), sym("i8"), 32], sym("tb"), 96]
                    ],
                    vec![sym("all"), sym("i64"), 4294967295],
                    vec![sym("cur"), sym("ptr"), vec![sym("ptr+"), sym("sp"), sym("pos")]],
                    vec![sym("k"), sym("i64"), vec![sym("shr"), vec![sym("-"), sym("slen"), sym("pos")], 6]]
                ],
                vec![
                    sym("while"),
                    vec![sym(">"), sym("k"), 0],
                    vec![
                        sym("let*"),
                        vec![
                            vec![
                                sym("v0"),
                                vec![sym("vec"), sym("i8"), 32],
                                vec![sym("vload"), vec![sym("vec"), sym("i8"), 32], sym("cur"), 0]
                            ],
                            vec![
                                sym("v1"),
                                vec![sym("vec"), sym("i8"), 32],
                                vec![sym("vload"), vec![sym("vec"), sym("i8"), 32], sym("cur"), 32]
                            ],
                            vec![sym("m0"), sym("i64"), vec![sym("vmask"), sym("$x0")]],
                            vec![sym("m1"), sym("i64"), vec![sym("vmask"), sym("$x1")]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("!="), vec![sym("and"), sym("m0"), sym("m1")], sym("all")],
                            vec![
                                sym("let"),
                                vec![
                                    vec![
                                        sym("at"),
                                        sym("i64"),
                                        vec![sym("-"), vec![sym("ptr->i64"), sym("cur")], vec![sym("ptr->i64"), sym("sp")]]
                                    ]
                                ],
                                vec![sym("vzeroupper")],
                                vec![
                                    sym("if"),
                                    vec![sym("!="), sym("m0"), sym("all")],
                                    vec![
                                        sym("ret"),
                                        vec![
                                            sym("fix-word"),
                                            vec![
                                                sym("shl"),
                                                vec![sym("+"), sym("at"), vec![sym("ctz"), vec![sym("xor"), sym("m0"), sym("all")]]],
                                                3
                                            ]
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("ret"),
                                    vec![
                                        sym("fix-word"),
                                        vec![
                                            sym("shl"),
                                            vec![
                                                sym("+"),
                                                vec![sym("+"), sym("at"), 32],
                                                vec![sym("ctz"), vec![sym("xor"), sym("m1"), sym("all")]]
                                            ],
                                            3
                                        ]
                                    ]
                                ]
                            ]
                        ]
                    ],
                    vec![sym("set!"), sym("cur"), vec![sym("ptr+"), sym("cur"), 64]],
                    vec![sym("set!"), sym("k"), vec![sym("-"), sym("k"), 1]]
                ],
                vec![
                    sym("set!"),
                    sym("pos"),
                    vec![sym("-"), vec![sym("ptr->i64"), sym("cur")], vec![sym("ptr->i64"), sym("sp")]]
                ],
                vec![
                    sym("if"),
                    vec![sym("<="), vec![sym("+"), sym("pos"), 32], sym("slen")],
                    vec![
                        sym("let*"),
                        vec![
                            vec![
                                sym("v"),
                                vec![sym("vec"), sym("i8"), 32],
                                vec![sym("vload"), vec![sym("vec"), sym("i8"), 32], sym("cur"), 0]
                            ],
                            vec![sym("m"), sym("i64"), vec![sym("vmask"), sym("$x2")]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("!="), sym("m"), sym("all")],
                            vec![
                                sym("progn"),
                                vec![sym("vzeroupper")],
                                vec![
                                    sym("ret"),
                                    vec![
                                        sym("fix-word"),
                                        vec![
                                            sym("shl"),
                                            vec![sym("+"), sym("pos"), vec![sym("ctz"), vec![sym("xor"), sym("m"), sym("all")]]],
                                            3
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        vec![sym("set!"), sym("pos"), vec![sym("+"), sym("pos"), 32]]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("<"), sym("pos"), sym("slen")],
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("last"), sym("i64"), vec![sym("-"), sym("slen"), 32]],
                            vec![
                                sym("hm"),
                                sym("ptr"),
                                vec![sym("i64->ptr"), vec![sym("val->i64"), vec![sym("data"), "rt_d_simd_hmask"]]]
                            ],
                            vec![
                                sym("v"),
                                vec![sym("vec"), sym("i8"), 32],
                                vec![sym("vload"), vec![sym("vec"), sym("i8"), 32], sym("sp"), sym("last")]
                            ],
                            vec![
                                sym("m"),
                                sym("i64"),
                                vec![
                                    sym("and"),
                                    vec![sym("xor"), vec![sym("vmask"), sym("$x2")], sym("all")],
                                    vec![
                                        sym("load"),
                                        sym("i64"),
                                        sym("hm"),
                                        vec![sym("shl"), vec![sym("-"), sym("pos"), sym("last")], 3]
                                    ]
                                ]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("!="), sym("m"), 0],
                            vec![
                                sym("progn"),
                                vec![sym("vzeroupper")],
                                vec![
                                    sym("ret"),
                                    vec![sym("fix-word"), vec![sym("shl"), vec![sym("+"), sym("last"), vec![sym("ctz"), sym("m")]], 3]]
                                ]
                            ]
                        ]
                    ]
                ],
                vec![sym("vzeroupper")],
                vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), sym("slen"), 3]]]
            ]
        ],
        vec![sym("windows"), sym("$x3")],
        vec![sym("aarch64"), sym("$x4")],
        vec![sym("portable"), vec![sym("ret"), vec![None]]]
    ]]], vec![sym("$x0"), sym("$x1"), sym("$x2"), sym("$x3"), sym("$x4")], vec![
        xa_air_rt_w1d_ws_pred(sym("v0")),
        xa_air_rt_w1d_ws_pred(sym("v1")),
        wp,
        xa_air_rt_w1d_skip_ws_16b_arm(xa_air_rt_tmpl_s1(vec![
            sym("let*"),
            vec![
                vec![
                    sym("v"),
                    vec![sym("vec"), sym("i8"), 16],
                    vec![sym("vload"), vec![sym("vec"), sym("i8"), 16], sym("cur"), 0]
                ],
                vec![sym("m"), sym("i64"), vec![sym("xor"), vec![sym("vmask"), sym("$x0")], 65535]]
            ],
            vec![
                sym("if"),
                vec![sym("!="), sym("m"), 0],
                vec![
                    sym("ret"),
                    vec![sym("fix-word"), vec![sym("shl"), vec![sym("+"), sym("pos"), vec![sym("ctz"), sym("m")]], 3]]
                ]
            ]
        ], sym("$x0"), wp)),
        xa_air_rt_w1d_skip_ws_16b_arm(xa_air_rt_tmpl_s1(vec![
            sym("let*"),
            vec![
                vec![
                    sym("v"),
                    vec![sym("vec"), sym("i8"), 16],
                    vec![sym("vload"), vec![sym("vec"), sym("i8"), 16], sym("cur"), 0]
                ],
                vec![sym("w"), vec![sym("vec"), sym("i8"), 16], sym("$x0")]
            ],
            vec![
                sym("if"),
                vec![sym("=="), vec![sym("vred"), sym("max"), sym("w")], 0],
                vec![
                    sym("ret"),
                    vec![
                        sym("fix-word"),
                        vec![
                            sym("shl"),
                            vec![sym("+"), sym("pos"), vec![sym("ctz"), vec![sym("xor"), vec![sym("vmask"), sym("w")], 65535]]],
                            3
                        ]
                    ]
                ]
            ]
        ], sym("$x0"), wp))
    ])
}

/// Builds the candidate bitmask LUT confirmation loop for `rt_w1x_scan_atom_avx`.
// local
fn xa_air_rt_w1d_atom_confirm(mvar: Val, base_expr: Val, vz_p: Val) -> Val {
    xa_air_rt_tmpl_s3(vec![
        sym("while"),
        vec![sym("!="), sym("$x0"), 0],
        vec![
            sym("let"),
            vec![vec![sym("idx"), sym("i64"), vec![sym("+"), sym("$x1"), vec![sym("ctz"), sym("$x0")]]]],
            vec![
                sym("if"),
                vec![
                    sym("!="),
                    vec![
                        sym("zext"),
                        sym("i64"),
                        vec![
                            sym("load"),
                            sym("i8"),
                            sym("lut"),
                            vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("sp"), sym("idx")]]
                        ]
                    ],
                    0
                ],
                sym("$x2")
            ],
            vec![sym("set!"), sym("$x0"), vec![sym("and"), sym("$x0"), vec![sym("-"), sym("$x0"), 1]]]
        ]
    ], vec![sym("$x0"), sym("$x1"), sym("$x2")], mvar, base_expr, if al_truthy(&(vz_p)) {
        vec![
            sym("progn"),
            vec![sym("vzeroupper")],
            vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), sym("idx"), 3]]]
        ]
    } else {
        vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), sym("idx"), 3]]]
    })
}

/// Builds the shared 16-byte Windows SSE2 / AArch64 NEON arm of `rt_w1x_scan_atom_avx`.
// local
fn xa_air_rt_w1d_scan_atom_16b_arm(loop_body: Val) -> Val {
    let cls = vec![
        sym("vor"),
        vec![sym("vor"), vec![sym("vadd"), sym("v"), sym("k211")], sym("v")],
        vec![sym("vor"), vec![sym("veq"), sym("v"), sym("k59")], vec![sym("veq"), sym("v"), sym("k96")]]
    ];
    xa_air_rt_tmpl_s3(vec![
        sym("let*"),
        vec![
            vec![
                sym("ak"),
                sym("ptr"),
                vec![sym("i64->ptr"), vec![sym("val->i64"), vec![sym("data"), "rt_d_simd_atom_k"]]]
            ],
            vec![
                sym("k211"),
                vec![sym("vec"), sym("i8"), 16],
                vec![sym("vload"), vec![sym("vec"), sym("i8"), 16], sym("ak"), 0]
            ],
            vec![
                sym("k59"),
                vec![sym("vec"), sym("i8"), 16],
                vec![sym("vload"), vec![sym("vec"), sym("i8"), 16], sym("ak"), 32]
            ],
            vec![
                sym("k96"),
                vec![sym("vec"), sym("i8"), 16],
                vec![sym("vload"), vec![sym("vec"), sym("i8"), 16], sym("ak"), 64]
            ],
            vec![
                sym("lut"),
                sym("ptr"),
                vec![sym("i64->ptr"), vec![sym("val->i64"), vec![sym("data"), "rt_d_lut_delim"]]]
            ]
        ],
        vec![
            sym("while"),
            vec![sym("<="), vec![sym("+"), sym("pos"), 16], sym("slen")],
            sym("$x0"),
            vec![sym("set!"), sym("pos"), vec![sym("+"), sym("pos"), 16]]
        ],
        vec![
            sym("if"),
            vec![sym("<"), sym("pos"), sym("slen")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("last"), sym("i64"), vec![sym("-"), sym("slen"), 16]],
                    vec![
                        sym("v"),
                        vec![sym("vec"), sym("i8"), 16],
                        vec![sym("vload"), vec![sym("vec"), sym("i8"), 16], sym("sp"), sym("last")]
                    ],
                    vec![
                        sym("hm"),
                        sym("ptr"),
                        vec![sym("i64->ptr"), vec![sym("val->i64"), vec![sym("data"), "rt_d_simd_hmask"]]]
                    ],
                    vec![
                        sym("m"),
                        sym("i64"),
                        vec![
                            sym("and"),
                            vec![sym("vmask"), sym("$x1")],
                            vec![
                                sym("load"),
                                sym("i64"),
                                sym("hm"),
                                vec![sym("shl"), vec![sym("-"), sym("pos"), sym("last")], 3]
                            ]
                        ]
                    ]
                ],
                sym("$x2")
            ]
        ],
        vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), sym("slen"), 3]]]
    ], vec![sym("$x0"), sym("$x1"), sym("$x2")], loop_body, cls, xa_air_rt_w1d_atom_confirm(sym("m"), sym("last"), None))
}

/// Part 9 of the register-resident SIMD kernel bundle: `rt_w1x_scan_atom_avx`.
// local
fn xa_air_rt_w1d_simd_part_09() -> Val {
    let cls16 = vec![
        sym("vor"),
        vec![sym("vor"), vec![sym("vadd"), sym("v"), sym("k211")], sym("v")],
        vec![sym("vor"), vec![sym("veq"), sym("v"), sym("k59")], vec![sym("veq"), sym("v"), sym("k96")]]
    ];
    xa_air_rt_tmpl_subst(vec![
        vec![
            sym("routine"),
            "rt_w1x_scan_atom_avx",
            vec![vec![sym("sp"), sym("ptr")], vec![sym("pos"), sym("i64")], vec![sym("slen"), sym("i64")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("impl"),
                vec![
                    sym("x86-64"),
                    vec![
                        sym("let*"),
                        vec![
                            vec![
                                sym("ak"),
                                sym("ptr"),
                                vec![sym("i64->ptr"), vec![sym("val->i64"), vec![sym("data"), "rt_d_simd_atom_k"]]]
                            ],
                            vec![sym("c45"), sym("i64"), vec![sym("or"), 45, vec![sym("and"), sym("pos"), 0]]],
                            vec![
                                sym("k45"),
                                vec![sym("vec"), sym("i8"), 32],
                                vec![sym("vbcast"), vec![sym("vec"), sym("i8"), 32], sym("c45")]
                            ],
                            vec![
                                sym("k59"),
                                vec![sym("vec"), sym("i8"), 32],
                                vec![sym("vload"), vec![sym("vec"), sym("i8"), 32], sym("ak"), 32]
                            ],
                            vec![
                                sym("k96"),
                                vec![sym("vec"), sym("i8"), 32],
                                vec![sym("vload"), vec![sym("vec"), sym("i8"), 32], sym("ak"), 64]
                            ],
                            vec![
                                sym("lut"),
                                sym("ptr"),
                                vec![sym("i64->ptr"), vec![sym("val->i64"), vec![sym("data"), "rt_d_lut_delim"]]]
                            ]
                        ],
                        vec![
                            sym("while"),
                            vec![sym("<="), vec![sym("+"), sym("pos"), 64], sym("slen")],
                            vec![
                                sym("let*"),
                                vec![
                                    vec![
                                        sym("v0"),
                                        vec![sym("vec"), sym("i8"), 32],
                                        vec![sym("vload"), vec![sym("vec"), sym("i8"), 32], sym("sp"), sym("pos")]
                                    ],
                                    vec![
                                        sym("v1"),
                                        vec![sym("vec"), sym("i8"), 32],
                                        vec![sym("vload"), vec![sym("vec"), sym("i8"), 32], sym("sp"), vec![sym("+"), sym("pos"), 32]]
                                    ],
                                    vec![
                                        sym("a0"),
                                        vec![sym("vec"), sym("i8"), 32],
                                        vec![
                                            sym("vor"),
                                            vec![sym("vgt"), sym("k45"), sym("v0")],
                                            vec![sym("vor"), vec![sym("veq"), sym("v0"), sym("k59")], vec![sym("veq"), sym("v0"), sym("k96")]]
                                        ]
                                    ],
                                    vec![
                                        sym("a1"),
                                        vec![sym("vec"), sym("i8"), 32],
                                        vec![
                                            sym("vor"),
                                            vec![sym("vgt"), sym("k45"), sym("v1")],
                                            vec![sym("vor"), vec![sym("veq"), sym("v1"), sym("k59")], vec![sym("veq"), sym("v1"), sym("k96")]]
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("!="), vec![sym("vmask"), vec![sym("vor"), sym("a0"), sym("a1")]], 0],
                                    vec![
                                        sym("let"),
                                        vec![vec![sym("m0"), sym("i64"), vec![sym("vmask"), sym("a0")]]],
                                        sym("$x0"),
                                        vec![sym("let"), vec![vec![sym("m1"), sym("i64"), vec![sym("vmask"), sym("a1")]]], sym("$x1")]
                                    ]
                                ]
                            ],
                            vec![sym("set!"), sym("pos"), vec![sym("+"), sym("pos"), 64]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("<="), vec![sym("+"), sym("pos"), 32], sym("slen")],
                            vec![
                                sym("let*"),
                                vec![
                                    vec![
                                        sym("v"),
                                        vec![sym("vec"), sym("i8"), 32],
                                        vec![sym("vload"), vec![sym("vec"), sym("i8"), 32], sym("sp"), sym("pos")]
                                    ],
                                    vec![
                                        sym("m"),
                                        sym("i64"),
                                        vec![
                                            sym("vmask"),
                                            vec![
                                                sym("vor"),
                                                vec![sym("vgt"), sym("k45"), sym("v")],
                                                vec![sym("vor"), vec![sym("veq"), sym("v"), sym("k59")], vec![sym("veq"), sym("v"), sym("k96")]]
                                            ]
                                        ]
                                    ]
                                ],
                                sym("$x2"),
                                vec![sym("set!"), sym("pos"), vec![sym("+"), sym("pos"), 32]]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("<"), sym("pos"), sym("slen")],
                            vec![
                                sym("let*"),
                                vec![
                                    vec![sym("last"), sym("i64"), vec![sym("-"), sym("slen"), 32]],
                                    vec![
                                        sym("v"),
                                        vec![sym("vec"), sym("i8"), 32],
                                        vec![sym("vload"), vec![sym("vec"), sym("i8"), 32], sym("sp"), sym("last")]
                                    ],
                                    vec![
                                        sym("hm"),
                                        sym("ptr"),
                                        vec![sym("i64->ptr"), vec![sym("val->i64"), vec![sym("data"), "rt_d_simd_hmask"]]]
                                    ],
                                    vec![
                                        sym("m"),
                                        sym("i64"),
                                        vec![
                                            sym("and"),
                                            vec![
                                                sym("vmask"),
                                                vec![
                                                    sym("vor"),
                                                    vec![sym("vgt"), sym("k45"), sym("v")],
                                                    vec![sym("vor"), vec![sym("veq"), sym("v"), sym("k59")], vec![sym("veq"), sym("v"), sym("k96")]]
                                                ]
                                            ],
                                            vec![
                                                sym("load"),
                                                sym("i64"),
                                                sym("hm"),
                                                vec![sym("shl"), vec![sym("-"), sym("pos"), sym("last")], 3]
                                            ]
                                        ]
                                    ]
                                ],
                                sym("$x3")
                            ]
                        ],
                        vec![sym("vzeroupper")],
                        vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), sym("slen"), 3]]]
                    ]
                ],
                vec![sym("windows"), sym("$x4")],
                vec![sym("aarch64"), sym("$x5")],
                vec![sym("portable"), vec![sym("ret"), vec![None]]]
            ]
        ]
    ], vec![sym("$x0"), sym("$x1"), sym("$x2"), sym("$x3"), sym("$x4"), sym("$x5")], vec![
        xa_air_rt_w1d_atom_confirm(sym("m0"), sym("pos"), true),
        xa_air_rt_w1d_atom_confirm(sym("m1"), vec![sym("+"), sym("pos"), 32], true),
        xa_air_rt_w1d_atom_confirm(sym("m"), sym("pos"), true),
        xa_air_rt_w1d_atom_confirm(sym("m"), sym("last"), true),
        xa_air_rt_w1d_scan_atom_16b_arm(xa_air_rt_tmpl_s2(vec![
            sym("let*"),
            vec![
                vec![
                    sym("v"),
                    vec![sym("vec"), sym("i8"), 16],
                    vec![sym("vload"), vec![sym("vec"), sym("i8"), 16], sym("sp"), sym("pos")]
                ],
                vec![sym("m"), sym("i64"), vec![sym("vmask"), sym("$x0")]]
            ],
            sym("$x1")
        ], vec![sym("$x0"), sym("$x1")], cls16, xa_air_rt_w1d_atom_confirm(sym("m"), sym("pos"), None))),
        xa_air_rt_w1d_scan_atom_16b_arm(xa_air_rt_tmpl_s2(vec![
            sym("let*"),
            vec![
                vec![
                    sym("v"),
                    vec![sym("vec"), sym("i8"), 16],
                    vec![sym("vload"), vec![sym("vec"), sym("i8"), 16], sym("sp"), sym("pos")]
                ],
                vec![sym("acc"), vec![sym("vec"), sym("i8"), 16], sym("$x0")]
            ],
            vec![
                sym("if"),
                vec![sym("<"), vec![sym("vred"), sym("min"), sym("acc")], 0],
                vec![sym("let"), vec![vec![sym("m"), sym("i64"), vec![sym("vmask"), sym("acc")]]], sym("$x1")]
            ]
        ], vec![sym("$x0"), sym("$x1")], cls16, xa_air_rt_w1d_atom_confirm(sym("m"), sym("pos"), None)))
    ])
}

/// Returns the register-resident SIMD kernels behind the f64/f32/i32/u8 vector primitives and byte scans. Each keeps the
/// exact lane grouping and reduction order of its portable caller, so results are
/// bit-identical; 256-bit (AVX2) regions end in a single vzeroupper. AArch64 mirrors the AVX2+FMA order
/// (rt_has_avx2_fma = 1): the `_avx` routines carry 128-bit NEON arms of the same order and the 16-byte SSE2 bodies
/// double as NEON arms (xa-air-rt-w1d-a64-shared). Only the x86-64 and aarch64 arms of the callers' `impl` forms reach
/// them, so their portable arms are unreachable stubs.
/// AVX2 range-filter count & write kernels for i32-vec (8/16 lanes per iter via vpcmpgtd + vmovmskps).
// local
fn xa_air_rt_w1d_simd_filter_i32() -> Val {
    vec![vec![sym("routine"), "rt_w1x_i32_filter_count_avx", vec![
        vec![sym("vp"), sym("ptr")],
        vec![sym("lo"), sym("i64")],
        vec![sym("hi"), sym("i64")],
        vec![sym("mn"), sym("i64")],
        vec![sym("mx"), sym("i64")]
    ], sym("->"), vec![sym("i64")], vec![sym("attrs"), sym("noguard")], vec![
        sym("impl"),
        vec![
            sym("x86-64"),
            vec![
                sym("let"),
                vec![
                    vec![
                        sym("vmn"),
                        vec![sym("vec"), sym("i32"), 8],
                        vec![sym("vbcast"), vec![sym("vec"), sym("i32"), 8], sym("mn")]
                    ],
                    vec![
                        sym("vmx"),
                        vec![sym("vec"), sym("i32"), 8],
                        vec![sym("vbcast"), vec![sym("vec"), sym("i32"), 8], sym("mx")]
                    ],
                    vec![sym("cur"), sym("ptr"), vec![sym("ptr+"), sym("vp"), vec![sym("shl"), sym("lo"), 2]]],
                    vec![sym("i"), sym("i64"), sym("lo")],
                    vec![sym("lim16"), sym("i64"), vec![sym("-"), sym("hi"), 15]],
                    vec![sym("k"), sym("i64"), 0]
                ],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("i"), sym("lim16")],
                    vec![
                        sym("let*"),
                        vec![
                            vec![
                                sym("x0"),
                                vec![sym("vec"), sym("i32"), 8],
                                vec![sym("vload"), vec![sym("vec"), sym("i32"), 8], sym("cur"), 0]
                            ],
                            vec![
                                sym("x1"),
                                vec![sym("vec"), sym("i32"), 8],
                                vec![sym("vload"), vec![sym("vec"), sym("i32"), 8], sym("cur"), 32]
                            ],
                            vec![
                                sym("m0"),
                                sym("i64"),
                                vec![
                                    sym("xor"),
                                    vec![
                                        sym("vmask"),
                                        vec![sym("vor"), vec![sym("vgt"), sym("vmn"), sym("x0")], vec![sym("vgt"), sym("x0"), sym("vmx")]]
                                    ],
                                    255
                                ]
                            ],
                            vec![
                                sym("m1"),
                                sym("i64"),
                                vec![
                                    sym("xor"),
                                    vec![
                                        sym("vmask"),
                                        vec![sym("vor"), vec![sym("vgt"), sym("vmn"), sym("x1")], vec![sym("vgt"), sym("x1"), sym("vmx")]]
                                    ],
                                    255
                                ]
                            ]
                        ],
                        vec![
                            sym("set!"),
                            sym("k"),
                            vec![
                                sym("+"),
                                sym("k"),
                                vec![sym("popcnt"), vec![sym("or"), sym("m0"), vec![sym("shl"), sym("m1"), 8]]]
                            ]
                        ],
                        vec![sym("set!"), sym("cur"), vec![sym("ptr+"), sym("cur"), 64]],
                        vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 16]]
                    ]
                ],
                vec![sym("vzeroupper")],
                vec![
                    sym("let"),
                    vec![vec![sym("span"), sym("i64"), vec![sym("-"), sym("mx"), sym("mn")]]],
                    vec![
                        sym("while"),
                        vec![sym("<"), sym("i"), sym("hi")],
                        vec![
                            sym("set!"),
                            sym("k"),
                            vec![
                                sym("+"),
                                sym("k"),
                                vec![
                                    sym("select"),
                                    vec![
                                        sym("u<="),
                                        vec![
                                            sym("-"),
                                            vec![sym("sext"), sym("i64"), vec![sym("loadx"), sym("i32"), sym("vp"), sym("i"), 4, 0]],
                                            sym("mn")
                                        ],
                                        sym("span")
                                    ],
                                    1,
                                    0
                                ]
                            ]
                        ],
                        vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                    ]
                ],
                vec![sym("ret"), sym("k")]
            ]
        ],
        vec![
            sym("aarch64"),
            vec![
                sym("let"),
                vec![
                    vec![
                        sym("vmn"),
                        vec![sym("vec"), sym("i32"), 4],
                        vec![sym("vbcast"), vec![sym("vec"), sym("i32"), 4], sym("mn")]
                    ],
                    vec![
                        sym("vmx"),
                        vec![sym("vec"), sym("i32"), 4],
                        vec![sym("vbcast"), vec![sym("vec"), sym("i32"), 4], sym("mx")]
                    ],
                    vec![sym("cur"), sym("ptr"), vec![sym("ptr+"), sym("vp"), vec![sym("shl"), sym("lo"), 2]]],
                    vec![sym("i"), sym("i64"), sym("lo")],
                    vec![sym("lim8"), sym("i64"), vec![sym("-"), sym("hi"), 7]],
                    vec![sym("k"), sym("i64"), 0]
                ],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("i"), sym("lim8")],
                    vec![
                        sym("let*"),
                        vec![
                            vec![
                                sym("x0"),
                                vec![sym("vec"), sym("i32"), 4],
                                vec![sym("vload"), vec![sym("vec"), sym("i32"), 4], sym("cur"), 0]
                            ],
                            vec![
                                sym("x1"),
                                vec![sym("vec"), sym("i32"), 4],
                                vec![sym("vload"), vec![sym("vec"), sym("i32"), 4], sym("cur"), 16]
                            ],
                            vec![
                                sym("m0"),
                                sym("i64"),
                                vec![
                                    sym("xor"),
                                    vec![
                                        sym("vmask"),
                                        vec![sym("vor"), vec![sym("vgt"), sym("vmn"), sym("x0")], vec![sym("vgt"), sym("x0"), sym("vmx")]]
                                    ],
                                    15
                                ]
                            ],
                            vec![
                                sym("m1"),
                                sym("i64"),
                                vec![
                                    sym("xor"),
                                    vec![
                                        sym("vmask"),
                                        vec![sym("vor"), vec![sym("vgt"), sym("vmn"), sym("x1")], vec![sym("vgt"), sym("x1"), sym("vmx")]]
                                    ],
                                    15
                                ]
                            ]
                        ],
                        vec![
                            sym("set!"),
                            sym("k"),
                            vec![
                                sym("+"),
                                sym("k"),
                                vec![sym("popcnt"), vec![sym("or"), sym("m0"), vec![sym("shl"), sym("m1"), 4]]]
                            ]
                        ],
                        vec![sym("set!"), sym("cur"), vec![sym("ptr+"), sym("cur"), 32]],
                        vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 8]]
                    ]
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("span"), sym("i64"), vec![sym("-"), sym("mx"), sym("mn")]]],
                    vec![
                        sym("while"),
                        vec![sym("<"), sym("i"), sym("hi")],
                        vec![
                            sym("set!"),
                            sym("k"),
                            vec![
                                sym("+"),
                                sym("k"),
                                vec![
                                    sym("select"),
                                    vec![
                                        sym("u<="),
                                        vec![
                                            sym("-"),
                                            vec![sym("sext"), sym("i64"), vec![sym("loadx"), sym("i32"), sym("vp"), sym("i"), 4, 0]],
                                            sym("mn")
                                        ],
                                        sym("span")
                                    ],
                                    1,
                                    0
                                ]
                            ]
                        ],
                        vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                    ]
                ],
                vec![sym("ret"), sym("k")]
            ]
        ],
        vec![sym("portable"), vec![sym("ret"), 0]]
    ]], vec![sym("routine"), "rt_w1x_i32_filter_write_avx", vec![
        vec![sym("vp"), sym("ptr")],
        vec![sym("dst"), sym("ptr")],
        vec![sym("lo"), sym("i64")],
        vec![sym("hi"), sym("i64")],
        vec![sym("mn"), sym("i64")],
        vec![sym("mx"), sym("i64")],
        vec![sym("k_lim"), sym("i64")]
    ], sym("->"), vec![sym("i64")], vec![sym("attrs"), sym("noguard")], vec![sym("impl"), vec![sym("x86-64"), vec![
        sym("let"),
        vec![
            vec![
                sym("vmn"),
                vec![sym("vec"), sym("i32"), 8],
                vec![sym("vbcast"), vec![sym("vec"), sym("i32"), 8], sym("mn")]
            ],
            vec![
                sym("vmx"),
                vec![sym("vec"), sym("i32"), 8],
                vec![sym("vbcast"), vec![sym("vec"), sym("i32"), 8], sym("mx")]
            ],
            vec![sym("lut"), sym("i64"), vec![sym("val->i64"), vec![sym("data"), "rt_d_mask8_idx"]]],
            vec![sym("cur"), sym("ptr"), vec![sym("ptr+"), sym("vp"), vec![sym("shl"), sym("lo"), 2]]],
            vec![sym("i"), sym("i64"), sym("lo")],
            vec![sym("lim8"), sym("i64"), vec![sym("-"), sym("hi"), 7]],
            vec![sym("k"), sym("i64"), 0]
        ],
        vec![
            sym("while"),
            vec![sym("<"), sym("i"), sym("lim8")],
            vec![
                sym("let*"),
                vec![
                    vec![
                        sym("x0"),
                        vec![sym("vec"), sym("i32"), 8],
                        vec![sym("vload"), vec![sym("vec"), sym("i32"), 8], sym("cur"), 0]
                    ],
                    vec![
                        sym("m"),
                        sym("i64"),
                        vec![
                            sym("xor"),
                            vec![
                                sym("vmask"),
                                vec![sym("vor"), vec![sym("vgt"), sym("vmn"), sym("x0")], vec![sym("vgt"), sym("x0"), sym("vmx")]]
                            ],
                            255
                        ]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), sym("m"), 0],
                    vec![
                        sym("let"),
                        vec![
                            vec![sym("cnt"), sym("i64"), vec![sym("popcnt"), sym("m")]],
                            vec![
                                sym("w"),
                                sym("i64"),
                                vec![
                                    sym("load"),
                                    sym("i64"),
                                    vec![sym("i64->ptr"), vec![sym("+"), sym("lut"), vec![sym("shl"), sym("m"), 3]]],
                                    0
                                ]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("u<="), vec![sym("+"), sym("k"), 8], sym("k_lim")],
                            vec![
                                sym("progn"),
                                vec![
                                    sym("storex"),
                                    sym("i32"),
                                    sym("dst"),
                                    sym("k"),
                                    4,
                                    0,
                                    vec![sym("trunc"), sym("i32"), vec![sym("+"), sym("i"), vec![sym("and"), sym("w"), 7]]]
                                ],
                                vec![
                                    sym("storex"),
                                    sym("i32"),
                                    sym("dst"),
                                    sym("k"),
                                    4,
                                    4,
                                    vec![
                                        sym("trunc"),
                                        sym("i32"),
                                        vec![sym("+"), sym("i"), vec![sym("and"), vec![sym("shr"), sym("w"), 8], 7]]
                                    ]
                                ],
                                vec![
                                    sym("storex"),
                                    sym("i32"),
                                    sym("dst"),
                                    sym("k"),
                                    4,
                                    8,
                                    vec![
                                        sym("trunc"),
                                        sym("i32"),
                                        vec![sym("+"), sym("i"), vec![sym("and"), vec![sym("shr"), sym("w"), 16], 7]]
                                    ]
                                ],
                                vec![
                                    sym("storex"),
                                    sym("i32"),
                                    sym("dst"),
                                    sym("k"),
                                    4,
                                    12,
                                    vec![
                                        sym("trunc"),
                                        sym("i32"),
                                        vec![sym("+"), sym("i"), vec![sym("and"), vec![sym("shr"), sym("w"), 24], 7]]
                                    ]
                                ],
                                vec![
                                    sym("storex"),
                                    sym("i32"),
                                    sym("dst"),
                                    sym("k"),
                                    4,
                                    16,
                                    vec![
                                        sym("trunc"),
                                        sym("i32"),
                                        vec![sym("+"), sym("i"), vec![sym("and"), vec![sym("shr"), sym("w"), 32], 7]]
                                    ]
                                ],
                                vec![
                                    sym("storex"),
                                    sym("i32"),
                                    sym("dst"),
                                    sym("k"),
                                    4,
                                    20,
                                    vec![
                                        sym("trunc"),
                                        sym("i32"),
                                        vec![sym("+"), sym("i"), vec![sym("and"), vec![sym("shr"), sym("w"), 40], 7]]
                                    ]
                                ],
                                vec![
                                    sym("storex"),
                                    sym("i32"),
                                    sym("dst"),
                                    sym("k"),
                                    4,
                                    24,
                                    vec![
                                        sym("trunc"),
                                        sym("i32"),
                                        vec![sym("+"), sym("i"), vec![sym("and"), vec![sym("shr"), sym("w"), 48], 7]]
                                    ]
                                ],
                                vec![
                                    sym("storex"),
                                    sym("i32"),
                                    sym("dst"),
                                    sym("k"),
                                    4,
                                    28,
                                    vec![
                                        sym("trunc"),
                                        sym("i32"),
                                        vec![sym("+"), sym("i"), vec![sym("and"), vec![sym("shr"), sym("w"), 56], 7]]
                                    ]
                                ],
                                vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), sym("cnt")]]
                            ],
                            vec![
                                sym("let"),
                                vec![vec![sym("rem"), sym("i64"), sym("cnt")]],
                                vec![
                                    sym("while"),
                                    vec![sym(">"), sym("rem"), 0],
                                    vec![
                                        sym("storex"),
                                        sym("i32"),
                                        sym("dst"),
                                        sym("k"),
                                        4,
                                        0,
                                        vec![sym("trunc"), sym("i32"), vec![sym("+"), sym("i"), vec![sym("and"), sym("w"), 7]]]
                                    ],
                                    vec![sym("set!"), sym("w"), vec![sym("shr"), sym("w"), 8]],
                                    vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 1]],
                                    vec![sym("set!"), sym("rem"), vec![sym("-"), sym("rem"), 1]]
                                ]
                            ]
                        ]
                    ]
                ],
                vec![sym("set!"), sym("cur"), vec![sym("ptr+"), sym("cur"), 32]],
                vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 8]]
            ]
        ],
        vec![sym("vzeroupper")],
        vec![
            sym("let"),
            vec![vec![sym("span"), sym("i64"), vec![sym("-"), sym("mx"), sym("mn")]]],
            vec![
                sym("while"),
                vec![sym("<"), sym("i"), sym("hi")],
                vec![
                    sym("if"),
                    vec![
                        sym("u<="),
                        vec![
                            sym("-"),
                            vec![sym("sext"), sym("i64"), vec![sym("loadx"), sym("i32"), sym("vp"), sym("i"), 4, 0]],
                            sym("mn")
                        ],
                        sym("span")
                    ],
                    vec![
                        sym("progn"),
                        vec![
                            sym("storex"),
                            sym("i32"),
                            sym("dst"),
                            sym("k"),
                            4,
                            0,
                            vec![sym("trunc"), sym("i32"), sym("i")]
                        ],
                        vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 1]]
                    ]
                ],
                vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
            ]
        ],
        vec![sym("ret"), sym("k")]
    ]], vec![sym("aarch64"), vec![
        sym("let"),
        vec![
            vec![
                sym("vmn"),
                vec![sym("vec"), sym("i32"), 4],
                vec![sym("vbcast"), vec![sym("vec"), sym("i32"), 4], sym("mn")]
            ],
            vec![
                sym("vmx"),
                vec![sym("vec"), sym("i32"), 4],
                vec![sym("vbcast"), vec![sym("vec"), sym("i32"), 4], sym("mx")]
            ],
            vec![sym("lut"), sym("i64"), vec![sym("val->i64"), vec![sym("data"), "rt_d_mask8_idx"]]],
            vec![sym("cur"), sym("ptr"), vec![sym("ptr+"), sym("vp"), vec![sym("shl"), sym("lo"), 2]]],
            vec![sym("i"), sym("i64"), sym("lo")],
            vec![sym("lim8"), sym("i64"), vec![sym("-"), sym("hi"), 7]],
            vec![sym("k"), sym("i64"), 0]
        ],
        vec![
            sym("while"),
            vec![sym("<"), sym("i"), sym("lim8")],
            vec![
                sym("let*"),
                vec![
                    vec![
                        sym("x0"),
                        vec![sym("vec"), sym("i32"), 4],
                        vec![sym("vload"), vec![sym("vec"), sym("i32"), 4], sym("cur"), 0]
                    ],
                    vec![
                        sym("x1"),
                        vec![sym("vec"), sym("i32"), 4],
                        vec![sym("vload"), vec![sym("vec"), sym("i32"), 4], sym("cur"), 16]
                    ],
                    vec![
                        sym("m0"),
                        sym("i64"),
                        vec![
                            sym("xor"),
                            vec![
                                sym("vmask"),
                                vec![sym("vor"), vec![sym("vgt"), sym("vmn"), sym("x0")], vec![sym("vgt"), sym("x0"), sym("vmx")]]
                            ],
                            15
                        ]
                    ],
                    vec![
                        sym("m1"),
                        sym("i64"),
                        vec![
                            sym("xor"),
                            vec![
                                sym("vmask"),
                                vec![sym("vor"), vec![sym("vgt"), sym("vmn"), sym("x1")], vec![sym("vgt"), sym("x1"), sym("vmx")]]
                            ],
                            15
                        ]
                    ],
                    vec![sym("m"), sym("i64"), vec![sym("or"), sym("m0"), vec![sym("shl"), sym("m1"), 4]]]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), sym("m"), 0],
                    vec![
                        sym("let"),
                        vec![
                            vec![sym("cnt"), sym("i64"), vec![sym("popcnt"), sym("m")]],
                            vec![
                                sym("w"),
                                sym("i64"),
                                vec![
                                    sym("load"),
                                    sym("i64"),
                                    vec![sym("i64->ptr"), vec![sym("+"), sym("lut"), vec![sym("shl"), sym("m"), 3]]],
                                    0
                                ]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("u<="), vec![sym("+"), sym("k"), 8], sym("k_lim")],
                            vec![
                                sym("progn"),
                                vec![
                                    sym("storex"),
                                    sym("i32"),
                                    sym("dst"),
                                    sym("k"),
                                    4,
                                    0,
                                    vec![sym("trunc"), sym("i32"), vec![sym("+"), sym("i"), vec![sym("and"), sym("w"), 7]]]
                                ],
                                vec![
                                    sym("storex"),
                                    sym("i32"),
                                    sym("dst"),
                                    sym("k"),
                                    4,
                                    4,
                                    vec![
                                        sym("trunc"),
                                        sym("i32"),
                                        vec![sym("+"), sym("i"), vec![sym("and"), vec![sym("shr"), sym("w"), 8], 7]]
                                    ]
                                ],
                                vec![
                                    sym("storex"),
                                    sym("i32"),
                                    sym("dst"),
                                    sym("k"),
                                    4,
                                    8,
                                    vec![
                                        sym("trunc"),
                                        sym("i32"),
                                        vec![sym("+"), sym("i"), vec![sym("and"), vec![sym("shr"), sym("w"), 16], 7]]
                                    ]
                                ],
                                vec![
                                    sym("storex"),
                                    sym("i32"),
                                    sym("dst"),
                                    sym("k"),
                                    4,
                                    12,
                                    vec![
                                        sym("trunc"),
                                        sym("i32"),
                                        vec![sym("+"), sym("i"), vec![sym("and"), vec![sym("shr"), sym("w"), 24], 7]]
                                    ]
                                ],
                                vec![
                                    sym("storex"),
                                    sym("i32"),
                                    sym("dst"),
                                    sym("k"),
                                    4,
                                    16,
                                    vec![
                                        sym("trunc"),
                                        sym("i32"),
                                        vec![sym("+"), sym("i"), vec![sym("and"), vec![sym("shr"), sym("w"), 32], 7]]
                                    ]
                                ],
                                vec![
                                    sym("storex"),
                                    sym("i32"),
                                    sym("dst"),
                                    sym("k"),
                                    4,
                                    20,
                                    vec![
                                        sym("trunc"),
                                        sym("i32"),
                                        vec![sym("+"), sym("i"), vec![sym("and"), vec![sym("shr"), sym("w"), 40], 7]]
                                    ]
                                ],
                                vec![
                                    sym("storex"),
                                    sym("i32"),
                                    sym("dst"),
                                    sym("k"),
                                    4,
                                    24,
                                    vec![
                                        sym("trunc"),
                                        sym("i32"),
                                        vec![sym("+"), sym("i"), vec![sym("and"), vec![sym("shr"), sym("w"), 48], 7]]
                                    ]
                                ],
                                vec![
                                    sym("storex"),
                                    sym("i32"),
                                    sym("dst"),
                                    sym("k"),
                                    4,
                                    28,
                                    vec![
                                        sym("trunc"),
                                        sym("i32"),
                                        vec![sym("+"), sym("i"), vec![sym("and"), vec![sym("shr"), sym("w"), 56], 7]]
                                    ]
                                ],
                                vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), sym("cnt")]]
                            ],
                            vec![
                                sym("let"),
                                vec![vec![sym("rem"), sym("i64"), sym("cnt")]],
                                vec![
                                    sym("while"),
                                    vec![sym(">"), sym("rem"), 0],
                                    vec![
                                        sym("storex"),
                                        sym("i32"),
                                        sym("dst"),
                                        sym("k"),
                                        4,
                                        0,
                                        vec![sym("trunc"), sym("i32"), vec![sym("+"), sym("i"), vec![sym("and"), sym("w"), 7]]]
                                    ],
                                    vec![sym("set!"), sym("w"), vec![sym("shr"), sym("w"), 8]],
                                    vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 1]],
                                    vec![sym("set!"), sym("rem"), vec![sym("-"), sym("rem"), 1]]
                                ]
                            ]
                        ]
                    ]
                ],
                vec![sym("set!"), sym("cur"), vec![sym("ptr+"), sym("cur"), 32]],
                vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 8]]
            ]
        ],
        vec![
            sym("let"),
            vec![vec![sym("span"), sym("i64"), vec![sym("-"), sym("mx"), sym("mn")]]],
            vec![
                sym("while"),
                vec![sym("<"), sym("i"), sym("hi")],
                vec![
                    sym("if"),
                    vec![
                        sym("u<="),
                        vec![
                            sym("-"),
                            vec![sym("sext"), sym("i64"), vec![sym("loadx"), sym("i32"), sym("vp"), sym("i"), 4, 0]],
                            sym("mn")
                        ],
                        sym("span")
                    ],
                    vec![
                        sym("progn"),
                        vec![
                            sym("storex"),
                            sym("i32"),
                            sym("dst"),
                            sym("k"),
                            4,
                            0,
                            vec![sym("trunc"), sym("i32"), sym("i")]
                        ],
                        vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 1]]
                    ]
                ],
                vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
            ]
        ],
        vec![sym("ret"), sym("k")]
    ]], vec![sym("portable"), vec![sym("ret"), 0]]]]]
}

/// AVX2 32B/iter unsigned lexicographic byte comparator kernel for rt_w1d_cmp_bytes (returns -1/0/1).
// local
fn xa_air_rt_w1d_simd_cmp_bytes() -> Val {
    vec![vec![
        sym("routine"),
        "rt_w1x_cmp_bytes_avx",
        vec![
            vec![sym("pa"), sym("ptr")],
            vec![sym("pb"), sym("ptr")],
            vec![sym("lim"), sym("i64")],
            vec![sym("tie"), sym("i64")]
        ],
        sym("->"),
        vec![sym("i64")],
        vec![sym("attrs"), sym("noguard")],
        vec![
            sym("impl"),
            vec![
                sym("x86-64"),
                vec![
                    sym("let"),
                    vec![vec![sym("i"), sym("i64"), 0]],
                    vec![
                        sym("while"),
                        vec![sym("<="), vec![sym("+"), sym("i"), 32], sym("lim")],
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("m"),
                                    sym("i64"),
                                    vec![
                                        sym("vmask"),
                                        vec![
                                            sym("veq"),
                                            vec![sym("vload"), vec![sym("vec"), sym("i8"), 32], sym("pa"), sym("i")],
                                            vec![sym("vload"), vec![sym("vec"), sym("i8"), 32], sym("pb"), sym("i")]
                                        ]
                                    ]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("!="), sym("m"), 4294967295],
                                vec![
                                    sym("let"),
                                    vec![
                                        vec![
                                            sym("k"),
                                            sym("i64"),
                                            vec![sym("+"), sym("i"), vec![sym("ctz"), vec![sym("xor"), sym("m"), 4294967295]]]
                                        ]
                                    ],
                                    vec![sym("vzeroupper")],
                                    vec![
                                        sym("ret"),
                                        vec![
                                            sym("select"),
                                            vec![
                                                sym("<"),
                                                vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("pa"), sym("k")]],
                                                vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("pb"), sym("k")]]
                                            ],
                                            -1,
                                            1
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 32]]
                    ],
                    vec![sym("vzeroupper")],
                    vec![
                        sym("if"),
                        vec![sym("<="), vec![sym("+"), sym("i"), 16], sym("lim")],
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("m"),
                                    sym("i64"),
                                    vec![
                                        sym("vmask"),
                                        vec![
                                            sym("veq"),
                                            vec![sym("vload"), vec![sym("vec"), sym("i8"), 16], sym("pa"), sym("i")],
                                            vec![sym("vload"), vec![sym("vec"), sym("i8"), 16], sym("pb"), sym("i")]
                                        ]
                                    ]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("!="), sym("m"), 65535],
                                vec![
                                    sym("let"),
                                    vec![
                                        vec![
                                            sym("k"),
                                            sym("i64"),
                                            vec![sym("+"), sym("i"), vec![sym("ctz"), vec![sym("xor"), sym("m"), 65535]]]
                                        ]
                                    ],
                                    vec![
                                        sym("ret"),
                                        vec![
                                            sym("select"),
                                            vec![
                                                sym("<"),
                                                vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("pa"), sym("k")]],
                                                vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("pb"), sym("k")]]
                                            ],
                                            -1,
                                            1
                                        ]
                                    ]
                                ]
                            ],
                            vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 16]]
                        ]
                    ],
                    vec![
                        sym("while"),
                        vec![sym("<="), vec![sym("+"), sym("i"), 8], sym("lim")],
                        vec![
                            sym("let"),
                            vec![
                                vec![sym("wa"), sym("i64"), vec![sym("load"), sym("i64"), sym("pa"), sym("i")]],
                                vec![sym("wb"), sym("i64"), vec![sym("load"), sym("i64"), sym("pb"), sym("i")]]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("!="), sym("wa"), sym("wb")],
                                vec![
                                    sym("let"),
                                    vec![
                                        vec![
                                            sym("k"),
                                            sym("i64"),
                                            vec![
                                                sym("+"),
                                                sym("i"),
                                                vec![sym("shr"), vec![sym("ctz"), vec![sym("xor"), sym("wa"), sym("wb")]], 3]
                                            ]
                                        ]
                                    ],
                                    vec![
                                        sym("ret"),
                                        vec![
                                            sym("select"),
                                            vec![
                                                sym("<"),
                                                vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("pa"), sym("k")]],
                                                vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("pb"), sym("k")]]
                                            ],
                                            -1,
                                            1
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 8]]
                    ],
                    vec![
                        sym("while"),
                        vec![sym("<"), sym("i"), sym("lim")],
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("ca"),
                                    sym("i64"),
                                    vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("pa"), sym("i")]]
                                ],
                                vec![
                                    sym("cb"),
                                    sym("i64"),
                                    vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("pb"), sym("i")]]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("!="), sym("ca"), sym("cb")],
                                vec![sym("ret"), vec![sym("select"), vec![sym("<"), sym("ca"), sym("cb")], -1, 1]]
                            ]
                        ],
                        vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                    ],
                    vec![sym("ret"), sym("tie")]
                ]
            ],
            vec![sym("portable"), vec![sym("ret"), 0]]
        ]
    ]]
}

/// Packed i32 range bitmask & f64 mul-add1 SIMD kernels (AVX2 + AArch64 NEON + x86-64 SSE2).
// local
fn xa_air_rt_w1d_simd_filter_i32b() -> Val {
    vec![vec![sym("routine"), "rt_w1x_i32_mask_range_avx", vec![
        vec![sym("vp"), sym("ptr")],
        vec![sym("dst"), sym("ptr")],
        vec![sym("lo"), sym("i64")],
        vec![sym("hi"), sym("i64")],
        vec![sym("mn"), sym("i64")],
        vec![sym("mx"), sym("i64")]
    ], sym("->"), None, vec![sym("attrs"), sym("noguard")], vec![
        sym("impl"),
        vec![
            sym("x86-64"),
            vec![
                sym("let*"),
                vec![
                    vec![
                        sym("vmn"),
                        vec![sym("vec"), sym("i32"), 8],
                        vec![sym("vbcast"), vec![sym("vec"), sym("i32"), 8], sym("mn")]
                    ],
                    vec![
                        sym("vmx"),
                        vec![sym("vec"), sym("i32"), 8],
                        vec![sym("vbcast"), vec![sym("vec"), sym("i32"), 8], sym("mx")]
                    ],
                    vec![sym("cur"), sym("ptr"), vec![sym("ptr+"), sym("vp"), vec![sym("shl"), sym("lo"), 2]]],
                    vec![sym("dp"), sym("ptr"), sym("dst")],
                    vec![sym("n"), sym("i64"), vec![sym("-"), sym("hi"), sym("lo")]],
                    vec![sym("k"), sym("i64"), vec![sym("shr"), sym("n"), 4]]
                ],
                vec![
                    sym("while"),
                    vec![sym(">"), sym("k"), 0],
                    vec![
                        sym("let*"),
                        vec![
                            vec![
                                sym("x0"),
                                vec![sym("vec"), sym("i32"), 8],
                                vec![sym("vload"), vec![sym("vec"), sym("i32"), 8], sym("cur"), 0]
                            ],
                            vec![
                                sym("x1"),
                                vec![sym("vec"), sym("i32"), 8],
                                vec![sym("vload"), vec![sym("vec"), sym("i32"), 8], sym("cur"), 32]
                            ],
                            vec![
                                sym("m0"),
                                sym("i64"),
                                vec![
                                    sym("xor"),
                                    vec![
                                        sym("vmask"),
                                        vec![sym("vor"), vec![sym("vgt"), sym("vmn"), sym("x0")], vec![sym("vgt"), sym("x0"), sym("vmx")]]
                                    ],
                                    255
                                ]
                            ],
                            vec![
                                sym("m1"),
                                sym("i64"),
                                vec![
                                    sym("xor"),
                                    vec![
                                        sym("vmask"),
                                        vec![sym("vor"), vec![sym("vgt"), sym("vmn"), sym("x1")], vec![sym("vgt"), sym("x1"), sym("vmx")]]
                                    ],
                                    255
                                ]
                            ]
                        ],
                        vec![sym("store"), sym("i8"), sym("dp"), 0, vec![sym("trunc"), sym("i8"), sym("m0")]],
                        vec![sym("store"), sym("i8"), sym("dp"), 1, vec![sym("trunc"), sym("i8"), sym("m1")]],
                        vec![sym("set!"), sym("dp"), vec![sym("ptr+"), sym("dp"), 2]],
                        vec![sym("set!"), sym("cur"), vec![sym("ptr+"), sym("cur"), 64]],
                        vec![sym("set!"), sym("k"), vec![sym("-"), sym("k"), 1]]
                    ]
                ],
                vec![sym("vzeroupper")],
                vec![
                    sym("let"),
                    vec![
                        vec![sym("rem_b"), sym("i64"), vec![sym("and"), sym("n"), -16]],
                        vec![sym("span"), sym("i64"), vec![sym("-"), sym("mx"), sym("mn")]]
                    ],
                    vec![
                        sym("while"),
                        vec![sym("<"), sym("rem_b"), sym("n")],
                        vec![
                            sym("let"),
                            vec![
                                vec![sym("b"), sym("i64"), 0],
                                vec![sym("bit"), sym("i64"), 0],
                                vec![
                                    sym("lim"),
                                    sym("i64"),
                                    vec![
                                        sym("select"),
                                        vec![sym("<"), vec![sym("+"), sym("rem_b"), 8], sym("n")],
                                        vec![sym("+"), sym("rem_b"), 8],
                                        sym("n")
                                    ]
                                ]
                            ],
                            vec![
                                sym("while"),
                                vec![sym("<"), vec![sym("+"), sym("rem_b"), sym("bit")], sym("lim")],
                                vec![
                                    sym("if"),
                                    vec![
                                        sym("u<="),
                                        vec![
                                            sym("-"),
                                            vec![
                                                sym("sext"),
                                                sym("i64"),
                                                vec![
                                                    sym("loadx"),
                                                    sym("i32"),
                                                    sym("vp"),
                                                    vec![sym("+"), sym("lo"), vec![sym("+"), sym("rem_b"), sym("bit")]],
                                                    4,
                                                    0
                                                ]
                                            ],
                                            sym("mn")
                                        ],
                                        sym("span")
                                    ],
                                    vec![sym("set!"), sym("b"), vec![sym("or"), sym("b"), vec![sym("shl"), 1, sym("bit")]]]
                                ],
                                vec![sym("set!"), sym("bit"), vec![sym("+"), sym("bit"), 1]]
                            ],
                            vec![sym("store"), sym("i8"), sym("dp"), 0, vec![sym("trunc"), sym("i8"), sym("b")]],
                            vec![sym("set!"), sym("dp"), vec![sym("ptr+"), sym("dp"), 1]],
                            vec![sym("set!"), sym("rem_b"), vec![sym("+"), sym("rem_b"), 8]]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("aarch64"),
            vec![
                sym("let*"),
                vec![
                    vec![
                        sym("vmn"),
                        vec![sym("vec"), sym("i32"), 4],
                        vec![sym("vbcast"), vec![sym("vec"), sym("i32"), 4], sym("mn")]
                    ],
                    vec![
                        sym("vmx"),
                        vec![sym("vec"), sym("i32"), 4],
                        vec![sym("vbcast"), vec![sym("vec"), sym("i32"), 4], sym("mx")]
                    ],
                    vec![sym("cur"), sym("ptr"), vec![sym("ptr+"), sym("vp"), vec![sym("shl"), sym("lo"), 2]]],
                    vec![sym("dp"), sym("ptr"), sym("dst")],
                    vec![sym("n"), sym("i64"), vec![sym("-"), sym("hi"), sym("lo")]],
                    vec![sym("k"), sym("i64"), vec![sym("shr"), sym("n"), 3]]
                ],
                vec![
                    sym("while"),
                    vec![sym(">"), sym("k"), 0],
                    vec![
                        sym("let*"),
                        vec![
                            vec![
                                sym("x0"),
                                vec![sym("vec"), sym("i32"), 4],
                                vec![sym("vload"), vec![sym("vec"), sym("i32"), 4], sym("cur"), 0]
                            ],
                            vec![
                                sym("x1"),
                                vec![sym("vec"), sym("i32"), 4],
                                vec![sym("vload"), vec![sym("vec"), sym("i32"), 4], sym("cur"), 16]
                            ],
                            vec![
                                sym("m0"),
                                sym("i64"),
                                vec![
                                    sym("xor"),
                                    vec![
                                        sym("vmask"),
                                        vec![sym("vor"), vec![sym("vgt"), sym("vmn"), sym("x0")], vec![sym("vgt"), sym("x0"), sym("vmx")]]
                                    ],
                                    15
                                ]
                            ],
                            vec![
                                sym("m1"),
                                sym("i64"),
                                vec![
                                    sym("xor"),
                                    vec![
                                        sym("vmask"),
                                        vec![sym("vor"), vec![sym("vgt"), sym("vmn"), sym("x1")], vec![sym("vgt"), sym("x1"), sym("vmx")]]
                                    ],
                                    15
                                ]
                            ]
                        ],
                        vec![
                            sym("store"),
                            sym("i8"),
                            sym("dp"),
                            0,
                            vec![sym("trunc"), sym("i8"), vec![sym("or"), sym("m0"), vec![sym("shl"), sym("m1"), 4]]]
                        ],
                        vec![sym("set!"), sym("dp"), vec![sym("ptr+"), sym("dp"), 1]],
                        vec![sym("set!"), sym("cur"), vec![sym("ptr+"), sym("cur"), 32]],
                        vec![sym("set!"), sym("k"), vec![sym("-"), sym("k"), 1]]
                    ]
                ],
                vec![
                    sym("let"),
                    vec![
                        vec![sym("rem"), sym("i64"), vec![sym("and"), sym("n"), -8]],
                        vec![sym("span"), sym("i64"), vec![sym("-"), sym("mx"), sym("mn")]]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("<"), sym("rem"), sym("n")],
                        vec![
                            sym("let"),
                            vec![vec![sym("b"), sym("i64"), 0], vec![sym("bit"), sym("i64"), 0]],
                            vec![
                                sym("while"),
                                vec![sym("<"), vec![sym("+"), sym("rem"), sym("bit")], sym("n")],
                                vec![
                                    sym("if"),
                                    vec![
                                        sym("u<="),
                                        vec![
                                            sym("-"),
                                            vec![
                                                sym("sext"),
                                                sym("i64"),
                                                vec![
                                                    sym("loadx"),
                                                    sym("i32"),
                                                    sym("vp"),
                                                    vec![sym("+"), sym("lo"), vec![sym("+"), sym("rem"), sym("bit")]],
                                                    4,
                                                    0
                                                ]
                                            ],
                                            sym("mn")
                                        ],
                                        sym("span")
                                    ],
                                    vec![sym("set!"), sym("b"), vec![sym("or"), sym("b"), vec![sym("shl"), 1, sym("bit")]]]
                                ],
                                vec![sym("set!"), sym("bit"), vec![sym("+"), sym("bit"), 1]]
                            ],
                            vec![sym("store"), sym("i8"), sym("dp"), 0, vec![sym("trunc"), sym("i8"), sym("b")]]
                        ]
                    ]
                ]
            ]
        ],
        vec![sym("portable"), vec![sym("ret")]]
    ]], vec![
        sym("routine"),
        "rt_w1x_f64_mul_add1_avx",
        vec![
            vec![sym("pa"), sym("ptr")],
            vec![sym("pb"), sym("ptr")],
            vec![sym("pd"), sym("ptr")],
            vec![sym("n"), sym("i64")],
            vec![sym("alpha"), sym("f64")],
            vec![sym("one"), sym("f64")]
        ],
        sym("->"),
        None,
        vec![sym("attrs"), sym("noguard")],
        vec![
            sym("impl"),
            vec![
                sym("x86-64"),
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("va"),
                            vec![sym("vec"), sym("f64"), 4],
                            vec![sym("vbcast"), vec![sym("vec"), sym("f64"), 4], sym("alpha")]
                        ],
                        vec![
                            sym("v1"),
                            vec![sym("vec"), sym("f64"), 4],
                            vec![sym("vbcast"), vec![sym("vec"), sym("f64"), 4], sym("one")]
                        ],
                        vec![sym("ca"), sym("ptr"), sym("pa")],
                        vec![sym("cb"), sym("ptr"), sym("pb")],
                        vec![sym("cd"), sym("ptr"), sym("pd")],
                        vec![sym("k"), sym("i64"), vec![sym("shr"), sym("n"), 3]]
                    ],
                    vec![
                        sym("while"),
                        vec![sym(">"), sym("k"), 0],
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("a0"),
                                    vec![sym("vec"), sym("f64"), 4],
                                    vec![sym("vload"), vec![sym("vec"), sym("f64"), 4], sym("ca"), 0]
                                ],
                                vec![
                                    sym("a1"),
                                    vec![sym("vec"), sym("f64"), 4],
                                    vec![sym("vload"), vec![sym("vec"), sym("f64"), 4], sym("ca"), 32]
                                ],
                                vec![
                                    sym("b0"),
                                    vec![sym("vec"), sym("f64"), 4],
                                    vec![sym("vload"), vec![sym("vec"), sym("f64"), 4], sym("cb"), 0]
                                ],
                                vec![
                                    sym("b1"),
                                    vec![sym("vec"), sym("f64"), 4],
                                    vec![sym("vload"), vec![sym("vec"), sym("f64"), 4], sym("cb"), 32]
                                ]
                            ],
                            vec![
                                sym("vstore"),
                                vec![sym("vec"), sym("f64"), 4],
                                sym("cd"),
                                0,
                                vec![sym("vmul"), sym("a0"), vec![sym("vadd"), sym("v1"), vec![sym("vmul"), sym("va"), sym("b0")]]]
                            ],
                            vec![
                                sym("vstore"),
                                vec![sym("vec"), sym("f64"), 4],
                                sym("cd"),
                                32,
                                vec![sym("vmul"), sym("a1"), vec![sym("vadd"), sym("v1"), vec![sym("vmul"), sym("va"), sym("b1")]]]
                            ],
                            vec![sym("set!"), sym("ca"), vec![sym("ptr+"), sym("ca"), 64]],
                            vec![sym("set!"), sym("cb"), vec![sym("ptr+"), sym("cb"), 64]],
                            vec![sym("set!"), sym("cd"), vec![sym("ptr+"), sym("cd"), 64]],
                            vec![sym("set!"), sym("k"), vec![sym("-"), sym("k"), 1]]
                        ]
                    ],
                    vec![sym("vzeroupper")],
                    vec![
                        sym("let"),
                        vec![vec![sym("i"), sym("i64"), vec![sym("and"), sym("n"), -8]]],
                        vec![
                            sym("while"),
                            vec![sym("<"), sym("i"), sym("n")],
                            vec![
                                sym("storex"),
                                sym("f64"),
                                sym("pd"),
                                sym("i"),
                                8,
                                0,
                                vec![
                                    sym("fmul"),
                                    vec![sym("loadx"), sym("f64"), sym("pa"), sym("i"), 8, 0],
                                    vec![
                                        sym("fadd"),
                                        1.0,
                                        vec![sym("fmul"), sym("alpha"), vec![sym("loadx"), sym("f64"), sym("pb"), sym("i"), 8, 0]]
                                    ]
                                ]
                            ],
                            vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                        ]
                    ]
                ]
            ],
            vec![sym("portable"), vec![sym("ret")]]
        ]
    ], vec![
        sym("routine"),
        "rt_w1x_f64_mul_add1_sse",
        vec![
            vec![sym("pa"), sym("ptr")],
            vec![sym("pb"), sym("ptr")],
            vec![sym("pd"), sym("ptr")],
            vec![sym("n"), sym("i64")],
            vec![sym("alpha"), sym("f64")],
            vec![sym("one"), sym("f64")]
        ],
        sym("->"),
        None,
        vec![sym("attrs"), sym("noguard")],
        vec![
            sym("impl"),
            vec![
                sym("x86-64"),
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("va"),
                            vec![sym("vec"), sym("f64"), 2],
                            vec![sym("vbcast"), vec![sym("vec"), sym("f64"), 2], sym("alpha")]
                        ],
                        vec![
                            sym("v1"),
                            vec![sym("vec"), sym("f64"), 2],
                            vec![sym("vbcast"), vec![sym("vec"), sym("f64"), 2], sym("one")]
                        ],
                        vec![sym("ca"), sym("ptr"), sym("pa")],
                        vec![sym("cb"), sym("ptr"), sym("pb")],
                        vec![sym("cd"), sym("ptr"), sym("pd")],
                        vec![sym("k"), sym("i64"), vec![sym("shr"), sym("n"), 2]]
                    ],
                    vec![
                        sym("while"),
                        vec![sym(">"), sym("k"), 0],
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("a0"),
                                    vec![sym("vec"), sym("f64"), 2],
                                    vec![sym("vload"), vec![sym("vec"), sym("f64"), 2], sym("ca"), 0]
                                ],
                                vec![
                                    sym("a1"),
                                    vec![sym("vec"), sym("f64"), 2],
                                    vec![sym("vload"), vec![sym("vec"), sym("f64"), 2], sym("ca"), 16]
                                ],
                                vec![
                                    sym("b0"),
                                    vec![sym("vec"), sym("f64"), 2],
                                    vec![sym("vload"), vec![sym("vec"), sym("f64"), 2], sym("cb"), 0]
                                ],
                                vec![
                                    sym("b1"),
                                    vec![sym("vec"), sym("f64"), 2],
                                    vec![sym("vload"), vec![sym("vec"), sym("f64"), 2], sym("cb"), 16]
                                ]
                            ],
                            vec![
                                sym("vstore"),
                                vec![sym("vec"), sym("f64"), 2],
                                sym("cd"),
                                0,
                                vec![sym("vmul"), sym("a0"), vec![sym("vadd"), sym("v1"), vec![sym("vmul"), sym("va"), sym("b0")]]]
                            ],
                            vec![
                                sym("vstore"),
                                vec![sym("vec"), sym("f64"), 2],
                                sym("cd"),
                                16,
                                vec![sym("vmul"), sym("a1"), vec![sym("vadd"), sym("v1"), vec![sym("vmul"), sym("va"), sym("b1")]]]
                            ],
                            vec![sym("set!"), sym("ca"), vec![sym("ptr+"), sym("ca"), 32]],
                            vec![sym("set!"), sym("cb"), vec![sym("ptr+"), sym("cb"), 32]],
                            vec![sym("set!"), sym("cd"), vec![sym("ptr+"), sym("cd"), 32]],
                            vec![sym("set!"), sym("k"), vec![sym("-"), sym("k"), 1]]
                        ]
                    ],
                    vec![
                        sym("let"),
                        vec![vec![sym("i"), sym("i64"), vec![sym("and"), sym("n"), -4]]],
                        vec![
                            sym("while"),
                            vec![sym("<"), sym("i"), sym("n")],
                            vec![
                                sym("storex"),
                                sym("f64"),
                                sym("pd"),
                                sym("i"),
                                8,
                                0,
                                vec![
                                    sym("fmul"),
                                    vec![sym("loadx"), sym("f64"), sym("pa"), sym("i"), 8, 0],
                                    vec![
                                        sym("fadd"),
                                        1.0,
                                        vec![sym("fmul"), sym("alpha"), vec![sym("loadx"), sym("f64"), sym("pb"), sym("i"), 8, 0]]
                                    ]
                                ]
                            ],
                            vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                        ]
                    ]
                ]
            ],
            vec![sym("portable"), vec![sym("ret")]]
        ]
    ]]
}

/// Assembles all register-resident SIMD kernels behind the vector, equality, fill, and byte-scan primitives.
pub fn xa_air_rt_w1d_x64_simd_routines() -> Val {
    xa_append_fast(
        xa_air_rt_w1d_x64_ew_routines(),
        xa_air_rt_w1d_share_x64_arms(xa_air_rt_w1d_a64_shared(), xa_air_rt_w1d_concat(vec![
            xa_air_rt_w1d_simd_part_01_06(),
            xa_air_rt_w1d_simd_part_07(),
            xa_air_rt_w1d_simd_part_07b(),
            xa_air_rt_w1d_simd_part_08(),
            xa_air_rt_w1d_simd_part_08b(),
            xa_air_rt_w1d_simd_part_09(),
            xa_air_rt_w1d_simd_filter_i32(),
            xa_air_rt_w1d_simd_cmp_bytes(),
            xa_air_rt_w1d_simd_filter_i32b(),
            xa_air_rt_w1d_simd_mask_f64(),
            xa_air_rt_w1d_simd_extra_a(),
            xa_air_rt_w1d_simd_extra_b()
        ]), None)
    )
}

/// Maps f64 symbol `v` to its signed-orderable raw bit representation (NaN last).
// local
fn xa_air_rt_w1d_f64_ord(v: Val) -> Val {
    xa_air_rt_tmpl_s1(vec![
        sym("select"),
        vec![sym("f-ord"), sym("$x0"), sym("$x0")],
        vec![sym("f64->bits"), sym("$x0")],
        9223372036854775807
    ], sym("$x0"), v)
}

/// Builds the exact IEEE total-order tie-breaker on `(k1, p1)` vs `(k2, p2)` for `rt_w1d_heap_down_max`.
// local
fn xa_air_rt_w1d_f64_pair_tie(k1: Val, p1: Val, k2: Val, p2: Val, extra_binds: Val, tail_forms: Val) -> Val {
    let cmp = vec![
        vec![
            sym("set!"),
            sym("ta"),
            vec![sym("xor"), sym("ta"), vec![sym("shr"), vec![sym("sar"), sym("ta"), 63], 1]]
        ],
        vec![
            sym("set!"),
            sym("tb"),
            vec![sym("xor"), sym("tb"), vec![sym("shr"), vec![sym("sar"), sym("tb"), 63], 1]]
        ],
        vec![sym("set!"), sym("d"), vec![sym("select"), vec![sym("=="), sym("ta"), sym("tb")], 0, 1]],
        vec![sym("if"), vec![sym("<"), sym("ta"), sym("tb")], vec![sym("set!"), sym("d"), -1]]
    ];
    xa_air_rt_tmpl_subst(vec![
        sym("let"),
        vec![
            vec![sym("ta"), sym("i64"), sym("$x0")],
            vec![sym("tb"), sym("i64"), sym("$x1")],
            vec![sym("$@"), sym("$x2")]
        ],
        vec![sym("$@"), sym("$x3")],
        vec![sym("if"), vec![sym("=="), sym("d"), 0], cons(sym("progn"), sym("$x4"))],
        vec![
            sym("if"),
            vec![sym("=="), sym("d"), 0],
            vec![
                sym("progn"),
                vec![sym("set!"), sym("ta"), vec![sym("f64->bits"), sym("$x5")]],
                vec![sym("set!"), sym("tb"), vec![sym("f64->bits"), sym("$x6")]],
                vec![sym("set!"), sym("d"), vec![sym("select"), vec![sym("=="), sym("ta"), sym("tb")], 0, 1]],
                vec![sym("if"), vec![sym("<"), sym("ta"), sym("tb")], vec![sym("set!"), sym("d"), -1]]
            ]
        ],
        vec![
            sym("if"),
            vec![
                sym("and"),
                vec![sym("=="), sym("d"), 0],
                vec![sym("<"), vec![sym("f64->bits"), sym("$x7")], vec![sym("f64->bits"), sym("$x8")]]
            ],
            vec![sym("set!"), sym("d"), -1]
        ],
        vec![sym("$@"), sym("$x9")]
    ], vec![
        sym("$x0"),
        sym("$x1"),
        sym("$x2"),
        sym("$x3"),
        sym("$x4"),
        sym("$x5"),
        sym("$x6"),
        sym("$x7"),
        sym("$x8"),
        sym("$x9")
    ], vec![
        xa_air_rt_w1d_f64_ord(k1),
        xa_air_rt_w1d_f64_ord(k2),
        extra_binds,
        cmp,
        xa_air_rt_tmpl_s2(cons(vec![sym("set!"), sym("ta"), sym("$x0")], sym("$x1")), vec![sym("$x0"), sym("$x1")], xa_air_rt_w1d_f64_ord(p1), xa_air_rt_tmpl_s2(cons(vec![sym("set!"), sym("tb"), sym("$x0")], sym("$x1")), vec![sym("$x0"), sym("$x1")], xa_air_rt_w1d_f64_ord(p2), cmp)),
        k1,
        k2,
        p1,
        p2,
        tail_forms
    ])
}

/// Beam-block checks and the pair kernels (reversal and the result max-heap sift) shared by the beam builtins.
// local
fn xa_air_rt_w1d_beam_core() -> Val {
    xa_air_rt_tmpl_s2(vec![vec![
        sym("routine"),
        "rt_w1d_beam_chk",
        vec![vec![sym("s"), sym("val")], vec![sym("beam_v"), sym("val")]],
        sym("->"),
        vec![sym("i64")],
        vec![
            sym("let"),
            vec![
                vec![sym("ws"), sym("i64"), vec![sym("val->i64"), sym("s")]],
                vec![sym("wb"), sym("i64"), vec![sym("val->i64"), sym("beam_v")]]
            ],
            vec![
                sym("if"),
                vec![
                    sym("or"),
                    vec![sym("!="), vec![sym("and"), sym("ws"), 7], 5],
                    vec![
                        sym("!="),
                        vec![sym("and"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ws")], -5], 248],
                        56
                    ]
                ],
                vec![sym("progn"), vec![sym("call-void"), "rt_err_not_f64v", sym("ws")], vec![sym("ret"), 0]]
            ],
            vec![
                sym("if"),
                vec![sym("!="), vec![sym("and"), sym("wb"), 7], 0],
                vec![sym("progn"), vec![sym("call-void"), "rt_err_not_num"], vec![sym("ret"), 0]]
            ],
            vec![
                sym("let"),
                vec![
                    vec![sym("n"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ws")], 3]],
                    vec![sym("b"), sym("i64"), vec![sym("sar"), sym("wb"), 3]]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("or"),
                        vec![sym("<"), sym("b"), 0],
                        vec![sym(">"), sym("b"), sym("n")],
                        vec![sym(">"), vec![sym("+"), sym("b"), 4], sym("n")]
                    ],
                    vec![sym("progn"), vec![sym("call-void"), "rt_prim_oob"], vec![sym("ret"), 0]]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("sp"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("+"), sym("ws"), 11]]],
                        vec![sym("kf"), sym("f64"), vec![sym("loadx"), sym("f64"), sym("sp"), sym("b"), 8, 0]],
                        vec![sym("cf"), sym("f64"), vec![sym("loadx"), sym("f64"), sym("sp"), sym("b"), 8, 8]],
                        vec![sym("af"), sym("f64"), vec![sym("loadx"), sym("f64"), sym("sp"), sym("b"), 8, 16]],
                        vec![sym("k"), sym("i64"), vec![sym("f64->i64"), sym("kf")]],
                        vec![sym("c"), sym("i64"), vec![sym("f64->i64"), sym("cf")]],
                        vec![sym("a"), sym("i64"), vec![sym("f64->i64"), sym("af")]]
                    ],
                    vec![
                        sym("if"),
                        vec![
                            sym("or"),
                            vec![
                                sym("!="),
                                vec![sym("f64->bits"), vec![sym("i64->f64"), sym("k")]],
                                vec![sym("f64->bits"), sym("kf")]
                            ],
                            vec![
                                sym("!="),
                                vec![sym("f64->bits"), vec![sym("i64->f64"), sym("c")]],
                                vec![sym("f64->bits"), sym("cf")]
                            ],
                            vec![
                                sym("!="),
                                vec![sym("f64->bits"), vec![sym("i64->f64"), sym("a")]],
                                vec![sym("f64->bits"), sym("af")]
                            ],
                            vec![sym("<"), sym("k"), 0],
                            vec![sym("<"), sym("c"), 0],
                            vec![sym("<"), sym("a"), 0],
                            vec![sym(">"), sym("c"), sym("a")],
                            vec![sym(">"), sym("k"), sym("n")],
                            vec![sym(">"), sym("a"), sym("n")],
                            vec![
                                sym(">"),
                                vec![sym("+"), vec![sym("+"), sym("b"), 4], vec![sym("shl"), vec![sym("+"), sym("k"), sym("a")], 1]],
                                sym("n")
                            ]
                        ],
                        vec![sym("progn"), vec![sym("call-void"), "rt_prim_oob"], vec![sym("ret"), 0]]
                    ],
                    vec![sym("ret"), 1]
                ]
            ]
        ]
    ], vec![
        sym("routine"),
        "rt_w1d_pairs_reverse",
        vec![vec![sym("h"), sym("i64")], vec![sym("n"), sym("i64")]],
        sym("->"),
        None,
        vec![sym("attrs"), sym("noguard")],
        vec![
            sym("let"),
            vec![
                vec![sym("hp"), sym("ptr"), vec![sym("i64->ptr"), sym("h")]],
                vec![sym("i"), sym("i64"), 0],
                vec![sym("j"), sym("i64"), vec![sym("-"), sym("n"), 1]]
            ],
            vec![
                sym("while"),
                vec![sym("<"), sym("i"), sym("j")],
                vec![
                    sym("let"),
                    vec![
                        vec![sym("ka"), sym("f64"), vec![sym("loadx"), sym("f64"), sym("hp"), sym("i"), 16, 0]],
                        vec![sym("pa"), sym("f64"), vec![sym("loadx"), sym("f64"), sym("hp"), sym("i"), 16, 8]]
                    ],
                    vec![
                        sym("storex"),
                        sym("f64"),
                        sym("hp"),
                        sym("i"),
                        16,
                        0,
                        vec![sym("loadx"), sym("f64"), sym("hp"), sym("j"), 16, 0]
                    ],
                    vec![
                        sym("storex"),
                        sym("f64"),
                        sym("hp"),
                        sym("i"),
                        16,
                        8,
                        vec![sym("loadx"), sym("f64"), sym("hp"), sym("j"), 16, 8]
                    ],
                    vec![sym("storex"), sym("f64"), sym("hp"), sym("j"), 16, 0, sym("ka")],
                    vec![sym("storex"), sym("f64"), sym("hp"), sym("j"), 16, 8, sym("pa")]
                ],
                vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]],
                vec![sym("set!"), sym("j"), vec![sym("-"), sym("j"), 1]]
            ],
            vec![sym("ret")]
        ]
    ], vec![sym("routine"), "rt_w1d_heap_down_max", vec![
        vec![sym("h"), sym("i64")],
        vec![sym("n"), sym("i64")],
        vec![sym("i"), sym("i64")],
        vec![sym("key"), sym("f64")],
        vec![sym("pay"), sym("f64")],
        vec![sym("e"), sym("i64")]
    ], sym("->"), None, vec![sym("attrs"), sym("noguard")], vec![
        sym("let*"),
        vec![
            vec![sym("pe"), sym("i64"), vec![sym("+"), sym("h"), vec![sym("shl"), sym("n"), 4]]],
            vec![sym("dh"), sym("i64"), vec![sym("-"), 16, sym("h")]],
            vec![sym("pj"), sym("i64"), vec![sym("+"), sym("h"), vec![sym("shl"), sym("i"), 4]]],
            vec![sym("pl"), sym("i64"), vec![sym("+"), vec![sym("+"), sym("pj"), sym("pj")], sym("dh")]],
            vec![sym("x"), sym("f64"), sym("key")],
            vec![sym("y"), sym("f64"), sym("pay")],
            vec![sym("left"), sym("i64"), sym("e")]
        ],
        vec![
            sym("while"),
            vec![sym(">="), sym("left"), 0],
            vec![
                sym("while"),
                vec![sym("u<"), sym("pl"), sym("pe")],
                vec![
                    sym("let"),
                    vec![vec![sym("pc"), sym("i64"), sym("pl")], vec![sym("tie"), sym("i64"), 0]],
                    vec![
                        sym("if"),
                        vec![sym("<"), vec![sym("+"), sym("pl"), 16], sym("pe")],
                        vec![
                            sym("let"),
                            vec![
                                vec![sym("ck"), sym("f64"), vec![sym("load"), sym("f64"), vec![sym("i64->ptr"), sym("pl")], 0]],
                                vec![sym("rk"), sym("f64"), vec![sym("load"), sym("f64"), vec![sym("i64->ptr"), sym("pl")], 16]]
                            ],
                            vec![
                                sym("set!"),
                                sym("tie"),
                                vec![
                                    sym("select"),
                                    vec![sym("f<"), sym("ck"), sym("rk")],
                                    0,
                                    vec![sym("select"), vec![sym("f<"), sym("rk"), sym("ck")], 0, 1]
                                ]
                            ],
                            vec![
                                sym("set!"),
                                sym("pc"),
                                vec![sym("select"), vec![sym("f<"), sym("ck"), sym("rk")], vec![sym("+"), sym("pl"), 16], sym("pl")]
                            ]
                        ]
                    ],
                    vec![
                        sym("let"),
                        vec![vec![sym("ck"), sym("f64"), vec![sym("load"), sym("f64"), vec![sym("i64->ptr"), sym("pc")], 0]]],
                        vec![
                            sym("if"),
                            vec![sym("and"), vec![sym("=="), sym("tie"), 0], vec![sym("f<"), sym("x"), sym("ck")]],
                            vec![
                                sym("progn"),
                                vec![sym("store"), sym("f64"), vec![sym("i64->ptr"), sym("pj")], 0, sym("ck")],
                                vec![
                                    sym("store"),
                                    sym("f64"),
                                    vec![sym("i64->ptr"), sym("pj")],
                                    8,
                                    vec![sym("load"), sym("f64"), vec![sym("i64->ptr"), sym("pc")], 8]
                                ],
                                vec![sym("set!"), sym("pj"), sym("pc")],
                                vec![sym("set!"), sym("pl"), vec![sym("+"), vec![sym("+"), sym("pc"), sym("pc")], sym("dh")]]
                            ],
                            vec![
                                sym("set!"),
                                sym("pl"),
                                vec![
                                    sym("select"),
                                    vec![sym("and"), vec![sym("=="), sym("tie"), 0], vec![sym("f<"), sym("ck"), sym("x")]],
                                    sym("pe"),
                                    vec![sym("-"), 0, sym("pl")]
                                ]
                            ]
                        ]
                    ]
                ]
            ],
            vec![
                sym("if"),
                vec![sym("<"), sym("pl"), 0],
                vec![sym("set!"), sym("pl"), vec![sym("-"), 0, sym("pl")]]
            ],
            vec![
                sym("while"),
                vec![sym("<"), sym("pl"), sym("pe")],
                vec![
                    sym("let"),
                    vec![vec![sym("pc"), sym("i64"), sym("pl")], vec![sym("d"), sym("i64"), 1]],
                    vec![
                        sym("if"),
                        vec![sym("<"), vec![sym("+"), sym("pl"), 16], sym("pe")],
                        vec![
                            sym("let"),
                            vec![
                                vec![sym("ck"), sym("f64"), vec![sym("load"), sym("f64"), vec![sym("i64->ptr"), sym("pl")], 0]],
                                vec![sym("rk"), sym("f64"), vec![sym("load"), sym("f64"), vec![sym("i64->ptr"), sym("pl")], 16]]
                            ],
                            vec![
                                sym("if"),
                                vec![
                                    sym("=="),
                                    vec![
                                        sym("or"),
                                        vec![sym("select"), vec![sym("f<"), sym("ck"), sym("rk")], 1, 0],
                                        vec![sym("select"), vec![sym("f<"), sym("rk"), sym("ck")], 1, 0]
                                    ],
                                    0
                                ],
                                sym("$x0"),
                                vec![
                                    sym("set!"),
                                    sym("pc"),
                                    vec![sym("select"), vec![sym("f<"), sym("ck"), sym("rk")], vec![sym("+"), sym("pl"), 16], sym("pl")]
                                ]
                            ]
                        ]
                    ],
                    vec![
                        sym("let"),
                        vec![vec![sym("ck"), sym("f64"), vec![sym("load"), sym("f64"), vec![sym("i64->ptr"), sym("pc")], 0]]],
                        vec![sym("set!"), sym("d"), 1],
                        vec![
                            sym("if"),
                            vec![sym("f<"), sym("x"), sym("ck")],
                            vec![sym("set!"), sym("d"), -1],
                            vec![sym("if"), vec![sym("not"), vec![sym("f<"), sym("ck"), sym("x")]], sym("$x1")]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("<"), sym("d"), 0],
                            vec![
                                sym("progn"),
                                vec![sym("store"), sym("f64"), vec![sym("i64->ptr"), sym("pj")], 0, sym("ck")],
                                vec![
                                    sym("store"),
                                    sym("f64"),
                                    vec![sym("i64->ptr"), sym("pj")],
                                    8,
                                    vec![sym("load"), sym("f64"), vec![sym("i64->ptr"), sym("pc")], 8]
                                ],
                                vec![sym("set!"), sym("pj"), sym("pc")],
                                vec![sym("set!"), sym("pl"), vec![sym("+"), vec![sym("+"), sym("pc"), sym("pc")], sym("dh")]]
                            ],
                            vec![sym("set!"), sym("pl"), sym("pe")]
                        ]
                    ]
                ]
            ],
            vec![sym("store"), sym("f64"), vec![sym("i64->ptr"), sym("pj")], 0, sym("x")],
            vec![sym("store"), sym("f64"), vec![sym("i64->ptr"), sym("pj")], 8, sym("y")],
            vec![sym("set!"), sym("left"), vec![sym("-"), sym("left"), 1]],
            vec![
                sym("if"),
                vec![sym(">="), sym("left"), 0],
                vec![
                    sym("progn"),
                    vec![sym("set!"), sym("pe"), vec![sym("-"), sym("pe"), 16]],
                    vec![sym("set!"), sym("pj"), vec![sym("-"), 16, sym("dh")]],
                    vec![sym("set!"), sym("x"), vec![sym("load"), sym("f64"), vec![sym("i64->ptr"), sym("pe")], 0]],
                    vec![sym("set!"), sym("y"), vec![sym("load"), sym("f64"), vec![sym("i64->ptr"), sym("pe")], 8]],
                    vec![
                        sym("store"),
                        sym("f64"),
                        vec![sym("i64->ptr"), sym("pe")],
                        0,
                        vec![sym("load"), sym("f64"), vec![sym("i64->ptr"), sym("pj")], 0]
                    ],
                    vec![
                        sym("store"),
                        sym("f64"),
                        vec![sym("i64->ptr"), sym("pe")],
                        8,
                        vec![sym("load"), sym("f64"), vec![sym("i64->ptr"), sym("pj")], 8]
                    ],
                    vec![sym("set!"), sym("pl"), vec![sym("+"), sym("pj"), 16]]
                ]
            ]
        ],
        vec![sym("ret")]
    ]]], vec![sym("$x0"), sym("$x1")], xa_air_rt_w1d_f64_pair_tie(sym("ck"), sym("cp"), sym("rk"), sym("rp"), vec![
        vec![sym("cp"), sym("f64"), vec![sym("load"), sym("f64"), vec![sym("i64->ptr"), sym("pl")], 8]],
        vec![sym("rp"), sym("f64"), vec![sym("load"), sym("f64"), vec![sym("i64->ptr"), sym("pl")], 24]]
    ], vec![
        vec![
            sym("set!"),
            sym("pc"),
            vec![sym("select"), vec![sym("<"), sym("d"), 0], vec![sym("+"), sym("pl"), 16], sym("pl")]
        ]
    ]), xa_air_rt_w1d_f64_pair_tie(sym("x"), sym("y"), sym("ck"), sym("cp"), vec![vec![sym("cp"), sym("f64"), vec![sym("load"), sym("f64"), vec![sym("i64->ptr"), sym("pc")], 8]]], None))
}

/// Builds a pair-heap sift-up insertion block for candidate min-heap (`cp`, `f>`, `cn`) or result max-heap (`rp`, `f<`, `rn`).
// local
fn xa_air_rt_w1d_heap_sift_up(ptr_sym: Val, cmp_op: Val, cnt_sym: Val) -> Val {
    xa_air_rt_tmpl_s3(vec![
        sym("let"),
        vec![vec![sym("j"), sym("i64"), sym("$x0")], vec![sym("go"), sym("i64"), 1]],
        vec![
            sym("while"),
            vec![sym("and"), vec![sym("!="), sym("go"), 0], vec![sym(">"), sym("j"), 0]],
            vec![
                sym("let"),
                vec![vec![sym("pj"), sym("i64"), vec![sym("shr"), vec![sym("-"), sym("j"), 1], 1]]],
                vec![
                    sym("if"),
                    vec![sym("$x1"), vec![sym("loadx"), sym("f64"), sym("$x2"), sym("pj"), 16, 0], sym("key")],
                    vec![
                        sym("progn"),
                        vec![
                            sym("storex"),
                            sym("f64"),
                            sym("$x2"),
                            sym("j"),
                            16,
                            0,
                            vec![sym("loadx"), sym("f64"), sym("$x2"), sym("pj"), 16, 0]
                        ],
                        vec![
                            sym("storex"),
                            sym("f64"),
                            sym("$x2"),
                            sym("j"),
                            16,
                            8,
                            vec![sym("loadx"), sym("f64"), sym("$x2"), sym("pj"), 16, 8]
                        ],
                        vec![sym("set!"), sym("j"), sym("pj")]
                    ],
                    vec![sym("set!"), sym("go"), 0]
                ]
            ]
        ],
        vec![sym("storex"), sym("f64"), sym("$x2"), sym("j"), 16, 0, sym("key")],
        vec![sym("storex"), sym("f64"), sym("$x2"), sym("j"), 16, 8, sym("pf")],
        vec![sym("set!"), sym("$x0"), vec![sym("+"), sym("$x0"), 1]]
    ], vec![sym("$x0"), sym("$x1"), sym("$x2")], cnt_sym, cmp_op, ptr_sym)
}

/// Builds a pair-heap sift-down loop for result max-heap (`rp`, `f>`, `k`) or candidate min-heap (`hp`, `f<`, `n`).
// local
fn xa_air_rt_w1d_heap_sift_down_loop(ptr_sym: Val, cmp_op: Val, lim_sym: Val) -> Val {
    xa_air_rt_tmpl_s3(vec![
        sym("while"),
        vec![sym("!="), sym("go"), 0],
        vec![
            sym("let"),
            vec![vec![sym("l"), sym("i64"), vec![sym("+"), vec![sym("shl"), sym("j"), 1], 1]]],
            vec![
                sym("if"),
                vec![sym(">="), sym("l"), sym("$x0")],
                vec![sym("set!"), sym("go"), 0],
                vec![
                    sym("let*"),
                    vec![
                        vec![
                            sym("c"),
                            sym("i64"),
                            vec![
                                sym("if"),
                                vec![sym("<"), vec![sym("+"), sym("l"), 1], sym("$x0")],
                                vec![
                                    sym("select"),
                                    vec![
                                        sym("$x1"),
                                        vec![sym("loadx"), sym("f64"), sym("$x2"), vec![sym("+"), sym("l"), 1], 16, 0],
                                        vec![sym("loadx"), sym("f64"), sym("$x2"), sym("l"), 16, 0]
                                    ],
                                    vec![sym("+"), sym("l"), 1],
                                    sym("l")
                                ],
                                sym("l")
                            ]
                        ],
                        vec![sym("ck"), sym("f64"), vec![sym("loadx"), sym("f64"), sym("$x2"), sym("c"), 16, 0]]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("$x1"), sym("ck"), sym("key")],
                        vec![
                            sym("progn"),
                            vec![sym("storex"), sym("f64"), sym("$x2"), sym("j"), 16, 0, sym("ck")],
                            vec![
                                sym("storex"),
                                sym("f64"),
                                sym("$x2"),
                                sym("j"),
                                16,
                                8,
                                vec![sym("loadx"), sym("f64"), sym("$x2"), sym("c"), 16, 8]
                            ],
                            vec![sym("set!"), sym("j"), sym("c")]
                        ],
                        vec![sym("set!"), sym("go"), 0]
                    ]
                ]
            ]
        ]
    ], vec![sym("$x0"), sym("$x1"), sym("$x2")], lim_sym, cmp_op, ptr_sym)
}

/// Beam merge kernels: keys and payloads into a beam block's result heap and candidate heap (min-heap sift).
// local
fn xa_air_rt_w1d_beam_merge() -> Val {
    xa_air_rt_tmpl_s4(vec![
        vec![
            sym("routine"),
            "rt_w1d_beam_merge_run",
            vec![
                vec![sym("ws"), sym("i64")],
                vec![sym("ko"), sym("i64")],
                vec![sym("wi"), sym("i64")],
                vec![sym("io"), sym("i64")],
                vec![sym("cnt"), sym("i64")],
                vec![sym("b"), sym("i64")],
                vec![sym("wk"), sym("i64")]
            ],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("call-void"),
                "rt_w1d_beam_merge_core",
                sym("ws"),
                vec![sym("+"), vec![sym("+"), sym("ws"), 11], vec![sym("shl"), sym("ko"), 3]],
                vec![
                    sym("if"),
                    vec![sym("=="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("wi")], 3], 0],
                    0,
                    vec![sym("+"), vec![sym("+"), sym("wi"), 11], vec![sym("shl"), sym("io"), 2]]
                ],
                sym("io"),
                sym("cnt"),
                sym("b"),
                sym("wk")
            ],
            vec![sym("ret")]
        ],
        vec![
            sym("routine"),
            "rt_w1d_beam_merge_core",
            vec![
                vec![sym("ws"), sym("i64")],
                vec![sym("kp"), sym("i64")],
                vec![sym("ip"), sym("i64")],
                vec![sym("io"), sym("i64")],
                vec![sym("cnt"), sym("i64")],
                vec![sym("b"), sym("i64")],
                vec![sym("wk"), sym("i64")]
            ],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("sp"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("+"), sym("ws"), 11]]],
                    vec![
                        sym("k"),
                        sym("i64"),
                        vec![sym("f64->i64"), vec![sym("loadx"), sym("f64"), sym("sp"), sym("b"), 8, 0]]
                    ],
                    vec![
                        sym("cn"),
                        sym("i64"),
                        vec![sym("f64->i64"), vec![sym("loadx"), sym("f64"), sym("sp"), sym("b"), 8, 8]]
                    ],
                    vec![
                        sym("ccap"),
                        sym("i64"),
                        vec![sym("f64->i64"), vec![sym("loadx"), sym("f64"), sym("sp"), sym("b"), 8, 16]]
                    ],
                    vec![
                        sym("rn"),
                        sym("i64"),
                        vec![sym("f64->i64"), vec![sym("loadx"), sym("f64"), sym("sp"), sym("b"), 8, 24]]
                    ],
                    vec![
                        sym("rb"),
                        sym("i64"),
                        vec![sym("+"), vec![sym("+"), sym("ws"), 11], vec![sym("shl"), vec![sym("+"), sym("b"), 4], 3]]
                    ],
                    vec![sym("rp"), sym("ptr"), vec![sym("i64->ptr"), sym("rb")]],
                    vec![
                        sym("cp"),
                        sym("ptr"),
                        vec![sym("i64->ptr"), vec![sym("+"), sym("rb"), vec![sym("shl"), sym("k"), 4]]]
                    ],
                    vec![sym("nk"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("wk")], 3]],
                    vec![sym("i"), sym("i64"), 0]
                ],
                vec![
                    sym("if"),
                    vec![sym("or"), vec![sym("<"), sym("rn"), 0], vec![sym(">"), sym("rn"), sym("k")]],
                    vec![sym("set!"), sym("rn"), sym("k")]
                ],
                vec![sym("if"), vec![sym("<="), sym("k"), 0], vec![sym("set!"), sym("i"), sym("cnt")]],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("i"), sym("cnt")],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("kr"),
                                sym("f64"),
                                vec![sym("loadx"), sym("f64"), vec![sym("i64->ptr"), sym("kp")], sym("i"), 8, 0]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![
                                sym("or"),
                                vec![sym("<"), sym("rn"), sym("k")],
                                vec![sym("f<"), sym("kr"), vec![sym("load"), sym("f64"), sym("rp"), 0]]
                            ],
                            vec![
                                sym("let*"),
                                vec![
                                    vec![
                                        sym("key"),
                                        sym("f64"),
                                        vec![
                                            sym("if"),
                                            vec![sym("f=="), sym("kr"), sym("kr")],
                                            sym("kr"),
                                            vec![sym("bits->f64"), 9218868437227405312]
                                        ]
                                    ],
                                    vec![
                                        sym("p"),
                                        sym("i64"),
                                        vec![
                                            sym("if"),
                                            vec![sym("=="), sym("ip"), 0],
                                            vec![sym("+"), sym("io"), sym("i")],
                                            vec![
                                                sym("sext"),
                                                sym("i64"),
                                                vec![sym("loadx"), sym("i32"), vec![sym("i64->ptr"), sym("ip")], sym("i"), 4, 0]
                                            ]
                                        ]
                                    ],
                                    vec![sym("pf"), sym("f64"), vec![sym("i64->f64"), sym("p")]]
                                ],
                                vec![sym("if"), vec![sym("<"), sym("cn"), sym("ccap")], sym("$x0")],
                                vec![
                                    sym("if"),
                                    vec![
                                        sym("or"),
                                        vec![sym("=="), sym("nk"), 0],
                                        vec![
                                            sym("=="),
                                            vec![
                                                sym("zext"),
                                                sym("i64"),
                                                vec![sym("loadx"), sym("i8"), vec![sym("i64->ptr"), vec![sym("+"), sym("wk"), 11]], sym("p"), 1, 0]
                                            ],
                                            0
                                        ]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym("<"), sym("rn"), sym("k")],
                                        sym("$x1"),
                                        vec![
                                            sym("let"),
                                            vec![vec![sym("j"), sym("i64"), 0], vec![sym("go"), sym("i64"), 1]],
                                            sym("$x2"),
                                            vec![sym("storex"), sym("f64"), sym("rp"), sym("j"), 16, 0, sym("key")],
                                            vec![sym("storex"), sym("f64"), sym("rp"), sym("j"), 16, 8, sym("pf")]
                                        ]
                                    ]
                                ]
                            ]
                        ]
                    ],
                    vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                ],
                vec![sym("storex"), sym("f64"), sym("sp"), sym("b"), 8, 8, vec![sym("i64->f64"), sym("cn")]],
                vec![sym("storex"), sym("f64"), sym("sp"), sym("b"), 8, 24, vec![sym("i64->f64"), sym("rn")]],
                vec![sym("ret")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1d_heap_down_min",
            vec![
                vec![sym("h"), sym("i64")],
                vec![sym("n"), sym("i64")],
                vec![sym("i"), sym("i64")],
                vec![sym("key"), sym("f64")],
                vec![sym("pay"), sym("f64")]
            ],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![sym("hp"), sym("ptr"), vec![sym("i64->ptr"), sym("h")]],
                    vec![sym("j"), sym("i64"), sym("i")],
                    vec![sym("go"), sym("i64"), 1]
                ],
                sym("$x3"),
                vec![sym("storex"), sym("f64"), sym("hp"), sym("j"), 16, 0, sym("key")],
                vec![sym("storex"), sym("f64"), sym("hp"), sym("j"), 16, 8, sym("pay")],
                vec![sym("ret")]
            ]
        ]
    ], vec![sym("$x0"), sym("$x1"), sym("$x2"), sym("$x3")], xa_air_rt_w1d_heap_sift_up(sym("cp"), sym("f>"), sym("cn")), xa_air_rt_w1d_heap_sift_up(sym("rp"), sym("f<"), sym("rn")), xa_air_rt_w1d_heap_sift_down_loop(sym("rp"), sym("f>"), sym("k")), xa_air_rt_w1d_heap_sift_down_loop(sym("hp"), sym("f<"), sym("n")))
}

/// Beam-block argument checks and in-place runners.
// local
fn xa_air_rt_w1d_beam_run() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_w1d_f64v_copy",
            vec![vec![sym("s"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("let*"),
                vec![
                    vec![
                        sym("n"),
                        sym("i64"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("val->i64"), sym("s")]], 3]
                    ],
                    vec![sym("totb"), sym("i64"), vec![sym("+"), 16, vec![sym("shl"), sym("n"), 3]]],
                    vec![sym("p"), sym("i64"), vec![sym("call"), "rt_alloc", sym("totb")]]
                ],
                vec![
                    sym("memcpy"),
                    vec![sym("i64->ptr"), sym("p")],
                    vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("s")], 5]],
                    sym("totb")
                ],
                vec![
                    sym("store"),
                    sym("i64"),
                    vec![sym("i64->ptr"), sym("p")],
                    0,
                    vec![sym("or"), vec![sym("shl"), sym("totb"), 8], 56]
                ],
                vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("p"), 5]]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1d_f64v_inplace",
            vec![vec![sym("s"), sym("val")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("ws"), sym("i64"), vec![sym("val->i64"), sym("s")]]],
                vec![
                    sym("if"),
                    vec![
                        sym("or"),
                        vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                        vec![sym("!="), vec![sym("and"), sym("ws"), 7], 5],
                        vec![
                            sym("!="),
                            vec![sym("and"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ws")], -5], 248],
                            56
                        ]
                    ],
                    vec![sym("ret"), 0]
                ],
                vec![sym("ret"), vec![sym("call"), "rt_w1d_vec_writable", vec![sym("-"), sym("ws"), 5]]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1d_beam_reset_chk",
            vec![
                vec![sym("s"), sym("val")],
                vec![sym("beam_v"), sym("val")],
                vec![sym("k_v"), sym("val")],
                vec![sym("a_v"), sym("val")]
            ],
            sym("->"),
            vec![sym("i64")],
            vec![
                sym("let"),
                vec![
                    vec![sym("ws"), sym("i64"), vec![sym("val->i64"), sym("s")]],
                    vec![sym("wb"), sym("i64"), vec![sym("val->i64"), sym("beam_v")]],
                    vec![sym("wk"), sym("i64"), vec![sym("val->i64"), sym("k_v")]],
                    vec![sym("wa"), sym("i64"), vec![sym("val->i64"), sym("a_v")]]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("or"),
                        vec![sym("!="), vec![sym("and"), sym("ws"), 7], 5],
                        vec![
                            sym("!="),
                            vec![sym("and"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ws")], -5], 248],
                            56
                        ]
                    ],
                    vec![sym("progn"), vec![sym("call-void"), "rt_err_not_f64v", sym("ws")], vec![sym("ret"), 0]]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("!="),
                        vec![sym("and"), vec![sym("or"), sym("wb"), vec![sym("or"), sym("wk"), sym("wa")]], 7],
                        0
                    ],
                    vec![sym("progn"), vec![sym("call-void"), "rt_err_not_num"], vec![sym("ret"), 0]]
                ],
                vec![
                    sym("let"),
                    vec![
                        vec![sym("n"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ws")], 3]],
                        vec![sym("b"), sym("i64"), vec![sym("sar"), sym("wb"), 3]],
                        vec![sym("k"), sym("i64"), vec![sym("sar"), sym("wk"), 3]],
                        vec![sym("a"), sym("i64"), vec![sym("sar"), sym("wa"), 3]]
                    ],
                    vec![
                        sym("if"),
                        vec![
                            sym("or"),
                            vec![sym("<"), sym("b"), 0],
                            vec![sym("<"), sym("k"), 0],
                            vec![sym("<"), sym("a"), 0],
                            vec![sym(">"), sym("b"), sym("n")],
                            vec![sym(">"), sym("k"), sym("n")],
                            vec![sym(">"), sym("a"), sym("n")],
                            vec![
                                sym(">"),
                                vec![sym("+"), vec![sym("+"), sym("b"), 4], vec![sym("shl"), vec![sym("+"), sym("k"), sym("a")], 1]],
                                sym("n")
                            ]
                        ],
                        vec![sym("progn"), vec![sym("call-void"), "rt_prim_oob"], vec![sym("ret"), 0]]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                        vec![sym("call-void"), "rt_w1d_sb_charge", vec![sym("+"), sym("k"), 1]]
                    ],
                    vec![sym("ret"), 1]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1d_beam_reset_run",
            vec![
                vec![sym("ws"), sym("i64")],
                vec![sym("b"), sym("i64")],
                vec![sym("k"), sym("i64")],
                vec![sym("a"), sym("i64")]
            ],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![sym("sp"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("+"), sym("ws"), 11]]],
                    vec![
                        sym("p"),
                        sym("ptr"),
                        vec![
                            sym("i64->ptr"),
                            vec![sym("+"), vec![sym("+"), sym("ws"), 11], vec![sym("shl"), vec![sym("+"), sym("b"), 4], 3]]
                        ]
                    ],
                    vec![sym("big"), sym("f64"), vec![sym("f"), 1.0e+300]],
                    vec![sym("neg"), sym("f64"), vec![sym("f"), -1.0]],
                    vec![sym("i"), sym("i64"), 0]
                ],
                vec![sym("storex"), sym("f64"), sym("sp"), sym("b"), 8, 0, vec![sym("i64->f64"), sym("k")]],
                vec![sym("storex"), sym("f64"), sym("sp"), sym("b"), 8, 8, vec![sym("f"), 0.0]],
                vec![sym("storex"), sym("f64"), sym("sp"), sym("b"), 8, 16, vec![sym("i64->f64"), sym("a")]],
                vec![sym("storex"), sym("f64"), sym("sp"), sym("b"), 8, 24, vec![sym("f"), 0.0]],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("i"), sym("k")],
                    vec![sym("store"), sym("f64"), sym("p"), 0, sym("big")],
                    vec![sym("store"), sym("f64"), sym("p"), 8, sym("neg")],
                    vec![sym("set!"), sym("p"), vec![sym("ptr+"), sym("p"), 16]],
                    vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                ],
                vec![sym("ret")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1d_beam_merge_chk",
            vec![
                vec![sym("s"), sym("val")],
                vec![sym("ko_v"), sym("val")],
                vec![sym("ids"), sym("val")],
                vec![sym("io_v"), sym("val")],
                vec![sym("cnt_v"), sym("val")],
                vec![sym("beam_v"), sym("val")],
                vec![sym("skip"), sym("val")]
            ],
            sym("->"),
            vec![sym("i64")],
            vec![
                sym("if"),
                vec![sym("=="), vec![sym("call"), "rt_w1d_beam_chk", sym("s"), sym("beam_v")], 0],
                vec![sym("ret"), 0]
            ],
            vec![
                sym("let"),
                vec![
                    vec![sym("wi"), sym("i64"), vec![sym("val->i64"), sym("ids")]],
                    vec![sym("wk"), sym("i64"), vec![sym("val->i64"), sym("skip")]],
                    vec![sym("wo"), sym("i64"), vec![sym("val->i64"), sym("ko_v")]],
                    vec![sym("wio"), sym("i64"), vec![sym("val->i64"), sym("io_v")]],
                    vec![sym("wc"), sym("i64"), vec![sym("val->i64"), sym("cnt_v")]]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("or"),
                        vec![sym("!="), vec![sym("and"), sym("wi"), 7], 5],
                        vec![
                            sym("!="),
                            vec![sym("and"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("wi")], -5], 248],
                            184
                        ]
                    ],
                    vec![sym("progn"), vec![sym("call-void"), "rt_err_not_i32v", sym("wi")], vec![sym("ret"), 0]]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("or"),
                        vec![sym("!="), vec![sym("and"), sym("wk"), 7], 5],
                        vec![
                            sym("!="),
                            vec![sym("and"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("wk")], -5], 248],
                            248
                        ]
                    ],
                    vec![sym("progn"), vec![sym("call-void"), "rt_err_not_u8v", sym("wk")], vec![sym("ret"), 0]]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("!="),
                        vec![sym("and"), vec![sym("or"), sym("wo"), vec![sym("or"), sym("wio"), sym("wc")]], 7],
                        0
                    ],
                    vec![sym("progn"), vec![sym("call-void"), "rt_err_not_num"], vec![sym("ret"), 0]]
                ],
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("n"),
                            sym("i64"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("val->i64"), sym("s")]], 3]
                        ],
                        vec![sym("ni"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("wi")], 3]],
                        vec![sym("nk"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("wk")], 3]],
                        vec![sym("ko"), sym("i64"), vec![sym("sar"), sym("wo"), 3]],
                        vec![sym("io"), sym("i64"), vec![sym("sar"), sym("wio"), 3]],
                        vec![sym("cnt"), sym("i64"), vec![sym("sar"), sym("wc"), 3]],
                        vec![sym("i"), sym("i64"), 0]
                    ],
                    vec![
                        sym("if"),
                        vec![
                            sym("or"),
                            vec![sym("<"), sym("ko"), 0],
                            vec![sym("<"), sym("io"), 0],
                            vec![sym("<"), sym("cnt"), 0],
                            vec![sym(">"), sym("ko"), sym("n")],
                            vec![sym(">"), sym("cnt"), sym("n")],
                            vec![sym(">"), vec![sym("+"), sym("ko"), sym("cnt")], sym("n")],
                            vec![
                                sym("and"),
                                vec![sym(">"), sym("ni"), 0],
                                vec![
                                    sym("or"),
                                    vec![sym(">"), sym("io"), sym("ni")],
                                    vec![sym(">"), vec![sym("+"), sym("io"), sym("cnt")], sym("ni")]
                                ]
                            ],
                            vec![
                                sym("and"),
                                vec![sym("=="), sym("ni"), 0],
                                vec![
                                    sym("or"),
                                    vec![sym(">"), sym("io"), 4503599627370496],
                                    vec![sym(">"), vec![sym("+"), sym("io"), sym("cnt")], 4503599627370496]
                                ]
                            ]
                        ],
                        vec![sym("progn"), vec![sym("call-void"), "rt_prim_oob"], vec![sym("ret"), 0]]
                    ],
                    vec![
                        sym("if"),
                        vec![sym(">"), sym("nk"), 0],
                        vec![
                            sym("while"),
                            vec![sym("<"), sym("i"), sym("cnt")],
                            vec![
                                sym("let"),
                                vec![
                                    vec![
                                        sym("p"),
                                        sym("i64"),
                                        vec![
                                            sym("if"),
                                            vec![sym("=="), sym("ni"), 0],
                                            vec![sym("+"), sym("io"), sym("i")],
                                            vec![
                                                sym("sext"),
                                                sym("i64"),
                                                vec![
                                                    sym("loadx"),
                                                    sym("i32"),
                                                    vec![sym("i64->ptr"), vec![sym("+"), sym("wi"), 11]],
                                                    vec![sym("+"), sym("io"), sym("i")],
                                                    4,
                                                    0
                                                ]
                                            ]
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("or"), vec![sym("<"), sym("p"), 0], vec![sym(">="), sym("p"), sym("nk")]],
                                    vec![sym("progn"), vec![sym("call-void"), "rt_prim_oob"], vec![sym("ret"), 0]]
                                ]
                            ],
                            vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                        vec![sym("call-void"), "rt_w1d_sb_charge", vec![sym("+"), sym("cnt"), 1]]
                    ],
                    vec![sym("ret"), 1]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1d_beam_pop_run",
            vec![vec![sym("ws"), sym("i64")], vec![sym("b"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("sp"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("+"), sym("ws"), 11]]],
                    vec![
                        sym("k"),
                        sym("i64"),
                        vec![sym("f64->i64"), vec![sym("loadx"), sym("f64"), sym("sp"), sym("b"), 8, 0]]
                    ],
                    vec![
                        sym("cn"),
                        sym("i64"),
                        vec![sym("f64->i64"), vec![sym("loadx"), sym("f64"), sym("sp"), sym("b"), 8, 8]]
                    ],
                    vec![
                        sym("cb"),
                        sym("i64"),
                        vec![
                            sym("+"),
                            vec![sym("+"), sym("ws"), 11],
                            vec![sym("shl"), vec![sym("+"), vec![sym("+"), sym("b"), 4], vec![sym("shl"), sym("k"), 1]], 3]
                        ]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym(">"), sym("cn"), 0],
                    vec![
                        sym("let"),
                        vec![vec![sym("m"), sym("i64"), vec![sym("-"), sym("cn"), 1]]],
                        vec![sym("storex"), sym("f64"), sym("sp"), sym("b"), 8, 8, vec![sym("i64->f64"), sym("m")]],
                        vec![
                            sym("call-void"),
                            "rt_w1d_heap_down_min",
                            sym("cb"),
                            sym("m"),
                            0,
                            vec![sym("loadx"), sym("f64"), vec![sym("i64->ptr"), sym("cb")], sym("m"), 16, 0],
                            vec![sym("loadx"), sym("f64"), vec![sym("i64->ptr"), sym("cb")], sym("m"), 16, 8]
                        ]
                    ]
                ],
                vec![sym("ret")]
            ]
        ]
    ]
}

/// The f64 beam-block routine bundle with caller-supplied beam-search and code-scan groups (eager or lazy).
// local
fn xa_air_rt_w1d_beam_with(bs_rs: Val, cs_rs: Val) -> Val {
    xa_air_rt_w1d_concat(vec![
        xa_air_rt_w1d_beam_core(),
        xa_air_rt_w1d_beam_merge(),
        xa_air_rt_w1d_beam_run(),
        xa_air_rt_w1d_beam_sort(),
        xa_air_rt_w1d_beam_pub(),
        xa_air_rt_w1d_beam_step(),
        bs_rs,
        cs_rs
    ])
}

/// Internal helper assembling Wave 1 Data routines with caller-supplied eager or lazy groups.
// local
fn xa_air_rt_w1d_routines_with(map_rs: Val, slice_rs: Val, vec_rs: Val, u8_2d_rs: Val, bytes_rs: Val, beam_rs: Val, crypto_rs: Val, aead_rs: Val) -> Val {
    let __th_1 = xa_air_rt_w1d_helper_routines();
    let __th_2 = xa_append_fast(map_rs, __th_1);
    let __th_3 = xa_append_fast(slice_rs, __th_2);
    let __th_4 = xa_append_fast(vec_rs, __th_3);
    let __th_5 = xa_append_fast(xa_air_rt_w1d_strbuf_freeze_routines(), __th_4);
    let __th_6 = xa_append_fast(xa_air_rt_w1d_pvec_routines(), __th_5);
    let __th_7 = xa_append_fast(u8_2d_rs, __th_6);
    let __th_8 = xa_append_fast(xa_air_rt_w1d_x64_simd_routines(), __th_7);
    let __th_9 = xa_append_fast(bytes_rs, __th_8);
    let __th_10 = xa_append_fast(xa_air_rt_w1d_html_scan_routines(), __th_9);
    let __th_11 = xa_append_fast(beam_rs, __th_10);
    let __th_12 = xa_append_fast(xa_air_rt_w1d_rng(), __th_11);
    let __th_13 = xa_append_fast(crypto_rs, __th_12);
    let __th_14 = xa_append_fast(xa_air_rt_w1d_poly_routines(), __th_13);
    let __th_15 = xa_append_fast(aead_rs, __th_14);
    xa_append_fast(
        xa_append_fast(
            xa_air_rt_w1d_blake2b_routines(),
            xa_append_fast(
                xa_air_rt_tmpl_s4(vec![
                    vec![sym("$@"), sym("$x0")],
                    vec![sym("$@"), sym("$x1")],
                    vec![sym("$@"), sym("$x2")],
                    vec![sym("$@"), sym("$x3")]
                ], vec![sym("$x0"), sym("$x1"), sym("$x2"), sym("$x3")], xa_air_rt_w1d_hmac_routines(), xa_air_rt_w1d_sha1_routines(), xa_air_rt_w1d_modexp_routines(), xa_air_rt_w1d_siv_routines()),
                xa_air_rt_w1d_zc_crypto_routines()
            )
        ),
        __th_15
    )
}

/// Public export assembling all Wave 1 Data Alien-S v2 routine groups for AIR runtime lowering.
pub fn xa_air_rt_w1d_routines() -> Val {
    xa_air_rt_w1d_routines_with(xa_air_rt_w1d_map_routines(), xa_air_rt_w1d_slice_routines(), xa_air_rt_w1d_vec_make_routines(), xa_air_rt_w1d_u8_2d_routines(), xa_air_rt_w1d_bytes_routines(), xa_air_rt_w1d_beam_with(xa_air_rt_w1d_beam_search_routines(), xa_air_rt_w1d_code_scan_routines()), xa_air_rt_w1d_crypto_routines(), xa_air_rt_w1d_aead_routines())
}

/// Lazy Wave 1 Data routines keeping compacted routine bodies unexpanded until actually reachable.
pub fn xa_air_rt_w1d_routines_lazy() -> Val {
    xa_air_rt_w1d_routines_with(xa_air_rt_w1d_map_routines_lazy(), xa_air_rt_w1d_slice_routines_lazy(), xa_air_rt_w1d_vec_make_routines_lazy(), xa_air_rt_w1d_u8_2d_routines_lazy(), xa_air_rt_w1d_bytes_routines_lazy(), xa_air_rt_w1d_beam_with(xa_air_rt_w1d_beam_search_routines_lazy(), xa_air_rt_w1d_code_scan_routines_lazy()), xa_air_rt_w1d_crypto_routines_lazy(), xa_air_rt_w1d_aead_routines_lazy())
}

