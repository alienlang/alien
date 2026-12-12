// [Alien pure view (ts) | 60 fns, 0 structs | 0 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s: string): symbol => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
const al_str = (x: any): string => (typeof x === "symbol" ? (Symbol.keyFor(x) ?? x.description ?? "") : (x === null ? "nil" : (x === true ? "t" : (x === false ? "nil" : String(x))))); // str: symbols by name, nil/bool as nil/t, integers without n
const al_truthy = (x: any) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)
const al_bool = (x: any): any => (x ? true : null); // Alien predicates return true or null (nil)
const al_or = (a: any, b: any) => (al_truthy(a) ? a : b()); // Alien `or`: first non-nil operand
const al_eq = (a: any, b: any): any => (a === b ? true : null); // eq: identity (numbers by value; returns true or null)
function al_equal(a: any, b: any): any { // equal: structural (NaN != NaN even in shared containers); returns true or null
  if (a === null || typeof a !== "object") return a === b ? true : null;
  if (b === null || typeof b !== "object") return null;
  if (Array.isArray(a) !== Array.isArray(b)) return null;
  if (a instanceof Map && b instanceof Map) return (a.size === b.size && [...a].every(([k, v]) => b.has(k) && al_equal(k, k) === true && al_equal(v, b.get(k)) === true)) ? true : null;
  if (a.constructor !== b.constructor) return null;
  const ka = Object.keys(a), kb = Object.keys(b);
  return (ka.length === kb.length && ka.every((k) => Object.prototype.hasOwnProperty.call(b, k) && al_equal(a[k], b[k]) === true)) ? true : null;
}
function al_mod(a: any, b: any): any { // integer floored modulo: result has the sign of b
  if (typeof a !== "bigint" || typeof b !== "bigint") throw new TypeError("mod expects integer operands");
  if (b === 0n) throw new Error("division by zero");
  const m = a % b;
  return (m !== 0n && (m < 0n) !== (b < 0n)) ? m + b : m;
}
const al_wrap = (x: any): any => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

/** Emit a 0xFD-prefixed SIMD128 memory instruction with (align, offset) memarg. */
// local
function xaR5wVmem(sub: unknown, align: unknown, off: unknown, acc: unknown): unknown {
  return xaObjWasmUleb(off, xaObjWasmUleb(align, xaObjWasmSimd(sub, acc)));
}

/** Emit v128.load align=0 offset=off. */
// local
function xaR5wVld(off: unknown, acc: unknown): unknown {
  return xaR5wVmem(0n, 0n, off, acc);
}

/** Emit v128.store align=0 offset=off. */
// local
function xaR5wVst(off: unknown, acc: unknown): unknown {
  return xaR5wVmem(11n, 0n, off, acc);
}

/** Emit v128.load32_zero align=0 offset=off (sub=92). */
// local
function xaR5wVld32z(off: unknown, acc: unknown): unknown {
  return xaR5wVmem(92n, 0n, off, acc);
}

/** Emit v128.load64_zero align=0 offset=off (sub=93). */
// local
function xaR5wVld64z(off: unknown, acc: unknown): unknown {
  return xaR5wVmem(93n, 0n, off, acc);
}

/** Emit v128.store16/32/64_lane (sub=89/90/91) align=0 offset=off lane=lane. */
// local
function xaR5wVstLane(sub: unknown, off: unknown, lane: unknown, acc: unknown): unknown {
  return cons(lane, xaR5wVmem(sub, 0n, off, acc));
}

/** Emit i8x16.shuffle (sub=13) with 16 lane bytes. */
// local
function xaR5wShuf(lanes: unknown, acc: unknown): unknown {
  return xaObjWasmSimdBytes(13n, lanes, acc);
}

/** Emit v128.const with 16 raw immediate bytes. */
// local
function xaR5wVconst(bs: unknown, acc: unknown): unknown {
  return xaObjWasmSimdBytes(12n, bs, acc);
}

/** Emit local.set dst (i32.wrap_i64 (local.get src)). */
// local
function xaR5wWrap(src: unknown, dst: unknown, acc: unknown): unknown {
  return xaBeWasmAsm(acc, lget(src), op(167n), lset(dst));
}

/** Emit local.set loc (i32.add (local.get loc) (i32.const imm)). */
// local
function xaR5wAdd32(loc: unknown, imm: unknown, acc: unknown): unknown {
  return xaBeWasmAsm(acc, lget(loc), i32(imm), op(106n), lset(loc));
}

/** Emit a list of n repeated valtype bytes onto acc. */
// local
function xaR5wRep(n: unknown, vt: unknown, acc: unknown): unknown {
  if ((n <= 0n)) {
    return acc;
  } else {
    return xaR5wRep(al_wrap((n - 1n)), vt, cons(vt, acc));
  }
}

/**
 * Emit exact 2-byte (bpp==2), 3-byte (bpp==3), or 4-byte (bpp==4) store of i32 local `vloc` to [dp=local 6].
 * Params/locals: 6=dp, 7=rp, 8=pp, 9=rb, 10=bpp, 11=done, vloc=pixel i32.
 */
// local
function xaR5wPngStPx(vloc: unknown, acc: unknown): unknown {
  return xaBeWasmAsm(
    acc,
    lget(10n),
    i32(4n),
    op(70n),
    if_(64n),
    lget(6n),
    lget(vloc),
    op(54n),
    xaObjWasmUleb(0n),
    xaObjWasmUleb(0n),
    else_(),
    lget(6n),
    lget(vloc),
    op(59n),
    xaObjWasmUleb(0n),
    xaObjWasmUleb(0n),
    lget(10n),
    i32(3n),
    op(70n),
    if_(64n),
    lget(6n),
    lget(vloc),
    i32(16n),
    op(118n),
    op(58n),
    xaObjWasmUleb(0n),
    xaObjWasmUleb(2n),
    end(),
    end(),
    lget(6n),
    lget(10n),
    op(106n),
    lset(6n),
    lget(7n),
    lget(10n),
    op(106n),
    lset(7n),
    lget(8n),
    lget(10n),
    op(106n),
    lset(8n),
    lget(11n),
    lget(10n),
    op(106n),
    ltee(11n),
    i32(4n),
    op(106n),
    lget(9n),
    op(77n),
    xaObjWasmBrIf(0n)
  );
}

/**
 * Emit tight Wasm32 bpp=1 PNG unfilter loops for Sub/FirstPaeth (1/6), Avg (3), FirstRowAvg (5, no pp load), Paeth (4).
 * Uses i32 locals: 5=flt, 6=dp, 7=rp, 8=pp, 9=rb, 11=done, 12=cnt, 22=a, 23=c, 24=b, 25=pa/min, 26=pb, 27=pc, 28=pr.
 */
// local
function xaR5wPngBpp1(acc: unknown): unknown {
  return xaBeWasmAsm(
    acc,
    lget(9n),
    i32(0n),
    op(74n),
    if_(64n),
    lget(5n),
    i32(1n),
    op(70n),
    lget(5n),
    i32(6n),
    op(70n),
    op(114n),
    if_(64n),
    i32(0n),
    lset(22n),
    lget(9n),
    ltee(11n),
    lset(12n),
    xaObjWasmLoop(64n),
    lget(6n),
    lget(22n),
    lget(7n),
    mem(45n, 0n, 0n),
    op(106n),
    i32(255n),
    op(113n),
    ltee(22n),
    mem(58n, 0n, 0n),
    xaR5wAdd32(6n, 1n),
    xaR5wAdd32(7n, 1n),
    lget(12n),
    i32(1n),
    op(107n),
    ltee(12n),
    i32(0n),
    op(74n),
    xaObjWasmBrIf(0n),
    end(),
    else_(),
    lget(5n),
    i32(3n),
    op(70n),
    if_(64n),
    i32(0n),
    lset(22n),
    lget(9n),
    ltee(11n),
    lset(12n),
    xaObjWasmLoop(64n),
    lget(6n),
    lget(22n),
    lget(8n),
    mem(45n, 0n, 0n),
    op(106n),
    i32(1n),
    op(118n),
    lget(7n),
    mem(45n, 0n, 0n),
    op(106n),
    i32(255n),
    op(113n),
    ltee(22n),
    mem(58n, 0n, 0n),
    xaR5wAdd32(6n, 1n),
    xaR5wAdd32(7n, 1n),
    xaR5wAdd32(8n, 1n),
    lget(12n),
    i32(1n),
    op(107n),
    ltee(12n),
    i32(0n),
    op(74n),
    xaObjWasmBrIf(0n),
    end(),
    else_(),
    lget(5n),
    i32(5n),
    op(70n),
    if_(64n),
    i32(0n),
    lset(22n),
    lget(9n),
    ltee(11n),
    lset(12n),
    xaObjWasmLoop(64n),
    lget(6n),
    lget(22n),
    i32(1n),
    op(118n),
    lget(7n),
    mem(45n, 0n, 0n),
    op(106n),
    i32(255n),
    op(113n),
    ltee(22n),
    mem(58n, 0n, 0n),
    xaR5wAdd32(6n, 1n),
    xaR5wAdd32(7n, 1n),
    lget(12n),
    i32(1n),
    op(107n),
    ltee(12n),
    i32(0n),
    op(74n),
    xaObjWasmBrIf(0n),
    end(),
    else_(),
    lget(5n),
    i32(4n),
    op(70n),
    if_(64n),
    i32(0n),
    lset(22n),
    i32(0n),
    lset(23n),
    lget(9n),
    ltee(11n),
    lset(12n),
    xaObjWasmLoop(64n),
    lget(8n),
    mem(45n, 0n, 0n),
    ltee(24n),
    lget(23n),
    op(107n),
    ltee(25n),
    lget(22n),
    lget(23n),
    op(107n),
    ltee(26n),
    op(106n),
    lset(27n),
    lget(25n),
    i32(0n),
    op(72n),
    if_(64n),
    i32(0n),
    lget(25n),
    op(107n),
    lset(25n),
    end(),
    lget(26n),
    i32(0n),
    op(72n),
    if_(64n),
    i32(0n),
    lget(26n),
    op(107n),
    lset(26n),
    end(),
    lget(27n),
    i32(0n),
    op(72n),
    if_(64n),
    i32(0n),
    lget(27n),
    op(107n),
    lset(27n),
    end(),
    lget(22n),
    lset(28n),
    lget(26n),
    lget(25n),
    op(72n),
    if_(64n),
    lget(26n),
    lset(25n),
    lget(24n),
    lset(28n),
    end(),
    lget(27n),
    lget(25n),
    op(72n),
    if_(64n),
    lget(23n),
    lset(28n),
    end(),
    lget(6n),
    lget(28n),
    lget(7n),
    mem(45n, 0n, 0n),
    op(106n),
    i32(255n),
    op(113n),
    ltee(22n),
    mem(58n, 0n, 0n),
    lget(24n),
    lset(23n),
    xaR5wAdd32(6n, 1n),
    xaR5wAdd32(7n, 1n),
    xaR5wAdd32(8n, 1n),
    lget(12n),
    i32(1n),
    op(107n),
    ltee(12n),
    i32(0n),
    op(74n),
    xaObjWasmBrIf(0n),
    end(),
    end(),
    end(),
    end(),
    end(),
    end()
  );
}

/**
 * Emit SIMD128 `rt_r5_png_unfilter_hw(fbm, dp, rp, pp, rb) -> done`.
 * Accelerates Up (16B/iter across all bpp), bpp=1 tight loops, and bpp in {2, 3, 4} SIMD loops.
 */
// local
function xaR5wPngUnfilterRec(): unknown {
  const body = xaBeWasmAsm(
    null,
    xaR5wWrap(0n, 5n),
    xaR5wWrap(1n, 6n),
    xaR5wWrap(2n, 7n),
    xaR5wWrap(3n, 8n),
    xaR5wWrap(4n, 9n),
    lget(5n),
    i32(4n),
    op(118n),
    i32(15n),
    op(113n),
    lset(10n),
    lget(5n),
    i32(15n),
    op(113n),
    lset(5n),
    i32(0n),
    lset(11n),
    lget(5n),
    i32(2n),
    op(70n),
    if_(64n),
    lget(9n),
    i32(16n),
    op(79n),
    if_(64n),
    lget(9n),
    i32(-16n),
    op(113n),
    ltee(11n),
    lset(12n),
    xaObjWasmLoop(64n),
    lget(6n),
    lget(7n),
    xaR5wVld(0n),
    lget(8n),
    xaR5wVld(0n),
    xaObjWasmSimd(110n),
    xaR5wVst(0n),
    xaR5wAdd32(6n, 16n),
    xaR5wAdd32(7n, 16n),
    xaR5wAdd32(8n, 16n),
    lget(12n),
    i32(16n),
    op(107n),
    ltee(12n),
    i32(0n),
    op(74n),
    xaObjWasmBrIf(0n),
    end(),
    end(),
    else_(),
    lget(10n),
    i32(1n),
    op(70n),
    if_(64n),
    xaR5wPngBpp1(),
    else_(),
    lget(9n),
    i32(4n),
    op(79n),
    lget(10n),
    i32(2n),
    op(70n),
    lget(10n),
    i32(3n),
    op(70n),
    op(114n),
    lget(10n),
    i32(4n),
    op(70n),
    op(114n),
    op(113n),
    if_(64n),
    lget(5n),
    i32(4n),
    op(70n),
    if_(64n),
    i32(0n),
    xaObjWasmSimd(17n),
    ltee(13n),
    lset(14n),
    i32(255n),
    xaObjWasmSimd(16n),
    lset(21n),
    xaObjWasmLoop(64n),
    lget(7n),
    xaR5wVld32z(0n),
    xaObjWasmSimd(137n),
    lset(15n),
    lget(8n),
    xaR5wVld32z(0n),
    xaObjWasmSimd(137n),
    lset(16n),
    lget(16n),
    lget(14n),
    xaObjWasmSimd(145n),
    ltee(17n),
    lget(13n),
    lget(14n),
    xaObjWasmSimd(145n),
    ltee(18n),
    xaObjWasmSimd(142n),
    xaObjWasmSimd(128n),
    lset(19n),
    lget(17n),
    xaObjWasmSimd(128n),
    lset(17n),
    lget(18n),
    xaObjWasmSimd(128n),
    lset(18n),
    lget(17n),
    lget(18n),
    xaObjWasmSimd(150n),
    lget(19n),
    xaObjWasmSimd(150n),
    lset(20n),
    lget(13n),
    lget(16n),
    lget(14n),
    lget(18n),
    lget(20n),
    xaObjWasmSimd(45n),
    xaObjWasmSimd(82n),
    lget(17n),
    lget(20n),
    xaObjWasmSimd(45n),
    xaObjWasmSimd(82n),
    lget(15n),
    xaObjWasmSimd(142n),
    lget(21n),
    xaObjWasmSimd(78n),
    ltee(13n),
    lget(13n),
    xaObjWasmSimd(102n),
    xaObjWasmSimdBytes(27n, [0n]),
    lset(12n),
    lget(16n),
    lset(14n),
    xaR5wPngStPx(12n),
    end(),
    else_(),
    lget(5n),
    i32(1n),
    op(70n),
    lget(5n),
    i32(6n),
    op(70n),
    op(114n),
    if_(64n),
    i32(0n),
    xaObjWasmSimd(17n),
    lset(13n),
    xaObjWasmLoop(64n),
    lget(13n),
    lget(7n),
    xaR5wVld32z(0n),
    xaObjWasmSimd(110n),
    ltee(13n),
    xaObjWasmSimdBytes(27n, [0n]),
    lset(12n),
    xaR5wPngStPx(12n),
    end(),
    else_(),
    lget(5n),
    i32(3n),
    op(70n),
    lget(5n),
    i32(5n),
    op(70n),
    op(114n),
    if_(64n),
    i32(0n),
    xaObjWasmSimd(17n),
    ltee(13n),
    lset(16n),
    i32(1n),
    xaObjWasmSimd(15n),
    lset(21n),
    xaObjWasmLoop(64n),
    lget(5n),
    i32(3n),
    op(70n),
    if_(64n),
    lget(8n),
    xaR5wVld32z(0n),
    lset(16n),
    end(),
    lget(13n),
    lget(16n),
    xaObjWasmSimd(123n),
    lget(13n),
    lget(16n),
    xaObjWasmSimd(81n),
    lget(21n),
    xaObjWasmSimd(78n),
    xaObjWasmSimd(113n),
    lget(7n),
    xaR5wVld32z(0n),
    xaObjWasmSimd(110n),
    ltee(13n),
    xaObjWasmSimdBytes(27n, [0n]),
    lset(12n),
    xaR5wPngStPx(12n),
    end(),
    end(),
    end(),
    end(),
    end(),
    end(),
    end(),
    lget(11n),
    op(173n)
  );
  return [
    "rt_r5_png_unfilter_hw",
    xaR5wRep(5n, 126n, null),
    [126n],
    xaR5wRep(8n, 127n, xaR5wRep(9n, 123n, xaR5wRep(7n, 127n, null))),
    body
  ];
}

/**
 * Emit SIMD128 VP8L serial modes 5, 6, 10 (exact floor ~avgr_u(~a,~b)) and 12, 13 (exact ClampAddSubtract Full/Half).
 * Locals: 4=op, 5=dp, 6=pp, 7=px, 8=done, 9=cnt, 10=v_ff/v_L, 11=v_L/v_TL, 12=v_T, 13=v_TR/v_df, 14=v_tmp.
 */
// local
function xaR5wVp8lExt(acc: unknown): unknown {
  return xaBeWasmAsm(
    acc,
    lget(4n),
    i32(5n),
    op(70n),
    if_(64n),
    i32(-1n),
    xaObjWasmSimd(15n),
    lset(10n),
    lget(5n),
    i32(4n),
    op(107n),
    xaR5wVld32z(0n),
    lset(11n),
    lget(7n),
    ltee(8n),
    lset(9n),
    xaObjWasmLoop(64n),
    lget(5n),
    lget(11n),
    lget(10n),
    xaObjWasmSimd(81n),
    lget(6n),
    xaR5wVld32z(8n),
    lget(10n),
    xaObjWasmSimd(81n),
    xaObjWasmSimd(123n),
    lget(6n),
    xaR5wVld32z(4n),
    lget(10n),
    xaObjWasmSimd(81n),
    xaObjWasmSimd(123n),
    lget(10n),
    xaObjWasmSimd(81n),
    lget(5n),
    xaR5wVld32z(0n),
    xaObjWasmSimd(110n),
    ltee(11n),
    xaR5wVstLane(90n, 0n, 0n),
    xaR5wAdd32(5n, 4n),
    xaR5wAdd32(6n, 4n),
    lget(9n),
    i32(1n),
    op(107n),
    ltee(9n),
    i32(0n),
    op(74n),
    xaObjWasmBrIf(0n),
    end(),
    else_(),
    lget(4n),
    i32(6n),
    op(70n),
    if_(64n),
    i32(-1n),
    xaObjWasmSimd(15n),
    lset(10n),
    lget(5n),
    i32(4n),
    op(107n),
    xaR5wVld32z(0n),
    lset(11n),
    lget(7n),
    ltee(8n),
    lset(9n),
    xaObjWasmLoop(64n),
    lget(5n),
    lget(11n),
    lget(10n),
    xaObjWasmSimd(81n),
    lget(6n),
    xaR5wVld32z(0n),
    lget(10n),
    xaObjWasmSimd(81n),
    xaObjWasmSimd(123n),
    lget(10n),
    xaObjWasmSimd(81n),
    lget(5n),
    xaR5wVld32z(0n),
    xaObjWasmSimd(110n),
    ltee(11n),
    xaR5wVstLane(90n, 0n, 0n),
    xaR5wAdd32(5n, 4n),
    xaR5wAdd32(6n, 4n),
    lget(9n),
    i32(1n),
    op(107n),
    ltee(9n),
    i32(0n),
    op(74n),
    xaObjWasmBrIf(0n),
    end(),
    else_(),
    lget(4n),
    i32(10n),
    op(70n),
    if_(64n),
    i32(-1n),
    xaObjWasmSimd(15n),
    lset(10n),
    lget(5n),
    i32(4n),
    op(107n),
    xaR5wVld32z(0n),
    lset(11n),
    lget(7n),
    ltee(8n),
    lset(9n),
    xaObjWasmLoop(64n),
    lget(5n),
    lget(11n),
    lget(10n),
    xaObjWasmSimd(81n),
    lget(6n),
    xaR5wVld32z(0n),
    lget(10n),
    xaObjWasmSimd(81n),
    xaObjWasmSimd(123n),
    lget(6n),
    xaR5wVld32z(4n),
    lget(10n),
    xaObjWasmSimd(81n),
    lget(6n),
    xaR5wVld32z(8n),
    lget(10n),
    xaObjWasmSimd(81n),
    xaObjWasmSimd(123n),
    xaObjWasmSimd(123n),
    lget(10n),
    xaObjWasmSimd(81n),
    lget(5n),
    xaR5wVld32z(0n),
    xaObjWasmSimd(110n),
    ltee(11n),
    xaR5wVstLane(90n, 0n, 0n),
    xaR5wAdd32(5n, 4n),
    xaR5wAdd32(6n, 4n),
    lget(9n),
    i32(1n),
    op(107n),
    ltee(9n),
    i32(0n),
    op(74n),
    xaObjWasmBrIf(0n),
    end(),
    else_(),
    lget(4n),
    i32(12n),
    op(70n),
    if_(64n),
    lget(5n),
    i32(4n),
    op(107n),
    xaR5wVld32z(0n),
    lset(11n),
    lget(7n),
    ltee(8n),
    lset(9n),
    xaObjWasmLoop(64n),
    lget(5n),
    lget(11n),
    xaObjWasmSimd(137n),
    lget(6n),
    xaR5wVld32z(4n),
    xaObjWasmSimd(137n),
    xaObjWasmSimd(142n),
    lget(6n),
    xaR5wVld32z(0n),
    xaObjWasmSimd(137n),
    xaObjWasmSimd(145n),
    ltee(12n),
    lget(12n),
    xaObjWasmSimd(102n),
    lget(5n),
    xaR5wVld32z(0n),
    xaObjWasmSimd(110n),
    ltee(11n),
    xaR5wVstLane(90n, 0n, 0n),
    xaR5wAdd32(5n, 4n),
    xaR5wAdd32(6n, 4n),
    lget(9n),
    i32(1n),
    op(107n),
    ltee(9n),
    i32(0n),
    op(74n),
    xaObjWasmBrIf(0n),
    end(),
    else_(),
    lget(4n),
    i32(13n),
    op(70n),
    if_(64n),
    lget(5n),
    i32(4n),
    op(107n),
    xaR5wVld32z(0n),
    lset(11n),
    lget(7n),
    ltee(8n),
    lset(9n),
    xaObjWasmLoop(64n),
    lget(11n),
    xaObjWasmSimd(137n),
    lget(6n),
    xaR5wVld32z(4n),
    xaObjWasmSimd(137n),
    xaObjWasmSimd(142n),
    i32(1n),
    xaObjWasmSimd(141n),
    ltee(12n),
    lget(6n),
    xaR5wVld32z(0n),
    xaObjWasmSimd(137n),
    xaObjWasmSimd(145n),
    ltee(13n),
    lget(13n),
    i32(15n),
    xaObjWasmSimd(141n),
    xaObjWasmSimd(142n),
    i32(1n),
    xaObjWasmSimd(140n),
    lget(12n),
    xaObjWasmSimd(142n),
    lset(14n),
    lget(5n),
    lget(14n),
    lget(14n),
    xaObjWasmSimd(102n),
    lget(5n),
    xaR5wVld32z(0n),
    xaObjWasmSimd(110n),
    ltee(11n),
    xaR5wVstLane(90n, 0n, 0n),
    xaR5wAdd32(5n, 4n),
    xaR5wAdd32(6n, 4n),
    lget(9n),
    i32(1n),
    op(107n),
    ltee(9n),
    i32(0n),
    op(74n),
    xaObjWasmBrIf(0n),
    end(),
    end(),
    end(),
    end(),
    end(),
    end()
  );
}

/**
 * Emit SIMD128 `rt_r5_vp8l_xform_hw(opm, dp, pp, px) -> done`.
 * Accelerates op 0, parallel ops 2/3/4/8/9 (4px/iter), and serial ops 5/6/10/12/13.
 */
// local
function xaR5wVp8lXformRec(): unknown {
  const body = xaBeWasmAsm(
    null,
    xaR5wWrap(0n, 4n),
    xaR5wWrap(1n, 5n),
    xaR5wWrap(2n, 6n),
    xaR5wWrap(3n, 7n),
    lget(4n),
    i32(255n),
    op(113n),
    lset(4n),
    i32(0n),
    lset(8n),
    lget(4n),
    op(69n),
    if_(64n),
    lget(7n),
    i32(4n),
    op(79n),
    if_(64n),
    xaR5wVconst([1n, 255n, 1n, 255n, 5n, 255n, 5n, 255n, 9n, 255n, 9n, 255n, 13n, 255n, 13n, 255n]),
    lset(10n),
    lget(7n),
    i32(-4n),
    op(113n),
    ltee(8n),
    lset(9n),
    xaObjWasmLoop(64n),
    lget(5n),
    lget(5n),
    xaR5wVld(0n),
    ltee(11n),
    lget(11n),
    lget(10n),
    xaObjWasmSimd(14n),
    xaObjWasmSimd(110n),
    xaR5wVst(0n),
    xaR5wAdd32(5n, 16n),
    lget(9n),
    i32(4n),
    op(107n),
    ltee(9n),
    i32(0n),
    op(74n),
    xaObjWasmBrIf(0n),
    end(),
    end(),
    else_(),
    lget(4n),
    i32(14n),
    op(70n),
    if_(64n),
    lget(7n),
    i32(4n),
    op(79n),
    if_(64n),
    lget(6n),
    op(44n),
    op(0n),
    op(0n),
    i32(65535n),
    op(113n),
    xaObjWasmSimd(17n),
    lset(10n),
    lget(6n),
    op(44n),
    op(0n),
    op(1n),
    i32(65535n),
    op(113n),
    xaObjWasmSimd(17n),
    lset(11n),
    lget(6n),
    op(44n),
    op(0n),
    op(2n),
    i32(65535n),
    op(113n),
    xaObjWasmSimd(17n),
    lset(12n),
    i32(16711680n),
    xaObjWasmSimd(17n),
    lset(13n),
    i32(255n),
    xaObjWasmSimd(17n),
    lset(14n),
    lget(7n),
    i32(-4n),
    op(113n),
    ltee(8n),
    lset(9n),
    xaObjWasmLoop(64n),
    lget(5n),
    xaR5wVld(0n),
    ltee(15n),
    i32(8n),
    xaObjWasmSimd(140n),
    ltee(16n),
    lget(10n),
    xaObjWasmSimd(149n),
    i32(5n),
    xaObjWasmSimd(140n),
    i32(16n),
    xaObjWasmSimd(171n),
    lget(13n),
    xaObjWasmSimd(78n),
    lget(15n),
    xaObjWasmSimd(110n),
    lset(15n),
    lget(5n),
    lget(15n),
    lget(16n),
    lget(11n),
    xaObjWasmSimd(149n),
    i32(5n),
    xaObjWasmSimd(140n),
    lget(15n),
    i32(8n),
    xaObjWasmSimd(139n),
    i32(8n),
    xaObjWasmSimd(140n),
    i32(16n),
    xaObjWasmSimd(173n),
    lget(12n),
    xaObjWasmSimd(149n),
    i32(5n),
    xaObjWasmSimd(140n),
    xaObjWasmSimd(142n),
    lget(14n),
    xaObjWasmSimd(78n),
    xaObjWasmSimd(110n),
    xaR5wVst(0n),
    xaR5wAdd32(5n, 16n),
    lget(9n),
    i32(4n),
    op(107n),
    ltee(9n),
    i32(0n),
    op(74n),
    xaObjWasmBrIf(0n),
    end(),
    end(),
    else_(),
    lget(4n),
    i32(2n),
    op(70n),
    lget(4n),
    i32(3n),
    op(70n),
    op(114n),
    lget(4n),
    i32(4n),
    op(70n),
    op(114n),
    if_(64n),
    lget(7n),
    i32(4n),
    op(79n),
    if_(64n),
    lget(4n),
    i32(2n),
    op(70n),
    if_(64n),
    xaR5wAdd32(6n, 4n),
    else_(),
    lget(4n),
    i32(3n),
    op(70n),
    if_(64n),
    xaR5wAdd32(6n, 8n),
    end(),
    end(),
    lget(7n),
    i32(-4n),
    op(113n),
    ltee(8n),
    lset(9n),
    xaObjWasmLoop(64n),
    lget(5n),
    lget(5n),
    xaR5wVld(0n),
    lget(6n),
    xaR5wVld(0n),
    xaObjWasmSimd(110n),
    xaR5wVst(0n),
    xaR5wAdd32(5n, 16n),
    xaR5wAdd32(6n, 16n),
    lget(9n),
    i32(4n),
    op(107n),
    ltee(9n),
    i32(0n),
    op(74n),
    xaObjWasmBrIf(0n),
    end(),
    end(),
    else_(),
    lget(4n),
    i32(8n),
    op(70n),
    lget(4n),
    i32(9n),
    op(70n),
    op(114n),
    if_(64n),
    lget(7n),
    i32(4n),
    op(79n),
    if_(64n),
    lget(4n),
    i32(9n),
    op(70n),
    if_(64n),
    xaR5wAdd32(6n, 4n),
    end(),
    i32(1n),
    xaObjWasmSimd(15n),
    lset(10n),
    lget(7n),
    i32(-4n),
    op(113n),
    ltee(8n),
    lset(9n),
    xaObjWasmLoop(64n),
    lget(6n),
    xaR5wVld(0n),
    lset(11n),
    lget(6n),
    xaR5wVld(4n),
    lset(12n),
    lget(5n),
    lget(5n),
    xaR5wVld(0n),
    lget(11n),
    lget(12n),
    xaObjWasmSimd(123n),
    lget(11n),
    lget(12n),
    xaObjWasmSimd(81n),
    lget(10n),
    xaObjWasmSimd(78n),
    xaObjWasmSimd(113n),
    xaObjWasmSimd(110n),
    xaR5wVst(0n),
    xaR5wAdd32(5n, 16n),
    xaR5wAdd32(6n, 16n),
    lget(9n),
    i32(4n),
    op(107n),
    ltee(9n),
    i32(0n),
    op(74n),
    xaObjWasmBrIf(0n),
    end(),
    end(),
    else_(),
    xaR5wVp8lExt(),
    end(),
    end(),
    end(),
    end(),
    lget(8n),
    op(173n)
  );
  return [
    "rt_r5_vp8l_xform_hw",
    xaR5wRep(4n, 126n, null),
    [126n],
    xaR5wRep(6n, 127n, xaR5wRep(7n, 123n, null)),
    body
  ];
}

/** Pack two signed 16-bit constants into one 32-bit word for i32x4.splat. */
// local
function xaR5wP16(a: unknown, b: unknown): unknown {
  return (al_mod((a + 65536n), 65536n) + (al_mod((b + 65536n), 65536n) * 65536n));
}

/** Emit 8x8 i16 in-register transpose on v128 locals [base..base+7] using scratch [tmp..tmp+7]. */
// local
function xaR5wTr8x8I16(base: unknown, tmp: unknown, acc: unknown): unknown {
  const lo16 = [0n, 1n, 16n, 17n, 2n, 3n, 18n, 19n, 4n, 5n, 20n, 21n, 6n, 7n, 22n, 23n];
  const hi16 = [8n, 9n, 24n, 25n, 10n, 11n, 26n, 27n, 12n, 13n, 28n, 29n, 14n, 15n, 30n, 31n];
  const lo32 = [0n, 1n, 2n, 3n, 16n, 17n, 18n, 19n, 4n, 5n, 6n, 7n, 20n, 21n, 22n, 23n];
  const hi32 = [8n, 9n, 10n, 11n, 24n, 25n, 26n, 27n, 12n, 13n, 14n, 15n, 28n, 29n, 30n, 31n];
  const lo64 = [0n, 1n, 2n, 3n, 4n, 5n, 6n, 7n, 16n, 17n, 18n, 19n, 20n, 21n, 22n, 23n];
  const hi64 = [8n, 9n, 10n, 11n, 12n, 13n, 14n, 15n, 24n, 25n, 26n, 27n, 28n, 29n, 30n, 31n];
  const r0 = base;
  const r1 = (base + 1n);
  const r2 = (base + 2n);
  const r3 = (base + 3n);
  const r4 = (base + 4n);
  const r5 = (base + 5n);
  const r6 = (base + 6n);
  const r7 = (base + 7n);
  const t0 = tmp;
  const t1 = (tmp + 1n);
  const t2 = (tmp + 2n);
  const t3 = (tmp + 3n);
  const t4 = (tmp + 4n);
  const t5 = (tmp + 5n);
  const t6 = (tmp + 6n);
  const t7 = (tmp + 7n);
  return xaBeWasmAsm(
    acc,
    lget(r0),
    lget(r1),
    xaR5wShuf(lo16),
    lset(t0),
    lget(r0),
    lget(r1),
    xaR5wShuf(hi16),
    lset(t1),
    lget(r2),
    lget(r3),
    xaR5wShuf(lo16),
    lset(t2),
    lget(r2),
    lget(r3),
    xaR5wShuf(hi16),
    lset(t3),
    lget(r4),
    lget(r5),
    xaR5wShuf(lo16),
    lset(t4),
    lget(r4),
    lget(r5),
    xaR5wShuf(hi16),
    lset(t5),
    lget(r6),
    lget(r7),
    xaR5wShuf(lo16),
    lset(t6),
    lget(r6),
    lget(r7),
    xaR5wShuf(hi16),
    lset(t7),
    lget(t0),
    lget(t2),
    xaR5wShuf(lo32),
    lset(r0),
    lget(t0),
    lget(t2),
    xaR5wShuf(hi32),
    lset(r1),
    lget(t1),
    lget(t3),
    xaR5wShuf(lo32),
    lset(r2),
    lget(t1),
    lget(t3),
    xaR5wShuf(hi32),
    lset(r3),
    lget(t4),
    lget(t6),
    xaR5wShuf(lo32),
    lset(r4),
    lget(t4),
    lget(t6),
    xaR5wShuf(hi32),
    lset(r5),
    lget(t5),
    lget(t7),
    xaR5wShuf(lo32),
    lset(r6),
    lget(t5),
    lget(t7),
    xaR5wShuf(hi32),
    lset(r7),
    lget(r0),
    lget(r4),
    xaR5wShuf(lo64),
    lset(t0),
    lget(r0),
    lget(r4),
    xaR5wShuf(hi64),
    lset(t1),
    lget(r1),
    lget(r5),
    xaR5wShuf(lo64),
    lset(t2),
    lget(r1),
    lget(r5),
    xaR5wShuf(hi64),
    lset(t3),
    lget(r2),
    lget(r6),
    xaR5wShuf(lo64),
    lset(t4),
    lget(r2),
    lget(r6),
    xaR5wShuf(hi64),
    lset(t5),
    lget(r3),
    lget(r7),
    xaR5wShuf(lo64),
    lset(t6),
    lget(r3),
    lget(r7),
    xaR5wShuf(hi64),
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
  );
}

/** Push i32x4.dot_i16x8_s(pA, splat(cA)) + i32x4.dot_i16x8_s(pB, splat(cB)) onto Wasm stack. */
// local
function xaR5wDot4(pa: unknown, ca: unknown, pb: unknown, cb: unknown, acc: unknown): unknown {
  return xaBeWasmAsm(
    acc,
    lget(pa),
    i32(ca),
    xaObjWasmSimd(17n),
    xaObjWasmSimd(186n),
    lget(pb),
    i32(cb),
    xaObjWasmSimd(17n),
    xaObjWasmSimd(186n),
    xaObjWasmSimd(174n)
  );
}

/** Store one IDCT 4-col half output lane k: hi-p=nil stores to t_k (18+k), hi-p=t narrows (t_k, hi_k) to r_k (10+k). */
// local
function xaR5wIdctSt(hiP: unknown, shift: unknown, k: unknown, tloc: unknown, opSign: unknown, sloc: unknown, a: unknown): unknown {
  if (al_truthy(hiP)) {
    return xaBeWasmAsm(
      a,
      lget((18n + k)),
      lget(tloc),
      lget(sloc),
      xaObjWasmSimd(opSign),
      i32(shift),
      xaObjWasmSimd(172n),
      xaObjWasmSimd(133n),
      lset((10n + k))
    );
  } else {
    return xaBeWasmAsm(
      a,
      lget(tloc),
      lget(sloc),
      xaObjWasmSimd(opSign),
      i32(shift),
      xaObjWasmSimd(172n),
      lset((18n + k))
    );
  }
}

/**
 * Emit one 4-col IDCT half (hi-p=nil stores 8 i32x4 into t0..t7; hi-p=t narrows (t_k, hi_k) into r0..r7).
 * Locals: r0..r7 at base (10..17), t0..t7 at tmp (18..25), e0..e7 at 26..33, p0..p3 at 34..37.
 */
// local
function xaR5wIdctHalf(hiP: unknown, bias: unknown, shift: unknown, acc: unknown): unknown {
  const shf = (
    al_truthy(hiP)
      ? [8n, 9n, 24n, 25n, 10n, 11n, 26n, 27n, 12n, 13n, 28n, 29n, 14n, 15n, 30n, 31n]
      : [0n, 1n, 16n, 17n, 2n, 3n, 18n, 19n, 4n, 5n, 20n, 21n, 6n, 7n, 22n, 23n]
  );
  const a0 = xaBeWasmAsm(
    acc,
    lget(10n),
    lget(14n),
    xaR5wShuf(shf),
    lset(34n),
    lget(12n),
    lget(16n),
    xaR5wShuf(shf),
    lset(35n),
    lget(17n),
    lget(15n),
    xaR5wShuf(shf),
    lset(36n),
    lget(13n),
    lget(11n),
    xaR5wShuf(shf),
    lset(37n),
    lget(34n),
    i32(xaR5wP16(8192n, 8192n)),
    xaObjWasmSimd(17n),
    xaObjWasmSimd(186n),
    lset(30n),
    lget(34n),
    i32(xaR5wP16(8192n, -8192n)),
    xaObjWasmSimd(17n),
    xaObjWasmSimd(186n),
    lset(31n),
    lget(35n),
    i32(xaR5wP16(4433n, -10704n)),
    xaObjWasmSimd(17n),
    xaObjWasmSimd(186n),
    lset(32n),
    lget(35n),
    i32(xaR5wP16(10703n, 4433n)),
    xaObjWasmSimd(17n),
    xaObjWasmSimd(186n),
    lset(33n),
    lget(30n),
    lget(33n),
    xaObjWasmSimd(174n),
    i32(bias),
    xaObjWasmSimd(17n),
    xaObjWasmSimd(174n),
    lset(26n),
    lget(30n),
    lget(33n),
    xaObjWasmSimd(177n),
    i32(bias),
    xaObjWasmSimd(17n),
    xaObjWasmSimd(174n),
    lset(27n),
    lget(31n),
    lget(32n),
    xaObjWasmSimd(174n),
    i32(bias),
    xaObjWasmSimd(17n),
    xaObjWasmSimd(174n),
    lset(28n),
    lget(31n),
    lget(32n),
    xaObjWasmSimd(177n),
    i32(bias),
    xaObjWasmSimd(17n),
    xaObjWasmSimd(174n),
    lset(29n),
    xaR5wDot4(36n, xaR5wP16(-11363n, 9633n), 37n, xaR5wP16(-6436n, 2260n)),
    lset(30n),
    xaR5wDot4(36n, xaR5wP16(9633n, 2261n), 37n, xaR5wP16(-11362n, 6437n)),
    lset(31n),
    xaR5wDot4(36n, xaR5wP16(-6436n, -11362n), 37n, xaR5wP16(-2259n, 9633n)),
    lset(32n),
    xaR5wDot4(36n, xaR5wP16(2260n, 6437n), 37n, xaR5wP16(9633n, 11363n)),
    lset(33n)
  );
  return xaR5wIdctSt(hiP, shift, 7n, 26n, 177n, 33n, xaR5wIdctSt(hiP, shift, 6n, 28n, 177n, 32n, xaR5wIdctSt(hiP, shift, 5n, 29n, 177n, 31n, xaR5wIdctSt(hiP, shift, 4n, 27n, 177n, 30n, xaR5wIdctSt(hiP, shift, 3n, 27n, 174n, 30n, xaR5wIdctSt(hiP, shift, 2n, 29n, 174n, 31n, xaR5wIdctSt(hiP, shift, 1n, 28n, 174n, 32n, xaR5wIdctSt(hiP, shift, 0n, 26n, 174n, 33n, a0))))))));
}

/** Load 8 i64 coefficients of row `r` from `[cp + r*64]`, OR (cv+1024) into local 8, pack 8 i16s into local (10+r). */
// local
function xaR5wIdctLdRow(r: unknown, c: unknown, acc: unknown): unknown {
  if ((c >= 8n)) {
    return acc;
  } else {
    return xaR5wIdctLdRow(r, al_wrap((c + 1n)), xaBeWasmAsm(
      acc,
      lget(6n),
      mem(41n, 3n, al_wrap((al_wrap((al_wrap((r * 8n)) + c)) * 8n))),
      ltee(9n),
      i64(1024n),
      op(124n),
      lget(8n),
      op(132n),
      lset(8n),
      lget(9n),
      op(167n),
      xaObjWasmSimdBytes(26n, [c])
    ));
  }
}

/** Load all 8 rows of i64 coefficients into v128 locals 10..17 with single-pass [-1024, 1023] range accumulator. */
// local
function xaR5wIdctLdAll(r: unknown, acc: unknown): unknown {
  if ((r >= 8n)) {
    return acc;
  } else {
    return xaR5wIdctLdAll(al_wrap((r + 1n)), xaBeWasmAsm(xaR5wIdctLdRow(r, 0n, xaBeWasmAsm(acc, i32(0n), xaObjWasmSimd(17n))), lset((10n + r))));
  }
}

/** Store 8 rows of 8 clamped u8 pixels from v128 locals 10..17 into [dp + r * stride_b]. */
// local
function xaR5wIdctStAll(r: unknown, acc: unknown): unknown {
  if ((r >= 8n)) {
    return acc;
  } else {
    return xaR5wIdctStAll(al_wrap((r + 1n)), xaBeWasmAsm(
      acc,
      lget(4n),
      lget((10n + r)),
      i32(128n),
      xaObjWasmSimd(16n),
      xaObjWasmSimd(142n),
      ltee(18n),
      lget(18n),
      xaObjWasmSimd(102n),
      xaR5wVstLane(91n, 0n, 0n),
      lget(4n),
      lget(5n),
      op(106n),
      lset(4n)
    ));
  }
}

/** Emit SIMD128 `rt_r5_idct8x8_hw(dp, stride4, cp, mode) -> 1` (returns 0 if any |c| > 1023). */
// local
function xaR5wIdct8x8Rec(): unknown {
  const body = xaBeWasmAsm(
    null,
    xaR5wWrap(0n, 4n),
    xaR5wWrap(1n, 5n),
    xaR5wWrap(2n, 6n),
    lget(5n),
    i32(2n),
    op(116n),
    lset(5n),
    i64(0n),
    lset(8n),
    xaR5wIdctLdAll(0n),
    lget(8n),
    i64(-2048n),
    op(131n),
    op(80n),
    if_(126n),
    xaR5wIdctHalf(null, 1024n, 11n),
    xaR5wIdctHalf(true, 1024n, 11n),
    xaR5wTr8x8I16(10n, 18n),
    xaR5wIdctHalf(null, 131072n, 18n),
    xaR5wIdctHalf(true, 131072n, 18n),
    xaR5wTr8x8I16(10n, 18n),
    xaR5wIdctStAll(0n),
    i64(1n),
    else_(),
    i64(0n),
    end()
  );
  return [
    "rt_r5_idct8x8_hw",
    xaR5wRep(4n, 126n, null),
    [126n],
    xaR5wRep(4n, 127n, xaR5wRep(2n, 126n, xaR5wRep(28n, 123n, null))),
    body
  ];
}

/** Store one FDCT 4-col half output lane k: hi-p=nil stores to t_k (26+k), hi-p=t narrows (t_k, hi_k) to r_k (18+k). */
// local
function xaR5wFdctSt(hiP: unknown, k: unknown, a: unknown): unknown {
  if (al_truthy(hiP)) {
    return xaBeWasmAsm(a, lset(42n), lget((26n + k)), lget(42n), xaObjWasmSimd(133n), lset((18n + k)));
  } else {
    return xaBeWasmAsm(a, lset((26n + k)));
  }
}

/**
 * Emit one 4-col FDCT half on v128 locals 18..25 (hi-p=nil -> t0..t7 at 26..33; hi-p=t -> narrow into 18..25).
 * Scratch: b0..b3 at 34..37 (t10,t13,t11,t12 / t4..t7), p0..p3 at 38..41.
 */
// local
function xaR5wFdctHalf(hiP: unknown, p2: unknown, acc: unknown): unknown {
  const shf = (
    al_truthy(hiP)
      ? [8n, 9n, 24n, 25n, 10n, 11n, 26n, 27n, 12n, 13n, 28n, 29n, 14n, 15n, 30n, 31n]
      : [0n, 1n, 16n, 17n, 2n, 3n, 18n, 19n, 4n, 5n, 20n, 21n, 6n, 7n, 22n, 23n]
  );
  const bias = (al_truthy(p2) ? 16384n : 1024n);
  const sh = (al_truthy(p2) ? 15n : 11n);
  const a0 = xaBeWasmAsm(
    acc,
    lget(18n),
    lget(25n),
    xaObjWasmSimd(142n),
    lset(34n),
    lget(19n),
    lget(24n),
    xaObjWasmSimd(142n),
    lset(35n),
    lget(20n),
    lget(23n),
    xaObjWasmSimd(142n),
    lset(36n),
    lget(21n),
    lget(22n),
    xaObjWasmSimd(142n),
    lset(37n),
    lget(18n),
    lget(25n),
    xaObjWasmSimd(145n),
    lset(38n),
    lget(19n),
    lget(24n),
    xaObjWasmSimd(145n),
    lset(39n),
    lget(20n),
    lget(23n),
    xaObjWasmSimd(145n),
    lset(40n),
    lget(21n),
    lget(22n),
    xaObjWasmSimd(145n),
    lset(41n),
    lget(41n),
    lget(40n),
    xaR5wShuf(shf),
    lset(42n),
    lget(39n),
    lget(38n),
    xaR5wShuf(shf),
    lset(39n),
    lget(42n),
    lset(38n),
    lget(34n),
    lget(37n),
    xaObjWasmSimd(142n),
    lget(35n),
    lget(36n),
    xaObjWasmSimd(142n),
    xaR5wShuf(shf),
    lset(40n),
    lget(35n),
    lget(36n),
    xaObjWasmSimd(145n),
    lget(34n),
    lget(37n),
    xaObjWasmSimd(145n),
    xaR5wShuf(shf),
    lset(41n)
  );
  const a1 = xaR5wFdctSt(hiP, 0n, (
    al_truthy(p2)
      ? xaBeWasmAsm(
        a0,
        lget(40n),
        i32(xaR5wP16(1n, 1n)),
        xaObjWasmSimd(17n),
        xaObjWasmSimd(186n),
        i32(2n),
        xaObjWasmSimd(17n),
        xaObjWasmSimd(174n),
        i32(2n),
        xaObjWasmSimd(172n)
      )
      : xaBeWasmAsm(
        a0,
        lget(40n),
        i32(xaR5wP16(1n, 1n)),
        xaObjWasmSimd(17n),
        xaObjWasmSimd(186n),
        i32(2n),
        xaObjWasmSimd(171n)
      )
  ));
  const a2 = xaR5wFdctSt(hiP, 4n, (
    al_truthy(p2)
      ? xaBeWasmAsm(
        a1,
        lget(40n),
        i32(xaR5wP16(1n, -1n)),
        xaObjWasmSimd(17n),
        xaObjWasmSimd(186n),
        i32(2n),
        xaObjWasmSimd(17n),
        xaObjWasmSimd(174n),
        i32(2n),
        xaObjWasmSimd(172n)
      )
      : xaBeWasmAsm(
        a1,
        lget(40n),
        i32(xaR5wP16(1n, -1n)),
        xaObjWasmSimd(17n),
        xaObjWasmSimd(186n),
        i32(2n),
        xaObjWasmSimd(171n)
      )
  ));
  const a3 = xaR5wFdctSt(hiP, 2n, xaBeWasmAsm(
    a2,
    lget(41n),
    i32(xaR5wP16(4433n, 10703n)),
    xaObjWasmSimd(17n),
    xaObjWasmSimd(186n),
    i32(bias),
    xaObjWasmSimd(17n),
    xaObjWasmSimd(174n),
    i32(sh),
    xaObjWasmSimd(172n)
  ));
  const a4 = xaR5wFdctSt(hiP, 6n, xaBeWasmAsm(
    a3,
    lget(41n),
    i32(xaR5wP16(-10704n, 4433n)),
    xaObjWasmSimd(17n),
    xaObjWasmSimd(186n),
    i32(bias),
    xaObjWasmSimd(17n),
    xaObjWasmSimd(174n),
    i32(sh),
    xaObjWasmSimd(172n)
  ));
  const a5 = xaR5wFdctSt(hiP, 7n, xaBeWasmAsm(
    a4,
    xaR5wDot4(38n, xaR5wP16(-11363n, 9633n), 39n, xaR5wP16(-6436n, 2260n)),
    i32(bias),
    xaObjWasmSimd(17n),
    xaObjWasmSimd(174n),
    i32(sh),
    xaObjWasmSimd(172n)
  ));
  const a6 = xaR5wFdctSt(hiP, 5n, xaBeWasmAsm(
    a5,
    xaR5wDot4(38n, xaR5wP16(9633n, 2261n), 39n, xaR5wP16(-11362n, 6437n)),
    i32(bias),
    xaObjWasmSimd(17n),
    xaObjWasmSimd(174n),
    i32(sh),
    xaObjWasmSimd(172n)
  ));
  const a7 = xaR5wFdctSt(hiP, 3n, xaBeWasmAsm(
    a6,
    xaR5wDot4(38n, xaR5wP16(-6436n, -11362n), 39n, xaR5wP16(-2259n, 9633n)),
    i32(bias),
    xaObjWasmSimd(17n),
    xaObjWasmSimd(174n),
    i32(sh),
    xaObjWasmSimd(172n)
  ));
  return xaR5wFdctSt(hiP, 1n, xaBeWasmAsm(
    a7,
    xaR5wDot4(38n, xaR5wP16(2260n, 6437n), 39n, xaR5wP16(9633n, 11363n)),
    i32(bias),
    xaObjWasmSimd(17n),
    xaObjWasmSimd(174n),
    i32(sh),
    xaObjWasmSimd(172n)
  ));
}

/** Load 8 rows of 8 u8s - 128 from [sp + r*stride] into v128 locals 18..25. */
// local
function xaR5wFdctLdAll(r: unknown, acc: unknown): unknown {
  if ((r >= 8n)) {
    return acc;
  } else {
    return xaR5wFdctLdAll(al_wrap((r + 1n)), xaBeWasmAsm(
      acc,
      lget(8n),
      xaR5wVld64z(0n),
      xaObjWasmSimd(137n),
      i32(128n),
      xaObjWasmSimd(16n),
      xaObjWasmSimd(145n),
      lset((18n + r)),
      lget(8n),
      lget(9n),
      op(106n),
      lset(8n)
    ));
  }
}

/**
 * Quantize + zigzag scatter 8 lanes (c=0..7) of current row `v42` at row index `local 12`.
 * Uses divide-free 24-bit reciprocal table at `local 11` (`rtab`); updates `local 13` (`lnz`).
 */
// local
function xaR5wFdctQuantCols(c: unknown, acc: unknown): unknown {
  if ((c >= 8n)) {
    return acc;
  } else {
    return xaR5wFdctQuantCols(al_wrap((c + 1n)), xaBeWasmAsm(
      acc,
      lget(42n),
      xaObjWasmSimdBytes(24n, [c]),
      ltee(14n),
      i32(31n),
      op(117n),
      ltee(16n),
      lget(14n),
      op(115n),
      lget(16n),
      op(107n),
      lset(14n),
      lget(10n),
      lget(12n),
      i32(3n),
      op(116n),
      i32(c),
      op(106n),
      i32(3n),
      op(116n),
      op(106n),
      mem(40n, 2n, 0n),
      lset(15n),
      lget(14n),
      lget(15n),
      i32(2n),
      op(116n),
      op(106n),
      i32(3n),
      op(118n),
      op(173n),
      lget(11n),
      lget(15n),
      i32(2n),
      op(116n),
      op(106n),
      mem(53n, 2n, 0n),
      op(126n),
      i64(24n),
      op(136n),
      lset(17n),
      lget(16n),
      if_(64n),
      i64(0n),
      lget(17n),
      op(125n),
      lset(17n),
      end(),
      lget(12n),
      i32(c),
      op(106n),
      ltee(15n),
      i32(7n),
      op(76n),
      if_(127n),
      lget(15n),
      lget(15n),
      i32(1n),
      op(106n),
      op(108n),
      i32(1n),
      op(118n),
      lget(15n),
      i32(1n),
      op(113n),
      if_(127n),
      lget(12n),
      else_(),
      i32(c),
      end(),
      op(106n),
      else_(),
      i32(14n),
      lget(15n),
      op(107n),
      lset(14n),
      i32(64n),
      lget(14n),
      i32(1n),
      op(106n),
      lget(14n),
      i32(2n),
      op(106n),
      op(108n),
      i32(1n),
      op(118n),
      op(107n),
      lget(15n),
      i32(1n),
      op(113n),
      if_(127n),
      lget(12n),
      else_(),
      i32(c),
      end(),
      lget(15n),
      i32(7n),
      op(107n),
      op(107n),
      op(106n),
      end(),
      lset(14n),
      lget(7n),
      lget(14n),
      i32(3n),
      op(116n),
      op(106n),
      lget(17n),
      mem(55n, 3n, 0n),
      lget(17n),
      i64(0n),
      op(82n),
      lget(14n),
      lget(13n),
      op(74n),
      op(113n),
      if_(64n),
      lget(14n),
      lset(13n),
      end()
    ));
  }
}

/** Emit SIMD128 `rt_r5_fdct8x8_hw(wsp, coff, sp, stride, qp, rtab) -> 1`. */
// local
function xaR5wFdct8x8Rec(): unknown {
  const body = xaBeWasmAsm(
    null,
    xaR5wWrap(0n, 6n),
    xaR5wWrap(1n, 7n),
    xaR5wWrap(2n, 8n),
    xaR5wWrap(3n, 9n),
    xaR5wWrap(4n, 10n),
    xaR5wWrap(5n, 11n),
    lget(6n),
    lget(7n),
    i32(3n),
    op(116n),
    op(106n),
    lset(7n),
    xaR5wFdctLdAll(0n),
    xaR5wTr8x8I16(18n, 26n),
    xaR5wFdctHalf(null, null),
    xaR5wFdctHalf(true, null),
    xaR5wTr8x8I16(18n, 26n),
    xaR5wFdctHalf(null, true),
    xaR5wFdctHalf(true, true),
    i32(0n),
    lset(12n),
    i32(0n),
    lset(13n),
    xaObjWasmLoop(64n),
    lget(12n),
    op(69n),
    if_(123n),
    lget(18n),
    else_(),
    lget(12n),
    i32(1n),
    op(70n),
    if_(123n),
    lget(19n),
    else_(),
    lget(12n),
    i32(2n),
    op(70n),
    if_(123n),
    lget(20n),
    else_(),
    lget(12n),
    i32(3n),
    op(70n),
    if_(123n),
    lget(21n),
    else_(),
    lget(12n),
    i32(4n),
    op(70n),
    if_(123n),
    lget(22n),
    else_(),
    lget(12n),
    i32(5n),
    op(70n),
    if_(123n),
    lget(23n),
    else_(),
    lget(12n),
    i32(6n),
    op(70n),
    if_(123n),
    lget(24n),
    else_(),
    lget(25n),
    end(),
    end(),
    end(),
    end(),
    end(),
    end(),
    end(),
    lset(42n),
    xaR5wFdctQuantCols(0n),
    lget(12n),
    i32(1n),
    op(106n),
    ltee(12n),
    i32(8n),
    op(72n),
    xaObjWasmBrIf(0n),
    end(),
    lget(6n),
    lget(13n),
    op(173n),
    mem(55n, 3n, 0n),
    i64(1n)
  );
  return [
    "rt_r5_fdct8x8_hw",
    xaR5wRep(6n, 126n, null),
    [126n],
    xaR5wRep(11n, 127n, xaR5wRep(1n, 126n, xaR5wRep(25n, 123n, null))),
    body
  ];
}

/** Push unsigned byte |a - b| of two v128 locals onto Wasm stack. */
// local
function xaR5wLpfAdiff(a: unknown, b: unknown, acc: unknown): unknown {
  return xaBeWasmAsm(
    acc,
    lget(a),
    lget(b),
    xaObjWasmSimd(115n),
    lget(b),
    lget(a),
    xaObjWasmSimd(115n),
    xaObjWasmSimd(80n)
  );
}

/** Apply signed saturating delta dloc to u8 v128 local rloc via XOR 0x80 (local 29): add-p -> add_sat_s else sub_sat_s. */
// local
function xaR5wLpfApply(rloc: unknown, dloc: unknown, addP: unknown, acc: unknown): unknown {
  return xaBeWasmAsm(
    acc,
    lget(rloc),
    lget(29n),
    xaObjWasmSimd(81n),
    lget(dloc),
    xaObjWasmSimd((al_truthy(addP) ? 111n : 114n)),
    lget(29n),
    xaObjWasmSimd(81n),
    lset(rloc)
  );
}

/** Compute MB delta (a_nh_lo/hi in 30/31, 63 in 32) * fac + 63 >> 7 -> narrow_s into local 27. */
// local
function xaR5wLpfMbDelta(fac: unknown, acc: unknown): unknown {
  return xaBeWasmAsm(
    acc,
    lget(30n),
    i32(fac),
    xaObjWasmSimd(16n),
    xaObjWasmSimd(149n),
    lget(32n),
    xaObjWasmSimd(142n),
    i32(7n),
    xaObjWasmSimd(140n),
    lget(31n),
    i32(fac),
    xaObjWasmSimd(16n),
    xaObjWasmSimd(149n),
    lget(32n),
    xaObjWasmSimd(142n),
    i32(7n),
    xaObjWasmSimd(140n),
    xaObjWasmSimd(101n),
    lset(27n)
  );
}

/** Emit 8x8 u8 in-register transpose on v128 locals 14..21 (p3..q3) using scratch 22..25. */
// local
function xaR5wLpfTr8x8(acc: unknown): unknown {
  const lo8 = [0n, 16n, 1n, 17n, 2n, 18n, 3n, 19n, 4n, 20n, 5n, 21n, 6n, 22n, 7n, 23n];
  const lo16 = [0n, 1n, 16n, 17n, 2n, 3n, 18n, 19n, 4n, 5n, 20n, 21n, 6n, 7n, 22n, 23n];
  const hi16 = [8n, 9n, 24n, 25n, 10n, 11n, 26n, 27n, 12n, 13n, 28n, 29n, 14n, 15n, 30n, 31n];
  const lo32 = [0n, 1n, 2n, 3n, 16n, 17n, 18n, 19n, 4n, 5n, 6n, 7n, 20n, 21n, 22n, 23n];
  const hi32 = [8n, 9n, 10n, 11n, 24n, 25n, 26n, 27n, 12n, 13n, 14n, 15n, 28n, 29n, 30n, 31n];
  const hi64 = [8n, 9n, 10n, 11n, 12n, 13n, 14n, 15n, 8n, 9n, 10n, 11n, 12n, 13n, 14n, 15n];
  return xaBeWasmAsm(
    acc,
    lget(14n),
    lget(15n),
    xaR5wShuf(lo8),
    lset(22n),
    lget(16n),
    lget(17n),
    xaR5wShuf(lo8),
    lset(23n),
    lget(18n),
    lget(19n),
    xaR5wShuf(lo8),
    lset(24n),
    lget(20n),
    lget(21n),
    xaR5wShuf(lo8),
    lset(25n),
    lget(22n),
    lget(23n),
    xaR5wShuf(lo16),
    lset(14n),
    lget(22n),
    lget(23n),
    xaR5wShuf(hi16),
    lset(15n),
    lget(24n),
    lget(25n),
    xaR5wShuf(lo16),
    lset(16n),
    lget(24n),
    lget(25n),
    xaR5wShuf(hi16),
    lset(17n),
    lget(14n),
    lget(16n),
    xaR5wShuf(lo32),
    lset(22n),
    lget(14n),
    lget(16n),
    xaR5wShuf(hi32),
    lset(23n),
    lget(15n),
    lget(17n),
    xaR5wShuf(lo32),
    lset(24n),
    lget(15n),
    lget(17n),
    xaR5wShuf(hi32),
    lset(25n),
    lget(22n),
    lset(14n),
    lget(22n),
    lget(22n),
    xaR5wShuf(hi64),
    lset(15n),
    lget(23n),
    lset(16n),
    lget(23n),
    lget(23n),
    xaR5wShuf(hi64),
    lset(17n),
    lget(24n),
    lset(18n),
    lget(24n),
    lget(24n),
    xaR5wShuf(hi64),
    lset(19n),
    lget(25n),
    lset(20n),
    lget(25n),
    lget(25n),
    xaR5wShuf(hi64),
    lset(21n)
  );
}

/** Mask upper 8 bytes of v128 local 25 (fmask) when eight-only or when local 7 == 8. */
// local
function xaR5wLpfMask8(eightOnly: unknown, acc: unknown): unknown {
  if (al_truthy(eightOnly)) {
    return xaBeWasmAsm(
      acc,
      lget(25n),
      xaR5wVconst([255n, 255n, 255n, 255n, 255n, 255n, 255n, 255n, 0n, 0n, 0n, 0n, 0n, 0n, 0n, 0n]),
      xaObjWasmSimd(78n),
      lset(25n)
    );
  } else {
    return xaBeWasmAsm(
      acc,
      lget(7n),
      i32(8n),
      op(70n),
      if_(64n),
      lget(25n),
      xaR5wVconst([255n, 255n, 255n, 255n, 255n, 255n, 255n, 255n, 0n, 0n, 0n, 0n, 0n, 0n, 0n, 0n]),
      xaObjWasmSimd(78n),
      lset(25n),
      end()
    );
  }
}

/** Emit v128.load64_zero when ld64-p else v128.load. */
// local
function xaR5wVldSel(ld64P: unknown, acc: unknown): unknown {
  if (al_truthy(ld64P)) {
    return xaR5wVld64z(0n, acc);
  } else {
    return xaR5wVld(0n, acc);
  }
}

/** Emit v128.store64_lane 0 when st64-p else v128.store. */
// local
function xaR5wVstSel(st64P: unknown, acc: unknown): unknown {
  if (al_truthy(st64P)) {
    return xaR5wVstLane(91n, 0n, 0n, acc);
  } else {
    return xaR5wVst(0n, acc);
  }
}

/**
 * Core SIMD128 VP8 normal filter on v128 locals 14..21 (p3..q3).
 * Inputs: i32 locals 7=cnt, 8=thresh2, 9=lim, 10=hev, 11=is_mb.
 * Sets i32 local 12 = any_filtered (0/1), local 13 = nonhev_any (0/1).
 */
// local
function xaR5wLpfCore(eightOnly: unknown, acc: unknown): unknown {
  return xaBeWasmAsm(
    acc,
    i32(0n),
    xaObjWasmSimd(17n),
    lset(28n),
    i32(128n),
    xaObjWasmSimd(15n),
    lset(29n),
    xaR5wLpfAdiff(16n, 17n),
    xaR5wLpfAdiff(18n, 19n),
    xaObjWasmSimd(121n),
    ltee(22n),
    lget(10n),
    xaObjWasmSimd(15n),
    xaObjWasmSimd(115n),
    lget(28n),
    xaObjWasmSimd(35n),
    xaObjWasmSimd(77n),
    lset(24n),
    lget(22n),
    xaR5wLpfAdiff(15n, 16n),
    xaObjWasmSimd(121n),
    xaR5wLpfAdiff(19n, 20n),
    xaObjWasmSimd(121n),
    xaR5wLpfAdiff(14n, 15n),
    xaObjWasmSimd(121n),
    xaR5wLpfAdiff(20n, 21n),
    xaObjWasmSimd(121n),
    lget(9n),
    xaObjWasmSimd(15n),
    xaObjWasmSimd(115n),
    lget(28n),
    xaObjWasmSimd(35n),
    lset(25n),
    xaR5wLpfAdiff(17n, 18n),
    lset(22n),
    xaR5wLpfAdiff(16n, 19n),
    lset(23n),
    lget(8n),
    i32(1n),
    op(106n),
    xaObjWasmSimd(16n),
    ltee(26n),
    lget(22n),
    xaObjWasmSimd(137n),
    i32(2n),
    xaObjWasmSimd(139n),
    lget(23n),
    xaObjWasmSimd(137n),
    xaObjWasmSimd(142n),
    xaObjWasmSimd(49n),
    lget(26n),
    lget(22n),
    xaObjWasmSimd(138n),
    i32(2n),
    xaObjWasmSimd(139n),
    lget(23n),
    xaObjWasmSimd(138n),
    xaObjWasmSimd(142n),
    xaObjWasmSimd(49n),
    xaObjWasmSimd(101n),
    lget(25n),
    xaObjWasmSimd(78n),
    lset(25n),
    xaR5wLpfMask8(eightOnly),
    lget(25n),
    xaObjWasmSimd(83n),
    ltee(12n),
    if_(64n),
    lget(25n),
    lget(24n),
    xaObjWasmSimd(79n),
    ltee(26n),
    xaObjWasmSimd(83n),
    lset(13n),
    lget(18n),
    xaObjWasmSimd(137n),
    lget(17n),
    xaObjWasmSimd(137n),
    xaObjWasmSimd(145n),
    i32(3n),
    xaObjWasmSimd(16n),
    xaObjWasmSimd(149n),
    lset(30n),
    lget(18n),
    xaObjWasmSimd(138n),
    lget(17n),
    xaObjWasmSimd(138n),
    xaObjWasmSimd(145n),
    i32(3n),
    xaObjWasmSimd(16n),
    xaObjWasmSimd(149n),
    lset(31n),
    lget(16n),
    lget(29n),
    xaObjWasmSimd(81n),
    lget(19n),
    lget(29n),
    xaObjWasmSimd(81n),
    xaObjWasmSimd(114n),
    lset(27n),
    lget(30n),
    lget(27n),
    xaObjWasmSimd(135n),
    xaObjWasmSimd(142n),
    lget(31n),
    lget(27n),
    xaObjWasmSimd(136n),
    xaObjWasmSimd(142n),
    xaObjWasmSimd(101n),
    lget(25n),
    xaObjWasmSimd(78n),
    ltee(27n),
    i32(4n),
    xaObjWasmSimd(15n),
    xaObjWasmSimd(111n),
    i32(3n),
    xaObjWasmSimd(108n),
    lset(22n),
    lget(27n),
    i32(3n),
    xaObjWasmSimd(15n),
    xaObjWasmSimd(111n),
    i32(3n),
    xaObjWasmSimd(108n),
    lset(23n),
    lget(11n),
    if_(64n),
    lget(27n),
    lget(24n),
    xaObjWasmSimd(79n),
    ltee(27n),
    xaObjWasmSimd(135n),
    lset(30n),
    lget(27n),
    xaObjWasmSimd(136n),
    lset(31n),
    i32(63n),
    xaObjWasmSimd(16n),
    lset(32n),
    xaR5wLpfMbDelta(27n),
    lget(23n),
    lget(27n),
    lget(24n),
    xaObjWasmSimd(82n),
    lset(33n),
    xaR5wLpfApply(17n, 33n, true),
    lget(22n),
    lget(27n),
    lget(24n),
    xaObjWasmSimd(82n),
    lset(33n),
    xaR5wLpfApply(18n, 33n, null),
    lget(13n),
    if_(64n),
    xaR5wLpfMbDelta(18n),
    xaR5wLpfApply(16n, 27n, true),
    xaR5wLpfApply(19n, 27n, null),
    xaR5wLpfMbDelta(9n),
    xaR5wLpfApply(15n, 27n, true),
    xaR5wLpfApply(20n, 27n, null),
    end(),
    else_(),
    lget(30n),
    lget(31n),
    xaObjWasmSimd(101n),
    lget(26n),
    xaObjWasmSimd(78n),
    ltee(27n),
    i32(4n),
    xaObjWasmSimd(15n),
    xaObjWasmSimd(111n),
    i32(3n),
    xaObjWasmSimd(108n),
    lset(32n),
    lget(27n),
    i32(3n),
    xaObjWasmSimd(15n),
    xaObjWasmSimd(111n),
    i32(3n),
    xaObjWasmSimd(108n),
    lset(33n),
    lget(23n),
    lget(33n),
    lget(24n),
    xaObjWasmSimd(82n),
    lset(27n),
    xaR5wLpfApply(17n, 27n, true),
    lget(22n),
    lget(32n),
    lget(24n),
    xaObjWasmSimd(82n),
    lset(27n),
    xaR5wLpfApply(18n, 27n, null),
    lget(13n),
    if_(64n),
    lget(32n),
    xaObjWasmSimd(135n),
    i32(1n),
    xaObjWasmSimd(16n),
    xaObjWasmSimd(142n),
    i32(1n),
    xaObjWasmSimd(140n),
    lget(32n),
    xaObjWasmSimd(136n),
    i32(1n),
    xaObjWasmSimd(16n),
    xaObjWasmSimd(142n),
    i32(1n),
    xaObjWasmSimd(140n),
    xaObjWasmSimd(101n),
    lset(27n),
    xaR5wLpfApply(16n, 27n, true),
    xaR5wLpfApply(19n, 27n, null),
    end(),
    end(),
    end()
  );
}

/** Load 8 rows of 16B (or 8B when ld64-p) at [ptr=local 4] advancing by stride (local 6) into v128 locals 14..21. */
// local
function xaR5wLpfLd8(r: unknown, ld64P: unknown, acc: unknown): unknown {
  if ((r >= 8n)) {
    return acc;
  } else {
    return xaR5wLpfLd8(al_wrap((r + 1n)), ld64P, xaBeWasmAsm(
      acc,
      lget(4n),
      xaR5wVldSel(ld64P),
      lset((14n + r)),
      lget(4n),
      lget(6n),
      op(106n),
      lset(4n)
    ));
  }
}

/** Store 8 transposed V-chunk rows from v128 locals 14..21 into [local 4 + r*stride]: kind 0=2B, 1=4B, 2=6B. */
// local
function xaR5wLpfVst8(r: unknown, kind: unknown, acc: unknown): unknown {
  if ((r >= 8n)) {
    return acc;
  } else {
    return xaR5wLpfVst8(al_wrap((r + 1n)), kind, ((kind === 0n) ? xaBeWasmAsm(
      acc,
      lget(4n),
      i32(1n),
      op(107n),
      lget((14n + r)),
      xaObjWasmSimdBytes(29n, [0n]),
      i64(24n),
      op(136n),
      op(167n),
      mem(59n, 0n, 0n),
      lget(4n),
      lget(6n),
      op(106n),
      lset(4n)
    ) : ((kind === 1n) ? xaBeWasmAsm(
      acc,
      lget(4n),
      i32(2n),
      op(107n),
      lget((14n + r)),
      xaObjWasmSimdBytes(29n, [0n]),
      i64(16n),
      op(136n),
      op(167n),
      mem(54n, 0n, 0n),
      lget(4n),
      lget(6n),
      op(106n),
      lset(4n)
    ) : xaBeWasmAsm(
      acc,
      lget(4n),
      i32(3n),
      op(107n),
      lget((14n + r)),
      xaObjWasmSimdBytes(29n, [0n]),
      i64(8n),
      op(136n),
      op(167n),
      mem(54n, 0n, 0n),
      lget(4n),
      i32(1n),
      op(106n),
      lget((14n + r)),
      xaObjWasmSimdBytes(29n, [0n]),
      i64(40n),
      op(136n),
      op(167n),
      mem(59n, 0n, 0n),
      lget(4n),
      lget(6n),
      op(106n),
      lset(4n)
    ))));
  }
}

/** Store one H-16 or H-8 LPF row v into [local 4]. */
// local
function xaR5wLpfHst1(st64P: unknown, v: unknown, acc: unknown): unknown {
  return xaBeWasmAsm(acc, lget(4n), lget(v), xaR5wVstSel(st64P));
}

/** Emit H-16 or H-8 store (st64-p=nil -> v128.store; st64-p=t -> v128.store64_lane 0) for p2..q2 respecting HEV/inner. */
// local
function xaR5wLpfHst(st64P: unknown, acc: unknown): unknown {
  return xaBeWasmAsm(
    acc,
    lget(5n),
    lget(6n),
    i32(3n),
    op(108n),
    op(107n),
    lset(4n),
    lget(13n),
    if_(64n),
    lget(11n),
    if_(64n),
    xaR5wLpfHst1(st64P, 15n),
    end(),
    lget(4n),
    lget(6n),
    op(106n),
    lset(4n),
    xaR5wLpfHst1(st64P, 16n),
    lget(4n),
    lget(6n),
    op(106n),
    lset(4n),
    xaR5wLpfHst1(st64P, 17n),
    lget(4n),
    lget(6n),
    op(106n),
    lset(4n),
    xaR5wLpfHst1(st64P, 18n),
    lget(4n),
    lget(6n),
    op(106n),
    lset(4n),
    xaR5wLpfHst1(st64P, 19n),
    lget(4n),
    lget(6n),
    op(106n),
    lset(4n),
    lget(11n),
    if_(64n),
    xaR5wLpfHst1(st64P, 20n),
    end(),
    else_(),
    lget(4n),
    lget(6n),
    i32(2n),
    op(108n),
    op(106n),
    lset(4n),
    xaR5wLpfHst1(st64P, 17n),
    lget(4n),
    lget(6n),
    op(106n),
    lset(4n),
    xaR5wLpfHst1(st64P, 18n),
    end()
  );
}

/** Emit SIMD128 `rt_r5_vp8_lpf_hw(mcm, dp, stride, blh) -> cnt` (full H-16/H-8/V-16/V-8 MB & inner). */
// local
function xaR5wVp8LpfRec(): unknown {
  const body = xaBeWasmAsm(
    null,
    xaR5wWrap(0n, 4n),
    xaR5wWrap(1n, 5n),
    xaR5wWrap(2n, 6n),
    xaR5wWrap(3n, 8n),
    lget(4n),
    i32(4n),
    op(118n),
    i32(255n),
    op(113n),
    lset(7n),
    lget(4n),
    i32(15n),
    op(113n),
    ltee(4n),
    i32(2n),
    op(72n),
    lset(11n),
    lget(8n),
    i32(255n),
    op(113n),
    lset(10n),
    lget(8n),
    i32(8n),
    op(118n),
    i32(255n),
    op(113n),
    lset(9n),
    lget(8n),
    i32(16n),
    op(118n),
    i32(255n),
    op(113n),
    i32(1n),
    op(116n),
    i32(1n),
    op(106n),
    lset(8n),
    lget(4n),
    i32(1n),
    op(113n),
    op(69n),
    if_(64n),
    lget(5n),
    lget(6n),
    i32(2n),
    op(116n),
    op(107n),
    lset(4n),
    lget(7n),
    i32(16n),
    op(70n),
    if_(64n),
    xaR5wLpfLd8(0n, null),
    else_(),
    xaR5wLpfLd8(0n, true),
    end(),
    xaR5wLpfCore(null),
    lget(12n),
    if_(64n),
    lget(7n),
    i32(16n),
    op(70n),
    if_(64n),
    xaR5wLpfHst(null),
    else_(),
    xaR5wLpfHst(true),
    end(),
    end(),
    else_(),
    lget(7n),
    i32(3n),
    op(118n),
    op(173n),
    lset(0n),
    xaObjWasmLoop(64n),
    lget(5n),
    i32(4n),
    op(107n),
    lset(4n),
    xaR5wLpfLd8(0n, true),
    xaR5wLpfTr8x8(),
    xaR5wLpfCore(true),
    lget(12n),
    if_(64n),
    xaR5wLpfTr8x8(),
    lget(5n),
    lset(4n),
    lget(13n),
    if_(64n),
    lget(11n),
    if_(64n),
    xaR5wLpfVst8(0n, 2n),
    else_(),
    xaR5wLpfVst8(0n, 1n),
    end(),
    else_(),
    xaR5wLpfVst8(0n, 0n),
    end(),
    end(),
    lget(5n),
    lget(6n),
    i32(3n),
    op(116n),
    op(106n),
    lset(5n),
    lget(0n),
    i64(1n),
    op(125n),
    ltee(0n),
    i64(0n),
    op(82n),
    xaObjWasmBrIf(0n),
    end(),
    end(),
    lget(7n),
    op(173n)
  );
  return [
    "rt_r5_vp8_lpf_hw",
    xaR5wRep(4n, 126n, null),
    [126n],
    xaR5wRep(10n, 127n, xaR5wRep(20n, 123n, null)),
    body
  ];
}

/** Dispatch Wasm32 SIMD128 R5 media leaf routines by name (never called when --wasm-no-simd is active). */
export function xaBeWasmR5MediaLeafRec(nm: unknown): unknown {
  if (al_equal(nm, "rt_r5_png_unfilter_hw")) {
    return xaR5wPngUnfilterRec();
  } else if (al_equal(nm, "rt_r5_vp8l_xform_hw")) {
    return xaR5wVp8lXformRec();
  } else if (al_equal(nm, "rt_r5_idct8x8_hw")) {
    return xaR5wIdct8x8Rec();
  } else if (al_equal(nm, "rt_r5_fdct8x8_hw")) {
    return xaR5wFdct8x8Rec();
  } else if (al_equal(nm, "rt_r5_vp8_lpf_hw")) {
    return xaR5wVp8LpfRec();
  } else {
    return null;
  }
}

/** True when any instruction in `insts[i..n)` is an `f64` `l.loadx` (candidates for SIMD128 f64x2 pre-loop). */
// local
function xaBeWasmBlkHasF64LoadxP(insts: unknown, i: unknown, n: unknown): unknown {
  if ((i >= n)) {
    return null;
  } else {
    const ins = xaAirVInstAt(insts, i);
    const ds = xaAirInstDsts(ins);
    if ((al_equal(al_str(xaAirInstOp(ins)), "l.loadx") &&
      pairp(ds) &&
      al_equal(al_str(xaAirVDstType(head(ds))), "f64"))) {
      return true;
    } else {
      return xaBeWasmBlkHasF64LoadxP(insts, al_wrap((i + 1n)), n);
    }
  }
}

/** True when any block in `blks[bi..nb)` contains an `f64` `l.loadx`. */
export function xaBeWasmFnHasF64LoadxP(blks: unknown, bi: unknown, nb: unknown): unknown {
  if ((bi >= nb)) {
    return null;
  } else {
    const insts = xaAirBlkInsts(xaAirVBlkAt(blks, bi));
    if (al_truthy(xaBeWasmBlkHasF64LoadxP(insts, 0n, xaAirVNinsts(insts)))) {
      return true;
    } else {
      return xaBeWasmFnHasF64LoadxP(blks, al_wrap((bi + 1n)), nb);
    }
  }
}

/** True when block named `bnm` in `blks[0..nb)` is a 0-param, 0-inst block returning `(var iv-nm)` directly. */
// local
function xaBeWasmF64x2RetIvBlkP(blks: unknown, i: unknown, nb: unknown, bnm: unknown, ivNm: unknown): unknown {
  if ((i >= nb)) {
    return null;
  } else {
    const b = xaAirVBlkAt(blks, i);
    if (al_equal(al_str(xaAirBlkName(b)), bnm)) {
      const tm = xaAirBlkTerm(b);
      return (
        al_bool((xaAirBlkParams(b) === null)) &&
        (
          al_bool((xaAirVNinsts(xaAirBlkInsts(b)) === 0n)) &&
          (
            al_bool((!(tm === null))) &&
            (
              al_equal(al_str(xaAirTermOp(tm)), "ret") &&
              (
                al_bool((xaListLen(xaAirTermArgs(tm)) === 1n)) &&
                (
                  al_eq(xaAirVOpTag(head(xaAirTermArgs(tm))), sym("var")) &&
                  al_equal(al_str(xaAirVOpArg1(head(xaAirTermArgs(tm)))), ivNm)
                )
              )
            )
          )
        )
      );
    } else {
      return xaBeWasmF64x2RetIvBlkP(blks, al_wrap((i + 1n)), nb, bnm, ivNm);
    }
  }
}

/** True when `ins` matches `(= (d f64) (l.loadx (type f64) base iv (i 1) (i off)))` with `iv` matching `iv-nm` and `base` in `bm`. */
// local
function xaBeWasmF64x2LdP(ins: unknown, ivNm: unknown, bm: unknown, tiv32: unknown): unknown {
  const op = al_str(xaAirInstOp(ins));
  const as = xaAirInstArgs(ins);
  const ds = xaAirInstDsts(ins);
  if ((al_equal(op, "l.loadx") &&
    pairp(ds) &&
    al_equal(al_str(xaAirVDstType(head(ds))), "f64") &&
    (xaListLen(as) === 5n) &&
    al_eq(xaAirVOpTag(nth(1n, as)), sym("var")) &&
    al_eq(xaAirVOpTag(nth(2n, as)), sym("var")) &&
    al_equal(al_str(xaAirVOpArg1(nth(2n, as))), ivNm) &&
    al_eq(xaAirVOpTag(nth(3n, as)), sym("imm-i")) &&
    (xaAirVOpArg1(nth(3n, as)) === 1n) &&
    al_eq(xaAirVOpTag(nth(4n, as)), sym("imm-i")) &&
    (xaAirVOpArg1(nth(4n, as)) >= 0n) &&
    (xaAirVOpArg1(nth(4n, as)) <= 4294967295n))) {
    const bnm = al_str(xaAirVOpArg1(nth(1n, as)));
    const bloc = (bm.get(bnm) ?? null);
    if (((bloc === null) || ((!(tiv32 === null)) && (bloc === tiv32)))) {
      return null;
    } else {
      return [al_str(xaAirVDstName(head(ds))), bloc, xaAirVOpArg1(nth(4n, as))];
    }
  } else {
    return null;
  }
}

/** True when `ins` matches `(= (d f64) (l.fsub (var src-nm) (var rhs)))` returning `(dst-nm . rhs-op)`. */
// local
function xaBeWasmF64x2SubP(ins: unknown, srcNm: unknown): unknown {
  const as = xaAirInstArgs(ins);
  const ds = xaAirInstDsts(ins);
  if ((al_equal(al_str(xaAirInstOp(ins)), "l.fsub") &&
    pairp(ds) &&
    (xaListLen(as) === 2n) &&
    al_eq(xaAirVOpTag(nth(0n, as)), sym("var")) &&
    al_equal(al_str(xaAirVOpArg1(nth(0n, as))), srcNm) &&
    al_eq(xaAirVOpTag(nth(1n, as)), sym("var")))) {
    return cons(al_str(xaAirVDstName(head(ds))), nth(1n, as));
  } else {
    return null;
  }
}

/** True when `ins` matches `(= (d f64) (l.fmul (var v) (var v)))` returning `dst-nm`. */
// local
function xaBeWasmF64x2SqP(ins: unknown, vnm: unknown): unknown {
  const as = xaAirInstArgs(ins);
  const ds = xaAirInstDsts(ins);
  if ((al_equal(al_str(xaAirInstOp(ins)), "l.fmul") &&
    pairp(ds) &&
    (xaListLen(as) === 2n) &&
    al_eq(xaAirVOpTag(nth(0n, as)), sym("var")) &&
    al_equal(al_str(xaAirVOpArg1(nth(0n, as))), vnm) &&
    al_eq(xaAirVOpTag(nth(1n, as)), sym("var")) &&
    al_equal(al_str(xaAirVOpArg1(nth(1n, as))), vnm))) {
    return al_str(xaAirVDstName(head(ds)));
  } else {
    return null;
  }
}

/** Verify `b2`'s `jump b0` args: `iv-nm` receives `step-dst`, and every other `b0` param is passed unchanged to itself. */
// local
function xaBeWasmF64x2B2ArgsOkP(bps: unknown, jargs: unknown, ivNm: unknown, stepDst: unknown): unknown {
  if (((bps === null) && (jargs === null))) {
    return true;
  } else if (((bps === null) || (jargs === null))) {
    return null;
  } else {
    const pnm = al_str(xaAirVParamName(head(bps)));
    const a = head(jargs);
    const want = (al_equal(pnm, ivNm) ? stepDst : pnm);
    if ((al_eq(xaAirVOpTag(a), sym("var")) && al_equal(al_str(xaAirVOpArg1(a)), want))) {
      return xaBeWasmF64x2B2ArgsOkP(tail(bps), tail(jargs), ivNm, stepDst);
    } else {
      return null;
    }
  }
}

/** True when variable name `vnm` is not defined by any instruction in `insts[i..n)`. */
// local
function xaBeWasmF64x2NotDefInP(vnm: unknown, insts: unknown, i: unknown, n: unknown): unknown {
  if ((i >= n)) {
    return true;
  } else {
    const ds = xaAirInstDsts(xaAirVInstAt(insts, i));
    if ((pairp(ds) && al_equal(al_str(xaAirVDstName(head(ds))), vnm))) {
      return null;
    } else {
      return xaBeWasmF64x2NotDefInP(vnm, insts, al_wrap((i + 1n)), n);
    }
  }
}

/** True when `op` is a loop-invariant variable (not `iv-nm` and not defined in `b0`, `b1`, or `b2`). */
// local
function xaBeWasmF64x2InvVarP(op: unknown, ivNm: unknown, i0: unknown, n0: unknown, i1: unknown, n1: unknown, i2: unknown, n2: unknown): unknown {
  if ((!(al_eq(xaAirVOpTag(op), sym("var"))))) {
    return null;
  } else {
    const nm = al_str(xaAirVOpArg1(op));
    return (
      (!(al_equal(nm, ivNm)))
        ? (
          al_truthy(xaBeWasmF64x2NotDefInP(nm, i0, 0n, n0))
            ? (
              al_truthy(xaBeWasmF64x2NotDefInP(nm, i1, 0n, n1))
                ? xaBeWasmF64x2NotDefInP(nm, i2, 0n, n2)
                : null
            )
            : null
        )
        : null
    );
  }
}

/**
 * Match canonical 3-block read-only early-exit 2D f64 distance search loop `bi..bi+2` safe for f64x2 SIMD128 pre-loop.
 * Returns `(list iv-loc end-op bx-loc by-loc off xi-op yi-op thr-op dir-ret)` or nil.
 */
export function xaBeWasmF64x2MatchDist(blks: unknown, bi: unknown, le: unknown, ivSym: unknown, bm: unknown, fx_2: unknown): unknown {
  if (((!(al_wrap((le - bi)) === 2n)) || (ivSym === null) || (bm === null))) {
    return null;
  } else {
    const ivNm = al_str(ivSym);
    const ivLoc = ((fx_2.get("loc") ?? null).get(ivNm) ?? null);
    const ivSlot = ((fx_2.get("slots") ?? null).get(ivNm) ?? null);
    const b0 = xaAirVBlkAt(blks, bi);
    const b1 = xaAirVBlkAt(blks, al_wrap((bi + 1n)));
    const b2 = xaAirVBlkAt(blks, al_wrap((bi + 2n)));
    const i0 = xaAirBlkInsts(b0);
    const n0 = xaAirVNinsts(i0);
    const i1 = xaAirBlkInsts(b1);
    const n1 = xaAirVNinsts(i1);
    const i2 = xaAirBlkInsts(b2);
    const n2 = xaAirVNinsts(i2);
    const t0 = xaAirBlkTerm(b0);
    const t1 = xaAirBlkTerm(b1);
    const t2 = xaAirBlkTerm(b2);
    if (((ivLoc === null) ||
      (!(ivSlot === null)) ||
      (n0 < 2n) ||
      (n0 > 3n) ||
      (!(n1 === 8n)) ||
      (n2 < 1n) ||
      (n2 > 2n) ||
      (!(xaAirBlkParams(b1) === null)) ||
      (!(xaAirBlkParams(b2) === null)) ||
      (!(al_equal(al_str(xaAirTermOp(t0)), "br"))) ||
      (!(xaListLen(xaAirTermArgs(t0)) === 3n)) ||
      (!(al_equal(al_str(xaAirTermOp(t1)), "br"))) ||
      (!(xaListLen(xaAirTermArgs(t1)) === 3n)) ||
      (!(al_equal(al_str(xaAirTermOp(t2)), "jump"))) ||
      (!(xaListLen(xaAirTermArgs(t2)) === 1n)))) {
      return null;
    } else {
      const in00 = xaAirVInstAt(i0, 0n);
      const ivbOk = (
        al_equal(al_str(xaAirInstOp(in00)), "l.val.bits") &&
        (
          al_eq(xaAirVOpTag(nth(0n, xaAirInstArgs(in00))), sym("var")) &&
          al_equal(al_str(xaAirVOpArg1(nth(0n, xaAirInstArgs(in00)))), ivNm)
        )
      );
      const ivbNm = (al_truthy(ivbOk) ? al_str(xaAirVDstName(head(xaAirInstDsts(in00)))) : "");
      const in0c = xaAirVInstAt(i0, al_wrap((n0 - 1n)));
      const endR = ((n0 === 3n) ? (() => {
        const in01 = xaAirVInstAt(i0, 1n);
        const eok = al_equal(al_str(xaAirInstOp(in01)), "l.val.bits");
        const enm = (al_truthy(eok) ? al_str(xaAirVDstName(head(xaAirInstDsts(in01)))) : "");
        if ((al_truthy(eok) &&
          al_equal(al_str(xaAirInstOp(in0c)), "l.lt") &&
          al_eq(xaAirVOpTag(nth(0n, xaAirInstArgs(in0c))), sym("var")) &&
          al_equal(al_str(xaAirVOpArg1(nth(0n, xaAirInstArgs(in0c)))), ivbNm) &&
          al_eq(xaAirVOpTag(nth(1n, xaAirInstArgs(in0c))), sym("var")) &&
          al_equal(al_str(xaAirVOpArg1(nth(1n, xaAirInstArgs(in0c)))), enm))) {
          return nth(0n, xaAirInstArgs(in01));
        } else {
          return null;
        }
      })() : ((al_equal(al_str(xaAirInstOp(in0c)), "l.lt") &&
        al_eq(xaAirVOpTag(nth(0n, xaAirInstArgs(in0c))), sym("var")) &&
        al_equal(al_str(xaAirVOpArg1(nth(0n, xaAirInstArgs(in0c)))), ivbNm) &&
        al_eq(xaAirVOpTag(nth(1n, xaAirInstArgs(in0c))), sym("imm-i"))) ? nth(1n, xaAirInstArgs(in0c)) : null));
      const c0Dst = (
        (al_truthy(ivbOk) && pairp(xaAirInstDsts(in0c)))
          ? al_str(xaAirVDstName(head(xaAirInstDsts(in0c))))
          : ""
      );
      const t0Cond = nth(0n, xaAirTermArgs(t0));
      const cmp0Ok = (
        al_truthy(ivbOk)
          ? (
            al_bool((!(endR === null))) &&
            (
              al_eq(xaAirVOpTag(t0Cond), sym("var")) &&
              (
                al_equal(al_str(xaAirVOpArg1(t0Cond)), c0Dst) &&
                al_bool((xaAirVOpArg2(nth(1n, xaAirTermArgs(t0))) === null))
              )
            )
          )
          : null
      );
      const endOp = endR;
      const b0Thn = al_str(xaAirVOpArg1(nth(1n, xaAirTermArgs(t0))));
      const b1Els = al_str(xaAirVOpArg1(nth(2n, xaAirTermArgs(t1))));
      const b2Tgt = al_str(xaAirVOpArg1(nth(0n, xaAirTermArgs(t2))));
      const tiv32 = (fx_2.get("tiv32") ?? null);
      const ld0 = (al_truthy(cmp0Ok) ? xaBeWasmF64x2LdP(xaAirVInstAt(i1, 0n), ivbNm, bm, tiv32) : null);
      const sub0 = ((ld0 === null) ? null : xaBeWasmF64x2SubP(xaAirVInstAt(i1, 1n), nth(0n, ld0)));
      const ld1 = ((sub0 === null) ? null : xaBeWasmF64x2LdP(xaAirVInstAt(i1, 2n), ivbNm, bm, tiv32));
      const sub1 = ((ld1 === null) ? null : xaBeWasmF64x2SubP(xaAirVInstAt(i1, 3n), nth(0n, ld1)));
      const sq0 = ((sub1 === null) ? null : xaBeWasmF64x2SqP(xaAirVInstAt(i1, 4n), head(sub0)));
      const sq1 = ((sq0 === null) ? null : xaBeWasmF64x2SqP(xaAirVInstAt(i1, 5n), head(sub1)));
      const in16 = xaAirVInstAt(i1, 6n);
      const in17 = xaAirVInstAt(i1, 7n);
      const addOk = (
        al_bool((!(sq1 === null))) &&
        (
          al_equal(al_str(xaAirInstOp(in16)), "l.fadd") &&
          (
            al_eq(xaAirVOpTag(nth(0n, xaAirInstArgs(in16))), sym("var")) &&
            (
              al_equal(al_str(xaAirVOpArg1(nth(0n, xaAirInstArgs(in16)))), sq0) &&
              (
                al_eq(xaAirVOpTag(nth(1n, xaAirInstArgs(in16))), sym("var")) &&
                al_equal(al_str(xaAirVOpArg1(nth(1n, xaAirInstArgs(in16)))), sq1)
              )
            )
          )
        )
      );
      const sumNm = (al_truthy(addOk) ? al_str(xaAirVDstName(head(xaAirInstDsts(in16)))) : "");
      const t1Cond = nth(0n, xaAirTermArgs(t1));
      const fcmpOk = (
        al_truthy(addOk)
          ? (
            al_equal(al_str(xaAirInstOp(in17)), "l.fcmp") &&
            (
              pairp(xaAirInstDsts(in17)) &&
              (
                al_bool((xaListLen(xaAirInstArgs(in17)) === 3n)) &&
                (
                  al_equal(al_str(xaAirVOpArg1(nth(0n, xaAirInstArgs(in17)))), "olt") &&
                  (
                    al_eq(xaAirVOpTag(nth(1n, xaAirInstArgs(in17))), sym("var")) &&
                    (
                      al_equal(al_str(xaAirVOpArg1(nth(1n, xaAirInstArgs(in17)))), sumNm) &&
                      (
                        al_eq(xaAirVOpTag(nth(2n, xaAirInstArgs(in17))), sym("var")) &&
                        (
                          al_eq(xaAirVOpTag(t1Cond), sym("var")) &&
                          (
                            al_equal(al_str(xaAirVOpArg1(t1Cond)), al_str(xaAirVDstName(head(xaAirInstDsts(in17))))) &&
                            al_bool((xaAirVOpArg2(nth(2n, xaAirTermArgs(t1))) === null))
                          )
                        )
                      )
                    )
                  )
                )
              )
            )
          )
          : null
      );
      const in20 = xaAirVInstAt(i2, 0n);
      const stepOk = (
        al_equal(al_str(xaAirInstOp(in20)), "l.add") &&
        (
          al_eq(xaAirVOpTag(nth(0n, xaAirInstArgs(in20))), sym("var")) &&
          (
            al_equal(al_str(xaAirVOpArg1(nth(0n, xaAirInstArgs(in20)))), ivbNm) &&
            (
              al_eq(xaAirVOpTag(nth(1n, xaAirInstArgs(in20))), sym("imm-i")) &&
              al_bool((xaAirVOpArg1(nth(1n, xaAirInstArgs(in20))) === 8n))
            )
          )
        )
      );
      const stepAddNm = (
        (al_truthy(stepOk) && pairp(xaAirInstDsts(in20)))
          ? al_str(xaAirVDstName(head(xaAirInstDsts(in20))))
          : ""
      );
      const stepDst = ((!al_truthy(stepOk)) ? null : ((n2 === 1n) ? stepAddNm : (() => {
        const in21 = xaAirVInstAt(i2, 1n);
        if ((al_equal(al_str(xaAirInstOp(in21)), "l.fix.word") &&
          al_eq(xaAirVOpTag(nth(0n, xaAirInstArgs(in21))), sym("var")) &&
          al_equal(al_str(xaAirVOpArg1(nth(0n, xaAirInstArgs(in21)))), stepAddNm) &&
          pairp(xaAirInstDsts(in21)))) {
          return al_str(xaAirVDstName(head(xaAirInstDsts(in21))));
        } else {
          return null;
        }
      })()));
      const b2Jargs = xaAirVOpArg2(nth(0n, xaAirTermArgs(t2)));
      const b2Ok = (
        (!(stepDst === null))
          ? xaBeWasmF64x2B2ArgsOkP(xaAirBlkParams(b0), b2Jargs, ivNm, stepDst)
          : null
      );
      if ((al_truthy(fcmpOk) &&
        al_truthy(b2Ok) &&
        al_equal(b0Thn, al_str(xaAirBlkName(b1))) &&
        al_equal(b1Els, al_str(xaAirBlkName(b2))) &&
        al_equal(b2Tgt, al_str(xaAirBlkName(b0))) &&
        (nth(2n, ld0) === nth(2n, ld1)) &&
        al_truthy(xaBeWasmF64x2InvVarP(tail(sub0), ivNm, i0, n0, i1, n1, i2, n2)) &&
        al_truthy(xaBeWasmF64x2InvVarP(tail(sub1), ivNm, i0, n0, i1, n1, i2, n2)) &&
        al_truthy(xaBeWasmF64x2InvVarP(nth(2n, xaAirInstArgs(in17)), ivNm, i0, n0, i1, n1, i2, n2)) &&
        (al_eq(xaAirVOpTag(endOp), sym("imm-i")) ||
          al_truthy(xaBeWasmF64x2InvVarP(endOp, ivNm, i0, n0, i1, n1, i2, n2))) &&
        (!((fx_2.get("tv3") ?? null) === null)))) {
        const hitNm = al_str(xaAirVOpArg1(nth(1n, xaAirTermArgs(t1))));
        const dirRet = (
          (!(al_truthy((fx_2.get("framed") ?? null))))
            ? (
              (!(al_truthy((fx_2.get("cold-wrap") ?? null))))
                ? (
                  (!(al_truthy((fx_2.get("has-hnd") ?? null))))
                    ? (
                      (al_or((fx_2.get("nat") ?? null), () => 0n) === 0n)
                        ? (
                          al_equal((fx_2.get("res") ?? null), [126n])
                            ? (
                              (xaAirVOpArg2(nth(1n, xaAirTermArgs(t1))) === null)
                                ? xaBeWasmF64x2RetIvBlkP(blks, 0n, (fx_2.get("nb") ?? null), hitNm, ivNm)
                                : null
                            )
                            : null
                        )
                        : null
                    )
                    : null
                )
                : null
            )
            : null
        );
        return [
          ivLoc,
          endOp,
          nth(1n, ld0),
          nth(1n, ld1),
          nth(2n, ld0),
          tail(sub0),
          tail(sub1),
          nth(2n, xaAirInstArgs(in17)),
          dirRet
        ];
      } else {
        return null;
      }
    }
  }
}

/** Emit `f64x2.lt(dx*dx + dy*dy, tv2)` for two contiguous f64 lanes at `bx+tiv+off` / `by+tiv+off` using `tmp`. */
// local
function xaBeWasmF64x2PairLt(bx: unknown, by: unknown, tiv: unknown, off: unknown, tv0: unknown, tv1: unknown, tv2: unknown, tmp: unknown, acc: unknown): unknown {
  const __th_1 = acc;
  const __th_2 = xaObjWasmLocalGet(bx, __th_1);
  const __th_3 = xaObjWasmLocalGet(tiv, __th_2);
  const __th_4 = xaObjWasmOp(106n, __th_3);
  const __th_5 = xaObjWasmSimd(0n, __th_4);
  const __th_6 = xaObjWasmUleb(3n, __th_5);
  const __th_7 = xaObjWasmUleb(off, __th_6);
  const __th_8 = xaObjWasmLocalGet(tv0, __th_7);
  const __th_9 = xaObjWasmSimd(241n, __th_8);
  const __th_10 = xaObjWasmLocalTee(tmp, __th_9);
  const __th_11 = xaObjWasmLocalGet(tmp, __th_10);
  const __th_12 = xaObjWasmSimd(242n, __th_11);
  const __th_13 = xaObjWasmLocalGet(by, __th_12);
  const __th_14 = xaObjWasmLocalGet(tiv, __th_13);
  const __th_15 = xaObjWasmOp(106n, __th_14);
  const __th_16 = xaObjWasmSimd(0n, __th_15);
  const __th_17 = xaObjWasmUleb(3n, __th_16);
  const __th_18 = xaObjWasmUleb(off, __th_17);
  const __th_19 = xaObjWasmLocalGet(tv1, __th_18);
  const __th_20 = xaObjWasmSimd(241n, __th_19);
  const __th_21 = xaObjWasmLocalTee(tmp, __th_20);
  const __th_22 = xaObjWasmLocalGet(tmp, __th_21);
  const __th_23 = xaObjWasmSimd(242n, __th_22);
  const __th_24 = xaObjWasmSimd(240n, __th_23);
  const __th_25 = xaObjWasmLocalGet(tv2, __th_24);
  return xaObjWasmSimd(73n, __th_25);
}

/** Emit exact hit-offset exit: `hit = tiv + (((tmsk & 1) == 0) << 3)` -> set `$mvn = 1` + `return`, or `br br-depth`. */
// local
function xaBeWasmF64x2HitExit(tiv: unknown, tmsk: unknown, dirRet: unknown, brDepth: unknown, acc: unknown): unknown {
  const ah = xaObjWasmOp(
    106n,
    xaObjWasmOp(
      116n,
      xaObjWasmI32Const(
        3n,
        xaObjWasmOp(
          69n,
          xaObjWasmOp(113n, xaObjWasmI32Const(1n, xaObjWasmLocalGet(tmsk, xaObjWasmLocalGet(tiv, acc))))
        )
      )
    )
  );
  if (al_truthy(dirRet)) {
    return xaObjWasmOp(15n, xaObjWasmGlobalSet(xaBeWasmGMvn(), xaObjWasmI32Const(1n, xaObjWasmOp(173n, ah))));
  } else {
    return xaObjWasmBr(brDepth, xaObjWasmLocalSet(tiv, ah));
  }
}

/** Emit hoisted v128-local f64x2 SIMD128 2-wide pre-loop with i64x2.bitmask exact hit index for early-exit 2D search. */
export function xaBeWasmEmitF64x2DistPreloop(m: unknown, fx_2: unknown, mc: unknown, acc: unknown): unknown {
  const ivLoc = nth(0n, m);
  const endOp = nth(1n, m);
  const bx = nth(2n, m);
  const by = nth(3n, m);
  const off = nth(4n, m);
  const xiOp = nth(5n, m);
  const yiOp = nth(6n, m);
  const thrOp = nth(7n, m);
  const dirRet = nth(8n, m);
  const tiv = (fx_2.get("tiv32") ?? null);
  const tend = (fx_2.get("ti2") ?? null);
  const tmsk = (fx_2.get("ti") ?? null);
  const tv0 = (fx_2.get("tv0") ?? null);
  const tv1 = (fx_2.get("tv1") ?? null);
  const tv2 = (fx_2.get("tv2") ?? null);
  const tv3 = (fx_2.get("tv3") ?? null);
  const rEnd = xaBeWasmOp(endOp, 126n, null, fx_2, mc, acc);
  const g0 = xaObjWasmOp(
    88n,
    xaObjWasmI64Const(2147483632n, xaObjWasmLocalTee((fx_2.get("ta") ?? null), head(rEnd)))
  );
  const g1 = xaObjWasmOp(113n, xaObjWasmOp(88n, xaObjWasmI64Const(2147483632n, xaObjWasmLocalGet(ivLoc, g0))));
  const a0 = xaObjWasmIf(64n, g1);
  const a1 = xaObjWasmLocalSet(tend, xaObjWasmOp(167n, xaObjWasmLocalGet((fx_2.get("ta") ?? null), a0)));
  const a2 = xaObjWasmLocalSet(tiv, xaObjWasmOp(167n, xaObjWasmLocalGet(ivLoc, a1)));
  const a2b = xaObjWasmIf(
    64n,
    xaObjWasmOp(
      77n,
      xaObjWasmLocalGet(tend, xaObjWasmOp(106n, xaObjWasmI32Const(16n, xaObjWasmLocalGet(tiv, a2))))
    )
  );
  const a2c = xaObjWasmLocalSet(tend, xaObjWasmOp(107n, xaObjWasmI32Const(16n, xaObjWasmLocalGet(tend, a2b))));
  const rXi = xaBeWasmOp(xiOp, 124n, null, fx_2, tail(rEnd), a2c);
  const aXi = xaObjWasmLocalSet(tv0, xaObjWasmSimd(20n, head(rXi)));
  const rYi = xaBeWasmOp(yiOp, 124n, null, fx_2, tail(rXi), aXi);
  const aYi = xaObjWasmLocalSet(tv1, xaObjWasmSimd(20n, head(rYi)));
  const rTh = xaBeWasmOp(thrOp, 124n, null, fx_2, tail(rYi), aYi);
  const aTh = xaObjWasmLocalSet(tv2, xaObjWasmSimd(20n, head(rTh)));
  const a3 = xaObjWasmLoop(64n, xaObjWasmBlock(64n, aTh));
  const a4 = xaObjWasmBrIf(1n, xaObjWasmOp(75n, xaObjWasmLocalGet(tend, xaObjWasmLocalGet(tiv, a3))));
  const a7 = xaObjWasmIf(
    64n,
    xaObjWasmLocalTee(
      tmsk,
      xaObjWasmSimd(196n, xaBeWasmF64x2PairLt(bx, by, tiv, off, tv0, tv1, tv2, tv3, a4))
    )
  );
  const a8 = xaObjWasmEnd(xaBeWasmF64x2HitExit(tiv, tmsk, dirRet, 2n, a7));
  const a10 = xaObjWasmEnd(
    xaObjWasmEnd(
      xaObjWasmBr(
        0n,
        xaObjWasmLocalSet(tiv, xaObjWasmOp(106n, xaObjWasmI32Const(16n, xaObjWasmLocalGet(tiv, a8))))
      )
    )
  );
  const a11 = xaObjWasmEnd(xaObjWasmEnd(xaObjWasmLocalSet(ivLoc, xaObjWasmOp(173n, xaObjWasmLocalGet(tiv, a10)))));
  return cons(a11, tail(rTh));
}

/**
 * Emit SIMD128 (when `not ns`) or scalar 4x-unrolled unchecked 64-bit word fill loop for `rt_w1x_fill64`.
 * Params: 0=dp, 1=nw, 2=w64, 3=res; Locals: 6=p32 (i32), 7=cnt32 (i32), 8=v (v128 when `not ns`).
 */
// local
function xaBeWasmFill64Loop(ns: unknown, acc: unknown): unknown {
  if (al_truthy(ns)) {
    return xaBeWasmAsm(
      acc,
      lget(7n),
      i32(4n),
      op(79n),
      if_(64n),
      xaObjWasmLoop(64n),
      lget(6n),
      lget(2n),
      mem(55n, 3n, 0n),
      lget(6n),
      lget(2n),
      mem(55n, 3n, 8n),
      lget(6n),
      lget(2n),
      mem(55n, 3n, 16n),
      lget(6n),
      lget(2n),
      mem(55n, 3n, 24n),
      lget(6n),
      i32(32n),
      op(106n),
      lset(6n),
      lget(7n),
      i32(4n),
      op(107n),
      ltee(7n),
      i32(4n),
      op(79n),
      xaObjWasmBrIf(0n),
      end(),
      end(),
      lget(7n),
      if_(64n),
      xaObjWasmLoop(64n),
      lget(6n),
      lget(2n),
      mem(55n, 3n, 0n),
      lget(6n),
      i32(8n),
      op(106n),
      lset(6n),
      lget(7n),
      i32(1n),
      op(107n),
      ltee(7n),
      xaObjWasmBrIf(0n),
      end(),
      end()
    );
  } else {
    return xaBeWasmAsm(
      acc,
      lget(2n),
      xaObjWasmSimd(18n),
      lset(8n),
      lget(7n),
      i32(4n),
      op(79n),
      if_(64n),
      xaObjWasmLoop(64n),
      lget(6n),
      lget(8n),
      xaR5wVmem(11n, 3n, 0n),
      lget(6n),
      lget(8n),
      xaR5wVmem(11n, 3n, 16n),
      lget(6n),
      i32(32n),
      op(106n),
      lset(6n),
      lget(7n),
      i32(4n),
      op(107n),
      ltee(7n),
      i32(4n),
      op(79n),
      xaObjWasmBrIf(0n),
      end(),
      end(),
      lget(7n),
      i32(2n),
      op(79n),
      if_(64n),
      lget(6n),
      lget(8n),
      xaR5wVmem(11n, 3n, 0n),
      lget(6n),
      i32(16n),
      op(106n),
      lset(6n),
      lget(7n),
      i32(2n),
      op(107n),
      lset(7n),
      end(),
      lget(7n),
      if_(64n),
      lget(6n),
      lget(2n),
      mem(55n, 3n, 0n),
      end()
    );
  }
}

/**
 * Native Wasm32 bulk-memory leaf for `rt_w1x_fill64`: single bounds check, `memory.fill` for 0/-1, and unchecked
 * SIMD128 (or scalar under `--wasm-no-simd`) stores for arbitrary 64-bit words.
 */
export function xaBeWasmFill64Rec(ns: unknown): unknown {
  const body = xaBeWasmAsm(
    null,
    lget(1n),
    i64(0n),
    op(87n),
    if_(64n),
    i32(1n),
    gset(xaBeWasmGMvn()),
    lget(3n),
    op(15n),
    end(),
    lget(1n),
    i64(536870911n),
    op(86n),
    xaBeWasmOobBr(),
    lget(1n),
    i64(3n),
    op(134n),
    ltee(4n),
    gget(xaBeWasmGMemlim()),
    ltee(5n),
    op(86n),
    xaBeWasmOobBr(),
    lget(0n),
    i64(4096n),
    op(125n),
    lget(5n),
    lget(4n),
    op(125n),
    op(86n),
    xaBeWasmOobBr(),
    lget(2n),
    op(80n),
    lget(2n),
    i64(-1n),
    op(81n),
    op(114n),
    if_(64n),
    lget(0n),
    op(167n),
    lget(2n),
    op(167n),
    lget(4n),
    op(167n),
    mfill(),
    i32(1n),
    gset(xaBeWasmGMvn()),
    lget(3n),
    op(15n),
    end(),
    lget(0n),
    op(167n),
    lset(6n),
    lget(1n),
    op(167n),
    lset(7n),
    xaBeWasmFill64Loop(ns),
    i32(1n),
    gset(xaBeWasmGMvn()),
    lget(3n)
  );
  return [
    "rt_w1x_fill64",
    [126n, 126n, 126n, 126n],
    [126n],
    (al_truthy(ns) ? [126n, 126n, 127n, 127n] : [126n, 126n, 127n, 127n, 123n]),
    body
  ];
}

/**
 * Bulk-memory Wasm32 overrides for strbuf/string/GC copy routines (replaces per-16B `__wasm_chk16` SIMD copy ladders
 * with single hardware `memory.copy` ops; compatible with default, `--wasm-compact`, and `--wasm-embedded`).
 */
export function xaBeWasmBulkRtOverrides(): unknown {
  return [
    [
      sym("routine"),
      "rt_w1d_strbuf_reserve",
      [[sym("sb"), sym("val")], [sym("extra"), sym("i64")], [sym("unique"), sym("i64")]],
      sym("->"),
      [sym("val"), sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("w"), sym("i64"), [sym("val->i64"), sym("sb")]]],
        [
          sym("if"),
          [
            sym("or"),
            [sym("!="), [sym("and"), sym("w"), 7n], 5n],
            [sym("!="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], -5n], 248n], 208n]
          ],
          [sym("progn"), [sym("call"), "rt_w1d_strbuf_err", sym("sb")], [sym("ret"), [null], 0n]]
        ]
      ],
      [
        sym("let*"),
        [
          [sym("p"), sym("ptr"), [sym("i64->ptr"), [sym("val->i64"), sym("sb")]]],
          [sym("n"), sym("i64"), [sym("load"), sym("i64"), sym("p"), 3n]],
          [sym("cap"), sym("i64"), [sym("load"), sym("i64"), sym("p"), 11n]],
          [sym("need"), sym("i64"), [sym("+"), sym("n"), sym("extra")]]
        ],
        [
          sym("if"),
          [sym("u>"), sym("need"), 268435456n],
          [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), [null], 0n]]
        ],
        [sym("if"), [sym("=="), sym("extra"), 0n], [sym("ret"), sym("sb"), sym("n")]],
        [
          sym("if"),
          [
            sym("and"),
            [sym("!="), sym("unique"), 0n],
            [sym("<="), sym("need"), sym("cap")],
            [sym("!="), [sym("call"), "rt_w1d_strbuf_writable", sym("sb")], 0n]
          ],
          [sym("ret"), sym("sb"), sym("n")]
        ],
        [
          sym("let"),
          [[sym("next"), sym("i64"), sym("cap")]],
          [
            sym("while"),
            [sym("<"), sym("next"), sym("need")],
            [
              sym("set!"),
              sym("next"),
              [sym("if"), [sym(">"), sym("next"), 134217728n], 268435456n, [sym("shl"), sym("next"), 1n]]
            ]
          ],
          [
            sym("let"),
            [[sym("out"), sym("val"), [sym("call"), "rt_w1d_strbuf_alloc", sym("next"), sym("n")]]],
            [
              sym("if"),
              [sym(">"), sym("n"), 0n],
              [
                sym("memcpy"),
                [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("out")], 19n]],
                [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("sb")], 19n]],
                sym("n")
              ]
            ],
            [sym("ret"), sym("out"), sym("n")]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w1d_strbuf_copy_long",
      [
        [sym("sb"), sym("val")],
        [sym("src_i"), sym("i64")],
        [sym("dst_i"), sym("i64")],
        [sym("count"), sym("i64")],
        [sym("new_n"), sym("i64")]
      ],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [sym("memcpy"), [sym("i64->ptr"), sym("dst_i")], [sym("i64->ptr"), sym("src_i")], sym("count")],
      [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("val->i64"), sym("sb")]], 3n, sym("new_n")],
      [sym("ret"), sym("sb")]
    ],
    [
      sym("routine"),
      "rt_w1d_strbuf_to_str_slow",
      [[sym("sb"), sym("val")], [sym("n"), sym("i64")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [sym("if"), [sym("=="), sym("n"), 0n], [sym("ret"), [sym("data"), "rt_d_empty"]]],
      [
        sym("let"),
        [[sym("out"), sym("val"), [sym("call"), "rt_str_alloc_any", sym("n")]]],
        [
          sym("memcpy"),
          [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("out")], 14n]],
          [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("sb")], 19n]],
          sym("n")
        ],
        [sym("ret"), sym("out")]
      ]
    ],
    [
      sym("routine"),
      "rt_w1d_str_fill_long",
      [[sym("dst"), sym("i64")], [sym("src_i"), sym("i64")], [sym("n"), sym("i64")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("memcpy"),
        [sym("i64->ptr"), [sym("+"), sym("dst"), 16n]],
        [sym("i64->ptr"), sym("src_i")],
        sym("n")
      ],
      [sym("ret"), [sym("i64->val"), [sym("or"), sym("dst"), 2n]]]
    ],
    [
      sym("routine"),
      "rt_w1s_gc_copy_2gen",
      [
        [sym("v"), sym("i64")],
        [sym("ns"), sym("i64")],
        [sym("ne"), sym("i64")],
        [sym("os"), sym("i64")],
        [sym("oe"), sym("i64")],
        [sym("to_slot"), sym("i64")],
        [sym("is_maj"), sym("i64")]
      ],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("tg"), sym("i64"), [sym("and"), sym("v"), 7n]]],
        [sym("if"), [sym("u>="), [sym("-"), sym("tg"), 1n], 6n], [sym("ret"), sym("v")]],
        [
          sym("let*"),
          [
            [sym("obj"), sym("i64"), [sym("-"), sym("v"), sym("tg")]],
            [
              sym("nsz"),
              sym("i64"),
              [
                sym("if"),
                [sym("and"), [sym("!="), sym("ns"), 0n], [sym("u>"), sym("ne"), sym("ns")]],
                [sym("-"), sym("ne"), sym("ns")],
                0n
              ]
            ],
            [
              sym("osz"),
              sym("i64"),
              [
                sym("if"),
                [
                  sym("and"),
                  [sym("!="), sym("is_maj"), 0n],
                  [sym("!="), sym("os"), 0n],
                  [sym("u>"), sym("oe"), sym("os")]
                ],
                [sym("-"), sym("oe"), sym("os")],
                0n
              ]
            ]
          ],
          [
            sym("if"),
            [
              sym("not"),
              [
                sym("or"),
                [sym("u<"), [sym("-"), sym("obj"), sym("os")], sym("osz")],
                [sym("u<"), [sym("-"), sym("obj"), sym("ns")], sym("nsz")]
              ]
            ],
            [
              sym("progn"),
              [
                sym("if"),
                [
                  sym("and"),
                  [sym("or"), [sym("=="), sym("tg"), 2n], [sym("=="), sym("tg"), 5n]],
                  [sym("or"), [sym("!="), sym("is_maj"), 0n], [sym("=="), sym("os"), 0n]]
                ],
                [
                  sym("if"),
                  [
                    sym("!="),
                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), [sym("tc-load"), sym("base")], 69648n]], 0n],
                    0n
                  ],
                  [
                    sym("let"),
                    [[sym("hdr"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 0n]]],
                    [
                      sym("if"),
                      [
                        sym("or"),
                        [sym("!="), [sym("and"), sym("hdr"), 4n], 0n],
                        [sym("=="), [sym("and"), sym("hdr"), 248n], 144n]
                      ],
                      [sym("call-void"), "rt_w1s_sbin_mark", [sym("-"), sym("obj"), 16n]]
                    ]
                  ]
                ]
              ],
              [sym("ret"), sym("v")]
            ]
          ],
          [
            sym("let"),
            [[sym("hdr"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 0n]]],
            [
              sym("if"),
              [sym("!="), [sym("and"), sym("hdr"), 1n], 0n],
              [sym("ret"), [sym("or"), [sym("-"), sym("hdr"), 1n], sym("tg")]]
            ],
            [
              sym("let"),
              [[sym("totb"), sym("i64"), [sym("shr"), sym("hdr"), 8n]]],
              [
                sym("if"),
                [sym("and"), [sym("!="), sym("is_maj"), 0n], [sym("u>="), sym("totb"), 262144n]],
                [
                  sym("let"),
                  [
                    [
                      sym("lv"),
                      sym("i64"),
                      [sym("call"), "rt_w1s_los_try_promote", sym("obj"), sym("hdr"), sym("tg"), 1n]
                    ]
                  ],
                  [sym("if"), [sym("!="), sym("lv"), 0n], [sym("ret"), sym("lv")]]
                ]
              ],
              [
                sym("let*"),
                [
                  [sym("dst"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("to_slot")], 0n]],
                  [sym("op"), sym("ptr"), [sym("i64->ptr"), sym("obj")]],
                  [sym("dp"), sym("ptr"), [sym("i64->ptr"), sym("dst")]]
                ],
                [
                  sym("store"),
                  sym("i64"),
                  [sym("i64->ptr"), sym("to_slot")],
                  0n,
                  [sym("+"), sym("dst"), sym("totb")]
                ],
                [sym("store"), sym("i64"), sym("dp"), 0n, sym("hdr")],
                [
                  sym("if"),
                  [sym("=="), sym("totb"), 24n],
                  [
                    sym("progn"),
                    [sym("store"), sym("i64"), sym("dp"), 8n, [sym("load"), sym("i64"), sym("op"), 8n]],
                    [sym("store"), sym("i64"), sym("dp"), 16n, [sym("load"), sym("i64"), sym("op"), 16n]]
                  ],
                  [
                    sym("if"),
                    [sym("=="), sym("totb"), 16n],
                    [sym("store"), sym("i64"), sym("dp"), 8n, [sym("load"), sym("i64"), sym("op"), 8n]],
                    [
                      sym("if"),
                      [sym("=="), sym("totb"), 32n],
                      [
                        sym("progn"),
                        [sym("store"), sym("i64"), sym("dp"), 8n, [sym("load"), sym("i64"), sym("op"), 8n]],
                        [sym("store"), sym("i64"), sym("dp"), 16n, [sym("load"), sym("i64"), sym("op"), 16n]],
                        [sym("store"), sym("i64"), sym("dp"), 24n, [sym("load"), sym("i64"), sym("op"), 24n]]
                      ],
                      [
                        sym("memcpy"),
                        [sym("i64->ptr"), [sym("+"), sym("dst"), 8n]],
                        [sym("i64->ptr"), [sym("+"), sym("obj"), 8n]],
                        [sym("-"), sym("totb"), 8n]
                      ]
                    ]
                  ]
                ],
                [sym("store"), sym("i64"), sym("op"), 0n, [sym("or"), sym("dst"), 1n]],
                [sym("ret"), [sym("or"), sym("dst"), sym("tg")]]
              ]
            ]
          ]
        ]
      ]
    ]
  ];
}

