# [Alien pure view (python) | 39 fns, 0 structs | 1 effectful]
from __future__ import annotations
# Alien semantics helpers used below
class _AlSym:  # an Alien symbol: interned by name, so == / is / case compare symbols by name (never equal to a string)
    __slots__ = ("name",)
    def __init__(self, name): self.name = name
    def __repr__(self): return self.name
_al_syms = {}
def sym(s): return _al_syms.setdefault(s, _AlSym(s))
class AlienError(RuntimeError): pass
def raise_err(message): raise AlienError(message)
def al_truthy(x): return x is not None and x is not False  # only nil is false (0, "", [] are true)
def al_num_eq(a, b): return type(a) is type(b) and type(a) in (int, float) and a == b  # =: strict numeric equality (bool != int, int != float)
def al_eq(a, b):  # eq: identity (integers by value; bool != int, int != float); returns True or None
    if a is b: return True
    if (a is None or a is False) and (b is None or b is False): return True
    return True if (type(a) is int and type(b) is int and a == b) else None
def al_equal(a, b):  # equal: structural (bool != int, int != float, type-exact dict keys); returns True or None
    if a is b: return True
    if (a is None or a is False) and (b is None or b is False): return True
    if type(a) is not type(b): return None
    if isinstance(a, (list, tuple)): return True if len(a) == len(b) and all(al_equal(x, y) is True for x, y in zip(a, b)) else None
    if isinstance(a, dict):
        if len(a) != len(b): return None
        bm = {(type(bk), bk): (bk, bv) for bk, bv in b.items()}
        for k, v in a.items():
            hit = bm.get((type(k), k))
            if hit is None or al_equal(k, hit[0]) is not True or al_equal(v, hit[1]) is not True: return None
        return True
    if hasattr(a, "__dataclass_fields__"): return True if all(al_equal(getattr(a, f), getattr(b, f)) is True for f in a.__dataclass_fields__) else None
    return True if a == b else None
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# Emit a 0xFD-prefixed SIMD128 memory instruction with `(align, offset)` memarg.
# local
def xa_r4w_vmem(sub, align, off, acc):
    return xa_obj_wasm_uleb(off, xa_obj_wasm_uleb(align, xa_obj_wasm_simd(sub, acc)))

# Emit `v128.load align=0 offset=off`.
# local
def xa_r4w_vld(off, acc):
    return xa_r4w_vmem(0, 0, off, acc)

# Emit `v128.store align=0 offset=off`.
# local
def xa_r4w_vst(off, acc):
    return xa_r4w_vmem(11, 0, off, acc)

# Emit `i8x16.shuffle` with 16 lane-index immediate bytes.
# local
def xa_r4w_shuf(lanes, acc):
    return xa_obj_wasm_simd_bytes(13, lanes, acc)

# Emit `v128.const` with 16 raw immediate bytes.
# local
def xa_r4w_vconst(bs, acc):
    return xa_obj_wasm_simd_bytes(12, bs, acc)

# Emit `v128.const` all-zero vector.
# local
def xa_r4w_vzero(acc):
    return xa_r4w_vconst([0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0], acc)

# Emit `local.set dst (i32.wrap_i64 (local.get src))`.
# local
def xa_r4w_wrap(src, dst, acc):
    return xa_be_wasm_asm(acc, lget(src), op(167), lset(dst))

# Emit `local.set loc (i32.add (local.get loc) (i32.const imm))`.
# local
def xa_r4w_add32(loc, imm, acc):
    return xa_be_wasm_asm(acc, lget(loc), i32(imm), op(106), lset(loc))

# Emit `if ((local.tee loc (i32.sub (local.get loc) step)) > 0) br_if 0`.
# local
def xa_r4w_loop_dec(loc, step, acc):
    return xa_be_wasm_asm(acc, lget(loc), i32(step), op(107), ltee(loc), i32(0), op(74), xa_obj_wasm_br_if(0))

# Emit a list of `n` repeated valtype bytes onto `acc`.
# local
def xa_r4w_rep(n, vt, acc):
    if (n <= 0):
        return acc
    else:
        return xa_r4w_rep(al_wrap((n - 1)), vt, cons(vt, acc))

# Emit one 16B/iter SIMD128 byte-op loop for `rt_r4_byte_op_hw` (locals: 6=dp, 7=ap, 8=bp, 9=rem, 11=va, 12=vb, 13=vone).
# local
def xa_r4w_byte_op_loop(kind, acc):
    a0 = xa_be_wasm_asm(acc, xa_obj_wasm_loop(64), lget(6), lget(7), xa_r4w_vld(0), lget(8), xa_r4w_vld(0))
    a1 = (xa_obj_wasm_simd(110, a0) if al_num_eq(kind, 0) else (xa_obj_wasm_simd(113, a0) if al_num_eq(kind, 1) else (xa_be_wasm_asm(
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
    ) if al_num_eq(kind, 2) else (xa_be_wasm_asm(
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
    ) if al_num_eq(kind, 3) else (xa_obj_wasm_simd(119, a0) if al_num_eq(kind, 4) else xa_obj_wasm_simd(121, a0))))))
    return xa_be_wasm_asm(
        a1,
        xa_r4w_vst(0),
        xa_r4w_add32(6, 16),
        xa_r4w_add32(7, 16),
        xa_r4w_add32(8, 16),
        xa_r4w_loop_dec(9, 16),
        end()
    )

# Emit `rt_r4_byte_op_hw(op, dst, a, b, cnt16, mode) -> 0` using 16B/iter SIMD128 ops 0..5.
# local
def xa_r4w_byte_op_rec():
    body = xa_be_wasm_asm(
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
    )
    return [
        "rt_r4_byte_op_hw",
        xa_r4w_rep(6, 126, None),
        [126],
        [127, 127, 127, 127, 127, 123, 123, 123],
        body
    ]

# Pack one 3-bit swizzle lane `k` (0..3) from local 7 (`perm`) into locals 9 (`idx4`) and 10 (`or4`).
# local
def xa_r4w_swizzle_lane(k, acc):
    sh = al_wrap((k * 3))
    bsh = al_wrap((k * 8))
    return xa_be_wasm_asm(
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

# Emit `rt_r4_swizzle4_hw(dst, src, perm, cnt_px4, mode) -> 0` using `i8x16.swizzle` + `v128.or` at 4 px/iter.
# local
def xa_r4w_swizzle4_rec():
    body = xa_be_wasm_asm(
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
        xa_r4w_vconst([0, 0, 0, 0, 4, 4, 4, 4, 8, 8, 8, 8, 12, 12, 12, 12]),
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
    )
    return [
        "rt_r4_swizzle4_hw",
        xa_r4w_rep(5, 126, None),
        [126],
        [127, 127, 127, 127, 127, 127, 127, 123, 123],
        body
    ]

# Emit the 2-channel 16-pixel deinterleave loop onto `acc` (6=d0, 7=d1, 10=sp, 11=rem, 14=v0, 15=v1).
# local
def xa_r4w_deint2_loop(acc):
    return xa_be_wasm_asm(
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
        xa_r4w_shuf([0, 2, 4, 6, 8, 10, 12, 14, 16, 18, 20, 22, 24, 26, 28, 30]),
        xa_r4w_vst(0),
        lget(7),
        lget(14),
        lget(15),
        xa_r4w_shuf([1, 3, 5, 7, 9, 11, 13, 15, 17, 19, 21, 23, 25, 27, 29, 31]),
        xa_r4w_vst(0),
        xa_r4w_add32(6, 16),
        xa_r4w_add32(7, 16),
        xa_r4w_add32(10, 32),
        xa_r4w_loop_dec(11, 16),
        end()
    )

# Emit the 3-channel 16-pixel deinterleave loop onto `acc` (6..8=d0..d2, 10=sp, 11=rem, 14..16=v0..v2).
# local
def xa_r4w_deint3_loop(acc):
    return xa_be_wasm_asm(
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
        xa_r4w_shuf([0, 3, 6, 9, 12, 15, 18, 21, 24, 27, 30, 0, 0, 0, 0, 0]),
        lget(16),
        xa_r4w_shuf([0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 17, 20, 23, 26, 29]),
        xa_r4w_vst(0),
        lget(7),
        lget(14),
        lget(15),
        xa_r4w_shuf([1, 4, 7, 10, 13, 16, 19, 22, 25, 28, 31, 0, 0, 0, 0, 0]),
        lget(16),
        xa_r4w_shuf([0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 18, 21, 24, 27, 30]),
        xa_r4w_vst(0),
        lget(8),
        lget(14),
        lget(15),
        xa_r4w_shuf([2, 5, 8, 11, 14, 17, 20, 23, 26, 29, 0, 0, 0, 0, 0, 0]),
        lget(16),
        xa_r4w_shuf([0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 16, 19, 22, 25, 28, 31]),
        xa_r4w_vst(0),
        xa_r4w_add32(6, 16),
        xa_r4w_add32(7, 16),
        xa_r4w_add32(8, 16),
        xa_r4w_add32(10, 48),
        xa_r4w_loop_dec(11, 16),
        end()
    )

# Emit the 4-channel 16-pixel deinterleave loop onto `acc` (6..9=d0..d3, 10=sp, 11=rem, 14..21=v0..v3,t0..t3).
# local
def xa_r4w_deint4_loop(acc):
    lo8 = [0, 1, 2, 3, 4, 5, 6, 7, 16, 17, 18, 19, 20, 21, 22, 23]
    hi8 = [8, 9, 10, 11, 12, 13, 14, 15, 24, 25, 26, 27, 28, 29, 30, 31]
    g01 = [0, 4, 8, 12, 16, 20, 24, 28, 1, 5, 9, 13, 17, 21, 25, 29]
    g23 = [2, 6, 10, 14, 18, 22, 26, 30, 3, 7, 11, 15, 19, 23, 27, 31]
    return xa_be_wasm_asm(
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

# Emit `rt_r4_deinterleave_hw(dst, dstr, src, ch, cnt16, mode) -> 0` using `i8x16.shuffle` at 16 px/iter.
# local
def xa_r4w_deinterleave_rec():
    body = xa_be_wasm_asm(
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
    )
    return [
        "rt_r4_deinterleave_hw",
        xa_r4w_rep(6, 126, None),
        [126],
        xa_r4w_rep(8, 127, xa_r4w_rep(8, 123, None)),
        body
    ]

# Emit the 2-channel 16-pixel interleave loop onto `acc` (6=dp, 7=s0, 8=s1, 11=rem, 14=c0, 15=c1).
# local
def xa_r4w_int2_loop(acc):
    return xa_be_wasm_asm(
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
        xa_r4w_shuf([0, 16, 1, 17, 2, 18, 3, 19, 4, 20, 5, 21, 6, 22, 7, 23]),
        xa_r4w_vst(0),
        lget(6),
        lget(14),
        lget(15),
        xa_r4w_shuf([8, 24, 9, 25, 10, 26, 11, 27, 12, 28, 13, 29, 14, 30, 15, 31]),
        xa_r4w_vst(16),
        xa_r4w_add32(6, 32),
        xa_r4w_add32(7, 16),
        xa_r4w_add32(8, 16),
        xa_r4w_loop_dec(11, 16),
        end()
    )

# Emit the 3-channel 16-pixel interleave loop onto `acc` (6=dp, 7..9=s0..s2, 11=rem, 14..16=c0..c2).
# local
def xa_r4w_int3_loop(acc):
    return xa_be_wasm_asm(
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
        xa_r4w_shuf([0, 16, 0, 1, 17, 0, 2, 18, 0, 3, 19, 0, 4, 20, 0, 5]),
        lget(16),
        xa_r4w_shuf([0, 1, 16, 3, 4, 17, 6, 7, 18, 9, 10, 19, 12, 13, 20, 15]),
        xa_r4w_vst(0),
        lget(6),
        lget(14),
        lget(15),
        xa_r4w_shuf([21, 0, 6, 22, 0, 7, 23, 0, 8, 24, 0, 9, 25, 0, 10, 26]),
        lget(16),
        xa_r4w_shuf([0, 21, 2, 3, 22, 5, 6, 23, 8, 9, 24, 11, 12, 25, 14, 15]),
        xa_r4w_vst(16),
        lget(6),
        lget(14),
        lget(15),
        xa_r4w_shuf([0, 11, 27, 0, 12, 28, 0, 13, 29, 0, 14, 30, 0, 15, 31, 0]),
        lget(16),
        xa_r4w_shuf([26, 1, 2, 27, 4, 5, 28, 7, 8, 29, 10, 11, 30, 13, 14, 31]),
        xa_r4w_vst(32),
        xa_r4w_add32(6, 48),
        xa_r4w_add32(7, 16),
        xa_r4w_add32(8, 16),
        xa_r4w_add32(9, 16),
        xa_r4w_loop_dec(11, 16),
        end()
    )

# Emit the 4-channel 16-pixel interleave loop onto `acc` (6=dp, 7..10=s0..s3, 11=rem, 14..21=c0..c3,t0..t3).
# local
def xa_r4w_int4_loop(acc):
    z0 = [0, 16, 1, 17, 2, 18, 3, 19, 4, 20, 5, 21, 6, 22, 7, 23]
    z1 = [8, 24, 9, 25, 10, 26, 11, 27, 12, 28, 13, 29, 14, 30, 15, 31]
    w0 = [0, 1, 16, 17, 2, 3, 18, 19, 4, 5, 20, 21, 6, 7, 22, 23]
    w1 = [8, 9, 24, 25, 10, 11, 26, 27, 12, 13, 28, 29, 14, 15, 30, 31]
    return xa_be_wasm_asm(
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

# Emit `rt_r4_interleave_hw(dst, src, sstr, ch, cnt16, mode) -> 0` using `i8x16.shuffle` at 16 px/iter.
# local
def xa_r4w_interleave_rec():
    body = xa_be_wasm_asm(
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
    )
    return [
        "rt_r4_interleave_hw",
        xa_r4w_rep(6, 126, None),
        [126],
        xa_r4w_rep(8, 127, xa_r4w_rep(8, 123, None)),
        body
    ]

# Emit the 7-stride 16B lane loader for `rt_r4_macc_u8_hw` (12=cur_p, 13=stk, 23=v, 27=t0, 28=t1).
# local
def xa_r4w_macc_load(acc):
    return xa_be_wasm_asm(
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
        xa_r4w_shuf([0, 0, 2, 2, 4, 4, 6, 6, 8, 8, 10, 10, 12, 12, 14, 14]),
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
        xa_r4w_shuf([0, 0, 1, 1, 2, 2, 3, 3, 4, 4, 5, 5, 6, 6, 7, 7]),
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
        xa_r4w_shuf([0, 2, 4, 6, 8, 10, 12, 14, 16, 18, 20, 22, 24, 26, 28, 30]),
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
        xa_r4w_shuf([0, 3, 6, 9, 12, 15, 18, 21, 24, 27, 30, 0, 0, 0, 0, 0]),
        lget(12),
        xa_r4w_vld(32),
        xa_r4w_shuf([0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 17, 20, 23, 26, 29]),
        lset(23),
        xa_r4w_add32(12, 48),
        else_(),
        lget(12),
        xa_r4w_vld(0),
        lget(12),
        xa_r4w_vld(16),
        xa_r4w_shuf([0, 4, 8, 12, 16, 20, 24, 28, 0, 0, 0, 0, 0, 0, 0, 0]),
        lset(27),
        lget(12),
        xa_r4w_vld(32),
        lget(12),
        xa_r4w_vld(48),
        xa_r4w_shuf([0, 4, 8, 12, 16, 20, 24, 28, 0, 0, 0, 0, 0, 0, 0, 0]),
        lset(28),
        lget(27),
        lget(28),
        xa_r4w_shuf([0, 1, 2, 3, 4, 5, 6, 7, 16, 17, 18, 19, 20, 21, 22, 23]),
        lset(23),
        xa_r4w_add32(12, 64),
        end(),
        end(),
        end(),
        end(),
        end(),
        end()
    )

# Emit `acc_loc = i32x4.add(acc_loc, i32x4.mul(extend(src_loc), vc))` for one quarter of 16 bytes.
# local
def xa_r4w_macc_q(acc_loc, src_loc, ext_op, acc):
    return xa_be_wasm_asm(
        acc,
        lget(acc_loc),
        lget(src_loc),
        xa_obj_wasm_simd(ext_op),
        lget(24),
        xa_obj_wasm_simd(181),
        xa_obj_wasm_simd(174),
        lset(acc_loc)
    )

# Emit `rt_r4_macc_u8_hw(dst, ptrs, spec, cnt16, mode) -> 0` with exact 32-bit SIMD128 accumulation at 16 B/iter.
# local
def xa_r4w_macc_u8_rec():
    body = xa_be_wasm_asm(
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
    )
    return [
        "rt_r4_macc_u8_hw",
        xa_r4w_rep(5, 126, None),
        [126],
        xa_r4w_rep(13, 127, xa_r4w_rep(11, 123, None)),
        body
    ]

# Finalize one 64-bit accumulator lane of `rt_r4_resample_h_hw` and store clamped i32 at `[dp + off]`.
# local
def xa_r4w_rh_store_lane(vloc, lane, off, acc):
    return xa_be_wasm_asm(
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

# Emit `rt_r4_resample_h_hw(dst16, src, tidx, tw, toff, params) -> 0` using exact 64-bit `i64x2.extmul` (ch == 4).
# local
def xa_r4w_resample_h_rec():
    body = xa_be_wasm_asm(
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
    )
    return [
        "rt_r4_resample_h_hw",
        xa_r4w_rep(6, 126, None),
        [126],
        xa_r4w_rep(11, 127, xa_r4w_rep(3, 126, xa_r4w_rep(4, 123, None))),
        body
    ]

# Finalize one 64-bit accumulator lane of `rt_r4_resample_v16_hw` and store clamped u8 at `[dp + off]`.
# local
def xa_r4w_rv_store_lane(vloc, lane, off, acc):
    return xa_be_wasm_asm(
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

# Emit `rt_r4_resample_v16_hw(dst, hbuf, hstr, tidx, tw, desc) -> 0` using exact 64-bit `i64x2.extmul` at 4 B/iter.
# local
def xa_r4w_resample_v16_rec():
    body = xa_be_wasm_asm(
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
    )
    return [
        "rt_r4_resample_v16_hw",
        xa_r4w_rep(6, 126, None),
        [126],
        xa_r4w_rep(13, 127, xa_r4w_rep(3, 126, xa_r4w_rep(4, 123, None))),
        body
    ]

# Dispatch Wasm32 SIMD128 R4 media leaf routines and `rt_media_hw_probe`; returns nil when not overridden.
def xa_be_wasm_media_leaf_rec(nm, ns):
    if al_equal(nm, "rt_media_hw_probe"):
        return [nm, [126], [126], None, xa_obj_wasm_i64_const((0 if al_truthy(ns) else 1), None)]
    elif al_truthy(ns):
        return None
    elif al_equal(nm, "rt_r4_byte_op_hw"):
        return xa_r4w_byte_op_rec()
    elif al_equal(nm, "rt_r4_swizzle4_hw"):
        return xa_r4w_swizzle4_rec()
    elif al_equal(nm, "rt_r4_deinterleave_hw"):
        return xa_r4w_deinterleave_rec()
    elif al_equal(nm, "rt_r4_interleave_hw"):
        return xa_r4w_interleave_rec()
    elif al_equal(nm, "rt_r4_macc_u8_hw"):
        return xa_r4w_macc_u8_rec()
    elif al_equal(nm, "rt_r4_resample_h_hw"):
        return xa_r4w_resample_h_rec()
    elif al_equal(nm, "rt_r4_resample_v16_hw"):
        return xa_r4w_resample_v16_rec()
    else:
        return None

# AIR fixture (part A) with negative diamond/bounds/strbuf/veclen counterexamples that MUST NOT outline.
# local
def xa_be_wasm_diet_neg_fixture_a():
    return [
        sym("air-module"),
        sym("wasmdietnega"),
        [
            sym("func"),
            sym("neg_stricter_bounds"),
            [[sym("v"), sym("val")]],
            sym("->"),
            [sym("val")],
            [
                sym("attrs"),
                [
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
                [sym("caps")]
            ],
            [
                sym("block"),
                sym("entry"),
                [[sym("v"), sym("val")]],
                [sym("="), [sym("c1"), sym("val")], [sym("h.const"), [sym("i"), 1]]],
                [sym("="), [sym("w"), sym("i64")], [sym("l.val.bits"), sym("v")]],
                [sym("="), [sym("tg"), sym("i64")], [sym("l.and"), sym("w"), [sym("i"), 7]]],
                [sym("="), [sym("is5"), sym("b1")], [sym("l.eq"), sym("tg"), [sym("i"), 5]]],
                [sym("br"), sym("is5"), sym("bsub"), sym("bc")]
            ],
            [
                sym("block"),
                sym("bsub"),
                None,
                [
                    sym("="),
                    [sym("h"), sym("i64")],
                    [sym("l.load"), [sym("type"), sym("i64")], sym("v"), [sym("i"), -5]]
                ],
                [sym("="), [sym("s"), sym("i64")], [sym("l.and"), sym("h"), [sym("i"), 248]]],
                [sym("="), [sym("i104"), sym("b1")], [sym("l.eq"), sym("s"), [sym("i"), 104]]],
                [sym("br"), sym("i104"), sym("bt"), sym("bc")]
            ],
            [
                sym("block"),
                sym("bt"),
                None,
                [
                    sym("="),
                    [sym("ln"), sym("i64")],
                    [sym("l.load"), [sym("type"), sym("i64")], sym("v"), [sym("i"), 3]]
                ],
                [sym("="), [sym("ok"), sym("b1")], [sym("l.ult"), [sym("i"), 2], sym("ln")]],
                [sym("br"), sym("ok"), sym("bld"), sym("btr")]
            ],
            [
                sym("block"),
                sym("bld"),
                None,
                [
                    sym("="),
                    [sym("r"), sym("val")],
                    [sym("l.load"), [sym("type"), sym("val")], sym("v"), [sym("i"), 19]]
                ],
                [sym("jump"), sym("bj"), sym("r")]
            ],
            [sym("block"), sym("btr"), None, [sym("trap"), [sym("sym"), sym("bounds")]]],
            [
                sym("block"),
                sym("bc"),
                None,
                [
                    sym("="),
                    [sym("r2"), sym("val")],
                    [sym("call.rt"), [sym("sym"), sym("rt_b_vec_ref")], sym("v"), sym("c1")]
                ],
                [sym("jump"), sym("bj"), sym("r2")]
            ],
            [sym("block"), sym("bj"), [[sym("res"), sym("val")]], [sym("ret"), sym("res")]]
        ],
        [
            sym("func"),
            sym("neg_k1_unrel"),
            [[sym("v"), sym("val")], [sym("p"), sym("b1")]],
            sym("->"),
            [sym("val")],
            [
                sym("attrs"),
                [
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
                [sym("caps")]
            ],
            [
                sym("block"),
                sym("entry"),
                [[sym("v"), sym("val")], [sym("p"), sym("b1")]],
                [sym("="), [sym("c1"), sym("val")], [sym("h.const"), [sym("i"), 1]]],
                [sym("br"), sym("p"), sym("bld"), sym("bc")]
            ],
            [
                sym("block"),
                sym("bld"),
                None,
                [
                    sym("="),
                    [sym("r"), sym("val")],
                    [sym("l.load"), [sym("type"), sym("val")], sym("v"), [sym("i"), 19]]
                ],
                [sym("jump"), sym("bj"), sym("r")]
            ],
            [
                sym("block"),
                sym("bc"),
                None,
                [
                    sym("="),
                    [sym("r2"), sym("val")],
                    [sym("call.rt"), [sym("sym"), sym("rt_b_vec_ref")], sym("v"), sym("c1")]
                ],
                [sym("jump"), sym("bj"), sym("r2")]
            ],
            [sym("block"), sym("bj"), [[sym("res"), sym("val")]], [sym("ret"), sym("res")]]
        ],
        [
            sym("func"),
            sym("neg_veclen_2arg"),
            [[sym("v"), sym("val")], [sym("ex"), sym("i64")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), [sym("effects"), sym("read")], [sym("caps")]],
            [
                sym("block"),
                sym("entry"),
                [[sym("v"), sym("val")], [sym("ex"), sym("i64")]],
                [
                    sym("="),
                    [sym("h"), sym("i64")],
                    [sym("l.load"), [sym("type"), sym("i64")], sym("v"), [sym("i"), -5]]
                ],
                [sym("="), [sym("s"), sym("i64")], [sym("l.and"), sym("h"), [sym("i"), 248]]],
                [sym("="), [sym("i104"), sym("b1")], [sym("l.eq"), sym("s"), [sym("i"), 104]]],
                [sym("br"), sym("i104"), sym("b104"), sym("braw")]
            ],
            [
                sym("block"),
                sym("b104"),
                None,
                [
                    sym("="),
                    [sym("d0"), sym("i64")],
                    [sym("l.load"), [sym("type"), sym("i64")], sym("v"), [sym("i"), 3]]
                ],
                [sym("="), [sym("d1"), sym("i64")], [sym("l.shl"), sym("d0"), [sym("i"), 3]]],
                [sym("="), [sym("d2"), sym("val")], [sym("l.fix.word"), sym("d1")]],
                [sym("jump"), sym("bj"), sym("d2"), sym("ex")]
            ],
            [
                sym("block"),
                sym("braw"),
                None,
                [sym("="), [sym("e0"), sym("i64")], [sym("l.shr"), sym("h"), [sym("i"), 8]]],
                [sym("="), [sym("e1"), sym("i64")], [sym("l.sub"), sym("e0"), [sym("i"), 8]]],
                [sym("="), [sym("e2"), sym("val")], [sym("l.fix.word"), sym("e1")]],
                [sym("jump"), sym("bj"), sym("e2"), sym("ex")]
            ],
            [
                sym("block"),
                sym("bj"),
                [[sym("res"), sym("val")], [sym("y"), sym("i64")]],
                [sym("ret"), sym("res")]
            ]
        ],
        [
            sym("func"),
            sym("neg_sb_extra"),
            [[sym("sb"), sym("val")], [sym("x"), sym("val")]],
            sym("->"),
            [sym("val")],
            [
                sym("attrs"),
                [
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
                [sym("caps")]
            ],
            [
                sym("block"),
                sym("entry"),
                [[sym("sb"), sym("val")], [sym("x"), sym("val")]],
                [
                    sym("="),
                    [sym("s0"), sym("i64")],
                    [sym("l.tc.load"), [sym("type"), sym("i64")], [sym("sym"), sym("sandbox")]]
                ],
                [sym("="), [sym("c0"), sym("b1")], [sym("l.ne"), sym("s0"), [sym("i"), 2]]],
                [sym("br"), sym("c0"), sym("bw"), sym("bc")]
            ],
            [
                sym("block"),
                sym("bw"),
                None,
                [sym("="), [sym("vw"), sym("i64")], [sym("l.val.bits"), sym("sb")]],
                [sym("="), [sym("ob"), sym("i64")], [sym("l.sub"), sym("vw"), [sym("i"), 5]]],
                [
                    sym("="),
                    [sym("ow"), sym("i64")],
                    [sym("call.rt"), [sym("sym"), sym("rt_w1d_vec_writable")], sym("ob")]
                ],
                [sym("="), [sym("cw"), sym("b1")], [sym("l.ne"), sym("ow"), [sym("i"), 0]]],
                [sym("br"), sym("cw"), sym("bcap"), sym("bc")]
            ],
            [
                sym("block"),
                sym("bcap"),
                None,
                [
                    sym("="),
                    [sym("nr"), sym("i64")],
                    [sym("l.load"), [sym("type"), sym("i64")], sym("sb"), [sym("i"), 3]]
                ],
                [
                    sym("="),
                    [sym("cp"), sym("i64")],
                    [sym("l.load"), [sym("type"), sym("i64")], sym("sb"), [sym("i"), 11]]
                ],
                [sym("="), [sym("cc"), sym("b1")], [sym("l.ult"), sym("nr"), sym("cp")]],
                [sym("br"), sym("cc"), sym("bst"), sym("bc")]
            ],
            [
                sym("block"),
                sym("bst"),
                None,
                [sym("="), [sym("b8"), sym("i8")], [sym("l.trunc"), [sym("type"), sym("i8")], [sym("i"), 99]]],
                [
                    sym("l.storex"),
                    [sym("type"), sym("i8")],
                    sym("sb"),
                    sym("nr"),
                    [sym("i"), 1],
                    [sym("i"), 19],
                    sym("b8")
                ],
                [sym("="), [sym("n1"), sym("i64")], [sym("l.add"), sym("nr"), [sym("i"), 1]]],
                [sym("l.store"), [sym("type"), sym("i64")], sym("sb"), [sym("i"), 3], sym("n1")],
                [sym("jump"), sym("bj"), sym("sb")]
            ],
            [
                sym("block"),
                sym("bc"),
                None,
                [
                    sym("="),
                    [sym("r"), sym("val")],
                    [sym("call.rt"), [sym("sym"), sym("rt_fbip_strbuf_push_byte")], sym("sb"), sym("x")]
                ],
                [sym("jump"), sym("bj"), sym("r")]
            ],
            [sym("block"), sym("bj"), [[sym("res"), sym("val")]], [sym("ret"), sym("res")]]
        ],
        [
            sym("func"),
            sym("neg_sb_nonpwf"),
            [[sym("sb"), sym("val")], [sym("x"), sym("val")]],
            sym("->"),
            [sym("val")],
            [
                sym("attrs"),
                [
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
                [sym("caps")]
            ],
            [
                sym("block"),
                sym("entry"),
                [[sym("sb"), sym("val")], [sym("x"), sym("val")]],
                [
                    sym("="),
                    [sym("s0"), sym("i64")],
                    [sym("l.tc.load"), [sym("type"), sym("i64")], [sym("sym"), sym("sandbox")]]
                ],
                [sym("="), [sym("c0"), sym("b1")], [sym("l.ne"), sym("s0"), [sym("i"), 2]]],
                [sym("br"), sym("c0"), sym("bw"), sym("bc")]
            ],
            [
                sym("block"),
                sym("bw"),
                None,
                [sym("="), [sym("vw"), sym("i64")], [sym("l.val.bits"), sym("sb")]],
                [sym("="), [sym("ob"), sym("i64")], [sym("l.sub"), sym("vw"), [sym("i"), 5]]],
                [
                    sym("="),
                    [sym("ow"), sym("i64")],
                    [sym("call.rt"), [sym("sym"), sym("rt_w1d_vec_writable")], sym("ob")]
                ],
                [sym("="), [sym("cw"), sym("b1")], [sym("l.ne"), sym("ow"), [sym("i"), 0]]],
                [sym("br"), sym("cw"), sym("bcap"), sym("bc")]
            ],
            [
                sym("block"),
                sym("bcap"),
                None,
                [
                    sym("="),
                    [sym("nr"), sym("i64")],
                    [sym("l.load"), [sym("type"), sym("i64")], sym("sb"), [sym("i"), 3]]
                ],
                [
                    sym("="),
                    [sym("cp"), sym("i64")],
                    [sym("l.load"), [sym("type"), sym("i64")], sym("sb"), [sym("i"), 11]]
                ],
                [sym("="), [sym("cc"), sym("b1")], [sym("l.ult"), sym("nr"), sym("cp")]],
                [sym("br"), sym("cc"), sym("bst"), sym("bc")]
            ],
            [
                sym("block"),
                sym("bst"),
                None,
                [sym("="), [sym("xw"), sym("i64")], [sym("l.val.bits"), sym("x")]],
                [sym("="), [sym("rv"), sym("i64")], [sym("l.sar"), sym("xw"), [sym("i"), 3]]],
                [sym("="), [sym("b8"), sym("i8")], [sym("l.trunc"), [sym("type"), sym("i8")], sym("rv")]],
                [
                    sym("l.storex"),
                    [sym("type"), sym("i8")],
                    sym("sb"),
                    sym("nr"),
                    [sym("i"), 1],
                    [sym("i"), 19],
                    sym("b8")
                ],
                [sym("="), [sym("n1"), sym("i64")], [sym("l.add"), sym("nr"), [sym("i"), 1]]],
                [sym("l.store"), [sym("type"), sym("i64")], sym("sb"), [sym("i"), 3], sym("n1")],
                [sym("jump"), sym("bj"), sym("sb"), [sym("i"), 42]]
            ],
            [
                sym("block"),
                sym("bc"),
                None,
                [
                    sym("="),
                    [sym("r"), sym("val")],
                    [sym("call.rt"), [sym("sym"), sym("rt_fbip_strbuf_push_byte")], sym("sb"), sym("x")]
                ],
                [sym("jump"), sym("bj"), sym("r"), [sym("i"), 0]]
            ],
            [
                sym("block"),
                sym("bj"),
                [[sym("res"), sym("val")], [sym("liveflag"), sym("i64")]],
                [sym("ret"), sym("res")]
            ]
        ]
    ]

# AIR fixture (part B) with negative match2/ADT/const-ret counterexamples and valid positive patterns.
# local
def xa_be_wasm_diet_neg_fixture_b():
    return [
        sym("air-module"),
        sym("wasmdietnegb"),
        [sym("data"), sym("str_rt"), sym("string"), "Runtime type error"],
        [sym("data"), sym("str_ma"), sym("string"), "corrupted ADT arity"],
        [sym("data"), sym("str_mf"), sym("string"), "Match failure"],
        [
            sym("func"),
            sym("neg_match2_esc"),
            [[sym("v"), sym("val")], [sym("vl"), sym("val")]],
            sym("->"),
            [sym("val")],
            [
                sym("attrs"),
                [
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
                [sym("caps")]
            ],
            [
                sym("block"),
                sym("entry"),
                [[sym("v"), sym("val")], [sym("vl"), sym("val")]],
                [sym("="), [sym("lb"), sym("i64")], [sym("l.val.bits"), sym("vl")]],
                [sym("="), [sym("c0"), sym("b1")], [sym("l.ge"), sym("lb"), [sym("i"), 8]]],
                [sym("br"), sym("c0"), sym("brt"), sym("bmf")]
            ],
            [
                sym("block"),
                sym("brt"),
                None,
                [sym("="), [sym("r"), sym("val")], [sym("call.rt"), [sym("sym"), sym("rt_wasm_vref0")], sym("v")]],
                [sym("jump"), sym("bt"), sym("r")]
            ],
            [
                sym("block"),
                sym("bt"),
                [[sym("tp"), sym("val")]],
                [sym("="), [sym("eb"), sym("i64")], [sym("l.val.bits"), sym("tp")]],
                [sym("="), [sym("ce0"), sym("b1")], [sym("l.eq"), sym("eb"), [sym("i"), 80]]],
                [sym("br"), sym("ce0"), sym("ch0"), sym("cx1")]
            ],
            [
                sym("block"),
                sym("ch0"),
                None,
                [sym("="), [sym("ci0"), sym("b1")], [sym("l.eq"), sym("lb"), [sym("i"), 16]]],
                [sym("br"), sym("ci0"), sym("a0"), sym("bma")]
            ],
            [
                sym("block"),
                sym("cx1"),
                None,
                [sym("="), [sym("xi1"), sym("b1")], [sym("l.eq"), sym("eb"), [sym("i"), 88]]],
                [sym("br"), sym("xi1"), sym("ch1"), sym("bmf")]
            ],
            [
                sym("block"),
                sym("ch1"),
                None,
                [sym("="), [sym("ci1"), sym("b1")], [sym("l.eq"), sym("lb"), [sym("i"), 16]]],
                [sym("br"), sym("ci1"), sym("a1"), sym("bma")]
            ],
            [sym("block"), sym("a0"), None, [sym("ret"), sym("tp")]],
            [sym("block"), sym("a1"), None, [sym("ret"), sym("v")]],
            [
                sym("block"),
                sym("bma"),
                None,
                [sym("="), [sym("em"), sym("val")], [sym("h.const"), [sym("data"), sym("str_ma")]]],
                [sym("trap"), [sym("sym"), sym("user")], sym("em")]
            ],
            [
                sym("block"),
                sym("bmf"),
                None,
                [sym("="), [sym("ef"), sym("val")], [sym("h.const"), [sym("data"), sym("str_mf")]]],
                [sym("trap"), [sym("sym"), sym("user")], sym("ef")]
            ]
        ],
        [
            sym("func"),
            sym("neg_adt_inv"),
            [[sym("a"), sym("val")]],
            sym("->"),
            [sym("val")],
            [
                sym("attrs"),
                [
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
                [sym("caps")]
            ],
            [
                sym("block"),
                sym("entry"),
                [[sym("a"), sym("val")]],
                [sym("="), [sym("l0"), sym("i64")], [sym("l.val.bits"), sym("a")]],
                [sym("="), [sym("l1"), sym("i64")], [sym("l.and"), sym("l0"), [sym("i"), 7]]],
                [sym("="), [sym("l2"), sym("b1")], [sym("l.eq"), sym("l1"), [sym("i"), 5]]],
                [sym("br"), sym("l2"), sym("lb0"), sym("els1")]
            ],
            [
                sym("block"),
                sym("lb0"),
                None,
                [
                    sym("="),
                    [sym("l3"), sym("i64")],
                    [sym("l.load"), [sym("type"), sym("i64")], sym("a"), [sym("i"), -5]]
                ],
                [sym("="), [sym("l4"), sym("i64")], [sym("l.and"), sym("l3"), [sym("i"), 248]]],
                [sym("="), [sym("l5"), sym("b1")], [sym("l.eq"), sym("l4"), [sym("i"), 104]]],
                [sym("br"), sym("l5"), sym("and2"), sym("els1")]
            ],
            [
                sym("block"),
                sym("and2"),
                None,
                [
                    sym("="),
                    [sym("l8"), sym("i64")],
                    [sym("l.load"), [sym("type"), sym("i64")], sym("a"), [sym("i"), 3]]
                ],
                [sym("="), [sym("c8"), sym("b1")], [sym("l.ge"), sym("l8"), [sym("i"), 1]]],
                [sym("br"), sym("c8"), sym("and4"), sym("els1")]
            ],
            [
                sym("block"),
                sym("and4"),
                None,
                [
                    sym("="),
                    [sym("v10"), sym("val")],
                    [sym("l.load"), [sym("type"), sym("val")], sym("a"), [sym("i"), 11]]
                ],
                [sym("="), [sym("l11"), sym("i64")], [sym("l.val.bits"), sym("v10")]],
                [sym("="), [sym("l12"), sym("i64")], [sym("l.and"), sym("l11"), [sym("i"), 7]]],
                [sym("="), [sym("c11"), sym("b1")], [sym("l.eq"), sym("l12"), [sym("i"), 0]]],
                [sym("br"), sym("c11"), sym("and6"), sym("lb3")]
            ],
            [
                sym("block"),
                sym("and6"),
                None,
                [sym("="), [sym("c14"), sym("b1")], [sym("l.ge"), sym("l11"), [sym("i"), 80]]],
                [sym("br"), sym("c14"), sym("and7"), [sym("lb4"), sym("c11")]]
            ],
            [
                sym("block"),
                sym("and7"),
                None,
                [sym("="), [sym("c16"), sym("b1")], [sym("l.lt"), sym("l11"), [sym("i"), 96]]],
                [sym("br"), sym("c16"), sym("ok"), [sym("lb4"), sym("c11")]]
            ],
            [
                sym("block"),
                sym("lb3"),
                None,
                [sym("="), [sym("l18"), sym("b1")], [sym("l.eq"), sym("l12"), [sym("i"), 6]]],
                [sym("br"), sym("l18"), sym("and8"), sym("els1")]
            ],
            [
                sym("block"),
                sym("lb4"),
                [[sym("l19"), sym("b1")]],
                [sym("br"), sym("l19"), sym("and8"), sym("els1")]
            ],
            [
                sym("block"),
                sym("and8"),
                None,
                [sym("="), [sym("v19"), sym("val")], [sym("h.const"), [sym("i"), 10]]],
                [sym("br"), sym("c11"), sym("lb5"), sym("lb6")]
            ],
            [
                sym("block"),
                sym("lb5"),
                None,
                [sym("="), [sym("l26"), sym("b1")], [sym("l.ge"), sym("l11"), [sym("i"), 80]]],
                [sym("br"), sym("l26"), sym("and9"), sym("els1")]
            ],
            [
                sym("block"),
                sym("lb6"),
                None,
                [
                    sym("="),
                    [sym("l27"), sym("val")],
                    [sym("call.rt"), [sym("sym"), sym("rt_b_ge")], sym("v10"), sym("v19")]
                ],
                [sym("="), [sym("l28"), sym("i64")], [sym("l.val.bits"), sym("l27")]],
                [sym("="), [sym("l29"), sym("b1")], [sym("l.ne"), sym("l28"), [sym("i"), 7]]],
                [sym("br"), sym("l29"), sym("and9"), sym("els1")]
            ],
            [
                sym("block"),
                sym("and9"),
                None,
                [sym("="), [sym("v21"), sym("val")], [sym("h.const"), [sym("i"), 12]]],
                [sym("="), [sym("l30"), sym("i64")], [sym("l.val.bits"), sym("v10")]],
                [sym("="), [sym("l31"), sym("i64")], [sym("l.and"), sym("l30"), [sym("i"), 7]]],
                [sym("="), [sym("l32"), sym("b1")], [sym("l.eq"), sym("l31"), [sym("i"), 0]]],
                [sym("br"), sym("l32"), sym("lb8"), sym("lb9")]
            ],
            [
                sym("block"),
                sym("lb8"),
                None,
                [sym("="), [sym("l33"), sym("b1")], [sym("l.lt"), sym("l30"), [sym("i"), 96]]],
                [sym("br"), sym("l33"), sym("ok"), sym("els1")]
            ],
            [
                sym("block"),
                sym("lb9"),
                None,
                [
                    sym("="),
                    [sym("l34"), sym("val")],
                    [sym("call.rt"), [sym("sym"), sym("rt_b_lt")], sym("v10"), sym("v21")]
                ],
                [sym("="), [sym("l35"), sym("i64")], [sym("l.val.bits"), sym("l34")]],
                [sym("="), [sym("l36"), sym("b1")], [sym("l.eq"), sym("l35"), [sym("i"), 7]]],
                [sym("br"), sym("l36"), sym("ok"), sym("els1")]
            ],
            [sym("block"), sym("ok"), None, [sym("ret"), sym("a")]],
            [
                sym("block"),
                sym("els1"),
                None,
                [sym("="), [sym("er"), sym("val")], [sym("h.const"), [sym("data"), sym("str_rt")]]],
                [sym("trap"), [sym("sym"), sym("user")], sym("er")]
            ]
        ],
        [
            sym("func"),
            sym("neg_constret_coll"),
            [[sym("p"), sym("b1")]],
            sym("->"),
            [sym("val")],
            [
                sym("attrs"),
                [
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
                [sym("caps")]
            ],
            [sym("block"), sym("entry"), [[sym("p"), sym("b1")]], [sym("br"), sym("p"), sym("b0"), sym("b1")]],
            [
                sym("block"),
                sym("b0"),
                None,
                [sym("="), [sym("x0"), sym("val")], [sym("h.const"), [sym("sym"), sym("a,s:b")]]],
                [sym("="), [sym("x1"), sym("val")], [sym("h.const"), [sym("sym"), sym("c")]]],
                [
                    sym("="),
                    [sym("r0"), sym("val")],
                    [sym("call.rt"), [sym("sym"), sym("rt_alloc_vec2_wasm")], sym("x0"), sym("x1")]
                ],
                [sym("ret"), sym("r0")]
            ],
            [
                sym("block"),
                sym("b1"),
                None,
                [sym("="), [sym("y0"), sym("val")], [sym("h.const"), [sym("sym"), sym("a")]]],
                [sym("="), [sym("y1"), sym("val")], [sym("h.const"), [sym("sym"), sym("b,s:c")]]],
                [
                    sym("="),
                    [sym("r1"), sym("val")],
                    [sym("call.rt"), [sym("sym"), sym("rt_alloc_vec2_wasm")], sym("y0"), sym("y1")]
                ],
                [sym("ret"), sym("r1")]
            ]
        ],
        [
            sym("func"),
            sym("pos_constret_same"),
            [[sym("p"), sym("b1")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), [sym("effects")], [sym("caps")]],
            [sym("block"), sym("entry"), [[sym("p"), sym("b1")]], [sym("br"), sym("p"), sym("b0"), sym("b1")]],
            [
                sym("block"),
                sym("b0"),
                None,
                [sym("="), [sym("x0"), sym("val")], [sym("h.const"), [sym("i"), 7]]],
                [sym("ret"), sym("x0")]
            ],
            [
                sym("block"),
                sym("b1"),
                None,
                [sym("="), [sym("x1"), sym("val")], [sym("h.const"), [sym("i"), 7]]],
                [sym("ret"), sym("x1")]
            ]
        ],
        [
            sym("func"),
            sym("pos_match2_ok"),
            [[sym("v"), sym("val")], [sym("vl"), sym("val")]],
            sym("->"),
            [sym("val")],
            [
                sym("attrs"),
                [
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
                [sym("caps")]
            ],
            [
                sym("block"),
                sym("entry"),
                [[sym("v"), sym("val")], [sym("vl"), sym("val")]],
                [sym("="), [sym("lb"), sym("i64")], [sym("l.val.bits"), sym("vl")]],
                [sym("="), [sym("c0"), sym("b1")], [sym("l.ge"), sym("lb"), [sym("i"), 8]]],
                [sym("br"), sym("c0"), sym("brt"), sym("bmf")]
            ],
            [
                sym("block"),
                sym("brt"),
                None,
                [sym("="), [sym("r"), sym("val")], [sym("call.rt"), [sym("sym"), sym("rt_wasm_vref0")], sym("v")]],
                [sym("jump"), sym("bt"), sym("r")]
            ],
            [
                sym("block"),
                sym("bt"),
                [[sym("tp"), sym("val")]],
                [sym("="), [sym("eb"), sym("i64")], [sym("l.val.bits"), sym("tp")]],
                [sym("="), [sym("ce0"), sym("b1")], [sym("l.eq"), sym("eb"), [sym("i"), 80]]],
                [sym("br"), sym("ce0"), sym("ch0"), sym("cx1")]
            ],
            [
                sym("block"),
                sym("ch0"),
                None,
                [sym("="), [sym("ci0"), sym("b1")], [sym("l.eq"), sym("lb"), [sym("i"), 16]]],
                [sym("br"), sym("ci0"), sym("a0"), sym("bma")]
            ],
            [
                sym("block"),
                sym("cx1"),
                None,
                [sym("="), [sym("xi1"), sym("b1")], [sym("l.eq"), sym("eb"), [sym("i"), 88]]],
                [sym("br"), sym("xi1"), sym("ch1"), sym("bmf")]
            ],
            [
                sym("block"),
                sym("ch1"),
                None,
                [sym("="), [sym("ci1"), sym("b1")], [sym("l.eq"), sym("lb"), [sym("i"), 16]]],
                [sym("br"), sym("ci1"), sym("a1"), sym("bma")]
            ],
            [sym("block"), sym("a0"), None, [sym("ret"), sym("v")]],
            [sym("block"), sym("a1"), None, [sym("ret"), sym("vl")]],
            [
                sym("block"),
                sym("bma"),
                None,
                [sym("="), [sym("em"), sym("val")], [sym("h.const"), [sym("data"), sym("str_ma")]]],
                [sym("trap"), [sym("sym"), sym("user")], sym("em")]
            ],
            [
                sym("block"),
                sym("bmf"),
                None,
                [sym("="), [sym("ef"), sym("val")], [sym("h.const"), [sym("data"), sym("str_mf")]]],
                [sym("trap"), [sym("sym"), sym("user")], sym("ef")]
            ]
        ]
    ]

# Return true iff AIR function `fn` contains a `call.rt` to `callee`.
# local
def xa_be_wasm_diet_fn_calls_p(fn, callee):
    blks = xa_air_fn_blocks(fn)
    nb = xa_air_v_nblks(blks)
    return xa_be_wasm_diet_blks_call_p(blks, 0, nb, callee)

# Scan `blks[bi..nb-1]` for a `call.rt` to `callee`.
# local
def xa_be_wasm_diet_blks_call_p(blks, bi, nb, callee):
    if (bi >= nb):
        return None
    else:
        is_ = xa_air_blk_insts(xa_air_v_blk_at(blks, bi))
        ni = xa_air_v_ninsts(is_)
        if al_truthy(xa_be_wasm_diet_insts_call_p(is_, 0, ni, callee)):
            return True
        else:
            return xa_be_wasm_diet_blks_call_p(blks, al_wrap((bi + 1)), nb, callee)

# Scan `insts[i..ni-1]` for a `call.rt` to `callee`.
# local
def xa_be_wasm_diet_insts_call_p(insts, i, ni, callee):
    if (i >= ni):
        return None
    else:
        ins = xa_air_v_inst_at(insts, i)
        a = xa_air_inst_args(ins)
        if (al_equal(str(xa_air_inst_op(ins)), "call.rt") and
            pairp(a) and
            al_eq(xa_air_v_op_tag(head(a)), sym("imm-sym")) and
            al_equal(str(xa_air_v_op_arg1(head(a))), callee)):
            return True
        else:
            return xa_be_wasm_diet_insts_call_p(insts, al_wrap((i + 1)), ni, callee)

# Normalize internal `"user_str"` traps back to `"user"` across `blks[bi..nb-1]` for post-diet AIR verification.
# local
def xa_be_wasm_diet_norm_ustr_blks(blks, bi, nb, acc):
    if (bi >= nb):
        return xa_air_list_to_vec(reverse(acc))
    else:
        b = xa_air_v_blk_at(blks, bi)
        tm = xa_air_blk_term(b)
        ta = (
            xa_air_term_args(tm)
            if ((not (tm is None)) and al_equal(str(xa_air_term_op(tm)), "trap"))
            else None
        )
        ntm = (
            xa_air_mk_term(
                "trap",
                [[sym("imm-sym"), "user"], nth(1, ta)],
                xa_air_term_src(tm),
                xa_air_term_attrs(tm)
            )
            if (al_num_eq(xa_list_len(ta), 2) and al_equal(str(xa_air_v_op_arg1(head(ta))), "user_str"))
            else tm
        )
        return xa_be_wasm_diet_norm_ustr_blks(blks, al_wrap((bi + 1)), nb, cons(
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

# Normalize `"user_str"` traps across all functions in `fns` for post-diet AIR verification.
# local
def xa_be_wasm_diet_norm_ustr_fns(fns, acc):
    if (fns is None):
        return reverse(acc)
    else:
        fn = head(fns)
        bs = xa_air_fn_blocks(fn)
        return xa_be_wasm_diet_norm_ustr_fns(tail(fns), cons(
            xa_air_mk_fn(
                xa_air_fn_name(fn),
                xa_air_fn_params(fn),
                xa_air_fn_rets(fn),
                xa_air_fn_effects(fn),
                xa_air_fn_caps(fn),
                xa_be_wasm_diet_norm_ustr_blks(bs, 0, xa_air_v_nblks(bs), None),
                xa_air_fn_valtbl(fn),
                xa_air_fn_valord(fn),
                xa_air_fn_blkidx(fn),
                xa_air_fn_attrs(fn)
            ),
            acc
        ))

# Verify post-diet AIR module `m` with `xa-air-verify-mod-opts` after normalizing internal `user_str` traps.
# local
def xa_be_wasm_diet_verify_post(m):
    m1 = xa_air_mk_mod(
        xa_air_mod_name(m),
        xa_air_mod_data(m),
        xa_be_wasm_diet_norm_ustr_fns(xa_air_mod_funcs(m), None),
        xa_air_mod_attrs(m)
    )
    chk = xa_air_verify_mod_opts(m1, True)
    if al_truthy(head(chk)):
        return True
    else:
        raise RuntimeError(("post-diet AIR verify failed: " + xa_air_drv_join_errs(nth(1, chk), "")))

# CLI self-test (`alien-compiler --call xa-be-wasm-diet-neg-selftest-cli`) verifying all negative diamond/guard/dedup
# counterexamples stay un-rewritten and positive rewrites pass `xa-air-verify-mod-opts` post-diet.
# !caps: (!io !try)
def xa_be_wasm_diet_neg_selftest_cli():
    pa = xa_air_parse_mod(xa_be_wasm_diet_neg_fixture_a())
    ma = (raise_err(tail(pa)) if al_truthy(xa_air_err_p(pa)) else tail(pa))
    ca = xa_air_verify_mod_opts(ma, True)
    _a0 = (True if al_truthy(head(ca)) else raise_err(xa_air_drv_join_errs(nth(1, ca), "")))
    pb = xa_air_parse_mod(xa_be_wasm_diet_neg_fixture_b())
    mb0 = (raise_err(tail(pb)) if al_truthy(xa_air_err_p(pb)) else tail(pb))
    cb = xa_air_verify_mod_opts(mb0, True)
    _b0 = (True if al_truthy(head(cb)) else raise_err(xa_air_drv_join_errs(nth(1, cb), "")))
    dmb = xa_air_build_data_map_loop(xa_air_mod_data(mb0), {})
    mb = xa_be_wasm_spec_print_mod(mb0, dmb)
    td_cmp = [None, None, None, None, None, None, None, None, map_put({}, "compact", True)]
    td_dbg = [None, None, None, None, None, None, None, None, map_put(map_put({}, "compact", True), "dbg", True)]
    oa = xa_be_wasm_spec_f64_mod(ma, None, td_cmp)
    ob = xa_be_wasm_spec_f64_mod(mb, None, td_cmp)
    obd = xa_be_wasm_spec_f64_mod(mb, None, td_dbg)
    _v1 = xa_be_wasm_diet_verify_post(oa)
    _v2 = xa_be_wasm_diet_verify_post(ob)
    _v3 = xa_be_wasm_diet_verify_post(obd)
    fa = xa_air_mod_funcs(oa)
    fb = xa_air_mod_funcs(ob)
    fbd = xa_air_mod_funcs(obd)
    ok = (
        (
            (
                (
                    (
                        (
                            (
                                (
                                    (
                                        (
                                            xa_be_wasm_diet_fn_calls_p(nth(4, fb), "rt_wasm_match_adt2")
                                            if al_num_eq(xa_air_v_nblks(xa_air_fn_blocks(nth(3, fbd))), 3)
                                            else None
                                        )
                                        if al_num_eq(xa_air_v_nblks(xa_air_fn_blocks(nth(3, fb))), 2)
                                        else None
                                    )
                                    if al_num_eq(xa_air_v_nblks(xa_air_fn_blocks(nth(2, fb))), 3)
                                    else None
                                )
                                if (not al_truthy(xa_be_wasm_diet_fn_calls_p(nth(1, fb), "rt_wasm_chk_adt")))
                                else None
                            )
                            if (not al_truthy(xa_be_wasm_diet_fn_calls_p(nth(0, fb), "rt_wasm_match_adt2")))
                            else None
                        )
                        if al_num_eq(xa_air_v_nblks(xa_air_fn_blocks(nth(4, fa))), 6)
                        else None
                    )
                    if al_num_eq(xa_air_v_nblks(xa_air_fn_blocks(nth(3, fa))), 6)
                    else None
                )
                if (not al_truthy(xa_be_wasm_diet_fn_calls_p(nth(2, fa), "rt_b_vec_len")))
                else None
            )
            if (not al_truthy(xa_be_wasm_diet_fn_calls_p(nth(1, fa), "rt_wasm_vref1")))
            else None
        )
        if (not al_truthy(xa_be_wasm_diet_fn_calls_p(nth(0, fa), "rt_wasm_vref1")))
        else None
    )
    if al_truthy(ok):
        print("[PASS] wasm compact diet negative/positive + post-diet AIR verify self-test")
        return 0
    else:
        raise RuntimeError("wasm compact diet negative/positive assertion failed")

