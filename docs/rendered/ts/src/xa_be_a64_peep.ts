// [Alien pure view (ts) | 39 fns, 0 structs | 0 effectful]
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

/**
 * Materialize f64 bits into FPR `freg` with the shortest sequence: `movi` for +0.0, one `fmov #imm8`, a data-pool
 * `adrp`+`add`+`ldr d` through GPR `tmp` when the move-wide form needs >= 3 insns, else move-wide into `tmp` + `fmov`.
 */
export function xaBeA64EmitF64BitsFpr(bits: unknown, freg: unknown, tmp: unknown, st: unknown): unknown {
  const imm8 = xaBeA64FmovImm8(bits);
  if (al_equal(bits, 0n)) {
    return xaBeA64Emit([sym("v-movi0"), freg], st);
  } else if ((imm8 >= 0n)) {
    return xaBeA64Emit([sym("fmov-di"), freg, imm8], st);
  } else if ((xaListLen(xaBeA64EmitImm64Onto(tmp, bits, null)) >= 3n)) {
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
                              al_equal(xaBeA64PeepPre([[sym("cset"), 0n, "mi"], [sym("movz"), 0n, 7n, 0n], [sym("cmp-i"), 0n, 0n]]), [[sym("cset"), 0n, "mi"], [sym("movz"), 0n, 7n, 0n], [sym("cmp-i"), 0n, 0n]])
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

