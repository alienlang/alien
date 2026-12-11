// [Alien pure view (ts) | 46 fns, 0 structs | 0 effectful]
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
function al_len(v: any): any { // len: nil -> 0n, strings are byte strings (UTF-8 byte count), vectors by element count (BigInt)
  if (v === null) return 0n;
  return BigInt(typeof v === "string" ? al_bytes(v).length : (v instanceof Map ? v.size : v.length));
}
function al_sub(s: any, i: any, j: any): any { // sub: byte-string slice. APPROXIMATE: a cut inside a multi-byte character decodes to U+FFFD (JS strings cannot hold raw bytes)
  if (typeof s !== "string") return s.slice(al_idx(i), al_idx(j));
  return new TextDecoder().decode(al_bytes(s).slice(al_idx(i), al_idx(j)));
}

/**
 * Recognize a singleton symbol literal in type position (the reader delivers `'ok` as `(quote ok)`),
 * the type whose only inhabitant is that symbol; `'nil` and `'t` stay literals, never types.
 */
export function xarT12SymLitP(ty: unknown): boolean {
  return (
    pairp(ty)
      ? (
        al_truthy(xarProperListP(ty))
          ? (
            pairp(tail(ty)) &&
            (
              al_bool((tail(tail(ty)) === null)) &&
              (
                symbolp(head(ty)) &&
                (
                  al_bool((!(head(ty) === null))) &&
                  (
                    al_bool((!(al_eq(head(ty), true)))) &&
                    (
                      al_equal(al_str(head(ty)), "quote") &&
                      (
                        symbolp(head(tail(ty))) &&
                        (al_bool((!(head(tail(ty)) === null))) && al_bool((!(al_eq(head(tail(ty)), true)))))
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
 * Case-normalized member name of a singleton symbol literal, since Alien symbols are
 * case-insensitive and every target spells the member in one canonical casing.
 */
export function xarT12SymLitName(ty: unknown): string {
  return stringDowncase(al_str(head(tail(ty))));
}

/**
 * Walk a flattened union's alternatives, giving up as soon as one is not a singleton symbol literal
 * so a mixed union such as `(or 'ok str)` still renders member by member.
 */
// local
function xarT12SymNamesLoop(xs: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return reverse(acc);
  } else if ((pairp(xs) && al_truthy(xarT12SymLitP(head(xs))))) {
    return xarT12SymNamesLoop(tail(xs), cons(xarT12SymLitName(head(xs)), acc));
  } else {
    return null;
  }
}

/** Member names of a closed union whose every alternative is a singleton, nil otherwise. */
export function xarT12SymUnionNames(xs: unknown): unknown {
  if (al_truthy(xarProperListP(xs))) {
    return xarT12SymNamesLoop(xs, null);
  } else {
    return null;
  }
}

/**
 * Join member names back into their Alien spelling (`'get | 'post`) for the targets that keep the
 * closed member list in a provenance comment.
 */
// local
function xarT12SymTickJoin(names: unknown, acc: unknown): unknown {
  if ((names === null)) {
    return stringJoin(reverse(acc), " | ");
  } else {
    return xarT12SymTickJoin(tail(names), cons(("'" + head(names)), acc));
  }
}

/** `/ * 'get | 'post * /` provenance comment appended by Rust, Go and C++20, sanitized against block-comment breakout. */
export function xarT12SymCmt(names: unknown): string {
  return (" /* " + xarCppSanitizeComment(xarT12SymTickJoin(names, null), true) + " */");
}

/**
 * Join member names as double-quoted string literals, the shape Python `Literal[...]` and the
 * TypeScript/JavaScript literal unions both need.
 */
// local
function xarT12SymQuotedJoin(names: unknown, sep: string, acc: unknown): unknown {
  if ((names === null)) {
    return stringJoin(reverse(acc), sep);
  } else {
    return xarT12SymQuotedJoin(tail(names), sep, cons(xarEscapeStr(head(names)), acc));
  }
}

/**
 * Render a closed singleton union for Python (`Literal[...]`), TypeScript and JavaScript (literal
 * string unions, matching how both already spell `sym`) or Rust (`Symbol` plus the member comment).
 */
export function xarT12SymUnionStr(names: unknown, lang: string): string {
  if (al_equal(lang, "py")) {
    return ("Literal[" + xarT12SymQuotedJoin(names, ", ", null) + "]");
  } else if (al_equal(lang, "ts")) {
    return xarT12SymQuotedJoin(names, " | ", null);
  } else if (al_equal(lang, "js")) {
    if ((tail(names) === null)) {
      return xarT12SymQuotedJoin(names, " | ", null);
    } else {
      return ("(" + xarT12SymQuotedJoin(names, " | ", null) + ")");
    }
  } else {
    return ("Symbol" + xarT12SymCmt(names));
  }
}

/**
 * Go and C++20 both model an Alien symbol as `AlSym`, so a closed singleton union keeps that type
 * and carries its member list in a comment.
 */
export function xarT12SymUnionAlsym(names: unknown): string {
  return ("AlSym" + xarT12SymCmt(names));
}

/**
 * Erlang is the one target whose type language carries singleton symbols natively: a closed union of
 * singletons is an atom union in its `-type` / `-spec`.
 */
export function xarT12SymUnionErl(names: unknown, kw: unknown, acc: unknown): string {
  if ((names === null)) {
    return stringJoin(reverse(acc), " | ");
  } else {
    return xarT12SymUnionErl(tail(names), kw, cons(xarErlAtomIdent(head(names), kw), acc));
  }
}

/**
 * Recognize a declared header length variable in a vector annotation's length slot: a bare symbol
 * the enclosing generic header introduced, as opposed to today's integer literal length.
 */
export function xarT12LenVarP(x: unknown, stbl: unknown, tpset: unknown): boolean {
  return (
    symbolp(x)
      ? (
        (!(x === null))
          ? (
            (!(al_eq(x, true)))
              ? (() => {
                const nm = stringDowncase(al_str(x));
                return (((!(tpset === null)) && tpset.has(nm)) ? true : xarAllTparamsHasP(nm, stbl));
              })()
              : null
          )
          : null
      )
      : null
  );
}

/** Symbolic or compound linear length of `(vec T L)` / `(pvec T L)`, or "" when none. */
export function xarT12VecTailLenSym(args: unknown, stbl: unknown, tpset: unknown): string {
  if ((pairp(args) && pairp(tail(args)) && (tail(tail(args)) === null))) {
    const slot = head(tail(args));
    if (al_truthy(xarT12LenVarP(slot, stbl, tpset))) {
      return al_str(slot);
    } else if (al_truthy(xarT21CompoundLenP(slot, stbl, tpset))) {
      return xarT21LenRawStr(slot);
    } else {
      return "";
    }
  } else {
    return "";
  }
}

/** Symbolic or compound linear length of a packed `(f64-vec L)`-style annotation, or "" when none. */
export function xarT12PrimVecLenSym(args: unknown, stbl: unknown, tpset: unknown): string {
  if ((pairp(args) && (tail(args) === null))) {
    const slot = head(args);
    if (al_truthy(xarT12LenVarP(slot, stbl, tpset))) {
      return al_str(slot);
    } else if (al_truthy(xarT21CompoundLenP(slot, stbl, tpset))) {
      return xarT21LenRawStr(slot);
    } else {
      return "";
    }
  } else {
    return "";
  }
}

/** `/ * len=N * /` provenance comment for a symbolic length, sanitized against block-comment breakout. */
export function xarT12LenCmtS(s: string): string {
  return (" /* len=" + xarCppSanitizeComment(s, true) + " */");
}

/** Comment spelling of a symbolic or compound vector length, pascal-casing variable identifiers while keeping compound forms intact. */
export function xarT12LenIdent(s: string, kw: unknown): string {
  return xarT21LenIdent(s, kw);
}

/**
 * Python, JavaScript, TypeScript and Rust spelling of a vector whose length is a header length
 * variable: erasable everywhere, so only the provenance tag each target can carry survives.
 */
export function xarT12SymLenStr(base: string, elem: string, tsArr: string, slen: string, lang: string, packed: boolean): string {
  const unsized = (al_truthy(packed) ? base : ("Vec<" + elem + ">"));
  if (al_equal(lang, "py")) {
    return ("Annotated[" + (al_truthy(packed) ? base : ("list[" + elem + "]")) + ", " + xarEscapeStr(slen) + "]");
  } else if (al_equal(lang, "js")) {
    if (al_truthy(packed)) {
      return base;
    } else {
      return ("Array<" + elem + ">");
    }
  } else if (al_equal(lang, "ts")) {
    return ((al_truthy(packed) ? base : tsArr) + xarT12LenCmtS(slen));
  } else {
    return (unsized + xarT12LenCmtS(slen));
  }
}

/**
 * Signature forms of a declaration (its parameter list and any `-> R`), the only places a length
 * variable may be used, so a same-named body local can never be mistaken for one.
 */
// local
function xarT12SigForms(form: unknown): unknown {
  if ((!(pairp(tail(form)) && pairp(tail(tail(form)))))) {
    return null;
  } else {
    const params = head(tail(tail(form)));
    const rest = tail(tail(tail(form)));
    const hasRet = (pairp(rest) && (symbolp(head(rest)) && (al_eq(head(rest), sym("->")) && pairp(tail(rest)))));
    if (al_truthy(hasRet)) {
      return [params, head(tail(rest))];
    } else {
      return [params];
    }
  }
}

/**
 * Split a form into its length slot (nil when it is not a length-indexed vector) and the subforms
 * still to walk, so `(f64-vec N)` and `(f64-vec (+ M N))` never file length variables as ordinary type uses.
 */
// local
function xarT12SplitLenSlot(f: unknown): unknown {
  const [_isb, hn] = xarStripBang(stringDowncase(al_str(head(f))));
  const args = tail(f);
  if ((al_truthy(xarPrimVecHeadP(hn)) &&
    pairp(args) &&
    (tail(args) === null) &&
    (symbolp(head(args)) || al_truthy(xarT21LenShapeP(head(args)))))) {
    return [head(args), null];
  } else if (((al_equal(hn, "vec") || al_equal(hn, "pvec")) &&
    pairp(args) &&
    pairp(tail(args)) &&
    (tail(tail(args)) === null) &&
    (symbolp(head(tail(args))) || al_truthy(xarT21LenShapeP(head(tail(args))))))) {
    return [head(tail(args)), [head(args)]];
  } else {
    return [null, f];
  }
}

/**
 * Collect the lowercased symbols a signature uses as a vector length and the ones it uses anywhere
 * else, the two sets that separate a length variable from an ordinary type variable.
 */
// local
function xarT12ScanLoop(stk: unknown, lens: unknown, others: unknown): unknown {
  if ((stk === null)) {
    return [lens, others];
  } else {
    const f = head(stk);
    const rem = tail(stk);
    if ((symbolp(f) && (!(f === null)) && (!(al_eq(f, true))))) {
      return xarT12ScanLoop(rem, lens, mapPut(others, stringDowncase(al_str(f)), true));
    } else if ((!(pairp(f) &&
      al_truthy(xarProperListP(f)) &&
      symbolp(head(f)) &&
      (!(head(f) === null)) &&
      (!(al_eq(head(f), true)))))) {
      return xarT12ScanLoop((pairp(f) ? xarPushListRev(f, rem) : rem), lens, others);
    } else {
      const [lslot, subs] = xarT12SplitLenSlot(f);
      return xarT12ScanLoop(xarPushListRev(subs, rem), ((lslot === null) ? lens : (symbolp(lslot) ? mapPut(lens, stringDowncase(al_str(lslot)), true) : xarT21CollectLenVars(lslot, lens))), others);
    }
  }
}

/** Keep the header parameters that occur only in length slots, in declaration order. */
// local
function xarT12PickLenTps(tps: unknown, lens: unknown, others: unknown, acc: unknown): unknown {
  if ((tps === null)) {
    return reverse(acc);
  } else if ((lens.has(head(tps)) && (!others.has(head(tps))))) {
    return xarT12PickLenTps(tail(tps), lens, others, cons(head(tps), acc));
  } else {
    return xarT12PickLenTps(tail(tps), lens, others, acc);
  }
}

/** Drop a declaration's length variables from the generic parameter list a target renders. */
export function xarT12StripLenTps(tps: unknown, lens: unknown, acc: unknown): unknown {
  if ((tps === null)) {
    return reverse(acc);
  } else if (al_truthy(xarStrInListP(head(tps), lens))) {
    return xarT12StripLenTps(tail(tps), lens, acc);
  } else {
    return xarT12StripLenTps(tail(tps), lens, cons(head(tps), acc));
  }
}

/**
 * Length variables of a declaration: the value type parameters it uses only as a vector length, an
 * erasable annotation Rust and Go could never infer at a call site if it stayed a generic parameter.
 */
export function xarT12LenTparams(form: unknown, tps: unknown): unknown {
  if ((tps === null)) {
    return null;
  } else {
    const [lens, others] = xarT12ScanLoop(xarT12SigForms(form), new Map(), new Map());
    return xarT12PickLenTps(tps, lens, others, null);
  }
}

/**
 * Re-admit erased length variables to the scoped type-parameter set, so `(f64-vec N)` still resolves
 * its length while no target declares `N` as a generic parameter.
 */
// local
function xarT12TpsetLensLoop(lens: unknown, m: unknown): unknown {
  if ((lens === null)) {
    return m;
  } else {
    return xarT12TpsetLensLoop(tail(lens), (m.has(head(lens)) ? m : mapPut(m, head(lens), head(lens))));
  }
}

/** Scoped type-parameter set extended with a declaration's erased length variables. */
export function xarT12TpsetWithLens(tpset: unknown, lens: unknown): unknown {
  if ((lens === null)) {
    return tpset;
  } else {
    return xarT12TpsetLensLoop(lens, ((tpset === null) ? new Map() : tpset));
  }
}

/** Atomic bases a refinement may constrain: the primitive types that take no type arguments. */
export function xarT12AtomicBaseP(nm: string): boolean {
  return (
    al_equal(nm, "i64") ||
    (
      al_equal(nm, "int") ||
      (
        al_equal(nm, "fixnum") ||
        (
          al_equal(nm, "num") ||
          (
            al_equal(nm, "number") ||
            (
              al_equal(nm, "f64") ||
              (
                al_equal(nm, "float") ||
                (
                  al_equal(nm, "bool") ||
                  (
                    al_equal(nm, "boolean") ||
                    (
                      al_equal(nm, "str") ||
                      (
                        al_equal(nm, "string") ||
                        (
                          al_equal(nm, "sym") ||
                          (
                            al_equal(nm, "symbol") ||
                            (al_equal(nm, "slice") || (al_equal(nm, "any") || al_equal(nm, "val")))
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

/**
 * A refinement base names a non-parameterized type: an atomic type, a 0-arity user type, or another
 * refinement alias.
 */
export function xarT12RefineBaseOkP(nm: string, stbl: unknown, modCtx: unknown): boolean {
  return al_or(xarT12AtomicBaseP(nm), () => xarHasZeroTypeInCtxP(nm, stbl, modCtx));
}

/**
 * Every element of a list is a pair: the shape that tells a refinement's predicates apart from the
 * length of `(vec T N)` and from a parameterized constructor's type arguments.
 */
// local
function xarT12AllPairsP(xs: unknown): boolean {
  if ((xs === null)) {
    return true;
  } else if ((pairp(xs) && pairp(head(xs)))) {
    return xarT12AllPairsP(tail(xs));
  } else {
    return null;
  }
}

/**
 * Recognize a refinement type expression `(Base b p1 p2 ...)`: at least three elements, a fresh
 * symbol binder, and pair predicates over it read as an implicit conjunction.
 */
export function xarT12RefineP(ty: unknown, stbl: unknown, modCtx: unknown): boolean {
  return (
    pairp(ty)
      ? (
        al_truthy(xarProperListP(ty))
          ? (
            (xarProperListLen(ty) >= 3n)
              ? (
                symbolp(head(ty))
                  ? (
                    (!(head(ty) === null))
                      ? (
                        (!(al_eq(head(ty), true)))
                          ? (
                            symbolp(head(tail(ty)))
                              ? (
                                (!(head(tail(ty)) === null))
                                  ? (
                                    (!(al_eq(head(tail(ty)), true)))
                                      ? (
                                        al_truthy(xarT12AllPairsP(tail(tail(ty))))
                                          ? xarT12RefineBaseOkP(stringDowncase(al_str(head(ty))), stbl, modCtx)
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

/** Base type a refinement constrains, the type every target actually represents. */
export function xarT12RefineBase(ty: unknown): unknown {
  return head(ty);
}

/**
 * Print one predicate back in Alien spelling, so each target's refinement note reads identically and
 * needs no target expression renderer.
 */
export function xarT12SexpStr(x: unknown): string {
  if ((x === null)) {
    return "nil";
  } else if (al_eq(x, true)) {
    return "t";
  } else if (stringp(x)) {
    return xarEscapeStr(x);
  } else if (symbolp(x)) {
    return al_str(x);
  } else if (pairp(x)) {
    return ("(" + xarT12SexpItems(x, null) + ")");
  } else {
    return al_str(x);
  }
}

/** Print the elements of a (possibly dotted) predicate list separated by single spaces. */
export function xarT12SexpItems(xs: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return stringJoin(reverse(acc), " ");
  } else if (pairp(xs)) {
    return xarT12SexpItems(tail(xs), cons(xarT12SexpStr(head(xs)), acc));
  } else {
    return stringJoin(reverse(cons((". " + xarT12SexpStr(xs)), acc)), " ");
  }
}

/** Join a refinement's predicates with commas, the implicit conjunction spelled out. */
// local
function xarT12PredsJoin(xs: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return stringJoin(reverse(acc), ", ");
  } else {
    return xarT12PredsJoin(tail(xs), cons(xarT12SexpStr(head(xs)), acc));
  }
}

/**
 * Human-readable refinement note (`refine p: (>= p 1), (<= p 65535)`) every target carries in the
 * form its syntax allows.
 */
export function xarT12RefineNote(ty: unknown): string {
  return ("refine " + al_str(head(tail(ty))) + ": " + xarT12PredsJoin(tail(tail(ty)), null));
}

/**
 * Attach a refinement note to its rendered base type: a Python `Annotated` tag, a block comment for
 * TypeScript, Rust, Go and C++20, and the bare base for JavaScript (its types live inside JSDoc,
 * which a nested block comment would close) and Erlang (which has no block comment at all).
 */
export function xarT12RefineDecorate(base: string, note: string, lang: string): string {
  if (al_equal(lang, "py")) {
    return ("Annotated[" + base + ", " + xarEscapeStr(note) + "]");
  } else if ((al_equal(lang, "js") || al_equal(lang, "erl"))) {
    return base;
  } else {
    return (base + " /* " + xarCppSanitizeComment(note, true) + " */");
  }
}

/**
 * Render a closed union for Python, JavaScript, TypeScript or Rust: an all-singleton union becomes
 * the target's own literal union, anything else keeps the existing member-by-member spelling.
 */
export function xarT12OrStr(args: unknown, lang: string, kw: unknown, env: unknown, stbl: unknown): string {
  const mems = xarFlattenOrArgs(args);
  const sn = xarT12SymUnionNames(mems);
  if ((!(sn === null))) {
    return xarT12SymUnionStr(sn, lang);
  } else {
    const ts = xarDedupStrs(xarRenderTypeListIn(mems, lang, kw, env, stbl, null));
    if ((ts === null)) {
      return xarRenderTypeIn(sym("any"), lang, kw, env, stbl);
    } else if ((tail(ts) === null)) {
      return head(ts);
    } else if (al_equal(lang, "py")) {
      return stringJoin(ts, " | ");
    } else if (al_equal(lang, "js")) {
      return ("(" + stringJoin(ts, " | ") + ")");
    } else if (al_equal(lang, "ts")) {
      return stringJoin(ts, " | ");
    } else {
      return ("AlienVal<(" + stringJoin(ts, ", ") + ")>");
    }
  }
}

/**
 * Value a non-exhaustive `case` chain falls back to: Rust's `None` cannot stand in for the arms' own
 * type, so a Rust chain ends in a diverging `unreachable!()` the way the Go view already panics.
 */
export function xarT12CaseFallback(lang: string): string {
  if (al_equal(lang, "rust")) {
    return "unreachable!(\"non-exhaustive case\")";
  } else {
    return xarLitNil(lang);
  }
}

/**
 * Record which typing names a Python view must import for one annotation: `Literal` for a singleton
 * symbol union, `Annotated` for a refinement.
 */
// local
function xarT12TyFlags(ty: unknown, stbl: unknown, modCtx: unknown, hasSym: unknown, hasRef: unknown): unknown {
  if (al_truthy(xarT12SymLitP(ty))) {
    return [true, hasRef];
  } else if (al_truthy(xarT12RefineP(ty, stbl, modCtx))) {
    return [hasSym, true];
  } else if ((pairp(ty) && al_truthy(xarProperListP(ty)))) {
    return xarT12TyFlagsList(tail(ty), stbl, modCtx, hasSym, hasRef);
  } else {
    return [hasSym, hasRef];
  }
}

/** Fold the typing-import scan across a type expression's arguments. */
export function xarT12TyFlagsList(tys: unknown, stbl: unknown, modCtx: unknown, hasSym: unknown, hasRef: unknown): unknown {
  if ((!pairp(tys))) {
    return [hasSym, hasRef];
  } else {
    const [s1, r1] = xarT12TyFlags(head(tys), stbl, modCtx, hasSym, hasRef);
    return xarT12TyFlagsList(tail(tys), stbl, modCtx, s1, r1);
  }
}

/**
 * Annotated type positions of one declaration (parameter and field types, `-> R`, alias targets),
 * the only places Wave-T12 types may appear, so a quoted value never triggers a typing import.
 */
// local
function xarT12DeclTys(f: unknown, acc: unknown): unknown {
  const hn = stringDowncase(al_str(head(f)));
  if ((al_equal(hn, "def") ||
    al_equal(hn, "def-") ||
    al_equal(hn, "defun") ||
    al_equal(hn, "defun-local"))) {
    return xarT12ItemTys(xarT12SigForms(f), acc);
  } else if ((al_equal(hn, "struct") || al_equal(hn, "defstruct"))) {
    if (pairp(tail(tail(f)))) {
      return xarT12ItemTys(tail(tail(f)), acc);
    } else {
      return acc;
    }
  } else if (al_equal(hn, "data")) {
    return xarT12VariantTys(tail(tail(f)), acc);
  } else if ((al_equal(hn, "lambda") || al_equal(hn, "bind"))) {
    if (pairp(tail(f))) {
      return xarT12ItemTys([head(tail(f))], acc);
    } else {
      return acc;
    }
  } else if (al_equal(hn, "type")) {
    if ((pairp(tail(f)) && pairp(tail(tail(f))))) {
      return cons(head(tail(tail(f))), acc);
    } else {
      return acc;
    }
  } else {
    return acc;
  }
}

/**
 * Harvest the annotated type of each `(name Type)` item, descending one level into parameter and
 * field lists while leaving a bare `(x)` or untyped binder alone.
 */
export function xarT12ItemTys(items: unknown, acc: unknown): unknown {
  if ((!pairp(items))) {
    return acc;
  } else if ((pairp(head(items)) && al_truthy(xarProperListP(head(items))))) {
    return xarT12ItemTys(tail(items), xarT12ItemTys(head(items), acc));
  } else if ((pairp(head(items)) && symbolp(head(head(items))))) {
    return xarT12ItemTys(tail(items), acc);
  } else {
    return xarT12ItemTys(tail(items), cons(head(items), acc));
  }
}

/** Harvest every `data` variant's field types. */
export function xarT12VariantTys(vars: unknown, acc: unknown): unknown {
  if ((!pairp(vars))) {
    return acc;
  } else {
    return xarT12VariantTys(tail(vars), ((pairp(head(vars)) && pairp(tail(head(vars)))) ? xarT12ItemTys(tail(head(vars)), acc) : acc));
  }
}

/**
 * Walk every form for Wave-T12 annotations, so the Python view imports `Literal` and `Annotated`
 * exactly when a singleton union or a refinement needs the name.
 */
// local
function xarT12FlagsLoop(stk: unknown, stbl: unknown, hasSym: unknown, hasRef: unknown): unknown {
  if ((!pairp(stk))) {
    return [hasSym, hasRef];
  } else {
    const f = head(stk);
    const rem = tail(stk);
    if ((!pairp(f))) {
      return xarT12FlagsLoop(rem, stbl, hasSym, hasRef);
    } else {
      const tys = (
        (symbolp(head(f)) && (!(head(f) === null)) && (!(al_eq(head(f), true))))
          ? xarT12DeclTys(f, null)
          : null
      );
      const [s1, r1] = xarT12TyFlagsList(tys, stbl, new Map(), hasSym, hasRef);
      return xarT12FlagsLoop(xarPushListRev(f, rem), stbl, s1, r1);
    }
  }
}

/**
 * Flag a program that annotates a singleton symbol union or a refinement anywhere, the two
 * Wave-T12 shapes whose Python spelling needs a `typing` import.
 */
export function xarT12PrescanFlags(forms: unknown, stbl: unknown): unknown {
  const [hasSym, hasRef] = xarT12FlagsLoop([forms], stbl, null, null);
  const s1 = (al_truthy(hasSym) ? mapPut(stbl, "__has_sym_lit", true) : stbl);
  if (al_truthy(hasRef)) {
    return mapPut(s1, "__has_refine", true);
  } else {
    return s1;
  }
}

/** True when any field in `fields` has a different lowercase key than `klow` that sanitizes to the same `kstem`. */
export function xarT15KstemCollP(fields: unknown, klow: string, kstem: string, kw: unknown): boolean {
  if ((!pairp(fields))) {
    return null;
  } else if (al_truthy((() => {
    const k2 = al_str(head(head(fields)));
    return (
      al_bool((!(al_equal(stringDowncase(k2), klow)))) &&
      al_equal(xarPascalIdent(al_sub(k2, 1n, al_len(k2)), kw), kstem)
    );
  })())) {
    return true;
  } else {
    return xarT15KstemCollP(tail(fields), klow, kstem, kw);
  }
}

/** Bind `match` pattern variables into `st`, using ADT variant field types when known and shadowing outer bindings. */
export function xarT15MatchPatSt(pat: unknown, st: unknown): unknown {
  if ((symbolp(pat) && (!(pat === null)) && (!(al_eq(pat, true))))) {
    const low = stringDowncase(al_str(pat));
    if ((al_equal(low, "_") || al_equal(low, "else"))) {
      return st;
    } else {
      return xarT15Var(st, pat, null);
    }
  } else if ((pairp(pat) && symbolp(head(pat)) && (!(head(pat) === null)))) {
    const sig = xarT15Find(
      (st.get("registry") ?? null),
      "sig/",
      head(pat),
      (st.get("scope") ?? null),
      (st.get("imports") ?? null)
    );
    return xarT15MatchPatFields(tail(pat), (al_truthy(sig) ? head(tail(sig)) : null), st);
  } else {
    return st;
  }
}

/** Bind constructor pattern field variables to their variant field types (or nil when untyped/nested). */
// local
function xarT15MatchPatFields(ps: unknown, ftys: unknown, st: unknown): unknown {
  if ((!pairp(ps))) {
    return st;
  } else {
    const p = head(ps);
    const ft = (pairp(ftys) ? head(ftys) : null);
    return xarT15MatchPatFields(tail(ps), (pairp(ftys) ? tail(ftys) : null), (
      (symbolp(p) &&
        (!(p === null)) &&
        (!(al_eq(p, true))) &&
        (!(al_equal(stringDowncase(al_str(p)), "_"))))
        ? xarT15Var(st, p, ft)
        : xarT15MatchPatSt(p, st)
    ));
  }
}

