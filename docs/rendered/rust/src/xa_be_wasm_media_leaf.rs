// [Alien pure view (rust) | 84 fns, 0 structs | 2 effectful]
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
        ],
        vec![
            sym("func"),
            sym("neg_veclen_shared_braw"),
            vec![vec![sym("v"), sym("val")], vec![sym("p"), sym("b1")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), vec![sym("effects"), sym("read"), sym("div")], vec![sym("caps")]],
            vec![
                sym("block"),
                sym("entry"),
                vec![vec![sym("v"), sym("val")], vec![sym("p"), sym("b1")]],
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
                vec![sym("jump"), sym("bj"), sym("d2")]
            ],
            vec![
                sym("block"),
                sym("braw"),
                None,
                vec![sym("="), vec![sym("e0"), sym("i64")], vec![sym("l.shr"), sym("h"), vec![sym("i"), 8]]],
                vec![sym("="), vec![sym("e1"), sym("i64")], vec![sym("l.sub"), sym("e0"), vec![sym("i"), 8]]],
                vec![sym("="), vec![sym("e2"), sym("val")], vec![sym("l.fix.word"), sym("e1")]],
                vec![sym("jump"), sym("bj"), sym("e2")]
            ],
            vec![
                sym("block"),
                sym("bj"),
                vec![vec![sym("res"), sym("val")]],
                vec![sym("br"), sym("p"), sym("bret"), sym("braw")]
            ],
            vec![sym("block"), sym("bret"), None, vec![sym("ret"), sym("res")]]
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
        ],
        vec![
            sym("func"),
            sym("neg_match2_shared_ch0"),
            vec![vec![sym("v"), sym("val")], vec![sym("vl"), sym("val")], vec![sym("p"), sym("b1")]],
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
                vec![vec![sym("v"), sym("val")], vec![sym("vl"), sym("val")], vec![sym("p"), sym("b1")]],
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
            vec![sym("block"), sym("a0"), None, vec![sym("br"), sym("p"), sym("a1"), sym("ch0")]],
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
        ],
        vec![
            sym("func"),
            sym("pos_match2_coll"),
            vec![
                vec![sym("v"), sym("val")],
                vec![sym("vl"), sym("val")],
                vec![sym("__wm2a_0"), sym("val")],
                vec![sym("__wm2f_0"), sym("val")],
                vec![sym("__wm2r_0"), sym("val")],
                vec![sym("__wm2c_0"), sym("val")]
            ],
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
                vec![
                    vec![sym("v"), sym("val")],
                    vec![sym("vl"), sym("val")],
                    vec![sym("__wm2a_0"), sym("val")],
                    vec![sym("__wm2f_0"), sym("val")],
                    vec![sym("__wm2r_0"), sym("val")],
                    vec![sym("__wm2c_0"), sym("val")]
                ],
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
            vec![sym("block"), sym("a0"), None, vec![sym("ret"), sym("__wm2a_0")]],
            vec![sym("block"), sym("a1"), None, vec![sym("ret"), sym("__wm2r_0")]],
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
                        if (!(al_truthy(&(xa_be_wasm_diet_fn_calls_p(nth(5, fa), "rt_b_vec_len"))))) {
                            if (!(al_truthy(&(xa_be_wasm_diet_fn_calls_p(nth(0, fb), "rt_wasm_match_adt2"))))) {
                                if (!(al_truthy(&(xa_be_wasm_diet_fn_calls_p(nth(1, fb), "rt_wasm_chk_adt"))))) {
                                    if (xa_air_v_nblks(xa_air_fn_blocks(nth(2, fb))) == 3) {
                                        if (xa_air_v_nblks(xa_air_fn_blocks(nth(3, fb))) == 2) {
                                            if (xa_air_v_nblks(xa_air_fn_blocks(nth(3, fbd))) == 3) {
                                                if al_truthy(&(xa_be_wasm_diet_fn_calls_p(nth(4, fb), "rt_wasm_match_adt2"))) {
                                                    if (!(al_truthy(&(xa_be_wasm_diet_fn_calls_p(nth(5, fb), "rt_wasm_match_adt2"))))) {
                                                        xa_be_wasm_diet_fn_calls_p(nth(6, fb), "rt_wasm_match_adt2")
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

/// Verify a 0-param non-handler 1-inst compare-and-branch block `(= (c b1) (op (var lhs) (imm-i imm))) ; (br c ok err)`.
// local
fn xa_be_wasm_gd_adt_cmp_br_p(blk: Val, op: Val, lhs: Val, imm: Val, ok: Val, err: Val, uc: Val) -> Val {
    if (blk.is_none() ||
        pairp(xa_air_blk_params(blk)) ||
        al_truthy(&(xa_air_v_has_attr_p(xa_air_blk_attrs(blk), "handler"))) ||
        (!(xa_air_v_ninsts(xa_air_blk_insts(blk)) == 1))) {
        None
    } else {
        let i0 = xa_air_v_inst_at(xa_air_blk_insts(blk), 0);
        let c = xa_be_wasm_gd_dst(i0);
        let a0 = xa_air_inst_args(i0);
        let tm = xa_air_blk_term(blk);
        let ta = if ((!tm.is_none()) && (xa_air_term_op(tm).to_string() == "br")) {
            xa_air_term_args(tm)
        } else {
            None
        };
        if al_truthy(&(c)) {
            (
                (uc.get(c) == 1) &&
                (
                    (xa_air_inst_op(i0).to_string() == op) &&
                    (
                        (xa_list_len(a0) == 2) &&
                        (
                            al_eq(xa_air_v_op_tag(nth(0, a0)), sym("var")) &&
                            (
                                (xa_air_v_op_arg1(nth(0, a0)) == lhs) &&
                                (
                                    al_eq(xa_air_v_op_tag(nth(1, a0)), sym("imm-i")) &&
                                    (
                                        (xa_air_v_op_arg1(nth(1, a0)) == imm) &&
                                        (
                                            (xa_list_len(ta) == 3) &&
                                            (
                                                al_eq(xa_air_v_op_tag(nth(0, ta)), sym("var")) &&
                                                (
                                                    (xa_air_v_op_arg1(nth(0, ta)) == c) &&
                                                    (
                                                        (nth(1, nth(1, ta)) == ok) &&
                                                        (
                                                            (nth(2, nth(1, ta))).is_none() &&
                                                            ((nth(1, nth(2, ta)) == err) && (nth(2, nth(2, ta))).is_none())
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
        } else {
            None
        }
    }
}

/// Verify a 0-param non-handler 3-inst BigInt compare block (`call.rt rnm a0 a1; l.val.bits; l.ne 7; br ok err`).
// local
fn xa_be_wasm_gd_adt_rt_br_p(blk: Val, rnm: Val, a0: Val, a1: Val, ok: Val, err: Val, uc: Val) -> Val {
    if (blk.is_none() ||
        pairp(xa_air_blk_params(blk)) ||
        al_truthy(&(xa_air_v_has_attr_p(xa_air_blk_attrs(blk), "handler"))) ||
        (!(xa_air_v_ninsts(xa_air_blk_insts(blk)) == 3))) {
        None
    } else {
        let is = xa_air_blk_insts(blk);
        let i0 = xa_air_v_inst_at(is, 0);
        let i1 = xa_air_v_inst_at(is, 1);
        let i2 = xa_air_v_inst_at(is, 2);
        let r = xa_be_wasm_gd_dst(i0);
        let w = xa_be_wasm_gd_dst(i1);
        let c = xa_be_wasm_gd_dst(i2);
        let g0 = xa_air_inst_args(i0);
        let g1 = xa_air_inst_args(i1);
        let g2 = xa_air_inst_args(i2);
        let tm = xa_air_blk_term(blk);
        let ta = if ((!tm.is_none()) && (xa_air_term_op(tm).to_string() == "br")) {
            xa_air_term_args(tm)
        } else {
            None
        };
        if al_truthy(&(r)) {
            if al_truthy(&(w)) {
                if al_truthy(&(c)) {
                    (
                        (uc.get(r) == 1) &&
                        (
                            (uc.get(w) == 1) &&
                            (
                                (uc.get(c) == 1) &&
                                (
                                    (xa_air_inst_op(i0).to_string() == "call.rt") &&
                                    (
                                        (xa_list_len(g0) == 3) &&
                                        (
                                            al_eq(xa_air_v_op_tag(nth(0, g0)), sym("imm-sym")) &&
                                            (
                                                ((xa_air_v_op_arg1(nth(0, g0))).to_string() == rnm) &&
                                                (
                                                    al_eq(xa_air_v_op_tag(nth(1, g0)), sym("var")) &&
                                                    (
                                                        (xa_air_v_op_arg1(nth(1, g0)) == a0) &&
                                                        (
                                                            al_eq(xa_air_v_op_tag(nth(2, g0)), sym("var")) &&
                                                            (
                                                                (xa_air_v_op_arg1(nth(2, g0)) == a1) &&
                                                                (
                                                                    (xa_air_inst_op(i1).to_string() == "l.val.bits") &&
                                                                    (
                                                                        (xa_list_len(g1) == 1) &&
                                                                        (
                                                                            al_eq(xa_air_v_op_tag(head(g1)), sym("var")) &&
                                                                            (
                                                                                (xa_air_v_op_arg1(head(g1)) == r) &&
                                                                                (
                                                                                    (xa_air_inst_op(i2).to_string() == "l.ne") &&
                                                                                    (
                                                                                        (xa_list_len(g2) == 2) &&
                                                                                        (
                                                                                            al_eq(xa_air_v_op_tag(nth(0, g2)), sym("var")) &&
                                                                                            (
                                                                                                (xa_air_v_op_arg1(nth(0, g2)) == w) &&
                                                                                                (
                                                                                                    al_eq(xa_air_v_op_tag(nth(1, g2)), sym("imm-i")) &&
                                                                                                    (
                                                                                                        (xa_air_v_op_arg1(nth(1, g2)) == 7) &&
                                                                                                        (
                                                                                                            (xa_list_len(ta) == 3) &&
                                                                                                            (
                                                                                                                al_eq(xa_air_v_op_tag(nth(0, ta)), sym("var")) &&
                                                                                                                (
                                                                                                                    (xa_air_v_op_arg1(nth(0, ta)) == c) &&
                                                                                                                    (
                                                                                                                        (nth(1, nth(1, ta)) == ok) &&
                                                                                                                        (
                                                                                                                            (nth(2, nth(1, ta))).is_none() &&
                                                                                                                            ((nth(1, nth(2, ta)) == err) && (nth(2, nth(2, ta))).is_none())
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

/// Verify upper-bound tail `b14 -> {b15, blt} -> {ok, err}` of the ADT slow BigInt range check.
// local
fn xa_be_wasm_gd_adt_hi_ok_p(b14: Val, tv: Val, hi_w: Val, ok: Val, err: Val, bmap: Val, uc: Val) -> Val {
    if (b14.is_none() ||
        pairp(xa_air_blk_params(b14)) ||
        al_truthy(&(xa_air_v_has_attr_p(xa_air_blk_attrs(b14), "handler"))) ||
        (!(xa_air_v_ninsts(xa_air_blk_insts(b14)) == 4))) {
        None
    } else {
        let is = xa_air_blk_insts(b14);
        let n0 = xa_air_v_inst_at(is, 0);
        let n1 = xa_air_v_inst_at(is, 1);
        let n2 = xa_air_v_inst_at(is, 2);
        let n3 = xa_air_v_inst_at(is, 3);
        let v21 = xa_be_wasm_gd_dst(n0);
        let w14 = xa_be_wasm_gd_dst(n1);
        let t14 = xa_be_wasm_gd_dst(n2);
        let c14 = xa_be_wasm_gd_dst(n3);
        let a0 = xa_air_inst_args(n0);
        let a1 = xa_air_inst_args(n1);
        let a2 = xa_air_inst_args(n2);
        let a3 = xa_air_inst_args(n3);
        let tm = xa_air_blk_term(b14);
        let ta = if ((!tm.is_none()) && (xa_air_term_op(tm).to_string() == "br")) {
            xa_air_term_args(tm)
        } else {
            None
        };
        if al_truthy(&(v21)) {
            if al_truthy(&(w14)) {
                if al_truthy(&(t14)) {
                    if al_truthy(&(c14)) {
                        if (uc.get(v21) == 1) {
                            if (uc.get(w14) == 2) {
                                if (uc.get(t14) == 1) {
                                    if (uc.get(c14) == 1) {
                                        if (xa_air_inst_op(n0).to_string() == "h.const") {
                                            if (xa_list_len(a0) == 1) {
                                                if al_eq(xa_air_v_op_tag(head(a0)), sym("imm-i")) {
                                                    if (xa_air_v_op_arg1(head(a0)) == (hi_w >> 3)) {
                                                        if (xa_air_inst_op(n1).to_string() == "l.val.bits") {
                                                            if (xa_list_len(a1) == 1) {
                                                                if al_eq(xa_air_v_op_tag(head(a1)), sym("var")) {
                                                                    if (xa_air_v_op_arg1(head(a1)) == tv) {
                                                                        if (xa_air_inst_op(n2).to_string() == "l.and") {
                                                                            if (xa_list_len(a2) == 2) {
                                                                                if al_eq(xa_air_v_op_tag(nth(0, a2)), sym("var")) {
                                                                                    if (xa_air_v_op_arg1(nth(0, a2)) == w14) {
                                                                                        if al_eq(xa_air_v_op_tag(nth(1, a2)), sym("imm-i")) {
                                                                                            if (xa_air_v_op_arg1(nth(1, a2)) == 7) {
                                                                                                if (xa_air_inst_op(n3).to_string() == "l.eq") {
                                                                                                    if (xa_list_len(a3) == 2) {
                                                                                                        if al_eq(xa_air_v_op_tag(nth(0, a3)), sym("var")) {
                                                                                                            if (xa_air_v_op_arg1(nth(0, a3)) == t14) {
                                                                                                                if al_eq(xa_air_v_op_tag(nth(1, a3)), sym("imm-i")) {
                                                                                                                    if (xa_air_v_op_arg1(nth(1, a3)) == 0) {
                                                                                                                        if (xa_list_len(ta) == 3) {
                                                                                                                            if al_eq(xa_air_v_op_tag(nth(0, ta)), sym("var")) {
                                                                                                                                if (xa_air_v_op_arg1(nth(0, ta)) == c14) {
                                                                                                                                    if (nth(2, nth(1, ta))).is_none() {
                                                                                                                                        if (nth(2, nth(2, ta))).is_none() {
                                                                                                                                            if al_truthy(&(xa_be_wasm_gd_adt_cmp_br_p(bmap.get(nth(1, nth(1, ta))), "l.lt", w14, hi_w, ok, err, uc))) {
                                                                                                                                                xa_be_wasm_gd_adt_rt_br_p(bmap.get(nth(1, nth(2, ta))), "rt_b_lt", tv, v21, ok, err, uc)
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

/// Verify every block, operand, truth conversion, and use-count in the ADT slow BigInt range check
/// (`b_big -> b_j -> b_a13 -> {b12, bge} -> b14 -> {b15, blt}`) so tag-6 BigInts are provably rejected.
pub fn xa_be_wasm_gd_adt_slow_ok_p(b_big: Val, b_j: Val, bj_nm: Val, tv: Val, tb: Val, ta: Val, ct0: Val, lo_w: Val, hi_w: Val, ok: Val, err: Val, bmap: Val, uc: Val) -> Val {
    if (b_big.is_none() ||
        b_j.is_none() ||
        pairp(xa_air_blk_params(b_big)) ||
        al_truthy(&(xa_air_v_has_attr_p(xa_air_blk_attrs(b_big), "handler"))) ||
        al_truthy(&(xa_air_v_has_attr_p(xa_air_blk_attrs(b_j), "handler"))) ||
        (!(xa_air_v_ninsts(xa_air_blk_insts(b_big)) == 1)) ||
        (!(xa_list_len(xa_air_blk_params(b_j)) == 1)) ||
        (!(xa_air_v_ninsts(xa_air_blk_insts(b_j)) == 0))) {
        None
    } else {
        let j0 = xa_air_v_inst_at(xa_air_blk_insts(b_big), 0);
        let j0d = xa_be_wasm_gd_dst(j0);
        let ja0 = xa_air_inst_args(j0);
        let jp = head(head(xa_air_blk_params(b_j)));
        let tm1 = xa_air_blk_term(b_big);
        let tm2 = xa_air_blk_term(b_j);
        let t2a = if ((!tm2.is_none()) && (xa_air_term_op(tm2).to_string() == "br")) {
            xa_air_term_args(tm2)
        } else {
            None
        };
        let tm2_ok = (
            (uc.get(jp) == 1) &&
            (
                (xa_list_len(t2a) == 3) &&
                (
                    al_eq(xa_air_v_op_tag(nth(0, t2a)), sym("var")) &&
                    (
                        (xa_air_v_op_arg1(nth(0, t2a)) == jp) &&
                        (
                            (nth(2, nth(1, t2a))).is_none() &&
                            ((nth(1, nth(2, t2a)) == err) && (nth(2, nth(2, t2a))).is_none())
                        )
                    )
                )
            )
        );
        let a13_nm = (if al_truthy(&(tm2_ok)) { nth(1, nth(1, t2a)) } else { None });
        let tm1_op = (if tm1.is_none() { "" } else { xa_air_term_op(tm1).to_string() });
        let t1a = (if tm1.is_none() { None } else { xa_air_term_args(tm1) });
        let tm1_ok = if al_truthy(&(j0d)) {
            (
                (uc.get(j0d) == 1) &&
                (
                    (
                        (tm1_op == "jump") &&
                        (
                            (xa_list_len(t1a) == 1) &&
                            (
                                al_eq(head(head(t1a)), sym("blk-ref")) &&
                                (
                                    (nth(1, head(t1a)) == bj_nm) &&
                                    (
                                        (xa_list_len(nth(2, head(t1a))) == 1) &&
                                        (
                                            al_eq(xa_air_v_op_tag(head(nth(2, head(t1a)))), sym("var")) &&
                                            (xa_air_v_op_arg1(head(nth(2, head(t1a)))) == j0d)
                                        )
                                    )
                                )
                            )
                        )
                    ) ||
                    (
                        (tm1_op == "br") &&
                        (
                            (xa_list_len(t1a) == 3) &&
                            (
                                al_eq(xa_air_v_op_tag(nth(0, t1a)), sym("var")) &&
                                (
                                    (xa_air_v_op_arg1(nth(0, t1a)) == j0d) &&
                                    (
                                        (nth(1, nth(1, t1a)) == a13_nm) &&
                                        (
                                            (nth(2, nth(1, t1a))).is_none() &&
                                            ((nth(1, nth(2, t1a)) == err) && (nth(2, nth(2, t1a))).is_none())
                                        )
                                    )
                                )
                            )
                        )
                    )
                )
            )
        } else {
            None
        };
        let b_a13 = if (al_truthy(&(tm1_ok)) &&
                al_truthy(&(tm2_ok)) &&
                (xa_air_inst_op(j0).to_string() == "l.eq") &&
                (xa_list_len(ja0) == 2) &&
                al_eq(xa_air_v_op_tag(nth(0, ja0)), sym("var")) &&
                (xa_air_v_op_arg1(nth(0, ja0)) == ta) &&
                al_eq(xa_air_v_op_tag(nth(1, ja0)), sym("imm-i")) &&
                (xa_air_v_op_arg1(nth(1, ja0)) == 6)) {
            bmap.get(a13_nm)
        } else {
            None
        };
        if ((!b_a13.is_none()) &&
            xa_air_blk_params(b_a13).is_none() &&
            (!(al_truthy(&(xa_air_v_has_attr_p(xa_air_blk_attrs(b_a13), "handler"))))) &&
            (xa_air_v_ninsts(xa_air_blk_insts(b_a13)) == 1)) {
            let k0 = xa_air_v_inst_at(xa_air_blk_insts(b_a13), 0);
            let v19 = xa_be_wasm_gd_dst(k0);
            let ka0 = xa_air_inst_args(k0);
            let tm3 = xa_air_blk_term(b_a13);
            let t3a = if ((!tm3.is_none()) && (xa_air_term_op(tm3).to_string() == "br")) {
                xa_air_term_args(tm3)
            } else {
                None
            };
            if (al_truthy(&(v19)) &&
                (uc.get(v19) == 1) &&
                (xa_air_inst_op(k0).to_string() == "h.const") &&
                (xa_list_len(ka0) == 1) &&
                al_eq(xa_air_v_op_tag(head(ka0)), sym("imm-i")) &&
                (xa_air_v_op_arg1(head(ka0)) == (lo_w >> 3)) &&
                (xa_list_len(t3a) == 3) &&
                al_eq(xa_air_v_op_tag(nth(0, t3a)), sym("var")) &&
                (xa_air_v_op_arg1(nth(0, t3a)) == ct0) &&
                (nth(2, nth(1, t3a))).is_none() &&
                (nth(2, nth(2, t3a))).is_none()) {
                let b12 = bmap.get(nth(1, nth(1, t3a)));
                let bge = bmap.get(nth(1, nth(2, t3a)));
                let t12 = if ((!b12.is_none()) &&
                        (!xa_air_blk_term(b12).is_none()) &&
                        (xa_air_term_op(xa_air_blk_term(b12)).to_string() == "br")) {
                    xa_air_term_args(xa_air_blk_term(b12))
                } else {
                    None
                };
                let b14_nm = (if (xa_list_len(t12) == 3) { nth(1, nth(1, t12)) } else { None });
                if (!b14_nm.is_none()) {
                    if al_truthy(&(xa_be_wasm_gd_adt_cmp_br_p(b12, "l.ge", tb, lo_w, b14_nm, err, uc))) {
                        if al_truthy(&(xa_be_wasm_gd_adt_rt_br_p(bge, "rt_b_ge", tv, v19, b14_nm, err, uc))) {
                            xa_be_wasm_gd_adt_hi_ok_p(bmap.get(b14_nm), tv, hi_w, ok, err, bmap, uc)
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

/// Increment incoming edge counts in `m` for every `(blk-ref tgt ...)` operand in terminator args `ops`.
// local
fn xa_be_wasm_gd_pred_ops(ops: Val, m: Val) -> Val {
    if ops.is_none() {
        m
    } else {
        let x = head(ops);
        if (pairp(x) && al_eq(head(x), sym("blk-ref"))) {
            let tn = nth(1, x);
            let c = m.get(tn);
            xa_be_wasm_gd_pred_ops(tail(ops), map_put(m, tn, (if c.is_none() { 1 } else { al_wrap((c + 1)) })))
        } else if (pairp(x) &&
            al_eq(head(x), sym("sw-arm")) &&
            pairp(nth(2, x)) &&
            al_eq(head(nth(2, x)), sym("blk-ref"))) {
            let tn = nth(1, nth(2, x));
            let c = m.get(tn);
            xa_be_wasm_gd_pred_ops(tail(ops), map_put(m, tn, (if c.is_none() { 1 } else { al_wrap((c + 1)) })))
        } else {
            xa_be_wasm_gd_pred_ops(tail(ops), m)
        }
    }
}

/// Count incoming terminator edge references for every block across `blks[bi..nb-1]`.
pub fn xa_be_wasm_gd_pred_counts(blks: Val, bi: Val, nb: Val, m: Val) -> Val {
    if (bi >= nb) {
        m
    } else {
        let tm = xa_air_blk_term(xa_air_v_blk_at(blks, bi));
        xa_be_wasm_gd_pred_counts(blks, al_wrap((bi + 1)), nb, (if tm.is_none() { m } else { xa_be_wasm_gd_pred_ops(xa_air_term_args(tm), m) }))
    }
}

/// Match a 0-param 1-inst non-handler jump block `(= (r val) (l.load (type val) v (i off))) ; (jump j r)` with `uc[r]==1`.
pub fn xa_be_wasm_dm_load_jump(blk: Val, uc: Val) -> Val {
    if (blk.is_none() ||
        pairp(xa_air_blk_params(blk)) ||
        al_truthy(&(xa_air_v_has_attr_p(xa_air_blk_attrs(blk), "handler"))) ||
        (!(xa_air_v_ninsts(xa_air_blk_insts(blk)) == 1))) {
        None
    } else {
        let i0 = xa_air_v_inst_at(xa_air_blk_insts(blk), 0);
        let dn = xa_be_wasm_gd_dst(i0);
        let a0 = xa_air_inst_args(i0);
        let tm = xa_air_blk_term(blk);
        let ta = if ((!tm.is_none()) && (xa_air_term_op(tm).to_string() == "jump")) {
            xa_air_term_args(tm)
        } else {
            None
        };
        if (al_truthy(&(dn)) &&
            (uc.get(dn) == 1) &&
            (xa_air_inst_op(i0).to_string() == "l.load") &&
            (xa_list_len(a0) == 3) &&
            (xa_air_v_op_arg1(nth(0, a0)) == "val") &&
            al_eq(xa_air_v_op_tag(nth(1, a0)), sym("var")) &&
            al_eq(xa_air_v_op_tag(nth(2, a0)), sym("imm-i")) &&
            (xa_list_len(ta) == 1) &&
            al_eq(head(head(ta)), sym("blk-ref")) &&
            (xa_list_len(nth(2, head(ta))) == 1) &&
            al_eq(xa_air_v_op_tag(head(nth(2, head(ta)))), sym("var")) &&
            (xa_air_v_op_arg1(head(nth(2, head(ta)))) == dn)) {
            vec![xa_air_v_op_arg1(nth(1, a0)), xa_air_v_op_arg1(nth(2, a0)), nth(1, head(ta))]
        } else {
            None
        }
    }
}

/// Match a 0-param 1-inst non-handler jump block `(= (r val) (call.rt (sym rnm) args...)) ; (jump j r [(i 0)])` with `uc[r]==1`.
pub fn xa_be_wasm_dm_rt_jump(blk: Val, uc: Val) -> Val {
    if (blk.is_none() ||
        pairp(xa_air_blk_params(blk)) ||
        al_truthy(&(xa_air_v_has_attr_p(xa_air_blk_attrs(blk), "handler"))) ||
        (!(xa_air_v_ninsts(xa_air_blk_insts(blk)) == 1))) {
        None
    } else {
        let i0 = xa_air_v_inst_at(xa_air_blk_insts(blk), 0);
        let dn = xa_be_wasm_gd_dst(i0);
        let a0 = xa_air_inst_args(i0);
        let tm = xa_air_blk_term(blk);
        let ta = if ((!tm.is_none()) && (xa_air_term_op(tm).to_string() == "jump")) {
            xa_air_term_args(tm)
        } else {
            None
        };
        let ja = if ((xa_list_len(ta) == 1) && al_eq(head(head(ta)), sym("blk-ref"))) {
            nth(2, head(ta))
        } else {
            None
        };
        let ex = (if pairp(ja) { tail(ja) } else { None });
        if (al_truthy(&(dn)) &&
            (uc.get(dn) == 1) &&
            (xa_air_inst_op(i0).to_string() == "call.rt") &&
            pairp(a0) &&
            al_eq(xa_air_v_op_tag(head(a0)), sym("imm-sym")) &&
            pairp(ja) &&
            al_eq(xa_air_v_op_tag(head(ja)), sym("var")) &&
            (xa_air_v_op_arg1(head(ja)) == dn) &&
            (ex.is_none() ||
                (tail(ex).is_none() &&
                    al_eq(xa_air_v_op_tag(head(ex)), sym("imm-i")) &&
                    (xa_air_v_op_arg1(head(ex)) == 0)))) {
            vec![xa_air_v_op_arg1(head(a0)).to_string(), tail(a0), nth(1, head(ta)), ex]
        } else {
            None
        }
    }
}

/// Match a 0-param non-handler 1-inst `l.eq` branch block `(= (c b1) (l.eq (var lhs) (imm-i imm))) ; (br c t f)` with `uc[c]==1`.
// local
fn xa_be_wasm_dm_eq_br(blk: Val, lhs: Val, imm: Val, uc: Val) -> Val {
    if (blk.is_none() ||
        pairp(xa_air_blk_params(blk)) ||
        al_truthy(&(xa_air_v_has_attr_p(xa_air_blk_attrs(blk), "handler"))) ||
        (!(xa_air_v_ninsts(xa_air_blk_insts(blk)) == 1))) {
        None
    } else {
        let i0 = xa_air_v_inst_at(xa_air_blk_insts(blk), 0);
        let c = xa_be_wasm_gd_dst(i0);
        let a0 = xa_air_inst_args(i0);
        let tm = xa_air_blk_term(blk);
        let ta = if ((!tm.is_none()) && (xa_air_term_op(tm).to_string() == "br")) {
            xa_air_term_args(tm)
        } else {
            None
        };
        if (al_truthy(&(c)) &&
            (uc.get(c) == 1) &&
            (xa_air_inst_op(i0).to_string() == "l.eq") &&
            (xa_list_len(a0) == 2) &&
            al_eq(xa_air_v_op_tag(nth(0, a0)), sym("var")) &&
            (xa_air_v_op_arg1(nth(0, a0)) == lhs) &&
            al_eq(xa_air_v_op_tag(nth(1, a0)), sym("imm-i")) &&
            (imm.is_none() || (xa_air_v_op_arg1(nth(1, a0)) == imm)) &&
            (xa_list_len(ta) == 3) &&
            al_eq(xa_air_v_op_tag(nth(0, ta)), sym("var")) &&
            (xa_air_v_op_arg1(nth(0, ta)) == c) &&
            (nth(2, nth(1, ta))).is_none() &&
            (nth(2, nth(2, ta))).is_none()) {
            vec![xa_air_v_op_arg1(nth(1, a0)), nth(1, nth(1, ta)), nth(1, nth(2, ta))]
        } else {
            None
        }
    }
}

/// Match a 2-arm 1-field ADT dispatch starting at `b` with zero escaping defs and single-predecessor `bt`.
/// Returns `(list v-op vlen-op t0-imm t1-imm ma-str mf-str arm0 arm1)` or nil.
// local
fn xa_be_wasm_gd_match2_check(is: Val, ni: Val, ta: Val, entry: Val, bmap: Val, uc: Val, in_cnt: Val) -> Val {
    if ((ni < 2) ||
        (!(xa_list_len(ta) == 3)) ||
        (!(al_eq(xa_air_v_op_tag(nth(0, ta)), sym("var")))) ||
        (!(nth(2, nth(1, ta))).is_none()) ||
        (!(nth(2, nth(2, ta))).is_none())) {
        None
    } else {
        let i0 = xa_air_v_inst_at(is, al_wrap((ni - 2)));
        let i1 = xa_air_v_inst_at(is, al_wrap((ni - 1)));
        let lb = xa_be_wasm_gd_dst(i0);
        let c0 = xa_be_wasm_gd_dst(i1);
        let a0 = xa_air_inst_args(i0);
        let a1 = xa_air_inst_args(i1);
        let rt0_nm = nth(1, nth(1, ta));
        let err_nm = nth(1, nth(2, ta));
        let rt0 = xa_be_wasm_dm_rt_jump(bmap.get(rt0_nm), uc);
        let mf = xa_be_wasm_gd_err_str(bmap.get(err_nm));
        let bt_nm = (if rt0.is_none() { None } else { nth(2, rt0) });
        let bt = if (al_truthy(&(lb)) &&
                al_truthy(&(c0)) &&
                al_truthy(&(rt0)) &&
                al_truthy(&(mf)) &&
                (uc.get(lb) == 3) &&
                (uc.get(c0) == 1) &&
                (xa_air_inst_op(i0).to_string() == "l.val.bits") &&
                (xa_list_len(a0) == 1) &&
                al_eq(xa_air_v_op_tag(head(a0)), sym("var")) &&
                (xa_air_inst_op(i1).to_string() == "l.ge") &&
                (xa_list_len(a1) == 2) &&
                al_eq(xa_air_v_op_tag(nth(0, a1)), sym("var")) &&
                (xa_air_v_op_arg1(nth(0, a1)) == lb) &&
                al_eq(xa_air_v_op_tag(nth(1, a1)), sym("imm-i")) &&
                (xa_air_v_op_arg1(nth(1, a1)) == 8) &&
                (xa_air_v_op_arg1(nth(0, ta)) == c0) &&
                (nth(0, rt0) == "rt_wasm_vref0") &&
                (xa_list_len(nth(1, rt0)) == 1) &&
                al_eq(xa_air_v_op_tag(head(nth(1, rt0))), sym("var")) &&
                (nth(3, rt0)).is_none() &&
                (!(rt0_nm == entry)) &&
                (in_cnt.get(rt0_nm) == 1) &&
                (!(bt_nm == entry)) &&
                (in_cnt.get(bt_nm) == 1)) {
            bmap.get(bt_nm)
        } else {
            None
        };
        if ((!bt.is_none()) &&
            (!(al_truthy(&(xa_air_v_has_attr_p(xa_air_blk_attrs(bt), "handler"))))) &&
            (xa_list_len(xa_air_blk_params(bt)) == 1) &&
            (xa_air_v_ninsts(xa_air_blk_insts(bt)) == 2) &&
            (!xa_air_blk_term(bt).is_none()) &&
            (xa_air_term_op(xa_air_blk_term(bt)).to_string() == "br")) {
            let tp = head(head(xa_air_blk_params(bt)));
            let tis = xa_air_blk_insts(bt);
            let tta = xa_air_term_args(xa_air_blk_term(bt));
            let t0 = xa_air_v_inst_at(tis, 0);
            let t1 = xa_air_v_inst_at(tis, 1);
            let eb = xa_be_wasm_gd_dst(t0);
            let ce0 = xa_be_wasm_gd_dst(t1);
            let ta0 = xa_air_inst_args(t0);
            let ta1 = xa_air_inst_args(t1);
            let bt_ok = if al_truthy(&(eb)) {
                if al_truthy(&(ce0)) {
                    (
                        (uc.get(tp) == 1) &&
                        (
                            (uc.get(eb) == 2) &&
                            (
                                (uc.get(ce0) == 1) &&
                                (
                                    (xa_air_inst_op(t0).to_string() == "l.val.bits") &&
                                    (
                                        (xa_list_len(ta0) == 1) &&
                                        (
                                            al_eq(xa_air_v_op_tag(head(ta0)), sym("var")) &&
                                            (
                                                (xa_air_v_op_arg1(head(ta0)) == tp) &&
                                                (
                                                    (xa_air_inst_op(t1).to_string() == "l.eq") &&
                                                    (
                                                        (xa_list_len(ta1) == 2) &&
                                                        (
                                                            al_eq(xa_air_v_op_tag(nth(0, ta1)), sym("var")) &&
                                                            (
                                                                (xa_air_v_op_arg1(nth(0, ta1)) == eb) &&
                                                                (
                                                                    al_eq(xa_air_v_op_tag(nth(1, ta1)), sym("imm-i")) &&
                                                                    (
                                                                        (xa_list_len(tta) == 3) &&
                                                                        (
                                                                            al_eq(xa_air_v_op_tag(nth(0, tta)), sym("var")) &&
                                                                            (
                                                                                (xa_air_v_op_arg1(nth(0, tta)) == ce0) &&
                                                                                ((nth(2, nth(1, tta))).is_none() && (nth(2, nth(2, tta))).is_none())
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
                } else {
                    None
                }
            } else {
                None
            };
            let ch0_nm = (if al_truthy(&(bt_ok)) { nth(1, nth(1, tta)) } else { None });
            let cx1_nm = (if al_truthy(&(bt_ok)) { nth(1, nth(2, tta)) } else { None });
            let m_ch0 = if (al_truthy(&(bt_ok)) && (!(ch0_nm == entry)) && (in_cnt.get(ch0_nm) == 1)) {
                xa_be_wasm_dm_eq_br(bmap.get(ch0_nm), lb, 16, uc)
            } else {
                None
            };
            let m_cx1 = if ((!m_ch0.is_none()) && (!(cx1_nm == entry)) && (in_cnt.get(cx1_nm) == 1)) {
                xa_be_wasm_dm_eq_br(bmap.get(cx1_nm), eb, None, uc)
            } else {
                None
            };
            let ch1_nm = (if ((!m_cx1.is_none()) && (nth(2, m_cx1) == err_nm)) { nth(1, m_cx1) } else { None });
            let m_ch1 = if ((!ch1_nm.is_none()) && (!(ch1_nm == entry)) && (in_cnt.get(ch1_nm) == 1)) {
                xa_be_wasm_dm_eq_br(bmap.get(ch1_nm), lb, 16, uc)
            } else {
                None
            };
            let ma0 = (if m_ch0.is_none() { None } else { xa_be_wasm_gd_err_str(bmap.get(nth(2, m_ch0))) });
            let ma1 = (if m_ch1.is_none() { None } else { xa_be_wasm_gd_err_str(bmap.get(nth(2, m_ch1))) });
            if (al_truthy(&(ma0)) && (ma1 == ma0)) {
                let arm0 = nth(1, m_ch0);
                let arm1 = nth(1, m_ch1);
                if ((arm0 == rt0_nm) ||
                    (arm0 == bt_nm) ||
                    (arm0 == ch0_nm) ||
                    (arm0 == cx1_nm) ||
                    (arm0 == ch1_nm) ||
                    (arm1 == rt0_nm) ||
                    (arm1 == bt_nm) ||
                    (arm1 == ch0_nm) ||
                    (arm1 == cx1_nm) ||
                    (arm1 == ch1_nm)) {
                    None
                } else {
                    vec![head(nth(1, rt0)), head(a0), xa_air_v_op_arg1(nth(1, ta1)), nth(0, m_cx1), ma0, mf, arm0, arm1]
                }
            } else {
                None
            }
        } else {
            None
        }
    }
}

/// Collapse 2-arm 1-field ADT `match` (`l.val.bits vlen; l.ge 8 -> rt_wasm_vref0 -> ==t0/==16 | ==t1/==16`)
/// into one `rt_wasm_match_adt2` call across `blks[bi..nb-1]`.
pub fn xa_be_wasm_gd_match2_blks(blks: Val, bi: Val, nb: Val, entry: Val, bmap: Val, uc: Val, in_cnt: Val, vt: Val, nid: Val, acc: Val) -> Val {
    if (bi >= nb) {
        vec![xa_air_list_to_vec(reverse(acc)), vt, nid]
    } else {
        let b = xa_air_v_blk_at(blks, bi);
        let is = xa_air_blk_insts(b);
        let ni = xa_air_v_ninsts(is);
        let tm = xa_air_blk_term(b);
        let ta = if ((!tm.is_none()) && (xa_air_term_op(tm).to_string() == "br")) {
            xa_air_term_args(tm)
        } else {
            None
        };
        let m2 = if ta.is_none() {
            None
        } else {
            xa_be_wasm_gd_match2_check(is, ni, ta, entry, bmap, uc, in_cnt)
        };
        if m2.is_none() {
            xa_be_wasm_gd_match2_blks(blks, al_wrap((bi + 1)), nb, entry, bmap, uc, in_cnt, vt, nid, cons(b, acc))
        } else {
            let tsrc = xa_air_term_src(tm);
            let vma = head(xa_be_wasm_gd_fresh("__wm2a_", vt, uc, nid));
            let vmf = head(xa_be_wasm_gd_fresh("__wm2f_", vt, uc, nid));
            let vr = head(xa_be_wasm_gd_fresh("__wm2r_", vt, uc, nid));
            let vc = head(xa_be_wasm_gd_fresh("__wm2c_", vt, uc, nid));
            let p0 = xa_be_wasm_gd_prefix_rev(is, 0, al_wrap((ni - 2)), None);
            let p1 = cons(
                xa_air_mk_inst(
                    vec![vec![vc, "b1"]],
                    "l.ne",
                    vec![vec![sym("var"), vr], vec![sym("imm-i"), 0]],
                    None,
                    tsrc,
                    None
                ),
                cons(
                    xa_air_mk_inst(
                        vec![vec![vr, "i64"]],
                        "call.rt",
                        vec![
                            vec![sym("imm-sym"), "rt_wasm_match_adt2"],
                            nth(0, m2),
                            nth(1, m2),
                            vec![sym("imm-i"), nth(2, m2)],
                            vec![sym("imm-i"), nth(3, m2)],
                            vec![sym("var"), vma],
                            vec![sym("var"), vmf]
                        ],
                        None,
                        tsrc,
                        None
                    ),
                    cons(
                        xa_air_mk_inst(
                            vec![vec![vmf, "val"]],
                            "h.const",
                            vec![vec![sym("imm-data"), nth(5, m2)]],
                            None,
                            tsrc,
                            None
                        ),
                        cons(
                            xa_air_mk_inst(
                                vec![vec![vma, "val"]],
                                "h.const",
                                vec![vec![sym("imm-data"), nth(4, m2)]],
                                None,
                                tsrc,
                                None
                            ),
                            p0
                        )
                    )
                )
            );
            let vt1 = map_put(map_put(map_put(map_put(vt, vma, vec![vma, "val", None]), vmf, vec![vmf, "val", None]), vr, vec![vr, "i64", None]), vc, vec![vc, "b1", None]);
            xa_be_wasm_gd_match2_blks(blks, al_wrap((bi + 1)), nb, entry, bmap, uc, in_cnt, vt1, al_wrap((nid + 1)), cons(
                xa_air_mk_blk(
                    xa_air_blk_id(b),
                    xa_air_blk_name(b),
                    xa_air_blk_params(b),
                    xa_air_list_to_vec(reverse(p1)),
                    xa_air_mk_term(
                        "br",
                        vec![
                            vec![sym("var"), vc],
                            vec![sym("blk-ref"), nth(6, m2), None],
                            vec![sym("blk-ref"), nth(7, m2), None]
                        ],
                        tsrc,
                        None
                    ),
                    xa_air_blk_attrs(b)
                ),
                acc
            ))
        }
    }
}

/// Scan `insts[i..n-1]` collecting `h.const (i k)` (`icm`), `l.load -5` (`hdrm`), `l.and 248` (`subm`),
/// `l.eq 104` (`s104m`), `l.val.bits` (`vbitsm`), `l.sar 3` of `val.bits` (`usarm`), and `l.fix.word` (`fixm`).
// local
fn xa_be_wasm_dm_scan_insts(insts: Val, i: Val, n: Val, icm: Val, hdrm: Val, subm: Val, s104m: Val, vbitsm: Val, usarm: Val, fixm: Val) -> Val {
    if (i >= n) {
        vec![icm, hdrm, subm, s104m, vbitsm, usarm, fixm]
    } else {
        let ins = xa_air_v_inst_at(insts, i);
        let op = xa_air_inst_op(ins).to_string();
        let dn = xa_be_wasm_gd_dst(ins);
        let a = xa_air_inst_args(ins);
        let icm1 = if (al_truthy(&(dn)) &&
                (op == "h.const") &&
                (xa_list_len(a) == 1) &&
                al_eq(xa_air_v_op_tag(head(a)), sym("imm-i")) &&
                numberp(xa_air_v_op_arg1(head(a)))) {
            map_put(icm, dn, xa_air_v_op_arg1(head(a)))
        } else {
            icm
        };
        let hdrm1 = if (al_truthy(&(dn)) &&
                (op == "l.load") &&
                (xa_list_len(a) == 3) &&
                (xa_air_v_op_arg1(nth(0, a)) == "i64") &&
                al_eq(xa_air_v_op_tag(nth(1, a)), sym("var")) &&
                al_eq(xa_air_v_op_tag(nth(2, a)), sym("imm-i")) &&
                (xa_air_v_op_arg1(nth(2, a)) == -5)) {
            map_put(hdrm, dn, xa_air_v_op_arg1(nth(1, a)))
        } else {
            hdrm
        };
        let subm1 = if (al_truthy(&(dn)) &&
                (op == "l.and") &&
                (xa_list_len(a) == 2) &&
                al_eq(xa_air_v_op_tag(nth(0, a)), sym("var")) &&
                al_eq(xa_air_v_op_tag(nth(1, a)), sym("imm-i")) &&
                (xa_air_v_op_arg1(nth(1, a)) == 248)) {
            {
                let v = hdrm1.get(xa_air_v_op_arg1(nth(0, a)));
                if v.is_none() {
                    subm
                } else {
                    map_put(subm, dn, v)
                }
            }
        } else {
            subm
        };
        let s104m1 = if (al_truthy(&(dn)) &&
                (op == "l.eq") &&
                (xa_list_len(a) == 2) &&
                al_eq(xa_air_v_op_tag(nth(0, a)), sym("var")) &&
                al_eq(xa_air_v_op_tag(nth(1, a)), sym("imm-i")) &&
                (xa_air_v_op_arg1(nth(1, a)) == 104)) {
            {
                let v = subm1.get(xa_air_v_op_arg1(nth(0, a)));
                if v.is_none() {
                    s104m
                } else {
                    map_put(s104m, dn, v)
                }
            }
        } else {
            s104m
        };
        let vbitsm1 = if (al_truthy(&(dn)) &&
                (op == "l.val.bits") &&
                (xa_list_len(a) == 1) &&
                al_eq(xa_air_v_op_tag(head(a)), sym("var"))) {
            map_put(vbitsm, dn, xa_air_v_op_arg1(head(a)))
        } else {
            vbitsm
        };
        let usarm1 = if (al_truthy(&(dn)) &&
                (op == "l.sar") &&
                (xa_list_len(a) == 2) &&
                al_eq(xa_air_v_op_tag(nth(0, a)), sym("var")) &&
                al_eq(xa_air_v_op_tag(nth(1, a)), sym("imm-i")) &&
                (xa_air_v_op_arg1(nth(1, a)) == 3)) {
            {
                let v = vbitsm1.get(xa_air_v_op_arg1(nth(0, a)));
                if v.is_none() {
                    usarm
                } else {
                    map_put(usarm, dn, v)
                }
            }
        } else {
            usarm
        };
        let fixm1 = if (al_truthy(&(dn)) &&
                (op == "l.fix.word") &&
                (xa_list_len(a) == 1) &&
                al_eq(xa_air_v_op_tag(head(a)), sym("var"))) {
            map_put(fixm, dn, xa_air_v_op_arg1(head(a)))
        } else {
            fixm
        };
        xa_be_wasm_dm_scan_insts(insts, al_wrap((i + 1)), n, icm1, hdrm1, subm1, s104m1, vbitsm1, usarm1, fixm1)
    }
}

/// Collect `(list icm hdrm subm s104m vbitsm usarm fixm)` across blocks `blks[bi..nb-1]`.
// local
fn xa_be_wasm_dm_scan_blks(blks: Val, bi: Val, nb: Val, icm: Val, hdrm: Val, subm: Val, s104m: Val, vbitsm: Val, usarm: Val, fixm: Val) -> Val {
    if (bi >= nb) {
        vec![icm, hdrm, subm, s104m, vbitsm, usarm, fixm]
    } else {
        let is = xa_air_blk_insts(xa_air_v_blk_at(blks, bi));
        let r = xa_be_wasm_dm_scan_insts(is, 0, xa_air_v_ninsts(is), icm, hdrm, subm, s104m, vbitsm, usarm, fixm);
        xa_be_wasm_dm_scan_blks(blks, al_wrap((bi + 1)), nb, nth(0, r), nth(1, r), nth(2, r), nth(3, r), nth(4, r), nth(5, r), nth(6, r))
    }
}

/// Match `b_104` / `b_raw` blocks of a `vec-len` diamond for `v` -> `j` with exact 1-arg joins and no escaping defs.
// local
fn xa_be_wasm_dm_veclen_arms_p(b104: Val, braw: Val, v: Val, hv: Val, j: Val, uc: Val) -> Val {
    if (b104.is_none() ||
        braw.is_none() ||
        pairp(xa_air_blk_params(b104)) ||
        pairp(xa_air_blk_params(braw)) ||
        al_truthy(&(xa_air_v_has_attr_p(xa_air_blk_attrs(b104), "handler"))) ||
        al_truthy(&(xa_air_v_has_attr_p(xa_air_blk_attrs(braw), "handler"))) ||
        (!(xa_air_v_ninsts(xa_air_blk_insts(b104)) == 3)) ||
        (!(xa_air_v_ninsts(xa_air_blk_insts(braw)) == 3))) {
        None
    } else {
        let is1 = xa_air_blk_insts(b104);
        let tm1 = xa_air_blk_term(b104);
        let is2 = xa_air_blk_insts(braw);
        let tm2 = xa_air_blk_term(braw);
        let p0 = xa_air_v_inst_at(is1, 0);
        let p1 = xa_air_v_inst_at(is1, 1);
        let p2 = xa_air_v_inst_at(is1, 2);
        let q0 = xa_air_v_inst_at(is2, 0);
        let q1 = xa_air_v_inst_at(is2, 1);
        let q2 = xa_air_v_inst_at(is2, 2);
        let d0 = xa_be_wasm_gd_dst(p0);
        let d1 = xa_be_wasm_gd_dst(p1);
        let d2 = xa_be_wasm_gd_dst(p2);
        let e0 = xa_be_wasm_gd_dst(q0);
        let e1 = xa_be_wasm_gd_dst(q1);
        let e2 = xa_be_wasm_gd_dst(q2);
        let t1a = if ((!tm1.is_none()) && (xa_air_term_op(tm1).to_string() == "jump")) {
            xa_air_term_args(tm1)
        } else {
            None
        };
        let t2a = if ((!tm2.is_none()) && (xa_air_term_op(tm2).to_string() == "jump")) {
            xa_air_term_args(tm2)
        } else {
            None
        };
        if al_truthy(&(d0)) {
            if al_truthy(&(d1)) {
                if al_truthy(&(d2)) {
                    if al_truthy(&(e0)) {
                        if al_truthy(&(e1)) {
                            if al_truthy(&(e2)) {
                                (
                                    (uc.get(d0) == 1) &&
                                    (
                                        (uc.get(d1) == 1) &&
                                        (
                                            (uc.get(d2) == 1) &&
                                            (
                                                (uc.get(e0) == 1) &&
                                                (
                                                    (uc.get(e1) == 1) &&
                                                    (
                                                        (uc.get(e2) == 1) &&
                                                        (
                                                            (xa_air_inst_op(p0).to_string() == "l.load") &&
                                                            (
                                                                (xa_list_len(xa_air_inst_args(p0)) == 3) &&
                                                                (
                                                                    (xa_air_v_op_arg1(nth(0, xa_air_inst_args(p0))) == "i64") &&
                                                                    (
                                                                        al_eq(xa_air_v_op_tag(nth(1, xa_air_inst_args(p0))), sym("var")) &&
                                                                        (
                                                                            (xa_air_v_op_arg1(nth(1, xa_air_inst_args(p0))) == v) &&
                                                                            (
                                                                                al_eq(xa_air_v_op_tag(nth(2, xa_air_inst_args(p0))), sym("imm-i")) &&
                                                                                (
                                                                                    (xa_air_v_op_arg1(nth(2, xa_air_inst_args(p0))) == 3) &&
                                                                                    (
                                                                                        (xa_air_inst_op(p1).to_string() == "l.shl") &&
                                                                                        (
                                                                                            (xa_list_len(xa_air_inst_args(p1)) == 2) &&
                                                                                            (
                                                                                                al_eq(xa_air_v_op_tag(nth(0, xa_air_inst_args(p1))), sym("var")) &&
                                                                                                (
                                                                                                    (xa_air_v_op_arg1(nth(0, xa_air_inst_args(p1))) == d0) &&
                                                                                                    (
                                                                                                        al_eq(xa_air_v_op_tag(nth(1, xa_air_inst_args(p1))), sym("imm-i")) &&
                                                                                                        (
                                                                                                            (xa_air_v_op_arg1(nth(1, xa_air_inst_args(p1))) == 3) &&
                                                                                                            (
                                                                                                                (xa_air_inst_op(p2).to_string() == "l.fix.word") &&
                                                                                                                (
                                                                                                                    (xa_list_len(xa_air_inst_args(p2)) == 1) &&
                                                                                                                    (
                                                                                                                        al_eq(xa_air_v_op_tag(head(xa_air_inst_args(p2))), sym("var")) &&
                                                                                                                        (
                                                                                                                            (xa_air_v_op_arg1(head(xa_air_inst_args(p2))) == d1) &&
                                                                                                                            (
                                                                                                                                (xa_list_len(t1a) == 1) &&
                                                                                                                                (
                                                                                                                                    al_eq(head(head(t1a)), sym("blk-ref")) &&
                                                                                                                                    (
                                                                                                                                        (nth(1, head(t1a)) == j) &&
                                                                                                                                        (
                                                                                                                                            (xa_list_len(nth(2, head(t1a))) == 1) &&
                                                                                                                                            (
                                                                                                                                                al_eq(xa_air_v_op_tag(head(nth(2, head(t1a)))), sym("var")) &&
                                                                                                                                                (
                                                                                                                                                    (xa_air_v_op_arg1(head(nth(2, head(t1a)))) == d2) &&
                                                                                                                                                    (
                                                                                                                                                        (xa_air_inst_op(q0).to_string() == "l.shr") &&
                                                                                                                                                        (
                                                                                                                                                            (xa_list_len(xa_air_inst_args(q0)) == 2) &&
                                                                                                                                                            (
                                                                                                                                                                al_eq(xa_air_v_op_tag(nth(0, xa_air_inst_args(q0))), sym("var")) &&
                                                                                                                                                                (
                                                                                                                                                                    (xa_air_v_op_arg1(nth(0, xa_air_inst_args(q0))) == hv) &&
                                                                                                                                                                    (
                                                                                                                                                                        al_eq(xa_air_v_op_tag(nth(1, xa_air_inst_args(q0))), sym("imm-i")) &&
                                                                                                                                                                        (
                                                                                                                                                                            (xa_air_v_op_arg1(nth(1, xa_air_inst_args(q0))) == 8) &&
                                                                                                                                                                            (
                                                                                                                                                                                (xa_air_inst_op(q1).to_string() == "l.sub") &&
                                                                                                                                                                                (
                                                                                                                                                                                    (xa_list_len(xa_air_inst_args(q1)) == 2) &&
                                                                                                                                                                                    (
                                                                                                                                                                                        al_eq(xa_air_v_op_tag(nth(0, xa_air_inst_args(q1))), sym("var")) &&
                                                                                                                                                                                        (
                                                                                                                                                                                            (xa_air_v_op_arg1(nth(0, xa_air_inst_args(q1))) == e0) &&
                                                                                                                                                                                            (
                                                                                                                                                                                                al_eq(xa_air_v_op_tag(nth(1, xa_air_inst_args(q1))), sym("imm-i")) &&
                                                                                                                                                                                                (
                                                                                                                                                                                                    (xa_air_v_op_arg1(nth(1, xa_air_inst_args(q1))) == 8) &&
                                                                                                                                                                                                    (
                                                                                                                                                                                                        (xa_air_inst_op(q2).to_string() == "l.fix.word") &&
                                                                                                                                                                                                        (
                                                                                                                                                                                                            (xa_list_len(xa_air_inst_args(q2)) == 1) &&
                                                                                                                                                                                                            (
                                                                                                                                                                                                                al_eq(xa_air_v_op_tag(head(xa_air_inst_args(q2))), sym("var")) &&
                                                                                                                                                                                                                (
                                                                                                                                                                                                                    (xa_air_v_op_arg1(head(xa_air_inst_args(q2))) == e1) &&
                                                                                                                                                                                                                    (
                                                                                                                                                                                                                        (xa_list_len(t2a) == 1) &&
                                                                                                                                                                                                                        (
                                                                                                                                                                                                                            al_eq(head(head(t2a)), sym("blk-ref")) &&
                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                (nth(1, head(t2a)) == j) &&
                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                    (xa_list_len(nth(2, head(t2a))) == 1) &&
                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                        al_eq(xa_air_v_op_tag(head(nth(2, head(t2a)))), sym("var")) &&
                                                                                                                                                                                                                                        (xa_air_v_op_arg1(head(nth(2, head(t2a)))) == e2)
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
                                                    )
                                                )
                                            )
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
                }
            } else {
                None
            }
        } else {
            None
        }
    }
}

/// Return byte width (`1`/`2`/`4`/`8`) for the 4 FBIP strbuf scalar push runtime helpers, else 0.
// local
fn xa_be_wasm_dm_sbpush_width(rnm: Val) -> Val {
    if (rnm == "rt_fbip_strbuf_push_byte") {
        1
    } else if (rnm == "rt_fbip_strbuf_push_u16") {
        2
    } else if (rnm == "rt_fbip_strbuf_push_u32") {
        4
    } else if (rnm == "rt_fbip_strbuf_push_u64") {
        8
    } else {
        0
    }
}

/// Verify `sis[0..r-end-1]` computes `raw-op == sar(val.bits(xv), 3)` with zero extra instructions or escaping defs.
// local
fn xa_be_wasm_dm_sbpush_raw_p(sis: Val, r_end: Val, raw_op: Val, xv: Val, xc: Val, uc: Val, vbitsm: Val, usarm: Val, fixm: Val) -> Val {
    if (r_end == 0) {
        (
            (
                al_eq(xa_air_v_op_tag(raw_op), sym("imm-i")) &&
                ((!xc.is_none()) && (xa_air_v_op_arg1(raw_op) == xc))
            ) ||
            (al_eq(xa_air_v_op_tag(raw_op), sym("var")) && (usarm.get(xa_air_v_op_arg1(raw_op)) == xv))
        )
    } else if (r_end == 1) {
        let i0 = xa_air_v_inst_at(sis, 0);
        let rv = xa_be_wasm_gd_dst(i0);
        let a0 = xa_air_inst_args(i0);
        if al_truthy(&(rv)) {
            if (uc.get(rv) == 1) {
                if al_eq(xa_air_v_op_tag(raw_op), sym("var")) {
                    if (xa_air_v_op_arg1(raw_op) == rv) {
                        if (xa_air_inst_op(i0).to_string() == "l.sar") {
                            if (xa_list_len(a0) == 2) {
                                if al_eq(xa_air_v_op_tag(nth(0, a0)), sym("var")) {
                                    if al_truthy(&({
                                            let xw = xa_air_v_op_arg1(nth(0, a0));
                                            ((vbitsm.get(xw) == xv) || (fixm.get(xv) == xw))
                                        })) {
                                        (al_eq(xa_air_v_op_tag(nth(1, a0)), sym("imm-i")) && (xa_air_v_op_arg1(nth(1, a0)) == 3))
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
    } else if (r_end == 2) {
        let i0 = xa_air_v_inst_at(sis, 0);
        let i1 = xa_air_v_inst_at(sis, 1);
        let xw = xa_be_wasm_gd_dst(i0);
        let rv = xa_be_wasm_gd_dst(i1);
        let a0 = xa_air_inst_args(i0);
        let a1 = xa_air_inst_args(i1);
        if al_truthy(&(xw)) {
            if al_truthy(&(rv)) {
                (
                    (uc.get(xw) == 1) &&
                    (
                        (uc.get(rv) == 1) &&
                        (
                            al_eq(xa_air_v_op_tag(raw_op), sym("var")) &&
                            (
                                (xa_air_v_op_arg1(raw_op) == rv) &&
                                (
                                    (xa_air_inst_op(i0).to_string() == "l.val.bits") &&
                                    (
                                        (xa_list_len(a0) == 1) &&
                                        (
                                            al_eq(xa_air_v_op_tag(head(a0)), sym("var")) &&
                                            (
                                                (xa_air_v_op_arg1(head(a0)) == xv) &&
                                                (
                                                    (xa_air_inst_op(i1).to_string() == "l.sar") &&
                                                    (
                                                        (xa_list_len(a1) == 2) &&
                                                        (
                                                            al_eq(xa_air_v_op_tag(nth(0, a1)), sym("var")) &&
                                                            (
                                                                (xa_air_v_op_arg1(nth(0, a1)) == xw) &&
                                                                (al_eq(xa_air_v_op_tag(nth(1, a1)), sym("imm-i")) && (xa_air_v_op_arg1(nth(1, a1)) == 3))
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

/// Verify every instruction, store width/address/payload, length bump, and join edge of fast strbuf store block `bst`.
// local
fn xa_be_wasm_dm_sbpush_store_p(bst: Val, sb: Val, xv: Val, nr: Val, endr: Val, k: Val, j: Val, ex: Val, uc: Val, icm: Val, vbitsm: Val, usarm: Val, fixm: Val) -> Val {
    if (bst.is_none() ||
        pairp(xa_air_blk_params(bst)) ||
        al_truthy(&(xa_air_v_has_attr_p(xa_air_blk_attrs(bst), "handler")))) {
        None
    } else {
        let sis = xa_air_blk_insts(bst);
        let sni = xa_air_v_ninsts(sis);
        let stm = xa_air_blk_term(bst);
        let sta = if ((!stm.is_none()) && (xa_air_term_op(stm).to_string() == "jump")) {
            xa_air_term_args(stm)
        } else {
            None
        };
        let ja = if ((xa_list_len(sta) == 1) && al_eq(head(head(sta)), sym("blk-ref")) && (nth(1, head(sta)) == j)) {
            nth(2, head(sta))
        } else {
            None
        };
        let ja_ok = if pairp(ja) {
            if al_eq(xa_air_v_op_tag(head(ja)), sym("var")) {
                if (xa_air_v_op_arg1(head(ja)) == sb) {
                    if ex.is_none() {
                        tail(ja).is_none()
                    } else {
                        (
                            (xa_list_len(ja) == 2) &&
                            (al_eq(xa_air_v_op_tag(nth(1, ja)), sym("imm-i")) && (xa_air_v_op_arg1(nth(1, ja)) == 1))
                        )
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
        let st_len = if (al_truthy(&(ja_ok)) && (sni >= 2)) {
            xa_air_v_inst_at(sis, al_wrap((sni - 1)))
        } else {
            None
        };
        let la = (if st_len.is_none() { None } else { xa_air_inst_args(st_len) });
        let n1 = if ((!st_len.is_none()) &&
                xa_air_inst_dsts(st_len).is_none() &&
                (xa_air_inst_op(st_len).to_string() == "l.store") &&
                (xa_list_len(la) == 4) &&
                (xa_air_v_op_arg1(nth(0, la)) == "i64") &&
                al_eq(xa_air_v_op_tag(nth(1, la)), sym("var")) &&
                (xa_air_v_op_arg1(nth(1, la)) == sb) &&
                al_eq(xa_air_v_op_tag(nth(2, la)), sym("imm-i")) &&
                (xa_air_v_op_arg1(nth(2, la)) == 3) &&
                al_eq(xa_air_v_op_tag(nth(3, la)), sym("var"))) {
            xa_air_v_op_arg1(nth(3, la))
        } else {
            None
        };
        let si = (if n1.is_none() { -1 } else { (if ((!endr.is_none()) && (n1 == endr) && (uc.get(nr) == 2) && (uc.get(endr) == 2)) { al_wrap((sni - 2)) } else { (if ((sni >= 3) && (uc.get(nr) == 3) && (endr.is_none() || (uc.get(endr) == 1))) { {
            let ai = xa_air_v_inst_at(sis, al_wrap((sni - 2)));
            let aa = xa_air_inst_args(ai);
            if ((xa_be_wasm_gd_dst(ai) == n1) &&
                (uc.get(n1) == 1) &&
                (xa_air_inst_op(ai).to_string() == "l.add") &&
                (xa_list_len(aa) == 2) &&
                al_eq(xa_air_v_op_tag(nth(0, aa)), sym("var")) &&
                (xa_air_v_op_arg1(nth(0, aa)) == nr) &&
                al_eq(xa_air_v_op_tag(nth(1, aa)), sym("imm-i")) &&
                (xa_air_v_op_arg1(nth(1, aa)) == k)) {
                al_wrap((sni - 3))
            } else {
                -1
            }
        } } else { -1 }) }) });
        let sty = (if (k == 1) { "i8" } else { (if (k == 2) { "i16" } else { (if (k == 4) { "i32" } else { "i64" }) }) });
        let st_v = (if (si >= 0) { xa_air_v_inst_at(sis, si) } else { None });
        let va = (if st_v.is_none() { None } else { xa_air_inst_args(st_v) });
        if ((!st_v.is_none()) &&
            xa_air_inst_dsts(st_v).is_none() &&
            (xa_air_inst_op(st_v).to_string() == "l.storex") &&
            (xa_list_len(va) == 6) &&
            (xa_air_v_op_arg1(nth(0, va)) == sty) &&
            al_eq(xa_air_v_op_tag(nth(1, va)), sym("var")) &&
            (xa_air_v_op_arg1(nth(1, va)) == sb) &&
            al_eq(xa_air_v_op_tag(nth(2, va)), sym("var")) &&
            (xa_air_v_op_arg1(nth(2, va)) == nr) &&
            al_eq(xa_air_v_op_tag(nth(3, va)), sym("imm-i")) &&
            (xa_air_v_op_arg1(nth(3, va)) == 1) &&
            al_eq(xa_air_v_op_tag(nth(4, va)), sym("imm-i")) &&
            (xa_air_v_op_arg1(nth(4, va)) == 19)) {
            let vop = nth(5, va);
            let xc = icm.get(xv);
            if (k == 8) {
                xa_be_wasm_dm_sbpush_raw_p(sis, si, vop, xv, xc, uc, vbitsm, usarm, fixm)
            } else if ((si == 0) && al_eq(xa_air_v_op_tag(vop), sym("imm-i")) && (!xc.is_none())) {
                let mask = (if (k == 1) { 255 } else { (if (k == 2) { 65535 } else { 4294967295 }) });
                ((xa_air_v_op_arg1(vop) & mask) == (xc & mask))
            } else if (si >= 1) {
                let ti = xa_air_v_inst_at(sis, al_wrap((si - 1)));
                let tr = xa_be_wasm_gd_dst(ti);
                let ta = xa_air_inst_args(ti);
                if al_truthy(&(tr)) {
                    if (uc.get(tr) == 1) {
                        if al_eq(xa_air_v_op_tag(vop), sym("var")) {
                            if (xa_air_v_op_arg1(vop) == tr) {
                                if (xa_air_inst_op(ti).to_string() == "l.trunc") {
                                    if (xa_list_len(ta) == 2) {
                                        if (xa_air_v_op_arg1(nth(0, ta)) == sty) {
                                            xa_be_wasm_dm_sbpush_raw_p(sis, al_wrap((si - 1)), nth(1, ta), xv, xc, uc, vbitsm, usarm, fixm)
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

/// Verify ownership probe block `bw` (`[val.bits sb;] sub 5; rt_w1d_vec_writable; ne 0; br bcap bc`); return `bcap-nm` or nil.
// local
fn xa_be_wasm_dm_sbpush_own(bw: Val, bc_nm: Val, sb: Val, uc: Val, vbitsm: Val) -> Val {
    let wni = if (bw.is_none() ||
            pairp(xa_air_blk_params(bw)) ||
            al_truthy(&(xa_air_v_has_attr_p(xa_air_blk_attrs(bw), "handler")))) {
        -1
    } else {
        xa_air_v_ninsts(xa_air_blk_insts(bw))
    };
    if ((!(wni == 3)) && (!(wni == 4))) {
        None
    } else {
        let wis = xa_air_blk_insts(bw);
        let o = al_wrap((wni - 3));
        let w0 = xa_air_v_inst_at(wis, 0);
        let wsub = xa_air_v_inst_at(wis, o);
        let wcall = xa_air_v_inst_at(wis, al_wrap((o + 1)));
        let wne = xa_air_v_inst_at(wis, al_wrap((o + 2)));
        let dsub = xa_be_wasm_gd_dst(wsub);
        let dcall = xa_be_wasm_gd_dst(wcall);
        let dne = xa_be_wasm_gd_dst(wne);
        let asub = xa_air_inst_args(wsub);
        let acall = xa_air_inst_args(wcall);
        let ane = xa_air_inst_args(wne);
        let wtm = xa_air_blk_term(bw);
        let wta = if ((!wtm.is_none()) && (xa_air_term_op(wtm).to_string() == "br")) {
            xa_air_term_args(wtm)
        } else {
            None
        };
        let vw_ok = if (wni == 4) {
            {
                let d0 = xa_be_wasm_gd_dst(w0);
                let a0 = xa_air_inst_args(w0);
                if al_truthy(&(d0)) {
                    (
                        (uc.get(d0) == 1) &&
                        (
                            (xa_air_inst_op(w0).to_string() == "l.val.bits") &&
                            (
                                (xa_list_len(a0) == 1) &&
                                (
                                    al_eq(xa_air_v_op_tag(head(a0)), sym("var")) &&
                                    (
                                        (xa_air_v_op_arg1(head(a0)) == sb) &&
                                        (al_eq(xa_air_v_op_tag(nth(0, asub)), sym("var")) && (xa_air_v_op_arg1(nth(0, asub)) == d0))
                                    )
                                )
                            )
                        )
                    )
                } else {
                    None
                }
            }
        } else {
            (
                al_eq(xa_air_v_op_tag(nth(0, asub)), sym("var")) &&
                (vbitsm.get(xa_air_v_op_arg1(nth(0, asub))) == sb)
            )
        };
        if (al_truthy(&(vw_ok)) &&
            al_truthy(&(dsub)) &&
            al_truthy(&(dcall)) &&
            al_truthy(&(dne)) &&
            (uc.get(dsub) == 1) &&
            (uc.get(dcall) == 1) &&
            (uc.get(dne) == 1) &&
            (xa_air_inst_op(wsub).to_string() == "l.sub") &&
            (xa_list_len(asub) == 2) &&
            al_eq(xa_air_v_op_tag(nth(1, asub)), sym("imm-i")) &&
            (xa_air_v_op_arg1(nth(1, asub)) == 5) &&
            (xa_air_inst_op(wcall).to_string() == "call.rt") &&
            (xa_list_len(acall) == 2) &&
            al_eq(xa_air_v_op_tag(nth(0, acall)), sym("imm-sym")) &&
            ((xa_air_v_op_arg1(nth(0, acall))).to_string() == "rt_w1d_vec_writable") &&
            al_eq(xa_air_v_op_tag(nth(1, acall)), sym("var")) &&
            (xa_air_v_op_arg1(nth(1, acall)) == dsub) &&
            (xa_air_inst_op(wne).to_string() == "l.ne") &&
            (xa_list_len(ane) == 2) &&
            al_eq(xa_air_v_op_tag(nth(0, ane)), sym("var")) &&
            (xa_air_v_op_arg1(nth(0, ane)) == dcall) &&
            al_eq(xa_air_v_op_tag(nth(1, ane)), sym("imm-i")) &&
            (xa_air_v_op_arg1(nth(1, ane)) == 0) &&
            (xa_list_len(wta) == 3) &&
            al_eq(xa_air_v_op_tag(nth(0, wta)), sym("var")) &&
            (xa_air_v_op_arg1(nth(0, wta)) == dne) &&
            (nth(2, nth(1, wta))).is_none() &&
            (nth(1, nth(2, wta)) == bc_nm) &&
            (nth(2, nth(2, wta))).is_none()) {
            nth(1, nth(1, wta))
        } else {
            None
        }
    }
}

/// Verify full `bw -> bcap -> bst -> jump j (sb [1])` body of a `strbuf-push-{byte,u16,u32,u64}` diamond; return `bcap-nm` or nil.
// local
fn xa_be_wasm_dm_sbpush_body(bw_nm: Val, bc_nm: Val, k: Val, sb: Val, xv: Val, j: Val, ex: Val, bmap: Val, uc: Val, icm: Val, vbitsm: Val, usarm: Val, fixm: Val) -> Val {
    let jb = bmap.get(j);
    let jps = (if jb.is_none() { None } else { xa_air_blk_params(jb) });
    let jp_ok = if (!jb.is_none()) {
        if ex.is_none() {
            (xa_list_len(jps) == 1)
        } else {
            if (xa_list_len(jps) == 2) {
                (if (nth(1, nth(1, jps)) == "i64") { string_eq_at(head(nth(1, jps)), 0, "pwf_") } else { None })
            } else {
                None
            }
        }
    } else {
        None
    };
    let bcap_nm = if al_truthy(&(jp_ok)) {
        xa_be_wasm_dm_sbpush_own(bmap.get(bw_nm), bc_nm, sb, uc, vbitsm)
    } else {
        None
    };
    let bc = (if bcap_nm.is_none() { None } else { bmap.get(bcap_nm) });
    let cni = if (bc.is_none() ||
            pairp(xa_air_blk_params(bc)) ||
            al_truthy(&(xa_air_v_has_attr_p(xa_air_blk_attrs(bc), "handler")))) {
        -1
    } else {
        xa_air_v_ninsts(xa_air_blk_insts(bc))
    };
    let want_cni = (if (k == 1) { 3 } else { 4 });
    if (!(cni == want_cni)) {
        None
    } else {
        let cis = xa_air_blk_insts(bc);
        let c0 = xa_air_v_inst_at(cis, 0);
        let c1 = xa_air_v_inst_at(cis, 1);
        let nr = xa_be_wasm_gd_dst(c0);
        let cap = xa_be_wasm_gd_dst(c1);
        let a0 = xa_air_inst_args(c0);
        let a1 = xa_air_inst_args(c1);
        let ctm = xa_air_blk_term(bc);
        let cta = if ((!ctm.is_none()) && (xa_air_term_op(ctm).to_string() == "br")) {
            xa_air_term_args(ctm)
        } else {
            None
        };
        let hdr_ok = if al_truthy(&(nr)) {
            if al_truthy(&(cap)) {
                (
                    (uc.get(cap) == 1) &&
                    (
                        (xa_air_inst_op(c0).to_string() == "l.load") &&
                        (
                            (xa_list_len(a0) == 3) &&
                            (
                                (xa_air_v_op_arg1(nth(0, a0)) == "i64") &&
                                (
                                    al_eq(xa_air_v_op_tag(nth(1, a0)), sym("var")) &&
                                    (
                                        (xa_air_v_op_arg1(nth(1, a0)) == sb) &&
                                        (
                                            al_eq(xa_air_v_op_tag(nth(2, a0)), sym("imm-i")) &&
                                            (
                                                (xa_air_v_op_arg1(nth(2, a0)) == 3) &&
                                                (
                                                    (xa_air_inst_op(c1).to_string() == "l.load") &&
                                                    (
                                                        (xa_list_len(a1) == 3) &&
                                                        (
                                                            (xa_air_v_op_arg1(nth(0, a1)) == "i64") &&
                                                            (
                                                                al_eq(xa_air_v_op_tag(nth(1, a1)), sym("var")) &&
                                                                (
                                                                    (xa_air_v_op_arg1(nth(1, a1)) == sb) &&
                                                                    (
                                                                        al_eq(xa_air_v_op_tag(nth(2, a1)), sym("imm-i")) &&
                                                                        (
                                                                            (xa_air_v_op_arg1(nth(2, a1)) == 11) &&
                                                                            (
                                                                                (xa_list_len(cta) == 3) &&
                                                                                (
                                                                                    al_eq(xa_air_v_op_tag(nth(0, cta)), sym("var")) &&
                                                                                    (
                                                                                        (nth(2, nth(1, cta))).is_none() &&
                                                                                        ((nth(1, nth(2, cta)) == bc_nm) && (nth(2, nth(2, cta))).is_none())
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
            } else {
                None
            }
        } else {
            None
        };
        let cap_res = (if (!al_truthy(&(hdr_ok))) { None } else { (if (k == 1) { {
            let c2 = xa_air_v_inst_at(cis, 2);
            let cc = xa_be_wasm_gd_dst(c2);
            let a2 = xa_air_inst_args(c2);
            if (al_truthy(&(cc)) &&
                (uc.get(cc) == 1) &&
                (xa_air_v_op_arg1(nth(0, cta)) == cc) &&
                (xa_air_inst_op(c2).to_string() == "l.ult") &&
                (xa_list_len(a2) == 2) &&
                al_eq(xa_air_v_op_tag(nth(0, a2)), sym("var")) &&
                (xa_air_v_op_arg1(nth(0, a2)) == nr) &&
                al_eq(xa_air_v_op_tag(nth(1, a2)), sym("var")) &&
                (xa_air_v_op_arg1(nth(1, a2)) == cap)) {
                cons(true, None)
            } else {
                None
            }
        } } else { {
            let c2 = xa_air_v_inst_at(cis, 2);
            let c3 = xa_air_v_inst_at(cis, 3);
            let endr = xa_be_wasm_gd_dst(c2);
            let cc = xa_be_wasm_gd_dst(c3);
            let a2 = xa_air_inst_args(c2);
            let a3 = xa_air_inst_args(c3);
            if (al_truthy(&(endr)) &&
                al_truthy(&(cc)) &&
                (uc.get(cc) == 1) &&
                (xa_air_v_op_arg1(nth(0, cta)) == cc) &&
                (xa_air_inst_op(c2).to_string() == "l.add") &&
                (xa_list_len(a2) == 2) &&
                al_eq(xa_air_v_op_tag(nth(0, a2)), sym("var")) &&
                (xa_air_v_op_arg1(nth(0, a2)) == nr) &&
                al_eq(xa_air_v_op_tag(nth(1, a2)), sym("imm-i")) &&
                (xa_air_v_op_arg1(nth(1, a2)) == k) &&
                (xa_air_inst_op(c3).to_string() == "l.ule") &&
                (xa_list_len(a3) == 2) &&
                al_eq(xa_air_v_op_tag(nth(0, a3)), sym("var")) &&
                (xa_air_v_op_arg1(nth(0, a3)) == endr) &&
                al_eq(xa_air_v_op_tag(nth(1, a3)), sym("var")) &&
                (xa_air_v_op_arg1(nth(1, a3)) == cap)) {
                cons(true, endr)
            } else {
                None
            }
        } }) });
        if ((!cap_res.is_none()) &&
            al_truthy(&(xa_be_wasm_dm_sbpush_store_p(bmap.get(nth(1, nth(1, cta))), sb, xv, nr, tail(cap_res), k, j, ex, uc, icm, vbitsm, usarm, fixm)))) {
            bcap_nm
        } else {
            None
        }
    }
}

/// True when `i0`/`i1` are `sv = l.tc.load sandbox; cv = l.ne sv 2` with `cv == cn` and single uses.
// local
fn xa_be_wasm_dm_sandbox_pair_p(i0: Val, i1: Val, cn: Val, uc: Val) -> Val {
    let sv = xa_be_wasm_gd_dst(i0);
    let cv = xa_be_wasm_gd_dst(i1);
    let a0 = xa_air_inst_args(i0);
    let a1 = xa_air_inst_args(i1);
    if al_truthy(&(sv)) {
        if al_truthy(&(cv)) {
            (
                (cv == cn) &&
                (
                    (uc.get(sv) == 1) &&
                    (
                        (uc.get(cv) == 1) &&
                        (
                            (xa_air_inst_op(i0).to_string() == "l.tc.load") &&
                            (
                                (xa_list_len(a0) == 2) &&
                                (
                                    (xa_air_v_op_arg1(nth(0, a0)) == "i64") &&
                                    (
                                        al_eq(xa_air_v_op_tag(nth(1, a0)), sym("imm-sym")) &&
                                        (
                                            ((xa_air_v_op_arg1(nth(1, a0))).to_string() == "sandbox") &&
                                            (
                                                (xa_air_inst_op(i1).to_string() == "l.ne") &&
                                                (
                                                    (xa_list_len(a1) == 2) &&
                                                    (
                                                        al_eq(xa_air_v_op_tag(nth(0, a1)), sym("var")) &&
                                                        (
                                                            (xa_air_v_op_arg1(nth(0, a1)) == sv) &&
                                                            (al_eq(xa_air_v_op_tag(nth(1, a1)), sym("imm-i")) && (xa_air_v_op_arg1(nth(1, a1)) == 2))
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
        } else {
            None
        }
    } else {
        None
    }
}

/// Match direct `(l.tc.load sandbox; l.ne 2; br bw bc)` or `pwf` `(l.eq pwf_* 0; br pwfb bcap)` strbuf-push diamond.
// local
fn xa_be_wasm_dm_match_sbpush(insts: Val, ni: Val, cn: Val, t1: Val, f1: Val, bmap: Val, uc: Val, icm: Val, vbitsm: Val, usarm: Val, fixm: Val) -> Val {
    let rtj = xa_be_wasm_dm_rt_jump(bmap.get(f1), uc);
    let k1 = (if rtj.is_none() { 0 } else { xa_be_wasm_dm_sbpush_width(nth(0, rtj)) });
    if ((ni >= 2) &&
        (k1 > 0) &&
        (xa_list_len(nth(1, rtj)) == 2) &&
        al_eq(xa_air_v_op_tag(nth(0, nth(1, rtj))), sym("var")) &&
        al_eq(xa_air_v_op_tag(nth(1, nth(1, rtj))), sym("var")) &&
        al_truthy(&(xa_be_wasm_dm_sandbox_pair_p(xa_air_v_inst_at(insts, al_wrap((ni - 2))), xa_air_v_inst_at(insts, al_wrap((ni - 1))), cn, uc))) &&
        (!(xa_be_wasm_dm_sbpush_body(t1, f1, k1, xa_air_v_op_arg1(nth(0, nth(1, rtj))), xa_air_v_op_arg1(nth(1, nth(1, rtj))), nth(2, rtj), nth(3, rtj), bmap, uc, icm, vbitsm, usarm, fixm)).is_none())) {
        cons(2, rtj)
    } else if ((ni >= 1) &&
        al_truthy(&({
            let i0 = xa_air_v_inst_at(insts, al_wrap((ni - 1)));
            let pv = xa_be_wasm_gd_dst(i0);
            let a0 = xa_air_inst_args(i0);
            let pwfb = bmap.get(t1);
            if al_truthy(&(pv)) {
                if (pv == cn) {
                    if (uc.get(pv) == 1) {
                        if (xa_air_inst_op(i0).to_string() == "l.eq") {
                            if (xa_list_len(a0) == 2) {
                                if al_eq(xa_air_v_op_tag(nth(0, a0)), sym("var")) {
                                    if al_truthy(&(string_eq_at(xa_air_v_op_arg1(nth(0, a0)), 0, "pwf_"))) {
                                        (
                                            al_eq(xa_air_v_op_tag(nth(1, a0)), sym("imm-i")) &&
                                            (
                                                (xa_air_v_op_arg1(nth(1, a0)) == 0) &&
                                                (
                                                    (!pwfb.is_none()) &&
                                                    (
                                                        xa_air_blk_params(pwfb).is_none() &&
                                                        (
                                                            (!(al_truthy(&(xa_air_v_has_attr_p(xa_air_blk_attrs(pwfb), "handler"))))) &&
                                                            (
                                                                (xa_air_v_ninsts(xa_air_blk_insts(pwfb)) == 2) &&
                                                                (
                                                                    (!xa_air_blk_term(pwfb).is_none()) &&
                                                                    (xa_air_term_op(xa_air_blk_term(pwfb)).to_string() == "br")
                                                                )
                                                            )
                                                        )
                                                    )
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
        }))) {
        let pwfb = bmap.get(t1);
        let pta = xa_air_term_args(xa_air_blk_term(pwfb));
        let p0 = xa_air_v_inst_at(xa_air_blk_insts(pwfb), 0);
        let p1 = xa_air_v_inst_at(xa_air_blk_insts(pwfb), 1);
        let pcn = if ((xa_list_len(pta) == 3) &&
                al_eq(xa_air_v_op_tag(nth(0, pta)), sym("var")) &&
                (nth(2, nth(1, pta))).is_none() &&
                (nth(2, nth(2, pta))).is_none()) {
            xa_air_v_op_arg1(nth(0, pta))
        } else {
            None
        };
        let rtj2 = (if pcn.is_none() { None } else { xa_be_wasm_dm_rt_jump(bmap.get(nth(1, nth(2, pta))), uc) });
        let k2 = (if rtj2.is_none() { 0 } else { xa_be_wasm_dm_sbpush_width(nth(0, rtj2)) });
        if ((k2 > 0) &&
            (xa_list_len(nth(1, rtj2)) == 2) &&
            al_eq(xa_air_v_op_tag(nth(0, nth(1, rtj2))), sym("var")) &&
            al_eq(xa_air_v_op_tag(nth(1, nth(1, rtj2))), sym("var")) &&
            al_truthy(&(xa_be_wasm_dm_sandbox_pair_p(p0, p1, pcn, uc))) &&
            (xa_be_wasm_dm_sbpush_body(nth(1, nth(1, pta)), nth(1, nth(2, pta)), k2, xa_air_v_op_arg1(nth(0, nth(1, rtj2))), xa_air_v_op_arg1(nth(1, nth(1, rtj2))), nth(2, rtj2), nth(3, rtj2), bmap, uc, icm, vbitsm, usarm, fixm) == f1)) {
            cons(1, rtj2)
        } else {
            None
        }
    } else {
        None
    }
}

/// Verify bounds-check block `bt` (`lr = l.load i64 v 3; bc = (k < lr); br bc load_blk trap_bounds`) for exact index `k >= 0`.
// local
fn xa_be_wasm_dm_bounds_blk_p(bt: Val, v: Val, k: Val, j: Val, bmap: Val, uc: Val) -> Val {
    if (bt.is_none() ||
        pairp(xa_air_blk_params(bt)) ||
        al_truthy(&(xa_air_v_has_attr_p(xa_air_blk_attrs(bt), "handler"))) ||
        (!(xa_air_v_ninsts(xa_air_blk_insts(bt)) == 2))) {
        None
    } else {
        let bis = xa_air_blk_insts(bt);
        let b0 = xa_air_v_inst_at(bis, 0);
        let b1 = xa_air_v_inst_at(bis, 1);
        let lr = xa_be_wasm_gd_dst(b0);
        let bc = xa_be_wasm_gd_dst(b1);
        let a0 = xa_air_inst_args(b0);
        let a1 = xa_air_inst_args(b1);
        let op1 = xa_air_inst_op(b1).to_string();
        let cmp_ok = (
            (xa_list_len(a1) == 2) &&
            (
                (
                    ((op1 == "l.ult") || (op1 == "l.lt")) &&
                    (
                        al_eq(xa_air_v_op_tag(nth(0, a1)), sym("imm-i")) &&
                        (
                            (xa_air_v_op_arg1(nth(0, a1)) == k) &&
                            (al_eq(xa_air_v_op_tag(nth(1, a1)), sym("var")) && (xa_air_v_op_arg1(nth(1, a1)) == lr))
                        )
                    )
                ) ||
                (
                    ((op1 == "l.ugt") || (op1 == "l.gt")) &&
                    (
                        al_eq(xa_air_v_op_tag(nth(0, a1)), sym("var")) &&
                        (
                            (xa_air_v_op_arg1(nth(0, a1)) == lr) &&
                            (al_eq(xa_air_v_op_tag(nth(1, a1)), sym("imm-i")) && (xa_air_v_op_arg1(nth(1, a1)) == k))
                        )
                    )
                )
            )
        );
        let btm = xa_air_blk_term(bt);
        let bta = if ((!btm.is_none()) && (xa_air_term_op(btm).to_string() == "br")) {
            xa_air_term_args(btm)
        } else {
            None
        };
        let lj1 = if ((xa_list_len(bta) == 3) && (nth(2, nth(1, bta))).is_none() && (nth(2, nth(2, bta))).is_none()) {
            xa_be_wasm_dm_load_jump(bmap.get(nth(1, nth(1, bta))), uc)
        } else {
            None
        };
        let eb = (if lj1.is_none() { None } else { bmap.get(nth(1, nth(2, bta))) });
        if al_truthy(&(lr)) {
            if al_truthy(&(bc)) {
                if al_truthy(&(cmp_ok)) {
                    (
                        (uc.get(lr) == 1) &&
                        (
                            (uc.get(bc) == 1) &&
                            (
                                (xa_air_inst_op(b0).to_string() == "l.load") &&
                                (
                                    (xa_list_len(a0) == 3) &&
                                    (
                                        (xa_air_v_op_arg1(nth(0, a0)) == "i64") &&
                                        (
                                            al_eq(xa_air_v_op_tag(nth(1, a0)), sym("var")) &&
                                            (
                                                (xa_air_v_op_arg1(nth(1, a0)) == v) &&
                                                (
                                                    al_eq(xa_air_v_op_tag(nth(2, a0)), sym("imm-i")) &&
                                                    (
                                                        (xa_air_v_op_arg1(nth(2, a0)) == 3) &&
                                                        (
                                                            al_eq(xa_air_v_op_tag(nth(0, bta)), sym("var")) &&
                                                            (
                                                                (xa_air_v_op_arg1(nth(0, bta)) == bc) &&
                                                                (
                                                                    (!lj1.is_none()) &&
                                                                    (
                                                                        (nth(0, lj1) == v) &&
                                                                        (
                                                                            (nth(1, lj1) == al_wrap((11 + al_wrap((8 * k))))) &&
                                                                            (
                                                                                (nth(2, lj1) == j) &&
                                                                                (
                                                                                    (!eb.is_none()) &&
                                                                                    (
                                                                                        xa_air_blk_params(eb).is_none() &&
                                                                                        (
                                                                                            (!(al_truthy(&(xa_air_v_has_attr_p(xa_air_blk_attrs(eb), "handler"))))) &&
                                                                                            (
                                                                                                (xa_air_v_ninsts(xa_air_blk_insts(eb)) == 0) &&
                                                                                                (
                                                                                                    (!xa_air_blk_term(eb).is_none()) &&
                                                                                                    (
                                                                                                        (xa_air_term_op(xa_air_blk_term(eb)).to_string() == "trap") &&
                                                                                                        (
                                                                                                            (xa_list_len(xa_air_term_args(xa_air_blk_term(eb))) == 1) &&
                                                                                                            (xa_air_v_op_arg1(head(xa_air_term_args(xa_air_blk_term(eb)))).to_string() == "bounds")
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

/// Verify `b120 -> b152 -> {braw-nm, bc-nm}` raw-struct subtag dispatch on `sv`; return `braw-nm` or nil.
// local
fn xa_be_wasm_dm_raw_sub_chain(f1: Val, sv: Val, bc_nm: Val, bmap: Val, uc: Val) -> Val {
    let m120 = xa_be_wasm_dm_eq_br(bmap.get(f1), sv, 120, uc);
    if m120.is_none() {
        None
    } else {
        let braw_nm = nth(1, m120);
        let m152 = xa_be_wasm_dm_eq_br(bmap.get(nth(2, m120)), sv, 152, uc);
        if ((!m152.is_none()) && (nth(1, m152) == braw_nm) && (nth(2, m152) == bc_nm)) {
            braw_nm
        } else {
            None
        }
    }
}

/// Match full `tag==5 -> sub==104[/120/152] -> [bounds] -> load` vs `cold rt_b_vec_ref` / `rt_b_vec_len`; return `(list rnm args j nil)` or nil.
// local
fn xa_be_wasm_dm_match_tag5_vec(v: Val, bsub_nm: Val, bc_nm: Val, bmap: Val, uc: Val, icm: Val) -> Val {
    let rtj = xa_be_wasm_dm_rt_jump(bmap.get(bc_nm), uc);
    let rnm = (if rtj.is_none() { "" } else { nth(0, rtj) });
    let ra = (if rtj.is_none() { None } else { nth(1, rtj) });
    let j = (if rtj.is_none() { None } else { nth(2, rtj) });
    let bsub = bmap.get(bsub_nm);
    if (rtj.is_none() ||
        (!(nth(3, rtj)).is_none()) ||
        bsub.is_none() ||
        pairp(xa_air_blk_params(bsub)) ||
        al_truthy(&(xa_air_v_has_attr_p(xa_air_blk_attrs(bsub), "handler"))) ||
        (!(xa_air_v_ninsts(xa_air_blk_insts(bsub)) == 3)) ||
        xa_air_blk_term(bsub).is_none() ||
        (!(xa_air_term_op(xa_air_blk_term(bsub)).to_string() == "br")) ||
        (!pairp(ra)) ||
        (!(al_eq(xa_air_v_op_tag(head(ra)), sym("var")))) ||
        (!(xa_air_v_op_arg1(head(ra)) == v))) {
        None
    } else {
        let is = xa_air_blk_insts(bsub);
        let ta = xa_air_term_args(xa_air_blk_term(bsub));
        let i0 = xa_air_v_inst_at(is, 0);
        let i1 = xa_air_v_inst_at(is, 1);
        let i2 = xa_air_v_inst_at(is, 2);
        let hv = xa_be_wasm_gd_dst(i0);
        let sv = xa_be_wasm_gd_dst(i1);
        let c1 = xa_be_wasm_gd_dst(i2);
        let a0 = xa_air_inst_args(i0);
        let a1 = xa_air_inst_args(i1);
        let a2 = xa_air_inst_args(i2);
        let ok_hdr = if al_truthy(&(hv)) {
            if al_truthy(&(sv)) {
                if al_truthy(&(c1)) {
                    (
                        (uc.get(c1) == 1) &&
                        (
                            (xa_air_inst_op(i0).to_string() == "l.load") &&
                            (
                                (xa_list_len(a0) == 3) &&
                                (
                                    (xa_air_v_op_arg1(nth(0, a0)) == "i64") &&
                                    (
                                        al_eq(xa_air_v_op_tag(nth(1, a0)), sym("var")) &&
                                        (
                                            (xa_air_v_op_arg1(nth(1, a0)) == v) &&
                                            (
                                                al_eq(xa_air_v_op_tag(nth(2, a0)), sym("imm-i")) &&
                                                (
                                                    (xa_air_v_op_arg1(nth(2, a0)) == -5) &&
                                                    (
                                                        (xa_air_inst_op(i1).to_string() == "l.and") &&
                                                        (
                                                            (xa_list_len(a1) == 2) &&
                                                            (
                                                                al_eq(xa_air_v_op_tag(nth(0, a1)), sym("var")) &&
                                                                (
                                                                    (xa_air_v_op_arg1(nth(0, a1)) == hv) &&
                                                                    (
                                                                        al_eq(xa_air_v_op_tag(nth(1, a1)), sym("imm-i")) &&
                                                                        (
                                                                            (xa_air_v_op_arg1(nth(1, a1)) == 248) &&
                                                                            (
                                                                                (xa_air_inst_op(i2).to_string() == "l.eq") &&
                                                                                (
                                                                                    (xa_list_len(a2) == 2) &&
                                                                                    (
                                                                                        al_eq(xa_air_v_op_tag(nth(0, a2)), sym("var")) &&
                                                                                        (
                                                                                            (xa_air_v_op_arg1(nth(0, a2)) == sv) &&
                                                                                            (
                                                                                                al_eq(xa_air_v_op_tag(nth(1, a2)), sym("imm-i")) &&
                                                                                                (
                                                                                                    (xa_air_v_op_arg1(nth(1, a2)) == 104) &&
                                                                                                    (
                                                                                                        (xa_list_len(ta) == 3) &&
                                                                                                        (
                                                                                                            al_eq(xa_air_v_op_tag(nth(0, ta)), sym("var")) &&
                                                                                                            (
                                                                                                                (xa_air_v_op_arg1(nth(0, ta)) == c1) &&
                                                                                                                ((nth(2, nth(1, ta))).is_none() && (nth(2, nth(2, ta))).is_none())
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
                } else {
                    None
                }
            } else {
                None
            }
        } else {
            None
        };
        let t1 = (if al_truthy(&(ok_hdr)) { nth(1, nth(1, ta)) } else { None });
        let f1 = (if al_truthy(&(ok_hdr)) { nth(1, nth(2, ta)) } else { None });
        if (!al_truthy(&(ok_hdr))) {
            None
        } else if ((rnm == "rt_b_vec_len") && (xa_list_len(ra) == 1) && (uc.get(hv) == 2) && (uc.get(sv) == 3)) {
            let braw_nm = xa_be_wasm_dm_raw_sub_chain(f1, sv, bc_nm, bmap, uc);
            if ((!braw_nm.is_none()) &&
                al_truthy(&(xa_be_wasm_dm_veclen_arms_p(bmap.get(t1), bmap.get(braw_nm), v, hv, j, uc)))) {
                rtj
            } else {
                None
            }
        } else if ((rnm == "rt_b_vec_ref") &&
            (xa_list_len(ra) == 2) &&
            al_eq(xa_air_v_op_tag(nth(1, ra)), sym("var"))) {
            let k0 = icm.get(xa_air_v_op_arg1(nth(1, ra)));
            let k = (if ((!k0.is_none()) && (k0 >= 0)) { k0 } else { None });
            let bt = bmap.get(t1);
            let lj0 = (if k.is_none() { None } else { xa_be_wasm_dm_load_jump(bt, uc) });
            let t_ok = if (!k.is_none()) {
                if ((!lj0.is_none()) &&
                        (nth(0, lj0) == v) &&
                        (nth(1, lj0) == al_wrap((11 + al_wrap((8 * k))))) &&
                        (nth(2, lj0) == j)) {
                    true
                } else {
                    xa_be_wasm_dm_bounds_blk_p(bt, v, k, j, bmap, uc)
                }
            } else {
                None
            };
            if (!al_truthy(&(t_ok))) {
                None
            } else if ((f1 == bc_nm) && (uc.get(hv) == 1) && (uc.get(sv) == 1)) {
                if (k == 1) {
                    vec!["rt_wasm_vref1", vec![head(ra)], j, None]
                } else {
                    rtj
                }
            } else if ((k == 0) && (uc.get(hv) == 1) && (uc.get(sv) == 3)) {
                let braw_nm = xa_be_wasm_dm_raw_sub_chain(f1, sv, bc_nm, bmap, uc);
                let ljr = (if braw_nm.is_none() { None } else { xa_be_wasm_dm_load_jump(bmap.get(braw_nm), uc) });
                if ((!ljr.is_none()) && (nth(0, ljr) == v) && (nth(1, ljr) == 3) && (nth(2, ljr) == j)) {
                    rtj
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

/// Construct rewritten block ending with `(= (rv val) (call.rt (sym rnm) args...))` and `(jump (blk-ref j (rv . extra)))`.
// local
fn xa_be_wasm_dm_mk_blk(b: Val, p0: Val, rv: Val, rnm: Val, args: Val, j: Val, ex: Val, tsrc: Val) -> Val {
    let p1 = cons(
        xa_air_mk_inst(
            vec![vec![rv, "val"]],
            "call.rt",
            cons(vec![sym("imm-sym"), rnm], args),
            None,
            tsrc,
            None
        ),
        p0
    );
    xa_air_mk_blk(
        xa_air_blk_id(b),
        xa_air_blk_name(b),
        xa_air_blk_params(b),
        xa_air_list_to_vec(reverse(p1)),
        xa_air_mk_term("jump", vec![vec![sym("blk-ref"), j, cons(vec![sym("var"), rv], ex)]], tsrc, None),
        xa_air_blk_attrs(b)
    )
}

/// Pass 1 of diamond outlining: collapse fast `vref`/`vref0`, full `vec-ref`/`vec-len`, and `strbuf-push-*` diamonds.
// local
fn xa_be_wasm_dm_pass1(blks: Val, bi: Val, nb: Val, bmap: Val, uc: Val, icm: Val, s104m: Val, vbitsm: Val, usarm: Val, fixm: Val, vt: Val, nid: Val, acc: Val) -> Val {
    if (bi >= nb) {
        vec![xa_air_list_to_vec(reverse(acc)), vt, nid]
    } else {
        let b = xa_air_v_blk_at(blks, bi);
        let insts = xa_air_blk_insts(b);
        let ni = xa_air_v_ninsts(insts);
        let tm = xa_air_blk_term(b);
        let ta = if ((!tm.is_none()) && (xa_air_term_op(tm).to_string() == "br")) {
            xa_air_term_args(tm)
        } else {
            None
        };
        let br_ok = (
            (xa_list_len(ta) == 3) &&
            (
                al_eq(xa_air_v_op_tag(nth(0, ta)), sym("var")) &&
                ((nth(2, nth(1, ta))).is_none() && (nth(2, nth(2, ta))).is_none())
            )
        );
        let cn = (if al_truthy(&(br_ok)) { xa_air_v_op_arg1(nth(0, ta)) } else { None });
        let t1 = (if al_truthy(&(br_ok)) { nth(1, nth(1, ta)) } else { None });
        let f1 = (if al_truthy(&(br_ok)) { nth(1, nth(2, ta)) } else { None });
        let tsrc = (if tm.is_none() { None } else { xa_air_term_src(tm) });
        let sbm = if al_truthy(&(br_ok)) {
            xa_be_wasm_dm_match_sbpush(insts, ni, cn, t1, f1, bmap, uc, icm, vbitsm, usarm, fixm)
        } else {
            None
        };
        let tt = (if (al_truthy(&(br_ok)) && sbm.is_none()) { xa_be_wasm_gd_tag_tail(insts, ni) } else { None });
        let t5m = if ((!tt.is_none()) && (nth(3, tt) == cn) && (nth(4, tt) == 5)) {
            xa_be_wasm_dm_match_tag5_vec(nth(0, tt), t1, f1, bmap, uc, icm)
        } else {
            None
        };
        let lj1 = if (al_truthy(&(br_ok)) && sbm.is_none() && t5m.is_none()) {
            xa_be_wasm_dm_load_jump(bmap.get(t1), uc)
        } else {
            None
        };
        let rtj = (if (!lj1.is_none()) { xa_be_wasm_dm_rt_jump(bmap.get(f1), uc) } else { None });
        let lj2 = if ((!lj1.is_none()) && rtj.is_none()) {
            xa_be_wasm_dm_load_jump(bmap.get(f1), uc)
        } else {
            None
        };
        let fr = xa_be_wasm_gd_fresh("__wdm_", vt, uc, nid);
        let rv = head(fr);
        let nid1 = tail(fr);
        if (!sbm.is_none()) {
            xa_be_wasm_dm_pass1(blks, al_wrap((bi + 1)), nb, bmap, uc, icm, s104m, vbitsm, usarm, fixm, map_put(vt, rv, vec![rv, "val", None]), nid1, cons(
                xa_be_wasm_dm_mk_blk(b, xa_be_wasm_gd_prefix_rev(insts, 0, al_wrap((ni - nth(0, sbm))), None), rv, nth(1, sbm), nth(2, sbm), nth(3, sbm), nth(4, sbm), tsrc),
                acc
            ))
        } else if (!t5m.is_none()) {
            let p0 = xa_be_wasm_gd_keep_tail(
                insts,
                ni,
                nth(1, tt),
                nth(2, tt),
                nth(3, tt),
                uc,
                xa_be_wasm_gd_prefix_rev(insts, 0, al_wrap((ni - 3)), None)
            );
            xa_be_wasm_dm_pass1(blks, al_wrap((bi + 1)), nb, bmap, uc, icm, s104m, vbitsm, usarm, fixm, map_put(vt, rv, vec![rv, "val", None]), nid1, cons(xa_be_wasm_dm_mk_blk(b, p0, rv, nth(0, t5m), nth(1, t5m), nth(2, t5m), None, tsrc), acc))
        } else if ((!lj1.is_none()) &&
            (!rtj.is_none()) &&
            (nth(3, rtj)).is_none() &&
            (s104m.get(cn) == nth(0, lj1)) &&
            (nth(0, rtj) == "rt_b_vec_ref") &&
            (xa_list_len(nth(1, rtj)) == 2) &&
            al_eq(xa_air_v_op_tag(head(nth(1, rtj))), sym("var")) &&
            (xa_air_v_op_arg1(head(nth(1, rtj))) == nth(0, lj1)) &&
            (nth(2, rtj) == nth(2, lj1)) &&
            al_eq(xa_air_v_op_tag(nth(1, nth(1, rtj))), sym("var")) &&
            al_truthy(&({
                let k = icm.get(xa_air_v_op_arg1(nth(1, nth(1, rtj))));
                ((!k.is_none()) && ((k >= 1) && (nth(1, lj1) == al_wrap((11 + al_wrap((8 * k)))))))
            }))) {
            let k = icm.get(xa_air_v_op_arg1(nth(1, nth(1, rtj))));
            xa_be_wasm_dm_pass1(blks, al_wrap((bi + 1)), nb, bmap, uc, icm, s104m, vbitsm, usarm, fixm, map_put(vt, rv, vec![rv, "val", None]), nid1, cons(
                xa_be_wasm_dm_mk_blk(b, xa_be_wasm_gd_prefix_rev(insts, 0, ni, None), rv, (if (k == 1) { "rt_wasm_vref1" } else { "rt_b_vec_ref" }), (if (k == 1) { vec![head(nth(1, rtj))] } else { nth(1, rtj) }), nth(2, lj1), None, tsrc),
                acc
            ))
        } else if ((!lj1.is_none()) &&
            (!lj2.is_none()) &&
            (nth(0, lj1) == s104m.get(cn)) &&
            (nth(0, lj2) == nth(0, lj1)) &&
            (nth(2, lj1) == nth(2, lj2)) &&
            (nth(1, lj1) == 11) &&
            (nth(1, lj2) == 3)) {
            xa_be_wasm_dm_pass1(blks, al_wrap((bi + 1)), nb, bmap, uc, icm, s104m, vbitsm, usarm, fixm, map_put(vt, rv, vec![rv, "val", None]), nid1, cons(
                xa_be_wasm_dm_mk_blk(b, xa_be_wasm_gd_prefix_rev(insts, 0, ni, None), rv, "rt_wasm_vref0", vec![vec![sym("var"), nth(0, lj1)]], nth(2, lj1), None, tsrc),
                acc
            ))
        } else {
            xa_be_wasm_dm_pass1(blks, al_wrap((bi + 1)), nb, bmap, uc, icm, s104m, vbitsm, usarm, fixm, vt, nid, cons(b, acc))
        }
    }
}

/// Pass 2 of diamond outlining: collapse known-vec `sub == 104` `vec-len` diamonds once `is104` has no external uses.
// local
fn xa_be_wasm_dm_pass2(blks: Val, bi: Val, nb: Val, entry: Val, bmap: Val, uc: Val, in_cnt: Val, vt: Val, nid: Val, acc: Val) -> Val {
    if (bi >= nb) {
        vec![xa_air_list_to_vec(reverse(acc)), vt, nid]
    } else {
        let b = xa_air_v_blk_at(blks, bi);
        let insts = xa_air_blk_insts(b);
        let ni = xa_air_v_ninsts(insts);
        let tm = xa_air_blk_term(b);
        let ta = if ((!tm.is_none()) && (xa_air_term_op(tm).to_string() == "br")) {
            xa_air_term_args(tm)
        } else {
            None
        };
        let hit = if ((ni >= 3) &&
                (xa_list_len(ta) == 3) &&
                al_eq(xa_air_v_op_tag(nth(0, ta)), sym("var")) &&
                (nth(2, nth(1, ta))).is_none() &&
                (nth(2, nth(2, ta))).is_none()) {
            {
                let i0 = xa_air_v_inst_at(insts, al_wrap((ni - 3)));
                let i1 = xa_air_v_inst_at(insts, al_wrap((ni - 2)));
                let i2 = xa_air_v_inst_at(insts, al_wrap((ni - 1)));
                let hv = xa_be_wasm_gd_dst(i0);
                let sv = xa_be_wasm_gd_dst(i1);
                let c1 = xa_be_wasm_gd_dst(i2);
                let a0 = xa_air_inst_args(i0);
                let a1 = xa_air_inst_args(i1);
                let a2 = xa_air_inst_args(i2);
                let braw_nm = nth(1, nth(2, ta));
                let b104 = bmap.get(nth(1, nth(1, ta)));
                let braw = bmap.get(braw_nm);
                let j = if ((!b104.is_none()) &&
                        (!xa_air_blk_term(b104).is_none()) &&
                        (xa_air_term_op(xa_air_blk_term(b104)).to_string() == "jump")) {
                    nth(1, head(xa_air_term_args(xa_air_blk_term(b104))))
                } else {
                    None
                };
                if (al_truthy(&(hv)) &&
                    al_truthy(&(sv)) &&
                    al_truthy(&(c1)) &&
                    al_truthy(&(j)) &&
                    (xa_air_v_op_arg1(nth(0, ta)) == c1) &&
                    (!(braw_nm == entry)) &&
                    (in_cnt.get(braw_nm) == 1) &&
                    (uc.get(hv) == 2) &&
                    (uc.get(sv) == 1) &&
                    (uc.get(c1) == 1) &&
                    (xa_air_inst_op(i0).to_string() == "l.load") &&
                    (xa_list_len(a0) == 3) &&
                    (xa_air_v_op_arg1(nth(0, a0)) == "i64") &&
                    al_eq(xa_air_v_op_tag(nth(1, a0)), sym("var")) &&
                    al_eq(xa_air_v_op_tag(nth(2, a0)), sym("imm-i")) &&
                    (xa_air_v_op_arg1(nth(2, a0)) == -5) &&
                    (xa_air_inst_op(i1).to_string() == "l.and") &&
                    (xa_list_len(a1) == 2) &&
                    al_eq(xa_air_v_op_tag(nth(0, a1)), sym("var")) &&
                    (xa_air_v_op_arg1(nth(0, a1)) == hv) &&
                    al_eq(xa_air_v_op_tag(nth(1, a1)), sym("imm-i")) &&
                    (xa_air_v_op_arg1(nth(1, a1)) == 248) &&
                    (xa_air_inst_op(i2).to_string() == "l.eq") &&
                    (xa_list_len(a2) == 2) &&
                    al_eq(xa_air_v_op_tag(nth(0, a2)), sym("var")) &&
                    (xa_air_v_op_arg1(nth(0, a2)) == sv) &&
                    al_eq(xa_air_v_op_tag(nth(1, a2)), sym("imm-i")) &&
                    (xa_air_v_op_arg1(nth(1, a2)) == 104) &&
                    al_truthy(&(xa_be_wasm_dm_veclen_arms_p(b104, braw, xa_air_v_op_arg1(nth(1, a0)), hv, j, uc)))) {
                    cons(xa_air_v_op_arg1(nth(1, a0)), j)
                } else {
                    None
                }
            }
        } else {
            None
        };
        if (!hit.is_none()) {
            let fr = xa_be_wasm_gd_fresh("__wdm_", vt, uc, nid);
            let rv = head(fr);
            xa_be_wasm_dm_pass2(blks, al_wrap((bi + 1)), nb, entry, bmap, uc, in_cnt, map_put(vt, rv, vec![rv, "val", None]), tail(fr), cons(
                xa_be_wasm_dm_mk_blk(b, xa_be_wasm_gd_prefix_rev(insts, 0, al_wrap((ni - 3)), None), rv, "rt_b_vec_len", vec![vec![sym("var"), head(hit)]], tail(hit), None, xa_air_term_src(tm)),
                acc
            ))
        } else {
            xa_be_wasm_dm_pass2(blks, al_wrap((bi + 1)), nb, entry, bmap, uc, in_cnt, vt, nid, cons(b, acc))
        }
    }
}

/// Apply compact Wasm32 fast/slow diamond outlining across all functions in `fns`.
pub fn xa_be_wasm_diet_diamonds_fns(fns: Val, acc: Val) -> Val {
    if fns.is_none() {
        reverse(acc)
    } else {
        let fn_ = head(fns);
        let blks0 = xa_air_fn_blocks(fn_);
        let nb = xa_air_v_nblks(blks0);
        xa_be_wasm_diet_diamonds_fns(tail(fns), cons(
            if (nb <= 1) {
                fn_
            } else {
                {
                    let sc0 = xa_be_wasm_gd_scan_blks(blks0, 0, nb, HashMap::new(), HashMap::new());
                    let dm0 = xa_be_wasm_dm_scan_blks(blks0, 0, nb, HashMap::new(), HashMap::new(), HashMap::new(), HashMap::new(), HashMap::new(), HashMap::new(), HashMap::new());
                    let vt0 = {
                        let v = xa_air_fn_valtbl(fn_);
                        if v.is_none() {
                            HashMap::new()
                        } else {
                            v
                        }
                    };
                    let r1 = xa_be_wasm_dm_pass1(blks0, 0, nb, head(sc0), tail(sc0), nth(0, dm0), nth(3, dm0), nth(4, dm0), nth(5, dm0), nth(6, dm0), vt0, 0, None);
                    let blks1 = nth(0, r1);
                    let sc1 = xa_be_wasm_gd_scan_blks(blks1, 0, nb, HashMap::new(), HashMap::new());
                    let in1 = xa_be_wasm_gd_pred_counts(blks1, 0, nb, HashMap::new());
                    let entry = xa_air_blk_name(xa_air_v_blk_at(blks1, 0));
                    let r2 = xa_be_wasm_dm_pass2(blks1, 0, nb, entry, head(sc1), tail(sc1), in1, nth(1, r1), nth(2, r1), None);
                    xa_air_mk_fn(
                        xa_air_fn_name(fn_),
                        xa_air_fn_params(fn_),
                        xa_air_fn_rets(fn_),
                        xa_air_fn_effects(fn_),
                        xa_air_fn_caps(fn_),
                        nth(0, r2),
                        nth(1, r2),
                        xa_air_fn_valord(fn_),
                        xa_air_fn_blkidx(fn_),
                        xa_air_fn_attrs(fn_)
                    )
                }
            },
            acc
        ))
    }
}

/// Merge linear jump chain starting from `head-b` (currently at `cur-b`) into `(cons merged-blk consumed-set)`.
// local
fn xa_be_wasm_gd_merge_chain(head_b: Val, cur_b: Val, entry: Val, bmap: Val, in_cnt: Val, emitted: Val, consumed: Val, irev: Val) -> Val {
    let tm = xa_air_blk_term(cur_b);
    let ta = if ((!tm.is_none()) && (xa_air_term_op(tm).to_string() == "jump")) {
        xa_air_term_args(tm)
    } else {
        None
    };
    let tn = if ((xa_list_len(ta) == 1) &&
            al_eq(head(head(ta)), sym("blk-ref")) &&
            (nth(2, head(ta))).is_none()) {
        nth(1, head(ta))
    } else {
        None
    };
    let tb = if ((!tn.is_none()) &&
            (!(tn == entry)) &&
            (!(tn == xa_air_blk_name(cur_b))) &&
            (!(tn == xa_air_blk_name(head_b))) &&
            emitted.get(tn).is_none() &&
            consumed.get(tn).is_none() &&
            (in_cnt.get(tn) == 1)) {
        bmap.get(tn)
    } else {
        None
    };
    if ((!tb.is_none()) &&
        xa_air_blk_params(tb).is_none() &&
        (!(al_truthy(&(xa_air_v_has_attr_p(xa_air_blk_attrs(tb), "handler")))))) {
        let tis = xa_air_blk_insts(tb);
        let irev1 = xa_be_wasm_gd_prefix_rev(tis, 0, xa_air_v_ninsts(tis), irev);
        xa_be_wasm_gd_merge_chain(head_b, tb, entry, bmap, in_cnt, emitted, map_put(consumed, tn, true), irev1)
    } else {
        cons(
            xa_air_mk_blk(
                xa_air_blk_id(head_b),
                xa_air_blk_name(head_b),
                xa_air_blk_params(head_b),
                xa_air_list_to_vec(reverse(irev)),
                tm,
                xa_air_blk_attrs(head_b)
            ),
            consumed
        )
    }
}

/// Filter `blks[bi..nb-1]` to reachable non-consumed blocks and merge single-predecessor jump chains.
pub fn xa_be_wasm_gd_prune_merge(blks: Val, bi: Val, nb: Val, entry: Val, reach: Val, bmap: Val, in_cnt: Val, emitted: Val, consumed: Val, acc: Val) -> Val {
    if (bi >= nb) {
        xa_air_list_to_vec(reverse(acc))
    } else {
        let b = xa_air_v_blk_at(blks, bi);
        let bn = xa_air_blk_name(b);
        if (reach.get(bn).is_none() || (!consumed.get(bn).is_none())) {
            xa_be_wasm_gd_prune_merge(blks, al_wrap((bi + 1)), nb, entry, reach, bmap, in_cnt, emitted, consumed, acc)
        } else {
            let is = xa_air_blk_insts(b);
            let pr = xa_be_wasm_gd_merge_chain(b, b, entry, bmap, in_cnt, map_put(emitted, bn, true), consumed, xa_be_wasm_gd_prefix_rev(is, 0, xa_air_v_ninsts(is), None));
            xa_be_wasm_gd_prune_merge(blks, al_wrap((bi + 1)), nb, entry, reach, bmap, in_cnt, map_put(emitted, bn, true), tail(pr), cons(head(pr), acc))
        }
    }
}

/// True when no other loop header in `hs` lies strictly inside `(lh, le]`.
pub fn xa_be_wasm_lh_innermost_p(hs: Val, lh: Val, le: Val) -> Val {
    if hs.is_none() {
        true
    } else if ((head(hs) > lh) && (head(hs) <= le)) {
        None
    } else {
        xa_be_wasm_lh_innermost_p(tail(hs), lh, le)
    }
}

/// Try to match adjacent 2x128-bit `v.load`/`v.store` pair at `ii, ii+1` against loop counter `iv-nm`, updating `cands`.
pub fn xa_be_wasm_lh_match_vpair(insts: Val, ii: Val, n: Val, bi: Val, is_body: Val, iv_nm: Val, defs: Val, hpm: Val, inv_map: Val, valtbl: Val, aff: Val, sar3: Val, cands: Val) -> Val {
    if (al_wrap((ii + 1)) >= n) {
        None
    } else {
        let ins0 = xa_air_v_inst_at(insts, ii);
        let ins1 = xa_air_v_inst_at(insts, al_wrap((ii + 1)));
        let op0 = xa_air_inst_op(ins0).to_string();
        let op1 = xa_air_inst_op(ins1).to_string();
        if (!((op0 == op1) && ((op0 == "v.load") || (op0 == "v.store")))) {
            None
        } else {
            let a0 = xa_air_inst_args(ins0);
            let a1 = xa_air_inst_args(ins1);
            let bop0 = nth(1, a0);
            let oop0 = nth(2, a0);
            let bop1 = nth(1, a1);
            let oop1 = nth(2, a1);
            let v128_ok = if (op0 == "v.load") {
                if al_truthy(&(xa_be_wasm_v128_ty_p(xa_air_v_dst_type(head(xa_air_inst_dsts(ins0)))))) {
                    xa_be_wasm_v128_ty_p(xa_air_v_dst_type(head(xa_air_inst_dsts(ins1))))
                } else {
                    None
                }
            } else {
                if al_truthy(&(xa_be_wasm_v128_ty_p(xa_air_v_op_type(nth(3, a0), valtbl)))) {
                    xa_be_wasm_v128_ty_p(xa_air_v_op_type(nth(3, a1), valtbl))
                } else {
                    None
                }
            };
            if (!(al_truthy(&(v128_ok)) &&
                (bop0 == bop1) &&
                al_eq(xa_air_v_op_tag(bop0), sym("var")) &&
                al_eq(xa_air_v_op_tag(oop0), sym("var")) &&
                al_eq(xa_air_v_op_tag(oop1), sym("var")))) {
                None
            } else {
                let bsym = xa_air_v_op_arg1(bop0);
                let bnm = bsym.to_string();
                let onm0 = xa_air_v_op_arg1(oop0).to_string();
                let onm1 = xa_air_v_op_arg1(oop1).to_string();
                let m0 = xa_be_wasm_lh_match_idx(onm0, 1, 0, iv_nm, aff, sar3);
                let m1 = xa_be_wasm_lh_match_idx(onm1, 1, 0, iv_nm, aff, sar3);
                if ((!m0.is_none()) &&
                    (!m1.is_none()) &&
                    (head(m0) == head(m1)) &&
                    (tail(m1) == (tail(m0) + 16)) &&
                    al_truthy(&(xa_be_wasm_lh_inv_p(bnm, defs, hpm, inv_map)))) {
                    let sh = head(m0);
                    let k = tail(m0);
                    let e = (k + 32);
                    let ck = concat(bnm, concat(bytes_byte(0), concat("1:", sh.to_string())));
                    let prev = cands.get(ck);
                    let vk = concat(bi.to_string(), concat(":", concat(bnm, concat(":", onm0))));
                    let ent = if prev.is_none() {
                        vec![bsym, 1, sh, k, e, None, is_body, vec![vk]]
                    } else {
                        vec![
                            bsym,
                            1,
                            sh,
                            (if (k < nth(3, prev)) { k } else { nth(3, prev) }),
                            (if (e > nth(4, prev)) { e } else { nth(4, prev) }),
                            nth(5, prev),
                            al_or(nth(6, prev), || is_body),
                            cons(vk, nth(7, prev))
                        ]
                    };
                    map_put(cands, ck, ent)
                } else {
                    None
                }
            }
        }
    }
}

/// Collect all eligible `l.loadx`/`l.storex`/32B-`vpair` candidates across blocks `bi..le` for guarded hoisting.
pub fn xa_be_wasm_lh_collect_all_blks(blks: Val, bi: Val, le: Val, iv_nm: Val, defs: Val, hpm: Val, inv_map: Val, valtbl: Val, aff: Val, sar3: Val, cands: Val) -> Val {
    if (bi > le) {
        cands
    } else {
        let insts = xa_air_blk_insts(xa_air_v_blk_at(blks, bi));
        let c2 = xa_be_wasm_lh_collect_insts(
            insts,
            0,
            xa_air_v_ninsts(insts),
            bi,
            true,
            iv_nm,
            defs,
            hpm,
            inv_map,
            valtbl,
            aff,
            sar3,
            cands
        );
        xa_be_wasm_lh_collect_all_blks(blks, al_wrap((bi + 1)), le, iv_nm, defs, hpm, inv_map, valtbl, aff, sar3, c2)
    }
}

/// Commit valid candidate spans from `cands` into `(list skip vp-skip hoist-list)` for a loop.
pub fn xa_be_wasm_lh_commit_v(cks: Val, cands: Val, iv_sym: Val, lim_op: Val, step: Val, le_p: Val, skip: Val, vp_skip: Val, hacc: Val) -> Val {
    if cks.is_none() {
        vec![skip, vp_skip, hacc]
    } else {
        let e = cands.get(head(cks));
        let lo = nth(3, e);
        let hi = nth(4, e);
        if (al_truthy(&(nth(6, e))) &&
            (lo >= -2147483648) &&
            (hi <= 2147483647) &&
            ((hi - lo) <= 4096) &&
            (hi > lo)) {
            xa_be_wasm_lh_commit_v(tail(cks), cands, iv_sym, lim_op, step, le_p, xa_be_wasm_lh_mark_skip(nth(5, e), skip), xa_be_wasm_lh_mark_skip(nth(7, e), vp_skip), cons(vec![nth(0, e), iv_sym, lim_op, nth(1, e), nth(2, e), step, lo, hi, le_p], hacc))
        } else {
            xa_be_wasm_lh_commit_v(tail(cks), cands, iv_sym, lim_op, step, le_p, skip, vp_skip, hacc)
        }
    }
}

/// Plan Mode 1 (trapping preheader) or Mode 2 (non-trapping guarded fast/slow split) hoisting for one validated loop.
pub fn xa_be_wasm_lh_plan_loop(blks: Val, lh: Val, le: Val, body_bi: Val, bidx: Val, all_hs: Val, iv_sym: Val, iv_nm: Val, lim_norm: Val, step: Val, le_p: Val, trap_ok: Val, ninsts: Val, defs: Val, hpm: Val, inv_map: Val, valtbl: Val, aff: Val, sar3: Val, skip: Val, vp_skip: Val, lhoist: Val, ghoist: Val) -> Val {
    let cm1 = if al_truthy(&(trap_ok)) {
        {
            let c1 = xa_be_wasm_lh_collect_chain(
                blks,
                body_bi,
                lh,
                le,
                bidx,
                iv_nm,
                defs,
                hpm,
                inv_map,
                valtbl,
                aff,
                sar3,
                HashMap::new()
            );
            xa_be_wasm_lh_commit_v(map_keys(c1), c1, iv_sym, lim_norm, step, le_p, skip, vp_skip, None)
        }
    } else {
        None
    };
    if ((!cm1.is_none()) && (!(nth(2, cm1)).is_none())) {
        vec![nth(0, cm1), nth(1, cm1), map_put(lhoist, lh, nth(2, cm1)), ghoist]
    } else if (al_truthy(&(xa_be_wasm_lh_innermost_p(all_hs, lh, le))) && (ninsts <= 80)) {
        let c2 = xa_be_wasm_lh_collect_all_blks(blks, al_wrap((lh + 1)), le, iv_nm, defs, hpm, inv_map, valtbl, aff, sar3, HashMap::new());
        let cm2 = xa_be_wasm_lh_commit_v(map_keys(c2), c2, iv_sym, lim_norm, step, le_p, HashMap::new(), HashMap::new(), None);
        if (nth(2, cm2)).is_none() {
            vec![skip, vp_skip, lhoist, ghoist]
        } else {
            vec![skip, vp_skip, lhoist, map_put(ghoist, lh, vec![nth(2, cm2), nth(0, cm2), nth(1, cm2)])]
        }
    } else {
        vec![skip, vp_skip, lhoist, ghoist]
    }
}

/// Merge all keys `ks` from map `src` into map `dst` (with value `t`).
pub fn xa_be_wasm_lh_merge_map(ks: Val, src: Val, dst: Val) -> Val {
    if ks.is_none() {
        dst
    } else {
        let k = head(ks);
        xa_be_wasm_lh_merge_map(tail(ks), src, (if src.get(k).is_none() { dst } else { map_put(dst, k, true) }))
    }
}

/// Emit non-trapping `oob_lo | oob_hi` check for one entry in `hlst` (`tb` holds precomputed `iv_max`).
// local
fn xa_be_wasm_ghoist_emit_one_chk(ent: Val, iv_op: Val, tb: Val, fx: Val, mc: Val, acc: Val, first_p: Val) -> Val {
    let base_op = vec![sym("var"), nth(0, ent)];
    let sc = nth(3, ent);
    let sh = nth(4, ent);
    let lo = nth(6, ent);
    let span = (nth(7, ent) - lo);
    let r0 = xa_be_wasm_op(base_op, 126, None, fx, mc, acc);
    let r1 = xa_be_wasm_op(iv_op, 126, None, fx, tail(r0), head(r0));
    let a1 = {
        let __th_1 = xa_be_wasm_lhoist_scale(sc, sh, head(r1));
        let __th_2 = xa_obj_wasm_op(124, __th_1);
        let __th_3 = xa_obj_wasm_i64_const((lo - 4096), __th_2);
        let __th_4 = xa_obj_wasm_op(124, __th_3);
        xa_be_wasm_chk_limit_fx(span, fx, __th_4)
    };
    let a1b = (if al_truthy(&(first_p)) { a1 } else { xa_obj_wasm_op(114, a1) });
    let r2 = xa_be_wasm_op(base_op, 126, None, fx, tail(r1), a1b);
    let a2 = {
        let __th_1 = xa_obj_wasm_local_get(tb, head(r2));
        let __th_2 = xa_be_wasm_lhoist_scale(sc, sh, __th_1);
        let __th_3 = xa_obj_wasm_op(124, __th_2);
        let __th_4 = xa_obj_wasm_i64_const((lo - 4096), __th_3);
        let __th_5 = xa_obj_wasm_op(124, __th_4);
        let __th_6 = xa_be_wasm_chk_limit_fx(span, fx, __th_5);
        xa_obj_wasm_op(114, __th_6)
    };
    cons(a2, tail(r2))
}

/// Emit OR-ed OOB checks for every hoisted span in `hlst`, leaving `0` iff all spans are in `[4096, g_memlim)`.
// local
fn xa_be_wasm_ghoist_emit_chks(hlst: Val, iv_op: Val, tb: Val, fx: Val, mc: Val, acc: Val, first_p: Val) -> Val {
    if hlst.is_none() {
        cons(acc, mc)
    } else {
        let r = xa_be_wasm_ghoist_emit_one_chk(head(hlst), iv_op, tb, fx, mc, acc, first_p);
        xa_be_wasm_ghoist_emit_chks(tail(hlst), iv_op, tb, fx, tail(r), head(r), None)
    }
}

/// Emit non-trapping preheader boolean guard (`i32` 1 = all hoisted spans safe for fast loop, 0 = run slow fallback).
pub fn xa_be_wasm_ghoist_emit_guard(hlst: Val, fx: Val, mc: Val, acc: Val) -> Val {
    let e0 = head(hlst);
    let iv_op = vec![sym("var"), nth(1, e0)];
    let lim_op = nth(2, e0);
    let step = nth(5, e0);
    let le_p = nth(8, e0);
    let is_imm = al_eq(xa_air_v_op_tag(lim_op), sym("imm-i"));
    let tb = fx.get("tb");
    let r0 = xa_be_wasm_op(iv_op, 126, None, fx, mc, acc);
    let r1 = xa_be_wasm_op(lim_op, 126, None, fx, tail(r0), head(r0));
    let a1 = xa_obj_wasm_op((if al_truthy(&(le_p)) { 87 } else { 83 }), head(r1));
    let r2 = xa_be_wasm_op(iv_op, 126, None, fx, tail(r1), a1);
    let a2 = {
        let __th_1 = head(r2);
        let __th_2 = xa_obj_wasm_i64_const(-34359738368, __th_1);
        let __th_3 = xa_obj_wasm_op(89, __th_2);
        xa_obj_wasm_op(113, __th_3)
    };
    let r3 = if al_truthy(&(is_imm)) {
        cons(a2, tail(r2))
    } else {
        {
            let rl = xa_be_wasm_op(lim_op, 126, None, fx, tail(r2), a2);
            cons(
                {
                    let __th_1 = head(rl);
                    let __th_2 = xa_obj_wasm_i64_const(34359738368, __th_1);
                    let __th_3 = xa_obj_wasm_op(87, __th_2);
                    xa_obj_wasm_op(113, __th_3)
                },
                tail(rl)
            )
        }
    };
    let a_if = xa_obj_wasm_if(127, head(r3));
    let rmx = xa_be_wasm_lhoist_push_ivmax(iv_op, lim_op, step, le_p, fx, tail(r3), a_if);
    let amx = xa_obj_wasm_local_set(tb, head(rmx));
    let rc = xa_be_wasm_ghoist_emit_chks(hlst, iv_op, tb, fx, tail(rmx), amx, true);
    let a_end = {
        let __th_1 = head(rc);
        let __th_2 = xa_obj_wasm_op(69, __th_1);
        let __th_3 = xa_obj_wasm_else(__th_2);
        let __th_4 = xa_obj_wasm_i32_const(0, __th_3);
        xa_obj_wasm_end(__th_4)
    };
    cons(a_end, tail(rc))
}

/// Emit blocks `cur..end-bi` inside an already-opened innermost `(loop 64)`, preserving `lstack` and `inlif`.
// local
fn xa_be_wasm_scfg_emit_range(blks: Val, cur: Val, hdr_bi: Val, end_bi: Val, nlbl: Val, inlif: Val, iskip: Val, lstack: Val, fx: Val, mc: Val, acc: Val) -> Val {
    if (cur > end_bi) {
        vec![lstack, acc, mc]
    } else if (!iskip.get(cur).is_none()) {
        xa_be_wasm_scfg_emit_range(blks, al_wrap((cur + 1)), hdr_bi, end_bi, nlbl, inlif, iskip, lstack, fx, mc, acc)
    } else {
        let close_b = (
            (cur > hdr_bi) &&
            (pairp(lstack) && (al_eq(head(head(lstack)), sym("blk")) && (tail(head(lstack)) == cur)))
        );
        let _chk = if ((cur > hdr_bi) && (!nlbl.get(cur).is_none()) && (!al_truthy(&(close_b)))) {
            panic!("{}", "xa-be-wasm: misaligned structured block label in guarded loop")
        } else {
            true
        };
        let ls1 = (if al_truthy(&(close_b)) { tail(lstack) } else { lstack });
        let a1 = (if al_truthy(&(close_b)) { xa_obj_wasm_end(acc) } else { acc });
        let fx1 = map_put(map_put(fx, "lstack", ls1), "cur-bi", cur);
        let il = inlif.get(cur);
        let r = if il.is_none() {
            xa_be_wasm_emit_blk(xa_air_v_blk_at(blks, cur), cur, fx1, mc, a1)
        } else {
            xa_be_wasm_scfg_emit_inlif(blks, cur, il, fx1, mc, a1)
        };
        xa_be_wasm_scfg_emit_range(blks, al_wrap((cur + 1)), hdr_bi, end_bi, nlbl, inlif, iskip, ls1, fx, tail(r), head(r))
    }
}

/// Emit one innermost `(loop 64 ... end)` for `bi..le` with label stack `ls-base` and function context `fx`.
// local
fn xa_be_wasm_scfg_emit_inner_loop(blks: Val, bi: Val, le: Val, nlbl: Val, stgts: Val, inlif: Val, iskip: Val, ls_base: Val, fx: Val, mc: Val, acc: Val) -> Val {
    let ls2 = cons(cons(sym("loop"), bi), ls_base);
    let a2 = xa_obj_wasm_loop(64, acc);
    let opn = xa_be_wasm_scfg_open_blks(stgts.get(bi), ls2, a2);
    let rr = xa_be_wasm_scfg_emit_range(blks, bi, bi, le, nlbl, inlif, iskip, head(opn), fx, mc, tail(opn));
    let ls_end = nth(0, rr);
    if (pairp(ls_end) && al_eq(head(head(ls_end)), sym("loop")) && (tail(head(ls_end)) == bi)) {
        cons(xa_obj_wasm_end(nth(1, rr)), nth(2, rr))
    } else {
        panic!("{}", "xa-be-wasm: misaligned inner loop close in guarded split");
    }
}

/// Emit a Mode 2 non-trapping guarded fast/slow loop split for innermost loop `bi..le` and close any outer loops at `le`.
pub fn xa_be_wasm_scfg_emit_guarded_loop(blks: Val, bi: Val, le: Val, lend: Val, nlbl: Val, stgts: Val, inlif: Val, iskip: Val, gh: Val, ls1: Val, fx: Val, mc: Val, acc: Val) -> Val {
    let hlst = nth(0, gh);
    let fskip = nth(1, gh);
    let fvp = nth(2, gh);
    let gr = xa_be_wasm_ghoist_emit_guard(hlst, fx, mc, acc);
    let ls_if = cons(cons(sym("guard"), bi), ls1);
    let a_if = xa_obj_wasm_if(64, head(gr));
    let sk0 = {
        let s = fx.get("mchk-skip");
        if s.is_none() {
            HashMap::new()
        } else {
            s
        }
    };
    let sk_fast = xa_be_wasm_lh_merge_map(map_keys(fskip), fskip, sk0);
    let vp0 = {
        let sp = fx.get("mchk-span");
        let v = (if sp.is_none() { None } else { sp.get("vp-skip") });
        if v.is_none() {
            HashMap::new()
        } else {
            v
        }
    };
    let vp_fast = xa_be_wasm_lh_merge_map(map_keys(fvp), fvp, vp0);
    let fx_fast = map_put(map_put(fx, "mchk-skip", sk_fast), "vp-skip", vp_fast);
    let rf = xa_be_wasm_scfg_emit_inner_loop(blks, bi, le, nlbl, stgts, inlif, iskip, ls_if, fx_fast, tail(gr), a_if);
    let rs = xa_be_wasm_scfg_emit_inner_loop(blks, bi, le, nlbl, stgts, inlif, iskip, ls_if, fx, tail(rf), xa_obj_wasm_else(head(rf)));
    let a_end = xa_obj_wasm_end(head(rs));
    let cl = xa_be_wasm_scfg_close_loops(le, lend, ls1, a_end);
    vec![head(cl), tail(cl), tail(rs)]
}

/// Compile one AIR-L fixture function with `mc` and type index `ti`, returning `(list ti locals body)`.
// local
fn xa_be_wasm_airl_fx_fn(fn_: Val, ti: Val, mc: Val) -> Val {
    let fx = xa_be_wasm_mk_fx(fn_, None, None, None, mc);
    let r = xa_be_wasm_emit_body(fn_, fx, mc);
    let pv = xa_be_wasm_param_vts(xa_air_fn_params(fn_), None);
    let rv = xa_be_wasm_res_vts(xa_air_fn_rets(fn_));
    let pp = xa_obj_wasm_pp_body(reverse(head(r)), xa_list_len(pv), reverse(fx.get("ltypes")), rv, 0);
    let rm = map_put(map_put(HashMap::new(), 0, 0), 1, 1);
    vec![ti, nth(2, pp), xa_obj_wasm_pp_fix(nth(0, pp), rm, nth(3, pp), None)]
}

/// Compile all AIR-L fixture functions `fs` starting at type `ti` / func `fi`, collecting types, bodies, exports, names.
// local
fn xa_be_wasm_airl_fx_loop(fs: Val, ti: Val, fi: Val, mc: Val, tys: Val, fns: Val, exps: Val, nms: Val) -> Val {
    if fs.is_none() {
        vec![reverse(tys), reverse(fns), reverse(exps), reverse(nms)]
    } else {
        let fn_ = head(fs);
        let nm = xa_air_fn_name(fn_).to_string();
        let pv = xa_be_wasm_param_vts(xa_air_fn_params(fn_), None);
        let rv = xa_be_wasm_res_vts(xa_air_fn_rets(fn_));
        xa_be_wasm_airl_fx_loop(tail(fs), al_wrap((ti + 1)), al_wrap((fi + 1)), mc, cons(vec![pv, rv], tys), cons(xa_be_wasm_airl_fx_fn(fn_, ti, mc), fns), cons(vec![nm, 0, fi], exps), cons(nm, nms))
    }
}

/// CLI entry (`--call xa-be-wasm-airl-fixture-cli -- IN.air OUT.wasm`) lowering an AIR-L module to a runnable `.wasm`.
// !caps: (!io !fs)
pub fn xa_be_wasm_airl_fixture_cli() -> Val {
    let av = xa_obj_cli_after_dd(sys_argv());
    let pr = xa_air_parse_str(read_file(nth(0, av)));
    let m = (if al_truthy(&(xa_air_err_p(pr))) { panic!("{}", tail(pr)) } else { tail(pr) });
    let chk = xa_air_verify_mod_opts(m, true);
    let fs = if al_truthy(&(head(chk))) {
        xa_air_mod_funcs(m)
    } else {
        panic!("{}", xa_air_drv_join_errs(nth(1, chk), ""))
    };
    let infos = map_put(map_put(HashMap::new(), "rt_wasm_oob_trap", vec![0]), "rt_div_zero", vec![1]);
    let mc = map_put(map_put(map_put(HashMap::new(), "nogc", HashMap::new()), "fns", infos), "wo", HashMap::new());
    let r = xa_be_wasm_airl_fx_loop(fs, 1, 2, mc, vec![vec![None, None]], None, vec![vec!["memory", 2, 0]], vec!["host:div0", "host:trap"]);
    let bytes = xa_obj_wasm_emit(
        vec![
            cons(sym("types"), nth(0, r)),
            cons(sym("imports"), vec![vec!["host", "trap", 0], vec!["host", "div0", 0]]),
            cons(sym("funcs"), nth(1, r)),
            cons(sym("memory"), vec![2, 2]),
            cons(sym("globals"), xa_be_wasm_globals(126976, 0, 0, HashMap::new())),
            cons(sym("exports"), nth(2, r)),
            cons(sym("names"), nth(3, r))
        ]
    );
    xa_obj_write_file(nth(1, av), bytes);
    0
}

