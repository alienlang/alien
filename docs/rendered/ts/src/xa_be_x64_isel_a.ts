// [Alien pure view (ts) | 129 fns, 0 structs | 0 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s: string): symbol => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
const al_str = (x: any): string => (typeof x === "symbol" ? (Symbol.keyFor(x) ?? x.description ?? "") : (x === null ? "nil" : (x === true ? "t" : (x === false ? "nil" : String(x))))); // str: symbols by name, nil/bool as nil/t, integers without n
const al_truthy = (x: any) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)
const al_bool = (x: any): any => (x ? true : null); // Alien predicates return true or null (nil)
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
function al_len(v: any): any { // len: nil -> 0n, strings are byte strings (UTF-8 byte count), vectors by element count (BigInt)
  if (v === null) return 0n;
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

/**
 * Emit prologue + entry parameter setup
 * Push `cnt` tagged-nil (7) qwords in a counted prologue to zero-initialize GC spill/staging slots.
 */
export function xaBeX64PushNilSlots(cnt: unknown, st: unknown): unknown {
  if ((cnt <= 0n)) {
    return st;
  } else {
    return xaBeX64PushNilSlots(al_wrap((cnt - 1n)), xaBeX64Emit([20n, 7n], st));
  }
}

/** Push callee-saved root GPRs directly into the counted GC frame area so GC scans and updates them. */
export function xaBeX64PushRoots(regs: unknown, st: unknown): unknown {
  if ((regs === null)) {
    return st;
  } else {
    return xaBeX64PushRoots(tail(regs), xaBeX64Emit([18n, xaBeX64GprId(head(regs))], st));
  }
}

/** Save callee-saved GPRs to their raw rbp-relative slots in uncounted (non-GC) frames. */
export function xaBeX64SaveRawRoots(pairs: unknown, st: unknown): unknown {
  if ((pairs === null)) {
    return st;
  } else {
    const p = head(pairs);
    const rid = xaBeX64GprId(head(p));
    const off = tail(p);
    return xaBeX64SaveRawRoots(tail(pairs), xaBeX64Emit([3n, 5n, off, rid], st));
  }
}

/** Reload callee-saved root GPRs from the counted GC slots [rbp - 16 - 8*idx] during epilogue or catch entry. */
export function xaBeX64RestoreRootsCounted(regs: unknown, idx: unknown, st: unknown): unknown {
  if ((regs === null)) {
    return st;
  } else {
    const rid = xaBeX64GprId(head(regs));
    const off = xaBeX64GcSlotOff(idx);
    return xaBeX64RestoreRootsCounted(tail(regs), al_wrap((idx + 1n)), xaBeX64Emit([2n, rid, 5n, off], st));
  }
}

/** Reload callee-saved GPRs from their raw rbp-relative save slots in uncounted epilogues. */
export function xaBeX64RestoreRootsRaw(pairs: unknown, st: unknown): unknown {
  if ((pairs === null)) {
    return st;
  } else {
    const p = head(pairs);
    const rid = xaBeX64GprId(head(p));
    const off = tail(p);
    return xaBeX64RestoreRootsRaw(tail(pairs), xaBeX64Emit([2n, rid, 5n, off], st));
  }
}

/** When (prof-fid N) is set, increment call counter xpc_N_c and record entry RDTSC into the frame. */
export function xaBeX64EmitProfEntry(fr: unknown, st: unknown): unknown {
  const fid = xaBeX64FrProfFid(fr);
  if ((fid === null)) {
    return st;
  } else {
    const clbl = ("xpc_" + al_str(fid) + "_c");
    const poff = xaBeX64FrProfOff(fr);
    const __th_1 = st;
    const __th_2 = xaBeX64Emit([16n, 11n, clbl], __th_1);
    const __th_3 = xaBeX64Emit([11n, 11n, 1n], __th_2);
    const __th_4 = xaBeX64Emit([17n, clbl, 11n], __th_3);
    const __th_5 = xaBeX64Emit([18n, 2n], __th_4);
    const __th_6 = xaBeX64Emit([18n, 0n], __th_5);
    const __th_7 = xaBeX64Emit([68n], __th_6);
    const __th_8 = xaBeX64Emit([34n, 2n, 32n], __th_7);
    const __th_9 = xaBeX64Emit([25n, 0n, 2n], __th_8);
    const __th_10 = xaBeX64Emit([3n, 5n, poff, 0n], __th_9);
    const __th_11 = xaBeX64Emit([19n, 0n], __th_10);
    return xaBeX64Emit([19n, 2n], __th_11);
  }
}

/** When (prof-fid N) is set, add elapsed RDTSC cycles since entry into accumulator xpc_N_t. */
export function xaBeX64EmitProfExit(fr: unknown, st: unknown): unknown {
  const fid = xaBeX64FrProfFid(fr);
  if ((fid === null)) {
    return st;
  } else {
    const tlbl = ("xpc_" + al_str(fid) + "_t");
    const poff = xaBeX64FrProfOff(fr);
    const __th_1 = st;
    const __th_2 = xaBeX64Emit([18n, 2n], __th_1);
    const __th_3 = xaBeX64Emit([18n, 0n], __th_2);
    const __th_4 = xaBeX64Emit([68n], __th_3);
    const __th_5 = xaBeX64Emit([34n, 2n, 32n], __th_4);
    const __th_6 = xaBeX64Emit([25n, 0n, 2n], __th_5);
    const __th_7 = xaBeX64Emit([2n, 11n, 5n, poff], __th_6);
    const __th_8 = xaBeX64Emit([24n, 0n, 11n], __th_7);
    const __th_9 = xaBeX64Emit([16n, 11n, tlbl], __th_8);
    const __th_10 = xaBeX64Emit([23n, 11n, 0n], __th_9);
    const __th_11 = xaBeX64Emit([17n, tlbl, 11n], __th_10);
    const __th_12 = xaBeX64Emit([19n, 0n], __th_11);
    return xaBeX64Emit([19n, 2n], __th_12);
  }
}

/** Flatten string/symbol/list entry alias specifications into a list of assembly label names. */
export function xaBeX64CollectEntryNames(xs: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return acc;
  } else {
    const x = head(xs);
    if (stringp(x)) {
      return xaBeX64CollectEntryNames(tail(xs), cons(x, acc));
    } else if (symbolp(x)) {
      return xaBeX64CollectEntryNames(tail(xs), cons(symbolToString(x), acc));
    } else if (pairp(x)) {
      if (al_truthy(xaAirProperListP(x))) {
        return xaBeX64CollectEntryNames(xaAppendFast(x, tail(xs)), acc);
      } else {
        return xaBeX64CollectEntryNames(tail(xs), acc);
      }
    } else {
      return xaBeX64CollectEntryNames(tail(xs), acc);
    }
  }
}

/** Extract additional public entry labels declared via (entry ...) function attributes. */
export function xaBeX64FnEntryAliases(attrs: unknown, acc: unknown): unknown {
  if ((attrs === null)) {
    return reverse(acc);
  } else {
    const it = head(attrs);
    if ((pairp(it) && al_equal(al_str(head(it)), "entry") && pairp(tail(it)))) {
      return xaBeX64FnEntryAliases(tail(attrs), xaBeX64CollectEntryNames(tail(it), acc));
    } else {
      return xaBeX64FnEntryAliases(tail(attrs), acc);
    }
  }
}

/** Emit label definitions for all extra function entry aliases at the function's start address. */
export function xaBeX64EmitEntryAliases(aliases: unknown, st: unknown): unknown {
  if ((aliases === null)) {
    return st;
  } else {
    return xaBeX64EmitEntryAliases(tail(aliases), xaBeX64Emit([0n, head(aliases)], st));
  }
}

/**
 * Emit the sandbox fuel tick: decrement the gs:[328] budget through r11 and `jl rt_sandbox_fuel_err` once it goes
 * negative (direct jump: only valid where rsp == 8 mod 16, i.e. a function entry or a frameless body).
 */
export function xaBeX64EmitSbFuel(st: unknown): unknown {
  const __th_1 = st;
  const __th_2 = xaBeX64Emit([70n, 11n, 328n], __th_1);
  const __th_3 = xaBeX64Emit([12n, 11n, 1n], __th_2);
  const __th_4 = xaBeX64Emit([71n, 328n, 11n], __th_3);
  return xaBeX64Emit([5n, "l", "rt_sandbox_fuel_err"], __th_4);
}

/**
 * Loop-header sandbox fuel tick: frameless functions keep rsp == 8 (mod 16) so the direct `jl` matches the callee
 * ABI; framed bodies sit at rsp == 0 (mod 16), so branch to a cold stub that CALLs rt_sandbox_fuel_err instead.
 */
export function xaBeX64EmitSbFuelLoop(framelessP: unknown, st: unknown): unknown {
  if (al_truthy(framelessP)) {
    return xaBeX64EmitSbFuel(st);
  } else {
    const lr = xaBeX64NewLbl(".Lsbf_", st);
    const lsbf = head(lr);
    const __th_1 = tail(lr);
    const __th_2 = xaBeX64Emit([70n, 11n, 328n], __th_1);
    const __th_3 = xaBeX64Emit([12n, 11n, 1n], __th_2);
    const __th_4 = xaBeX64Emit([71n, 328n, 11n], __th_3);
    const __th_5 = xaBeX64Emit([5n, "l", lsbf], __th_4);
    const __th_6 = xaBeX64EmitCold([0n, lsbf], __th_5);
    const __th_7 = xaBeX64EmitCold([9n, "rt_sandbox_fuel_err"], __th_6);
    return xaBeX64EmitCold([75n], __th_7);
  }
}

/**
 * Emit the `gs:[504]` entry stack guard; frames larger than 4 KiB add `frame-bytes` to the limit
 * with unsigned-wrap trapping so a large `sub rsp` cannot jump into or past a guard page.
 */
export function xaBeX64EmitStackGuard(frameBytes: unknown, st: unknown): unknown {
  if ((frameBytes <= 4096n)) {
    const __th_1 = st;
    const __th_2 = xaBeX64Emit([70n, 11n, 504n], __th_1);
    const __th_3 = xaBeX64Emit([22n, 4n, 11n], __th_2);
    return xaBeX64Emit([5n, "be", "rt_sb_stack_err"], __th_3);
  } else if (al_truthy(xaBeX64I32Fits(frameBytes))) {
    const lr = xaBeX64NewLbl(".Lsg_", st);
    const lok = head(lr);
    const __th_1 = tail(lr);
    const __th_2 = xaBeX64Emit([70n, 11n, 504n], __th_1);
    const __th_3 = xaBeX64Emit([28n, 11n, 11n], __th_2);
    const __th_4 = xaBeX64Emit([5n, "e", lok], __th_3);
    const __th_5 = xaBeX64Emit([11n, 11n, frameBytes], __th_4);
    const __th_6 = xaBeX64Emit([5n, "b", "rt_sb_stack_err"], __th_5);
    const __th_7 = xaBeX64Emit([22n, 4n, 11n], __th_6);
    const __th_8 = xaBeX64Emit([5n, "be", "rt_sb_stack_err"], __th_7);
    return xaBeX64Emit([0n, lok], __th_8);
  } else {
    const lr = xaBeX64NewLbl(".Lsg_", st);
    const lok = head(lr);
    const __th_1 = tail(lr);
    const __th_2 = xaBeX64Emit([70n, 11n, 504n], __th_1);
    const __th_3 = xaBeX64Emit([28n, 11n, 11n], __th_2);
    const __th_4 = xaBeX64Emit([5n, "e", lok], __th_3);
    const __th_5 = xaBeX64Emit([7n, "rt_sb_stack_err"], __th_4);
    return xaBeX64Emit([0n, lok], __th_5);
  }
}

/**
 * Emit the function entry label(s), gs:[504] stack overflow guard (unless noguard), the sandbox frame-size cap and
 * fuel tick (sandbox JIT units), counted/uncounted/frameless frame setup, callee-root saves, and optional profiler hook.
 * A counted frame whose GC slot count the GC walkers could not scan fails the compile (`xa-frame-slots-check`).
 */
export function xaBeX64EmitPrologueOpts(fnLbl: unknown, aliases: unknown, noguardP: unknown, fr: unknown, st: unknown): unknown {
  const countedP = xaBeX64FrCountedP(fr);
  const framelessP = xaBeX64FrFramelessP(fr);
  const nTot = xaBeX64FrNTot(fr);
  const savedRoots = xaBeX64FrSavedRoots(fr);
  const kRoots = xaListLen(savedRoots);
  const rawSub = xaBeX64FrRawSub(fr);
  const totBytes = xaBeX64FrTotBytes(fr);
  const sbP = ((!al_truthy(noguardP)) ? xaCmodSandboxP(nth(2n, st)) : null);
  const _sbFchk = (
    (al_truthy(sbP) && (totBytes > 32768n))
      ? (() => { throw new Error("Sandbox frame size limit exceeded"); })()
      : true
  );
  const _gcFchk = (al_truthy(countedP) ? xaFrameSlotsCheck(nTot) : 0n);
  const st0 = xaBeX64EmitEntryAliases(aliases, xaBeX64Emit([0n, fnLbl], st));
  const st1a = (
    al_truthy(noguardP)
      ? st0
      : xaBeX64EmitStackGuard((al_truthy(framelessP) ? 0n : al_wrap((totBytes + 16n))), st0)
  );
  const st1 = (al_truthy(sbP) ? xaBeX64EmitSbFuel(st1a) : st1a);
  if (al_truthy(framelessP)) {
    return st1;
  } else if (al_truthy(countedP)) {
    const st2 = (() => {
      const __th_1 = st1;
      const __th_2 = xaBeX64Emit([18n, 5n], __th_1);
      const __th_3 = xaBeX64Emit([1n, 5n, 4n], __th_2);
      return xaBeX64Emit([20n, nTot], __th_3);
    })();
    const st3 = xaBeX64PushRoots(savedRoots, st2);
    const st4 = xaBeX64PushNilSlots(al_wrap((nTot - kRoots)), st3);
    const st5 = ((rawSub > 0n) ? xaBeX64Emit([12n, 4n, rawSub], st4) : st4);
    return xaBeX64EmitProfEntry(fr, st5);
  } else {
    const sraw = xaBeX64FrSavedRawOffs(fr);
    const st2 = (() => {
      const __th_1 = st1;
      const __th_2 = xaBeX64Emit([18n, 5n], __th_1);
      const __th_3 = xaBeX64Emit([1n, 5n, 4n], __th_2);
      return xaBeX64Emit([20n, xaBeX64NhrHdrTag(sraw)], __th_3);
    })();
    const __th_1 = ((rawSub > 0n) ? xaBeX64Emit([12n, 4n, rawSub], st2) : st2);
    const __th_2 = xaBeX64SaveRawRoots(sraw, __th_1);
    return xaBeX64EmitProfEntry(fr, __th_2);
  }
}

/** Emit the standard guarded prologue with no extra entry aliases. */
export function xaBeX64EmitPrologue(fnLbl: unknown, fr: unknown, st: unknown): unknown {
  return xaBeX64EmitPrologueOpts(fnLbl, null, null, fr, st);
}

/** Restore callee-saved roots and tear down the rbp/rsp stack frame (no-op for frameless leaves). */
export function xaBeX64EmitEpilogue(fr: unknown, st: unknown): unknown {
  if (al_truthy(xaBeX64FrFramelessP(fr))) {
    return st;
  } else if (al_truthy(xaBeX64FrCountedP(fr))) {
    const __th_1 = st;
    const __th_2 = xaBeX64RestoreRootsCounted(xaBeX64FrSavedRoots(fr), 0n, __th_1);
    const __th_3 = xaBeX64Emit([1n, 4n, 5n], __th_2);
    return xaBeX64Emit([19n, 5n], __th_3);
  } else {
    const __th_1 = st;
    const __th_2 = xaBeX64RestoreRootsRaw(xaBeX64FrSavedRawOffs(fr), __th_1);
    const __th_3 = xaBeX64Emit([1n, 4n, 5n], __th_2);
    return xaBeX64Emit([19n, 5n], __th_3);
  }
}

/** Build a fast lookup set of vreg ids whose RA live interval has a valid start position. */
export function xaBeX64LiveVidsMap(ivs: unknown, m: unknown): unknown {
  if ((ivs === null)) {
    return m;
  } else {
    const iv = head(ivs);
    const s = xaAirRaIvStart(iv);
    return xaBeX64LiveVidsMap(tail(ivs), ((s >= 0n) ? mapPut(m, xaAirRaIvVid(iv), true) : m));
  }
}

/**
 * Largest vreg id a dense live-set bit table covers: 4000 slots (32000 bytes) stay below the 32 KiB young-generation
 * object limit and bound the whole-vector copy each `i64-vec-set` makes in the Stage-0 VM.
 */
export function xaBeX64LiveVidsCap(): bigint {
  return 4000n;
}

/**
 * Sets slot `vid` of an `nv`-slot dense live-set bit table for every interval with a valid start position, or nil
 * for an interval whose vreg id falls outside the table (RA leaves ids equal to their vreg index except on its
 * restart path), which sends the caller back to the hash set.
 */
// local
/** @unique v: !i64-vec */
function xaBeX64LiveVidsFill(ivs: unknown, v: bigint[], nv: bigint): unknown {
  if ((ivs === null)) {
    return v;
  } else {
    const iv = head(ivs);
    const s = xaAirRaIvStart(iv);
    const vid = xaAirRaIvVid(iv);
    if ((s < 0n)) {
      return xaBeX64LiveVidsFill(tail(ivs), v, nv);
    } else if ((numberp(vid) && (vid >= 0n) && (vid < nv))) {
      return xaBeX64LiveVidsFill(tail(ivs), i64VecSet(v, vid, 1n), nv);
    } else {
      return null;
    }
  }
}

/**
 * Live-vreg set of an RA interval list over `nv` vregs as a dense bit table, falling back to the hash set past the
 * dense cap or for an out-of-range id. Read it only through xa-be-x64-live-vid-p: a function's hundreds of live
 * vreg ids cost one vector slot each here instead of a hashed map insertion.
 */
export function xaBeX64LiveVids(ivs: unknown, nv: bigint): unknown {
  if (((nv <= 0n) || (nv > xaBeX64LiveVidsCap()))) {
    return xaBeX64LiveVidsMap(ivs, new Map());
  } else {
    const v = xaBeX64LiveVidsFill(ivs, new Array(al_idx(nv)).fill(0n), nv);
    if ((v === null)) {
      return xaBeX64LiveVidsMap(ivs, new Map());
    } else {
      return v;
    }
  }
}

/** True when vreg id `vid` has a live RA interval in either live-set representation (a nil id is never live). */
export function xaBeX64LiveVidP(liveM: unknown, vid: unknown): unknown {
  if (Array.isArray(liveM)) {
    return (
      numberp(vid) &&
      (
        al_bool((vid >= 0n)) &&
        (al_bool((vid < al_len(liveM))) && al_bool((al_vec_ref(liveM, vid) === 1n)))
      )
    );
  } else {
    return al_bool(liveM.has(vid));
  }
}

/** Bounds-check an overflow argument slot against the 1024-qword gs:[512..] thread-context buffer. */
export function xaBeX64ExtraArgSlotOkP(eidx: unknown, rk: unknown): unknown {
  const nq = (al_eq(rk, sym("simd")) ? 2n : 1n);
  return al_bool((al_wrap((eidx + nq)) <= 1024n));
}

/**
 * Split incoming parameters into SysV register parcopy pairs (6 GPR, 8 XMM), gs:[512..]
 * overflow loads (skipping dead parameters), and `has-extra-p` so stale gs:[200] is always cleared.
 */
export function xaBeX64EntryParamSplit(params: unknown, gidx: unknown, fidx: unknown, eidx: unknown, locMap: unknown, vmap: unknown, liveM: unknown, target: unknown, regPairs: unknown, extras: unknown): unknown {
  if ((params === null)) {
    if ((eidx > 1024n)) {
      throw new Error(("x64 entry extra-args overflow: max 1024 qwords, got " + al_str(eidx)));
    } else {
      return [reverse(regPairs), reverse(extras), al_bool((eidx > 0n))];
    }
  } else {
    const p = head(params);
    const pname = xaAirVParamName(p);
    const pty = xaAirVParamType(p);
    const rk = xaAirRaRepKind(xaAirRaNormRep(pty));
    const fpOrSimd = (al_eq(rk, sym("fp")) || al_eq(rk, sym("simd")));
    const simdP = al_eq(rk, sym("simd"));
    const vid0 = xaAirRaVmapGet(vmap, pname);
    const vid = ((vid0 === null) ? -1n : vid0);
    const liveP = ((vid >= 0n) ? xaBeX64LiveVidP(liveM, vid) : null);
    const locRaw = ((!al_truthy(liveP)) ? null : (locMap.get(vid) ?? null));
    const loc = (
      ((!(locRaw === null)) && al_truthy(simdP) && al_truthy(xaAirRaRawSlotP(locRaw)))
        ? [sym("simd-slot"), nth(1n, locRaw)]
        : locRaw
    );
    const targs = xaAirRaTgtArgs(target);
    const tfp = xaAirRaTgtFp(target);
    if (al_truthy(fpOrSimd)) {
      if (al_truthy(xaAirIntFpArgRegP(null, fidx))) {
        return xaBeX64EntryParamSplit(tail(params), gidx, al_wrap((fidx + 1n)), eidx, locMap, vmap, liveM, target, ((loc === null) ? regPairs : cons(cons(loc, nth(fidx, tfp)), regPairs)), extras);
      } else {
        const nextEidx = al_wrap((eidx + (al_truthy(simdP) ? 2n : 1n)));
        if ((!(al_truthy(xaBeX64ExtraArgSlotOkP(eidx, rk))))) {
          throw new Error(("x64 entry extra-args overflow at slot " + al_str(eidx)));
        } else {
          return xaBeX64EntryParamSplit(tail(params), gidx, al_wrap((fidx + 1n)), nextEidx, locMap, vmap, liveM, target, regPairs, ((loc === null) ? extras : cons([eidx, rk, loc], extras)));
        }
      }
    } else if ((gidx < 6n)) {
      return xaBeX64EntryParamSplit(tail(params), al_wrap((gidx + 1n)), fidx, eidx, locMap, vmap, liveM, target, ((loc === null) ? regPairs : cons(cons(loc, nth(gidx, targs)), regPairs)), extras);
    } else {
      if ((!(al_truthy(xaBeX64ExtraArgSlotOkP(eidx, sym("gpr")))))) {
        throw new Error(("x64 entry extra-args overflow at slot " + al_str(eidx)));
      } else {
        return xaBeX64EntryParamSplit(tail(params), al_wrap((gidx + 1n)), fidx, al_wrap((eidx + 1n)), locMap, vmap, liveM, target, regPairs, ((loc === null) ? extras : cons([eidx, rk, loc], extras)));
      }
    }
  }
}

/**
 * Load overflow parameters (>6 GPR / >8 XMM) from gs:[512..] and clear gs:[200] extra-argc whenever
 * any overflow slot exists, even if all overflow parameters are dead.
 */
export function xaBeX64LoadExtraParams(hasExtraP: unknown, extras: unknown, fr: unknown, st: unknown): unknown {
  if ((!al_truthy(hasExtraP))) {
    return st;
  } else {
    const __th_1 = st;
    const __th_2 = xaBeX64LoadExtraParamsLoop(extras, fr, __th_1);
    return xaBeX64Emit([150n, 200n, 0n], __th_2);
  }
}

/** Emit per-slot loads from the thread-context extra-args buffer into allocated GPR/XMM/stack locations. */
export function xaBeX64LoadExtraParamsLoop(extras: unknown, fr: unknown, st: unknown): unknown {
  if ((extras === null)) {
    return st;
  } else {
    const it = head(extras);
    const eidx = nth(0n, it);
    const rk = nth(1n, it);
    const _chk = (
      al_truthy(xaBeX64ExtraArgSlotOkP(eidx, rk))
        ? null
        : (() => { throw new Error(("x64 callee extra-args overflow at slot " + al_str(eidx))); })()
    );
    const xloc = xaBeX64ResolveLocTyped(nth(2n, it), al_eq(rk, sym("simd")), fr);
    const off = al_wrap((512n + al_wrap((8n * eidx))));
    const st1 = (al_eq(rk, sym("simd")) ? (
      al_eq(head(xloc), sym("xmm"))
        ? (() => {
          const __th_1 = st;
          const __th_2 = xaBeX64Emit([70n, 11n, 0n], __th_1);
          return xaBeX64Emit([97n, tail(xloc), 11n, off], __th_2);
        })()
        : (() => {
          const tx = xaBeX64PickXmmTemp(null);
          const tmp0 = xaBeX64FrTmp0(fr);
          const __th_1 = st;
          const __th_2 = xaBeX64Emit([98n, 5n, tmp0, tx], __th_1);
          const __th_3 = xaBeX64Emit([70n, 11n, 0n], __th_2);
          const __th_4 = xaBeX64Emit([97n, tx, 11n, off], __th_3);
          const __th_5 = xaBeX64StoreXmm(xloc, tx, fr, __th_4);
          return xaBeX64Emit([97n, tx, 5n, tmp0], __th_5);
        })()
    ) : (al_eq(rk, sym("fp")) ? (
      al_eq(head(xloc), sym("xmm"))
        ? (() => {
          const __th_1 = st;
          const __th_2 = xaBeX64Emit([70n, 11n, off], __th_1);
          return xaBeX64Emit([79n, tail(xloc), 11n], __th_2);
        })()
        : (() => {
          const __th_1 = st;
          const __th_2 = xaBeX64Emit([70n, 11n, off], __th_1);
          return xaBeX64StoreGpr(xloc, 11n, __th_2);
        })()
    ) : (al_eq(head(xloc), sym("gpr")) ? xaBeX64Emit([70n, tail(xloc), off], st) : (() => {
      const __th_1 = st;
      const __th_2 = xaBeX64Emit([70n, 11n, off], __th_1);
      return xaBeX64StoreGpr(xloc, 11n, __th_2);
    })())));
    return xaBeX64LoadExtraParamsLoop(tail(extras), fr, st1);
  }
}

/** Build entry parallel-copy pairs capturing closure-self from r10 for live l.clo.self vregs. */
export function xaBeX64CloSelfPairs(vids: unknown, locMap: unknown, liveM: unknown, acc: unknown): unknown {
  if ((vids === null)) {
    return reverse(acc);
  } else {
    const vid = head(vids);
    const liveP = xaBeX64LiveVidP(liveM, vid);
    const loc = (al_truthy(liveP) ? (locMap.get(vid) ?? null) : null);
    return xaBeX64CloSelfPairs(tail(vids), locMap, liveM, ((loc === null) ? acc : cons(cons(loc, "r10"), acc)));
  }
}

/** Resolve and emit cycle-free entry parameter and r10 closure-self copies plus overflow arg loads. */
export function xaBeX64EmitEntryParams(airFn: unknown, raRes: unknown, locMap: unknown, vmap: unknown, fr: unknown, target: unknown, cloSelfVids: unknown, st: unknown): unknown {
  if (al_truthy(xaAirIntFnV2P(airFn))) {
    return xaBeX64EmitEntryParamsV2(airFn, raRes, locMap, vmap, fr, target, cloSelfVids, st);
  } else {
    const params = xaAirFnParams(airFn);
    const liveM = xaBeX64FrLiveM(fr);
    const sp = xaBeX64EntryParamSplit(params, 0n, 0n, 0n, locMap, vmap, liveM, target, null, null);
    const cloPairs = xaBeX64CloSelfPairs(cloSelfVids, locMap, liveM, null);
    const regPairs = xaAppendFast(nth(0n, sp), cloPairs);
    const extras = nth(1n, sp);
    const hasExtraP = nth(2n, sp);
    const movs = ((regPairs === null) ? null : xaBeX64ResolveParcopyFr(regPairs, fr));
    if ((pairp(movs) && al_eq(head(movs), sym("err")))) {
      throw new Error(("Entry parcopy error: " + nth(1n, movs)));
    } else {
      const st1 = xaBeX64EmitParcopyMovs(movs, fr, st);
      return xaBeX64LoadExtraParams(hasExtraP, extras, fr, st1);
    }
  }
}

/** Map immediate multipliers 3, 5, and 9 to LEA SIB scale shifts (1, 2, 3) for single-cycle multiply. */
export function xaBeX64MulLeaSc(imm: unknown): unknown {
  if ((imm === 3n)) {
    return 1n;
  } else if ((imm === 5n)) {
    return 2n;
  } else if ((imm === 9n)) {
    return 3n;
  } else {
    return 0n;
  }
}

/** Count trailing zero bits of a positive integer to compute log2 for power-of-two shift lowering, or -1 if non-power-of-two. */
export function xaBeX64Pow2ShiftLoop(n: unknown, sh: unknown): unknown {
  if ((n === 1n)) {
    return sh;
  } else if (((n & 1n) === 1n)) {
    return -1n;
  } else {
    return xaBeX64Pow2ShiftLoop((n >> 1n), al_wrap((sh + 1n)));
  }
}

/** Return log2(imm) when `imm >= 2` is an exact power of two for shift strength reduction, or -1 otherwise. */
export function xaBeX64Pow2Shift(imm: unknown): unknown {
  if (((imm >= 2n) && ((imm & al_wrap((imm - 1n))) === 0n))) {
    return xaBeX64Pow2ShiftLoop(imm, 0n);
  } else {
    return -1n;
  }
}

/** Return true if an AIR type string is a 64-bit GPR-wide value (`i64`, `val`, or `ptr`). */
export function xaBeX64W64P(dty: unknown): unknown {
  return (al_equal(dty, "i64") || (al_equal(dty, "val") || al_equal(dty, "ptr")));
}

/** Helper for 2-operand ALU on GPRs (handles any combination of reg/mem/imm) */
export function xaBeX64EmitAluGpr(rrOp: unknown, riOp: unknown, dstXloc: unknown, opA0: unknown, opB0: unknown, dty: unknown, locMap: unknown, vmap: unknown, fr: unknown, dataMap: unknown, st: unknown): unknown {
  const commP = (
    al_bool((rrOp === 23n)) ||
    (
      al_bool((rrOp === 37n)) ||
      (al_bool((rrOp === 26n)) || (al_bool((rrOp === 25n)) || al_bool((rrOp === 27n))))
    )
  );
  const swapAb = (
    al_truthy(commP)
      ? (al_eq(xaAirVOpTag(opA0), sym("imm-i")) && al_bool((!(al_eq(xaAirVOpTag(opB0), sym("imm-i"))))))
      : null
  );
  const opA = (al_truthy(swapAb) ? opB0 : opA0);
  const opB = (al_truthy(swapAb) ? opA0 : opB0);
  const aVarP = al_eq(xaAirVOpTag(opA), sym("var"));
  const bVarP = al_eq(xaAirVOpTag(opB), sym("var"));
  const aXloc = (al_truthy(aVarP) ? xaBeX64VregLoc(xaAirVOpArg1(opA), locMap, vmap, fr) : null);
  const bXloc = (al_truthy(bVarP) ? xaBeX64VregLoc(xaAirVOpArg1(opB), locMap, vmap, fr) : null);
  const dg = xaBeX64OpGprId(dstXloc);
  const ag = (al_truthy(aVarP) ? xaBeX64OpGprId(aXloc) : -1n);
  const bg = (al_truthy(bVarP) ? xaBeX64OpGprId(bXloc) : -1n);
  const bImmOk = (
    (!(riOp === null))
      ? (al_eq(xaAirVOpTag(opB), sym("imm-i")) ? xaBeX64I32Fits(xaAirVOpArg1(opB)) : null)
      : null
  );
  if (((rrOp === 26n) &&
    al_truthy(xaBeX64W64P(dty)) &&
    al_eq(xaAirVOpTag(opB), sym("imm-i")) &&
    al_equal(xaAirVOpArg1(opB), 4294967295n))) {
    const rD = ((dg >= 0n) ? dg : 11n);
    if ((ag >= 0n)) {
      const __th_1 = st;
      const __th_2 = xaBeX64Emit([56n, rD, ag], __th_1);
      return xaBeX64StoreGpr(dstXloc, rD, __th_2);
    } else {
      const __th_1 = st;
      const __th_2 = xaBeX64LoadOpGpr(opA, rD, locMap, vmap, fr, null, dataMap, __th_1);
      const __th_3 = xaBeX64Emit([56n, rD, rD], __th_2);
      return xaBeX64StoreGpr(dstXloc, rD, __th_3);
    }
  } else if (((rrOp === 24n) &&
    al_eq(xaAirVOpTag(opA), sym("imm-i")) &&
    al_equal(xaAirVOpArg1(opA), 0n) &&
    al_truthy(bVarP))) {
    const rD = ((dg >= 0n) ? dg : 11n);
    const __th_1 = st;
    const __th_2 = xaBeX64LoadOpGpr(opB, rD, locMap, vmap, fr, null, dataMap, __th_1);
    const __th_3 = xaBeX64Emit([61n, rD], __th_2);
    const __th_4 = xaBeX64WrapRegWidth(rD, dty, true, __th_3);
    return xaBeX64StoreGpr(dstXloc, rD, __th_4);
  } else if (al_truthy(bImmOk)) {
    const rD = ((dg >= 0n) ? dg : 11n);
    const imm = xaAirVOpArg1(opB);
    const w64P = xaBeX64W64P(dty);
    const mulSc = (((riOp === 77n) && (ag >= 0n) && (!((ag & 7n) === 4n))) ? xaBeX64MulLeaSc(imm) : 0n);
    const mulSh = ((riOp === 77n) ? xaBeX64Pow2Shift(imm) : -1n);
    const st1 = ((al_truthy(w64P) &&
      (imm === 0n) &&
      ((riOp === 11n) || (riOp === 12n) || (riOp === 32n) || (riOp === 33n))) ? xaBeX64LoadOpGpr(opA, rD, locMap, vmap, fr, null, dataMap, st) : ((al_truthy(w64P) && (((riOp === 31n) && (imm === -1n)) || ((riOp === 77n) && (imm === 1n)))) ? xaBeX64LoadOpGpr(opA, rD, locMap, vmap, fr, null, dataMap, st) : (((imm === 0n) && ((riOp === 77n) || (riOp === 31n))) ? xaBeX64Emit([4n, rD, 0n], st) : (((riOp === 77n) && (imm === 2n) && (ag >= 0n) && (!(rD === ag)) && (!((ag & 7n) === 4n))) ? xaBeX64Emit([148n, rD, ag, ag, 0n, 0n], st) : (((riOp === 77n) && (mulSh > 0n) && (mulSh < 64n)) ? (() => {
      const __th_1 = st;
      const __th_2 = xaBeX64LoadOpGpr(opA, rD, locMap, vmap, fr, null, dataMap, __th_1);
      return xaBeX64Emit([34n, rD, mulSh], __th_2);
    })() : ((mulSc > 0n) ? xaBeX64Emit([148n, rD, ag, ag, mulSc, 0n], st) : (((riOp === 11n) && (ag >= 0n) && (!(rD === ag))) ? xaBeX64Emit([14n, rD, ag, imm], st) : (((riOp === 12n) && (ag >= 0n) && (!(rD === ag)) && al_truthy(xaBeX64I32Fits((0n - imm)))) ? xaBeX64Emit([14n, rD, ag, (0n - imm)], st) : (() => {
      const __th_1 = st;
      const __th_2 = xaBeX64LoadOpGpr(opA, rD, locMap, vmap, fr, null, dataMap, __th_1);
      return xaBeX64Emit(((riOp === 77n) ? [77n, rD, rD, imm] : [riOp, rD, imm]), __th_2);
    })()))))))));
    const __th_1 = st1;
    const __th_2 = xaBeX64WrapRegWidth(rD, dty, true, __th_1);
    return xaBeX64StoreGpr(dstXloc, rD, __th_2);
  } else if ((dg >= 0n)) {
    const addSwap = al_bool(((bg & 7n) === 4n));
    const addBase = (al_truthy(addSwap) ? bg : ag);
    const addIdx = (al_truthy(addSwap) ? ag : bg);
    const canLea3 = (
      al_bool((rrOp === 23n)) &&
      (
        al_bool((ag >= 0n)) &&
        (al_bool((bg >= 0n)) && (al_bool((!(dg === ag))) && al_bool((!((addIdx & 7n) === 4n)))))
      )
    );
    if (al_truthy(canLea3)) {
      const __th_1 = st;
      const __th_2 = xaBeX64Emit([148n, dg, addBase, addIdx, 0n, 0n], __th_1);
      return xaBeX64WrapRegWidth(dg, dty, true, __th_2);
    } else if ((al_truthy(commP) && (bg === dg) && (!(ag === dg)))) {
      const st1 = ((ag >= 0n) ? st : xaBeX64LoadOpGpr(opA, 11n, locMap, vmap, fr, null, dataMap, st));
      const __th_1 = st1;
      const __th_2 = xaBeX64Emit([rrOp, dg, ((ag >= 0n) ? ag : 11n)], __th_1);
      return xaBeX64WrapRegWidth(dg, dty, true, __th_2);
    } else if ((al_truthy(commP) && (ag >= 0n) && (bg < 0n) && (!(ag === dg)))) {
      const __th_1 = st;
      const __th_2 = xaBeX64LoadOpGpr(opB, dg, locMap, vmap, fr, null, dataMap, __th_1);
      const __th_3 = xaBeX64Emit([rrOp, dg, ag], __th_2);
      return xaBeX64WrapRegWidth(dg, dty, true, __th_3);
    } else if (((bg === dg) && (!(al_equal(aXloc, bXloc))))) {
      const __th_1 = st;
      const __th_2 = xaBeX64Emit([1n, 11n, bg], __th_1);
      const __th_3 = xaBeX64LoadOpGpr(opA, dg, locMap, vmap, fr, null, dataMap, __th_2);
      const __th_4 = xaBeX64Emit([rrOp, dg, 11n], __th_3);
      return xaBeX64WrapRegWidth(dg, dty, true, __th_4);
    } else {
      const st1 = xaBeX64LoadOpGpr(opA, dg, locMap, vmap, fr, null, dataMap, st);
      if ((bg >= 0n)) {
        const __th_1 = st1;
        const __th_2 = xaBeX64Emit([rrOp, dg, bg], __th_1);
        return xaBeX64WrapRegWidth(dg, dty, true, __th_2);
      } else {
        const __th_1 = st1;
        const __th_2 = xaBeX64LoadOpGpr(opB, 11n, locMap, vmap, fr, null, dataMap, __th_1);
        const __th_3 = xaBeX64Emit([rrOp, dg, 11n], __th_2);
        return xaBeX64WrapRegWidth(dg, dty, true, __th_3);
      }
    }
  } else if ((bg >= 0n)) {
    const addSwap = al_bool(((bg & 7n) === 4n));
    const addBase = (al_truthy(addSwap) ? bg : ag);
    const addIdx = (al_truthy(addSwap) ? ag : bg);
    const canLea3 = (al_bool((rrOp === 23n)) && (al_bool((ag >= 0n)) && al_bool((!((addIdx & 7n) === 4n)))));
    const st1 = (
      al_truthy(canLea3)
        ? xaBeX64Emit([148n, 11n, addBase, addIdx, 0n, 0n], st)
        : (() => {
          const __th_1 = st;
          const __th_2 = xaBeX64LoadOpGpr(opA, 11n, locMap, vmap, fr, null, dataMap, __th_1);
          return xaBeX64Emit([rrOp, 11n, bg], __th_2);
        })()
    );
    const __th_1 = st1;
    const __th_2 = xaBeX64WrapRegWidth(11n, dty, true, __th_1);
    return xaBeX64StoreGpr(dstXloc, 11n, __th_2);
  } else {
    const t0 = xaBeX64PickGprTemp(((ag >= 0n) ? [ag] : null));
    const tmp0 = xaBeX64FrTmp0(fr);
    const __th_1 = st;
    const __th_2 = xaBeX64Emit([3n, 5n, tmp0, t0], __th_1);
    const __th_3 = xaBeX64LoadOpGpr(opA, t0, locMap, vmap, fr, null, dataMap, __th_2);
    const __th_4 = xaBeX64LoadOpGpr(opB, 11n, locMap, vmap, fr, null, dataMap, __th_3);
    const __th_5 = xaBeX64Emit([rrOp, t0, 11n], __th_4);
    const __th_6 = xaBeX64WrapRegWidth(t0, dty, true, __th_5);
    const __th_7 = xaBeX64StoreGpr(dstXloc, t0, __th_6);
    return xaBeX64Emit([2n, t0, 5n, tmp0], __th_7);
  }
}

/** Emit ovf/carry arithmetic: sets res_dst and RFLAGS; optionally materializes flag_dst */
export function xaBeX64EmitAluOvfCore(rrOp: unknown, cc: unknown, dRes: unknown, dFlag: unknown, matFlagP: unknown, opA: unknown, opB: unknown, locMap: unknown, vmap: unknown, fr: unknown, dataMap: unknown, st: unknown): unknown {
  const dg = xaBeX64OpGprId(dRes);
  const fg = (al_truthy(matFlagP) ? xaBeX64OpGprId(dFlag) : 0n);
  const aVarP = al_eq(xaAirVOpTag(opA), sym("var"));
  const bVarP = al_eq(xaAirVOpTag(opB), sym("var"));
  const aXloc = (al_truthy(aVarP) ? xaBeX64VregLoc(xaAirVOpArg1(opA), locMap, vmap, fr) : null);
  const bXloc = (al_truthy(bVarP) ? xaBeX64VregLoc(xaAirVOpArg1(opB), locMap, vmap, fr) : null);
  const ag = (al_truthy(aVarP) ? xaBeX64OpGprId(aXloc) : -1n);
  const bg = (al_truthy(bVarP) ? xaBeX64OpGprId(bXloc) : -1n);
  const needT0 = ((dg < 0n) ? true : (al_truthy(matFlagP) ? al_bool((fg < 0n)) : null));
  const forb = (() => {
    const f1 = ((dg >= 0n) ? [dg] : null);
    const f2 = ((al_truthy(matFlagP) && (fg >= 0n)) ? cons(fg, f1) : f1);
    const f3 = ((ag >= 0n) ? cons(ag, f2) : f2);
    if ((bg >= 0n)) {
      return cons(bg, f3);
    } else {
      return f3;
    }
  })();
  const t0 = (al_truthy(needT0) ? xaBeX64PickGprTemp(forb) : -1n);
  const tmp0 = xaBeX64FrTmp0(fr);
  const rRes = ((dg >= 0n) ? dg : t0);
  const rFlg = ((al_truthy(matFlagP) && (fg >= 0n)) ? fg : t0);
  const st0 = (al_truthy(needT0) ? xaBeX64Emit([3n, 5n, tmp0, t0], st) : st);
  const bImm = (
    ((rrOp === 37n) &&
      al_eq(xaAirVOpTag(opB), sym("imm-i")) &&
      al_truthy(xaBeX64I32Fits(xaAirVOpArg1(opB))))
      ? xaAirVOpArg1(opB)
      : null
  );
  const st1 = ((!(bImm === null)) ? (
    (ag >= 0n)
      ? xaBeX64Emit([77n, rRes, ag, bImm], st0)
      : (() => {
        const __th_1 = st0;
        const __th_2 = xaBeX64LoadOpGpr(opA, rRes, locMap, vmap, fr, null, dataMap, __th_1);
        return xaBeX64Emit([77n, rRes, rRes, bImm], __th_2);
      })()
  ) : (((bg === rRes) && (!(al_equal(aXloc, bXloc)))) ? (() => {
    const __th_1 = st0;
    const __th_2 = xaBeX64Emit([1n, 11n, bg], __th_1);
    const __th_3 = xaBeX64LoadOpGpr(opA, rRes, locMap, vmap, fr, null, dataMap, __th_2);
    return xaBeX64Emit([rrOp, rRes, 11n], __th_3);
  })() : (() => {
    const s1 = xaBeX64LoadOpGpr(opA, rRes, locMap, vmap, fr, null, dataMap, st0);
    if ((bg >= 0n)) {
      return xaBeX64Emit([rrOp, rRes, bg], s1);
    } else {
      const __th_1 = s1;
      const __th_2 = xaBeX64LoadOpGpr(opB, 11n, locMap, vmap, fr, null, dataMap, __th_1);
      return xaBeX64Emit([rrOp, rRes, 11n], __th_2);
    }
  })()));
  const st2 = ((dg < 0n) ? xaBeX64StoreGpr(dRes, rRes, st1) : st1);
  const st4 = (
    (!al_truthy(matFlagP))
      ? st2
      : (() => {
        const st3 = (() => {
          const __th_1 = st2;
          const __th_2 = xaBeX64Emit([140n, cc, rFlg], __th_1);
          return xaBeX64Emit([141n, rFlg], __th_2);
        })();
        if ((fg < 0n)) {
          return xaBeX64StoreGpr(dFlag, rFlg, st3);
        } else {
          return st3;
        }
      })()
  );
  if (al_truthy(needT0)) {
    return xaBeX64Emit([2n, t0, 5n, tmp0], st4);
  } else {
    return st4;
  }
}

/** Emit overflow- or carry-checked arithmetic that materializes both result and b1 flag. */
export function xaBeX64EmitAluOvf(rrOp: unknown, cc: unknown, dRes: unknown, dFlag: unknown, opA: unknown, opB: unknown, locMap: unknown, vmap: unknown, fr: unknown, dataMap: unknown, st: unknown): unknown {
  return xaBeX64EmitAluOvfCore(rrOp, cc, dRes, dFlag, true, opA, opB, locMap, vmap, fr, dataMap, st);
}

/** Map zero-comparison condition codes to flag predicates valid after `test r, r` (identical ZF/SF/OF=0/CF=0 to `cmp r, 0`). */
export function xaBeX64Test0Cc(cc: unknown): unknown {
  if ((al_equal(cc, "e") || al_equal(cc, "ne") || al_equal(cc, "le") || al_equal(cc, "g"))) {
    return cc;
  } else if (al_equal(cc, "l")) {
    return "s";
  } else if (al_equal(cc, "ge")) {
    return "ns";
  } else if (al_equal(cc, "a")) {
    return "ne";
  } else if (al_equal(cc, "be")) {
    return "e";
  } else {
    return null;
  }
}

/** Reverse an x86-64 condition code for swapped comparison operands (`a < b` -> `b > a`), or nil if unknown. */
export function xaBeX64SwapCc(cc: unknown): unknown {
  if (al_equal(cc, "e")) {
    return "e";
  } else if (al_equal(cc, "ne")) {
    return "ne";
  } else if (al_equal(cc, "l")) {
    return "g";
  } else if (al_equal(cc, "g")) {
    return "l";
  } else if (al_equal(cc, "le")) {
    return "ge";
  } else if (al_equal(cc, "ge")) {
    return "le";
  } else if (al_equal(cc, "b")) {
    return "a";
  } else if (al_equal(cc, "a")) {
    return "b";
  } else if (al_equal(cc, "be")) {
    return "ae";
  } else if (al_equal(cc, "ae")) {
    return "be";
  } else {
    return null;
  }
}

/** Emit integer comparison into RFLAGS without clobbering any vreg; returns (cons eff-cc st1) */
export function xaBeX64EmitCmpFlagsCc(cc0: unknown, forbid: unknown, opA0: unknown, opB0: unknown, locMap: unknown, vmap: unknown, fr: unknown, dataMap: unknown, st: unknown): unknown {
  const swapCc = (
    ((!(cc0 === null)) &&
      al_eq(xaAirVOpTag(opA0), sym("imm-i")) &&
      al_truthy(xaBeX64I32Fits(xaAirVOpArg1(opA0))) &&
      al_eq(xaAirVOpTag(opB0), sym("var")))
      ? xaBeX64SwapCc(cc0)
      : null
  );
  const cc = ((swapCc === null) ? cc0 : swapCc);
  const opA = ((swapCc === null) ? opA0 : opB0);
  const opB = ((swapCc === null) ? opB0 : opA0);
  const aVarP = al_eq(xaAirVOpTag(opA), sym("var"));
  const bVarP = al_eq(xaAirVOpTag(opB), sym("var"));
  const aXloc = (al_truthy(aVarP) ? xaBeX64VregLoc(xaAirVOpArg1(opA), locMap, vmap, fr) : null);
  const bXloc = (al_truthy(bVarP) ? xaBeX64VregLoc(xaAirVOpArg1(opB), locMap, vmap, fr) : null);
  const ag = (al_truthy(aVarP) ? xaBeX64OpGprId(aXloc) : -1n);
  const bg = (al_truthy(bVarP) ? xaBeX64OpGprId(bXloc) : -1n);
  const bImmOk = (al_eq(xaAirVOpTag(opB), sym("imm-i")) ? xaBeX64I32Fits(xaAirVOpArg1(opB)) : null);
  const t0cc = ((al_truthy(bImmOk) && (xaAirVOpArg1(opB) === 0n)) ? xaBeX64Test0Cc(cc) : null);
  if (((ag >= 0n) && (!(t0cc === null)))) {
    return cons(t0cc, xaBeX64Emit([28n, ag, ag], st));
  } else if (((ag >= 0n) && al_truthy(bImmOk))) {
    return cons(cc, xaBeX64Emit([10n, ag, xaAirVOpArg1(opB)], st));
  } else if (((ag >= 0n) && (bg >= 0n))) {
    return cons(cc, xaBeX64Emit([22n, ag, bg], st));
  } else if ((ag >= 0n)) {
    return cons(
      cc,
      (() => {
        const __th_1 = st;
        const __th_2 = xaBeX64LoadOpGpr(opB, 11n, locMap, vmap, fr, null, dataMap, __th_1);
        return xaBeX64Emit([22n, ag, 11n], __th_2);
      })()
    );
  } else if ((!(t0cc === null))) {
    return cons(
      t0cc,
      (() => {
        const __th_1 = st;
        const __th_2 = xaBeX64LoadOpGpr(opA, 11n, locMap, vmap, fr, null, dataMap, __th_1);
        return xaBeX64Emit([28n, 11n, 11n], __th_2);
      })()
    );
  } else if (al_truthy(bImmOk)) {
    return cons(
      cc,
      (() => {
        const __th_1 = st;
        const __th_2 = xaBeX64LoadOpGpr(opA, 11n, locMap, vmap, fr, null, dataMap, __th_1);
        return xaBeX64Emit([10n, 11n, xaAirVOpArg1(opB)], __th_2);
      })()
    );
  } else if ((bg >= 0n)) {
    return cons(
      cc,
      (() => {
        const __th_1 = st;
        const __th_2 = xaBeX64LoadOpGpr(opA, 11n, locMap, vmap, fr, null, dataMap, __th_1);
        return xaBeX64Emit([22n, 11n, bg], __th_2);
      })()
    );
  } else {
    const t0 = xaBeX64PickGprTemp(forbid);
    const tmp0 = xaBeX64FrTmp0(fr);
    return cons(
      cc,
      (() => {
        const __th_1 = st;
        const __th_2 = xaBeX64Emit([3n, 5n, tmp0, t0], __th_1);
        const __th_3 = xaBeX64LoadOpGpr(opA, t0, locMap, vmap, fr, null, dataMap, __th_2);
        const __th_4 = xaBeX64LoadOpGpr(opB, 11n, locMap, vmap, fr, null, dataMap, __th_3);
        const __th_5 = xaBeX64Emit([22n, t0, 11n], __th_4);
        return xaBeX64Emit([2n, t0, 5n, tmp0], __th_5);
      })()
    );
  }
}

/** Emit an integer comparison into RFLAGS discarding any `test r, r` condition-code remapping. */
export function xaBeX64EmitCmpFlags(forbid: unknown, opA: unknown, opB: unknown, locMap: unknown, vmap: unknown, fr: unknown, dataMap: unknown, st: unknown): unknown {
  return tail(xaBeX64EmitCmpFlagsCc(null, forbid, opA, opB, locMap, vmap, fr, dataMap, st));
}

/** Emit integer comparison -> 0/1 in d-xloc */
export function xaBeX64EmitCmpB1(cc: unknown, dXloc: unknown, opA: unknown, opB: unknown, locMap: unknown, vmap: unknown, fr: unknown, dataMap: unknown, st: unknown): unknown {
  const dg = xaBeX64OpGprId(dXloc);
  const cres = xaBeX64EmitCmpFlagsCc(cc, ((dg >= 0n) ? [dg] : null), opA, opB, locMap, vmap, fr, dataMap, st);
  const effCc = head(cres);
  const st1 = tail(cres);
  if ((dg >= 0n)) {
    const __th_1 = st1;
    const __th_2 = xaBeX64Emit([140n, effCc, dg], __th_1);
    return xaBeX64Emit([141n, dg], __th_2);
  } else {
    const __th_1 = st1;
    const __th_2 = xaBeX64Emit([140n, effCc, 11n], __th_1);
    const __th_3 = xaBeX64Emit([141n, 11n], __th_2);
    return xaBeX64StoreGpr(dXloc, 11n, __th_3);
  }
}

/** Emit shifts (l.shl=34/57, l.shr=35/58, l.sar=36/67) */
export function xaBeX64EmitShift(riOp: unknown, rclOp: unknown, skind: unknown, dty: unknown, dstXloc: unknown, opA: unknown, opB: unknown, locMap: unknown, vmap: unknown, fr: unknown, dataMap: unknown, st: unknown): unknown {
  const dg = xaBeX64OpGprId(dstXloc);
  const isShr = al_equal(skind, "shr");
  const isSar = al_equal(skind, "sar");
  if (al_eq(xaAirVOpTag(opB), sym("imm-i"))) {
    const cnt = al_mod(xaAirVOpArg1(opB), 64n);
    const rD = ((dg >= 0n) ? dg : 11n);
    const w64P = xaBeX64W64P(dty);
    const ag = (
      al_eq(xaAirVOpTag(opA), sym("var"))
        ? xaBeX64OpGprId(xaBeX64VregLoc(xaAirVOpArg1(opA), locMap, vmap, fr))
        : -1n
    );
    if ((al_truthy(w64P) && (cnt === 0n))) {
      const __th_1 = st;
      const __th_2 = xaBeX64LoadOpGpr(opA, rD, locMap, vmap, fr, null, dataMap, __th_1);
      return xaBeX64StoreGpr(dstXloc, rD, __th_2);
    } else if ((al_truthy(w64P) &&
      (riOp === 34n) &&
      (cnt === 1n) &&
      (ag >= 0n) &&
      (!(rD === ag)) &&
      (!((ag & 7n) === 4n)))) {
      const __th_1 = st;
      const __th_2 = xaBeX64Emit([148n, rD, ag, ag, 0n, 0n], __th_1);
      return xaBeX64StoreGpr(dstXloc, rD, __th_2);
    } else {
      const s0 = xaBeX64LoadOpGpr(opA, rD, locMap, vmap, fr, null, dataMap, st);
      const s1 = (al_truthy(isShr) ? xaBeX64WrapRegWidth(rD, dty, null, s0) : (al_truthy(isSar) ? xaBeX64WrapRegWidth(rD, dty, true, s0) : s0));
      const __th_1 = s1;
      const __th_2 = xaBeX64Emit([riOp, rD, cnt], __th_1);
      const __th_3 = xaBeX64WrapRegWidth(rD, dty, true, __th_2);
      return xaBeX64StoreGpr(dstXloc, rD, __th_3);
    }
  } else {
    const aVarP = al_eq(xaAirVOpTag(opA), sym("var"));
    const aXloc = (al_truthy(aVarP) ? xaBeX64VregLoc(xaAirVOpArg1(opA), locMap, vmap, fr) : null);
    const bXloc = xaBeX64VregLoc(xaAirVOpArg1(opB), locMap, vmap, fr);
    const ag = (al_truthy(aVarP) ? xaBeX64OpGprId(aXloc) : -1n);
    const bg = xaBeX64OpGprId(bXloc);
    if (((dg >= 0n) && (!(dg === 1n)))) {
      const st1 = (((ag === 1n) && (bg === dg)) ? (() => {
        const __th_1 = st;
        const __th_2 = xaBeX64Emit([1n, 11n, dg], __th_1);
        const __th_3 = xaBeX64Emit([1n, dg, 1n], __th_2);
        return xaBeX64Emit([1n, 1n, 11n], __th_3);
      })() : ((ag === 1n) ? (() => {
        const __th_1 = st;
        const __th_2 = xaBeX64LoadOpGpr(opA, dg, locMap, vmap, fr, null, dataMap, __th_1);
        return xaBeX64LoadGpr(bXloc, 1n, __th_2);
      })() : (() => {
        const __th_1 = st;
        const __th_2 = xaBeX64LoadGpr(bXloc, 1n, __th_1);
        return xaBeX64LoadOpGpr(opA, dg, locMap, vmap, fr, null, dataMap, __th_2);
      })()));
      const st1b = (al_truthy(isShr) ? xaBeX64WrapRegWidth(dg, dty, null, st1) : (al_truthy(isSar) ? xaBeX64WrapRegWidth(dg, dty, true, st1) : st1));
      const __th_1 = st1b;
      const __th_2 = xaBeX64Emit([rclOp, dg], __th_1);
      return xaBeX64WrapRegWidth(dg, dty, true, __th_2);
    } else {
      const st1 = (
        (ag === 1n)
          ? (() => {
            const __th_1 = st;
            const __th_2 = xaBeX64LoadOpGpr(opA, 11n, locMap, vmap, fr, null, dataMap, __th_1);
            return xaBeX64LoadGpr(bXloc, 1n, __th_2);
          })()
          : (() => {
            const __th_1 = st;
            const __th_2 = xaBeX64LoadGpr(bXloc, 1n, __th_1);
            return xaBeX64LoadOpGpr(opA, 11n, locMap, vmap, fr, null, dataMap, __th_2);
          })()
      );
      const st1b = (al_truthy(isShr) ? xaBeX64WrapRegWidth(11n, dty, null, st1) : (al_truthy(isSar) ? xaBeX64WrapRegWidth(11n, dty, true, st1) : st1));
      const st2 = (() => {
        const __th_1 = st1b;
        const __th_2 = xaBeX64Emit([rclOp, 11n], __th_1);
        return xaBeX64WrapRegWidth(11n, dty, true, __th_2);
      })();
      return xaBeX64StoreGpr(dstXloc, 11n, st2);
    }
  }
}

/**
 * Emit signed/unsigned div/rem (opstr: l.sdiv/l.udiv/l.srem/l.urem)
 * Narrow and sign- or zero-extend a GPR to match sub-64-bit AIR integer widths (i8, i16, i32).
 */
export function xaBeX64WrapRegWidth(reg: unknown, wty: unknown, signedP: unknown, st: unknown): unknown {
  if (al_equal(wty, "i8")) {
    if (al_truthy(signedP)) {
      return xaBeX64Emit([145n, 8n, reg, reg], st);
    } else {
      return xaBeX64Emit([31n, reg, 255n], st);
    }
  } else if (al_equal(wty, "i16")) {
    if (al_truthy(signedP)) {
      return xaBeX64Emit([145n, 16n, reg, reg], st);
    } else {
      return xaBeX64Emit([31n, reg, 65535n], st);
    }
  } else if (al_equal(wty, "i32")) {
    if (al_truthy(signedP)) {
      return xaBeX64Emit([145n, 32n, reg, reg], st);
    } else {
      return xaBeX64Emit([56n, reg, reg], st);
    }
  } else {
    return st;
  }
}

/**
 * Lower signed/unsigned division and remainder with explicit zero-divisor trap (rt_div_zero)
 * and signed INT64_MIN / -1 overflow guard so x86-64 idiv never raises #DE.
 * Signed/unsigned div/rem (`l.sdiv`/`l.udiv`/`l.srem`/`l.urem`) with div-by-zero trap (skipped when `(attr nz t)`),
 * 32-bit `div r32` fast path when `(attr u32 t)` proves operands in `[0, 2^32-1]`, and INT64_MIN/-1 guard
 * (skipped when numerator is a known non-INT64_MIN immediate).
 */
export function xaBeX64EmitDivrem(opstr: unknown, d0Ty: unknown, dstXloc: unknown, opA: unknown, opB: unknown, attrs: unknown, locMap: unknown, vmap: unknown, fr: unknown, dataMap: unknown, st: unknown): unknown {
  const signedP = (al_equal(opstr, "l.sdiv") || al_equal(opstr, "l.srem"));
  const remP = (al_equal(opstr, "l.srem") || al_equal(opstr, "l.urem"));
  const nzP = xaBeX64AttrFlagP(attrs, "nz");
  const wty = al_str(d0Ty);
  const u32P = (
    (!al_truthy(signedP))
      ? ((!al_truthy(remP)) ? (al_equal(wty, "i64") ? xaBeX64AttrFlagP(attrs, "u32") : null) : null)
      : null
  );
  const st0 = (() => {
    const __th_1 = st;
    const __th_2 = xaBeX64LoadOpGpr(opB, 11n, locMap, vmap, fr, null, dataMap, __th_1);
    const __th_3 = xaBeX64LoadOpGpr(opA, 0n, locMap, vmap, fr, null, dataMap, __th_2);
    const __th_4 = xaBeX64WrapRegWidth(11n, wty, signedP, __th_3);
    return xaBeX64WrapRegWidth(0n, wty, signedP, __th_4);
  })();
  const st1 = (
    al_truthy(nzP)
      ? st0
      : (() => {
        const lzR = xaBeX64NewLbl(".Ldivz_", st0);
        const ldivz = head(lzR);
        const __th_1 = tail(lzR);
        const __th_2 = xaBeX64Emit([28n, 11n, 11n], __th_1);
        const __th_3 = xaBeX64Emit([5n, "e", ldivz], __th_2);
        const __th_4 = xaBeX64EmitCold([0n, ldivz], __th_3);
        return xaBeX64EmitTrapCallCold("rt_div_zero", fr, __th_4);
      })()
  );
  if (al_truthy(signedP)) {
    return xaBeX64EmitDivremSigned(remP, wty, dstXloc, opA, st1);
  } else {
    const resR = (al_truthy(remP) ? 2n : 0n);
    const st2 = (() => {
      const __th_1 = st1;
      const __th_2 = xaBeX64Emit([163n, 2n, 2n], __th_1);
      const __th_3 = xaBeX64Emit([(al_truthy(u32P) ? 238n : 65n), 11n], __th_2);
      return xaBeX64WrapRegWidth(resR, wty, true, __th_3);
    })();
    return xaBeX64StoreGpr(dstXloc, resR, st2);
  }
}

/** Compute byte address (base + off) into `addr-reg` */
export function xaBeX64EmitAddrAdd(addrReg: unknown, opBase: unknown, opOff: unknown, locMap: unknown, vmap: unknown, fr: unknown, dataMap: unknown, st: unknown): unknown {
  const bVarP = al_eq(xaAirVOpTag(opBase), sym("var"));
  const bXloc = (al_truthy(bVarP) ? xaBeX64VregLoc(xaAirVOpArg1(opBase), locMap, vmap, fr) : null);
  const bg = (al_truthy(bVarP) ? xaBeX64OpGprId(bXloc) : -1n);
  const offImmP = (al_eq(xaAirVOpTag(opOff), sym("imm-i")) ? xaBeX64I32Fits(xaAirVOpArg1(opOff)) : null);
  if (((bg >= 0n) && al_truthy(offImmP))) {
    const imm = xaAirVOpArg1(opOff);
    if ((imm === 0n)) {
      if ((addrReg === bg)) {
        return st;
      } else {
        return xaBeX64Emit([1n, addrReg, bg], st);
      }
    } else {
      return xaBeX64Emit([14n, addrReg, bg, imm], st);
    }
  } else if (al_truthy(offImmP)) {
    const imm = xaAirVOpArg1(opOff);
    if ((imm === 0n)) {
      return xaBeX64LoadOpGpr(opBase, addrReg, locMap, vmap, fr, null, dataMap, st);
    } else {
      const __th_1 = st;
      const __th_2 = xaBeX64LoadOpGpr(opBase, addrReg, locMap, vmap, fr, null, dataMap, __th_1);
      return xaBeX64Emit([11n, addrReg, imm], __th_2);
    }
  } else {
    const oVarP = al_eq(xaAirVOpTag(opOff), sym("var"));
    const oXloc = (al_truthy(oVarP) ? xaBeX64VregLoc(xaAirVOpArg1(opOff), locMap, vmap, fr) : null);
    const og = (al_truthy(oVarP) ? xaBeX64OpGprId(oXloc) : -1n);
    if (((bg >= 0n) && (og >= 0n) && ((!((og & 7n) === 4n)) || (!((bg & 7n) === 4n))))) {
      const swapBo = al_bool(((og & 7n) === 4n));
      const lb = (al_truthy(swapBo) ? og : bg);
      const li = (al_truthy(swapBo) ? bg : og);
      return xaBeX64Emit([148n, addrReg, lb, li, 0n, 0n], st);
    } else if ((al_truthy(oVarP) && (og >= 0n) && (!(og === addrReg)))) {
      const __th_1 = st;
      const __th_2 = xaBeX64LoadOpGpr(opBase, addrReg, locMap, vmap, fr, null, dataMap, __th_1);
      return xaBeX64Emit([23n, addrReg, og], __th_2);
    } else if ((al_truthy(bVarP) && (bg >= 0n) && (!(bg === addrReg)))) {
      const __th_1 = st;
      const __th_2 = xaBeX64LoadOpGpr(opOff, addrReg, locMap, vmap, fr, null, dataMap, __th_1);
      return xaBeX64Emit([23n, addrReg, bg], __th_2);
    } else {
      const t0 = xaBeX64PickGprTemp(((bg >= 0n) ? [addrReg, bg] : [addrReg]));
      const tmp2 = xaBeX64FrTmp2(fr);
      const __th_1 = st;
      const __th_2 = xaBeX64Emit([3n, 5n, tmp2, t0], __th_1);
      const __th_3 = xaBeX64LoadOpGpr(opOff, t0, locMap, vmap, fr, null, dataMap, __th_2);
      const __th_4 = xaBeX64LoadOpGpr(opBase, addrReg, locMap, vmap, fr, null, dataMap, __th_3);
      const __th_5 = xaBeX64Emit([23n, addrReg, t0], __th_4);
      return xaBeX64Emit([2n, t0, 5n, tmp2], __th_5);
    }
  }
}

/** Load width `ty` from `[base_reg + disp]` into `dst-xloc` (using `r11` or `t0` if needed) */
export function xaBeX64LoadFromMem(dstXloc: unknown, ty: unknown, baseReg: unknown, disp: unknown, fr: unknown, st: unknown): unknown {
  if (al_equal(ty, "f64")) {
    const dx = xaBeX64OpXmmId(dstXloc);
    if ((dx >= 0n)) {
      return xaBeX64Emit([95n, dx, baseReg, disp], st);
    } else {
      const __th_1 = st;
      const __th_2 = xaBeX64Emit([2n, 11n, baseReg, disp], __th_1);
      return xaBeX64StoreGpr(dstXloc, 11n, __th_2);
    }
  } else if (al_equal(ty, "f32")) {
    const dx = xaBeX64OpXmmId(dstXloc);
    if ((dx >= 0n)) {
      return xaBeX64Emit([114n, dx, baseReg, disp], st);
    } else {
      const __th_1 = st;
      const __th_2 = xaBeX64Emit([135n, 11n, baseReg, disp], __th_1);
      return xaBeX64StoreGpr(dstXloc, 11n, __th_2);
    }
  } else if (al_equal(ty, "b1")) {
    const dg = xaBeX64OpGprId(dstXloc);
    if ((dg >= 0n)) {
      const __th_1 = st;
      const __th_2 = xaBeX64Emit([38n, dg, baseReg, disp], __th_1);
      const __th_3 = xaBeX64Emit([28n, dg, dg], __th_2);
      const __th_4 = xaBeX64Emit([140n, "ne", dg], __th_3);
      return xaBeX64Emit([141n, dg], __th_4);
    } else {
      const t0 = xaBeX64PickGprTemp(null);
      const tmp1 = xaBeX64FrTmp1(fr);
      const __th_1 = st;
      const __th_2 = xaBeX64Emit([3n, 5n, tmp1, t0], __th_1);
      const __th_3 = xaBeX64Emit([38n, t0, baseReg, disp], __th_2);
      const __th_4 = xaBeX64Emit([28n, t0, t0], __th_3);
      const __th_5 = xaBeX64Emit([140n, "ne", t0], __th_4);
      const __th_6 = xaBeX64Emit([141n, t0], __th_5);
      const __th_7 = xaBeX64StoreGpr(dstXloc, t0, __th_6);
      return xaBeX64Emit([2n, t0, 5n, tmp1], __th_7);
    }
  } else if (al_equal(ty, "i8")) {
    const dg = xaBeX64OpGprId(dstXloc);
    if ((dg >= 0n)) {
      const __th_1 = st;
      const __th_2 = xaBeX64Emit([38n, dg, baseReg, disp], __th_1);
      return xaBeX64WrapRegWidth(dg, "i8", true, __th_2);
    } else {
      const __th_1 = st;
      const __th_2 = xaBeX64Emit([38n, 11n, baseReg, disp], __th_1);
      const __th_3 = xaBeX64WrapRegWidth(11n, "i8", true, __th_2);
      return xaBeX64StoreGpr(dstXloc, 11n, __th_3);
    }
  } else if (al_equal(ty, "i16")) {
    const dg = xaBeX64OpGprId(dstXloc);
    if ((dg >= 0n)) {
      return xaBeX64Emit([143n, dg, baseReg, disp], st);
    } else {
      const __th_1 = st;
      const __th_2 = xaBeX64Emit([143n, 11n, baseReg, disp], __th_1);
      return xaBeX64StoreGpr(dstXloc, 11n, __th_2);
    }
  } else if (al_equal(ty, "i32")) {
    const dg = xaBeX64OpGprId(dstXloc);
    if ((dg >= 0n)) {
      const __th_1 = st;
      const __th_2 = xaBeX64Emit([135n, dg, baseReg, disp], __th_1);
      return xaBeX64WrapRegWidth(dg, "i32", true, __th_2);
    } else {
      const __th_1 = st;
      const __th_2 = xaBeX64Emit([135n, 11n, baseReg, disp], __th_1);
      const __th_3 = xaBeX64WrapRegWidth(11n, "i32", true, __th_2);
      return xaBeX64StoreGpr(dstXloc, 11n, __th_3);
    }
  } else {
    const dg = xaBeX64OpGprId(dstXloc);
    if ((dg >= 0n)) {
      return xaBeX64Emit([2n, dg, baseReg, disp], st);
    } else {
      const __th_1 = st;
      const __th_2 = xaBeX64Emit([2n, 11n, baseReg, disp], __th_1);
      return xaBeX64StoreGpr(dstXloc, 11n, __th_2);
    }
  }
}

/** Clean 16-bit load via movsx (Op 143) or movzx (Op 245, when `zext-p`) r64, word ptr [base+disp]. */
export function xaBeX64LoadI16Safe(dstXloc: unknown, baseReg: unknown, disp: unknown, zextP: unknown, fr: unknown, st: unknown): unknown {
  const dg = xaBeX64OpGprId(dstXloc);
  const opc = (al_truthy(zextP) ? 245n : 143n);
  if ((dg >= 0n)) {
    return xaBeX64Emit([opc, dg, baseReg, disp], st);
  } else if ((!(baseReg === 11n))) {
    const __th_1 = st;
    const __th_2 = xaBeX64Emit([opc, 11n, baseReg, disp], __th_1);
    return xaBeX64StoreGpr(dstXloc, 11n, __th_2);
  } else {
    const t0 = xaBeX64PickGprTemp([baseReg]);
    const tmp1 = xaBeX64FrTmp1(fr);
    const __th_1 = st;
    const __th_2 = xaBeX64Emit([3n, 5n, tmp1, t0], __th_1);
    const __th_3 = xaBeX64Emit([opc, t0, baseReg, disp], __th_2);
    const __th_4 = xaBeX64StoreGpr(dstXloc, t0, __th_3);
    return xaBeX64Emit([2n, t0, 5n, tmp1], __th_4);
  }
}

/** Single-copy atomic 16-bit load via 8B-aligned qword read (for l.load.acq / l.load.sc) */
export function xaBeX64LoadI16Atomic(dstXloc: unknown, opBase: unknown, opOff: unknown, zextP: unknown, locMap: unknown, vmap: unknown, fr: unknown, dataMap: unknown, st: unknown): unknown {
  const dg = xaBeX64OpGprId(dstXloc);
  const needSaveRcx = al_bool((!(dg === 1n)));
  const t0 = (((dg >= 0n) && (!(dg === 1n))) ? dg : xaBeX64PickGprTemp([1n]));
  const needSaveT0 = al_bool((!(dg === t0)));
  const tmp1 = xaBeX64FrTmp1(fr);
  const tmp3 = xaBeX64FrTmp3(fr);
  const s0 = (al_truthy(needSaveRcx) ? xaBeX64Emit([3n, 5n, tmp1, 1n], st) : st);
  const s1 = (al_truthy(needSaveT0) ? xaBeX64Emit([3n, 5n, tmp3, t0], s0) : s0);
  const s2a = (() => {
    const __th_1 = s1;
    const __th_2 = xaBeX64EmitAddrAdd(11n, opBase, opOff, locMap, vmap, fr, dataMap, __th_1);
    const __th_3 = xaBeX64Emit([1n, 1n, 11n], __th_2);
    const __th_4 = xaBeX64Emit([31n, 1n, 7n], __th_3);
    const __th_5 = xaBeX64Emit([34n, 1n, 3n], __th_4);
    const __th_6 = xaBeX64Emit([31n, 11n, -8n], __th_5);
    const __th_7 = xaBeX64Emit([2n, t0, 11n, 0n], __th_6);
    const __th_8 = xaBeX64Emit([58n, t0], __th_7);
    return xaBeX64Emit([31n, t0, 65535n], __th_8);
  })();
  const s2 = (al_truthy(zextP) ? s2a : xaBeX64WrapRegWidth(t0, "i16", true, s2a));
  const s3 = (al_truthy(needSaveRcx) ? xaBeX64Emit([2n, 1n, 5n, tmp1], s2) : s2);
  const s4 = xaBeX64StoreGpr(dstXloc, t0, s3);
  if (al_truthy(needSaveT0)) {
    return xaBeX64Emit([2n, t0, 5n, tmp3], s4);
  } else {
    return s4;
  }
}

/**
 * Lower l.load / l.load.imm / l.load.vol / l.load.acq / l.load.sc, dispatching base+disp32
 * direct loads, computed addresses, and single-copy atomic 16-bit loads.
 */
export function xaBeX64EmitLoadEx(dstXloc: unknown, args: unknown, dty: unknown, atomP: unknown, zextP: unknown, locMap: unknown, vmap: unknown, fr: unknown, dataMap: unknown, st: unknown): unknown {
  const hasTy = (pairp(args) && al_eq(xaAirVOpTag(head(args)), sym("imm-type")));
  const mty = al_str((al_truthy(hasTy) ? xaAirVOpArg1(head(args)) : dty));
  const rem = (al_truthy(hasTy) ? tail(args) : args);
  const opBase = nth(0n, rem);
  const opOff = nth(1n, rem);
  const bVarP = al_eq(xaAirVOpTag(opBase), sym("var"));
  const bXloc = (al_truthy(bVarP) ? xaBeX64VregLoc(xaAirVOpArg1(opBase), locMap, vmap, fr) : null);
  const bg = (al_truthy(bVarP) ? xaBeX64OpGprId(bXloc) : -1n);
  const offImmP = (al_eq(xaAirVOpTag(opOff), sym("imm-i")) ? xaBeX64I32Fits(xaAirVOpArg1(opOff)) : null);
  const oVarP = al_eq(xaAirVOpTag(opOff), sym("var"));
  const og = (al_truthy(oVarP) ? xaBeX64OpGprId(xaBeX64VregLoc(xaAirVOpArg1(opOff), locMap, vmap, fr)) : -1n);
  const dg = xaBeX64OpGprId(dstXloc);
  if ((al_truthy(atomP) && al_equal(mty, "i16"))) {
    return xaBeX64LoadI16Atomic(dstXloc, opBase, opOff, zextP, locMap, vmap, fr, dataMap, st);
  } else if (((bg >= 0n) && al_truthy(offImmP))) {
    const disp = xaAirVOpArg1(opOff);
    if ((al_truthy(zextP) && al_equal(mty, "i8"))) {
      const rd = ((dg >= 0n) ? dg : 11n);
      const __th_1 = st;
      const __th_2 = xaBeX64Emit([38n, rd, bg, disp], __th_1);
      return xaBeX64StoreGpr(dstXloc, rd, __th_2);
    } else if ((al_truthy(zextP) && al_equal(mty, "i32"))) {
      const rd = ((dg >= 0n) ? dg : 11n);
      const __th_1 = st;
      const __th_2 = xaBeX64Emit([135n, rd, bg, disp], __th_1);
      return xaBeX64StoreGpr(dstXloc, rd, __th_2);
    } else if (al_equal(mty, "i16")) {
      return xaBeX64LoadI16Safe(dstXloc, bg, disp, zextP, fr, st);
    } else {
      return xaBeX64LoadFromMem(dstXloc, mty, bg, disp, fr, st);
    }
  } else if (((al_equal(mty, "i8") || al_equal(mty, "b1")) &&
    (al_truthy(xaBeX64SibRegsOkP(bg, og)) || al_truthy(xaBeX64SibRegsOkP(og, bg))))) {
    const swapBo = al_bool((!(al_truthy(xaBeX64SibRegsOkP(bg, og)))));
    const sb = (al_truthy(swapBo) ? og : bg);
    const si = (al_truthy(swapBo) ? bg : og);
    const rd = ((dg >= 0n) ? dg : 11n);
    if (al_equal(mty, "b1")) {
      const __th_1 = st;
      const __th_2 = xaBeX64Emit([40n, rd, sb, si], __th_1);
      const __th_3 = xaBeX64Emit([28n, rd, rd], __th_2);
      const __th_4 = xaBeX64Emit([140n, "ne", rd], __th_3);
      const __th_5 = xaBeX64Emit([141n, rd], __th_4);
      return xaBeX64StoreGpr(dstXloc, rd, __th_5);
    } else if (al_truthy(zextP)) {
      const __th_1 = st;
      const __th_2 = xaBeX64Emit([40n, rd, sb, si], __th_1);
      return xaBeX64StoreGpr(dstXloc, rd, __th_2);
    } else {
      const __th_1 = st;
      const __th_2 = xaBeX64Emit([40n, rd, sb, si], __th_1);
      const __th_3 = xaBeX64WrapRegWidth(rd, "i8", true, __th_2);
      return xaBeX64StoreGpr(dstXloc, rd, __th_3);
    }
  } else if (((al_truthy(xaBeX64W64P(mty)) ||
      (al_truthy(zextP) && (al_equal(mty, "i16") || al_equal(mty, "i32")))) &&
    (al_truthy(xaBeX64SibRegsOkP(bg, og)) || al_truthy(xaBeX64SibRegsOkP(og, bg))))) {
    const swapBo = al_bool((!(al_truthy(xaBeX64SibRegsOkP(bg, og)))));
    const rd = ((dg >= 0n) ? dg : 11n);
    const opc = (al_equal(mty, "i16") ? 246n : (al_equal(mty, "i32") ? 247n : 187n));
    const __th_1 = st;
    const __th_2 = xaBeX64Emit([opc, rd, (al_truthy(swapBo) ? og : bg), (al_truthy(swapBo) ? bg : og)], __th_1);
    return xaBeX64StoreGpr(dstXloc, rd, __th_2);
  } else {
    const useT0 = (
      al_bool((dg < 0n)) &&
      (al_bool((!(al_equal(mty, "f64")))) && al_bool((!(al_equal(mty, "f32")))))
    );
    const areg = (al_truthy(useT0) ? xaBeX64PickGprTemp(null) : 11n);
    const tmp0 = xaBeX64FrTmp0(fr);
    const disp = (al_truthy(offImmP) ? xaAirVOpArg1(opOff) : 0n);
    const st0 = (al_truthy(useT0) ? xaBeX64Emit([3n, 5n, tmp0, areg], st) : st);
    const st1 = (
      al_truthy(offImmP)
        ? xaBeX64LoadOpGpr(opBase, areg, locMap, vmap, fr, null, dataMap, st0)
        : xaBeX64EmitAddrAdd(areg, opBase, opOff, locMap, vmap, fr, dataMap, st0)
    );
    const st2 = ((al_truthy(zextP) && al_equal(mty, "i8")) ? (() => {
      const rd = ((dg >= 0n) ? dg : 11n);
      const __th_1 = st1;
      const __th_2 = xaBeX64Emit([38n, rd, areg, disp], __th_1);
      return xaBeX64StoreGpr(dstXloc, rd, __th_2);
    })() : ((al_truthy(zextP) && al_equal(mty, "i32")) ? (() => {
      const rd = ((dg >= 0n) ? dg : 11n);
      const __th_1 = st1;
      const __th_2 = xaBeX64Emit([135n, rd, areg, disp], __th_1);
      return xaBeX64StoreGpr(dstXloc, rd, __th_2);
    })() : (al_equal(mty, "i16") ? xaBeX64LoadI16Safe(dstXloc, areg, disp, zextP, fr, st1) : xaBeX64LoadFromMem(dstXloc, mty, areg, disp, fr, st1))));
    if (al_truthy(useT0)) {
      return xaBeX64Emit([2n, areg, 5n, tmp0], st2);
    } else {
      return st2;
    }
  }
}

/** Lower `l.load*` without forced zero-extension via `xa-be-x64-emit-load-ex`. */
export function xaBeX64EmitLoad(dstXloc: unknown, args: unknown, dty: unknown, atomP: unknown, locMap: unknown, vmap: unknown, fr: unknown, dataMap: unknown, st: unknown): unknown {
  return xaBeX64EmitLoadEx(dstXloc, args, dty, atomP, null, locMap, vmap, fr, dataMap, st);
}

/** Emit a sequentially-consistent memory barrier via locked `xchg [rbp+tmp2], r11`. */
export function xaBeX64EmitScFence(fr: unknown, st: unknown): unknown {
  const __th_1 = st;
  const __th_2 = xaBeX64Emit([4n, 11n, 0n], __th_1);
  return xaBeX64Emit([73n, 5n, xaBeX64FrTmp2(fr), 11n], __th_2);
}

/**
 * Lower `l.fence`: emit hardware I/O fences via opcode 186 (0=lfence, 1=sfence, 2=mfence) for io-acq/io-rel/io-seq,
 * preserving legacy `(ord ...)` lowering otherwise. On x86-64 sfence orders stores only (not a full release fence).
 */
export function xaBeX64EmitFence(ins: unknown, args: unknown, fr: unknown, st: unknown): unknown {
  const ioOrd = xaAirVIoFenceOrd(args, xaAirInstAttrs(ins));
  if (al_equal(ioOrd, "io-acq")) {
    return xaBeX64Emit([186n, 0n], st);
  } else if (al_equal(ioOrd, "io-rel")) {
    return xaBeX64Emit([186n, 1n], st);
  } else if (al_equal(ioOrd, "io-seq")) {
    return xaBeX64Emit([186n, 2n], st);
  } else {
    const ord = (() => {
      const h = xaAirVGetAttr(xaAirInstAttrs(ins), "ord");
      if ((h === null)) {
        return "sc";
      } else {
        return al_str(tail(h));
      }
    })();
    if ((al_equal(ord, "sc") || al_equal(ord, "acqrel"))) {
      const __th_1 = st;
      const __th_2 = xaBeX64Emit([4n, 11n, 0n], __th_1);
      return xaBeX64Emit([73n, 5n, xaBeX64FrTmp2(fr), 11n], __th_2);
    } else {
      return st;
    }
  }
}

/**
 * Emit a typed store (f64/f32/b1/i8/i16/i32/i64/val) to [base+disp], using xchg or a
 * trailing SC fence when sequential consistency is required.
 */
export function xaBeX64StoreToMem(ty: unknown, baseReg: unknown, disp: unknown, opVal: unknown, scP: unknown, locMap: unknown, vmap: unknown, fr: unknown, dataMap: unknown, st: unknown): unknown {
  const vVarP = al_eq(xaAirVOpTag(opVal), sym("var"));
  const vXloc = (al_truthy(vVarP) ? xaBeX64VregLoc(xaAirVOpArg1(opVal), locMap, vmap, fr) : null);
  const vg = (al_truthy(vVarP) ? xaBeX64OpGprId(vXloc) : -1n);
  const vx = (al_truthy(vVarP) ? xaBeX64OpXmmId(vXloc) : -1n);
  const st1 = (al_equal(ty, "f64") ? (
    (vx >= 0n)
      ? xaBeX64Emit([96n, baseReg, disp, vx], st)
      : (() => {
        const t0 = xaBeX64PickXmmTemp(null);
        const tmp1 = xaBeX64FrTmp1(fr);
        const __th_1 = st;
        const __th_2 = xaBeX64EmitXmmTmpSave(fr, 5n, tmp1, t0, __th_1);
        const __th_3 = xaBeX64LoadOpXmm(opVal, t0, locMap, vmap, fr, dataMap, __th_2);
        const __th_4 = xaBeX64Emit([96n, baseReg, disp, t0], __th_3);
        return xaBeX64EmitXmmTmpRest(fr, t0, 5n, tmp1, __th_4);
      })()
  ) : (al_equal(ty, "f32") ? (() => {
    const needCvt = (al_bool((!al_truthy(vVarP))) && al_bool((!(al_eq(xaAirVOpTag(opVal), sym("imm-i"))))));
    if (((vx >= 0n) && (!al_truthy(needCvt)))) {
      return xaBeX64Emit([115n, baseReg, disp, vx], st);
    } else {
      const t0 = xaBeX64PickXmmTemp(null);
      const tmp1 = xaBeX64FrTmp1(fr);
      const s0 = xaBeX64EmitXmmTmpSave(fr, 5n, tmp1, t0, st);
      const s1 = xaBeX64LoadOpXmm(opVal, t0, locMap, vmap, fr, dataMap, s0);
      const s2 = (al_truthy(needCvt) ? xaBeX64Emit([117n, t0, t0], s1) : s1);
      const __th_1 = s2;
      const __th_2 = xaBeX64Emit([115n, baseReg, disp, t0], __th_1);
      return xaBeX64EmitXmmTmpRest(fr, t0, 5n, tmp1, __th_2);
    }
  })() : (al_equal(ty, "b1") ? (
    (!(baseReg === 11n))
      ? (() => {
        const __th_1 = st;
        const __th_2 = xaBeX64LoadOpGpr(opVal, 11n, locMap, vmap, fr, null, dataMap, __th_1);
        const __th_3 = xaBeX64Emit([28n, 11n, 11n], __th_2);
        const __th_4 = xaBeX64Emit([140n, "ne", 11n], __th_3);
        const __th_5 = xaBeX64Emit([141n, 11n], __th_4);
        return xaBeX64Emit([39n, baseReg, disp, 11n], __th_5);
      })()
      : (() => {
        const t0 = xaBeX64PickGprTemp([baseReg]);
        const tmp1 = xaBeX64FrTmp1(fr);
        const __th_1 = st;
        const __th_2 = xaBeX64Emit([3n, 5n, tmp1, t0], __th_1);
        const __th_3 = xaBeX64LoadOpGpr(opVal, t0, locMap, vmap, fr, null, dataMap, __th_2);
        const __th_4 = xaBeX64Emit([28n, t0, t0], __th_3);
        const __th_5 = xaBeX64Emit([140n, "ne", t0], __th_4);
        const __th_6 = xaBeX64Emit([141n, t0], __th_5);
        const __th_7 = xaBeX64Emit([39n, baseReg, disp, t0], __th_6);
        return xaBeX64Emit([2n, t0, 5n, tmp1], __th_7);
      })()
  ) : (al_equal(ty, "i8") ? ((vg >= 0n) ? xaBeX64Emit([39n, baseReg, disp, vg], st) : ((!(baseReg === 11n)) ? (() => {
    const __th_1 = st;
    const __th_2 = xaBeX64LoadOpGpr(opVal, 11n, locMap, vmap, fr, null, dataMap, __th_1);
    return xaBeX64Emit([39n, baseReg, disp, 11n], __th_2);
  })() : (() => {
    const t0 = xaBeX64PickGprTemp([baseReg]);
    const tmp1 = xaBeX64FrTmp1(fr);
    const __th_1 = st;
    const __th_2 = xaBeX64Emit([3n, 5n, tmp1, t0], __th_1);
    const __th_3 = xaBeX64LoadOpGpr(opVal, t0, locMap, vmap, fr, null, dataMap, __th_2);
    const __th_4 = xaBeX64Emit([39n, baseReg, disp, t0], __th_3);
    return xaBeX64Emit([2n, t0, 5n, tmp1], __th_4);
  })())) : (al_equal(ty, "i16") ? ((vg >= 0n) ? xaBeX64Emit([144n, baseReg, disp, vg], st) : ((!(baseReg === 11n)) ? (() => {
    const __th_1 = st;
    const __th_2 = xaBeX64LoadOpGpr(opVal, 11n, locMap, vmap, fr, null, dataMap, __th_1);
    return xaBeX64Emit([144n, baseReg, disp, 11n], __th_2);
  })() : (() => {
    const t0 = xaBeX64PickGprTemp([baseReg]);
    const tmp1 = xaBeX64FrTmp1(fr);
    const __th_1 = st;
    const __th_2 = xaBeX64Emit([3n, 5n, tmp1, t0], __th_1);
    const __th_3 = xaBeX64LoadOpGpr(opVal, t0, locMap, vmap, fr, null, dataMap, __th_2);
    const __th_4 = xaBeX64Emit([144n, baseReg, disp, t0], __th_3);
    return xaBeX64Emit([2n, t0, 5n, tmp1], __th_4);
  })())) : (al_equal(ty, "i32") ? ((vg >= 0n) ? xaBeX64Emit([136n, baseReg, disp, vg], st) : ((!(baseReg === 11n)) ? (() => {
    const __th_1 = st;
    const __th_2 = xaBeX64LoadOpGpr(opVal, 11n, locMap, vmap, fr, null, dataMap, __th_1);
    return xaBeX64Emit([136n, baseReg, disp, 11n], __th_2);
  })() : (() => {
    const t0 = xaBeX64PickGprTemp([baseReg]);
    const tmp1 = xaBeX64FrTmp1(fr);
    const __th_1 = st;
    const __th_2 = xaBeX64Emit([3n, 5n, tmp1, t0], __th_1);
    const __th_3 = xaBeX64LoadOpGpr(opVal, t0, locMap, vmap, fr, null, dataMap, __th_2);
    const __th_4 = xaBeX64Emit([136n, baseReg, disp, t0], __th_3);
    return xaBeX64Emit([2n, t0, 5n, tmp1], __th_4);
  })())) : (al_truthy(scP) ? (
    (!(baseReg === 11n))
      ? (() => {
        const __th_1 = st;
        const __th_2 = xaBeX64LoadOpGpr(opVal, 11n, locMap, vmap, fr, null, dataMap, __th_1);
        return xaBeX64Emit([73n, baseReg, disp, 11n], __th_2);
      })()
      : (() => {
        const t0 = xaBeX64PickGprTemp([baseReg]);
        const tmp1 = xaBeX64FrTmp1(fr);
        const __th_1 = st;
        const __th_2 = xaBeX64Emit([3n, 5n, tmp1, t0], __th_1);
        const __th_3 = xaBeX64LoadOpGpr(opVal, t0, locMap, vmap, fr, null, dataMap, __th_2);
        const __th_4 = xaBeX64Emit([73n, baseReg, disp, t0], __th_3);
        return xaBeX64Emit([2n, t0, 5n, tmp1], __th_4);
      })()
  ) : (
    (vg >= 0n)
      ? xaBeX64Emit([3n, baseReg, disp, vg], st)
      : (() => {
        const imm32 = xaBeX64ConstI32IfOk(opVal, null, dataMap);
        if ((!(imm32 === null))) {
          return xaBeX64Emit([142n, baseReg, disp, imm32], st);
        } else if ((!(baseReg === 11n))) {
          const __th_1 = st;
          const __th_2 = xaBeX64LoadOpGpr(opVal, 11n, locMap, vmap, fr, null, dataMap, __th_1);
          return xaBeX64Emit([3n, baseReg, disp, 11n], __th_2);
        } else {
          const t0 = xaBeX64PickGprTemp([baseReg]);
          const tmp1 = xaBeX64FrTmp1(fr);
          const __th_1 = st;
          const __th_2 = xaBeX64Emit([3n, 5n, tmp1, t0], __th_1);
          const __th_3 = xaBeX64LoadOpGpr(opVal, t0, locMap, vmap, fr, null, dataMap, __th_2);
          const __th_4 = xaBeX64Emit([3n, baseReg, disp, t0], __th_3);
          return xaBeX64Emit([2n, t0, 5n, tmp1], __th_4);
        }
      })()
  ))))))));
  if ((al_truthy(scP) &&
    (al_equal(ty, "b1") ||
      al_equal(ty, "i8") ||
      al_equal(ty, "i16") ||
      al_equal(ty, "i32") ||
      al_equal(ty, "f32") ||
      al_equal(ty, "f64")))) {
    return xaBeX64EmitScFence(fr, st1);
  } else {
    return st1;
  }
}

/** Lower l.store / l.store.vol / l.store.rel / l.store.sc using direct [base+disp32] or an address temp. */
export function xaBeX64EmitStore(args: unknown, scP: unknown, locMap: unknown, vmap: unknown, fr: unknown, dataMap: unknown, st: unknown): unknown {
  const hasTy = (pairp(args) && al_eq(xaAirVOpTag(head(args)), sym("imm-type")));
  const rem = (al_truthy(hasTy) ? tail(args) : args);
  const opBase = nth(0n, rem);
  const opOff = nth(1n, rem);
  const opVal = nth(2n, rem);
  const mty = al_str((al_truthy(hasTy) ? xaAirVOpArg1(head(args)) : (al_eq(xaAirVOpTag(opVal), sym("var")) ? ((xaAirRaVmapGet(vmap, xaAirVOpArg1(opVal)) === null) ? "i64" : "val") : "i64")));
  const bVarP = al_eq(xaAirVOpTag(opBase), sym("var"));
  const bXloc = (al_truthy(bVarP) ? xaBeX64VregLoc(xaAirVOpArg1(opBase), locMap, vmap, fr) : null);
  const bg = (al_truthy(bVarP) ? xaBeX64OpGprId(bXloc) : -1n);
  const offImmP = (al_eq(xaAirVOpTag(opOff), sym("imm-i")) ? xaBeX64I32Fits(xaAirVOpArg1(opOff)) : null);
  const oVarP = al_eq(xaAirVOpTag(opOff), sym("var"));
  const og = (al_truthy(oVarP) ? xaBeX64OpGprId(xaBeX64VregLoc(xaAirVOpArg1(opOff), locMap, vmap, fr)) : -1n);
  const vVarP = al_eq(xaAirVOpTag(opVal), sym("var"));
  const vXloc = (al_truthy(vVarP) ? xaBeX64VregLoc(xaAirVOpArg1(opVal), locMap, vmap, fr) : null);
  const vg = (al_truthy(vVarP) ? xaBeX64OpGprId(vXloc) : -1n);
  if (((bg >= 0n) && al_truthy(offImmP))) {
    return xaBeX64StoreToMem(mty, bg, xaAirVOpArg1(opOff), opVal, scP, locMap, vmap, fr, dataMap, st);
  } else if (((!al_truthy(scP)) &&
    al_equal(mty, "i8") &&
    (al_truthy(xaBeX64SibRegsOkP(bg, og)) || al_truthy(xaBeX64SibRegsOkP(og, bg))))) {
    const swapBo = al_bool((!(al_truthy(xaBeX64SibRegsOkP(bg, og)))));
    const sb = (al_truthy(swapBo) ? og : bg);
    const si = (al_truthy(swapBo) ? bg : og);
    if ((vg >= 0n)) {
      return xaBeX64Emit([41n, sb, si, vg], st);
    } else {
      const __th_1 = st;
      const __th_2 = xaBeX64LoadOpGpr(opVal, 11n, locMap, vmap, fr, null, dataMap, __th_1);
      return xaBeX64Emit([41n, sb, si, 11n], __th_2);
    }
  } else if (((!al_truthy(scP)) &&
    al_truthy(xaBeX64W64P(mty)) &&
    (al_truthy(xaBeX64SibRegsOkP(bg, og)) || al_truthy(xaBeX64SibRegsOkP(og, bg))))) {
    const swapBo = al_bool((!(al_truthy(xaBeX64SibRegsOkP(bg, og)))));
    const sb = (al_truthy(swapBo) ? og : bg);
    const si = (al_truthy(swapBo) ? bg : og);
    if ((vg >= 0n)) {
      return xaBeX64Emit([188n, sb, si, vg], st);
    } else {
      const __th_1 = st;
      const __th_2 = xaBeX64LoadOpGpr(opVal, 11n, locMap, vmap, fr, null, dataMap, __th_1);
      return xaBeX64Emit([188n, sb, si, 11n], __th_2);
    }
  } else if (((!al_truthy(scP)) &&
    (!(al_equal(mty, "b1"))) &&
    ((vg >= 0n) ||
      (al_truthy(xaBeX64W64P(mty)) && (!(xaBeX64ConstI32IfOk(opVal, null, dataMap) === null)))))) {
    const disp = (al_truthy(offImmP) ? xaAirVOpArg1(opOff) : 0n);
    const st1 = (
      al_truthy(offImmP)
        ? xaBeX64LoadOpGpr(opBase, 11n, locMap, vmap, fr, null, dataMap, st)
        : xaBeX64EmitAddrAdd(11n, opBase, opOff, locMap, vmap, fr, dataMap, st)
    );
    return xaBeX64StoreToMem(mty, 11n, disp, opVal, null, locMap, vmap, fr, dataMap, st1);
  } else {
    const areg = xaBeX64PickGprTemp(((vg >= 0n) ? [vg] : null));
    const tmp0 = xaBeX64FrTmp0(fr);
    const disp = (al_truthy(offImmP) ? xaAirVOpArg1(opOff) : 0n);
    const st0 = xaBeX64Emit([3n, 5n, tmp0, areg], st);
    const st1 = (
      al_truthy(offImmP)
        ? xaBeX64LoadOpGpr(opBase, areg, locMap, vmap, fr, null, dataMap, st0)
        : xaBeX64EmitAddrAdd(areg, opBase, opOff, locMap, vmap, fr, dataMap, st0)
    );
    const __th_1 = st1;
    const __th_2 = xaBeX64StoreToMem(mty, areg, disp, opVal, scP, locMap, vmap, fr, dataMap, __th_1);
    return xaBeX64Emit([2n, areg, 5n, tmp0], __th_2);
  }
}

/** Compute indexed byte address `base + idx * scale + disp` into areg without clobbering live vregs. */
export function xaBeX64EmitIdxAddrClean(areg: unknown, opBase: unknown, opIdx: unknown, opSc: unknown, opDisp: unknown, locMap: unknown, vmap: unknown, fr: unknown, dataMap: unknown, st: unknown): unknown {
  const bVarP = al_eq(xaAirVOpTag(opBase), sym("var"));
  const bg = (
    al_truthy(bVarP)
      ? xaBeX64OpGprId(xaBeX64VregLoc(xaAirVOpArg1(opBase), locMap, vmap, fr))
      : -1n
  );
  const scVarP = (al_bool((!(opSc === null))) && al_eq(xaAirVOpTag(opSc), sym("var")));
  const sg = (al_truthy(scVarP) ? xaBeX64OpGprId(xaBeX64VregLoc(xaAirVOpArg1(opSc), locMap, vmap, fr)) : -1n);
  const dispVarP = (al_bool((!(opDisp === null))) && al_eq(xaAirVOpTag(opDisp), sym("var")));
  const dg = (
    al_truthy(dispVarP)
      ? xaBeX64OpGprId(xaBeX64VregLoc(xaAirVOpArg1(opDisp), locMap, vmap, fr))
      : -1n
  );
  const scImmP = (al_bool((!(opSc === null))) && al_eq(xaAirVOpTag(opSc), sym("imm-i")));
  const scVal = ((opSc === null) ? 8n : (al_truthy(scImmP) ? xaAirVOpArg1(opSc) : -1n));
  const dispImmOk = (
    (opDisp === null)
      ? true
      : (al_eq(xaAirVOpTag(opDisp), sym("imm-i")) ? xaBeX64I32Fits(xaAirVOpArg1(opDisp)) : null)
  );
  const dispVal = ((opDisp === null) ? 0n : (al_truthy(dispImmOk) ? xaAirVOpArg1(opDisp) : 0n));
  const forb0 = ((bg >= 0n) ? [areg, bg] : [areg]);
  const forb1 = ((sg >= 0n) ? cons(sg, forb0) : forb0);
  const forb = ((dg >= 0n) ? cons(dg, forb1) : forb1);
  const t0 = xaBeX64PickGprTemp(forb);
  const tmp1 = xaBeX64FrTmp1(fr);
  const st0 = xaBeX64Emit([3n, 5n, tmp1, t0], st);
  const st1 = xaBeX64LoadOpGpr(opIdx, t0, locMap, vmap, fr, null, dataMap, st0);
  const st2 = ((scVal === 1n) ? st1 : ((scVal === 2n) ? xaBeX64Emit([34n, t0, 1n], st1) : ((scVal === 4n) ? xaBeX64Emit([34n, t0, 2n], st1) : ((scVal === 8n) ? xaBeX64Emit([34n, t0, 3n], st1) : (((scVal >= 0n) && al_truthy(xaBeX64I32Fits(scVal))) ? xaBeX64Emit([77n, t0, t0, scVal], st1) : (() => {
    const __th_1 = st1;
    const __th_2 = xaBeX64LoadOpGpr(opSc, 11n, locMap, vmap, fr, null, dataMap, __th_1);
    return xaBeX64Emit([37n, t0, 11n], __th_2);
  })())))));
  const st3 = (
    ((!(opDisp === null)) && (!al_truthy(dispImmOk)))
      ? (() => {
        const __th_1 = st2;
        const __th_2 = xaBeX64LoadOpGpr(opDisp, 11n, locMap, vmap, fr, null, dataMap, __th_1);
        return xaBeX64Emit([23n, t0, 11n], __th_2);
      })()
      : st2
  );
  const st4 = (() => {
    const __th_1 = st3;
    const __th_2 = xaBeX64LoadOpGpr(opBase, areg, locMap, vmap, fr, null, dataMap, __th_1);
    return xaBeX64Emit([23n, areg, t0], __th_2);
  })();
  const st5 = ((al_truthy(dispImmOk) && (!(dispVal === 0n))) ? xaBeX64Emit([11n, areg, dispVal], st4) : st4);
  return xaBeX64Emit([2n, t0, 5n, tmp1], st5);
}

/** Extract an optional disp32 displacement for x86-64 SIB addressing, or nil if dynamic/out-of-range. */
export function xaBeX64SibDispVal(opDisp: unknown): unknown {
  if ((opDisp === null)) {
    return 0n;
  } else if ((al_eq(xaAirVOpTag(opDisp), sym("imm-i")) && al_truthy(xaBeX64I32Fits(xaAirVOpArg1(opDisp))))) {
    return xaAirVOpArg1(opDisp);
  } else {
    return null;
  }
}

/** Extract an immediate index scale factor (default 8 when omitted), or -1 if dynamic. */
export function xaBeX64ImmScale(opSc: unknown): unknown {
  if ((opSc === null)) {
    return 8n;
  } else if (al_eq(xaAirVOpTag(opSc), sym("imm-i"))) {
    return xaAirVOpArg1(opSc);
  } else {
    return -1n;
  }
}

/** Verify base/index GPRs are valid for direct x86-64 SIB encoding (rejecting r11 scratch and an rsp index). */
export function xaBeX64SibRegsOkP(bg: unknown, ig: unknown): unknown {
  return (
    al_bool((bg >= 0n)) &&
    (
      al_bool((!(bg === 11n))) &&
      (al_bool((ig >= 0n)) && (al_bool((!(ig === 11n))) && al_bool((!(ig === 4n)))))
    )
  );
}

/** Whether an immediate index scale has a register-only address form in xa-be-x64-emit-lea-scaled. */
export function xaBeX64LeaScaleP(sc: unknown): unknown {
  return (
    al_bool((sc === 1n)) ||
    (
      al_bool((sc === 2n)) ||
      (al_bool((sc === 4n)) || (al_bool((sc === 8n)) || al_bool((sc === 16n))))
    )
  );
}

/**
 * r11 = bg + ig * sc for register-resident base and index (one lea-sib; scale 16 doubles the index first), so an
 * indexed f64/f32 access needs no saved temporary.
 */
export function xaBeX64EmitLeaScaled(bg: unknown, ig: unknown, sc: unknown, st: unknown): unknown {
  if ((sc === 16n)) {
    const __th_1 = st;
    const __th_2 = xaBeX64Emit([148n, 11n, ig, ig, 0n, 0n], __th_1);
    return xaBeX64Emit([148n, 11n, bg, 11n, 3n, 0n], __th_2);
  } else {
    return xaBeX64Emit(
      [148n, 11n, bg, ig, ((sc === 1n) ? 0n : ((sc === 2n) ? 1n : ((sc === 4n) ? 2n : 3n))), 0n],
      st
    );
  }
}

/** Lower indexed l.loadx using direct x86-64 SIB loads (scales 1/4/8) when legal, else clean address calc. */
export function xaBeX64EmitLoadxEx(dstXloc: unknown, args: unknown, dty: unknown, zextP: unknown, locMap: unknown, vmap: unknown, fr: unknown, dataMap: unknown, st: unknown): unknown {
  const hasTy = (pairp(args) && al_eq(xaAirVOpTag(head(args)), sym("imm-type")));
  const mty = al_str((al_truthy(hasTy) ? xaAirVOpArg1(head(args)) : dty));
  const rem = (al_truthy(hasTy) ? tail(args) : args);
  const opBase = nth(0n, rem);
  const opIdx = nth(1n, rem);
  const nrem = xaListLen(rem);
  const opSc = ((nrem >= 3n) ? nth(2n, rem) : null);
  const opDisp = ((nrem >= 4n) ? nth(3n, rem) : null);
  const dg = xaBeX64OpGprId(dstXloc);
  const bg = (
    al_eq(xaAirVOpTag(opBase), sym("var"))
      ? xaBeX64OpGprId(xaBeX64VregLoc(xaAirVOpArg1(opBase), locMap, vmap, fr))
      : -1n
  );
  const ig = (
    al_eq(xaAirVOpTag(opIdx), sym("var"))
      ? xaBeX64OpGprId(xaBeX64VregLoc(xaAirVOpArg1(opIdx), locMap, vmap, fr))
      : -1n
  );
  const scVal = xaBeX64ImmScale(opSc);
  const dispVal = xaBeX64SibDispVal(opDisp);
  const sibBoth = xaBeX64SibRegsOkP(bg, ig);
  const sibLoadIdx = (
    al_bool((!al_truthy(sibBoth))) &&
    (al_bool((bg >= 0n)) && (al_bool((!(bg === 11n))) && al_bool((ig < 0n))))
  );
  const sibLoadBase = (
    al_bool((!al_truthy(sibBoth))) &&
    (
      al_bool((bg < 0n)) &&
      (al_bool((ig >= 0n)) && (al_bool((!(ig === 11n))) && al_bool((!((ig & 7n) === 4n)))))
    )
  );
  const sibOk = (
    (!(dispVal === null))
      ? (al_truthy(sibBoth) ? sibBoth : (al_truthy(sibLoadIdx) ? sibLoadIdx : sibLoadBase))
      : null
  );
  const sibB = (al_truthy(sibLoadBase) ? 11n : bg);
  const sibI = (al_truthy(sibLoadIdx) ? 11n : ig);
  if ((al_truthy(sibOk) &&
    (scVal === 8n) &&
    (al_equal(mty, "i64") || al_equal(mty, "val") || al_equal(mty, "ptr")))) {
    const rd = ((dg >= 0n) ? dg : 11n);
    const st0 = (al_truthy(sibLoadIdx) ? xaBeX64LoadOpGpr(opIdx, 11n, locMap, vmap, fr, null, dataMap, st) : (al_truthy(sibLoadBase) ? xaBeX64LoadOpGpr(opBase, 11n, locMap, vmap, fr, null, dataMap, st) : st));
    const __th_1 = st0;
    const __th_2 = xaBeX64Emit(((dispVal === 0n) ? [44n, rd, sibB, sibI] : [44n, rd, sibB, sibI, dispVal]), __th_1);
    return xaBeX64StoreGpr(dstXloc, rd, __th_2);
  } else if ((al_truthy(sibOk) && (scVal === 1n) && al_truthy(xaBeX64W64P(mty)))) {
    const rd = ((dg >= 0n) ? dg : 11n);
    const st0 = (al_truthy(sibLoadIdx) ? xaBeX64LoadOpGpr(opIdx, 11n, locMap, vmap, fr, null, dataMap, st) : (al_truthy(sibLoadBase) ? xaBeX64LoadOpGpr(opBase, 11n, locMap, vmap, fr, null, dataMap, st) : st));
    const __th_1 = st0;
    const __th_2 = xaBeX64Emit(((dispVal === 0n) ? [187n, rd, sibB, sibI] : [187n, rd, sibB, sibI, dispVal]), __th_1);
    return xaBeX64StoreGpr(dstXloc, rd, __th_2);
  } else if ((al_truthy(sibOk) && (scVal === 4n) && al_equal(mty, "i32"))) {
    const rd = ((dg >= 0n) ? dg : 11n);
    const opc = (al_truthy(zextP) ? 42n : 120n);
    const st0 = (al_truthy(sibLoadIdx) ? xaBeX64LoadOpGpr(opIdx, 11n, locMap, vmap, fr, null, dataMap, st) : (al_truthy(sibLoadBase) ? xaBeX64LoadOpGpr(opBase, 11n, locMap, vmap, fr, null, dataMap, st) : st));
    const __th_1 = st0;
    const __th_2 = xaBeX64Emit(((dispVal === 0n) ? [opc, rd, sibB, sibI] : [opc, rd, sibB, sibI, dispVal]), __th_1);
    return xaBeX64StoreGpr(dstXloc, rd, __th_2);
  } else if ((al_truthy(sibOk) &&
    (scVal === 1n) &&
    (al_equal(mty, "i32") || (al_truthy(zextP) && al_equal(mty, "i16"))))) {
    const rd = ((dg >= 0n) ? dg : 11n);
    const opc = (al_equal(mty, "i16") ? 246n : 247n);
    const st0 = (al_truthy(sibLoadIdx) ? xaBeX64LoadOpGpr(opIdx, 11n, locMap, vmap, fr, null, dataMap, st) : (al_truthy(sibLoadBase) ? xaBeX64LoadOpGpr(opBase, 11n, locMap, vmap, fr, null, dataMap, st) : st));
    const st1 = xaBeX64Emit(((dispVal === 0n) ? [opc, rd, sibB, sibI] : [opc, rd, sibB, sibI, dispVal]), st0);
    const st2 = (al_truthy(zextP) ? st1 : xaBeX64WrapRegWidth(rd, "i32", true, st1));
    return xaBeX64StoreGpr(dstXloc, rd, st2);
  } else if ((al_truthy(sibOk) && (scVal === 1n) && al_equal(mty, "i8"))) {
    const rd = ((dg >= 0n) ? dg : 11n);
    const st0 = (al_truthy(sibLoadIdx) ? xaBeX64LoadOpGpr(opIdx, 11n, locMap, vmap, fr, null, dataMap, st) : (al_truthy(sibLoadBase) ? xaBeX64LoadOpGpr(opBase, 11n, locMap, vmap, fr, null, dataMap, st) : st));
    if (al_truthy(zextP)) {
      const __th_1 = st0;
      const __th_2 = xaBeX64Emit(((dispVal === 0n) ? [40n, rd, sibB, sibI] : [40n, rd, sibB, sibI, dispVal]), __th_1);
      return xaBeX64StoreGpr(dstXloc, rd, __th_2);
    } else {
      const __th_1 = st0;
      const __th_2 = xaBeX64Emit(((dispVal === 0n) ? [40n, rd, sibB, sibI] : [40n, rd, sibB, sibI, dispVal]), __th_1);
      const __th_3 = xaBeX64WrapRegWidth(rd, "i8", true, __th_2);
      return xaBeX64StoreGpr(dstXloc, rd, __th_3);
    }
  } else if ((al_truthy(sibOk) && (scVal === 1n) && al_equal(mty, "b1") && (dg >= 0n))) {
    const st0 = (al_truthy(sibLoadIdx) ? xaBeX64LoadOpGpr(opIdx, 11n, locMap, vmap, fr, null, dataMap, st) : (al_truthy(sibLoadBase) ? xaBeX64LoadOpGpr(opBase, 11n, locMap, vmap, fr, null, dataMap, st) : st));
    const __th_1 = st0;
    const __th_2 = xaBeX64Emit(((dispVal === 0n) ? [40n, dg, sibB, sibI] : [40n, dg, sibB, sibI, dispVal]), __th_1);
    const __th_3 = xaBeX64Emit([28n, dg, dg], __th_2);
    const __th_4 = xaBeX64Emit([140n, "ne", dg], __th_3);
    return xaBeX64Emit([141n, dg], __th_4);
  } else if (((al_equal(mty, "f64") || al_equal(mty, "f32")) &&
    al_truthy(sibBoth) &&
    (!(dispVal === null)) &&
    (xaBeX64OpXmmId(dstXloc) >= 0n) &&
    ((scVal === 1n) || (scVal === 2n) || (scVal === 4n) || (scVal === 8n)))) {
    return xaBeX64Emit(
      [
        (al_equal(mty, "f64") ? 196n : 197n),
        xaBeX64OpXmmId(dstXloc),
        bg,
        ig,
        dispVal,
        ((scVal === 1n) ? 0n : ((scVal === 2n) ? 1n : ((scVal === 4n) ? 2n : 3n)))
      ],
      st
    );
  } else if (((al_equal(mty, "f64") || al_equal(mty, "f32")) &&
    al_truthy(sibBoth) &&
    (!(dispVal === null)) &&
    al_truthy(xaBeX64LeaScaleP(scVal)))) {
    return xaBeX64LoadFromMem(dstXloc, mty, 11n, dispVal, fr, xaBeX64EmitLeaScaled(bg, ig, scVal, st));
  } else {
    const useT0 = (
      al_bool((dg < 0n)) &&
      (al_bool((!(al_equal(mty, "f64")))) && al_bool((!(al_equal(mty, "f32")))))
    );
    const areg = (al_truthy(useT0) ? xaBeX64PickGprTemp(null) : 11n);
    const tmp0 = xaBeX64FrTmp0(fr);
    const st0 = (al_truthy(useT0) ? xaBeX64Emit([3n, 5n, tmp0, areg], st) : st);
    const lsh = ((scVal === 1n) ? 0n : ((scVal === 2n) ? 1n : ((scVal === 4n) ? 2n : ((scVal === 8n) ? 3n : -1n))));
    const st1 = (
      ((!al_truthy(useT0)) && al_truthy(sibBoth) && (!(dispVal === null)) && (lsh >= 0n))
        ? xaBeX64Emit([148n, 11n, bg, ig, lsh, dispVal], st0)
        : xaBeX64EmitIdxAddrClean(areg, opBase, opIdx, opSc, opDisp, locMap, vmap, fr, dataMap, st0)
    );
    const st2 = ((al_truthy(zextP) && al_equal(mty, "i8")) ? (() => {
      const rd = ((dg >= 0n) ? dg : 11n);
      const __th_1 = st1;
      const __th_2 = xaBeX64Emit([38n, rd, areg, 0n], __th_1);
      return xaBeX64StoreGpr(dstXloc, rd, __th_2);
    })() : ((al_truthy(zextP) && al_equal(mty, "i32")) ? (() => {
      const rd = ((dg >= 0n) ? dg : 11n);
      const __th_1 = st1;
      const __th_2 = xaBeX64Emit([135n, rd, areg, 0n], __th_1);
      return xaBeX64StoreGpr(dstXloc, rd, __th_2);
    })() : (al_equal(mty, "i16") ? xaBeX64LoadI16Safe(dstXloc, areg, 0n, zextP, fr, st1) : xaBeX64LoadFromMem(dstXloc, mty, areg, 0n, fr, st1))));
    if (al_truthy(useT0)) {
      return xaBeX64Emit([2n, areg, 5n, tmp0], st2);
    } else {
      return st2;
    }
  }
}

/** Lower indexed `l.loadx` without forced zero-extension via `xa-be-x64-emit-loadx-ex`. */
export function xaBeX64EmitLoadx(dstXloc: unknown, args: unknown, dty: unknown, locMap: unknown, vmap: unknown, fr: unknown, dataMap: unknown, st: unknown): unknown {
  return xaBeX64EmitLoadxEx(dstXloc, args, dty, null, locMap, vmap, fr, dataMap, st);
}

/** Lower indexed l.storex using direct x86-64 SIB stores (scales 1/4/8) when legal, else clean address calc. */
export function xaBeX64EmitStorex(args: unknown, valtbl: unknown, locMap: unknown, vmap: unknown, fr: unknown, dataMap: unknown, st: unknown): unknown {
  const hasTy = (pairp(args) && al_eq(xaAirVOpTag(head(args)), sym("imm-type")));
  const rem = (al_truthy(hasTy) ? tail(args) : args);
  const opBase = nth(0n, rem);
  const opIdx = nth(1n, rem);
  const nrem = xaListLen(rem);
  const opVal = head(reverse(rem));
  const vty = xaAirVOpType(opVal, valtbl);
  const mty = al_str((al_truthy(hasTy) ? xaAirVOpArg1(head(args)) : ((!(vty === null)) ? vty : "i64")));
  const opSc = ((nrem >= 4n) ? nth(2n, rem) : null);
  const opDisp = ((nrem >= 5n) ? nth(3n, rem) : null);
  const vVarP = al_eq(xaAirVOpTag(opVal), sym("var"));
  const vXloc = (al_truthy(vVarP) ? xaBeX64VregLoc(xaAirVOpArg1(opVal), locMap, vmap, fr) : null);
  const vg = (al_truthy(vVarP) ? xaBeX64OpGprId(vXloc) : -1n);
  const bg = (
    al_eq(xaAirVOpTag(opBase), sym("var"))
      ? xaBeX64OpGprId(xaBeX64VregLoc(xaAirVOpArg1(opBase), locMap, vmap, fr))
      : -1n
  );
  const ig = (
    al_eq(xaAirVOpTag(opIdx), sym("var"))
      ? xaBeX64OpGprId(xaBeX64VregLoc(xaAirVOpArg1(opIdx), locMap, vmap, fr))
      : -1n
  );
  const scVal = xaBeX64ImmScale(opSc);
  const dispVal = xaBeX64SibDispVal(opDisp);
  const sibBoth = xaBeX64SibRegsOkP(bg, ig);
  const sibLoadIdx = (
    al_bool((!al_truthy(sibBoth))) &&
    (
      al_bool((bg >= 0n)) &&
      (
        al_bool((!(bg === 11n))) &&
        (al_bool((ig < 0n)) && (al_bool((vg >= 0n)) && al_bool((!(vg === 11n)))))
      )
    )
  );
  const sibLoadBase = (
    al_bool((!al_truthy(sibBoth))) &&
    (
      al_bool((bg < 0n)) &&
      (
        al_bool((ig >= 0n)) &&
        (
          al_bool((!(ig === 11n))) &&
          (al_bool((!((ig & 7n) === 4n))) && (al_bool((vg >= 0n)) && al_bool((!(vg === 11n)))))
        )
      )
    )
  );
  const sibOk = (
    (!(dispVal === null))
      ? (al_truthy(sibBoth) ? sibBoth : (al_truthy(sibLoadIdx) ? sibLoadIdx : sibLoadBase))
      : null
  );
  const sibOp = ((al_truthy(sibOk) &&
    (scVal === 8n) &&
    (al_equal(mty, "i64") || al_equal(mty, "val") || al_equal(mty, "ptr"))) ? 45n : ((al_truthy(sibOk) && (scVal === 1n) && al_truthy(xaBeX64W64P(mty))) ? 188n : ((al_truthy(sibOk) && (scVal === 4n) && al_equal(mty, "i32")) ? 43n : ((al_truthy(sibOk) && (scVal === 1n) && al_equal(mty, "i32")) ? 248n : ((al_truthy(sibOk) && (scVal === 1n) && al_equal(mty, "i8")) ? 41n : 0n)))));
  if ((sibOp > 0n)) {
    if (al_truthy(sibLoadIdx)) {
      const __th_1 = st;
      const __th_2 = xaBeX64LoadOpGpr(opIdx, 11n, locMap, vmap, fr, null, dataMap, __th_1);
      return xaBeX64Emit(((dispVal === 0n) ? [sibOp, bg, 11n, vg] : [sibOp, bg, 11n, vg, dispVal]), __th_2);
    } else if (al_truthy(sibLoadBase)) {
      const __th_1 = st;
      const __th_2 = xaBeX64LoadOpGpr(opBase, 11n, locMap, vmap, fr, null, dataMap, __th_1);
      return xaBeX64Emit(((dispVal === 0n) ? [sibOp, 11n, ig, vg] : [sibOp, 11n, ig, vg, dispVal]), __th_2);
    } else if ((vg >= 0n)) {
      return xaBeX64Emit(((dispVal === 0n) ? [sibOp, bg, ig, vg] : [sibOp, bg, ig, vg, dispVal]), st);
    } else {
      const __th_1 = st;
      const __th_2 = xaBeX64LoadOpGpr(opVal, 11n, locMap, vmap, fr, null, dataMap, __th_1);
      return xaBeX64Emit(((dispVal === 0n) ? [sibOp, bg, ig, 11n] : [sibOp, bg, ig, 11n, dispVal]), __th_2);
    }
  } else if (((al_equal(mty, "f64") || al_equal(mty, "f32")) &&
    al_truthy(vVarP) &&
    (xaBeX64OpXmmId(vXloc) >= 0n) &&
    al_truthy(sibBoth) &&
    (!(dispVal === null)) &&
    al_truthy(xaBeX64LeaScaleP(scVal)))) {
    return xaBeX64StoreToMem(mty, 11n, dispVal, opVal, null, locMap, vmap, fr, dataMap, xaBeX64EmitLeaScaled(bg, ig, scVal, st));
  } else if (((al_equal(mty, "f64") || al_equal(mty, "f32")) &&
    al_truthy(vVarP) &&
    (xaBeX64OpXmmId(vXloc) >= 0n))) {
    const __th_1 = st;
    const __th_2 = xaBeX64EmitIdxAddrClean(11n, opBase, opIdx, opSc, opDisp, locMap, vmap, fr, dataMap, __th_1);
    return xaBeX64StoreToMem(mty, 11n, 0n, opVal, null, locMap, vmap, fr, dataMap, __th_2);
  } else if (((vg >= 0n) &&
    (!(vg === 11n)) &&
    al_truthy(sibBoth) &&
    (!(dispVal === null)) &&
    al_truthy(xaBeX64LeaScaleP(scVal)) &&
    (al_equal(mty, "i64") ||
      al_equal(mty, "val") ||
      al_equal(mty, "ptr") ||
      al_equal(mty, "i32") ||
      al_equal(mty, "i16")))) {
    return xaBeX64StoreToMem(mty, 11n, dispVal, opVal, null, locMap, vmap, fr, dataMap, xaBeX64EmitLeaScaled(bg, ig, scVal, st));
  } else {
    const areg = xaBeX64PickGprTemp(((vg >= 0n) ? [vg] : null));
    const tmp0 = xaBeX64FrTmp0(fr);
    const __th_1 = st;
    const __th_2 = xaBeX64Emit([3n, 5n, tmp0, areg], __th_1);
    const __th_3 = xaBeX64EmitIdxAddrClean(areg, opBase, opIdx, opSc, opDisp, locMap, vmap, fr, dataMap, __th_2);
    const __th_4 = xaBeX64StoreToMem(mty, areg, 0n, opVal, null, locMap, vmap, fr, dataMap, __th_3);
    return xaBeX64Emit([2n, areg, 5n, tmp0], __th_4);
  }
}

/**
 * Lower l.store.wb: store the value, fast-skip fixnums/nil and nursery-only writes with no
 * active arena, and call rt_rem_slot only for old-gen or arena-active heap pointer writes.
 */
export function xaBeX64EmitStoreWb(args: unknown, locMap: unknown, vmap: unknown, fr: unknown, dataMap: unknown, st: unknown): unknown {
  const hasTy = (pairp(args) && al_eq(xaAirVOpTag(head(args)), sym("imm-type")));
  const rem = (al_truthy(hasTy) ? tail(args) : args);
  const opBase = nth(0n, rem);
  const opOff = nth(1n, rem);
  const opVal = nth(2n, rem);
  const vVarP = al_eq(xaAirVOpTag(opVal), sym("var"));
  const vg = (al_truthy(vVarP) ? xaBeX64OpGprId(xaBeX64VregLoc(xaAirVOpArg1(opVal), locMap, vmap, fr)) : -1n);
  const tmp0 = xaBeX64FrTmp0(fr);
  const lskipR = xaBeX64NewLbl(".Lwbs_", st);
  const lskip = head(lskipR);
  const lcallR = xaBeX64NewLbl(".Lwbc_", tail(lskipR));
  const lcall = head(lcallR);
  const st0 = tail(lcallR);
  const st1 = (
    (vg === 7n)
      ? (() => {
        const __th_1 = st0;
        const __th_2 = xaBeX64Emit([3n, 5n, tmp0, 7n], __th_1);
        const __th_3 = xaBeX64EmitAddrAdd(7n, opBase, opOff, locMap, vmap, fr, dataMap, __th_2);
        return xaBeX64Emit([2n, 6n, 5n, tmp0], __th_3);
      })()
      : (() => {
        const __th_1 = st0;
        const __th_2 = xaBeX64EmitAddrAdd(7n, opBase, opOff, locMap, vmap, fr, dataMap, __th_1);
        return xaBeX64LoadOpGpr(opVal, 6n, locMap, vmap, fr, null, dataMap, __th_2);
      })()
  );
  const __th_1 = st1;
  const __th_2 = xaBeX64Emit([3n, 7n, 0n, 6n], __th_1);
  const __th_3 = xaBeX64Emit([1n, 0n, 6n], __th_2);
  const __th_4 = xaBeX64Emit([31n, 0n, 7n], __th_3);
  const __th_5 = xaBeX64Emit([5n, "e", lskip], __th_4);
  const __th_6 = xaBeX64Emit([10n, 0n, 7n], __th_5);
  const __th_7 = xaBeX64Emit([5n, "e", lskip], __th_6);
  const __th_8 = xaBeX64Emit([70n, 10n, 16n], __th_7);
  const __th_9 = xaBeX64Emit([1n, 11n, 7n], __th_8);
  const __th_10 = xaBeX64Emit([24n, 11n, 10n], __th_9);
  const __th_11 = xaBeX64Emit([70n, 10n, 32n], __th_10);
  const __th_12 = xaBeX64Emit([22n, 11n, 10n], __th_11);
  const __th_13 = xaBeX64Emit([5n, "ae", lcall], __th_12);
  const __th_14 = xaBeX64Emit([70n, 10n, 65496n], __th_13);
  const __th_15 = xaBeX64Emit([28n, 10n, 10n], __th_14);
  const __th_16 = xaBeX64Emit([5n, "ne", lcall], __th_15);
  const __th_17 = xaBeX64Emit([0n, lskip], __th_16);
  const __th_18 = xaBeX64EmitCold([0n, lcall], __th_17);
  const __th_19 = xaBeX64EmitCold([9n, "rt_rem_slot"], __th_18);
  return xaBeX64EmitCold([7n, lskip], __th_19);
}

/** Indexes the RA cold-safepoint save plan by linear instruction position. */
export function xaBeX64SavePlanMap(plan: unknown, m: unknown): unknown {
  if ((plan === null)) {
    return m;
  } else {
    return xaBeX64SavePlanMap(tail(plan), mapPut(m, head(head(plan)), tail(head(plan))));
  }
}

/** Save pairs `((reg save-loc rk) ...)` the RA planned for the cold safepoint at linear position `ipos`, or nil. */
export function xaBeX64CspSaves(ctx: unknown, ipos: unknown): unknown {
  if ((al_len(ctx) > 11n)) {
    return ((al_at(ctx, 11n)).get(ipos) ?? null);
  } else {
    return null;
  }
}

/** Highest raw save slot index in the pairs of one save-plan position, at least `mx`. */
export function xaBeX64PairsMaxRaw(pairs: unknown, mx: unknown): unknown {
  if ((pairs === null)) {
    return mx;
  } else if (al_truthy(xaAirRaRawSlotP(nth(1n, head(pairs))))) {
    return xaBeX64PairsMaxRaw(tail(pairs), xaBeX64Max2(mx, nth(1n, nth(1n, head(pairs)))));
  } else {
    return xaBeX64PairsMaxRaw(tail(pairs), mx);
  }
}

/** Highest raw save slot index of a cold-safepoint save plan, at least `mx` (the frame must lay those slots out). */
export function xaBeX64PlanMaxRaw(plan: unknown, mx: unknown): unknown {
  if ((plan === null)) {
    return mx;
  } else {
    return xaBeX64PlanMaxRaw(tail(plan), xaBeX64PairsMaxRaw(tail(head(plan)), mx));
  }
}

/**
 * Emit, on the cold path before the slow call's argument setup, the stores of every register a cold safepoint must
 * preserve into its save slot (GPRs by mov, FP values by movsd).
 */
export function xaBeX64EmitCspSavesCold(saves: unknown, fr: unknown, st: unknown): unknown {
  return xaBeX64EmitCspSavesIn(true, saves, fr, st);
}

/**
 * Emit, on the cold path right after the slow call, the reloads of the saved registers; each GC save slot is then
 * reset to nil so no stale root outlives the call.
 */
export function xaBeX64EmitCspRestoresCold(saves: unknown, fr: unknown, st: unknown): unknown {
  return xaBeX64EmitCspRestoresIn(true, saves, fr, st);
}

/** Emit `ins` onto the out-of-line cold stream when `cold-p`, else inline. */
export function xaBeX64EmitIn(coldP: unknown, ins: unknown, st: unknown): unknown {
  if (al_truthy(coldP)) {
    return xaBeX64EmitCold(ins, st);
  } else {
    return xaBeX64Emit(ins, st);
  }
}

/**
 * Emit the save-slot stores of a cold safepoint's live caller-saved registers (GPRs by mov, FP values by movsd), on
 * the cold stream when `cold-p` (an `l.alloc` slow path) or inline (a call that is itself in a cold block).
 */
export function xaBeX64EmitCspSavesIn(coldP: unknown, saves: unknown, fr: unknown, st: unknown): unknown {
  if ((saves === null)) {
    return st;
  } else {
    const sv = head(saves);
    const rx = xaBeX64ResolveLoc(nth(0n, sv), fr);
    const sx = xaBeX64ResolveLoc(nth(1n, sv), fr);
    return xaBeX64EmitCspSavesIn(coldP, tail(saves), fr, xaBeX64EmitIn(coldP, (al_eq(head(rx), sym("xmm")) ? [96n, 5n, tail(sx), tail(rx)] : [3n, 5n, tail(sx), tail(rx)]), st));
  }
}

/**
 * Emit the reloads of a cold safepoint's saved registers after its call, resetting each GC save slot to nil so no
 * stale root outlives the call; cold stream or inline as in `xa-be-x64-emit-csp-saves-in`.
 */
export function xaBeX64EmitCspRestoresIn(coldP: unknown, saves: unknown, fr: unknown, st: unknown): unknown {
  if ((saves === null)) {
    return st;
  } else {
    const sv = head(saves);
    const rx = xaBeX64ResolveLoc(nth(0n, sv), fr);
    const sx = xaBeX64ResolveLoc(nth(1n, sv), fr);
    const st1 = xaBeX64EmitIn(coldP, (al_eq(head(rx), sym("xmm")) ? [95n, tail(rx), 5n, tail(sx)] : [2n, tail(rx), 5n, tail(sx)]), st);
    return xaBeX64EmitCspRestoresIn(coldP, tail(saves), fr, (
      al_truthy(xaAirRaGcSlotP(nth(1n, sv)))
        ? xaBeX64EmitIn(coldP, [142n, 5n, tail(sx), 7n], st1)
        : st1
    ));
  }
}

/**
 * Lower a `c` op (`call*`). A call in a cold block is a cold safepoint: the caller-saved registers live across it
 * (the RA save plan at `ipos`) are stored before its argument setup and reloaded after its results are received.
 */
export function xaBeX64LowerInstOpC(ins: unknown, ipos: unknown, airFn: unknown, ctx: unknown, st: unknown, opstr: unknown, c0: unknown, c2: unknown, args: unknown, dsts: unknown, dataMap: unknown, locMap: unknown, vmap: unknown, fr: unknown, valtbl: unknown, hasD0: unknown, d0: unknown, d0Ty: unknown, d0Xloc: unknown): unknown {
  const saves = xaBeX64CspSaves(ctx, ipos);
  const st0 = xaBeX64EmitCspSavesIn(null, saves, fr, st);
  return xaBeX64EmitCspRestoresIn(null, saves, fr, (
    ((al_equal(opstr, "call") || al_equal(opstr, "call.u")) && (!(xaAirIntAbiAttr(ins) === null)))
      ? xaBeX64LowerAbiCall(ins, ctx, st0, args, dsts, dataMap, locMap, vmap, fr, valtbl)
      : xaBeX64LowerCallOp(ins, ctx, st0, opstr, args, dsts, dataMap, locMap, vmap, fr, valtbl)
  ));
}

/** Store a newly allocated object's 64-bit header word at `[r-dst + 0]`, using an immediate store when it fits in i32. */
export function xaBeX64EmitAllocHdr(rDst: unknown, hdr: unknown, st: unknown): unknown {
  if (al_truthy(xaBeX64I32Fits(hdr))) {
    return xaBeX64Emit([142n, rDst, 0n, hdr], st);
  } else {
    const __th_1 = st;
    const __th_2 = xaBeX64Emit([4n, 11n, hdr], __th_1);
    return xaBeX64Emit([3n, rDst, 0n, 11n], __th_2);
  }
}

/**
 * Emit fast bump-pointer allocation (r12/r13) for constant 8B-aligned sizes, supporting
 * batched nursery checks (alloc-batch-total / alloc-batch-member) and cold rt_alloc fallback.
 */
export function xaBeX64EmitAllocConstFast(dstXloc: unknown, n: unknown, ntot: unknown, hdr: unknown, batchMemberP: unknown, saves: unknown, fr: unknown, st: unknown): unknown {
  const dg = xaBeX64OpGprId(dstXloc);
  const rDst = ((dg >= 0n) ? dg : 0n);
  if (al_truthy(batchMemberP)) {
    const __th_1 = st;
    const __th_2 = xaBeX64Emit([1n, rDst, 12n], __th_1);
    const __th_3 = xaBeX64Emit([11n, 12n, n], __th_2);
    const __th_4 = xaBeX64EmitAllocHdr(rDst, hdr, __th_3);
    return xaBeX64StoreGpr(dstXloc, rDst, __th_4);
  } else {
    const lslowR = xaBeX64NewLbl(".Lalslow_", st);
    const lslow = head(lslowR);
    const ldoneR = xaBeX64NewLbl(".Laldon_", tail(lslowR));
    const ldone = head(ldoneR);
    const st0 = tail(ldoneR);
    const st1 = (() => {
      const __th_1 = st0;
      const __th_2 = xaBeX64Emit([14n, 11n, 12n, ntot], __th_1);
      const __th_3 = xaBeX64Emit([22n, 11n, 13n], __th_2);
      const __th_4 = xaBeX64Emit([5n, "a", lslow], __th_3);
      const __th_5 = xaBeX64Emit([1n, rDst, 12n], __th_4);
      return xaBeX64Emit(((ntot === n) ? [1n, 12n, 11n] : [11n, 12n, n]), __th_5);
    })();
    const st2 = (() => {
      const __th_1 = st1;
      const __th_2 = xaBeX64EmitCold([0n, lslow], __th_1);
      const __th_3 = xaBeX64EmitCspSavesCold(saves, fr, __th_2);
      const __th_4 = xaBeX64EmitCold([4n, 7n, ntot], __th_3);
      const __th_5 = xaBeX64EmitCold([9n, "rt_alloc"], __th_4);
      return xaBeX64EmitCspRestoresCold(saves, fr, __th_5);
    })();
    const st3 = ((ntot > n) ? xaBeX64EmitCold([14n, 12n, 0n, n], st2) : st2);
    const st4 = ((rDst === 0n) ? st3 : xaBeX64EmitCold([1n, rDst, 0n], st3));
    const st5 = (() => {
      const __th_1 = st4;
      const __th_2 = xaBeX64EmitCold([7n, ldone], __th_1);
      const __th_3 = xaBeX64Emit([0n, ldone], __th_2);
      return xaBeX64EmitAllocHdr(rDst, hdr, __th_3);
    })();
    return xaBeX64StoreGpr(dstXloc, rDst, st5);
  }
}

/**
 * Lower l.alloc and l.alloc.fill: fast const bump path or dynamic size validation/alignment,
 * cold rt_alloc slow path, fill loop, and conditional old-gen/arena write-barrier recording.
 */
export function xaBeX64EmitAlloc(dstXloc: unknown, args: unknown, attrs: unknown, fillP: unknown, valtbl: unknown, locMap: unknown, vmap: unknown, fr: unknown, dataMap: unknown, saves: unknown, st: unknown): unknown {
  const opSz = nth(0n, args);
  const opHdr = nth(1n, args);
  const szImmP = (al_eq(xaAirVOpTag(opSz), sym("imm-i")) ? xaBeX64I32Fits(xaAirVOpArg1(opSz)) : null);
  const immRawSz = (al_truthy(szImmP) ? xaAirVOpArg1(opSz) : 0n);
  const immOob = (al_truthy(szImmP) ? (al_bool((immRawSz < 0n)) || al_bool((immRawSz > 536870912n))) : null);
  const immEffSz = (
    (al_truthy(szImmP) && (!al_truthy(immOob)))
      ? (() => {
        const a = xaBeX64AlignUp(immRawSz, 8n);
        if ((a < 8n)) {
          return 8n;
        } else {
          return a;
        }
      })()
      : 0n
  );
  const constFastP = (
    (!al_truthy(fillP))
      ? (
        al_truthy(szImmP)
          ? (
            al_bool((!al_truthy(immOob))) &&
            (
              al_bool((immRawSz > 0n)) &&
              (al_bool((al_mod(immRawSz, 8n) === 0n)) && al_eq(xaAirVOpTag(opHdr), sym("imm-i")))
            )
          )
          : null
      )
      : null
  );
  if (al_truthy(constFastP)) {
    const batchMemberP = xaBeX64AttrFlagP(attrs, "alloc-batch-member");
    const btH = xaAirVGetAttr(attrs, "alloc-batch-total");
    const ntot = (
      ((!(btH === null)) && numberp(tail(btH)) && (tail(btH) >= immEffSz) && (tail(btH) <= 32768n))
        ? tail(btH)
        : immEffSz
    );
    return xaBeX64EmitAllocConstFast(dstXloc, immEffSz, ntot, xaAirVOpArg1(opHdr), batchMemberP, saves, fr, st);
  } else {
    const opFill = (al_truthy(fillP) ? nth(2n, args) : null);
    const valFillP = (
      al_truthy(fillP)
        ? (() => {
          const ft = xaAirVOpTag(opFill);
          if (al_eq(ft, sym("var"))) {
            const fty = xaAirVOpType(opFill, valtbl);
            return (al_bool((fty === null)) || al_equal(al_str(fty), "val"));
          } else {
            return (
              al_eq(ft, sym("imm-nil")) ||
              (
                al_eq(ft, sym("imm-t")) ||
                (
                  al_eq(ft, sym("imm-sym")) ||
                  (al_eq(ft, sym("imm-str")) || (al_eq(ft, sym("imm-data")) || al_eq(ft, sym("imm-quote"))))
                )
              )
            );
          }
        })()
        : null
    );
    const lslowR = xaBeX64NewLbl(".Lalslow_", st);
    const lslow = head(lslowR);
    const ldoneR = xaBeX64NewLbl(".Laldon_", tail(lslowR));
    const ldone = head(ldoneR);
    const st0 = tail(ldoneR);
    const tmp0 = xaBeX64FrTmp0(fr);
    const tmp1 = xaBeX64FrTmp1(fr);
    const tmp2 = xaBeX64FrTmp2(fr);
    const tmp3 = xaBeX64FrTmp3(fr);
    const fillStageOff = xaBeX64StageSlotOff(fr, 0n);
    const fillSlot = (al_truthy(valFillP) ? fillStageOff : tmp2);
    const st1 = (() => {
      const __th_1 = st0;
      const __th_2 = xaBeX64LoadOpGpr(opSz, 11n, locMap, vmap, fr, null, dataMap, __th_1);
      const __th_3 = xaBeX64Emit([3n, 5n, tmp0, 11n], __th_2);
      const __th_4 = xaBeX64LoadOpGpr(opHdr, 11n, locMap, vmap, fr, null, dataMap, __th_3);
      return xaBeX64Emit([3n, 5n, tmp1, 11n], __th_4);
    })();
    const st2a = (
      al_truthy(fillP)
        ? (() => {
          const __th_1 = st1;
          const __th_2 = xaBeX64LoadOpGpr(opFill, 11n, locMap, vmap, fr, valFillP, dataMap, __th_1);
          return xaBeX64Emit([3n, 5n, fillSlot, 11n], __th_2);
        })()
        : st1
    );
    const st2 = (() => {
      const __th_1 = st2a;
      const __th_2 = xaBeX64Emit([2n, 0n, 5n, tmp0], __th_1);
      return xaBeX64Emit([2n, 1n, 5n, tmp1], __th_2);
    })();
    const st3 = (al_truthy(immOob) ? xaBeX64Emit([7n, lslow], st2) : (al_truthy(szImmP) ? (() => {
      const __th_1 = st2;
      const __th_2 = xaBeX64Emit([4n, 11n, immEffSz], __th_1);
      const __th_3 = xaBeX64Emit([3n, 5n, tmp0, 11n], __th_2);
      return xaBeX64Emit([14n, 11n, 12n, immEffSz], __th_3);
    })() : (() => {
      const lnzR = xaBeX64NewLbl(".Laln0_", st2);
      const lnz = head(lnzR);
      const __th_1 = tail(lnzR);
      const __th_2 = xaBeX64Emit([10n, 0n, 536870912n], __th_1);
      const __th_3 = xaBeX64Emit([5n, "a", lslow], __th_2);
      const __th_4 = xaBeX64Emit([10n, 0n, 0n], __th_3);
      const __th_5 = xaBeX64Emit([5n, "g", lnz], __th_4);
      const __th_6 = xaBeX64Emit([4n, 0n, 8n], __th_5);
      const __th_7 = xaBeX64Emit([0n, lnz], __th_6);
      const __th_8 = xaBeX64Emit([11n, 0n, 7n], __th_7);
      const __th_9 = xaBeX64Emit([31n, 0n, -8n], __th_8);
      const __th_10 = xaBeX64Emit([3n, 5n, tmp0, 0n], __th_9);
      const __th_11 = xaBeX64Emit([1n, 11n, 12n], __th_10);
      return xaBeX64Emit([23n, 11n, 0n], __th_11);
    })()));
    const st4 = (
      al_truthy(immOob)
        ? st3
        : (() => {
          const __th_1 = st3;
          const __th_2 = xaBeX64Emit([22n, 11n, 13n], __th_1);
          const __th_3 = xaBeX64Emit([5n, "a", lslow], __th_2);
          const __th_4 = xaBeX64Emit([1n, 0n, 12n], __th_3);
          const __th_5 = xaBeX64Emit([1n, 12n, 11n], __th_4);
          return xaBeX64Emit([3n, 0n, 0n, 1n], __th_5);
        })()
    );
    const st5 = (() => {
      const __th_1 = st4;
      const __th_2 = xaBeX64EmitCold([0n, lslow], __th_1);
      const __th_3 = xaBeX64EmitCspSavesCold(saves, fr, __th_2);
      const __th_4 = xaBeX64EmitCold([2n, 7n, 5n, tmp0], __th_3);
      const __th_5 = xaBeX64EmitCold([9n, "rt_alloc"], __th_4);
      const __th_6 = xaBeX64EmitCspRestoresCold(saves, fr, __th_5);
      const __th_7 = xaBeX64EmitCold([2n, 1n, 5n, tmp1], __th_6);
      const __th_8 = xaBeX64EmitCold([3n, 0n, 0n, 1n], __th_7);
      return xaBeX64EmitCold([7n, ldone], __th_8);
    })();
    const st6 = xaBeX64Emit([0n, ldone], st5);
    if ((!al_truthy(fillP))) {
      return xaBeX64StoreGpr(dstXloc, 0n, st6);
    } else {
      return xaBeX64EmitAllocFillPost(dstXloc, opHdr, valFillP, tmp0, tmp1, tmp2, tmp3, fillSlot, fillStageOff, st6);
    }
  }
}

/**
 * Fill the freshly-bumped object's body [rax+8 .. rax+size-8] from `fill-slot`, then (when fill is a heap val)
 * emit an rt_rem_slot write-barrier loop so an old-gen or arena-rooted allocation remains sound.
 */
export function xaBeX64EmitAllocFillPost(dstXloc: unknown, opHdr: unknown, valFillP: unknown, tmp0: unknown, tmp1: unknown, tmp2: unknown, tmp3: unknown, fillSlot: unknown, fillStageOff: unknown, st6: unknown): unknown {
  const lloopR = xaBeX64NewLbl(".Lalfill_", st6);
  const lloop = head(lloopR);
  const lfendR = xaBeX64NewLbl(".Lalfdn_", tail(lloopR));
  const lfend = head(lfendR);
  const st7 = (() => {
    const __th_1 = tail(lfendR);
    const __th_2 = xaBeX64Emit([2n, 1n, 5n, tmp0], __th_1);
    const __th_3 = xaBeX64Emit([2n, 2n, 5n, fillSlot], __th_2);
    const __th_4 = xaBeX64Emit([14n, 8n, 0n, 8n], __th_3);
    const __th_5 = xaBeX64Emit([1n, 9n, 0n], __th_4);
    const __th_6 = xaBeX64Emit([23n, 9n, 1n], __th_5);
    const __th_7 = xaBeX64Emit([0n, lloop], __th_6);
    const __th_8 = xaBeX64Emit([22n, 8n, 9n], __th_7);
    const __th_9 = xaBeX64Emit([5n, "ae", lfend], __th_8);
    const __th_10 = xaBeX64Emit([3n, 8n, 0n, 2n], __th_9);
    const __th_11 = xaBeX64Emit([11n, 8n, 8n], __th_10);
    const __th_12 = xaBeX64Emit([7n, lloop], __th_11);
    return xaBeX64Emit([0n, lfend], __th_12);
  })();
  if (((!al_truthy(valFillP)) ||
    (al_eq(xaAirVOpTag(opHdr), sym("imm-i")) &&
      (!(al_truthy(xaAirVHdrKindHasValP(al_mod(xaAirVOpArg1(opHdr), 256n)))))))) {
    return xaBeX64StoreGpr(dstXloc, 0n, st7);
  } else {
    return xaBeX64EmitAllocFillWb(dstXloc, opHdr, tmp1, tmp2, tmp3, fillStageOff, st7);
  }
}

/**
 * When the fill value is a heap val and the allocation is old-gen (rt_alloc_large) or arena-rooted,
 * walk the filled slots emitting rt_rem_slot write barriers to keep remembered sets sound.
 */
export function xaBeX64EmitAllocFillWb(dstXloc: unknown, opHdr: unknown, tmp1: unknown, tmp2: unknown, tmp3: unknown, fillStageOff: unknown, st7: unknown): unknown {
  const lwbR = xaBeX64NewLbl(".Lalwb_", st7);
  const lwb = head(lwbR);
  const lwbnR = xaBeX64NewLbl(".Lalwbn_", tail(lwbR));
  const lwbn = head(lwbnR);
  const lwbdnR = xaBeX64NewLbl(".Lalwbdn_", tail(lwbnR));
  const lwbdn = head(lwbdnR);
  const lskipR = xaBeX64NewLbl(".Lalwbsk_", tail(lwbdnR));
  const lskip = head(lskipR);
  const wbStart = (
    (al_eq(xaAirVOpTag(opHdr), sym("imm-i")) && (al_mod(xaAirVOpArg1(opHdr), 256n) === 104n))
      ? 16n
      : 8n
  );
  const st8 = (() => {
    const __th_1 = tail(lskipR);
    const __th_2 = xaBeX64Emit([1n, 11n, 2n], __th_1);
    const __th_3 = xaBeX64Emit([31n, 11n, 7n], __th_2);
    const __th_4 = xaBeX64Emit([5n, "e", lskip], __th_3);
    const __th_5 = xaBeX64Emit([10n, 11n, 7n], __th_4);
    const __th_6 = xaBeX64Emit([5n, "e", lskip], __th_5);
    const __th_7 = xaBeX64Emit([70n, 8n, 16n], __th_6);
    const __th_8 = xaBeX64Emit([1n, 11n, 0n], __th_7);
    const __th_9 = xaBeX64Emit([24n, 11n, 8n], __th_8);
    const __th_10 = xaBeX64Emit([70n, 8n, 32n], __th_9);
    const __th_11 = xaBeX64Emit([22n, 11n, 8n], __th_10);
    const __th_12 = xaBeX64Emit([5n, "ae", lwb], __th_11);
    const __th_13 = xaBeX64Emit([70n, 11n, 65496n], __th_12);
    const __th_14 = xaBeX64Emit([28n, 11n, 11n], __th_13);
    const __th_15 = xaBeX64Emit([5n, "ne", lwb], __th_14);
    const __th_16 = xaBeX64Emit([7n, lskip], __th_15);
    const __th_17 = xaBeX64Emit([0n, lwb], __th_16);
    const __th_18 = xaBeX64Emit([3n, 5n, tmp1, 0n], __th_17);
    const __th_19 = xaBeX64Emit([14n, 8n, 0n, wbStart], __th_18);
    const __th_20 = xaBeX64Emit([3n, 5n, tmp2, 8n], __th_19);
    const __th_21 = xaBeX64Emit([3n, 5n, tmp3, 9n], __th_20);
    const __th_22 = xaBeX64Emit([0n, lwbn], __th_21);
    const __th_23 = xaBeX64Emit([2n, 8n, 5n, tmp2], __th_22);
    const __th_24 = xaBeX64Emit([2n, 9n, 5n, tmp3], __th_23);
    const __th_25 = xaBeX64Emit([22n, 8n, 9n], __th_24);
    const __th_26 = xaBeX64Emit([5n, "ae", lwbdn], __th_25);
    const __th_27 = xaBeX64Emit([1n, 7n, 8n], __th_26);
    const __th_28 = xaBeX64Emit([2n, 6n, 5n, fillStageOff], __th_27);
    const __th_29 = xaBeX64Emit([9n, "rt_rem_slot"], __th_28);
    const __th_30 = xaBeX64Emit([2n, 8n, 5n, tmp2], __th_29);
    const __th_31 = xaBeX64Emit([11n, 8n, 8n], __th_30);
    const __th_32 = xaBeX64Emit([3n, 5n, tmp2, 8n], __th_31);
    const __th_33 = xaBeX64Emit([7n, lwbn], __th_32);
    const __th_34 = xaBeX64Emit([0n, lwbdn], __th_33);
    const __th_35 = xaBeX64Emit([2n, 0n, 5n, tmp1], __th_34);
    const __th_36 = xaBeX64Emit([0n, lskip], __th_35);
    const __th_37 = xaBeX64Emit([4n, 11n, 7n], __th_36);
    return xaBeX64Emit([3n, 5n, fillStageOff, 11n], __th_37);
  })();
  return xaBeX64StoreGpr(dstXloc, 0n, st8);
}

/** Populate a newly allocated closure's captured environment slots via rt_rem_slot write barriers. */
export function xaBeX64EmitFillCloEnv(envs: unknown, idx: unknown, fr: unknown, st: unknown): unknown {
  if ((envs === null)) {
    return st;
  } else {
    const cloOff = xaBeX64StageSlotOff(fr, 0n);
    const envOff = xaBeX64StageSlotOff(fr, al_wrap((idx + 1n)));
    const slotOff = al_wrap((36n + al_wrap((8n * idx))));
    return xaBeX64EmitFillCloEnv(tail(envs), al_wrap((idx + 1n)), fr, (() => {
      const __th_1 = st;
      const __th_2 = xaBeX64Emit([2n, 7n, 5n, cloOff], __th_1);
      const __th_3 = xaBeX64Emit([14n, 7n, 7n, slotOff], __th_2);
      const __th_4 = xaBeX64Emit([2n, 6n, 5n, envOff], __th_3);
      return xaBeX64Emit([9n, "rt_rem_slot"], __th_4);
    })());
  }
}

/** Store argument operands sequentially into GC-rooted staging slots before a safepoint call. */
export function xaBeX64StageArgsLoop(args: unknown, idx: unknown, baseSlot: unknown, locMap: unknown, vmap: unknown, fr: unknown, dataMap: unknown, st: unknown): unknown {
  if ((args === null)) {
    return st;
  } else {
    const off = xaBeX64GcSlotOff(al_wrap((baseSlot + idx)));
    return xaBeX64StageArgsLoop(tail(args), al_wrap((idx + 1n)), baseSlot, locMap, vmap, fr, dataMap, xaBeX64MoveOpToXloc(cons(sym("mem"), off), head(args), locMap, vmap, fr, null, dataMap, st));
  }
}

/** Stage arguments `a0..a{k-1}` in reverse GC-slot order so [argv_ptr + 8*j] is ascending! */
export function xaBeX64StageArgvLoop(args: unknown, j: unknown, argc: unknown, fr: unknown, locMap: unknown, vmap: unknown, dataMap: unknown, st: unknown): unknown {
  if ((args === null)) {
    return st;
  } else {
    const off = xaBeX64GcSlotOff(al_wrap((xaBeX64FrStageStart(fr) + al_wrap((al_wrap((argc - 1n)) - j)))));
    return xaBeX64StageArgvLoop(tail(args), al_wrap((j + 1n)), argc, fr, locMap, vmap, dataMap, xaBeX64MoveOpToXloc(cons(sym("mem"), off), head(args), locMap, vmap, fr, null, dataMap, st));
  }
}

/** Overwrite used GC staging slots with tagged nil (7) after a call so dead pointers are not retained. */
export function xaBeX64ScrubStageSlots(cnt: unknown, fr: unknown, st: unknown): unknown {
  if ((cnt <= 0n)) {
    return st;
  } else if ((cnt === 1n)) {
    return xaBeX64Emit([142n, 5n, xaBeX64StageSlotOff(fr, 0n), 7n], st);
  } else {
    const st1 = xaBeX64Emit([4n, 11n, 7n], st);
    return xaBeX64ScrubStageSlotsLoop(0n, cnt, fr, st1);
  }
}

/** Tail-recursive loop storing tagged nil (r11=7) into each staged GC slot. */
export function xaBeX64ScrubStageSlotsLoop(idx: unknown, cnt: unknown, fr: unknown, st: unknown): unknown {
  if ((idx >= cnt)) {
    return st;
  } else {
    const off = xaBeX64StageSlotOff(fr, idx);
    return xaBeX64ScrubStageSlotsLoop(al_wrap((idx + 1n)), cnt, fr, xaBeX64Emit([3n, 5n, off, 11n], st));
  }
}

/**
 * Lower h.clo.new: load static closure pointer (tag 4) when 0 captures, else stage captures,
 * allocate via rt_alloc_clo, fill env slots with write barriers, and scrub staging slots.
 */
export function xaBeX64EmitCloNew(dstXloc: unknown, args: unknown, fnLblMap: unknown, locMap: unknown, vmap: unknown, fr: unknown, dataMap: unknown, st: unknown): unknown {
  const fname = xaAirVCalleeName(args);
  const envs = tail(args);
  const nenv = xaListLen(envs);
  if ((nenv === 0n)) {
    const clbl = xaBeX64CloLbl(fname, fnLblMap);
    if ((clbl === null)) {
      throw new Error(("Unknown builtin closure: " + fname));
    } else {
      const rD = ((xaBeX64OpGprId(dstXloc) >= 0n) ? xaBeX64OpGprId(dstXloc) : 11n);
      const __th_1 = st;
      const __th_2 = xaBeX64Emit([15n, rD, clbl], __th_1);
      const __th_3 = xaBeX64Emit([11n, rD, 4n], __th_2);
      return xaBeX64StoreGpr(dstXloc, rD, __th_3);
    }
  } else {
    const flbl = xaBeX64FnLbl(fname, fnLblMap);
    const fh = ((fnLblMap === null) ? null : (fnLblMap.get(fname) ?? null));
    const arity = ((fh === null) ? 0n : nth(2n, fh));
    const cloOff = xaBeX64StageSlotOff(fr, 0n);
    const st1 = xaBeX64StageArgsLoop(envs, 1n, xaBeX64FrStageStart(fr), locMap, vmap, fr, dataMap, st);
    const __th_1 = (() => {
      const __th_1 = st1;
      const __th_2 = xaBeX64Emit([15n, 7n, flbl], __th_1);
      const __th_3 = xaBeX64Emit([4n, 6n, arity], __th_2);
      const __th_4 = xaBeX64Emit([4n, 2n, nenv], __th_3);
      const __th_5 = xaBeX64Emit([4n, 1n, 7n], __th_4);
      const __th_6 = xaBeX64Emit([9n, "rt_alloc_clo"], __th_5);
      return xaBeX64Emit([3n, 5n, cloOff, 0n], __th_6);
    })();
    const __th_2 = xaBeX64EmitFillCloEnv(envs, 0n, fr, __th_1);
    const __th_3 = xaBeX64LoadGpr(cons(sym("mem"), cloOff), 0n, __th_2);
    const __th_4 = xaBeX64ScrubStageSlots(al_wrap((1n + nenv)), fr, __th_3);
    return xaBeX64StoreGpr(dstXloc, 0n, __th_4);
  }
}

/** Direct fixed-arg call setup (a0..a5 -> rdi..r9, xmm0..xmm7, overflow -> gs:[512..]) */
export function xaBeX64SplitCallArgs(args: unknown, gidx: unknown, fidx: unknown, eidx: unknown, vmap: unknown, valtbl: unknown, locMap: unknown, regPairs: unknown, immRegs: unknown, extras: unknown): unknown {
  if ((args === null)) {
    if ((eidx > 1024n)) {
      throw new Error(("x64 call extra-args overflow: max 1024 qwords, got " + al_str(eidx)));
    } else {
      return [reverse(regPairs), reverse(immRegs), reverse(extras), eidx];
    }
  } else {
    const op = head(args);
    const tag = xaAirVOpTag(op);
    const oty = xaAirVOpType(op, valtbl);
    const rk = xaAirRaRepKind(xaAirRaNormRep(((oty === null) ? "val" : oty)));
    const fpOrSimd = (al_eq(rk, sym("fp")) || al_eq(rk, sym("simd")));
    const simdP = al_eq(rk, sym("simd"));
    const targs = ["rdi", "rsi", "rdx", "rcx", "r8", "r9"];
    const tfp = ["xmm0", "xmm1", "xmm2", "xmm3", "xmm4", "xmm5", "xmm6", "xmm7"];
    if (al_truthy(fpOrSimd)) {
      if (al_truthy(xaAirIntFpArgRegP(null, fidx))) {
        const dstReg = nth(fidx, tfp);
        if (al_eq(tag, sym("var"))) {
          const loc0 = (locMap.get(xaAirRaVmapGet(vmap, xaAirVOpArg1(op))) ?? null);
          const loc = (
            (al_truthy(simdP) && al_truthy(xaAirRaRawSlotP(loc0)))
              ? [sym("simd-slot"), nth(1n, loc0)]
              : loc0
          );
          return xaBeX64SplitCallArgs(tail(args), gidx, al_wrap((fidx + 1n)), eidx, vmap, valtbl, locMap, cons(cons(dstReg, loc), regPairs), immRegs, extras);
        } else {
          return xaBeX64SplitCallArgs(tail(args), gidx, al_wrap((fidx + 1n)), eidx, vmap, valtbl, locMap, regPairs, cons(cons(dstReg, op), immRegs), extras);
        }
      } else if ((!(al_truthy(xaBeX64ExtraArgSlotOkP(eidx, rk))))) {
        throw new Error(("x64 call extra-args overflow at slot " + al_str(eidx)));
      } else {
        return xaBeX64SplitCallArgs(tail(args), gidx, al_wrap((fidx + 1n)), al_wrap((eidx + (al_truthy(simdP) ? 2n : 1n))), vmap, valtbl, locMap, regPairs, immRegs, cons([eidx, rk, op], extras));
      }
    } else if ((gidx < 6n)) {
      const dstReg = nth(gidx, targs);
      if (al_eq(tag, sym("var"))) {
        const loc = (locMap.get(xaAirRaVmapGet(vmap, xaAirVOpArg1(op))) ?? null);
        return xaBeX64SplitCallArgs(tail(args), al_wrap((gidx + 1n)), fidx, eidx, vmap, valtbl, locMap, cons(cons(dstReg, loc), regPairs), immRegs, extras);
      } else {
        return xaBeX64SplitCallArgs(tail(args), al_wrap((gidx + 1n)), fidx, eidx, vmap, valtbl, locMap, regPairs, cons(cons(dstReg, op), immRegs), extras);
      }
    } else {
      if ((!(al_truthy(xaBeX64ExtraArgSlotOkP(eidx, sym("gpr")))))) {
        throw new Error(("x64 call extra-args overflow at slot " + al_str(eidx)));
      } else {
        return xaBeX64SplitCallArgs(tail(args), al_wrap((gidx + 1n)), fidx, al_wrap((eidx + 1n)), vmap, valtbl, locMap, regPairs, immRegs, cons([eidx, sym("gpr"), op], extras));
      }
    }
  }
}

/** Spill >6 GPR / >8 XMM call arguments into gs:[512..] and publish the qword count in gs:[200]. */
export function xaBeX64StoreExtraCallArgs(extras: unknown, nQwords: unknown, locMap: unknown, vmap: unknown, fr: unknown, dataMap: unknown, st: unknown): unknown {
  if ((extras === null)) {
    return st;
  } else {
    const __th_1 = st;
    const __th_2 = xaBeX64StoreExtraCallArgsLoop(extras, 0n, 0n, locMap, vmap, fr, dataMap, __th_1);
    return xaBeX64Emit([150n, 200n, nQwords], __th_2);
  }
}

/** Store each overflow call argument into its gs:[512 + 8*idx] slot without clobbering saved t0. */
export function xaBeX64StoreExtraCallArgsLoop(extras: unknown, t0: unknown, tmp0: unknown, locMap: unknown, vmap: unknown, fr: unknown, dataMap: unknown, st: unknown): unknown {
  if ((extras === null)) {
    return st;
  } else {
    const it = head(extras);
    const eidx = nth(0n, it);
    const rk = nth(1n, it);
    const _chk = (
      al_truthy(xaBeX64ExtraArgSlotOkP(eidx, rk))
        ? null
        : (() => { throw new Error(("x64 call extra-args overflow at slot " + al_str(eidx))); })()
    );
    const op = nth(2n, it);
    const off = al_wrap((512n + al_wrap((8n * eidx))));
    const st1 = (al_eq(rk, sym("simd")) ? (() => {
      const tx = xaBeX64PickXmmTemp(null);
      const tmp1 = xaBeX64FrTmp1(fr);
      const __th_1 = st;
      const __th_2 = xaBeX64Emit([98n, 5n, tmp1, tx], __th_1);
      const __th_3 = xaBeX64LoadOpXmm(op, tx, locMap, vmap, fr, dataMap, __th_2);
      const __th_4 = xaBeX64Emit([70n, 11n, 0n], __th_3);
      const __th_5 = xaBeX64Emit([98n, 11n, off, tx], __th_4);
      return xaBeX64Emit([97n, tx, 5n, tmp1], __th_5);
    })() : (al_eq(rk, sym("fp")) ? (() => {
      const vVarP = al_eq(xaAirVOpTag(op), sym("var"));
      const vxloc = (al_truthy(vVarP) ? xaBeX64VregLoc(xaAirVOpArg1(op), locMap, vmap, fr) : null);
      const vx = (al_truthy(vVarP) ? xaBeX64OpXmmId(vxloc) : -1n);
      if ((vx >= 0n)) {
        const __th_1 = st;
        const __th_2 = xaBeX64Emit([80n, 11n, vx], __th_1);
        return xaBeX64Emit([71n, off, 11n], __th_2);
      } else {
        const __th_1 = st;
        const __th_2 = xaBeX64LoadOpGpr(op, 11n, locMap, vmap, fr, null, dataMap, __th_1);
        return xaBeX64Emit([71n, off, 11n], __th_2);
      }
    })() : (() => {
      const vVarP = al_eq(xaAirVOpTag(op), sym("var"));
      const vg = (al_truthy(vVarP) ? xaBeX64OpGprId(xaBeX64VregLoc(xaAirVOpArg1(op), locMap, vmap, fr)) : -1n);
      if ((vg >= 0n)) {
        return xaBeX64Emit([71n, off, vg], st);
      } else {
        const imm32 = xaBeX64ConstI32IfOk(op, null, dataMap);
        if ((!(imm32 === null))) {
          return xaBeX64Emit([150n, off, imm32], st);
        } else {
          const __th_1 = st;
          const __th_2 = xaBeX64LoadOpGpr(op, 11n, locMap, vmap, fr, null, dataMap, __th_1);
          return xaBeX64Emit([71n, off, 11n], __th_2);
        }
      }
    })()));
    return xaBeX64StoreExtraCallArgsLoop(tail(extras), t0, tmp0, locMap, vmap, fr, dataMap, st1);
  }
}

/** Materialize immediate GPR and XMM call arguments after register-to-register parcopies complete. */
export function xaBeX64LoadImmCallArgs(immRegs: unknown, locMap: unknown, vmap: unknown, fr: unknown, dataMap: unknown, st: unknown): unknown {
  if ((immRegs === null)) {
    return st;
  } else {
    const it = head(immRegs);
    const rname = head(it);
    const op = tail(it);
    const gid = xaBeX64GprId(rname);
    if ((gid >= 0n)) {
      return xaBeX64LoadImmCallArgs(tail(immRegs), locMap, vmap, fr, dataMap, xaBeX64LoadConstReg(op, gid, null, dataMap, st));
    } else {
      const xid = xaBeX64XmmId(rname);
      return xaBeX64LoadImmCallArgs(tail(immRegs), locMap, vmap, fr, dataMap, xaBeX64LoadOpXmm(op, xid, locMap, vmap, fr, dataMap, st));
    }
  }
}

/**
 * Set up all arguments for a fixed-arity direct call: overflow args to gs:[512..],
 * cycle-free register parcopy into rdi..r9 / xmm0..xmm7, then immediate loads.
 */
export function xaBeX64EmitFixedArgsSetup(args: unknown, extraPairs: unknown, valtbl: unknown, locMap: unknown, vmap: unknown, fr: unknown, dataMap: unknown, st: unknown): unknown {
  const sp = xaBeX64SplitCallArgs(args, 0n, 0n, 0n, vmap, valtbl, locMap, null, null, null);
  const regPairs = xaAppendFast(nth(0n, sp), extraPairs);
  const immRegs = nth(1n, sp);
  const extras = nth(2n, sp);
  const nQwords = nth(3n, sp);
  const st1 = xaBeX64StoreExtraCallArgs(extras, nQwords, locMap, vmap, fr, dataMap, st);
  const movs = ((regPairs === null) ? null : xaBeX64ResolveParcopyFr(regPairs, fr));
  if ((pairp(movs) && al_eq(head(movs), sym("err")))) {
    throw new Error(("Call parcopy error: " + nth(1n, movs)));
  } else {
    const __th_1 = st1;
    const __th_2 = xaBeX64EmitParcopyMovs(movs, fr, __th_1);
    return xaBeX64LoadImmCallArgs(immRegs, locMap, vmap, fr, dataMap, __th_2);
  }
}

/**
 * Receive 1 or multiple return values into dsts
 * Map multi-value return index 0..3 to its x86-64 return GPR (rax, rdx, rcx, r8).
 */
export function xaBeX64MvRegForIdx(i: unknown): unknown {
  switch (i) {
    case 0n:
    {
      return "rax";
    }
    case 1n:
    {
      return "rdx";
    }
    case 2n:
    {
      return "rcx";
    }
    case 3n:
    {
      return "r8";
    }
    default:
    {
      return null;
    }
  }
}

/** Fill live excess multi-value destination slots with tagged nil when a callee returned a single value. */
export function xaBeX64EmitRecvFillNilXlocs(xlocs: unknown, lives: unknown, st: unknown): unknown {
  if (((xlocs === null) || (lives === null))) {
    return st;
  } else {
    return xaBeX64EmitRecvFillNilXlocs(tail(xlocs), tail(lives), (
      al_truthy(head(lives))
        ? xaBeX64StoreConstXloc(head(xlocs), [sym("imm-nil")], null, null, st)
        : st
    ));
  }
}

/** Build parallel-copy pairs moving secondary return values (rdx, rcx, r8) into live destinations. */
export function xaBeX64MvBuildParcopy123(rawLocs: unknown, lives: unknown, idx: unknown, acc: unknown): unknown {
  if (((rawLocs === null) || (lives === null) || (idx >= 4n))) {
    return reverse(acc);
  } else if (al_truthy(head(lives))) {
    return xaBeX64MvBuildParcopy123(tail(rawLocs), tail(lives), al_wrap((idx + 1n)), cons(cons(head(rawLocs), xaBeX64MvRegForIdx(idx)), acc));
  } else {
    return xaBeX64MvBuildParcopy123(tail(rawLocs), tail(lives), al_wrap((idx + 1n)), acc);
  }
}

/** Bounds-check multi-value return index >=4 against the 4-qword thread-context mv-roots area (TC 232..263). */
export function xaBeX64MvOffOkP(idx: unknown): unknown {
  return al_bool((al_wrap((232n + al_wrap((8n * al_wrap((idx - 4n)))))) < 264n));
}

/** Verify FP/SIMD return count fits within the 8 XMM return registers (xmm0..xmm7). */
export function xaBeX64FpRetCountOkP(n: unknown): unknown {
  return al_bool((n <= 8n));
}

/** Receive multi-value return slots 4..7 from gs:[232..256], clamping missing values to nil via mv-count. */
export function xaBeX64EmitRecvMvExtra4plus(xlocs: unknown, lives: unknown, idx: unknown, fr: unknown, st: unknown): unknown {
  if (((xlocs === null) || (lives === null))) {
    return st;
  } else if ((!al_truthy(xaBeX64MvOffOkP(idx)))) {
    throw new Error(("x64 MV recv overflow: mv-roots max 4 qwords (TC 232..263), got idx " + al_str(idx)));
  } else if ((!al_truthy(head(lives)))) {
    return xaBeX64EmitRecvMvExtra4plus(tail(xlocs), tail(lives), al_wrap((idx + 1n)), fr, st);
  } else {
    const xloc = head(xlocs);
    const tmp1 = xaBeX64FrTmp1(fr);
    const gsOff = al_wrap((232n + al_wrap((8n * al_wrap((idx - 4n))))));
    const lnilR = xaBeX64NewLbl(".Lmv4n_", st);
    const lnil = head(lnilR);
    const ldoneR = xaBeX64NewLbl(".Lmv4d_", tail(lnilR));
    const ldone = head(ldoneR);
    const st1 = (() => {
      const __th_1 = tail(ldoneR);
      const __th_2 = xaBeX64Emit([2n, 11n, 5n, tmp1], __th_1);
      const __th_3 = xaBeX64Emit([10n, 11n, idx], __th_2);
      return xaBeX64Emit([5n, "le", lnil], __th_3);
    })();
    const st2 = (
      al_eq(head(xloc), sym("gpr"))
        ? xaBeX64Emit([70n, tail(xloc), gsOff], st1)
        : (() => {
          const __th_1 = st1;
          const __th_2 = xaBeX64Emit([70n, 11n, gsOff], __th_1);
          return xaBeX64StoreGpr(xloc, 11n, __th_2);
        })()
    );
    const st3 = (() => {
      const __th_1 = st2;
      const __th_2 = xaBeX64Emit([7n, ldone], __th_1);
      const __th_3 = xaBeX64Emit([0n, lnil], __th_2);
      const __th_4 = xaBeX64StoreConstXloc(xloc, [sym("imm-nil")], null, null, __th_3);
      return xaBeX64Emit([0n, ldone], __th_4);
    })();
    return xaBeX64EmitRecvMvExtra4plus(tail(xlocs), tail(lives), al_wrap((idx + 1n)), fr, st3);
  }
}

/** Advance past the first n elements of a list (used to slice return destinations 4+). */
export function xaBeX64DropFirstN(xs: unknown, n: unknown): unknown {
  if (((xs === null) || (n <= 0n))) {
    return xs;
  } else {
    return xaBeX64DropFirstN(tail(xs), al_wrap((n - 1n)));
  }
}

/**
 * Cycle-free multi-value GPR receiver (shared by call return & catch handler entry!):
 * Expects raw RA locations (`ra-locs`), resolved x64 locations (`xlocs`), and `live-flags` (len >= 2).
 */
export function xaBeX64EmitMvGprRecvCore(raLocs: unknown, xlocs: unknown, liveFlags: unknown, fr: unknown, skipClearMarkerP: unknown, st: unknown): unknown {
  const n = xaListLen(xlocs);
  const lsngR = xaBeX64NewLbl(".Lmvsng_", st);
  const lsng = head(lsngR);
  const ldoneR = xaBeX64NewLbl(".Lmvdon_", tail(lsngR));
  const ldone = head(ldoneR);
  const xloc0 = head(xlocs);
  const live0 = head(liveFlags);
  const tmp0 = xaBeX64FrTmp0(fr);
  const tmp1 = xaBeX64FrTmp1(fr);
  const pairs123 = xaBeX64MvBuildParcopy123(tail(raLocs), tail(liveFlags), 1n, null);
  const movs123 = ((pairs123 === null) ? null : xaAirRaResolveParcopy(pairs123, "r11"));
  const st0 = tail(ldoneR);
  const st1 = (() => {
    const __th_1 = st0;
    const __th_2 = xaBeX64Emit([70n, 11n, 224n], __th_1);
    const __th_3 = xaBeX64Emit([22n, 11n, 4n], __th_2);
    const __th_4 = xaBeX64Emit([5n, "ne", lsng], __th_3);
    const __th_5 = xaBeX64Emit([3n, 5n, tmp0, 0n], __th_4);
    const __th_6 = xaBeX64Emit([70n, 11n, 216n], __th_5);
    const __th_7 = xaBeX64Emit([3n, 5n, tmp1, 11n], __th_6);
    const __th_8 = xaBeX64Emit([4n, 0n, 7n], __th_7);
    const __th_9 = xaBeX64Emit([10n, 11n, 1n], __th_8);
    return xaBeX64Emit([76n, "le", 2n, 0n], __th_9);
  })();
  const st2 = (
    (n >= 3n)
      ? (() => {
        const __th_1 = st1;
        const __th_2 = xaBeX64Emit([10n, 11n, 2n], __th_1);
        return xaBeX64Emit([76n, "le", 1n, 0n], __th_2);
      })()
      : st1
  );
  const st3 = (
    (n >= 4n)
      ? (() => {
        const __th_1 = st2;
        const __th_2 = xaBeX64Emit([10n, 11n, 3n], __th_1);
        return xaBeX64Emit([76n, "le", 8n, 0n], __th_2);
      })()
      : st2
  );
  const st4 = (
    (pairp(movs123) && al_eq(head(movs123), sym("err")))
      ? (() => { throw new Error(("MV recv parcopy error: " + nth(1n, movs123))); })()
      : xaBeX64EmitParcopyMovs(movs123, fr, st3)
  );
  const rest4 = xaBeX64DropFirstN(xlocs, 4n);
  const rest4L = xaBeX64DropFirstN(liveFlags, 4n);
  const st4b = xaBeX64EmitRecvMvExtra4plus(rest4, rest4L, 4n, fr, st4);
  const st4c = (
    al_truthy(live0)
      ? (() => {
        const __th_1 = st4b;
        const __th_2 = xaBeX64Emit([2n, 11n, 5n, tmp0], __th_1);
        return xaBeX64StoreGpr(xloc0, 11n, __th_2);
      })()
      : st4b
  );
  const st4d = (() => {
    const __th_1 = st4c;
    const __th_2 = xaBeX64Emit([7n, ldone], __th_1);
    return xaBeX64Emit([0n, lsng], __th_2);
  })();
  const st4e = (al_truthy(live0) ? xaBeX64StoreGpr(xloc0, 0n, st4d) : st4d);
  const st5 = (() => {
    const __th_1 = st4e;
    const __th_2 = xaBeX64EmitRecvFillNilXlocs(tail(xlocs), tail(liveFlags), __th_1);
    return xaBeX64Emit([0n, ldone], __th_2);
  })();
  if (al_truthy(skipClearMarkerP)) {
    return st5;
  } else {
    const __th_1 = st5;
    const __th_2 = xaBeX64Emit([4n, 11n, 0n], __th_1);
    return xaBeX64Emit([71n, 224n, 11n], __th_2);
  }
}

/** Check whether a named AIR vreg has a live RA interval (used to skip storing dead results). */
export function xaBeX64VnameLiveP(vname: unknown, vmap: unknown, liveM: unknown): unknown {
  const vid = xaAirRaVmapGet(vmap, vname);
  return ((!(vid === null)) ? xaBeX64LiveVidP(liveM, vid) : null);
}

/** Partition call return destinations into GPR return lanes and xmm0..xmm7 FP/SIMD parcopy pairs. */
export function xaBeX64SplitRecvDsts(dsts: unknown, locMap: unknown, vmap: unknown, fr: unknown, fidx: unknown, gprRa: unknown, gprXl: unknown, gprLive: unknown, fpPairs: unknown): unknown {
  if ((dsts === null)) {
    return [reverse(gprRa), reverse(gprXl), reverse(gprLive), reverse(fpPairs)];
  } else {
    const d = head(dsts);
    const dname = xaAirVDstName(d);
    const dty = xaAirVDstType(d);
    const rk = xaAirRaRepKind(xaAirRaNormRep(dty));
    const fpOrSimd = (al_eq(rk, sym("fp")) || al_eq(rk, sym("simd")));
    const vid = xaAirRaVmapGet(vmap, dname);
    const liveP = xaBeX64LiveVidP(xaBeX64FrLiveM(fr), vid);
    const loc0 = (locMap.get(vid) ?? null);
    const loc = (
      (al_eq(rk, sym("simd")) && al_truthy(xaAirRaRawSlotP(loc0)))
        ? [sym("simd-slot"), nth(1n, loc0)]
        : loc0
    );
    const tfp = ["xmm0", "xmm1", "xmm2", "xmm3", "xmm4", "xmm5", "xmm6", "xmm7"];
    if (al_truthy(fpOrSimd)) {
      if ((!(al_truthy(xaBeX64FpRetCountOkP(al_wrap((fidx + 1n))))))) {
        throw new Error(("x64 recv FP overflow: max 8 FP/SIMD return regs, got idx " + al_str(fidx)));
      } else {
        const np = (al_truthy(liveP) ? cons(cons(loc, nth(fidx, tfp)), fpPairs) : fpPairs);
        return xaBeX64SplitRecvDsts(tail(dsts), locMap, vmap, fr, al_wrap((fidx + 1n)), gprRa, gprXl, gprLive, np);
      }
    } else {
      return xaBeX64SplitRecvDsts(tail(dsts), locMap, vmap, fr, fidx, cons(loc, gprRa), cons(xaBeX64ResolveLoc(loc, fr), gprXl), cons(liveP, gprLive), fpPairs);
    }
  }
}

/** Lower single- or multi-value call return reception across both XMM and GPR/TC return lanes. */
export function xaBeX64EmitRecvResults(dsts: unknown, locMap: unknown, vmap: unknown, fr: unknown, st: unknown): unknown {
  if ((dsts === null)) {
    return st;
  } else {
    const sp = xaBeX64SplitRecvDsts(dsts, locMap, vmap, fr, 0n, null, null, null, null);
    const gprRa = nth(0n, sp);
    const gprXl = nth(1n, sp);
    const gprLive = nth(2n, sp);
    const fpPairs = nth(3n, sp);
    const fpMovs = ((fpPairs === null) ? null : xaBeX64ResolveParcopyFr(fpPairs, fr));
    const st1 = (
      (pairp(fpMovs) && al_eq(head(fpMovs), sym("err")))
        ? (() => { throw new Error(("Recv FP parcopy error: " + nth(1n, fpMovs))); })()
        : xaBeX64EmitParcopyMovs(fpMovs, fr, st)
    );
    const ng = xaListLen(gprXl);
    if ((ng === 0n)) {
      return st1;
    } else if ((ng === 1n)) {
      if (al_truthy(head(gprLive))) {
        return xaBeX64StoreGpr(head(gprXl), 0n, st1);
      } else {
        return st1;
      }
    } else {
      return xaBeX64EmitMvGprRecvCore(gprRa, gprXl, gprLive, fr, null, st1);
    }
  }
}

/** True when no destination in `dsts` has a use (operand of any instruction, terminator or edge copy). */
export function xaBeX64DstsUnusedP(dsts: unknown, useCntM: unknown): unknown {
  if ((dsts === null)) {
    return true;
  } else if ((!(xaBeX64UseCnt(useCntM, xaAirVDstName(head(dsts))) === null))) {
    return null;
  } else {
    return xaBeX64DstsUnusedP(tail(dsts), useCntM);
  }
}

/**
 * Destinations a call must receive: a multi-result call whose results after the first are never used receives only
 * its first result (no MV-marker pre-clear, check or nil fill); `xa-be-x64-mv-post-clear` then clears the marker.
 */
export function xaBeX64MvLiveDsts(dsts: unknown, useCntM: unknown): unknown {
  if ((pairp(dsts) && pairp(tail(dsts)) && al_truthy(xaBeX64DstsUnusedP(tail(dsts), useCntM)))) {
    return [head(dsts)];
  } else {
    return dsts;
  }
}

/**
 * After a call whose unused extra results were dropped, clear gs:[224] so no MV marker the callee published
 * outlives the call site (the same final marker state as the full MV receive sequence).
 */
export function xaBeX64MvPostClear(dsts: unknown, rdsts: unknown, st: unknown): unknown {
  if ((xaListLen(dsts) > xaListLen(rdsts))) {
    return xaBeX64Emit([150n, 224n, 0n], st);
  } else {
    return st;
  }
}

/**
 * Receive an `mv-exact` call's results (xa-air-l-exact-mv-loop): rax/rdx/rcx/r8 by one parallel copy, 4..7 from
 * gs:[232..256], no marker/count check or nil fill; then clear the marker as after any MV receive.
 */
export function xaBeX64EmitRecvExact(dsts: unknown, locMap: unknown, vmap: unknown, fr: unknown, st: unknown): unknown {
  const sp = xaBeX64SplitRecvDsts(dsts, locMap, vmap, fr, 0n, null, null, null, null);
  const gprRa = nth(0n, sp);
  const gprXl = nth(1n, sp);
  const gprLive = nth(2n, sp);
  const fpPairs = nth(3n, sp);
  const fpMovs = ((fpPairs === null) ? null : xaBeX64ResolveParcopyFr(fpPairs, fr));
  const st1 = (
    (pairp(fpMovs) && al_eq(head(fpMovs), sym("err")))
      ? (() => { throw new Error(("Recv FP parcopy error: " + nth(1n, fpMovs))); })()
      : xaBeX64EmitParcopyMovs(fpMovs, fr, st)
  );
  const pairs = xaBeX64MvBuildParcopy123(gprRa, gprLive, 0n, null);
  const movs = ((pairs === null) ? null : xaAirRaResolveParcopy(pairs, "r11"));
  const __th_1 = (
    (pairp(movs) && al_eq(head(movs), sym("err")))
      ? (() => { throw new Error(("MV exact recv parcopy error: " + nth(1n, movs))); })()
      : xaBeX64EmitParcopyMovs(movs, fr, st1)
  );
  const __th_2 = xaBeX64EmitRecvExact4plus(xaBeX64DropFirstN(gprXl, 4n), xaBeX64DropFirstN(gprLive, 4n), 4n, __th_1);
  return xaBeX64Emit([150n, 224n, 0n], __th_2);
}

/** Load exact-MV results 4..7 from the thread-context mv-roots area gs:[232..256] into their live destinations. */
export function xaBeX64EmitRecvExact4plus(xlocs: unknown, lives: unknown, idx: unknown, st: unknown): unknown {
  if (((xlocs === null) || (lives === null))) {
    return st;
  } else if ((!al_truthy(xaBeX64MvOffOkP(idx)))) {
    throw new Error(("x64 MV recv overflow: mv-roots max 4 qwords (TC 232..263), got idx " + al_str(idx)));
  } else if ((!al_truthy(head(lives)))) {
    return xaBeX64EmitRecvExact4plus(tail(xlocs), tail(lives), al_wrap((idx + 1n)), st);
  } else {
    const xloc = head(xlocs);
    const gsOff = al_wrap((232n + al_wrap((8n * al_wrap((idx - 4n))))));
    const st1 = (
      al_eq(head(xloc), sym("gpr"))
        ? xaBeX64Emit([70n, tail(xloc), gsOff], st)
        : (() => {
          const __th_1 = st;
          const __th_2 = xaBeX64Emit([70n, 11n, gsOff], __th_1);
          return xaBeX64StoreGpr(xloc, 11n, __th_2);
        })()
    );
    return xaBeX64EmitRecvExact4plus(tail(xlocs), tail(lives), al_wrap((idx + 1n)), st1);
  }
}

/** Return true when all closure-call arguments are GPR/val (eligible for the inline direct-call fast path). */
export function xaBeX64ArgsAllGprP(args: unknown, valtbl: unknown): unknown {
  if ((args === null)) {
    return true;
  } else {
    const oty = xaAirVOpType(head(args), valtbl);
    const rk = xaAirRaRepKind(xaAirRaNormRep(((oty === null) ? "val" : oty)));
    if ((al_eq(rk, sym("fp")) || al_eq(rk, sym("simd")))) {
      return null;
    } else {
      return xaBeX64ArgsAllGprP(tail(args), valtbl);
    }
  }
}

/**
 * Lower call.clo / h.mv.call: inline tag-4 + arity check with direct indirect call for <=6 GPR args,
 * falling back to GC-staged argv + rt_call_clo for variadic, mismatched, or multi-value calls.
 */
export function xaBeX64EmitCallClo(dsts: unknown, args: unknown, locMap: unknown, vmap: unknown, fr: unknown, valtbl: unknown, dataMap: unknown, st: unknown): unknown {
  const opClo = head(args);
  const cargs = tail(args);
  const argc = xaListLen(cargs);
  if (((argc <= 6n) && (xaListLen(dsts) <= 1n) && al_truthy(xaBeX64ArgsAllGprP(cargs, valtbl)))) {
    const lslowR = xaBeX64NewLbl(".Lccslw_", st);
    const lslow = head(lslowR);
    const ldoneR = xaBeX64NewLbl(".Lccdn_", tail(lslowR));
    const ldone = head(ldoneR);
    const st0 = tail(ldoneR);
    const st1 = (() => {
      const __th_1 = st0;
      const __th_2 = xaBeX64LoadOpGpr(opClo, 11n, locMap, vmap, fr, null, dataMap, __th_1);
      const __th_3 = xaBeX64Emit([31n, 11n, 7n], __th_2);
      const __th_4 = xaBeX64Emit([10n, 11n, 4n], __th_3);
      const __th_5 = xaBeX64Emit([5n, "ne", lslow], __th_4);
      const __th_6 = xaBeX64LoadOpGpr(opClo, 11n, locMap, vmap, fr, null, dataMap, __th_5);
      const __th_7 = xaBeX64Emit([2n, 11n, 11n, 12n], __th_6);
      const __th_8 = xaBeX64Emit([10n, 11n, argc], __th_7);
      return xaBeX64Emit([5n, "ne", lslow], __th_8);
    })();
    const cloPair = (
      al_eq(xaAirVOpTag(opClo), sym("var"))
        ? [cons("r10", (locMap.get(xaAirRaVmapGet(vmap, xaAirVOpArg1(opClo))) ?? null))]
        : null
    );
    const st2 = xaBeX64EmitFixedArgsSetup(cargs, cloPair, valtbl, locMap, vmap, fr, dataMap, st1);
    const st3 = (
      al_eq(xaAirVOpTag(opClo), sym("var"))
        ? st2
        : xaBeX64LoadOpGpr(opClo, 10n, locMap, vmap, fr, null, dataMap, st2)
    );
    const st4 = (() => {
      const __th_1 = st3;
      const __th_2 = xaBeX64Emit([2n, 11n, 10n, 4n], __th_1);
      const __th_3 = xaBeX64Emit([59n, 11n], __th_2);
      return xaBeX64Emit([0n, ldone], __th_3);
    })();
    const st5a = xaBeX64StageArgvLoop(cargs, 0n, argc, fr, locMap, vmap, dataMap, [cons([0n, lslow], nth(1n, st4)), nth(0n, st4), nth(2n, st4)]);
    const st5b = (() => {
      const __th_1 = st5a;
      const __th_2 = xaBeX64LoadOpGpr(opClo, 7n, locMap, vmap, fr, null, dataMap, __th_1);
      const __th_3 = xaBeX64Emit([4n, 6n, argc], __th_2);
      const __th_4 = xaBeX64Emit(((argc === 0n) ? [4n, 2n, 0n] : [14n, 2n, 5n, xaBeX64StageArgvOff(fr, argc)]), __th_3);
      const __th_5 = xaBeX64Emit([9n, "rt_call_clo"], __th_4);
      const __th_6 = xaBeX64ScrubStageSlots(argc, fr, __th_5);
      return xaBeX64Emit([7n, ldone], __th_6);
    })();
    const st5 = [nth(1n, st5b), nth(0n, st5b), nth(2n, st5b)];
    return xaBeX64EmitRecvResults(dsts, locMap, vmap, fr, st5);
  } else {
    const st0 = ((xaListLen(dsts) > 1n) ? xaBeX64Emit([150n, 224n, 0n], st) : st);
    const st1 = xaBeX64StageArgvLoop(cargs, 0n, argc, fr, locMap, vmap, dataMap, st0);
    const st2 = xaBeX64LoadOpGpr(opClo, 7n, locMap, vmap, fr, null, dataMap, st1);
    const __th_1 = (() => {
      const __th_1 = st2;
      const __th_2 = xaBeX64Emit([4n, 6n, argc], __th_1);
      const __th_3 = xaBeX64Emit(((argc === 0n) ? [4n, 2n, 0n] : [14n, 2n, 5n, xaBeX64StageArgvOff(fr, argc)]), __th_2);
      return xaBeX64Emit([9n, "rt_call_clo"], __th_3);
    })();
    const __th_2 = xaBeX64ScrubStageSlots(argc, fr, __th_1);
    return xaBeX64EmitRecvResults(dsts, locMap, vmap, fr, __th_2);
  }
}

/**
 * Nursery-window half of the inline TC-window probes: `ro >=u gs:[16]` (nursery-start) and `ro >=u gs:[65488]`
 * (arena-base) else jump to `lmiss`, then `cmp ro, r13` (the pinned nursery end) taking `j<last-cc> last-lbl`. Reads
 * only clean TC slots and clobbers r10 and RFLAGS.
 */
// local
function xaBeX64EmitNurseryWin(ro: unknown, lmiss: unknown, lastCc: unknown, lastLbl: unknown, st: unknown): unknown {
  const __th_1 = st;
  const __th_2 = xaBeX64Emit([70n, 10n, 16n], __th_1);
  const __th_3 = xaBeX64Emit([22n, ro, 10n], __th_2);
  const __th_4 = xaBeX64Emit([5n, "b", lmiss], __th_3);
  const __th_5 = xaBeX64Emit([70n, 10n, 65488n], __th_4);
  const __th_6 = xaBeX64Emit([22n, ro, 10n], __th_5);
  const __th_7 = xaBeX64Emit([5n, "b", lmiss], __th_6);
  const __th_8 = xaBeX64Emit([22n, ro, 13n], __th_7);
  return xaBeX64Emit([5n, lastCc, lastLbl], __th_8);
}

/**
 * Thread-local old-space half of the `rt_w1d_vec_writable` probe: jumps to `lno` unless no arena is active
 * (`gs:[65488] == 0`, `gs:[65496] == 0`), sandbox mode `gs:[320]` is 0 or 3 (`xa-try`), and `gs:[40] <=u ro <u gs:[56]`,
 * falling through when `ro` is writable old space. Clobbers r10 and RFLAGS only.
 */
// local
function xaBeX64EmitOldWin(ro: unknown, lno: unknown, st: unknown): unknown {
  const lr = xaBeX64NewLbl(".Lsbo_", st);
  const lok = head(lr);
  const __th_1 = tail(lr);
  const __th_2 = xaBeX64Emit([70n, 10n, 65488n], __th_1);
  const __th_3 = xaBeX64Emit([28n, 10n, 10n], __th_2);
  const __th_4 = xaBeX64Emit([5n, "ne", lno], __th_3);
  const __th_5 = xaBeX64Emit([70n, 10n, 65496n], __th_4);
  const __th_6 = xaBeX64Emit([28n, 10n, 10n], __th_5);
  const __th_7 = xaBeX64Emit([5n, "ne", lno], __th_6);
  const __th_8 = xaBeX64Emit([70n, 10n, 320n], __th_7);
  const __th_9 = xaBeX64Emit([28n, 10n, 10n], __th_8);
  const __th_10 = xaBeX64Emit([5n, "e", lok], __th_9);
  const __th_11 = xaBeX64Emit([10n, 10n, 3n], __th_10);
  const __th_12 = xaBeX64Emit([5n, "ne", lno], __th_11);
  const __th_13 = xaBeX64Emit([0n, lok], __th_12);
  const __th_14 = xaBeX64Emit([70n, 10n, 40n], __th_13);
  const __th_15 = xaBeX64Emit([22n, ro, 10n], __th_14);
  const __th_16 = xaBeX64Emit([5n, "b", lno], __th_15);
  const __th_17 = xaBeX64Emit([70n, 10n, 56n], __th_16);
  const __th_18 = xaBeX64Emit([22n, ro, 10n], __th_17);
  return xaBeX64Emit([5n, "ae", lno], __th_18);
}

/**
 * Lower call.rt using either GC-staged (argc, argv) for variadic runtime entries or fixed SysV setup.
 * Inline x86-64 fast path for `call.rt rt_w1d_in_nursery(obj) -> i64`: tests
 * `obj >=u gs:[16]` (nursery-start), `obj >=u gs:[65488]` (arena-base), and
 * `obj <u r13` (pinned heap limit == nursery-end) using only clean TC slots
 * (`xav-tc-clean-p`) and scratch regs r10/r11 (zero call, zero XMM/GPR spills).
 */
// local
function xaBeX64EmitInNursery(d0: unknown, opObj: unknown, locMap: unknown, vmap: unknown, fr: unknown, dataMap: unknown, st: unknown): unknown {
  const dloc = xaBeX64VregLoc(xaAirVDstName(d0), locMap, vmap, fr);
  const dg = xaBeX64OpGprId(dloc);
  const rd = ((dg >= 0n) ? dg : 11n);
  const lnoR = xaBeX64NewLbl(".Linn_", st);
  const lno = head(lnoR);
  const ldnR = xaBeX64NewLbl(".Lind_", tail(lnoR));
  const ldn = head(ldnR);
  const __th_1 = tail(ldnR);
  const __th_2 = xaBeX64LoadOpGpr(opObj, 11n, locMap, vmap, fr, null, dataMap, __th_1);
  const __th_3 = xaBeX64EmitNurseryWin(11n, lno, "ae", lno, __th_2);
  const __th_4 = xaBeX64Emit([4n, rd, 1n], __th_3);
  const __th_5 = xaBeX64Emit([7n, ldn], __th_4);
  const __th_6 = xaBeX64Emit([0n, lno], __th_5);
  const __th_7 = xaBeX64Emit([4n, rd, 0n], __th_6);
  const __th_8 = xaBeX64Emit([0n, ldn], __th_7);
  return xaBeX64StoreGpr(dloc, rd, __th_8);
}

/**
 * Inline x86-64 fast path for `call.rt rt_w1d_vec_writable(obj) -> i64`: accepts nursery
 * (`obj >=u gs:[16] && obj >=u gs:[65488] && obj <u r13`) OR thread-local old space
 * (`gs:[65488] == 0 && gs:[65496] == 0 && gs:[320] == 0 && gs:[40] <=u obj <u gs:[56]`).
 */
// local
function xaBeX64EmitVecWritable(d0: unknown, opObj: unknown, locMap: unknown, vmap: unknown, fr: unknown, dataMap: unknown, st: unknown): unknown {
  const dloc = xaBeX64VregLoc(xaAirVDstName(d0), locMap, vmap, fr);
  const dg = xaBeX64OpGprId(dloc);
  const rd = ((dg >= 0n) ? dg : 11n);
  const loldR = xaBeX64NewLbl(".Lvw_o_", st);
  const lold = head(loldR);
  const lnoR = xaBeX64NewLbl(".Lvw_n_", tail(loldR));
  const lno = head(lnoR);
  const ldnR = xaBeX64NewLbl(".Lvw_d_", tail(lnoR));
  const ldn = head(ldnR);
  const __th_1 = tail(ldnR);
  const __th_2 = xaBeX64LoadOpGpr(opObj, 11n, locMap, vmap, fr, null, dataMap, __th_1);
  const __th_3 = xaBeX64EmitNurseryWin(11n, lold, "ae", lold, __th_2);
  const __th_4 = xaBeX64Emit([4n, rd, 1n], __th_3);
  const __th_5 = xaBeX64Emit([7n, ldn], __th_4);
  const __th_6 = xaBeX64Emit([0n, lold], __th_5);
  const __th_7 = xaBeX64EmitOldWin(11n, lno, __th_6);
  const __th_8 = xaBeX64Emit([4n, rd, 1n], __th_7);
  const __th_9 = xaBeX64Emit([7n, ldn], __th_8);
  const __th_10 = xaBeX64Emit([0n, lno], __th_9);
  const __th_11 = xaBeX64Emit([4n, rd, 0n], __th_10);
  const __th_12 = xaBeX64Emit([0n, ldn], __th_11);
  return xaBeX64StoreGpr(dloc, rd, __th_12);
}

/**
 * Branch-fused form of the two probes above (`vw-p`: `rt_w1d_vec_writable`, else `rt_w1d_in_nursery`) for a
 * `br` on `w != 0`: jumps straight to the writable edge `wlbl` and the miss edge `nlbl` with no 0/1 result, `test` or
 * `jz`. A nursery hit takes one forward `jb wlbl` over the inline old-space half (which falls through to the writable
 * edge when `w-fall-p`); the in-nursery probe falls through on a hit instead. Kept inline so a frameless leaf never
 * needs a cold-section frame bridge. The object address is read from its own GPR when it has one (else loaded into
 * r11); only r10, r11 and RFLAGS are clobbered.
 */
export function xaBeX64EmitWrProbeBr(vwP: unknown, opObj: unknown, wlbl: unknown, nlbl: unknown, wFallP: unknown, locMap: unknown, vmap: unknown, fr: unknown, dataMap: unknown, st: unknown): unknown {
  const g = (
    al_eq(xaAirVOpTag(opObj), sym("var"))
      ? xaBeX64OpGprId(xaBeX64VregLoc(xaAirVOpArg1(opObj), locMap, vmap, fr))
      : -1n
  );
  const ro = (((g >= 0n) && (!(g === 4n)) && (!(g === 10n))) ? g : 11n);
  const st0 = ((ro === 11n) ? xaBeX64LoadOpGpr(opObj, 11n, locMap, vmap, fr, null, dataMap, st) : st);
  const loldR = (al_truthy(vwP) ? xaBeX64NewLbl(".Lvwo_", st0) : cons(nlbl, st0));
  const lold = head(loldR);
  const st1 = (
    al_truthy(vwP)
      ? (() => {
        const __th_1 = tail(loldR);
        const __th_2 = xaBeX64EmitNurseryWin(ro, lold, "b", wlbl, __th_1);
        const __th_3 = xaBeX64Emit([0n, lold], __th_2);
        return xaBeX64EmitOldWin(ro, nlbl, __th_3);
      })()
      : xaBeX64EmitNurseryWin(ro, nlbl, "ae", nlbl, tail(loldR))
  );
  if (al_truthy(wFallP)) {
    return st1;
  } else {
    return xaBeX64Emit([7n, wlbl], st1);
  }
}

export function xaBeX64EmitCallRt(dsts: unknown, args: unknown, locMap: unknown, vmap: unknown, fr: unknown, valtbl: unknown, dataMap: unknown, st: unknown): unknown {
  const rtName = xaAirVCalleeName(args);
  const cargs = tail(args);
  const varP = xaBeX64RtVariadicP(rtName);
  const st0 = ((xaListLen(dsts) > 1n) ? xaBeX64Emit([150n, 224n, 0n], st) : st);
  if ((al_equal(rtName, "rt_w1d_in_nursery") && (xaListLen(cargs) === 1n) && (xaListLen(dsts) === 1n))) {
    return xaBeX64EmitInNursery(head(dsts), head(cargs), locMap, vmap, fr, dataMap, st0);
  } else if ((al_equal(rtName, "rt_w1d_vec_writable") &&
    (xaListLen(cargs) === 1n) &&
    (xaListLen(dsts) === 1n))) {
    return xaBeX64EmitVecWritable(head(dsts), head(cargs), locMap, vmap, fr, dataMap, st0);
  } else if ((al_equal(rtName, "rt_w1d_hash_seed") && (cargs === null) && (xaListLen(dsts) === 1n))) {
    const dloc = xaBeX64VregLoc(xaAirVDstName(head(dsts)), locMap, vmap, fr);
    const dg = xaBeX64OpGprId(dloc);
    if ((dg >= 0n)) {
      return xaBeX64Emit([16n, dg, "rt_hash_seed"], st0);
    } else {
      const __th_1 = st0;
      const __th_2 = xaBeX64Emit([16n, 11n, "rt_hash_seed"], __th_1);
      return xaBeX64StoreGpr(dloc, 11n, __th_2);
    }
  } else if (al_truthy(varP)) {
    const argc = xaListLen(cargs);
    const st1 = xaBeX64StageArgvLoop(cargs, 0n, argc, fr, locMap, vmap, dataMap, st0);
    const __th_1 = (() => {
      const __th_1 = st1;
      const __th_2 = xaBeX64Emit([4n, 7n, argc], __th_1);
      const __th_3 = xaBeX64Emit(((argc === 0n) ? [4n, 6n, 0n] : [14n, 6n, 5n, xaBeX64StageArgvOff(fr, argc)]), __th_2);
      return xaBeX64Emit([9n, rtName], __th_3);
    })();
    const __th_2 = xaBeX64ScrubStageSlots(argc, fr, __th_1);
    return xaBeX64EmitRecvResults(dsts, locMap, vmap, fr, __th_2);
  } else {
    const st1 = (() => {
      const __th_1 = st0;
      const __th_2 = xaBeX64EmitFixedArgsSetup(cargs, null, valtbl, locMap, vmap, fr, dataMap, __th_1);
      return xaBeX64Emit([9n, rtName], __th_2);
    })();
    return xaBeX64EmitRecvResults(dsts, locMap, vmap, fr, st1);
  }
}

/** Count GPR and FP arguments for C-ABI call.ext / call.ext.raw, returning (cons ngpr nfp). */
export function xaBeX64CountCArgs(cargs: unknown, valtbl: unknown, ng: unknown, nf: unknown): unknown {
  if ((cargs === null)) {
    return cons(ng, nf);
  } else {
    const oty = xaAirVOpType(head(cargs), valtbl);
    const rk = xaAirRaRepKind(xaAirRaNormRep(((oty === null) ? "i64" : oty)));
    if (al_eq(rk, sym("fp"))) {
      return xaBeX64CountCArgs(tail(cargs), valtbl, ng, al_wrap((nf + 1n)));
    } else {
      return xaBeX64CountCArgs(tail(cargs), valtbl, al_wrap((ng + 1n)), nf);
    }
  }
}

/** Store the single raw C-ABI return value (rax or xmm0) into optional destination without touching gs:. */
export function xaBeX64EmitRecvCRet(dsts: unknown, locMap: unknown, vmap: unknown, fr: unknown, st: unknown): unknown {
  if ((dsts === null)) {
    return st;
  } else {
    const d0 = head(dsts);
    const dty = xaAirVDstType(d0);
    const xloc = xaBeX64VregLoc(xaAirVDstName(d0), locMap, vmap, fr);
    if ((al_equal(dty, "f64") || al_equal(dty, "f32"))) {
      return xaBeX64StoreXmm(xloc, 0n, fr, st);
    } else {
      return xaBeX64StoreGpr(xloc, 0n, st);
    }
  }
}

/** Classify outbound C-ABI arguments for x86-64 (SysV or Win64) into (idx class slot size) records. */
export function xaBeX64ClassifyCArgsLoop(cargs: unknown, valtbl: unknown, win64P: unknown, idx: unknown, gi: unknown, fi: unknown, so: unknown, acc: unknown): unknown {
  if ((cargs === null)) {
    return cons(reverse(acc), [gi, fi, so]);
  } else {
    const op = head(cargs);
    const oty = xaAirVOpType(op, valtbl);
    const rk = xaAirRaRepKind(xaAirRaNormRep(((oty === null) ? "i64" : oty)));
    const isFp = al_eq(rk, sym("fp"));
    if (al_truthy(win64P)) {
      if ((idx < 4n)) {
        return xaBeX64ClassifyCArgsLoop(tail(cargs), valtbl, true, al_wrap((idx + 1n)), (al_truthy(isFp) ? gi : al_wrap((gi + 1n))), (al_truthy(isFp) ? al_wrap((fi + 1n)) : fi), so, cons([idx, (al_truthy(isFp) ? "fpr" : "gpr"), idx, 8n, op, isFp], acc));
      } else {
        return xaBeX64ClassifyCArgsLoop(tail(cargs), valtbl, true, al_wrap((idx + 1n)), gi, fi, al_wrap((so + 8n)), cons([idx, "stack", so, 8n, op, isFp], acc));
      }
    } else if (al_truthy(isFp)) {
      if ((fi < 8n)) {
        return xaBeX64ClassifyCArgsLoop(tail(cargs), valtbl, null, al_wrap((idx + 1n)), gi, al_wrap((fi + 1n)), so, cons([idx, "fpr", fi, 8n, op, true], acc));
      } else {
        return xaBeX64ClassifyCArgsLoop(tail(cargs), valtbl, null, al_wrap((idx + 1n)), gi, fi, al_wrap((so + 8n)), cons([idx, "stack", so, 8n, op, true], acc));
      }
    } else if ((gi < 6n)) {
      return xaBeX64ClassifyCArgsLoop(tail(cargs), valtbl, null, al_wrap((idx + 1n)), al_wrap((gi + 1n)), fi, so, cons([idx, "gpr", gi, 8n, op, null], acc));
    } else {
      return xaBeX64ClassifyCArgsLoop(tail(cargs), valtbl, null, al_wrap((idx + 1n)), gi, fi, al_wrap((so + 8n)), cons([idx, "stack", so, 8n, op, null], acc));
    }
  }
}

/** Map x86-64 C-ABI GPR slot index to register name for SysV (rdi..r9) or Win64 (rcx,rdx,r8,r9). */
export function xaBeX64CGprName(slot: unknown, win64P: unknown): unknown {
  if (al_truthy(win64P)) {
    switch (slot) {
      case 0n:
      {
        return "rcx";
      }
      case 1n:
      {
        return "rdx";
      }
      case 2n:
      {
        return "r8";
      }
      default:
      {
        return "r9";
      }
    }
  } else {
    switch (slot) {
      case 0n:
      {
        return "rdi";
      }
      case 1n:
      {
        return "rsi";
      }
      case 2n:
      {
        return "rdx";
      }
      case 3n:
      {
        return "rcx";
      }
      case 4n:
      {
        return "r8";
      }
      default:
      {
        return "r9";
      }
    }
  }
}

/** Map Win64 GPR slot index 0..3 to hardware register number (rcx=1, rdx=2, r8=8, r9=9). */
export function xaBeX64Win64GprId(slot: unknown): unknown {
  switch (slot) {
    case 0n:
    {
      return 1n;
    }
    case 1n:
    {
      return 2n;
    }
    case 2n:
    {
      return 8n;
    }
    default:
    {
      return 9n;
    }
  }
}

/** Map FPR slot index 0..7 to XMM register name ("xmm0".."xmm7"). */
export function xaBeX64CFprName(slot: unknown): unknown {
  switch (slot) {
    case 0n:
    {
      return "xmm0";
    }
    case 1n:
    {
      return "xmm1";
    }
    case 2n:
    {
      return "xmm2";
    }
    case 3n:
    {
      return "xmm3";
    }
    case 4n:
    {
      return "xmm4";
    }
    case 5n:
    {
      return "xmm5";
    }
    case 6n:
    {
      return "xmm6";
    }
    default:
    {
      return "xmm7";
    }
  }
}

/** Store all stack-classified C-ABI arguments into [rsp + shadow-bytes + stack-off] before reg parcopy. */
export function xaBeX64StoreCStackArgs(items: unknown, shadowBytes: unknown, locMap: unknown, vmap: unknown, fr: unknown, dataMap: unknown, st: unknown): unknown {
  if ((items === null)) {
    return st;
  } else {
    const it = head(items);
    const cls = nth(1n, it);
    const slot = nth(2n, it);
    const op = nth(4n, it);
    const isFp = nth(5n, it);
    if ((!(al_equal(cls, "stack")))) {
      return xaBeX64StoreCStackArgs(tail(items), shadowBytes, locMap, vmap, fr, dataMap, st);
    } else {
      const dstOff = al_wrap((shadowBytes + slot));
      const st2 = (
        al_truthy(isFp)
          ? (
            al_eq(xaAirVOpTag(op), sym("var"))
              ? (() => {
                const xloc = xaBeX64VregLoc(xaAirVOpArg1(op), locMap, vmap, fr);
                if ((pairp(xloc) && al_eq(head(xloc), sym("xmm")))) {
                  return xaBeX64Emit([96n, 4n, dstOff, tail(xloc)], st);
                } else {
                  const s1 = xaBeX64Emit([2n, 11n, 5n, tail(xloc)], st);
                  return xaBeX64Emit([3n, 4n, dstOff, 11n], s1);
                }
              })()
              : (() => {
                const s1 = xaBeX64LoadOpGpr(op, 11n, locMap, vmap, fr, null, dataMap, st);
                return xaBeX64Emit([3n, 4n, dstOff, 11n], s1);
              })()
          )
          : (() => {
            const s1 = xaBeX64LoadOpGpr(op, 11n, locMap, vmap, fr, null, dataMap, st);
            return xaBeX64Emit([3n, 4n, dstOff, 11n], s1);
          })()
      );
      return xaBeX64StoreCStackArgs(tail(items), shadowBytes, locMap, vmap, fr, dataMap, st2);
    }
  }
}

/** Split register-classified C-ABI args into parallel-copy pairs and immediate loads. */
export function xaBeX64SplitCRegArgs(items: unknown, win64P: unknown, vmap: unknown, locMap: unknown, regPairs: unknown, immRegs: unknown): unknown {
  if ((items === null)) {
    return cons(reverse(regPairs), reverse(immRegs));
  } else {
    const it = head(items);
    const cls = nth(1n, it);
    const slot = nth(2n, it);
    const op = nth(4n, it);
    if (al_equal(cls, "stack")) {
      return xaBeX64SplitCRegArgs(tail(items), win64P, vmap, locMap, regPairs, immRegs);
    } else {
      const dname = (al_equal(cls, "fpr") ? xaBeX64CFprName(slot) : xaBeX64CGprName(slot, win64P));
      if (al_eq(xaAirVOpTag(op), sym("var"))) {
        const srcLoc = (locMap.get(xaAirRaVmapGet(vmap, xaAirVOpArg1(op))) ?? null);
        return xaBeX64SplitCRegArgs(tail(items), win64P, vmap, locMap, cons(cons(dname, srcLoc), regPairs), immRegs);
      } else {
        return xaBeX64SplitCRegArgs(tail(items), win64P, vmap, locMap, regPairs, cons(cons(dname, op), immRegs));
      }
    }
  }
}

/** Duplicate Win64 variadic float arguments in slots 0..3 into their matching GPR (rcx/rdx/r8/r9). */
export function xaBeX64Win64DupVarFloats(items: unknown, nfixed: unknown, st: unknown): unknown {
  if ((items === null)) {
    return st;
  } else {
    const it = head(items);
    const idx = nth(0n, it);
    const cls = nth(1n, it);
    const slot = nth(2n, it);
    if (((nfixed > 0n) && (idx >= nfixed) && al_equal(cls, "fpr") && (slot < 4n))) {
      return xaBeX64Win64DupVarFloats(tail(items), nfixed, xaBeX64Emit([80n, xaBeX64Win64GprId(slot), slot], st));
    } else {
      return xaBeX64Win64DupVarFloats(tail(items), nfixed, st);
    }
  }
}

/** Emit register C-ABI argument setup (parcopy + immediates + Win64 variadic float duplication). */
export function xaBeX64EmitCRegArgs(items: unknown, win64P: unknown, nfixed: unknown, locMap: unknown, vmap: unknown, fr: unknown, dataMap: unknown, st: unknown): unknown {
  const sp = xaBeX64SplitCRegArgs(items, win64P, vmap, locMap, null, null);
  const regPairs = head(sp);
  const immRegs = tail(sp);
  const movs = ((regPairs === null) ? null : xaBeX64ResolveParcopyFr(regPairs, fr));
  if ((pairp(movs) && al_eq(head(movs), sym("err")))) {
    throw new Error(("C-ABI call parcopy error: " + nth(1n, movs)));
  } else {
    const __th_1 = st;
    const __th_2 = xaBeX64EmitParcopyMovs(movs, fr, __th_1);
    const __th_3 = xaBeX64LoadImmCallArgs(immRegs, locMap, vmap, fr, dataMap, __th_2);
    return xaBeX64Win64DupVarFloats(items, nfixed, __th_3);
  }
}

/** Lower call.ext.raw for target descriptor td (SysV 0..16 args or Win64 0..16 args with 32B shadow space). */
export function xaBeX64EmitCallExtRawTd(dsts: unknown, args: unknown, locMap: unknown, vmap: unknown, fr: unknown, valtbl: unknown, dataMap: unknown, td: unknown, st: unknown): unknown {
  const cName = xaAirVCalleeName(args);
  const nfixed = xaAirVOpArg1(nth(1n, args));
  const cargs = tail(tail(args));
  const win64P = ((!(td === null)) ? xaTgtWin64AbiP(td) : null);
  const clsR = xaBeX64ClassifyCArgsLoop(cargs, valtbl, win64P, 0n, 0n, 0n, 0n, null);
  const items = head(clsR);
  const meta = tail(clsR);
  const ng = nth(0n, meta);
  const nf = nth(1n, meta);
  const spillBytes = nth(2n, meta);
  if ((xaListLen(cargs) > 16n)) {
    throw new Error(("x64 call.ext.raw exceeds 16-parameter FFI v2 limit: " + cName));
  } else if (((!al_truthy(win64P)) && (spillBytes === 0n))) {
    const st1 = xaBeX64EmitFixedArgsSetup(cargs, null, valtbl, locMap, vmap, fr, dataMap, st);
    const __th_1 = ((nfixed > 0n) ? xaBeX64Emit([4n, 0n, nf], st1) : st1);
    const __th_2 = xaBeX64Emit([9n, cName], __th_1);
    return xaBeX64EmitRecvCRet(dsts, locMap, vmap, fr, __th_2);
  } else {
    const shadowBytes = (al_truthy(win64P) ? 32n : 0n);
    const rawTot = al_wrap((shadowBytes + spillBytes));
    const tot = (((rawTot & 15n) === 0n) ? rawTot : al_wrap((rawTot + 8n)));
    const st1 = ((tot > 0n) ? xaBeX64Emit([12n, 4n, tot], st) : st);
    const st2 = xaBeX64StoreCStackArgs(items, shadowBytes, locMap, vmap, fr, dataMap, st1);
    const st3 = xaBeX64EmitCRegArgs(items, win64P, nfixed, locMap, vmap, fr, dataMap, st2);
    const st4 = (((!al_truthy(win64P)) && (nfixed > 0n)) ? xaBeX64Emit([4n, 0n, nf], st3) : st3);
    const st5 = xaBeX64Emit([9n, cName], st4);
    const st6 = ((tot > 0n) ? xaBeX64Emit([11n, 4n, tot], st5) : st5);
    return xaBeX64EmitRecvCRet(dsts, locMap, vmap, fr, st6);
  }
}

/** Lower call.ext.raw: pure SysV C-ABI call with zero gs:, hp/hl, or TC[70056] access. */
export function xaBeX64EmitCallExtRaw(dsts: unknown, args: unknown, locMap: unknown, vmap: unknown, fr: unknown, valtbl: unknown, dataMap: unknown, st: unknown): unknown {
  return xaBeX64EmitCallExtRawTd(dsts, args, locMap, vmap, fr, valtbl, dataMap, null, st);
}

/**
 * Emit pre-call host gs: swap for SysV call.ext (saving Alien TC at [rsp+fp-off+16] and skipping when host gs is 0
 * under standalone --out-obj via [rsp+fp-off+24]); uses wrgsbase when available or clobber-safe arch_prctl otherwise.
 */
// local
function xaBeX64EmitExtGsPre(fpOff: unknown, zeroSkipP: unknown, lpre: unknown, lcall: unknown, st: unknown): unknown {
  const __th_1 = st;
  const __th_2 = xaBeX64Emit([70n, 11n, 0n], __th_1);
  const __th_3 = xaBeX64Emit([3n, 4n, al_wrap((fpOff + 16n)), 11n], __th_2);
  const __th_4 = xaBeX64Emit([70n, 10n, 70032n], __th_3);
  const __th_5 = xaBeX64EmitIf(zeroSkipP, [3n, 4n, al_wrap((fpOff + 24n)), 10n], __th_4);
  const __th_6 = xaBeX64EmitIf(zeroSkipP, [28n, 10n, 10n], __th_5);
  const __th_7 = xaBeX64EmitIf(zeroSkipP, [5n, "e", lcall], __th_6);
  const __th_8 = xaBeX64Emit([16n, 11n, "rt_has_fsgsbase"], __th_7);
  const __th_9 = xaBeX64Emit([10n, 11n, 0n], __th_8);
  const __th_10 = xaBeX64Emit([5n, "e", lpre], __th_9);
  const __th_11 = xaBeX64Emit([178n, 10n], __th_10);
  const __th_12 = xaBeX64Emit([7n, lcall], __th_11);
  const __th_13 = xaBeX64Emit([0n, lpre], __th_12);
  const __th_14 = xaBeX64Emit([18n, 7n], __th_13);
  const __th_15 = xaBeX64Emit([18n, 6n], __th_14);
  const __th_16 = xaBeX64Emit([18n, 1n], __th_15);
  const __th_17 = xaBeX64Emit([18n, 2n], __th_16);
  const __th_18 = xaBeX64Emit([4n, 0n, 158n], __th_17);
  const __th_19 = xaBeX64Emit([4n, 7n, 4097n], __th_18);
  const __th_20 = xaBeX64Emit([1n, 6n, 10n], __th_19);
  const __th_21 = xaBeX64Emit([53n], __th_20);
  const __th_22 = xaBeX64Emit([19n, 2n], __th_21);
  const __th_23 = xaBeX64Emit([19n, 1n], __th_22);
  const __th_24 = xaBeX64Emit([19n, 6n], __th_23);
  const __th_25 = xaBeX64Emit([19n, 7n], __th_24);
  return xaBeX64Emit([0n, lcall], __th_25);
}

/**
 * Emit post-call Alien gs: restore from [rsp+fp-off+16] (skipping when [rsp+fp-off+24] is 0 under standalone --out-obj),
 * preserving return rax and xmm0 across wrgsbase or arch_prctl.
 */
// local
function xaBeX64EmitExtGsPost(fpOff: unknown, zeroSkipP: unknown, lpost: unknown, ldone: unknown, st: unknown): unknown {
  const __th_1 = st;
  const __th_2 = xaBeX64EmitIf(zeroSkipP, [2n, 10n, 4n, al_wrap((fpOff + 24n))], __th_1);
  const __th_3 = xaBeX64EmitIf(zeroSkipP, [28n, 10n, 10n], __th_2);
  const __th_4 = xaBeX64EmitIf(zeroSkipP, [5n, "e", ldone], __th_3);
  const __th_5 = xaBeX64Emit([2n, 10n, 4n, al_wrap((fpOff + 16n))], __th_4);
  const __th_6 = xaBeX64Emit([16n, 11n, "rt_has_fsgsbase"], __th_5);
  const __th_7 = xaBeX64Emit([10n, 11n, 0n], __th_6);
  const __th_8 = xaBeX64Emit([5n, "e", lpost], __th_7);
  const __th_9 = xaBeX64Emit([178n, 10n], __th_8);
  const __th_10 = xaBeX64Emit([7n, ldone], __th_9);
  const __th_11 = xaBeX64Emit([0n, lpost], __th_10);
  const __th_12 = xaBeX64Emit([3n, 4n, al_wrap((fpOff + 24n)), 0n], __th_11);
  const __th_13 = xaBeX64Emit([4n, 0n, 158n], __th_12);
  const __th_14 = xaBeX64Emit([4n, 7n, 4097n], __th_13);
  const __th_15 = xaBeX64Emit([1n, 6n, 10n], __th_14);
  const __th_16 = xaBeX64Emit([53n], __th_15);
  const __th_17 = xaBeX64Emit([2n, 0n, 4n, al_wrap((fpOff + 24n))], __th_16);
  return xaBeX64Emit([0n, ldone], __th_17);
}

/**
 * Lower call.ext for target descriptor td: combined 16B frame (shadow + stack args + FP-segment node),
 * bypassing gs: save/restore under tc-r15 (Win64 and Android x86-64). Standalone --out-obj SysV skips both swaps
 * while the startup host gs: (TC[70032]) is 0 and swaps whenever it is non-zero, matching xa-be-x64-emit-call-ext.
 */
export function xaBeX64EmitCallExtTd(dsts: unknown, args: unknown, locMap: unknown, vmap: unknown, fr: unknown, valtbl: unknown, dataMap: unknown, td: unknown, st: unknown): unknown {
  const cName = xaAirVCalleeName(args);
  const nfixed = xaAirVOpArg1(nth(1n, args));
  const cargs = tail(tail(args));
  const win64P = ((!(td === null)) ? xaTgtWin64AbiP(td) : null);
  const tcR15P = ((!(td === null)) ? xaTgtTcR15P(td) : null);
  const clsR = xaBeX64ClassifyCArgsLoop(cargs, valtbl, win64P, 0n, 0n, 0n, 0n, null);
  const items = head(clsR);
  const meta = tail(clsR);
  const nf = nth(1n, meta);
  const spillBytes = nth(2n, meta);
  const cmod = nth(2n, st);
  const libP = ((!(cmod === null)) ? xaCmodLibModeP(cmod) : null);
  const outObjP = ((!(cmod === null)) ? xaCmodOutObjP(cmod) : null);
  const swapGsP = (al_truthy((al_truthy(libP) ? libP : outObjP)) ? al_bool((!al_truthy(tcR15P))) : null);
  const zeroSkipP = (al_truthy(swapGsP) ? al_bool((!al_truthy(libP))) : null);
  if ((xaListLen(cargs) > 16n)) {
    throw new Error(("x64 call.ext exceeds 16-parameter FFI v2 limit: " + cName));
  } else if (((!al_truthy(win64P)) && (!al_truthy(tcR15P)) && (spillBytes === 0n))) {
    return xaBeX64EmitCallExt(dsts, args, locMap, vmap, fr, valtbl, dataMap, st);
  } else {
    const shadowBytes = (al_truthy(win64P) ? 32n : 0n);
    const fpOff = al_wrap((shadowBytes + spillBytes));
    const fpSegBytes = (al_truthy(swapGsP) ? 32n : 16n);
    const rawTot = al_wrap((fpOff + fpSegBytes));
    const tot = (((rawTot & 15n) === 0n) ? rawTot : al_wrap((rawTot + 8n)));
    const st1 = xaBeX64Emit([12n, 4n, tot], st);
    const st2 = xaBeX64StoreCStackArgs(items, shadowBytes, locMap, vmap, fr, dataMap, st1);
    const st3 = xaBeX64EmitCRegArgs(items, win64P, nfixed, locMap, vmap, fr, dataMap, st2);
    if (al_truthy(swapGsP)) {
      const lpreR = xaBeX64NewLbl(".Lext_prctl_pre_", st3);
      const lpre = head(lpreR);
      const lcallR = xaBeX64NewLbl(".Lext_call_", tail(lpreR));
      const lcall = head(lcallR);
      const lpostR = xaBeX64NewLbl(".Lext_prctl_post_", tail(lcallR));
      const lpost = head(lpostR);
      const ldoneR = xaBeX64NewLbl(".Lext_done_", tail(lpostR));
      const ldone = head(ldoneR);
      const st4 = (() => {
        const __th_1 = tail(ldoneR);
        const __th_2 = xaBeX64Emit([70n, 11n, 70056n], __th_1);
        const __th_3 = xaBeX64Emit([3n, 4n, fpOff, 11n], __th_2);
        const __th_4 = xaBeX64Emit([3n, 4n, al_wrap((fpOff + 8n)), 5n], __th_3);
        const __th_5 = xaBeX64Emit([14n, 11n, 4n, fpOff], __th_4);
        const __th_6 = xaBeX64Emit([71n, 70056n, 11n], __th_5);
        const __th_7 = xaBeX64Emit([71n, 70016n, 12n], __th_6);
        const __th_8 = xaBeX64Emit([71n, 70024n, 13n], __th_7);
        return xaBeX64EmitExtGsPre(fpOff, zeroSkipP, lpre, lcall, __th_8);
      })();
      const st5 = ((nfixed > 0n) ? xaBeX64Emit([4n, 0n, nf], st4) : st4);
      const st6 = (() => {
        const __th_1 = st5;
        const __th_2 = xaBeX64Emit([9n, cName], __th_1);
        const __th_3 = xaBeX64EmitExtGsPost(fpOff, zeroSkipP, lpost, ldone, __th_2);
        const __th_4 = xaBeX64Emit([70n, 12n, 70016n], __th_3);
        const __th_5 = xaBeX64Emit([70n, 13n, 70024n], __th_4);
        const __th_6 = xaBeX64Emit([2n, 11n, 4n, fpOff], __th_5);
        const __th_7 = xaBeX64Emit([71n, 70056n, 11n], __th_6);
        return xaBeX64Emit([11n, 4n, tot], __th_7);
      })();
      return xaBeX64EmitRecvCRet(dsts, locMap, vmap, fr, st6);
    } else {
      const st4 = (() => {
        const __th_1 = st3;
        const __th_2 = xaBeX64Emit([70n, 11n, 70056n], __th_1);
        const __th_3 = xaBeX64Emit([3n, 4n, fpOff, 11n], __th_2);
        const __th_4 = xaBeX64Emit([3n, 4n, al_wrap((fpOff + 8n)), 5n], __th_3);
        const __th_5 = xaBeX64Emit([14n, 11n, 4n, fpOff], __th_4);
        const __th_6 = xaBeX64Emit([71n, 70056n, 11n], __th_5);
        const __th_7 = xaBeX64Emit([71n, 70016n, 12n], __th_6);
        return xaBeX64Emit([71n, 70024n, 13n], __th_7);
      })();
      const st5 = (((!al_truthy(win64P)) && (nfixed > 0n)) ? xaBeX64Emit([4n, 0n, nf], st4) : st4);
      const st6 = (() => {
        const __th_1 = st5;
        const __th_2 = xaBeX64Emit([9n, cName], __th_1);
        const __th_3 = xaBeX64Emit([70n, 12n, 70016n], __th_2);
        const __th_4 = xaBeX64Emit([70n, 13n, 70024n], __th_3);
        const __th_5 = xaBeX64Emit([2n, 11n, 4n, fpOff], __th_4);
        const __th_6 = xaBeX64Emit([71n, 70056n, 11n], __th_5);
        return xaBeX64Emit([11n, 4n, tot], __th_6);
      })();
      return xaBeX64EmitRecvCRet(dsts, locMap, vmap, fr, st6);
    }
  }
}

/**
 * Lower call.ext: flush hp/hl, chain FP-segment node on stack into TC[70056], swap host gs: in --out-obj/--lib mode,
 * call external C symbol with SysV 16B alignment, then restore gs:, hp/hl, and TC[70056]. A standalone --out-obj
 * skips both swaps while the host gs saved at startup (TC[70032]) is 0, the glibc default: C code that never set gs
 * does not read it, and the two wrgsbase (or arch_prctl syscalls) would otherwise cost every call 35 to 500 ns.
 */
export function xaBeX64EmitCallExt(dsts: unknown, args: unknown, locMap: unknown, vmap: unknown, fr: unknown, valtbl: unknown, dataMap: unknown, st: unknown): unknown {
  const cName = xaAirVCalleeName(args);
  const nfixed = xaAirVOpArg1(nth(1n, args));
  const cargs = tail(tail(args));
  const cnts = xaBeX64CountCArgs(cargs, valtbl, 0n, 0n);
  const ng = head(cnts);
  const nf = tail(cnts);
  const cmod = nth(2n, st);
  const libP = ((!(cmod === null)) ? xaCmodLibModeP(cmod) : null);
  const swapGsP = (al_truthy(libP) ? libP : ((!(cmod === null)) ? xaCmodOutObjP(cmod) : null));
  const zeroSkipP = (al_truthy(swapGsP) ? al_bool((!al_truthy(libP))) : null);
  if (((ng > 6n) || (nf > 8n))) {
    throw new Error(("x64 call.ext exceeds v1 register-only C-ABI limit (max 6 GPR, 8 FPR): " + cName));
  } else {
    const st1 = xaBeX64EmitFixedArgsSetup(cargs, null, valtbl, locMap, vmap, fr, dataMap, st);
    if (al_truthy(swapGsP)) {
      const lpreR = xaBeX64NewLbl(".Lext_prctl_pre_", st1);
      const lpre = head(lpreR);
      const lcallR = xaBeX64NewLbl(".Lext_call_", tail(lpreR));
      const lcall = head(lcallR);
      const lpostR = xaBeX64NewLbl(".Lext_prctl_post_", tail(lcallR));
      const lpost = head(lpostR);
      const ldoneR = xaBeX64NewLbl(".Lext_done_", tail(lpostR));
      const ldone = head(ldoneR);
      const st2 = (() => {
        const __th_1 = tail(ldoneR);
        const __th_2 = xaBeX64Emit([12n, 4n, 32n], __th_1);
        const __th_3 = xaBeX64Emit([70n, 11n, 70056n], __th_2);
        const __th_4 = xaBeX64Emit([3n, 4n, 0n, 11n], __th_3);
        const __th_5 = xaBeX64Emit([3n, 4n, 8n, 5n], __th_4);
        const __th_6 = xaBeX64Emit([71n, 70056n, 4n], __th_5);
        const __th_7 = xaBeX64Emit([71n, 70016n, 12n], __th_6);
        const __th_8 = xaBeX64Emit([71n, 70024n, 13n], __th_7);
        return xaBeX64EmitExtGsPre(0n, zeroSkipP, lpre, lcall, __th_8);
      })();
      const st3 = ((nfixed > 0n) ? xaBeX64Emit([4n, 0n, nf], st2) : st2);
      const st4 = (() => {
        const __th_1 = st3;
        const __th_2 = xaBeX64Emit([9n, cName], __th_1);
        const __th_3 = xaBeX64EmitExtGsPost(0n, zeroSkipP, lpost, ldone, __th_2);
        const __th_4 = xaBeX64Emit([70n, 12n, 70016n], __th_3);
        const __th_5 = xaBeX64Emit([70n, 13n, 70024n], __th_4);
        const __th_6 = xaBeX64Emit([2n, 11n, 4n, 0n], __th_5);
        const __th_7 = xaBeX64Emit([71n, 70056n, 11n], __th_6);
        return xaBeX64Emit([11n, 4n, 32n], __th_7);
      })();
      return xaBeX64EmitRecvCRet(dsts, locMap, vmap, fr, st4);
    } else {
      const st2 = (() => {
        const __th_1 = st1;
        const __th_2 = xaBeX64Emit([12n, 4n, 16n], __th_1);
        const __th_3 = xaBeX64Emit([70n, 11n, 70056n], __th_2);
        const __th_4 = xaBeX64Emit([3n, 4n, 0n, 11n], __th_3);
        const __th_5 = xaBeX64Emit([3n, 4n, 8n, 5n], __th_4);
        const __th_6 = xaBeX64Emit([71n, 70056n, 4n], __th_5);
        const __th_7 = xaBeX64Emit([71n, 70016n, 12n], __th_6);
        return xaBeX64Emit([71n, 70024n, 13n], __th_7);
      })();
      const st3 = ((nfixed > 0n) ? xaBeX64Emit([4n, 0n, nf], st2) : st2);
      const st4 = (() => {
        const __th_1 = st3;
        const __th_2 = xaBeX64Emit([9n, cName], __th_1);
        const __th_3 = xaBeX64Emit([70n, 12n, 70016n], __th_2);
        const __th_4 = xaBeX64Emit([70n, 13n, 70024n], __th_3);
        const __th_5 = xaBeX64Emit([2n, 11n, 4n, 0n], __th_4);
        const __th_6 = xaBeX64Emit([71n, 70056n, 11n], __th_5);
        return xaBeX64Emit([11n, 4n, 16n], __th_6);
      })();
      return xaBeX64EmitRecvCRet(dsts, locMap, vmap, fr, st4);
    }
  }
}

/**
 * `l.fmin` / `l.fmax` (exact `(a < b) ? a : b` / `(a > b) ? a : b`, the branchless f64 select the AIR-L pass
 * xa-air-opt-l-fminmax-fn fuses) as scalar `minsd` / `maxsd` (MIR 184 / 185) with `a` in the destination: SSE2
 * returns the second operand on NaN and on equal (signed-zero) operands, which is that select bit-for-bit. Not
 * commutative, so a `b` living in the destination register goes through a temp (xa-be-x64-emit-xmm-binop-ex).
 */
export function xaBeX64EmitFminmax(opstr: unknown, d0Xloc: unknown, args: unknown, locMap: unknown, vmap: unknown, fr: unknown, dataMap: unknown, st: unknown): unknown {
  return xaBeX64EmitXmmBinopEx(
    (al_equal(opstr, "l.fmin") ? 184n : 185n),
    d0Xloc,
    nth(0n, args),
    nth(1n, args),
    locMap,
    vmap,
    fr,
    dataMap,
    st,
    "f64",
    null,
    null
  );
}

