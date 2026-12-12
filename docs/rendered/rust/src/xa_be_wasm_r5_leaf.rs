// [Alien pure view (rust) | 60 fns, 0 structs | 0 effectful]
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

/// Emit exact 2-byte (bpp==2), 3-byte (bpp==3), or 4-byte (bpp==4) store of i32 local `vloc` to [dp=local 6].
/// Params/locals: 6=dp, 7=rp, 8=pp, 9=rb, 10=bpp, 11=done, vloc=pixel i32.
// local
fn xa_r5w_png_st_px(vloc: Val, acc: Val) -> Val {
    xa_be_wasm_asm(
        acc,
        lget(10),
        i32(4),
        op(70),
        if_(64),
        lget(6),
        lget(vloc),
        op(54),
        xa_obj_wasm_uleb(0),
        xa_obj_wasm_uleb(0),
        else_(),
        lget(6),
        lget(vloc),
        op(59),
        xa_obj_wasm_uleb(0),
        xa_obj_wasm_uleb(0),
        lget(10),
        i32(3),
        op(70),
        if_(64),
        lget(6),
        lget(vloc),
        i32(16),
        op(118),
        op(58),
        xa_obj_wasm_uleb(0),
        xa_obj_wasm_uleb(2),
        end(),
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

/// Emit tight Wasm32 bpp=1 PNG unfilter loops for Sub/FirstPaeth (1/6), Avg (3), FirstRowAvg (5, no pp load), Paeth (4).
/// Uses i32 locals: 5=flt, 6=dp, 7=rp, 8=pp, 9=rb, 11=done, 12=cnt, 22=a, 23=c, 24=b, 25=pa/min, 26=pb, 27=pc, 28=pr.
// local
fn xa_r5w_png_bpp1(acc: Val) -> Val {
    xa_be_wasm_asm(
        acc,
        lget(9),
        i32(0),
        op(74),
        if_(64),
        lget(5),
        i32(1),
        op(70),
        lget(5),
        i32(6),
        op(70),
        op(114),
        if_(64),
        i32(0),
        lset(22),
        lget(9),
        ltee(11),
        lset(12),
        xa_obj_wasm_loop(64),
        lget(6),
        lget(22),
        lget(7),
        mem(45, 0, 0),
        op(106),
        i32(255),
        op(113),
        ltee(22),
        mem(58, 0, 0),
        xa_r5w_add32(6, 1),
        xa_r5w_add32(7, 1),
        lget(12),
        i32(1),
        op(107),
        ltee(12),
        i32(0),
        op(74),
        xa_obj_wasm_br_if(0),
        end(),
        else_(),
        lget(5),
        i32(3),
        op(70),
        if_(64),
        i32(0),
        lset(22),
        lget(9),
        ltee(11),
        lset(12),
        xa_obj_wasm_loop(64),
        lget(6),
        lget(22),
        lget(8),
        mem(45, 0, 0),
        op(106),
        i32(1),
        op(118),
        lget(7),
        mem(45, 0, 0),
        op(106),
        i32(255),
        op(113),
        ltee(22),
        mem(58, 0, 0),
        xa_r5w_add32(6, 1),
        xa_r5w_add32(7, 1),
        xa_r5w_add32(8, 1),
        lget(12),
        i32(1),
        op(107),
        ltee(12),
        i32(0),
        op(74),
        xa_obj_wasm_br_if(0),
        end(),
        else_(),
        lget(5),
        i32(5),
        op(70),
        if_(64),
        i32(0),
        lset(22),
        lget(9),
        ltee(11),
        lset(12),
        xa_obj_wasm_loop(64),
        lget(6),
        lget(22),
        i32(1),
        op(118),
        lget(7),
        mem(45, 0, 0),
        op(106),
        i32(255),
        op(113),
        ltee(22),
        mem(58, 0, 0),
        xa_r5w_add32(6, 1),
        xa_r5w_add32(7, 1),
        lget(12),
        i32(1),
        op(107),
        ltee(12),
        i32(0),
        op(74),
        xa_obj_wasm_br_if(0),
        end(),
        else_(),
        lget(5),
        i32(4),
        op(70),
        if_(64),
        i32(0),
        lset(22),
        i32(0),
        lset(23),
        lget(9),
        ltee(11),
        lset(12),
        xa_obj_wasm_loop(64),
        lget(8),
        mem(45, 0, 0),
        ltee(24),
        lget(23),
        op(107),
        ltee(25),
        lget(22),
        lget(23),
        op(107),
        ltee(26),
        op(106),
        lset(27),
        lget(25),
        i32(0),
        op(72),
        if_(64),
        i32(0),
        lget(25),
        op(107),
        lset(25),
        end(),
        lget(26),
        i32(0),
        op(72),
        if_(64),
        i32(0),
        lget(26),
        op(107),
        lset(26),
        end(),
        lget(27),
        i32(0),
        op(72),
        if_(64),
        i32(0),
        lget(27),
        op(107),
        lset(27),
        end(),
        lget(22),
        lset(28),
        lget(26),
        lget(25),
        op(72),
        if_(64),
        lget(26),
        lset(25),
        lget(24),
        lset(28),
        end(),
        lget(27),
        lget(25),
        op(72),
        if_(64),
        lget(23),
        lset(28),
        end(),
        lget(6),
        lget(28),
        lget(7),
        mem(45, 0, 0),
        op(106),
        i32(255),
        op(113),
        ltee(22),
        mem(58, 0, 0),
        lget(24),
        lset(23),
        xa_r5w_add32(6, 1),
        xa_r5w_add32(7, 1),
        xa_r5w_add32(8, 1),
        lget(12),
        i32(1),
        op(107),
        ltee(12),
        i32(0),
        op(74),
        xa_obj_wasm_br_if(0),
        end(),
        end(),
        end(),
        end(),
        end(),
        end()
    )
}

/// Emit SIMD128 `rt_r5_png_unfilter_hw(fbm, dp, rp, pp, rb) -> done`.
/// Accelerates Up (16B/iter across all bpp), bpp=1 tight loops, and bpp in {2, 3, 4} SIMD loops.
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
        lget(10),
        i32(1),
        op(70),
        if_(64),
        xa_r5w_png_bpp1(),
        else_(),
        lget(9),
        i32(4),
        op(79),
        lget(10),
        i32(2),
        op(70),
        lget(10),
        i32(3),
        op(70),
        op(114),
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
        end(),
        lget(11),
        op(173)
    );
    vec![
        "rt_r5_png_unfilter_hw",
        xa_r5w_rep(5, 126, None),
        vec![126],
        xa_r5w_rep(8, 127, xa_r5w_rep(9, 123, xa_r5w_rep(7, 127, None))),
        body
    ]
}

/// Emit SIMD128 VP8L serial modes 5, 6, 10 (exact floor ~avgr_u(~a,~b)) and 12, 13 (exact ClampAddSubtract Full/Half).
/// Locals: 4=op, 5=dp, 6=pp, 7=px, 8=done, 9=cnt, 10=v_ff/v_L, 11=v_L/v_TL, 12=v_T, 13=v_TR/v_df, 14=v_tmp.
// local
fn xa_r5w_vp8l_ext(acc: Val) -> Val {
    xa_be_wasm_asm(
        acc,
        lget(4),
        i32(5),
        op(70),
        if_(64),
        i32(-1),
        xa_obj_wasm_simd(15),
        lset(10),
        lget(5),
        i32(4),
        op(107),
        xa_r5w_vld32z(0),
        lset(11),
        lget(7),
        ltee(8),
        lset(9),
        xa_obj_wasm_loop(64),
        lget(5),
        lget(11),
        lget(10),
        xa_obj_wasm_simd(81),
        lget(6),
        xa_r5w_vld32z(8),
        lget(10),
        xa_obj_wasm_simd(81),
        xa_obj_wasm_simd(123),
        lget(6),
        xa_r5w_vld32z(4),
        lget(10),
        xa_obj_wasm_simd(81),
        xa_obj_wasm_simd(123),
        lget(10),
        xa_obj_wasm_simd(81),
        lget(5),
        xa_r5w_vld32z(0),
        xa_obj_wasm_simd(110),
        ltee(11),
        xa_r5w_vst_lane(90, 0, 0),
        xa_r5w_add32(5, 4),
        xa_r5w_add32(6, 4),
        lget(9),
        i32(1),
        op(107),
        ltee(9),
        i32(0),
        op(74),
        xa_obj_wasm_br_if(0),
        end(),
        else_(),
        lget(4),
        i32(6),
        op(70),
        if_(64),
        i32(-1),
        xa_obj_wasm_simd(15),
        lset(10),
        lget(5),
        i32(4),
        op(107),
        xa_r5w_vld32z(0),
        lset(11),
        lget(7),
        ltee(8),
        lset(9),
        xa_obj_wasm_loop(64),
        lget(5),
        lget(11),
        lget(10),
        xa_obj_wasm_simd(81),
        lget(6),
        xa_r5w_vld32z(0),
        lget(10),
        xa_obj_wasm_simd(81),
        xa_obj_wasm_simd(123),
        lget(10),
        xa_obj_wasm_simd(81),
        lget(5),
        xa_r5w_vld32z(0),
        xa_obj_wasm_simd(110),
        ltee(11),
        xa_r5w_vst_lane(90, 0, 0),
        xa_r5w_add32(5, 4),
        xa_r5w_add32(6, 4),
        lget(9),
        i32(1),
        op(107),
        ltee(9),
        i32(0),
        op(74),
        xa_obj_wasm_br_if(0),
        end(),
        else_(),
        lget(4),
        i32(10),
        op(70),
        if_(64),
        i32(-1),
        xa_obj_wasm_simd(15),
        lset(10),
        lget(5),
        i32(4),
        op(107),
        xa_r5w_vld32z(0),
        lset(11),
        lget(7),
        ltee(8),
        lset(9),
        xa_obj_wasm_loop(64),
        lget(5),
        lget(11),
        lget(10),
        xa_obj_wasm_simd(81),
        lget(6),
        xa_r5w_vld32z(0),
        lget(10),
        xa_obj_wasm_simd(81),
        xa_obj_wasm_simd(123),
        lget(6),
        xa_r5w_vld32z(4),
        lget(10),
        xa_obj_wasm_simd(81),
        lget(6),
        xa_r5w_vld32z(8),
        lget(10),
        xa_obj_wasm_simd(81),
        xa_obj_wasm_simd(123),
        xa_obj_wasm_simd(123),
        lget(10),
        xa_obj_wasm_simd(81),
        lget(5),
        xa_r5w_vld32z(0),
        xa_obj_wasm_simd(110),
        ltee(11),
        xa_r5w_vst_lane(90, 0, 0),
        xa_r5w_add32(5, 4),
        xa_r5w_add32(6, 4),
        lget(9),
        i32(1),
        op(107),
        ltee(9),
        i32(0),
        op(74),
        xa_obj_wasm_br_if(0),
        end(),
        else_(),
        lget(4),
        i32(12),
        op(70),
        if_(64),
        lget(5),
        i32(4),
        op(107),
        xa_r5w_vld32z(0),
        lset(11),
        lget(7),
        ltee(8),
        lset(9),
        xa_obj_wasm_loop(64),
        lget(5),
        lget(11),
        xa_obj_wasm_simd(137),
        lget(6),
        xa_r5w_vld32z(4),
        xa_obj_wasm_simd(137),
        xa_obj_wasm_simd(142),
        lget(6),
        xa_r5w_vld32z(0),
        xa_obj_wasm_simd(137),
        xa_obj_wasm_simd(145),
        ltee(12),
        lget(12),
        xa_obj_wasm_simd(102),
        lget(5),
        xa_r5w_vld32z(0),
        xa_obj_wasm_simd(110),
        ltee(11),
        xa_r5w_vst_lane(90, 0, 0),
        xa_r5w_add32(5, 4),
        xa_r5w_add32(6, 4),
        lget(9),
        i32(1),
        op(107),
        ltee(9),
        i32(0),
        op(74),
        xa_obj_wasm_br_if(0),
        end(),
        else_(),
        lget(4),
        i32(13),
        op(70),
        if_(64),
        lget(5),
        i32(4),
        op(107),
        xa_r5w_vld32z(0),
        lset(11),
        lget(7),
        ltee(8),
        lset(9),
        xa_obj_wasm_loop(64),
        lget(11),
        xa_obj_wasm_simd(137),
        lget(6),
        xa_r5w_vld32z(4),
        xa_obj_wasm_simd(137),
        xa_obj_wasm_simd(142),
        i32(1),
        xa_obj_wasm_simd(141),
        ltee(12),
        lget(6),
        xa_r5w_vld32z(0),
        xa_obj_wasm_simd(137),
        xa_obj_wasm_simd(145),
        ltee(13),
        lget(13),
        i32(15),
        xa_obj_wasm_simd(141),
        xa_obj_wasm_simd(142),
        i32(1),
        xa_obj_wasm_simd(140),
        lget(12),
        xa_obj_wasm_simd(142),
        lset(14),
        lget(5),
        lget(14),
        lget(14),
        xa_obj_wasm_simd(102),
        lget(5),
        xa_r5w_vld32z(0),
        xa_obj_wasm_simd(110),
        ltee(11),
        xa_r5w_vst_lane(90, 0, 0),
        xa_r5w_add32(5, 4),
        xa_r5w_add32(6, 4),
        lget(9),
        i32(1),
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
        end()
    )
}

/// Emit SIMD128 `rt_r5_vp8l_xform_hw(opm, dp, pp, px) -> done`.
/// Accelerates op 0, parallel ops 2/3/4/8/9 (4px/iter), and serial ops 5/6/10/12/13.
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
        i32(14),
        op(70),
        if_(64),
        lget(7),
        i32(4),
        op(79),
        if_(64),
        lget(6),
        op(44),
        op(0),
        op(0),
        i32(65535),
        op(113),
        xa_obj_wasm_simd(17),
        lset(10),
        lget(6),
        op(44),
        op(0),
        op(1),
        i32(65535),
        op(113),
        xa_obj_wasm_simd(17),
        lset(11),
        lget(6),
        op(44),
        op(0),
        op(2),
        i32(65535),
        op(113),
        xa_obj_wasm_simd(17),
        lset(12),
        i32(16711680),
        xa_obj_wasm_simd(17),
        lset(13),
        i32(255),
        xa_obj_wasm_simd(17),
        lset(14),
        lget(7),
        i32(-4),
        op(113),
        ltee(8),
        lset(9),
        xa_obj_wasm_loop(64),
        lget(5),
        xa_r5w_vld(0),
        ltee(15),
        i32(8),
        xa_obj_wasm_simd(140),
        ltee(16),
        lget(10),
        xa_obj_wasm_simd(149),
        i32(5),
        xa_obj_wasm_simd(140),
        i32(16),
        xa_obj_wasm_simd(171),
        lget(13),
        xa_obj_wasm_simd(78),
        lget(15),
        xa_obj_wasm_simd(110),
        lset(15),
        lget(5),
        lget(15),
        lget(16),
        lget(11),
        xa_obj_wasm_simd(149),
        i32(5),
        xa_obj_wasm_simd(140),
        lget(15),
        i32(8),
        xa_obj_wasm_simd(139),
        i32(8),
        xa_obj_wasm_simd(140),
        i32(16),
        xa_obj_wasm_simd(173),
        lget(12),
        xa_obj_wasm_simd(149),
        i32(5),
        xa_obj_wasm_simd(140),
        xa_obj_wasm_simd(142),
        lget(14),
        xa_obj_wasm_simd(78),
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
        else_(),
        xa_r5w_vp8l_ext(),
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
        xa_r5w_rep(6, 127, xa_r5w_rep(7, 123, None)),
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

/// True when any instruction in `insts[i..n)` is an `f64` `l.loadx` (candidates for SIMD128 f64x2 pre-loop).
// local
fn xa_be_wasm_blk_has_f64_loadx_p(insts: Val, i: Val, n: Val) -> Val {
    if (i >= n) {
        None
    } else {
        let ins = xa_air_v_inst_at(insts, i);
        let ds = xa_air_inst_dsts(ins);
        if ((xa_air_inst_op(ins).to_string() == "l.loadx") &&
            pairp(ds) &&
            (xa_air_v_dst_type(head(ds)).to_string() == "f64")) {
            true
        } else {
            xa_be_wasm_blk_has_f64_loadx_p(insts, al_wrap((i + 1)), n)
        }
    }
}

/// True when any block in `blks[bi..nb)` contains an `f64` `l.loadx`.
pub fn xa_be_wasm_fn_has_f64_loadx_p(blks: Val, bi: Val, nb: Val) -> Val {
    if (bi >= nb) {
        None
    } else {
        let insts = xa_air_blk_insts(xa_air_v_blk_at(blks, bi));
        if al_truthy(&(xa_be_wasm_blk_has_f64_loadx_p(insts, 0, xa_air_v_ninsts(insts)))) {
            true
        } else {
            xa_be_wasm_fn_has_f64_loadx_p(blks, al_wrap((bi + 1)), nb)
        }
    }
}

/// True when block named `bnm` in `blks[0..nb)` is a 0-param, 0-inst block returning `(var iv-nm)` directly.
// local
fn xa_be_wasm_f64x2_ret_iv_blk_p(blks: Val, i: Val, nb: Val, bnm: Val, iv_nm: Val) -> Val {
    if (i >= nb) {
        None
    } else {
        let b = xa_air_v_blk_at(blks, i);
        if (xa_air_blk_name(b).to_string() == bnm) {
            let tm = xa_air_blk_term(b);
            (
                xa_air_blk_params(b).is_none() &&
                (
                    (xa_air_v_ninsts(xa_air_blk_insts(b)) == 0) &&
                    (
                        (!tm.is_none()) &&
                        (
                            (xa_air_term_op(tm).to_string() == "ret") &&
                            (
                                (xa_list_len(xa_air_term_args(tm)) == 1) &&
                                (
                                    al_eq(xa_air_v_op_tag(head(xa_air_term_args(tm))), sym("var")) &&
                                    (xa_air_v_op_arg1(head(xa_air_term_args(tm))).to_string() == iv_nm)
                                )
                            )
                        )
                    )
                )
            )
        } else {
            xa_be_wasm_f64x2_ret_iv_blk_p(blks, al_wrap((i + 1)), nb, bnm, iv_nm)
        }
    }
}

/// True when `ins` matches `(= (d f64) (l.loadx (type f64) base iv (i 1) (i off)))` with `iv` matching `iv-nm` and `base` in `bm`.
// local
fn xa_be_wasm_f64x2_ld_p(ins: Val, iv_nm: Val, bm: Val, tiv32: Val) -> Val {
    let op = xa_air_inst_op(ins).to_string();
    let as_ = xa_air_inst_args(ins);
    let ds = xa_air_inst_dsts(ins);
    if ((op == "l.loadx") &&
        pairp(ds) &&
        (xa_air_v_dst_type(head(ds)).to_string() == "f64") &&
        (xa_list_len(as_) == 5) &&
        al_eq(xa_air_v_op_tag(nth(1, as_)), sym("var")) &&
        al_eq(xa_air_v_op_tag(nth(2, as_)), sym("var")) &&
        ((xa_air_v_op_arg1(nth(2, as_))).to_string() == iv_nm) &&
        al_eq(xa_air_v_op_tag(nth(3, as_)), sym("imm-i")) &&
        (xa_air_v_op_arg1(nth(3, as_)) == 1) &&
        al_eq(xa_air_v_op_tag(nth(4, as_)), sym("imm-i")) &&
        (xa_air_v_op_arg1(nth(4, as_)) >= 0) &&
        (xa_air_v_op_arg1(nth(4, as_)) <= 4294967295)) {
        let bnm = (xa_air_v_op_arg1(nth(1, as_))).to_string();
        let bloc = bm.get(bnm);
        if (bloc.is_none() || ((!tiv32.is_none()) && (bloc == tiv32))) {
            None
        } else {
            vec![xa_air_v_dst_name(head(ds)).to_string(), bloc, xa_air_v_op_arg1(nth(4, as_))]
        }
    } else {
        None
    }
}

/// True when `ins` matches `(= (d f64) (l.fsub (var src-nm) (var rhs)))` returning `(dst-nm . rhs-op)`.
// local
fn xa_be_wasm_f64x2_sub_p(ins: Val, src_nm: Val) -> Val {
    let as_ = xa_air_inst_args(ins);
    let ds = xa_air_inst_dsts(ins);
    if ((xa_air_inst_op(ins).to_string() == "l.fsub") &&
        pairp(ds) &&
        (xa_list_len(as_) == 2) &&
        al_eq(xa_air_v_op_tag(nth(0, as_)), sym("var")) &&
        ((xa_air_v_op_arg1(nth(0, as_))).to_string() == src_nm) &&
        al_eq(xa_air_v_op_tag(nth(1, as_)), sym("var"))) {
        cons(xa_air_v_dst_name(head(ds)).to_string(), nth(1, as_))
    } else {
        None
    }
}

/// True when `ins` matches `(= (d f64) (l.fmul (var v) (var v)))` returning `dst-nm`.
// local
fn xa_be_wasm_f64x2_sq_p(ins: Val, vnm: Val) -> Val {
    let as_ = xa_air_inst_args(ins);
    let ds = xa_air_inst_dsts(ins);
    if ((xa_air_inst_op(ins).to_string() == "l.fmul") &&
        pairp(ds) &&
        (xa_list_len(as_) == 2) &&
        al_eq(xa_air_v_op_tag(nth(0, as_)), sym("var")) &&
        ((xa_air_v_op_arg1(nth(0, as_))).to_string() == vnm) &&
        al_eq(xa_air_v_op_tag(nth(1, as_)), sym("var")) &&
        ((xa_air_v_op_arg1(nth(1, as_))).to_string() == vnm)) {
        xa_air_v_dst_name(head(ds)).to_string()
    } else {
        None
    }
}

/// Verify `b2`'s `jump b0` args: `iv-nm` receives `step-dst`, and every other `b0` param is passed unchanged to itself.
// local
fn xa_be_wasm_f64x2_b2_args_ok_p(bps: Val, jargs: Val, iv_nm: Val, step_dst: Val) -> Val {
    if (bps.is_none() && jargs.is_none()) {
        true
    } else if (bps.is_none() || jargs.is_none()) {
        None
    } else {
        let pnm = xa_air_v_param_name(head(bps)).to_string();
        let a = head(jargs);
        let want = (if (pnm == iv_nm) { step_dst } else { pnm });
        if (al_eq(xa_air_v_op_tag(a), sym("var")) && (xa_air_v_op_arg1(a).to_string() == want)) {
            xa_be_wasm_f64x2_b2_args_ok_p(tail(bps), tail(jargs), iv_nm, step_dst)
        } else {
            None
        }
    }
}

/// True when variable name `vnm` is not defined by any instruction in `insts[i..n)`.
// local
fn xa_be_wasm_f64x2_not_def_in_p(vnm: Val, insts: Val, i: Val, n: Val) -> Val {
    if (i >= n) {
        true
    } else {
        let ds = xa_air_inst_dsts(xa_air_v_inst_at(insts, i));
        if (pairp(ds) && (xa_air_v_dst_name(head(ds)).to_string() == vnm)) {
            None
        } else {
            xa_be_wasm_f64x2_not_def_in_p(vnm, insts, al_wrap((i + 1)), n)
        }
    }
}

/// True when `op` is a loop-invariant variable (not `iv-nm` and not defined in `b0`, `b1`, or `b2`).
// local
fn xa_be_wasm_f64x2_inv_var_p(op: Val, iv_nm: Val, i0: Val, n0: Val, i1: Val, n1: Val, i2: Val, n2: Val) -> Val {
    if (!(al_eq(xa_air_v_op_tag(op), sym("var")))) {
        None
    } else {
        let nm = xa_air_v_op_arg1(op).to_string();
        if (!(nm == iv_nm)) {
            if al_truthy(&(xa_be_wasm_f64x2_not_def_in_p(nm, i0, 0, n0))) {
                if al_truthy(&(xa_be_wasm_f64x2_not_def_in_p(nm, i1, 0, n1))) {
                    xa_be_wasm_f64x2_not_def_in_p(nm, i2, 0, n2)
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

/// Match canonical 3-block read-only early-exit 2D f64 distance search loop `bi..bi+2` safe for f64x2 SIMD128 pre-loop.
/// Returns `(list iv-loc end-op bx-loc by-loc off xi-op yi-op thr-op dir-ret)` or nil.
pub fn xa_be_wasm_f64x2_match_dist(blks: Val, bi: Val, le: Val, iv_sym: Val, bm: Val, fx: Val) -> Val {
    if ((!(al_wrap((le - bi)) == 2)) || iv_sym.is_none() || bm.is_none()) {
        None
    } else {
        let iv_nm = iv_sym.to_string();
        let iv_loc = fx.get("loc").get(iv_nm);
        let iv_slot = fx.get("slots").get(iv_nm);
        let b0 = xa_air_v_blk_at(blks, bi);
        let b1 = xa_air_v_blk_at(blks, al_wrap((bi + 1)));
        let b2 = xa_air_v_blk_at(blks, al_wrap((bi + 2)));
        let i0 = xa_air_blk_insts(b0);
        let n0 = xa_air_v_ninsts(i0);
        let i1 = xa_air_blk_insts(b1);
        let n1 = xa_air_v_ninsts(i1);
        let i2 = xa_air_blk_insts(b2);
        let n2 = xa_air_v_ninsts(i2);
        let t0 = xa_air_blk_term(b0);
        let t1 = xa_air_blk_term(b1);
        let t2 = xa_air_blk_term(b2);
        if (iv_loc.is_none() ||
            (!iv_slot.is_none()) ||
            (n0 < 2) ||
            (n0 > 3) ||
            (!(n1 == 8)) ||
            (n2 < 1) ||
            (n2 > 2) ||
            (!xa_air_blk_params(b1).is_none()) ||
            (!xa_air_blk_params(b2).is_none()) ||
            (!(xa_air_term_op(t0).to_string() == "br")) ||
            (!(xa_list_len(xa_air_term_args(t0)) == 3)) ||
            (!(xa_air_term_op(t1).to_string() == "br")) ||
            (!(xa_list_len(xa_air_term_args(t1)) == 3)) ||
            (!(xa_air_term_op(t2).to_string() == "jump")) ||
            (!(xa_list_len(xa_air_term_args(t2)) == 1))) {
            None
        } else {
            let in00 = xa_air_v_inst_at(i0, 0);
            let ivb_ok = (
                (xa_air_inst_op(in00).to_string() == "l.val.bits") &&
                (
                    al_eq(xa_air_v_op_tag(nth(0, xa_air_inst_args(in00))), sym("var")) &&
                    ((xa_air_v_op_arg1(nth(0, xa_air_inst_args(in00)))).to_string() == iv_nm)
                )
            );
            let ivb_nm = if al_truthy(&(ivb_ok)) {
                xa_air_v_dst_name(head(xa_air_inst_dsts(in00))).to_string()
            } else {
                ""
            };
            let in0c = xa_air_v_inst_at(i0, al_wrap((n0 - 1)));
            let end_r = (if (n0 == 3) { {
                let in01 = xa_air_v_inst_at(i0, 1);
                let eok = (xa_air_inst_op(in01).to_string() == "l.val.bits");
                let enm = if al_truthy(&(eok)) {
                    xa_air_v_dst_name(head(xa_air_inst_dsts(in01))).to_string()
                } else {
                    ""
                };
                if (al_truthy(&(eok)) &&
                    (xa_air_inst_op(in0c).to_string() == "l.lt") &&
                    al_eq(xa_air_v_op_tag(nth(0, xa_air_inst_args(in0c))), sym("var")) &&
                    ((xa_air_v_op_arg1(nth(0, xa_air_inst_args(in0c)))).to_string() == ivb_nm) &&
                    al_eq(xa_air_v_op_tag(nth(1, xa_air_inst_args(in0c))), sym("var")) &&
                    ((xa_air_v_op_arg1(nth(1, xa_air_inst_args(in0c)))).to_string() == enm)) {
                    nth(0, xa_air_inst_args(in01))
                } else {
                    None
                }
            } } else { (if ((xa_air_inst_op(in0c).to_string() == "l.lt") &&
                al_eq(xa_air_v_op_tag(nth(0, xa_air_inst_args(in0c))), sym("var")) &&
                ((xa_air_v_op_arg1(nth(0, xa_air_inst_args(in0c)))).to_string() == ivb_nm) &&
                al_eq(xa_air_v_op_tag(nth(1, xa_air_inst_args(in0c))), sym("imm-i"))) { nth(1, xa_air_inst_args(in0c)) } else { None }) });
            let c0_dst = if (al_truthy(&(ivb_ok)) && pairp(xa_air_inst_dsts(in0c))) {
                xa_air_v_dst_name(head(xa_air_inst_dsts(in0c))).to_string()
            } else {
                ""
            };
            let t0_cond = nth(0, xa_air_term_args(t0));
            let cmp0_ok = if al_truthy(&(ivb_ok)) {
                (
                    (!end_r.is_none()) &&
                    (
                        al_eq(xa_air_v_op_tag(t0_cond), sym("var")) &&
                        (
                            (xa_air_v_op_arg1(t0_cond).to_string() == c0_dst) &&
                            (xa_air_v_op_arg2(nth(1, xa_air_term_args(t0)))).is_none()
                        )
                    )
                )
            } else {
                None
            };
            let end_op = end_r;
            let b0_thn = (xa_air_v_op_arg1(nth(1, xa_air_term_args(t0)))).to_string();
            let b1_els = (xa_air_v_op_arg1(nth(2, xa_air_term_args(t1)))).to_string();
            let b2_tgt = (xa_air_v_op_arg1(nth(0, xa_air_term_args(t2)))).to_string();
            let tiv32 = fx.get("tiv32");
            let ld0 = if al_truthy(&(cmp0_ok)) {
                xa_be_wasm_f64x2_ld_p(xa_air_v_inst_at(i1, 0), ivb_nm, bm, tiv32)
            } else {
                None
            };
            let sub0 = if ld0.is_none() {
                None
            } else {
                xa_be_wasm_f64x2_sub_p(xa_air_v_inst_at(i1, 1), nth(0, ld0))
            };
            let ld1 = if sub0.is_none() {
                None
            } else {
                xa_be_wasm_f64x2_ld_p(xa_air_v_inst_at(i1, 2), ivb_nm, bm, tiv32)
            };
            let sub1 = if ld1.is_none() {
                None
            } else {
                xa_be_wasm_f64x2_sub_p(xa_air_v_inst_at(i1, 3), nth(0, ld1))
            };
            let sq0 = (if sub1.is_none() { None } else { xa_be_wasm_f64x2_sq_p(xa_air_v_inst_at(i1, 4), head(sub0)) });
            let sq1 = (if sq0.is_none() { None } else { xa_be_wasm_f64x2_sq_p(xa_air_v_inst_at(i1, 5), head(sub1)) });
            let in16 = xa_air_v_inst_at(i1, 6);
            let in17 = xa_air_v_inst_at(i1, 7);
            let add_ok = (
                (!sq1.is_none()) &&
                (
                    (xa_air_inst_op(in16).to_string() == "l.fadd") &&
                    (
                        al_eq(xa_air_v_op_tag(nth(0, xa_air_inst_args(in16))), sym("var")) &&
                        (
                            ((xa_air_v_op_arg1(nth(0, xa_air_inst_args(in16)))).to_string() == sq0) &&
                            (
                                al_eq(xa_air_v_op_tag(nth(1, xa_air_inst_args(in16))), sym("var")) &&
                                ((xa_air_v_op_arg1(nth(1, xa_air_inst_args(in16)))).to_string() == sq1)
                            )
                        )
                    )
                )
            );
            let sum_nm = if al_truthy(&(add_ok)) {
                xa_air_v_dst_name(head(xa_air_inst_dsts(in16))).to_string()
            } else {
                ""
            };
            let t1_cond = nth(0, xa_air_term_args(t1));
            let fcmp_ok = if al_truthy(&(add_ok)) {
                (
                    (xa_air_inst_op(in17).to_string() == "l.fcmp") &&
                    (
                        pairp(xa_air_inst_dsts(in17)) &&
                        (
                            (xa_list_len(xa_air_inst_args(in17)) == 3) &&
                            (
                                ((xa_air_v_op_arg1(nth(0, xa_air_inst_args(in17)))).to_string() == "olt") &&
                                (
                                    al_eq(xa_air_v_op_tag(nth(1, xa_air_inst_args(in17))), sym("var")) &&
                                    (
                                        ((xa_air_v_op_arg1(nth(1, xa_air_inst_args(in17)))).to_string() == sum_nm) &&
                                        (
                                            al_eq(xa_air_v_op_tag(nth(2, xa_air_inst_args(in17))), sym("var")) &&
                                            (
                                                al_eq(xa_air_v_op_tag(t1_cond), sym("var")) &&
                                                (
                                                    (xa_air_v_op_arg1(t1_cond).to_string() == xa_air_v_dst_name(head(xa_air_inst_dsts(in17))).to_string()) &&
                                                    (xa_air_v_op_arg2(nth(2, xa_air_term_args(t1)))).is_none()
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
            };
            let in20 = xa_air_v_inst_at(i2, 0);
            let step_ok = (
                (xa_air_inst_op(in20).to_string() == "l.add") &&
                (
                    al_eq(xa_air_v_op_tag(nth(0, xa_air_inst_args(in20))), sym("var")) &&
                    (
                        ((xa_air_v_op_arg1(nth(0, xa_air_inst_args(in20)))).to_string() == ivb_nm) &&
                        (
                            al_eq(xa_air_v_op_tag(nth(1, xa_air_inst_args(in20))), sym("imm-i")) &&
                            (xa_air_v_op_arg1(nth(1, xa_air_inst_args(in20))) == 8)
                        )
                    )
                )
            );
            let step_add_nm = if (al_truthy(&(step_ok)) && pairp(xa_air_inst_dsts(in20))) {
                xa_air_v_dst_name(head(xa_air_inst_dsts(in20))).to_string()
            } else {
                ""
            };
            let step_dst = (if (!al_truthy(&(step_ok))) { None } else { (if (n2 == 1) { step_add_nm } else { {
                let in21 = xa_air_v_inst_at(i2, 1);
                if ((xa_air_inst_op(in21).to_string() == "l.fix.word") &&
                    al_eq(xa_air_v_op_tag(nth(0, xa_air_inst_args(in21))), sym("var")) &&
                    ((xa_air_v_op_arg1(nth(0, xa_air_inst_args(in21)))).to_string() == step_add_nm) &&
                    pairp(xa_air_inst_dsts(in21))) {
                    xa_air_v_dst_name(head(xa_air_inst_dsts(in21))).to_string()
                } else {
                    None
                }
            } }) });
            let b2_jargs = xa_air_v_op_arg2(nth(0, xa_air_term_args(t2)));
            let b2_ok = if (!step_dst.is_none()) {
                xa_be_wasm_f64x2_b2_args_ok_p(xa_air_blk_params(b0), b2_jargs, iv_nm, step_dst)
            } else {
                None
            };
            if (al_truthy(&(fcmp_ok)) &&
                al_truthy(&(b2_ok)) &&
                (b0_thn == xa_air_blk_name(b1).to_string()) &&
                (b1_els == xa_air_blk_name(b2).to_string()) &&
                (b2_tgt == xa_air_blk_name(b0).to_string()) &&
                (nth(2, ld0) == nth(2, ld1)) &&
                al_truthy(&(xa_be_wasm_f64x2_inv_var_p(tail(sub0), iv_nm, i0, n0, i1, n1, i2, n2))) &&
                al_truthy(&(xa_be_wasm_f64x2_inv_var_p(tail(sub1), iv_nm, i0, n0, i1, n1, i2, n2))) &&
                al_truthy(&(xa_be_wasm_f64x2_inv_var_p(nth(2, xa_air_inst_args(in17)), iv_nm, i0, n0, i1, n1, i2, n2))) &&
                (al_eq(xa_air_v_op_tag(end_op), sym("imm-i")) ||
                    al_truthy(&(xa_be_wasm_f64x2_inv_var_p(end_op, iv_nm, i0, n0, i1, n1, i2, n2)))) &&
                (!fx.get("tv3").is_none())) {
                let hit_nm = (xa_air_v_op_arg1(nth(1, xa_air_term_args(t1)))).to_string();
                let dir_ret = if (!al_truthy(&(fx.get("framed")))) {
                    if (!al_truthy(&(fx.get("cold-wrap")))) {
                        if (!al_truthy(&(fx.get("has-hnd")))) {
                            if (al_or(fx.get("nat"), || 0) == 0) {
                                if (fx.get("res") == vec![126]) {
                                    if (xa_air_v_op_arg2(nth(1, xa_air_term_args(t1)))).is_none() {
                                        xa_be_wasm_f64x2_ret_iv_blk_p(blks, 0, fx.get("nb"), hit_nm, iv_nm)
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
                vec![
                    iv_loc,
                    end_op,
                    nth(1, ld0),
                    nth(1, ld1),
                    nth(2, ld0),
                    tail(sub0),
                    tail(sub1),
                    nth(2, xa_air_inst_args(in17)),
                    dir_ret
                ]
            } else {
                None
            }
        }
    }
}

/// Emit `f64x2.lt(dx*dx + dy*dy, tv2)` for two contiguous f64 lanes at `bx+tiv+off` / `by+tiv+off` using `tmp`.
// local
fn xa_be_wasm_f64x2_pair_lt(bx: Val, by: Val, tiv: Val, off: Val, tv0: Val, tv1: Val, tv2: Val, tmp: Val, acc: Val) -> Val {
    let __th_1 = acc;
    let __th_2 = xa_obj_wasm_local_get(bx, __th_1);
    let __th_3 = xa_obj_wasm_local_get(tiv, __th_2);
    let __th_4 = xa_obj_wasm_op(106, __th_3);
    let __th_5 = xa_obj_wasm_simd(0, __th_4);
    let __th_6 = xa_obj_wasm_uleb(3, __th_5);
    let __th_7 = xa_obj_wasm_uleb(off, __th_6);
    let __th_8 = xa_obj_wasm_local_get(tv0, __th_7);
    let __th_9 = xa_obj_wasm_simd(241, __th_8);
    let __th_10 = xa_obj_wasm_local_tee(tmp, __th_9);
    let __th_11 = xa_obj_wasm_local_get(tmp, __th_10);
    let __th_12 = xa_obj_wasm_simd(242, __th_11);
    let __th_13 = xa_obj_wasm_local_get(by, __th_12);
    let __th_14 = xa_obj_wasm_local_get(tiv, __th_13);
    let __th_15 = xa_obj_wasm_op(106, __th_14);
    let __th_16 = xa_obj_wasm_simd(0, __th_15);
    let __th_17 = xa_obj_wasm_uleb(3, __th_16);
    let __th_18 = xa_obj_wasm_uleb(off, __th_17);
    let __th_19 = xa_obj_wasm_local_get(tv1, __th_18);
    let __th_20 = xa_obj_wasm_simd(241, __th_19);
    let __th_21 = xa_obj_wasm_local_tee(tmp, __th_20);
    let __th_22 = xa_obj_wasm_local_get(tmp, __th_21);
    let __th_23 = xa_obj_wasm_simd(242, __th_22);
    let __th_24 = xa_obj_wasm_simd(240, __th_23);
    let __th_25 = xa_obj_wasm_local_get(tv2, __th_24);
    xa_obj_wasm_simd(73, __th_25)
}

/// Emit exact hit-offset exit: `hit = tiv + (((tmsk & 1) == 0) << 3)` -> set `$mvn = 1` + `return`, or `br br-depth`.
// local
fn xa_be_wasm_f64x2_hit_exit(tiv: Val, tmsk: Val, dir_ret: Val, br_depth: Val, acc: Val) -> Val {
    let ah = xa_obj_wasm_op(
        106,
        xa_obj_wasm_op(
            116,
            xa_obj_wasm_i32_const(
                3,
                xa_obj_wasm_op(
                    69,
                    xa_obj_wasm_op(
                        113,
                        xa_obj_wasm_i32_const(1, xa_obj_wasm_local_get(tmsk, xa_obj_wasm_local_get(tiv, acc)))
                    )
                )
            )
        )
    );
    if al_truthy(&(dir_ret)) {
        xa_obj_wasm_op(
            15,
            xa_obj_wasm_global_set(xa_be_wasm_g_mvn(), xa_obj_wasm_i32_const(1, xa_obj_wasm_op(173, ah)))
        )
    } else {
        xa_obj_wasm_br(br_depth, xa_obj_wasm_local_set(tiv, ah))
    }
}

/// Emit hoisted v128-local f64x2 SIMD128 2-wide pre-loop with i64x2.bitmask exact hit index for early-exit 2D search.
pub fn xa_be_wasm_emit_f64x2_dist_preloop(m: Val, fx: Val, mc: Val, acc: Val) -> Val {
    let iv_loc = nth(0, m);
    let end_op = nth(1, m);
    let bx = nth(2, m);
    let by = nth(3, m);
    let off = nth(4, m);
    let xi_op = nth(5, m);
    let yi_op = nth(6, m);
    let thr_op = nth(7, m);
    let dir_ret = nth(8, m);
    let tiv = fx.get("tiv32");
    let tend = fx.get("ti2");
    let tmsk = fx.get("ti");
    let tv0 = fx.get("tv0");
    let tv1 = fx.get("tv1");
    let tv2 = fx.get("tv2");
    let tv3 = fx.get("tv3");
    let r_end = xa_be_wasm_op(end_op, 126, None, fx, mc, acc);
    let g0 = xa_obj_wasm_op(
        88,
        xa_obj_wasm_i64_const(2147483632, xa_obj_wasm_local_tee(fx.get("ta"), head(r_end)))
    );
    let g1 = xa_obj_wasm_op(
        113,
        xa_obj_wasm_op(88, xa_obj_wasm_i64_const(2147483632, xa_obj_wasm_local_get(iv_loc, g0)))
    );
    let a0 = xa_obj_wasm_if(64, g1);
    let a1 = xa_obj_wasm_local_set(tend, xa_obj_wasm_op(167, xa_obj_wasm_local_get(fx.get("ta"), a0)));
    let a2 = xa_obj_wasm_local_set(tiv, xa_obj_wasm_op(167, xa_obj_wasm_local_get(iv_loc, a1)));
    let a2b = xa_obj_wasm_if(
        64,
        xa_obj_wasm_op(
            77,
            xa_obj_wasm_local_get(
                tend,
                xa_obj_wasm_op(106, xa_obj_wasm_i32_const(16, xa_obj_wasm_local_get(tiv, a2)))
            )
        )
    );
    let a2c = xa_obj_wasm_local_set(
        tend,
        xa_obj_wasm_op(107, xa_obj_wasm_i32_const(16, xa_obj_wasm_local_get(tend, a2b)))
    );
    let r_xi = xa_be_wasm_op(xi_op, 124, None, fx, tail(r_end), a2c);
    let a_xi = xa_obj_wasm_local_set(tv0, xa_obj_wasm_simd(20, head(r_xi)));
    let r_yi = xa_be_wasm_op(yi_op, 124, None, fx, tail(r_xi), a_xi);
    let a_yi = xa_obj_wasm_local_set(tv1, xa_obj_wasm_simd(20, head(r_yi)));
    let r_th = xa_be_wasm_op(thr_op, 124, None, fx, tail(r_yi), a_yi);
    let a_th = xa_obj_wasm_local_set(tv2, xa_obj_wasm_simd(20, head(r_th)));
    let a3 = xa_obj_wasm_loop(64, xa_obj_wasm_block(64, a_th));
    let a4 = xa_obj_wasm_br_if(
        1,
        xa_obj_wasm_op(75, xa_obj_wasm_local_get(tend, xa_obj_wasm_local_get(tiv, a3)))
    );
    let a7 = xa_obj_wasm_if(
        64,
        xa_obj_wasm_local_tee(
            tmsk,
            xa_obj_wasm_simd(196, xa_be_wasm_f64x2_pair_lt(bx, by, tiv, off, tv0, tv1, tv2, tv3, a4))
        )
    );
    let a8 = xa_obj_wasm_end(xa_be_wasm_f64x2_hit_exit(tiv, tmsk, dir_ret, 2, a7));
    let a10 = xa_obj_wasm_end(
        xa_obj_wasm_end(
            xa_obj_wasm_br(
                0,
                xa_obj_wasm_local_set(
                    tiv,
                    xa_obj_wasm_op(106, xa_obj_wasm_i32_const(16, xa_obj_wasm_local_get(tiv, a8)))
                )
            )
        )
    );
    let a11 = xa_obj_wasm_end(xa_obj_wasm_end(xa_obj_wasm_local_set(iv_loc, xa_obj_wasm_op(173, xa_obj_wasm_local_get(tiv, a10)))));
    cons(a11, tail(r_th))
}

/// Emit SIMD128 (when `not ns`) or scalar 4x-unrolled unchecked 64-bit word fill loop for `rt_w1x_fill64`.
/// Params: 0=dp, 1=nw, 2=w64, 3=res; Locals: 6=p32 (i32), 7=cnt32 (i32), 8=v (v128 when `not ns`).
// local
fn xa_be_wasm_fill64_loop(ns: Val, acc: Val) -> Val {
    if al_truthy(&(ns)) {
        xa_be_wasm_asm(
            acc,
            lget(7),
            i32(4),
            op(79),
            if_(64),
            xa_obj_wasm_loop(64),
            lget(6),
            lget(2),
            mem(55, 3, 0),
            lget(6),
            lget(2),
            mem(55, 3, 8),
            lget(6),
            lget(2),
            mem(55, 3, 16),
            lget(6),
            lget(2),
            mem(55, 3, 24),
            lget(6),
            i32(32),
            op(106),
            lset(6),
            lget(7),
            i32(4),
            op(107),
            ltee(7),
            i32(4),
            op(79),
            xa_obj_wasm_br_if(0),
            end(),
            end(),
            lget(7),
            if_(64),
            xa_obj_wasm_loop(64),
            lget(6),
            lget(2),
            mem(55, 3, 0),
            lget(6),
            i32(8),
            op(106),
            lset(6),
            lget(7),
            i32(1),
            op(107),
            ltee(7),
            xa_obj_wasm_br_if(0),
            end(),
            end()
        )
    } else {
        xa_be_wasm_asm(
            acc,
            lget(2),
            xa_obj_wasm_simd(18),
            lset(8),
            lget(7),
            i32(4),
            op(79),
            if_(64),
            xa_obj_wasm_loop(64),
            lget(6),
            lget(8),
            xa_r5w_vmem(11, 3, 0),
            lget(6),
            lget(8),
            xa_r5w_vmem(11, 3, 16),
            lget(6),
            i32(32),
            op(106),
            lset(6),
            lget(7),
            i32(4),
            op(107),
            ltee(7),
            i32(4),
            op(79),
            xa_obj_wasm_br_if(0),
            end(),
            end(),
            lget(7),
            i32(2),
            op(79),
            if_(64),
            lget(6),
            lget(8),
            xa_r5w_vmem(11, 3, 0),
            lget(6),
            i32(16),
            op(106),
            lset(6),
            lget(7),
            i32(2),
            op(107),
            lset(7),
            end(),
            lget(7),
            if_(64),
            lget(6),
            lget(2),
            mem(55, 3, 0),
            end()
        )
    }
}

/// Native Wasm32 bulk-memory leaf for `rt_w1x_fill64`: single bounds check, `memory.fill` for 0/-1, and unchecked
/// SIMD128 (or scalar under `--wasm-no-simd`) stores for arbitrary 64-bit words.
pub fn xa_be_wasm_fill64_rec(ns: Val) -> Val {
    let body = xa_be_wasm_asm(
        None,
        lget(1),
        i64(0),
        op(87),
        if_(64),
        i32(1),
        gset(xa_be_wasm_g_mvn()),
        lget(3),
        op(15),
        end(),
        lget(1),
        i64(536870911),
        op(86),
        xa_be_wasm_oob_br(),
        lget(1),
        i64(3),
        op(134),
        ltee(4),
        gget(xa_be_wasm_g_memlim()),
        ltee(5),
        op(86),
        xa_be_wasm_oob_br(),
        lget(0),
        i64(4096),
        op(125),
        lget(5),
        lget(4),
        op(125),
        op(86),
        xa_be_wasm_oob_br(),
        lget(2),
        op(80),
        lget(2),
        i64(-1),
        op(81),
        op(114),
        if_(64),
        lget(0),
        op(167),
        lget(2),
        op(167),
        lget(4),
        op(167),
        mfill(),
        i32(1),
        gset(xa_be_wasm_g_mvn()),
        lget(3),
        op(15),
        end(),
        lget(0),
        op(167),
        lset(6),
        lget(1),
        op(167),
        lset(7),
        xa_be_wasm_fill64_loop(ns),
        i32(1),
        gset(xa_be_wasm_g_mvn()),
        lget(3)
    );
    vec![
        "rt_w1x_fill64",
        vec![126, 126, 126, 126],
        vec![126],
        (if al_truthy(&(ns)) { vec![126, 126, 127, 127] } else { vec![126, 126, 127, 127, 123] }),
        body
    ]
}

/// Bulk-memory Wasm32 overrides for strbuf/string/GC copy routines (replaces per-16B `__wasm_chk16` SIMD copy ladders
/// with single hardware `memory.copy` ops; compatible with default, `--wasm-compact`, and `--wasm-embedded`).
pub fn xa_be_wasm_bulk_rt_overrides() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_w1d_strbuf_reserve",
            vec![vec![sym("sb"), sym("val")], vec![sym("extra"), sym("i64")], vec![sym("unique"), sym("i64")]],
            sym("->"),
            vec![sym("val"), sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("w"), sym("i64"), vec![sym("val->i64"), sym("sb")]]],
                vec![
                    sym("if"),
                    vec![
                        sym("or"),
                        vec![sym("!="), vec![sym("and"), sym("w"), 7], 5],
                        vec![
                            sym("!="),
                            vec![sym("and"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], -5], 248],
                            208
                        ]
                    ],
                    vec![
                        sym("progn"),
                        vec![sym("call"), "rt_w1d_strbuf_err", sym("sb")],
                        vec![sym("ret"), vec![None], 0]
                    ]
                ]
            ],
            vec![
                sym("let*"),
                vec![
                    vec![sym("p"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("val->i64"), sym("sb")]]],
                    vec![sym("n"), sym("i64"), vec![sym("load"), sym("i64"), sym("p"), 3]],
                    vec![sym("cap"), sym("i64"), vec![sym("load"), sym("i64"), sym("p"), 11]],
                    vec![sym("need"), sym("i64"), vec![sym("+"), sym("n"), sym("extra")]]
                ],
                vec![
                    sym("if"),
                    vec![sym("u>"), sym("need"), 268435456],
                    vec![sym("progn"), vec![sym("call-void"), "rt_prim_oob"], vec![sym("ret"), vec![None], 0]]
                ],
                vec![sym("if"), vec![sym("=="), sym("extra"), 0], vec![sym("ret"), sym("sb"), sym("n")]],
                vec![
                    sym("if"),
                    vec![
                        sym("and"),
                        vec![sym("!="), sym("unique"), 0],
                        vec![sym("<="), sym("need"), sym("cap")],
                        vec![sym("!="), vec![sym("call"), "rt_w1d_strbuf_writable", sym("sb")], 0]
                    ],
                    vec![sym("ret"), sym("sb"), sym("n")]
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("next"), sym("i64"), sym("cap")]],
                    vec![
                        sym("while"),
                        vec![sym("<"), sym("next"), sym("need")],
                        vec![
                            sym("set!"),
                            sym("next"),
                            vec![sym("if"), vec![sym(">"), sym("next"), 134217728], 268435456, vec![sym("shl"), sym("next"), 1]]
                        ]
                    ],
                    vec![
                        sym("let"),
                        vec![vec![sym("out"), sym("val"), vec![sym("call"), "rt_w1d_strbuf_alloc", sym("next"), sym("n")]]],
                        vec![
                            sym("if"),
                            vec![sym(">"), sym("n"), 0],
                            vec![
                                sym("memcpy"),
                                vec![sym("i64->ptr"), vec![sym("+"), vec![sym("val->i64"), sym("out")], 19]],
                                vec![sym("i64->ptr"), vec![sym("+"), vec![sym("val->i64"), sym("sb")], 19]],
                                sym("n")
                            ]
                        ],
                        vec![sym("ret"), sym("out"), sym("n")]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1d_strbuf_copy_long",
            vec![
                vec![sym("sb"), sym("val")],
                vec![sym("src_i"), sym("i64")],
                vec![sym("dst_i"), sym("i64")],
                vec![sym("count"), sym("i64")],
                vec![sym("new_n"), sym("i64")]
            ],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("memcpy"),
                vec![sym("i64->ptr"), sym("dst_i")],
                vec![sym("i64->ptr"), sym("src_i")],
                sym("count")
            ],
            vec![
                sym("store"),
                sym("i64"),
                vec![sym("i64->ptr"), vec![sym("val->i64"), sym("sb")]],
                3,
                sym("new_n")
            ],
            vec![sym("ret"), sym("sb")]
        ],
        vec![
            sym("routine"),
            "rt_w1d_strbuf_to_str_slow",
            vec![vec![sym("sb"), sym("val")], vec![sym("n"), sym("i64")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![sym("if"), vec![sym("=="), sym("n"), 0], vec![sym("ret"), vec![sym("data"), "rt_d_empty"]]],
            vec![
                sym("let"),
                vec![vec![sym("out"), sym("val"), vec![sym("call"), "rt_str_alloc_any", sym("n")]]],
                vec![
                    sym("memcpy"),
                    vec![sym("i64->ptr"), vec![sym("+"), vec![sym("val->i64"), sym("out")], 14]],
                    vec![sym("i64->ptr"), vec![sym("+"), vec![sym("val->i64"), sym("sb")], 19]],
                    sym("n")
                ],
                vec![sym("ret"), sym("out")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1d_str_fill_long",
            vec![vec![sym("dst"), sym("i64")], vec![sym("src_i"), sym("i64")], vec![sym("n"), sym("i64")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("memcpy"),
                vec![sym("i64->ptr"), vec![sym("+"), sym("dst"), 16]],
                vec![sym("i64->ptr"), sym("src_i")],
                sym("n")
            ],
            vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("dst"), 2]]]
        ],
        vec![
            sym("routine"),
            "rt_w1s_gc_copy_2gen",
            vec![
                vec![sym("v"), sym("i64")],
                vec![sym("ns"), sym("i64")],
                vec![sym("ne"), sym("i64")],
                vec![sym("os"), sym("i64")],
                vec![sym("oe"), sym("i64")],
                vec![sym("to_slot"), sym("i64")],
                vec![sym("is_maj"), sym("i64")]
            ],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("tg"), sym("i64"), vec![sym("and"), sym("v"), 7]]],
                vec![sym("if"), vec![sym("u>="), vec![sym("-"), sym("tg"), 1], 6], vec![sym("ret"), sym("v")]],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("obj"), sym("i64"), vec![sym("-"), sym("v"), sym("tg")]],
                        vec![
                            sym("nsz"),
                            sym("i64"),
                            vec![
                                sym("if"),
                                vec![sym("and"), vec![sym("!="), sym("ns"), 0], vec![sym("u>"), sym("ne"), sym("ns")]],
                                vec![sym("-"), sym("ne"), sym("ns")],
                                0
                            ]
                        ],
                        vec![
                            sym("osz"),
                            sym("i64"),
                            vec![
                                sym("if"),
                                vec![
                                    sym("and"),
                                    vec![sym("!="), sym("is_maj"), 0],
                                    vec![sym("!="), sym("os"), 0],
                                    vec![sym("u>"), sym("oe"), sym("os")]
                                ],
                                vec![sym("-"), sym("oe"), sym("os")],
                                0
                            ]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![
                            sym("not"),
                            vec![
                                sym("or"),
                                vec![sym("u<"), vec![sym("-"), sym("obj"), sym("os")], sym("osz")],
                                vec![sym("u<"), vec![sym("-"), sym("obj"), sym("ns")], sym("nsz")]
                            ]
                        ],
                        vec![
                            sym("progn"),
                            vec![
                                sym("if"),
                                vec![
                                    sym("and"),
                                    vec![sym("or"), vec![sym("=="), sym("tg"), 2], vec![sym("=="), sym("tg"), 5]],
                                    vec![sym("or"), vec![sym("!="), sym("is_maj"), 0], vec![sym("=="), sym("os"), 0]]
                                ],
                                vec![
                                    sym("if"),
                                    vec![
                                        sym("!="),
                                        vec![
                                            sym("load"),
                                            sym("i64"),
                                            vec![sym("i64->ptr"), vec![sym("+"), vec![sym("tc-load"), sym("base")], 69648]],
                                            0
                                        ],
                                        0
                                    ],
                                    vec![
                                        sym("let"),
                                        vec![vec![sym("hdr"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("obj")], 0]]],
                                        vec![
                                            sym("if"),
                                            vec![
                                                sym("or"),
                                                vec![sym("!="), vec![sym("and"), sym("hdr"), 4], 0],
                                                vec![sym("=="), vec![sym("and"), sym("hdr"), 248], 144]
                                            ],
                                            vec![sym("call-void"), "rt_w1s_sbin_mark", vec![sym("-"), sym("obj"), 16]]
                                        ]
                                    ]
                                ]
                            ],
                            vec![sym("ret"), sym("v")]
                        ]
                    ],
                    vec![
                        sym("let"),
                        vec![vec![sym("hdr"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("obj")], 0]]],
                        vec![
                            sym("if"),
                            vec![sym("!="), vec![sym("and"), sym("hdr"), 1], 0],
                            vec![sym("ret"), vec![sym("or"), vec![sym("-"), sym("hdr"), 1], sym("tg")]]
                        ],
                        vec![
                            sym("let"),
                            vec![vec![sym("totb"), sym("i64"), vec![sym("shr"), sym("hdr"), 8]]],
                            vec![
                                sym("if"),
                                vec![sym("and"), vec![sym("!="), sym("is_maj"), 0], vec![sym("u>="), sym("totb"), 262144]],
                                vec![
                                    sym("let"),
                                    vec![
                                        vec![
                                            sym("lv"),
                                            sym("i64"),
                                            vec![sym("call"), "rt_w1s_los_try_promote", sym("obj"), sym("hdr"), sym("tg"), 1]
                                        ]
                                    ],
                                    vec![sym("if"), vec![sym("!="), sym("lv"), 0], vec![sym("ret"), sym("lv")]]
                                ]
                            ],
                            vec![
                                sym("let*"),
                                vec![
                                    vec![
                                        sym("dst"),
                                        sym("i64"),
                                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("to_slot")], 0]
                                    ],
                                    vec![sym("op"), sym("ptr"), vec![sym("i64->ptr"), sym("obj")]],
                                    vec![sym("dp"), sym("ptr"), vec![sym("i64->ptr"), sym("dst")]]
                                ],
                                vec![
                                    sym("store"),
                                    sym("i64"),
                                    vec![sym("i64->ptr"), sym("to_slot")],
                                    0,
                                    vec![sym("+"), sym("dst"), sym("totb")]
                                ],
                                vec![sym("store"), sym("i64"), sym("dp"), 0, sym("hdr")],
                                vec![
                                    sym("if"),
                                    vec![sym("=="), sym("totb"), 24],
                                    vec![
                                        sym("progn"),
                                        vec![sym("store"), sym("i64"), sym("dp"), 8, vec![sym("load"), sym("i64"), sym("op"), 8]],
                                        vec![sym("store"), sym("i64"), sym("dp"), 16, vec![sym("load"), sym("i64"), sym("op"), 16]]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym("=="), sym("totb"), 16],
                                        vec![sym("store"), sym("i64"), sym("dp"), 8, vec![sym("load"), sym("i64"), sym("op"), 8]],
                                        vec![
                                            sym("if"),
                                            vec![sym("=="), sym("totb"), 32],
                                            vec![
                                                sym("progn"),
                                                vec![sym("store"), sym("i64"), sym("dp"), 8, vec![sym("load"), sym("i64"), sym("op"), 8]],
                                                vec![sym("store"), sym("i64"), sym("dp"), 16, vec![sym("load"), sym("i64"), sym("op"), 16]],
                                                vec![sym("store"), sym("i64"), sym("dp"), 24, vec![sym("load"), sym("i64"), sym("op"), 24]]
                                            ],
                                            vec![
                                                sym("memcpy"),
                                                vec![sym("i64->ptr"), vec![sym("+"), sym("dst"), 8]],
                                                vec![sym("i64->ptr"), vec![sym("+"), sym("obj"), 8]],
                                                vec![sym("-"), sym("totb"), 8]
                                            ]
                                        ]
                                    ]
                                ],
                                vec![sym("store"), sym("i64"), sym("op"), 0, vec![sym("or"), sym("dst"), 1]],
                                vec![sym("ret"), vec![sym("or"), sym("dst"), sym("tg")]]
                            ]
                        ]
                    ]
                ]
            ]
        ]
    ]
}

