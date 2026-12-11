// [Alien pure view (ts) | 132 fns, 0 structs | 30 effectful]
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
const al_wrap = (x: any): any => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

/**
 * Construct a checked P0 optional runtime manifest record bundling trusted forms, signatures,
 * bridges, handwritten assembly stubs, static data IR, declared data labels, and relocations.
 */
export function xaAcrMkManifest(name: unknown, rtForms: unknown, expectedSigs: unknown, bridgeMap: unknown, extraAsmIr: unknown, asmRoots: unknown, extraDataIr: unknown, dataLabels: unknown, relocTargets: unknown): unknown {
  return [
    name,
    rtForms,
    expectedSigs,
    bridgeMap,
    extraAsmIr,
    asmRoots,
    extraDataIr,
    dataLabels,
    relocTargets
  ];
}

/** Return the manifest identifier string. */
export function xaAcrManName(m: unknown): unknown {
  return nth(0n, m);
}

/** Return the manifest's trusted Alien-S v2 (data ...) and (routine ...) forms. */
export function xaAcrManRtForms(m: unknown): unknown {
  return nth(1n, m);
}

/** Return the manifest's exact-signature allowlist entries: ((name param-types ret-types) ...). */
export function xaAcrManExpectedSigs(m: unknown): unknown {
  return nth(2n, m);
}

/** Return the manifest's user-to-runtime bridge entries: ((user-fn rt-target arity) ...). */
export function xaAcrManBridgeMap(m: unknown): unknown {
  return nth(3n, m);
}

/** Return the manifest's forward x86-64 handwritten ASM IR list. */
export function xaAcrManExtraAsmIr(m: unknown): unknown {
  return nth(4n, m);
}

/** Return the manifest's declared handwritten ASM root entries: ((label param-types ret-types) ...). */
export function xaAcrManAsmRoots(m: unknown): unknown {
  return nth(5n, m);
}

/** Return the manifest's forward x86-64 static .data IR list. */
export function xaAcrManExtraDataIr(m: unknown): unknown {
  return nth(6n, m);
}

/** Return the manifest's declared static .data label list. */
export function xaAcrManDataLabels(m: unknown): unknown {
  return nth(7n, m);
}

/** Return the manifest's declared quad-label relocation target list. */
export function xaAcrManRelocTargets(m: unknown): unknown {
  return nth(8n, m);
}

/** Return (cons t val) for an internal validation success result. */
export function xaAcrOk(v: unknown): unknown {
  return cons(true, v);
}

/** Return (cons nil msg) for an internal fail-closed validation error. */
export function xaAcrErr(msg: unknown): unknown {
  return cons(null, msg);
}

/** True iff a validation result succeeded. */
export function xaAcrOkP(r: unknown): unknown {
  return (pairp(r) && al_bool((!(head(r) === null))));
}

/** Extract parameter type strings from parsed Alien-S v2 parameter descriptors ((nm ty nil) ...). */
export function xaAcrParamTypes(params: unknown, acc: unknown): unknown {
  if ((params === null)) {
    return reverse(acc);
  } else {
    return xaAcrParamTypes(tail(params), cons(nth(1n, head(params)), acc));
  }
}

/** True iff every element of a type-name list equals "val". */
export function xaAcrAllValTypesP(tys: unknown): unknown {
  if ((tys === null)) {
    return true;
  } else if ((!(al_equal(head(tys), "val")))) {
    return null;
  } else {
    return xaAcrAllValTypesP(tail(tys));
  }
}

/** Collect (entry ...) alias strings from parsed Alien-S v2 routine attrs. */
export function xaAcrCollectEntryAliases(attrs: unknown, acc: unknown): unknown {
  if ((attrs === null)) {
    return reverse(acc);
  } else {
    const a = head(attrs);
    if ((pairp(a) && al_equal(head(a), "entry"))) {
      return xaAcrCollectEntryAliases(tail(attrs), xaRevPrepend(tail(a), acc));
    } else {
      return xaAcrCollectEntryAliases(tail(attrs), acc);
    }
  }
}

/** Merge all key-value pairs from map src into map dst (tail-recursive over src keys). */
export function xaAcrMergeMapKeys(ks: unknown, src: unknown, dst: unknown): unknown {
  if ((ks === null)) {
    return dst;
  } else {
    const k = head(ks);
    const hit = xaSbGet(k, src);
    return xaAcrMergeMapKeys(tail(ks), src, ((hit === null) ? dst : xaSbPut(k, tail(hit), dst)));
  }
}

/** Merge map src onto map dst, overwriting matching keys. */
export function xaAcrMergeMap(src: unknown, dst: unknown): unknown {
  return xaAcrMergeMapKeys(mapKeys(src), src, dst);
}

/** Collect label names from stock AIR (data ...) records into a membership map. */
export function xaAcrCollectAirDataNames(items: unknown, acc: unknown): unknown {
  if ((items === null)) {
    return acc;
  } else {
    return xaAcrCollectAirDataNames(tail(items), xaSbPut(nth(0n, head(items)), true, acc));
  }
}

/** Build the complete set of stock .data and AIR (data ...) labels to prevent collisions. */
// local
function xaAcrStockDataNamesFrom(items: unknown): unknown {
  return xaAcrCollectAirDataNames(items, xaAirM4bCollectDataLbls(xaAirM4bRtDataOpts(null, null), new Map()));
}

/**
 * Index trusted stock symbols once and pass the same snapshot to validation and runtime lowering.
 * Returns (validation-result . stock-raw), so no caller can supply a competing stock symbol set.
 */
export function xaAcrPrepareManifest(man: unknown): unknown {
  const stockRaw = xaAirRtFullRawAndLblMap();
  return cons(xaAcrValidateManifestWithStock(man, stockRaw), stockRaw);
}

/** Validate a standalone optional runtime manifest using the compiler's bundled stock runtime. */
export function xaAcrValidateManifest(man: unknown): unknown {
  return head(xaAcrPrepareManifest(man));
}

/** Index expected signature allowlist ((name ptypes rtypes) ...) into a map; fail closed on duplicates. */
export function xaAcrIndexExpectedSigs(xs: unknown, seen: unknown): unknown {
  if ((xs === null)) {
    return xaAcrOk(seen);
  } else {
    const it = head(xs);
    if ((!(pairp(it) && al_truthy(xaAirProperListP(it)) && (xaListLen(it) === 3n) && stringp(nth(0n, it))))) {
      return xaAcrErr("acr-manifest: malformed expected-sigs entry");
    } else {
      const nm = nth(0n, it);
      if ((!(xaSbGet(nm, seen) === null))) {
        return xaAcrErr(("acr-manifest: duplicate expected signature for " + nm));
      } else {
        return xaAcrIndexExpectedSigs(tail(xs), xaSbPut(nm, cons(nth(1n, it), nth(2n, it)), seen));
      }
    }
  }
}

/**
 * Scan normalized x86-64 IR instructions for (label name) [opcode 0] and (quad-label name) [opcode 47].
 * Returns (cons label-map reloc-list) or (xa-acr-err ...) on duplicate label definitions.
 */
export function xaAcrScanAsmIr(insts: unknown, lbls: unknown, relocs: unknown): unknown {
  if ((insts === null)) {
    return xaAcrOk(cons(lbls, reverse(relocs)));
  } else {
    const ins = head(insts);
    const op = (pairp(ins) ? head(ins) : -1n);
    if ((numberp(op) && (op === 0n))) {
      const nm = nth(1n, ins);
      if ((!stringp(nm))) {
        return xaAcrErr("acr-manifest: non-string label in IR");
      } else if ((!(xaSbGet(nm, lbls) === null))) {
        return xaAcrErr(("acr-manifest: duplicate IR label " + nm));
      } else {
        return xaAcrScanAsmIr(tail(insts), xaSbPut(nm, true, lbls), relocs);
      }
    } else if ((numberp(op) && (op === 47n))) {
      const tgt = nth(1n, ins);
      if ((!stringp(tgt))) {
        return xaAcrErr("acr-manifest: non-string quad-label target in IR");
      } else {
        return xaAcrScanAsmIr(tail(insts), lbls, cons(tgt, relocs));
      }
    } else {
      return xaAcrScanAsmIr(tail(insts), lbls, relocs);
    }
  }
}

/** Register and validate (entry ...) aliases for one optional routine against stock and seen sets. */
export function xaAcrValAliases(aliases: unknown, arity: unknown, stockRt: unknown, stockData: unknown, optLbls: unknown, seenSyms: unknown): unknown {
  if ((aliases === null)) {
    return xaAcrOk(cons(optLbls, seenSyms));
  } else {
    const al = head(aliases);
    if ((!stringp(al))) {
      return xaAcrErr("acr-manifest: non-string entry alias");
    } else if ((!(xaSbGet(al, stockRt) === null))) {
      return xaAcrErr(("acr-manifest: entry alias collides with stock routine " + al));
    } else if ((!(xaSbGet(al, stockData) === null))) {
      return xaAcrErr(("acr-manifest: entry alias collides with stock data " + al));
    } else if ((!(xaSbGet(al, seenSyms) === null))) {
      return xaAcrErr(("acr-manifest: duplicate symbol/alias " + al));
    } else {
      return xaAcrValAliases(tail(aliases), arity, stockRt, stockData, xaSbPut(al, [al, null, arity], optLbls), xaSbPut(al, true, seenSyms));
    }
  }
}

/** Validate trusted Alien-S v2 (data ...) and (routine ...) forms against stock symbols and expected-sigs. */
export function xaAcrValRtForms(forms: unknown, expSigs: unknown, stockRt: unknown, stockData: unknown, dataRev: unknown, rformsRev: unknown, optSigs: unknown, optLbls: unknown, seenSyms: unknown, matchedSigs: unknown, rtPtypes: unknown): unknown {
  if ((forms === null)) {
    return xaAcrOk([reverse(dataRev), reverse(rformsRev), optSigs, optLbls, seenSyms, matchedSigs, rtPtypes]);
  } else {
    const f = head(forms);
    if ((!(pairp(f) && al_truthy(xaAirProperListP(f))))) {
      return xaAcrErr("acr-manifest: malformed form in rt-forms");
    } else {
      const kw = xaAirRtKwStr(head(f));
      if (al_equal(kw, "data")) {
        const dr = xaAirParseData(f);
        if (al_truthy(xaAirErrP(dr))) {
          return xaAcrErr(("acr-manifest: invalid data form: " + tail(dr)));
        } else {
          const drec = tail(dr);
          const dnm = nth(0n, drec);
          if ((!(xaSbGet(dnm, stockRt) === null))) {
            return xaAcrErr(("acr-manifest: AIR data collides with stock routine " + dnm));
          } else if ((!(xaSbGet(dnm, stockData) === null))) {
            return xaAcrErr(("acr-manifest: AIR data collides with stock data " + dnm));
          } else if ((!(xaSbGet(dnm, seenSyms) === null))) {
            return xaAcrErr(("acr-manifest: duplicate AIR data symbol " + dnm));
          } else {
            return xaAcrValRtForms(tail(forms), expSigs, stockRt, stockData, cons(drec, dataRev), rformsRev, optSigs, optLbls, xaSbPut(dnm, true, seenSyms), matchedSigs, rtPtypes);
          }
        }
      } else if (al_equal(kw, "routine")) {
        const hdr = xaAirRtParseRoutineHdr(f);
        const nm = nth(0n, hdr);
        const params = nth(1n, hdr);
        const rets = nth(2n, hdr);
        const attrs = nth(3n, hdr);
        const ptypes = xaAcrParamTypes(params, null);
        const arity = xaListLen(ptypes);
        const aliases = xaAcrCollectEntryAliases(attrs, null);
        const ehit = xaSbGet(nm, expSigs);
        if ((!(xaSbGet(nm, stockRt) === null))) {
          return xaAcrErr(("acr-manifest: routine overrides stock symbol " + nm));
        } else if ((!(xaSbGet(nm, stockData) === null))) {
          return xaAcrErr(("acr-manifest: routine collides with stock data " + nm));
        } else if ((!(xaSbGet(nm, seenSyms) === null))) {
          return xaAcrErr(("acr-manifest: duplicate routine " + nm));
        } else if ((ehit === null)) {
          return xaAcrErr(("acr-manifest: routine not in signature allowlist: " + nm));
        } else if (((!(al_equal(ptypes, head(tail(ehit))))) || (!(al_equal(rets, tail(tail(ehit))))))) {
          return xaAcrErr(("acr-manifest: signature mismatch for routine " + nm));
        } else {
          const optLbls1 = xaSbPut(nm, [nm, null, arity], optLbls);
          const seen1 = xaSbPut(nm, true, seenSyms);
          const ar = xaAcrValAliases(aliases, arity, stockRt, stockData, optLbls1, seen1);
          if ((!al_truthy(xaAcrOkP(ar)))) {
            return ar;
          } else {
            return xaAcrValRtForms(tail(forms), expSigs, stockRt, stockData, dataRev, cons(f, rformsRev), xaSbPut(nm, rets, optSigs), head(tail(ar)), tail(tail(ar)), xaSbPut(nm, true, matchedSigs), xaSbPut(nm, cons(ptypes, rets), rtPtypes));
          }
        }
      } else {
        return xaAcrErr(("acr-manifest: unsupported form kind in rt-forms: " + kw));
      }
    }
  }
}

/** Ensure every allowlisted entry in expected-sigs corresponded to an actual routine in rt-forms. */
export function xaAcrCheckAllSigsMatched(ks: unknown, matched: unknown): unknown {
  if ((ks === null)) {
    return xaAcrOk(true);
  } else if ((xaSbGet(head(ks), matched) === null)) {
    return xaAcrErr(("acr-manifest: expected-sigs routine missing from rt-forms: " + head(ks)));
  } else {
    return xaAcrCheckAllSigsMatched(tail(ks), matched);
  }
}

/** Ensure no label defined in extra-asm-ir collides with any stock runtime or stock data symbol. */
export function xaAcrCheckAsmNoStockColl(ks: unknown, stockRt: unknown, stockData: unknown): unknown {
  if ((ks === null)) {
    return xaAcrOk(true);
  } else if ((al_equal(head(ks), "_start") || al_equal(head(ks), "xa_bss_base"))) {
    return xaAcrErr(("acr-manifest: reserved ELF label " + head(ks)));
  } else if ((!(xaSbGet(head(ks), stockRt) === null))) {
    return xaAcrErr(("acr-manifest: extra-asm-ir label collides with stock routine " + head(ks)));
  } else if ((!(xaSbGet(head(ks), stockData) === null))) {
    return xaAcrErr(("acr-manifest: extra-asm-ir label collides with stock data " + head(ks)));
  } else {
    return xaAcrCheckAsmNoStockColl(tail(ks), stockRt, stockData);
  }
}

/** Add every assembler definition to the combined text/data namespace, not only callable roots. */
export function xaAcrJoinAsmNames(ks: unknown, seen: unknown): unknown {
  if ((ks === null)) {
    return xaAcrOk(seen);
  } else if ((!(xaSbGet(head(ks), seen) === null))) {
    return xaAcrErr(("acr-manifest: duplicate text/data label " + head(ks)));
  } else {
    return xaAcrJoinAsmNames(tail(ks), xaSbPut(head(ks), true, seen));
  }
}

/** Validate declared handwritten ASM roots against normalized extra-asm-ir labels and stock symbols. */
export function xaAcrValAsmRoots(roots: unknown, asmLbls: unknown, stockRt: unknown, stockData: unknown, optSigs: unknown, optLbls: unknown, seenSyms: unknown): unknown {
  if ((roots === null)) {
    return xaAcrOk([optSigs, optLbls, seenSyms]);
  } else {
    const it = head(roots);
    if ((!(pairp(it) &&
      al_truthy(xaAirProperListP(it)) &&
      (xaListLen(it) === 3n) &&
      stringp(nth(0n, it)) &&
      al_truthy(xaAirProperListP(nth(1n, it))) &&
      al_truthy(xaAirProperListP(nth(2n, it)))))) {
      return xaAcrErr("acr-manifest: malformed asm-roots entry");
    } else {
      const nm = nth(0n, it);
      const arity = xaListLen(nth(1n, it));
      const rets = nth(2n, it);
      if ((!(xaSbGet(nm, stockRt) === null))) {
        return xaAcrErr(("acr-manifest: asm root collides with stock routine " + nm));
      } else if ((!(xaSbGet(nm, stockData) === null))) {
        return xaAcrErr(("acr-manifest: asm root collides with stock data " + nm));
      } else if ((!(xaSbGet(nm, seenSyms) === null))) {
        return xaAcrErr(("acr-manifest: duplicate asm root " + nm));
      } else if ((xaSbGet(nm, asmLbls) === null)) {
        return xaAcrErr(("acr-manifest: asm root not defined in extra-asm-ir: " + nm));
      } else {
        return xaAcrValAsmRoots(tail(roots), asmLbls, stockRt, stockData, xaSbPut(nm, rets, optSigs), xaSbPut(nm, [nm, null, arity], optLbls), xaSbPut(nm, true, seenSyms));
      }
    }
  }
}

/** Validate declared static .data labels against extra-data-ir definitions and stock symbols. */
export function xaAcrValDataLabels(dlbls: unknown, irLbls: unknown, stockRt: unknown, stockData: unknown, seenSyms: unknown, declMap: unknown): unknown {
  if ((dlbls === null)) {
    return xaAcrOk(cons(seenSyms, declMap));
  } else {
    const nm = head(dlbls);
    if ((!stringp(nm))) {
      return xaAcrErr("acr-manifest: non-string entry in data-labels");
    } else if ((al_equal(nm, "_start") || al_equal(nm, "xa_bss_base"))) {
      return xaAcrErr(("acr-manifest: reserved ELF label " + nm));
    } else if ((!(xaSbGet(nm, stockRt) === null))) {
      return xaAcrErr(("acr-manifest: data label collides with stock routine " + nm));
    } else if ((!(xaSbGet(nm, stockData) === null))) {
      return xaAcrErr(("acr-manifest: data label collides with stock data " + nm));
    } else if ((!(xaSbGet(nm, seenSyms) === null))) {
      return xaAcrErr(("acr-manifest: duplicate data label " + nm));
    } else if ((xaSbGet(nm, irLbls) === null)) {
      return xaAcrErr(("acr-manifest: declared data label missing from extra-data-ir: " + nm));
    } else {
      return xaAcrValDataLabels(tail(dlbls), irLbls, stockRt, stockData, xaSbPut(nm, true, seenSyms), xaSbPut(nm, true, declMap));
    }
  }
}

/** Ensure every (label ...) emitted in extra-data-ir is explicitly listed in data-labels. */
export function xaAcrCheckNoUndeclaredDataLbls(ks: unknown, declMap: unknown): unknown {
  if ((ks === null)) {
    return xaAcrOk(true);
  } else if ((xaSbGet(head(ks), declMap) === null)) {
    return xaAcrErr(("acr-manifest: undeclared label in extra-data-ir: " + head(ks)));
  } else {
    return xaAcrCheckNoUndeclaredDataLbls(tail(ks), declMap);
  }
}

/** Build a membership map of declared relocation targets and verify each resolves to a known optional symbol. */
export function xaAcrValRelocTargets(targets: unknown, knownSyms: unknown, acc: unknown): unknown {
  if ((targets === null)) {
    return xaAcrOk(acc);
  } else {
    const tgt = head(targets);
    if ((!stringp(tgt))) {
      return xaAcrErr("acr-manifest: non-string relocation target");
    } else if ((xaSbGet(tgt, knownSyms) === null)) {
      return xaAcrErr(("acr-manifest: unresolved relocation target " + tgt));
    } else {
      return xaAcrValRelocTargets(tail(targets), knownSyms, xaSbPut(tgt, true, acc));
    }
  }
}

/** Ensure every (quad-label ...) found in extra-data-ir is declared in reloc-targets and resolves. */
export function xaAcrCheckIrRelocs(irRelocs: unknown, declRelocs: unknown, knownSyms: unknown): unknown {
  if ((irRelocs === null)) {
    return xaAcrOk(true);
  } else {
    const tgt = head(irRelocs);
    if ((xaSbGet(tgt, declRelocs) === null)) {
      return xaAcrErr(("acr-manifest: undeclared quad-label relocation in extra-data-ir: " + tgt));
    } else if ((xaSbGet(tgt, knownSyms) === null)) {
      return xaAcrErr(("acr-manifest: unresolved quad-label target in extra-data-ir: " + tgt));
    } else {
      return xaAcrCheckIrRelocs(tail(irRelocs), declRelocs, knownSyms);
    }
  }
}

/** Validate bridge-map entries ((user-fn rt-target arity) ...) against optional routines only. */
export function xaAcrValBridgeMap(bmap: unknown, rtPtypes: unknown, seenUsers: unknown): unknown {
  if ((bmap === null)) {
    return xaAcrOk(seenUsers);
  } else {
    const it = head(bmap);
    if ((!(pairp(it) &&
      al_truthy(xaAirProperListP(it)) &&
      (xaListLen(it) === 3n) &&
      stringp(nth(0n, it)) &&
      stringp(nth(1n, it)) &&
      numberp(nth(2n, it))))) {
      return xaAcrErr("acr-manifest: malformed bridge-map entry");
    } else {
      const ufn = nth(0n, it);
      const rtgt = nth(1n, it);
      const arity = nth(2n, it);
      const rhit = xaSbGet(rtgt, rtPtypes);
      if ((!(xaSbGet(ufn, seenUsers) === null))) {
        return xaAcrErr(("acr-manifest: duplicate bridge user function " + ufn));
      } else if ((rhit === null)) {
        return xaAcrErr(("acr-manifest: bridge target is not an optional routine: " + rtgt));
      } else if ((!(xaListLen(head(tail(rhit))) === arity))) {
        return xaAcrErr(("acr-manifest: bridge arity mismatch for " + ufn));
      } else if ((!al_truthy(xaAcrAllValTypesP(head(tail(rhit)))))) {
        return xaAcrErr(("acr-manifest: bridge target must take val parameters: " + rtgt));
      } else if ((!(al_equal(tail(tail(rhit)), ["val"])))) {
        return xaAcrErr(("acr-manifest: bridge target must return (val): " + rtgt));
      } else {
        return xaAcrValBridgeMap(tail(bmap), rtPtypes, xaSbPut(ufn, it, seenUsers));
      }
    }
  }
}

/** Validate against stock labels and data indexed from the compiler's own bundled runtime. */
// local
function xaAcrValidateManifestWithStock(man: unknown, stockRaw: unknown): unknown {
  if ((!(pairp(man) &&
    al_truthy(xaAirProperListP(man)) &&
    (xaListLen(man) === 9n) &&
    stringp(xaAcrManName(man))))) {
    return xaAcrErr("acr-manifest: malformed manifest record");
  } else {
    const esr = xaAcrIndexExpectedSigs(xaAcrManExpectedSigs(man), new Map());
    if ((!al_truthy(xaAcrOkP(esr)))) {
      return esr;
    } else {
      const expSigs = tail(esr);
      const stockRt = xaSbPut("_start", true, xaSbPut("xa_bss_base", true, nth(3n, stockRaw)));
      const stockData = xaAcrStockDataNamesFrom(nth(0n, stockRaw));
      const rtr = xaAcrValRtForms(xaAcrManRtForms(man), expSigs, stockRt, stockData, null, null, new Map(), new Map(), new Map(), new Map(), new Map());
      if ((!al_truthy(xaAcrOkP(rtr)))) {
        return rtr;
      } else {
        const rtv = tail(rtr);
        const optData = nth(0n, rtv);
        const optRforms = nth(1n, rtv);
        const optSigs0 = nth(2n, rtv);
        const optLbls0 = nth(3n, rtv);
        const seen0 = nth(4n, rtv);
        const matchedSigs = nth(5n, rtv);
        const rtPtypes = nth(6n, rtv);
        const msr = xaAcrCheckAllSigsMatched(mapKeys(expSigs), matchedSigs);
        if ((!al_truthy(xaAcrOkP(msr)))) {
          return msr;
        } else {
          const asmNorm = xaNormInsts(xaAcrManExtraAsmIr(man));
          const asr = xaAcrScanAsmIr(asmNorm, new Map(), null);
          if ((!al_truthy(xaAcrOkP(asr)))) {
            return asr;
          } else {
            const asmLbls = head(tail(asr));
            const asmNames = mapKeys(asmLbls);
            const acr = xaAcrCheckAsmNoStockColl(asmNames, stockRt, stockData);
            const asj = xaAcrJoinAsmNames(asmNames, seen0);
            if ((!(al_truthy(xaAcrOkP(acr)) && al_truthy(xaAcrOkP(asj)) && (tail(tail(asr)) === null)))) {
              if ((!al_truthy(xaAcrOkP(acr)))) {
                return acr;
              } else if ((!al_truthy(xaAcrOkP(asj)))) {
                return asj;
              } else {
                return xaAcrErr("acr-manifest: quad-label outside data");
              }
            } else {
              const arr = xaAcrValAsmRoots(xaAcrManAsmRoots(man), asmLbls, stockRt, stockData, optSigs0, optLbls0, seen0);
              if ((!al_truthy(xaAcrOkP(arr)))) {
                return arr;
              } else {
                const arv = tail(arr);
                const optSigs = nth(0n, arv);
                const optLbls = nth(1n, arv);
                const seen1 = tail(asj);
                const dataNorm = xaNormInsts(xaAcrManExtraDataIr(man));
                const dsr = xaAcrScanAsmIr(dataNorm, new Map(), null);
                if ((!al_truthy(xaAcrOkP(dsr)))) {
                  return dsr;
                } else {
                  const irDlbls = head(tail(dsr));
                  const irRelocs = tail(tail(dsr));
                  const dlr = xaAcrValDataLabels(xaAcrManDataLabels(man), irDlbls, stockRt, stockData, seen1, new Map());
                  if ((!al_truthy(xaAcrOkP(dlr)))) {
                    return dlr;
                  } else {
                    const seen2 = head(tail(dlr));
                    const declDlbls = tail(tail(dlr));
                    const udr = xaAcrCheckNoUndeclaredDataLbls(mapKeys(irDlbls), declDlbls);
                    if ((!al_truthy(xaAcrOkP(udr)))) {
                      return udr;
                    } else {
                      const rtr2 = xaAcrValRelocTargets(xaAcrManRelocTargets(man), seen2, new Map());
                      if ((!al_truthy(xaAcrOkP(rtr2)))) {
                        return rtr2;
                      } else {
                        const irr = xaAcrCheckIrRelocs(irRelocs, tail(rtr2), seen2);
                        if ((!al_truthy(xaAcrOkP(irr)))) {
                          return irr;
                        } else {
                          const bmr = xaAcrValBridgeMap(xaAcrManBridgeMap(man), rtPtypes, new Map());
                          if ((!al_truthy(xaAcrOkP(bmr)))) {
                            return bmr;
                          } else {
                            return xaAcrOk([optData, optRforms, optSigs, optLbls, asmNorm, dataNorm, tail(bmr)]);
                          }
                        }
                      }
                    }
                  }
                }
              }
            }
          }
        }
      }
    }
  }
}

/** Build a membership set of AIR-L function names present in Stage 1 lfuncs. */
export function xaAcrLfuncNameSet(lfuncs: unknown, acc: unknown): unknown {
  if ((lfuncs === null)) {
    return acc;
  } else {
    return xaAcrLfuncNameSet(tail(lfuncs), xaSbPut(xaAirFnName(head(lfuncs)), true, acc));
  }
}

/**
 * Verify every manifest bridge exists in Stage 1 fn-lbl-map and lfuncs with exact matching arity,
 * returning forward x86-64 tail-jump trampoline IR ((label flbl) (jmp rt-target) ...).
 */
export function xaAcrBuildBridgeIr(bmap: unknown, fnLblMap: unknown, lfuncSet: unknown, acc: unknown): unknown {
  if ((bmap === null)) {
    return xaAcrOk(reverse(acc));
  } else {
    const it = head(bmap);
    const ufn = nth(0n, it);
    const rtgt = nth(1n, it);
    const arity = nth(2n, it);
    const fhit = xaSbGet(ufn, fnLblMap);
    if ((fhit === null)) {
      return xaAcrErr(("acr-adapter: bridged user function missing from Stage 1 fn-lbl-map: " + ufn));
    } else if ((xaSbGet(ufn, lfuncSet) === null)) {
      return xaAcrErr(("acr-adapter: bridged user function missing from Stage 1 lfuncs (check inlining): " + ufn));
    } else if ((!(nth(2n, tail(fhit)) === arity))) {
      return xaAcrErr(("acr-adapter: Stage 1 arity mismatch for bridged user function " + ufn));
    } else {
      const flbl = nth(0n, tail(fhit));
      return xaAcrBuildBridgeIr(tail(bmap), fnLblMap, lfuncSet, xaAsm(acc, label(flbl), jmp(rtgt)));
    }
  }
}

/** Remove bridged placeholder functions from Stage 1 lfuncs so their stub bodies are never emitted. */
export function xaAcrFilterBridgedLfuncs(lfuncs: unknown, bridgeMapByUser: unknown, acc: unknown): unknown {
  if ((lfuncs === null)) {
    return reverse(acc);
  } else {
    const fn = head(lfuncs);
    const nm = xaAirFnName(fn);
    return xaAcrFilterBridgedLfuncs(tail(lfuncs), bridgeMapByUser, ((!(xaSbGet(nm, bridgeMapByUser) === null)) ? acc : cons(fn, acc)));
  }
}

/** Index handwritten ASM root signatures into a map (name -> root-entry) for O(1) call-site lookup. */
export function xaAcrIndexAsmRoots(roots: unknown, acc: unknown): unknown {
  if ((roots === null)) {
    return acc;
  } else {
    return xaAcrIndexAsmRoots(tail(roots), xaSbPut(head(head(roots)), head(roots), acc));
  }
}

/** Check explicit native ABI argument types, including the exact count. */
// local
function xaAcrAsmArgsMatch(args: unknown, types: unknown, table: unknown): unknown {
  if ((args === null)) {
    return al_bool((types === null));
  } else if ((types === null)) {
    return null;
  } else if (al_equal(xaAirVOpType(head(args), table), head(types))) {
    return xaAcrAsmArgsMatch(tail(args), tail(types), table);
  } else {
    return null;
  }
}

/** AIR's built-in verifier does not enforce handwritten call.rt signatures. */
// local
function xaAcrAsmSignatureOk(args: unknown, rets: unknown, table: unknown, rootsM: unknown): unknown {
  const root = xaSbGetVal(xaAirVCalleeName(args), rootsM);
  return (
    (root === null)
      ? true
      : (al_equal(nth(2n, root), rets) ? xaAcrAsmArgsMatch(tail(args), nth(1n, root), table) : null)
  );
}

/** Walk all instructions in one AIR-L block and fail closed on any ASM root signature mismatch. */
// local
function xaAcrCheckAsmInsts(is: unknown, i: unknown, n: unknown, table: unknown, rootsM: unknown, pfx: unknown): unknown {
  if ((i >= n)) {
    return true;
  } else {
    const ins = xaAirVInstAt(is, i);
    const op = xaAirInstOp(ins);
    if ((al_truthy(xaAirVAnyCallOpP(op)) &&
      (!(al_truthy(xaAcrAsmSignatureOk(xaAirInstArgs(ins), xaAcrParamTypes(xaAirInstDsts(ins), null), table, rootsM)))))) {
      throw new Error((pfx + (": ASM call signature mismatch: " + xaAirVCalleeName(xaAirInstArgs(ins)))));
    } else {
      return xaAcrCheckAsmInsts(is, al_wrap((i + 1n)), n, table, rootsM, pfx);
    }
  }
}

/** Tail calls use the enclosing ABI return type instead of lowered destinations. */
// local
function xaAcrCheckAsmBlocks(bs: unknown, i: unknown, n: unknown, table: unknown, rets: unknown, rootsM: unknown, pfx: unknown): unknown {
  if ((i >= n)) {
    return true;
  } else {
    const b = xaAirVBlkAt(bs, i);
    const is = xaAirBlkInsts(b);
    const term = xaAirBlkTerm(b);
    const op = xaAirTermOp(term);
    xaAcrCheckAsmInsts(is, 0n, xaAirVNinsts(is), table, rootsM, pfx);
    if (((al_equal(op, "tailcall.rt") || al_equal(op, "tailcall") || al_equal(op, "tailcall.u")) &&
      (!(al_truthy(xaAcrAsmSignatureOk(xaAirTermArgs(term), rets, table, rootsM)))))) {
      throw new Error((pfx + (": ASM tailcall signature mismatch: " + xaAirVCalleeName(xaAirTermArgs(term)))));
    } else {
      return xaAcrCheckAsmBlocks(bs, al_wrap((i + 1n)), n, table, rets, rootsM, pfx);
    }
  }
}

/** Walk every lowered optional routine against the indexed handwritten ASM root map with error prefix pfx. */
export function xaAcrCheckAsmCallsM(fs: unknown, rootsM: unknown, pfx: unknown): unknown {
  if ((fs === null)) {
    return true;
  } else {
    const f = head(fs);
    const bs = xaAirFnBlocks(f);
    xaAcrCheckAsmBlocks(bs, 0n, xaAirVNblks(bs), xaAirFnValtbl(f), xaAirFnRets(f), rootsM, pfx);
    return xaAcrCheckAsmCallsM(tail(fs), rootsM, pfx);
  }
}

/** Check all handwritten call boundaries before emitting native code. */
export function xaAcrCheckAsmCalls(fs: unknown, roots: unknown): unknown {
  return xaAcrCheckAsmCallsM(fs, xaAcrIndexAsmRoots(roots, new Map()), "acr-adapter");
}

/** Match one normalized 6-instruction xa-rt-data-bclo record at the head of xs; returns (list clbl flbl tail) or nil. */
// local
function xaAcrDataBcloAtP(xs: unknown): unknown {
  if (((xs === null) || (tail(xs) === null) || (tail(tail(xs)) === null))) {
    return null;
  } else {
    const i0 = head(xs);
    const xs1 = tail(xs);
    const i1 = head(xs1);
    const xs2 = tail(xs1);
    const i2 = head(xs2);
    const xs3 = tail(xs2);
    if ((pairp(i0) &&
      (head(i0) === 0n) &&
      stringp(nth(1n, i0)) &&
      pairp(i1) &&
      (head(i1) === 46n) &&
      al_equal(nth(1n, i1), 10272n) &&
      pairp(i2) &&
      (head(i2) === 47n) &&
      stringp(nth(1n, i2)) &&
      pairp(xs3) &&
      pairp(tail(xs3)) &&
      pairp(tail(tail(xs3))))) {
      const i3 = head(xs3);
      const xs4 = tail(xs3);
      const i4 = head(xs4);
      const xs5 = tail(xs4);
      const i5 = head(xs5);
      if ((pairp(i3) &&
        (head(i3) === 46n) &&
        pairp(i4) &&
        (head(i4) === 46n) &&
        al_equal(nth(1n, i4), 0n) &&
        pairp(i5) &&
        (head(i5) === 46n) &&
        al_equal(nth(1n, i5), 7n))) {
        return [nth(1n, i0), nth(1n, i2), tail(xs5)];
      } else {
        return null;
      }
    } else {
      return null;
    }
  }
}

/** Scan normalized static .data IR into (cons bclo-target-map non-bclo-relocs) for optional runtime shaking. */
// local
function xaAcrScanDataBclos(xs: unknown, bcloM: unknown, extraRelocs: unknown): unknown {
  if ((xs === null)) {
    return cons(bcloM, extraRelocs);
  } else {
    const hit = xaAcrDataBcloAtP(xs);
    if ((!(hit === null))) {
      return xaAcrScanDataBclos(nth(2n, hit), xaSbPut(nth(0n, hit), nth(1n, hit), bcloM), extraRelocs);
    } else {
      const ins = head(xs);
      return xaAcrScanDataBclos(tail(xs), bcloM, (
        (pairp(ins) && (head(ins) === 47n) && stringp(nth(1n, ins)))
          ? cons(nth(1n, ins), extraRelocs)
          : extraRelocs
      ));
    }
  }
}

/** Keep all non-bclo static .data items and only bclo records whose target routine survived tree-shaking. */
// local
function xaAcrShakeDataNorm(xs: unknown, visited: unknown, aliasM0: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return reverse(acc);
  } else {
    const hit = xaAcrDataBcloAtP(xs);
    if ((!(hit === null))) {
      const flbl = nth(1n, hit);
      const canon = xaSbGetVal(flbl, aliasM0);
      const keep = ((canon === null) ? true : xaSbHasP(canon, visited));
      if (al_truthy(keep)) {
        const xs1 = tail(xs);
        const xs2 = tail(xs1);
        const xs3 = tail(xs2);
        const xs4 = tail(xs3);
        const xs5 = tail(xs4);
        return xaAcrShakeDataNorm(nth(2n, hit), visited, aliasM0, cons(
          head(xs5),
          cons(head(xs4), cons(head(xs3), cons(head(xs2), cons(head(xs1), cons(head(xs), acc)))))
        ));
      } else {
        return xaAcrShakeDataNorm(nth(2n, hit), visited, aliasM0, acc);
      }
    } else {
      return xaAcrShakeDataNorm(tail(xs), visited, aliasM0, cons(head(xs), acc));
    }
  }
}

/** Map each bclo label clbl in bclo-m to the canonical optional routine name of its target flbl. */
// local
function xaAcrAddBcloAliases(ks: unknown, bcloM: unknown, aliasM0: unknown, aliasM: unknown): unknown {
  if ((ks === null)) {
    return aliasM;
  } else {
    const clbl = head(ks);
    const flbl = xaSbGetVal(clbl, bcloM);
    const canon = (stringp(flbl) ? xaSbGetVal(flbl, aliasM0) : null);
    return xaAcrAddBcloAliases(tail(ks), bcloM, aliasM0, ((canon === null) ? aliasM : xaSbPut(clbl, canon, aliasM)));
  }
}

/** Map every fn-lbl-map key (e.g. __acr_b_*) whose target routine is in alias-m0 to that canonical routine name. */
// local
function xaAcrAddFnlblAliases(ks: unknown, fnLblMap: unknown, aliasM0: unknown, aliasM: unknown): unknown {
  if ((ks === null)) {
    return aliasM;
  } else {
    const k = head(ks);
    const ent = xaSbGetVal(k, fnLblMap);
    const rtgt = (pairp(ent) ? nth(0n, ent) : null);
    const canon = (stringp(rtgt) ? xaSbGetVal(rtgt, aliasM0) : null);
    return xaAcrAddFnlblAliases(tail(ks), fnLblMap, aliasM0, ((canon === null) ? aliasM : xaSbPut(k, canon, aliasM)));
  }
}

/** Collect all string label references from normalized x86-64 handwritten ASM IR (jcc, jmp, call, rip-rel, quad-label). */
export function xaAcrScanX64AsmRefs(insts: unknown, acc: unknown): unknown {
  if ((insts === null)) {
    return acc;
  } else {
    const ins = head(insts);
    const op = (pairp(ins) ? head(ins) : -1n);
    if (((op === 5n) || (op === 15n) || (op === 16n))) {
      const t2 = nth(2n, ins);
      return xaAcrScanX64AsmRefs(tail(insts), (stringp(t2) ? cons(t2, acc) : acc));
    } else if (((op === 7n) || (op === 9n) || (op === 17n) || (op === 47n))) {
      const t1 = nth(1n, ins);
      return xaAcrScanX64AsmRefs(tail(insts), (stringp(t1) ? cons(t1, acc) : acc));
    } else {
      return xaAcrScanX64AsmRefs(tail(insts), acc);
    }
  }
}

/** Collect all string label references from AArch64 handwritten ASM IR (branches, calls, adr, reloc words). */
export function xaAcrScanA64AsmRefs(insts: unknown, acc: unknown): unknown {
  if ((insts === null)) {
    return acc;
  } else {
    const ins = head(insts);
    const op = (pairp(ins) ? head(ins) : null);
    if ((al_eq(op, sym("b")) ||
      al_eq(op, sym("b-far")) ||
      al_eq(op, sym("bl")) ||
      al_eq(op, sym("u64-lbl")) ||
      al_eq(op, sym("addr")))) {
      const t1 = nth(1n, ins);
      return xaAcrScanA64AsmRefs(tail(insts), (stringp(t1) ? cons(t1, acc) : acc));
    } else if ((al_eq(op, sym("bcond")) ||
      al_eq(op, sym("bcond-far")) ||
      al_eq(op, sym("cbz")) ||
      al_eq(op, sym("cbnz")) ||
      al_eq(op, sym("cbz-far")) ||
      al_eq(op, sym("cbnz-far")) ||
      al_eq(op, sym("adr-lbl")) ||
      al_eq(op, sym("adr-lbl-add")) ||
      al_eq(op, sym("adr-ldr-x")))) {
      const t2 = nth(2n, ins);
      return xaAcrScanA64AsmRefs(tail(insts), (stringp(t2) ? cons(t2, acc) : acc));
    } else if ((al_eq(op, sym("tbz")) ||
      al_eq(op, sym("tbnz")) ||
      al_eq(op, sym("tbz-far")) ||
      al_eq(op, sym("tbnz-far")) ||
      al_eq(op, sym("adr-str-x")))) {
      const t3 = nth(3n, ins);
      return xaAcrScanA64AsmRefs(tail(insts), (stringp(t3) ? cons(t3, acc) : acc));
    } else {
      return xaAcrScanA64AsmRefs(tail(insts), acc);
    }
  }
}

/**
 * Preserve the original ISA/PAL impl chain, adding only the disabled ACR feature arms.
 * stash-mode: 'open (object/--lib), 'none (closed binary with no recv-match), or 'tracked (closed binary with recv-match).
 */
// local
function xaAcrFeatureTarget(target: unknown, nodeP: unknown, reactorP: unknown, stashMode: unknown): unknown {
  if ((al_truthy(nodeP) && al_truthy(reactorP) && al_eq(stashMode, sym("tracked")))) {
    return target;
  } else {
    const td = (stringp(target) ? xaTgtLookup(target) : target);
    const chain = xaAirRtTargetChain(target);
    const r0 = (al_eq(stashMode, sym("none")) ? cons("acr-no-recv-stash", chain) : (al_eq(stashMode, sym("open")) ? cons("acr-open-stash", chain) : chain));
    const r = (al_truthy(reactorP) ? r0 : cons("acr-no-reactor", r0));
    return [
      nth(0n, td),
      nth(1n, td),
      nth(2n, td),
      nth(3n, td),
      nth(4n, td),
      nth(5n, td),
      nth(6n, td),
      (al_truthy(nodeP) ? r : cons("acr-no-node", r))
    ];
  }
}

/** Detect any visited routine from the reactor manifest, including UDP, Unix, signals and probe hooks. */
// local
function xaAcrReachedReactorP(sigs: unknown, visited: unknown): unknown {
  return (
    pairp(sigs)
      ? al_or(xaSbHasP(head(head(sigs)), visited), () => xaAcrReachedReactorP(tail(sigs), visited))
      : null
  );
}

/** Stock node builtin labels may also be roots (e.g. address-taken aliases). */
// local
function xaAcrStockNodeRefP(refs: unknown): unknown {
  return (
    pairp(refs)
      ? (
        al_equal(head(refs), "rt_b_node_listen")
          ? true
          : (
            al_equal(head(refs), "rt_b_node_connect")
              ? true
              : (
                al_equal(head(refs), "rt_clo_node_listen")
                  ? true
                  : (al_equal(head(refs), "rt_clo_node_connect") ? true : xaAcrStockNodeRefP(tail(refs)))
              )
          )
      )
      : null
  );
}

/** Return true iff refs contains string name nm. */
export function xaAcrRefsHasP(nm: unknown, refs: unknown): unknown {
  return (pairp(refs) ? (al_equal(head(refs), nm) ? true : xaAcrRefsHasP(nm, tail(refs))) : null);
}

/** Remove stock rt_b_recv_stash_{put,take} from refs when a closed ACR executable links its own TC+122968 wrappers. */
export function xaAcrDropStashRefs(refs: unknown, acc: unknown): unknown {
  if ((refs === null)) {
    return reverse(acc);
  } else {
    const x = head(refs);
    return xaAcrDropStashRefs(tail(refs), (
      (al_equal(x, "rt_b_recv_stash_put") || al_equal(x, "rt_b_recv_stash_take"))
        ? acc
        : cons(x, acc)
    ));
  }
}

/** Add rt_acr_recv_stash_{put,take} to optional roots whenever user code references stock rt_b_recv_stash_{put,take}. */
export function xaAcrAddStashOptRefs(uRefs: unknown, optRefs: unknown): unknown {
  const r1 = (
    al_truthy(xaAcrRefsHasP("rt_b_recv_stash_put", uRefs))
      ? cons("rt_acr_recv_stash_put", optRefs)
      : optRefs
  );
  if (al_truthy(xaAcrRefsHasP("rt_b_recv_stash_take", uRefs))) {
    return cons("rt_acr_recv_stash_take", r1);
  } else {
    return r1;
  }
}

/** Recognize any node routine or remote registration endpoint, even without a node builtin root. */
// local
function xaAcrReachedNodeP(names: unknown): unknown {
  return (
    pairp(names)
      ? al_or(
        xaAcrPStartsWithP(head(names), "rt_acr_node_"),
        () => (
          al_equal(head(names), "rt_acr_rmon_add")
            ? true
            : (al_equal(head(names), "rt_acr_rwatch_attach") ? true : xaAcrReachedNodeP(tail(names)))
        )
      )
      : null
  );
}

/**
 * Probe the closed call graph without passive scheduler/actor hooks. Re-enable features reached by any
 * independent root, then rescan for their newly exposed dependencies. Each feature can only be added.
 */
// local
function xaAcrFeatureReach(roots: unknown, aliases: unknown, bodies: unknown, target: unknown, nodeP: unknown, reactorP: unknown, stashMode: unknown): unknown {
  const td = xaAcrFeatureTarget(target, nodeP, reactorP, stashMode);
  const seen = xaAirRtRawWorklist(roots, new Map(), aliases, bodies, td, new Map());
  const node1 = (al_truthy(nodeP) ? nodeP : xaAcrReachedNodeP(mapKeys(seen)));
  const reactor1 = (
    al_truthy(reactorP)
      ? reactorP
      : (al_truthy(node1) ? node1 : xaAcrReachedReactorP(xaAcrReactorExpectedSigs(), seen))
  );
  if ((al_equal(node1, nodeP) && al_equal(reactor1, reactorP))) {
    return cons(seen, td);
  } else {
    return xaAcrFeatureReach(roots, aliases, bodies, target, node1, reactor1, stashMode);
  }
}

/** Index reactor syscall stubs as graph leaves, so unused assembly does not escape AIR pruning. */
// local
function xaAcrReactorAsmLeaves(roots: unknown, m: unknown): unknown {
  if ((roots === null)) {
    return m;
  } else {
    const nm = head(head(roots));
    return xaAcrReactorAsmLeaves(tail(roots), xaSbPut(nm, nm, m));
  }
}

/** Add the optional reactor syscall labels to the assembly leaf map. */
// local
function xaAcrOptionalAsmLeaves(m: unknown): unknown {
  return xaAcrReactorAsmLeaves(xaAcrReactorAsmRoots(true), m);
}

/** Omit unreferenced syscall stub bodies. The x86-64 sigreturn failure label is local to its stub. */
// local
function xaAcrPruneAsmLeaves(ir: unknown, lblOp: unknown, leaves: unknown, visited: unknown, keep: unknown, acc: unknown): unknown {
  if ((ir === null)) {
    return reverse(acc);
  } else {
    const ins = head(ir);
    const label = (al_equal(head(ins), lblOp) ? nth(1n, ins) : null);
    const keep1 = (((label === null) || al_equal(label, "rt_acr_signal_return_failed")) ? keep : (al_truthy(xaSbHasP(label, leaves)) ? xaSbHasP(label, visited) : true));
    return xaAcrPruneAsmLeaves(tail(ir), lblOp, leaves, visited, keep1, (al_truthy(keep1) ? cons(ins, acc) : acc));
  }
}

/** Closed ELF images retain only reachable optional syscall stubs. */
export function xaAcrShakeAsm(ir: unknown, lblOp: unknown, shaken: unknown): unknown {
  return xaAcrPruneAsmLeaves(ir, lblOp, xaAcrOptionalAsmLeaves(new Map()), nth(2n, shaken), true, null);
}

/**
 * Pre-shake optional ACR routines and builtin closure records from lowered AIR, ASM and relocations.
 * Return (kept-rforms kept-data-norm visited optional-target); stock lowering keeps its original target.
 */
export function xaAcrShakeOptBundle(optRforms: unknown, dataNorm: unknown, asmRefs: unknown, userRefs: unknown, fnLblMap: unknown, target: unknown): unknown {
  const ds = xaAcrScanDataBclos(dataNorm, new Map(), null);
  const bcloM = head(ds);
  const extraRelocs = tail(ds);
  const maps = xaAirRtRawBuildMapsAndLbls(optRforms, new Map(), new Map(), new Map(), null, new Map());
  const bodyM = nth(0n, maps);
  const aliasM0 = nth(1n, maps);
  const aliasM1 = xaAcrAddBcloAliases(mapKeys(bcloM), bcloM, aliasM0, aliasM0);
  const aliasM = xaAcrOptionalAsmLeaves(xaAcrAddFnlblAliases(mapKeys(fnLblMap), fnLblMap, aliasM0, aliasM1));
  const wl0 = xaRevPrepend(asmRefs, xaRevPrepend(extraRelocs, userRefs));
  const nodeP = (pairp(target) ? true : xaAcrStockNodeRefP(wl0));
  const stashMode = (pairp(target) ? sym("open") : ((al_truthy(xaAcrRefsHasP("rt_b_recv_stash_put", wl0)) ||
    al_truthy(xaAcrRefsHasP("rt_b_recv_stash_take", wl0))) ? sym("tracked") : sym("none")));
  const reach = xaAcrFeatureReach(wl0, aliasM, bodyM, target, nodeP, nodeP, stashMode);
  const visited = head(reach);
  const keptRforms = xaAirRtRawFilterForms(optRforms, visited, null);
  const keptData = xaAcrShakeDataNorm(dataNorm, visited, aliasM0, null);
  return [keptRforms, keptData, visited, tail(reach)];
}

/**
 * Compile user-forms with a validated optional manifest via sequential M4b Stage 1, untouched stock Stage 2,
 * live-lowered optional routines (zero x64 template lookup), Stage 3 user emission, and extended .data ELF finish.
 */
// local
/** @caps (!jit !io !try) */
function xaAcrCompileBundle(userForms: unknown, man: unknown): unknown {
  const vr = xaAcrValidateManifest(man);
  if ((!al_truthy(xaAcrOkP(vr)))) {
    throw new Error(tail(vr));
  } else {
    const vv = tail(vr);
    const optData = nth(0n, vv);
    const optRforms = nth(1n, vv);
    const optSigs = nth(2n, vv);
    const optLbls = nth(3n, vv);
    const asmNorm = nth(4n, vv);
    const dataNorm = nth(5n, vv);
    const bridgeByUser = nth(6n, vv);
    const s1 = xaAirM4bStage1User(userForms, "all", true, true, null);
    const topFn = nth(0n, s1);
    const fnLblMap = nth(1n, s1);
    const cmod0b = nth(2n, s1);
    const dataMap = nth(3n, s1);
    const lmod = nth(4n, s1);
    const usesJitP = nth(5n, s1);
    const bcloRefs0 = nth(6n, s1);
    if (al_truthy(usesJitP)) {
      throw new Error("acr-adapter: P0 prototype rejects JIT-host compilation");
    } else {
      const lfuncs0 = xaAirModFuncs(lmod);
      const lfSet = xaAcrLfuncNameSet(lfuncs0, new Map());
      const br = xaAcrBuildBridgeIr(xaAcrManBridgeMap(man), fnLblMap, lfSet, null);
      if ((!al_truthy(xaAcrOkP(br)))) {
        throw new Error(tail(br));
      } else {
        const bridgeIr = tail(br);
        const userLfuncs = xaAcrFilterBridgedLfuncs(lfuncs0, bridgeByUser, null);
        const lmodStock = xaAirMkMod(xaAirModName(lmod), xaAirModData(lmod), userLfuncs, xaAirModAttrs(lmod));
        const s2 = xaAirM4bStage2RtOpts(lmodStock, cmod0b, null, bcloRefs0, null);
        const cmod0d = nth(0n, s2);
        const sst2 = nth(1n, s2);
        const bcloRefs = nth(2n, s2);
        const mergedSigs = xaAcrMergeMap(optSigs, xaAirRtDefaultSigs());
        const mergedLbls = xaAcrMergeMap(optLbls, xaAirRtFullFnLblMap());
        const optFns0 = xaAirRtLowerRoutines(optRforms, "x86-64", mergedSigs);
        const optFns = xaAirLFixEffectsOpts(optFns0, true);
        const asmOk = xaAcrCheckAsmCalls(optFns, xaAcrManAsmRoots(man));
        const optLmod = xaAirMkMod(xaAcrManName(man), optData, optFns, ["privileged"]);
        const ver = xaAirVerifyModOpts(optLmod, true);
        if ((nth(0n, ver) === null)) {
          throw new Error(("acr-adapter: optional AIR verification failed: " + xaBeX64JoinErrs(nth(1n, ver))));
        } else {
          const optDm = xaBeX64BuildDataMapLoop(optData, new Map());
          const opr = xaAirCompileFnsLoop(optFns, mergedLbls, optDm, cmod0d, null, sst2);
          const cmodOpt = head(opr);
          const sstOpt0 = tail(opr);
          const sstOpt1 = ((asmNorm === null) ? sstOpt0 : xaStreamAddIr(asmNorm, 4194304n, sstOpt0));
          const sstOpt = ((bridgeIr === null) ? sstOpt1 : xaStreamAddIr(bridgeIr, 4194304n, sstOpt1));
          const ipr = xaAirM4bStage3Compile(userLfuncs, fnLblMap, dataMap, cmodOpt, topFn, sstOpt);
          const modf = head(ipr);
          const sstf = tail(ipr);
          const bcloRefsF = xaAirM4bMergeBclos(bcloRefs, xaAirRtCollectBcloRefs(null, modf));
          const rtdata0 = xaAirM4bRtDataOpts(bcloRefsF, null);
          const rtdata = ((dataNorm === null) ? rtdata0 : xaAppendFast(rtdata0, cons([xaOpId("align8")], dataNorm)));
          const udata = xaBuildUserData(modf);
          return xaStreamFinishElfOpts(sstf, rtdata, udata, 0n, null);
        }
      }
    }
  }
}

/** Handwritten x86-64 leaf stub rt_acr_probe_stub(a: i64 in rdi, b: i64 in rsi) -> (a * 3) + b + 7. */
export function xaAcrP0StubIr(): unknown {
  return reverse(
    xaAsm(
      null,
      label("rt_acr_probe_stub"),
      movRr(0n, 7n),
      addRr(0n, 7n),
      addRr(0n, 7n),
      addRr(0n, 6n),
      addRi(0n, 7n),
      ret()
    )
  );
}

/** Private P0 static .data IR with scalar word, mutable state, data-to-data relocs, and data-to-code reloc. */
export function xaAcrP0DataIr(): unknown {
  return reverse(
    xaAsm(
      null,
      align8(),
      label("acr_probe_magic"),
      quadData(322420463n),
      label("acr_probe_state"),
      quadData(100n),
      label("acr_probe_table"),
      quadLabel("acr_probe_magic"),
      quadLabel("acr_probe_state"),
      quadLabel("rt_acr_probe_stub")
    )
  );
}

/** Trusted bundled Alien-S v2 P0 fixture forms proving live lowering, AIR data, static relocs, and ASM dispatch. */
export function xaAcrP0RtForms(): unknown {
  return [
    [sym("data"), "acr_d_probe_bytes", "raw", [66n, 69n, 65n, 77n, 48n]],
    [
      sym("routine"),
      "rt_acr_probe_helper",
      [[sym("x"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("tbl"), sym("i64"), [sym("sym-addr"), "acr_probe_table"]],
          [sym("magic_p"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tbl")], 0n]],
          [sym("state_p"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tbl")], 8n]],
          [sym("stub_p"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tbl")], 16n]],
          [sym("stub_sym"), sym("i64"), [sym("sym-addr"), "rt_acr_probe_stub"]],
          [sym("magic"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("magic_p")], 0n]],
          [sym("old_s"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("state_p")], 0n]],
          [sym("bp"), sym("i64"), [sym("val->i64"), [sym("data"), "acr_d_probe_bytes"]]],
          [
            sym("b0"),
            sym("i64"),
            [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("bp")], 0n]]
          ],
          [
            sym("b4"),
            sym("i64"),
            [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("bp")], 4n]]
          ]
        ],
        [
          sym("if"),
          [
            sym("or"),
            [sym("!="), sym("magic"), 322420463n],
            [sym("!="), sym("stub_p"), sym("stub_sym")],
            [sym("!="), sym("b0"), 66n],
            [sym("!="), sym("b4"), 48n]
          ],
          [sym("ret"), -1n]
        ],
        [
          sym("store"),
          sym("i64"),
          [sym("i64->ptr"), sym("state_p")],
          0n,
          [sym("+"), sym("old_s"), sym("x")]
        ],
        [
          sym("let"),
          [[sym("stub_res"), sym("i64"), [sym("call"), "rt_acr_probe_stub", sym("x"), sym("old_s")]]],
          [sym("ret"), [sym("+"), [sym("+"), sym("stub_res"), sym("old_s")], sym("x")]]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_probe_entry",
      [[sym("arg"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard"), [sym("entry"), "rt_acr_probe_alias"]],
      [
        sym("let*"),
        [
          [sym("raw_x"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("arg")], 3n]],
          [sym("res"), sym("i64"), [sym("call"), "rt_acr_probe_helper", sym("raw_x")]]
        ],
        [sym("ret"), [sym("i64->val"), [sym("shl"), sym("res"), 3n]]]
      ]
    ],
    [
      sym("routine"),
      "rt_acr_probe_read_state",
      null,
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("sp"), sym("i64"), [sym("sym-addr"), "acr_probe_state"]],
          [sym("v"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sp")], 0n]]
        ],
        [sym("ret"), [sym("i64->val"), [sym("shl"), sym("v"), 3n]]]
      ]
    ]
  ];
}

/** Exact-signature allowlist matching xa-acr-p0-rt-forms. */
export function xaAcrP0ExpectedSigs(): unknown {
  return [
    ["rt_acr_probe_helper", ["i64"], ["i64"]],
    ["rt_acr_probe_entry", ["val"], ["val"]],
    ["rt_acr_probe_read_state", null, ["val"]]
  ];
}

/** Construct the checked P0 synthetic fixture manifest. */
export function xaAcrP0Manifest(): unknown {
  return xaAcrMkManifest("xa_acr_p0_probe", xaAcrP0RtForms(), xaAcrP0ExpectedSigs(), [["acr-probe-step", "rt_acr_probe_entry", 1n], ["acr-probe-state", "rt_acr_probe_read_state", 0n]], xaAcrP0StubIr(), [["rt_acr_probe_stub", ["i64", "i64"], ["i64"]]], xaAcrP0DataIr(), ["acr_probe_magic", "acr_probe_state", "acr_probe_table"], ["acr_probe_magic", "acr_probe_state", "rt_acr_probe_stub"]);
}

/** Synthetic bundled user program calling the bridged native probe routines and asserting exact results. */
export function xaAcrP0UserForms(): unknown {
  return [
    [
      sym("def"),
      sym("acr-probe-step"),
      [sym("x")],
      [
        sym("if"),
        [sym("fx="), sym("x"), -999999999n],
        [sym("acr-probe-step"), sym("x")],
        [sym("error"), "acr-bridge-unlinked"]
      ]
    ],
    [
      sym("def"),
      sym("acr-probe-state"),
      null,
      [sym("if"), [sym("fx="), 1n, 2n], [sym("acr-probe-state")], [sym("error"), "acr-bridge-unlinked"]]
    ],
    [
      sym("def"),
      sym("xa-cli-main"),
      null,
      [sym("!io")],
      [
        sym("let*"),
        [
          [sym("s0"), [sym("acr-probe-state")]],
          [sym("r1"), [sym("acr-probe-step"), 5n]],
          [sym("s1"), [sym("acr-probe-state")]],
          [sym("r2"), [sym("acr-probe-step"), 10n]],
          [sym("s2"), [sym("acr-probe-state")]],
          [sym("clo"), sym("acr-probe-step")],
          [sym("r3"), [sym("funcall"), sym("clo"), 3n]],
          [sym("s3"), [sym("acr-probe-state")]]
        ],
        [
          sym("if"),
          [
            sym("and"),
            [sym("fx="), sym("s0"), 100n],
            [sym("fx="), sym("r1"), 227n],
            [sym("fx="), sym("s1"), 105n],
            [sym("fx="), sym("r2"), 257n],
            [sym("fx="), sym("s2"), 115n],
            [sym("fx="), sym("r3"), 249n],
            [sym("fx="), sym("s3"), 118n]
          ],
          [
            sym("print"),
            [
              sym("cat"),
              "acr-p0-probe ok s0=",
              [sym("str"), sym("s0")],
              " r1=",
              [sym("str"), sym("r1")],
              " s1=",
              [sym("str"), sym("s1")],
              " r2=",
              [sym("str"), sym("r2")],
              " s2=",
              [sym("str"), sym("s2")],
              " r3=",
              [sym("str"), sym("r3")],
              " s3=",
              [sym("str"), sym("s3")]
            ]
          ],
          [
            sym("error"),
            [
              sym("cat"),
              "acr-p0-probe mismatch s0=",
              [sym("str"), sym("s0")],
              " r1=",
              [sym("str"), sym("r1")],
              " s1=",
              [sym("str"), sym("s1")],
              " r2=",
              [sym("str"), sym("r2")],
              " s2=",
              [sym("str"), sym("s2")],
              " r3=",
              [sym("str"), sym("r3")],
              " s3=",
              [sym("str"), sym("s3")]
            ]
          ]
        ]
      ]
    ]
  ];
}

/**
 * Private P0 test entry (reachable only via the optional aggregate compiler):
 * builds and returns the packed ELF64 probe for `--call xa-acr-build-probe --out-elf X`.
 */
/** @caps (!jit !io !try) */
export function xaAcrBuildProbe(): unknown {
  return xaAcrCompileBundle(xaAcrP0UserForms(), xaAcrP0Manifest());
}

/** Assert that a negative manifest validation case fails closed with a message containing expected substring. */
export function xaAcrExpectReject(label: unknown, man: unknown): unknown {
  const r = xaAcrValidateManifest(man);
  if (al_truthy(xaAcrOkP(r))) {
    throw new Error(("acr-manifest-selftest FAILED (unexpectedly accepted): " + label));
  } else {
    return true;
  }
}

/**
 * Run negative manifest validation tests verifying fail-closed rejection of stock overrides,
 * duplicates, signature mismatches, undeclared labels, unresolved relocations, and bad bridges.
 */
export function xaAcrSelftestManifest(): unknown {
  const baseRt = xaAcrP0RtForms();
  const baseSigs = xaAcrP0ExpectedSigs();
  const baseBm = [["acr-probe-step", "rt_acr_probe_entry", 1n], ["acr-probe-state", "rt_acr_probe_read_state", 0n]];
  const baseAsm = xaAcrP0StubIr();
  const baseAroots = xaAcrManAsmRoots(xaAcrP0Manifest());
  const baseData = xaAcrP0DataIr();
  const baseDlbls = ["acr_probe_magic", "acr_probe_state", "acr_probe_table"];
  const baseRelocs = ["acr_probe_magic", "acr_probe_state", "rt_acr_probe_stub"];
  const m1 = xaAcrMkManifest("m1", cons(
    [
      sym("routine"),
      "rt_alloc",
      [[sym("x"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [sym("ret"), sym("x")]
    ],
    baseRt
  ), cons(["rt_alloc", ["i64"], ["i64"]], baseSigs), baseBm, baseAsm, baseAroots, baseData, baseDlbls, baseRelocs);
  const m2 = xaAcrMkManifest("m2", cons(
    [
      sym("routine"),
      "rt_acr_probe_read_state",
      null,
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [sym("ret"), [null]]
    ],
    baseRt
  ), baseSigs, baseBm, baseAsm, baseAroots, baseData, baseDlbls, baseRelocs);
  const m3 = xaAcrMkManifest("m3", baseRt, [
    ["rt_acr_probe_helper", ["val"], ["i64"]],
    ["rt_acr_probe_entry", ["val"], ["val"]],
    ["rt_acr_probe_read_state", null, ["val"]]
  ], baseBm, baseAsm, baseAroots, baseData, baseDlbls, baseRelocs);
  const m4 = xaAcrMkManifest("m4", baseRt, baseSigs, baseBm, baseAsm, baseAroots, reverse(xaAsm(null, label("rt_val_t"), quadData(0n))), ["rt_val_t"], null);
  const m5 = xaAcrMkManifest("m5", baseRt, baseSigs, baseBm, baseAsm, baseAroots, baseData, ["acr_probe_magic", "acr_probe_state"], baseRelocs);
  const m6 = xaAcrMkManifest("m6", baseRt, baseSigs, baseBm, baseAsm, baseAroots, reverse(xaAsm(null, label("acr_bad_tbl"), quadLabel("acr_nonexistent_sym"))), ["acr_bad_tbl"], ["acr_nonexistent_sym"]);
  const m7 = xaAcrMkManifest("m7", baseRt, baseSigs, baseBm, null, baseAroots, baseData, baseDlbls, baseRelocs);
  const m8 = xaAcrMkManifest("m8", baseRt, baseSigs, [["acr-probe-step", "rt_b_null", 1n]], baseAsm, baseAroots, baseData, baseDlbls, baseRelocs);
  const m9 = xaAcrMkManifest("m9", baseRt, baseSigs, baseBm, cons([0n, "_start"], baseAsm), baseAroots, baseData, baseDlbls, baseRelocs);
  const m10 = xaAcrMkManifest("m10", baseRt, baseSigs, baseBm, cons([0n, "acr_probe_state"], baseAsm), baseAroots, baseData, baseDlbls, baseRelocs);
  xaAcrExpectReject("stock-routine-override", m1);
  xaAcrExpectReject("duplicate-routine", m2);
  xaAcrExpectReject("signature-mismatch", m3);
  xaAcrExpectReject("stock-data-collision", m4);
  xaAcrExpectReject("undeclared-data-label", m5);
  xaAcrExpectReject("unresolved-reloc", m6);
  xaAcrExpectReject("missing-asm-root", m7);
  xaAcrExpectReject("bridge-to-stock", m8);
  if ((!(al_equal(tail(xaAcrValidateManifest(m9)), "acr-manifest: reserved ELF label _start")))) {
    throw new Error("acr-manifest-selftest: reserved entry was not rejected");
  }
  if ((!(al_equal(tail(xaAcrValidateManifest(m10)), "acr-manifest: duplicate data label acr_probe_state")))) {
    throw new Error("acr-manifest-selftest: non-root text/data collision was not rejected");
  }
  return "acr-manifest-selftest ok (10/10 rejected)";
}

/** Exercise the same lowered native-call verifier used by the adapter with a wrong-arity fixture. */
/** @caps !try */
export function xaAcrSelftestAsmSignature(): unknown {
  const roots = xaAcrManAsmRoots(xaAcrP0Manifest());
  const body = [
    [
      sym("routine"),
      "rt_acr_bad_arity",
      [[sym("x"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [sym("ret"), [sym("call"), "rt_acr_probe_stub", sym("x")]]
    ]
  ];
  const sigs = xaSbPut("rt_acr_probe_stub", ["i64"], xaAirRtDefaultSigs());
  const fns = xaAirRtLowerRoutines(body, "x86-64", sigs);
  const res = xaTry(
    (() => {
      return xaAcrCheckAsmCalls(fns, roots);
    })
  );
  if ((al_eq(al_at(res, 0n), sym("err")) &&
    al_equal(al_at(res, 1n), "acr-adapter: ASM call signature mismatch: rt_acr_probe_stub"))) {
    return "acr-asm-signature-selftest ok (wrong arity rejected)";
  } else {
    throw new Error(("acr-asm-signature-selftest: unexpected result " + formatSexp(res)));
  }
}

/** True iff an argv-style token list requests the opt-in soft-real-time QoS build (`--acr-rt-qos`). */
export function xaAcrRtQosFlagP(args: unknown): unknown {
  if ((args === null)) {
    return null;
  } else if (al_equal(head(args), "--acr-rt-qos")) {
    return true;
  } else {
    return xaAcrRtQosFlagP(tail(args));
  }
}

/** Remove every `--acr-rt-qos` token so the remaining argv reaches the stock ACR entry unchanged. */
export function xaAcrRtQosStripFlag(args: unknown, acc: unknown): unknown {
  if ((args === null)) {
    return reverse(acc);
  } else if (al_equal(head(args), "--acr-rt-qos")) {
    return xaAcrRtQosStripFlag(tail(args), acc);
  } else {
    return xaAcrRtQosStripFlag(tail(args), cons(head(args), acc));
  }
}

/**
 * Map a stock ACR compile entry onto its `--acr-rt-qos` variant, or nil for any other entry,
 * so a driver that sees the flag swaps exactly one `--call` target and nothing else.
 */
export function xaAcrRtQosEntry(base: unknown): unknown {
  if (al_equal(base, "xa-acr-compile-elf-packed")) {
    return "xa-acr-compile-elf-rt-qos-packed";
  } else if (al_equal(base, "xa-acr-compile-elf-o2-packed")) {
    return "xa-acr-compile-elf-o2-rt-qos-packed";
  } else if (al_equal(base, "xa-acr-compile-elf-coop-packed")) {
    return "xa-acr-compile-elf-coop-rt-qos-packed";
  } else if (al_equal(base, "xa-acr-compile-a64-elf-packed")) {
    return "xa-acr-compile-a64-elf-rt-qos-packed";
  } else if (al_equal(base, "xa-acr-compile-a64-elf-o2-packed")) {
    return "xa-acr-compile-a64-elf-o2-rt-qos-packed";
  } else if (al_equal(base, "xa-acr-compile-a64-elf-coop-packed")) {
    return "xa-acr-compile-a64-elf-coop-rt-qos-packed";
  } else {
    return null;
  }
}

/** Runtime environment knobs read by lib/acr_qos.aln (ignored unless rt-qos is enabled). */
export function xaAcrRtQosEnvKnobs(): unknown {
  return ["ALIEN_ACR_RT_QOS", "ALIEN_ACR_PIN_WORKERS", "ALIEN_ACR_HEAP_QUOTA_KB", "ALIEN_ACR_MBOX_WATERMARK"];
}

/**
 * Linux affinity syscall numbers per target (x86-64 arch/x86/entry/syscalls/syscall_64.tbl,
 * AArch64 include/uapi/asm-generic/unistd.h); -1 for unknown names or targets.
 */
export function xaAcrRtQosSyscallNr(target: unknown, name: unknown): unknown {
  if (al_equal(target, "x86-64")) {
    if (al_equal(name, "sched_setaffinity")) {
      return 203n;
    } else if (al_equal(name, "sched_getaffinity")) {
      return 204n;
    } else if (al_equal(name, "getcpu")) {
      return 309n;
    } else {
      return -1n;
    }
  } else if (al_equal(target, "aarch64")) {
    if (al_equal(name, "sched_setaffinity")) {
      return 122n;
    } else if (al_equal(name, "sched_getaffinity")) {
      return 123n;
    } else if (al_equal(name, "getcpu")) {
      return 168n;
    } else {
      return -1n;
    }
  } else {
    return -1n;
  }
}

/**
 * True iff f is exactly lib/acr_qos.aln's compile-time stamp `(def- qos-build-flag-p () -> bool nil)`;
 * a same-named definition with any other shape (another body, params, or return type) is left alone.
 */
// local
function xaAcrRtQosFlagDefP(f: unknown): unknown {
  return (
    al_equal(f, [sym("def-"), sym("qos-build-flag-p"), null, sym("->"), sym("bool"), null]) ||
    al_equal(f, [sym("defun-local"), sym("qos-build-flag-p"), null, sym("->"), sym("bool"), null])
  );
}

/**
 * True iff f is the module-flattened top-level form of lib/acr_qos.aln's compile-time stamp
 * (produced when Tier-1 macro caching or `--expand-macros` lowers `(module acr_qos ...)` ahead of codegen).
 */
// local
function xaAcrRtQosFlatFlagDefP(f: unknown): unknown {
  return (
    al_equal(f, [sym("defun-local"), sym("acr_qos/qos-build-flag-p"), null, sym("->"), sym("bool"), null]) ||
    al_equal(f, [sym("def-"), sym("acr_qos/qos-build-flag-p"), null, sym("->"), sym("bool"), null])
  );
}

/** Replace the stamp definition inside one module body; returns (cons hit-count new-body). */
// local
function xaAcrRtQosStampBody(body: unknown, acc: unknown, hits: unknown): unknown {
  if ((body === null)) {
    return cons(hits, reverse(acc));
  } else if (al_truthy(xaAcrRtQosFlagDefP(head(body)))) {
    return xaAcrRtQosStampBody(tail(body), cons([head(head(body)), sym("qos-build-flag-p"), null, sym("->"), sym("bool"), true], acc), (hits + 1n));
  } else {
    return xaAcrRtQosStampBody(tail(body), cons(head(body), acc), hits);
  }
}

/** True iff f is the `(module acr_qos ...)` form. */
// local
function xaAcrRtQosModuleP(f: unknown): unknown {
  return (
    pairp(f) &&
    (al_eq(head(f), sym("module")) && (pairp(tail(f)) && al_eq(nth(1n, f), sym("acr_qos"))))
  );
}

/**
 * Walk top-level forms, stamping the flag inside `(module acr_qos ...)` or its flattened top-level lowering;
 * returns (cons hit-count forms).
 */
// local
function xaAcrRtQosStampLoop(forms: unknown, acc: unknown, hits: unknown): unknown {
  if ((forms === null)) {
    return cons(hits, reverse(acc));
  } else {
    const f = head(forms);
    if (al_truthy(xaAcrRtQosModuleP(f))) {
      const r = xaAcrRtQosStampBody(tail(tail(f)), null, 0n);
      return xaAcrRtQosStampLoop(tail(forms), cons(cons(sym("module"), cons(sym("acr_qos"), tail(r))), acc), (hits + head(r)));
    } else if (al_truthy(xaAcrRtQosFlatFlagDefP(f))) {
      return xaAcrRtQosStampLoop(tail(forms), cons([head(f), sym("acr_qos/qos-build-flag-p"), null, sym("->"), sym("bool"), true], acc), (hits + 1n));
    } else {
      return xaAcrRtQosStampLoop(tail(forms), cons(f, acc), hits);
    }
  }
}

/**
 * Stamp `--acr-rt-qos` into user forms: lib/acr_qos.aln's `qos-build-flag-p` becomes t. Programs
 * that do not import acr_qos compile byte-identically to the stock ACR entry.
 */
export function xaAcrRtQosStampForms(forms: unknown): unknown {
  return tail(xaAcrRtQosStampLoop(forms, null, 0n));
}

/** `--acr-rt-qos` variant of xa-acr-compile-elf-packed (x86-64, -O1, preemptive). */
/** @caps (!jit !io !try) */
export function xaAcrCompileElfRtQosPacked(forms: unknown): unknown {
  return xaAcrCompileElfPacked(xaAcrRtQosStampForms(forms));
}

/** `--acr-rt-qos` variant of xa-acr-compile-elf-o2-packed (x86-64, -O2, preemptive). */
/** @caps (!jit !io !try) */
export function xaAcrCompileElfO2RtQosPacked(forms: unknown): unknown {
  return xaAcrCompileElfO2Packed(xaAcrRtQosStampForms(forms));
}

/** `--acr-rt-qos` variant of xa-acr-compile-elf-coop-packed (x86-64, -O1, cooperative). */
/** @caps (!jit !io !try) */
export function xaAcrCompileElfCoopRtQosPacked(forms: unknown): unknown {
  return xaAcrCompileElfCoopPacked(xaAcrRtQosStampForms(forms));
}

/** `--acr-rt-qos` variant of xa-acr-compile-a64-elf-packed (AArch64, -O1, preemptive). */
/** @caps (!jit !io !try) */
export function xaAcrCompileA64ElfRtQosPacked(forms: unknown): unknown {
  return xaAcrCompileA64ElfPacked(xaAcrRtQosStampForms(forms));
}

/** `--acr-rt-qos` variant of xa-acr-compile-a64-elf-o2-packed (AArch64, -O2, preemptive). */
/** @caps (!jit !io !try) */
export function xaAcrCompileA64ElfO2RtQosPacked(forms: unknown): unknown {
  return xaAcrCompileA64ElfO2Packed(xaAcrRtQosStampForms(forms));
}

/** `--acr-rt-qos` variant of xa-acr-compile-a64-elf-coop-packed (AArch64, -O1, cooperative). */
/** @caps (!jit !io !try) */
export function xaAcrCompileA64ElfCoopRtQosPacked(forms: unknown): unknown {
  return xaAcrCompileA64ElfCoopPacked(xaAcrRtQosStampForms(forms));
}

/** Self-test the rt-qos flag parser, entry mapping, verified syscall table, and source stamping. */
export function xaAcrSelftestRtQos(): unknown {
  const argv = ["--call", "x", "--acr-rt-qos", "--strict-types"];
  const stripped = xaAcrRtQosStripFlag(argv, null);
  const forms = [
    [sym("def"), sym("keep"), null, 1n],
    [
      sym("module"),
      sym("acr_qos"),
      [sym("export"), sym("qos-build-flag-p")],
      [sym("def-"), sym("qos-build-flag-p"), null, sym("->"), sym("bool"), null],
      [sym("def"), sym("other"), null, 2n]
    ],
    [
      sym("module"),
      sym("other_mod"),
      [sym("def-"), sym("qos-build-flag-p"), null, sym("->"), sym("bool"), null]
    ],
    [
      sym("module"),
      sym("acr_qos"),
      [sym("def-"), sym("qos-build-flag-p"), null, sym("->"), sym("bool"), [sym("user-hook")]]
    ],
    [sym("defun-local"), sym("acr_qos/qos-build-flag-p"), null, sym("->"), sym("bool"), null],
    [sym("defun-local"), sym("other_mod/qos-build-flag-p"), null, sym("->"), sym("bool"), null],
    [
      sym("defun-local"),
      sym("acr_qos/qos-build-flag-p"),
      null,
      sym("->"),
      sym("bool"),
      [sym("user-hook")]
    ]
  ];
  const res = xaAcrRtQosStampLoop(forms, null, 0n);
  const out = tail(res);
  const qmod = nth(1n, out);
  if ((!al_truthy(xaAcrRtQosFlagP(argv)))) {
    throw new Error("acr-rt-qos-selftest: flag not detected");
  } else if (al_truthy(xaAcrRtQosFlagP(stripped))) {
    throw new Error("acr-rt-qos-selftest: flag not stripped");
  } else if ((!(al_equal(stripped, ["--call", "x", "--strict-types"])))) {
    throw new Error("acr-rt-qos-selftest: strip reordered argv");
  } else if ((!(al_equal(xaAcrRtQosEntry("xa-acr-compile-a64-elf-o2-packed"), "xa-acr-compile-a64-elf-o2-rt-qos-packed")))) {
    throw new Error("acr-rt-qos-selftest: entry mapping");
  } else if ((!(xaAcrRtQosEntry("xa-compile-air-m4b-elf-packed") === null))) {
    throw new Error("acr-rt-qos-selftest: stock entry mapped");
  } else if ((!((xaAcrRtQosSyscallNr("x86-64", "sched_setaffinity") === 203n) &&
    (xaAcrRtQosSyscallNr("x86-64", "sched_getaffinity") === 204n) &&
    (xaAcrRtQosSyscallNr("x86-64", "getcpu") === 309n) &&
    (xaAcrRtQosSyscallNr("aarch64", "sched_setaffinity") === 122n) &&
    (xaAcrRtQosSyscallNr("aarch64", "sched_getaffinity") === 123n) &&
    (xaAcrRtQosSyscallNr("aarch64", "getcpu") === 168n) &&
    (xaAcrRtQosSyscallNr("riscv64", "getcpu") === -1n)))) {
    throw new Error("acr-rt-qos-selftest: syscall table");
  } else if ((!(head(res) === 2n))) {
    throw new Error("acr-rt-qos-selftest: stamp count");
  } else if ((!(al_equal(nth(0n, out), [sym("def"), sym("keep"), null, 1n])))) {
    throw new Error("acr-rt-qos-selftest: unrelated form changed");
  } else if ((!(al_equal(nth(3n, qmod), [sym("def-"), sym("qos-build-flag-p"), null, sym("->"), sym("bool"), true])))) {
    throw new Error("acr-rt-qos-selftest: flag not stamped");
  } else if ((!(al_equal(nth(2n, out), [
    sym("module"),
    sym("other_mod"),
    [sym("def-"), sym("qos-build-flag-p"), null, sym("->"), sym("bool"), null]
  ])))) {
    throw new Error("acr-rt-qos-selftest: foreign module stamped");
  } else if ((!(al_equal(nth(3n, out), [
    sym("module"),
    sym("acr_qos"),
    [sym("def-"), sym("qos-build-flag-p"), null, sym("->"), sym("bool"), [sym("user-hook")]]
  ])))) {
    throw new Error("acr-rt-qos-selftest: non-canonical stamp definition rewritten");
  } else if ((!(al_equal(nth(4n, out), [sym("defun-local"), sym("acr_qos/qos-build-flag-p"), null, sym("->"), sym("bool"), true])))) {
    throw new Error("acr-rt-qos-selftest: flattened macro-cached flag not stamped");
  } else if ((!(al_equal(nth(5n, out), [sym("defun-local"), sym("other_mod/qos-build-flag-p"), null, sym("->"), sym("bool"), null])))) {
    throw new Error("acr-rt-qos-selftest: foreign flattened flag stamped");
  } else if ((!(al_equal(nth(6n, out), [
    sym("defun-local"),
    sym("acr_qos/qos-build-flag-p"),
    null,
    sym("->"),
    sym("bool"),
    [sym("user-hook")]
  ])))) {
    throw new Error("acr-rt-qos-selftest: non-canonical flattened stamp rewritten");
  } else {
    return "acr-rt-qos-selftest ok (flag, entries, syscalls 203/204/309 + 122/123/168, stamp)";
  }
}

/** Register the 7 __acr_b_* actor closure labels in fn-lbl-map for backend compile-fn selftests. */
// local
function xaAcrStAddAcrBclos(fm: unknown): unknown {
  const __th_1 = fm;
  const __th_2 = xaSbPut("__acr_b_self", ["rt_acr_self", "rt_acr_clo_self", 0n], __th_1);
  const __th_3 = xaSbPut("__acr_b_spawn", ["rt_acr_spawn", "rt_acr_clo_spawn", 2n], __th_2);
  const __th_4 = xaSbPut("__acr_b_send", ["rt_acr_send", "rt_acr_clo_send", 2n], __th_3);
  const __th_5 = xaSbPut("__acr_b_recv", ["rt_acr_recv", "rt_acr_clo_recv", 0n], __th_4);
  const __th_6 = xaSbPut("__acr_b_recv_timeout", ["rt_acr_recv_timeout", "rt_acr_clo_recv_timeout", 1n], __th_5);
  const __th_7 = xaSbPut("__acr_b_recv_mbox_raw", ["rt_acr_recv_mbox_raw", "rt_acr_clo_recv_mbox_raw", 1n], __th_6);
  const __th_8 = xaSbPut("__acr_b_monitor", ["rt_acr_monitor", "rt_acr_clo_monitor", 1n], __th_7);
  const __th_9 = xaSbPut("__acr_b_future", ["rt_acr_future", "rt_acr_clo_future", 1n], __th_8);
  const __th_10 = xaSbPut("__acr_b_force", ["rt_acr_force", "rt_acr_clo_force", 1n], __th_9);
  const __th_11 = xaSbPut("__acr_b_pmap", ["rt_acr_pmap", "rt_acr_clo_pmap", 2n], __th_10);
  const __th_12 = xaSbPut("__acr_b_pmap_vec", ["rt_acr_pmap_vec", "rt_acr_clo_pmap_vec", 2n], __th_11);
  const __th_13 = xaSbPut("__acr_b_pfold", ["rt_acr_pfold", "rt_acr_clo_pfold", 4n], __th_12);
  const __th_14 = xaSbPut("__acr_b_par_run", ["rt_acr_par_run", "rt_acr_clo_par_run", 1n], __th_13);
  const __th_15 = xaSbPut("__acr_b_node_listen", ["rt_acr_node_listen", "rt_acr_clo_node_listen", 2n], __th_14);
  return xaSbPut("__acr_b_node_connect", ["rt_acr_node_connect", "rt_acr_clo_node_connect", 3n], __th_15);
}

/** Run Stage 1 + xa-acr-audit-and-rewrite-mod on forms and assert that acr-pass fails closed. */
// local
/** @caps (!jit !io !try) */
function xaAcrStExpectAuditErr(label: unknown, forms: unknown): unknown {
  const s1 = xaAirM4bStage1User(forms, "all", true, null, null);
  const r = xaTry(
    (() => {
      return xaAcrAuditAndRewriteMod(nth(4n, s1), nth(2n, s1), nth(6n, s1), true);
    })
  );
  if ((al_eq(al_at(r, 0n), sym("err")) && al_truthy(xaAcrPStartsWithP(al_at(r, 1n), "acr-pass:")))) {
    return true;
  } else {
    throw new Error(("acr-pass-selftest FAILED (expected acr-pass reject for " + (label + ("): " + formatSexp(r)))));
  }
}

/**
 * Assert that xa-try result r is an acr-pass error whose message contains needle, so each hook-stub case is
 * rejected for its own reason rather than by an earlier, unrelated check.
 */
// local
function xaAcrStExpectMsg(label: unknown, r: unknown, needle: unknown): unknown {
  if ((al_eq(al_at(r, 0n), sym("err")) &&
    al_truthy(xaAcrPStartsWithP(al_at(r, 1n), "acr-pass:")) &&
    (stringFind(al_at(r, 1n), needle, 0n) >= 0n))) {
    return true;
  } else {
    throw new Error(("acr-pass-selftest FAILED (expected acr-pass reject containing \"" + needle + "\" for " + label + "): " + formatSexp(r)));
  }
}

/**
 * Run Stage 1 (o2-p selects -O2) + xa-acr-audit-and-rewrite-mod on forms and assert an acr-pass reject naming
 * needle.
 */
// local
/** @caps (!jit !io !try) */
function xaAcrStExpectAuditMsg(label: unknown, forms: unknown, o2P: unknown, needle: unknown): unknown {
  const s1 = xaAirM4bStage1User(forms, "all", true, null, o2P);
  const r = xaTry(
    (() => {
      return xaAcrAuditAndRewriteMod(nth(4n, s1), nth(2n, s1), nth(6n, s1), true);
    })
  );
  return xaAcrStExpectMsg(label, r, needle);
}

/**
 * Append a synthetic one-block caller fname (val parameter p, return list rets, instructions insts, terminator
 * term) to the Stage 1 module of forms and assert that acr-pass rejects its hook call site naming needle.
 */
// local
/** @caps (!jit !io !try) */
function xaAcrStExpectSiteMsg(label: unknown, forms: unknown, fname: unknown, rets: unknown, insts: unknown, term: unknown, needle: unknown): unknown {
  const s1 = xaAirM4bStage1User(forms, "all", true, null, null);
  const lmod = nth(4n, s1);
  const badFn = xaAirOptRebuildFn(
    xaAirMkFn(fname, [["p", "val", null]], rets, 0n, 0n, null, null, null, null, null),
    xaAirListToVec([xaAirMkBlk(0n, "entry", [["p", "val", null]], xaAirListToVec(insts), term, null)])
  );
  const mut = xaAirMkMod(
    xaAirModName(lmod),
    xaAirModData(lmod),
    cons(badFn, xaAirModFuncs(lmod)),
    xaAirModAttrs(lmod)
  );
  const r = xaTry(
    (() => {
      return xaAcrAuditAndRewriteMod(mut, nth(2n, s1), nth(6n, s1), true);
    })
  );
  return xaAcrStExpectMsg(label, r, needle);
}

/** Return t iff attribute list attrs carries (cap c), or (caps c) when c is a capability bitmask. */
// local
function xaAcrStAttrsCapP(attrs: unknown, c: unknown): unknown {
  if ((attrs === null)) {
    return null;
  } else if ((stringp(c) &&
    pairp(head(attrs)) &&
    al_equal(al_str(head(head(attrs))), "cap") &&
    pairp(tail(head(attrs))) &&
    al_equal(al_str(nth(1n, head(attrs))), c))) {
    return true;
  } else if ((numberp(c) &&
    pairp(head(attrs)) &&
    al_equal(al_str(head(head(attrs))), "caps") &&
    pairp(tail(head(attrs))) &&
    al_equal(nth(1n, head(attrs)), c))) {
    return true;
  } else {
    return xaAcrStAttrsCapP(tail(attrs), c);
  }
}

/**
 * Count call.rt instructions to rt-name in insts[i..n) that lack (cap c), plus those that carry it, as
 * (cons missing present).
 */
// local
function xaAcrStCapInsts(insts: unknown, i: unknown, n: unknown, rtName: unknown, c: unknown, miss: unknown, pres: unknown): unknown {
  if ((i >= n)) {
    return cons(miss, pres);
  } else {
    const ins = xaAirVInstAt(insts, i);
    if ((al_equal(al_str(xaAirInstOp(ins)), "call.rt") &&
      al_equal(xaAirVCalleeName(xaAirInstArgs(ins)), rtName))) {
      if (al_truthy(xaAcrStAttrsCapP(xaAirInstAttrs(ins), c))) {
        return xaAcrStCapInsts(insts, al_wrap((i + 1n)), n, rtName, c, miss, al_wrap((pres + 1n)));
      } else {
        return xaAcrStCapInsts(insts, al_wrap((i + 1n)), n, rtName, c, al_wrap((miss + 1n)), pres);
      }
    } else {
      return xaAcrStCapInsts(insts, al_wrap((i + 1n)), n, rtName, c, miss, pres);
    }
  }
}

/** Count rewritten hook call.rt/tailcall.rt sites to rt-name across blocks[b..nb) as (cons missing-cap present). */
// local
function xaAcrStCapBlks(blks: unknown, b: unknown, nb: unknown, rtName: unknown, c: unknown, acc: unknown): unknown {
  if ((b >= nb)) {
    return acc;
  } else {
    const blk = xaAirVBlkAt(blks, b);
    const insts = xaAirBlkInsts(blk);
    const r = xaAcrStCapInsts(insts, 0n, xaAirVNinsts(insts), rtName, c, head(acc), tail(acc));
    const tm = xaAirBlkTerm(blk);
    const tailP = (
      al_bool((!(tm === null))) &&
      (
        al_equal(al_str(xaAirTermOp(tm)), "tailcall.rt") &&
        al_equal(xaAirVCalleeName(xaAirTermArgs(tm)), rtName)
      )
    );
    const r2 = ((!al_truthy(tailP)) ? r : (al_truthy(xaAcrStAttrsCapP(xaAirTermAttrs(tm), c)) ? cons(head(r), al_wrap((tail(r) + 1n))) : cons(al_wrap((head(r) + 1n)), tail(r))));
    return xaAcrStCapBlks(blks, al_wrap((b + 1n)), nb, rtName, c, r2);
  }
}

/** Assert that every rewritten site of rt-name across fns carries (cap c) and that at least one site exists. */
// local
function xaAcrStAssertHookCap(fns: unknown, rtName: unknown, c: unknown, acc: unknown): unknown {
  if ((fns === null)) {
    if (((head(acc) === 0n) && (tail(acc) > 0n))) {
      return true;
    } else {
      throw new Error(("acr-pass-selftest FAILED: hook sites of " + rtName + " missing (cap " + al_str(c) + "): " + formatSexp(acc)));
    }
  } else {
    const blks = xaAirFnBlocks(head(fns));
    return xaAcrStAssertHookCap(tail(fns), rtName, c, xaAcrStCapBlks(blks, 0n, xaAirVNblks(blks), rtName, c, acc));
  }
}

/** Run xa-acr-verify-post-ra-cfg-norm with explicit TC-addressing mode r15-p and assert acr-cfg fails closed. */
// local
/** @caps !try */
function xaAcrStExpectCfgErrMode(label: unknown, fnName: unknown, ir: unknown, r15P: unknown): unknown {
  const r = xaTry(
    (() => {
      return xaAcrVerifyPostRaCfgNorm(fnName, xaNormInsts(ir), null, r15P);
    })
  );
  if ((al_eq(al_at(r, 0n), sym("err")) && al_truthy(xaAcrPStartsWithP(al_at(r, 1n), "acr-cfg:")))) {
    return true;
  } else {
    throw new Error(("acr-pass-selftest FAILED (expected acr-cfg reject for " + (label + ("): " + formatSexp(r)))));
  }
}

/** Run xa-acr-verify-post-ra-cfg on a mutant IR list and assert that acr-cfg fails closed. */
// local
/** @caps !try */
function xaAcrStExpectCfgErr(label: unknown, fnName: unknown, ir: unknown): unknown {
  return xaAcrStExpectCfgErrJt(label, fnName, ir, null);
}

/** Run xa-acr-verify-post-ra-cfg-opts with jump-table map jm on a mutant IR list and assert that acr-cfg fails closed. */
// local
/** @caps !try */
function xaAcrStExpectCfgErrJt(label: unknown, fnName: unknown, ir: unknown, jm: unknown): unknown {
  const r = xaTry(
    (() => {
      return xaAcrVerifyPostRaCfgOpts(fnName, ir, jm);
    })
  );
  if ((al_eq(al_at(r, 0n), sym("err")) && al_truthy(xaAcrPStartsWithP(al_at(r, 1n), "acr-cfg:")))) {
    return true;
  } else {
    throw new Error(("acr-pass-selftest FAILED (expected acr-cfg reject for " + (label + ("): " + formatSexp(r)))));
  }
}

/** Collect call.rt/tailcall.rt and h.clo.new target names across one block's instructions. */
// local
function xaAcrStScanInsts(insts: unknown, i: unknown, n: unknown, rtM: unknown, cloM: unknown): unknown {
  if ((i >= n)) {
    return cons(rtM, cloM);
  } else {
    const ins = xaAirVInstAt(insts, i);
    const op = al_str(xaAirInstOp(ins));
    const tgt = xaAirVCalleeName(xaAirInstArgs(ins));
    if (al_equal(op, "call.rt")) {
      return xaAcrStScanInsts(insts, al_wrap((i + 1n)), n, xaSbPut(tgt, true, rtM), cloM);
    } else if (al_equal(op, "h.clo.new")) {
      return xaAcrStScanInsts(insts, al_wrap((i + 1n)), n, rtM, xaSbPut(tgt, true, cloM));
    } else {
      return xaAcrStScanInsts(insts, al_wrap((i + 1n)), n, rtM, cloM);
    }
  }
}

/** Collect call.rt/tailcall.rt and h.clo.new target names across all blocks of a function. */
// local
function xaAcrStScanBlks(blks: unknown, i: unknown, nb: unknown, rtM: unknown, cloM: unknown): unknown {
  if ((i >= nb)) {
    return cons(rtM, cloM);
  } else {
    const blk = xaAirVBlkAt(blks, i);
    const insts = xaAirBlkInsts(blk);
    const r0 = xaAcrStScanInsts(insts, 0n, xaAirVNinsts(insts), rtM, cloM);
    const tm = xaAirBlkTerm(blk);
    const rt1 = (
      ((!(tm === null)) && al_equal(al_str(xaAirTermOp(tm)), "tailcall.rt"))
        ? xaSbPut(xaAirVCalleeName(xaAirTermArgs(tm)), true, head(r0))
        : head(r0)
    );
    return xaAcrStScanBlks(blks, al_wrap((i + 1n)), nb, rt1, tail(r0));
  }
}

/** Collect all call.rt/tailcall.rt and h.clo.new target names across an AIR-L module. */
// local
function xaAcrStScanMod(fns: unknown, rtM: unknown, cloM: unknown): unknown {
  if ((fns === null)) {
    return cons(rtM, cloM);
  } else {
    const blks = xaAirFnBlocks(head(fns));
    const r = xaAcrStScanBlks(blks, 0n, xaAirVNblks(blks), rtM, cloM);
    return xaAcrStScanMod(tail(fns), head(r), tail(r));
  }
}

/**
 * Compile every AIR-L function via xa-be-x64-compile-fn, apply the production peephole (xa-peephole-o2 when o2-p,
 * else the module's tier) and verify its post-RA machine CFG with its exact jump tables, as
 * xa-acr-c-compile-user-fns does.
 */
// local
function xaAcrStCompileAndVerify(fns: unknown, fnLblMap: unknown, dataMap: unknown, cmod: unknown, o2P: unknown, cnt: unknown, maxNp: unknown): unknown {
  if ((fns === null)) {
    return cons(cnt, maxNp);
  } else {
    const fn = head(fns);
    const fname = xaAirFnName(fn);
    const oldData = xaCmodXcmdata(cmod);
    const cr = xaBeX64CompileFn(fn, fnLblMap, dataMap, cmod, null);
    if (al_truthy(xaAirErrP(cr))) {
      throw new Error(xaCat4("acr-pass-selftest: x64 compile failed for ", fname, ": ", tail(cr)));
    } else {
      const ir0 = nth(0n, tail(cr));
      const ncmod = nth(1n, tail(cr));
      const ir = (al_truthy(o2P) ? xaPeepholeO2(ir0) : xaPeepholeForMod(ir0, ncmod));
      const jtblMap = xaAcrExtractJtbls(xaCmodXcmdata(ncmod), oldData, null, new Map());
      const vr = xaAcrVerifyPostRaCfgOpts(fname, ir, jtblMap);
      if (((head(vr) === null) || (tail(vr) <= 0n))) {
        throw new Error(("acr-pass-selftest: bad CFG verifier result for " + fname));
      } else {
        return xaAcrStCompileAndVerify(tail(fns), fnLblMap, dataMap, ncmod, o2P, al_wrap((cnt + 1n)), ((tail(vr) > maxNp) ? tail(vr) : maxNp));
      }
    }
  }
}

/** Assert that condition cond-p holds, otherwise abort selftest with msg. */
// local
function xaAcrStAssert(condP: unknown, msg: unknown): unknown {
  if (al_truthy(condP)) {
    return true;
  } else {
    throw new Error(("acr-pass-selftest FAILED: " + msg));
  }
}

/**
 * Cons n trivial filler definitions (st-fill-<i>) onto acc, so a selftest module reaches the parallel size of the
 * fused front half.
 */
// local
function xaAcrStFillForms(i: unknown, n: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return acc;
  } else {
    return xaAcrStFillForms(al_wrap((i + 1n)), n, cons(
      [
        sym("def"),
        stringToSymbol(("st-fill-" + numberToString(i))),
        [sym("x")],
        [sym("fx+"), sym("x"), i]
      ],
      acc
    ));
  }
}

/** Prepare forms as xa-acr-front does, then run the fused fast path (fast-p) or the canonical front half on them. */
// local
/** @caps (!jit !io !try) */
function xaAcrStFrontRun(forms: unknown, o2P: unknown, fastP: unknown): unknown {
  const cmod0 = xaAirPrepCmodOpts(forms, "all", true, null, true, o2P, null, null, true);
  const topFn = xaAirPickTopFn(xaCmodXcmfuns(cmod0), 0n);
  const lm = xaAirBuildFnLblMap(cmod0, topFn);
  if (al_truthy(fastP)) {
    return xaAcrFrFast(cmod0, topFn, lm, true, "acr-st: jit");
  } else {
    return xaAcrFrSeq(cmod0, topFn, lm, true, true, "acr-st: jit");
  }
}

/**
 * Assert that the fused fast path returns exactly the canonical front half (-O1 and -O2) on a parallel-size module
 * with a hook stub, and that a malformed stub there fails the fast path and draws the canonical rejection.
 */
// local
/** @caps (!jit !io !try) */
function xaAcrStFrontFastPath(): unknown {
  const good = xaAcrStFillForms(0n, 180n, [
    [
      sym("def"),
      sym("__acr_rt_link"),
      [sym("p")],
      [sym("!actors")],
      [sym("let"), [[sym("s"), [sym("self")]]], [sym("eq"), sym("p"), sym("s")]]
    ],
    [sym("def"), sym("do-link"), [sym("p")], [sym("!actors")], [sym("__acr_rt_link"), sym("p")]]
  ]);
  const bad = xaAcrStFillForms(0n, 180n, [
    [sym("def"), sym("__acr_rt_link"), [sym("p")], [sym("eq"), sym("p"), sym("p")]],
    [sym("def"), sym("do-link"), [sym("p")], [sym("!actors")], [sym("__acr_rt_link"), sym("p")]]
  ]);
  const fastBad = xaTry(
    (() => {
      return xaAcrStFrontRun(bad, null, true);
    })
  );
  const frontBad = xaTry(
    (() => {
      return xaAcrFront(bad, null, true, "acr-st: jit");
    })
  );
  xaAcrStAssert(al_equal(xaAcrStFrontRun(good, null, true), xaAcrStFrontRun(good, null, null)), "fused front half differs from the canonical front half (-O1)");
  xaAcrStAssert(al_equal(xaAcrStFrontRun(good, true, true), xaAcrStFrontRun(good, true, null)), "fused front half differs from the canonical front half (-O2)");
  xaAcrStAssert(al_eq(al_at(fastBad, 0n), sym("err")), "fused front half accepted a malformed hook stub");
  return xaAcrStExpectMsg("front-fast-path-bad-stub", frontBad, "must declare !actors");
}

/** Check that no stock actor rt_clo_* label remains in bclo-refs. */
// local
function xaAcrStNoStockActorBclos(refs: unknown): unknown {
  if ((refs === null)) {
    return true;
  } else if (al_truthy(xaAcrPActorStockCloP(head(refs)))) {
    return null;
  } else {
    return xaAcrStNoStockActorBclos(tail(refs));
  }
}

/** Reject malformed Wave 6.5 hooks before their calls become privileged runtime calls. */
// local
/** @caps (!jit !io !try) */
function xaAcrStEndpointSignalHooks(): unknown {
  xaAcrStExpectAuditMsg("signal-arm-no-io", [
    [sym("def"), sym("__acr_rt_signal_arm"), null, null],
    [sym("def"), sym("f"), null, [sym("__acr_rt_signal_arm")]]
  ], null, "must declare !io");
  xaAcrStExpectAuditMsg("signal-wait-no-timeout-argument", [
    [
      sym("def"),
      sym("__acr_rt_signal_wait"),
      null,
      sym("!io"),
      [sym("let"), [[sym("_t"), [sym("sys-time-ns")]]], null]
    ],
    [sym("def"), sym("f"), null, sym("!io"), [sym("__acr_rt_signal_wait")]]
  ], null, "takes 0 parameter(s), expected 1");
  return xaAcrStExpectAuditMsg("peer-address-first-class-stub", [
    [
      sym("def"),
      sym("__acr_rt_tcp_peer_addr"),
      [sym("fd")],
      sym("!io"),
      [sym("let"), [[sym("_t"), [sym("sys-time-ns")]]], [sym("if"), [sym("eq"), sym("fd"), 0n], null, ""]]
    ],
    [
      sym("def"),
      sym("f"),
      null,
      [sym("!io"), sym("!dyn")],
      [sym("let"), [[sym("g"), sym("__acr_rt_tcp_peer_addr")]], [sym("funcall"), sym("g"), 0n]]
    ]
  ], null, "first-class value");
}

/** Check feature gating, hook rewrites and forbidden runtime references in audit order. */
// local
/** @caps (!jit !io !try) */
function xaAcrStAuditCases(): unknown {
  xaAcrStExpectAuditErr("mmap-file", [[sym("def"), sym("f"), null, [sym("!fs-ro")], [sym("mmap-file"), "/tmp/x"]]]);
  xaAcrStExpectAuditErr("xa-jit-call", [
    [
      sym("def"),
      sym("f"),
      null,
      [sym("!jit"), sym("!io"), sym("!try")],
      [
        sym("xa-jit-call"),
        [sym("quote"), [[sym("def"), sym("g"), null, 1n]]],
        [sym("quote"), sym("g")],
        null
      ]
    ]
  ]);
  xaAcrStExpectAuditErr("hclo-mmap-file", [
    [
      sym("def"),
      sym("f"),
      null,
      [sym("!fs-ro"), sym("!dyn")],
      [sym("let"), [[sym("g"), sym("mmap-file")]], sym("g")]
    ]
  ]);
  xaAcrStEndpointSignalHooks();
  {
    const nlForms = [[sym("def"), sym("f"), null, [sym("!net"), sym("!actors")], [sym("node-listen"), 1n, 9000n]]];
    const nlS1 = xaAirM4bStage1User(nlForms, "all", true, null, null);
    const nlR = xaTry(
      (() => {
        return xaAcrAuditAndRewriteMod(nth(4n, nlS1), nth(2n, nlS1), nth(6n, nlS1), true);
      })
    );
    xaAcrStAssert(al_eq(al_at(nlR, 0n), sym("ok")), "node-listen should be accepted by acr-pass now");
  }
  xaAcrStExpectAuditMsg("hook-stub-no-cap", [
    [sym("def"), sym("__acr_rt_link"), [sym("p")], [sym("eq"), sym("p"), sym("p")]],
    [sym("def"), sym("f"), [sym("p")], [sym("__acr_rt_link"), sym("p")]]
  ], null, "must declare !actors");
  xaAcrStExpectAuditMsg("hook-stub-first-class", [
    [
      sym("def"),
      sym("__acr_rt_trap_exit"),
      [sym("flag")],
      [sym("!actors")],
      [sym("let"), [[sym("s"), [sym("self")]]], [sym("if"), sym("flag"), true, null]]
    ],
    [
      sym("def"),
      sym("f"),
      null,
      [sym("!actors"), sym("!dyn")],
      [sym("let"), [[sym("g"), sym("__acr_rt_trap_exit")]], [sym("funcall"), sym("g"), true]]
    ]
  ], null, "first-class value");
  xaAcrStExpectAuditMsg("hook-stub-wrong-arity", [
    [
      sym("def"),
      sym("__acr_rt_exit_signal"),
      [sym("p")],
      [sym("!actors")],
      [sym("let"), [[sym("s"), [sym("self")]]], [sym("eq"), sym("p"), sym("s")]]
    ],
    [sym("def"), sym("f"), [sym("p")], [sym("!actors")], [sym("__acr_rt_exit_signal"), sym("p")]]
  ], null, "takes 1 parameter(s), expected 2");
  xaAcrStExpectAuditMsg("hook-stub-extra-arity", [
    [
      sym("def"),
      sym("__acr_rt_tcp_close"),
      [sym("fd"), sym("x")],
      sym("!io"),
      [
        sym("let"),
        [[sym("_t"), [sym("sys-time-ns")]]],
        [sym("if"), [sym("fx="), sym("_t"), 0n], null, [sym("eq"), sym("fd"), sym("x")]]
      ]
    ],
    [sym("def"), sym("f"), [sym("fd")], sym("!io"), [sym("__acr_rt_tcp_close"), sym("fd"), sym("fd")]]
  ], null, "takes 2 parameter(s), expected 1");
  xaAcrStExpectAuditMsg("hook-stub-f64-o1", [
    [
      sym("def-"),
      sym("__acr_rt_trap_exit"),
      [[sym("x"), sym("f64")]],
      sym("->"),
      sym("f64"),
      [sym("!actors")],
      [sym("let"), [[sym("s"), [sym("self")]]], [sym("+"), sym("x"), 1.0]]
    ],
    [
      sym("def"),
      sym("f"),
      null,
      [sym("!actors")],
      [sym("list"), "got", [sym("__acr_rt_trap_exit"), 3.14]]
    ]
  ], null, "hook stub __acr_rt_trap_exit");
  xaAcrStExpectAuditMsg("hook-stub-f64-o2", [
    [
      sym("def-"),
      sym("__acr_rt_trap_exit"),
      [[sym("x"), sym("f64")]],
      sym("->"),
      sym("f64"),
      [sym("!actors")],
      [sym("let"), [[sym("s"), [sym("self")]]], [sym("+"), sym("x"), 1.0]]
    ],
    [
      sym("def"),
      sym("f"),
      null,
      [sym("!actors")],
      [sym("list"), "got", [sym("__acr_rt_trap_exit"), 3.14]]
    ]
  ], true, "hook stub __acr_rt_trap_exit");
  {
    const linkForms = [
      [
        sym("def"),
        sym("__acr_rt_link"),
        [sym("p")],
        [sym("!actors")],
        [sym("let"), [[sym("s"), [sym("self")]]], [sym("eq"), sym("p"), sym("s")]]
      ],
      [sym("def"), sym("do-link"), [sym("p")], [sym("!actors")], [sym("__acr_rt_link"), sym("p")]]
    ];
    xaAcrStExpectSiteMsg("hook-site-tailcall-arity", linkForms, "bad_site_arity", ["val"], null, xaAirMkTerm(
      "tailcall",
      [[sym("imm-sym"), "__acr_rt_link"], [sym("var"), "p"], [sym("var"), "p"]],
      null,
      null
    ), "called with 2 argument(s)");
    xaAcrStExpectSiteMsg("hook-site-call-arity", linkForms, "bad_site_call0", ["val"], [xaAirMkInst([["r", "val"]], "call", [[sym("imm-sym"), "__acr_rt_link"]], null, null, null)], xaAirMkTerm("ret", [[sym("var"), "r"]], null, null), "called with 0 argument(s)");
    xaAcrStExpectSiteMsg("hook-site-raw-i64-arg", linkForms, "bad_site_i64", ["val"], null, xaAirMkTerm("tailcall.u", [[sym("imm-sym"), "__acr_rt_link"], [sym("imm-i"), 5n]], null, null), "non-val argument");
    xaAcrStExpectSiteMsg("hook-site-f64-dst", linkForms, "bad_site_f64", ["val"], [
      xaAirMkInst(
        [["r", "f64"]],
        "call.u",
        [[sym("imm-sym"), "__acr_rt_link"], [sym("var"), "p"]],
        null,
        null,
        null
      )
    ], xaAirMkTerm("ret", [[sym("var"), "p"]], null, null), "result is not a single val");
    xaAcrStExpectSiteMsg("hook-site-f64-tail", linkForms, "bad_site_f64_tail", ["f64"], null, xaAirMkTerm("tailcall", [[sym("imm-sym"), "__acr_rt_link"], [sym("var"), "p"]], null, null), "result is not a single val");
  }
  {
    const sH = xaAirM4bStage1User(
      [
        [
          sym("def"),
          sym("evil__acr_rt_exit_signal"),
          [sym("p"), sym("r")],
          sym("!io"),
          [
            sym("let"),
            [[sym("_t"), [sym("sys-time-ns")]]],
            [sym("if"), [sym("fx="), sym("_t"), 0n], sym("r"), sym("p")]
          ]
        ],
        [
          sym("def"),
          sym("pure-kill"),
          [sym("p")],
          sym("!io"),
          [sym("evil__acr_rt_exit_signal"), sym("p"), [sym("quote"), sym("kill")]]
        ],
        [
          sym("def"),
          sym("__acr_rt_epoll_wait_fd"),
          [sym("fd"), sym("ev"), sym("tmo")],
          sym("!io"),
          [
            sym("let"),
            [[sym("_t"), [sym("sys-time-ns")]]],
            [sym("if"), [sym("fx="), sym("_t"), 0n], null, sym("fd")]
          ]
        ],
        [
          sym("def"),
          sym("raw-wait"),
          [sym("fd")],
          sym("!io"),
          [sym("__acr_rt_epoll_wait_fd"), sym("fd"), 1n, 0n]
        ],
        [
          sym("def"),
          sym("__acr_rt_unlink"),
          [sym("p")],
          [sym("!actors")],
          [sym("let"), [[sym("s"), [sym("self")]]], [sym("eq"), sym("p"), sym("s")]]
        ],
        [sym("def"), sym("do-unlink"), [sym("p")], [sym("!actors")], [sym("__acr_rt_unlink"), sym("p")]]
      ],
      "all",
      true,
      null,
      null
    );
    const hR = xaAcrAuditAndRewriteMod(nth(4n, sH), nth(2n, sH), nth(6n, sH), null);
    const hFns = xaAirModFuncs(nth(0n, hR));
    const hRt = head(xaAcrStScanMod(hFns, new Map(), new Map()));
    const sA = xaAirM4bStage1User(
      [
        [
          sym("def"),
          sym("__acr_rt_exit_signal"),
          [sym("p"), sym("r")],
          [sym("!actors")],
          [
            sym("let"),
            [[sym("s"), [sym("self")]]],
            [sym("if"), [sym("eq"), sym("p"), sym("s")], sym("r"), true]
          ]
        ],
        [
          sym("def"),
          sym("do-exit"),
          [sym("p"), sym("r")],
          [sym("!actors")],
          [
            sym("let"),
            [[sym("x"), [sym("__acr_rt_exit_signal"), sym("p"), sym("r")]]],
            [sym("if"), sym("x"), 1n, 0n]
          ]
        ],
        [
          sym("def"),
          sym("__acr_rt_udp_send_to"),
          [sym("fd"), sym("host"), sym("port"), sym("data"), sym("tmo")],
          sym("!io"),
          [
            sym("let"),
            [[sym("_t"), [sym("sys-time-ns")]]],
            [
              sym("if"),
              [sym("fx="), sym("_t"), 0n],
              null,
              [sym("list"), sym("fd"), sym("host"), sym("port"), sym("data"), sym("tmo")]
            ]
          ]
        ],
        [
          sym("def"),
          sym("do-udp"),
          [sym("fd")],
          sym("!io"),
          [sym("__acr_rt_udp_send_to"), sym("fd"), "127.0.0.1", 9n, "x", 0n]
        ]
      ],
      "all",
      true,
      null,
      true
    );
    const aR = xaAcrAuditAndRewriteMod(nth(4n, sA), nth(2n, sA), nth(6n, sA), true);
    const aFns = xaAirModFuncs(nth(0n, aR));
    const aRt = head(xaAcrStScanMod(aFns, new Map(), new Map()));
    xaAcrStAssert(al_bool((!(al_truthy(xaSbHasP("rt_acr_exit_signal", hRt))))), "suffix-named function rewritten to a hook");
    xaAcrStAssert(al_bool((!(al_truthy(xaSbHasP("rt_acr_epoll_wait_fd", hRt))))), "raw-i64 epoll name rewritten to a hook");
    xaAcrStAssert(xaSbHasP("rt_acr_unlink", hRt), "missing rt_acr_unlink hook rewrite");
    xaAcrStAssert(xaSbHasP("rt_acr_exit_signal", aRt), "missing rt_acr_exit_signal hook rewrite (-O2)");
    xaAcrStAssert(xaSbHasP("rt_acr_udp_send_to", aRt), "missing rt_acr_udp_send_to hook rewrite (-O2)");
    xaAcrStAssertHookCap(hFns, "rt_acr_unlink", "actors", cons(0n, 0n));
    xaAcrStAssertHookCap(aFns, "rt_acr_exit_signal", "actors", cons(0n, 0n));
    xaAcrStAssertHookCap(aFns, "rt_acr_udp_send_to", "io", cons(0n, 0n));
  }
  xaAcrStExpectAuditMsg("hook-stub-sendfile-io-only", [
    [
      sym("def"),
      sym("__acr_rt_tcp_sendfile"),
      [sym("fd"), sym("spec"), sym("tmo")],
      sym("!io"),
      [
        sym("let"),
        [[sym("_t"), [sym("sys-time-ns")]]],
        [sym("if"), [sym("fx="), sym("_t"), 0n], null, sym("fd")]
      ]
    ],
    [sym("def"), sym("f"), [sym("fd")], sym("!io"), [sym("__acr_rt_tcp_sendfile"), sym("fd"), "x", 0n]]
  ], null, "must declare !io !fs-ro");
  {
    const sF = xaAirM4bStage1User(
      [
        [
          sym("def"),
          sym("__acr_rt_tcp_sendfile"),
          [sym("fd"), sym("spec"), sym("tmo")],
          [sym("!io"), sym("!fs-ro")],
          [
            sym("let"),
            [[sym("_t"), [sym("sys-time-ns")]]],
            [sym("if"), [sym("fx="), sym("_t"), 0n], null, sym("fd")]
          ]
        ],
        [
          sym("def"),
          sym("do-sendfile"),
          [sym("fd")],
          [sym("!io"), sym("!fs-ro")],
          [sym("__acr_rt_tcp_sendfile"), sym("fd"), "x", 0n]
        ]
      ],
      "all",
      true,
      null,
      null
    );
    const fR = xaAcrAuditAndRewriteMod(nth(4n, sF), nth(2n, sF), nth(6n, sF), true);
    const fFns = xaAirModFuncs(nth(0n, fR));
    xaAcrStAssertHookCap(fFns, "rt_acr_tcp_sendfile", 3n, cons(0n, 0n));
  }
  const sOk = xaAirM4bStage1User([[sym("def"), sym("id"), [sym("x")], sym("x")]], "all", true, null, null);
  const rBclo = xaTry(
    (() => {
      return xaAcrAuditAndRewriteMod(nth(4n, sOk), nth(2n, sOk), ["rt_clo_mmap_file"], true);
    })
  );
  const badLmod = xaAirMkMod(
    "m",
    [["d0", "sym", "rt_b_mmap_file"]],
    xaAirModFuncs(nth(4n, sOk)),
    xaAirModAttrs(nth(4n, sOk))
  );
  const rData = xaTry(
    (() => {
      return xaAcrAuditAndRewriteMod(badLmod, nth(2n, sOk), null, true);
    })
  );
  xaAcrStAssert(al_eq(al_at(rBclo, 0n), sym("err")), "bclo-refs0 rt_clo_mmap_file not rejected");
  return xaAcrStAssert(al_eq(al_at(rData, 0n), sym("err")), "lmod-data rt_b_mmap_file not rejected");
}

/** Exercise rewriting, poll insertion and compilation at both optimization levels; retain O1 stats. */
// local
/** @caps (!jit !io !try) */
function xaAcrStRewriteProgram(): unknown {
  const forms = [
    [
      sym("def"),
      sym("spin-sum"),
      [sym("n"), sym("acc")],
      [
        sym("if"),
        [sym("fx<="), sym("n"), 0n],
        sym("acc"),
        [sym("spin-sum"), [sym("fx-"), sym("n"), 1n], [sym("fx+"), sym("acc"), sym("n")]]
      ]
    ],
    [
      sym("def"),
      sym("nested-loop"),
      [sym("i"), sym("j"), sym("acc")],
      [
        sym("if"),
        [sym("fx<="), sym("i"), 0n],
        sym("acc"),
        [
          sym("if"),
          [sym("fx<="), sym("j"), 0n],
          [sym("nested-loop"), [sym("fx-"), sym("i"), 1n], 5n, sym("acc")],
          [
            sym("nested-loop"),
            sym("i"),
            [sym("fx-"), sym("j"), 1n],
            [sym("fx+"), sym("acc"), [sym("fx+"), sym("i"), sym("j")]]
          ]
        ]
      ]
    ],
    [
      sym("def"),
      sym("two-switches"),
      [sym("x"), sym("y")],
      [
        sym("let"),
        [
          [
            sym("a"),
            [
              sym("case"),
              sym("x"),
              [0n, 10n],
              [1n, 20n],
              [2n, 30n],
              [3n, 40n],
              [4n, 50n],
              [5n, 60n],
              [sym("else"), 99n]
            ]
          ],
          [
            sym("b"),
            [
              sym("case"),
              sym("y"),
              [0n, 1n],
              [1n, 2n],
              [2n, 3n],
              [3n, 4n],
              [4n, 5n],
              [5n, 6n],
              [sym("else"), 7n]
            ]
          ]
        ],
        [sym("fx+"), sym("a"), sym("b")]
      ]
    ],
    [
      sym("def"),
      sym("mixed-switch"),
      [sym("x"), sym("y")],
      [
        sym("let"),
        [
          [
            sym("r"),
            [
              sym("case"),
              sym("x"),
              [0n, [sym("fx+"), sym("y"), 1n]],
              [1n, sym("y")],
              [2n, [sym("fx*"), sym("y"), 2n]],
              [3n, 7n],
              [4n, sym("y")],
              [5n, [sym("fx-"), sym("y"), 3n]],
              [sym("else"), 0n]
            ]
          ]
        ],
        [sym("fx+"), sym("r"), 1n]
      ]
    ],
    [
      sym("def"),
      sym("make-adder"),
      [sym("k")],
      [sym("lambda"), [sym("x")], [sym("fx+"), sym("x"), sym("k")]]
    ],
    [
      sym("def"),
      sym("ping"),
      [sym("n")],
      [sym("if"), [sym("fx<="), sym("n"), 0n], 0n, [sym("pong"), [sym("fx-"), sym("n"), 1n]]]
    ],
    [
      sym("def"),
      sym("pong"),
      [sym("n")],
      [sym("if"), [sym("fx<="), sym("n"), 0n], 1n, [sym("ping"), [sym("fx-"), sym("n"), 1n]]]
    ],
    [
      sym("def"),
      sym("try-demo"),
      [sym("x")],
      [sym("!try")],
      [
        sym("xa-try"),
        [
          sym("lambda"),
          null,
          [sym("if"), [sym("fx="), sym("x"), 0n], [sym("error"), "boom"], [sym("fx+"), sym("x"), 1n]]
        ]
      ]
    ],
    [
      sym("def"),
      sym("par-demo"),
      [sym("xs"), sym("v")],
      [sym("!actors"), sym("!dyn")],
      [
        sym("let*"),
        [
          [sym("f"), [sym("future"), [sym("+"), 1n, 2n]]],
          [sym("fv"), [sym("force"), sym("f")]],
          [
            sym("pl"),
            [
              sym("par-let"),
              [[sym("a"), [sym("+"), 10n, 20n]], [sym("b"), [sym("+"), 30n, 40n]]],
              [sym("+"), sym("a"), sym("b")]
            ]
          ],
          [sym("m1"), [sym("pmap"), [sym("lambda"), [sym("x")], [sym("+"), sym("x"), 1n]], sym("xs")]],
          [sym("m2"), [sym("pmap-vec"), [sym("lambda"), [sym("x")], [sym("+"), sym("x"), 1n]], sym("v")]],
          [
            sym("pf"),
            [
              sym("pfold"),
              [sym("lambda"), [sym("x")], sym("x")],
              [sym("lambda"), [sym("a"), sym("b")], [sym("+"), sym("a"), sym("b")]],
              0n,
              sym("xs")
            ]
          ],
          [sym("pclos"), [sym("list"), sym("force")]]
        ],
        [sym("list"), sym("fv"), sym("pl"), sym("m1"), sym("m2"), sym("pf"), sym("pclos")]
      ]
    ],
    [
      sym("def"),
      sym("actor-demo"),
      [sym("target")],
      [sym("!actors"), sym("!dyn")],
      [
        sym("let*"),
        [
          [sym("me"), [sym("self")]],
          [
            sym("child"),
            [
              sym("spawn"),
              [sym("lambda"), [sym("a"), sym("b")], [sym("fx+"), sym("a"), sym("b")]],
              [sym("list"), 1n, 2n]
            ]
          ],
          [sym("mon"), [sym("monitor"), sym("child")]],
          [sym("t1"), [sym("recv-timeout"), 10n]],
          [sym("m1"), [sym("recv")]],
          [
            sym("m2"),
            [
              sym("recv-match"),
              [[sym("list"), [sym("quote"), sym("ok")], sym("v")], sym("v")],
              [sym("after"), 5n, [sym("quote"), sym("to")]]
            ]
          ],
          [
            sym("clos"),
            [
              sym("list"),
              sym("self"),
              sym("spawn"),
              sym("send"),
              sym("recv"),
              sym("recv-timeout"),
              sym("monitor"),
              sym("car")
            ]
          ]
        ],
        [
          sym("if"),
          [sym("null"), sym("target")],
          [sym("list"), sym("me"), sym("child"), sym("mon"), sym("t1"), sym("m1"), sym("m2"), sym("clos")],
          [sym("send"), sym("target"), sym("m2")]
        ]
      ]
    ]
  ];
  const s1 = xaAirM4bStage1User(forms, "all", true, null, null);
  const fnLblMap = xaAcrStAddAcrBclos(nth(1n, s1));
  const cmod0b = nth(2n, s1);
  const dataMap = nth(3n, s1);
  const lmod0 = nth(4n, s1);
  const bclo0 = nth(6n, s1);
  const coopR = xaAcrAuditAndRewriteMod(lmod0, cmod0b, bclo0, null);
  const coopStats = nth(2n, coopR);
  const preR = xaAcrAuditAndRewriteMod(lmod0, cmod0b, bclo0, true);
  const lmodNew = nth(0n, preR);
  const bcloNew = nth(1n, preR);
  const stats = nth(2n, preR);
  const scan = xaAcrStScanMod(xaAirModFuncs(lmodNew), new Map(), new Map());
  const rtSeen = head(scan);
  const cloSeen = tail(scan);
  xaAcrStAssert(al_bool((nth(2n, coopStats) === 0n)), "coop mode should insert 0 polls");
  xaAcrStAssert(al_bool((nth(1n, coopStats) > 0n)), "coop mode should rewrite actor ops");
  xaAcrStAssert(al_bool((nth(0n, stats) > 0n)), "expected non-zero function count");
  xaAcrStAssert(al_bool((nth(1n, stats) >= 12n)), "expected actor call + closure rewrites");
  xaAcrStAssert(al_bool((nth(2n, stats) > 0n)), "expected preemption polls inserted");
  xaAcrStAssert(xaAcrStNoStockActorBclos(bcloNew), "stock actor rt_clo_* leaked into bclo-refs-new");
  xaAcrStAssert(al_bool((!(al_truthy(xaSbHasP("rt_b_self", rtSeen))))), "rt_b_self not rewritten");
  xaAcrStAssert(al_bool((!(al_truthy(xaSbHasP("rt_b_spawn", rtSeen))))), "rt_b_spawn not rewritten");
  xaAcrStAssert(al_bool((!(al_truthy(xaSbHasP("rt_b_send", rtSeen))))), "rt_b_send not rewritten");
  xaAcrStAssert(al_bool((!(al_truthy(xaSbHasP("rt_b_recv", rtSeen))))), "rt_b_recv not rewritten");
  xaAcrStAssert(al_bool((!(al_truthy(xaSbHasP("rt_b_recv_timeout", rtSeen))))), "rt_b_recv_timeout not rewritten");
  xaAcrStAssert(al_bool((!(al_truthy(xaSbHasP("rt_b_recv_mbox_raw", rtSeen))))), "rt_b_recv_mbox_raw not rewritten");
  xaAcrStAssert(al_bool((!(al_truthy(xaSbHasP("rt_b_monitor", rtSeen))))), "rt_b_monitor not rewritten");
  xaAcrStAssert(xaSbHasP("rt_acr_self", rtSeen), "missing rt_acr_self");
  xaAcrStAssert(xaSbHasP("rt_acr_spawn", rtSeen), "missing rt_acr_spawn");
  xaAcrStAssert(xaSbHasP("rt_acr_send", rtSeen), "missing rt_acr_send");
  xaAcrStAssert(xaSbHasP("rt_acr_recv", rtSeen), "missing rt_acr_recv");
  xaAcrStAssert(xaSbHasP("rt_acr_recv_timeout", rtSeen), "missing rt_acr_recv_timeout");
  xaAcrStAssert(xaSbHasP("rt_acr_recv_mbox_raw", rtSeen), "missing rt_acr_recv_mbox_raw");
  xaAcrStAssert(xaSbHasP("rt_acr_monitor", rtSeen), "missing rt_acr_monitor");
  xaAcrStAssert(xaSbHasP("rt_acr_poll", rtSeen), "missing rt_acr_poll");
  xaAcrStAssert(xaSbHasP("__acr_b_self", cloSeen), "missing __acr_b_self");
  xaAcrStAssert(xaSbHasP("__acr_b_spawn", cloSeen), "missing __acr_b_spawn");
  xaAcrStAssert(xaSbHasP("__acr_b_send", cloSeen), "missing __acr_b_send");
  xaAcrStAssert(xaSbHasP("__acr_b_recv", cloSeen), "missing __acr_b_recv");
  xaAcrStAssert(xaSbHasP("__acr_b_recv_timeout", cloSeen), "missing __acr_b_recv_timeout");
  xaAcrStAssert(xaSbHasP("__acr_b_monitor", cloSeen), "missing __acr_b_monitor");
  const cv = xaAcrStCompileAndVerify(xaAirModFuncs(lmodNew), fnLblMap, dataMap, cmod0b, null, 0n, 0n);
  const s1O2 = xaAirM4bStage1User(forms, "all", true, null, true);
  const preO2 = xaAcrAuditAndRewriteMod(nth(4n, s1O2), nth(2n, s1O2), nth(6n, s1O2), true);
  const cvO2 = xaAcrStCompileAndVerify(xaAirModFuncs(nth(0n, preO2)), xaAcrStAddAcrBclos(nth(1n, s1O2)), nth(3n, s1O2), nth(2n, s1O2), true, 0n, 0n);
  const dtS1 = xaAirM4bStage1User(
    [
      [sym("def"), sym("g"), [sym("b"), sym("x"), sym("n")], [sym("list"), sym("b"), sym("x"), sym("n")]],
      [
        sym("def-"),
        sym("f"),
        [[sym("b"), sym("str")], [sym("m"), sym("map")]],
        [sym("g"), sym("b"), [sym("get"), sym("m"), 51n], 3n]
      ],
      [sym("def"), sym("use-f"), [sym("b"), sym("m")], [sym("f"), sym("b"), sym("m")]]
    ],
    "all",
    true,
    true,
    true
  );
  const dtPre = xaAcrAuditAndRewriteMod(nth(4n, dtS1), nth(2n, dtS1), nth(6n, dtS1), true);
  const dtCv = xaAcrStCompileAndVerify(xaAirModFuncs(nth(0n, dtPre)), xaAcrStAddAcrBclos(nth(1n, dtS1)), nth(3n, dtS1), nth(2n, dtS1), true, 0n, 0n);
  xaAcrStAssert(al_bool((head(cvO2) > 0n)), "-O2 compile-and-verify returned 0 funcs");
  xaAcrStAssert(al_bool((head(dtCv) > 0n)), "-O2 dead-trampoline program returned 0 funcs");
  return cons(cv, stats);
}

/** Check cycle-header safety, exact path lengths and post-RA CFG acceptance and rejection. */
// local
/** @caps !try */
function xaAcrStCfgCases(): unknown {
  {
    const ptrFn = xaAirOptRebuildFn(
      xaAirMkFn("ptr_hdr_bad", [["p", "ptr", null]], ["val"], 0n, 0n, null, null, null, null, null),
      xaAirListToVec(
        [
          xaAirMkBlk(
            0n,
            "entry",
            [["p", "ptr", null]],
            [],
            xaAirMkTerm("jump", [[sym("blk-ref"), "hdr", [[sym("var"), "p"]]]], null, null),
            null
          ),
          xaAirMkBlk(
            1n,
            "hdr",
            [["q", "ptr", null]],
            [],
            xaAirMkTerm("jump", [[sym("blk-ref"), "hdr", [[sym("var"), "q"]]]], null, null),
            null
          )
        ]
      )
    );
    const ptrMod = xaAirMkMod("ptr_bad", null, [ptrFn], null);
    const ptrR = xaTry(
      (() => {
        return xaAcrAuditAndRewriteMod(ptrMod, null, null, true);
      })
    );
    xaAcrStAssert(al_eq(al_at(ptrR, 0n), sym("err")), "cycle header with raw ptr param was not rejected");
  }
  xaAcrStAssert(al_bool((xaAcrCfgAllPaths(
    0n,
    5n,
    null,
    0n,
    [1n, 2n, 4n, 3n, 7n],
    [[1n, 2n], [3n], [3n], null, null],
    "decimal_diamond",
    "acr-cfg: poll-free cycle detected in "
  ) === 8n)), "longest post-RA path did not include the longer arm and shared join");
  xaAcrStExpectCfgErr("poll-free-loop-after-entry", "mut_loop", [
    [0n, "xfn_mut_loop"],
    [18n, 5n],
    [9n, "rt_acr_poll"],
    [0n, ".Lhdr"],
    [12n, 7n, 8n],
    [10n, 7n, 0n],
    [5n, "ne", ".Lhdr"],
    [19n, 5n],
    [21n]
  ]);
  xaAcrStExpectCfgErr("poll-free-entry-loop", "mut_entry_loop", [[0n, "xfn_mut_el"], [12n, 7n, 8n], [5n, "ne", "xfn_mut_el"], [21n]]);
  xaAcrStExpectCfgErr("unpolled-ext-tail-jmp", "mut_tail", [[0n, "xfn_mut_tail"], [7n, "xfn_other"]]);
  xaAcrStExpectCfgErr("unpolled-indirect-jmp-r", "mut_ind", [[0n, "xfn_mut_ind"], [2n, 11n, 10n, 4n], [60n, 11n]]);
  xaAcrStExpectCfgErr("spoofed-jtbl-clobbered-reg", "mut_spoof", [
    [0n, "xfn_mut_spoof"],
    [15n, 11n, "xjtbl_0"],
    [2n, 11n, 10n, 4n],
    [60n, 11n],
    [0n, "xjta_0"],
    [21n]
  ]);
  xaAcrStExpectCfgErr("backedge-lands-after-poll", "mut_after_poll", [[0n, "xfn_mut_ap"], [9n, "rt_acr_poll"], [0n, ".Lafter"], [11n, 7n, 8n], [7n, ".Lafter"]]);
  xaAcrStExpectCfgErr("address-taken-pad-ext-tail-jmp", "mut_pad", [
    [0n, "xfn_mut_pad"],
    [15n, 0n, 90000002n],
    [9n, "rt_acr_poll"],
    [21n],
    [0n, 90000002n],
    [7n, "xfn_other"]
  ]);
  xaAcrStExpectCfgErr("shield-bypass-dead-edge-into-pad", "shield_bypass", [
    [0n, "xfn_shield"],
    [15n, 0n, 90000002n],
    [9n, "rt_acr_poll"],
    [21n],
    [0n, 90000001n],
    [7n, 90000002n],
    [0n, 90000002n],
    [7n, "xfn_other"]
  ]);
  xaAcrStExpectCfgErr("polled-edge-into-pad", "mut_polled_pad", [
    [0n, "xfn_mut_pp"],
    [15n, 0n, 90000002n],
    [9n, "rt_acr_poll"],
    [7n, 90000002n],
    [0n, 90000002n],
    [7n, "xfn_other"]
  ]);
  xaAcrStExpectCfgErr("rip-load-addr-taken-pad", "mut_rip_pad", [[0n, "xfn_mut_rp"], [16n, 1n, 90000002n], [9n, "rt_acr_poll"], [0n, 90000002n], [7n, "xfn_other"]]);
  xaAcrStExpectCfgErr("local-call-target-entry", "mut_lcall", [
    [0n, "xfn_mut_lc"],
    [9n, "rt_acr_poll"],
    [9n, 90000002n],
    [21n],
    [0n, 90000002n],
    [7n, "xfn_other"]
  ]);
  xaAcrStExpectCfgErr("global-entry-after-poll", "mut_global", [[0n, "xfn_mut_ge"], [9n, "rt_acr_poll"], [0n, "xfn_mut_ge_alt"], [7n, "xfn_other"]]);
  {
    const deadR = xaAcrVerifyPostRaCfg(
      "dead_tramp",
      [
        [0n, "xfn_dead_tramp"],
        [9n, "rt_acr_poll"],
        [10n, 1n, 7n],
        [5n, "ne", 90000040n],
        [7n, 90000042n],
        [0n, 90000039n],
        [7n, 90000040n],
        [0n, 90000042n],
        [7n, "xfn_other"],
        [0n, 90000040n],
        [9n, "rt_b_map_get_raw"],
        [7n, 90000042n]
      ]
    );
    const immR = xaAcrVerifyPostRaCfg(
      "dead_tramp_imm",
      [
        [0n, "xfn_dead_imm"],
        [9n, "rt_acr_poll"],
        [4n, 1n, 90000042n],
        [10n, 1n, 90000039n],
        [5n, "ne", 90000040n],
        [7n, 90000042n],
        [0n, 90000039n],
        [7n, 90000040n],
        [0n, 90000042n],
        [7n, "xfn_other"],
        [0n, 90000040n],
        [9n, "rt_b_map_get_raw"],
        [7n, 90000042n]
      ]
    );
    xaAcrStAssert(al_eq(head(deadR), true), "dead -O2 trampoline label wrongly treated as an entry root");
    xaAcrStAssert(al_eq(head(immR), true), "numeric immediate wrongly treated as a label reference");
  }
  const jtIr = [
    [0n, "xfn_jt"],
    [9n, "rt_acr_poll"],
    [10n, 0n, 0n],
    [5n, "e", "xjta_b_1"],
    [0n, ".Ldisp"],
    [15n, 11n, "xjtbl_7"],
    [44n, 11n, 11n, 0n],
    [60n, 11n],
    [0n, "xjta_b_2"],
    [21n],
    [4n, 0n, 1n],
    [21n],
    [0n, "xjta_b_1"],
    [7n, ".Ldisp"]
  ];
  const jtOkIr = [
    [0n, "xfn_jt_ok"],
    [9n, "rt_acr_poll"],
    [15n, 11n, "xjtbl_8"],
    [44n, 11n, 11n, 0n],
    [60n, 11n],
    [0n, "xjta_b_3"],
    [21n],
    [4n, 0n, 1n],
    [21n],
    [0n, "xjta_b_4"],
    [4n, 0n, 2n],
    [21n]
  ];
  const jtOk = xaAcrVerifyPostRaCfgOpts("jt_ok", jtOkIr, xaSbPut("xjtbl_8", ["xjta_b_3", "xjta_b_4"], new Map()));
  xaAcrStExpectCfgErrJt("jtbl-exact-target-poll-free-cycle", "jt_cycle", jtIr, xaSbPut("xjtbl_7", ["xjta_b_2", "xjta_b_1"], new Map()));
  xaAcrStExpectCfgErrJt("jtbl-nonlocal-target", "jt_ext", jtOkIr, xaSbPut("xjtbl_8", ["xjta_b_3", "xfn_other"], new Map()));
  xaAcrStExpectCfgErrJt("jtbl-missing-table", "jt_missing", jtOkIr, xaSbPut("xjtbl_9", ["xjta_b_3"], new Map()));
  return xaAcrStAssert(al_eq(head(jtOk), true), "exact jump-table wiring rejected a valid dispatch");
}

/** In the load-to-jump window, only the whitelisted non-clobbering moves preserve the exact table edge. */
// local
/** @caps !try */
function xaAcrStJtblMoveCases(): unknown {
  const prefix = [[0n, "xfn_jt_move"], [9n, "rt_acr_poll"], [15n, 11n, "xjtbl_8"], [44n, 11n, 11n, 0n]];
  const suffix = [[60n, 11n], [0n, "xjta_b_3"], [21n]];
  const tables = xaSbPut("xjtbl_8", ["xjta_b_3"], new Map());
  const valid = xaAppendFast(prefix, cons([1n, 0n, 3n], cons([1n, 1n, 11n], cons([2n, 10n, 5n, -16n], suffix))));
  const clobber = xaAppendFast(prefix, cons([1n, 0n, 3n], cons([1n, 11n, 3n], suffix)));
  const clobberMem = xaAppendFast(prefix, cons([2n, 11n, 5n, -16n], suffix));
  const nonFrame = xaAppendFast(prefix, cons([2n, 0n, 11n, 0n], suffix));
  xaAcrStAssert(head(xaAcrVerifyPostRaCfgOpts("jt_move", valid, tables)), "unrelated moves invalidated a loaded jump table");
  xaAcrStExpectCfgErrJt("jtbl-loaded-target-clobbered", "jt_move", clobber, tables);
  xaAcrStExpectCfgErrJt("jtbl-restore-clobbers-target", "jt_move", clobberMem, tables);
  return xaAcrStExpectCfgErrJt("jtbl-non-frame-load", "jt_move", nonFrame, tables);
}

/**
 * Jump-table dispatch fixture with the instructions `mid` between its table load and `jmp r11` (two copy-free targets
 * listed in table xjtbl_jr, plus the bounds-check default).
 */
// local
function xaAcrStJrIr(mid: unknown): unknown {
  return xaAppendFast(
    [
      [0n, "xfn_jr"],
      [9n, "rt_acr_poll"],
      [1n, 0n, 3n],
      [10n, 0n, 2n],
      [5n, "ae", ".Ljr_def"],
      [15n, 11n, "xjtbl_jr"],
      [44n, 11n, 11n, 0n]
    ],
    xaAppendFast(
      mid,
      [
        [60n, 11n],
        [0n, "xjta_b_jr0"],
        [4n, 0n, 1n],
        [21n],
        [0n, "xjta_b_jr1"],
        [4n, 0n, 2n],
        [21n],
        [0n, ".Ljr_def"],
        [4n, 0n, 3n],
        [21n]
      ]
    )
  );
}

/**
 * Poll-free cycle fixture: target xjta_b_jr1 of the xjtbl_jr dispatch, with the instructions `mid` between its table
 * load and `jmp r11`, jumps straight back to the dispatch.
 */
// local
function xaAcrStJrCycleIr(mid: unknown): unknown {
  return xaAppendFast(
    [
      [0n, "xfn_jrc"],
      [9n, "rt_acr_poll"],
      [0n, ".Ljr_disp"],
      [15n, 11n, "xjtbl_jr"],
      [44n, 11n, 11n, 0n]
    ],
    xaAppendFast(mid, [[60n, 11n], [0n, "xjta_b_jr0"], [21n], [0n, "xjta_b_jr1"], [7n, ".Ljr_disp"]])
  );
}

/** Run the x86-64 verifier on IR with jump-table map jm and assert an acr-cfg reject naming needle. */
// local
/** @caps !try */
function xaAcrStExpectCfgMsg(label: unknown, ir: unknown, jm: unknown, needle: unknown): unknown {
  const r = xaTry(
    (() => {
      return xaAcrVerifyPostRaCfgOpts(label, ir, jm);
    })
  );
  if ((al_eq(al_at(r, 0n), sym("err")) &&
    al_truthy(xaAcrPStartsWithP(al_at(r, 1n), "acr-cfg:")) &&
    (stringFind(al_at(r, 1n), needle, 0n) >= 0n))) {
    return true;
  } else {
    throw new Error(("acr-pass-selftest FAILED (expected acr-cfg reject containing \"" + needle + "\" for " + label + "): " + formatSexp(r)));
  }
}

/**
 * Compile forms through Stage 1, the ACR rewrite, the x86-64 backend and the production peephole at -O1 and -O2,
 * verifying each function's post-RA CFG with its exact jump tables (an unclaimed target aborts the selftest).
 */
// local
/** @caps (!jit !io !try) */
function xaAcrStJtPipeline(label: unknown, forms: unknown): unknown {
  const s1 = xaAirM4bStage1User(forms, "all", true, null, null);
  const r1 = xaAcrAuditAndRewriteMod(nth(4n, s1), nth(2n, s1), nth(6n, s1), true);
  const cv1 = xaAcrStCompileAndVerify(xaAirModFuncs(nth(0n, r1)), xaAcrStAddAcrBclos(nth(1n, s1)), nth(3n, s1), nth(2n, s1), null, 0n, 0n);
  const s2 = xaAirM4bStage1User(forms, "all", true, null, true);
  const r2 = xaAcrAuditAndRewriteMod(nth(4n, s2), nth(2n, s2), nth(6n, s2), true);
  const cv2 = xaAcrStCompileAndVerify(xaAirModFuncs(nth(0n, r2)), xaAcrStAddAcrBclos(nth(1n, s2)), nth(3n, s2), nth(2n, s2), true, 0n, 0n);
  return xaAcrStAssert((al_bool((head(cv1) > 0n)) && al_bool((head(cv2) > 0n))), (label + " compiled 0 funcs"));
}

/**
 * Source of `name`, a dense switch on code (keys 20..29, default arm dflt) that runs only when p0 equals k: the
 * backend then knows the value its saved temp is restored to before `jmp r11` and constant forwarding rewrites
 * that restore into `mov reg, imm`, or `xor reg, reg` for 0.
 */
// local
function xaAcrStJtConstSw(name: unknown, k: unknown, dflt: unknown): unknown {
  return [
    sym("def"),
    name,
    [[sym("p0"), sym("i64")], [sym("code"), sym("i64")]],
    sym("->"),
    sym("str"),
    [
      sym("if"),
      [sym("fx="), sym("p0"), k],
      [
        sym("case"),
        sym("code"),
        [20n, "a"],
        [21n, "b"],
        [22n, "c"],
        [23n, "d"],
        [24n, "e"],
        [25n, "f"],
        [26n, "g"],
        [27n, "h"],
        [28n, "i"],
        [29n, "j"],
        [sym("else"), dflt]
      ],
      [sym("str"), sym("p0")]
    ]
  ];
}

/**
 * Constant-forwarded temp restores keep the dispatch: `mov reg, imm` and a self-zeroing xor32/xor64 verify, a
 * poll-free cycle through either stays caught through the exact table edges, and the same forms writing r11 and a
 * non-self xor32 fail closed. The switches whose restore the production peephole forwards from p0 = 999, 0, -42 and
 * 268435455 (the largest fixnum whose tagged value fits an i32), and with p0 absent from the arms, verify.
 */
// local
/** @caps (!jit !io !try) */
function xaAcrStJtConstRestoreCases(jm: unknown): unknown {
  xaAcrStAssert(head(xaAcrVerifyPostRaCfgOpts("jr_mov_imm", xaAcrStJrIr([[4n, 0n, 42n]]), jm)), "a mov reg, imm temp restore dropped the jump-table dispatch");
  xaAcrStAssert(head(xaAcrVerifyPostRaCfgOpts("jr_xor32_self", xaAcrStJrIr([[163n, 0n, 0n]]), jm)), "a self-zeroing xor32 temp restore dropped the jump-table dispatch");
  xaAcrStAssert(head(xaAcrVerifyPostRaCfgOpts("jr_xor64_self", xaAcrStJrIr([[27n, 0n, 0n]]), jm)), "a self-zeroing xor64 temp restore dropped the jump-table dispatch");
  xaAcrStExpectCfgMsg("jr_cycle_mov_imm", xaAcrStJrCycleIr([[4n, 0n, 42n]]), jm, "poll-free cycle");
  xaAcrStExpectCfgMsg("jr_cycle_xor32", xaAcrStJrCycleIr([[163n, 0n, 0n]]), jm, "poll-free cycle");
  xaAcrStExpectCfgMsg("jr_mov_imm_r11", xaAcrStJrIr([[4n, 11n, 42n]]), jm, "unclaimed jump-table target");
  xaAcrStExpectCfgMsg("jr_xor32_r11", xaAcrStJrIr([[163n, 11n, 11n]]), jm, "unclaimed jump-table target");
  xaAcrStExpectCfgMsg("jr_xor64_r11", xaAcrStJrIr([[27n, 11n, 11n]]), jm, "unclaimed jump-table target");
  xaAcrStExpectCfgMsg("jr_xor32_mix", xaAcrStJrIr([[163n, 0n, 3n]]), jm, "unclaimed jump-table target");
  return xaAcrStJtPipeline("constant-forwarded restore program", [
    xaAcrStJtConstSw(sym("jr-b2"), 999n, [sym("cat"), [sym("str"), sym("p0")], [sym("str"), sym("code")]]),
    xaAcrStJtConstSw(sym("jr-b2-zero"), 0n, [sym("cat"), [sym("str"), sym("p0")], [sym("str"), sym("code")]]),
    xaAcrStJtConstSw(sym("jr-b2-neg"), -42n, [sym("cat"), [sym("str"), sym("p0")], [sym("str"), sym("code")]]),
    xaAcrStJtConstSw(sym("jr-b2-i32"), 268435455n, [sym("cat"), [sym("str"), sym("p0")], [sym("str"), sym("code")]]),
    xaAcrStJtConstSw(sym("jr-b2-min"), 999n, [sym("str"), sym("code")])
  ]);
}

/**
 * Complements xa-acr-st-jtbl-move-cases: a poll-free cycle through a target of a dispatch whose temp restore was
 * forwarded into a copy is still caught (its edges stay the exact table), any other instruction in the load-to-jump
 * window (an ALU op, a lea, a store, a call) drops the dispatch, constant-forwarded restores keep it
 * (xa-acr-st-jt-const-restore-cases), and the nested switches of cron err-text, whose restore slot forwarding
 * rewrites into a copy (as in protobuf dec-scalar and dwarf_line exec-ext), verify.
 */
// local
/** @caps (!jit !io !try) */
function xaAcrStJtRestoreCases(): unknown {
  const jm = xaSbPut("xjtbl_jr", ["xjta_b_jr0", "xjta_b_jr1"], new Map());
  xaAcrStExpectCfgMsg("jr_cycle", xaAcrStJrCycleIr([[1n, 0n, 3n]]), jm, "poll-free cycle");
  xaAcrStExpectCfgMsg("jr_xor_mix", xaAcrStJrIr([[27n, 0n, 3n]]), jm, "unclaimed jump-table target");
  xaAcrStExpectCfgMsg("jr_lea", xaAcrStJrIr([[14n, 0n, 3n, 8n]]), jm, "unclaimed jump-table target");
  xaAcrStExpectCfgMsg("jr_store", xaAcrStJrIr([[3n, 5n, -16n, 0n]]), jm, "unclaimed jump-table target");
  xaAcrStExpectCfgMsg("jr_call", xaAcrStJrIr([[9n, "rt_b_cons"]]), jm, "unclaimed jump-table target");
  xaAcrStJtConstRestoreCases(jm);
  return xaAcrStJtPipeline("nested switch program", [
    [
      sym("def-"),
      sym("nest-sw"),
      [[sym("code"), sym("i64")]],
      sym("->"),
      sym("str"),
      [
        sym("case"),
        sym("code"),
        [20n, "unknown rule part"],
        [21n, "duplicate rule part"],
        [22n, "malformed rule part"],
        [23n, "unsupported rule part"],
        [24n, "FREQ is required"],
        [25n, "COUNT and UNTIL are mutually exclusive"],
        [26n, "BYDAY ordinals need FREQ=MONTHLY or YEARLY"],
        [27n, "BYMONTHDAY is not allowed with FREQ=WEEKLY"],
        [28n, "BYSETPOS needs another BYxxx part"],
        [29n, "BYDAY ordinal outside -5..5 for a monthly scope"],
        [
          sym("else"),
          [
            sym("cat"),
            "invalid value for ",
            [
              sym("case"),
              sym("code"),
              [0n, "FREQ"],
              [1n, "INTERVAL (1..10000)"],
              [2n, "COUNT (1..100000)"],
              [3n, "UNTIL (YYYYMMDDTHHMMSSZ)"],
              [4n, "WKST"],
              [5n, "BYMONTH"],
              [6n, "BYMONTHDAY"],
              [7n, "BYDAY"],
              [8n, "BYHOUR"],
              [9n, "BYMINUTE"],
              [10n, "BYSECOND"],
              [sym("else"), "BYSETPOS"]
            ]
          ]
        ]
      ]
    ],
    [sym("def"), sym("use-nest-sw"), [sym("c")], [sym("nest-sw"), sym("c")]]
  ]);
}

/** Verify inline 2-instruction x86-64 preemption fast-path acceptance (GS + tc-r15) and fail-closed mutation rejection. */
// local
/** @caps !try */
function xaAcrStInlinePollCases(): unknown {
  const gsB = xaAcrInlineDecBytesGs();
  const r15B = xaAcrInlineDecBytesR15();
  const badOffB = bytesConcat([bytesU32(746801253n), bytesByte(37n), bytesU32(122888n), bytesByte(1n)]);
  const badImmB = bytesConcat([bytesU32(746801253n), bytesByte(37n), bytesU32(122880n), bytesByte(0n)]);
  const loopSrc = [
    [0n, "xfn_ip_ok"],
    [9n, "rt_acr_poll"],
    [0n, ".Lhdr"],
    [9n, "rt_acr_poll"],
    [12n, 7n, 8n],
    [10n, 7n, 0n],
    [5n, "ne", ".Lhdr"],
    [21n]
  ];
  const gsIr = xaAcrInlinePollX64(loopSrc, "ip_ok", null);
  const r15Ir = xaAcrInlinePollX64(loopSrc, "ip_ok_r15", true);
  const gsV = xaAcrVerifyPostRaCfgNorm("ip_ok", gsIr, null, null);
  const r15V = xaAcrVerifyPostRaCfgNorm("ip_ok_r15", r15Ir, null, true);
  xaAcrStAssert(al_eq(head(gsV), true), "valid GS inline poll loop rejected");
  xaAcrStAssert(al_eq(head(r15V), true), "valid tc-r15 inline poll loop rejected");
  xaAcrStExpectCfgErrMode("inline-r15-loop-in-gs-mode", "ip_r15_gs", r15Ir, null);
  xaAcrStExpectCfgErrMode("inline-gs-loop-in-r15-mode", "ip_gs_r15", gsIr, true);
  xaAcrStExpectCfgErrMode("inline-r15-tail-in-gs-mode", "ip_r15_t_gs", [
    [0n, "xfn_ip_rg"],
    [48n, r15B],
    [5n, "le", ".Lacr_p_0"],
    [0n, ".Lacr_pr_0"],
    [7n, "xfn_other"],
    [0n, ".Lacr_p_0"],
    [9n, "rt_acr_poll_slow"],
    [7n, ".Lacr_pr_0"]
  ], null);
  xaAcrStExpectCfgErrMode("inline-gs-tail-in-r15-mode", "ip_gs_t_r15", [
    [0n, "xfn_ip_gr"],
    [48n, gsB],
    [5n, "le", ".Lacr_p_0"],
    [0n, ".Lacr_pr_0"],
    [7n, "xfn_other"],
    [0n, ".Lacr_p_0"],
    [9n, "rt_acr_poll_slow"],
    [7n, ".Lacr_pr_0"]
  ], true);
  xaAcrStExpectCfgErr("inline-missing-dec", "ip_no_dec", [
    [0n, "xfn_ip_nd"],
    [5n, "le", ".Lacr_p_0"],
    [0n, ".Lacr_pr_0"],
    [7n, "xfn_other"],
    [0n, ".Lacr_p_0"],
    [9n, "rt_acr_poll_slow"],
    [7n, ".Lacr_pr_0"]
  ]);
  xaAcrStExpectCfgErr("inline-wrong-off", "ip_bad_off", [
    [0n, "xfn_ip_bo"],
    [48n, badOffB],
    [5n, "le", ".Lacr_p_0"],
    [0n, ".Lacr_pr_0"],
    [7n, "xfn_other"],
    [0n, ".Lacr_p_0"],
    [9n, "rt_acr_poll_slow"],
    [7n, ".Lacr_pr_0"]
  ]);
  xaAcrStExpectCfgErr("inline-wrong-imm", "ip_bad_imm", [
    [0n, "xfn_ip_bi"],
    [48n, badImmB],
    [5n, "le", ".Lacr_p_0"],
    [0n, ".Lacr_pr_0"],
    [7n, "xfn_other"],
    [0n, ".Lacr_p_0"],
    [9n, "rt_acr_poll_slow"],
    [7n, ".Lacr_pr_0"]
  ]);
  xaAcrStExpectCfgErr("inline-wrong-cc", "ip_bad_cc", [
    [0n, "xfn_ip_cc"],
    [48n, gsB],
    [5n, "l", ".Lacr_p_0"],
    [0n, ".Lacr_pr_0"],
    [7n, "xfn_other"],
    [0n, ".Lacr_p_0"],
    [9n, "rt_acr_poll_slow"],
    [7n, ".Lacr_pr_0"]
  ]);
  xaAcrStExpectCfgErr("inline-wrong-callee", "ip_bad_callee", [
    [0n, "xfn_ip_cal"],
    [48n, gsB],
    [5n, "le", ".Lacr_p_0"],
    [0n, ".Lacr_pr_0"],
    [7n, "xfn_other"],
    [0n, ".Lacr_p_0"],
    [9n, "rt_acr_self"],
    [7n, ".Lacr_pr_0"]
  ]);
  xaAcrStExpectCfgErr("inline-missing-resume-jmp", "ip_no_jmp", [
    [0n, "xfn_ip_nj"],
    [48n, gsB],
    [5n, "le", ".Lacr_p_0"],
    [0n, ".Lacr_pr_0"],
    [7n, "xfn_other"],
    [0n, ".Lacr_p_0"],
    [9n, "rt_acr_poll_slow"],
    [21n]
  ]);
  xaAcrStExpectCfgErr("inline-wrong-resume-target", "ip_bad_res", [
    [0n, "xfn_ip_br"],
    [48n, gsB],
    [5n, "le", ".Lacr_p_0"],
    [0n, ".Lacr_pr_0"],
    [7n, "xfn_other"],
    [0n, ".Lacr_p_0"],
    [9n, "rt_acr_poll_slow"],
    [7n, ".Lacr_other"],
    [0n, ".Lacr_other"],
    [21n]
  ]);
  xaAcrStExpectCfgErr("inline-dup-cold-lbl", "ip_dup_cold", [
    [0n, "xfn_ip_dc"],
    [48n, gsB],
    [5n, "le", ".Lacr_p_0"],
    [0n, ".Lacr_pr_0"],
    [7n, "xfn_other"],
    [0n, ".Lacr_p_0"],
    [9n, "rt_acr_poll_slow"],
    [7n, ".Lacr_pr_0"],
    [0n, ".Lacr_p_0"],
    [21n]
  ]);
  return xaAcrStExpectCfgErr("inline-loop-bad-cc", "ip_loop_cc", [
    [0n, "xfn_ip_lc"],
    [9n, "rt_acr_poll"],
    [0n, ".Lhdr"],
    [48n, gsB],
    [5n, "l", ".Lacr_p_1"],
    [0n, ".Lacr_pr_1"],
    [12n, 7n, 8n],
    [5n, "ne", ".Lhdr"],
    [21n],
    [0n, ".Lacr_p_1"],
    [9n, "rt_acr_poll_slow"],
    [7n, ".Lacr_pr_1"]
  ]);
}

/** Run the prefixed x86-64 verifier on IR with jump-table map jm and unit prefix pfx, asserting an acr-cfg reject. */
// local
/** @caps !try */
function xaAcrStExpectCfgPfxMsg(label: unknown, ir: unknown, jm: unknown, pfx: unknown, needle: unknown): unknown {
  const r = xaTry(
    (() => {
      return xaAcrVerifyPostRaCfgNormPfx(label, ir, jm, null, pfx);
    })
  );
  if ((al_eq(al_at(r, 0n), sym("err")) &&
    al_truthy(xaAcrPStartsWithP(al_at(r, 1n), "acr-cfg:")) &&
    (stringFind(al_at(r, 1n), needle, 0n) >= 0n))) {
    return true;
  } else {
    throw new Error(("acr-pass-selftest FAILED (expected acr-cfg reject containing \"" + needle + "\" for " + label + "): " + formatSexp(r)));
  }
}

/**
 * Verify exact unit-prefix anchoring in xa-acr-extract-jtbls-pfx and xa-acr-verify-post-ra-cfg-norm-pfx: accept the
 * unit's own prefixed switch tables and reject unprefixed, foreign-unit, collision-prefix and unclaimed targets, and
 * treat whole-program-style unprefixed xjta_/xjtd_ labels inside an XAO unit as entry roots.
 */
// local
/** @caps !try */
function xaAcrStJtblPfxCases(): unknown {
  const pfx = "o16070c67_";
  const data = [
    [47n, "o16070c67_xjta_b_1"],
    [0n, "o16070c67_xjtbl_1"],
    [47n, "xjta_b_2"],
    [0n, "xjtbl_2"],
    [47n, "o99999999_xjta_b_3"],
    [0n, "o99999999_xjtbl_3"],
    [47n, "o16070c67_3_xjta_b_4"],
    [0n, "o16070c67_3_xjtbl_4"]
  ];
  const ext = xaAcrExtractJtblsPfx(data, null, null, new Map(), (pfx + "xjtbl_"));
  const okIr = [
    [0n, "xfn:m/sw"],
    [9n, "rt_acr_poll"],
    [15n, 11n, "o16070c67_xjtbl_7"],
    [44n, 11n, 11n, 0n],
    [60n, 11n],
    [0n, "o16070c67_xjta_b_1"],
    [7n, "o16070c67_xfn:m/b"],
    [0n, "o16070c67_xjta_b_2"],
    [21n]
  ];
  const okJm = xaSbPut("o16070c67_xjtbl_7", ["o16070c67_xjta_b_1", "o16070c67_xjta_b_2"], new Map());
  const t03Ir = [
    [0n, "xfn:m/sw"],
    [9n, "rt_acr_poll"],
    [15n, 11n, "xjtbl_7"],
    [44n, 11n, 11n, 0n],
    [60n, 11n],
    [0n, "o16070c67_xjta_b_1"],
    [7n, "o16070c67_xfn:m/b"]
  ];
  const t03Jm = xaSbPut("xjtbl_7", ["o16070c67_xjta_b_1"], new Map());
  const t04Ir = [
    [0n, "xfn:m/sw"],
    [9n, "rt_acr_poll"],
    [15n, 11n, "o99999999_xjtbl_7"],
    [44n, 11n, 11n, 0n],
    [60n, 11n],
    [0n, "o16070c67_xjta_b_1"],
    [7n, "o16070c67_xfn:m/b"]
  ];
  const t04Jm = xaSbPut("o99999999_xjtbl_7", ["o16070c67_xjta_b_1"], new Map());
  const t06Ir = [
    [0n, "xfn:m/sw"],
    [9n, "rt_acr_poll"],
    [15n, 11n, "o16070c67_xjtbl_7"],
    [44n, 11n, 11n, 0n],
    [60n, 11n],
    [0n, "o16070c67_xjta_b_1"],
    [21n],
    [0n, "o16070c67_xjta_b_2"],
    [7n, "o16070c67_xfn:m/b"]
  ];
  const t06Jm = xaSbPut("o16070c67_xjtbl_7", ["o16070c67_xjta_b_1"], new Map());
  const t23Ir = [
    [0n, "xfn:m/sw"],
    [9n, "rt_acr_poll"],
    [15n, 11n, "o16070c67_3_xjtbl_7"],
    [44n, 11n, 11n, 0n],
    [60n, 11n],
    [0n, "o16070c67_3_xjta_b_1"],
    [7n, "o16070c67_xfn:m/b"],
    [0n, "o16070c67_3_xjta_b_2"],
    [21n]
  ];
  const t23Jm = xaSbPut("o16070c67_3_xjtbl_7", ["o16070c67_3_xjta_b_1", "o16070c67_3_xjta_b_2"], new Map());
  const t24Ir = [
    [0n, "xfn:m/sw"],
    [9n, "rt_acr_poll"],
    [15n, 11n, "o16070c67_xjtbl_7"],
    [44n, 11n, 11n, 0n],
    [60n, 11n],
    [0n, "o16070c67_xjta_b_1"],
    [21n],
    [0n, "o16070c67_xjtd_b_9"],
    [7n, "o16070c67_xfn:m/b"]
  ];
  const t31Ir = [
    [0n, "xfn:m/sw"],
    [9n, "rt_acr_poll"],
    [15n, 11n, "o16070c67_xjtbl_7"],
    [44n, 11n, 11n, 0n],
    [60n, 11n],
    [0n, "o16070c67_xjta_b_1"],
    [21n],
    [0n, "xjta_b_5"],
    [7n, "o16070c67_xfn:m/b"]
  ];
  const t31dIr = [
    [0n, "xfn:m/sw"],
    [9n, "rt_acr_poll"],
    [15n, 11n, "o16070c67_xjtbl_7"],
    [44n, 11n, 11n, 0n],
    [60n, 11n],
    [0n, "o16070c67_xjta_b_1"],
    [21n],
    [0n, "xjtd_b_9"],
    [7n, "o16070c67_xfn:m/b"]
  ];
  xaAcrStAssert(al_equal(xaSbGetVal("o16070c67_xjtbl_1", ext), ["o16070c67_xjta_b_1"]), "extract-jtbls-pfx dropped own prefixed table");
  xaAcrStAssert(al_bool((!(al_truthy(xaSbHasP("xjtbl_2", ext))))), "extract-jtbls-pfx accepted unprefixed table");
  xaAcrStAssert(al_bool((!(al_truthy(xaSbHasP("o99999999_xjtbl_3", ext))))), "extract-jtbls-pfx accepted foreign-unit table");
  xaAcrStAssert(al_bool((!(al_truthy(xaSbHasP("o16070c67_3_xjtbl_4", ext))))), "extract-jtbls-pfx accepted collision-prefix table");
  xaAcrStAssert(al_eq(head(xaAcrVerifyPostRaCfgNormPfx("pfx_ok", okIr, okJm, null, pfx)), true), "prefixed jump-table verifier rejected valid XAO switch arm tail-call");
  xaAcrStExpectCfgPfxMsg("pfx_wp_reject", okIr, okJm, "", "unpolled external tail-jump");
  xaAcrStExpectCfgPfxMsg("pfx_unprefixed_tbl", t03Ir, t03Jm, pfx, "unclaimed jump-table target");
  xaAcrStExpectCfgPfxMsg("pfx_foreign_tbl", t04Ir, t04Jm, pfx, "unclaimed jump-table target");
  xaAcrStExpectCfgPfxMsg("pfx_orphan_arm", t06Ir, t06Jm, pfx, "unclaimed jump-table target");
  xaAcrStExpectCfgPfxMsg("pfx_collide_unit", t23Ir, t23Jm, pfx, "unpolled external tail-jump");
  xaAcrStExpectCfgPfxMsg("pfx_unclaimed_default", t24Ir, t06Jm, pfx, "unclaimed jump-table target");
  xaAcrStExpectCfgPfxMsg("pfx_unprefixed_arm", t31Ir, t06Jm, pfx, "unpolled external tail-jump");
  return xaAcrStExpectCfgPfxMsg("pfx_unprefixed_default", t31dIr, t06Jm, pfx, "unpolled external tail-jump");
}

/** Check audit, actor rewrites, polls and post-RA CFG safety in pipeline order. */
/** @caps (!jit !io !try) */
export function xaAcrSelftestPass(): unknown {
  xaAcrStAuditCases();
  const r = xaAcrStRewriteProgram();
  const cv = head(r);
  const stats = tail(r);
  xaAcrStCfgCases();
  xaAcrStJtblMoveCases();
  xaAcrStJtRestoreCases();
  xaAcrStJtblPfxCases();
  xaAcrStInlinePollCases();
  xaAcrStFrontFastPath();
  return ("acr-pass-selftest ok: funcs=" + al_str(head(cv)) + " rewrites=" + al_str(nth(1n, stats)) + " polls=" + al_str(nth(2n, stats)) + " max_nonpoll=" + al_str(tail(cv)));
}

