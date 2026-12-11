// [Alien pure view (rust) | 42 fns, 0 structs | 0 effectful]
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
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

/// Emit a 0xFD-prefixed SIMD128 memory instruction with (align, offset) memarg.
// local
fn xa_r5w_vmem(sub: Val, align: Val, off: Val, acc: Val) -> Val {
    xa_obj_wasm_uleb(off, xa_obj_wasm_uleb(align, xa_obj_wasm_simd(sub, acc)))
}

/// Emit v128.load align=0 offset=off.
// local
fn xa_r5w_vld(off: Val, acc: Val) -> Val {
    xa_r5w_vmem(0, 0, off, acc)
}

/// Emit v128.store align=0 offset=off.
// local
fn xa_r5w_vst(off: Val, acc: Val) -> Val {
    xa_r5w_vmem(11, 0, off, acc)
}

/// Emit v128.load32_zero align=0 offset=off (sub=92).
// local
fn xa_r5w_vld32z(off: Val, acc: Val) -> Val {
    xa_r5w_vmem(92, 0, off, acc)
}

/// Emit v128.load64_zero align=0 offset=off (sub=93).
// local
fn xa_r5w_vld64z(off: Val, acc: Val) -> Val {
    xa_r5w_vmem(93, 0, off, acc)
}

/// Emit v128.store16/32/64_lane (sub=89/90/91) align=0 offset=off lane=lane.
// local
fn xa_r5w_vst_lane(sub: Val, off: Val, lane: Val, acc: Val) -> Val {
    cons(lane, xa_r5w_vmem(sub, 0, off, acc))
}

/// Emit i8x16.shuffle (sub=13) with 16 lane bytes.
// local
fn xa_r5w_shuf(lanes: Val, acc: Val) -> Val {
    xa_obj_wasm_simd_bytes(13, lanes, acc)
}

/// Emit v128.const with 16 raw immediate bytes.
// local
fn xa_r5w_vconst(bs: Val, acc: Val) -> Val {
    xa_obj_wasm_simd_bytes(12, bs, acc)
}

/// Emit local.set dst (i32.wrap_i64 (local.get src)).
// local
fn xa_r5w_wrap(src: Val, dst: Val, acc: Val) -> Val {
    xa_be_wasm_asm(acc, lget(src), op(167), lset(dst))
}

/// Emit local.set loc (i32.add (local.get loc) (i32.const imm)).
// local
fn xa_r5w_add32(loc: Val, imm: Val, acc: Val) -> Val {
    xa_be_wasm_asm(acc, lget(loc), i32(imm), op(106), lset(loc))
}

/// Emit a list of n repeated valtype bytes onto acc.
// local
fn xa_r5w_rep(n: Val, vt: Val, acc: Val) -> Val {
    if (n <= 0) {
        acc
    } else {
        xa_r5w_rep(al_wrap((n - 1)), vt, cons(vt, acc))
    }
}

/// Emit exact 3-byte (bpp==3) or 4-byte (bpp==4) store of i32 local `vloc` to [dp=local 6], advance by bpp=local 10.
/// Params/locals: 6=dp, 7=rp, 8=pp, 9=rb, 10=bpp, 11=done, vloc=pixel i32.
// local
fn xa_r5w_png_st_px(vloc: Val, acc: Val) -> Val {
    xa_be_wasm_asm(
        acc,
        lget(10),
        i32(3),
        op(70),
        if_(64),
        lget(6),
        lget(vloc),
        op(59),
        xa_obj_wasm_uleb(0),
        xa_obj_wasm_uleb(0),
        lget(6),
        lget(vloc),
        i32(16),
        op(118),
        op(58),
        xa_obj_wasm_uleb(0),
        xa_obj_wasm_uleb(2),
        else_(),
        lget(6),
        lget(vloc),
        op(54),
        xa_obj_wasm_uleb(0),
        xa_obj_wasm_uleb(0),
        end(),
        lget(6),
        lget(10),
        op(106),
        lset(6),
        lget(7),
        lget(10),
        op(106),
        lset(7),
        lget(8),
        lget(10),
        op(106),
        lset(8),
        lget(11),
        lget(10),
        op(106),
        ltee(11),
        i32(4),
        op(106),
        lget(9),
        op(77),
        xa_obj_wasm_br_if(0)
    )
}

/// Emit SIMD128 `rt_r5_png_unfilter_hw(fbm, dp, rp, pp, rb) -> done`.
/// Accelerates Up (16B/iter across all bpp) + Sub/FirstPaeth/Avg/FirstAvg/Paeth for bpp in {3, 4} (exact 3B stores).
// local
fn xa_r5w_png_unfilter_rec() -> Val {
    let body = xa_be_wasm_asm(
        None,
        xa_r5w_wrap(0, 5),
        xa_r5w_wrap(1, 6),
        xa_r5w_wrap(2, 7),
        xa_r5w_wrap(3, 8),
        xa_r5w_wrap(4, 9),
        lget(5),
        i32(4),
        op(118),
        i32(15),
        op(113),
        lset(10),
        lget(5),
        i32(15),
        op(113),
        lset(5),
        i32(0),
        lset(11),
        lget(5),
        i32(2),
        op(70),
        if_(64),
        lget(9),
        i32(16),
        op(79),
        if_(64),
        lget(9),
        i32(-16),
        op(113),
        ltee(11),
        lset(12),
        xa_obj_wasm_loop(64),
        lget(6),
        lget(7),
        xa_r5w_vld(0),
        lget(8),
        xa_r5w_vld(0),
        xa_obj_wasm_simd(110),
        xa_r5w_vst(0),
        xa_r5w_add32(6, 16),
        xa_r5w_add32(7, 16),
        xa_r5w_add32(8, 16),
        lget(12),
        i32(16),
        op(107),
        ltee(12),
        i32(0),
        op(74),
        xa_obj_wasm_br_if(0),
        end(),
        end(),
        else_(),
        lget(9),
        i32(4),
        op(79),
        lget(10),
        i32(3),
        op(70),
        lget(10),
        i32(4),
        op(70),
        op(114),
        op(113),
        if_(64),
        lget(5),
        i32(4),
        op(70),
        if_(64),
        i32(0),
        xa_obj_wasm_simd(17),
        ltee(13),
        lset(14),
        i32(255),
        xa_obj_wasm_simd(16),
        lset(21),
        xa_obj_wasm_loop(64),
        lget(7),
        xa_r5w_vld32z(0),
        xa_obj_wasm_simd(137),
        lset(15),
        lget(8),
        xa_r5w_vld32z(0),
        xa_obj_wasm_simd(137),
        lset(16),
        lget(16),
        lget(14),
        xa_obj_wasm_simd(145),
        ltee(17),
        lget(13),
        lget(14),
        xa_obj_wasm_simd(145),
        ltee(18),
        xa_obj_wasm_simd(142),
        xa_obj_wasm_simd(128),
        lset(19),
        lget(17),
        xa_obj_wasm_simd(128),
        lset(17),
        lget(18),
        xa_obj_wasm_simd(128),
        lset(18),
        lget(17),
        lget(18),
        xa_obj_wasm_simd(150),
        lget(19),
        xa_obj_wasm_simd(150),
        lset(20),
        lget(13),
        lget(16),
        lget(14),
        lget(18),
        lget(20),
        xa_obj_wasm_simd(45),
        xa_obj_wasm_simd(82),
        lget(17),
        lget(20),
        xa_obj_wasm_simd(45),
        xa_obj_wasm_simd(82),
        lget(15),
        xa_obj_wasm_simd(142),
        lget(21),
        xa_obj_wasm_simd(78),
        ltee(13),
        lget(13),
        xa_obj_wasm_simd(102),
        xa_obj_wasm_simd_bytes(27, vec![0]),
        lset(12),
        lget(16),
        lset(14),
        xa_r5w_png_st_px(12),
        end(),
        else_(),
        lget(5),
        i32(1),
        op(70),
        lget(5),
        i32(6),
        op(70),
        op(114),
        if_(64),
        i32(0),
        xa_obj_wasm_simd(17),
        lset(13),
        xa_obj_wasm_loop(64),
        lget(13),
        lget(7),
        xa_r5w_vld32z(0),
        xa_obj_wasm_simd(110),
        ltee(13),
        xa_obj_wasm_simd_bytes(27, vec![0]),
        lset(12),
        xa_r5w_png_st_px(12),
        end(),
        else_(),
        lget(5),
        i32(3),
        op(70),
        lget(5),
        i32(5),
        op(70),
        op(114),
        if_(64),
        i32(0),
        xa_obj_wasm_simd(17),
        ltee(13),
        lset(16),
        i32(1),
        xa_obj_wasm_simd(15),
        lset(21),
        xa_obj_wasm_loop(64),
        lget(5),
        i32(3),
        op(70),
        if_(64),
        lget(8),
        xa_r5w_vld32z(0),
        lset(16),
        end(),
        lget(13),
        lget(16),
        xa_obj_wasm_simd(123),
        lget(13),
        lget(16),
        xa_obj_wasm_simd(81),
        lget(21),
        xa_obj_wasm_simd(78),
        xa_obj_wasm_simd(113),
        lget(7),
        xa_r5w_vld32z(0),
        xa_obj_wasm_simd(110),
        ltee(13),
        xa_obj_wasm_simd_bytes(27, vec![0]),
        lset(12),
        xa_r5w_png_st_px(12),
        end(),
        end(),
        end(),
        end(),
        end(),
        end(),
        lget(11),
        op(173)
    );
    vec![
        "rt_r5_png_unfilter_hw",
        xa_r5w_rep(5, 126, None),
        vec![126],
        xa_r5w_rep(8, 127, xa_r5w_rep(9, 123, None)),
        body
    ]
}

/// Emit SIMD128 `rt_r5_vp8l_xform_hw(opm, dp, pp, px) -> done`.
/// Accelerates op 0 (SubtractGreen 4px/iter) and parallel ops 2, 3, 4, 8, 9 (4px/iter); returns 0 for serial ops.
// local
fn xa_r5w_vp8l_xform_rec() -> Val {
    let body = xa_be_wasm_asm(
        None,
        xa_r5w_wrap(0, 4),
        xa_r5w_wrap(1, 5),
        xa_r5w_wrap(2, 6),
        xa_r5w_wrap(3, 7),
        lget(4),
        i32(255),
        op(113),
        lset(4),
        i32(0),
        lset(8),
        lget(4),
        op(69),
        if_(64),
        lget(7),
        i32(4),
        op(79),
        if_(64),
        xa_r5w_vconst(vec![1, 255, 1, 255, 5, 255, 5, 255, 9, 255, 9, 255, 13, 255, 13, 255]),
        lset(10),
        lget(7),
        i32(-4),
        op(113),
        ltee(8),
        lset(9),
        xa_obj_wasm_loop(64),
        lget(5),
        lget(5),
        xa_r5w_vld(0),
        ltee(11),
        lget(11),
        lget(10),
        xa_obj_wasm_simd(14),
        xa_obj_wasm_simd(110),
        xa_r5w_vst(0),
        xa_r5w_add32(5, 16),
        lget(9),
        i32(4),
        op(107),
        ltee(9),
        i32(0),
        op(74),
        xa_obj_wasm_br_if(0),
        end(),
        end(),
        else_(),
        lget(4),
        i32(2),
        op(70),
        lget(4),
        i32(3),
        op(70),
        op(114),
        lget(4),
        i32(4),
        op(70),
        op(114),
        if_(64),
        lget(7),
        i32(4),
        op(79),
        if_(64),
        lget(4),
        i32(2),
        op(70),
        if_(64),
        xa_r5w_add32(6, 4),
        else_(),
        lget(4),
        i32(3),
        op(70),
        if_(64),
        xa_r5w_add32(6, 8),
        end(),
        end(),
        lget(7),
        i32(-4),
        op(113),
        ltee(8),
        lset(9),
        xa_obj_wasm_loop(64),
        lget(5),
        lget(5),
        xa_r5w_vld(0),
        lget(6),
        xa_r5w_vld(0),
        xa_obj_wasm_simd(110),
        xa_r5w_vst(0),
        xa_r5w_add32(5, 16),
        xa_r5w_add32(6, 16),
        lget(9),
        i32(4),
        op(107),
        ltee(9),
        i32(0),
        op(74),
        xa_obj_wasm_br_if(0),
        end(),
        end(),
        else_(),
        lget(4),
        i32(8),
        op(70),
        lget(4),
        i32(9),
        op(70),
        op(114),
        if_(64),
        lget(7),
        i32(4),
        op(79),
        if_(64),
        lget(4),
        i32(9),
        op(70),
        if_(64),
        xa_r5w_add32(6, 4),
        end(),
        i32(1),
        xa_obj_wasm_simd(15),
        lset(10),
        lget(7),
        i32(-4),
        op(113),
        ltee(8),
        lset(9),
        xa_obj_wasm_loop(64),
        lget(6),
        xa_r5w_vld(0),
        lset(11),
        lget(6),
        xa_r5w_vld(4),
        lset(12),
        lget(5),
        lget(5),
        xa_r5w_vld(0),
        lget(11),
        lget(12),
        xa_obj_wasm_simd(123),
        lget(11),
        lget(12),
        xa_obj_wasm_simd(81),
        lget(10),
        xa_obj_wasm_simd(78),
        xa_obj_wasm_simd(113),
        xa_obj_wasm_simd(110),
        xa_r5w_vst(0),
        xa_r5w_add32(5, 16),
        xa_r5w_add32(6, 16),
        lget(9),
        i32(4),
        op(107),
        ltee(9),
        i32(0),
        op(74),
        xa_obj_wasm_br_if(0),
        end(),
        end(),
        end(),
        end(),
        end(),
        lget(8),
        op(173)
    );
    vec![
        "rt_r5_vp8l_xform_hw",
        xa_r5w_rep(4, 126, None),
        vec![126],
        xa_r5w_rep(6, 127, xa_r5w_rep(3, 123, None)),
        body
    ]
}

/// Pack two signed 16-bit constants into one 32-bit word for i32x4.splat.
// local
fn xa_r5w_p16(a: Val, b: Val) -> Val {
    (al_mod((a + 65536), 65536) + (al_mod((b + 65536), 65536) * 65536))
}

/// Emit 8x8 i16 in-register transpose on v128 locals [base..base+7] using scratch [tmp..tmp+7].
// local
fn xa_r5w_tr8x8_i16(base: Val, tmp: Val, acc: Val) -> Val {
    let lo16 = vec![0, 1, 16, 17, 2, 3, 18, 19, 4, 5, 20, 21, 6, 7, 22, 23];
    let hi16 = vec![8, 9, 24, 25, 10, 11, 26, 27, 12, 13, 28, 29, 14, 15, 30, 31];
    let lo32 = vec![0, 1, 2, 3, 16, 17, 18, 19, 4, 5, 6, 7, 20, 21, 22, 23];
    let hi32 = vec![8, 9, 10, 11, 24, 25, 26, 27, 12, 13, 14, 15, 28, 29, 30, 31];
    let lo64 = vec![0, 1, 2, 3, 4, 5, 6, 7, 16, 17, 18, 19, 20, 21, 22, 23];
    let hi64 = vec![8, 9, 10, 11, 12, 13, 14, 15, 24, 25, 26, 27, 28, 29, 30, 31];
    let r0 = base;
    let r1 = (base + 1);
    let r2 = (base + 2);
    let r3 = (base + 3);
    let r4 = (base + 4);
    let r5 = (base + 5);
    let r6 = (base + 6);
    let r7 = (base + 7);
    let t0 = tmp;
    let t1 = (tmp + 1);
    let t2 = (tmp + 2);
    let t3 = (tmp + 3);
    let t4 = (tmp + 4);
    let t5 = (tmp + 5);
    let t6 = (tmp + 6);
    let t7 = (tmp + 7);
    xa_be_wasm_asm(
        acc,
        lget(r0),
        lget(r1),
        xa_r5w_shuf(lo16),
        lset(t0),
        lget(r0),
        lget(r1),
        xa_r5w_shuf(hi16),
        lset(t1),
        lget(r2),
        lget(r3),
        xa_r5w_shuf(lo16),
        lset(t2),
        lget(r2),
        lget(r3),
        xa_r5w_shuf(hi16),
        lset(t3),
        lget(r4),
        lget(r5),
        xa_r5w_shuf(lo16),
        lset(t4),
        lget(r4),
        lget(r5),
        xa_r5w_shuf(hi16),
        lset(t5),
        lget(r6),
        lget(r7),
        xa_r5w_shuf(lo16),
        lset(t6),
        lget(r6),
        lget(r7),
        xa_r5w_shuf(hi16),
        lset(t7),
        lget(t0),
        lget(t2),
        xa_r5w_shuf(lo32),
        lset(r0),
        lget(t0),
        lget(t2),
        xa_r5w_shuf(hi32),
        lset(r1),
        lget(t1),
        lget(t3),
        xa_r5w_shuf(lo32),
        lset(r2),
        lget(t1),
        lget(t3),
        xa_r5w_shuf(hi32),
        lset(r3),
        lget(t4),
        lget(t6),
        xa_r5w_shuf(lo32),
        lset(r4),
        lget(t4),
        lget(t6),
        xa_r5w_shuf(hi32),
        lset(r5),
        lget(t5),
        lget(t7),
        xa_r5w_shuf(lo32),
        lset(r6),
        lget(t5),
        lget(t7),
        xa_r5w_shuf(hi32),
        lset(r7),
        lget(r0),
        lget(r4),
        xa_r5w_shuf(lo64),
        lset(t0),
        lget(r0),
        lget(r4),
        xa_r5w_shuf(hi64),
        lset(t1),
        lget(r1),
        lget(r5),
        xa_r5w_shuf(lo64),
        lset(t2),
        lget(r1),
        lget(r5),
        xa_r5w_shuf(hi64),
        lset(t3),
        lget(r2),
        lget(r6),
        xa_r5w_shuf(lo64),
        lset(t4),
        lget(r2),
        lget(r6),
        xa_r5w_shuf(hi64),
        lset(t5),
        lget(r3),
        lget(r7),
        xa_r5w_shuf(lo64),
        lset(t6),
        lget(r3),
        lget(r7),
        xa_r5w_shuf(hi64),
        lset(t7),
        lget(t0),
        lset(r0),
        lget(t1),
        lset(r1),
        lget(t2),
        lset(r2),
        lget(t3),
        lset(r3),
        lget(t4),
        lset(r4),
        lget(t5),
        lset(r5),
        lget(t6),
        lset(r6),
        lget(t7),
        lset(r7)
    )
}

/// Push i32x4.dot_i16x8_s(pA, splat(cA)) + i32x4.dot_i16x8_s(pB, splat(cB)) onto Wasm stack.
// local
fn xa_r5w_dot4(pa: Val, ca: Val, pb: Val, cb: Val, acc: Val) -> Val {
    xa_be_wasm_asm(
        acc,
        lget(pa),
        i32(ca),
        xa_obj_wasm_simd(17),
        xa_obj_wasm_simd(186),
        lget(pb),
        i32(cb),
        xa_obj_wasm_simd(17),
        xa_obj_wasm_simd(186),
        xa_obj_wasm_simd(174)
    )
}

/// Store one IDCT 4-col half output lane k: hi-p=nil stores to t_k (18+k), hi-p=t narrows (t_k, hi_k) to r_k (10+k).
// local
fn xa_r5w_idct_st(hi_p: Val, shift: Val, k: Val, tloc: Val, op_sign: Val, sloc: Val, a: Val) -> Val {
    if al_truthy(&(hi_p)) {
        xa_be_wasm_asm(
            a,
            lget((18 + k)),
            lget(tloc),
            lget(sloc),
            xa_obj_wasm_simd(op_sign),
            i32(shift),
            xa_obj_wasm_simd(172),
            xa_obj_wasm_simd(133),
            lset((10 + k))
        )
    } else {
        xa_be_wasm_asm(
            a,
            lget(tloc),
            lget(sloc),
            xa_obj_wasm_simd(op_sign),
            i32(shift),
            xa_obj_wasm_simd(172),
            lset((18 + k))
        )
    }
}

/// Emit one 4-col IDCT half (hi-p=nil stores 8 i32x4 into t0..t7; hi-p=t narrows (t_k, hi_k) into r0..r7).
/// Locals: r0..r7 at base (10..17), t0..t7 at tmp (18..25), e0..e7 at 26..33, p0..p3 at 34..37.
// local
fn xa_r5w_idct_half(hi_p: Val, bias: Val, shift: Val, acc: Val) -> Val {
    let shf = if al_truthy(&(hi_p)) {
        vec![8, 9, 24, 25, 10, 11, 26, 27, 12, 13, 28, 29, 14, 15, 30, 31]
    } else {
        vec![0, 1, 16, 17, 2, 3, 18, 19, 4, 5, 20, 21, 6, 7, 22, 23]
    };
    let a0 = xa_be_wasm_asm(
        acc,
        lget(10),
        lget(14),
        xa_r5w_shuf(shf),
        lset(34),
        lget(12),
        lget(16),
        xa_r5w_shuf(shf),
        lset(35),
        lget(17),
        lget(15),
        xa_r5w_shuf(shf),
        lset(36),
        lget(13),
        lget(11),
        xa_r5w_shuf(shf),
        lset(37),
        lget(34),
        i32(xa_r5w_p16(8192, 8192)),
        xa_obj_wasm_simd(17),
        xa_obj_wasm_simd(186),
        lset(30),
        lget(34),
        i32(xa_r5w_p16(8192, -8192)),
        xa_obj_wasm_simd(17),
        xa_obj_wasm_simd(186),
        lset(31),
        lget(35),
        i32(xa_r5w_p16(4433, -10704)),
        xa_obj_wasm_simd(17),
        xa_obj_wasm_simd(186),
        lset(32),
        lget(35),
        i32(xa_r5w_p16(10703, 4433)),
        xa_obj_wasm_simd(17),
        xa_obj_wasm_simd(186),
        lset(33),
        lget(30),
        lget(33),
        xa_obj_wasm_simd(174),
        i32(bias),
        xa_obj_wasm_simd(17),
        xa_obj_wasm_simd(174),
        lset(26),
        lget(30),
        lget(33),
        xa_obj_wasm_simd(177),
        i32(bias),
        xa_obj_wasm_simd(17),
        xa_obj_wasm_simd(174),
        lset(27),
        lget(31),
        lget(32),
        xa_obj_wasm_simd(174),
        i32(bias),
        xa_obj_wasm_simd(17),
        xa_obj_wasm_simd(174),
        lset(28),
        lget(31),
        lget(32),
        xa_obj_wasm_simd(177),
        i32(bias),
        xa_obj_wasm_simd(17),
        xa_obj_wasm_simd(174),
        lset(29),
        xa_r5w_dot4(36, xa_r5w_p16(-11363, 9633), 37, xa_r5w_p16(-6436, 2260)),
        lset(30),
        xa_r5w_dot4(36, xa_r5w_p16(9633, 2261), 37, xa_r5w_p16(-11362, 6437)),
        lset(31),
        xa_r5w_dot4(36, xa_r5w_p16(-6436, -11362), 37, xa_r5w_p16(-2259, 9633)),
        lset(32),
        xa_r5w_dot4(36, xa_r5w_p16(2260, 6437), 37, xa_r5w_p16(9633, 11363)),
        lset(33)
    );
    xa_r5w_idct_st(hi_p, shift, 7, 26, 177, 33, xa_r5w_idct_st(hi_p, shift, 6, 28, 177, 32, xa_r5w_idct_st(hi_p, shift, 5, 29, 177, 31, xa_r5w_idct_st(hi_p, shift, 4, 27, 177, 30, xa_r5w_idct_st(hi_p, shift, 3, 27, 174, 30, xa_r5w_idct_st(hi_p, shift, 2, 29, 174, 31, xa_r5w_idct_st(hi_p, shift, 1, 28, 174, 32, xa_r5w_idct_st(hi_p, shift, 0, 26, 174, 33, a0))))))))
}

/// Load 8 i64 coefficients of row `r` from `[cp + r*64]`, OR (cv+1024) into local 8, pack 8 i16s into local (10+r).
// local
fn xa_r5w_idct_ld_row(r: Val, c: Val, acc: Val) -> Val {
    if (c >= 8) {
        acc
    } else {
        xa_r5w_idct_ld_row(r, al_wrap((c + 1)), xa_be_wasm_asm(
            acc,
            lget(6),
            mem(41, 3, al_wrap((al_wrap((al_wrap((r * 8)) + c)) * 8))),
            ltee(9),
            i64(1024),
            op(124),
            lget(8),
            op(132),
            lset(8),
            lget(9),
            op(167),
            xa_obj_wasm_simd_bytes(26, vec![c])
        ))
    }
}

/// Load all 8 rows of i64 coefficients into v128 locals 10..17 with single-pass [-1024, 1023] range accumulator.
// local
fn xa_r5w_idct_ld_all(r: Val, acc: Val) -> Val {
    if (r >= 8) {
        acc
    } else {
        xa_r5w_idct_ld_all(al_wrap((r + 1)), xa_be_wasm_asm(
            xa_r5w_idct_ld_row(r, 0, xa_be_wasm_asm(acc, i32(0), xa_obj_wasm_simd(17))),
            lset((10 + r))
        ))
    }
}

/// Store 8 rows of 8 clamped u8 pixels from v128 locals 10..17 into [dp + r * stride_b].
// local
fn xa_r5w_idct_st_all(r: Val, acc: Val) -> Val {
    if (r >= 8) {
        acc
    } else {
        xa_r5w_idct_st_all(al_wrap((r + 1)), xa_be_wasm_asm(
            acc,
            lget(4),
            lget((10 + r)),
            i32(128),
            xa_obj_wasm_simd(16),
            xa_obj_wasm_simd(142),
            ltee(18),
            lget(18),
            xa_obj_wasm_simd(102),
            xa_r5w_vst_lane(91, 0, 0),
            lget(4),
            lget(5),
            op(106),
            lset(4)
        ))
    }
}

/// Emit SIMD128 `rt_r5_idct8x8_hw(dp, stride4, cp, mode) -> 1` (returns 0 if any |c| > 1023).
// local
fn xa_r5w_idct8x8_rec() -> Val {
    let body = xa_be_wasm_asm(
        None,
        xa_r5w_wrap(0, 4),
        xa_r5w_wrap(1, 5),
        xa_r5w_wrap(2, 6),
        lget(5),
        i32(2),
        op(116),
        lset(5),
        i64(0),
        lset(8),
        xa_r5w_idct_ld_all(0),
        lget(8),
        i64(-2048),
        op(131),
        op(80),
        if_(126),
        xa_r5w_idct_half(None, 1024, 11),
        xa_r5w_idct_half(true, 1024, 11),
        xa_r5w_tr8x8_i16(10, 18),
        xa_r5w_idct_half(None, 131072, 18),
        xa_r5w_idct_half(true, 131072, 18),
        xa_r5w_tr8x8_i16(10, 18),
        xa_r5w_idct_st_all(0),
        i64(1),
        else_(),
        i64(0),
        end()
    );
    vec![
        "rt_r5_idct8x8_hw",
        xa_r5w_rep(4, 126, None),
        vec![126],
        xa_r5w_rep(4, 127, xa_r5w_rep(2, 126, xa_r5w_rep(28, 123, None))),
        body
    ]
}

/// Store one FDCT 4-col half output lane k: hi-p=nil stores to t_k (26+k), hi-p=t narrows (t_k, hi_k) to r_k (18+k).
// local
fn xa_r5w_fdct_st(hi_p: Val, k: Val, a: Val) -> Val {
    if al_truthy(&(hi_p)) {
        xa_be_wasm_asm(a, lset(42), lget((26 + k)), lget(42), xa_obj_wasm_simd(133), lset((18 + k)))
    } else {
        xa_be_wasm_asm(a, lset((26 + k)))
    }
}

/// Emit one 4-col FDCT half on v128 locals 18..25 (hi-p=nil -> t0..t7 at 26..33; hi-p=t -> narrow into 18..25).
/// Scratch: b0..b3 at 34..37 (t10,t13,t11,t12 / t4..t7), p0..p3 at 38..41.
// local
fn xa_r5w_fdct_half(hi_p: Val, p2: Val, acc: Val) -> Val {
    let shf = if al_truthy(&(hi_p)) {
        vec![8, 9, 24, 25, 10, 11, 26, 27, 12, 13, 28, 29, 14, 15, 30, 31]
    } else {
        vec![0, 1, 16, 17, 2, 3, 18, 19, 4, 5, 20, 21, 6, 7, 22, 23]
    };
    let bias = (if al_truthy(&(p2)) { 16384 } else { 1024 });
    let sh = (if al_truthy(&(p2)) { 15 } else { 11 });
    let a0 = xa_be_wasm_asm(
        acc,
        lget(18),
        lget(25),
        xa_obj_wasm_simd(142),
        lset(34),
        lget(19),
        lget(24),
        xa_obj_wasm_simd(142),
        lset(35),
        lget(20),
        lget(23),
        xa_obj_wasm_simd(142),
        lset(36),
        lget(21),
        lget(22),
        xa_obj_wasm_simd(142),
        lset(37),
        lget(18),
        lget(25),
        xa_obj_wasm_simd(145),
        lset(38),
        lget(19),
        lget(24),
        xa_obj_wasm_simd(145),
        lset(39),
        lget(20),
        lget(23),
        xa_obj_wasm_simd(145),
        lset(40),
        lget(21),
        lget(22),
        xa_obj_wasm_simd(145),
        lset(41),
        lget(41),
        lget(40),
        xa_r5w_shuf(shf),
        lset(42),
        lget(39),
        lget(38),
        xa_r5w_shuf(shf),
        lset(39),
        lget(42),
        lset(38),
        lget(34),
        lget(37),
        xa_obj_wasm_simd(142),
        lget(35),
        lget(36),
        xa_obj_wasm_simd(142),
        xa_r5w_shuf(shf),
        lset(40),
        lget(35),
        lget(36),
        xa_obj_wasm_simd(145),
        lget(34),
        lget(37),
        xa_obj_wasm_simd(145),
        xa_r5w_shuf(shf),
        lset(41)
    );
    let a1 = xa_r5w_fdct_st(hi_p, 0, if al_truthy(&(p2)) {
        xa_be_wasm_asm(
            a0,
            lget(40),
            i32(xa_r5w_p16(1, 1)),
            xa_obj_wasm_simd(17),
            xa_obj_wasm_simd(186),
            i32(2),
            xa_obj_wasm_simd(17),
            xa_obj_wasm_simd(174),
            i32(2),
            xa_obj_wasm_simd(172)
        )
    } else {
        xa_be_wasm_asm(
            a0,
            lget(40),
            i32(xa_r5w_p16(1, 1)),
            xa_obj_wasm_simd(17),
            xa_obj_wasm_simd(186),
            i32(2),
            xa_obj_wasm_simd(171)
        )
    });
    let a2 = xa_r5w_fdct_st(hi_p, 4, if al_truthy(&(p2)) {
        xa_be_wasm_asm(
            a1,
            lget(40),
            i32(xa_r5w_p16(1, -1)),
            xa_obj_wasm_simd(17),
            xa_obj_wasm_simd(186),
            i32(2),
            xa_obj_wasm_simd(17),
            xa_obj_wasm_simd(174),
            i32(2),
            xa_obj_wasm_simd(172)
        )
    } else {
        xa_be_wasm_asm(
            a1,
            lget(40),
            i32(xa_r5w_p16(1, -1)),
            xa_obj_wasm_simd(17),
            xa_obj_wasm_simd(186),
            i32(2),
            xa_obj_wasm_simd(171)
        )
    });
    let a3 = xa_r5w_fdct_st(hi_p, 2, xa_be_wasm_asm(
        a2,
        lget(41),
        i32(xa_r5w_p16(4433, 10703)),
        xa_obj_wasm_simd(17),
        xa_obj_wasm_simd(186),
        i32(bias),
        xa_obj_wasm_simd(17),
        xa_obj_wasm_simd(174),
        i32(sh),
        xa_obj_wasm_simd(172)
    ));
    let a4 = xa_r5w_fdct_st(hi_p, 6, xa_be_wasm_asm(
        a3,
        lget(41),
        i32(xa_r5w_p16(-10704, 4433)),
        xa_obj_wasm_simd(17),
        xa_obj_wasm_simd(186),
        i32(bias),
        xa_obj_wasm_simd(17),
        xa_obj_wasm_simd(174),
        i32(sh),
        xa_obj_wasm_simd(172)
    ));
    let a5 = xa_r5w_fdct_st(hi_p, 7, xa_be_wasm_asm(
        a4,
        xa_r5w_dot4(38, xa_r5w_p16(-11363, 9633), 39, xa_r5w_p16(-6436, 2260)),
        i32(bias),
        xa_obj_wasm_simd(17),
        xa_obj_wasm_simd(174),
        i32(sh),
        xa_obj_wasm_simd(172)
    ));
    let a6 = xa_r5w_fdct_st(hi_p, 5, xa_be_wasm_asm(
        a5,
        xa_r5w_dot4(38, xa_r5w_p16(9633, 2261), 39, xa_r5w_p16(-11362, 6437)),
        i32(bias),
        xa_obj_wasm_simd(17),
        xa_obj_wasm_simd(174),
        i32(sh),
        xa_obj_wasm_simd(172)
    ));
    let a7 = xa_r5w_fdct_st(hi_p, 3, xa_be_wasm_asm(
        a6,
        xa_r5w_dot4(38, xa_r5w_p16(-6436, -11362), 39, xa_r5w_p16(-2259, 9633)),
        i32(bias),
        xa_obj_wasm_simd(17),
        xa_obj_wasm_simd(174),
        i32(sh),
        xa_obj_wasm_simd(172)
    ));
    xa_r5w_fdct_st(hi_p, 1, xa_be_wasm_asm(
        a7,
        xa_r5w_dot4(38, xa_r5w_p16(2260, 6437), 39, xa_r5w_p16(9633, 11363)),
        i32(bias),
        xa_obj_wasm_simd(17),
        xa_obj_wasm_simd(174),
        i32(sh),
        xa_obj_wasm_simd(172)
    ))
}

/// Load 8 rows of 8 u8s - 128 from [sp + r*stride] into v128 locals 18..25.
// local
fn xa_r5w_fdct_ld_all(r: Val, acc: Val) -> Val {
    if (r >= 8) {
        acc
    } else {
        xa_r5w_fdct_ld_all(al_wrap((r + 1)), xa_be_wasm_asm(
            acc,
            lget(8),
            xa_r5w_vld64z(0),
            xa_obj_wasm_simd(137),
            i32(128),
            xa_obj_wasm_simd(16),
            xa_obj_wasm_simd(145),
            lset((18 + r)),
            lget(8),
            lget(9),
            op(106),
            lset(8)
        ))
    }
}

/// Quantize + zigzag scatter 8 lanes (c=0..7) of current row `v42` at row index `local 12`.
/// Uses divide-free 24-bit reciprocal table at `local 11` (`rtab`); updates `local 13` (`lnz`).
// local
fn xa_r5w_fdct_quant_cols(c: Val, acc: Val) -> Val {
    if (c >= 8) {
        acc
    } else {
        xa_r5w_fdct_quant_cols(al_wrap((c + 1)), xa_be_wasm_asm(
            acc,
            lget(42),
            xa_obj_wasm_simd_bytes(24, vec![c]),
            ltee(14),
            i32(31),
            op(117),
            ltee(16),
            lget(14),
            op(115),
            lget(16),
            op(107),
            lset(14),
            lget(10),
            lget(12),
            i32(3),
            op(116),
            i32(c),
            op(106),
            i32(3),
            op(116),
            op(106),
            mem(40, 2, 0),
            lset(15),
            lget(14),
            lget(15),
            i32(2),
            op(116),
            op(106),
            i32(3),
            op(118),
            op(173),
            lget(11),
            lget(15),
            i32(2),
            op(116),
            op(106),
            mem(53, 2, 0),
            op(126),
            i64(24),
            op(136),
            lset(17),
            lget(16),
            if_(64),
            i64(0),
            lget(17),
            op(125),
            lset(17),
            end(),
            lget(12),
            i32(c),
            op(106),
            ltee(15),
            i32(7),
            op(76),
            if_(127),
            lget(15),
            lget(15),
            i32(1),
            op(106),
            op(108),
            i32(1),
            op(118),
            lget(15),
            i32(1),
            op(113),
            if_(127),
            lget(12),
            else_(),
            i32(c),
            end(),
            op(106),
            else_(),
            i32(14),
            lget(15),
            op(107),
            lset(14),
            i32(64),
            lget(14),
            i32(1),
            op(106),
            lget(14),
            i32(2),
            op(106),
            op(108),
            i32(1),
            op(118),
            op(107),
            lget(15),
            i32(1),
            op(113),
            if_(127),
            lget(12),
            else_(),
            i32(c),
            end(),
            lget(15),
            i32(7),
            op(107),
            op(107),
            op(106),
            end(),
            lset(14),
            lget(7),
            lget(14),
            i32(3),
            op(116),
            op(106),
            lget(17),
            mem(55, 3, 0),
            lget(17),
            i64(0),
            op(82),
            lget(14),
            lget(13),
            op(74),
            op(113),
            if_(64),
            lget(14),
            lset(13),
            end()
        ))
    }
}

/// Emit SIMD128 `rt_r5_fdct8x8_hw(wsp, coff, sp, stride, qp, rtab) -> 1`.
// local
fn xa_r5w_fdct8x8_rec() -> Val {
    let body = xa_be_wasm_asm(
        None,
        xa_r5w_wrap(0, 6),
        xa_r5w_wrap(1, 7),
        xa_r5w_wrap(2, 8),
        xa_r5w_wrap(3, 9),
        xa_r5w_wrap(4, 10),
        xa_r5w_wrap(5, 11),
        lget(6),
        lget(7),
        i32(3),
        op(116),
        op(106),
        lset(7),
        xa_r5w_fdct_ld_all(0),
        xa_r5w_tr8x8_i16(18, 26),
        xa_r5w_fdct_half(None, None),
        xa_r5w_fdct_half(true, None),
        xa_r5w_tr8x8_i16(18, 26),
        xa_r5w_fdct_half(None, true),
        xa_r5w_fdct_half(true, true),
        i32(0),
        lset(12),
        i32(0),
        lset(13),
        xa_obj_wasm_loop(64),
        lget(12),
        op(69),
        if_(123),
        lget(18),
        else_(),
        lget(12),
        i32(1),
        op(70),
        if_(123),
        lget(19),
        else_(),
        lget(12),
        i32(2),
        op(70),
        if_(123),
        lget(20),
        else_(),
        lget(12),
        i32(3),
        op(70),
        if_(123),
        lget(21),
        else_(),
        lget(12),
        i32(4),
        op(70),
        if_(123),
        lget(22),
        else_(),
        lget(12),
        i32(5),
        op(70),
        if_(123),
        lget(23),
        else_(),
        lget(12),
        i32(6),
        op(70),
        if_(123),
        lget(24),
        else_(),
        lget(25),
        end(),
        end(),
        end(),
        end(),
        end(),
        end(),
        end(),
        lset(42),
        xa_r5w_fdct_quant_cols(0),
        lget(12),
        i32(1),
        op(106),
        ltee(12),
        i32(8),
        op(72),
        xa_obj_wasm_br_if(0),
        end(),
        lget(6),
        lget(13),
        op(173),
        mem(55, 3, 0),
        i64(1)
    );
    vec![
        "rt_r5_fdct8x8_hw",
        xa_r5w_rep(6, 126, None),
        vec![126],
        xa_r5w_rep(11, 127, xa_r5w_rep(1, 126, xa_r5w_rep(25, 123, None))),
        body
    ]
}

/// Push unsigned byte |a - b| of two v128 locals onto Wasm stack.
// local
fn xa_r5w_lpf_adiff(a: Val, b: Val, acc: Val) -> Val {
    xa_be_wasm_asm(
        acc,
        lget(a),
        lget(b),
        xa_obj_wasm_simd(115),
        lget(b),
        lget(a),
        xa_obj_wasm_simd(115),
        xa_obj_wasm_simd(80)
    )
}

/// Apply signed saturating delta dloc to u8 v128 local rloc via XOR 0x80 (local 29): add-p -> add_sat_s else sub_sat_s.
// local
fn xa_r5w_lpf_apply(rloc: Val, dloc: Val, add_p: Val, acc: Val) -> Val {
    xa_be_wasm_asm(
        acc,
        lget(rloc),
        lget(29),
        xa_obj_wasm_simd(81),
        lget(dloc),
        xa_obj_wasm_simd((if al_truthy(&(add_p)) { 111 } else { 114 })),
        lget(29),
        xa_obj_wasm_simd(81),
        lset(rloc)
    )
}

/// Compute MB delta (a_nh_lo/hi in 30/31, 63 in 32) * fac + 63 >> 7 -> narrow_s into local 27.
// local
fn xa_r5w_lpf_mb_delta(fac: Val, acc: Val) -> Val {
    xa_be_wasm_asm(
        acc,
        lget(30),
        i32(fac),
        xa_obj_wasm_simd(16),
        xa_obj_wasm_simd(149),
        lget(32),
        xa_obj_wasm_simd(142),
        i32(7),
        xa_obj_wasm_simd(140),
        lget(31),
        i32(fac),
        xa_obj_wasm_simd(16),
        xa_obj_wasm_simd(149),
        lget(32),
        xa_obj_wasm_simd(142),
        i32(7),
        xa_obj_wasm_simd(140),
        xa_obj_wasm_simd(101),
        lset(27)
    )
}

/// Emit 8x8 u8 in-register transpose on v128 locals 14..21 (p3..q3) using scratch 22..25.
// local
fn xa_r5w_lpf_tr8x8(acc: Val) -> Val {
    let lo8 = vec![0, 16, 1, 17, 2, 18, 3, 19, 4, 20, 5, 21, 6, 22, 7, 23];
    let lo16 = vec![0, 1, 16, 17, 2, 3, 18, 19, 4, 5, 20, 21, 6, 7, 22, 23];
    let hi16 = vec![8, 9, 24, 25, 10, 11, 26, 27, 12, 13, 28, 29, 14, 15, 30, 31];
    let lo32 = vec![0, 1, 2, 3, 16, 17, 18, 19, 4, 5, 6, 7, 20, 21, 22, 23];
    let hi32 = vec![8, 9, 10, 11, 24, 25, 26, 27, 12, 13, 14, 15, 28, 29, 30, 31];
    let hi64 = vec![8, 9, 10, 11, 12, 13, 14, 15, 8, 9, 10, 11, 12, 13, 14, 15];
    xa_be_wasm_asm(
        acc,
        lget(14),
        lget(15),
        xa_r5w_shuf(lo8),
        lset(22),
        lget(16),
        lget(17),
        xa_r5w_shuf(lo8),
        lset(23),
        lget(18),
        lget(19),
        xa_r5w_shuf(lo8),
        lset(24),
        lget(20),
        lget(21),
        xa_r5w_shuf(lo8),
        lset(25),
        lget(22),
        lget(23),
        xa_r5w_shuf(lo16),
        lset(14),
        lget(22),
        lget(23),
        xa_r5w_shuf(hi16),
        lset(15),
        lget(24),
        lget(25),
        xa_r5w_shuf(lo16),
        lset(16),
        lget(24),
        lget(25),
        xa_r5w_shuf(hi16),
        lset(17),
        lget(14),
        lget(16),
        xa_r5w_shuf(lo32),
        lset(22),
        lget(14),
        lget(16),
        xa_r5w_shuf(hi32),
        lset(23),
        lget(15),
        lget(17),
        xa_r5w_shuf(lo32),
        lset(24),
        lget(15),
        lget(17),
        xa_r5w_shuf(hi32),
        lset(25),
        lget(22),
        lset(14),
        lget(22),
        lget(22),
        xa_r5w_shuf(hi64),
        lset(15),
        lget(23),
        lset(16),
        lget(23),
        lget(23),
        xa_r5w_shuf(hi64),
        lset(17),
        lget(24),
        lset(18),
        lget(24),
        lget(24),
        xa_r5w_shuf(hi64),
        lset(19),
        lget(25),
        lset(20),
        lget(25),
        lget(25),
        xa_r5w_shuf(hi64),
        lset(21)
    )
}

/// Mask upper 8 bytes of v128 local 25 (fmask) when eight-only or when local 7 == 8.
// local
fn xa_r5w_lpf_mask8(eight_only: Val, acc: Val) -> Val {
    if al_truthy(&(eight_only)) {
        xa_be_wasm_asm(
            acc,
            lget(25),
            xa_r5w_vconst(vec![255, 255, 255, 255, 255, 255, 255, 255, 0, 0, 0, 0, 0, 0, 0, 0]),
            xa_obj_wasm_simd(78),
            lset(25)
        )
    } else {
        xa_be_wasm_asm(
            acc,
            lget(7),
            i32(8),
            op(70),
            if_(64),
            lget(25),
            xa_r5w_vconst(vec![255, 255, 255, 255, 255, 255, 255, 255, 0, 0, 0, 0, 0, 0, 0, 0]),
            xa_obj_wasm_simd(78),
            lset(25),
            end()
        )
    }
}

/// Emit v128.load64_zero when ld64-p else v128.load.
// local
fn xa_r5w_vld_sel(ld64_p: Val, acc: Val) -> Val {
    if al_truthy(&(ld64_p)) {
        xa_r5w_vld64z(0, acc)
    } else {
        xa_r5w_vld(0, acc)
    }
}

/// Emit v128.store64_lane 0 when st64-p else v128.store.
// local
fn xa_r5w_vst_sel(st64_p: Val, acc: Val) -> Val {
    if al_truthy(&(st64_p)) {
        xa_r5w_vst_lane(91, 0, 0, acc)
    } else {
        xa_r5w_vst(0, acc)
    }
}

/// Core SIMD128 VP8 normal filter on v128 locals 14..21 (p3..q3).
/// Inputs: i32 locals 7=cnt, 8=thresh2, 9=lim, 10=hev, 11=is_mb.
/// Sets i32 local 12 = any_filtered (0/1), local 13 = nonhev_any (0/1).
// local
fn xa_r5w_lpf_core(eight_only: Val, acc: Val) -> Val {
    xa_be_wasm_asm(
        acc,
        i32(0),
        xa_obj_wasm_simd(17),
        lset(28),
        i32(128),
        xa_obj_wasm_simd(15),
        lset(29),
        xa_r5w_lpf_adiff(16, 17),
        xa_r5w_lpf_adiff(18, 19),
        xa_obj_wasm_simd(121),
        ltee(22),
        lget(10),
        xa_obj_wasm_simd(15),
        xa_obj_wasm_simd(115),
        lget(28),
        xa_obj_wasm_simd(35),
        xa_obj_wasm_simd(77),
        lset(24),
        lget(22),
        xa_r5w_lpf_adiff(15, 16),
        xa_obj_wasm_simd(121),
        xa_r5w_lpf_adiff(19, 20),
        xa_obj_wasm_simd(121),
        xa_r5w_lpf_adiff(14, 15),
        xa_obj_wasm_simd(121),
        xa_r5w_lpf_adiff(20, 21),
        xa_obj_wasm_simd(121),
        lget(9),
        xa_obj_wasm_simd(15),
        xa_obj_wasm_simd(115),
        lget(28),
        xa_obj_wasm_simd(35),
        lset(25),
        xa_r5w_lpf_adiff(17, 18),
        lset(22),
        xa_r5w_lpf_adiff(16, 19),
        lset(23),
        lget(8),
        i32(1),
        op(106),
        xa_obj_wasm_simd(16),
        ltee(26),
        lget(22),
        xa_obj_wasm_simd(137),
        i32(2),
        xa_obj_wasm_simd(139),
        lget(23),
        xa_obj_wasm_simd(137),
        xa_obj_wasm_simd(142),
        xa_obj_wasm_simd(49),
        lget(26),
        lget(22),
        xa_obj_wasm_simd(138),
        i32(2),
        xa_obj_wasm_simd(139),
        lget(23),
        xa_obj_wasm_simd(138),
        xa_obj_wasm_simd(142),
        xa_obj_wasm_simd(49),
        xa_obj_wasm_simd(101),
        lget(25),
        xa_obj_wasm_simd(78),
        lset(25),
        xa_r5w_lpf_mask8(eight_only),
        lget(25),
        xa_obj_wasm_simd(83),
        ltee(12),
        if_(64),
        lget(25),
        lget(24),
        xa_obj_wasm_simd(79),
        ltee(26),
        xa_obj_wasm_simd(83),
        lset(13),
        lget(18),
        xa_obj_wasm_simd(137),
        lget(17),
        xa_obj_wasm_simd(137),
        xa_obj_wasm_simd(145),
        i32(3),
        xa_obj_wasm_simd(16),
        xa_obj_wasm_simd(149),
        lset(30),
        lget(18),
        xa_obj_wasm_simd(138),
        lget(17),
        xa_obj_wasm_simd(138),
        xa_obj_wasm_simd(145),
        i32(3),
        xa_obj_wasm_simd(16),
        xa_obj_wasm_simd(149),
        lset(31),
        lget(16),
        lget(29),
        xa_obj_wasm_simd(81),
        lget(19),
        lget(29),
        xa_obj_wasm_simd(81),
        xa_obj_wasm_simd(114),
        lset(27),
        lget(30),
        lget(27),
        xa_obj_wasm_simd(135),
        xa_obj_wasm_simd(142),
        lget(31),
        lget(27),
        xa_obj_wasm_simd(136),
        xa_obj_wasm_simd(142),
        xa_obj_wasm_simd(101),
        lget(25),
        xa_obj_wasm_simd(78),
        ltee(27),
        i32(4),
        xa_obj_wasm_simd(15),
        xa_obj_wasm_simd(111),
        i32(3),
        xa_obj_wasm_simd(108),
        lset(22),
        lget(27),
        i32(3),
        xa_obj_wasm_simd(15),
        xa_obj_wasm_simd(111),
        i32(3),
        xa_obj_wasm_simd(108),
        lset(23),
        lget(11),
        if_(64),
        lget(27),
        lget(24),
        xa_obj_wasm_simd(79),
        ltee(27),
        xa_obj_wasm_simd(135),
        lset(30),
        lget(27),
        xa_obj_wasm_simd(136),
        lset(31),
        i32(63),
        xa_obj_wasm_simd(16),
        lset(32),
        xa_r5w_lpf_mb_delta(27),
        lget(23),
        lget(27),
        lget(24),
        xa_obj_wasm_simd(82),
        lset(33),
        xa_r5w_lpf_apply(17, 33, true),
        lget(22),
        lget(27),
        lget(24),
        xa_obj_wasm_simd(82),
        lset(33),
        xa_r5w_lpf_apply(18, 33, None),
        lget(13),
        if_(64),
        xa_r5w_lpf_mb_delta(18),
        xa_r5w_lpf_apply(16, 27, true),
        xa_r5w_lpf_apply(19, 27, None),
        xa_r5w_lpf_mb_delta(9),
        xa_r5w_lpf_apply(15, 27, true),
        xa_r5w_lpf_apply(20, 27, None),
        end(),
        else_(),
        lget(30),
        lget(31),
        xa_obj_wasm_simd(101),
        lget(26),
        xa_obj_wasm_simd(78),
        ltee(27),
        i32(4),
        xa_obj_wasm_simd(15),
        xa_obj_wasm_simd(111),
        i32(3),
        xa_obj_wasm_simd(108),
        lset(32),
        lget(27),
        i32(3),
        xa_obj_wasm_simd(15),
        xa_obj_wasm_simd(111),
        i32(3),
        xa_obj_wasm_simd(108),
        lset(33),
        lget(23),
        lget(33),
        lget(24),
        xa_obj_wasm_simd(82),
        lset(27),
        xa_r5w_lpf_apply(17, 27, true),
        lget(22),
        lget(32),
        lget(24),
        xa_obj_wasm_simd(82),
        lset(27),
        xa_r5w_lpf_apply(18, 27, None),
        lget(13),
        if_(64),
        lget(32),
        xa_obj_wasm_simd(135),
        i32(1),
        xa_obj_wasm_simd(16),
        xa_obj_wasm_simd(142),
        i32(1),
        xa_obj_wasm_simd(140),
        lget(32),
        xa_obj_wasm_simd(136),
        i32(1),
        xa_obj_wasm_simd(16),
        xa_obj_wasm_simd(142),
        i32(1),
        xa_obj_wasm_simd(140),
        xa_obj_wasm_simd(101),
        lset(27),
        xa_r5w_lpf_apply(16, 27, true),
        xa_r5w_lpf_apply(19, 27, None),
        end(),
        end(),
        end()
    )
}

/// Load 8 rows of 16B (or 8B when ld64-p) at [ptr=local 4] advancing by stride (local 6) into v128 locals 14..21.
// local
fn xa_r5w_lpf_ld8(r: Val, ld64_p: Val, acc: Val) -> Val {
    if (r >= 8) {
        acc
    } else {
        xa_r5w_lpf_ld8(al_wrap((r + 1)), ld64_p, xa_be_wasm_asm(
            acc,
            lget(4),
            xa_r5w_vld_sel(ld64_p),
            lset((14 + r)),
            lget(4),
            lget(6),
            op(106),
            lset(4)
        ))
    }
}

/// Store 8 transposed V-chunk rows from v128 locals 14..21 into [local 4 + r*stride]: kind 0=2B, 1=4B, 2=6B.
// local
fn xa_r5w_lpf_vst8(r: Val, kind: Val, acc: Val) -> Val {
    if (r >= 8) {
        acc
    } else {
        xa_r5w_lpf_vst8(al_wrap((r + 1)), kind, (if (kind == 0) { xa_be_wasm_asm(
            acc,
            lget(4),
            i32(1),
            op(107),
            lget((14 + r)),
            xa_obj_wasm_simd_bytes(29, vec![0]),
            i64(24),
            op(136),
            op(167),
            mem(59, 0, 0),
            lget(4),
            lget(6),
            op(106),
            lset(4)
        ) } else { (if (kind == 1) { xa_be_wasm_asm(
            acc,
            lget(4),
            i32(2),
            op(107),
            lget((14 + r)),
            xa_obj_wasm_simd_bytes(29, vec![0]),
            i64(16),
            op(136),
            op(167),
            mem(54, 0, 0),
            lget(4),
            lget(6),
            op(106),
            lset(4)
        ) } else { xa_be_wasm_asm(
            acc,
            lget(4),
            i32(3),
            op(107),
            lget((14 + r)),
            xa_obj_wasm_simd_bytes(29, vec![0]),
            i64(8),
            op(136),
            op(167),
            mem(54, 0, 0),
            lget(4),
            i32(1),
            op(106),
            lget((14 + r)),
            xa_obj_wasm_simd_bytes(29, vec![0]),
            i64(40),
            op(136),
            op(167),
            mem(59, 0, 0),
            lget(4),
            lget(6),
            op(106),
            lset(4)
        ) }) }))
    }
}

/// Store one H-16 or H-8 LPF row v into [local 4].
// local
fn xa_r5w_lpf_hst1(st64_p: Val, v: Val, acc: Val) -> Val {
    xa_be_wasm_asm(acc, lget(4), lget(v), xa_r5w_vst_sel(st64_p))
}

/// Emit H-16 or H-8 store (st64-p=nil -> v128.store; st64-p=t -> v128.store64_lane 0) for p2..q2 respecting HEV/inner.
// local
fn xa_r5w_lpf_hst(st64_p: Val, acc: Val) -> Val {
    xa_be_wasm_asm(
        acc,
        lget(5),
        lget(6),
        i32(3),
        op(108),
        op(107),
        lset(4),
        lget(13),
        if_(64),
        lget(11),
        if_(64),
        xa_r5w_lpf_hst1(st64_p, 15),
        end(),
        lget(4),
        lget(6),
        op(106),
        lset(4),
        xa_r5w_lpf_hst1(st64_p, 16),
        lget(4),
        lget(6),
        op(106),
        lset(4),
        xa_r5w_lpf_hst1(st64_p, 17),
        lget(4),
        lget(6),
        op(106),
        lset(4),
        xa_r5w_lpf_hst1(st64_p, 18),
        lget(4),
        lget(6),
        op(106),
        lset(4),
        xa_r5w_lpf_hst1(st64_p, 19),
        lget(4),
        lget(6),
        op(106),
        lset(4),
        lget(11),
        if_(64),
        xa_r5w_lpf_hst1(st64_p, 20),
        end(),
        else_(),
        lget(4),
        lget(6),
        i32(2),
        op(108),
        op(106),
        lset(4),
        xa_r5w_lpf_hst1(st64_p, 17),
        lget(4),
        lget(6),
        op(106),
        lset(4),
        xa_r5w_lpf_hst1(st64_p, 18),
        end()
    )
}

/// Emit SIMD128 `rt_r5_vp8_lpf_hw(mcm, dp, stride, blh) -> cnt` (full H-16/H-8/V-16/V-8 MB & inner).
// local
fn xa_r5w_vp8_lpf_rec() -> Val {
    let body = xa_be_wasm_asm(
        None,
        xa_r5w_wrap(0, 4),
        xa_r5w_wrap(1, 5),
        xa_r5w_wrap(2, 6),
        xa_r5w_wrap(3, 8),
        lget(4),
        i32(4),
        op(118),
        i32(255),
        op(113),
        lset(7),
        lget(4),
        i32(15),
        op(113),
        ltee(4),
        i32(2),
        op(72),
        lset(11),
        lget(8),
        i32(255),
        op(113),
        lset(10),
        lget(8),
        i32(8),
        op(118),
        i32(255),
        op(113),
        lset(9),
        lget(8),
        i32(16),
        op(118),
        i32(255),
        op(113),
        i32(1),
        op(116),
        i32(1),
        op(106),
        lset(8),
        lget(4),
        i32(1),
        op(113),
        op(69),
        if_(64),
        lget(5),
        lget(6),
        i32(2),
        op(116),
        op(107),
        lset(4),
        lget(7),
        i32(16),
        op(70),
        if_(64),
        xa_r5w_lpf_ld8(0, None),
        else_(),
        xa_r5w_lpf_ld8(0, true),
        end(),
        xa_r5w_lpf_core(None),
        lget(12),
        if_(64),
        lget(7),
        i32(16),
        op(70),
        if_(64),
        xa_r5w_lpf_hst(None),
        else_(),
        xa_r5w_lpf_hst(true),
        end(),
        end(),
        else_(),
        lget(7),
        i32(3),
        op(118),
        op(173),
        lset(0),
        xa_obj_wasm_loop(64),
        lget(5),
        i32(4),
        op(107),
        lset(4),
        xa_r5w_lpf_ld8(0, true),
        xa_r5w_lpf_tr8x8(),
        xa_r5w_lpf_core(true),
        lget(12),
        if_(64),
        xa_r5w_lpf_tr8x8(),
        lget(5),
        lset(4),
        lget(13),
        if_(64),
        lget(11),
        if_(64),
        xa_r5w_lpf_vst8(0, 2),
        else_(),
        xa_r5w_lpf_vst8(0, 1),
        end(),
        else_(),
        xa_r5w_lpf_vst8(0, 0),
        end(),
        end(),
        lget(5),
        lget(6),
        i32(3),
        op(116),
        op(106),
        lset(5),
        lget(0),
        i64(1),
        op(125),
        ltee(0),
        i64(0),
        op(82),
        xa_obj_wasm_br_if(0),
        end(),
        end(),
        lget(7),
        op(173)
    );
    vec![
        "rt_r5_vp8_lpf_hw",
        xa_r5w_rep(4, 126, None),
        vec![126],
        xa_r5w_rep(10, 127, xa_r5w_rep(20, 123, None)),
        body
    ]
}

/// Dispatch Wasm32 SIMD128 R5 media leaf routines by name (never called when --wasm-no-simd is active).
pub fn xa_be_wasm_r5_media_leaf_rec(nm: Val) -> Val {
    if (nm == "rt_r5_png_unfilter_hw") {
        xa_r5w_png_unfilter_rec()
    } else if (nm == "rt_r5_vp8l_xform_hw") {
        xa_r5w_vp8l_xform_rec()
    } else if (nm == "rt_r5_idct8x8_hw") {
        xa_r5w_idct8x8_rec()
    } else if (nm == "rt_r5_fdct8x8_hw") {
        xa_r5w_fdct8x8_rec()
    } else if (nm == "rt_r5_vp8_lpf_hw") {
        xa_r5w_vp8_lpf_rec()
    } else {
        None
    }
}

