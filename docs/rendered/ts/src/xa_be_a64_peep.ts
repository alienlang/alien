// [Alien pure view (ts) | 56 fns, 0 structs | 0 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s: string): symbol => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
const al_str = (x: any): string => (typeof x === "symbol" ? (Symbol.keyFor(x) ?? x.description ?? "") : (x === null ? "nil" : (x === true ? "t" : (x === false ? "nil" : String(x))))); // str: symbols by name, nil/bool as nil/t, integers without n
const al_truthy = (x: any) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)
const al_bool = (x: any): any => (x ? true : null); // Alien predicates return true or null (nil)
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
function al_len(v: any): any { // len: strings are byte strings (UTF-8 byte count), vectors by element count (BigInt)
  return BigInt(typeof v === "string" ? al_bytes(v).length : (v instanceof Map ? v.size : v.length));
}
function al_vec_ref(v: any, i: any): any { // negative i counts from the end; out of range is an error
  const k = i < 0 ? v.length + al_idx(i) : al_idx(i);
  if (k < 0 || k >= v.length) throw new Error("Index out of bounds");
  return (v instanceof Uint8Array || v instanceof Int32Array) ? BigInt(v[k]) : v[k]; // integer-typed arrays hold Numbers: widen to BigInt
}
const al_wrap = (x: any): any => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

/**
 * Encode an f64 bit pattern as the 8-bit VFP immediate of `fmov Dd, #imm`, or return -1 when it is not representable
 * (the low 48 bits must be zero and the exponent must be `!b:bbbbbbbb:cd`).
 */
export function xaBeA64FmovImm8(bits: unknown): unknown {
  const cs = xaBeA64U64Chunks(bits);
  const w3 = nth(3n, cs);
  if ((!((nth(0n, cs) === 0n) && (nth(1n, cs) === 0n) && (nth(2n, cs) === 0n)))) {
    return -1n;
  } else {
    const b = ((w3 >> 13n) & 1n);
    const mid = ((w3 >> 6n) & 255n);
    const nb = ((w3 >> 14n) & 1n);
    if (((mid === ((b === 1n) ? 255n : 0n)) && (nb === al_wrap((1n - b))))) {
      return (al_wrap(((w3 >> 15n) << 7n)) | (al_wrap((b << 6n)) | (al_wrap((((w3 >> 4n) & 3n) << 4n)) | (w3 & 15n))));
    } else {
      return -1n;
    }
  }
}

/** Decode the raw IEEE-754 bit pattern of an `imm-f` AIR operand payload (special names, `#x` hex, or decimal). */
export function xaBeA64ImmFBits(a1: unknown): unknown {
  const spbits = xaBeA64FloatSpecialBits(a1);
  if ((!(spbits === null))) {
    return spbits;
  } else if (al_truthy(xaAirHexImmP(a1))) {
    return xaBeA64ParseHexI64(a1);
  } else {
    return xaBeA64F64ToBits(f64(a1));
  }
}

/** Scan reversed cmod data list `xs` (up to `lim` items) for an immutable 8B `xba_dfk_` pool entry matching `bits`. */
// local
function xaBeA64FindF64PoolLbl(xs: unknown, bits: unknown, lim: unknown): unknown {
  if (((xs === null) || (lim <= 0n))) {
    return null;
  } else {
    const d0 = head(xs);
    const r1 = tail(xs);
    if ((pairp(d0) &&
      al_eq(head(d0), 46n) &&
      al_equal(head(tail(d0)), bits) &&
      pairp(r1) &&
      pairp(head(r1)) &&
      al_eq(head(head(r1)), 0n) &&
      stringp(head(tail(head(r1)))) &&
      al_truthy((() => {
        const p = stringFind(head(tail(head(r1))), "xba_dfk_", 0n);
        return (numberp(p) && al_bool((p >= 0n)));
      })()) &&
      pairp(tail(r1)) &&
      al_equal(head(tail(r1)), [50n]))) {
      return head(tail(head(r1)));
    } else {
      return xaBeA64FindF64PoolLbl(r1, bits, al_wrap((lim - 1n)));
    }
  }
}

/**
 * Materialize f64 bits into FPR `freg` with the shortest sequence: `movi` for +0.0, one `fmov #imm8`, a deduplicated
 * data-pool `adrp`+`add`+`ldr d` through GPR `tmp` when move-wide needs >= 3 insns, else move-wide + `fmov`.
 */
export function xaBeA64EmitF64BitsFpr(bits: unknown, freg: unknown, tmp: unknown, st: unknown): unknown {
  const imm8 = xaBeA64FmovImm8(bits);
  if (al_equal(bits, 0n)) {
    return xaBeA64Emit([sym("v-movi0"), freg], st);
  } else if ((imm8 >= 0n)) {
    return xaBeA64Emit([sym("fmov-di"), freg, imm8], st);
  } else if ((xaListLen(xaBeA64EmitImm64Onto(tmp, bits, null)) >= 3n)) {
    const hit = xaBeA64FindF64PoolLbl(xaCmodXcmdata(nth(2n, st)), bits, 512n);
    if ((!(hit === null))) {
      const __th_1 = st;
      const __th_2 = xaBeA64Emit([sym("adr-lbl"), tmp, hit], __th_1);
      return xaBeA64EmitLoadOff(sym("d"), freg, tmp, 0n, 17n, __th_2);
    } else {
      const lp = xaBeA64NewDataLbl("xba_dfk_", st);
      const lbl = head(lp);
      const st1 = tail(lp);
      const cm1 = (() => {
        const __th_1 = nth(2n, st1);
        const __th_2 = xaCmodEmitData([50n], __th_1);
        const __th_3 = xaCmodEmitData([0n, lbl], __th_2);
        return xaCmodEmitData([46n, bits], __th_3);
      })();
      const __th_1 = [nth(0n, st1), nth(1n, st1), cm1];
      const __th_2 = xaBeA64Emit([sym("adr-lbl"), tmp, lbl], __th_1);
      return xaBeA64EmitLoadOff(sym("d"), freg, tmp, 0n, 17n, __th_2);
    }
  } else {
    const __th_1 = st;
    const __th_2 = xaBeA64EmitImm64(tmp, bits, __th_1);
    return xaBeA64Emit([sym("fmov-dx"), freg, tmp], __th_2);
  }
}

/**
 * Load a constant AIR operand into FPR `freg`: `imm-f` payloads use `xa-be-a64-emit-f64-bits-fpr`, every other constant
 * keeps the GPR staging through `tmp` + `fmov`.
 */
export function xaBeA64LoadConstFpr(op: unknown, freg: unknown, tmp: unknown, dataMap: unknown, st: unknown): unknown {
  if (al_eq(xaAirVOpTag(op), sym("imm-f"))) {
    return xaBeA64EmitF64BitsFpr(xaBeA64ImmFBits(xaAirVOpArg1(op)), freg, tmp, st);
  } else {
    const __th_1 = st;
    const __th_2 = xaBeA64LoadConstReg(op, tmp, null, dataMap, __th_1);
    return xaBeA64Emit([sym("fmov-dx"), freg, tmp], __th_2);
  }
}

/**
 * True when `l.bitcast` of constant `op` into f64 location `xloc` can use the FPR constant forms: the destination is an
 * FPR and the operand is raw integer bits (`imm-i`) or an `imm-f` literal.
 */
export function xaBeA64F64ImmToFprP(xloc: unknown, op: unknown): unknown {
  const tag = xaAirVOpTag(op);
  const a1 = xaAirVOpArg1(op);
  return (
    al_bool((xaBeA64OpFprId(xloc) >= 0n)) &&
    (
      (al_eq(tag, sym("imm-i")) && (numberp(a1) && al_bool((!f64p(a1))))) ||
      al_eq(tag, sym("imm-f"))
    )
  );
}

/** Materialize the constant f64 operand `op` straight into the FPR named by `xloc` (staging through `x16` if needed). */
export function xaBeA64EmitF64ImmToFpr(xloc: unknown, op: unknown, st: unknown): unknown {
  const a1 = xaAirVOpArg1(op);
  const bits = (al_eq(xaAirVOpTag(op), sym("imm-f")) ? xaBeA64ImmFBits(a1) : a1);
  return xaBeA64EmitF64BitsFpr(bits, xaBeA64OpFprId(xloc), 16n, st);
}

/**
 * Audited runtime leaves allowed inside NHR code: GC-free per `xa-be-a64-rt-nogc-p`, never arena entry/exit, never the
 * variadic argv-staging ABI, and none of the helpers that read `hp`/`hl` or touch GC metadata.
 */
export function xaBeA64RtNhrP(callee: unknown): unknown {
  return (
    stringp(callee)
      ? (
        al_truthy(xaBeA64RtNogcP(callee))
          ? (
            al_bool((!(al_truthy(stringEqAt(callee, 0n, "rt_arena_"))))) &&
            (
              al_bool((!al_truthy(xaBeA64RtVariadicP(callee)))) &&
              (
                al_bool((!(al_equal(callee, "rt_rem_slot")))) &&
                (
                  al_bool((!(al_equal(callee, "rt_b_recv_stash_put")))) &&
                  (
                    al_bool((!(al_equal(callee, "rt_ffi_memset")))) &&
                    (
                      al_bool((!(al_equal(callee, "rt_fatal_str")))) &&
                      (
                        al_bool((!(al_equal(callee, "rt_w1d_in_nursery")))) &&
                        (
                          al_bool((!(al_equal(callee, "rt_w1d_vec_writable")))) &&
                          (
                            al_bool((!(al_equal(callee, "rt_w1d_strbuf_writable")))) &&
                            (
                              al_bool((!(al_equal(callee, "rt_b_fx_add")))) &&
                              (
                                al_bool((!(al_equal(callee, "rt_b_fx_sub")))) &&
                                (
                                  al_bool((!(al_equal(callee, "rt_b_fx_mul")))) &&
                                  (al_bool((!(al_equal(callee, "rt_b_fx_div")))) && al_bool((!(al_equal(callee, "rt_b_fx_mod")))))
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
          : null
      )
      : null
  );
}

/**
 * True for AIR-L `l.*` opcodes that may appear in NHR code (rejects allocation, GC polls, write barriers, syscalls,
 * frame/heap/limit register access, thread-context slots and any `l.arena*` op).
 */
export function xaBeA64NhrLOpOkP(op: unknown): unknown {
  return al_bool((!(al_equal(op, "l.alloc") ||
    al_equal(op, "l.alloc.fill") ||
    al_equal(op, "l.gc.poll") ||
    al_equal(op, "l.sys") ||
    al_equal(op, "l.store.wb") ||
    al_equal(op, "l.fp.get") ||
    al_equal(op, "l.hp.get") ||
    al_equal(op, "l.hp.set") ||
    al_equal(op, "l.hl.get") ||
    al_equal(op, "l.hl.set") ||
    al_equal(op, "l.tc.load") ||
    al_equal(op, "l.tc.store") ||
    al_truthy(stringEqAt(op, 0n, "l.arena")))));
}

/** Classify one call for NHR analysis: `deps` (t = none yet, list = module callees) or nil when the call is not provable. */
export function xaBeA64NhrCallDeps(op: unknown, args: unknown, attrs: unknown, deps: unknown): unknown {
  const callee = xaAirVCalleeName(args);
  if (((callee === null) || (pairp(attrs) && al_truthy(xaAirVHasAttrP(attrs, "safepoint"))))) {
    return null;
  } else if (al_truthy(xaAirVCallOpP(op))) {
    return cons(callee, (al_eq(deps, true) ? null : deps));
  } else if (al_truthy(xaBeA64RtNhrP(callee))) {
    return deps;
  } else {
    return null;
  }
}

/** Scan one block's instructions for NHR eligibility, threading the dependency state (nil stops the scan). */
export function xaBeA64NhrInstDeps(insts: unknown, i: unknown, n: unknown, deps: unknown): unknown {
  if (((deps === null) || (i >= n))) {
    return deps;
  } else {
    const ins = xaAirVInstAt(insts, i);
    const op = al_str(xaAirInstOp(ins));
    const d1 = ((al_truthy(xaAirVCallOpP(op)) || al_equal(op, "call.rt")) ? xaBeA64NhrCallDeps(op, xaAirInstArgs(ins), xaAirInstAttrs(ins), deps) : ((al_equal(op, "h.const") || al_equal(op, "h.refine")) ? deps : (al_truthy(stringEqAt(op, 0n, "v.")) ? deps : ((al_truthy(stringEqAt(op, 0n, "l.")) && al_truthy(xaBeA64NhrLOpOkP(op))) ? deps : null))));
    return xaBeA64NhrInstDeps(insts, al_wrap((i + 1n)), n, d1);
  }
}

/** Scan every block (handler blocks and user traps disqualify; tail calls count as call-graph edges). */
export function xaBeA64NhrBlkDeps(blocks: unknown, i: unknown, n: unknown, deps: unknown): unknown {
  if (((deps === null) || (i >= n))) {
    return deps;
  } else {
    const blk = xaAirVBlkAt(blocks, i);
    const tm = xaAirBlkTerm(blk);
    const op = al_str(xaAirTermOp(tm));
    const args = xaAirTermArgs(tm);
    const d1 = (al_truthy(xaAirVHasAttrP(xaAirBlkAttrs(blk), "handler")) ? null : ((al_truthy(xaAirVCallOpP(op)) || al_equal(op, "tailcall.rt")) ? xaBeA64NhrCallDeps(op, args, xaAirTermAttrs(tm), deps) : ((al_equal(op, "ret") ||
      al_equal(op, "jump") ||
      al_equal(op, "br") ||
      al_equal(op, "switch") ||
      al_equal(op, "unreachable")) ? deps : ((al_equal(op, "trap") && pairp(args) && (!(al_equal(al_str(xaAirVOpArg1(head(args))), "user")))) ? deps : null))));
    return xaBeA64NhrBlkDeps(blocks, al_wrap((i + 1n)), n, xaBeA64NhrInstDeps(xaAirBlkInsts(blk), 0n, xaAirVNinsts(xaAirBlkInsts(blk)), d1));
  }
}

/** Dependency state of one AIR-L function: t (leaf-like), a callee name list, or nil (not NHR). */
export function xaBeA64NhrFnDeps(fn: unknown): unknown {
  const blocks = xaAirFnBlocks(fn);
  return xaBeA64NhrBlkDeps(blocks, 0n, xaAirVNblks(blocks), true);
}

/** Collect optimistic NHR candidates and their call-graph edges for greatest-fixpoint pruning. */
export function xaBeA64NhrInit(funcs: unknown, candidates: unknown, edges: unknown): unknown {
  if ((funcs === null)) {
    return cons(candidates, edges);
  } else {
    const fn = head(funcs);
    const nm = xaAirFnName(fn);
    const deps = xaBeA64NhrFnDeps(fn);
    return xaBeA64NhrInit(tail(funcs), (al_truthy(deps) ? mapPut(candidates, nm, true) : candidates), (pairp(deps) ? cons(cons(nm, deps), edges) : edges));
  }
}

/**
 * Prove transitive NHR over `funcs` (closed recursive cycles survive, calls leaving the set are pruned); returns the
 * name map or nil when no function qualifies.
 */
export function xaBeA64ComputeNhrFns(funcs: unknown): unknown {
  const init = xaBeA64NhrInit(funcs, new Map(), null);
  const m = xaBeA64SvFixpoint(tail(init), head(init));
  if ((al_len(m) === 0n)) {
    return null;
  } else {
    return m;
  }
}

/** True when every callee in `deps` is `self-nm` (self-recursion is the only call-graph edge a local check can close). */
export function xaBeA64NhrAllSelfP(deps: unknown, selfNm: unknown): unknown {
  if ((deps === null)) {
    return true;
  } else if (al_equal(head(deps), selfNm)) {
    return xaBeA64NhrAllSelfP(tail(deps), selfNm);
  } else {
    return null;
  }
}

/** Single-function NHR check used without module facts: leaf, NHR-runtime-only, or purely self-recursive functions. */
export function xaBeA64FnLocalNhrP(airFn: unknown): unknown {
  const deps = xaBeA64NhrFnDeps(airFn);
  if ((deps === null)) {
    return null;
  } else if (al_eq(deps, true)) {
    return true;
  } else {
    return xaBeA64NhrAllSelfP(deps, xaAirFnName(airFn));
  }
}

/**
 * Resolve the NHR callee map for compiling `air-fn`: nil when disabled (fast RA, sandbox), a module map as given, or for
 * `'local` the singleton self map when the function passes the local check.
 */
export function xaBeA64NhrResolve(nhr: unknown, airFn: unknown, cmod: unknown, fastRaP: unknown): unknown {
  if (((nhr === null) || al_truthy(fastRaP) || al_truthy(xaCmodSandboxP(cmod)))) {
    return null;
  } else if (al_eq(nhr, sym("local"))) {
    if (al_truthy(xaBeA64FnLocalNhrP(airFn))) {
      return mapPut(new Map(), xaAirFnName(airFn), true);
    } else {
      return null;
    }
  } else {
    return nhr;
  }
}

/** Module NHR map for user code compiled into `cmod` (nil for sandboxed modules, which keep every call a safepoint). */
export function xaBeA64UserNhrFns(funcs: unknown, cmod: unknown): unknown {
  if (al_truthy(xaCmodSandboxP(cmod))) {
    return null;
  } else {
    return xaBeA64ComputeNhrFns(funcs);
  }
}

/** Append no-heap-regs facts `nhr` as element 8 of each packed worker task list in vector `tasks` (unchanged when nil). */
export function xaBeA64ParTasksAddNhr(tasks: unknown, i: unknown, n: unknown, nhr: unknown): unknown {
  if (((nhr === null) || (i >= n))) {
    return tasks;
  } else {
    return xaBeA64ParTasksAddNhr(mapPut(tasks, i, xaAppendFast(al_vec_ref(tasks, i), [nhr])), al_wrap((i + 1n)), n, nhr);
  }
}

/**
 * Clear the safepoint bit of a direct `call`/`call.u` MIR instruction whose callee is in `nhr-m` (no GC can run in the
 * callee, so live roots need no GC-visible home across it); every other instruction is returned unchanged.
 */
export function xaBeA64NhrDemoteCall(mi: unknown, ins: unknown, op: unknown, c0: unknown, nhrM: unknown): unknown {
  if (((nhrM === null) ||
    (!(c0 === 99n)) ||
    ((xaAirRaMinstFlags(mi) & 1n) === 0n) ||
    (!(al_equal(op, "call") || al_equal(op, "call.u"))))) {
    return mi;
  } else {
    const attrs = xaAirInstAttrs(ins);
    const callee = xaAirVCalleeName(xaAirInstArgs(ins));
    if (((!(callee === null)) &&
      nhrM.has(callee) &&
      (!(pairp(attrs) && al_truthy(xaAirVHasAttrP(attrs, "safepoint")))))) {
      return mapPut(mi, 4n, al_wrap((xaAirRaMinstFlags(mi) - 1n)));
    } else {
      return mi;
    }
  }
}

/** True when `ins` neither reads nor writes NZCV nor touches GPR `r`, so a `cset r` may move across it. */
export function xaBeA64PeepCsetNeutralP(ins: unknown, r: unknown): unknown {
  switch (head(ins)) {
    case sym("movz"):
    case sym("movn"):
    case sym("movk"):
    case sym("adr-ldr-x"):
    case sym("adr-lbl"):
    case sym("adr-lbl-add"):
    {
      return al_bool((!(al_equal(nth(1n, ins), r))));
    }
    case sym("mov-rr"):
    case sym("add-i"):
    case sym("sub-i"):
    case sym("neg-r"):
    case sym("mvn-r"):
    {
      return (al_bool((!(al_equal(nth(1n, ins), r)))) && al_bool((!(al_equal(nth(2n, ins), r)))));
    }
    default:
    {
      return null;
    }
  }
}

/** Scan up to `fuel` neutral insns after `cset r`; returns `(mids-rev . rest)` when `rest` starts with `cmp-i r 0`. */
export function xaBeA64PeepCsetSinkScan(xs: unknown, r: unknown, fuel: unknown, midsRev: unknown): unknown {
  if ((xs === null)) {
    return null;
  } else if (al_truthy((() => {
    const ins = head(xs);
    return (al_eq(head(ins), sym("cmp-i")) && (al_equal(nth(1n, ins), r) && al_equal(nth(2n, ins), 0n)));
  })())) {
    if ((midsRev === null)) {
      return null;
    } else {
      return cons(midsRev, xs);
    }
  } else if ((fuel <= 0n)) {
    return null;
  } else if (al_truthy(xaBeA64PeepCsetNeutralP(head(xs), r))) {
    return xaBeA64PeepCsetSinkScan(tail(xs), r, al_wrap((fuel - 1n)), cons(head(xs), midsRev));
  } else {
    return null;
  }
}

/** Forward loop sinking each `cset r cc` past flag/`r`-neutral moves so it lands next to its `cmp-i r 0` test. */
export function xaBeA64PeepPreLoop(xs: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return reverse(acc);
  } else {
    const ins = head(xs);
    if ((al_eq(head(ins), sym("cset")) && pairp(tail(xs)))) {
      const m = xaBeA64PeepCsetSinkScan(tail(xs), nth(1n, ins), 4n, null);
      if ((m === null)) {
        return xaBeA64PeepPreLoop(tail(xs), cons(ins, acc));
      } else {
        return xaBeA64PeepPreLoop(tail(m), cons(ins, xaAppendFast(head(m), acc)));
      }
    } else {
      return xaBeA64PeepPreLoop(tail(xs), cons(ins, acc));
    }
  }
}

/** True when `xs` contains an instruction with opcode `op` (zero-alloc prescan). */
export function xaBeA64PeepHasOpP(xs: unknown, op: unknown): unknown {
  if ((xs === null)) {
    return null;
  } else if (al_eq(head(head(xs)), op)) {
    return true;
  } else {
    return xaBeA64PeepHasOpP(tail(xs), op);
  }
}

/**
 * Pre-peephole pass: sinks `cset` next to its `cmp-i #0` so the backward fusion folds `cset; cmp; csel/b.cc` (bool
 * boxing of `fcmp` results). Returns `ir` itself when it contains no `cset`.
 */
export function xaBeA64PeepPre(ir: unknown): unknown {
  if (al_truthy(xaBeA64PeepHasOpP(ir, sym("cset")))) {
    return xaBeA64PeepPreLoop(ir, null);
  } else {
    return ir;
  }
}

/** True for the frame base registers whose slots are thread-private and never device memory (`x29`, `sp`). */
export function xaBeA64PeepFrameBaseP(b: unknown): unknown {
  return (al_equal(b, 29n) || al_equal(b, 31n));
}

/** Rewrite for `str/stur xR, [fb, off]; ldr/ldur xR2, [fb, off]`: `'drop` (R2 = R), a `mov-rr R2 R`, or nil (no match). */
export function xaBeA64PeepStLdRep(ins: unknown, ins1: unknown): unknown {
  const op = head(ins);
  const op1 = head(ins1);
  if (((al_eq(op, sym("str-x")) || al_eq(op, sym("stur-x"))) &&
    (al_eq(op1, sym("ldr-x")) || al_eq(op1, sym("ldur-x"))) &&
    al_truthy(xaBeA64PeepFrameBaseP(nth(2n, ins))) &&
    al_equal(nth(2n, ins), nth(2n, ins1)) &&
    al_equal(nth(3n, ins), nth(3n, ins1)) &&
    numberp(nth(1n, ins)) &&
    numberp(nth(1n, ins1)) &&
    (nth(1n, ins) < 29n) &&
    (nth(1n, ins1) < 29n))) {
    if ((nth(1n, ins) === nth(1n, ins1))) {
      return sym("drop");
    } else {
      return [sym("mov-rr"), nth(1n, ins1), nth(1n, ins)];
    }
  } else {
    return null;
  }
}

/** True when `mov-rr d s` is dead because the very next instruction overwrites all of `d` without reading it. */
export function xaBeA64PeepDeadMovP(ins: unknown, ins1: unknown): unknown {
  const d = nth(1n, ins);
  const s = nth(2n, ins);
  return (
    numberp(d)
      ? (numberp(s) ? ((d < 29n) ? ((s < 31n) ? xaBeA64PeepKillsGprP(ins1, d) : null) : null) : null)
      : null
  );
}

/** Rewrite `cmp-i r 0; b.eq/b.ne L` to `cbz/cbnz r L` (flags must be dead on fallthrough and at `L`), or return nil. */
export function xaBeA64PeepCmp0Br(ins: unknown, ins1: unknown, rest: unknown, flagM: unknown): unknown {
  if ((al_eq(head(ins), sym("cmp-i")) &&
    al_equal(nth(2n, ins), 0n) &&
    numberp(nth(1n, ins)) &&
    (nth(1n, ins) < 31n) &&
    al_eq(head(ins1), sym("bcond")) &&
    (al_equal(nth(1n, ins1), "eq") || al_equal(nth(1n, ins1), "ne")) &&
    al_truthy(xaBeA64PeepFlagsDeadBothP(rest, nth(2n, ins1), flagM)))) {
    return [(al_equal(nth(1n, ins1), "eq") ? sym("cbz") : sym("cbnz")), nth(1n, ins), nth(2n, ins1)];
  } else {
    return null;
  }
}

/** Forward post-RA rewrite loop over the final IR (self/dead moves, frame reload forwarding, cbz/cbnz fusion). */
export function xaBeA64PeepPostLoop(xs: unknown, flagM: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return reverse(acc);
  } else {
    const ins = head(xs);
    const op = head(ins);
    const rest = tail(xs);
    const ins1 = (pairp(rest) ? head(rest) : null);
    if ((al_eq(op, sym("mov-rr")) && al_equal(nth(1n, ins), nth(2n, ins)))) {
      return xaBeA64PeepPostLoop(rest, flagM, acc);
    } else if ((al_eq(op, sym("mov-rr")) && pairp(ins1) && al_truthy(xaBeA64PeepDeadMovP(ins, ins1)))) {
      return xaBeA64PeepPostLoop(rest, flagM, acc);
    } else if ((ins1 === null)) {
      return xaBeA64PeepPostLoop(rest, flagM, cons(ins, acc));
    } else if ((al_eq(op, sym("str-x")) || al_eq(op, sym("stur-x")))) {
      const rep = xaBeA64PeepStLdRep(ins, ins1);
      if ((rep === null)) {
        return xaBeA64PeepPostLoop(rest, flagM, cons(ins, acc));
      } else if (al_eq(rep, sym("drop"))) {
        return xaBeA64PeepPostLoop(tail(rest), flagM, cons(ins, acc));
      } else {
        return xaBeA64PeepPostLoop(tail(rest), flagM, cons(rep, cons(ins, acc)));
      }
    } else if ((al_eq(op, sym("cmp-i")) && (!(flagM === null)))) {
      const fz = xaBeA64PeepCmp0Br(ins, ins1, tail(rest), flagM);
      if ((fz === null)) {
        return xaBeA64PeepPostLoop(rest, flagM, cons(ins, acc));
      } else {
        return xaBeA64PeepPostLoop(tail(rest), flagM, cons(fz, acc));
      }
    } else {
      return xaBeA64PeepPostLoop(rest, flagM, cons(ins, acc));
    }
  }
}

/** True when `xs` holds any `cmp-i r 0` immediately followed by `b.eq`/`b.ne` (gates the label-info pass). */
export function xaBeA64PeepHasCmp0BrP(xs: unknown): unknown {
  if (((xs === null) || (tail(xs) === null))) {
    return null;
  } else if (al_truthy((() => {
    const ins = head(xs);
    const ins1 = head(tail(xs));
    return (
      al_eq(head(ins), sym("cmp-i")) &&
      (
        al_equal(nth(2n, ins), 0n) &&
        (
          al_eq(head(ins1), sym("bcond")) &&
          (al_equal(nth(1n, ins1), "eq") || al_equal(nth(1n, ins1), "ne"))
        )
      )
    );
  })())) {
    return true;
  } else {
    return xaBeA64PeepHasCmp0BrP(tail(xs));
  }
}

/** True when `xs` holds a self move, a dead move, or an adjacent frame store/reload pair (zero-alloc prescan). */
export function xaBeA64PeepHasMovStP(xs: unknown): unknown {
  if (((xs === null) || (tail(xs) === null))) {
    return null;
  } else if (al_truthy((() => {
    const ins = head(xs);
    const ins1 = head(tail(xs));
    const op = head(ins);
    if (al_eq(op, sym("mov-rr"))) {
      return (al_equal(nth(1n, ins), nth(2n, ins)) ? true : xaBeA64PeepDeadMovP(ins, ins1));
    } else if ((al_eq(op, sym("str-x")) || al_eq(op, sym("stur-x")))) {
      return al_bool((!(xaBeA64PeepStLdRep(ins, ins1) === null)));
    } else {
      return null;
    }
  })())) {
    return true;
  } else {
    return xaBeA64PeepHasMovStP(tail(xs));
  }
}

/**
 * Post-RA AArch64 peephole on a finished function IR list, run before LDP/STP pairing so new adjacencies pair:
 * drops `mov xA, xA` and dead moves, forwards `str xR,[fp/sp,#o]; ldr xR2,[fp/sp,#o]` and fuses flag-dead
 * `cmp xR, #0; b.eq/b.ne` into `cbz`/`cbnz`. Returns `ir` itself when nothing applies.
 */
export function xaBeA64PeepPost(ir: unknown): unknown {
  const brP = xaBeA64PeepHasCmp0BrP(ir);
  if (((!al_truthy(brP)) && (!al_truthy(xaBeA64PeepHasMovStP(ir))))) {
    return ir;
  } else {
    const flagM = (al_truthy(brP) ? nth(1n, xaBeA64PeepLabelInfo(ir, new Map(), new Map(), new Map())) : null);
    return xaBeA64PeepPostLoop(ir, flagM, null);
  }
}

/** True when any integer operand in `args` equals `29` (x29) or `30` (x30), conservatively guarding leaf frame elision. */
// local
function xaBeA64PeepArgsHasFpLrP(args: unknown): unknown {
  if ((args === null)) {
    return null;
  } else if ((al_equal(head(args), 29n) || al_equal(head(args), 30n))) {
    return true;
  } else {
    return xaBeA64PeepArgsHasFpLrP(tail(args));
  }
}

/** True when `ins` reads or writes `x29`, `x30`, or `sp` (register `31` in SP-bearing operand positions), or is a call/indirect jump. */
// local
function xaBeA64PeepLeafUnsafeP(ins: unknown): unknown {
  const op = head(ins);
  if (al_truthy((() => {
    switch (op) {
      case sym("lbl"):
      case sym("b"):
      case sym("bcond"):
      case sym("bcond-far"):
      case sym("ret"):
      case sym("brk"):
      case sym("nop"):
      case sym("dmb-ish"):
      {
        return true;
      }
      default:
      {
        return null;
      }
    }
  })())) {
    return null;
  } else if (al_truthy((() => {
    switch (op) {
      case sym("bl"):
      case sym("blr"):
      case sym("svc"):
      case sym("br"):
      {
        return true;
      }
      default:
      {
        return null;
      }
    }
  })())) {
    return true;
  } else if (al_truthy(xaBeA64ChkNegFpP(ins))) {
    return true;
  } else if (al_truthy((() => {
    switch (op) {
      case sym("sub-i"):
      case sym("add-i"):
      case sym("sub-i12"):
      case sym("add-i12"):
      {
        return (al_equal(nth(1n, ins), 31n) || al_equal(nth(2n, ins), 31n));
      }
      case sym("ldr-x"):
      case sym("ldur-x"):
      case sym("str-x"):
      case sym("stur-x"):
      case sym("ldr-w"):
      case sym("ldur-w"):
      case sym("str-w"):
      case sym("stur-w"):
      case sym("ldr-h"):
      case sym("ldur-h"):
      case sym("str-h"):
      case sym("stur-h"):
      case sym("ldr-b"):
      case sym("ldur-b"):
      case sym("str-b"):
      case sym("stur-b"):
      case sym("ldr-d"):
      case sym("ldur-d"):
      case sym("str-d"):
      case sym("stur-d"):
      case sym("ldr-s"):
      case sym("ldur-s"):
      case sym("str-s"):
      case sym("stur-s"):
      case sym("ldr-q"):
      case sym("ldur-q"):
      case sym("str-q"):
      case sym("stur-q"):
      {
        return al_equal(nth(2n, ins), 31n);
      }
      case sym("stp-off"):
      case sym("ldp-off"):
      case sym("stp-pre"):
      case sym("ldp-post"):
      case sym("stp-d-off"):
      case sym("ldp-d-off"):
      case sym("stp-q-off"):
      case sym("ldp-q-off"):
      {
        return al_equal(nth(3n, ins), 31n);
      }
      case sym("mov-rr"):
      {
        return (al_equal(nth(1n, ins), 31n) || al_equal(nth(2n, ins), 31n));
      }
      default:
      {
        return null;
      }
    }
  })())) {
    return true;
  } else {
    switch (op) {
      case sym("movz"):
      case sym("movn"):
      case sym("movk"):
      case sym("add-i"):
      case sym("sub-i"):
      case sym("add-i12"):
      case sym("sub-i12"):
      case sym("adds-i"):
      case sym("subs-i"):
      case sym("adds-i12"):
      case sym("subs-i12"):
      case sym("cmp-i"):
      case sym("cmn-i"):
      case sym("cmp-i12"):
      case sym("cmn-i12"):
      case sym("ubfm"):
      case sym("sbfm"):
      case sym("and-bm"):
      case sym("and-bm0"):
      case sym("orr-bm"):
      case sym("orr-bm0"):
      case sym("eor-bm"):
      case sym("eor-bm0"):
      case sym("tst-bm"):
      case sym("tst-bm0"):
      case sym("ror-i32"):
      case sym("ror-i64"):
      case sym("add-r-lsl"):
      case sym("add-r-lsr"):
      case sym("add-r-asr"):
      case sym("sub-r-lsl"):
      case sym("sub-r-lsr"):
      case sym("sub-r-asr"):
      case sym("and-r-lsl"):
      case sym("and-r-lsr"):
      case sym("and-r-asr"):
      case sym("orr-r-lsl"):
      case sym("orr-r-lsr"):
      case sym("orr-r-asr"):
      case sym("eor-r-lsl"):
      case sym("eor-r-lsr"):
      case sym("eor-r-asr"):
      case sym("cmp-r-lsl"):
      case sym("cmp-r-lsr"):
      case sym("cmp-r-asr"):
      case sym("tst-r-lsl"):
      case sym("tst-r-lsr"):
      case sym("tst-r-asr"):
      case sym("tbz"):
      case sym("tbnz"):
      case sym("ldr-x"):
      case sym("ldur-x"):
      case sym("str-x"):
      case sym("stur-x"):
      case sym("ldr-w"):
      case sym("ldur-w"):
      case sym("str-w"):
      case sym("stur-w"):
      case sym("ldr-h"):
      case sym("ldur-h"):
      case sym("str-h"):
      case sym("stur-h"):
      case sym("ldr-b"):
      case sym("ldur-b"):
      case sym("str-b"):
      case sym("stur-b"):
      case sym("ldrsw-x"):
      case sym("ldursw-x"):
      case sym("ldrsh-x"):
      case sym("ldursh-x"):
      case sym("ldrsb-x"):
      case sym("ldursb-x"):
      case sym("ldr-rx"):
      case sym("ldr-rw"):
      case sym("ldrsw-rx"):
      case sym("ldr-rh"):
      case sym("ldrsh-rx"):
      case sym("ldr-rb"):
      case sym("ldrsb-rx"):
      case sym("str-rx"):
      case sym("str-rw"):
      case sym("str-rh"):
      case sym("str-rb"):
      case sym("ldr-rd"):
      case sym("ldr-rs"):
      case sym("ldr-rq"):
      case sym("str-rd"):
      case sym("str-rs"):
      case sym("str-rq"):
      {
        const r1 = nth(1n, ins);
        const r2 = (pairp(tail(tail(ins))) ? nth(2n, ins) : null);
        const r3 = (pairp(tail(tail(tail(ins)))) ? nth(3n, ins) : null);
        return (
          ((!(al_truthy((() => {
              switch (op) {
                case sym("ldr-rd"):
                case sym("ldr-rs"):
                case sym("ldr-rq"):
                case sym("str-rd"):
                case sym("str-rs"):
                case sym("str-rq"):
                {
                  return true;
                }
                default:
                {
                  return null;
                }
              }
            })()))) &&
            (al_equal(r1, 29n) || al_equal(r1, 30n)))
            ? true
            : (
              ((!(al_truthy((() => {
                  switch (op) {
                    case sym("movz"):
                    case sym("movn"):
                    case sym("movk"):
                    case sym("tbz"):
                    case sym("tbnz"):
                    case sym("cmp-i"):
                    case sym("cmn-i"):
                    case sym("cmp-i12"):
                    case sym("cmn-i12"):
                    {
                      return true;
                    }
                    default:
                    {
                      return null;
                    }
                  }
                })()))) &&
                (al_equal(r2, 29n) || al_equal(r2, 30n)))
                ? true
                : (
                  al_truthy((() => {
                    switch (op) {
                      case sym("add-r-lsl"):
                      case sym("add-r-lsr"):
                      case sym("add-r-asr"):
                      case sym("sub-r-lsl"):
                      case sym("sub-r-lsr"):
                      case sym("sub-r-asr"):
                      case sym("and-r-lsl"):
                      case sym("and-r-lsr"):
                      case sym("and-r-asr"):
                      case sym("orr-r-lsl"):
                      case sym("orr-r-lsr"):
                      case sym("orr-r-asr"):
                      case sym("eor-r-lsl"):
                      case sym("eor-r-lsr"):
                      case sym("eor-r-asr"):
                      case sym("ldr-rx"):
                      case sym("ldr-rw"):
                      case sym("ldrsw-rx"):
                      case sym("ldr-rh"):
                      case sym("ldrsh-rx"):
                      case sym("ldr-rb"):
                      case sym("ldrsb-rx"):
                      case sym("str-rx"):
                      case sym("str-rw"):
                      case sym("str-rh"):
                      case sym("str-rb"):
                      case sym("ldr-rd"):
                      case sym("ldr-rs"):
                      case sym("ldr-rq"):
                      case sym("str-rd"):
                      case sym("str-rs"):
                      case sym("str-rq"):
                      {
                        return true;
                      }
                      default:
                      {
                        return null;
                      }
                    }
                  })())
                    ? (al_equal(r3, 29n) || al_equal(r3, 30n))
                    : null
                )
            )
        );
      }
      case sym("fmov-di"):
      case sym("v-movi0"):
      case sym("fadd-d"):
      case sym("fsub-d"):
      case sym("fmul-d"):
      case sym("fdiv-d"):
      case sym("fsqrt-d"):
      case sym("fmadd-d"):
      case sym("fmsub-d"):
      case sym("fcmp-d"):
      case sym("fcsel-d"):
      case sym("fmov-dd"):
      case sym("fadd-s"):
      case sym("fsub-s"):
      case sym("fmul-s"):
      case sym("fdiv-s"):
      case sym("fsqrt-s"):
      case sym("fmadd-s"):
      case sym("fmsub-s"):
      case sym("fcmp-s"):
      case sym("fmov-ss"):
      case sym("fcvt-ds"):
      case sym("fcvt-sd"):
      case sym("fcvt-sh"):
      case sym("fcvt-hs"):
      {
        return null;
      }
      case sym("ldr-d"):
      case sym("ldur-d"):
      case sym("str-d"):
      case sym("stur-d"):
      case sym("ldr-s"):
      case sym("ldur-s"):
      case sym("str-s"):
      case sym("stur-s"):
      case sym("ldr-q"):
      case sym("ldur-q"):
      case sym("str-q"):
      case sym("stur-q"):
      {
        return (al_equal(nth(2n, ins), 29n) || al_equal(nth(2n, ins), 30n));
      }
      case sym("fmov-dx"):
      case sym("fmov-sx"):
      case sym("scvtf-dx"):
      {
        return (al_equal(nth(2n, ins), 29n) || al_equal(nth(2n, ins), 30n));
      }
      case sym("fmov-xd"):
      case sym("fmov-xs"):
      case sym("fcvtzs-xd"):
      {
        return (al_equal(nth(1n, ins), 29n) || al_equal(nth(1n, ins), 30n));
      }
      default:
      {
        return xaBeA64PeepArgsHasFpLrP(tail(ins));
      }
    }
  }
}

/**
 * Scan `xs` for pure zero-call leaf frame elision: exactly one `stp x29,x30; mov x29,sp` prologue (with optional
 * empty 16B `sub sp,#16; stur xzr,[x29,#-8]`), matching `ldp x29,x30` epilogue(s), and zero calls or fp/lr/sp uses.
 */
// local
function xaBeA64PureLeafScan(xs: unknown, proCnt: unknown): unknown {
  if ((xs === null)) {
    return al_bool((proCnt === 1n));
  } else {
    const ins = head(xs);
    const r1 = tail(xs);
    if ((al_equal(ins, [sym("stp-pre"), 29n, 30n, 31n, -2n]) &&
      pairp(r1) &&
      al_equal(head(r1), [sym("mov-rr"), 29n, 31n]))) {
      if ((proCnt === 0n)) {
        const r2 = tail(r1);
        if ((pairp(r2) &&
          al_equal(head(r2), [sym("sub-i"), 31n, 31n, 16n]) &&
          pairp(tail(r2)) &&
          al_equal(head(tail(r2)), [sym("stur-x"), 31n, 29n, -8n]))) {
          return xaBeA64PureLeafScan(tail(tail(r2)), 1n);
        } else {
          return xaBeA64PureLeafScan(r2, 1n);
        }
      } else {
        return null;
      }
    } else if ((al_equal(ins, [sym("mov-rr"), 31n, 29n]) &&
      pairp(r1) &&
      al_equal(head(r1), [sym("ldp-post"), 29n, 30n, 31n, 2n]))) {
      if ((proCnt === 1n)) {
        return xaBeA64PureLeafScan(tail(r1), proCnt);
      } else {
        return null;
      }
    } else if (al_equal(ins, [sym("ldp-post"), 29n, 30n, 31n, 2n])) {
      if ((proCnt === 1n)) {
        return xaBeA64PureLeafScan(r1, proCnt);
      } else {
        return null;
      }
    } else if (al_truthy(xaBeA64PeepLeafUnsafeP(ins))) {
      return null;
    } else {
      return xaBeA64PureLeafScan(r1, proCnt);
    }
  }
}

/** Strip the validated pure zero-call leaf frame (`stp-pre`/`mov-rr 29 31`/optional empty 16B slot and `ldp-post`). */
// local
function xaBeA64PureLeafStrip(xs: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return reverse(acc);
  } else {
    const ins = head(xs);
    const r1 = tail(xs);
    if ((al_equal(ins, [sym("stp-pre"), 29n, 30n, 31n, -2n]) &&
      pairp(r1) &&
      al_equal(head(r1), [sym("mov-rr"), 29n, 31n]))) {
      const r2 = tail(r1);
      if ((pairp(r2) &&
        al_equal(head(r2), [sym("sub-i"), 31n, 31n, 16n]) &&
        pairp(tail(r2)) &&
        al_equal(head(tail(r2)), [sym("stur-x"), 31n, 29n, -8n]))) {
        return xaBeA64PureLeafStrip(tail(tail(r2)), acc);
      } else {
        return xaBeA64PureLeafStrip(r2, acc);
      }
    } else if ((al_equal(ins, [sym("mov-rr"), 31n, 29n]) &&
      pairp(r1) &&
      al_equal(head(r1), [sym("ldp-post"), 29n, 30n, 31n, 2n]))) {
      return xaBeA64PureLeafStrip(tail(r1), acc);
    } else if (al_equal(ins, [sym("ldp-post"), 29n, 30n, 31n, 2n])) {
      return xaBeA64PureLeafStrip(r1, acc);
    } else {
      return xaBeA64PureLeafStrip(r1, cons(ins, acc));
    }
  }
}

/**
 * Fold `(add-i d s 1)` / `(neg-r d s)` / `(mvn-r d s)` + `(csel dst a b cc)` into one `csinc`/`csneg`/`csinv`
 * (caller verifies `d == dst` or `d` is dead after `csel`). Returns the fused instruction or nil.
 */
export function xaBeA64PeepFoldCselOp(ins: unknown, ins1: unknown): unknown {
  const op = head(ins);
  if ((!(al_eq(head(ins1), sym("csel")) && (xaBeA64CcCode(nth(4n, ins1)) < 14n)))) {
    return null;
  } else {
    const cop = ((al_eq(op, sym("add-i")) && al_equal(nth(3n, ins), 1n)) ? sym("csinc") : (al_eq(op, sym("neg-r")) ? sym("csneg") : (al_eq(op, sym("mvn-r")) ? sym("csinv") : null)));
    if (((cop === null) || (!(nth(2n, ins) < 31n)))) {
      return null;
    } else {
      const d = nth(1n, ins);
      const s = nth(2n, ins);
      const dst = nth(1n, ins1);
      const a = nth(2n, ins1);
      const b = nth(3n, ins1);
      const cc = nth(4n, ins1);
      if ((al_equal(a, d) && (!(al_equal(b, d))) && (b < 31n))) {
        return [cop, dst, b, s, xaBeA64InvertCc(cc)];
      } else if ((al_equal(b, d) && (!(al_equal(a, d))) && (a < 31n))) {
        return [cop, dst, a, s, cc];
      } else {
        return null;
      }
    }
  }
}

/**
 * Elide unused `x29`/`x30` prologue/epilogue in pure zero-call `no-tc`+`noguard`+non-counted+non-fp-get leaves;
 * returns `ir` unchanged whenever any call, trap, or `x29`/`x30`/`sp` use exists (preserving all user backtraces).
 */
export function xaBeA64ElidePureLeafFrame(ir: unknown, noTcP: unknown, noguardP: unknown, countedP: unknown, hasFp: unknown): unknown {
  if ((al_truthy(noTcP) &&
    al_truthy(noguardP) &&
    (!al_truthy(countedP)) &&
    (!al_truthy(hasFp)) &&
    (!al_truthy(xaBeA64Tier2InP(ir))) &&
    al_truthy(xaBeA64PureLeafScan(ir, 0n)))) {
    return xaBeA64PureLeafStrip(ir, null);
  } else {
    return ir;
  }
}

/** AIR-L fixture for the NHR analysis: a leaf, a self-recursive fn, a caller of the leaf, an `hp` reader and its caller. */
export function xaBeA64NhrStSrc(): unknown {
  return "(air-module nhr_st (attrs privileged)\n    (func leaf ((a i64)) -> (i64) (attrs (effects) (caps))\n      (block entry ((a i64)) (= (r i64) (l.add a (i 1))) (ret r)))\n    (func rec ((a i64)) -> (i64) (attrs (effects trap) (caps))\n      (block entry ((a i64)) (= (r i64) (call (sym rec) a)) (ret r)))\n    (func mid ((a i64)) -> (i64) (attrs (effects trap) (caps))\n      (block entry ((a i64)) (= (r i64) (call (sym leaf) a)) (ret r)))\n    (func hpr ((a i64)) -> (i64) (attrs (effects hp) (caps) noguard)\n      (block entry ((a i64)) (= (h i64) (l.hp.get)) (ret h)))\n    (func up ((a i64)) -> (i64) (attrs (effects trap hp) (caps))\n      (block entry ((a i64)) (= (r i64) (call (sym hpr) a)) (ret r))))";
}

/** NHR analysis checks: transitive membership, pruning through an `hp` reader, and the local self-recursion check. */
export function xaBeA64NhrSelftest(): unknown {
  const pr = xaAirParseStr(xaBeA64NhrStSrc());
  const funcs = (al_truthy(head(pr)) ? xaAirModFuncs(tail(pr)) : null);
  const m = xaBeA64ComputeNhrFns(funcs);
  const byName = xaBeA64NhrStFind(funcs, "rec");
  const midFn = xaBeA64NhrStFind(funcs, "mid");
  return (
    (!(m === null))
      ? (
        m.has("leaf")
          ? (
            m.has("rec")
              ? (
                m.has("mid")
                  ? (
                    (!m.has("hpr"))
                      ? (
                        (!m.has("up"))
                          ? (
                            al_truthy(xaBeA64FnLocalNhrP(byName))
                              ? (
                                (!al_truthy(xaBeA64FnLocalNhrP(midFn)))
                                  ? (
                                    al_truthy(xaBeA64RtNhrP("rt_b_len"))
                                      ? (
                                        al_bool((!al_truthy(xaBeA64RtNhrP("rt_arena_enter")))) &&
                                        (
                                          al_bool((!al_truthy(xaBeA64RtNhrP("rt_w1d_in_nursery")))) &&
                                          al_bool((!al_truthy(xaBeA64RtNhrP("rt_alloc"))))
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
              )
              : null
          )
          : null
      )
      : null
  );
}

/** Find the AIR function named `nm` in `funcs` (nil when absent). */
export function xaBeA64NhrStFind(funcs: unknown, nm: unknown): unknown {
  if ((funcs === null)) {
    return null;
  } else if (al_equal(al_str(xaAirFnName(head(funcs))), nm)) {
    return head(funcs);
  } else {
    return xaBeA64NhrStFind(tail(funcs), nm);
  }
}

/** f64 constant checks: VFP imm8 encodability (incl. the 2^-3..31 range edges) and the exact `fmov-di` encoding. */
export function xaBeA64FconstSelftest(): unknown {
  return (
    al_bool((xaBeA64FmovImm8(xaBeA64F64ToBits(f64(1n))) === 112n)) &&
    (
      al_bool((xaBeA64FmovImm8(xaBeA64F64ToBits(f64(3n))) === 8n)) &&
      (
        al_bool((xaBeA64FmovImm8(xaBeA64F64ToBits(f64(-2.5))) === 132n)) &&
        (
          al_bool((xaBeA64FmovImm8(xaBeA64F64ToBits(f64(0.125))) === 64n)) &&
          (
            al_bool((xaBeA64FmovImm8(xaBeA64F64ToBits(f64(31n))) === 63n)) &&
            (
              al_bool((xaBeA64FmovImm8(xaBeA64F64ToBits(f64(32n))) === -1n)) &&
              (
                al_bool((xaBeA64FmovImm8(xaBeA64F64ToBits(f64(0.0625))) === -1n)) &&
                (
                  al_bool((xaBeA64FmovImm8(0n) === -1n)) &&
                  (
                    al_bool((xaBeA64FmovImm8(xaBeA64F64ToBits(f64(0.1))) === -1n)) &&
                    (
                      al_bool((xaBeA64FmovImm8(xaBeA64F64ToBits(f64("inf"))) === -1n)) &&
                      (
                        al_bool((xaBeA64FmovImm8(xaBeA64U64ToI64(9223372036854775808n)) === -1n)) &&
                        (
                          al_equal(xaBeA64InstWord([sym("fmov-di"), 1n, 112n], 0n, null), 510529537n) &&
                          al_equal(xaBeA64InstWord([sym("fmov-di"), 31n, 132n], 0n, null), 510693407n)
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
}

/**
 * Post-RA peephole checks: self/dead moves, frame reload forwarding (and non-frame refusal), cbz/cbnz fusion only with
 * dead flags on both paths, and `cset` sinking that stops at labels and `r` writers.
 */
export function xaBeA64PostPeepSelftest(): unknown {
  return (
    al_equal(xaBeA64PeepPost([[sym("mov-rr"), 3n, 3n], [sym("ret")]]), [[sym("ret")]]) &&
    (
      al_equal(xaBeA64PeepPost([[sym("mov-rr"), 4n, 5n], [sym("movz"), 4n, 1n, 0n], [sym("ret")]]), [[sym("movz"), 4n, 1n, 0n], [sym("ret")]]) &&
      (
        al_equal(xaBeA64PeepPost([[sym("mov-rr"), 4n, 5n], [sym("add-i"), 4n, 4n, 1n], [sym("ret")]]), [[sym("mov-rr"), 4n, 5n], [sym("add-i"), 4n, 4n, 1n], [sym("ret")]]) &&
        (
          al_equal(xaBeA64PeepPost([[sym("stur-x"), 5n, 29n, -24n], [sym("ldur-x"), 5n, 29n, -24n], [sym("ret")]]), [[sym("stur-x"), 5n, 29n, -24n], [sym("ret")]]) &&
          (
            al_equal(xaBeA64PeepPost([[sym("str-x"), 5n, 31n, 16n], [sym("ldr-x"), 6n, 31n, 16n], [sym("ret")]]), [[sym("str-x"), 5n, 31n, 16n], [sym("mov-rr"), 6n, 5n], [sym("ret")]]) &&
            (
              al_equal(xaBeA64PeepPost([[sym("stur-x"), 5n, 0n, 8n], [sym("ldur-x"), 6n, 0n, 8n], [sym("ret")]]), [[sym("stur-x"), 5n, 0n, 8n], [sym("ldur-x"), 6n, 0n, 8n], [sym("ret")]]) &&
              (
                al_equal(xaBeA64PeepPost([[sym("stur-x"), 5n, 29n, -8n], [sym("ldur-x"), 6n, 29n, -16n], [sym("ret")]]), [[sym("stur-x"), 5n, 29n, -8n], [sym("ldur-x"), 6n, 29n, -16n], [sym("ret")]]) &&
                (
                  al_equal(xaBeA64PeepPost([
                    [sym("cmp-i"), 3n, 0n],
                    [sym("bcond"), "eq", 7n],
                    [sym("movz"), 0n, 1n, 0n],
                    [sym("ret")],
                    [sym("lbl"), 7n],
                    [sym("movz"), 0n, 2n, 0n],
                    [sym("ret")]
                  ]), [
                    [sym("cbz"), 3n, 7n],
                    [sym("movz"), 0n, 1n, 0n],
                    [sym("ret")],
                    [sym("lbl"), 7n],
                    [sym("movz"), 0n, 2n, 0n],
                    [sym("ret")]
                  ]) &&
                  (
                    al_equal(xaBeA64PeepPost([
                      [sym("cmp-i"), 3n, 0n],
                      [sym("bcond"), "ne", 7n],
                      [sym("ret")],
                      [sym("lbl"), 7n],
                      [sym("movz"), 0n, 2n, 0n],
                      [sym("ret")]
                    ]), [[sym("cbnz"), 3n, 7n], [sym("ret")], [sym("lbl"), 7n], [sym("movz"), 0n, 2n, 0n], [sym("ret")]]) &&
                    (
                      al_equal(xaBeA64PeepPost([
                        [sym("cmp-i"), 3n, 0n],
                        [sym("bcond"), "eq", 7n],
                        [sym("ret")],
                        [sym("lbl"), 7n],
                        [sym("cset"), 0n, "eq"],
                        [sym("ret")]
                      ]), [
                        [sym("cmp-i"), 3n, 0n],
                        [sym("bcond"), "eq", 7n],
                        [sym("ret")],
                        [sym("lbl"), 7n],
                        [sym("cset"), 0n, "eq"],
                        [sym("ret")]
                      ]) &&
                      (
                        al_equal(xaBeA64PeepPost([
                          [sym("cmp-i"), 3n, 0n],
                          [sym("bcond"), "ne", 7n],
                          [sym("cset"), 0n, "eq"],
                          [sym("ret")],
                          [sym("lbl"), 7n],
                          [sym("ret")]
                        ]), [
                          [sym("cmp-i"), 3n, 0n],
                          [sym("bcond"), "ne", 7n],
                          [sym("cset"), 0n, "eq"],
                          [sym("ret")],
                          [sym("lbl"), 7n],
                          [sym("ret")]
                        ]) &&
                        (
                          al_equal(xaBeA64PeepPost([[sym("cmp-i"), 3n, 0n], [sym("bcond"), "lt", 7n], [sym("ret")], [sym("lbl"), 7n], [sym("ret")]]), [[sym("cmp-i"), 3n, 0n], [sym("bcond"), "lt", 7n], [sym("ret")], [sym("lbl"), 7n], [sym("ret")]]) &&
                          (
                            al_equal(xaBeA64PeepPre([
                              [sym("fcmp-d"), 0n, 1n],
                              [sym("cset"), 0n, "mi"],
                              [sym("adr-ldr-x"), 1n, "rt_val_t"],
                              [sym("movz"), 2n, 7n, 0n],
                              [sym("cmp-i"), 0n, 0n],
                              [sym("csel"), 0n, 1n, 2n, "ne"]
                            ]), [
                              [sym("fcmp-d"), 0n, 1n],
                              [sym("adr-ldr-x"), 1n, "rt_val_t"],
                              [sym("movz"), 2n, 7n, 0n],
                              [sym("cset"), 0n, "mi"],
                              [sym("cmp-i"), 0n, 0n],
                              [sym("csel"), 0n, 1n, 2n, "ne"]
                            ]) &&
                            (
                              al_equal(xaBeA64PeepPre([[sym("cset"), 0n, "mi"], [sym("lbl"), 9n], [sym("movz"), 2n, 7n, 0n], [sym("cmp-i"), 0n, 0n]]), [[sym("cset"), 0n, "mi"], [sym("lbl"), 9n], [sym("movz"), 2n, 7n, 0n], [sym("cmp-i"), 0n, 0n]]) &&
                              (
                                al_equal(xaBeA64PeepPre([[sym("cset"), 0n, "mi"], [sym("movz"), 0n, 7n, 0n], [sym("cmp-i"), 0n, 0n]]), [[sym("cset"), 0n, "mi"], [sym("movz"), 0n, 7n, 0n], [sym("cmp-i"), 0n, 0n]]) &&
                                (
                                  al_equal(xaBeA64PeepPre([
                                    [sym("cset"), 0n, "eq"],
                                    [sym("add-i"), 2n, 1n, 1n],
                                    [sym("cmp-i"), 0n, 0n],
                                    [sym("csel"), 0n, 2n, 1n, "ne"]
                                  ]), [
                                    [sym("add-i"), 2n, 1n, 1n],
                                    [sym("cset"), 0n, "eq"],
                                    [sym("cmp-i"), 0n, 0n],
                                    [sym("csel"), 0n, 2n, 1n, "ne"]
                                  ]) &&
                                  (
                                    al_equal(xaBeA64PeepPre([
                                      [sym("cset"), 0n, "eq"],
                                      [sym("neg-r"), 2n, 1n],
                                      [sym("cmp-i"), 0n, 0n],
                                      [sym("csel"), 0n, 2n, 1n, "ne"]
                                    ]), [
                                      [sym("neg-r"), 2n, 1n],
                                      [sym("cset"), 0n, "eq"],
                                      [sym("cmp-i"), 0n, 0n],
                                      [sym("csel"), 0n, 2n, 1n, "ne"]
                                    ]) &&
                                    (
                                      al_equal(xaBeA64ElidePureLeafFrame([
                                        [sym("lbl"), "f"],
                                        [sym("stp-pre"), 29n, 30n, 31n, -2n],
                                        [sym("mov-rr"), 29n, 31n],
                                        [sym("sub-i"), 31n, 31n, 16n],
                                        [sym("stur-x"), 31n, 29n, -8n],
                                        [sym("add-i"), 0n, 0n, 1n],
                                        [sym("mov-rr"), 31n, 29n],
                                        [sym("ldp-post"), 29n, 30n, 31n, 2n],
                                        [sym("ret")]
                                      ], true, true, null, null), [[sym("lbl"), "f"], [sym("add-i"), 0n, 0n, 1n], [sym("ret")]]) &&
                                      (
                                        al_equal(xaBeA64ElidePureLeafFrame([
                                          [sym("lbl"), "f"],
                                          [sym("stp-pre"), 29n, 30n, 31n, -2n],
                                          [sym("mov-rr"), 29n, 31n],
                                          [sym("bl"), "g"],
                                          [sym("ldp-post"), 29n, 30n, 31n, 2n],
                                          [sym("ret")]
                                        ], true, true, null, null), [
                                          [sym("lbl"), "f"],
                                          [sym("stp-pre"), 29n, 30n, 31n, -2n],
                                          [sym("mov-rr"), 29n, 31n],
                                          [sym("bl"), "g"],
                                          [sym("ldp-post"), 29n, 30n, 31n, 2n],
                                          [sym("ret")]
                                        ]) &&
                                        (
                                          al_equal(xaBeA64ElidePureLeafFrame([
                                            [sym("lbl"), "f"],
                                            [sym("stp-pre"), 29n, 30n, 31n, -2n],
                                            [sym("mov-rr"), 29n, 31n],
                                            [sym("add-i"), 0n, 0n, 1n],
                                            [sym("ldp-post"), 29n, 30n, 31n, 2n],
                                            [sym("ret")]
                                          ], null, true, null, null), [
                                            [sym("lbl"), "f"],
                                            [sym("stp-pre"), 29n, 30n, 31n, -2n],
                                            [sym("mov-rr"), 29n, 31n],
                                            [sym("add-i"), 0n, 0n, 1n],
                                            [sym("ldp-post"), 29n, 30n, 31n, 2n],
                                            [sym("ret")]
                                          ]) &&
                                          (
                                            al_equal(xaBeA64PeepPairLdst(
                                              [[sym("ldur-x"), 1n, 29n, -16n], [sym("ldur-x"), 2n, 29n, -8n], [sym("ret")]],
                                              null
                                            ), [[sym("ldp-off"), 1n, 2n, 29n, -2n], [sym("ret")]]) &&
                                            (
                                              al_equal(xaBeA64PeepPairLdst(
                                                [[sym("str-d"), 0n, 31n, 16n], [sym("str-d"), 1n, 31n, 24n], [sym("ret")]],
                                                null
                                              ), [[sym("stp-d-off"), 0n, 1n, 31n, 2n], [sym("ret")]]) &&
                                              (
                                                al_equal(xaBeA64PeepPairLdst([[sym("ldr-x"), 0n, 0n, 0n], [sym("ldr-x"), 1n, 0n, 8n], [sym("ret")]], null), [[sym("ldr-x"), 0n, 0n, 0n], [sym("ldr-x"), 1n, 0n, 8n], [sym("ret")]]) &&
                                                (
                                                  al_equal(xaBeA64PeepPairLdst([[sym("ldr-x"), 1n, 0n, 0n], [sym("ldr-x"), 1n, 0n, 8n], [sym("ret")]], null), [[sym("ldr-x"), 1n, 0n, 0n], [sym("ldr-x"), 1n, 0n, 8n], [sym("ret")]]) &&
                                                  al_equal(xaBeA64PeepPairLdst(
                                                    [[sym("ldr-x"), 1n, 0n, 512n], [sym("ldr-x"), 2n, 0n, 520n], [sym("ret")]],
                                                    null
                                                  ), [[sym("ldr-x"), 1n, 0n, 512n], [sym("ldr-x"), 2n, 0n, 520n], [sym("ret")]])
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
  );
}

/** Combined P9 AArch64 peephole/NHR/f64-constant selftest returning t, or raising with the failing group's name. */
export function xaBeA64P9PeepSelftest(): unknown {
  if ((!al_truthy(xaBeA64FconstSelftest()))) {
    throw new Error("a64 P9 f64 constant selftest failed");
  } else if ((!al_truthy(xaBeA64PostPeepSelftest()))) {
    throw new Error("a64 P9 post-RA peephole selftest failed");
  } else if ((!al_truthy(xaBeA64NhrSelftest()))) {
    throw new Error("a64 P9 NHR selftest failed");
  } else {
    return true;
  }
}

// local
function xaBeA64HcImmWeight(op: unknown, idx: unknown, c: unknown): bigint {
  if (((!numberp(c)) || f64p(c))) {
    return 0n;
  } else if (((al_equal(op, "l.mul") || al_equal(op, "l.umulh") || al_equal(op, "l.mulh")) && (idx === 1n))) {
    if (((c < 0n) || (c > 65535n))) {
      return 8n;
    } else if ((c > 1n)) {
      return 3n;
    } else {
      return 0n;
    }
  } else if (((al_equal(op, "l.udiv") || al_equal(op, "l.sdiv")) && (idx === 0n))) {
    if (((c < 0n) || (c > 65535n))) {
      return 6n;
    } else {
      return 0n;
    }
  } else if ((al_equal(op, "l.add") ||
    al_equal(op, "l.sub") ||
    al_equal(op, "l.lt") ||
    al_equal(op, "l.le") ||
    al_equal(op, "l.gt") ||
    al_equal(op, "l.ge") ||
    al_equal(op, "l.eq") ||
    al_equal(op, "l.ne"))) {
    if (((c >= 0n) && (c <= 4095n))) {
      return 0n;
    } else if (((c < 0n) || (c > 65535n))) {
      return 6n;
    } else {
      return 2n;
    }
  } else {
    return 0n;
  }
}

// local
function xaBeA64HcAddCnt(c: unknown, w: bigint, cntM: unknown, ks: unknown): unknown {
  if ((w <= 0n)) {
    return cons(cntM, ks);
  } else {
    const prev = (cntM.has(c) ? (cntM.get(c) ?? null) : 0n);
    const nks = ((prev === 0n) ? cons(c, ks) : ks);
    return cons(mapPut(cntM, c, al_wrap((prev + w))), nks);
  }
}

// local
function xaBeA64HcCountInsts(insts: readonly unknown[], i: bigint, n: bigint, valtbl: unknown, cntM: unknown, ks: unknown): unknown {
  if ((i >= n)) {
    return cons(cntM, ks);
  } else {
    const ins = al_vec_ref(insts, i);
    const op = al_str(xaAirInstOp(ins));
    const args = xaAirInstArgs(ins);
    const dsts = xaAirInstDsts(ins);
    const i64Ok = (
      pairp(dsts) &&
      (
        al_equal(al_str(xaAirVDstType(head(dsts))), "i64") ||
        (
          al_equal(al_str(xaAirVDstType(head(dsts))), "b1") &&
          (
            pairp(args) &&
            (
              pairp(tail(args)) &&
              (
                al_equal(al_str(xaAirVOpType(nth(0n, args), valtbl)), "i64") &&
                al_equal(al_str(xaAirVOpType(nth(1n, args), valtbl)), "i64")
              )
            )
          )
        )
      )
    );
    if (((!al_truthy(i64Ok)) ||
      (!pairp(args)) ||
      (!pairp(tail(args))) ||
      (al_equal(op, "l.add") && al_equal(nth(1n, args), [sym("imm-i"), 0n])))) {
      return xaBeA64HcCountInsts(insts, al_wrap((i + 1n)), n, valtbl, cntM, ks);
    } else {
      const a0 = nth(0n, args);
      const a1 = nth(1n, args);
      const r0 = (
        al_eq(xaAirVOpTag(a0), sym("imm-i"))
          ? xaBeA64HcAddCnt(xaAirVOpArg1(a0), xaBeA64HcImmWeight(op, 0n, xaAirVOpArg1(a0)), cntM, ks)
          : cons(cntM, ks)
      );
      const r1 = (
        al_eq(xaAirVOpTag(a1), sym("imm-i"))
          ? xaBeA64HcAddCnt(xaAirVOpArg1(a1), xaBeA64HcImmWeight(op, 1n, xaAirVOpArg1(a1)), head(r0), tail(r0))
          : r0
      );
      return xaBeA64HcCountInsts(insts, al_wrap((i + 1n)), n, valtbl, head(r1), tail(r1));
    }
  }
}

// local
function xaBeA64HcCountBlks(bids: unknown, bm: unknown, valtbl: unknown, cntM: unknown, ks: unknown): unknown {
  if ((bids === null)) {
    return cons(cntM, ks);
  } else {
    const iv = (bm.get(head(bids)) ?? null);
    const r = xaBeA64HcCountInsts(iv, 0n, al_len(iv), valtbl, cntM, ks);
    return xaBeA64HcCountBlks(tail(bids), bm, valtbl, head(r), tail(r));
  }
}

// local
function xaBeA64HcPickBest(ks: unknown, cntM: unknown, taken: unknown, bestK: unknown, bestW: bigint): unknown {
  if ((ks === null)) {
    return bestK;
  } else {
    const k = head(ks);
    const w = (cntM.get(k) ?? null);
    if (((!taken.has(k)) && (w > bestW))) {
      return xaBeA64HcPickBest(tail(ks), cntM, taken, k, w);
    } else {
      return xaBeA64HcPickBest(tail(ks), cntM, taken, bestK, bestW);
    }
  }
}

// local
function xaBeA64HcPickN(ks: unknown, cntM: unknown, valtbl: unknown, rem: bigint, id: bigint, km: unknown, insAcc: unknown): unknown {
  if ((rem <= 0n)) {
    return [km, reverse(insAcc), id];
  } else {
    const bk = xaBeA64HcPickBest(ks, cntM, km, null, 3n);
    if ((bk === null)) {
      return [km, reverse(insAcc), id];
    } else {
      const fr = xaAirOptFreshVar("_a64k_", id, valtbl);
      const vn = head(fr);
      const mi = xaAirMkInst([[vn, "i64"]], "l.add", [[sym("imm-i"), bk], [sym("imm-i"), 0n]], null, null, null);
      return xaBeA64HcPickN(ks, cntM, valtbl, al_wrap((rem - 1n)), tail(fr), mapPut(km, bk, vn), cons(mi, insAcc));
    }
  }
}

// local
function xaBeA64HcRwInsts(insts: readonly unknown[], i: bigint, n: bigint, valtbl: unknown, km: unknown, acc: unknown, chg: unknown): unknown {
  if ((i >= n)) {
    if (al_truthy(chg)) {
      return xaAirListToVec(reverse(acc));
    } else {
      return null;
    }
  } else {
    const ins = al_vec_ref(insts, i);
    const op = al_str(xaAirInstOp(ins));
    const args = xaAirInstArgs(ins);
    const dsts = xaAirInstDsts(ins);
    const i64Ok = (
      pairp(dsts) &&
      (
        al_equal(al_str(xaAirVDstType(head(dsts))), "i64") ||
        (
          al_equal(al_str(xaAirVDstType(head(dsts))), "b1") &&
          (
            pairp(args) &&
            (
              pairp(tail(args)) &&
              (
                al_equal(al_str(xaAirVOpType(nth(0n, args), valtbl)), "i64") &&
                al_equal(al_str(xaAirVOpType(nth(1n, args), valtbl)), "i64")
              )
            )
          )
        )
      )
    );
    if (((!al_truthy(i64Ok)) ||
      (!pairp(args)) ||
      (!pairp(tail(args))) ||
      (al_equal(op, "l.add") && al_equal(nth(1n, args), [sym("imm-i"), 0n])))) {
      return xaBeA64HcRwInsts(insts, al_wrap((i + 1n)), n, valtbl, km, cons(ins, acc), chg);
    } else {
      const a0 = nth(0n, args);
      const a1 = nth(1n, args);
      const h0 = (
        al_eq(xaAirVOpTag(a0), sym("imm-i")) &&
        (
          al_bool((xaBeA64HcImmWeight(op, 0n, xaAirVOpArg1(a0)) > 0n)) &&
          al_bool(km.has(xaAirVOpArg1(a0)))
        )
      );
      const h1 = (
        al_eq(xaAirVOpTag(a1), sym("imm-i")) &&
        (
          al_bool((xaBeA64HcImmWeight(op, 1n, xaAirVOpArg1(a1)) > 0n)) &&
          al_bool(km.has(xaAirVOpArg1(a1)))
        )
      );
      if ((al_truthy(h0) || al_truthy(h1))) {
        const na0 = (al_truthy(h0) ? [sym("var"), (km.get(xaAirVOpArg1(a0)) ?? null)] : a0);
        const na1 = (al_truthy(h1) ? [sym("var"), (km.get(xaAirVOpArg1(a1)) ?? null)] : a1);
        const nins = xaAirMkInst(
          dsts,
          xaAirInstOp(ins),
          cons(na0, cons(na1, tail(tail(args)))),
          xaAirInstFacts(ins),
          xaAirInstSrc(ins),
          xaAirInstAttrs(ins)
        );
        return xaBeA64HcRwInsts(insts, al_wrap((i + 1n)), n, valtbl, km, cons(nins, acc), true);
      } else {
        return xaBeA64HcRwInsts(insts, al_wrap((i + 1n)), n, valtbl, km, cons(ins, acc), chg);
      }
    }
  }
}

// local
function xaBeA64HcRwBlks(bids: unknown, bm: unknown, valtbl: unknown, km: unknown): unknown {
  if ((bids === null)) {
    return bm;
  } else {
    const b = head(bids);
    const iv = (bm.get(b) ?? null);
    const nv = xaBeA64HcRwInsts(iv, 0n, al_len(iv), valtbl, km, null, null);
    return xaBeA64HcRwBlks(tail(bids), ((nv === null) ? bm : mapPut(bm, b, nv)), valtbl, km);
  }
}

// local
function xaBeA64HcLoops(hdrs: unknown, hm: unknown, predsM: unknown, rn: unknown, rpo: unknown, blocks: unknown, blkidx: unknown, valtbl: unknown, bm: unknown, entryIns: unknown, id: bigint, chg: unknown): unknown {
  if ((hdrs === null)) {
    return [bm, entryIns, id, chg];
  } else {
    const h = head(hdrs);
    const li = xaAirOptLicmLoopInfo(h, hm, predsM, rn, rpo, bm, blocks, blkidx, valtbl);
    const bids = nth(1n, li);
    const pre = nth(2n, li);
    if (((pre === null) || (!(al_truthy(xaAirOptLhLoopSafeP(bids, bm)))))) {
      return xaBeA64HcLoops(tail(hdrs), hm, predsM, rn, rpo, blocks, blkidx, valtbl, bm, entryIns, id, chg);
    } else {
      const cr = xaBeA64HcCountBlks(bids, bm, valtbl, new Map(), null);
      const pr = xaBeA64HcPickN(tail(cr), head(cr), valtbl, 6n, id, new Map(), null);
      const km = nth(0n, pr);
      const pins = nth(1n, pr);
      if ((pins === null)) {
        return xaBeA64HcLoops(tail(hdrs), hm, predsM, rn, rpo, blocks, blkidx, valtbl, bm, entryIns, nth(2n, pr), chg);
      } else {
        const bm1 = xaBeA64HcRwBlks(bids, bm, valtbl, km);
        if (al_eq(pre, sym("entry"))) {
          return xaBeA64HcLoops(tail(hdrs), hm, predsM, rn, rpo, blocks, blkidx, valtbl, bm1, xaAppendFast(entryIns, pins), nth(2n, pr), true);
        } else {
          const pv = (bm1.get(pre) ?? null);
          const npv = xaAirOptLicmVecAppend(pv, 0n, al_len(pv), pins, null);
          return xaBeA64HcLoops(tail(hdrs), hm, predsM, rn, rpo, blocks, blkidx, valtbl, mapPut(bm1, pre, npv), entryIns, nth(2n, pr), true);
        }
      }
    }
  }
}

/** Hoist up to 6 multi-instruction / >12-bit immediates out of call-free natural loops on AArch64. */
export function xaBeA64HoistLoopConsts(fn: unknown): unknown {
  const blocks = xaAirFnBlocks(fn);
  const nb = (vecp(blocks) ? al_len(blocks) : 0n);
  const blkidx = xaAirFnBlkidx(fn);
  if (((nb <= 1n) ||
    (blkidx === null) ||
    al_truthy(xaAirVHasAttrP(xaAirFnAttrs(fn), "isr")) ||
    (!(al_truthy(xaAirOptLicmHasRetreatP(blocks, 0n, nb, blkidx)))) ||
    al_truthy(xaAirOptHasHandlerP(blocks, 0n, nb)) ||
    al_truthy(xaAirOptRpoHasHcaseP(xaAirOptLicmIota(0n, nb, null), blocks)))) {
    return fn;
  } else {
    const valtbl = xaAirFnValtbl(fn);
    const pri = xaAirOptBlksPri(blocks, blkidx);
    const predsM = nth(0n, pri);
    const rpo = nth(1n, pri);
    const idom = nth(2n, pri);
    const hm = xaAirOptLicmBackedges(rpo, blocks, blkidx, idom, new Map());
    if ((al_len(hm) === 0n)) {
      return fn;
    } else {
      const rn = xaAirOptBuildRpoNum(rpo, 0n, new Map());
      const bm0 = xaAirOptLicmBmInit(blocks, 0n, nb, new Map());
      const hdrs = xaAirOptLicmHeaders(rpo, hm, null);
      const res = xaBeA64HcLoops(hdrs, hm, predsM, rn, rpo, blocks, blkidx, valtbl, bm0, null, 0n, null);
      if ((!(al_truthy(nth(3n, res))))) {
        return fn;
      } else {
        const blks = xaAirOptLicmBlksFromBm(blocks, 0n, nb, nth(0n, res), null);
        const blks2 = ((nth(1n, res) === null) ? blks : xaAirOptLicmEntryPre(blks, nth(1n, res), blkidx, valtbl));
        return xaAirOptRebuildFn(fn, xaAirListToVec(blks2));
      }
    }
  }
}

