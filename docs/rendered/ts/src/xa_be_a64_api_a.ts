// [Alien pure view (ts) | 86 fns, 0 structs | 0 effectful]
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

/** Emit prologue, entry parameter setup, and lowered hot+cold blocks into one AArch64 IR list. */
export function xaBeA64BlkHasFpGetP(insts: unknown, i: unknown, n: unknown): unknown {
  if ((i >= n)) {
    return null;
  } else if (al_truthy((() => {
    const op = xaAirInstOp(xaAirVInstAt(insts, i));
    return (al_eq(op, sym("l.fp.get")) || al_equal(op, "l.fp.get"));
  })())) {
    return true;
  } else {
    return xaBeA64BlkHasFpGetP(insts, al_wrap((i + 1n)), n);
  }
}

/** Scan all blocks of a function to report `(has-switch-p . has-fp-get-p)`. */
export function xaBeA64FnHasJtblOrFpP(blks: unknown, i: unknown, n: unknown, hasSw: unknown, hasFp: unknown): unknown {
  if ((i >= n)) {
    return cons(hasSw, hasFp);
  } else {
    const blk = xaAirVBlkAt(blks, i);
    const tm = xaAirBlkTerm(blk);
    const sw1 = (
      al_truthy(hasSw)
        ? hasSw
        : (al_bool((!(tm === null))) && al_equal(xaBeA64OpStr(xaAirTermOp(tm)), "switch"))
    );
    const insts = xaAirBlkInsts(blk);
    const fp1 = (al_truthy(hasFp) ? hasFp : xaBeA64BlkHasFpGetP(insts, 0n, xaAirVNinsts(insts)));
    return xaBeA64FnHasJtblOrFpP(blks, al_wrap((i + 1n)), n, sw1, fp1);
  }
}

/** Check whether an AArch64 IR instruction accesses frame-pointer (`x29`) offsets below `limit` (or computes dynamic `x29` offsets). */
export function xaBeA64InsFpBelowP(ins: unknown, limit: unknown): unknown {
  if ((!pairp(ins))) {
    return null;
  } else {
    const op = head(ins);
    if ((al_eq(op, sym("ldur-x")) ||
      al_eq(op, sym("stur-x")) ||
      al_eq(op, sym("ldur-w")) ||
      al_eq(op, sym("stur-w")) ||
      al_eq(op, sym("ldursw-x")) ||
      al_eq(op, sym("ldur-h")) ||
      al_eq(op, sym("stur-h")) ||
      al_eq(op, sym("ldursh-x")) ||
      al_eq(op, sym("ldur-b")) ||
      al_eq(op, sym("stur-b")) ||
      al_eq(op, sym("ldursb-x")) ||
      al_eq(op, sym("ldur-d")) ||
      al_eq(op, sym("stur-d")) ||
      al_eq(op, sym("ldur-s")) ||
      al_eq(op, sym("stur-s")) ||
      al_eq(op, sym("ldur-q")) ||
      al_eq(op, sym("stur-q")))) {
      return (
        al_equal(nth(2n, ins), 29n)
          ? (al_truthy(xaBeA64ChkFxP(nth(3n, ins))) ? al_bool((nth(3n, ins) < limit)) : null)
          : null
      );
    } else if ((al_eq(op, sym("stp-off")) ||
      al_eq(op, sym("ldp-off")) ||
      al_eq(op, sym("stp-d-off")) ||
      al_eq(op, sym("ldp-d-off")))) {
      return (
        al_equal(nth(3n, ins), 29n)
          ? (
            al_truthy(xaBeA64ChkFxP(nth(4n, ins)))
              ? al_bool((al_wrap((nth(4n, ins) * 8n)) < limit))
              : null
          )
          : null
      );
    } else if ((al_eq(op, sym("stp-q-off")) || al_eq(op, sym("ldp-q-off")))) {
      return (
        al_equal(nth(3n, ins), 29n)
          ? (
            al_truthy(xaBeA64ChkFxP(nth(4n, ins)))
              ? al_bool((al_wrap((nth(4n, ins) * 16n)) < limit))
              : null
          )
          : null
      );
    } else if (al_eq(op, sym("sub-i"))) {
      return (
        al_equal(nth(2n, ins), 29n)
          ? (
            al_truthy(xaBeA64ChkFxP(nth(3n, ins)))
              ? al_bool((al_wrap((0n - nth(3n, ins))) < limit))
              : null
          )
          : null
      );
    } else if (al_eq(op, sym("sub-i12"))) {
      return al_equal(nth(2n, ins), 29n);
    } else if ((al_eq(op, sym("sub-r")) ||
      al_eq(op, sym("add-r")) ||
      al_eq(op, sym("add-r-lsl")) ||
      al_eq(op, sym("add-r-lsr")) ||
      al_eq(op, sym("add-r-asr")) ||
      al_eq(op, sym("sub-r-lsl")) ||
      al_eq(op, sym("sub-r-lsr")) ||
      al_eq(op, sym("sub-r-asr")) ||
      al_eq(op, sym("ldr-rx")) ||
      al_eq(op, sym("ldr-rw")) ||
      al_eq(op, sym("ldrsw-rx")) ||
      al_eq(op, sym("ldr-rh")) ||
      al_eq(op, sym("ldrsh-rx")) ||
      al_eq(op, sym("ldr-rb")) ||
      al_eq(op, sym("ldrsb-rx")) ||
      al_eq(op, sym("str-rx")) ||
      al_eq(op, sym("str-rw")) ||
      al_eq(op, sym("str-rh")) ||
      al_eq(op, sym("str-rb")) ||
      al_eq(op, sym("ldr-rd")) ||
      al_eq(op, sym("ldr-rs")) ||
      al_eq(op, sym("ldr-rq")) ||
      al_eq(op, sym("str-rd")) ||
      al_eq(op, sym("str-rs")) ||
      al_eq(op, sym("str-rq")))) {
      return (al_equal(nth(2n, ins), 29n) || al_equal(nth(3n, ins), 29n));
    } else {
      return null;
    }
  }
}

/** Return true if any instruction in an AArch64 IR list accesses frame-pointer (`x29`) offsets below `limit`. */
export function xaBeA64IrUsesFpBelowP(ir: unknown, limit: unknown): unknown {
  if ((ir === null)) {
    return null;
  } else if (al_truthy(xaBeA64InsFpBelowP(head(ir), limit))) {
    return true;
  } else {
    return xaBeA64IrUsesFpBelowP(tail(ir), limit);
  }
}

/** Rewrite (or drop when 0) the prologue `sub sp, sp, old-tot` instruction before the first body block label. */
export function xaBeA64PatchPrologueSubSp(xs: unknown, oldTot: unknown, newTot: unknown, seenFp: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return reverse(acc);
  } else {
    const ins = head(xs);
    const op = head(ins);
    if ((al_truthy(seenFp) &&
      al_eq(op, sym("sub-i")) &&
      al_equal(nth(1n, ins), 31n) &&
      al_equal(nth(2n, ins), 31n) &&
      al_equal(nth(3n, ins), oldTot))) {
      if ((newTot > 0n)) {
        return xaRevPrepend(acc, cons([sym("sub-i"), 31n, 31n, newTot], tail(xs)));
      } else {
        return xaRevPrepend(acc, tail(xs));
      }
    } else if ((al_truthy(seenFp) && al_eq(op, sym("lbl")))) {
      return xaRevPrepend(acc, xs);
    } else {
      return xaBeA64PatchPrologueSubSp(tail(xs), oldTot, newTot, (
        al_truthy(seenFp)
          ? seenFp
          : (al_eq(op, sym("mov-rr")) && (al_equal(nth(1n, ins), 29n) && al_equal(nth(2n, ins), 31n)))
      ), cons(ins, acc));
    }
  }
}

/** Shrink a framed function's prologue `sub sp` when scratch slots below `pos-after-prof` were never referenced. */
export function xaBeA64TrimFrame(irList: unknown, fr: unknown): unknown {
  const posProf = xaBeA64FrPosAfterProf(fr);
  const oldTot = xaBeA64FrTotBelow(fr);
  if ((al_truthy(xaBeA64FrFramelessP(fr)) ||
    (xaBeA64FrAllocaBase(fr) < 0n) ||
    (xaBeA64FrTier2OutBytes(fr) > 0n) ||
    (posProf === null) ||
    (oldTot > 4095n))) {
    return irList;
  } else {
    const newTot = xaBeA64AlignUp(posProf, 16n);
    if (((newTot >= 16n) &&
      (newTot < oldTot) &&
      (!(al_truthy(xaBeA64IrUsesFpBelowP(irList, al_wrap((0n - posProf)))))))) {
      return xaBeA64PatchPrologueSubSp(irList, oldTot, newTot, null, null);
    } else {
      return irList;
    }
  }
}

/** Merge a callee's 8-bit GPR argument mask into `call-use-m` via bitwise OR. */
export function xaBeA64CallUsePut(cm: unknown, lbl: unknown, mask: unknown): unknown {
  const old = (cm.get(lbl) ?? null);
  return mapPut(cm, lbl, ((old === null) ? mask : (old | mask)));
}

/** Fast GPR argument counter avoiding `norm-rep`/`rep-kind` on common `"val"`/`"i64"`/`"ptr"` operands. */
export function xaBeA64CountGprArgsFast(args: unknown, g: unknown, valtbl: unknown): unknown {
  if (((args === null) || (g >= 8n))) {
    return g;
  } else {
    const oty = xaAirVOpType(head(args), valtbl);
    if (((oty === null) ||
      al_equal(oty, "val") ||
      al_equal(oty, "i64") ||
      al_equal(oty, "ptr") ||
      (!al_truthy(xaBeA64RepFpSimdP(xaAirRaNormRep(oty)))))) {
      return xaBeA64CountGprArgsFast(tail(args), al_wrap((g + 1n)), valtbl);
    } else {
      return xaBeA64CountGprArgsFast(tail(args), g, valtbl);
    }
  }
}

/** Compute the 8-bit GPR argument register mask `((1 << min(g, 8)) - 1)` for a call's argument operands. */
export function xaBeA64ArgsGprMask(args: unknown, valtbl: unknown): unknown {
  return al_wrap((al_wrap((1n << (xaBeA64CountGprArgsFast(args, 0n, valtbl) & 63n))) - 1n));
}

/** Single-pass per-block scanner collecting vreg use counts, frame staging/call/fp flags, and exact callee GPR masks. */
export function xaBeA64ScanBlkAll(insts: unknown, i: unknown, n: unknown, valtbl: unknown, fnLblMap: unknown, mx: unknown, hc: unknown, hfp: unknown, umap: unknown, cmap: unknown): unknown {
  if ((i >= n)) {
    return [mx, hc, hfp, umap, cmap];
  } else {
    const ins = xaAirVInstAt(insts, i);
    const args = xaAirInstArgs(ins);
    const umap1 = xaBeA64CountOpsWl(args, umap);
    const op = xaBeA64OpStr(xaAirInstOp(ins));
    const c0 = ((al_len(op) > 0n) ? al_at(op, 0n) : 0n);
    if ((c0 === 108n)) {
      const c2 = ((al_len(op) > 2n) ? al_at(op, 2n) : 0n);
      if (((c2 === 97n) && al_equal(op, "l.alloc"))) {
        return xaBeA64ScanBlkAll(insts, al_wrap((i + 1n)), n, valtbl, fnLblMap, mx, true, hfp, umap1, xaBeA64CallUsePut(cmap, "rt_alloc", 1n));
      } else if (((c2 === 97n) && al_equal(op, "l.alloc.fill"))) {
        const cm1 = xaBeA64CallUsePut(xaBeA64CallUsePut(cmap, "rt_alloc", 1n), "rt_rem_slot", 3n);
        return xaBeA64ScanBlkAll(insts, al_wrap((i + 1n)), n, valtbl, fnLblMap, xaBeA64Max2(mx, 1n), true, hfp, umap1, cm1);
      } else if (((c2 === 115n) && al_equal(op, "l.store.wb"))) {
        return xaBeA64ScanBlkAll(insts, al_wrap((i + 1n)), n, valtbl, fnLblMap, mx, true, hfp, umap1, xaBeA64CallUsePut(cmap, "rt_rem_slot", 3n));
      } else if (((c2 === 109n) && al_equal(op, "l.memset"))) {
        return xaBeA64ScanBlkAll(insts, al_wrap((i + 1n)), n, valtbl, fnLblMap, mx, true, hfp, umap1, cmap);
      } else if (((c2 === 102n) && al_equal(op, "l.fp.get"))) {
        return xaBeA64ScanBlkAll(insts, al_wrap((i + 1n)), n, valtbl, fnLblMap, mx, hc, true, umap1, cmap);
      } else {
        return xaBeA64ScanBlkAll(insts, al_wrap((i + 1n)), n, valtbl, fnLblMap, mx, hc, hfp, umap1, cmap);
      }
    } else if ((c0 === 99n)) {
      if ((al_equal(op, "call") || al_equal(op, "call.u"))) {
        const flbl = xaBeA64FnLbl(xaAirVCalleeName(args), fnLblMap);
        const cm1 = xaBeA64CallUsePut(cmap, flbl, xaBeA64ArgsGprMask(tail(args), valtbl));
        return xaBeA64ScanBlkAll(insts, al_wrap((i + 1n)), n, valtbl, fnLblMap, mx, true, hfp, umap1, cm1);
      } else if ((al_equal(op, "call.ext") || al_equal(op, "call.ext.raw"))) {
        return xaBeA64ScanBlkAll(insts, al_wrap((i + 1n)), n, valtbl, fnLblMap, mx, true, hfp, umap1, cmap);
      } else if (al_equal(op, "call.rt")) {
        const rtName = xaAirVCalleeName(args);
        const varP = (stringp(rtName) ? xaBeA64RtVariadicP(rtName) : null);
        const need = (al_truthy(varP) ? xaBeA64Max2(0n, al_wrap((xaListLen(args) - 1n))) : 0n);
        const cm1 = (
          stringp(rtName)
            ? xaBeA64CallUsePut(cmap, rtName, (al_truthy(varP) ? 3n : xaBeA64ArgsGprMask(tail(args), valtbl)))
            : cmap
        );
        return xaBeA64ScanBlkAll(insts, al_wrap((i + 1n)), n, valtbl, fnLblMap, xaBeA64Max2(mx, need), true, hfp, umap1, cm1);
      } else if (al_equal(op, "call.clo")) {
        const need = xaBeA64Max2(0n, al_wrap((xaListLen(args) - 1n)));
        const cm1 = xaBeA64CallUsePut(cmap, "rt_call_clo", 7n);
        return xaBeA64ScanBlkAll(insts, al_wrap((i + 1n)), n, valtbl, fnLblMap, xaBeA64Max2(mx, need), true, hfp, umap1, cm1);
      } else {
        return xaBeA64ScanBlkAll(insts, al_wrap((i + 1n)), n, valtbl, fnLblMap, mx, hc, hfp, umap1, cmap);
      }
    } else if ((c0 === 104n)) {
      if (al_equal(op, "h.mv.call")) {
        const need = xaBeA64Max2(0n, al_wrap((xaListLen(args) - 1n)));
        const cm1 = xaBeA64CallUsePut(cmap, "rt_call_clo", 7n);
        return xaBeA64ScanBlkAll(insts, al_wrap((i + 1n)), n, valtbl, fnLblMap, xaBeA64Max2(mx, need), true, hfp, umap1, cm1);
      } else if (al_equal(op, "h.arena.enter")) {
        return xaBeA64ScanBlkAll(insts, al_wrap((i + 1n)), n, valtbl, fnLblMap, mx, true, hfp, umap1, xaBeA64CallUsePut(cmap, "rt_arena_enter", 0n));
      } else if (al_equal(op, "h.arena.exit")) {
        const mvP = al_bool((xaListLen(xaAirInstDsts(ins)) > 1n));
        const need = (al_truthy(mvP) ? xaListLen(args) : 0n);
        const cm1 = xaBeA64CallUsePut(cmap, (al_truthy(mvP) ? "rt_arena_exit_mv" : "rt_arena_exit"), (al_truthy(mvP) ? 0n : 1n));
        return xaBeA64ScanBlkAll(insts, al_wrap((i + 1n)), n, valtbl, fnLblMap, xaBeA64Max2(mx, need), true, hfp, umap1, cm1);
      } else if (al_equal(op, "h.clo.new")) {
        const na = xaListLen(args);
        if ((na > 1n)) {
          const cm1 = xaBeA64CallUsePut(xaBeA64CallUsePut(cmap, "rt_alloc_clo", 15n), "rt_rem_slot", 3n);
          return xaBeA64ScanBlkAll(insts, al_wrap((i + 1n)), n, valtbl, fnLblMap, xaBeA64Max2(mx, na), true, hfp, umap1, cm1);
        } else {
          return xaBeA64ScanBlkAll(insts, al_wrap((i + 1n)), n, valtbl, fnLblMap, mx, hc, hfp, umap1, cmap);
        }
      } else if (al_equal(op, "h.catch.enter")) {
        return xaBeA64ScanBlkAll(insts, al_wrap((i + 1n)), n, valtbl, fnLblMap, mx, true, hfp, umap1, cmap);
      } else {
        return xaBeA64ScanBlkAll(insts, al_wrap((i + 1n)), n, valtbl, fnLblMap, mx, hc, hfp, umap1, cmap);
      }
    } else {
      return xaBeA64ScanBlkAll(insts, al_wrap((i + 1n)), n, valtbl, fnLblMap, mx, hc, hfp, umap1, cmap);
    }
  }
}

/** Single-pass function scanner returning `(list (list max-stage has-call has-sw has-fp) use-cnt-m call-use-m)`. */
export function xaBeA64ScanFnAll(blks: unknown, i: unknown, n: unknown, valtbl: unknown, fnLblMap: unknown, mx: unknown, hc: unknown, hsw: unknown, hfp: unknown, umap: unknown, cmap: unknown): unknown {
  if ((i >= n)) {
    return [[mx, hc, hsw, hfp], umap, cmap];
  } else {
    const blk = xaAirVBlkAt(blks, i);
    const insts = xaAirBlkInsts(blk);
    const r1 = xaBeA64ScanBlkAll(insts, 0n, xaAirVNinsts(insts), valtbl, fnLblMap, mx, hc, hfp, umap, cmap);
    const mx1 = nth(0n, r1);
    const hc1 = nth(1n, r1);
    const hfp1 = nth(2n, r1);
    const um1 = nth(3n, r1);
    const cm1 = nth(4n, r1);
    const term = xaAirBlkTerm(blk);
    if ((term === null)) {
      return xaBeA64ScanFnAll(blks, al_wrap((i + 1n)), n, valtbl, fnLblMap, mx1, hc1, hsw, hfp1, um1, cm1);
    } else {
      const targs = xaAirTermArgs(term);
      const um2 = xaBeA64CountOpsWl(targs, um1);
      const tmOp = xaBeA64OpStr(xaAirTermOp(term));
      const tc0 = ((al_len(tmOp) > 0n) ? al_at(tmOp, 0n) : 0n);
      if ((tc0 === 116n)) {
        if ((al_equal(tmOp, "tailcall") || al_equal(tmOp, "tailcall.u"))) {
          const flbl = xaBeA64FnLbl(xaAirVCalleeName(targs), fnLblMap);
          const cm2 = xaBeA64CallUsePut(cm1, flbl, xaBeA64ArgsGprMask(tail(targs), valtbl));
          return xaBeA64ScanFnAll(blks, al_wrap((i + 1n)), n, valtbl, fnLblMap, mx1, hc1, hsw, hfp1, um2, cm2);
        } else if (al_equal(tmOp, "tailcall.clo")) {
          const tneed = xaBeA64Max2(0n, al_wrap((xaListLen(targs) - 1n)));
          const cm2 = xaBeA64CallUsePut(cm1, "rt_call_clo", 7n);
          return xaBeA64ScanFnAll(blks, al_wrap((i + 1n)), n, valtbl, fnLblMap, xaBeA64Max2(mx1, tneed), true, hsw, hfp1, um2, cm2);
        } else if (al_equal(tmOp, "tailcall.rt")) {
          const rtName = xaAirVCalleeName(targs);
          const varP = (stringp(rtName) ? xaBeA64RtVariadicP(rtName) : null);
          const tneed = (al_truthy(varP) ? xaBeA64Max2(0n, al_wrap((xaListLen(targs) - 1n))) : 0n);
          const cm2 = (
            stringp(rtName)
              ? xaBeA64CallUsePut(cm1, rtName, (al_truthy(varP) ? 3n : xaBeA64ArgsGprMask(tail(targs), valtbl)))
              : cm1
          );
          return xaBeA64ScanFnAll(blks, al_wrap((i + 1n)), n, valtbl, fnLblMap, xaBeA64Max2(mx1, tneed), true, hsw, hfp1, um2, cm2);
        } else if (al_equal(tmOp, "trap")) {
          const userP = (pairp(targs) && al_equal(xaBeA64OpStr(xaAirVOpArg1(head(targs))), "user"));
          const tneed = (al_truthy(userP) ? xaBeA64Max2(0n, al_wrap((xaListLen(targs) - 1n))) : 0n);
          const cm2 = (al_truthy(userP) ? xaBeA64CallUsePut(cm1, "rt_b_error", 3n) : cm1);
          return xaBeA64ScanFnAll(blks, al_wrap((i + 1n)), n, valtbl, fnLblMap, xaBeA64Max2(mx1, tneed), (al_truthy(hc1) ? hc1 : userP), hsw, hfp1, um2, cm2);
        } else {
          return xaBeA64ScanFnAll(blks, al_wrap((i + 1n)), n, valtbl, fnLblMap, mx1, hc1, hsw, hfp1, um2, cm1);
        }
      } else if (((tc0 === 115n) && al_equal(tmOp, "switch"))) {
        return xaBeA64ScanFnAll(blks, al_wrap((i + 1n)), n, valtbl, fnLblMap, mx1, hc1, true, hfp1, um2, cm1);
      } else if (((tc0 === 104n) && al_equal(tmOp, "h.catch-ret"))) {
        return xaBeA64ScanFnAll(blks, al_wrap((i + 1n)), n, valtbl, fnLblMap, mx1, true, hsw, hfp1, um2, xaBeA64CallUsePut(cm1, "rt_arena_unwind_to", 3n));
      } else {
        return xaBeA64ScanFnAll(blks, al_wrap((i + 1n)), n, valtbl, fnLblMap, mx1, hc1, hsw, hfp1, um2, cm1);
      }
    }
  }
}

/** Scan `ir` for every `[x29, #off]` stack slot read and candidate non-GC store offsets; returns `'bail` if `x29` escapes. */
export function xaBeA64DssScan(xs: unknown, gcFloor: unknown, safeSlotMin: unknown, usedM: unknown, cands: unknown): unknown {
  if ((xs === null)) {
    return cons(usedM, cands);
  } else {
    const ins = head(xs);
    const op = head(ins);
    switch (op) {
      case sym("ldur-x"):
      case sym("ldur-w"):
      case sym("ldursw-x"):
      case sym("ldur-h"):
      case sym("ldursh-x"):
      case sym("ldur-b"):
      case sym("ldursb-x"):
      case sym("ldur-d"):
      case sym("ldur-s"):
      {
        if (al_equal(nth(2n, ins), 29n)) {
          const off = nth(3n, ins);
          return xaBeA64DssScan(tail(xs), gcFloor, safeSlotMin, mapPut(mapPut(usedM, off, true), (off & -8n), true), cands);
        } else {
          return xaBeA64DssScan(tail(xs), gcFloor, safeSlotMin, usedM, cands);
        }
      }
      case sym("ldur-q"):
      {
        if (al_equal(nth(2n, ins), 29n)) {
          const off = nth(3n, ins);
          return xaBeA64DssScan(tail(xs), gcFloor, safeSlotMin, mapPut(mapPut(usedM, off, true), al_wrap((off + 8n)), true), cands);
        } else {
          return xaBeA64DssScan(tail(xs), gcFloor, safeSlotMin, usedM, cands);
        }
      }
      case sym("ldp-off"):
      case sym("ldp-d-off"):
      {
        if (al_equal(nth(3n, ins), 29n)) {
          const off = al_wrap((nth(4n, ins) * 8n));
          return xaBeA64DssScan(tail(xs), gcFloor, safeSlotMin, mapPut(mapPut(usedM, off, true), al_wrap((off + 8n)), true), cands);
        } else {
          return xaBeA64DssScan(tail(xs), gcFloor, safeSlotMin, usedM, cands);
        }
      }
      case sym("ldp-q-off"):
      {
        if (al_equal(nth(3n, ins), 29n)) {
          const off = al_wrap((nth(4n, ins) * 16n));
          return xaBeA64DssScan(tail(xs), gcFloor, safeSlotMin, mapPut(mapPut(mapPut(mapPut(usedM, off, true), al_wrap((off + 8n)), true), al_wrap((off + 16n)), true), al_wrap((off + 24n)), true), cands);
        } else {
          return xaBeA64DssScan(tail(xs), gcFloor, safeSlotMin, usedM, cands);
        }
      }
      case sym("stur-x"):
      case sym("stur-w"):
      case sym("stur-h"):
      case sym("stur-b"):
      case sym("stur-d"):
      case sym("stur-s"):
      {
        if ((al_equal(nth(2n, ins), 29n) && (nth(3n, ins) < gcFloor) && (nth(3n, ins) >= safeSlotMin))) {
          return xaBeA64DssScan(tail(xs), gcFloor, safeSlotMin, usedM, cons(nth(3n, ins), cands));
        } else {
          return xaBeA64DssScan(tail(xs), gcFloor, safeSlotMin, usedM, cands);
        }
      }
      case sym("stur-q"):
      {
        if ((al_equal(nth(2n, ins), 29n) &&
          (al_wrap((nth(3n, ins) + 8n)) < gcFloor) &&
          (nth(3n, ins) >= safeSlotMin))) {
          return xaBeA64DssScan(tail(xs), gcFloor, safeSlotMin, usedM, cons(cons(sym("q"), nth(3n, ins)), cands));
        } else {
          return xaBeA64DssScan(tail(xs), gcFloor, safeSlotMin, usedM, cands);
        }
      }
      case sym("add-i"):
      case sym("sub-i"):
      case sym("add-i12"):
      case sym("sub-i12"):
      case sym("adds-i"):
      case sym("subs-i"):
      case sym("adds-i12"):
      case sym("subs-i12"):
      {
        if (al_equal(nth(2n, ins), 29n)) {
          return sym("bail");
        } else {
          return xaBeA64DssScan(tail(xs), gcFloor, safeSlotMin, usedM, cands);
        }
      }
      case sym("add-r"):
      case sym("sub-r"):
      case sym("adds-r"):
      case sym("subs-r"):
      case sym("add-ext"):
      case sym("sub-ext"):
      case sym("add-r-lsl"):
      case sym("add-r-lsr"):
      case sym("add-r-asr"):
      case sym("sub-r-lsl"):
      case sym("sub-r-lsr"):
      case sym("sub-r-asr"):
      case sym("ldr-rx"):
      case sym("ldr-rw"):
      case sym("ldrsw-rx"):
      case sym("ldr-rh"):
      case sym("ldrsh-rx"):
      case sym("ldr-rb"):
      case sym("ldrsb-rx"):
      case sym("ldr-rd"):
      case sym("ldr-rs"):
      case sym("ldr-rq"):
      case sym("str-rx"):
      case sym("str-rw"):
      case sym("str-rh"):
      case sym("str-rb"):
      case sym("str-rd"):
      case sym("str-rs"):
      case sym("str-rq"):
      {
        if ((al_equal(nth(2n, ins), 29n) || al_equal(nth(3n, ins), 29n))) {
          return sym("bail");
        } else {
          return xaBeA64DssScan(tail(xs), gcFloor, safeSlotMin, usedM, cands);
        }
      }
      case sym("mov-rr"):
      {
        if ((al_equal(nth(2n, ins), 29n) && (!(al_equal(nth(1n, ins), 31n))))) {
          return sym("bail");
        } else {
          return xaBeA64DssScan(tail(xs), gcFloor, safeSlotMin, usedM, cands);
        }
      }
      default:
      {
        return xaBeA64DssScan(tail(xs), gcFloor, safeSlotMin, usedM, cands);
      }
    }
  }
}

/** Check whether any candidate non-GC store offset recorded by `dss-scan` is absent from `used-m`. */
export function xaBeA64DssAnyDeadP(cands: unknown, usedM: unknown): unknown {
  if ((cands === null)) {
    return null;
  } else {
    const c = head(cands);
    if (pairp(c)) {
      const off = tail(c);
      if (((!usedM.has(off)) && (!(usedM.has(al_wrap((off + 8n))))))) {
        return true;
      } else {
        return xaBeA64DssAnyDeadP(tail(cands), usedM);
      }
    } else if (((!usedM.has(c)) && (!(usedM.has((c & -8n)))))) {
      return true;
    } else {
      return xaBeA64DssAnyDeadP(tail(cands), usedM);
    }
  }
}

/** Filter out single-slot stores to non-GC raw/scratch stack slots (`off < gc-floor`, `off >= safe-slot-min`) with zero reads. */
export function xaBeA64DssFilter(xs: unknown, gcFloor: unknown, safeSlotMin: unknown, usedM: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return reverse(acc);
  } else {
    const ins = head(xs);
    const op = head(ins);
    if (((al_eq(op, sym("stur-x")) ||
        al_eq(op, sym("stur-w")) ||
        al_eq(op, sym("stur-h")) ||
        al_eq(op, sym("stur-b")) ||
        al_eq(op, sym("stur-d")) ||
        al_eq(op, sym("stur-s"))) &&
      al_equal(nth(2n, ins), 29n))) {
      const off = nth(3n, ins);
      if (((off < gcFloor) && (off >= safeSlotMin) && (!usedM.has(off)) && (!(usedM.has((off & -8n)))))) {
        return xaBeA64DssFilter(tail(xs), gcFloor, safeSlotMin, usedM, acc);
      } else {
        return xaBeA64DssFilter(tail(xs), gcFloor, safeSlotMin, usedM, cons(ins, acc));
      }
    } else if ((al_eq(op, sym("stur-q")) && al_equal(nth(2n, ins), 29n))) {
      const off = nth(3n, ins);
      if (((off < gcFloor) &&
        (al_wrap((off + 8n)) < gcFloor) &&
        (off >= safeSlotMin) &&
        (!usedM.has(off)) &&
        (!(usedM.has(al_wrap((off + 8n))))))) {
        return xaBeA64DssFilter(tail(xs), gcFloor, safeSlotMin, usedM, acc);
      } else {
        return xaBeA64DssFilter(tail(xs), gcFloor, safeSlotMin, usedM, cons(ins, acc));
      }
    } else {
      return xaBeA64DssFilter(tail(xs), gcFloor, safeSlotMin, usedM, cons(ins, acc));
    }
  }
}

/** Eliminate dead writes to unread non-GC raw/scratch stack slots below `gc-floor` (zero IR allocation when none exist). */
export function xaBeA64DeadSlotStores(ir: unknown, fr: unknown, safeSlotMin: unknown, hasFpGetP: unknown): unknown {
  const gcFloor = (al_truthy(xaBeA64FrCountedP(fr)) ? al_wrap((-8n - al_wrap((8n * xaBeA64FrNTot(fr))))) : -8n);
  if (((ir === null) ||
    al_truthy(hasFpGetP) ||
    al_truthy(xaBeA64FrFramelessP(fr)) ||
    (safeSlotMin >= gcFloor) ||
    (al_wrap((0n - xaBeA64FrTotBelow(fr))) >= gcFloor))) {
    return ir;
  } else {
    const sc = xaBeA64DssScan(ir, gcFloor, safeSlotMin, new Map(), null);
    if ((al_eq(sc, sym("bail")) ||
      (tail(sc) === null) ||
      (!(al_truthy(xaBeA64DssAnyDeadP(tail(sc), head(sc))))))) {
      return ir;
    } else {
      return xaBeA64DssFilter(ir, gcFloor, safeSlotMin, head(sc), null);
    }
  }
}

/** Build `(list cs-pairs cs-off-m cs-mask)` for callee-saved GPRs in `x19..x25` with canonical offsets in `[-248, -8]`. */
export function xaBeA64RcsBuildSaved(rawOffs: unknown, pairs: unknown, offM: unknown, mask: unknown): unknown {
  if ((rawOffs === null)) {
    return [reverse(pairs), offM, mask];
  } else {
    const p = head(rawOffs);
    const gid = xaBeA64GprId(head(p));
    const off = tail(p);
    if (((gid >= 19n) && (gid <= 25n) && (off >= -248n) && (off <= -8n) && ((off & 7n) === 0n))) {
      return xaBeA64RcsBuildSaved(tail(rawOffs), cons(cons(gid, off), pairs), mapPut(offM, off, gid), (mask | al_wrap((1n << (gid & 63n)))));
    } else {
      return xaBeA64RcsBuildSaved(tail(rawOffs), pairs, offM, mask);
    }
  }
}

/** Verify `op` is handled by `xa-be-a64-rcs-subst-ins` so remapping never misses a GPR operand. */
export function xaBeA64RcsKnownOpP(op: unknown): unknown {
  switch (op) {
    case sym("lbl"):
    case sym("b"):
    case sym("b-far"):
    case sym("bcond"):
    case sym("bcond-far"):
    case sym("bl"):
    case sym("blr"):
    case sym("br"):
    case sym("ret"):
    case sym("nop"):
    case sym("brk"):
    case sym("dmb-oshld"):
    case sym("dmb-osh"):
    case sym("dmb-ishld"):
    case sym("dmb-ish"):
    case sym("dsb-ish"):
    case sym("dsb-ishst"):
    case sym("dsb-sy"):
    case sym("isb"):
    case sym("wfi"):
    case sym("yield"):
    case sym("clrex"):
    case sym("movz"):
    case sym("movk"):
    case sym("movn"):
    case sym("mov-rr"):
    case sym("mvn-r"):
    case sym("neg-r"):
    case sym("clz"):
    case sym("rbit"):
    case sym("rev"):
    case sym("rev32"):
    case sym("ror-i32"):
    case sym("ror-i64"):
    case sym("add-i"):
    case sym("sub-i"):
    case sym("add-i12"):
    case sym("sub-i12"):
    case sym("adds-i"):
    case sym("subs-i"):
    case sym("adds-i12"):
    case sym("subs-i12"):
    case sym("add-r"):
    case sym("sub-r"):
    case sym("adds-r"):
    case sym("subs-r"):
    case sym("add-ext"):
    case sym("sub-ext"):
    case sym("add-r-lsl"):
    case sym("add-r-lsr"):
    case sym("add-r-asr"):
    case sym("sub-r-lsl"):
    case sym("sub-r-lsr"):
    case sym("sub-r-asr"):
    case sym("and-r"):
    case sym("bic-r"):
    case sym("orr-r"):
    case sym("eor-r"):
    case sym("orn-r"):
    case sym("and-r-lsl"):
    case sym("and-r-lsr"):
    case sym("and-r-asr"):
    case sym("orr-r-lsl"):
    case sym("orr-r-lsr"):
    case sym("orr-r-asr"):
    case sym("eor-r-lsl"):
    case sym("eor-r-lsr"):
    case sym("eor-r-asr"):
    case sym("and-bm"):
    case sym("and-bm0"):
    case sym("orr-bm"):
    case sym("orr-bm0"):
    case sym("eor-bm"):
    case sym("eor-bm0"):
    case sym("ubfm"):
    case sym("sbfm"):
    case sym("mul"):
    case sym("smulh"):
    case sym("umulh"):
    case sym("sdiv"):
    case sym("udiv"):
    case sym("udiv32"):
    case sym("madd"):
    case sym("msub"):
    case sym("lslv"):
    case sym("lsrv"):
    case sym("asrv"):
    case sym("rorv"):
    case sym("rorv32"):
    case sym("cmp-i"):
    case sym("cmn-i"):
    case sym("cmp-i12"):
    case sym("cmn-i12"):
    case sym("ccmp-i"):
    case sym("cmp-r"):
    case sym("cmp-sp"):
    case sym("cmp-r-asr63"):
    case sym("cmp-r-lsl"):
    case sym("cmp-r-lsr"):
    case sym("cmp-r-asr"):
    case sym("tst-bm"):
    case sym("tst-bm0"):
    case sym("tst-r"):
    case sym("tst-r-lsl"):
    case sym("tst-r-lsr"):
    case sym("tst-r-asr"):
    case sym("cbz"):
    case sym("cbnz"):
    case sym("cbz-far"):
    case sym("cbnz-far"):
    case sym("tbz"):
    case sym("tbnz"):
    case sym("tbz-far"):
    case sym("tbnz-far"):
    case sym("cset"):
    case sym("csel"):
    case sym("csinc"):
    case sym("csinv"):
    case sym("csneg"):
    case sym("adr-lbl"):
    case sym("adr-lbl-add"):
    case sym("adr-ldr-x"):
    case sym("adr-str-x"):
    case sym("ldr-x"):
    case sym("ldur-x"):
    case sym("ldr-w"):
    case sym("ldur-w"):
    case sym("ldrsw-x"):
    case sym("ldursw-x"):
    case sym("ldr-h"):
    case sym("ldur-h"):
    case sym("ldrsh-x"):
    case sym("ldursh-x"):
    case sym("ldr-b"):
    case sym("ldur-b"):
    case sym("ldrsb-x"):
    case sym("ldursb-x"):
    case sym("str-x"):
    case sym("stur-x"):
    case sym("str-w"):
    case sym("stur-w"):
    case sym("str-h"):
    case sym("stur-h"):
    case sym("str-b"):
    case sym("stur-b"):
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
    case sym("ldr-d"):
    case sym("ldur-d"):
    case sym("ldr-s"):
    case sym("ldur-s"):
    case sym("ldr-q"):
    case sym("ldur-q"):
    case sym("str-d"):
    case sym("stur-d"):
    case sym("str-s"):
    case sym("stur-s"):
    case sym("str-q"):
    case sym("stur-q"):
    case sym("ldr-rd"):
    case sym("ldr-rs"):
    case sym("ldr-rq"):
    case sym("str-rd"):
    case sym("str-rs"):
    case sym("str-rq"):
    case sym("stp-pre"):
    case sym("ldp-post"):
    case sym("stp-off"):
    case sym("ldp-off"):
    case sym("stp-d-off"):
    case sym("ldp-d-off"):
    case sym("stp-q-off"):
    case sym("ldp-q-off"):
    case sym("ldar-x"):
    case sym("stlr-x"):
    case sym("ldar-w"):
    case sym("stlr-w"):
    case sym("ldar-h"):
    case sym("stlr-h"):
    case sym("ldar-b"):
    case sym("stlr-b"):
    case sym("ldaxr-x"):
    case sym("stlxr-x"):
    case sym("ldaxr-w"):
    case sym("stlxr-w"):
    case sym("ldaxr-h"):
    case sym("stlxr-h"):
    case sym("ldaxr-b"):
    case sym("stlxr-b"):
    case sym("casal-x"):
    case sym("casal-w"):
    case sym("casal-h"):
    case sym("casal-b"):
    case sym("ldaddal-x"):
    case sym("ldaddal-w"):
    case sym("ldaddal-h"):
    case sym("ldaddal-b"):
    case sym("swpal-x"):
    case sym("swpal-w"):
    case sym("swpal-h"):
    case sym("swpal-b"):
    case sym("ldsetal-x"):
    case sym("ldsetal-w"):
    case sym("ldclral-x"):
    case sym("ldclral-w"):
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
    case sym("fmov-dx"):
    case sym("fmov-xd"):
    case sym("scvtf-dx"):
    case sym("fcvtzs-xd"):
    case sym("fadd-s"):
    case sym("fsub-s"):
    case sym("fmul-s"):
    case sym("fdiv-s"):
    case sym("fsqrt-s"):
    case sym("fmadd-s"):
    case sym("fmsub-s"):
    case sym("fcmp-s"):
    case sym("fmov-ss"):
    case sym("fmov-sx"):
    case sym("fmov-xs"):
    case sym("fcvt-ds"):
    case sym("fcvt-sd"):
    case sym("fcvt-sh"):
    case sym("fcvt-hs"):
    case sym("v-fcvtl-h"):
    case sym("v-fcvtl2-h"):
    case sym("v-fcvtn-h"):
    case sym("v-fcvtn2-h"):
    case sym("cnt-8b"):
    case sym("addv-8b"):
    case sym("v-mov"):
    case sym("v-fcvtl"):
    case sym("v-fcvtl2"):
    case sym("v-sxtl"):
    case sym("v-addp-d"):
    case sym("v-faddp-d"):
    case sym("v-dup-s"):
    case sym("v-dup-d"):
    case sym("v-movi0"):
    case sym("fmov-di"):
    case sym("v-add"):
    case sym("v-sub"):
    case sym("v-mul"):
    case sym("v-mla"):
    case sym("v-smin"):
    case sym("v-smax"):
    case sym("v-cmeq"):
    case sym("v-cmgt"):
    case sym("v-fadd"):
    case sym("v-fsub"):
    case sym("v-fmul"):
    case sym("v-fdiv"):
    case sym("v-fsqrt"):
    case sym("v-fmla"):
    case sym("v-fmls"):
    case sym("v-fcmeq"):
    case sym("v-fcmgt"):
    case sym("v-orr"):
    case sym("v-and"):
    case sym("v-eor"):
    case sym("v-bsl"):
    case sym("v-rev32"):
    case sym("v-sha1c"):
    case sym("v-sha1p"):
    case sym("v-sha1m"):
    case sym("v-sha1su0"):
    case sym("v-sha1h"):
    case sym("v-sha1su1"):
    case sym("v-sha256h"):
    case sym("v-sha256h2"):
    case sym("v-sha256su0"):
    case sym("v-sha256su1"):
    case sym("crc32cb"):
    case sym("crc32ch"):
    case sym("crc32cw"):
    case sym("crc32cx"):
    case sym("v-smull-h8"):
    case sym("v-smull2-h8"):
    case sym("v-smull-s4"):
    case sym("v-smull2-s4"):
    case sym("v-addp-s4"):
    case sym("v-saddlp-s4"):
    case sym("v-ushr"):
    case sym("v-usra"):
    case sym("v-addv"):
    case sym("v-sminv"):
    case sym("v-smaxv"):
    case sym("v-dup-gpr"):
    case sym("v-dup-elt"):
    case sym("v-umov-b"):
    case sym("v-umov-h"):
    case sym("v-umov-s"):
    case sym("v-umov-d"):
    case sym("v-smov-b"):
    case sym("v-smov-h"):
    case sym("v-smov-s"):
    {
      return true;
    }
    default:
    {
      return null;
    }
  }
}

/**
 * Verify every reference to a candidate callee-saved slot is strictly its canonical save/restore and check for
 * catch-handler `adr-lbl`, escaping `x29`, syscalls, or unknown ops; returns `(cons ok-p has-real-call-p)`.
 */
export function xaBeA64RcsCheck(xs: unknown, csOffM: unknown, hasCall: unknown): unknown {
  if ((xs === null)) {
    return cons(true, hasCall);
  } else {
    const ins = head(xs);
    const op = head(ins);
    if ((!al_truthy(xaBeA64RcsKnownOpP(op)))) {
      return cons(null, null);
    } else {
      switch (op) {
        case sym("adr-lbl"):
        {
          if (al_truthy(xaBeA64PeepLocalLblP(nth(2n, ins)))) {
            return cons(null, null);
          } else {
            return xaBeA64RcsCheck(tail(xs), csOffM, hasCall);
          }
        }
        case sym("blr"):
        {
          return xaBeA64RcsCheck(tail(xs), csOffM, true);
        }
        case sym("bl"):
        {
          const isTrap = (
            al_truthy(xaBeA64PeepNoreturnTrapP(nth(1n, ins)))
              ? (pairp(tail(xs)) && al_eq(head(head(tail(xs))), sym("brk")))
              : null
          );
          return xaBeA64RcsCheck(tail(xs), csOffM, (al_truthy(hasCall) ? hasCall : al_bool((!al_truthy(isTrap)))));
        }
        case sym("stp-pre"):
        {
          if (al_equal(ins, [sym("stp-pre"), 29n, 30n, 31n, -2n])) {
            return xaBeA64RcsCheck(tail(xs), csOffM, hasCall);
          } else {
            return cons(null, null);
          }
        }
        case sym("ldp-post"):
        {
          if (al_equal(ins, [sym("ldp-post"), 29n, 30n, 31n, 2n])) {
            return xaBeA64RcsCheck(tail(xs), csOffM, hasCall);
          } else {
            return cons(null, null);
          }
        }
        case sym("stur-x"):
        case sym("ldur-x"):
        {
          if ((al_equal(nth(2n, ins), 29n) && csOffM.has(nth(3n, ins)))) {
            if (al_equal(nth(1n, ins), (csOffM.get(nth(3n, ins)) ?? null))) {
              return xaBeA64RcsCheck(tail(xs), csOffM, hasCall);
            } else {
              return cons(null, null);
            }
          } else {
            return xaBeA64RcsCheck(tail(xs), csOffM, hasCall);
          }
        }
        case sym("stp-off"):
        case sym("ldp-off"):
        {
          if (al_equal(nth(3n, ins), 29n)) {
            const o1 = al_wrap((nth(4n, ins) * 8n));
            const o2 = al_wrap((o1 + 8n));
            const ok1 = (al_bool((!csOffM.has(o1))) || al_equal(nth(1n, ins), (csOffM.get(o1) ?? null)));
            const ok2 = (al_bool((!csOffM.has(o2))) || al_equal(nth(2n, ins), (csOffM.get(o2) ?? null)));
            if ((al_truthy(ok1) && al_truthy(ok2))) {
              return xaBeA64RcsCheck(tail(xs), csOffM, hasCall);
            } else {
              return cons(null, null);
            }
          } else {
            return xaBeA64RcsCheck(tail(xs), csOffM, hasCall);
          }
        }
        case sym("ldur-w"):
        case sym("ldursw-x"):
        case sym("ldur-h"):
        case sym("ldursh-x"):
        case sym("ldur-b"):
        case sym("ldursb-x"):
        case sym("ldur-d"):
        case sym("ldur-s"):
        case sym("stur-w"):
        case sym("stur-h"):
        case sym("stur-b"):
        case sym("stur-d"):
        case sym("stur-s"):
        {
          if ((al_equal(nth(2n, ins), 29n) && csOffM.has((nth(3n, ins) & -8n)))) {
            return cons(null, null);
          } else {
            return xaBeA64RcsCheck(tail(xs), csOffM, hasCall);
          }
        }
        case sym("ldur-q"):
        case sym("stur-q"):
        {
          if ((al_equal(nth(2n, ins), 29n) &&
            (csOffM.has(nth(3n, ins)) || csOffM.has(al_wrap((nth(3n, ins) + 8n)))))) {
            return cons(null, null);
          } else {
            return xaBeA64RcsCheck(tail(xs), csOffM, hasCall);
          }
        }
        case sym("stp-d-off"):
        case sym("ldp-d-off"):
        {
          if ((al_equal(nth(3n, ins), 29n) &&
            al_truthy((() => {
              const o1 = al_wrap((nth(4n, ins) * 8n));
              return (al_bool(csOffM.has(o1)) || al_bool(csOffM.has(al_wrap((o1 + 8n)))));
            })()))) {
            return cons(null, null);
          } else {
            return xaBeA64RcsCheck(tail(xs), csOffM, hasCall);
          }
        }
        case sym("stp-q-off"):
        case sym("ldp-q-off"):
        {
          if ((al_equal(nth(3n, ins), 29n) &&
            al_truthy((() => {
              const o1 = al_wrap((nth(4n, ins) * 16n));
              return (
                al_bool(csOffM.has(o1)) ||
                (
                  al_bool(csOffM.has(al_wrap((o1 + 8n)))) ||
                  (al_bool(csOffM.has(al_wrap((o1 + 16n)))) || al_bool(csOffM.has(al_wrap((o1 + 24n)))))
                )
              );
            })()))) {
            return cons(null, null);
          } else {
            return xaBeA64RcsCheck(tail(xs), csOffM, hasCall);
          }
        }
        case sym("add-i"):
        case sym("sub-i"):
        case sym("add-i12"):
        case sym("sub-i12"):
        case sym("adds-i"):
        case sym("subs-i"):
        case sym("adds-i12"):
        case sym("subs-i12"):
        {
          if (al_equal(nth(2n, ins), 29n)) {
            return cons(null, null);
          } else {
            return xaBeA64RcsCheck(tail(xs), csOffM, hasCall);
          }
        }
        case sym("add-r"):
        case sym("sub-r"):
        case sym("adds-r"):
        case sym("subs-r"):
        case sym("add-ext"):
        case sym("sub-ext"):
        case sym("add-r-lsl"):
        case sym("add-r-lsr"):
        case sym("add-r-asr"):
        case sym("sub-r-lsl"):
        case sym("sub-r-lsr"):
        case sym("sub-r-asr"):
        case sym("ldr-rx"):
        case sym("ldr-rw"):
        case sym("ldrsw-rx"):
        case sym("ldr-rh"):
        case sym("ldrsh-rx"):
        case sym("ldr-rb"):
        case sym("ldrsb-rx"):
        case sym("ldr-rd"):
        case sym("ldr-rs"):
        case sym("ldr-rq"):
        case sym("str-rx"):
        case sym("str-rw"):
        case sym("str-rh"):
        case sym("str-rb"):
        case sym("str-rd"):
        case sym("str-rs"):
        case sym("str-rq"):
        {
          if ((al_equal(nth(2n, ins), 29n) || al_equal(nth(3n, ins), 29n))) {
            return cons(null, null);
          } else {
            return xaBeA64RcsCheck(tail(xs), csOffM, hasCall);
          }
        }
        case sym("mov-rr"):
        {
          if ((al_equal(nth(2n, ins), 29n) && (!(al_equal(nth(1n, ins), 31n))))) {
            return cons(null, null);
          } else {
            return xaBeA64RcsCheck(tail(xs), csOffM, hasCall);
          }
        }
        default:
        {
          return xaBeA64RcsCheck(tail(xs), csOffM, hasCall);
        }
      }
    }
  }
}

/** Strip canonical saves/restores for candidate slots in `off-m`, splitting mixed `stp-off`/`ldp-off` pairs. */
export function xaBeA64RcsMaskSr(xs: unknown, offM: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return reverse(acc);
  } else {
    const ins = head(xs);
    const op = head(ins);
    if (((al_eq(op, sym("stur-x")) || al_eq(op, sym("ldur-x"))) &&
      al_equal(nth(2n, ins), 29n) &&
      offM.has(nth(3n, ins)))) {
      return xaBeA64RcsMaskSr(tail(xs), offM, acc);
    } else if (((al_eq(op, sym("stp-off")) || al_eq(op, sym("ldp-off"))) && al_equal(nth(3n, ins), 29n))) {
      const o1 = al_wrap((nth(4n, ins) * 8n));
      const o2 = al_wrap((o1 + 8n));
      const h1 = al_bool(offM.has(o1));
      const h2 = al_bool(offM.has(o2));
      const sop = (al_eq(op, sym("stp-off")) ? sym("stur-x") : sym("ldur-x"));
      if ((al_truthy(h1) && al_truthy(h2))) {
        return xaBeA64RcsMaskSr(tail(xs), offM, acc);
      } else if (al_truthy(h1)) {
        return xaBeA64RcsMaskSr(tail(xs), offM, cons([sop, nth(2n, ins), 29n, o2], acc));
      } else if (al_truthy(h2)) {
        return xaBeA64RcsMaskSr(tail(xs), offM, cons([sop, nth(1n, ins), 29n, o1], acc));
      } else {
        return xaBeA64RcsMaskSr(tail(xs), offM, cons(ins, acc));
      }
    } else {
      return xaBeA64RcsMaskSr(tail(xs), offM, cons(ins, acc));
    }
  }
}

/**
 * Partition masked IR into basic blocks for callee-saved interference liveness (excluding `cs-mask` from `ret` exits).
 * When `raw-mv-p` is true, `(ret)` keeps `x1..x7` live even after `(str-x 31 28 224)`.
 */
export function xaBeA64RcsSplitBlksEx(xs: unknown, bid: unknown, curRev: unknown, curNonlbl: unknown, seenClr: unknown, buse: unknown, bdef: unknown, csMask: unknown, callUseM: unknown, rawMvP: unknown, lblM: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    const acc1 = ((curRev === null) ? acc : cons([bid, curRev, buse, bdef, null, 536870911n, null], acc));
    return cons(acc1, lblM);
  } else {
    const ins = head(xs);
    const r1 = tail(xs);
    const op = head(ins);
    switch (op) {
      case sym("lbl"):
      {
        const l = nth(1n, ins);
        if (al_truthy(curNonlbl)) {
          const nbid = al_wrap((bid + 1n));
          return xaBeA64RcsSplitBlksEx(r1, nbid, [ins], null, null, 0n, 0n, csMask, callUseM, rawMvP, mapPut(lblM, l, nbid), cons([bid, curRev, buse, bdef, null, 0n, true], acc));
        } else {
          return xaBeA64RcsSplitBlksEx(r1, bid, cons(ins, curRev), null, seenClr, buse, bdef, csMask, callUseM, rawMvP, mapPut(lblM, l, bid), acc);
        }
      }
      case sym("b"):
      case sym("b-far"):
      {
        return xaBeA64RcsSplitBlksEx(r1, al_wrap((bid + 1n)), null, null, null, 0n, 0n, csMask, callUseM, rawMvP, lblM, cons([bid, cons(ins, curRev), buse, bdef, [nth(1n, ins)], 0n, null], acc));
      }
      case sym("bcond"):
      case sym("bcond-far"):
      case sym("cbz"):
      case sym("cbz-far"):
      case sym("cbnz"):
      case sym("cbnz-far"):
      case sym("tbz"):
      case sym("tbz-far"):
      case sym("tbnz"):
      case sym("tbnz-far"):
      {
        const ud = xaBeA64PeepLiveUd(ins, 469766143n, 469762049n, callUseM);
        const buse1 = (buse | ((ud & 536870911n) & (536870911n ^ bdef)));
        const tgt = (
          (al_eq(op, sym("tbz")) ||
            al_eq(op, sym("tbz-far")) ||
            al_eq(op, sym("tbnz")) ||
            al_eq(op, sym("tbnz-far")))
            ? nth(3n, ins)
            : nth(2n, ins)
        );
        return xaBeA64RcsSplitBlksEx(r1, al_wrap((bid + 1n)), null, null, null, 0n, 0n, csMask, callUseM, rawMvP, lblM, cons([bid, cons(ins, curRev), buse1, bdef, [tgt], 0n, true], acc));
      }
      case sym("ret"):
      {
        const ex = (((al_truthy(seenClr) && (!al_truthy(rawMvP))) ? 536346625n : 536346879n) & (536870911n ^ csMask));
        return xaBeA64RcsSplitBlksEx(r1, al_wrap((bid + 1n)), null, null, null, 0n, 0n, csMask, callUseM, rawMvP, lblM, cons([bid, cons(ins, curRev), buse, bdef, null, ex, null], acc));
      }
      case sym("brk"):
      {
        return xaBeA64RcsSplitBlksEx(r1, al_wrap((bid + 1n)), null, null, null, 0n, 0n, csMask, callUseM, rawMvP, lblM, cons([bid, cons(ins, curRev), buse, bdef, null, 0n, null], acc));
      }
      case sym("br"):
      {
        const u = xaBeA64PeepGbit(nth(1n, ins));
        const buse1 = (buse | (u & (536870911n ^ bdef)));
        return xaBeA64RcsSplitBlksEx(r1, al_wrap((bid + 1n)), null, null, null, 0n, 0n, csMask, callUseM, rawMvP, lblM, cons([bid, cons(ins, curRev), buse1, bdef, null, 536870911n, null], acc));
      }
      default:
      {
        const ud = xaBeA64PeepLiveUd(ins, 469766143n, 469762049n, callUseM);
        const u = (ud & 536870911n);
        const d = (ud >> 29n);
        const buse1 = (buse | (u & (536870911n ^ bdef)));
        const bdef1 = (bdef | d);
        const sc1 = ((al_eq(op, sym("str-x")) && al_equal(nth(2n, ins), 28n) && al_equal(nth(3n, ins), 224n)) ? al_equal(nth(1n, ins), 31n) : ((al_eq(op, sym("bl")) || al_eq(op, sym("blr"))) ? null : seenClr));
        return xaBeA64RcsSplitBlksEx(r1, bid, cons(ins, curRev), true, sc1, buse1, bdef1, csMask, callUseM, rawMvP, lblM, acc);
      }
    }
  }
}

/** Legacy wrapper for `xa-be-a64-rcs-split-blks-ex` (`raw-mv-p = nil`). */
export function xaBeA64RcsSplitBlks(xs: unknown, bid: unknown, curRev: unknown, curNonlbl: unknown, seenClr: unknown, buse: unknown, bdef: unknown, csMask: unknown, callUseM: unknown, lblM: unknown, acc: unknown): unknown {
  return xaBeA64RcsSplitBlksEx(xs, bid, curRev, curNonlbl, seenClr, buse, bdef, csMask, callUseM, null, lblM, acc);
}

/** Compute block `live-out` for callee-saved interference (masking out `cs-mask` on external tailcall exits). */
export function xaBeA64RcsBlkLiveOut(succLbls: unknown, exitLive: unknown, ftP: unknown, nextBid: unknown, lblM: unknown, linM: unknown, csMask: unknown, callUseM: unknown): unknown {
  const m0 = (
    al_truthy(ftP)
      ? (() => {
        const v = (linM.get(nextBid) ?? null);
        return (exitLive | ((v === null) ? 0n : v));
      })()
      : exitLive
  );
  if ((succLbls === null)) {
    return m0;
  } else {
    const l = head(succLbls);
    const tbid = (lblM.get(l) ?? null);
    if ((!(tbid === null))) {
      const v = (linM.get(tbid) ?? null);
      return (m0 | ((v === null) ? 0n : v));
    } else if (al_truthy(xaBeA64PeepNoreturnTrapP(l))) {
      return (m0 | 469762049n);
    } else if (((!(callUseM === null)) && callUseM.has(l))) {
      const v = (callUseM.get(l) ?? null);
      return (m0 | ((536346624n | (pairp(v) ? head(v) : v)) & (536870911n ^ csMask)));
    } else {
      return (m0 | (536870911n & (536870911n ^ csMask)));
    }
  }
}

/** Perform one backward sweep updating `lin-m` for callee-saved interference liveness. */
export function xaBeA64RcsLiveSweep(revBlks: unknown, lblM: unknown, linM: unknown, csMask: unknown, callUseM: unknown, changed: unknown): unknown {
  if ((revBlks === null)) {
    return cons(changed, linM);
  } else {
    const blk = head(revBlks);
    const bid = nth(0n, blk);
    const bu = nth(2n, blk);
    const bd = nth(3n, blk);
    const lout = xaBeA64RcsBlkLiveOut(nth(4n, blk), nth(5n, blk), nth(6n, blk), al_wrap((bid + 1n)), lblM, linM, csMask, callUseM);
    const nlin = ((lout & (536870911n ^ bd)) | bu);
    const old = (linM.get(bid) ?? null);
    if (((!(old === null)) && (old === nlin))) {
      return xaBeA64RcsLiveSweep(tail(revBlks), lblM, linM, csMask, callUseM, changed);
    } else {
      return xaBeA64RcsLiveSweep(tail(revBlks), lblM, mapPut(linM, bid, nlin), csMask, callUseM, true);
    }
  }
}

/** Solve exact 29-bit liveness for callee-saved remapping; returns nil if fixed point exceeds `iters`. */
export function xaBeA64RcsLiveSolve(revBlks: unknown, lblM: unknown, linM: unknown, csMask: unknown, callUseM: unknown, iters: unknown): unknown {
  if ((iters <= 0n)) {
    return null;
  } else {
    const r = xaBeA64RcsLiveSweep(revBlks, lblM, linM, csMask, callUseM, null);
    if ((!al_truthy(head(r)))) {
      return tail(r);
    } else {
      return xaBeA64RcsLiveSolve(revBlks, lblM, tail(r), csMask, callUseM, al_wrap((iters - 1n)));
    }
  }
}

/** Mark any callee-saved GPR unexpectedly live at function entry as non-remappable (`536870911`). */
export function xaBeA64RcsBanEntryLive(csList: unknown, entryIn: unknown, interf: unknown): unknown {
  if ((csList === null)) {
    return interf;
  } else {
    const cs = head(head(csList));
    return xaBeA64RcsBanEntryLive(tail(csList), entryIn, ((!((entryIn & al_wrap((1n << (cs & 63n)))) === 0n)) ? mapPut(interf, cs, 536870911n) : interf));
  }
}

/** Update 29-bit GPR interference masks for each candidate `cs` at one instruction (allowing clean `mov-rr` coalescing). */
export function xaBeA64RcsUpdInterf(csList: unknown, ins: unknown, defM: unknown, useM: unknown, live: unknown, nlive: unknown, interf: unknown): unknown {
  if ((csList === null)) {
    return interf;
  } else {
    const cs = head(head(csList));
    const csb = al_wrap((1n << (cs & 63n)));
    const coalP = (
      al_eq(head(ins), sym("mov-rr")) &&
      (
        al_equal(nth(1n, ins), cs) &&
        (
          al_bool((!(al_equal(nth(2n, ins), cs)))) &&
          al_bool(((live & xaBeA64PeepGbit(nth(2n, ins))) === 0n))
        )
      )
    );
    const addM = (al_truthy(coalP) ? (defM | live) : ((!(((defM | (live | nlive)) & csb) === 0n)) ? (defM | (useM | (live | nlive))) : 0n));
    return xaBeA64RcsUpdInterf(tail(csList), ins, defM, useM, live, nlive, (
      (addM === 0n)
        ? interf
        : (() => {
          const cur = (interf.get(cs) ?? null);
          return mapPut(interf, cs, (((cur === null) ? 0n : cur) | addM));
        })()
    ));
  }
}

/** Walk one block's reversed instructions backward accumulating exact 29-bit GPR interference for `cs-list`. */
export function xaBeA64RcsInterfBlk(revInsns: unknown, live: unknown, csList: unknown, callUseM: unknown, interf: unknown): unknown {
  if ((revInsns === null)) {
    return interf;
  } else {
    const ins = head(revInsns);
    const ud = xaBeA64PeepLiveUd(ins, 469766143n, 469762049n, callUseM);
    const useM = (ud & 536870911n);
    const defM0 = (ud >> 29n);
    const defM = (al_eq(head(ins), sym("movk")) ? (defM0 | xaBeA64PeepGbit(nth(1n, ins))) : defM0);
    const nlive = ((live & (536870911n ^ defM0)) | useM);
    const i1 = xaBeA64RcsUpdInterf(csList, ins, defM, useM, live, nlive, interf);
    return xaBeA64RcsInterfBlk(tail(revInsns), nlive, csList, callUseM, i1);
  }
}

/** Accumulate exact 29-bit GPR interference across all blocks in `rev-blks`. */
export function xaBeA64RcsInterfBlks(revBlks: unknown, lblM: unknown, linM: unknown, csList: unknown, csMask: unknown, callUseM: unknown, interf: unknown): unknown {
  if ((revBlks === null)) {
    return interf;
  } else {
    const blk = head(revBlks);
    const bid = nth(0n, blk);
    const lout = xaBeA64RcsBlkLiveOut(nth(4n, blk), nth(5n, blk), nth(6n, blk), al_wrap((bid + 1n)), lblM, linM, csMask, callUseM);
    const i1 = xaBeA64RcsInterfBlk(nth(1n, blk), lout, csList, callUseM, interf);
    return xaBeA64RcsInterfBlks(tail(revBlks), lblM, linM, csList, csMask, callUseM, i1);
  }
}

/** Pick the first candidate caller-saved GPR whose bit is clear in interference mask `im`, or -1. */
export function xaBeA64RcsPickFree(im: unknown, cands: unknown): unknown {
  if ((cands === null)) {
    return -1n;
  } else if (((im & al_wrap((1n << (head(cands) & 63n)))) === 0n)) {
    return head(cands);
  } else {
    return xaBeA64RcsPickFree(im, tail(cands));
  }
}

/** Greedily assign distinct free caller-saved GPRs from `x9..x15, x8..x0` to non-interfering callee-saved GPRs. */
export function xaBeA64RcsAssign(csList: unknown, interf: unknown, usedT: unknown, remapM: unknown, dropOffM: unknown): unknown {
  if ((csList === null)) {
    return cons(remapM, dropOffM);
  } else {
    const p = head(csList);
    const cs = head(p);
    const off = tail(p);
    const im0 = (interf.get(cs) ?? null);
    const im = (((im0 === null) ? 0n : im0) | usedT);
    const tReg = xaBeA64RcsPickFree(im, [9n, 10n, 11n, 12n, 13n, 14n, 15n, 8n, 7n, 6n, 5n, 4n, 3n, 2n, 1n, 0n]);
    if ((tReg < 0n)) {
      return xaBeA64RcsAssign(tail(csList), interf, usedT, remapM, dropOffM);
    } else {
      return xaBeA64RcsAssign(tail(csList), interf, (usedT | al_wrap((1n << (tReg & 63n)))), mapPut(remapM, cs, tReg), mapPut(dropOffM, off, cs));
    }
  }
}

/** Lookup remapped GPR id for `r` in `remap-m`, returning `r` unchanged when unmapped. */
export function xaBeA64RcsR(r: unknown, remapM: unknown): unknown {
  const h = (remapM.get(r) ?? null);
  if ((h === null)) {
    return r;
  } else {
    return h;
  }
}

/** Substitute every GPR operand of `ins` according to `remap-m` (returns `'drop` on self-move `(mov-rr r r)`). */
export function xaBeA64RcsSubstIns(ins: unknown, remapM: unknown): unknown {
  const op = head(ins);
  switch (op) {
    case sym("lbl"):
    case sym("b"):
    case sym("b-far"):
    case sym("bcond"):
    case sym("bcond-far"):
    case sym("bl"):
    case sym("ret"):
    case sym("nop"):
    case sym("brk"):
    case sym("dmb-oshld"):
    case sym("dmb-osh"):
    case sym("dmb-ishld"):
    case sym("dmb-ish"):
    case sym("dsb-ish"):
    case sym("dsb-sy"):
    case sym("isb"):
    case sym("yield"):
    case sym("clrex"):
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
    case sym("v-fcvtl-h"):
    case sym("v-fcvtl2-h"):
    case sym("v-fcvtn-h"):
    case sym("v-fcvtn2-h"):
    case sym("cnt-8b"):
    case sym("addv-8b"):
    case sym("v-mov"):
    case sym("v-fcvtl"):
    case sym("v-fcvtl2"):
    case sym("v-sxtl"):
    case sym("v-addp-d"):
    case sym("v-faddp-d"):
    case sym("v-dup-s"):
    case sym("v-dup-d"):
    case sym("v-movi0"):
    case sym("fmov-di"):
    case sym("v-add"):
    case sym("v-sub"):
    case sym("v-mul"):
    case sym("v-mla"):
    case sym("v-smin"):
    case sym("v-smax"):
    case sym("v-cmeq"):
    case sym("v-cmgt"):
    case sym("v-fadd"):
    case sym("v-fsub"):
    case sym("v-fmul"):
    case sym("v-fdiv"):
    case sym("v-fsqrt"):
    case sym("v-fmla"):
    case sym("v-fmls"):
    case sym("v-fcmeq"):
    case sym("v-fcmgt"):
    case sym("v-orr"):
    case sym("v-and"):
    case sym("v-eor"):
    case sym("v-bsl"):
    case sym("v-rev32"):
    case sym("v-sha1c"):
    case sym("v-sha1p"):
    case sym("v-sha1m"):
    case sym("v-sha1su0"):
    case sym("v-sha1h"):
    case sym("v-sha1su1"):
    case sym("v-sha256h"):
    case sym("v-sha256h2"):
    case sym("v-sha256su0"):
    case sym("v-sha256su1"):
    case sym("v-smull-h8"):
    case sym("v-smull2-h8"):
    case sym("v-smull-s4"):
    case sym("v-smull2-s4"):
    case sym("v-addp-s4"):
    case sym("v-saddlp-s4"):
    case sym("v-ushr"):
    case sym("v-usra"):
    case sym("v-addv"):
    case sym("v-sminv"):
    case sym("v-smaxv"):
    case sym("v-dup-elt"):
    {
      return ins;
    }
    case sym("mov-rr"):
    {
      const d = xaBeA64RcsR(nth(1n, ins), remapM);
      const s = xaBeA64RcsR(nth(2n, ins), remapM);
      if ((d === s)) {
        return sym("drop");
      } else {
        return [sym("mov-rr"), d, s];
      }
    }
    case sym("blr"):
    case sym("br"):
    {
      return [op, xaBeA64RcsR(nth(1n, ins), remapM)];
    }
    case sym("cmp-i"):
    case sym("cmn-i"):
    case sym("cmp-i12"):
    case sym("cmn-i12"):
    case sym("cbz"):
    case sym("cbnz"):
    case sym("cbz-far"):
    case sym("cbnz-far"):
    case sym("cset"):
    case sym("adr-lbl"):
    case sym("fmov-xd"):
    case sym("fmov-xs"):
    case sym("fcvtzs-xd"):
    {
      return [op, xaBeA64RcsR(nth(1n, ins), remapM), nth(2n, ins)];
    }
    case sym("ccmp-i"):
    {
      return [sym("ccmp-i"), xaBeA64RcsR(nth(1n, ins), remapM), nth(2n, ins), nth(3n, ins), nth(4n, ins)];
    }
    case sym("movz"):
    case sym("movk"):
    case sym("movn"):
    case sym("tst-bm"):
    case sym("tst-bm0"):
    case sym("tbz"):
    case sym("tbnz"):
    case sym("tbz-far"):
    case sym("tbnz-far"):
    case sym("adr-lbl-add"):
    case sym("v-umov-b"):
    case sym("v-umov-h"):
    case sym("v-umov-s"):
    case sym("v-umov-d"):
    case sym("v-smov-b"):
    case sym("v-smov-h"):
    case sym("v-smov-s"):
    {
      return [op, xaBeA64RcsR(nth(1n, ins), remapM), nth(2n, ins), nth(3n, ins)];
    }
    case sym("adr-ldr-x"):
    {
      return [sym("adr-ldr-x"), xaBeA64RcsR(nth(1n, ins), remapM), nth(2n, ins)];
    }
    case sym("adr-str-x"):
    {
      return [
        sym("adr-str-x"),
        xaBeA64RcsR(nth(1n, ins), remapM),
        xaBeA64RcsR(nth(2n, ins), remapM),
        nth(3n, ins)
      ];
    }
    case sym("mvn-r"):
    case sym("neg-r"):
    case sym("clz"):
    case sym("rbit"):
    case sym("rev"):
    case sym("rev32"):
    case sym("cmp-r"):
    case sym("cmp-sp"):
    case sym("cmp-r-asr63"):
    case sym("tst-r"):
    case sym("ldar-x"):
    case sym("stlr-x"):
    case sym("ldar-w"):
    case sym("stlr-w"):
    case sym("ldar-h"):
    case sym("stlr-h"):
    case sym("ldar-b"):
    case sym("stlr-b"):
    case sym("ldaxr-x"):
    case sym("ldaxr-w"):
    case sym("ldaxr-h"):
    case sym("ldaxr-b"):
    {
      return [op, xaBeA64RcsR(nth(1n, ins), remapM), xaBeA64RcsR(nth(2n, ins), remapM)];
    }
    case sym("fmov-dx"):
    case sym("fmov-sx"):
    case sym("scvtf-dx"):
    {
      return [op, nth(1n, ins), xaBeA64RcsR(nth(2n, ins), remapM)];
    }
    case sym("add-i"):
    case sym("sub-i"):
    case sym("add-i12"):
    case sym("sub-i12"):
    case sym("adds-i"):
    case sym("subs-i"):
    case sym("adds-i12"):
    case sym("subs-i12"):
    case sym("ror-i32"):
    case sym("ror-i64"):
    case sym("cmp-r-lsl"):
    case sym("cmp-r-lsr"):
    case sym("cmp-r-asr"):
    case sym("tst-r-lsl"):
    case sym("tst-r-lsr"):
    case sym("tst-r-asr"):
    case sym("ldr-x"):
    case sym("ldur-x"):
    case sym("ldr-w"):
    case sym("ldur-w"):
    case sym("ldrsw-x"):
    case sym("ldursw-x"):
    case sym("ldr-h"):
    case sym("ldur-h"):
    case sym("ldrsh-x"):
    case sym("ldursh-x"):
    case sym("ldr-b"):
    case sym("ldur-b"):
    case sym("ldrsb-x"):
    case sym("ldursb-x"):
    case sym("str-x"):
    case sym("stur-x"):
    case sym("str-w"):
    case sym("stur-w"):
    case sym("str-h"):
    case sym("stur-h"):
    case sym("str-b"):
    case sym("stur-b"):
    {
      return [op, xaBeA64RcsR(nth(1n, ins), remapM), xaBeA64RcsR(nth(2n, ins), remapM), nth(3n, ins)];
    }
    case sym("ldr-d"):
    case sym("ldur-d"):
    case sym("ldr-s"):
    case sym("ldur-s"):
    case sym("ldr-q"):
    case sym("ldur-q"):
    case sym("str-d"):
    case sym("stur-d"):
    case sym("str-s"):
    case sym("stur-s"):
    case sym("str-q"):
    case sym("stur-q"):
    {
      return [op, nth(1n, ins), xaBeA64RcsR(nth(2n, ins), remapM), nth(3n, ins)];
    }
    case sym("and-bm"):
    case sym("and-bm0"):
    case sym("orr-bm"):
    case sym("orr-bm0"):
    case sym("eor-bm"):
    case sym("eor-bm0"):
    case sym("ubfm"):
    case sym("sbfm"):
    {
      return [
        op,
        xaBeA64RcsR(nth(1n, ins), remapM),
        xaBeA64RcsR(nth(2n, ins), remapM),
        nth(3n, ins),
        nth(4n, ins)
      ];
    }
    case sym("add-r"):
    case sym("sub-r"):
    case sym("adds-r"):
    case sym("subs-r"):
    case sym("add-ext"):
    case sym("sub-ext"):
    case sym("and-r"):
    case sym("bic-r"):
    case sym("orr-r"):
    case sym("eor-r"):
    case sym("orn-r"):
    case sym("mul"):
    case sym("smulh"):
    case sym("umulh"):
    case sym("sdiv"):
    case sym("udiv"):
    case sym("udiv32"):
    case sym("lslv"):
    case sym("lsrv"):
    case sym("asrv"):
    case sym("rorv"):
    case sym("rorv32"):
    case sym("crc32cb"):
    case sym("crc32ch"):
    case sym("crc32cw"):
    case sym("crc32cx"):
    case sym("stlxr-x"):
    case sym("stlxr-w"):
    case sym("stlxr-h"):
    case sym("stlxr-b"):
    case sym("casal-x"):
    case sym("casal-w"):
    case sym("casal-h"):
    case sym("casal-b"):
    case sym("ldaddal-x"):
    case sym("ldaddal-w"):
    case sym("ldaddal-h"):
    case sym("ldaddal-b"):
    case sym("swpal-x"):
    case sym("swpal-w"):
    case sym("swpal-h"):
    case sym("swpal-b"):
    case sym("ldsetal-x"):
    case sym("ldsetal-w"):
    case sym("ldclral-x"):
    case sym("ldclral-w"):
    {
      return [
        op,
        xaBeA64RcsR(nth(1n, ins), remapM),
        xaBeA64RcsR(nth(2n, ins), remapM),
        xaBeA64RcsR(nth(3n, ins), remapM)
      ];
    }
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
    case sym("csel"):
    case sym("csinc"):
    case sym("csinv"):
    case sym("csneg"):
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
    case sym("stp-pre"):
    case sym("ldp-post"):
    case sym("stp-off"):
    case sym("ldp-off"):
    {
      return [
        op,
        xaBeA64RcsR(nth(1n, ins), remapM),
        xaBeA64RcsR(nth(2n, ins), remapM),
        xaBeA64RcsR(nth(3n, ins), remapM),
        nth(4n, ins)
      ];
    }
    case sym("ldr-rd"):
    case sym("ldr-rs"):
    case sym("ldr-rq"):
    case sym("str-rd"):
    case sym("str-rs"):
    case sym("str-rq"):
    {
      return [
        op,
        nth(1n, ins),
        xaBeA64RcsR(nth(2n, ins), remapM),
        xaBeA64RcsR(nth(3n, ins), remapM),
        nth(4n, ins)
      ];
    }
    case sym("stp-d-off"):
    case sym("ldp-d-off"):
    case sym("stp-q-off"):
    case sym("ldp-q-off"):
    {
      return [op, nth(1n, ins), nth(2n, ins), xaBeA64RcsR(nth(3n, ins), remapM), nth(4n, ins)];
    }
    case sym("v-dup-gpr"):
    {
      return [sym("v-dup-gpr"), nth(1n, ins), nth(2n, ins), xaBeA64RcsR(nth(3n, ins), remapM)];
    }
    case sym("madd"):
    case sym("msub"):
    {
      return [
        op,
        xaBeA64RcsR(nth(1n, ins), remapM),
        xaBeA64RcsR(nth(2n, ins), remapM),
        xaBeA64RcsR(nth(3n, ins), remapM),
        xaBeA64RcsR(nth(4n, ins), remapM)
      ];
    }
    default:
    {
      return ins;
    }
  }
}

/** Rewrite IR applying `remap-m`, dropping saves/restores in `drop-off-m`, and splitting mixed `stp-off`/`ldp-off` pairs. */
export function xaBeA64RcsRewrite(xs: unknown, remapM: unknown, dropOffM: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return reverse(acc);
  } else {
    const ins = head(xs);
    const op = head(ins);
    if (((al_eq(op, sym("stur-x")) || al_eq(op, sym("ldur-x"))) &&
      al_equal(nth(2n, ins), 29n) &&
      dropOffM.has(nth(3n, ins)))) {
      return xaBeA64RcsRewrite(tail(xs), remapM, dropOffM, acc);
    } else if (((al_eq(op, sym("stp-off")) || al_eq(op, sym("ldp-off"))) && al_equal(nth(3n, ins), 29n))) {
      const o1 = al_wrap((nth(4n, ins) * 8n));
      const o2 = al_wrap((o1 + 8n));
      const h1 = al_bool(dropOffM.has(o1));
      const h2 = al_bool(dropOffM.has(o2));
      const sop = (al_eq(op, sym("stp-off")) ? sym("stur-x") : sym("ldur-x"));
      if ((al_truthy(h1) && al_truthy(h2))) {
        return xaBeA64RcsRewrite(tail(xs), remapM, dropOffM, acc);
      } else if (al_truthy(h1)) {
        return xaBeA64RcsRewrite(tail(xs), remapM, dropOffM, cons(xaBeA64RcsSubstIns([sop, nth(2n, ins), 29n, o2], remapM), acc));
      } else if (al_truthy(h2)) {
        return xaBeA64RcsRewrite(tail(xs), remapM, dropOffM, cons(xaBeA64RcsSubstIns([sop, nth(1n, ins), 29n, o1], remapM), acc));
      } else {
        return xaBeA64RcsRewrite(tail(xs), remapM, dropOffM, cons(xaBeA64RcsSubstIns(ins, remapM), acc));
      }
    } else {
      const rw = xaBeA64RcsSubstIns(ins, remapM);
      return xaBeA64RcsRewrite(tail(xs), remapM, dropOffM, (al_eq(rw, sym("drop")) ? acc : cons(rw, acc)));
    }
  }
}

/** Return true if `ins` touches `x29`, `x30`, or `sp` (31 in a stack-pointer slot, allowing `xzr` in value slots). */
export function xaBeA64RcsUsesFpSpLrP(ins: unknown): unknown {
  const op = head(ins);
  switch (op) {
    case sym("lbl"):
    case sym("b"):
    case sym("b-far"):
    case sym("bcond"):
    case sym("bcond-far"):
    case sym("bl"):
    case sym("ret"):
    case sym("nop"):
    case sym("brk"):
    case sym("dmb-oshld"):
    case sym("dmb-osh"):
    case sym("dmb-ishld"):
    case sym("dmb-ish"):
    case sym("dsb-ish"):
    case sym("dsb-sy"):
    case sym("isb"):
    case sym("yield"):
    case sym("clrex"):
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
    case sym("v-fcvtl-h"):
    case sym("v-fcvtl2-h"):
    case sym("v-fcvtn-h"):
    case sym("v-fcvtn2-h"):
    case sym("cnt-8b"):
    case sym("addv-8b"):
    case sym("v-mov"):
    case sym("v-fcvtl"):
    case sym("v-fcvtl2"):
    case sym("v-sxtl"):
    case sym("v-addp-d"):
    case sym("v-faddp-d"):
    case sym("v-dup-s"):
    case sym("v-dup-d"):
    case sym("v-movi0"):
    case sym("fmov-di"):
    case sym("v-add"):
    case sym("v-sub"):
    case sym("v-mul"):
    case sym("v-mla"):
    case sym("v-smin"):
    case sym("v-smax"):
    case sym("v-cmeq"):
    case sym("v-cmgt"):
    case sym("v-fadd"):
    case sym("v-fsub"):
    case sym("v-fmul"):
    case sym("v-fdiv"):
    case sym("v-fsqrt"):
    case sym("v-fmla"):
    case sym("v-fmls"):
    case sym("v-fcmeq"):
    case sym("v-fcmgt"):
    case sym("v-orr"):
    case sym("v-and"):
    case sym("v-eor"):
    case sym("v-bsl"):
    case sym("v-rev32"):
    case sym("v-sha1c"):
    case sym("v-sha1p"):
    case sym("v-sha1m"):
    case sym("v-sha1su0"):
    case sym("v-sha1h"):
    case sym("v-sha1su1"):
    case sym("v-sha256h"):
    case sym("v-sha256h2"):
    case sym("v-sha256su0"):
    case sym("v-sha256su1"):
    case sym("v-smull-h8"):
    case sym("v-smull2-h8"):
    case sym("v-smull-s4"):
    case sym("v-smull2-s4"):
    case sym("v-addp-s4"):
    case sym("v-saddlp-s4"):
    case sym("v-ushr"):
    case sym("v-usra"):
    case sym("v-addv"):
    case sym("v-sminv"):
    case sym("v-smaxv"):
    case sym("v-dup-elt"):
    {
      return null;
    }
    case sym("mov-rr"):
    case sym("add-i"):
    case sym("sub-i"):
    case sym("add-i12"):
    case sym("sub-i12"):
    case sym("adds-i"):
    case sym("subs-i"):
    case sym("adds-i12"):
    case sym("subs-i12"):
    case sym("add-ext"):
    case sym("sub-ext"):
    {
      return (al_bool((nth(1n, ins) >= 29n)) || al_bool((nth(2n, ins) >= 29n)));
    }
    case sym("cmp-sp"):
    case sym("stp-pre"):
    case sym("ldp-post"):
    {
      return true;
    }
    case sym("ldr-x"):
    case sym("ldur-x"):
    case sym("ldr-w"):
    case sym("ldur-w"):
    case sym("ldrsw-x"):
    case sym("ldursw-x"):
    case sym("ldr-h"):
    case sym("ldur-h"):
    case sym("ldrsh-x"):
    case sym("ldursh-x"):
    case sym("ldr-b"):
    case sym("ldur-b"):
    case sym("ldrsb-x"):
    case sym("ldursb-x"):
    case sym("str-x"):
    case sym("stur-x"):
    case sym("str-w"):
    case sym("stur-w"):
    case sym("str-h"):
    case sym("stur-h"):
    case sym("str-b"):
    case sym("stur-b"):
    case sym("ldar-x"):
    case sym("stlr-x"):
    case sym("ldar-w"):
    case sym("stlr-w"):
    case sym("ldar-h"):
    case sym("stlr-h"):
    case sym("ldar-b"):
    case sym("stlr-b"):
    case sym("ldaxr-x"):
    case sym("ldaxr-w"):
    case sym("ldaxr-h"):
    case sym("ldaxr-b"):
    {
      return (
        al_bool((nth(1n, ins) === 29n)) ||
        (al_bool((nth(1n, ins) === 30n)) || al_bool((nth(2n, ins) >= 29n)))
      );
    }
    case sym("ldr-d"):
    case sym("ldur-d"):
    case sym("ldr-s"):
    case sym("ldur-s"):
    case sym("ldr-q"):
    case sym("ldur-q"):
    case sym("str-d"):
    case sym("stur-d"):
    case sym("str-s"):
    case sym("stur-s"):
    case sym("str-q"):
    case sym("stur-q"):
    {
      return al_bool((nth(2n, ins) >= 29n));
    }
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
    {
      return (
        al_bool((nth(1n, ins) === 29n)) ||
        (
          al_bool((nth(1n, ins) === 30n)) ||
          (al_bool((nth(2n, ins) >= 29n)) || al_bool((nth(3n, ins) >= 29n)))
        )
      );
    }
    case sym("ldr-rd"):
    case sym("ldr-rs"):
    case sym("ldr-rq"):
    case sym("str-rd"):
    case sym("str-rs"):
    case sym("str-rq"):
    {
      return (al_bool((nth(2n, ins) >= 29n)) || al_bool((nth(3n, ins) >= 29n)));
    }
    case sym("stp-off"):
    case sym("ldp-off"):
    case sym("casal-x"):
    case sym("casal-w"):
    case sym("casal-h"):
    case sym("casal-b"):
    case sym("ldaddal-x"):
    case sym("ldaddal-w"):
    case sym("ldaddal-h"):
    case sym("ldaddal-b"):
    case sym("swpal-x"):
    case sym("swpal-w"):
    case sym("swpal-h"):
    case sym("swpal-b"):
    case sym("ldsetal-x"):
    case sym("ldsetal-w"):
    case sym("ldclral-x"):
    case sym("ldclral-w"):
    {
      return (
        al_bool((nth(1n, ins) === 29n)) ||
        (
          al_bool((nth(1n, ins) === 30n)) ||
          (
            al_bool((nth(2n, ins) === 29n)) ||
            (al_bool((nth(2n, ins) === 30n)) || al_bool((nth(3n, ins) >= 29n)))
          )
        )
      );
    }
    case sym("stp-d-off"):
    case sym("ldp-d-off"):
    case sym("stp-q-off"):
    case sym("ldp-q-off"):
    {
      return al_bool((nth(3n, ins) >= 29n));
    }
    case sym("movz"):
    case sym("movk"):
    case sym("movn"):
    case sym("adr-lbl"):
    case sym("adr-lbl-add"):
    case sym("adr-ldr-x"):
    case sym("cset"):
    case sym("cbz"):
    case sym("cbnz"):
    case sym("cbz-far"):
    case sym("cbnz-far"):
    case sym("tbz"):
    case sym("tbnz"):
    case sym("tbz-far"):
    case sym("tbnz-far"):
    case sym("cmp-i"):
    case sym("cmn-i"):
    case sym("cmp-i12"):
    case sym("cmn-i12"):
    case sym("ccmp-i"):
    case sym("tst-bm"):
    case sym("tst-bm0"):
    case sym("br"):
    case sym("blr"):
    case sym("fmov-xd"):
    case sym("fmov-xs"):
    case sym("fcvtzs-xd"):
    case sym("v-umov-b"):
    case sym("v-umov-h"):
    case sym("v-umov-s"):
    case sym("v-umov-d"):
    case sym("v-smov-b"):
    case sym("v-smov-h"):
    case sym("v-smov-s"):
    {
      return (al_bool((nth(1n, ins) === 29n)) || al_bool((nth(1n, ins) === 30n)));
    }
    case sym("mvn-r"):
    case sym("neg-r"):
    case sym("clz"):
    case sym("rbit"):
    case sym("rev"):
    case sym("rev32"):
    case sym("ror-i32"):
    case sym("ror-i64"):
    case sym("and-bm"):
    case sym("and-bm0"):
    case sym("orr-bm"):
    case sym("orr-bm0"):
    case sym("eor-bm"):
    case sym("eor-bm0"):
    case sym("ubfm"):
    case sym("sbfm"):
    case sym("cmp-r"):
    case sym("cmp-r-asr63"):
    case sym("cmp-r-lsl"):
    case sym("cmp-r-lsr"):
    case sym("cmp-r-asr"):
    case sym("tst-r"):
    case sym("tst-r-lsl"):
    case sym("tst-r-lsr"):
    case sym("tst-r-asr"):
    case sym("adr-str-x"):
    {
      return (
        al_bool((nth(1n, ins) === 29n)) ||
        (
          al_bool((nth(1n, ins) === 30n)) ||
          (al_bool((nth(2n, ins) === 29n)) || al_bool((nth(2n, ins) === 30n)))
        )
      );
    }
    case sym("fmov-dx"):
    case sym("fmov-sx"):
    case sym("scvtf-dx"):
    {
      return (al_bool((nth(2n, ins) === 29n)) || al_bool((nth(2n, ins) === 30n)));
    }
    case sym("v-dup-gpr"):
    {
      return (al_bool((nth(3n, ins) === 29n)) || al_bool((nth(3n, ins) === 30n)));
    }
    case sym("add-r"):
    case sym("sub-r"):
    case sym("adds-r"):
    case sym("subs-r"):
    case sym("add-r-lsl"):
    case sym("add-r-lsr"):
    case sym("add-r-asr"):
    case sym("sub-r-lsl"):
    case sym("sub-r-lsr"):
    case sym("sub-r-asr"):
    case sym("and-r"):
    case sym("bic-r"):
    case sym("orr-r"):
    case sym("eor-r"):
    case sym("orn-r"):
    case sym("and-r-lsl"):
    case sym("and-r-lsr"):
    case sym("and-r-asr"):
    case sym("orr-r-lsl"):
    case sym("orr-r-lsr"):
    case sym("orr-r-asr"):
    case sym("eor-r-lsl"):
    case sym("eor-r-lsr"):
    case sym("eor-r-asr"):
    case sym("mul"):
    case sym("smulh"):
    case sym("umulh"):
    case sym("sdiv"):
    case sym("udiv"):
    case sym("udiv32"):
    case sym("lslv"):
    case sym("lsrv"):
    case sym("asrv"):
    case sym("rorv"):
    case sym("rorv32"):
    case sym("csel"):
    case sym("csinc"):
    case sym("csinv"):
    case sym("csneg"):
    case sym("stlxr-x"):
    case sym("stlxr-w"):
    case sym("stlxr-h"):
    case sym("stlxr-b"):
    {
      return (
        al_bool((nth(1n, ins) === 29n)) ||
        (
          al_bool((nth(1n, ins) === 30n)) ||
          (
            al_bool((nth(2n, ins) === 29n)) ||
            (
              al_bool((nth(2n, ins) === 30n)) ||
              (al_bool((nth(3n, ins) === 29n)) || al_bool((nth(3n, ins) === 30n)))
            )
          )
        )
      );
    }
    case sym("madd"):
    case sym("msub"):
    {
      return (
        al_bool((nth(1n, ins) === 29n)) ||
        (
          al_bool((nth(1n, ins) === 30n)) ||
          (
            al_bool((nth(2n, ins) === 29n)) ||
            (
              al_bool((nth(2n, ins) === 30n)) ||
              (
                al_bool((nth(3n, ins) === 29n)) ||
                (
                  al_bool((nth(3n, ins) === 30n)) ||
                  (al_bool((nth(4n, ins) === 29n)) || al_bool((nth(4n, ins) === 30n)))
                )
              )
            )
          )
        )
      );
    }
    default:
    {
      return true;
    }
  }
}

/** Advance past optional canonical `sub sp` instructions `(sub-i|sub-i12 31 31 _)` right after `(mov-rr 29 31)`. */
export function xaBeA64RcsSkipSubsp(xs: unknown): unknown {
  if ((pairp(xs) &&
    al_eq(head(head(xs)), sym("sub-i12")) &&
    al_equal(nth(1n, head(xs)), 31n) &&
    al_equal(nth(2n, head(xs)), 31n))) {
    const r1 = tail(xs);
    if ((pairp(r1) &&
      al_eq(head(head(r1)), sym("sub-i")) &&
      al_equal(nth(1n, head(r1)), 31n) &&
      al_equal(nth(2n, head(r1)), 31n))) {
      return tail(r1);
    } else {
      return r1;
    }
  } else if ((pairp(xs) &&
    al_eq(head(head(xs)), sym("sub-i")) &&
    al_equal(nth(1n, head(xs)), 31n) &&
    al_equal(nth(2n, head(xs)), 31n))) {
    return tail(xs);
  } else {
    return xs;
  }
}

/** Check whether an uncounted leaf IR list uses `x29`/`x30`/`sp` ONLY in canonical prologue/epilogue and entry stack guard. */
export function xaBeA64RcsCanStripFrameP(xs: unknown, seenPro: unknown): unknown {
  if ((xs === null)) {
    return seenPro;
  } else {
    const ins = head(xs);
    if (((!al_truthy(seenPro)) && al_truthy(xaBeA64Tier2InP(xs)))) {
      return null;
    } else if (al_equal(ins, [sym("cmp-sp"), 31n, 16n])) {
      return xaBeA64RcsCanStripFrameP(tail(xs), seenPro);
    } else if (((!al_truthy(seenPro)) &&
      al_equal(ins, [sym("stp-pre"), 29n, 30n, 31n, -2n]) &&
      pairp(tail(xs)) &&
      al_equal(nth(1n, xs), [sym("mov-rr"), 29n, 31n]))) {
      const afterSp = xaBeA64RcsSkipSubsp(tail(tail(xs)));
      if ((pairp(afterSp) && al_equal(head(afterSp), [sym("stur-x"), 31n, 29n, -8n]))) {
        return xaBeA64RcsCanStripFrameP(tail(afterSp), true);
      } else {
        return null;
      }
    } else if ((al_truthy(seenPro) &&
      al_equal(ins, [sym("mov-rr"), 31n, 29n]) &&
      pairp(tail(xs)) &&
      al_equal(nth(1n, xs), [sym("ldp-post"), 29n, 30n, 31n, 2n]))) {
      return xaBeA64RcsCanStripFrameP(tail(tail(xs)), true);
    } else if (al_truthy(xaBeA64RcsUsesFpSpLrP(ins))) {
      return null;
    } else {
      return xaBeA64RcsCanStripFrameP(tail(xs), seenPro);
    }
  }
}

/** Strip canonical uncounted prologue/epilogues, adding minimal `(stp-pre 29 30 31 -2) (mov-rr 29 31)` before any cold trap `bl`. */
export function xaBeA64RcsStripFrame(xs: unknown, seenPro: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return reverse(acc);
  } else {
    const ins = head(xs);
    if (((!al_truthy(seenPro)) &&
      al_equal(ins, [sym("stp-pre"), 29n, 30n, 31n, -2n]) &&
      pairp(tail(xs)) &&
      al_equal(nth(1n, xs), [sym("mov-rr"), 29n, 31n]))) {
      const afterSp = xaBeA64RcsSkipSubsp(tail(tail(xs)));
      return xaBeA64RcsStripFrame(tail(afterSp), true, acc);
    } else if ((al_truthy(seenPro) &&
      al_equal(ins, [sym("mov-rr"), 31n, 29n]) &&
      pairp(tail(xs)) &&
      al_equal(nth(1n, xs), [sym("ldp-post"), 29n, 30n, 31n, 2n]))) {
      return xaBeA64RcsStripFrame(tail(tail(xs)), true, acc);
    } else if (al_eq(head(ins), sym("bl"))) {
      return xaBeA64RcsStripFrame(tail(xs), seenPro, cons(ins, cons([sym("mov-rr"), 29n, 31n], cons([sym("stp-pre"), 29n, 30n, 31n, -2n], acc))));
    } else {
      return xaBeA64RcsStripFrame(tail(xs), seenPro, cons(ins, acc));
    }
  }
}

/**
 * Post-liveness AArch64 callee-saved GPR remapper (`x19..x25` in uncounted frames, `x23..x25` raw saves in counted frames):
 * remaps non-interfering callee-saved GPRs into free caller-saved `x9..x15`/`x8..x0`, drops their saves/restores,
 * and recovers a 100% frameless leaf when all callee saves, calls, and frame accesses are eliminated.
 * When `raw-mv-p` is true, keeps `x1..x7` interfering with `(ret)` even after `(str-x 31 28 224)`.
 */
export function xaBeA64RemapCalleeSavedEx(ir: unknown, fr: unknown, cloSelfVids: unknown, hasFpGetP: unknown, callUseM: unknown, rawMvP: unknown): unknown {
  if (((ir === null) ||
    al_truthy(xaBeA64FrFramelessP(fr)) ||
    (!(xaBeA64FrProfFid(fr) === null)) ||
    al_truthy(xaBeA64FrHasSimd(fr)) ||
    (xaBeA64FrAllocaBase(fr) < 0n) ||
    al_truthy(hasFpGetP))) {
    return ir;
  } else {
    const countedP = xaBeA64FrCountedP(fr);
    const cands = (
      al_truthy(countedP)
        ? xaBeA64FrSavedRawsave(fr)
        : xaAppendFast(xaBeA64FrSavedRawOffs(fr), xaBeA64FrSavedRawsave(fr))
    );
    if ((cands === null)) {
      return ir;
    } else {
      const sb = xaBeA64RcsBuildSaved(cands, null, new Map(), 0n);
      const csList = nth(0n, sb);
      const csOffM = nth(1n, sb);
      const csMask = nth(2n, sb);
      if ((csList === null)) {
        return ir;
      } else {
        const chk = xaBeA64RcsCheck(ir, csOffM, null);
        if ((!al_truthy(head(chk)))) {
          return ir;
        } else {
          const hasCall = tail(chk);
          const irM = xaBeA64RcsMaskSr(ir, csOffM, null);
          const sp = xaBeA64RcsSplitBlksEx(irM, 0n, null, null, null, 0n, 0n, csMask, callUseM, rawMvP, new Map(), null);
          const revBlks = head(sp);
          const lblM = tail(sp);
          if ((revBlks === null)) {
            return ir;
          } else {
            const linM = xaBeA64RcsLiveSolve(revBlks, lblM, new Map(), csMask, callUseM, 12n);
            if ((linM === null)) {
              return ir;
            } else {
              const entryIn0 = (linM.get(0n) ?? null);
              const entryIn = (((entryIn0 === null) ? 0n : entryIn0) | (pairp(cloSelfVids) ? 512n : 0n));
              const initI = xaBeA64RcsBanEntryLive(csList, entryIn, new Map());
              const i0 = xaBeA64RcsInterfBlks(revBlks, lblM, linM, csList, csMask, callUseM, initI);
              const asgn = xaBeA64RcsAssign(csList, i0, (pairp(cloSelfVids) ? 512n : 0n), new Map(), new Map());
              const remapM = head(asgn);
              const dropOffM = tail(asgn);
              if ((al_len(remapM) === 0n)) {
                return ir;
              } else {
                const irRw = xaBeA64RcsRewrite(ir, remapM, dropOffM, null);
                if (((!al_truthy(countedP)) &&
                  (xaBeA64FrSavedFpsave(fr) === null) &&
                  (!al_truthy(hasCall)) &&
                  (al_len(dropOffM) === xaListLen(csList)) &&
                  al_truthy(xaBeA64RcsCanStripFrameP(irRw, null)))) {
                  return xaBeA64RcsStripFrame(irRw, null, null);
                } else {
                  return irRw;
                }
              }
            }
          }
        }
      }
    }
  }
}

/** Legacy wrapper for `xa-be-a64-remap-callee-saved-ex` (`raw-mv-p = nil`). */
export function xaBeA64RemapCalleeSaved(ir: unknown, fr: unknown, cloSelfVids: unknown, hasFpGetP: unknown, callUseM: unknown): unknown {
  return xaBeA64RemapCalleeSavedEx(ir, fr, cloSelfVids, hasFpGetP, callUseM, null);
}

/** Recognize a v31 pair store used only immediately after the canonical prologue's nil broadcast. */
export function xaBeA64SwNilQuadP(ins: unknown): unknown {
  return (
    al_eq(head(ins), sym("stp-q-off")) &&
    (
      al_equal(nth(1n, ins), 31n) &&
      (al_equal(nth(2n, ins), 31n) && (al_equal(nth(3n, ins), 29n) && al_bool((nth(4n, ins) < 0n))))
    )
  );
}

/**
 * Verify a contiguous `(movk 16 ...)` tail terminates in a prologue `[x29, #-off]` store of `x16`.
 * Verify that a prologue `movz`/`movk x16` (or `movz x17, #7`) feeds an immediate frame store or vector nil broadcast.
 */
export function xaBeA64SwX16ProStoreP(xs: unknown): unknown {
  if ((xs === null)) {
    return null;
  } else {
    const nx = head(xs);
    const nop = head(nx);
    if ((al_eq(nop, sym("movk")) && al_equal(nth(1n, nx), 16n))) {
      return xaBeA64SwX16ProStoreP(tail(xs));
    } else if ((al_eq(nop, sym("movz")) &&
      al_equal(nth(1n, nx), 17n) &&
      al_equal(nth(2n, nx), 7n) &&
      al_equal(nth(3n, nx), 0n))) {
      return xaBeA64SwX16ProStoreP(tail(xs));
    } else if ((al_eq(nop, sym("stur-x")) &&
      (al_equal(nth(1n, nx), 16n) || al_equal(nth(1n, nx), 17n)) &&
      al_equal(nth(2n, nx), 29n) &&
      (nth(3n, nx) < 0n))) {
      return true;
    } else if ((al_eq(nop, sym("stp-off")) &&
      al_equal(nth(3n, nx), 29n) &&
      (nth(4n, nx) < 0n) &&
      (al_equal(nth(1n, nx), 16n) ||
        al_equal(nth(2n, nx), 16n) ||
        al_equal(nth(1n, nx), 17n) ||
        al_equal(nth(2n, nx), 17n)))) {
      return true;
    } else if (((al_equal(nx, [sym("v-dup-gpr"), sym("d2"), 31n, 16n]) ||
        al_equal(nx, [sym("v-dup-gpr"), sym("d2"), 31n, 17n])) &&
      pairp(tail(xs)) &&
      al_truthy(xaBeA64SwNilQuadP(nth(1n, xs))))) {
      return true;
    } else {
      return null;
    }
  }
}

/** Absorb a contiguous run of vector nil stores into the same prologue as its broadcast. */
export function xaBeA64SwTakeNilQuads(xs: unknown, acc: unknown): unknown {
  if ((pairp(xs) && al_truthy(xaBeA64SwNilQuadP(head(xs))))) {
    return xaBeA64SwTakeNilQuads(tail(xs), cons(head(xs), acc));
  } else {
    return cons(acc, xs);
  }
}

/**
 * Split a framed AArch64 function into `(list pre-pro pro rest spill-m)` for early-exit prologue shrink-wrapping,
 * absorbing canonical `stp/mov x29, sp/sub sp/header/callee saves/nil inits` and up to 4 initial entry-param spills.
 */
export function xaBeA64SwSplitPro(xs: unknown, phase: unknown, preAcc: unknown, proAcc: unknown, seenHdr: unknown, proHas16: unknown, nsp: unknown, spillM: unknown): unknown {
  if ((xs === null)) {
    return null;
  } else {
    const ins = head(xs);
    const op = head(ins);
    switch (phase) {
      case 0n:
      {
        if ((al_eq(op, sym("lbl")) ||
          al_equal(ins, [sym("ldr-x"), 16n, 28n, 504n]) ||
          al_equal(ins, [sym("cmp-sp"), 31n, 16n]) ||
          al_equal(ins, [sym("bcond"), "ls", "rt_sb_stack_err"]))) {
          return xaBeA64SwSplitPro(tail(xs), 0n, cons(ins, preAcc), proAcc, seenHdr, null, nsp, spillM);
        } else if (al_equal(ins, [sym("stp-pre"), 29n, 30n, 31n, -2n])) {
          return xaBeA64SwSplitPro(tail(xs), 1n, preAcc, cons(ins, proAcc), seenHdr, null, nsp, spillM);
        } else {
          return null;
        }
      }
      case 1n:
      {
        if (al_equal(ins, [sym("mov-rr"), 29n, 31n])) {
          return xaBeA64SwSplitPro(tail(xs), 2n, preAcc, cons(ins, proAcc), seenHdr, null, nsp, spillM);
        } else {
          return null;
        }
      }
      case 2n:
      {
        if ((al_eq(op, sym("sub-i")) && al_equal(nth(1n, ins), 31n) && al_equal(nth(2n, ins), 31n))) {
          return xaBeA64SwSplitPro(tail(xs), 3n, preAcc, cons(ins, proAcc), seenHdr, null, nsp, spillM);
        } else if ((al_eq(op, sym("sub-i12")) && al_equal(nth(1n, ins), 31n) && al_equal(nth(2n, ins), 31n))) {
          const r1 = tail(xs);
          if ((pairp(r1) &&
            al_eq(head(head(r1)), sym("sub-i")) &&
            al_equal(nth(1n, head(r1)), 31n) &&
            al_equal(nth(2n, head(r1)), 31n))) {
            return xaBeA64SwSplitPro(tail(r1), 3n, preAcc, cons(head(r1), cons(ins, proAcc)), seenHdr, null, nsp, spillM);
          } else {
            return xaBeA64SwSplitPro(r1, 3n, preAcc, cons(ins, proAcc), seenHdr, null, nsp, spillM);
          }
        } else if ((al_eq(op, sym("movz")) &&
          al_equal(nth(1n, ins), 16n) &&
          pairp(tail(xs)) &&
          al_equal(head(tail(xs)), [sym("sub-ext"), 31n, 31n, 16n]))) {
          return xaBeA64SwSplitPro(tail(tail(xs)), 3n, preAcc, cons(head(tail(xs)), cons(ins, proAcc)), seenHdr, true, nsp, spillM);
        } else {
          return xaBeA64SwSplitPro(xs, 3n, preAcc, proAcc, seenHdr, null, nsp, spillM);
        }
      }
      case 3n:
      {
        if ((al_eq(op, sym("stur-x")) &&
          al_equal(nth(2n, ins), 29n) &&
          (nth(3n, ins) < 0n) &&
          al_truthy((() => {
            const r = nth(1n, ins);
            return (
              (r === 31n)
                ? true
                : al_or(
                  (al_truthy(proHas16) ? (al_bool((r === 16n)) || al_bool((r === 17n))) : null),
                  () => (al_bool((r >= 19n)) && al_bool((r <= 25n)))
                )
            );
          })()))) {
          return xaBeA64SwSplitPro(tail(xs), 3n, preAcc, cons(ins, proAcc), (al_truthy(seenHdr) ? seenHdr : al_equal(nth(3n, ins), -8n)), proHas16, nsp, spillM);
        } else if ((al_eq(op, sym("stp-off")) &&
          al_equal(nth(3n, ins), 29n) &&
          (nth(4n, ins) < 0n) &&
          al_truthy((() => {
            const r1 = nth(1n, ins);
            const r2 = nth(2n, ins);
            return (
              al_truthy((
                (r1 === 31n)
                  ? true
                  : al_or(
                    (al_truthy(proHas16) ? (al_bool((r1 === 16n)) || al_bool((r1 === 17n))) : null),
                    () => (al_bool((r1 >= 19n)) && al_bool((r1 <= 25n)))
                  )
              ))
                ? (
                  (r2 === 31n)
                    ? true
                    : al_or(
                      (al_truthy(proHas16) ? (al_bool((r2 === 16n)) || al_bool((r2 === 17n))) : null),
                      () => (al_bool((r2 >= 19n)) && al_bool((r2 <= 25n)))
                    )
                )
                : null
            );
          })()))) {
          return xaBeA64SwSplitPro(tail(xs), 3n, preAcc, cons(ins, proAcc), (al_truthy(seenHdr) ? seenHdr : al_equal(nth(4n, ins), -2n)), proHas16, nsp, spillM);
        } else if ((al_eq(op, sym("stur-d")) &&
          al_equal(nth(2n, ins), 29n) &&
          (nth(3n, ins) < 0n) &&
          (nth(1n, ins) >= 8n) &&
          (nth(1n, ins) <= 15n))) {
          return xaBeA64SwSplitPro(tail(xs), 3n, preAcc, cons(ins, proAcc), seenHdr, proHas16, nsp, spillM);
        } else if ((al_eq(op, sym("stp-d-off")) &&
          al_equal(nth(3n, ins), 29n) &&
          (nth(4n, ins) < 0n) &&
          (nth(1n, ins) >= 8n) &&
          (nth(1n, ins) <= 15n) &&
          (nth(2n, ins) >= 8n) &&
          (nth(2n, ins) <= 15n))) {
          return xaBeA64SwSplitPro(tail(xs), 3n, preAcc, cons(ins, proAcc), seenHdr, proHas16, nsp, spillM);
        } else if ((al_truthy(seenHdr) &&
          al_truthy(proHas16) &&
          (al_equal(ins, [sym("v-dup-gpr"), sym("d2"), 31n, 16n]) ||
            al_equal(ins, [sym("v-dup-gpr"), sym("d2"), 31n, 17n])) &&
          pairp(tail(xs)) &&
          al_truthy(xaBeA64SwNilQuadP(nth(1n, xs))))) {
          const run = xaBeA64SwTakeNilQuads(tail(xs), cons(ins, proAcc));
          return xaBeA64SwSplitPro(tail(run), 3n, preAcc, head(run), seenHdr, proHas16, nsp, spillM);
        } else if ((((al_equal(nth(1n, ins), 16n) &&
              (al_eq(op, sym("movz")) ||
                (al_eq(op, sym("movk")) &&
                  pairp(proAcc) &&
                  (al_eq(head(head(proAcc)), sym("movz")) || al_eq(head(head(proAcc)), sym("movk"))) &&
                  al_equal(nth(1n, head(proAcc)), 16n)))) ||
            ((!al_truthy(seenHdr)) &&
              al_truthy(proHas16) &&
              al_eq(op, sym("movz")) &&
              al_equal(nth(1n, ins), 17n) &&
              al_equal(nth(2n, ins), 7n) &&
              al_equal(nth(3n, ins), 0n))) &&
          al_truthy(xaBeA64SwX16ProStoreP(tail(xs))))) {
          return xaBeA64SwSplitPro(tail(xs), 3n, preAcc, cons(ins, proAcc), seenHdr, true, nsp, spillM);
        } else if (al_truthy(seenHdr)) {
          return xaBeA64SwSplitPro(xs, 4n, preAcc, proAcc, seenHdr, proHas16, nsp, spillM);
        } else {
          return null;
        }
      }
      case 4n:
      {
        if (((nsp < 4n) &&
          al_eq(op, sym("stur-x")) &&
          al_equal(nth(2n, ins), 29n) &&
          (nth(3n, ins) < -8n) &&
          (nth(1n, ins) >= 0n) &&
          (nth(1n, ins) <= 8n))) {
          return xaBeA64SwSplitPro(tail(xs), 4n, preAcc, cons(ins, proAcc), seenHdr, proHas16, al_wrap((nsp + 1n)), (spillM | al_wrap((1n << (nth(1n, ins) & 63n)))));
        } else {
          return [reverse(preAcc), reverse(proAcc), xs, spillM];
        }
      }
      default:
      {
        return null;
      }
    }
  }
}

/**
 * Return `(cons rmask wmask)` for a pure GPR/load/cmp instruction safe to hoist before prologue or run in an exit stub,
 * else nil (rejecting calls, stores, branches, labels, FP ops, and any `x29`/`x30`/`sp` use).
 */
export function xaBeA64SwPureInfo(ins: unknown): unknown {
  if (al_truthy(xaBeA64RcsUsesFpSpLrP(ins))) {
    return null;
  } else {
    const op = head(ins);
    switch (op) {
      case sym("movz"):
      case sym("movn"):
      case sym("cset"):
      case sym("adr-ldr-x"):
      {
        return cons(0n, xaBeA64PeepGbit(nth(1n, ins)));
      }
      case sym("adr-lbl"):
      case sym("adr-lbl-add"):
      {
        if (al_truthy(xaBeA64PeepLocalLblP(nth(2n, ins)))) {
          return null;
        } else {
          return cons(0n, xaBeA64PeepGbit(nth(1n, ins)));
        }
      }
      case sym("movk"):
      {
        const b = xaBeA64PeepGbit(nth(1n, ins));
        return cons(b, b);
      }
      case sym("mov-rr"):
      case sym("mvn-r"):
      case sym("neg-r"):
      case sym("clz"):
      case sym("rbit"):
      case sym("rev"):
      case sym("rev32"):
      case sym("ror-i32"):
      case sym("ror-i64"):
      case sym("add-i"):
      case sym("sub-i"):
      case sym("add-i12"):
      case sym("sub-i12"):
      case sym("adds-i"):
      case sym("subs-i"):
      case sym("adds-i12"):
      case sym("subs-i12"):
      case sym("and-bm"):
      case sym("and-bm0"):
      case sym("orr-bm"):
      case sym("orr-bm0"):
      case sym("eor-bm"):
      case sym("eor-bm0"):
      case sym("ubfm"):
      case sym("sbfm"):
      case sym("ldr-x"):
      case sym("ldur-x"):
      case sym("ldr-w"):
      case sym("ldur-w"):
      case sym("ldrsw-x"):
      case sym("ldursw-x"):
      case sym("ldr-h"):
      case sym("ldur-h"):
      case sym("ldrsh-x"):
      case sym("ldursh-x"):
      case sym("ldr-b"):
      case sym("ldur-b"):
      case sym("ldrsb-x"):
      case sym("ldursb-x"):
      {
        return cons(xaBeA64PeepGbit(nth(2n, ins)), xaBeA64PeepGbit(nth(1n, ins)));
      }
      case sym("add-r"):
      case sym("sub-r"):
      case sym("adds-r"):
      case sym("subs-r"):
      case sym("add-r-lsl"):
      case sym("add-r-lsr"):
      case sym("add-r-asr"):
      case sym("sub-r-lsl"):
      case sym("sub-r-lsr"):
      case sym("sub-r-asr"):
      case sym("and-r"):
      case sym("bic-r"):
      case sym("orr-r"):
      case sym("eor-r"):
      case sym("orn-r"):
      case sym("and-r-lsl"):
      case sym("and-r-lsr"):
      case sym("and-r-asr"):
      case sym("orr-r-lsl"):
      case sym("orr-r-lsr"):
      case sym("orr-r-asr"):
      case sym("eor-r-lsl"):
      case sym("eor-r-lsr"):
      case sym("eor-r-asr"):
      case sym("mul"):
      case sym("smulh"):
      case sym("umulh"):
      case sym("lslv"):
      case sym("lsrv"):
      case sym("asrv"):
      case sym("rorv"):
      case sym("rorv32"):
      case sym("csel"):
      case sym("csinc"):
      case sym("csinv"):
      case sym("csneg"):
      case sym("ldr-rx"):
      case sym("ldr-rw"):
      case sym("ldrsw-rx"):
      case sym("ldr-rh"):
      case sym("ldrsh-rx"):
      case sym("ldr-rb"):
      case sym("ldrsb-rx"):
      {
        return cons((xaBeA64PeepGbit(nth(2n, ins)) | xaBeA64PeepGbit(nth(3n, ins))), xaBeA64PeepGbit(nth(1n, ins)));
      }
      case sym("madd"):
      case sym("msub"):
      {
        return cons(
          (xaBeA64PeepGbit(nth(2n, ins)) | (xaBeA64PeepGbit(nth(3n, ins)) | xaBeA64PeepGbit(nth(4n, ins)))),
          xaBeA64PeepGbit(nth(1n, ins))
        );
      }
      case sym("cmp-i"):
      case sym("cmn-i"):
      case sym("cmp-i12"):
      case sym("cmn-i12"):
      case sym("ccmp-i"):
      case sym("tst-bm"):
      case sym("tst-bm0"):
      {
        return cons(xaBeA64PeepGbit(nth(1n, ins)), 0n);
      }
      case sym("cmp-r"):
      case sym("cmp-r-asr63"):
      case sym("cmp-r-lsl"):
      case sym("cmp-r-lsr"):
      case sym("cmp-r-asr"):
      case sym("tst-r"):
      case sym("tst-r-lsl"):
      case sym("tst-r-lsr"):
      case sym("tst-r-asr"):
      {
        return cons((xaBeA64PeepGbit(nth(1n, ins)) | xaBeA64PeepGbit(nth(2n, ins))), 0n);
      }
      case sym("ldp-off"):
      {
        return cons(xaBeA64PeepGbit(nth(3n, ins)), (xaBeA64PeepGbit(nth(1n, ins)) | xaBeA64PeepGbit(nth(2n, ins))));
      }
      default:
      {
        return null;
      }
    }
  }
}

/** Return true for integer local labels or in-function jump-table target labels (`xjtb_*`). */
export function xaBeA64SwInFnLblP(l: unknown): unknown {
  return al_or(
    xaBeA64PeepLocalLblP(l),
    () => (stringp(l) && (al_bool((al_len(l) >= 5n)) && al_equal(al_sub(l, 0n, 5n), "xjtb_")))
  );
}

/** Extract `(list op read-reg tgt)` for an in-function conditional branch (`bcond`/`cbz`/`cbnz`/`tbz`/`tbnz`), else nil. */
export function xaBeA64SwBrInfo(ins: unknown): unknown {
  const op = head(ins);
  switch (op) {
    case sym("bcond"):
    {
      const t1 = nth(2n, ins);
      if (al_truthy(xaBeA64SwInFnLblP(t1))) {
        return [op, -1n, t1];
      } else {
        return null;
      }
    }
    case sym("cbz"):
    case sym("cbnz"):
    {
      const r = nth(1n, ins);
      const t1 = nth(2n, ins);
      if (((r >= 0n) && (r < 29n) && al_truthy(xaBeA64SwInFnLblP(t1)))) {
        return [op, r, t1];
      } else {
        return null;
      }
    }
    case sym("tbz"):
    case sym("tbnz"):
    {
      const r = nth(1n, ins);
      const t1 = nth(3n, ins);
      if (((r >= 0n) && (r < 29n) && al_truthy(xaBeA64SwInFnLblP(t1)))) {
        return [op, r, t1];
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

/** Map source GPR `r` through active shrink-wrap rename map `ren-m`, falling back to `cs-copy-m`, else unchanged. */
export function xaBeA64SwMapSrc(r: unknown, csCopyM: unknown, renM: unknown): unknown {
  if (((!(renM === null)) && renM.has(r))) {
    return (renM.get(r) ?? null);
  } else if (((!(csCopyM === null)) && csCopyM.has(r))) {
    return (csCopyM.get(r) ?? null);
  } else {
    return r;
  }
}

/**
 * Substitute source GPRs in a pure or conditional-branch instruction via `(cs-copy-m, ren-m)` and optionally override
 * its destination GPR with `dst-ov` (`>= 0`). Returns `'drop` for a no-op `mov-rr d d`.
 */
export function xaBeA64SwSubstR6(ins: unknown, csCopyM: unknown, renM: unknown, dstOv: unknown): unknown {
  const op = head(ins);
  switch (op) {
    case sym("movz"):
    case sym("movn"):
    case sym("cset"):
    case sym("adr-ldr-x"):
    case sym("adr-lbl"):
    case sym("adr-lbl-add"):
    {
      if ((dstOv >= 0n)) {
        return cons(op, cons(dstOv, tail(tail(ins))));
      } else {
        return ins;
      }
    }
    case sym("mov-rr"):
    {
      const d = ((dstOv >= 0n) ? dstOv : nth(1n, ins));
      const s = xaBeA64SwMapSrc(nth(2n, ins), csCopyM, renM);
      if ((d === s)) {
        return sym("drop");
      } else {
        return [sym("mov-rr"), d, s];
      }
    }
    case sym("mvn-r"):
    case sym("neg-r"):
    case sym("clz"):
    case sym("rbit"):
    case sym("rev"):
    case sym("rev32"):
    case sym("ror-i32"):
    case sym("ror-i64"):
    case sym("add-i"):
    case sym("sub-i"):
    case sym("add-i12"):
    case sym("sub-i12"):
    case sym("adds-i"):
    case sym("subs-i"):
    case sym("adds-i12"):
    case sym("subs-i12"):
    case sym("and-bm"):
    case sym("and-bm0"):
    case sym("orr-bm"):
    case sym("orr-bm0"):
    case sym("eor-bm"):
    case sym("eor-bm0"):
    case sym("ubfm"):
    case sym("sbfm"):
    case sym("ldr-x"):
    case sym("ldur-x"):
    case sym("ldr-w"):
    case sym("ldur-w"):
    case sym("ldrsw-x"):
    case sym("ldursw-x"):
    case sym("ldr-h"):
    case sym("ldur-h"):
    case sym("ldrsh-x"):
    case sym("ldursh-x"):
    case sym("ldr-b"):
    case sym("ldur-b"):
    case sym("ldrsb-x"):
    case sym("ldursb-x"):
    {
      return cons(
        op,
        cons(
          ((dstOv >= 0n) ? dstOv : nth(1n, ins)),
          cons(xaBeA64SwMapSrc(nth(2n, ins), csCopyM, renM), tail(tail(tail(ins))))
        )
      );
    }
    case sym("add-r"):
    case sym("sub-r"):
    case sym("adds-r"):
    case sym("subs-r"):
    case sym("add-r-lsl"):
    case sym("add-r-lsr"):
    case sym("add-r-asr"):
    case sym("sub-r-lsl"):
    case sym("sub-r-lsr"):
    case sym("sub-r-asr"):
    case sym("and-r"):
    case sym("bic-r"):
    case sym("orr-r"):
    case sym("eor-r"):
    case sym("orn-r"):
    case sym("and-r-lsl"):
    case sym("and-r-lsr"):
    case sym("and-r-asr"):
    case sym("orr-r-lsl"):
    case sym("orr-r-lsr"):
    case sym("orr-r-asr"):
    case sym("eor-r-lsl"):
    case sym("eor-r-lsr"):
    case sym("eor-r-asr"):
    case sym("mul"):
    case sym("smulh"):
    case sym("umulh"):
    case sym("lslv"):
    case sym("lsrv"):
    case sym("asrv"):
    case sym("rorv"):
    case sym("rorv32"):
    case sym("csel"):
    case sym("csinc"):
    case sym("csinv"):
    case sym("csneg"):
    case sym("ldr-rx"):
    case sym("ldr-rw"):
    case sym("ldrsw-rx"):
    case sym("ldr-rh"):
    case sym("ldrsh-rx"):
    case sym("ldr-rb"):
    case sym("ldrsb-rx"):
    {
      return cons(
        op,
        cons(
          ((dstOv >= 0n) ? dstOv : nth(1n, ins)),
          cons(
            xaBeA64SwMapSrc(nth(2n, ins), csCopyM, renM),
            cons(xaBeA64SwMapSrc(nth(3n, ins), csCopyM, renM), tail(tail(tail(tail(ins)))))
          )
        )
      );
    }
    case sym("madd"):
    case sym("msub"):
    {
      return [
        op,
        ((dstOv >= 0n) ? dstOv : nth(1n, ins)),
        xaBeA64SwMapSrc(nth(2n, ins), csCopyM, renM),
        xaBeA64SwMapSrc(nth(3n, ins), csCopyM, renM),
        xaBeA64SwMapSrc(nth(4n, ins), csCopyM, renM)
      ];
    }
    case sym("cmp-i"):
    case sym("cmn-i"):
    case sym("cmp-i12"):
    case sym("cmn-i12"):
    case sym("ccmp-i"):
    case sym("tst-bm"):
    case sym("tst-bm0"):
    case sym("cbz"):
    case sym("cbnz"):
    case sym("tbz"):
    case sym("tbnz"):
    {
      return cons(op, cons(xaBeA64SwMapSrc(nth(1n, ins), csCopyM, renM), tail(tail(ins))));
    }
    case sym("cmp-r"):
    case sym("cmp-r-asr63"):
    case sym("cmp-r-lsl"):
    case sym("cmp-r-lsr"):
    case sym("cmp-r-asr"):
    case sym("tst-r"):
    case sym("tst-r-lsl"):
    case sym("tst-r-lsr"):
    case sym("tst-r-asr"):
    {
      return cons(
        op,
        cons(
          xaBeA64SwMapSrc(nth(1n, ins), csCopyM, renM),
          cons(xaBeA64SwMapSrc(nth(2n, ins), csCopyM, renM), tail(tail(tail(ins))))
        )
      );
    }
    case sym("ldp-off"):
    {
      return [
        sym("ldp-off"),
        nth(1n, ins),
        nth(2n, ins),
        xaBeA64SwMapSrc(nth(3n, ins), csCopyM, renM),
        nth(4n, ins)
      ];
    }
    default:
    {
      return ins;
    }
  }
}

/** Check that every bit set in `rmask` within `x19..x25` (`66584576`) has a mapping in `cs-copy-m` or `ren-m`. */
export function xaBeA64SwCsReadsOkR6(rmask: unknown, csCopyM: unknown, renM: unknown, r: unknown): unknown {
  if ((r > 25n)) {
    return true;
  } else if (((!((rmask & al_wrap((1n << (r & 63n)))) === 0n)) &&
    (!csCopyM.has(r)) &&
    ((renM === null) || (!renM.has(r))))) {
    return null;
  } else {
    return xaBeA64SwCsReadsOkR6(rmask, csCopyM, renM, al_wrap((r + 1n)));
  }
}

/** Check that every bit set in `rmask` within `x19..x25` (`66584576`) has a sunk copy in `cs-copy-m`. */
export function xaBeA64SwCsReadsOkP(rmask: unknown, csCopyM: unknown, r: unknown): unknown {
  return xaBeA64SwCsReadsOkR6(rmask, csCopyM, null, r);
}

/** Pick the first free guaranteed-dead entry scratch GPR from `pool` (`10..15, 8`) not set in `used-m`. */
export function xaBeA64SwPickRen(pool: unknown, usedM: unknown): unknown {
  if ((pool === null)) {
    return -1n;
  } else if (((usedM & al_wrap((1n << (head(pool) & 63n)))) === 0n)) {
    return head(pool);
  } else {
    return xaBeA64SwPickRen(tail(pool), usedM);
  }
}

/** Build `(mov-rr orig-d temp-r)` restore moves for every renamed entry in `ren-m` (for framed transitions after `sunk-movs`). */
export function xaBeA64SwRenRestores(ks: unknown, renM: unknown, acc: unknown): unknown {
  if ((ks === null)) {
    return reverse(acc);
  } else {
    const d = head(ks);
    return xaBeA64SwRenRestores(tail(ks), renM, cons([sym("mov-rr"), d, (renM.get(d) ?? null)], acc));
  }
}

/** Normalize a shrink-wrap `def1617` state (`nil` -> 0, `t` -> 1, or 2-bit mask `0..3`: bit 0 = `x16`, bit 1 = `x17`). */
// local
function xaBeA64SwD1617(d: unknown): unknown {
  if (numberp(d)) {
    return d;
  } else if ((d === null)) {
    return 0n;
  } else {
    return 1n;
  }
}

/** Check whether an instruction with read mask `rm` reads `x16` or `x17` before it has been defined in `d1617`. */
// local
function xaBeA64SwRaw1617P(rm: unknown, d1617: unknown): unknown {
  const dm = xaBeA64SwD1617(d1617);
  return (
    (al_bool(((dm & 1n) === 0n)) && al_bool((!((rm & 65536n) === 0n)))) ||
    (al_bool(((dm & 2n) === 0n)) && al_bool((!((rm & 131072n) === 0n))))
  );
}

/** Check whether branch read register `rr` reads `x16` or `x17` before it has been defined in `d1617`. */
// local
function xaBeA64SwBrRaw1617P(rr: unknown, d1617: unknown): unknown {
  const dm = xaBeA64SwD1617(d1617);
  return (
    (al_bool(((dm & 1n) === 0n)) && al_bool((rr === 16n))) ||
    (al_bool(((dm & 2n) === 0n)) && al_bool((rr === 17n)))
  );
}

/** Advance 2-bit `def1617` mask after a pure instruction reading `rm` and writing `wm`. */
// local
function xaBeA64SwNextD1617(d1617: unknown, rm: unknown, wm: unknown): unknown {
  const dm = xaBeA64SwD1617(d1617);
  const b16 = ((((rm & 65536n) === 0n) && (!((wm & 65536n) === 0n))) ? 1n : 0n);
  const b17 = ((((rm & 131072n) === 0n) && (!((wm & 131072n) === 0n))) ? 2n : 0n);
  return (dm | (b16 | b17));
}

/**
 * Fast O(1) prefix scan collecting candidate local early-exit branch targets (including across renamable pure ops
 * and at most one post-branch join label), stopping on any `pro -> pfx` RAW read of `x16` or `x17`.
 */
export function xaBeA64SwPrefixCands(xs: unknown, csCopyM: unknown, defCsM: unknown, forbidWm: unknown, def1617: unknown, seenBr: unknown, seenJoin: unknown, candM: unknown): unknown {
  if ((xs === null)) {
    return candM;
  } else {
    const ins = head(xs);
    const op = head(ins);
    const bi = xaBeA64SwBrInfo(ins);
    if (((!al_truthy(seenJoin)) &&
      al_eq(op, sym("lbl")) &&
      al_truthy(xaBeA64PeepLocalLblP(nth(1n, ins))))) {
      return xaBeA64SwPrefixCands(tail(xs), csCopyM, defCsM, forbidWm, def1617, seenBr, true, candM);
    } else if ((!(bi === null))) {
      const rr = nth(1n, bi);
      if ((al_truthy(xaBeA64SwBrRaw1617P(rr, def1617)) ||
        ((rr >= 19n) && (rr <= 25n) && (!csCopyM.has(rr)) && (!defCsM.has(rr))))) {
        return candM;
      } else {
        return xaBeA64SwPrefixCands(tail(xs), csCopyM, defCsM, forbidWm, def1617, true, seenJoin, mapPut(((candM === null) ? new Map() : candM), nth(2n, bi), true));
      }
    } else if (((!al_truthy(seenBr)) &&
      (!al_truthy(seenJoin)) &&
      al_eq(op, sym("mov-rr")) &&
      (nth(1n, ins) >= 19n) &&
      (nth(1n, ins) <= 25n) &&
      (nth(2n, ins) >= 0n) &&
      (nth(2n, ins) <= 7n) &&
      (!(csCopyM.has(nth(1n, ins)))))) {
      return xaBeA64SwPrefixCands(tail(xs), mapPut(csCopyM, nth(1n, ins), nth(2n, ins)), defCsM, (forbidWm | al_wrap((1n << (nth(2n, ins) & 63n)))), def1617, null, null, candM);
    } else {
      const pi = xaBeA64SwPureInfo(ins);
      if (((!(pi === null)) &&
        (!(al_truthy(xaBeA64SwRaw1617P(head(pi), def1617)))) &&
        al_truthy(xaBeA64SwCsReadsOkR6(head(pi), csCopyM, defCsM, 19n)))) {
        const wm = tail(pi);
        const d1617 = xaBeA64SwNextD1617(def1617, head(pi), wm);
        const okW = (
          al_bool(((wm & forbidWm) === 0n)) ||
          (
            al_bool((!(al_eq(op, sym("movk"))))) &&
            (
              al_bool((!(al_eq(op, sym("ldp-off"))))) &&
              (
                al_bool((nth(1n, ins) >= 0n)) &&
                (al_bool((nth(1n, ins) <= 25n)) && al_bool((!(csCopyM.has(nth(1n, ins))))))
              )
            )
          )
        );
        const dcs1 = (
          (al_truthy(okW) && (!(wm === 0n)) && (nth(1n, ins) >= 19n) && (nth(1n, ins) <= 25n))
            ? mapPut(defCsM, nth(1n, ins), true)
            : defCsM
        );
        if (al_truthy(okW)) {
          return xaBeA64SwPrefixCands(tail(xs), csCopyM, dcs1, forbidWm, d1617, seenBr, seenJoin, candM);
        } else {
          return candM;
        }
      } else {
        return candM;
      }
    }
  }
}

/**
 * Parse a clean framed epilogue tail (optional inner `lbl`, optional `str xzr, [x28,#224]`, 0..8 callee restores,
 * `mov sp, x29; ldp x29, x30; ret | b ext`, or 1-hop `b L_epi`); returns `(list kind arg mvclr has-inner)` or nil.
 */
export function xaBeA64SwParseEpi(xs: unknown, nrest: unknown, mvclr: unknown, hasInner: unknown, epiLblM: unknown): unknown {
  if ((xs === null)) {
    return null;
  } else {
    const ins = head(xs);
    const op = head(ins);
    if (al_eq(op, sym("lbl"))) {
      return xaBeA64SwParseEpi(tail(xs), nrest, mvclr, true, epiLblM);
    } else if (((!al_truthy(mvclr)) && (nrest === 0n) && al_equal(ins, [sym("str-x"), 31n, 28n, 224n]))) {
      return xaBeA64SwParseEpi(tail(xs), nrest, true, hasInner, epiLblM);
    } else if (((nrest < 8n) &&
      al_eq(op, sym("ldur-x")) &&
      al_equal(nth(2n, ins), 29n) &&
      (nth(3n, ins) < 0n) &&
      (nth(1n, ins) >= 19n) &&
      (nth(1n, ins) <= 25n))) {
      return xaBeA64SwParseEpi(tail(xs), al_wrap((nrest + 1n)), mvclr, hasInner, epiLblM);
    } else if (((nrest < 8n) &&
      al_eq(op, sym("ldp-off")) &&
      al_equal(nth(3n, ins), 29n) &&
      (nth(4n, ins) < 0n) &&
      (nth(1n, ins) >= 19n) &&
      (nth(1n, ins) <= 25n) &&
      (nth(2n, ins) >= 19n) &&
      (nth(2n, ins) <= 25n))) {
      return xaBeA64SwParseEpi(tail(xs), al_wrap((nrest + 1n)), mvclr, hasInner, epiLblM);
    } else if (((nrest < 8n) &&
      al_eq(op, sym("ldur-d")) &&
      al_equal(nth(2n, ins), 29n) &&
      (nth(3n, ins) < 0n) &&
      (nth(1n, ins) >= 8n) &&
      (nth(1n, ins) <= 15n))) {
      return xaBeA64SwParseEpi(tail(xs), al_wrap((nrest + 1n)), mvclr, hasInner, epiLblM);
    } else if (((nrest < 8n) &&
      al_eq(op, sym("ldp-d-off")) &&
      al_equal(nth(3n, ins), 29n) &&
      (nth(4n, ins) < 0n) &&
      (nth(1n, ins) >= 8n) &&
      (nth(1n, ins) <= 15n) &&
      (nth(2n, ins) >= 8n) &&
      (nth(2n, ins) <= 15n))) {
      return xaBeA64SwParseEpi(tail(xs), al_wrap((nrest + 1n)), mvclr, hasInner, epiLblM);
    } else if ((al_equal(ins, [sym("mov-rr"), 31n, 29n]) &&
      pairp(tail(xs)) &&
      al_equal(nth(1n, xs), [sym("ldp-post"), 29n, 30n, 31n, 2n]) &&
      pairp(tail(tail(xs))))) {
      const tm = nth(2n, xs);
      const top = head(tm);
      if (al_eq(top, sym("ret"))) {
        return [sym("ret"), null, mvclr, hasInner];
      } else if ((al_eq(top, sym("b")) &&
        (!al_truthy(mvclr)) &&
        (!(al_truthy(xaBeA64PeepLocalLblP(nth(1n, tm))))))) {
        return [sym("tail"), nth(1n, tm), null, hasInner];
      } else {
        return null;
      }
    } else if (((nrest === 0n) && al_eq(op, sym("b")) && (!(epiLblM === null)) && epiLblM.has(nth(1n, ins)))) {
      return [sym("ret"), null, (al_truthy(mvclr) ? mvclr : (epiLblM.get(nth(1n, ins)) ?? null)), hasInner];
    } else {
      return null;
    }
  }
}

/** Collect local shared-epilogue labels (`L -> mvclr-p`) starting immediately with a canonical framed `ret` epilogue. */
export function xaBeA64SwCollectEpiLbls(xs: unknown, m: unknown): unknown {
  if ((xs === null)) {
    return m;
  } else {
    const ins = head(xs);
    if ((al_eq(head(ins), sym("lbl")) && al_truthy(xaBeA64PeepLocalLblP(nth(1n, ins))))) {
      const ep = xaBeA64SwParseEpi(tail(xs), 0n, null, null, null);
      return xaBeA64SwCollectEpiLbls(tail(xs), (
        ((!(ep === null)) && al_eq(nth(0n, ep), sym("ret")))
          ? mapPut(m, nth(1n, ins), nth(2n, ep))
          : m
      ));
    } else {
      return xaBeA64SwCollectEpiLbls(tail(xs), m);
    }
  }
}

/**
 * Parse a clean early-exit block body (0..6 pure ops + epilogue `ret`/`tail`, or 0..3 pure ops + noreturn trap `bl; brk`).
 * Returns `(list kind body arg mvclr has-inner)` or nil.
 */
export function xaBeA64SwParseExitBody(xs: unknown, k: unknown, acc: unknown, epiLblM: unknown): unknown {
  const epi = xaBeA64SwParseEpi(xs, 0n, null, null, epiLblM);
  if ((!(epi === null))) {
    return [nth(0n, epi), reverse(acc), nth(1n, epi), nth(2n, epi), nth(3n, epi)];
  } else if ((xs === null)) {
    return null;
  } else if (((k <= 3n) &&
    al_eq(head(head(xs)), sym("bl")) &&
    al_truthy(xaBeA64PeepNoreturnTrapP(nth(1n, head(xs)))) &&
    pairp(tail(xs)) &&
    al_eq(head(head(tail(xs))), sym("brk")))) {
    return [sym("trap"), reverse(acc), nth(1n, head(xs)), null, null];
  } else if ((k >= 6n)) {
    return null;
  } else {
    const ins = head(xs);
    const pi = xaBeA64SwPureInfo(ins);
    if (((!(pi === null)) && ((tail(pi) & 536608768n) === 0n))) {
      return xaBeA64SwParseExitBody(tail(xs), al_wrap((k + 1n)), cons(ins, acc), epiLblM);
    } else {
      return null;
    }
  }
}

/** Strictly single-block proof that scratch `r` (`x16`/`x17`) is overwritten before being read in `xs` (direct `bl` never reads `x16`/`x17`). */
export function xaBeA64SwScratchDeadBlP(xs: unknown, r: unknown, fuel: unknown): unknown {
  if (((xs === null) || (fuel <= 0n))) {
    return null;
  } else {
    const ins = head(xs);
    const op = head(ins);
    if (al_truthy(xaBeA64PeepKillsGprP(ins, r))) {
      return true;
    } else if ((al_eq(op, sym("ret")) || al_eq(op, sym("bl")))) {
      return true;
    } else if ((al_eq(op, sym("lbl")) ||
      al_eq(op, sym("b")) ||
      al_eq(op, sym("b-far")) ||
      al_eq(op, sym("bcond")) ||
      al_eq(op, sym("bcond-far")) ||
      al_eq(op, sym("cbz")) ||
      al_eq(op, sym("cbnz")) ||
      al_eq(op, sym("tbz")) ||
      al_eq(op, sym("tbnz")) ||
      al_eq(op, sym("br")) ||
      al_eq(op, sym("blr")))) {
      return null;
    } else if (al_truthy(xaBeA64PeepNotReadsGprP(ins, r))) {
      return xaBeA64SwScratchDeadBlP(tail(xs), r, al_wrap((fuel - 1n)));
    } else {
      return null;
    }
  }
}

/** Verify local label `tgt` appears in `xs` and scratch `r` (`x16`/`x17`) is dead immediately after `(lbl tgt)`. */
export function xaBeA64SwLblScratchDeadP(xs: unknown, tgt: unknown, r: unknown): unknown {
  if ((xs === null)) {
    return null;
  } else if ((al_eq(head(head(xs)), sym("lbl")) && al_equal(nth(1n, head(xs)), tgt))) {
    return xaBeA64SwScratchDeadBlP(tail(xs), r, 12n);
  } else {
    return xaBeA64SwLblScratchDeadP(tail(xs), tgt, r);
  }
}

/**
 * Parse a 1-hop split early-exit block (`0..3` pure ops + conditional branch to local `L_framed` where `x16`/`x17` are
 * dead + clean `ret`/`tail` exit), returning `(list 'split chk-body br-ins lfrm eb)` or nil.
 */
export function xaBeA64SwParseSplitExit(xs: unknown, k: unknown, acc: unknown, epiLblM: unknown, fullRest: unknown): unknown {
  if ((xs === null)) {
    return null;
  } else {
    const ins = head(xs);
    const bi = xaBeA64SwBrInfo(ins);
    if ((!(bi === null))) {
      const lfrm = nth(2n, bi);
      if ((al_truthy(xaBeA64PeepLocalLblP(lfrm)) &&
        al_truthy(xaBeA64SwLblScratchDeadP(fullRest, lfrm, 16n)) &&
        al_truthy(xaBeA64SwLblScratchDeadP(fullRest, lfrm, 17n)))) {
        const eb = xaBeA64SwParseExitBody(tail(xs), 0n, null, epiLblM);
        if (((!(eb === null)) && (al_eq(nth(0n, eb), sym("ret")) || al_eq(nth(0n, eb), sym("tail"))))) {
          return [sym("split"), reverse(acc), ins, lfrm, eb];
        } else {
          return null;
        }
      } else {
        return null;
      }
    } else if ((k >= 3n)) {
      return null;
    } else {
      const pi = xaBeA64SwPureInfo(ins);
      if (((!(pi === null)) && ((tail(pi) & 536608768n) === 0n))) {
        return xaBeA64SwParseSplitExit(tail(xs), al_wrap((k + 1n)), cons(ins, acc), epiLblM, fullRest);
      } else {
        return null;
      }
    }
  }
}

/** Collect all clean direct `'ret`/`'tail` exit blocks across `xs` into map `lbl -> eb` for 2-way/inverted split matching. */
export function xaBeA64SwCollectAllExits(xs: unknown, epiLblM: unknown, m: unknown): unknown {
  if ((xs === null)) {
    return m;
  } else {
    const ins = head(xs);
    if ((al_eq(head(ins), sym("lbl")) && al_truthy(xaBeA64PeepLocalLblP(nth(1n, ins))))) {
      const eb = xaBeA64SwParseExitBody(tail(xs), 0n, null, epiLblM);
      return xaBeA64SwCollectAllExits(tail(xs), epiLblM, (
        ((!(eb === null)) && (al_eq(nth(0n, eb), sym("ret")) || al_eq(nth(0n, eb), sym("tail"))))
          ? mapPut(m, nth(1n, ins), eb)
          : m
      ));
    } else {
      return xaBeA64SwCollectAllExits(tail(xs), epiLblM, m);
    }
  }
}

/**
 * Parse a pure 2-way all-exit block (`1..2` pure guard-and-branch steps targeting clean `'ret`/`'tail` exits in
 * `all-exit-m`, followed by a clean `'ret`/`'tail` fallthrough, tolerating a leading label before the fallthrough).
 */
export function xaBeA64SwParseExit2(xs: unknown, k: unknown, curAcc: unknown, steps: unknown, nsteps: unknown, allExitM: unknown, epiLblM: unknown): unknown {
  if ((xs === null)) {
    return null;
  } else {
    const xsFt = (((nsteps > 0n) && al_eq(head(head(xs)), sym("lbl"))) ? tail(xs) : xs);
    const ft = ((nsteps > 0n) ? xaBeA64SwParseExitBody(xsFt, 0n, null, epiLblM) : null);
    if (((!(ft === null)) && (al_eq(nth(0n, ft), sym("ret")) || al_eq(nth(0n, ft), sym("tail"))))) {
      return [sym("exit2"), reverse(steps), ft];
    } else {
      const ins = head(xs);
      const bi = xaBeA64SwBrInfo(ins);
      if (((!(bi === null)) && (nsteps < 2n) && allExitM.has(nth(2n, bi)))) {
        return xaBeA64SwParseExit2(tail(xs), 0n, null, cons([reverse(curAcc), ins, (allExitM.get(nth(2n, bi)) ?? null)], steps), al_wrap((nsteps + 1n)), allExitM, epiLblM);
      } else if ((k >= 2n)) {
        return null;
      } else {
        const pi = xaBeA64SwPureInfo(ins);
        if (((!(pi === null)) && (tail(pi) === 0n))) {
          return xaBeA64SwParseExit2(tail(xs), al_wrap((k + 1n)), cons(ins, curAcc), steps, nsteps, allExitM, epiLblM);
        } else {
          return null;
        }
      }
    }
  }
}

/** Collect pure 2-way all-exit blocks into `all-exit-m` (second pass after direct exits). */
export function xaBeA64SwCollectExit2s(xs: unknown, allExitM: unknown, epiLblM: unknown, m: unknown): unknown {
  if ((xs === null)) {
    return m;
  } else {
    const ins = head(xs);
    if ((al_eq(head(ins), sym("lbl")) &&
      al_truthy(xaBeA64PeepLocalLblP(nth(1n, ins))) &&
      (!(allExitM.has(nth(1n, ins)))))) {
      const e2 = xaBeA64SwParseExit2(tail(xs), 0n, null, null, 0n, allExitM, epiLblM);
      return xaBeA64SwCollectExit2s(tail(xs), allExitM, epiLblM, ((e2 === null) ? m : mapPut(m, nth(1n, ins), e2)));
    } else {
      return xaBeA64SwCollectExit2s(tail(xs), allExitM, epiLblM, m);
    }
  }
}

/**
 * Parse an inverted split early-exit block at local `lbl` (where `x16`/`x17` and NZCV flags are dead at `lbl`):
 * `1..3` flag-only (`wm == 0`) guard checks branching to clean exits in `ex2-m`, with fallthrough entering `<pro>; b lbl`.
 */
export function xaBeA64SwParseInvSplit(lbl: unknown, xs: unknown, k: unknown, curAcc: unknown, steps: unknown, nsteps: unknown, ex2M: unknown): unknown {
  if (((nsteps === 0n) && (k === 0n) && (!(al_truthy(xaBeA64PeepFlagsDeadBlkP(xs, null, 8n)))))) {
    return null;
  } else if ((xs === null)) {
    if (((nsteps > 0n) && (curAcc === null))) {
      return [sym("inv-split"), lbl, reverse(steps)];
    } else {
      return null;
    }
  } else if ((nsteps >= 3n)) {
    return [sym("inv-split"), lbl, reverse(steps)];
  } else {
    const ins = head(xs);
    const bi = xaBeA64SwBrInfo(ins);
    if (((!(bi === null)) && ex2M.has(nth(2n, bi)))) {
      return xaBeA64SwParseInvSplit(lbl, tail(xs), 0n, null, cons([reverse(curAcc), ins, (ex2M.get(nth(2n, bi)) ?? null)], steps), al_wrap((nsteps + 1n)), ex2M);
    } else if (((k < 2n) &&
      al_truthy((() => {
        const pi = xaBeA64SwPureInfo(ins);
        return (al_bool((!(pi === null))) && al_bool((tail(pi) === 0n)));
      })()))) {
      return xaBeA64SwParseInvSplit(lbl, tail(xs), al_wrap((k + 1n)), cons(ins, curAcc), steps, nsteps, ex2M);
    } else if ((nsteps > 0n)) {
      return [sym("inv-split"), lbl, reverse(steps)];
    } else {
      return null;
    }
  }
}

/** Single-pass scan over `rest` collecting clean direct, 1-hop split, 2-way, or inverted-split exit specs for `cand-m`. */
export function xaBeA64SwScanExits(xs: unknown, fullRest: unknown, candM: unknown, epiLblM: unknown, ex2M: unknown, allowSplitP: unknown, x16Ok: unknown, x17Ok: unknown, prevTerm: unknown, cleanM: unknown, refM: unknown, fallM: unknown): unknown {
  if ((xs === null)) {
    return [cleanM, refM, fallM];
  } else {
    const ins = head(xs);
    const op = head(ins);
    const refLbl = (() => {
      switch (op) {
        case sym("b"):
        case sym("b-far"):
        case sym("u64-lbl"):
        case sym("addr"):
        {
          return nth(1n, ins);
        }
        case sym("bcond"):
        case sym("bcond-far"):
        case sym("cbz"):
        case sym("cbz-far"):
        case sym("cbnz"):
        case sym("cbnz-far"):
        case sym("adr-lbl"):
        case sym("adr-lbl-add"):
        case sym("adr-ldr-x"):
        {
          return nth(2n, ins);
        }
        case sym("tbz"):
        case sym("tbz-far"):
        case sym("tbnz"):
        case sym("tbnz-far"):
        case sym("adr-str-x"):
        {
          return nth(3n, ins);
        }
        default:
        {
          return null;
        }
      }
    })();
    const refM1 = (
      ((!(refLbl === null)) && candM.has(refLbl))
        ? (() => {
          const c = (refM.get(refLbl) ?? null);
          return mapPut(refM, refLbl, ((c === null) ? 1n : al_wrap((c + 1n))));
        })()
        : refM
    );
    const isTerm = (
      al_eq(op, sym("b")) ||
      (
        al_eq(op, sym("b-far")) ||
        (al_eq(op, sym("ret")) || (al_eq(op, sym("brk")) || al_eq(op, sym("br"))))
      )
    );
    if ((al_eq(op, sym("lbl")) && candM.has(nth(1n, ins)))) {
      const l = nth(1n, ins);
      const eb0 = xaBeA64SwParseExitBody(tail(xs), 0n, null, epiLblM);
      const eb = ((!(eb0 === null)) ? eb0 : ((al_truthy(allowSplitP) && ex2M.has(l)) ? (ex2M.get(l) ?? null) : (al_truthy(allowSplitP) ? (() => {
        const sp1 = xaBeA64SwParseSplitExit(tail(xs), 0n, null, epiLblM, fullRest);
        if ((!(sp1 === null))) {
          return sp1;
        } else if ((al_truthy(xaBeA64PeepLocalLblP(l)) &&
          (al_truthy(x16Ok) || al_truthy(xaBeA64SwLblScratchDeadP(fullRest, l, 16n))) &&
          (al_truthy(x17Ok) || al_truthy(xaBeA64SwLblScratchDeadP(fullRest, l, 17n))))) {
          return xaBeA64SwParseInvSplit(l, tail(xs), 0n, null, null, 0n, ex2M);
        } else {
          return null;
        }
      })() : null)));
      const cm1 = ((eb === null) ? cleanM : mapPut(cleanM, l, eb));
      const fm1 = (al_truthy(prevTerm) ? fallM : mapPut(fallM, l, true));
      return xaBeA64SwScanExits(tail(xs), fullRest, candM, epiLblM, ex2M, allowSplitP, x16Ok, x17Ok, null, cm1, refM1, fm1);
    } else {
      return xaBeA64SwScanExits(tail(xs), fullRest, candM, epiLblM, ex2M, allowSplitP, x16Ok, x17Ok, (al_eq(op, sym("lbl")) ? null : isTerm), cleanM, refM1, fallM);
    }
  }
}

/** Verify no register read by `rmask` maps through `(cs-copy-m, ren-m)` to a physical register already overwritten in `written`. */
export function xaBeA64SwSrcsUnclobR6(rmask: unknown, csCopyM: unknown, renM: unknown, written: unknown, r: unknown): unknown {
  if ((r > 25n)) {
    return true;
  } else if ((!((rmask & al_wrap((1n << (r & 63n)))) === 0n))) {
    const pr = xaBeA64SwMapSrc(r, csCopyM, renM);
    if (((!(pr === r)) && (!((written & al_wrap((1n << (pr & 63n)))) === 0n)))) {
      return null;
    } else {
      return xaBeA64SwSrcsUnclobR6(rmask, csCopyM, renM, written, al_wrap((r + 1n)));
    }
  } else {
    return xaBeA64SwSrcsUnclobR6(rmask, csCopyM, renM, written, al_wrap((r + 1n)));
  }
}

/** Compute the 29-bit mask of all active physical scratch temp registers (`tr`) currently held in `ren-m`. */
export function xaBeA64SwRenTrMask(ks: unknown, renM: unknown, mask: unknown): unknown {
  if ((ks === null)) {
    return mask;
  } else {
    return xaBeA64SwRenTrMask(tail(ks), renM, (mask | al_wrap((1n << ((renM.get(head(ks)) ?? null) & 63n)))));
  }
}

/** Emit `(mov-rr d tr)` restores for every remaining renamed ABI arg/return reg (`x0` when `only-x0-p`, else `x0..x7`). */
export function xaBeA64SwExitRenRestores(ks: unknown, renM: unknown, onlyX0P: unknown, acc: unknown): unknown {
  if ((ks === null)) {
    return reverse(acc);
  } else {
    const d = head(ks);
    if (al_truthy((al_truthy(onlyX0P) ? al_bool((d === 0n)) : (al_bool((d >= 0n)) && al_bool((d <= 7n)))))) {
      return xaBeA64SwExitRenRestores(tail(ks), renM, onlyX0P, cons([sym("mov-rr"), d, (renM.get(d) ?? null)], acc));
    } else {
      return xaBeA64SwExitRenRestores(tail(ks), renM, onlyX0P, acc);
    }
  }
}

/** Remove overwritten destination register(s) of `ins` from `ren-m` when `wm != 0`. */
export function xaBeA64SwRenDelDst(ins: unknown, wm: unknown, renM: unknown): unknown {
  if (((wm === 0n) || (renM === null) || (al_len(renM) === 0n))) {
    return renM;
  } else if (al_eq(head(ins), sym("ldp-off"))) {
    const r0 = (renM.has(nth(1n, ins)) ? mapDel(renM, nth(1n, ins)) : renM);
    if (r0.has(nth(2n, ins))) {
      return mapDel(r0, nth(2n, ins));
    } else {
      return r0;
    }
  } else if (renM.has(nth(1n, ins))) {
    return mapDel(renM, nth(1n, ins));
  } else {
    return renM;
  }
}

/**
 * Forward-substitute `(cs-copy-m, ren-m)` into a pure body while enforcing `forbid-wm` and `def1617`,
 * returning `(list ok-p rewritten-body written-mask def1617-out ren-m-out)`.
 */
export function xaBeA64SwSubstBodyR6(body: unknown, csCopyM: unknown, renM: unknown, written: unknown, forbidWm: unknown, def1617: unknown, acc: unknown): unknown {
  if ((body === null)) {
    return [true, reverse(acc), written, xaBeA64SwD1617(def1617), renM];
  } else {
    const ins = head(body);
    const pi = xaBeA64SwPureInfo(ins);
    if ((pi === null)) {
      return [null, null, 0n, 0n, renM];
    } else {
      const rm = head(pi);
      const wm = tail(pi);
      if ((!((wm & forbidWm) === 0n))) {
        return [null, null, 0n, 0n, renM];
      } else if ((al_eq(head(ins), sym("movk")) && (!(renM === null)) && renM.has(nth(1n, ins)))) {
        return [null, null, 0n, 0n, renM];
      } else if (al_truthy(xaBeA64SwRaw1617P(rm, def1617))) {
        return [null, null, 0n, 0n, renM];
      } else if ((!(al_truthy(xaBeA64SwCsReadsOkR6(rm, csCopyM, renM, 19n))))) {
        return [null, null, 0n, 0n, renM];
      } else if ((!(al_truthy(xaBeA64SwSrcsUnclobR6(rm, csCopyM, renM, written, 0n))))) {
        return [null, null, 0n, 0n, renM];
      } else {
        const rw = xaBeA64SwSubstR6(ins, csCopyM, renM, -1n);
        const rm1 = xaBeA64SwRenDelDst(ins, wm, renM);
        const d1617 = xaBeA64SwNextD1617(def1617, rm, wm);
        if (al_eq(rw, sym("drop"))) {
          return xaBeA64SwSubstBodyR6(tail(body), csCopyM, rm1, written, forbidWm, d1617, acc);
        } else {
          return xaBeA64SwSubstBodyR6(tail(body), csCopyM, rm1, (written | wm), forbidWm, d1617, cons(rw, acc));
        }
      }
    }
  }
}

/** Forward-substitute `cs-copy-m` into a pure body while enforcing `forbid-wm` and `def1617` (compatibility wrapper). */
export function xaBeA64SwSubstBodyEx(body: unknown, csCopyM: unknown, written: unknown, forbidWm: unknown, def1617: unknown, acc: unknown): unknown {
  const r = xaBeA64SwSubstBodyR6(body, csCopyM, null, written, forbidWm, def1617, acc);
  return [nth(0n, r), nth(1n, r), nth(2n, r), nth(3n, r)];
}

/** Forward-substitute `(cs-copy-m, ren-m)` into a clean exit body. */
export function xaBeA64SwSubstExitBody(body: unknown, csCopyM: unknown, written: unknown, def1617: unknown, acc: unknown): unknown {
  const r = xaBeA64SwSubstBodyR6(body, csCopyM, null, written, 536608768n, def1617, acc);
  return cons(nth(0n, r), nth(1n, r));
}

/** Verify no `cs` register in `19..25` read by `rmask` maps to a source register already overwritten in `written`. */
export function xaBeA64SwCsSrcsUnclobP(rmask: unknown, csCopyM: unknown, written: unknown, r: unknown): unknown {
  return xaBeA64SwSrcsUnclobR6(rmask, csCopyM, null, written, r);
}

/**
 * Build a flat direct exit stub instruction list for `'ret`/`'tail`/`'trap` under `(cs-copy-m, ren-m, written, def1617)`.
 * Protects live renamed temp registers in `ren-m` and restores any remaining renamed `x0..x7` before exiting.
 */
export function xaBeA64SwBuildDirectStub(eb: unknown, csCopyM: unknown, renM: unknown, written: unknown, def1617: unknown): unknown {
  const trMask = (((renM === null) || (al_len(renM) === 0n)) ? 0n : xaBeA64SwRenTrMask(mapKeys(renM), renM, 0n));
  const sb = xaBeA64SwSubstBodyR6(nth(1n, eb), csCopyM, renM, written, (536608768n | trMask), def1617, null);
  if ((!(al_truthy(nth(0n, sb))))) {
    return null;
  } else {
    const kind = nth(0n, eb);
    const arg = nth(2n, eb);
    const mvclr = nth(3n, eb);
    const rmAfter = nth(4n, sb);
    const exRest = (
      ((rmAfter === null) || (al_len(rmAfter) === 0n))
        ? null
        : xaBeA64SwExitRenRestores(mapKeys(rmAfter), rmAfter, (al_eq(kind, sym("ret")) ? mvclr : null), null)
    );
    const body = ((exRest === null) ? nth(1n, sb) : xaAppendFast(nth(1n, sb), exRest));
    switch (kind) {
      case sym("ret"):
      {
        return xaAppendFast(
          body,
          (al_truthy(mvclr) ? [[sym("str-x"), 31n, 28n, 224n], [sym("ret")]] : [[sym("ret")]])
        );
      }
      case sym("tail"):
      {
        return xaAppendFast(body, [[sym("b"), arg]]);
      }
      case sym("trap"):
      {
        return xaAppendFast(
          body,
          [
            [sym("stp-pre"), 29n, 30n, 31n, -2n],
            [sym("mov-rr"), 29n, 31n],
            [sym("bl"), arg],
            [sym("brk"), 0n]
          ]
        );
      }
      default:
      {
        return null;
      }
    }
  }
}

/** Validate and substitute flat `steps` (each targeting a direct exit) under `(cs-copy-m, ren-m, def1617)`. */
export function xaBeA64SwBuildFlatSteps(steps: unknown, csCopyM: unknown, renM: unknown, def1617: unknown, acc: unknown): unknown {
  if ((steps === null)) {
    return reverse(acc);
  } else {
    const st = head(steps);
    const chk = nth(0n, st);
    const brIns = nth(1n, st);
    const teb = nth(2n, st);
    const sb = xaBeA64SwSubstBodyR6(chk, csCopyM, renM, 0n, 536870911n, def1617, null);
    if ((!(al_truthy(nth(0n, sb))))) {
      return null;
    } else {
      const bi = xaBeA64SwBrInfo(brIns);
      const rr = nth(1n, bi);
      const brOk = ((rr < 0n) ? true : (al_truthy(xaBeA64SwBrRaw1617P(rr, def1617)) ? null : (((rr >= 19n) && (rr <= 25n)) ? (al_bool(csCopyM.has(rr)) || al_bool(renM.has(rr))) : true)));
      if ((!al_truthy(brOk))) {
        return null;
      } else {
        const brRw = xaBeA64SwSubstR6(brIns, csCopyM, renM, -1n);
        const tstub = xaBeA64SwBuildDirectStub(teb, csCopyM, renM, 0n, def1617);
        if ((tstub === null)) {
          return null;
        } else {
          return xaBeA64SwBuildFlatSteps(tail(steps), csCopyM, renM, def1617, cons([nth(1n, sb), brRw, tstub], acc));
        }
      }
    }
  }
}

/** Validate and substitute `steps` of an `'inv-split` spec (targeting direct or `'exit2` exits) under `(cs-copy-m, ren-m, def1617)`. */
export function xaBeA64SwBuildSteps(steps: unknown, csCopyM: unknown, renM: unknown, def1617: unknown, acc: unknown): unknown {
  if ((steps === null)) {
    return reverse(acc);
  } else {
    const st = head(steps);
    const chk = nth(0n, st);
    const brIns = nth(1n, st);
    const teb = nth(2n, st);
    const sb = xaBeA64SwSubstBodyR6(chk, csCopyM, renM, 0n, 536870911n, def1617, null);
    if ((!(al_truthy(nth(0n, sb))))) {
      return null;
    } else {
      const bi = xaBeA64SwBrInfo(brIns);
      const rr = nth(1n, bi);
      const brOk = ((rr < 0n) ? true : (al_truthy(xaBeA64SwBrRaw1617P(rr, def1617)) ? null : (((rr >= 19n) && (rr <= 25n)) ? (al_bool(csCopyM.has(rr)) || al_bool(renM.has(rr))) : true)));
      if ((!al_truthy(brOk))) {
        return null;
      } else {
        const brRw = xaBeA64SwSubstR6(brIns, csCopyM, renM, -1n);
        const tstub = (
          al_eq(nth(0n, teb), sym("exit2"))
            ? (() => {
              const s2 = xaBeA64SwBuildFlatSteps(nth(1n, teb), csCopyM, renM, def1617, null);
              const f2 = xaBeA64SwBuildDirectStub(nth(2n, teb), csCopyM, renM, 0n, def1617);
              if (((s2 === null) || (f2 === null))) {
                return null;
              } else {
                return [sym("exit2"), s2, f2];
              }
            })()
            : xaBeA64SwBuildDirectStub(teb, csCopyM, renM, 0n, def1617)
        );
        if ((tstub === null)) {
          return null;
        } else {
          return xaBeA64SwBuildSteps(tail(steps), csCopyM, renM, def1617, cons([nth(1n, sb), brRw, tstub], acc));
        }
      }
    }
  }
}

/** Materialize a frameless exit stub (flat list, `'split`, `'exit2`, or `'inv-split`) under `(cs-copy-m, ren-m, forbid-wm, restore-movs, def1617)`. */
export function xaBeA64SwBuildStubR6(eb: unknown, csCopyM: unknown, renM: unknown, forbidWm: unknown, restoreMovs: unknown, def1617: unknown): unknown {
  const kind = nth(0n, eb);
  if (al_eq(kind, sym("split"))) {
    const chkBody = nth(1n, eb);
    const brIns = nth(2n, eb);
    const lfrm = nth(3n, eb);
    const innerEb = nth(4n, eb);
    const sb1 = xaBeA64SwSubstBodyR6(chkBody, csCopyM, renM, 0n, forbidWm, def1617, null);
    if ((!(al_truthy(nth(0n, sb1))))) {
      return null;
    } else {
      const chkRw = nth(1n, sb1);
      const w1 = nth(2n, sb1);
      const d1617 = nth(3n, sb1);
      const rm1 = nth(4n, sb1);
      const bi = xaBeA64SwBrInfo(brIns);
      const rr = nth(1n, bi);
      const brOk = ((rr < 0n) ? true : (al_truthy(xaBeA64SwBrRaw1617P(rr, d1617)) ? null : (((rr >= 19n) && (rr <= 25n)) ? (
        (al_bool(csCopyM.has(rr)) || al_bool(rm1.has(rr))) &&
        al_bool(((w1 & al_wrap((1n << (xaBeA64SwMapSrc(rr, csCopyM, rm1) & 63n)))) === 0n))
      ) : true)));
      if ((!al_truthy(brOk))) {
        return null;
      } else {
        const brRw = xaBeA64SwSubstR6(brIns, csCopyM, rm1, -1n);
        const istub = xaBeA64SwBuildDirectStub(innerEb, csCopyM, rm1, w1, d1617);
        if ((istub === null)) {
          return null;
        } else {
          return [sym("split"), chkRw, brRw, lfrm, istub, restoreMovs];
        }
      }
    }
  } else if (al_eq(kind, sym("exit2"))) {
    const sts = xaBeA64SwBuildFlatSteps(nth(1n, eb), csCopyM, renM, def1617, null);
    const ft = xaBeA64SwBuildDirectStub(nth(2n, eb), csCopyM, renM, 0n, def1617);
    if (((sts === null) || (ft === null))) {
      return null;
    } else {
      return [sym("exit2"), sts, ft];
    }
  } else if (al_eq(kind, sym("inv-split"))) {
    const sts = xaBeA64SwBuildSteps(nth(2n, eb), csCopyM, renM, def1617, null);
    if ((sts === null)) {
      return null;
    } else {
      return [sym("inv-split"), nth(1n, eb), sts, restoreMovs];
    }
  } else {
    return xaBeA64SwBuildDirectStub(eb, csCopyM, renM, 0n, def1617);
  }
}

/** Materialize a frameless exit stub (compatibility wrapper without rename map). */
export function xaBeA64SwBuildStub(eb: unknown, csCopyM: unknown, forbidWm: unknown, sunkMovs: unknown, def1617: unknown): unknown {
  return xaBeA64SwBuildStubR6(eb, csCopyM, null, forbidWm, reverse(sunkMovs), def1617);
}

/** Strictly single-block proof that scratch `r` (`x16`/`x17`) is overwritten before being read in `xs` (never crosses labels/branches). */
export function xaBeA64SwScratchDeadP(xs: unknown, r: unknown, fuel: unknown): unknown {
  if (((xs === null) || (fuel <= 0n))) {
    return null;
  } else {
    const ins = head(xs);
    const op = head(ins);
    if (al_truthy(xaBeA64PeepKillsGprP(ins, r))) {
      return true;
    } else if (al_eq(op, sym("ret"))) {
      return true;
    } else if ((al_eq(op, sym("lbl")) ||
      al_eq(op, sym("b")) ||
      al_eq(op, sym("b-far")) ||
      al_eq(op, sym("bcond")) ||
      al_eq(op, sym("bcond-far")) ||
      al_eq(op, sym("cbz")) ||
      al_eq(op, sym("cbnz")) ||
      al_eq(op, sym("tbz")) ||
      al_eq(op, sym("tbnz")) ||
      al_eq(op, sym("br")) ||
      al_eq(op, sym("bl")) ||
      al_eq(op, sym("blr")))) {
      return null;
    } else if (al_truthy(xaBeA64PeepNotReadsGprP(ins, r))) {
      return xaBeA64SwScratchDeadP(tail(xs), r, al_wrap((fuel - 1n)));
    } else {
      return null;
    }
  }
}

/**
 * Scan the entry prefix of `rest` for the longest hoistable cut with at least one `'ret`/`'tail`/`'split`/`'exit2`/`'inv-split`
 * exit, supporting guaranteed-dead scratch temp renaming (`x10..x15, x8`), up to 2 framed-target prefix branches,
 * and crossing at most one cold-branch join `(lbl L_join)` after `nfr >= 1` (keeping `(lbl L_join)` intact in framed body).
 * `st` is `(vec full-rest clean-m allow-fr x16-ok x17-ok pro-len)`.
 */
export function xaBeA64SwScanPrefixR6(xs: unknown, st: unknown, csCopyM: unknown, renM: unknown, sunkMovs: unknown, forbidWm: unknown, written: unknown, dirty1617: unknown, def1617: unknown, nfr: unknown, joinLbl: unknown, joinRev: unknown, pfxAcc: unknown, hasReal: unknown, best: unknown): unknown {
  if ((xs === null)) {
    return best;
  } else {
    const fullRest = al_at(st, 0n);
    const cleanM = al_at(st, 1n);
    const allowFr = al_at(st, 2n);
    const x16Ok = al_at(st, 3n);
    const x17Ok = al_at(st, 4n);
    const proLen = al_at(st, 5n);
    const ins = head(xs);
    const r1 = tail(xs);
    const op = head(ins);
    const bi = xaBeA64SwBrInfo(ins);
    const jrev1 = ((joinLbl === null) ? null : cons(ins, joinRev));
    if ((((nfr >= 1n) || (al_truthy(allowFr) && (proLen >= 6n))) &&
      (joinLbl === null) &&
      al_eq(op, sym("lbl")) &&
      al_truthy(xaBeA64PeepLocalLblP(nth(1n, ins))))) {
      return xaBeA64SwScanPrefixR6(r1, st, csCopyM, renM, sunkMovs, forbidWm, written, dirty1617, def1617, nfr, nth(1n, ins), [ins], pfxAcc, hasReal, best);
    } else if ((!(bi === null))) {
      const rr = nth(1n, bi);
      const tgt = nth(2n, bi);
      const eb = (cleanM.get(tgt) ?? null);
      const rrOk = (
        al_bool((!(al_truthy(xaBeA64SwBrRaw1617P(rr, def1617))))) &&
        (
          al_bool((rr < 19n)) ||
          (al_bool((rr > 25n)) || (al_bool(csCopyM.has(rr)) || al_bool(renM.has(rr))))
        )
      );
      const renMovs = ((al_len(renM) === 0n) ? null : xaBeA64SwRenRestores(mapKeys(renM), renM, null));
      const restores = xaAppendFast(reverse(sunkMovs), renMovs);
      if ((!al_truthy(rrOk))) {
        return best;
      } else if (((!(eb === null)) && ((proLen >= 6n) || ((nfr === 0n) && (al_len(renM) === 0n))))) {
        const stub = xaBeA64SwBuildStubR6(eb, csCopyM, renM, forbidWm, restores, def1617);
        if ((stub === null)) {
          return best;
        } else {
          const brRw = xaBeA64SwSubstR6(ins, csCopyM, renM, -1n);
          const pfx1 = cons([sym("sw-br"), brRw, tgt, stub], pfxAcc);
          const hr1 = (al_truthy(hasReal) ? hasReal : al_bool((!(al_eq(nth(0n, eb), sym("trap"))))));
          const ok1617 = (
            al_truthy((
              ((dirty1617 & 1n) === 0n)
                ? true
                : al_or(xaBeA64SwScratchDeadP(r1, 16n, 10n), () => xaBeA64PeepX16DeadTailP(r1, x16Ok, 12n))
            ))
              ? (((dirty1617 & 2n) === 0n) ? true : xaBeA64SwScratchDeadP(r1, 17n, 10n))
              : null
          );
          const nbest = (
            (al_truthy(hr1) &&
              al_truthy(ok1617) &&
              ((joinLbl === null) || (nfr >= 1n) || (xaListLen(jrev1) <= 12n)))
              ? [pfx1, restores, r1, joinLbl, ((joinLbl === null) ? null : reverse(jrev1))]
              : best
          );
          return xaBeA64SwScanPrefixR6(r1, st, csCopyM, renM, sunkMovs, forbidWm, written, dirty1617, def1617, nfr, joinLbl, jrev1, pfx1, hr1, nbest);
        }
      } else if ((al_truthy(allowFr) &&
        (proLen >= 6n) &&
        (nfr < 2n) &&
        al_truthy(xaBeA64PeepLocalLblP(tgt)) &&
        (al_truthy(x16Ok) || al_truthy(xaBeA64SwLblScratchDeadP(fullRest, tgt, 16n))) &&
        (al_truthy(x17Ok) || al_truthy(xaBeA64SwLblScratchDeadP(fullRest, tgt, 17n))))) {
        const brRw = xaBeA64SwSubstR6(ins, csCopyM, renM, -1n);
        const pfx1 = cons([sym("sw-br"), brRw, tgt, [sym("framed"), tgt, restores]], pfxAcc);
        return xaBeA64SwScanPrefixR6(r1, st, csCopyM, renM, sunkMovs, forbidWm, written, dirty1617, def1617, al_wrap((nfr + 1n)), joinLbl, jrev1, pfx1, hasReal, best);
      } else {
        return best;
      }
    } else if (((nfr === 0n) &&
      (joinLbl === null) &&
      al_eq(op, sym("mov-rr")) &&
      (nth(1n, ins) >= 19n) &&
      (nth(1n, ins) <= 25n) &&
      (nth(2n, ins) >= 0n) &&
      (nth(2n, ins) <= 7n) &&
      (!(csCopyM.has(nth(1n, ins)))) &&
      (!(renM.has(nth(1n, ins)))) &&
      (!(renM.has(nth(2n, ins)))) &&
      ((written & al_wrap((1n << (nth(2n, ins) & 63n)))) === 0n))) {
      return xaBeA64SwScanPrefixR6(r1, st, mapPut(csCopyM, nth(1n, ins), nth(2n, ins)), renM, cons(ins, sunkMovs), (forbidWm | al_wrap((1n << (nth(2n, ins) & 63n)))), written, dirty1617, def1617, nfr, joinLbl, jrev1, pfxAcc, hasReal, best);
    } else {
      const pi = xaBeA64SwPureInfo(ins);
      if (((pi === null) ||
        al_truthy(xaBeA64SwRaw1617P(head(pi), def1617)) ||
        (!((head(pi) & (64768n & (536870911n ^ written))) === 0n)) ||
        (!(al_truthy(xaBeA64SwCsReadsOkR6(head(pi), csCopyM, renM, 19n)))))) {
        return best;
      } else {
        const rm = head(pi);
        const wm = tail(pi);
        if (((wm & forbidWm) === 0n)) {
          const rw = xaBeA64SwSubstR6(ins, csCopyM, renM, -1n);
          const rm1 = xaBeA64SwRenDelDst(ins, wm, renM);
          const d16 = ((!((wm & 65536n) === 0n)) ? 1n : 0n);
          const d17 = ((!((wm & 131072n) === 0n)) ? 2n : 0n);
          const nd = (dirty1617 | (d16 | d17));
          const def1617n = xaBeA64SwNextD1617(def1617, rm, wm);
          return xaBeA64SwScanPrefixR6(r1, st, csCopyM, rm1, sunkMovs, forbidWm, (written | wm), nd, def1617n, nfr, joinLbl, jrev1, (al_eq(rw, sym("drop")) ? pfxAcc : cons(rw, pfxAcc)), hasReal, best);
        } else if (((proLen >= 6n) &&
          (!(al_eq(op, sym("movk")))) &&
          (!(al_eq(op, sym("ldp-off")))) &&
          al_truthy((() => {
            const d = nth(1n, ins);
            return (
              ((al_bool((d >= 0n)) && al_bool((d <= 7n))) || (al_bool((d >= 19n)) && al_bool((d <= 25n)))) &&
              al_bool((!csCopyM.has(d)))
            );
          })()))) {
          const d = nth(1n, ins);
          const tr = (
            renM.has(d)
              ? (renM.get(d) ?? null)
              : xaBeA64SwPickRen([10n, 11n, 12n, 13n, 14n, 15n, 8n], (written | forbidWm))
          );
          if ((tr < 0n)) {
            return best;
          } else {
            const rw = xaBeA64SwSubstR6(ins, csCopyM, renM, tr);
            const tbit = al_wrap((1n << (tr & 63n)));
            return xaBeA64SwScanPrefixR6(r1, st, csCopyM, mapPut(renM, d, tr), sunkMovs, (forbidWm | tbit), (written | tbit), dirty1617, def1617, nfr, joinLbl, jrev1, (al_eq(rw, sym("drop")) ? pfxAcc : cons(rw, pfxAcc)), hasReal, best);
          }
        } else {
          return best;
        }
      }
    }
  }
}

/** Emit flat guard-branch steps `(list chk-rw br-rw direct-stub)` for an `'exit2` block (strictly tail-recursive). */
export function xaBeA64SwEmitFlatSteps(steps: unknown, cmod: unknown, bodyAcc: unknown, stubsAcc: unknown): unknown {
  if ((steps === null)) {
    return [bodyAcc, stubsAcc, cmod];
  } else {
    const st = head(steps);
    const lp = xaCmodLabel(".Lsw_", cmod);
    const tlbl = head(lp);
    const sa1 = xaRevPrepend(nth(2n, st), cons([sym("lbl"), tlbl], stubsAcc));
    return xaBeA64SwEmitFlatSteps(tail(steps), tail(lp), cons(xaBeA64SwRetargetBr(nth(1n, st), tlbl), xaRevPrepend(nth(0n, st), bodyAcc)), sa1);
  }
}

/** Emit guard-branch steps `(list chk-rw br-rw target-stub)` for `'exit2` / `'inv-split` with stub deduplication. */
export function xaBeA64SwEmitSteps(steps: unknown, pro: unknown, cmod: unknown, seenM: unknown, bodyAcc: unknown, stubsAcc: unknown): unknown {
  if ((steps === null)) {
    return [bodyAcc, stubsAcc, cmod];
  } else {
    const st = head(steps);
    const chk = nth(0n, st);
    const brIns = nth(1n, st);
    const tstub = nth(2n, st);
    if (seenM.has(tstub)) {
      return xaBeA64SwEmitSteps(tail(steps), pro, cmod, seenM, cons(xaBeA64SwRetargetBr(brIns, (seenM.get(tstub) ?? null)), xaRevPrepend(chk, bodyAcc)), stubsAcc);
    } else {
      const lp = xaCmodLabel(".Lsw_", cmod);
      const tlbl = head(lp);
      const cmod1 = tail(lp);
      const seen1 = mapPut(seenM, tstub, tlbl);
      if ((pairp(tstub) && al_eq(head(tstub), sym("exit2")))) {
        const sub = xaBeA64SwEmitFlatSteps(nth(1n, tstub), cmod1, [[sym("lbl"), tlbl]], stubsAcc);
        const st1 = xaRevPrepend(nth(2n, tstub), nth(0n, sub));
        const sa1 = xaAppendFast(st1, nth(1n, sub));
        return xaBeA64SwEmitSteps(tail(steps), pro, nth(2n, sub), seen1, cons(xaBeA64SwRetargetBr(brIns, tlbl), xaRevPrepend(chk, bodyAcc)), sa1);
      } else {
        const sa1 = xaRevPrepend(tstub, cons([sym("lbl"), tlbl], stubsAcc));
        return xaBeA64SwEmitSteps(tail(steps), pro, cmod1, seen1, cons(xaBeA64SwRetargetBr(brIns, tlbl), xaRevPrepend(chk, bodyAcc)), sa1);
      }
    }
  }
}

/** Replace the branch target label in a conditional branch instruction (`bcond`/`cbz`/`cbnz`/`tbz`/`tbnz`). */
export function xaBeA64SwRetargetBr(brIns: unknown, newLbl: unknown): unknown {
  switch (head(brIns)) {
    case sym("bcond"):
    case sym("cbz"):
    case sym("cbnz"):
    {
      return [head(brIns), nth(1n, brIns), newLbl];
    }
    case sym("tbz"):
    case sym("tbnz"):
    {
      return [head(brIns), nth(1n, brIns), nth(2n, brIns), newLbl];
    }
    default:
    {
      return brIns;
    }
  }
}

