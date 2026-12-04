// [Alien pure view (ts) | 44 fns, 0 structs | 6 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s: string): symbol => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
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
function al_sub(s: any, i: any, j: any): any { // sub: byte-string slice. APPROXIMATE: a cut inside a multi-byte character decodes to U+FFFD (JS strings cannot hold raw bytes)
  if (typeof s !== "string") return s.slice(al_idx(i), al_idx(j));
  return new TextDecoder().decode(al_bytes(s).slice(al_idx(i), al_idx(j)));
}
const al_wrap = (x: any): any => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

/** Return t iff string s starts with prefix pfx. */
// local
function xaAcrA64StartsWithP(s: unknown, pfx: unknown): unknown {
  return (
    stringp(s) &&
    (
      stringp(pfx) &&
      (al_bool((al_len(s) >= al_len(pfx))) && al_equal(al_sub(s, 0n, al_len(pfx)), pfx))
    )
  );
}

/** Look up a statically named handwritten ASM root entry (name ptypes rtypes) in roots, or nil. */
// local
function xaAcrA64AsmRoot(roots: unknown, name: unknown): unknown {
  if ((roots === null)) {
    return null;
  } else if (al_equal(name, head(head(roots)))) {
    return head(roots);
  } else {
    return xaAcrA64AsmRoot(tail(roots), name);
  }
}

/** Verify lowered SSA argument types match the exact expected native ABI parameter types. */
// local
function xaAcrA64AsmArgsMatch(args: unknown, types: unknown, table: unknown): unknown {
  if ((args === null)) {
    return al_bool((types === null));
  } else if ((types === null)) {
    return null;
  } else if (al_equal(xaAirVOpType(head(args), table), head(types))) {
    return xaAcrA64AsmArgsMatch(tail(args), tail(types), table);
  } else {
    return null;
  }
}

/** Check a lowered call or tailcall against declared handwritten ASM root signatures. */
// local
function xaAcrA64AsmSigOk(args: unknown, rets: unknown, table: unknown, roots: unknown): unknown {
  const root = xaAcrA64AsmRoot(roots, xaAirVCalleeName(args));
  return (
    (root === null)
      ? true
      : (al_equal(nth(2n, root), rets) ? xaAcrA64AsmArgsMatch(tail(args), nth(1n, root), table) : null)
  );
}

/** Walk all instructions in one AIR-L block and fail closed on any ASM root signature mismatch. */
// local
function xaAcrA64CheckAsmInsts(is: unknown, i: unknown, n: unknown, table: unknown, roots: unknown): unknown {
  if ((i >= n)) {
    return true;
  } else {
    const ins = xaAirVInstAt(is, i);
    const op = xaAirInstOp(ins);
    if ((al_truthy(xaAirVAnyCallOpP(op)) &&
      (!(al_truthy(xaAcrA64AsmSigOk(xaAirInstArgs(ins), xaAcrParamTypes(xaAirInstDsts(ins), null), table, roots)))))) {
      throw new Error(("acr-compile-a64: ASM call signature mismatch: " + xaAirVCalleeName(xaAirInstArgs(ins))));
    } else {
      return xaAcrA64CheckAsmInsts(is, al_wrap((i + 1n)), n, table, roots);
    }
  }
}

/** Walk all blocks and tailcall terminators of one AIR-L function to verify ASM root signatures. */
// local
function xaAcrA64CheckAsmBlocks(bs: unknown, i: unknown, n: unknown, table: unknown, rets: unknown, roots: unknown): unknown {
  if ((i >= n)) {
    return true;
  } else {
    const b = xaAirVBlkAt(bs, i);
    const is = xaAirBlkInsts(b);
    const term = xaAirBlkTerm(b);
    const op = xaAirTermOp(term);
    xaAcrA64CheckAsmInsts(is, 0n, xaAirVNinsts(is), table, roots);
    if (((al_equal(op, "tailcall.rt") || al_equal(op, "tailcall") || al_equal(op, "tailcall.u")) &&
      (!(al_truthy(xaAcrA64AsmSigOk(xaAirTermArgs(term), rets, table, roots)))))) {
      throw new Error(("acr-compile-a64: ASM tailcall signature mismatch: " + xaAirVCalleeName(xaAirTermArgs(term))));
    } else {
      return xaAcrA64CheckAsmBlocks(bs, al_wrap((i + 1n)), n, table, rets, roots);
    }
  }
}

/** Check every lowered optional runtime routine against declared handwritten ASM root signatures. */
// local
function xaAcrA64CheckAsmCalls(fs: unknown, roots: unknown): unknown {
  if ((fs === null)) {
    return true;
  } else {
    const f = head(fs);
    const bs = xaAirFnBlocks(f);
    xaAcrA64CheckAsmBlocks(bs, 0n, xaAirVNblks(bs), xaAirFnValtbl(f), xaAirFnRets(f), roots);
    return xaAcrA64CheckAsmCalls(tail(fs), roots);
  }
}

/**
 * Scan an AArch64 IR instruction list for all (lbl name) definitions, failing closed on duplicates
 * and returning normalized label-only placeholders ((label name) ...) for xa-acr-validate-manifest.
 */
// local
function xaAcrA64ScanAsmLbls(insts: unknown, seen: unknown, acc: unknown): unknown {
  if ((insts === null)) {
    return xaAcrOk(reverse(acc));
  } else {
    const ins = head(insts);
    const op = (pairp(ins) ? head(ins) : null);
    if (al_eq(op, sym("lbl"))) {
      const nm = nth(1n, ins);
      if ((!stringp(nm))) {
        return xaAcrErr("acr-compile-a64: non-string label in AArch64 ASM IR");
      } else if ((!(xaSbGet(nm, seen) === null))) {
        return xaAcrErr(("acr-compile-a64: duplicate AArch64 ASM label: " + nm));
      } else {
        return xaAcrA64ScanAsmLbls(tail(insts), xaSbPut(nm, true, seen), cons([0n, nm], acc));
      }
    } else {
      return xaAcrA64ScanAsmLbls(tail(insts), seen, acc);
    }
  }
}

/** Build the combined AArch64 ACR runtime + dirty-I/O + epoll reactor handwritten ASM IR. */
// local
function xaAcrA64FullAsmIr(): unknown {
  return xaAppendFast(xaAcrA64SwitchRuntimeIr(), xaAcrReactorA64AsmIr());
}

/**
 * Build the validated AArch64 ACR runtime + dirty-I/O + epoll reactor manifest record using label
 * placeholders derived directly from the real AArch64 handwritten ASM IR.
 */
export function xaAcrA64Manifest(a64AsmIr: unknown): unknown {
  const chk = xaBeA64CheckIrOpts(a64AsmIr, null, 0n, true);
  if ((head(chk) === null)) {
    throw new Error(("acr-compile-a64: AArch64 ASM IR check failed: " + xaBeA64JoinErrs(tail(chk))));
  } else {
    const lsr = xaAcrA64ScanAsmLbls(a64AsmIr, new Map(), null);
    if ((!al_truthy(xaAcrOkP(lsr)))) {
      throw new Error(tail(lsr));
    } else {
      const dioForms = xaAcrCDropDioEpollForms(xaAcrDioForms(), null);
      const dioSigs = xaAcrCDropDioEpollSigs(xaAcrDioExpectedSigs(), null);
      return xaAcrMkManifest(
        "xa_acr_runtime_dio_reactor_par_a64",
        xaAppendFast(
          xaAcrRtForms(),
          xaAppendFast(dioForms, xaAppendFast(xaAcrReactorForms(), xaAcrParForms()))
        ),
        xaAppendFast(
          xaAcrRtExpectedSigs(),
          xaAppendFast(dioSigs, xaAppendFast(xaAcrReactorExpectedSigs(), xaAcrParExpectedSigs()))
        ),
        null,
        tail(lsr),
        xaAppendFast(
          xaAcrRtAsmRoots(),
          xaAppendFast(
            xaAcrReactorAsmRoots(),
            [["rt_acr_sys_epoll_wait", ["i64", "i64", "i64", "i64"], ["i64"]]]
          )
        ),
        xaAppendFast(
          xaAcrRtDataIr(),
          xaAppendFast(xaAcrDioDataIr(), xaAppendFast(xaAcrReactorDataIr(), xaAcrParDataIr()))
        ),
        xaAppendFast(
          xaAcrRtDataLabels(),
          xaAppendFast(xaAcrDioDataLabels(), xaAppendFast(xaAcrReactorDataLabels(), xaAcrParDataLabels()))
        ),
        xaAppendFast(
          xaAcrRtRelocTargets(),
          xaAppendFast(
            xaAcrDioRelocTargets(),
            xaAppendFast(xaAcrReactorRelocTargets(), xaAcrParRelocTargets())
          )
        )
      );
    }
  }
}

/** Return t iff external target label lbl is a known noreturn error trap or unwind/guard exit. */
// local
function xaAcrA64KnownTrapP(lbl: unknown): unknown {
  return (
    stringp(lbl)
      ? al_or(
        xaAcrA64StartsWithP(lbl, "rt_err_"),
        () => al_or(
          xaAcrA64StartsWithP(lbl, "rt_prim_oob"),
          () => al_or(
            xaAcrA64StartsWithP(lbl, "rt_tail_guard"),
            () => (
              al_equal(lbl, "rt_div_zero") ||
              (
                al_equal(lbl, "rt_fatal_str") ||
                (
                  al_equal(lbl, "rt_gc_oom") ||
                  (
                    al_equal(lbl, "rt_sb_stack_err") ||
                    (
                      al_equal(lbl, "rt_sb_cap_err") ||
                      (
                        al_equal(lbl, "rt_sandbox_fuel_err") ||
                        (al_equal(lbl, "rt_b_error") || al_equal(lbl, "rt_unwind_return"))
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
}

/**
 * Update jump-table register tracking state across one non-terminating AArch64 instruction,
 * matching xa-be-a64-emit-switch-jtbl (`adr-lbl r xjtbl_*` -> `ldr-rx r r idx 1` -> `br r`).
 */
// local
function xaAcrA64StepJtbl(op: unknown, ins: unknown, jst: unknown): unknown {
  if (al_eq(op, sym("adr-lbl"))) {
    const rd = nth(1n, ins);
    const lbl = nth(2n, ins);
    if ((stringp(lbl) && al_truthy(xaAcrA64StartsWithP(lbl, "xjtbl_")))) {
      return [sym("base"), rd, lbl];
    } else {
      return null;
    }
  } else if (al_eq(op, sym("ldr-rx"))) {
    const rd = nth(1n, ins);
    const rn = nth(2n, ins);
    if ((pairp(jst) && al_eq(nth(0n, jst), sym("base")) && (rn === nth(1n, jst)))) {
      return [sym("loaded"), rd, nth(2n, jst)];
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/**
 * Construct a raw AArch64 machine basic block record:
 * (list bid icnt poll-p tkind targ fall-p lbls-rev).
 */
// local
function xaAcrA64MkRaw(bid: unknown, icnt: unknown, pollP: unknown, tkind: unknown, targ: unknown, fallP: unknown, lblsRev: unknown): unknown {
  return [bid, icnt, pollP, tkind, targ, fallP, lblsRev];
}

/**
 * Partition compiled AArch64 IR into machine basic blocks, splitting immediately after every
 * `(bl "rt_acr_poll")` so every intra-procedural poll-free path is exact.
 */
// local
function xaAcrA64CfgSplit(xs: unknown, bid: unknown, icnt: unknown, jst: unknown, lblsRev: unknown, lblMap: unknown, rawAcc: unknown): unknown {
  if ((xs === null)) {
    if (((icnt > 0n) || (!(lblsRev === null)))) {
      return cons(
        reverse(cons(xaAcrA64MkRaw(bid, icnt, null, sym("none"), null, null, lblsRev), rawAcc)),
        lblMap
      );
    } else {
      return cons(reverse(rawAcc), lblMap);
    }
  } else {
    const ins = head(xs);
    const rest = tail(xs);
    const op = (pairp(ins) ? head(ins) : null);
    if (al_eq(op, sym("lbl"))) {
      const lbl = nth(1n, ins);
      if ((icnt > 0n)) {
        const blk = xaAcrA64MkRaw(bid, icnt, null, sym("fall"), null, true, lblsRev);
        const nbid = al_wrap((bid + 1n));
        return xaAcrA64CfgSplit(rest, nbid, 0n, null, [lbl], xaSbPut(lbl, nbid, lblMap), cons(blk, rawAcc));
      } else {
        return xaAcrA64CfgSplit(rest, bid, 0n, null, cons(lbl, lblsRev), xaSbPut(lbl, bid, lblMap), rawAcc);
      }
    } else if (al_eq(op, sym("bl"))) {
      const tgt = nth(1n, ins);
      const nic = al_wrap((icnt + 1n));
      if (al_equal(tgt, "rt_acr_poll")) {
        const blk = xaAcrA64MkRaw(bid, nic, true, sym("poll"), null, null, lblsRev);
        return xaAcrA64CfgSplit(rest, al_wrap((bid + 1n)), 0n, null, null, lblMap, cons(blk, rawAcc));
      } else if (al_truthy(xaAcrA64KnownTrapP(tgt))) {
        const hasBrk = (pairp(rest) && (pairp(head(rest)) && al_eq(head(head(rest)), sym("brk"))));
        const rest1 = (al_truthy(hasBrk) ? tail(rest) : rest);
        const nic1 = (al_truthy(hasBrk) ? al_wrap((nic + 1n)) : nic);
        const blk = xaAcrA64MkRaw(bid, nic1, null, sym("trap"), tgt, null, lblsRev);
        return xaAcrA64CfgSplit(rest1, al_wrap((bid + 1n)), 0n, null, null, lblMap, cons(blk, rawAcc));
      } else {
        return xaAcrA64CfgSplit(rest, bid, nic, null, lblsRev, lblMap, rawAcc);
      }
    } else if ((al_eq(op, sym("bcond")) ||
      al_eq(op, sym("bcond-far")) ||
      al_eq(op, sym("cbz")) ||
      al_eq(op, sym("cbnz")) ||
      al_eq(op, sym("cbz-far")) ||
      al_eq(op, sym("cbnz-far")))) {
      const blk = xaAcrA64MkRaw(bid, al_wrap((icnt + 1n)), null, sym("jcc"), nth(2n, ins), true, lblsRev);
      return xaAcrA64CfgSplit(rest, al_wrap((bid + 1n)), 0n, null, null, lblMap, cons(blk, rawAcc));
    } else if ((al_eq(op, sym("tbz")) ||
      al_eq(op, sym("tbnz")) ||
      al_eq(op, sym("tbz-far")) ||
      al_eq(op, sym("tbnz-far")))) {
      const blk = xaAcrA64MkRaw(bid, al_wrap((icnt + 1n)), null, sym("jcc"), nth(3n, ins), true, lblsRev);
      return xaAcrA64CfgSplit(rest, al_wrap((bid + 1n)), 0n, null, null, lblMap, cons(blk, rawAcc));
    } else if (al_eq(op, sym("b"))) {
      const blk = xaAcrA64MkRaw(bid, al_wrap((icnt + 1n)), null, sym("jmp"), nth(1n, ins), null, lblsRev);
      return xaAcrA64CfgSplit(rest, al_wrap((bid + 1n)), 0n, null, null, lblMap, cons(blk, rawAcc));
    } else if (al_eq(op, sym("ret"))) {
      const blk = xaAcrA64MkRaw(bid, al_wrap((icnt + 1n)), null, sym("ret"), null, null, lblsRev);
      return xaAcrA64CfgSplit(rest, al_wrap((bid + 1n)), 0n, null, null, lblMap, cons(blk, rawAcc));
    } else if (al_eq(op, sym("brk"))) {
      const blk = xaAcrA64MkRaw(bid, al_wrap((icnt + 1n)), null, sym("trap"), "brk", null, lblsRev);
      return xaAcrA64CfgSplit(rest, al_wrap((bid + 1n)), 0n, null, null, lblMap, cons(blk, rawAcc));
    } else if (al_eq(op, sym("br"))) {
      const r = nth(1n, ins);
      const isJtbl = (pairp(jst) && (al_eq(nth(0n, jst), sym("loaded")) && al_bool((nth(1n, jst) === r))));
      const blk = xaAcrA64MkRaw(bid, al_wrap((icnt + 1n)), null, (al_truthy(isJtbl) ? sym("jtbl") : sym("br-ind")), (al_truthy(isJtbl) ? nth(2n, jst) : r), null, lblsRev);
      return xaAcrA64CfgSplit(rest, al_wrap((bid + 1n)), 0n, null, null, lblMap, cons(blk, rawAcc));
    } else {
      return xaAcrA64CfgSplit(rest, bid, al_wrap((icnt + 1n)), xaAcrA64StepJtbl(op, ins, jst), lblsRev, lblMap, rawAcc);
    }
  }
}

/** True iff any label in lbls starts with prefix pfx. */
// local
function xaAcrA64LblsHasPfxP(lbls: unknown, pfx: unknown): unknown {
  if ((lbls === null)) {
    return null;
  } else if (al_truthy(xaAcrA64StartsWithP(head(lbls), pfx))) {
    return true;
  } else {
    return xaAcrA64LblsHasPfxP(tail(lbls), pfx);
  }
}

/** Fallback scanner for jump-table trampoline blocks (xjta_* .. xjtd_*) immediately after a br block. */
// local
function xaAcrA64ScanLocalJtbl(rawVec: unknown, i: unknown, nb: unknown, acc: unknown): unknown {
  if ((i >= nb)) {
    return reverse(acc);
  } else {
    const lbls = nth(6n, al_at(rawVec, i));
    if (al_truthy(xaAcrA64LblsHasPfxP(lbls, "xjta_"))) {
      return xaAcrA64ScanLocalJtbl(rawVec, al_wrap((i + 1n)), nb, cons(i, acc));
    } else if (al_truthy(xaAcrA64LblsHasPfxP(lbls, "xjtd_"))) {
      return reverse(cons(i, acc));
    } else {
      return reverse(acc);
    }
  }
}

/** Fallback scanner collecting all block IDs carrying any xjta_* or xjtd_* label in the function. */
// local
function xaAcrA64AllJtblTargets(rawVec: unknown, i: unknown, nb: unknown, acc: unknown): unknown {
  if ((i >= nb)) {
    return reverse(acc);
  } else {
    const lbls = nth(6n, al_at(rawVec, i));
    if ((al_truthy(xaAcrA64LblsHasPfxP(lbls, "xjta_")) || al_truthy(xaAcrA64LblsHasPfxP(lbls, "xjtd_")))) {
      return xaAcrA64AllJtblTargets(rawVec, al_wrap((i + 1n)), nb, cons(i, acc));
    } else {
      return xaAcrA64AllJtblTargets(rawVec, al_wrap((i + 1n)), nb, acc);
    }
  }
}

/** Append block ID dst to succs if not already present. */
// local
function xaAcrA64AddSucc(dst: unknown, succs: unknown): unknown {
  if (al_truthy(xaAirVInListP(dst, succs))) {
    return succs;
  } else {
    return cons(dst, succs);
  }
}

/** Resolve a list of jump-table label names to local block IDs via lbl-map, failing closed if unknown. */
// local
function xaAcrA64ResolveJtblLbls(lbls: unknown, lblMap: unknown, fnName: unknown, acc: unknown): unknown {
  if ((lbls === null)) {
    return acc;
  } else {
    const l = head(lbls);
    const hit = xaSbGet(l, lblMap);
    if ((hit === null)) {
      throw new Error(xaCat4("acr-cfg-a64: jump table target not local in ", fnName, ": ", String(l)));
    } else {
      return xaAcrA64ResolveJtblLbls(tail(lbls), lblMap, fnName, xaAcrA64AddSucc(tail(hit), acc));
    }
  }
}

/** Resolve raw AArch64 machine blocks into (list icnt-vec succs-vec ext-vec) for the poll-free CFG. */
// local
function xaAcrA64CfgResolve(rawVec: unknown, i: unknown, nb: unknown, lblMap: unknown, jtblMap: unknown, fnName: unknown, icAcc: unknown, scAcc: unknown, exAcc: unknown): unknown {
  if ((i >= nb)) {
    return [xaAirListToVec(reverse(icAcc)), xaAirListToVec(reverse(scAcc)), xaAirListToVec(reverse(exAcc))];
  } else {
    const rb = al_at(rawVec, i);
    const icnt = nth(1n, rb);
    const pollP = nth(2n, rb);
    const tkind = nth(3n, rb);
    const targ = nth(4n, rb);
    const fallP = nth(5n, rb);
    const succs0 = ((al_truthy(fallP) && (al_wrap((i + 1n)) < nb)) ? [al_wrap((i + 1n))] : null);
    const res = (al_truthy(pollP) ? cons(null, null) : ((al_eq(tkind, sym("ret")) || al_eq(tkind, sym("trap")) || al_eq(tkind, sym("none"))) ? cons(null, null) : (al_eq(tkind, sym("fall")) ? cons(succs0, null) : (al_eq(tkind, sym("jcc")) ? (() => {
      const hit = xaSbGet(targ, lblMap);
      if ((!(hit === null))) {
        return cons(xaAcrA64AddSucc(tail(hit), succs0), null);
      } else if (al_truthy(xaAcrA64KnownTrapP(targ))) {
        return cons(succs0, null);
      } else {
        throw new Error(xaCat4("acr-cfg-a64: unresolved cond branch in ", fnName, " -> ", String(targ)));
      }
    })() : (al_eq(tkind, sym("jmp")) ? (() => {
      const hit = xaSbGet(targ, lblMap);
      if ((!(hit === null))) {
        return cons([tail(hit)], null);
      } else if (al_truthy(xaAcrA64KnownTrapP(targ))) {
        return cons(null, null);
      } else {
        return cons(null, targ);
      }
    })() : (al_eq(tkind, sym("jtbl")) ? (() => {
      const jhit = ((jtblMap === null) ? null : xaSbGet(targ, jtblMap));
      if ((!(jhit === null))) {
        const ts = xaAcrA64ResolveJtblLbls(tail(jhit), lblMap, fnName, null);
        if ((ts === null)) {
          throw new Error(("acr-cfg-a64: empty jump table in " + fnName));
        } else {
          return cons(ts, null);
        }
      } else {
        const t1 = xaAcrA64ScanLocalJtbl(rawVec, al_wrap((i + 1n)), nb, null);
        const ts = ((t1 === null) ? xaAcrA64AllJtblTargets(rawVec, 0n, nb, null) : t1);
        if ((ts === null)) {
          throw new Error(("acr-cfg-a64: unresolved jump table in " + fnName));
        } else {
          return cons(ts, null);
        }
      }
    })() : (al_eq(tkind, sym("br-ind")) ? cons(null, "indirect:br") : (() => { throw new Error(("acr-cfg-a64: unexpected terminator in " + fnName)); })())))))));
    return xaAcrA64CfgResolve(rawVec, al_wrap((i + 1n)), nb, lblMap, jtblMap, fnName, cons(icnt, icAcc), cons(head(res), scAcc), cons(tail(res), exAcc));
  }
}

/** Mark all successor block IDs in has-in as having an incoming edge in the poll-free CFG. */
// local
function xaAcrA64MarkSuccs(succs: unknown, hasIn: unknown): unknown {
  if ((succs === null)) {
    return hasIn;
  } else {
    return xaAcrA64MarkSuccs(tail(succs), xaSbPut(head(succs), true, hasIn));
  }
}

/** Collect in-degree presence map across all blocks in the poll-free CFG. */
// local
function xaAcrA64CollectIndeg(rawVec: unknown, succsV: unknown, i: unknown, nb: unknown, hasIn: unknown): unknown {
  if ((i >= nb)) {
    return hasIn;
  } else {
    const rb = al_at(rawVec, i);
    const has1 = (
      (al_truthy(nth(2n, rb)) && (al_wrap((i + 1n)) < nb))
        ? xaSbPut(al_wrap((i + 1n)), true, hasIn)
        : hasIn
    );
    return xaAcrA64CollectIndeg(rawVec, succsV, al_wrap((i + 1n)), nb, xaAcrA64MarkSuccs(al_at(succsV, i), has1));
  }
}

/** Collect entry roots (block 0 plus any other non-jtbl block with in-degree 0). */
// local
function xaAcrA64CollectRoots(rawVec: unknown, i: unknown, nb: unknown, hasIn: unknown, acc: unknown): unknown {
  if ((i >= nb)) {
    return reverse(acc);
  } else {
    const lbls = nth(6n, al_at(rawVec, i));
    if (((i === 0n) ||
      ((!(al_truthy(xaSbHasP(i, hasIn)))) &&
        (!(lbls === null)) &&
        (!(al_truthy(xaAcrA64LblsHasPfxP(lbls, "xjta_")))) &&
        (!(al_truthy(xaAcrA64LblsHasPfxP(lbls, "xjtd_"))))))) {
      return xaAcrA64CollectRoots(rawVec, al_wrap((i + 1n)), nb, hasIn, cons(i, acc));
    } else {
      return xaAcrA64CollectRoots(rawVec, al_wrap((i + 1n)), nb, hasIn, acc);
    }
  }
}

/** Reject any path from an entry root to an external tail-jump without an intervening rt_acr_poll. */
// local
function xaAcrA64CheckEntryTail(stk: unknown, seen: unknown, succsV: unknown, extV: unknown, fnName: unknown): unknown {
  if ((stk === null)) {
    return true;
  } else {
    const u = head(stk);
    const rest = tail(stk);
    if (al_truthy(xaSbHasP(u, seen))) {
      return xaAcrA64CheckEntryTail(rest, seen, succsV, extV, fnName);
    } else {
      const ext = al_at(extV, u);
      if ((!(ext === null))) {
        throw new Error(xaCat4("acr-cfg-a64: unpolled external tail-jump in ", fnName, " -> ", String(ext)));
      } else {
        return xaAcrA64CheckEntryTail(xaAppendFast(al_at(succsV, u), rest), xaSbPut(u, true, seen), succsV, extV, fnName);
      }
    }
  }
}

/** Explicit-stack 3-color DFS over the poll-free AArch64 CFG: reject any cycle and record postorder. */
// local
function xaAcrA64DfsCycles(stk: unknown, state: unknown, post: unknown, succsV: unknown, fnName: unknown): unknown {
  if ((stk === null)) {
    return cons(state, post);
  } else {
    const top = head(stk);
    const u = head(top);
    const rem = tail(top);
    if ((rem === null)) {
      return xaAcrA64DfsCycles(tail(stk), xaSbPut(u, 2n, state), cons(u, post), succsV, fnName);
    } else {
      const v = head(rem);
      const stk1 = cons(cons(u, tail(rem)), tail(stk));
      const vhit = xaSbGet(v, state);
      if ((vhit === null)) {
        return xaAcrA64DfsCycles(cons(cons(v, al_at(succsV, v)), stk1), xaSbPut(v, 1n, state), post, succsV, fnName);
      } else if ((tail(vhit) === 1n)) {
        throw new Error(xaCat4("acr-cfg-a64: poll-free cycle detected in ", fnName, " at block ", String(v)));
      } else {
        return xaAcrA64DfsCycles(stk1, state, post, succsV, fnName);
      }
    }
  }
}

/** Run cycle detection across all machine blocks 0..nb-1, returning reverse-postorder list. */
// local
function xaAcrA64AllCycles(b: unknown, nb: unknown, state: unknown, post: unknown, succsV: unknown, fnName: unknown): unknown {
  if ((b >= nb)) {
    return reverse(post);
  } else if (al_truthy(xaSbHasP(b, state))) {
    return xaAcrA64AllCycles(al_wrap((b + 1n)), nb, state, post, succsV, fnName);
  } else {
    const r = xaAcrA64DfsCycles([cons(b, al_at(succsV, b))], xaSbPut(b, 1n, state), post, succsV, fnName);
    return xaAcrA64AllCycles(al_wrap((b + 1n)), nb, head(r), tail(r), succsV, fnName);
  }
}

/** Compute max dp[v] across successor block IDs succs (0 when succs is empty). */
// local
function xaAcrA64MaxSuccDp(succs: unknown, dp: unknown, best: unknown): unknown {
  if ((succs === null)) {
    return best;
  } else {
    const v = head(succs);
    const dv = xaSbGetVal(v, dp);
    const d = ((dv === null) ? 0n : dv);
    return xaAcrA64MaxSuccDp(tail(succs), dp, ((d > best) ? d : best));
  }
}

/** Compute exact finite longest poll-free instruction path over reverse-topological DAG order. */
// local
function xaAcrA64LongestPath(rtopo: unknown, icntV: unknown, succsV: unknown, dp: unknown, best: unknown): unknown {
  if ((rtopo === null)) {
    return best;
  } else {
    const u = head(rtopo);
    const du = al_wrap((al_at(icntV, u) + xaAcrA64MaxSuccDp(al_at(succsV, u), dp, 0n)));
    const nbest = ((du > best) ? du : best);
    return xaAcrA64LongestPath(tail(rtopo), icntV, succsV, xaSbPut(u, du, dp), nbest);
  }
}

/**
 * Verify post-RA AArch64 machine CFG of one user function using optional jump-table map jtbl-map:
 * reject any poll-free cycle or unpolled external tail-jump, returning (cons t max-nonpoll-insts).
 */
export function xaAcrVerifyPostRaCfgA64Opts(fnName: unknown, irList: unknown, jtblMap: unknown): unknown {
  if ((irList === null)) {
    throw new Error(("acr-cfg-a64: empty IR for " + fnName));
  } else {
    const sr = xaAcrA64CfgSplit(irList, 0n, 0n, null, null, new Map(), null);
    const rawBlks = head(sr);
    const lblMap = tail(sr);
    const rawVec = xaAirListToVec(rawBlks);
    const nb = al_len(rawVec);
    if ((nb <= 0n)) {
      throw new Error(("acr-cfg-a64: no machine blocks for " + fnName));
    } else {
      const rr = xaAcrA64CfgResolve(rawVec, 0n, nb, lblMap, jtblMap, fnName, null, null, null);
      const icntV = nth(0n, rr);
      const succsV = nth(1n, rr);
      const extV = nth(2n, rr);
      const hasIn = xaAcrA64CollectIndeg(rawVec, succsV, 0n, nb, new Map());
      const roots = xaAcrA64CollectRoots(rawVec, 0n, nb, hasIn, null);
      const _e = xaAcrA64CheckEntryTail(roots, new Map(), succsV, extV, fnName);
      const rtopo = xaAcrA64AllCycles(0n, nb, new Map(), null, succsV, fnName);
      const mx = xaAcrA64LongestPath(rtopo, icntV, succsV, new Map(), 0n);
      if ((mx > 100000n)) {
        throw new Error(xaCat4("acr-cfg-a64: straight-line non-poll bound exceeded in ", fnName, " max=", String(mx)));
      } else {
        return cons(true, mx);
      }
    }
  }
}

/** Verify post-RA AArch64 machine CFG of one user function without an external jump-table map. */
export function xaAcrVerifyPostRaCfgA64(fnName: unknown, irList: unknown): unknown {
  return xaAcrVerifyPostRaCfgA64Opts(fnName, irList, null);
}

/** Returns t when v is an exact integer (not an f64 float, NaN, or non-number). */
// local
function xaAcrA64IntP(v: unknown): unknown {
  return (numberp(v) && al_bool((!f64p(v))));
}

/**
 * Conservative upper bound on the stack bytes one compiled AArch64 function claims below its entry sp:
 * stp-pre to sp, sub-i/sub-i12 from sp. Fails closed on unresolvable SP decrements (sub-ext/sub-r/subs-*)
 * or malformed/non-integer/out-of-range immediates or >1 GiB frame accumulation so no entry can bypass the guard page.
 */
// local
function xaAcrA64CFrameBytes(irList: unknown, acc: unknown): unknown {
  if ((irList === null)) {
    return acc;
  } else {
    const ins = head(irList);
    const op = (pairp(ins) ? head(ins) : null);
    const add = ((al_eq(op, sym("stp-pre")) && al_equal(nth(3n, ins), 31n)) ? (() => {
      const imm = nth(4n, ins);
      if (((!al_truthy(xaAcrA64IntP(imm))) || (imm < -64n) || (imm > 63n))) {
        throw new Error("acr-compile-a64: malformed stp-pre sp immediate");
      } else if ((imm < 0n)) {
        return ((0n - imm) * 8n);
      } else {
        return 0n;
      }
    })() : ((al_eq(op, sym("sub-i")) && al_equal(nth(1n, ins), 31n)) ? (() => {
      const imm = nth(3n, ins);
      if (((!(al_equal(nth(2n, ins), 31n))) ||
        (!al_truthy(xaAcrA64IntP(imm))) ||
        (imm < 0n) ||
        (imm > 4095n))) {
        throw new Error("acr-compile-a64: malformed sub-i sp immediate");
      } else {
        return imm;
      }
    })() : ((al_eq(op, sym("sub-i12")) && al_equal(nth(1n, ins), 31n)) ? (() => {
      const pg = nth(3n, ins);
      if (((!(al_equal(nth(2n, ins), 31n))) ||
        (!al_truthy(xaAcrA64IntP(pg))) ||
        (pg < 0n) ||
        (pg > 4095n))) {
        throw new Error("acr-compile-a64: malformed sub-i12 sp immediate");
      } else {
        return (pg * 4096n);
      }
    })() : (((al_eq(op, sym("sub-ext")) ||
        al_eq(op, sym("add-ext")) ||
        al_eq(op, sym("sub-r")) ||
        al_eq(op, sym("subs-i")) ||
        al_eq(op, sym("subs-i12"))) &&
      al_equal(nth(1n, ins), 31n)) ? (() => { throw new Error(("acr-compile-a64: unresolvable dynamic sp update: " + String(op))); })() : 0n))));
    const next = (acc + add);
    if ((next > 1073741824n)) {
      throw new Error("acr-compile-a64: frame stack claim exceeds 1 GiB limit");
    } else {
      return xaAcrA64CFrameBytes(tail(irList), next);
    }
  }
}

/** Larger of the running maximum frame claim mf and the claim of one compiled AArch64 function IR. */
// local
function xaAcrA64MaxFrame(mf: unknown, irList: unknown): unknown {
  const fb = xaAcrA64CFrameBytes(irList, 16n);
  if ((fb > mf)) {
    return fb;
  } else {
    return mf;
  }
}

/**
 * Rewrite normalized ACR .data so the quad after (label "acr_max_frame") holds mf; fails closed
 * when the label or its quad is missing (the runtime would otherwise size the guard for a 0 frame).
 */
// local
function xaAcrA64PatchMaxFrame(xs: unknown, mf: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    throw new Error("acr-compile-a64: acr_max_frame missing from the ACR runtime .data");
  } else if ((pairp(head(xs)) &&
    al_equal(head(head(xs)), 0n) &&
    al_equal(nth(1n, head(xs)), "acr_max_frame"))) {
    if ((pairp(tail(xs)) && pairp(head(tail(xs))) && al_equal(head(head(tail(xs))), 46n))) {
      return xaAppendFast(reverse(acc), cons(head(xs), cons([46n, mf], tail(tail(xs)))));
    } else {
      throw new Error("acr-compile-a64: acr_max_frame is not followed by a quad");
    }
  } else {
    return xaAcrA64PatchMaxFrame(tail(xs), mf, cons(head(xs), acc));
  }
}

/**
 * Walk newly prepended cmod data entries (from cur down to stop-tail) and map each xjtbl_* label
 * to its list of target label strings for exact post-RA AArch64 jump-table CFG verification.
 */
// local
function xaAcrA64ExtractJtbls(cur: unknown, stopTail: unknown, tgts: unknown, acc: unknown): unknown {
  if (((cur === null) || al_eq(cur, stopTail))) {
    return acc;
  } else {
    const it = head(cur);
    const op = (pairp(it) ? head(it) : -1n);
    if ((op === 47n)) {
      return xaAcrA64ExtractJtbls(tail(cur), stopTail, cons(nth(1n, it), tgts), acc);
    } else if (((op === 0n) && stringp(nth(1n, it)) && al_truthy(xaAcrA64StartsWithP(nth(1n, it), "xjtbl_")))) {
      return xaAcrA64ExtractJtbls(tail(cur), stopTail, null, xaSbPut(nth(1n, it), tgts, acc));
    } else {
      return xaAcrA64ExtractJtbls(tail(cur), stopTail, null, acc);
    }
  }
}

/** Run post-RA AArch64 preemption CFG verification on one compiled user function when preempt-p is truthy. */
// local
function xaAcrA64VerifyUserIr(fname: unknown, irList: unknown, jtblMap: unknown, preemptP: unknown): unknown {
  if ((preemptP === null)) {
    return true;
  } else {
    const vr = xaAcrVerifyPostRaCfgA64Opts(fname, irList, jtblMap);
    if ((pairp(vr) && al_truthy(head(vr)))) {
      return true;
    } else {
      throw new Error(("acr-compile-a64: post-RA AArch64 CFG verification failed in " + fname));
    }
  }
}

/**
 * Compile a list of user AIR-L functions to AArch64 IR via stock xa-be-a64-compile-fn-with-tgt,
 * verify post-RA CFG when preempt-p is truthy, track the max frame size, and stream into one chunk.
 */
// local
function xaAcrA64CompileUserLoop(funcs: unknown, fnLblMap: unknown, dataMap: unknown, cmod: unknown, preemptP: unknown, target: unknown, sst: unknown, mf: unknown): unknown {
  if ((funcs === null)) {
    return [xaBeA64StreamFinishChunk(sst), cmod, mf];
  } else {
    const afn = head(funcs);
    const fname = xaAirFnName(afn);
    const oldData = xaCmodXcmdata(cmod);
    const res = xaBeA64CompileFnWithTgt(afn, fnLblMap, dataMap, cmod, null, null, target);
    if (al_truthy(xaAirErrP(res))) {
      throw new Error(tail(res));
    } else {
      const payload = tail(res);
      const irList = nth(0n, payload);
      const newCmod = nth(1n, payload);
      const jtblMap = (
        al_truthy(preemptP)
          ? xaAcrA64ExtractJtbls(xaCmodXcmdata(newCmod), oldData, null, new Map())
          : null
      );
      xaAcrA64VerifyUserIr(fname, irList, jtblMap, preemptP);
      return xaAcrA64CompileUserLoop(tail(funcs), fnLblMap, dataMap, xaBeA64CmodResetCode(newCmod), preemptP, target, xaBeA64StreamAddFnIr(irList, 0n, sst), xaAcrA64MaxFrame(mf, irList));
    }
  }
}

/** Compile a possibly empty list of user AIR-L functions into (list chunks cmod max-frame-bytes). */
// local
function xaAcrA64CompileUserChunks(funcs: unknown, fnLblMap: unknown, dataMap: unknown, cmod: unknown, preemptP: unknown, target: unknown, mf: unknown): unknown {
  if ((funcs === null)) {
    return [null, cmod, mf];
  } else {
    const r = xaAcrA64CompileUserLoop(funcs, fnLblMap, dataMap, cmod, preemptP, target, xaBeA64StreamNew(0n, null), mf);
    return [[nth(0n, r)], nth(1n, r), nth(2n, r)];
  }
}

/**
 * Compile user Alien forms with the bundled ACR green-actor runtime into a packed Linux AArch64
 * static ELF64 binary. Runs Stage 1 + ACR audit/rewrite/preempt pass, validates the AArch64 ACR
 * manifest + ASM IR, live-lowers optional Alien-S v2 routines for "aarch64", verifies AIR + ASM
 * call signatures + post-RA AArch64 CFG, tree-shakes stock AArch64 RT, and links packed ELF64.
 */
/** @caps (!jit !io !try) */
export function xaAcrCompileUserFormsA64(forms: unknown, o2P: unknown, preemptP: unknown): unknown {
  const s1 = xaAirM4bStage1User(forms, "all", true, true, o2P);
  const topFn = nth(0n, s1);
  const fnLblMap0 = nth(1n, s1);
  const cmod0b = nth(2n, s1);
  const dataMap = nth(3n, s1);
  const lmod0 = nth(4n, s1);
  const usesJitP = nth(5n, s1);
  const bcloRefs0 = nth(6n, s1);
  if (al_truthy(usesJitP)) {
    throw new Error("acr-compile-a64: JIT-host compilation is not supported by the ACR runtime");
  } else {
    const passRes = xaAcrAuditAndRewriteMod(lmod0, cmod0b, bcloRefs0, preemptP);
    const lmod1 = nth(0n, passRes);
    const bcloRefs1 = nth(1n, passRes);
    const fnLblMap = xaAcrParBcloFnLbls(xaAcrReactorBcloFnLbls(xaAcrDioBcloFnLbls(xaAcrRtBcloFnLbls(fnLblMap0))));
    const a64AsmIr = xaAcrA64FullAsmIr();
    const man = xaAcrA64Manifest(a64AsmIr);
    const vr = xaAcrValidateManifest(man);
    if ((!al_truthy(xaAcrOkP(vr)))) {
      throw new Error(tail(vr));
    } else if ((!(xaAcrManBridgeMap(man) === null))) {
      throw new Error("acr-compile-a64: unexpected bridge-map in bundled AArch64 ACR runtime manifest");
    } else {
      const vv = tail(vr);
      const optData = nth(0n, vv);
      const optRforms = nth(1n, vv);
      const optSigs = nth(2n, vv);
      const optLbls = nth(3n, vv);
      const dataNorm = nth(5n, vv);
      const stockRaw = xaAirRtFullRawAndLblMap();
      const mergedSigs = xaAcrMergeMap(optSigs, nth(2n, stockRaw));
      const mergedLbls = xaAcrMergeMap(optLbls, nth(3n, stockRaw));
      const optFns0 = xaAirRtLowerRoutines(optRforms, "aarch64", mergedSigs);
      const optFns = xaAirLFixEffectsOpts(optFns0, true);
      const _asmOk = xaAcrA64CheckAsmCalls(optFns, xaAcrManAsmRoots(man));
      const optLmod = xaAirMkMod(xaAcrManName(man), optData, optFns, ["privileged"]);
      const ver = xaAirVerifyModOpts(optLmod, true);
      if ((nth(0n, ver) === null)) {
        throw new Error(("acr-compile-a64: optional AIR verification failed: " + xaBeA64JoinErrs(nth(1n, ver))));
      } else {
        const userLfuncs = xaAirModFuncs(lmod1);
        const cmod0p = xaAirPreinternDataLoop(xaAirModData(lmod1), cmod0b);
        const fSp = xaAirSplitTopFn(userLfuncs, topFn, xaCmodXcmfuns(cmod0p), null, null);
        const raTgt = xaAirRaTargetA64();
        const uPr = xaAcrA64CompileUserChunks(head(fSp), fnLblMap, dataMap, cmod0p, preemptP, raTgt, 0n);
        const uChunks = nth(0n, uPr);
        const cmod0c1 = nth(1n, uPr);
        const tPr = xaAcrA64CompileUserChunks(tail(fSp), fnLblMap, dataMap, cmod0c1, preemptP, raTgt, nth(2n, uPr));
        const topChunks = nth(0n, tPr);
        const cmod0c = nth(1n, tPr);
        const mf = nth(2n, tPr);
        const bcloTbl = xaAirRtBcloTable();
        const bcloRefs2 = xaBeA64MergeBclos(bcloRefs1, xaAirRtCollectBcloRefs(optLmod, cmod0c));
        const bcloFlbls = xaBeA64CollectBcloFlbls(bcloRefs2, bcloTbl, null);
        const uRefs0 = xaAirRtShakeScanModFns(userLfuncs, null);
        const uRefs1 = xaAirRtShakeScanModFns(optFns, uRefs0);
        const asmRefs = xaAcrRtStockAsmRefs();
        const uRefs = ((asmRefs === null) ? uRefs1 : xaAppendFast(asmRefs, uRefs1));
        const extraRoots = xaAppendFast(uRefs, xaBeA64ExtraRoots(cmod0c, bcloFlbls, null));
        const rtPr = xaAirRtShakenModAndLblMapOpts("aarch64", null, extraRoots, null);
        const rtMod = head(rtPr);
        const rtFnLblMap = tail(rtPr);
        const bcloRefs3 = xaBeA64MergeBclos(bcloRefs2, xaAirRtCollectBcloRefs(rtMod, cmod0c));
        const rtModData = xaAirModData(rtMod);
        const rtDm = xaBeA64BuildDataMapLoop(rtModData, new Map());
        const cmod0r = xaAirPreinternDataLoop(rtModData, cmod0c);
        const rtRes = xaBeA64CompileModPackedPar(xaAirModFuncs(rtMod), rtFnLblMap, rtDm, cmod0r, null, null);
        const rtPl = (al_truthy(xaAirErrP(rtRes)) ? (() => { throw new Error(tail(rtRes)); })() : tail(rtRes));
        const rtChunks = nth(0n, rtPl);
        const cmod1 = xaBeA64CmodResetCode(nth(1n, rtPl));
        const optDm = xaBeA64BuildDataMapLoop(optData, new Map());
        const cmod1p = xaAirPreinternDataLoop(optData, cmod1);
        const optRes = xaBeA64CompileModPackedPar(optFns, mergedLbls, optDm, cmod1p, null, null);
        const optPl = (al_truthy(xaAirErrP(optRes)) ? (() => { throw new Error(tail(optRes)); })() : tail(optRes));
        const optChunks = nth(0n, optPl);
        const cmod2 = xaBeA64CmodResetCode(nth(1n, optPl));
        const asmChunk = xaBeA64StreamFinishChunk(xaBeA64StreamAddFnIr(a64AsmIr, 0n, xaBeA64StreamNew(0n, null)));
        const ipr = xaBeA64InitProgramIr(cmod2, topFn, fnLblMap);
        const modf = head(ipr);
        const initIr = tail(ipr);
        const bcloRefsF = xaBeA64MergeBclos(bcloRefs3, xaAirRtCollectBcloRefs(null, modf));
        const jitStubs = xaBeA64UnusedJitCliStubs(rtMod);
        const pfxIr = xaAppendFast(xaBeA64TrampolineIr(), jitStubs);
        const pfxChunk = xaBeA64StreamFinishChunk(xaBeA64StreamAddFnIr(pfxIr, 0n, xaBeA64StreamNew(0n, null)));
        const initChunk = xaBeA64StreamFinishChunk(xaBeA64StreamAddFnIr(initIr, 0n, xaBeA64StreamNew(0n, null)));
        const codeChunks = cons(
          pfxChunk,
          xaAppendFast(
            rtChunks,
            xaAppendFast(optChunks, cons(asmChunk, xaAppendFast(uChunks, cons(initChunk, topChunks))))
          )
        );
        const rtData = xaBeA64RtDataForOpts(bcloRefsF, null);
        const acrData = cons([sym("align8")], xaBeA64X86dataToA64Loop(xaAcrA64PatchMaxFrame(dataNorm, mf, null), null));
        const udata = xaBeA64X86dataToA64Loop(xaBuildUserData(modf), null);
        const dataForms = xaAppendFast(rtData, xaAppendFast(acrData, udata));
        return xaBeA64ParMergePackedOpts(codeChunks, dataForms, 0n, null);
      }
    }
  }
}

/** Compile user Alien forms with the preemptive AArch64 ACR runtime at -O1 into a packed ELF64. */
/** @caps (!jit !io !try) */
export function xaAcrCompileA64ElfPacked(forms: unknown): unknown {
  return xaAcrCompileUserFormsA64(forms, null, true);
}

/** Compile user Alien forms with the preemptive AArch64 ACR runtime at -O2 into a packed ELF64. */
/** @caps (!jit !io !try) */
export function xaAcrCompileA64ElfO2Packed(forms: unknown): unknown {
  return xaAcrCompileUserFormsA64(forms, true, true);
}

/** Compile user Alien forms with the cooperative (no-preempt ablation) AArch64 ACR runtime at -O1. */
/** @caps (!jit !io !try) */
export function xaAcrCompileA64ElfCoopPacked(forms: unknown): unknown {
  return xaAcrCompileUserFormsA64(forms, null, null);
}

/** Assert that xa-acr-verify-post-ra-cfg-a64 rejects a mutant AArch64 IR list fail-closed. */
// local
/** @caps !try */
function xaAcrA64StExpectCfgErr(label: unknown, fnName: unknown, ir: unknown): unknown {
  const r = xaTry(
    (() => {
      return xaAcrVerifyPostRaCfgA64(fnName, ir);
    })
  );
  if (al_eq(al_at(r, 0n), sym("ok"))) {
    throw new Error(("acr-a64-selftest: expected CFG reject for " + label + ", but passed"));
  } else {
    return true;
  }
}

/**
 * Verify AArch64 ACR manifest, ASM IR legality, "aarch64" Alien-S live-lowering + AIR verification,
 * and positive/negative post-RA AArch64 preemption CFG checks.
 */
/** @caps (!jit !io !try) */
export function xaAcrSelftestA64(): unknown {
  const a64AsmIr = xaAcrA64FullAsmIr();
  const man = xaAcrA64Manifest(a64AsmIr);
  const vr = xaAcrValidateManifest(man);
  if ((!al_truthy(xaAcrOkP(vr)))) {
    throw new Error(("acr-a64-selftest: manifest validation failed: " + tail(vr)));
  } else {
    const vv = tail(vr);
    const optData = nth(0n, vv);
    const optRforms = nth(1n, vv);
    const optSigs = nth(2n, vv);
    const stockRaw = xaAirRtFullRawAndLblMap();
    const mergedSigs = xaAcrMergeMap(optSigs, nth(2n, stockRaw));
    const optFns0 = xaAirRtLowerRoutines(optRforms, "aarch64", mergedSigs);
    const optFns = xaAirLFixEffectsOpts(optFns0, true);
    const _asmOk = xaAcrA64CheckAsmCalls(optFns, xaAcrManAsmRoots(man));
    const optLmod = xaAirMkMod(xaAcrManName(man), optData, optFns, ["privileged"]);
    const ver = xaAirVerifyModOpts(optLmod, true);
    if ((nth(0n, ver) === null)) {
      throw new Error(("acr-a64-selftest: AIR verify failed: " + xaBeA64JoinErrs(nth(1n, ver))));
    } else {
      const posIr = [
        [sym("lbl"), "f_pos"],
        [sym("bl"), "rt_acr_poll"],
        [sym("lbl"), ".Lloop"],
        [sym("bl"), "rt_acr_poll"],
        [sym("subs-i"), 0n, 0n, 1n],
        [sym("bcond"), "gt", ".Lloop"],
        [sym("ret")]
      ];
      const pOk = xaAcrVerifyPostRaCfgA64("f_pos", posIr);
      const _m1 = xaAcrA64StExpectCfgErr("poll-free-loop", "f_bad_loop", [
        [sym("lbl"), "f_bad_loop"],
        [sym("bl"), "rt_acr_poll"],
        [sym("lbl"), ".Lloop"],
        [sym("subs-i"), 0n, 0n, 1n],
        [sym("bcond"), "gt", ".Lloop"],
        [sym("ret")]
      ]);
      const _m2 = xaAcrA64StExpectCfgErr("unpolled-tail", "f_bad_tail", [[sym("lbl"), "f_bad_tail"], [sym("b"), "other_fn"]]);
      if ((!(pairp(pOk) && al_truthy(head(pOk))))) {
        throw new Error("acr-a64-selftest: positive CFG check failed");
      } else {
        const fgIr = [
          [sym("lbl"), "xfn_fg"],
          [sym("ldr-x"), 16n, 28n, 504n],
          [sym("cmp-sp"), 31n, 16n],
          [sym("bcond"), "ls", "rt_sb_stack_err"],
          [sym("stp-pre"), 29n, 30n, 31n, -2n],
          [sym("mov-rr"), 29n, 31n],
          [sym("sub-i"), 31n, 31n, 4095n],
          [sym("sub-i12"), 31n, 31n, 2n],
          [sym("bl"), "rt_acr_poll"],
          [sym("ret")]
        ];
        const fb = xaAcrA64CFrameBytes(fgIr, 16n);
        const expectedFb = (16n + (16n + (4095n + 8192n)));
        const mf = xaAcrA64MaxFrame(xaAcrA64MaxFrame(0n, fgIr), [[sym("ret")]]);
        const dn = xaNormInsts(xaAcrRtDataIr());
        const pd = xaAcrA64PatchMaxFrame(dn, 54321n, null);
        const miss = xaTry(
          (() => {
            return xaAcrA64PatchMaxFrame([[0n, "acr_other"], [46n, 0n]], 1n, null);
          })
        );
        const missNil = xaTry(
          (() => {
            return xaAcrA64PatchMaxFrame(null, 1n, null);
          })
        );
        const badQ = xaTry(
          (() => {
            return xaAcrA64PatchMaxFrame([[0n, "acr_max_frame"], [0n, "other"]], 1n, null);
          })
        );
        const badExt = xaTry(
          (() => {
            return xaAcrA64CFrameBytes([[sym("sub-ext"), 31n, 31n, 16n]], 16n);
          })
        );
        const badAext = xaTry(
          (() => {
            return xaAcrA64CFrameBytes([[sym("add-ext"), 31n, 31n, 16n]], 16n);
          })
        );
        const badSubr = xaTry(
          (() => {
            return xaAcrA64CFrameBytes([[sym("sub-r"), 31n, 31n, 16n]], 16n);
          })
        );
        const badSubsi = xaTry(
          (() => {
            return xaAcrA64CFrameBytes([[sym("subs-i"), 31n, 31n, 16n]], 16n);
          })
        );
        const badSubsi12 = xaTry(
          (() => {
            return xaAcrA64CFrameBytes([[sym("subs-i12"), 31n, 31n, 1n]], 16n);
          })
        );
        const badFlt = xaTry(
          (() => {
            return xaAcrA64CFrameBytes([[sym("sub-i"), 31n, 31n, 0.5]], 16n);
          })
        );
        const badNeg = xaTry(
          (() => {
            return xaAcrA64CFrameBytes([[sym("sub-i"), 31n, 31n, -16n]], 16n);
          })
        );
        const badOvf = xaTry(
          (() => {
            return xaAcrA64CFrameBytes([[sym("sub-i12"), 31n, 31n, 1n]], 1073741824n);
          })
        );
        if ((!(al_equal(fb, expectedFb)))) {
          throw new Error(("acr-a64-selftest: frame bytes " + (String(fb) + (" != " + String(expectedFb)))));
        } else if ((!(al_equal(mf, expectedFb)))) {
          throw new Error(("acr-a64-selftest: max frame " + (String(mf) + (" != " + String(expectedFb)))));
        } else if ((!(al_truthy(xaAcrCQuadAfterP(pd, "acr_max_frame", 54321n))))) {
          throw new Error("acr-a64-selftest: acr_max_frame was not patched");
        } else if ((vecp(miss) && al_eq(al_at(miss, 0n), sym("ok")))) {
          throw new Error("acr-a64-selftest: missing acr_max_frame label accepted");
        } else if ((vecp(missNil) && al_eq(al_at(missNil, 0n), sym("ok")))) {
          throw new Error("acr-a64-selftest: nil .data accepted");
        } else if ((vecp(badQ) && al_eq(al_at(badQ, 0n), sym("ok")))) {
          throw new Error("acr-a64-selftest: non-quad successor accepted");
        } else if ((vecp(badExt) && al_eq(al_at(badExt, 0n), sym("ok")))) {
          throw new Error("acr-a64-selftest: dynamic sub-ext sp update accepted");
        } else if ((vecp(badAext) && al_eq(al_at(badAext, 0n), sym("ok")))) {
          throw new Error("acr-a64-selftest: dynamic add-ext sp update accepted");
        } else if ((vecp(badSubr) && al_eq(al_at(badSubr, 0n), sym("ok")))) {
          throw new Error("acr-a64-selftest: dynamic sub-r sp update accepted");
        } else if ((vecp(badSubsi) && al_eq(al_at(badSubsi, 0n), sym("ok")))) {
          throw new Error("acr-a64-selftest: dynamic subs-i sp update accepted");
        } else if ((vecp(badSubsi12) && al_eq(al_at(badSubsi12, 0n), sym("ok")))) {
          throw new Error("acr-a64-selftest: dynamic subs-i12 sp update accepted");
        } else if ((vecp(badFlt) && al_eq(al_at(badFlt, 0n), sym("ok")))) {
          throw new Error("acr-a64-selftest: fractional f64 immediate accepted");
        } else if ((vecp(badNeg) && al_eq(al_at(badNeg, 0n), sym("ok")))) {
          throw new Error("acr-a64-selftest: negative sub-i immediate accepted");
        } else if ((vecp(badOvf) && al_eq(al_at(badOvf, 0n), sym("ok")))) {
          throw new Error("acr-a64-selftest: >1GiB frame overflow accepted");
        } else {
          return ("acr-a64-selftest ok (" + String(xaListLen(optFns)) + " aarch64 routines, " + String(xaListLen(xaAcrManAsmRoots(man))) + " asm roots, CFG + frame-guard verified)");
        }
      }
    }
  }
}

