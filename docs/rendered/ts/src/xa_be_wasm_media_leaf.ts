// [Alien pure view (ts) | 30 fns, 0 structs | 0 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const al_truthy = (x: any) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)
function al_equal(a: any, b: any): any { // equal: structural; returns true or null
  if (a === b) return true;
  if (Array.isArray(a) !== Array.isArray(b)) return null;
  if (a instanceof Map && b instanceof Map) return (a.size === b.size && [...a].every(([k, v]) => b.has(k) && al_equal(v, b.get(k)) === true)) ? true : null;
  if (a && b && typeof a === "object" && typeof b === "object") {
    if (a.constructor !== b.constructor) return null;
    const ka = Object.keys(a), kb = Object.keys(b);
    return (ka.length === kb.length && ka.every((k) => Object.prototype.hasOwnProperty.call(b, k) && al_equal(a[k], b[k]) === true)) ? true : null;
  }
  return null;
}
const al_wrap = (x: any): any => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

/** Emit a 0xFD-prefixed SIMD128 memory instruction with `(align, offset)` memarg. */
// local
function xaR4wVmem(sub: unknown, align: unknown, off: unknown, acc: unknown): unknown {
  return xaObjWasmUleb(off, xaObjWasmUleb(align, xaObjWasmSimd(sub, acc)));
}

/** Emit `v128.load align=0 offset=off`. */
// local
function xaR4wVld(off: unknown, acc: unknown): unknown {
  return xaR4wVmem(0n, 0n, off, acc);
}

/** Emit `v128.store align=0 offset=off`. */
// local
function xaR4wVst(off: unknown, acc: unknown): unknown {
  return xaR4wVmem(11n, 0n, off, acc);
}

/** Emit `i8x16.shuffle` with 16 lane-index immediate bytes. */
// local
function xaR4wShuf(lanes: unknown, acc: unknown): unknown {
  return xaObjWasmSimdBytes(13n, lanes, acc);
}

/** Emit `v128.const` with 16 raw immediate bytes. */
// local
function xaR4wVconst(bs: unknown, acc: unknown): unknown {
  return xaObjWasmSimdBytes(12n, bs, acc);
}

/** Emit `v128.const` all-zero vector. */
// local
function xaR4wVzero(acc: unknown): unknown {
  return xaR4wVconst([0n, 0n, 0n, 0n, 0n, 0n, 0n, 0n, 0n, 0n, 0n, 0n, 0n, 0n, 0n, 0n], acc);
}

/** Emit `local.set dst (i32.wrap_i64 (local.get src))`. */
// local
function xaR4wWrap(src: unknown, dst: unknown, acc: unknown): unknown {
  return xaBeWasmAsm(acc, lget(src), op(167n), lset(dst));
}

/** Emit `local.set loc (i32.add (local.get loc) (i32.const imm))`. */
// local
function xaR4wAdd32(loc: unknown, imm: unknown, acc: unknown): unknown {
  return xaBeWasmAsm(acc, lget(loc), i32(imm), op(106n), lset(loc));
}

/** Emit `if ((local.tee loc (i32.sub (local.get loc) step)) > 0) br_if 0`. */
// local
function xaR4wLoopDec(loc: unknown, step: unknown, acc: unknown): unknown {
  return xaBeWasmAsm(acc, lget(loc), i32(step), op(107n), ltee(loc), i32(0n), op(74n), xaObjWasmBrIf(0n));
}

/** Emit a list of `n` repeated valtype bytes onto `acc`. */
// local
function xaR4wRep(n: unknown, vt: unknown, acc: unknown): unknown {
  if ((n <= 0n)) {
    return acc;
  } else {
    return xaR4wRep(al_wrap((n - 1n)), vt, cons(vt, acc));
  }
}

/** Emit one 16B/iter SIMD128 byte-op loop for `rt_r4_byte_op_hw` (locals: 6=dp, 7=ap, 8=bp, 9=rem, 11=va, 12=vb, 13=vone). */
// local
function xaR4wByteOpLoop(kind: unknown, acc: unknown): unknown {
  const a0 = xaBeWasmAsm(acc, xaObjWasmLoop(64n), lget(6n), lget(7n), xaR4wVld(0n), lget(8n), xaR4wVld(0n));
  const a1 = ((kind === 0n) ? xaObjWasmSimd(110n, a0) : ((kind === 1n) ? xaObjWasmSimd(113n, a0) : ((kind === 2n) ? xaBeWasmAsm(
    a0,
    lset(12n),
    lset(11n),
    lget(11n),
    lget(12n),
    xaObjWasmSimd(123n),
    lget(11n),
    lget(12n),
    xaObjWasmSimd(81n),
    lget(13n),
    xaObjWasmSimd(78n),
    xaObjWasmSimd(113n)
  ) : ((kind === 3n) ? xaBeWasmAsm(
    a0,
    lset(12n),
    lset(11n),
    lget(11n),
    lget(12n),
    xaObjWasmSimd(121n),
    lget(11n),
    lget(12n),
    xaObjWasmSimd(119n),
    xaObjWasmSimd(113n)
  ) : ((kind === 4n) ? xaObjWasmSimd(119n, a0) : xaObjWasmSimd(121n, a0))))));
  return xaBeWasmAsm(
    a1,
    xaR4wVst(0n),
    xaR4wAdd32(6n, 16n),
    xaR4wAdd32(7n, 16n),
    xaR4wAdd32(8n, 16n),
    xaR4wLoopDec(9n, 16n),
    end()
  );
}

/** Emit `rt_r4_byte_op_hw(op, dst, a, b, cnt16, mode) -> 0` using 16B/iter SIMD128 ops 0..5. */
// local
function xaR4wByteOpRec(): unknown {
  const body = xaBeWasmAsm(
    null,
    xaR4wWrap(1n, 6n),
    xaR4wWrap(2n, 7n),
    xaR4wWrap(3n, 8n),
    xaR4wWrap(4n, 9n),
    xaR4wWrap(0n, 10n),
    lget(10n),
    op(69n),
    if_(64n),
    xaR4wByteOpLoop(0n),
    else_(),
    lget(10n),
    i32(1n),
    op(70n),
    if_(64n),
    xaR4wByteOpLoop(1n),
    else_(),
    lget(10n),
    i32(2n),
    op(70n),
    if_(64n),
    i32(1n),
    xaObjWasmSimd(15n),
    lset(13n),
    xaR4wByteOpLoop(2n),
    else_(),
    lget(10n),
    i32(3n),
    op(70n),
    if_(64n),
    xaR4wByteOpLoop(3n),
    else_(),
    lget(10n),
    i32(4n),
    op(70n),
    if_(64n),
    xaR4wByteOpLoop(4n),
    else_(),
    xaR4wByteOpLoop(5n),
    end(),
    end(),
    end(),
    end(),
    end(),
    i64(0n)
  );
  return [
    "rt_r4_byte_op_hw",
    xaR4wRep(6n, 126n, null),
    [126n],
    [127n, 127n, 127n, 127n, 127n, 123n, 123n, 123n],
    body
  ];
}

/** Pack one 3-bit swizzle lane `k` (0..3) from local 7 (`perm`) into locals 9 (`idx4`) and 10 (`or4`). */
// local
function xaR4wSwizzleLane(k: unknown, acc: unknown): unknown {
  const sh = al_wrap((k * 3n));
  const bsh = al_wrap((k * 8n));
  return xaBeWasmAsm(
    acc,
    lget(7n),
    i32(sh),
    op(118n),
    i32(7n),
    op(113n),
    ltee(11n),
    i32(4n),
    op(72n),
    if_(127n),
    lget(11n),
    else_(),
    i32(255n),
    end(),
    i32(bsh),
    op(116n),
    lget(9n),
    op(114n),
    lset(9n),
    lget(11n),
    i32(5n),
    op(70n),
    if_(64n),
    lget(10n),
    i32(255n),
    i32(bsh),
    op(116n),
    op(114n),
    lset(10n),
    end()
  );
}

/** Emit `rt_r4_swizzle4_hw(dst, src, perm, cnt_px4, mode) -> 0` using `i8x16.swizzle` + `v128.or` at 4 px/iter. */
// local
function xaR4wSwizzle4Rec(): unknown {
  const body = xaBeWasmAsm(
    null,
    xaR4wWrap(0n, 5n),
    xaR4wWrap(1n, 6n),
    xaR4wWrap(2n, 7n),
    xaR4wWrap(3n, 8n),
    xaR4wSwizzleLane(0n),
    xaR4wSwizzleLane(1n),
    xaR4wSwizzleLane(2n),
    xaR4wSwizzleLane(3n),
    lget(9n),
    xaObjWasmSimd(17n),
    xaR4wVconst([0n, 0n, 0n, 0n, 4n, 4n, 4n, 4n, 8n, 8n, 8n, 8n, 12n, 12n, 12n, 12n]),
    xaObjWasmSimd(112n),
    lset(12n),
    lget(10n),
    xaObjWasmSimd(17n),
    lset(13n),
    xaObjWasmLoop(64n),
    lget(5n),
    lget(6n),
    xaR4wVld(0n),
    lget(12n),
    xaObjWasmSimd(14n),
    lget(13n),
    xaObjWasmSimd(80n),
    xaR4wVst(0n),
    xaR4wAdd32(5n, 16n),
    xaR4wAdd32(6n, 16n),
    xaR4wLoopDec(8n, 4n),
    end(),
    i64(0n)
  );
  return [
    "rt_r4_swizzle4_hw",
    xaR4wRep(5n, 126n, null),
    [126n],
    [127n, 127n, 127n, 127n, 127n, 127n, 127n, 123n, 123n],
    body
  ];
}

/** Emit the 2-channel 16-pixel deinterleave loop onto `acc` (6=d0, 7=d1, 10=sp, 11=rem, 14=v0, 15=v1). */
// local
function xaR4wDeint2Loop(acc: unknown): unknown {
  return xaBeWasmAsm(
    acc,
    xaObjWasmLoop(64n),
    lget(10n),
    xaR4wVld(0n),
    lset(14n),
    lget(10n),
    xaR4wVld(16n),
    lset(15n),
    lget(6n),
    lget(14n),
    lget(15n),
    xaR4wShuf([0n, 2n, 4n, 6n, 8n, 10n, 12n, 14n, 16n, 18n, 20n, 22n, 24n, 26n, 28n, 30n]),
    xaR4wVst(0n),
    lget(7n),
    lget(14n),
    lget(15n),
    xaR4wShuf([1n, 3n, 5n, 7n, 9n, 11n, 13n, 15n, 17n, 19n, 21n, 23n, 25n, 27n, 29n, 31n]),
    xaR4wVst(0n),
    xaR4wAdd32(6n, 16n),
    xaR4wAdd32(7n, 16n),
    xaR4wAdd32(10n, 32n),
    xaR4wLoopDec(11n, 16n),
    end()
  );
}

/** Emit the 3-channel 16-pixel deinterleave loop onto `acc` (6..8=d0..d2, 10=sp, 11=rem, 14..16=v0..v2). */
// local
function xaR4wDeint3Loop(acc: unknown): unknown {
  return xaBeWasmAsm(
    acc,
    xaObjWasmLoop(64n),
    lget(10n),
    xaR4wVld(0n),
    lset(14n),
    lget(10n),
    xaR4wVld(16n),
    lset(15n),
    lget(10n),
    xaR4wVld(32n),
    lset(16n),
    lget(6n),
    lget(14n),
    lget(15n),
    xaR4wShuf([0n, 3n, 6n, 9n, 12n, 15n, 18n, 21n, 24n, 27n, 30n, 0n, 0n, 0n, 0n, 0n]),
    lget(16n),
    xaR4wShuf([0n, 1n, 2n, 3n, 4n, 5n, 6n, 7n, 8n, 9n, 10n, 17n, 20n, 23n, 26n, 29n]),
    xaR4wVst(0n),
    lget(7n),
    lget(14n),
    lget(15n),
    xaR4wShuf([1n, 4n, 7n, 10n, 13n, 16n, 19n, 22n, 25n, 28n, 31n, 0n, 0n, 0n, 0n, 0n]),
    lget(16n),
    xaR4wShuf([0n, 1n, 2n, 3n, 4n, 5n, 6n, 7n, 8n, 9n, 10n, 18n, 21n, 24n, 27n, 30n]),
    xaR4wVst(0n),
    lget(8n),
    lget(14n),
    lget(15n),
    xaR4wShuf([2n, 5n, 8n, 11n, 14n, 17n, 20n, 23n, 26n, 29n, 0n, 0n, 0n, 0n, 0n, 0n]),
    lget(16n),
    xaR4wShuf([0n, 1n, 2n, 3n, 4n, 5n, 6n, 7n, 8n, 9n, 16n, 19n, 22n, 25n, 28n, 31n]),
    xaR4wVst(0n),
    xaR4wAdd32(6n, 16n),
    xaR4wAdd32(7n, 16n),
    xaR4wAdd32(8n, 16n),
    xaR4wAdd32(10n, 48n),
    xaR4wLoopDec(11n, 16n),
    end()
  );
}

/** Emit the 4-channel 16-pixel deinterleave loop onto `acc` (6..9=d0..d3, 10=sp, 11=rem, 14..21=v0..v3,t0..t3). */
// local
function xaR4wDeint4Loop(acc: unknown): unknown {
  const lo8 = [0n, 1n, 2n, 3n, 4n, 5n, 6n, 7n, 16n, 17n, 18n, 19n, 20n, 21n, 22n, 23n];
  const hi8 = [8n, 9n, 10n, 11n, 12n, 13n, 14n, 15n, 24n, 25n, 26n, 27n, 28n, 29n, 30n, 31n];
  const g01 = [0n, 4n, 8n, 12n, 16n, 20n, 24n, 28n, 1n, 5n, 9n, 13n, 17n, 21n, 25n, 29n];
  const g23 = [2n, 6n, 10n, 14n, 18n, 22n, 26n, 30n, 3n, 7n, 11n, 15n, 19n, 23n, 27n, 31n];
  return xaBeWasmAsm(
    acc,
    xaObjWasmLoop(64n),
    lget(10n),
    xaR4wVld(0n),
    lset(14n),
    lget(10n),
    xaR4wVld(16n),
    lset(15n),
    lget(10n),
    xaR4wVld(32n),
    lset(16n),
    lget(10n),
    xaR4wVld(48n),
    lset(17n),
    lget(14n),
    lget(15n),
    xaR4wShuf(g01),
    lset(18n),
    lget(16n),
    lget(17n),
    xaR4wShuf(g01),
    lset(19n),
    lget(14n),
    lget(15n),
    xaR4wShuf(g23),
    lset(20n),
    lget(16n),
    lget(17n),
    xaR4wShuf(g23),
    lset(21n),
    lget(6n),
    lget(18n),
    lget(19n),
    xaR4wShuf(lo8),
    xaR4wVst(0n),
    lget(7n),
    lget(18n),
    lget(19n),
    xaR4wShuf(hi8),
    xaR4wVst(0n),
    lget(8n),
    lget(20n),
    lget(21n),
    xaR4wShuf(lo8),
    xaR4wVst(0n),
    lget(9n),
    lget(20n),
    lget(21n),
    xaR4wShuf(hi8),
    xaR4wVst(0n),
    xaR4wAdd32(6n, 16n),
    xaR4wAdd32(7n, 16n),
    xaR4wAdd32(8n, 16n),
    xaR4wAdd32(9n, 16n),
    xaR4wAdd32(10n, 64n),
    xaR4wLoopDec(11n, 16n),
    end()
  );
}

/** Emit `rt_r4_deinterleave_hw(dst, dstr, src, ch, cnt16, mode) -> 0` using `i8x16.shuffle` at 16 px/iter. */
// local
function xaR4wDeinterleaveRec(): unknown {
  const body = xaBeWasmAsm(
    null,
    xaR4wWrap(0n, 6n),
    xaR4wWrap(1n, 13n),
    xaR4wWrap(2n, 10n),
    xaR4wWrap(3n, 12n),
    xaR4wWrap(4n, 11n),
    lget(6n),
    lget(13n),
    op(106n),
    ltee(7n),
    lget(13n),
    op(106n),
    ltee(8n),
    lget(13n),
    op(106n),
    lset(9n),
    lget(12n),
    i32(2n),
    op(70n),
    if_(64n),
    xaR4wDeint2Loop(),
    else_(),
    lget(12n),
    i32(3n),
    op(70n),
    if_(64n),
    xaR4wDeint3Loop(),
    else_(),
    xaR4wDeint4Loop(),
    end(),
    end(),
    i64(0n)
  );
  return [
    "rt_r4_deinterleave_hw",
    xaR4wRep(6n, 126n, null),
    [126n],
    xaR4wRep(8n, 127n, xaR4wRep(8n, 123n, null)),
    body
  ];
}

/** Emit the 2-channel 16-pixel interleave loop onto `acc` (6=dp, 7=s0, 8=s1, 11=rem, 14=c0, 15=c1). */
// local
function xaR4wInt2Loop(acc: unknown): unknown {
  return xaBeWasmAsm(
    acc,
    xaObjWasmLoop(64n),
    lget(7n),
    xaR4wVld(0n),
    lset(14n),
    lget(8n),
    xaR4wVld(0n),
    lset(15n),
    lget(6n),
    lget(14n),
    lget(15n),
    xaR4wShuf([0n, 16n, 1n, 17n, 2n, 18n, 3n, 19n, 4n, 20n, 5n, 21n, 6n, 22n, 7n, 23n]),
    xaR4wVst(0n),
    lget(6n),
    lget(14n),
    lget(15n),
    xaR4wShuf([8n, 24n, 9n, 25n, 10n, 26n, 11n, 27n, 12n, 28n, 13n, 29n, 14n, 30n, 15n, 31n]),
    xaR4wVst(16n),
    xaR4wAdd32(6n, 32n),
    xaR4wAdd32(7n, 16n),
    xaR4wAdd32(8n, 16n),
    xaR4wLoopDec(11n, 16n),
    end()
  );
}

/** Emit the 3-channel 16-pixel interleave loop onto `acc` (6=dp, 7..9=s0..s2, 11=rem, 14..16=c0..c2). */
// local
function xaR4wInt3Loop(acc: unknown): unknown {
  return xaBeWasmAsm(
    acc,
    xaObjWasmLoop(64n),
    lget(7n),
    xaR4wVld(0n),
    lset(14n),
    lget(8n),
    xaR4wVld(0n),
    lset(15n),
    lget(9n),
    xaR4wVld(0n),
    lset(16n),
    lget(6n),
    lget(14n),
    lget(15n),
    xaR4wShuf([0n, 16n, 0n, 1n, 17n, 0n, 2n, 18n, 0n, 3n, 19n, 0n, 4n, 20n, 0n, 5n]),
    lget(16n),
    xaR4wShuf([0n, 1n, 16n, 3n, 4n, 17n, 6n, 7n, 18n, 9n, 10n, 19n, 12n, 13n, 20n, 15n]),
    xaR4wVst(0n),
    lget(6n),
    lget(14n),
    lget(15n),
    xaR4wShuf([21n, 0n, 6n, 22n, 0n, 7n, 23n, 0n, 8n, 24n, 0n, 9n, 25n, 0n, 10n, 26n]),
    lget(16n),
    xaR4wShuf([0n, 21n, 2n, 3n, 22n, 5n, 6n, 23n, 8n, 9n, 24n, 11n, 12n, 25n, 14n, 15n]),
    xaR4wVst(16n),
    lget(6n),
    lget(14n),
    lget(15n),
    xaR4wShuf([0n, 11n, 27n, 0n, 12n, 28n, 0n, 13n, 29n, 0n, 14n, 30n, 0n, 15n, 31n, 0n]),
    lget(16n),
    xaR4wShuf([26n, 1n, 2n, 27n, 4n, 5n, 28n, 7n, 8n, 29n, 10n, 11n, 30n, 13n, 14n, 31n]),
    xaR4wVst(32n),
    xaR4wAdd32(6n, 48n),
    xaR4wAdd32(7n, 16n),
    xaR4wAdd32(8n, 16n),
    xaR4wAdd32(9n, 16n),
    xaR4wLoopDec(11n, 16n),
    end()
  );
}

/** Emit the 4-channel 16-pixel interleave loop onto `acc` (6=dp, 7..10=s0..s3, 11=rem, 14..21=c0..c3,t0..t3). */
// local
function xaR4wInt4Loop(acc: unknown): unknown {
  const z0 = [0n, 16n, 1n, 17n, 2n, 18n, 3n, 19n, 4n, 20n, 5n, 21n, 6n, 22n, 7n, 23n];
  const z1 = [8n, 24n, 9n, 25n, 10n, 26n, 11n, 27n, 12n, 28n, 13n, 29n, 14n, 30n, 15n, 31n];
  const w0 = [0n, 1n, 16n, 17n, 2n, 3n, 18n, 19n, 4n, 5n, 20n, 21n, 6n, 7n, 22n, 23n];
  const w1 = [8n, 9n, 24n, 25n, 10n, 11n, 26n, 27n, 12n, 13n, 28n, 29n, 14n, 15n, 30n, 31n];
  return xaBeWasmAsm(
    acc,
    xaObjWasmLoop(64n),
    lget(7n),
    xaR4wVld(0n),
    lset(14n),
    lget(8n),
    xaR4wVld(0n),
    lset(15n),
    lget(9n),
    xaR4wVld(0n),
    lset(16n),
    lget(10n),
    xaR4wVld(0n),
    lset(17n),
    lget(14n),
    lget(15n),
    xaR4wShuf(z0),
    lset(18n),
    lget(14n),
    lget(15n),
    xaR4wShuf(z1),
    lset(19n),
    lget(16n),
    lget(17n),
    xaR4wShuf(z0),
    lset(20n),
    lget(16n),
    lget(17n),
    xaR4wShuf(z1),
    lset(21n),
    lget(6n),
    lget(18n),
    lget(20n),
    xaR4wShuf(w0),
    xaR4wVst(0n),
    lget(6n),
    lget(18n),
    lget(20n),
    xaR4wShuf(w1),
    xaR4wVst(16n),
    lget(6n),
    lget(19n),
    lget(21n),
    xaR4wShuf(w0),
    xaR4wVst(32n),
    lget(6n),
    lget(19n),
    lget(21n),
    xaR4wShuf(w1),
    xaR4wVst(48n),
    xaR4wAdd32(6n, 64n),
    xaR4wAdd32(7n, 16n),
    xaR4wAdd32(8n, 16n),
    xaR4wAdd32(9n, 16n),
    xaR4wAdd32(10n, 16n),
    xaR4wLoopDec(11n, 16n),
    end()
  );
}

/** Emit `rt_r4_interleave_hw(dst, src, sstr, ch, cnt16, mode) -> 0` using `i8x16.shuffle` at 16 px/iter. */
// local
function xaR4wInterleaveRec(): unknown {
  const body = xaBeWasmAsm(
    null,
    xaR4wWrap(0n, 6n),
    xaR4wWrap(1n, 7n),
    xaR4wWrap(2n, 13n),
    xaR4wWrap(3n, 12n),
    xaR4wWrap(4n, 11n),
    lget(7n),
    lget(13n),
    op(106n),
    ltee(8n),
    lget(13n),
    op(106n),
    ltee(9n),
    lget(13n),
    op(106n),
    lset(10n),
    lget(12n),
    i32(2n),
    op(70n),
    if_(64n),
    xaR4wInt2Loop(),
    else_(),
    lget(12n),
    i32(3n),
    op(70n),
    if_(64n),
    xaR4wInt3Loop(),
    else_(),
    xaR4wInt4Loop(),
    end(),
    end(),
    i64(0n)
  );
  return [
    "rt_r4_interleave_hw",
    xaR4wRep(6n, 126n, null),
    [126n],
    xaR4wRep(8n, 127n, xaR4wRep(8n, 123n, null)),
    body
  ];
}

/** Emit the 7-stride 16B lane loader for `rt_r4_macc_u8_hw` (12=cur_p, 13=stk, 23=v, 27=t0, 28=t1). */
// local
function xaR4wMaccLoad(acc: unknown): unknown {
  return xaBeWasmAsm(
    acc,
    lget(13n),
    i32(1n),
    op(70n),
    if_(64n),
    lget(12n),
    xaR4wVld(0n),
    lset(23n),
    xaR4wAdd32(12n, 16n),
    else_(),
    lget(13n),
    i32(-4n),
    op(70n),
    if_(64n),
    lget(12n),
    xaR4wVld(0n),
    ltee(27n),
    lget(27n),
    xaR4wShuf([0n, 0n, 2n, 2n, 4n, 4n, 6n, 6n, 8n, 8n, 10n, 10n, 12n, 12n, 14n, 14n]),
    lset(23n),
    xaR4wAdd32(12n, 16n),
    else_(),
    lget(13n),
    i32(-2n),
    op(70n),
    if_(64n),
    lget(12n),
    xaR4wVmem(93n, 0n, 0n),
    ltee(27n),
    lget(27n),
    xaR4wShuf([0n, 0n, 1n, 1n, 2n, 2n, 3n, 3n, 4n, 4n, 5n, 5n, 6n, 6n, 7n, 7n]),
    lset(23n),
    xaR4wAdd32(12n, 8n),
    else_(),
    lget(13n),
    op(69n),
    if_(64n),
    lget(12n),
    xaR4wVmem(7n, 0n, 0n),
    lset(23n),
    else_(),
    lget(13n),
    i32(2n),
    op(70n),
    if_(64n),
    lget(12n),
    xaR4wVld(0n),
    lget(12n),
    xaR4wVld(16n),
    xaR4wShuf([0n, 2n, 4n, 6n, 8n, 10n, 12n, 14n, 16n, 18n, 20n, 22n, 24n, 26n, 28n, 30n]),
    lset(23n),
    xaR4wAdd32(12n, 32n),
    else_(),
    lget(13n),
    i32(3n),
    op(70n),
    if_(64n),
    lget(12n),
    xaR4wVld(0n),
    lget(12n),
    xaR4wVld(16n),
    xaR4wShuf([0n, 3n, 6n, 9n, 12n, 15n, 18n, 21n, 24n, 27n, 30n, 0n, 0n, 0n, 0n, 0n]),
    lget(12n),
    xaR4wVld(32n),
    xaR4wShuf([0n, 1n, 2n, 3n, 4n, 5n, 6n, 7n, 8n, 9n, 10n, 17n, 20n, 23n, 26n, 29n]),
    lset(23n),
    xaR4wAdd32(12n, 48n),
    else_(),
    lget(12n),
    xaR4wVld(0n),
    lget(12n),
    xaR4wVld(16n),
    xaR4wShuf([0n, 4n, 8n, 12n, 16n, 20n, 24n, 28n, 0n, 0n, 0n, 0n, 0n, 0n, 0n, 0n]),
    lset(27n),
    lget(12n),
    xaR4wVld(32n),
    lget(12n),
    xaR4wVld(48n),
    xaR4wShuf([0n, 4n, 8n, 12n, 16n, 20n, 24n, 28n, 0n, 0n, 0n, 0n, 0n, 0n, 0n, 0n]),
    lset(28n),
    lget(27n),
    lget(28n),
    xaR4wShuf([0n, 1n, 2n, 3n, 4n, 5n, 6n, 7n, 16n, 17n, 18n, 19n, 20n, 21n, 22n, 23n]),
    lset(23n),
    xaR4wAdd32(12n, 64n),
    end(),
    end(),
    end(),
    end(),
    end(),
    end()
  );
}

/** Emit `acc_loc = i32x4.add(acc_loc, i32x4.mul(extend(src_loc), vc))` for one quarter of 16 bytes. */
// local
function xaR4wMaccQ(accLoc: unknown, srcLoc: unknown, extOp: unknown, acc: unknown): unknown {
  return xaBeWasmAsm(
    acc,
    lget(accLoc),
    lget(srcLoc),
    xaObjWasmSimd(extOp),
    lget(24n),
    xaObjWasmSimd(181n),
    xaObjWasmSimd(174n),
    lset(accLoc)
  );
}

/** Emit `rt_r4_macc_u8_hw(dst, ptrs, spec, cnt16, mode) -> 0` with exact 32-bit SIMD128 accumulation at 16 B/iter. */
// local
function xaR4wMaccU8Rec(): unknown {
  const body = xaBeWasmAsm(
    null,
    xaR4wWrap(0n, 5n),
    xaR4wWrap(1n, 6n),
    xaR4wWrap(2n, 7n),
    xaR4wWrap(3n, 8n),
    lget(6n),
    mem(40n, 2n, 0n),
    lset(14n),
    lget(6n),
    mem(40n, 2n, 8n),
    lset(15n),
    lget(6n),
    mem(40n, 2n, 16n),
    lset(16n),
    lget(6n),
    mem(40n, 2n, 24n),
    lset(17n),
    lget(7n),
    mem(40n, 2n, 0n),
    lset(9n),
    lget(7n),
    mem(40n, 2n, 80n),
    xaObjWasmSimd(17n),
    lset(18n),
    lget(7n),
    mem(40n, 2n, 88n),
    lset(10n),
    xaObjWasmLoop(64n),
    lget(18n),
    lset(19n),
    lget(18n),
    lset(20n),
    lget(18n),
    lset(21n),
    lget(18n),
    lset(22n),
    i32(0n),
    lset(11n),
    xaObjWasmLoop(64n),
    lget(11n),
    op(69n),
    if_(127n),
    lget(14n),
    else_(),
    lget(11n),
    i32(1n),
    op(70n),
    if_(127n),
    lget(15n),
    else_(),
    lget(11n),
    i32(2n),
    op(70n),
    if_(127n),
    lget(16n),
    else_(),
    lget(17n),
    end(),
    end(),
    end(),
    lset(12n),
    lget(7n),
    lget(11n),
    i32(3n),
    op(116n),
    op(106n),
    mem(40n, 2n, 48n),
    lset(13n),
    xaR4wMaccLoad(),
    lget(11n),
    op(69n),
    if_(64n),
    lget(12n),
    lset(14n),
    else_(),
    lget(11n),
    i32(1n),
    op(70n),
    if_(64n),
    lget(12n),
    lset(15n),
    else_(),
    lget(11n),
    i32(2n),
    op(70n),
    if_(64n),
    lget(12n),
    lset(16n),
    else_(),
    lget(12n),
    lset(17n),
    end(),
    end(),
    end(),
    lget(7n),
    lget(11n),
    i32(3n),
    op(116n),
    op(106n),
    mem(40n, 2n, 16n),
    xaObjWasmSimd(17n),
    lset(24n),
    lget(23n),
    xaObjWasmSimd(137n),
    lset(25n),
    lget(23n),
    xaObjWasmSimd(138n),
    lset(26n),
    xaR4wMaccQ(19n, 25n, 169n),
    xaR4wMaccQ(20n, 25n, 170n),
    xaR4wMaccQ(21n, 26n, 169n),
    xaR4wMaccQ(22n, 26n, 170n),
    lget(11n),
    i32(1n),
    op(106n),
    ltee(11n),
    lget(9n),
    op(72n),
    xaObjWasmBrIf(0n),
    end(),
    lget(5n),
    lget(19n),
    lget(10n),
    xaObjWasmSimd(172n),
    lget(20n),
    lget(10n),
    xaObjWasmSimd(172n),
    xaObjWasmSimd(133n),
    lget(21n),
    lget(10n),
    xaObjWasmSimd(172n),
    lget(22n),
    lget(10n),
    xaObjWasmSimd(172n),
    xaObjWasmSimd(133n),
    xaObjWasmSimd(102n),
    xaR4wVst(0n),
    xaR4wAdd32(5n, 16n),
    xaR4wLoopDec(8n, 16n),
    end(),
    i64(0n)
  );
  return [
    "rt_r4_macc_u8_hw",
    xaR4wRep(5n, 126n, null),
    [126n],
    xaR4wRep(13n, 127n, xaR4wRep(11n, 123n, null)),
    body
  ];
}

/** Finalize one 64-bit accumulator lane of `rt_r4_resample_h_hw` and store clamped i32 at `[dp + off]`. */
// local
function xaR4wRhStoreLane(vloc: unknown, lane: unknown, off: unknown, acc: unknown): unknown {
  return xaBeWasmAsm(
    acc,
    lget(6n),
    lget(vloc),
    xaObjWasmSimdLane(29n, lane),
    lset(19n),
    lget(13n),
    if_(126n),
    lget(19n),
    i64(8n),
    op(134n),
    lget(17n),
    op(124n),
    lget(18n),
    op(128n),
    else_(),
    lget(19n),
    lget(17n),
    op(124n),
    lget(18n),
    op(135n),
    end(),
    ltee(19n),
    i64(-2147483648n),
    op(83n),
    if_(126n),
    i64(-2147483648n),
    else_(),
    lget(19n),
    i64(2147483647n),
    op(85n),
    if_(126n),
    i64(2147483647n),
    else_(),
    lget(19n),
    end(),
    end(),
    op(167n),
    mem(54n, 2n, off)
  );
}

/** Emit `rt_r4_resample_h_hw(dst16, src, tidx, tw, toff, params) -> 0` using exact 64-bit `i64x2.extmul` (ch == 4). */
// local
function xaR4wResampleHRec(): unknown {
  const body = xaBeWasmAsm(
    null,
    xaR4wWrap(0n, 6n),
    xaR4wWrap(1n, 7n),
    xaR4wWrap(2n, 8n),
    xaR4wWrap(3n, 9n),
    xaR4wWrap(4n, 10n),
    xaR4wWrap(5n, 11n),
    lget(11n),
    mem(40n, 2n, 0n),
    lset(12n),
    lget(11n),
    mem(40n, 2n, 16n),
    lset(13n),
    lget(11n),
    mem(41n, 3n, 24n),
    lset(17n),
    lget(11n),
    mem(41n, 3n, 32n),
    lset(18n),
    i32(0n),
    lset(14n),
    xaObjWasmBlock(64n),
    xaObjWasmLoop(64n),
    lget(14n),
    lget(12n),
    op(78n),
    xaObjWasmBrIf(1n),
    lget(10n),
    lget(14n),
    i32(3n),
    op(116n),
    op(106n),
    mem(40n, 2n, 0n),
    lset(15n),
    lget(10n),
    lget(14n),
    i32(3n),
    op(116n),
    op(106n),
    mem(40n, 2n, 8n),
    lset(16n),
    xaR4wVzero(),
    lset(20n),
    xaR4wVzero(),
    lset(21n),
    xaObjWasmBlock(64n),
    xaObjWasmLoop(64n),
    lget(15n),
    lget(16n),
    op(78n),
    xaObjWasmBrIf(1n),
    lget(7n),
    lget(8n),
    lget(15n),
    i32(3n),
    op(116n),
    op(106n),
    mem(40n, 2n, 0n),
    i32(2n),
    op(116n),
    op(106n),
    xaR4wVmem(92n, 0n, 0n),
    xaObjWasmSimd(137n),
    xaObjWasmSimd(169n),
    lset(22n),
    lget(9n),
    lget(15n),
    i32(3n),
    op(116n),
    op(106n),
    mem(40n, 2n, 0n),
    xaObjWasmSimd(17n),
    lset(23n),
    lget(20n),
    lget(22n),
    lget(23n),
    xaObjWasmSimd(220n),
    xaObjWasmSimd(206n),
    lset(20n),
    lget(21n),
    lget(22n),
    lget(23n),
    xaObjWasmSimd(221n),
    xaObjWasmSimd(206n),
    lset(21n),
    xaR4wAdd32(15n, 1n),
    br(0n),
    end(),
    end(),
    xaR4wRhStoreLane(20n, 0n, 0n),
    xaR4wRhStoreLane(20n, 1n, 4n),
    xaR4wRhStoreLane(21n, 0n, 8n),
    xaR4wRhStoreLane(21n, 1n, 12n),
    xaR4wAdd32(6n, 16n),
    xaR4wAdd32(14n, 1n),
    br(0n),
    end(),
    end(),
    i64(0n)
  );
  return [
    "rt_r4_resample_h_hw",
    xaR4wRep(6n, 126n, null),
    [126n],
    xaR4wRep(11n, 127n, xaR4wRep(3n, 126n, xaR4wRep(4n, 123n, null))),
    body
  ];
}

/** Finalize one 64-bit accumulator lane of `rt_r4_resample_v16_hw` and store clamped u8 at `[dp + off]`. */
// local
function xaR4wRvStoreLane(vloc: unknown, lane: unknown, off: unknown, acc: unknown): unknown {
  return xaBeWasmAsm(
    acc,
    lget(6n),
    lget(vloc),
    xaObjWasmSimdLane(29n, lane),
    lget(19n),
    op(124n),
    lset(21n),
    lget(14n),
    if_(126n),
    lget(21n),
    i64(0n),
    op(87n),
    if_(126n),
    i64(0n),
    else_(),
    lget(21n),
    lget(20n),
    op(128n),
    end(),
    else_(),
    lget(21n),
    lget(20n),
    op(135n),
    end(),
    ltee(21n),
    i64(0n),
    op(83n),
    if_(126n),
    i64(0n),
    else_(),
    lget(21n),
    i64(255n),
    op(85n),
    if_(126n),
    i64(255n),
    else_(),
    lget(21n),
    end(),
    end(),
    op(167n),
    mem(58n, 0n, off)
  );
}

/** Emit `rt_r4_resample_v16_hw(dst, hbuf, hstr, tidx, tw, desc) -> 0` using exact 64-bit `i64x2.extmul` at 4 B/iter. */
// local
function xaR4wResampleV16Rec(): unknown {
  const body = xaBeWasmAsm(
    null,
    xaR4wWrap(0n, 6n),
    xaR4wWrap(1n, 7n),
    xaR4wWrap(2n, 8n),
    xaR4wWrap(3n, 9n),
    xaR4wWrap(4n, 10n),
    xaR4wWrap(5n, 11n),
    lget(11n),
    mem(40n, 2n, 8n),
    lset(12n),
    lget(11n),
    mem(40n, 2n, 16n),
    lset(18n),
    lget(11n),
    mem(40n, 2n, 24n),
    lset(17n),
    lget(11n),
    mem(40n, 2n, 32n),
    lset(13n),
    lget(11n),
    mem(40n, 2n, 40n),
    lset(14n),
    lget(11n),
    mem(41n, 3n, 48n),
    lset(19n),
    lget(11n),
    mem(41n, 3n, 56n),
    lset(20n),
    i32(0n),
    lset(15n),
    xaObjWasmBlock(64n),
    xaObjWasmLoop(64n),
    lget(15n),
    lget(12n),
    op(78n),
    xaObjWasmBrIf(1n),
    lget(18n),
    lset(16n),
    xaR4wVzero(),
    lset(22n),
    xaR4wVzero(),
    lset(23n),
    xaObjWasmBlock(64n),
    xaObjWasmLoop(64n),
    lget(16n),
    lget(17n),
    op(78n),
    xaObjWasmBrIf(1n),
    lget(7n),
    lget(9n),
    lget(16n),
    i32(3n),
    op(116n),
    op(106n),
    mem(40n, 2n, 0n),
    lget(13n),
    op(107n),
    lget(8n),
    op(108n),
    lget(15n),
    op(106n),
    i32(2n),
    op(116n),
    op(106n),
    xaR4wVld(0n),
    lset(24n),
    lget(10n),
    lget(16n),
    i32(3n),
    op(116n),
    op(106n),
    mem(40n, 2n, 0n),
    xaObjWasmSimd(17n),
    lset(25n),
    lget(22n),
    lget(24n),
    lget(25n),
    xaObjWasmSimd(220n),
    xaObjWasmSimd(206n),
    lset(22n),
    lget(23n),
    lget(24n),
    lget(25n),
    xaObjWasmSimd(221n),
    xaObjWasmSimd(206n),
    lset(23n),
    xaR4wAdd32(16n, 1n),
    br(0n),
    end(),
    end(),
    xaR4wRvStoreLane(22n, 0n, 0n),
    xaR4wRvStoreLane(22n, 1n, 1n),
    xaR4wRvStoreLane(23n, 0n, 2n),
    xaR4wRvStoreLane(23n, 1n, 3n),
    xaR4wAdd32(6n, 4n),
    xaR4wAdd32(15n, 4n),
    br(0n),
    end(),
    end(),
    i64(0n)
  );
  return [
    "rt_r4_resample_v16_hw",
    xaR4wRep(6n, 126n, null),
    [126n],
    xaR4wRep(13n, 127n, xaR4wRep(3n, 126n, xaR4wRep(4n, 123n, null))),
    body
  ];
}

/** Dispatch Wasm32 SIMD128 R4 media leaf routines and `rt_media_hw_probe`; returns nil when not overridden. */
export function xaBeWasmMediaLeafRec(nm: unknown, ns: unknown): unknown {
  if (al_equal(nm, "rt_media_hw_probe")) {
    return [nm, [126n], [126n], null, xaObjWasmI64Const((al_truthy(ns) ? 0n : 1n), null)];
  } else if (al_truthy(ns)) {
    return null;
  } else if (al_equal(nm, "rt_r4_byte_op_hw")) {
    return xaR4wByteOpRec();
  } else if (al_equal(nm, "rt_r4_swizzle4_hw")) {
    return xaR4wSwizzle4Rec();
  } else if (al_equal(nm, "rt_r4_deinterleave_hw")) {
    return xaR4wDeinterleaveRec();
  } else if (al_equal(nm, "rt_r4_interleave_hw")) {
    return xaR4wInterleaveRec();
  } else if (al_equal(nm, "rt_r4_macc_u8_hw")) {
    return xaR4wMaccU8Rec();
  } else if (al_equal(nm, "rt_r4_resample_h_hw")) {
    return xaR4wResampleHRec();
  } else if (al_equal(nm, "rt_r4_resample_v16_hw")) {
    return xaR4wResampleV16Rec();
  } else {
    return null;
  }
}

