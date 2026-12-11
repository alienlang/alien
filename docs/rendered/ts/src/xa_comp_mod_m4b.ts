// [Alien pure view (ts) | 214 fns, 0 structs | 21 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
function mapPut(m: any, k: any, v: any): any { const out = new Map(m); out.set(k, v); return out; }
function cons<A, B>(a: A, b: B): [A, B] { return [a, b]; }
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
function al_div(a: any, b: any): any { // integers (BigInt): floored division (rounds toward -infinity); f64: true division; mixing is an error
  if (typeof a === "bigint" && typeof b === "bigint") {
    if (b === 0n) throw new Error("division by zero");
    const q = a / b; return (a % b !== 0n && (a < 0n) !== (b < 0n)) ? q - 1n : q;
  }
  if (typeof a === "number" && typeof b === "number") return a / b;
  throw new TypeError("Cannot mix integer and float operands");
}
function al_mod(a: any, b: any): any { // integer floored modulo: result has the sign of b
  if (typeof a !== "bigint" || typeof b !== "bigint") throw new TypeError("mod expects integer operands");
  if (b === 0n) throw new Error("division by zero");
  const m = a % b;
  return (m !== 0n && (m < 0n) !== (b < 0n)) ? m + b : m;
}
const al_wrap = (x: any): any => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

/** Smallest cons-cell count shipped as a global-DAG static image; 16 packs medium quoted lists off the startup heap. */
export function xaQsMinCells(): unknown {
  return 16n;
}

/** Whether the global static quote DAG totals 64Ki+ cells, the compiler-sized case `xa-qs-prefault-ir` serves. */
export function xaQsPrefaultP(ncells: unknown): unknown {
  return al_bool((ncells >= 65536n));
}

/**
 * Count the cons cells of the quoted data on the work stack `stk` while every atom has a static encoding (nil,
 * numbers, strings, symbols); -1 at the first vector or map literal or other value.
 */
export function xaQsCellsLoop(stk: unknown, n: unknown): unknown {
  if ((stk === null)) {
    return n;
  } else {
    const x = head(stk);
    const rem = tail(stk);
    if ((x === null)) {
      return xaQsCellsLoop(rem, n);
    } else if (pairp(x)) {
      if (al_truthy(xaQsMarkerP(head(x)))) {
        return -1n;
      } else {
        return xaQsCellsLoop(cons(head(x), cons(tail(x), rem)), al_wrap((n + 1n)));
      }
    } else if ((numberp(x) || f64p(x) || stringp(x) || symbolp(x))) {
      return xaQsCellsLoop(rem, n);
    } else {
      return -1n;
    }
  }
}

/**
 * True when quoted datum `qv` ships as a lazily unpacked static image: an encodable pair of at least
 * `xa-qs-min-cells` cells.
 */
export function xaQsStaticP(qv: unknown): unknown {
  return (pairp(qv) && al_bool((xaQsCellsLoop([qv], 0n) >= xaQsMinCells())));
}

/** Static quote slot labels added to the quote list `qs` in front of the pre-compile list `old`. */
export function xaQsNewLbls(qs: unknown, old: unknown, mod: unknown, acc: unknown): unknown {
  if (((qs === null) || al_eq(qs, old))) {
    return acc;
  } else {
    const ent = head(qs);
    return xaQsNewLbls(tail(qs), old, mod, (al_truthy(xaQsStaticP(tail(ent))) ? cons(xaObjSym("xq_", head(ent), mod), acc) : acc));
  }
}

/** True when slot label `s` appears in `lbls`. */
export function xaQsLblInP(s: unknown, lbls: unknown): unknown {
  if ((lbls === null)) {
    return null;
  } else if (al_equal(s, head(lbls))) {
    return true;
  } else {
    return xaQsLblInP(s, tail(lbls));
  }
}

/** True when an instruction's operand list `ops` references any static quote slot in `lbls`. */
export function xaQsInsHasP(ops: unknown, lbls: unknown): unknown {
  if ((!pairp(ops))) {
    return null;
  } else if ((stringp(head(ops)) && al_truthy(xaQsLblInP(head(ops), lbls)))) {
    return true;
  } else {
    return xaQsInsHasP(tail(ops), lbls);
  }
}

/**
 * Rewrite one function's final IR so every instruction touching a static quote slot first runs `call xa_qs_chk`,
 * which leaves the flags and all registers intact.
 */
export function xaQsRewriteIr(ir: unknown, lbls: unknown, acc: unknown): unknown {
  if ((ir === null)) {
    return reverse(acc);
  } else {
    const ins = head(ir);
    const hit = (pairp(ins) ? xaQsInsHasP(tail(ins), lbls) : null);
    return xaQsRewriteIr(tail(ir), lbls, cons(ins, (al_truthy(hit) ? cons([9n, "xa_qs_chk"], acc) : acc)));
  }
}

/** Resolve non-pair, non-nil, non-small-fixnum atom `x` to `(list lbl tag qmod1 wide-m1 wide-rev1 nwide1)` for `xa-qs-hc-u`. */
// local
function xaQsAtomInfo(x: unknown, qmod: unknown, wideM: unknown, wideRev: unknown, nwide: unknown): unknown {
  if (f64p(x)) {
    const pr = xaCmodAddQuote(x, qmod);
    return [xaObjSym("xq_", head(pr), tail(pr)), 2n, tail(pr), wideM, wideRev, nwide];
  } else if (numberp(x)) {
    if (al_truthy(xaFixnumFits(x))) {
      const hit = (wideM.get(x) ?? null);
      if ((!(hit === null))) {
        return [hit, 2n, qmod, wideM, wideRev, nwide];
      } else {
        const lbl = xaObjSym("xqw_", nwide, qmod);
        return [lbl, 2n, qmod, mapPut(wideM, x, lbl), cons(cons(lbl, (x * 8n)), wideRev), al_wrap((nwide + 1n))];
      }
    } else {
      const pr = xaCmodInternBig(al_str(x), qmod);
      return [xaObjSym("xbig_", head(pr), tail(pr)), 2n, tail(pr), wideM, wideRev, nwide];
    }
  } else if (stringp(x)) {
    if ((al_len(x) === 0n)) {
      return ["rt_val_empty_str", 2n, qmod, wideM, wideRev, nwide];
    } else {
      const pr = xaCmodInternStr(x, qmod);
      return [xaObjSym("xstr_", head(pr), tail(pr)), 4n, tail(pr), wideM, wideRev, nwide];
    }
  } else {
    const low = stringDowncase(al_str(x));
    if (al_equal(low, "t")) {
      return ["rt_val_t", 2n, qmod, wideM, wideRev, nwide];
    } else {
      const pr = xaCmodInternSym(low, qmod);
      return [xaObjSym("xsym_", head(pr), tail(pr)), 2n, tail(pr), wideM, wideRev, nwide];
    }
  }
}

/** Little-endian 8-byte image word for wide fixnum `w` (may exceed fixnum range, split into two 32-bit halves). */
export function xaQsWordBytes(w: unknown): unknown {
  if (((w >= -1152921504606846976n) && (w <= 1152921504606846975n))) {
    return bytesU64(w);
  } else {
    const lo = al_mod(w, 4294967296n);
    const hi = al_mod(al_div((w - lo), 4294967296n), 4294967296n);
    return bytesConcat([bytesU32(lo), bytesU32(hi)]);
  }
}

/** Append packed 8-byte little-endian `[car-w LE32][cdr-w LE32]` onto reversed chunk list `acc`. */
// local
function xaQsPushCell(carW: unknown, cdrW: unknown, acc: unknown): unknown {
  if ((cdrW < 268435456n)) {
    return cons(bytesU64((carW | al_wrap((cdrW << 32n)))), acc);
  } else {
    return cons(bytesU32(cdrW), cons(bytesU32(carW), acc));
  }
}

/**
 * Fused in-place `!map`/`!vec` bottom-up DAG hash-conser for static quotes using unique `(vec)` sentinel `mark`
 * (collision-free since `xa-qs-static-p` rejects vectors), eliminating per-pair vector/HAMT copies and tag conses.
 */
// local
/** @unique srcM: !map, hcF: !map, hcS: !map, misc: !vec */
function xaQsHcU(sq: unknown, rootsRev: unknown, qid: unknown, stk: unknown, wStk: unknown, mark: unknown, srcM: ReadonlyMap<unknown, unknown>, hcF: ReadonlyMap<unknown, unknown>, hcS: ReadonlyMap<unknown, unknown>, misc: readonly unknown[], bytesRev: unknown, ncells: bigint): unknown {
  if ((stk === null)) {
    const roots1 = cons(cons(qid, (head(wStk) >> 3n)), rootsRev);
    if ((sq === null)) {
      return [
        reverse(roots1),
        [
          al_at(misc, 0n),
          srcM,
          al_at(misc, 1n),
          al_at(misc, 2n),
          al_at(misc, 3n),
          al_at(misc, 4n),
          al_at(misc, 5n),
          hcF,
          hcS,
          bytesRev,
          ncells
        ]
      ];
    } else {
      const ent = head(sq);
      return xaQsHcU(tail(sq), roots1, head(ent), [tail(ent)], null, mark, srcM, hcF, hcS, misc, bytesRev, ncells);
    }
  } else {
    const top = head(stk);
    const rem = tail(stk);
    if (al_eq(top, mark)) {
      const cdrW = head(wStk);
      const w1 = tail(wStk);
      const carW = head(w1);
      const w2 = tail(w1);
      const fastP = (al_bool((carW < 1073741824n)) && al_bool((cdrW < 1073741824n)));
      const k = (al_truthy(fastP) ? (al_wrap((carW << 30n)) | cdrW) : ((carW * 4294967296n) + cdrW));
      const hit = (al_truthy(fastP) ? (hcF.get(k) ?? null) : (hcS.get(k) ?? null));
      if ((!(hit === null))) {
        return xaQsHcU(sq, rootsRev, qid, rem, cons((al_wrap((hit << 3n)) | 1n), w2), mark, srcM, hcF, hcS, misc, bytesRev, ncells);
      } else {
        const _chk = (
          (ncells >= 536870912n)
            ? (() => { throw new Error("xa-qs-intern-pair: DAG cell index overflow"); })()
            : null
        );
        return xaQsHcU(sq, rootsRev, qid, rem, cons((al_wrap((ncells << 3n)) | 1n), w2), mark, srcM, (al_truthy(fastP) ? mapPut(hcF, k, ncells) : hcF), (al_truthy(fastP) ? hcS : mapPut(hcS, k, ncells)), misc, xaQsPushCell(carW, cdrW, bytesRev), al_wrap((ncells + 1n)));
      }
    } else if (pairp(top)) {
      return xaQsHcU(sq, rootsRev, qid, cons(head(top), cons(tail(top), cons(mark, rem))), wStk, mark, srcM, hcF, hcS, misc, bytesRev, ncells);
    } else if ((top === null)) {
      return xaQsHcU(sq, rootsRev, qid, rem, cons(7n, wStk), mark, srcM, hcF, hcS, misc, bytesRev, ncells);
    } else if ((numberp(top) && (!f64p(top)) && (top >= -268435456n) && (top <= 268435455n))) {
      const w0 = al_wrap((top * 8n));
      return xaQsHcU(sq, rootsRev, qid, rem, cons(((w0 < 0n) ? (w0 + 4294967296n) : w0), wStk), mark, srcM, hcF, hcS, misc, bytesRev, ncells);
    } else {
      const info = xaQsAtomInfo(top, al_at(misc, 0n), al_at(misc, 3n), al_at(misc, 4n), al_at(misc, 5n));
      const lbl = nth(0n, info);
      const tag = nth(1n, info);
      const m1: readonly unknown[] = vecSet(
        vecSet(vecSet(vecSet(misc, 0n, nth(2n, info)), 3n, nth(3n, info)), 4n, nth(4n, info)),
        5n,
        nth(5n, info)
      ); // !unique
      const hit = (srcM.get(lbl) ?? null);
      if ((!(hit === null))) {
        return xaQsHcU(sq, rootsRev, qid, rem, cons((al_wrap((hit << 3n)) | tag), wStk), mark, srcM, hcF, hcS, m1, bytesRev, ncells);
      } else {
        const idx = al_at(m1, 2n);
        const _chk = (
          (idx >= 536870912n)
            ? (() => { throw new Error("xa-qs-src-word: source table index overflow"); })()
            : null
        );
        const m2: readonly unknown[] = vecSet(vecSet(m1, 1n, cons(lbl, al_at(m1, 1n))), 2n, al_wrap((idx + 1n))); // !unique
        return xaQsHcU(sq, rootsRev, qid, rem, cons((al_wrap((idx << 3n)) | tag), wStk), mark, mapPut(srcM, lbl, idx), hcF, hcS, m2, bytesRev, ncells);
      }
    }
  }
}

/** Hash-cons every static quote of `sq` (`(qid . datum)` entries) into one shared DAG; returns `#(roots-fwd st)`. */
export function xaQsImagesLoop(sq: unknown, rootsRev: unknown, st: unknown): unknown {
  if ((sq === null)) {
    return [reverse(rootsRev), st];
  } else {
    const ent = head(sq);
    const s1 = al_at(st, 1n);
    const s7 = al_at(st, 7n);
    const s8 = al_at(st, 8n);
    const srcM: ReadonlyMap<unknown, unknown> = ((al_len(s1) === 0n) ? new Map() : xaAirCopyToUmap(mapKeys(s1), s1, new Map())); // !unique
    const hcF: ReadonlyMap<unknown, unknown> = ((al_len(s7) === 0n) ? new Map() : xaAirCopyToUmap(mapKeys(s7), s7, new Map())); // !unique
    const hcS: ReadonlyMap<unknown, unknown> = ((al_len(s8) === 0n) ? new Map() : xaAirCopyToUmap(mapKeys(s8), s8, new Map())); // !unique
    const misc: readonly unknown[] = [al_at(st, 0n), al_at(st, 2n), al_at(st, 3n), al_at(st, 4n), al_at(st, 5n), al_at(st, 6n)]; // !unique
    return xaQsHcU(tail(sq), rootsRev, head(ent), [tail(ent)], null, [], srcM, hcF, hcS, misc, al_at(st, 9n), al_at(st, 10n));
  }
}

/** Static quote entries of the emission-ordered quote list `rquos`, kept in order. */
export function xaQsStaticQuos(rquos: unknown, acc: unknown): unknown {
  if ((rquos === null)) {
    return reverse(acc);
  } else if (al_truthy(xaQsStaticP(tail(head(rquos))))) {
    return xaQsStaticQuos(tail(rquos), cons(head(rquos), acc));
  } else {
    return xaQsStaticQuos(tail(rquos), acc);
  }
}

/** Build a map of static quote IDs for O(1) filtering in `xa-qs-eager-quos`. */
export function xaQsQidSet(sq: unknown, m: unknown): unknown {
  if ((sq === null)) {
    return m;
  } else {
    return xaQsQidSet(tail(sq), mapPut(m, head(head(sq)), true));
  }
}

/** The emission-ordered quote list `rquos` without the static entries in `sq-m`: the quotes `xa_init_program` builds. */
export function xaQsEagerQuos(rquos: unknown, sqM: unknown, acc: unknown): unknown {
  if ((rquos === null)) {
    return reverse(acc);
  } else if (sqM.has(head(head(rquos)))) {
    return xaQsEagerQuos(tail(rquos), sqM, acc);
  } else {
    return xaQsEagerQuos(tail(rquos), sqM, cons(head(rquos), acc));
  }
}

/** Prepend wide-fixnum 8-byte data slots onto reversed data accumulator `acc`. */
// local
function xaQsWideItems(ws: unknown, acc: unknown): unknown {
  if ((ws === null)) {
    return acc;
  } else {
    const w = head(ws);
    return xaQsWideItems(tail(ws), cons([48n, xaQsWordBytes(tail(w))], cons([0n, head(w)], acc)));
  }
}

/** Prepend `(root-byte-off+1, &xq_<qid>)` pairs for each static quote onto reversed data accumulator `acc`. */
// local
function xaQsRootItems(roots: unknown, mod: unknown, acc: unknown): unknown {
  if ((roots === null)) {
    return acc;
  } else {
    const r = head(roots);
    return xaQsRootItems(tail(roots), mod, cons(
      [47n, xaObjSym("xq_", head(r), mod)],
      cons([46n, al_wrap((al_wrap((tail(r) * 24n)) + 1n))], acc)
    ));
  }
}

/** Prepend the source table entries (labels in index order) onto `acc`. */
export function xaQsSrcItems(lbls: unknown, acc: unknown): unknown {
  if ((lbls === null)) {
    return acc;
  } else {
    return xaQsSrcItems(tail(lbls), cons([47n, head(lbls)], acc));
  }
}

/**
 * User-data records for the compact global DAG (`xa_qs_state`, wide fixnums, `xa_qs_src`, `xa_qs_roots`, `xqp_all`)
 * followed by the 16-aligned `.bss` target buffer `xa_qs_cells` (moved to NOBITS by `xa-rt-bss-split`).
 */
export function xaQsData(roots: unknown, wideRev: unknown, srcs: unknown, packedBytes: unknown, ncells: unknown, mod: unknown): unknown {
  const bssBytes = (al_wrap((al_wrap((ncells * 24n)) + 15n)) & -16n);
  return reverse(
    (() => {
      const __th_1 = [
        [46n, bssBytes],
        [46n, xaListLen(roots)],
        [46n, ncells],
        [46n, 0n],
        [46n, 0n],
        [46n, 0n],
        [0n, "xa_qs_state"],
        [50n]
      ];
      const __th_2 = xaQsWideItems(reverse(wideRev), __th_1);
      const __th_3 = cons([0n, "xa_qs_src"], __th_2);
      const __th_4 = xaQsSrcItems(srcs, __th_3);
      const __th_5 = cons([0n, "xa_qs_roots"], __th_4);
      const __th_6 = xaQsRootItems(roots, mod, __th_5);
      const __th_7 = cons([0n, "xqp_all"], __th_6);
      const __th_8 = cons([48n, packedBytes], __th_7);
      const __th_9 = cons([51n], __th_8);
      const __th_10 = cons([0n, "xa_qs_cells"], __th_9);
      return cons([49n, bssBytes], __th_10);
    })()
  );
}

/**
 * Append one field unpack of `xa_qs_fix`: load u32 `[rdi+src-off]`, decode tag 1 (DAG cell), 2 (source slot),
 * 4 (static string), or sign-extended small fixnum / nil (7), and store the 64-bit value at `[rdx+dst-off]`.
 */
export function xaQsFixFieldIr(srcOff: unknown, dstOff: unknown, sfx: unknown, acc: unknown): unknown {
  const la = (".Lxa_qs_fa" + sfx);
  const lb = (".Lxa_qs_fb" + sfx);
  const lc = (".Lxa_qs_fc" + sfx);
  const le = (".Lxa_qs_fe" + sfx);
  return xaAsm(
    acc,
    movRm32(0n, 7n, srcOff),
    movRr(9n, 0n),
    andRi(9n, 7n),
    cmpRi(9n, 1n),
    jcc("ne", la),
    shrRi(0n, 3n),
    imulRri(0n, 0n, 24n),
    addRr(0n, 6n),
    addRi(0n, 1n),
    jmp(le),
    label(la),
    cmpRi(9n, 2n),
    jcc("ne", lb),
    shrRi(0n, 3n),
    movRx64(0n, 8n, 0n),
    movRm(0n, 0n, 0n),
    jmp(le),
    label(lb),
    cmpRi(9n, 4n),
    jcc("ne", lc),
    shrRi(0n, 3n),
    movRx64(0n, 8n, 0n),
    addRi(0n, 2n),
    jmp(le),
    label(lc),
    shlRi(0n, 32n),
    sarRi(0n, 32n),
    label(le),
    movMr(2n, dstOff, 0n)
  );
}

/**
 * Raw `xa_qs_chk` / `xa_qs_fix` routines (forward IR). `xa_qs_chk` returns immediately when `[xa_qs_state]` is set;
 * otherwise it takes the spin lock at `[xa_qs_state+8]`, optionally kicks `rt_w2s_qs_pf_kick` on `xa_qs_cells`,
 * runs `xa_qs_fix` to unpack `xqp_all` into `.bss` `xa_qs_cells` and populate all `xq_*` root slots, publishes the
 * flag and unlocks while preserving flags and every register.
 */
export function xaQsRoutinesIr(): unknown {
  const pushfq = bytesByte(156n);
  const popfq = bytesByte(157n);
  const a0 = xaAsm(
    null,
    label("xa_qs_chk"),
    ascii(pushfq),
    push(0n),
    movRrip(0n, "xa_qs_state"),
    testRr(0n, 0n),
    jcc("e", ".Lxa_qs_slow"),
    pop(0n),
    ascii(popfq),
    ret(),
    label(".Lxa_qs_slow"),
    push(3n),
    push(1n),
    push(2n),
    push(6n),
    push(7n),
    push(8n),
    push(9n),
    push(10n),
    push(11n),
    leaRip(3n, "xa_qs_state"),
    movRm(0n, 3n, 16n),
    cmpRi(0n, 1n),
    jcc("ne", ".Lxa_qs_retry"),
    movRgs(0n, 224n),
    push(0n),
    movRr(3n, 4n),
    andRi(4n, -16n),
    leaRip(7n, "xa_qs_state"),
    addRi(7n, 16n),
    leaRip(6n, "xa_qs_cells"),
    movRm(2n, 7n, 24n),
    addRr(2n, 6n),
    call("rt_w2s_qs_pf_kick"),
    movRr(4n, 3n),
    pop(0n),
    movGsr(224n, 0n),
    leaRip(3n, "xa_qs_state"),
    label(".Lxa_qs_retry"),
    movRm(0n, 3n, 0n),
    testRr(0n, 0n),
    jcc("ne", ".Lxa_qs_out"),
    movRi(0n, 0n),
    movRi(1n, 1n),
    lockCmpxchgMr(3n, 8n, 1n),
    jcc("ne", ".Lxa_qs_spin"),
    movRm(0n, 3n, 0n),
    testRr(0n, 0n),
    jcc("ne", ".Lxa_qs_unlock"),
    call("xa_qs_fix"),
    movRi(0n, 1n),
    movMr(3n, 0n, 0n),
    label(".Lxa_qs_unlock"),
    movRi(0n, 0n),
    movMr(3n, 8n, 0n),
    jmp(".Lxa_qs_out"),
    label(".Lxa_qs_spin"),
    pause(),
    jmp(".Lxa_qs_retry"),
    label(".Lxa_qs_out"),
    pop(11n),
    pop(10n),
    pop(9n),
    pop(8n),
    pop(7n),
    pop(6n),
    pop(2n),
    pop(1n),
    pop(3n),
    pop(0n),
    ascii(popfq),
    ret()
  );
  return xaQsFixIr(a0);
}

/**
 * Append leaf `xa_qs_fix` IR onto reversed accumulator `a0` and return the combined forward IR list.
 * Unpacks `xqp_all` into `.bss` `xa_qs_cells` and populates `xa_qs_roots` without touching `rsp`/`rbp`/XMM.
 */
export function xaQsFixIr(a0: unknown): unknown {
  const a1 = xaAsm(
    a0,
    label("xa_qs_fix"),
    leaRip(6n, "xa_qs_cells"),
    movRr(2n, 6n),
    leaRip(7n, "xqp_all"),
    movRm(1n, 3n, 24n),
    leaRip(8n, "xa_qs_src"),
    movRi(11n, 6152n),
    label(".Lxa_qs_cell"),
    testRr(1n, 1n),
    jcc("e", ".Lxa_qs_roots"),
    movMr(2n, 0n, 11n)
  );
  const a2 = xaQsFixFieldIr(4n, 16n, "d", xaQsFixFieldIr(0n, 8n, "a", a1));
  return reverse(
    xaAsm(
      a2,
      addRi(7n, 8n),
      addRi(2n, 24n),
      subRi(1n, 1n),
      jmp(".Lxa_qs_cell"),
      label(".Lxa_qs_roots"),
      leaRip(7n, "xa_qs_roots"),
      movRm(1n, 3n, 32n),
      label(".Lxa_qs_rloop"),
      testRr(1n, 1n),
      jcc("e", ".Lxa_qs_done"),
      movRm(0n, 7n, 0n),
      addRr(0n, 6n),
      movRm(9n, 7n, 8n),
      movMr(9n, 0n, 0n),
      addRi(7n, 16n),
      subRi(1n, 1n),
      jmp(".Lxa_qs_rloop"),
      label(".Lxa_qs_done"),
      ret()
    )
  );
}

/**
 * Startup IR run first in `xa_init_program` when the global DAG has 64Ki+ cells: it calls `rt_w2s_qs_prefault`
 * over the `.bss` cell buffer `[xa_qs_cells, xa_qs_cells + bss_bytes)`.
 */
export function xaQsPrefaultIr(): unknown {
  return reverse(
    xaAsm(
      null,
      leaRip(7n, "xa_qs_state"),
      addRi(7n, 16n),
      leaRip(6n, "xa_qs_cells"),
      movRm(2n, 7n, 24n),
      addRr(2n, 6n),
      call("rt_w2s_qs_prefault")
    )
  );
}

/**
 * `xa-air-m4b-compile-init-program` for the par-fused M4b paths, whose workers rewrote every static quote slot load
 * (`xa-qs-rewrite-ir`). Returns `((cmod . sst) . qs-data)`: static quotes are hash-consed into one compact global
 * DAG unpacked lazily into `.bss` `xa_qs_cells`, while small quotes stay in `xa_init_program`.
 */
export function xaAirM4bCompileInitProgramQs(cmod: unknown, topFn: unknown, sst: unknown): unknown {
  const qmod0 = xaCmodUpd(cmod, _code, null, _cold, null);
  const sq = xaQsStaticQuos(reverse(xaCmodXcmquos(qmod0)), null);
  if ((sq === null)) {
    return cons(xaAirM4bInitProgramCore(qmod0, reverse(xaCmodXcmquos(qmod0)), topFn, sst, null), null);
  } else {
    const st0 = [qmod0, new Map(), null, 0n, new Map(), null, 0n, new Map(), new Map(), null, 0n];
    const ir = xaQsImagesLoop(sq, null, st0);
    const st1 = al_at(ir, 1n);
    const qmod1 = al_at(st1, 0n);
    const ncells = al_at(st1, 10n);
    const preIr = (al_truthy(xaQsPrefaultP(ncells)) ? xaQsPrefaultIr() : null);
    const eager = xaQsEagerQuos(reverse(xaCmodXcmquos(qmod1)), xaQsQidSet(sq, new Map()), null);
    const ipr = xaAirM4bInitProgramCore(qmod1, eager, topFn, sst, preIr);
    const sst2 = xaStreamAddIr(xaQsRoutinesIr(), 4194304n, tail(ipr));
    const packed = bytesConcat(reverse(al_at(st1, 9n)));
    return cons(
      cons(head(ipr), sst2),
      xaQsData(al_at(ir, 0n), al_at(st1, 5n), reverse(al_at(st1, 2n)), packed, ncells, qmod1)
    );
  }
}

/** Build pooled AOT data, then append the separately laid-out static quote images when present. */
export function xaAirM4bUserDataQs(mod: unknown, qsd: unknown): unknown {
  const data = xaBuildUserDataPooled(mod);
  if ((qsd === null)) {
    return data;
  } else {
    return xaAppendFast(data, qsd);
  }
}

/** Compile `xa_init_program` for M4b ELF binaries, honoring `rt_opt_sbworker` skip and 16-byte stack alignment. */
export function xaAirM4bCompileInitProgram(cmod: unknown, topFn: unknown, sst: unknown): unknown {
  const qmod0 = xaCmodUpd(cmod, _code, null, _cold, null);
  return xaAirM4bInitProgramCore(qmod0, reverse(xaCmodXcmquos(qmod0)), topFn, sst, null);
}

/**
 * Init program body over the code-reset module `qmod0`, building the emission-ordered quotes `rquos`; the forward
 * IR `pre-ir` runs right after the prologue, before symbol interning.
 */
export function xaAirM4bInitProgramCore(qmod0: unknown, rquos: unknown, topFn: unknown, sst: unknown, preIr: unknown): unknown {
  const initregs = [3n, 14n, 15n];
  const ctx0 = makeXaFnctx("", "", null, null, 0n, 0n, null, null, null, null, null, initregs, 0n, null);
  if ((xaListLen(rquos) >= 16n)) {
    const pi = xaInitPreinternQuotes(rquos, 0n, 0n, 0n, null, qmod0);
    const maxs = nth(0n, pi);
    const totw = nth(1n, pi);
    const wquos = nth(2n, pi);
    const smod2 = nth(3n, pi);
    const nslots0 = (3n + maxs);
    const nslots = (((nslots0 & 1n) === 0n) ? al_wrap((nslots0 + 1n)) : nslots0);
    const objpfx = xaCmodXcmobjpfx(smod2);
    const pbuf0 = xaAsm(null, label("xa_init_program"));
    const pbuf1 = xaRtProWith(nslots, 0n, pbuf0);
    const pbuf2 = xaInitSymsBuf(reverse(xaCmodXcmsymord(smod2)), objpfx, xaRevPrepend(preIr, pbuf1));
    const pbuf3 = xaInitBigsBuf(reverse(xaCmodXcmbigord(smod2)), objpfx, pbuf2);
    const sst1 = xaStreamAddIr(xaPeepholeForMod(reverse(pbuf3), smod2), 4194304n, sst);
    const sst2 = xaInitStreamParQuotes(wquos, rquos, totw, 0n, xaCmodO2P(smod2), smod2, 4194304n, sst1);
    const fbuf = xaAsm(null, call("rt_freeze_const_globals"));
    const topcode = ((xaCmodXcmtops(smod2) === null) ? null : xaAsm(null, call(("xfn_" + topFn))));
    const tpr = xaEmitInitTopcode(topcode, true, smod2, fbuf);
    const smod2b = tail(tpr);
    const tbuf = xaRtEpiOnto(head(tpr));
    const sst3 = xaStreamAddIr(xaPeepholeForMod(reverse(tbuf), smod2b), 4194304n, sst2);
    const smod3 = xaCmodUpd(smod2b, _code, null);
    return cons(smod3, sst3);
  } else {
    const rq = xaInitQuotesLoop(rquos, ctx0, qmod0);
    const ctx2 = head(rq);
    const qmod1 = tail(rq);
    const quocode = reverse(xaCmodXcmcode(qmod1));
    const smod2 = xaCmodUpd(qmod1, _code, null);
    const objpfx = xaCmodXcmobjpfx(smod2);
    const nslots0 = (3n + xaFnctxXfcmaxslot(ctx2));
    const nslots = (((nslots0 & 1n) === 0n) ? al_wrap((nslots0 + 1n)) : nslots0);
    const buf = xaAsm(null, label("xa_init_program"));
    const buf_2 = xaRtProWith(nslots, 0n, buf);
    const buf_3 = xaInitSymsBuf(reverse(xaCmodXcmsymord(smod2)), objpfx, xaRevPrepend(preIr, buf_2));
    const buf_4 = xaInitBigsBuf(reverse(xaCmodXcmbigord(smod2)), objpfx, buf_3);
    const buf_5 = xaRevPrepend(quocode, buf_4);
    const buf_6 = xaAsm(buf_5, call("rt_freeze_const_globals"));
    const topcode = ((xaCmodXcmtops(smod2) === null) ? null : xaAsm(null, call(("xfn_" + topFn))));
    const tpr = xaEmitInitTopcode(topcode, true, smod2, buf_6);
    const smod2b = tail(tpr);
    const buf_7 = xaRtEpiOnto(head(tpr));
    const opt = xaPeepholeForMod(reverse(buf_7), smod2b);
    const sst2 = xaStreamAddIr(opt, 4194304n, sst);
    const smod3 = xaCmodUpd(smod2b, _code, null);
    return cons(smod3, sst2);
  }
}

/** Resolve referenced builtin closure labels (`rt_clo_*`) to their underlying runtime function names as tree-shaking roots. */
export function xaAirM4bBcloTargetFns(refs: unknown, tbl: unknown, acc: unknown): unknown {
  if ((refs === null)) {
    return acc;
  } else {
    const hit = xaSbGet(head(refs), tbl);
    if ((hit === null)) {
      return xaAirM4bBcloTargetFns(tail(refs), tbl, acc);
    } else {
      return xaAirM4bBcloTargetFns(tail(refs), tbl, cons(nth(0n, tail(hit)), acc));
    }
  }
}

/** Deduplicate a concatenated list of builtin closure label names while preserving first-seen order. */
export function xaAirM4bMergeBclosLoop(xs: unknown, seen: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return reverse(acc);
  } else {
    const x = head(xs);
    if ((xaSbGet(x, seen) === null)) {
      return xaAirM4bMergeBclosLoop(tail(xs), xaSbPut(x, true, seen), cons(x, acc));
    } else {
      return xaAirM4bMergeBclosLoop(tail(xs), seen, acc);
    }
  }
}

/** Merge two builtin-closure reference lists without duplicates. */
export function xaAirM4bMergeBclos(a: unknown, b: unknown): unknown {
  return xaAirM4bMergeBclosLoop(xaAppendFast(a, b), new Map(), null);
}

/** Runtime functions the fixed M4b trampolines, startup and CLI paths call in every static ELF, whatever the program. */
export function xaAirM4bStaticRtRoots(): unknown {
  return [
    "rt_gc_run",
    "rt_intern_buf",
    "rt_err_notfn",
    "rt_err_arity",
    "rt_err_arity_clo",
    "rt_err_type",
    "rt_err_i64_val",
    "rt_err_catch_depth",
    "rt_fatal_str",
    "rt_b_vec",
    "rt_arena_unwind_to",
    "rt_arena_unwind_to_depth",
    "rt_sigaction_ign_pipe",
    "rt_init_main_stk",
    "rt_w1s_init_heap",
    "rt_freeze_const_globals",
    "rt_find_export",
    "rt_write_cstr",
    "rt_write_all",
    "rt_w1s_str_from_cstr",
    "rt_b_cons",
    "rt_b_reverse",
    "rt_prim_oob",
    "rt_sb_stack_err",
    "rt_alloc",
    "rt_alloc_slow",
    "rt_rem_slot",
    "rt_cli_env_telemetry",
    "rt_print_profile"
  ];
}

/** Minimal startup roots for compact shaken static ELFs (`dd-p` adds `m4b_parse_cli_dashdash` deps when `cli-args` is live). */
export function xaAirM4bStaticRtRootsCompact(ddP: unknown): unknown {
  const base = [
    "rt_intern_buf",
    "rt_freeze_const_globals",
    "rt_sigaction_ign_pipe",
    "rt_init_main_stk",
    "rt_w1s_init_heap",
    "rt_find_export",
    "rt_write_cstr",
    "rt_write_all",
    "rt_cli_env_telemetry",
    "rt_print_profile",
    "rt_fatal_str",
    "rt_call_clo"
  ];
  if (al_truthy(ddP)) {
    return cons("rt_w1s_str_from_cstr", cons("rt_b_cons", base));
  } else {
    return base;
  }
}

/** Runtime calls only the generic startup dispatcher emits; an exported xa-cli-main already owns argument handling. */
export function xaAirM4bGenericCliRoots(): unknown {
  return [
    "rt_cstr_to_num",
    "rt_b_parse_lisp",
    "rt_cli_args_list",
    "rt_apply_list",
    "rt_w1s_str_from_cstr",
    "rt_b_cons",
    "rt_b_reverse",
    "rt_cli_file_arg",
    "rt_cli_aln_file_arg",
    "rt_cli_aln_manifest",
    "rt_cli_validate_flags",
    "rt_cli_run_repl",
    "rt_cli_run_comp_daemon",
    "rt_cli_emit_result"
  ];
}

/** Check every exported function in `names` against `funs`: mode `'zero` requires arity == 0, `'repl` checks arity == 2 or -1. */
// local
function xaAirM4bExportsArityLoop(names: unknown, cmod: unknown, funs: unknown, mode: unknown): unknown {
  if ((names === null)) {
    return al_eq(mode, sym("zero"));
  } else {
    const nm = head(names);
    if ((!(al_truthy(xaAirM4bExportP(cmod, nm))))) {
      return xaAirM4bExportsArityLoop(tail(names), cmod, funs, mode);
    } else {
      const rec = xaSbGetVal(nm, funs);
      const ar = (pairp(rec) ? nth(1n, rec) : -1n);
      if (al_eq(mode, sym("zero"))) {
        if ((numberp(ar) && (ar === 0n))) {
          return xaAirM4bExportsArityLoop(tail(names), cmod, funs, mode);
        } else {
          return null;
        }
      } else if ((numberp(ar) && ((ar === 2n) || (ar === -1n)))) {
        return true;
      } else {
        return xaAirM4bExportsArityLoop(tail(names), cmod, funs, mode);
      }
    }
  }
}

/** True when every exported function in `cmod` has fixed arity 0 (so CLI argument flags cannot invoke any export). */
export function xaAirM4bExportsAllZeroP(cmod: unknown): unknown {
  return (
    (!(cmod === null))
      ? xaAirM4bExportsArityLoop(xaCmodXcmfunord(cmod), cmod, xaCmodXcmfuns(cmod), sym("zero"))
      : null
  );
}

/** True when at least one exported function in `cmod` can serve as a 2-arg `--repl-step` handler (arity 2 or variadic). */
export function xaAirM4bExportsHasReplStepP(cmod: unknown): unknown {
  return (
    (!(cmod === null))
      ? xaAirM4bExportsArityLoop(xaCmodXcmfunord(cmod), cmod, xaCmodXcmfuns(cmod), sym("repl"))
      : null
  );
}

/** Compute the shaken x86-64 trampoline bitmask from `cli-main-p`, kept runtime set `rt-kept`, `u-refs`, and `bclo-refs0`. */
export function xaAirM4bTrampMaskFromKept(cliMainP: unknown, rtKept: unknown, uRefs: unknown, bcloRefs0: unknown): unknown {
  const m0 = (al_truthy(cliMainP) ? 1n : 0n);
  const m1 = (al_truthy(xaSbHasP("rt_gc_run", rtKept)) ? (m0 | 2n) : m0);
  const tryP = al_or(
    xaSbHasP("rt_b_xa_try", rtKept),
    () => al_or(
      xaAirRtRefsUseTryP(uRefs),
      () => al_or(
        xaSbHasP("rt_w2p_try_fresh_arena", rtKept),
        () => xaSbHasP("rt_w2p_exec_future_inline_try", rtKept)
      )
    )
  );
  const catchP = (
    (!al_truthy(tryP))
      ? al_or(
        xaSbHasP("rt_catch_barrier", rtKept),
        () => al_or(
          xaSbHasP("rt_unwind_return", rtKept),
          () => al_or(
            xaSbHasP("rt_bad_ret", rtKept),
            () => al_or(
              xaSbHasP("rt_w2p_call_clo_barrier", rtKept),
              () => al_or(
                xaAirRtInListP("rt_catch_barrier", uRefs),
                () => xaAirRtInListP("rt_unwind_return", uRefs)
              )
            )
          )
        )
      )
      : null
  );
  const m2 = (al_truthy(tryP) ? (m1 | 4n) : (al_truthy(catchP) ? (m1 | 1024n) : m1));
  const m3 = (
    (al_truthy(xaSbHasP("rt_clone_thread", rtKept)) ||
      al_truthy(xaSbHasP("rt_pal_spawn_thread", rtKept)) ||
      al_truthy(xaSbHasP("rt_pal_thread_spawn", rtKept)))
      ? (m2 | 8n)
      : m2
  );
  const m4 = (
    (al_truthy(xaSbHasP("rt_tail_guard", rtKept)) ||
      al_truthy(xaSbHasP("rt_tail_guard_chk", rtKept)) ||
      al_truthy(xaAirRtInListP("rt_tail_guard", uRefs)))
      ? (m3 | 32n)
      : m3
  );
  const m5 = (
    (al_truthy(xaSbHasP("rt_call_clo_vec", rtKept)) ||
      al_truthy(xaSbHasP("rt_b_apply", rtKept)) ||
      al_truthy(xaSbHasP("rt_w1s_apply", rtKept)) ||
      al_truthy(xaSbHasP("rt_apply_list", rtKept)) ||
      al_truthy(xaSbHasP("rt_apply_list_plain", rtKept)) ||
      al_truthy(xaSbHasP("rt_w2p_task_vec_entry", rtKept)) ||
      al_truthy(xaSbHasP("rt_call_clo_task_vec", rtKept)))
      ? (m4 | 64n)
      : m4
  );
  const m6 = (
    (al_truthy(xaSbHasP("rt_b_cli_args", rtKept)) ||
      al_truthy(xaAirRtInListP("rt_b_cli_args", uRefs)) ||
      al_truthy(xaAirRtInListP("rt_clo_cli_args", bcloRefs0)))
      ? (m5 | 128n)
      : m5
  );
  const sbljP = (
    al_truthy(tryP)
      ? tryP
      : al_or(
        xaSbHasP("rt_fatal_str", rtKept),
        () => al_or(
          xaSbHasP("rt_b_error", rtKept),
          () => al_or(
            xaSbHasP("rt_w2s_error_uncaught", rtKept),
            () => al_or(
              xaSbHasP("rt_sb_longjmp", rtKept),
              () => al_or(xaSbHasP("rt_jit_invoke_tramp", rtKept), () => xaSbHasP("rt_w2p_actor_catch", rtKept))
            )
          )
        )
      )
  );
  const m7 = (al_truthy(sbljP) ? (m6 | 256n) : m6);
  if ((al_truthy(xaSbHasP("rt_crc32c_raw", rtKept)) || al_truthy(xaSbHasP("rt_crc32c_hw", rtKept)))) {
    return (m7 | 512n);
  } else {
    return m7;
  }
}

/** Prove the startup lookup for export name `nm` succeeds using the exact export rules of `xa-build-user-data`. */
export function xaAirM4bExportP(cmod: unknown, nm: unknown): unknown {
  return (
    al_truthy(xaSbHasP(nm, xaCmodXcmfuns(cmod)))
      ? (
        al_truthy(xaStrInListP(nm, xaCmodXcmfunord(cmod)))
          ? (() => {
            const exps = xaCmodXcmexports(cmod);
            if ((exps === null)) {
              return al_bool((xaSbGetVal(nm, xaCmodXcmlocals(cmod)) === null));
            } else {
              return xaStrInListP(nm, exps);
            }
          })()
          : null
      )
      : null
  );
}

/** Prove the startup lookup succeeds using the same export rules as xa-build-user-data, not mere name presence. */
export function xaAirM4bMainExportP(cmod: unknown): unknown {
  return xaAirM4bExportP(cmod, "xa-cli-main");
}

/** True when `cmod` exports both `--compile-daemon` hooks (`xa-daemon-prefix` and `xa-daemon-compile`). */
export function xaAirM4bDaemonExportP(cmod: unknown): unknown {
  return (
    al_truthy(xaAirM4bExportP(cmod, "xa-daemon-prefix"))
      ? xaAirM4bExportP(cmod, "xa-daemon-compile")
      : null
  );
}

/** Build the set of runtime functions directly called by M4b trampolines, quote/bignum init, and builtin closures for RT tree-shaking. */
export function xaAirM4bExtraRootsOpts(cmod: unknown, bcloRefs: unknown, bcloTbl: unknown, usesJitP: unknown): unknown {
  const base = xaAirM4bStaticRtRoots();
  const r0a = (al_truthy(xaAirM4bMainExportP(cmod)) ? base : xaRevPrepend(xaAirM4bGenericCliRoots(), base));
  const r0 = (
    al_truthy(usesJitP)
      ? cons("rt_sandbox_worker_main", cons("rt_w2s_jit_cli_exec", cons("rt_w2s_jit_cli_cleanup", r0a)))
      : r0a
  );
  const __th_1 = ((xaCmodXcmbigord(cmod) === null) ? r0 : cons("rt_cstr_to_num", r0));
  const __th_2 = xaAirRtScanQuosRoots(xaCmodXcmquos(cmod), null, __th_1);
  return xaAirM4bBcloTargetFns(bcloRefs, bcloTbl, __th_2);
}

/** True when the shaken runtime retains any SHA-256 routine that calls `rt_sha256_blocks_shani`. */
// local
function xaRtShaniNeededP(rtNames: unknown): unknown {
  return xaAirM4bRtShaniNeededP(rtNames);
}

/**
 * Emit minimal fallback stubs for shaken-out JIT/sandbox CLI entrypoints (`rt_sandbox_worker_main`, `rt_w2s_jit_cli_*`) in non-JIT M4b builds.
 * `rt-names` is the name -> t membership map of the kept runtime routines.
 */
export function xaAirM4bNonjitStubsIr(rtNames: unknown): unknown {
  const a0 = null;
  const a1 = (
    (xaSbHasP("rt_sandbox_worker_main", rtNames) === null)
      ? xaAsm(a0, label("rt_sandbox_worker_main"), movRi(7n, 1n), movRi(0n, 231n), syscall())
      : a0
  );
  const a2 = (
    (!(al_truthy(xaSbHasP("rt_w2s_jit_cli_exec", rtNames)) ||
      al_truthy(xaSbHasP("rt_aot_jit_cli_exec", rtNames))))
      ? xaAsm(a1, label("rt_w2s_jit_cli_exec"), movRi(7n, 1n), movRi(0n, 231n), syscall())
      : a1
  );
  const a3 = (
    (xaSbHasP("rt_w2s_jit_cli_cleanup", rtNames) === null)
      ? xaAsm(a2, label("rt_w2s_jit_cli_cleanup"), ret())
      : a2
  );
  const base = reverse(xaAirM4bStandaloneJitStubs(xaAirRtStandaloneJitAlts(), rtNames, a3));
  const withShani = (
    al_truthy(xaRtShaniNeededP(rtNames))
      ? xaAppendFast(base, reverse(xaAirM4bTrampShaniOnlyIr(null)))
      : base
  );
  const withAead = (al_truthy(xaRtAeadNeededP(rtNames)) ? xaAppendFast(withShani, xaRtAeadX64Ir()) : withShani);
  const withEcc = (al_truthy(xaRtEccNeededP(rtNames)) ? xaAppendFast(withAead, xaRtEccX64Ir()) : withAead);
  const withModexp = (al_truthy(xaRtModexpNeededP(rtNames)) ? xaAppendFast(withEcc, xaRtModexpX64Ir()) : withEcc);
  if (al_truthy(xaRtFfiBmi2NeededP(rtNames))) {
    return xaAppendFast(withModexp, xaRtFfiBmi2X64Ir());
  } else {
    return withModexp;
  }
}

/** Emit the 16 `rt_err_i64_r0..15` compatibility stubs jumping to `rt_err_not_num` for JIT-emitted code in M4b binaries. */
export function xaAirM4bJitErrI64Stubs(i: unknown, acc: unknown): unknown {
  if ((i > 15n)) {
    return acc;
  } else {
    return xaAirM4bJitErrI64Stubs((i + 1n), xaAsm(acc, label(("rt_err_i64_r" + al_str(i))), jmp("rt_err_not_num")));
  }
}

/** Emit JIT runtime compatibility bridges (`rt_bytes_notstr`, `rt_cons_slow`, `rt_f64_xmm0_to_int`, `rt_err_i64_r*`) and AEAD + ECC HW leaves for M4b. */
export function xaAirM4bJitCompatIr(): unknown {
  return xaAppendFast(
    reverse(
      xaAirM4bJitErrI64Stubs(0n, xaAsm(
        null,
        label("rt_bytes_notstr"),
        jmp("rt_err_not_str"),
        label("rt_f64_xmm0_to_int"),
        movqRx(1n, 0n),
        shrRi(1n, 52n),
        andRi(1n, 2047n),
        cmpRi(1n, 2047n),
        jcc("e", "rt_err_type"),
        cvttsd2siRx(7n, 0n),
        movRi(1n, 1n),
        shlRi(1n, 63n),
        cmpRr(7n, 1n),
        jcc("ne", "rt_i64_to_val"),
        movqRx(1n, 0n),
        movRi(2n, 50144n),
        shlRi(2n, 48n),
        cmpRr(1n, 2n),
        jcc("ne", "rt_err_type"),
        jmp("rt_i64_to_val")
      ))
    ),
    xaAppendFast(
      reverse(xaAirM4bTrampShaniOnlyIr(null)),
      xaAppendFast(
        xaRtAeadX64Ir(),
        xaAppendFast(xaRtEccX64Ir(), xaAppendFast(xaRtModexpX64Ir(), xaRtFfiBmi2X64Ir()))
      )
    )
  );
}

/** Append unseen string references from `xs` into `acc` while updating the deduplication map `seen`. */
export function xaAirM4bDedupRefsLoop(xs: unknown, seen: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return cons(seen, acc);
  } else {
    const x = head(xs);
    if ((stringp(x) && (xaSbGet(x, seen) === null))) {
      return xaAirM4bDedupRefsLoop(tail(xs), xaSbPut(x, true, seen), cons(x, acc));
    } else {
      return xaAirM4bDedupRefsLoop(tail(xs), seen, acc);
    }
  }
}

/** Scan newly prepended prefix `[cur .. stop)` of a bclo accumulator for full-runtime references in O(delta). */
// local
function xaAirM4bAnyFullRtUntilP(cur: unknown, stop: unknown): unknown {
  if (((cur === null) || al_eq(cur, stop))) {
    return null;
  } else if (al_truthy(xaAirM4bFullRuntimeRefP(head(cur)))) {
    return true;
  } else {
    return xaAirM4bAnyFullRtUntilP(tail(cur), stop);
  }
}

/**
 * Lower one fused worker chunk `hfuncs` through H-opt -> H2L -> L-opt -> optional `--profile` fid tag,
 * collecting runtime-shaker refs, builtin-closure refs, and JIT usage while returning `(list lfuncs jit bseen bacc rt-acc)`.
 */
// local
function xaAirM4bParFusedLowerLoop(hfuncs: unknown, dataKinds: unknown, bcloTbl: unknown, jitP: unknown, bcloSeen: unknown, bcloAcc: unknown, rtSeen: unknown, rtAcc: unknown, pctx: unknown, kdCtx: unknown, acc: unknown): unknown {
  if ((hfuncs === null)) {
    return [reverse(acc), jitP, bcloSeen, bcloAcc, rtAcc];
  } else {
    const it = head(hfuncs);
    const afn3 = (
      al_eq(head(it), sym("ptw-l"))
        ? xaAirOptLFnPost(xaAirOptKdApplyOne(tail(it), kdCtx))
        : xaAirOptLFn(xaAirOptKdApplyOne(xaAirH2lFnWithData(xaAirOptHFnDk(it, dataKinds), dataKinds), kdCtx))
    );
    const afn4 = ((pctx === null) ? afn3 : xaAirAttachProfFidOne(afn3, head(pctx), tail(pctx)));
    const blks = xaAirFnBlocks(afn3);
    const nb = xaAirVNblks(blks);
    const fnRefs = (al_truthy(jitP) ? null : xaAirRtShakeScanBlks(blks, 0n, nb, null));
    const br = (
      al_truthy(jitP)
        ? cons(bcloSeen, bcloAcc)
        : xaAirRtCollectBlksBclos(blks, 0n, nb, bcloTbl, bcloSeen, bcloAcc)
    );
    const nbSeen = head(br);
    const nbAcc = tail(br);
    const jit1 = (
      al_truthy(jitP)
        ? jitP
        : al_or(
          xaAirRtJitFnNameP(xaAirFnName(afn3)),
          () => al_or(xaAirM4bAnyFullRuntimeRefP(fnRefs), () => xaAirM4bAnyFullRtUntilP(nbAcc, bcloAcc))
        )
    );
    const rr = (al_truthy(jit1) ? cons(rtSeen, rtAcc) : xaAirM4bDedupRefsLoop(fnRefs, rtSeen, rtAcc));
    return xaAirM4bParFusedLowerLoop(tail(hfuncs), dataKinds, bcloTbl, jit1, nbSeen, nbAcc, head(rr), tail(rr), pctx, kdCtx, cons(afn4, acc));
  }
}

/** Compile and stream already-lowered chunk `lfuncs` with chunk-wide GC and no-heap-regs facts. */
// local
function xaAirM4bParFusedBeLoop(lfuncs: unknown, fnLblMap: unknown, dataMap: unknown, mod: unknown, sst: unknown, sdefs: unknown, target: unknown, nogcFns: unknown, nhrCtx: unknown): unknown {
  if ((lfuncs === null)) {
    return [mod, sst, sdefs];
  } else {
    const res = xaBeX64CompileFnWithFactsNhr(
      head(lfuncs),
      fnLblMap,
      dataMap,
      mod,
      null,
      null,
      target,
      null,
      nogcFns,
      nhrCtx
    );
    if (al_truthy(xaAirErrP(res))) {
      throw new Error(tail(res));
    } else {
      const payload = tail(res);
      const irList = nth(0n, payload);
      const newMod = nth(1n, payload);
      const opt0 = xaPeepholeO2(irList);
      const qsl = xaQsNewLbls(xaCmodXcmquos(newMod), xaCmodXcmquos(mod), newMod, null);
      const opt = ((qsl === null) ? opt0 : xaQsRewriteIr(opt0, qsl, null));
      const streamed = xaParStreamFn(opt, sst, sdefs);
      const nsst = head(streamed);
      const nsdefs = tail(streamed);
      return xaAirM4bParFusedBeLoop(tail(lfuncs), fnLblMap, dataMap, xaParResetCode(newMod), nsst, nsdefs, target, nogcFns, nhrCtx);
    }
  }
}

/**
 * Streaming 1-pass fused M4b worker loop for large chunks (>32 fns): drops each AIR-L function immediately after
 * codegen so nursery/GC pressure stays O(1), while still unlocking local no-heap-regs via a hoisted target descriptor.
 */
// local
function xaAirM4bParFusedStreamLoop(hfuncs: unknown, dataKinds: unknown, fnLblMap: unknown, dataMap: unknown, bcloTbl: unknown, mod: unknown, sst: unknown, sdefs: unknown, target: unknown, nhrCtx: unknown, jitP: unknown, bcloSeen: unknown, bcloAcc: unknown, rtSeen: unknown, rtAcc: unknown, pctx: unknown, kdCtx: unknown): unknown {
  if ((hfuncs === null)) {
    return [mod, sst, sdefs, jitP, bcloSeen, bcloAcc, rtAcc];
  } else {
    const it = head(hfuncs);
    const afn3 = (
      al_eq(head(it), sym("ptw-l"))
        ? xaAirOptLFnPost(xaAirOptKdApplyOne(tail(it), kdCtx))
        : xaAirOptLFn(xaAirOptKdApplyOne(xaAirH2lFnWithData(xaAirOptHFnDk(it, dataKinds), dataKinds), kdCtx))
    );
    const afn4 = ((pctx === null) ? afn3 : xaAirAttachProfFidOne(afn3, head(pctx), tail(pctx)));
    const blks = xaAirFnBlocks(afn3);
    const nb = xaAirVNblks(blks);
    const fnRefs = (al_truthy(jitP) ? null : xaAirRtShakeScanBlks(blks, 0n, nb, null));
    const br = (
      al_truthy(jitP)
        ? cons(bcloSeen, bcloAcc)
        : xaAirRtCollectBlksBclos(blks, 0n, nb, bcloTbl, bcloSeen, bcloAcc)
    );
    const nbSeen = head(br);
    const nbAcc = tail(br);
    const jit1 = (
      al_truthy(jitP)
        ? jitP
        : al_or(
          xaAirRtJitFnNameP(xaAirFnName(afn3)),
          () => al_or(xaAirM4bAnyFullRuntimeRefP(fnRefs), () => xaAirM4bAnyFullRtUntilP(nbAcc, bcloAcc))
        )
    );
    const rr = (al_truthy(jit1) ? cons(rtSeen, rtAcc) : xaAirM4bDedupRefsLoop(fnRefs, rtSeen, rtAcc));
    const res = xaBeX64CompileFnWithFactsNhr(afn4, fnLblMap, dataMap, mod, null, null, target, null, null, nhrCtx);
    if (al_truthy(xaAirErrP(res))) {
      throw new Error(tail(res));
    } else {
      const payload = tail(res);
      const irList = nth(0n, payload);
      const newMod = nth(1n, payload);
      const opt0 = xaPeepholeO2(irList);
      const qsl = xaQsNewLbls(xaCmodXcmquos(newMod), xaCmodXcmquos(mod), newMod, null);
      const opt = ((qsl === null) ? opt0 : xaQsRewriteIr(opt0, qsl, null));
      const streamed = xaParStreamFn(opt, sst, sdefs);
      const nsst = head(streamed);
      const nsdefs = tail(streamed);
      return xaAirM4bParFusedStreamLoop(tail(hfuncs), dataKinds, fnLblMap, dataMap, bcloTbl, xaParResetCode(newMod), nsst, nsdefs, target, nhrCtx, jit1, nbSeen, nbAcc, head(rr), tail(rr), pctx, kdCtx);
    }
  }
}

/**
 * Fused M4b worker inner loop: uses 2-pass chunk-wide nogc/no-heap-regs GFP for small chunks (<=32 fns) and
 * 1-pass zero-retention streaming with hoisted local no-heap-regs for large chunks.
 */
export function xaAirM4bParFusedChunkLoop(hfuncs: unknown, dataKinds: unknown, fnLblMap: unknown, dataMap: unknown, bcloTbl: unknown, mod: unknown, sst: unknown, sdefs: unknown, target: unknown, jitP: unknown, bcloSeen: unknown, bcloAcc: unknown, rtSeen: unknown, rtAcc: unknown, pctx: unknown, kdCtx: unknown): unknown {
  if ((xaListLen(hfuncs) > 32n)) {
    return xaAirM4bParFusedStreamLoop(hfuncs, dataKinds, fnLblMap, dataMap, bcloTbl, mod, sst, sdefs, target, cons(sym("local"), xaAirRaTargetX64ForNhr(target)), jitP, bcloSeen, bcloAcc, rtSeen, rtAcc, pctx, kdCtx);
  } else {
    const lr = xaAirM4bParFusedLowerLoop(hfuncs, dataKinds, bcloTbl, jitP, bcloSeen, bcloAcc, rtSeen, rtAcc, pctx, kdCtx, null);
    const lfuncs = nth(0n, lr);
    const nogcFns = xaBeX64ComputeNogcFns(lfuncs);
    const nhrCtx = xaBeX64MkNhrCtx(lfuncs, target);
    const br = xaAirM4bParFusedBeLoop(lfuncs, fnLblMap, dataMap, mod, sst, sdefs, target, nogcFns, nhrCtx);
    return [nth(0n, br), nth(1n, br), nth(2n, br), nth(1n, lr), nth(2n, lr), nth(3n, lr), nth(4n, lr)];
  }
}

/** Whether source-level instrumentation requires preserving M4b calls as written. */
export function xaAirM4bNoInlineP(cmod: unknown, prof: unknown): unknown {
  return (al_truthy(prof) ? prof : al_or(xaCmodTraceFn(cmod), () => xaCmodContractsP(cmod)));
}

/** Find private inlinees using the -O2 inliner's 95-node AST screen, without admitting a self-recursive peel. */
export function xaAirM4bInlineCandidates(names: unknown, funs: unknown, counts: unknown, utbl: unknown, acc: unknown): unknown {
  if ((names === null)) {
    return acc;
  } else {
    const name = head(names);
    const count = xaO2CcGet(name, counts);
    const rec = xaSbGetVal(name, funs);
    const body = nth(3n, rec);
    const uniq = tail(xaUqUtblGet(name, utbl));
    const cost = (
      ((count > 0n) &&
        (count <= 3n) &&
        (nth(1n, rec) <= 6n) &&
        pairp(body) &&
        (tail(body) === null) &&
        (uniq === null))
        ? xaO2InlineAstLoop(body, name, funs, 0n, 0n, 0n)
        : null
    );
    return xaAirM4bInlineCandidates(tail(names), funs, counts, utbl, (
      (al_truthy(cost) && (nth(1n, cost) === 0n) && ((count === 1n) || (head(cost) <= 35n)))
        ? mapPut(acc, name, count)
        : acc
    ));
  }
}

/**
 * Thin inlinee screen over every definition the private screen did not pick: called at least once, non-recursive, at
 * most 8 parameters, none unique, and a single-form body of at most 16 AST nodes (accessor-style getters and the thin
 * wrappers a module exports over its private kernels). Maps a private name to 0 and any other name to -1; the lowered
 * body must still fit the thin AIR budget (`xa-air-m4b-thin-fits-p`).
 */
// local
function xaAirM4bInlineThinCands(names: unknown, funs: unknown, counts: unknown, utbl: unknown, privs: unknown, acc: unknown): unknown {
  if ((names === null)) {
    return acc;
  } else {
    const name = head(names);
    const rec = xaSbGetVal(name, funs);
    const body = nth(3n, rec);
    const cost = (
      ((!acc.has(name)) &&
        (xaO2CcGet(name, counts) > 0n) &&
        numberp(nth(1n, rec)) &&
        (nth(1n, rec) <= 8n) &&
        pairp(body) &&
        (tail(body) === null) &&
        (tail(xaUqUtblGet(name, utbl)) === null))
        ? xaO2InlineAstLoop(body, name, funs, 0n, 0n, 0n)
        : null
    );
    return xaAirM4bInlineThinCands(tail(names), funs, counts, utbl, privs, (
      (al_truthy(cost) &&
        (nth(1n, cost) === 0n) &&
        (head(cost) <= (al_truthy(xaSbHasP(name, privs)) ? 28n : 16n)))
        ? mapPut(acc, name, (al_truthy(xaSbHasP(name, privs)) ? 0n : -1n))
        : acc
    ));
  }
}

/**
 * Reuse the -O2 inliner's call-site cost estimate for private callees (count >= 1) and add the thin screen's entries
 * (0 for private, -1 for exported names). Dead-definition removal separately proves there are no references.
 */
export function xaAirM4bInlinePlan(cmod: unknown): unknown {
  const locals = xaCmodXcmlocals(cmod);
  const names = xaCmodXcmfunord(cmod);
  const exports = xaBuildNameSet(xaCmodXcmexports(cmod), null);
  const private_ = xaAirM4bInlinePrivate(names, locals, exports, null);
  const funs = xaCmodXcmfuns(cmod);
  const utbl = xaCmodUtbl(cmod);
  const counts = xaO2CcDefuns(names, funs, xaO2CcScan(xaCmodXcmtops(cmod), "", funs, new Map()));
  return xaAirM4bInlineThinCands(names, funs, counts, utbl, xaBuildNameSet(private_, null), (
    (private_ === null)
      ? new Map()
      : xaAirM4bInlineCandidates(private_, funs, counts, utbl, new Map())
  ));
}

/** Collect only private definitions which are not named in an explicit export list. */
export function xaAirM4bInlinePrivate(names: unknown, locals: unknown, exports: unknown, acc: unknown): unknown {
  if ((names === null)) {
    return reverse(acc);
  } else {
    const name = head(names);
    return xaAirM4bInlinePrivate(tail(names), locals, exports, (
      (al_truthy(xaSbGetVal(name, locals)) && (!(al_truthy(xaSbHasP(name, exports)))))
        ? cons(name, acc)
        : acc
    ));
  }
}

/** Reject context-sensitive ops and ownership facts before reusing the AIR-H instruction cloner. */
export function xaAirM4bInlineSafeInsts(insts: unknown, i: unknown, n: unknown, vt: unknown, kinds: unknown): unknown {
  if ((i >= n)) {
    return true;
  } else {
    const ins = al_at(insts, i);
    const op = xaAirInstOp(ins);
    return (
      (!(al_equal(op, "h.catch.enter") ||
        al_equal(op, "h.catch.exit") ||
        al_equal(op, "h.arena.enter") ||
        al_equal(op, "h.arena.exit") ||
        al_equal(op, "h.clo.new") ||
        al_equal(op, "h.case") ||
        al_equal(op, "call.clo") ||
        al_equal(op, "h.mv.call") ||
        (al_equal(op, "call.rt") && al_truthy(xaAirVFbipRtP(xaAirVCalleeName(xaAirInstArgs(ins)))))))
        ? (
          (!al_truthy(xaAirVIsConsumingP(ins)))
            ? (
              (!(al_truthy(xaAirVHasFactP(xaAirInstFacts(ins), "unique"))))
                ? (
                  (!(al_truthy(xaAirOptHInlineDstsUniqueP(xaAirInstDsts(ins), vt))))
                    ? (
                      al_truthy(xaAirM4bInlineDataOkP(xaAirInstArgs(ins), kinds))
                        ? xaAirM4bInlineSafeInsts(insts, al_wrap((i + 1n)), n, vt, kinds)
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
}

/**
 * `xa-air-opt-h-inline-data-ok-p` that also admits a boxed `f64` literal (immutable shared data, as the single M4b data
 * list makes every label module-wide), so an `f64` kernel comparing against `0.0` stays inlinable.
 */
// local
function xaAirM4bInlineDataOkP(args: unknown, kinds: unknown): unknown {
  if ((args === null)) {
    return true;
  } else if ((al_eq(xaAirVOpTag(head(args)), sym("imm-data")) &&
    al_equal((kinds.get(al_str(xaAirVOpArg1(head(args)))) ?? null), "f64"))) {
    return xaAirM4bInlineDataOkP(tail(args), kinds);
  } else if (al_truthy(xaAirOptHInlineDataOkP([head(args)], kinds))) {
    return xaAirM4bInlineDataOkP(tail(args), kinds);
  } else {
    return null;
  }
}

/** Normalize a fixed-width forwarding tail call so each cloned exit can jump to the caller's continuation. */
export function xaAirM4bInlineReturningBlock(blk: unknown, sigs: unknown, nrets: unknown, rets: unknown, used: unknown, next: unknown): unknown {
  const term = xaAirBlkTerm(blk);
  const args = xaAirTermArgs(term);
  const op = xaAirTermOp(term);
  const sig = (al_equal(op, "tailcall") ? xaSbGetVal(xaAirVCalleeName(args), sigs) : null);
  const tret = ((al_truthy(sig) && (xaListLen(sig) > 5n) && pairp(nth(5n, sig))) ? tail(nth(5n, sig)) : "val");
  if ((!al_truthy(xaAirVTailcallOpP(op)))) {
    return cons(blk, next);
  } else if ((al_truthy(sig) &&
    (xaAirTermAttrs(term) === null) &&
    (nth(1n, sig) === nrets) &&
    (((nrets === 1n) && al_equal(tret, head(rets))) || ((nrets > 1n) && al_truthy(nth(4n, sig)))))) {
    const fr = xaAirM4bInlineResults(rets, used, next, null);
    const dsts = head(fr);
    const c = xaAirMkInst(
      dsts,
      "call",
      args,
      xaAirM4bInlineCallFacts(sig, nrets, tret),
      xaAirTermSrc(term),
      ((nrets > 1n) ? [["mv-exact", true]] : null)
    );
    const insts = xaAirBlkInsts(blk);
    const ni = xaAirListToVec(reverse(cons(c, xaAirOptVecToRevList(insts, 0n, al_len(insts), null))));
    const ret = xaAirMkTerm("ret", xaAirM4bInlineResultOps(dsts, null), xaAirTermSrc(term), null);
    return cons(
      xaAirMkBlk(xaAirBlkId(blk), xaAirBlkName(blk), xaAirBlkParams(blk), ni, ret, xaAirBlkAttrs(blk)),
      tail(fr)
    );
  } else {
    return null;
  }
}

/**
 * The fact a normalized single-value `val` tail call's result carries: the one its target's single return guard proves
 * (as `xa-air-l-emit-call1` gives every direct call), so a join of an inlined chain keeps the result's `f64` kind.
 */
// local
function xaAirM4bInlineCallFacts(sig: unknown, nrets: unknown, tret: unknown): unknown {
  const rg = (((nrets === 1n) && al_equal(tret, "val")) ? nth(3n, sig) : null);
  const f = ((pairp(rg) && (tail(rg) === null)) ? xaAirLRetguardFact(head(rg)) : null);
  if ((f === null)) {
    return null;
  } else {
    return [f];
  }
}

/** Make collision-free AIR destinations preserving exact return types for a fixed-width tail call. */
export function xaAirM4bInlineResults(rets: unknown, used: unknown, next: unknown, acc: unknown): unknown {
  if ((rets === null)) {
    return cons(reverse(acc), next);
  } else {
    const fr = xaAirOptFreshVar("inlret", next, used);
    return xaAirM4bInlineResults(tail(rets), used, tail(fr), cons([head(fr), head(rets)], acc));
  }
}

/** Project SSA variables from a fixed-width result list. */
export function xaAirM4bInlineResultOps(dsts: unknown, acc: unknown): unknown {
  if ((dsts === null)) {
    return reverse(acc);
  } else {
    return xaAirM4bInlineResultOps(tail(dsts), cons([sym("var"), head(head(dsts))], acc));
  }
}

/** Validate an acyclic lowered body and normalize its fixed-width exits for the existing AIR cloner. */
export function xaAirM4bInlineCalleeBlocks(blocks: unknown, i: unknown, n: unknown, vt: unknown, kinds: unknown, sigs: unknown, nrets: unknown, rets: unknown, next: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return reverse(acc);
  } else {
    const blk = al_at(blocks, i);
    const ins = xaAirBlkInsts(blk);
    const term = xaAirBlkTerm(blk);
    const op = xaAirTermOp(term);
    if (((!(al_truthy(xaAirVHasAttrP(xaAirBlkAttrs(blk), "handler")))) &&
      al_truthy(xaAirOptHInlineParamsOkP(xaAirBlkParams(blk), vt)) &&
      al_truthy(xaAirM4bInlineSafeInsts(ins, 0n, al_len(ins), vt, kinds)) &&
      al_truthy((
        al_equal(op, "ret")
          ? (
            al_bool((xaAirTermAttrs(term) === null)) &&
            al_bool((xaListLen(xaAirTermArgs(term)) === nrets))
          )
          : (
            al_equal(op, "jump")
              ? true
              : (
                al_equal(op, "br")
                  ? true
                  : (al_equal(op, "switch") ? true : (al_equal(op, "trap") ? true : xaAirVTailcallOpP(op)))
              )
          )
      )))) {
      const r = xaAirM4bInlineReturningBlock(blk, sigs, nrets, rets, vt, next);
      if (al_truthy(r)) {
        return xaAirM4bInlineCalleeBlocks(blocks, al_wrap((i + 1n)), n, vt, kinds, sigs, nrets, rets, tail(r), cons(head(r), acc));
      } else {
        return null;
      }
    } else {
      return null;
    }
  }
}

/**
 * Index private fixed-width callees with bounded, acyclic AIR bodies; keep all of their lowered type checks. A callee
 * must also pass xa-air-m4b-inline-capfree-p (`fmap` maps names to functions), so a clone never moves a capability.
 */
export function xaAirM4bInlineAirCandidates(fns: unknown, plan: unknown, sigs: unknown, kinds: unknown, fmap: unknown, acc: unknown): unknown {
  if ((fns === null)) {
    return acc;
  } else {
    const fn = head(fns);
    const name = xaAirFnName(fn);
    const sig = (plan.has(name) ? xaSbGetVal(name, sigs) : null);
    const blocks = xaAirFnBlocks(fn);
    const nb = al_len(blocks);
    const rets = xaAirFnRets(fn);
    const nrets = (al_truthy(sig) ? nth(1n, sig) : 0n);
    const new_ = (
      (al_truthy(sig) &&
        (nrets > 0n) &&
        (xaListLen(rets) === nrets) &&
        ((nrets === 1n) || al_truthy(nth(4n, sig))) &&
        (nb <= 16n) &&
        (xaAirFnCaps(fn) === 0n) &&
        (!al_truthy(xaAirOptHInlineFnForbiddenAttrP(fn))) &&
        al_truthy(xaAirOptHInlineAcyclicP(blocks, xaAirFnBlkidx(fn))) &&
        al_truthy(xaAirM4bInlineCapfreeP(fn, fmap)))
        ? xaAirM4bInlineCalleeBlocks(blocks, 0n, nb, xaAirFnValtbl(fn), kinds, sigs, nrets, rets, 0n, null)
        : null
    );
    return xaAirM4bInlineAirCandidates(tail(fns), plan, sigs, kinds, fmap, (al_truthy(new_) ? mapPut(acc, name, xaAirOptRebuildFn(fn, xaAirListToVec(new_))) : acc));
  }
}

/**
 * True when `fn` is pure under an empty capability grant: the AIR verifier's capability walk (xa-air-v-caps-eff-blks,
 * zero caps, unprivileged) finds no `(cap ...)` / `(caps ...)` attribute, privileged op, unproven-pure dynamic call or
 * call of a function holding a capability (`fmap` maps names to functions). Inlining such a body into any caller,
 * under any `--caps` grant, adds no capability use to it.
 */
// local
function xaAirM4bInlineCapfreeP(fn: unknown, fmap: unknown): unknown {
  const bs = xaAirFnBlocks(fn);
  return al_bool((tail(xaAirVCapsEffBlks(bs, 0n, al_len(bs), null, 0n, fmap, xaAirFnName(fn), 0n, null)) === null));
}

/**
 * The inline plan `acc` with the raw worker of each dual-entry function among `names` (the xa-air-l-dual-target of its
 * signature in `sigs`) given its wrapper's plan entry: every direct call of the function enters the worker, so the
 * inliner takes the worker there, and a call site it skips still passes `f64` arguments unboxed.
 */
// local
function xaAirM4bInlinePlanDuals(names: unknown, sigs: unknown, acc: unknown): unknown {
  if ((names === null)) {
    return acc;
  } else {
    const w = xaAirLDualTarget(xaSbGetVal(head(names), sigs));
    return xaAirM4bInlinePlanDuals(tail(names), sigs, (stringp(w) ? mapPut(acc, w, (acc.get(head(names)) ?? null)) : acc));
  }
}

/**
 * Thin AIR budget: a normalized private `def-` inlinee of at most 20 instructions over at most 10 blocks (or an
 * exported cross-module thin callee of at most 8 instructions over at most 8 blocks).
 */
// local
function xaAirM4bThinFitsP(fn: unknown, privP: unknown): unknown {
  const blocks = xaAirFnBlocks(fn);
  return (
    al_bool((al_len(blocks) <= (al_truthy(privP) ? 10n : 8n))) &&
    al_bool((xaAirOptHInlineCountInstsBlks(blocks, 0n, al_len(blocks), 0n) <= (al_truthy(privP) ? 20n : 8n)))
  );
}

/**
 * Split the normalized candidates `cands` (names `names`): thin ones join the thin set and inline under the per-caller
 * thin cap, other ones stay only when the private screen picked them (plan count >= 1). Returns `(cands . thin)`.
 */
// local
function xaAirM4bInlineThinSplit(names: unknown, cands: unknown, plan: unknown, acc: unknown, thin: unknown): unknown {
  if ((names === null)) {
    return cons(acc, thin);
  } else {
    const nm = head(names);
    const fn = (cands.get(nm) ?? null);
    const pv = (plan.get(nm) ?? null);
    const tp = xaAirM4bThinFitsP(fn, (numberp(pv) && al_bool((pv >= 0n))));
    return xaAirM4bInlineThinSplit(tail(names), cands, plan, ((al_truthy(tp) || (numberp(pv) && (pv > 0n))) ? mapPut(acc, nm, fn) : acc), (al_truthy(tp) ? mapPut(thin, nm, true) : thin));
  }
}

/** The entries of map `m` whose names `keep` holds. */
// local
function xaAirM4bInlineSubMap(names: unknown, m: unknown, keep: unknown, acc: unknown): unknown {
  if ((names === null)) {
    return acc;
  } else if (keep.has(head(names))) {
    return xaAirM4bInlineSubMap(tail(names), m, keep, mapPut(acc, head(names), (m.get(head(names)) ?? null)));
  } else {
    return xaAirM4bInlineSubMap(tail(names), m, keep, acc);
  }
}

/** Collapse thin-to-thin chains once, keeping an expanded body within the private (28/14) or exported (16/12) cap. */
// local
function xaAirM4bInlineThinChain(names: unknown, cands: unknown, thin: unknown, tcands: unknown, plan: unknown, acc: unknown): unknown {
  if ((names === null)) {
    return acc;
  } else {
    const nm = head(names);
    const fn = (cands.get(nm) ?? null);
    const pv = (plan.get(nm) ?? null);
    const privP = (numberp(pv) && al_bool((pv >= 0n)));
    const nf = (thin.has(nm) ? head(xaAirM4bInlineAirFns([fn], tcands, thin, null)) : fn);
    const nbs = xaAirFnBlocks(nf);
    return xaAirM4bInlineThinChain(tail(names), cands, thin, tcands, plan, mapPut(acc, nm, (
      ((!(al_eq(nf, fn))) &&
        (al_len(nbs) <= (al_truthy(privP) ? 14n : 12n)) &&
        (xaAirOptHInlineCountInstsBlks(nbs, 0n, al_len(nbs), 0n) <= (al_truthy(privP) ? 28n : 16n)))
        ? nf
        : fn
    )));
  }
}

/**
 * Final candidate set for one compile: the private picks plus thin callees with their thin chains collapsed.
 * Returns `(cands . thin)`.
 */
// local
function xaAirM4bInlineFinalCands(cands0: unknown, plan: unknown): unknown {
  const ct = xaAirM4bInlineThinSplit(mapKeys(cands0), cands0, plan, new Map(), new Map());
  const cands = head(ct);
  const thin = tail(ct);
  if ((al_len(thin) === 0n)) {
    return ct;
  } else {
    return cons(
      xaAirM4bInlineThinChain(mapKeys(cands), cands, thin, xaAirM4bInlineSubMap(mapKeys(cands), cands, thin, new Map()), plan, new Map()),
      thin
    );
  }
}

/** Pick an ordinary direct call whose result ABI agrees exactly with the normalized inlinee. */
export function xaAirM4bInlineCallCandidate(ins: unknown, caller: unknown, candidates: unknown): unknown {
  const args = xaAirInstArgs(ins);
  const name = (al_equal(xaAirInstOp(ins), "call") ? xaAirVCalleeName(args) : null);
  const cand = (
    (al_truthy(name) && (!(al_equal(name, xaAirFnName(caller)))))
      ? (candidates.get(name) ?? null)
      : null
  );
  const attrs = xaAirInstAttrs(ins);
  const dsts = xaAirInstDsts(ins);
  const vt = xaAirFnValtbl(caller);
  if ((al_truthy(cand) &&
    ((attrs === null) || al_equal(attrs, [["mv-exact", true]])) &&
    (!(al_truthy(xaAirVHasFactP(xaAirInstFacts(ins), "unique")))) &&
    (!(al_truthy(xaAirOptHInlineDstsUniqueP(dsts, vt)))) &&
    al_truthy(xaAirOptHInlineDstsMatchP(dsts, xaAirFnRets(cand))) &&
    al_truthy(xaAirOptHInlineArgsMatchP(tail(args), xaAirFnParams(cand), vt)))) {
    return cand;
  } else {
    return null;
  }
}

/**
 * Split the original block once per selected call. Never rescan a cloned body, including mutual recursion.
 * `ctx` is `(vt cnt used-bnames b-cnt out n-private thin n-thin cold)`: at most 3 private and 16 thin sites per caller,
 * and no thin site in a cold block (`cold` marks the original block being scanned), where inlining buys nothing.
 */
export function xaAirM4bInlineBlock(ins: unknown, i: unknown, n: unknown, curName: unknown, params: unknown, attrs: unknown, term: unknown, caller: unknown, candidates: unknown, acc: unknown, ctx: unknown): unknown {
  if ((i >= n)) {
    return [
      cons(xaAirMkBlk(0n, curName, params, xaAirListToVec(reverse(acc)), term, attrs), nth(4n, ctx)),
      nth(0n, ctx),
      nth(1n, ctx),
      nth(2n, ctx),
      nth(3n, ctx),
      nth(5n, ctx),
      nth(7n, ctx)
    ];
  } else {
    const site = al_at(ins, i);
    const cand0 = xaAirM4bInlineCallCandidate(site, caller, candidates);
    const thinP = (al_truthy(cand0) ? al_bool((nth(6n, ctx)).has(xaAirFnName(cand0))) : null);
    const cand = ((cand0 === null) ? null : (al_truthy(thinP) ? (((nth(7n, ctx) < 16n) && (!(al_truthy(nth(8n, ctx))))) ? cand0 : null) : ((nth(5n, ctx) < 3n) ? cand0 : null)));
    if ((cand === null)) {
      return xaAirM4bInlineBlock(ins, al_wrap((i + 1n)), n, curName, params, attrs, term, caller, candidates, cons(site, acc), ctx);
    } else {
      const blocks = xaAirFnBlocks(cand);
      const src = xaAirInstSrc(site);
      const abn = xaAirOptHInlineAllocBnames(blocks, 0n, al_len(blocks), nth(2n, ctx), nth(3n, ctx), new Map());
      const bmap = nth(2n, abn);
      const post = xaAirOptFreshVar("inljoin", nth(1n, abn), nth(0n, abn));
      const entry = (bmap.get(xaAirBlkName(al_at(blocks, 0n))) ?? null);
      const args = tail(xaAirInstArgs(site));
      const bp = xaAirOptHInlineBindParams(
        xaAirFnParams(cand),
        args,
        src,
        nth(0n, ctx),
        xaAirFnValtbl(caller),
        nth(1n, ctx),
        new Map(),
        acc,
        0n
      );
      const jmp = xaAirMkTerm("jump", [[sym("blk-ref"), entry, null]], src, null);
      const pre = xaAirMkBlk(0n, curName, params, xaAirListToVec(reverse(nth(4n, bp))), jmp, attrs);
      const crpo = head(xaAirOptBlksRpo(blocks, xaAirFnBlkidx(cand)));
      const cl = xaAirOptHInlineCloneBlksRpo(
        crpo,
        blocks,
        bmap,
        head(post),
        xaDwsInlCtx(src, xaAirFnName(cand), head(post)),
        nth(0n, bp),
        nth(1n, bp),
        nth(2n, bp),
        nth(3n, bp),
        0n,
        new Map()
      );
      const out = xaAirM4bInlineClones(nth(5n, cl), 0n, nth(4n, cl), cons(pre, nth(4n, ctx)));
      const postParams = xaAirM4bInlinePostParams(xaAirInstDsts(site), xaAirInstFacts(site), null);
      const next = [
        nth(0n, cl),
        nth(2n, cl),
        mapPut(nth(0n, abn), head(post), true),
        tail(post),
        out,
        (al_truthy(thinP) ? nth(5n, ctx) : al_wrap((nth(5n, ctx) + 1n))),
        nth(6n, ctx),
        (al_truthy(thinP) ? al_wrap((nth(7n, ctx) + 1n)) : nth(7n, ctx)),
        nth(8n, ctx)
      ];
      return xaAirM4bInlineBlock(ins, al_wrap((i + 1n)), n, head(post), postParams, null, term, caller, candidates, null, next);
    }
  }
}

/** Append cloned CFG blocks in RPO to the reversed output; rebuild assigns the final block IDs. */
export function xaAirM4bInlineClones(blks: unknown, i: unknown, n: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return acc;
  } else {
    return xaAirM4bInlineClones(blks, al_wrap((i + 1n)), n, cons((blks.get(i) ?? null), acc));
  }
}

/** Bind the original call result names, including all MV slots, on the continuation block. */
export function xaAirM4bInlinePostParams(dsts: unknown, facts: unknown, acc: unknown): unknown {
  if ((dsts === null)) {
    return reverse(acc);
  } else {
    const d = head(dsts);
    return xaAirM4bInlinePostParams(tail(dsts), facts, cons([xaAirVDstName(d), xaAirVDstType(d), facts], acc));
  }
}

/** Walk only original blocks and preserve the original function when no call was changed. */
export function xaAirM4bInlineBlocks(blocks: unknown, i: unknown, n: unknown, caller: unknown, candidates: unknown, ctx: unknown): unknown {
  if ((i >= n)) {
    if (((nth(5n, ctx) === 0n) && (nth(7n, ctx) === 0n))) {
      return caller;
    } else {
      return xaAirOptRebuildFn(caller, xaAirListToVec(reverse(nth(4n, ctx))));
    }
  } else {
    const blk = al_at(blocks, i);
    const ins = xaAirBlkInsts(blk);
    const r = xaAirM4bInlineBlock(ins, 0n, al_len(ins), xaAirBlkName(blk), xaAirBlkParams(blk), xaAirBlkAttrs(blk), xaAirBlkTerm(blk), caller, candidates, null, ctx);
    return xaAirM4bInlineBlocks(blocks, al_wrap((i + 1n)), n, caller, candidates, [
      nth(1n, r),
      nth(2n, r),
      nth(3n, r),
      nth(4n, r),
      nth(0n, r),
      nth(5n, r),
      nth(6n, ctx),
      nth(6n, r),
      (
        (al_wrap((i + 1n)) < n)
          ? xaAirVHasAttrP(xaAirBlkAttrs(al_at(blocks, al_wrap((i + 1n)))), "cold")
          : null
      )
    ]);
  }
}

/**
 * Rewrite one caller with a small per-function expansion budget (`thin` names thin callees) and jump merging,
 * skipping callers with zero matching `call` sites before allocating block-name maps.
 */
export function xaAirM4bInlineAirOne(fn: unknown, candidates: unknown, thin: unknown): unknown {
  const blocks = xaAirFnBlocks(fn);
  const nb = al_len(blocks);
  if (((nb <= 0n) ||
    (!(al_truthy(xaAirOptHInlineHasSiteP(blocks, 0n, nb, candidates, xaAirFnName(fn))))))) {
    return fn;
  } else {
    const nf = xaAirM4bInlineBlocks(blocks, 0n, nb, fn, candidates, [
      xaAirFnValtbl(fn),
      0n,
      xaAirOptHInlineSeedBnames(blocks, 0n, nb, new Map()),
      0n,
      null,
      0n,
      thin,
      0n,
      xaAirVHasAttrP(xaAirBlkAttrs(al_at(blocks, 0n)), "cold")
    ]);
    if (al_eq(nf, fn)) {
      return fn;
    } else {
      return xaAirM4bMergeJumps(nf);
    }
  }
}

/**
 * Rewrite callers with a small per-function expansion budget (`thin` names the thin callees), retaining original
 * exported definitions.
 */
export function xaAirM4bInlineAirFns(fns: unknown, candidates: unknown, thin: unknown, acc: unknown): unknown {
  if ((fns === null)) {
    return reverse(acc);
  } else {
    return xaAirM4bInlineAirFns(tail(fns), candidates, thin, cons(xaAirM4bInlineAirOne(head(fns), candidates, thin), acc));
  }
}

/** Count each terminator edge into a block (`blk-ref`, also inside `sw-arm`) in `cnt`. */
// local
function xaAirM4bMjCount(ops: unknown, cnt: unknown): unknown {
  if ((ops === null)) {
    return cnt;
  } else if ((pairp(head(ops)) && al_eq(head(head(ops)), sym("blk-ref")))) {
    const o = (cnt.get(nth(1n, head(ops))) ?? null);
    return xaAirM4bMjCount(tail(ops), mapPut(cnt, nth(1n, head(ops)), ((o === null) ? 1n : al_wrap((o + 1n)))));
  } else if ((pairp(head(ops)) && al_eq(head(head(ops)), sym("sw-arm")))) {
    return xaAirM4bMjCount(cons(nth(2n, head(ops)), tail(ops)), cnt);
  } else {
    return xaAirM4bMjCount(tail(ops), cnt);
  }
}

/** True when an instruction of `insts` from `i` on opens or closes a catch or arena region or names a block (`h.case`). */
// local
function xaAirM4bMjRegionP(insts: unknown, i: unknown, n: unknown): unknown {
  if ((i >= n)) {
    return null;
  } else if (al_truthy((() => {
    const op = al_str(xaAirInstOp(al_vec_ref(insts, i)));
    return (
      al_equal(op, "h.catch.enter") ||
      (
        al_equal(op, "h.catch.exit") ||
        (al_equal(op, "h.arena.enter") || (al_equal(op, "h.arena.exit") || al_equal(op, "h.case")))
      )
    );
  })())) {
    return true;
  } else {
    return xaAirM4bMjRegionP(insts, al_wrap((i + 1n)), n);
  }
}

/**
 * True when no instruction of `insts` from `i` on is pinned (`h.refine` or a flag-4 op): the AIR verifier keeps those
 * in the leading prefix of their own block, justified by its entry edge.
 */
// local
function xaAirM4bMjUnpinnedP(insts: unknown, i: unknown, n: unknown): unknown {
  if ((i >= n)) {
    return true;
  } else if (al_truthy((() => {
    const op = xaAirInstOp(al_vec_ref(insts, i));
    const info = xaAirOpInfo(op);
    return (
      al_bool((info === null)) ||
      (al_equal(al_str(op), "h.refine") || al_bool((!((xaAirVOpFlags(info) & 4n) === 0n))))
    );
  })())) {
    return null;
  } else {
    return xaAirM4bMjUnpinnedP(insts, al_wrap((i + 1n)), n);
  }
}

/**
 * Predecessor-edge count of every block name, and whether some instruction opens a region or names a block (such a
 * function is left alone). Returns `(cnt . region)`.
 */
// local
function xaAirM4bMjScan(blocks: unknown, b: unknown, nb: unknown, cnt: unknown, region: unknown): unknown {
  if ((b >= nb)) {
    return cons(cnt, region);
  } else {
    const blk = al_vec_ref(blocks, b);
    const term = xaAirBlkTerm(blk);
    const insts = xaAirBlkInsts(blk);
    return xaAirM4bMjScan(blocks, al_wrap((b + 1n)), nb, ((term === null) ? cnt : xaAirM4bMjCount(xaAirTermArgs(term), cnt)), (al_truthy(region) ? region : xaAirM4bMjRegionP(insts, 0n, al_len(insts))));
  }
}

/** True when every fact of `pfs` (a block parameter's facts) is `equal` to one of `afs` (its argument's facts). */
// local
function xaAirM4bMjFactsInP(pfs: unknown, afs: unknown): unknown {
  if ((pfs === null)) {
    return true;
  } else if (al_truthy(xaAirM4bMjMemP(head(pfs), afs))) {
    return xaAirM4bMjFactsInP(tail(pfs), afs);
  } else {
    return null;
  }
}

/** True when `x` is `equal` to an element of `xs`. */
// local
function xaAirM4bMjMemP(x: unknown, xs: unknown): unknown {
  if ((xs === null)) {
    return null;
  } else if (al_equal(x, head(xs))) {
    return true;
  } else {
    return xaAirM4bMjMemP(x, tail(xs));
  }
}

/**
 * Facts value `nm` is known to carry: its value-table facts, plus the kind an `h.check` defining it proves (the check
 * traps otherwise), which AIR-H facts only record later.
 */
// local
function xaAirM4bMjArgFacts(nm: unknown, vt: unknown, blocks: unknown): unknown {
  const ve = xaAirVValEntry(nm, vt);
  const fs = nth(2n, ve);
  const ins = (
    (pairp(ve) && al_equal(nth(5n, ve), "h.check") && numberp(nth(3n, ve)) && numberp(nth(4n, ve)))
      ? al_vec_ref(xaAirBlkInsts(al_vec_ref(blocks, nth(3n, ve))), nth(4n, ve))
      : null
  );
  const a0 = ((ins === null) ? null : head(xaAirInstArgs(ins)));
  const k = ((pairp(a0) && al_eq(xaAirVOpTag(a0), sym("imm-kind"))) ? al_str(xaAirVOpArg1(a0)) : null);
  if ((k === null)) {
    return fs;
  } else if (al_equal(k, "fix")) {
    return cons("fix", fs);
  } else {
    return cons(["kind", k], fs);
  }
}

/**
 * Bind the parameters `ps` of a block being absorbed to its edge arguments `args` (resolved through the substitution
 * built so far) in `subst`; nil when an argument is not a variable or is not known (`xa-air-m4b-mj-arg-facts`) to carry
 * a fact its parameter carries, so no fact is ever lost.
 */
// local
function xaAirM4bMjBind(ps: unknown, args: unknown, vt: unknown, blocks: unknown, subst: unknown): unknown {
  const a = (pairp(args) ? xaAirOptSubstResolve(head(args), subst, 0n) : null);
  if (((ps === null) && (args === null))) {
    return subst;
  } else if (((ps === null) || (args === null))) {
    return null;
  } else if ((!(al_eq(xaAirVOpTag(a), sym("var"))))) {
    return null;
  } else if ((!(al_truthy(xaAirM4bMjFactsInP(nth(2n, head(ps)), xaAirM4bMjArgFacts(xaAirVOpArg1(a), vt, blocks)))))) {
    return null;
  } else {
    return xaAirM4bMjBind(tail(ps), tail(args), vt, blocks, mapPut(subst, nth(0n, head(ps)), a));
  }
}

/**
 * Index of the block that terminator `term` of block `self` may absorb: the target of an unconditional `jump` that no
 * other edge enters, holding no pinned instruction, and neither the entry, a handler nor a loop header; else nil.
 */
// local
function xaAirM4bMjTarget(term: unknown, self: unknown, entry: unknown, blocks: unknown, blkidx: unknown, cnt: unknown, absorbed: unknown): unknown {
  const targs = (
    ((!(term === null)) && al_equal(al_str(xaAirTermOp(term)), "jump"))
      ? xaAirTermArgs(term)
      : null
  );
  const r = (
    (pairp(targs) &&
      (tail(targs) === null) &&
      pairp(head(targs)) &&
      al_eq(head(head(targs)), sym("blk-ref")))
      ? head(targs)
      : null
  );
  const nm = ((r === null) ? null : nth(1n, r));
  const ci = ((nm === null) ? null : (blkidx.get(nm) ?? null));
  const c = ((ci === null) ? null : al_vec_ref(blocks, ci));
  if (((!(c === null)) &&
    (!(al_equal(nm, self))) &&
    (!(al_equal(nm, entry))) &&
    al_equal((cnt.get(nm) ?? null), 1n) &&
    (!absorbed.has(ci)) &&
    (!(al_truthy(xaAirVHasAttrP(xaAirBlkAttrs(c), "handler")))) &&
    (!(al_truthy(xaAirVHasAttrP(xaAirBlkAttrs(c), "loop-header")))) &&
    al_truthy(xaAirM4bMjUnpinnedP(xaAirBlkInsts(c), 0n, al_len(xaAirBlkInsts(c)))))) {
    return ci;
  } else {
    return null;
  }
}

/**
 * Absorb the chain of single-entry jump targets that follows block `self` (reversed instructions `insts-rev`, current
 * terminator `term`), at most `fuel` blocks. Returns `(insts-rev term absorbed subst)`.
 */
// local
function xaAirM4bMjChain(self: unknown, instsRev: unknown, term: unknown, blocks: unknown, blkidx: unknown, entry: unknown, cnt: unknown, vt: unknown, absorbed: unknown, subst: unknown, fuel: unknown): unknown {
  const ci = ((fuel <= 0n) ? null : xaAirM4bMjTarget(term, self, entry, blocks, blkidx, cnt, absorbed));
  const c = ((ci === null) ? null : al_vec_ref(blocks, ci));
  const s2 = (
    (c === null)
      ? null
      : xaAirM4bMjBind(xaAirBlkParams(c), nth(2n, head(xaAirTermArgs(term))), vt, blocks, subst)
  );
  if ((s2 === null)) {
    return [instsRev, term, absorbed, subst];
  } else {
    return xaAirM4bMjChain(self, xaAirOptVecToRevList(xaAirBlkInsts(c), 0n, al_len(xaAirBlkInsts(c)), instsRev), xaAirBlkTerm(c), blocks, blkidx, entry, cnt, vt, mapPut(absorbed, ci, true), s2, al_wrap((fuel - 1n)));
  }
}

/**
 * Visit the blocks of `rpo` in order, each absorbing its chain (absorbed blocks are skipped; a block's only
 * predecessor precedes it in RPO). Returns `(rewritten-map absorbed subst)`.
 */
// local
function xaAirM4bMjLoop(rpo: unknown, blocks: unknown, blkidx: unknown, entry: unknown, cnt: unknown, vt: unknown, out: unknown, absorbed: unknown, subst: unknown): unknown {
  if ((rpo === null)) {
    return [out, absorbed, subst];
  } else if (absorbed.has(head(rpo))) {
    return xaAirM4bMjLoop(tail(rpo), blocks, blkidx, entry, cnt, vt, out, absorbed, subst);
  } else {
    const b = head(rpo);
    const blk = al_vec_ref(blocks, b);
    const insts = xaAirBlkInsts(blk);
    const r = xaAirM4bMjChain(xaAirBlkName(blk), xaAirOptVecToRevList(insts, 0n, al_len(insts), null), xaAirBlkTerm(blk), blocks, blkidx, entry, cnt, vt, absorbed, subst, 64n);
    return xaAirM4bMjLoop(tail(rpo), blocks, blkidx, entry, cnt, vt, (
      al_eq(nth(1n, r), xaAirBlkTerm(blk))
        ? out
        : mapPut(out, b, xaAirMkBlk(
          b,
          xaAirBlkName(blk),
          xaAirBlkParams(blk),
          xaAirListToVec(reverse(nth(0n, r))),
          nth(1n, r),
          xaAirBlkAttrs(blk)
        ))
    ), nth(2n, r), nth(3n, r));
  }
}

/** Blocks `b`..`nb`-1 with the rewritten ones of `out`, dropping the absorbed ones. */
// local
function xaAirM4bMjKeep(blocks: unknown, b: unknown, nb: unknown, out: unknown, absorbed: unknown, acc: unknown): unknown {
  if ((b >= nb)) {
    return xaAirListToVec(reverse(acc));
  } else if (absorbed.has(b)) {
    return xaAirM4bMjKeep(blocks, al_wrap((b + 1n)), nb, out, absorbed, acc);
  } else {
    return xaAirM4bMjKeep(blocks, al_wrap((b + 1n)), nb, out, absorbed, cons(
      (() => {
        const o = (out.get(b) ?? null);
        if ((o === null)) {
          return al_vec_ref(blocks, b);
        } else {
          return o;
        }
      })(),
      acc
    ));
  }
}

/**
 * In a function the M4b inliner rewrote, merge every block that a single unconditional `jump` enters into the block
 * ending in that jump, binding its parameters to the edge arguments. Inlining splits the caller around each clone; this
 * removes the split, the clone's entry-to-body hand-off and a single-return continuation, so the f64 join analysis
 * (`xa-air-h2l-fp-select`) sees no single-entry parameter that would keep an inlined helper's float boxed. A function
 * with a catch, arena or `h.case` region is left unchanged.
 */
// local
function xaAirM4bMergeJumps(fn: unknown): unknown {
  const blocks = xaAirFnBlocks(fn);
  const nb = al_len(blocks);
  const blkidx = xaAirFnBlkidx(fn);
  const sc = xaAirM4bMjScan(blocks, 0n, nb, new Map(), null);
  const r = (
    al_truthy(tail(sc))
      ? [null, new Map(), null]
      : xaAirM4bMjLoop(head(xaAirOptBlksRpo(blocks, blkidx)), blocks, blkidx, xaAirBlkName(al_vec_ref(blocks, 0n)), head(sc), xaAirFnValtbl(fn), new Map(), new Map(), new Map())
  );
  if ((al_len(nth(1n, r)) === 0n)) {
    return fn;
  } else {
    const kept = xaAirM4bMjKeep(blocks, 0n, nb, nth(0n, r), nth(1n, r), null);
    return xaAirOptRebuildFn(fn, xaAirOptApplySubstBlks(kept, 0n, al_len(kept), nth(2n, r), null));
  }
}

/** Direct-spine AST node weight walker skipping atoms and single-tail pushes, capping at `lim`. */
// local
function xaAirExprWeightWalk(x: unknown, stk: unknown, w: bigint, lim: bigint): bigint {
  if ((w >= lim)) {
    return w;
  } else if (pairp(x)) {
    const hd = head(x);
    const tl = tail(x);
    if (al_eq(hd, sym("quote"))) {
      const w2 = al_wrap((w + 2n));
      if (((w2 >= lim) || (stk === null))) {
        return w2;
      } else {
        return xaAirExprWeightWalk(head(stk), tail(stk), w2, lim);
      }
    } else if (pairp(hd)) {
      return xaAirExprWeightWalk(hd, (pairp(tl) ? cons(tl, stk) : stk), al_wrap((w + 1n)), lim);
    } else if (pairp(tl)) {
      return xaAirExprWeightWalk(tl, stk, al_wrap((w + 1n)), lim);
    } else if ((stk === null)) {
      return al_wrap((w + 1n));
    } else {
      return xaAirExprWeightWalk(head(stk), tail(stk), al_wrap((w + 1n)), lim);
    }
  } else if ((stk === null)) {
    return w;
  } else {
    return xaAirExprWeightWalk(head(stk), tail(stk), w, lim);
  }
}

/** Estimate unquoted AST node weight of an expression, skipping inside `(quote ...)` and capping at `lim`. */
export function xaAirExprWeightLoop(stk: unknown, w: unknown, lim: unknown): unknown {
  if (((stk === null) || (w >= lim))) {
    return w;
  } else {
    return xaAirExprWeightWalk(head(stk), tail(stk), w, lim);
  }
}

/** Compute unquoted AST compilation weight for a scanned definition record `(fname params retcnt caps body ...)`. */
export function xaAirDefWeight(d: unknown): unknown {
  return xaAirExprWeightLoop([nth(4n, d)], 1n, 2500n);
}

/** Sum AIR block instruction counts across a function's block vector to weight parallel compilation chunks. */
export function xaAirHfnBlksWeight(blks: unknown, i: unknown, n: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return acc;
  } else {
    return xaAirHfnBlksWeight(blks, al_wrap((i + 1n)), n, al_wrap((acc + al_wrap((2n + al_len(xaAirBlkInsts(al_at(blks, i))))))));
  }
}

/** Compute total AIR instruction weight for an already-lowered AIR-H function (or `'ptw-l` pre-lowered entry). */
export function xaAirHfnWeight(afn: unknown): unknown {
  const blks = xaAirFnBlocks((al_eq(head(afn), sym("ptw-l")) ? tail(afn) : afn));
  return xaAirHfnBlksWeight(blks, 0n, al_len(blks), 1n);
}

/** Sum total AIR-H instruction counts across a list of lowered functions for O(n) inline size guarding. */
export function xaAirM4bCountFnsInsts(fns: unknown, acc: unknown): unknown {
  if ((fns === null)) {
    return acc;
  } else {
    return xaAirM4bCountFnsInsts(tail(fns), al_wrap((acc + xaAirHfnWeight(head(fns)))));
  }
}

/** Stable descending merge of two `(weight . item)` lists sorted by non-increasing fixnum weight. */
export function xaAirWmergeDesc(a: unknown, b: unknown, acc: unknown): unknown {
  if ((a === null)) {
    return xaRevPrepend(acc, b);
  } else if ((b === null)) {
    return xaRevPrepend(acc, a);
  } else if ((head(head(a)) >= head(head(b)))) {
    return xaAirWmergeDesc(tail(a), b, cons(head(a), acc));
  } else {
    return xaAirWmergeDesc(a, tail(b), cons(head(b), acc));
  }
}

/** Merge adjacent pairs of descending sorted runs into a single pass of bottom-up merge sort. */
export function xaAirWmergePassDesc(runs: unknown, acc: unknown): unknown {
  if ((runs === null)) {
    return reverse(acc);
  } else if ((tail(runs) === null)) {
    return reverse(cons(head(runs), acc));
  } else {
    return xaAirWmergePassDesc(tail(tail(runs)), cons(xaAirWmergeDesc(head(runs), nth(1n, runs), null), acc));
  }
}

/** Split `(weight . item)` pairs into maximal non-increasing runs for bottom-up natural merge sort. */
export function xaAirWrunsDesc(xs: unknown, curRev: unknown, runs: unknown): unknown {
  if ((xs === null)) {
    return reverse(((curRev === null) ? runs : cons(reverse(curRev), runs)));
  } else if (((curRev === null) || (head(head(curRev)) >= head(head(xs))))) {
    return xaAirWrunsDesc(tail(xs), cons(head(xs), curRev), runs);
  } else {
    return xaAirWrunsDesc(tail(xs), [head(xs)], cons(reverse(curRev), runs));
  }
}

/** Repeatedly merge descending run lists until a single globally sorted list remains. */
export function xaAirWmsortRunsDesc(runs: unknown): unknown {
  if ((runs === null)) {
    return null;
  } else if ((tail(runs) === null)) {
    return head(runs);
  } else {
    return xaAirWmsortRunsDesc(xaAirWmergePassDesc(runs, null));
  }
}

/** Deterministically sort `(weight . item)` pairs by non-increasing fixnum weight (preserving input order on ties). */
export function xaAirWsortDesc(xs: unknown): unknown {
  return xaAirWmsortRunsDesc(xaAirWrunsDesc(xs, null, null));
}

/** Attach unquoted AST weights to scanned defs in module order. */
export function xaAirWeightDefsLoop(defs: unknown, acc: unknown): unknown {
  if ((defs === null)) {
    return reverse(acc);
  } else {
    const d = head(defs);
    return xaAirWeightDefsLoop(tail(defs), cons(cons(xaAirDefWeight(d), d), acc));
  }
}

/** Attach AIR instruction weights to lowered AIR-H functions in module order. */
export function xaAirWeightHfnsLoop(hfns: unknown, acc: unknown): unknown {
  if ((hfns === null)) {
    return reverse(acc);
  } else {
    const f = head(hfns);
    return xaAirWeightHfnsLoop(tail(hfns), cons(cons(xaAirHfnWeight(f), f), acc));
  }
}

/** Maps each pre-certification function name to its original weight so LPT chunking preserves exact baseline layout. */
// local
/** @unique acc: !map, -> !map */
function xaAirHfnWeightMap(hfns: unknown, acc: ReadonlyMap<unknown, unknown>): ReadonlyMap<unknown, unknown> {
  if ((hfns === null)) {
    return acc;
  } else {
    const f = head(hfns);
    return xaAirHfnWeightMap(tail(hfns), mapPut(acc, xaAirFnName(f), xaAirHfnWeight(f)));
  }
}

/** Pairs each function in `hfns` with its pre-certification weight from `wmap` (falling back to current weight). */
// local
function xaAirWeightHfnsOrigLoop(hfns: unknown, wmap: unknown, acc: unknown): unknown {
  if ((hfns === null)) {
    return reverse(acc);
  } else {
    const f = head(hfns);
    const af = (al_eq(head(f), sym("ptw-l")) ? tail(f) : f);
    const w0 = (wmap.get(xaAirFnName(af)) ?? null);
    return xaAirWeightHfnsOrigLoop(tail(hfns), wmap, cons(cons(((w0 === null) ? xaAirHfnWeight(af) : w0), f), acc));
  }
}

/** Find the bucket index in `[0, k)` with minimum current load (breaking ties by smallest index). */
export function xaAirLptMinIdx(loads: unknown, i: unknown, k: unknown, bestI: unknown, bestV: unknown): unknown {
  if ((i >= k)) {
    return bestI;
  } else {
    const v = al_vec_ref(loads, i);
    if ((v < bestV)) {
      return xaAirLptMinIdx(loads, al_wrap((i + 1n)), k, i, v);
    } else {
      return xaAirLptMinIdx(loads, al_wrap((i + 1n)), k, bestI, bestV);
    }
  }
}

/** Greedily assign descending weighted items to the lightest of `k` buckets (deterministic LPT scheduling). */
export function xaAirLptAssign(witems: unknown, loads: unknown, bmap: unknown, k: unknown): unknown {
  if ((witems === null)) {
    return cons(loads, bmap);
  } else {
    const wi = head(witems);
    const w = head(wi);
    const it = tail(wi);
    const bi = xaAirLptMinIdx(loads, 1n, k, 0n, al_vec_ref(loads, 0n));
    const nloads = i64VecSet(loads, bi, al_wrap((al_vec_ref(loads, bi) + w)));
    const cur = xaSbGetVal(bi, bmap);
    const nbmap = xaSbPut(bi, cons(it, cur), bmap);
    return xaAirLptAssign(tail(witems), nloads, nbmap, k);
  }
}

/** Collect non-empty LPT buckets as `(load . forward-items)` pairs for heaviest-first work-stealing ordering. */
export function xaAirLptCollect(loads: unknown, bmap: unknown, i: unknown, k: unknown, acc: unknown): unknown {
  if ((i >= k)) {
    return reverse(acc);
  } else {
    const rev = xaSbGetVal(i, bmap);
    if ((rev === null)) {
      return xaAirLptCollect(loads, bmap, al_wrap((i + 1n)), k, acc);
    } else {
      return xaAirLptCollect(loads, bmap, al_wrap((i + 1n)), k, cons(cons(al_vec_ref(loads, i), reverse(rev)), acc));
    }
  }
}

/** Strip total-load keys from sorted LPT buckets to produce the final chunk list (heaviest chunk first). */
export function xaAirLptStripLoads(wbuckets: unknown, acc: unknown): unknown {
  if ((wbuckets === null)) {
    return reverse(acc);
  } else {
    return xaAirLptStripLoads(tail(wbuckets), cons(tail(head(wbuckets)), acc));
  }
}

/** Partition weighted items into up to `nchunks` deterministic LPT buckets ordered heaviest-first for `pmap-vec`. */
export function xaAirLptPartition(witems: unknown, nchunks: unknown): unknown {
  if ((witems === null)) {
    return null;
  } else {
    const n = xaListLen(witems);
    const k = ((n < nchunks) ? n : nchunks);
    const sorted = xaAirWsortDesc(witems);
    const res = xaAirLptAssign(sorted, new Array(al_idx(k)).fill(0n), new Map(), k);
    const rawB = xaAirLptCollect(head(res), tail(res), 0n, k, null);
    return xaAirLptStripLoads(xaAirWsortDesc(rawB), null);
  }
}

/** Choose deterministic user chunk count fitting per-chunk allocations inside the 16 MiB worker nursery. */
export function xaAirChooseNchunks(n: unknown, unifiedJitP: unknown): unknown {
  if ((n >= 256n)) {
    return 16n;
  } else if ((n >= 48n)) {
    if (al_truthy(unifiedJitP)) {
      return 11n;
    } else {
      return 12n;
    }
  } else if (al_truthy(unifiedJitP)) {
    return 7n;
  } else {
    return 8n;
  }
}

/** Lower a list of scanned definitions to AIR-H, using LPT-balanced parallel chunks from 64 defs on. */
export function xaAirM4bLowerDefsPar(defs: unknown, sigs: unknown, topFn: unknown, pureClo: unknown): unknown {
  const n = xaListLen(defs);
  if ((n >= 64n)) {
    const k = ((n >= 160n) ? 16n : 8n);
    const chunks = xaAirLptPartition(xaAirWeightDefsLoop(defs, null), k);
    const tasks = xaAirMkLowerTasks(chunks, 0n, sigs, topFn, pureClo, null);
    return xaAirMergeLowerChunks(pmapVec(xaAirParLowerChunk, tasks), 0n, null, null);
  } else {
    const r = xaAirParLowerChunk([0n, defs, sigs, topFn, pureClo]);
    if (al_truthy(xaAirErrP(r))) {
      throw new Error(tail(r));
    } else {
      return tail(r);
    }
  }
}

/** Pack LPT def chunks into a vector of `xa-air-par-lower-chunk` tasks with disjoint data-label base IDs. */
export function xaAirMkLowerTasks(chunks: unknown, idx: unknown, sigs: unknown, topFn: unknown, pureClo: unknown, acc: unknown): unknown {
  if ((chunks === null)) {
    return xaAirListToVec(reverse(acc));
  } else {
    return xaAirMkLowerTasks(tail(chunks), al_wrap((idx + 1n)), sigs, topFn, pureClo, cons([(al_wrap((idx + 1n)) * 1000000n), head(chunks), sigs, topFn, pureClo], acc));
  }
}

/** Prove a private definition has no remaining direct call, tail call, or closure reference. */
export function xaAirM4bInlineLiveName(op: unknown, args: unknown, candidates: unknown, live: unknown): unknown {
  if ((al_truthy(xaAirVCallOpP(op)) || al_equal(op, "h.clo.new"))) {
    const name = xaAirVCalleeName(args);
    if (candidates.has(name)) {
      return mapPut(live, name, true);
    } else {
      return live;
    }
  } else {
    return live;
  }
}

/** Accumulate candidate references in one lowered instruction vector. */
export function xaAirM4bInlineLiveInsts(ins: unknown, i: unknown, n: unknown, candidates: unknown, live: unknown): unknown {
  if ((i >= n)) {
    return live;
  } else {
    const in_ = al_at(ins, i);
    return xaAirM4bInlineLiveInsts(ins, al_wrap((i + 1n)), n, candidates, xaAirM4bInlineLiveName(xaAirInstOp(in_), xaAirInstArgs(in_), candidates, live));
  }
}

/** Include terminators so a surviving tail call keeps its target and closure metadata. */
export function xaAirM4bInlineLiveBlocks(blocks: unknown, i: unknown, n: unknown, candidates: unknown, live: unknown): unknown {
  if ((i >= n)) {
    return live;
  } else {
    const b = al_at(blocks, i);
    const ins = xaAirBlkInsts(b);
    const term = xaAirBlkTerm(b);
    const next = xaAirM4bInlineLiveName(xaAirTermOp(term), xaAirTermArgs(term), candidates, live);
    return xaAirM4bInlineLiveBlocks(blocks, al_wrap((i + 1n)), n, candidates, xaAirM4bInlineLiveInsts(ins, 0n, al_len(ins), candidates, next));
  }
}

/** Scan all rewritten functions, including top-level and lifted closures, before filtering any definitions. */
export function xaAirM4bInlineLiveFns(fns: unknown, candidates: unknown, live: unknown): unknown {
  if ((fns === null)) {
    return live;
  } else {
    const blocks = xaAirFnBlocks(head(fns));
    return xaAirM4bInlineLiveFns(tail(fns), candidates, xaAirM4bInlineLiveBlocks(blocks, 0n, al_len(blocks), candidates, live));
  }
}

/** Keep emitted code in order; retain runtime hooks even when they have no source-level callers. */
export function xaAirM4bInlineShakeFns(fns: unknown, candidates: unknown, live: unknown, dead: unknown, kept: unknown): unknown {
  if ((fns === null)) {
    return cons(reverse(kept), dead);
  } else {
    const fn = head(fns);
    const name = xaAirFnName(fn);
    if ((candidates.has(name) &&
      (!live.has(name)) &&
      (!al_truthy(xaFpStdHookP(name))) &&
      (!al_truthy(xaAirRtJitFnNameP(name))))) {
      return xaAirM4bInlineShakeFns(tail(fns), candidates, live, mapPut(dead, name, true), kept);
    } else {
      return xaAirM4bInlineShakeFns(tail(fns), candidates, live, dead, cons(fn, kept));
    }
  }
}

/** Drop closure and backtrace data for the private definitions removed from codegen. */
export function xaAirM4bInlineKeepOrd(names: unknown, dead: unknown, acc: unknown): unknown {
  if ((names === null)) {
    return reverse(acc);
  } else {
    return xaAirM4bInlineKeepOrd(tail(names), dead, (dead.has(head(names)) ? acc : cons(head(names), acc)));
  }
}

/** Keep just the codegen flags and literal IDs that M4b fused workers consume; the parent retains analysis state. */
export function xaAirM4bWorkerCmod(mod: unknown, prof: unknown): unknown {
  return makeXaCmod(
    null,
    null,
    xaCmodXcmid(mod),
    (al_truthy(prof) ? xaCmodXcmfuns(mod) : null),
    null,
    null,
    null,
    null,
    null,
    xaCmodXcmsyms(mod),
    null,
    xaCmodXcmstrs(mod),
    null,
    xaCmodXcmbigs(mod),
    null,
    null,
    null,
    null,
    null,
    null,
    null,
    xaCmodXcmprof(mod),
    xaCmodXcmobjpfx(mod),
    xaCmodXcmpure(mod),
    xaCmodO2P(mod),
    xaCmodXcmqlbls(mod),
    xaCmodXcmdbg(mod)
  );
}

/**
 * Fused M4b parallel worker: lowers a slice of defs to AIR, specializes known local closures when inline-p is set,
 * registers lifted lambdas, and compiles each function into a packed x86-64 chunk.
 */
export function xaAirM4bParFusedChunk(task: unknown): unknown {
  const k = nth(0n, task);
  const baseId = nth(1n, task);
  const baseDid = nth(2n, task);
  const chunkDefs = nth(3n, task);
  const cmodp = nth(4n, task);
  const fnSigs = nth(5n, task);
  const flmIn = nth(6n, task);
  const fnLblMap0 = (
    ((!(flmIn === null)) && flmIn.has(sym("xa-fpx-preconditions")))
      ? flmIn
      : xaBeX64FpxLabelMap(flmIn)
  );
  const topFn = nth(7n, task);
  const wopts = nth(8n, task);
  const initJitP = nth(0n, wopts);
  const prof = nth(1n, wopts);
  const inlineP = nth(2n, wopts);
  const pureClo = nth(3n, wopts);
  const wt4 = tail(tail(tail(tail(wopts))));
  const hoistBclo = (pairp(wt4) ? head(wt4) : null);
  const hoistTgt = ((pairp(wt4) && pairp(tail(wt4))) ? head(tail(wt4)) : null);
  const st0 = xaAirLMkSt(fnSigs, new Map(), null, baseDid);
  const st0a = xaAirLStSetOpts(st0, pureClo, null, null, topFn);
  const lr = xaAirLLowerDefsLoop(chunkDefs, st0a, null);
  if (al_truthy(xaAirErrP(lr))) {
    throw new Error(tail(lr));
  } else {
    const hfuncs = head(tail(lr));
    const chunkData = tail(tail(lr));
    const dataMap = xaAirBuildDataMapLoop(chunkData, new Map());
    const dataKinds = xaAirH2lBuildDataKinds(chunkData, new Map());
    const hfuncs1 = (al_truthy(inlineP) ? xaAirOptHKnownCloLocal(hfuncs) : hfuncs);
    const objpfx = xaCat3("_c", al_str(k), "_");
    const fnLblMap = xaAirRegLiftedLamsPfxLoop(hfuncs1, fnLblMap0, objpfx, 0n);
    const m0 = xaCmodUpd(
      cmodp,
      _code,
      null,
      _cold,
      null,
      _id,
      baseId,
      _lams,
      null,
      _symord,
      null,
      _strord,
      null,
      _bigord,
      null,
      _quos,
      null,
      _data,
      xaAirEmitLamClosLoop(hfuncs1, fnLblMap, topFn, fnLblMap0, null),
      _dbg,
      xaDwsDbgWorker(xaCmodXcmdbg(cmodp), baseId)
    );
    const bcloTbl = (al_truthy(initJitP) ? new Map() : ((!(hoistBclo === null)) ? hoistBclo : xaAirRtBcloTable()));
    const target = ((hoistTgt === null) ? xaAirRaTargetX64() : hoistTgt);
    const pctx = ((prof === null) ? null : cons(xaCmodXcmfuns(m0), topFn));
    const res = xaAirM4bParFusedChunkLoop(hfuncs1, dataKinds, fnLblMap, dataMap, bcloTbl, m0, xaStreamNew(0n, null), null, target, initJitP, new Map(), null, new Map(), null, pctx, null);
    const mf = nth(0n, res);
    const csst = nth(1n, res);
    const sdefs = nth(2n, res);
    const jit0 = nth(3n, res);
    const bseen0 = nth(4n, res);
    const bacc0 = nth(5n, res);
    const rtRefs = nth(6n, res);
    const b1 = (
      (al_truthy(jit0) || (chunkData === null))
        ? cons(bseen0, bacc0)
        : xaAirRtScanSexpBclos(chunkData, bcloTbl, bseen0, bacc0)
    );
    const mfd = xaCmodXcmdata(mf);
    const mfq = xaCmodXcmquos(mf);
    const b2 = (
      (al_truthy(jit0) || (mfd === null))
        ? b1
        : xaAirRtScanSexpBclos(mfd, bcloTbl, head(b1), tail(b1))
    );
    const b3 = (
      (al_truthy(jit0) || (mfq === null))
        ? b2
        : xaAirRtScanSexpBclos(mfq, bcloTbl, head(b2), tail(b2))
    );
    const bclos = (al_truthy(jit0) ? null : reverse(tail(b3)));
    const jitF = (al_truthy(jit0) ? jit0 : xaAirM4bAnyFullRuntimeRefP(bclos));
    const cpos0 = head(csst);
    const cpad = xaAlign16Pad(cpos0);
    const cpos = al_wrap((cpos0 + cpad));
    const cacc = xaPushNops(cpad, nth(2n, csst));
    const packed = xaParPackCacc(cacc, 0n, null, null);
    const pchunk = [
      cpos,
      nth(0n, packed),
      nth(1n, packed),
      nth(2n, packed),
      sdefs,
      xaCmodXcmcold(mf),
      xaCmodXcmsymord(mf),
      xaCmodXcmstrord(mf),
      xaCmodXcmbigord(mf),
      mfq,
      mfd,
      xaCmodXcmdbg(mf)
    ];
    return [pchunk, jitF, bclos, (al_truthy(jitF) ? null : rtRefs)];
  }
}

/** Sum cons-cell counts of all static quote images (`>= xa-qs-min-cells` cells) in `(qid . qv)` list `quos`. */
// local
function xaAirM4bQsCellsSum(quos: unknown, acc: unknown): unknown {
  if ((quos === null)) {
    return acc;
  } else {
    const qv = tail(head(quos));
    const n = (pairp(qv) ? xaQsCellsLoop([qv], 0n) : -1n);
    return xaAirM4bQsCellsSum(tail(quos), ((n >= xaQsMinCells()) ? al_wrap((acc + n)) : acc));
  }
}

/** Convert total static quote image cell count `qs-cells` into exact `xa_qs_*` prefault helper roots. */
// local
function xaAirM4bQsRoots(qsCells: unknown): unknown {
  if ((qsCells <= 0n)) {
    return null;
  } else if ((qsCells >= 65536n)) {
    return ["rt_w2s_qs_prefault", "rt_w2s_qs_pf_kick"];
  } else {
    return ["rt_w2s_qs_pf_kick"];
  }
}

/**
 * Unpack parallel fused M4b worker results into chunks while merging JIT flags, static quote cell totals, and
 * deduplicated runtime refs (including exact bigint/quote initializer roots discovered per chunk).
 */
export function xaAirM4bUnpackFusedLoop(rawVec: unknown, idx: unknown, n: unknown, chunksRev: unknown, jitP: unknown, bseen: unknown, bacc: unknown, rseen: unknown, racc: unknown, qsCells: unknown): unknown {
  if ((idx >= n)) {
    return [xaAirListToVec(reverse(chunksRev)), jitP, reverse(bacc), racc, qsCells];
  } else {
    const it = al_at(rawVec, idx);
    const pch = nth(0n, it);
    const cjit = nth(1n, it);
    const cbclos = nth(2n, it);
    const crefs = nth(3n, it);
    const njit = (al_truthy(jitP) ? jitP : cjit);
    const cquos = nth(9n, pch);
    const nqs = (al_truthy(njit) ? qsCells : xaAirM4bQsCellsSum(cquos, qsCells));
    const qrefs0 = ((al_truthy(njit) || (nth(8n, pch) === null)) ? null : ["rt_cstr_to_num"]);
    const qrefs = (al_truthy(njit) ? null : xaAirRtScanQuosRoots(cquos, null, qrefs0));
    const crefs1 = ((qrefs === null) ? crefs : xaRevPrepend(qrefs, crefs));
    const br = (al_truthy(njit) ? cons(bseen, bacc) : xaAirM4bDedupRefsLoop(cbclos, bseen, bacc));
    const rr = (al_truthy(njit) ? cons(rseen, racc) : xaAirM4bDedupRefsLoop(crefs1, rseen, racc));
    return xaAirM4bUnpackFusedLoop(rawVec, al_wrap((idx + 1n)), n, cons(pch, chunksRev), njit, head(br), tail(br), head(rr), tail(rr), nqs);
  }
}

/**
 * Select the raw (unlowered) portable runtime for an air-m4b x86-64 compile: (data rforms sigs lbl-map), the full
 * runtime when the program can JIT (using single-pass fast loading when templates exist), else shaken routines plus kept-name set.
 */
export function xaAirM4bSelectRtRaw(uRefs: unknown, cmod0b: unknown, usesJitP: unknown, bcloRefs0: unknown, hasQuosP: unknown, bcloTbl: unknown): unknown {
  return xaAirM4bSelectRtRawIndexed(uRefs, cmod0b, usesJitP, bcloRefs0, hasQuosP, bcloTbl, null);
}

/**
 * Use dependency prefixes from the same index used by the linker, falling back to the raw graph for missing records.
 * With a complete index (every shard has its link line and every reached routine a record) a non-sandbox compile
 * selects, orders and filters the runtime from the tables alone (`xa-air-m4b-select-rt-tmpl`).
 */
export function xaAirM4bSelectRtRawIndexed(uRefs: unknown, cmod0b: unknown, usesJitP: unknown, bcloRefs0: unknown, hasQuosP: unknown, bcloTbl: unknown, index: unknown): unknown {
  return xaAirM4bSelectRtRawPrep(uRefs, cmod0b, usesJitP, bcloRefs0, hasQuosP, bcloTbl, index, null, true);
}

/** Select the runtime using the fused wave's preparation `prep` when available. */
export function xaAirM4bSelectRtRawPrep(uRefs: unknown, cmod0b: unknown, usesJitP: unknown, bcloRefs0: unknown, hasQuosP: unknown, bcloTbl: unknown, index: unknown, prep: unknown, compactP: unknown): unknown {
  if (al_truthy(usesJitP)) {
    if (al_truthy(xaAirM4bTmplHaveP())) {
      return xaCompRtFullFast();
    } else {
      return xaAirRtFullRawAndLblMap();
    }
  } else {
    const cliMainP = xaAirM4bMainExportP(cmod0b);
    const ddP = al_or(
      xaAirRtInListP("rt_b_cli_args", uRefs),
      () => xaAirRtInListP("rt_clo_cli_args", bcloRefs0)
    );
    const bcloFns = xaAirM4bBcloTargetFns(bcloRefs0, bcloTbl, null);
    const initQ = xaAirRtScanQuosRoots(
      xaCmodXcmquos(cmod0b),
      null,
      ((xaCmodXcmbigord(cmod0b) === null) ? null : ["rt_cstr_to_num"])
    );
    const qExtra = (pairp(hasQuosP) ? hasQuosP : ((hasQuosP === null) ? null : [
      "rt_w2s_qs_prefault",
      "rt_w2s_qs_pf_kick",
      "rt_w2p_alloc_vec_nil",
      "rt_b_cons",
      "rt_b_map_from_pairs",
      "rt_f64_box",
      "rt_cstr_to_num"
    ]));
    const uAll = xaAppendFast(bcloFns, xaAppendFast(initQ, qExtra));
    const er0 = (
      al_truthy(compactP)
        ? (() => {
          const sb = xaAirM4bStaticRtRootsCompact(ddP);
          const s1 = (al_truthy(cliMainP) ? sb : xaRevPrepend(xaAirM4bGenericCliRoots(), sb));
          return xaRevPrepend(uAll, s1);
        })()
        : xaRevPrepend(
          qExtra,
          cons(
            "rt_cstr_to_num",
            cons(
              "rt_f64_box",
              cons("rt_w2p_alloc_vec_nil", xaAirM4bExtraRootsOpts(cmod0b, bcloRefs0, bcloTbl, null))
            )
          )
        )
    );
    const roots = (al_truthy(cliMainP) ? er0 : xaAirM4bUnbackedJitRoots(uRefs, bcloRefs0, er0, compactP));
    const daemonP = xaAirM4bDaemonExportP(cmod0b);
    const allZeroP = ((!al_truthy(cliMainP)) ? xaAirM4bExportsAllZeroP(cmod0b) : null);
    const hasReplP = ((!al_truthy(cliMainP)) ? xaAirM4bExportsHasReplStepP(cmod0b) : null);
    const alts = (
      al_truthy(compactP)
        ? xaAirRtCompactElfAltsExt(uRefs, uAll, roots, daemonP, cmod0b, cliMainP, allZeroP, hasReplP)
        : null
    );
    const parP = al_or(xaAirRtRefsUseParP(uRefs), () => xaAirRtRefsUseParP(roots));
    const linkMode = (al_truthy(compactP) ? cons(sym("compact"), alts) : true);
    const fast = (
      ((index === null) || al_truthy(xaCmodSandboxP(cmod0b)))
        ? null
        : xaAirM4bSelectRtTmplAlts(index, uRefs, roots, bcloTbl, prep, compactP, alts, parP)
    );
    if ((!(fast === null))) {
      return fast;
    } else {
      const r1 = xaAirRtShakenRawFromRefsOpts("x86-64", uRefs, roots, linkMode, index);
      const v1 = nth(4n, r1);
      if ((al_truthy(xaSbHasP("rt_b_xa_jit_sandbox_isolated", v1)) &&
        (!(al_truthy(xaSbHasP("rt_sandbox_worker_main", v1)))))) {
        return xaAirRtShakenRawFromRefsOpts(
          "x86-64",
          uRefs,
          cons("rt_sandbox_worker_main", roots),
          linkMode,
          index
        );
      } else {
        return r1;
      }
    }
  }
}

/** Template-only runtime selection for a static x86-64 compile with explicit compact alias list `alts`. */
// local
function xaAirM4bSelectRtTmplAlts(index: unknown, uRefs: unknown, roots: unknown, bcloTbl: unknown, prep: unknown, compactP: unknown, alts: unknown, parP: unknown): unknown {
  const li = xaAirM4bTmplStandaloneLinkInfoAlts(index, alts);
  if ((li === null)) {
    return null;
  } else {
    const rnames = head(li);
    const recs = nth(2n, li);
    const wl0 = (
      al_truthy(compactP)
        ? xaRevPrepend(xaAirRtCompactCoreRoots(), xaRevPrepend(roots, uRefs))
        : xaAirM4bTmplErrRoots(rnames, xaRevPrepend(xaAirRtShakeCoreRoots(), xaRevPrepend(roots, uRefs)))
    );
    const seed = (
      ((!al_truthy(compactP)) &&
        (!(prep === null)) &&
        (!(al_at(prep, 4n) === null)) &&
        al_eq(compactP, al_at(prep, 7n)) &&
        (!al_truthy(parP)))
        ? al_at(prep, 4n)
        : new Map()
    );
    const v0 = xaAirM4bTmplReach(wl0, seed, recs, head(tail(li)), bcloTbl, index);
    const v1 = (
      ((!(v0 === null)) &&
        al_truthy(xaSbHasP("rt_b_xa_jit_sandbox_isolated", v0)) &&
        (!(al_truthy(xaSbHasP("rt_sandbox_worker_main", v0)))))
        ? xaAirM4bTmplReach(["rt_sandbox_worker_main"], v0, recs, head(tail(li)), bcloTbl, index)
        : v0
    );
    const kept = ((v1 === null) ? null : xaAirM4bTmplKept(rnames, v1, recs, null));
    if ((xaListLen(kept) < 2n)) {
      return null;
    } else if ((prep === null)) {
      return [xaCompRtLiveDataSelect(v1), kept, null, null, v1];
    } else {
      const live = xaAirRtLiveDataItems(al_at(prep, 1n), v1, null, null);
      return [head(live), kept, null, null, v1, [tail(live)]];
    }
  }
}

/** Template-only runtime selection for a static x86-64 compile using the default standalone JIT alias set. */
export function xaAirM4bSelectRtTmpl(index: unknown, uRefs: unknown, roots: unknown, bcloTbl: unknown, prep: unknown, compactP: unknown): unknown {
  return xaAirM4bSelectRtTmplAlts(index, uRefs, roots, bcloTbl, prep, compactP, (al_truthy(compactP) ? xaAirRtStandaloneJitAlts() : null), true);
}

/**
 * M4b Stage 2 from pre-scanned user runtime refs: shake (or keep whole for JIT hosts) and lower-compile the runtime,
 * stream trampolines + compat/stubs from offset 176 (or 272 when `jit-note-p` reserves the AIR JIT ELF note), and
 * collect `rt_jit_symtab` entries; returns (cmod sst bclo-refs jit-syms cli-main-p rt-kept).
 */
export function xaAirM4bStage2RtFromRefs(uRefs: unknown, cmod0b: unknown, usesJitP: unknown, bcloRefs0: unknown, hasQuosP: unknown, jitNoteP: unknown, compactP: unknown): unknown {
  return xaAirM4bStage2RtPrepTbl(uRefs, cmod0b, usesJitP, bcloRefs0, hasQuosP, jitNoteP, null, compactP, null);
}

/**
 * Link the selected runtime, reusing the fused wave's prepared index, trampolines, roots and data when available.
 * A JIT ELF note moves the code offset, so its link must rebuild the trampoline stream.
 */
export function xaAirM4bStage2RtPrep(uRefs: unknown, cmod0b: unknown, usesJitP: unknown, bcloRefs0: unknown, hasQuosP: unknown, jitNoteP: unknown, prep: unknown, compactP: unknown): unknown {
  return xaAirM4bStage2RtPrepTbl(uRefs, cmod0b, usesJitP, bcloRefs0, hasQuosP, jitNoteP, prep, compactP, null);
}

/** `xa-air-m4b-stage2-rt-prep` reusing a hoisted `bclo-tbl0` and lazily indexing only the needed template variant/pieces. */
// local
function xaAirM4bStage2RtPrepTbl(uRefs: unknown, cmod0b: unknown, usesJitP: unknown, bcloRefs0: unknown, hasQuosP: unknown, jitNoteP: unknown, prep: unknown, compactP: unknown, bcloTbl0: unknown): unknown {
  const bcloTbl = ((bcloTbl0 === null) ? xaAirRtBcloTable() : bcloTbl0);
  const index = (
    (prep === null)
      ? xaCompTmplIndexFast(xaAirM4bTmplTexts(), xaCmodO2P(cmod0b))
      : al_at(prep, 5n)
  );
  const raw = xaAirM4bSelectRtRawPrep(uRefs, cmod0b, usesJitP, bcloRefs0, hasQuosP, bcloTbl, index, prep, compactP);
  const rtData = nth(0n, raw);
  const rtRforms = nth(1n, raw);
  const rtFnLblMap = nth(3n, raw);
  const rtKept = (al_truthy(usesJitP) ? null : nth(4n, raw));
  const cliMainP = ((!al_truthy(usesJitP)) ? xaAirM4bMainExportP(cmod0b) : null);
  const trampIr = (
    (al_truthy(compactP) && (!al_truthy(usesJitP)))
      ? xaAirM4bTrampolineIrMask(xaAirM4bTrampMaskFromKept(cliMainP, rtKept, uRefs, bcloRefs0))
      : xaAirM4bTrampolineIrOpts(cliMainP)
  );
  const sst1a = xaStreamAddIr(
    trampIr,
    4194304n,
    xaStreamNew((al_truthy(jitNoteP) ? xaElfAirJitCodeOff() : xaElfCodeOff()), null)
  );
  const sst1 = (
    al_truthy(usesJitP)
      ? xaStreamAddIr(xaAirM4bJitCompatIr(), 4194304n, sst1a)
      : (() => {
        const stubs = xaAirM4bNonjitStubsIr(rtKept);
        if ((stubs === null)) {
          return sst1a;
        } else {
          return xaStreamAddIr(stubs, 4194304n, sst1a);
        }
      })()
  );
  const rpr = xaAirParLowerCompileRt(
    rtRforms,
    "x86-64",
    nth(2n, raw),
    (al_truthy(usesJitP) ? null : bcloTbl),
    rtData,
    rtFnLblMap,
    null,
    cmod0b,
    sst1,
    index
  );
  const cmod0d = nth(0n, rpr);
  const sst2a = nth(1n, rpr);
  const sst2 = (
    al_truthy(usesJitP)
      ? sst2a
      : [head(sst2a), xaM4bApplyZeroStubLbls(xaAirRtZeroStubAlts(), nth(1n, sst2a)), nth(2n, sst2a)]
  );
  const bcloRefs = (al_truthy(usesJitP) ? mapKeys(bcloTbl) : (pairp(nth(5n, raw)) ? xaAirM4bMergeBclos(bcloRefs0, xaAirRtBcloRefsFromLists(nth(2n, rpr), head(nth(5n, raw)))) : xaAirM4bMergeBclos(bcloRefs0, xaAirRtBcloRefsFromFnLists(nth(2n, rpr), rtData, null, bcloTbl))));
  const jitSyms = (
    al_truthy(usesJitP)
      ? (() => {
        const rtData0 = xaAirM4bRtDataOptsTbl(bcloRefs, null, bcloTbl);
        const defLbls = xaAirM4bCollectDataLbls(rtData0, xaLblPut("xa_bss_base", true, nth(1n, sst2)));
        return xaAirRtFilterDefinedSyms(xaAirRtJitSymsX64(rtFnLblMap, xaBeX64FpxUserTable()), defLbls, null);
      })()
      : null
  );
  return [cmod0d, sst2, bcloRefs, jitSyms, cliMainP, rtKept];
}

/** Parallel worker lowering one slice of user defs to AIR-H and running H-opt -> H2L -> L-opt for M4b Stage 1. */
export function xaAirM4bParVhlChunk(task: unknown): unknown {
  const baseDid = nth(0n, task);
  const chunkDefs = nth(1n, task);
  const fnSigs = nth(2n, task);
  const topFn = nth(3n, task);
  const pureClo = nth(4n, task);
  const st0 = xaAirLMkSt(fnSigs, new Map(), null, baseDid);
  const st0a = xaAirLStSetOpts(st0, pureClo, null, null, topFn);
  const lr = xaAirLLowerDefsLoop(chunkDefs, st0a, null);
  if (al_truthy(xaAirErrP(lr))) {
    return lr;
  } else {
    const hfuncs = head(tail(lr));
    const chunkData = tail(tail(lr));
    const dataKinds = xaAirH2lBuildDataKinds(chunkData, new Map());
    const lfuncs = xaAirParVhlList(hfuncs, dataKinds, null, null);
    return xaAirOk(cons(lfuncs, chunkData));
  }
}

/** M4b Stage 1: prepare user module, lower & optimize user functions to AIR-L (parallel when large), and detect JIT/bclo usage. */
/** @caps (!jit !io !try) */
export function xaAirM4bStage1User(forms: unknown, capsStr: unknown, shk: unknown, pure: unknown, o2: unknown): unknown {
  return xaAirM4bStage1UserMt(forms, capsStr, shk, pure, o2, null);
}

/** `xa-air-m4b-stage1-user` for a multi-target object build (`mt-opts` from xa-mt-opts-mk; nil = stock ELF64). */
/** @caps (!jit !io !try) */
export function xaAirM4bStage1UserMt(forms: unknown, capsStr: unknown, shk: unknown, pure: unknown, o2: unknown, mtOpts: unknown): unknown {
  return xaAirM4bStage1UserMtOpts(forms, capsStr, shk, pure, o2, mtOpts, null);
}

/** Prepare lowered user AIR for multi-target callers, checking it against unprivileged rules under sandboxing or a cap grant. */
/** @caps (!jit !io !try) */
export function xaAirM4bStage1UserMtOpts(forms: unknown, capsStr: unknown, shk: unknown, pure: unknown, o2: unknown, mtOpts: unknown, preemptP: unknown): unknown {
  return xaAirM4bStage1UserMtFpc(forms, capsStr, shk, pure, o2, mtOpts, preemptP, null);
}

/** `xa-air-m4b-stage1-user-mt-opts` threading an explicit `--fp-contract` override (`"fast"`, `"off"`, or `nil` for CLI fallback). */
/** @caps (!jit !io !try) */
export function xaAirM4bStage1UserMtFpc(forms: unknown, capsStr: unknown, shk: unknown, pure: unknown, o2: unknown, mtOpts: unknown, preemptP: unknown, fpContract: unknown): unknown {
  const cmod00 = (
    (mtOpts === null)
      ? xaXaoCmodFpContractMode(
        xaAirPrepCmodOpts(forms, capsStr, shk, null, pure, o2, null, null, true),
        fpContract
      )
      : xaXaoCmodFpContractMode(
        xaAirPrepCmodCore(
          forms,
          capsStr,
          shk,
          null,
          pure,
          o2,
          null,
          null,
          true,
          xaAirCliTcMode(),
          null,
          null,
          mtOpts
        ),
        fpContract
      )
  );
  const cmod0 = (al_truthy(preemptP) ? xaCmodWithAcrPreempt(cmod00) : cmod00);
  const topFn = xaAirPickTopFn(xaCmodXcmfuns(cmod0), 0n);
  const nF0 = al_wrap((xaListLen(xaCmodXcmfunord(cmod0)) + xaListLen(xaCmodXcmtops(cmod0))));
  const fnLblMap0 = xaAirBuildFnLblMap(cmod0, topFn);
  const sb = xaCmodSandboxP(cmod0);
  const verifyP = (al_truthy(sb) ? sb : al_bool((!(xaCmodCaps(cmod0) === null))));
  const parP = (
    al_bool((sb === null)) &&
    (
      al_bool((verifyP === null)) &&
      (al_bool((nF0 >= 160n)) && al_bool((xaAirWproofModuleProposalsP(cmod0) === null)))
    )
  );
  const resPr = (
    al_truthy(parP)
      ? (() => {
        const sr = xaAirLScanCmod(cmod0, topFn, null);
        if (al_truthy(xaAirErrP(sr))) {
          throw new Error(tail(sr));
        } else {
          const fnSigs = nth(0n, tail(sr));
          const defs = nth(1n, tail(sr));
          const pureClo = xaAirLCmodPureCloP(cmod0, true);
          const nDefs = xaListLen(defs);
          const nworkers = 8n;
          const qd = al_div(nDefs, nworkers);
          const rd = al_mod(nDefs, nworkers);
          const tasks = xaAirSplitChunksLoop(
            defs,
            0n,
            nworkers,
            qd,
            rd,
            0n,
            1000000n,
            fnSigs,
            topFn,
            pureClo,
            null,
            null,
            null
          );
          const resVec = pmapVec(xaAirM4bParVhlChunk, tasks);
          const mpr = xaAirMergeLowerChunks(resVec, 0n, null, null);
          const lfuncs = head(mpr);
          const modData = tail(mpr);
          const fnLblMap = xaAirRegLiftedLamsLoop(lfuncs, fnLblMap0, 0n);
          const cmod0b = xaAirPreinternDataLoop(modData, xaAirEmitLamClos(lfuncs, fnLblMap, topFn, cmod0));
          const dataMap = xaAirBuildDataMapLoop(modData, new Map());
          const lmod = xaAirMkMod("module", modData, lfuncs, ["target-independent"]);
          return [fnLblMap, cmod0b, dataMap, lmod];
        }
      })()
      : (() => {
        const lr = xaAirLLowerModCmodOpts(cmod0, topFn, ["module", true, null]);
        const hmod = (al_truthy(xaAirErrP(lr)) ? (() => { throw new Error(tail(lr)); })() : tail(lr));
        const modData = xaAirModData(hmod);
        const dataMap = xaAirBuildDataMapLoop(modData, new Map());
        const lmod = xaAirOptCompileHmod(null, hmod);
        const lfuncs = xaAirModFuncs(lmod);
        const fnLblMap = xaAirRegLiftedLamsLoop(lfuncs, fnLblMap0, 0n);
        const cmod0b = xaAirPreinternDataLoop(modData, xaAirEmitLamClos(lfuncs, fnLblMap, topFn, cmod0));
        return [fnLblMap, cmod0b, dataMap, lmod];
      })()
  );
  const fnLblMap = nth(0n, resPr);
  const cmod0b = nth(1n, resPr);
  const dataMap = nth(2n, resPr);
  const lmod = nth(3n, resPr);
  const _verify = (al_truthy(verifyP) ? xaAirM4bVerifyUser(lmod) : true);
  const bcloRefs0 = xaAirRtCollectBcloRefs(lmod, cmod0b);
  const usesJitP = xaAirM4bModUsesJitP(lmod, bcloRefs0);
  return [topFn, fnLblMap, cmod0b, dataMap, lmod, usesJitP, bcloRefs0];
}

/** Abort before emission if user AIR violates the module verifier's unprivileged rules. */
export function xaAirM4bVerifyUser(lmod: unknown): unknown {
  return xaAirM4bRequireVerified(xaAirVerifyModOpts(lmod, null));
}

/** Convert a verifier failure into a compiler diagnostic before any user code emission. */
export function xaAirM4bRequireVerified(res: unknown): unknown {
  if (al_truthy(head(res))) {
    return true;
  } else {
    throw new Error(xaAirDrvJoinErrs(nth(1n, res), ""));
  }
}

/** Collect exact x86-64 initializer runtime roots required by AIR functions `lfuncs` and module data `mod-data`. */
// local
function xaAirM4bModInitRoots(lfuncs: unknown, modData: unknown): unknown {
  return xaAirRtScanModDataRoots(
    modData,
    true,
    (al_truthy(xaAirRtScanFnsImmfP(lfuncs)) ? ["rt_b_f64"] : null)
  );
}

/** Build M4b runtime `.data` shaken directly by all labels referenced by `sst` and `udata` using a pre-built `bclo-tbl`. */
// local
function xaAirM4bRtDataForLiveTbl(bcloRefs: unknown, jitSyms: unknown, usesJitP: unknown, sst: unknown, udata: unknown, bcloTbl: unknown): unknown {
  const live = (
    al_truthy(usesJitP)
      ? null
      : xaAirM4bCollectUdataLbls(udata, xaAirM4bCollectCodeaccLbls(nth(2n, sst), new Map()))
  );
  return xaAirM4bRtDataShakenTbl(bcloRefs, jitSyms, live, bcloTbl);
}

/** Build M4b runtime `.data` shaken directly by all labels referenced by `sst` and `udata` (full layout for JIT hosts). */
// local
function xaAirM4bRtDataForLive(bcloRefs: unknown, jitSyms: unknown, usesJitP: unknown, sst: unknown, udata: unknown): unknown {
  return xaAirM4bRtDataForLiveTbl(bcloRefs, jitSyms, usesJitP, sst, udata, null);
}

/** M4b Stage 2 (`jit-note-p` reserves the AIR JIT ELF note) reusing a hoisted `bclo-tbl`. */
// local
function xaAirM4bStage2RtOptsTbl(lmod: unknown, cmod0b: unknown, usesJitP: unknown, bcloRefs0: unknown, jitNoteP: unknown, bcloTbl: unknown): unknown {
  const lfuncs = ((al_truthy(usesJitP) || (lmod === null)) ? null : xaAirModFuncs(lmod));
  const uRefs = ((lfuncs === null) ? null : xaAirRtShakeScanModFns(lfuncs, null));
  const qRoots = (
    (al_truthy(usesJitP) || (lmod === null))
      ? null
      : xaAirM4bModInitRoots(lfuncs, xaAirModData(lmod))
  );
  return xaAirM4bStage2RtPrepTbl(uRefs, cmod0b, usesJitP, bcloRefs0, qRoots, jitNoteP, null, true, bcloTbl);
}

/**
 * M4b Stage 2 (`jit-note-p` reserves the AIR JIT ELF note): select full or shaken AIR runtime, emit trampolines +
 * compat/stubs, compile RT functions, and collect `rt_jit_symtab`.
 */
export function xaAirM4bStage2RtOpts(lmod: unknown, cmod0b: unknown, usesJitP: unknown, bcloRefs0: unknown, jitNoteP: unknown): unknown {
  return xaAirM4bStage2RtOptsTbl(lmod, cmod0b, usesJitP, bcloRefs0, jitNoteP, null);
}

/**
 * True iff an M4b x86-64 binary is a JIT-capable compiler host (it links the JIT runtime and exports `xa-jit-compile`),
 * so it carries the `M4B_X64_JIT_V01` ELF note that `alien --jit-aln` requires.
 * Get the named export's membership without rebuilding the full ordered exports list.
 */
export function xaAirM4bJitNoteP(usesJitP: unknown, cmod: unknown): unknown {
  return (
    al_truthy(usesJitP)
      ? (
        al_truthy(xaSbHasP("xa-jit-compile", xaCmodXcmfuns(cmod)))
          ? (
            al_truthy(xaStrInListP("xa-jit-compile", xaCmodXcmfunord(cmod)))
              ? (() => {
                const exports = xaCmodXcmexports(cmod);
                if ((exports === null)) {
                  return al_bool((xaSbGetVal("xa-jit-compile", xaCmodXcmlocals(cmod)) === null));
                } else {
                  return xaStrInListP("xa-jit-compile", exports);
                }
              })()
              : null
          )
          : null
      )
      : null
  );
}

/** M4b Stage 3: compile user AIR-L functions in parallel and append `xa_init_program`. */
export function xaAirM4bStage3Compile(lfuncs: unknown, fnLblMap: unknown, dataMap: unknown, cmod0d: unknown, topFn: unknown, sst2: unknown): unknown {
  const fSp = xaAirSplitTopFn(lfuncs, topFn, xaCmodXcmfuns(cmod0d), null, null);
  const fpr = xaAirParCompileFns(head(fSp), null, fnLblMap, dataMap, cmod0d, null, sst2);
  const cmod1 = xaCmodUpd(head(fpr), _code, null);
  const sst3 = tail(fpr);
  const tpr = xaAirCompileTopIrs(tail(fSp), fnLblMap, dataMap, cmod1, null, null);
  const ipr = xaAirM4bCompileInitProgram(head(tpr), topFn, sst3);
  const modf = head(ipr);
  const sstf = xaAirStreamIrs(tail(tpr), tail(ipr));
  return cons(modf, sstf);
}

/**
 * Compile forms into a full-featured M4b x86-64 ELF64 binary backed completely by the AIR-compiled runtime, honoring
 * `--profile` (per-function fids; the sequential path also disables inlining), `--check-contracts`, and `--trace`.
 * It first tries the overlapped pipeline (`xa-air-m4b-overlap-elf`). If that raises anything, the canonical sequential
 * pipeline runs instead, outside the trap, so every error (and which error wins) is exactly the canonical one.
 */
/** @caps (!jit !io !try) */
export function xaCompileAirM4bElfFullProf(forms: unknown, capsStr: unknown, shk: unknown, prof: unknown, pure: unknown, o2: unknown, contracts: unknown, traceFn: unknown): unknown {
  const hd = xaAirPrepCmodHead(
    forms,
    capsStr,
    shk,
    prof,
    pure,
    o2,
    contracts,
    traceFn,
    true,
    xaAirCliTcMode(),
    null,
    null,
    null
  );
  return xaAirM4bElfFromPrep(al_at(hd, 0n), al_at(hd, 1n), o2, prof);
}

/** Verified builds materialize a whole user module and never retry with the unchecked fused pipeline. */
/** @caps (!jit !io !try) */
export function xaAirM4bElfFromPrep(mod1c: unknown, mres0: unknown, o2: unknown, prof: unknown): unknown {
  const mod = xaXaoCmodFpContract(mod1c);
  if (al_truthy(xaCliVerifyIrP())) {
    return xaAirM4bVerifiedCmodElf(xaAirPrepCmodCanonTail(mod, mres0, o2), prof);
  } else {
    const r = xaTry(
      (() => {
        return xaAirM4bOverlapElf(mod, mres0, o2, prof);
      })
    );
    if (al_equal(al_at(r, 0n), sym("ok"))) {
      return al_at(r, 1n);
    } else {
      return xaCompileAirM4bCmodElf(xaAirPrepCmodCanonTail(mod, mres0, o2), prof);
    }
  }
}

/**
 * Checked twin of `xa-compile-air-m4b-cmod-elf-chk`: the same `-O2` inline plan and inlining decisions, then one
 * sequential finish that verifies the optimized user AIR and every function's backend IR before emission.
 */
/** @caps (!jit !try) */
export function xaAirM4bVerifiedCmodElf(cmod: unknown, prof: unknown): unknown {
  const topFn = xaAirPickTopFn(xaCmodXcmfuns(cmod), 0n);
  const noInl = xaAirM4bNoInlineP(cmod, prof);
  const inlineP = (
    al_truthy(xaCmodO2P(cmod))
      ? (al_bool((!al_truthy(xaCmodSandboxP(cmod)))) && al_bool((noInl === null)))
      : null
  );
  const plan = (al_truthy(inlineP) ? xaAirM4bInlinePlan(cmod) : new Map());
  if ((al_len(plan) > 0n)) {
    const pk = xaAirM4bO2InlinePick(cmod, plan, topFn);
    return xaAirM4bFinishHmodIr(nth(0n, pk), topFn, null, null, true, xaAirMkMod("module", nth(2n, pk), nth(1n, pk), ["target-independent"]), true);
  } else {
    const lr = xaAirLLowerModCmodOpts(cmod, topFn, ["module", true, null]);
    const hmod = (al_truthy(xaAirErrP(lr)) ? (() => { throw new Error(tail(lr)); })() : tail(lr));
    return xaAirM4bFinishHmodIr(cmod, topFn, prof, inlineP, noInl, hmod, true);
  }
}

/**
 * Overlapped back half of `xa-compile-air-m4b-elf-full-prof`: the pure validating type check (the `-O2` declared-type
 * precheck when it applies, else the final pass's generic checker) is deferred into the parallel codegen wave as one
 * more task. Every path runs a pending check before returning, and deferring changes no module, so a returned ELF is
 * byte-identical to the canonical one; on any raise the caller falls back to the canonical pipeline.
 */
/** @caps (!jit !try) */
export function xaAirM4bOverlapElf(mod1c: unknown, mres0: unknown, o2: unknown, prof: unknown): unknown {
  const chk0 = (
    (al_truthy(o2) && al_truthy(xaO2PrecheckAppliesP(mod1c)))
      ? [sym("o2pre"), mod1c, mres0]
      : null
  );
  const tl = xaAirPrepCmodTail(mod1c, mres0, o2, al_bool((!(chk0 === null))), al_bool((chk0 === null)));
  const chk = ((chk0 === null) ? tail(tl) : chk0);
  return xaCompileAirM4bCmodElfChk(head(tl), prof, chk);
}

/** Test whether a lowercased symbol name is one of the four JIT/sandbox builtins requiring the full runtime. */
export function xaAirM4bJitBiNameP(nm: unknown): unknown {
  return (
    al_equal(nm, "xa-jit-call") ||
    (
      al_equal(nm, "xa-jit-sandbox") ||
      (al_equal(nm, "xa-jit-sandbox-stats") || al_equal(nm, "xa-jit-sandbox-isolated"))
    )
  );
}

/** Check whether any symbol inside an S-expression binder/pattern tree matches a JIT builtin name. */
export function xaAirM4bSexpHasJitBiP(stk: unknown): unknown {
  if ((stk === null)) {
    return null;
  } else {
    const x = head(stk);
    const rem = tail(stk);
    if (symbolp(x)) {
      if (al_truthy(xaAirM4bJitBiNameP(al_str(x)))) {
        return true;
      } else {
        return xaAirM4bSexpHasJitBiP(rem);
      }
    } else if (pairp(x)) {
      return xaAirM4bSexpHasJitBiP(cons(head(x), cons(tail(x), rem)));
    } else {
      return xaAirM4bSexpHasJitBiP(rem);
    }
  }
}

/** Push each element of a proper or dotted expression list onto the scan worklist `stk`. */
export function xaAirM4bPushElems(xs: unknown, stk: unknown): unknown {
  if (pairp(xs)) {
    return xaAirM4bPushElems(tail(xs), cons(head(xs), stk));
  } else {
    return stk;
  }
}

/** Check whether any binder LHS in a `let`/`let*`/`par-let` binding list shadows a JIT builtin name, pushing RHS expressions onto `stk`. */
export function xaAirM4bScanLetBnds(bnds: unknown, stk: unknown): unknown {
  if ((pairp(bnds) === null)) {
    return cons(null, stk);
  } else if (pairp(head(bnds))) {
    const b = head(bnds);
    if (al_truthy(xaAirM4bSexpHasJitBiP([head(b)]))) {
      return cons(true, null);
    } else {
      return xaAirM4bScanLetBnds(tail(bnds), xaAirM4bPushElems(tail(b), stk));
    }
  } else {
    return xaAirM4bScanLetBnds(tail(bnds), stk);
  }
}

/** Check whether any `match` arm pattern shadows a JIT builtin name, pushing arm body expressions onto `stk`. */
export function xaAirM4bScanMatchArms(arms: unknown, stk: unknown): unknown {
  if ((pairp(arms) === null)) {
    return cons(null, stk);
  } else if (pairp(head(arms))) {
    const arm = head(arms);
    if (al_truthy(xaAirM4bSexpHasJitBiP([head(arm)]))) {
      return cons(true, null);
    } else {
      return xaAirM4bScanMatchArms(tail(arms), xaAirM4bPushElems(tail(arm), stk));
    }
  } else {
    return xaAirM4bScanMatchArms(tail(arms), stk);
  }
}

/** Push test and body expressions of every `cond` clause onto `stk` without treating clauses as call forms. */
export function xaAirM4bPushCondCls(cls: unknown, stk: unknown): unknown {
  if ((pairp(cls) === null)) {
    return stk;
  } else if (pairp(head(cls))) {
    return xaAirM4bPushCondCls(tail(cls), xaAirM4bPushElems(head(cls), stk));
  } else {
    return xaAirM4bPushCondCls(tail(cls), stk);
  }
}

/** Push body expressions of every `case` clause onto `stk`, skipping quoted datum key heads. */
export function xaAirM4bPushCaseCls(cls: unknown, stk: unknown): unknown {
  if ((pairp(cls) === null)) {
    return stk;
  } else if (pairp(head(cls))) {
    return xaAirM4bPushCaseCls(tail(cls), xaAirM4bPushElems(tail(head(cls)), stk));
  } else {
    return xaAirM4bPushCaseCls(tail(cls), stk);
  }
}

/** Scan an unquoted expression worklist for unshadowed `(xa-jit-call ...)` / `(xa-jit-sandbox* ...)` calls. */
export function xaAirM4bExprJitScan(stk: unknown, found: unknown): unknown {
  if ((stk === null)) {
    return found;
  } else {
    const x = head(stk);
    const rem = tail(stk);
    if ((!pairp(x))) {
      return xaAirM4bExprJitScan(rem, found);
    } else {
      const hd = head(x);
      const tl = tail(x);
      if ((!symbolp(hd))) {
        return xaAirM4bExprJitScan(cons(hd, xaAirM4bPushElems(tl, rem)), found);
      } else if (al_eq(hd, sym("quote"))) {
        return xaAirM4bExprJitScan(rem, found);
      } else if (((al_eq(hd, sym("let")) || al_eq(hd, sym("let*")) || al_eq(hd, sym("par-let"))) && pairp(tl))) {
        const br = xaAirM4bScanLetBnds(head(tl), xaAirM4bPushElems(tail(tl), rem));
        if (al_truthy(head(br))) {
          return null;
        } else {
          return xaAirM4bExprJitScan(tail(br), found);
        }
      } else if (((al_eq(hd, sym("lambda")) || al_eq(hd, sym("mv-let")) || al_eq(hd, sym("bind"))) && pairp(tl))) {
        if (al_truthy(xaAirM4bSexpHasJitBiP([head(tl)]))) {
          return null;
        } else {
          return xaAirM4bExprJitScan(xaAirM4bPushElems(tail(tl), rem), found);
        }
      } else if ((al_eq(hd, sym("match")) && pairp(tl))) {
        const mr = xaAirM4bScanMatchArms(tail(tl), cons(head(tl), rem));
        if (al_truthy(head(mr))) {
          return null;
        } else {
          return xaAirM4bExprJitScan(tail(mr), found);
        }
      } else if (al_eq(hd, sym("cond"))) {
        return xaAirM4bExprJitScan(xaAirM4bPushCondCls(tl, rem), found);
      } else if ((al_eq(hd, sym("case")) && pairp(tl))) {
        return xaAirM4bExprJitScan(xaAirM4bPushCaseCls(tail(tl), cons(head(tl), rem)), found);
      } else {
        const hn = al_str(hd);
        if (al_equal(hn, "__xa_vec_lit")) {
          return xaAirM4bExprJitScan(rem, found);
        } else if (((!(al_equal(hn, "xa-jit-call"))) && al_truthy(xaAirM4bJitBiNameP(hn)))) {
          return xaAirM4bExprJitScan(xaAirM4bPushElems(tl, rem), true);
        } else {
          return xaAirM4bExprJitScan(xaAirM4bPushElems(tl, rem), found);
        }
      }
    }
  }
}

/** Scan reachable module functions for any unshadowed call to a JIT builtin so full RT linking can overlap user codegen. */
export function xaAirM4bDefunsJitCallP(names: unknown, funs: unknown): unknown {
  if ((names === null)) {
    return null;
  } else {
    const frec = tail(xaSbGet(head(names), funs));
    const pnames = xaParamNamesList(nth(2n, frec), null);
    if (((!al_truthy(xaAirM4bSexpHasJitBiP(pnames))) &&
      al_truthy(xaAirM4bExprJitScan(nth(3n, frec), null)))) {
      return true;
    } else {
      return xaAirM4bDefunsJitCallP(tail(names), funs);
    }
  }
}

/** Conservative zero-false-positive pre-JIT check on `cmod0`: true if a JIT host entrypoint is defined or an unshadowed JIT builtin call exists. */
export function xaAirM4bPreJitP(cmod0: unknown): unknown {
  const funs0 = xaCmodXcmfuns(cmod0);
  if (((!(xaSbGet("xa-jit-compile", funs0) === null)) ||
    (!(xaSbGet("xa-jit-compile-sandbox", funs0) === null)) ||
    (!(xaSbGet("xa_jit_compile", funs0) === null)) ||
    (!(xaSbGet("xa_jit_compile_sandbox", funs0) === null)))) {
    return true;
  } else if (((!(xaSbGet("xa-jit-call", funs0) === null)) ||
    (!(xaSbGet("xa-jit-sandbox", funs0) === null)) ||
    (!(xaSbGet("xa-jit-sandbox-stats", funs0) === null)) ||
    (!(xaSbGet("xa-jit-sandbox-isolated", funs0) === null)))) {
    return null;
  } else if (al_truthy(xaAirM4bExprJitScan(xaCmodXcmtops(cmod0), null))) {
    return true;
  } else {
    return xaAirM4bDefunsJitCallP(xaCmodXcmfunord(cmod0), funs0);
  }
}

/** Check whether an AIR operand list contains an `imm-sym` referencing any JIT/sandbox runtime routine or closure. */
export function xaAirM4bOpsJitP(ops: unknown): unknown {
  if ((ops === null)) {
    return null;
  } else {
    const o = head(ops);
    if ((pairp(o) &&
      al_eq(head(o), sym("imm-sym")) &&
      al_truthy(xaAirM4bFullRuntimeRefP(al_str(nth(1n, o)))))) {
      return true;
    } else {
      return xaAirM4bOpsJitP(tail(ops));
    }
  }
}

/** Check whether any instruction in a block instruction vector references a JIT runtime symbol. */
export function xaAirM4bInstsJitP(insts: unknown, i: unknown, n: unknown): unknown {
  if ((i >= n)) {
    return null;
  } else if (al_truthy(xaAirM4bOpsJitP(xaAirInstArgs(al_at(insts, i))))) {
    return true;
  } else {
    return xaAirM4bInstsJitP(insts, al_wrap((i + 1n)), n);
  }
}

/** Check whether any block of a lowered AIR function references a JIT runtime symbol. */
export function xaAirM4bBlksJitP(blks: unknown, i: unknown, n: unknown): unknown {
  if ((i >= n)) {
    return null;
  } else {
    const b = al_at(blks, i);
    const ins = xaAirBlkInsts(b);
    if ((al_truthy(xaAirM4bInstsJitP(ins, 0n, al_len(ins))) ||
      al_truthy(xaAirM4bOpsJitP(xaAirTermArgs(xaAirBlkTerm(b)))))) {
      return true;
    } else {
      return xaAirM4bBlksJitP(blks, al_wrap((i + 1n)), n);
    }
  }
}

/** Exact JIT-requirement check over already-lowered AIR-H functions (exits on first JIT reference). */
export function xaAirM4bHfuncsJitP(fns: unknown): unknown {
  if ((fns === null)) {
    return null;
  } else {
    const fn = head(fns);
    const blks = xaAirFnBlocks(fn);
    if ((al_truthy(xaAirRtJitFnNameP(xaAirFnName(fn))) ||
      al_truthy(xaAirM4bBlksJitP(blks, 0n, al_len(blks))))) {
      return true;
    } else {
      return xaAirM4bHfuncsJitP(tail(fns));
    }
  }
}

/** Parallel fused worker compiling a slice of already-lowered AIR-H functions (H-opt -> H2L -> L-opt -> BE -> stream). */
export function xaAirM4bParFusedHfuncChunk(task: unknown): unknown {
  const baseId = nth(0n, task);
  const chunkHfuncs = nth(1n, task);
  const cmodw = nth(2n, task);
  const dataKinds = nth(3n, task);
  const flmIn = nth(4n, task);
  const fnLblMap = (
    ((!(flmIn === null)) && flmIn.has(sym("xa-fpx-preconditions")))
      ? flmIn
      : xaBeX64FpxLabelMap(flmIn)
  );
  const dataMap = nth(5n, task);
  const topFn = nth(6n, task);
  const wopts = nth(7n, task);
  const initJitP = nth(0n, wopts);
  const prof = nth(1n, wopts);
  const wt2 = tail(tail(wopts));
  const hoistBclo = (pairp(wt2) ? head(wt2) : null);
  const hoistTgt = ((pairp(wt2) && pairp(tail(wt2))) ? head(tail(wt2)) : null);
  const kdCtx = ((pairp(wt2) && pairp(tail(wt2)) && pairp(tail(tail(wt2)))) ? head(tail(tail(wt2))) : null);
  const m0 = xaCmodUpd(
    cmodw,
    _code,
    null,
    _cold,
    null,
    _id,
    baseId,
    _lams,
    null,
    _symord,
    null,
    _strord,
    null,
    _bigord,
    null,
    _quos,
    null,
    _data,
    null,
    _dbg,
    xaDwsDbgWorker(xaCmodXcmdbg(cmodw), baseId)
  );
  const bcloTbl = (al_truthy(initJitP) ? new Map() : ((!(hoistBclo === null)) ? hoistBclo : xaAirRtBcloTable()));
  const target = ((hoistTgt === null) ? xaAirRaTargetX64() : hoistTgt);
  const pctx = ((prof === null) ? null : cons(xaCmodXcmfuns(m0), topFn));
  const res = xaAirM4bParFusedChunkLoop(chunkHfuncs, dataKinds, fnLblMap, dataMap, bcloTbl, m0, xaStreamNew(0n, null), null, target, initJitP, new Map(), null, new Map(), null, pctx, kdCtx);
  const mf = nth(0n, res);
  const csst = nth(1n, res);
  const sdefs = nth(2n, res);
  const jit0 = nth(3n, res);
  const bseen0 = nth(4n, res);
  const bacc0 = nth(5n, res);
  const rtRefs = nth(6n, res);
  const mfd = xaCmodXcmdata(mf);
  const mfq = xaCmodXcmquos(mf);
  const b2 = (
    (al_truthy(jit0) || (mfd === null))
      ? cons(bseen0, bacc0)
      : xaAirRtScanSexpBclos(mfd, bcloTbl, bseen0, bacc0)
  );
  const b3 = (
    (al_truthy(jit0) || (mfq === null))
      ? b2
      : xaAirRtScanSexpBclos(mfq, bcloTbl, head(b2), tail(b2))
  );
  const bclos = (al_truthy(jit0) ? null : reverse(tail(b3)));
  const jitF = (al_truthy(jit0) ? jit0 : xaAirM4bAnyFullRuntimeRefP(bclos));
  const cpos0 = head(csst);
  const cpad = xaAlign16Pad(cpos0);
  const cpos = al_wrap((cpos0 + cpad));
  const cacc = xaPushNops(cpad, nth(2n, csst));
  const packed = xaParPackCacc(cacc, 0n, null, null);
  const pchunk = [
    cpos,
    nth(0n, packed),
    nth(1n, packed),
    nth(2n, packed),
    sdefs,
    xaCmodXcmcold(mf),
    xaCmodXcmsymord(mf),
    xaCmodXcmstrord(mf),
    xaCmodXcmbigord(mf),
    mfq,
    mfd,
    xaCmodXcmdbg(mf)
  ];
  return [pchunk, jitF, bclos, (al_truthy(jitF) ? null : rtRefs)];
}

/**
 * Single-worker full-JIT RT compiler running inside the unified `pmap-vec` wave: loads raw RT forms, pre-interns
 * RT data, parses the template table, links all routines (with live fallback), packs bytes, and builds JIT sym candidates.
 */
export function xaCompRtParFullWorker(task: unknown): unknown {
  const baseId = nth(0n, task);
  const mod1b = nth(1n, task);
  const rtFast = xaCompRtFullFast();
  const rtData = nth(0n, rtFast);
  const rtRforms = nth(1n, rtFast);
  const rtFnLblMap = nth(3n, rtFast);
  const m0a = xaCmodUpd(
    mod1b,
    _code,
    null,
    _cold,
    null,
    _id,
    baseId,
    _lams,
    null,
    _symord,
    null,
    _strord,
    null,
    _bigord,
    null,
    _quos,
    null,
    _data,
    null
  );
  const m0 = xaAirPreinternDataLoop(rtData, m0a);
  const tmpl = xaCompTmplIndex(xaAirM4bTmplTexts());
  const starts = xaCompRtTmplStarts(rtRforms, tmpl, m0, null);
  const res = (
    (!(starts === null))
      ? xaCompRtTmplChunkLoop(starts, xaCmodXcmid(m0), m0, 0n, null, null, null, null, tmpl)
      : (() => {
        const fullForms = xaAirRtFullMergedForms();
        const sigs = xaAirRtScanModSigs(fullForms, xaAirRtDefaultSigs());
        const fullLblMap = xaAirRtAddTrampLbls(xaAirRtHdrLblLoop(fullForms, new Map()));
        const rtDm = xaBeX64BuildDataMapLoop(rtData, new Map());
        const target = xaAirRaTargetX64();
        return xaAirParRtLowerCompileLoop(
          rtRforms,
          "x86-64",
          sigs,
          null,
          fullLblMap,
          rtDm,
          m0,
          xaStreamNew(0n, null),
          null,
          target,
          null,
          tmpl
        );
      })()
  );
  const mf = nth(0n, res);
  const csst = nth(1n, res);
  const cpos0 = head(csst);
  const cpad = xaAlign16Pad(cpos0);
  const cpos = al_wrap((cpos0 + cpad));
  const cacc = xaPushNops(cpad, nth(2n, csst));
  const packed = xaParPackCacc(cacc, 0n, null, null);
  return [
    cpos,
    nth(0n, packed),
    nth(1n, packed),
    nth(2n, packed),
    nth(2n, res),
    xaCmodXcmcold(mf),
    xaCmodXcmsymord(mf),
    xaCmodXcmstrord(mf),
    xaCmodXcmbigord(mf),
    xaCmodXcmquos(mf),
    xaCmodXcmdata(mf),
    xaAirRtJitSymsX64(rtFnLblMap, xaBeX64FpxUserTable())
  ];
}

/**
 * Unified single-wave worker dispatching user def chunks, user AIR-H chunks, the full RT worker, and a deferred
 * frontend type check (`tychk`, see `xa-air-run-deferred-chk`) in one `pmap-vec`.
 */
export function xaAirM4bUnifiedWorker(task: unknown): unknown {
  const tag = head(task);
  if (al_eq(tag, sym("tychk"))) {
    return xaAirRunDeferredChk(tail(task));
  } else if (al_eq(tag, sym("rt-full"))) {
    return xaCompRtParFullWorker(tail(task));
  } else if (al_eq(tag, sym("rt"))) {
    return xaCompRtParTmplChunk(tail(task));
  } else if (al_eq(tag, sym("hfn"))) {
    return head(xaAirM4bParFusedHfuncChunk(tail(task)));
  } else {
    return head(xaAirM4bParFusedChunk(tail(task)));
  }
}

/** Pack LPT def chunks into a list of `xa-air-m4b-par-fused-chunk` tasks (tagged with `tag` when non-nil). */
export function xaAirM4bMkDefTasks(chunks: unknown, k: unknown, id0: unknown, cmodw: unknown, fnSigs: unknown, fnLblMap0: unknown, topFn: unknown, wopts: unknown, tag: unknown, acc: unknown): unknown {
  if ((chunks === null)) {
    return reverse(acc);
  } else {
    const raw = [
      k,
      (id0 + ((k + 1n) * 10000000n)),
      ((k + 1n) * 1000000n),
      head(chunks),
      cmodw,
      fnSigs,
      fnLblMap0,
      topFn,
      wopts
    ];
    const item = ((tag === null) ? raw : cons(tag, raw));
    return xaAirM4bMkDefTasks(tail(chunks), al_wrap((k + 1n)), id0, cmodw, fnSigs, fnLblMap0, topFn, wopts, tag, cons(item, acc));
  }
}

/** Pack LPT AIR-H function chunks into a list of `xa-air-m4b-par-fused-hfunc-chunk` tasks (tagged with `tag` when non-nil). */
export function xaAirM4bMkHfnTasks(chunks: unknown, k: unknown, id0: unknown, cmodw: unknown, dataKinds: unknown, fnLblMap: unknown, dataMap: unknown, topFn: unknown, wopts: unknown, tag: unknown, acc: unknown): unknown {
  if ((chunks === null)) {
    return reverse(acc);
  } else {
    const raw = [(id0 + ((k + 1n) * 10000000n)), head(chunks), cmodw, dataKinds, fnLblMap, dataMap, topFn, wopts];
    const item = ((tag === null) ? raw : cons(tag, raw));
    return xaAirM4bMkHfnTasks(tail(chunks), al_wrap((k + 1n)), id0, cmodw, dataKinds, fnLblMap, dataMap, topFn, wopts, tag, cons(item, acc));
  }
}

/**
 * `pmap-vec` worker for a non-JIT fused wave: `(tychk . chk)` runs a deferred type check, `(rtprep . task)` the runtime
 * preparation (`xa-air-m4b-rt-prep`), and `(hfn . task)` and `(def . task)` return the complete fused AIR-H / def chunk
 * results.
 */
export function xaAirM4bChkWaveWorker(task: unknown): unknown {
  const tag = head(task);
  if (al_eq(tag, sym("tychk"))) {
    return xaAirRunDeferredChk(tail(task));
  } else if (al_eq(tag, sym("rtprep"))) {
    return xaAirM4bRtPrep(tail(task));
  } else if (al_eq(tag, sym("hfn"))) {
    return xaAirM4bParFusedHfuncChunk(tail(task));
  } else {
    return xaAirM4bParFusedChunk(tail(task));
  }
}

/**
 * Runtime work a shaken static M4b compile needs from no user runtime reference, run as one more task of the fused user
 * wave (a worker that finished its chunks takes it while the slowest chunk finishes) instead of on the critical path
 * after the wave: the trampoline stream at the static code offset, the parsed non-PAL portable data records with their
 * builtin closures, the builtin closures of a module's data and quotes and of AIR data, the template index and the
 * template reachability closure of the roots every static ELF keeps (nil without complete templates). Transferring
 * them back costs the main thread far less than building them. `task` is (cmodp-or-nil ir-data-or-nil cli-main-p o2-p).
 * Returns #(trampoline-sst data-items cmod-bclos data-bclos visited index cli-main-p compact-p).
 */
export function xaAirM4bRtPrep(task: unknown): unknown {
  return xaAirM4bRtPrepIndex(task, xaCompTmplIndex(xaAirM4bTmplTexts()));
}

/** `xa-air-m4b-rt-prep` over a given template index (the template generator checks freshly built tables with it). */
export function xaAirM4bRtPrepIndex(task: unknown, index: unknown): unknown {
  const cmodp = nth(0n, task);
  const md = nth(1n, task);
  const cliMainP = nth(2n, task);
  const bcloTbl = xaAirRtBcloTable();
  const pal = xaAirRtPalData();
  const compactP = true;
  const prepAlts = cons(cons("rt_sb_unlock_locks", "rt_sb_unlock_locks_nopar"), xaAirRtStandaloneJitAlts());
  const li = xaAirM4bTmplStandaloneLinkInfoAlts(index, prepAlts);
  return [
    xaStreamAddIr(xaAirM4bTrampolineIrOpts(cliMainP), 4194304n, xaStreamNew(xaElfCodeOff(), null)),
    xaAirRtStaticDataItems(xaAirRtFullDataFormsPal(pal), xaAirM4bStaticPalLabels(pal), bcloTbl, null),
    ((cmodp === null) ? null : xaAirRtCollectBcloRefs(null, cmodp)),
    ((md === null) ? null : reverse(tail(xaAirRtScanSexpBclos(md, bcloTbl, new Map(), null)))),
    (
      (li === null)
        ? null
        : xaAirM4bTmplReach(
          xaAirM4bTmplErrRoots(head(li), xaRevPrepend(xaAirRtShakeCoreRoots(), xaAirM4bStaticRtRoots())),
          new Map(),
          nth(2n, li),
          head(tail(li)),
          bcloTbl,
          index
        )
    ),
    index,
    cliMainP,
    compactP
  ];
}

/** The PAL-only data labels a static x86-64 ELF drops unconditionally (keeping `rt_d_ffi_*` gated by `rt_ffi_trap_msg`). */
export function xaAirM4bStaticPalLabels(pal: unknown): unknown {
  if (al_truthy(xaAirRtStaticTargetP("x86-64"))) {
    return xaAirRtPalNonffiLabelSet(pal, new Map());
  } else {
    return new Map();
  }
}

/** Collect `v[i..k)` into a fresh vector, walking `k` down (used to drop the deferred-check slot from wave results). */
export function xaAirVecFromLoop(v: unknown, i: unknown, k: unknown, acc: unknown): unknown {
  if ((k <= i)) {
    return xaAirListToVec(acc);
  } else {
    return xaAirVecFromLoop(v, i, al_wrap((k - 1n)), cons(al_at(v, al_wrap((k - 1n))), acc));
  }
}

/** Scan a `cmod`'s data and quote lists for builtin-closure references using a pre-built `bclo-tbl`. */
// local
function xaAirM4bCmodBclosTbl(cmod: unknown, bcloTbl: unknown): unknown {
  const d = xaCmodXcmdata(cmod);
  const q = xaCmodXcmquos(cmod);
  if (((d === null) && (q === null))) {
    return null;
  } else {
    const r0 = ((d === null) ? cons(new Map(), null) : xaAirRtScanSexpBclos(d, bcloTbl, new Map(), null));
    const r1 = ((q === null) ? r0 : xaAirRtScanSexpBclos(q, bcloTbl, head(r0), tail(r0)));
    return reverse(tail(r1));
  }
}

/**
 * Results of a fused wave `tasks` (`hfn` or `def` chunk tasks) plus optional runtime preparation task `prep`
 * and deferred type check `chk`. When `prep` is nil, no heavy runtime index or data graph crosses the worker
 * transfer buffer (`rt_w2p_xfer_pack_opt`), and an unchecked wave dispatches `pmap-vec` directly without tagging.
 * Returns (chunk-results . preparation).
 */
export function xaAirM4bPmapFused(tasks: unknown, tag: unknown, chk: unknown, prep: unknown): unknown {
  const n = al_len(tasks);
  if (((prep === null) && (chk === null))) {
    return cons(
      pmapVec((al_eq(tag, sym("hfn")) ? xaAirM4bParFusedHfuncChunk : xaAirM4bParFusedChunk), tasks),
      null
    );
  } else if ((prep === null)) {
    const rv = pmapVec(
      xaAirM4bChkWaveWorker,
      xaAirListToVec(xaAirM4bTagTasksLoop(tasks, tag, al_wrap((n - 1n)), [cons(sym("tychk"), chk)]))
    );
    return cons(xaAirVecFromLoop(rv, 0n, n, null), null);
  } else {
    const tail_2 = cons(cons(sym("rtprep"), prep), ((chk === null) ? null : [cons(sym("tychk"), chk)]));
    const rv = pmapVec(
      xaAirM4bChkWaveWorker,
      xaAirListToVec(xaAirM4bTagTasksLoop(tasks, tag, al_wrap((n - 1n)), tail_2))
    );
    return cons(xaAirVecFromLoop(rv, 0n, n, null), al_at(rv, n));
  }
}

/** Tag every task of `tasks[0..i]` with `tag`, preserving order. */
export function xaAirM4bTagTasksLoop(tasks: unknown, tag: unknown, i: unknown, acc: unknown): unknown {
  if ((i < 0n)) {
    return acc;
  } else {
    return xaAirM4bTagTasksLoop(tasks, tag, al_wrap((i - 1n)), cons(cons(tag, al_at(tasks, i)), acc));
  }
}

/**
 * Execute User chunks, optional Top chunk, and the single full RT worker in ONE `pmap-vec` wave for full-JIT builds,
 * hiding all RT loading, template indexing, and linking completely behind user codegen, then emit the deterministic ELF64.
 * A pending deferred type check `chk` rides the same wave as its last task (see `xa-air-m4b-pmap-fused`).
 */
export function xaAirM4bFinishUnifiedJit(cmodp: unknown, topFn: unknown, userTasks: unknown, topTask: unknown, kUser: unknown, idBase: unknown, chk: unknown): unknown {
  const hasTop = al_bool((!(topTask === null)));
  const rtOff = (al_truthy(hasTop) ? al_wrap((kUser + 1n)) : kUser);
  const cmodwRt = xaAirStripCmodWorker(cmodp, xaCmodXcmprof(cmodp));
  const idRt = (idBase + ((rtOff + 3n) * 10000000n));
  const rtTask = cons(sym("rt-full"), [idRt, cmodwRt]);
  const tailTasks = (al_truthy(hasTop) ? [topTask, rtTask] : [rtTask]);
  const allList = xaAppendFast(userTasks, tailTasks);
  const resVec = (
    (chk === null)
      ? pmapVec(xaAirM4bUnifiedWorker, xaAirListToVec(allList))
      : (() => {
        const rv = pmapVec(xaAirM4bUnifiedWorker, xaAirListToVec(xaAppendFast(allList, [cons(sym("tychk"), chk)])));
        return xaAirVecFromLoop(rv, 0n, al_wrap((al_len(rv) - 1n)), null);
      })()
  );
  const jitNoteP = xaAirM4bJitNoteP(true, cmodp);
  const sst0 = xaStreamNew((al_truthy(jitNoteP) ? xaElfAirJitCodeOff() : xaElfCodeOff()), null);
  const sst1a = xaStreamAddIr(xaAirM4bTrampolineIr(), 4194304n, sst0);
  const sst1 = xaStreamAddIr(xaAirM4bJitCompatIr(), 4194304n, sst1a);
  const rpos0 = head(sst1);
  const rpad0 = xaAlign16Pad(rpos0);
  const rpr = xaParMergeChunksRange(
    resVec,
    rtOff,
    al_wrap((rtOff + 1n)),
    cmodp,
    4194304n,
    al_wrap((rpos0 + rpad0)),
    nth(1n, sst1),
    xaPushNops(rpad0, nth(2n, sst1)),
    xaCmodXcmcold(cmodp),
    xaCmodXcmsyms(cmodp),
    xaCmodXcmsymord(cmodp),
    xaCmodXcmstrs(cmodp),
    xaCmodXcmstrord(cmodp),
    xaCmodXcmbigs(cmodp),
    xaCmodXcmbigord(cmodp),
    xaCmodXcmquos(cmodp),
    xaCmodXcmdata(cmodp),
    true
  );
  const cmod0d = head(rpr);
  const sst2 = tail(rpr);
  const rtJitCands = nth(11n, al_at(resVec, rtOff));
  const bcloRefs = mapKeys(xaAirRtBcloTable());
  const rtData0 = xaAirM4bRtDataOpts(bcloRefs, null);
  const defLbls = xaAirM4bCollectDataLbls(rtData0, xaLblPut("xa_bss_base", true, nth(1n, sst2)));
  const jitSyms = xaAirRtFilterDefinedSyms(rtJitCands, defLbls, null);
  const upos0 = head(sst2);
  const upad0 = xaAlign16Pad(upos0);
  const fpr = xaParMergeChunksRange(
    resVec,
    0n,
    kUser,
    cmod0d,
    4194304n,
    al_wrap((upos0 + upad0)),
    nth(1n, sst2),
    xaPushNops(upad0, nth(2n, sst2)),
    xaCmodXcmcold(cmod0d),
    xaCmodXcmsyms(cmod0d),
    xaCmodXcmsymord(cmod0d),
    xaCmodXcmstrs(cmod0d),
    xaCmodXcmstrord(cmod0d),
    xaCmodXcmbigs(cmod0d),
    xaCmodXcmbigord(cmod0d),
    xaCmodXcmquos(cmod0d),
    xaCmodXcmdata(cmod0d),
    true
  );
  const topCres = (al_truthy(hasTop) ? al_at(resVec, kUser) : null);
  const cmod1a = xaCmodUpd(head(fpr), _code, null);
  const cmod1b = ((topCres === null) ? cmod1a : xaAirMergeChunkCmod(topCres, cmod1a));
  const cmod1 = xaCmodUpd(cmod1b, _id, (idBase + ((rtOff + 5n) * 10000000n)));
  const sst3 = tail(fpr);
  const iq = xaAirM4bCompileInitProgramQs(cmod1, topFn, sst3);
  const ipr = head(iq);
  const modf = head(ipr);
  const sstf0 = tail(ipr);
  const sstf = ((topCres === null) ? sstf0 : xaAirAppendChunkCode(topCres, 4194304n, sstf0));
  const rtdata = xaAirM4bRtDataOpts(bcloRefs, jitSyms);
  const udata = xaAirM4bUserDataQs(modf, tail(iq));
  return xaDwarfFinishElf(modf, sstf, rtdata, udata, (al_truthy(jitNoteP) ? ("M4B_X64_" + "JIT_V01") : null));
}

/**
 * Compile already-lowered AIR-H functions in a parallel fused pipeline (LPT chunks + single-wave RT overlap when JIT),
 * running a pending deferred type check `chk` inside the codegen wave.
 */
export function xaAirM4bFinishHmodPar(cmod0: unknown, topFn: unknown, prof: unknown, hfuncs: unknown, modData: unknown, chk: unknown): unknown {
  const fnLblMap0 = xaAirBuildFnLblMap(cmod0, topFn);
  const wcr = xaAirWproofCertifyFnsOpt(hfuncs, xaAirH2lBuildDataKinds(modData, new Map()));
  const dataKinds = tail(wcr);
  const kdCtx = xaAirOptKdCollectSeeds(head(wcr), modData);
  const ptw = (
    (prof === null)
      ? xaAirPwfPtwParPrep(head(wcr), dataKinds, modData, fnLblMap0)
      : [head(wcr), null, null]
  );
  const regFns = ((nth(2n, ptw) === null) ? hfuncs : xaAppendFast(hfuncs, nth(2n, ptw)));
  const fnLblMap1 = xaAirRegLiftedLamsLoop(regFns, fnLblMap0, 0n);
  const cmod0b = xaAirEmitLamClos(regFns, fnLblMap1, topFn, cmod0);
  const fnLblMap = xaBeX64FpxLabelMap(fnLblMap1);
  const dataMap = xaAirBuildDataMapLoop(modData, new Map());
  const cmodp = xaAirPreinternDataLoop(modData, cmod0b);
  const fSp = xaAirSplitTopFn(nth(0n, ptw), topFn, xaCmodXcmfuns(cmodp), null, null);
  const lSp = (
    (nth(1n, ptw) === null)
      ? cons(null, null)
      : xaAirSplitTopFn(nth(1n, ptw), topFn, xaCmodXcmfuns(cmodp), null, null)
  );
  const uHfns = ((head(lSp) === null) ? head(fSp) : xaAppendFast(head(fSp), xaAirPwfPtwTag(head(lSp), null)));
  const topHfns = ((tail(lSp) === null) ? tail(fSp) : xaAppendFast(tail(fSp), xaAirPwfPtwTag(tail(lSp), null)));
  const hjit = xaAirM4bHfuncsJitP(hfuncs);
  const bcloTbl = (al_truthy(hjit) ? null : xaAirRtBcloTable());
  const cmodBclos0 = (al_truthy(hjit) ? null : xaAirM4bCmodBclosTbl(cmodp, bcloTbl));
  const preJitP = (al_truthy(hjit) ? hjit : xaAirM4bAnyFullRuntimeRefP(cmodBclos0));
  const cmodw = xaAirM4bWorkerCmod(cmodp, prof);
  const id0 = xaCmodXcmid(cmodp);
  const nU = xaListLen(uHfns);
  const nchunks = xaAirChooseNchunks(nU, preJitP);
  const uWeighted = (
    al_truthy(xaSbHasP(xaAirWproofTblKey(), dataKinds))
      ? xaAirWeightHfnsLoop(uHfns, null)
      : xaAirWeightHfnsOrigLoop(uHfns, xaAirHfnWeightMap(hfuncs, new Map()), null)
  );
  const uChunks = xaAirLptPartition(uWeighted, nchunks);
  const kUser = xaListLen(uChunks);
  const target = xaAirRaTargetX64();
  const wopts = [preJitP, prof, bcloTbl, target, kdCtx];
  if (al_truthy(preJitP)) {
    const uTasks = xaAirM4bMkHfnTasks(uChunks, 0n, id0, cmodw, dataKinds, fnLblMap, dataMap, topFn, wopts, sym("hfn"), null);
    const topTask = (
      (topHfns === null)
        ? null
        : cons(
          sym("hfn"),
          [(id0 + ((kUser + 1n) * 10000000n)), topHfns, cmodw, dataKinds, fnLblMap, dataMap, topFn, wopts]
        )
    );
    return xaAirM4bFinishUnifiedJit(cmodp, topFn, uTasks, topTask, kUser, id0, chk);
  } else {
    const uTasks = xaAirM4bMkHfnTasks(uChunks, 0n, id0, cmodw, dataKinds, fnLblMap, dataMap, topFn, wopts, null, null);
    const hasTop = al_bool((!(topHfns === null)));
    const allTasks = xaAirListToVec(
      (
        al_truthy(hasTop)
          ? xaAppendFast(
            uTasks,
            [[(id0 + ((kUser + 1n) * 10000000n)), topHfns, cmodw, dataKinds, fnLblMap, dataMap, topFn, wopts]]
          )
          : uTasks
      )
    );
    const wave = xaAirM4bPmapFused(allTasks, sym("hfn"), chk, null);
    const rawVec = head(wave);
    const topRaw = (al_truthy(hasTop) ? al_at(rawVec, kUser) : null);
    const unp0 = xaAirM4bUnpackFusedLoop(rawVec, 0n, kUser, null, preJitP, new Map(), null, new Map(), null, 0n);
    const unp = (
      (topRaw === null)
        ? unp0
        : (() => {
          const tUnp = xaAirM4bUnpackFusedLoop([topRaw], 0n, 1n, null, nth(1n, unp0), new Map(), null, new Map(), null, nth(4n, unp0));
          const tj = nth(1n, tUnp);
          const tb = (al_truthy(tj) ? null : xaAirM4bMergeBclos(nth(2n, tUnp), nth(2n, unp0)));
          const tr = (al_truthy(tj) ? null : xaAppendFast(nth(3n, tUnp), nth(3n, unp0)));
          return [nth(0n, unp0), tj, tb, tr, nth(4n, tUnp)];
        })()
    );
    const userResVec = nth(0n, unp);
    const topCres = ((topRaw === null) ? null : nth(0n, topRaw));
    const jitChunks = nth(1n, unp);
    const chunkBclos = nth(2n, unp);
    const uRefs = nth(3n, unp);
    const qsRoots = xaAirM4bQsRoots(nth(4n, unp));
    const mdBclos = (
      (al_truthy(jitChunks) || (modData === null))
        ? null
        : reverse(tail(xaAirRtScanSexpBclos(modData, bcloTbl, new Map(), null)))
    );
    const cmodBclos = (al_truthy(jitChunks) ? null : cmodBclos0);
    const bcloRefs0 = (
      al_truthy(jitChunks)
        ? null
        : xaAirM4bMergeBclos(chunkBclos, xaAirM4bMergeBclos(mdBclos, cmodBclos))
    );
    const usesJitP = (al_truthy(jitChunks) ? jitChunks : xaAirM4bAnyFullRuntimeRefP(bcloRefs0));
    const jitNoteP = xaAirM4bJitNoteP(usesJitP, cmodp);
    const cmodRt0 = xaCmodUpd(cmodp, _id, (id0 + ((kUser + 3n) * 10000000n)));
    const s2 = xaAirM4bStage2RtPrepTbl(uRefs, cmodRt0, usesJitP, bcloRefs0, qsRoots, jitNoteP, null, true, bcloTbl);
    const cmod0d = nth(0n, s2);
    const sst2 = nth(1n, s2);
    const bcloRefs = nth(2n, s2);
    const jitSyms = nth(3n, s2);
    const pos0 = head(sst2);
    const pad0 = xaAlign16Pad(pos0);
    const pos0a = al_wrap((pos0 + pad0));
    const acc0a = xaPushNops(pad0, nth(2n, sst2));
    const fpr = xaParMergeChunksOpts(
      userResVec,
      0n,
      cmod0d,
      4194304n,
      pos0a,
      nth(1n, sst2),
      acc0a,
      xaCmodXcmcold(cmod0d),
      xaCmodXcmsyms(cmod0d),
      xaCmodXcmsymord(cmod0d),
      xaCmodXcmstrs(cmod0d),
      xaCmodXcmstrord(cmod0d),
      xaCmodXcmbigs(cmod0d),
      xaCmodXcmbigord(cmod0d),
      xaCmodXcmquos(cmod0d),
      xaCmodXcmdata(cmod0d),
      true
    );
    const cmod1a = xaCmodUpd(head(fpr), _code, null);
    const cmod1 = ((topCres === null) ? cmod1a : xaAirMergeChunkCmod(topCres, cmod1a));
    const sst3 = tail(fpr);
    const iq = xaAirM4bCompileInitProgramQs(cmod1, topFn, sst3);
    const ipr = head(iq);
    const modf = head(ipr);
    const sstf0 = tail(ipr);
    const sstf = ((topCres === null) ? sstf0 : xaAirAppendChunkCode(topCres, 4194304n, sstf0));
    const bcloRefsF = (
      al_truthy(usesJitP)
        ? bcloRefs
        : xaAirM4bMergeBclos(bcloRefs, xaAirM4bCmodBclosTbl(modf, bcloTbl))
    );
    const udata = xaAirM4bUserDataQs(modf, tail(iq));
    const rtdata = xaAirM4bRtDataForLiveTbl(bcloRefsF, jitSyms, usesJitP, sstf, udata, bcloTbl);
    return xaDwarfFinishElf(modf, sstf, rtdata, udata, (al_truthy(jitNoteP) ? ("M4B_X64_" + "JIT_V01") : null));
  }
}

/** The candidates of `cands` the private screen picked (plan count >= 1). */
// local
function xaAirM4bInlinePrivateCands(names: unknown, cands: unknown, plan: unknown, acc: unknown): unknown {
  if ((names === null)) {
    return acc;
  } else if (((plan.get(head(names)) ?? null) > 0n)) {
    return xaAirM4bInlinePrivateCands(tail(names), cands, plan, mapPut(acc, head(names), (cands.get(head(names)) ?? null)));
  } else {
    return xaAirM4bInlinePrivateCands(tail(names), cands, plan, acc);
  }
}

/** The private names (plan entry >= 0) among `names`: only those may be dropped once nothing references them. */
// local
function xaAirM4bInlineShakeable(names: unknown, plan: unknown, acc: unknown): unknown {
  if ((names === null)) {
    return acc;
  } else if (((plan.get(head(names)) ?? null) >= 0n)) {
    return xaAirM4bInlineShakeable(tail(names), plan, mapPut(acc, head(names), true));
  } else {
    return xaAirM4bInlineShakeable(tail(names), plan, acc);
  }
}

/** True when a block of `bs` from `i` on is a loop header. */
// local
function xaAirM4bBlksLoopP(bs: unknown, i: unknown, n: unknown): unknown {
  if ((i >= n)) {
    return null;
  } else if (al_truthy(xaAirVHasAttrP(xaAirBlkAttrs(al_vec_ref(bs, i)), "loop-header"))) {
    return true;
  } else {
    return xaAirM4bBlksLoopP(bs, al_wrap((i + 1n)), n);
  }
}

/**
 * AIR-H instruction count of `fn`, the thin budget's size measure (blocks cost nothing there: the straight-line blocks
 * an inlined site leaves behind are merged or fall through after legalization).
 */
// local
function xaAirM4bFnInsts(fn: unknown): unknown {
  const bs = xaAirFnBlocks(fn);
  return xaAirOptHInlineCountInstsBlks(bs, 0n, al_len(bs), 0n);
}

/** Summed AIR-H instruction count of `fns`. */
// local
function xaAirM4bFnsInsts(fns: unknown, acc: unknown): unknown {
  if ((fns === null)) {
    return acc;
  } else {
    return xaAirM4bFnsInsts(tail(fns), al_wrap((acc + xaAirM4bFnInsts(head(fns)))));
  }
}

/**
 * One thin pass over `fns`: rewrite each function whose loop-carrying status equals `loops` with the thin callees `tc`,
 * keeping a rewrite only while the summed instruction growth fits `room`. Returns `(fns room changed)`.
 */
// local
function xaAirM4bThinPass(fns: unknown, tc: unknown, thin: unknown, loops: unknown, room: unknown, changed: unknown, acc: unknown): unknown {
  if ((fns === null)) {
    return [reverse(acc), room, changed];
  } else {
    const fn = head(fns);
    const bs = xaAirFnBlocks(fn);
    const take = (al_bool((room > 0n)) && al_eq(loops, xaAirM4bBlksLoopP(bs, 0n, al_len(bs))));
    const nf = (al_truthy(take) ? head(xaAirM4bInlineAirFns([fn], tc, thin, null)) : fn);
    const d = (al_eq(nf, fn) ? 0n : al_wrap((xaAirM4bFnInsts(nf) - xaAirM4bFnInsts(fn))));
    const ok = (al_bool((!(al_eq(nf, fn)))) && al_bool((d <= room)));
    return xaAirM4bThinPass(tail(fns), tc, thin, loops, (al_truthy(ok) ? al_wrap((room - d)) : room), (al_truthy(changed) ? changed : ok), cons((al_truthy(ok) ? nf : fn), acc));
  }
}

/**
 * Thin phase: inline the thin callees `tc` (thin set `thin`) outside cold blocks, loop-carrying functions first, while the
 * summed AIR-H instruction growth stays within 6% of the module's instructions plus the runtime estimate (thin sites
 * mostly fold away: each replaces a call, and with it the boxes of its `f64` arguments and result). Returns the
 * rewritten functions, or nil when nothing changed.
 */
// local
function xaAirM4bInlineThinPhase(fns: unknown, tc: unknown, thin: unknown, rtEst: unknown): unknown {
  if ((al_len(tc) === 0n)) {
    return null;
  } else {
    const room = al_wrap(al_div(al_wrap((6n * al_wrap((xaAirM4bFnsInsts(fns, 0n) + rtEst)))), 100n));
    const p1 = xaAirM4bThinPass(fns, tc, thin, true, room, null, null);
    const p2 = xaAirM4bThinPass(nth(0n, p1), tc, thin, null, nth(1n, p1), nth(2n, p1), null);
    if (al_truthy(nth(2n, p2))) {
      return nth(0n, p2);
    } else {
      return null;
    }
  }
}

/**
 * Rewrite `fns` with the private candidates `pc` (at most 3 sites per caller), drop the names of `shk` left
 * unreferenced and run the generic AIR-H inliner. Returns `(cmod . fns)`.
 */
// local
function xaAirM4bInlineApply(cmod: unknown, fns: unknown, pc: unknown, shk: unknown, kinds: unknown): unknown {
  const rw = ((al_len(pc) === 0n) ? fns : xaAirM4bInlineAirFns(fns, pc, new Map(), null));
  const shaken = xaAirM4bInlineShakeFns(rw, shk, xaAirM4bInlineLiveFns(rw, shk, new Map()), new Map(), null);
  return cons(
    xaCmodUpd(cmod, _funord, xaAirM4bInlineKeepOrd(xaCmodXcmfunord(cmod), tail(shaken), null)),
    xaAirOptHInlineM4bFns(head(shaken), kinds)
  );
}

/**
 * Inline the candidates of `ct` `(cands . thin)` into `fns`: the budgeted thin phase first, then the private picks at
 * their remaining sites under the original 1% guard measured from the thin result, so thin inlining never costs the
 * private picks their place; private names left unreferenced are dropped. Returns `(cmod . fns)`.
 */
// local
function xaAirM4bInlinePhases(cmod: unknown, fns: unknown, ct: unknown, plan: unknown, kinds: unknown): unknown {
  const cands = head(ct);
  const thin = tail(ct);
  const rtEst = (al_truthy(xaAirM4bHfuncsJitP(fns)) ? 18000n : 6000n);
  const fnsT = xaAirM4bInlineThinPhase(fns, xaAirM4bInlineSubMap(mapKeys(cands), cands, thin, new Map()), thin, rtEst);
  const thinOk = al_bool((!(fnsT === null)));
  const fns1 = (al_truthy(thinOk) ? fnsT : fns);
  const pc = xaAirM4bInlinePrivateCands(mapKeys(cands), cands, plan, new Map());
  const tshk = (al_truthy(thinOk) ? xaAirM4bInlineShakeable(mapKeys(thin), plan, new Map()) : new Map());
  const shk = xaAirM4bInlineShakeable(mapKeys(pc), plan, tshk);
  const base = xaAirM4bCountFnsInsts(fns1, 0n);
  const r = ((al_len(pc) === 0n) ? null : xaAirM4bInlineApply(cmod, fns1, pc, shk, kinds));
  const delta = ((r === null) ? 0n : al_wrap((xaAirM4bCountFnsInsts(tail(r), 0n) - base)));
  if (((!(r === null)) && ((delta <= 0n) || ((delta * 100n) <= al_wrap((base + rtEst)))))) {
    return r;
  } else if (al_truthy(thinOk)) {
    return xaAirM4bInlineApply(cmod, fnsT, new Map(), tshk, kinds);
  } else {
    return cons(cmod, xaAirOptHInlineM4bFns(fns, kinds));
  }
}

/**
 * Single-pass `-O2` inlining driver: lowers once, applies AIR-H private inlining + 1% AIR-H size guard, and compiles once
 * (a pending deferred type check `chk` rides the parallel codegen wave, else runs before sequential codegen).
 */
export function xaAirM4bO2InlineSinglePass(cmod: unknown, plan0: unknown, chk: unknown): unknown {
  const topFn = xaAirPickTopFn(xaCmodXcmfuns(cmod), 0n);
  const pk = xaAirM4bO2InlinePick(cmod, plan0, topFn);
  const finalCmod = nth(0n, pk);
  const finalFns = nth(1n, pk);
  const data = nth(2n, pk);
  if ((xaListLen(finalFns) >= 64n)) {
    return xaAirM4bFinishHmodPar(finalCmod, topFn, null, finalFns, data, chk);
  } else {
    const _c = xaAirRunDeferredChk(chk);
    return xaAirM4bFinishHmod(finalCmod, topFn, null, null, true, xaAirMkMod("module", data, finalFns, ["target-independent"]));
  }
}

/**
 * Lower once and apply the `-O2` inline plan, returning `(cmod fns data)`; shared by the stock and checked builds so
 * both inline identically. The plan gains the raw worker of each dual-entry candidate (xa-air-m4b-inline-plan-duals).
 */
export function xaAirM4bO2InlinePick(cmod: unknown, plan0: unknown, topFn: unknown): unknown {
  const sr = xaAirLScanCmod(cmod, topFn, null);
  const sigs = (al_truthy(xaAirErrP(sr)) ? (() => { throw new Error(tail(sr)); })() : nth(0n, tail(sr)));
  const plan = xaAirM4bInlinePlanDuals(mapKeys(plan0), sigs, plan0);
  const defs = nth(1n, tail(sr));
  const pureClo = xaAirLCmodPureCloP(cmod, true);
  const hd = xaAirM4bLowerDefsPar(defs, sigs, topFn, pureClo);
  const fns = xaAirLTagModLocals(head(hd), cmod, topFn, null);
  const data = tail(hd);
  const kinds = xaAirOptHInlineBuildDataKinds(data, new Map());
  const ct = xaAirM4bInlineFinalCands(xaAirM4bInlineAirCandidates(fns, plan, sigs, kinds, xaAirLBuildFnMap(fns, new Map()), new Map()), plan);
  const picked = (
    (al_len(head(ct)) === 0n)
      ? cons(cmod, xaAirOptHInlineM4bFns(fns, kinds))
      : xaAirM4bInlinePhases(cmod, fns, ct, plan, kinds)
  );
  return [head(picked), tail(picked), data];
}

/**
 * Back end of `xa-compile-air-m4b-elf-full-prof` on an already prepared module `cmod0` (the warm compile daemon prepares
 * it with a per-request `--no-typecheck`), returning the packed ELF64; `prof` enables per-function profiler fids.
 * Uses single-pass AIR-H inlining + parallel fused codegen at `-O2` when private inline candidates exist.
 */
/** @caps (!jit !try) */
export function xaCompileAirM4bCmodElf(cmod: unknown, prof: unknown): unknown {
  return xaCompileAirM4bCmodElfChk(cmod, prof, null);
}

/**
 * `xa-compile-air-m4b-cmod-elf` with a pending deferred frontend type check `chk` (or `nil`), which runs as a task of
 * the parallel codegen wave, or before codegen on the sequential paths. A `--caps` build inlines like any other: the
 * frontend has already checked the whole program against its grant, and every inlinee is capability-free
 * (xa-air-m4b-inline-capfree-p); only the sandbox (whose step budget counts calls) keeps its calls.
 */
/** @caps (!jit !try) */
export function xaCompileAirM4bCmodElfChk(cmod: unknown, prof: unknown, chk: unknown): unknown {
  const enabled = (
    al_truthy(xaCmodO2P(cmod))
      ? (
        al_bool((!al_truthy(xaCmodSandboxP(cmod)))) &&
        al_bool((!(al_truthy(xaAirM4bNoInlineP(cmod, prof)))))
      )
      : null
  );
  const plan = (al_truthy(enabled) ? xaAirM4bInlinePlan(cmod) : new Map());
  if ((al_len(plan) > 0n)) {
    return xaAirM4bO2InlineSinglePass(cmod, plan, chk);
  } else {
    return xaCompileAirM4bCmodElfPlan(cmod, prof, chk);
  }
}

/**
 * Emit the M4b pipeline using LPT-balanced parallel fused chunks and single-wave RT overlap when JIT is detected; a
 * pending deferred type check `chk` rides the codegen wave, else runs before sequential codegen. Only the sandbox
 * selects the sequential uninlined path; a `--caps` grant changes no code generation.
 */
/** @caps (!jit !try) */
export function xaCompileAirM4bCmodElfPlan(cmod0: unknown, prof: unknown, chk: unknown): unknown {
  const topFn = xaAirPickTopFn(xaCmodXcmfuns(cmod0), 0n);
  const nF0 = al_wrap((xaListLen(xaCmodXcmfunord(cmod0)) + xaListLen(xaCmodXcmtops(cmod0))));
  const sb = xaCmodSandboxP(cmod0);
  const noInl = xaAirM4bNoInlineP(cmod0, prof);
  const inlineP = (al_truthy(xaCmodO2P(cmod0)) ? (al_bool((noInl === null)) && al_bool((sb === null))) : null);
  const wpP = (
    (sb === null)
      ? (
        (nF0 >= 64n)
          ? al_or(
            xaAirWproofModuleProposalsP(cmod0),
            () => (
              al_truthy(xaCmodO2P(cmod0))
                ? ((prof === null) ? ((nF0 <= 2048n) ? xaAirPwfUtblPvecP(xaCmodUtbl(cmod0)) : null) : null)
                : null
            )
          )
          : null
      )
      : null
  );
  const parFusedP = (al_bool((sb === null)) && (al_bool((nF0 >= 64n)) && al_bool((wpP === null))));
  if (al_truthy(parFusedP)) {
    const sr = xaAirLScanCmod(cmod0, topFn, null);
    const fnLblMap0 = xaBeX64FpxLabelMap(xaAirAddScanDefLbls(sr, xaAirBuildFnLblMap(cmod0, topFn)));
    if (al_truthy(xaAirErrP(sr))) {
      throw new Error(tail(sr));
    } else {
      const fnSigs = nth(0n, tail(sr));
      const dSp = xaAirSplitTopDefs(nth(1n, tail(sr)), topFn, null, null);
      const defs = head(dSp);
      const topDefs = tail(dSp);
      const preJitP = xaAirM4bPreJitP(cmod0);
      const cmodp = xaParPreinternLoop(xaCmodXcmtops(cmod0), xaParPreinternDefuns(xaCmodXcmfunord(cmod0), cmod0));
      const cmodw = xaAirM4bWorkerCmod(cmodp, prof);
      const id0 = xaCmodXcmid(cmodp);
      const bcloTbl = (al_truthy(preJitP) ? null : xaAirRtBcloTable());
      const target = xaAirRaTargetX64();
      const wopts = [preJitP, prof, inlineP, xaAirLCmodPureCloP(cmod0, true), bcloTbl, target];
      const nchunks = xaAirChooseNchunks(xaListLen(defs), preJitP);
      const uChunks = xaAirLptPartition(xaAirWeightDefsLoop(defs, null), nchunks);
      const kUser = xaListLen(uChunks);
      if (al_truthy(preJitP)) {
        const uTasks = xaAirM4bMkDefTasks(uChunks, 0n, id0, cmodw, fnSigs, fnLblMap0, topFn, wopts, sym("def"), null);
        const topTask = (
          (topDefs === null)
            ? null
            : cons(
              sym("def"),
              [
                kUser,
                (id0 + ((kUser + 1n) * 10000000n)),
                ((kUser + 1n) * 1000000n),
                topDefs,
                cmodw,
                fnSigs,
                fnLblMap0,
                topFn,
                wopts
              ]
            )
        );
        return xaAirM4bFinishUnifiedJit(cmodp, topFn, uTasks, topTask, kUser, id0, chk);
      } else {
        const uTasks = xaAirM4bMkDefTasks(uChunks, 0n, id0, cmodw, fnSigs, fnLblMap0, topFn, wopts, null, null);
        const hasTop = al_bool((!(topDefs === null)));
        const allTasks = xaAirListToVec(
          (
            al_truthy(hasTop)
              ? xaAppendFast(
                uTasks,
                [
                  [
                    kUser,
                    (id0 + ((kUser + 1n) * 10000000n)),
                    ((kUser + 1n) * 1000000n),
                    topDefs,
                    cmodw,
                    fnSigs,
                    fnLblMap0,
                    topFn,
                    wopts
                  ]
                ]
              )
              : uTasks
          )
        );
        const wave = xaAirM4bPmapFused(allTasks, sym("def"), chk, null);
        const rawVec = head(wave);
        const topRaw = (al_truthy(hasTop) ? al_at(rawVec, kUser) : null);
        const unp0 = xaAirM4bUnpackFusedLoop(rawVec, 0n, kUser, null, preJitP, new Map(), null, new Map(), null, 0n);
        const unp = (
          (topRaw === null)
            ? unp0
            : (() => {
              const tUnp = xaAirM4bUnpackFusedLoop([topRaw], 0n, 1n, null, nth(1n, unp0), new Map(), null, new Map(), null, nth(4n, unp0));
              const tj = nth(1n, tUnp);
              const tb = (al_truthy(tj) ? null : xaAirM4bMergeBclos(nth(2n, tUnp), nth(2n, unp0)));
              const tr = (al_truthy(tj) ? null : xaAppendFast(nth(3n, tUnp), nth(3n, unp0)));
              return [nth(0n, unp0), tj, tb, tr, nth(4n, tUnp)];
            })()
        );
        const userResVec = nth(0n, unp);
        const topCres = ((topRaw === null) ? null : nth(0n, topRaw));
        const jitChunks = nth(1n, unp);
        const chunkBclos = nth(2n, unp);
        const uRefs = nth(3n, unp);
        const qsRoots = xaAirM4bQsRoots(nth(4n, unp));
        const cmodBclos = (al_truthy(jitChunks) ? null : xaAirM4bCmodBclosTbl(cmodp, bcloTbl));
        const bcloRefs0 = (al_truthy(jitChunks) ? null : xaAirM4bMergeBclos(chunkBclos, cmodBclos));
        const usesJitP = (al_truthy(jitChunks) ? jitChunks : xaAirM4bAnyFullRuntimeRefP(bcloRefs0));
        const jitNoteP = xaAirM4bJitNoteP(usesJitP, cmodp);
        const cmodRt0 = xaCmodUpd(cmodp, _id, (id0 + ((kUser + 3n) * 10000000n)));
        const s2 = xaAirM4bStage2RtPrepTbl(uRefs, cmodRt0, usesJitP, bcloRefs0, qsRoots, jitNoteP, null, true, bcloTbl);
        const cmod0d = nth(0n, s2);
        const sst2 = nth(1n, s2);
        const bcloRefs = nth(2n, s2);
        const jitSyms = nth(3n, s2);
        const pos0 = head(sst2);
        const pad0 = xaAlign16Pad(pos0);
        const pos0a = al_wrap((pos0 + pad0));
        const acc0a = xaPushNops(pad0, nth(2n, sst2));
        const fpr = xaParMergeChunksOpts(
          userResVec,
          0n,
          cmod0d,
          4194304n,
          pos0a,
          nth(1n, sst2),
          acc0a,
          xaCmodXcmcold(cmod0d),
          xaCmodXcmsyms(cmod0d),
          xaCmodXcmsymord(cmod0d),
          xaCmodXcmstrs(cmod0d),
          xaCmodXcmstrord(cmod0d),
          xaCmodXcmbigs(cmod0d),
          xaCmodXcmbigord(cmod0d),
          xaCmodXcmquos(cmod0d),
          xaCmodXcmdata(cmod0d),
          true
        );
        const cmod1a = xaCmodUpd(head(fpr), _code, null);
        const cmod1 = ((topCres === null) ? cmod1a : xaAirMergeChunkCmod(topCres, cmod1a));
        const sst3 = tail(fpr);
        const iq = xaAirM4bCompileInitProgramQs(cmod1, topFn, sst3);
        const ipr = head(iq);
        const modf = head(ipr);
        const sstf0 = tail(ipr);
        const sstf = ((topCres === null) ? sstf0 : xaAirAppendChunkCode(topCres, 4194304n, sstf0));
        const bcloRefsF = (
          al_truthy(usesJitP)
            ? bcloRefs
            : xaAirM4bMergeBclos(bcloRefs, xaAirM4bCmodBclosTbl(modf, bcloTbl))
        );
        const udata = xaAirM4bUserDataQs(modf, tail(iq));
        const rtdata = xaAirM4bRtDataForLiveTbl(bcloRefsF, jitSyms, usesJitP, sstf, udata, bcloTbl);
        return xaDwarfFinishElf(modf, sstf, rtdata, udata, (al_truthy(jitNoteP) ? ("M4B_X64_" + "JIT_V01") : null));
      }
    }
  } else if (al_truthy(wpP)) {
    return xaAirM4bWproofRoute(cmod0, topFn, prof, chk);
  } else {
    const _c = xaAirRunDeferredChk(chk);
    const lr = xaAirLLowerModCmodOpts(cmod0, topFn, ["module", true, null]);
    const hmod = (al_truthy(xaAirErrP(lr)) ? (() => { throw new Error(tail(lr)); })() : tail(lr));
    return xaAirM4bFinishHmod(cmod0, topFn, prof, inlineP, noInl, hmod);
  }
}

/** Optimize the shared AIR-H module, then generate its runtime, user code, and ELF data. */
export function xaAirM4bFinishHmod(cmod0: unknown, topFn: unknown, prof: unknown, inlineP: unknown, noInl: unknown, hmod: unknown): unknown {
  return xaAirM4bFinishHmodIr(cmod0, topFn, prof, inlineP, noInl, hmod, null);
}

/** Verify the fully optimized module before emission and request post-RA checks for every user function. */
export function xaAirM4bFinishHmodIr(cmod0: unknown, topFn: unknown, prof: unknown, inlineP: unknown, noInl: unknown, hmod: unknown, verifyIr: unknown): unknown {
  const fnLblMap0 = xaAirBuildFnLblMap(cmod0, topFn);
  const hfuncs0 = xaAirModFuncs(hmod);
  const modData = xaAirModData(hmod);
  const dataMap = xaAirBuildDataMapLoop(modData, new Map());
  const hfuncs1 = (
    al_truthy(inlineP)
      ? xaAirOptHInlineM4bFns(hfuncs0, xaAirOptHInlineBuildDataKinds(modData, new Map()))
      : hfuncs0
  );
  const hmod1 = (
    al_truthy(inlineP)
      ? xaAirMkMod(xaAirModName(hmod), modData, hfuncs1, xaAirModAttrs(hmod))
      : hmod
  );
  const lmod0 = xaAirOptCompileHmodOpts(null, hmod1, (al_truthy(inlineP) ? inlineP : noInl));
  const lfuncs0 = xaAirModFuncs(lmod0);
  const fnLblMap = xaAirRegLiftedLamsLoop(lfuncs0, fnLblMap0, 0n);
  const cmod0b = xaAirPreinternDataLoop(modData, xaAirEmitLamClos(lfuncs0, fnLblMap, topFn, cmod0));
  const lmod = (
    (prof === null)
      ? lmod0
      : xaAirMkMod(
        xaAirModName(lmod0),
        xaAirModData(lmod0),
        xaAirAttachProfFidsLoop(lfuncs0, xaCmodXcmfuns(cmod0b), topFn, null),
        xaAirModAttrs(lmod0)
      )
  );
  const _verify = (al_truthy(verifyIr) ? xaAirM4bVerifyUser(lmod) : true);
  const bcloTbl = xaAirRtBcloTable();
  const bcloRefs0 = xaAirRtCollectBcloRefs(lmod, cmod0b);
  const usesJitP = xaAirM4bModUsesJitP(lmod, bcloRefs0);
  const jitNoteP = xaAirM4bJitNoteP(usesJitP, cmod0b);
  const s2 = xaAirM4bStage2RtOptsTbl(lmod, cmod0b, usesJitP, bcloRefs0, jitNoteP, bcloTbl);
  const cmod0d = nth(0n, s2);
  const sst2 = nth(1n, s2);
  const bcloRefs = nth(2n, s2);
  const jitSyms = nth(3n, s2);
  const ipr = (
    al_truthy(verifyIr)
      ? xaAirM4bStage3Verified(xaAirModFuncs(lmod), fnLblMap, dataMap, cmod0d, topFn, sst2)
      : xaAirM4bStage3Compile(xaAirModFuncs(lmod), fnLblMap, dataMap, cmod0d, topFn, sst2)
  );
  const modf = head(ipr);
  const sstf = tail(ipr);
  const bcloRefsF = (
    al_truthy(usesJitP)
      ? bcloRefs
      : xaAirM4bMergeBclos(bcloRefs, xaAirM4bCmodBclosTbl(modf, bcloTbl))
  );
  const udata = xaBuildUserDataPooled(modf);
  const rtdata = xaAirM4bRtDataForLiveTbl(bcloRefsF, jitSyms, usesJitP, sstf, udata, bcloTbl);
  return xaDwarfFinishElf(modf, sstf, rtdata, udata, (al_truthy(jitNoteP) ? ("M4B_X64_" + "JIT_V01") : null));
}

/**
 * Emit checked functions and top-level initialization in the same order as the stock ELF path.
 * Compile user AIR-L functions with the verified single-threaded IR pipeline, returning `(list modf sstf user-irs pre-init)`.
 */
// local
function xaAirM4bStage3VerifiedIrs(funcs: unknown, fnLblMap: unknown, dataMap: unknown, cmod: unknown, topFn: unknown, sst: unknown): unknown {
  const split = xaAirSplitTopFn(funcs, topFn, xaCmodXcmfuns(cmod), null, null);
  const tgt = xaAirRaTargetX64();
  const user = xaObjX64CompileFnsTdIr(head(split), fnLblMap, dataMap, cmod, tgt, null, true, null);
  const top = xaObjX64CompileFnsTdIr(tail(split), fnLblMap, dataMap, head(user), tgt, null, true, null);
  const init = xaAirM4bCompileInitProgram(head(top), topFn, xaAirStreamIrs(tail(user), sst));
  return [head(init), xaAirStreamIrs(tail(top), tail(init)), xaAppendFast(tail(user), tail(top)), head(top)];
}

// local
function xaAirM4bStage3Verified(funcs: unknown, fnLblMap: unknown, dataMap: unknown, cmod: unknown, topFn: unknown, sst: unknown): unknown {
  const r = xaAirM4bStage3VerifiedIrs(funcs, fnLblMap, dataMap, cmod, topFn, sst);
  return cons(nth(0n, r), nth(1n, r));
}

/** A distinct native ELF entry prevents older compilers from silently accepting a verified build request. */
/** @caps (!jit !io !fs-ro !try) */
export function xaCompileAirElfVerified(forms: unknown, capsStr: unknown, shk: unknown, prof: unknown, pure: unknown, o2: unknown, contracts: unknown, traceFn: unknown, a64: unknown, dbg: unknown): unknown {
  if ((xaCliVerifyIrP() === null)) {
    throw new Error("Missing --verify-ir for the verified ELF entry");
  } else if ((al_truthy(a64) && al_truthy(dbg))) {
    return xaCompileAirA64ElfDbg(forms, capsStr, shk, prof, pure, o2, contracts, traceFn, dbg);
  } else if (al_truthy(a64)) {
    return xaBeA64BuildElfFromAirOpts(forms, capsStr, shk, prof, pure, o2, contracts, traceFn);
  } else if (al_truthy(dbg)) {
    return xaCompileAirM4bElfDbg(forms, capsStr, shk, prof, pure, o2, contracts, traceFn, dbg);
  } else {
    return xaCompileAirM4bElfFullProf(forms, capsStr, shk, prof, pure, o2, contracts, traceFn);
  }
}

/** Default-option M4b build (no profiling, contracts, or tracing). */
/** @caps (!jit !io !try) */
export function xaCompileAirM4bElfFull(forms: unknown, capsStr: unknown, shk: unknown, pure: unknown, o2: unknown): unknown {
  return xaCompileAirM4bElfFullProf(forms, capsStr, shk, null, pure, o2, null, null);
}

/** Compile forms into a packed shaken M4b AIR-runtime ELF64 binary. */
/** @caps (!jit !io !try) */
export function xaCompileAirM4bElfPacked(forms: unknown): unknown {
  return xaCompileAirM4bElfFull(forms, "all", true, true, null);
}

/** Compile forms at `-O2` into a packed shaken M4b AIR-runtime ELF64 binary (the `alien -O2` build). */
/** @caps (!jit !io !try) */
export function xaCompileAirM4bElfO2(forms: unknown): unknown {
  return xaCompileAirM4bElfFull(forms, "all", true, true, true);
}

/** Compile forms into a packed shaken M4b AIR-runtime ELF64 binary with runtime `requires`/`ensures` checks enabled. */
/** @caps (!jit !io !try) */
export function xaCompileAirM4bElfContracts(forms: unknown): unknown {
  return xaCompileAirM4bElfFullProf(forms, "all", true, null, true, null, true, null);
}

/** `-O2` twin of `xa-compile-air-m4b-elf-contracts` (runtime contract checks on the `-O2` build). */
/** @caps (!jit !io !try) */
export function xaCompileAirM4bElfContractsO2(forms: unknown): unknown {
  return xaCompileAirM4bElfFullProf(forms, "all", true, null, true, true, true, null);
}

/**
 * Compile the trusted `tools/xa_eval_ext.aln` evaluator into a packed M4b ELF64 binary with the host actor stash ops
 * (`__xa_recv_stash_take` / `__xa_recv_stash_put`) admitted; every other source keeps rejecting them.
 */
/** @caps (!jit !io !try) */
export function xaCompileAirM4bElfEval(forms: unknown): unknown {
  const tcMode = (al_truthy(xaCliNoTypecheckP()) ? true : (al_truthy(xaCliStrictTypesP()) ? sym("strict") : null));
  return xaCompileAirM4bCmodElf(xaAirPrepCmodCore(forms, "all", true, null, true, null, null, null, true, tcMode, null, true, null), null);
}

/** Compile forms into a hex-encoded M4b AIR-runtime ELF64 binary (string <= 32 MiB, or chunk list > 32 MiB). */
/** @caps (!jit !io !try) */
export function xaCompileAirM4bElf(forms: unknown): unknown {
  const packed = xaCompileAirM4bElfPacked(forms);
  return xaChunksToHexSafe(tail(packed));
}

/**
 * Portable `--compile-daemon` prefix hook (looked up by name by `rt_cli_run_comp_daemon`): M4b builds need
 * no prebuilt runtime prefix, so the cached per-daemon prefix is nil.
 */
export function xaDaemonPrefix(): unknown {
  return null;
}

/**
 * Portable `--compile-daemon` compile hook: build one packed, shaken M4b x86-64 ELF64 per request (the
 * prefix is unused).
 */
/** @caps (!jit !io !try) */
export function xaDaemonCompile(forms: unknown, _pfx: unknown): unknown {
  return xaCompileAirM4bElfPacked(forms);
}

/** Resolve stub `(name . kind)` pairs against the final label table `tbl` into `(name kind start-va nil)`. */
// local
function xaM4bImgStubs(pairs: unknown, tbl: unknown, acc: unknown): unknown {
  if ((pairs === null)) {
    return acc;
  } else {
    const nm = head(head(pairs));
    const va = xaLblGetVal(nm, tbl);
    return xaM4bImgStubs(tail(pairs), tbl, (numberp(va) ? cons([nm, sym("stub"), va, null], acc) : acc));
  }
}

/** Resolve linked runtime routine names in `[4194496, code-end-va)` against `tbl` and the whole-runtime `fpre` table. */
// local
function xaM4bImgRts(rnames: unknown, fpre: unknown, tbl: unknown, codeEndVa: unknown, seen: unknown, acc: unknown): unknown {
  if ((rnames === null)) {
    return acc;
  } else {
    const nm = head(rnames);
    const va = xaLblGetVal(nm, tbl);
    if ((numberp(va) && (va >= 4194496n) && (va < codeEndVa) && (!seen.has(nm)))) {
      return xaM4bImgRts(tail(rnames), fpre, tbl, codeEndVa, mapPut(seen, nm, true), cons([nm, sym("rt"), va, al_bool((!(xaSbGetVal(nm, fpre) === null)))], acc));
    } else {
      return xaM4bImgRts(tail(rnames), fpre, tbl, codeEndVa, seen, acc);
    }
  }
}

/** Resolve user AIR-L functions against `fn-lbl-map` and `tbl` into `(lbl 'user start-va air-name)`. */
// local
function xaM4bImgUsers(lfuncs: unknown, fnLblMap: unknown, tbl: unknown, seen: unknown, acc: unknown): unknown {
  if ((lfuncs === null)) {
    return acc;
  } else {
    const nm = xaAirFnName(head(lfuncs));
    const ent = (fnLblMap.get(nm) ?? null);
    const lbl = (pairp(ent) ? head(ent) : null);
    const va = (stringp(lbl) ? xaLblGetVal(lbl, tbl) : null);
    if ((numberp(va) && (!seen.has(lbl)))) {
      return xaM4bImgUsers(tail(lfuncs), fnLblMap, tbl, mapPut(seen, lbl, true), cons([lbl, sym("user"), va, nm], acc));
    } else {
      return xaM4bImgUsers(tail(lfuncs), fnLblMap, tbl, seen, acc);
    }
  }
}

/** Collect all top-level tiled items (stubs, runtime routines, user functions, `xa_init_program`) for `(rt-air-v1 ...)`. */
// local
function xaM4bImgCollectItems(trampIr: unknown, stubIr: unknown, rtKeptMap: unknown, lfuncs: unknown, fnLblMap: unknown, fpre: unknown, tbl: unknown, codeEndVa: unknown): unknown {
  const s0 = xaM4bIrTopLabels(trampIr, sym("stub"), new Map(), null);
  const s1 = xaM4bIrTopLabels(stubIr, sym("stub"), head(s0), tail(s0));
  const s2 = (
    numberp(xaLblGetVal("xa_init_program", tbl))
      ? cons(cons("xa_init_program", sym("stub")), tail(s1))
      : tail(s1)
  );
  const seen1 = mapPut(head(s1), "xa_init_program", true);
  const a0 = xaM4bImgStubs(s2, tbl, null);
  const rnames = ((rtKeptMap === null) ? null : mapKeys(rtKeptMap));
  const a1 = xaM4bImgRts(rnames, fpre, tbl, codeEndVa, seen1, a0);
  return xaM4bImgUsers(lfuncs, fnLblMap, tbl, seen1, a1);
}

/**
 * Compile `forms` to a verified production M4b x86-64 ELF at `elf-path` and write its matching `(rt-air-v1 ...)`
 * AIR-H/AIR-L/MIR verification dump to `dump-path` for offline `alien-ir-verify --image` verification.
 */
/** @caps (!fs-rw !jit !io !try) */
export function xaDumpAirM4bImageTo(forms: unknown, elfPath: unknown, dumpPath: unknown, o2: unknown): unknown {
  const cmod0 = xaXaoCmodFpContract(xaAirPrepCmodOpts(forms, "all", true, null, true, o2, null, null, true));
  const topFn = xaAirPickTopFn(xaCmodXcmfuns(cmod0), 0n);
  const fnLblMap0 = xaAirBuildFnLblMap(cmod0, topFn);
  const lr = xaAirLLowerModCmodOpts(cmod0, topFn, ["module", true, null]);
  const hmod = (al_truthy(xaAirErrP(lr)) ? (() => { throw new Error(tail(lr)); })() : tail(lr));
  const modData = xaAirModData(hmod);
  const dataMap = xaAirBuildDataMapLoop(modData, new Map());
  const lmod = xaAirOptCompileHmod(null, hmod);
  const lfuncs = xaAirModFuncs(lmod);
  const fnLblMap = xaAirRegLiftedLamsLoop(lfuncs, fnLblMap0, 0n);
  const cmod0b = xaAirPreinternDataLoop(modData, xaAirEmitLamClos(lfuncs, fnLblMap, topFn, cmod0));
  const _verify = xaAirM4bVerifyUser(lmod);
  const bcloRefs0 = xaAirRtCollectBcloRefs(lmod, cmod0b);
  const bcloTbl = xaAirRtBcloTable();
  const index = xaCompTmplIndex(xaAirM4bTmplTexts());
  const uRefs = xaAirRtShakeScanModFns(lfuncs, null);
  const qRoots = xaAirM4bModInitRoots(lfuncs, modData);
  const raw = xaAirM4bSelectRtRawPrep(uRefs, cmod0b, null, bcloRefs0, qRoots, bcloTbl, index, null, true);
  const cliMainP = xaAirM4bMainExportP(cmod0b);
  const trampIr = xaAirM4bTrampolineIrMask(xaAirM4bTrampMaskFromKept(cliMainP, nth(4n, raw), uRefs, bcloRefs0));
  const stubIr = xaAirM4bNonjitStubsIr(nth(4n, raw));
  const sst1a = xaStreamAddIr(trampIr, 4194304n, xaStreamNew(xaElfCodeOff(), null));
  const sst1 = ((stubIr === null) ? sst1a : xaStreamAddIr(stubIr, 4194304n, sst1a));
  const rpr = xaAirParLowerCompileRt(
    nth(1n, raw),
    "x86-64",
    nth(2n, raw),
    bcloTbl,
    nth(0n, raw),
    nth(3n, raw),
    null,
    cmod0b,
    sst1,
    index
  );
  const sst2a = nth(1n, rpr);
  const sst2 = [head(sst2a), xaM4bApplyZeroStubLbls(xaAirRtZeroStubAlts(), nth(1n, sst2a)), nth(2n, sst2a)];
  const bcloRefs = (
    pairp(nth(5n, raw))
      ? xaAirM4bMergeBclos(bcloRefs0, xaAirRtBcloRefsFromLists(nth(2n, rpr), head(nth(5n, raw))))
      : xaAirM4bMergeBclos(bcloRefs0, xaAirRtBcloRefsFromFnLists(nth(2n, rpr), nth(0n, raw), null, bcloTbl))
  );
  const ipr3 = xaAirM4bStage3VerifiedIrs(lfuncs, fnLblMap, dataMap, nth(0n, rpr), topFn, sst2);
  const modf = nth(0n, ipr3);
  const sstf = nth(1n, ipr3);
  const userIrs = nth(2n, ipr3);
  const preInit = nth(3n, ipr3);
  const initQuos = reverse(xaCmodXcmquos(preInit));
  const initArgs = [
    xaCmodXcmid(preInit),
    topFn,
    al_bool((!(xaCmodXcmtops(preInit) === null))),
    reverse(xaCmodXcmsymord(preInit)),
    reverse(xaCmodXcmbigord(preInit)),
    ((initQuos === null) ? null : reverse(xaCmodXcmstrord(preInit))),
    initQuos
  ];
  const jtblM = xaM4bJtblsToMap(
    xaDumpAirMirExtractJtbls(xaCmodXcmdata(modf), null, null, new Map(), null),
    new Map()
  );
  const bcloRefsF = xaAirM4bMergeBclos(bcloRefs, xaAirRtCollectBcloRefs(null, modf));
  const udata = xaBuildUserDataPooled(modf);
  const rtdata = xaAirM4bRtDataForLive(bcloRefsF, null, null, sstf, udata);
  const bsssize = 0n;
  const parts = xaStreamFinishElfParts(sstf, rtdata, udata, bsssize, null);
  const elfBytes = xaChunksToBytes(tail(al_at(parts, 0n)));
  const _welf = xaObjWriteFile(elfPath, elfBytes);
  const tbl3 = al_at(parts, 1n);
  const fpre = xaBeX64FpxUserTable();
  const rawItems = xaM4bImgCollectItems(trampIr, stubIr, nth(4n, raw), lfuncs, fnLblMap, fpre, tbl3, al_wrap((4194304n + al_at(parts, 2n))));
  const coreRoots = xaAirRtCompactCoreRoots();
  const errRoots = xaAirM4bTmplErrRoots(coreRoots, null);
  const ctx = [
    sym("rt-air-ctx"),
    elfBytes,
    tbl3,
    al_at(parts, 2n),
    al_at(parts, 3n),
    al_at(parts, 4n),
    al_at(parts, 5n),
    bcloRefsF,
    null,
    rtdata,
    udata,
    bsssize,
    rawItems,
    coreRoots,
    errRoots,
    null,
    nth(2n, sstf),
    userIrs,
    initArgs
  ];
  const smir = xaM4bFmtUserMirIrs(userIrs, lfuncs, fnLblMap, jtblM, xaCmodXcmdata(modf), cons("(\n", null));
  const dump = xaCat5(
    xaCat5(
      "(",
      xaBeX64MirDumpRoot(),
      (al_truthy(o2) ? " \"air-m4b-o2\"" : " \"air-m4b\""),
      "\n",
      xaAirPrintMod(hmod)
    ),
    "\n",
    xaAirPrintMod(lmod),
    "\n",
    xaCat3(smir, xaBeX64MirDumpRtAir(ctx), ")\n")
  );
  writeFile(dumpPath, dump);
  return "OK";
}

