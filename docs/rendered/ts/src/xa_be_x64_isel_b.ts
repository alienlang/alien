// [Alien pure view (ts) | 104 fns, 0 structs | 0 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s: string): symbol => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
const al_str = (x: any): string => (typeof x === "symbol" ? (Symbol.keyFor(x) ?? x.description ?? "") : (x === null ? "nil" : (x === true ? "t" : (x === false ? "nil" : String(x))))); // str: symbols by name, nil/bool as nil/t, integers without n
const al_truthy = (x: any) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)
const al_bool = (x: any): any => (x ? true : null); // Alien predicates return true or null (nil)
const al_or = (a: any, b: any) => (al_truthy(a) ? a : b()); // Alien `or`: first non-nil operand
const al_eq = (a: any, b: any): any => (a === b ? true : null); // eq: identity (numbers by value; returns true or null)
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
function al_bytes(s: any): any { // UTF-8 bytes of a string; a lone surrogate U+DC80..U+DCFF stands for the raw byte 0x80..0xFF
  const out: number[] = [];
  for (const ch of s) {
    const c = ch.codePointAt(0)!;
    if (c >= 0xDC80 && c <= 0xDCFF) out.push(c - 0xDC00);
    else for (const b of new TextEncoder().encode(ch)) out.push(b);
  }
  return Uint8Array.from(out);
}
function al_idx(i: any): number { // integer index (BigInt) -> JS Number for array/string access; a float index is an error as in Alien
  if (typeof i !== "bigint") throw new TypeError("index must be an integer");
  return Number(i);
}
function al_at(v: any, i: any): any { // at: string -> byte code; negative i counts from the end (out of range raises as for vec; a list `at` yields nil)
  if (v === null) return null;
  const b = typeof v === "string" ? al_bytes(v) : v; // strings are byte strings (UTF-8)
  const k = i < 0 ? b.length + al_idx(i) : al_idx(i);
  if (k < 0 || k >= b.length) throw new Error("Index out of bounds");
  return (b instanceof Uint8Array || b instanceof Int32Array) ? BigInt(b[k]) : b[k]; // integer-typed arrays hold Numbers: widen to BigInt
}
function al_len(v: any): any { // len: strings are byte strings (UTF-8 byte count), vectors by element count (BigInt)
  return BigInt(typeof v === "string" ? al_bytes(v).length : (v instanceof Map ? v.size : v.length));
}
function al_vec_ref(v: any, i: any): any { // negative i counts from the end; out of range is an error
  const k = i < 0 ? v.length + al_idx(i) : al_idx(i);
  if (k < 0 || k >= v.length) throw new Error("Index out of bounds");
  return (v instanceof Uint8Array || v instanceof Int32Array) ? BigInt(v[k]) : v[k]; // integer-typed arrays hold Numbers: widen to BigInt
}
function al_mod(a: any, b: any): any { // integer floored modulo: result has the sign of b
  if (typeof a !== "bigint" || typeof b !== "bigint") throw new TypeError("mod expects integer operands");
  if (b === 0n) throw new Error("division by zero");
  const m = a % b;
  return (m !== 0n && (m < 0n) !== (b < 0n)) ? m + b : m;
}
const al_wrap = (x: any): any => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

/** Write tagged nil into RA-scheduled dead GC slots before arena exit so stale arena pointers are not evacuated. */
export function xaBeX64EmitScrubList(locs: unknown, fr: unknown, st: unknown): unknown {
  if ((locs === null)) {
    return st;
  } else {
    const xloc = xaBeX64ResolveLoc(head(locs), fr);
    return xaBeX64EmitScrubList(tail(locs), fr, xaBeX64StoreConstXloc(xloc, [sym("imm-nil")], null, null, st));
  }
}

/** Look up the list of GC locations to scrub at a given arena-exit instruction position. */
export function xaBeX64FindScrubLocs(aePos: unknown, plan: unknown): unknown {
  if ((plan === null)) {
    return null;
  } else if ((nth(0n, head(plan)) === aePos)) {
    return nth(1n, head(plan));
  } else {
    return xaBeX64FindScrubLocs(aePos, tail(plan));
  }
}

/** Copy evacuated multi-value results out of GC staging slots into h.arena.exit destinations. */
export function xaBeX64MoveStageToDsts(dsts: unknown, idx: unknown, argc: unknown, fr: unknown, locMap: unknown, vmap: unknown, st: unknown): unknown {
  if ((dsts === null)) {
    return st;
  } else {
    const d = head(dsts);
    const xloc = xaBeX64VregLoc(xaAirVDstName(d), locMap, vmap, fr);
    const st1 = (
      (idx < argc)
        ? xaBeX64MovXloc(xloc, cons(sym("mem"), xaBeX64StageSlotOff(fr, idx)), fr, st)
        : xaBeX64StoreConstXloc(xloc, [sym("imm-nil")], null, null, st)
    );
    return xaBeX64MoveStageToDsts(tail(dsts), al_wrap((idx + 1n)), argc, fr, locMap, vmap, st1);
  }
}

/** Lower h.arena.exit: scrub dead arena refs and call rt_arena_exit (single) or stage + rt_arena_exit_mv (multi). */
export function xaBeX64EmitArenaExit(dsts: unknown, args: unknown, ipos: unknown, raRes: unknown, locMap: unknown, vmap: unknown, fr: unknown, dataMap: unknown, st: unknown): unknown {
  const nd = xaListLen(dsts);
  const slocs = xaBeX64FindScrubLocs(ipos, xaAirRaResScrubPlan(raRes));
  if ((nd <= 1n)) {
    const st1 = (
      pairp(args)
        ? xaBeX64LoadOpGpr(head(args), 7n, locMap, vmap, fr, null, dataMap, st)
        : xaBeX64Emit([4n, 7n, 7n], st)
    );
    const st2 = xaBeX64EmitScrubList(slocs, fr, st1);
    const st3 = (() => {
      const __th_1 = st2;
      const __th_2 = xaBeX64Emit([4n, 11n, 0n], __th_1);
      const __th_3 = xaBeX64Emit([71n, 224n, 11n], __th_2);
      return xaBeX64Emit([9n, "rt_arena_exit"], __th_3);
    })();
    if ((nd === 1n)) {
      return xaBeX64StoreGpr(xaBeX64VregLoc(xaAirVDstName(head(dsts)), locMap, vmap, fr), 0n, st3);
    } else {
      return st3;
    }
  } else {
    const argc = xaListLen(args);
    const __th_1 = st;
    const __th_2 = xaBeX64StageArgsLoop(args, 0n, xaBeX64FrStageStart(fr), locMap, vmap, fr, dataMap, __th_1);
    const __th_3 = xaBeX64EmitScrubList(slocs, fr, __th_2);
    const __th_4 = xaBeX64Emit([9n, "rt_arena_exit_mv"], __th_3);
    const __th_5 = xaBeX64MoveStageToDsts(dsts, 0n, argc, fr, locMap, vmap, __th_4);
    return xaBeX64ScrubStageSlots(argc, fr, __th_5);
  }
}

/**
 * Lower h.catch.enter: push a 32-byte catch frame (prev, rbp, rsp, handler-rip) onto the
 * thread-context catch stack (gs:[208]) with overflow trap to rt_err_catch_depth.
 */
export function xaBeX64EmitCatchEnter(args: unknown, blkLblMap: unknown, bmap: unknown, st: unknown): unknown {
  const bref = head(args);
  const hbid = (bmap.get(xaAirVOpArg1(bref)) ?? null);
  const hlbl = xaBeX64BlockLabel(blkLblMap, hbid);
  const lzR = xaBeX64NewLbl(".Lctz_", st);
  const lzer = head(lzR);
  const lpR = xaBeX64NewLbl(".Lctp_", tail(lzR));
  const lpush = head(lpR);
  const leR = xaBeX64NewLbl(".Lcte_", tail(lpR));
  const lerr = head(leR);
  const __th_1 = tail(leR);
  const __th_2 = xaBeX64Emit([70n, 1n, 208n], __th_1);
  const __th_3 = xaBeX64Emit([10n, 1n, 0n], __th_2);
  const __th_4 = xaBeX64Emit([5n, "e", lzer], __th_3);
  const __th_5 = xaBeX64Emit([14n, 2n, 1n, 32n], __th_4);
  const __th_6 = xaBeX64Emit([70n, 0n, 0n], __th_5);
  const __th_7 = xaBeX64Emit([11n, 0n, 63392n], __th_6);
  const __th_8 = xaBeX64Emit([22n, 2n, 0n], __th_7);
  const __th_9 = xaBeX64Emit([5n, "ae", lerr], __th_8);
  const __th_10 = xaBeX64EmitCold([0n, lerr], __th_9);
  const __th_11 = xaBeX64EmitCold([9n, "rt_err_catch_depth"], __th_10);
  const __th_12 = xaBeX64EmitCold([75n], __th_11);
  const __th_13 = xaBeX64Emit([7n, lpush], __th_12);
  const __th_14 = xaBeX64Emit([0n, lzer], __th_13);
  const __th_15 = xaBeX64Emit([70n, 2n, 0n], __th_14);
  const __th_16 = xaBeX64Emit([11n, 2n, 8704n], __th_15);
  const __th_17 = xaBeX64Emit([0n, lpush], __th_16);
  const __th_18 = xaBeX64Emit([3n, 2n, 0n, 1n], __th_17);
  const __th_19 = xaBeX64Emit([3n, 2n, 8n, 5n], __th_18);
  const __th_20 = xaBeX64Emit([3n, 2n, 16n, 4n], __th_19);
  const __th_21 = xaBeX64Emit([15n, 0n, hlbl], __th_20);
  const __th_22 = xaBeX64Emit([3n, 2n, 24n, 0n], __th_21);
  return xaBeX64Emit([71n, 208n, 2n], __th_22);
}

/** Lower l.clz via `bsr` + `xor 63` with an explicit zero branch returning 64 (baseline x86-64, no LZCNT required). */
export function xaBeX64EmitClzClean(dstXloc: unknown, opA: unknown, locMap: unknown, vmap: unknown, fr: unknown, dataMap: unknown, st: unknown): unknown {
  const dg = xaBeX64OpGprId(dstXloc);
  const rD = ((dg >= 0n) ? dg : 11n);
  const ag = (
    al_eq(xaAirVOpTag(opA), sym("var"))
      ? xaBeX64OpGprId(xaBeX64VregLoc(xaAirVOpArg1(opA), locMap, vmap, fr))
      : -1n
  );
  const srcR = (((ag >= 0n) && (!(ag === rD))) ? ag : 11n);
  const lzeroR = xaBeX64NewLbl(".Lclz0_", st);
  const lzero = head(lzeroR);
  const ldnR = xaBeX64NewLbl(".Lclzd_", tail(lzeroR));
  const ldn = head(ldnR);
  const st0 = (
    (srcR === ag)
      ? tail(ldnR)
      : xaBeX64LoadOpGpr(opA, 11n, locMap, vmap, fr, null, dataMap, tail(ldnR))
  );
  if (((!(rD === 11n)) && (!(srcR === 11n)))) {
    const __th_1 = st0;
    const __th_2 = xaBeX64Emit([4n, 11n, 127n], __th_1);
    const __th_3 = xaBeX64Emit([139n, rD, srcR], __th_2);
    const __th_4 = xaBeX64Emit([76n, "e", rD, 11n], __th_3);
    const __th_5 = xaBeX64Emit([33n, rD, 63n], __th_4);
    return xaBeX64StoreGpr(dstXloc, rD, __th_5);
  } else if ((!(rD === 11n))) {
    const __th_1 = st0;
    const __th_2 = xaBeX64Emit([4n, rD, 127n], __th_1);
    const __th_3 = xaBeX64Emit([139n, 11n, 11n], __th_2);
    const __th_4 = xaBeX64Emit([76n, "ne", rD, 11n], __th_3);
    const __th_5 = xaBeX64Emit([33n, rD, 63n], __th_4);
    return xaBeX64StoreGpr(dstXloc, rD, __th_5);
  } else {
    const __th_1 = st0;
    const __th_2 = xaBeX64Emit([28n, srcR, srcR], __th_1);
    const __th_3 = xaBeX64Emit([5n, "e", lzero], __th_2);
    const __th_4 = xaBeX64Emit([139n, rD, srcR], __th_3);
    const __th_5 = xaBeX64Emit([33n, rD, 63n], __th_4);
    const __th_6 = xaBeX64Emit([7n, ldn], __th_5);
    const __th_7 = xaBeX64Emit([0n, lzero], __th_6);
    const __th_8 = xaBeX64Emit([4n, rD, 64n], __th_7);
    const __th_9 = xaBeX64Emit([0n, ldn], __th_8);
    return xaBeX64StoreGpr(dstXloc, rD, __th_9);
  }
}

/** Load an operand into an XMM register, pooling `imm-f` constants and narrowing to f32 via cvtsd2ss when ety is "f32". */
export function xaBeX64LoadOpXmmTyped(op: unknown, ety: unknown, xreg: unknown, locMap: unknown, vmap: unknown, fr: unknown, dataMap: unknown, st: unknown): unknown {
  return xaBeX64LoadOpXmmPooled(op, ety, xreg, locMap, vmap, fr, dataMap, st);
}

/**
 * Encode AVX2 `vpcmpgtb ymm_dst, ymm_src1, ymm_src2` (3-byte VEX `C4 b1 b2 64 ModRM`) padded with a 3-byte NOP
 * (`0F 1F 00`) as a positive 56-bit fixnum for opcode 46 (`quad-data`).
 */
// local
function xaBeX64VpcmpgtbQ64(dst: unknown, src1: unknown, src2: unknown): unknown {
  const rb = ((dst >= 8n) ? 0n : 1n);
  const bb = ((src2 >= 8n) ? 0n : 1n);
  const b1 = (al_wrap((rb << 7n)) | (64n | (al_wrap((bb << 5n)) | 1n)));
  const b2 = (al_wrap((al_wrap((15n - src1)) << 3n)) | 5n);
  const modrm = (192n | (al_wrap(((dst & 7n) << 3n)) | (src2 & 7n)));
  const lo = (196n | (al_wrap((b1 << 8n)) | (al_wrap((b2 << 16n)) | al_wrap((100n << 24n)))));
  const hi = (modrm | 2035456n);
  return (lo | al_wrap((hi << 32n)));
}

/** Encode AVX2 `vpcmpgtd ymm_dst, ymm_src1, ymm_src2` (3-byte VEX `C4 b1 b2 66 ModRM` + 3-byte NOP `0F 1F 00`). */
// local
function xaBeX64VpcmpgtdQ64(dst: unknown, src1: unknown, src2: unknown): unknown {
  const rb = ((dst >= 8n) ? 0n : 1n);
  const bb = ((src2 >= 8n) ? 0n : 1n);
  const b1 = (al_wrap((rb << 7n)) | (64n | (al_wrap((bb << 5n)) | 1n)));
  const b2 = (al_wrap((al_wrap((15n - src1)) << 3n)) | 5n);
  const modrm = (192n | (al_wrap(((dst & 7n) << 3n)) | (src2 & 7n)));
  const lo = (196n | (al_wrap((b1 << 8n)) | (al_wrap((b2 << 16n)) | al_wrap((102n << 24n)))));
  const hi = (modrm | 2035456n);
  return (lo | al_wrap((hi << 32n)));
}

/** Encode AVX `vmovmskps r32, ymm_src` (3-byte VEX `C4 b1 7C 50 ModRM` + 3-byte NOP `0F 1F 00`). */
// local
function xaBeX64VmovmskpsQ64(dg: unknown, sx: unknown): unknown {
  const rb = ((dg >= 8n) ? 0n : 1n);
  const bb = ((sx >= 8n) ? 0n : 1n);
  const b1 = (al_wrap((rb << 7n)) | (64n | (al_wrap((bb << 5n)) | 1n)));
  const modrm = (192n | (al_wrap(((dg & 7n) << 3n)) | (sx & 7n)));
  const lo = (196n | (al_wrap((b1 << 8n)) | (al_wrap((124n << 16n)) | al_wrap((80n << 24n)))));
  const hi = (modrm | 2035456n);
  return (lo | al_wrap((hi << 32n)));
}

/** Encode AVX `vmovmskpd r32, ymm_src` (3-byte VEX `C4 b1 7D 50 ModRM` + 3-byte NOP `0F 1F 00`). */
// local
function xaBeX64VmovmskpdQ64(dg: unknown, sx: unknown): unknown {
  const rb = ((dg >= 8n) ? 0n : 1n);
  const bb = ((sx >= 8n) ? 0n : 1n);
  const b1 = (al_wrap((rb << 7n)) | (64n | (al_wrap((bb << 5n)) | 1n)));
  const modrm = (192n | (al_wrap(((dg & 7n) << 3n)) | (sx & 7n)));
  const lo = (196n | (al_wrap((b1 << 8n)) | (al_wrap((125n << 16n)) | al_wrap((80n << 24n)))));
  const hi = (modrm | 2035456n);
  return (lo | al_wrap((hi << 32n)));
}

/**
 * Encode AVX `vcmppd ymm_dst, ymm_src1, ymm_src2, imm` prefixed with canonical 2-byte NOP `66 90`
 * with `imm` in `{0 (EQ_OQ), 1 (LT_OS)}` (< 8, so the 8-byte word fits strictly inside a positive 57-bit fixnum).
 */
// local
function xaBeX64VcmppdQ64(dst: unknown, src1: unknown, src2: unknown, imm: unknown): unknown {
  const rb = ((dst >= 8n) ? 0n : 1n);
  const bb = ((src2 >= 8n) ? 0n : 1n);
  const b1 = (al_wrap((rb << 7n)) | (64n | (al_wrap((bb << 5n)) | 1n)));
  const b2 = (al_wrap((al_wrap((15n - src1)) << 3n)) | 5n);
  const modrm = (192n | (al_wrap(((dst & 7n) << 3n)) | (src2 & 7n)));
  const lo = (102n | (al_wrap((144n << 8n)) | (al_wrap((196n << 16n)) | al_wrap((b1 << 24n)))));
  const hi = (b2 | (al_wrap((194n << 8n)) | (al_wrap((modrm << 16n)) | al_wrap((imm << 24n)))));
  return (lo | al_wrap((hi << 32n)));
}

/**
 * Float/SIMD binary op helper on XMM (dst = op-a op op-b; preserves operand order for NaN payload parity;
 * `f32-cvt-p` promotes f32->f64->op->f32; `simd16-p` uses 128b save/restore).
 */
export function xaBeX64EmitXmmBinopEx(xxOp: unknown, dstXloc: unknown, opA: unknown, opB: unknown, locMap: unknown, vmap: unknown, fr: unknown, dataMap: unknown, st: unknown, ety: unknown, f32CvtP: unknown, simd16P: unknown): unknown {
  const dx = xaBeX64OpXmmId(dstXloc);
  const bVarP = al_eq(xaAirVOpTag(opB), sym("var"));
  const bXloc = (al_truthy(bVarP) ? xaBeX64VregLoc(xaAirVOpArg1(opB), locMap, vmap, fr) : null);
  const aXloc = (
    al_eq(xaAirVOpTag(opA), sym("var"))
      ? xaBeX64VregLoc(xaAirVOpArg1(opA), locMap, vmap, fr)
      : null
  );
  const bx = (al_truthy(bVarP) ? xaBeX64OpXmmId(bXloc) : -1n);
  const ax = ((aXloc === null) ? -1n : xaBeX64OpXmmId(aXloc));
  const tmp0 = xaBeX64FrTmp0(fr);
  const tmp1 = xaBeX64FrTmp1(fr);
  const ldOp = ((al_truthy(simd16P) || al_truthy(xaBeX64FrHasSimd(fr))) ? 97n : 95n);
  const stOp = ((al_truthy(simd16P) || al_truthy(xaBeX64FrHasSimd(fr))) ? 98n : 96n);
  const immBF32 = (al_equal(ety, "f32") && al_bool((!al_truthy(bVarP))));
  const rD = ((dx >= 0n) ? dx : xaBeX64PickXmmTemp(((bx >= 0n) ? [bx] : null)));
  const st0 = ((dx < 0n) ? xaBeX64EmitXmmTmpSaveOp(fr, stOp, tmp0, rD, st) : st);
  if ((al_truthy(f32CvtP) ||
    al_truthy(immBF32) ||
    ((bx >= 0n) && (bx === rD) && (!(al_equal(aXloc, bXloc)))))) {
    const t1 = xaBeX64PickXmmTemp([rD, ((ax >= 0n) ? ax : -1n), ((bx >= 0n) ? bx : -1n)]);
    const s1 = (() => {
      const __th_1 = st0;
      const __th_2 = xaBeX64EmitXmmTmpSaveOp(fr, stOp, tmp1, t1, __th_1);
      const __th_3 = xaBeX64LoadOpXmmTyped(opB, ety, t1, locMap, vmap, fr, dataMap, __th_2);
      return xaBeX64LoadOpXmmTyped(opA, ety, rD, locMap, vmap, fr, dataMap, __th_3);
    })();
    const s2 = (
      al_truthy(f32CvtP)
        ? (() => {
          const __th_1 = s1;
          const __th_2 = xaBeX64Emit([116n, rD, rD], __th_1);
          const __th_3 = xaBeX64Emit([116n, t1, t1], __th_2);
          const __th_4 = xaBeX64Emit([xxOp, rD, t1], __th_3);
          return xaBeX64Emit([117n, rD, rD], __th_4);
        })()
        : xaBeX64Emit([xxOp, rD, t1], s1)
    );
    const s3 = (() => {
      const __th_1 = s2;
      const __th_2 = xaBeX64EmitXmmTmpRestOp(fr, ldOp, t1, tmp1, __th_1);
      return xaBeX64StoreXmm(dstXloc, rD, fr, __th_2);
    })();
    if ((dx < 0n)) {
      return xaBeX64EmitXmmTmpRestOp(fr, ldOp, rD, tmp0, s3);
    } else {
      return s3;
    }
  } else {
    const st1 = xaBeX64LoadOpXmmTyped(opA, ety, rD, locMap, vmap, fr, dataMap, st0);
    const st2 = (
      (bx >= 0n)
        ? xaBeX64Emit([xxOp, rD, bx], st1)
        : (() => {
          const t1 = xaBeX64PickXmmTemp([rD]);
          const __th_1 = st1;
          const __th_2 = xaBeX64EmitXmmTmpSaveOp(fr, stOp, tmp1, t1, __th_1);
          const __th_3 = xaBeX64LoadOpXmmTyped(opB, ety, t1, locMap, vmap, fr, dataMap, __th_2);
          const __th_4 = xaBeX64Emit([xxOp, rD, t1], __th_3);
          return xaBeX64EmitXmmTmpRestOp(fr, ldOp, t1, tmp1, __th_4);
        })()
    );
    const st3 = xaBeX64StoreXmm(dstXloc, rD, fr, st2);
    if ((dx < 0n)) {
      return xaBeX64EmitXmmTmpRestOp(fr, ldOp, rD, tmp0, st3);
    } else {
      return st3;
    }
  }
}

/**
 * Emit `ucomisd` (promoting f32 operands via cvtss2sd and swapping operands for lt/le/ugt/uge)
 * without clobbering live XMM vregs, returning the normalized predicate.
 */
export function xaBeX64EmitFcmpFlags(args: unknown, valtbl: unknown, locMap: unknown, vmap: unknown, fr: unknown, dataMap: unknown, st: unknown): unknown {
  const hasPred = (pairp(args) && al_eq(xaAirVOpTag(head(args)), sym("imm-sym")));
  const pred0 = (al_truthy(hasPred) ? stringDowncase(xaAirVOpArg1(head(args))) : "eq");
  const pred = (al_equal(pred0, "==") ? "eq" : (al_equal(pred0, "!=") ? "une" : (al_equal(pred0, "<") ? "olt" : (al_equal(pred0, "<=") ? "ole" : (al_equal(pred0, ">") ? "ogt" : (al_equal(pred0, ">=") ? "oge" : pred0))))));
  const rem = (al_truthy(hasPred) ? tail(args) : args);
  const opA = nth(0n, rem);
  const opB = nth(1n, rem);
  const f32P = al_or(
    xaAirVTypeIsP(xaAirVOpType(opA, valtbl), "f32"),
    () => xaAirVTypeIsP(xaAirVOpType(opB, valtbl), "f32")
  );
  const swapP = (
    al_equal(pred, "olt") ||
    (
      al_equal(pred, "lt") ||
      (
        al_equal(pred, "ole") ||
        (al_equal(pred, "le") || (al_equal(pred, "ugt") || al_equal(pred, "uge")))
      )
    )
  );
  const lhs = (al_truthy(swapP) ? opB : opA);
  const rhs = (al_truthy(swapP) ? opA : opB);
  const lx = (
    al_eq(xaAirVOpTag(lhs), sym("var"))
      ? xaBeX64OpXmmId(xaBeX64VregLoc(xaAirVOpArg1(lhs), locMap, vmap, fr))
      : -1n
  );
  const rx = (
    al_eq(xaAirVOpTag(rhs), sym("var"))
      ? xaBeX64OpXmmId(xaBeX64VregLoc(xaAirVOpArg1(rhs), locMap, vmap, fr))
      : -1n
  );
  const tmp0 = xaBeX64FrTmp0(fr);
  const tmp1 = xaBeX64FrTmp1(fr);
  const needTl = (al_truthy(f32P) ? f32P : al_bool((lx < 0n)));
  const needTr = (al_truthy(f32P) ? f32P : al_bool((rx < 0n)));
  const tl = ((!al_truthy(needTl)) ? lx : xaBeX64PickXmmTemp(((rx >= 0n) ? [rx] : null)));
  const tr = ((!al_truthy(needTr)) ? rx : xaBeX64PickXmmTemp([tl, ((lx >= 0n) ? lx : -1n)]));
  const s0 = (
    al_truthy(needTl)
      ? (() => {
        const __th_1 = st;
        const __th_2 = xaBeX64EmitXmmTmpSave(fr, 5n, tmp0, tl, __th_1);
        return xaBeX64LoadOpXmmTyped(lhs, (al_truthy(f32P) ? "f32" : "f64"), tl, locMap, vmap, fr, dataMap, __th_2);
      })()
      : st
  );
  const s0b = (al_truthy(f32P) ? xaBeX64Emit([116n, tl, tl], s0) : s0);
  const s1 = (
    al_truthy(needTr)
      ? (() => {
        const __th_1 = s0b;
        const __th_2 = xaBeX64EmitXmmTmpSave(fr, 5n, tmp1, tr, __th_1);
        return xaBeX64LoadOpXmmTyped(rhs, (al_truthy(f32P) ? "f32" : "f64"), tr, locMap, vmap, fr, dataMap, __th_2);
      })()
      : s0b
  );
  const s1b = (al_truthy(f32P) ? xaBeX64Emit([116n, tr, tr], s1) : s1);
  const s2 = xaBeX64Emit([91n, tl, tr], s1b);
  const s3 = (al_truthy(needTr) ? xaBeX64EmitXmmTmpRest(fr, tr, 5n, tmp1, s2) : s2);
  const s4 = (al_truthy(needTl) ? xaBeX64EmitXmmTmpRest(fr, tl, 5n, tmp0, s3) : s3);
  return cons(pred, s4);
}

/** Materialize an IEEE-754 floating-point comparison (ordered/unordered NaN semantics) to 0/1 in a GPR. */
export function xaBeX64EmitFcmp(dstXloc: unknown, args: unknown, valtbl: unknown, locMap: unknown, vmap: unknown, fr: unknown, dataMap: unknown, st: unknown): unknown {
  const res = xaBeX64EmitFcmpFlags(args, valtbl, locMap, vmap, fr, dataMap, st);
  const pred = head(res);
  const s4 = tail(res);
  const tmp0 = xaBeX64FrTmp0(fr);
  const dg = xaBeX64OpGprId(dstXloc);
  const t0 = ((dg < 0n) ? xaBeX64PickGprTemp(null) : -1n);
  const rd2 = ((dg >= 0n) ? dg : t0);
  const s5 = ((dg < 0n) ? xaBeX64Emit([3n, 5n, tmp0, rd2], s4) : s4);
  const s6 = ((al_equal(pred, "oeq") || al_equal(pred, "eq")) ? (() => {
    const __th_1 = s5;
    const __th_2 = xaBeX64Emit([140n, "e", rd2], __th_1);
    const __th_3 = xaBeX64Emit([141n, rd2], __th_2);
    const __th_4 = xaBeX64Emit([4n, 11n, 0n], __th_3);
    return xaBeX64Emit([76n, "b", rd2, 11n], __th_4);
  })() : (al_equal(pred, "ueq") ? (() => {
    const __th_1 = s5;
    const __th_2 = xaBeX64Emit([140n, "e", rd2], __th_1);
    return xaBeX64Emit([141n, rd2], __th_2);
  })() : (al_equal(pred, "one") ? (() => {
    const __th_1 = s5;
    const __th_2 = xaBeX64Emit([140n, "ne", rd2], __th_1);
    return xaBeX64Emit([141n, rd2], __th_2);
  })() : ((al_equal(pred, "une") || al_equal(pred, "ne")) ? (() => {
    const __th_1 = s5;
    const __th_2 = xaBeX64Emit([140n, "ne", rd2], __th_1);
    const __th_3 = xaBeX64Emit([141n, rd2], __th_2);
    const __th_4 = xaBeX64Emit([4n, 11n, 1n], __th_3);
    return xaBeX64Emit([76n, "b", rd2, 11n], __th_4);
  })() : ((al_equal(pred, "ult") || al_equal(pred, "ugt")) ? (() => {
    const __th_1 = s5;
    const __th_2 = xaBeX64Emit([140n, "b", rd2], __th_1);
    return xaBeX64Emit([141n, rd2], __th_2);
  })() : ((al_equal(pred, "ule") || al_equal(pred, "uge")) ? (() => {
    const __th_1 = s5;
    const __th_2 = xaBeX64Emit([140n, "be", rd2], __th_1);
    return xaBeX64Emit([141n, rd2], __th_2);
  })() : (al_equal(pred, "ord") ? (() => {
    const __th_1 = s5;
    const __th_2 = xaBeX64Emit([140n, "ae", rd2], __th_1);
    const __th_3 = xaBeX64Emit([141n, rd2], __th_2);
    const __th_4 = xaBeX64Emit([4n, 11n, 1n], __th_3);
    return xaBeX64Emit([76n, "ne", rd2, 11n], __th_4);
  })() : (al_equal(pred, "uno") ? (() => {
    const __th_1 = s5;
    const __th_2 = xaBeX64Emit([140n, "b", rd2], __th_1);
    const __th_3 = xaBeX64Emit([141n, rd2], __th_2);
    const __th_4 = xaBeX64Emit([4n, 11n, 0n], __th_3);
    return xaBeX64Emit([76n, "ne", rd2, 11n], __th_4);
  })() : (() => {
    const cc = (
      (al_equal(pred, "ole") || al_equal(pred, "le") || al_equal(pred, "oge") || al_equal(pred, "ge"))
        ? "ae"
        : "a"
    );
    const __th_1 = s5;
    const __th_2 = xaBeX64Emit([140n, cc, rd2], __th_1);
    return xaBeX64Emit([141n, rd2], __th_2);
  })()))))))));
  if ((dg >= 0n)) {
    return s6;
  } else {
    const __th_1 = s6;
    const __th_2 = xaBeX64StoreGpr(dstXloc, rd2, __th_1);
    return xaBeX64Emit([2n, rd2, 5n, tmp0], __th_2);
  }
}

/**
 * Emit a runtime CPUID feature-bit probe (preserving rbx, checking max leaf and optional
 * OSXSAVE/XGETBV YMM state) returning 0/1.
 */
export function xaBeX64EmitCpuidBit(leaf: unknown, subleaf: unknown, regId: unknown, mask: unknown, needXgetbv: unknown, d0Xloc: unknown, fr: unknown, st: unknown): unknown {
  const tmp0 = xaBeX64FrTmp0(fr);
  const lfailR = xaBeX64NewLbl(".Lcpf_", st);
  const lfail = head(lfailR);
  const ldoneR = xaBeX64NewLbl(".Lcpd_", tail(lfailR));
  const ldone = head(ldoneR);
  const isExt = al_bool((leaf >= 2147483648n));
  const st1 = (() => {
    const __th_1 = tail(ldoneR);
    const __th_2 = xaBeX64Emit([3n, 5n, tmp0, 3n], __th_1);
    const __th_3 = xaBeX64Emit([4n, 0n, (al_truthy(isExt) ? 2147483648n : 0n)], __th_2);
    const __th_4 = xaBeX64Emit([103n], __th_3);
    const __th_5 = xaBeX64Emit([4n, 11n, leaf], __th_4);
    const __th_6 = xaBeX64Emit([22n, 0n, 11n], __th_5);
    return xaBeX64Emit([5n, "b", lfail], __th_6);
  })();
  const st2 = (
    al_truthy(needXgetbv)
      ? (() => {
        const __th_1 = st1;
        const __th_2 = xaBeX64Emit([4n, 0n, 1n], __th_1);
        const __th_3 = xaBeX64Emit([103n], __th_2);
        const __th_4 = xaBeX64Emit([31n, 1n, 402653184n], __th_3);
        const __th_5 = xaBeX64Emit([10n, 1n, 402653184n], __th_4);
        const __th_6 = xaBeX64Emit([5n, "ne", lfail], __th_5);
        const __th_7 = xaBeX64Emit([27n, 1n, 1n], __th_6);
        const __th_8 = xaBeX64Emit([104n], __th_7);
        const __th_9 = xaBeX64Emit([31n, 0n, 6n], __th_8);
        const __th_10 = xaBeX64Emit([10n, 0n, 6n], __th_9);
        return xaBeX64Emit([5n, "ne", lfail], __th_10);
      })()
      : st1
  );
  const st3 = (() => {
    const __th_1 = st2;
    const __th_2 = xaBeX64Emit([4n, 0n, leaf], __th_1);
    const __th_3 = xaBeX64Emit([4n, 1n, subleaf], __th_2);
    const __th_4 = xaBeX64Emit([103n], __th_3);
    const __th_5 = xaBeX64Emit([4n, 11n, mask], __th_4);
    const __th_6 = xaBeX64Emit([28n, regId, 11n], __th_5);
    const __th_7 = xaBeX64Emit([5n, "e", lfail], __th_6);
    const __th_8 = xaBeX64Emit([4n, 11n, 1n], __th_7);
    const __th_9 = xaBeX64Emit([7n, ldone], __th_8);
    const __th_10 = xaBeX64Emit([0n, lfail], __th_9);
    const __th_11 = xaBeX64Emit([4n, 11n, 0n], __th_10);
    const __th_12 = xaBeX64Emit([0n, ldone], __th_11);
    return xaBeX64Emit([2n, 3n, 5n, tmp0], __th_12);
  })();
  return xaBeX64StoreGpr(d0Xloc, 11n, st3);
}

/**
 * Lower l.cpu.has for named x86-64 ISA features (sse2, sse4.2, popcnt, fma, avx2, bmi1/tzcnt, bmi2, lzcnt) by CPUID,
 * and `avx2-fma` (the vectorizer's 256-bit arm select) as one load of the cached startup flag `rt_has_avx2_fma` (AVX2 +
 * FMA + OS-enabled YMM state, see m4b_detect_cpu_features), which clobbers no register beyond the destination.
 */
export function xaBeX64EmitCpuHas(d0Xloc: unknown, args: unknown, fr: unknown, st: unknown): unknown {
  const a0 = (pairp(args) ? head(args) : null);
  const raw = (((!(a0 === null)) && stringp(xaAirVOpArg1(a0))) ? stringDowncase(xaAirVOpArg1(a0)) : "");
  const dg = xaBeX64OpGprId(d0Xloc);
  if ((al_equal(raw, "avx2-fma") || al_equal(raw, "f16c"))) {
    const label = (al_equal(raw, "f16c") ? "rt_has_f16c" : "rt_has_avx2_fma");
    if ((dg >= 0n)) {
      return xaBeX64Emit([16n, dg, label], st);
    } else {
      const __th_1 = st;
      const __th_2 = xaBeX64Emit([16n, 11n, label], __th_1);
      return xaBeX64StoreGpr(d0Xloc, 11n, __th_2);
    }
  } else if (al_equal(raw, "sse2")) {
    return xaBeX64EmitCpuidBit(1n, 0n, 2n, 67108864n, null, d0Xloc, fr, st);
  } else if (al_equal(raw, "sse4.2")) {
    return xaBeX64EmitCpuidBit(1n, 0n, 1n, 1048576n, null, d0Xloc, fr, st);
  } else if (al_equal(raw, "popcnt")) {
    return xaBeX64EmitCpuidBit(1n, 0n, 1n, 8388608n, null, d0Xloc, fr, st);
  } else if (al_equal(raw, "fma")) {
    return xaBeX64EmitCpuidBit(1n, 0n, 1n, 4096n, true, d0Xloc, fr, st);
  } else if (al_equal(raw, "avx2")) {
    return xaBeX64EmitCpuidBit(7n, 0n, 3n, 32n, true, d0Xloc, fr, st);
  } else if ((al_equal(raw, "bmi1") || al_equal(raw, "tzcnt"))) {
    return xaBeX64EmitCpuidBit(7n, 0n, 3n, 8n, null, d0Xloc, fr, st);
  } else if (al_equal(raw, "bmi2")) {
    return xaBeX64EmitCpuidBit(7n, 0n, 3n, 256n, null, d0Xloc, fr, st);
  } else if (al_equal(raw, "lzcnt")) {
    return xaBeX64EmitCpuidBit(2147483649n, 0n, 1n, 32n, null, d0Xloc, fr, st);
  } else {
    return xaBeX64StoreConstXloc(d0Xloc, [sym("imm-i"), 0n], null, null, st);
  }
}

/** Lower l.tc.load from a named thread-context `gs:` slot (direct displacement or indexed off `gs:[0]`). */
export function xaBeX64EmitTcLoad(dstXloc: unknown, args: unknown, d0Ty: unknown, locMap: unknown, vmap: unknown, fr: unknown, dataMap: unknown, st: unknown): unknown {
  const hasTy = (pairp(args) && al_eq(xaAirVOpTag(head(args)), sym("imm-type")));
  const rem = (al_truthy(hasTy) ? tail(args) : args);
  const sname = xaAirVTcSlotName(head(rem));
  const sinfo = xaAirTcSlotInfo(sname);
  const off = nth(0n, sinfo);
  const hasIdx = al_bool((xaListLen(rem) >= 2n));
  const opIdx = (al_truthy(hasIdx) ? nth(1n, rem) : null);
  const idxImm = (
    al_truthy(hasIdx)
      ? (
        al_eq(xaAirVOpTag(opIdx), sym("imm-i"))
          ? xaBeX64I32Fits((off + (8n * xaAirVOpArg1(opIdx))))
          : null
      )
      : null
  );
  const effOff = (al_truthy(idxImm) ? (off + (8n * xaAirVOpArg1(opIdx))) : off);
  if (((!al_truthy(hasIdx)) || al_truthy(idxImm))) {
    if (al_truthy(xaAirVFloatTypeP(d0Ty))) {
      const dx = xaBeX64OpXmmId(dstXloc);
      if ((dx >= 0n)) {
        const __th_1 = st;
        const __th_2 = xaBeX64Emit([70n, 11n, effOff], __th_1);
        return xaBeX64Emit([79n, dx, 11n], __th_2);
      } else {
        const __th_1 = st;
        const __th_2 = xaBeX64Emit([70n, 11n, effOff], __th_1);
        return xaBeX64StoreGpr(dstXloc, 11n, __th_2);
      }
    } else {
      const dg = xaBeX64OpGprId(dstXloc);
      if ((dg >= 0n)) {
        return xaBeX64Emit([70n, dg, effOff], st);
      } else {
        const __th_1 = st;
        const __th_2 = xaBeX64Emit([70n, 11n, effOff], __th_1);
        return xaBeX64StoreGpr(dstXloc, 11n, __th_2);
      }
    }
  } else {
    const dg = xaBeX64OpGprId(dstXloc);
    const areg = xaBeX64PickGprTemp(((dg >= 0n) ? [dg] : null));
    const t0 = xaBeX64PickGprTemp(((dg >= 0n) ? [dg, areg] : [areg]));
    const tmp0 = xaBeX64FrTmp0(fr);
    const tmp1 = xaBeX64FrTmp1(fr);
    const mty = (al_truthy(xaAirVFloatTypeP(d0Ty)) ? "f64" : "i64");
    const __th_1 = st;
    const __th_2 = xaBeX64Emit([3n, 5n, tmp0, areg], __th_1);
    const __th_3 = xaBeX64Emit([3n, 5n, tmp1, t0], __th_2);
    const __th_4 = xaBeX64LoadOpGpr(opIdx, areg, locMap, vmap, fr, null, dataMap, __th_3);
    const __th_5 = xaBeX64Emit([34n, areg, 3n], __th_4);
    const __th_6 = xaBeX64Emit([70n, t0, 0n], __th_5);
    const __th_7 = xaBeX64Emit([23n, areg, t0], __th_6);
    const __th_8 = xaBeX64Emit([2n, t0, 5n, tmp1], __th_7);
    const __th_9 = xaBeX64LoadFromMem(dstXloc, mty, areg, off, fr, __th_8);
    return xaBeX64Emit([2n, areg, 5n, tmp0], __th_9);
  }
}

/** Emit a direct store into thread-context slot `[gs:off]` from a GPR, XMM register, i32 immediate, or materialized operand. */
export function xaBeX64EmitTcStoreDirect(off: unknown, opV: unknown, locMap: unknown, vmap: unknown, fr: unknown, dataMap: unknown, st: unknown): unknown {
  const vVarP = al_eq(xaAirVOpTag(opV), sym("var"));
  const vxloc = (al_truthy(vVarP) ? xaBeX64VregLoc(xaAirVOpArg1(opV), locMap, vmap, fr) : null);
  const vg = (al_truthy(vVarP) ? xaBeX64OpGprId(vxloc) : -1n);
  const vx = (al_truthy(vVarP) ? xaBeX64OpXmmId(vxloc) : -1n);
  if ((vg >= 0n)) {
    return xaBeX64Emit([71n, off, vg], st);
  } else if ((vx >= 0n)) {
    const __th_1 = st;
    const __th_2 = xaBeX64Emit([80n, 11n, vx], __th_1);
    return xaBeX64Emit([71n, off, 11n], __th_2);
  } else {
    const imm32 = xaBeX64ConstI32IfOk(opV, null, dataMap);
    if ((!(imm32 === null))) {
      return xaBeX64Emit([150n, off, imm32], st);
    } else {
      const __th_1 = st;
      const __th_2 = xaBeX64LoadOpGpr(opV, 11n, locMap, vmap, fr, null, dataMap, __th_1);
      return xaBeX64Emit([71n, off, 11n], __th_2);
    }
  }
}

/** Lower l.tc.store into a named thread-context `gs:` slot (2-arg direct or 3-arg indexed). */
export function xaBeX64EmitTcStore(args: unknown, locMap: unknown, vmap: unknown, fr: unknown, dataMap: unknown, st: unknown): unknown {
  const hasTy = (pairp(args) && al_eq(xaAirVOpTag(head(args)), sym("imm-type")));
  const rem = (al_truthy(hasTy) ? tail(args) : args);
  const sname = xaAirVTcSlotName(head(rem));
  const sinfo = xaAirTcSlotInfo(sname);
  const off = nth(0n, sinfo);
  const nrem = xaListLen(rem);
  if ((nrem === 2n)) {
    return xaBeX64EmitTcStoreDirect(off, nth(1n, rem), locMap, vmap, fr, dataMap, st);
  } else {
    const opIdx = nth(1n, rem);
    const opV = nth(2n, rem);
    const idxImm = (
      al_eq(xaAirVOpTag(opIdx), sym("imm-i"))
        ? xaBeX64I32Fits((off + (8n * xaAirVOpArg1(opIdx))))
        : null
    );
    const vg = (
      al_eq(xaAirVOpTag(opV), sym("var"))
        ? xaBeX64OpGprId(xaBeX64VregLoc(xaAirVOpArg1(opV), locMap, vmap, fr))
        : -1n
    );
    const mty = (al_truthy(hasTy) ? al_str(xaAirVOpArg1(head(args))) : "i64");
    if (al_truthy(idxImm)) {
      return xaBeX64EmitTcStoreDirect((off + (8n * xaAirVOpArg1(opIdx))), opV, locMap, vmap, fr, dataMap, st);
    } else {
      const areg = xaBeX64PickGprTemp(((vg >= 0n) ? [vg] : null));
      const tmp0 = xaBeX64FrTmp0(fr);
      const __th_1 = st;
      const __th_2 = xaBeX64Emit([3n, 5n, tmp0, areg], __th_1);
      const __th_3 = xaBeX64LoadOpGpr(opIdx, areg, locMap, vmap, fr, null, dataMap, __th_2);
      const __th_4 = xaBeX64Emit([34n, areg, 3n], __th_3);
      const __th_5 = xaBeX64Emit([70n, 11n, 0n], __th_4);
      const __th_6 = xaBeX64Emit([23n, areg, 11n], __th_5);
      const __th_7 = xaBeX64StoreToMem(mty, areg, off, opV, null, locMap, vmap, fr, dataMap, __th_6);
      return xaBeX64Emit([2n, areg, 5n, tmp0], __th_7);
    }
  }
}

/** Return the lane bitmask (0xff, 0xffff, or 0xffffffff) for sub-64-bit atomic emulation. */
export function xaBeX64Sub64Mask(mty: unknown): unknown {
  if ((al_equal(mty, "b1") || al_equal(mty, "i8"))) {
    return 255n;
  } else if (al_equal(mty, "i16")) {
    return 65535n;
  } else {
    return 4294967295n;
  }
}

/** Atomic CAS retry loop for <64b widths (i8, i16, i32, f32) mapped onto aligned 64-bit qword */
export function xaBeX64EmitSub64Atomic(kind: unknown, mty: unknown, dsts: unknown, args: unknown, locMap: unknown, vmap: unknown, fr: unknown, dataMap: unknown, st: unknown): unknown {
  const opBase = nth(0n, args);
  const opOff = nth(1n, args);
  const isCas = al_equal(kind, "cas");
  const isXadd = al_equal(kind, "xadd");
  const isStore = al_equal(kind, "store");
  const opOld = (al_truthy(isCas) ? nth(2n, args) : null);
  const opVal = (al_truthy(isCas) ? nth(3n, args) : nth(2n, args));
  const mask = xaBeX64Sub64Mask(mty);
  const d0Xloc = (pairp(dsts) ? xaBeX64VregLoc(xaAirVDstName(nth(0n, dsts)), locMap, vmap, fr) : null);
  const d1Xloc = (
    (al_truthy(isCas) && (xaListLen(dsts) >= 2n))
      ? xaBeX64VregLoc(xaAirVDstName(nth(1n, dsts)), locMap, vmap, fr)
      : null
  );
  const d0g = ((d0Xloc === null) ? -1n : xaBeX64OpGprId(d0Xloc));
  const d1g = ((d1Xloc === null) ? -1n : xaBeX64OpGprId(d1Xloc));
  const saveRax = (al_bool((!(d0g === 0n))) && al_bool((!(d1g === 0n))));
  const t0 = xaBeX64PickGprTemp([0n, 1n]);
  const t1 = xaBeX64PickGprTemp([0n, 1n, t0]);
  const t2 = xaBeX64PickGprTemp([0n, 1n, t0, t1]);
  const tmp0 = xaBeX64FrTmp0(fr);
  const tmp1 = xaBeX64FrTmp1(fr);
  const tmp2 = xaBeX64FrTmp2(fr);
  const tmp3 = xaBeX64FrTmp3(fr);
  const lloopR = xaBeX64NewLbl(".Ls64lp_", st);
  const lloop = head(lloopR);
  const lfailR = xaBeX64NewLbl(".Ls64fl_", tail(lloopR));
  const lfail = head(lfailR);
  const ldoneR = xaBeX64NewLbl(".Ls64dn_", tail(lfailR));
  const ldone = head(ldoneR);
  const s0 = (() => {
    const __th_1 = tail(ldoneR);
    const __th_2 = xaBeX64Emit([18n, 1n], __th_1);
    const __th_3 = xaBeX64Emit([18n, t0], __th_2);
    const __th_4 = xaBeX64Emit([18n, t1], __th_3);
    return xaBeX64Emit([18n, t2], __th_4);
  })();
  const s0b = (al_truthy(saveRax) ? xaBeX64Emit([18n, 0n], s0) : s0);
  const s1 = (() => {
    const __th_1 = s0b;
    const __th_2 = xaBeX64LoadOpGpr(opVal, 11n, locMap, vmap, fr, null, dataMap, __th_1);
    return xaBeX64Emit([3n, 5n, tmp1, 11n], __th_2);
  })();
  const s1b = (
    al_truthy(isCas)
      ? (() => {
        const __th_1 = s1;
        const __th_2 = xaBeX64LoadOpGpr(opOld, 11n, locMap, vmap, fr, null, dataMap, __th_1);
        return xaBeX64Emit([3n, 5n, tmp3, 11n], __th_2);
      })()
      : s1
  );
  const s2 = (() => {
    const __th_1 = s1b;
    const __th_2 = xaBeX64EmitAddrAdd(11n, opBase, opOff, locMap, vmap, fr, dataMap, __th_1);
    const __th_3 = xaBeX64Emit([1n, 1n, 11n], __th_2);
    const __th_4 = xaBeX64Emit([31n, 1n, 7n], __th_3);
    const __th_5 = xaBeX64Emit([34n, 1n, 3n], __th_4);
    const __th_6 = xaBeX64Emit([1n, t0, 11n], __th_5);
    const __th_7 = xaBeX64Emit([31n, t0, -8n], __th_6);
    const __th_8 = xaBeX64Emit([4n, 11n, mask], __th_7);
    const __th_9 = xaBeX64Emit([57n, 11n], __th_8);
    const __th_10 = xaBeX64Emit([62n, 11n], __th_9);
    const __th_11 = xaBeX64Emit([3n, 5n, tmp0, 11n], __th_10);
    return xaBeX64Emit([2n, t1, 5n, tmp1], __th_11);
  })();
  const s2b = (al_equal(mty, "b1") ? (() => {
    const __th_1 = s2;
    const __th_2 = xaBeX64Emit([28n, t1, t1], __th_1);
    const __th_3 = xaBeX64Emit([140n, "ne", t1], __th_2);
    return xaBeX64Emit([141n, t1], __th_3);
  })() : (al_equal(mty, "i8") ? xaBeX64Emit([31n, t1, 255n], s2) : (al_equal(mty, "i16") ? xaBeX64Emit([31n, t1, 65535n], s2) : xaBeX64Emit([56n, t1, t1], s2))));
  const s3 = (
    al_truthy(isCas)
      ? (() => {
        const stO = xaBeX64Emit([2n, t2, 5n, tmp3], s2b);
        if (al_equal(mty, "b1")) {
          const __th_1 = stO;
          const __th_2 = xaBeX64Emit([28n, t2, t2], __th_1);
          const __th_3 = xaBeX64Emit([140n, "ne", t2], __th_2);
          return xaBeX64Emit([141n, t2], __th_3);
        } else if (al_equal(mty, "i8")) {
          return xaBeX64Emit([31n, t2, 255n], stO);
        } else if (al_equal(mty, "i16")) {
          return xaBeX64Emit([31n, t2, 65535n], stO);
        } else {
          return xaBeX64Emit([56n, t2, t2], stO);
        }
      })()
      : s2b
  );
  const s4 = (() => {
    const __th_1 = s3;
    const __th_2 = xaBeX64Emit([2n, 0n, t0, 0n], __th_1);
    const __th_3 = xaBeX64Emit([0n, lloop], __th_2);
    const __th_4 = xaBeX64Emit([3n, 5n, tmp1, 0n], __th_3);
    return xaBeX64Emit([58n, 0n], __th_4);
  })();
  const s4b = (al_equal(mty, "b1") ? (() => {
    const __th_1 = s4;
    const __th_2 = xaBeX64Emit([31n, 0n, 255n], __th_1);
    const __th_3 = xaBeX64Emit([28n, 0n, 0n], __th_2);
    const __th_4 = xaBeX64Emit([140n, "ne", 0n], __th_3);
    return xaBeX64Emit([141n, 0n], __th_4);
  })() : (al_equal(mty, "i8") ? xaBeX64Emit([31n, 0n, 255n], s4) : (al_equal(mty, "i16") ? xaBeX64Emit([31n, 0n, 65535n], s4) : xaBeX64Emit([56n, 0n, 0n], s4))));
  const s4c = xaBeX64Emit([3n, 5n, tmp2, 0n], s4b);
  const s5 = (al_truthy(isCas) ? (() => {
    const __th_1 = s4c;
    const __th_2 = xaBeX64Emit([22n, 0n, t2], __th_1);
    const __th_3 = xaBeX64Emit([5n, "ne", lfail], __th_2);
    return xaBeX64Emit([1n, 0n, t1], __th_3);
  })() : (al_truthy(isXadd) ? (() => {
    const __th_1 = s4c;
    return xaBeX64Emit([23n, 0n, t1], __th_1);
  })() : (() => {
    const __th_1 = s4c;
    return xaBeX64Emit([1n, 0n, t1], __th_1);
  })()));
  const s5b = (al_equal(mty, "b1") ? xaBeX64Emit([31n, 0n, 1n], s5) : (al_equal(mty, "i8") ? xaBeX64Emit([31n, 0n, 255n], s5) : (al_equal(mty, "i16") ? xaBeX64Emit([31n, 0n, 65535n], s5) : xaBeX64Emit([56n, 0n, 0n], s5))));
  const s6 = (() => {
    const __th_1 = s5b;
    const __th_2 = xaBeX64Emit([57n, 0n], __th_1);
    const __th_3 = xaBeX64Emit([2n, 11n, 5n, tmp1], __th_2);
    const __th_4 = xaBeX64Emit([18n, 0n], __th_3);
    const __th_5 = xaBeX64Emit([2n, 0n, 5n, tmp0], __th_4);
    const __th_6 = xaBeX64Emit([26n, 11n, 0n], __th_5);
    const __th_7 = xaBeX64Emit([19n, 0n], __th_6);
    const __th_8 = xaBeX64Emit([25n, 11n, 0n], __th_7);
    const __th_9 = xaBeX64Emit([2n, 0n, 5n, tmp1], __th_8);
    const __th_10 = xaBeX64Emit([74n, t0, 0n, 11n], __th_9);
    const __th_11 = xaBeX64Emit([5n, "ne", lloop], __th_10);
    const __th_12 = xaBeX64Emit([4n, 11n, 1n], __th_11);
    const __th_13 = xaBeX64Emit([3n, 5n, tmp3, 11n], __th_12);
    const __th_14 = xaBeX64Emit([7n, ldone], __th_13);
    const __th_15 = xaBeX64Emit([0n, lfail], __th_14);
    const __th_16 = xaBeX64Emit([4n, 11n, 0n], __th_15);
    const __th_17 = xaBeX64Emit([3n, 5n, tmp3, 11n], __th_16);
    return xaBeX64Emit([0n, ldone], __th_17);
  })();
  const s9 = (al_truthy(saveRax) ? xaBeX64Emit([19n, 0n], s6) : s6);
  const s10 = (() => {
    const __th_1 = s9;
    const __th_2 = xaBeX64Emit([19n, t2], __th_1);
    const __th_3 = xaBeX64Emit([19n, t1], __th_2);
    const __th_4 = xaBeX64Emit([19n, t0], __th_3);
    return xaBeX64Emit([19n, 1n], __th_4);
  })();
  const s11 = (
    (d0Xloc === null)
      ? s10
      : (() => {
        const __th_1 = s10;
        const __th_2 = xaBeX64Emit([2n, 11n, 5n, tmp2], __th_1);
        const __th_3 = xaBeX64WrapRegWidth(11n, mty, true, __th_2);
        return xaBeX64StoreGpr(d0Xloc, 11n, __th_3);
      })()
  );
  if ((!(d1Xloc === null))) {
    const __th_1 = s11;
    const __th_2 = xaBeX64Emit([2n, 11n, 5n, tmp3], __th_1);
    return xaBeX64StoreGpr(d1Xloc, 11n, __th_2);
  } else {
    return s11;
  }
}

/** SIMD type helper: (list ety lanes eb tot-bytes) */
export function xaBeX64VecInfo(vty: unknown): unknown {
  if ((pairp(vty) && al_eq(head(vty), sym("vec")))) {
    const ety = al_str(nth(1n, vty));
    const lanes = nth(2n, vty);
    const eb = xaAirScalarTypeBytes(ety);
    return [ety, lanes, eb, al_wrap((lanes * eb))];
  } else {
    return ["f64", 2n, 8n, 16n];
  }
}

/**
 * Lower 128-bit (or sub-128-bit 4B/8B) vector memory loads into an XMM register or SIMD spill slot (a folded
 * displacement, xa-be-x64-vsib-fold-fn, rides on the final load).
 */
export function xaBeX64EmitVLoad(d0Xloc: unknown, d0Ty: unknown, rem: unknown, locMap: unknown, vmap: unknown, fr: unknown, dataMap: unknown, st: unknown): unknown {
  const vi = xaBeX64VecInfo(d0Ty);
  const tb = nth(3n, vi);
  const dx = xaBeX64OpXmmId(d0Xloc);
  const tx = ((dx >= 0n) ? dx : xaBeX64PickXmmTemp(null));
  const areg = xaBeX64PickGprTemp(null);
  const tmp0 = xaBeX64FrTmp0(fr);
  const tmp1 = xaBeX64FrTmp1(fr);
  const d = xaBeX64VExtDisp(tail(tail(rem)));
  const s0 = ((dx < 0n) ? xaBeX64Emit([98n, 5n, tmp0, tx], st) : st);
  const s1 = (() => {
    const __th_1 = s0;
    const __th_2 = xaBeX64Emit([3n, 5n, tmp1, areg], __th_1);
    const __th_3 = xaBeX64EmitAddrAdd(areg, nth(0n, rem), nth(1n, rem), locMap, vmap, fr, dataMap, __th_2);
    const __th_4 = xaBeX64Emit(
      ((tb <= 4n) ? [114n, tx, areg, d] : ((tb <= 8n) ? [95n, tx, areg, d] : [97n, tx, areg, d])),
      __th_3
    );
    const __th_5 = xaBeX64Emit([2n, areg, 5n, tmp1], __th_4);
    return xaBeX64StoreXmm(d0Xloc, tx, fr, __th_5);
  })();
  if ((dx < 0n)) {
    return xaBeX64Emit([97n, tx, 5n, tmp0], s1);
  } else {
    return s1;
  }
}

/** Lower 128-bit (or sub-128-bit 4B/8B) vector memory stores from an XMM operand (with any folded displacement). */
export function xaBeX64EmitVStore(vty: unknown, rem: unknown, locMap: unknown, vmap: unknown, fr: unknown, dataMap: unknown, st: unknown): unknown {
  const vi = xaBeX64VecInfo(vty);
  const tb = nth(3n, vi);
  const tx = xaBeX64PickXmmTemp(null);
  const areg = xaBeX64PickGprTemp(null);
  const tmp0 = xaBeX64FrTmp0(fr);
  const tmp1 = xaBeX64FrTmp1(fr);
  const d = xaBeX64VExtDisp(tail(tail(tail(rem))));
  const __th_1 = st;
  const __th_2 = xaBeX64Emit([98n, 5n, tmp0, tx], __th_1);
  const __th_3 = xaBeX64Emit([3n, 5n, tmp1, areg], __th_2);
  const __th_4 = xaBeX64EmitAddrAdd(areg, nth(0n, rem), nth(1n, rem), locMap, vmap, fr, dataMap, __th_3);
  const __th_5 = xaBeX64LoadOpXmm(nth(2n, rem), tx, locMap, vmap, fr, dataMap, __th_4);
  const __th_6 = xaBeX64Emit(
    ((tb <= 4n) ? [115n, areg, d, tx] : ((tb <= 8n) ? [96n, areg, d, tx] : [98n, areg, d, tx])),
    __th_5
  );
  const __th_7 = xaBeX64Emit([2n, areg, 5n, tmp1], __th_6);
  return xaBeX64Emit([97n, tx, 5n, tmp0], __th_7);
}

/**
 * Precompute the 64-bit replicated lane pattern for a compile-time integer v.broadcast constant (i8/i16/i32/i64).
 * Returns a signed two's-complement i64 suitable for opcode 4 (mov-ri / movabs), or nil for non-integer lanes.
 */
export function xaBeX64ConstBcastRep64(ety: unknown, imm: unknown): unknown {
  if (al_equal(ety, "i8")) {
    const c = al_mod(imm, 256n);
    if ((c === 0n)) {
      return 0n;
    } else {
      return xaBeX64U64ToI64((c * 72340172838076673n));
    }
  } else if (al_equal(ety, "i16")) {
    const c = al_mod(imm, 65536n);
    if ((c === 0n)) {
      return 0n;
    } else {
      return xaBeX64U64ToI64((c * 281479271743489n));
    }
  } else if (al_equal(ety, "i32")) {
    const c = al_mod(imm, 4294967296n);
    if ((c === 0n)) {
      return 0n;
    } else {
      return xaBeX64U64ToI64((c * 4294967297n));
    }
  } else if (al_equal(ety, "i64")) {
    const c = al_mod(imm, 18446744073709551616n);
    if ((c === 0n)) {
      return 0n;
    } else {
      return xaBeX64U64ToI64(c);
    }
  } else {
    return null;
  }
}

/**
 * Emit a deduplicated 16-byte static data constant and load it into `tx` via single-instruction RIP-relative `movdqu`,
 * avoiding `lea r11`, `r11` clobber, 10-byte `movabsq`, GPR->XMM crossing, and `punpcklqdq`.
 */
// local
function xaBeX64EmitConstV16Load(rep64: unknown, tx: unknown, st: unknown): unknown {
  return xaBeX64EmitPoolV16Load(rep64, rep64, "xbx_vb16_", tx, st);
}

/** Lower v.broadcast by replicating a scalar across all 128-bit XMM lanes (movddup, shifts+punpcklqdq, or byte-splat multiply). */
export function xaBeX64EmitVBroadcast(d0Xloc: unknown, d0Ty: unknown, srcOp: unknown, locMap: unknown, vmap: unknown, fr: unknown, dataMap: unknown, st: unknown): unknown {
  const vi = xaBeX64VecInfo(d0Ty);
  const ety = nth(0n, vi);
  const dx = xaBeX64OpXmmId(d0Xloc);
  const tx = ((dx >= 0n) ? dx : xaBeX64PickXmmTemp(null));
  const tmp0 = xaBeX64FrTmp0(fr);
  const tmp1 = xaBeX64FrTmp1(fr);
  const constRep = (
    al_eq(xaAirVOpTag(srcOp), sym("imm-i"))
      ? xaBeX64ConstBcastRep64(ety, xaAirVOpArg1(srcOp))
      : null
  );
  const s0 = ((dx < 0n) ? xaBeX64Emit([98n, 5n, tmp0, tx], st) : st);
  const s1 = (al_equal(ety, "f64") ? (() => {
    const __th_1 = s0;
    const __th_2 = xaBeX64LoadOpXmm(srcOp, tx, locMap, vmap, fr, dataMap, __th_1);
    return xaBeX64Emit([101n, tx, tx], __th_2);
  })() : (al_equal(ety, "f32") ? (() => {
    const t0 = xaBeX64PickGprTemp(null);
    const __th_1 = s0;
    const __th_2 = xaBeX64Emit([3n, 5n, tmp1, t0], __th_1);
    const __th_3 = xaBeX64LoadOpXmmTyped(srcOp, "f32", tx, locMap, vmap, fr, dataMap, __th_2);
    const __th_4 = xaBeX64Emit([80n, 11n, tx], __th_3);
    const __th_5 = xaBeX64Emit([56n, 11n, 11n], __th_4);
    const __th_6 = xaBeX64Emit([1n, t0, 11n], __th_5);
    const __th_7 = xaBeX64Emit([34n, t0, 32n], __th_6);
    const __th_8 = xaBeX64Emit([25n, 11n, t0], __th_7);
    const __th_9 = xaBeX64Emit([79n, tx, 11n], __th_8);
    const __th_10 = xaBeX64Emit([85n, tx, tx], __th_9);
    return xaBeX64Emit([2n, t0, 5n, tmp1], __th_10);
  })() : ((!(constRep === null)) ? (
    (constRep === 0n)
      ? xaBeX64Emit([168n, tx, tx], s0)
      : xaBeX64EmitConstV16Load(constRep, tx, s0)
  ) : (al_equal(ety, "i64") ? (() => {
    const __th_1 = s0;
    const __th_2 = xaBeX64LoadOpGpr(srcOp, 11n, locMap, vmap, fr, null, dataMap, __th_1);
    const __th_3 = xaBeX64Emit([79n, tx, 11n], __th_2);
    return xaBeX64Emit([85n, tx, tx], __th_3);
  })() : (al_equal(ety, "i32") ? (() => {
    const t0 = xaBeX64PickGprTemp(null);
    const __th_1 = s0;
    const __th_2 = xaBeX64Emit([3n, 5n, tmp1, t0], __th_1);
    const __th_3 = xaBeX64LoadOpGpr(srcOp, 11n, locMap, vmap, fr, null, dataMap, __th_2);
    const __th_4 = xaBeX64Emit([56n, 11n, 11n], __th_3);
    const __th_5 = xaBeX64Emit([1n, t0, 11n], __th_4);
    const __th_6 = xaBeX64Emit([34n, t0, 32n], __th_5);
    const __th_7 = xaBeX64Emit([25n, 11n, t0], __th_6);
    const __th_8 = xaBeX64Emit([79n, tx, 11n], __th_7);
    const __th_9 = xaBeX64Emit([85n, tx, tx], __th_8);
    return xaBeX64Emit([2n, t0, 5n, tmp1], __th_9);
  })() : (() => {
    const t0 = xaBeX64PickGprTemp(null);
    const mask = (al_equal(ety, "i16") ? 65535n : 255n);
    const mulK = (al_equal(ety, "i16") ? 281479271743489n : 72340172838076673n);
    const __th_1 = s0;
    const __th_2 = xaBeX64Emit([3n, 5n, tmp1, t0], __th_1);
    const __th_3 = xaBeX64LoadOpGpr(srcOp, 11n, locMap, vmap, fr, null, dataMap, __th_2);
    const __th_4 = xaBeX64Emit([31n, 11n, mask], __th_3);
    const __th_5 = xaBeX64Emit([4n, t0, mulK], __th_4);
    const __th_6 = xaBeX64Emit([37n, 11n, t0], __th_5);
    const __th_7 = xaBeX64Emit([79n, tx, 11n], __th_6);
    const __th_8 = xaBeX64Emit([85n, tx, tx], __th_7);
    return xaBeX64Emit([2n, t0, 5n, tmp1], __th_8);
  })())))));
  const s2 = xaBeX64StoreXmm(d0Xloc, tx, fr, s1);
  if ((dx < 0n)) {
    return xaBeX64Emit([97n, tx, 5n, tmp0], s2);
  } else {
    return s2;
  }
}

/** Sign-extend rax (0) and r11 (11) to lane width `ety` and compute signed `rax > r11` as -1 / 0 in rax. */
// local
function xaBeX64SimdIntCmpgt(ety: unknown, st: unknown): unknown {
  const sh = (al_equal(ety, "i8") ? 56n : (al_equal(ety, "i16") ? 48n : (al_equal(ety, "i32") ? 32n : 0n)));
  const s0 = (
    (sh > 0n)
      ? (() => {
        const __th_1 = st;
        const __th_2 = xaBeX64Emit([34n, 0n, sh], __th_1);
        const __th_3 = xaBeX64Emit([36n, 0n, sh], __th_2);
        const __th_4 = xaBeX64Emit([34n, 11n, sh], __th_3);
        return xaBeX64Emit([36n, 11n, sh], __th_4);
      })()
      : st
  );
  const __th_1 = s0;
  const __th_2 = xaBeX64Emit([22n, 0n, 11n], __th_1);
  const __th_3 = xaBeX64Emit([4n, 0n, 0n], __th_2);
  const __th_4 = xaBeX64Emit([4n, 11n, -1n], __th_3);
  return xaBeX64Emit([76n, "g", 0n, 11n], __th_4);
}

/**
 * Emit scalar emulation for one SIMD lane (f32, f64 or integer i8/i16/i32/i64) operating in tmp0/tmp1/tmp2; an op
 * the lane type has no emulation for fails closed instead of falling into another op's sequence.
 */
export function xaBeX64SimdLaneStep(opstr: unknown, ety: unknown, off: unknown, tmp0: unknown, tmp1: unknown, tmp2: unknown, tx: unknown, t2: unknown, st: unknown): unknown {
  const dA = al_wrap((tmp0 + off));
  const dB = al_wrap((tmp1 + off));
  const dC = al_wrap((tmp2 + off));
  const fopc = xaBeX64SimdFltLaneOpc(opstr, ety);
  if ((!(fopc === null))) {
    return xaBeX64SimdFltLaneBinop(fopc, ety, dA, dB, tx, t2, st);
  } else if (al_equal(ety, "f64")) {
    throw new Error(("x64 SIMD: no f64 lane emulation for " + opstr));
  } else if (al_equal(ety, "f32")) {
    if (al_equal(opstr, "v.fma")) {
      const __th_1 = st;
      const __th_2 = xaBeX64Emit([114n, tx, 5n, dA], __th_1);
      const __th_3 = xaBeX64Emit([114n, t2, 5n, dB], __th_2);
      const __th_4 = xaBeX64Emit([116n, tx, tx], __th_3);
      const __th_5 = xaBeX64Emit([116n, t2, t2], __th_4);
      const __th_6 = xaBeX64Emit([88n, tx, t2], __th_5);
      const __th_7 = xaBeX64Emit([114n, t2, 5n, dC], __th_6);
      const __th_8 = xaBeX64Emit([116n, t2, t2], __th_7);
      const __th_9 = xaBeX64Emit([86n, tx, t2], __th_8);
      const __th_10 = xaBeX64Emit([117n, tx, tx], __th_9);
      return xaBeX64Emit([115n, 5n, dA, tx], __th_10);
    } else if ((al_equal(opstr, "v.cmpeq") || al_equal(opstr, "v.cmpgt"))) {
      const lfR = xaBeX64NewLbl(".Lvf32cf_", st);
      const lf = head(lfR);
      const ldnR = xaBeX64NewLbl(".Lvf32cd_", tail(lfR));
      const ldn = head(ldnR);
      const s0 = (() => {
        const __th_1 = tail(ldnR);
        const __th_2 = xaBeX64Emit([114n, tx, 5n, dA], __th_1);
        const __th_3 = xaBeX64Emit([114n, t2, 5n, dB], __th_2);
        const __th_4 = xaBeX64Emit([116n, tx, tx], __th_3);
        const __th_5 = xaBeX64Emit([116n, t2, t2], __th_4);
        return xaBeX64Emit([91n, tx, t2], __th_5);
      })();
      const s1 = (
        al_equal(opstr, "v.cmpgt")
          ? xaBeX64Emit([5n, "be", lf], s0)
          : (() => {
            const __th_1 = s0;
            const __th_2 = xaBeX64Emit([5n, "b", lf], __th_1);
            return xaBeX64Emit([5n, "ne", lf], __th_2);
          })()
      );
      const __th_1 = s1;
      const __th_2 = xaBeX64Emit([4n, 11n, -1n], __th_1);
      const __th_3 = xaBeX64Emit([7n, ldn], __th_2);
      const __th_4 = xaBeX64Emit([0n, lf], __th_3);
      const __th_5 = xaBeX64Emit([4n, 11n, 0n], __th_4);
      const __th_6 = xaBeX64Emit([0n, ldn], __th_5);
      return xaBeX64Emit([136n, 5n, dA, 11n], __th_6);
    } else {
      throw new Error(("x64 SIMD: no f32 lane emulation for " + opstr));
    }
  } else {
    const ldIns = (al_equal(ety, "i8") ? 38n : (al_equal(ety, "i32") ? 135n : 2n));
    const s1 = (
      al_equal(ety, "i16")
        ? (() => {
          const __th_1 = st;
          const __th_2 = xaBeX64Emit([38n, 0n, 5n, dA], __th_1);
          const __th_3 = xaBeX64Emit([38n, 11n, 5n, al_wrap((dA + 1n))], __th_2);
          const __th_4 = xaBeX64Emit([34n, 11n, 8n], __th_3);
          return xaBeX64Emit([25n, 0n, 11n], __th_4);
        })()
        : xaBeX64Emit([ldIns, 0n, 5n, dA], st)
    );
    const s2 = (
      al_equal(ety, "i16")
        ? (() => {
          const __th_1 = s1;
          const __th_2 = xaBeX64Emit([38n, 11n, 5n, dB], __th_1);
          const __th_3 = xaBeX64Emit([18n, 0n], __th_2);
          const __th_4 = xaBeX64Emit([38n, 0n, 5n, al_wrap((dB + 1n))], __th_3);
          const __th_5 = xaBeX64Emit([34n, 0n, 8n], __th_4);
          const __th_6 = xaBeX64Emit([25n, 11n, 0n], __th_5);
          return xaBeX64Emit([19n, 0n], __th_6);
        })()
        : xaBeX64Emit([ldIns, 11n, 5n, dB], s1)
    );
    const s3 = (al_equal(opstr, "v.add") ? xaBeX64Emit([23n, 0n, 11n], s2) : (al_equal(opstr, "v.sub") ? xaBeX64Emit([24n, 0n, 11n], s2) : (al_equal(opstr, "v.mul") ? xaBeX64Emit([37n, 0n, 11n], s2) : (al_equal(opstr, "v.fma") ? (() => {
      const s3a = xaBeX64Emit([37n, 0n, 11n], s2);
      if (al_equal(ety, "i16")) {
        const __th_1 = s3a;
        const __th_2 = xaBeX64Emit([38n, 11n, 5n, dC], __th_1);
        const __th_3 = xaBeX64Emit([23n, 0n, 11n], __th_2);
        const __th_4 = xaBeX64Emit([38n, 11n, 5n, al_wrap((dC + 1n))], __th_3);
        const __th_5 = xaBeX64Emit([34n, 11n, 8n], __th_4);
        return xaBeX64Emit([23n, 0n, 11n], __th_5);
      } else {
        const __th_1 = s3a;
        const __th_2 = xaBeX64Emit([ldIns, 11n, 5n, dC], __th_1);
        return xaBeX64Emit([23n, 0n, 11n], __th_2);
      }
    })() : (al_equal(opstr, "v.cmpgt") ? xaBeX64SimdIntCmpgt(ety, s2) : ((al_equal(opstr, "v.min") || al_equal(opstr, "v.max")) ? xaBeX64SimdIntMinmax(opstr, ety, s2) : (al_equal(opstr, "v.cmpeq") ? (() => {
      const __th_1 = s2;
      const __th_2 = xaBeX64Emit([22n, 0n, 11n], __th_1);
      const __th_3 = xaBeX64Emit([4n, 0n, 0n], __th_2);
      const __th_4 = xaBeX64Emit([4n, 11n, -1n], __th_3);
      return xaBeX64Emit([76n, "e", 0n, 11n], __th_4);
    })() : (() => { throw new Error(("x64 SIMD: no integer lane emulation for " + opstr)); })())))))));
    if (al_equal(ety, "i8")) {
      return xaBeX64Emit([39n, 5n, dA, 0n], s3);
    } else if (al_equal(ety, "i16")) {
      const __th_1 = s3;
      const __th_2 = xaBeX64Emit([39n, 5n, dA, 0n], __th_1);
      const __th_3 = xaBeX64Emit([35n, 0n, 8n], __th_2);
      return xaBeX64Emit([39n, 5n, al_wrap((dA + 1n)), 0n], __th_3);
    } else if (al_equal(ety, "i32")) {
      return xaBeX64Emit([136n, 5n, dA, 0n], s3);
    } else {
      return xaBeX64Emit([3n, 5n, dA, 0n], s3);
    }
  }
}

/** Unroll scalar lane-by-lane emulation for SIMD ops without a baseline SSE2 instruction (e.g. v.cmpeq f64, i32/f32 ops). */
export function xaBeX64SimdLaneLoop(opstr: unknown, ety: unknown, idx: unknown, lanes: unknown, eb: unknown, tmp0: unknown, tmp1: unknown, tmp2: unknown, tx: unknown, t2: unknown, st: unknown): unknown {
  if ((idx >= lanes)) {
    return st;
  } else {
    const off = al_wrap((idx * eb));
    const st1 = (
      (al_equal(ety, "f64") && (al_equal(opstr, "v.cmpeq") || al_equal(opstr, "v.cmpgt")))
        ? (() => {
          const lfR = xaBeX64NewLbl(".Lvf64cf_", st);
          const lf = head(lfR);
          const ldnR = xaBeX64NewLbl(".Lvf64cd_", tail(lfR));
          const ldn = head(ldnR);
          const s0 = (() => {
            const __th_1 = tail(ldnR);
            const __th_2 = xaBeX64Emit([95n, tx, 5n, al_wrap((tmp0 + off))], __th_1);
            const __th_3 = xaBeX64Emit([95n, t2, 5n, al_wrap((tmp1 + off))], __th_2);
            return xaBeX64Emit([91n, tx, t2], __th_3);
          })();
          const s1 = (
            al_equal(opstr, "v.cmpgt")
              ? xaBeX64Emit([5n, "be", lf], s0)
              : (() => {
                const __th_1 = s0;
                const __th_2 = xaBeX64Emit([5n, "b", lf], __th_1);
                return xaBeX64Emit([5n, "ne", lf], __th_2);
              })()
          );
          const __th_1 = s1;
          const __th_2 = xaBeX64Emit([4n, 11n, -1n], __th_1);
          const __th_3 = xaBeX64Emit([7n, ldn], __th_2);
          const __th_4 = xaBeX64Emit([0n, lf], __th_3);
          const __th_5 = xaBeX64Emit([4n, 11n, 0n], __th_4);
          const __th_6 = xaBeX64Emit([0n, ldn], __th_5);
          return xaBeX64Emit([3n, 5n, al_wrap((tmp0 + off)), 11n], __th_6);
        })()
        : xaBeX64SimdLaneStep(opstr, ety, off, tmp0, tmp1, tmp2, tx, t2, st)
    );
    return xaBeX64SimdLaneLoop(opstr, ety, al_wrap((idx + 1n)), lanes, eb, tmp0, tmp1, tmp2, tx, t2, st1);
  }
}

/** Spill vector inputs into tmp0..tmp2, run scalar lane-by-lane emulation, and reload the 128-bit result. */
export function xaBeX64EmitVLaneOp(opstr: unknown, d0Xloc: unknown, vty: unknown, opA: unknown, opB: unknown, opC: unknown, locMap: unknown, vmap: unknown, fr: unknown, dataMap: unknown, st: unknown): unknown {
  const vi = xaBeX64VecInfo(vty);
  const ety = nth(0n, vi);
  const lanes = nth(1n, vi);
  const eb = nth(2n, vi);
  const tmp0 = xaBeX64FrTmp0(fr);
  const tmp1 = xaBeX64FrTmp1(fr);
  const tmp2 = xaBeX64FrTmp2(fr);
  const bx = (
    ((!(opB === null)) && al_eq(xaAirVOpTag(opB), sym("var")))
      ? xaBeX64OpXmmId(xaBeX64VregLoc(xaAirVOpArg1(opB), locMap, vmap, fr))
      : -1n
  );
  const cx = (
    ((!(opC === null)) && al_eq(xaAirVOpTag(opC), sym("var")))
      ? xaBeX64OpXmmId(xaBeX64VregLoc(xaAirVOpArg1(opC), locMap, vmap, fr))
      : -1n
  );
  const tx = xaBeX64PickXmmTemp([bx, cx]);
  const t2 = xaBeX64PickXmmTemp([tx, bx, cx]);
  const isFl = (al_equal(ety, "f64") || al_equal(ety, "f32"));
  const s0 = (() => {
    const __th_1 = st;
    const __th_2 = xaBeX64Emit([12n, 4n, 32n], __th_1);
    const __th_3 = xaBeX64Emit([98n, 4n, 0n, tx], __th_2);
    return xaBeX64Emit([98n, 4n, 16n, t2], __th_3);
  })();
  const s1 = (al_truthy(isFl) ? s0 : xaBeX64Emit([18n, 0n], s0));
  const s2 = (() => {
    const __th_1 = s1;
    const __th_2 = xaBeX64LoadOpXmm(opA, tx, locMap, vmap, fr, dataMap, __th_1);
    const __th_3 = xaBeX64Emit([98n, 5n, tmp0, tx], __th_2);
    const __th_4 = xaBeX64LoadOpXmm(opB, tx, locMap, vmap, fr, dataMap, __th_3);
    return xaBeX64Emit([98n, 5n, tmp1, tx], __th_4);
  })();
  const s3 = (
    (opC === null)
      ? s2
      : (() => {
        const __th_1 = s2;
        const __th_2 = xaBeX64LoadOpXmm(opC, tx, locMap, vmap, fr, dataMap, __th_1);
        return xaBeX64Emit([98n, 5n, tmp2, tx], __th_2);
      })()
  );
  const s4 = xaBeX64SimdLaneLoop(opstr, ety, 0n, lanes, eb, tmp0, tmp1, tmp2, tx, t2, s3);
  const s5 = (al_truthy(isFl) ? s4 : xaBeX64Emit([19n, 0n], s4));
  const s6 = (() => {
    const __th_1 = s5;
    const __th_2 = xaBeX64Emit([97n, t2, 4n, 16n], __th_1);
    const __th_3 = xaBeX64Emit([97n, tx, 4n, 0n], __th_2);
    return xaBeX64Emit([11n, 4n, 32n], __th_3);
  })();
  const dx = xaBeX64OpXmmId(d0Xloc);
  if ((dx >= 0n)) {
    return xaBeX64Emit([97n, dx, 5n, tmp0], s6);
  } else {
    return xaBeX64MovXloc(d0Xloc, cons(sym("mem-simd"), tmp0), fr, s6);
  }
}

/** Lower v.add, v.sub, v.mul, v.min, v.max, v.cmpeq, v.cmpgt using native SSE2 when available, else lane emulation. */
export function xaBeX64EmitVBinop(opstr: unknown, d0Xloc: unknown, args: unknown, valtbl: unknown, locMap: unknown, vmap: unknown, fr: unknown, dataMap: unknown, st: unknown): unknown {
  const opA = nth(0n, args);
  const opB = nth(1n, args);
  const vty = xaAirVOpType(opA, valtbl);
  const vi = xaBeX64VecInfo(vty);
  const ety = nth(0n, vi);
  const tb = nth(3n, vi);
  const opc = ((tb === 16n) ? xaBeX64VBinopOpc16(opstr, ety) : null);
  if ((!(opc === null))) {
    return xaBeX64EmitXmmBinopEx(opc, d0Xloc, opA, opB, locMap, vmap, fr, dataMap, st, (al_truthy(xaBeX64VFloatP(ety)) ? ety : "i64"), null, true);
  } else {
    return xaBeX64EmitVLaneOp(opstr, d0Xloc, vty, opA, opB, null, locMap, vmap, fr, dataMap, st);
  }
}

/** Find an allocated XMM operand, or report that it needs materialization. */
export function xaBeX64OpXmmReg(op: unknown, locMap: unknown, vmap: unknown, fr: unknown): unknown {
  if (al_eq(xaAirVOpTag(op), sym("var"))) {
    return xaBeX64OpXmmId(xaBeX64VregLoc(xaAirVOpArg1(op), locMap, vmap, fr));
  } else {
    return -1n;
  }
}

/** Preserve borrowed XMM/YMM temporaries around VEX ops, using 8-byte movsd when the function has no SIMD. */
// local
function xaBeX64FpxSave(xs: unknown, off: unknown, save: unknown, fr: unknown, st: unknown): unknown {
  if ((xs === null)) {
    return st;
  } else {
    const simd = xaBeX64FrHasSimd(fr);
    const step = (al_truthy(simd) ? 32n : 16n);
    const ins = (al_truthy(simd) ? (al_truthy(save) ? [128n, 4n, off, head(xs)] : [127n, head(xs), 4n, off]) : (al_truthy(save) ? [96n, 4n, off, head(xs)] : [95n, head(xs), 4n, off]));
    return xaBeX64FpxSave(tail(xs), al_wrap((off + step)), save, fr, xaBeX64Emit(ins, st));
  }
}

/** F16C widens the low four half lanes; a legacy shuffle selects lanes 4..7 without modifying the input. */
// local
function xaBeX64F16Widen(vecP: unknown, dst: unknown, a: unknown, hi: unknown, lm: unknown, vm: unknown, fr: unknown, dm: unknown, st: unknown): unknown {
  const dx = xaBeX64OpXmmId(dst);
  const r = ((dx >= 0n) ? dx : xaBeX64PickXmmTemp(null));
  const saved = (((dx < 0n) && (!(al_truthy(xaBeX64XmmFreeP(fr, r))))) ? [r] : null);
  const nb = (al_truthy(xaBeX64FrHasSimd(fr)) ? 32n : 16n);
  const s = (
    al_truthy(saved)
      ? (() => {
        const __th_1 = st;
        const __th_2 = xaBeX64Emit([12n, 4n, nb], __th_1);
        return xaBeX64FpxSave(saved, 0n, true, fr, __th_2);
      })()
      : st
  );
  const v = (
    al_truthy(vecP)
      ? xaBeX64LoadOpXmm(a, r, lm, vm, fr, dm, s)
      : (() => {
        const __th_1 = s;
        const __th_2 = xaBeX64LoadOpGpr(a, 11n, lm, vm, fr, null, dm, __th_1);
        const __th_3 = xaBeX64Emit([31n, 11n, 65535n], __th_2);
        return xaBeX64Emit([79n, r, 11n], __th_3);
      })()
  );
  const o = (() => {
    const __th_1 = (al_truthy(hi) ? xaBeX64Emit([155n, r, r, 238n], v) : v);
    const __th_2 = xaBeX64Emit([225n, r, r], __th_1);
    return xaBeX64StoreXmm(dst, r, fr, __th_2);
  })();
  if (al_truthy(saved)) {
    const __th_1 = o;
    const __th_2 = xaBeX64FpxSave(saved, 0n, null, fr, __th_1);
    return xaBeX64Emit([11n, 4n, nb], __th_2);
  } else {
    return o;
  }
}

/** Narrow one lane and canonicalize every half NaN in the integer domain, ignoring the converted NaN's sign/payload. */
// local
function xaBeX64F16NarrowS(dst: unknown, x: unknown, lm: unknown, vm: unknown, fr: unknown, dm: unknown, st: unknown): unknown {
  const r = xaBeX64PickXmmTemp(null);
  const saved = (al_truthy(xaBeX64XmmFreeP(fr, r)) ? null : [r]);
  const nb = (al_truthy(xaBeX64FrHasSimd(fr)) ? 32n : 16n);
  const nan = xaBeX64NewLbl(".Lf16nan_", st);
  const done = xaBeX64NewLbl(".Lf16ok_", tail(nan));
  const s0 = (
    al_truthy(saved)
      ? (() => {
        const __th_1 = tail(done);
        const __th_2 = xaBeX64Emit([12n, 4n, nb], __th_1);
        return xaBeX64FpxSave(saved, 0n, true, fr, __th_2);
      })()
      : tail(done)
  );
  const s1 = (() => {
    const __th_1 = s0;
    const __th_2 = xaBeX64LoadOpXmmTyped(x, "f32", r, lm, vm, fr, dm, __th_1);
    const __th_3 = xaBeX64Emit([80n, 11n, r], __th_2);
    const __th_4 = xaBeX64Emit([56n, 11n, 11n], __th_3);
    const __th_5 = xaBeX64Emit([79n, r, 11n], __th_4);
    const __th_6 = xaBeX64Emit([226n, r, r, 0n], __th_5);
    const __th_7 = xaBeX64Emit([80n, 11n, r], __th_6);
    const __th_8 = xaBeX64Emit([31n, 11n, 65535n], __th_7);
    const __th_9 = xaBeX64Emit([10n, 11n, 64512n], __th_8);
    const __th_10 = xaBeX64Emit([5n, "a", head(nan)], __th_9);
    const __th_11 = xaBeX64Emit([10n, 11n, 32768n], __th_10);
    const __th_12 = xaBeX64Emit([5n, "ae", head(done)], __th_11);
    const __th_13 = xaBeX64Emit([10n, 11n, 31744n], __th_12);
    const __th_14 = xaBeX64Emit([5n, "be", head(done)], __th_13);
    const __th_15 = xaBeX64Emit([0n, head(nan)], __th_14);
    const __th_16 = xaBeX64Emit([4n, 11n, 32256n], __th_15);
    const __th_17 = xaBeX64Emit([0n, head(done)], __th_16);
    return xaBeX64StoreGpr(dst, 11n, __th_17);
  })();
  if (al_truthy(saved)) {
    const __th_1 = s1;
    const __th_2 = xaBeX64FpxSave(saved, 0n, null, fr, __th_1);
    return xaBeX64Emit([11n, 4n, nb], __th_2);
  } else {
    return s1;
  }
}

/** Convert the two halves with RNE and blend in the positive canonical NaN using packed unordered masks. */
// local
function xaBeX64F16NarrowV(dst: unknown, lo: unknown, hi: unknown, lm: unknown, vm: unknown, fr: unknown, dm: unknown, st: unknown): unknown {
  const avoid = [xaBeX64OpXmmId(dst), xaBeX64VOpXid(lo, lm, vm, fr), xaBeX64VOpXid(hi, lm, vm, fr)];
  const a = xaBeX64SdotTemp(avoid);
  const b = xaBeX64SdotTemp(cons(a, avoid));
  const m = xaBeX64SdotTemp(cons(b, cons(a, avoid)));
  const n = xaBeX64SdotTemp(cons(m, cons(b, cons(a, avoid))));
  const xs = [a, b, m, n];
  const __th_1 = st;
  const __th_2 = xaBeX64Emit([12n, 4n, 128n], __th_1);
  const __th_3 = xaBeX64FpxSave(xs, 0n, true, fr, __th_2);
  const __th_4 = xaBeX64LoadOpXmm(lo, m, lm, vm, fr, dm, __th_3);
  const __th_5 = xaBeX64LoadOpXmm(hi, n, lm, vm, fr, dm, __th_4);
  const __th_6 = xaBeX64Emit([226n, a, m, 0n], __th_5);
  const __th_7 = xaBeX64Emit([226n, b, n, 0n], __th_6);
  const __th_8 = xaBeX64Emit([85n, a, b], __th_7);
  const __th_9 = xaBeX64Emit([223n, m, m, 3n], __th_8);
  const __th_10 = xaBeX64Emit([223n, n, n, 3n], __th_9);
  const __th_11 = xaBeX64Emit([222n, m, n], __th_10);
  const __th_12 = xaBeX64Emit([4n, 11n, 9079395389357981184n], __th_11);
  const __th_13 = xaBeX64Emit([79n, b, 11n], __th_12);
  const __th_14 = xaBeX64Emit([85n, b, b], __th_13);
  const __th_15 = xaBeX64Emit([195n, b, m], __th_14);
  const __th_16 = xaBeX64Emit([224n, m, a], __th_15);
  const __th_17 = xaBeX64Emit([83n, m, b], __th_16);
  const __th_18 = xaBeX64StoreXmm(dst, m, fr, __th_17);
  const __th_19 = xaBeX64FpxSave(xs, 0n, null, fr, __th_18);
  return xaBeX64Emit([11n, 4n, 128n], __th_19);
}

/** Select only the hot, feature-marked FP16 forms; the other arm has already become an ordinary runtime call. */
// local
function xaBeX64EmitF16(ins: unknown, dst: unknown, lm: unknown, vm: unknown, fr: unknown, dm: unknown, st: unknown): unknown {
  const op = xaAirInstOp(ins);
  const args = xaAirInstArgs(ins);
  xaBeX64FpxRequire(ins, "f16c");
  if (al_equal(op, "l.f16.widen")) {
    return xaBeX64F16Widen(null, dst, head(args), null, lm, vm, fr, dm, st);
  } else if (al_equal(op, "l.f16.narrow")) {
    return xaBeX64F16NarrowS(dst, head(args), lm, vm, fr, dm, st);
  } else if (al_equal(op, "v.f16.widen")) {
    return xaBeX64F16Widen(true, dst, head(args), al_equal(nth(1n, args), [sym("imm-i"), 1n]), lm, vm, fr, dm, st);
  } else {
    return xaBeX64F16NarrowV(dst, head(args), nth(1n, args), lm, vm, fr, dm, st);
  }
}

/** Use a negated-product FMA for scalar subtraction so input NaN signs are not changed before propagation. */
export function xaBeX64EmitHwFmaEx(packedP: unknown, subP: unknown, ety: unknown, dst: unknown, opA: unknown, opB: unknown, opC: unknown, locMap: unknown, vmap: unknown, fr: unknown, dataMap: unknown, st: unknown): unknown {
  const dx = xaBeX64OpXmmId(dst);
  const ax = xaBeX64OpXmmReg(opA, locMap, vmap, fr);
  const bx = xaBeX64OpXmmReg(opB, locMap, vmap, fr);
  const cx = xaBeX64OpXmmReg(opC, locMap, vmap, fr);
  const rd = ((dx >= 0n) ? dx : xaBeX64PickXmmTemp([ax, bx, cx]));
  const forbid = [rd, ax, bx, cx];
  const saveA = (al_bool((ax < 0n)) || (al_bool((ax === rd)) && al_bool((!(cx === rd)))));
  const ra = (al_truthy(saveA) ? xaBeX64PickXmmTemp(forbid) : ax);
  const sameAb = (al_truthy(saveA) ? al_equal(opA, opB) : null);
  const saveB = (
    al_bool((!al_truthy(sameAb))) &&
    (al_bool((bx < 0n)) || (al_bool((bx === rd)) && al_bool((!(cx === rd)))))
  );
  const rb = (al_truthy(sameAb) ? ra : (al_truthy(saveB) ? xaBeX64PickXmmTemp(cons(ra, forbid)) : bx));
  const saved = xaAppendFast(
    (((dx < 0n) && (!(al_truthy(xaBeX64XmmFreeP(fr, rd))))) ? [rd] : null),
    xaAppendFast(
      ((al_truthy(saveA) && (!(al_truthy(xaBeX64XmmFreeP(fr, ra))))) ? [ra] : null),
      ((al_truthy(saveB) && (!(al_truthy(xaBeX64XmmFreeP(fr, rb))))) ? [rb] : null)
    )
  );
  const nb = al_wrap((xaListLen(saved) * (al_truthy(xaBeX64FrHasSimd(fr)) ? 32n : 16n)));
  const s0 = (
    al_truthy(saved)
      ? (() => {
        const __th_1 = st;
        const __th_2 = xaBeX64Emit([12n, 4n, nb], __th_1);
        return xaBeX64FpxSave(saved, 0n, true, fr, __th_2);
      })()
      : st
  );
  const s1 = (al_truthy(saveA) ? xaBeX64LoadOpXmmTyped(opA, ety, ra, locMap, vmap, fr, dataMap, s0) : s0);
  const s2 = (al_truthy(saveB) ? xaBeX64LoadOpXmmTyped(opB, ety, rb, locMap, vmap, fr, dataMap, s1) : s1);
  const opc = (al_truthy(packedP) ? (al_equal(ety, "f32") ? 125n : 110n) : (al_truthy(subP) ? (al_equal(ety, "f32") ? 216n : 215n) : (al_equal(ety, "f32") ? 162n : 161n)));
  const s3 = (() => {
    const __th_1 = s2;
    const __th_2 = xaBeX64LoadOpXmmTyped(opC, ety, rd, locMap, vmap, fr, dataMap, __th_1);
    return xaBeX64Emit((al_truthy(packedP) ? [opc, rd, ra, rb, 0n] : [opc, rd, ra, rb]), __th_2);
  })();
  const s4 = xaBeX64StoreXmm(dst, rd, fr, s3);
  if (al_truthy(saved)) {
    const __th_1 = s4;
    const __th_2 = xaBeX64FpxSave(saved, 0n, null, fr, __th_1);
    return xaBeX64Emit([11n, 4n, nb], __th_2);
  } else {
    return s4;
  }
}

/** Select the feature-marked 128-bit FP FMA or the unchanged integer lane emulation. */
export function xaBeX64EmitVFma(ins: unknown, d0Xloc: unknown, args: unknown, valtbl: unknown, locMap: unknown, vmap: unknown, fr: unknown, dataMap: unknown, st: unknown): unknown {
  const opA = nth(0n, args);
  const opB = nth(1n, args);
  const opC = nth(2n, args);
  const vty = xaAirVOpType(opA, valtbl);
  const vi = xaBeX64VecInfo(vty);
  const ety = nth(0n, vi);
  const lanes = nth(1n, vi);
  if (((al_equal(ety, "f64") && (lanes === 2n)) || (al_equal(ety, "f32") && (lanes === 4n)))) {
    xaBeX64FpxRequire(ins, "fma3");
    return xaBeX64EmitHwFmaEx(true, null, ety, d0Xloc, opA, opB, opC, locMap, vmap, fr, dataMap, st);
  } else if (al_truthy(xaAirVFloatTypeP(ety))) {
    throw new Error("x64 FP v.fma has no legal native lowering");
  } else {
    return xaBeX64EmitVLaneOp("v.fma", d0Xloc, vty, opA, opB, opC, locMap, vmap, fr, dataMap, st);
  }
}

/** Extract the high-byte sign bit of each multi-byte lane from a pmovmskb result into consecutive low bits. */
export function xaBeX64PackMovemaskLoop(idx: unknown, lanes: unknown, eb: unknown, rd: unknown, tmp0: unknown, st: unknown): unknown {
  if ((idx >= lanes)) {
    return st;
  } else {
    const st1 = (() => {
      const __th_1 = st;
      const __th_2 = xaBeX64Emit([2n, 11n, 5n, tmp0], __th_1);
      const __th_3 = xaBeX64Emit([35n, 11n, al_wrap((al_wrap((idx * eb)) + al_wrap((eb - 1n))))], __th_2);
      return xaBeX64Emit([31n, 11n, 1n], __th_3);
    })();
    return xaBeX64PackMovemaskLoop(al_wrap((idx + 1n)), lanes, eb, rd, tmp0, (
      (idx === 0n)
        ? xaBeX64Emit([25n, rd, 11n], st1)
        : (() => {
          const __th_1 = st1;
          const __th_2 = xaBeX64Emit([34n, 11n, idx], __th_1);
          return xaBeX64Emit([25n, rd, 11n], __th_2);
        })()
    ));
  }
}

/** Lower v.movemask via SSE2 `pmovmskb`, masking for sub-16-byte vectors or packing wider-lane sign bits. */
export function xaBeX64EmitVMovemask(d0Xloc: unknown, srcOp: unknown, valtbl: unknown, locMap: unknown, vmap: unknown, fr: unknown, dataMap: unknown, st: unknown): unknown {
  const vty = xaAirVOpType(srcOp, valtbl);
  const vi = xaBeX64VecInfo(vty);
  const lanes = nth(1n, vi);
  const eb = nth(2n, vi);
  const dg = xaBeX64OpGprId(d0Xloc);
  const t0 = ((dg >= 0n) ? dg : xaBeX64PickGprTemp(null));
  const tx = xaBeX64PickXmmTemp(null);
  const tmp0 = xaBeX64FrTmp0(fr);
  const tmp1 = xaBeX64FrTmp1(fr);
  const s0 = ((dg < 0n) ? xaBeX64Emit([3n, 5n, tmp1, t0], st) : st);
  const s1 = (() => {
    const __th_1 = s0;
    const __th_2 = xaBeX64Emit([98n, 5n, tmp0, tx], __th_1);
    const __th_3 = xaBeX64LoadOpXmm(srcOp, tx, locMap, vmap, fr, dataMap, __th_2);
    const __th_4 = xaBeX64Emit([84n, t0, tx], __th_3);
    return xaBeX64Emit([97n, tx, 5n, tmp0], __th_4);
  })();
  const s2 = (
    (eb === 1n)
      ? (() => {
        const lmask = al_wrap((al_wrap((1n << (lanes & 63n))) - 1n));
        if ((lanes < 16n)) {
          return xaBeX64Emit([31n, t0, lmask], s1);
        } else {
          return s1;
        }
      })()
      : (() => {
        const __th_1 = s1;
        const __th_2 = xaBeX64Emit([3n, 5n, tmp0, t0], __th_1);
        const __th_3 = xaBeX64Emit([4n, t0, 0n], __th_2);
        return xaBeX64PackMovemaskLoop(0n, lanes, eb, t0, tmp0, __th_3);
      })()
  );
  const s3 = xaBeX64StoreGpr(d0Xloc, t0, s2);
  if ((dg < 0n)) {
    return xaBeX64Emit([2n, t0, 5n, tmp1], s3);
  } else {
    return s3;
  }
}

/** Emit one horizontal floating-point reduction step (add, mul, or NaN-propagating min/max) on XMM accumulators. */
export function xaBeX64SimdRedFloatStep(rop: unknown, ety: unknown, dX: unknown, tx: unknown, t2: unknown, st: unknown): unknown {
  const s0 = (
    al_equal(ety, "f32")
      ? (() => {
        const __th_1 = st;
        const __th_2 = xaBeX64Emit([114n, t2, 5n, dX], __th_1);
        return xaBeX64Emit([116n, t2, t2], __th_2);
      })()
      : xaBeX64Emit([95n, t2, 5n, dX], st)
  );
  if (al_equal(rop, "mul")) {
    return xaBeX64Emit([88n, tx, t2], s0);
  } else if ((al_equal(rop, "min") || al_equal(rop, "max"))) {
    const lskR = xaBeX64NewLbl(".Lvrfs_", s0);
    const lsk = head(lskR);
    const lcpR = xaBeX64NewLbl(".Lvrfc_", tail(lskR));
    const lcp = head(lcpR);
    const cc = (al_equal(rop, "min") ? "ae" : "be");
    const __th_1 = tail(lcpR);
    const __th_2 = xaBeX64Emit([91n, tx, tx], __th_1);
    const __th_3 = xaBeX64Emit([5n, "b", lsk], __th_2);
    const __th_4 = xaBeX64Emit([91n, t2, t2], __th_3);
    const __th_5 = xaBeX64Emit([5n, "b", lcp], __th_4);
    const __th_6 = xaBeX64Emit([91n, t2, tx], __th_5);
    const __th_7 = xaBeX64Emit([5n, cc, lsk], __th_6);
    const __th_8 = xaBeX64Emit([0n, lcp], __th_7);
    const __th_9 = xaBeX64Emit([94n, tx, t2], __th_8);
    return xaBeX64Emit([0n, lsk], __th_9);
  } else {
    return xaBeX64Emit([86n, tx, t2], s0);
  }
}

/** Unroll horizontal floating-point vector reduction across lanes 1..N-1. */
export function xaBeX64SimdRedFloatLoop(rop: unknown, ety: unknown, idx: unknown, lanes: unknown, eb: unknown, tmp0: unknown, tx: unknown, t2: unknown, st: unknown): unknown {
  if ((idx >= lanes)) {
    return st;
  } else {
    return xaBeX64SimdRedFloatLoop(rop, ety, al_wrap((idx + 1n)), lanes, eb, tmp0, tx, t2, xaBeX64SimdRedFloatStep(rop, ety, al_wrap((tmp0 + al_wrap((idx * eb)))), tx, t2, st));
  }
}

/** Unroll horizontal integer vector reduction (add/mul/and/or/xor/signed min/max) across lanes 1..N-1. */
export function xaBeX64SimdRedIntLoop(rop: unknown, ety: unknown, idx: unknown, lanes: unknown, eb: unknown, tmp0: unknown, rAcc: unknown, st: unknown): unknown {
  if ((idx >= lanes)) {
    return st;
  } else {
    const dX = al_wrap((tmp0 + al_wrap((idx * eb))));
    const s1 = (al_equal(ety, "i8") ? xaBeX64Emit([38n, 11n, 5n, dX], st) : (al_equal(ety, "i16") ? (() => {
      const __th_1 = st;
      const __th_2 = xaBeX64Emit([38n, 11n, 5n, dX], __th_1);
      const __th_3 = xaBeX64Emit([18n, rAcc], __th_2);
      const __th_4 = xaBeX64Emit([38n, rAcc, 5n, al_wrap((dX + 1n))], __th_3);
      const __th_5 = xaBeX64Emit([34n, rAcc, 8n], __th_4);
      const __th_6 = xaBeX64Emit([25n, 11n, rAcc], __th_5);
      return xaBeX64Emit([19n, rAcc], __th_6);
    })() : (al_equal(ety, "i32") ? xaBeX64Emit([135n, 11n, 5n, dX], st) : xaBeX64Emit([2n, 11n, 5n, dX], st))));
    const sh = (al_equal(ety, "i8") ? 56n : (al_equal(ety, "i16") ? 48n : (al_equal(ety, "i32") ? 32n : 0n)));
    const s2 = (
      ((al_equal(rop, "min") || al_equal(rop, "max")) && (sh > 0n))
        ? (() => {
          const __th_1 = s1;
          const __th_2 = xaBeX64Emit([34n, 11n, sh], __th_1);
          return xaBeX64Emit([36n, 11n, sh], __th_2);
        })()
        : s1
    );
    const s3 = (al_equal(rop, "mul") ? xaBeX64Emit([37n, rAcc, 11n], s2) : (al_equal(rop, "and") ? xaBeX64Emit([26n, rAcc, 11n], s2) : (al_equal(rop, "or") ? xaBeX64Emit([25n, rAcc, 11n], s2) : (al_equal(rop, "xor") ? xaBeX64Emit([27n, rAcc, 11n], s2) : (al_equal(rop, "min") ? (() => {
      const __th_1 = s2;
      const __th_2 = xaBeX64Emit([22n, 11n, rAcc], __th_1);
      return xaBeX64Emit([76n, "l", rAcc, 11n], __th_2);
    })() : (al_equal(rop, "max") ? (() => {
      const __th_1 = s2;
      const __th_2 = xaBeX64Emit([22n, 11n, rAcc], __th_1);
      return xaBeX64Emit([76n, "g", rAcc, 11n], __th_2);
    })() : xaBeX64Emit([23n, rAcc, 11n], s2)))))));
    return xaBeX64SimdRedIntLoop(rop, ety, al_wrap((idx + 1n)), lanes, eb, tmp0, rAcc, s3);
  }
}

/** Lower v.reduce by spilling the vector to tmp0 and folding all lanes into a scalar GPR or XMM result. */
export function xaBeX64EmitVReduce(d0Xloc: unknown, args: unknown, valtbl: unknown, locMap: unknown, vmap: unknown, fr: unknown, dataMap: unknown, st: unknown): unknown {
  const a0 = head(args);
  const hasRop = (pairp(args) && al_eq(xaAirVOpTag(a0), sym("imm-sym")));
  const rop = (al_truthy(hasRop) ? stringDowncase(xaAirVOpArg1(a0)) : "add");
  const rem = (al_truthy(hasRop) ? tail(args) : args);
  const hasTy = (pairp(rem) && al_eq(xaAirVOpTag(head(rem)), sym("imm-type")));
  const srcOp = (al_truthy(hasTy) ? nth(1n, rem) : head(rem));
  const vty = xaAirVOpType(srcOp, valtbl);
  const vi = xaBeX64VecInfo(vty);
  const ety = nth(0n, vi);
  const lanes = nth(1n, vi);
  const eb = nth(2n, vi);
  const isFl = (al_equal(ety, "f64") || al_equal(ety, "f32"));
  const tmp0 = xaBeX64FrTmp0(fr);
  const tmp1 = xaBeX64FrTmp1(fr);
  const tx = ((xaBeX64OpXmmId(d0Xloc) >= 0n) ? xaBeX64OpXmmId(d0Xloc) : xaBeX64PickXmmTemp(null));
  if (al_truthy(isFl)) {
    const dx = xaBeX64OpXmmId(d0Xloc);
    const t2 = xaBeX64PickXmmTemp([tx]);
    const s0 = ((dx < 0n) ? xaBeX64Emit([98n, 5n, tmp1, tx], st) : st);
    const s1 = (() => {
      const __th_1 = s0;
      const __th_2 = xaBeX64Emit([12n, 4n, 16n], __th_1);
      const __th_3 = xaBeX64Emit([98n, 4n, 0n, t2], __th_2);
      const __th_4 = xaBeX64LoadOpXmm(srcOp, tx, locMap, vmap, fr, dataMap, __th_3);
      return xaBeX64Emit([98n, 5n, tmp0, tx], __th_4);
    })();
    const s2 = (
      al_equal(ety, "f32")
        ? (() => {
          const __th_1 = s1;
          return xaBeX64Emit([116n, tx, tx], __th_1);
        })()
        : s1
    );
    const s3 = xaBeX64SimdRedFloatLoop(rop, ety, 1n, lanes, eb, tmp0, tx, t2, s2);
    const s4 = (al_equal(ety, "f32") ? xaBeX64Emit([117n, tx, tx], s3) : s3);
    const s5 = (() => {
      const __th_1 = s4;
      const __th_2 = xaBeX64Emit([97n, t2, 4n, 0n], __th_1);
      const __th_3 = xaBeX64Emit([11n, 4n, 16n], __th_2);
      return xaBeX64StoreXmm(d0Xloc, tx, fr, __th_3);
    })();
    if ((dx < 0n)) {
      return xaBeX64Emit([97n, tx, 5n, tmp1], s5);
    } else {
      return s5;
    }
  } else {
    const dg = xaBeX64OpGprId(d0Xloc);
    const rd = ((dg >= 0n) ? dg : xaBeX64PickGprTemp(null));
    const s0 = ((dg < 0n) ? xaBeX64Emit([3n, 5n, tmp1, rd], st) : st);
    const s1 = (() => {
      const __th_1 = s0;
      const __th_2 = xaBeX64Emit([12n, 4n, 16n], __th_1);
      const __th_3 = xaBeX64Emit([98n, 4n, 0n, tx], __th_2);
      const __th_4 = xaBeX64LoadOpXmm(srcOp, tx, locMap, vmap, fr, dataMap, __th_3);
      const __th_5 = xaBeX64Emit([98n, 5n, tmp0, tx], __th_4);
      const __th_6 = xaBeX64Emit([97n, tx, 4n, 0n], __th_5);
      return xaBeX64Emit([11n, 4n, 16n], __th_6);
    })();
    const s2 = (al_equal(ety, "i8") ? xaBeX64Emit([38n, rd, 5n, tmp0], s1) : (al_equal(ety, "i16") ? (() => {
      const __th_1 = s1;
      const __th_2 = xaBeX64Emit([38n, rd, 5n, tmp0], __th_1);
      const __th_3 = xaBeX64Emit([38n, 11n, 5n, al_wrap((tmp0 + 1n))], __th_2);
      const __th_4 = xaBeX64Emit([34n, 11n, 8n], __th_3);
      return xaBeX64Emit([25n, rd, 11n], __th_4);
    })() : (al_equal(ety, "i32") ? xaBeX64Emit([135n, rd, 5n, tmp0], s1) : xaBeX64Emit([2n, rd, 5n, tmp0], s1))));
    const sh = (al_equal(ety, "i8") ? 56n : (al_equal(ety, "i16") ? 48n : (al_equal(ety, "i32") ? 32n : 0n)));
    const s2b = (
      ((al_equal(rop, "min") || al_equal(rop, "max")) && (sh > 0n))
        ? (() => {
          const __th_1 = s2;
          const __th_2 = xaBeX64Emit([34n, rd, sh], __th_1);
          return xaBeX64Emit([36n, rd, sh], __th_2);
        })()
        : s2
    );
    const s3 = xaBeX64SimdRedIntLoop(rop, ety, 1n, lanes, eb, tmp0, rd, s2b);
    const s4 = xaBeX64WrapRegWidth(rd, ety, true, s3);
    const s5 = xaBeX64StoreGpr(d0Xloc, rd, s4);
    if ((dg < 0n)) {
      return xaBeX64Emit([2n, rd, 5n, tmp1], s5);
    } else {
      return s5;
    }
  }
}

/** Test whether an AIR opcode name is one of the 10 integer comparison ops (l.eq..l.uge). */
export function xaBeX64CmpOpP(opstr: unknown): unknown {
  const n = al_len(opstr);
  if (((n < 4n) || (n > 5n) || (!(al_at(opstr, 0n) === 108n)))) {
    return null;
  } else {
    switch (al_at(opstr, 2n)) {
      case 101n:
      {
        return al_equal(opstr, "l.eq");
      }
      case 110n:
      {
        return al_equal(opstr, "l.ne");
      }
      case 108n:
      {
        return (al_equal(opstr, "l.lt") || al_equal(opstr, "l.le"));
      }
      case 103n:
      {
        return (al_equal(opstr, "l.gt") || al_equal(opstr, "l.ge"));
      }
      case 117n:
      {
        return (
          al_equal(opstr, "l.ult") ||
          (al_equal(opstr, "l.ule") || (al_equal(opstr, "l.ugt") || al_equal(opstr, "l.uge")))
        );
      }
      default:
      {
        return null;
      }
    }
  }
}

/** Map an AIR integer comparison opcode to its x86-64 condition code string (e, ne, l, le, g, ge, b, be, a, ae). */
export function xaBeX64CmpOpCc(opstr: unknown): unknown {
  if (al_equal(opstr, "l.eq")) {
    return "e";
  } else if (al_equal(opstr, "l.ne")) {
    return "ne";
  } else if (al_equal(opstr, "l.lt")) {
    return "l";
  } else if (al_equal(opstr, "l.le")) {
    return "le";
  } else if (al_equal(opstr, "l.gt")) {
    return "g";
  } else if (al_equal(opstr, "l.ge")) {
    return "ge";
  } else if (al_equal(opstr, "l.ult")) {
    return "b";
  } else if (al_equal(opstr, "l.ule")) {
    return "be";
  } else if (al_equal(opstr, "l.ugt")) {
    return "a";
  } else {
    return "ae";
  }
}

/** Return an operand's allocated GPR id if it is a GPR-resident vreg, or -1. */
export function xaBeX64SelOpGpr(op: unknown, locMap: unknown, vmap: unknown, fr: unknown): unknown {
  if (al_eq(xaAirVOpTag(op), sym("var"))) {
    return xaBeX64OpGprId(xaBeX64VregLoc(xaAirVOpArg1(op), locMap, vmap, fr));
  } else {
    return -1n;
  }
}

/** Check whether a select arm can feed branchless cmovcc (either a constant or a GPR-resident vreg). */
export function xaBeX64SelArmOkP(op: unknown, locMap: unknown, vmap: unknown, fr: unknown): unknown {
  return (
    al_bool((!(al_eq(xaAirVOpTag(op), sym("var"))))) ||
    al_bool((xaBeX64SelOpGpr(op, locMap, vmap, fr) >= 0n))
  );
}

/** Check whether materializing a constant operand leaves RFLAGS untouched (avoiding `add` on string tags). */
export function xaBeX64ConstFlagsSafeP(op: unknown): unknown {
  const tag = xaAirVOpTag(op);
  return (
    al_eq(tag, sym("imm-nil")) ||
    (
      al_eq(tag, sym("imm-t")) ||
      (
        al_eq(tag, sym("imm-i")) ||
        (
          al_eq(tag, sym("imm-sym")) ||
          (al_eq(tag, sym("imm-str")) && al_bool((al_len(xaAirVOpArg1(op)) === 0n)))
        )
      )
    )
  );
}

/** Load a select arm (already in a GPR or constant) into a target GPR for branchless cmov setup. */
export function xaBeX64EmitSelLoadGpr(op: unknown, reg: unknown, gprId: unknown, dataMap: unknown, st: unknown): unknown {
  if ((gprId >= 0n)) {
    if ((reg === gprId)) {
      return st;
    } else {
      return xaBeX64Emit([1n, reg, gprId], st);
    }
  } else {
    return xaBeX64LoadConstReg(op, reg, null, dataMap, st);
  }
}

/** Emit the minimal branchless `cmovcc` sequence given RFLAGS set from the select condition and aliasing info. */
export function xaBeX64EmitSelCmov(dg: unknown, opT: unknown, tg: unknown, opF: unknown, fg: unknown, dataMap: unknown, st: unknown): unknown {
  if (((dg === tg) && (dg === fg))) {
    return st;
  } else if ((dg === tg)) {
    const st1 = ((fg >= 0n) ? st : xaBeX64LoadConstReg(opF, 11n, null, dataMap, st));
    return xaBeX64Emit([76n, "e", dg, ((fg >= 0n) ? fg : 11n)], st1);
  } else if ((dg === fg)) {
    const st1 = ((tg >= 0n) ? st : xaBeX64LoadConstReg(opT, 11n, null, dataMap, st));
    return xaBeX64Emit([76n, "ne", dg, ((tg >= 0n) ? tg : 11n)], st1);
  } else {
    const st1 = xaBeX64EmitSelLoadGpr(opF, dg, fg, dataMap, st);
    const st2 = ((tg >= 0n) ? st1 : xaBeX64LoadConstReg(opT, 11n, null, dataMap, st1));
    return xaBeX64Emit([76n, "ne", dg, ((tg >= 0n) ? tg : 11n)], st2);
  }
}

/** Fallback lowering for l.select using a conditional branch when operands are spilled, XMM, or flag-clobbering. */
export function xaBeX64EmitSelBranch(d0Xloc: unknown, opC: unknown, opT: unknown, opF: unknown, locMap: unknown, vmap: unknown, fr: unknown, dataMap: unknown, st: unknown): unknown {
  const lfR = xaBeX64NewLbl(".Lself_", st);
  const lf = head(lfR);
  const ldnR = xaBeX64NewLbl(".Lseldn_", tail(lfR));
  const ldn = head(ldnR);
  const __th_1 = tail(ldnR);
  const __th_2 = xaBeX64LoadOpGpr(opC, 11n, locMap, vmap, fr, null, dataMap, __th_1);
  const __th_3 = xaBeX64Emit([28n, 11n, 11n], __th_2);
  const __th_4 = xaBeX64Emit([5n, "e", lf], __th_3);
  const __th_5 = xaBeX64MoveOpToXloc(d0Xloc, opT, locMap, vmap, fr, null, dataMap, __th_4);
  const __th_6 = xaBeX64Emit([7n, ldn], __th_5);
  const __th_7 = xaBeX64Emit([0n, lf], __th_6);
  const __th_8 = xaBeX64MoveOpToXloc(d0Xloc, opF, locMap, vmap, fr, null, dataMap, __th_7);
  return xaBeX64Emit([0n, ldn], __th_8);
}

/** Lower l.select: use branchless `test` + `cmovcc` when safe (handling dst==cond/true/false aliases), else branch. */
export function xaBeX64EmitSelect(d0Xloc: unknown, opC: unknown, opT: unknown, opF: unknown, locMap: unknown, vmap: unknown, fr: unknown, dataMap: unknown, st: unknown): unknown {
  const dg = xaBeX64OpGprId(d0Xloc);
  if ((!((dg >= 0n) &&
    al_truthy(xaBeX64SelArmOkP(opT, locMap, vmap, fr)) &&
    al_truthy(xaBeX64SelArmOkP(opF, locMap, vmap, fr))))) {
    return xaBeX64EmitSelBranch(d0Xloc, opC, opT, opF, locMap, vmap, fr, dataMap, st);
  } else {
    const tg = xaBeX64SelOpGpr(opT, locMap, vmap, fr);
    const fg = xaBeX64SelOpGpr(opF, locMap, vmap, fr);
    const cg = xaBeX64SelOpGpr(opC, locMap, vmap, fr);
    const safeT = ((tg >= 0n) ? true : xaBeX64ConstFlagsSafeP(opT));
    const safeF = ((fg >= 0n) ? true : xaBeX64ConstFlagsSafeP(opF));
    if ((al_truthy(safeT) && al_truthy(safeF))) {
      const st1 = (
        (cg >= 0n)
          ? xaBeX64Emit([28n, cg, cg], st)
          : (() => {
            const __th_1 = st;
            const __th_2 = xaBeX64LoadOpGpr(opC, 11n, locMap, vmap, fr, null, dataMap, __th_1);
            return xaBeX64Emit([28n, 11n, 11n], __th_2);
          })()
      );
      return xaBeX64EmitSelCmov(dg, opT, tg, opF, fg, dataMap, st1);
    } else if (((cg >= 0n) && (!(cg === dg)))) {
      if (((dg === tg) && (dg === fg))) {
        return st;
      } else if ((dg === tg)) {
        const st1 = ((fg >= 0n) ? st : xaBeX64LoadConstReg(opF, 11n, null, dataMap, st));
        const __th_1 = st1;
        const __th_2 = xaBeX64Emit([28n, cg, cg], __th_1);
        return xaBeX64Emit([76n, "e", dg, ((fg >= 0n) ? fg : 11n)], __th_2);
      } else if ((dg === fg)) {
        const st1 = ((tg >= 0n) ? st : xaBeX64LoadConstReg(opT, 11n, null, dataMap, st));
        const __th_1 = st1;
        const __th_2 = xaBeX64Emit([28n, cg, cg], __th_1);
        return xaBeX64Emit([76n, "ne", dg, ((tg >= 0n) ? tg : 11n)], __th_2);
      } else {
        const st1 = xaBeX64EmitSelLoadGpr(opF, dg, fg, dataMap, st);
        const st2 = ((tg >= 0n) ? st1 : xaBeX64LoadConstReg(opT, 11n, null, dataMap, st1));
        const __th_1 = st2;
        const __th_2 = xaBeX64Emit([28n, cg, cg], __th_1);
        return xaBeX64Emit([76n, "ne", dg, ((tg >= 0n) ? tg : 11n)], __th_2);
      }
    } else {
      return xaBeX64EmitSelBranch(d0Xloc, opC, opT, opF, locMap, vmap, fr, dataMap, st);
    }
  }
}

/** Emit unrolled 8-byte load/store pairs (rsi -> rdi via r11) for small constant-length l.memcpy. */
export function xaBeX64EmitMemcpyImmQwords(off: unknown, rem: unknown, st: unknown): unknown {
  if ((rem < 8n)) {
    return cons(off, st);
  } else {
    return xaBeX64EmitMemcpyImmQwords(al_wrap((off + 8n)), al_wrap((rem - 8n)), (() => {
      const __th_1 = st;
      const __th_2 = xaBeX64Emit([2n, 11n, 6n, off], __th_1);
      return xaBeX64Emit([3n, 7n, off, 11n], __th_2);
    })());
  }
}

/** Emit unrolled 1-byte load/store pairs for trailing bytes (<4) of a constant-length l.memcpy. */
export function xaBeX64EmitMemcpyImmBytes(off: unknown, rem: unknown, st: unknown): unknown {
  if ((rem <= 0n)) {
    return st;
  } else {
    return xaBeX64EmitMemcpyImmBytes(al_wrap((off + 1n)), al_wrap((rem - 1n)), (() => {
      const __th_1 = st;
      const __th_2 = xaBeX64Emit([38n, 11n, 6n, off], __th_1);
      return xaBeX64Emit([39n, 7n, off, 11n], __th_2);
    })());
  }
}

/**
 * Emit a load-all-before-store copy for constant l.memcpy <= 32B (using only rdi/rsi/rdx/rcx/r11 already
 * clobbered by l.memcpy for overlap consistency), and unrolled 8B/4B/1B chunks for 33..64B.
 */
export function xaBeX64EmitMemcpyImm(off: unknown, rem: unknown, st: unknown): unknown {
  if ((rem <= 0n)) {
    return st;
  } else if ((rem === 1n)) {
    const __th_1 = st;
    const __th_2 = xaBeX64Emit([38n, 11n, 6n, off], __th_1);
    return xaBeX64Emit([39n, 7n, off, 11n], __th_2);
  } else if ((rem <= 3n)) {
    const s1 = (() => {
      const __th_1 = st;
      const __th_2 = xaBeX64Emit([38n, 11n, 6n, off], __th_1);
      return xaBeX64Emit([38n, 1n, 6n, al_wrap((off + 1n))], __th_2);
    })();
    if ((rem === 2n)) {
      const __th_1 = s1;
      const __th_2 = xaBeX64Emit([39n, 7n, off, 11n], __th_1);
      return xaBeX64Emit([39n, 7n, al_wrap((off + 1n)), 1n], __th_2);
    } else {
      const __th_1 = s1;
      const __th_2 = xaBeX64Emit([38n, 2n, 6n, al_wrap((off + 2n))], __th_1);
      const __th_3 = xaBeX64Emit([39n, 7n, off, 11n], __th_2);
      const __th_4 = xaBeX64Emit([39n, 7n, al_wrap((off + 1n)), 1n], __th_3);
      return xaBeX64Emit([39n, 7n, al_wrap((off + 2n)), 2n], __th_4);
    }
  } else if ((rem === 4n)) {
    const __th_1 = st;
    const __th_2 = xaBeX64Emit([135n, 11n, 6n, off], __th_1);
    return xaBeX64Emit([136n, 7n, off, 11n], __th_2);
  } else if ((rem <= 7n)) {
    const t4 = al_wrap((off + al_wrap((rem - 4n))));
    const __th_1 = st;
    const __th_2 = xaBeX64Emit([135n, 11n, 6n, off], __th_1);
    const __th_3 = xaBeX64Emit([135n, 1n, 6n, t4], __th_2);
    const __th_4 = xaBeX64Emit([136n, 7n, off, 11n], __th_3);
    return xaBeX64Emit([136n, 7n, t4, 1n], __th_4);
  } else if ((rem === 8n)) {
    const __th_1 = st;
    const __th_2 = xaBeX64Emit([2n, 11n, 6n, off], __th_1);
    return xaBeX64Emit([3n, 7n, off, 11n], __th_2);
  } else if ((rem <= 16n)) {
    const t8 = al_wrap((off + al_wrap((rem - 8n))));
    const __th_1 = st;
    const __th_2 = xaBeX64Emit([2n, 11n, 6n, off], __th_1);
    const __th_3 = xaBeX64Emit([2n, 1n, 6n, t8], __th_2);
    const __th_4 = xaBeX64Emit([3n, 7n, off, 11n], __th_3);
    return xaBeX64Emit([3n, 7n, t8, 1n], __th_4);
  } else if ((rem <= 24n)) {
    const t8 = al_wrap((off + al_wrap((rem - 8n))));
    const __th_1 = st;
    const __th_2 = xaBeX64Emit([2n, 11n, 6n, off], __th_1);
    const __th_3 = xaBeX64Emit([2n, 1n, 6n, al_wrap((off + 8n))], __th_2);
    const __th_4 = xaBeX64Emit([2n, 2n, 6n, t8], __th_3);
    const __th_5 = xaBeX64Emit([3n, 7n, off, 11n], __th_4);
    const __th_6 = xaBeX64Emit([3n, 7n, al_wrap((off + 8n)), 1n], __th_5);
    return xaBeX64Emit([3n, 7n, t8, 2n], __th_6);
  } else if ((rem <= 32n)) {
    const t8 = al_wrap((off + al_wrap((rem - 8n))));
    const __th_1 = st;
    const __th_2 = xaBeX64Emit([2n, 11n, 6n, off], __th_1);
    const __th_3 = xaBeX64Emit([2n, 1n, 6n, al_wrap((off + 8n))], __th_2);
    const __th_4 = xaBeX64Emit([2n, 2n, 6n, al_wrap((off + 16n))], __th_3);
    const __th_5 = xaBeX64Emit([2n, 6n, 6n, t8], __th_4);
    const __th_6 = xaBeX64Emit([3n, 7n, off, 11n], __th_5);
    const __th_7 = xaBeX64Emit([3n, 7n, al_wrap((off + 8n)), 1n], __th_6);
    const __th_8 = xaBeX64Emit([3n, 7n, al_wrap((off + 16n)), 2n], __th_7);
    return xaBeX64Emit([3n, 7n, t8, 6n], __th_8);
  } else {
    const qr = xaBeX64EmitMemcpyImmQwords(off, rem, st);
    const off1 = head(qr);
    const st1 = tail(qr);
    const rem1 = (rem & 7n);
    const has4 = al_bool((rem1 >= 4n));
    const st2 = (
      al_truthy(has4)
        ? (() => {
          const __th_1 = st1;
          const __th_2 = xaBeX64Emit([135n, 11n, 6n, off1], __th_1);
          return xaBeX64Emit([136n, 7n, off1, 11n], __th_2);
        })()
        : st1
    );
    return xaBeX64EmitMemcpyImmBytes((al_truthy(has4) ? al_wrap((off1 + 4n)) : off1), (al_truthy(has4) ? al_wrap((rem1 - 4n)) : rem1), st2);
  }
}

/** XMM register id of a vector var operand, or -1 (a spilled vreg or a constant). */
export function xaBeX64VOpXid(op: unknown, locMap: unknown, vmap: unknown, fr: unknown): unknown {
  if ((pairp(op) && al_eq(xaAirVOpTag(op), sym("var")))) {
    return xaBeX64OpXmmId(xaBeX64VregLoc(xaAirVOpArg1(op), locMap, vmap, fr));
  } else {
    return -1n;
  }
}

/** Byte width of an AIR vector type, or 0 for a non-vector type. */
export function xaBeX64VBytes(vty: unknown): unknown {
  if ((pairp(vty) && al_eq(head(vty), sym("vec")))) {
    return nth(3n, xaBeX64VecInfo(vty));
  } else {
    return 0n;
  }
}

/**
 * Opcode of a register-resident vector binop: 3-operand VEX for 32-byte vectors (AVX/AVX2; the bitwise `v.or` /
 * integer-lane `v.xor` are vpor / vpxor for every lane width) and 2-address SSE2/SSE for 16-byte vectors; nil for a
 * lane type without a native form (the lane-emulation lowering handles it).
 */
export function xaBeX64VBinopOpc(opstr: unknown, ety: unknown, tb: unknown): unknown {
  if ((tb === 32n)) {
    if (al_equal(opstr, "v.add")) {
      if (al_equal(ety, "f64")) {
        return 108n;
      } else if (al_equal(ety, "f32")) {
        return 123n;
      } else if (al_equal(ety, "i32")) {
        return 129n;
      } else if (al_equal(ety, "i64")) {
        return 172n;
      } else {
        return null;
      }
    } else if (al_equal(opstr, "v.sub")) {
      if (al_equal(ety, "f64")) {
        return 212n;
      } else {
        return null;
      }
    } else if (al_equal(opstr, "v.mul")) {
      if (al_equal(ety, "f64")) {
        return 109n;
      } else if (al_equal(ety, "f32")) {
        return 124n;
      } else if (al_equal(ety, "i32")) {
        return 130n;
      } else {
        return null;
      }
    } else if (al_equal(opstr, "v.div")) {
      if (al_equal(ety, "f64")) {
        return 213n;
      } else {
        return null;
      }
    } else if (al_equal(opstr, "v.cmpeq")) {
      if (al_equal(ety, "i8")) {
        return 131n;
      } else if (al_equal(ety, "f64")) {
        return sym("vcmpeqpd");
      } else {
        return null;
      }
    } else if (al_equal(opstr, "v.cmpgt")) {
      if (al_equal(ety, "i8")) {
        return sym("vpcmpgtb");
      } else if (al_equal(ety, "i32")) {
        return sym("vpcmpgtd");
      } else if (al_equal(ety, "f64")) {
        return sym("vcmpgtpd");
      } else {
        return null;
      }
    } else if (al_equal(opstr, "v.or")) {
      return 174n;
    } else if (al_equal(opstr, "v.xor")) {
      if (al_truthy(xaBeX64VFloatP(ety))) {
        return null;
      } else {
        return 113n;
      }
    } else {
      return null;
    }
  } else if ((tb === 16n)) {
    return xaBeX64VBinopOpc16(opstr, ety);
  } else {
    return null;
  }
}

/**
 * Register-resident vector binop: 32-byte forms are 3-operand VEX; 16-byte forms are 2-address SSE, computing
 * `a op b` in place when dst = a, after a register copy when dst is distinct, and commuted for integer lanes or the
 * bitwise `v.or` when dst = b (float arithmetic keeps the `a op b` operand order, so NaN-payload selection matches
 * the scalar path).
 */
export function xaBeX64VFastBinop(opstr: unknown, args: unknown, d0Xloc: unknown, d0Ty: unknown, valtbl: unknown, locMap: unknown, vmap: unknown, fr: unknown, st: unknown): unknown {
  const opA = nth(0n, args);
  const opB = nth(1n, args);
  const vty = xaAirVOpType(opA, valtbl);
  const vi = xaBeX64VecInfo(vty);
  const ety = nth(0n, vi);
  const tb = xaBeX64VBytes(vty);
  const opc = xaBeX64VBinopOpc(opstr, ety, tb);
  const dx = xaBeX64OpXmmId(d0Xloc);
  const ax = xaBeX64VOpXid(opA, locMap, vmap, fr);
  const bx = xaBeX64VOpXid(opB, locMap, vmap, fr);
  if (((dx < 0n) || (ax < 0n) || (bx < 0n))) {
    return null;
  } else if (((tb === 16n) && al_equal(ety, "i32") && al_equal(opstr, "v.mul"))) {
    return xaBeX64VFastI32Mul(dx, ax, bx, fr, st);
  } else if (((tb === 16n) && al_equal(ety, "i32") && (al_equal(opstr, "v.min") || al_equal(opstr, "v.max")))) {
    return xaBeX64VFastI32Minmax(al_equal(opstr, "v.min"), dx, ax, bx, fr, st);
  } else if ((opc === null)) {
    return null;
  } else if ((tb === 32n)) {
    if (al_eq(opc, sym("vpcmpgtb"))) {
      return xaBeX64Emit([46n, xaBeX64VpcmpgtbQ64(dx, ax, bx)], st);
    } else if (al_eq(opc, sym("vpcmpgtd"))) {
      return xaBeX64Emit([46n, xaBeX64VpcmpgtdQ64(dx, ax, bx)], st);
    } else if (al_eq(opc, sym("vcmpeqpd"))) {
      return xaBeX64Emit([46n, xaBeX64VcmppdQ64(dx, ax, bx, 0n)], st);
    } else if (al_eq(opc, sym("vcmpgtpd"))) {
      return xaBeX64Emit([46n, xaBeX64VcmppdQ64(dx, bx, ax, 1n)], st);
    } else {
      return xaBeX64Emit([opc, dx, ax, bx], st);
    }
  } else if ((dx === ax)) {
    return xaBeX64Emit([opc, dx, bx], st);
  } else if ((!(dx === bx))) {
    const __th_1 = st;
    const __th_2 = xaBeX64Emit([152n, dx, ax], __th_1);
    return xaBeX64Emit([opc, dx, bx], __th_2);
  } else if ((al_equal(opstr, "v.cmpgt") ||
    al_equal(opstr, "v.sub") ||
    al_equal(opstr, "v.min") ||
    al_equal(opstr, "v.max") ||
    (al_truthy(xaBeX64VFloatP(ety)) &&
      (!(al_equal(opstr, "v.or") || al_equal(opstr, "v.and") || al_equal(opstr, "v.xor")))))) {
    return null;
  } else {
    return xaBeX64Emit([opc, dx, ax], st);
  }
}

/** Whether a vector lane element type is floating point. */
export function xaBeX64VFloatP(ety: unknown): unknown {
  return (al_equal(ety, "f64") || al_equal(ety, "f32"));
}

/**
 * Register-resident 32-byte `v.fma` (dst = a*b + c) as `vfmadd231` accumulating into the addend's register: the RA
 * ties dst to c, otherwise c is first copied into a distinct dst. The 231 form keeps the operand order of the
 * reference kernels (and of their NaN-payload selection). When the RA gives dst a dying multiplicand's register
 * instead (c stays live), `vfmadd213` computes the same single-rounding a*b + c in place.
 */
export function xaBeX64VFastFma(args: unknown, d0Xloc: unknown, d0Ty: unknown, locMap: unknown, vmap: unknown, fr: unknown, st: unknown): unknown {
  const vi = xaBeX64VecInfo(d0Ty);
  const ety = nth(0n, vi);
  const tb = nth(3n, vi);
  const opc = ((tb === 32n) ? (al_equal(ety, "f64") ? 110n : (al_equal(ety, "f32") ? 125n : null)) : null);
  const opc213 = (al_equal(ety, "f64") ? 175n : 176n);
  const dx = xaBeX64OpXmmId(d0Xloc);
  const ax = xaBeX64VOpXid(nth(0n, args), locMap, vmap, fr);
  const bx = xaBeX64VOpXid(nth(1n, args), locMap, vmap, fr);
  const cx = xaBeX64VOpXid(nth(2n, args), locMap, vmap, fr);
  if (((opc === null) || (dx < 0n) || (ax < 0n) || (bx < 0n) || (cx < 0n))) {
    return null;
  } else if ((dx === cx)) {
    return xaBeX64Emit([opc, dx, ax, bx], st);
  } else if ((dx === ax)) {
    return xaBeX64Emit([opc213, dx, bx, cx], st);
  } else if ((dx === bx)) {
    return xaBeX64Emit([opc213, dx, ax, cx], st);
  } else {
    const __th_1 = st;
    const __th_2 = xaBeX64Emit([164n, dx, cx], __th_1);
    return xaBeX64Emit([opc, dx, ax, bx], __th_2);
  }
}

/**
 * Register-resident `v.broadcast`: a zero splat is the xor idiom; 32-byte f64/f32/i8 splats are AVX2
 * vbroadcastsd/vbroadcastss/vpbroadcastb from a register (a spilled f64/f32 scalar is first loaded into the
 * destination register itself) and 32-byte i32/i64 splats `movq xmm, gpr` (a spilled scalar or literal through r11)
 * then vbroadcastss/vbroadcastsd, which copy the low lane bits unchanged; a 16-byte i8 splat multiplies the low byte by
 * 0x01010101 in r11 and pshufd-replicates the dword; a 16-byte f64 splat is unpcklpd. Other forms return nil
 * (xa-be-x64-wide-bcast-bad-p mirrors the 32-byte cases).
 */
export function xaBeX64VFastBroadcast(srcOp: unknown, d0Xloc: unknown, d0Ty: unknown, locMap: unknown, vmap: unknown, fr: unknown, st: unknown): unknown {
  const vi = xaBeX64VecInfo(d0Ty);
  const ety = nth(0n, vi);
  const tb = nth(3n, vi);
  const dx = xaBeX64OpXmmId(d0Xloc);
  const tag = xaAirVOpTag(srcOp);
  const zeroP = (
    (al_eq(tag, sym("imm-i")) && al_equal(xaAirVOpArg1(srcOp), 0n)) ||
    (al_eq(tag, sym("imm-f")) && al_equal(xaAirVOpArg1(srcOp), "0.0"))
  );
  if ((dx < 0n)) {
    return null;
  } else if (al_truthy(zeroP)) {
    if ((tb === 32n)) {
      return xaBeX64Emit([113n, dx, dx, dx], st);
    } else if ((tb === 16n)) {
      return xaBeX64Emit([168n, dx, dx], st);
    } else {
      return null;
    }
  } else if (((tb === 32n) && (al_equal(ety, "f64") || al_equal(ety, "f32")))) {
    const sx = xaBeX64VOpXid(srcOp, locMap, vmap, fr);
    const opc = (al_equal(ety, "f64") ? 165n : 166n);
    const sl = (al_eq(tag, sym("var")) ? xaBeX64VregLoc(xaAirVOpArg1(srcOp), locMap, vmap, fr) : null);
    if ((sx >= 0n)) {
      return xaBeX64Emit([opc, dx, sx], st);
    } else if ((al_equal(ety, "f64") && pairp(sl) && al_eq(head(sl), sym("mem")))) {
      return xaBeX64Emit([111n, dx, 5n, tail(sl)], st);
    } else if (al_eq(tag, sym("var"))) {
      const __th_1 = st;
      const __th_2 = xaBeX64LoadOpXmm(srcOp, dx, locMap, vmap, fr, null, __th_1);
      return xaBeX64Emit([opc, dx, dx], __th_2);
    } else if ((al_equal(ety, "f64") && al_eq(tag, sym("imm-f")))) {
      const __th_1 = st;
      const __th_2 = xaBeX64LoadOpXmm(srcOp, dx, locMap, vmap, fr, null, __th_1);
      return xaBeX64Emit([opc, dx, dx], __th_2);
    } else {
      return null;
    }
  } else if (((tb === 32n) && al_equal(ety, "i8"))) {
    const sg = xaBeX64SelOpGpr(srcOp, locMap, vmap, fr);
    if ((sg < 0n)) {
      return null;
    } else {
      const __th_1 = st;
      const __th_2 = xaBeX64Emit([79n, dx, sg], __th_1);
      return xaBeX64Emit([133n, dx, dx], __th_2);
    }
  } else if (((tb === 32n) && (al_equal(ety, "i32") || al_equal(ety, "i64")))) {
    const sg = xaBeX64SelOpGpr(srcOp, locMap, vmap, fr);
    const bop = (al_equal(ety, "i32") ? 166n : 165n);
    if ((sg >= 0n)) {
      const __th_1 = st;
      const __th_2 = xaBeX64Emit([79n, dx, sg], __th_1);
      return xaBeX64Emit([bop, dx, dx], __th_2);
    } else if ((al_eq(tag, sym("var")) || al_eq(tag, sym("imm-i")))) {
      const __th_1 = st;
      const __th_2 = xaBeX64LoadOpGpr(srcOp, 11n, locMap, vmap, fr, null, null, __th_1);
      const __th_3 = xaBeX64Emit([79n, dx, 11n], __th_2);
      return xaBeX64Emit([bop, dx, dx], __th_3);
    } else {
      return null;
    }
  } else if ((tb === 16n)) {
    return xaBeX64VFastBroadcast16(ety, srcOp, dx, locMap, vmap, fr, st);
  } else {
    return null;
  }
}

/**
 * Register-resident SIMD lowering (the hot path of the runtime vector kernels): vector operands in XMM/YMM
 * registers and addresses as a base GPR plus an i32 immediate or a GPR offset, so each v.* op is one or two
 * instructions with no stack staging. Returns nil when an operand is spilled or a form has no native encoding;
 * the caller then uses the memory-staged 128-bit lowering, and fails closed for 256-bit vectors.
 */
export function xaBeX64EmitVFast(opstr: unknown, args: unknown, d0Xloc: unknown, d0Ty: unknown, valtbl: unknown, locMap: unknown, vmap: unknown, fr: unknown, st: unknown): unknown {
  const hasTy = (pairp(args) && al_eq(xaAirVOpTag(head(args)), sym("imm-type")));
  const rem = (al_truthy(hasTy) ? tail(args) : args);
  if (al_equal(opstr, "v.load")) {
    const vi = xaBeX64VecInfo(d0Ty);
    const fl = xaBeX64VFloatP(nth(0n, vi));
    const tb = nth(3n, vi);
    const dx = xaBeX64OpXmmId(d0Xloc);
    const opc = ((tb === 32n) ? (al_truthy(fl) ? 106n : 127n) : ((tb === 16n) ? (al_truthy(fl) ? 97n : 81n) : null));
    if (((opc === null) || (dx < 0n))) {
      return null;
    } else {
      const ad = xaBeX64VMemAddr(nth(0n, rem), nth(1n, rem), tail(tail(rem)), locMap, vmap, fr, st);
      return xaBeX64VMemEmit(ad, opc, dx, xaBeX64VKind(tb, fl), null);
    }
  } else if (al_equal(opstr, "v.store")) {
    const vty = (al_truthy(hasTy) ? xaAirVOpArg1(head(args)) : xaAirVOpType(nth(2n, rem), valtbl));
    const vi = xaBeX64VecInfo(vty);
    const fl = xaBeX64VFloatP(nth(0n, vi));
    const tb = xaBeX64VBytes(vty);
    const sx = xaBeX64VOpXid(nth(2n, rem), locMap, vmap, fr);
    const opc = ((tb === 32n) ? (al_truthy(fl) ? 107n : 128n) : ((tb === 16n) ? (al_truthy(fl) ? 98n : 151n) : null));
    if (((opc === null) || (sx < 0n))) {
      return null;
    } else {
      const ad = xaBeX64VMemAddr(nth(0n, rem), nth(1n, rem), tail(tail(tail(rem))), locMap, vmap, fr, st);
      return xaBeX64VMemEmit(ad, opc, sx, xaBeX64VKind(tb, fl), true);
    }
  } else if ((al_equal(opstr, "v.add") ||
    al_equal(opstr, "v.sub") ||
    al_equal(opstr, "v.mul") ||
    al_equal(opstr, "v.min") ||
    al_equal(opstr, "v.max") ||
    al_equal(opstr, "v.cmpeq") ||
    al_equal(opstr, "v.cmpgt") ||
    al_equal(opstr, "v.or") ||
    al_equal(opstr, "v.and") ||
    al_equal(opstr, "v.xor") ||
    al_equal(opstr, "v.div"))) {
    return xaBeX64VFastBinop(opstr, args, d0Xloc, d0Ty, valtbl, locMap, vmap, fr, st);
  } else if (al_equal(opstr, "v.sqrt")) {
    return xaBeX64VFastSqrt(head(rem), d0Xloc, d0Ty, locMap, vmap, fr, st);
  } else if (al_equal(opstr, "v.fma")) {
    return xaBeX64VFastFma(args, d0Xloc, d0Ty, locMap, vmap, fr, st);
  } else if (al_equal(opstr, "v.broadcast")) {
    return xaBeX64VFastBroadcast(head(rem), d0Xloc, d0Ty, locMap, vmap, fr, st);
  } else if (al_equal(opstr, "v.movemask")) {
    const srcOp = head(rem);
    const sty = xaAirVOpType(srcOp, valtbl);
    const ety = nth(0n, xaBeX64VecInfo(sty));
    const tb = xaBeX64VBytes(sty);
    const sx = xaBeX64VOpXid(srcOp, locMap, vmap, fr);
    const opc = ((al_equal(ety, "i8") && (tb === 32n)) ? 132n : ((al_equal(ety, "i8") && (tb === 16n)) ? 84n : ((al_equal(ety, "i32") && (tb === 32n)) ? sym("vmovmskps") : ((al_equal(ety, "f64") && (tb === 32n)) ? sym("vmovmskpd") : null))));
    const dg = xaBeX64OpGprId(d0Xloc);
    if (((opc === null) || (sx < 0n))) {
      return null;
    } else if (al_eq(opc, sym("vmovmskps"))) {
      if ((dg >= 0n)) {
        return xaBeX64Emit([46n, xaBeX64VmovmskpsQ64(dg, sx)], st);
      } else {
        const __th_1 = st;
        const __th_2 = xaBeX64Emit([46n, xaBeX64VmovmskpsQ64(11n, sx)], __th_1);
        return xaBeX64StoreGpr(d0Xloc, 11n, __th_2);
      }
    } else if (al_eq(opc, sym("vmovmskpd"))) {
      if ((dg >= 0n)) {
        return xaBeX64Emit([46n, xaBeX64VmovmskpdQ64(dg, sx)], st);
      } else {
        const __th_1 = st;
        const __th_2 = xaBeX64Emit([46n, xaBeX64VmovmskpdQ64(11n, sx)], __th_1);
        return xaBeX64StoreGpr(d0Xloc, 11n, __th_2);
      }
    } else if ((dg >= 0n)) {
      return xaBeX64Emit([opc, dg, sx], st);
    } else {
      const __th_1 = st;
      const __th_2 = xaBeX64Emit([opc, 11n, sx], __th_1);
      return xaBeX64StoreGpr(d0Xloc, 11n, __th_2);
    }
  } else if (al_equal(opstr, "v.widen")) {
    const tb = xaBeX64VBytes(d0Ty);
    const ety = nth(0n, xaBeX64VecInfo(d0Ty));
    const dx = xaBeX64OpXmmId(d0Xloc);
    const sx = xaBeX64VOpXid(head(rem), locMap, vmap, fr);
    if (((tb === 32n) && (dx >= 0n) && (sx >= 0n))) {
      return xaBeX64Emit([(al_equal(ety, "f64") ? 167n : 173n), dx, sx], st);
    } else {
      return null;
    }
  } else if (al_equal(opstr, "v.zeroupper")) {
    return xaBeX64Emit([105n], st);
  } else if (al_equal(opstr, "v.extract")) {
    return xaBeX64VFastExtract(head(rem), xaAirVOpArg1(nth(1n, rem)), d0Xloc, d0Ty, valtbl, locMap, vmap, fr, st);
  } else {
    return null;
  }
}

/**
 * Register-resident `v.extract`: the high 16-byte half of a 32-byte vector is vextractf128 (the low half is the
 * register itself, copied with a VEX move); f64 lane k is half k/2 then unpckhpd for odd k; f32 lane k is half k/4
 * then pshufd. Copies of 16-byte sources stay legacy-SSE (valid on SSE2-only hosts). Other forms return nil.
 */
export function xaBeX64VFastExtract(srcOp: unknown, k: unknown, d0Xloc: unknown, d0Ty: unknown, valtbl: unknown, locMap: unknown, vmap: unknown, fr: unknown, st: unknown): unknown {
  const sty = xaAirVOpType(srcOp, valtbl);
  const sb = xaBeX64VBytes(sty);
  const ety = nth(0n, xaBeX64VecInfo(sty));
  const sx = xaBeX64VOpXid(srcOp, locMap, vmap, fr);
  const dx = xaBeX64OpXmmId(d0Xloc);
  const copyOp = ((sb === 32n) ? 164n : 152n);
  if (((sx < 0n) || (dx < 0n) || (!numberp(k)))) {
    return null;
  } else if ((pairp(d0Ty) && al_eq(head(d0Ty), sym("vec")))) {
    if ((!((xaBeX64VBytes(d0Ty) === 16n) && (sb === 32n)))) {
      return null;
    } else if ((k === 0n)) {
      if ((dx === sx)) {
        return st;
      } else {
        return xaBeX64Emit([164n, dx, sx], st);
      }
    } else if ((k === 1n)) {
      return xaBeX64Emit([112n, dx, sx, 1n], st);
    } else {
      return null;
    }
  } else if (al_equal(ety, "f64")) {
    const hiP = (al_bool((sb === 32n)) && al_bool((k >= 2n)));
    const s1 = (al_truthy(hiP) ? xaBeX64Emit([112n, dx, sx, 1n], st) : ((dx === sx) ? st : xaBeX64Emit([copyOp, dx, sx], st)));
    if (((k & 1n) === 1n)) {
      return xaBeX64Emit([102n, dx, dx], s1);
    } else {
      return s1;
    }
  } else if (al_equal(ety, "f32")) {
    const hiP = (al_bool((sb === 32n)) && al_bool((k >= 4n)));
    const s1 = (al_truthy(hiP) ? xaBeX64Emit([112n, dx, sx, 1n], st) : st);
    const src = (al_truthy(hiP) ? dx : sx);
    const kk = (k & 3n);
    if ((!(kk === 0n))) {
      return xaBeX64Emit([155n, dx, src, kk], s1);
    } else if ((dx === src)) {
      return s1;
    } else {
      return xaBeX64Emit([copyOp, dx, src], s1);
    }
  } else {
    return null;
  }
}

/**
 * Whether a SIMD instruction touches a 32-byte vector (its result, stored value or movemask source), whose only
 * lowering is the register-resident fast path: the 16-byte memory-staged paths would silently truncate it.
 */
export function xaBeX64VWideInstP(opstr: unknown, args: unknown, d0Ty: unknown, valtbl: unknown): unknown {
  return al_or(xaBeX64WideTyP(d0Ty), () => xaBeX64WideOpsP(args, valtbl));
}

/**
 * Memory-staged `v.extract` from a source of at most 16 bytes in any location (spilled vector, integer lane, 16-byte
 * sub-vector): the source is staged into tmp0 through a saved XMM temp; a float lane or a 4/8/16-byte sub-vector is
 * loaded from tmp0 into the destination through that temp, an integer lane loads 8 bytes into r11 and is
 * sign-extended from its width (the AArch64 lowering's convention). 256-bit sources never get here (fail closed).
 */
export function xaBeX64EmitVExtractMem(srcOp: unknown, k: unknown, d0Xloc: unknown, d0Ty: unknown, valtbl: unknown, locMap: unknown, vmap: unknown, fr: unknown, dataMap: unknown, st: unknown): unknown {
  const sty = xaAirVOpType(srcOp, valtbl);
  const svi = xaBeX64VecInfo(sty);
  const ety = nth(0n, svi);
  const eb = nth(2n, svi);
  const vecP = (pairp(d0Ty) && al_eq(head(d0Ty), sym("vec")));
  const db = (al_truthy(vecP) ? xaBeX64VBytes(d0Ty) : eb);
  const tmp0 = xaBeX64FrTmp0(fr);
  const off = al_wrap((tmp0 + al_wrap((k * db))));
  const dx = xaBeX64OpXmmId(d0Xloc);
  const tx = xaBeX64PickXmmTemp(((dx >= 0n) ? [dx] : null));
  const s0 = (() => {
    const __th_1 = st;
    const __th_2 = xaBeX64Emit([12n, 4n, 16n], __th_1);
    const __th_3 = xaBeX64Emit([98n, 4n, 0n, tx], __th_2);
    const __th_4 = xaBeX64LoadOpXmm(srcOp, tx, locMap, vmap, fr, dataMap, __th_3);
    return xaBeX64Emit([98n, 5n, tmp0, tx], __th_4);
  })();
  const s1 = (
    (al_truthy(vecP) || al_truthy(xaBeX64VFloatP(ety)))
      ? (() => {
        const ld = ((db === 16n) ? 97n : ((db === 8n) ? 95n : ((db === 4n) ? 114n : (() => { throw new Error(("x64 SIMD: v.extract of a " + (al_str(db) + "-byte part is unsupported"))); })())));
        const __th_1 = s0;
        const __th_2 = xaBeX64Emit([ld, tx, 5n, off], __th_1);
        return xaBeX64StoreXmm(d0Xloc, tx, fr, __th_2);
      })()
      : (() => {
        const sh = al_wrap((64n - al_wrap((8n * eb))));
        const s2 = xaBeX64Emit([2n, 11n, 5n, off], s0);
        const s3 = (
          (sh > 0n)
            ? (() => {
              const __th_1 = s2;
              const __th_2 = xaBeX64Emit([34n, 11n, sh], __th_1);
              return xaBeX64Emit([36n, 11n, sh], __th_2);
            })()
            : s2
        );
        return xaBeX64StoreGpr(d0Xloc, 11n, s3);
      })()
  );
  const __th_1 = s1;
  const __th_2 = xaBeX64Emit([97n, tx, 4n, 0n], __th_1);
  return xaBeX64Emit([11n, 4n, 16n], __th_2);
}

/**
 * Memory-staged `v.widen` into a destination of at most 16 bytes (f32 lanes to f64, i32 lanes to i64, sign-extended)
 * for operands in any location: the source is staged into tmp0 through a saved XMM temp, each low lane is
 * converted into tmp1 (cvtss2sd, or an r11 shl/sar sign extension), and tmp1 is stored to the destination.
 */
export function xaBeX64EmitVWidenMem(srcOp: unknown, d0Xloc: unknown, d0Ty: unknown, locMap: unknown, vmap: unknown, fr: unknown, dataMap: unknown, st: unknown): unknown {
  const vi = xaBeX64VecInfo(d0Ty);
  const lanes = nth(1n, vi);
  const flP = al_equal(nth(0n, vi), "f64");
  const tmp0 = xaBeX64FrTmp0(fr);
  const tmp1 = xaBeX64FrTmp1(fr);
  const dx = xaBeX64OpXmmId(d0Xloc);
  const tx = xaBeX64PickXmmTemp(((dx >= 0n) ? [dx] : null));
  const __th_1 = (() => {
    const __th_1 = st;
    const __th_2 = xaBeX64Emit([12n, 4n, 16n], __th_1);
    const __th_3 = xaBeX64Emit([98n, 4n, 0n, tx], __th_2);
    const __th_4 = xaBeX64LoadOpXmm(srcOp, tx, locMap, vmap, fr, dataMap, __th_3);
    return xaBeX64Emit([98n, 5n, tmp0, tx], __th_4);
  })();
  const __th_2 = xaBeX64EmitVWidenLanes(0n, lanes, flP, tmp0, tmp1, tx, __th_1);
  const __th_3 = xaBeX64Emit([97n, tx, 5n, tmp1], __th_2);
  const __th_4 = xaBeX64StoreXmm(d0Xloc, tx, fr, __th_3);
  const __th_5 = xaBeX64Emit([97n, tx, 4n, 0n], __th_4);
  return xaBeX64Emit([11n, 4n, 16n], __th_5);
}

/** Converts staged lanes k..lanes-1 of `xa-be-x64-emit-v-widen-mem` (4-byte sources in tmp0, 8-byte results in tmp1). */
export function xaBeX64EmitVWidenLanes(k: unknown, lanes: unknown, flP: unknown, tmp0: unknown, tmp1: unknown, tx: unknown, st: unknown): unknown {
  if ((k >= lanes)) {
    return st;
  } else {
    return xaBeX64EmitVWidenLanes(al_wrap((k + 1n)), lanes, flP, tmp0, tmp1, tx, (
      al_truthy(flP)
        ? (() => {
          const __th_1 = st;
          const __th_2 = xaBeX64Emit([114n, tx, 5n, al_wrap((tmp0 + al_wrap((4n * k))))], __th_1);
          const __th_3 = xaBeX64Emit([116n, tx, tx], __th_2);
          return xaBeX64Emit([96n, 5n, al_wrap((tmp1 + al_wrap((8n * k)))), tx], __th_3);
        })()
        : (() => {
          const __th_1 = st;
          const __th_2 = xaBeX64Emit([2n, 11n, 5n, al_wrap((tmp0 + al_wrap((4n * k))))], __th_1);
          const __th_3 = xaBeX64Emit([34n, 11n, 32n], __th_2);
          const __th_4 = xaBeX64Emit([36n, 11n, 32n], __th_3);
          return xaBeX64Emit([3n, 5n, al_wrap((tmp1 + al_wrap((8n * k)))), 11n], __th_4);
        })()
    ));
  }
}

/** Whether an AIR type is a vector wider than 16 bytes (a 256-bit AVX value). */
export function xaBeX64WideTyP(ty: unknown): unknown {
  return al_bool((xaBeX64VBytes(ty) > 16n));
}

/** Whether any operand is a 256-bit vector: an `imm-type` payload, or a variable whose declared type is one. */
export function xaBeX64WideOpsP(ops: unknown, valtbl: unknown): unknown {
  if ((!pairp(ops))) {
    return null;
  } else if (al_truthy((() => {
    const op = head(ops);
    return (
      pairp(op)
        ? al_or(
          (al_eq(xaAirVOpTag(op), sym("imm-type")) ? xaBeX64WideTyP(xaAirVOpArg1(op)) : null),
          () => (al_eq(xaAirVOpTag(op), sym("var")) ? xaBeX64WideTyP(xaAirVOpType(op, valtbl)) : null)
        )
        : null
    );
  })())) {
    return true;
  } else {
    return xaBeX64WideOpsP(tail(ops), valtbl);
  }
}

/** Whether any parameter entry has a 256-bit vector type. */
export function xaBeX64WideParamsP(ps: unknown): unknown {
  if ((!pairp(ps))) {
    return null;
  } else if (al_truthy(xaBeX64WideTyP(xaAirVParamType(head(ps))))) {
    return true;
  } else {
    return xaBeX64WideParamsP(tail(ps));
  }
}

/** Whether any type of a list is a 256-bit vector. */
export function xaBeX64WideTysP(ts: unknown): unknown {
  if ((!pairp(ts))) {
    return null;
  } else if (al_truthy(xaBeX64WideTyP(head(ts)))) {
    return true;
  } else {
    return xaBeX64WideTysP(tail(ts));
  }
}

/** Whether any (name type) destination has a 256-bit vector type. */
export function xaBeX64WideDstsP(ds: unknown): unknown {
  if ((!pairp(ds))) {
    return null;
  } else if (al_truthy(xaBeX64WideTyP(xaAirVDstType(head(ds))))) {
    return true;
  } else {
    return xaBeX64WideDstsP(tail(ds));
  }
}

/** Whether an AIR-L instruction op transfers values through the call ABI (arguments in registers or gs:[512..]). */
export function xaBeX64CallOpP(opstr: unknown): unknown {
  return (
    al_equal(opstr, "call") ||
    (
      al_equal(opstr, "call.u") ||
      (
        al_equal(opstr, "call.rt") ||
        (
          al_equal(opstr, "call.clo") ||
          (
            al_equal(opstr, "call.ext") ||
            (al_equal(opstr, "call.ext.raw") || al_equal(opstr, "h.mv.call"))
          )
        )
      )
    )
  );
}

/**
 * Names the first place where air-fn would pass a 256-bit vector across a function boundary (a parameter, a return
 * type, a call argument or result, a tail-call or return operand), or returns nil. The SysV parameter, return and
 * overflow-slot lowering moves at most 128 bits per SIMD value, so such code fails closed (256-bit values are
 * leaf-local: register-resident inside one function, crossing only block edges).
 */
export function xaBeX64WideAbiSite(airFn: unknown): unknown {
  const valtbl = xaAirFnValtbl(airFn);
  const blks = xaAirFnBlocks(airFn);
  if (al_truthy(xaBeX64WideParamsP(xaAirFnParams(airFn)))) {
    return "a parameter";
  } else if (al_truthy(xaBeX64WideTysP(xaAirFnRets(airFn)))) {
    return "a return value";
  } else {
    return xaBeX64WideAbiBlks(blks, 0n, xaAirVNblks(blks), valtbl);
  }
}

/** Scans blocks b..nb-1 for a call, tail-call or return that would carry a 256-bit vector; returns its description. */
export function xaBeX64WideAbiBlks(blks: unknown, b: unknown, nb: unknown, valtbl: unknown): unknown {
  if ((b >= nb)) {
    return null;
  } else {
    const blk = xaAirVBlkAt(blks, b);
    const insts = xaAirBlkInsts(blk);
    const hit = xaBeX64WideAbiInsts(insts, 0n, xaAirVNinsts(insts), valtbl);
    const tm = xaAirBlkTerm(blk);
    const top = ((!(tm === null)) ? al_str(xaAirTermOp(tm)) : "");
    if ((!(hit === null))) {
      return hit;
    } else if (((al_equal(top, "ret") || al_truthy(xaAirVTailcallOpP(top))) &&
      al_truthy(xaBeX64WideOpsP(xaAirTermArgs(tm), valtbl)))) {
      return ("a " + (top + " operand"));
    } else {
      return xaBeX64WideAbiBlks(blks, al_wrap((b + 1n)), nb, valtbl);
    }
  }
}

/** Scans instructions i..n-1 for a call whose argument or result is a 256-bit vector; returns its description. */
export function xaBeX64WideAbiInsts(insts: unknown, i: unknown, n: unknown, valtbl: unknown): unknown {
  if ((i >= n)) {
    return null;
  } else {
    const ins = xaAirVInstAt(insts, i);
    const opstr = al_str(xaAirInstOp(ins));
    if ((al_truthy(xaBeX64CallOpP(opstr)) &&
      (al_truthy(xaBeX64WideDstsP(xaAirInstDsts(ins))) ||
        al_truthy(xaBeX64WideOpsP(xaAirInstArgs(ins), valtbl))))) {
      return ("a " + (opstr + " argument or result"));
    } else {
      return xaBeX64WideAbiInsts(insts, al_wrap((i + 1n)), n, valtbl);
    }
  }
}

/** Check whether an `l.cas` AIR-L instruction operates on a full 64-bit word (not sub-64-bit). */
export function xaBeX64Cas64P(ins: unknown): unknown {
  const args = xaAirInstArgs(ins);
  const dsts = xaAirInstDsts(ins);
  const hasTy = (pairp(args) && al_eq(xaAirVOpTag(head(args)), sym("imm-type")));
  const mty = (al_truthy(hasTy) ? al_str(xaAirVOpArg1(head(args))) : (pairp(dsts) ? al_str(xaAirVDstType(head(dsts))) : "i64"));
  return al_bool((!(al_equal(mty, "b1") ||
    al_equal(mty, "i8") ||
    al_equal(mty, "i16") ||
    al_equal(mty, "i32") ||
    al_equal(mty, "f32"))));
}

/**
 * Emit a 64-bit `lock cmpxchg` and store the previous value to `d0-xloc`, leaving ZF=1 on success.
 * Uses direct `[base+off]` addressing and avoids `tmp0` temp-save spills when `base`/`new` are in non-RAX GPRs.
 */
export function xaBeX64EmitCas64Core(d0Xloc: unknown, opBase: unknown, opOff: unknown, opOld: unknown, opNew: unknown, locMap: unknown, vmap: unknown, fr: unknown, dataMap: unknown, st: unknown): unknown {
  const bg = (
    al_eq(xaAirVOpTag(opBase), sym("var"))
      ? xaBeX64OpGprId(xaBeX64VregLoc(xaAirVOpArg1(opBase), locMap, vmap, fr))
      : -1n
  );
  const offImm = (
    (al_eq(xaAirVOpTag(opOff), sym("imm-i")) && al_truthy(xaBeX64I32Fits(xaAirVOpArg1(opOff))))
      ? xaAirVOpArg1(opOff)
      : null
  );
  const ng = (
    al_eq(xaAirVOpTag(opNew), sym("var"))
      ? xaBeX64OpGprId(xaBeX64VregLoc(xaAirVOpArg1(opNew), locMap, vmap, fr))
      : -1n
  );
  const directBaseP = (
    al_bool((bg >= 0n)) &&
    (
      al_bool((!(bg === 0n))) &&
      (
        al_bool((!(bg === 4n))) &&
        (
          al_bool((!(bg === 5n))) &&
          (
            al_bool((!(bg === 11n))) &&
            (al_bool((!(bg === 12n))) && (al_bool((!(bg === 13n))) && al_bool((!(offImm === null)))))
          )
        )
      )
    )
  );
  const directNewP = (al_bool((ng >= 0n)) && (al_bool((!(ng === 0n))) && al_bool((!(ng === 11n)))));
  if ((al_truthy(directBaseP) && al_truthy(directNewP))) {
    const __th_1 = st;
    const __th_2 = xaBeX64LoadOpGpr(opOld, 0n, locMap, vmap, fr, null, dataMap, __th_1);
    const __th_3 = xaBeX64Emit([74n, bg, offImm, ng], __th_2);
    return xaBeX64StoreGpr(d0Xloc, 0n, __th_3);
  } else if (al_truthy(directBaseP)) {
    const __th_1 = st;
    const __th_2 = xaBeX64LoadOpGpr(opNew, 11n, locMap, vmap, fr, null, dataMap, __th_1);
    const __th_3 = xaBeX64LoadOpGpr(opOld, 0n, locMap, vmap, fr, null, dataMap, __th_2);
    const __th_4 = xaBeX64Emit([74n, bg, offImm, 11n], __th_3);
    return xaBeX64StoreGpr(d0Xloc, 0n, __th_4);
  } else if (al_truthy(directNewP)) {
    const __th_1 = st;
    const __th_2 = xaBeX64EmitAddrAdd(11n, opBase, opOff, locMap, vmap, fr, dataMap, __th_1);
    const __th_3 = xaBeX64LoadOpGpr(opOld, 0n, locMap, vmap, fr, null, dataMap, __th_2);
    const __th_4 = xaBeX64Emit([74n, 11n, 0n, ng], __th_3);
    return xaBeX64StoreGpr(d0Xloc, 0n, __th_4);
  } else {
    const og = (
      al_eq(xaAirVOpTag(opOld), sym("var"))
        ? xaBeX64OpGprId(xaBeX64VregLoc(xaAirVOpArg1(opOld), locMap, vmap, fr))
        : -1n
    );
    const t0 = xaBeX64PickGprTemp(((og >= 0n) ? [0n, og] : [0n]));
    const tmp0 = xaBeX64FrTmp0(fr);
    const __th_1 = st;
    const __th_2 = xaBeX64Emit([3n, 5n, tmp0, t0], __th_1);
    const __th_3 = xaBeX64EmitAddrAdd(11n, opBase, opOff, locMap, vmap, fr, dataMap, __th_2);
    const __th_4 = xaBeX64LoadOpGpr(opNew, t0, locMap, vmap, fr, null, dataMap, __th_3);
    const __th_5 = xaBeX64LoadOpGpr(opOld, 0n, locMap, vmap, fr, null, dataMap, __th_4);
    const __th_6 = xaBeX64Emit([74n, 11n, 0n, t0], __th_5);
    const __th_7 = xaBeX64Emit([2n, t0, 5n, tmp0], __th_6);
    return xaBeX64StoreGpr(d0Xloc, 0n, __th_7);
  }
}

/** Lower a single instruction for callers that do not already have its decoded opcode. */
export function xaBeX64LowerInst(ins: unknown, ipos: unknown, airFn: unknown, ctx: unknown, st: unknown): unknown {
  const op0 = xaAirInstOp(ins);
  const opstr = (stringp(op0) ? op0 : al_str(op0));
  const n = al_len(opstr);
  const c0 = ((n > 0n) ? al_at(opstr, 0n) : 0n);
  const c2 = ((n > 2n) ? al_at(opstr, 2n) : 0n);
  return xaBeX64LowerInstOp(ins, ipos, airFn, ctx, st, opstr, c0, c2);
}

/** Dispatch on the first opcode byte without re-reading the AIR instruction in the block hot loop. */
export function xaBeX64LowerInstOp(ins: unknown, ipos: unknown, airFn: unknown, ctx: readonly unknown[], st: unknown, opstr: unknown, c0: unknown, c2: unknown): unknown {
  const args = xaAirInstArgs(ins);
  const dsts = xaAirInstDsts(ins);
  const dataMap = al_vec_ref(ctx, 1n);
  const locMap = al_vec_ref(ctx, 2n);
  const vmap = al_vec_ref(ctx, 3n);
  const fr = al_vec_ref(ctx, 4n);
  const valtbl = xaAirFnValtbl(airFn);
  const hasD0 = pairp(dsts);
  const d0 = (al_truthy(hasD0) ? head(dsts) : null);
  const d0Ty = (al_truthy(hasD0) ? xaAirVDstType(d0) : "val");
  const d0Xloc = (al_truthy(hasD0) ? xaBeX64VregLoc(xaAirVDstName(d0), locMap, vmap, fr) : null);
  if ((c0 === 99n)) {
    return xaBeX64LowerInstOpC(
      ins,
      ipos,
      airFn,
      ctx,
      st,
      opstr,
      c0,
      c2,
      args,
      dsts,
      dataMap,
      locMap,
      vmap,
      fr,
      valtbl,
      hasD0,
      d0,
      d0Ty,
      d0Xloc
    );
  } else if ((c0 === 104n)) {
    return xaBeX64LowerInstOpH(ins, ipos, airFn, ctx, st, opstr, c0, c2, args, dsts, dataMap, locMap, vmap, fr, valtbl, hasD0, d0, d0Ty, d0Xloc);
  } else if ((c0 === 118n)) {
    return xaBeX64LowerInstOpV(ins, ipos, airFn, ctx, st, opstr, c0, c2, args, dsts, dataMap, locMap, vmap, fr, valtbl, hasD0, d0, d0Ty, d0Xloc);
  } else if ((c0 === 108n)) {
    switch (c2) {
      case 108n:
      {
        return xaBeX64LowerInstOpLl(ins, ipos, airFn, ctx, st, opstr, c0, c2, args, dsts, dataMap, locMap, vmap, fr, valtbl, hasD0, d0, d0Ty, d0Xloc);
      }
      case 97n:
      {
        return xaBeX64LowerInstOpLa(ins, ipos, airFn, ctx, st, opstr, c0, c2, args, dsts, dataMap, locMap, vmap, fr, valtbl, hasD0, d0, d0Ty, d0Xloc);
      }
      case 115n:
      {
        return xaBeX64LowerInstOpLs(ins, ipos, airFn, ctx, st, opstr, c0, c2, args, dsts, dataMap, locMap, vmap, fr, valtbl, hasD0, d0, d0Ty, d0Xloc);
      }
      case 118n:
      {
        if ((al_equal(opstr, "l.val.bits") || al_equal(opstr, "l.val.from.i64"))) {
          return xaBeX64MoveOpToXloc(d0Xloc, head(args), locMap, vmap, fr, null, dataMap, st);
        } else {
          throw new Error(("Unsupported AIR-L instruction in xa_be_x64: " + opstr));
        }
      }
      case 116n:
      {
        return xaBeX64LowerInstOpLt(ins, ipos, airFn, ctx, st, opstr, c0, c2, args, dsts, dataMap, locMap, vmap, fr, valtbl, hasD0, d0, d0Ty, d0Xloc);
      }
      case 101n:
      {
        if (al_equal(opstr, "l.eq")) {
          return xaBeX64EmitCmpB1("e", d0Xloc, nth(0n, args), nth(1n, args), locMap, vmap, fr, dataMap, st);
        } else {
          throw new Error(("Unsupported AIR-L instruction in xa_be_x64: " + opstr));
        }
      }
      case 110n:
      {
        return xaBeX64LowerInstOpLn(ins, ipos, airFn, ctx, st, opstr, c0, c2, args, dsts, dataMap, locMap, vmap, fr, valtbl, hasD0, d0, d0Ty, d0Xloc);
      }
      case 112n:
      {
        return xaBeX64LowerInstOpLp(ins, ipos, airFn, ctx, st, opstr, c0, c2, args, dsts, dataMap, locMap, vmap, fr, valtbl, hasD0, d0, d0Ty, d0Xloc);
      }
      case 103n:
      {
        if (al_equal(opstr, "l.gt")) {
          return xaBeX64EmitCmpB1("g", d0Xloc, nth(0n, args), nth(1n, args), locMap, vmap, fr, dataMap, st);
        } else if (al_equal(opstr, "l.ge")) {
          return xaBeX64EmitCmpB1("ge", d0Xloc, nth(0n, args), nth(1n, args), locMap, vmap, fr, dataMap, st);
        } else {
          throw new Error(("Unsupported AIR-L instruction in xa_be_x64: " + opstr));
        }
      }
      case 117n:
      {
        return xaBeX64LowerInstOpLu(ins, ipos, airFn, ctx, st, opstr, c0, c2, args, dsts, dataMap, locMap, vmap, fr, valtbl, hasD0, d0, d0Ty, d0Xloc);
      }
      case 122n:
      {
        return xaBeX64LowerInstOpLz(ins, ipos, airFn, ctx, st, opstr, c0, c2, args, dsts, dataMap, locMap, vmap, fr, valtbl, hasD0, d0, d0Ty, d0Xloc);
      }
      case 111n:
      {
        if (al_equal(opstr, "l.or")) {
          return xaBeX64EmitAluGpr(
            25n,
            32n,
            d0Xloc,
            nth(0n, args),
            nth(1n, args),
            al_str(d0Ty),
            locMap,
            vmap,
            fr,
            dataMap,
            st
          );
        } else {
          throw new Error(("Unsupported AIR-L instruction in xa_be_x64: " + opstr));
        }
      }
      case 120n:
      {
        return xaBeX64LowerInstOpLx(ins, ipos, airFn, ctx, st, opstr, c0, c2, args, dsts, dataMap, locMap, vmap, fr, valtbl, hasD0, d0, d0Ty, d0Xloc);
      }
      case 109n:
      {
        return xaBeX64LowerInstOpLm(ins, ipos, airFn, ctx, st, opstr, c0, c2, args, dsts, dataMap, locMap, vmap, fr, valtbl, hasD0, d0, d0Ty, d0Xloc);
      }
      case 102n:
      {
        return xaBeX64LowerInstOpLf(ins, ipos, airFn, ctx, st, opstr, c0, c2, args, dsts, dataMap, locMap, vmap, fr, valtbl, hasD0, d0, d0Ty, d0Xloc);
      }
      case 99n:
      {
        return xaBeX64LowerInstOpLc(ins, ipos, airFn, ctx, st, opstr, c0, c2, args, dsts, dataMap, locMap, vmap, fr, valtbl, hasD0, d0, d0Ty, d0Xloc);
      }
      case 104n:
      {
        if (al_equal(opstr, "l.hp.get")) {
          return xaBeX64StoreGpr(d0Xloc, 12n, st);
        } else if (al_equal(opstr, "l.hp.set")) {
          return xaBeX64LoadOpGpr(head(args), 12n, locMap, vmap, fr, null, dataMap, st);
        } else if (al_equal(opstr, "l.hl.get")) {
          return xaBeX64StoreGpr(d0Xloc, 13n, st);
        } else if (al_equal(opstr, "l.hl.set")) {
          return xaBeX64LoadOpGpr(head(args), 13n, locMap, vmap, fr, null, dataMap, st);
        } else {
          throw new Error(("Unsupported AIR-L instruction in xa_be_x64: " + opstr));
        }
      }
      case 105n:
      {
        if (al_equal(opstr, "l.i64.to.ptr")) {
          return xaBeX64MoveOpToXloc(d0Xloc, head(args), locMap, vmap, fr, null, dataMap, st);
        } else if (al_equal(opstr, "l.icache.flush")) {
          return st;
        } else if (al_equal(opstr, "l.isa")) {
          return xaBeX64LowerIsa(ins, dsts, args, locMap, vmap, fr, dataMap, st);
        } else {
          throw new Error(("Unsupported AIR-L instruction in xa_be_x64: " + opstr));
        }
      }
      case 98n:
      {
        return xaBeX64LowerInstOpLb(ins, ipos, airFn, ctx, st, opstr, c0, c2, args, dsts, dataMap, locMap, vmap, fr, valtbl, hasD0, d0, d0Ty, d0Xloc);
      }
      case 114n:
      {
        return xaBeX64LowerInstOpLr(ins, ipos, airFn, ctx, st, opstr, c0, c2, args, dsts, dataMap, locMap, vmap, fr, valtbl, hasD0, d0, d0Ty, d0Xloc);
      }
      default:
      {
        throw new Error(("Unsupported AIR-L instruction in xa_be_x64: " + opstr));
      }
    }
  } else {
    throw new Error(("Unsupported AIR-L instruction in xa_be_x64: " + opstr));
  }
}

/** Map a symbolic Linux x86-64 syscall name (read, mmap, statx, close_range, etc.) to its ABI syscall number. */
export function xaBeX64SysNum(sname: unknown): unknown {
  if (al_equal(sname, "read")) {
    return 0n;
  } else if (al_equal(sname, "write")) {
    return 1n;
  } else if (al_equal(sname, "open")) {
    return 2n;
  } else if (al_equal(sname, "close")) {
    return 3n;
  } else if (al_equal(sname, "stat")) {
    return 4n;
  } else if (al_equal(sname, "fstat")) {
    return 5n;
  } else if (al_equal(sname, "lstat")) {
    return 6n;
  } else if (al_equal(sname, "poll")) {
    return 7n;
  } else if (al_equal(sname, "lseek")) {
    return 8n;
  } else if (al_equal(sname, "mmap")) {
    return 9n;
  } else if (al_equal(sname, "mprotect")) {
    return 10n;
  } else if (al_equal(sname, "munmap")) {
    return 11n;
  } else if (al_equal(sname, "madvise")) {
    return 28n;
  } else if (al_equal(sname, "mlock")) {
    return 149n;
  } else if (al_equal(sname, "brk")) {
    return 12n;
  } else if (al_equal(sname, "rt_sigaction")) {
    return 13n;
  } else if (al_equal(sname, "ioctl")) {
    return 16n;
  } else if (al_equal(sname, "pread64")) {
    return 17n;
  } else if (al_equal(sname, "pwrite64")) {
    return 18n;
  } else if (al_equal(sname, "pipe")) {
    return 22n;
  } else if (al_equal(sname, "sched_yield")) {
    return 24n;
  } else if (al_equal(sname, "dup")) {
    return 32n;
  } else if (al_equal(sname, "dup2")) {
    return 33n;
  } else if (al_equal(sname, "nanosleep")) {
    return 35n;
  } else if (al_equal(sname, "getpid")) {
    return 39n;
  } else if (al_equal(sname, "socket")) {
    return 41n;
  } else if (al_equal(sname, "connect")) {
    return 42n;
  } else if (al_equal(sname, "accept")) {
    return 43n;
  } else if (al_equal(sname, "sendto")) {
    return 44n;
  } else if (al_equal(sname, "recvfrom")) {
    return 45n;
  } else if (al_equal(sname, "shutdown")) {
    return 48n;
  } else if (al_equal(sname, "bind")) {
    return 49n;
  } else if (al_equal(sname, "listen")) {
    return 50n;
  } else if (al_equal(sname, "setsockopt")) {
    return 54n;
  } else if (al_equal(sname, "getsockopt")) {
    return 55n;
  } else if (al_equal(sname, "clone")) {
    return 56n;
  } else if (al_equal(sname, "fork")) {
    return 57n;
  } else if (al_equal(sname, "execve")) {
    return 59n;
  } else if (al_equal(sname, "exit")) {
    return 60n;
  } else if (al_equal(sname, "wait4")) {
    return 61n;
  } else if (al_equal(sname, "kill")) {
    return 62n;
  } else if (al_equal(sname, "fcntl")) {
    return 72n;
  } else if (al_equal(sname, "flock")) {
    return 73n;
  } else if (al_equal(sname, "fsync")) {
    return 74n;
  } else if (al_equal(sname, "fdatasync")) {
    return 75n;
  } else if (al_equal(sname, "io_uring_setup")) {
    return 425n;
  } else if (al_equal(sname, "io_uring_enter")) {
    return 426n;
  } else if (al_equal(sname, "ftruncate")) {
    return 77n;
  } else if (al_equal(sname, "fallocate")) {
    return 285n;
  } else if (al_equal(sname, "getcwd")) {
    return 79n;
  } else if (al_equal(sname, "chdir")) {
    return 80n;
  } else if (al_equal(sname, "rename")) {
    return 82n;
  } else if (al_equal(sname, "mkdir")) {
    return 83n;
  } else if (al_equal(sname, "rmdir")) {
    return 84n;
  } else if (al_equal(sname, "unlink")) {
    return 87n;
  } else if (al_equal(sname, "readlink")) {
    return 89n;
  } else if (al_equal(sname, "chmod")) {
    return 90n;
  } else if (al_equal(sname, "fchmod")) {
    return 91n;
  } else if (al_equal(sname, "umask")) {
    return 95n;
  } else if (al_equal(sname, "getrlimit")) {
    return 97n;
  } else if (al_equal(sname, "getuid")) {
    return 102n;
  } else if (al_equal(sname, "getgid")) {
    return 104n;
  } else if (al_equal(sname, "geteuid")) {
    return 107n;
  } else if (al_equal(sname, "getegid")) {
    return 108n;
  } else if (al_equal(sname, "setpgid")) {
    return 109n;
  } else if (al_equal(sname, "waitid")) {
    return 247n;
  } else if (al_equal(sname, "getppid")) {
    return 110n;
  } else if (al_equal(sname, "prctl")) {
    return 157n;
  } else if (al_equal(sname, "arch_prctl")) {
    return 158n;
  } else if (al_equal(sname, "gettid")) {
    return 186n;
  } else if (al_equal(sname, "futex")) {
    return 202n;
  } else if (al_equal(sname, "getdents64")) {
    return 217n;
  } else if (al_equal(sname, "clock_gettime")) {
    return 228n;
  } else if (al_equal(sname, "exit_group")) {
    return 231n;
  } else if (al_equal(sname, "openat")) {
    return 257n;
  } else if (al_equal(sname, "mkdirat")) {
    return 258n;
  } else if (al_equal(sname, "newfstatat")) {
    return 262n;
  } else if (al_equal(sname, "unlinkat")) {
    return 263n;
  } else if (al_equal(sname, "renameat")) {
    return 264n;
  } else if (al_equal(sname, "readlinkat")) {
    return 267n;
  } else if (al_equal(sname, "fchmodat")) {
    return 268n;
  } else if (al_equal(sname, "ppoll")) {
    return 271n;
  } else if (al_equal(sname, "accept4")) {
    return 288n;
  } else if (al_equal(sname, "dup3")) {
    return 292n;
  } else if (al_equal(sname, "pipe2")) {
    return 293n;
  } else if (al_equal(sname, "prlimit64")) {
    return 302n;
  } else if (al_equal(sname, "renameat2")) {
    return 316n;
  } else if (al_equal(sname, "seccomp")) {
    return 317n;
  } else if (al_equal(sname, "getrandom")) {
    return 318n;
  } else if (al_equal(sname, "statx")) {
    return 332n;
  } else if (al_equal(sname, "close_range")) {
    return 436n;
  } else {
    return null;
  }
}

/** `l.r*` dispatch arm extracted from `xa-be-x64-lower-inst-op` so each sub-helper fits the 150-LOC fn cap. */
export function xaBeX64LowerInstOpLr(ins: unknown, ipos: unknown, airFn: unknown, ctx: unknown, st: unknown, opstr: unknown, c0: unknown, c2: unknown, args: unknown, dsts: unknown, dataMap: unknown, locMap: unknown, vmap: unknown, fr: unknown, valtbl: unknown, hasD0: unknown, d0: unknown, d0Ty: unknown, d0Xloc: unknown): unknown {
  if (al_equal(opstr, "l.rotr32")) {
    const dg = xaBeX64OpGprId(d0Xloc);
    const rD = (((dg >= 0n) && (!(dg === 1n))) ? dg : 11n);
    const dty = al_str(d0Ty);
    const wrapTy = (al_equal(dty, "i32") ? "i32" : "i64");
    if (al_eq(xaAirVOpTag(nth(1n, args)), sym("imm-i"))) {
      const ri = ((dg >= 0n) ? dg : 11n);
      const __th_1 = st;
      const __th_2 = xaBeX64LoadOpGpr(nth(0n, args), ri, locMap, vmap, fr, null, dataMap, __th_1);
      const __th_3 = xaBeX64Emit([137n, ri, al_mod(xaAirVOpArg1(nth(1n, args)), 32n)], __th_2);
      const __th_4 = xaBeX64WrapRegWidth(ri, wrapTy, true, __th_3);
      return xaBeX64StoreGpr(d0Xloc, ri, __th_4);
    } else {
      const aXloc = (
        al_eq(xaAirVOpTag(nth(0n, args)), sym("var"))
          ? xaBeX64VregLoc(xaAirVOpArg1(nth(0n, args)), locMap, vmap, fr)
          : null
      );
      const bXloc = (
        al_eq(xaAirVOpTag(nth(1n, args)), sym("var"))
          ? xaBeX64VregLoc(xaAirVOpArg1(nth(1n, args)), locMap, vmap, fr)
          : null
      );
      const ag = ((aXloc === null) ? -1n : xaBeX64OpGprId(aXloc));
      const bg = ((bXloc === null) ? -1n : xaBeX64OpGprId(bXloc));
      const f0 = ((bg >= 0n) ? [rD, 1n, bg] : [rD, 1n]);
      const forb = ((ag >= 0n) ? cons(ag, f0) : f0);
      const t0 = xaBeX64PickGprTemp(forb);
      const tmp0 = xaBeX64FrTmp0(fr);
      const tmp1 = xaBeX64FrTmp1(fr);
      const needSaveRcx = al_bool((!(dg === 1n)));
      const s0 = xaBeX64Emit([3n, 5n, tmp0, t0], st);
      const s1 = (al_truthy(needSaveRcx) ? xaBeX64Emit([3n, 5n, tmp1, 1n], s0) : s0);
      const s2 = (() => {
        const __th_1 = s1;
        const __th_2 = xaBeX64LoadOpGpr(nth(0n, args), t0, locMap, vmap, fr, null, dataMap, __th_1);
        const __th_3 = xaBeX64Emit([56n, t0, t0], __th_2);
        const __th_4 = xaBeX64LoadOpGpr(nth(1n, args), 1n, locMap, vmap, fr, null, dataMap, __th_3);
        const __th_5 = xaBeX64Emit([31n, 1n, 31n], __th_4);
        const __th_6 = xaBeX64Emit([1n, rD, t0], __th_5);
        const __th_7 = xaBeX64Emit([58n, rD], __th_6);
        const __th_8 = xaBeX64Emit([61n, 1n], __th_7);
        const __th_9 = xaBeX64Emit([11n, 1n, 32n], __th_8);
        const __th_10 = xaBeX64Emit([31n, 1n, 31n], __th_9);
        const __th_11 = xaBeX64Emit([57n, t0], __th_10);
        const __th_12 = xaBeX64Emit([56n, t0, t0], __th_11);
        const __th_13 = xaBeX64Emit([25n, rD, t0], __th_12);
        return xaBeX64WrapRegWidth(rD, wrapTy, true, __th_13);
      })();
      const s3 = (al_truthy(needSaveRcx) ? xaBeX64Emit([2n, 1n, 5n, tmp1], s2) : s2);
      const __th_1 = s3;
      const __th_2 = xaBeX64Emit([2n, t0, 5n, tmp0], __th_1);
      return xaBeX64StoreGpr(d0Xloc, rD, __th_2);
    }
  } else {
    throw new Error(("Unsupported AIR-L instruction in xa_be_x64: " + opstr));
  }
}

/** `l.b*` dispatch arm extracted from `xa-be-x64-lower-inst-op` so each sub-helper fits the 150-LOC fn cap. */
export function xaBeX64LowerInstOpLb(ins: unknown, ipos: unknown, airFn: unknown, ctx: unknown, st: unknown, opstr: unknown, c0: unknown, c2: unknown, args: unknown, dsts: unknown, dataMap: unknown, locMap: unknown, vmap: unknown, fr: unknown, valtbl: unknown, hasD0: unknown, d0: unknown, d0Ty: unknown, d0Xloc: unknown): unknown {
  if (al_equal(opstr, "l.bitcast")) {
    const hasTy = (pairp(args) && al_eq(xaAirVOpTag(head(args)), sym("imm-type")));
    const srcOp = (al_truthy(hasTy) ? nth(1n, args) : head(args));
    const dty = al_str(d0Ty);
    if ((al_equal(dty, "f64") &&
      (xaBeX64OpXmmId(d0Xloc) >= 0n) &&
      (al_eq(xaAirVOpTag(srcOp), sym("imm-i")) || al_eq(xaAirVOpTag(srcOp), sym("imm-f"))))) {
      const a1 = xaAirVOpArg1(srcOp);
      const bits = (al_eq(xaAirVOpTag(srcOp), sym("imm-f")) ? xaBeA64ImmFBits(a1) : a1);
      return xaBeX64EmitF64BitsXmm(bits, xaBeX64OpXmmId(d0Xloc), st);
    } else if ((al_equal(dty, "f32") && al_eq(xaAirVOpTag(srcOp), sym("imm-f")))) {
      const dx = xaBeX64OpXmmId(d0Xloc);
      const tx = ((dx >= 0n) ? dx : xaBeX64PickXmmTemp(null));
      const tmp0 = xaBeX64FrTmp0(fr);
      const s0 = ((dx < 0n) ? xaBeX64EmitXmmTmpSave(fr, 5n, tmp0, tx, st) : st);
      const s1 = (() => {
        const __th_1 = s0;
        const __th_2 = xaBeX64LoadOpXmmTyped(srcOp, "f32", tx, locMap, vmap, fr, dataMap, __th_1);
        return xaBeX64StoreXmm(d0Xloc, tx, fr, __th_2);
      })();
      if ((dx < 0n)) {
        return xaBeX64EmitXmmTmpRest(fr, tx, 5n, tmp0, s1);
      } else {
        return s1;
      }
    } else if (al_equal(dty, "i32")) {
      const s1 = xaBeX64MoveOpToXloc(d0Xloc, srcOp, locMap, vmap, fr, null, dataMap, st);
      const dg = xaBeX64OpGprId(d0Xloc);
      if ((dg >= 0n)) {
        return xaBeX64WrapRegWidth(dg, "i32", true, s1);
      } else {
        const __th_1 = s1;
        const __th_2 = xaBeX64LoadGpr(d0Xloc, 11n, __th_1);
        const __th_3 = xaBeX64WrapRegWidth(11n, "i32", true, __th_2);
        return xaBeX64StoreGpr(d0Xloc, 11n, __th_3);
      }
    } else {
      return xaBeX64MoveOpToXloc(d0Xloc, srcOp, locMap, vmap, fr, null, dataMap, st);
    }
  } else if (al_equal(opstr, "l.bswap")) {
    const rD = ((xaBeX64OpGprId(d0Xloc) >= 0n) ? xaBeX64OpGprId(d0Xloc) : 11n);
    const dty = al_str(d0Ty);
    if (al_equal(dty, "i8")) {
      const __th_1 = st;
      const __th_2 = xaBeX64LoadOpGpr(head(args), rD, locMap, vmap, fr, null, dataMap, __th_1);
      const __th_3 = xaBeX64WrapRegWidth(rD, "i8", true, __th_2);
      return xaBeX64StoreGpr(d0Xloc, rD, __th_3);
    } else if (al_equal(dty, "i16")) {
      const __th_1 = st;
      const __th_2 = xaBeX64LoadOpGpr(head(args), rD, locMap, vmap, fr, null, dataMap, __th_1);
      const __th_3 = xaBeX64Emit([138n, rD], __th_2);
      const __th_4 = xaBeX64Emit([35n, rD, 16n], __th_3);
      const __th_5 = xaBeX64WrapRegWidth(rD, "i16", true, __th_4);
      return xaBeX64StoreGpr(d0Xloc, rD, __th_5);
    } else if (al_equal(dty, "i32")) {
      const __th_1 = st;
      const __th_2 = xaBeX64LoadOpGpr(head(args), rD, locMap, vmap, fr, null, dataMap, __th_1);
      const __th_3 = xaBeX64Emit([138n, rD], __th_2);
      const __th_4 = xaBeX64WrapRegWidth(rD, "i32", true, __th_3);
      return xaBeX64StoreGpr(d0Xloc, rD, __th_4);
    } else {
      const __th_1 = st;
      const __th_2 = xaBeX64LoadOpGpr(head(args), rD, locMap, vmap, fr, null, dataMap, __th_1);
      const __th_3 = xaBeX64Emit([207n, rD], __th_2);
      return xaBeX64StoreGpr(d0Xloc, rD, __th_3);
    }
  } else {
    throw new Error(("Unsupported AIR-L instruction in xa_be_x64: " + opstr));
  }
}

/** `l.c*` dispatch arm extracted from `xa-be-x64-lower-inst-op` so each sub-helper fits the 150-LOC fn cap. */
export function xaBeX64LowerInstOpLc(ins: unknown, ipos: unknown, airFn: unknown, ctx: unknown, st: unknown, opstr: unknown, c0: unknown, c2: unknown, args: unknown, dsts: unknown, dataMap: unknown, locMap: unknown, vmap: unknown, fr: unknown, valtbl: unknown, hasD0: unknown, d0: unknown, d0Ty: unknown, d0Xloc: unknown): unknown {
  if (al_equal(opstr, "l.clo.self")) {
    return st;
  } else if (al_equal(opstr, "l.ctz")) {
    const rD = ((xaBeX64OpGprId(d0Xloc) >= 0n) ? xaBeX64OpGprId(d0Xloc) : 11n);
    const opA = head(args);
    const ag = (
      al_eq(xaAirVOpTag(opA), sym("var"))
        ? xaBeX64OpGprId(xaBeX64VregLoc(xaAirVOpArg1(opA), locMap, vmap, fr))
        : -1n
    );
    const srcR = ((ag >= 0n) ? ag : 11n);
    const lzeroR = xaBeX64NewLbl(".Lctz0_", st);
    const lzero = head(lzeroR);
    const ldnR = xaBeX64NewLbl(".Lctzd_", tail(lzeroR));
    const ldn = head(ldnR);
    const st0 = (
      (srcR === ag)
        ? tail(ldnR)
        : xaBeX64LoadOpGpr(opA, 11n, locMap, vmap, fr, null, dataMap, tail(ldnR))
    );
    if (al_truthy(xaBeX64NzCtzP(ctx, d0))) {
      const __th_1 = ((rD === srcR) ? st0 : xaBeX64Emit([163n, rD, rD], st0));
      const __th_2 = xaBeX64Emit([189n, rD, srcR], __th_1);
      return xaBeX64StoreGpr(d0Xloc, rD, __th_2);
    } else if (((!(rD === 11n)) && (!(srcR === 11n)))) {
      const __th_1 = st0;
      const __th_2 = xaBeX64Emit([4n, 11n, 64n], __th_1);
      const __th_3 = xaBeX64Emit([78n, rD, srcR], __th_2);
      const __th_4 = xaBeX64Emit([76n, "e", rD, 11n], __th_3);
      return xaBeX64StoreGpr(d0Xloc, rD, __th_4);
    } else if ((!(rD === 11n))) {
      const __th_1 = st0;
      const __th_2 = xaBeX64Emit([4n, rD, 64n], __th_1);
      const __th_3 = xaBeX64Emit([78n, 11n, 11n], __th_2);
      const __th_4 = xaBeX64Emit([76n, "ne", rD, 11n], __th_3);
      return xaBeX64StoreGpr(d0Xloc, rD, __th_4);
    } else {
      const __th_1 = st0;
      const __th_2 = xaBeX64Emit([28n, srcR, srcR], __th_1);
      const __th_3 = xaBeX64Emit([5n, "e", lzero], __th_2);
      const __th_4 = xaBeX64Emit([78n, rD, srcR], __th_3);
      const __th_5 = xaBeX64Emit([7n, ldn], __th_4);
      const __th_6 = xaBeX64Emit([0n, lzero], __th_5);
      const __th_7 = xaBeX64Emit([4n, rD, 64n], __th_6);
      const __th_8 = xaBeX64Emit([0n, ldn], __th_7);
      return xaBeX64StoreGpr(d0Xloc, rD, __th_8);
    }
  } else if (al_equal(opstr, "l.clz")) {
    return xaBeX64EmitClzClean(d0Xloc, head(args), locMap, vmap, fr, dataMap, st);
  } else if (al_equal(opstr, "l.cvt.i64.f64")) {
    const dx = xaBeX64OpGprId(d0Xloc);
    const rD = ((dx >= 0n) ? dx : 11n);
    const sx = xaBeX64VOpXid(head(args), locMap, vmap, fr);
    const tx = xaBeX64PickXmmTemp(null);
    const tmp0 = xaBeX64FrTmp0(fr);
    const s0 = (
      (sx >= 0n)
        ? xaBeX64Emit([93n, rD, sx], st)
        : (() => {
          const __th_1 = st;
          const __th_2 = xaBeX64EmitXmmTmpSave(fr, 5n, tmp0, tx, __th_1);
          const __th_3 = xaBeX64LoadOpXmm(head(args), tx, locMap, vmap, fr, dataMap, __th_2);
          const __th_4 = xaBeX64Emit([93n, rD, tx], __th_3);
          return xaBeX64EmitXmmTmpRest(fr, tx, 5n, tmp0, __th_4);
        })()
    );
    return xaBeX64StoreGpr(d0Xloc, rD, s0);
  } else if (al_equal(opstr, "l.cvt.f64.i64")) {
    const dx = xaBeX64OpXmmId(d0Xloc);
    const tx = ((dx >= 0n) ? dx : xaBeX64PickXmmTemp(null));
    const tmp0 = xaBeX64FrTmp0(fr);
    const s0 = ((dx < 0n) ? xaBeX64EmitXmmTmpSave(fr, 5n, tmp0, tx, st) : st);
    const s1 = (() => {
      const __th_1 = s0;
      const __th_2 = xaBeX64LoadOpGpr(head(args), 11n, locMap, vmap, fr, null, dataMap, __th_1);
      const __th_3 = xaBeX64Emit([92n, tx, 11n], __th_2);
      return xaBeX64StoreXmm(d0Xloc, tx, fr, __th_3);
    })();
    if ((dx < 0n)) {
      return xaBeX64EmitXmmTmpRest(fr, tx, 5n, tmp0, s1);
    } else {
      return s1;
    }
  } else if (al_equal(opstr, "l.cvt.f32.f64")) {
    const dx = xaBeX64OpXmmId(d0Xloc);
    const tx = ((dx >= 0n) ? dx : xaBeX64PickXmmTemp(null));
    const tmp0 = xaBeX64FrTmp0(fr);
    const s0 = ((dx < 0n) ? xaBeX64EmitXmmTmpSave(fr, 5n, tmp0, tx, st) : st);
    const s1 = (() => {
      const __th_1 = s0;
      const __th_2 = xaBeX64LoadOpXmm(head(args), tx, locMap, vmap, fr, dataMap, __th_1);
      const __th_3 = xaBeX64Emit([117n, tx, tx], __th_2);
      return xaBeX64StoreXmm(d0Xloc, tx, fr, __th_3);
    })();
    if ((dx < 0n)) {
      return xaBeX64EmitXmmTmpRest(fr, tx, 5n, tmp0, s1);
    } else {
      return s1;
    }
  } else if (al_equal(opstr, "l.cvt.f64.f32")) {
    const dx = xaBeX64OpXmmId(d0Xloc);
    const tx = ((dx >= 0n) ? dx : xaBeX64PickXmmTemp(null));
    const tmp0 = xaBeX64FrTmp0(fr);
    const s0 = ((dx < 0n) ? xaBeX64EmitXmmTmpSave(fr, 5n, tmp0, tx, st) : st);
    const s1 = (() => {
      const __th_1 = s0;
      const __th_2 = xaBeX64LoadOpXmm(head(args), tx, locMap, vmap, fr, dataMap, __th_1);
      const __th_3 = xaBeX64Emit([116n, tx, tx], __th_2);
      return xaBeX64StoreXmm(d0Xloc, tx, fr, __th_3);
    })();
    if ((dx < 0n)) {
      return xaBeX64EmitXmmTmpRest(fr, tx, 5n, tmp0, s1);
    } else {
      return s1;
    }
  } else if (al_equal(opstr, "l.cas")) {
    const hasTy = (pairp(args) && al_eq(xaAirVOpTag(head(args)), sym("imm-type")));
    const mty = (al_truthy(hasTy) ? al_str(xaAirVOpArg1(head(args))) : al_str(d0Ty));
    const rem = (al_truthy(hasTy) ? tail(args) : args);
    if ((al_equal(mty, "b1") ||
      al_equal(mty, "i8") ||
      al_equal(mty, "i16") ||
      al_equal(mty, "i32") ||
      al_equal(mty, "f32"))) {
      return xaBeX64EmitSub64Atomic("cas", mty, dsts, rem, locMap, vmap, fr, dataMap, st);
    } else {
      const s1 = xaBeX64EmitCas64Core(d0Xloc, nth(0n, rem), nth(1n, rem), nth(2n, rem), nth(3n, rem), locMap, vmap, fr, dataMap, st);
      if ((xaListLen(dsts) >= 2n)) {
        const d1Xloc = xaBeX64VregLoc(xaAirVDstName(nth(1n, dsts)), locMap, vmap, fr);
        const d1g = xaBeX64OpGprId(d1Xloc);
        if ((d1g >= 0n)) {
          const __th_1 = s1;
          const __th_2 = xaBeX64Emit([140n, "e", d1g], __th_1);
          return xaBeX64Emit([141n, d1g], __th_2);
        } else {
          const t0 = xaBeX64PickGprTemp([0n]);
          const tmp0 = xaBeX64FrTmp0(fr);
          const __th_1 = s1;
          const __th_2 = xaBeX64Emit([3n, 5n, tmp0, t0], __th_1);
          const __th_3 = xaBeX64Emit([140n, "e", t0], __th_2);
          const __th_4 = xaBeX64Emit([141n, t0], __th_3);
          const __th_5 = xaBeX64StoreGpr(d1Xloc, t0, __th_4);
          return xaBeX64Emit([2n, t0, 5n, tmp0], __th_5);
        }
      } else {
        return s1;
      }
    }
  } else if (al_equal(opstr, "l.cycles")) {
    const __th_1 = st;
    const __th_2 = xaBeX64Emit([68n], __th_1);
    const __th_3 = xaBeX64Emit([34n, 2n, 32n], __th_2);
    const __th_4 = xaBeX64Emit([25n, 0n, 2n], __th_3);
    return xaBeX64StoreGpr(d0Xloc, 0n, __th_4);
  } else if (al_equal(opstr, "l.cpu.has")) {
    return xaBeX64EmitCpuHas(d0Xloc, args, fr, st);
  } else {
    throw new Error(("Unsupported AIR-L instruction in xa_be_x64: " + opstr));
  }
}

/** `l.f*` dispatch arm extracted from `xa-be-x64-lower-inst-op` so each sub-helper fits the 150-LOC fn cap. */
export function xaBeX64LowerInstOpLf(ins: unknown, ipos: unknown, airFn: unknown, ctx: unknown, st: unknown, opstr: unknown, c0: unknown, c2: unknown, args: unknown, dsts: unknown, dataMap: unknown, locMap: unknown, vmap: unknown, fr: unknown, valtbl: unknown, hasD0: unknown, d0: unknown, d0Ty: unknown, d0Xloc: unknown): unknown {
  if (al_equal(opstr, "l.fix.word")) {
    if ((al_truthy(xaBeX64AttrFlagP(xaAirInstAttrs(ins), "tag0")) ||
      al_truthy(xaBeX64OpShl3P(head(args), airFn)))) {
      return xaBeX64MoveOpToXloc(d0Xloc, head(args), locMap, vmap, fr, null, dataMap, st);
    } else {
      const rD = ((xaBeX64OpGprId(d0Xloc) >= 0n) ? xaBeX64OpGprId(d0Xloc) : 11n);
      const __th_1 = st;
      const __th_2 = xaBeX64LoadOpGpr(head(args), rD, locMap, vmap, fr, null, dataMap, __th_1);
      const __th_3 = xaBeX64Emit([31n, rD, -8n], __th_2);
      return xaBeX64StoreGpr(d0Xloc, rD, __th_3);
    }
  } else if (al_equal(opstr, "l.fp.get")) {
    return xaBeX64StoreGpr(d0Xloc, 5n, st);
  } else if (al_equal(opstr, "l.fadd")) {
    const f32P = al_equal(al_str(d0Ty), "f32");
    return xaBeX64EmitXmmBinopEx((al_truthy(f32P) ? 118n : 86n), d0Xloc, nth(0n, args), nth(1n, args), locMap, vmap, fr, dataMap, st, (al_truthy(f32P) ? "f32" : "f64"), null, null);
  } else if (al_equal(opstr, "l.fsub")) {
    const f32P = al_equal(al_str(d0Ty), "f32");
    return xaBeX64EmitXmmBinopEx(87n, d0Xloc, nth(0n, args), nth(1n, args), locMap, vmap, fr, dataMap, st, (al_truthy(f32P) ? "f32" : "f64"), f32P, null);
  } else if (al_equal(opstr, "l.fmul")) {
    const f32P = al_equal(al_str(d0Ty), "f32");
    return xaBeX64EmitXmmBinopEx((al_truthy(f32P) ? 119n : 88n), d0Xloc, nth(0n, args), nth(1n, args), locMap, vmap, fr, dataMap, st, (al_truthy(f32P) ? "f32" : "f64"), null, null);
  } else if (al_equal(opstr, "l.fdiv")) {
    const f32P = al_equal(al_str(d0Ty), "f32");
    return xaBeX64EmitXmmBinopEx(89n, d0Xloc, nth(0n, args), nth(1n, args), locMap, vmap, fr, dataMap, st, (al_truthy(f32P) ? "f32" : "f64"), f32P, null);
  } else if (al_equal(opstr, "l.fsqrt")) {
    const f32P = al_equal(al_str(d0Ty), "f32");
    const ety = (al_truthy(f32P) ? "f32" : "f64");
    const dx = xaBeX64OpXmmId(d0Xloc);
    const tx = ((dx >= 0n) ? dx : xaBeX64PickXmmTemp(null));
    const tmp0 = xaBeX64FrTmp0(fr);
    const s0 = ((dx < 0n) ? xaBeX64EmitXmmTmpSave(fr, 5n, tmp0, tx, st) : st);
    const s1 = xaBeX64LoadOpXmmTyped(head(args), ety, tx, locMap, vmap, fr, dataMap, s0);
    const s2 = (al_truthy(f32P) ? xaBeX64Emit([116n, tx, tx], s1) : s1);
    const s3 = xaBeX64Emit([90n, tx, tx], s2);
    const s4 = (al_truthy(f32P) ? xaBeX64Emit([117n, tx, tx], s3) : s3);
    const s5 = xaBeX64StoreXmm(d0Xloc, tx, fr, s4);
    if ((dx < 0n)) {
      return xaBeX64EmitXmmTmpRest(fr, tx, 5n, tmp0, s5);
    } else {
      return s5;
    }
  } else if ((al_equal(opstr, "l.fma") || al_equal(opstr, "l.fmsub"))) {
    return xaBeX64LowerFmaOp(ins, opstr, ctx, st);
  } else if ((al_equal(opstr, "l.f16.widen") || al_equal(opstr, "l.f16.narrow"))) {
    return xaBeX64EmitF16(ins, d0Xloc, locMap, vmap, fr, dataMap, st);
  } else if (al_equal(opstr, "l.fcmp")) {
    return xaBeX64EmitFcmp(d0Xloc, args, valtbl, locMap, vmap, fr, dataMap, st);
  } else if ((al_equal(opstr, "l.fmin") || al_equal(opstr, "l.fmax"))) {
    return xaBeX64EmitFminmax(opstr, d0Xloc, args, locMap, vmap, fr, dataMap, st);
  } else if (al_equal(opstr, "l.fence")) {
    return xaBeX64EmitFence(ins, args, fr, st);
  } else {
    throw new Error(("Unsupported AIR-L instruction in xa_be_x64: " + opstr));
  }
}

/** `l.m*` dispatch arm extracted from `xa-be-x64-lower-inst-op` so each sub-helper fits the 150-LOC fn cap. */
export function xaBeX64LowerInstOpLm(ins: unknown, ipos: unknown, airFn: unknown, ctx: unknown, st: unknown, opstr: unknown, c0: unknown, c2: unknown, args: unknown, dsts: unknown, dataMap: unknown, locMap: unknown, vmap: unknown, fr: unknown, valtbl: unknown, hasD0: unknown, d0: unknown, d0Ty: unknown, d0Xloc: unknown): unknown {
  if (al_equal(opstr, "l.mul")) {
    return xaBeX64EmitAluGpr(
      37n,
      77n,
      d0Xloc,
      nth(0n, args),
      nth(1n, args),
      al_str(d0Ty),
      locMap,
      vmap,
      fr,
      dataMap,
      st
    );
  } else if (al_equal(opstr, "l.mul.ovf")) {
    const d1Xloc = xaBeX64VregLoc(xaAirVDstName(nth(1n, dsts)), locMap, vmap, fr);
    return xaBeX64EmitAluOvf(
      37n,
      "o",
      d0Xloc,
      d1Xloc,
      nth(0n, args),
      nth(1n, args),
      locMap,
      vmap,
      fr,
      dataMap,
      st
    );
  } else if (al_equal(opstr, "l.mulh")) {
    return xaBeX64EmitMulWide(64n, nth(0n, args), nth(1n, args), null, d0Xloc, locMap, vmap, fr, dataMap, st);
  } else if (al_equal(opstr, "l.memcpy")) {
    const lenOp = nth(2n, args);
    const immLenP = al_eq(xaAirVOpTag(lenOp), sym("imm-i"));
    const immN = (al_truthy(immLenP) ? xaAirVOpArg1(lenOp) : 0n);
    if ((al_truthy(immLenP) && (immN <= 0n))) {
      return st;
    } else if ((al_truthy(immLenP) && (immN <= 64n))) {
      const __th_1 = st;
      const __th_2 = xaBeX64EmitFixedArgsSetup(
        [nth(0n, args), nth(1n, args)],
        null,
        valtbl,
        locMap,
        vmap,
        fr,
        dataMap,
        __th_1
      );
      return xaBeX64EmitMemcpyImm(0n, immN, __th_2);
    } else {
      const lqR = xaBeX64NewLbl(".Lmcpq_", st);
      const lq = head(lqR);
      const lbR = xaBeX64NewLbl(".Lmcpb_", tail(lqR));
      const lb = head(lbR);
      const lbtR = xaBeX64NewLbl(".Lmcpt_", tail(lbR));
      const lbt = head(lbtR);
      const lrepR = xaBeX64NewLbl(".Lmcpr_", tail(lbtR));
      const lrep = head(lrepR);
      const ldnR = xaBeX64NewLbl(".Lmcdn_", tail(lrepR));
      const ldn = head(ldnR);
      const __th_1 = tail(ldnR);
      const __th_2 = xaBeX64EmitFixedArgsSetup(args, null, valtbl, locMap, vmap, fr, dataMap, __th_1);
      const __th_3 = xaBeX64Emit([28n, 2n, 2n], __th_2);
      const __th_4 = xaBeX64Emit([5n, "le", ldn], __th_3);
      const __th_5 = xaBeX64Emit([1n, 1n, 2n], __th_4);
      const __th_6 = xaBeX64Emit([10n, 1n, 64n], __th_5);
      const __th_7 = xaBeX64Emit([5n, "ae", lrep], __th_6);
      const __th_8 = xaBeX64Emit([35n, 1n, 3n], __th_7);
      const __th_9 = xaBeX64Emit([5n, "e", lbt], __th_8);
      const __th_10 = xaBeX64Emit([0n, lq], __th_9);
      const __th_11 = xaBeX64Emit([2n, 11n, 6n, 0n], __th_10);
      const __th_12 = xaBeX64Emit([3n, 7n, 0n, 11n], __th_11);
      const __th_13 = xaBeX64Emit([11n, 6n, 8n], __th_12);
      const __th_14 = xaBeX64Emit([11n, 7n, 8n], __th_13);
      const __th_15 = xaBeX64Emit([12n, 1n, 1n], __th_14);
      const __th_16 = xaBeX64Emit([5n, "ne", lq], __th_15);
      const __th_17 = xaBeX64Emit([0n, lbt], __th_16);
      const __th_18 = xaBeX64Emit([31n, 2n, 7n], __th_17);
      const __th_19 = xaBeX64Emit([5n, "e", ldn], __th_18);
      const __th_20 = xaBeX64Emit([0n, lb], __th_19);
      const __th_21 = xaBeX64Emit([38n, 11n, 6n, 0n], __th_20);
      const __th_22 = xaBeX64Emit([39n, 7n, 0n, 11n], __th_21);
      const __th_23 = xaBeX64Emit([11n, 6n, 1n], __th_22);
      const __th_24 = xaBeX64Emit([11n, 7n, 1n], __th_23);
      const __th_25 = xaBeX64Emit([12n, 2n, 1n], __th_24);
      const __th_26 = xaBeX64Emit([5n, "ne", lb], __th_25);
      const __th_27 = xaBeX64Emit([7n, ldn], __th_26);
      const __th_28 = xaBeX64Emit([0n, lrep], __th_27);
      const __th_29 = xaBeX64Emit([35n, 1n, 3n], __th_28);
      const __th_30 = xaBeX64Emit([55n], __th_29);
      const __th_31 = xaBeX64Emit([31n, 2n, 7n], __th_30);
      const __th_32 = xaBeX64Emit([5n, "e", ldn], __th_31);
      const __th_33 = xaBeX64Emit([1n, 1n, 2n], __th_32);
      const __th_34 = xaBeX64Emit([54n], __th_33);
      return xaBeX64Emit([0n, ldn], __th_34);
    }
  } else if (al_equal(opstr, "l.memset")) {
    const lqwR = xaBeX64NewLbl(".Lmsqw_", st);
    const lqw = head(lqwR);
    const ltlR = xaBeX64NewLbl(".Lmstl_", tail(lqwR));
    const ltl = head(ltlR);
    const lbR = xaBeX64NewLbl(".Lmset_", tail(ltlR));
    const lb = head(lbR);
    const lrepR = xaBeX64NewLbl(".Lmsr_", tail(lbR));
    const lrep = head(lrepR);
    const ldnR = xaBeX64NewLbl(".Lmsdn_", tail(lrepR));
    const ldn = head(ldnR);
    const __th_1 = tail(ldnR);
    const __th_2 = xaBeX64EmitFixedArgsSetup(args, null, valtbl, locMap, vmap, fr, dataMap, __th_1);
    const __th_3 = xaBeX64Emit([28n, 2n, 2n], __th_2);
    const __th_4 = xaBeX64Emit([5n, "le", ldn], __th_3);
    const __th_5 = xaBeX64Emit([10n, 2n, 8n], __th_4);
    const __th_6 = xaBeX64Emit([5n, "l", ltl], __th_5);
    const __th_7 = xaBeX64Emit([31n, 6n, 255n], __th_6);
    const __th_8 = xaBeX64Emit([4n, 0n, 72340172838076673n], __th_7);
    const __th_9 = xaBeX64Emit([37n, 0n, 6n], __th_8);
    const __th_10 = xaBeX64Emit([10n, 2n, 64n], __th_9);
    const __th_11 = xaBeX64Emit([5n, "ae", lrep], __th_10);
    const __th_12 = xaBeX64Emit([0n, lqw], __th_11);
    const __th_13 = xaBeX64Emit([3n, 7n, 0n, 0n], __th_12);
    const __th_14 = xaBeX64Emit([11n, 7n, 8n], __th_13);
    const __th_15 = xaBeX64Emit([12n, 2n, 8n], __th_14);
    const __th_16 = xaBeX64Emit([10n, 2n, 8n], __th_15);
    const __th_17 = xaBeX64Emit([5n, "ge", lqw], __th_16);
    const __th_18 = xaBeX64Emit([0n, ltl], __th_17);
    const __th_19 = xaBeX64Emit([28n, 2n, 2n], __th_18);
    const __th_20 = xaBeX64Emit([5n, "e", ldn], __th_19);
    const __th_21 = xaBeX64Emit([0n, lb], __th_20);
    const __th_22 = xaBeX64Emit([39n, 7n, 0n, 6n], __th_21);
    const __th_23 = xaBeX64Emit([11n, 7n, 1n], __th_22);
    const __th_24 = xaBeX64Emit([12n, 2n, 1n], __th_23);
    const __th_25 = xaBeX64Emit([5n, "ne", lb], __th_24);
    const __th_26 = xaBeX64Emit([7n, ldn], __th_25);
    const __th_27 = xaBeX64Emit([0n, lrep], __th_26);
    const __th_28 = xaBeX64Emit([1n, 1n, 2n], __th_27);
    const __th_29 = xaBeX64Emit([35n, 1n, 3n], __th_28);
    const __th_30 = xaBeX64Emit([244n], __th_29);
    const __th_31 = xaBeX64Emit([31n, 2n, 7n], __th_30);
    const __th_32 = xaBeX64Emit([5n, "e", ldn], __th_31);
    const __th_33 = xaBeX64Emit([1n, 1n, 2n], __th_32);
    const __th_34 = xaBeX64Emit([243n], __th_33);
    return xaBeX64Emit([0n, ldn], __th_34);
  } else {
    throw new Error(("Unsupported AIR-L instruction in xa_be_x64: " + opstr));
  }
}

/** `l.x*` dispatch arm extracted from `xa-be-x64-lower-inst-op` so each sub-helper fits the 150-LOC fn cap. */
export function xaBeX64LowerInstOpLx(ins: unknown, ipos: unknown, airFn: unknown, ctx: unknown, st: unknown, opstr: unknown, c0: unknown, c2: unknown, args: unknown, dsts: unknown, dataMap: unknown, locMap: unknown, vmap: unknown, fr: unknown, valtbl: unknown, hasD0: unknown, d0: unknown, d0Ty: unknown, d0Xloc: unknown): unknown {
  if (al_equal(opstr, "l.xor")) {
    return xaBeX64EmitAluGpr(
      27n,
      33n,
      d0Xloc,
      nth(0n, args),
      nth(1n, args),
      al_str(d0Ty),
      locMap,
      vmap,
      fr,
      dataMap,
      st
    );
  } else if ((al_equal(opstr, "l.xchg") || al_equal(opstr, "l.xadd"))) {
    const hasTy = (pairp(args) && al_eq(xaAirVOpTag(head(args)), sym("imm-type")));
    const mty = (al_truthy(hasTy) ? al_str(xaAirVOpArg1(head(args))) : al_str(d0Ty));
    const rem = (al_truthy(hasTy) ? tail(args) : args);
    if ((al_equal(mty, "b1") ||
      al_equal(mty, "i8") ||
      al_equal(mty, "i16") ||
      al_equal(mty, "i32") ||
      al_equal(mty, "f32"))) {
      return xaBeX64EmitSub64Atomic((al_equal(opstr, "l.xchg") ? "xchg" : "xadd"), mty, dsts, rem, locMap, vmap, fr, dataMap, st);
    } else {
      const opBase = nth(0n, rem);
      const opOff = nth(1n, rem);
      const opVal = nth(2n, rem);
      const dg = xaBeX64OpGprId(d0Xloc);
      const t0 = ((dg >= 0n) ? dg : xaBeX64PickGprTemp(null));
      const tmp0 = xaBeX64FrTmp0(fr);
      const lckOp = (al_equal(opstr, "l.xchg") ? 73n : 72n);
      const s0 = ((dg < 0n) ? xaBeX64Emit([3n, 5n, tmp0, t0], st) : st);
      const s1 = (() => {
        const __th_1 = s0;
        const __th_2 = xaBeX64EmitAddrAdd(11n, opBase, opOff, locMap, vmap, fr, dataMap, __th_1);
        const __th_3 = xaBeX64LoadOpGpr(opVal, t0, locMap, vmap, fr, null, dataMap, __th_2);
        const __th_4 = xaBeX64Emit([lckOp, 11n, 0n, t0], __th_3);
        return xaBeX64StoreGpr(d0Xloc, t0, __th_4);
      })();
      if ((dg < 0n)) {
        return xaBeX64Emit([2n, t0, 5n, tmp0], s1);
      } else {
        return s1;
      }
    }
  } else {
    throw new Error(("Unsupported AIR-L instruction in xa_be_x64: " + opstr));
  }
}

/** `l.z*` dispatch arm extracted from `xa-be-x64-lower-inst-op` so each sub-helper fits the 150-LOC fn cap. */
export function xaBeX64LowerInstOpLz(ins: unknown, ipos: unknown, airFn: unknown, ctx: unknown, st: unknown, opstr: unknown, c0: unknown, c2: unknown, args: unknown, dsts: unknown, dataMap: unknown, locMap: unknown, vmap: unknown, fr: unknown, valtbl: unknown, hasD0: unknown, d0: unknown, d0Ty: unknown, d0Xloc: unknown): unknown {
  if (al_equal(opstr, "l.zext")) {
    const hasTy = (pairp(args) && al_eq(xaAirVOpTag(head(args)), sym("imm-type")));
    const srcOp = (al_truthy(hasTy) ? nth(1n, args) : head(args));
    const sty = al_str(xaAirVOpType(srcOp, valtbl));
    const rD = ((xaBeX64OpGprId(d0Xloc) >= 0n) ? xaBeX64OpGprId(d0Xloc) : 11n);
    const st1 = xaBeX64LoadOpGpr(srcOp, rD, locMap, vmap, fr, null, dataMap, st);
    const __th_1 = ((!(al_equal(sty, "b1"))) ? xaBeX64WrapRegWidth(rD, sty, null, st1) : (al_truthy(xaAirOptLCmpResultP(srcOp, valtbl)) ? st1 : xaBeX64Emit([31n, rD, 1n], st1)));
    const __th_2 = xaBeX64WrapRegWidth(rD, al_str(d0Ty), true, __th_1);
    return xaBeX64StoreGpr(d0Xloc, rD, __th_2);
  } else {
    throw new Error(("Unsupported AIR-L instruction in xa_be_x64: " + opstr));
  }
}

/** `l.u*` dispatch arm extracted from `xa-be-x64-lower-inst-op` so each sub-helper fits the 150-LOC fn cap. */
export function xaBeX64LowerInstOpLu(ins: unknown, ipos: unknown, airFn: unknown, ctx: unknown, st: unknown, opstr: unknown, c0: unknown, c2: unknown, args: unknown, dsts: unknown, dataMap: unknown, locMap: unknown, vmap: unknown, fr: unknown, valtbl: unknown, hasD0: unknown, d0: unknown, d0Ty: unknown, d0Xloc: unknown): unknown {
  if (al_equal(opstr, "l.ult")) {
    return xaBeX64EmitCmpB1("b", d0Xloc, nth(0n, args), nth(1n, args), locMap, vmap, fr, dataMap, st);
  } else if (al_equal(opstr, "l.ule")) {
    return xaBeX64EmitCmpB1("be", d0Xloc, nth(0n, args), nth(1n, args), locMap, vmap, fr, dataMap, st);
  } else if (al_equal(opstr, "l.ugt")) {
    return xaBeX64EmitCmpB1("a", d0Xloc, nth(0n, args), nth(1n, args), locMap, vmap, fr, dataMap, st);
  } else if (al_equal(opstr, "l.uge")) {
    return xaBeX64EmitCmpB1("ae", d0Xloc, nth(0n, args), nth(1n, args), locMap, vmap, fr, dataMap, st);
  } else if ((al_equal(opstr, "l.udiv") || al_equal(opstr, "l.urem"))) {
    return xaBeX64EmitDivrem(
      opstr,
      d0Ty,
      d0Xloc,
      nth(0n, args),
      nth(1n, args),
      xaAirInstAttrs(ins),
      locMap,
      vmap,
      fr,
      dataMap,
      st
    );
  } else if (al_equal(opstr, "l.umulh")) {
    return xaBeX64EmitMulWide(63n, nth(0n, args), nth(1n, args), null, d0Xloc, locMap, vmap, fr, dataMap, st);
  } else {
    throw new Error(("Unsupported AIR-L instruction in xa_be_x64: " + opstr));
  }
}

/** Signed x86-64 idiv body with INT64_MIN/-1 guard (skipped only for i64 with a non-INT64_MIN normalized immediate). */
export function xaBeX64EmitDivremSigned(remP: unknown, wty: unknown, dstXloc: unknown, opA: unknown, st1: unknown): unknown {
  const resR = (al_truthy(remP) ? 2n : 0n);
  const noMinOvf = (
    al_equal(wty, "i64") &&
    (
      al_eq(xaAirVOpTag(opA), sym("imm-i")) &&
      (
        numberp(xaAirVOpArg1(opA)) &&
        (
          al_bool((!f64p(xaAirVOpArg1(opA)))) &&
          al_bool((!(xaAirOptKbWrap(xaAirVOpArg1(opA)) === -9223372036854775808n)))
        )
      )
    )
  );
  const st2 = (
    al_truthy(noMinOvf)
      ? (() => {
        const __th_1 = st1;
        const __th_2 = xaBeX64Emit([52n], __th_1);
        const __th_3 = xaBeX64Emit([66n, 11n], __th_2);
        return xaBeX64WrapRegWidth(resR, wty, true, __th_3);
      })()
      : (() => {
        const l1 = xaBeX64NewLbl(".Ldivok_", st1);
        const lok = head(l1);
        const l2 = xaBeX64NewLbl(".Ldivdn_", tail(l1));
        const ldn = head(l2);
        const __th_1 = tail(l2);
        const __th_2 = xaBeX64Emit([10n, 11n, -1n], __th_1);
        const __th_3 = xaBeX64Emit([5n, "ne", lok], __th_2);
        const __th_4 = xaBeX64Emit([4n, 2n, -9223372036854775808n], __th_3);
        const __th_5 = xaBeX64Emit([22n, 0n, 2n], __th_4);
        const __th_6 = xaBeX64Emit([5n, "ne", lok], __th_5);
        const __th_7 = xaBeX64Emit([4n, resR, (al_truthy(remP) ? 0n : -9223372036854775808n)], __th_6);
        const __th_8 = xaBeX64Emit([7n, ldn], __th_7);
        const __th_9 = xaBeX64Emit([0n, lok], __th_8);
        const __th_10 = xaBeX64Emit([52n], __th_9);
        const __th_11 = xaBeX64Emit([66n, 11n], __th_10);
        const __th_12 = xaBeX64Emit([0n, ldn], __th_11);
        return xaBeX64WrapRegWidth(resR, wty, true, __th_12);
      })()
  );
  return xaBeX64StoreGpr(dstXloc, resR, st2);
}

/** `l.p*` dispatch arm extracted from `xa-be-x64-lower-inst-op` so each sub-helper fits the 150-LOC fn cap. */
export function xaBeX64LowerInstOpLp(ins: unknown, ipos: unknown, airFn: unknown, ctx: unknown, st: unknown, opstr: unknown, c0: unknown, c2: unknown, args: unknown, dsts: unknown, dataMap: unknown, locMap: unknown, vmap: unknown, fr: unknown, valtbl: unknown, hasD0: unknown, d0: unknown, d0Ty: unknown, d0Xloc: unknown): unknown {
  if (al_equal(opstr, "l.ptr.add")) {
    return xaBeX64EmitAluGpr(
      23n,
      11n,
      d0Xloc,
      nth(0n, args),
      nth(1n, args),
      "i64",
      locMap,
      vmap,
      fr,
      dataMap,
      st
    );
  } else if (al_equal(opstr, "l.ptr.to.i64")) {
    return xaBeX64MoveOpToXloc(d0Xloc, head(args), locMap, vmap, fr, null, dataMap, st);
  } else if (al_equal(opstr, "l.popcnt")) {
    const rD = ((xaBeX64OpGprId(d0Xloc) >= 0n) ? xaBeX64OpGprId(d0Xloc) : 11n);
    const dty = al_str(d0Ty);
    const opA = head(args);
    const ag = (
      (al_truthy(xaBeX64W64P(dty)) && al_eq(xaAirVOpTag(opA), sym("var")))
        ? xaBeX64OpGprId(xaBeX64VregLoc(xaAirVOpArg1(opA), locMap, vmap, fr))
        : -1n
    );
    if ((ag >= 0n)) {
      const __th_1 = st;
      const __th_2 = xaBeX64Emit([69n, rD, ag], __th_1);
      return xaBeX64StoreGpr(d0Xloc, rD, __th_2);
    } else {
      const s0 = xaBeX64LoadOpGpr(opA, 11n, locMap, vmap, fr, null, dataMap, st);
      const s1 = (al_equal(dty, "i8") ? xaBeX64Emit([31n, 11n, 255n], s0) : (al_equal(dty, "i16") ? xaBeX64Emit([31n, 11n, 65535n], s0) : (al_equal(dty, "i32") ? xaBeX64Emit([56n, 11n, 11n], s0) : s0)));
      const __th_1 = s1;
      const __th_2 = xaBeX64Emit([69n, rD, 11n], __th_1);
      return xaBeX64StoreGpr(d0Xloc, rD, __th_2);
    }
  } else {
    throw new Error(("Unsupported AIR-L instruction in xa_be_x64: " + opstr));
  }
}

/** `l.n*` dispatch arm extracted from `xa-be-x64-lower-inst-op` so each sub-helper fits the 150-LOC fn cap. */
export function xaBeX64LowerInstOpLn(ins: unknown, ipos: unknown, airFn: unknown, ctx: unknown, st: unknown, opstr: unknown, c0: unknown, c2: unknown, args: unknown, dsts: unknown, dataMap: unknown, locMap: unknown, vmap: unknown, fr: unknown, valtbl: unknown, hasD0: unknown, d0: unknown, d0Ty: unknown, d0Xloc: unknown): unknown {
  if (al_equal(opstr, "l.ne")) {
    return xaBeX64EmitCmpB1("ne", d0Xloc, nth(0n, args), nth(1n, args), locMap, vmap, fr, dataMap, st);
  } else if (al_equal(opstr, "l.not")) {
    const rD = ((xaBeX64OpGprId(d0Xloc) >= 0n) ? xaBeX64OpGprId(d0Xloc) : 11n);
    const __th_1 = st;
    const __th_2 = xaBeX64LoadOpGpr(head(args), rD, locMap, vmap, fr, null, dataMap, __th_1);
    const __th_3 = xaBeX64Emit([62n, rD], __th_2);
    const __th_4 = xaBeX64WrapRegWidth(rD, al_str(d0Ty), true, __th_3);
    return xaBeX64StoreGpr(d0Xloc, rD, __th_4);
  } else if (al_equal(opstr, "l.neg")) {
    const rD = ((xaBeX64OpGprId(d0Xloc) >= 0n) ? xaBeX64OpGprId(d0Xloc) : 11n);
    const __th_1 = st;
    const __th_2 = xaBeX64LoadOpGpr(head(args), rD, locMap, vmap, fr, null, dataMap, __th_1);
    const __th_3 = xaBeX64Emit([61n, rD], __th_2);
    const __th_4 = xaBeX64WrapRegWidth(rD, al_str(d0Ty), true, __th_3);
    return xaBeX64StoreGpr(d0Xloc, rD, __th_4);
  } else {
    throw new Error(("Unsupported AIR-L instruction in xa_be_x64: " + opstr));
  }
}

/** `l.t*` dispatch arm extracted from `xa-be-x64-lower-inst-op` so each sub-helper fits the 150-LOC fn cap. */
export function xaBeX64LowerInstOpLt(ins: unknown, ipos: unknown, airFn: unknown, ctx: unknown, st: unknown, opstr: unknown, c0: unknown, c2: unknown, args: unknown, dsts: unknown, dataMap: unknown, locMap: unknown, vmap: unknown, fr: unknown, valtbl: unknown, hasD0: unknown, d0: unknown, d0Ty: unknown, d0Xloc: unknown): unknown {
  if (al_equal(opstr, "l.tag")) {
    const opA = nth(0n, args);
    const tg = xaAirVOpArg1(nth(1n, args));
    const dg = xaBeX64OpGprId(d0Xloc);
    const rD = ((dg >= 0n) ? dg : 11n);
    const ag = (
      al_eq(xaAirVOpTag(opA), sym("var"))
        ? xaBeX64OpGprId(xaBeX64VregLoc(xaAirVOpArg1(opA), locMap, vmap, fr))
        : -1n
    );
    if ((tg === 0n)) {
      return xaBeX64MoveOpToXloc(d0Xloc, opA, locMap, vmap, fr, null, dataMap, st);
    } else if (((ag >= 0n) && (!(rD === ag)) && al_truthy(xaBeX64I32Fits(tg)))) {
      const __th_1 = st;
      const __th_2 = xaBeX64Emit([14n, rD, ag, tg], __th_1);
      return xaBeX64StoreGpr(d0Xloc, rD, __th_2);
    } else {
      const __th_1 = st;
      const __th_2 = xaBeX64LoadOpGpr(opA, rD, locMap, vmap, fr, null, dataMap, __th_1);
      const __th_3 = xaBeX64Emit([11n, rD, tg], __th_2);
      return xaBeX64StoreGpr(d0Xloc, rD, __th_3);
    }
  } else if (al_equal(opstr, "l.tc.load")) {
    return xaBeX64EmitTcLoad(d0Xloc, args, d0Ty, locMap, vmap, fr, dataMap, st);
  } else if (al_equal(opstr, "l.tc.store")) {
    return xaBeX64EmitTcStore(args, locMap, vmap, fr, dataMap, st);
  } else if (al_equal(opstr, "l.trunc")) {
    const hasTy = (pairp(args) && al_eq(xaAirVOpTag(head(args)), sym("imm-type")));
    const srcOp = (al_truthy(hasTy) ? nth(1n, args) : head(args));
    const rD = ((xaBeX64OpGprId(d0Xloc) >= 0n) ? xaBeX64OpGprId(d0Xloc) : 11n);
    if (al_eq(xaAirVOpTag(srcOp), sym("imm-i"))) {
      const __th_1 = st;
      const __th_2 = xaBeX64Emit([4n, rD, xaBeX64FoldTruncImm(xaAirVOpArg1(srcOp), al_str(d0Ty))], __th_1);
      return xaBeX64StoreGpr(d0Xloc, rD, __th_2);
    } else {
      const __th_1 = st;
      const __th_2 = xaBeX64LoadOpGpr(srcOp, rD, locMap, vmap, fr, null, dataMap, __th_1);
      const __th_3 = xaBeX64WrapRegWidth(rD, al_str(d0Ty), true, __th_2);
      return xaBeX64StoreGpr(d0Xloc, rD, __th_3);
    }
  } else {
    throw new Error(("Unsupported AIR-L instruction in xa_be_x64: " + opstr));
  }
}

/** `l.s*` dispatch arm extracted from `xa-be-x64-lower-inst-op` so each sub-helper fits the 150-LOC fn cap. */
export function xaBeX64LowerInstOpLs(ins: unknown, ipos: unknown, airFn: unknown, ctx: unknown, st: unknown, opstr: unknown, c0: unknown, c2: unknown, args: unknown, dsts: unknown, dataMap: unknown, locMap: unknown, vmap: unknown, fr: unknown, valtbl: unknown, hasD0: unknown, d0: unknown, d0Ty: unknown, d0Xloc: unknown): unknown {
  if ((al_equal(opstr, "l.store") || al_equal(opstr, "l.store.vol"))) {
    return xaBeX64EmitStore(args, null, locMap, vmap, fr, dataMap, st);
  } else if (al_equal(opstr, "l.sub")) {
    return xaBeX64EmitAluGpr(
      24n,
      12n,
      d0Xloc,
      nth(0n, args),
      nth(1n, args),
      al_str(d0Ty),
      locMap,
      vmap,
      fr,
      dataMap,
      st
    );
  } else if (al_equal(opstr, "l.shl")) {
    return xaBeX64EmitShift(
      34n,
      57n,
      "shl",
      al_str(d0Ty),
      d0Xloc,
      nth(0n, args),
      nth(1n, args),
      locMap,
      vmap,
      fr,
      dataMap,
      st
    );
  } else if (al_equal(opstr, "l.shr")) {
    return xaBeX64EmitShift(
      35n,
      58n,
      "shr",
      al_str(d0Ty),
      d0Xloc,
      nth(0n, args),
      nth(1n, args),
      locMap,
      vmap,
      fr,
      dataMap,
      st
    );
  } else if (al_equal(opstr, "l.sar")) {
    return xaBeX64EmitShift(
      36n,
      67n,
      "sar",
      al_str(d0Ty),
      d0Xloc,
      nth(0n, args),
      nth(1n, args),
      locMap,
      vmap,
      fr,
      dataMap,
      st
    );
  } else if (al_equal(opstr, "l.storex")) {
    return xaBeX64EmitStorex(args, valtbl, locMap, vmap, fr, dataMap, st);
  } else if (al_equal(opstr, "l.store.wb")) {
    return xaBeX64EmitStoreWb(args, locMap, vmap, fr, dataMap, st);
  } else if (al_equal(opstr, "l.select")) {
    return xaBeX64EmitSelect(d0Xloc, nth(0n, args), nth(1n, args), nth(2n, args), locMap, vmap, fr, dataMap, st);
  } else if (al_equal(opstr, "l.sym.addr")) {
    const lbl = al_str(xaAirVOpArg1(nth(0n, args)));
    const dg = xaBeX64OpGprId(d0Xloc);
    const rD = ((dg >= 0n) ? dg : 11n);
    const __th_1 = st;
    const __th_2 = xaBeX64Emit([15n, rD, lbl], __th_1);
    return xaBeX64StoreGpr(d0Xloc, rD, __th_2);
  } else if (al_equal(opstr, "l.sext")) {
    const hasTy = (pairp(args) && al_eq(xaAirVOpTag(head(args)), sym("imm-type")));
    const srcOp = (al_truthy(hasTy) ? nth(1n, args) : head(args));
    const sty = al_str(xaAirVOpType(srcOp, valtbl));
    const w = (al_equal(sty, "i8") ? 8n : (al_equal(sty, "i16") ? 16n : (al_equal(sty, "i32") ? 32n : 0n)));
    const dg = xaBeX64OpGprId(d0Xloc);
    const rD = ((dg >= 0n) ? dg : 11n);
    const sg = (
      al_eq(xaAirVOpTag(srcOp), sym("var"))
        ? xaBeX64OpGprId(xaBeX64VregLoc(xaAirVOpArg1(srcOp), locMap, vmap, fr))
        : -1n
    );
    if ((w > 0n)) {
      if ((sg >= 0n)) {
        const __th_1 = st;
        const __th_2 = xaBeX64Emit([145n, w, rD, sg], __th_1);
        return xaBeX64StoreGpr(d0Xloc, rD, __th_2);
      } else {
        const __th_1 = st;
        const __th_2 = xaBeX64LoadOpGpr(srcOp, rD, locMap, vmap, fr, null, dataMap, __th_1);
        const __th_3 = xaBeX64Emit([145n, w, rD, rD], __th_2);
        return xaBeX64StoreGpr(d0Xloc, rD, __th_3);
      }
    } else {
      return xaBeX64MoveOpToXloc(d0Xloc, srcOp, locMap, vmap, fr, null, dataMap, st);
    }
  } else if ((al_equal(opstr, "l.sub.ovf") || al_equal(opstr, "l.sub.c"))) {
    const d1Xloc = xaBeX64VregLoc(xaAirVDstName(nth(1n, dsts)), locMap, vmap, fr);
    return xaBeX64EmitAluOvf(
      24n,
      (al_equal(opstr, "l.sub.c") ? "b" : "o"),
      d0Xloc,
      d1Xloc,
      nth(0n, args),
      nth(1n, args),
      locMap,
      vmap,
      fr,
      dataMap,
      st
    );
  } else if ((al_equal(opstr, "l.sdiv") || al_equal(opstr, "l.srem"))) {
    return xaBeX64EmitDivrem(
      opstr,
      d0Ty,
      d0Xloc,
      nth(0n, args),
      nth(1n, args),
      xaAirInstAttrs(ins),
      locMap,
      vmap,
      fr,
      dataMap,
      st
    );
  } else if ((al_equal(opstr, "l.store.rel") || al_equal(opstr, "l.store.sc"))) {
    const hasTy = (pairp(args) && al_eq(xaAirVOpTag(head(args)), sym("imm-type")));
    const mty = (al_truthy(hasTy) ? al_str(xaAirVOpArg1(head(args))) : "i64");
    const rem = (al_truthy(hasTy) ? tail(args) : args);
    if (al_equal(mty, "i16")) {
      return xaBeX64EmitSub64Atomic("store", "i16", null, rem, locMap, vmap, fr, dataMap, st);
    } else {
      return xaBeX64EmitStore(args, al_equal(opstr, "l.store.sc"), locMap, vmap, fr, dataMap, st);
    }
  } else if (al_equal(opstr, "l.sys")) {
    const sysRegs = ["rax", "rdi", "rsi", "rdx", "r10", "r8", "r9"];
    const a0 = head(args);
    const sysArgs = (
      al_eq(xaAirVOpTag(a0), sym("imm-sym"))
        ? (() => {
          const sname = stringDowncase(xaAirVOpArg1(a0));
          const snum = xaBeX64SysNum(sname);
          if ((snum === null)) {
            throw new Error(("Unknown Linux x86-64 syscall name in l.sys: " + sname));
          } else {
            return cons([sym("imm-i"), snum], tail(args));
          }
        })()
        : args
    );
    const sp = xaBeX64MvRegPairsTyped(sysArgs, sysRegs, null, locMap, vmap, null, null);
    const movs = ((head(sp) === null) ? null : xaAirRaResolveParcopy(head(sp), "r11"));
    const __th_1 = (
      (pairp(movs) && al_eq(head(movs), sym("err")))
        ? (() => { throw new Error(("Syscall parcopy error: " + nth(1n, movs))); })()
        : xaBeX64EmitParcopyMovs(movs, fr, st)
    );
    const __th_2 = xaBeX64LoadImmTypedArgs(tail(sp), locMap, vmap, fr, dataMap, __th_1);
    const __th_3 = xaBeX64Emit([53n], __th_2);
    return xaBeX64StoreGpr(d0Xloc, 0n, __th_3);
  } else if (al_equal(opstr, "l.spin-hint")) {
    return xaBeX64Emit([75n], st);
  } else {
    throw new Error(("Unsupported AIR-L instruction in xa_be_x64: " + opstr));
  }
}

/** `l.a*` dispatch arm extracted from `xa-be-x64-lower-inst-op` so each sub-helper fits the 150-LOC fn cap. */
export function xaBeX64LowerInstOpLa(ins: unknown, ipos: unknown, airFn: unknown, ctx: unknown, st: unknown, opstr: unknown, c0: unknown, c2: unknown, args: unknown, dsts: unknown, dataMap: unknown, locMap: unknown, vmap: unknown, fr: unknown, valtbl: unknown, hasD0: unknown, d0: unknown, d0Ty: unknown, d0Xloc: unknown): unknown {
  if (al_equal(opstr, "l.add")) {
    return xaBeX64EmitAluGpr(
      23n,
      11n,
      d0Xloc,
      nth(0n, args),
      nth(1n, args),
      al_str(d0Ty),
      locMap,
      vmap,
      fr,
      dataMap,
      st
    );
  } else if (al_equal(opstr, "l.and")) {
    return xaBeX64EmitAluGpr(
      26n,
      31n,
      d0Xloc,
      nth(0n, args),
      nth(1n, args),
      al_str(d0Ty),
      locMap,
      vmap,
      fr,
      dataMap,
      st
    );
  } else if (al_equal(opstr, "l.alloc")) {
    return xaBeX64EmitAlloc(
      d0Xloc,
      args,
      xaAirInstAttrs(ins),
      null,
      valtbl,
      locMap,
      vmap,
      fr,
      dataMap,
      xaBeX64CspSaves(ctx, ipos),
      st
    );
  } else if (al_equal(opstr, "l.addr")) {
    const rD = ((xaBeX64OpGprId(d0Xloc) >= 0n) ? xaBeX64OpGprId(d0Xloc) : 11n);
    const __th_1 = st;
    const __th_2 = xaBeX64LoadOpGpr(nth(0n, args), rD, locMap, vmap, fr, null, dataMap, __th_1);
    const __th_3 = xaBeX64Emit([31n, rD, -8n], __th_2);
    return xaBeX64StoreGpr(d0Xloc, rD, __th_3);
  } else if ((al_equal(opstr, "l.add.ovf") || al_equal(opstr, "l.add.c"))) {
    const d1Xloc = xaBeX64VregLoc(xaAirVDstName(nth(1n, dsts)), locMap, vmap, fr);
    return xaBeX64EmitAluOvf(
      23n,
      (al_equal(opstr, "l.add.c") ? "b" : "o"),
      d0Xloc,
      d1Xloc,
      nth(0n, args),
      nth(1n, args),
      locMap,
      vmap,
      fr,
      dataMap,
      st
    );
  } else if (al_equal(opstr, "l.alloc.fill")) {
    return xaBeX64EmitAlloc(
      d0Xloc,
      args,
      xaAirInstAttrs(ins),
      true,
      valtbl,
      locMap,
      vmap,
      fr,
      dataMap,
      null,
      st
    );
  } else if (al_equal(opstr, "l.alloca")) {
    const dname = al_str(xaAirVDstName(d0));
    const aoff = (xaBeX64FrAllocaMap(fr).get(dname) ?? null);
    if ((aoff === null)) {
      throw new Error(("Missing alloca frame slot for: " + dname));
    } else {
      const effOff = (xaBeX64FrAllocaBase(fr) + aoff);
      const dg = xaBeX64OpGprId(d0Xloc);
      const rD = ((dg >= 0n) ? dg : 11n);
      const st1 = (
        al_truthy(xaBeX64I32Fits(effOff))
          ? xaBeX64Emit([14n, rD, 5n, effOff], st)
          : (() => {
            const __th_1 = st;
            const __th_2 = xaBeX64Emit([4n, rD, effOff], __th_1);
            return xaBeX64Emit([23n, rD, 5n], __th_2);
          })()
      );
      return xaBeX64StoreGpr(d0Xloc, rD, st1);
    }
  } else {
    throw new Error(("Unsupported AIR-L instruction in xa_be_x64: " + opstr));
  }
}

/** `l.l*` dispatch arm extracted from `xa-be-x64-lower-inst-op` so each sub-helper fits the 150-LOC fn cap. */
export function xaBeX64LowerInstOpLl(ins: unknown, ipos: unknown, airFn: unknown, ctx: unknown, st: unknown, opstr: unknown, c0: unknown, c2: unknown, args: unknown, dsts: unknown, dataMap: unknown, locMap: unknown, vmap: unknown, fr: unknown, valtbl: unknown, hasD0: unknown, d0: unknown, d0Ty: unknown, d0Xloc: unknown): unknown {
  if ((al_equal(opstr, "l.load") || al_equal(opstr, "l.load.imm"))) {
    return xaBeX64EmitLoad(d0Xloc, args, d0Ty, null, locMap, vmap, fr, dataMap, st);
  } else if (al_equal(opstr, "l.loadx")) {
    return xaBeX64EmitLoadx(d0Xloc, args, d0Ty, locMap, vmap, fr, dataMap, st);
  } else if (al_equal(opstr, "l.lt")) {
    return xaBeX64EmitCmpB1("l", d0Xloc, nth(0n, args), nth(1n, args), locMap, vmap, fr, dataMap, st);
  } else if (al_equal(opstr, "l.le")) {
    return xaBeX64EmitCmpB1("le", d0Xloc, nth(0n, args), nth(1n, args), locMap, vmap, fr, dataMap, st);
  } else if ((al_equal(opstr, "l.load.vol") || al_equal(opstr, "l.load.acq") || al_equal(opstr, "l.load.sc"))) {
    return xaBeX64EmitLoad(
      d0Xloc,
      args,
      d0Ty,
      (al_equal(opstr, "l.load.acq") || al_equal(opstr, "l.load.sc")),
      locMap,
      vmap,
      fr,
      dataMap,
      st
    );
  } else {
    throw new Error(("Unsupported AIR-L instruction in xa_be_x64: " + opstr));
  }
}

/** `v` dispatch arm extracted from `xa-be-x64-lower-inst-op` to keep the main dispatcher under the 150-LOC fn cap. */
export function xaBeX64LowerInstOpV(ins: unknown, ipos: unknown, airFn: unknown, ctx: unknown, st: unknown, opstr: unknown, c0: unknown, c2: unknown, args: unknown, dsts: unknown, dataMap: unknown, locMap: unknown, vmap: unknown, fr: unknown, valtbl: unknown, hasD0: unknown, d0: unknown, d0Ty: unknown, d0Xloc: unknown): unknown {
  const fast = xaBeX64EmitVFast(opstr, args, d0Xloc, d0Ty, valtbl, locMap, vmap, fr, st);
  if ((!(fast === null))) {
    return fast;
  } else if (al_truthy(xaBeX64VWideInstP(opstr, args, d0Ty, valtbl))) {
    throw new Error(("x64 SIMD: 256-bit " + (opstr + (" has no lowering for these operands (it needs register-resident vectors and a supported op and lane type): dst " + (formatSexp(d0Xloc) + (" args " + formatSexp(args)))))));
  } else if (al_equal(opstr, "v.load")) {
    const hasTy = (pairp(args) && al_eq(xaAirVOpTag(head(args)), sym("imm-type")));
    const rem = (al_truthy(hasTy) ? tail(args) : args);
    return xaBeX64EmitVLoad(d0Xloc, d0Ty, rem, locMap, vmap, fr, dataMap, st);
  } else if (al_equal(opstr, "v.store")) {
    const hasTy = (pairp(args) && al_eq(xaAirVOpTag(head(args)), sym("imm-type")));
    const rem = (al_truthy(hasTy) ? tail(args) : args);
    const vty = (al_truthy(hasTy) ? xaAirVOpArg1(head(args)) : xaAirVOpType(nth(2n, rem), valtbl));
    return xaBeX64EmitVStore(vty, rem, locMap, vmap, fr, dataMap, st);
  } else if ((al_equal(opstr, "v.add") ||
    al_equal(opstr, "v.sub") ||
    al_equal(opstr, "v.mul") ||
    al_equal(opstr, "v.min") ||
    al_equal(opstr, "v.max") ||
    al_equal(opstr, "v.cmpeq") ||
    al_equal(opstr, "v.cmpgt") ||
    al_equal(opstr, "v.div"))) {
    return xaBeX64EmitVBinop(opstr, d0Xloc, args, valtbl, locMap, vmap, fr, dataMap, st);
  } else if (al_equal(opstr, "v.sqrt")) {
    return xaBeX64EmitVSqrtMem(d0Xloc, head(args), locMap, vmap, fr, dataMap, st);
  } else if (al_equal(opstr, "v.sdot")) {
    return xaBeX64EmitVsdot(d0Xloc, args, valtbl, locMap, vmap, fr, dataMap, st);
  } else if ((al_equal(opstr, "v.f16.widen") || al_equal(opstr, "v.f16.narrow"))) {
    return xaBeX64EmitF16(ins, d0Xloc, locMap, vmap, fr, dataMap, st);
  } else if (al_equal(opstr, "v.fma")) {
    return xaBeX64EmitVFma(ins, d0Xloc, args, valtbl, locMap, vmap, fr, dataMap, st);
  } else if (al_equal(opstr, "v.movemask")) {
    const hasTy = (pairp(args) && al_eq(xaAirVOpTag(head(args)), sym("imm-type")));
    const srcOp = (al_truthy(hasTy) ? nth(1n, args) : head(args));
    return xaBeX64EmitVMovemask(d0Xloc, srcOp, valtbl, locMap, vmap, fr, dataMap, st);
  } else if (al_equal(opstr, "v.broadcast")) {
    const hasTy = (pairp(args) && al_eq(xaAirVOpTag(head(args)), sym("imm-type")));
    const srcOp = (al_truthy(hasTy) ? nth(1n, args) : head(args));
    return xaBeX64EmitVBroadcast(d0Xloc, d0Ty, srcOp, locMap, vmap, fr, dataMap, st);
  } else if (al_equal(opstr, "v.reduce")) {
    return xaBeX64EmitVReduce(d0Xloc, args, valtbl, locMap, vmap, fr, dataMap, st);
  } else if ((al_equal(opstr, "v.or") || al_equal(opstr, "v.and") || al_equal(opstr, "v.xor"))) {
    return xaBeX64EmitXmmBinopEx((al_equal(opstr, "v.or") ? 83n : (al_equal(opstr, "v.and") ? 195n : 168n)), d0Xloc, nth(0n, args), nth(1n, args), locMap, vmap, fr, dataMap, st, "i64", null, true);
  } else if (al_equal(opstr, "v.widen")) {
    const hasTy = (pairp(args) && al_eq(xaAirVOpTag(head(args)), sym("imm-type")));
    const srcOp = (al_truthy(hasTy) ? nth(1n, args) : head(args));
    return xaBeX64EmitVWidenMem(srcOp, d0Xloc, d0Ty, locMap, vmap, fr, dataMap, st);
  } else if (al_equal(opstr, "v.extract")) {
    const hasTy = (pairp(args) && al_eq(xaAirVOpTag(head(args)), sym("imm-type")));
    const rem = (al_truthy(hasTy) ? tail(args) : args);
    return xaBeX64EmitVExtractMem(nth(0n, rem), xaAirVOpArg1(nth(1n, rem)), d0Xloc, d0Ty, valtbl, locMap, vmap, fr, dataMap, st);
  } else {
    throw new Error(("Unsupported AIR-L instruction in xa_be_x64: " + opstr));
  }
}

/** `h` dispatch arm extracted from `xa-be-x64-lower-inst-op` to keep the main dispatcher under the 150-LOC fn cap. */
export function xaBeX64LowerInstOpH(ins: unknown, ipos: unknown, airFn: unknown, ctx: unknown, st: unknown, opstr: unknown, c0: unknown, c2: unknown, args: unknown, dsts: unknown, dataMap: unknown, locMap: unknown, vmap: unknown, fr: unknown, valtbl: unknown, hasD0: unknown, d0: unknown, d0Ty: unknown, d0Xloc: unknown): unknown {
  if (al_equal(opstr, "h.const")) {
    return xaBeX64StoreConstXloc(d0Xloc, head(args), true, dataMap, st);
  } else if (al_equal(opstr, "h.refine")) {
    return xaBeX64MoveOpToXloc(d0Xloc, head(args), locMap, vmap, fr, null, dataMap, st);
  } else if (al_equal(opstr, "h.clo.new")) {
    return xaBeX64EmitCloNew(d0Xloc, args, al_vec_ref(ctx, 0n), locMap, vmap, fr, dataMap, st);
  } else if (al_equal(opstr, "h.mv.call")) {
    return xaBeX64EmitCallClo(dsts, args, locMap, vmap, fr, valtbl, dataMap, st);
  } else if (al_equal(opstr, "h.arena.enter")) {
    return xaBeX64Emit([9n, "rt_arena_enter"], st);
  } else if (al_equal(opstr, "h.arena.exit")) {
    return xaBeX64EmitArenaExit(dsts, args, ipos, al_vec_ref(ctx, 5n), locMap, vmap, fr, dataMap, st);
  } else if (al_equal(opstr, "h.catch.enter")) {
    return xaBeX64EmitCatchEnter(args, al_vec_ref(ctx, 6n), al_vec_ref(ctx, 7n), st);
  } else if (al_equal(opstr, "h.catch.exit")) {
    const __th_1 = st;
    const __th_2 = xaBeX64Emit([70n, 11n, 208n], __th_1);
    const __th_3 = xaBeX64Emit([2n, 11n, 11n, 0n], __th_2);
    return xaBeX64Emit([71n, 208n, 11n], __th_3);
  } else {
    throw new Error(("Unsupported AIR-L instruction in xa_be_x64: " + opstr));
  }
}

/**
 * `c` dispatch arm extracted from `xa-be-x64-lower-inst-op` (argument setup, call, results; see
 * `xa-be-x64-lower-inst-op-c` for the cold-block save plan around it).
 */
export function xaBeX64LowerCallOp(ins: unknown, ctx: unknown, st: unknown, opstr: unknown, args: unknown, dsts: unknown, dataMap: unknown, locMap: unknown, vmap: unknown, fr: unknown, valtbl: unknown): unknown {
  const rdsts = xaBeX64MvLiveDsts(dsts, al_vec_ref(ctx, 8n));
  if ((al_equal(opstr, "call") || al_equal(opstr, "call.u"))) {
    const cname = xaAirVCalleeName(args);
    const flbl = xaBeX64FnLbl(cname, al_vec_ref(ctx, 0n));
    const exactP = (
      al_bool((xaListLen(rdsts) > 1n)) &&
      al_bool((!(xaAirVGetAttr(xaAirInstAttrs(ins), "mv-exact") === null)))
    );
    const st0 = (((xaListLen(rdsts) > 1n) && (!al_truthy(exactP))) ? xaBeX64Emit([150n, 224n, 0n], st) : st);
    const st1 = (() => {
      const __th_1 = st0;
      const __th_2 = xaBeX64EmitFixedArgsSetup(tail(args), null, valtbl, locMap, vmap, fr, dataMap, __th_1);
      return xaBeX64Emit([9n, flbl], __th_2);
    })();
    if (al_truthy(exactP)) {
      return xaBeX64EmitRecvExact(rdsts, locMap, vmap, fr, st1);
    } else {
      return xaBeX64MvPostClear(dsts, rdsts, xaBeX64EmitRecvResults(rdsts, locMap, vmap, fr, st1));
    }
  } else if (al_equal(opstr, "call.rt")) {
    return xaBeX64MvPostClear(
      dsts,
      rdsts,
      xaBeX64EmitCallRt(rdsts, args, locMap, vmap, fr, valtbl, dataMap, st)
    );
  } else if (al_equal(opstr, "call.ext")) {
    const td = ((al_len(ctx) > 13n) ? al_vec_ref(ctx, 13n) : null);
    return xaBeX64EmitCallExtTd(dsts, args, locMap, vmap, fr, valtbl, dataMap, td, st);
  } else if (al_equal(opstr, "call.ext.raw")) {
    const td = ((al_len(ctx) > 13n) ? al_vec_ref(ctx, 13n) : null);
    return xaBeX64EmitCallExtRawTd(dsts, args, locMap, vmap, fr, valtbl, dataMap, td, st);
  } else if (al_equal(opstr, "call.clo")) {
    return xaBeX64MvPostClear(
      dsts,
      rdsts,
      xaBeX64EmitCallClo(rdsts, args, locMap, vmap, fr, valtbl, dataMap, st)
    );
  } else {
    throw new Error(("Unsupported AIR-L instruction in xa_be_x64: " + opstr));
  }
}

