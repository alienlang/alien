// [Alien pure view (ts) | 46 fns, 0 structs | 1 effectful]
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
const al_wrap = (x: any): any => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

/** Selftest helper: check whether an AArch64 IR list contains any instruction with mnemonic `op`. */
export function xaBeA64IrHasOpP(ir: unknown, op: unknown): unknown {
  if ((ir === null)) {
    return null;
  } else if ((pairp(head(ir)) && al_eq(head(head(ir)), op))) {
    return true;
  } else {
    return xaBeA64IrHasOpP(tail(ir), op);
  }
}

/** Selftest helper: check whether an AArch64 IR list contains an instruction matching an exact tuple. */
export function xaBeA64IrHasExactOpP(ir: unknown, pat: unknown): unknown {
  if ((ir === null)) {
    return null;
  } else if (al_equal(head(ir), pat)) {
    return true;
  } else {
    return xaBeA64IrHasExactOpP(tail(ir), pat);
  }
}

/** Selftest helper: return the 0-based index of the first AArch64 IR instruction matching `pat`, or -1 if absent. */
export function xaBeA64IrIndexExact(ir: unknown, pat: unknown, idx: unknown): unknown {
  if ((ir === null)) {
    return -1n;
  } else if (al_equal(head(ir), pat)) {
    return idx;
  } else {
    return xaBeA64IrIndexExact(tail(ir), pat, al_wrap((idx + 1n)));
  }
}

/** Selftest helper: return the 0-based index of the first AArch64 IR instruction with mnemonic `op`, or -1 if absent. */
export function xaBeA64IrIndexOp(ir: unknown, op: unknown, idx: unknown): unknown {
  if ((ir === null)) {
    return -1n;
  } else if ((pairp(head(ir)) && al_eq(head(head(ir)), op))) {
    return idx;
  } else {
    return xaBeA64IrIndexOp(tail(ir), op, al_wrap((idx + 1n)));
  }
}

/** Selftest helper: count occurrences of a given mnemonic in an AArch64 IR list. */
export function xaBeA64IrCountOpLoop(ir: unknown, op: unknown, acc: unknown): unknown {
  if ((ir === null)) {
    return acc;
  } else if ((pairp(head(ir)) && al_eq(head(head(ir)), op))) {
    return xaBeA64IrCountOpLoop(tail(ir), op, al_wrap((acc + 1n)));
  } else {
    return xaBeA64IrCountOpLoop(tail(ir), op, acc);
  }
}

/** Selftest helper: check whether an AArch64 IR list defines `(lbl <lbl>)`. */
export function xaBeA64IrHasLblDefP(ir: unknown, lbl: unknown): unknown {
  if ((ir === null)) {
    return null;
  } else if (al_equal(head(ir), [sym("lbl"), lbl])) {
    return true;
  } else {
    return xaBeA64IrHasLblDefP(tail(ir), lbl);
  }
}

/** Selftest helper: check whether an AArch64 IR list branches to or calls `lbl`. */
export function xaBeA64IrHasLblRefP(ir: unknown, lbl: unknown): unknown {
  if ((ir === null)) {
    return null;
  } else if ((pairp(head(ir)) &&
    al_truthy((() => {
      const op = head(head(ir));
      return (
        ((al_eq(op, sym("b")) || al_eq(op, sym("bl"))) && al_equal(nth(1n, head(ir)), lbl)) ||
        (
          (
            (al_eq(op, sym("bcond")) || (al_eq(op, sym("cbz")) || al_eq(op, sym("cbnz")))) &&
            al_equal(nth(2n, head(ir)), lbl)
          ) ||
          ((al_eq(op, sym("tbz")) || al_eq(op, sym("tbnz"))) && al_equal(nth(3n, head(ir)), lbl))
        )
      );
    })()))) {
    return true;
  } else {
    return xaBeA64IrHasLblRefP(tail(ir), lbl);
  }
}

/** Return the multi-function AIR selftest module exercising arithmetic, FP/f32, SIMD, atomics, arenas, catches, and batch alloc. */
export function xaBeA64SelftestSrc(): unknown {
  return "(air-module be_a64_test\n    (data d_str string \"hello\")\n    (data d_big bigint 123456789012345678901234567890)\n    (data d_f64 f64 3.5)\n    (data d_pair pair (1 . 2))\n    (func helper ((a val) (b val) (c val) (d val) (e val) (f val) (g val)) -> (val val)\n      (attrs (effects read write alloc move hp) (caps))\n      (block entry ((a val) (b val) (c val) (d val) (e val) (f val) (g val))\n        (= (p ptr) (l.alloc (i 24) (i 6152)))\n        (l.store (type val) p (i 8) a)\n        (l.store (type val) p (i 16) g)\n        (= (pv val) (l.tag p (i 1)))\n        (l.store.wb (type val) pv (i 7) b)\n        (ret pv g)))\n    (func arith_ops ((x i64) (y i64) (fx f64) (fy f64)) -> (i64)\n      (attrs (effects div trap) (caps))\n      (block entry ((x i64) (y i64) (fx f64) (fy f64))\n        (= ((s i64) (ovf b1)) (l.add.ovf x y))\n        (= ((mp i64) (mov b1)) (l.mul.ovf x y))\n        (= (q i64) (l.sdiv s y))\n        (= (r i64) (l.srem mp y))\n        (= (sh i64) (l.shl q r))\n        (= (rt i32) (l.trunc q))\n        (= (r32 i32) (l.trunc r))\n        (= (rr i32) (l.rotr32 rt r32))\n        (= (pc i64) (l.popcnt sh))\n        (= (lz i64) (l.clz pc))\n        (= (tz i64) (l.ctz lz))\n        (= (has_neon b1) (l.cpu.has (sym neon)))\n        (= (fz f64) (l.fadd fx fy))\n        (= (fm f64) (l.fma fx fy fz))\n        (= (fs f64) (l.fsqrt fm))\n        (= (fc b1) (l.fcmp (sym ult) fx fs))\n        (= (f32a f32) (l.cvt.f32.f64 fx))\n        (= (f32b f32) (l.cvt.f32.f64 fy))\n        (= (f32m f32) (l.fma f32a f32b f32a))\n        (= (f32s f32) (l.fsqrt f32m))\n        (= (f32c b1) (l.fcmp (sym oeq) f32a f32s))\n        (= (fc64 i64) (l.zext fc))\n        (= (f32c64 i64) (l.zext f32c))\n        (= (cboth i64) (l.or fc64 f32c64))\n        (= (tzc i64) (l.add tz cboth))\n        (= (rri i64) (l.zext rr))\n        (= (tzi i64) (l.add tzc rri))\n        (= (fi i64) (l.cvt.i64.f64 fm))\n        (= (mov64 i64) (l.zext mov))\n        (= (sel0 i64) (l.select ovf fi tzi))\n        (= (sel i64) (l.add sel0 mov64))\n        (switch sel ((i 0) (b0 sel)) ((i 1) (b1 sel)) (default (bdef sel))))\n      (block b0 ((v0 i64))\n        (= (b0v i64) (l.add v0 (i 10)))\n        (ret b0v))\n      (block b1 ((v1 i64))\n        (= (b1v i64) (l.sub v1 (i 1)))\n        (ret b1v))\n      (block bdef ((vd i64))\n        (ret vd)))\n    (func fp10_mix ((a0 f64) (a1 f64) (a2 f64) (a3 f64) (a4 f64) (a5 f64) (a6 f64) (a7 f64) (a8 f64) (a9 f64) (unused val)) -> (val f64)\n      (attrs (effects) (caps))\n      (block entry ((a0 f64) (a1 f64) (a2 f64) (a3 f64) (a4 f64) (a5 f64) (a6 f64) (a7 f64) (a8 f64) (a9 f64) (unused val))\n        (= (s89 f64) (l.fadd a8 a9))\n        (= (s f64) (l.fadd a0 s89))\n        (= (cinf val) (h.const (f inf)))\n        (ret cinf s)))\n    (func simd_mem ((p ptr) (n i64)) -> (i64)\n      (attrs (effects read write alloc move hp sync) (caps))\n      (block entry ((p ptr) (n i64))\n        (l.storex (type i64) p n (i 8) (i 0) (i 42))\n        (= (lv i64) (l.loadx (type i64) p n (i 8) (i 0)))\n        (= (c1 i32) (l.trunc (i 1)))\n        (= (c2 i32) (l.trunc (i 2)))\n        (= ((old32 i32) (ok b1)) (l.cas (type i32) p (i 0) c1 c2) (ord sc))\n        (= (cnil val) (h.const nil))\n        (= (dynp ptr) (l.alloc.fill (i 24) (i 6152) cnil))\n        (= (dynt val) (l.tag dynp (i 1)))\n        (= (va (vec f64 2)) (v.broadcast (type (vec f64 2)) (f 1.5)))\n        (= (vb (vec f64 2)) (v.load (type (vec f64 2)) dynp (i 0)))\n        (= (vc (vec f64 2)) (v.fma va vb va))\n        (v.store (type (vec f64 2)) dynp (i 0) vc)\n        (= (rsum f64) (v.reduce vc))\n        (= (c7 i32) (l.trunc (i 7)))\n        (= (vi (vec i32 4)) (v.broadcast (type (vec i32 4)) c7))\n        (= (vj (vec i32 4)) (v.add vi vi))\n        (= (vceq (vec i32 4)) (v.cmpeq vj vi))\n        (= (msk i64) (v.movemask vceq))\n        (= (ri i64) (l.cvt.i64.f64 rsum))\n        (= (s1 i64) (l.add msk ri))\n        (= (s2 i64) (l.add lv s1))\n        (ret s2)))\n    (func arena_catch_mv ((x val) (n i64)) -> (val)\n      (attrs (effects read write alloc move hp trap div) (caps dyn))\n      (block entry ((x val) (n i64))\n        (= cnil (h.const nil))\n        (= ct (h.const t))\n        (= csym (h.const (sym foo)))\n        (= cstr (h.const \"hi\"))\n        (= cs (h.const (data d_str)))\n        (= cb (h.const (data d_big)))\n        (= cf (h.const (data d_f64)))\n        (= cp (h.const (data d_pair)))\n        (= clo0 (h.clo.new (sym helper)))\n        (= ((r0 val) (r1 val)) (call helper cnil ct csym cstr cs cb cf))\n        (h.arena.enter)\n        (= (p ptr) (l.alloc (i 24) (i 6152)))\n        (l.store (type val) p (i 8) r0)\n        (l.store (type val) p (i 16) r1)\n        (= (av val) (l.tag p (i 1)))\n        (= ((e0 val) (e1 val)) (h.arena.exit av cp))\n        (= (vv val) (call.rt (sym rt_b_vec) e0 e1))\n        (h.catch.enter (blk hblk))\n        (= (cv val) (call.clo clo0 e0 vv cnil ct csym cstr cs))\n        (h.catch.exit)\n        (ret cv))\n      (block hblk ((hv0 val) (unused1 val) (unused2 val)) (attrs handler)\n        (ret hv0)))\n    (func tail_fp_target ((a f64) (b f64)) -> (f64)\n      (attrs (effects) (caps))\n      (block entry ((a f64) (b f64))\n        (= (s f64) (l.fadd a b))\n        (ret s)))\n    (func tail_fp_swap ((a f64) (b f64)) -> (f64)\n      (attrs (effects) (caps))\n      (block entry ((a f64) (b f64))\n        (tailcall tail_fp_target b a)))\n    (func m3_features ((x val) (y i64)) -> (val)\n      (attrs (effects read write alloc move hp) (caps) (prof-fid 42))\n      (block entry ((x val) (y i64))\n        (= (p1 ptr) (l.alloc (i 24) (i 6152)) (attr alloc-batch-total 48))\n        (l.store (type val) p1 (i 8) x)\n        (l.store (type val) p1 (i 16) x)\n        (= (t1 val) (l.tag p1 (i 1)))\n        (= (p2 ptr) (l.alloc (i 24) (i 6152)) (attr alloc-batch-member t))\n        (l.store (type val) p2 (i 8) t1)\n        (l.store (type val) p2 (i 16) t1)\n        (= (t2 val) (l.tag p2 (i 1)))\n        (ret t2)))\n    (func reg_fixes ((p ptr) (idx i64) (a f32)) -> (f32)\n      (attrs (effects read write) (caps))\n      (block entry ((p ptr) (idx i64) (a f32))\n        (l.store (type f64) p idx (f #x3ff0000000000001))\n        (= (fa f32) (l.fadd a a))\n        (ret fa))))";
}

/** Return the privileged AIR selftest module testing `l.sys`, `l.hp.get/set`, `noguard`, and `(entry ...)` aliases. */
export function xaBeA64SelftestPrivSrc(): unknown {
  return "(air-module be_a64_priv (attrs privileged)\n    (func sys_demo ((fd i64) (buf ptr) (n i64)) -> (i64)\n      (attrs (effects read write move hp trap div sync) (caps io) noguard (entry \"my_sys_alias\"))\n      (block entry ((fd i64) (buf ptr) (n i64))\n        (= (r i64) (l.sys (sym write) fd buf n))\n        (= (hp i64) (l.hp.get))\n        (l.hp.set hp)\n        (ret r))))";
}

/** Verify that far-branch widening encodes unconditional `AL`/`NV` (cond 14/15) as `B target; NOP` in ELF and XAO1. */
export function xaBeA64FarUnconditionalSelftest(): unknown {
  const tbl = mapPut(new Map(), "far", cons(1048584n, true));
  const expected = cons(335806466n, 3573751839n);
  const local = xaBeA64EncTextXaoBcondFar("nv", "far", 0n, tbl, null, null);
  const external = xaBeA64EncTextXaoBcondFar(15n, "external", 0n, tbl, null, null);
  if ((al_equal(expected, xaBeA64BcondFarWords("al", "far", 0n, tbl)) &&
    al_equal(expected, xaBeA64BcondFarWords(15n, "far", 0n, tbl)) &&
    al_equal(local, [[xaPkU32(3573751839n), xaPkU32(335806466n)], null]) &&
    al_equal(external, [[xaPkU32(3573751839n), xaPkU32(335544320n)], [["TEXT_REL_A64_JUMP26", 0n, "external"]]]))) {
    return true;
  } else {
    throw new Error("AArch64 far AL/NV branch encoding failed");
  }
}

/** Verify that streaming packed assembly encodes local and external `bcond-far` with `AL`/`NV` correctly. */
export function xaBeA64PackedFarUnconditionalSelftest(): unknown {
  const ltbl = mapPut(new Map(), 1n, cons(1048584n, true));
  const local = xaBeA64FnEncodeLoop([[sym("bcond-far"), "nv", 1n]], 0n, 0n, ltbl, new Map(), null, null, 0n);
  const external = xaBeA64FnEncodeLoop([[sym("bcond-far"), 15n, "external"]], 0n, 0n, ltbl, new Map(), null, null, 0n);
  if ((al_equal(local, [[xaPkU32(3573751839n), xaPkU32(335806466n)], null, 2n]) &&
    al_equal(external, [[xaPkU32(3573751839n), xaPkU32(0n)], [[sym("b26"), 0n, "external", 335544320n]], 2n]))) {
    return true;
  } else {
    throw new Error("AArch64 packed far NV branch encoding failed");
  }
}

/**
 * LLVM-sourced (clang --target=aarch64-linux-gnu, objdump) words for the NEON forms of xa-be-a64-inst-word, covering
 * every mnemonic, arrangement class, shift/lane limit and register extreme the lowering emits (the FDIV / FSQRT
 * vector words come from the Arm ARM field layout, each checked against GNU objdump -m aarch64).
 */
export function xaBeA64NeonEncTable(): unknown {
  return [
    [[sym("v-add"), sym("b8"), 0n, 1n, 2n], 237143072n],
    [[sym("v-add"), sym("b16"), 3n, 4n, 5n], 1311081603n],
    [[sym("v-add"), sym("h4"), 6n, 7n, 8n], 241730790n],
    [[sym("v-add"), sym("h8"), 9n, 10n, 11n], 1315669321n],
    [[sym("v-add"), sym("s2"), 12n, 13n, 14n], 246318508n],
    [[sym("v-add"), sym("s4"), 15n, 16n, 17n], 1320257039n],
    [[sym("v-add"), sym("d2"), 29n, 30n, 31n], 1325369309n],
    [[sym("v-mul"), sym("b16"), 0n, 1n, 2n], 1310891040n],
    [[sym("v-mul"), sym("h8"), 3n, 4n, 5n], 1315282051n],
    [[sym("v-mul"), sym("s2"), 6n, 7n, 8n], 245931238n],
    [[sym("v-mul"), sym("s4"), 30n, 31n, 0n], 1319149566n],
    [[sym("v-mla"), sym("h4"), 1n, 2n, 3n], 241407041n],
    [[sym("v-mla"), sym("s4"), 31n, 30n, 29n], 1321048031n],
    [[sym("v-smin"), sym("b8"), 0n, 1n, 2n], 237136928n],
    [[sym("v-smin"), sym("b16"), 3n, 4n, 5n], 1311075459n],
    [[sym("v-smin"), sym("h8"), 9n, 10n, 11n], 1315663177n],
    [[sym("v-smin"), sym("s4"), 15n, 16n, 17n], 1320250895n],
    [[sym("v-smax"), sym("b8"), 0n, 1n, 2n], 237134880n],
    [[sym("v-smax"), sym("b16"), 31n, 30n, 29n], 1312647135n],
    [[sym("v-smax"), sym("h8"), 4n, 5n, 6n], 1315333284n],
    [[sym("v-smax"), sym("s4"), 10n, 11n, 12n], 1319921002n],
    [[sym("v-bsl"), sym("b8"), 0n, 1n, 2n], 778181664n],
    [[sym("v-bsl"), sym("b16"), 31n, 30n, 29n], 1853693919n],
    [[sym("v-cmeq"), sym("b16"), 0n, 1n, 2n], 1847757856n],
    [[sym("v-cmeq"), sym("s2"), 3n, 4n, 5n], 782601347n],
    [[sym("v-cmeq"), sym("d2"), 6n, 7n, 8n], 1860734182n],
    [[sym("v-cmgt"), sym("b16"), 0n, 1n, 2n], 1310864416n],
    [[sym("v-cmgt"), sym("d2"), 6n, 7n, 8n], 1323840742n],
    [[sym("v-fadd"), sym("s2"), 0n, 1n, 2n], 237163552n],
    [[sym("v-fadd"), sym("s4"), 3n, 4n, 5n], 1311102083n],
    [[sym("v-fadd"), sym("d2"), 30n, 31n, 29n], 1316870142n],
    [[sym("v-fmul"), sym("s4"), 6n, 7n, 8n], 1848171750n],
    [[sym("v-fmul"), sym("d2"), 9n, 10n, 11n], 1852562761n],
    [[sym("v-fdiv"), sym("d2"), 9n, 10n, 11n], 1852570953n],
    [[sym("v-fdiv"), sym("d2"), 31n, 30n, 29n], 1853751263n],
    [[sym("v-fdiv"), sym("d2"), 0n, 0n, 0n], 1851849728n],
    [[sym("v-fdiv"), sym("s4"), 3n, 4n, 5n], 1847983235n],
    [[sym("v-fdiv"), sym("s2"), 12n, 13n, 14n], 774831532n],
    [[sym("v-fsqrt"), sym("d2"), 9n, 10n], 1860303177n],
    [[sym("v-fsqrt"), sym("d2"), 31n, 30n], 1860303839n],
    [[sym("v-fsqrt"), sym("d2"), 0n, 31n], 1860303840n],
    [[sym("v-fsqrt"), sym("s4"), 15n, 16n], 1856109071n],
    [[sym("v-fsqrt"), sym("s2"), 1n, 2n], 782366785n],
    [[sym("v-fmla"), sym("s2"), 12n, 13n, 14n], 237948332n],
    [[sym("v-fmla"), sym("s4"), 15n, 16n, 17n], 1311886863n],
    [[sym("v-fmla"), sym("d2"), 31n, 30n, 0n], 1314967519n],
    [[sym("v-fmls"), sym("s4"), 15n, 16n, 17n], 1320275471n],
    [[sym("v-fmls"), sym("d2"), 31n, 30n, 0n], 1323356127n],
    [[sym("v-fcmeq"), sym("s4"), 1n, 2n, 3n], 1310975041n],
    [[sym("v-fcmeq"), sym("d2"), 4n, 5n, 6n], 1315366052n],
    [[sym("v-fcmgt"), sym("s4"), 1n, 2n, 3n], 1856234561n],
    [[sym("v-fcmgt"), sym("d2"), 4n, 5n, 6n], 1860625572n],
    [[sym("crc32cb"), 0n, 1n, 3n], 449007648n],
    [[sym("crc32ch"), 0n, 1n, 3n], 449008672n],
    [[sym("crc32cw"), 0n, 1n, 3n], 449009696n],
    [[sym("crc32cx"), 0n, 1n, 3n], 2596494368n],
    [[sym("v-rev32"), 4n, 5n], 1847593124n],
    [[sym("v-sha1c"), 0n, 1n, 2n], 1577189408n],
    [[sym("v-sha1p"), 0n, 1n, 2n], 1577193504n],
    [[sym("v-sha1m"), 0n, 1n, 2n], 1577197600n],
    [[sym("v-sha1su0"), 4n, 5n, 6n], 1577463972n],
    [[sym("v-sha1h"), 2n, 0n], 1579681794n],
    [[sym("v-sha1su1"), 4n, 7n], 1579686116n],
    [[sym("v-sha256h"), 0n, 1n, 16n], 1578123296n],
    [[sym("v-sha256h2"), 1n, 17n, 16n], 1578127905n],
    [[sym("v-sha256su0"), 4n, 5n], 1579690148n],
    [[sym("v-sha256su1"), 4n, 6n, 7n], 1577541828n],
    [[sym("v-orr"), sym("b8"), 7n, 8n, 9n], 245964039n],
    [[sym("v-orr"), sym("b16"), 10n, 11n, 12n], 1319902570n],
    [[sym("v-mov"), 30n, 7n], 1319574782n],
    [[sym("v-mov"), 0n, 31n], 1321148384n],
    [[sym("v-fcvtl"), 1n, 2n], 241268801n],
    [[sym("v-fcvtl2"), 30n, 31n], 1315011582n],
    [[sym("v-sxtl"), 3n, 4n], 253797507n],
    [[sym("v-smull-s4"), 0n, 1n, 2n], 241352736n],
    [[sym("v-smull2-s4"), 0n, 1n, 2n], 1315094560n],
    [[sym("v-smull-h8"), 0n, 1n, 2n], 237158432n],
    [[sym("v-smull2-h8"), 0n, 1n, 2n], 1310900256n],
    [[sym("v-saddlp-s4"), 0n, 1n], 1314924576n],
    [[sym("v-addp-s4"), 0n, 1n, 2n], 1319287840n],
    [[sym("v-sdot-s4"), 0n, 1n, 2n], 1317180448n],
    [[sym("v-ushr"), sym("b8"), 0n, 1n, 1n], 789513248n],
    [[sym("v-ushr"), sym("b16"), 31n, 30n, 7n], 1862862815n],
    [[sym("v-ushr"), sym("h4"), 2n, 3n, 15n], 789644386n],
    [[sym("v-ushr"), sym("h8"), 4n, 5n, 16n], 1863320740n],
    [[sym("v-ushr"), sym("s2"), 6n, 7n, 31n], 790693094n],
    [[sym("v-ushr"), sym("s4"), 8n, 9n, 32n], 1864369448n],
    [[sym("v-ushr"), sym("d2"), 10n, 11n, 63n], 1866532202n],
    [[sym("v-ushr"), sym("d2"), 12n, 13n, 64n], 1866466732n],
    [[sym("v-usra"), sym("h4"), 31n, 31n, 7n], 790173695n],
    [[sym("v-usra"), sym("h8"), 31n, 31n, 7n], 1863915519n],
    [[sym("v-usra"), sym("s2"), 31n, 31n, 14n], 791812095n],
    [[sym("v-usra"), sym("s4"), 31n, 31n, 14n], 1865553919n],
    [[sym("v-usra"), sym("s4"), 31n, 31n, 15n], 1865488383n],
    [[sym("v-usra"), sym("d2"), 31n, 31n, 28n], 1868830719n],
    [[sym("v-usra"), sym("d2"), 31n, 31n, 31n], 1868634111n],
    [[sym("v-addv"), sym("b8"), 0n, 1n], 238139424n],
    [[sym("v-addv"), sym("b16"), 2n, 3n], 1311881314n],
    [[sym("v-addv"), sym("h4"), 4n, 5n], 242333860n],
    [[sym("v-addv"), sym("h8"), 6n, 7n], 1316075750n],
    [[sym("v-addv"), sym("s4"), 31n, 30n], 1320270815n],
    [[sym("v-sminv"), sym("b16"), 0n, 1n], 1311877152n],
    [[sym("v-sminv"), sym("h8"), 2n, 3n], 1316071522n],
    [[sym("v-sminv"), sym("s4"), 4n, 5n], 1320265892n],
    [[sym("v-sminv"), sym("b8"), 6n, 7n], 238135526n],
    [[sym("v-smaxv"), sym("b16"), 31n, 30n], 1311812575n],
    [[sym("v-smaxv"), sym("h4"), 8n, 9n], 242264360n],
    [[sym("v-smaxv"), sym("s4"), 10n, 11n], 1320200554n],
    [[sym("v-addp-d"), 31n, 30n], 1592900575n],
    [[sym("v-faddp-d"), 1n, 2n], 2121324609n],
    [[sym("v-dup-gpr"), sym("b8"), 0n, 16n], 234950144n],
    [[sym("v-dup-gpr"), sym("b16"), 1n, 17n], 1308692001n],
    [[sym("v-dup-gpr"), sym("h4"), 2n, 3n], 235015266n],
    [[sym("v-dup-gpr"), sym("h8"), 4n, 5n], 1308757156n],
    [[sym("v-dup-gpr"), sym("s2"), 6n, 7n], 235146470n],
    [[sym("v-dup-gpr"), sym("s4"), 30n, 0n], 1308888094n],
    [[sym("v-dup-gpr"), sym("d2"), 31n, 16n], 1309150751n],
    [[sym("v-dup-elt"), sym("d2"), 0n, 31n, 0n], 1309149152n],
    [[sym("v-dup-elt"), sym("d2"), 1n, 2n, 1n], 1310196801n],
    [[sym("v-dup-elt"), sym("s4"), 3n, 4n, 3n], 1310459011n],
    [[sym("v-dup-elt"), sym("s2"), 5n, 6n, 0n], 235144389n],
    [[sym("v-dup-s"), 0n, 1n, 3n], 1578894368n],
    [[sym("v-dup-s"), 30n, 31n, 0n], 1577322494n],
    [[sym("v-dup-d"), 2n, 3n, 1n], 1578632290n],
    [[sym("v-dup-d"), 31n, 30n, 0n], 1577584607n],
    [[sym("v-umov-b"), 0n, 1n, 15n], 236928032n],
    [[sym("v-umov-b"), 16n, 31n, 0n], 234962928n],
    [[sym("v-umov-b"), 17n, 31n, 8n], 236011505n],
    [[sym("v-umov-h"), 2n, 3n, 7n], 236862562n],
    [[sym("v-umov-s"), 4n, 5n, 3n], 236731556n],
    [[sym("v-umov-d"), 6n, 7n, 1n], 1310211302n],
    [[sym("v-umov-d"), 16n, 31n, 0n], 1309163504n],
    [[sym("v-smov-b"), 0n, 1n, 15n], 1310665760n],
    [[sym("v-smov-b"), 16n, 31n, 0n], 1308700656n],
    [[sym("v-smov-h"), 2n, 3n, 7n], 1310600290n],
    [[sym("v-smov-s"), 4n, 5n, 3n], 1310469284n],
    [[sym("v-movi0"), 31n], 1862329375n],
    [[sym("v-movi0"), 0n], 1862329344n],
    [[sym("ldr-rq"), 0n, 1n, 2n, 0n], 1021470752n],
    [[sym("ldr-rq"), 3n, 4n, 5n, 1n], 1021671555n],
    [[sym("str-rq"), 6n, 7n, 8n, 0n], 1017669862n],
    [[sym("str-rq"), 30n, 16n, 17n, 1n], 1018264094n]
  ];
}

/**
 * NEON forms the A64 IR checker must reject: reserved or unknown arrangements, registers past 31, shifts outside
 * 1..esize, lane indices past the 128-bit register (including ones whose product with the lane width would wrap a
 * fixnum) and register-offset scales other than 0/1.
 */
export function xaBeA64NeonBadForms(): unknown {
  return [
    [sym("v-mul"), sym("d2"), 0n, 1n, 2n],
    [sym("v-mla"), sym("d2"), 0n, 1n, 2n],
    [sym("v-smin"), sym("d2"), 0n, 1n, 2n],
    [sym("v-smax"), sym("d2"), 0n, 1n, 2n],
    [sym("v-bsl"), sym("s4"), 0n, 1n, 2n],
    [sym("v-addv"), sym("s2"), 0n, 1n],
    [sym("v-addv"), sym("d2"), 0n, 1n],
    [sym("v-sminv"), sym("d2"), 0n, 1n],
    [sym("v-orr"), sym("s4"), 0n, 1n, 2n],
    [sym("v-fadd"), sym("b16"), 0n, 1n, 2n],
    [sym("v-fmla"), sym("h8"), 0n, 1n, 2n],
    [sym("v-add"), sym("q4"), 0n, 1n, 2n],
    [sym("v-add"), sym("s4"), 32n, 0n, 0n],
    [sym("v-ushr"), sym("b16"), 0n, 1n, 0n],
    [sym("v-ushr"), sym("b16"), 0n, 1n, 9n],
    [sym("v-usra"), sym("d2"), 0n, 1n, 65n],
    [sym("v-dup-elt"), sym("d2"), 0n, 1n, 2n],
    [sym("v-dup-elt"), sym("b16"), 0n, 1n, 16n],
    [sym("v-umov-b"), 0n, 1n, 16n],
    [sym("v-smov-s"), 0n, 1n, 4n],
    [sym("v-dup-d"), 0n, 1n, 2n],
    [sym("v-movi0"), 32n],
    [sym("ldr-rq"), 0n, 1n, 2n, 2n],
    [sym("v-dup-gpr"), sym("x2"), 0n, 1n],
    [sym("v-mov"), 0n, 32n],
    [sym("v-umov-d"), 0n, 1n, 18014398509481984n],
    [sym("v-umov-b"), 0n, 1n, 144115188075855872n],
    [sym("v-dup-elt"), sym("d2"), 0n, 1n, 1152921504606846975n]
  ];
}

/** Collect the table entries whose encoding differs from LLVM or which the checker rejects. */
export function xaBeA64NeonEncLoop(tbl: unknown, acc: unknown): unknown {
  if ((tbl === null)) {
    return reverse(acc);
  } else {
    const ins = head(head(tbl));
    const want = nth(1n, head(tbl));
    const got = xaBeA64InstWord(ins, 0n, new Map());
    const errs = xaBeA64ChkOneInst(ins, 0n, null);
    return xaBeA64NeonEncLoop(tail(tbl), ((al_equal(got, want) && (errs === null)) ? acc : cons([ins, want, got, errs], acc)));
  }
}

/** Collect the forms of `forms` that the checker wrongly accepts. */
export function xaBeA64NeonBadLoop(forms: unknown, acc: unknown): unknown {
  if ((forms === null)) {
    return reverse(acc);
  } else {
    return xaBeA64NeonBadLoop(tail(forms), ((xaBeA64ChkOneInst(head(forms), 0n, null) === null) ? cons(head(forms), acc) : acc));
  }
}

/** Whether instruction `ins` matches `pat` element-wise, the symbol `_` matching any element. */
export function xaBeA64InsMatchP(ins: unknown, pat: unknown): unknown {
  if ((pat === null)) {
    return al_bool((ins === null));
  } else if ((!pairp(ins))) {
    return null;
  } else if ((al_eq(head(pat), sym("_")) || al_equal(head(pat), head(ins)))) {
    return xaBeA64InsMatchP(tail(ins), tail(pat));
  } else {
    return null;
  }
}

/** Whether some instruction of `ir` matches `pat` (see xa-be-a64-ins-match-p). */
export function xaBeA64IrMatchP(ir: unknown, pat: unknown): unknown {
  if ((ir === null)) {
    return null;
  } else if (al_truthy(xaBeA64InsMatchP(head(ir), pat))) {
    return true;
  } else {
    return xaBeA64IrMatchP(tail(ir), pat);
  }
}

/** Concatenate a module's per-function IR lists. */
export function xaBeA64NeonCatIrs(irs: unknown, acc: unknown): unknown {
  if ((irs === null)) {
    return acc;
  } else {
    return xaBeA64NeonCatIrs(tail(irs), xaAppendFast(acc, head(irs)));
  }
}

/** Collect the patterns no instruction of `ir` matches. */
export function xaBeA64NeonMissingLoop(ir: unknown, pats: unknown, acc: unknown): unknown {
  if ((pats === null)) {
    return reverse(acc);
  } else {
    return xaBeA64NeonMissingLoop(ir, tail(pats), (al_truthy(xaBeA64IrMatchP(ir, head(pats))) ? acc : cons(head(pats), acc)));
  }
}

/**
 * AIR module whose f64x2/f32x4/i32x4/u8x16 `v.*` ops must take their NEON forms (i64x2 multiply and multiply-add keep
 * the lane emulation); its execution counterpart is the NEON step of tests/run_air_m5a_selftest.aln.
 */
export function xaBeA64NeonSelftestSrc(): unknown {
  return "(air-module a64_neon (attrs privileged)\n     (func n_f64 ((p ptr)) -> (f64)\n       (attrs (effects read write) noguard)\n       (block b0 ((p ptr))\n         (= (a (vec f64 2)) (v.load (type (vec f64 2)) p (i 0)))\n         (= (b (vec f64 2)) (v.load (type (vec f64 2)) p (i 16)))\n         (= (c (vec f64 2)) (v.fma a b a))\n         (= (d (vec f64 2)) (v.mul c b))\n         (= (e (vec f64 2)) (v.add d a))\n         (= (z (vec f64 2)) (v.broadcast (type (vec f64 2)) (f 0.0)))\n         (= (q (vec f64 2)) (v.cmpeq e z))\n         (v.store (type (vec f64 2)) p (i 32) q)\n         (= (k (vec f64 2)) (v.broadcast (type (vec f64 2)) (f 1.5)))\n         (v.store (type (vec f64 2)) p (i 48) k)\n         (= (h f64) (v.extract (type f64) e (i 1)))\n         (= (s f64) (v.reduce (sym add) (type (vec f64 2)) e))\n         (= (dv (vec f64 2)) (v.div e b))\n         (= (sq (vec f64 2)) (v.sqrt dv))\n         (v.store (type (vec f64 2)) p (i 64) sq)\n         (= (r f64) (l.fadd s h))\n         (ret r)))\n     (func n_f32 ((p ptr)) -> (f32)\n       (attrs (effects read write) noguard)\n       (block b0 ((p ptr))\n         (= (a (vec f32 4)) (v.load (type (vec f32 4)) p (i 0)))\n         (= (b (vec f32 4)) (v.fma a a a))\n         (= (w (vec f64 2)) (v.widen (type (vec f64 2)) b))\n         (v.store (type (vec f64 2)) p (i 16) w)\n         (= (s f32) (v.reduce (sym add) (type (vec f32 4)) b))\n         (ret s)))\n     (func n_i32 ((p ptr) (k i64)) -> (i64)\n       (attrs (effects read write) noguard)\n       (block b0 ((p ptr) (k i64))\n         (= (a (vec i32 4)) (v.load (type (vec i32 4)) p k))\n         (= (b (vec i32 4)) (v.mul a a))\n         (= (c (vec i32 4)) (v.fma a b a))\n         (= (d (vec i32 4)) (v.add c b))\n         (= (w (vec i64 2)) (v.widen (type (vec i64 2)) d))\n         (v.store (type (vec i64 2)) p k w)\n         (= (e i32) (v.extract (type i32) d (i 2)))\n         (= (s i32) (v.reduce (sym add) (type (vec i32 4)) d))\n         (= (s64 i64) (l.sext (type i64) s))\n         (= (e64 i64) (l.sext (type i64) e))\n         (= (r i64) (l.add s64 e64))\n         (ret r)))\n     (func n_u8 ((p ptr) (tg i64)) -> (i64)\n       (attrs (effects read) noguard)\n       (block b0 ((p ptr) (tg i64))\n         (= (tv (vec i8 16)) (v.broadcast (type (vec i8 16)) tg))\n         (= (a (vec i8 16)) (v.load (type (vec i8 16)) p (i 0)))\n         (= (e (vec i8 16)) (v.cmpeq a tv))\n         (= (g (vec i8 16)) (v.cmpgt tv a))\n         (= (o (vec i8 16)) (v.or e g))\n         (= (m i64) (v.movemask (type (vec i8 16)) o))\n         (= (lo i8) (v.reduce (sym min) (type (vec i8 16)) e))\n         (= (hi i8) (v.reduce (sym max) (type (vec i8 16)) e))\n         (= (lo64 i64) (l.sext (type i64) lo))\n         (= (hi64 i64) (l.sext (type i64) hi))\n         (= (r1 i64) (l.add m lo64))\n         (= (r i64) (l.add r1 hi64))\n         (ret r)))\n     (func n_i64 ((p ptr)) -> (i64)\n       (attrs (effects read write) noguard)\n       (block b0 ((p ptr))\n         (= (a (vec i64 2)) (v.load (type (vec i64 2)) p (i 0)))\n         (= (b (vec i64 2)) (v.mul a a))\n         (v.store (type (vec i64 2)) p (i 16) b)\n         (= (c (vec i64 2)) (v.fma a b a))\n         (v.store (type (vec i64 2)) p (i 32) c)\n         (= (x i64) (v.extract (type i64) b (i 1)))\n         (= (s i64) (v.reduce (sym add) (type (vec i64 2)) a))\n         (= (r i64) (l.add s x))\n         (ret r))))";
}

/** NEON instruction shapes the lowering of xa-be-a64-neon-selftest-src must produce (`_` = any operand). */
export function xaBeA64NeonLowerPats(): unknown {
  return [
    [sym("v-fmla"), sym("d2"), sym("_"), sym("_"), sym("_")],
    [sym("v-fmul"), sym("d2"), sym("_"), sym("_"), sym("_")],
    [sym("v-fadd"), sym("d2"), sym("_"), sym("_"), sym("_")],
    [sym("v-fcmeq"), sym("d2"), sym("_"), sym("_"), sym("_")],
    [sym("v-movi0"), sym("_")],
    [sym("v-dup-d"), sym("_"), sym("_"), 1n],
    [sym("v-dup-elt"), sym("d2"), sym("_"), 31n, 0n],
    [sym("v-faddp-d"), sym("_"), sym("_")],
    [sym("v-fmla"), sym("s4"), sym("_"), sym("_"), sym("_")],
    [sym("v-fcvtl"), sym("_"), sym("_")],
    [sym("v-fcvtl2"), 30n, sym("_")],
    [sym("fcvt-sd"), sym("_"), 31n],
    [sym("v-mul"), sym("s4"), sym("_"), sym("_"), sym("_")],
    [sym("v-mla"), sym("s4"), sym("_"), sym("_"), sym("_")],
    [sym("v-add"), sym("s4"), sym("_"), sym("_"), sym("_")],
    [sym("v-sxtl"), sym("_"), sym("_")],
    [sym("v-smov-s"), sym("_"), sym("_"), 2n],
    [sym("v-addv"), sym("s4"), 31n, sym("_")],
    [sym("v-smov-s"), sym("_"), 31n, 0n],
    [sym("v-dup-gpr"), sym("b16"), sym("_"), sym("_")],
    [sym("v-cmeq"), sym("b16"), sym("_"), sym("_"), sym("_")],
    [sym("v-cmgt"), sym("b16"), sym("_"), sym("_"), sym("_")],
    [sym("v-orr"), sym("b16"), sym("_"), sym("_"), sym("_")],
    [sym("v-ushr"), sym("b16"), 31n, sym("_"), 7n],
    [sym("v-usra"), sym("h8"), 31n, 31n, 7n],
    [sym("v-usra"), sym("s4"), 31n, 31n, 14n],
    [sym("v-usra"), sym("d2"), 31n, 31n, 28n],
    [sym("v-umov-b"), sym("_"), 31n, 0n],
    [sym("v-umov-b"), 17n, 31n, 8n],
    [sym("add-r-lsl"), sym("_"), sym("_"), 17n, 8n],
    [sym("v-sminv"), sym("b16"), 31n, sym("_")],
    [sym("v-smaxv"), sym("b16"), 31n, sym("_")],
    [sym("v-smov-b"), sym("_"), 31n, 0n],
    [sym("v-addp-d"), 31n, sym("_")],
    [sym("v-umov-d"), sym("_"), 31n, 0n],
    [sym("v-umov-d"), sym("_"), sym("_"), 1n],
    [sym("v-fdiv"), sym("d2"), sym("_"), sym("_"), sym("_")],
    [sym("v-fsqrt"), sym("d2"), sym("_"), sym("_")]
  ];
}

/**
 * Compile the NEON self-test module (full or fast RA) and return the problems: a compile error, the lowering shapes
 * it lacks, or an i64x2 multiply / multiply-add that left the lane emulation.
 */
export function xaBeA64NeonLowerCheck(fastP: unknown): unknown {
  const pr = xaAirParseStr(xaBeA64NeonSelftestSrc());
  const cr = (
    al_truthy(head(pr))
      ? xaBeA64CompileModOpts(tail(pr), new Map(), xaCmodNew(), fastP, true)
      : xaAirErr(("parse: " + al_str(tail(pr))))
  );
  const ir = (al_truthy(xaAirErrP(cr)) ? null : xaBeA64NeonCatIrs(nth(0n, tail(cr)), null));
  if (al_truthy(xaAirErrP(cr))) {
    return [sym("compile"), tail(cr)];
  } else if ((al_truthy(xaBeA64IrMatchP(ir, [sym("v-mul"), sym("d2"), sym("_"), sym("_"), sym("_")])) ||
    al_truthy(xaBeA64IrMatchP(ir, [sym("v-mla"), sym("d2"), sym("_"), sym("_"), sym("_")])))) {
    return [sym("i64-mul-not-emulated")];
  } else {
    return xaBeA64NeonMissingLoop(ir, (
      al_truthy(fastP)
        ? xaBeA64NeonLowerPats()
        : cons(
          [sym("ldr-rq"), sym("_"), sym("_"), sym("_"), 0n],
          cons([sym("str-rq"), sym("_"), sym("_"), sym("_"), 0n], xaBeA64NeonLowerPats())
        )
    ), null);
  }
}

/**
 * AArch64 NEON self-test: LLVM-checked encodings, checker rejections, and the NEON shapes of the v.* lowering under
 * both register allocators (i64x2 multiply stays emulated). Returns t or raises with the failures.
 */
export function xaBeA64NeonSelftest(): unknown {
  const encBad = xaBeA64NeonEncLoop(xaBeA64NeonEncTable(), null);
  const chkBad = xaBeA64NeonBadLoop(xaBeA64NeonBadForms(), null);
  const fullBad = xaBeA64NeonLowerCheck(null);
  const fastBad = xaBeA64NeonLowerCheck(true);
  if (((encBad === null) && (chkBad === null) && (fullBad === null) && (fastBad === null))) {
    return true;
  } else {
    throw new Error(("a64 NEON selftest failed: " + formatSexp([sym("enc"), encBad, sym("chk"), chkBad, sym("full"), fullBad, sym("fast"), fastBad])));
  }
}

/** Selftest helper: generate dense AIR switch arm text `(k (blk))` for keys lo..hi-1. */
export function xaBeA64JtblArmsText(k: unknown, hi: unknown, blk: unknown, acc: unknown): unknown {
  if ((k >= hi)) {
    return stringJoin(reverse(acc), " ");
  } else {
    return xaBeA64JtblArmsText(al_wrap((k + 1n)), hi, blk, cons(("(" + (al_str(k) + (" (" + (blk + "))")))), acc));
  }
}

/** Selftest helper: true when an AArch64 IR list contains `(cmp-i _ imm)`. */
export function xaBeA64IrHasCmpIP(ir: unknown, imm: unknown): unknown {
  if ((ir === null)) {
    return null;
  } else if ((pairp(head(ir)) && al_eq(head(head(ir)), sym("cmp-i")) && al_equal(nth(2n, head(ir)), imm))) {
    return true;
  } else {
    return xaBeA64IrHasCmpIP(tail(ir), imm);
  }
}

/**
 * Self-test for AArch64 cold-safepoint l.alloc, direct jump-tables (incl. i8 mask safety),
 * shifted-reg/madd/cmp-select isel fusions, new D/Q pair + shifted-ALU encodings, and peephole wins.
 */
export function xaBeA64P4CodegenSelftest(): unknown {
  const _exactArmv8WordEncodingsVals = xaBeA64P4CodegenSelftestExactArmv8WordEncodings();
  const encOk = head(_exactArmv8WordEncodingsVals);
  const cspOk = nth(1n, _exactArmv8WordEncodingsVals);
  const jtOk = nth(2n, _exactArmv8WordEncodingsVals);
  const fusOk = nth(3n, _exactArmv8WordEncodingsVals);
  const _peepholeUnitChecksJumpVals = xaBeA64P4CodegenSelftestPeepholeUnitChecksJump();
  const pOut = head(_peepholeUnitChecksJumpVals);
  const peepOk = nth(1n, _peepholeUnitChecksJumpVals);
  const peepSndOk = nth(2n, _peepholeUnitChecksJumpVals);
  const badLdp = nth(3n, _peepholeUnitChecksJumpVals);
  if ((al_truthy(encOk) &&
    al_truthy(cspOk) &&
    al_truthy(jtOk) &&
    al_truthy(fusOk) &&
    al_truthy(peepOk) &&
    al_truthy(peepSndOk) &&
    (head(badLdp) === null))) {
    return true;
  } else {
    throw new Error(("a64 p4 codegen selftest failed: " + formatSexp(
  [
    sym("enc"),
    encOk,
    sym("csp"),
    cspOk,
    sym("jt"),
    jtOk,
    sym("fus"),
    fusOk,
    sym("peep"),
    peepOk,
    sym("peep-snd"),
    peepSndOk,
    sym("bad-ldp"),
    head(badLdp),
    sym("p-out"),
    pOut
  ]
)));
  }
}

/**
 * Check segment of `xa-be-a64-p4-codegen-selftest`: Exact ARMv8 word encodings verified against objdump
 * Evaluates bindings `enc-ok` through `fus-ok` in order and returns the list (enc-ok csp-ok jt-ok fus-ok) consumed by later checks.
 */
// local
function xaBeA64P4CodegenSelftestExactArmv8WordEncodings(): unknown {
  const encOk = (
    al_bool((xaBeA64InstWord([sym("stp-d-off"), 8n, 9n, 29n, -2n], 0n, null) === 1832855464n)) &&
    (
      al_bool((xaBeA64InstWord([sym("ldp-d-off"), 8n, 9n, 29n, -2n], 0n, null) === 1837049768n)) &&
      (
        al_bool((xaBeA64InstWord([sym("stp-q-off"), 0n, 1n, 0n, 2n], 0n, null) === 2902524928n)) &&
        (
          al_bool((xaBeA64InstWord([sym("ldp-q-off"), 0n, 1n, 1n, -2n], 0n, null) === 2910782496n)) &&
          (
            al_bool((xaBeA64InstWord([sym("add-r-lsr"), 0n, 1n, 2n, 5n], 0n, null) === 2336363552n)) &&
            (
              al_bool((xaBeA64InstWord([sym("add-r-asr"), 0n, 1n, 2n, 5n], 0n, null) === 2340557856n)) &&
              (
                al_bool((xaBeA64InstWord([sym("sub-r-lsr"), 0n, 1n, 2n, 5n], 0n, null) === 3410105376n)) &&
                (
                  al_bool((xaBeA64InstWord([sym("sub-r-asr"), 0n, 1n, 2n, 5n], 0n, null) === 3414299680n)) &&
                  (
                    al_bool((xaBeA64InstWord([sym("and-r-lsl"), 0n, 1n, 2n, 5n], 0n, null) === 2315392032n)) &&
                    (
                      al_bool((xaBeA64InstWord([sym("and-r-lsr"), 0n, 1n, 2n, 5n], 0n, null) === 2319586336n)) &&
                      (
                        al_bool((xaBeA64InstWord([sym("and-r-asr"), 0n, 1n, 2n, 5n], 0n, null) === 2323780640n)) &&
                        (
                          al_bool((xaBeA64InstWord([sym("orr-r-lsl"), 0n, 1n, 2n, 5n], 0n, null) === 2852262944n)) &&
                          (
                            al_bool((xaBeA64InstWord([sym("orr-r-lsr"), 0n, 1n, 2n, 5n], 0n, null) === 2856457248n)) &&
                            (
                              al_bool((xaBeA64InstWord([sym("orr-r-asr"), 0n, 1n, 2n, 5n], 0n, null) === 2860651552n)) &&
                              (
                                al_bool((xaBeA64InstWord([sym("eor-r-lsl"), 0n, 1n, 2n, 5n], 0n, null) === 3389133856n)) &&
                                (
                                  al_bool((xaBeA64InstWord([sym("eor-r-lsr"), 0n, 1n, 2n, 5n], 0n, null) === 3393328160n)) &&
                                  al_bool((xaBeA64InstWord([sym("eor-r-asr"), 0n, 1n, 2n, 5n], 0n, null) === 3397522464n))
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
  );
  const cspSrc = "(air-module a64_csp_test\n              (func cons5 ((a val) (b val) (c val) (d val) (e val) (f f64)) -> (val f64)\n                (attrs (effects read write alloc move hp) (caps))\n                (block entry ((a val) (b val) (c val) (d val) (e val) (f f64))\n                  (= (p1 ptr) (l.alloc (i 24) (i 6152)))\n                  (l.store (type val) p1 (i 8) a)\n                  (l.store (type val) p1 (i 16) b)\n                  (= (v1 val) (l.tag p1 (i 1)))\n                  (= (p2 ptr) (l.alloc (i 24) (i 6152)))\n                  (l.store (type val) p2 (i 8) c)\n                  (l.store (type val) p2 (i 16) d)\n                  (= (v2 val) (l.tag p2 (i 1)))\n                  (= (p3 ptr) (l.alloc (i 24) (i 6152)))\n                  (l.store (type val) p3 (i 8) v1)\n                  (l.store (type val) p3 (i 16) e)\n                  (= (v3 val) (l.tag p3 (i 1)))\n                  (= (p4 ptr) (l.alloc (i 24) (i 6152)))\n                  (l.store (type val) p4 (i 8) v2)\n                  (l.store (type val) p4 (i 16) v3)\n                  (= (v4 val) (l.tag p4 (i 1)))\n                  (ret v4 f))))";
  const cspPr = xaAirParseStr(cspSrc);
  const cspMod = (
    al_truthy(head(cspPr))
      ? tail(cspPr)
      : (() => { throw new Error(("a64 csp parse: " + tail(cspPr))); })()
  );
  const cspTgt = xaAirRaTargetA64();
  const cspMir = xaBeA64BuildMir(head(xaAirModFuncs(cspMod)), cspTgt);
  const cspRa = xaAirRaAllocateOpts(nth(0n, cspMir), cspTgt, true);
  const cspCr = xaBeA64CompileModOpts(cspMod, new Map(), xaCmodNew(), null, true);
  const cspIr = (al_truthy(xaAirErrP(cspCr)) ? null : nth(0n, nth(0n, tail(cspCr))));
  const cspOk = (
    (!al_truthy(xaAirErrP(cspCr)))
      ? (
        pairp(xaAirRaResSavePlan(cspRa))
          ? (al_truthy(xaBeA64IrHasOpP(cspIr, sym("bl"))) ? xaBeA64IrHasOpP(cspIr, sym("stp-off")) : null)
          : null
      )
      : null
  );
  const jtblSrc = stringJoin(
    [
      "(air-module a64_jtbl_mask",
      "(func sw_i8 ((a i8)) -> (i64) (block entry ((a i8))",
      "(= (x i8) (l.and a (i 128))) (switch x",
      xaBeA64JtblArmsText(0n, 64n, "b0", null),
      "(128 (b1)) (default (bd)))) (block b0 () (ret (i 10))) (block b1 () (ret (i 128)))",
      "(block bd () (ret (i 42))))",
      "(func sw_i64 ((a i64)) -> (i64) (block entry ((a i64))",
      "(= (x i64) (l.and a (i 7))) (switch x",
      xaBeA64JtblArmsText(0n, 8n, "b0", null),
      "(default (bd)))) (block b0 () (ret (i 1))) (block bd () (ret (i 2)))))"
    ],
    " "
  );
  const jtPr = xaAirParseStr(jtblSrc);
  const jtCr = (
    al_truthy(head(jtPr))
      ? xaBeA64CompileModOpts(tail(jtPr), new Map(), xaCmodNew(), null, true)
      : xaAirErr("jt parse")
  );
  const jtIrs = (al_truthy(xaAirErrP(jtCr)) ? null : nth(0n, tail(jtCr)));
  const jtOk = (
    pairp(jtIrs)
      ? (
        pairp(tail(jtIrs))
          ? (
            al_truthy(xaBeA64IrHasOpP(nth(0n, jtIrs), sym("ldr-rx")))
              ? (
                al_truthy(xaBeA64IrHasCmpIP(nth(0n, jtIrs), 129n))
                  ? (
                    al_truthy(xaBeA64IrHasOpP(nth(1n, jtIrs), sym("ldr-rx")))
                      ? al_bool((!(al_truthy(xaBeA64IrHasCmpIP(nth(1n, jtIrs), 8n)))))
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
  const fusSrc = "(air-module a64_fus_test\n              (func fus_all ((a i64) (b i64) (c i64)) -> (i64)\n                (attrs (effects) (caps))\n                (block entry ((a i64) (b i64) (c i64))\n                  (= (lt b1) (l.ult a (i 4)))\n                  (= (cl i64) (l.select lt a (i 4)))\n                  (= (sh i64) (l.shl b (i 5)))\n                  (= (xr i64) (l.xor cl sh))\n                  (= (sh2 i64) (l.shr xr (i 16)))\n                  (= (bf i64) (l.and sh2 (i 127)))\n                  (= (p1 i64) (l.mul a b))\n                  (= (m1 i64) (l.add p1 bf))\n                  (= (p2 i64) (l.mul b c))\n                  (= (m2 i64) (l.sub m1 p2))\n                  (= (ng i64) (l.sub (i 0) m2))\n                  (ret ng))))";
  const fusPr = xaAirParseStr(fusSrc);
  const fusCr = (
    al_truthy(head(fusPr))
      ? xaBeA64CompileModOpts(tail(fusPr), new Map(), xaCmodNew(), null, true)
      : xaAirErr("fus parse")
  );
  const fusIr = (al_truthy(xaAirErrP(fusCr)) ? null : nth(0n, nth(0n, tail(fusCr))));
  const fusOk = (
    (!al_truthy(xaAirErrP(fusCr)))
      ? (
        (!(al_truthy(xaBeA64IrHasOpP(fusIr, sym("cset")))))
          ? (
            al_truthy(xaBeA64IrHasOpP(fusIr, sym("csel")))
              ? (
                al_truthy(xaBeA64IrHasOpP(fusIr, sym("eor-r-lsl")))
                  ? (
                    al_truthy(xaBeA64IrHasOpP(fusIr, sym("ubfm")))
                      ? (
                        al_truthy(xaBeA64IrHasOpP(fusIr, sym("madd")))
                          ? (al_truthy(xaBeA64IrHasOpP(fusIr, sym("msub"))) ? xaBeA64IrHasOpP(fusIr, sym("neg-r")) : null)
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
  return [encOk, cspOk, jtOk, fusOk];
}

/**
 * Check segment of `xa-be-a64-p4-codegen-selftest`: Peephole unit checks (jump-thread, mov-op/mem fwd, retarget, ubfx, ext-m, tst->tbz, mov...
 * Evaluates bindings `p-out` through `bad-ldp` in order and returns the list (p-out peep-ok peep-snd-ok bad-ldp) consumed by later checks.
 */
// local
function xaBeA64P4CodegenSelftestPeepholeUnitChecksJump(): unknown {
  const pOut = xaBeA64Peephole(
    [
      [sym("lbl"), "p4_fn"],
      [sym("mov-rr"), 1n, 0n],
      [sym("and-bm"), 1n, 1n, 0n, 2n],
      [sym("add-i"), 2n, 0n, 14n],
      [sym("add-i"), 2n, 0n, 14n],
      [sym("movz"), 16n, 6152n, 0n],
      [sym("movz"), 16n, 6152n, 0n],
      [sym("ubfm"), 3n, 0n, 16n, 63n],
      [sym("and-bm"), 3n, 3n, 0n, 6n],
      [sym("v-smov-b"), 4n, 0n, 0n],
      [sym("sbfm"), 4n, 4n, 0n, 7n],
      [sym("add-i"), 5n, 0n, 1n],
      [sym("mov-rr"), 6n, 5n],
      [sym("mov-rr"), 5n, 1n],
      [sym("str-x"), 16n, 2n, 24n],
      [sym("str-x"), 4n, 2n, 40n],
      [sym("str-x"), 6n, 2n, 56n],
      [sym("str-x"), 5n, 2n, 72n],
      [sym("tst-bm"), 0n, 61n, 0n],
      [sym("bcond"), "eq", 101n],
      [sym("lbl"), 100n],
      [sym("b"), 102n],
      [sym("lbl"), 101n],
      [sym("stur-q"), 30n, 29n, -32n],
      [sym("ldur-q"), 30n, 29n, -32n],
      [sym("ldur-q"), 1n, 0n, 0n],
      [sym("ldur-q"), 2n, 0n, 16n],
      [sym("ldur-x"), 0n, 0n, 0n],
      [sym("ldur-x"), 1n, 0n, 8n],
      [sym("stur-x"), 1n, 2n, 8n],
      [sym("stur-x"), 3n, 2n, 16n],
      [sym("add-r"), 7n, 0n, 1n],
      [sym("ldur-x"), 7n, 7n, 0n],
      [sym("add-r-lsl"), 8n, 0n, 1n, 3n],
      [sym("ldur-x"), 8n, 8n, 0n],
      [sym("mov-rr"), 2n, 1n],
      [sym("cmp-i"), 2n, 7n],
      [sym("bcond"), "eq", 102n],
      [sym("and-bm"), 2n, 2n, 0n, 2n],
      [sym("mov-rr"), 16n, 2n],
      [sym("stur-x"), 16n, 29n, -48n],
      [sym("lbl"), 102n],
      [sym("movz"), 0n, 7n, 0n],
      [sym("str-x"), 31n, 28n, 224n],
      [sym("ret")]
    ]
  );
  const ld65k = reverse(xaBeA64EmitLoadOffOnto(sym("x"), 16n, 28n, 65496n, 17n, null));
  const peepOk = (
    al_truthy(xaBeA64IrHasExactOpP(pOut, [sym("and-bm"), 1n, 0n, 0n, 2n]))
      ? (
        (xaBeA64IrCountOpLoop(pOut, sym("add-i"), 0n) === 2n)
          ? (
            (xaBeA64IrCountOpLoop(pOut, sym("movz"), 0n) === 2n)
              ? (
                al_truthy(xaBeA64IrHasExactOpP(pOut, [sym("ubfm"), 3n, 0n, 16n, 22n]))
                  ? (
                    (!(al_truthy(xaBeA64IrHasOpP(pOut, sym("sbfm")))))
                      ? (
                        al_truthy(xaBeA64IrHasExactOpP(pOut, [sym("add-i"), 6n, 0n, 1n]))
                          ? (
                            al_truthy(xaBeA64IrHasExactOpP(pOut, [sym("tbnz"), 0n, 3n, 102n]))
                              ? (
                                (!(al_truthy(xaBeA64IrHasOpP(pOut, sym("tst-bm")))))
                                  ? (
                                    (!(al_truthy(xaBeA64IrHasExactOpP(pOut, [sym("ldur-q"), 30n, 29n, -32n]))))
                                      ? (
                                        al_truthy(xaBeA64IrHasExactOpP(pOut, [sym("ldp-q-off"), 1n, 2n, 0n, 0n]))
                                          ? (
                                            al_truthy(xaBeA64IrHasExactOpP(pOut, [sym("ldur-x"), 0n, 0n, 0n]))
                                              ? (
                                                al_truthy(xaBeA64IrHasExactOpP(pOut, [sym("ldur-x"), 1n, 0n, 8n]))
                                                  ? (
                                                    al_truthy(xaBeA64IrHasExactOpP(pOut, [sym("stp-off"), 1n, 3n, 2n, 1n]))
                                                      ? (
                                                        al_truthy(xaBeA64IrHasExactOpP(pOut, [sym("stur-x"), 2n, 29n, -48n]))
                                                          ? (
                                                            al_truthy(xaBeA64IrHasExactOpP(pOut, [sym("ldr-rx"), 7n, 0n, 1n, 0n]))
                                                              ? (
                                                                al_truthy(xaBeA64IrHasExactOpP(pOut, [sym("ldr-rx"), 8n, 0n, 1n, 1n]))
                                                                  ? (
                                                                    al_truthy(xaBeA64IrHasExactOpP(pOut, [sym("cmp-i"), 1n, 7n]))
                                                                      ? (
                                                                        al_truthy(xaBeA64IrHasExactOpP(pOut, [sym("and-bm"), 2n, 1n, 0n, 2n]))
                                                                          ? (
                                                                            (xaListLen(ld65k) === 2n)
                                                                              ? (
                                                                                al_truthy(xaBeA64IrHasExactOpP(ld65k, [sym("add-i12"), 16n, 28n, 15n]))
                                                                                  ? xaBeA64IrHasExactOpP(ld65k, [sym("ldr-x"), 16n, 16n, 4056n])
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
                  )
                  : null
              )
              : null
          )
          : null
      )
      : null
  );
  const pBX16 = xaBeA64Peephole(
    [
      [sym("lbl"), "f_bx16"],
      [sym("mov-rr"), 16n, 1n],
      [sym("stur-x"), 2n, 16n, 0n],
      [sym("b"), 10n],
      [sym("lbl"), 20n],
      [sym("ret")],
      [sym("lbl"), 10n],
      [sym("mov-rr"), 0n, 16n],
      [sym("ret")]
    ]
  );
  const pBRx17 = xaBeA64Peephole(
    [
      [sym("lbl"), "f_brx17"],
      [sym("add-r-lsl"), 17n, 20n, 3n, 3n],
      [sym("stur-x"), 16n, 17n, 0n],
      [sym("b"), 12n],
      [sym("lbl"), 22n],
      [sym("ret")],
      [sym("lbl"), 12n],
      [sym("add-i"), 0n, 17n, 16n],
      [sym("ret")]
    ]
  );
  const pOvlQ = xaBeA64Peephole(
    [
      [sym("lbl"), "f_ovlq"],
      [sym("stur-q"), 0n, 29n, -64n],
      [sym("stur-q"), 1n, 29n, -72n],
      [sym("ldur-q"), 0n, 29n, -64n],
      [sym("ret")]
    ]
  );
  const pOvlX = xaBeA64Peephole(
    [
      [sym("lbl"), "f_ovlx"],
      [sym("stur-x"), 0n, 29n, -16n],
      [sym("stur-x"), 1n, 29n, -20n],
      [sym("ldur-x"), 0n, 29n, -16n],
      [sym("ret")]
    ]
  );
  const peepSndOk = (
    al_truthy(xaBeA64IrHasExactOpP(pBX16, [sym("mov-rr"), 16n, 1n]))
      ? (
        al_truthy(xaBeA64IrHasExactOpP(pBRx17, [sym("add-r-lsl"), 17n, 20n, 3n, 3n]))
          ? (
            al_truthy(xaBeA64IrHasExactOpP(pOvlQ, [sym("ldur-q"), 0n, 29n, -64n]))
              ? (
                al_truthy(xaBeA64IrHasExactOpP(pOvlX, [sym("ldur-x"), 0n, 29n, -16n]))
                  ? (
                    al_truthy(xaBeA64InsFpBelowP([sym("add-r"), 1n, 2n, 29n], -8n))
                      ? xaBeA64InsFpBelowP([sym("ldr-rx"), 1n, 2n, 29n, 0n], -8n)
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
  const badLdp = xaBeA64CheckIrOpts(
    [[sym("lbl"), "f"], [sym("ldp-off"), 1n, 1n, 29n, -2n], [sym("ret")]],
    null,
    0n,
    true
  );
  return [pOut, peepOk, peepSndOk, badLdp];
}

/**
 * Self-test for Round 2 AArch64 encodings, fast bitmask encoder, peephole/liveness DCE/retarget/fusions,
 * 1-apart LDP/STP + xzr STP pairing, isel (`csinc`/`csinv`/`cmp-i12`/`adds-i12`), shared epilogue, and MV clamp fix.
 */
export function xaBeA64R2CodegenSelftest(): unknown {
  const _exactArmv8WordEncodingsVals = xaBeA64R2CodegenSelftestExactArmv8WordEncodings();
  const encOk = head(_exactArmv8WordEncodingsVals);
  const adrOk = nth(1n, _exactArmv8WordEncodingsVals);
  const bmOk = nth(2n, _exactArmv8WordEncodingsVals);
  const r2P = nth(3n, _exactArmv8WordEncodingsVals);
  const peep2Ok = nth(4n, _exactArmv8WordEncodingsVals);
  const _fullAirLCompilationVals = xaBeA64R2CodegenSelftestFullAirLCompilation();
  const irIsel = head(_fullAirLCompilationVals);
  const irEpi = nth(1n, _fullAirLCompilationVals);
  const iselOk = nth(2n, _fullAirLCompilationVals);
  const badAadd = nth(3n, _fullAirLCompilationVals);
  const badAstr = nth(4n, _fullAirLCompilationVals);
  const badCmps = nth(5n, _fullAirLCompilationVals);
  const revHp = nth(6n, _fullAirLCompilationVals);
  const revFl = nth(7n, _fullAirLCompilationVals);
  const revAl = nth(8n, _fullAirLCompilationVals);
  const revTr = nth(9n, _fullAirLCompilationVals);
  const revGcBl = nth(10n, _fullAirLCompilationVals);
  const revGcTr = nth(11n, _fullAirLCompilationVals);
  const revFpMv = nth(12n, _fullAirLCompilationVals);
  const _gX29DerivedRegistersVals = xaBeA64R2CodegenSelftestX29Derived();
  const revFpSub = head(_gX29DerivedRegistersVals);
  const revXzr = nth(1n, _gX29DerivedRegistersVals);
  const revFpAlias = nth(2n, _gX29DerivedRegistersVals);
  const revFpOff = nth(3n, _gX29DerivedRegistersVals);
  const revFpLoop = nth(4n, _gX29DerivedRegistersVals);
  const revOk = xaBeA64R2CodegenSelftestRevOk(revHp, revFl, revAl, revTr, revGcBl, revGcTr, revFpMv, revFpSub, revXzr, revFpAlias, revFpOff, revFpLoop);
  if ((al_truthy(encOk) &&
    al_truthy(adrOk) &&
    al_truthy(bmOk) &&
    al_truthy(peep2Ok) &&
    al_truthy(iselOk) &&
    al_truthy(revOk) &&
    (head(badAadd) === null) &&
    (head(badAstr) === null) &&
    (head(badCmps) === null))) {
    return true;
  } else {
    throw new Error(("a64 r2 codegen selftest failed: " + formatSexp(
  [
    sym("enc"),
    encOk,
    sym("adr"),
    adrOk,
    sym("bm"),
    bmOk,
    sym("peep2"),
    peep2Ok,
    sym("isel"),
    iselOk,
    sym("rev"),
    revOk,
    sym("baadd"),
    head(badAadd),
    sym("bastr"),
    head(badAstr),
    sym("bcmps"),
    head(badCmps),
    sym("r2-p"),
    r2P,
    sym("rev-hp"),
    revHp,
    sym("rev-fl"),
    revFl,
    sym("rev-al"),
    revAl,
    sym("rev-tr"),
    revTr,
    sym("ir-isel"),
    irIsel,
    sym("ir-epi"),
    irEpi
  ]
)));
  }
}

/**
 * Check segment of `xa-be-a64-r2-codegen-selftest`: Exact ARMv8 word encodings verified against GNU objdump -D -b binary -m aarch64
 * Evaluates bindings `enc-ok` through `peep2-ok` in order and returns the list (enc-ok adr-ok bm-ok r2-p peep2-ok) consumed by later checks.
 */
// local
function xaBeA64R2CodegenSelftestExactArmv8WordEncodings(): unknown {
  const encOk = (
    al_bool((xaBeA64InstWord([sym("csinc"), 0n, 1n, 2n, "eq"], 0n, null) === 2592212000n)) &&
    (
      al_bool((xaBeA64InstWord([sym("csinv"), 0n, 1n, 2n, "ne"], 0n, null) === 3665956896n)) &&
      (
        al_bool((xaBeA64InstWord([sym("csneg"), 0n, 1n, 1n, "ge"], 0n, null) === 3665929248n)) &&
        (
          al_bool((xaBeA64InstWord([sym("cmp-i12"), 0n, 1n], 0n, null) === 4047504415n)) &&
          (
            al_bool((xaBeA64InstWord([sym("cmn-i12"), 0n, 1n], 0n, null) === 2973762591n)) &&
            (
              al_bool((xaBeA64InstWord([sym("adds-i12"), 0n, 1n, 1n], 0n, null) === 2973762592n)) &&
              (
                al_bool((xaBeA64InstWord([sym("subs-i12"), 0n, 1n, 1n], 0n, null) === 4047504416n)) &&
                (
                  al_bool((xaBeA64InstWord([sym("cmp-r-lsl"), 0n, 1n, 3n], 0n, null) === 3942714399n)) &&
                  (
                    al_bool((xaBeA64InstWord([sym("cmp-r-lsr"), 0n, 1n, 3n], 0n, null) === 3946908703n)) &&
                    (
                      al_bool((xaBeA64InstWord([sym("cmp-r-asr"), 0n, 1n, 3n], 0n, null) === 3951103007n)) &&
                      (
                        al_bool((xaBeA64InstWord([sym("tst-r-lsl"), 0n, 1n, 3n], 0n, null) === 3925937183n)) &&
                        (
                          al_bool((xaBeA64InstWord([sym("tst-r-lsr"), 0n, 1n, 3n], 0n, null) === 3930131487n)) &&
                          (
                            al_bool((xaBeA64InstWord([sym("tst-r-asr"), 0n, 1n, 3n], 0n, null) === 3934325791n)) &&
                            al_bool((xaBeA64InstWord([sym("bic-r"), 0n, 1n, 2n], 0n, null) === 2317484064n))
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
  );
  const lblsA = mapPut(new Map(), "rt_val_t", cons(4259856n, null));
  const wAldr = xaBeA64AdrpLdrWords(0n, "rt_val_t", 4194480n, lblsA);
  const wAadd = xaBeA64AdrpAddWords(0n, "rt_val_t", 5n, 4194480n, lblsA);
  const wAstr = xaBeA64AdrpStrWords(1n, 2n, "rt_val_t", 4194480n, lblsA);
  const xaoExp = xaBeA64XaoWidenExtBcond(
    [
      [sym("adr-ldr-x"), 0n, "rt_val_t"],
      [sym("adr-lbl-add"), 1n, "xstr_0", 2n],
      [sym("adr-str-x"), 3n, 4n, "rt_val_t"]
    ],
    new Map(),
    null
  );
  const adrOk = (
    (head(wAldr) === 2415919232n)
      ? (
        (tail(wAldr) === 4181723136n)
          ? (
            (head(wAadd) === 2415919232n)
              ? (
                (tail(wAadd) === 2432717824n)
                  ? (
                    (head(wAstr) === 2415919234n)
                      ? (
                        (tail(wAstr) === 4177528897n)
                          ? (
                            al_truthy(xaBeA64IrHasExactOpP(xaoExp, [sym("adr-lbl"), 0n, "rt_val_t"]))
                              ? (
                                al_truthy(xaBeA64IrHasExactOpP(xaoExp, [sym("ldr-x"), 0n, 0n, 0n]))
                                  ? (
                                    al_truthy(xaBeA64IrHasExactOpP(xaoExp, [sym("add-i"), 1n, 1n, 2n]))
                                      ? xaBeA64IrHasExactOpP(xaoExp, [sym("str-x"), 3n, 4n, 0n])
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
              )
              : null
          )
          : null
      )
      : null
  );
  const bmOk = (
    al_equal(xaBeA64EncodeBitmask(7n), [1n, 0n, 2n]) &&
    (
      al_equal(xaBeA64EncodeBitmask(-8n), [1n, 61n, 60n]) &&
      (
        al_equal(xaBeA64EncodeBitmask(15n), [1n, 0n, 3n]) &&
        (
          al_equal(xaBeA64EncodeBitmask(-16n), [1n, 60n, 59n]) &&
          (
            al_equal(xaBeA64EncodeBitmask(255n), [1n, 0n, 7n]) &&
            (
              al_equal(xaBeA64EncodeBitmask(65535n), [1n, 0n, 15n]) &&
              (
                al_equal(xaBeA64EncodeBitmask(4294967295n), [1n, 0n, 31n]) &&
                (
                  al_equal(xaBeA64EncodeBitmask(248n), [1n, 61n, 4n]) &&
                  (
                    al_equal(xaBeA64EncodeBitmask(-2n), [1n, 63n, 62n]) &&
                    (
                      al_equal(xaBeA64EncodeBitmask(-65536n), [1n, 48n, 47n]) &&
                      (
                        al_bool((xaBeA64EncodeBitmask(0n) === null)) &&
                        (al_bool((xaBeA64EncodeBitmask(-1n) === null)) && al_bool((xaBeA64EncodeBitmask(5n) === null)))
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
  );
  const r2P = xaBeA64Peephole(
    [
      [sym("lbl"), "r2_fn"],
      [sym("add-i"), 9n, 0n, 99n],
      [sym("cmp-i"), 1n, 0n],
      [sym("cset"), 10n, "lt"],
      [sym("neg-r"), 11n, 1n],
      [sym("cmp-i"), 10n, 0n],
      [sym("csel"), 1n, 11n, 1n, "ne"],
      [sym("cmp-i"), 2n, 0n],
      [sym("cset"), 12n, "gt"],
      [sym("add-r"), 2n, 2n, 12n],
      [sym("mvn-r"), 13n, 3n],
      [sym("and-r"), 3n, 2n, 13n],
      [sym("ubfm"), 4n, 1n, 61n, 60n],
      [sym("and-bm"), 4n, 4n, 61n, 60n],
      [sym("ubfm"), 6n, 3n, 8n, 7n],
      [sym("sbfm"), 6n, 6n, 56n, 63n],
      [sym("ubfm"), 7n, 4n, 61n, 60n],
      [sym("cmp-r"), 6n, 7n],
      [sym("bcond"), "eq", 20n],
      [sym("movz"), 16n, 0n, 0n],
      [sym("stur-x"), 16n, 29n, -16n],
      [sym("stur-x"), 6n, 29n, -8n],
      [sym("ldur-x"), 14n, 29n, -32n],
      [sym("add-i"), 0n, 4n, 1n],
      [sym("ldur-x"), 15n, 29n, -24n],
      [sym("adr-lbl"), 16n, "rt_val_t"],
      [sym("ldr-x"), 16n, 16n, 0n],
      [sym("add-r"), 0n, 0n, 14n],
      [sym("add-r"), 0n, 0n, 15n],
      [sym("add-r"), 0n, 0n, 16n],
      [sym("add-r"), 0n, 0n, 1n],
      [sym("add-r"), 0n, 0n, 2n],
      [sym("add-r"), 0n, 0n, 3n],
      [sym("add-i"), 5n, 0n, 8n],
      [sym("stur-x"), 2n, 29n, -48n],
      [sym("mov-rr"), 0n, 5n],
      [sym("lbl"), 20n],
      [sym("str-x"), 31n, 28n, 224n],
      [sym("ret")]
    ]
  );
  const r2Haz = xaBeA64PeepPairLdst(
    [[sym("stur-x"), 16n, 29n, -8n], [sym("movz"), 16n, 7n, 0n], [sym("stur-x"), 16n, 29n, -16n]],
    null
  );
  const peep2Ok = (
    (!(al_truthy(xaBeA64IrHasExactOpP(r2P, [sym("add-i"), 9n, 0n, 99n]))))
      ? (
        al_truthy(xaBeA64IrHasExactOpP(r2P, [sym("add-i"), 0n, 0n, 8n]))
          ? (
            (!(al_truthy(xaBeA64IrHasExactOpP(r2P, [sym("mov-rr"), 0n, 5n]))))
              ? (
                al_truthy(xaBeA64IrHasExactOpP(r2P, [sym("csneg"), 1n, 1n, 1n, "ge"]))
                  ? (
                    al_truthy(xaBeA64IrHasExactOpP(r2P, [sym("csinc"), 2n, 2n, 2n, "le"]))
                      ? (
                        al_truthy(xaBeA64IrHasExactOpP(r2P, [sym("bic-r"), 3n, 2n, 3n]))
                          ? (
                            (!(al_truthy(xaBeA64IrHasOpP(r2P, sym("and-bm")))))
                              ? (
                                al_truthy(xaBeA64IrHasExactOpP(r2P, [sym("sbfm"), 6n, 3n, 0n, 7n]))
                                  ? (
                                    al_truthy(xaBeA64IrHasExactOpP(r2P, [sym("cmp-r-lsl"), 6n, 4n, 3n]))
                                      ? (
                                        al_truthy(xaBeA64IrHasExactOpP(r2P, [sym("stp-off"), 31n, 6n, 29n, -2n]))
                                          ? (
                                            al_truthy(xaBeA64IrHasExactOpP(r2P, [sym("ldp-off"), 14n, 15n, 29n, -4n]))
                                              ? (
                                                al_truthy(xaBeA64IrHasExactOpP(r2P, [sym("adr-ldr-x"), 16n, "rt_val_t"]))
                                                  ? al_bool((!(al_truthy(xaBeA64IrHasOpP(r2Haz, sym("stp-off"))))))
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
      )
      : null
  );
  return [encOk, adrOk, bmOk, r2P, peep2Ok];
}

/**
 * Check segment of `xa-be-a64-r2-codegen-selftest`: Full AIR-L compilation checks: cmp-i12/cmn-i12/adds-i12, select->csinc/csinv, shared ep...
 * Evaluates bindings `r2-src` through `rev-fp-mv` in order and returns the list (ir-isel ir-epi isel-ok bad-aadd bad-astr bad-cmps rev-hp rev-fl rev-al rev-tr rev-gc-bl rev-gc-tr rev-fp-mv) consumed by later checks.
 */
// local
function xaBeA64R2CodegenSelftestFullAirLCompilation(): unknown {
  const r2Src = "(air-module a64_r2_isel\n              (func callee ((x val)) -> (val val)\n                (attrs (effects) (caps))\n                (block entry ((x val)) (ret x x)))\n              (func r2_isel ((x i64) (y i64)) -> (i64)\n                (attrs (effects) (caps))\n                (block entry ((x i64) (y i64))\n                  (= (c1 b1) (l.eq x (i 4096)))\n                  (= (s1 i64) (l.select c1 y (i 1)))\n                  (= (c2 b1) (l.eq s1 (i -4096)))\n                  (= (s2 i64) (l.select c2 (i -1) s1))\n                  (= ((s3 i64) (ov b1)) (l.add.ovf s2 (i 4096)))\n                  (ret s3)))\n              (func r2_epi ((x val) (n i64)) -> (val)\n                (attrs (effects read write alloc move hp trap) (caps))\n                (block entry ((x val) (n i64))\n                  (= ((r0 val) (r1 val)) (call (sym callee) x))\n                  (= (c1 b1) (l.eq n (i 1)))\n                  (br c1 (b1) (b2)))\n                (block b1 () (ret r0))\n                (block b2 ()\n                  (= (c2 b1) (l.eq n (i 2)))\n                  (br c2 (b3) (b4)))\n                (block b3 () (attrs cold) (ret r1))\n                (block b4 () (attrs cold) (ret x))))";
  const r2Pr = xaAirParseStr(r2Src);
  const r2Mod = (
    al_truthy(head(r2Pr))
      ? tail(r2Pr)
      : (() => { throw new Error(("r2 parse: " + tail(r2Pr))); })()
  );
  const r2Fmap = mapPut(mapPut(mapPut(new Map(), "callee", ["xfn_callee", "xclo_callee", 1n]), "r2_isel", ["xfn_r2_isel", "xclo_r2_isel", 2n]), "r2_epi", ["xfn_r2_epi", "xclo_r2_epi", 2n]);
  const r2Cr = xaBeA64CompileModOpts(r2Mod, r2Fmap, xaCmodNew(), null, true);
  const r2Irs = (al_truthy(xaAirErrP(r2Cr)) ? null : nth(0n, tail(r2Cr)));
  const irIsel = (pairp(r2Irs) ? nth(1n, r2Irs) : null);
  const irEpi = (pairp(r2Irs) ? nth(2n, r2Irs) : null);
  const iselOk = (
    (!al_truthy(xaAirErrP(r2Cr)))
      ? (
        al_truthy(xaBeA64IrHasOpP(irIsel, sym("cmp-i12")))
          ? (
            al_truthy(xaBeA64IrHasOpP(irIsel, sym("cmn-i12")))
              ? (
                al_truthy(xaBeA64IrHasOpP(irIsel, sym("adds-i12")))
                  ? (
                    al_truthy(xaBeA64IrHasOpP(irIsel, sym("csinc")))
                      ? (
                        al_truthy(xaBeA64IrHasOpP(irIsel, sym("csinv")))
                          ? (
                            al_bool((xaBeA64IrCountOpLoop(irEpi, sym("ret"), 0n) === 1n)) &&
                            al_bool((xaBeA64IrCountOpLoop(irEpi, sym("csel"), 0n) === 1n))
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
      )
      : null
  );
  const badAadd = xaBeA64CheckIrOpts(
    [[sym("lbl"), "f"], [sym("adr-lbl-add"), 0n, "xstr_0", 8n], [sym("ret")]],
    null,
    0n,
    true
  );
  const badAstr = xaBeA64CheckIrOpts(
    [[sym("lbl"), "f"], [sym("adr-str-x"), 1n, 1n, "rt_val_t"], [sym("ret")]],
    null,
    0n,
    true
  );
  const badCmps = xaBeA64CheckIrOpts(
    [[sym("lbl"), "f"], [sym("cmp-r-lsl"), 0n, 1n, 64n], [sym("ret")]],
    null,
    0n,
    true
  );
  const revHp = xaBeA64Peephole(
    [
      [sym("lbl"), "rev_hp"],
      [sym("add-i"), 27n, 27n, 24n],
      [sym("mov-rr"), 0n, 27n],
      [sym("add-i"), 26n, 26n, 16n],
      [sym("ldr-x"), 1n, 26n, 0n],
      [sym("bl"), "rt_gc_run"],
      [sym("str-x"), 31n, 28n, 224n],
      [sym("ret")]
    ]
  );
  const revFl = xaBeA64Peephole(
    [
      [sym("lbl"), "rev_fl"],
      [sym("cmp-i"), 0n, 1n],
      [sym("cset"), 2n, "eq"],
      [sym("cmp-i"), 2n, 0n],
      [sym("csel"), 1n, 3n, 4n, "ne"],
      [sym("lbl"), 10n],
      [sym("bcond"), "eq", 10n],
      [sym("mov-rr"), 0n, 1n],
      [sym("str-x"), 31n, 28n, 224n],
      [sym("ret")]
    ]
  );
  const revAl = xaBeA64Peephole(
    [
      [sym("lbl"), "rev_al"],
      [sym("adr-lbl"), 0n, "rt_gc_run"],
      [sym("ldr-x"), 0n, 0n, 0n],
      [sym("str-x"), 31n, 28n, 224n],
      [sym("ret")]
    ]
  );
  const revTr = xaBeA64Peephole(
    [
      [sym("lbl"), "rev_tr"],
      [sym("adr-lbl"), 16n, 10n],
      [sym("str-x"), 16n, 28n, 208n],
      [sym("add-i"), 19n, 0n, 5n],
      [sym("b"), "rt_err_type"],
      [sym("lbl"), 10n],
      [sym("mov-rr"), 0n, 19n],
      [sym("str-x"), 31n, 28n, 224n],
      [sym("ret")]
    ]
  );
  const revGcBl = xaBeA64Peephole(
    [
      [sym("lbl"), "rev_gc_bl"],
      [sym("movz"), 19n, 7n, 0n],
      [sym("movz"), 20n, 7n, 0n],
      [sym("bl"), "rt_arena_exit"],
      [sym("ldp-off"), 19n, 20n, 29n, -4n],
      [sym("mov-rr"), 31n, 29n],
      [sym("ldp-post"), 29n, 30n, 31n, 2n],
      [sym("str-x"), 31n, 28n, 224n],
      [sym("ret")]
    ]
  );
  const revGcTr = xaBeA64Peephole([[sym("lbl"), "rev_gc_tr"], [sym("movz"), 21n, 7n, 0n], [sym("b"), "rt_err_type"]]);
  const revFpMv = xaBeA64Peephole(
    [
      [sym("lbl"), "rev_fp_mv"],
      [sym("movz"), 1n, 11n, 0n],
      [sym("stur-x"), 1n, 29n, -16n],
      [sym("mov-rr"), 2n, 29n],
      [sym("movz"), 3n, 22n, 0n],
      [sym("stur-x"), 3n, 2n, -16n],
      [sym("ldur-x"), 0n, 29n, -16n],
      [sym("str-x"), 31n, 28n, 224n],
      [sym("ret")]
    ]
  );
  return [
    irIsel,
    irEpi,
    iselOk,
    badAadd,
    badAstr,
    badCmps,
    revHp,
    revFl,
    revAl,
    revTr,
    revGcBl,
    revGcTr,
    revFpMv
  ];
}

/**
 * Check segment of `xa-be-a64-r2-codegen-selftest`: (g) x29-derived registers (rev-4 R10 LOW-1): a store through a copy/offset of x29 made...
 * Evaluates bindings `rev-fp-sub` through `rev-fp-loop` in order and returns the list (rev-fp-sub rev-xzr rev-fp-alias rev-fp-off rev-fp-loop) consumed by later checks.
 */
// local
function xaBeA64R2CodegenSelftestX29Derived(): unknown {
  const revFpSub = xaBeA64Peephole(
    [
      [sym("lbl"), "rev_fp_sub"],
      [sym("movz"), 1n, 11n, 0n],
      [sym("stur-x"), 1n, 29n, -16n],
      [sym("subs-i"), 2n, 29n, 16n],
      [sym("movz"), 3n, 22n, 0n],
      [sym("stur-x"), 3n, 2n, 0n],
      [sym("ldur-x"), 0n, 29n, -16n],
      [sym("str-x"), 31n, 28n, 224n],
      [sym("ret")]
    ]
  );
  const revXzr = xaBeA64Peephole(
    [
      [sym("lbl"), "rev_xzr"],
      [sym("ubfm"), 1n, 0n, 61n, 60n],
      [sym("and-bm"), 31n, 1n, 61n, 60n],
      [sym("mov-rr"), 0n, 1n],
      [sym("str-x"), 31n, 28n, 224n],
      [sym("ret")]
    ]
  );
  const revFpAlias = xaBeA64Peephole(
    [
      [sym("lbl"), "rev_fp_alias"],
      [sym("mov-rr"), 2n, 29n],
      [sym("movz"), 1n, 11n, 0n],
      [sym("stur-x"), 1n, 29n, -16n],
      [sym("movz"), 3n, 22n, 0n],
      [sym("stur-x"), 3n, 2n, -16n],
      [sym("ldur-x"), 0n, 29n, -16n],
      [sym("str-x"), 31n, 28n, 224n],
      [sym("ret")]
    ]
  );
  const revFpOff = xaBeA64Peephole(
    [
      [sym("lbl"), "rev_fp_off"],
      [sym("sub-i"), 2n, 29n, 16n],
      [sym("movz"), 1n, 11n, 0n],
      [sym("stur-x"), 1n, 29n, -16n],
      [sym("movz"), 3n, 22n, 0n],
      [sym("stur-x"), 3n, 2n, 0n],
      [sym("ldur-x"), 0n, 29n, -16n],
      [sym("str-x"), 31n, 28n, 224n],
      [sym("ret")]
    ]
  );
  const revFpLoop = xaBeA64Peephole(
    [
      [sym("lbl"), "rev_fp_loop"],
      [sym("movz"), 19n, 0n, 0n],
      [sym("lbl"), 13n],
      [sym("movz"), 1n, 11n, 0n],
      [sym("stur-x"), 1n, 29n, -16n],
      [sym("movz"), 3n, 22n, 0n],
      [sym("stur-x"), 3n, 19n, -16n],
      [sym("ldur-x"), 0n, 29n, -16n],
      [sym("mov-rr"), 19n, 29n],
      [sym("cbnz"), 0n, 13n],
      [sym("str-x"), 31n, 28n, 224n],
      [sym("ret")]
    ]
  );
  return [revFpSub, revXzr, revFpAlias, revFpOff, revFpLoop];
}

/**
 * Check segment of `xa-be-a64-r2-codegen-selftest`: indirect entries: a `br` target (non-local label) and an address-taken catch handler en...
 * Evaluates bindings `rev-fp-esc` through `rev-ok` in order and returns `rev-ok`.
 */
// local
function xaBeA64R2CodegenSelftestRevOk(revHp: unknown, revFl: unknown, revAl: unknown, revTr: unknown, revGcBl: unknown, revGcTr: unknown, revFpMv: unknown, revFpSub: unknown, revXzr: unknown, revFpAlias: unknown, revFpOff: unknown, revFpLoop: unknown): unknown {
  const revFpEsc = xaBeA64Peephole(
    [
      [sym("lbl"), "rev_fp_esc"],
      [sym("sub-i"), 2n, 29n, 16n],
      [sym("str-x"), 2n, 5n, 0n],
      [sym("movz"), 1n, 11n, 0n],
      [sym("stur-x"), 1n, 29n, -16n],
      [sym("ldr-x"), 4n, 5n, 0n],
      [sym("movz"), 3n, 22n, 0n],
      [sym("stur-x"), 3n, 4n, 0n],
      [sym("ldur-x"), 0n, 29n, -16n],
      [sym("str-x"), 31n, 28n, 224n],
      [sym("ret")]
    ]
  );
  const revFpCs = xaBeA64Peephole(
    [
      [sym("lbl"), "rev_fp_cs"],
      [sym("mov-rr"), 19n, 29n],
      [sym("bl"), "rt_fp_any"],
      [sym("movz"), 1n, 11n, 0n],
      [sym("stur-x"), 1n, 29n, -16n],
      [sym("movz"), 3n, 22n, 0n],
      [sym("stur-x"), 3n, 19n, -16n],
      [sym("ldur-x"), 0n, 29n, -16n],
      [sym("str-x"), 31n, 28n, 224n],
      [sym("ret")]
    ]
  );
  const revFpBr = xaBeA64Peephole(
    [
      [sym("lbl"), "rev_fp_br"],
      [sym("mov-rr"), 19n, 29n],
      [sym("ldr-x"), 16n, 28n, 8n],
      [sym("br"), 16n],
      [sym("lbl"), "rev_fp_br_t"],
      [sym("movz"), 1n, 11n, 0n],
      [sym("stur-x"), 1n, 29n, -16n],
      [sym("movz"), 3n, 22n, 0n],
      [sym("stur-x"), 3n, 19n, -16n],
      [sym("ldur-x"), 0n, 29n, -16n],
      [sym("str-x"), 31n, 28n, 224n],
      [sym("ret")]
    ]
  );
  const revFpCatch = xaBeA64Peephole(
    [
      [sym("lbl"), "rev_fp_catch"],
      [sym("mov-rr"), 19n, 29n],
      [sym("adr-lbl"), 0n, ".Lrev_fp_h"],
      [sym("bl"), "rt_fp_try"],
      [sym("b"), ".Lrev_fp_out"],
      [sym("lbl"), ".Lrev_fp_h"],
      [sym("movz"), 1n, 11n, 0n],
      [sym("stur-x"), 1n, 29n, -16n],
      [sym("movz"), 3n, 22n, 0n],
      [sym("stur-x"), 3n, 19n, -16n],
      [sym("ldur-x"), 0n, 29n, -16n],
      [sym("lbl"), ".Lrev_fp_out"],
      [sym("str-x"), 31n, 28n, 224n],
      [sym("ret")]
    ]
  );
  const revFpAlloca = xaBeA64PeepholeEx(
    [
      [sym("lbl"), "rev_fp_alloca"],
      [sym("sub-i"), 2n, 29n, 128n],
      [sym("sub-i"), 4n, 29n, 16n],
      [sym("movz"), 1n, 11n, 0n],
      [sym("stur-x"), 1n, 29n, -16n],
      [sym("movz"), 3n, 22n, 0n],
      [sym("str-x"), 3n, 2n, 0n],
      [sym("ldur-x"), 0n, 29n, -16n],
      [sym("stur-x"), 3n, 4n, -8n],
      [sym("ldur-x"), 5n, 29n, -16n],
      [sym("add-r"), 0n, 0n, 5n],
      [sym("str-x"), 31n, 28n, 224n],
      [sym("ret")]
    ],
    -64n,
    true
  );
  const revFpHeap = xaBeA64Peephole(
    [
      [sym("lbl"), "rev_fp_heap"],
      [sym("sub-i12"), 17n, 29n, 1n],
      [sym("stur-x"), 6n, 17n, -16n],
      [sym("add-i"), 17n, 5n, 8n],
      [sym("movz"), 1n, 11n, 0n],
      [sym("stur-x"), 1n, 29n, -16n],
      [sym("movz"), 3n, 22n, 0n],
      [sym("str-x"), 3n, 17n, 0n],
      [sym("str-x"), 3n, 7n, 8n],
      [sym("ldur-x"), 0n, 29n, -16n],
      [sym("str-x"), 31n, 28n, 224n],
      [sym("ret")]
    ]
  );
  const revOk = (
    al_truthy(xaBeA64IrHasExactOpP(revHp, [sym("add-i"), 27n, 27n, 24n]))
      ? (
        al_truthy(xaBeA64IrHasExactOpP(revHp, [sym("mov-rr"), 0n, 27n]))
          ? (
            al_truthy(xaBeA64IrHasExactOpP(revHp, [sym("add-i"), 26n, 26n, 16n]))
              ? (
                al_truthy(xaBeA64IrHasExactOpP(revFl, [sym("cmp-i"), 2n, 0n]))
                  ? (
                    al_truthy(xaBeA64IrHasExactOpP(revFl, [sym("cset"), 2n, "eq"]))
                      ? (
                        (!al_truthy(xaBeA64PeepAligned8LblP("rt_gc_run")))
                          ? (
                            (!al_truthy(xaBeA64PeepAligned8LblP("rt_gc_entry")))
                              ? (
                                (!al_truthy(xaBeA64PeepAligned8LblP("rt_cli_file_arg")))
                                  ? (
                                    (!al_truthy(xaBeA64PeepAligned8LblP("rt_val_to_i64")))
                                      ? (
                                        al_truthy(xaBeA64PeepAligned8LblP("rt_val_t"))
                                          ? (
                                            al_truthy(xaBeA64PeepAligned8LblP("rt_val_empty_str"))
                                              ? (
                                                al_truthy(xaBeA64PeepAligned8LblP("rt_cli_argc"))
                                                  ? (
                                                    (!(al_truthy(xaBeA64IrHasOpP(revAl, sym("adr-ldr-x")))))
                                                      ? (
                                                        al_truthy(xaBeA64IrHasExactOpP(revAl, [sym("adr-lbl"), 0n, "rt_gc_run"]))
                                                          ? (
                                                            al_truthy(xaBeA64IrHasExactOpP(revTr, [sym("add-i"), 19n, 0n, 5n]))
                                                              ? (
                                                                al_truthy(xaBeA64IrHasExactOpP(revGcBl, [sym("movz"), 19n, 7n, 0n]))
                                                                  ? (
                                                                    al_truthy(xaBeA64IrHasExactOpP(revGcBl, [sym("movz"), 20n, 7n, 0n]))
                                                                      ? (
                                                                        al_truthy(xaBeA64IrHasExactOpP(revGcTr, [sym("movz"), 21n, 7n, 0n]))
                                                                          ? (
                                                                            al_truthy(xaBeA64IrHasExactOpP(revFpMv, [sym("ldur-x"), 0n, 29n, -16n]))
                                                                              ? (
                                                                                al_truthy(xaBeA64IrHasExactOpP(revFpSub, [sym("ldur-x"), 0n, 29n, -16n]))
                                                                                  ? (
                                                                                    (!(al_truthy(xaBeA64IrHasExactOpP(revXzr, [sym("mov-rr"), 31n, 1n]))))
                                                                                      ? (
                                                                                        al_truthy(xaBeA64IrHasExactOpP(revFpAlias, [sym("ldur-x"), 0n, 29n, -16n]))
                                                                                          ? (
                                                                                            al_truthy(xaBeA64IrHasExactOpP(revFpOff, [sym("ldur-x"), 0n, 29n, -16n]))
                                                                                              ? (
                                                                                                al_truthy(xaBeA64IrHasExactOpP(revFpLoop, [sym("ldur-x"), 0n, 29n, -16n]))
                                                                                                  ? (
                                                                                                    al_truthy(xaBeA64IrHasExactOpP(revFpEsc, [sym("ldur-x"), 0n, 29n, -16n]))
                                                                                                      ? (
                                                                                                        al_truthy(xaBeA64IrHasExactOpP(revFpCs, [sym("ldur-x"), 0n, 29n, -16n]))
                                                                                                          ? (
                                                                                                            al_truthy(xaBeA64IrHasExactOpP(revFpBr, [sym("ldur-x"), 0n, 29n, -16n]))
                                                                                                              ? (
                                                                                                                al_truthy(xaBeA64IrHasExactOpP(revFpCatch, [sym("ldur-x"), 0n, 29n, -16n]))
                                                                                                                  ? (
                                                                                                                    (!(al_truthy(xaBeA64IrHasExactOpP(revFpAlloca, [sym("ldur-x"), 0n, 29n, -16n]))))
                                                                                                                      ? (
                                                                                                                        al_truthy(xaBeA64IrHasExactOpP(revFpAlloca, [sym("ldur-x"), 5n, 29n, -16n]))
                                                                                                                          ? al_bool((!(al_truthy(xaBeA64IrHasExactOpP(revFpHeap, [sym("ldur-x"), 0n, 29n, -16n])))))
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
                  )
                  : null
              )
              : null
          )
          : null
      )
      : null
  );
  return revOk;
}

/**
 * Unit & adversarial regression tests for Round 3 AArch64 codegen: callee-saved remapping + frameless leaf recovery,
 * early-exit shrink-wrapping (with BTBL trap framing & swap hazard rejection), tbz/tbnz #63, ubfx/sbfx, LHS shift-cmp,
 * narrow-load boxed char cmp, spilled-base ldr-rx/str-rx, trap DCE, rt_tail_guard_chk x11 liveness, and dup mvclr removal.
 */
export function xaBeA64R3CodegenSelftest(): unknown {
  const _peepholeRound3CmpVals = xaBeA64R3CodegenSelftestPeepholeRound3Cmp();
  const r3P = head(_peepholeRound3CmpVals);
  const peep3Ok = nth(1n, _peepholeRound3CmpVals);
  const frUnc = nth(2n, _peepholeRound3CmpVals);
  const rcsLeaf = nth(3n, _peepholeRound3CmpVals);
  const rcsOk = nth(4n, _peepholeRound3CmpVals);
  const frCnt = nth(5n, _peepholeRound3CmpVals);
  const swOut = nth(6n, _peepholeRound3CmpVals);
  const swHaz = nth(7n, _peepholeRound3CmpVals);
  const swOk = xaBeA64R3CodegenSelftestSwOk(frUnc, frCnt, swOut, swHaz);
  const _fullAirLCompilationVals = xaBeA64R3CodegenSelftestFullAirLCompilation(frCnt);
  const irR3 = head(_fullAirLCompilationVals);
  const isel3Ok = nth(1n, _fullAirLCompilationVals);
  const mv3Ok = nth(2n, _fullAirLCompilationVals);
  if ((al_truthy(peep3Ok) &&
    al_truthy(rcsOk) &&
    al_truthy(swOk) &&
    al_truthy(isel3Ok) &&
    al_truthy(mv3Ok))) {
    return true;
  } else {
    throw new Error(("a64 r3 codegen selftest failed: " + formatSexp(
  [
    sym("peep3"),
    peep3Ok,
    sym("rcs"),
    rcsOk,
    sym("sw"),
    swOk,
    sym("isel3"),
    isel3Ok,
    sym("mv3"),
    mv3Ok,
    sym("r3-p"),
    r3P,
    sym("rcs-leaf"),
    rcsLeaf,
    sym("sw-out"),
    swOut,
    sym("sw-haz"),
    swHaz,
    sym("ir-r3"),
    irR3
  ]
)));
  }
}

/**
 * Check segment of `xa-be-a64-r3-codegen-selftest`: Peephole Round 3: cmp-i 0 + b.lt/b.ge -> tbnz/tbz #63, 1-bit and-bm+cbz -> tbz,
 * Evaluates bindings `r3-p` through `sw-haz` in order and returns the list (r3-p peep3-ok fr-unc rcs-leaf rcs-ok fr-cnt sw-out sw-haz) consumed by later checks.
 */
// local
function xaBeA64R3CodegenSelftestPeepholeRound3Cmp(): unknown {
  const r3P = xaBeA64Peephole(
    [
      [sym("lbl"), "r3_fn"],
      [sym("cmp-i"), 0n, 0n],
      [sym("bcond"), "lt", 10n],
      [sym("and-bm"), 4n, 1n, 62n, 0n],
      [sym("cbz"), 4n, 10n],
      [sym("and-bm"), 5n, 2n, 0n, 10n],
      [sym("ubfm"), 2n, 5n, 10n, 63n],
      [sym("ubfm"), 6n, 3n, 48n, 47n],
      [sym("sbfm"), 3n, 6n, 24n, 63n],
      [sym("ubfm"), 7n, 1n, 61n, 60n],
      [sym("cmp-r"), 7n, 2n],
      [sym("bcond"), "lt", 10n],
      [sym("ldr-rb"), 8n, 1n, 2n, 0n],
      [sym("ubfm"), 8n, 8n, 61n, 60n],
      [sym("cmp-i"), 8n, 736n],
      [sym("bcond"), "eq", 20n],
      [sym("mov-rr"), 9n, 0n],
      [sym("bl"), "rt_err_pair"],
      [sym("brk"), 0n],
      [sym("lbl"), 10n],
      [sym("str-x"), 31n, 28n, 224n],
      [sym("add-r"), 0n, 2n, 3n],
      [sym("str-x"), 31n, 28n, 224n],
      [sym("ret")],
      [sym("lbl"), 20n],
      [sym("movz"), 11n, 5n, 0n],
      [sym("bl"), "rt_tail_guard_chk"],
      [sym("str-x"), 31n, 28n, 224n],
      [sym("ret")]
    ]
  );
  const peep3Ok = (
    al_truthy(xaBeA64IrHasExactOpP(r3P, [sym("tbnz"), 0n, 63n, 10n]))
      ? (
        al_truthy(xaBeA64IrHasExactOpP(r3P, [sym("tbz"), 1n, 2n, 10n]))
          ? (
            al_truthy(xaBeA64IrHasExactOpP(r3P, [sym("ubfm"), 2n, 2n, 10n, 10n]))
              ? (
                al_truthy(xaBeA64IrHasExactOpP(r3P, [sym("sbfm"), 3n, 3n, 8n, 47n]))
                  ? (
                    al_truthy(xaBeA64IrHasExactOpP(r3P, [sym("cmp-r-lsl"), 2n, 1n, 3n]))
                      ? (
                        al_truthy(xaBeA64IrHasExactOpP(r3P, [sym("bcond"), "gt", 10n]))
                          ? (
                            al_truthy(xaBeA64IrHasExactOpP(r3P, [sym("cmp-i"), 8n, 92n]))
                              ? (
                                (!(al_truthy(xaBeA64IrHasExactOpP(r3P, [sym("mov-rr"), 9n, 0n]))))
                                  ? (
                                    al_truthy(xaBeA64IrHasExactOpP(r3P, [sym("movz"), 11n, 5n, 0n]))
                                      ? al_bool((xaBeA64IrCountOpLoop(r3P, sym("str-x"), 0n) === 2n))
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
              )
              : null
          )
          : null
      )
      : null
  );
  const frUnc = [
    sym("a64-frame"),
    null,
    null,
    0n,
    0n,
    0n,
    0n,
    ["x19"],
    [cons("x19", -16n)],
    [cons("x23", -24n)],
    null,
    new Map(),
    -48n,
    -64n,
    -80n,
    -96n,
    96n,
    new Map(),
    null,
    new Map(),
    null,
    0n,
    0n,
    new Map(),
    32n,
    new Map()
  ];
  const irLeafCs = [
    [sym("lbl"), "r3_leaf"],
    [sym("ldr-x"), 16n, 28n, 504n],
    [sym("cmp-sp"), 31n, 16n],
    [sym("bcond"), "ls", "rt_sb_stack_err"],
    [sym("stp-pre"), 29n, 30n, 31n, -2n],
    [sym("mov-rr"), 29n, 31n],
    [sym("sub-i"), 31n, 31n, 32n],
    [sym("stur-x"), 31n, 29n, -8n],
    [sym("stp-off"), 23n, 19n, 29n, -3n],
    [sym("mov-rr"), 19n, 0n],
    [sym("add-i"), 23n, 1n, 5n],
    [sym("cbz"), 19n, 10n],
    [sym("add-r"), 0n, 19n, 23n],
    [sym("str-x"), 31n, 28n, 224n],
    [sym("ldp-off"), 23n, 19n, 29n, -3n],
    [sym("mov-rr"), 31n, 29n],
    [sym("ldp-post"), 29n, 30n, 31n, 2n],
    [sym("ret")],
    [sym("lbl"), 10n],
    [sym("bl"), "rt_err_type"],
    [sym("brk"), 0n]
  ];
  const rcsLeaf = xaBeA64RemapCalleeSaved(irLeafCs, frUnc, null, null, new Map());
  const irCatchCs = [
    [sym("lbl"), "r3_catch"],
    [sym("stp-pre"), 29n, 30n, 31n, -2n],
    [sym("mov-rr"), 29n, 31n],
    [sym("sub-i"), 31n, 31n, 32n],
    [sym("stur-x"), 31n, 29n, -8n],
    [sym("stp-off"), 23n, 19n, 29n, -3n],
    [sym("adr-lbl"), 16n, 10n],
    [sym("str-x"), 16n, 28n, 208n],
    [sym("mov-rr"), 19n, 0n],
    [sym("add-i"), 23n, 1n, 5n],
    [sym("add-r"), 0n, 19n, 23n],
    [sym("lbl"), 10n],
    [sym("str-x"), 31n, 28n, 224n],
    [sym("ldp-off"), 23n, 19n, 29n, -3n],
    [sym("mov-rr"), 31n, 29n],
    [sym("ldp-post"), 29n, 30n, 31n, 2n],
    [sym("ret")]
  ];
  const rcsCatch = xaBeA64RemapCalleeSaved(irCatchCs, frUnc, null, null, new Map());
  const rcsOk = (
    (!(al_truthy(xaBeA64IrHasOpP(rcsLeaf, sym("stp-off")))))
      ? (
        (!(al_truthy(xaBeA64IrHasOpP(rcsLeaf, sym("ldp-off")))))
          ? (
            (!(al_truthy(xaBeA64IrHasOpP(rcsLeaf, sym("ldp-post")))))
              ? (
                (!al_truthy(xaBeA64IrUsesNegFpP(rcsLeaf)))
                  ? (
                    al_truthy(xaBeA64IrHasExactOpP(rcsLeaf, [sym("stp-pre"), 29n, 30n, 31n, -2n]))
                      ? (
                        al_truthy(head(xaBeA64CheckIrOpts(rcsLeaf, null, 0n, null)))
                          ? (
                            al_truthy(xaBeA64IrHasOpP(rcsCatch, sym("stp-off")))
                              ? xaBeA64IrHasOpP(rcsCatch, sym("ldp-off"))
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
      )
      : null
  );
  const frCnt = [
    sym("a64-frame"),
    true,
    null,
    2n,
    0n,
    3n,
    2n,
    ["x19", "x20"],
    null,
    null,
    null,
    new Map(),
    -48n,
    -64n,
    -80n,
    -96n,
    96n,
    new Map(),
    null,
    new Map(),
    null,
    0n,
    0n,
    new Map(),
    32n,
    new Map()
  ];
  const irSwIn = [
    [sym("lbl"), "r3_sw"],
    [sym("ldr-x"), 16n, 28n, 504n],
    [sym("cmp-sp"), 31n, 16n],
    [sym("bcond"), "ls", "rt_sb_stack_err"],
    [sym("stp-pre"), 29n, 30n, 31n, -2n],
    [sym("mov-rr"), 29n, 31n],
    [sym("sub-i"), 31n, 31n, 48n],
    [sym("movz"), 16n, 3n, 0n],
    [sym("stur-x"), 16n, 29n, -8n],
    [sym("stp-off"), 20n, 19n, 29n, -3n],
    [sym("movz"), 16n, 7n, 0n],
    [sym("stur-x"), 16n, 29n, -32n],
    [sym("tst-bm"), 0n, 0n, 2n],
    [sym("bcond"), "ne", 10n],
    [sym("mov-rr"), 19n, 0n],
    [sym("mov-rr"), 20n, 1n],
    [sym("cbz"), 19n, 20n],
    [sym("bl"), "rt_alloc"],
    [sym("add-r"), 0n, 0n, 20n],
    [sym("str-x"), 31n, 28n, 224n],
    [sym("ldp-off"), 20n, 19n, 29n, -3n],
    [sym("mov-rr"), 31n, 29n],
    [sym("ldp-post"), 29n, 30n, 31n, 2n],
    [sym("ret")],
    [sym("lbl"), 20n],
    [sym("mov-rr"), 0n, 20n],
    [sym("str-x"), 31n, 28n, 224n],
    [sym("ldp-off"), 20n, 19n, 29n, -3n],
    [sym("mov-rr"), 31n, 29n],
    [sym("ldp-post"), 29n, 30n, 31n, 2n],
    [sym("ret")],
    [sym("lbl"), 10n],
    [sym("bl"), "rt_err_type"],
    [sym("brk"), 0n]
  ];
  const swOut = head(xaBeA64ShrinkWrap(irSwIn, frCnt, null, null, xaCmodNew()));
  const irSwHaz = [
    [sym("lbl"), "r3_swhaz"],
    [sym("stp-pre"), 29n, 30n, 31n, -2n],
    [sym("mov-rr"), 29n, 31n],
    [sym("sub-i"), 31n, 31n, 32n],
    [sym("stur-x"), 31n, 29n, -8n],
    [sym("stp-off"), 20n, 19n, 29n, -3n],
    [sym("mov-rr"), 19n, 0n],
    [sym("mov-rr"), 20n, 1n],
    [sym("cbz"), 2n, 20n],
    [sym("bl"), "rt_alloc"],
    [sym("str-x"), 31n, 28n, 224n],
    [sym("ldp-off"), 20n, 19n, 29n, -3n],
    [sym("mov-rr"), 31n, 29n],
    [sym("ldp-post"), 29n, 30n, 31n, 2n],
    [sym("ret")],
    [sym("lbl"), 20n],
    [sym("mov-rr"), 0n, 20n],
    [sym("add-r"), 0n, 0n, 19n],
    [sym("str-x"), 31n, 28n, 224n],
    [sym("ldp-off"), 20n, 19n, 29n, -3n],
    [sym("mov-rr"), 31n, 29n],
    [sym("ldp-post"), 29n, 30n, 31n, 2n],
    [sym("ret")]
  ];
  const swHaz = head(xaBeA64ShrinkWrap(irSwHaz, frUnc, true, null, xaCmodNew()));
  return [r3P, peep3Ok, frUnc, rcsLeaf, rcsOk, frCnt, swOut, swHaz];
}

/**
 * Check segment of `xa-be-a64-r3-codegen-selftest`: Regression #1: multi-insn movz/movk x16 entry constant MUST NOT split across prologue
 * Evaluates bindings `ir-sw-x16a` through `sw-ok` in order and returns `sw-ok`.
 */
// local
function xaBeA64R3CodegenSelftestSwOk(frUnc: unknown, frCnt: unknown, swOut: unknown, swHaz: unknown): unknown {
  const irSwX16a = [
    [sym("lbl"), "r3_sw_x16a"],
    [sym("ldr-x"), 16n, 28n, 504n],
    [sym("cmp-sp"), 31n, 16n],
    [sym("bcond"), "ls", "rt_sb_stack_err"],
    [sym("stp-pre"), 29n, 30n, 31n, -2n],
    [sym("mov-rr"), 29n, 31n],
    [sym("sub-i"), 31n, 31n, 32n],
    [sym("stur-x"), 31n, 29n, -8n],
    [sym("stp-off"), 20n, 19n, 29n, -3n],
    [sym("movz"), 16n, 46080n, 0n],
    [sym("movk"), 16n, 37282n, 1n],
    [sym("cmp-r"), 0n, 16n],
    [sym("bcond"), "eq", 20n],
    [sym("movz"), 16n, 1n, 0n],
    [sym("bl"), "rt_alloc"],
    [sym("str-x"), 31n, 28n, 224n],
    [sym("ldp-off"), 20n, 19n, 29n, -3n],
    [sym("mov-rr"), 31n, 29n],
    [sym("ldp-post"), 29n, 30n, 31n, 2n],
    [sym("ret")],
    [sym("lbl"), 20n],
    [sym("movz"), 0n, 6216n, 0n],
    [sym("str-x"), 31n, 28n, 224n],
    [sym("ldp-off"), 20n, 19n, 29n, -3n],
    [sym("mov-rr"), 31n, 29n],
    [sym("ldp-post"), 29n, 30n, 31n, 2n],
    [sym("ret")]
  ];
  const swX16a = head(xaBeA64ShrinkWrap(irSwX16a, frUnc, null, null, xaCmodNew()));
  const irSwX16b = [
    [sym("lbl"), "r3_sw_x16b"],
    [sym("ldr-x"), 16n, 28n, 504n],
    [sym("cmp-sp"), 31n, 16n],
    [sym("bcond"), "ls", "rt_sb_stack_err"],
    [sym("stp-pre"), 29n, 30n, 31n, -2n],
    [sym("mov-rr"), 29n, 31n],
    [sym("sub-i"), 31n, 31n, 48n],
    [sym("movz"), 16n, 3n, 0n],
    [sym("stur-x"), 16n, 29n, -8n],
    [sym("stp-off"), 20n, 19n, 29n, -3n],
    [sym("movz"), 16n, 7n, 0n],
    [sym("stur-x"), 16n, 29n, -32n],
    [sym("mul"), 3n, 0n, 16n],
    [sym("cmp-i"), 3n, 168n],
    [sym("bcond"), "eq", 20n],
    [sym("bl"), "rt_alloc"],
    [sym("str-x"), 31n, 28n, 224n],
    [sym("ldp-off"), 20n, 19n, 29n, -3n],
    [sym("mov-rr"), 31n, 29n],
    [sym("ldp-post"), 29n, 30n, 31n, 2n],
    [sym("ret")],
    [sym("lbl"), 20n],
    [sym("movz"), 0n, 7992n, 0n],
    [sym("str-x"), 31n, 28n, 224n],
    [sym("ldp-off"), 20n, 19n, 29n, -3n],
    [sym("mov-rr"), 31n, 29n],
    [sym("ldp-post"), 29n, 30n, 31n, 2n],
    [sym("ret")]
  ];
  const swX16b = head(xaBeA64ShrinkWrap(irSwX16b, frCnt, null, null, xaCmodNew()));
  const irSwX16c = [
    [sym("lbl"), "r3_sw_x16c"],
    [sym("ldr-x"), 16n, 28n, 504n],
    [sym("cmp-sp"), 31n, 16n],
    [sym("bcond"), "ls", "rt_sb_stack_err"],
    [sym("stp-pre"), 29n, 30n, 31n, -2n],
    [sym("mov-rr"), 29n, 31n],
    [sym("sub-i"), 31n, 31n, 48n],
    [sym("movz"), 16n, 3n, 0n],
    [sym("stur-x"), 16n, 29n, -8n],
    [sym("stp-off"), 20n, 19n, 29n, -3n],
    [sym("movz"), 16n, 7n, 0n],
    [sym("stur-x"), 16n, 29n, -32n],
    [sym("cbz"), 0n, 20n],
    [sym("bl"), "rt_alloc"],
    [sym("str-x"), 31n, 28n, 224n],
    [sym("ldp-off"), 20n, 19n, 29n, -3n],
    [sym("mov-rr"), 31n, 29n],
    [sym("ldp-post"), 29n, 30n, 31n, 2n],
    [sym("ret")],
    [sym("lbl"), 20n],
    [sym("mov-rr"), 0n, 16n],
    [sym("str-x"), 31n, 28n, 224n],
    [sym("ldp-off"), 20n, 19n, 29n, -3n],
    [sym("mov-rr"), 31n, 29n],
    [sym("ldp-post"), 29n, 30n, 31n, 2n],
    [sym("ret")]
  ];
  const swX16c = head(xaBeA64ShrinkWrap(irSwX16c, frCnt, null, null, xaCmodNew()));
  const irSwX17a = [
    [sym("lbl"), "r15_sw_x17a"],
    [sym("ldr-x"), 16n, 28n, 504n],
    [sym("cmp-sp"), 31n, 16n],
    [sym("bcond"), "ls", "rt_sb_stack_err"],
    [sym("stp-pre"), 29n, 30n, 31n, -2n],
    [sym("mov-rr"), 29n, 31n],
    [sym("sub-i"), 31n, 31n, 32n],
    [sym("movz"), 16n, 3n, 0n],
    [sym("movz"), 17n, 7n, 0n],
    [sym("stp-off"), 17n, 16n, 29n, -2n],
    [sym("stp-off"), 17n, 17n, 29n, -4n],
    [sym("cmp-i"), 0n, 0n],
    [sym("csel"), 0n, 2n, 17n, "gt"],
    [sym("cbz"), 1n, 20n],
    [sym("bl"), "rt_alloc"],
    [sym("str-x"), 31n, 28n, 224n],
    [sym("mov-rr"), 31n, 29n],
    [sym("ldp-post"), 29n, 30n, 31n, 2n],
    [sym("ret")],
    [sym("lbl"), 20n],
    [sym("str-x"), 31n, 28n, 224n],
    [sym("mov-rr"), 31n, 29n],
    [sym("ldp-post"), 29n, 30n, 31n, 2n],
    [sym("ret")]
  ];
  const swX17a = head(xaBeA64ShrinkWrap(irSwX17a, frCnt, null, null, xaCmodNew()));
  const irSwX17b = [
    [sym("lbl"), "r15_sw_x17b"],
    [sym("ldr-x"), 16n, 28n, 504n],
    [sym("cmp-sp"), 31n, 16n],
    [sym("bcond"), "ls", "rt_sb_stack_err"],
    [sym("stp-pre"), 29n, 30n, 31n, -2n],
    [sym("mov-rr"), 29n, 31n],
    [sym("sub-i"), 31n, 31n, 32n],
    [sym("movz"), 16n, 3n, 0n],
    [sym("movz"), 17n, 7n, 0n],
    [sym("stp-off"), 17n, 16n, 29n, -2n],
    [sym("stp-off"), 17n, 17n, 29n, -4n],
    [sym("cbz"), 0n, 20n],
    [sym("bl"), "rt_alloc"],
    [sym("str-x"), 31n, 28n, 224n],
    [sym("mov-rr"), 31n, 29n],
    [sym("ldp-post"), 29n, 30n, 31n, 2n],
    [sym("ret")],
    [sym("lbl"), 20n],
    [sym("mov-rr"), 0n, 17n],
    [sym("str-x"), 31n, 28n, 224n],
    [sym("mov-rr"), 31n, 29n],
    [sym("ldp-post"), 29n, 30n, 31n, 2n],
    [sym("ret")]
  ];
  const swX17b = head(xaBeA64ShrinkWrap(irSwX17b, frCnt, null, null, xaCmodNew()));
  const scmAdjIr = [
    [sym("lbl"), "f"],
    [sym("cbz"), 0n, 100n],
    [sym("mov-rr"), 5n, 3n],
    [sym("cbnz"), 1n, 200n],
    [sym("movz"), 5n, 0n, 0n],
    [sym("add-r"), 0n, 5n, 5n],
    [sym("ret")],
    [sym("lbl"), 100n],
    [sym("lbl"), 200n],
    [sym("add-r"), 0n, 5n, 0n],
    [sym("ret")]
  ];
  const scmAdjOut = xaBeA64PeepSinkColdMov(scmAdjIr);
  const scmOkIr = [
    [sym("lbl"), "f"],
    [sym("mov-rr"), 5n, 3n],
    [sym("cbnz"), 1n, 200n],
    [sym("movz"), 5n, 0n, 0n],
    [sym("add-r"), 0n, 5n, 5n],
    [sym("ret")],
    [sym("lbl"), 200n],
    [sym("add-r"), 0n, 5n, 0n],
    [sym("ret")]
  ];
  const scmOkOut = xaBeA64PeepSinkColdMov(scmOkIr);
  const swOk = (
    (xaBeA64IrIndexExact(swOut, [sym("tst-bm"), 0n, 0n, 2n], 0n) < xaBeA64IrIndexExact(swOut, [sym("stp-pre"), 29n, 30n, 31n, -2n], 0n))
      ? (
        (xaBeA64IrIndexExact(swOut, [sym("cbz"), 0n, nth(2n, nth(5n, swOut))], 0n) < xaBeA64IrIndexExact(swOut, [sym("stp-pre"), 29n, 30n, 31n, -2n], 0n))
          ? (
            al_truthy(head(xaBeA64CheckIrOpts(swOut, true, 3n, null)))
              ? (
                (xaBeA64IrIndexExact(swHaz, [sym("cbz"), 2n, 20n], 0n) > xaBeA64IrIndexExact(swHaz, [sym("stp-pre"), 29n, 30n, 31n, -2n], 0n))
                  ? (
                    (xaBeA64IrIndexExact(swX16a, [sym("movz"), 16n, 46080n, 0n], 0n) < xaBeA64IrIndexExact(swX16a, [sym("movk"), 16n, 37282n, 1n], 0n))
                      ? (
                        al_truthy(head(xaBeA64CheckIrOpts(swX16a, null, 0n, null)))
                          ? (
                            al_bool((xaBeA64IrIndexExact(swX16b, [sym("mul"), 3n, 0n, 16n], 0n) > xaBeA64IrIndexExact(swX16b, [sym("stp-pre"), 29n, 30n, 31n, -2n], 0n))) &&
                            (
                              al_bool((xaBeA64IrIndexExact(swX16c, [sym("cbz"), 0n, 20n], 0n) > xaBeA64IrIndexExact(swX16c, [sym("stp-pre"), 29n, 30n, 31n, -2n], 0n))) &&
                              (
                                al_bool((xaBeA64IrIndexExact(swX17a, [sym("csel"), 0n, 2n, 17n, "gt"], 0n) > xaBeA64IrIndexExact(swX17a, [sym("stp-pre"), 29n, 30n, 31n, -2n], 0n))) &&
                                (
                                  al_bool((xaBeA64IrIndexExact(swX17b, [sym("cbz"), 0n, 20n], 0n) > xaBeA64IrIndexExact(swX17b, [sym("stp-pre"), 29n, 30n, 31n, -2n], 0n))) &&
                                  (
                                    al_equal(scmAdjOut, scmAdjIr) &&
                                    al_equal(scmOkOut, [
                                      [sym("lbl"), "f"],
                                      [sym("cbnz"), 1n, 200n],
                                      [sym("movz"), 5n, 0n, 0n],
                                      [sym("add-r"), 0n, 5n, 5n],
                                      [sym("ret")],
                                      [sym("lbl"), 200n],
                                      [sym("mov-rr"), 5n, 3n],
                                      [sym("add-r"), 0n, 5n, 0n],
                                      [sym("ret")]
                                    ])
                                  )
                                )
                              )
                            )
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
      )
      : null
  );
  return swOk;
}

/**
 * Check segment of `xa-be-a64-r3-codegen-selftest`: Full AIR-L compilation checks: sign-bit tbnz #63, and+shr -> ubfx, shl+sar -> sbfx, shi...
 * Evaluates bindings `r3-src` through `mv3-ok` in order and returns the list (ir-r3 isel3-ok mv3-ok) consumed by later checks.
 */
// local
function xaBeA64R3CodegenSelftestFullAirLCompilation(frCnt: unknown): unknown {
  const r3Src = "(air-module a64_r3_isel\n              (func r3_sign ((x i64) (y i64)) -> (i64)\n                (attrs (effects) (caps))\n                (block entry ((x i64) (y i64))\n                  (= (c b1) (l.lt x (i 0)))\n                  (br c (neg) (pos)))\n                (block neg () (ret y))\n                (block pos ()\n                  (= (a i64) (l.and x (i 2047)))\n                  (= (u i64) (l.shr a (i 10)))\n                  (= (s1 i64) (l.shl y (i 16)))\n                  (= (s2 i64) (l.sar s1 (i 24)))\n                  (= (r i64) (l.add u s2))\n                  (= (sh i64) (l.shl r (i 3)))\n                  (= (c2 b1) (l.lt sh x))\n                  (br c2 (lo) (hi)))\n                (block lo () (ret r))\n                (block hi () (ret x))))";
  const r3Pr = xaAirParseStr(r3Src);
  const r3Mod = (
    al_truthy(head(r3Pr))
      ? tail(r3Pr)
      : (() => { throw new Error(("r3 parse: " + tail(r3Pr))); })()
  );
  const r3Fmap = mapPut(new Map(), "r3_sign", ["xfn_r3_sign", "xclo_r3_sign", 2n]);
  const r3Cr = xaBeA64CompileModOpts(r3Mod, r3Fmap, xaCmodNew(), null, true);
  const irR3 = (al_truthy(xaAirErrP(r3Cr)) ? null : nth(0n, nth(0n, tail(r3Cr))));
  const isel3Ok = (
    (!al_truthy(xaAirErrP(r3Cr)))
      ? (
        al_truthy(al_or(xaBeA64IrHasOpP(irR3, sym("tbnz")), () => xaBeA64IrHasOpP(irR3, sym("tbz"))))
          ? (
            al_truthy(xaBeA64IrHasExactOpP(irR3, [sym("ubfm"), 2n, 0n, 10n, 10n]))
              ? (
                al_truthy(xaBeA64IrHasOpP(irR3, sym("sbfm")))
                  ? (
                    al_truthy(xaBeA64IrHasOpP(irR3, sym("cmp-r-lsl")))
                      ? (
                        al_bool((xaBeA64RtFixedArity1("rt_b_cons") === 2n)) &&
                        (
                          al_bool((xaBeA64RtFixedArity1("rt_b_self") === 0n)) &&
                          (
                            al_bool((xaBeA64RtFixedArity1("rt_jit_invoke_tramp") === 7n)) &&
                            al_bool((xaBeA64RtFixedArity1("rt_unknown_xyz") === -1n))
                          )
                        )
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
  const mvDeadIr = reverse(
    nth(
      0n,
      xaBeA64EmitMvGprRecvCore(
        ["x0", "x1", "x2"],
        [cons(sym("gpr"), 0n), cons(sym("gpr"), 1n), cons(sym("gpr"), 2n)],
        [true, null, null],
        frCnt,
        null,
        [null, null, xaCmodNew()]
      )
    )
  );
  const mvLiveIr = reverse(
    nth(
      0n,
      xaBeA64EmitMvGprRecvCore(
        ["x0", "x1", "x2"],
        [cons(sym("gpr"), 0n), cons(sym("gpr"), 1n), cons(sym("gpr"), 2n)],
        [true, true, null],
        frCnt,
        null,
        [null, null, xaCmodNew()]
      )
    )
  );
  const mv3Ok = (
    (!(al_truthy(xaBeA64IrHasOpP(mvDeadIr, sym("ldp-off")))))
      ? (
        (!(al_truthy(xaBeA64IrHasExactOpP(mvDeadIr, [sym("ldr-x"), 16n, 28n, 224n]))))
          ? (
            al_truthy(xaBeA64IrHasExactOpP(mvDeadIr, [sym("str-x"), 31n, 28n, 224n]))
              ? (
                al_truthy(xaBeA64IrHasExactOpP(mvLiveIr, [sym("ldp-off"), 17n, 16n, 28n, 27n]))
                  ? (
                    al_truthy(xaBeA64IrHasExactOpP(mvLiveIr, [sym("ccmp-i"), 17n, 1n, 4n, "eq"]))
                      ? al_bool((!(al_truthy(xaBeA64IrHasOpP(mvLiveIr, sym("bcond"))))))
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
  return [irR3, isel3Ok, mv3Ok];
}

/** Exercise late branch, addressing, and frame peepholes and their rejection cases. */
export function xaBeA64R5LocalPeepSelftest(): unknown {
  const loopIr = [
    [sym("lbl"), "fn"],
    [sym("movz"), 0n, 0n, 0n],
    [sym("lbl"), 10n],
    [sym("cmp-i"), 0n, 3n],
    [sym("bcond"), "ge", 12n],
    [sym("lbl"), 11n],
    [sym("add-i"), 0n, 0n, 1n],
    [sym("b"), 10n],
    [sym("lbl"), 12n],
    [sym("ret")]
  ];
  const loopOut = [
    [sym("lbl"), "fn"],
    [sym("movz"), 0n, 0n, 0n],
    [sym("b"), 10n],
    [sym("lbl"), 11n],
    [sym("add-i"), 0n, 0n, 1n],
    [sym("lbl"), 10n],
    [sym("cmp-i"), 0n, 3n],
    [sym("bcond"), "lt", 11n],
    [sym("lbl"), 12n],
    [sym("ret")]
  ];
  const noRotate = [
    [sym("lbl"), "fn"],
    [sym("lbl"), 10n],
    [sym("cbz"), 3n, 12n],
    [sym("lbl"), 11n],
    [sym("align8")],
    [sym("b"), 10n],
    [sym("lbl"), 12n],
    [sym("ret")]
  ];
  const adr = [sym("add-r-lsl"), 13n, 8n, 12n, 3n];
  const mid = [sym("ldr-rx"), 14n, 9n, 12n, 0n];
  const mem = [sym("stur-x"), 14n, 13n, 0n];
  const storeIr = [
    [sym("stur-x"), 0n, 29n, -16n],
    [sym("ldur-x"), 0n, 29n, -16n],
    [sym("stp-off"), 1n, 2n, 29n, -4n],
    [sym("ldur-x"), 2n, 29n, -24n],
    [sym("lbl"), 1n],
    [sym("ldur-x"), 1n, 29n, -32n],
    [sym("ret")]
  ];
  const storeOut = [
    [sym("stur-x"), 0n, 29n, -16n],
    [sym("stp-off"), 1n, 2n, 29n, -4n],
    [sym("lbl"), 1n],
    [sym("ldur-x"), 1n, 29n, -32n],
    [sym("ret")]
  ];
  const wide = reverse(nth(0n, xaBeA64InitNilSlots(0n, 10n, [null, null, null])));
  const wideEdge = reverse(nth(0n, xaBeA64InitNilSlots(119n, 127n, [null, null, null])));
  return (
    al_equal(xaBeA64PeepRotateLoops(loopIr, null), loopOut)
      ? (
        al_equal(xaBeA64PeepRotateLoops(noRotate, null), noRotate)
          ? (
            al_equal(xaBeA64PeepBranchSelect(
              [sym("bcond"), "eq", 12n],
              [[sym("add-i"), 0n, 1n, 1n], [sym("lbl"), 12n]],
              12n
            ), [sym("csinc"), 0n, 0n, 1n, "eq"])
              ? (
                al_equal(xaBeA64PeepBranchSelect(
                  [sym("bcond"), "ne", 12n],
                  [[sym("movn"), 2n, 0n, 0n], [sym("lbl"), 12n]],
                  12n
                ), [sym("csinv"), 2n, 2n, 31n, "ne"])
                  ? (
                    (xaBeA64PeepBranchSelect(
                      [sym("bcond"), "eq", 12n],
                      [[sym("mov-rr"), 0n, 31n], [sym("lbl"), 12n]],
                      12n
                    ) === null)
                      ? (
                        (xaBeA64PeepBranchSelect(
                          [sym("bcond"), "eq", 12n],
                          [[sym("lbl"), 11n], [sym("mov-rr"), 0n, 1n], [sym("lbl"), 12n]],
                          12n
                        ) === null)
                          ? (
                            al_equal(xaBeA64PeepBwdFoldAddrMiddle(adr, mid, mem, 0n), [sym("str-rx"), 14n, 8n, 12n, 1n])
                              ? (
                                (xaBeA64PeepBwdFoldAddrMiddle(adr, [sym("ldr-rx"), 8n, 9n, 12n, 0n], mem, 0n) === null)
                                  ? (
                                    (xaBeA64PeepBwdFoldAddrMiddle(adr, [sym("ldr-rx"), 14n, 9n, 13n, 0n], mem, 0n) === null)
                                      ? (
                                        (xaBeA64PeepBwdFoldAddrMiddle(adr, mid, mem, xaBeA64PeepGbit(13n)) === null)
                                          ? (
                                            al_equal(xaBeA64PeepFinalReloads(storeIr, -64n, null), storeOut)
                                              ? (
                                                al_equal(xaBeA64PeepFinalReloads(storeIr, -8n, null), storeIr)
                                                  ? (
                                                    al_equal(wide, [
                                                      [sym("stur-x"), 16n, 29n, -16n],
                                                      [sym("v-dup-gpr"), sym("d2"), 31n, 16n],
                                                      [sym("stp-q-off"), 31n, 31n, 29n, -3n],
                                                      [sym("stp-q-off"), 31n, 31n, 29n, -5n],
                                                      [sym("stur-x"), 16n, 29n, -88n]
                                                    ])
                                                      ? (
                                                        al_equal(wideEdge, [
                                                          [sym("v-dup-gpr"), sym("d2"), 31n, 16n],
                                                          [sym("stp-q-off"), 31n, 31n, 29n, -62n],
                                                          [sym("stp-q-off"), 31n, 31n, 29n, -64n]
                                                        ])
                                                          ? xaBeA64CspOwnPeepSelftest()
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
              )
              : null
          )
          : null
      )
      : null
  );
}

/** Verify csp-v1 owner tracking across diamond csel/csneg and fused tbnz, plus fpd/x17 cold-safepoint save preservation. */
export function xaBeA64CspOwnPeepSelftest(): unknown {
  const o7 = [7n, 1n, null];
  const o8 = [8n, 0n, null];
  const o9 = [9n, 0n, null];
  const o12a = [12n, 0n, null];
  const o12b = [12n, 3n, null];
  const o12c = [12n, 4n, null];
  const o16 = [16n, 0n, null];
  const iMovz = [sym("movz"), 21n, 8192n, 1n];
  const iLdur = [sym("ldur-x"), 0n, 19n, 6n];
  const cselIn = [
    [sym("bcond"), "gt", 10n],
    [sym("mov-rr"), 21n, 1n],
    [sym("b"), 11n],
    [sym("lbl"), 10n],
    iMovz,
    [sym("lbl"), 11n],
    iLdur
  ];
  const cselOin = [o7, o7, o7, o8, o8, o9, o9];
  const cselOut = [iMovz, [sym("csel"), 21n, 21n, 1n, "gt"], iLdur];
  const cselOout = xaBeA64OwnStep(cselIn, cselOin, cselOut);
  const csnegOout = xaBeA64OwnStep(cselIn, cselOin, [iMovz, [sym("csneg"), 21n, 21n, 21n, "le"], iLdur]);
  const iBl = [sym("bl"), "xfn_1"];
  const iLbl16 = [sym("lbl"), 20n];
  const brIn = [iBl, [sym("tst-bm"), 0n, 54n, 0n], [sym("bcond"), "ne", 21n], iLbl16];
  const brOin = [o12a, o12b, o12c, o16];
  const brOout = xaBeA64OwnStep(brIn, brOin, [iBl, [sym("tbnz"), 0n, 10n, 21n], iLbl16]);
  const swOout = xaBeA64OwnStep(brIn, brOin, [iBl, [sym("cmp-i"), 0n, 7n], [sym("cbnz"), 0n, 21n], iLbl16]);
  const cm = [cons(10n, 3n), cons(12n, 3n)];
  const fpd8 = xaBeA64PeepGbit(8n);
  return (
    al_equal(nth(1n, cselOout), o8)
      ? (
        al_equal(nth(1n, csnegOout), o8)
          ? (
            al_equal(nth(1n, brOout), o12c)
              ? (
                (nth(2n, swOout) === null)
                  ? (
                    al_equal(xaBeA64PeepCopyPropFpd([sym("str-x"), 10n, 17n, 0n], cm, 0n), [sym("str-x"), 10n, 17n, 0n])
                      ? (
                        al_equal(xaBeA64PeepCopyPropFpd([sym("str-x"), 10n, 8n, 0n], cm, fpd8), [sym("str-x"), 10n, 8n, 0n])
                          ? (
                            al_equal(xaBeA64PeepCopyPropFpd([sym("stp-off"), 10n, 12n, 8n, -2n], cm, fpd8), [sym("stp-off"), 10n, 12n, 8n, -2n])
                              ? (
                                al_equal(xaBeA64PeepCopyPropFpd([sym("str-x"), 10n, 5n, 0n], cm, fpd8), [sym("str-x"), 3n, 5n, 0n])
                                  ? xaBeA64TdX1617Selftest()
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
          )
          : null
      )
      : null
  );
}

/**
 * Verify `xa-be-a64-peep-fold-tail-diamond` rejects upward-exposed `x16`/`x17`/`movk` reads in `seq-s` while allowing
 * internal `x16` definitions and non-scratch `seq-s`, plus `xa-be-a64-own-step` dst-retarget same-tail ownership.
 */
export function xaBeA64TdX1617Selftest(): unknown {
  const ref = mapPut(new Map(), 10n, 1n);
  const bm = new Map();
  const br = [sym("bcond"), "gt", 10n];
  const tdX16 = [
    [sym("mov-rr"), 0n, 16n],
    [sym("b"), 11n],
    [sym("lbl"), 10n],
    [sym("ldur-x"), 16n, 29n, -64n],
    [sym("mov-rr"), 0n, 16n],
    [sym("lbl"), 11n]
  ];
  const tdX17 = [
    [sym("mov-rr"), 0n, 17n],
    [sym("b"), 11n],
    [sym("lbl"), 10n],
    [sym("ldur-x"), 17n, 29n, -64n],
    [sym("mov-rr"), 0n, 17n],
    [sym("lbl"), 11n]
  ];
  const tdMovk = [
    [sym("movk"), 16n, 1n, 1n],
    [sym("b"), 11n],
    [sym("lbl"), 10n],
    [sym("ldur-x"), 16n, 29n, -64n],
    [sym("movk"), 16n, 1n, 1n],
    [sym("lbl"), 11n]
  ];
  const tdDef16 = [
    [sym("movz"), 16n, 42n, 0n],
    [sym("mov-rr"), 0n, 16n],
    [sym("b"), 11n],
    [sym("lbl"), 10n],
    [sym("neg-r"), 2n, 2n],
    [sym("movz"), 16n, 42n, 0n],
    [sym("mov-rr"), 0n, 16n],
    [sym("lbl"), 11n]
  ];
  const tdDef16k = [
    [sym("movz"), 16n, 42n, 0n],
    [sym("movk"), 16n, 1n, 1n],
    [sym("mov-rr"), 0n, 16n],
    [sym("b"), 11n],
    [sym("lbl"), 10n],
    [sym("neg-r"), 2n, 2n],
    [sym("movz"), 16n, 42n, 0n],
    [sym("movk"), 16n, 1n, 1n],
    [sym("mov-rr"), 0n, 16n],
    [sym("lbl"), 11n]
  ];
  const tdOk = [
    [sym("mov-rr"), 0n, 1n],
    [sym("b"), 11n],
    [sym("lbl"), 10n],
    [sym("neg-r"), 1n, 1n],
    [sym("mov-rr"), 0n, 1n],
    [sym("lbl"), 11n]
  ];
  const iSt = [sym("stur-x"), 1n, 0n, 24n];
  const iB = [sym("b"), 3n];
  const o4 = [6n, 4n, null];
  const o5 = [6n, 5n, null];
  const o6 = [6n, 6n, null];
  const o8 = [6n, 8n, null];
  const o10 = [6n, 10n, null];
  const ownIn = [
    iSt,
    [sym("add-i"), 1n, 0n, 5n],
    [sym("ldur-x"), 19n, 1n, 19n],
    [sym("mov-rr"), 2n, 20n],
    [sym("add-i"), 2n, 2n, 8n],
    [sym("mov-rr"), 20n, 2n],
    iB
  ];
  const ownOin = [o4, o5, o6, [6n, 7n, null], o8, o10, o10];
  const ownOut = [iSt, [sym("ldr-x"), 19n, 0n, 24n], [sym("add-i"), 20n, 20n, 8n], iB];
  const ownRes = xaBeA64OwnStep(ownIn, ownOin, ownOut);
  return (
    al_bool((xaBeA64PeepFoldTailDiamond(br, tdX16, 10n, ref, bm) === null)) &&
    (
      al_bool((xaBeA64PeepFoldTailDiamond(br, tdX17, 10n, ref, bm) === null)) &&
      (
        al_bool((xaBeA64PeepFoldTailDiamond(br, tdMovk, 10n, ref, bm) === null)) &&
        (
          pairp(xaBeA64PeepFoldTailDiamond(br, tdDef16, 10n, ref, bm)) &&
          (
            pairp(xaBeA64PeepFoldTailDiamond(br, tdDef16k, 10n, ref, bm)) &&
            (
              pairp(xaBeA64PeepFoldTailDiamond(br, tdOk, 10n, ref, bm)) &&
              (al_equal(nth(1n, ownRes), o6) && al_equal(nth(2n, ownRes), o8))
            )
          )
        )
      )
    )
  );
}

/**
 * Seed parcopy simulator state `(cons regs mem)`: register location `"xN"`/`"dN"` or `(raw-slot k)` (via frame `fr`)
 * initially holds the location itself as a unique token.
 */
export function xaBeA64PcmixSeed(loc: unknown, regs: unknown, mem: unknown, fr: unknown): unknown {
  if (stringp(loc)) {
    return cons(mapPut(regs, loc, loc), mem);
  } else {
    return cons(regs, mapPut(mem, (xaBeA64FrRawMap(fr).get(nth(1n, loc)) ?? null), loc));
  }
}

/** Seed every destination and source location of a parallel copy `copies` (`(dst . src)` pairs) with its own token. */
export function xaBeA64PcmixInit(copies: unknown, regs: unknown, mem: unknown, fr: unknown): unknown {
  if ((copies === null)) {
    return cons(regs, mem);
  } else {
    const s1 = xaBeA64PcmixSeed(head(head(copies)), regs, mem, fr);
    const s2 = xaBeA64PcmixSeed(tail(head(copies)), head(s1), tail(s1), fr);
    return xaBeA64PcmixInit(tail(copies), head(s2), tail(s2), fr);
  }
}

/**
 * Execute the `x29`-relative move subset a lowered parallel copy may contain over register map `regs` and 8-byte slot
 * map `mem` (a 16-byte `q` store also writes `hi` into the upper lane); returns `(cons regs mem)`, or nil on other ops.
 */
export function xaBeA64PcmixSim(xs: unknown, regs: unknown, mem: unknown): unknown {
  if ((xs === null)) {
    return cons(regs, mem);
  } else {
    const ins = head(xs);
    const op = head(ins);
    const a = nth(1n, ins);
    const b = nth(2n, ins);
    const off = (pairp(tail(tail(tail(ins)))) ? nth(3n, ins) : 0n);
    const memP = al_equal(b, 29n);
    switch (op) {
      case sym("mov-rr"):
      {
        return xaBeA64PcmixSim(tail(xs), mapPut(regs, ("x" + al_str(a)), (regs.get(("x" + al_str(b))) ?? null)), mem);
      }
      case sym("fmov-dd"):
      case sym("v-mov"):
      {
        return xaBeA64PcmixSim(tail(xs), mapPut(regs, ("d" + al_str(a)), (regs.get(("d" + al_str(b))) ?? null)), mem);
      }
      case sym("fmov-xd"):
      {
        return xaBeA64PcmixSim(tail(xs), mapPut(regs, ("x" + al_str(a)), (regs.get(("d" + al_str(b))) ?? null)), mem);
      }
      case sym("fmov-dx"):
      {
        return xaBeA64PcmixSim(tail(xs), mapPut(regs, ("d" + al_str(a)), (regs.get(("x" + al_str(b))) ?? null)), mem);
      }
      case sym("ldur-x"):
      case sym("ldr-x"):
      {
        if (al_truthy(memP)) {
          return xaBeA64PcmixSim(tail(xs), mapPut(regs, ("x" + al_str(a)), (mem.get(off) ?? null)), mem);
        } else {
          return null;
        }
      }
      case sym("stur-x"):
      case sym("str-x"):
      {
        if (al_truthy(memP)) {
          return xaBeA64PcmixSim(tail(xs), regs, mapPut(mem, off, (regs.get(("x" + al_str(a))) ?? null)));
        } else {
          return null;
        }
      }
      case sym("ldur-d"):
      case sym("ldr-d"):
      case sym("ldur-q"):
      case sym("ldr-q"):
      {
        if (al_truthy(memP)) {
          return xaBeA64PcmixSim(tail(xs), mapPut(regs, ("d" + al_str(a)), (mem.get(off) ?? null)), mem);
        } else {
          return null;
        }
      }
      case sym("stur-d"):
      case sym("str-d"):
      {
        if (al_truthy(memP)) {
          return xaBeA64PcmixSim(tail(xs), regs, mapPut(mem, off, (regs.get(("d" + al_str(a))) ?? null)));
        } else {
          return null;
        }
      }
      case sym("stur-q"):
      case sym("str-q"):
      {
        if (al_truthy(memP)) {
          return xaBeA64PcmixSim(tail(xs), regs, mapPut(mapPut(mem, off, (regs.get(("d" + al_str(a))) ?? null)), al_wrap((off + 8n)), sym("hi")));
        } else {
          return null;
        }
      }
      default:
      {
        return null;
      }
    }
  }
}

/** True when every `(dst . src)` copy in `rem` finds `src`'s initial token at `dst` in the final simulator state. */
export function xaBeA64PcmixCheck(rem: unknown, regs: unknown, mem: unknown, fr: unknown): unknown {
  if ((rem === null)) {
    return true;
  } else if (al_truthy((() => {
    const d = head(head(rem));
    return al_equal((
      stringp(d)
        ? (regs.get(d) ?? null)
        : (mem.get((xaBeA64FrRawMap(fr).get(nth(1n, d)) ?? null)) ?? null)
    ), tail(head(rem)));
  })())) {
    return xaBeA64PcmixCheck(tail(rem), regs, mem, fr);
  } else {
    return null;
  }
}

/** Resolve, lower and simulate one AArch64 parallel copy, returning true when it delivers every source to its destination. */
export function xaBeA64PcmixRun(copies: unknown, fr: unknown): unknown {
  const movs = xaAirRaResolveParcopy(copies, "x16");
  const ins = reverse(head(xaBeA64EmitParcopyMovs(movs, fr, [null, null, null])));
  const init = xaBeA64PcmixInit(copies, new Map(), new Map(), fr);
  const fin = xaBeA64PcmixSim(ins, head(init), tail(init));
  return ((!(fin === null)) ? xaBeA64PcmixCheck(copies, head(fin), tail(fin), fr) : null);
}

/**
 * Compile a standalone privileged AIR-L module with `main () -> (i64)` to a Linux AArch64 ELF64 executable
 * whose `_start` calls `xfn_main` and exits with its return code (for multi-target qemu-aarch64 regression tests).
 */
/** @caps (!io !fs-rw) */
export function xaBeA64AirElfCli(): unknown {
  const args = xaObjCliAfterDd(sysArgv());
  const inPath = nth(0n, args);
  const outPath = nth(1n, args);
  const pr = xaAirParseStr(readFile(inPath));
  const m = (
    al_truthy(head(pr))
      ? tail(pr)
      : (() => { throw new Error(("A64 AIR-L parse failed: " + al_str(tail(pr)))); })()
  );
  const cmod = (
    ((xaListLen(args) >= 3n) && al_equal(nth(2n, args), "--a64-dotprod"))
      ? xaBeA64CmodWithDotprod(xaCmodNew(), sym("on"))
      : xaCmodNew()
  );
  const res = xaBeA64CompileModOpts(m, new Map(), cmod, null, true);
  const irs = (al_truthy(xaAirErrP(res)) ? (() => { throw new Error(al_str(tail(res))); })() : nth(1n, res));
  const fnIr = xaObjFlattenIrsRev(irs, null);
  const startIr = [
    [sym("lbl"), "_start"],
    [sym("adr-lbl"), 28n, "tc_stub"],
    [sym("bl"), "xfn_main"],
    [sym("movz"), 8n, 94n, 0n],
    [sym("svc"), 0n]
  ];
  const elf = xaBeA64EmitElf(
    xaAppendFast(startIr, fnIr),
    [[sym("align16")], [sym("lbl"), "tc_stub"], [sym("zeros"), 4096n]],
    0n
  );
  xaObjWriteFile(outPath, xaChunksToBytes(tail(elf)));
  return 0n;
}

