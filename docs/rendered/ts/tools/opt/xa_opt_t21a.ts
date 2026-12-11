// [Alien pure view (ts) | 6 fns, 0 structs | 0 effectful]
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
function al_sub(s: any, i: any, j: any): any { // sub: byte-string slice. APPROXIMATE: a cut inside a multi-byte character decodes to U+FFFD (JS strings cannot hold raw bytes)
  if (typeof s !== "string") return s.slice(al_idx(i), al_idx(j));
  return new TextDecoder().decode(al_bytes(s).slice(al_idx(i), al_idx(j)));
}

/** Extract the lowercased field name of a `(newtype Hdr Base [field])` form (default `"val"`), or nil if invalid. */
export function xaoT21aFieldName(f: unknown): unknown {
  const n = xaoProperListLen(f);
  if ((n === 3n)) {
    return "val";
  } else if (((n === 4n) && al_truthy(xaoNonNilSymP(nth(3n, f))))) {
    const fn = stringDowncase(al_str(nth(3n, f)));
    if (((al_len(fn) === 0n) || al_equal(fn, "_") || al_equal(fn, "p") || al_truthy(xaoStrHasSlash(fn)))) {
      return null;
    } else {
      return fn;
    }
  } else {
    return null;
  }
}

/** Validate the syntactic shape of a `(newtype Hdr Base [field])` declaration and return `#(ok name entry)`. */
export function xaoT21aCollectEntry(f: unknown, seen: unknown): readonly unknown[] {
  const fn = xaoT21aFieldName(f);
  if (((fn === null) || (!al_truthy(xaoTypeHdrValidP(head(tail(f))))))) {
    return [null, "", null];
  } else {
    const hdr = head(tail(f));
    const name = stringDowncase(al_str(xaoTypeHdrName(hdr)));
    const aps = xaoLowerSymsLoop(xaoTypeHdrParams(hdr), null);
    const ent = [sym("nominal"), aps, nth(2n, f), sym("newtype")];
    if ((al_truthy(xaoReservedTypeAliasNameP(name)) ||
      al_truthy(xaoStrHasSlash(name)) ||
      seen.has(name))) {
      return [null, "", null];
    } else {
      return [true, name, ent];
    }
  }
}

/** True when `s` is `!<name>` naming a declared 0-arity newtype in `cur-al` (for affine newtype params like `!Buf`). */
export function xaoT21aBangNewtypeP(s: string, curAl: unknown): boolean {
  return (
    (!(curAl === null))
      ? (
        (al_len(s) > 1n)
          ? (
            (al_at(s, 0n) === 33n)
              ? (() => {
                const tail_2 = al_sub(s, 1n, al_len(s));
                return (
                  curAl.has(tail_2)
                    ? (() => {
                      const ent = (curAl.get(tail_2) ?? null);
                      return (
                        vecp(ent) &&
                        (
                          al_bool((al_len(ent) >= 4n)) &&
                          (
                            al_eq(al_at(ent, 0n), sym("nominal")) &&
                            (al_eq(al_at(ent, 3n), sym("newtype")) && al_bool((al_at(ent, 1n) === null)))
                          )
                        )
                      );
                    })()
                    : null
                );
              })()
              : null
          )
          : null
      )
      : null
  );
}

/** Validate a newtype's base type expression under its header's `(tpset, epset)` and `aliases` scope. */
export function xaoT21aValidateBase(base: unknown, tpset: unknown, epset: unknown, aliases: unknown): boolean {
  return xaoTypeExprLoopEffCtx([[base, null, null, new Map(), 0n, null]], tpset, epset, true, aliases);
}

/** Record the type name and generated helpers (`make-<n>`, `<n>-p`, `<n>-<field>`, `<n>-with-<field>`) in the shadow set. */
export function xaoT21aShadowNewtype(f: unknown, acc: XaoUniqShadowSet): XaoUniqShadowSet {
  const snSym = xaoTypeHdrName(head(tail(f)));
  const fn = xaoT21aFieldName(f);
  if (((snSym === null) || (fn === null))) {
    return acc;
  } else {
    const sn = al_str(snSym);
    const m1: XaoUniqShadowSet = xaoPutSymType(acc, snSym);
    const m2: XaoUniqShadowSet = xaoPutSymBoth(m1, stringToSymbol(("make-" + sn)));
    const m3: XaoUniqShadowSet = xaoPutSymBoth(m2, stringToSymbol((sn + "-p")));
    const m4: XaoUniqShadowSet = xaoPutSymBoth(m3, stringToSymbol((sn + "-" + fn)));
    return xaoPutSymBoth(m4, stringToSymbol((sn + "-with-" + fn)));
  }
}

/** Record fail-closed taint on `<n>-<field>` when a newtype's base resolves to `int` or `num`. */
export function xaoT21aTaintNewtype(f: unknown, acc: XaoSymAnyMap, aliases: unknown): XaoSymAnyMap {
  const snSym = xaoTypeHdrName(head(tail(f)));
  const fn = xaoT21aFieldName(f);
  if (((snSym === null) || (fn === null))) {
    return acc;
  } else {
    const sn = stringDowncase(al_str(snSym));
    const kind = xaoDeclResultTaintKindAl(nth(2n, f), aliases);
    if ((kind === null)) {
      return acc;
    } else {
      return xaoTaintsPutSym(acc, stringToSymbol((sn + "-" + fn)), kind);
    }
  }
}

