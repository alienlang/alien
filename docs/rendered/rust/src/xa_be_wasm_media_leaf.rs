// [Alien pure view (rust) | 39 fns, 0 structs | 1 effectful]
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
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

/// Emit a 0xFD-prefixed SIMD128 memory instruction with `(align, offset)` memarg.
// local
fn xa_r4w_vmem(sub: Val, align: Val, off: Val, acc: Val) -> Val {
    xa_obj_wasm_uleb(off, xa_obj_wasm_uleb(align, xa_obj_wasm_simd(sub, acc)))
}

/// Emit `v128.load align=0 offset=off`.
// local
fn xa_r4w_vld(off: Val, acc: Val) -> Val {
    xa_r4w_vmem(0, 0, off, acc)
}

/// Emit `v128.store align=0 offset=off`.
// local
fn xa_r4w_vst(off: Val, acc: Val) -> Val {
    xa_r4w_vmem(11, 0, off, acc)
}

/// Emit `i8x16.shuffle` with 16 lane-index immediate bytes.
// local
fn xa_r4w_shuf(lanes: Val, acc: Val) -> Val {
    xa_obj_wasm_simd_bytes(13, lanes, acc)
}

/// Emit `v128.const` with 16 raw immediate bytes.
// local
fn xa_r4w_vconst(bs: Val, acc: Val) -> Val {
    xa_obj_wasm_simd_bytes(12, bs, acc)
}

/// Emit `v128.const` all-zero vector.
// local
fn xa_r4w_vzero(acc: Val) -> Val {
    xa_r4w_vconst(vec![0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0], acc)
}

/// Emit `local.set dst (i32.wrap_i64 (local.get src))`.
// local
fn xa_r4w_wrap(src: Val, dst: Val, acc: Val) -> Val {
    xa_be_wasm_asm(acc, lget(src), op(167), lset(dst))
}

/// Emit `local.set loc (i32.add (local.get loc) (i32.const imm))`.
// local
fn xa_r4w_add32(loc: Val, imm: Val, acc: Val) -> Val {
    xa_be_wasm_asm(acc, lget(loc), i32(imm), op(106), lset(loc))
}

/// Emit `if ((local.tee loc (i32.sub (local.get loc) step)) > 0) br_if 0`.
// local
fn xa_r4w_loop_dec(loc: Val, step: Val, acc: Val) -> Val {
    xa_be_wasm_asm(acc, lget(loc), i32(step), op(107), ltee(loc), i32(0), op(74), xa_obj_wasm_br_if(0))
}

/// Emit a list of `n` repeated valtype bytes onto `acc`.
// local
fn xa_r4w_rep(n: Val, vt: Val, acc: Val) -> Val {
    if (n <= 0) {
        acc
    } else {
        xa_r4w_rep(al_wrap((n - 1)), vt, cons(vt, acc))
    }
}

/// Emit one 16B/iter SIMD128 byte-op loop for `rt_r4_byte_op_hw` (locals: 6=dp, 7=ap, 8=bp, 9=rem, 11=va, 12=vb, 13=vone).
// local
fn xa_r4w_byte_op_loop(kind: Val, acc: Val) -> Val {
    let a0 = xa_be_wasm_asm(acc, xa_obj_wasm_loop(64), lget(6), lget(7), xa_r4w_vld(0), lget(8), xa_r4w_vld(0));
    let a1 = (if (kind == 0) { xa_obj_wasm_simd(110, a0) } else { (if (kind == 1) { xa_obj_wasm_simd(113, a0) } else { (if (kind == 2) { xa_be_wasm_asm(
        a0,
        lset(12),
        lset(11),
        lget(11),
        lget(12),
        xa_obj_wasm_simd(123),
        lget(11),
        lget(12),
        xa_obj_wasm_simd(81),
        lget(13),
        xa_obj_wasm_simd(78),
        xa_obj_wasm_simd(113)
    ) } else { (if (kind == 3) { xa_be_wasm_asm(
        a0,
        lset(12),
        lset(11),
        lget(11),
        lget(12),
        xa_obj_wasm_simd(121),
        lget(11),
        lget(12),
        xa_obj_wasm_simd(119),
        xa_obj_wasm_simd(113)
    ) } else { (if (kind == 4) { xa_obj_wasm_simd(119, a0) } else { xa_obj_wasm_simd(121, a0) }) }) }) }) });
    xa_be_wasm_asm(
        a1,
        xa_r4w_vst(0),
        xa_r4w_add32(6, 16),
        xa_r4w_add32(7, 16),
        xa_r4w_add32(8, 16),
        xa_r4w_loop_dec(9, 16),
        end()
    )
}

/// Emit `rt_r4_byte_op_hw(op, dst, a, b, cnt16, mode) -> 0` using 16B/iter SIMD128 ops 0..5.
// local
fn xa_r4w_byte_op_rec() -> Val {
    let body = xa_be_wasm_asm(
        None,
        xa_r4w_wrap(1, 6),
        xa_r4w_wrap(2, 7),
        xa_r4w_wrap(3, 8),
        xa_r4w_wrap(4, 9),
        xa_r4w_wrap(0, 10),
        lget(10),
        op(69),
        if_(64),
        xa_r4w_byte_op_loop(0),
        else_(),
        lget(10),
        i32(1),
        op(70),
        if_(64),
        xa_r4w_byte_op_loop(1),
        else_(),
        lget(10),
        i32(2),
        op(70),
        if_(64),
        i32(1),
        xa_obj_wasm_simd(15),
        lset(13),
        xa_r4w_byte_op_loop(2),
        else_(),
        lget(10),
        i32(3),
        op(70),
        if_(64),
        xa_r4w_byte_op_loop(3),
        else_(),
        lget(10),
        i32(4),
        op(70),
        if_(64),
        xa_r4w_byte_op_loop(4),
        else_(),
        xa_r4w_byte_op_loop(5),
        end(),
        end(),
        end(),
        end(),
        end(),
        i64(0)
    );
    vec![
        "rt_r4_byte_op_hw",
        xa_r4w_rep(6, 126, None),
        vec![126],
        vec![127, 127, 127, 127, 127, 123, 123, 123],
        body
    ]
}

/// Pack one 3-bit swizzle lane `k` (0..3) from local 7 (`perm`) into locals 9 (`idx4`) and 10 (`or4`).
// local
fn xa_r4w_swizzle_lane(k: Val, acc: Val) -> Val {
    let sh = al_wrap((k * 3));
    let bsh = al_wrap((k * 8));
    xa_be_wasm_asm(
        acc,
        lget(7),
        i32(sh),
        op(118),
        i32(7),
        op(113),
        ltee(11),
        i32(4),
        op(72),
        if_(127),
        lget(11),
        else_(),
        i32(255),
        end(),
        i32(bsh),
        op(116),
        lget(9),
        op(114),
        lset(9),
        lget(11),
        i32(5),
        op(70),
        if_(64),
        lget(10),
        i32(255),
        i32(bsh),
        op(116),
        op(114),
        lset(10),
        end()
    )
}

/// Emit `rt_r4_swizzle4_hw(dst, src, perm, cnt_px4, mode) -> 0` using `i8x16.swizzle` + `v128.or` at 4 px/iter.
// local
fn xa_r4w_swizzle4_rec() -> Val {
    let body = xa_be_wasm_asm(
        None,
        xa_r4w_wrap(0, 5),
        xa_r4w_wrap(1, 6),
        xa_r4w_wrap(2, 7),
        xa_r4w_wrap(3, 8),
        xa_r4w_swizzle_lane(0),
        xa_r4w_swizzle_lane(1),
        xa_r4w_swizzle_lane(2),
        xa_r4w_swizzle_lane(3),
        lget(9),
        xa_obj_wasm_simd(17),
        xa_r4w_vconst(vec![0, 0, 0, 0, 4, 4, 4, 4, 8, 8, 8, 8, 12, 12, 12, 12]),
        xa_obj_wasm_simd(112),
        lset(12),
        lget(10),
        xa_obj_wasm_simd(17),
        lset(13),
        xa_obj_wasm_loop(64),
        lget(5),
        lget(6),
        xa_r4w_vld(0),
        lget(12),
        xa_obj_wasm_simd(14),
        lget(13),
        xa_obj_wasm_simd(80),
        xa_r4w_vst(0),
        xa_r4w_add32(5, 16),
        xa_r4w_add32(6, 16),
        xa_r4w_loop_dec(8, 4),
        end(),
        i64(0)
    );
    vec![
        "rt_r4_swizzle4_hw",
        xa_r4w_rep(5, 126, None),
        vec![126],
        vec![127, 127, 127, 127, 127, 127, 127, 123, 123],
        body
    ]
}

/// Emit the 2-channel 16-pixel deinterleave loop onto `acc` (6=d0, 7=d1, 10=sp, 11=rem, 14=v0, 15=v1).
// local
fn xa_r4w_deint2_loop(acc: Val) -> Val {
    xa_be_wasm_asm(
        acc,
        xa_obj_wasm_loop(64),
        lget(10),
        xa_r4w_vld(0),
        lset(14),
        lget(10),
        xa_r4w_vld(16),
        lset(15),
        lget(6),
        lget(14),
        lget(15),
        xa_r4w_shuf(vec![0, 2, 4, 6, 8, 10, 12, 14, 16, 18, 20, 22, 24, 26, 28, 30]),
        xa_r4w_vst(0),
        lget(7),
        lget(14),
        lget(15),
        xa_r4w_shuf(vec![1, 3, 5, 7, 9, 11, 13, 15, 17, 19, 21, 23, 25, 27, 29, 31]),
        xa_r4w_vst(0),
        xa_r4w_add32(6, 16),
        xa_r4w_add32(7, 16),
        xa_r4w_add32(10, 32),
        xa_r4w_loop_dec(11, 16),
        end()
    )
}

/// Emit the 3-channel 16-pixel deinterleave loop onto `acc` (6..8=d0..d2, 10=sp, 11=rem, 14..16=v0..v2).
// local
fn xa_r4w_deint3_loop(acc: Val) -> Val {
    xa_be_wasm_asm(
        acc,
        xa_obj_wasm_loop(64),
        lget(10),
        xa_r4w_vld(0),
        lset(14),
        lget(10),
        xa_r4w_vld(16),
        lset(15),
        lget(10),
        xa_r4w_vld(32),
        lset(16),
        lget(6),
        lget(14),
        lget(15),
        xa_r4w_shuf(vec![0, 3, 6, 9, 12, 15, 18, 21, 24, 27, 30, 0, 0, 0, 0, 0]),
        lget(16),
        xa_r4w_shuf(vec![0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 17, 20, 23, 26, 29]),
        xa_r4w_vst(0),
        lget(7),
        lget(14),
        lget(15),
        xa_r4w_shuf(vec![1, 4, 7, 10, 13, 16, 19, 22, 25, 28, 31, 0, 0, 0, 0, 0]),
        lget(16),
        xa_r4w_shuf(vec![0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 18, 21, 24, 27, 30]),
        xa_r4w_vst(0),
        lget(8),
        lget(14),
        lget(15),
        xa_r4w_shuf(vec![2, 5, 8, 11, 14, 17, 20, 23, 26, 29, 0, 0, 0, 0, 0, 0]),
        lget(16),
        xa_r4w_shuf(vec![0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 16, 19, 22, 25, 28, 31]),
        xa_r4w_vst(0),
        xa_r4w_add32(6, 16),
        xa_r4w_add32(7, 16),
        xa_r4w_add32(8, 16),
        xa_r4w_add32(10, 48),
        xa_r4w_loop_dec(11, 16),
        end()
    )
}

/// Emit the 4-channel 16-pixel deinterleave loop onto `acc` (6..9=d0..d3, 10=sp, 11=rem, 14..21=v0..v3,t0..t3).
// local
fn xa_r4w_deint4_loop(acc: Val) -> Val {
    let lo8 = vec![0, 1, 2, 3, 4, 5, 6, 7, 16, 17, 18, 19, 20, 21, 22, 23];
    let hi8 = vec![8, 9, 10, 11, 12, 13, 14, 15, 24, 25, 26, 27, 28, 29, 30, 31];
    let g01 = vec![0, 4, 8, 12, 16, 20, 24, 28, 1, 5, 9, 13, 17, 21, 25, 29];
    let g23 = vec![2, 6, 10, 14, 18, 22, 26, 30, 3, 7, 11, 15, 19, 23, 27, 31];
    xa_be_wasm_asm(
        acc,
        xa_obj_wasm_loop(64),
        lget(10),
        xa_r4w_vld(0),
        lset(14),
        lget(10),
        xa_r4w_vld(16),
        lset(15),
        lget(10),
        xa_r4w_vld(32),
        lset(16),
        lget(10),
        xa_r4w_vld(48),
        lset(17),
        lget(14),
        lget(15),
        xa_r4w_shuf(g01),
        lset(18),
        lget(16),
        lget(17),
        xa_r4w_shuf(g01),
        lset(19),
        lget(14),
        lget(15),
        xa_r4w_shuf(g23),
        lset(20),
        lget(16),
        lget(17),
        xa_r4w_shuf(g23),
        lset(21),
        lget(6),
        lget(18),
        lget(19),
        xa_r4w_shuf(lo8),
        xa_r4w_vst(0),
        lget(7),
        lget(18),
        lget(19),
        xa_r4w_shuf(hi8),
        xa_r4w_vst(0),
        lget(8),
        lget(20),
        lget(21),
        xa_r4w_shuf(lo8),
        xa_r4w_vst(0),
        lget(9),
        lget(20),
        lget(21),
        xa_r4w_shuf(hi8),
        xa_r4w_vst(0),
        xa_r4w_add32(6, 16),
        xa_r4w_add32(7, 16),
        xa_r4w_add32(8, 16),
        xa_r4w_add32(9, 16),
        xa_r4w_add32(10, 64),
        xa_r4w_loop_dec(11, 16),
        end()
    )
}

/// Emit `rt_r4_deinterleave_hw(dst, dstr, src, ch, cnt16, mode) -> 0` using `i8x16.shuffle` at 16 px/iter.
// local
fn xa_r4w_deinterleave_rec() -> Val {
    let body = xa_be_wasm_asm(
        None,
        xa_r4w_wrap(0, 6),
        xa_r4w_wrap(1, 13),
        xa_r4w_wrap(2, 10),
        xa_r4w_wrap(3, 12),
        xa_r4w_wrap(4, 11),
        lget(6),
        lget(13),
        op(106),
        ltee(7),
        lget(13),
        op(106),
        ltee(8),
        lget(13),
        op(106),
        lset(9),
        lget(12),
        i32(2),
        op(70),
        if_(64),
        xa_r4w_deint2_loop(),
        else_(),
        lget(12),
        i32(3),
        op(70),
        if_(64),
        xa_r4w_deint3_loop(),
        else_(),
        xa_r4w_deint4_loop(),
        end(),
        end(),
        i64(0)
    );
    vec![
        "rt_r4_deinterleave_hw",
        xa_r4w_rep(6, 126, None),
        vec![126],
        xa_r4w_rep(8, 127, xa_r4w_rep(8, 123, None)),
        body
    ]
}

/// Emit the 2-channel 16-pixel interleave loop onto `acc` (6=dp, 7=s0, 8=s1, 11=rem, 14=c0, 15=c1).
// local
fn xa_r4w_int2_loop(acc: Val) -> Val {
    xa_be_wasm_asm(
        acc,
        xa_obj_wasm_loop(64),
        lget(7),
        xa_r4w_vld(0),
        lset(14),
        lget(8),
        xa_r4w_vld(0),
        lset(15),
        lget(6),
        lget(14),
        lget(15),
        xa_r4w_shuf(vec![0, 16, 1, 17, 2, 18, 3, 19, 4, 20, 5, 21, 6, 22, 7, 23]),
        xa_r4w_vst(0),
        lget(6),
        lget(14),
        lget(15),
        xa_r4w_shuf(vec![8, 24, 9, 25, 10, 26, 11, 27, 12, 28, 13, 29, 14, 30, 15, 31]),
        xa_r4w_vst(16),
        xa_r4w_add32(6, 32),
        xa_r4w_add32(7, 16),
        xa_r4w_add32(8, 16),
        xa_r4w_loop_dec(11, 16),
        end()
    )
}

/// Emit the 3-channel 16-pixel interleave loop onto `acc` (6=dp, 7..9=s0..s2, 11=rem, 14..16=c0..c2).
// local
fn xa_r4w_int3_loop(acc: Val) -> Val {
    xa_be_wasm_asm(
        acc,
        xa_obj_wasm_loop(64),
        lget(7),
        xa_r4w_vld(0),
        lset(14),
        lget(8),
        xa_r4w_vld(0),
        lset(15),
        lget(9),
        xa_r4w_vld(0),
        lset(16),
        lget(6),
        lget(14),
        lget(15),
        xa_r4w_shuf(vec![0, 16, 0, 1, 17, 0, 2, 18, 0, 3, 19, 0, 4, 20, 0, 5]),
        lget(16),
        xa_r4w_shuf(vec![0, 1, 16, 3, 4, 17, 6, 7, 18, 9, 10, 19, 12, 13, 20, 15]),
        xa_r4w_vst(0),
        lget(6),
        lget(14),
        lget(15),
        xa_r4w_shuf(vec![21, 0, 6, 22, 0, 7, 23, 0, 8, 24, 0, 9, 25, 0, 10, 26]),
        lget(16),
        xa_r4w_shuf(vec![0, 21, 2, 3, 22, 5, 6, 23, 8, 9, 24, 11, 12, 25, 14, 15]),
        xa_r4w_vst(16),
        lget(6),
        lget(14),
        lget(15),
        xa_r4w_shuf(vec![0, 11, 27, 0, 12, 28, 0, 13, 29, 0, 14, 30, 0, 15, 31, 0]),
        lget(16),
        xa_r4w_shuf(vec![26, 1, 2, 27, 4, 5, 28, 7, 8, 29, 10, 11, 30, 13, 14, 31]),
        xa_r4w_vst(32),
        xa_r4w_add32(6, 48),
        xa_r4w_add32(7, 16),
        xa_r4w_add32(8, 16),
        xa_r4w_add32(9, 16),
        xa_r4w_loop_dec(11, 16),
        end()
    )
}

/// Emit the 4-channel 16-pixel interleave loop onto `acc` (6=dp, 7..10=s0..s3, 11=rem, 14..21=c0..c3,t0..t3).
// local
fn xa_r4w_int4_loop(acc: Val) -> Val {
    let z0 = vec![0, 16, 1, 17, 2, 18, 3, 19, 4, 20, 5, 21, 6, 22, 7, 23];
    let z1 = vec![8, 24, 9, 25, 10, 26, 11, 27, 12, 28, 13, 29, 14, 30, 15, 31];
    let w0 = vec![0, 1, 16, 17, 2, 3, 18, 19, 4, 5, 20, 21, 6, 7, 22, 23];
    let w1 = vec![8, 9, 24, 25, 10, 11, 26, 27, 12, 13, 28, 29, 14, 15, 30, 31];
    xa_be_wasm_asm(
        acc,
        xa_obj_wasm_loop(64),
        lget(7),
        xa_r4w_vld(0),
        lset(14),
        lget(8),
        xa_r4w_vld(0),
        lset(15),
        lget(9),
        xa_r4w_vld(0),
        lset(16),
        lget(10),
        xa_r4w_vld(0),
        lset(17),
        lget(14),
        lget(15),
        xa_r4w_shuf(z0),
        lset(18),
        lget(14),
        lget(15),
        xa_r4w_shuf(z1),
        lset(19),
        lget(16),
        lget(17),
        xa_r4w_shuf(z0),
        lset(20),
        lget(16),
        lget(17),
        xa_r4w_shuf(z1),
        lset(21),
        lget(6),
        lget(18),
        lget(20),
        xa_r4w_shuf(w0),
        xa_r4w_vst(0),
        lget(6),
        lget(18),
        lget(20),
        xa_r4w_shuf(w1),
        xa_r4w_vst(16),
        lget(6),
        lget(19),
        lget(21),
        xa_r4w_shuf(w0),
        xa_r4w_vst(32),
        lget(6),
        lget(19),
        lget(21),
        xa_r4w_shuf(w1),
        xa_r4w_vst(48),
        xa_r4w_add32(6, 64),
        xa_r4w_add32(7, 16),
        xa_r4w_add32(8, 16),
        xa_r4w_add32(9, 16),
        xa_r4w_add32(10, 16),
        xa_r4w_loop_dec(11, 16),
        end()
    )
}

/// Emit `rt_r4_interleave_hw(dst, src, sstr, ch, cnt16, mode) -> 0` using `i8x16.shuffle` at 16 px/iter.
// local
fn xa_r4w_interleave_rec() -> Val {
    let body = xa_be_wasm_asm(
        None,
        xa_r4w_wrap(0, 6),
        xa_r4w_wrap(1, 7),
        xa_r4w_wrap(2, 13),
        xa_r4w_wrap(3, 12),
        xa_r4w_wrap(4, 11),
        lget(7),
        lget(13),
        op(106),
        ltee(8),
        lget(13),
        op(106),
        ltee(9),
        lget(13),
        op(106),
        lset(10),
        lget(12),
        i32(2),
        op(70),
        if_(64),
        xa_r4w_int2_loop(),
        else_(),
        lget(12),
        i32(3),
        op(70),
        if_(64),
        xa_r4w_int3_loop(),
        else_(),
        xa_r4w_int4_loop(),
        end(),
        end(),
        i64(0)
    );
    vec![
        "rt_r4_interleave_hw",
        xa_r4w_rep(6, 126, None),
        vec![126],
        xa_r4w_rep(8, 127, xa_r4w_rep(8, 123, None)),
        body
    ]
}

/// Emit the 7-stride 16B lane loader for `rt_r4_macc_u8_hw` (12=cur_p, 13=stk, 23=v, 27=t0, 28=t1).
// local
fn xa_r4w_macc_load(acc: Val) -> Val {
    xa_be_wasm_asm(
        acc,
        lget(13),
        i32(1),
        op(70),
        if_(64),
        lget(12),
        xa_r4w_vld(0),
        lset(23),
        xa_r4w_add32(12, 16),
        else_(),
        lget(13),
        i32(-4),
        op(70),
        if_(64),
        lget(12),
        xa_r4w_vld(0),
        ltee(27),
        lget(27),
        xa_r4w_shuf(vec![0, 0, 2, 2, 4, 4, 6, 6, 8, 8, 10, 10, 12, 12, 14, 14]),
        lset(23),
        xa_r4w_add32(12, 16),
        else_(),
        lget(13),
        i32(-2),
        op(70),
        if_(64),
        lget(12),
        xa_r4w_vmem(93, 0, 0),
        ltee(27),
        lget(27),
        xa_r4w_shuf(vec![0, 0, 1, 1, 2, 2, 3, 3, 4, 4, 5, 5, 6, 6, 7, 7]),
        lset(23),
        xa_r4w_add32(12, 8),
        else_(),
        lget(13),
        op(69),
        if_(64),
        lget(12),
        xa_r4w_vmem(7, 0, 0),
        lset(23),
        else_(),
        lget(13),
        i32(2),
        op(70),
        if_(64),
        lget(12),
        xa_r4w_vld(0),
        lget(12),
        xa_r4w_vld(16),
        xa_r4w_shuf(vec![0, 2, 4, 6, 8, 10, 12, 14, 16, 18, 20, 22, 24, 26, 28, 30]),
        lset(23),
        xa_r4w_add32(12, 32),
        else_(),
        lget(13),
        i32(3),
        op(70),
        if_(64),
        lget(12),
        xa_r4w_vld(0),
        lget(12),
        xa_r4w_vld(16),
        xa_r4w_shuf(vec![0, 3, 6, 9, 12, 15, 18, 21, 24, 27, 30, 0, 0, 0, 0, 0]),
        lget(12),
        xa_r4w_vld(32),
        xa_r4w_shuf(vec![0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 17, 20, 23, 26, 29]),
        lset(23),
        xa_r4w_add32(12, 48),
        else_(),
        lget(12),
        xa_r4w_vld(0),
        lget(12),
        xa_r4w_vld(16),
        xa_r4w_shuf(vec![0, 4, 8, 12, 16, 20, 24, 28, 0, 0, 0, 0, 0, 0, 0, 0]),
        lset(27),
        lget(12),
        xa_r4w_vld(32),
        lget(12),
        xa_r4w_vld(48),
        xa_r4w_shuf(vec![0, 4, 8, 12, 16, 20, 24, 28, 0, 0, 0, 0, 0, 0, 0, 0]),
        lset(28),
        lget(27),
        lget(28),
        xa_r4w_shuf(vec![0, 1, 2, 3, 4, 5, 6, 7, 16, 17, 18, 19, 20, 21, 22, 23]),
        lset(23),
        xa_r4w_add32(12, 64),
        end(),
        end(),
        end(),
        end(),
        end(),
        end()
    )
}

/// Emit `acc_loc = i32x4.add(acc_loc, i32x4.mul(extend(src_loc), vc))` for one quarter of 16 bytes.
// local
fn xa_r4w_macc_q(acc_loc: Val, src_loc: Val, ext_op: Val, acc: Val) -> Val {
    xa_be_wasm_asm(
        acc,
        lget(acc_loc),
        lget(src_loc),
        xa_obj_wasm_simd(ext_op),
        lget(24),
        xa_obj_wasm_simd(181),
        xa_obj_wasm_simd(174),
        lset(acc_loc)
    )
}

/// Emit `rt_r4_macc_u8_hw(dst, ptrs, spec, cnt16, mode) -> 0` with exact 32-bit SIMD128 accumulation at 16 B/iter.
// local
fn xa_r4w_macc_u8_rec() -> Val {
    let body = xa_be_wasm_asm(
        None,
        xa_r4w_wrap(0, 5),
        xa_r4w_wrap(1, 6),
        xa_r4w_wrap(2, 7),
        xa_r4w_wrap(3, 8),
        lget(6),
        mem(40, 2, 0),
        lset(14),
        lget(6),
        mem(40, 2, 8),
        lset(15),
        lget(6),
        mem(40, 2, 16),
        lset(16),
        lget(6),
        mem(40, 2, 24),
        lset(17),
        lget(7),
        mem(40, 2, 0),
        lset(9),
        lget(7),
        mem(40, 2, 80),
        xa_obj_wasm_simd(17),
        lset(18),
        lget(7),
        mem(40, 2, 88),
        lset(10),
        xa_obj_wasm_loop(64),
        lget(18),
        lset(19),
        lget(18),
        lset(20),
        lget(18),
        lset(21),
        lget(18),
        lset(22),
        i32(0),
        lset(11),
        xa_obj_wasm_loop(64),
        lget(11),
        op(69),
        if_(127),
        lget(14),
        else_(),
        lget(11),
        i32(1),
        op(70),
        if_(127),
        lget(15),
        else_(),
        lget(11),
        i32(2),
        op(70),
        if_(127),
        lget(16),
        else_(),
        lget(17),
        end(),
        end(),
        end(),
        lset(12),
        lget(7),
        lget(11),
        i32(3),
        op(116),
        op(106),
        mem(40, 2, 48),
        lset(13),
        xa_r4w_macc_load(),
        lget(11),
        op(69),
        if_(64),
        lget(12),
        lset(14),
        else_(),
        lget(11),
        i32(1),
        op(70),
        if_(64),
        lget(12),
        lset(15),
        else_(),
        lget(11),
        i32(2),
        op(70),
        if_(64),
        lget(12),
        lset(16),
        else_(),
        lget(12),
        lset(17),
        end(),
        end(),
        end(),
        lget(7),
        lget(11),
        i32(3),
        op(116),
        op(106),
        mem(40, 2, 16),
        xa_obj_wasm_simd(17),
        lset(24),
        lget(23),
        xa_obj_wasm_simd(137),
        lset(25),
        lget(23),
        xa_obj_wasm_simd(138),
        lset(26),
        xa_r4w_macc_q(19, 25, 169),
        xa_r4w_macc_q(20, 25, 170),
        xa_r4w_macc_q(21, 26, 169),
        xa_r4w_macc_q(22, 26, 170),
        lget(11),
        i32(1),
        op(106),
        ltee(11),
        lget(9),
        op(72),
        xa_obj_wasm_br_if(0),
        end(),
        lget(5),
        lget(19),
        lget(10),
        xa_obj_wasm_simd(172),
        lget(20),
        lget(10),
        xa_obj_wasm_simd(172),
        xa_obj_wasm_simd(133),
        lget(21),
        lget(10),
        xa_obj_wasm_simd(172),
        lget(22),
        lget(10),
        xa_obj_wasm_simd(172),
        xa_obj_wasm_simd(133),
        xa_obj_wasm_simd(102),
        xa_r4w_vst(0),
        xa_r4w_add32(5, 16),
        xa_r4w_loop_dec(8, 16),
        end(),
        i64(0)
    );
    vec![
        "rt_r4_macc_u8_hw",
        xa_r4w_rep(5, 126, None),
        vec![126],
        xa_r4w_rep(13, 127, xa_r4w_rep(11, 123, None)),
        body
    ]
}

/// Finalize one 64-bit accumulator lane of `rt_r4_resample_h_hw` and store clamped i32 at `[dp + off]`.
// local
fn xa_r4w_rh_store_lane(vloc: Val, lane: Val, off: Val, acc: Val) -> Val {
    xa_be_wasm_asm(
        acc,
        lget(6),
        lget(vloc),
        xa_obj_wasm_simd_lane(29, lane),
        lset(19),
        lget(13),
        if_(126),
        lget(19),
        i64(8),
        op(134),
        lget(17),
        op(124),
        lget(18),
        op(128),
        else_(),
        lget(19),
        lget(17),
        op(124),
        lget(18),
        op(135),
        end(),
        ltee(19),
        i64(-2147483648),
        op(83),
        if_(126),
        i64(-2147483648),
        else_(),
        lget(19),
        i64(2147483647),
        op(85),
        if_(126),
        i64(2147483647),
        else_(),
        lget(19),
        end(),
        end(),
        op(167),
        mem(54, 2, off)
    )
}

/// Emit `rt_r4_resample_h_hw(dst16, src, tidx, tw, toff, params) -> 0` using exact 64-bit `i64x2.extmul` (ch == 4).
// local
fn xa_r4w_resample_h_rec() -> Val {
    let body = xa_be_wasm_asm(
        None,
        xa_r4w_wrap(0, 6),
        xa_r4w_wrap(1, 7),
        xa_r4w_wrap(2, 8),
        xa_r4w_wrap(3, 9),
        xa_r4w_wrap(4, 10),
        xa_r4w_wrap(5, 11),
        lget(11),
        mem(40, 2, 0),
        lset(12),
        lget(11),
        mem(40, 2, 16),
        lset(13),
        lget(11),
        mem(41, 3, 24),
        lset(17),
        lget(11),
        mem(41, 3, 32),
        lset(18),
        i32(0),
        lset(14),
        xa_obj_wasm_block(64),
        xa_obj_wasm_loop(64),
        lget(14),
        lget(12),
        op(78),
        xa_obj_wasm_br_if(1),
        lget(10),
        lget(14),
        i32(3),
        op(116),
        op(106),
        mem(40, 2, 0),
        lset(15),
        lget(10),
        lget(14),
        i32(3),
        op(116),
        op(106),
        mem(40, 2, 8),
        lset(16),
        xa_r4w_vzero(),
        lset(20),
        xa_r4w_vzero(),
        lset(21),
        xa_obj_wasm_block(64),
        xa_obj_wasm_loop(64),
        lget(15),
        lget(16),
        op(78),
        xa_obj_wasm_br_if(1),
        lget(7),
        lget(8),
        lget(15),
        i32(3),
        op(116),
        op(106),
        mem(40, 2, 0),
        i32(2),
        op(116),
        op(106),
        xa_r4w_vmem(92, 0, 0),
        xa_obj_wasm_simd(137),
        xa_obj_wasm_simd(169),
        lset(22),
        lget(9),
        lget(15),
        i32(3),
        op(116),
        op(106),
        mem(40, 2, 0),
        xa_obj_wasm_simd(17),
        lset(23),
        lget(20),
        lget(22),
        lget(23),
        xa_obj_wasm_simd(220),
        xa_obj_wasm_simd(206),
        lset(20),
        lget(21),
        lget(22),
        lget(23),
        xa_obj_wasm_simd(221),
        xa_obj_wasm_simd(206),
        lset(21),
        xa_r4w_add32(15, 1),
        br(0),
        end(),
        end(),
        xa_r4w_rh_store_lane(20, 0, 0),
        xa_r4w_rh_store_lane(20, 1, 4),
        xa_r4w_rh_store_lane(21, 0, 8),
        xa_r4w_rh_store_lane(21, 1, 12),
        xa_r4w_add32(6, 16),
        xa_r4w_add32(14, 1),
        br(0),
        end(),
        end(),
        i64(0)
    );
    vec![
        "rt_r4_resample_h_hw",
        xa_r4w_rep(6, 126, None),
        vec![126],
        xa_r4w_rep(11, 127, xa_r4w_rep(3, 126, xa_r4w_rep(4, 123, None))),
        body
    ]
}

/// Finalize one 64-bit accumulator lane of `rt_r4_resample_v16_hw` and store clamped u8 at `[dp + off]`.
// local
fn xa_r4w_rv_store_lane(vloc: Val, lane: Val, off: Val, acc: Val) -> Val {
    xa_be_wasm_asm(
        acc,
        lget(6),
        lget(vloc),
        xa_obj_wasm_simd_lane(29, lane),
        lget(19),
        op(124),
        lset(21),
        lget(14),
        if_(126),
        lget(21),
        i64(0),
        op(87),
        if_(126),
        i64(0),
        else_(),
        lget(21),
        lget(20),
        op(128),
        end(),
        else_(),
        lget(21),
        lget(20),
        op(135),
        end(),
        ltee(21),
        i64(0),
        op(83),
        if_(126),
        i64(0),
        else_(),
        lget(21),
        i64(255),
        op(85),
        if_(126),
        i64(255),
        else_(),
        lget(21),
        end(),
        end(),
        op(167),
        mem(58, 0, off)
    )
}

/// Emit `rt_r4_resample_v16_hw(dst, hbuf, hstr, tidx, tw, desc) -> 0` using exact 64-bit `i64x2.extmul` at 4 B/iter.
// local
fn xa_r4w_resample_v16_rec() -> Val {
    let body = xa_be_wasm_asm(
        None,
        xa_r4w_wrap(0, 6),
        xa_r4w_wrap(1, 7),
        xa_r4w_wrap(2, 8),
        xa_r4w_wrap(3, 9),
        xa_r4w_wrap(4, 10),
        xa_r4w_wrap(5, 11),
        lget(11),
        mem(40, 2, 8),
        lset(12),
        lget(11),
        mem(40, 2, 16),
        lset(18),
        lget(11),
        mem(40, 2, 24),
        lset(17),
        lget(11),
        mem(40, 2, 32),
        lset(13),
        lget(11),
        mem(40, 2, 40),
        lset(14),
        lget(11),
        mem(41, 3, 48),
        lset(19),
        lget(11),
        mem(41, 3, 56),
        lset(20),
        i32(0),
        lset(15),
        xa_obj_wasm_block(64),
        xa_obj_wasm_loop(64),
        lget(15),
        lget(12),
        op(78),
        xa_obj_wasm_br_if(1),
        lget(18),
        lset(16),
        xa_r4w_vzero(),
        lset(22),
        xa_r4w_vzero(),
        lset(23),
        xa_obj_wasm_block(64),
        xa_obj_wasm_loop(64),
        lget(16),
        lget(17),
        op(78),
        xa_obj_wasm_br_if(1),
        lget(7),
        lget(9),
        lget(16),
        i32(3),
        op(116),
        op(106),
        mem(40, 2, 0),
        lget(13),
        op(107),
        lget(8),
        op(108),
        lget(15),
        op(106),
        i32(2),
        op(116),
        op(106),
        xa_r4w_vld(0),
        lset(24),
        lget(10),
        lget(16),
        i32(3),
        op(116),
        op(106),
        mem(40, 2, 0),
        xa_obj_wasm_simd(17),
        lset(25),
        lget(22),
        lget(24),
        lget(25),
        xa_obj_wasm_simd(220),
        xa_obj_wasm_simd(206),
        lset(22),
        lget(23),
        lget(24),
        lget(25),
        xa_obj_wasm_simd(221),
        xa_obj_wasm_simd(206),
        lset(23),
        xa_r4w_add32(16, 1),
        br(0),
        end(),
        end(),
        xa_r4w_rv_store_lane(22, 0, 0),
        xa_r4w_rv_store_lane(22, 1, 1),
        xa_r4w_rv_store_lane(23, 0, 2),
        xa_r4w_rv_store_lane(23, 1, 3),
        xa_r4w_add32(6, 4),
        xa_r4w_add32(15, 4),
        br(0),
        end(),
        end(),
        i64(0)
    );
    vec![
        "rt_r4_resample_v16_hw",
        xa_r4w_rep(6, 126, None),
        vec![126],
        xa_r4w_rep(13, 127, xa_r4w_rep(3, 126, xa_r4w_rep(4, 123, None))),
        body
    ]
}

/// Dispatch Wasm32 SIMD128 R4 media leaf routines and `rt_media_hw_probe`; returns nil when not overridden.
pub fn xa_be_wasm_media_leaf_rec(nm: Val, ns: Val) -> Val {
    if (nm == "rt_media_hw_probe") {
        vec![
            nm,
            vec![126],
            vec![126],
            None,
            xa_obj_wasm_i64_const((if al_truthy(&(ns)) { 0 } else { 1 }), None)
        ]
    } else if al_truthy(&(ns)) {
        None
    } else if (nm == "rt_r4_byte_op_hw") {
        xa_r4w_byte_op_rec()
    } else if (nm == "rt_r4_swizzle4_hw") {
        xa_r4w_swizzle4_rec()
    } else if (nm == "rt_r4_deinterleave_hw") {
        xa_r4w_deinterleave_rec()
    } else if (nm == "rt_r4_interleave_hw") {
        xa_r4w_interleave_rec()
    } else if (nm == "rt_r4_macc_u8_hw") {
        xa_r4w_macc_u8_rec()
    } else if (nm == "rt_r4_resample_h_hw") {
        xa_r4w_resample_h_rec()
    } else if (nm == "rt_r4_resample_v16_hw") {
        xa_r4w_resample_v16_rec()
    } else {
        None
    }
}

/// AIR fixture (part A) with negative diamond/bounds/strbuf/veclen counterexamples that MUST NOT outline.
// local
fn xa_be_wasm_diet_neg_fixture_a() -> Val {
    vec![
        sym("air-module"),
        sym("wasmdietnega"),
        vec![
            sym("func"),
            sym("neg_stricter_bounds"),
            vec![vec![sym("v"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("attrs"),
                vec![
                    sym("effects"),
                    sym("read"),
                    sym("write"),
                    sym("alloc"),
                    sym("move"),
                    sym("hp"),
                    sym("trap"),
                    sym("div"),
                    sym("noreturn")
                ],
                vec![sym("caps")]
            ],
            vec![
                sym("block"),
                sym("entry"),
                vec![vec![sym("v"), sym("val")]],
                vec![sym("="), vec![sym("c1"), sym("val")], vec![sym("h.const"), vec![sym("i"), 1]]],
                vec![sym("="), vec![sym("w"), sym("i64")], vec![sym("l.val.bits"), sym("v")]],
                vec![sym("="), vec![sym("tg"), sym("i64")], vec![sym("l.and"), sym("w"), vec![sym("i"), 7]]],
                vec![sym("="), vec![sym("is5"), sym("b1")], vec![sym("l.eq"), sym("tg"), vec![sym("i"), 5]]],
                vec![sym("br"), sym("is5"), sym("bsub"), sym("bc")]
            ],
            vec![
                sym("block"),
                sym("bsub"),
                None,
                vec![
                    sym("="),
                    vec![sym("h"), sym("i64")],
                    vec![sym("l.load"), vec![sym("type"), sym("i64")], sym("v"), vec![sym("i"), -5]]
                ],
                vec![sym("="), vec![sym("s"), sym("i64")], vec![sym("l.and"), sym("h"), vec![sym("i"), 248]]],
                vec![sym("="), vec![sym("i104"), sym("b1")], vec![sym("l.eq"), sym("s"), vec![sym("i"), 104]]],
                vec![sym("br"), sym("i104"), sym("bt"), sym("bc")]
            ],
            vec![
                sym("block"),
                sym("bt"),
                None,
                vec![
                    sym("="),
                    vec![sym("ln"), sym("i64")],
                    vec![sym("l.load"), vec![sym("type"), sym("i64")], sym("v"), vec![sym("i"), 3]]
                ],
                vec![sym("="), vec![sym("ok"), sym("b1")], vec![sym("l.ult"), vec![sym("i"), 2], sym("ln")]],
                vec![sym("br"), sym("ok"), sym("bld"), sym("btr")]
            ],
            vec![
                sym("block"),
                sym("bld"),
                None,
                vec![
                    sym("="),
                    vec![sym("r"), sym("val")],
                    vec![sym("l.load"), vec![sym("type"), sym("val")], sym("v"), vec![sym("i"), 19]]
                ],
                vec![sym("jump"), sym("bj"), sym("r")]
            ],
            vec![sym("block"), sym("btr"), None, vec![sym("trap"), vec![sym("sym"), sym("bounds")]]],
            vec![
                sym("block"),
                sym("bc"),
                None,
                vec![
                    sym("="),
                    vec![sym("r2"), sym("val")],
                    vec![sym("call.rt"), vec![sym("sym"), sym("rt_b_vec_ref")], sym("v"), sym("c1")]
                ],
                vec![sym("jump"), sym("bj"), sym("r2")]
            ],
            vec![sym("block"), sym("bj"), vec![vec![sym("res"), sym("val")]], vec![sym("ret"), sym("res")]]
        ],
        vec![
            sym("func"),
            sym("neg_k1_unrel"),
            vec![vec![sym("v"), sym("val")], vec![sym("p"), sym("b1")]],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("attrs"),
                vec![
                    sym("effects"),
                    sym("read"),
                    sym("write"),
                    sym("alloc"),
                    sym("move"),
                    sym("hp"),
                    sym("trap"),
                    sym("div"),
                    sym("noreturn")
                ],
                vec![sym("caps")]
            ],
            vec![
                sym("block"),
                sym("entry"),
                vec![vec![sym("v"), sym("val")], vec![sym("p"), sym("b1")]],
                vec![sym("="), vec![sym("c1"), sym("val")], vec![sym("h.const"), vec![sym("i"), 1]]],
                vec![sym("br"), sym("p"), sym("bld"), sym("bc")]
            ],
            vec![
                sym("block"),
                sym("bld"),
                None,
                vec![
                    sym("="),
                    vec![sym("r"), sym("val")],
                    vec![sym("l.load"), vec![sym("type"), sym("val")], sym("v"), vec![sym("i"), 19]]
                ],
                vec![sym("jump"), sym("bj"), sym("r")]
            ],
            vec![
                sym("block"),
                sym("bc"),
                None,
                vec![
                    sym("="),
                    vec![sym("r2"), sym("val")],
                    vec![sym("call.rt"), vec![sym("sym"), sym("rt_b_vec_ref")], sym("v"), sym("c1")]
                ],
                vec![sym("jump"), sym("bj"), sym("r2")]
            ],
            vec![sym("block"), sym("bj"), vec![vec![sym("res"), sym("val")]], vec![sym("ret"), sym("res")]]
        ],
        vec![
            sym("func"),
            sym("neg_veclen_2arg"),
            vec![vec![sym("v"), sym("val")], vec![sym("ex"), sym("i64")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), vec![sym("effects"), sym("read")], vec![sym("caps")]],
            vec![
                sym("block"),
                sym("entry"),
                vec![vec![sym("v"), sym("val")], vec![sym("ex"), sym("i64")]],
                vec![
                    sym("="),
                    vec![sym("h"), sym("i64")],
                    vec![sym("l.load"), vec![sym("type"), sym("i64")], sym("v"), vec![sym("i"), -5]]
                ],
                vec![sym("="), vec![sym("s"), sym("i64")], vec![sym("l.and"), sym("h"), vec![sym("i"), 248]]],
                vec![sym("="), vec![sym("i104"), sym("b1")], vec![sym("l.eq"), sym("s"), vec![sym("i"), 104]]],
                vec![sym("br"), sym("i104"), sym("b104"), sym("braw")]
            ],
            vec![
                sym("block"),
                sym("b104"),
                None,
                vec![
                    sym("="),
                    vec![sym("d0"), sym("i64")],
                    vec![sym("l.load"), vec![sym("type"), sym("i64")], sym("v"), vec![sym("i"), 3]]
                ],
                vec![sym("="), vec![sym("d1"), sym("i64")], vec![sym("l.shl"), sym("d0"), vec![sym("i"), 3]]],
                vec![sym("="), vec![sym("d2"), sym("val")], vec![sym("l.fix.word"), sym("d1")]],
                vec![sym("jump"), sym("bj"), sym("d2"), sym("ex")]
            ],
            vec![
                sym("block"),
                sym("braw"),
                None,
                vec![sym("="), vec![sym("e0"), sym("i64")], vec![sym("l.shr"), sym("h"), vec![sym("i"), 8]]],
                vec![sym("="), vec![sym("e1"), sym("i64")], vec![sym("l.sub"), sym("e0"), vec![sym("i"), 8]]],
                vec![sym("="), vec![sym("e2"), sym("val")], vec![sym("l.fix.word"), sym("e1")]],
                vec![sym("jump"), sym("bj"), sym("e2"), sym("ex")]
            ],
            vec![
                sym("block"),
                sym("bj"),
                vec![vec![sym("res"), sym("val")], vec![sym("y"), sym("i64")]],
                vec![sym("ret"), sym("res")]
            ]
        ],
        vec![
            sym("func"),
            sym("neg_sb_extra"),
            vec![vec![sym("sb"), sym("val")], vec![sym("x"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("attrs"),
                vec![
                    sym("effects"),
                    sym("read"),
                    sym("write"),
                    sym("alloc"),
                    sym("move"),
                    sym("hp"),
                    sym("trap"),
                    sym("div"),
                    sym("noreturn")
                ],
                vec![sym("caps")]
            ],
            vec![
                sym("block"),
                sym("entry"),
                vec![vec![sym("sb"), sym("val")], vec![sym("x"), sym("val")]],
                vec![
                    sym("="),
                    vec![sym("s0"), sym("i64")],
                    vec![sym("l.tc.load"), vec![sym("type"), sym("i64")], vec![sym("sym"), sym("sandbox")]]
                ],
                vec![sym("="), vec![sym("c0"), sym("b1")], vec![sym("l.ne"), sym("s0"), vec![sym("i"), 2]]],
                vec![sym("br"), sym("c0"), sym("bw"), sym("bc")]
            ],
            vec![
                sym("block"),
                sym("bw"),
                None,
                vec![sym("="), vec![sym("vw"), sym("i64")], vec![sym("l.val.bits"), sym("sb")]],
                vec![sym("="), vec![sym("ob"), sym("i64")], vec![sym("l.sub"), sym("vw"), vec![sym("i"), 5]]],
                vec![
                    sym("="),
                    vec![sym("ow"), sym("i64")],
                    vec![sym("call.rt"), vec![sym("sym"), sym("rt_w1d_vec_writable")], sym("ob")]
                ],
                vec![sym("="), vec![sym("cw"), sym("b1")], vec![sym("l.ne"), sym("ow"), vec![sym("i"), 0]]],
                vec![sym("br"), sym("cw"), sym("bcap"), sym("bc")]
            ],
            vec![
                sym("block"),
                sym("bcap"),
                None,
                vec![
                    sym("="),
                    vec![sym("nr"), sym("i64")],
                    vec![sym("l.load"), vec![sym("type"), sym("i64")], sym("sb"), vec![sym("i"), 3]]
                ],
                vec![
                    sym("="),
                    vec![sym("cp"), sym("i64")],
                    vec![sym("l.load"), vec![sym("type"), sym("i64")], sym("sb"), vec![sym("i"), 11]]
                ],
                vec![sym("="), vec![sym("cc"), sym("b1")], vec![sym("l.ult"), sym("nr"), sym("cp")]],
                vec![sym("br"), sym("cc"), sym("bst"), sym("bc")]
            ],
            vec![
                sym("block"),
                sym("bst"),
                None,
                vec![
                    sym("="),
                    vec![sym("b8"), sym("i8")],
                    vec![sym("l.trunc"), vec![sym("type"), sym("i8")], vec![sym("i"), 99]]
                ],
                vec![
                    sym("l.storex"),
                    vec![sym("type"), sym("i8")],
                    sym("sb"),
                    sym("nr"),
                    vec![sym("i"), 1],
                    vec![sym("i"), 19],
                    sym("b8")
                ],
                vec![sym("="), vec![sym("n1"), sym("i64")], vec![sym("l.add"), sym("nr"), vec![sym("i"), 1]]],
                vec![sym("l.store"), vec![sym("type"), sym("i64")], sym("sb"), vec![sym("i"), 3], sym("n1")],
                vec![sym("jump"), sym("bj"), sym("sb")]
            ],
            vec![
                sym("block"),
                sym("bc"),
                None,
                vec![
                    sym("="),
                    vec![sym("r"), sym("val")],
                    vec![sym("call.rt"), vec![sym("sym"), sym("rt_fbip_strbuf_push_byte")], sym("sb"), sym("x")]
                ],
                vec![sym("jump"), sym("bj"), sym("r")]
            ],
            vec![sym("block"), sym("bj"), vec![vec![sym("res"), sym("val")]], vec![sym("ret"), sym("res")]]
        ],
        vec![
            sym("func"),
            sym("neg_sb_nonpwf"),
            vec![vec![sym("sb"), sym("val")], vec![sym("x"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("attrs"),
                vec![
                    sym("effects"),
                    sym("read"),
                    sym("write"),
                    sym("alloc"),
                    sym("move"),
                    sym("hp"),
                    sym("trap"),
                    sym("div"),
                    sym("noreturn")
                ],
                vec![sym("caps")]
            ],
            vec![
                sym("block"),
                sym("entry"),
                vec![vec![sym("sb"), sym("val")], vec![sym("x"), sym("val")]],
                vec![
                    sym("="),
                    vec![sym("s0"), sym("i64")],
                    vec![sym("l.tc.load"), vec![sym("type"), sym("i64")], vec![sym("sym"), sym("sandbox")]]
                ],
                vec![sym("="), vec![sym("c0"), sym("b1")], vec![sym("l.ne"), sym("s0"), vec![sym("i"), 2]]],
                vec![sym("br"), sym("c0"), sym("bw"), sym("bc")]
            ],
            vec![
                sym("block"),
                sym("bw"),
                None,
                vec![sym("="), vec![sym("vw"), sym("i64")], vec![sym("l.val.bits"), sym("sb")]],
                vec![sym("="), vec![sym("ob"), sym("i64")], vec![sym("l.sub"), sym("vw"), vec![sym("i"), 5]]],
                vec![
                    sym("="),
                    vec![sym("ow"), sym("i64")],
                    vec![sym("call.rt"), vec![sym("sym"), sym("rt_w1d_vec_writable")], sym("ob")]
                ],
                vec![sym("="), vec![sym("cw"), sym("b1")], vec![sym("l.ne"), sym("ow"), vec![sym("i"), 0]]],
                vec![sym("br"), sym("cw"), sym("bcap"), sym("bc")]
            ],
            vec![
                sym("block"),
                sym("bcap"),
                None,
                vec![
                    sym("="),
                    vec![sym("nr"), sym("i64")],
                    vec![sym("l.load"), vec![sym("type"), sym("i64")], sym("sb"), vec![sym("i"), 3]]
                ],
                vec![
                    sym("="),
                    vec![sym("cp"), sym("i64")],
                    vec![sym("l.load"), vec![sym("type"), sym("i64")], sym("sb"), vec![sym("i"), 11]]
                ],
                vec![sym("="), vec![sym("cc"), sym("b1")], vec![sym("l.ult"), sym("nr"), sym("cp")]],
                vec![sym("br"), sym("cc"), sym("bst"), sym("bc")]
            ],
            vec![
                sym("block"),
                sym("bst"),
                None,
                vec![sym("="), vec![sym("xw"), sym("i64")], vec![sym("l.val.bits"), sym("x")]],
                vec![sym("="), vec![sym("rv"), sym("i64")], vec![sym("l.sar"), sym("xw"), vec![sym("i"), 3]]],
                vec![
                    sym("="),
                    vec![sym("b8"), sym("i8")],
                    vec![sym("l.trunc"), vec![sym("type"), sym("i8")], sym("rv")]
                ],
                vec![
                    sym("l.storex"),
                    vec![sym("type"), sym("i8")],
                    sym("sb"),
                    sym("nr"),
                    vec![sym("i"), 1],
                    vec![sym("i"), 19],
                    sym("b8")
                ],
                vec![sym("="), vec![sym("n1"), sym("i64")], vec![sym("l.add"), sym("nr"), vec![sym("i"), 1]]],
                vec![sym("l.store"), vec![sym("type"), sym("i64")], sym("sb"), vec![sym("i"), 3], sym("n1")],
                vec![sym("jump"), sym("bj"), sym("sb"), vec![sym("i"), 42]]
            ],
            vec![
                sym("block"),
                sym("bc"),
                None,
                vec![
                    sym("="),
                    vec![sym("r"), sym("val")],
                    vec![sym("call.rt"), vec![sym("sym"), sym("rt_fbip_strbuf_push_byte")], sym("sb"), sym("x")]
                ],
                vec![sym("jump"), sym("bj"), sym("r"), vec![sym("i"), 0]]
            ],
            vec![
                sym("block"),
                sym("bj"),
                vec![vec![sym("res"), sym("val")], vec![sym("liveflag"), sym("i64")]],
                vec![sym("ret"), sym("res")]
            ]
        ]
    ]
}

/// AIR fixture (part B) with negative match2/ADT/const-ret counterexamples and valid positive patterns.
// local
fn xa_be_wasm_diet_neg_fixture_b() -> Val {
    vec![
        sym("air-module"),
        sym("wasmdietnegb"),
        vec![sym("data"), sym("str_rt"), sym("string"), "Runtime type error"],
        vec![sym("data"), sym("str_ma"), sym("string"), "corrupted ADT arity"],
        vec![sym("data"), sym("str_mf"), sym("string"), "Match failure"],
        vec![
            sym("func"),
            sym("neg_match2_esc"),
            vec![vec![sym("v"), sym("val")], vec![sym("vl"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("attrs"),
                vec![
                    sym("effects"),
                    sym("read"),
                    sym("write"),
                    sym("alloc"),
                    sym("move"),
                    sym("hp"),
                    sym("trap"),
                    sym("div"),
                    sym("noreturn")
                ],
                vec![sym("caps")]
            ],
            vec![
                sym("block"),
                sym("entry"),
                vec![vec![sym("v"), sym("val")], vec![sym("vl"), sym("val")]],
                vec![sym("="), vec![sym("lb"), sym("i64")], vec![sym("l.val.bits"), sym("vl")]],
                vec![sym("="), vec![sym("c0"), sym("b1")], vec![sym("l.ge"), sym("lb"), vec![sym("i"), 8]]],
                vec![sym("br"), sym("c0"), sym("brt"), sym("bmf")]
            ],
            vec![
                sym("block"),
                sym("brt"),
                None,
                vec![
                    sym("="),
                    vec![sym("r"), sym("val")],
                    vec![sym("call.rt"), vec![sym("sym"), sym("rt_wasm_vref0")], sym("v")]
                ],
                vec![sym("jump"), sym("bt"), sym("r")]
            ],
            vec![
                sym("block"),
                sym("bt"),
                vec![vec![sym("tp"), sym("val")]],
                vec![sym("="), vec![sym("eb"), sym("i64")], vec![sym("l.val.bits"), sym("tp")]],
                vec![sym("="), vec![sym("ce0"), sym("b1")], vec![sym("l.eq"), sym("eb"), vec![sym("i"), 80]]],
                vec![sym("br"), sym("ce0"), sym("ch0"), sym("cx1")]
            ],
            vec![
                sym("block"),
                sym("ch0"),
                None,
                vec![sym("="), vec![sym("ci0"), sym("b1")], vec![sym("l.eq"), sym("lb"), vec![sym("i"), 16]]],
                vec![sym("br"), sym("ci0"), sym("a0"), sym("bma")]
            ],
            vec![
                sym("block"),
                sym("cx1"),
                None,
                vec![sym("="), vec![sym("xi1"), sym("b1")], vec![sym("l.eq"), sym("eb"), vec![sym("i"), 88]]],
                vec![sym("br"), sym("xi1"), sym("ch1"), sym("bmf")]
            ],
            vec![
                sym("block"),
                sym("ch1"),
                None,
                vec![sym("="), vec![sym("ci1"), sym("b1")], vec![sym("l.eq"), sym("lb"), vec![sym("i"), 16]]],
                vec![sym("br"), sym("ci1"), sym("a1"), sym("bma")]
            ],
            vec![sym("block"), sym("a0"), None, vec![sym("ret"), sym("tp")]],
            vec![sym("block"), sym("a1"), None, vec![sym("ret"), sym("v")]],
            vec![
                sym("block"),
                sym("bma"),
                None,
                vec![sym("="), vec![sym("em"), sym("val")], vec![sym("h.const"), vec![sym("data"), sym("str_ma")]]],
                vec![sym("trap"), vec![sym("sym"), sym("user")], sym("em")]
            ],
            vec![
                sym("block"),
                sym("bmf"),
                None,
                vec![sym("="), vec![sym("ef"), sym("val")], vec![sym("h.const"), vec![sym("data"), sym("str_mf")]]],
                vec![sym("trap"), vec![sym("sym"), sym("user")], sym("ef")]
            ]
        ],
        vec![
            sym("func"),
            sym("neg_adt_inv"),
            vec![vec![sym("a"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("attrs"),
                vec![
                    sym("effects"),
                    sym("read"),
                    sym("write"),
                    sym("alloc"),
                    sym("move"),
                    sym("hp"),
                    sym("trap"),
                    sym("div"),
                    sym("noreturn")
                ],
                vec![sym("caps")]
            ],
            vec![
                sym("block"),
                sym("entry"),
                vec![vec![sym("a"), sym("val")]],
                vec![sym("="), vec![sym("l0"), sym("i64")], vec![sym("l.val.bits"), sym("a")]],
                vec![sym("="), vec![sym("l1"), sym("i64")], vec![sym("l.and"), sym("l0"), vec![sym("i"), 7]]],
                vec![sym("="), vec![sym("l2"), sym("b1")], vec![sym("l.eq"), sym("l1"), vec![sym("i"), 5]]],
                vec![sym("br"), sym("l2"), sym("lb0"), sym("els1")]
            ],
            vec![
                sym("block"),
                sym("lb0"),
                None,
                vec![
                    sym("="),
                    vec![sym("l3"), sym("i64")],
                    vec![sym("l.load"), vec![sym("type"), sym("i64")], sym("a"), vec![sym("i"), -5]]
                ],
                vec![sym("="), vec![sym("l4"), sym("i64")], vec![sym("l.and"), sym("l3"), vec![sym("i"), 248]]],
                vec![sym("="), vec![sym("l5"), sym("b1")], vec![sym("l.eq"), sym("l4"), vec![sym("i"), 104]]],
                vec![sym("br"), sym("l5"), sym("and2"), sym("els1")]
            ],
            vec![
                sym("block"),
                sym("and2"),
                None,
                vec![
                    sym("="),
                    vec![sym("l8"), sym("i64")],
                    vec![sym("l.load"), vec![sym("type"), sym("i64")], sym("a"), vec![sym("i"), 3]]
                ],
                vec![sym("="), vec![sym("c8"), sym("b1")], vec![sym("l.ge"), sym("l8"), vec![sym("i"), 1]]],
                vec![sym("br"), sym("c8"), sym("and4"), sym("els1")]
            ],
            vec![
                sym("block"),
                sym("and4"),
                None,
                vec![
                    sym("="),
                    vec![sym("v10"), sym("val")],
                    vec![sym("l.load"), vec![sym("type"), sym("val")], sym("a"), vec![sym("i"), 11]]
                ],
                vec![sym("="), vec![sym("l11"), sym("i64")], vec![sym("l.val.bits"), sym("v10")]],
                vec![sym("="), vec![sym("l12"), sym("i64")], vec![sym("l.and"), sym("l11"), vec![sym("i"), 7]]],
                vec![sym("="), vec![sym("c11"), sym("b1")], vec![sym("l.eq"), sym("l12"), vec![sym("i"), 0]]],
                vec![sym("br"), sym("c11"), sym("and6"), sym("lb3")]
            ],
            vec![
                sym("block"),
                sym("and6"),
                None,
                vec![sym("="), vec![sym("c14"), sym("b1")], vec![sym("l.ge"), sym("l11"), vec![sym("i"), 80]]],
                vec![sym("br"), sym("c14"), sym("and7"), vec![sym("lb4"), sym("c11")]]
            ],
            vec![
                sym("block"),
                sym("and7"),
                None,
                vec![sym("="), vec![sym("c16"), sym("b1")], vec![sym("l.lt"), sym("l11"), vec![sym("i"), 96]]],
                vec![sym("br"), sym("c16"), sym("ok"), vec![sym("lb4"), sym("c11")]]
            ],
            vec![
                sym("block"),
                sym("lb3"),
                None,
                vec![sym("="), vec![sym("l18"), sym("b1")], vec![sym("l.eq"), sym("l12"), vec![sym("i"), 6]]],
                vec![sym("br"), sym("l18"), sym("and8"), sym("els1")]
            ],
            vec![
                sym("block"),
                sym("lb4"),
                vec![vec![sym("l19"), sym("b1")]],
                vec![sym("br"), sym("l19"), sym("and8"), sym("els1")]
            ],
            vec![
                sym("block"),
                sym("and8"),
                None,
                vec![sym("="), vec![sym("v19"), sym("val")], vec![sym("h.const"), vec![sym("i"), 10]]],
                vec![sym("br"), sym("c11"), sym("lb5"), sym("lb6")]
            ],
            vec![
                sym("block"),
                sym("lb5"),
                None,
                vec![sym("="), vec![sym("l26"), sym("b1")], vec![sym("l.ge"), sym("l11"), vec![sym("i"), 80]]],
                vec![sym("br"), sym("l26"), sym("and9"), sym("els1")]
            ],
            vec![
                sym("block"),
                sym("lb6"),
                None,
                vec![
                    sym("="),
                    vec![sym("l27"), sym("val")],
                    vec![sym("call.rt"), vec![sym("sym"), sym("rt_b_ge")], sym("v10"), sym("v19")]
                ],
                vec![sym("="), vec![sym("l28"), sym("i64")], vec![sym("l.val.bits"), sym("l27")]],
                vec![sym("="), vec![sym("l29"), sym("b1")], vec![sym("l.ne"), sym("l28"), vec![sym("i"), 7]]],
                vec![sym("br"), sym("l29"), sym("and9"), sym("els1")]
            ],
            vec![
                sym("block"),
                sym("and9"),
                None,
                vec![sym("="), vec![sym("v21"), sym("val")], vec![sym("h.const"), vec![sym("i"), 12]]],
                vec![sym("="), vec![sym("l30"), sym("i64")], vec![sym("l.val.bits"), sym("v10")]],
                vec![sym("="), vec![sym("l31"), sym("i64")], vec![sym("l.and"), sym("l30"), vec![sym("i"), 7]]],
                vec![sym("="), vec![sym("l32"), sym("b1")], vec![sym("l.eq"), sym("l31"), vec![sym("i"), 0]]],
                vec![sym("br"), sym("l32"), sym("lb8"), sym("lb9")]
            ],
            vec![
                sym("block"),
                sym("lb8"),
                None,
                vec![sym("="), vec![sym("l33"), sym("b1")], vec![sym("l.lt"), sym("l30"), vec![sym("i"), 96]]],
                vec![sym("br"), sym("l33"), sym("ok"), sym("els1")]
            ],
            vec![
                sym("block"),
                sym("lb9"),
                None,
                vec![
                    sym("="),
                    vec![sym("l34"), sym("val")],
                    vec![sym("call.rt"), vec![sym("sym"), sym("rt_b_lt")], sym("v10"), sym("v21")]
                ],
                vec![sym("="), vec![sym("l35"), sym("i64")], vec![sym("l.val.bits"), sym("l34")]],
                vec![sym("="), vec![sym("l36"), sym("b1")], vec![sym("l.eq"), sym("l35"), vec![sym("i"), 7]]],
                vec![sym("br"), sym("l36"), sym("ok"), sym("els1")]
            ],
            vec![sym("block"), sym("ok"), None, vec![sym("ret"), sym("a")]],
            vec![
                sym("block"),
                sym("els1"),
                None,
                vec![sym("="), vec![sym("er"), sym("val")], vec![sym("h.const"), vec![sym("data"), sym("str_rt")]]],
                vec![sym("trap"), vec![sym("sym"), sym("user")], sym("er")]
            ]
        ],
        vec![
            sym("func"),
            sym("neg_constret_coll"),
            vec![vec![sym("p"), sym("b1")]],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("attrs"),
                vec![
                    sym("effects"),
                    sym("read"),
                    sym("write"),
                    sym("alloc"),
                    sym("move"),
                    sym("hp"),
                    sym("trap"),
                    sym("div"),
                    sym("noreturn")
                ],
                vec![sym("caps")]
            ],
            vec![
                sym("block"),
                sym("entry"),
                vec![vec![sym("p"), sym("b1")]],
                vec![sym("br"), sym("p"), sym("b0"), sym("b1")]
            ],
            vec![
                sym("block"),
                sym("b0"),
                None,
                vec![sym("="), vec![sym("x0"), sym("val")], vec![sym("h.const"), vec![sym("sym"), sym("a,s:b")]]],
                vec![sym("="), vec![sym("x1"), sym("val")], vec![sym("h.const"), vec![sym("sym"), sym("c")]]],
                vec![
                    sym("="),
                    vec![sym("r0"), sym("val")],
                    vec![sym("call.rt"), vec![sym("sym"), sym("rt_alloc_vec2_wasm")], sym("x0"), sym("x1")]
                ],
                vec![sym("ret"), sym("r0")]
            ],
            vec![
                sym("block"),
                sym("b1"),
                None,
                vec![sym("="), vec![sym("y0"), sym("val")], vec![sym("h.const"), vec![sym("sym"), sym("a")]]],
                vec![sym("="), vec![sym("y1"), sym("val")], vec![sym("h.const"), vec![sym("sym"), sym("b,s:c")]]],
                vec![
                    sym("="),
                    vec![sym("r1"), sym("val")],
                    vec![sym("call.rt"), vec![sym("sym"), sym("rt_alloc_vec2_wasm")], sym("y0"), sym("y1")]
                ],
                vec![sym("ret"), sym("r1")]
            ]
        ],
        vec![
            sym("func"),
            sym("pos_constret_same"),
            vec![vec![sym("p"), sym("b1")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), vec![sym("effects")], vec![sym("caps")]],
            vec![
                sym("block"),
                sym("entry"),
                vec![vec![sym("p"), sym("b1")]],
                vec![sym("br"), sym("p"), sym("b0"), sym("b1")]
            ],
            vec![
                sym("block"),
                sym("b0"),
                None,
                vec![sym("="), vec![sym("x0"), sym("val")], vec![sym("h.const"), vec![sym("i"), 7]]],
                vec![sym("ret"), sym("x0")]
            ],
            vec![
                sym("block"),
                sym("b1"),
                None,
                vec![sym("="), vec![sym("x1"), sym("val")], vec![sym("h.const"), vec![sym("i"), 7]]],
                vec![sym("ret"), sym("x1")]
            ]
        ],
        vec![
            sym("func"),
            sym("pos_match2_ok"),
            vec![vec![sym("v"), sym("val")], vec![sym("vl"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("attrs"),
                vec![
                    sym("effects"),
                    sym("read"),
                    sym("write"),
                    sym("alloc"),
                    sym("move"),
                    sym("hp"),
                    sym("trap"),
                    sym("div"),
                    sym("noreturn")
                ],
                vec![sym("caps")]
            ],
            vec![
                sym("block"),
                sym("entry"),
                vec![vec![sym("v"), sym("val")], vec![sym("vl"), sym("val")]],
                vec![sym("="), vec![sym("lb"), sym("i64")], vec![sym("l.val.bits"), sym("vl")]],
                vec![sym("="), vec![sym("c0"), sym("b1")], vec![sym("l.ge"), sym("lb"), vec![sym("i"), 8]]],
                vec![sym("br"), sym("c0"), sym("brt"), sym("bmf")]
            ],
            vec![
                sym("block"),
                sym("brt"),
                None,
                vec![
                    sym("="),
                    vec![sym("r"), sym("val")],
                    vec![sym("call.rt"), vec![sym("sym"), sym("rt_wasm_vref0")], sym("v")]
                ],
                vec![sym("jump"), sym("bt"), sym("r")]
            ],
            vec![
                sym("block"),
                sym("bt"),
                vec![vec![sym("tp"), sym("val")]],
                vec![sym("="), vec![sym("eb"), sym("i64")], vec![sym("l.val.bits"), sym("tp")]],
                vec![sym("="), vec![sym("ce0"), sym("b1")], vec![sym("l.eq"), sym("eb"), vec![sym("i"), 80]]],
                vec![sym("br"), sym("ce0"), sym("ch0"), sym("cx1")]
            ],
            vec![
                sym("block"),
                sym("ch0"),
                None,
                vec![sym("="), vec![sym("ci0"), sym("b1")], vec![sym("l.eq"), sym("lb"), vec![sym("i"), 16]]],
                vec![sym("br"), sym("ci0"), sym("a0"), sym("bma")]
            ],
            vec![
                sym("block"),
                sym("cx1"),
                None,
                vec![sym("="), vec![sym("xi1"), sym("b1")], vec![sym("l.eq"), sym("eb"), vec![sym("i"), 88]]],
                vec![sym("br"), sym("xi1"), sym("ch1"), sym("bmf")]
            ],
            vec![
                sym("block"),
                sym("ch1"),
                None,
                vec![sym("="), vec![sym("ci1"), sym("b1")], vec![sym("l.eq"), sym("lb"), vec![sym("i"), 16]]],
                vec![sym("br"), sym("ci1"), sym("a1"), sym("bma")]
            ],
            vec![sym("block"), sym("a0"), None, vec![sym("ret"), sym("v")]],
            vec![sym("block"), sym("a1"), None, vec![sym("ret"), sym("vl")]],
            vec![
                sym("block"),
                sym("bma"),
                None,
                vec![sym("="), vec![sym("em"), sym("val")], vec![sym("h.const"), vec![sym("data"), sym("str_ma")]]],
                vec![sym("trap"), vec![sym("sym"), sym("user")], sym("em")]
            ],
            vec![
                sym("block"),
                sym("bmf"),
                None,
                vec![sym("="), vec![sym("ef"), sym("val")], vec![sym("h.const"), vec![sym("data"), sym("str_mf")]]],
                vec![sym("trap"), vec![sym("sym"), sym("user")], sym("ef")]
            ]
        ]
    ]
}

/// Return true iff AIR function `fn` contains a `call.rt` to `callee`.
// local
fn xa_be_wasm_diet_fn_calls_p(fn_: Val, callee: Val) -> Val {
    let blks = xa_air_fn_blocks(fn_);
    let nb = xa_air_v_nblks(blks);
    xa_be_wasm_diet_blks_call_p(blks, 0, nb, callee)
}

/// Scan `blks[bi..nb-1]` for a `call.rt` to `callee`.
// local
fn xa_be_wasm_diet_blks_call_p(blks: Val, bi: Val, nb: Val, callee: Val) -> Val {
    if (bi >= nb) {
        None
    } else {
        let is = xa_air_blk_insts(xa_air_v_blk_at(blks, bi));
        let ni = xa_air_v_ninsts(is);
        if al_truthy(&(xa_be_wasm_diet_insts_call_p(is, 0, ni, callee))) {
            true
        } else {
            xa_be_wasm_diet_blks_call_p(blks, al_wrap((bi + 1)), nb, callee)
        }
    }
}

/// Scan `insts[i..ni-1]` for a `call.rt` to `callee`.
// local
fn xa_be_wasm_diet_insts_call_p(insts: Val, i: Val, ni: Val, callee: Val) -> Val {
    if (i >= ni) {
        None
    } else {
        let ins = xa_air_v_inst_at(insts, i);
        let a = xa_air_inst_args(ins);
        if ((xa_air_inst_op(ins).to_string() == "call.rt") &&
            pairp(a) &&
            al_eq(xa_air_v_op_tag(head(a)), sym("imm-sym")) &&
            (xa_air_v_op_arg1(head(a)).to_string() == callee)) {
            true
        } else {
            xa_be_wasm_diet_insts_call_p(insts, al_wrap((i + 1)), ni, callee)
        }
    }
}

/// Normalize internal `"user_str"` traps back to `"user"` across `blks[bi..nb-1]` for post-diet AIR verification.
// local
fn xa_be_wasm_diet_norm_ustr_blks(blks: Val, bi: Val, nb: Val, acc: Val) -> Val {
    if (bi >= nb) {
        xa_air_list_to_vec(reverse(acc))
    } else {
        let b = xa_air_v_blk_at(blks, bi);
        let tm = xa_air_blk_term(b);
        let ta = if ((!tm.is_none()) && (xa_air_term_op(tm).to_string() == "trap")) {
            xa_air_term_args(tm)
        } else {
            None
        };
        let ntm = if ((xa_list_len(ta) == 2) && (xa_air_v_op_arg1(head(ta)).to_string() == "user_str")) {
            xa_air_mk_term(
                "trap",
                vec![vec![sym("imm-sym"), "user"], nth(1, ta)],
                xa_air_term_src(tm),
                xa_air_term_attrs(tm)
            )
        } else {
            tm
        };
        xa_be_wasm_diet_norm_ustr_blks(blks, al_wrap((bi + 1)), nb, cons(
            xa_air_mk_blk(
                xa_air_blk_id(b),
                xa_air_blk_name(b),
                xa_air_blk_params(b),
                xa_air_blk_insts(b),
                ntm,
                xa_air_blk_attrs(b)
            ),
            acc
        ))
    }
}

/// Normalize `"user_str"` traps across all functions in `fns` for post-diet AIR verification.
// local
fn xa_be_wasm_diet_norm_ustr_fns(fns: Val, acc: Val) -> Val {
    if fns.is_none() {
        reverse(acc)
    } else {
        let fn_ = head(fns);
        let bs = xa_air_fn_blocks(fn_);
        xa_be_wasm_diet_norm_ustr_fns(tail(fns), cons(
            xa_air_mk_fn(
                xa_air_fn_name(fn_),
                xa_air_fn_params(fn_),
                xa_air_fn_rets(fn_),
                xa_air_fn_effects(fn_),
                xa_air_fn_caps(fn_),
                xa_be_wasm_diet_norm_ustr_blks(bs, 0, xa_air_v_nblks(bs), None),
                xa_air_fn_valtbl(fn_),
                xa_air_fn_valord(fn_),
                xa_air_fn_blkidx(fn_),
                xa_air_fn_attrs(fn_)
            ),
            acc
        ))
    }
}

/// Verify post-diet AIR module `m` with `xa-air-verify-mod-opts` after normalizing internal `user_str` traps.
// local
fn xa_be_wasm_diet_verify_post(m: Val) -> Val {
    let m1 = xa_air_mk_mod(
        xa_air_mod_name(m),
        xa_air_mod_data(m),
        xa_be_wasm_diet_norm_ustr_fns(xa_air_mod_funcs(m), None),
        xa_air_mod_attrs(m)
    );
    let chk = xa_air_verify_mod_opts(m1, true);
    if al_truthy(&(head(chk))) {
        true
    } else {
        panic!("{}", concat("post-diet AIR verify failed: ", xa_air_drv_join_errs(nth(1, chk), "")));
    }
}

/// CLI self-test (`alien-compiler --call xa-be-wasm-diet-neg-selftest-cli`) verifying all negative diamond/guard/dedup
/// counterexamples stay un-rewritten and positive rewrites pass `xa-air-verify-mod-opts` post-diet.
// !caps: (!io !try)
pub fn xa_be_wasm_diet_neg_selftest_cli() -> Val {
    let pa = xa_air_parse_mod(xa_be_wasm_diet_neg_fixture_a());
    let ma = (if al_truthy(&(xa_air_err_p(pa))) { panic!("{}", tail(pa)) } else { tail(pa) });
    let ca = xa_air_verify_mod_opts(ma, true);
    let _a0 = (if al_truthy(&(head(ca))) { true } else { panic!("{}", xa_air_drv_join_errs(nth(1, ca), "")) });
    let pb = xa_air_parse_mod(xa_be_wasm_diet_neg_fixture_b());
    let mb0 = (if al_truthy(&(xa_air_err_p(pb))) { panic!("{}", tail(pb)) } else { tail(pb) });
    let cb = xa_air_verify_mod_opts(mb0, true);
    let _b0 = (if al_truthy(&(head(cb))) { true } else { panic!("{}", xa_air_drv_join_errs(nth(1, cb), "")) });
    let dmb = xa_air_build_data_map_loop(xa_air_mod_data(mb0), HashMap::new());
    let mb = xa_be_wasm_spec_print_mod(mb0, dmb);
    let td_cmp = vec![None, None, None, None, None, None, None, None, map_put(HashMap::new(), "compact", true)];
    let td_dbg = vec![
        None,
        None,
        None,
        None,
        None,
        None,
        None,
        None,
        map_put(map_put(HashMap::new(), "compact", true), "dbg", true)
    ];
    let oa = xa_be_wasm_spec_f64_mod(ma, None, td_cmp);
    let ob = xa_be_wasm_spec_f64_mod(mb, None, td_cmp);
    let obd = xa_be_wasm_spec_f64_mod(mb, None, td_dbg);
    let _v1 = xa_be_wasm_diet_verify_post(oa);
    let _v2 = xa_be_wasm_diet_verify_post(ob);
    let _v3 = xa_be_wasm_diet_verify_post(obd);
    let fa = xa_air_mod_funcs(oa);
    let fb = xa_air_mod_funcs(ob);
    let fbd = xa_air_mod_funcs(obd);
    let ok = if (!(al_truthy(&(xa_be_wasm_diet_fn_calls_p(nth(0, fa), "rt_wasm_vref1"))))) {
        if (!(al_truthy(&(xa_be_wasm_diet_fn_calls_p(nth(1, fa), "rt_wasm_vref1"))))) {
            if (!(al_truthy(&(xa_be_wasm_diet_fn_calls_p(nth(2, fa), "rt_b_vec_len"))))) {
                if (xa_air_v_nblks(xa_air_fn_blocks(nth(3, fa))) == 6) {
                    if (xa_air_v_nblks(xa_air_fn_blocks(nth(4, fa))) == 6) {
                        if (!(al_truthy(&(xa_be_wasm_diet_fn_calls_p(nth(0, fb), "rt_wasm_match_adt2"))))) {
                            if (!(al_truthy(&(xa_be_wasm_diet_fn_calls_p(nth(1, fb), "rt_wasm_chk_adt"))))) {
                                if (xa_air_v_nblks(xa_air_fn_blocks(nth(2, fb))) == 3) {
                                    if (xa_air_v_nblks(xa_air_fn_blocks(nth(3, fb))) == 2) {
                                        if (xa_air_v_nblks(xa_air_fn_blocks(nth(3, fbd))) == 3) {
                                            xa_be_wasm_diet_fn_calls_p(nth(4, fb), "rt_wasm_match_adt2")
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
    };
    if al_truthy(&(ok)) {
        print("[PASS] wasm compact diet negative/positive + post-diet AIR verify self-test");
        0
    } else {
        panic!("{}", "wasm compact diet negative/positive assertion failed");
    }
}

