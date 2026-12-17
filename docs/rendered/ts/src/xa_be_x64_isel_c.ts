// [Alien pure view (ts) | 107 fns, 0 structs | 0 effectful]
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
      (al_truthy(xaBeX64WideParamsP(xaAirInstDsts(ins))) ||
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
  const mty = (al_truthy(hasTy) ? al_str(xaAirVOpArg1(head(args))) : (pairp(dsts) ? al_str(xaAirVParamType(head(dsts))) : "i64"));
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
  const d0Ty = (al_truthy(hasD0) ? xaAirVParamType(d0) : "val");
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
  const n = xaKvUint(
    sname,
    " read:0 write:1 open:2 close:3 stat:4 fstat:5 lstat:6 poll:7 lseek:8 mmap:9 mprotect:10 munmap:11 madvise:28 mlock:149 brk:12 rt_sigaction:13 ioctl:16 pread64:17 pwrite64:18 pipe:22 sched_yield:24 dup:32 dup2:33 nanosleep:35 getpid:39 socket:41 connect:42 accept:43 sendto:44 recvfrom:45 shutdown:48 bind:49 listen:50 setsockopt:54 getsockopt:55 clone:56 fork:57 execve:59 exit:60 wait4:61 kill:62 fcntl:72 flock:73 fsync:74 fdatasync:75 io_uring_setup:425 io_uring_enter:426 ftruncate:77 fallocate:285 getcwd:79 chdir:80 rename:82 mkdir:83 rmdir:84 unlink:87 readlink:89 chmod:90 fchmod:91 umask:95 getrlimit:97 getuid:102 getgid:104 geteuid:107 getegid:108 setpgid:109 waitid:247 getppid:110 prctl:157 arch_prctl:158 gettid:186 futex:202 getdents64:217 clock_gettime:228 exit_group:231 openat:257 mkdirat:258 newfstatat:262 unlinkat:263 renameat:264 readlinkat:267 fchmodat:268 ppoll:271 accept4:288 dup3:292 pipe2:293 prlimit64:302 renameat2:316 seccomp:317 getrandom:318 statx:332 close_range:436 "
  );
  if ((n < 0n)) {
    return null;
  } else {
    return n;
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
      const dx = xaBeX64OpXmmId(d0Xloc);
      if (((!(al_equal(bits, 0n))) && mapp(dataMap) && dataMap.has(sym("xa-leaf-clone-ctx")))) {
        const __th_1 = st;
        const __th_2 = xaBeX64Emit([4n, 11n, bits], __th_1);
        return xaBeX64Emit([79n, dx, 11n], __th_2);
      } else {
        return xaBeX64EmitF64BitsXmm(bits, dx, st);
      }
    } else if ((al_equal(dty, "f32") && al_eq(xaAirVOpTag(srcOp), sym("imm-f")))) {
      const dx = xaBeX64OpXmmId(d0Xloc);
      const tx = ((dx >= 0n) ? dx : xaBeX64PickXmmTemp(fr, null));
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
    const tx = xaBeX64PickXmmTemp(fr, null);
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
    const tx = ((dx >= 0n) ? dx : xaBeX64PickXmmTemp(fr, null));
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
    const tx = ((dx >= 0n) ? dx : xaBeX64PickXmmTemp(fr, null));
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
    const tx = ((dx >= 0n) ? dx : xaBeX64PickXmmTemp(fr, null));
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
    return xaBeX64EmitXmmBinopEx(
      (al_truthy(f32P) ? 118n : 86n),
      d0Xloc,
      nth(0n, args),
      nth(1n, args),
      locMap,
      vmap,
      fr,
      dataMap,
      st,
      (al_truthy(f32P) ? "f32" : "f64"),
      null,
      null
    );
  } else if (al_equal(opstr, "l.fsub")) {
    const f32P = al_equal(al_str(d0Ty), "f32");
    return xaBeX64EmitXmmBinopEx(
      87n,
      d0Xloc,
      nth(0n, args),
      nth(1n, args),
      locMap,
      vmap,
      fr,
      dataMap,
      st,
      (al_truthy(f32P) ? "f32" : "f64"),
      f32P,
      null
    );
  } else if (al_equal(opstr, "l.fmul")) {
    const f32P = al_equal(al_str(d0Ty), "f32");
    return xaBeX64EmitXmmBinopEx(
      (al_truthy(f32P) ? 119n : 88n),
      d0Xloc,
      nth(0n, args),
      nth(1n, args),
      locMap,
      vmap,
      fr,
      dataMap,
      st,
      (al_truthy(f32P) ? "f32" : "f64"),
      null,
      null
    );
  } else if (al_equal(opstr, "l.fdiv")) {
    const f32P = al_equal(al_str(d0Ty), "f32");
    return xaBeX64EmitXmmBinopEx(
      89n,
      d0Xloc,
      nth(0n, args),
      nth(1n, args),
      locMap,
      vmap,
      fr,
      dataMap,
      st,
      (al_truthy(f32P) ? "f32" : "f64"),
      f32P,
      null
    );
  } else if (al_equal(opstr, "l.fsqrt")) {
    const f32P = al_equal(al_str(d0Ty), "f32");
    const ety = (al_truthy(f32P) ? "f32" : "f64");
    const dx = xaBeX64OpXmmId(d0Xloc);
    const tx = ((dx >= 0n) ? dx : xaBeX64PickXmmTemp(fr, null));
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
  } else if ((al_equal(opstr, "l.ffloor") || al_equal(opstr, "l.fceil") || al_equal(opstr, "l.ftrunc"))) {
    const _req = xaBeX64FpxRequire(ins, "sse41");
    const imm = (al_equal(opstr, "l.ffloor") ? 9n : (al_equal(opstr, "l.fceil") ? 10n : 11n));
    const dx = xaBeX64OpXmmId(d0Xloc);
    const tx = ((dx >= 0n) ? dx : xaBeX64PickXmmTemp(fr, null));
    const tmp0 = xaBeX64FrTmp0(fr);
    const s0 = ((dx < 0n) ? xaBeX64EmitXmmTmpSave(fr, 5n, tmp0, tx, st) : st);
    const s1 = xaBeX64LoadOpXmmTyped(head(args), "f64", tx, locMap, vmap, fr, dataMap, s0);
    const s2 = xaBeX64Emit([262n, tx, tx, imm], s1);
    const s3 = xaBeX64StoreXmm(d0Xloc, tx, fr, s2);
    if ((dx < 0n)) {
      return xaBeX64EmitXmmTmpRest(fr, tx, 5n, tmp0, s3);
    } else {
      return s3;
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
      return xaBeX64EmitSub64Atomic(
        (al_equal(opstr, "l.xchg") ? "xchg" : "xadd"),
        mty,
        dsts,
        rem,
        locMap,
        vmap,
        fr,
        dataMap,
        st
      );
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
    return xaBeX64LeafTagDiv(
      dataMap,
      d0,
      nth(0n, args),
      nth(1n, args),
      locMap,
      vmap,
      fr,
      st,
      xaBeX64EmitDivrem(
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
      )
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
    return xaBeX64EmitSelect(
      d0Xloc,
      nth(0n, args),
      nth(1n, args),
      nth(2n, args),
      locMap,
      vmap,
      fr,
      dataMap,
      st
    );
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
    return xaBeX64LeafTagDiv(
      dataMap,
      d0,
      nth(0n, args),
      nth(1n, args),
      locMap,
      vmap,
      fr,
      st,
      xaBeX64EmitDivrem(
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
      )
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
  } else if ((al_equal(opstr, "v.pack") && al_truthy(xaBeX64WideTyP(d0Ty)))) {
    const rem = ((pairp(args) && al_eq(xaAirVOpTag(head(args)), sym("imm-type"))) ? tail(args) : args);
    const dx = xaBeX64OpXmmId(d0Xloc);
    const ax = (pairp(rem) ? xaBeX64VOpXid(nth(0n, rem), locMap, vmap, fr) : -1n);
    const bx = ((pairp(rem) && pairp(tail(rem))) ? xaBeX64VOpXid(nth(1n, rem), locMap, vmap, fr) : -1n);
    if (((dx >= 0n) && (ax >= 0n) && (bx >= 0n))) {
      return xaBeX64Emit([257n, dx, ax, bx, 1n], st);
    } else {
      throw new Error(("x64 SIMD: 256-bit v.pack requires register-resident vectors: dst " + formatSexp(d0Xloc)));
    }
  } else if ((al_equal(opstr, "v.extract") &&
    al_truthy(xaBeX64VWideInstP(opstr, args, d0Ty, valtbl)) &&
    pairp(d0Ty) &&
    al_eq(head(d0Ty), sym("vec")) &&
    (xaBeX64VBytes(d0Ty) === 16n) &&
    al_truthy((() => {
      const rem = ((pairp(args) && al_eq(xaAirVOpTag(head(args)), sym("imm-type"))) ? tail(args) : args);
      const sx = (pairp(rem) ? xaBeX64VOpXid(nth(0n, rem), locMap, vmap, fr) : -1n);
      const k = ((pairp(rem) && pairp(tail(rem))) ? xaAirVOpArg1(nth(1n, rem)) : -1n);
      return (al_bool((sx >= 0n)) && (al_bool((k === 0n)) || al_bool((k === 1n))));
    })()))) {
    const rem = ((pairp(args) && al_eq(xaAirVOpTag(head(args)), sym("imm-type"))) ? tail(args) : args);
    const sx = xaBeX64VOpXid(nth(0n, rem), locMap, vmap, fr);
    const k = xaAirVOpArg1(nth(1n, rem));
    if ((k === 0n)) {
      return xaBeX64StoreXmm(d0Xloc, sx, fr, st);
    } else {
      const tx = xaBeX64PickXmmTemp(fr, [sx]);
      const tmp0 = xaBeX64FrTmp0(fr);
      const __th_1 = st;
      const __th_2 = xaBeX64EmitXmmTmpSave(fr, 5n, tmp0, tx, __th_1);
      const __th_3 = xaBeX64Emit([112n, tx, sx, 1n], __th_2);
      const __th_4 = xaBeX64StoreXmm(d0Xloc, tx, fr, __th_3);
      return xaBeX64EmitXmmTmpRest(fr, tx, 5n, tmp0, __th_4);
    }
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
  } else if ((al_equal(opstr, "v.umulhs") || al_equal(opstr, "v.shr") || al_equal(opstr, "v.shl"))) {
    return xaBeX64EmitVI32Ext(opstr, d0Xloc, d0Ty, args, locMap, vmap, fr, dataMap, st);
  } else if (al_equal(opstr, "v.movemask")) {
    const hasTy = (pairp(args) && al_eq(xaAirVOpTag(head(args)), sym("imm-type")));
    const srcOp = (al_truthy(hasTy) ? nth(1n, args) : head(args));
    return xaBeX64EmitVMovemask(d0Xloc, srcOp, valtbl, locMap, vmap, fr, dataMap, st);
  } else if ((al_equal(opstr, "v.pack") || al_equal(opstr, "v.packh"))) {
    const rem = ((pairp(args) && al_eq(xaAirVOpTag(head(args)), sym("imm-type"))) ? tail(args) : args);
    return xaBeX64EmitXmmBinopEx(
      (al_equal(opstr, "v.packh") ? 102n : 101n),
      d0Xloc,
      nth(0n, rem),
      nth(1n, rem),
      locMap,
      vmap,
      fr,
      dataMap,
      st,
      "f64",
      null,
      true
    );
  } else if (al_equal(opstr, "v.broadcast")) {
    const hasTy = (pairp(args) && al_eq(xaAirVOpTag(head(args)), sym("imm-type")));
    const srcOp = (al_truthy(hasTy) ? nth(1n, args) : head(args));
    return xaBeX64EmitVBroadcast(d0Xloc, d0Ty, srcOp, locMap, vmap, fr, dataMap, st);
  } else if (al_equal(opstr, "v.reduce")) {
    return xaBeX64EmitVReduce(d0Xloc, args, valtbl, locMap, vmap, fr, dataMap, st);
  } else if ((al_equal(opstr, "v.or") || al_equal(opstr, "v.and") || al_equal(opstr, "v.xor"))) {
    return xaBeX64EmitXmmBinopEx(
      (al_equal(opstr, "v.or") ? 83n : (al_equal(opstr, "v.and") ? 195n : 168n)),
      d0Xloc,
      nth(0n, args),
      nth(1n, args),
      locMap,
      vmap,
      fr,
      dataMap,
      st,
      "i64",
      null,
      true
    );
  } else if (al_equal(opstr, "v.widen")) {
    const hasTy = (pairp(args) && al_eq(xaAirVOpTag(head(args)), sym("imm-type")));
    const srcOp = (al_truthy(hasTy) ? nth(1n, args) : head(args));
    return xaBeX64EmitVWidenMem(srcOp, d0Xloc, d0Ty, locMap, vmap, fr, dataMap, st);
  } else if (al_equal(opstr, "v.extract")) {
    const hasTy = (pairp(args) && al_eq(xaAirVOpTag(head(args)), sym("imm-type")));
    const rem = (al_truthy(hasTy) ? tail(args) : args);
    const srcOp = nth(0n, rem);
    const k = xaAirVOpArg1(nth(1n, rem));
    const sXloc = (
      al_eq(xaAirVOpTag(srcOp), sym("var"))
        ? xaBeX64VregLoc(xaAirVOpArg1(srcOp), locMap, vmap, fr)
        : null
    );
    const sx = ((sXloc === null) ? -1n : xaBeX64OpXmmId(sXloc));
    const dx = xaBeX64OpXmmId(d0Xloc);
    const f64P = (al_equal(al_str(d0Ty), "f64") && (al_bool((k === 0n)) || al_bool((k === 1n))));
    if ((al_truthy(f64P) && (k === 0n) && (sx >= 0n))) {
      return xaBeX64StoreXmm(d0Xloc, sx, fr, st);
    } else if ((al_truthy(f64P) &&
      pairp(sXloc) &&
      (al_eq(head(sXloc), sym("mem")) || al_eq(head(sXloc), sym("mem-simd"))) &&
      numberp(tail(sXloc)) &&
      (dx >= 0n))) {
      return xaBeX64Emit([95n, dx, 5n, al_wrap((tail(sXloc) + al_wrap((k * 8n))))], st);
    } else if ((al_truthy(f64P) &&
      pairp(sXloc) &&
      (al_eq(head(sXloc), sym("mem")) || al_eq(head(sXloc), sym("mem-simd"))) &&
      numberp(tail(sXloc)) &&
      al_truthy(xaBeX64XmmFreeP(fr, 15n)))) {
      const __th_1 = st;
      const __th_2 = xaBeX64Emit([95n, 15n, 5n, al_wrap((tail(sXloc) + al_wrap((k * 8n))))], __th_1);
      return xaBeX64StoreXmm(d0Xloc, 15n, fr, __th_2);
    } else if ((al_truthy(f64P) &&
      (k === 1n) &&
      (sx >= 0n) &&
      (dx < 0n) &&
      al_truthy(xaBeX64XmmFreeP(fr, 15n)))) {
      const __th_1 = st;
      const __th_2 = xaBeX64Emit([152n, 15n, sx], __th_1);
      const __th_3 = xaBeX64Emit([102n, 15n, 15n], __th_2);
      return xaBeX64StoreXmm(d0Xloc, 15n, fr, __th_3);
    } else {
      return xaBeX64EmitVExtractMem(srcOp, k, d0Xloc, d0Ty, valtbl, locMap, vmap, fr, dataMap, st);
    }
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
    const __th_4 = xaBeX64Emit([71n, 208n, 11n], __th_3);
    return xaBeX64Emit([163n, 11n, 11n], __th_4);
  } else {
    throw new Error(("Unsupported AIR-L instruction in xa_be_x64: " + opstr));
  }
}

/** Emit zero-scrubs for caller-saved MV regs rcx(1)/rdx(2)/r8(8) not holding any live handler param in `xlocs`. */
export function xaBeX64ScrubUnusedMvRegs(xlocs: unknown, lives: unknown, mask: unknown, st: unknown): unknown {
  if ((xlocs === null)) {
    const st1 = (((mask & 2n) === 0n) ? xaBeX64Emit([163n, 1n, 1n], st) : st);
    const st2 = (((mask & 4n) === 0n) ? xaBeX64Emit([163n, 2n, 2n], st1) : st1);
    if (((mask & 256n) === 0n)) {
      return xaBeX64Emit([163n, 8n, 8n], st2);
    } else {
      return st2;
    }
  } else {
    const g = (al_truthy(head(lives)) ? xaBeX64OpGprId(head(xlocs)) : -1n);
    return xaBeX64ScrubUnusedMvRegs(tail(xlocs), tail(lives), ((g >= 0n) ? (mask | al_wrap((1n << (g & 63n)))) : mask), st);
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
    const td = ((al_len(ctx) > 13n) ? al_vec_ref(ctx, 13n) : null);
    const flm = al_vec_ref(ctx, 0n);
    const acrMode = al_or(
      xaCmodAcrPreemptP(nth(2n, st)),
      () => (mapp(flm) && (al_bool(flm.has("__acr_b_self")) || al_bool(flm.has("rt_acr_gc_run"))))
    );
    const a1 = (
      ((td === null) && (!al_truthy(acrMode)) && al_equal(xaAirVCalleeName(args), "rt_b_sys_time_ns"))
        ? cons([sym("imm-sym"), "rt_x64_sys_time_ns"], tail(args))
        : args
    );
    return xaBeX64MvPostClear(dsts, rdsts, xaBeX64EmitCallRt(rdsts, a1, locMap, vmap, fr, valtbl, dataMap, st));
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
      (
        al_truthy(xaAirVHasAttrP(xaAirInstAttrs(ins), "raw-direct"))
          ? xaBeX64EmitCallCloRaw(rdsts, args, locMap, vmap, fr, valtbl, dataMap, st)
          : xaBeX64EmitCallClo(rdsts, args, locMap, vmap, fr, valtbl, dataMap, st)
      )
    );
  } else {
    throw new Error(("Unsupported AIR-L instruction in xa_be_x64: " + opstr));
  }
}

/** Count 64-bit integer multiply nodes in Mode-4 prep DAG `tdag` (`0..n-1`). */
export function xaBeX64LfPrepMulCnt(tdag: unknown, i: bigint, n: bigint, acc: bigint): bigint {
  if ((i >= n)) {
    return acc;
  } else {
    const nd = al_vec_ref(tdag, i);
    return xaBeX64LfPrepMulCnt(tdag, al_wrap((i + 1n)), n, ((al_eq(head(nd), sym("bin")) && al_eq(nth(1n, nd), sym("mul"))) ? al_wrap((acc + 1n)) : acc));
  }
}

/** Prepend 4 forward scalar lanes loading `[base + u-idx + disp + 8*j]` followed by `lane0` onto reversed `acc`. */
// local
function xaBeX64LfSc32Lanes(dst: unknown, base: unknown, uIdx: unknown, disp: unknown, lane0: unknown, j: bigint, acc: unknown): unknown {
  if ((j >= 4n)) {
    return acc;
  } else {
    return xaBeX64LfSc32Lanes(dst, base, uIdx, disp, lane0, al_wrap((j + 1n)), xaRevPrepend(lane0, cons([187n, dst, base, uIdx, (disp + al_wrap((8n * j)))], acc)));
  }
}

/**
 * Build a 4x-unrolled scalar untagged byte-index IV loop for Mode-4 serial-mul folds whose prep DAG has <= 2 muls.
 * Runs at the exact serial fold latency floor without 256-bit cross-domain extract or per-lane `sar` overhead.
 */
export function xaBeX64LfBuildSc32(lh: unknown, lf: unknown, uIdx: unknown, exitLive: unknown, origRev: unknown, cmod: unknown): unknown {
  const kind = nth(0n, lf);
  const cnt = nth(1n, lf);
  const lim = nth(2n, lf);
  const idxR = nth(3n, lf);
  const step = nth(4n, lf);
  const base = nth(5n, lf);
  const disp = nth(6n, lf);
  const dst = nth(15n, lf);
  const lane0 = nth(16n, lf);
  const jlrP = al_eq(kind, sym("jl-r"));
  const al = xaBeX64AvxAllocLbls((al_truthy(jlrP) ? 3n : 1n), cmod, null);
  const ls = head(al);
  const cm1 = tail(al);
  const lLp = nth(0n, ls);
  const lOrig = (al_truthy(jlrP) ? nth(1n, ls) : null);
  const lDone = (al_truthy(jlrP) ? nth(2n, ls) : null);
  const p0 = [[0n, lh]];
  const p1 = (
    al_truthy(jlrP)
      ? cons([5n, "o", lOrig], cons([11n, uIdx, step], cons([1n, uIdx, lim], p0)))
      : p0
  );
  const p2 = ((step === 256n) ? cons([36n, uIdx, 3n], cons([1n, uIdx, cnt], p1)) : cons([1n, uIdx, cnt], p1));
  const b0 = cons([0n, lLp], cons([191n], p2));
  const b1 = xaBeX64LfSc32Lanes(dst, base, uIdx, disp, lane0, 0n, b0);
  const b2 = cons(
    [5n, "l", lLp],
    cons(
      (al_truthy(jlrP) ? [22n, cnt, lim] : [10n, cnt, lim]),
      cons([11n, cnt, step], cons([11n, uIdx, 32n], b1))
    )
  );
  const e1 = (
    ((idxR >= 0n) && (step === 256n) && (!((exitLive & al_wrap((1n << (idxR & 63n)))) === 0n)))
      ? cons([36n, idxR, 3n], cons([1n, idxR, cnt], b2))
      : b2
  );
  if ((!al_truthy(jlrP))) {
    return cons(reverse(e1), cm1);
  } else {
    const sc = cons([0n, lOrig], xaAppendFast(xaBeX64AvxRetargetSc(origRev, lOrig), [[0n, lDone]]));
    return cons(xaRevPrepend(cons([7n, lDone], e1), sc), cm1);
  }
}

/**
 * Collect extra invariant operands and mask flags (`oy` for `not`, `zy` for `neg`) needed by Mode-5 `fops`.
 * Returns `(list extra-invs need-oy need-zy)` or nil if any op in `fops` is unsupported by 256-bit AVX-512VL+DQ.
 */
// local
function xaBeX64St512ScanFops(fops: unknown, ex: unknown, oy: unknown, zy: unknown): unknown {
  if ((fops === null)) {
    return [reverse(ex), oy, zy];
  } else {
    const f = head(fops);
    const op = nth(0n, f);
    const arg = nth(1n, f);
    if (al_eq(op, sym("not"))) {
      return xaBeX64St512ScanFops(tail(fops), ex, true, zy);
    } else if (al_eq(op, sym("neg"))) {
      return xaBeX64St512ScanFops(tail(fops), ex, oy, true);
    } else if ((al_eq(op, sym("shl")) || al_eq(op, sym("shr")) || al_eq(op, sym("ror")))) {
      if ((numberp(arg) && (!f64p(arg)) && (arg >= 0n) && (arg <= 63n))) {
        return xaBeX64St512ScanFops(tail(fops), ex, oy, zy);
      } else {
        return null;
      }
    } else if ((al_eq(op, sym("add")) ||
      al_eq(op, sym("sub")) ||
      al_eq(op, sym("xor")) ||
      al_eq(op, sym("and")) ||
      al_eq(op, sym("or")) ||
      al_eq(op, sym("mul")))) {
      if (al_eq(arg, sym("k"))) {
        return xaBeX64St512ScanFops(tail(fops), ex, oy, zy);
      } else if ((pairp(arg) && (al_eq(head(arg), sym("reg")) || al_eq(head(arg), sym("imm"))))) {
        return xaBeX64St512ScanFops(tail(fops), (al_truthy(member(arg, ex)) ? ex : cons(arg, ex)), oy, zy);
      } else {
        return null;
      }
    } else {
      return null;
    }
  }
}

/** Emit a single 256-bit AVX-512VL+DQ binary op (`add/sub/xor/and/or` or `mul` via `op 264 vpmullq`). */
// local
function xaBeX64St512Bin(op: unknown, d: unknown, s1: unknown, s2: unknown): unknown {
  if (al_eq(op, sym("mul"))) {
    return [264n, d, s1, s2];
  } else {
    return xaBeX64AvxV256Bin(op, d, s1, s2);
  }
}

/** Decrement remaining use count of `cid` in Mode-5 AVX-512VL+DQ DAG emission, returning `(cons rem1 free1)`. */
// local
function xaBeX64St512Dec(cid: unknown, keepY: unknown, tdag: unknown, rem: unknown, loc: unknown, free: unknown): unknown {
  const r1 = al_wrap((al_vec_ref(rem, cid) - 1n));
  const rem1 = i64VecSet(rem, cid, r1);
  const tag = head(al_vec_ref(tdag, cid));
  if (((!(al_eq(tag, sym("inv")))) &&
    (!(al_eq(tag, sym("iv")))) &&
    (!(al_eq(tag, sym("acc")))) &&
    (r1 === 0n) &&
    (!(al_vec_ref(loc, cid) === keepY)))) {
    return cons(rem1, cons(al_vec_ref(loc, cid), free));
  } else {
    return cons(rem1, free);
  }
}

/** True when DAG node `cid` is a non-pinned temp whose last remaining use is the current op. */
// local
function xaBeX64St512DiesP(cid: unknown, tdag: unknown, rem: unknown): unknown {
  const tag = head(al_vec_ref(tdag, cid));
  return (
    al_bool((!(al_eq(tag, sym("inv"))))) &&
    (
      al_bool((!(al_eq(tag, sym("iv"))))) &&
      (al_bool((!(al_eq(tag, sym("acc"))))) && al_bool((al_vec_ref(rem, cid) === 1n)))
    )
  );
}

/** Emit 256-bit AVX-512VL+DQ prep DAG nodes `i..n-1` (`vpmullq` for `mul`, `vprolq` for `ror`), or nil on exhaustion. */
// local
function xaBeX64St512Dag(i: bigint, n: bigint, tdag: unknown, rem: unknown, loc: unknown, invYs: unknown, oy: bigint, zy: bigint, free: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return [loc, free, acc];
  } else {
    const nd = al_vec_ref(tdag, i);
    const tag = head(nd);
    if (al_eq(tag, sym("inv"))) {
      return xaBeX64St512Dag(al_wrap((i + 1n)), n, tdag, rem, i64VecSet(loc, i, al_vec_ref(invYs, nth(1n, nd))), invYs, oy, zy, free, acc);
    } else if (al_eq(tag, sym("un"))) {
      const op = nth(1n, nd);
      const a = nth(2n, nd);
      const ra = al_vec_ref(loc, a);
      const ru = xaBeX64St512DiesP(a, tdag, rem);
      if (((!al_truthy(ru)) && (free === null))) {
        return null;
      } else {
        const d = (al_truthy(ru) ? ra : head(free));
        const f1 = (al_truthy(ru) ? free : tail(free));
        const ins = (al_eq(op, sym("not")) ? [113n, d, ra, oy] : [249n, d, zy, ra]);
        const dr = xaBeX64St512Dec(a, d, tdag, rem, loc, f1);
        return xaBeX64St512Dag(al_wrap((i + 1n)), n, tdag, head(dr), i64VecSet(loc, i, d), invYs, oy, zy, tail(dr), cons(ins, acc));
      }
    } else if (al_eq(tag, sym("sh"))) {
      const op = nth(1n, nd);
      const a = nth(2n, nd);
      const k = nth(3n, nd);
      const ra = al_vec_ref(loc, a);
      const ru = xaBeX64St512DiesP(a, tdag, rem);
      if (((k < 0n) || (k > 63n) || ((!al_truthy(ru)) && (free === null)))) {
        return null;
      } else {
        const d = (al_truthy(ru) ? ra : head(free));
        const f1 = (al_truthy(ru) ? free : tail(free));
        const a1 = ((al_eq(op, sym("ror")) && (k === 0n)) ? ((d === ra) ? acc : cons([174n, d, ra, ra], acc)) : (al_eq(op, sym("ror")) ? cons([265n, d, ra, al_wrap((64n - k))], acc) : (al_eq(op, sym("shr")) ? cons([253n, d, ra, k], acc) : cons([254n, d, ra, k], acc))));
        const dr = xaBeX64St512Dec(a, d, tdag, rem, loc, f1);
        return xaBeX64St512Dag(al_wrap((i + 1n)), n, tdag, head(dr), i64VecSet(loc, i, d), invYs, oy, zy, tail(dr), a1);
      }
    } else if (al_eq(tag, sym("bin"))) {
      const op = nth(1n, nd);
      const a = nth(2n, nd);
      const b = nth(3n, nd);
      const ra = al_vec_ref(loc, a);
      const rb = al_vec_ref(loc, b);
      const raOk = xaBeX64St512DiesP(a, tdag, rem);
      const rbOk = ((!al_truthy(raOk)) ? xaBeX64St512DiesP(b, tdag, rem) : null);
      const ru = (al_truthy(raOk) ? raOk : rbOk);
      if (((!al_truthy(ru)) && (free === null))) {
        return null;
      } else {
        const d = (al_truthy(raOk) ? ra : (al_truthy(rbOk) ? rb : head(free)));
        const f1 = (al_truthy(ru) ? free : tail(free));
        const a1 = cons(xaBeX64St512Bin(op, d, ra, rb), acc);
        const d1 = xaBeX64St512Dec(a, d, tdag, rem, loc, f1);
        const d2 = xaBeX64St512Dec(b, d, tdag, head(d1), loc, tail(d1));
        return xaBeX64St512Dag(al_wrap((i + 1n)), n, tdag, head(d2), i64VecSet(loc, i, d), invYs, oy, zy, tail(d2), a1);
      }
    } else {
      return null;
    }
  }
}

/** Emit 256-bit AVX-512VL+DQ fold ops `fops` updating 4-lane accumulator `ymm-v` from `res-y`, onto reversed `acc`. */
// local
function xaBeX64St512Fops(fops: unknown, ymmV: bigint, resY: bigint, oy: bigint, zy: bigint, fm: unknown, acc: unknown): unknown {
  if ((fops === null)) {
    return acc;
  } else {
    const f = head(fops);
    const op = nth(0n, f);
    const arg = nth(1n, f);
    const a1 = (al_eq(op, sym("not")) ? cons([113n, ymmV, ymmV, oy], acc) : (al_eq(op, sym("neg")) ? cons([249n, ymmV, zy, ymmV], acc) : (al_eq(op, sym("shl")) ? cons([254n, ymmV, ymmV, arg], acc) : (al_eq(op, sym("shr")) ? cons([253n, ymmV, ymmV, arg], acc) : (al_eq(op, sym("ror")) ? ((arg === 0n) ? acc : cons([265n, ymmV, ymmV, al_wrap((64n - arg))], acc)) : (al_eq(arg, sym("k")) ? cons(xaBeX64St512Bin(op, ymmV, ymmV, resY), acc) : cons(xaBeX64St512Bin(op, ymmV, ymmV, (fm.get(arg) ?? null)), acc)))))));
    return xaBeX64St512Fops(tail(fops), ymmV, resY, oy, zy, fm, a1);
  }
}

/** Assign sequential YMM registers starting at `y` to `ex` invariants, returning `(list fm-map emit-acc next-y)`. */
// local
function xaBeX64St512BcastEx(ex: unknown, y: bigint, tmp: unknown, fm: unknown, acc: unknown): unknown {
  if ((ex === null)) {
    return [fm, acc, y];
  } else {
    const ic = head(ex);
    const a1 = (
      al_eq(head(ic), sym("reg"))
        ? cons([256n, y, y], cons([259n, y, tail(ic)], acc))
        : cons([256n, y, y], cons([259n, y, tmp], cons([4n, tmp, tail(ic)], acc)))
    );
    return xaBeX64St512BcastEx(tail(ex), al_wrap((y + 1n)), tmp, mapPut(fm, ic, y), a1);
  }
}

/** Emit `ns` 32-byte stripes of pure 256-bit AVX-512VL+DQ prep + fold onto reversed `acc`. */
// local
function xaBeX64St512Stripes(base: unknown, uIdx: unknown, disp: unknown, ns: bigint, dagRev: unknown, ymmV: bigint, resY: bigint, oy: bigint, zy: bigint, fm: unknown, fops: unknown, acc: unknown): unknown {
  const a0 = xaAppendFast(dagRev, cons([210n, 0n, base, uIdx, disp, 0n, 3n], acc));
  const a1 = xaBeX64St512Fops(fops, ymmV, resY, oy, zy, fm, a0);
  if ((ns <= 1n)) {
    return a1;
  } else {
    return xaBeX64St512Stripes(base, uIdx, (disp + 32n), al_wrap((ns - 1n)), dagRev, ymmV, resY, oy, zy, fm, fops, a1);
  }
}

/**
 * Wrap an AVX2 Mode-5H result `pp` with an outer `rt_has_avx512vl_dq`-guarded pure 256-bit EVEX 4-lane stripe arm
 * using `op 264` (`vpmullq`) and `op 265` (`vprolq`), keeping `pp` intact as the AVX2/scalar fallback.
 */
export function xaBeX64StTryAvx512(lh: unknown, st: unknown, exitLive: unknown, pp: unknown, gTmp: unknown, uIdx: unknown, tdag: unknown, invs: unknown, rtid: unknown, u1: unknown, needOy0: unknown, needZy0: unknown, fops: unknown): unknown {
  const sf = xaBeX64St512ScanFops(fops, null, needOy0, needZy0);
  if (((sf === null) || (pp === null))) {
    return pp;
  } else {
    const ex = nth(0n, sf);
    const needOy = nth(1n, sf);
    const needZy = nth(2n, sf);
    const kind = nth(0n, st);
    const cnt = nth(1n, st);
    const lim = nth(2n, st);
    const idxR = nth(3n, st);
    const copyR = nth(4n, st);
    const step = nth(5n, st);
    const tgd = nth(6n, st);
    const ns = nth(7n, st);
    const base = nth(8n, st);
    const disp = nth(9n, st);
    const vs = nth(10n, st);
    const limR = (al_eq(kind, sym("jl-r")) ? lim : (al_eq(kind, sym("jl-m")) ? tail(lim) : -1n));
    const ninv = xaListLen(invs);
    const nex = xaListLen(ex);
    const yEx = al_wrap((2n + ninv));
    const yOy = al_wrap((yEx + nex));
    const oy = (al_truthy(needOy) ? yOy : -1n);
    const yZy = (al_truthy(needOy) ? al_wrap((yOy + 1n)) : yOy);
    const zy = (al_truthy(needZy) ? yZy : -1n);
    const ymmV = (al_truthy(needZy) ? al_wrap((yZy + 1n)) : yZy);
    if (((ymmV > 13n) || (!(al_truthy(xaBeX64I32Fits((disp + al_wrap((32n * al_wrap((ns - 1n))))))))))) {
      return pp;
    } else {
      const invYs = xaAirListToVec(xaBeX64St512Seq(2n, ninv, null));
      const fys = tail(xaBeX64AvxFreeList(al_wrap((ymmV + 1n)), null));
      const loc0 = i64VecSet(new Array(al_idx(al_len(tdag))).fill(-1n), 0n, 0n);
      const dr = xaBeX64St512Dag(1n, al_len(tdag), tdag, u1, loc0, invYs, oy, zy, fys, null);
      if ((dr === null)) {
        return pp;
      } else {
        const resY = al_vec_ref(nth(0n, dr), rtid);
        const dagRev = nth(2n, dr);
        const al = xaBeX64AvxAllocLbls(3n, tail(pp), null);
        const ls = head(al);
        const cm1 = tail(al);
        const l512 = nth(0n, ls);
        const lAvx2 = nth(1n, ls);
        const lDone = nth(2n, ls);
        const a0 = [[0n, lh]];
        const a1 = (al_eq(kind, sym("jl-m")) ? cons(
          [5n, "o", lAvx2],
          cons(
            [11n, gTmp, step],
            cons([5n, "ge", lAvx2], cons([22n, cnt, gTmp], cons([2n, gTmp, 5n, head(lim)], a0)))
          )
        ) : (al_eq(kind, sym("jl-r")) ? cons(
          [5n, "o", lAvx2],
          cons([11n, gTmp, step], cons([1n, gTmp, lim], cons([5n, "ge", lAvx2], cons([22n, cnt, lim], a0))))
        ) : cons([5n, "ge", lAvx2], cons([10n, cnt, lim], a0))));
        const a2 = cons(
          [5n, "l", lAvx2],
          cons(
            [10n, gTmp, al_wrap((4n * step))],
            cons(
              [5n, "o", lAvx2],
              cons(
                [24n, gTmp, cnt],
                cons(
                  (al_eq(kind, sym("jl-m")) ? [2n, gTmp, 5n, head(lim)] : (al_eq(kind, sym("jl-r")) ? [1n, gTmp, lim] : [4n, gTmp, lim])),
                  a1
                )
              )
            )
          )
        );
        const p0 = cons([5n, "e", lAvx2], cons([28n, gTmp, gTmp], cons([16n, gTmp, "rt_has_avx512vl_dq"], a2)));
        const p1 = xaBeX64AvxEmitConsts(invs, 0n, invYs, new Map(), uIdx, p0);
        const exr = xaBeX64St512BcastEx(ex, yEx, uIdx, new Map(), p1);
        const fm = nth(0n, exr);
        const p2 = xaBeX64AvxEmitV256Masks([null, null, oy, zy, null, null, null, null, null, null], nth(1n, exr));
        const p3 = cons(
          [257n, ymmV, ymmV, 0n, 1n],
          cons(
            [252n, 0n, 0n, 1n],
            cons(
              [259n, 1n, nth(3n, vs)],
              cons(
                [259n, 0n, nth(2n, vs)],
                cons([252n, ymmV, ymmV, 0n], cons([259n, 0n, nth(1n, vs)], cons([259n, ymmV, nth(0n, vs)], p2)))
              )
            )
          )
        );
        const p4 = (al_eq(kind, sym("jl-m")) ? cons([2n, limR, 5n, head(lim)], p3) : p3);
        const p5 = (al_truthy(tgd) ? cons([36n, uIdx, 3n], cons([1n, uIdx, cnt], p4)) : cons([1n, uIdx, cnt], p4));
        const b0 = cons([0n, l512], cons([191n], p5));
        const b1 = xaBeX64St512Stripes(base, uIdx, disp, ns, dagRev, ymmV, resY, oy, zy, fm, fops, b0);
        const b2 = cons(
          [5n, "l", l512],
          cons(
            (al_eq(kind, sym("jl-i")) ? [10n, cnt, lim] : [22n, cnt, limR]),
            cons([11n, cnt, step], cons([11n, uIdx, al_wrap((32n * ns))], b1))
          )
        );
        const e0 = cons(
          [260n, nth(3n, vs), 1n],
          cons(
            [255n, 1n, 0n, 238n],
            cons(
              [260n, nth(2n, vs), 0n],
              cons(
                [260n, nth(1n, vs), 1n],
                cons([255n, 1n, ymmV, 238n], cons([260n, nth(0n, vs), ymmV], cons([258n, 0n, ymmV, 1n], b2)))
              )
            )
          )
        );
        const e1 = cons([105n], e0);
        const e2 = (
          ((copyR >= 0n) && (!((exitLive & al_wrap((1n << (copyR & 63n)))) === 0n)))
            ? cons([1n, copyR, cnt], e1)
            : e1
        );
        const e3 = (
          ((idxR >= 0n) && (!((exitLive & al_wrap((1n << (idxR & 63n)))) === 0n)))
            ? cons([36n, idxR, 3n], cons([1n, idxR, cnt], e2))
            : e2
        );
        const fb = cons([0n, lAvx2], xaAppendFast(tail(head(pp)), [[0n, lDone]]));
        return cons(xaRevPrepend(cons([7n, lDone], e3), fb), cm1);
      }
    }
  }
}

/** Build sequential integer list `[start, start + cnt)` in forward order. */
// local
function xaBeX64St512Seq(start: bigint, cnt: bigint, acc: unknown): unknown {
  if ((cnt <= 0n)) {
    return reverse(acc);
  } else {
    return xaBeX64St512Seq(al_wrap((start + 1n)), al_wrap((cnt - 1n)), cons(start, acc));
  }
}

/**
 * Match 3-instruction 64-bit bit-test `(l.shr M idx) + (l.and _ 1) + (l.eq/ne _ 0)` or
 * `(l.shl 1 idx) + (l.and M _) + (l.eq/ne _ 0)` into `(list cc mask-op idx-op)` for `bt r64, r64`, or nil.
 */
export function xaBeX64BtTestInfo(prev2: unknown, prev1: unknown, lastIns: unknown, useCntM: unknown, locMap: unknown, vmap: unknown, fr: unknown): unknown {
  const lop = al_str(xaAirInstOp(lastIns));
  const p1op = al_str(xaAirInstOp(prev1));
  const p2op = al_str(xaAirInstOp(prev2));
  if ((!((al_equal(lop, "l.eq") || al_equal(lop, "l.ne")) &&
    al_equal(p1op, "l.and") &&
    (al_equal(p2op, "l.shr") || al_equal(p2op, "l.shl")) &&
    (!(fr === null))))) {
    return null;
  } else {
    const la = xaAirInstArgs(lastIns);
    const tname = ((al_eq(xaAirVOpTag(nth(0n, la)), sym("var")) && al_equal(nth(1n, la), [sym("imm-i"), 0n])) ? xaAirVOpArg1(nth(0n, la)) : ((al_eq(xaAirVOpTag(nth(1n, la)), sym("var")) && al_equal(nth(0n, la), [sym("imm-i"), 0n])) ? xaAirVOpArg1(nth(1n, la)) : null));
    const p1d = xaAirInstDsts(prev1);
    const p2d = xaAirInstDsts(prev2);
    if (((tname === null) ||
      (!(al_equal(xaBeX64UseCnt(useCntM, tname), 1n))) ||
      (!(pairp(p1d) &&
        (tail(p1d) === null) &&
        al_equal(xaAirVDstName(head(p1d)), tname) &&
        al_truthy(xaBeX64W64P(al_str(xaAirVParamType(head(p1d))))))) ||
      (!(pairp(p2d) &&
        (tail(p2d) === null) &&
        al_truthy(xaBeX64W64P(al_str(xaAirVParamType(head(p2d))))))))) {
      return null;
    } else {
      const sn = xaAirVDstName(head(p2d));
      const p1a = xaAirInstArgs(prev1);
      const p2a = xaAirInstArgs(prev2);
      const mi = ((!(al_equal(xaBeX64UseCnt(useCntM, sn), 1n))) ? null : ((al_equal(p2op, "l.shr") &&
        ((al_eq(xaAirVOpTag(nth(0n, p1a)), sym("var")) &&
            al_equal(xaAirVOpArg1(nth(0n, p1a)), sn) &&
            al_equal(nth(1n, p1a), [sym("imm-i"), 1n])) ||
          (al_eq(xaAirVOpTag(nth(1n, p1a)), sym("var")) &&
            al_equal(xaAirVOpArg1(nth(1n, p1a)), sn) &&
            al_equal(nth(0n, p1a), [sym("imm-i"), 1n])))) ? cons(nth(0n, p2a), nth(1n, p2a)) : ((al_equal(p2op, "l.shl") &&
        al_equal(nth(0n, p2a), [sym("imm-i"), 1n]) &&
        al_eq(xaAirVOpTag(nth(0n, p1a)), sym("var")) &&
        al_equal(xaAirVOpArg1(nth(0n, p1a)), sn)) ? cons(nth(1n, p1a), nth(1n, p2a)) : ((al_equal(p2op, "l.shl") &&
        al_equal(nth(0n, p2a), [sym("imm-i"), 1n]) &&
        al_eq(xaAirVOpTag(nth(1n, p1a)), sym("var")) &&
        al_equal(xaAirVOpArg1(nth(1n, p1a)), sn)) ? cons(nth(0n, p1a), nth(1n, p2a)) : null))));
      if (((mi === null) || (!(al_eq(xaAirVOpTag(tail(mi)), sym("var")))))) {
        return null;
      } else {
        const mop = head(mi);
        const iop = tail(mi);
        const mg = (
          al_eq(xaAirVOpTag(mop), sym("var"))
            ? xaBeX64OpGprId(xaBeX64VregLoc(xaAirVOpArg1(mop), locMap, vmap, fr))
            : -1n
        );
        const ig = xaBeX64OpGprId(xaBeX64VregLoc(xaAirVOpArg1(iop), locMap, vmap, fr));
        const mok = (
          al_bool((mg >= 0n)) &&
          (al_bool((!(mg === 4n))) && (al_bool((!(mg === 5n))) && al_bool((!(mg === 11n)))))
        );
        const iok = (
          al_bool((ig >= 0n)) &&
          (al_bool((!(ig === 4n))) && (al_bool((!(ig === 5n))) && al_bool((!(ig === 11n)))))
        );
        if ((al_truthy(mok) || al_truthy(iok))) {
          return [
            (al_equal(lop, "l.eq") ? "ae" : "b"),
            mop,
            iop,
            (al_truthy(mok) ? mg : -1n),
            (al_truthy(iok) ? ig : -1n)
          ];
        } else {
          return null;
        }
      }
    }
  }
}

/**
 * Scan final x86-64 IR for dead callee-saved `push`/`pop` pairs in call-free, `rsp`/`rbp`-free compact leaves.
 * Returns `(cons push-mask used-body-mask)` or nil when the function has calls, frame setup, or `rsp` references.
 */
// local
function xaBeX64DeadPpScan(xs: unknown, pmask: unknown, umask: unknown): unknown {
  if ((xs === null)) {
    return cons(pmask, umask);
  } else {
    const ins = head(xs);
    const op = head(ins);
    if (((op === 9n) || (op === 59n) || (op === 20n) || (op === 53n) || (op === 60n))) {
      return null;
    } else if (((op === 18n) && (nth(1n, ins) === 5n))) {
      return null;
    } else if (((op === 18n) || (op === 19n))) {
      const r = nth(1n, ins);
      if (((r === 3n) || ((r >= 12n) && (r <= 15n)))) {
        return xaBeX64DeadPpScan(tail(xs), ((op === 18n) ? (pmask | al_wrap((1n << (r & 63n)))) : pmask), umask);
      } else {
        return null;
      }
    } else {
      const rm = xaBeX64DeadPpRegs(ins);
      if (((rm < 0n) || (!((rm & 16n) === 0n)))) {
        return null;
      } else {
        return xaBeX64DeadPpScan(tail(xs), pmask, (umask | rm));
      }
    }
  }
}

/**
 * Conservative bitmask of all GPRs (0..15) touched by non-push/pop instruction `ins` (`-1` if unsafe/unknown).
 * Delegates to audited `xa-be-x64-lv-straight-rw-mask` plus pure control-flow, XMM-only, and CL-shift opcodes.
 */
// local
function xaBeX64DeadPpRegs(ins: unknown): unknown {
  const op = head(ins);
  const sm = xaBeX64LvStraightRwMask(ins);
  if ((sm >= 0n)) {
    return sm;
  } else {
    switch (op) {
      case 0n:
      case 5n:
      case 6n:
      case 7n:
      case 21n:
      case 50n:
      case 51n:
      case 75n:
      case 105n:
      case 186n:
      case 191n:
      case 267n:
      {
        return 0n;
      }
      case 17n:
      {
        if ((pairp(tail(tail(ins))) && numberp(nth(2n, ins)))) {
          return al_wrap((1n << (nth(2n, ins) & 63n)));
        } else {
          return -1n;
        }
      }
      case 57n:
      case 58n:
      case 67n:
      {
        if ((pairp(tail(ins)) && numberp(nth(1n, ins)))) {
          return (2n | al_wrap((1n << (nth(1n, ins) & 63n))));
        } else {
          return -1n;
        }
      }
      case 82n:
      case 83n:
      case 85n:
      case 86n:
      case 87n:
      case 88n:
      case 89n:
      case 90n:
      case 91n:
      case 94n:
      case 99n:
      case 100n:
      case 101n:
      case 102n:
      case 108n:
      case 109n:
      case 110n:
      case 112n:
      case 113n:
      case 116n:
      case 117n:
      case 118n:
      case 119n:
      case 123n:
      case 124n:
      case 125n:
      case 129n:
      case 130n:
      case 131n:
      case 133n:
      case 152n:
      case 153n:
      case 154n:
      case 155n:
      case 156n:
      case 157n:
      case 161n:
      case 162n:
      case 164n:
      case 165n:
      case 166n:
      case 167n:
      case 168n:
      case 169n:
      case 170n:
      case 172n:
      case 173n:
      case 174n:
      case 175n:
      case 176n:
      case 179n:
      case 180n:
      case 181n:
      case 184n:
      case 185n:
      case 192n:
      case 193n:
      case 194n:
      case 195n:
      case 198n:
      case 199n:
      case 200n:
      case 201n:
      case 202n:
      case 203n:
      case 204n:
      case 205n:
      case 206n:
      case 212n:
      case 213n:
      case 214n:
      case 215n:
      case 216n:
      case 249n:
      case 250n:
      case 251n:
      case 252n:
      case 253n:
      case 254n:
      case 255n:
      case 256n:
      case 257n:
      case 258n:
      case 264n:
      case 265n:
      {
        return 0n;
      }
      default:
      {
        return -1n;
      }
    }
  }
}

/** Filter out `(18 r)` and `(19 r)` instructions whose register bit is set in `dead-mask`. */
// local
function xaBeX64DeadPpDrop(xs: unknown, deadMask: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return reverse(acc);
  } else {
    const ins = head(xs);
    const op = head(ins);
    if ((((op === 18n) || (op === 19n)) &&
      (!((deadMask & al_wrap((1n << (nth(1n, ins) & 63n)))) === 0n)))) {
      return xaBeX64DeadPpDrop(tail(xs), deadMask, acc);
    } else {
      return xaBeX64DeadPpDrop(tail(xs), deadMask, cons(ins, acc));
    }
  }
}

/** Scan IR recording positions of all local labels `(0 L)` and collecting targets of compact conditional backward jumps (`<= 32` insts). */
// local
function xaBeX64BkTgtScan(xs: unknown, pos: bigint, lpos: unknown, bkM: unknown): unknown {
  if ((xs === null)) {
    return bkM;
  } else {
    const ins = head(xs);
    const op = head(ins);
    if ((op === 0n)) {
      return xaBeX64BkTgtScan(tail(xs), al_wrap((pos + 1n)), mapPut(lpos, nth(1n, ins), pos), bkM);
    } else if (((op === 5n) || (op === 6n))) {
      const tgt = nth(2n, ins);
      const tp = (lpos.has(tgt) ? (lpos.get(tgt) ?? null) : -1n);
      return xaBeX64BkTgtScan(tail(xs), al_wrap((pos + 1n)), lpos, (((tp >= 0n) && (al_wrap((pos - tp)) <= 32n)) ? mapPut(bkM, tgt, true) : bkM));
    } else {
      return xaBeX64BkTgtScan(tail(xs), al_wrap((pos + 1n)), lpos, bkM);
    }
  }
}

/**
 * Collect single-mov trampoline stubs `(0 L_stub) (1 d s) (7|8 L_join)` preceded by a non-fallthrough terminator
 * (`7|8|21`, never `75` `pause` which falls through) and not self-looping (`L_stub != L_join`).
 */
// local
function xaBeX64TmScan(xs: unknown, prevTerm: unknown, m: unknown): unknown {
  if (((xs === null) || (tail(xs) === null) || (tail(tail(xs)) === null))) {
    return m;
  } else if ((al_truthy(prevTerm) &&
    (head(nth(0n, xs)) === 0n) &&
    numberp(nth(1n, nth(0n, xs))) &&
    (head(nth(1n, xs)) === 1n) &&
    ((head(nth(2n, xs)) === 7n) || (head(nth(2n, xs)) === 8n)) &&
    numberp(nth(1n, nth(2n, xs))) &&
    (!(al_equal(nth(1n, nth(0n, xs)), nth(1n, nth(2n, xs))))) &&
    (!(m.has(nth(1n, nth(2n, xs))))))) {
    return xaBeX64TmScan(tail(tail(tail(xs))), true, mapPut(m, nth(1n, nth(2n, xs)), [nth(1n, nth(0n, xs)), nth(1n, nth(1n, xs)), nth(2n, nth(1n, xs))]));
  } else {
    const op = head(head(xs));
    return xaBeX64TmScan(tail(xs), (al_bool((op === 7n)) || (al_bool((op === 8n)) || al_bool((op === 21n)))), m);
  }
}

/**
 * Find all `(L_stub -> t)` entries in `tm-m` whose target `L_join` is immediately preceded by identical `(1 d s)`,
 * and hoist `(0 L_stub)` right before that `(1 d s)` while dropping the dead stub `(0 L_stub) (1 d s) (7|8 L_join)`.
 */
// local
function xaBeX64TmFindHits(xs: unknown, tmM: unknown, hits: unknown): unknown {
  if (((xs === null) || (tail(xs) === null))) {
    return hits;
  } else if (((head(nth(0n, xs)) === 1n) && (head(nth(1n, xs)) === 0n) && tmM.has(nth(1n, nth(1n, xs))))) {
    const e = (tmM.get(nth(1n, nth(1n, xs))) ?? null);
    if (((nth(1n, nth(0n, xs)) === nth(1n, e)) && (nth(2n, nth(0n, xs)) === nth(2n, e)))) {
      return xaBeX64TmFindHits(tail(xs), tmM, mapPut(hits, nth(1n, nth(1n, xs)), nth(0n, e)));
    } else {
      return xaBeX64TmFindHits(tail(xs), tmM, hits);
    }
  } else {
    return xaBeX64TmFindHits(tail(xs), tmM, hits);
  }
}

/** Rewrite IR applying `hits` (`{L_join -> L_stub}`): hoist `(0 L_stub)` before `(1 d s) (0 L_join)` and drop the stub. */
// local
function xaBeX64TmApply(xs: unknown, hits: unknown, dropM: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return reverse(acc);
  } else if (((head(head(xs)) === 0n) &&
    dropM.has(nth(1n, head(xs))) &&
    pairp(tail(xs)) &&
    pairp(tail(tail(xs))))) {
    return xaBeX64TmApply(tail(tail(tail(xs))), hits, dropM, acc);
  } else if (((head(head(xs)) === 1n) &&
    pairp(tail(xs)) &&
    (head(head(tail(xs))) === 0n) &&
    hits.has(nth(1n, head(tail(xs)))))) {
    return xaBeX64TmApply(tail(xs), hits, dropM, cons(head(xs), cons([0n, (hits.get(nth(1n, head(tail(xs)))) ?? null)], acc)));
  } else {
    return xaBeX64TmApply(tail(xs), hits, dropM, cons(head(xs), acc));
  }
}

/** Invert `{L_join -> L_stub}` into `{L_stub -> t}` set for stub dropping. */
// local
function xaBeX64TmDropSet(ks: unknown, hits: unknown, m: unknown): unknown {
  if ((ks === null)) {
    return m;
  } else {
    return xaBeX64TmDropSet(tail(ks), hits, mapPut(m, (hits.get(head(ks)) ?? null), true));
  }
}

/** Tail-merge single-copy trampolines `(0 L_stub) (1 d s) (7 L_join)` into identical `(1 d s) (0 L_join)` fallthroughs. */
export function xaBeX64TailMergeMovTramp(ir: unknown): unknown {
  const tmM = xaBeX64TmScan(ir, null, new Map());
  if ((al_len(tmM) === 0n)) {
    return ir;
  } else {
    const hits = xaBeX64TmFindHits(ir, tmM, new Map());
    if ((al_len(hits) === 0n)) {
      return ir;
    } else {
      return xaBeX64TmApply(ir, hits, xaBeX64TmDropSet(mapKeys(hits), hits, new Map()), null);
    }
  }
}

/** Insert `(51)` (`align16`) right before any unaligned compact backward-jump target label in `bk-m`. */
// local
function xaBeX64AlignBkLoop(xs: unknown, bkM: unknown, prevAl: unknown, acc: unknown, chg: unknown): unknown {
  if ((xs === null)) {
    if (al_truthy(chg)) {
      return reverse(acc);
    } else {
      return null;
    }
  } else {
    const ins = head(xs);
    const op = head(ins);
    const isAl = (
      al_bool((op === 50n)) ||
      (al_bool((op === 51n)) || (al_bool((op === 191n)) || al_bool((op === 267n))))
    );
    if (((op === 0n) && (!al_truthy(prevAl)) && bkM.has(nth(1n, ins)))) {
      return xaBeX64AlignBkLoop(tail(xs), bkM, true, cons(ins, cons([51n], acc)), true);
    } else {
      return xaBeX64AlignBkLoop(tail(xs), bkM, isAl, cons(ins, acc), chg);
    }
  }
}

/**
 * Extract a compact loop-latch body (`<= 6` non-call insts ending in `(5|6 cc L1) (7|8 L2)`) from `xs`, skipping
 * intermediate local labels `(0 L)` (never copied into duplicated sites), or nil.
 */
// local
function xaBeX64TdlBody(xs: unknown, cnt: bigint, acc: unknown): unknown {
  if (((xs === null) || (cnt > 6n))) {
    return null;
  } else {
    const ins = head(xs);
    const op = head(ins);
    if (((op === 0n) && numberp(nth(1n, ins)))) {
      return xaBeX64TdlBody(tail(xs), cnt, acc);
    } else if (((op === 0n) ||
      (op === 20n) ||
      (op === 50n) ||
      (op === 51n) ||
      (op === 191n) ||
      (op === 267n) ||
      (op === 75n) ||
      (op === 21n))) {
      return null;
    } else if (((op === 5n) || (op === 6n))) {
      if ((pairp(tail(xs)) && ((head(head(tail(xs))) === 7n) || (head(head(tail(xs))) === 8n)))) {
        return reverse(cons(head(tail(xs)), cons(ins, acc)));
      } else {
        return null;
      }
    } else if (((op === 7n) || (op === 8n))) {
      return null;
    } else {
      return xaBeX64TdlBody(tail(xs), al_wrap((cnt + 1n)), cons(ins, acc));
    }
  }
}

/** Collect map `{L_latch -> body-list}` for compact loop latches whose backedge targets an earlier label in `lpos`. */
// local
function xaBeX64TdlScan(xs: unknown, pos: bigint, lpos: unknown, m: unknown): unknown {
  if ((xs === null)) {
    return m;
  } else {
    const ins = head(xs);
    const op = head(ins);
    if (((op === 0n) && numberp(nth(1n, ins)))) {
      const lbl = nth(1n, ins);
      const lpos1 = mapPut(lpos, lbl, pos);
      const bd = xaBeX64TdlBody(tail(xs), 0n, null);
      const ok = (
        (!(bd === null))
          ? (() => {
            const rev = reverse(bd);
            const jcc = head(tail(rev));
            const tgt = nth(2n, jcc);
            return (al_bool(lpos1.has(tgt)) && al_bool(((lpos1.get(tgt) ?? null) <= pos)));
          })()
          : null
      );
      return xaBeX64TdlScan(tail(xs), al_wrap((pos + 1n)), lpos1, (al_truthy(ok) ? mapPut(m, lbl, bd) : m));
    } else {
      return xaBeX64TdlScan(tail(xs), al_wrap((pos + 1n)), lpos, m);
    }
  }
}

/** Count unconditional jumps `(7|8 L)` targeting each latch in `tdl-m`. */
// local
function xaBeX64TdlJcnt(xs: unknown, tdlM: unknown, cm: unknown): unknown {
  if ((xs === null)) {
    return cm;
  } else {
    const ins = head(xs);
    const op = head(ins);
    if ((((op === 7n) || (op === 8n)) && tdlM.has(nth(1n, ins)))) {
      const l = nth(1n, ins);
      return xaBeX64TdlJcnt(tail(xs), tdlM, mapPut(cm, l, al_wrap(((cm.has(l) ? (cm.get(l) ?? null) : 0n) + 1n))));
    } else {
      return xaBeX64TdlJcnt(tail(xs), tdlM, cm);
    }
  }
}

/** Replace `(7|8 L)` with the compact latch body whenever `L` has `<= 4` unconditional jump sites. */
// local
function xaBeX64TdlApply(xs: unknown, tdlM: unknown, cm: unknown, acc: unknown, chg: unknown): unknown {
  if ((xs === null)) {
    if (al_truthy(chg)) {
      return reverse(acc);
    } else {
      return null;
    }
  } else {
    const ins = head(xs);
    const op = head(ins);
    if ((((op === 7n) || (op === 8n)) &&
      tdlM.has(nth(1n, ins)) &&
      ((cm.get(nth(1n, ins)) ?? null) <= 4n))) {
      return xaBeX64TdlApply(tail(xs), tdlM, cm, xaRevPrepend((tdlM.get(nth(1n, ins)) ?? null), acc), true);
    } else {
      return xaBeX64TdlApply(tail(xs), tdlM, cm, cons(ins, acc), chg);
    }
  }
}

/** Tail-duplicate compact loop latches (`<= 6` insts) into unconditional `jmp L_latch` sites (`<= 4` copies per latch). */
// local
function xaBeX64TailDupLatch(ir: unknown): unknown {
  const tdlM = xaBeX64TdlScan(ir, 0n, new Map(), new Map());
  if ((al_len(tdlM) === 0n)) {
    return ir;
  } else {
    const cm = xaBeX64TdlJcnt(ir, tdlM, new Map());
    const out = xaBeX64TdlApply(ir, tdlM, cm, null, null);
    if ((out === null)) {
      return ir;
    } else {
      return out;
    }
  }
}

/** Align compact conditional backward-jump loop headers (`<= 32` insts) to 16B and tail-dup compact latches in noguard leaves. */
export function xaBeX64AlignBackedgeLoops(ir0: unknown): unknown {
  const ir = xaBeX64TailDupLatch(ir0);
  const bkM = xaBeX64BkTgtScan(ir, 0n, new Map(), new Map());
  if ((al_len(bkM) === 0n)) {
    return ir;
  } else {
    const out = xaBeX64AlignBkLoop(ir, bkM, true, null, null);
    if ((out === null)) {
      return ir;
    } else {
      return out;
    }
  }
}

/** True when no block in `blks[i..n)` is a `loop-header`, `handler`, or ends in `switch`. */
// local
function xaBeX64DagOkP(blks: unknown, i: bigint, n: bigint): unknown {
  if ((i >= n)) {
    return true;
  } else {
    const b = xaAirVBlkAt(blks, i);
    const at = xaAirBlkAttrs(b);
    const tm = xaAirBlkTerm(b);
    if ((al_truthy(xaAirVHasAttrP(at, "loop-header")) ||
      al_truthy(xaAirVHasAttrP(at, "handler")) ||
      ((!(tm === null)) && al_equal(al_str(xaAirTermOp(tm)), "switch")))) {
      return null;
    } else {
      return xaBeX64DagOkP(blks, al_wrap((i + 1n)), n);
    }
  }
}

/** Push immediate CFG successor block IDs of `targs` onto BFS queue `q` with distance `d1`. */
// local
function xaBeX64BfsPush(targs: unknown, bidx: unknown, d1: bigint, distM: unknown, q: unknown): unknown {
  if ((targs === null)) {
    return cons(distM, q);
  } else {
    const a = head(targs);
    if ((pairp(a) && al_eq(xaAirVOpTag(a), sym("blk-ref")))) {
      const sid = (bidx.get(xaAirVOpArg1(a)) ?? null);
      if (((!(sid === null)) && (!distM.has(sid)))) {
        return xaBeX64BfsPush(tail(targs), bidx, d1, mapPut(distM, sid, d1), cons(sid, q));
      } else {
        return xaBeX64BfsPush(tail(targs), bidx, d1, distM, q);
      }
    } else {
      return xaBeX64BfsPush(tail(targs), bidx, d1, distM, q);
    }
  }
}

/** Compute shortest hop distance from entry block 0 for every reachable block in `blks` (two-stack BFS queue). */
// local
function xaBeX64BfsDist(blks: unknown, bidx: unknown, front: unknown, back: unknown, distM: unknown): unknown {
  if ((front === null)) {
    if ((back === null)) {
      return distM;
    } else {
      return xaBeX64BfsDist(blks, bidx, reverse(back), null, distM);
    }
  } else {
    const bid = head(front);
    const d = (distM.get(bid) ?? null);
    const tm = xaAirBlkTerm(xaAirVBlkAt(blks, bid));
    const r = (
      (tm === null)
        ? cons(distM, back)
        : xaBeX64BfsPush(xaAirTermArgs(tm), bidx, al_wrap((d + 1n)), distM, back)
    );
    return xaBeX64BfsDist(blks, bidx, tail(front), tail(r), head(r));
  }
}

/** Partition `ord` into shallow (`dist <= 4`), deep (`dist > 4`), and cold blocks for large loop-free classifiers. */
// local
function xaBeX64DagPart(ord: unknown, blks: unknown, distM: unknown, sh: unknown, dp: unknown, cd: unknown): unknown {
  if ((ord === null)) {
    return xaAppendFast(reverse(sh), xaAppendFast(reverse(dp), reverse(cd)));
  } else {
    const bid = head(ord);
    const b = xaAirVBlkAt(blks, bid);
    const d = (distM.has(bid) ? (distM.get(bid) ?? null) : 99n);
    if (al_truthy(xaAirVHasAttrP(xaAirBlkAttrs(b), "cold"))) {
      return xaBeX64DagPart(tail(ord), blks, distM, sh, dp, cons(bid, cd));
    } else if ((d <= 4n)) {
      return xaBeX64DagPart(tail(ord), blks, distM, cons(bid, sh), dp, cd);
    } else {
      return xaBeX64DagPart(tail(ord), blks, distM, sh, cons(bid, dp), cd);
    }
  }
}

/** Reorder large loop-free `noguard` DAGs (`nb >= 80`) so shallow fast-path blocks (`dist <= 4`) sit contiguously near entry. */
export function xaBeX64OrderShallowDag(ord: unknown, blks: unknown, airFn: unknown): unknown {
  const nb = xaAirVNblks(blks);
  if (((nb < 80n) ||
    (xaAirFnBlkidx(airFn) === null) ||
    (!(al_truthy(xaAirVHasAttrP(xaAirFnAttrs(airFn), "noguard")))) ||
    (!(al_truthy(xaBeX64DagOkP(blks, 0n, nb)))))) {
    return ord;
  } else {
    const dm = xaBeX64BfsDist(blks, xaAirFnBlkidx(airFn), [0n], null, mapPut(new Map(), 0n, 0n));
    return xaBeX64DagPart(ord, blks, dm, null, null, null);
  }
}

/** True when any instruction in `insts[i..n)` is a volatile memory op (`l.load.vol`, `l.store.vol`, or `"volatile"` attr). */
// local
function xaBeX64BlkHasVolP(insts: unknown, i: bigint, n: bigint): unknown {
  if ((i >= n)) {
    return null;
  } else {
    const ins = xaAirVInstAt(insts, i);
    const op = al_str(xaAirInstOp(ins));
    if ((al_equal(op, "l.load.vol") ||
      al_equal(op, "l.store.vol") ||
      al_truthy(xaAirVHasAttrP(xaAirInstAttrs(ins), "volatile")))) {
      return true;
    } else {
      return xaBeX64BlkHasVolP(insts, al_wrap((i + 1n)), n);
    }
  }
}

/** True when any block in `blks[i..n)` contains a volatile MMIO load or store (disables MIR store-to-load forwarding). */
export function xaBeX64FnHasVolP(blks: unknown, i: bigint, n: bigint): unknown {
  if ((i >= n)) {
    return null;
  } else {
    const insts = xaAirBlkInsts(xaAirVBlkAt(blks, i));
    if (al_truthy(xaBeX64BlkHasVolP(insts, 0n, xaAirVNinsts(insts)))) {
      return true;
    } else {
      return xaBeX64FnHasVolP(blks, al_wrap((i + 1n)), n);
    }
  }
}

/** Strip dead callee-saved `push`/`pop` pairs left behind after post-compact peephole optimization in call-free leaves. */
export function xaBeX64StripDeadPushPop(ir: unknown): unknown {
  const sc = xaBeX64DeadPpScan(ir, 0n, 0n);
  if ((sc === null)) {
    return ir;
  } else {
    const dead = (head(sc) & (tail(sc) ^ -1n));
    if ((dead === 0n)) {
      return ir;
    } else {
      return xaBeX64DeadPpDrop(ir, dead, null);
    }
  }
}

/** Lower a fused 3-instruction 64-bit bit-test + `br` directly into x86-64 `bt r64, r64` + `jb`/`jae`. */
export function xaBeX64LowerFusedBtBr(bid: unknown, prev2: unknown, prev1: unknown, lastIns: unknown, term: unknown, nextBid: unknown, airFn: unknown, ctx: unknown, st: unknown): unknown {
  const targs = xaAirTermArgs(term);
  const cname = xaAirVOpArg1(head(targs));
  const tbref = xaBeX64BrefSubst(cname, 1n, nth(1n, targs));
  const fbref = xaBeX64BrefSubst(cname, 0n, nth(2n, targs));
  const dataMap = al_at(ctx, 1n);
  const locMap = al_at(ctx, 2n);
  const vmap = al_at(ctx, 3n);
  const fr = al_at(ctx, 4n);
  const info = xaBeX64BtTestInfo(prev2, prev1, lastIns, al_at(ctx, 8n), locMap, vmap, fr);
  const cc = nth(0n, info);
  const mop = nth(1n, info);
  const iop = nth(2n, info);
  const mg = nth(3n, info);
  const ig = nth(4n, info);
  const st1 = (((mg >= 0n) && (ig >= 0n)) ? xaBeX64Emit([263n, mg, ig], st) : ((mg >= 0n) ? (() => {
    const __th_1 = st;
    const __th_2 = xaBeX64LoadOpGpr(iop, 11n, locMap, vmap, fr, null, dataMap, __th_1);
    return xaBeX64Emit([263n, mg, 11n], __th_2);
  })() : (() => {
    const __th_1 = st;
    const __th_2 = xaBeX64LoadOpGpr(mop, 11n, locMap, vmap, fr, null, dataMap, __th_1);
    return xaBeX64Emit([263n, 11n, ig], __th_2);
  })()));
  return xaBeX64EmitCcBr(cc, bid, tbref, fbref, nextBid, airFn, ctx, st1);
}

/** Lower `(trap (sym user) arg...)`: 1-arg calls register-passing `rt_err_val(rdi=v)`, others stage argv for `rt_b_error`. */
export function xaBeX64LowerTermTrapUser(targs: unknown, airFn: unknown, locMap: unknown, vmap: unknown, fr: unknown, dataMap: unknown, st: unknown): unknown {
  const argc = xaListLen(targs);
  const nilGcP = (
    (argc > 0n)
      ? (
        al_truthy(xaBeX64FrCountedP(fr))
          ? (
            al_truthy(xaCmodO2P(nth(2n, st)))
              ? (
                (xaBeX64FrNTot(fr) <= 50n)
                  ? (() => {
                    const fblks = xaAirFnBlocks(airFn);
                    return al_bool((!(al_truthy(xaAirRaBlocksHaveHandlerP(fblks, 0n, xaAirVNblks(fblks))))));
                  })()
                  : null
              )
              : null
          )
          : null
      )
      : null
  );
  if ((argc === 1n)) {
    const st1 = xaBeX64LoadOpGpr(head(targs), 7n, locMap, vmap, fr, true, dataMap, st);
    const st2 = (
      al_truthy(nilGcP)
        ? xaBeX64EmitNilGcRange(xaListLen(xaBeX64FrSavedRoots(fr)), xaBeX64FrNTot(fr), st1)
        : st1
    );
    return xaBeX64EmitTrapCall("rt_err_val", fr, st2);
  } else {
    const st1 = xaBeX64StageArgvLoop(targs, 0n, argc, fr, locMap, vmap, dataMap, st);
    const st2 = (
      al_truthy(nilGcP)
        ? xaBeX64EmitNilGcRange(xaListLen(xaBeX64FrSavedRoots(fr)), xaBeX64FrStageStart(fr), st1)
        : st1
    );
    const __th_1 = st2;
    const __th_2 = xaBeX64Emit([4n, 7n, argc], __th_1);
    const __th_3 = xaBeX64Emit(((argc === 0n) ? [4n, 6n, 0n] : [14n, 6n, 5n, xaBeX64StageArgvOff(fr, argc)]), __th_2);
    return xaBeX64EmitTrapCall("rt_b_error", fr, __th_3);
  }
}

/** Build static Alien string object IR `(align8; label lbl; quad-data hdr; quad-data n; ascii s; zero-bytes pad)` for JIT stubs. */
// local
function xaBeX64JitBootStrIr(lbl: unknown, s: unknown): unknown {
  const n = al_len(s);
  const raw = (17n + n);
  const p8 = xaAlign8Pad(raw);
  const hdr = (((raw + p8) * 256n) + 16n);
  return xaNormInsts(
    [
      [sym("align8")],
      [sym("label"), lbl],
      [sym("quad-data"), hdr],
      [sym("quad-data"), n],
      [sym("ascii"), s],
      [sym("zero-bytes"), (1n + p8)]
    ]
  );
}

/**
 * Provide local fallback stubs for Wave S7 trap symbols missing from an older Stage-0 host's `rt_jit_symtab`.
 * Returns `(list top-n udata-n local-lbls ext-tbl)` untouched when the host already exports all needed traps.
 */
export function xaBeX64JitBootTrapPatch(topN: unknown, udataN: unknown, localLbls: unknown, need: unknown, extTbl: unknown, symalist: unknown): unknown {
  const mVal = (al_bool(need.has("rt_err_val")) && al_bool((!extTbl.has("rt_err_val"))));
  const mMa = (al_bool(need.has("rt_err_match_arity")) && al_bool((!extTbl.has("rt_err_match_arity"))));
  const mMf = (al_bool(need.has("rt_err_match_fail")) && al_bool((!extTbl.has("rt_err_match_fail"))));
  if ((!(al_truthy(mVal) || al_truthy(mMa) || al_truthy(mMf)))) {
    return [topN, udataN, localLbls, extTbl];
  } else {
    const exNeed = (() => {
      const m0 = (al_truthy(mVal) ? mapPut(new Map(), "rt_b_error", true) : new Map());
      if ((al_truthy(mMa) || al_truthy(mMf))) {
        return mapPut(m0, "rt_fatal_str", true);
      } else {
        return m0;
      }
    })();
    const ext1 = xaBeX64JitExtNeed(symalist, exNeed, extTbl);
    const sVal = (
      al_truthy(mVal)
        ? [[0n, "rt_err_val"], [18n, 7n], [1n, 6n, 4n], [4n, 7n, 1n], [9n, "rt_b_error"], [75n]]
        : null
    );
    const sMa = (
      al_truthy(mMa)
        ? [[0n, "rt_err_match_arity"], [15n, 7n, ".Ljb_ma"], [11n, 7n, 2n], [7n, "rt_fatal_str"]]
        : null
    );
    const sMf = (
      al_truthy(mMf)
        ? [[0n, "rt_err_match_fail"], [15n, 7n, ".Ljb_mf"], [11n, 7n, 2n], [7n, "rt_fatal_str"]]
        : null
    );
    const dMa = (al_truthy(mMa) ? xaBeX64JitBootStrIr(".Ljb_ma", "Match error: corrupted ADT arity") : null);
    const dMf = (al_truthy(mMf) ? xaBeX64JitBootStrIr(".Ljb_mf", "Match failure") : null);
    const t1 = (al_truthy(mVal) ? cons(sVal, topN) : topN);
    const t2 = (al_truthy(mMa) ? cons(sMa, t1) : t1);
    const t3 = (al_truthy(mMf) ? cons(sMf, t2) : t2);
    const ud1 = xaAppendFast(udataN, xaAppendFast(dMa, dMf));
    const ll1 = (al_truthy(mVal) ? mapPut(localLbls, "rt_err_val", true) : localLbls);
    const ll2 = (al_truthy(mMa) ? mapPut(mapPut(ll1, "rt_err_match_arity", true), ".Ljb_ma", true) : ll1);
    const ll3 = (al_truthy(mMf) ? mapPut(mapPut(ll2, "rt_err_match_fail", true), ".Ljb_mf", true) : ll2);
    return [t3, ud1, ll3, ext1];
  }
}

/**
 * Insert caller `flbl` onto reverse-edge lists of its tail-callees `cs`; return `(cons rev-m bad-p)` where `bad-p` is
 * true if any callee is already absent from `sv-m`.
 */
// local
function xaBeX64SvAddRev(flbl: unknown, cs: unknown, svM: unknown, revM: unknown): unknown {
  if ((cs === null)) {
    return cons(revM, null);
  } else {
    const c = head(cs);
    if ((!svM.has(c))) {
      return cons(revM, true);
    } else {
      const prev = (revM.get(c) ?? null);
      return xaBeX64SvAddRev(flbl, tail(cs), svM, mapPut(revM, c, cons(flbl, prev)));
    }
  }
}

/** Build reverse tail-call graph `rev-m` and initial disqualification worklist `q` in one O(V+E) pass over `deps`. */
// local
function xaBeX64SvBuildRev(deps: unknown, svM: unknown, revM: unknown, q: unknown): unknown {
  if ((deps === null)) {
    return [svM, revM, q];
  } else {
    const ent = head(deps);
    const flbl = head(ent);
    if ((!svM.has(flbl))) {
      return xaBeX64SvBuildRev(tail(deps), svM, revM, q);
    } else {
      const r = xaBeX64SvAddRev(flbl, tail(ent), svM, revM);
      if (al_truthy(tail(r))) {
        return xaBeX64SvBuildRev(tail(deps), mapDel(svM, flbl), head(r), cons(flbl, q));
      } else {
        return xaBeX64SvBuildRev(tail(deps), svM, head(r), q);
      }
    }
  }
}

/** Enqueue all surviving callers `us` of a disqualified callee and remove them from `sv-m`. */
// local
function xaBeX64SvWlStep(us: unknown, svM: unknown, q: unknown): unknown {
  if ((us === null)) {
    return cons(svM, q);
  } else {
    const u = head(us);
    if (svM.has(u)) {
      return xaBeX64SvWlStep(tail(us), mapDel(svM, u), cons(u, q));
    } else {
      return xaBeX64SvWlStep(tail(us), svM, q);
    }
  }
}

/** Propagate single-value disqualifications backwards over `rev-m` in strict O(V+E) time. */
// local
function xaBeX64SvWl(q: unknown, revM: unknown, svM: unknown): unknown {
  if ((q === null)) {
    return svM;
  } else {
    const bad = head(q);
    const us = (revM.get(bad) ?? null);
    if ((us === null)) {
      return xaBeX64SvWl(tail(q), revM, svM);
    } else {
      const r = xaBeX64SvWlStep(us, svM, tail(q));
      return xaBeX64SvWl(tail(r), revM, head(r));
    }
  }
}

/** O(V+E) greatest-fixpoint worklist driver for single-value tail-call analysis. */
export function xaBeX64SvWorklist(deps: unknown, svM: unknown): unknown {
  const br = xaBeX64SvBuildRev(deps, svM, new Map(), null);
  return xaBeX64SvWl(nth(2n, br), nth(1n, br), nth(0n, br));
}

/** True when direct call target `tgt` is guaranteed to return with `gs:[224] == 0`. */
// local
function xaBeX64MvFwdSvP(tgt: unknown, svM: unknown): unknown {
  return (
    stringp(tgt)
      ? al_or(
        xaBeX64PeepRtSvP(tgt),
        () => (al_bool((!(svM === null))) && (al_bool((!(al_eq(svM, true)))) && al_bool(svM.has(tgt))))
      )
      : null
  );
}

/**
 * Zero-alloc prescan for forward MV-known-zero elimination: rejects catch-enter `(71 208 _)` and TC-base loads
 * `(70 _ 0)`, and requires at least one `(150 224 0)` clear plus either an SV call or a second clear.
 */
export function xaBeX64MvFwdPrescan(xs: unknown, svM: unknown, nclr: unknown, hasSv: unknown): unknown {
  if ((xs === null)) {
    return ((nclr >= 1n) ? (al_truthy(hasSv) ? hasSv : al_bool((nclr >= 2n))) : null);
  } else {
    const ins = head(xs);
    const op = head(ins);
    if ((((op === 71n) && (nth(1n, ins) === 208n)) || ((op === 70n) && (nth(2n, ins) === 0n)))) {
      return null;
    } else if (((op === 150n) && (nth(1n, ins) === 224n) && al_equal(nth(2n, ins), 0n))) {
      return xaBeX64MvFwdPrescan(tail(xs), svM, al_wrap((nclr + 1n)), hasSv);
    } else if (((op === 9n) && (!al_truthy(hasSv)) && al_truthy(xaBeX64MvFwdSvP(nth(1n, ins), svM)))) {
      return xaBeX64MvFwdPrescan(tail(xs), svM, nclr, true);
    } else {
      return xaBeX64MvFwdPrescan(tail(xs), svM, nclr, hasSv);
    }
  }
}

/**
 * Single-pass CFG split for forward MV-known-zero analysis: `(list rev-blks lbl-m bad-m)` with each block
 * `(list bid rev-insns succ-lbl ft-p)`. Non-local labels, `ref0` jump-table labels, and address-taken labels enter `bad-m`.
 */
// local
function xaBeX64MvFwdSplit(xs: unknown, bid: unknown, curRev: unknown, nonlbl: unknown, lblM: unknown, badM: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    const acc1 = ((curRev === null) ? acc : cons([bid, curRev, null, null], acc));
    return [acc1, lblM, badM];
  } else {
    const ins = head(xs);
    const r1 = tail(xs);
    const op = head(ins);
    switch (op) {
      case 0n:
      {
        const l = nth(1n, ins);
        const bm1 = (al_truthy(xaBeX64PeepLocalLblP(l)) ? badM : mapPut(badM, l, true));
        if (al_truthy(nonlbl)) {
          const nbid = al_wrap((bid + 1n));
          return xaBeX64MvFwdSplit(r1, nbid, [ins], null, mapPut(lblM, l, nbid), bm1, cons([bid, curRev, null, true], acc));
        } else {
          return xaBeX64MvFwdSplit(r1, bid, cons(ins, curRev), null, mapPut(lblM, l, bid), bm1, acc);
        }
      }
      case 7n:
      case 8n:
      {
        return xaBeX64MvFwdSplit(r1, al_wrap((bid + 1n)), null, null, lblM, badM, cons([bid, cons(ins, curRev), nth(1n, ins), null], acc));
      }
      case 5n:
      case 6n:
      {
        return xaBeX64MvFwdSplit(r1, al_wrap((bid + 1n)), null, null, lblM, badM, cons([bid, cons(ins, curRev), nth(2n, ins), true], acc));
      }
      case 21n:
      case 60n:
      {
        return xaBeX64MvFwdSplit(r1, al_wrap((bid + 1n)), null, null, lblM, badM, cons([bid, cons(ins, curRev), null, null], acc));
      }
      case 15n:
      case 16n:
      case 180n:
      {
        return xaBeX64MvFwdSplit(r1, bid, cons(ins, curRev), true, lblM, mapPut(badM, nth(2n, ins), true), acc);
      }
      case 17n:
      case 47n:
      {
        return xaBeX64MvFwdSplit(r1, bid, cons(ins, curRev), true, lblM, mapPut(badM, nth(1n, ins), true), acc);
      }
      case 9n:
      {
        const tgt = nth(1n, ins);
        const bm1 = (al_truthy(xaBeX64PeepLocalLblP(tgt)) ? mapPut(badM, tgt, true) : badM);
        return xaBeX64MvFwdSplit(r1, bid, cons(ins, curRev), true, lblM, bm1, acc);
      }
      default:
      {
        return xaBeX64MvFwdSplit(r1, bid, cons(ins, curRev), true, lblM, badM, acc);
      }
    }
  }
}

/**
 * Summarize one reversed block's forward effect on `gs:[224]`: `(list bad-lbl-p eff has-clr)` where `eff` is
 * `2` (always zero at exit), `0` (unknown/clobbered at exit), or `1` (identity: preserves entry `mv-zero`).
 */
// local
function xaBeX64MvFwdRevSum(rins: unknown, badM: unknown, svM: unknown, eff: unknown, hasClr: unknown): unknown {
  if ((rins === null)) {
    return [null, eff, hasClr];
  } else {
    const ins = head(rins);
    const op = head(ins);
    if ((op === 0n)) {
      if (badM.has(nth(1n, ins))) {
        return [true, eff, hasClr];
      } else {
        return xaBeX64MvFwdRevSum(tail(rins), badM, svM, eff, hasClr);
      }
    } else if (((op === 150n) && (nth(1n, ins) === 224n))) {
      const is0 = al_equal(nth(2n, ins), 0n);
      return xaBeX64MvFwdRevSum(tail(rins), badM, svM, ((eff === 1n) ? (al_truthy(is0) ? 2n : 0n) : eff), (al_truthy(hasClr) ? hasClr : is0));
    } else if ((!(eff === 1n))) {
      return xaBeX64MvFwdRevSum(tail(rins), badM, svM, eff, hasClr);
    } else if (((op === 71n) && (nth(1n, ins) === 224n))) {
      return xaBeX64MvFwdRevSum(tail(rins), badM, svM, 0n, hasClr);
    } else if ((op === 9n)) {
      return xaBeX64MvFwdRevSum(tail(rins), badM, svM, (al_truthy(xaBeX64MvFwdSvP(nth(1n, ins), svM)) ? 2n : 0n), hasClr);
    } else if (((op === 59n) || (op === 53n) || (op === 54n) || (op === 178n))) {
      return xaBeX64MvFwdRevSum(tail(rins), badM, svM, 0n, hasClr);
    } else {
      return xaBeX64MvFwdRevSum(tail(rins), badM, svM, eff, hasClr);
    }
  }
}

/**
 * Populate dense `eff-v`, `in-v`, `has-pred-v` (length `nb + 1`, slot `nb` is a discard sink), `succs-acc`
 * (ascending because `cur` is descending `nb-1..0`), and `clr-m` in one pass over `rev-blks`, then hand
 * ownership of `in-v` directly to the O(B+E) downward worklist solver.
 */
// local
/** @unique effV: !i64-vec, inV: !i64-vec, hpV: !i64-vec */
function xaBeX64MvFwdPrep(cur: unknown, revBlks: unknown, nb: unknown, lblM: unknown, badM: unknown, svM: unknown, effV: bigint[], inV: bigint[], hpV: bigint[], succsAcc: unknown, clrM: unknown): unknown {
  if ((cur === null)) {
    return xaBeX64MvFwdSeed(0n, nb, revBlks, effV, inV, hpV, xaAirListToVec(succsAcc), clrM, svM, null);
  } else {
    const blk = head(cur);
    const bid = nth(0n, blk);
    const rins = nth(1n, blk);
    const slbl = nth(2n, blk);
    const ftP = nth(3n, blk);
    const sum_2 = xaBeX64MvFwdRevSum(rins, badM, svM, 1n, null);
    const eff = nth(1n, sum_2);
    const in0 = (((bid === 0n) || al_truthy(nth(0n, sum_2))) ? 0n : 1n);
    const cm1 = (al_truthy(nth(2n, sum_2)) ? mapPut(clrM, bid, true) : clrM);
    const ftBid = ((al_truthy(ftP) && (al_wrap((bid + 1n)) < nb)) ? al_wrap((bid + 1n)) : -1n);
    const tb0 = ((slbl === null) ? null : (lblM.get(slbl) ?? null));
    const tbid = ((tb0 === null) ? -1n : tb0);
    const s0 = ((ftBid >= 0n) ? [ftBid] : null);
    const s1 = (((tbid >= 0n) && (!(tbid === ftBid))) ? cons(tbid, s0) : s0);
    return xaBeX64MvFwdPrep(tail(cur), revBlks, nb, lblM, badM, svM, i64VecSet(effV, bid, eff), i64VecSet(inV, bid, in0), i64VecSet(i64VecSet(hpV, ((ftBid >= 0n) ? ftBid : nb), 1n), ((tbid >= 0n) ? tbid : nb), 1n), cons(s1, succsAcc), cm1);
  }
}

/**
 * Seed initial O(B+E) downward worklist with every block whose initial `out[bid] == 0`, forcing `in[bid] = 0`
 * on predecessorless blocks, then run the worklist and emit.
 */
// local
/** @unique inV: !i64-vec */
function xaBeX64MvFwdSeed(i: unknown, nb: unknown, revBlks: unknown, effV: unknown, inV: bigint[], hpV: unknown, succsV: unknown, clrM: unknown, svM: unknown, wl: unknown): unknown {
  if ((i >= nb)) {
    const inFin = xaBeX64MvFwdWl(wl, effV, inV, succsV);
    return xaBeX64MvFwdEmit(revBlks, inFin, clrM, svM, null, null);
  } else {
    const in0 = ((al_vec_ref(hpV, i) === 0n) ? 0n : al_vec_ref(inV, i));
    const eff = al_vec_ref(effV, i);
    const out0 = (al_bool((eff === 0n)) || (al_bool((eff === 1n)) && al_bool((in0 === 0n))));
    return xaBeX64MvFwdSeed(al_wrap((i + 1n)), nb, revBlks, effV, i64VecSet(inV, i, in0), hpV, succsV, clrM, svM, (al_truthy(out0) ? cons(i, wl) : wl));
  }
}

/** Strict O(B+E) monotone downward worklist computing exact GFP `in-v[bid] == 1` iff `gs:[224] == 0` on every path to `bid`. */
// local
/** @unique inV: !i64-vec */
function xaBeX64MvFwdWl(wl: unknown, effV: unknown, inV: bigint[], succsV: unknown): unknown {
  if ((wl === null)) {
    return inV;
  } else {
    return xaBeX64MvFwdProp(al_vec_ref(succsV, head(wl)), tail(wl), effV, inV, succsV);
  }
}

/** Propagate `out[u] == 0` along edges `(u -> v)` in `succs`, tail-continuing into `xa-be-x64-mv-fwd-wl`. */
// local
/** @unique inV: !i64-vec */
function xaBeX64MvFwdProp(succs: unknown, wl: unknown, effV: unknown, inV: bigint[], succsV: unknown): unknown {
  if ((succs === null)) {
    return xaBeX64MvFwdWl(wl, effV, inV, succsV);
  } else {
    const v = head(succs);
    if ((al_vec_ref(inV, v) === 0n)) {
      return xaBeX64MvFwdProp(tail(succs), wl, effV, inV, succsV);
    } else {
      return xaBeX64MvFwdProp(tail(succs), ((al_vec_ref(effV, v) === 1n) ? cons(v, wl) : wl), effV, i64VecSet(inV, v, 0n), succsV);
    }
  }
}

/**
 * Forward rewrite of one block's forward instructions dropping redundant `(150 224 0)` when `mv` is already true;
 * returns `(cons chg rev-insns)`.
 */
// local
function xaBeX64MvFwdRwBlk(insns: unknown, mv: unknown, svM: unknown, chg: unknown, acc: unknown): unknown {
  if ((insns === null)) {
    return cons(chg, acc);
  } else {
    const ins = head(insns);
    const op = head(ins);
    if (((op === 150n) && (nth(1n, ins) === 224n))) {
      if (al_equal(nth(2n, ins), 0n)) {
        if (al_truthy(mv)) {
          return xaBeX64MvFwdRwBlk(tail(insns), true, svM, true, acc);
        } else {
          return xaBeX64MvFwdRwBlk(tail(insns), true, svM, chg, cons(ins, acc));
        }
      } else {
        return xaBeX64MvFwdRwBlk(tail(insns), null, svM, chg, cons(ins, acc));
      }
    } else if (((op === 71n) && (nth(1n, ins) === 224n))) {
      return xaBeX64MvFwdRwBlk(tail(insns), null, svM, chg, cons(ins, acc));
    } else if ((op === 9n)) {
      return xaBeX64MvFwdRwBlk(tail(insns), xaBeX64MvFwdSvP(nth(1n, ins), svM), svM, chg, cons(ins, acc));
    } else if (((op === 59n) || (op === 53n) || (op === 54n) || (op === 178n))) {
      return xaBeX64MvFwdRwBlk(tail(insns), null, svM, chg, cons(ins, acc));
    } else {
      return xaBeX64MvFwdRwBlk(tail(insns), mv, svM, chg, cons(ins, acc));
    }
  }
}

/** Rewrite all blocks in `rev-blks` directly onto forward accumulator `out`, returning `(cons chg out)`. */
// local
function xaBeX64MvFwdEmit(revBlks: unknown, inV: unknown, clrM: unknown, svM: unknown, chg: unknown, out: unknown): unknown {
  if ((revBlks === null)) {
    return cons(chg, out);
  } else {
    const blk = head(revBlks);
    const bid = nth(0n, blk);
    const rins = nth(1n, blk);
    if ((!clrM.has(bid))) {
      return xaBeX64MvFwdEmit(tail(revBlks), inV, clrM, svM, chg, xaRevPrepend(rins, out));
    } else {
      const rw = xaBeX64MvFwdRwBlk(reverse(rins), al_bool((!(al_vec_ref(inV, bid) === 0n))), svM, null, null);
      return xaBeX64MvFwdEmit(tail(revBlks), inV, clrM, svM, (al_truthy(chg) ? chg : head(rw)), xaRevPrepend(tail(rw), out));
    }
  }
}

/** Core O(B+E) forward MV-known-zero elimination driver (returns `ir` eq if no clear was dropped). */
export function xaBeX64MvFwdRun(ir: unknown, ref0: unknown, svM: unknown): unknown {
  const sp = xaBeX64MvFwdSplit(ir, 0n, null, null, new Map(), ref0, null);
  const revBlks = nth(0n, sp);
  const lblM = nth(1n, sp);
  const badM = nth(2n, sp);
  if ((revBlks === null)) {
    return ir;
  } else {
    const nb = al_wrap((nth(0n, head(revBlks)) + 1n));
    const em = xaBeX64MvFwdPrep(revBlks, revBlks, nb, lblM, badM, svM, new Array(al_idx(nb)).fill(1n), new Array(al_idx(nb)).fill(1n), new Array(al_idx(al_wrap((nb + 1n)))).fill(0n), null, new Map());
    if (al_truthy(head(em))) {
      return tail(em);
    } else {
      return ir;
    }
  }
}

/** True when `ins` is a pure x86-64 frame-teardown/callee-saved-restore instruction safe to commute before `(150 224 0)`. */
// local
function xaBeX64MvclrEpiInsP(ins: unknown, tcR15P: unknown): unknown {
  const op = head(ins);
  switch (op) {
    case 1n:
    {
      return (al_equal(nth(1n, ins), 4n) && al_equal(nth(2n, ins), 5n));
    }
    case 11n:
    {
      return al_equal(nth(1n, ins), 4n);
    }
    case 19n:
    {
      const r = nth(1n, ins);
      return (al_bool((!(r === 4n))) && al_bool((!(al_truthy(tcR15P) && (r === 15n)))));
    }
    case 2n:
    {
      const r = nth(1n, ins);
      return (
        al_equal(nth(2n, ins), 5n) &&
        (
          (
            al_bool((r === 3n)) ||
            (
              al_bool((r === 5n)) ||
              (
                al_bool((r === 12n)) ||
                (al_bool((r === 13n)) || (al_bool((r === 14n)) || al_bool((r === 15n))))
              )
            )
          ) &&
          al_bool((!(al_truthy(tcR15P) && (r === 15n))))
        )
      );
    }
    case 106n:
    case 114n:
    {
      return al_equal(nth(2n, ins), 5n);
    }
    default:
    {
      return null;
    }
  }
}

/** Match `[0..12 pure epilogue insns]; (21)` right after `(150 224 0)`, returning `(cons epi-rev rest-after-ret)` or nil. */
// local
function xaBeX64MvclrMatchTail(xs: unknown, tcR15P: unknown, k: unknown, acc: unknown): unknown {
  if (((xs === null) || (k > 12n))) {
    return null;
  } else if (al_equal(head(xs), [21n])) {
    return cons(acc, tail(xs));
  } else if (al_truthy(xaBeX64MvclrEpiInsP(head(xs), tcR15P))) {
    return xaBeX64MvclrMatchTail(tail(xs), tcR15P, al_wrap((k + 1n)), cons(head(xs), acc));
  } else {
    return null;
  }
}

/** Fold `(150 224 0); [epilogue]; (21)` -> `[epilogue]; (7 "__xa_x64_mvclr_ret")` in one IR list; returns `(cons cnt ir2)`. */
// local
function xaBeX64MvclrFoldIr(xs: unknown, tcR15P: unknown, cnt: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return cons(cnt, ((cnt > 0n) ? reverse(acc) : null));
  } else {
    const ins = head(xs);
    const r1 = tail(xs);
    if (al_equal(ins, [150n, 224n, 0n])) {
      const mt = xaBeX64MvclrMatchTail(r1, tcR15P, 0n, null);
      if ((mt === null)) {
        return xaBeX64MvclrFoldIr(r1, tcR15P, cnt, cons(ins, acc));
      } else {
        return xaBeX64MvclrFoldIr(tail(mt), tcR15P, al_wrap((cnt + 1n)), cons([7n, "__xa_x64_mvclr_ret"], xaAppendFast(head(mt), acc)));
      }
    } else {
      return xaBeX64MvclrFoldIr(r1, tcR15P, cnt, cons(ins, acc));
    }
  }
}

/** Fold `(150 224 0); [epilogue]; (21)` across non-ISR `irs`, returning `(cons total-cnt new-irs)`. */
// local
function xaBeX64MvclrFoldIrs(irs: unknown, skipM: unknown, tcR15P: unknown, tot: unknown, acc: unknown): unknown {
  if ((irs === null)) {
    return cons(tot, reverse(acc));
  } else {
    const ir = head(irs);
    const lbl = ((pairp(ir) && (head(head(ir)) === 0n) && stringp(nth(1n, head(ir)))) ? nth(1n, head(ir)) : "");
    if (((!(skipM === null)) && skipM.has(lbl))) {
      return xaBeX64MvclrFoldIrs(tail(irs), skipM, tcR15P, tot, cons(ir, acc));
    } else {
      const r = xaBeX64MvclrFoldIr(ir, tcR15P, 0n, null);
      return xaBeX64MvclrFoldIrs(tail(irs), skipM, tcR15P, al_wrap((tot + head(r))), cons(((tail(r) === null) ? ir : tail(r)), acc));
    }
  }
}

/**
 * Under `-Os --lib` (non-`-g`), fold remaining `movq $0, %gs:0xe0; [epilogue]; ret` tails across `(rt-irs, u-irs)`
 * into `jmp __xa_x64_mvclr_ret` when `>= 2` sites qualify; returns `(list rt-irs2 u-irs2 stub-ir)`.
 */
export function xaBeX64OutlineMvclrRetSkip(rtIrs: unknown, uIrs: unknown, skipM: unknown, tcR15P: unknown): unknown {
  const r1 = xaBeX64MvclrFoldIrs(rtIrs, skipM, tcR15P, 0n, null);
  const r2 = xaBeX64MvclrFoldIrs(uIrs, skipM, tcR15P, head(r1), null);
  if ((head(r2) < 2n)) {
    return [rtIrs, uIrs, null];
  } else {
    return [tail(r1), tail(r2), [[0n, "__xa_x64_mvclr_ret"], [150n, 224n, 0n], [21n]]];
  }
}

/** Collect label map of x86-64 `"isr"` functions so `-Os --lib` tail-outlining never rewrites ISR exits. */
export function xaBeX64IsrLbls(funcs: unknown, fnLblMap: unknown, m: unknown): unknown {
  if ((funcs === null)) {
    return m;
  } else {
    const fn = head(funcs);
    return xaBeX64IsrLbls(tail(funcs), fnLblMap, (
      al_truthy(xaAirVHasAttrP(xaAirFnAttrs(fn), "isr"))
        ? mapPut(m, xaBeX64FnLbl(xaAirFnName(fn), fnLblMap), true)
        : m
    ));
  }
}

/**
 * Emit VEX lane-loader for `rt_r4_macc_u8_hw` AVX2 path: loads 16 u8s from `[r11]` with stride `r10` into `xmm2`,
 * using masks in `xmm6` (even), `xmm7` (dup-even), `xmm8` (stride-4), `xmm11..13` (stride-3), clobbering `rax, xmm3..5`.
 */
// local
function xaR4xMaccLoadAvx(acc: unknown): unknown {
  const a0 = xaAsm(
    acc,
    cmpRi(10n, 1n),
    jcc("e", 11n),
    cmpRi(10n, -4n),
    jcc("e", 12n),
    cmpRi(10n, -2n),
    jcc("e", 13n),
    cmpRi(10n, 0n),
    jcc("e", 14n),
    cmpRi(10n, 2n),
    jcc("e", 15n),
    cmpRi(10n, 4n),
    jcc("e", 16n),
    jmp(17n)
  );
  const a1 = xaAsm(xaR4xVxmmMem(xaAsm(a0, label(11n)), null, 2n, 11n, 0n), addRi(11n, 16n), jmp(18n));
  const a2 = xaAsm(
    xaR4xVex(xaR4xVxmmMem(xaAsm(a1, label(12n)), null, 2n, 11n, 0n), 2n, 0n, 0n, 2n, 0n, 2n, 7n, -1n),
    addRi(11n, 16n),
    jmp(18n)
  );
  const a3 = xaAsm(
    xaR4xVex(xaR4xVmovqXm(xaAsm(a2, label(13n)), 2n, 11n), 1n, 0n, 0n, 2n, 96n, 2n, 2n, -1n),
    addRi(11n, 8n),
    jmp(18n)
  );
  const a4 = xaAsm(
    xaR4xVex(
      xaR4xVmovqXr(xaAsm(a3, label(14n), movzxRm8(0n, 11n, 0n)), 2n, 0n),
      2n,
      0n,
      0n,
      0n,
      120n,
      2n,
      2n,
      -1n
    ),
    jmp(18n)
  );
  const a5 = xaR4xVex(
    xaR4xVex(
      xaR4xVxmmMem(xaR4xVxmmMem(xaAsm(a4, label(15n)), null, 2n, 11n, 0n), null, 3n, 11n, 16n),
      2n,
      0n,
      0n,
      2n,
      0n,
      2n,
      6n,
      -1n
    ),
    2n,
    0n,
    0n,
    3n,
    0n,
    3n,
    6n,
    -1n
  );
  const a6 = xaAsm(xaR4xVex(a5, 1n, 0n, 0n, 2n, 108n, 2n, 3n, -1n), addRi(11n, 32n), jmp(18n));
  const a7 = xaR4xVxmmMem(
    xaR4xVxmmMem(
      xaR4xVxmmMem(xaR4xVxmmMem(xaAsm(a6, label(16n)), null, 2n, 11n, 0n), null, 3n, 11n, 16n),
      null,
      4n,
      11n,
      32n
    ),
    null,
    5n,
    11n,
    48n
  );
  const a8 = xaR4xVex(
    xaR4xVex(
      xaR4xVex(xaR4xVex(a7, 2n, 0n, 0n, 2n, 0n, 2n, 8n, -1n), 2n, 0n, 0n, 3n, 0n, 3n, 8n, -1n),
      2n,
      0n,
      0n,
      4n,
      0n,
      4n,
      8n,
      -1n
    ),
    2n,
    0n,
    0n,
    5n,
    0n,
    5n,
    8n,
    -1n
  );
  const a9 = xaAsm(
    xaR4xVex(
      xaR4xVex(xaR4xVex(a8, 1n, 0n, 0n, 2n, 98n, 2n, 3n, -1n), 1n, 0n, 0n, 4n, 98n, 4n, 5n, -1n),
      1n,
      0n,
      0n,
      2n,
      108n,
      2n,
      4n,
      -1n
    ),
    addRi(11n, 64n),
    jmp(18n)
  );
  const aa = xaR4xVxmmMem(
    xaR4xVxmmMem(xaR4xVxmmMem(xaAsm(a9, label(17n)), null, 2n, 11n, 0n), null, 3n, 11n, 16n),
    null,
    4n,
    11n,
    32n
  );
  const ab = xaR4xVex(
    xaR4xVex(xaR4xVex(aa, 2n, 0n, 0n, 2n, 0n, 2n, 11n, -1n), 2n, 0n, 0n, 3n, 0n, 3n, 12n, -1n),
    2n,
    0n,
    0n,
    4n,
    0n,
    4n,
    13n,
    -1n
  );
  return xaAsm(
    xaR4xVex(xaR4xVex(ab, 1n, 0n, 0n, 2n, 235n, 2n, 3n, -1n), 1n, 0n, 0n, 2n, 235n, 2n, 4n, -1n),
    addRi(11n, 48n),
    label(18n)
  );
}

/** Emit one contiguous stride-1 lane accumulation for `rt_r4_macc_u8_hw` AVX2 fast path (16 u8s from [preg] * cymm). */
// local
function xaR4xMaccSt1Lane(acc: unknown, preg: unknown, cymm: unknown): unknown {
  const a0 = xaAsm(xaR4xVxmmMem(acc, null, 2n, preg, 0n), addRi(preg, 16n));
  const a1 = xaR4xVex(
    xaR4xVex(xaR4xVex(a0, 2n, 0n, 1n, 0n, 49n, 3n, 2n, -1n), 2n, 0n, 1n, 3n, 64n, 3n, cymm, -1n),
    1n,
    0n,
    1n,
    0n,
    254n,
    0n,
    3n,
    -1n
  );
  return xaR4xVex(
    xaR4xVex(
      xaR4xVex(xaR4xVex(a1, 1n, 0n, 0n, 4n, 115n, 3n, 2n, 8n), 2n, 0n, 1n, 0n, 49n, 4n, 4n, -1n),
      2n,
      0n,
      1n,
      4n,
      64n,
      4n,
      cymm,
      -1n
    ),
    1n,
    0n,
    1n,
    1n,
    254n,
    1n,
    4n,
    -1n
  );
}

/** Emit register-resident all-stride-1 AVX2 fast path for `rt_r4_macc_u8_hw` (nl in 2..4, zero stack/branch loop). */
// local
function xaR4xMaccAvxSt1(acc: unknown): unknown {
  const a0 = xaAsm(
    acc,
    movRm(3n, 2n, 0n),
    cmpRi(3n, 2n),
    jcc("b", 34n),
    cmpRi(3n, 4n),
    jcc("a", 34n),
    movRm(0n, 2n, 48n),
    cmpRi(0n, 1n),
    jcc("ne", 34n),
    movRm(0n, 2n, 56n),
    cmpRi(0n, 1n),
    jcc("ne", 34n),
    cmpRi(3n, 3n),
    jcc("b", 35n),
    movRm(0n, 2n, 64n),
    cmpRi(0n, 1n),
    jcc("ne", 34n),
    cmpRi(3n, 4n),
    jcc("b", 35n),
    movRm(0n, 2n, 72n),
    cmpRi(0n, 1n),
    jcc("ne", 34n),
    label(35n),
    movRm(8n, 6n, 0n),
    movRm(9n, 6n, 8n)
  );
  const a1 = xaR4xVex(xaR4xVmovqXr(xaAsm(a0, movRm(0n, 2n, 16n)), 11n, 0n), 2n, 0n, 1n, 0n, 88n, 11n, 11n, -1n);
  const a2 = xaR4xVex(xaR4xVmovqXr(xaAsm(a1, movRm(0n, 2n, 24n)), 12n, 0n), 2n, 0n, 1n, 0n, 88n, 12n, 12n, -1n);
  const a3 = xaR4xVex(
    xaR4xVmovqXr(
      xaAsm(a2, cmpRi(3n, 3n), jcc("b", 31n), movRm(10n, 6n, 16n), movRm(0n, 2n, 32n)),
      13n,
      0n
    ),
    2n,
    0n,
    1n,
    0n,
    88n,
    13n,
    13n,
    -1n
  );
  const a4 = xaR4xVex(
    xaR4xVmovqXr(
      xaAsm(a3, cmpRi(3n, 4n), jcc("b", 31n), movRm(11n, 6n, 24n), movRm(0n, 2n, 40n)),
      14n,
      0n
    ),
    2n,
    0n,
    1n,
    0n,
    88n,
    14n,
    14n,
    -1n
  );
  const a5 = xaR4xVex(
    xaR4xVex(xaAsm(a4, label(31n)), 1n, 0n, 1n, 0n, 111n, 0n, 9n, -1n),
    1n,
    0n,
    1n,
    0n,
    111n,
    1n,
    9n,
    -1n
  );
  const a6 = xaR4xMaccSt1Lane(xaR4xMaccSt1Lane(a5, 8n, 11n), 9n, 12n);
  const a7 = xaR4xMaccSt1Lane(xaAsm(a6, cmpRi(3n, 2n), jcc("e", 33n)), 10n, 13n);
  const a8 = xaR4xMaccSt1Lane(xaAsm(a7, cmpRi(3n, 3n), jcc("e", 33n)), 11n, 14n);
  const a9 = xaR4xVex(
    xaR4xVex(
      xaR4xVex(
        xaR4xVex(
          xaR4xVex(
            xaR4xVex(xaAsm(a8, label(33n)), 1n, 0n, 1n, 0n, 226n, 0n, 10n, -1n),
            1n,
            0n,
            1n,
            1n,
            226n,
            1n,
            10n,
            -1n
          ),
          1n,
          0n,
          1n,
          0n,
          107n,
          0n,
          1n,
          -1n
        ),
        3n,
        1n,
        1n,
        0n,
        0n,
        0n,
        0n,
        216n
      ),
      1n,
      0n,
      1n,
      0n,
      103n,
      0n,
      0n,
      -1n
    ),
    3n,
    1n,
    1n,
    0n,
    0n,
    0n,
    0n,
    216n
  );
  return xaAsm(
    xaR4xVxmmMem(a9, true, 0n, 7n, 0n),
    addRi(7n, 16n),
    subRi(1n, 16n),
    jcc("ne", 31n),
    vzeroupper(),
    jmp(29n),
    label(34n)
  );
}

/** Emit 16-pixel AVX2 `vpshufb` + `vpmaddwd` + shift/pack/store body for packed RGB24/RGBA (`ymm2`=px0..7, `ymm3`=px8..15). */
// local
function xaR4xMaccRgbAvxStep(acc: unknown, mrg0: unknown, mb0: unknown, mrg1: unknown, mb1: unknown): unknown {
  const a0 = xaR4xVex(
    xaR4xVex(
      xaR4xVex(xaR4xVex(acc, 2n, 0n, 1n, 2n, 0n, 0n, mrg0, -1n), 2n, 0n, 1n, 2n, 0n, 2n, mb0, -1n),
      2n,
      0n,
      1n,
      3n,
      0n,
      1n,
      mrg1,
      -1n
    ),
    2n,
    0n,
    1n,
    3n,
    0n,
    3n,
    mb1,
    -1n
  );
  const a1 = xaR4xVex(
    xaR4xVex(
      xaR4xVex(xaR4xVex(a0, 1n, 0n, 1n, 0n, 245n, 0n, 6n, -1n), 1n, 0n, 1n, 2n, 245n, 2n, 7n, -1n),
      1n,
      0n,
      1n,
      1n,
      245n,
      1n,
      6n,
      -1n
    ),
    1n,
    0n,
    1n,
    3n,
    245n,
    3n,
    7n,
    -1n
  );
  const a2 = xaR4xVex(
    xaR4xVex(
      xaR4xVex(xaR4xVex(a1, 1n, 0n, 1n, 0n, 254n, 0n, 2n, -1n), 1n, 0n, 1n, 1n, 254n, 1n, 3n, -1n),
      1n,
      0n,
      1n,
      0n,
      254n,
      0n,
      9n,
      -1n
    ),
    1n,
    0n,
    1n,
    1n,
    254n,
    1n,
    9n,
    -1n
  );
  const a3 = xaR4xVex(
    xaR4xVex(
      xaR4xVex(
        xaR4xVex(
          xaR4xVex(xaR4xVex(a2, 1n, 0n, 1n, 0n, 226n, 0n, 10n, -1n), 1n, 0n, 1n, 1n, 226n, 1n, 10n, -1n),
          1n,
          0n,
          1n,
          0n,
          107n,
          0n,
          1n,
          -1n
        ),
        3n,
        1n,
        1n,
        0n,
        0n,
        0n,
        0n,
        216n
      ),
      1n,
      0n,
      1n,
      0n,
      103n,
      0n,
      0n,
      -1n
    ),
    3n,
    1n,
    1n,
    0n,
    0n,
    0n,
    0n,
    216n
  );
  return xaR4xVxmmMem(a3, true, 0n, 7n, 0n);
}

/**
 * Emit shared packed RGB24/BGR24 (st==3) & RGBA/BGRA (st==4) narrow-coeff header check (|c_k| <= 32767);
 * leaves base in r8, stride in r10, packed `(c0 | c1<<16)` in r0, `c2&65535` in r11; else jumps to `lfb`.
 */
// local
function xaR4xMaccRgbHdr(acc: unknown, l0: unknown, l1: unknown, l2: unknown, lfb: unknown): unknown {
  return xaAsm(
    acc,
    movRm(3n, 2n, 0n),
    cmpRi(3n, 3n),
    jcc("ne", lfb),
    movRm(10n, 2n, 48n),
    movRm(0n, 2n, 56n),
    cmpRr(10n, 0n),
    jcc("ne", lfb),
    movRm(0n, 2n, 64n),
    cmpRr(10n, 0n),
    jcc("ne", lfb),
    cmpRi(10n, 3n),
    jcc("e", l0),
    cmpRi(10n, 4n),
    jcc("ne", lfb),
    label(l0),
    movRm(8n, 6n, 0n),
    movRm(9n, 6n, 8n),
    movRm(11n, 6n, 16n),
    movRr(0n, 8n),
    addRi(0n, 1n),
    cmpRr(9n, 0n),
    jcc("ne", l1),
    addRi(0n, 1n),
    cmpRr(11n, 0n),
    jcc("ne", lfb),
    movRm(3n, 2n, 16n),
    movRm(0n, 2n, 24n),
    movRm(11n, 2n, 32n),
    jmp(l2),
    label(l1),
    movRr(0n, 11n),
    addRi(0n, 1n),
    cmpRr(9n, 0n),
    jcc("ne", lfb),
    addRi(0n, 1n),
    cmpRr(8n, 0n),
    jcc("ne", lfb),
    movRr(8n, 11n),
    movRm(3n, 2n, 32n),
    movRm(0n, 2n, 24n),
    movRm(11n, 2n, 16n),
    label(l2),
    movRr(9n, 3n),
    addRi(9n, 32767n),
    cmpRi(9n, 65534n),
    jcc("a", lfb),
    movRr(9n, 0n),
    addRi(9n, 32767n),
    cmpRi(9n, 65534n),
    jcc("a", lfb),
    movRr(9n, 11n),
    addRi(9n, 32767n),
    cmpRi(9n, 65534n),
    jcc("a", lfb),
    andRi(0n, 65535n),
    shlRi(0n, 16n),
    andRi(3n, 65535n),
    addRr(0n, 3n),
    andRi(11n, 65535n)
  );
}

/** Store RGB24 (st==3, 64 B) or RGBA (st==4, 32 B) deinterleave `pshufb` masks onto `[rsp+0..]`. */
// local
function xaR4xMaccRgbMasks(acc: unknown, st4P: unknown): unknown {
  if (al_truthy(st4P)) {
    return xaR4xSt32s(
      xaR4xSt32s(acc, 0n, 0n, [-2147385344n, -2147123196n, -2146861048n, -2146598900n]),
      0n,
      16n,
      [-2139062270n, -2139062266n, -2139062262n, -2139062258n]
    );
  } else {
    return xaR4xSt32s(
      xaR4xSt32s(
        xaR4xSt32s(
          xaR4xSt32s(acc, 0n, 0n, [-2147385344n, -2147188733n, -2146992122n, -2146795511n]),
          0n,
          16n,
          [-2139062270n, -2139062267n, -2139062264n, -2139062261n]
        ),
        0n,
        32n,
        [-2147123196n, -2146926585n, -2146729974n, -2146533363n]
      ),
      0n,
      48n,
      [-2139062266n, -2139062263n, -2139062260n, -2139062257n]
    );
  }
}

/** Emit single-pass packed RGB24 (st==3) & RGBA (st==4) 3-lane narrow-coeff AVX2 fast path (16 px/iter via vpmaddwd). */
// local
function xaR4xMaccAvxRgb(acc: unknown): unknown {
  const a0 = xaR4xMaccRgbHdr(acc, 40n, 47n, 41n, 59n);
  const a1 = xaR4xVex(
    xaR4xVmovqXr(xaR4xVex(xaR4xVmovqXr(a0, 6n, 0n), 2n, 0n, 1n, 0n, 88n, 6n, 6n, -1n), 7n, 11n),
    2n,
    0n,
    1n,
    0n,
    88n,
    7n,
    7n,
    -1n
  );
  const a2 = xaR4xMaccRgbMasks(xaAsm(a1, cmpRi(10n, 4n), jcc("e", 44n)), null);
  const a3 = xaR4xVxmmMem(
    xaR4xVxmmMem(
      xaR4xVxmmMem(xaR4xVxmmMem(a2, null, 11n, 4n, 0n), null, 12n, 4n, 16n),
      null,
      13n,
      4n,
      32n
    ),
    null,
    14n,
    4n,
    48n
  );
  const a4 = xaR4xVex(
    xaR4xVex(
      xaR4xVex(xaR4xVex(a3, 3n, 0n, 1n, 11n, 56n, 11n, 11n, 1n), 3n, 0n, 1n, 12n, 56n, 12n, 12n, 1n),
      3n,
      0n,
      1n,
      11n,
      56n,
      13n,
      13n,
      1n
    ),
    3n,
    0n,
    1n,
    12n,
    56n,
    14n,
    14n,
    1n
  );
  const a5 = xaR4xVex(
    xaR4xVxmmMem(xaR4xVxmmMem(xaAsm(a4, label(42n)), null, 2n, 8n, 0n), null, 4n, 8n, 12n),
    3n,
    0n,
    1n,
    2n,
    56n,
    2n,
    4n,
    1n
  );
  const a6 = xaR4xVex(
    xaR4xVxmmMem(xaR4xVxmmMem(a5, null, 3n, 8n, 24n), null, 5n, 8n, 32n),
    3n,
    0n,
    1n,
    3n,
    56n,
    3n,
    5n,
    1n
  );
  const a7 = xaR4xMaccRgbMasks(xaAsm(
    xaR4xMaccRgbAvxStep(a6, 11n, 12n, 13n, 14n),
    addRi(8n, 48n),
    addRi(7n, 16n),
    subRi(1n, 16n),
    jcc("ne", 42n),
    vzeroupper(),
    jmp(29n),
    label(44n)
  ), true);
  const a8 = xaR4xVex(
    xaR4xVex(
      xaR4xVxmmMem(xaR4xVxmmMem(a7, null, 11n, 4n, 0n), null, 12n, 4n, 16n),
      3n,
      0n,
      1n,
      11n,
      56n,
      11n,
      11n,
      1n
    ),
    3n,
    0n,
    1n,
    12n,
    56n,
    12n,
    12n,
    1n
  );
  const a9 = xaR4xMaccRgbAvxStep(xaAsm(a8, label(45n), vmovdquYm(2n, 8n, 0n), vmovdquYm(3n, 8n, 32n)), 11n, 12n, 11n, 12n);
  return xaAsm(
    a9,
    addRi(8n, 64n),
    addRi(7n, 16n),
    subRi(1n, 16n),
    jcc("ne", 45n),
    vzeroupper(),
    jmp(29n),
    label(59n)
  );
}

/** Emit `rt_r4_macc_u8_hw(rdi=dst, rsi=ptrs, rdx=spec, rcx=cnt16, r8=mode) -> rax=0` AVX2 body (mode==2). */
// local
function xaR4xMaccAvxBody(acc: unknown): unknown {
  const a3 = xaR4xVmovqXr(
    xaAsm(
      xaR4xVex(xaR4xVmovqXr(xaAsm(acc, movRm(0n, 2n, 80n)), 9n, 0n), 2n, 0n, 1n, 0n, 88n, 9n, 9n, -1n),
      movRm(0n, 2n, 88n)
    ),
    10n,
    0n
  );
  const as = xaR4xMaccAvxRgb(xaR4xMaccAvxSt1(a3));
  const a0 = xaR4xSt32s(
    xaR4xSt32s(
      xaR4xSt32s(
        xaR4xSt32s(
          xaR4xSt32s(
            xaR4xSt32s(as, 0n, 0n, [100925952n, 235670024n, -2139062144n, -2139062144n]),
            0n,
            16n,
            [33685504n, 101057540n, 168429576n, 235801612n]
          ),
          0n,
          32n,
          [201851904n, -2139062144n, -2139062144n, -2139062144n]
        ),
        0n,
        48n,
        [151388928n, -2139091188n, -2139062144n, -2139062144n]
      ),
      0n,
      64n,
      [-2139062144n, 84050048n, -2146563320n, -2139062144n]
    ),
    0n,
    80n,
    [-2139062144n, -2139062144n, 25198720n, 218760964n]
  );
  const a1 = xaR4xVxmmMem(
    xaR4xVxmmMem(
      xaR4xVxmmMem(
        xaR4xVxmmMem(xaR4xVxmmMem(xaR4xVxmmMem(a0, null, 6n, 4n, 0n), null, 7n, 4n, 16n), null, 8n, 4n, 32n),
        null,
        11n,
        4n,
        48n
      ),
      null,
      12n,
      4n,
      64n
    ),
    null,
    13n,
    4n,
    80n
  );
  const a4 = xaAsm(
    xaR4xVex(
      xaR4xVex(
        xaAsm(
          a1,
          movRm(0n, 6n, 0n),
          movMr(4n, 96n, 0n),
          movRm(0n, 6n, 8n),
          movMr(4n, 104n, 0n),
          movRm(0n, 6n, 16n),
          movMr(4n, 112n, 0n),
          movRm(0n, 6n, 24n),
          movMr(4n, 120n, 0n),
          label(1n)
        ),
        1n,
        0n,
        1n,
        0n,
        111n,
        0n,
        9n,
        -1n
      ),
      1n,
      0n,
      1n,
      0n,
      111n,
      1n,
      9n,
      -1n
    ),
    xorRr(9n, 9n),
    label(2n),
    movRr(0n, 9n),
    shlRi(0n, 3n),
    addRr(0n, 4n),
    movRm(11n, 0n, 96n),
    movRr(0n, 9n),
    shlRi(0n, 3n),
    addRr(0n, 2n),
    movRm(10n, 0n, 48n)
  );
  const a5 = xaR4xMaccLoadAvx(a4);
  const a6 = xaAsm(
    a5,
    movRr(0n, 9n),
    shlRi(0n, 3n),
    addRr(0n, 4n),
    movMr(0n, 96n, 11n),
    movRr(0n, 9n),
    shlRi(0n, 3n),
    addRr(0n, 2n),
    movRm(0n, 0n, 16n)
  );
  const a7 = xaR4xVex(xaR4xVmovqXr(a6, 5n, 0n), 2n, 0n, 1n, 0n, 88n, 5n, 5n, -1n);
  const a8 = xaR4xVex(
    xaR4xVex(xaR4xVex(a7, 2n, 0n, 1n, 0n, 49n, 3n, 2n, -1n), 2n, 0n, 1n, 3n, 64n, 3n, 5n, -1n),
    1n,
    0n,
    1n,
    0n,
    254n,
    0n,
    3n,
    -1n
  );
  const a9 = xaR4xVex(
    xaR4xVex(
      xaR4xVex(xaR4xVex(a8, 1n, 0n, 0n, 4n, 115n, 3n, 2n, 8n), 2n, 0n, 1n, 0n, 49n, 4n, 4n, -1n),
      2n,
      0n,
      1n,
      4n,
      64n,
      4n,
      5n,
      -1n
    ),
    1n,
    0n,
    1n,
    1n,
    254n,
    1n,
    4n,
    -1n
  );
  const aa = xaAsm(a9, addRi(9n, 1n), movRm(0n, 2n, 0n), cmpRr(9n, 0n), jcc("b", 2n));
  const ab = xaR4xVex(
    xaR4xVex(
      xaR4xVex(
        xaR4xVex(
          xaR4xVex(xaR4xVex(aa, 1n, 0n, 1n, 0n, 226n, 0n, 10n, -1n), 1n, 0n, 1n, 1n, 226n, 1n, 10n, -1n),
          1n,
          0n,
          1n,
          0n,
          107n,
          0n,
          1n,
          -1n
        ),
        3n,
        1n,
        1n,
        0n,
        0n,
        0n,
        0n,
        216n
      ),
      1n,
      0n,
      1n,
      0n,
      103n,
      0n,
      0n,
      -1n
    ),
    3n,
    1n,
    1n,
    0n,
    0n,
    0n,
    0n,
    216n
  );
  return xaAsm(
    xaR4xVxmmMem(ab, true, 0n, 7n, 0n),
    addRi(7n, 16n),
    subRi(1n, 16n),
    jcc("ne", 1n),
    vzeroupper(),
    jmp(29n)
  );
}

/** Emit one 4-pixel SSSE3 `pshufb` + `pmaddwd` + shift chunk from `[r8 + off]` into `dst-xmm`. */
// local
function xaR4xMaccSseQ(acc: unknown, dstXmm: unknown, off: unknown, mrg: unknown, mb: unknown): unknown {
  const a0 = xaAsm(acc, movdquXm(dstXmm, 8n, off), movdqaXx(3n, dstXmm));
  const a1 = xaR4xSse38(xaR4xSse38(a0, 0n, dstXmm, mrg), 0n, 3n, mb);
  const a2 = xaR4xSse2(xaR4xSse2(a1, 245n, dstXmm, 6n), 245n, 3n, 7n);
  return xaR4xSse2(xaR4xSse2(xaR4xSse2(a2, 254n, dstXmm, 3n), 254n, dstXmm, 9n), 226n, dstXmm, 10n);
}

/** Emit single-pass packed RGB24 (st==3) & RGBA (st==4) SSSE3 fast path (16 px/iter, mode==1 so |c_k| <= 32767). */
// local
function xaR4xMaccSseRgb(acc: unknown): unknown {
  const a0 = xaAsm(
    xaR4xMaccRgbHdr(acc, 60n, 67n, 61n, 69n),
    movqXr(6n, 0n),
    pshufdXxi(6n, 6n, 0n),
    movqXr(7n, 11n),
    pshufdXxi(7n, 7n, 0n),
    movRm(0n, 2n, 80n),
    movqXr(9n, 0n),
    pshufdXxi(9n, 9n, 0n),
    movRm(0n, 2n, 88n),
    movqXr(10n, 0n),
    cmpRi(10n, 4n),
    jcc("e", 64n)
  );
  const a1 = xaAsm(
    xaR4xMaccRgbMasks(a0, null),
    movdquXm(11n, 4n, 0n),
    movdquXm(12n, 4n, 16n),
    movdquXm(13n, 4n, 32n),
    movdquXm(14n, 4n, 48n),
    label(62n)
  );
  const a2 = xaR4xMaccSseQ(xaR4xMaccSseQ(xaR4xMaccSseQ(xaR4xMaccSseQ(a1, 0n, 0n, 11n, 12n), 1n, 12n, 11n, 12n), 4n, 24n, 11n, 12n), 5n, 32n, 13n, 14n);
  const a3 = xaAsm(
    xaR4xMaccRgbMasks(xaAsm(
      xaR4xSse2(xaR4xSse2(xaR4xSse2(a2, 107n, 0n, 1n), 107n, 4n, 5n), 103n, 0n, 4n),
      movdquMx(7n, 0n, 0n),
      addRi(8n, 48n),
      addRi(7n, 16n),
      subRi(1n, 16n),
      jcc("ne", 62n),
      jmp(29n),
      label(64n)
    ), true),
    movdquXm(11n, 4n, 0n),
    movdquXm(12n, 4n, 16n),
    label(65n)
  );
  const a4 = xaR4xMaccSseQ(xaR4xMaccSseQ(xaR4xMaccSseQ(xaR4xMaccSseQ(a3, 0n, 0n, 11n, 12n), 1n, 16n, 11n, 12n), 4n, 32n, 11n, 12n), 5n, 48n, 11n, 12n);
  return xaAsm(
    xaR4xSse2(xaR4xSse2(xaR4xSse2(a4, 107n, 0n, 1n), 107n, 4n, 5n), 103n, 0n, 4n),
    movdquMx(7n, 0n, 0n),
    addRi(8n, 64n),
    addRi(7n, 16n),
    subRi(1n, 16n),
    jcc("ne", 65n),
    jmp(29n),
    label(69n)
  );
}

/** Emit SSSE3 narrow-coeff body for `rt_r4_macc_u8_hw` (mode==1, |c_k| <= 32767, 16 B/iter RGB24/RGBA + 8 B/iter generic). */
// local
function xaR4xMaccSseBody(acc: unknown): unknown {
  const a0 = xaAsm(
    xaR4xMaccSseRgb(xaAsm(acc, label(20n))),
    movRm(0n, 6n, 0n),
    movMr(4n, 96n, 0n),
    movRm(0n, 6n, 8n),
    movMr(4n, 104n, 0n),
    movRm(0n, 6n, 16n),
    movMr(4n, 112n, 0n),
    movRm(0n, 6n, 24n),
    movMr(4n, 120n, 0n),
    movRm(0n, 2n, 80n),
    movqXr(9n, 0n),
    pshufdXxi(9n, 9n, 0n),
    movRm(0n, 2n, 88n),
    movqXr(10n, 0n),
    pxorXx(11n, 11n),
    label(21n),
    movdqaXx(0n, 9n),
    movdqaXx(1n, 9n),
    xorRr(9n, 9n),
    label(22n),
    movRr(0n, 9n),
    shlRi(0n, 3n),
    addRr(0n, 4n),
    movRm(11n, 0n, 96n),
    movRr(0n, 9n),
    shlRi(0n, 3n),
    addRr(0n, 2n),
    movRm(10n, 0n, 48n),
    xorRr(0n, 0n),
    label(23n),
    cmpRi(10n, 0n),
    jcc("e", 24n),
    cmpRi(10n, 0n),
    jcc("g", 25n),
    movRr(3n, 0n),
    shrRi(3n, 1n),
    cmpRi(10n, -4n),
    jcc("ne", 26n),
    addRr(3n, 3n),
    jmp(26n),
    label(24n),
    xorRr(3n, 3n),
    jmp(26n),
    label(25n),
    movRr(3n, 0n),
    imulRr(3n, 10n),
    label(26n),
    addRr(3n, 11n),
    movzxRm8(3n, 3n, 0n),
    movMr8(4n, 64n, 3n),
    addRi(4n, 1n),
    addRi(0n, 1n),
    cmpRi(0n, 8n),
    jcc("b", 23n),
    subRi(4n, 8n),
    cmpRi(10n, 0n),
    jcc("e", 27n),
    cmpRi(10n, 0n),
    jcc("g", 28n),
    movRi(3n, 4n),
    cmpRi(10n, -4n),
    jcc("ne", 30n),
    movRi(3n, 8n),
    label(30n),
    addRr(11n, 3n),
    jmp(27n),
    label(28n),
    movRr(3n, 10n),
    shlRi(3n, 3n),
    addRr(11n, 3n),
    label(27n),
    movRr(0n, 9n),
    shlRi(0n, 3n),
    addRr(0n, 4n),
    movMr(0n, 96n, 11n),
    movRr(0n, 9n),
    shlRi(0n, 3n),
    addRr(0n, 2n),
    movRm(0n, 0n, 16n),
    andRi(0n, 65535n),
    movqXr(5n, 0n),
    pshufdXxi(5n, 5n, 0n)
  );
  const a2 = xaR4xSse2(xaAsm(a0, movdquXm(2n, 4n, 64n)), 96n, 2n, 11n);
  const a3 = xaR4xSse2(
    xaR4xSse2(xaR4xSse2(xaAsm(a2, movdqaXx(3n, 2n)), 97n, 3n, 11n), 245n, 3n, 5n),
    254n,
    0n,
    3n
  );
  const a4 = xaR4xSse2(xaR4xSse2(xaR4xSse2(a3, 105n, 2n, 11n), 245n, 2n, 5n), 254n, 1n, 2n);
  const a5 = xaAsm(a4, addRi(9n, 1n), movRm(0n, 2n, 0n), cmpRr(9n, 0n), jcc("b", 22n));
  const a6 = xaR4xSse2(
    xaR4xSse2(xaR4xSse2(xaR4xSse2(a5, 226n, 0n, 10n), 226n, 1n, 10n), 107n, 0n, 1n),
    103n,
    0n,
    0n
  );
  return xaAsm(xaR4xMovqMx(a6, 7n, 0n), addRi(7n, 8n), subRi(1n, 8n), jcc("ne", 21n));
}

/** Emit `rt_r4_macc_u8_hw(rdi=dst, rsi=ptrs, rdx=spec, rcx=cnt16, r8=mode) -> rax=0`. */
export function xaR4xMaccU8Ir(): unknown {
  const a0 = xaAsm(null, label("rt_r4_macc_u8_hw"), push(3n), subRi(4n, 128n), cmpRi(8n, 2n), jcc("ne", 20n));
  const a1 = xaR4xMaccSseBody(xaR4xMaccAvxBody(a0));
  return reverse(xaAsm(a1, label(29n), xorRr(0n, 0n), addRi(4n, 128n), pop(3n), ret()));
}

