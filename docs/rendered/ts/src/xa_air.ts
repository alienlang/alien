// [Alien pure view (ts) | 546 fns, 0 structs | 0 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s: string): symbol => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
const al_str = (x: any): string => (typeof x === "symbol" ? (Symbol.keyFor(x) ?? x.description ?? "") : (x === null ? "nil" : (x === true ? "t" : (x === false ? "nil" : String(x))))); // str: symbols by name, nil/bool as nil/t, integers without n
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

/** List of AIR identifiers, names, tokens, or verifier diagnostic messages. */
export type XaAirStrList = readonly string[];

/** List of AIR integer block IDs or indices. */
export type XaAirIntList = readonly bigint[];

/** String-to-string AIR lookup map alias. */
export type XaAirStrMap = ReadonlyMap<string, string>;

/** String-to-integer AIR index map alias (e.g., block-name to block-ID maps). */
export type XaAirIdMap = ReadonlyMap<string, bigint>;

/** String membership set alias for AIR passes. */
export type XaAirSet = ReadonlyMap<string, boolean>;

/** Integer membership set alias for AIR CFG and verifier passes. */
export type XaAirIntSet = ReadonlyMap<bigint, boolean>;

/** Pair of fixnum integers for AIR bounds and counts. */
export type XaAirIntPair = [bigint, bigint];

/** Tagged AIR parse/verify result pair: `(t . val)` on success, `(nil . msg)` on error. */
export type XaAirRes = [unknown, unknown];

/** Checked unary mapping function type for AIR list transformers. */
export type XaAirMapper<A, B> = ((a0: A) => B);

/** Wraps a successful AIR parse or verification result in a (t . value) pair. */
export function xaAirOk(v: unknown): XaAirRes {
  return cons(true, v);
}

/** Constructs a tagged AIR error result (nil . msg) for uniform failure propagation. */
export function xaAirErr(msg: unknown): XaAirRes {
  return cons(null, msg);
}

/** Tests whether an AIR result pair represents an error (car is nil). */
export function xaAirErrP(res: XaAirRes): boolean {
  return al_bool((head(res) === null));
}

/**
 * Converts a Lisp list into a fixed-length vector, handling the empty-list case. Lists of up to 16 elements build the
 * vector with one direct `vec` call: `apply` on the variadic `vec` walks the list twice and allocates twice.
 */
export function xaAirListToVec(xs: readonly unknown[]): readonly unknown[] {
  if ((xs === null)) {
    return [];
  } else {
    const t1 = tail(xs);
    if ((t1 === null)) {
      return [head(xs)];
    } else {
      const t2 = tail(t1);
      if ((t2 === null)) {
        return [head(xs), head(t1)];
      } else {
        const t3 = tail(t2);
        if ((t3 === null)) {
          return [head(xs), head(t1), head(t2)];
        } else {
          const t4 = tail(t3);
          if ((t4 === null)) {
            return [head(xs), head(t1), head(t2), head(t3)];
          } else {
            const t5 = tail(t4);
            if ((t5 === null)) {
              return [head(xs), head(t1), head(t2), head(t3), head(t4)];
            } else {
              const t6 = tail(t5);
              if ((t6 === null)) {
                return [head(xs), head(t1), head(t2), head(t3), head(t4), head(t5)];
              } else {
                const t7 = tail(t6);
                if ((t7 === null)) {
                  return [head(xs), head(t1), head(t2), head(t3), head(t4), head(t5), head(t6)];
                } else if ((tail(t7) === null)) {
                  return [head(xs), head(t1), head(t2), head(t3), head(t4), head(t5), head(t6), head(t7)];
                } else {
                  return xaAirListToVecLong(xs, tail(t7));
                }
              }
            }
          }
        }
      }
    }
  }
}

/**
 * xa-air-list-to-vec for a list of more than 8 elements (`t8`: the cell of its ninth): one direct `vec` call up to 16
 * elements, `apply` beyond.
 */
export function xaAirListToVecLong(xs: readonly unknown[], t8: unknown): readonly unknown[] {
  const c1 = tail(xs);
  const c2 = tail(c1);
  const c3 = tail(c2);
  const c4 = tail(c3);
  const c5 = tail(c4);
  const c6 = tail(c5);
  const c7 = tail(c6);
  const t9 = tail(t8);
  if ((t9 === null)) {
    return [head(xs), head(c1), head(c2), head(c3), head(c4), head(c5), head(c6), head(c7), head(t8)];
  } else {
    const t10 = tail(t9);
    if ((t10 === null)) {
      return [head(xs), head(c1), head(c2), head(c3), head(c4), head(c5), head(c6), head(c7), head(t8), head(t9)];
    } else {
      const t11 = tail(t10);
      if ((t11 === null)) {
        return [
          head(xs),
          head(c1),
          head(c2),
          head(c3),
          head(c4),
          head(c5),
          head(c6),
          head(c7),
          head(t8),
          head(t9),
          head(t10)
        ];
      } else {
        const t12 = tail(t11);
        if ((t12 === null)) {
          return [
            head(xs),
            head(c1),
            head(c2),
            head(c3),
            head(c4),
            head(c5),
            head(c6),
            head(c7),
            head(t8),
            head(t9),
            head(t10),
            head(t11)
          ];
        } else {
          const t13 = tail(t12);
          if ((t13 === null)) {
            return [
              head(xs),
              head(c1),
              head(c2),
              head(c3),
              head(c4),
              head(c5),
              head(c6),
              head(c7),
              head(t8),
              head(t9),
              head(t10),
              head(t11),
              head(t12)
            ];
          } else {
            const t14 = tail(t13);
            if ((t14 === null)) {
              return [
                head(xs),
                head(c1),
                head(c2),
                head(c3),
                head(c4),
                head(c5),
                head(c6),
                head(c7),
                head(t8),
                head(t9),
                head(t10),
                head(t11),
                head(t12),
                head(t13)
              ];
            } else {
              const t15 = tail(t14);
              if ((t15 === null)) {
                return [
                  head(xs),
                  head(c1),
                  head(c2),
                  head(c3),
                  head(c4),
                  head(c5),
                  head(c6),
                  head(c7),
                  head(t8),
                  head(t9),
                  head(t10),
                  head(t11),
                  head(t12),
                  head(t13),
                  head(t14)
                ];
              } else if ((tail(t15) === null)) {
                return [
                  head(xs),
                  head(c1),
                  head(c2),
                  head(c3),
                  head(c4),
                  head(c5),
                  head(c6),
                  head(c7),
                  head(t8),
                  head(t9),
                  head(t10),
                  head(t11),
                  head(t12),
                  head(t13),
                  head(t14),
                  head(t15)
                ];
              } else {
                return vec(...xs);
              }
            }
          }
        }
      }
    }
  }
}

/** Tail-recursively maps a unary function over a list into an accumulator, preserving order. */
export function xaAirMapListLoop<A, B>(f: XaAirMapper<A, B>, xs: readonly A[], acc: readonly B[]): readonly B[] {
  if ((xs === null)) {
    return reverse(acc);
  } else {
    return xaAirMapListLoop(f, tail(xs), cons(f(head(xs)), acc));
  }
}

/** Validates that an S-expression is nil-terminated rather than an improper dotted pair. */
export function xaAirProperListP(xs: unknown): boolean {
  if ((xs === null)) {
    return true;
  } else if (pairp(xs)) {
    return xaAirProperListP(tail(xs));
  } else {
    return null;
  }
}

/** Normalizes a non-empty symbol or string into an AIR identifier string (downcasing strings). */
export function xaAirIdentStr(x: unknown): unknown {
  if (symbolp(x)) {
    const s = symbolToString(x);
    if ((al_len(s) > 0n)) {
      return s;
    } else {
      return null;
    }
  } else if (stringp(x)) {
    if ((al_len(x) > 0n)) {
      return stringDowncase(x);
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/** Extracts a valid SSA value identifier, rejecting empty names and the reserved boolean t. */
export function xaAirValIdentStr(x: unknown): unknown {
  const s = xaAirIdentStr(x);
  if (((s === null) || al_equal(s, "t"))) {
    return null;
  } else {
    return s;
  }
}

/** Formats a symbol name for canonical AIR printing, bar-escaping nil and t so they round-trip. */
export function xaAirSymRepr(s: unknown): string {
  if ((!stringp(s))) {
    return xaStdFormatSexp(s);
  } else {
    const low = stringDowncase(s);
    if ((al_equal(low, "nil") || al_equal(low, "t"))) {
      return xaStdSymBarEsc(s, 0n, al_len(s), ["|"]);
    } else {
      return xaStdSymRepr(s);
    }
  }
}

/** Tests whether an ASCII byte code is a valid hexadecimal digit (0-9, a-f, A-F). */
export function xaAirHexCharP(c: bigint): boolean {
  return (
    (al_bool((c >= 48n)) && al_bool((c <= 57n))) ||
    ((al_bool((c >= 97n)) && al_bool((c <= 102n))) || (al_bool((c >= 65n)) && al_bool((c <= 70n))))
  );
}

/** Tail-recursively checks that all remaining characters from the given index are hex digits. */
export function xaAirHexDigitsLoop(s: string, i: bigint, n: bigint): boolean {
  if ((i >= n)) {
    return true;
  } else if (al_truthy(xaAirHexCharP(al_at(s, i)))) {
    return xaAirHexDigitsLoop(s, al_wrap((i + 1n)), n);
  } else {
    return null;
  }
}

/** Recognizes #x... / #X... hexadecimal float bit-pattern immediates of 1 to 16 digits. */
export function xaAirHexImmP(s: string): boolean {
  const n = al_len(s);
  if (((n < 3n) || (n > 18n))) {
    return null;
  } else {
    const c0 = al_at(s, 0n);
    const c1 = al_at(s, 1n);
    if (((c0 === 35n) && ((c1 === 120n) || (c1 === 88n)))) {
      return xaAirHexDigitsLoop(s, 2n, n);
    } else {
      return null;
    }
  }
}

/** Tail-recursively accumulates string tokens separated by single spaces in reverse order. */
export function xaAirJoinSpLoop(xs: XaAirStrList, acc: XaAirStrList): string {
  if ((xs === null)) {
    return xaJoinRev(acc);
  } else {
    const nxt = tail(xs);
    if ((nxt === null)) {
      return xaJoinRev(cons(head(xs), acc));
    } else {
      return xaAirJoinSpLoop(nxt, cons(" ", cons(head(xs), acc)));
    }
  }
}

/** Joins a list of string tokens with single spaces for canonical AIR rendering. */
export function xaAirJoinSp(xs: XaAirStrList): string {
  if ((xs === null)) {
    return "";
  } else {
    return xaAirJoinSpLoop(xs, null);
  }
}

/** Module: (list 'air-mod name data funcs attrs) */
export function xaAirMkMod(name: unknown, data: unknown, funcs: unknown, attrs: unknown): unknown {
  return [sym("air-mod"), name, data, funcs, attrs];
}

/** Extracts the module name string from an air-mod record. */
export function xaAirModName(m: unknown): unknown {
  return nth(1n, m);
}

/** Extracts the list of static data definitions from an air-mod record. */
export function xaAirModData(m: unknown): unknown {
  return nth(2n, m);
}

/** Extracts the list of air-fn function records from an air-mod record. */
export function xaAirModFuncs(m: unknown): unknown {
  return nth(3n, m);
}

/** Extracts the module-level attribute list from an air-mod record. */
export function xaAirModAttrs(m: unknown): unknown {
  return nth(3n, (pairp(m) ? tail(m) : null));
}

/** Function: (list 'air-fn name params rets effects caps blocks valtbl valord blkidx attrs) */
export function xaAirMkFn(name: unknown, params: unknown, rets: unknown, effects: unknown, caps: unknown, blocks: unknown, valtbl: unknown, valord: unknown, blkidx: unknown, attrs: unknown): unknown {
  return [sym("air-fn"), name, params, rets, effects, caps, blocks, valtbl, valord, blkidx, attrs];
}

/** Extracts the function symbol name from an air-fn record. */
export function xaAirFnName(f: unknown): unknown {
  return nth(1n, f);
}

/** Extracts the parameter specification list from an air-fn record. */
export function xaAirFnParams(f: unknown): unknown {
  return nth(2n, f);
}

/** Extracts the declared return type list from an air-fn record. */
export function xaAirFnRets(f: unknown): unknown {
  return nth(3n, f);
}

/** Extracts the declared effect bitmask from an air-fn record. */
export function xaAirFnEffects(f: unknown): unknown {
  return nth(3n, (pairp(f) ? tail(f) : null));
}

/** Extracts the declared capability bitmask from an air-fn record. */
export function xaAirFnCaps(f: unknown): unknown {
  const t1 = (pairp(f) ? tail(f) : null);
  const t2 = (pairp(t1) ? tail(t1) : null);
  return nth(3n, t2);
}

/** Extracts the ordered list of air-blk basic blocks from an air-fn record. */
export function xaAirFnBlocks(f: unknown): unknown {
  const t1 = (pairp(f) ? tail(f) : null);
  const t2 = (pairp(t1) ? tail(t1) : null);
  const t3 = (pairp(t2) ? tail(t2) : null);
  return nth(3n, t3);
}

/** Extracts the SSA value table mapping names to type and definition metadata. */
export function xaAirFnValtbl(f: unknown): unknown {
  const t1 = (pairp(f) ? tail(f) : null);
  const t2 = (pairp(t1) ? tail(t1) : null);
  const t3 = (pairp(t2) ? tail(t2) : null);
  const t4 = (pairp(t3) ? tail(t3) : null);
  return nth(3n, t4);
}

/** Extracts the canonical definition-order list of SSA value names in a function. */
export function xaAirFnValord(f: unknown): unknown {
  const t1 = (pairp(f) ? tail(f) : null);
  const t2 = (pairp(t1) ? tail(t1) : null);
  const t3 = (pairp(t2) ? tail(t2) : null);
  const t4 = (pairp(t3) ? tail(t3) : null);
  const t5 = (pairp(t4) ? tail(t4) : null);
  return nth(3n, t5);
}

/** Extracts the block-name-to-index map used for fast CFG target lookups. */
export function xaAirFnBlkidx(f: unknown): unknown {
  const t1 = (pairp(f) ? tail(f) : null);
  const t2 = (pairp(t1) ? tail(t1) : null);
  const t3 = (pairp(t2) ? tail(t2) : null);
  const t4 = (pairp(t3) ? tail(t3) : null);
  const t5 = (pairp(t4) ? tail(t4) : null);
  const t6 = (pairp(t5) ? tail(t5) : null);
  return nth(3n, t6);
}

/** Extracts the function-level attribute list from an air-fn record. */
export function xaAirFnAttrs(f: unknown): unknown {
  const t1 = (pairp(f) ? tail(f) : null);
  const t2 = (pairp(t1) ? tail(t1) : null);
  const t3 = (pairp(t2) ? tail(t2) : null);
  const t4 = (pairp(t3) ? tail(t3) : null);
  const t5 = (pairp(t4) ? tail(t4) : null);
  const t6 = (pairp(t5) ? tail(t5) : null);
  const t7 = (pairp(t6) ? tail(t6) : null);
  return nth(3n, t7);
}

/** Block: (list 'air-blk id name params insts term attrs). Share the immutable empty attribute tail. */
export function xaAirMkBlk(id: unknown, name: unknown, params: unknown, insts: unknown, term: unknown, attrs: unknown): unknown {
  return cons(
    sym("air-blk"),
    cons(id, cons(name, cons(params, cons(insts, cons(term, ((attrs === null) ? [null] : [attrs]))))))
  );
}

/** Extracts the numeric block index from an air-blk record. */
export function xaAirBlkId(b: unknown): unknown {
  return nth(1n, b);
}

/** Extracts the label string from an air-blk record. */
export function xaAirBlkName(b: unknown): unknown {
  return nth(2n, b);
}

/** Extracts the block-argument (SSA phi) parameter list from an air-blk record. */
export function xaAirBlkParams(b: unknown): unknown {
  return nth(3n, b);
}

/** Extracts the sequential air-inst instruction list from an air-blk record. */
export function xaAirBlkInsts(b: unknown): unknown {
  return nth(3n, (pairp(b) ? tail(b) : null));
}

/** Extracts the terminating air-term record that ends a basic block. */
export function xaAirBlkTerm(b: unknown): unknown {
  const t1 = (pairp(b) ? tail(b) : null);
  const t2 = (pairp(t1) ? tail(t1) : null);
  return nth(3n, t2);
}

/** Extracts the block-level attribute list from an air-blk record. */
export function xaAirBlkAttrs(b: unknown): unknown {
  const t1 = (pairp(b) ? tail(b) : null);
  const t2 = (pairp(t1) ? tail(t1) : null);
  const t3 = (pairp(t2) ? tail(t2) : null);
  return nth(3n, t3);
}

/** Inst: (list 'air-inst dsts op args facts src attrs). Reuse absent metadata tails. */
export function xaAirMkInst(dsts: unknown, op: unknown, args: unknown, facts: unknown, src: unknown, attrs: unknown): unknown {
  const tail_2 = ((!(attrs === null)) ? [facts, src, attrs] : ((!(src === null)) ? cons(facts, cons(src, [null])) : ((!(facts === null)) ? cons(facts, [null, null]) : [null, null, null])));
  return cons(sym("air-inst"), cons(dsts, cons(op, cons(args, tail_2))));
}

/** Extracts the list of (name type) SSA destinations defined by an instruction. */
export function xaAirInstDsts(ins: unknown): unknown {
  return nth(1n, ins);
}

/** Extracts the operation mnemonic string from an air-inst record. */
export function xaAirInstOp(ins: unknown): unknown {
  return nth(2n, ins);
}

/** Extracts the parsed operand list from an air-inst record. */
export function xaAirInstArgs(ins: unknown): unknown {
  return nth(3n, ins);
}

/** Extracts the refinement facts attached to an instruction's result. */
export function xaAirInstFacts(ins: unknown): unknown {
  return nth(3n, (pairp(ins) ? tail(ins) : null));
}

/** Extracts the optional source-location span tag from an air-inst record. */
export function xaAirInstSrc(ins: unknown): unknown {
  const t1 = (pairp(ins) ? tail(ins) : null);
  const t2 = (pairp(t1) ? tail(t1) : null);
  return nth(3n, t2);
}

/** Extracts the trailing (key value) attribute alist from an air-inst record. */
export function xaAirInstAttrs(ins: unknown): unknown {
  const t1 = (pairp(ins) ? tail(ins) : null);
  const t2 = (pairp(t1) ? tail(t1) : null);
  const t3 = (pairp(t2) ? tail(t2) : null);
  return nth(3n, t3);
}

/** Term: (list 'air-term op args src attrs). Reuse absent metadata tails. */
export function xaAirMkTerm(op: unknown, args: unknown, src: unknown, attrs: unknown): unknown {
  const tail_2 = ((!(attrs === null)) ? [src, attrs] : ((!(src === null)) ? cons(src, [null]) : [null, null]));
  return cons(sym("air-term"), cons(op, cons(args, tail_2)));
}

/** Extracts the terminator mnemonic string from an air-term record. */
export function xaAirTermOp(tm: unknown): unknown {
  return nth(1n, tm);
}

/** Extracts the parsed operand and branch-target list from an air-term record. */
export function xaAirTermArgs(tm: unknown): unknown {
  return nth(2n, tm);
}

/** Extracts the optional source-location span tag from an air-term record. */
export function xaAirTermSrc(tm: unknown): unknown {
  return nth(3n, tm);
}

/** Extracts the trailing (key value) attribute alist from an air-term record. */
export function xaAirTermAttrs(tm: unknown): unknown {
  return nth(3n, (pairp(tm) ? tail(tm) : null));
}

/** Maximum object byte size (32 KiB) eligible for young-generation nursery allocation. */
export function xaAirYoungMax(): bigint {
  return 32768n;
}

/** Maps each AIR scalar type name to its byte width (0 for b1, -1 if unknown). */
export function xaAirScalarTypeBytes(ty: string): bigint {
  if (al_equal(ty, "val")) {
    return 8n;
  } else if (al_equal(ty, "i64")) {
    return 8n;
  } else if (al_equal(ty, "f64")) {
    return 8n;
  } else if (al_equal(ty, "ptr")) {
    return 8n;
  } else if (al_equal(ty, "i32")) {
    return 4n;
  } else if (al_equal(ty, "f32")) {
    return 4n;
  } else if (al_equal(ty, "i16")) {
    return 2n;
  } else if (al_equal(ty, "i8")) {
    return 1n;
  } else if (al_equal(ty, "b1")) {
    return 0n;
  } else {
    return -1n;
  }
}

/** Tests whether a scalar type is a valid SIMD vector lane element (i8..i64, f32, f64). */
export function xaAirVecElemTypeP(ty: string): boolean {
  return (
    al_equal(ty, "i64") ||
    (
      al_equal(ty, "i32") ||
      (al_equal(ty, "i16") || (al_equal(ty, "i8") || (al_equal(ty, "f64") || al_equal(ty, "f32"))))
    )
  );
}

/** Validates that an AIR type is a known scalar or a (vec elem lanes) with 1..65536 lanes. */
export function xaAirTypeValidP(ty: unknown): boolean {
  if (stringp(ty)) {
    return al_bool((xaAirScalarTypeBytes(ty) >= 0n));
  } else if ((pairp(ty) &&
    al_equal(head(ty), sym("vec")) &&
    pairp(tail(ty)) &&
    pairp(tail(tail(ty))) &&
    (tail(tail(tail(ty))) === null))) {
    const elem = nth(1n, ty);
    const lanes = nth(2n, ty);
    return (
      stringp(elem)
        ? (
          al_truthy(xaAirVecElemTypeP(elem))
            ? (numberp(lanes) && (al_bool((lanes >= 1n)) && al_bool((lanes <= 65536n))))
            : null
        )
        : null
    );
  } else {
    return null;
  }
}

/** Checks structural equality between two normalized AIR scalar or vector types. */
export function xaAirTypeEqP(t1: unknown, t2: unknown): boolean {
  if ((stringp(t1) && stringp(t2))) {
    return al_equal(t1, t2);
  } else if ((pairp(t1) && pairp(t2) && al_equal(head(t1), sym("vec")) && al_equal(head(t2), sym("vec")))) {
    return (al_equal(nth(1n, t1), nth(1n, t2)) && al_equal(nth(2n, t1), nth(2n, t2)));
  } else {
    return null;
  }
}

/** Computes the total storage size in bytes for a scalar or SIMD vector AIR type. */
export function xaAirTypeBytes(ty: unknown): bigint {
  if (stringp(ty)) {
    const b = xaAirScalarTypeBytes(ty);
    if ((b >= 0n)) {
      return b;
    } else {
      return 0n;
    }
  } else if ((pairp(ty) &&
    al_equal(head(ty), sym("vec")) &&
    pairp(tail(ty)) &&
    pairp(tail(tail(ty))) &&
    (tail(tail(tail(ty))) === null))) {
    const eb = (stringp(nth(1n, ty)) ? xaAirScalarTypeBytes(nth(1n, ty)) : -1n);
    const lanes = nth(2n, ty);
    if (((eb > 0n) && numberp(lanes) && (lanes >= 1n) && (lanes <= 65536n))) {
      return (eb * lanes);
    } else {
      return 0n;
    }
  } else {
    return 0n;
  }
}

/** Maps a canonical AIR effect name (read..noreturn) to its single-bit mask value. */
export function xaAirEffBit(name: string): bigint {
  if (al_equal(name, "read")) {
    return 1n;
  } else if (al_equal(name, "write")) {
    return 2n;
  } else if (al_equal(name, "alloc")) {
    return 4n;
  } else if (al_equal(name, "move")) {
    return 8n;
  } else if (al_equal(name, "hp")) {
    return 16n;
  } else if (al_equal(name, "trap")) {
    return 32n;
  } else if (al_equal(name, "div")) {
    return 64n;
  } else if (al_equal(name, "sync")) {
    return 128n;
  } else if (al_equal(name, "noreturn")) {
    return 256n;
  } else {
    return 0n;
  }
}

/** Decodes a 9-bit effect bitmask into its canonical ordered list of effect names. */
export function xaAirEffNames(mask: unknown): XaAirStrList {
  if (((!numberp(mask)) || (mask < 0n) || (mask > 511n))) {
    return null;
  } else {
    const e8 = ((!(al_equal((mask & 256n), 0n))) ? ["noreturn"] : null);
    const e7 = ((!(al_equal((mask & 128n), 0n))) ? cons("sync", e8) : e8);
    const e6 = ((!(al_equal((mask & 64n), 0n))) ? cons("div", e7) : e7);
    const e5 = ((!(al_equal((mask & 32n), 0n))) ? cons("trap", e6) : e6);
    const e4 = ((!(al_equal((mask & 16n), 0n))) ? cons("hp", e5) : e5);
    const e3 = ((!(al_equal((mask & 8n), 0n))) ? cons("move", e4) : e4);
    const e2 = ((!(al_equal((mask & 4n), 0n))) ? cons("alloc", e3) : e3);
    const e1 = ((!(al_equal((mask & 2n), 0n))) ? cons("write", e2) : e2);
    if ((!(al_equal((mask & 1n), 0n)))) {
      return cons("read", e1);
    } else {
      return e1;
    }
  }
}

/** Maps a capability name (io, fs-ro, fs-rw, fs, net, ..., ffi) to its bitmask value. */
export function xaAirCapBit(name: string): bigint {
  if (al_equal(name, "io")) {
    return 1n;
  } else if (al_equal(name, "fs-ro")) {
    return 2n;
  } else if (al_equal(name, "fs-rw")) {
    return 4n;
  } else if (al_equal(name, "fs")) {
    return 6n;
  } else if (al_equal(name, "net")) {
    return 8n;
  } else if (al_equal(name, "exec")) {
    return 16n;
  } else if (al_equal(name, "actors")) {
    return 32n;
  } else if (al_equal(name, "jit")) {
    return 64n;
  } else if (al_equal(name, "try")) {
    return 128n;
  } else if (al_equal(name, "dyn")) {
    return 256n;
  } else if (al_equal(name, "ffi")) {
    return 512n;
  } else if (al_equal(name, "io+ffi")) {
    return 513n;
  } else if (al_equal(name, "io+fs-ro")) {
    return 3n;
  } else if (al_equal(name, "io+fs-rw")) {
    return 5n;
  } else {
    return 0n;
  }
}

/** Decodes a 10-bit capability bitmask (0..1023) into its canonical ordered list of capability names. */
export function xaAirCapNames(mask: unknown): XaAirStrList {
  if (((!numberp(mask)) || (mask < 0n) || (mask > 1023n))) {
    return null;
  } else {
    const c9 = ((!(al_equal((mask & 512n), 0n))) ? ["ffi"] : null);
    const c8 = ((!(al_equal((mask & 256n), 0n))) ? cons("dyn", c9) : c9);
    const c7 = ((!(al_equal((mask & 128n), 0n))) ? cons("try", c8) : c8);
    const c6 = ((!(al_equal((mask & 64n), 0n))) ? cons("jit", c7) : c7);
    const c5 = ((!(al_equal((mask & 32n), 0n))) ? cons("actors", c6) : c6);
    const c4 = ((!(al_equal((mask & 16n), 0n))) ? cons("exec", c5) : c5);
    const c3 = ((!(al_equal((mask & 8n), 0n))) ? cons("net", c4) : c4);
    const c2 = ((!(al_equal((mask & 4n), 0n))) ? cons("fs-rw", c3) : c3);
    const c1 = ((!(al_equal((mask & 2n), 0n))) ? cons("fs-ro", c2) : c2);
    if ((!(al_equal((mask & 1n), 0n)))) {
      return cons("io", c1);
    } else {
      return c1;
    }
  }
}

/** Checks whether required capabilities are permitted, treating fs-rw as implying fs-ro. */
export function xaAirCapAllowedP(req: unknown, allowed: unknown): boolean {
  if (((!numberp(req)) ||
    (!numberp(allowed)) ||
    (req < 0n) ||
    (req > 1023n) ||
    (allowed < 0n) ||
    (allowed > 1023n))) {
    return null;
  } else {
    const eff = ((!(al_equal((allowed & 4n), 0n))) ? (allowed | 2n) : allowed);
    return al_equal((req & eff), req);
  }
}

/** Named target capability-deny bitmasks derived directly from canonical capability bits (io=1..ffi=512). */
export function xaTgtCapDenyIos(): bigint {
  return (xaAirCapBit("exec") | xaAirCapBit("jit"));
}

/** Return the Windows x64 denied capability bitmask (!jit until W^X JIT support is added). */
export function xaTgtCapDenyWin64(): bigint {
  return xaAirCapBit("jit");
}

/**
 * Return the Android NDK denied capability bitmask (!exec | !jit): app sandboxes forbid exec and W^X JIT pages, while
 * actors run on Bionic pthreads (stock OS-thread actors and the --acr epoll green-actor runtime).
 */
export function xaTgtCapDenyAndroid(): bigint {
  return (xaAirCapBit("exec") | xaAirCapBit("jit"));
}

/** Reject capabilities without a runtime implementation on browser wasm32. */
export function xaTgtCapDenyWasmUnknown(): bigint {
  return (xaAirCapBit("try") | (xaAirCapBit("fs-ro") | (xaAirCapBit("fs-rw") | (xaAirCapBit("net") | (xaAirCapBit("exec") | (xaAirCapBit("actors") | xaAirCapBit("jit")))))));
}

/** WASI implements stdio and clocks but not filesystem access or xa-try, so use the same deny mask. */
export function xaTgtCapDenyWasmWasi(): bigint {
  return xaTgtCapDenyWasmUnknown();
}

/** Lookup canonical target descriptor (name isa os obj-fmt sym-pfx macho-plat caps-deny impl-chain) or nil. */
export function xaTgtLookup(rawName: unknown): unknown {
  if ((!stringp(rawName))) {
    return null;
  } else {
    const s = stringDowncase(rawName);
    if ((al_equal(s, "x86-64-linux") || al_equal(s, "x86_64-linux") || al_equal(s, "x86-64"))) {
      return [
        "x86-64-linux",
        "x86-64",
        "linux",
        "elf64",
        "",
        0n,
        0n,
        ["x86-64-linux", "linux-glibc", "linux", "linux-kernel", "x86-64", "portable"]
      ];
    } else if ((al_equal(s, "aarch64-linux") || al_equal(s, "arm64-linux") || al_equal(s, "aarch64"))) {
      return [
        "aarch64-linux",
        "aarch64",
        "linux",
        "elf64",
        "",
        0n,
        0n,
        ["aarch64-linux", "linux-glibc", "linux", "linux-kernel", "aarch64", "portable"]
      ];
    } else if ((al_equal(s, "aarch64-apple-darwin") ||
      al_equal(s, "arm64-apple-darwin") ||
      al_equal(s, "arm64-macos"))) {
      return [
        "aarch64-apple-darwin",
        "aarch64",
        "darwin",
        "macho64",
        "_",
        1n,
        0n,
        ["aarch64-apple-darwin", "darwin", "apple", "aarch64", "portable"]
      ];
    } else if ((al_equal(s, "aarch64-apple-ios") || al_equal(s, "arm64-ios"))) {
      return [
        "aarch64-apple-ios",
        "aarch64",
        "ios",
        "macho64",
        "_",
        2n,
        xaTgtCapDenyIos(),
        ["aarch64-apple-ios", "ios", "apple", "aarch64", "portable"]
      ];
    } else if ((al_equal(s, "aarch64-apple-ios-sim") || al_equal(s, "arm64-ios-sim"))) {
      return [
        "aarch64-apple-ios-sim",
        "aarch64",
        "ios-sim",
        "macho64",
        "_",
        7n,
        xaTgtCapDenyIos(),
        ["aarch64-apple-ios-sim", "ios-sim", "ios", "apple", "aarch64", "portable"]
      ];
    } else if ((al_equal(s, "aarch64-linux-android") ||
      al_equal(s, "arm64-android") ||
      al_equal(s, "android-arm64"))) {
      return [
        "aarch64-linux-android",
        "aarch64",
        "android",
        "elf64",
        "",
        0n,
        xaTgtCapDenyAndroid(),
        ["aarch64-linux-android", "android", "linux-kernel", "aarch64", "portable"]
      ];
    } else if ((al_equal(s, "x86-64-linux-android") ||
      al_equal(s, "x86_64-linux-android") ||
      al_equal(s, "android-x64"))) {
      return [
        "x86-64-linux-android",
        "x86-64",
        "android",
        "elf64",
        "",
        0n,
        xaTgtCapDenyAndroid(),
        ["x86-64-linux-android", "android", "linux-kernel", "x86-64", "portable"]
      ];
    } else if ((al_equal(s, "x86-64-pc-windows-msvc") ||
      al_equal(s, "x86_64-pc-windows-msvc") ||
      al_equal(s, "x86-64-windows") ||
      al_equal(s, "win64"))) {
      return [
        "x86-64-pc-windows-msvc",
        "x86-64",
        "windows",
        "coff64",
        "",
        0n,
        xaTgtCapDenyWin64(),
        ["x86-64-pc-windows-msvc", "windows", "x86-64", "portable"]
      ];
    } else if ((al_equal(s, "wasm32-unknown-unknown") || al_equal(s, "wasm32") || al_equal(s, "wasm32-web"))) {
      return [
        "wasm32-unknown-unknown",
        "wasm32",
        "wasm",
        "wasm32",
        "",
        0n,
        xaTgtCapDenyWasmUnknown(),
        ["wasm32-unknown-unknown", "wasm32", "portable"]
      ];
    } else if ((al_equal(s, "wasm32-wasi") || al_equal(s, "wasm32-wasip1"))) {
      return [
        "wasm32-wasi",
        "wasm32",
        "wasi",
        "wasm32",
        "",
        0n,
        xaTgtCapDenyWasmWasi(),
        ["wasm32-wasi", "wasi", "wasm32", "portable"]
      ];
    } else {
      return null;
    }
  }
}

/** Return the canonical triple name string of a target descriptor. */
export function xaTgtName(td: unknown): unknown {
  return nth(0n, td);
}

/** Return the ISA string ("x86-64", "aarch64", or "wasm32") of a target descriptor. */
export function xaTgtIsa(td: unknown): unknown {
  return nth(1n, td);
}

/** Return the OS string ("linux", "darwin", "ios", "ios-sim", "android", "windows", "wasm", or "wasi"). */
export function xaTgtOs(td: unknown): unknown {
  return nth(2n, td);
}

/** Return the object format string ("elf64", "macho64", "coff64", or "wasm32") of a target descriptor. */
export function xaTgtObjFmt(td: unknown): unknown {
  return nth(3n, td);
}

/** Return the C symbol prefix string ("" on Linux/Android/Win64/Wasm32, "_" on Apple). */
export function xaTgtSymPfx(td: unknown): unknown {
  return nth(4n, td);
}

/** Return the Mach-O LC_BUILD_VERSION platform ID (0 non-Apple, 1 macOS, 2 iOS, 7 iOS-sim). */
export function xaTgtMachoPlat(td: unknown): unknown {
  return nth(5n, td);
}

/** Return the bitmask of capabilities denied at compile time on this target. */
export function xaTgtCapsDeny(td: unknown): unknown {
  return nth(6n, td);
}

/** Return the ordered (impl ...) fallback key chain for this target descriptor. */
export function xaTgtImplChain(td: unknown): unknown {
  return nth(7n, td);
}

/** Return true when target descriptor represents any Apple OS (macOS, iOS, or iOS Simulator). */
export function xaTgtAppleP(td: unknown): unknown {
  return al_equal(nth(3n, td), "macho64");
}

/** Return true when target descriptor represents macOS (aarch64-apple-darwin). */
export function xaTgtDarwinP(td: unknown): unknown {
  return al_equal(nth(2n, td), "darwin");
}

/** Return true when target descriptor represents iOS device or iOS Simulator. */
export function xaTgtIosP(td: unknown): unknown {
  return (al_equal(nth(2n, td), "ios") || al_equal(nth(2n, td), "ios-sim"));
}

/** Return true when target descriptor represents pure GNU/static Linux (x86-64 or AArch64). */
export function xaTgtLinuxP(td: unknown): unknown {
  return al_equal(nth(2n, td), "linux");
}

/** Return true when target descriptor represents Android NDK (aarch64 or x86-64). */
export function xaTgtAndroidP(td: unknown): unknown {
  return al_equal(nth(2n, td), "android");
}

/** Return true when target descriptor uses the Linux kernel ABI (Linux or Android). */
export function xaTgtLinuxKernelP(td: unknown): unknown {
  return al_or(xaTgtLinuxP(td), () => xaTgtAndroidP(td));
}

/** Return true when target descriptor represents Windows x64. */
export function xaTgtWindowsP(td: unknown): unknown {
  return al_equal(nth(2n, td), "windows");
}

/** Return true when target descriptor uses the Windows x64 ABI. */
export function xaTgtWin64AbiP(td: unknown): unknown {
  return (al_truthy(xaTgtX64P(td)) ? xaTgtWindowsP(td) : null);
}

/** Return true when x86-64 target pins r15 as TC instead of gs: (Windows x64 and x86-64 Android). */
export function xaTgtTcR15P(td: unknown): unknown {
  return al_or(xaTgtWin64AbiP(td), () => (al_truthy(xaTgtX64P(td)) ? xaTgtAndroidP(td) : null));
}

/** Return true when target descriptor uses the WebAssembly 32-bit ISA. */
export function xaTgtWasmP(td: unknown): unknown {
  return al_equal(nth(1n, td), "wasm32");
}

/** Return true when target descriptor represents WASI Preview 1 (wasm32-wasi). */
export function xaTgtWasiP(td: unknown): unknown {
  return al_equal(nth(2n, td), "wasi");
}

/** Return true when target descriptor emits ELF64 relocatable objects. */
export function xaTgtElfP(td: unknown): unknown {
  return al_equal(nth(3n, td), "elf64");
}

/** Return true when target descriptor emits PE/COFF x86-64 relocatable objects. */
export function xaTgtCoffP(td: unknown): unknown {
  return al_equal(nth(3n, td), "coff64");
}

/** Return true when target descriptor uses the x86-64 ISA. */
export function xaTgtX64P(td: unknown): unknown {
  return al_equal(nth(1n, td), "x86-64");
}

/** Return true when target descriptor uses the AArch64 ISA. */
export function xaTgtA64P(td: unknown): unknown {
  return al_equal(nth(1n, td), "aarch64");
}

/** Validates that a trap reason name belongs to the fixed set of AIR runtime traps. */
export function xaAirTrapValidP(name: string): boolean {
  return (
    al_equal(name, "type") ||
    (
      al_equal(name, "pair") ||
      (
        al_equal(name, "int") ||
        (
          al_equal(name, "i64") ||
          (
            al_equal(name, "bounds") ||
            (
              al_equal(name, "div0") ||
              (
                al_equal(name, "arity") ||
                (
                  al_equal(name, "overflow") ||
                  (
                    al_equal(name, "cap") ||
                    (
                      al_equal(name, "stack") ||
                      (al_equal(name, "fuel") || (al_equal(name, "oom") || al_equal(name, "user")))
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

/** Validates that an atomic memory ordering is one of rlx, acq, rel, acqrel, or sc. */
export function xaAirOrdValidP(name: unknown): boolean {
  return (
    al_equal(name, "rlx") ||
    (
      al_equal(name, "acq") ||
      (al_equal(name, "rel") || (al_equal(name, "acqrel") || al_equal(name, "sc")))
    )
  );
}

/** Returns (list kind-num tag min-off max-off var-size-p) or nil */
export function xaAirKindInfoLo(name: unknown): unknown {
  if (al_equal(name, "bigint")) {
    return [48n, 6n, -6n, -1n, true];
  } else if (al_equal(name, "cell")) {
    return [40n, 5n, -5n, 3n, null];
  } else if (al_equal(name, "closure")) {
    return [32n, 4n, -4n, -1n, true];
  } else if (al_equal(name, "f32-vec")) {
    return [88n, 5n, -5n, -1n, true];
  } else if (al_equal(name, "f64")) {
    return [216n, 5n, -5n, 3n, null];
  } else if (al_equal(name, "f64-vec")) {
    return [56n, 5n, -5n, -1n, true];
  } else if (al_equal(name, "future")) {
    return [176n, 5n, -5n, 11n, null];
  } else if (al_equal(name, "hnode")) {
    return [232n, 5n, -5n, -1n, true];
  } else if (al_equal(name, "i32-vec")) {
    return [184n, 5n, -5n, -1n, true];
  } else if (al_equal(name, "i64-vec")) {
    return [136n, 5n, -5n, -1n, true];
  } else if (al_equal(name, "map")) {
    return [168n, 5n, -5n, 11n, null];
  } else {
    return null;
  }
}

/** Upper lookup partition (pair..vec) mapping heap header kinds to (kind-num tag min-off max-off var-size-p). */
export function xaAirKindInfoHi(name: unknown): unknown {
  if (al_equal(name, "pair")) {
    return [8n, 1n, -1n, 15n, null];
  } else if (al_equal(name, "pid")) {
    return [72n, 5n, -5n, 3n, null];
  } else if (al_equal(name, "raw-f64-struct")) {
    return [120n, 5n, -5n, -1n, true];
  } else if (al_equal(name, "raw-i64-struct")) {
    return [152n, 5n, -5n, -1n, true];
  } else if (al_equal(name, "slice")) {
    return [200n, 5n, -5n, 19n, null];
  } else if (al_equal(name, "strbuf")) {
    return [208n, 5n, -5n, -1n, true];
  } else if (al_equal(name, "string")) {
    return [16n, 2n, -2n, -1n, true];
  } else if (al_equal(name, "symbol")) {
    return [24n, 3n, -3n, 21n, null];
  } else if (al_equal(name, "u8-vec")) {
    return [248n, 5n, -5n, -1n, true];
  } else if (al_equal(name, "vec")) {
    return [104n, 5n, -5n, -1n, true];
  } else {
    return null;
  }
}

/** Dispatches heap object header kind metadata lookup across the split alphabetical tables. */
export function xaAirKindInfo(name: unknown): unknown {
  if (((!stringp(name)) || (al_len(name) === 0n))) {
    return null;
  } else if ((al_at(name, 0n) < 112n)) {
    return xaAirKindInfoLo(name);
  } else {
    return xaAirKindInfoHi(name);
  }
}

/** Returns (list off scanned-p) or nil */
export function xaAirTcSlotInfoLo(name: unknown): unknown {
  if (al_equal(name, "arena-base")) {
    return [65488n, null];
  } else if (al_equal(name, "arena-depth")) {
    return [65496n, null];
  } else if (al_equal(name, "arena-stack")) {
    return [63424n, null];
  } else if (al_equal(name, "base")) {
    return [0n, null];
  } else if (al_equal(name, "caps-mask")) {
    return [496n, null];
  } else if (al_equal(name, "catch-records")) {
    return [8704n, null];
  } else if (al_equal(name, "catch-top")) {
    return [208n, null];
  } else if (al_equal(name, "efw")) {
    return [66560n, null];
  } else if (al_equal(name, "equal-depth")) {
    return [440n, null];
  } else if (al_equal(name, "errbuf")) {
    return [65536n, null];
  } else if (al_equal(name, "extra-argc")) {
    return [200n, null];
  } else if (al_equal(name, "extra-args")) {
    return [512n, true];
  } else if (al_equal(name, "ffi-cleanup-top")) {
    return [70064n, null];
  } else if (al_equal(name, "ffi-depth")) {
    return [70040n, null];
  } else if (al_equal(name, "ffi-host-gs")) {
    return [70032n, null];
  } else if (al_equal(name, "ffi-last-err")) {
    return [70048n, null];
  } else if (al_equal(name, "ffi-saved-fp")) {
    return [70056n, null];
  } else if (al_equal(name, "ffi-saved-hl")) {
    return [70024n, null];
  } else if (al_equal(name, "ffi-saved-hp")) {
    return [70016n, null];
  } else if (al_equal(name, "ffi-tramp-prev")) {
    return [70072n, null];
  } else if (al_equal(name, "fmt-depth")) {
    return [448n, null];
  } else if (al_equal(name, "gc-bytes-alloc")) {
    return [160n, null];
  } else if (al_equal(name, "gc-bytes-live")) {
    return [168n, null];
  } else if (al_equal(name, "gc-major-cnt")) {
    return [152n, null];
  } else if (al_equal(name, "gc-minor-cnt")) {
    return [144n, null];
  } else {
    return null;
  }
}

/** Middle lookup partition (is-major..old-start) mapping TC slot names to (offset scanned-p). */
export function xaAirTcSlotInfoMid(name: unknown): unknown {
  if (al_equal(name, "is-major")) {
    return [96n, null];
  } else if (al_equal(name, "jit-chain")) {
    return [400n, true];
  } else if (al_equal(name, "jit-roots")) {
    return [280n, true];
  } else if (al_equal(name, "mv-count")) {
    return [216n, null];
  } else if (al_equal(name, "mv-marker")) {
    return [224n, null];
  } else if (al_equal(name, "mv-roots")) {
    return [232n, true];
  } else if (al_equal(name, "non-main")) {
    return [272n, null];
  } else if (al_equal(name, "nursery-end")) {
    return [24n, null];
  } else if (al_equal(name, "nursery-size")) {
    return [32n, null];
  } else if (al_equal(name, "nursery-start")) {
    return [16n, null];
  } else if (al_equal(name, "old-alt-end")) {
    return [72n, null];
  } else if (al_equal(name, "old-alt-start")) {
    return [64n, null];
  } else if (al_equal(name, "old-bump")) {
    return [56n, null];
  } else if (al_equal(name, "old-end")) {
    return [48n, null];
  } else if (al_equal(name, "old-start")) {
    return [40n, null];
  } else {
    return null;
  }
}

/** Upper lookup partition (remset-buf..weak-sym-head) mapping TC slot names to (offset scanned-p). */
export function xaAirTcSlotInfoHi(name: unknown): unknown {
  if (al_equal(name, "remset-buf")) {
    return [120n, null];
  } else if (al_equal(name, "remset-cap")) {
    return [136n, null];
  } else if (al_equal(name, "remset-count")) {
    return [128n, null];
  } else if (al_equal(name, "root-stash")) {
    return [65480n, true];
  } else if (al_equal(name, "sandbox")) {
    return [320n, null];
  } else if (al_equal(name, "sb-stack-limit")) {
    return [65472n, null];
  } else if (al_equal(name, "semi-size")) {
    return [80n, null];
  } else if (al_equal(name, "stack-limit")) {
    return [504n, null];
  } else if (al_equal(name, "thread-kind")) {
    return [8n, null];
  } else if (al_equal(name, "weak-sym-dirty")) {
    return [112n, null];
  } else if (al_equal(name, "weak-sym-head")) {
    return [104n, null];
  } else {
    return null;
  }
}

/** Dispatches thread-context (TC) slot metadata lookup by first character across three partitions. */
export function xaAirTcSlotInfo(name: unknown): unknown {
  if (((!stringp(name)) || (al_len(name) === 0n))) {
    return null;
  } else {
    const c0 = al_at(name, 0n);
    if ((c0 < 105n)) {
      return xaAirTcSlotInfoLo(name);
    } else if ((c0 < 114n)) {
      return xaAirTcSlotInfoMid(name);
    } else {
      return xaAirTcSlotInfoHi(name);
    }
  }
}

/** Identifies the small set of TC slots accessible to non-privileged AIR code (extra-args and mv slots). */
export function xaAirTcSlotPublicP(slot: unknown): unknown {
  return (
    al_equal(slot, "extra-args") ||
    (
      al_equal(slot, "mv-roots") ||
      (al_equal(slot, "extra-argc") || (al_equal(slot, "mv-count") || al_equal(slot, "mv-marker")))
    )
  );
}

/** Returns the 64-bit word count of a named TC slot for bounds-checking indexed TC accesses. */
export function xaAirTcSlotQwords(slot: unknown): unknown {
  if (al_equal(slot, "mv-roots")) {
    return 4n;
  } else if (al_equal(slot, "extra-args")) {
    return 1024n;
  } else if (al_equal(slot, "jit-roots")) {
    return 2n;
  } else if (al_equal(slot, "sandbox")) {
    return 10n;
  } else if (al_equal(slot, "catch-records")) {
    return 6836n;
  } else if (al_equal(slot, "arena-stack")) {
    return 256n;
  } else if (al_equal(slot, "errbuf")) {
    return 128n;
  } else if (al_equal(slot, "efw")) {
    return 8n;
  } else if ((!(xaAirTcSlotInfo(slot) === null))) {
    return 1n;
  } else {
    return 0n;
  }
}

/** Validates an atomic or structured AIR refinement fact (fix, kind, tag, range, len-of, etc.). */
export function xaAirFactValidP(f: unknown): unknown {
  if (stringp(f)) {
    return (
      al_equal(f, "fix") ||
      (
        al_equal(f, "nonzero") ||
        (
          al_equal(f, "immutable") ||
          (al_equal(f, "unique") || (al_equal(f, "young") || al_equal(f, "noescape")))
        )
      )
    );
  } else if ((pairp(f) && al_truthy(xaAirProperListP(f)))) {
    const hd = head(f);
    const n = xaListLen(f);
    if ((al_equal(hd, "kind") && al_equal(n, 2n))) {
      return (stringp(nth(1n, f)) && al_bool((!(xaAirKindInfo(nth(1n, f)) === null))));
    } else if ((al_equal(hd, "tag") && al_equal(n, 2n))) {
      const tg = nth(1n, f);
      return (numberp(tg) && (al_bool((tg >= 0n)) && al_bool((tg <= 7n))));
    } else if ((al_equal(hd, "range") && al_equal(n, 3n))) {
      const lo = nth(1n, f);
      const hi = nth(2n, f);
      return (numberp(lo) && (numberp(hi) && al_bool((lo <= hi))));
    } else if ((al_equal(hd, "len-of") && al_equal(n, 2n))) {
      return (stringp(nth(1n, f)) && al_bool((al_len(nth(1n, f)) > 0n)));
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/** Tests whether a valid AIR fact is dynamically checkable at runtime vs. static ownership metadata. */
export function xaAirFactDynP(f: unknown): unknown {
  if ((!al_truthy(xaAirFactValidP(f)))) {
    return null;
  } else if (stringp(f)) {
    return (al_equal(f, "fix") || al_equal(f, "nonzero"));
  } else {
    return true;
  }
}

/** Operation metadata table for AIR-H fixnum arithmetic, bitwise, and comparison ops (h.fx.*). */
export function xaAirOpInfoHFx(op: unknown): unknown {
  if (al_equal(op, "h.fx.add")) {
    return ["h", "op", 2n, 2n, 32n, 0n];
  } else if (al_equal(op, "h.fx.sub")) {
    return ["h", "op", 2n, 2n, 32n, 0n];
  } else if (al_equal(op, "h.fx.mul")) {
    return ["h", "op", 2n, 2n, 32n, 0n];
  } else if (al_equal(op, "h.fx.div")) {
    return ["h", "op", 2n, 2n, 32n, 0n];
  } else if (al_equal(op, "h.fx.mod")) {
    return ["h", "op", 2n, 2n, 32n, 0n];
  } else if (al_equal(op, "h.fx.and")) {
    return ["h", "op", 2n, 2n, 32n, 0n];
  } else if (al_equal(op, "h.fx.or")) {
    return ["h", "op", 2n, 2n, 32n, 0n];
  } else if (al_equal(op, "h.fx.xor")) {
    return ["h", "op", 2n, 2n, 32n, 0n];
  } else if (al_equal(op, "h.fx.shl")) {
    return ["h", "op", 2n, 2n, 32n, 0n];
  } else if (al_equal(op, "h.fx.shr")) {
    return ["h", "op", 2n, 2n, 32n, 0n];
  } else if (al_equal(op, "h.fx.eq")) {
    return ["h", "op", 2n, 2n, 32n, 0n];
  } else if (al_equal(op, "h.fx.lt")) {
    return ["h", "op", 2n, 2n, 32n, 0n];
  } else if (al_equal(op, "h.fx.le")) {
    return ["h", "op", 2n, 2n, 32n, 0n];
  } else if (al_equal(op, "h.fx.gt")) {
    return ["h", "op", 2n, 2n, 32n, 0n];
  } else if (al_equal(op, "h.fx.ge")) {
    return ["h", "op", 2n, 2n, 32n, 0n];
  } else {
    return null;
  }
}

/** Operation metadata table for AIR-H h.c* ops (constants, checks, pairs, closures, catches, cases). */
export function xaAirOpInfoHC(op: unknown): unknown {
  if (al_equal(op, "h.const")) {
    return ["h", "op", 1n, 1n, 0n, 0n];
  } else if (al_equal(op, "h.check")) {
    return ["h", "op", 2n, 2n, 32n, 0n];
  } else if (al_equal(op, "h.cons")) {
    return ["h", "op", 2n, 2n, 28n, 17n];
  } else if (al_equal(op, "h.car")) {
    return ["h", "op", 1n, 1n, 33n, 16n];
  } else if (al_equal(op, "h.cdr")) {
    return ["h", "op", 1n, 1n, 33n, 16n];
  } else if (al_equal(op, "h.clo.new")) {
    return ["h", "op", 1n, -1n, 28n, 17n];
  } else if (al_equal(op, "h.catch.enter")) {
    return ["h", "op", 1n, 1n, 56n, 128n];
  } else if (al_equal(op, "h.catch.exit")) {
    return ["h", "op", 0n, -1n, 24n, 273n];
  } else if (al_equal(op, "h.catch-ret")) {
    return ["h", "term", 0n, -1n, 280n, 17n];
  } else if (al_equal(op, "h.case")) {
    return ["h", "op", 2n, -1n, 32n, 0n];
  } else {
    return null;
  }
}

/** Operation metadata table for AIR-H h.a*..h.m* ops (generic arithmetic, arenas, f64 box, maps, mv-call). */
export function xaAirOpInfoHAm(op: unknown): unknown {
  if (al_equal(op, "h.add")) {
    return ["h", "op", 2n, 2n, 60n, 17n];
  } else if (al_equal(op, "h.arena.enter")) {
    return ["h", "op", 0n, 0n, 48n, 32n];
  } else if (al_equal(op, "h.arena.exit")) {
    return ["h", "op", 1n, -1n, 60n, 65n];
  } else if (al_equal(op, "h.div")) {
    return ["h", "op", 2n, 2n, 60n, 17n];
  } else if (al_equal(op, "h.eq")) {
    return ["h", "op", 2n, 2n, 0n, 0n];
  } else if (al_equal(op, "h.equal")) {
    return ["h", "op", 2n, 2n, 1n, 16n];
  } else if (al_equal(op, "h.f64.box")) {
    return ["h", "op", 1n, 1n, 28n, 17n];
  } else if (al_equal(op, "h.f64.unbox")) {
    return ["h", "op", 1n, 1n, 32n, 0n];
  } else if (al_equal(op, "h.fuel")) {
    return ["h", "op", 0n, 1n, 32n, 16n];
  } else if (al_equal(op, "h.ge")) {
    return ["h", "op", 2n, 2n, 32n, 0n];
  } else if (al_equal(op, "h.gt")) {
    return ["h", "op", 2n, 2n, 32n, 0n];
  } else if (al_equal(op, "h.is")) {
    return ["h", "op", 2n, 2n, 0n, 0n];
  } else if (al_equal(op, "h.le")) {
    return ["h", "op", 2n, 2n, 32n, 0n];
  } else if (al_equal(op, "h.lt")) {
    return ["h", "op", 2n, 2n, 32n, 0n];
  } else if (al_equal(op, "h.mul")) {
    return ["h", "op", 2n, 2n, 60n, 17n];
  } else if (al_equal(op, "h.mod")) {
    return ["h", "op", 2n, 2n, 60n, 17n];
  } else if (al_equal(op, "h.map.get")) {
    return ["h", "op", 2n, 2n, 33n, 16n];
  } else if (al_equal(op, "h.map.put")) {
    return ["h", "op", 3n, 3n, 60n, 17n];
  } else if (al_equal(op, "h.map.put.reuse")) {
    return ["h", "op", 3n, 3n, 62n, 19n];
  } else if (al_equal(op, "h.mv.call")) {
    return ["h", "op", 1n, -1n, 127n, 17n];
  } else {
    return null;
  }
}

/** Operation metadata table for AIR-H h.n*..h.z* ops (predicates, refinement, strings, structs, vectors). */
export function xaAirOpInfoHNz(op: unknown): unknown {
  if (al_equal(op, "h.null?")) {
    return ["h", "op", 1n, 1n, 0n, 0n];
  } else if (al_equal(op, "h.num.eq")) {
    return ["h", "op", 2n, 2n, 32n, 0n];
  } else if (al_equal(op, "h.ne")) {
    return ["h", "op", 2n, 2n, 0n, 0n];
  } else if (al_equal(op, "h.refine")) {
    return ["h", "op", 2n, 2n, 0n, 4n];
  } else if (al_equal(op, "h.rev.reuse")) {
    return ["h", "op", 1n, 2n, 62n, 19n];
  } else if (al_equal(op, "h.sub")) {
    return ["h", "op", 2n, 2n, 60n, 17n];
  } else if (al_equal(op, "h.str.len")) {
    return ["h", "op", 1n, 1n, 32n, 0n];
  } else if (al_equal(op, "h.str.byte")) {
    return ["h", "op", 2n, 2n, 32n, 0n];
  } else if (al_equal(op, "h.str.cat")) {
    return ["h", "op", 2n, -1n, 60n, 17n];
  } else if (al_equal(op, "h.struct.new")) {
    return ["h", "op", 1n, -1n, 60n, 17n];
  } else if (al_equal(op, "h.struct.get")) {
    return ["h", "op", 2n, 3n, 32n, 0n];
  } else if (al_equal(op, "h.vec.new")) {
    return ["h", "op", 0n, -1n, 60n, 17n];
  } else if (al_equal(op, "h.vec.ref")) {
    return ["h", "op", 2n, 2n, 33n, 16n];
  } else if (al_equal(op, "h.vec.len")) {
    return ["h", "op", 1n, 1n, 32n, 0n];
  } else if (al_equal(op, "h.vec.set")) {
    return ["h", "op", 3n, 3n, 60n, 17n];
  } else if (al_equal(op, "h.vec.set.reuse")) {
    return ["h", "op", 3n, 3n, 62n, 19n];
  } else {
    return null;
  }
}

/** Dispatches AIR-H operation descriptor lookup by prefix character to keep Stage-0 cond chains shallow. */
export function xaAirOpInfoH(op: unknown): unknown {
  if (((al_len(op) < 3n) || (!(al_at(op, 1n) === 46n)))) {
    return null;
  } else {
    const c2 = al_at(op, 2n);
    if ((c2 === 99n)) {
      return xaAirOpInfoHC(op);
    } else if ((c2 === 102n)) {
      if (((al_len(op) >= 4n) && (al_at(op, 3n) === 120n))) {
        return xaAirOpInfoHFx(op);
      } else {
        return xaAirOpInfoHAm(op);
      }
    } else if ((c2 <= 109n)) {
      return xaAirOpInfoHAm(op);
    } else {
      return xaAirOpInfoHNz(op);
    }
  }
}

/** Operation metadata table for AIR-L l.a*..l.e* ops (integer arithmetic, alloc, bitcasts, CAS, casts). */
export function xaAirOpInfoLAe(op: unknown): unknown {
  if (al_equal(op, "l.add")) {
    return ["l", "op", 2n, 2n, 0n, 0n];
  } else if (al_equal(op, "l.add.ovf")) {
    return ["l", "op", 2n, 2n, 0n, 0n];
  } else if (al_equal(op, "l.add.c")) {
    return ["l", "op", 2n, 2n, 0n, 0n];
  } else if (al_equal(op, "l.and")) {
    return ["l", "op", 2n, 2n, 0n, 0n];
  } else if (al_equal(op, "l.alloc")) {
    return ["l", "op", 2n, 2n, 28n, 17n];
  } else if (al_equal(op, "l.alloc.fill")) {
    return ["l", "op", 3n, 3n, 28n, 17n];
  } else if (al_equal(op, "l.addr")) {
    return ["l", "op", 1n, 1n, 0n, 0n];
  } else if (al_equal(op, "l.alloca")) {
    return ["l", "op", 1n, 1n, 0n, 1024n];
  } else if (al_equal(op, "l.bitcast")) {
    return ["l", "op", 1n, 2n, 0n, 0n];
  } else if (al_equal(op, "l.bswap")) {
    return ["l", "op", 1n, 1n, 0n, 0n];
  } else if (al_equal(op, "l.cas")) {
    return ["l", "op", 5n, 5n, 131n, 24n];
  } else if (al_equal(op, "l.clz")) {
    return ["l", "op", 1n, 1n, 0n, 0n];
  } else if (al_equal(op, "l.ctz")) {
    return ["l", "op", 1n, 1n, 0n, 0n];
  } else if (al_equal(op, "l.cycles")) {
    return ["l", "op", 0n, 0n, 129n, 528n];
  } else if (al_equal(op, "l.clo.self")) {
    return ["l", "op", 0n, 0n, 0n, 0n];
  } else if (al_equal(op, "l.cpu.has")) {
    return ["l", "op", 1n, 1n, 0n, 0n];
  } else if (al_equal(op, "l.cvt.i64.f64")) {
    return ["l", "op", 1n, 1n, 0n, 0n];
  } else if (al_equal(op, "l.cvt.f64.i64")) {
    return ["l", "op", 1n, 1n, 0n, 0n];
  } else if (al_equal(op, "l.cvt.f32.f64")) {
    return ["l", "op", 1n, 1n, 0n, 0n];
  } else if (al_equal(op, "l.cvt.f64.f32")) {
    return ["l", "op", 1n, 1n, 0n, 0n];
  } else if (al_equal(op, "l.eq")) {
    return ["l", "op", 2n, 2n, 0n, 0n];
  } else {
    return null;
  }
}

/** Operation metadata table for AIR-L l.f*..l.l* ops (floats, fences, heap/frame pointers, loads). */
export function xaAirOpInfoLFl(op: unknown): unknown {
  if (al_equal(op, "l.fadd")) {
    return ["l", "op", 2n, 2n, 0n, 0n];
  } else if (al_equal(op, "l.fsub")) {
    return ["l", "op", 2n, 2n, 0n, 0n];
  } else if (al_equal(op, "l.fmul")) {
    return ["l", "op", 2n, 2n, 0n, 0n];
  } else if (al_equal(op, "l.fdiv")) {
    return ["l", "op", 2n, 2n, 0n, 0n];
  } else if (al_equal(op, "l.fsqrt")) {
    return ["l", "op", 1n, 1n, 0n, 0n];
  } else if (al_equal(op, "l.fma")) {
    return ["l", "op", 3n, 3n, 0n, 0n];
  } else if (al_equal(op, "l.fcmp")) {
    return ["l", "op", 2n, 3n, 0n, 0n];
  } else if (al_equal(op, "l.fence")) {
    return ["l", "op", 0n, 1n, 128n, 24n];
  } else if (al_equal(op, "l.fp.get")) {
    return ["l", "op", 0n, 0n, 1n, 1040n];
  } else if (al_equal(op, "l.fix.word")) {
    return ["l", "op", 1n, 1n, 0n, 0n];
  } else if (al_equal(op, "l.ge")) {
    return ["l", "op", 2n, 2n, 0n, 0n];
  } else if (al_equal(op, "l.gt")) {
    return ["l", "op", 2n, 2n, 0n, 0n];
  } else if (al_equal(op, "l.hp.get")) {
    return ["l", "op", 0n, 0n, 1n, 1040n];
  } else if (al_equal(op, "l.hp.set")) {
    return ["l", "op", 1n, 1n, 16n, 1040n];
  } else if (al_equal(op, "l.hl.get")) {
    return ["l", "op", 0n, 0n, 1n, 1040n];
  } else if (al_equal(op, "l.hl.set")) {
    return ["l", "op", 1n, 1n, 16n, 1040n];
  } else if (al_equal(op, "l.i64.to.ptr")) {
    return ["l", "op", 1n, 1n, 0n, 1024n];
  } else if (al_equal(op, "l.icache.flush")) {
    return ["l", "op", 2n, 2n, 128n, 1024n];
  } else if (al_equal(op, "l.le")) {
    return ["l", "op", 2n, 2n, 0n, 0n];
  } else if (al_equal(op, "l.lt")) {
    return ["l", "op", 2n, 2n, 0n, 0n];
  } else if (al_equal(op, "l.load")) {
    return ["l", "op", 3n, 3n, 1n, 16n];
  } else if (al_equal(op, "l.load.imm")) {
    return ["l", "op", 3n, 3n, 0n, 0n];
  } else if (al_equal(op, "l.load.vol")) {
    return ["l", "op", 3n, 3n, 129n, 528n];
  } else if (al_equal(op, "l.loadx")) {
    return ["l", "op", 4n, 5n, 1n, 16n];
  } else if (al_equal(op, "l.load.acq")) {
    return ["l", "op", 3n, 3n, 129n, 24n];
  } else if (al_equal(op, "l.load.sc")) {
    return ["l", "op", 3n, 3n, 129n, 24n];
  } else {
    return null;
  }
}

/** Operation metadata table for AIR-L l.m*..l.p* ops (memcpy/memset, multiply, bitwise, raw pointer math). */
export function xaAirOpInfoLMp(op: unknown): unknown {
  if (al_equal(op, "l.memcpy")) {
    return ["l", "op", 3n, 3n, 3n, 16n];
  } else if (al_equal(op, "l.memset")) {
    return ["l", "op", 3n, 3n, 2n, 16n];
  } else if (al_equal(op, "l.mul")) {
    return ["l", "op", 2n, 2n, 0n, 0n];
  } else if (al_equal(op, "l.mul.ovf")) {
    return ["l", "op", 2n, 2n, 0n, 0n];
  } else if (al_equal(op, "l.mulh")) {
    return ["l", "op", 2n, 2n, 0n, 0n];
  } else if (al_equal(op, "l.ne")) {
    return ["l", "op", 2n, 2n, 0n, 0n];
  } else if (al_equal(op, "l.neg")) {
    return ["l", "op", 1n, 1n, 0n, 0n];
  } else if (al_equal(op, "l.not")) {
    return ["l", "op", 1n, 1n, 0n, 0n];
  } else if (al_equal(op, "l.or")) {
    return ["l", "op", 2n, 2n, 0n, 0n];
  } else if (al_equal(op, "l.popcnt")) {
    return ["l", "op", 1n, 1n, 0n, 0n];
  } else if (al_equal(op, "l.ptr.to.i64")) {
    return ["l", "op", 1n, 1n, 0n, 1024n];
  } else if (al_equal(op, "l.ptr.add")) {
    return ["l", "op", 2n, 2n, 0n, 1024n];
  } else {
    return null;
  }
}

/** Operation metadata table for AIR-L l.r*..l.s* ops (shifts, signed div/rem, select, stores, syscalls). */
export function xaAirOpInfoLRs(op: unknown): unknown {
  if (al_equal(op, "l.rotr32")) {
    return ["l", "op", 2n, 2n, 0n, 0n];
  } else if (al_equal(op, "l.sar")) {
    return ["l", "op", 2n, 2n, 0n, 0n];
  } else if (al_equal(op, "l.sdiv")) {
    return ["l", "op", 2n, 2n, 32n, 0n];
  } else if (al_equal(op, "l.select")) {
    return ["l", "op", 3n, 3n, 0n, 0n];
  } else if (al_equal(op, "l.sext")) {
    return ["l", "op", 1n, 2n, 0n, 0n];
  } else if (al_equal(op, "l.shl")) {
    return ["l", "op", 2n, 2n, 0n, 0n];
  } else if (al_equal(op, "l.shr")) {
    return ["l", "op", 2n, 2n, 0n, 0n];
  } else if (al_equal(op, "l.spin-hint")) {
    return ["l", "op", 0n, 0n, 128n, 24n];
  } else if (al_equal(op, "l.srem")) {
    return ["l", "op", 2n, 2n, 32n, 0n];
  } else if (al_equal(op, "l.store")) {
    return ["l", "op", 4n, 4n, 2n, 16n];
  } else if (al_equal(op, "l.storex")) {
    return ["l", "op", 5n, 6n, 2n, 16n];
  } else if (al_equal(op, "l.store.wb")) {
    return ["l", "op", 3n, 4n, 2n, 16n];
  } else if (al_equal(op, "l.store.rel")) {
    return ["l", "op", 4n, 4n, 130n, 24n];
  } else if (al_equal(op, "l.store.sc")) {
    return ["l", "op", 4n, 4n, 130n, 24n];
  } else if (al_equal(op, "l.sub")) {
    return ["l", "op", 2n, 2n, 0n, 0n];
  } else if (al_equal(op, "l.sub.ovf")) {
    return ["l", "op", 2n, 2n, 0n, 0n];
  } else if (al_equal(op, "l.sub.c")) {
    return ["l", "op", 2n, 2n, 0n, 0n];
  } else if (al_equal(op, "l.sym.addr")) {
    return ["l", "op", 1n, 1n, 0n, 1024n];
  } else if (al_equal(op, "l.sys")) {
    return ["l", "op", 1n, 7n, 227n, 16n];
  } else {
    return null;
  }
}

/** Operation metadata table for AIR-L l.t*..l.z* ops (tagging, TC access, unsigned div/rem, atomics, casts). */
export function xaAirOpInfoLTz(op: unknown): unknown {
  if (al_equal(op, "l.tag")) {
    return ["l", "op", 2n, 2n, 0n, 0n];
  } else if (al_equal(op, "l.tc.load")) {
    return ["l", "op", 1n, 3n, 1n, 16n];
  } else if (al_equal(op, "l.tc.store")) {
    return ["l", "op", 2n, 4n, 2n, 16n];
  } else if (al_equal(op, "l.trunc")) {
    return ["l", "op", 1n, 2n, 0n, 0n];
  } else if (al_equal(op, "l.udiv")) {
    return ["l", "op", 2n, 2n, 32n, 0n];
  } else if (al_equal(op, "l.uge")) {
    return ["l", "op", 2n, 2n, 0n, 0n];
  } else if (al_equal(op, "l.ugt")) {
    return ["l", "op", 2n, 2n, 0n, 0n];
  } else if (al_equal(op, "l.ule")) {
    return ["l", "op", 2n, 2n, 0n, 0n];
  } else if (al_equal(op, "l.ult")) {
    return ["l", "op", 2n, 2n, 0n, 0n];
  } else if (al_equal(op, "l.umulh")) {
    return ["l", "op", 2n, 2n, 0n, 0n];
  } else if (al_equal(op, "l.urem")) {
    return ["l", "op", 2n, 2n, 32n, 0n];
  } else if (al_equal(op, "l.val.bits")) {
    return ["l", "op", 1n, 1n, 0n, 0n];
  } else if (al_equal(op, "l.val.from.i64")) {
    return ["l", "op", 1n, 1n, 0n, 1024n];
  } else if (al_equal(op, "l.xadd")) {
    return ["l", "op", 4n, 4n, 131n, 24n];
  } else if (al_equal(op, "l.xchg")) {
    return ["l", "op", 4n, 4n, 131n, 24n];
  } else if (al_equal(op, "l.xor")) {
    return ["l", "op", 2n, 2n, 0n, 0n];
  } else if (al_equal(op, "l.zext")) {
    return ["l", "op", 1n, 2n, 0n, 0n];
  } else {
    return null;
  }
}

/** Dispatches AIR-L operation descriptor lookup across the five alphabetical sub-tables. */
export function xaAirOpInfoL(op: unknown): unknown {
  if (((al_len(op) < 3n) || (!(al_at(op, 1n) === 46n)))) {
    return null;
  } else {
    const c2 = al_at(op, 2n);
    if ((c2 <= 101n)) {
      return xaAirOpInfoLAe(op);
    } else if ((c2 <= 108n)) {
      return xaAirOpInfoLFl(op);
    } else if ((c2 <= 112n)) {
      return xaAirOpInfoLMp(op);
    } else if ((c2 <= 115n)) {
      return xaAirOpInfoLRs(op);
    } else {
      return xaAirOpInfoLTz(op);
    }
  }
}

/**
 * Operation metadata table for AIR-L SIMD vector ops (v.*). `v.widen` widens the low lanes of a vector to
 * double-width lanes (f32 -> f64 exactly, i32 -> i64 sign-extended); `v.or` is the lane-wise bitwise OR; `v.extract` reads lane k (scalar type) or the k-th narrower sub-vector (vector type);
 * `v.zeroupper` marks the end of a 256-bit region (x86-64 `vzeroupper`, a no-op elsewhere).
 */
export function xaAirOpInfoV(op: unknown): unknown {
  if (al_equal(op, "v.load")) {
    return ["l", "op", 3n, 3n, 1n, 16n];
  } else if (al_equal(op, "v.store")) {
    return ["l", "op", 4n, 4n, 2n, 16n];
  } else if (al_equal(op, "v.add")) {
    return ["l", "op", 2n, 2n, 0n, 0n];
  } else if (al_equal(op, "v.mul")) {
    return ["l", "op", 2n, 2n, 0n, 0n];
  } else if (al_equal(op, "v.or")) {
    return ["l", "op", 2n, 2n, 0n, 0n];
  } else if (al_equal(op, "v.fma")) {
    return ["l", "op", 3n, 3n, 0n, 0n];
  } else if (al_equal(op, "v.broadcast")) {
    return ["l", "op", 1n, 2n, 0n, 0n];
  } else if (al_equal(op, "v.cmpeq")) {
    return ["l", "op", 2n, 2n, 0n, 0n];
  } else if (al_equal(op, "v.movemask")) {
    return ["l", "op", 1n, 2n, 0n, 0n];
  } else if (al_equal(op, "v.reduce")) {
    return ["l", "op", 1n, 3n, 0n, 0n];
  } else if (al_equal(op, "v.widen")) {
    return ["l", "op", 1n, 2n, 0n, 0n];
  } else if (al_equal(op, "v.extract")) {
    return ["l", "op", 3n, 3n, 0n, 0n];
  } else if (al_equal(op, "v.zeroupper")) {
    return ["l", "op", 0n, 0n, 128n, 0n];
  } else {
    return null;
  }
}

/** Operation metadata table for direct, unboxed, closure, runtime, and external C call instructions. */
export function xaAirOpInfoCall(op: unknown): unknown {
  if (al_equal(op, "call")) {
    return ["both", "op", 1n, -1n, 127n, 17n];
  } else if (al_equal(op, "call.u")) {
    return ["both", "op", 1n, -1n, 127n, 17n];
  } else if (al_equal(op, "call.clo")) {
    return ["both", "op", 1n, -1n, 127n, 17n];
  } else if (al_equal(op, "call.rt")) {
    return ["both", "op", 1n, -1n, 127n, 17n];
  } else if (al_equal(op, "call.ext")) {
    return ["l", "op", 2n, -1n, 127n, 1041n];
  } else if (al_equal(op, "call.ext.raw")) {
    return ["l", "op", 2n, -1n, 35n, 1040n];
  } else {
    return null;
  }
}

/** Operation metadata table for all AIR block terminators (jump, br, switch, ret, tailcalls, trap, etc.). */
export function xaAirOpInfoTerm(op: unknown): unknown {
  if (al_equal(op, "jump")) {
    return ["both", "term", 1n, -1n, 0n, 0n];
  } else if (al_equal(op, "br")) {
    return ["both", "term", 3n, 3n, 0n, 0n];
  } else if (al_equal(op, "switch")) {
    return ["both", "term", 2n, -1n, 0n, 0n];
  } else if (al_equal(op, "ret")) {
    return ["both", "term", 0n, -1n, 0n, 0n];
  } else if (al_equal(op, "tailcall")) {
    return ["both", "term", 1n, -1n, 127n, 16n];
  } else if (al_equal(op, "tailcall.u")) {
    return ["both", "term", 1n, -1n, 127n, 16n];
  } else if (al_equal(op, "tailcall.clo")) {
    return ["both", "term", 1n, -1n, 127n, 16n];
  } else if (al_equal(op, "tailcall.rt")) {
    return ["both", "term", 1n, -1n, 127n, 16n];
  } else if (al_equal(op, "h.catch-ret")) {
    return ["h", "term", 0n, -1n, 280n, 17n];
  } else if (al_equal(op, "trap")) {
    return ["both", "term", 1n, -1n, 288n, 16n];
  } else if (al_equal(op, "unreachable")) {
    return ["both", "term", 0n, 0n, 256n, 0n];
  } else {
    return null;
  }
}

/** Top-level operation table lookup returning (level cat min-args max-args eff-mask flags) for any opcode. */
export function xaAirOpInfo(op: unknown): unknown {
  if (((!stringp(op)) || (al_len(op) === 0n))) {
    return null;
  } else {
    const c0 = al_at(op, 0n);
    if ((c0 === 104n)) {
      return xaAirOpInfoH(op);
    } else if ((c0 === 108n)) {
      return xaAirOpInfoL(op);
    } else if ((c0 === 118n)) {
      return xaAirOpInfoV(op);
    } else if ((c0 === 99n)) {
      return xaAirOpInfoCall(op);
    } else {
      return xaAirOpInfoTerm(op);
    }
  }
}

/** Parses an S-expression scalar or (v/vec elem lanes) vector type into canonical AIR representation. */
export function xaAirParseType(form: unknown): unknown {
  if (symbolp(form)) {
    const s = symbolToString(form);
    if (al_truthy(xaAirTypeValidP(s))) {
      return xaAirOk(s);
    } else {
      return xaAirErr(("air-parse: invalid type " + s));
    }
  } else if (stringp(form)) {
    if (al_truthy(xaAirTypeValidP(form))) {
      return xaAirOk(form);
    } else {
      return xaAirErr(("air-parse: invalid type " + form));
    }
  } else if ((pairp(form) && al_truthy(xaAirProperListP(form)) && al_equal(xaListLen(form), 3n))) {
    const hd = xaAirIdentStr(head(form));
    const el = xaAirIdentStr(nth(1n, form));
    const lanes = nth(2n, form);
    if (((al_equal(hd, "v") || al_equal(hd, "vec")) && stringp(el))) {
      const vty = [sym("vec"), el, lanes];
      if (al_truthy(xaAirTypeValidP(vty))) {
        return xaAirOk(vty);
      } else {
        return xaAirErr("air-parse: invalid vector type");
      }
    } else {
      return xaAirErr("air-parse: invalid type form");
    }
  } else {
    return xaAirErr("air-parse: invalid type form");
  }
}

/** Parses an S-expression refinement fact (fix, kind, tag, range, len-of, etc.) with domain validation. */
export function xaAirParseFact(form: unknown): unknown {
  if (symbolp(form)) {
    const s = symbolToString(form);
    if (al_truthy(xaAirFactValidP(s))) {
      return xaAirOk(s);
    } else {
      return xaAirErr(("air-parse: invalid fact " + s));
    }
  } else if (stringp(form)) {
    if (al_truthy(xaAirFactValidP(form))) {
      return xaAirOk(form);
    } else {
      return xaAirErr(("air-parse: invalid fact " + form));
    }
  } else if ((pairp(form) && al_truthy(xaAirProperListP(form)))) {
    const hd = xaAirIdentStr(head(form));
    const n = xaListLen(form);
    if ((al_equal(hd, "kind") && al_equal(n, 2n))) {
      const k = xaAirIdentStr(nth(1n, form));
      if ((stringp(k) && (!(xaAirKindInfo(k) === null)))) {
        return xaAirOk(["kind", k]);
      } else {
        return xaAirErr("air-parse: invalid kind in fact");
      }
    } else if ((al_equal(hd, "tag") && al_equal(n, 2n))) {
      const tg = nth(1n, form);
      if ((numberp(tg) && (tg >= 0n) && (tg <= 7n))) {
        return xaAirOk(["tag", tg]);
      } else {
        return xaAirErr("air-parse: invalid tag in fact");
      }
    } else if ((al_equal(hd, "range") && al_equal(n, 3n))) {
      const lo = nth(1n, form);
      const hi = nth(2n, form);
      if ((numberp(lo) && numberp(hi) && (lo <= hi))) {
        return xaAirOk(["range", lo, hi]);
      } else {
        return xaAirErr("air-parse: invalid range in fact");
      }
    } else if ((al_equal(hd, "len-of") && al_equal(n, 2n))) {
      const vn = xaAirValIdentStr(nth(1n, form));
      if (stringp(vn)) {
        return xaAirOk(["len-of", vn]);
      } else {
        return xaAirErr("air-parse: invalid len-of in fact");
      }
    } else {
      return xaAirErr("air-parse: invalid fact form");
    }
  } else {
    return xaAirErr("air-parse: invalid fact form");
  }
}

/** Tail-recursively parses a list of refinement facts, short-circuiting on the first error. */
export function xaAirParseFactsLoop(xs: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return xaAirOk(reverse(acc));
  } else {
    const fr = xaAirParseFact(head(xs));
    if (al_truthy(xaAirErrP(fr))) {
      return fr;
    } else {
      return xaAirParseFactsLoop(tail(xs), cons(tail(fr), acc));
    }
  }
}

/** Parses a function or block parameter (bare name defaulting to val, or typed with optional facts). */
export function xaAirParseParam(form: unknown): unknown {
  if (symbolp(form)) {
    const nm = xaAirValIdentStr(form);
    if ((nm === null)) {
      return xaAirErr("air-parse: invalid param name");
    } else {
      return xaAirOk([nm, "val", null]);
    }
  } else if ((pairp(form) && al_truthy(xaAirProperListP(form)) && (xaListLen(form) >= 2n))) {
    const nm = xaAirValIdentStr(head(form));
    if ((nm === null)) {
      return xaAirErr("air-parse: param name must be non-empty symbol or string (not t)");
    } else {
      const tr = xaAirParseType(nth(1n, form));
      if (al_truthy(xaAirErrP(tr))) {
        return tr;
      } else {
        const rest = tail(tail(form));
        if ((rest === null)) {
          return xaAirOk([nm, tail(tr), null]);
        } else if ((tail(rest) === null)) {
          const f1 = head(rest);
          if ((f1 === null)) {
            return xaAirOk([nm, tail(tr), null]);
          } else {
            const sfr = xaAirParseFact(f1);
            if ((!al_truthy(xaAirErrP(sfr)))) {
              return xaAirOk([nm, tail(tr), [tail(sfr)]]);
            } else if ((pairp(f1) && al_truthy(xaAirProperListP(f1)))) {
              const lfr = xaAirParseFactsLoop(f1, null);
              if (al_truthy(xaAirErrP(lfr))) {
                return lfr;
              } else {
                return xaAirOk([nm, tail(tr), tail(lfr)]);
              }
            } else {
              return sfr;
            }
          }
        } else {
          const fr = xaAirParseFactsLoop(rest, null);
          if (al_truthy(xaAirErrP(fr))) {
            return fr;
          } else {
            return xaAirOk([nm, tail(tr), tail(fr)]);
          }
        }
      }
    }
  } else {
    return xaAirErr("air-parse: malformed parameter");
  }
}

/** Tail-recursively parses a parameter list into canonical (name type facts) entries. */
export function xaAirParseParamsLoop(xs: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return xaAirOk(reverse(acc));
  } else {
    const pr = xaAirParseParam(head(xs));
    if (al_truthy(xaAirErrP(pr))) {
      return pr;
    } else {
      return xaAirParseParamsLoop(tail(xs), cons(tail(pr), acc));
    }
  }
}

/** Rejects duplicate SSA value names within a parameter list using a balanced string map. */
export function xaAirCheckDupParamsLoop(ps: unknown, seen: unknown): unknown {
  if ((ps === null)) {
    return xaAirOk(true);
  } else {
    const nm = nth(0n, head(ps));
    if (al_truthy(xaSbHasP(nm, seen))) {
      return xaAirErr(("air-parse: duplicate SSA value " + nm));
    } else {
      return xaAirCheckDupParamsLoop(tail(ps), xaSbPut(nm, true, seen));
    }
  }
}

/** Tail-recursively parses a function's return type signature list. */
export function xaAirParseRetsLoop(xs: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return xaAirOk(reverse(acc));
  } else {
    const tr = xaAirParseType(head(xs));
    if (al_truthy(xaAirErrP(tr))) {
      return tr;
    } else {
      return xaAirParseRetsLoop(tail(xs), cons(tail(tr), acc));
    }
  }
}

/** Folds a list of effect names or integer masks into a validated 9-bit effect bitmask. */
export function xaAirParseEffsLoop(xs: unknown, mask: unknown): unknown {
  if ((xs === null)) {
    return xaAirOk(mask);
  } else {
    const x = head(xs);
    if (numberp(x)) {
      if (((x >= 0n) && (x <= 511n))) {
        return xaAirParseEffsLoop(tail(xs), (mask | x));
      } else {
        return xaAirErr("air-parse: effect mask out of range 0..511");
      }
    } else {
      const s = xaAirIdentStr(x);
      if ((s === null)) {
        return xaAirErr("air-parse: invalid effect entry");
      } else {
        const b = xaAirEffBit(s);
        if (al_equal(b, 0n)) {
          return xaAirErr(("air-parse: unknown effect " + s));
        } else {
          return xaAirParseEffsLoop(tail(xs), (mask | b));
        }
      }
    }
  }
}

/** Folds a list of capability names or integer masks into a validated 10-bit capability bitmask (0..1023). */
export function xaAirParseCapsLoop(xs: unknown, mask: unknown): unknown {
  if ((xs === null)) {
    return xaAirOk(mask);
  } else {
    const x = head(xs);
    if (numberp(x)) {
      if (((x >= 0n) && (x <= 1023n))) {
        return xaAirParseCapsLoop(tail(xs), (mask | x));
      } else {
        return xaAirErr("air-parse: cap mask out of range 0..1023");
      }
    } else {
      const s = xaAirIdentStr(x);
      if ((s === null)) {
        return xaAirErr("air-parse: invalid cap entry");
      } else {
        const b = xaAirCapBit(s);
        if (al_equal(b, 0n)) {
          return xaAirErr(("air-parse: unknown cap " + s));
        } else {
          return xaAirParseCapsLoop(tail(xs), (mask | b));
        }
      }
    }
  }
}

/** Canonicalizes textual special floating-point literals (inf, +inf, -inf, nan). */
export function xaAirSpecialFloatStr(s: unknown): unknown {
  const low = stringDowncase(s);
  if ((al_equal(low, "inf") || al_equal(low, "+inf"))) {
    return "inf";
  } else if (al_equal(low, "-inf")) {
    return "-inf";
  } else if (al_equal(low, "nan")) {
    return "nan";
  } else {
    return null;
  }
}

/** Parses an (f ...) float immediate payload, accepting numbers, hex bit patterns, and special floats. */
export function xaAirParseOperandF(v: unknown): unknown {
  if (f64p(v)) {
    return xaAirOk([sym("imm-f"), f64ToStr(v)]);
  } else if (numberp(v)) {
    return xaAirOk([sym("imm-f"), f64ToStr(f64(v))]);
  } else if (symbolp(v)) {
    const s = symbolToString(v);
    if (al_truthy(xaAirHexImmP(s))) {
      return xaAirOk([sym("imm-f"), s]);
    } else {
      const sp = xaAirSpecialFloatStr(s);
      if (stringp(sp)) {
        return xaAirOk([sym("imm-f"), sp]);
      } else {
        return xaAirErr(("air-parse: invalid (f ...) float literal " + s));
      }
    }
  } else if (stringp(v)) {
    if (al_truthy(xaAirHexImmP(v))) {
      return xaAirOk([sym("imm-f"), v]);
    } else if (al_truthy(xaStdFlLitP(v))) {
      return xaAirOk([sym("imm-f"), f64ToStr(f64(v))]);
    } else {
      const sp = xaAirSpecialFloatStr(v);
      if (stringp(sp)) {
        return xaAirOk([sym("imm-f"), sp]);
      } else {
        return xaAirErr(("air-parse: invalid (f ...) float literal " + v));
      }
    }
  } else {
    return xaAirErr("air-parse: invalid (f ...) operand");
  }
}

/** Parses a non-block-ref AIR operand (literals, SSA vars, and tagged immediate forms). */
export function xaAirParseSimpleOperand(form: unknown): unknown {
  if ((form === null)) {
    return xaAirOk([sym("imm-nil")]);
  } else if (al_equal(form, true)) {
    return xaAirOk([sym("imm-t")]);
  } else if (symbolp(form)) {
    const s = symbolToString(form);
    if ((al_len(s) > 0n)) {
      return xaAirOk([sym("var"), s]);
    } else {
      return xaAirErr("air-parse: empty var name");
    }
  } else if (numberp(form)) {
    return xaAirOk([sym("imm-i"), form]);
  } else if (f64p(form)) {
    return xaAirOk([sym("imm-f"), f64ToStr(form)]);
  } else if (stringp(form)) {
    return xaAirOk([sym("imm-str"), form]);
  } else if ((pairp(form) && al_truthy(xaAirProperListP(form)))) {
    const hd = xaAirIdentStr(head(form));
    const n = xaListLen(form);
    if ((al_equal(hd, "i") && al_equal(n, 2n) && numberp(nth(1n, form)))) {
      return xaAirOk([sym("imm-i"), nth(1n, form)]);
    } else if ((al_equal(hd, "f") && al_equal(n, 2n))) {
      return xaAirParseOperandF(nth(1n, form));
    } else if ((al_equal(hd, "sym") && al_equal(n, 2n))) {
      const v = nth(1n, form);
      if (symbolp(v)) {
        return xaAirOk([sym("imm-sym"), symbolToString(v)]);
      } else if (stringp(v)) {
        return xaAirOk([sym("imm-sym"), stringDowncase(v)]);
      } else {
        return xaAirErr("air-parse: invalid (sym ...) operand");
      }
    } else if ((al_equal(hd, "str") && al_equal(n, 2n) && stringp(nth(1n, form)))) {
      return xaAirOk([sym("imm-str"), nth(1n, form)]);
    } else if ((al_equal(hd, "data") && al_equal(n, 2n))) {
      const lbl = xaAirIdentStr(nth(1n, form));
      if ((lbl === null)) {
        return xaAirErr("air-parse: invalid (data ...) operand");
      } else {
        return xaAirOk([sym("imm-data"), lbl]);
      }
    } else if ((al_equal(hd, "type") && al_equal(n, 2n))) {
      const tr = xaAirParseType(nth(1n, form));
      if (al_truthy(xaAirErrP(tr))) {
        return tr;
      } else {
        return xaAirOk([sym("imm-type"), tail(tr)]);
      }
    } else if ((al_equal(hd, "kind") && al_equal(n, 2n))) {
      const k = xaAirIdentStr(nth(1n, form));
      if (al_truthy(xaAirGuardKindP(k))) {
        return xaAirOk([sym("imm-kind"), k]);
      } else {
        return xaAirErr("air-parse: unknown kind in (kind ...)");
      }
    } else if ((al_equal(hd, "fact") && al_equal(n, 2n))) {
      const fr = xaAirParseFact(nth(1n, form));
      if (al_truthy(xaAirErrP(fr))) {
        return fr;
      } else {
        return xaAirOk([sym("imm-fact"), tail(fr)]);
      }
    } else if (al_equal(hd, "blk")) {
      return xaAirErr("air-parse: nested (blk ...) not allowed inside block-ref args");
    } else if ((al_equal(hd, "v") || al_equal(hd, "vec"))) {
      const tr = xaAirParseType(form);
      if (al_truthy(xaAirErrP(tr))) {
        return tr;
      } else {
        return xaAirOk([sym("imm-type"), tail(tr)]);
      }
    } else {
      return xaAirErr("air-parse: malformed operand form");
    }
  } else {
    return xaAirErr("air-parse: malformed operand");
  }
}

/** Tail-recursively parses the argument operands passed to a block target reference. */
export function xaAirParseBlkRefArgs(xs: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return xaAirOk(reverse(acc));
  } else {
    const or1 = xaAirParseSimpleOperand(head(xs));
    if (al_truthy(xaAirErrP(or1))) {
      return or1;
    } else {
      return xaAirParseBlkRefArgs(tail(xs), cons(tail(or1), acc));
    }
  }
}

/** Parses a block jump target as either a bare label or (label arg...) carrying block arguments. */
export function xaAirParseBlkRef(form: unknown): unknown {
  if ((symbolp(form) || stringp(form))) {
    const bn = xaAirIdentStr(form);
    if ((bn === null)) {
      return xaAirErr("air-parse: block ref name must be non-empty symbol or string");
    } else {
      return xaAirOk([sym("blk-ref"), bn, null]);
    }
  } else if ((pairp(form) && al_truthy(xaAirProperListP(form)))) {
    const bn = xaAirIdentStr(head(form));
    if ((bn === null)) {
      return xaAirErr("air-parse: block ref name must be non-empty symbol or string");
    } else {
      const ar = xaAirParseBlkRefArgs(tail(form), null);
      if (al_truthy(xaAirErrP(ar))) {
        return ar;
      } else {
        return xaAirOk([sym("blk-ref"), bn, tail(ar)]);
      }
    }
  } else {
    return xaAirErr("air-parse: malformed block ref");
  }
}

/** Parses any instruction operand, routing (blk ...) forms to block-ref parsing and others to simple operands. */
export function xaAirParseOperand(form: unknown): unknown {
  if ((pairp(form) &&
    al_truthy(xaAirProperListP(form)) &&
    (xaListLen(form) >= 2n) &&
    al_equal(xaAirIdentStr(head(form)), "blk"))) {
    return xaAirParseBlkRef(tail(form));
  } else {
    return xaAirParseSimpleOperand(form);
  }
}

/** Tests whether an S-expression is a trailing metadata clause (facts, src, ord, reuse, cap, eff, attr). */
export function xaAirClauseHeadP(x: unknown): unknown {
  if ((pairp(x) && al_truthy(xaAirProperListP(x)))) {
    const hd = xaAirIdentStr(head(x));
    return (
      al_equal(hd, "facts") ||
      (
        al_equal(hd, "src") ||
        (
          al_equal(hd, "ord") ||
          (
            al_equal(hd, "reuse") ||
            (al_equal(hd, "cap") || (al_equal(hd, "eff") || al_equal(hd, "attr")))
          )
        )
      )
    );
  } else {
    return null;
  }
}

/** Rejects (attr k v) keys that have dedicated first-class clause syntax. */
export function xaAirReservedAttrKeyP(k: unknown): unknown {
  return (
    al_equal(k, "ord") ||
    (
      al_equal(k, "reuse") ||
      (al_equal(k, "cap") || (al_equal(k, "eff") || (al_equal(k, "facts") || al_equal(k, "src"))))
    )
  );
}

/** Checks whether an attribute alist already contains a key to detect duplicate clauses. */
export function xaAirAttrHasKeyP(attrs: unknown, k: unknown): unknown {
  if ((attrs === null)) {
    return null;
  } else if (al_equal(nth(0n, head(attrs)), k)) {
    return true;
  } else {
    return xaAirAttrHasKeyP(tail(attrs), k);
  }
}

/** Strips trailing metadata clauses off a reversed raw argument list, separating operands from clauses. */
export function xaAirSplitTailClausesLoop(revXs: unknown, clauses: unknown): unknown {
  if ((pairp(revXs) && al_truthy(xaAirClauseHeadP(head(revXs))))) {
    return xaAirSplitTailClausesLoop(tail(revXs), cons(head(revXs), clauses));
  } else {
    return cons(reverse(revXs), clauses);
  }
}

/** Parses trailing instruction/terminator clauses into (facts src attrs), enforcing uniqueness and domains. */
export function xaAirParseClausesLoop(xs: unknown, facts: unknown, src: unknown, attrs: unknown): unknown {
  if ((xs === null)) {
    return xaAirOk([facts, src, reverse(attrs)]);
  } else {
    const cl = head(xs);
    if ((!(pairp(cl) && al_truthy(xaAirProperListP(cl))))) {
      return xaAirErr("air-parse: malformed trailing clause");
    } else {
      const hd = xaAirIdentStr(head(cl));
      const n = xaListLen(cl);
      if (al_equal(hd, "facts")) {
        const fr = xaAirParseFactsLoop(tail(cl), null);
        if (al_truthy(xaAirErrP(fr))) {
          return fr;
        } else {
          return xaAirParseClausesLoop(tail(xs), xaAppendFast(facts, tail(fr)), src, attrs);
        }
      } else if ((al_equal(hd, "src") && al_equal(n, 2n))) {
        const v = nth(1n, cl);
        if (((v === null) || (numberp(v) && (v >= 0n) && (v <= 2305843009213693951n)))) {
          return xaAirParseClausesLoop(tail(xs), facts, v, attrs);
        } else {
          return xaAirErr("air-parse: (src ...) expects non-negative fixnum or nil");
        }
      } else if ((al_equal(hd, "ord") && al_equal(n, 2n))) {
        const o = xaAirIdentStr(nth(1n, cl));
        if (((!stringp(o)) || (!al_truthy(xaAirOrdValidP(o))))) {
          return xaAirErr("air-parse: invalid (ord ...) clause");
        } else if (al_truthy(xaAirAttrHasKeyP(attrs, "ord"))) {
          return xaAirErr("air-parse: duplicate (ord ...) clause");
        } else {
          return xaAirParseClausesLoop(tail(xs), facts, src, cons(["ord", o], attrs));
        }
      } else if ((al_equal(hd, "reuse") && (n <= 2n))) {
        const rv = ((n === 2n) ? nth(1n, cl) : true);
        if (((!(rv === null)) && (!(al_equal(rv, true))))) {
          return xaAirErr("air-parse: (reuse ...) expects boolean or no args");
        } else if (al_truthy(xaAirAttrHasKeyP(attrs, "reuse"))) {
          return xaAirErr("air-parse: duplicate (reuse ...) clause");
        } else {
          return xaAirParseClausesLoop(tail(xs), facts, src, cons(["reuse", ((rv === null) ? null : true)], attrs));
        }
      } else if ((al_equal(hd, "cap") && al_equal(n, 2n))) {
        const cp = xaAirIdentStr(nth(1n, cl));
        if (((!stringp(cp)) || al_equal(xaAirCapBit(cp), 0n))) {
          return xaAirErr(("air-parse: invalid (cap ...) clause " + (stringp(cp) ? cp : "")));
        } else if (al_truthy(xaAirAttrHasKeyP(attrs, "cap"))) {
          return xaAirErr("air-parse: duplicate (cap ...) clause");
        } else {
          return xaAirParseClausesLoop(tail(xs), facts, src, cons(["cap", cp], attrs));
        }
      } else if ((al_equal(hd, "eff") && (n >= 2n))) {
        if (al_truthy(xaAirAttrHasKeyP(attrs, "eff"))) {
          return xaAirErr("air-parse: duplicate (eff ...) clause");
        } else {
          const er = xaAirParseEffsLoop(tail(cl), 0n);
          if (al_truthy(xaAirErrP(er))) {
            return er;
          } else {
            return xaAirParseClausesLoop(tail(xs), facts, src, cons(["eff", tail(er)], attrs));
          }
        }
      } else if ((al_equal(hd, "attr") && al_equal(n, 3n))) {
        const ak = xaAirIdentStr(nth(1n, cl));
        if ((!stringp(ak))) {
          return xaAirErr("air-parse: invalid (attr ...) key");
        } else if (al_truthy(xaAirReservedAttrKeyP(ak))) {
          return xaAirErr(("air-parse: reserved attr key " + ak));
        } else {
          return xaAirParseClausesLoop(tail(xs), facts, src, cons([ak, nth(2n, cl)], attrs));
        }
      } else {
        return xaAirErr(("air-parse: invalid or unknown clause " + (stringp(hd) ? hd : "")));
      }
    }
  }
}

/** Tail-recursively parses a homogeneous list of general AIR operands. */
export function xaAirParseOpListLoop(xs: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return xaAirOk(reverse(acc));
  } else {
    const or1 = xaAirParseOperand(head(xs));
    if (al_truthy(xaAirErrP(or1))) {
      return or1;
    } else {
      return xaAirParseOpListLoop(tail(xs), cons(tail(or1), acc));
    }
  }
}

/** Identifies memory and atomic ops whose first argument is a type token rather than a regular operand. */
export function xaAirOpTakesType0P(op: unknown): unknown {
  return (
    al_equal(op, "l.load") ||
    (
      al_equal(op, "l.load.imm") ||
      (
        al_equal(op, "l.load.vol") ||
        (
          al_equal(op, "l.store") ||
          (
            al_equal(op, "l.loadx") ||
            (
              al_equal(op, "l.storex") ||
              (
                al_equal(op, "l.load.acq") ||
                (
                  al_equal(op, "l.load.sc") ||
                  (
                    al_equal(op, "l.store.rel") ||
                    (
                      al_equal(op, "l.store.sc") ||
                      (
                        al_equal(op, "l.cas") ||
                        (
                          al_equal(op, "l.xchg") ||
                          (al_equal(op, "l.xadd") || (al_equal(op, "v.load") || al_equal(op, "v.store")))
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

/** Identifies call, trap, syscall, and symbol ops whose first argument is a bare symbol name. */
export function xaAirOpTakesSym0P(op: unknown): unknown {
  return (
    al_equal(op, "call") ||
    (
      al_equal(op, "call.u") ||
      (
        al_equal(op, "call.rt") ||
        (
          al_equal(op, "call.ext") ||
          (
            al_equal(op, "call.ext.raw") ||
            (
              al_equal(op, "tailcall") ||
              (
                al_equal(op, "tailcall.u") ||
                (
                  al_equal(op, "tailcall.rt") ||
                  (
                    al_equal(op, "h.clo.new") ||
                    (
                      al_equal(op, "l.cpu.has") ||
                      (al_equal(op, "l.sys") || (al_equal(op, "l.sym.addr") || al_equal(op, "trap")))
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

/** Identifies guard ops (h.is, h.check) whose first argument is a runtime kind tag. */
export function xaAirOpTakesKind0P(op: unknown): unknown {
  return (al_equal(op, "h.is") || al_equal(op, "h.check"));
}

/** Tests whether a raw argument parses as an explicit (type ...) form or a bare AIR type name. */
export function xaAirTypeFormP(x: unknown): unknown {
  return al_or(
    (
      pairp(x)
        ? (al_truthy(xaAirProperListP(x)) ? al_equal(xaAirIdentStr(head(x)), "type") : null)
        : null
    ),
    () => al_bool((!al_truthy(xaAirErrP(xaAirParseType(x)))))
  );
}

/** Parses a leading type argument, accepting either bare type syntax or explicit (type ...). */
export function xaAirParseTypeArg0(a0: unknown): unknown {
  if ((pairp(a0) && al_truthy(xaAirProperListP(a0)) && al_equal(xaAirIdentStr(head(a0)), "type"))) {
    return xaAirParseSimpleOperand(a0);
  } else {
    const tr = xaAirParseType(a0);
    if (al_truthy(xaAirErrP(tr))) {
      return tr;
    } else {
      return xaAirOk([sym("imm-type"), tail(tr)]);
    }
  }
}

/** Parses a leading symbol argument, promoting bare symbols or strings to (imm-sym ...) immediates. */
export function xaAirParseSymArg0(a0: unknown): unknown {
  if ((symbolp(a0) && (!(al_equal(a0, true))))) {
    const s = symbolToString(a0);
    if ((al_len(s) > 0n)) {
      return xaAirOk([sym("imm-sym"), s]);
    } else {
      return xaAirErr("air-parse: empty symbol arg");
    }
  } else if (stringp(a0)) {
    if ((al_len(a0) > 0n)) {
      return xaAirOk([sym("imm-sym"), a0]);
    } else {
      return xaAirErr("air-parse: empty string arg");
    }
  } else {
    return xaAirParseOperand(a0);
  }
}

/** Checks whether a string is a valid runtime guard kind (header kinds plus fix, nil, number, and list). */
export function xaAirGuardKindP(k: unknown): unknown {
  return (
    stringp(k) &&
    (
      al_bool((!(al_equal(k, "t")))) &&
      (
        al_equal(k, "fix") ||
        (
          al_equal(k, "nil") ||
          (al_equal(k, "number") || (al_equal(k, "list") || al_bool((!(xaAirKindInfo(k) === null)))))
        )
      )
    )
  );
}

/** Parses a leading kind argument for h.is/h.check, accepting bare names or (kind ...). */
export function xaAirParseKindArg0(a0: unknown): unknown {
  if ((pairp(a0) && al_truthy(xaAirProperListP(a0)) && al_equal(xaAirIdentStr(head(a0)), "kind"))) {
    return xaAirParseSimpleOperand(a0);
  } else {
    const k = xaAirIdentStr(a0);
    if (al_truthy(xaAirGuardKindP(k))) {
      return xaAirOk([sym("imm-kind"), k]);
    } else {
      return xaAirErr(("air-parse: unknown kind " + (stringp(k) ? k : "")));
    }
  }
}

/** Parses the refinement fact argument of h.refine, accepting bare fact syntax or (fact ...). */
export function xaAirParseFactArg(a1: unknown): unknown {
  if ((pairp(a1) && al_truthy(xaAirProperListP(a1)) && al_equal(xaAirIdentStr(head(a1)), "fact"))) {
    return xaAirParseSimpleOperand(a1);
  } else {
    const fr = xaAirParseFact(a1);
    if (al_truthy(xaAirErrP(fr))) {
      return fr;
    } else {
      return xaAirOk([sym("imm-fact"), tail(fr)]);
    }
  }
}

/** Parses a switch or h.case arm key (integer, symbol, string, (i ...), or (sym ...)). */
export function xaAirParseSwKey(k: unknown): unknown {
  if (numberp(k)) {
    return xaAirOk(k);
  } else if (symbolp(k)) {
    const s = symbolToString(k);
    if ((al_len(s) > 0n)) {
      return xaAirOk(s);
    } else {
      return xaAirErr("air-parse: empty switch key");
    }
  } else if (stringp(k)) {
    if ((al_len(k) > 0n)) {
      return xaAirOk(k);
    } else {
      return xaAirErr("air-parse: empty switch key");
    }
  } else if ((pairp(k) &&
    al_truthy(xaAirProperListP(k)) &&
    al_equal(xaAirIdentStr(head(k)), "sym") &&
    al_equal(xaListLen(k), 2n))) {
    const s = xaAirIdentStr(nth(1n, k));
    if (stringp(s)) {
      return xaAirOk(s);
    } else {
      return xaAirErr("air-parse: invalid switch key");
    }
  } else if ((pairp(k) &&
    al_truthy(xaAirProperListP(k)) &&
    al_equal(xaAirIdentStr(head(k)), "i") &&
    al_equal(xaListLen(k), 2n) &&
    numberp(nth(1n, k)))) {
    return xaAirOk(nth(1n, k));
  } else {
    return xaAirErr("air-parse: invalid switch key");
  }
}

/** Parses a single (key target) branch arm into a (sw-arm key blk-ref) record. */
export function xaAirParseSwArm(arm: unknown): unknown {
  if ((!(pairp(arm) && al_truthy(xaAirProperListP(arm)) && al_equal(xaListLen(arm), 2n)))) {
    return xaAirErr("air-parse: malformed switch arm");
  } else {
    const kr = xaAirParseSwKey(head(arm));
    if (al_truthy(xaAirErrP(kr))) {
      return kr;
    } else {
      const br1 = xaAirParseBlkRef(nth(1n, arm));
      if (al_truthy(xaAirErrP(br1))) {
        return br1;
      } else {
        return xaAirOk([sym("sw-arm"), tail(kr), tail(br1)]);
      }
    }
  }
}

/** Tail-recursively parses a list of switch arms into sw-arm records. */
export function xaAirParseSwArmsLoop(xs: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return xaAirOk(reverse(acc));
  } else {
    const ar = xaAirParseSwArm(head(xs));
    if (al_truthy(xaAirErrP(ar))) {
      return ar;
    } else {
      return xaAirParseSwArmsLoop(tail(xs), cons(tail(ar), acc));
    }
  }
}

/** Checks whether an element has the 2-item proper-list shape of a grouped switch arm. */
export function xaAirGroupedSwArmElemP(a: unknown): unknown {
  return (pairp(a) ? (al_truthy(xaAirProperListP(a)) ? al_equal(xaListLen(a), 2n) : null) : null);
}

/** Verifies that every entry in a candidate grouped switch-arm list has valid 2-item arm shape. */
export function xaAirAllSwArmsP(xs: unknown): unknown {
  if ((xs === null)) {
    return true;
  } else if (al_truthy(xaAirGroupedSwArmElemP(head(xs)))) {
    return xaAirAllSwArmsP(tail(xs));
  } else {
    return null;
  }
}

/** Distinguishes grouped ((k blk) ...) switch syntax from flat arm lists or tagged (i/sym ...) operands. */
export function xaAirGroupedSwArmsP(r1: unknown): unknown {
  if ((r1 === null)) {
    return true;
  } else if ((pairp(r1) && al_truthy(xaAirProperListP(r1)) && al_truthy(xaAirAllSwArmsP(r1)))) {
    const a0 = head(r1);
    const hd = xaAirIdentStr(head(a0));
    return ((al_bool((!(al_equal(hd, "i")))) && al_bool((!(al_equal(hd, "sym"))))) || pairp(nth(1n, a0)));
  } else {
    return null;
  }
}

/** Recognizes a (default target) clause in switch and h.case forms. */
export function xaAirDefaultClauseP(x: unknown): unknown {
  return (
    pairp(x)
      ? (
        al_truthy(xaAirProperListP(x))
          ? (al_equal(xaListLen(x), 2n) && al_equal(xaAirIdentStr(head(x)), "default"))
          : null
      )
      : null
  );
}

/** Identifies S-expression heads that denote tagged AIR operands rather than h.case dispatch arms. */
export function xaAirOperandTagHdP(hd: unknown): unknown {
  return (
    al_equal(hd, "i") ||
    (
      al_equal(hd, "f") ||
      (
        al_equal(hd, "sym") ||
        (
          al_equal(hd, "str") ||
          (
            al_equal(hd, "data") ||
            (
              al_equal(hd, "type") ||
              (al_equal(hd, "kind") || (al_equal(hd, "fact") || al_equal(hd, "blk")))
            )
          )
        )
      )
    )
  );
}

/** Parses flat h.case arguments, disambiguating (default ...), tagged operands, and (key target) arms. */
export function xaAirParseHcaseFlatLoop(xs: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return xaAirOk(reverse(acc));
  } else {
    const x = head(xs);
    if ((pairp(x) && al_truthy(xaAirProperListP(x)) && al_equal(xaListLen(x), 2n))) {
      const hd = xaAirIdentStr(head(x));
      const x1 = nth(1n, x);
      if (al_equal(hd, "default")) {
        const dr = xaAirParseBlkRef(x1);
        if (al_truthy(xaAirErrP(dr))) {
          return dr;
        } else {
          return xaAirParseHcaseFlatLoop(tail(xs), cons(tail(dr), acc));
        }
      } else if ((al_truthy(xaAirOperandTagHdP(hd)) && (!pairp(x1)))) {
        const or1 = xaAirParseOperand(x);
        if (al_truthy(xaAirErrP(or1))) {
          return or1;
        } else {
          return xaAirParseHcaseFlatLoop(tail(xs), cons(tail(or1), acc));
        }
      } else {
        const ar = xaAirParseSwArm(x);
        if (al_truthy(xaAirErrP(ar))) {
          return ar;
        } else {
          return xaAirParseHcaseFlatLoop(tail(xs), cons(tail(ar), acc));
        }
      }
    } else {
      const or1 = xaAirParseOperand(x);
      if (al_truthy(xaAirErrP(or1))) {
        return or1;
      } else {
        return xaAirParseHcaseFlatLoop(tail(xs), cons(tail(or1), acc));
      }
    }
  }
}

/** Parses h.case arms and optional default target in either grouped or flat textual syntax. */
export function xaAirParseHcaseTail(rest: unknown): unknown {
  if ((rest === null)) {
    return xaAirOk(null);
  } else {
    const r1 = head(rest);
    const tail_2 = tail(rest);
    if ((al_truthy(xaAirGroupedSwArmsP(r1)) &&
      ((tail_2 === null) || al_truthy(xaAirDefaultClauseP(head(tail_2)))))) {
      const ar = xaAirParseSwArmsLoop(r1, null);
      if (al_truthy(xaAirErrP(ar))) {
        return ar;
      } else if ((tail_2 === null)) {
        return xaAirOk(tail(ar));
      } else {
        const dr = xaAirParseBlkRef(nth(1n, head(tail_2)));
        const rr = xaAirParseOpListLoop(tail(tail_2), null);
        if (al_truthy(xaAirErrP(dr))) {
          return dr;
        } else if (al_truthy(xaAirErrP(rr))) {
          return rr;
        } else {
          return xaAirOk(xaAppendFast(tail(ar), cons(tail(dr), tail(rr))));
        }
      }
    } else {
      return xaAirParseHcaseFlatLoop(rest, null);
    }
  }
}

/** Parses a leading type argument followed by standard operands for typed memory and cast ops. */
export function xaAirParseTyped0AndRest(a0: unknown, rest: unknown): unknown {
  const r0 = xaAirParseTypeArg0(a0);
  if (al_truthy(xaAirErrP(r0))) {
    return r0;
  } else {
    const rr = xaAirParseOpListLoop(rest, null);
    if (al_truthy(xaAirErrP(rr))) {
      return rr;
    } else {
      return xaAirOk(cons(tail(r0), tail(rr)));
    }
  }
}

/** Parses a leading symbol argument followed by standard operands for calls, traps, and intrinsics. */
export function xaAirParseSym0AndRest(a0: unknown, rest: unknown): unknown {
  const r0 = xaAirParseSymArg0(a0);
  if (al_truthy(xaAirErrP(r0))) {
    return r0;
  } else {
    const rr = xaAirParseOpListLoop(rest, null);
    if (al_truthy(xaAirErrP(rr))) {
      return rr;
    } else {
      return xaAirOk(cons(tail(r0), tail(rr)));
    }
  }
}

/** Parses l.tc.load/l.tc.store arguments, handling the optional leading type before the TC slot name. */
export function xaAirParseTcArgs(op: unknown, a0: unknown, rest: unknown, n: unknown): unknown {
  if (((al_equal(op, "l.tc.load") && (al_equal(n, 2n) || al_equal(n, 3n))) ||
    (al_equal(op, "l.tc.store") && (al_equal(n, 3n) || al_equal(n, 4n))))) {
    if (al_truthy(xaAirTypeFormP(a0))) {
      const r0 = xaAirParseTypeArg0(a0);
      const r1 = xaAirParseSymArg0(head(rest));
      const rr = xaAirParseOpListLoop(tail(rest), null);
      if (al_truthy(xaAirErrP(r0))) {
        return r0;
      } else if (al_truthy(xaAirErrP(r1))) {
        return r1;
      } else if (al_truthy(xaAirErrP(rr))) {
        return rr;
      } else {
        return xaAirOk(cons(tail(r0), cons(tail(r1), tail(rr))));
      }
    } else {
      return xaAirParseSym0AndRest(a0, rest);
    }
  } else {
    return xaAirParseSym0AndRest(a0, rest);
  }
}

/** Identifies conversion and broadcast ops that accept an optional leading target-type argument. */
export function xaAirParseOptWidthOpP(op: unknown): unknown {
  return (
    al_equal(op, "l.zext") ||
    (
      al_equal(op, "l.sext") ||
      (
        al_equal(op, "l.trunc") ||
        (
          al_equal(op, "l.bitcast") ||
          (
            al_equal(op, "v.broadcast") ||
            (al_equal(op, "v.movemask") || (al_equal(op, "v.widen") || al_equal(op, "v.extract")))
          )
        )
      )
    )
  );
}

/** Dispatches op-specific argument parsing so bare types, symbols, kinds, facts, and h.case arms normalize cleanly. */
export function xaAirParseOpArgs(op: unknown, rawArgs: unknown): unknown {
  if ((rawArgs === null)) {
    return xaAirOk(null);
  } else {
    const a0 = head(rawArgs);
    const rest = tail(rawArgs);
    const n = xaListLen(rawArgs);
    if (al_truthy(xaAirOpTakesType0P(op))) {
      return xaAirParseTyped0AndRest(a0, rest);
    } else if ((al_equal(op, "l.tc.load") || al_equal(op, "l.tc.store"))) {
      return xaAirParseTcArgs(op, a0, rest, n);
    } else if ((al_equal(op, "l.store.wb") && al_equal(n, 4n) && al_truthy(xaAirTypeFormP(a0)))) {
      return xaAirParseTyped0AndRest(a0, rest);
    } else if ((al_truthy(xaAirParseOptWidthOpP(op)) && al_equal(n, 2n) && al_truthy(xaAirTypeFormP(a0)))) {
      return xaAirParseTyped0AndRest(a0, rest);
    } else if (al_truthy(xaAirOpTakesSym0P(op))) {
      return xaAirParseSym0AndRest(a0, rest);
    } else if (al_truthy(xaAirOpTakesKind0P(op))) {
      const r0 = xaAirParseKindArg0(a0);
      if (al_truthy(xaAirErrP(r0))) {
        return r0;
      } else {
        const rr = xaAirParseOpListLoop(rest, null);
        if (al_truthy(xaAirErrP(rr))) {
          return rr;
        } else {
          return xaAirOk(cons(tail(r0), tail(rr)));
        }
      }
    } else if ((al_equal(op, "h.refine") && al_equal(n, 2n))) {
      const r0 = xaAirParseOperand(a0);
      if (al_truthy(xaAirErrP(r0))) {
        return r0;
      } else {
        const r1 = xaAirParseFactArg(nth(1n, rawArgs));
        if (al_truthy(xaAirErrP(r1))) {
          return r1;
        } else {
          return xaAirOk([tail(r0), tail(r1)]);
        }
      }
    } else if ((al_equal(op, "h.catch.enter") && al_equal(n, 1n))) {
      const br1 = (
        (pairp(a0) && al_truthy(xaAirProperListP(a0)) && al_equal(xaAirIdentStr(head(a0)), "blk"))
          ? xaAirParseBlkRef(tail(a0))
          : xaAirParseBlkRef(a0)
      );
      if (al_truthy(xaAirErrP(br1))) {
        return br1;
      } else {
        return xaAirOk([tail(br1)]);
      }
    } else if ((al_equal(op, "l.fcmp") &&
      al_equal(n, 3n) &&
      (symbolp(a0) ||
        stringp(a0) ||
        (pairp(a0) && al_truthy(xaAirProperListP(a0)) && al_equal(xaAirIdentStr(head(a0)), "sym"))))) {
      return xaAirParseSym0AndRest(a0, rest);
    } else if ((al_equal(op, "v.reduce") &&
      (al_equal(n, 2n) || al_equal(n, 3n)) &&
      (symbolp(a0) ||
        stringp(a0) ||
        (pairp(a0) && al_truthy(xaAirProperListP(a0)) && al_equal(xaAirIdentStr(head(a0)), "sym"))))) {
      return xaAirParseSym0AndRest(a0, rest);
    } else if ((al_equal(op, "l.fence") && al_equal(n, 1n) && symbolp(a0))) {
      const s = xaAirIdentStr(a0);
      if ((s === null)) {
        return xaAirErr("air-parse: empty fence ordering");
      } else {
        return xaAirOk([[sym("imm-sym"), s]]);
      }
    } else if (al_equal(op, "h.struct.new")) {
      const k0 = xaAirIdentStr(a0);
      if ((stringp(k0) && (!(xaAirKindInfo(k0) === null)))) {
        const rr = xaAirParseOpListLoop(rest, null);
        if (al_truthy(xaAirErrP(rr))) {
          return rr;
        } else {
          return xaAirOk(cons([sym("imm-kind"), k0], tail(rr)));
        }
      } else {
        return xaAirParseOpListLoop(rawArgs, null);
      }
    } else if ((al_equal(op, "h.struct.get") && al_equal(n, 3n))) {
      const k0 = xaAirIdentStr(a0);
      if ((stringp(k0) && (!(xaAirKindInfo(k0) === null)))) {
        const rr = xaAirParseOpListLoop(rest, null);
        if (al_truthy(xaAirErrP(rr))) {
          return rr;
        } else {
          return xaAirOk(cons([sym("imm-kind"), k0], tail(rr)));
        }
      } else {
        return xaAirParseOpListLoop(rawArgs, null);
      }
    } else if (al_equal(op, "h.case")) {
      const r0 = xaAirParseOperand(a0);
      if (al_truthy(xaAirErrP(r0))) {
        return r0;
      } else {
        const rr = xaAirParseHcaseTail(rest);
        if (al_truthy(xaAirErrP(rr))) {
          return rr;
        } else {
          return xaAirOk(cons(tail(r0), tail(rr)));
        }
      }
    } else {
      return xaAirParseOpListLoop(rawArgs, null);
    }
  }
}

/** Parses a single SSA destination as either a bare name (defaulting to val) or (name type). */
export function xaAirParseDstSpec(spec: unknown): unknown {
  if (symbolp(spec)) {
    const nm = xaAirValIdentStr(spec);
    if ((nm === null)) {
      return xaAirErr("air-parse: invalid dst name");
    } else {
      return xaAirOk([nm, "val"]);
    }
  } else if (stringp(spec)) {
    const nm = xaAirValIdentStr(spec);
    if ((nm === null)) {
      return xaAirErr("air-parse: invalid dst name");
    } else {
      return xaAirOk([nm, "val"]);
    }
  } else if ((pairp(spec) && al_truthy(xaAirProperListP(spec)) && al_equal(xaListLen(spec), 2n))) {
    const nm = xaAirValIdentStr(head(spec));
    if ((nm === null)) {
      return xaAirErr("air-parse: dst name must be non-empty symbol or string (not t)");
    } else {
      const tr = xaAirParseType(nth(1n, spec));
      if (al_truthy(xaAirErrP(tr))) {
        return tr;
      } else {
        return xaAirOk([nm, tail(tr)]);
      }
    }
  } else {
    return xaAirErr("air-parse: malformed dst spec");
  }
}

/** Tail-recursively parses a multi-destination list for instructions returning multiple SSA values. */
export function xaAirParseDstsLoop(xs: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return xaAirOk(reverse(acc));
  } else {
    const dr = xaAirParseDstSpec(head(xs));
    if (al_truthy(xaAirErrP(dr))) {
      return dr;
    } else {
      return xaAirParseDstsLoop(tail(xs), cons(tail(dr), acc));
    }
  }
}

/** Disambiguates a single typed destination (v i64) from a 2-element list of untyped destinations. */
export function xaAirSingleTypedDstP(dstForm: unknown): unknown {
  if ((pairp(dstForm) && al_truthy(xaAirProperListP(dstForm)) && al_equal(xaListLen(dstForm), 2n))) {
    const nm = head(dstForm);
    const ty = nth(1n, dstForm);
    return (
      al_bool((!(xaAirValIdentStr(nm) === null))) &&
      al_bool((!al_truthy(xaAirErrP(xaAirParseType(ty)))))
    );
  } else {
    return null;
  }
}

/** Parses the destination clause of (= dst ...) for bare, single-typed, or multi-value bindings. */
export function xaAirParseDsts(dstForm: unknown): unknown {
  if ((dstForm === null)) {
    return xaAirOk(null);
  } else if (symbolp(dstForm)) {
    const nm = xaAirValIdentStr(dstForm);
    if ((nm === null)) {
      return xaAirErr("air-parse: invalid dst name");
    } else {
      return xaAirOk([[nm, "val"]]);
    }
  } else if (al_truthy(xaAirSingleTypedDstP(dstForm))) {
    const tr = xaAirParseType(nth(1n, dstForm));
    return xaAirOk([[xaAirValIdentStr(head(dstForm)), tail(tr)]]);
  } else if ((pairp(dstForm) && al_truthy(xaAirProperListP(dstForm)))) {
    return xaAirParseDstsLoop(dstForm, null);
  } else {
    return xaAirErr("air-parse: malformed dst list");
  }
}

/** Parses a single AIR instruction in either (= dst (op ...)) or void (op ...) form with trailing clauses. */
export function xaAirParseInst(form: unknown): unknown {
  if ((!(pairp(form) && al_truthy(xaAirProperListP(form))))) {
    return xaAirErr("air-parse: malformed instruction");
  } else {
    const hd = xaAirIdentStr(head(form));
    if (al_equal(hd, "=")) {
      if ((xaListLen(form) < 3n)) {
        return xaAirErr("air-parse: (= dst (op ...)) requires dst and op form");
      } else {
        const dr = xaAirParseDsts(nth(1n, form));
        const opform = nth(2n, form);
        const clauses = tail(tail(tail(form)));
        if (al_truthy(xaAirErrP(dr))) {
          return dr;
        } else if ((tail(dr) === null)) {
          return xaAirErr("air-parse: = requires at least one destination");
        } else if ((!(pairp(opform) && al_truthy(xaAirProperListP(opform))))) {
          return xaAirErr("air-parse: expected (op args...) in =");
        } else {
          const op = xaAirIdentStr(head(opform));
          if ((op === null)) {
            return xaAirErr("air-parse: op must be non-empty symbol or string");
          } else {
            const ar = xaAirParseOpArgs(op, tail(opform));
            const cr = xaAirParseClausesLoop(clauses, null, null, null);
            if (al_truthy(xaAirErrP(ar))) {
              return ar;
            } else if (al_truthy(xaAirErrP(cr))) {
              return cr;
            } else {
              const cinfo = tail(cr);
              return xaAirOk(xaAirMkInst(tail(dr), op, tail(ar), nth(0n, cinfo), nth(1n, cinfo), nth(2n, cinfo)));
            }
          }
        }
      }
    } else {
      const split = xaAirSplitTailClausesLoop(reverse(tail(form)), null);
      const rawArgs = head(split);
      const clauses = tail(split);
      if ((hd === null)) {
        return xaAirErr("air-parse: op must be non-empty symbol or string");
      } else {
        const ar = xaAirParseOpArgs(hd, rawArgs);
        const cr = xaAirParseClausesLoop(clauses, null, null, null);
        if (al_truthy(xaAirErrP(ar))) {
          return ar;
        } else if (al_truthy(xaAirErrP(cr))) {
          return cr;
        } else {
          const cinfo = tail(cr);
          return xaAirOk(xaAirMkInst(null, hd, tail(ar), nth(0n, cinfo), nth(1n, cinfo), nth(2n, cinfo)));
        }
      }
    }
  }
}

/** Parses a jump terminator supporting both (jump (blk args...)) and shorthand (jump blk args...). */
export function xaAirParseJumpTerm(rawArgs: unknown): unknown {
  if ((rawArgs === null)) {
    return xaAirErr("air-parse: jump requires target block");
  } else if ((al_equal(xaListLen(rawArgs), 1n) && pairp(head(rawArgs)))) {
    const br1 = xaAirParseBlkRef(head(rawArgs));
    if (al_truthy(xaAirErrP(br1))) {
      return br1;
    } else {
      return xaAirOk([tail(br1)]);
    }
  } else {
    const bn = xaAirIdentStr(head(rawArgs));
    if ((bn === null)) {
      return xaAirErr("air-parse: jump target must be block name");
    } else {
      const ar = xaAirParseBlkRefArgs(tail(rawArgs), null);
      if (al_truthy(xaAirErrP(ar))) {
        return ar;
      } else {
        return xaAirOk([[sym("blk-ref"), bn, tail(ar)]]);
      }
    }
  }
}

/** Parses a conditional br terminator's condition operand and true/false block references. */
export function xaAirParseBrTerm(rawArgs: unknown): unknown {
  if ((!(al_equal(xaListLen(rawArgs), 3n)))) {
    return xaAirErr("air-parse: br requires cond and 2 branch targets");
  } else {
    const cnd = xaAirParseOperand(nth(0n, rawArgs));
    const b1 = xaAirParseBlkRef(nth(1n, rawArgs));
    const b2 = xaAirParseBlkRef(nth(2n, rawArgs));
    if (al_truthy(xaAirErrP(cnd))) {
      return cnd;
    } else if (al_truthy(xaAirErrP(b1))) {
      return b1;
    } else if (al_truthy(xaAirErrP(b2))) {
      return b2;
    } else {
      return xaAirOk([tail(cnd), tail(b1), tail(b2)]);
    }
  }
}

/** Splits flat switch arguments at the (default ...) clause into arms, default, and trailing clauses. */
export function xaAirSplitSwitchFlat(xs: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return xaAirErr("air-parse: switch missing (default ...) clause");
  } else if (al_truthy(xaAirDefaultClauseP(head(xs)))) {
    return xaAirOk([reverse(acc), head(xs), tail(xs)]);
  } else {
    return xaAirSplitSwitchFlat(tail(xs), cons(head(xs), acc));
  }
}

/** Parses a switch terminator in grouped or flat arm syntax along with its default target and clauses. */
export function xaAirParseSwitchTerm(rawArgs: unknown): unknown {
  if ((xaListLen(rawArgs) < 2n)) {
    return xaAirErr("air-parse: switch requires value, arms, and default");
  } else {
    const vr = xaAirParseOperand(head(rawArgs));
    const rest = tail(rawArgs);
    if (al_truthy(xaAirErrP(vr))) {
      return vr;
    } else {
      const r1 = head(rest);
      if ((al_truthy(xaAirGroupedSwArmsP(r1)) &&
        (xaListLen(rest) >= 2n) &&
        al_truthy(xaAirDefaultClauseP(nth(1n, rest))))) {
        const ar = xaAirParseSwArmsLoop(r1, null);
        const dr = xaAirParseBlkRef(nth(1n, nth(1n, rest)));
        const cr = xaAirParseClausesLoop(tail(tail(rest)), null, null, null);
        if (al_truthy(xaAirErrP(ar))) {
          return ar;
        } else if (al_truthy(xaAirErrP(dr))) {
          return dr;
        } else if (al_truthy(xaAirErrP(cr))) {
          return cr;
        } else {
          return xaAirOk([cons(tail(vr), xaAppendFast(tail(ar), [tail(dr)])), tail(cr)]);
        }
      } else {
        const sr = xaAirSplitSwitchFlat(rest, null);
        if (al_truthy(xaAirErrP(sr))) {
          return sr;
        } else {
          const sinfo = tail(sr);
          const ar = xaAirParseSwArmsLoop(nth(0n, sinfo), null);
          const dr = xaAirParseBlkRef(nth(1n, nth(1n, sinfo)));
          const cr = xaAirParseClausesLoop(nth(2n, sinfo), null, null, null);
          if (al_truthy(xaAirErrP(ar))) {
            return ar;
          } else if (al_truthy(xaAirErrP(dr))) {
            return dr;
          } else if (al_truthy(xaAirErrP(cr))) {
            return cr;
          } else {
            return xaAirOk([cons(tail(vr), xaAppendFast(tail(ar), [tail(dr)])), tail(cr)]);
          }
        }
      }
    }
  }
}

/** Validates that a parsed terminator carries no (facts ...) clause and constructs the air-term record. */
export function xaAirFinishTerm(op: unknown, args: unknown, ci: unknown): unknown {
  if ((!(nth(0n, ci) === null))) {
    return xaAirErr("air-parse: terminators cannot have (facts ...) clause");
  } else {
    return xaAirOk(xaAirMkTerm(op, args, nth(1n, ci), nth(2n, ci)));
  }
}

/** Parses a basic block's final terminator form (br, switch, jump, ret, tailcall, trap, unreachable, h.catch-ret). */
export function xaAirParseTerm(form: unknown): unknown {
  if ((!(pairp(form) && al_truthy(xaAirProperListP(form))))) {
    return xaAirErr("air-parse: malformed terminator");
  } else {
    const op = xaAirIdentStr(head(form));
    if ((op === null)) {
      return xaAirErr("air-parse: terminator op must be symbol or string");
    } else if (al_equal(op, "=")) {
      return xaAirErr("air-parse: block cannot end with = instruction");
    } else if (al_equal(op, "br")) {
      const raw = tail(form);
      if ((xaListLen(raw) < 3n)) {
        return xaAirErr("air-parse: br requires cond and 2 targets");
      } else {
        const fixed = [nth(0n, raw), nth(1n, raw), nth(2n, raw)];
        const clauses = tail(tail(tail(raw)));
        const brr = xaAirParseBrTerm(fixed);
        const cr = xaAirParseClausesLoop(clauses, null, null, null);
        if (al_truthy(xaAirErrP(brr))) {
          return brr;
        } else if (al_truthy(xaAirErrP(cr))) {
          return cr;
        } else {
          return xaAirFinishTerm(op, tail(brr), tail(cr));
        }
      }
    } else if (al_equal(op, "switch")) {
      const swr = xaAirParseSwitchTerm(tail(form));
      if (al_truthy(xaAirErrP(swr))) {
        return swr;
      } else {
        const swi = tail(swr);
        return xaAirFinishTerm(op, nth(0n, swi), nth(1n, swi));
      }
    } else if (al_equal(op, "jump")) {
      const raw = tail(form);
      if ((raw === null)) {
        return xaAirErr("air-parse: jump requires target block");
      } else {
        const split = xaAirSplitTailClausesLoop(reverse(tail(raw)), null);
        const rawArgs = cons(head(raw), head(split));
        const clauses = tail(split);
        const ar = xaAirParseJumpTerm(rawArgs);
        const cr = xaAirParseClausesLoop(clauses, null, null, null);
        if (al_truthy(xaAirErrP(ar))) {
          return ar;
        } else if (al_truthy(xaAirErrP(cr))) {
          return cr;
        } else {
          return xaAirFinishTerm(op, tail(ar), tail(cr));
        }
      }
    } else {
      const split = xaAirSplitTailClausesLoop(reverse(tail(form)), null);
      const rawArgs = head(split);
      const clauses = tail(split);
      const ar = xaAirParseOpArgs(op, rawArgs);
      const cr = xaAirParseClausesLoop(clauses, null, null, null);
      if (al_truthy(xaAirErrP(ar))) {
        return ar;
      } else if (al_truthy(xaAirErrP(cr))) {
        return cr;
      } else {
        return xaAirFinishTerm(op, tail(ar), tail(cr));
      }
    }
  }
}

/** Tests whether an opcode mnemonic names a block terminator rather than an ordinary instruction. */
export function xaAirTermOpP(op: unknown): unknown {
  const info = xaAirOpInfoTerm(op);
  return al_bool((!(info === null)));
}

/** Tail-recursively parses a list of non-empty symbol or string attribute tags. */
export function xaAirParseStrAttrsLoop(xs: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return xaAirOk(reverse(acc));
  } else {
    const s = xaAirIdentStr(head(xs));
    if (stringp(s)) {
      return xaAirParseStrAttrsLoop(tail(xs), cons(s, acc));
    } else {
      return xaAirErr("air-parse: attr must be non-empty symbol or string");
    }
  }
}

/** Parses a block's body forms into sequential instructions and requires the final form to be a terminator. */
export function xaAirParseBlkInstsLoop(xs: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return xaAirErr("air-parse: block missing terminator");
  } else if ((tail(xs) === null)) {
    const lastf = head(xs);
    if ((!(pairp(lastf) && al_truthy(xaAirProperListP(lastf))))) {
      return xaAirErr("air-parse: malformed block terminator");
    } else {
      const hd = xaAirIdentStr(head(lastf));
      if (al_equal(hd, "=")) {
        return xaAirErr("air-parse: block cannot end with = instruction");
      } else if ((stringp(hd) && (!al_truthy(xaAirTermOpP(hd))) && (!(xaAirOpInfo(hd) === null)))) {
        return xaAirErr(("air-parse: block missing terminator after " + hd));
      } else {
        const tr = xaAirParseTerm(lastf);
        if (al_truthy(xaAirErrP(tr))) {
          return tr;
        } else {
          return xaAirOk(cons(reverse(acc), tail(tr)));
        }
      }
    }
  } else {
    const ir = xaAirParseInst(head(xs));
    if (al_truthy(xaAirErrP(ir))) {
      return ir;
    } else {
      return xaAirParseBlkInstsLoop(tail(xs), cons(tail(ir), acc));
    }
  }
}

/** Parses a (block name (params...) [(attrs ...)] insts... term) form into an air-blk record. */
export function xaAirParseBlock(form: unknown, blkId: unknown): unknown {
  if ((!(pairp(form) && al_truthy(xaAirProperListP(form)) && (xaListLen(form) >= 4n)))) {
    return xaAirErr("air-parse: malformed block form");
  } else {
    const hd = xaAirIdentStr(head(form));
    const bname = xaAirIdentStr(nth(1n, form));
    const pforms = nth(2n, form);
    const rest = tail(tail(tail(form)));
    if ((!(al_equal(hd, "block")))) {
      return xaAirErr("air-parse: expected (block ...)");
    } else if ((bname === null)) {
      return xaAirErr("air-parse: block name must be non-empty symbol or string");
    } else if ((!al_truthy(xaAirProperListP(pforms)))) {
      return xaAirErr("air-parse: block params must be a proper list");
    } else {
      const pr = xaAirParseParamsLoop(pforms, null);
      if (al_truthy(xaAirErrP(pr))) {
        return pr;
      } else {
        const hasAttrs = (
          pairp(rest)
            ? (
              pairp(head(rest))
                ? (
                  al_truthy(xaAirProperListP(head(rest)))
                    ? al_equal(xaAirIdentStr(head(head(rest))), "attrs")
                    : null
                )
                : null
            )
            : null
        );
        const ar = (al_truthy(hasAttrs) ? xaAirParseStrAttrsLoop(tail(head(rest)), null) : xaAirOk(null));
        const body = (al_truthy(hasAttrs) ? tail(rest) : rest);
        if (al_truthy(xaAirErrP(ar))) {
          return ar;
        } else {
          const br1 = xaAirParseBlkInstsLoop(body, null);
          if (al_truthy(xaAirErrP(br1))) {
            return br1;
          } else {
            const ilist = head(tail(br1));
            const term = tail(tail(br1));
            return xaAirOk(xaAirMkBlk(blkId, bname, tail(pr), xaAirListToVec(ilist), term, tail(ar)));
          }
        }
      }
    }
  }
}

/** Registers block parameter SSA bindings into the function value table, rejecting duplicate names. */
export function xaAirRegParamsValtbl(params: unknown, blkId: unknown, valtbl: unknown, valordRev: unknown, vid: unknown): unknown {
  if ((params === null)) {
    return xaAirOk([valtbl, valordRev, vid]);
  } else {
    const p = head(params);
    const pname = nth(0n, p);
    const pty = nth(1n, p);
    const pfacts = nth(2n, p);
    if (al_truthy(xaSbHasP(pname, valtbl))) {
      return xaAirErr(("air-parse: duplicate SSA value " + pname));
    } else {
      return xaAirRegParamsValtbl(tail(params), blkId, xaSbPut(pname, [vid, pty, pfacts, blkId, -1n, "param"], valtbl), cons(pname, valordRev), al_wrap((vid + 1n)));
    }
  }
}

/** Registers an instruction's SSA destination bindings into the value table, rejecting duplicate names. */
export function xaAirRegDstsValtbl(dsts: unknown, op: unknown, facts: unknown, blkId: unknown, idx: unknown, valtbl: unknown, valordRev: unknown, vid: unknown): unknown {
  if ((dsts === null)) {
    return xaAirOk([valtbl, valordRev, vid]);
  } else {
    const d = head(dsts);
    const dname = nth(0n, d);
    const dty = nth(1n, d);
    if (al_truthy(xaSbHasP(dname, valtbl))) {
      return xaAirErr(("air-parse: duplicate SSA value " + dname));
    } else {
      return xaAirRegDstsValtbl(tail(dsts), op, facts, blkId, idx, xaSbPut(dname, [vid, dty, facts, blkId, idx, op], valtbl), cons(dname, valordRev), al_wrap((vid + 1n)));
    }
  }
}

/** Walks all instructions in a block to populate the function's SSA value table and definition order. */
export function xaAirRegInstsValtbl(insts: unknown, i: unknown, n: unknown, blkId: unknown, valtbl: unknown, valordRev: unknown, vid: unknown): unknown {
  if ((i >= n)) {
    return xaAirOk([valtbl, valordRev, vid]);
  } else {
    const ins = al_vec_ref(insts, i);
    const dsts = xaAirInstDsts(ins);
    const op = xaAirInstOp(ins);
    const facts = xaAirInstFacts(ins);
    const str_2 = xaAirRegDstsValtbl(dsts, op, facts, blkId, i, valtbl, valordRev, vid);
    if (al_truthy(xaAirErrP(str_2))) {
      return str_2;
    } else {
      const st = tail(str_2);
      return xaAirRegInstsValtbl(insts, al_wrap((i + 1n)), n, blkId, nth(0n, st), nth(1n, st), nth(2n, st));
    }
  }
}

/** Parses all blocks in a function while building its value table, definition order, and block-name index. */
export function xaAirParseBlocksLoop(bforms: unknown, blkId: unknown, blkAcc: unknown, valtbl: unknown, valordRev: unknown, vid: unknown, blkidx: unknown): unknown {
  if ((bforms === null)) {
    return xaAirOk([reverse(blkAcc), valtbl, reverse(valordRev), blkidx]);
  } else {
    const br1 = xaAirParseBlock(head(bforms), blkId);
    if (al_truthy(xaAirErrP(br1))) {
      return br1;
    } else {
      const blk = tail(br1);
      const bname = xaAirBlkName(blk);
      const nblkidx = ((!(al_truthy(xaSbHasP(bname, blkidx)))) ? xaSbPut(bname, blkId, blkidx) : blkidx);
      const stpr = xaAirRegParamsValtbl(xaAirBlkParams(blk), blkId, valtbl, valordRev, vid);
      if (al_truthy(xaAirErrP(stpr))) {
        return stpr;
      } else {
        const stp = tail(stpr);
        const insts = xaAirBlkInsts(blk);
        const stir = xaAirRegInstsValtbl(insts, 0n, al_len(insts), blkId, nth(0n, stp), nth(1n, stp), nth(2n, stp));
        if (al_truthy(xaAirErrP(stir))) {
          return stir;
        } else {
          const sti = tail(stir);
          return xaAirParseBlocksLoop(tail(bforms), al_wrap((blkId + 1n)), cons(blk, blkAcc), nth(0n, sti), nth(1n, sti), nth(2n, sti), nblkidx);
        }
      }
    }
  }
}

/** Validates that an (entry ...) function attribute lists at least one valid exported alias. */
export function xaAirEntryAttrValidP(xs: unknown): unknown {
  return (pairp(xs) ? xaAirEntryAliasesOkP(xs) : null);
}

/** Checks that every entry-point alias in an (entry ...) attribute is a non-empty string or non-t symbol. */
export function xaAirEntryAliasesOkP(xs: unknown): unknown {
  if ((xs === null)) {
    return true;
  } else {
    const a = head(xs);
    if (((stringp(a) && (al_len(a) > 0n)) ||
      (symbolp(a) && (!(al_equal(a, true))) && (al_len(symbolToString(a)) > 0n)))) {
      return xaAirEntryAliasesOkP(tail(xs));
    } else {
      return null;
    }
  }
}

/** Parses a function's (attrs ...) clause, folding effects/caps bitmasks and preserving extra attributes. */
export function xaAirParseFnAttrsLoop(xs: unknown, effs: unknown, caps: unknown, attrs: unknown): unknown {
  if ((xs === null)) {
    return xaAirOk([effs, caps, reverse(attrs)]);
  } else {
    const x = head(xs);
    if ((pairp(x) && al_truthy(xaAirProperListP(x)) && al_equal(xaAirIdentStr(head(x)), "effects"))) {
      const er = xaAirParseEffsLoop(tail(x), effs);
      if (al_truthy(xaAirErrP(er))) {
        return er;
      } else {
        return xaAirParseFnAttrsLoop(tail(xs), tail(er), caps, attrs);
      }
    } else if ((pairp(x) && al_truthy(xaAirProperListP(x)) && al_equal(xaAirIdentStr(head(x)), "caps"))) {
      const cr = xaAirParseCapsLoop(tail(x), caps);
      if (al_truthy(xaAirErrP(cr))) {
        return cr;
      } else {
        return xaAirParseFnAttrsLoop(tail(xs), effs, tail(cr), attrs);
      }
    } else if ((pairp(x) && al_truthy(xaAirProperListP(x)) && al_equal(xaAirIdentStr(head(x)), "entry"))) {
      if (al_truthy(xaAirEntryAttrValidP(tail(x)))) {
        return xaAirParseFnAttrsLoop(tail(xs), effs, caps, cons(cons(sym("entry"), tail(x)), attrs));
      } else {
        return xaAirErr("air-parse: (entry ...) requires non-empty string or symbol aliases");
      }
    } else if ((symbolp(x) || stringp(x))) {
      const s = xaAirIdentStr(x);
      if (stringp(s)) {
        return xaAirParseFnAttrsLoop(tail(xs), effs, caps, cons(s, attrs));
      } else {
        return xaAirErr("air-parse: empty function attr");
      }
    } else if ((pairp(x) && al_truthy(xaAirProperListP(x)))) {
      return xaAirParseFnAttrsLoop(tail(xs), effs, caps, cons(x, attrs));
    } else {
      return xaAirErr("air-parse: invalid function attr");
    }
  }
}

/** Parses a (func name (params) [-> (rets)] [(attrs ...)] blocks...) form into an air-fn record. */
export function xaAirParseFunc(form: unknown): unknown {
  if ((!(pairp(form) && al_truthy(xaAirProperListP(form)) && (xaListLen(form) >= 4n)))) {
    return xaAirErr("air-parse: malformed func form");
  } else {
    const hd = xaAirIdentStr(head(form));
    const fname = xaAirIdentStr(nth(1n, form));
    const pforms = nth(2n, form);
    const afterP = tail(tail(tail(form)));
    if ((!(al_equal(hd, "func")))) {
      return xaAirErr("air-parse: expected (func ...)");
    } else if ((fname === null)) {
      return xaAirErr("air-parse: func name must be non-empty symbol or string");
    } else if ((!al_truthy(xaAirProperListP(pforms)))) {
      return xaAirErr("air-parse: func params must be a proper list");
    } else {
      const pr = xaAirParseParamsLoop(pforms, null);
      if (al_truthy(xaAirErrP(pr))) {
        return pr;
      } else {
        const dpr = xaAirCheckDupParamsLoop(tail(pr), null);
        if (al_truthy(xaAirErrP(dpr))) {
          return dpr;
        } else {
          const hasArrow = (pairp(afterP) && al_equal(xaAirIdentStr(head(afterP)), "->"));
          const rr = (
            al_truthy(hasArrow)
              ? (
                (pairp(tail(afterP)) && al_truthy(xaAirProperListP(nth(1n, afterP))))
                  ? xaAirParseRetsLoop(nth(1n, afterP), null)
                  : xaAirErr("air-parse: -> must be followed by proper return type list")
              )
              : xaAirOk(null)
          );
          const body0 = (al_truthy(hasArrow) ? tail(tail(afterP)) : afterP);
          if (al_truthy(xaAirErrP(rr))) {
            return rr;
          } else {
            const hasAttrs = (
              pairp(body0)
                ? (
                  pairp(head(body0))
                    ? (
                      al_truthy(xaAirProperListP(head(body0)))
                        ? al_equal(xaAirIdentStr(head(head(body0))), "attrs")
                        : null
                    )
                    : null
                )
                : null
            );
            const ar = (
              al_truthy(hasAttrs)
                ? xaAirParseFnAttrsLoop(tail(head(body0)), 0n, 0n, null)
                : xaAirOk([0n, 0n, null])
            );
            const bforms = (al_truthy(hasAttrs) ? tail(body0) : body0);
            if (al_truthy(xaAirErrP(ar))) {
              return ar;
            } else if ((bforms === null)) {
              return xaAirErr("air-parse: func requires at least one block");
            } else {
              const br1 = xaAirParseBlocksLoop(bforms, 0n, null, null, null, 0n, null);
              if (al_truthy(xaAirErrP(br1))) {
                return br1;
              } else {
                const ai = tail(ar);
                const bi = tail(br1);
                return xaAirOk(xaAirMkFn(fname, tail(pr), tail(rr), nth(0n, ai), nth(1n, ai), xaAirListToVec(nth(0n, bi)), nth(1n, bi), nth(2n, bi), nth(3n, bi), nth(2n, ai)));
              }
            }
          }
        }
      }
    }
  }
}

/** Tests whether a value is a non-float integer in the unsigned byte range 0..255. */
export function xaAirVByteIntP(x: unknown): unknown {
  return (numberp(x) && (al_bool((!f64p(x))) && (al_bool((x >= 0n)) && al_bool((x <= 255n)))));
}

/** Validates that a proper list contains only unsigned byte integers (0..255) for static data payloads. */
export function xaAirVByteListOkP(xs: unknown): unknown {
  if ((xs === null)) {
    return true;
  } else if (pairp(xs)) {
    if (al_truthy(xaAirVByteIntP(head(xs)))) {
      return xaAirVByteListOkP(tail(xs));
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/** Tail-recursively verifies that every element of a vector is an unsigned byte (0..255). */
export function xaAirVByteVecOkLoop(v: unknown, i: unknown, n: unknown): unknown {
  if ((i >= n)) {
    return true;
  } else if (al_truthy(xaAirVByteIntP(al_vec_ref(v, i)))) {
    return xaAirVByteVecOkLoop(v, al_wrap((i + 1n)), n);
  } else {
    return null;
  }
}

/** Tests whether a value is a vector of valid unsigned bytes (0..255). */
export function xaAirVByteVecOkP(v: unknown): unknown {
  return (vecp(v) ? xaAirVByteVecOkLoop(v, 0n, al_len(v)) : null);
}

/** Validates static (data ...) payload shapes for bytes (string/byte-list/byte-vec) and raw (plus integers). */
export function xaAirVDataPayloadOkP(kind: unknown, payload: unknown): unknown {
  if (al_equal(kind, "bytes")) {
    return (stringp(payload) ? true : al_or(xaAirVByteListOkP(payload), () => xaAirVByteVecOkP(payload)));
  } else if (al_equal(kind, "raw")) {
    return (
      (numberp(payload) && (!f64p(payload)))
        ? true
        : (stringp(payload) ? true : al_or(xaAirVByteListOkP(payload), () => xaAirVByteVecOkP(payload)))
    );
  } else {
    return true;
  }
}

/** Checks whether a static data kind is a known heap header kind, bytes, or raw. */
export function xaAirDataKindValidP(k: unknown): unknown {
  return (al_bool((!(xaAirKindInfo(k) === null))) || (al_equal(k, "bytes") || al_equal(k, "raw")));
}

/** Parses a module-level (data label kind payload) declaration after validating its kind and payload. */
export function xaAirParseData(form: unknown): unknown {
  if ((!(pairp(form) && al_truthy(xaAirProperListP(form)) && al_equal(xaListLen(form), 4n)))) {
    return xaAirErr("air-parse: (data LABEL KIND PAYLOAD) expects 3 arguments");
  } else {
    const lbl = xaAirIdentStr(nth(1n, form));
    const kind = xaAirIdentStr(nth(2n, form));
    const payload = nth(3n, form);
    if (((!stringp(lbl)) || (!stringp(kind)))) {
      return xaAirErr("air-parse: data label and kind must be non-empty symbols or strings");
    } else if ((!al_truthy(xaAirDataKindValidP(kind)))) {
      return xaAirErr(("air-parse: invalid data kind " + kind));
    } else if ((!(al_truthy(xaAirVDataPayloadOkP(kind, payload))))) {
      return xaAirErr(xaCat4("air-parse: invalid ", kind, " data payload on ", lbl));
    } else {
      return xaAirOk([lbl, kind, payload]);
    }
  }
}

/** Partitions top-level module body forms into (attrs ...), (data ...), and (func ...) lists. */
export function xaAirParseModItems(items: unknown, dataAcc: unknown, fnAcc: unknown, attrAcc: unknown): unknown {
  if ((items === null)) {
    return xaAirOk([reverse(dataAcc), reverse(fnAcc), reverse(attrAcc)]);
  } else {
    const it = head(items);
    if ((!(pairp(it) && al_truthy(xaAirProperListP(it))))) {
      return xaAirErr("air-parse: malformed module item");
    } else {
      const hd = xaAirIdentStr(head(it));
      if (al_equal(hd, "attrs")) {
        const ar = xaAirParseStrAttrsLoop(tail(it), null);
        if (al_truthy(xaAirErrP(ar))) {
          return ar;
        } else {
          return xaAirParseModItems(tail(items), dataAcc, fnAcc, xaRevPrepend(tail(ar), attrAcc));
        }
      } else if (al_equal(hd, "data")) {
        const dr = xaAirParseData(it);
        if (al_truthy(xaAirErrP(dr))) {
          return dr;
        } else {
          return xaAirParseModItems(tail(items), cons(tail(dr), dataAcc), fnAcc, attrAcc);
        }
      } else if (al_equal(hd, "func")) {
        const fr = xaAirParseFunc(it);
        if (al_truthy(xaAirErrP(fr))) {
          return fr;
        } else {
          return xaAirParseModItems(tail(items), dataAcc, cons(tail(fr), fnAcc), attrAcc);
        }
      } else {
        return xaAirErr(("air-parse: unknown module item " + (stringp(hd) ? hd : "")));
      }
    }
  }
}

/** Parses an (air-module name ...) S-expression into a complete air-mod record. */
export function xaAirParseMod(form: unknown): unknown {
  if ((!(pairp(form) && al_truthy(xaAirProperListP(form)) && (xaListLen(form) >= 2n)))) {
    return xaAirErr("air-parse: expected (air-module NAME ...)");
  } else {
    const hd = xaAirIdentStr(head(form));
    const mname = xaAirIdentStr(nth(1n, form));
    if ((!(al_equal(hd, "air-module")))) {
      return xaAirErr("air-parse: expected air-module");
    } else if ((mname === null)) {
      return xaAirErr("air-parse: module name must be non-empty symbol or string");
    } else {
      const ir = xaAirParseModItems(tail(tail(form)), null, null, null);
      if (al_truthy(xaAirErrP(ir))) {
        return ir;
      } else {
        const info = tail(ir);
        return xaAirOk(xaAirMkMod(mname, nth(0n, info), nth(1n, info), nth(2n, info)));
      }
    }
  }
}

/** Reads textual AIR source via xa-std-parse-lisp and parses its single top-level air-module. */
export function xaAirParseStr(src: unknown): unknown {
  if ((!stringp(src))) {
    return xaAirErr("air-parse: expected string source");
  } else {
    const forms = xaStdParseLisp(src);
    if ((forms === null)) {
      return xaAirErr("air-parse: empty input");
    } else if ((!al_truthy(xaAirProperListP(forms)))) {
      return xaAirErr("air-parse: malformed top-level forms");
    } else if (pairp(tail(forms))) {
      return xaAirErr("air-parse: expected single air-module form");
    } else {
      return xaAirParseMod(head(forms));
    }
  }
}

/** Renders a normalized scalar or SIMD vector AIR type to its canonical S-expression string. */
export function xaAirFmtType(ty: unknown): string {
  if (stringp(ty)) {
    return xaAirSymRepr(ty);
  } else if ((pairp(ty) && al_equal(head(ty), sym("vec")))) {
    return xaCat5("(v ", xaAirSymRepr(nth(1n, ty)), " ", numberToString(nth(2n, ty)), ")");
  } else {
    return "val";
  }
}

/** Renders an atomic or structured AIR refinement fact (kind, tag, range, len-of) to canonical text. */
export function xaAirFmtFact(f: unknown): string {
  if (stringp(f)) {
    return xaAirSymRepr(f);
  } else if (pairp(f)) {
    const hd = head(f);
    if (al_equal(hd, "kind")) {
      return ("(kind " + (xaAirSymRepr(nth(1n, f)) + ")"));
    } else if (al_equal(hd, "tag")) {
      return ("(tag " + (numberToString(nth(1n, f)) + ")"));
    } else if (al_equal(hd, "range")) {
      return xaCat5("(range ", numberToString(nth(1n, f)), " ", numberToString(nth(2n, f)), ")");
    } else if (al_equal(hd, "len-of")) {
      return ("(len-of " + (xaAirSymRepr(nth(1n, f)) + ")"));
    } else {
      return xaStdFormatSexp(f);
    }
  } else {
    return xaStdFormatSexp(f);
  }
}

/** Tail-recursively formats a list of refinement facts into printable strings. */
export function xaAirFmtFactsLoop(fs: readonly unknown[], acc: XaAirStrList): XaAirStrList {
  return xaAirMapListLoop(xaAirFmtFact, fs, acc);
}

/** Formats a function or block parameter as (name type) or (name type (facts...)). */
export function xaAirFmtParam(p: readonly unknown[]): string {
  const nm = xaAirSymRepr(nth(0n, p));
  const ty = xaAirFmtType(nth(1n, p));
  const fs = nth(2n, p);
  if ((fs === null)) {
    return xaCat5("(", nm, " ", ty, ")");
  } else {
    return xaCat5("(", nm, " ", ty, xaCat3(" (", xaAirJoinSp(xaAirFmtFactsLoop(fs, null)), "))"));
  }
}

/** Formats a parameter list as a parenthesized, space-separated sequence. */
export function xaAirFmtParamsLoop(ps: readonly unknown[], acc: XaAirStrList): string {
  if ((ps === null)) {
    return xaCat3("(", xaAirJoinSp(reverse(acc)), ")");
  } else {
    return xaAirFmtParamsLoop(tail(ps), cons(xaAirFmtParam(head(ps)), acc));
  }
}

/** Formats a function's return type list as a parenthesized, space-separated sequence. */
export function xaAirFmtRetsLoop(rs: readonly unknown[], acc: XaAirStrList): string {
  if ((rs === null)) {
    return xaCat3("(", xaAirJoinSp(reverse(acc)), ")");
  } else {
    return xaAirFmtRetsLoop(tail(rs), cons(xaAirFmtType(head(rs)), acc));
  }
}

/** Renders a float immediate as (f literal) for hex/numeric literals or (f "str") for special values. */
export function xaAirFmtImmF(s: string): string {
  if ((al_truthy(xaAirHexImmP(s)) || al_truthy(xaStdFlLitP(s)))) {
    return xaCat3("(f ", s, ")");
  } else {
    return xaCat3("(f ", xaStdEscapeStr(s), ")");
  }
}

/** Renders a non-block-ref AIR operand (SSA var or tagged immediate) into canonical syntax. */
export function xaAirFmtSimpleOperand(opnd: unknown): string {
  if ((!pairp(opnd))) {
    return xaStdFormatSexp(opnd);
  } else {
    const tag = head(opnd);
    if (al_equal(tag, sym("var"))) {
      return xaAirSymRepr(nth(1n, opnd));
    } else if (al_equal(tag, sym("imm-i"))) {
      return xaCat3("(i ", numberToString(nth(1n, opnd)), ")");
    } else if (al_equal(tag, sym("imm-f"))) {
      return xaAirFmtImmF(nth(1n, opnd));
    } else if (al_equal(tag, sym("imm-nil"))) {
      return "nil";
    } else if (al_equal(tag, sym("imm-t"))) {
      return "t";
    } else if (al_equal(tag, sym("imm-sym"))) {
      return xaCat3("(sym ", xaAirSymRepr(nth(1n, opnd)), ")");
    } else if (al_equal(tag, sym("imm-str"))) {
      return xaCat3("(str ", xaStdEscapeStr(nth(1n, opnd)), ")");
    } else if (al_equal(tag, sym("imm-data"))) {
      return xaCat3("(data ", xaAirSymRepr(nth(1n, opnd)), ")");
    } else if (al_equal(tag, sym("imm-type"))) {
      return xaCat3("(type ", xaAirFmtType(nth(1n, opnd)), ")");
    } else if (al_equal(tag, sym("imm-kind"))) {
      return xaCat3("(kind ", xaAirSymRepr(nth(1n, opnd)), ")");
    } else if (al_equal(tag, sym("imm-fact"))) {
      return xaCat3("(fact ", xaAirFmtFact(nth(1n, opnd)), ")");
    } else if (al_equal(tag, sym("blk-ref"))) {
      throw new Error("air-print: nested blk-ref not allowed in block-ref args");
    } else {
      return xaStdFormatSexp(opnd);
    }
  }
}

/** Tail-recursively formats a list of simple operands into canonical text fragments. */
export function xaAirFmtSimpleOpListLoop(xs: readonly unknown[], acc: XaAirStrList): XaAirStrList {
  return xaAirMapListLoop(xaAirFmtSimpleOperand, xs, acc);
}

/** Renders a block reference as a parenthesized (label args...) form (used in switch and h.case arms). */
export function xaAirFmtBlkRefList(br1: readonly unknown[]): string {
  const bn = xaAirSymRepr(nth(1n, br1));
  const args = nth(2n, br1);
  if ((args === null)) {
    return xaCat3("(", bn, ")");
  } else {
    return xaCat4("(", bn, " ", (xaAirJoinSp(xaAirFmtSimpleOpListLoop(args, null)) + ")"));
  }
}

/** Renders a br target as bare label when nullary or (label args...) when passing block arguments. */
export function xaAirFmtBlkRefBr(br1: readonly unknown[]): string {
  const bn = xaAirSymRepr(nth(1n, br1));
  const args = nth(2n, br1);
  if ((args === null)) {
    return bn;
  } else {
    return xaCat4("(", bn, " ", (xaAirJoinSp(xaAirFmtSimpleOpListLoop(args, null)) + ")"));
  }
}

/** Renders a switch arm key as a decimal integer or canonical AIR symbol. */
export function xaAirFmtSwKey(k: unknown): string {
  if (numberp(k)) {
    return numberToString(k);
  } else {
    return xaAirSymRepr(k);
  }
}

/** Renders a (sw-arm key blk-ref) entry as (key (label args...)). */
export function xaAirFmtSwArm(arm: readonly unknown[]): string {
  const k = xaAirFmtSwKey(nth(1n, arm));
  const br1 = xaAirFmtBlkRefList(nth(2n, arm));
  return xaCat5("(", k, " ", br1, ")");
}

/** Renders any instruction operand, including (blk label args...) references and sw-arm entries. */
export function xaAirFmtOperand(opnd: unknown): string {
  if ((!pairp(opnd))) {
    return xaStdFormatSexp(opnd);
  } else {
    const tag = head(opnd);
    if (al_equal(tag, sym("blk-ref"))) {
      const bn = xaAirSymRepr(nth(1n, opnd));
      const args = nth(2n, opnd);
      if ((args === null)) {
        return xaCat3("(blk ", bn, ")");
      } else {
        return xaCat3("(blk ", bn, (" " + (xaAirJoinSp(xaAirFmtSimpleOpListLoop(args, null)) + ")")));
      }
    } else if (al_equal(tag, sym("sw-arm"))) {
      return xaAirFmtSwArm(opnd);
    } else {
      return xaAirFmtSimpleOperand(opnd);
    }
  }
}

/** Tail-recursively formats a list of general AIR operands into canonical strings. */
export function xaAirFmtOpListLoop(xs: readonly unknown[], acc: XaAirStrList): XaAirStrList {
  return xaAirMapListLoop(xaAirFmtOperand, xs, acc);
}

/** Renders an attribute entry as its dedicated clause (ord/reuse/cap/eff) or generic (attr k v). */
export function xaAirFmtAttr(kv: unknown): unknown {
  if ((!(pairp(kv) && pairp(tail(kv))))) {
    return xaCat3("(attr unknown ", xaStdFormatSexp(kv), ")");
  } else {
    const k = nth(0n, kv);
    const v = nth(1n, kv);
    if (al_equal(k, "ord")) {
      return xaCat3("(ord ", (stringp(v) ? xaAirSymRepr(v) : xaStdFormatSexp(v)), ")");
    } else if (al_equal(k, "reuse")) {
      if ((v === null)) {
        return "(reuse nil)";
      } else {
        return "(reuse t)";
      }
    } else if (al_equal(k, "cap")) {
      return xaCat3("(cap ", (stringp(v) ? xaAirSymRepr(v) : xaStdFormatSexp(v)), ")");
    } else if (al_equal(k, "eff")) {
      if (numberp(v)) {
        const names = xaAirEffNames(v);
        if ((names === null)) {
          return "(eff 0)";
        } else {
          return xaCat3("(eff ", xaAirJoinSp(names), ")");
        }
      } else {
        return xaCat3("(eff ", (stringp(v) ? xaAirSymRepr(v) : xaStdFormatSexp(v)), ")");
      }
    } else {
      return xaCat5("(attr ", (stringp(k) ? xaAirSymRepr(k) : xaStdFormatSexp(k)), " ", xaStdFormatSexp(v), ")");
    }
  }
}

/** Tail-recursively formats an instruction or terminator attribute list into trailing clause strings. */
export function xaAirFmtAttrsClauses(attrs: unknown, acc: unknown): unknown {
  if ((attrs === null)) {
    return reverse(acc);
  } else {
    return xaAirFmtAttrsClauses(tail(attrs), cons(xaAirFmtAttr(head(attrs)), acc));
  }
}

/** Assembles trailing (facts ...), (src ...), and attribute clauses for canonical printing. */
export function xaAirFmtTailClauses(facts: unknown, src: unknown, attrs: unknown): unknown {
  const c1 = (
    (facts === null)
      ? null
      : [xaCat3("(facts ", xaAirJoinSp(xaAirFmtFactsLoop(facts, null)), ")")]
  );
  const c2 = ((src === null) ? c1 : xaAppendFast(c1, [xaCat3("(src ", numberToString(src), ")")]));
  const c3 = ((attrs === null) ? c2 : xaAppendFast(c2, xaAirFmtAttrsClauses(attrs, null)));
  return c3;
}

/** Formats a single SSA destination binding as (name type). */
export function xaAirFmtDst(d: unknown): unknown {
  return xaCat5("(", xaAirSymRepr(nth(0n, d)), " ", xaAirFmtType(nth(1n, d)), ")");
}

/** Formats a multi-value SSA destination list as ((v1 t1) (v2 t2) ...). */
export function xaAirFmtDstsLoop(ds: unknown, acc: unknown): unknown {
  if ((ds === null)) {
    return xaCat3("(", xaAirJoinSp(reverse(acc)), ")");
  } else {
    return xaAirFmtDstsLoop(tail(ds), cons(xaAirFmtDst(head(ds)), acc));
  }
}

/** Formats an instruction's destination list, omitting outer parens for single-result bindings. */
export function xaAirFmtDsts(ds: unknown): unknown {
  if ((tail(ds) === null)) {
    return xaAirFmtDst(head(ds));
  } else {
    return xaAirFmtDstsLoop(ds, null);
  }
}

/** Separates h.case arguments into formatted arms, the optional default block ref, and trailing operands. */
export function xaAirSplitHcaseArgs(xs: unknown, armsAcc: unknown, defBlk: unknown, extraAcc: unknown): unknown {
  if ((xs === null)) {
    return [reverse(armsAcc), defBlk, reverse(extraAcc)];
  } else {
    const x = head(xs);
    if ((pairp(x) && al_equal(head(x), sym("sw-arm")) && (defBlk === null) && (extraAcc === null))) {
      return xaAirSplitHcaseArgs(tail(xs), cons(xaAirFmtSwArm(x), armsAcc), defBlk, extraAcc);
    } else if ((pairp(x) && al_equal(head(x), sym("blk-ref")) && (defBlk === null) && (extraAcc === null))) {
      return xaAirSplitHcaseArgs(tail(xs), armsAcc, x, extraAcc);
    } else {
      return xaAirSplitHcaseArgs(tail(xs), armsAcc, defBlk, cons(xaAirFmtOperand(x), extraAcc));
    }
  }
}

/** Formats h.case into its canonical grouped-arms and (default ...) token sequence. */
export function xaAirFmtHcaseParts(args: unknown): unknown {
  if ((args === null)) {
    return ["h.case"];
  } else {
    const vstr = xaAirFmtOperand(head(args));
    const hc = xaAirSplitHcaseArgs(tail(args), null, null, null);
    const arms = nth(0n, hc);
    const defBlk = nth(1n, hc);
    const extras = nth(2n, hc);
    const armsStr = xaCat3("(", xaAirJoinSp(arms), ")");
    const p1 = ["h.case", vstr, armsStr];
    const p2 = (
      (defBlk === null)
        ? p1
        : xaAppendFast(p1, [xaCat3("(default ", xaAirFmtBlkRefList(defBlk), ")")])
    );
    return xaAppendFast(p2, extras);
  }
}

/** Renders the (op args...) RHS expression of an assignment instruction, special-casing h.case. */
export function xaAirFmtCallStr(op: unknown, args: unknown): unknown {
  if (al_equal(op, "h.case")) {
    return xaCat3("(", xaAirJoinSp(xaAirFmtHcaseParts(args)), ")");
  } else {
    const sop = xaAirSymRepr(op);
    if ((args === null)) {
      return xaCat3("(", sop, ")");
    } else {
      return xaCat5("(", sop, " ", xaAirJoinSp(xaAirFmtOpListLoop(args, null)), ")");
    }
  }
}

/** Renders a single AIR instruction line (assignment or void form) with 6-space indentation and clauses. */
export function xaAirFmtInst(ins: unknown): unknown {
  const dsts = xaAirInstDsts(ins);
  const op = xaAirInstOp(ins);
  const args = xaAirInstArgs(ins);
  const facts = xaAirInstFacts(ins);
  const src = xaAirInstSrc(ins);
  const attrs = xaAirInstAttrs(ins);
  const clauses = xaAirFmtTailClauses(facts, src, attrs);
  if ((dsts === null)) {
    const baseParts = (
      al_equal(op, "h.case")
        ? xaAirFmtHcaseParts(args)
        : cons(xaAirSymRepr(op), xaAirFmtOpListLoop(args, null))
    );
    const parts = xaAppendFast(baseParts, clauses);
    return xaCat3("      (", xaAirJoinSp(parts), ")");
  } else {
    const dstr = xaAirFmtDsts(dsts);
    const cstr = xaAirFmtCallStr(op, args);
    if ((clauses === null)) {
      return xaCat5("      (= ", dstr, " ", cstr, ")");
    } else {
      return xaCat5("      (= ", dstr, (" " + cstr), (" " + xaAirJoinSp(clauses)), ")");
    }
  }
}

/** Splits a switch terminator's argument tail into formatted arms and the final default block ref. */
export function xaAirFmtSwitchArms(xs: unknown, armsAcc: unknown): unknown {
  if ((xs === null)) {
    return cons(reverse(armsAcc), null);
  } else if ((tail(xs) === null)) {
    return cons(reverse(armsAcc), head(xs));
  } else {
    return xaAirFmtSwitchArms(tail(xs), cons(xaAirFmtSwArm(head(xs)), armsAcc));
  }
}

/** Renders a block's terminator line with canonical syntax for jump, br, switch, and general terminators. */
export function xaAirFmtTerm(tm: unknown): unknown {
  const op = xaAirTermOp(tm);
  const args = xaAirTermArgs(tm);
  const src = xaAirTermSrc(tm);
  const attrs = xaAirTermAttrs(tm);
  const clauses = xaAirFmtTailClauses(null, src, attrs);
  const core = ((al_equal(op, "jump") &&
    pairp(args) &&
    pairp(head(args)) &&
    al_equal(head(head(args)), sym("blk-ref"))) ? (() => {
    const br1 = head(args);
    const bn = xaAirSymRepr(nth(1n, br1));
    const bargs = nth(2n, br1);
    return cons("jump", cons(bn, xaAirFmtSimpleOpListLoop(bargs, null)));
  })() : ((al_equal(op, "br") && al_equal(xaListLen(args), 3n)) ? [
    "br",
    xaAirFmtOperand(nth(0n, args)),
    xaAirFmtBlkRefBr(nth(1n, args)),
    xaAirFmtBlkRefBr(nth(2n, args))
  ] : ((al_equal(op, "switch") && (xaListLen(args) >= 2n)) ? (() => {
    const vstr = xaAirFmtOperand(head(args));
    const sa = xaAirFmtSwitchArms(tail(args), null);
    const armsStr = xaCat3("(", xaAirJoinSp(head(sa)), ")");
    const defStr = xaCat3("(default ", xaAirFmtBlkRefList(tail(sa)), ")");
    return ["switch", vstr, armsStr, defStr];
  })() : cons(xaAirSymRepr(op), xaAirFmtOpListLoop(args, null)))));
  return xaCat3("      (", xaAirJoinSp(xaAppendFast(core, clauses)), ")");
}

/** Tail-recursively formats a list of attribute symbol names using canonical escaping. */
export function xaAirFmtSymList(xs: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return reverse(acc);
  } else {
    return xaAirFmtSymList(tail(xs), cons(xaAirSymRepr(head(xs)), acc));
  }
}

/** Appends all formatted instructions of a basic block onto a reversed string accumulator. */
export function xaAirFmtBlkInsts(insts: unknown, i: unknown, n: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return acc;
  } else {
    return xaAirFmtBlkInsts(insts, al_wrap((i + 1n)), n, cons("\n", cons(xaAirFmtInst(al_vec_ref(insts, i)), acc)));
  }
}

/** Appends a formatted (block ...) form (header, attrs, instructions, terminator) onto a reversed accumulator. */
export function xaAirFmtBlock(blk: unknown, acc: unknown): unknown {
  const bname = xaAirSymRepr(xaAirBlkName(blk));
  const pstr = xaAirFmtParamsLoop(xaAirBlkParams(blk), null);
  const attrs = xaAirBlkAttrs(blk);
  const insts = xaAirBlkInsts(blk);
  const term = xaAirBlkTerm(blk);
  const acc1 = cons("\n", cons(xaCat4("    (block ", bname, " ", pstr), acc));
  const acc2 = (
    (attrs === null)
      ? acc1
      : cons("\n", cons(xaCat3("      (attrs ", xaAirJoinSp(xaAirFmtSymList(attrs, null)), ")"), acc1))
  );
  const acc3 = xaAirFmtBlkInsts(insts, 0n, al_len(insts), acc2);
  const acc4 = cons(")", cons(xaAirFmtTerm(term), acc3));
  return acc4;
}

/** Appends all formatted basic blocks of a function onto a reversed string accumulator. */
export function xaAirFmtFnBlocks(blocks: unknown, i: unknown, n: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return acc;
  } else {
    return xaAirFmtFnBlocks(blocks, al_wrap((i + 1n)), n, xaAirFmtBlock(al_vec_ref(blocks, i), cons("\n", acc)));
  }
}

/** Formats non-effects/non-caps function attributes for inclusion in a function's (attrs ...) clause. */
export function xaAirFmtFnExtraAttrs(xs: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return reverse(acc);
  } else {
    const x = head(xs);
    return xaAirFmtFnExtraAttrs(tail(xs), cons((stringp(x) ? xaAirSymRepr(x) : xaStdFormatSexp(x)), acc));
  }
}

/** Collects formatted (effects ...), (caps ...), and extra attribute entries for a function header. */
export function xaAirFmtFnAttrs(fn: unknown): unknown {
  const effs = xaAirFnEffects(fn);
  const caps = xaAirFnCaps(fn);
  const extra = xaAirFnAttrs(fn);
  const p1 = (al_equal(effs, 0n) ? null : [xaCat3("(effects ", xaAirJoinSp(xaAirEffNames(effs)), ")")]);
  const p2 = (
    al_equal(caps, 0n)
      ? p1
      : xaAppendFast(p1, [xaCat3("(caps ", xaAirJoinSp(xaAirCapNames(caps)), ")")])
  );
  const p3 = ((extra === null) ? p2 : xaAppendFast(p2, xaAirFmtFnExtraAttrs(extra, null)));
  return p3;
}

/** Appends a complete formatted (func ...) definition onto a reversed string accumulator. */
export function xaAirFmtFnInto(fn: unknown, acc: unknown): unknown {
  const fname = xaAirSymRepr(xaAirFnName(fn));
  const pstr = xaAirFmtParamsLoop(xaAirFnParams(fn), null);
  const rstr = xaAirFmtRetsLoop(xaAirFnRets(fn), null);
  const fattrs = xaAirFmtFnAttrs(fn);
  const blocks = xaAirFnBlocks(fn);
  const hdr = xaCat5("  (func ", fname, " ", pstr, (" -> " + rstr));
  const acc1 = cons(hdr, acc);
  const __th_1 = (
    (fattrs === null)
      ? acc1
      : cons(xaCat3("    (attrs ", xaAirJoinSp(fattrs), ")"), cons("\n", acc1))
  );
  const __th_2 = xaAirFmtFnBlocks(blocks, 0n, al_len(blocks), __th_1);
  return cons(")", __th_2);
}

/** Renders a single air-fn record to a canonical S-expression string. */
export function xaAirPrintFn(fn: unknown): unknown {
  return xaJoinRev(xaAirFmtFnInto(fn, null));
}

/** Appends all formatted (data ...) declarations of a module onto a reversed string accumulator. */
export function xaAirFmtModData(ds: unknown, acc: unknown): unknown {
  if ((ds === null)) {
    return acc;
  } else {
    const d = head(ds);
    const line = xaCat5(
      "  (data ",
      xaAirSymRepr(nth(0n, d)),
      " ",
      xaAirSymRepr(nth(1n, d)),
      (" " + (xaStdFormatSexp(nth(2n, d)) + ")"))
    );
    return xaAirFmtModData(tail(ds), cons(line, cons("\n", acc)));
  }
}

/** Appends all formatted (func ...) definitions of a module onto a reversed string accumulator. */
export function xaAirFmtModFuncs(fns: unknown, acc: unknown): unknown {
  if ((fns === null)) {
    return acc;
  } else {
    return xaAirFmtModFuncs(tail(fns), xaAirFmtFnInto(head(fns), cons("\n", acc)));
  }
}

/** Renders a complete air-mod record to a canonical round-trippable S-expression string. */
export function xaAirPrintMod(mod: unknown): unknown {
  const mname = xaAirSymRepr(xaAirModName(mod));
  const attrs = xaAirModAttrs(mod);
  const data = xaAirModData(mod);
  const funcs = xaAirModFuncs(mod);
  const acc0 = [("(air-module " + mname)];
  const __th_1 = (
    (attrs === null)
      ? acc0
      : cons(xaCat3("  (attrs ", xaAirJoinSp(xaAirFmtSymList(attrs, null)), ")"), cons("\n", acc0))
  );
  const __th_2 = xaAirFmtModData(data, __th_1);
  const __th_3 = xaAirFmtModFuncs(funcs, __th_2);
  const __th_4 = cons(")", __th_3);
  return xaJoinRev(__th_4);
}

/** Formats a verifier diagnostic prefixed with [AIR verify], function name, optional block, and src span. */
export function xaAirVErrFmt(fnName: unknown, blkName: unknown, src: unknown, msg: string): string {
  const p0 = ("[AIR verify] " + al_str(fnName));
  const p1 = ((blkName === null) ? p0 : xaCat4(p0, " (", al_str(blkName), ")"));
  const p2 = ((src === null) ? p1 : xaCat4(p1, " (src ", al_str(src), ")"));
  return xaCat3(p2, ": ", msg);
}

/** Prepends a formatted AIR verifier diagnostic message to the accumulated error list. */
export function xaAirVPushErr(errs: XaAirStrList, fnName: unknown, blkName: unknown, src: unknown, msg: string): XaAirStrList {
  return cons(xaAirVErrFmt(fnName, blkName, src, msg), errs);
}

/** Returns the number of basic blocks whether stored as a vector or a plain list. */
export function xaAirVNblks(blocks: unknown): bigint {
  if (vecp(blocks)) {
    return al_len(blocks);
  } else {
    return xaListLen(blocks);
  }
}

/** Indexes the i-th basic block in the compiler's vector representation or in a list fixture. */
export function xaAirVBlkAt(blocks: unknown, i: bigint): unknown {
  if (pairp(blocks)) {
    return nth(i, blocks);
  } else if ((blocks === null)) {
    return null;
  } else {
    return al_vec_ref(blocks, i);
  }
}

/** Returns the instruction count of a block whether stored as a vector or a list. */
export function xaAirVNinsts(insts: unknown): bigint {
  if (vecp(insts)) {
    return al_len(insts);
  } else {
    return xaListLen(insts);
  }
}

/** Indexes the i-th instruction in the compiler's vector representation or in a list fixture. */
export function xaAirVInstAt(insts: unknown, i: bigint): unknown {
  if (pairp(insts)) {
    return nth(i, insts);
  } else if ((insts === null)) {
    return null;
  } else {
    return al_vec_ref(insts, i);
  }
}

/** Safely extracts the SSA name from a (name type [facts]) parameter entry. */
export function xaAirVParamName(p: unknown): unknown {
  if (pairp(p)) {
    return head(p);
  } else {
    return null;
  }
}

/** Safely extracts the AIR type from a parameter entry. */
export function xaAirVParamType(p: unknown): unknown {
  if ((pairp(p) && pairp(tail(p)))) {
    return nth(1n, p);
  } else {
    return null;
  }
}

/** Safely extracts the refinement fact list from a parameter entry. */
export function xaAirVParamFacts(p: unknown): unknown {
  if ((pairp(p) && pairp(tail(p)) && pairp(tail(tail(p))))) {
    return nth(2n, p);
  } else {
    return null;
  }
}

/** Safely extracts the SSA variable name from a (name type) instruction destination. */
export function xaAirVDstName(d: unknown): unknown {
  if (pairp(d)) {
    return head(d);
  } else {
    return null;
  }
}

/** Safely extracts the AIR type from a (name type) instruction destination. */
export function xaAirVDstType(d: unknown): unknown {
  if ((pairp(d) && pairp(tail(d)))) {
    return nth(1n, d);
  } else {
    return null;
  }
}

/** Safely extracts the leading tag symbol (var, imm-i, blk-ref, etc.) from a parsed operand. */
export function xaAirVOpTag(op: unknown): unknown {
  if (pairp(op)) {
    return head(op);
  } else {
    return null;
  }
}

/** Reads the first payload field, returning nil on a short or malformed operand. */
export function xaAirVOpArg1(op: unknown): unknown {
  return nth(1n, op);
}

/** Reads the second payload field, returning nil on a short or malformed operand. */
export function xaAirVOpArg2(op: unknown): unknown {
  return nth(2n, op);
}

/** Linearly tests whether a value is equal to any element of a list. */
export function xaAirVInListP<A>(x: A, xs: readonly A[]): boolean {
  if ((xs === null)) {
    return null;
  } else if (al_equal(x, head(xs))) {
    return true;
  } else {
    return xaAirVInListP(x, tail(xs));
  }
}

/** Tail-recursively deduplicates a list of integer block IDs while preserving first-seen order. */
export function xaAirVDedupIntsLoop(xs: XaAirIntList, seen: unknown, acc: XaAirIntList): XaAirIntList {
  if ((xs === null)) {
    return reverse(acc);
  } else {
    const x = head(xs);
    if ((!(al_truthy(xaSbHasP(x, seen))))) {
      return xaAirVDedupIntsLoop(tail(xs), xaSbPut(x, true, seen), cons(x, acc));
    } else {
      return xaAirVDedupIntsLoop(tail(xs), seen, acc);
    }
  }
}

/** Removes duplicate integer IDs from a list while preserving order. */
export function xaAirVDedupInts(xs: XaAirIntList): XaAirIntList {
  return xaAirVDedupIntsLoop(xs, null, null);
}

/** Tests bare tags and pair heads without formatting the whole pair for a normal tag key. */
export function xaAirVHasTagP(items: readonly unknown[], key: string): boolean {
  if ((items === null)) {
    return null;
  } else {
    const it = head(items);
    if (al_truthy((
      pairp(it)
        ? (
          al_equal(al_str(head(it)), key)
            ? true
            : (
              al_truthy(al_or(stringEqAt(key, 0n, "("), () => stringEqAt(key, 0n, "'")))
                ? al_equal(al_str(it), key)
                : null
            )
        )
        : al_equal(al_str(it), key)
    ))) {
      return true;
    } else {
      return xaAirVHasTagP(tail(items), key);
    }
  }
}

/** Looks up a (key val) pair in an attribute or fact list, returning (t . val) or nil. */
export function xaAirVGetTagVal(items: readonly unknown[], key: string): unknown {
  if ((items === null)) {
    return null;
  } else {
    const it = head(items);
    const tail_2 = (pairp(it) ? tail(it) : null);
    if ((pairp(tail_2) && al_equal(al_str(head(it)), key))) {
      return cons(true, head(tail_2));
    } else {
      return xaAirVGetTagVal(tail(items), key);
    }
  }
}

/** Counts how many (key ...) pair entries in a list match a given tag name. */
export function xaAirVCountTag(items: readonly unknown[], key: string, acc: bigint): bigint {
  if ((items === null)) {
    return acc;
  } else {
    const it = head(items);
    if ((pairp(it) && al_equal(al_str(head(it)), key))) {
      return xaAirVCountTag(tail(items), key, al_wrap((acc + 1n)));
    } else {
      return xaAirVCountTag(tail(items), key, acc);
    }
  }
}

/** Tests whether an attribute list contains a given attribute key. */
export function xaAirVHasAttrP(attrs: readonly unknown[], key: string): boolean {
  return xaAirVHasTagP(attrs, key);
}

/** Retrieves the value associated with a key in an attribute list as (t . val) or nil. */
export function xaAirVGetAttr(attrs: readonly unknown[], key: string): unknown {
  return xaAirVGetTagVal(attrs, key);
}

/** Tests whether a refinement fact list contains a given fact name. */
export function xaAirVHasFactP(facts: readonly unknown[], fname: string): boolean {
  return xaAirVHasTagP(facts, fname);
}

/** Retrieves the payload of a structured refinement fact as (t . val) or nil. */
export function xaAirVGetFact(facts: readonly unknown[], fname: string): unknown {
  return xaAirVGetTagVal(facts, fname);
}

/** Removes a key from a map-backed verifier set, treating nil as the empty set. */
export function xaAirVSetDel(k: unknown, m: unknown): unknown {
  if ((m === null)) {
    return null;
  } else {
    return mapDel(m, k);
  }
}

/** Removes all block parameter SSA names from a map set (killing block-entry definitions). */
export function xaAirVSetDelParams(params: unknown, m: unknown): unknown {
  if ((params === null)) {
    return m;
  } else {
    return xaAirVSetDelParams(tail(params), xaAirVSetDel(xaAirVParamName(head(params)), m));
  }
}

/** Removes all instruction destination SSA names from a map set (killing instruction definitions). */
export function xaAirVSetDelDsts(dsts: unknown, m: unknown): unknown {
  if ((dsts === null)) {
    return m;
  } else {
    return xaAirVSetDelDsts(tail(dsts), xaAirVSetDel(xaAirVDstName(head(dsts)), m));
  }
}

/** Merges keys from the first map into an accumulator map during verifier set union. */
export function xaAirVSetUnionLoop(keys: unknown, m1: unknown, acc: unknown): unknown {
  if ((keys === null)) {
    return acc;
  } else {
    const k = head(keys);
    const h = xaSbGet(k, m1);
    if ((h === null)) {
      return xaAirVSetUnionLoop(tail(keys), m1, acc);
    } else {
      return xaAirVSetUnionLoop(tail(keys), m1, xaSbPut(k, tail(h), acc));
    }
  }
}

/** Inserts only keys absent from the accumulator map so first-map values win on union. */
export function xaAirVSetUnionMissingLoop(keys: unknown, m2: unknown, acc: unknown): unknown {
  if ((keys === null)) {
    return acc;
  } else {
    const k = head(keys);
    if (al_truthy(xaSbHasP(k, acc))) {
      return xaAirVSetUnionMissingLoop(tail(keys), m2, acc);
    } else {
      const h = xaSbGet(k, m2);
      if ((h === null)) {
        return xaAirVSetUnionMissingLoop(tail(keys), m2, acc);
      } else {
        return xaAirVSetUnionMissingLoop(tail(keys), m2, xaSbPut(k, tail(h), acc));
      }
    }
  }
}

/** Computes the union of two map-backed verifier sets, scanning the smaller map for speed. */
export function xaAirVSetUnion(m1: unknown, m2: unknown, orderedKeys: unknown): unknown {
  if (((m1 === null) || (al_len(m1) === 0n))) {
    if ((m2 === null)) {
      return new Map();
    } else {
      return m2;
    }
  } else if (((m2 === null) || (al_len(m2) === 0n))) {
    return m1;
  } else if ((al_len(m1) <= al_len(m2))) {
    return xaAirVSetUnionLoop(mapKeys(m1), m1, m2);
  } else {
    return xaAirVSetUnionMissingLoop(mapKeys(m2), m2, m1);
  }
}

/** Retains keys present in both maps while keeping values from the first map. */
export function xaAirVSetInterLoop(keys: unknown, m1: unknown, m2: unknown, acc: unknown): unknown {
  if ((keys === null)) {
    return acc;
  } else {
    const k = head(keys);
    const h1 = xaSbGet(k, m1);
    if (((!(h1 === null)) && al_truthy(xaSbHasP(k, m2)))) {
      return xaAirVSetInterLoop(tail(keys), m1, m2, xaSbPut(k, tail(h1), acc));
    } else {
      return xaAirVSetInterLoop(tail(keys), m1, m2, acc);
    }
  }
}

/** Computes the intersection of two map-backed verifier sets by scanning the smaller map. */
export function xaAirVSetInter(m1: unknown, m2: unknown, orderedKeys: unknown): unknown {
  if (((m1 === null) || (al_len(m1) === 0n))) {
    return new Map();
  } else if (((m2 === null) || (al_len(m2) === 0n))) {
    return new Map();
  } else if ((al_len(m1) <= al_len(m2))) {
    return xaAirVSetInterLoop(mapKeys(m1), m1, m2, new Map());
  } else {
    return xaAirVSetInterLoop(mapKeys(m2), m1, m2, new Map());
  }
}

/** Checks whether every key present in the first map also exists in the second. */
export function xaAirVSetSubsetLoop(keys: unknown, m1: unknown, m2: unknown): unknown {
  if ((keys === null)) {
    return true;
  } else {
    const k = head(keys);
    if ((al_truthy(xaSbHasP(k, m1)) && (!(al_truthy(xaSbHasP(k, m2)))))) {
      return null;
    } else {
      return xaAirVSetSubsetLoop(tail(keys), m1, m2);
    }
  }
}

/** Tests set equality between two map-backed sets via cardinality and key containment. */
export function xaAirVSetEqP(m1: unknown, m2: unknown, orderedKeys: unknown): unknown {
  const n1 = ((m1 === null) ? 0n : al_len(m1));
  const n2 = ((m2 === null) ? 0n : al_len(m2));
  if ((!(n1 === n2))) {
    return null;
  } else if ((n1 === 0n)) {
    return true;
  } else {
    return xaAirVSetSubsetLoop(mapKeys(m1), m1, m2);
  }
}

/**
 * True when `new`, the xa-air-v-set-union of the set `old` (nil for empty) with another set, has more members than
 * `old`: a union contains `old`, so equal sizes mean equal sets and no key scan is needed.
 */
export function xaAirVSetGrewP(old: unknown, new_: unknown): unknown {
  return al_bool((!(((old === null) ? 0n : al_len(old)) === ((new_ === null) ? 0n : al_len(new_)))));
}

/** Pushes a block ID onto a dataflow worklist if not already queued, updating the membership map. */
export function xaAirVWlPush(b: unknown, wl: unknown, inWl: unknown): unknown {
  if ((!(al_truthy(xaSbHasP(b, inWl))))) {
    return cons(cons(b, wl), xaSbPut(b, true, inWl));
  } else {
    return cons(wl, inWl);
  }
}

/** Enqueues a list of block IDs onto a deduplicated dataflow worklist. */
export function xaAirVWlPushList(bs: unknown, wl: unknown, inWl: unknown): unknown {
  if ((bs === null)) {
    return cons(wl, inWl);
  } else {
    const p = xaAirVWlPush(head(bs), wl, inWl);
    return xaAirVWlPushList(tail(bs), head(p), tail(p));
  }
}

/** Initializes a deduplicated dataflow worklist and membership map from an ordered block list. */
export function xaAirVWlInitLoop(bs: unknown, wl: unknown, inWl: unknown): unknown {
  if ((bs === null)) {
    return cons(reverse(wl), inWl);
  } else {
    const b = head(bs);
    if ((!(al_truthy(xaSbHasP(b, inWl))))) {
      return xaAirVWlInitLoop(tail(bs), cons(b, wl), xaSbPut(b, true, inWl));
    } else {
      return xaAirVWlInitLoop(tail(bs), wl, inWl);
    }
  }
}

/** Records unique SSA destination names of an instruction into a seen-set and ordered list. */
export function xaAirVCollectAllVarsDsts(dsts: unknown, seen: unknown, acc: unknown): unknown {
  if ((dsts === null)) {
    return cons(seen, acc);
  } else {
    const nm = xaAirVDstName(head(dsts));
    if ((!(al_truthy(xaSbHasP(nm, seen))))) {
      return xaAirVCollectAllVarsDsts(tail(dsts), xaSbPut(nm, true, seen), cons(nm, acc));
    } else {
      return xaAirVCollectAllVarsDsts(tail(dsts), seen, acc);
    }
  }
}

/** Records unique SSA parameter names into a seen-set and ordered list. */
export function xaAirVCollectAllVarsParams(params: unknown, seen: unknown, acc: unknown): unknown {
  if ((params === null)) {
    return cons(seen, acc);
  } else {
    const nm = xaAirVParamName(head(params));
    if ((!(al_truthy(xaSbHasP(nm, seen))))) {
      return xaAirVCollectAllVarsParams(tail(params), xaSbPut(nm, true, seen), cons(nm, acc));
    } else {
      return xaAirVCollectAllVarsParams(tail(params), seen, acc);
    }
  }
}

/** Collects unique SSA variable names defined across a block's instruction array. */
export function xaAirVCollectAllVarsInsts(insts: unknown, i: unknown, n: unknown, seen: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return cons(seen, acc);
  } else {
    const inst = xaAirVInstAt(insts, i);
    const res = xaAirVCollectAllVarsDsts(xaAirInstDsts(inst), seen, acc);
    return xaAirVCollectAllVarsInsts(insts, al_wrap((i + 1n)), n, head(res), tail(res));
  }
}

/** Collects all SSA variable names defined across every block when valord is not pre-populated. */
export function xaAirVCollectAllVarsBlks(blocks: unknown, b: unknown, nb: unknown, seen: unknown, acc: unknown): unknown {
  if ((b >= nb)) {
    return reverse(acc);
  } else {
    const blk = xaAirVBlkAt(blocks, b);
    const r1 = xaAirVCollectAllVarsParams(xaAirBlkParams(blk), seen, acc);
    const insts = xaAirBlkInsts(blk);
    const r2 = xaAirVCollectAllVarsInsts(insts, 0n, xaAirVNinsts(insts), head(r1), tail(r1));
    return xaAirVCollectAllVarsBlks(blocks, al_wrap((b + 1n)), nb, head(r2), tail(r2));
  }
}

/** Returns the function's canonical SSA variable order, scanning blocks if valord is absent. */
export function xaAirVOrderedVars(fn: unknown): unknown {
  const vo = xaAirFnValord(fn);
  if ((!(vo === null))) {
    return vo;
  } else {
    const blocks = xaAirFnBlocks(fn);
    return xaAirVCollectAllVarsBlks(blocks, 0n, xaAirVNblks(blocks), null, null);
  }
}

/** Looks up an SSA variable's metadata tuple (vid ty facts blk idx op) in valtbl (nil when absent or without a table). */
export function xaAirVValEntry(vname: unknown, valtbl: unknown): unknown {
  if ((valtbl === null)) {
    return null;
  } else {
    return valtbl.get(vname);
  }
}

/** Looks up an SSA variable's declared AIR type from valtbl; nth already handles an absent entry. */
export function xaAirVValType(vname: unknown, valtbl: unknown): unknown {
  return nth(1n, ((valtbl === null) ? null : valtbl.get(vname)));
}

/** Looks up an SSA variable's declared refinement facts from valtbl. */
export function xaAirVValFacts(vname: unknown, valtbl: unknown): unknown {
  return nth(2n, ((valtbl === null) ? null : valtbl.get(vname)));
}

/** Infers an operand's AIR type from valtbl for SSA vars or from immediate literal tags. */
export function xaAirVOpType(op: unknown, valtbl: unknown): unknown {
  const tag = xaAirVOpTag(op);
  if (al_eq(tag, sym("var"))) {
    return xaAirVValType(xaAirVOpArg1(op), valtbl);
  } else if (al_eq(tag, sym("imm-i"))) {
    return "i64";
  } else if (al_eq(tag, sym("imm-f"))) {
    return "f64";
  } else if (al_eq(tag, sym("imm-nil"))) {
    return "val";
  } else if (al_eq(tag, sym("imm-t"))) {
    return "val";
  } else if (al_eq(tag, sym("imm-sym"))) {
    return "val";
  } else if (al_eq(tag, sym("imm-str"))) {
    return "val";
  } else if (al_eq(tag, sym("imm-data"))) {
    return "val";
  } else {
    return null;
  }
}

/** Tests whether a non-nil AIR type equals a given scalar type name. */
export function xaAirVTypeIsP(ty: unknown, name: unknown): unknown {
  return (al_bool((!(ty === null))) && al_equal(al_str(ty), name));
}

/** Checks whether a static data kind represents a tagged heap `val` constant. */
export function xaAirVDataKindValP(kind: unknown): unknown {
  return (
    al_equal(kind, "string") ||
    (
      al_equal(kind, "bytes") ||
      (
        al_equal(kind, "symbol") ||
        (
          al_equal(kind, "bigint") ||
          (
            al_equal(kind, "u8-vec") ||
            (
              al_equal(kind, "i32-vec") ||
              (
                al_equal(kind, "i64-vec") ||
                (al_equal(kind, "pair") || (al_equal(kind, "vec") || al_equal(kind, "map")))
              )
            )
          )
        )
      )
    )
  );
}

/** Checks whether an operand evaluates to a tagged `val`, resolving `imm-data` via the module data-kind map. */
export function xaAirVOpIsValP(op: unknown, valtbl: unknown, dataMap: unknown): unknown {
  if (al_eq(xaAirVOpTag(op), sym("imm-data"))) {
    const kind = xaSbGetVal(xaAirVOpArg1(op), dataMap);
    return xaAirVDataKindValP(kind);
  } else {
    return xaAirVTypeIsP(xaAirVOpType(op, valtbl), "val");
  }
}

/** Tests whether a type is one of the unboxed raw integer types (i8, i16, i32, i64). */
export function xaAirVRawIntTypeP(ty: unknown): unknown {
  const s = (stringp(ty) ? ty : (symbolp(ty) ? al_str(ty) : ""));
  return (al_equal(s, "i64") || (al_equal(s, "i32") || (al_equal(s, "i16") || al_equal(s, "i8"))));
}

/** Tests whether a type is an unboxed scalar float type (f32 or f64). */
export function xaAirVFloatTypeP(ty: unknown): unknown {
  const s = (stringp(ty) ? ty : (symbolp(ty) ? al_str(ty) : ""));
  return (al_equal(s, "f64") || al_equal(s, "f32"));
}

/** Tests whether a type is a structured (vec elem lanes) SIMD vector type. */
export function xaAirVVecTypeP(ty: unknown): unknown {
  return (pairp(ty) && (al_equal(head(ty), sym("vec")) && (pairp(tail(ty)) && pairp(tail(tail(ty))))));
}

/** Whether a `v.extract` sub-vector result is 4, 8 or 16 bytes (the part sizes both backends move as one unit). */
export function xaAirVExtractPartBytesOkP(vty: unknown): unknown {
  const ety = al_str(nth(1n, vty));
  const eb = ((al_equal(ety, "i8") || al_equal(ety, "u8")) ? 1n : (al_equal(ety, "i16") ? 2n : ((al_equal(ety, "i32") || al_equal(ety, "f32")) ? 4n : 8n)));
  const nb = (eb * nth(2n, vty));
  return (al_bool((nb === 4n)) || (al_bool((nb === 8n)) || al_bool((nb === 16n))));
}

/** Tests whether a type belongs to the FP/SIMD register class (scalar float or vector). */
export function xaAirVFpTypeP(ty: unknown): unknown {
  return al_or(xaAirVFloatTypeP(ty), () => xaAirVVecTypeP(ty));
}

/** Enforces the ABI limit of at most 8 GPR-class and 8 FP-class multi-value returns. */
export function xaAirVCheckMvCounts(gcnt: unknown, fcnt: unknown, ctx: unknown, fnName: unknown, blkName: unknown, src: unknown, errs: unknown): unknown {
  const e1 = (
    (gcnt > 8n)
      ? xaAirVPushErr(errs, fnName, blkName, src, xaCat4(ctx, " exceeds max 8 GPR-class return values (got ", al_str(gcnt), ")"))
      : errs
  );
  if ((fcnt > 8n)) {
    return xaAirVPushErr(e1, fnName, blkName, src, xaCat4(ctx, " exceeds max 8 FP-class return values (got ", al_str(fcnt), ")"));
  } else {
    return e1;
  }
}

/** Tallies GPR-class vs. FP-class return slots across a function's return type signature. */
export function xaAirVCountMvTypes(tys: unknown, gcnt: unknown, fcnt: unknown): unknown {
  if ((tys === null)) {
    return cons(gcnt, fcnt);
  } else if (al_truthy(xaAirVFpTypeP(head(tys)))) {
    return xaAirVCountMvTypes(tail(tys), gcnt, al_wrap((fcnt + 1n)));
  } else {
    return xaAirVCountMvTypes(tail(tys), al_wrap((gcnt + 1n)), fcnt);
  }
}

/** Tallies GPR-class vs. FP-class return slots across the operands of a ret terminator. */
export function xaAirVCountMvOps(ops: unknown, valtbl: unknown, gcnt: unknown, fcnt: unknown): unknown {
  if ((ops === null)) {
    return cons(gcnt, fcnt);
  } else {
    const ty = xaAirVOpType(head(ops), valtbl);
    if (al_truthy(xaAirVFpTypeP(ty))) {
      return xaAirVCountMvOps(tail(ops), valtbl, gcnt, al_wrap((fcnt + 1n)));
    } else {
      return xaAirVCountMvOps(tail(ops), valtbl, al_wrap((gcnt + 1n)), fcnt);
    }
  }
}

/** Tallies GPR-class vs. FP-class return slots across the destinations of a multi-value call. */
export function xaAirVCountMvDsts(dsts: unknown, gcnt: unknown, fcnt: unknown): unknown {
  if ((dsts === null)) {
    return cons(gcnt, fcnt);
  } else {
    const ty = xaAirVDstType(head(dsts));
    if (al_truthy(xaAirVFpTypeP(ty))) {
      return xaAirVCountMvDsts(tail(dsts), gcnt, al_wrap((fcnt + 1n)));
    } else {
      return xaAirVCountMvDsts(tail(dsts), al_wrap((gcnt + 1n)), fcnt);
    }
  }
}

/** Counts overflow qwords spilled into TC extra-args beyond 6 GPR and 8 XMM parameter registers. */
export function xaAirVExtraQwordsParams(params: unknown, gidx: unknown, fidx: unknown, eidx: unknown): unknown {
  if ((params === null)) {
    return eidx;
  } else {
    const ty = xaAirVParamType(head(params));
    if (al_truthy(xaAirVVecTypeP(ty))) {
      if ((fidx < 8n)) {
        return xaAirVExtraQwordsParams(tail(params), gidx, al_wrap((fidx + 1n)), eidx);
      } else {
        return xaAirVExtraQwordsParams(tail(params), gidx, al_wrap((fidx + 1n)), al_wrap((eidx + 2n)));
      }
    } else if (al_truthy(xaAirVFloatTypeP(ty))) {
      if ((fidx < 8n)) {
        return xaAirVExtraQwordsParams(tail(params), gidx, al_wrap((fidx + 1n)), eidx);
      } else {
        return xaAirVExtraQwordsParams(tail(params), gidx, al_wrap((fidx + 1n)), al_wrap((eidx + 1n)));
      }
    } else if ((gidx < 6n)) {
      return xaAirVExtraQwordsParams(tail(params), al_wrap((gidx + 1n)), fidx, eidx);
    } else {
      return xaAirVExtraQwordsParams(tail(params), al_wrap((gidx + 1n)), fidx, al_wrap((eidx + 1n)));
    }
  }
}

/** Counts overflow qwords needed in TC extra-args for a call site's argument operands. */
export function xaAirVExtraQwordsOps(ops: unknown, valtbl: unknown, gidx: unknown, fidx: unknown, eidx: unknown): unknown {
  if ((ops === null)) {
    return eidx;
  } else {
    const ty = xaAirVOpType(head(ops), valtbl);
    if (al_truthy(xaAirVVecTypeP(ty))) {
      if ((fidx < 8n)) {
        return xaAirVExtraQwordsOps(tail(ops), valtbl, gidx, al_wrap((fidx + 1n)), eidx);
      } else {
        return xaAirVExtraQwordsOps(tail(ops), valtbl, gidx, al_wrap((fidx + 1n)), al_wrap((eidx + 2n)));
      }
    } else if (al_truthy(xaAirVFloatTypeP(ty))) {
      if ((fidx < 8n)) {
        return xaAirVExtraQwordsOps(tail(ops), valtbl, gidx, al_wrap((fidx + 1n)), eidx);
      } else {
        return xaAirVExtraQwordsOps(tail(ops), valtbl, gidx, al_wrap((fidx + 1n)), al_wrap((eidx + 1n)));
      }
    } else if ((gidx < 6n)) {
      return xaAirVExtraQwordsOps(tail(ops), valtbl, al_wrap((gidx + 1n)), fidx, eidx);
    } else {
      return xaAirVExtraQwordsOps(tail(ops), valtbl, al_wrap((gidx + 1n)), fidx, al_wrap((eidx + 1n)));
    }
  }
}

/** Verifies that overflow call arguments fit within the 1024-qword TC extra-args buffer. */
export function xaAirVCheckExtraArgs(eidx: unknown, ctx: unknown, fnName: unknown, blkName: unknown, src: unknown, errs: unknown): unknown {
  if ((eidx > 1024n)) {
    return xaAirVPushErr(errs, fnName, blkName, src, (ctx + ": Too many call arguments (max 1030; extra-args exceeds 1024 qwords)"));
  } else {
    return errs;
  }
}

/** Extracts all referenced SSA variable names from operands, descending into blk-ref and sw-arm args. */
export function xaAirVCollectVarsWl(wl: unknown, acc: unknown): unknown {
  if ((wl === null)) {
    return reverse(acc);
  } else {
    const op = head(wl);
    const rem = tail(wl);
    const tag = xaAirVOpTag(op);
    if (al_eq(tag, sym("var"))) {
      return xaAirVCollectVarsWl(rem, cons(xaAirVOpArg1(op), acc));
    } else if (al_eq(tag, sym("blk-ref"))) {
      return xaAirVCollectVarsWl(xaAppendFast(xaAirVOpArg2(op), rem), acc);
    } else if (al_eq(tag, sym("sw-arm"))) {
      const bref = xaAirVOpArg2(op);
      if (al_eq(xaAirVOpTag(bref), sym("blk-ref"))) {
        return xaAirVCollectVarsWl(xaAppendFast(xaAirVOpArg2(bref), rem), acc);
      } else {
        return xaAirVCollectVarsWl(rem, acc);
      }
    } else {
      return xaAirVCollectVarsWl(rem, acc);
    }
  }
}

/** Returns all SSA variable names read by an instruction's operands. */
export function xaAirVInstVars(inst: unknown): unknown {
  return xaAirVCollectVarsWl(xaAirInstArgs(inst), null);
}

/** Returns all SSA variable names read by a block terminator's operands and branch arguments. */
export function xaAirVTermVars(term: unknown): unknown {
  return xaAirVCollectVarsWl(xaAirTermArgs(term), null);
}

/** Extracts the flags bitmask (field 5) from an xa-air-op-info descriptor. */
export function xaAirVOpFlags(info: unknown): unknown {
  if (pairp(info)) {
    const t5 = tail(tail(tail(tail(tail(info)))));
    if (pairp(t5)) {
      return head(t5);
    } else {
      return 0n;
    }
  } else {
    return 0n;
  }
}

/** Extracts the default effect bitmask (field 4) from an xa-air-op-info descriptor. */
export function xaAirVOpEff(info: unknown): unknown {
  if (pairp(info)) {
    const t4 = tail(tail(tail(tail(info))));
    if (pairp(t4)) {
      return head(t4);
    } else {
      return 0n;
    }
  } else {
    return 0n;
  }
}

/** Extracts an optional extra capability tag (field 6) from an op descriptor if present. */
export function xaAirVOpExtraCap(info: unknown): unknown {
  if (pairp(info)) {
    const t5 = tail(tail(tail(tail(tail(info)))));
    if ((pairp(t5) && pairp(tail(t5)))) {
      return head(tail(t5));
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/** Extracts the target function or runtime symbol name from the leading argument of a call op. */
export function xaAirVCalleeName(args: unknown): unknown {
  if ((args === null)) {
    return null;
  } else {
    const a0 = head(args);
    const tag = xaAirVOpTag(a0);
    if ((al_eq(tag, sym("imm-sym")) || al_eq(tag, sym("imm-str")))) {
      return al_str(xaAirVOpArg1(a0));
    } else if (stringp(a0)) {
      return a0;
    } else if (symbolp(a0)) {
      return al_str(a0);
    } else {
      return null;
    }
  }
}

/** Tests whether an opcode is a direct function call or tailcall (call, call.u, tailcall, tailcall.u). */
export function xaAirVCallOpP(opstr: unknown): unknown {
  return (
    al_equal(opstr, "call") ||
    (al_equal(opstr, "call.u") || (al_equal(opstr, "tailcall") || al_equal(opstr, "tailcall.u")))
  );
}

/** Tests whether an instruction opcode is any non-tail call (call, call.u, call.clo, call.rt, call.ext, call.ext.raw, h.mv.call). */
export function xaAirVAnyCallOpP(opstr: unknown): unknown {
  return (
    al_equal(opstr, "call") ||
    (
      al_equal(opstr, "call.u") ||
      (
        al_equal(opstr, "call.clo") ||
        (
          al_equal(opstr, "call.rt") ||
          (
            al_equal(opstr, "call.ext") ||
            (al_equal(opstr, "call.ext.raw") || al_equal(opstr, "h.mv.call"))
          )
        )
      )
    )
  );
}

/** Tests whether a terminator opcode is any tailcall variant. */
export function xaAirVTailcallOpP(opstr: unknown): unknown {
  return (
    al_equal(opstr, "tailcall") ||
    (
      al_equal(opstr, "tailcall.u") ||
      (al_equal(opstr, "tailcall.clo") || al_equal(opstr, "tailcall.rt"))
    )
  );
}

/** Extracts and ORs numeric (eff ...)/(effects ...) override masks from an instruction's attributes. */
export function xaAirVAttrEffMask(attrs: unknown, acc: unknown, foundP: unknown): unknown {
  if ((attrs === null)) {
    return cons(foundP, acc);
  } else {
    const a = head(attrs);
    if ((pairp(a) &&
      (al_equal(al_str(head(a)), "eff") || al_equal(al_str(head(a)), "effects")) &&
      pairp(tail(a)))) {
      const v = nth(1n, a);
      if (numberp(v)) {
        return xaAirVAttrEffMask(tail(attrs), (acc | v), true);
      } else {
        return xaAirVAttrEffMask(tail(attrs), acc, foundP);
      }
    } else {
      return xaAirVAttrEffMask(tail(attrs), acc, foundP);
    }
  }
}

/** Shares the safepoint rules with callers that have already decoded the opcode flags. */
export function xaAirVSafepointOpP(inst: unknown, opstr: unknown, flags: unknown, fnMap: unknown, privP: unknown): unknown {
  if ((al_equal(opstr, "call") || al_equal(opstr, "call.u"))) {
    const cname = xaAirVCalleeName(xaAirInstArgs(inst));
    const callee = ((cname === null) ? null : xaSbGetVal(cname, fnMap));
    if ((callee === null)) {
      return true;
    } else {
      const ceff = xaAirFnEffects(callee);
      return (
        (!(ceff === null))
          ? ((!((ceff & 28n) === 0n)) ? true : xaAirVHasAttrP(xaAirInstAttrs(inst), "safepoint"))
          : null
      );
    }
  } else if ((al_equal(opstr, "call.clo") || al_equal(opstr, "h.mv.call"))) {
    return true;
  } else if (al_equal(opstr, "call.ext")) {
    return true;
  } else if (al_equal(opstr, "call.ext.raw")) {
    return null;
  } else if (al_equal(opstr, "call.rt")) {
    if ((privP === null)) {
      return true;
    } else {
      const attrs = xaAirInstAttrs(inst);
      const ng = xaAirVGetAttr(attrs, "nogc");
      return al_bool((!((!(ng === null)) &&
        (!(tail(ng) === null)) &&
        ((tail(xaAirVAttrEffMask(attrs, 0n, null)) & 28n) === 0n) &&
        (xaAirVHasAttrP(attrs, "safepoint") === null))));
    }
  } else if ((al_equal(opstr, "l.alloc") || al_equal(opstr, "l.alloc.fill"))) {
    return true;
  } else {
    return (al_bool((!((flags & 65n) === 0n))) || al_equal(opstr, "h.arena.exit"));
  }
}

/** Determines whether an instruction can trigger GC, honoring callee effects and privileged nogc attrs. */
export function xaAirVIsSafepointP(inst: unknown, fnMap: unknown, privP: unknown): unknown {
  const op = xaAirInstOp(inst);
  return xaAirVSafepointOpP(inst, al_str(op), xaAirVOpFlags(xaAirOpInfo(op)), fnMap, privP);
}

/** Determines whether the opcode or its attributes consume a unique operand in place. */
export function xaAirVConsumingOpP(opstr: unknown, flags: unknown, attrs: unknown): unknown {
  return (
    (!((flags & 2n) === 0n))
      ? true
      : (
        al_equal(opstr, "h.vec.set.reuse")
          ? true
          : (
            al_equal(opstr, "h.map.put.reuse")
              ? true
              : (
                al_equal(opstr, "h.rev.reuse")
                  ? true
                  : (
                    (!(attrs === null))
                      ? (() => {
                        const rattr = xaAirVGetAttr(attrs, "reuse");
                        return (
                          ((!(rattr === null)) && (!(tail(rattr) === null)))
                            ? true
                            : al_or(xaAirVInListP("reuse", attrs), () => xaAirVInListP(sym("reuse"), attrs))
                        );
                      })()
                      : null
                  )
              )
          )
      )
  );
}

/** Determines whether an instruction consumes a unique operand in place (reuse flag, op, or attr). */
export function xaAirVIsConsumingP(inst: unknown): unknown {
  const op = xaAirInstOp(inst);
  return xaAirVConsumingOpP(al_str(op), xaAirVOpFlags(xaAirOpInfo(op)), xaAirInstAttrs(inst));
}

/** For an SSA value defined by h.refine, returns (parent-var . refined-fact) for refinement-chain walks. */
export function xaAirVRefineInfo(vname: unknown, valtbl: unknown, blocks: unknown): unknown {
  const ve = xaAirVValEntry(vname, valtbl);
  if ((ve === null)) {
    return null;
  } else {
    const defOp = al_str(nth(5n, ve));
    const defBlk = nth(3n, ve);
    const defIdx = nth(4n, ve);
    if ((al_equal(defOp, "h.refine") && (defBlk >= 0n) && (defIdx >= 0n))) {
      const blk = xaAirVBlkAt(blocks, defBlk);
      const inst = xaAirVInstAt(xaAirBlkInsts(blk), defIdx);
      const args = xaAirInstArgs(inst);
      const pOp = (pairp(args) ? head(args) : null);
      const fOp = ((pairp(args) && pairp(tail(args))) ? nth(1n, args) : null);
      const pname = (al_eq(xaAirVOpTag(pOp), sym("var")) ? xaAirVOpArg1(pOp) : null);
      const rfact = (al_eq(xaAirVOpTag(fOp), sym("imm-fact")) ? xaAirVOpArg1(fOp) : null);
      return cons(pname, rfact);
    } else {
      return null;
    }
  }
}

/** Walks an SSA value's h.refine chain (up to 64 steps, cycle-guarded) to fetch a structured fact by key. */
export function xaAirVChainGetFactLoop(vname: unknown, key: unknown, valtbl: unknown, blocks: unknown, visited: unknown, steps: unknown): unknown {
  if (((vname === null) || (steps >= 64n) || al_truthy(xaSbHasP(vname, visited)))) {
    return null;
  } else {
    const vf = xaAirVValFacts(vname, valtbl);
    const h0 = xaAirVGetFact(vf, key);
    if ((!(h0 === null))) {
      return h0;
    } else {
      const ri = xaAirVRefineInfo(vname, valtbl, blocks);
      if ((ri === null)) {
        return null;
      } else {
        const rf = tail(ri);
        const h1 = ((rf === null) ? null : xaAirVGetFact([rf], key));
        if ((!(h1 === null))) {
          return h1;
        } else {
          return xaAirVChainGetFactLoop(head(ri), key, valtbl, blocks, xaSbPut(vname, true, visited), al_wrap((steps + 1n)));
        }
      }
    }
  }
}

/** Walks an SSA value's h.refine chain to test whether a named refinement fact holds on it or an ancestor. */
export function xaAirVChainHasFactLoop(vname: unknown, key: unknown, valtbl: unknown, blocks: unknown, visited: unknown, steps: unknown): unknown {
  if (((vname === null) || (steps >= 64n) || al_truthy(xaSbHasP(vname, visited)))) {
    return null;
  } else {
    const vf = xaAirVValFacts(vname, valtbl);
    if (al_truthy(xaAirVHasFactP(vf, key))) {
      return true;
    } else {
      const ri = xaAirVRefineInfo(vname, valtbl, blocks);
      if ((ri === null)) {
        return null;
      } else {
        const rf = tail(ri);
        if (((!(rf === null)) && al_truthy(xaAirVHasFactP([rf], key)))) {
          return true;
        } else {
          return xaAirVChainHasFactLoop(head(ri), key, valtbl, blocks, xaSbPut(vname, true, visited), al_wrap((steps + 1n)));
        }
      }
    }
  }
}

/** Follows h.refine parents to test whether an SSA value originates from h.const or static imm-data. */
export function xaAirVValConstOriginLoop(vname: unknown, valtbl: unknown, blocks: unknown, visited: unknown, steps: unknown): unknown {
  if (((vname === null) || (steps >= 64n) || al_truthy(xaSbHasP(vname, visited)))) {
    return null;
  } else {
    const ve = xaAirVValEntry(vname, valtbl);
    if ((ve === null)) {
      return null;
    } else {
      const defOp = al_str(nth(5n, ve));
      if ((al_equal(defOp, "h.const") || al_equal(defOp, "imm-data"))) {
        return true;
      } else if (al_equal(defOp, "h.refine")) {
        const ri = xaAirVRefineInfo(vname, valtbl, blocks);
        if ((ri === null)) {
          return null;
        } else {
          return xaAirVValConstOriginLoop(head(ri), valtbl, blocks, xaSbPut(vname, true, visited), al_wrap((steps + 1n)));
        }
      } else {
        return null;
      }
    }
  }
}

/** Checks whether an SSA value is guaranteed immutable via an immutable fact or constant/static-data origin. */
export function xaAirVValImmutableP(vname: unknown, valtbl: unknown, blocks: unknown): unknown {
  return al_or(
    xaAirVChainHasFactLoop(vname, "immutable", valtbl, blocks, new Map(), 0n),
    () => xaAirVValConstOriginLoop(vname, valtbl, blocks, new Map(), 0n)
  );
}

/** Walks h.refine links back to the underlying root SSA value for aliasing and ownership tracking. */
export function xaAirVRefineRoot(vname: unknown, valtbl: unknown, blocks: unknown, visited: unknown, steps: unknown): unknown {
  if (((vname === null) || (steps >= 64n) || al_truthy(xaSbHasP(vname, visited)))) {
    return vname;
  } else {
    const ri = xaAirVRefineInfo(vname, valtbl, blocks);
    if (((ri === null) || (head(ri) === null))) {
      return vname;
    } else {
      return xaAirVRefineRoot(head(ri), valtbl, blocks, xaSbPut(vname, true, visited), al_wrap((steps + 1n)));
    }
  }
}

/** Tests whether an instruction's operand list contains any static imm-data reference. */
export function xaAirVHasImmDataArgP(args: unknown): unknown {
  if ((args === null)) {
    return null;
  } else if (al_eq(xaAirVOpTag(head(args)), sym("imm-data"))) {
    return true;
  } else {
    return xaAirVHasImmDataArgP(tail(args));
  }
}

/** Validates every refinement fact in a list against xa-air-fact-valid-p, recording verifier errors. */
export function xaAirVCheckFactsList(facts: unknown, fnName: unknown, blkName: unknown, src: unknown, ctx: unknown, errs: unknown): unknown {
  if ((facts === null)) {
    return errs;
  } else {
    const f = head(facts);
    if (al_truthy(xaAirFactValidP(f))) {
      return xaAirVCheckFactsList(tail(facts), fnName, blkName, src, ctx, errs);
    } else {
      return xaAirVCheckFactsList(tail(facts), fnName, blkName, src, ctx, xaAirVPushErr(errs, fnName, blkName, src, xaCat4("Invalid fact ", formatSexp(f), " on ", ctx)));
    }
  }
}

/** Validates function parameter uniqueness, types, and facts, rejecting imported young or unique facts. */
export function xaAirVCheckFnParams(params: unknown, seen: unknown, fnName: unknown, errs: unknown): unknown {
  if ((params === null)) {
    return errs;
  } else {
    const p = head(params);
    const nm = xaAirVParamName(p);
    const ty = xaAirVParamType(p);
    const facts = xaAirVParamFacts(p);
    const e0 = (
      (!(al_truthy(xaSbHasP(nm, seen))))
        ? errs
        : xaAirVPushErr(errs, fnName, null, null, ("Duplicate function param " + al_str(nm)))
    );
    const e1 = (
      al_truthy(xaAirTypeValidP(ty))
        ? e0
        : xaAirVPushErr(e0, fnName, null, null, xaCat4("Invalid type on function param ", al_str(nm), ": ", formatSexp(ty)))
    );
    const e2 = xaAirVCheckFactsList(facts, fnName, null, null, ("function param " + al_str(nm)), e1);
    const e3 = (
      al_truthy(xaAirVHasFactP(facts, "young"))
        ? xaAirVPushErr(e2, fnName, null, null, ("Function param " + (al_str(nm) + " cannot carry imported young fact")))
        : e2
    );
    const e4 = (
      al_truthy(xaAirVHasFactP(facts, "unique"))
        ? xaAirVPushErr(e3, fnName, null, null, ("Function param " + (al_str(nm) + " cannot carry imported unique fact")))
        : e3
    );
    return xaAirVCheckFnParams(tail(params), xaSbPut(nm, true, seen), fnName, e4);
  }
}

/** Validates that every declared return type in a function signature is a well-formed AIR type. */
export function xaAirVCheckFnRets(rets: unknown, idx: unknown, fnName: unknown, errs: unknown): unknown {
  if ((rets === null)) {
    return errs;
  } else {
    const ty = head(rets);
    const e1 = (
      al_truthy(xaAirTypeValidP(ty))
        ? errs
        : xaAirVPushErr(errs, fnName, null, null, xaCat4("Invalid return type #", al_str(idx), ": ", formatSexp(ty)))
    );
    return xaAirVCheckFnRets(tail(rets), al_wrap((idx + 1n)), fnName, e1);
  }
}

/** Checks whether every refinement fact in the first list is structurally present in the second. */
export function xaAirVFactSetEqLoop(fs: unknown, other: unknown): unknown {
  if ((fs === null)) {
    return true;
  } else if (al_truthy(xaAirVInListP(head(fs), other))) {
    return xaAirVFactSetEqLoop(tail(fs), other);
  } else {
    return null;
  }
}

/** Tests order-independent set equality between two refinement fact lists. */
export function xaAirVFactsEqP(f1: unknown, f2: unknown): unknown {
  return (al_truthy(xaAirVFactSetEqLoop(f1, f2)) ? xaAirVFactSetEqLoop(f2, f1) : null);
}

/** Verifies that the entry block's parameters match the function signature in count, names, types, and facts. */
export function xaAirVCheckEntryParamsLoop(fparams: unknown, eparams: unknown, idx: unknown, fnName: unknown, blkName: unknown, errs: unknown): unknown {
  if (((fparams === null) && (eparams === null))) {
    return errs;
  } else if (((fparams === null) || (eparams === null))) {
    return xaAirVPushErr(errs, fnName, blkName, null, "Entry block parameter count does not match function parameter count");
  } else {
    const fp = head(fparams);
    const ep = head(eparams);
    const fnm = xaAirVParamName(fp);
    const fty = xaAirVParamType(fp);
    const ffacts = xaAirVParamFacts(fp);
    const enm = xaAirVParamName(ep);
    const ety = xaAirVParamType(ep);
    const efacts = xaAirVParamFacts(ep);
    const e1 = (
      al_equal(fnm, enm)
        ? errs
        : xaAirVPushErr(errs, fnName, blkName, null, xaCat4(
          "Entry block param #",
          al_str(idx),
          " name ",
          xaCat3(al_str(enm), " does not match function param ", al_str(fnm))
        ))
    );
    const e2 = (
      (al_truthy(xaAirTypeValidP(fty)) &&
        al_truthy(xaAirTypeValidP(ety)) &&
        al_truthy(xaAirTypeEqP(fty, ety)))
        ? e1
        : xaAirVPushErr(e1, fnName, blkName, null, xaCat4(
          "Entry block param ",
          al_str(enm),
          " type ",
          xaCat3(formatSexp(ety), " does not match function param type ", formatSexp(fty))
        ))
    );
    const e3 = (
      al_truthy(xaAirVFactsEqP(ffacts, efacts))
        ? e2
        : xaAirVPushErr(e2, fnName, blkName, null, ("Entry block param " + (al_str(enm) + " facts do not match function param facts")))
    );
    return xaAirVCheckEntryParamsLoop(tail(fparams), tail(eparams), al_wrap((idx + 1n)), fnName, blkName, e3);
  }
}

/** Verifies that every valtbl entry has a valid type, valid facts, and a live defining site in the CFG. */
export function xaAirVCheckValtblEntries(vnames: unknown, valtbl: unknown, seenDefs: unknown, fnName: unknown, errs: unknown): unknown {
  if ((vnames === null)) {
    return errs;
  } else {
    const vn = head(vnames);
    const e = xaAirVValEntry(vn, valtbl);
    if ((e === null)) {
      return xaAirVCheckValtblEntries(tail(vnames), valtbl, seenDefs, fnName, xaAirVPushErr(errs, fnName, null, null, ("Missing valtbl entry for " + al_str(vn))));
    } else {
      const ty = nth(1n, e);
      const facts = nth(2n, e);
      const e1 = (
        al_truthy(xaAirTypeValidP(ty))
          ? errs
          : xaAirVPushErr(errs, fnName, null, null, xaCat4("Invalid valtbl type for ", al_str(vn), ": ", formatSexp(ty)))
      );
      const e2 = xaAirVCheckFactsList(facts, fnName, null, null, ("value " + al_str(vn)), e1);
      const e3 = (
        (!(al_truthy(xaSbHasP(vn, seenDefs))))
          ? xaAirVPushErr(e2, fnName, null, null, ("Orphan valtbl entry without defining site: " + al_str(vn)))
          : e2
      );
      return xaAirVCheckValtblEntries(tail(vnames), valtbl, seenDefs, fnName, e3);
    }
  }
}

/** Checks block-argument arity and type compatibility along a CFG edge into a target block. */
export function xaAirVCheckEdgeArgs(argOps: unknown, bparams: unknown, idx: unknown, bname: unknown, blocks: unknown, blkidx: unknown, valtbl: unknown, fnName: unknown, blkName: unknown, src: unknown, errs: unknown): unknown {
  if (((argOps === null) && (bparams === null))) {
    return errs;
  } else if (((argOps === null) || (bparams === null))) {
    return xaAirVPushErr(errs, fnName, blkName, src, xaCat4(
      "Block-param arity mismatch on edge to block ",
      al_str(bname),
      xaCat3(" (got ", al_str(al_wrap((idx + xaListLen(argOps)))), ", expected "),
      (al_str(al_wrap((idx + xaListLen(bparams)))) + ")")
    ));
  } else {
    const aop = head(argOps);
    const bp = head(bparams);
    const pty = xaAirVParamType(bp);
    const aty = xaAirVOpType(aop, valtbl);
    const e1 = (
      ((aty === null) ||
        (pty === null) ||
        (!al_truthy(xaAirTypeValidP(pty))) ||
        al_truthy(xaAirTypeEqP(aty, pty)))
        ? (
          ((aty === null) && (!(al_eq(xaAirVOpTag(aop), sym("var")))))
            ? xaAirVPushErr(errs, fnName, blkName, src, xaCat4(
              "Invalid operand on edge to ",
              al_str(bname),
              (" param " + al_str(xaAirVParamName(bp))),
              (" for expected type " + formatSexp(pty))
            ))
            : errs
        )
        : xaAirVPushErr(errs, fnName, blkName, src, xaCat4(
          "Block-param type mismatch on edge to ",
          al_str(bname),
          xaCat3(" param ", al_str(xaAirVParamName(bp)), ": expected "),
          xaCat3(formatSexp(pty), ", got ", formatSexp(aty))
        ))
    );
    return xaAirVCheckEdgeArgs(tail(argOps), tail(bparams), al_wrap((idx + 1n)), bname, blocks, blkidx, valtbl, fnName, blkName, src, e1);
  }
}

/** Tests whether every parameter of a block has type val (required for omitted-arg catch handlers). */
export function xaAirVAllValParamsP(bparams: unknown): unknown {
  if ((bparams === null)) {
    return true;
  } else if (al_equal(xaAirVParamType(head(bparams)), "val")) {
    return xaAirVAllValParamsP(tail(bparams));
  } else {
    return null;
  }
}

/** Verifies that a block reference names an existing block and satisfies handler or normal edge-arg rules. */
export function xaAirVCheckBlkref(bname: unknown, argOps: unknown, blocks: unknown, blkidx: unknown, valtbl: unknown, fnName: unknown, blkName: unknown, src: unknown, allowHandlerOmitP: unknown, errs: unknown): unknown {
  const tid = xaSbGetVal(bname, blkidx);
  if ((tid === null)) {
    return xaAirVPushErr(errs, fnName, blkName, src, ("Unknown target block " + al_str(bname)));
  } else {
    const tblk = xaAirVBlkAt(blocks, tid);
    const bparams = xaAirBlkParams(tblk);
    const isHnd = xaAirVHasAttrP(xaAirBlkAttrs(tblk), "handler");
    if (al_truthy(allowHandlerOmitP)) {
      if ((!al_truthy(isHnd))) {
        return xaAirVPushErr(errs, fnName, blkName, src, ("h.catch.enter target block must carry (attrs handler): " + al_str(bname)));
      } else if (((argOps === null) && al_truthy(xaAirVAllValParamsP(bparams)))) {
        return errs;
      } else {
        return xaAirVCheckEdgeArgs(argOps, bparams, 0n, bname, blocks, blkidx, valtbl, fnName, blkName, src, errs);
      }
    } else {
      return xaAirVCheckEdgeArgs(argOps, bparams, 0n, bname, blocks, blkidx, valtbl, fnName, blkName, src, errs);
    }
  }
}

/** Recursively validates all operands in an instruction or terminator (vars, types, facts, data, block refs). */
export function xaAirVCheckOpList(ops: unknown, blocks: unknown, blkidx: unknown, valtbl: unknown, dataMap: unknown, fnName: unknown, blkName: unknown, src: unknown, allowHandlerOmitP: unknown, errs: unknown): unknown {
  if ((ops === null)) {
    return errs;
  } else {
    const op = head(ops);
    const tag = xaAirVOpTag(op);
    if (al_eq(tag, sym("var"))) {
      const vn = xaAirVOpArg1(op);
      if ((!(al_truthy(xaSbHasP(vn, valtbl))))) {
        return xaAirVCheckOpList(tail(ops), blocks, blkidx, valtbl, dataMap, fnName, blkName, src, allowHandlerOmitP, xaAirVPushErr(errs, fnName, blkName, src, ("Undefined variable " + al_str(vn))));
      } else {
        return xaAirVCheckOpList(tail(ops), blocks, blkidx, valtbl, dataMap, fnName, blkName, src, allowHandlerOmitP, errs);
      }
    } else if (al_eq(tag, sym("imm-type"))) {
      const ty = xaAirVOpArg1(op);
      if ((xaAirTypeValidP(ty) === null)) {
        return xaAirVCheckOpList(tail(ops), blocks, blkidx, valtbl, dataMap, fnName, blkName, src, allowHandlerOmitP, xaAirVPushErr(errs, fnName, blkName, src, ("Invalid imm-type " + formatSexp(ty))));
      } else {
        return xaAirVCheckOpList(tail(ops), blocks, blkidx, valtbl, dataMap, fnName, blkName, src, allowHandlerOmitP, errs);
      }
    } else if (al_eq(tag, sym("imm-fact"))) {
      const f = xaAirVOpArg1(op);
      if ((xaAirFactValidP(f) === null)) {
        return xaAirVCheckOpList(tail(ops), blocks, blkidx, valtbl, dataMap, fnName, blkName, src, allowHandlerOmitP, xaAirVPushErr(errs, fnName, blkName, src, ("Invalid imm-fact " + formatSexp(f))));
      } else {
        return xaAirVCheckOpList(tail(ops), blocks, blkidx, valtbl, dataMap, fnName, blkName, src, allowHandlerOmitP, errs);
      }
    } else if (al_eq(tag, sym("imm-data"))) {
      const lbl = al_str(xaAirVOpArg1(op));
      if ((!(al_truthy(xaSbHasP(lbl, dataMap))))) {
        return xaAirVCheckOpList(tail(ops), blocks, blkidx, valtbl, dataMap, fnName, blkName, src, allowHandlerOmitP, xaAirVPushErr(errs, fnName, blkName, src, ("Unknown data label " + lbl)));
      } else {
        return xaAirVCheckOpList(tail(ops), blocks, blkidx, valtbl, dataMap, fnName, blkName, src, allowHandlerOmitP, errs);
      }
    } else if (al_eq(tag, sym("blk-ref"))) {
      const bname = xaAirVOpArg1(op);
      const argOps = xaAirVOpArg2(op);
      const e1 = xaAirVCheckBlkref(bname, argOps, blocks, blkidx, valtbl, fnName, blkName, src, allowHandlerOmitP, errs);
      return xaAirVCheckOpList(xaAppendFast(argOps, tail(ops)), blocks, blkidx, valtbl, dataMap, fnName, blkName, src, null, e1);
    } else if (al_eq(tag, sym("sw-arm"))) {
      const bref = xaAirVOpArg2(op);
      if (al_eq(xaAirVOpTag(bref), sym("blk-ref"))) {
        const bname = xaAirVOpArg1(bref);
        const argOps = xaAirVOpArg2(bref);
        const e1 = xaAirVCheckBlkref(bname, argOps, blocks, blkidx, valtbl, fnName, blkName, src, null, errs);
        return xaAirVCheckOpList(xaAppendFast(argOps, tail(ops)), blocks, blkidx, valtbl, dataMap, fnName, blkName, src, null, e1);
      } else {
        return xaAirVCheckOpList(tail(ops), blocks, blkidx, valtbl, dataMap, fnName, blkName, src, null, xaAirVPushErr(errs, fnName, blkName, src, "Invalid sw-arm target (expected blk-ref)"));
      }
    } else {
      return xaAirVCheckOpList(tail(ops), blocks, blkidx, valtbl, dataMap, fnName, blkName, src, allowHandlerOmitP, errs);
    }
  }
}

/** Lists AIR opcodes that allocate or tag fresh storage eligible to introduce a unique fact. */
export function xaAirVUniqueAllocOpP(opstr: unknown): unknown {
  return (
    al_equal(opstr, "h.cons") ||
    (
      al_equal(opstr, "h.vec.new") ||
      (
        al_equal(opstr, "h.vec.set") ||
        (
          al_equal(opstr, "h.vec.set.reuse") ||
          (
            al_equal(opstr, "h.map.put") ||
            (
              al_equal(opstr, "h.map.put.reuse") ||
              (
                al_equal(opstr, "h.rev.reuse") ||
                (
                  al_equal(opstr, "h.str.cat") ||
                  (
                    al_equal(opstr, "h.struct.new") ||
                    (
                      al_equal(opstr, "h.clo.new") ||
                      (
                        al_equal(opstr, "h.f64.box") ||
                        (al_equal(opstr, "l.alloc") || (al_equal(opstr, "l.alloc.fill") || al_equal(opstr, "l.tag")))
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

/** Fresh-allocating runtime calls (results never alias an input) */
export function xaAirVUniqueAllocRtP(cname: unknown): unknown {
  return (
    al_equal(cname, "rt_b_map_put") ||
    (
      al_equal(cname, "rt_b_vec_set") ||
      (
        al_equal(cname, "rt_b_vec") ||
        (
          al_equal(cname, "rt_str_append2") ||
          (al_equal(cname, "rt_b_string_append") || al_equal(cname, "rt_f64_box"))
        )
      )
    )
  );
}

/** In-place FBIP runtime calls: may only produce unique when marked consuming (reuse) */
export function xaAirVFbipRtP(cname: unknown): unknown {
  return (
    al_equal(cname, "rt_fbip_map_put") ||
    (al_equal(cname, "rt_fbip_vec_set") || al_equal(cname, "rt_fbip_reverse"))
  );
}

/** Tests whether an instruction's attributes mark it as in-place consuming via (reuse t) or reuse. */
export function xaAirVReuseAttrP(attrs: unknown): unknown {
  const rattr = xaAirVGetAttr(attrs, "reuse");
  return (
    ((!(rattr === null)) && (!(tail(rattr) === null)))
      ? true
      : al_or(xaAirVInListP("reuse", attrs), () => xaAirVInListP(sym("reuse"), attrs))
  );
}

/** Checks whether an instruction (AIR op or fresh/FBIP call.rt) may legally produce a unique result. */
export function xaAirVUniqueAllocInstP(opstr: unknown, args: unknown, attrs: unknown): unknown {
  return al_or(
    xaAirVUniqueAllocOpP(opstr),
    () => (
      al_equal(opstr, "call.rt")
        ? (() => {
          const cn = xaAirVCalleeName(args);
          return (
            stringp(cn)
              ? al_or(
                xaAirVUniqueAllocRtP(cn),
                () => (al_truthy(xaAirVFbipRtP(cn)) ? xaAirVReuseAttrP(attrs) : null)
              )
              : null
          );
        })()
        : null
    )
  );
}

/** Verifies that the defining site of a unique-annotated SSA value is a legal fresh or consuming allocation. */
export function xaAirVUniqueDefOkP(e: unknown, blocks: unknown): unknown {
  const defOp = al_str(nth(5n, e));
  if (al_truthy(xaAirVUniqueAllocOpP(defOp))) {
    return true;
  } else if ((al_equal(defOp, "call.rt") && (!(blocks === null)))) {
    const b = nth(3n, e);
    const i = nth(4n, e);
    if (((b >= 0n) && (b < xaAirVNblks(blocks)))) {
      const insts = xaAirBlkInsts(xaAirVBlkAt(blocks, b));
      if (((i >= 0n) && (i < xaAirVNinsts(insts)))) {
        const ins = xaAirVInstAt(insts, i);
        return xaAirVUniqueAllocInstP(defOp, xaAirInstArgs(ins), xaAirInstAttrs(ins));
      } else {
        return null;
      }
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/** Audits valtbl entries to reject illegal unique facts on constants, entry params, h.refine, or non-alloc ops. */
export function xaAirVCheckUniqueConstValtblBlks(vnames: unknown, valtbl: unknown, blocks: unknown, fnName: unknown, errs: unknown): unknown {
  if ((vnames === null)) {
    return errs;
  } else {
    const vn = head(vnames);
    const e = xaAirVValEntry(vn, valtbl);
    if ((e === null)) {
      return xaAirVCheckUniqueConstValtblBlks(tail(vnames), valtbl, blocks, fnName, errs);
    } else {
      const facts = nth(2n, e);
      const defOp = al_str(nth(5n, e));
      if (al_truthy(xaAirVHasFactP(facts, "unique"))) {
        if ((al_equal(defOp, "h.const") || al_equal(defOp, "imm-data") || al_equal(defOp, "h.refine"))) {
          return xaAirVCheckUniqueConstValtblBlks(tail(vnames), valtbl, blocks, fnName, xaAirVPushErr(errs, fnName, null, null, xaCat3("Illegal unique fact on ", defOp, (" value " + al_str(vn)))));
        } else if (al_equal(defOp, "param")) {
          if ((nth(3n, e) <= 0n)) {
            return xaAirVCheckUniqueConstValtblBlks(tail(vnames), valtbl, blocks, fnName, xaAirVPushErr(errs, fnName, null, null, ("Illegal unique fact on param value " + al_str(vn))));
          } else {
            return xaAirVCheckUniqueConstValtblBlks(tail(vnames), valtbl, blocks, fnName, errs);
          }
        } else if ((!(al_truthy(xaAirVUniqueDefOkP(e, blocks))))) {
          return xaAirVCheckUniqueConstValtblBlks(tail(vnames), valtbl, blocks, fnName, xaAirVPushErr(errs, fnName, null, null, xaCat3("Illegal unique fact on non-allocating op ", defOp, (" value " + al_str(vn)))));
        } else {
          return xaAirVCheckUniqueConstValtblBlks(tail(vnames), valtbl, blocks, fnName, errs);
        }
      } else {
        return xaAirVCheckUniqueConstValtblBlks(tail(vnames), valtbl, blocks, fnName, errs);
      }
    }
  }
}

/** Convenience wrapper invoking xa-air-v-check-unique-const-valtbl-blks without block lookup. */
export function xaAirVCheckUniqueConstValtbl(vnames: unknown, valtbl: unknown, fnName: unknown, errs: unknown): unknown {
  return xaAirVCheckUniqueConstValtblBlks(vnames, valtbl, null, fnName, errs);
}

/** Identifies fixed-offset AIR-L memory and atomic instructions subject to constant-offset bounds checking. */
export function xaAirVMemOpP(opstr: unknown): unknown {
  return (
    al_equal(opstr, "l.load") ||
    (
      al_equal(opstr, "l.load.imm") ||
      (
        al_equal(opstr, "l.load.vol") ||
        (
          al_equal(opstr, "l.store") ||
          (
            al_equal(opstr, "l.store.wb") ||
            (
              al_equal(opstr, "v.load") ||
              (
                al_equal(opstr, "v.store") ||
                (
                  al_equal(opstr, "l.load.acq") ||
                  (
                    al_equal(opstr, "l.load.sc") ||
                    (
                      al_equal(opstr, "l.store.rel") ||
                      (
                        al_equal(opstr, "l.store.sc") ||
                        (al_equal(opstr, "l.cas") || (al_equal(opstr, "l.xchg") || al_equal(opstr, "l.xadd")))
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

/** Normalizes memory instruction operands into (imm-type base offset val) with or without a leading type. */
export function xaAirVMemOperands(args: unknown): unknown {
  if ((args === null)) {
    return [null, null, null, null];
  } else if (al_eq(xaAirVOpTag(head(args)), sym("imm-type"))) {
    return [
      xaAirVOpArg1(head(args)),
      (pairp(tail(args)) ? nth(1n, args) : null),
      (pairp(tail(tail(args))) ? nth(2n, args) : null),
      (pairp(tail(tail(tail(args)))) ? nth(3n, args) : null)
    ];
  } else {
    return [
      null,
      head(args),
      (pairp(tail(args)) ? nth(1n, args) : null),
      (pairp(tail(tail(args))) ? nth(2n, args) : null)
    ];
  }
}

/**
 * Resolves the heap-layout window governing a constant-offset access on a val base: the nearest `kind`
 * refinement, or only the header word of a tag-N object when a `tag` refinement contradicts that kind. Facts that
 * disagree describe a path no value takes, and the one access the compiler emits there is a union member guard
 * reading the header of a tag-5 object it statically knows as a string, so every other offset fails closed and a
 * contradicting non-pointer tag (0 or 7) admits none. Returns `(name tag min-off max-off var-size-p)`, or nil when
 * no layout is known.
 */
export function xaAirVOffsetWindow(bname: unknown, valtbl: unknown, blocks: unknown): unknown {
  const kf = xaAirVChainGetFactLoop(bname, "kind", valtbl, blocks, new Map(), 0n);
  if ((kf === null)) {
    return null;
  } else {
    const kname = tail(kf);
    const kinfo = xaAirKindInfo(kname);
    if ((kinfo === null)) {
      return null;
    } else {
      const tf = xaAirVChainGetFactLoop(bname, "tag", valtbl, blocks, new Map(), 0n);
      const tg = ((tf === null) ? null : tail(tf));
      if (((!numberp(tg)) || (tg === nth(1n, kinfo)))) {
        return [kname, nth(1n, kinfo), nth(2n, kinfo), nth(3n, kinfo), nth(4n, kinfo)];
      } else if (((tg >= 1n) && (tg <= 6n))) {
        return [(kname + (" refined to tag " + al_str(tg))), tg, (0n - tg), (0n - tg), null];
      } else {
        return [(kname + (" refined to non-pointer tag " + al_str(tg))), tg, 0n, -8n, null];
      }
    }
  }
}

/** Verifies constant byte offsets against known heap object kind bounds (min-off..max-off) and access width. */
export function xaAirVCheckConstOffset(opstr: unknown, args: unknown, valtbl: unknown, blocks: unknown, fnName: unknown, blkName: unknown, src: unknown, errs: unknown): unknown {
  if ((xaAirVMemOpP(opstr) === null)) {
    return errs;
  } else {
    const mops = xaAirVMemOperands(args);
    const mty = nth(0n, mops);
    const baseOp = nth(1n, mops);
    const offOp = nth(2n, mops);
    if ((al_eq(xaAirVOpTag(baseOp), sym("var")) && al_eq(xaAirVOpTag(offOp), sym("imm-i")))) {
      const bname = xaAirVOpArg1(baseOp);
      const bty = xaAirVValType(bname, valtbl);
      const off = xaAirVOpArg1(offOp);
      const win = xaAirVOffsetWindow(bname, valtbl, blocks);
      if ((win === null)) {
        return errs;
      } else {
        const kname = nth(0n, win);
        const tag = nth(1n, win);
        const minOff = nth(2n, win);
        const maxOff = nth(3n, win);
        const varP = nth(4n, win);
        const tb = ((mty === null) ? 8n : xaAirTypeBytes(mty));
        const w = ((tb > 0n) ? tb : 8n);
        const lo = (al_truthy(xaAirVTypeIsP(bty, "ptr")) ? (minOff + tag) : minOff);
        const hiEnd = (al_truthy(xaAirVTypeIsP(bty, "ptr")) ? ((maxOff + tag) + 8n) : (maxOff + 8n));
        if (((off < lo) || ((varP === null) && ((off + w) > hiEnd)))) {
          return xaAirVPushErr(errs, fnName, blkName, src, xaCat5(
            "Constant offset ",
            al_str(off),
            " (width ",
            al_str(w),
            xaCat5(
              ") out of bounds for kind ",
              al_str(kname),
              " [",
              al_str(lo),
              (".." + (al_str((hiEnd - w)) + "]"))
            )
          ));
        } else {
          return errs;
        }
      }
    } else {
      return errs;
    }
  }
}

/** Extracts the thread-context slot name string from a symbol, string, or kind immediate operand. */
export function xaAirVTcSlotName(slotOp: unknown): unknown {
  const stag = xaAirVOpTag(slotOp);
  if ((al_eq(stag, sym("imm-sym")) || al_eq(stag, sym("imm-str")) || al_eq(stag, sym("imm-kind")))) {
    return al_str(xaAirVOpArg1(slotOp));
  } else if ((stringp(slotOp) || symbolp(slotOp))) {
    return al_str(slotOp);
  } else {
    return null;
  }
}

/** Validates an indexed TC slot access (i64 index, array-sized slot, bounds check, privileged dynamic index). */
export function xaAirVCheckTcIdx(idxOp: unknown, opstr: unknown, sname: unknown, qwords: unknown, privP: unknown, valtbl: unknown, fnName: unknown, blkName: unknown, src: unknown, errs: unknown): unknown {
  const ity = xaAirVOpType(idxOp, valtbl);
  const e0 = (
    al_truthy(xaAirVTypeIsP(ity, "i64"))
      ? errs
      : xaAirVPushErr(errs, fnName, blkName, src, (opstr + " index must have type i64"))
  );
  if ((qwords === 1n)) {
    return xaAirVPushErr(e0, fnName, blkName, src, (opstr + (" indexed form not allowed on scalar slot " + sname)));
  } else if (al_eq(xaAirVOpTag(idxOp), sym("imm-i"))) {
    const k = xaAirVOpArg1(idxOp);
    if (((k < 0n) || (k >= qwords))) {
      return xaAirVPushErr(e0, fnName, blkName, src, xaCat4(opstr, " index out of bounds for TC slot ", sname, (": " + al_str(k))));
    } else {
      return e0;
    }
  } else if ((privP === null)) {
    return xaAirVPushErr(e0, fnName, blkName, src, (opstr + " dynamic TC index requires privileged module"));
  } else {
    return e0;
  }
}

/** Loads that copy a memory word into their destination (plain, indexed, ordered, TC, and atomic old-value reads). */
export function xaAirVPtrMemLoadOpP(opstr: unknown): unknown {
  return (
    al_equal(opstr, "l.load") ||
    (
      al_equal(opstr, "l.load.imm") ||
      (
        al_equal(opstr, "l.load.vol") ||
        (
          al_equal(opstr, "l.load.acq") ||
          (
            al_equal(opstr, "l.load.sc") ||
            (
              al_equal(opstr, "l.loadx") ||
              (
                al_equal(opstr, "l.tc.load") ||
                (al_equal(opstr, "l.cas") || (al_equal(opstr, "l.xchg") || al_equal(opstr, "l.xadd")))
              )
            )
          )
        )
      )
    )
  );
}

/** Stores and atomics whose last operand is the word written to memory (plain, indexed, ordered, and TC stores). */
export function xaAirVPtrMemStoreOpP(opstr: unknown): unknown {
  return (
    al_equal(opstr, "l.store") ||
    (
      al_equal(opstr, "l.storex") ||
      (
        al_equal(opstr, "l.store.rel") ||
        (
          al_equal(opstr, "l.store.sc") ||
          (
            al_equal(opstr, "l.tc.store") ||
            (al_equal(opstr, "l.cas") || (al_equal(opstr, "l.xchg") || al_equal(opstr, "l.xadd")))
          )
        )
      )
    )
  );
}

/** Returns the last operand of an operand list (the value a store or atomic writes), or nil when empty. */
export function xaAirVLastArg(args: unknown): unknown {
  if ((!pairp(args))) {
    return null;
  } else if ((tail(args) === null)) {
    return head(args);
  } else {
    return xaAirVLastArg(tail(args));
  }
}

/** True when any instruction destination is declared with type `ptr`. */
export function xaAirVAnyPtrDstP(dsts: unknown): unknown {
  if ((dsts === null)) {
    return null;
  } else if (al_truthy(xaAirVTypeIsP(xaAirVDstType(head(dsts)), "ptr"))) {
    return true;
  } else {
    return xaAirVAnyPtrDstP(tail(dsts));
  }
}

/**
 * Rejects a raw `ptr` moved through memory (a `(type ptr)` access, a ptr loaded into a dst, or a ptr operand stored)
 * outside privileged modules: Rule P1 sees only SSA values there (mirrors alien-ir-verify; lowering never emits one).
 */
export function xaAirVCheckPtrMem(opstr: unknown, args: unknown, dsts: unknown, valtbl: unknown, privP: unknown, fnName: unknown, blkName: unknown, src: unknown, errs: unknown): unknown {
  if ((al_truthy(privP) ||
    (!(al_truthy(xaAirVPtrMemLoadOpP(opstr)) || al_truthy(xaAirVPtrMemStoreOpP(opstr)))))) {
    return errs;
  } else {
    const mty = (
      (pairp(args) && al_eq(xaAirVOpTag(head(args)), sym("imm-type")))
        ? xaAirVOpArg1(head(args))
        : null
    );
    const ldPtr = (al_truthy(xaAirVPtrMemLoadOpP(opstr)) ? xaAirVAnyPtrDstP(dsts) : null);
    const stPtr = (
      al_truthy(xaAirVPtrMemStoreOpP(opstr))
        ? xaAirVTypeIsP(xaAirVOpType(xaAirVLastArg(args), valtbl), "ptr")
        : null
    );
    if ((al_truthy(xaAirVTypeIsP(mty, "ptr")) || al_truthy(ldPtr) || al_truthy(stPtr))) {
      return xaAirVPushErr(errs, fnName, blkName, src, (opstr + " moves a raw ptr through memory, which requires a privileged module (Rule P1 cannot track it)"));
    } else {
      return errs;
    }
  }
}

/**
 * Verifies l.tc.load/l.tc.store slot existence, privilege level, GC-scanned val typing, and index bounds.
 * Sandboxed builtin fast paths may read the sandbox mode, but only privileged code can write it.
 */
export function xaAirVCheckTcOp(opstr: unknown, args: unknown, dsts: unknown, valtbl: unknown, privP: unknown, fnName: unknown, blkName: unknown, src: unknown, errs: unknown): unknown {
  if ((!(al_equal(opstr, "l.tc.load") || al_equal(opstr, "l.tc.store")))) {
    return errs;
  } else {
    const hasTy = (pairp(args) && al_eq(xaAirVOpTag(head(args)), sym("imm-type")));
    const mty = (al_truthy(hasTy) ? xaAirVOpArg1(head(args)) : null);
    const rem = (al_truthy(hasTy) ? tail(args) : args);
    const slotOp = (pairp(rem) ? head(rem) : null);
    const sname = xaAirVTcSlotName(slotOp);
    const sinfo = ((sname === null) ? null : xaAirTcSlotInfo(sname));
    if ((sinfo === null)) {
      return xaAirVPushErr(errs, fnName, blkName, src, ("Unknown or invalid TC slot in " + (opstr + (": " + formatSexp(slotOp)))));
    } else {
      const scannedP = nth(1n, sinfo);
      const qwords = xaAirTcSlotQwords(sname);
      const nrem = xaListLen(rem);
      const readSandboxP = (
        al_equal(sname, "sandbox")
          ? (
            al_equal(opstr, "l.tc.load")
              ? ((nrem === 1n) ? (pairp(dsts) ? xaAirVTypeIsP(xaAirVDstType(head(dsts)), "i64") : null) : null)
              : null
          )
          : null
      );
      const ep = (
        ((privP === null) && (xaAirTcSlotPublicP(sname) === null) && (readSandboxP === null))
          ? xaAirVPushErr(errs, fnName, blkName, src, ("l.tc.load/store on privileged TC slot requires privileged module: " + sname))
          : errs
      );
      if (al_equal(opstr, "l.tc.load")) {
        const e1 = (
          al_equal(xaListLen(dsts), 1n)
            ? ep
            : xaAirVPushErr(ep, fnName, blkName, src, "l.tc.load must have 1 dst")
        );
        const e2 = (
          pairp(dsts)
            ? (() => {
              const dty = xaAirVDstType(head(dsts));
              const ea = (
                ((mty === null) || al_truthy(xaAirTypeEqP(dty, mty)))
                  ? e1
                  : xaAirVPushErr(e1, fnName, blkName, src, "l.tc.load dst type mismatches imm-type")
              );
              if ((al_truthy(scannedP) && (xaAirVTypeIsP(dty, "val") === null))) {
                return xaAirVPushErr(ea, fnName, blkName, src, ("GC-scanned TC slot " + (sname + " requires val dst")));
              } else {
                return ea;
              }
            })()
            : e1
        );
        if ((nrem === 1n)) {
          return e2;
        } else if ((nrem === 2n)) {
          return xaAirVCheckTcIdx(nth(1n, rem), opstr, sname, qwords, privP, valtbl, fnName, blkName, src, e2);
        } else {
          return xaAirVPushErr(e2, fnName, blkName, src, "Malformed l.tc.load operands");
        }
      } else {
        const e0 = ((dsts === null) ? ep : xaAirVPushErr(ep, fnName, blkName, src, "l.tc.store cannot have dsts"));
        if ((nrem === 2n)) {
          const valOp = nth(1n, rem);
          const vty = xaAirVOpType(valOp, valtbl);
          const e1 = (
            ((mty === null) || ((!(vty === null)) && al_truthy(xaAirTypeEqP(vty, mty))))
              ? e0
              : xaAirVPushErr(e0, fnName, blkName, src, "l.tc.store value type mismatches imm-type")
          );
          if ((al_truthy(scannedP) && ((vty === null) || (xaAirVTypeIsP(vty, "val") === null)))) {
            return xaAirVPushErr(e1, fnName, blkName, src, xaCat4("Cannot store non-val type ", formatSexp(vty), " into GC-scanned TC slot ", sname));
          } else {
            return e1;
          }
        } else if ((nrem === 3n)) {
          const idxOp = nth(1n, rem);
          const valOp = nth(2n, rem);
          const vty = xaAirVOpType(valOp, valtbl);
          const e1 = xaAirVCheckTcIdx(idxOp, opstr, sname, qwords, privP, valtbl, fnName, blkName, src, e0);
          const e2 = (
            ((mty === null) || ((!(vty === null)) && al_truthy(xaAirTypeEqP(vty, mty))))
              ? e1
              : xaAirVPushErr(e1, fnName, blkName, src, "l.tc.store value type mismatches imm-type")
          );
          if ((al_truthy(scannedP) && ((vty === null) || (xaAirVTypeIsP(vty, "val") === null)))) {
            return xaAirVPushErr(e2, fnName, blkName, src, xaCat4("Cannot store non-val type ", formatSexp(vty), " into GC-scanned TC slot ", sname));
          } else {
            return e2;
          }
        } else {
          return xaAirVPushErr(e0, fnName, blkName, src, "Malformed l.tc.store operands");
        }
      }
    }
  }
}

/** Rejects memory orderings that are semantically illegal for a specific atomic load, store, or fence op. */
export function xaAirVAtomicOrdBadP(opstr: unknown, ostr: unknown): unknown {
  if (al_equal(opstr, "l.load.acq")) {
    return (
      al_equal(ostr, "rel") ||
      (
        al_equal(ostr, "release") ||
        (
          al_equal(ostr, "acqrel") ||
          (al_equal(ostr, "acq_rel") || (al_equal(ostr, "rlx") || al_equal(ostr, "relaxed")))
        )
      )
    );
  } else if (al_equal(opstr, "l.load.sc")) {
    return (
      al_equal(ostr, "rel") ||
      (
        al_equal(ostr, "release") ||
        (
          al_equal(ostr, "acqrel") ||
          (
            al_equal(ostr, "acq_rel") ||
            (
              al_equal(ostr, "acq") ||
              (al_equal(ostr, "acquire") || (al_equal(ostr, "rlx") || al_equal(ostr, "relaxed")))
            )
          )
        )
      )
    );
  } else if (al_equal(opstr, "l.store.rel")) {
    return (
      al_equal(ostr, "acq") ||
      (
        al_equal(ostr, "acquire") ||
        (
          al_equal(ostr, "acqrel") ||
          (al_equal(ostr, "acq_rel") || (al_equal(ostr, "rlx") || al_equal(ostr, "relaxed")))
        )
      )
    );
  } else if (al_equal(opstr, "l.store.sc")) {
    return (
      al_equal(ostr, "acq") ||
      (
        al_equal(ostr, "acquire") ||
        (
          al_equal(ostr, "acqrel") ||
          (
            al_equal(ostr, "acq_rel") ||
            (
              al_equal(ostr, "rel") ||
              (al_equal(ostr, "release") || (al_equal(ostr, "rlx") || al_equal(ostr, "relaxed")))
            )
          )
        )
      )
    );
  } else if (al_equal(opstr, "l.fence")) {
    return (al_equal(ostr, "rlx") || al_equal(ostr, "relaxed"));
  } else {
    return null;
  }
}

/** Extracts the byte-offset operand from an atomic memory instruction's remaining arguments. */
export function xaAirVAtomicOffOp(opstr: unknown, rem: unknown): unknown {
  const n = xaListLen(rem);
  if ((al_equal(opstr, "l.load.acq") || al_equal(opstr, "l.load.sc"))) {
    if ((n >= 2n)) {
      return nth(1n, rem);
    } else {
      return null;
    }
  } else if ((al_equal(opstr, "l.store.rel") ||
    al_equal(opstr, "l.store.sc") ||
    al_equal(opstr, "l.xchg") ||
    al_equal(opstr, "l.xadd"))) {
    if ((n >= 3n)) {
      return nth(1n, rem);
    } else {
      return null;
    }
  } else if (al_equal(opstr, "l.cas")) {
    if ((n >= 4n)) {
      return nth(1n, rem);
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/** Identifies atomic RMW and fence ops (l.cas, l.xchg, l.xadd, l.fence) requiring an explicit (ord ...) clause. */
export function xaAirVAtomicNeedsOrdP(opstr: unknown): unknown {
  return (
    al_equal(opstr, "l.cas") ||
    (al_equal(opstr, "l.xchg") || (al_equal(opstr, "l.xadd") || al_equal(opstr, "l.fence")))
  );
}

/** Resolves the 3-bit runtime pointer tag for a val base from its tag or kind refinement chain. */
export function xaAirVValTagNum(bname: unknown, valtbl: unknown, blocks: unknown): unknown {
  const th = xaAirVChainGetFactLoop(bname, "tag", valtbl, blocks, new Map(), 0n);
  if ((!(th === null))) {
    return tail(th);
  } else {
    const kh = xaAirVChainGetFactLoop(bname, "kind", valtbl, blocks, new Map(), 0n);
    if ((kh === null)) {
      return null;
    } else {
      const ki = xaAirKindInfo(tail(kh));
      if ((ki === null)) {
        return null;
      } else {
        return nth(1n, ki);
      }
    }
  }
}

/** Verifies atomic ordering clauses and natural alignment of constant offsets (accounting for tagged val pointers). */
export function xaAirVCheckAtomic(opstr: unknown, flags: unknown, args: unknown, attrs: unknown, valtbl: unknown, blocks: unknown, fnName: unknown, blkName: unknown, src: unknown, errs: unknown): unknown {
  if (((flags & 8n) === 0n)) {
    return errs;
  } else {
    const ordCnt = al_wrap((xaAirVCountTag(attrs, "ord", 0n) + xaAirVCountTag(attrs, "ordering", 0n)));
    const e0 = (
      (ordCnt > 1n)
        ? xaAirVPushErr(errs, fnName, blkName, src, ("Duplicate ord attribute on atomic op " + opstr))
        : errs
    );
    const oa1 = xaAirVGetAttr(attrs, "ord");
    const oa2 = ((oa1 === null) ? xaAirVGetAttr(attrs, "ordering") : oa1);
    const oa = (
      ((oa2 === null) &&
        al_equal(opstr, "l.fence") &&
        pairp(args) &&
        (al_eq(xaAirVOpTag(head(args)), sym("imm-sym")) ||
          al_eq(xaAirVOpTag(head(args)), sym("imm-str"))))
        ? cons(true, xaAirVOpArg1(head(args)))
        : oa2
    );
    const e1 = ((oa === null) ? (
      al_truthy(xaAirVAtomicNeedsOrdP(opstr))
        ? xaAirVPushErr(e0, fnName, blkName, src, ("Atomic op " + (opstr + " requires explicit ordering (ord ...)")))
        : e0
    ) : (() => {
      const ord = tail(oa);
      if ((xaAirOrdValidP(ord) === null)) {
        return xaAirVPushErr(e0, fnName, blkName, src, ("Invalid atomic ordering " + formatSexp(ord)));
      } else if (al_truthy(xaAirVAtomicOrdBadP(opstr, al_str(ord)))) {
        return xaAirVPushErr(e0, fnName, blkName, src, xaCat4("Illegal ordering ", al_str(ord), " for atomic op ", opstr));
      } else {
        return e0;
      }
    })());
    const hasTy = (pairp(args) && al_eq(xaAirVOpTag(head(args)), sym("imm-type")));
    const mty = (al_truthy(hasTy) ? xaAirVOpArg1(head(args)) : null);
    const tb = ((mty === null) ? 8n : xaAirTypeBytes(mty));
    const align = ((tb > 0n) ? tb : 8n);
    const rem = (al_truthy(hasTy) ? tail(args) : args);
    const baseOp = (pairp(rem) ? head(rem) : null);
    const offOp = xaAirVAtomicOffOp(opstr, rem);
    if ((al_eq(xaAirVOpTag(baseOp), sym("var")) && al_eq(xaAirVOpTag(offOp), sym("imm-i")))) {
      const bname = xaAirVOpArg1(baseOp);
      const bty = xaAirVValType(bname, valtbl);
      const off = xaAirVOpArg1(offOp);
      if (al_truthy(xaAirVTypeIsP(bty, "ptr"))) {
        if ((!(al_mod(off, align) === 0n))) {
          return xaAirVPushErr(e1, fnName, blkName, src, xaCat5(
            "Misaligned atomic offset ",
            al_str(off),
            " (align ",
            al_str(align),
            (") on ptr in " + opstr)
          ));
        } else {
          return e1;
        }
      } else if (al_truthy(xaAirVTypeIsP(bty, "val"))) {
        const tg = xaAirVValTagNum(bname, valtbl, blocks);
        if ((tg === null)) {
          return xaAirVPushErr(e1, fnName, blkName, src, ("Atomic op on val base without known tag/kind in " + opstr));
        } else if ((!(al_mod((off + tg), align) === 0n))) {
          return xaAirVPushErr(e1, fnName, blkName, src, xaCat5(
            "Misaligned atomic offset ",
            al_str(off),
            " (tag ",
            al_str(tg),
            (", align " + (al_str(align) + (") on val in " + opstr)))
          ));
        } else {
          return e1;
        }
      } else {
        return e1;
      }
    } else {
      return e1;
    }
  }
}

/** Verifies that every operand in a list has the exact expected AIR type. */
export function xaAirVCheckAllArgsType(args: unknown, expected: unknown, valtbl: unknown, fnName: unknown, blkName: unknown, src: unknown, opstr: unknown, errs: unknown): unknown {
  if ((args === null)) {
    return errs;
  } else {
    const aty = xaAirVOpType(head(args), valtbl);
    if (((!(aty === null)) && al_truthy(xaAirTypeEqP(aty, expected)))) {
      return xaAirVCheckAllArgsType(tail(args), expected, valtbl, fnName, blkName, src, opstr, errs);
    } else {
      return xaAirVCheckAllArgsType(tail(args), expected, valtbl, fnName, blkName, src, opstr, xaAirVPushErr(errs, fnName, blkName, src, xaCat5(opstr, " expects arg of type ", formatSexp(expected), ", got ", formatSexp(aty))));
    }
  }
}

/** Verifies that every operand in a list has an unboxed raw integer type (i8..i64). */
export function xaAirVCheckAllArgsRawInt(args: unknown, valtbl: unknown, fnName: unknown, blkName: unknown, src: unknown, opstr: unknown, errs: unknown): unknown {
  if ((args === null)) {
    return errs;
  } else {
    const aty = xaAirVOpType(head(args), valtbl);
    if (((!(aty === null)) && al_truthy(xaAirVRawIntTypeP(aty)))) {
      return xaAirVCheckAllArgsRawInt(tail(args), valtbl, fnName, blkName, src, opstr, errs);
    } else {
      return xaAirVCheckAllArgsRawInt(tail(args), valtbl, fnName, blkName, src, opstr, xaAirVPushErr(errs, fnName, blkName, src, xaCat4(opstr, " expects raw integer arg, got ", formatSexp(aty), "")));
    }
  }
}

/** Verifies that every operand in a list has a raw integer or ptr type for low-level comparisons. */
export function xaAirVCheckAllArgsIntOrPtr(args: unknown, valtbl: unknown, fnName: unknown, blkName: unknown, src: unknown, opstr: unknown, errs: unknown): unknown {
  if ((args === null)) {
    return errs;
  } else {
    const aty = xaAirVOpType(head(args), valtbl);
    if (((!(aty === null)) &&
      (al_truthy(xaAirVRawIntTypeP(aty)) || al_truthy(xaAirVTypeIsP(aty, "ptr"))))) {
      return xaAirVCheckAllArgsIntOrPtr(tail(args), valtbl, fnName, blkName, src, opstr, errs);
    } else {
      return xaAirVCheckAllArgsIntOrPtr(tail(args), valtbl, fnName, blkName, src, opstr, xaAirVPushErr(errs, fnName, blkName, src, xaCat4(opstr, " expects raw integer or ptr arg, got ", formatSexp(aty), "")));
    }
  }
}

/** Checks direct call argument count and types against the callee function's declared parameters. */
export function xaAirVCheckCallSigArgs(cargs: unknown, fparams: unknown, idx: unknown, cname: unknown, valtbl: unknown, fnName: unknown, blkName: unknown, src: unknown, opstr: unknown, errs: unknown): unknown {
  if (((cargs === null) && (fparams === null))) {
    return errs;
  } else if (((cargs === null) || (fparams === null))) {
    return xaAirVPushErr(errs, fnName, blkName, src, xaCat4(opstr, " to ", cname, " arity mismatch"));
  } else {
    const aty = xaAirVOpType(head(cargs), valtbl);
    const pty = xaAirVParamType(head(fparams));
    const e1 = (
      ((!(aty === null)) && (!(pty === null)) && al_truthy(xaAirTypeEqP(aty, pty)))
        ? errs
        : xaAirVPushErr(errs, fnName, blkName, src, xaCat5(
          opstr,
          " to ",
          cname,
          " arg #",
          xaCat3(al_str(idx), " type mismatch: expected ", formatSexp(pty))
        ))
    );
    return xaAirVCheckCallSigArgs(tail(cargs), tail(fparams), al_wrap((idx + 1n)), cname, valtbl, fnName, blkName, src, opstr, e1);
  }
}

/** Checks direct call destination count and types against the callee function's declared return types. */
export function xaAirVCheckCallSigRets(dsts: unknown, frets: unknown, idx: unknown, cname: unknown, fnName: unknown, blkName: unknown, src: unknown, opstr: unknown, errs: unknown): unknown {
  if (((dsts === null) && (frets === null))) {
    return errs;
  } else if (((dsts === null) || (frets === null))) {
    return xaAirVPushErr(errs, fnName, blkName, src, xaCat4(opstr, " to ", cname, " return arity mismatch"));
  } else {
    const dty = xaAirVDstType(head(dsts));
    const rty = head(frets);
    const e1 = (
      ((!(dty === null)) && (!(rty === null)) && al_truthy(xaAirTypeEqP(dty, rty)))
        ? errs
        : xaAirVPushErr(errs, fnName, blkName, src, xaCat5(
          opstr,
          " to ",
          cname,
          " ret #",
          xaCat3(al_str(idx), " type mismatch: expected ", formatSexp(rty))
        ))
    );
    return xaAirVCheckCallSigRets(tail(dsts), tail(frets), al_wrap((idx + 1n)), cname, fnName, blkName, src, opstr, e1);
  }
}

/** Verifies that a tail-callee's return type list matches the enclosing caller's return signature. */
export function xaAirVCheckTypeListsMatch(t1: unknown, t2: unknown, idx: unknown, cname: unknown, fnName: unknown, blkName: unknown, src: unknown, opstr: unknown, errs: unknown): unknown {
  if (((t1 === null) && (t2 === null))) {
    return errs;
  } else if (((t1 === null) || (t2 === null))) {
    return xaAirVPushErr(errs, fnName, blkName, src, xaCat4(opstr, " to ", cname, " return arity does not match caller"));
  } else {
    const e1 = (
      al_truthy(xaAirTypeEqP(head(t1), head(t2)))
        ? errs
        : xaAirVPushErr(errs, fnName, blkName, src, xaCat5(opstr, " to ", cname, " ret #", (al_str(idx) + " does not match caller return type")))
    );
    return xaAirVCheckTypeListsMatch(tail(t1), tail(t2), al_wrap((idx + 1n)), cname, fnName, blkName, src, opstr, e1);
  }
}

/** Verifies that syscall arguments passed to l.sys are all i64 or ptr. */
export function xaAirVCheckAllArgsI64OrPtr(args: unknown, valtbl: unknown, fnName: unknown, blkName: unknown, src: unknown, opstr: unknown, errs: unknown): unknown {
  if ((args === null)) {
    return errs;
  } else {
    const aty = xaAirVOpType(head(args), valtbl);
    if (((!(aty === null)) &&
      (al_truthy(xaAirVTypeIsP(aty, "i64")) || al_truthy(xaAirVTypeIsP(aty, "ptr"))))) {
      return xaAirVCheckAllArgsI64OrPtr(tail(args), valtbl, fnName, blkName, src, opstr, errs);
    } else {
      return xaAirVCheckAllArgsI64OrPtr(tail(args), valtbl, fnName, blkName, src, opstr, xaAirVPushErr(errs, fnName, blkName, src, xaCat4(opstr, " expects i64 or ptr arg, got ", formatSexp(aty), "")));
    }
  }
}

/** Whitelists the supported Linux x86-64 syscall names permitted in l.sys instructions. */
export function xaAirVKnownSysP(sname: unknown): unknown {
  return (
    al_equal(sname, "read") ||
    (
      al_equal(sname, "write") ||
      (
        al_equal(sname, "open") ||
        (
          al_equal(sname, "close") ||
          (
            al_equal(sname, "stat") ||
            (
              al_equal(sname, "fstat") ||
              (
                al_equal(sname, "lstat") ||
                (
                  al_equal(sname, "poll") ||
                  (
                    al_equal(sname, "lseek") ||
                    (
                      al_equal(sname, "mmap") ||
                      (
                        al_equal(sname, "mprotect") ||
                        (
                          al_equal(sname, "munmap") ||
                          (
                            al_equal(sname, "madvise") ||
                            (
                              al_equal(sname, "brk") ||
                              (
                                al_equal(sname, "rt_sigaction") ||
                                (
                                  al_equal(sname, "ioctl") ||
                                  (
                                    al_equal(sname, "pread64") ||
                                    (
                                      al_equal(sname, "pwrite64") ||
                                      (
                                        al_equal(sname, "pipe") ||
                                        (
                                          al_equal(sname, "sched_yield") ||
                                          (
                                            al_equal(sname, "dup") ||
                                            (
                                              al_equal(sname, "dup2") ||
                                              (
                                                al_equal(sname, "nanosleep") ||
                                                (
                                                  al_equal(sname, "getpid") ||
                                                  (
                                                    al_equal(sname, "socket") ||
                                                    (
                                                      al_equal(sname, "connect") ||
                                                      (
                                                        al_equal(sname, "accept") ||
                                                        (
                                                          al_equal(sname, "sendto") ||
                                                          (
                                                            al_equal(sname, "recvfrom") ||
                                                            (
                                                              al_equal(sname, "shutdown") ||
                                                              (
                                                                al_equal(sname, "bind") ||
                                                                (
                                                                  al_equal(sname, "listen") ||
                                                                  (
                                                                    al_equal(sname, "setsockopt") ||
                                                                    (
                                                                      al_equal(sname, "getsockopt") ||
                                                                      (
                                                                        al_equal(sname, "clone") ||
                                                                        (
                                                                          al_equal(sname, "fork") ||
                                                                          (
                                                                            al_equal(sname, "execve") ||
                                                                            (
                                                                              al_equal(sname, "exit") ||
                                                                              (
                                                                                al_equal(sname, "wait4") ||
                                                                                (
                                                                                  al_equal(sname, "waitid") ||
                                                                                  (
                                                                                    al_equal(sname, "kill") ||
                                                                                    (
                                                                                      al_equal(sname, "setpgid") ||
                                                                                      (
                                                                                        al_equal(sname, "fcntl") ||
                                                                                        (
                                                                                          al_equal(sname, "flock") ||
                                                                                          (
                                                                                            al_equal(sname, "fsync") ||
                                                                                            (
                                                                                              al_equal(sname, "fdatasync") ||
                                                                                              (
                                                                                                al_equal(sname, "ftruncate") ||
                                                                                                (
                                                                                                  al_equal(sname, "getcwd") ||
                                                                                                  (
                                                                                                    al_equal(sname, "chdir") ||
                                                                                                    (
                                                                                                      al_equal(sname, "rename") ||
                                                                                                      (
                                                                                                        al_equal(sname, "mkdir") ||
                                                                                                        (
                                                                                                          al_equal(sname, "rmdir") ||
                                                                                                          (
                                                                                                            al_equal(sname, "unlink") ||
                                                                                                            (
                                                                                                              al_equal(sname, "readlink") ||
                                                                                                              (
                                                                                                                al_equal(sname, "chmod") ||
                                                                                                                (
                                                                                                                  al_equal(sname, "umask") ||
                                                                                                                  (
                                                                                                                    al_equal(sname, "getrlimit") ||
                                                                                                                    (
                                                                                                                      al_equal(sname, "getuid") ||
                                                                                                                      (
                                                                                                                        al_equal(sname, "getgid") ||
                                                                                                                        (
                                                                                                                          al_equal(sname, "geteuid") ||
                                                                                                                          (
                                                                                                                            al_equal(sname, "getegid") ||
                                                                                                                            (
                                                                                                                              al_equal(sname, "getppid") ||
                                                                                                                              (
                                                                                                                                al_equal(sname, "arch_prctl") ||
                                                                                                                                (
                                                                                                                                  al_equal(sname, "gettid") ||
                                                                                                                                  (
                                                                                                                                    al_equal(sname, "futex") ||
                                                                                                                                    (
                                                                                                                                      al_equal(sname, "getdents64") ||
                                                                                                                                      (
                                                                                                                                        al_equal(sname, "clock_gettime") ||
                                                                                                                                        (
                                                                                                                                          al_equal(sname, "exit_group") ||
                                                                                                                                          (
                                                                                                                                            al_equal(sname, "openat") ||
                                                                                                                                            (
                                                                                                                                              al_equal(sname, "mkdirat") ||
                                                                                                                                              (
                                                                                                                                                al_equal(sname, "newfstatat") ||
                                                                                                                                                (
                                                                                                                                                  al_equal(sname, "unlinkat") ||
                                                                                                                                                  (
                                                                                                                                                    al_equal(sname, "readlinkat") ||
                                                                                                                                                    (
                                                                                                                                                      al_equal(sname, "renameat") ||
                                                                                                                                                      (
                                                                                                                                                        al_equal(sname, "fchmodat") ||
                                                                                                                                                        (
                                                                                                                                                          al_equal(sname, "ppoll") ||
                                                                                                                                                          (
                                                                                                                                                            al_equal(sname, "dup3") ||
                                                                                                                                                            (
                                                                                                                                                              al_equal(sname, "pipe2") ||
                                                                                                                                                              (
                                                                                                                                                                al_equal(sname, "renameat2") ||
                                                                                                                                                                (
                                                                                                                                                                  al_equal(sname, "getrandom") ||
                                                                                                                                                                  (
                                                                                                                                                                    al_equal(sname, "statx") ||
                                                                                                                                                                    (
                                                                                                                                                                      al_equal(sname, "prctl") ||
                                                                                                                                                                      (
                                                                                                                                                                        al_equal(sname, "accept4") ||
                                                                                                                                                                        (
                                                                                                                                                                          al_equal(sname, "prlimit64") ||
                                                                                                                                                                          (al_equal(sname, "seccomp") || (al_equal(sname, "close_range") || al_equal(sname, "fchmod")))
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

/** Checks whether an operand refers to static imm-data or an immutable SSA value. */
export function xaAirVOpImmutableP(op: unknown, valtbl: unknown, blocks: unknown): unknown {
  return (
    al_eq(xaAirVOpTag(op), sym("imm-data"))
      ? true
      : (
        al_eq(xaAirVOpTag(op), sym("var"))
          ? xaAirVValImmutableP(xaAirVOpArg1(op), valtbl, blocks)
          : null
      )
  );
}

/** Performs per-opcode operand, destination, immutability, and call-signature type checks across AIR instructions. */
export function xaAirVCheckInstTyping(inst: unknown, valtbl: unknown, blocks: unknown, dataMap: unknown, fnMap: unknown, privP: unknown, fnName: unknown, blkName: unknown, errs: unknown): unknown {
  const opstr = al_str(xaAirInstOp(inst));
  const args = xaAirInstArgs(inst);
  const dsts = xaAirInstDsts(inst);
  const src = xaAirInstSrc(inst);
  const ndsts = xaListLen(dsts);
  const d0ty = (pairp(dsts) ? xaAirVDstType(head(dsts)) : null);
  if ((al_equal(opstr, "l.load") ||
    al_equal(opstr, "l.load.imm") ||
    al_equal(opstr, "l.load.vol") ||
    al_equal(opstr, "l.load.acq") ||
    al_equal(opstr, "l.load.sc"))) {
    const hasTy = (pairp(args) && al_eq(xaAirVOpTag(head(args)), sym("imm-type")));
    const mty = (al_truthy(hasTy) ? xaAirVOpArg1(head(args)) : null);
    const rem = (al_truthy(hasTy) ? tail(args) : args);
    const baseOp = (pairp(rem) ? head(rem) : null);
    const offOp = ((pairp(rem) && pairp(tail(rem))) ? nth(1n, rem) : null);
    const bty = xaAirVOpType(baseOp, valtbl);
    const oty = xaAirVOpType(offOp, valtbl);
    const e1 = ((ndsts === 1n) ? errs : xaAirVPushErr(errs, fnName, blkName, src, (opstr + " requires 1 dst")));
    const e2 = (
      ((mty === null) || (d0ty === null) || al_truthy(xaAirTypeEqP(d0ty, mty)))
        ? e1
        : xaAirVPushErr(e1, fnName, blkName, src, (opstr + " dst type mismatches imm-type"))
    );
    const e3 = (
      ((!(bty === null)) &&
        (al_truthy(xaAirVTypeIsP(bty, "val")) || al_truthy(xaAirVTypeIsP(bty, "ptr"))))
        ? e2
        : xaAirVPushErr(e2, fnName, blkName, src, (opstr + " base must be val or ptr"))
    );
    const e4 = (
      ((!(oty === null)) && al_truthy(xaAirVTypeIsP(oty, "i64")))
        ? e3
        : xaAirVPushErr(e3, fnName, blkName, src, (opstr + " offset must be i64"))
    );
    if (al_equal(opstr, "l.load.imm")) {
      if ((al_eq(xaAirVOpTag(baseOp), sym("var")) &&
        al_truthy(xaAirVValImmutableP(xaAirVOpArg1(baseOp), valtbl, blocks)))) {
        return e4;
      } else if (al_eq(xaAirVOpTag(baseOp), sym("imm-data"))) {
        return e4;
      } else {
        return xaAirVPushErr(e4, fnName, blkName, src, "l.load.imm requires immutable or constant base");
      }
    } else {
      return e4;
    }
  } else if (al_equal(opstr, "l.loadx")) {
    const hasTy = (pairp(args) && al_eq(xaAirVOpTag(head(args)), sym("imm-type")));
    const mty = (al_truthy(hasTy) ? xaAirVOpArg1(head(args)) : null);
    const rem = (al_truthy(hasTy) ? tail(args) : args);
    const bty = (pairp(rem) ? xaAirVOpType(head(rem), valtbl) : null);
    const ity = ((pairp(rem) && pairp(tail(rem))) ? xaAirVOpType(nth(1n, rem), valtbl) : null);
    const e1 = ((ndsts === 1n) ? errs : xaAirVPushErr(errs, fnName, blkName, src, "l.loadx requires 1 dst"));
    const e2 = (
      ((mty === null) || (d0ty === null) || al_truthy(xaAirTypeEqP(d0ty, mty)))
        ? e1
        : xaAirVPushErr(e1, fnName, blkName, src, "l.loadx dst type mismatches imm-type")
    );
    const e3 = (
      ((!(bty === null)) &&
        (al_truthy(xaAirVTypeIsP(bty, "val")) || al_truthy(xaAirVTypeIsP(bty, "ptr"))))
        ? e2
        : xaAirVPushErr(e2, fnName, blkName, src, "l.loadx base must be val or ptr")
    );
    if (((!(ity === null)) && al_truthy(xaAirVTypeIsP(ity, "i64")))) {
      return e3;
    } else {
      return xaAirVPushErr(e3, fnName, blkName, src, "l.loadx index must be i64");
    }
  } else if ((al_equal(opstr, "l.store") || al_equal(opstr, "l.store.rel") || al_equal(opstr, "l.store.sc"))) {
    const hasTy = (pairp(args) && al_eq(xaAirVOpTag(head(args)), sym("imm-type")));
    const mty = (al_truthy(hasTy) ? xaAirVOpArg1(head(args)) : null);
    const rem = (al_truthy(hasTy) ? tail(args) : args);
    const bty = (pairp(rem) ? xaAirVOpType(head(rem), valtbl) : null);
    const oty = ((pairp(rem) && pairp(tail(rem))) ? xaAirVOpType(nth(1n, rem), valtbl) : null);
    const vop = ((pairp(rem) && pairp(tail(tail(rem)))) ? nth(2n, rem) : null);
    const vty = xaAirVOpType(vop, valtbl);
    const e1 = (
      (ndsts === 0n)
        ? errs
        : xaAirVPushErr(errs, fnName, blkName, src, (opstr + " cannot have dsts"))
    );
    const e2 = (
      ((!(bty === null)) &&
        (al_truthy(xaAirVTypeIsP(bty, "val")) || al_truthy(xaAirVTypeIsP(bty, "ptr"))))
        ? e1
        : xaAirVPushErr(e1, fnName, blkName, src, (opstr + " base must be val or ptr"))
    );
    const e3 = (
      ((!(oty === null)) && al_truthy(xaAirVTypeIsP(oty, "i64")))
        ? e2
        : xaAirVPushErr(e2, fnName, blkName, src, (opstr + " offset must be i64"))
    );
    const e4 = (
      ((!(vty === null)) && ((mty === null) || al_truthy(xaAirTypeEqP(vty, mty))))
        ? e3
        : xaAirVPushErr(e3, fnName, blkName, src, (opstr + " stored value mismatches imm-type"))
    );
    if ((al_truthy(xaAirVTypeIsP(mty, "val")) && (!(al_truthy(xaAirVOpIsValP(vop, valtbl, dataMap)))))) {
      return xaAirVPushErr(e4, fnName, blkName, src, (opstr + " val store requires tagged val operand"));
    } else {
      return e4;
    }
  } else if (al_equal(opstr, "l.storex")) {
    const hasTy = (pairp(args) && al_eq(xaAirVOpTag(head(args)), sym("imm-type")));
    const mty = (al_truthy(hasTy) ? xaAirVOpArg1(head(args)) : null);
    const rem = (al_truthy(hasTy) ? tail(args) : args);
    const bty = (pairp(rem) ? xaAirVOpType(head(rem), valtbl) : null);
    const ity = ((pairp(rem) && pairp(tail(rem))) ? xaAirVOpType(nth(1n, rem), valtbl) : null);
    const vop = (pairp(rem) ? head(reverse(rem)) : null);
    const vty = xaAirVOpType(vop, valtbl);
    const e1 = ((ndsts === 0n) ? errs : xaAirVPushErr(errs, fnName, blkName, src, "l.storex cannot have dsts"));
    const e2 = (
      ((!(bty === null)) &&
        (al_truthy(xaAirVTypeIsP(bty, "val")) || al_truthy(xaAirVTypeIsP(bty, "ptr"))))
        ? e1
        : xaAirVPushErr(e1, fnName, blkName, src, "l.storex base must be val or ptr")
    );
    const e3 = (
      ((!(ity === null)) && al_truthy(xaAirVTypeIsP(ity, "i64")))
        ? e2
        : xaAirVPushErr(e2, fnName, blkName, src, "l.storex index must be i64")
    );
    const e4 = (
      ((!(vty === null)) && ((mty === null) || al_truthy(xaAirTypeEqP(vty, mty))))
        ? e3
        : xaAirVPushErr(e3, fnName, blkName, src, "l.storex stored value mismatches imm-type")
    );
    if ((al_truthy(xaAirVTypeIsP(mty, "val")) && (!(al_truthy(xaAirVOpIsValP(vop, valtbl, dataMap)))))) {
      return xaAirVPushErr(e4, fnName, blkName, src, "l.storex val store requires tagged val operand");
    } else {
      return e4;
    }
  } else if (al_equal(opstr, "l.store.wb")) {
    const mops = xaAirVMemOperands(args);
    const mty = nth(0n, mops);
    const baseOp = nth(1n, mops);
    const offOp = nth(2n, mops);
    const valOp = nth(3n, mops);
    const bty = xaAirVOpType(baseOp, valtbl);
    const oty = xaAirVOpType(offOp, valtbl);
    const e1 = (
      (ndsts === 0n)
        ? errs
        : xaAirVPushErr(errs, fnName, blkName, src, "l.store.wb cannot have dsts")
    );
    const e2 = (
      ((mty === null) || al_truthy(xaAirVTypeIsP(mty, "val")))
        ? e1
        : xaAirVPushErr(e1, fnName, blkName, src, "l.store.wb imm-type must be val")
    );
    const e3 = (
      ((!(bty === null)) &&
        (al_truthy(xaAirVTypeIsP(bty, "val")) || al_truthy(xaAirVTypeIsP(bty, "ptr"))))
        ? e2
        : xaAirVPushErr(e2, fnName, blkName, src, "l.store.wb base must be val or ptr")
    );
    const e4 = (
      ((!(oty === null)) && al_truthy(xaAirVTypeIsP(oty, "i64")))
        ? e3
        : xaAirVPushErr(e3, fnName, blkName, src, "l.store.wb offset must be i64")
    );
    const e5 = (
      al_truthy(xaAirVOpIsValP(valOp, valtbl, dataMap))
        ? e4
        : xaAirVPushErr(e4, fnName, blkName, src, "l.store.wb value must have tagged val type")
    );
    if ((al_eq(xaAirVOpTag(baseOp), sym("imm-data")) ||
      (al_eq(xaAirVOpTag(baseOp), sym("var")) &&
        al_truthy(xaAirVValImmutableP(xaAirVOpArg1(baseOp), valtbl, blocks))))) {
      return xaAirVPushErr(e5, fnName, blkName, src, "l.store.wb illegal on immutable or constant base");
    } else {
      return e5;
    }
  } else if (al_equal(opstr, "l.bitcast")) {
    const hasTy = (pairp(args) && al_eq(xaAirVOpTag(head(args)), sym("imm-type")));
    const mty = (al_truthy(hasTy) ? xaAirVOpArg1(head(args)) : null);
    const srcOp = (al_truthy(hasTy) ? (pairp(tail(args)) ? nth(1n, args) : null) : head(args));
    const sty = xaAirVOpType(srcOp, valtbl);
    const e1 = ((ndsts === 1n) ? errs : xaAirVPushErr(errs, fnName, blkName, src, "l.bitcast requires 1 dst"));
    const e2 = (
      ((mty === null) || (d0ty === null) || al_truthy(xaAirTypeEqP(d0ty, mty)))
        ? e1
        : xaAirVPushErr(e1, fnName, blkName, src, "l.bitcast dst type mismatches imm-type")
    );
    const badD = (
      (d0ty === null)
        ? true
        : al_or(
          xaAirVTypeIsP(d0ty, "val"),
          () => al_or(
            xaAirVTypeIsP(d0ty, "ptr"),
            () => al_or(xaAirVTypeIsP(d0ty, "b1"), () => xaAirVVecTypeP(d0ty))
          )
        )
    );
    const badS = (
      (sty === null)
        ? true
        : al_or(
          xaAirVTypeIsP(sty, "val"),
          () => al_or(
            xaAirVTypeIsP(sty, "ptr"),
            () => al_or(xaAirVTypeIsP(sty, "b1"), () => xaAirVVecTypeP(sty))
          )
        )
    );
    if ((al_truthy(badD) || al_truthy(badS) || (!(xaAirTypeBytes(d0ty) === xaAirTypeBytes(sty))))) {
      return xaAirVPushErr(e2, fnName, blkName, src, xaCat4("Illegal l.bitcast between ", formatSexp(sty), " and ", formatSexp(d0ty)));
    } else {
      return e2;
    }
  } else if (al_equal(opstr, "l.val.bits")) {
    const vty = (pairp(args) ? xaAirVOpType(nth(0n, args), valtbl) : null);
    const e1 = (
      ((ndsts === 1n) && al_truthy(xaAirVTypeIsP(d0ty, "i64")))
        ? errs
        : xaAirVPushErr(errs, fnName, blkName, src, "l.val.bits must produce 1 i64 dst")
    );
    if (((!(vty === null)) && al_truthy(xaAirVTypeIsP(vty, "val")))) {
      return e1;
    } else {
      return xaAirVPushErr(e1, fnName, blkName, src, "l.val.bits arg0 must have type val");
    }
  } else if (al_equal(opstr, "l.fix.word")) {
    const wty = (pairp(args) ? xaAirVOpType(nth(0n, args), valtbl) : null);
    const e1 = (
      ((ndsts === 1n) && al_truthy(xaAirVTypeIsP(d0ty, "val")))
        ? errs
        : xaAirVPushErr(errs, fnName, blkName, src, "l.fix.word must produce 1 val dst")
    );
    if (((!(wty === null)) && al_truthy(xaAirVTypeIsP(wty, "i64")))) {
      return e1;
    } else {
      return xaAirVPushErr(e1, fnName, blkName, src, "l.fix.word arg0 must have type i64");
    }
  } else if ((al_equal(opstr, "l.alloc") || al_equal(opstr, "l.alloc.fill"))) {
    const nty = (pairp(args) ? xaAirVOpType(nth(0n, args), valtbl) : null);
    const hty = ((pairp(args) && pairp(tail(args))) ? xaAirVOpType(nth(1n, args), valtbl) : null);
    const e1 = (
      ((ndsts === 1n) && al_truthy(xaAirVTypeIsP(d0ty, "ptr")))
        ? errs
        : xaAirVPushErr(errs, fnName, blkName, src, (opstr + " must produce 1 ptr dst"))
    );
    const e2 = (
      ((!(nty === null)) && al_truthy(xaAirVTypeIsP(nty, "i64")))
        ? e1
        : xaAirVPushErr(e1, fnName, blkName, src, (opstr + " size must be i64"))
    );
    const e3 = (
      ((!(hty === null)) && al_truthy(xaAirVTypeIsP(hty, "i64")))
        ? e2
        : xaAirVPushErr(e2, fnName, blkName, src, (opstr + " header must be i64"))
    );
    if (al_equal(opstr, "l.alloc.fill")) {
      const fty = ((pairp(args) && pairp(tail(tail(args)))) ? xaAirVOpType(nth(2n, args), valtbl) : null);
      if (((fty === null) || al_truthy(xaAirVVecTypeP(fty)) || al_truthy(xaAirVTypeIsP(fty, "ptr")))) {
        return xaAirVPushErr(e3, fnName, blkName, src, "l.alloc.fill fill operand must be a non-ptr scalar or val");
      } else {
        return e3;
      }
    } else {
      return e3;
    }
  } else if (al_equal(opstr, "l.tag")) {
    const pty = (pairp(args) ? xaAirVOpType(nth(0n, args), valtbl) : null);
    const tOp = ((pairp(args) && pairp(tail(args))) ? nth(1n, args) : null);
    const e1 = (
      ((ndsts === 1n) && al_truthy(xaAirVTypeIsP(d0ty, "val")))
        ? errs
        : xaAirVPushErr(errs, fnName, blkName, src, "l.tag must produce 1 val dst")
    );
    const e2 = (
      ((!(pty === null)) && al_truthy(xaAirVTypeIsP(pty, "ptr")))
        ? e1
        : xaAirVPushErr(e1, fnName, blkName, src, "l.tag arg0 must have type ptr")
    );
    if (al_eq(xaAirVOpTag(tOp), sym("imm-i"))) {
      const tg = xaAirVOpArg1(tOp);
      if (((tg >= 1n) && (tg <= 6n))) {
        return e2;
      } else {
        return xaAirVPushErr(e2, fnName, blkName, src, ("l.tag immediate tag must be in 1..6, got " + al_str(tg)));
      }
    } else {
      return xaAirVPushErr(e2, fnName, blkName, src, "l.tag arg1 must be imm-i in 1..6");
    }
  } else if (al_equal(opstr, "l.addr")) {
    const vty = (pairp(args) ? xaAirVOpType(nth(0n, args), valtbl) : null);
    const e1 = (
      ((ndsts === 1n) && al_truthy(xaAirVTypeIsP(d0ty, "ptr")))
        ? errs
        : xaAirVPushErr(errs, fnName, blkName, src, "l.addr must produce 1 ptr dst")
    );
    if (((!(vty === null)) && al_truthy(xaAirVTypeIsP(vty, "val")))) {
      return e1;
    } else {
      return xaAirVPushErr(e1, fnName, blkName, src, "l.addr arg0 must have type val");
    }
  } else if ((al_equal(opstr, "l.add") ||
    al_equal(opstr, "l.sub") ||
    al_equal(opstr, "l.mul") ||
    al_equal(opstr, "l.and") ||
    al_equal(opstr, "l.or") ||
    al_equal(opstr, "l.xor") ||
    al_equal(opstr, "l.shl") ||
    al_equal(opstr, "l.shr") ||
    al_equal(opstr, "l.sar") ||
    al_equal(opstr, "l.sdiv") ||
    al_equal(opstr, "l.udiv") ||
    al_equal(opstr, "l.srem") ||
    al_equal(opstr, "l.urem") ||
    al_equal(opstr, "l.mulh") ||
    al_equal(opstr, "l.umulh") ||
    al_equal(opstr, "l.not") ||
    al_equal(opstr, "l.neg") ||
    al_equal(opstr, "l.popcnt") ||
    al_equal(opstr, "l.clz") ||
    al_equal(opstr, "l.ctz") ||
    al_equal(opstr, "l.bswap") ||
    al_equal(opstr, "l.rotr32"))) {
    const e1 = (
      ((ndsts === 1n) && al_truthy(xaAirVRawIntTypeP(d0ty)))
        ? errs
        : xaAirVPushErr(errs, fnName, blkName, src, (opstr + " must produce 1 raw integer dst"))
    );
    return xaAirVCheckAllArgsRawInt(args, valtbl, fnName, blkName, src, opstr, e1);
  } else if ((al_equal(opstr, "l.zext") || al_equal(opstr, "l.sext") || al_equal(opstr, "l.trunc"))) {
    const hasTy = (pairp(args) && al_eq(xaAirVOpTag(head(args)), sym("imm-type")));
    const mty = (al_truthy(hasTy) ? xaAirVOpArg1(head(args)) : null);
    const srcOp = (al_truthy(hasTy) ? (pairp(tail(args)) ? nth(1n, args) : null) : head(args));
    const sty = xaAirVOpType(srcOp, valtbl);
    const e1 = (
      ((ndsts === 1n) && al_truthy(xaAirVRawIntTypeP(d0ty)))
        ? errs
        : xaAirVPushErr(errs, fnName, blkName, src, (opstr + " must produce 1 raw integer dst"))
    );
    const e2 = (
      ((mty === null) || (d0ty === null) || al_truthy(xaAirTypeEqP(d0ty, mty)))
        ? e1
        : xaAirVPushErr(e1, fnName, blkName, src, (opstr + " dst type mismatches imm-type"))
    );
    if (((!(sty === null)) &&
      (al_truthy(xaAirVRawIntTypeP(sty)) ||
        (al_equal(opstr, "l.zext") && al_truthy(xaAirVTypeIsP(sty, "b1")))))) {
      return e2;
    } else {
      return xaAirVPushErr(e2, fnName, blkName, src, (opstr + " invalid source type " + formatSexp(sty)));
    }
  } else if ((al_equal(opstr, "l.add.ovf") ||
    al_equal(opstr, "l.sub.ovf") ||
    al_equal(opstr, "l.mul.ovf") ||
    al_equal(opstr, "l.add.c") ||
    al_equal(opstr, "l.sub.c"))) {
    const e1 = (
      ((ndsts === 2n) &&
        al_truthy(xaAirVTypeIsP(xaAirVDstType(nth(0n, dsts)), "i64")) &&
        al_truthy(xaAirVTypeIsP(xaAirVDstType(nth(1n, dsts)), "b1")))
        ? errs
        : xaAirVPushErr(errs, fnName, blkName, src, (opstr + " must have dsts (i64 b1)"))
    );
    return xaAirVCheckAllArgsType(args, "i64", valtbl, fnName, blkName, src, opstr, e1);
  } else if ((al_equal(opstr, "l.eq") ||
    al_equal(opstr, "l.ne") ||
    al_equal(opstr, "l.lt") ||
    al_equal(opstr, "l.le") ||
    al_equal(opstr, "l.gt") ||
    al_equal(opstr, "l.ge") ||
    al_equal(opstr, "l.ult") ||
    al_equal(opstr, "l.ule") ||
    al_equal(opstr, "l.ugt") ||
    al_equal(opstr, "l.uge"))) {
    const e1 = (
      ((ndsts === 1n) && al_truthy(xaAirVTypeIsP(d0ty, "b1")))
        ? errs
        : xaAirVPushErr(errs, fnName, blkName, src, (opstr + " must produce 1 b1 dst"))
    );
    return xaAirVCheckAllArgsIntOrPtr(args, valtbl, fnName, blkName, src, opstr, e1);
  } else if (al_equal(opstr, "l.fcmp")) {
    const rem = ((pairp(args) && al_eq(xaAirVOpTag(head(args)), sym("imm-sym"))) ? tail(args) : args);
    const a0ty = (pairp(rem) ? xaAirVOpType(nth(0n, rem), valtbl) : null);
    const a1ty = ((pairp(rem) && pairp(tail(rem))) ? xaAirVOpType(nth(1n, rem), valtbl) : null);
    const e1 = (
      ((ndsts === 1n) && al_truthy(xaAirVTypeIsP(d0ty, "b1")))
        ? errs
        : xaAirVPushErr(errs, fnName, blkName, src, "l.fcmp must produce 1 b1 dst")
    );
    if ((al_truthy(xaAirVFloatTypeP(a0ty)) &&
      al_truthy(xaAirVFloatTypeP(a1ty)) &&
      al_truthy(xaAirTypeEqP(a0ty, a1ty)))) {
      return e1;
    } else {
      return xaAirVPushErr(e1, fnName, blkName, src, "l.fcmp expects matching float operands");
    }
  } else if (al_equal(opstr, "l.select")) {
    const cty = (pairp(args) ? xaAirVOpType(nth(0n, args), valtbl) : null);
    const t1 = ((pairp(args) && pairp(tail(args))) ? xaAirVOpType(nth(1n, args), valtbl) : null);
    const t2 = ((pairp(args) && pairp(tail(tail(args)))) ? xaAirVOpType(nth(2n, args), valtbl) : null);
    const e1 = ((ndsts === 1n) ? errs : xaAirVPushErr(errs, fnName, blkName, src, "l.select requires 1 dst"));
    const e2 = (
      ((!(cty === null)) && al_truthy(xaAirVTypeIsP(cty, "b1")))
        ? e1
        : xaAirVPushErr(e1, fnName, blkName, src, "l.select cond must be b1")
    );
    if (((!(d0ty === null)) &&
      (!(t1 === null)) &&
      (!(t2 === null)) &&
      al_truthy(xaAirTypeEqP(d0ty, t1)) &&
      al_truthy(xaAirTypeEqP(d0ty, t2)))) {
      return e2;
    } else {
      return xaAirVPushErr(e2, fnName, blkName, src, "l.select arm types must match dst type");
    }
  } else if ((al_equal(opstr, "l.fadd") ||
    al_equal(opstr, "l.fsub") ||
    al_equal(opstr, "l.fmul") ||
    al_equal(opstr, "l.fdiv") ||
    al_equal(opstr, "l.fsqrt") ||
    al_equal(opstr, "l.fma"))) {
    const e1 = (
      ((ndsts === 1n) && al_truthy(xaAirVFloatTypeP(d0ty)))
        ? errs
        : xaAirVPushErr(errs, fnName, blkName, src, (opstr + " must produce 1 float dst"))
    );
    return xaAirVCheckAllArgsType(args, d0ty, valtbl, fnName, blkName, src, opstr, e1);
  } else if (al_equal(opstr, "l.cvt.i64.f64")) {
    const e1 = (
      ((ndsts === 1n) && al_truthy(xaAirVTypeIsP(d0ty, "i64")))
        ? errs
        : xaAirVPushErr(errs, fnName, blkName, src, "l.cvt.i64.f64 must produce i64")
    );
    return xaAirVCheckAllArgsType(args, "f64", valtbl, fnName, blkName, src, opstr, e1);
  } else if (al_equal(opstr, "l.cvt.f64.i64")) {
    const e1 = (
      ((ndsts === 1n) && al_truthy(xaAirVTypeIsP(d0ty, "f64")))
        ? errs
        : xaAirVPushErr(errs, fnName, blkName, src, "l.cvt.f64.i64 must produce f64")
    );
    return xaAirVCheckAllArgsType(args, "i64", valtbl, fnName, blkName, src, opstr, e1);
  } else if (al_equal(opstr, "l.cvt.f32.f64")) {
    const e1 = (
      ((ndsts === 1n) && al_truthy(xaAirVTypeIsP(d0ty, "f32")))
        ? errs
        : xaAirVPushErr(errs, fnName, blkName, src, "l.cvt.f32.f64 must produce f32")
    );
    return xaAirVCheckAllArgsType(args, "f64", valtbl, fnName, blkName, src, opstr, e1);
  } else if (al_equal(opstr, "l.cvt.f64.f32")) {
    const e1 = (
      ((ndsts === 1n) && al_truthy(xaAirVTypeIsP(d0ty, "f64")))
        ? errs
        : xaAirVPushErr(errs, fnName, blkName, src, "l.cvt.f64.f32 must produce f64")
    );
    return xaAirVCheckAllArgsType(args, "f32", valtbl, fnName, blkName, src, opstr, e1);
  } else if (al_equal(opstr, "l.cas")) {
    const hasTy = (pairp(args) && al_eq(xaAirVOpTag(head(args)), sym("imm-type")));
    const mty = (al_truthy(hasTy) ? xaAirVOpArg1(head(args)) : null);
    const rem = (al_truthy(hasTy) ? tail(args) : args);
    const bty = (pairp(rem) ? xaAirVOpType(nth(0n, rem), valtbl) : null);
    const oty = ((pairp(rem) && pairp(tail(rem))) ? xaAirVOpType(nth(1n, rem), valtbl) : null);
    const oldty = ((pairp(rem) && pairp(tail(tail(rem)))) ? xaAirVOpType(nth(2n, rem), valtbl) : null);
    const newty = ((pairp(rem) && pairp(tail(tail(tail(rem))))) ? xaAirVOpType(nth(3n, rem), valtbl) : null);
    const e1 = (
      ((ndsts === 1n) || (ndsts === 2n))
        ? errs
        : xaAirVPushErr(errs, fnName, blkName, src, "l.cas must have 1 or 2 dsts")
    );
    const e2 = (
      ((!(bty === null)) &&
        (al_truthy(xaAirVTypeIsP(bty, "val")) || al_truthy(xaAirVTypeIsP(bty, "ptr"))))
        ? e1
        : xaAirVPushErr(e1, fnName, blkName, src, "l.cas base must be val or ptr")
    );
    const e3 = (
      ((!(oty === null)) && al_truthy(xaAirVTypeIsP(oty, "i64")))
        ? e2
        : xaAirVPushErr(e2, fnName, blkName, src, "l.cas offset must be i64")
    );
    if (((!(mty === null)) &&
      (!(oldty === null)) &&
      (!(newty === null)) &&
      al_truthy(xaAirTypeEqP(oldty, mty)) &&
      al_truthy(xaAirTypeEqP(newty, mty)))) {
      return e3;
    } else {
      return xaAirVPushErr(e3, fnName, blkName, src, "l.cas old/new types must match imm-type");
    }
  } else if ((al_equal(opstr, "l.xchg") || al_equal(opstr, "l.xadd"))) {
    const hasTy = (pairp(args) && al_eq(xaAirVOpTag(head(args)), sym("imm-type")));
    const mty = (al_truthy(hasTy) ? xaAirVOpArg1(head(args)) : null);
    const rem = (al_truthy(hasTy) ? tail(args) : args);
    const bty = (pairp(rem) ? xaAirVOpType(nth(0n, rem), valtbl) : null);
    const oty = ((pairp(rem) && pairp(tail(rem))) ? xaAirVOpType(nth(1n, rem), valtbl) : null);
    const vty = ((pairp(rem) && pairp(tail(tail(rem)))) ? xaAirVOpType(nth(2n, rem), valtbl) : null);
    const e1 = (
      ((ndsts === 1n) && ((mty === null) || al_truthy(xaAirTypeEqP(d0ty, mty))))
        ? errs
        : xaAirVPushErr(errs, fnName, blkName, src, (opstr + " dst must match imm-type"))
    );
    const e2 = (
      ((!(bty === null)) &&
        (al_truthy(xaAirVTypeIsP(bty, "val")) || al_truthy(xaAirVTypeIsP(bty, "ptr"))))
        ? e1
        : xaAirVPushErr(e1, fnName, blkName, src, (opstr + " base must be val or ptr"))
    );
    const e3 = (
      ((!(oty === null)) && al_truthy(xaAirVTypeIsP(oty, "i64")))
        ? e2
        : xaAirVPushErr(e2, fnName, blkName, src, (opstr + " offset must be i64"))
    );
    if (((!(vty === null)) && ((mty === null) || al_truthy(xaAirTypeEqP(vty, mty))))) {
      return e3;
    } else {
      return xaAirVPushErr(e3, fnName, blkName, src, (opstr + " value must match imm-type"));
    }
  } else if (al_equal(opstr, "h.refine")) {
    const a0 = (pairp(args) ? nth(0n, args) : null);
    const a1 = ((pairp(args) && pairp(tail(args))) ? nth(1n, args) : null);
    const a0ty = xaAirVOpType(a0, valtbl);
    const e1 = (
      ((ndsts === 1n) && (!(a0ty === null)) && al_truthy(xaAirTypeEqP(d0ty, a0ty)))
        ? errs
        : xaAirVPushErr(errs, fnName, blkName, src, "h.refine dst type must match input type")
    );
    if ((al_eq(xaAirVOpTag(a1), sym("imm-fact")) && al_truthy(xaAirFactDynP(xaAirVOpArg1(a1))))) {
      return e1;
    } else {
      return xaAirVPushErr(e1, fnName, blkName, src, "h.refine fact must be dynamically checkable (unique/young/immutable/noescape forbidden)");
    }
  } else if (al_equal(opstr, "h.f64.unbox")) {
    const e1 = (
      ((ndsts === 1n) && al_truthy(xaAirVTypeIsP(d0ty, "f64")))
        ? errs
        : xaAirVPushErr(errs, fnName, blkName, src, "h.f64.unbox must produce f64")
    );
    return xaAirVCheckAllArgsType(args, "val", valtbl, fnName, blkName, src, opstr, e1);
  } else if (al_equal(opstr, "h.f64.box")) {
    const e1 = (
      ((ndsts === 1n) && al_truthy(xaAirVTypeIsP(d0ty, "val")))
        ? errs
        : xaAirVPushErr(errs, fnName, blkName, src, "h.f64.box must produce val")
    );
    return xaAirVCheckAllArgsType(args, "f64", valtbl, fnName, blkName, src, opstr, e1);
  } else if ((al_equal(opstr, "h.is") ||
    al_equal(opstr, "h.null?") ||
    al_equal(opstr, "h.fx.eq") ||
    al_equal(opstr, "h.fx.lt") ||
    al_equal(opstr, "h.fx.le") ||
    al_equal(opstr, "h.fx.gt") ||
    al_equal(opstr, "h.fx.ge") ||
    al_equal(opstr, "h.num.eq") ||
    al_equal(opstr, "h.lt") ||
    al_equal(opstr, "h.le") ||
    al_equal(opstr, "h.gt") ||
    al_equal(opstr, "h.ge") ||
    al_equal(opstr, "h.eq") ||
    al_equal(opstr, "h.ne") ||
    al_equal(opstr, "h.equal"))) {
    const e1 = (
      ((ndsts === 1n) && al_truthy(xaAirVTypeIsP(d0ty, "b1")))
        ? errs
        : xaAirVPushErr(errs, fnName, blkName, src, (opstr + " must produce b1"))
    );
    const vargs = (
      (al_equal(opstr, "h.is") && pairp(args) && al_eq(xaAirVOpTag(head(args)), sym("imm-kind")))
        ? tail(args)
        : args
    );
    return xaAirVCheckAllArgsType(vargs, "val", valtbl, fnName, blkName, src, opstr, e1);
  } else if (al_equal(opstr, "h.const")) {
    const e1 = (
      ((ndsts === 1n) && al_truthy(xaAirVTypeIsP(d0ty, "val")))
        ? errs
        : xaAirVPushErr(errs, fnName, blkName, src, "h.const must produce 1 val dst")
    );
    const a0 = (pairp(args) ? head(args) : null);
    if (((privP === null) && al_eq(xaAirVOpTag(a0), sym("imm-data")))) {
      const dk = xaSbGetVal(xaAirVOpArg1(a0), dataMap);
      if ((al_truthy(xaAirVDataKindValP(dk)) || al_equal(dk, "f64"))) {
        return e1;
      } else {
        return xaAirVPushErr(e1, fnName, blkName, src, ("h.const cannot load non-val data kind " + al_str(dk)));
      }
    } else {
      return e1;
    }
  } else if ((al_equal(opstr, "h.check") ||
    al_equal(opstr, "h.add") ||
    al_equal(opstr, "h.sub") ||
    al_equal(opstr, "h.mul") ||
    al_equal(opstr, "h.div") ||
    al_equal(opstr, "h.mod") ||
    al_equal(opstr, "h.fx.add") ||
    al_equal(opstr, "h.fx.sub") ||
    al_equal(opstr, "h.fx.mul") ||
    al_equal(opstr, "h.fx.div") ||
    al_equal(opstr, "h.fx.mod") ||
    al_equal(opstr, "h.fx.and") ||
    al_equal(opstr, "h.fx.or") ||
    al_equal(opstr, "h.fx.xor") ||
    al_equal(opstr, "h.fx.shl") ||
    al_equal(opstr, "h.fx.shr") ||
    al_equal(opstr, "h.cons") ||
    al_equal(opstr, "h.car") ||
    al_equal(opstr, "h.cdr") ||
    al_equal(opstr, "h.vec.new") ||
    al_equal(opstr, "h.vec.len") ||
    al_equal(opstr, "h.str.len") ||
    al_equal(opstr, "h.str.cat") ||
    al_equal(opstr, "h.map.get") ||
    al_equal(opstr, "h.map.put") ||
    al_equal(opstr, "h.map.put.reuse") ||
    al_equal(opstr, "h.rev.reuse"))) {
    const e1 = (
      ((ndsts === 1n) && al_truthy(xaAirVTypeIsP(d0ty, "val")))
        ? errs
        : xaAirVPushErr(errs, fnName, blkName, src, (opstr + " must produce 1 val dst"))
    );
    const vargs = (
      (al_equal(opstr, "h.check") && pairp(args) && al_eq(xaAirVOpTag(head(args)), sym("imm-kind")))
        ? tail(args)
        : args
    );
    return xaAirVCheckAllArgsType(vargs, "val", valtbl, fnName, blkName, src, opstr, e1);
  } else if ((al_equal(opstr, "h.vec.ref") ||
    al_equal(opstr, "h.vec.set") ||
    al_equal(opstr, "h.vec.set.reuse") ||
    al_equal(opstr, "h.str.byte"))) {
    const e1 = (
      ((ndsts === 1n) && al_truthy(xaAirVTypeIsP(d0ty, "val")))
        ? errs
        : xaAirVPushErr(errs, fnName, blkName, src, (opstr + " must produce 1 val dst"))
    );
    const a0ty = (pairp(args) ? xaAirVOpType(nth(0n, args), valtbl) : null);
    const a1ty = ((pairp(args) && pairp(tail(args))) ? xaAirVOpType(nth(1n, args), valtbl) : null);
    const e2 = (
      ((!(a0ty === null)) && al_truthy(xaAirVTypeIsP(a0ty, "val")))
        ? e1
        : xaAirVPushErr(e1, fnName, blkName, src, (opstr + " arg0 must be val"))
    );
    const e3 = (
      ((!(a1ty === null)) &&
        (al_truthy(xaAirVTypeIsP(a1ty, "val")) || al_truthy(xaAirVTypeIsP(a1ty, "i64"))))
        ? e2
        : xaAirVPushErr(e2, fnName, blkName, src, (opstr + " index must be val or i64"))
    );
    if ((al_equal(opstr, "h.vec.set") || al_equal(opstr, "h.vec.set.reuse"))) {
      const a2ty = ((pairp(args) && pairp(tail(tail(args)))) ? xaAirVOpType(nth(2n, args), valtbl) : null);
      if (((!(a2ty === null)) && al_truthy(xaAirVTypeIsP(a2ty, "val")))) {
        return e3;
      } else {
        return xaAirVPushErr(e3, fnName, blkName, src, (opstr + " elem must be val"));
      }
    } else {
      return e3;
    }
  } else if (al_equal(opstr, "h.arena.exit")) {
    const e1 = (
      (ndsts === xaListLen(args))
        ? errs
        : xaAirVPushErr(errs, fnName, blkName, src, "h.arena.exit dst count must equal arg count")
    );
    return xaAirVCheckAllArgsType(args, "val", valtbl, fnName, blkName, src, opstr, e1);
  } else if (al_equal(opstr, "v.load")) {
    const hasTy = (pairp(args) && al_eq(xaAirVOpTag(head(args)), sym("imm-type")));
    const mty = (al_truthy(hasTy) ? xaAirVOpArg1(head(args)) : null);
    const rem = (al_truthy(hasTy) ? tail(args) : args);
    const bty = (pairp(rem) ? xaAirVOpType(nth(0n, rem), valtbl) : null);
    const oty = ((pairp(rem) && pairp(tail(rem))) ? xaAirVOpType(nth(1n, rem), valtbl) : null);
    const e1 = (
      ((ndsts === 1n) && al_truthy(xaAirVVecTypeP(d0ty)))
        ? errs
        : xaAirVPushErr(errs, fnName, blkName, src, "v.load must produce vec dst")
    );
    const e2 = (
      ((mty === null) || (d0ty === null) || al_truthy(xaAirTypeEqP(d0ty, mty)))
        ? e1
        : xaAirVPushErr(e1, fnName, blkName, src, "v.load dst mismatches imm-type")
    );
    const e3 = (
      ((!(bty === null)) &&
        (al_truthy(xaAirVTypeIsP(bty, "val")) || al_truthy(xaAirVTypeIsP(bty, "ptr"))))
        ? e2
        : xaAirVPushErr(e2, fnName, blkName, src, "v.load base must be val or ptr")
    );
    if (((!(oty === null)) && al_truthy(xaAirVTypeIsP(oty, "i64")))) {
      return e3;
    } else {
      return xaAirVPushErr(e3, fnName, blkName, src, "v.load offset must be i64");
    }
  } else if (al_equal(opstr, "v.store")) {
    const hasTy = (pairp(args) && al_eq(xaAirVOpTag(head(args)), sym("imm-type")));
    const mty = (al_truthy(hasTy) ? xaAirVOpArg1(head(args)) : null);
    const rem = (al_truthy(hasTy) ? tail(args) : args);
    const bty = (pairp(rem) ? xaAirVOpType(nth(0n, rem), valtbl) : null);
    const oty = ((pairp(rem) && pairp(tail(rem))) ? xaAirVOpType(nth(1n, rem), valtbl) : null);
    const vty = ((pairp(rem) && pairp(tail(tail(rem)))) ? xaAirVOpType(nth(2n, rem), valtbl) : null);
    const e1 = ((ndsts === 0n) ? errs : xaAirVPushErr(errs, fnName, blkName, src, "v.store cannot have dsts"));
    const e2 = (
      ((!(bty === null)) &&
        (al_truthy(xaAirVTypeIsP(bty, "val")) || al_truthy(xaAirVTypeIsP(bty, "ptr"))))
        ? e1
        : xaAirVPushErr(e1, fnName, blkName, src, "v.store base must be val or ptr")
    );
    const e3 = (
      ((!(oty === null)) && al_truthy(xaAirVTypeIsP(oty, "i64")))
        ? e2
        : xaAirVPushErr(e2, fnName, blkName, src, "v.store offset must be i64")
    );
    if ((al_truthy(xaAirVVecTypeP(vty)) && ((mty === null) || al_truthy(xaAirTypeEqP(vty, mty))))) {
      return e3;
    } else {
      return xaAirVPushErr(e3, fnName, blkName, src, "v.store value must be vec matching imm-type");
    }
  } else if ((al_equal(opstr, "v.add") ||
    al_equal(opstr, "v.mul") ||
    al_equal(opstr, "v.fma") ||
    al_equal(opstr, "v.cmpeq") ||
    al_equal(opstr, "v.or"))) {
    const e1 = (
      ((ndsts === 1n) && al_truthy(xaAirVVecTypeP(d0ty)))
        ? errs
        : xaAirVPushErr(errs, fnName, blkName, src, (opstr + " must produce vec dst"))
    );
    return xaAirVCheckAllArgsType(args, d0ty, valtbl, fnName, blkName, src, opstr, e1);
  } else if (al_equal(opstr, "v.broadcast")) {
    const hasTy = (pairp(args) && al_eq(xaAirVOpTag(head(args)), sym("imm-type")));
    const srcOp = (al_truthy(hasTy) ? (pairp(tail(args)) ? nth(1n, args) : null) : head(args));
    const sty = xaAirVOpType(srcOp, valtbl);
    const ety = (al_truthy(xaAirVVecTypeP(d0ty)) ? nth(1n, d0ty) : null);
    const e1 = (
      ((ndsts === 1n) && al_truthy(xaAirVVecTypeP(d0ty)))
        ? errs
        : xaAirVPushErr(errs, fnName, blkName, src, "v.broadcast must produce vec dst")
    );
    if (((!(ety === null)) &&
      (!(sty === null)) &&
      (al_truthy(xaAirTypeEqP(sty, ety)) ||
        (al_truthy(xaAirVTypeIsP(sty, "i64")) &&
          (al_equal(ety, "i8") || al_equal(ety, "i16") || al_equal(ety, "i32"))) ||
        (al_equal(ety, "f32") && al_eq(xaAirVOpTag(srcOp), sym("imm-f")))))) {
      return e1;
    } else {
      return xaAirVPushErr(e1, fnName, blkName, src, "v.broadcast arg must match vec element type");
    }
  } else if (al_equal(opstr, "v.widen")) {
    const hasTy = (pairp(args) && al_eq(xaAirVOpTag(head(args)), sym("imm-type")));
    const mty = (al_truthy(hasTy) ? xaAirVOpArg1(head(args)) : null);
    const rem = (al_truthy(hasTy) ? tail(args) : args);
    const srcOp = (pairp(rem) ? head(rem) : null);
    const sty = xaAirVOpType(srcOp, valtbl);
    const pairOk = (
      al_truthy(xaAirVVecTypeP(sty))
        ? (
          al_truthy(xaAirVVecTypeP(d0ty))
            ? (
              (
                (al_equal(nth(1n, sty), "f32") && al_equal(nth(1n, d0ty), "f64")) ||
                (al_equal(nth(1n, sty), "i32") && al_equal(nth(1n, d0ty), "i64"))
              ) &&
              al_bool((nth(2n, sty) >= nth(2n, d0ty)))
            )
            : null
        )
        : null
    );
    const e0 = (
      (pairp(rem) && (tail(rem) === null))
        ? errs
        : xaAirVPushErr(errs, fnName, blkName, src, "v.widen expects exactly 1 vector operand")
    );
    const e1 = (
      (ndsts === 1n)
        ? e0
        : xaAirVPushErr(e0, fnName, blkName, src, "v.widen must produce one vec dst")
    );
    const e2 = (
      ((mty === null) || (d0ty === null) || al_truthy(xaAirTypeEqP(d0ty, mty)))
        ? e1
        : xaAirVPushErr(e1, fnName, blkName, src, "v.widen dst mismatches imm-type")
    );
    if (al_truthy(pairOk)) {
      return e2;
    } else {
      return xaAirVPushErr(e2, fnName, blkName, src, "v.widen needs (vec f32 M)->(vec f64 N) or (vec i32 M)->(vec i64 N), M >= N");
    }
  } else if (al_equal(opstr, "v.extract")) {
    const hasTy = (pairp(args) && al_eq(xaAirVOpTag(head(args)), sym("imm-type")));
    const mty = (al_truthy(hasTy) ? xaAirVOpArg1(head(args)) : null);
    const rem = (al_truthy(hasTy) ? tail(args) : args);
    const srcOp = (pairp(rem) ? head(rem) : null);
    const kOp = ((pairp(rem) && pairp(tail(rem))) ? nth(1n, rem) : null);
    const sty = xaAirVOpType(srcOp, valtbl);
    const k = (((!(kOp === null)) && al_eq(xaAirVOpTag(kOp), sym("imm-i"))) ? xaAirVOpArg1(kOp) : -1n);
    const e0 = (
      (al_truthy(hasTy) && (ndsts === 1n) && (!(d0ty === null)) && al_truthy(xaAirTypeEqP(d0ty, mty)))
        ? errs
        : xaAirVPushErr(errs, fnName, blkName, src, "v.extract needs one dst of its imm-type")
    );
    const e1 = (
      (pairp(rem) && pairp(tail(rem)) && (tail(tail(rem)) === null) && (k >= 0n))
        ? e0
        : xaAirVPushErr(e0, fnName, blkName, src, "v.extract expects a vector and an immediate index")
    );
    if ((!al_truthy(xaAirVVecTypeP(sty)))) {
      return xaAirVPushErr(e1, fnName, blkName, src, "v.extract arg must be vec");
    } else if (al_truthy(xaAirVVecTypeP(d0ty))) {
      if ((al_equal(nth(1n, d0ty), nth(1n, sty)) &&
        (al_wrap((nth(2n, d0ty) * al_wrap((k + 1n)))) <= nth(2n, sty)) &&
        al_truthy(xaAirVExtractPartBytesOkP(d0ty)))) {
        return e1;
      } else {
        return xaAirVPushErr(e1, fnName, blkName, src, "v.extract sub-vector out of range, element mismatch, or not 4, 8 or 16 bytes");
      }
    } else if (((!(d0ty === null)) && al_truthy(xaAirTypeEqP(d0ty, nth(1n, sty))) && (k < nth(2n, sty)))) {
      return e1;
    } else {
      return xaAirVPushErr(e1, fnName, blkName, src, "v.extract lane out of range or element mismatch");
    }
  } else if (al_equal(opstr, "v.zeroupper")) {
    if (((ndsts === 0n) && (args === null))) {
      return errs;
    } else {
      return xaAirVPushErr(errs, fnName, blkName, src, "v.zeroupper takes no operands and no dsts");
    }
  } else if (al_equal(opstr, "v.movemask")) {
    const hasTy = (pairp(args) && al_eq(xaAirVOpTag(head(args)), sym("imm-type")));
    const mty = (al_truthy(hasTy) ? xaAirVOpArg1(head(args)) : null);
    const rem = (al_truthy(hasTy) ? tail(args) : args);
    const srcOp = (pairp(rem) ? head(rem) : null);
    const sty = xaAirVOpType(srcOp, valtbl);
    const e0 = (
      (pairp(rem) && (tail(rem) === null))
        ? errs
        : xaAirVPushErr(errs, fnName, blkName, src, "v.movemask expects exactly 1 vector operand")
    );
    const e1 = (
      ((ndsts === 1n) && al_truthy(xaAirVTypeIsP(d0ty, "i64")))
        ? e0
        : xaAirVPushErr(e0, fnName, blkName, src, "v.movemask must produce i64 dst")
    );
    const e2 = (
      ((mty === null) || (sty === null) || al_truthy(xaAirTypeEqP(sty, mty)))
        ? e1
        : xaAirVPushErr(e1, fnName, blkName, src, "v.movemask arg mismatches imm-type")
    );
    if (al_truthy(xaAirVVecTypeP(sty))) {
      return e2;
    } else {
      return xaAirVPushErr(e2, fnName, blkName, src, "v.movemask arg must be vec");
    }
  } else if (al_equal(opstr, "v.reduce")) {
    const hasRop = (pairp(args) && al_eq(xaAirVOpTag(head(args)), sym("imm-sym")));
    const rop = (al_truthy(hasRop) ? stringDowncase(xaAirVOpArg1(head(args))) : "add");
    const rem0 = (al_truthy(hasRop) ? tail(args) : args);
    const hasTy = (pairp(rem0) && al_eq(xaAirVOpTag(head(rem0)), sym("imm-type")));
    const mty = (al_truthy(hasTy) ? xaAirVOpArg1(head(rem0)) : null);
    const rem = (al_truthy(hasTy) ? tail(rem0) : rem0);
    const srcOp = (pairp(rem) ? head(rem) : null);
    const sty = xaAirVOpType(srcOp, valtbl);
    const e0 = (
      (pairp(rem) && (tail(rem) === null))
        ? errs
        : xaAirVPushErr(errs, fnName, blkName, src, "v.reduce expects exactly 1 vector operand")
    );
    const e1 = (
      ((mty === null) || (sty === null) || al_truthy(xaAirTypeEqP(sty, mty)))
        ? e0
        : xaAirVPushErr(e0, fnName, blkName, src, "v.reduce arg mismatches imm-type")
    );
    const ety = (al_truthy(xaAirVVecTypeP(sty)) ? nth(1n, sty) : null);
    const ropOk = ((al_equal(rop, "add") || al_equal(rop, "mul") || al_equal(rop, "min") || al_equal(rop, "max")) ? true : ((al_equal(rop, "and") || al_equal(rop, "or") || al_equal(rop, "xor")) ? al_bool((!al_truthy(xaAirVFloatTypeP(ety)))) : null));
    const e2 = (
      ((ety === null) || al_truthy(ropOk))
        ? e1
        : xaAirVPushErr(e1, fnName, blkName, src, xaCat4("v.reduce invalid reduction op ", rop, " for element type ", al_str(ety)))
    );
    if (((ndsts === 1n) && al_truthy(xaAirVVecTypeP(sty)) && al_truthy(xaAirTypeEqP(d0ty, ety)))) {
      return e2;
    } else {
      return xaAirVPushErr(e2, fnName, blkName, src, "v.reduce dst must match vec element type");
    }
  } else if (al_equal(opstr, "l.clo.self")) {
    if (((ndsts === 1n) && al_truthy(xaAirVTypeIsP(d0ty, "val")))) {
      return errs;
    } else {
      return xaAirVPushErr(errs, fnName, blkName, src, "l.clo.self must produce 1 val dst");
    }
  } else if (al_equal(opstr, "l.ptr.to.i64")) {
    const pty = (pairp(args) ? xaAirVOpType(nth(0n, args), valtbl) : null);
    const e1 = (
      ((ndsts === 1n) && al_truthy(xaAirVTypeIsP(d0ty, "i64")))
        ? errs
        : xaAirVPushErr(errs, fnName, blkName, src, "l.ptr.to.i64 must produce 1 i64 dst")
    );
    if (((!(pty === null)) && al_truthy(xaAirVTypeIsP(pty, "ptr")))) {
      return e1;
    } else {
      return xaAirVPushErr(e1, fnName, blkName, src, "l.ptr.to.i64 arg0 must have type ptr");
    }
  } else if (al_equal(opstr, "l.i64.to.ptr")) {
    const ity = (pairp(args) ? xaAirVOpType(nth(0n, args), valtbl) : null);
    const e1 = (
      ((ndsts === 1n) && al_truthy(xaAirVTypeIsP(d0ty, "ptr")))
        ? errs
        : xaAirVPushErr(errs, fnName, blkName, src, "l.i64.to.ptr must produce 1 ptr dst")
    );
    if (((!(ity === null)) && al_truthy(xaAirVTypeIsP(ity, "i64")))) {
      return e1;
    } else {
      return xaAirVPushErr(e1, fnName, blkName, src, "l.i64.to.ptr arg0 must have type i64");
    }
  } else if (al_equal(opstr, "l.ptr.add")) {
    const pty = (pairp(args) ? xaAirVOpType(nth(0n, args), valtbl) : null);
    const ity = ((pairp(args) && pairp(tail(args))) ? xaAirVOpType(nth(1n, args), valtbl) : null);
    const e1 = (
      ((ndsts === 1n) && al_truthy(xaAirVTypeIsP(d0ty, "ptr")))
        ? errs
        : xaAirVPushErr(errs, fnName, blkName, src, "l.ptr.add must produce 1 ptr dst")
    );
    const e2 = (
      ((!(pty === null)) && al_truthy(xaAirVTypeIsP(pty, "ptr")))
        ? e1
        : xaAirVPushErr(e1, fnName, blkName, src, "l.ptr.add arg0 must have type ptr")
    );
    if (((!(ity === null)) && al_truthy(xaAirVTypeIsP(ity, "i64")))) {
      return e2;
    } else {
      return xaAirVPushErr(e2, fnName, blkName, src, "l.ptr.add arg1 must have type i64");
    }
  } else if (al_equal(opstr, "l.val.from.i64")) {
    const wty = (pairp(args) ? xaAirVOpType(nth(0n, args), valtbl) : null);
    const e1 = (
      ((ndsts === 1n) && al_truthy(xaAirVTypeIsP(d0ty, "val")))
        ? errs
        : xaAirVPushErr(errs, fnName, blkName, src, "l.val.from.i64 must produce 1 val dst")
    );
    if (((!(wty === null)) && al_truthy(xaAirVTypeIsP(wty, "i64")))) {
      return e1;
    } else {
      return xaAirVPushErr(e1, fnName, blkName, src, "l.val.from.i64 arg0 must have type i64");
    }
  } else if ((al_equal(opstr, "l.hp.get") || al_equal(opstr, "l.hl.get") || al_equal(opstr, "l.fp.get"))) {
    if (((ndsts === 1n) && al_truthy(xaAirVTypeIsP(d0ty, "i64")))) {
      return errs;
    } else {
      return xaAirVPushErr(errs, fnName, blkName, src, (opstr + " must produce 1 i64 dst"));
    }
  } else if ((al_equal(opstr, "l.hp.set") || al_equal(opstr, "l.hl.set"))) {
    const ity = (pairp(args) ? xaAirVOpType(nth(0n, args), valtbl) : null);
    const e1 = (
      (ndsts === 0n)
        ? errs
        : xaAirVPushErr(errs, fnName, blkName, src, (opstr + " cannot have dsts"))
    );
    if (((!(ity === null)) && al_truthy(xaAirVTypeIsP(ity, "i64")))) {
      return e1;
    } else {
      return xaAirVPushErr(e1, fnName, blkName, src, (opstr + " arg0 must have type i64"));
    }
  } else if (al_equal(opstr, "l.sym.addr")) {
    const a0 = (pairp(args) ? nth(0n, args) : null);
    const e1 = (
      ((ndsts === 1n) && al_truthy(xaAirVTypeIsP(d0ty, "i64")))
        ? errs
        : xaAirVPushErr(errs, fnName, blkName, src, "l.sym.addr must produce 1 i64 dst")
    );
    if (al_eq(xaAirVOpTag(a0), sym("imm-sym"))) {
      return e1;
    } else {
      return xaAirVPushErr(e1, fnName, blkName, src, "l.sym.addr arg0 must be (sym LABEL)");
    }
  } else if (al_equal(opstr, "l.alloca")) {
    const a0 = (pairp(args) ? nth(0n, args) : null);
    const e1 = (
      ((ndsts === 1n) && al_truthy(xaAirVTypeIsP(d0ty, "ptr")))
        ? errs
        : xaAirVPushErr(errs, fnName, blkName, src, "l.alloca must produce 1 ptr dst")
    );
    if (al_eq(xaAirVOpTag(a0), sym("imm-i"))) {
      const n = xaAirVOpArg1(a0);
      if ((numberp(n) && (!f64p(n)) && (n >= 1n) && (n <= 65536n))) {
        return e1;
      } else {
        return xaAirVPushErr(e1, fnName, blkName, src, ("l.alloca size must be in 1..65536, got " + al_str(n)));
      }
    } else {
      return xaAirVPushErr(e1, fnName, blkName, src, "l.alloca arg0 must be (i N) in 1..65536");
    }
  } else if (al_equal(opstr, "l.icache.flush")) {
    const t0 = (pairp(args) ? xaAirVOpType(nth(0n, args), valtbl) : null);
    const t1 = ((pairp(args) && pairp(tail(args))) ? xaAirVOpType(nth(1n, args), valtbl) : null);
    const e1 = (
      (ndsts === 0n)
        ? errs
        : xaAirVPushErr(errs, fnName, blkName, src, "l.icache.flush cannot have dsts")
    );
    const e2 = (
      ((!(t0 === null)) && al_truthy(xaAirVTypeIsP(t0, "i64")))
        ? e1
        : xaAirVPushErr(e1, fnName, blkName, src, "l.icache.flush arg0 must have type i64")
    );
    if (((!(t1 === null)) && al_truthy(xaAirVTypeIsP(t1, "i64")))) {
      return e2;
    } else {
      return xaAirVPushErr(e2, fnName, blkName, src, "l.icache.flush arg1 must have type i64");
    }
  } else if (al_equal(opstr, "l.sys")) {
    const a0 = (pairp(args) ? nth(0n, args) : null);
    const e1 = (
      ((ndsts === 1n) && al_truthy(xaAirVTypeIsP(d0ty, "i64")))
        ? errs
        : xaAirVPushErr(errs, fnName, blkName, src, "l.sys must produce 1 i64 dst")
    );
    const e2 = ((!(al_eq(xaAirVOpTag(a0), sym("imm-sym")))) ? xaAirVPushErr(e1, fnName, blkName, src, "l.sys arg0 must be syscall symbol") : ((!al_truthy(xaAirVKnownSysP(al_str(xaAirVOpArg1(a0))))) ? xaAirVPushErr(e1, fnName, blkName, src, ("Unknown syscall name in l.sys: " + al_str(xaAirVOpArg1(a0)))) : e1));
    if (pairp(args)) {
      return xaAirVCheckAllArgsI64OrPtr(tail(args), valtbl, fnName, blkName, src, opstr, e2);
    } else {
      return e2;
    }
  } else if (al_equal(opstr, "l.memcpy")) {
    const dstOp = (pairp(args) ? nth(0n, args) : null);
    const srcOp = ((pairp(args) && pairp(tail(args))) ? nth(1n, args) : null);
    const dty = xaAirVOpType(dstOp, valtbl);
    const sty = xaAirVOpType(srcOp, valtbl);
    const nty = ((pairp(args) && pairp(tail(tail(args)))) ? xaAirVOpType(nth(2n, args), valtbl) : null);
    const e1 = ((ndsts === 0n) ? errs : xaAirVPushErr(errs, fnName, blkName, src, "l.memcpy cannot have dsts"));
    const e2 = (
      ((!(dty === null)) && al_truthy(xaAirVTypeIsP(dty, "ptr")))
        ? e1
        : xaAirVPushErr(e1, fnName, blkName, src, "l.memcpy dst must be ptr")
    );
    const e2b = (
      al_truthy(xaAirVOpImmutableP(dstOp, valtbl, blocks))
        ? xaAirVPushErr(e2, fnName, blkName, src, "l.memcpy dst cannot be immutable or constant")
        : e2
    );
    const e3 = (
      ((!(sty === null)) && al_truthy(xaAirVTypeIsP(sty, "ptr")))
        ? e2b
        : xaAirVPushErr(e2b, fnName, blkName, src, "l.memcpy src must be ptr")
    );
    if (((!(nty === null)) && al_truthy(xaAirVTypeIsP(nty, "i64")))) {
      return e3;
    } else {
      return xaAirVPushErr(e3, fnName, blkName, src, "l.memcpy size must be i64");
    }
  } else if (al_equal(opstr, "l.memset")) {
    const dstOp = (pairp(args) ? nth(0n, args) : null);
    const dty = xaAirVOpType(dstOp, valtbl);
    const bty = ((pairp(args) && pairp(tail(args))) ? xaAirVOpType(nth(1n, args), valtbl) : null);
    const nty = ((pairp(args) && pairp(tail(tail(args)))) ? xaAirVOpType(nth(2n, args), valtbl) : null);
    const e1 = ((ndsts === 0n) ? errs : xaAirVPushErr(errs, fnName, blkName, src, "l.memset cannot have dsts"));
    const e2 = (
      ((!(dty === null)) && al_truthy(xaAirVTypeIsP(dty, "ptr")))
        ? e1
        : xaAirVPushErr(e1, fnName, blkName, src, "l.memset dst must be ptr")
    );
    const e2b = (
      al_truthy(xaAirVOpImmutableP(dstOp, valtbl, blocks))
        ? xaAirVPushErr(e2, fnName, blkName, src, "l.memset dst cannot be immutable or constant")
        : e2
    );
    const e3 = (
      ((!(bty === null)) &&
        (al_truthy(xaAirVTypeIsP(bty, "i64")) || al_truthy(xaAirVTypeIsP(bty, "i8"))))
        ? e2b
        : xaAirVPushErr(e2b, fnName, blkName, src, "l.memset byte must be i64 or i8")
    );
    if (((!(nty === null)) && al_truthy(xaAirVTypeIsP(nty, "i64")))) {
      return e3;
    } else {
      return xaAirVPushErr(e3, fnName, blkName, src, "l.memset size must be i64");
    }
  } else if (al_truthy(xaAirVAnyCallOpP(opstr))) {
    if ((al_equal(opstr, "call.ext") || al_equal(opstr, "call.ext.raw"))) {
      return xaAirVCheckInstTypesCallExtHook(opstr, args, dsts, valtbl, fnName, blkName, src, errs);
    } else {
      const mvc = xaAirVCountMvDsts(dsts, 0n, 0n);
      const e0 = xaAirVCheckMvCounts(head(mvc), tail(mvc), (opstr + " result"), fnName, blkName, src, errs);
      const xargs = (al_equal(opstr, "call.rt") ? (
        (al_equal(xaAirVCalleeName(args), "rt_b_funcall") && pairp(args) && pairp(tail(args)))
          ? tail(tail(args))
          : null
      ) : (pairp(args) ? tail(args) : null));
      const exqw = ((xargs === null) ? 0n : xaAirVExtraQwordsOps(xargs, valtbl, 0n, 0n, 0n));
      const e1 = xaAirVCheckExtraArgs(exqw, opstr, fnName, blkName, src, e0);
      if ((al_equal(opstr, "call") || al_equal(opstr, "call.u"))) {
        const cname = xaAirVCalleeName(args);
        const callee = ((cname === null) ? null : xaSbGetVal(cname, fnMap));
        if ((callee === null)) {
          return e1;
        } else {
          const e2 = xaAirVCheckCallSigArgs(tail(args), xaAirFnParams(callee), 0n, cname, valtbl, fnName, blkName, src, opstr, e1);
          return xaAirVCheckCallSigRets(dsts, xaAirFnRets(callee), 0n, cname, fnName, blkName, src, opstr, e2);
        }
      } else {
        return e1;
      }
    }
  } else {
    return errs;
  }
}

/** Validate that every argument of call.ext/call.ext.raw is a raw machine scalar (never val), and variadic tail args are promoted (i64/ptr/f64). */
export function xaAirVCheckExtArgs(cargs: unknown, idx: unknown, nfixed: unknown, valtbl: unknown, fnName: unknown, blkName: unknown, src: unknown, opstr: unknown, errs: unknown): unknown {
  if ((cargs === null)) {
    return errs;
  } else {
    const a = head(cargs);
    const aty = xaAirVOpType(a, valtbl);
    const rawOk = (
      (!(aty === null))
        ? al_or(
          xaAirVTypeIsP(aty, "i64"),
          () => al_or(
            xaAirVTypeIsP(aty, "ptr"),
            () => al_or(xaAirVTypeIsP(aty, "f64"), () => xaAirVTypeIsP(aty, "f32"))
          )
        )
        : null
    );
    const e1 = (
      al_truthy(rawOk)
        ? errs
        : xaAirVPushErr(errs, fnName, blkName, src, (opstr + " arg must be raw i64/ptr/f64/f32 (never val)"))
    );
    const e2 = (
      ((nfixed > 0n) && (idx >= nfixed) && (!(aty === null)) && al_truthy(xaAirVTypeIsP(aty, "f32")))
        ? xaAirVPushErr(e1, fnName, blkName, src, (opstr + " variadic arg must be promoted (i64/ptr/f64, not f32)"))
        : e1
    );
    return xaAirVCheckExtArgs(tail(cargs), al_wrap((idx + 1n)), nfixed, valtbl, fnName, blkName, src, opstr, e2);
  }
}

/** Validate call.ext / call.ext.raw metadata (sym name, non-negative i nfixed), raw args, and optional single raw return. */
export function xaAirVCheckExtCall(args: unknown, dsts: unknown, valtbl: unknown, fnName: unknown, blkName: unknown, src: unknown, opstr: unknown, errs: unknown): unknown {
  const a0 = (pairp(args) ? head(args) : null);
  const a1 = ((pairp(args) && pairp(tail(args))) ? nth(1n, args) : null);
  const e0 = (
    ((!(a0 === null)) && al_eq(xaAirVOpTag(a0), sym("imm-sym")))
      ? errs
      : xaAirVPushErr(errs, fnName, blkName, src, (opstr + " arg0 must be (sym C_NAME)"))
  );
  const nfOk = (
    al_bool((!(a1 === null))) &&
    (
      al_eq(xaAirVOpTag(a1), sym("imm-i")) &&
      (numberp(xaAirVOpArg1(a1)) && al_bool((xaAirVOpArg1(a1) >= 0n)))
    )
  );
  const nfixed = (al_truthy(nfOk) ? xaAirVOpArg1(a1) : 0n);
  const e1 = (
    al_truthy(nfOk)
      ? e0
      : xaAirVPushErr(e0, fnName, blkName, src, (opstr + " arg1 must be non-negative (i nfixed)"))
  );
  const e2 = ((pairp(dsts) && pairp(tail(dsts))) ? xaAirVPushErr(e1, fnName, blkName, src, (opstr + " supports at most 1 return value")) : (pairp(dsts) ? (() => {
    const rty = xaAirVDstType(head(dsts));
    if ((al_truthy(xaAirVTypeIsP(rty, "i64")) ||
      al_truthy(xaAirVTypeIsP(rty, "ptr")) ||
      al_truthy(xaAirVTypeIsP(rty, "f64")) ||
      al_truthy(xaAirVTypeIsP(rty, "f32")))) {
      return e1;
    } else {
      return xaAirVPushErr(e1, fnName, blkName, src, (opstr + " return must be raw i64/ptr/f64/f32 (never val)"));
    }
  })() : e1));
  const cargs = ((pairp(args) && pairp(tail(args))) ? tail(tail(args)) : null);
  return xaAirVCheckExtArgs(cargs, 0n, nfixed, valtbl, fnName, blkName, src, opstr, e2);
}

/** Verifies instruction operand/result types across arithmetic, memory, control, and call operations. */
export function xaAirVCheckInstTypesCallExtHook(opstr: unknown, args: unknown, dsts: unknown, valtbl: unknown, fnName: unknown, blkName: unknown, src: unknown, errs: unknown): unknown {
  if ((al_equal(opstr, "call.ext") || al_equal(opstr, "call.ext.raw"))) {
    return xaAirVCheckExtCall(args, dsts, valtbl, fnName, blkName, src, opstr, errs);
  } else {
    return errs;
  }
}

/** Verifies ret operand count and types against the function's return signature (honoring var-results). */
export function xaAirVCheckRetTypes(targs: unknown, rets: unknown, varResults: unknown, idx: unknown, fnName: unknown, blkName: unknown, src: unknown, valtbl: unknown, errs: unknown): unknown {
  if (((targs === null) && (al_truthy(varResults) || (rets === null)))) {
    return errs;
  } else if (((targs === null) || (rets === null))) {
    return xaAirVPushErr(errs, fnName, blkName, src, "Return operand count does not match function signature");
  } else {
    const aty = xaAirVOpType(head(targs), valtbl);
    const rty = head(rets);
    const e1 = (
      ((aty === null) ||
        (rty === null) ||
        (!al_truthy(xaAirTypeValidP(rty))) ||
        al_truthy(xaAirTypeEqP(aty, rty)))
        ? (
          ((aty === null) && (!(al_eq(xaAirVOpTag(head(targs)), sym("var")))))
            ? xaAirVPushErr(errs, fnName, blkName, src, xaCat4("Invalid ret operand #", al_str(idx), " for expected type ", formatSexp(rty)))
            : errs
        )
        : xaAirVPushErr(errs, fnName, blkName, src, xaCat4(
          "Return type mismatch at #",
          al_str(idx),
          ": expected ",
          xaCat3(formatSexp(rty), ", got ", formatSexp(aty))
        ))
    );
    return xaAirVCheckRetTypes(tail(targs), tail(rets), varResults, al_wrap((idx + 1n)), fnName, blkName, src, valtbl, e1);
  }
}

/** Verifies that a trap terminator supplies a recognized AIR runtime trap kind. */
export function xaAirVCheckTrapTerm(targs: unknown, fnName: unknown, blkName: unknown, src: unknown, errs: unknown): unknown {
  if ((targs === null)) {
    return xaAirVPushErr(errs, fnName, blkName, src, "trap terminator missing kind operand");
  } else {
    const a0 = head(targs);
    const tag = xaAirVOpTag(a0);
    const k = ((al_eq(tag, sym("imm-kind")) || al_eq(tag, sym("imm-sym")) || al_eq(tag, sym("imm-str"))) ? xaAirVOpArg1(a0) : ((stringp(a0) || symbolp(a0)) ? al_str(a0) : null));
    if (((k === null) || (xaAirTrapValidP(k) === null))) {
      return xaAirVPushErr(errs, fnName, blkName, src, ("Invalid trap kind " + formatSexp(a0)));
    } else {
      return errs;
    }
  }
}

/** Verifies that a switch terminator has unique arm keys and ends with a default blk-ref. */
export function xaAirVCheckSwitchArms(rest: unknown, seenKeys: unknown, fnName: unknown, blkName: unknown, src: unknown, errs: unknown): unknown {
  if ((rest === null)) {
    return xaAirVPushErr(errs, fnName, blkName, src, "switch missing default blk-ref");
  } else if ((tail(rest) === null)) {
    if (al_eq(xaAirVOpTag(head(rest)), sym("blk-ref"))) {
      return errs;
    } else {
      return xaAirVPushErr(errs, fnName, blkName, src, "switch final arg must be default blk-ref");
    }
  } else {
    const a = head(rest);
    if ((!(al_eq(xaAirVOpTag(a), sym("sw-arm"))))) {
      return xaAirVPushErr(errs, fnName, blkName, src, "switch arm must be sw-arm");
    } else {
      const k = xaAirVOpArg1(a);
      if (al_truthy(xaSbHasP(k, seenKeys))) {
        return xaAirVCheckSwitchArms(tail(rest), seenKeys, fnName, blkName, src, xaAirVPushErr(errs, fnName, blkName, src, ("Duplicate switch arm key " + formatSexp(k))));
      } else {
        return xaAirVCheckSwitchArms(tail(rest), xaSbPut(k, true, seenKeys), fnName, blkName, src, errs);
      }
    }
  }
}

/** Computes a feature bitmask (ptr, young, unique) over a parameter list to gate optional verifier passes. */
export function xaAirVParamsFeatMask(params: unknown, valtbl: unknown, mask: unknown): unknown {
  if ((params === null)) {
    return mask;
  } else {
    const p = head(params);
    const nm = xaAirVParamName(p);
    const ty = xaAirVParamType(p);
    const facts = xaAirVParamFacts(p);
    const vty = xaAirVValType(nm, valtbl);
    const vfacts = xaAirVValFacts(nm, valtbl);
    const b2 = ((al_truthy(xaAirVTypeIsP(ty, "ptr")) || al_truthy(xaAirVTypeIsP(vty, "ptr"))) ? 2n : 0n);
    const b4 = (
      (al_truthy(xaAirVHasFactP(facts, "young")) || al_truthy(xaAirVHasFactP(vfacts, "young")))
        ? 4n
        : 0n
    );
    const b16 = (
      (al_truthy(xaAirVHasFactP(facts, "unique")) || al_truthy(xaAirVHasFactP(vfacts, "unique")))
        ? 16n
        : 0n
    );
    return xaAirVParamsFeatMask(tail(params), valtbl, (mask | ((b2 | b4) | b16)));
  }
}

/** Validates block parameters for SSA uniqueness, valid types/facts, valtbl consistency, and entry unique bans. */
export function xaAirVRegCheckBlkParams(params: unknown, b: unknown, valtbl: unknown, seenDefs: unknown, fmask: unknown, fnName: unknown, blkName: unknown, errs: unknown): unknown {
  if ((params === null)) {
    return [seenDefs, errs, fmask];
  } else {
    const p = head(params);
    const nm = xaAirVParamName(p);
    const ty = xaAirVParamType(p);
    const facts = xaAirVParamFacts(p);
    const e0 = (
      (!(al_truthy(xaSbHasP(nm, seenDefs))))
        ? errs
        : xaAirVPushErr(errs, fnName, blkName, null, ("Duplicate SSA definition of " + al_str(nm)))
    );
    const ns = ((!(al_truthy(xaSbHasP(nm, seenDefs)))) ? xaSbPut(nm, [ty, b, -1n], seenDefs) : seenDefs);
    const e1 = (
      al_truthy(xaAirTypeValidP(ty))
        ? e0
        : xaAirVPushErr(e0, fnName, blkName, null, xaCat4("Invalid block param type on ", al_str(nm), ": ", formatSexp(ty)))
    );
    const e2 = xaAirVCheckFactsList(facts, fnName, blkName, null, ("block param " + al_str(nm)), e1);
    const ve = xaAirVValEntry(nm, valtbl);
    const e2u = (
      ((b === 0n) &&
        (al_truthy(xaAirVHasFactP(facts, "unique")) ||
          ((!(ve === null)) && al_truthy(xaAirVHasFactP(nth(2n, ve), "unique")))))
        ? xaAirVPushErr(e2, fnName, blkName, null, ("Entry block param " + (al_str(nm) + " cannot carry imported unique fact")))
        : e2
    );
    const e3 = ((ve === null) ? xaAirVPushErr(e2u, fnName, blkName, null, ("Block param missing from valtbl: " + al_str(nm))) : ((((!al_truthy(xaAirTypeValidP(ty))) ||
        (!(al_truthy(xaAirTypeValidP(nth(1n, ve))))) ||
        al_truthy(xaAirTypeEqP(ty, nth(1n, ve)))) &&
      (nth(3n, ve) === b) &&
      ((nth(4n, ve) < 0n) || al_equal(al_str(nth(5n, ve)), "param"))) ? e2u : xaAirVPushErr(e2u, fnName, blkName, null, ("valtbl metadata mismatch for block param " + al_str(nm)))));
    const b2 = (
      (al_truthy(xaAirVTypeIsP(ty, "ptr")) ||
        ((!(ve === null)) && al_truthy(xaAirVTypeIsP(nth(1n, ve), "ptr"))))
        ? 2n
        : 0n
    );
    const b4 = (
      (al_truthy(xaAirVHasFactP(facts, "young")) ||
        ((!(ve === null)) && al_truthy(xaAirVHasFactP(nth(2n, ve), "young"))))
        ? 4n
        : 0n
    );
    const b16 = (
      (al_truthy(xaAirVHasFactP(facts, "unique")) ||
        ((!(ve === null)) && al_truthy(xaAirVHasFactP(nth(2n, ve), "unique"))))
        ? 16n
        : 0n
    );
    const nmask = (fmask | ((b2 | b4) | b16));
    return xaAirVRegCheckBlkParams(tail(params), b, valtbl, ns, nmask, fnName, blkName, e3);
  }
}

/** Validates instruction destinations for SSA uniqueness, valid types, valtbl consistency, and feature flags. */
export function xaAirVRegCheckDsts(dsts: unknown, b: unknown, i: unknown, valtbl: unknown, seenDefs: unknown, fmask: unknown, fnName: unknown, blkName: unknown, src: unknown, errs: unknown): unknown {
  if ((dsts === null)) {
    return [seenDefs, errs, fmask];
  } else {
    const d = head(dsts);
    const nm = xaAirVDstName(d);
    const ty = xaAirVDstType(d);
    const e0 = (
      (!(al_truthy(xaSbHasP(nm, seenDefs))))
        ? errs
        : xaAirVPushErr(errs, fnName, blkName, src, ("Duplicate SSA definition of " + al_str(nm)))
    );
    const ns = ((!(al_truthy(xaSbHasP(nm, seenDefs)))) ? xaSbPut(nm, [ty, b, i], seenDefs) : seenDefs);
    const e1 = (
      al_truthy(xaAirTypeValidP(ty))
        ? e0
        : xaAirVPushErr(e0, fnName, blkName, src, xaCat4("Invalid dst type on ", al_str(nm), ": ", formatSexp(ty)))
    );
    const ve = xaAirVValEntry(nm, valtbl);
    const e2 = ((ve === null) ? xaAirVPushErr(e1, fnName, blkName, src, ("Dst variable missing from valtbl: " + al_str(nm))) : ((((!al_truthy(xaAirTypeValidP(ty))) ||
        (!(al_truthy(xaAirTypeValidP(nth(1n, ve))))) ||
        al_truthy(xaAirTypeEqP(ty, nth(1n, ve)))) &&
      (nth(3n, ve) === b) &&
      (nth(4n, ve) === i)) ? e1 : xaAirVPushErr(e1, fnName, blkName, src, ("valtbl metadata mismatch for dst " + al_str(nm)))));
    const b2 = (
      (al_truthy(xaAirVTypeIsP(ty, "ptr")) ||
        ((!(ve === null)) && al_truthy(xaAirVTypeIsP(nth(1n, ve), "ptr"))))
        ? 2n
        : 0n
    );
    const b4 = (((!(ve === null)) && al_truthy(xaAirVHasFactP(nth(2n, ve), "young"))) ? 4n : 0n);
    const b16 = (((!(ve === null)) && al_truthy(xaAirVHasFactP(nth(2n, ve), "unique"))) ? 16n : 0n);
    const nmask = (fmask | ((b2 | b4) | b16));
    return xaAirVRegCheckDsts(tail(dsts), b, i, valtbl, ns, nmask, fnName, blkName, src, e2);
  }
}

/** Rejects unique facts attached to destinations of h.const, h.refine, or imm-data operations. */
export function xaAirVCheckUniqueConstDsts(dsts: unknown, valtbl: unknown, fnName: unknown, blkName: unknown, src: unknown, errs: unknown): unknown {
  if ((dsts === null)) {
    return errs;
  } else {
    const nm = xaAirVDstName(head(dsts));
    const facts = xaAirVValFacts(nm, valtbl);
    if (al_truthy(xaAirVHasFactP(facts, "unique"))) {
      return xaAirVCheckUniqueConstDsts(tail(dsts), valtbl, fnName, blkName, src, xaAirVPushErr(errs, fnName, blkName, src, ("Illegal unique fact on constant/refined value " + al_str(nm))));
    } else {
      return xaAirVCheckUniqueConstDsts(tail(dsts), valtbl, fnName, blkName, src, errs);
    }
  }
}

/** Rejects unique facts attached to destinations of non-allocating instructions. */
export function xaAirVCheckUniqueNonallocDsts(dsts: unknown, opstr: unknown, valtbl: unknown, fnName: unknown, blkName: unknown, src: unknown, errs: unknown): unknown {
  if ((dsts === null)) {
    return errs;
  } else {
    const nm = xaAirVDstName(head(dsts));
    const facts = xaAirVValFacts(nm, valtbl);
    if (al_truthy(xaAirVHasFactP(facts, "unique"))) {
      return xaAirVCheckUniqueNonallocDsts(tail(dsts), opstr, valtbl, fnName, blkName, src, xaAirVPushErr(errs, fnName, blkName, src, xaCat4("Illegal unique fact on non-allocating op ", opstr, " value ", al_str(nm))));
    } else {
      return xaAirVCheckUniqueNonallocDsts(tail(dsts), opstr, valtbl, fnName, blkName, src, errs);
    }
  }
}

/** Walks a block's instructions checking op validity, arity, prefix pinning, unique, TC, offsets, atomics, and typing. */
export function xaAirVCheckInstsStruct(insts: unknown, i: unknown, n: unknown, b: unknown, seenNonRefine: unknown, blocks: unknown, blkidx: unknown, valtbl: unknown, dataMap: unknown, fnMap: unknown, seenDefs: unknown, fmask: unknown, fnName: unknown, blkName: unknown, privP: unknown, errs: unknown): unknown {
  if ((i >= n)) {
    return [seenDefs, errs, fmask];
  } else {
    const inst = xaAirVInstAt(insts, i);
    const op = xaAirInstOp(inst);
    const opstr = al_str(op);
    const args = xaAirInstArgs(inst);
    const dsts = xaAirInstDsts(inst);
    const facts = xaAirInstFacts(inst);
    const attrs = xaAirInstAttrs(inst);
    const src = xaAirInstSrc(inst);
    const info = xaAirOpInfo(op);
    const nargs = xaListLen(args);
    const e1 = (
      (info === null)
        ? xaAirVPushErr(errs, fnName, blkName, src, ("Unknown instruction op " + opstr))
        : (() => {
          const catstr = al_str(nth(1n, info));
          const minA = nth(2n, info);
          const maxA = nth(3n, info);
          const ea = (
            al_equal(catstr, "op")
              ? errs
              : xaAirVPushErr(errs, fnName, blkName, src, xaCat4("Expected op category \"op\" for ", opstr, ", got ", catstr))
          );
          const eb = (
            ((nargs >= minA) && ((maxA === null) || (maxA < 0n) || (nargs <= maxA)))
              ? ea
              : xaAirVPushErr(ea, fnName, blkName, src, xaCat5(
                "Arg count mismatch for ",
                opstr,
                ": got ",
                al_str(nargs),
                xaCat5(", expected [", al_str(minA), "..", al_str(maxA), "]")
              ))
          );
          return eb;
        })()
    );
    const flags = xaAirVOpFlags(info);
    const isRefine = (al_equal(opstr, "h.refine") || al_bool((!((flags & 4n) === 0n))));
    const e2 = (
      (al_truthy(isRefine) && al_truthy(seenNonRefine))
        ? xaAirVPushErr(e1, fnName, blkName, src, ("Pinned op " + opstr + " must appear only in the leading prefix of block"))
        : e1
    );
    const nextNonRefine = (al_truthy(isRefine) ? seenNonRefine : true);
    const dres = xaAirVRegCheckDsts(dsts, b, i, valtbl, seenDefs, fmask, fnName, blkName, src, e2);
    const ns = nth(0n, dres);
    const e3 = nth(1n, dres);
    const fmask1 = nth(2n, dres);
    const isCatchEnt = (al_bool((!((flags & 128n) === 0n))) || al_equal(opstr, "h.catch.enter"));
    const b32 = (al_truthy(isCatchEnt) ? 32n : 0n);
    const b64 = (((!((flags & 256n) === 0n)) || al_equal(opstr, "h.catch.exit")) ? 64n : 0n);
    const b1 = (
      ((!((flags & 96n) === 0n)) ||
        al_equal(opstr, "h.arena.enter") ||
        al_equal(opstr, "h.arena.exit"))
        ? 1n
        : 0n
    );
    const isPtrOp = (
      al_equal(opstr, "l.alloc") ||
      (al_equal(opstr, "l.alloc.fill") || (al_equal(opstr, "l.addr") || al_equal(opstr, "l.tag")))
    );
    const b2 = (al_truthy(isPtrOp) ? 2n : 0n);
    const b4 = (
      (al_truthy(isPtrOp) ||
        al_truthy(xaAirVWbOpP(opstr)) ||
        al_truthy(xaAirVHasFactP(facts, "young")) ||
        (al_equal(opstr, "h.refine") && al_truthy(xaAirVArgsHaveYoungFactP(args))))
        ? 4n
        : 0n
    );
    const b8 = (al_truthy(xaAirVConsumingOpP(opstr, flags, attrs)) ? 8n : 0n);
    const uniqueFactP = xaAirVHasFactP(facts, "unique");
    const b16 = (al_truthy(uniqueFactP) ? 16n : 0n);
    const nmask = (fmask1 | ((b1 | b2) | ((b4 | b8) | (b16 | (b32 | b64)))));
    const e4a = (
      (facts === null)
        ? e3
        : xaAirVCheckFactsList(facts, fnName, blkName, src, ("inst " + opstr), e3)
    );
    const e4 = (
      (xaAirVGetAttr(attrs, "ret-guard") === null)
        ? e4a
        : xaAirVPushErr(e4a, fnName, blkName, src, ("ret-guard attribute is only valid on tailcall terminators, not " + opstr))
    );
    const e5 = xaAirVCheckOpList(args, blocks, blkidx, valtbl, dataMap, fnName, blkName, src, isCatchEnt, e4);
    const e6 = ((al_equal(opstr, "h.const") ||
      al_equal(opstr, "h.refine") ||
      (al_truthy(xaAirVHasImmDataArgP(args)) &&
        (al_equal(opstr, "l.addr") || al_equal(opstr, "l.tag") || al_equal(opstr, "l.copy")))) ? (() => {
      const ea = xaAirVCheckUniqueConstDsts(dsts, valtbl, fnName, blkName, src, e5);
      if (al_truthy(uniqueFactP)) {
        return xaAirVPushErr(ea, fnName, blkName, src, ("Illegal unique fact on " + opstr));
      } else {
        return ea;
      }
    })() : ((!(al_truthy(xaAirVUniqueAllocInstP(opstr, args, attrs)))) ? (() => {
      const ea = xaAirVCheckUniqueNonallocDsts(dsts, opstr, valtbl, fnName, blkName, src, e5);
      if (al_truthy(uniqueFactP)) {
        return xaAirVPushErr(ea, fnName, blkName, src, ("Illegal unique fact on non-allocating op " + opstr));
      } else {
        return ea;
      }
    })() : e5));
    const __th_1 = (
      al_truthy(isCatchEnt)
        ? (
          ((nargs === 1n) && al_eq(xaAirVOpTag(head(args)), sym("blk-ref")))
            ? e6
            : xaAirVPushErr(e6, fnName, blkName, src, "h.catch.enter requires exactly 1 (blk HANDLER) argument")
        )
        : e6
    );
    const __th_2 = xaAirVCheckTcOp(opstr, args, dsts, valtbl, privP, fnName, blkName, src, __th_1);
    const __th_3 = xaAirVCheckPtrMem(opstr, args, dsts, valtbl, privP, fnName, blkName, src, __th_2);
    const __th_4 = xaAirVCheckConstOffset(opstr, args, valtbl, blocks, fnName, blkName, src, __th_3);
    const __th_5 = xaAirVCheckAtomic(opstr, flags, args, attrs, valtbl, blocks, fnName, blkName, src, __th_4);
    const __th_6 = xaAirVCheckInstTyping(inst, valtbl, blocks, dataMap, fnMap, privP, fnName, blkName, __th_5);
    return xaAirVCheckInstsStruct(insts, al_wrap((i + 1n)), n, b, nextNonRefine, blocks, blkidx, valtbl, dataMap, fnMap, ns, nmask, fnName, blkName, privP, __th_6);
  }
}

/** Returns true when every element of a return/parameter type list is tagged `val`. */
export function xaAirVAllValTypesP(ts: unknown): unknown {
  if ((ts === null)) {
    return true;
  } else if (al_truthy(xaAirVTypeIsP(head(ts), "val"))) {
    return xaAirVAllValTypesP(tail(ts));
  } else {
    return null;
  }
}

/** Validates a tailcall `(attr ret-guard <kind>)` descriptor against the supported runtime guard codes. */
export function xaAirVRetGuardKindValidP(k: unknown): unknown {
  return (
    stringp(k) &&
    (
      al_equal(k, "any") ||
      (
        al_equal(k, "fix") ||
        (
          al_equal(k, "f64") ||
          (
            al_equal(k, "string") ||
            (
              al_equal(k, "symbol") ||
              (
                al_equal(k, "pair") ||
                (
                  al_equal(k, "list") ||
                  (
                    al_equal(k, "vec") ||
                    (
                      al_equal(k, "map") ||
                      (
                        al_equal(k, "closure") ||
                        (
                          al_equal(k, "slice") ||
                          (
                            al_equal(k, "strbuf") ||
                            (
                              al_equal(k, "pid") ||
                              (
                                al_equal(k, "i64-vec") ||
                                (
                                  al_equal(k, "f64-vec") ||
                                  (
                                    al_equal(k, "f32-vec") ||
                                    (
                                      al_equal(k, "i32-vec") ||
                                      (
                                        al_equal(k, "u8-vec") ||
                                        (
                                          al_equal(k, "number") ||
                                          (
                                            al_equal(k, "bigint") ||
                                            (al_equal(k, "future") || (al_equal(k, "raw-f64-struct") || al_equal(k, "raw-i64-struct")))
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

/** Verifies that a `tailcall.rt` target with `(attr ret-guard ...)` returns tagged `val` results. */
export function xaAirVRtReturnsValP(cname: unknown, fnMap: unknown): unknown {
  const callee = ((cname === null) ? null : xaSbGetVal(cname, fnMap));
  if ((!(callee === null))) {
    return xaAirVAllValTypesP(xaAirFnRets(callee));
  } else if ((!stringp(cname))) {
    return null;
  } else if ((al_equal(cname, "rt_call_clo") || al_equal(cname, "rt_call_clo_vec"))) {
    return true;
  } else if (((al_len(cname) >= 5n) && al_equal(al_sub(cname, 0n, 5n), "rt_b_"))) {
    return true;
  } else {
    return null;
  }
}

/** Verifies a block's terminator opcode, arity, operands, ret/catch-ret ABI limits, br/switch/trap, and tailcall sigs. */
export function xaAirVCheckTermStruct(term: unknown, blocks: unknown, blkidx: unknown, valtbl: unknown, dataMap: unknown, fnMap: unknown, fnRets: unknown, fnName: unknown, blkName: unknown, errs: unknown): unknown {
  if ((term === null)) {
    return xaAirVPushErr(errs, fnName, blkName, null, "Block is missing a terminator");
  } else {
    const op = xaAirTermOp(term);
    const opstr = al_str(op);
    const args = xaAirTermArgs(term);
    const src = xaAirTermSrc(term);
    const info = xaAirOpInfo(op);
    const nargs = xaListLen(args);
    const e1 = (
      (info === null)
        ? xaAirVPushErr(errs, fnName, blkName, src, ("Unknown terminator op " + opstr))
        : (() => {
          const catstr = al_str(nth(1n, info));
          const minA = nth(2n, info);
          const maxA = nth(3n, info);
          const ea = (
            al_equal(catstr, "term")
              ? errs
              : xaAirVPushErr(errs, fnName, blkName, src, xaCat4("Expected term category \"term\" for ", opstr, ", got ", catstr))
          );
          const eb = (
            ((nargs >= minA) && ((maxA === null) || (maxA < 0n) || (nargs <= maxA)))
              ? ea
              : xaAirVPushErr(ea, fnName, blkName, src, xaCat5(
                "Terminator arg count mismatch for ",
                opstr,
                ": got ",
                al_str(nargs),
                xaCat5(", expected [", al_str(minA), "..", al_str(maxA), "]")
              ))
          );
          return eb;
        })()
    );
    const e2a = xaAirVCheckOpList(args, blocks, blkidx, valtbl, dataMap, fnName, blkName, src, null, e1);
    const e2 = (
      ((!al_truthy(xaAirVTailcallOpP(opstr))) &&
        (!(xaAirVGetAttr(xaAirTermAttrs(term), "ret-guard") === null)))
        ? xaAirVPushErr(e2a, fnName, blkName, src, ("ret-guard attribute is only valid on tailcall terminators, not " + opstr))
        : e2a
    );
    const e3 = (al_equal(opstr, "ret") ? (() => {
      const mvc = xaAirVCountMvOps(args, valtbl, 0n, 0n);
      const ea = xaAirVCheckMvCounts(head(mvc), tail(mvc), "ret", fnName, blkName, src, e2);
      return xaAirVCheckRetTypes(args, fnRets, xaAirVHasAttrP(xaAirFnAttrs(xaSbGetVal(fnName, fnMap)), "var-results"), 0n, fnName, blkName, src, valtbl, ea);
    })() : (al_equal(opstr, "h.catch-ret") ? (() => {
      const mvc = xaAirVCountMvOps(args, valtbl, 0n, 0n);
      const ea = xaAirVCheckMvCounts(head(mvc), 0n, "h.catch-ret", fnName, blkName, src, e2);
      if ((tail(mvc) > 0n)) {
        return xaAirVPushErr(ea, fnName, blkName, src, "h.catch-ret does not support FP/SIMD operands");
      } else {
        return ea;
      }
    })() : (al_equal(opstr, "jump") ? (
      ((nargs === 1n) && al_eq(xaAirVOpTag(head(args)), sym("blk-ref")))
        ? e2
        : xaAirVPushErr(e2, fnName, blkName, src, "jump requires single blk-ref argument")
    ) : (al_equal(opstr, "br") ? (() => {
      const ea = (
        (nargs === 3n)
          ? (() => {
            const cty = xaAirVOpType(head(args), valtbl);
            if (((!(cty === null)) && al_truthy(xaAirVTypeIsP(cty, "b1")))) {
              return e2;
            } else {
              return xaAirVPushErr(e2, fnName, blkName, src, ("br condition must have type b1, got " + formatSexp(cty)));
            }
          })()
          : e2
      );
      if (((nargs === 3n) &&
        al_eq(xaAirVOpTag(nth(1n, args)), sym("blk-ref")) &&
        al_eq(xaAirVOpTag(nth(2n, args)), sym("blk-ref")))) {
        return ea;
      } else {
        return xaAirVPushErr(ea, fnName, blkName, src, "br requires two blk-ref targets");
      }
    })() : (al_equal(opstr, "switch") ? (
      pairp(args)
        ? (() => {
          const sty = xaAirVOpType(head(args), valtbl);
          const ea = (
            ((!(sty === null)) &&
              (al_truthy(xaAirVTypeIsP(sty, "val")) || al_truthy(xaAirVRawIntTypeP(sty))))
              ? e2
              : xaAirVPushErr(e2, fnName, blkName, src, ("switch scrutinee must be val or raw integer, got " + formatSexp(sty)))
          );
          return xaAirVCheckSwitchArms(tail(args), new Map(), fnName, blkName, src, ea);
        })()
        : e2
    ) : (al_equal(opstr, "trap") ? xaAirVCheckTrapTerm(args, fnName, blkName, src, e2) : (al_truthy(xaAirVTailcallOpP(opstr)) ? (() => {
      const xargs = (al_equal(opstr, "tailcall.rt") ? (
        (al_equal(xaAirVCalleeName(args), "rt_b_funcall") && pairp(args) && pairp(tail(args)))
          ? tail(tail(args))
          : null
      ) : (pairp(args) ? tail(args) : null));
      const exqw = ((xargs === null) ? 0n : xaAirVExtraQwordsOps(xargs, valtbl, 0n, 0n, 0n));
      const ea0 = xaAirVCheckExtraArgs(exqw, opstr, fnName, blkName, src, e2);
      const rgA = xaAirVGetAttr(xaAirTermAttrs(term), "ret-guard");
      const ea = (
        (rgA === null)
          ? ea0
          : (() => {
            const rk = tail(rgA);
            const curFn = xaSbGetVal(fnName, fnMap);
            const vrP = ((curFn === null) ? null : xaAirVHasAttrP(xaAirFnAttrs(curFn), "var-results"));
            if ((!al_truthy(xaAirVRetGuardKindValidP(rk)))) {
              return xaAirVPushErr(ea0, fnName, blkName, src, ("Invalid ret-guard kind on " + opstr));
            } else if ((al_truthy(vrP) ||
              (!(pairp(fnRets) && (tail(fnRets) === null) && al_truthy(xaAirVTypeIsP(head(fnRets), "val")))))) {
              return xaAirVPushErr(ea0, fnName, blkName, src, (opstr + " ret-guard requires single val return signature"));
            } else {
              return ea0;
            }
          })()
      );
      if ((al_equal(opstr, "tailcall") || al_equal(opstr, "tailcall.u"))) {
        const cname = xaAirVCalleeName(args);
        const callee = ((cname === null) ? null : xaSbGetVal(cname, fnMap));
        if ((callee === null)) {
          return ea;
        } else {
          const eb = xaAirVCheckCallSigArgs(tail(args), xaAirFnParams(callee), 0n, cname, valtbl, fnName, blkName, src, opstr, ea);
          if ((!(rgA === null))) {
            if (al_truthy(xaAirVAllValTypesP(xaAirFnRets(callee)))) {
              return eb;
            } else {
              return xaAirVPushErr(eb, fnName, blkName, src, xaCat4(opstr, " to ", cname, " ret-guard callee must return val results"));
            }
          } else {
            const creTs = xaAirFnRets(callee);
            if ((al_truthy(xaAirVAllValTypesP(creTs)) &&
              al_truthy(xaAirVAllValTypesP(fnRets)) &&
              (xaListLen(creTs) <= xaListLen(fnRets)))) {
              return eb;
            } else {
              return xaAirVCheckTypeListsMatch(creTs, fnRets, 0n, cname, fnName, blkName, src, opstr, eb);
            }
          }
        }
      } else if ((al_equal(opstr, "tailcall.rt") && (!(rgA === null)))) {
        const cname = xaAirVCalleeName(args);
        if (al_truthy(xaAirVRtReturnsValP(cname, fnMap))) {
          return ea;
        } else {
          return xaAirVPushErr(ea, fnName, blkName, src, ("tailcall.rt ret-guard target must return tagged val: " + al_str(cname)));
        }
      } else {
        return ea;
      }
    })() : e2)))))));
    return e3;
  }
}

/** Iterates over all basic blocks to verify blkidx consistency, block params, instructions, and terminators. */
export function xaAirVCheckBlksStruct(blocks: unknown, b: unknown, nb: unknown, blkidx: unknown, valtbl: unknown, dataMap: unknown, fnMap: unknown, fnRets: unknown, seenDefs: unknown, fmask: unknown, fnName: unknown, privP: unknown, errs: unknown): unknown {
  if ((b >= nb)) {
    return [seenDefs, errs, fmask];
  } else {
    const blk = xaAirVBlkAt(blocks, b);
    const bname = xaAirBlkName(blk);
    const insts = xaAirBlkInsts(blk);
    const bid0 = xaSbGetVal(bname, blkidx);
    const e1 = (
      ((bid0 === null) || (!(bid0 === b)))
        ? xaAirVPushErr(errs, fnName, bname, null, "Block index mismatch in blkidx")
        : errs
    );
    const pres = xaAirVRegCheckBlkParams(xaAirBlkParams(blk), b, valtbl, seenDefs, fmask, fnName, bname, e1);
    const ns1 = nth(0n, pres);
    const e2 = nth(1n, pres);
    const fm1 = nth(2n, pres);
    const ires = xaAirVCheckInstsStruct(insts, 0n, xaAirVNinsts(insts), b, null, blocks, blkidx, valtbl, dataMap, fnMap, ns1, fm1, fnName, bname, privP, e2);
    const ns2 = nth(0n, ires);
    const fm2 = nth(2n, ires);
    const __th_1 = ires;
    const __th_2 = nth(1n, __th_1);
    const __th_3 = xaAirVCheckTermStruct(xaAirBlkTerm(blk), blocks, blkidx, valtbl, dataMap, fnMap, fnRets, fnName, bname, __th_2);
    return xaAirVCheckBlksStruct(blocks, al_wrap((b + 1n)), nb, blkidx, valtbl, dataMap, fnMap, fnRets, ns2, fm2, fnName, privP, __th_3);
  }
}

/** Extracts outgoing CFG edges (target-bid arg-ops nil) from a terminator's blk-ref and sw-arm arguments. */
export function xaAirVTermEdgesLoop(args: unknown, blkidx: unknown, acc: unknown): unknown {
  if ((args === null)) {
    return reverse(acc);
  } else {
    const a = head(args);
    const tag = xaAirVOpTag(a);
    if (al_eq(tag, sym("blk-ref"))) {
      const bid = xaSbGetVal(xaAirVOpArg1(a), blkidx);
      if ((bid === null)) {
        return xaAirVTermEdgesLoop(tail(args), blkidx, acc);
      } else {
        return xaAirVTermEdgesLoop(tail(args), blkidx, cons([bid, xaAirVOpArg2(a), null], acc));
      }
    } else if (al_eq(tag, sym("sw-arm"))) {
      const bref = xaAirVOpArg2(a);
      if (al_eq(xaAirVOpTag(bref), sym("blk-ref"))) {
        const bid = xaSbGetVal(xaAirVOpArg1(bref), blkidx);
        if ((bid === null)) {
          return xaAirVTermEdgesLoop(tail(args), blkidx, acc);
        } else {
          return xaAirVTermEdgesLoop(tail(args), blkidx, cons([bid, xaAirVOpArg2(bref), null], acc));
        }
      } else {
        return xaAirVTermEdgesLoop(tail(args), blkidx, acc);
      }
    } else {
      return xaAirVTermEdgesLoop(tail(args), blkidx, acc);
    }
  }
}

/** Extracts exception handler CFG edges (target-bid arg-ops t) from h.catch.enter arguments. */
export function xaAirVInstHandlerEdgesArgs(args: unknown, blkidx: unknown, acc: unknown): unknown {
  if ((args === null)) {
    return acc;
  } else {
    const a = head(args);
    if (al_eq(xaAirVOpTag(a), sym("blk-ref"))) {
      const bid = xaSbGetVal(xaAirVOpArg1(a), blkidx);
      if ((bid === null)) {
        return xaAirVInstHandlerEdgesArgs(tail(args), blkidx, acc);
      } else {
        return xaAirVInstHandlerEdgesArgs(tail(args), blkidx, cons([bid, xaAirVOpArg2(a), true], acc));
      }
    } else {
      return xaAirVInstHandlerEdgesArgs(tail(args), blkidx, acc);
    }
  }
}

/** Scans for the sole catch-enter opcode, collecting handler CFG edges and target IDs. */
export function xaAirVCatchEdgesInsts(insts: unknown, i: unknown, n: unknown, blkidx: unknown, acc: unknown, targetsM: unknown): unknown {
  if ((i >= n)) {
    return cons(reverse(acc), targetsM);
  } else {
    const inst = xaAirVInstAt(insts, i);
    const op = xaAirInstOp(inst);
    if (al_equal((stringp(op) ? op : al_str(op)), "h.catch.enter")) {
      const hes = xaAirVInstHandlerEdgesArgs(xaAirInstArgs(inst), blkidx, null);
      const ntm = (pairp(hes) ? xaSbPut(head(head(hes)), true, targetsM) : targetsM);
      return xaAirVCatchEdgesInsts(insts, al_wrap((i + 1n)), n, blkidx, xaRevPrepend(hes, acc), ntm);
    } else {
      return xaAirVCatchEdgesInsts(insts, al_wrap((i + 1n)), n, blkidx, acc, targetsM);
    }
  }
}

/** Projects an edge list to unique successors in first-seen order, without a map for ordinary branches. */
export function xaAirVEdgesToSuccs(edges: unknown, acc: unknown): unknown {
  if ((edges === null)) {
    return xaAirVDedupInts(reverse(acc));
  } else if (((acc === null) && (tail(edges) === null))) {
    return [head(head(edges))];
  } else if (((acc === null) && (tail(tail(edges)) === null))) {
    const first = head(head(edges));
    const second = head(head(tail(edges)));
    if ((first === second)) {
      return [first];
    } else {
      return [first, second];
    }
  } else {
    return xaAirVEdgesToSuccs(tail(edges), cons(head(head(edges)), acc));
  }
}

/** Records a source block as a predecessor of each target block in the CFG predecessor map. */
export function xaAirVAddPreds(fromB: unknown, tos: unknown, predsMap: unknown): unknown {
  if ((tos === null)) {
    return predsMap;
  } else {
    const toB = head(tos);
    const cur = xaSbGetVal(toB, predsMap);
    return xaAirVAddPreds(fromB, tail(tos), xaSbPut(toB, cons(fromB, cur), predsMap));
  }
}

/** Records outgoing edges (from-b arg-ops handler-p) into each target block's incoming-edge list. */
export function xaAirVAddInEdges(fromB: unknown, edges: unknown, inEdgesMap: unknown): unknown {
  if ((edges === null)) {
    return inEdgesMap;
  } else {
    const ed = head(edges);
    const toB = head(ed);
    const argOps = nth(1n, ed);
    const handlerP = nth(2n, ed);
    const cur = xaSbGetVal(toB, inEdgesMap);
    return xaAirVAddInEdges(fromB, tail(edges), xaSbPut(toB, cons([fromB, argOps, handlerP], cur), inEdgesMap));
  }
}

/** Reverses accumulated predecessor or incoming-edge lists across all blocks to restore block order. */
export function xaAirVRevMapLists(b: unknown, nb: unknown, m: unknown): unknown {
  if ((b >= nb)) {
    return m;
  } else {
    const xs = xaSbGetVal(b, m);
    if (((xs === null) || (tail(xs) === null))) {
      return xaAirVRevMapLists(al_wrap((b + 1n)), nb, m);
    } else {
      return xaAirVRevMapLists(al_wrap((b + 1n)), nb, xaSbPut(b, reverse(xs), m));
    }
  }
}

/**
 * Builds the full CFG representation (edges, succs, preds, in-edges, handler-targets) across all blocks.
 * A fresh build can prepend from the last block down; incremental callers retain the original accumulation order.
 */
export function xaAirVBuildCfgLoop(blocks: unknown, b: unknown, nb: unknown, blkidx: unknown, edgesM: unknown, succsM: unknown, predsM: unknown, inEdgesM: unknown, htargetsM: unknown): unknown {
  if (((b === 0n) &&
    mapp(edgesM) &&
    mapp(succsM) &&
    mapp(predsM) &&
    mapp(inEdgesM) &&
    mapp(htargetsM) &&
    (al_len(edgesM) === 0n) &&
    (al_len(succsM) === 0n) &&
    (al_len(predsM) === 0n) &&
    (al_len(inEdgesM) === 0n) &&
    (al_len(htargetsM) === 0n))) {
    return xaAirVBuildCfgDesc(blocks, al_wrap((nb - 1n)), blkidx, edgesM, succsM, predsM, inEdgesM, htargetsM, true);
  } else {
    return xaAirVBuildCfgOpts(blocks, b, nb, blkidx, edgesM, succsM, predsM, inEdgesM, htargetsM, true);
  }
}

/**
 * Build fresh predecessor and incoming-edge tables directly in canonical order. Reverse just a source's
 * edges when it has more than one: duplicate-target switch arms and handler edges must keep their order.
 */
// local
function xaAirVBuildCfgDesc(blocks: unknown, b: unknown, blkidx: unknown, edgesM: unknown, succsM: unknown, predsM: unknown, inEdgesM: unknown, htargetsM: unknown, catchP: unknown): unknown {
  if ((b < 0n)) {
    return [edgesM, succsM, predsM, inEdgesM, htargetsM];
  } else {
    const blk = xaAirVBlkAt(blocks, b);
    const term = xaAirBlkTerm(blk);
    const tedges = ((term === null) ? null : xaAirVTermEdgesLoop(xaAirTermArgs(term), blkidx, null));
    const cres = (
      al_truthy(catchP)
        ? (() => {
          const insts = xaAirBlkInsts(blk);
          return xaAirVCatchEdgesInsts(insts, 0n, xaAirVNinsts(insts), blkidx, null, htargetsM);
        })()
        : null
    );
    const alledges = ((cres === null) ? tedges : xaAppendFast(tedges, head(cres)));
    const succs = xaAirVEdgesToSuccs(alledges, null);
    const incoming = ((pairp(alledges) && pairp(tail(alledges))) ? reverse(alledges) : alledges);
    return xaAirVBuildCfgDesc(blocks, al_wrap((b - 1n)), blkidx, xaSbPut(b, alledges, edgesM), xaSbPut(b, succs, succsM), xaAirVAddPreds(b, succs, predsM), xaAirVAddInEdges(b, incoming, inEdgesM), ((cres === null) ? htargetsM : tail(cres)), catchP);
  }
}

/** Shares the CFG construction path while eliding the catch-edge rescan for a known catch-free function. */
export function xaAirVBuildCfgOpts(blocks: unknown, b: unknown, nb: unknown, blkidx: unknown, edgesM: unknown, succsM: unknown, predsM: unknown, inEdgesM: unknown, htargetsM: unknown, catchP: unknown): unknown {
  if ((b >= nb)) {
    return [edgesM, succsM, xaAirVRevMapLists(0n, nb, predsM), xaAirVRevMapLists(0n, nb, inEdgesM), htargetsM];
  } else {
    const blk = xaAirVBlkAt(blocks, b);
    const term = xaAirBlkTerm(blk);
    const tedges = ((term === null) ? null : xaAirVTermEdgesLoop(xaAirTermArgs(term), blkidx, null));
    const cres = (
      al_truthy(catchP)
        ? (() => {
          const insts = xaAirBlkInsts(blk);
          return xaAirVCatchEdgesInsts(insts, 0n, xaAirVNinsts(insts), blkidx, null, htargetsM);
        })()
        : null
    );
    const alledges = ((cres === null) ? tedges : xaAppendFast(tedges, head(cres)));
    const succs = xaAirVEdgesToSuccs(alledges, null);
    return xaAirVBuildCfgOpts(blocks, al_wrap((b + 1n)), nb, blkidx, xaSbPut(b, alledges, edgesM), xaSbPut(b, succs, succsM), xaAirVAddPreds(b, succs, predsM), xaAirVAddInEdges(b, alledges, inEdgesM), ((cres === null) ? htargetsM : tail(cres)), catchP);
  }
}

/** Iterative DFS computing reverse postorder (RPO) over reachable CFG blocks from the entry block. */
export function xaAirVDfsRpoLoop(stk: unknown, visited: unknown, post: unknown, succsM: unknown): unknown {
  if ((stk === null)) {
    return post;
  } else {
    const top = head(stk);
    return xaAirVDfsRpoCursor(head(top), tail(top), tail(stk), visited, post, succsM);
  }
}

/**
 * Keep the current DFS frame in arguments. Only descent saves a frame; already-visited edges
 * advance their cursor without allocating, preserving the original successor and RPO order.
 */
// local
function xaAirVDfsRpoCursor(b: unknown, remS: unknown, parents: unknown, visited: unknown, post: unknown, succsM: unknown): unknown {
  if ((remS === null)) {
    const next = cons(b, post);
    if ((parents === null)) {
      return next;
    } else {
      const top = head(parents);
      return xaAirVDfsRpoCursor(head(top), tail(top), tail(parents), visited, next, succsM);
    }
  } else {
    const s = head(remS);
    const rest = tail(remS);
    if (al_truthy(xaSbHasP(s, visited))) {
      return xaAirVDfsRpoCursor(b, rest, parents, visited, post, succsM);
    } else {
      return xaAirVDfsRpoCursor(s, xaSbGetVal(s, succsM), cons(cons(b, rest), parents), xaSbPut(s, true, visited), post, succsM);
    }
  }
}

/** Maps each reachable block ID to its 0-based RPO index for Cooper-Harvey-Kennedy dominator computation. */
export function xaAirVBuildRpoNum(rpo: unknown, idx: unknown, m: unknown): unknown {
  if ((rpo === null)) {
    return m;
  } else {
    return xaAirVBuildRpoNum(tail(rpo), al_wrap((idx + 1n)), xaSbPut(head(rpo), idx, m));
  }
}

/** Walks a dominator-tree finger upward along idom links until its RPO index is at or before the target. */
export function xaAirVChkUp(f: unknown, target: unknown, idom: unknown, rpoNum: unknown): unknown {
  const rf = xaSbGetVal(f, rpoNum);
  const rt = xaSbGetVal(target, rpoNum);
  if ((rf > rt)) {
    return xaAirVChkUp(xaSbGetVal(f, idom), target, idom, rpoNum);
  } else {
    return f;
  }
}

/** Computes the nearest common dominator of two blocks using the Cooper-Harvey-Kennedy two-finger algorithm. */
export function xaAirVChkIntersect(b1: unknown, b2: unknown, idom: unknown, rpoNum: unknown): unknown {
  if ((b1 === b2)) {
    return b1;
  } else {
    const f1 = xaAirVChkUp(b1, b2, idom, rpoNum);
    const f2 = xaAirVChkUp(b2, f1, idom, rpoNum);
    return xaAirVChkIntersect(f1, f2, idom, rpoNum);
  }
}

/** Finds the first predecessor of a block that already has a computed idom entry. */
export function xaAirVChkFirstPred(preds: unknown, idom: unknown): unknown {
  if ((preds === null)) {
    return null;
  } else if ((!(al_truthy(xaSbHasP(head(preds), idom))))) {
    return xaAirVChkFirstPred(tail(preds), idom);
  } else {
    return cons(head(preds), tail(preds));
  }
}

/** Intersects all processed predecessors' dominator chains to compute a block's new immediate dominator. */
export function xaAirVChkMergePreds(preds: unknown, curIdom: unknown, idom: unknown, rpoNum: unknown): unknown {
  if ((preds === null)) {
    return curIdom;
  } else {
    const p = head(preds);
    if ((!(al_truthy(xaSbHasP(p, idom))))) {
      return xaAirVChkMergePreds(tail(preds), curIdom, idom, rpoNum);
    } else {
      return xaAirVChkMergePreds(tail(preds), xaAirVChkIntersect(p, curIdom, idom, rpoNum), idom, rpoNum);
    }
  }
}

/** Runs one iterative Cooper-Harvey-Kennedy pass over RPO blocks, returning updated idom map and changed flag. */
export function xaAirVChkPass(rpo: unknown, predsM: unknown, idom: unknown, rpoNum: unknown, changed: unknown): unknown {
  if ((rpo === null)) {
    return cons(idom, changed);
  } else {
    const b = head(rpo);
    if ((b === 0n)) {
      return xaAirVChkPass(tail(rpo), predsM, idom, rpoNum, changed);
    } else {
      const ps = xaSbGetVal(b, predsM);
      const fp = xaAirVChkFirstPred(ps, idom);
      if ((fp === null)) {
        return xaAirVChkPass(tail(rpo), predsM, idom, rpoNum, changed);
      } else {
        const newId = xaAirVChkMergePreds(tail(fp), head(fp), idom, rpoNum);
        const oldId = xaSbGetVal(b, idom);
        if (((oldId === null) || (!(oldId === newId)))) {
          return xaAirVChkPass(tail(rpo), predsM, xaSbPut(b, newId, idom), rpoNum, true);
        } else {
          return xaAirVChkPass(tail(rpo), predsM, idom, rpoNum, changed);
        }
      }
    }
  }
}

/** Iterates CHK dominator passes until convergence to produce the exact immediate-dominator tree. */
export function xaAirVComputeIdomLoop(rpo: unknown, predsM: unknown, idom: unknown, rpoNum: unknown): unknown {
  const res = xaAirVChkPass(rpo, predsM, idom, rpoNum, null);
  if ((tail(res) === null)) {
    return head(res);
  } else {
    return xaAirVComputeIdomLoop(rpo, predsM, head(res), rpoNum);
  }
}

/** Tests whether block a dominates block b by walking idom links toward the entry block. */
export function xaAirVDomP(a: unknown, b: unknown, idom: unknown): unknown {
  if ((a === b)) {
    return true;
  } else if ((b === 0n)) {
    return null;
  } else {
    const p = xaSbGetVal(b, idom);
    if ((p === null)) {
      return null;
    } else if ((p === b)) {
      return null;
    } else {
      return xaAirVDomP(a, p, idom);
    }
  }
}

/** Verifies that every SSA variable used at (b, idx) is strictly dominated by its defining site. */
export function xaAirVCheckVarDom(vars: unknown, b: unknown, idx: unknown, reachableP: unknown, valtbl: unknown, idom: unknown, fnName: unknown, blkName: unknown, src: unknown, errs: unknown): unknown {
  if ((vars === null)) {
    return errs;
  } else {
    const vn = head(vars);
    const ve = xaAirVValEntry(vn, valtbl);
    if ((ve === null)) {
      return xaAirVCheckVarDom(tail(vars), b, idx, reachableP, valtbl, idom, fnName, blkName, src, errs);
    } else {
      const defBlk = nth(3n, ve);
      const defIdx = nth(4n, ve);
      const defOp = al_str(nth(5n, ve));
      const ok = ((defBlk === b) ? (al_bool((defIdx < 0n)) || (al_bool((defIdx < idx)) || al_equal(defOp, "param"))) : ((reachableP === null) ? true : xaAirVDomP(defBlk, b, idom)));
      if (al_truthy(ok)) {
        return xaAirVCheckVarDom(tail(vars), b, idx, reachableP, valtbl, idom, fnName, blkName, src, errs);
      } else {
        return xaAirVCheckVarDom(tail(vars), b, idx, reachableP, valtbl, idom, fnName, blkName, src, xaAirVPushErr(errs, fnName, blkName, src, xaCat5(
          "SSA dominance violation: use of ",
          al_str(vn),
          " (defined in blk ",
          al_str(defBlk),
          xaCat3(" idx ", al_str(defIdx), ") not dominated")
        )));
      }
    }
  }
}

/** Checks SSA dominance for all operand uses across a block's instruction sequence. */
export function xaAirVCheckDomInsts(insts: unknown, i: unknown, n: unknown, b: unknown, reachableP: unknown, valtbl: unknown, idom: unknown, fnName: unknown, blkName: unknown, errs: unknown): unknown {
  if ((i >= n)) {
    return errs;
  } else {
    const inst = xaAirVInstAt(insts, i);
    const vars = xaAirVInstVars(inst);
    const e1 = xaAirVCheckVarDom(vars, b, i, reachableP, valtbl, idom, fnName, blkName, xaAirInstSrc(inst), errs);
    return xaAirVCheckDomInsts(insts, al_wrap((i + 1n)), n, b, reachableP, valtbl, idom, fnName, blkName, e1);
  }
}

/** Checks SSA dominance across all blocks and rejects orphan handler blocks untargeted by reachable h.catch.enter. */
export function xaAirVCheckDomBlks(blocks: unknown, b: unknown, nb: unknown, rpoNum: unknown, valtbl: unknown, idom: unknown, htargetsM: unknown, fnName: unknown, errs: unknown): unknown {
  if ((b >= nb)) {
    return errs;
  } else {
    const blk = xaAirVBlkAt(blocks, b);
    const bname = xaAirBlkName(blk);
    const insts = xaAirBlkInsts(blk);
    const n = xaAirVNinsts(insts);
    const reachableP = xaSbHasP(b, rpoNum);
    const isH = xaAirVHasAttrP(xaAirBlkAttrs(blk), "handler");
    const e0 = (
      (al_truthy(isH) && ((reachableP === null) || (!(al_truthy(xaSbHasP(b, htargetsM))))))
        ? xaAirVPushErr(errs, fnName, bname, null, "Orphan handler block not targeted by any reachable h.catch.enter")
        : errs
    );
    const e1 = xaAirVCheckDomInsts(insts, 0n, n, b, reachableP, valtbl, idom, fnName, bname, e0);
    const term = xaAirBlkTerm(blk);
    const e2 = (
      (term === null)
        ? e1
        : xaAirVCheckVarDom(xaAirVTermVars(term), b, n, reachableP, valtbl, idom, fnName, bname, xaAirTermSrc(term), e1)
    );
    return xaAirVCheckDomBlks(blocks, al_wrap((b + 1n)), nb, rpoNum, valtbl, idom, htargetsM, fnName, e2);
  }
}

/** Enforces that edges into a unique block param pass a single-use, non-constant unique variable. */
export function xaAirVCheckUniqueEdgeParams(argOps: unknown, bparams: unknown, idx: unknown, valtbl: unknown, blocks: unknown, usesM: unknown, fnName: unknown, blkName: unknown, errs: unknown): unknown {
  if (((argOps === null) || (bparams === null))) {
    return errs;
  } else {
    const bp = head(bparams);
    const aop = head(argOps);
    const bfacts = xaAirVParamFacts(bp);
    const bname = xaAirVParamName(bp);
    const isU = al_or(
      xaAirVHasFactP(bfacts, "unique"),
      () => xaAirVHasFactP(xaAirVValFacts(bname, valtbl), "unique")
    );
    if ((isU === null)) {
      return xaAirVCheckUniqueEdgeParams(tail(argOps), tail(bparams), al_wrap((idx + 1n)), valtbl, blocks, usesM, fnName, blkName, errs);
    } else if ((al_eq(xaAirVOpTag(aop), sym("var")) &&
      al_truthy((() => {
        const anm = xaAirVOpArg1(aop);
        return (
          al_truthy(xaAirVHasFactP(xaAirVValFacts(anm, valtbl), "unique"))
            ? al_bool((xaAirVValConstOriginLoop(anm, valtbl, blocks, new Map(), 0n) === null))
            : null
        );
      })()))) {
      const anm = xaAirVOpArg1(aop);
      const aroot = xaAirVRefineRoot(anm, valtbl, blocks, new Map(), 0n);
      const uc = (() => {
        const u = xaSbGetVal(aroot, usesM);
        if ((u === null)) {
          return 0n;
        } else {
          return u;
        }
      })();
      const e1 = (
        (uc > 1n)
          ? xaAirVPushErr(errs, fnName, blkName, null, ("Block param " + (al_str(bname) + (" carries unique fact but edge arg " + (al_str(anm) + " has multiple uses")))))
          : errs
      );
      return xaAirVCheckUniqueEdgeParams(tail(argOps), tail(bparams), al_wrap((idx + 1n)), valtbl, blocks, usesM, fnName, blkName, e1);
    } else {
      return xaAirVCheckUniqueEdgeParams(tail(argOps), tail(bparams), al_wrap((idx + 1n)), valtbl, blocks, usesM, fnName, blkName, xaAirVPushErr(errs, fnName, blkName, null, ("Block param " + (al_str(bname) + " carries unique fact but edge passes non-unique or constant arg"))));
    }
  }
}

/** Checks all incoming CFG edges to a block against its unique block parameters. */
export function xaAirVCheckUniqueEdgesLoop(inEdges: unknown, bparams: unknown, valtbl: unknown, blocks: unknown, usesM: unknown, fnName: unknown, blkName: unknown, errs: unknown): unknown {
  if ((inEdges === null)) {
    return errs;
  } else {
    const ed = head(inEdges);
    return xaAirVCheckUniqueEdgesLoop(tail(inEdges), bparams, valtbl, blocks, usesM, fnName, blkName, xaAirVCheckUniqueEdgeParams(nth(1n, ed), bparams, 0n, valtbl, blocks, usesM, fnName, blkName, errs));
  }
}

/** Audits unique block-parameter ownership transfer across all non-entry blocks using root use counts. */
export function xaAirVCheckUniqueBlksUses(blocks: unknown, b: unknown, nb: unknown, inEdgesM: unknown, valtbl: unknown, usesM: unknown, fnName: unknown, errs: unknown): unknown {
  if ((b >= nb)) {
    return errs;
  } else {
    const blk = xaAirVBlkAt(blocks, b);
    const bname = xaAirBlkName(blk);
    const bparams = xaAirBlkParams(blk);
    const ies = xaSbGetVal(b, inEdgesM);
    const e1 = (
      ((b === 0n) || (ies === null))
        ? errs
        : xaAirVCheckUniqueEdgesLoop(ies, bparams, valtbl, blocks, usesM, fnName, bname, errs)
    );
    return xaAirVCheckUniqueBlksUses(blocks, al_wrap((b + 1n)), nb, inEdgesM, valtbl, usesM, fnName, e1);
  }
}

/** Convenience wrapper invoking xa-air-v-check-unique-blks-uses with an empty use-count map. */
export function xaAirVCheckUniqueBlks(blocks: unknown, b: unknown, nb: unknown, inEdgesM: unknown, valtbl: unknown, fnName: unknown, errs: unknown): unknown {
  return xaAirVCheckUniqueBlksUses(blocks, b, nb, inEdgesM, valtbl, new Map(), fnName, errs);
}

/** Counts the number of active arena frames currently nested on a LIFO region stack. */
export function xaAirVStackArenaDepth(rstk: unknown, acc: unknown): unknown {
  if ((rstk === null)) {
    return acc;
  } else if (al_eq(head(rstk), sym("arena"))) {
    return xaAirVStackArenaDepth(tail(rstk), al_wrap((acc + 1n)));
  } else {
    return xaAirVStackArenaDepth(tail(rstk), acc);
  }
}

/** Returns the innermost active (catch hid blk idx) frame on a LIFO region stack, or nil. */
export function xaAirVStackCatchFrame(rstk: unknown): unknown {
  if ((rstk === null)) {
    return null;
  } else if ((pairp(head(rstk)) && al_eq(head(head(rstk)), sym("catch")))) {
    return head(rstk);
  } else {
    return xaAirVStackCatchFrame(tail(rstk));
  }
}

/** Returns the arena nesting depth strictly below the innermost active catch frame on `rstk`. */
export function xaAirVStackCatchArenaDepth(rstk: unknown): unknown {
  if ((rstk === null)) {
    return 0n;
  } else if ((pairp(head(rstk)) && al_eq(head(head(rstk)), sym("catch")))) {
    return xaAirVStackArenaDepth(tail(rstk), 0n);
  } else {
    return xaAirVStackCatchArenaDepth(tail(rstk));
  }
}

/** Rejects handler uses of SSA values defined in the same block at or after the h.catch.enter site. */
export function xaAirVCheckLateCatchVars(vars: unknown, ceBlk: unknown, ceIdx: unknown, valtbl: unknown, fnName: unknown, blkName: unknown, src: unknown, errs: unknown): unknown {
  if ((vars === null)) {
    return errs;
  } else {
    const vn = head(vars);
    const ve = xaAirVValEntry(vn, valtbl);
    if ((ve === null)) {
      return xaAirVCheckLateCatchVars(tail(vars), ceBlk, ceIdx, valtbl, fnName, blkName, src, errs);
    } else {
      const defBlk = nth(3n, ve);
      const defIdx = nth(4n, ve);
      if (((defBlk === ceBlk) && (defIdx >= ceIdx))) {
        return xaAirVCheckLateCatchVars(tail(vars), ceBlk, ceIdx, valtbl, fnName, blkName, src, xaAirVPushErr(errs, fnName, blkName, src, ("Catch handler uses value " + (al_str(vn) + " defined after h.catch.enter"))));
      } else {
        return xaAirVCheckLateCatchVars(tail(vars), ceBlk, ceIdx, valtbl, fnName, blkName, src, errs);
      }
    }
  }
}

/** Audits all instruction and terminator uses in a handler block for post-h.catch.enter definitions. */
export function xaAirVCheckLateHandlerBlk(hblk: unknown, ceBlk: unknown, ceIdx: unknown, valtbl: unknown, fnName: unknown, errs: unknown): unknown {
  const bname = xaAirBlkName(hblk);
  const insts = xaAirBlkInsts(hblk);
  const n = xaAirVNinsts(insts);
  const e1 = xaAirVCheckLateHandlerInsts(insts, 0n, n, ceBlk, ceIdx, valtbl, fnName, bname, errs);
  const term = xaAirBlkTerm(hblk);
  if ((term === null)) {
    return e1;
  } else {
    return xaAirVCheckLateCatchVars(xaAirVTermVars(term), ceBlk, ceIdx, valtbl, fnName, bname, xaAirTermSrc(term), e1);
  }
}

/** Checks all instructions in a handler-reachable block for illegal late-catch variable uses. */
export function xaAirVCheckLateHandlerInsts(insts: unknown, i: unknown, n: unknown, ceBlk: unknown, ceIdx: unknown, valtbl: unknown, fnName: unknown, blkName: unknown, errs: unknown): unknown {
  if ((i >= n)) {
    return errs;
  } else {
    const inst = xaAirVInstAt(insts, i);
    return xaAirVCheckLateHandlerInsts(insts, al_wrap((i + 1n)), n, ceBlk, ceIdx, valtbl, fnName, blkName, xaAirVCheckLateCatchVars(xaAirVInstVars(inst), ceBlk, ceIdx, valtbl, fnName, blkName, xaAirInstSrc(inst), errs));
  }
}

/** Enqueues unvisited successor blocks onto a traversal worklist while updating the visited set. */
export function xaAirVPushUnvisited(succs: unknown, wl: unknown, visited: unknown): unknown {
  if ((succs === null)) {
    return cons(wl, visited);
  } else {
    const s = head(succs);
    if (al_truthy(xaSbHasP(s, visited))) {
      return xaAirVPushUnvisited(tail(succs), wl, visited);
    } else {
      return xaAirVPushUnvisited(tail(succs), cons(s, wl), xaSbPut(s, true, visited));
    }
  }
}

/** Worklist traversal checking all blocks reachable from a catch handler for post-h.catch.enter uses. */
export function xaAirVCheckLateHandlerWl(wl: unknown, visited: unknown, ceBlk: unknown, ceIdx: unknown, blocks: unknown, succsM: unknown, valtbl: unknown, fnName: unknown, errs: unknown): unknown {
  if ((wl === null)) {
    return errs;
  } else {
    const bid = head(wl);
    const rem = tail(wl);
    const blk = xaAirVBlkAt(blocks, bid);
    const e1 = xaAirVCheckLateHandlerBlk(blk, ceBlk, ceIdx, valtbl, fnName, errs);
    const succs = xaSbGetVal(bid, succsM);
    const pr = xaAirVPushUnvisited(succs, rem, visited);
    return xaAirVCheckLateHandlerWl(head(pr), tail(pr), ceBlk, ceIdx, blocks, succsM, valtbl, fnName, e1);
  }
}

/** Initiates handler reachability checking (excluding re-entry to the catch block) for late variable uses. */
export function xaAirVCheckLateHandlerReach(hid: unknown, ceBlk: unknown, ceIdx: unknown, blocks: unknown, succsM: unknown, valtbl: unknown, fnName: unknown, errs: unknown): unknown {
  if ((hid === ceBlk)) {
    return errs;
  } else {
    const vis = xaSbPut(hid, true, xaSbPut(ceBlk, true, new Map()));
    return xaAirVCheckLateHandlerWl([hid], vis, ceBlk, ceIdx, blocks, succsM, valtbl, fnName, errs);
  }
}

/** Abstractly executes catch/arena enter and exit ops on the LIFO region stack, flagging non-LIFO mismatches. */
export function xaAirVStepRegionInsts(insts: unknown, i: unknown, n: unknown, b: unknown, rstk: unknown, blocks: unknown, blkidx: unknown, succsM: unknown, valtbl: unknown, fnName: unknown, blkName: unknown, errs: unknown, handlerTargets: unknown): unknown {
  if ((i >= n)) {
    return [rstk, errs, reverse(handlerTargets)];
  } else {
    const inst = xaAirVInstAt(insts, i);
    const op = xaAirInstOp(inst);
    const opstr = al_str(op);
    const flags = xaAirVOpFlags(xaAirOpInfo(op));
    const src = xaAirInstSrc(inst);
    if (((!((flags & 128n) === 0n)) || al_equal(opstr, "h.catch.enter"))) {
      const hes = xaAirVInstHandlerEdgesArgs(xaAirInstArgs(inst), blkidx, null);
      const hid = (pairp(hes) ? head(head(hes)) : null);
      const e1 = ((hid === null) ? errs : ((succsM === null) ? xaAirVCheckLateHandlerBlk(xaAirVBlkAt(blocks, hid), b, i, valtbl, fnName, errs) : xaAirVCheckLateHandlerReach(hid, b, i, blocks, succsM, valtbl, fnName, errs)));
      const nht = ((hid === null) ? handlerTargets : cons([hid, rstk], handlerTargets));
      const nr = cons([sym("catch"), hid, b, i], rstk);
      return xaAirVStepRegionInsts(insts, al_wrap((i + 1n)), n, b, nr, blocks, blkidx, succsM, valtbl, fnName, blkName, e1, nht);
    } else if (((!((flags & 256n) === 0n)) || al_equal(opstr, "h.catch.exit"))) {
      if (((rstk === null) || (!(pairp(head(rstk)) && al_eq(head(head(rstk)), sym("catch")))))) {
        return xaAirVStepRegionInsts(insts, al_wrap((i + 1n)), n, b, rstk, blocks, blkidx, succsM, valtbl, fnName, blkName, xaAirVPushErr(errs, fnName, blkName, src, "h.catch.exit without matching active catch frame (non-LIFO)"), handlerTargets);
      } else {
        return xaAirVStepRegionInsts(insts, al_wrap((i + 1n)), n, b, tail(rstk), blocks, blkidx, succsM, valtbl, fnName, blkName, errs, handlerTargets);
      }
    } else if (((!((flags & 32n) === 0n)) || al_equal(opstr, "h.arena.enter"))) {
      return xaAirVStepRegionInsts(insts, al_wrap((i + 1n)), n, b, cons(sym("arena"), rstk), blocks, blkidx, succsM, valtbl, fnName, blkName, errs, handlerTargets);
    } else if (((!((flags & 64n) === 0n)) || al_equal(opstr, "h.arena.exit"))) {
      if (((rstk === null) || (!(al_eq(head(rstk), sym("arena")))))) {
        return xaAirVStepRegionInsts(insts, al_wrap((i + 1n)), n, b, rstk, blocks, blkidx, succsM, valtbl, fnName, blkName, xaAirVPushErr(errs, fnName, blkName, src, "h.arena.exit without matching active arena frame (non-LIFO)"), handlerTargets);
      } else {
        return xaAirVStepRegionInsts(insts, al_wrap((i + 1n)), n, b, tail(rstk), blocks, blkidx, succsM, valtbl, fnName, blkName, errs, handlerTargets);
      }
    } else {
      return xaAirVStepRegionInsts(insts, al_wrap((i + 1n)), n, b, rstk, blocks, blkidx, succsM, valtbl, fnName, blkName, errs, handlerTargets);
    }
  }
}

/** Propagates an exit region stack to successor blocks and flags stack mismatches at CFG merge points. */
export function xaAirVPropRstackTargets(targets: unknown, rstk: unknown, blocks: unknown, rstackM: unknown, wl: unknown, inWl: unknown, fnName: unknown, src: unknown, errs: unknown): unknown {
  if ((targets === null)) {
    return [rstackM, wl, inWl, errs];
  } else {
    const tb = head(targets);
    const rh = xaSbGet(tb, rstackM);
    if ((rh === null)) {
      const wp = xaAirVWlPush(tb, wl, inWl);
      return xaAirVPropRstackTargets(tail(targets), rstk, blocks, xaSbPut(tb, rstk, rstackM), head(wp), tail(wp), fnName, src, errs);
    } else if (al_equal(tail(rh), rstk)) {
      return xaAirVPropRstackTargets(tail(targets), rstk, blocks, rstackM, wl, inWl, fnName, src, errs);
    } else {
      const tbname = xaAirBlkName(xaAirVBlkAt(blocks, tb));
      return xaAirVPropRstackTargets(tail(targets), rstk, blocks, rstackM, wl, inWl, fnName, src, xaAirVPushErr(errs, fnName, tbname, src, ("Region stack mismatch at merge block " + al_str(tbname))));
    }
  }
}

/** Propagates the pre-catch region stack to each h.catch.enter handler target. */
export function xaAirVPropRstackHandlers(hlist: unknown, blocks: unknown, rstackM: unknown, wl: unknown, inWl: unknown, fnName: unknown, errs: unknown): unknown {
  if ((hlist === null)) {
    return [rstackM, wl, inWl, errs];
  } else {
    const h = head(hlist);
    const res = xaAirVPropRstackTargets([head(h)], nth(1n, h), blocks, rstackM, wl, inWl, fnName, null, errs);
    return xaAirVPropRstackHandlers(tail(hlist), blocks, head(res), nth(1n, res), nth(2n, res), fnName, nth(3n, res));
  }
}

/** Worklist pass verifying consistent LIFO catch/arena stacks across reachable blocks and empty stacks on exit. */
export function xaAirVRegionDepthLoop(wl: unknown, inWl: unknown, blocks: unknown, blkidx: unknown, succsM: unknown, valtbl: unknown, rstackM: unknown, fnName: unknown, errs: unknown): unknown {
  if ((wl === null)) {
    return cons(rstackM, errs);
  } else {
    const b = head(wl);
    const remWl = tail(wl);
    const remIwl = xaAirVSetDel(b, inWl);
    const rh = xaSbGet(b, rstackM);
    const rstk = tail(rh);
    const blk = xaAirVBlkAt(blocks, b);
    const bname = xaAirBlkName(blk);
    const insts = xaAirBlkInsts(blk);
    const sres = xaAirVStepRegionInsts(insts, 0n, xaAirVNinsts(insts), b, rstk, blocks, blkidx, succsM, valtbl, fnName, bname, errs, null);
    const orstk = head(sres);
    const e1 = nth(1n, sres);
    const htargets = nth(2n, sres);
    const term = xaAirBlkTerm(blk);
    const e2 = (
      (term === null)
        ? e1
        : (() => {
          const top = al_str(xaAirTermOp(term));
          const tsrc = xaAirTermSrc(term);
          if (al_equal(top, "ret")) {
            if ((orstk === null)) {
              return e1;
            } else {
              return xaAirVPushErr(e1, fnName, bname, tsrc, "ret with non-empty catch/arena region stack");
            }
          } else if (al_truthy(xaAirVTailcallOpP(top))) {
            if ((orstk === null)) {
              return e1;
            } else {
              return xaAirVPushErr(e1, fnName, bname, tsrc, (top + " illegal inside catch/arena region"));
            }
          } else {
            return e1;
          }
        })()
    );
    const tedges = ((term === null) ? null : xaAirVTermEdgesLoop(xaAirTermArgs(term), blkidx, null));
    const tsuccs = xaAirVEdgesToSuccs(tedges, null);
    const pres1 = xaAirVPropRstackTargets(tsuccs, orstk, blocks, rstackM, remWl, remIwl, fnName, ((term === null) ? null : xaAirTermSrc(term)), e2);
    const pres2 = xaAirVPropRstackHandlers(htargets, blocks, head(pres1), nth(1n, pres1), nth(2n, pres1), fnName, nth(3n, pres1));
    return xaAirVRegionDepthLoop(nth(1n, pres2), nth(2n, pres2), blocks, blkidx, succsM, valtbl, head(pres2), fnName, nth(3n, pres2));
  }
}

/** Moves arena-allocated SSA values deeper than the new arena depth from live avals into the killed set. */
export function xaAirVKillArenaAbove(vnames: unknown, avals: unknown, killed: unknown, newAd: unknown): unknown {
  if ((vnames === null)) {
    return cons(avals, killed);
  } else {
    const vn = head(vnames);
    const ad = xaSbGetVal(vn, avals);
    if (((!(ad === null)) && (ad > newAd))) {
      return xaAirVKillArenaAbove(tail(vnames), xaAirVSetDel(vn, avals), xaSbPut(vn, true, killed), newAd);
    } else {
      return xaAirVKillArenaAbove(tail(vnames), avals, killed, newAd);
    }
  }
}

/** Records newly defined val destinations at the current arena depth and clears them from the killed set. */
export function xaAirVAddArenaDsts(dsts: unknown, ad: unknown, avals: unknown, killed: unknown): unknown {
  if ((dsts === null)) {
    return cons(avals, killed);
  } else {
    const d = head(dsts);
    const nm = xaAirVDstName(d);
    const ty = xaAirVDstType(d);
    const k2 = xaAirVSetDel(nm, killed);
    const a2 = (((ad > 0n) && al_truthy(xaAirVTypeIsP(ty, "val"))) ? xaSbPut(nm, ad, avals) : avals);
    return xaAirVAddArenaDsts(tail(dsts), ad, a2, k2);
  }
}

/** Reports verifier errors whenever an instruction or terminator references an arena val killed by h.arena.exit. */
export function xaAirVCheckKilledVars(vars: unknown, killed: unknown, emitP: unknown, fnName: unknown, blkName: unknown, src: unknown, errs: unknown): unknown {
  if (((emitP === null) || (vars === null))) {
    return errs;
  } else {
    const vn = head(vars);
    if ((!(al_truthy(xaSbHasP(vn, killed))))) {
      return xaAirVCheckKilledVars(tail(vars), killed, emitP, fnName, blkName, src, errs);
    } else {
      return xaAirVCheckKilledVars(tail(vars), killed, emitP, fnName, blkName, src, xaAirVPushErr(errs, fnName, blkName, src, ("Use of killed arena val " + (al_str(vn) + " after h.arena.exit"))));
    }
  }
}

/** Steps arena-lifetime tracking across a block, killing values on h.arena.exit and collecting handler snapshots. */
export function xaAirVStepArenaInsts(insts: unknown, i: unknown, n: unknown, rstk: unknown, avals: unknown, killed: unknown, orderedVars: unknown, blkidx: unknown, emitP: unknown, fnName: unknown, blkName: unknown, errs: unknown, handlerOuts: unknown): unknown {
  if ((i >= n)) {
    return [rstk, avals, killed, errs, handlerOuts];
  } else {
    const inst = xaAirVInstAt(insts, i);
    const op = xaAirInstOp(inst);
    const opstr = al_str(op);
    const flags = xaAirVOpFlags(xaAirOpInfo(op));
    const dsts = xaAirInstDsts(inst);
    const src = xaAirInstSrc(inst);
    const ad = xaAirVStackArenaDepth(rstk, 0n);
    const e1 = xaAirVCheckKilledVars(xaAirVInstVars(inst), killed, emitP, fnName, blkName, src, errs);
    const cf = xaAirVStackCatchFrame(rstk);
    const nh1 = (
      ((!(cf === null)) && (!(nth(1n, cf) === null)) && al_truthy(xaAirVAnyCallOpP(opstr)))
        ? (() => {
          const hid = nth(1n, cf);
          const hAd = xaAirVStackCatchArenaDepth(rstk);
          const akeys = (((avals === null) || (al_len(avals) === 0n)) ? null : mapKeys(avals));
          const kres = xaAirVKillArenaAbove(akeys, avals, killed, hAd);
          return cons([[[hid, null, true]], head(kres), tail(kres)], handlerOuts);
        })()
        : handlerOuts
    );
    if (((!((flags & 128n) === 0n)) || al_equal(opstr, "h.catch.enter"))) {
      const hedges = xaAirVInstHandlerEdgesArgs(xaAirInstArgs(inst), blkidx, null);
      const akeys = (((avals === null) || (al_len(avals) === 0n)) ? null : mapKeys(avals));
      const res = xaAirVKillArenaAbove(akeys, avals, killed, ad);
      const hout = [hedges, head(res), tail(res)];
      const dk = xaAirVAddArenaDsts(dsts, ad, avals, killed);
      const hid = (pairp(hedges) ? head(head(hedges)) : null);
      const nr = cons([sym("catch"), hid, 0n, 0n], rstk);
      return xaAirVStepArenaInsts(insts, al_wrap((i + 1n)), n, nr, head(dk), tail(dk), orderedVars, blkidx, emitP, fnName, blkName, e1, cons(hout, nh1));
    } else if (((!((flags & 256n) === 0n)) || al_equal(opstr, "h.catch.exit"))) {
      const nr = (
        (pairp(rstk) && pairp(head(rstk)) && al_eq(head(head(rstk)), sym("catch")))
          ? tail(rstk)
          : rstk
      );
      const nad = xaAirVStackArenaDepth(nr, 0n);
      const dk = xaAirVAddArenaDsts(dsts, nad, avals, killed);
      return xaAirVStepArenaInsts(insts, al_wrap((i + 1n)), n, nr, head(dk), tail(dk), orderedVars, blkidx, emitP, fnName, blkName, e1, nh1);
    } else if (((!((flags & 32n) === 0n)) || al_equal(opstr, "h.arena.enter"))) {
      const nr = cons(sym("arena"), rstk);
      const nad = al_wrap((ad + 1n));
      const dk = xaAirVAddArenaDsts(dsts, nad, avals, killed);
      return xaAirVStepArenaInsts(insts, al_wrap((i + 1n)), n, nr, head(dk), tail(dk), orderedVars, blkidx, emitP, fnName, blkName, e1, nh1);
    } else if (((!((flags & 64n) === 0n)) || al_equal(opstr, "h.arena.exit"))) {
      const nr = ((pairp(rstk) && al_eq(head(rstk), sym("arena"))) ? tail(rstk) : rstk);
      const nad = xaAirVStackArenaDepth(nr, 0n);
      const akeys = (((avals === null) || (al_len(avals) === 0n)) ? null : mapKeys(avals));
      const kres = xaAirVKillArenaAbove(akeys, avals, killed, nad);
      const dk = xaAirVAddArenaDsts(dsts, nad, head(kres), tail(kres));
      return xaAirVStepArenaInsts(insts, al_wrap((i + 1n)), n, nr, head(dk), tail(dk), orderedVars, blkidx, emitP, fnName, blkName, e1, nh1);
    } else {
      const dk = xaAirVAddArenaDsts(dsts, ad, avals, killed);
      return xaAirVStepArenaInsts(insts, al_wrap((i + 1n)), n, rstk, head(dk), tail(dk), orderedVars, blkidx, emitP, fnName, blkName, e1, nh1);
    }
  }
}

/** Joins two arena-depth maps at a merge point by taking the maximum (deepest) arena depth per value. */
export function xaAirVMergeArenaValsLoop(keys: unknown, m1: unknown, m2: unknown, acc: unknown): unknown {
  if ((keys === null)) {
    return acc;
  } else {
    const k = head(keys);
    const v1 = xaSbGetVal(k, m1);
    const v2 = xaSbGetVal(k, m2);
    if (((v1 === null) && (v2 === null))) {
      return xaAirVMergeArenaValsLoop(tail(keys), m1, m2, acc);
    } else if ((v1 === null)) {
      return xaAirVMergeArenaValsLoop(tail(keys), m1, m2, xaSbPut(k, v2, acc));
    } else if ((v2 === null)) {
      return xaAirVMergeArenaValsLoop(tail(keys), m1, m2, xaSbPut(k, v1, acc));
    } else {
      const v = ((v1 >= v2) ? v1 : v2);
      return xaAirVMergeArenaValsLoop(tail(keys), m1, m2, xaSbPut(k, v, acc));
    }
  }
}

/** Checks key-by-key depth equality between two arena-value depth maps of equal size. */
export function xaAirVArenaValsEqLoop(keys: unknown, m1: unknown, m2: unknown): unknown {
  if ((keys === null)) {
    return true;
  } else {
    const k = head(keys);
    const v1 = xaSbGetVal(k, m1);
    const v2 = xaSbGetVal(k, m2);
    if (((v1 === null) && (v2 === null))) {
      return xaAirVArenaValsEqLoop(tail(keys), m1, m2);
    } else if (((v1 === null) || (v2 === null))) {
      return null;
    } else if ((v1 === v2)) {
      return xaAirVArenaValsEqLoop(tail(keys), m1, m2);
    } else {
      return null;
    }
  }
}

/** Tests whether two arena-value depth maps are identical for dataflow fixpoint convergence. */
export function xaAirVArenaValsEqP(m1: unknown, m2: unknown, orderedVars: unknown): unknown {
  const n1 = ((m1 === null) ? 0n : al_len(m1));
  const n2 = ((m2 === null) ? 0n : al_len(m2));
  if ((!(n1 === n2))) {
    return null;
  } else if ((n1 === 0n)) {
    return true;
  } else {
    return xaAirVArenaValsEqLoop(mapKeys(m1), m1, m2);
  }
}

/** Transfers arena-depth and killed status from edge arguments to a successor block's parameters. */
export function xaAirVArenaEdgeParams(argOps: unknown, params: unknown, tbAd: unknown, aout: unknown, kout: unknown, aacc: unknown, kacc: unknown): unknown {
  if (((argOps === null) || (params === null))) {
    return cons(aacc, kacc);
  } else {
    const aop = head(argOps);
    const bp = head(params);
    const bnm = xaAirVParamName(bp);
    const bty = xaAirVParamType(bp);
    if (al_eq(xaAirVOpTag(aop), sym("var"))) {
      const anm = xaAirVOpArg1(aop);
      const k2 = ((!(al_truthy(xaSbHasP(anm, kout)))) ? kacc : xaSbPut(bnm, true, kacc));
      const ad = xaSbGetVal(anm, aout);
      const a2 = ((al_truthy(xaAirVTypeIsP(bty, "val")) && (!(ad === null))) ? xaSbPut(bnm, ad, aacc) : aacc);
      return xaAirVArenaEdgeParams(tail(argOps), tail(params), tbAd, aout, kout, a2, k2);
    } else {
      return xaAirVArenaEdgeParams(tail(argOps), tail(params), tbAd, aout, kout, aacc, kacc);
    }
  }
}

/** Propagates arena-value and killed sets across outgoing CFG edges, enqueuing successors on changes. */
export function xaAirVPropArenaEdges(edges: unknown, aout: unknown, kout: unknown, blocks: unknown, rstackM: unknown, ainM: unknown, kinM: unknown, wl: unknown, inWl: unknown, orderedVars: unknown): unknown {
  if ((edges === null)) {
    return [ainM, kinM, wl, inWl];
  } else {
    const ed = head(edges);
    const tb = head(ed);
    const argOps = nth(1n, ed);
    const tblk = xaAirVBlkAt(blocks, tb);
    const tparams = xaAirBlkParams(tblk);
    const rh = xaSbGet(tb, rstackM);
    const tbAd = ((rh === null) ? 0n : xaAirVStackArenaDepth(tail(rh), 0n));
    const aclean = xaAirVSetDelParams(tparams, aout);
    const kclean = xaAirVSetDelParams(tparams, kout);
    const ep = xaAirVArenaEdgeParams(argOps, tparams, tbAd, aout, kout, aclean, kclean);
    const edgeA = head(ep);
    const edgeK = tail(ep);
    const oldAh = xaSbGet(tb, ainM);
    const oldKh = xaSbGet(tb, kinM);
    const seenP = al_bool((!(oldAh === null)));
    const newA = ((seenP === null) ? edgeA : (((tail(oldAh) === null) || (al_len(tail(oldAh)) === 0n)) ? edgeA : (((edgeA === null) || (al_len(edgeA) === 0n)) ? tail(oldAh) : xaAirVMergeArenaValsLoop(mapKeys(edgeA), tail(oldAh), edgeA, tail(oldAh)))));
    const newK = ((seenP === null) ? edgeK : xaAirVSetUnion(tail(oldKh), edgeK, orderedVars));
    const changed = (
      (seenP === null)
        ? true
        : (
          (!(al_truthy(xaAirVArenaValsEqP(tail(oldAh), newA, orderedVars))))
            ? true
            : xaAirVSetGrewP(tail(oldKh), newK)
        )
    );
    const wp = (al_truthy(changed) ? xaAirVWlPush(tb, wl, inWl) : cons(wl, inWl));
    return xaAirVPropArenaEdges(tail(edges), aout, kout, blocks, rstackM, xaSbPut(tb, newA, ainM), xaSbPut(tb, newK, kinM), head(wp), tail(wp), orderedVars);
  }
}

/** Propagates mid-block catch/call arena snapshots to handler targets during arena dataflow. */
export function xaAirVPropArenaHandlers(houts: unknown, blocks: unknown, rstackM: unknown, ainM: unknown, kinM: unknown, wl: unknown, inWl: unknown, orderedVars: unknown): unknown {
  if ((houts === null)) {
    return [ainM, kinM, wl, inWl];
  } else {
    const ho = head(houts);
    const res = xaAirVPropArenaEdges(head(ho), nth(1n, ho), nth(2n, ho), blocks, rstackM, ainM, kinM, wl, inWl, orderedVars);
    return xaAirVPropArenaHandlers(tail(houts), blocks, rstackM, head(res), nth(1n, res), nth(2n, res), nth(3n, res), orderedVars);
  }
}

/** Forward fixpoint dataflow computing may-be-arena-allocated and may-be-killed value sets across blocks. */
export function xaAirVArenaDfLoop(wl: unknown, inWl: unknown, blocks: unknown, blkidx: unknown, rstackM: unknown, ainM: unknown, kinM: unknown, orderedVars: unknown): unknown {
  if ((wl === null)) {
    return cons(ainM, kinM);
  } else {
    const b = head(wl);
    const remWl = tail(wl);
    const remIwl = xaAirVSetDel(b, inWl);
    const rh = xaSbGet(b, rstackM);
    if ((rh === null)) {
      return xaAirVArenaDfLoop(remWl, remIwl, blocks, blkidx, rstackM, ainM, kinM, orderedVars);
    } else {
      const rstk = tail(rh);
      const blk = xaAirVBlkAt(blocks, b);
      const insts = xaAirBlkInsts(blk);
      const ai = (() => {
        const h = xaSbGet(b, ainM);
        if ((h === null)) {
          return new Map();
        } else {
          return tail(h);
        }
      })();
      const ki = (() => {
        const h = xaSbGet(b, kinM);
        if ((h === null)) {
          return new Map();
        } else {
          return tail(h);
        }
      })();
      const sres = xaAirVStepArenaInsts(insts, 0n, xaAirVNinsts(insts), rstk, ai, ki, orderedVars, blkidx, null, null, null, null, null);
      const orstk = head(sres);
      const aout = nth(1n, sres);
      const kout = nth(2n, sres);
      const houts0 = nth(4n, sres);
      const term = xaAirBlkTerm(blk);
      const cf = xaAirVStackCatchFrame(orstk);
      const houts = (
        ((!(term === null)) &&
          (!(cf === null)) &&
          (!(nth(1n, cf) === null)) &&
          al_equal(al_str(xaAirTermOp(term)), "h.catch-ret"))
          ? (() => {
            const hid = nth(1n, cf);
            const hAd = xaAirVStackCatchArenaDepth(orstk);
            const akeys = (((aout === null) || (al_len(aout) === 0n)) ? null : mapKeys(aout));
            const kres = xaAirVKillArenaAbove(akeys, aout, kout, hAd);
            return cons([[[hid, null, true]], head(kres), tail(kres)], houts0);
          })()
          : houts0
      );
      const tedges = ((term === null) ? null : xaAirVTermEdgesLoop(xaAirTermArgs(term), blkidx, null));
      const p1 = xaAirVPropArenaEdges(tedges, aout, kout, blocks, rstackM, ainM, kinM, remWl, remIwl, orderedVars);
      const p2 = xaAirVPropArenaHandlers(houts, blocks, rstackM, head(p1), nth(1n, p1), nth(2n, p1), nth(3n, p1), orderedVars);
      return xaAirVArenaDfLoop(nth(2n, p2), nth(3n, p2), blocks, blkidx, rstackM, head(p2), nth(1n, p2), orderedVars);
    }
  }
}

/** Emits final use-after-h.arena.exit diagnostics across all blocks using the converged arena dataflow result. */
export function xaAirVArenaEmitBlks(blocks: unknown, b: unknown, nb: unknown, rstackM: unknown, ainM: unknown, kinM: unknown, orderedVars: unknown, blkidx: unknown, fnName: unknown, errs: unknown): unknown {
  if ((b >= nb)) {
    return errs;
  } else {
    const rh = xaSbGet(b, rstackM);
    const rstk = ((rh === null) ? null : tail(rh));
    const blk = xaAirVBlkAt(blocks, b);
    const bname = xaAirBlkName(blk);
    const insts = xaAirBlkInsts(blk);
    const ai = (() => {
      const h = xaSbGet(b, ainM);
      if ((h === null)) {
        return new Map();
      } else {
        return tail(h);
      }
    })();
    const ki = (() => {
      const h = xaSbGet(b, kinM);
      if ((h === null)) {
        return new Map();
      } else {
        return tail(h);
      }
    })();
    const sres = xaAirVStepArenaInsts(insts, 0n, xaAirVNinsts(insts), rstk, ai, ki, orderedVars, blkidx, true, fnName, bname, errs, null);
    const kout = nth(2n, sres);
    const e1 = nth(3n, sres);
    const term = xaAirBlkTerm(blk);
    const e2 = (
      (term === null)
        ? e1
        : xaAirVCheckKilledVars(xaAirVTermVars(term), kout, true, fnName, bname, xaAirTermSrc(term), e1)
    );
    return xaAirVArenaEmitBlks(blocks, al_wrap((b + 1n)), nb, rstackM, ainM, kinM, orderedVars, blkidx, fnName, e2);
  }
}

/** Checks unreachable blocks in isolation for non-LIFO region ops and ret/tailcall with open regions. */
export function xaAirVCheckUnreachRegions(blocks: unknown, b: unknown, nb: unknown, rstackM: unknown, blkidx: unknown, succsM: unknown, valtbl: unknown, fnName: unknown, errs: unknown): unknown {
  if ((b >= nb)) {
    return errs;
  } else if (al_truthy(xaSbHasP(b, rstackM))) {
    return xaAirVCheckUnreachRegions(blocks, al_wrap((b + 1n)), nb, rstackM, blkidx, succsM, valtbl, fnName, errs);
  } else {
    const blk = xaAirVBlkAt(blocks, b);
    const bname = xaAirBlkName(blk);
    const insts = xaAirBlkInsts(blk);
    const sres = xaAirVStepRegionInsts(insts, 0n, xaAirVNinsts(insts), b, null, blocks, blkidx, succsM, valtbl, fnName, bname, errs, null);
    const orstk = head(sres);
    const e1 = nth(1n, sres);
    const term = xaAirBlkTerm(blk);
    const e2 = (
      (term === null)
        ? e1
        : (() => {
          const top = al_str(xaAirTermOp(term));
          const tsrc = xaAirTermSrc(term);
          if ((al_equal(top, "ret") && (!(orstk === null)))) {
            return xaAirVPushErr(e1, fnName, bname, tsrc, "ret with non-empty catch/arena region stack");
          } else if ((al_truthy(xaAirVTailcallOpP(top)) && (!(orstk === null)))) {
            return xaAirVPushErr(e1, fnName, bname, tsrc, (top + " illegal inside catch/arena region"));
          } else {
            return e1;
          }
        })()
    );
    return xaAirVCheckUnreachRegions(blocks, al_wrap((b + 1n)), nb, rstackM, blkidx, succsM, valtbl, fnName, e2);
  }
}

/** Orchestrates LIFO catch/arena stack verification and (when arena ops exist) arena lifetime kill checking. */
export function xaAirVCheckRegionsCfg(fn: unknown, orderedVars: unknown, checkArenaP: unknown, succsM: unknown, errs: unknown): unknown {
  const blocks = xaAirFnBlocks(fn);
  const nb = xaAirVNblks(blocks);
  const blkidx = xaAirFnBlkidx(fn);
  const valtbl = xaAirFnValtbl(fn);
  const fnName = xaAirFnName(fn);
  const dres = xaAirVRegionDepthLoop([0n], xaSbPut(0n, true, new Map()), blocks, blkidx, succsM, valtbl, xaSbPut(0n, null, new Map()), fnName, errs);
  const rstackM = head(dres);
  const e1 = tail(dres);
  const e2 = xaAirVCheckUnreachRegions(blocks, 0n, nb, rstackM, blkidx, succsM, valtbl, fnName, e1);
  if ((checkArenaP === null)) {
    return cons(rstackM, e2);
  } else {
    const ares = xaAirVArenaDfLoop([0n], xaSbPut(0n, true, new Map()), blocks, blkidx, rstackM, xaSbPut(0n, new Map(), new Map()), xaSbPut(0n, new Map(), new Map()), orderedVars);
    return cons(
      rstackM,
      xaAirVArenaEmitBlks(blocks, 0n, nb, rstackM, head(ares), tail(ares), orderedVars, blkidx, fnName, e2)
    );
  }
}

/** Builds the CFG and runs region verification with optional arena-kill checking. */
export function xaAirVCheckRegionsExt(fn: unknown, orderedVars: unknown, checkArenaP: unknown, errs: unknown): unknown {
  const blocks = xaAirFnBlocks(fn);
  const nb = xaAirVNblks(blocks);
  const blkidx = xaAirFnBlkidx(fn);
  const cfg = xaAirVBuildCfgLoop(blocks, 0n, nb, blkidx, new Map(), new Map(), new Map(), new Map(), new Map());
  return xaAirVCheckRegionsCfg(fn, orderedVars, checkArenaP, nth(1n, cfg), errs);
}

/** Runs full catch/arena region and arena-kill verification on a function. */
export function xaAirVCheckRegions(fn: unknown, orderedVars: unknown, errs: unknown): unknown {
  return xaAirVCheckRegionsExt(fn, orderedVars, true, errs);
}

/** Tests whether any var operand in an argument list is present in a taint or tracking map. */
export function xaAirVArgsAnyInMapP(args: unknown, m: unknown): unknown {
  if ((args === null)) {
    return null;
  } else {
    const a = head(args);
    if ((al_eq(xaAirVOpTag(a), sym("var")) && al_truthy(xaSbHasP(xaAirVOpArg1(a), m)))) {
      return true;
    } else {
      return xaAirVArgsAnyInMapP(tail(args), m);
    }
  }
}

/** Tests whether an instruction introduces or propagates a raw heap ptr (l.addr/l.alloc or tainted ptr input). */
export function xaAirVInstDefinesHeapPtrP(inst: unknown, hptrs: unknown): unknown {
  const dsts = xaAirInstDsts(inst);
  const opstr = al_str(xaAirInstOp(inst));
  if ((dsts === null)) {
    return null;
  } else if ((al_equal(opstr, "l.addr") || al_equal(opstr, "l.alloc") || al_equal(opstr, "l.alloc.fill"))) {
    return true;
  } else if (al_truthy(xaAirVTypeIsP(xaAirVDstType(head(dsts)), "ptr"))) {
    return xaAirVArgsAnyInMapP(xaAirInstArgs(inst), hptrs);
  } else {
    return null;
  }
}

/** Scans a block's instructions to taint newly defined heap-derived ptr SSA values. */
export function xaAirVHeapPtrInsts(insts: unknown, i: unknown, n: unknown, m: unknown, changed: unknown): unknown {
  if ((i >= n)) {
    return cons(m, changed);
  } else {
    const inst = xaAirVInstAt(insts, i);
    const dsts = xaAirInstDsts(inst);
    if ((pairp(dsts) && al_truthy(xaAirVInstDefinesHeapPtrP(inst, m)))) {
      const dnm = xaAirVDstName(head(dsts));
      if ((!(al_truthy(xaSbHasP(dnm, m))))) {
        return xaAirVHeapPtrInsts(insts, al_wrap((i + 1n)), n, xaSbPut(dnm, true, m), true);
      } else {
        return xaAirVHeapPtrInsts(insts, al_wrap((i + 1n)), n, m, changed);
      }
    } else {
      return xaAirVHeapPtrInsts(insts, al_wrap((i + 1n)), n, m, changed);
    }
  }
}

/** Propagates heap-pointer taint from CFG edge arguments into successor block parameters. */
export function xaAirVHeapPtrEdgeParams(argOps: unknown, params: unknown, hptrs: unknown, changed: unknown): unknown {
  if (((argOps === null) || (params === null))) {
    return cons(hptrs, changed);
  } else {
    const aop = head(argOps);
    const pname = xaAirVParamName(head(params));
    if ((al_eq(xaAirVOpTag(aop), sym("var")) &&
      al_truthy(xaSbHasP(xaAirVOpArg1(aop), hptrs)) &&
      (!(al_truthy(xaSbHasP(pname, hptrs)))))) {
      return xaAirVHeapPtrEdgeParams(tail(argOps), tail(params), xaSbPut(pname, true, hptrs), true);
    } else {
      return xaAirVHeapPtrEdgeParams(tail(argOps), tail(params), hptrs, changed);
    }
  }
}

/** Propagates heap-pointer taint along all outgoing CFG edges of a block. */
export function xaAirVHeapPtrPropEdges(edges: unknown, blocks: unknown, hptrs: unknown, changed: unknown): unknown {
  if ((edges === null)) {
    return cons(hptrs, changed);
  } else {
    const ed = head(edges);
    const tb = head(ed);
    const tparams = xaAirBlkParams(xaAirVBlkAt(blocks, tb));
    const res = xaAirVHeapPtrEdgeParams(nth(1n, ed), tparams, hptrs, changed);
    return xaAirVHeapPtrPropEdges(tail(edges), blocks, head(res), tail(res));
  }
}

/** Iterates heap-pointer taint propagation over all blocks and edges until fixpoint. */
export function xaAirVHeapPtrFixpoint(blocks: unknown, b: unknown, nb: unknown, edgesM: unknown, hptrs: unknown, changed: unknown): unknown {
  if ((b >= nb)) {
    if ((changed === null)) {
      return hptrs;
    } else {
      return xaAirVHeapPtrFixpoint(blocks, 0n, nb, edgesM, hptrs, null);
    }
  } else {
    const blk = xaAirVBlkAt(blocks, b);
    const insts = xaAirBlkInsts(blk);
    const r1 = xaAirVHeapPtrInsts(insts, 0n, xaAirVNinsts(insts), hptrs, changed);
    const edges = xaSbGetVal(b, edgesM);
    const r2 = xaAirVHeapPtrPropEdges(edges, blocks, head(r1), tail(r1));
    return xaAirVHeapPtrFixpoint(blocks, al_wrap((b + 1n)), nb, edgesM, head(r2), tail(r2));
  }
}

/** Computes the set of all SSA ptr values that may point into the GC-managed heap. */
export function xaAirVComputeHeapPtrs(blocks: unknown, edgesM: unknown): unknown {
  return xaAirVHeapPtrFixpoint(blocks, 0n, xaAirVNblks(blocks), edgesM, new Map(), null);
}

/** Lists low-level store/atomic opcodes that bypass the GC write barrier and require a young base for val stores. */
export function xaAirVWbOpP(opstr: unknown): unknown {
  return (
    al_equal(opstr, "l.store") ||
    (
      al_equal(opstr, "l.storex") ||
      (
        al_equal(opstr, "l.store.rel") ||
        (
          al_equal(opstr, "l.store.sc") ||
          (al_equal(opstr, "l.cas") || (al_equal(opstr, "l.xchg") || al_equal(opstr, "v.store")))
        )
      )
    )
  );
}

/** Extracts the stored value operand(s) from a barrier-less store, l.xchg, or l.cas instruction. */
export function xaAirVWbValOps(opstr: unknown, args: unknown): unknown {
  const hasTy = (pairp(args) && al_eq(xaAirVOpTag(head(args)), sym("imm-type")));
  const rem = (al_truthy(hasTy) ? tail(args) : args);
  if ((al_equal(opstr, "l.store") ||
    al_equal(opstr, "l.store.rel") ||
    al_equal(opstr, "l.store.sc") ||
    al_equal(opstr, "l.xchg"))) {
    if ((pairp(rem) && pairp(tail(tail(rem))))) {
      return [nth(2n, rem)];
    } else {
      return null;
    }
  } else if (al_equal(opstr, "l.cas")) {
    if ((pairp(rem) && pairp(tail(tail(tail(rem)))))) {
      return [nth(2n, rem), nth(3n, rem)];
    } else {
      return null;
    }
  } else if ((al_equal(opstr, "l.storex") || al_equal(opstr, "v.store"))) {
    if (pairp(rem)) {
      return [head(reverse(rem))];
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/** Tests whether any operand in a list has GC-managed val type. */
export function xaAirVAnyOpIsValP(ops: unknown, valtbl: unknown): unknown {
  if ((ops === null)) {
    return null;
  } else if (al_truthy(xaAirVTypeIsP(xaAirVOpType(head(ops), valtbl), "val"))) {
    return true;
  } else {
    return xaAirVAnyOpIsValP(tail(ops), valtbl);
  }
}

/** Rejects barrier-less val stores into a val or heap-ptr base not provably young (requiring l.store.wb). */
export function xaAirVCheckWbInst(inst: unknown, valtbl: unknown, hptrs: unknown, yset: unknown, emitP: unknown, fnName: unknown, blkName: unknown, errs: unknown): unknown {
  if ((emitP === null)) {
    return errs;
  } else {
    const opstr = al_str(xaAirInstOp(inst));
    if ((xaAirVWbOpP(opstr) === null)) {
      return errs;
    } else {
      const args = xaAirInstArgs(inst);
      const hasTy = (pairp(args) && al_eq(xaAirVOpTag(head(args)), sym("imm-type")));
      const mty = (al_truthy(hasTy) ? xaAirVOpArg1(head(args)) : null);
      const rem = (al_truthy(hasTy) ? tail(args) : args);
      const baseOp = (pairp(rem) ? head(rem) : null);
      const valOps = xaAirVWbValOps(opstr, args);
      const isValStore = al_or(xaAirVTypeIsP(mty, "val"), () => xaAirVAnyOpIsValP(valOps, valtbl));
      if (((isValStore === null) || (!(al_eq(xaAirVOpTag(baseOp), sym("var")))))) {
        return errs;
      } else {
        const bname = xaAirVOpArg1(baseOp);
        const bty = xaAirVValType(bname, valtbl);
        const needsYoung = al_or(xaAirVTypeIsP(bty, "val"), () => xaSbHasP(bname, hptrs));
        if ((al_truthy(needsYoung) && (!(al_truthy(xaSbHasP(bname, yset)))))) {
          return xaAirVPushErr(errs, fnName, blkName, xaAirInstSrc(inst), xaCat4("Plain ", opstr, " of val into non-young base ", (al_str(bname) + " (requires l.store.wb)")));
        } else {
          return errs;
        }
      }
    }
  }
}

/** Tests whether an h.refine operand list attempts to assert the young fact. */
export function xaAirVArgsHaveYoungFactP(args: unknown): unknown {
  if ((args === null)) {
    return null;
  } else {
    const a = head(args);
    if ((al_eq(xaAirVOpTag(a), sym("imm-fact")) && al_equal(al_str(xaAirVOpArg1(a)), "young"))) {
      return true;
    } else {
      return xaAirVArgsHaveYoungFactP(tail(args));
    }
  }
}

/** Rejects destinations carrying a young fact not backed by the verifier's recomputed young set. */
export function xaAirVCheckYoungDsts(dsts: unknown, opstr: unknown, args: unknown, valtbl: unknown, instFacts: unknown, yset: unknown, emitP: unknown, fnName: unknown, blkName: unknown, src: unknown, errs: unknown): unknown {
  if (((emitP === null) || (dsts === null))) {
    return errs;
  } else {
    const dname = xaAirVDstName(head(dsts));
    const vfacts = xaAirVValFacts(dname, valtbl);
    const hasY = al_or(
      xaAirVHasFactP(vfacts, "young"),
      () => al_or(
        xaAirVHasFactP(instFacts, "young"),
        () => (al_equal(opstr, "h.refine") ? xaAirVArgsHaveYoungFactP(args) : null)
      )
    );
    if ((al_truthy(hasY) && (!(al_truthy(xaSbHasP(dname, yset)))))) {
      return xaAirVCheckYoungDsts(tail(dsts), opstr, args, valtbl, instFacts, yset, emitP, fnName, blkName, src, xaAirVPushErr(errs, fnName, blkName, src, ("Value " + (al_str(dname) + " carries young fact but is not provably young"))));
    } else {
      return xaAirVCheckYoungDsts(tail(dsts), opstr, args, valtbl, instFacts, yset, emitP, fnName, blkName, src, errs);
    }
  }
}

/** Recomputes provably young values through a block, killing at safepoints/arenas and birthing on small l.alloc. */
export function xaAirVStepYoungInsts(insts: unknown, i: unknown, n: unknown, yset: unknown, valtbl: unknown, hptrs: unknown, fnMap: unknown, privP: unknown, emitP: unknown, fnName: unknown, blkName: unknown, errs: unknown): unknown {
  if ((i >= n)) {
    return cons(yset, errs);
  } else {
    const inst = xaAirVInstAt(insts, i);
    const op = xaAirInstOp(inst);
    const opstr = al_str(op);
    const args = xaAirInstArgs(inst);
    const dsts = xaAirInstDsts(inst);
    const ifacts = xaAirInstFacts(inst);
    const src = xaAirInstSrc(inst);
    const flags = xaAirVOpFlags(xaAirOpInfo(op));
    const e1 = (
      al_truthy(privP)
        ? errs
        : xaAirVCheckWbInst(inst, valtbl, hptrs, yset, emitP, fnName, blkName, errs)
    );
    const killsY = al_or(
      xaAirVSafepointOpP(inst, opstr, flags, fnMap, privP),
      () => (
        al_bool((!((flags & 96n) === 0n))) ||
        (al_equal(opstr, "h.arena.enter") || al_equal(opstr, "h.arena.exit"))
      )
    );
    const y1 = (al_truthy(killsY) ? new Map() : yset);
    const y2 = ((al_equal(opstr, "l.alloc") || al_equal(opstr, "l.alloc.fill")) ? (
      (pairp(dsts) && pairp(args) && al_eq(xaAirVOpTag(head(args)), sym("imm-i")))
        ? (() => {
          const sz = xaAirVOpArg1(head(args));
          if (((sz > 0n) && (sz <= xaAirYoungMax()) && (al_mod(sz, 8n) === 0n))) {
            return xaSbPut(xaAirVDstName(head(dsts)), true, y1);
          } else {
            return y1;
          }
        })()
        : y1
    ) : (al_equal(opstr, "l.tag") ? (
      (pairp(dsts) &&
        pairp(args) &&
        al_eq(xaAirVOpTag(head(args)), sym("var")) &&
        al_truthy(xaSbHasP(xaAirVOpArg1(head(args)), y1)))
        ? xaSbPut(xaAirVDstName(head(dsts)), true, y1)
        : y1
    ) : xaAirVSetDelDsts(dsts, y1)));
    const e2 = xaAirVCheckYoungDsts(dsts, opstr, args, valtbl, ifacts, y2, emitP, fnName, blkName, src, e1);
    return xaAirVStepYoungInsts(insts, al_wrap((i + 1n)), n, y2, valtbl, hptrs, fnMap, privP, emitP, fnName, blkName, e2);
  }
}

/** Propagates provably young membership from CFG edge arguments to successor block parameters. */
export function xaAirVYoungEdgeParams(argOps: unknown, params: unknown, yout: unknown, m: unknown): unknown {
  if (((argOps === null) || (params === null))) {
    return m;
  } else {
    const aop = head(argOps);
    const pname = xaAirVParamName(head(params));
    if ((al_eq(xaAirVOpTag(aop), sym("var")) && al_truthy(xaSbHasP(xaAirVOpArg1(aop), yout)))) {
      return xaAirVYoungEdgeParams(tail(argOps), tail(params), yout, xaSbPut(pname, true, m));
    } else {
      return xaAirVYoungEdgeParams(tail(argOps), tail(params), yout, m);
    }
  }
}

/** Computes the must-be-young set at block entry by intersecting incoming edges (emptying on handler edges). */
export function xaAirVYoungMeetIn(inEdges: unknown, bparams: unknown, youtM: unknown, orderedVars: unknown, acc: unknown, hasAny: unknown): unknown {
  if ((inEdges === null)) {
    if (al_truthy(hasAny)) {
      return acc;
    } else {
      return new Map();
    }
  } else {
    const ed = head(inEdges);
    const pred = head(ed);
    const argOps = nth(1n, ed);
    const handlerP = nth(2n, ed);
    const ph = xaSbGet(pred, youtM);
    if ((ph === null)) {
      return xaAirVYoungMeetIn(tail(inEdges), bparams, youtM, orderedVars, acc, hasAny);
    } else if (al_truthy(handlerP)) {
      return new Map();
    } else {
      const py = tail(ph);
      const cleanPy = xaAirVSetDelParams(bparams, py);
      const edgeY = xaAirVYoungEdgeParams(argOps, bparams, py, cleanPy);
      if ((hasAny === null)) {
        return xaAirVYoungMeetIn(tail(inEdges), bparams, youtM, orderedVars, edgeY, true);
      } else {
        return xaAirVYoungMeetIn(tail(inEdges), bparams, youtM, orderedVars, xaAirVSetInter(acc, edgeY, orderedVars), true);
      }
    }
  }
}

/** Tests whether a block's instruction sequence contains any non-tail call instruction. */
export function xaAirVBlkHasCatchCallP(insts: unknown, i: unknown, n: unknown): unknown {
  if ((i >= n)) {
    return null;
  } else {
    const opstr = al_str(xaAirInstOp(xaAirVInstAt(insts, i)));
    if (al_truthy(xaAirVAnyCallOpP(opstr))) {
      return true;
    } else {
      return xaAirVBlkHasCatchCallP(insts, al_wrap((i + 1n)), n);
    }
  }
}

/** Forward must-analysis worklist computing provably young entry and exit sets across reachable blocks. */
export function xaAirVYoungDfLoop(wl: unknown, inWl: unknown, blocks: unknown, succsM: unknown, inEdgesM: unknown, yinM: unknown, youtM: unknown, valtbl: unknown, hptrs: unknown, fnMap: unknown, privP: unknown, orderedVars: unknown): unknown {
  if ((wl === null)) {
    return cons(yinM, youtM);
  } else {
    const b = head(wl);
    const remWl = tail(wl);
    const remIwl = xaAirVSetDel(b, inWl);
    const blk = xaAirVBlkAt(blocks, b);
    const bparams = xaAirBlkParams(blk);
    const newYin = (
      (b === 0n)
        ? new Map()
        : (() => {
          const ies = xaSbGetVal(b, inEdgesM);
          return xaAirVYoungMeetIn(ies, bparams, youtM, orderedVars, null, null);
        })()
    );
    const oldYinH = xaSbGet(b, yinM);
    const oldYoutH = xaSbGet(b, youtM);
    const needRun = (
      al_bool((oldYoutH === null)) ||
      (
        al_bool((oldYinH === null)) ||
        al_bool((!(al_truthy(xaAirVSetEqP(tail(oldYinH), newYin, orderedVars)))))
      )
    );
    if ((needRun === null)) {
      return xaAirVYoungDfLoop(remWl, remIwl, blocks, succsM, inEdgesM, yinM, youtM, valtbl, hptrs, fnMap, privP, orderedVars);
    } else {
      const insts = xaAirBlkInsts(blk);
      const sres = xaAirVStepYoungInsts(insts, 0n, xaAirVNinsts(insts), newYin, valtbl, hptrs, fnMap, privP, null, null, null, null);
      const newYout = head(sres);
      const succs = xaSbGetVal(b, succsM);
      const wp = (
        ((oldYoutH === null) || (!(al_truthy(xaAirVSetEqP(tail(oldYoutH), newYout, orderedVars)))))
          ? xaAirVWlPushList(succs, remWl, remIwl)
          : cons(remWl, remIwl)
      );
      return xaAirVYoungDfLoop(head(wp), tail(wp), blocks, succsM, inEdgesM, xaSbPut(b, newYin, yinM), xaSbPut(b, newYout, youtM), valtbl, hptrs, fnMap, privP, orderedVars);
    }
  }
}

/** Rejects block parameters carrying a young fact that does not hold on all incoming paths. */
export function xaAirVCheckYoungBlkParams(params: unknown, yin: unknown, valtbl: unknown, fnName: unknown, blkName: unknown, errs: unknown): unknown {
  if ((params === null)) {
    return errs;
  } else {
    const p = head(params);
    const nm = xaAirVParamName(p);
    const pfacts = xaAirVParamFacts(p);
    const vfacts = xaAirVValFacts(nm, valtbl);
    const hasY = al_or(xaAirVHasFactP(pfacts, "young"), () => xaAirVHasFactP(vfacts, "young"));
    if ((al_truthy(hasY) && (!(al_truthy(xaSbHasP(nm, yin)))))) {
      return xaAirVCheckYoungBlkParams(tail(params), yin, valtbl, fnName, blkName, xaAirVPushErr(errs, fnName, blkName, null, ("Parameter " + (al_str(nm) + " carries young fact but is not provably young on all paths"))));
    } else {
      return xaAirVCheckYoungBlkParams(tail(params), yin, valtbl, fnName, blkName, errs);
    }
  }
}

/** Emits young-fact and write-barrier violations across all blocks using converged young entry sets. */
export function xaAirVYoungEmitBlks(blocks: unknown, b: unknown, nb: unknown, rpoNum: unknown, yinM: unknown, valtbl: unknown, hptrs: unknown, fnMap: unknown, privP: unknown, fnName: unknown, errs: unknown): unknown {
  if ((b >= nb)) {
    return errs;
  } else {
    const blk = xaAirVBlkAt(blocks, b);
    const bname = xaAirBlkName(blk);
    const yin = (
      (!(al_truthy(xaSbHasP(b, rpoNum))))
        ? new Map()
        : (() => {
          const h = xaSbGet(b, yinM);
          if ((h === null)) {
            return new Map();
          } else {
            return tail(h);
          }
        })()
    );
    const e1 = xaAirVCheckYoungBlkParams(xaAirBlkParams(blk), yin, valtbl, fnName, bname, errs);
    const insts = xaAirBlkInsts(blk);
    const sres = xaAirVStepYoungInsts(insts, 0n, xaAirVNinsts(insts), yin, valtbl, hptrs, fnMap, privP, true, fnName, bname, e1);
    return xaAirVYoungEmitBlks(blocks, al_wrap((b + 1n)), nb, rpoNum, yinM, valtbl, hptrs, fnMap, privP, fnName, tail(sres));
  }
}

/** Runs the young recomputation dataflow pass and checks young facts and write-barrier invariants. */
export function xaAirVCheckYoungAndWb(fn: unknown, rpo: unknown, rpoNum: unknown, succsM: unknown, inEdgesM: unknown, hptrs: unknown, fnMap: unknown, privP: unknown, orderedVars: unknown, errs: unknown): unknown {
  const blocks = xaAirFnBlocks(fn);
  const nb = xaAirVNblks(blocks);
  const valtbl = xaAirFnValtbl(fn);
  const fnName = xaAirFnName(fn);
  const winit = xaAirVWlInitLoop(rpo, null, new Map());
  const dfres = xaAirVYoungDfLoop(head(winit), tail(winit), blocks, succsM, inEdgesM, new Map(), new Map(), valtbl, hptrs, fnMap, privP, orderedVars);
  return xaAirVYoungEmitBlks(blocks, 0n, nb, rpoNum, head(dfres), valtbl, hptrs, fnMap, privP, fnName, errs);
}

/** Reports Rule P1 violations when an instruction or terminator reads a raw ptr poisoned by a safepoint. */
export function xaAirVCheckP1Vars(vars: unknown, poisoned: unknown, emitP: unknown, fnName: unknown, blkName: unknown, src: unknown, errs: unknown): unknown {
  if (((emitP === null) || (vars === null))) {
    return errs;
  } else {
    const vn = head(vars);
    if ((!(al_truthy(xaSbHasP(vn, poisoned))))) {
      return xaAirVCheckP1Vars(tail(vars), poisoned, emitP, fnName, blkName, src, errs);
    } else {
      return xaAirVCheckP1Vars(tail(vars), poisoned, emitP, fnName, blkName, src, xaAirVPushErr(errs, fnName, blkName, src, ("Rule P1 violation: ptr " + (al_str(vn) + " used after a safepoint"))));
    }
  }
}

/** Reports Rule P1 violations when a live heap ptr is passed to a safepointing external or closure call. */
export function xaAirVCheckP1CallPtrs(vars: unknown, defd: unknown, emitP: unknown, opstr: unknown, fnName: unknown, blkName: unknown, src: unknown, errs: unknown): unknown {
  if (((emitP === null) || (vars === null))) {
    return errs;
  } else {
    const vn = head(vars);
    if ((!(al_truthy(xaSbHasP(vn, defd))))) {
      return xaAirVCheckP1CallPtrs(tail(vars), defd, emitP, opstr, fnName, blkName, src, errs);
    } else {
      return xaAirVCheckP1CallPtrs(tail(vars), defd, emitP, opstr, fnName, blkName, src, xaAirVPushErr(errs, fnName, blkName, src, xaCat4("Rule P1 violation: live heap ptr ", al_str(vn), " passed to safepointing ", opstr)));
    }
  }
}

/** Marks all currently live ptr variables in defd as poisoned upon crossing a GC safepoint. */
export function xaAirVPoisonAll(keys: unknown, defd: unknown, poisoned: unknown): unknown {
  if ((keys === null)) {
    return poisoned;
  } else {
    const k = head(keys);
    if ((!(al_truthy(xaSbHasP(k, defd))))) {
      return xaAirVPoisonAll(tail(keys), defd, poisoned);
    } else {
      return xaAirVPoisonAll(tail(keys), defd, xaSbPut(k, true, poisoned));
    }
  }
}

/** Records newly defined ptr-typed instruction destinations into the live defd set. */
export function xaAirVAddPtrDsts(dsts: unknown, defd: unknown): unknown {
  if ((dsts === null)) {
    return defd;
  } else {
    const d = head(dsts);
    const nd = (
      al_truthy(xaAirVTypeIsP(xaAirVDstType(d), "ptr"))
        ? xaSbPut(xaAirVDstName(d), true, defd)
        : defd
    );
    return xaAirVAddPtrDsts(tail(dsts), nd);
  }
}

/** Propagates safepoint poisoning to ptr destinations derived from already-poisoned operands. */
export function xaAirVPoisonPtrDsts(dsts: unknown, poisoned: unknown): unknown {
  if ((dsts === null)) {
    return poisoned;
  } else {
    const d = head(dsts);
    const np = (
      al_truthy(xaAirVTypeIsP(xaAirVDstType(d), "ptr"))
        ? xaSbPut(xaAirVDstName(d), true, poisoned)
        : poisoned
    );
    return xaAirVPoisonPtrDsts(tail(dsts), np);
  }
}

/**
 * Rule P1 pseudo-root standing for every memory word that may hold a stored raw ptr: a safepoint poisons it like a
 * live SSA ptr, and a ptr reloaded from memory afterwards inherits that poison ("(mem)" is never an AIR SSA name).
 */
export function xaAirVP1MemKey(): unknown {
  return "(mem)";
}

/** True when a store or atomic writes a live SSA ptr (a member of `defd`) into memory. */
export function xaAirVP1StoresPtrP(opstr: unknown, args: unknown, defd: unknown): unknown {
  return (
    al_truthy(xaAirVPtrMemStoreOpP(opstr))
      ? (() => {
        const v = xaAirVLastArg(args);
        return (al_eq(xaAirVOpTag(v), sym("var")) ? xaSbHasP(xaAirVOpArg1(v), defd) : null);
      })()
      : null
  );
}

/** Abstractly executes Rule P1 across a block, poisoning raw ptrs at safepoints and snapshotting catch edges. */
export function xaAirVStepP1Insts(insts: unknown, i: unknown, n: unknown, rstk: unknown, defd: unknown, poisoned: unknown, fnMap: unknown, privP: unknown, orderedVars: unknown, blkidx: unknown, emitP: unknown, fnName: unknown, blkName: unknown, errs: unknown, handlerStates: unknown): unknown {
  if ((i >= n)) {
    return [rstk, defd, poisoned, errs, handlerStates];
  } else {
    const inst = xaAirVInstAt(insts, i);
    const op = xaAirInstOp(inst);
    const opstr = al_str(op);
    const args = xaAirInstArgs(inst);
    const dsts = xaAirInstDsts(inst);
    const src = xaAirInstSrc(inst);
    const flags = xaAirVOpFlags(xaAirOpInfo(op));
    const ivars = xaAirVInstVars(inst);
    const e1 = xaAirVCheckP1Vars(ivars, poisoned, emitP, fnName, blkName, src, errs);
    const spP = xaAirVIsSafepointP(inst, fnMap, privP);
    const isCall = xaAirVAnyCallOpP(opstr);
    const calleeKnown = (
      (al_equal(opstr, "call") || al_equal(opstr, "call.u"))
        ? (() => {
          const cn = xaAirVCalleeName(args);
          return ((!(cn === null)) ? xaSbHasP(cn, fnMap) : null);
        })()
        : null
    );
    const e2 = (
      (al_truthy(spP) && al_truthy(isCall) && (calleeKnown === null))
        ? xaAirVCheckP1CallPtrs(ivars, defd, emitP, opstr, fnName, blkName, src, e1)
        : e1
    );
    const p1 = (
      al_truthy(spP)
        ? (
          ((defd === null) || (al_len(defd) === 0n))
            ? poisoned
            : xaAirVPoisonAll(mapKeys(defd), defd, poisoned)
        )
        : poisoned
    );
    const p2 = xaAirVSetDelDsts(dsts, p1);
    const defdBase = (al_truthy(spP) ? new Map() : defd);
    const d0 = xaAirVAddPtrDsts(dsts, defdBase);
    const d1 = (al_truthy(xaAirVP1StoresPtrP(opstr, args, defd)) ? xaSbPut(xaAirVP1MemKey(), true, d0) : d0);
    const p3 = (
      (al_truthy(xaAirVArgsAnyInMapP(args, poisoned)) ||
        (al_truthy(xaAirVPtrMemLoadOpP(opstr)) && al_truthy(xaSbHasP(xaAirVP1MemKey(), poisoned))))
        ? xaAirVPoisonPtrDsts(dsts, p2)
        : p2
    );
    const cf = xaAirVStackCatchFrame(rstk);
    const isCe = (al_bool((!((flags & 128n) === 0n))) || al_equal(opstr, "h.catch.enter"));
    const needHs = (
      al_truthy(isCe)
        ? isCe
        : ((!(cf === null)) ? ((!(nth(1n, cf) === null)) ? isCall : null) : null)
    );
    const p3Catch = (
      al_truthy(needHs)
        ? (((d1 === null) || (al_len(d1) === 0n)) ? p3 : xaAirVPoisonAll(mapKeys(d1), d1, p3))
        : p3
    );
    const hs1 = (
      ((!(cf === null)) && (!(nth(1n, cf) === null)) && al_truthy(isCall))
        ? (() => {
          const hid = nth(1n, cf);
          return cons([[[hid, null, true]], d1, p3Catch], handlerStates);
        })()
        : handlerStates
    );
    if (al_truthy(isCe)) {
      const hes = xaAirVInstHandlerEdgesArgs(args, blkidx, null);
      const hid = (pairp(hes) ? head(head(hes)) : null);
      const hs2 = cons([hes, d1, p3Catch], hs1);
      const nr = cons([sym("catch"), hid, 0n, 0n], rstk);
      return xaAirVStepP1Insts(insts, al_wrap((i + 1n)), n, nr, d1, p3, fnMap, privP, orderedVars, blkidx, emitP, fnName, blkName, e2, hs2);
    } else if (((!((flags & 256n) === 0n)) || al_equal(opstr, "h.catch.exit"))) {
      const nr = (
        (pairp(rstk) && pairp(head(rstk)) && al_eq(head(head(rstk)), sym("catch")))
          ? tail(rstk)
          : rstk
      );
      return xaAirVStepP1Insts(insts, al_wrap((i + 1n)), n, nr, d1, p3, fnMap, privP, orderedVars, blkidx, emitP, fnName, blkName, e2, hs1);
    } else if (((!((flags & 32n) === 0n)) || al_equal(opstr, "h.arena.enter"))) {
      return xaAirVStepP1Insts(insts, al_wrap((i + 1n)), n, cons(sym("arena"), rstk), d1, p3, fnMap, privP, orderedVars, blkidx, emitP, fnName, blkName, e2, hs1);
    } else if (((!((flags & 64n) === 0n)) || al_equal(opstr, "h.arena.exit"))) {
      const nr = ((pairp(rstk) && al_eq(head(rstk), sym("arena"))) ? tail(rstk) : rstk);
      return xaAirVStepP1Insts(insts, al_wrap((i + 1n)), n, nr, d1, p3, fnMap, privP, orderedVars, blkidx, emitP, fnName, blkName, e2, hs1);
    } else {
      return xaAirVStepP1Insts(insts, al_wrap((i + 1n)), n, rstk, d1, p3, fnMap, privP, orderedVars, blkidx, emitP, fnName, blkName, e2, hs1);
    }
  }
}

/** Transfers live and poisoned ptr status from CFG edge arguments to successor block parameters. */
export function xaAirVP1EdgeParams(argOps: unknown, params: unknown, dout: unknown, pout: unknown, dacc: unknown, pacc: unknown): unknown {
  if (((argOps === null) || (params === null))) {
    return cons(dacc, pacc);
  } else {
    const aop = head(argOps);
    const pname = xaAirVParamName(head(params));
    if (al_eq(xaAirVOpTag(aop), sym("var"))) {
      const anm = xaAirVOpArg1(aop);
      const d2 = ((!(al_truthy(xaSbHasP(anm, dout)))) ? dacc : xaSbPut(pname, true, dacc));
      const p2 = ((!(al_truthy(xaSbHasP(anm, pout)))) ? pacc : xaSbPut(pname, true, pacc));
      return xaAirVP1EdgeParams(tail(argOps), tail(params), dout, pout, d2, p2);
    } else {
      return xaAirVP1EdgeParams(tail(argOps), tail(params), dout, pout, dacc, pacc);
    }
  }
}

/** Propagates Rule P1 defd and poisoned sets along outgoing CFG edges, enqueuing successors on growth. */
export function xaAirVP1PropEdges(edges: unknown, dout: unknown, pout: unknown, blocks: unknown, dinM: unknown, pinM: unknown, wl: unknown, inWl: unknown, orderedVars: unknown): unknown {
  if ((edges === null)) {
    return [dinM, pinM, wl, inWl];
  } else {
    const ed = head(edges);
    const tb = head(ed);
    const argOps = nth(1n, ed);
    const tblk = xaAirVBlkAt(blocks, tb);
    const tparams = xaAirBlkParams(tblk);
    const dclean = xaAirVSetDelParams(tparams, dout);
    const pclean = xaAirVSetDelParams(tparams, pout);
    const ep = xaAirVP1EdgeParams(argOps, tparams, dout, pout, dclean, pclean);
    const edgeD = head(ep);
    const edgeP = tail(ep);
    const oldDh = xaSbGet(tb, dinM);
    const oldPh = xaSbGet(tb, pinM);
    const seenP = al_bool((!(oldDh === null)));
    const newD = ((seenP === null) ? edgeD : xaAirVSetUnion(tail(oldDh), edgeD, orderedVars));
    const newP = ((seenP === null) ? edgeP : xaAirVSetUnion(tail(oldPh), edgeP, orderedVars));
    const changed = (
      (seenP === null)
        ? true
        : al_or(xaAirVSetGrewP(tail(oldDh), newD), () => xaAirVSetGrewP(tail(oldPh), newP))
    );
    const wp = (al_truthy(changed) ? xaAirVWlPush(tb, wl, inWl) : cons(wl, inWl));
    return xaAirVP1PropEdges(tail(edges), dout, pout, blocks, xaSbPut(tb, newD, dinM), xaSbPut(tb, newP, pinM), head(wp), tail(wp), orderedVars);
  }
}

/** Propagates mid-block catch/call Rule P1 states (with live ptrs poisoned) to handler targets. */
export function xaAirVP1PropHandlers(hstates: unknown, blkidx: unknown, blocks: unknown, dinM: unknown, pinM: unknown, wl: unknown, inWl: unknown, orderedVars: unknown): unknown {
  if ((hstates === null)) {
    return [dinM, pinM, wl, inWl];
  } else {
    const hs = head(hstates);
    const raw = head(hs);
    const hedges = (
      (pairp(raw) && pairp(head(raw)) && numberp(head(head(raw))))
        ? raw
        : xaAirVInstHandlerEdgesArgs(raw, blkidx, null)
    );
    const res = xaAirVP1PropEdges(hedges, nth(1n, hs), nth(2n, hs), blocks, dinM, pinM, wl, inWl, orderedVars);
    return xaAirVP1PropHandlers(tail(hstates), blkidx, blocks, head(res), nth(1n, res), nth(2n, res), nth(3n, res), orderedVars);
  }
}

/** Forward fixpoint dataflow computing live and safepoint-poisoned ptr sets across reachable blocks. */
export function xaAirVP1DfLoop(wl: unknown, inWl: unknown, blocks: unknown, blkidx: unknown, rstackM: unknown, dinM: unknown, pinM: unknown, fnMap: unknown, privP: unknown, orderedVars: unknown): unknown {
  if ((wl === null)) {
    return cons(dinM, pinM);
  } else {
    const b = head(wl);
    const remWl = tail(wl);
    const remIwl = xaAirVSetDel(b, inWl);
    const rh = xaSbGet(b, rstackM);
    const rstk = ((rh === null) ? null : tail(rh));
    const blk = xaAirVBlkAt(blocks, b);
    const insts = xaAirBlkInsts(blk);
    const di = (() => {
      const h = xaSbGet(b, dinM);
      if ((h === null)) {
        return new Map();
      } else {
        return tail(h);
      }
    })();
    const pi = (() => {
      const h = xaSbGet(b, pinM);
      if ((h === null)) {
        return new Map();
      } else {
        return tail(h);
      }
    })();
    const sres = xaAirVStepP1Insts(insts, 0n, xaAirVNinsts(insts), rstk, di, pi, fnMap, privP, orderedVars, blkidx, null, null, null, null, null);
    const orstk = head(sres);
    const dout = nth(1n, sres);
    const pout = nth(2n, sres);
    const hstates0 = nth(4n, sres);
    const term = xaAirBlkTerm(blk);
    const cf = xaAirVStackCatchFrame(orstk);
    const hstates = (
      ((!(term === null)) &&
        (!(cf === null)) &&
        (!(nth(1n, cf) === null)) &&
        al_equal(al_str(xaAirTermOp(term)), "h.catch-ret"))
        ? (() => {
          const dkeys = (((dout === null) || (al_len(dout) === 0n)) ? null : mapKeys(dout));
          return cons([[[nth(1n, cf), null, true]], dout, xaAirVPoisonAll(dkeys, dout, pout)], hstates0);
        })()
        : hstates0
    );
    const tedges = ((term === null) ? null : xaAirVTermEdgesLoop(xaAirTermArgs(term), blkidx, null));
    const r1 = xaAirVP1PropEdges(tedges, dout, pout, blocks, dinM, pinM, remWl, remIwl, orderedVars);
    const r2 = xaAirVP1PropHandlers(hstates, blkidx, blocks, head(r1), nth(1n, r1), nth(2n, r1), nth(3n, r1), orderedVars);
    return xaAirVP1DfLoop(nth(2n, r2), nth(3n, r2), blocks, blkidx, rstackM, head(r2), nth(1n, r2), fnMap, privP, orderedVars);
  }
}

/** Determines whether a tailcall terminator may trigger GC, honoring callee effects and privileged nogc. */
export function xaAirVTailcallSafepointP(term: unknown, fnMap: unknown, privP: unknown): unknown {
  const opstr = al_str(xaAirTermOp(term));
  const args = xaAirTermArgs(term);
  const attrs = xaAirTermAttrs(term);
  if ((al_equal(opstr, "tailcall") || al_equal(opstr, "tailcall.u"))) {
    const cname = xaAirVCalleeName(args);
    if ((cname === null)) {
      return true;
    } else {
      const callee = xaSbGetVal(cname, fnMap);
      if ((callee === null)) {
        return true;
      } else {
        const ceff = xaAirFnEffects(callee);
        if ((ceff === null)) {
          return null;
        } else {
          return al_bool((!((ceff & 28n) === 0n)));
        }
      }
    }
  } else if (al_equal(opstr, "tailcall.clo")) {
    return true;
  } else if (al_equal(opstr, "tailcall.rt")) {
    const ng = xaAirVGetAttr(attrs, "nogc");
    const aeres = xaAirVAttrEffMask(attrs, 0n, null);
    if ((al_truthy(privP) && (!(ng === null)) && (!(tail(ng) === null)) && ((tail(aeres) & 28n) === 0n))) {
      return null;
    } else {
      return true;
    }
  } else {
    return null;
  }
}

/** Emits final Rule P1 diagnostics for instructions and terminators across all blocks. */
export function xaAirVP1EmitBlks(blocks: unknown, b: unknown, nb: unknown, rpoNum: unknown, rstackM: unknown, dinM: unknown, pinM: unknown, blkidx: unknown, fnMap: unknown, privP: unknown, orderedVars: unknown, fnName: unknown, errs: unknown): unknown {
  if ((b >= nb)) {
    return errs;
  } else {
    const blk = xaAirVBlkAt(blocks, b);
    const bname = xaAirBlkName(blk);
    const insts = xaAirBlkInsts(blk);
    const rh = xaSbGet(b, rstackM);
    const rstk = ((rh === null) ? null : tail(rh));
    const reach = xaSbHasP(b, rpoNum);
    const di = (
      al_truthy(reach)
        ? (() => {
          const h = xaSbGet(b, dinM);
          if ((h === null)) {
            return new Map();
          } else {
            return tail(h);
          }
        })()
        : new Map()
    );
    const pi = (
      al_truthy(reach)
        ? (() => {
          const h = xaSbGet(b, pinM);
          if ((h === null)) {
            return new Map();
          } else {
            return tail(h);
          }
        })()
        : new Map()
    );
    const sres = xaAirVStepP1Insts(insts, 0n, xaAirVNinsts(insts), rstk, di, pi, fnMap, privP, orderedVars, blkidx, true, fnName, bname, errs, null);
    const dout = nth(1n, sres);
    const pout = nth(2n, sres);
    const e1 = nth(3n, sres);
    const term = xaAirBlkTerm(blk);
    if ((term === null)) {
      return xaAirVP1EmitBlks(blocks, al_wrap((b + 1n)), nb, rpoNum, rstackM, dinM, pinM, blkidx, fnMap, privP, orderedVars, fnName, e1);
    } else {
      const tvars = xaAirVTermVars(term);
      const e2 = xaAirVCheckP1Vars(tvars, pout, true, fnName, bname, xaAirTermSrc(term), e1);
      const tcOp = al_str(xaAirTermOp(term));
      const tcKnown = (
        (al_equal(tcOp, "tailcall") || al_equal(tcOp, "tailcall.u"))
          ? (() => {
            const cn = xaAirVCalleeName(xaAirTermArgs(term));
            return ((!(cn === null)) ? xaSbHasP(cn, fnMap) : null);
          })()
          : null
      );
      const e3 = (
        ((tcKnown === null) && al_truthy(xaAirVTailcallSafepointP(term, fnMap, privP)))
          ? xaAirVCheckP1CallPtrs(tvars, dout, true, tcOp, fnName, bname, xaAirTermSrc(term), e2)
          : e2
      );
      return xaAirVP1EmitBlks(blocks, al_wrap((b + 1n)), nb, rpoNum, rstackM, dinM, pinM, blkidx, fnMap, privP, orderedVars, fnName, e3);
    }
  }
}

/** Maps a numeric heap header kind byte (8, 16, 24, 32, 48, or default) to its 3-bit runtime pointer tag. */
export function xaAirVHdrKindTag(kind: unknown): unknown {
  if ((kind === 8n)) {
    return 1n;
  } else if ((kind === 16n)) {
    return 2n;
  } else if ((kind === 24n)) {
    return 3n;
  } else if ((kind === 32n)) {
    return 4n;
  } else if ((kind === 48n)) {
    return 6n;
  } else {
    return 5n;
  }
}

/** Validates that an allocation header's low kind byte matches a defined heap object kind. */
export function xaAirVHdrKindValidP(kind: unknown): unknown {
  return (
    al_bool((kind === 8n)) ||
    (
      al_bool((kind === 16n)) ||
      (
        al_bool((kind === 24n)) ||
        (
          al_bool((kind === 32n)) ||
          (
            al_bool((kind === 40n)) ||
            (
              al_bool((kind === 48n)) ||
              (
                al_bool((kind === 56n)) ||
                (
                  al_bool((kind === 72n)) ||
                  (
                    al_bool((kind === 88n)) ||
                    (
                      al_bool((kind === 104n)) ||
                      (
                        al_bool((kind === 120n)) ||
                        (
                          al_bool((kind === 136n)) ||
                          (
                            al_bool((kind === 152n)) ||
                            (
                              al_bool((kind === 168n)) ||
                              (
                                al_bool((kind === 176n)) ||
                                (
                                  al_bool((kind === 184n)) ||
                                  (
                                    al_bool((kind === 200n)) ||
                                    (
                                      al_bool((kind === 216n)) ||
                                      (al_bool((kind === 208n)) || (al_bool((kind === 232n)) || al_bool((kind === 248n))))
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

/** Identifies heap object header kinds that contain at least one GC-traced `val` field. */
export function xaAirVHdrKindHasValP(kind: unknown): unknown {
  return (
    al_bool((kind === 8n)) ||
    (
      al_bool((kind === 24n)) ||
      (
        al_bool((kind === 32n)) ||
        (
          al_bool((kind === 40n)) ||
          (
            al_bool((kind === 104n)) ||
            (
              al_bool((kind === 120n)) ||
              (
                al_bool((kind === 152n)) ||
                (
                  al_bool((kind === 168n)) ||
                  (al_bool((kind === 176n)) || (al_bool((kind === 200n)) || al_bool((kind === 232n))))
                )
              )
            )
          )
        )
      )
    )
  );
}

/** Validates that an allocation byte size satisfies the exact or minimum size rule for a heap header kind. */
export function xaAirVHdrKindSizeOkP(kind: unknown, sz: unknown): unknown {
  if ((kind === 8n)) {
    return al_bool((sz === 24n));
  } else if (((kind === 40n) || (kind === 72n) || (kind === 216n))) {
    return al_bool((sz === 16n));
  } else if (((kind === 168n) || (kind === 176n))) {
    return al_bool((sz === 24n));
  } else if (((kind === 24n) || (kind === 200n))) {
    return al_bool((sz === 32n));
  } else if ((kind === 48n)) {
    return al_bool((sz >= 24n));
  } else if ((kind === 32n)) {
    return al_bool((sz >= 40n));
  } else if ((kind === 208n)) {
    return al_bool((sz >= 56n));
  } else if (((kind === 16n) ||
    (kind === 56n) ||
    (kind === 88n) ||
    (kind === 104n) ||
    (kind === 120n) ||
    (kind === 136n) ||
    (kind === 152n) ||
    (kind === 184n) ||
    (kind === 232n) ||
    (kind === 248n))) {
    return al_bool((sz >= 16n));
  } else {
    return null;
  }
}

/** Identifies internal runtime header kinds whose allocation is restricted to privileged modules. */
export function xaAirVHdrKindPrivAllocP(kind: unknown): unknown {
  return (
    al_bool((kind === 24n)) ||
    (
      al_bool((kind === 32n)) ||
      (
        al_bool((kind === 168n)) ||
        (
          al_bool((kind === 176n)) ||
          (al_bool((kind === 200n)) || (al_bool((kind === 208n)) || al_bool((kind === 232n))))
        )
      )
    )
  );
}

/** Identifies header kinds with non-`val` payload fields that cannot be initialized solely via `l.alloc.fill`. */
export function xaAirVHdrKindNoFillP(kind: unknown): unknown {
  return al_or(
    xaAirVHdrKindPrivAllocP(kind),
    () => (al_bool((kind === 120n)) || al_bool((kind === 152n)))
  );
}

/** Checks whether a byte range `[off, off + width)` overlaps any GC-traced `val` field for a header kind and size. */
export function xaAirVHdrRangeHitsValP(kind: unknown, hsz: unknown, off: unknown, width: unknown): unknown {
  const end = (off + width);
  if ((kind === 8n)) {
    return (al_bool((off < 24n)) && al_bool((end > 8n)));
  } else if (((kind === 24n) ||
    (kind === 40n) ||
    (kind === 120n) ||
    (kind === 152n) ||
    (kind === 176n) ||
    (kind === 200n))) {
    return (al_bool((off < 16n)) && al_bool((end > 8n)));
  } else if ((kind === 168n)) {
    return (al_bool((off < 24n)) && al_bool((end > 16n)));
  } else if ((kind === 32n)) {
    return (al_bool((off < hsz)) && al_bool((end > 32n)));
  } else if (((kind === 104n) || (kind === 232n))) {
    return (al_bool((off < hsz)) && al_bool((end > 16n)));
  } else {
    return null;
  }
}

/** Extracts the destination base-pointer operand from bulk, indexed, vector, or atomic write ops, or nil. */
export function xaAirVWriteBaseOp(opstr: unknown, args: unknown): unknown {
  if ((al_equal(opstr, "l.memset") || al_equal(opstr, "l.memcpy"))) {
    if (pairp(args)) {
      return head(args);
    } else {
      return null;
    }
  } else if ((al_equal(opstr, "l.storex") ||
    al_equal(opstr, "v.store") ||
    al_equal(opstr, "l.cas") ||
    al_equal(opstr, "l.xadd") ||
    al_equal(opstr, "l.xchg"))) {
    const rem = ((pairp(args) && al_eq(xaAirVOpTag(head(args)), sym("imm-type"))) ? tail(args) : args);
    if (pairp(rem)) {
      return head(rem);
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/** Generates an 8-byte-stepped list of field byte offsets up to a size limit for init checking. */
export function xaAirVSeqOffs(off: unknown, lim: unknown, acc: unknown): unknown {
  if ((off >= lim)) {
    return reverse(acc);
  } else {
    return xaAirVSeqOffs(al_wrap((off + 8n)), lim, cons(off, acc));
  }
}

/** Computes required val field offsets to initialize before l.tag (or fill-only for large variable objects). */
export function xaAirVReqInitOffsets(hdr: unknown): unknown {
  if (((hdr === null) || (!numberp(hdr)) || (hdr < 0n) || (!(al_mod(hdr, 8n) === 0n)))) {
    return null;
  } else {
    const kind = al_mod(hdr, 256n);
    const sz = al_div((hdr - al_mod(hdr, 256n)), 256n);
    if ((kind === 8n)) {
      return [8n, 16n];
    } else if ((kind === 24n)) {
      return [8n];
    } else if ((kind === 40n)) {
      return [8n];
    } else if ((kind === 120n)) {
      return [8n];
    } else if ((kind === 152n)) {
      return [8n];
    } else if ((kind === 168n)) {
      return [16n];
    } else if ((kind === 176n)) {
      return [8n];
    } else if ((kind === 200n)) {
      return [8n];
    } else if ((kind === 32n)) {
      if ((sz > 4096n)) {
        return [sym("fill-only")];
      } else if ((sz >= 40n)) {
        return xaAirVSeqOffs(32n, sz, null);
      } else {
        return null;
      }
    } else if (((kind === 104n) || (kind === 232n))) {
      if ((sz > 4096n)) {
        return [sym("fill-only")];
      } else if ((sz >= 24n)) {
        return xaAirVSeqOffs(16n, sz, null);
      } else {
        return null;
      }
    } else {
      return null;
    }
  }
}

/** Verifies that every required val field offset of an l.alloc pointer was initialized before l.tag. */
export function xaAirVCheckReqOffs(req: unknown, wmap: unknown, anyP: unknown, pname: unknown, fnName: unknown, blkName: unknown, src: unknown, errs: unknown): unknown {
  if ((al_truthy(anyP) || (req === null))) {
    return errs;
  } else if (al_eq(head(req), sym("fill-only"))) {
    return xaAirVPushErr(errs, fnName, blkName, src, ("Large variable-size val allocation " + (al_str(pname) + " requires l.alloc.fill before l.tag")));
  } else {
    const off = head(req);
    if ((!(al_truthy(xaSbHasP(off, wmap))))) {
      return xaAirVCheckReqOffs(tail(req), wmap, anyP, pname, fnName, blkName, src, xaAirVPushErr(errs, fnName, blkName, src, xaCat4(
        "l.alloc ptr ",
        al_str(pname),
        " missing val l.store init at offset ",
        xaCat3(al_str(off), " before l.tag", "")
      )));
    } else {
      return xaAirVCheckReqOffs(tail(req), wmap, anyP, pname, fnName, blkName, src, errs);
    }
  }
}

/** Emits diagnostics for any l.alloc pointers left untagged at a safepoint, catch edge, or exit. */
export function xaAirVEmitUntaggedErrs(keys: unknown, untagged: unknown, msgSfx: unknown, fnName: unknown, blkName: unknown, src: unknown, errs: unknown): unknown {
  if ((keys === null)) {
    return errs;
  } else {
    const k = head(keys);
    if ((!(al_truthy(xaSbHasP(k, untagged))))) {
      return xaAirVEmitUntaggedErrs(tail(keys), untagged, msgSfx, fnName, blkName, src, errs);
    } else {
      return xaAirVEmitUntaggedErrs(tail(keys), untagged, msgSfx, fnName, blkName, src, xaAirVPushErr(errs, fnName, blkName, src, xaCat3("l.alloc result ", al_str(k), msgSfx)));
    }
  }
}

/** Validates constant l.alloc/l.alloc.fill size alignment, header kind validity, and header/size agreement. */
export function xaAirVCheckAllocImmArgs(opstr: unknown, args: unknown, valtbl: unknown, dataMap: unknown, privP: unknown, fnName: unknown, blkName: unknown, src: unknown, errs: unknown): unknown {
  const a0 = (pairp(args) ? nth(0n, args) : null);
  const a1 = ((pairp(args) && pairp(tail(args))) ? nth(1n, args) : null);
  const a2 = ((pairp(args) && pairp(tail(args)) && pairp(tail(tail(args)))) ? nth(2n, args) : null);
  const isFill = al_equal(opstr, "l.alloc.fill");
  const fillValP = (al_truthy(isFill) ? xaAirVOpIsValP(a2, valtbl, dataMap) : null);
  const hasSz = al_eq(xaAirVOpTag(a0), sym("imm-i"));
  const sz = (al_truthy(hasSz) ? xaAirVOpArg1(a0) : null);
  const e1 = (
    (al_truthy(hasSz) && ((sz < 8n) || (!(al_mod(sz, 8n) === 0n))))
      ? xaAirVPushErr(errs, fnName, blkName, src, (opstr + " constant size must be >= 8 and 8-byte aligned"))
      : errs
  );
  const hasHdr = al_eq(xaAirVOpTag(a1), sym("imm-i"));
  const hdr = (al_truthy(hasHdr) ? xaAirVOpArg1(a1) : null);
  if ((hasHdr === null)) {
    if ((privP === null)) {
      return xaAirVPushErr(e1, fnName, blkName, src, (opstr + " requires constant header in unprivileged mode"));
    } else {
      return e1;
    }
  } else if (((hdr < 0n) || (!(al_mod(hdr, 8n) === 0n)))) {
    return xaAirVPushErr(e1, fnName, blkName, src, (opstr + " constant header must be >= 0 and multiple of 8"));
  } else {
    const kind = al_mod(hdr, 256n);
    const hsz = al_div((hdr - kind), 256n);
    const ea = (
      al_truthy(xaAirVHdrKindValidP(kind))
        ? e1
        : xaAirVPushErr(e1, fnName, blkName, src, (opstr + (" unknown header kind " + al_str(kind))))
    );
    const ea2 = (
      (al_truthy(xaAirVHdrKindValidP(kind)) && (!(al_truthy(xaAirVHdrKindSizeOkP(kind, hsz)))))
        ? xaAirVPushErr(ea, fnName, blkName, src, xaCat4(opstr, " header kind ", al_str(kind), (" invalid size " + al_str(hsz))))
        : ea
    );
    const eb = ((al_truthy(hasSz) && (!(hsz === sz))) ? xaAirVPushErr(ea2, fnName, blkName, src, xaCat4(opstr, " header size ", al_str(hsz), (" does not match alloc size " + al_str(sz)))) : (((hasSz === null) && (privP === null)) ? xaAirVPushErr(ea2, fnName, blkName, src, (opstr + " with constant header requires matching constant size")) : ea2));
    const ec = (((privP === null) && al_truthy(xaAirVHdrKindPrivAllocP(kind))) ? xaAirVPushErr(eb, fnName, blkName, src, xaCat4(opstr, " on header kind ", al_str(kind), " requires privileged module")) : (((privP === null) && al_truthy(isFill) && al_truthy(xaAirVHdrKindNoFillP(kind))) ? xaAirVPushErr(eb, fnName, blkName, src, ("l.alloc.fill not allowed on mixed-layout header kind " + al_str(kind))) : eb));
    if ((al_truthy(isFill) &&
      (!al_truthy(fillValP)) &&
      (al_truthy(xaAirVHdrKindHasValP(kind)) || (!(xaAirVReqInitOffsets(hdr) === null))))) {
      return xaAirVPushErr(ec, fnName, blkName, src, ("l.alloc.fill on GC-scanned header kind " + (al_str(kind) + " requires tagged val fill operand")));
    } else if (((privP === null) &&
      al_truthy(isFill) &&
      al_truthy(fillValP) &&
      (!al_truthy(xaAirVHdrKindHasValP(kind))))) {
      return xaAirVPushErr(ec, fnName, blkName, src, ("l.alloc.fill with tagged val fill not allowed on raw header kind " + al_str(kind)));
    } else {
      return ec;
    }
  }
}

/** Validates writes to an untagged unprivileged allocation before `l.tag`, blocking header/OOB/raw-into-val stores. */
export function xaAirVCheckUntaggedStore(opstr: unknown, args: unknown, st: unknown, valtbl: unknown, dataMap: unknown, privP: unknown, fnName: unknown, blkName: unknown, src: unknown, emitP: unknown, errs: unknown): unknown {
  const mops = xaAirVMemOperands(args);
  const mty = nth(0n, mops);
  const offOp = nth(2n, mops);
  const valOp = nth(3n, mops);
  const vty = xaAirVOpType(valOp, valtbl);
  const valStoreOk = (
    al_truthy((al_equal(opstr, "l.store.wb") ? true : ((mty === null) ? true : xaAirVTypeIsP(mty, "val"))))
      ? xaAirVOpIsValP(valOp, valtbl, dataMap)
      : null
  );
  const hdr = head(st);
  const wmap = nth(1n, st);
  const pref = nth(2n, st);
  const hasHdr = (numberp(hdr) && (al_bool((hdr >= 0n)) && al_bool((al_mod(hdr, 8n) === 0n))));
  const kind = (al_truthy(hasHdr) ? al_mod(hdr, 256n) : -1n);
  const hsz = (al_truthy(hasHdr) ? al_div((hdr - kind), 256n) : 0n);
  const tb = ((!(mty === null)) ? xaAirTypeBytes(mty) : ((!(vty === null)) ? xaAirTypeBytes(vty) : 8n));
  const sw = ((tb > 0n) ? tb : 8n);
  if ((!(al_eq(xaAirVOpTag(offOp), sym("imm-i"))))) {
    const e1 = (
      (al_truthy(emitP) && (privP === null))
        ? xaAirVPushErr(errs, fnName, blkName, src, (opstr + " to untagged l.alloc ptr requires constant offset"))
        : errs
    );
    return cons(st, e1);
  } else {
    const off = xaAirVOpArg1(offOp);
    if (((privP === null) && al_truthy(hasHdr) && ((off < 8n) || ((off + sw) > hsz)))) {
      const e1 = (
        al_truthy(emitP)
          ? xaAirVPushErr(errs, fnName, blkName, src, xaCat4(opstr, " to untagged l.alloc ptr offset ", al_str(off), " out of payload bounds"))
          : errs
      );
      return cons(st, e1);
    } else if ((al_truthy(hasHdr) && al_truthy(xaAirVHdrRangeHitsValP(kind, hsz, off, sw)))) {
      if ((al_truthy(valStoreOk) && (sw === 8n) && (al_mod(off, 8n) === 0n))) {
        return cons([hdr, xaSbPut(off, true, wmap), pref], errs);
      } else {
        const e1 = (
          (al_truthy(emitP) && (privP === null))
            ? xaAirVPushErr(errs, fnName, blkName, src, xaCat4(
              opstr,
              " non-val or unaligned write to GC-scanned offset ",
              al_str(off),
              " of untagged l.alloc ptr"
            ))
            : errs
        );
        return cons([hdr, xaAirVSetDel(off, wmap), pref], e1);
      }
    } else if (((privP === null) && al_truthy(hasHdr) && (kind === 104n) && (off < 16n))) {
      if (((off === 8n) &&
        (sw === 8n) &&
        al_truthy(xaAirVTypeIsP(vty, "i64")) &&
        al_eq(xaAirVOpTag(valOp), sym("imm-i")) &&
        (xaAirVOpArg1(valOp) >= 0n) &&
        (xaAirVOpArg1(valOp) <= al_div((hsz - 16n), 8n)))) {
        return cons([hdr, xaSbPut(sym("vec-len-ok"), true, wmap), pref], errs);
      } else {
        const e1 = (
          al_truthy(emitP)
            ? xaAirVPushErr(errs, fnName, blkName, src, (opstr + " to untagged vec length at offset 8 must be constant i64 in 0..(sz-16)/8"))
            : errs
        );
        return cons([hdr, xaAirVSetDel(sym("vec-len-ok"), wmap), pref], e1);
      }
    } else if (al_truthy(valStoreOk)) {
      return cons([hdr, xaSbPut(off, true, wmap), pref], errs);
    } else {
      return cons(st, errs);
    }
  }
}

/** Steps through one block tracking untagged `l.alloc` pointers and checking pre-`l.tag` init and safepoint safety. */
export function xaAirVStepAllocInsts(insts: unknown, i: unknown, n: unknown, rstk: unknown, untagged: unknown, valtbl: unknown, dataMap: unknown, fnMap: unknown, privP: unknown, orderedVars: unknown, emitP: unknown, fnName: unknown, blkName: unknown, errs: unknown): unknown {
  if ((i >= n)) {
    return [rstk, untagged, errs];
  } else {
    const inst = xaAirVInstAt(insts, i);
    const op = xaAirInstOp(inst);
    const opstr = al_str(op);
    const args = xaAirInstArgs(inst);
    const dsts = xaAirInstDsts(inst);
    const src = xaAirInstSrc(inst);
    const flags = xaAirVOpFlags(xaAirOpInfo(op));
    const spP = xaAirVIsSafepointP(inst, fnMap, privP);
    if ((al_equal(opstr, "l.alloc") || al_equal(opstr, "l.alloc.fill"))) {
      const e0 = (
        al_truthy(emitP)
          ? xaAirVCheckAllocImmArgs(opstr, args, valtbl, dataMap, privP, fnName, blkName, src, errs)
          : errs
      );
      const e1 = (
        (al_truthy(emitP) && (al_len(untagged) > 0n))
          ? xaAirVEmitUntaggedErrs(orderedVars, untagged, " not tagged with l.tag before safepoint", fnName, blkName, src, e0)
          : e0
      );
      const u1 = (al_truthy(spP) ? new Map() : untagged);
      const hdr = (
        (pairp(args) && pairp(tail(args)) && al_eq(xaAirVOpTag(nth(1n, args)), sym("imm-i")))
          ? xaAirVOpArg1(nth(1n, args))
          : null
      );
      const prefilled = (
        al_equal(opstr, "l.alloc.fill")
          ? (
            pairp(args)
              ? (
                pairp(tail(args))
                  ? (pairp(tail(tail(args))) ? xaAirVOpIsValP(nth(2n, args), valtbl, dataMap) : null)
                  : null
              )
              : null
          )
          : null
      );
      const u2 = (pairp(dsts) ? xaSbPut(xaAirVDstName(head(dsts)), [hdr, new Map(), prefilled], u1) : u1);
      return xaAirVStepAllocInsts(insts, al_wrap((i + 1n)), n, rstk, u2, valtbl, dataMap, fnMap, privP, orderedVars, emitP, fnName, blkName, e1);
    } else if ((al_equal(opstr, "l.store") ||
      al_equal(opstr, "l.store.rel") ||
      al_equal(opstr, "l.store.sc") ||
      al_equal(opstr, "l.store.wb"))) {
      const mops = xaAirVMemOperands(args);
      const baseOp = nth(1n, mops);
      const bnm = (al_eq(xaAirVOpTag(baseOp), sym("var")) ? xaAirVOpArg1(baseOp) : null);
      const st = ((bnm === null) ? null : xaSbGetVal(bnm, untagged));
      if ((st === null)) {
        return xaAirVStepAllocInsts(insts, al_wrap((i + 1n)), n, rstk, untagged, valtbl, dataMap, fnMap, privP, orderedVars, emitP, fnName, blkName, errs);
      } else {
        const sr = xaAirVCheckUntaggedStore(opstr, args, st, valtbl, dataMap, privP, fnName, blkName, src, emitP, errs);
        const u1 = xaSbPut(bnm, head(sr), untagged);
        return xaAirVStepAllocInsts(insts, al_wrap((i + 1n)), n, rstk, u1, valtbl, dataMap, fnMap, privP, orderedVars, emitP, fnName, blkName, tail(sr));
      }
    } else if (al_equal(opstr, "l.tag")) {
      const pOp = (pairp(args) ? head(args) : null);
      const tOp = ((pairp(args) && pairp(tail(args))) ? nth(1n, args) : null);
      const pname = (al_eq(xaAirVOpTag(pOp), sym("var")) ? xaAirVOpArg1(pOp) : null);
      const st = ((pname === null) ? null : xaSbGetVal(pname, untagged));
      const e1 = (
        ((emitP === null) || (st === null))
          ? errs
          : (() => {
            const hdr = head(st);
            const eTag = (
              (numberp(hdr) &&
                (hdr >= 0n) &&
                (al_mod(hdr, 8n) === 0n) &&
                al_eq(xaAirVOpTag(tOp), sym("imm-i")))
                ? (() => {
                  const kind = al_mod(hdr, 256n);
                  const expTg = xaAirVHdrKindTag(kind);
                  const gotTg = xaAirVOpArg1(tOp);
                  if ((gotTg === expTg)) {
                    return errs;
                  } else {
                    return xaAirVPushErr(errs, fnName, blkName, src, xaCat5(
                      "l.tag tag ",
                      al_str(gotTg),
                      " does not match header kind ",
                      al_str(kind),
                      (" (expected " + (al_str(expTg) + ")"))
                    ));
                  }
                })()
                : errs
            );
            const eVlen = (
              ((privP === null) &&
                numberp(hdr) &&
                (hdr >= 0n) &&
                (al_mod(hdr, 8n) === 0n) &&
                (al_mod(hdr, 256n) === 104n) &&
                (!(al_truthy(xaSbHasP(sym("vec-len-ok"), nth(1n, st))))))
                ? xaAirVPushErr(eTag, fnName, blkName, src, ("vec allocation " + (al_str(pname) + " missing valid i64 length store at offset 8 before l.tag")))
                : eTag
            );
            const req = (al_truthy(nth(2n, st)) ? null : xaAirVReqInitOffsets(hdr));
            return xaAirVCheckReqOffs(req, nth(1n, st), nth(2n, st), pname, fnName, blkName, src, eVlen);
          })()
      );
      const u1 = ((pname === null) ? untagged : xaAirVSetDel(pname, untagged));
      return xaAirVStepAllocInsts(insts, al_wrap((i + 1n)), n, rstk, u1, valtbl, dataMap, fnMap, privP, orderedVars, emitP, fnName, blkName, e1);
    } else {
      const wbase = ((al_truthy(emitP) && (privP === null)) ? xaAirVWriteBaseOp(opstr, args) : null);
      const e0 = (
        ((!(wbase === null)) &&
          al_eq(xaAirVOpTag(wbase), sym("var")) &&
          al_truthy(xaSbHasP(xaAirVOpArg1(wbase), untagged)))
          ? xaAirVPushErr(errs, fnName, blkName, src, xaCat3("Illegal ", opstr, " on untagged l.alloc ptr before l.tag"))
          : errs
      );
      const isCe = (al_bool((!((flags & 128n) === 0n))) || al_equal(opstr, "h.catch.enter"));
      const inCatch = al_bool((!(xaAirVStackCatchFrame(rstk) === null)));
      const isCatchCall = (al_truthy(inCatch) ? xaAirVAnyCallOpP(opstr) : null);
      const e1 = (
        (al_truthy(emitP) &&
          (al_truthy(spP) || al_truthy(isCe) || al_truthy(isCatchCall)) &&
          (al_len(untagged) > 0n))
          ? xaAirVEmitUntaggedErrs(orderedVars, untagged, (
            (al_truthy(isCe) || al_truthy(isCatchCall))
              ? " not tagged with l.tag before catch handler edge"
              : " not tagged with l.tag before safepoint"
          ), fnName, blkName, src, e0)
          : e0
      );
      const nr = (al_truthy(isCe) ? cons([sym("catch"), null, 0n, 0n], rstk) : (((!((flags & 256n) === 0n)) || al_equal(opstr, "h.catch.exit")) ? (
        (pairp(rstk) && pairp(head(rstk)) && al_eq(head(head(rstk)), sym("catch")))
          ? tail(rstk)
          : rstk
      ) : (((!((flags & 32n) === 0n)) || al_equal(opstr, "h.arena.enter")) ? cons(sym("arena"), rstk) : (((!((flags & 64n) === 0n)) || al_equal(opstr, "h.arena.exit")) ? ((pairp(rstk) && al_eq(head(rstk), sym("arena"))) ? tail(rstk) : rstk) : rstk))));
      const u1 = (al_truthy(spP) ? new Map() : xaAirVSetDelDsts(dsts, untagged));
      return xaAirVStepAllocInsts(insts, al_wrap((i + 1n)), n, nr, u1, valtbl, dataMap, fnMap, privP, orderedVars, emitP, fnName, blkName, e1);
    }
  }
}

/** Intersects two initialized-offset maps so only offsets written on all incoming paths stay proven. */
export function xaAirVAllocMergeWmapLoop(offs: unknown, w1: unknown, w2: unknown, acc: unknown): unknown {
  if ((offs === null)) {
    return acc;
  } else {
    const off = head(offs);
    if ((al_truthy(xaSbHasP(off, w1)) && al_truthy(xaSbHasP(off, w2)))) {
      return xaAirVAllocMergeWmapLoop(tail(offs), w1, w2, xaSbPut(off, true, acc));
    } else {
      return xaAirVAllocMergeWmapLoop(tail(offs), w1, w2, acc);
    }
  }
}

/** Tests equality between two initialized-offset sets for allocation dataflow convergence. */
export function xaAirVAllocWmapEqP(w1: unknown, w2: unknown): unknown {
  const n1 = al_len(w1);
  const n2 = al_len(w2);
  if ((!(n1 === n2))) {
    return null;
  } else if ((n1 === 0n)) {
    return true;
  } else {
    return al_bool((al_len(xaAirVAllocMergeWmapLoop(mapKeys(w1), w1, w2, new Map())) === n1));
  }
}

/** Merges two (hdr wmap prefilled) tracking records for the same untagged allocation at a CFG join. */
export function xaAirVAllocMergeOne(st1: unknown, st2: unknown): unknown {
  const hdr = (al_equal(head(st1), head(st2)) ? head(st1) : null);
  const w1 = nth(1n, st1);
  const w2 = nth(1n, st2);
  const w = xaAirVAllocMergeWmapLoop(mapKeys(w1), w1, w2, new Map());
  const anyp = (al_truthy(nth(2n, st1)) ? nth(2n, st2) : null);
  return [hdr, w, anyp];
}

/** Joins two untagged-allocation maps at a merge point, combining records for shared pointers. */
export function xaAirVAllocMergeLoop(keys: unknown, u1: unknown, u2: unknown, acc: unknown): unknown {
  if ((keys === null)) {
    return acc;
  } else {
    const k = head(keys);
    const s1 = xaSbGetVal(k, u1);
    const s2 = xaSbGetVal(k, u2);
    if (((s1 === null) && (s2 === null))) {
      return xaAirVAllocMergeLoop(tail(keys), u1, u2, acc);
    } else if ((s1 === null)) {
      return xaAirVAllocMergeLoop(tail(keys), u1, u2, xaSbPut(k, s2, acc));
    } else if ((s2 === null)) {
      return xaAirVAllocMergeLoop(tail(keys), u1, u2, xaSbPut(k, s1, acc));
    } else {
      return xaAirVAllocMergeLoop(tail(keys), u1, u2, xaSbPut(k, xaAirVAllocMergeOne(s1, s2), acc));
    }
  }
}

/** Checks key-by-key equality between two untagged-allocation tracking maps of equal size. */
export function xaAirVAllocEqLoop(keys: unknown, u1: unknown, u2: unknown): unknown {
  if ((keys === null)) {
    return true;
  } else {
    const k = head(keys);
    const s1 = xaSbGetVal(k, u1);
    const s2 = xaSbGetVal(k, u2);
    if (((s1 === null) && (s2 === null))) {
      return xaAirVAllocEqLoop(tail(keys), u1, u2);
    } else if (((s1 === null) || (s2 === null))) {
      return null;
    } else {
      if ((al_equal(head(s1), head(s2)) &&
        al_equal(nth(2n, s1), nth(2n, s2)) &&
        al_truthy(xaAirVAllocWmapEqP(nth(1n, s1), nth(1n, s2))))) {
        return xaAirVAllocEqLoop(tail(keys), u1, u2);
      } else {
        return null;
      }
    }
  }
}

/** Tests whether two untagged-allocation maps are identical for fixpoint termination. */
export function xaAirVAllocEqP(u1: unknown, u2: unknown, orderedVars: unknown): unknown {
  const n1 = ((u1 === null) ? 0n : al_len(u1));
  const n2 = ((u2 === null) ? 0n : al_len(u2));
  if ((!(n1 === n2))) {
    return null;
  } else if ((n1 === 0n)) {
    return true;
  } else {
    return xaAirVAllocEqLoop(mapKeys(u1), u1, u2);
  }
}

/** Transfers untagged-allocation tracking state from CFG edge arguments into successor block parameters. */
export function xaAirVAllocEdgeParams(argOps: unknown, params: unknown, uout: unknown, acc: unknown): unknown {
  if (((argOps === null) || (params === null))) {
    return acc;
  } else {
    const aop = head(argOps);
    const pname = xaAirVParamName(head(params));
    if (al_eq(xaAirVOpTag(aop), sym("var"))) {
      const st = xaSbGetVal(xaAirVOpArg1(aop), uout);
      if ((st === null)) {
        return xaAirVAllocEdgeParams(tail(argOps), tail(params), uout, acc);
      } else {
        return xaAirVAllocEdgeParams(tail(argOps), tail(params), uout, xaSbPut(pname, st, acc));
      }
    } else {
      return xaAirVAllocEdgeParams(tail(argOps), tail(params), uout, acc);
    }
  }
}

/** Propagates untagged-allocation tracking across outgoing CFG edges, enqueuing successors on changes. */
export function xaAirVAllocPropEdges(edges: unknown, uout: unknown, blocks: unknown, uinM: unknown, wl: unknown, inWl: unknown, orderedVars: unknown): unknown {
  if ((edges === null)) {
    return [uinM, wl, inWl];
  } else {
    const ed = head(edges);
    const tb = head(ed);
    const argOps = nth(1n, ed);
    const tparams = xaAirBlkParams(xaAirVBlkAt(blocks, tb));
    const uclean = xaAirVSetDelParams(tparams, uout);
    const edgeU = xaAirVAllocEdgeParams(argOps, tparams, uout, uclean);
    const oldH = xaSbGet(tb, uinM);
    const newU = ((oldH === null) ? edgeU : (((tail(oldH) === null) || (al_len(tail(oldH)) === 0n)) ? edgeU : (((edgeU === null) || (al_len(edgeU) === 0n)) ? tail(oldH) : xaAirVAllocMergeLoop(mapKeys(edgeU), tail(oldH), edgeU, tail(oldH)))));
    const changed = (
      al_bool((oldH === null)) ||
      al_bool((!(al_truthy(xaAirVAllocEqP(tail(oldH), newU, orderedVars)))))
    );
    const wp = (al_truthy(changed) ? xaAirVWlPush(tb, wl, inWl) : cons(wl, inWl));
    return xaAirVAllocPropEdges(tail(edges), uout, blocks, xaSbPut(tb, newU, uinM), head(wp), tail(wp), orderedVars);
  }
}

/** Forward fixpoint dataflow tracking untagged l.alloc pointers and initialized offsets across blocks. */
export function xaAirVAllocDfLoop(wl: unknown, inWl: unknown, blocks: unknown, blkidx: unknown, rstackM: unknown, uinM: unknown, valtbl: unknown, dataMap: unknown, fnMap: unknown, privP: unknown, orderedVars: unknown): unknown {
  if ((wl === null)) {
    return uinM;
  } else {
    const b = head(wl);
    const remWl = tail(wl);
    const remIwl = xaAirVSetDel(b, inWl);
    const rh = xaSbGet(b, rstackM);
    const rstk = ((rh === null) ? null : tail(rh));
    const blk = xaAirVBlkAt(blocks, b);
    const insts = xaAirBlkInsts(blk);
    const ui = (() => {
      const h = xaSbGet(b, uinM);
      if ((h === null)) {
        return new Map();
      } else {
        return tail(h);
      }
    })();
    const sres = xaAirVStepAllocInsts(insts, 0n, xaAirVNinsts(insts), rstk, ui, valtbl, dataMap, fnMap, privP, orderedVars, null, null, null, null);
    const uout = nth(1n, sres);
    const term = xaAirBlkTerm(blk);
    const tedges = ((term === null) ? null : xaAirVTermEdgesLoop(xaAirTermArgs(term), blkidx, null));
    const r1 = xaAirVAllocPropEdges(tedges, uout, blocks, uinM, remWl, remIwl, orderedVars);
    return xaAirVAllocDfLoop(nth(1n, r1), nth(2n, r1), blocks, blkidx, rstackM, head(r1), valtbl, dataMap, fnMap, privP, orderedVars);
  }
}

/** Identifies function-exiting terminators (ret, trap, h.catch-ret, tailcalls) where untagged allocs are forbidden. */
export function xaAirVAllocExitTermP(top: unknown): unknown {
  return (
    al_equal(top, "ret")
      ? true
      : (al_equal(top, "trap") ? true : (al_equal(top, "h.catch-ret") ? true : xaAirVTailcallOpP(top)))
  );
}

/** Emits final allocation-initialization and untagged-pointer diagnostics across all blocks. */
export function xaAirVAllocEmitBlks(blocks: unknown, b: unknown, nb: unknown, rpoNum: unknown, rstackM: unknown, uinM: unknown, valtbl: unknown, dataMap: unknown, fnMap: unknown, privP: unknown, orderedVars: unknown, fnName: unknown, errs: unknown): unknown {
  if ((b >= nb)) {
    return errs;
  } else {
    const blk = xaAirVBlkAt(blocks, b);
    const bname = xaAirBlkName(blk);
    const insts = xaAirBlkInsts(blk);
    const rh = xaSbGet(b, rstackM);
    const rstk = ((rh === null) ? null : tail(rh));
    const ui = (
      (!(al_truthy(xaSbHasP(b, rpoNum))))
        ? new Map()
        : (() => {
          const h = xaSbGet(b, uinM);
          if ((h === null)) {
            return new Map();
          } else {
            return tail(h);
          }
        })()
    );
    const sres = xaAirVStepAllocInsts(insts, 0n, xaAirVNinsts(insts), rstk, ui, valtbl, dataMap, fnMap, privP, orderedVars, true, fnName, bname, errs);
    const uout = nth(1n, sres);
    const e1 = nth(2n, sres);
    const term = xaAirBlkTerm(blk);
    if (((!(term === null)) &&
      al_truthy(xaAirVAllocExitTermP(al_str(xaAirTermOp(term)))) &&
      (al_len(uout) > 0n))) {
      return xaAirVAllocEmitBlks(blocks, al_wrap((b + 1n)), nb, rpoNum, rstackM, uinM, valtbl, dataMap, fnMap, privP, orderedVars, fnName, xaAirVEmitUntaggedErrs(orderedVars, uout, (" not tagged with l.tag before " + al_str(xaAirTermOp(term))), fnName, bname, xaAirTermSrc(term), e1));
    } else {
      return xaAirVAllocEmitBlks(blocks, al_wrap((b + 1n)), nb, rpoNum, rstackM, uinM, valtbl, dataMap, fnMap, privP, orderedVars, fnName, e1);
    }
  }
}

/** Seeds the entry block's Rule P1 live-pointer set with any ptr-typed function or entry-block parameters. */
export function xaAirVSeedPtrParams(params: unknown, valtbl: unknown, acc: unknown): unknown {
  if ((params === null)) {
    return acc;
  } else {
    const p = head(params);
    const nm = xaAirVParamName(p);
    const ty = xaAirVParamType(p);
    const vty = xaAirVValType(nm, valtbl);
    const nacc = (
      (al_truthy(xaAirVTypeIsP(ty, "ptr")) || al_truthy(xaAirVTypeIsP(vty, "ptr")))
        ? xaSbPut(nm, true, acc)
        : acc
    );
    return xaAirVSeedPtrParams(tail(params), valtbl, nacc);
  }
}

/** Runs Rule P1 safepoint checking and/or l.alloc -> init -> l.tag verification as gated by flags. */
export function xaAirVCheckP1AndAllocExt(fn: unknown, rpoNum: unknown, rstackM: unknown, dataMap: unknown, fnMap: unknown, privP: unknown, orderedVars: unknown, doP1: unknown, doAlloc: unknown, errs: unknown): unknown {
  const blocks = xaAirFnBlocks(fn);
  const nb = xaAirVNblks(blocks);
  const blkidx = xaAirFnBlkidx(fn);
  const valtbl = xaAirFnValtbl(fn);
  const fnName = xaAirFnName(fn);
  const e1 = (
    (doP1 === null)
      ? errs
      : (() => {
        const p1B0In0 = xaAirVSeedPtrParams(xaAirFnParams(fn), valtbl, new Map());
        const p1B0In = (
          (nb > 0n)
            ? xaAirVSeedPtrParams(xaAirBlkParams(xaAirVBlkAt(blocks, 0n)), valtbl, p1B0In0)
            : p1B0In0
        );
        const p1res = xaAirVP1DfLoop([0n], xaSbPut(0n, true, new Map()), blocks, blkidx, rstackM, xaSbPut(0n, p1B0In, new Map()), xaSbPut(0n, new Map(), new Map()), fnMap, privP, orderedVars);
        return xaAirVP1EmitBlks(blocks, 0n, nb, rpoNum, rstackM, head(p1res), tail(p1res), blkidx, fnMap, privP, orderedVars, fnName, errs);
      })()
  );
  if ((doAlloc === null)) {
    return e1;
  } else {
    const uinM = xaAirVAllocDfLoop([0n], xaSbPut(0n, true, new Map()), blocks, blkidx, rstackM, xaSbPut(0n, new Map(), new Map()), valtbl, dataMap, fnMap, privP, orderedVars);
    return xaAirVAllocEmitBlks(blocks, 0n, nb, rpoNum, rstackM, uinM, valtbl, dataMap, fnMap, privP, orderedVars, fnName, e1);
  }
}

/** Runs both Rule P1 and allocation-lifecycle verification unconditionally on a function. */
export function xaAirVCheckP1AndAlloc(fn: unknown, rpoNum: unknown, rstackM: unknown, fnMap: unknown, privP: unknown, orderedVars: unknown, errs: unknown): unknown {
  return xaAirVCheckP1AndAllocExt(fn, rpoNum, rstackM, new Map(), fnMap, privP, orderedVars, true, true, errs);
}

/** Tests whether an SSA variable or its h.refine root has been consumed by an in-place reuse op. */
export function xaAirVVarConsumedP(vn: unknown, consumed: unknown, valtbl: unknown, blocks: unknown): unknown {
  const root = xaAirVRefineRoot(vn, valtbl, blocks, new Map(), 0n);
  return al_or(xaSbHasP(vn, consumed), () => xaSbHasP(root, consumed));
}

/** Emits diagnostics when an instruction or terminator reads a value already consumed by a reuse op. */
export function xaAirVCheckConsumedVars(vars: unknown, consumed: unknown, valtbl: unknown, blocks: unknown, emitP: unknown, fnName: unknown, blkName: unknown, src: unknown, errs: unknown): unknown {
  if (((emitP === null) || (vars === null))) {
    return errs;
  } else {
    const vn = head(vars);
    if ((xaAirVVarConsumedP(vn, consumed, valtbl, blocks) === null)) {
      return xaAirVCheckConsumedVars(tail(vars), consumed, valtbl, blocks, emitP, fnName, blkName, src, errs);
    } else {
      return xaAirVCheckConsumedVars(tail(vars), consumed, valtbl, blocks, emitP, fnName, blkName, src, xaAirVPushErr(errs, fnName, blkName, src, ("Use of consumed value " + (al_str(vn) + " after reuse op"))));
    }
  }
}

/** Increments root SSA use counts for each variable operand after resolving through h.refine chains. */
export function xaAirVIncUseVars(vars: unknown, valtbl: unknown, blocks: unknown, usesM: unknown): unknown {
  if ((vars === null)) {
    return usesM;
  } else {
    const root = xaAirVRefineRoot(head(vars), valtbl, blocks, new Map(), 0n);
    const cur = xaSbGetVal(root, usesM);
    const nuses = xaSbPut(root, ((cur === null) ? 1n : al_wrap((cur + 1n))), usesM);
    return xaAirVIncUseVars(tail(vars), valtbl, blocks, nuses);
  }
}

/** Tallies non-h.refine root SSA uses across all instructions in a block for single-use uniqueness checks. */
export function xaAirVCountUsesInsts(insts: unknown, i: unknown, n: unknown, valtbl: unknown, blocks: unknown, usesM: unknown): unknown {
  if ((i >= n)) {
    return usesM;
  } else {
    const inst = xaAirVInstAt(insts, i);
    const opstr = al_str(xaAirInstOp(inst));
    const nuses = (
      al_equal(opstr, "h.refine")
        ? usesM
        : xaAirVIncUseVars(xaAirVInstVars(inst), valtbl, blocks, usesM)
    );
    return xaAirVCountUsesInsts(insts, al_wrap((i + 1n)), n, valtbl, blocks, nuses);
  }
}

/** Computes total root SSA use counts across all blocks' instructions and terminators in a function. */
export function xaAirVCountFnUses(blocks: unknown, b: unknown, nb: unknown, valtbl: unknown, usesM: unknown): unknown {
  if ((b >= nb)) {
    return usesM;
  } else {
    const blk = xaAirVBlkAt(blocks, b);
    const insts = xaAirBlkInsts(blk);
    const u1 = xaAirVCountUsesInsts(insts, 0n, xaAirVNinsts(insts), valtbl, blocks, usesM);
    const term = xaAirBlkTerm(blk);
    const u2 = ((term === null) ? u1 : xaAirVIncUseVars(xaAirVTermVars(term), valtbl, blocks, u1));
    return xaAirVCountFnUses(blocks, al_wrap((b + 1n)), nb, valtbl, u2);
  }
}

/** Verifies consuming reuse ops (unique non-constant single-use operand, no same-inst reuse) and tracks consumed roots. */
export function xaAirVStepConsumeInsts(insts: unknown, i: unknown, n: unknown, rstk: unknown, consumed: unknown, valtbl: unknown, blocks: unknown, blkidx: unknown, usesM: unknown, emitP: unknown, fnName: unknown, blkName: unknown, errs: unknown, houts: unknown): unknown {
  if ((i >= n)) {
    return [rstk, consumed, errs, houts];
  } else {
    const inst = xaAirVInstAt(insts, i);
    const op = xaAirInstOp(inst);
    const opstr = al_str(op);
    const flags = xaAirVOpFlags(xaAirOpInfo(op));
    const args = xaAirInstArgs(inst);
    const dsts = xaAirInstDsts(inst);
    const src = xaAirInstSrc(inst);
    const e1 = xaAirVCheckConsumedVars(xaAirVInstVars(inst), consumed, valtbl, blocks, emitP, fnName, blkName, src, errs);
    const isCons = xaAirVIsConsumingP(inst);
    const cargs = (
      ((al_equal(opstr, "call.rt") ||
          al_equal(opstr, "tailcall.rt") ||
          al_equal(opstr, "call") ||
          al_equal(opstr, "call.u") ||
          al_equal(opstr, "tailcall")) &&
        pairp(args) &&
        al_eq(xaAirVOpTag(head(args)), sym("imm-sym")))
        ? tail(args)
        : args
    );
    const e2 = (
      (al_truthy(emitP) && al_truthy(isCons))
        ? (
          (pairp(cargs) && al_eq(xaAirVOpTag(head(cargs)), sym("var")))
            ? (() => {
              const xnm = xaAirVOpArg1(head(cargs));
              const ea = (
                (al_truthy(xaAirVChainHasFactLoop(xnm, "unique", valtbl, blocks, new Map(), 0n)) &&
                  (xaAirVValConstOriginLoop(xnm, valtbl, blocks, new Map(), 0n) === null))
                  ? e1
                  : xaAirVPushErr(e1, fnName, blkName, src, ("Consuming reuse op requires unique non-constant operand on " + al_str(xnm)))
              );
              const restVars = xaAirVCollectVarsWl(tail(cargs), null);
              const eb = (
                al_truthy(xaAirVInListP(xnm, restVars))
                  ? xaAirVPushErr(ea, fnName, blkName, src, ("Consumed value " + (al_str(xnm) + " reused in same instruction args")))
                  : ea
              );
              const root = xaAirVRefineRoot(xnm, valtbl, blocks, new Map(), 0n);
              const uc = (() => {
                const u = xaSbGetVal(root, usesM);
                if ((u === null)) {
                  return 0n;
                } else {
                  return u;
                }
              })();
              if ((uc > 1n)) {
                return xaAirVPushErr(eb, fnName, blkName, src, ("Consuming reuse op requires single-use unique operand on " + (al_str(xnm) + (" (uses=" + (al_str(uc) + ")")))));
              } else {
                return eb;
              }
            })()
            : xaAirVPushErr(e1, fnName, blkName, src, "Consuming reuse op requires var as first operand")
        )
        : e1
    );
    const c1 = xaAirVSetDelDsts(dsts, consumed);
    const c2 = (
      (al_truthy(isCons) && pairp(cargs) && al_eq(xaAirVOpTag(head(cargs)), sym("var")))
        ? (() => {
          const xnm = xaAirVOpArg1(head(cargs));
          const root = xaAirVRefineRoot(xnm, valtbl, blocks, new Map(), 0n);
          return xaSbPut(root, true, xaSbPut(xnm, true, c1));
        })()
        : c1
    );
    const cf = xaAirVStackCatchFrame(rstk);
    const nh1 = (
      ((!(cf === null)) && (!(nth(1n, cf) === null)) && al_truthy(xaAirVAnyCallOpP(opstr)))
        ? cons([[[nth(1n, cf), null, true]], c2], houts)
        : houts
    );
    if (((!((flags & 128n) === 0n)) || al_equal(opstr, "h.catch.enter"))) {
      const hes = xaAirVInstHandlerEdgesArgs(args, blkidx, null);
      const hid = (pairp(hes) ? head(head(hes)) : null);
      return xaAirVStepConsumeInsts(insts, al_wrap((i + 1n)), n, cons([sym("catch"), hid, 0n, 0n], rstk), c2, valtbl, blocks, blkidx, usesM, emitP, fnName, blkName, e2, cons([hes, c2], nh1));
    } else if (((!((flags & 256n) === 0n)) || al_equal(opstr, "h.catch.exit"))) {
      const nr = (
        (pairp(rstk) && pairp(head(rstk)) && al_eq(head(head(rstk)), sym("catch")))
          ? tail(rstk)
          : rstk
      );
      return xaAirVStepConsumeInsts(insts, al_wrap((i + 1n)), n, nr, c2, valtbl, blocks, blkidx, usesM, emitP, fnName, blkName, e2, nh1);
    } else if (((!((flags & 32n) === 0n)) || al_equal(opstr, "h.arena.enter"))) {
      return xaAirVStepConsumeInsts(insts, al_wrap((i + 1n)), n, cons(sym("arena"), rstk), c2, valtbl, blocks, blkidx, usesM, emitP, fnName, blkName, e2, nh1);
    } else if (((!((flags & 64n) === 0n)) || al_equal(opstr, "h.arena.exit"))) {
      const nr = ((pairp(rstk) && al_eq(head(rstk), sym("arena"))) ? tail(rstk) : rstk);
      return xaAirVStepConsumeInsts(insts, al_wrap((i + 1n)), n, nr, c2, valtbl, blocks, blkidx, usesM, emitP, fnName, blkName, e2, nh1);
    } else {
      return xaAirVStepConsumeInsts(insts, al_wrap((i + 1n)), n, rstk, c2, valtbl, blocks, blkidx, usesM, emitP, fnName, blkName, e2, nh1);
    }
  }
}

/** Propagates consumed-value status from CFG edge arguments to successor block parameters. */
export function xaAirVConsumeEdgeParams(argOps: unknown, params: unknown, cout: unknown, valtbl: unknown, blocks: unknown, acc: unknown): unknown {
  if (((argOps === null) || (params === null))) {
    return acc;
  } else {
    const aop = head(argOps);
    const pname = xaAirVParamName(head(params));
    if ((al_eq(xaAirVOpTag(aop), sym("var")) &&
      al_truthy(xaAirVVarConsumedP(xaAirVOpArg1(aop), cout, valtbl, blocks)))) {
      return xaAirVConsumeEdgeParams(tail(argOps), tail(params), cout, valtbl, blocks, xaSbPut(pname, true, acc));
    } else {
      return xaAirVConsumeEdgeParams(tail(argOps), tail(params), cout, valtbl, blocks, acc);
    }
  }
}

/** Propagates the may-be-consumed value set along outgoing CFG edges, enqueuing successors on growth. */
export function xaAirVConsumeProp(edges: unknown, cout: unknown, blocks: unknown, cinM: unknown, wl: unknown, inWl: unknown, valtbl: unknown, orderedVars: unknown): unknown {
  if ((edges === null)) {
    return [cinM, wl, inWl];
  } else {
    const ed = head(edges);
    const tb = head(ed);
    const argOps = nth(1n, ed);
    const tparams = xaAirBlkParams(xaAirVBlkAt(blocks, tb));
    const cclean = xaAirVSetDelParams(tparams, cout);
    const edgeC = xaAirVConsumeEdgeParams(argOps, tparams, cout, valtbl, blocks, cclean);
    const oldH = xaSbGet(tb, cinM);
    const newC = ((oldH === null) ? edgeC : xaAirVSetUnion(tail(oldH), edgeC, orderedVars));
    const changed = ((oldH === null) ? true : xaAirVSetGrewP(tail(oldH), newC));
    const wp = (al_truthy(changed) ? xaAirVWlPush(tb, wl, inWl) : cons(wl, inWl));
    return xaAirVConsumeProp(tail(edges), cout, blocks, xaSbPut(tb, newC, cinM), head(wp), tail(wp), valtbl, orderedVars);
  }
}

/** Propagates mid-block consumed sets to catch handler targets along exception edges. */
export function xaAirVConsumePropHandlers(houts: unknown, blocks: unknown, cinM: unknown, wl: unknown, inWl: unknown, valtbl: unknown, orderedVars: unknown): unknown {
  if ((houts === null)) {
    return [cinM, wl, inWl];
  } else {
    const ho = head(houts);
    const res = xaAirVConsumeProp(head(ho), nth(1n, ho), blocks, cinM, wl, inWl, valtbl, orderedVars);
    return xaAirVConsumePropHandlers(tail(houts), blocks, head(res), nth(1n, res), nth(2n, res), valtbl, orderedVars);
  }
}

/** Forward fixpoint dataflow computing may-be-consumed SSA values across all reachable blocks. */
export function xaAirVConsumeDfLoop(wl: unknown, inWl: unknown, blocks: unknown, blkidx: unknown, rstackM: unknown, cinM: unknown, valtbl: unknown, orderedVars: unknown): unknown {
  if ((wl === null)) {
    return cinM;
  } else {
    const b = head(wl);
    const remWl = tail(wl);
    const remIwl = xaAirVSetDel(b, inWl);
    const rh = xaSbGet(b, rstackM);
    const rstk = ((rh === null) ? null : tail(rh));
    const blk = xaAirVBlkAt(blocks, b);
    const insts = xaAirBlkInsts(blk);
    const ci = (() => {
      const h = xaSbGet(b, cinM);
      if ((h === null)) {
        return new Map();
      } else {
        return tail(h);
      }
    })();
    const sres = xaAirVStepConsumeInsts(insts, 0n, xaAirVNinsts(insts), rstk, ci, valtbl, blocks, blkidx, null, null, null, null, null, null);
    const orstk = head(sres);
    const cout = nth(1n, sres);
    const houts0 = nth(3n, sres);
    const term = xaAirBlkTerm(blk);
    const cf = xaAirVStackCatchFrame(orstk);
    const houts = (
      ((!(term === null)) &&
        (!(cf === null)) &&
        (!(nth(1n, cf) === null)) &&
        al_equal(al_str(xaAirTermOp(term)), "h.catch-ret"))
        ? cons([[[nth(1n, cf), null, true]], cout], houts0)
        : houts0
    );
    const tedges = ((term === null) ? null : xaAirVTermEdgesLoop(xaAirTermArgs(term), blkidx, null));
    const p1 = xaAirVConsumeProp(tedges, cout, blocks, cinM, remWl, remIwl, valtbl, orderedVars);
    const p2 = xaAirVConsumePropHandlers(houts, blocks, head(p1), nth(1n, p1), nth(2n, p1), valtbl, orderedVars);
    return xaAirVConsumeDfLoop(nth(1n, p2), nth(2n, p2), blocks, blkidx, rstackM, head(p2), valtbl, orderedVars);
  }
}

/** Emits final use-after-consume and reuse-precondition diagnostics across all blocks. */
export function xaAirVConsumeEmitBlks(blocks: unknown, b: unknown, nb: unknown, rpoNum: unknown, rstackM: unknown, cinM: unknown, valtbl: unknown, blkidx: unknown, usesM: unknown, fnName: unknown, errs: unknown): unknown {
  if ((b >= nb)) {
    return errs;
  } else {
    const blk = xaAirVBlkAt(blocks, b);
    const bname = xaAirBlkName(blk);
    const insts = xaAirBlkInsts(blk);
    const rh = xaSbGet(b, rstackM);
    const rstk = ((rh === null) ? null : tail(rh));
    const ci = (
      (!(al_truthy(xaSbHasP(b, rpoNum))))
        ? new Map()
        : (() => {
          const h = xaSbGet(b, cinM);
          if ((h === null)) {
            return new Map();
          } else {
            return tail(h);
          }
        })()
    );
    const sres = xaAirVStepConsumeInsts(insts, 0n, xaAirVNinsts(insts), rstk, ci, valtbl, blocks, blkidx, usesM, true, fnName, bname, errs, null);
    const cout = nth(1n, sres);
    const e1 = nth(2n, sres);
    const term = xaAirBlkTerm(blk);
    const e2 = (
      (term === null)
        ? e1
        : xaAirVCheckConsumedVars(xaAirVTermVars(term), cout, valtbl, blocks, true, fnName, bname, xaAirTermSrc(term), e1)
    );
    return xaAirVConsumeEmitBlks(blocks, al_wrap((b + 1n)), nb, rpoNum, rstackM, cinM, valtbl, blkidx, usesM, fnName, e2);
  }
}

/** Runs consume-on-reuse dataflow and error emission using a precomputed root use-count map. */
export function xaAirVCheckConsumeUses(fn: unknown, rpoNum: unknown, rstackM: unknown, orderedVars: unknown, usesM: unknown, errs: unknown): unknown {
  const blocks = xaAirFnBlocks(fn);
  const nb = xaAirVNblks(blocks);
  const blkidx = xaAirFnBlkidx(fn);
  const valtbl = xaAirFnValtbl(fn);
  const fnName = xaAirFnName(fn);
  const cinM = xaAirVConsumeDfLoop([0n], xaSbPut(0n, true, new Map()), blocks, blkidx, rstackM, xaSbPut(0n, new Map(), new Map()), valtbl, orderedVars);
  return xaAirVConsumeEmitBlks(blocks, 0n, nb, rpoNum, rstackM, cinM, valtbl, blkidx, usesM, fnName, errs);
}

/** Counts root SSA uses and runs full consume-on-reuse verification on a function. */
export function xaAirVCheckConsume(fn: unknown, rpoNum: unknown, rstackM: unknown, orderedVars: unknown, errs: unknown): unknown {
  const blocks = xaAirFnBlocks(fn);
  const nb = xaAirVNblks(blocks);
  const valtbl = xaAirFnValtbl(fn);
  const usesM = xaAirVCountFnUses(blocks, 0n, nb, valtbl, new Map());
  return xaAirVCheckConsumeUses(fn, rpoNum, rstackM, orderedVars, usesM, errs);
}

/** Converts a list of capability names or bitmasks into a combined mask, reporting unknown capabilities. */
export function xaAirVCapsToMask(caps: unknown, acc: unknown, fnName: unknown, blkName: unknown, src: unknown, errs: unknown): unknown {
  if ((caps === null)) {
    return cons(acc, errs);
  } else {
    const c = head(caps);
    if (numberp(c)) {
      return xaAirVCapsToMask(tail(caps), (acc | c), fnName, blkName, src, errs);
    } else {
      const b = xaAirCapBit(al_str(c));
      if ((numberp(b) && (!(b === 0n)))) {
        return xaAirVCapsToMask(tail(caps), (acc | b), fnName, blkName, src, errs);
      } else {
        return xaAirVCapsToMask(tail(caps), acc, fnName, blkName, src, xaAirVPushErr(errs, fnName, blkName, src, ("Unknown capability " + al_str(c))));
      }
    }
  }
}

/** Verifies each required capability in a list against a function's allowed capability set. */
export function xaAirVCheckReqCapList(reqs: unknown, allowed: unknown, fnName: unknown, blkName: unknown, src: unknown, ctx: unknown, errs: unknown): unknown {
  if ((reqs === null)) {
    return errs;
  } else {
    const r = head(reqs);
    if (numberp(r)) {
      if (((r === 0n) || al_truthy(xaAirCapAllowedP(r, allowed)))) {
        return xaAirVCheckReqCapList(tail(reqs), allowed, fnName, blkName, src, ctx, errs);
      } else {
        return xaAirVCheckReqCapList(tail(reqs), allowed, fnName, blkName, src, ctx, xaAirVPushErr(errs, fnName, blkName, src, xaCat4("Capability violation in ", ctx, ": requires ", al_str(r))));
      }
    } else if ((xaAirCapBit(al_str(r)) === 0n)) {
      return xaAirVCheckReqCapList(tail(reqs), allowed, fnName, blkName, src, ctx, xaAirVPushErr(errs, fnName, blkName, src, xaCat4("Unknown capability ", al_str(r), " in ", ctx)));
    } else if (al_truthy(xaAirCapAllowedP(al_str(r), allowed))) {
      return xaAirVCheckReqCapList(tail(reqs), allowed, fnName, blkName, src, ctx, errs);
    } else {
      return xaAirVCheckReqCapList(tail(reqs), allowed, fnName, blkName, src, ctx, xaAirVPushErr(errs, fnName, blkName, src, xaCat4("Capability violation in ", ctx, ": requires ", al_str(r))));
    }
  }
}

/** Checks whether a single capability, list, or bitmask is permitted by a function's declared capabilities. */
export function xaAirVCheckCapAllowed(req: unknown, allowed: unknown, fnName: unknown, blkName: unknown, src: unknown, ctx: unknown, errs: unknown): unknown {
  if (((req === null) || al_equal(req, 0n))) {
    return errs;
  } else if (numberp(allowed)) {
    if (numberp(req)) {
      if (((req === 0n) || al_truthy(xaAirCapAllowedP(req, allowed)))) {
        return errs;
      } else {
        return xaAirVPushErr(errs, fnName, blkName, src, xaCat4("Capability violation in ", ctx, ": requires ", formatSexp(req)));
      }
    } else if (pairp(req)) {
      const mr = xaAirVCapsToMask(req, 0n, fnName, blkName, src, errs);
      const rmask = head(mr);
      const e1 = tail(mr);
      if (((rmask === 0n) || al_truthy(xaAirCapAllowedP(rmask, allowed)))) {
        return e1;
      } else {
        return xaAirVPushErr(e1, fnName, blkName, src, xaCat4("Capability violation in ", ctx, ": requires ", formatSexp(req)));
      }
    } else {
      const rmask = xaAirCapBit(al_str(req));
      if (((rmask === null) || (rmask === 0n))) {
        return xaAirVPushErr(errs, fnName, blkName, src, xaCat4("Unknown capability ", al_str(req), " in ", ctx));
      } else if (al_truthy(xaAirCapAllowedP(rmask, allowed))) {
        return errs;
      } else {
        return xaAirVPushErr(errs, fnName, blkName, src, xaCat4("Capability violation in ", ctx, ": requires ", al_str(req)));
      }
    }
  } else if (pairp(req)) {
    return xaAirVCheckReqCapList(req, allowed, fnName, blkName, src, ctx, errs);
  } else {
    if ((xaAirCapBit(al_str(req)) === 0n)) {
      return xaAirVPushErr(errs, fnName, blkName, src, xaCat4("Unknown capability ", al_str(req), " in ", ctx));
    } else if (al_truthy(xaAirCapAllowedP(al_str(req), allowed))) {
      return errs;
    } else {
      return xaAirVPushErr(errs, fnName, blkName, src, xaCat4("Capability violation in ", ctx, ": requires ", al_str(req)));
    }
  }
}

/** Validates (cap ...) and (caps ...) instruction/terminator attributes against the function's capabilities. */
export function xaAirVCheckAttrCaps(attrs: unknown, allowed: unknown, fnName: unknown, blkName: unknown, src: unknown, opstr: unknown, errs: unknown, hasCap: unknown): unknown {
  if ((attrs === null)) {
    return cons(hasCap, errs);
  } else {
    const a = head(attrs);
    if ((pairp(a) && al_equal(al_str(head(a)), "cap") && pairp(tail(a)))) {
      const e1 = xaAirVCheckCapAllowed(nth(1n, a), allowed, fnName, blkName, src, opstr, errs);
      return xaAirVCheckAttrCaps(tail(attrs), allowed, fnName, blkName, src, opstr, e1, true);
    } else if ((pairp(a) && al_equal(al_str(head(a)), "caps"))) {
      const e1 = xaAirVCheckCapAllowed(tail(a), allowed, fnName, blkName, src, opstr, errs);
      return xaAirVCheckAttrCaps(tail(attrs), allowed, fnName, blkName, src, opstr, e1, (al_truthy(hasCap) ? hasCap : al_bool((!(tail(a) === null)))));
    } else {
      return xaAirVCheckAttrCaps(tail(attrs), allowed, fnName, blkName, src, opstr, errs, hasCap);
    }
  }
}

/** Checks privilege/capability constraints for one op or terminator and accumulates its effect bitmask. */
export function xaAirVCheckOpCapsEff(op: unknown, args: unknown, attrs: unknown, src: unknown, privP: unknown, fnCaps: unknown, fnMap: unknown, fnName: unknown, blkName: unknown, usedEff: unknown, errs: unknown): unknown {
  const opstr = al_str(op);
  const info = xaAirOpInfo(op);
  const opEff = xaAirVOpEff(info);
  const opFlags = xaAirVOpFlags(info);
  const aeres = xaAirVAttrEffMask(attrs, 0n, null);
  const hasAttrEff = head(aeres);
  const attrEff = tail(aeres);
  const extraCap = xaAirVOpExtraCap(info);
  const ffiI2pP = (
    al_equal(opstr, "l.i64.to.ptr")
      ? (() => {
        const ca = xaAirVGetAttr(attrs, "cap");
        return (al_bool((!(ca === null))) && al_equal(al_str(tail(ca)), "ffi"));
      })()
      : null
  );
  const e0 = (
    ((privP === null) && (ffiI2pP === null) && (!((opFlags & 1024n) === 0n)))
      ? xaAirVPushErr(errs, fnName, blkName, src, ("Privileged op " + (opstr + " requires privileged module")))
      : errs
  );
  const e1 = (
    al_truthy(privP)
      ? e0
      : (() => {
        const ea = xaAirVCheckCapAllowed(extraCap, fnCaps, fnName, blkName, src, opstr, e0);
        const cr = xaAirVCheckAttrCaps(attrs, fnCaps, fnName, blkName, src, opstr, ea, null);
        const hasCap = head(cr);
        const eb = tail(cr);
        const ec = (
          (al_equal(opstr, "l.sys") && (hasCap === null))
            ? xaAirVPushErr(eb, fnName, blkName, src, "l.sys requires explicit (cap ...) attribute in non-privileged module")
            : eb
        );
        if ((al_equal(opstr, "call.clo") || al_equal(opstr, "tailcall.clo") || al_equal(opstr, "h.mv.call"))) {
          const pa = xaAirVGetAttr(attrs, "pure");
          if (((!(pa === null)) && (!(tail(pa) === null)))) {
            return ec;
          } else {
            return xaAirVCheckCapAllowed("dyn", fnCaps, fnName, blkName, src, opstr, ec);
          }
        } else if (al_equal(opstr, "h.clo.new")) {
          const cname = xaAirVCalleeName(args);
          const ch = ((cname === null) ? null : xaSbHasP(cname, fnMap));
          if ((ch === null)) {
            return ec;
          } else {
            return xaAirVCheckCapAllowed(xaAirFnCaps(xaSbGetVal(cname, fnMap)), fnCaps, fnName, blkName, src, xaCat3(opstr, " ", cname), ec);
          }
        } else {
          return ec;
        }
      })()
  );
  const rgA = xaAirVGetAttr(attrs, "ret-guard");
  const rgTrap = (((!(rgA === null)) && (!(al_equal(tail(rgA), "any")))) ? 32n : 0n);
  if (al_truthy(xaAirVCallOpP(opstr))) {
    const cname = xaAirVCalleeName(args);
    const isNontail = (al_equal(opstr, "call") || al_equal(opstr, "call.u"));
    const callTrap = ((al_truthy(isNontail) ? 32n : 0n) | rgTrap);
    const callee = ((cname === null) ? null : xaSbGetVal(cname, fnMap));
    const recDiv = (al_equal(cname, fnName) ? 64n : 0n);
    if ((callee === null)) {
      return cons((((usedEff | opEff) | attrEff) | callTrap), e1);
    } else {
      const ceff = (() => {
        const ce = xaAirFnEffects(callee);
        if ((ce === null)) {
          return 0n;
        } else {
          return ce;
        }
      })();
      const u2 = ((((usedEff | ceff) | attrEff) | callTrap) | recDiv);
      const e2 = (
        al_truthy(privP)
          ? e1
          : xaAirVCheckCapAllowed(xaAirFnCaps(callee), fnCaps, fnName, blkName, src, xaCat3(opstr, " ", cname), e1)
      );
      return cons(u2, e2);
    }
  } else if ((al_equal(opstr, "call.rt") || al_equal(opstr, "tailcall.rt"))) {
    const callTrap = ((al_equal(opstr, "call.rt") ? 32n : 0n) | rgTrap);
    const u1 = (
      (al_truthy(privP) && al_truthy(hasAttrEff))
        ? ((usedEff | attrEff) | callTrap)
        : (((usedEff | opEff) | attrEff) | callTrap)
    );
    return cons(u1, e1);
  } else if ((al_equal(opstr, "call.clo") || al_equal(opstr, "h.mv.call"))) {
    return cons((((usedEff | opEff) | attrEff) | 32n), e1);
  } else {
    return cons((((usedEff | opEff) | attrEff) | rgTrap), e1);
  }
}

/** Accumulates effect masks and checks privilege/capability rules across all instructions in a block. */
export function xaAirVCapsEffInsts(insts: unknown, i: unknown, n: unknown, privP: unknown, fnCaps: unknown, fnMap: unknown, fnName: unknown, blkName: unknown, usedEff: unknown, errs: unknown): unknown {
  if ((i >= n)) {
    return cons(usedEff, errs);
  } else {
    const inst = xaAirVInstAt(insts, i);
    const res = xaAirVCheckOpCapsEff(xaAirInstOp(inst), xaAirInstArgs(inst), xaAirInstAttrs(inst), xaAirInstSrc(inst), privP, fnCaps, fnMap, fnName, blkName, usedEff, errs);
    return xaAirVCapsEffInsts(insts, al_wrap((i + 1n)), n, privP, fnCaps, fnMap, fnName, blkName, head(res), tail(res));
  }
}

/** Accumulates effect masks and checks privilege/capability rules across all blocks' instructions and terminators. */
export function xaAirVCapsEffBlks(blocks: unknown, b: unknown, nb: unknown, privP: unknown, fnCaps: unknown, fnMap: unknown, fnName: unknown, usedEff: unknown, errs: unknown): unknown {
  if ((b >= nb)) {
    return cons(usedEff, errs);
  } else {
    const blk = xaAirVBlkAt(blocks, b);
    const bname = xaAirBlkName(blk);
    const insts = xaAirBlkInsts(blk);
    const r1 = xaAirVCapsEffInsts(insts, 0n, xaAirVNinsts(insts), privP, fnCaps, fnMap, fnName, bname, usedEff, errs);
    const term = xaAirBlkTerm(blk);
    const r2 = (
      (term === null)
        ? r1
        : xaAirVCheckOpCapsEff(xaAirTermOp(term), xaAirTermArgs(term), xaAirTermAttrs(term), xaAirTermSrc(term), privP, fnCaps, fnMap, fnName, bname, head(r1), tail(r1))
    );
    return xaAirVCapsEffBlks(blocks, al_wrap((b + 1n)), nb, privP, fnCaps, fnMap, fnName, head(r2), tail(r2));
  }
}

/** Tests whether any successor block has an RPO index <= the predecessor's (indicating a CFG back-edge). */
export function xaAirVHasBackEdgeSuccs(succs: unknown, predRpo: unknown, rpoNum: unknown): unknown {
  if ((succs === null)) {
    return null;
  } else {
    const srpo = xaSbGetVal(head(succs), rpoNum);
    if (((!(srpo === null)) && (srpo <= predRpo))) {
      return true;
    } else {
      return xaAirVHasBackEdgeSuccs(tail(succs), predRpo, rpoNum);
    }
  }
}

/** Detects whether a function's reachable CFG contains any loop back-edge (requiring div unless total). */
export function xaAirVHasBackEdgeP(rpo: unknown, succsM: unknown, rpoNum: unknown): unknown {
  if ((rpo === null)) {
    return null;
  } else {
    const b = head(rpo);
    const brpo = xaSbGetVal(b, rpoNum);
    const succs = xaSbGetVal(b, succsM);
    if (((!(succs === null)) && al_truthy(xaAirVHasBackEdgeSuccs(succs, brpo, rpoNum)))) {
      return true;
    } else {
      return xaAirVHasBackEdgeP(tail(rpo), succsM, rpoNum);
    }
  }
}

/** Verifies that declared function effects cover all body, callee, and loop effects and that capability checks hold. */
export function xaAirVCheckCapsAndEffects(fn: unknown, modAttrs: unknown, allowPrivP: unknown, fnMap: unknown, rpo: unknown, succsM: unknown, rpoNum: unknown, errs: unknown): unknown {
  const fnName = xaAirFnName(fn);
  const blocks = xaAirFnBlocks(fn);
  const nb = xaAirVNblks(blocks);
  const privP = (al_truthy(allowPrivP) ? xaAirVHasAttrP(modAttrs, "privileged") : null);
  const fnCaps = xaAirFnCaps(fn);
  const declEff = (() => {
    const de = xaAirFnEffects(fn);
    if ((de === null)) {
      return 0n;
    } else {
      return de;
    }
  })();
  const res = xaAirVCapsEffBlks(blocks, 0n, nb, privP, fnCaps, fnMap, fnName, 0n, errs);
  const loopDiv = (
    ((xaAirVHasAttrP(xaAirFnAttrs(fn), "total") === null) &&
      al_truthy(xaAirVHasBackEdgeP(rpo, succsM, rpoNum)))
      ? 64n
      : 0n
  );
  const usedEff = (head(res) | loopDiv);
  const e1 = tail(res);
  if (((usedEff & declEff) === usedEff)) {
    return e1;
  } else {
    const missing = al_wrap(((usedEff | declEff) - declEff));
    return xaAirVPushErr(e1, fnName, null, null, xaCat4(
      "Effect summary mismatch: declared mask ",
      al_str(declEff),
      " does not cover used effects ",
      (al_str(usedEff) + (" (missing bits " + (al_str(missing) + ")")))
    ));
  }
}

/** Runs the full target-neutral AIR verifier pipeline on one function (structure, SSA, dom, regions, P1, alloc, reuse, caps). */
export function xaAirVVerifyFnOpts(fn: unknown, modAttrs: unknown, fnMap: unknown, dataMap: unknown, allowPrivP: unknown): unknown {
  const fnName = xaAirFnName(fn);
  const blocks = xaAirFnBlocks(fn);
  const nb = xaAirVNblks(blocks);
  const valtbl = xaAirFnValtbl(fn);
  const blkidx = xaAirFnBlkidx(fn);
  const fparams = xaAirFnParams(fn);
  const frets = xaAirFnRets(fn);
  const orderedVars = xaAirVOrderedVars(fn);
  const privP = (al_truthy(allowPrivP) ? xaAirVHasAttrP(modAttrs, "privileged") : null);
  const fattrs = xaAirFnAttrs(fn);
  const e0 = xaAirVCheckFnParams(fparams, new Map(), fnName, null);
  const e0p = xaAirVCheckExtraArgs(xaAirVExtraQwordsParams(fparams, 0n, 0n, 0n), "Function parameters", fnName, null, null, e0);
  const e0a = (
    ((privP === null) && al_truthy(xaAirVHasAttrP(fattrs, "noguard")))
      ? xaAirVPushErr(e0p, fnName, null, null, "Function attr noguard requires privileged module")
      : e0p
  );
  const e0b = (
    ((privP === null) && al_truthy(xaAirVHasAttrP(fattrs, "entry")))
      ? xaAirVPushErr(e0a, fnName, null, null, "Function attr entry requires privileged module")
      : e0a
  );
  const e1a = xaAirVCheckFnRets(frets, 0n, fnName, e0b);
  const rmvc = xaAirVCountMvTypes(frets, 0n, 0n);
  const e1b = (
    (al_truthy(xaAirVHasAttrP(fattrs, "var-results")) &&
      (!(al_equal(frets, ["val", "val", "val", "val", "val", "val", "val", "val"]))))
      ? xaAirVPushErr(e1a, fnName, null, null, "Function attr var-results requires eight val result slots")
      : e1a
  );
  const e1 = xaAirVCheckMvCounts(head(rmvc), tail(rmvc), "Function return signature", fnName, null, null, e1b);
  if ((nb <= 0n)) {
    const errs = reverse(xaAirVPushErr(e1, fnName, null, null, "Function has no basic blocks"));
    return [al_bool((errs === null)), errs];
  } else {
    const blk0 = xaAirVBlkAt(blocks, 0n);
    const e2 = xaAirVCheckEntryParamsLoop(fparams, xaAirBlkParams(blk0), 0n, fnName, xaAirBlkName(blk0), e1);
    const featMask0 = xaAirVParamsFeatMask(fparams, valtbl, 0n);
    const sres = xaAirVCheckBlksStruct(blocks, 0n, nb, blkidx, valtbl, dataMap, fnMap, frets, new Map(), featMask0, fnName, privP, e2);
    const seenDefs = nth(0n, sres);
    const e3 = nth(1n, sres);
    const featMask = nth(2n, sres);
    const e4 = xaAirVCheckValtblEntries(orderedVars, valtbl, seenDefs, fnName, e3);
    const e5 = xaAirVCheckUniqueConstValtblBlks(orderedVars, valtbl, blocks, fnName, e4);
    const cfg = xaAirVBuildCfgOpts(blocks, 0n, nb, blkidx, new Map(), new Map(), new Map(), new Map(), new Map(), al_bool((!((featMask & 32n) === 0n))));
    const edgesM = nth(0n, cfg);
    const succsM = nth(1n, cfg);
    const predsM = nth(2n, cfg);
    const inEdgesM = nth(3n, cfg);
    const htargetsM = nth(4n, cfg);
    const s0 = xaSbGetVal(0n, succsM);
    const rpo = xaAirVDfsRpoLoop([cons(0n, s0)], xaSbPut(0n, true, new Map()), null, succsM);
    const rpoNum = xaAirVBuildRpoNum(rpo, 0n, new Map());
    const idom = xaAirVComputeIdomLoop(rpo, predsM, xaSbPut(0n, 0n, new Map()), rpoNum);
    const e6 = xaAirVCheckDomBlks(blocks, 0n, nb, rpoNum, valtbl, idom, htargetsM, fnName, e5);
    const usesM = (
      (!((featMask & 24n) === 0n))
        ? xaAirVCountFnUses(blocks, 0n, nb, valtbl, new Map())
        : new Map()
    );
    const e7 = xaAirVCheckUniqueBlksUses(blocks, 0n, nb, inEdgesM, valtbl, usesM, fnName, e6);
    const rres = (
      ((e7 === null) && ((featMask & 97n) === 0n))
        ? cons(new Map(), e7)
        : xaAirVCheckRegionsCfg(fn, orderedVars, al_bool((!((featMask & 1n) === 0n))), succsM, e7)
    );
    const rstackM = head(rres);
    const e8 = tail(rres);
    const doYoungWb = (al_truthy(allowPrivP) ? allowPrivP : al_bool((!((featMask & 4n) === 0n))));
    const doP1 = (al_truthy(allowPrivP) ? allowPrivP : al_bool((!((featMask & 2n) === 0n))));
    const hptrs = (al_truthy(doYoungWb) ? xaAirVComputeHeapPtrs(blocks, edgesM) : new Map());
    const e9 = (
      al_truthy(doYoungWb)
        ? xaAirVCheckYoungAndWb(fn, rpo, rpoNum, succsM, inEdgesM, hptrs, fnMap, privP, orderedVars, e8)
        : e8
    );
    const e10 = xaAirVCheckP1AndAllocExt(fn, rpoNum, rstackM, dataMap, fnMap, privP, orderedVars, doP1, doYoungWb, e9);
    const e11 = (
      (!((featMask & 8n) === 0n))
        ? xaAirVCheckConsumeUses(fn, rpoNum, rstackM, orderedVars, usesM, e10)
        : e10
    );
    const e12 = xaAirVCheckCapsAndEffects(fn, modAttrs, allowPrivP, fnMap, rpo, succsM, rpoNum, e11);
    const errs = reverse(e12);
    return [al_bool((errs === null)), errs];
  }
}

/** Verifies a single AIR function with privileged mode enabled and an empty static data map. */
export function xaAirVerifyFn(fn: unknown, modAttrs: unknown, fnMap: unknown): unknown {
  return xaAirVVerifyFnOpts(fn, modAttrs, fnMap, new Map(), true);
}

/** Builds the module's static data label map while checking for duplicate labels, valid kinds, and valid payloads. */
export function xaAirVBuildDataMapOpts(dataList: unknown, dataMap: unknown, privP: unknown, errs: unknown): unknown {
  if ((dataList === null)) {
    return cons(dataMap, errs);
  } else {
    const d = head(dataList);
    const lbl = al_str(nth(0n, d));
    const kind = al_str(nth(1n, d));
    const hasPl = (pairp(tail(d)) && pairp(tail(tail(d))));
    const payload = (al_truthy(hasPl) ? nth(2n, d) : null);
    const e1 = (
      (!(al_truthy(xaSbHasP(lbl, dataMap))))
        ? errs
        : xaAirVPushErr(errs, "<module>", null, null, ("Duplicate data label " + lbl))
    );
    const e2 = (
      (al_truthy(xaAirDataKindValidP(kind)) || al_truthy(xaAirTypeValidP(kind)))
        ? e1
        : xaAirVPushErr(e1, "<module>", null, null, xaCat4("Invalid data kind ", kind, " on ", lbl))
    );
    const e3 = (
      ((hasPl === null) || al_truthy(xaAirVDataPayloadOkP(kind, payload)))
        ? e2
        : xaAirVPushErr(e2, "<module>", null, null, xaCat4("Invalid ", kind, " data payload on ", lbl))
    );
    const e4 = (
      ((privP === null) && al_equal(kind, "raw"))
        ? xaAirVPushErr(e3, "<module>", null, null, ("Raw data section requires privileged module on " + lbl))
        : e3
    );
    return xaAirVBuildDataMapOpts(tail(dataList), xaSbPut(lbl, kind, dataMap), privP, e4);
  }
}

/** Builds the module static-data kind map with privileged data kinds enabled by default. */
export function xaAirVBuildDataMap(dataList: unknown, dataMap: unknown, errs: unknown): unknown {
  return xaAirVBuildDataMapOpts(dataList, dataMap, true, errs);
}

/** Builds the module's function lookup table while rejecting duplicate function names. */
export function xaAirVBuildFnMap(funcs: unknown, fnMap: unknown, errs: unknown): unknown {
  if ((funcs === null)) {
    return cons(fnMap, errs);
  } else {
    const fn = head(funcs);
    const nm = xaAirFnName(fn);
    if ((!(al_truthy(xaSbHasP(nm, fnMap))))) {
      return xaAirVBuildFnMap(tail(funcs), xaSbPut(nm, fn, fnMap), errs);
    } else {
      return xaAirVBuildFnMap(tail(funcs), fnMap, xaAirVPushErr(errs, nm, null, null, "Duplicate function name in module"));
    }
  }
}

/** Identifies runtime-reserved linker labels (_start, rt_gc_entry, xa_init_program) forbidden as entry aliases. */
export function xaAirVReservedEntryLblP(lbl: unknown): unknown {
  return (al_equal(lbl, "_start") || (al_equal(lbl, "rt_gc_entry") || al_equal(lbl, "xa_init_program")));
}

/** Validates exported (entry ...) alias names against duplicates, function names, and reserved labels. */
export function xaAirVCheckEntryNamesLoop(xs: unknown, fnName: unknown, fnMap: unknown, seenAliases: unknown, errs: unknown): unknown {
  if ((xs === null)) {
    return cons(seenAliases, errs);
  } else {
    const x = head(xs);
    if ((stringp(x) || symbolp(x))) {
      const anm = (stringp(x) ? x : symbolToString(x));
      const e1 = (
        (!(al_truthy(xaSbHasP(anm, seenAliases))))
          ? errs
          : xaAirVPushErr(errs, fnName, null, null, ("Duplicate entry alias " + anm))
      );
      const e2 = (
        (!(al_truthy(xaSbHasP(anm, fnMap))))
          ? e1
          : xaAirVPushErr(e1, fnName, null, null, ("Entry alias collides with function name " + anm))
      );
      const e3 = (
        (xaAirVReservedEntryLblP(anm) === null)
          ? e2
          : xaAirVPushErr(e2, fnName, null, null, ("Entry alias collides with reserved label " + anm))
      );
      const nsa = ((!(al_truthy(xaSbHasP(anm, seenAliases)))) ? xaSbPut(anm, true, seenAliases) : seenAliases);
      return xaAirVCheckEntryNamesLoop(tail(xs), fnName, fnMap, nsa, e3);
    } else if ((pairp(x) && al_truthy(xaAirProperListP(x)))) {
      return xaAirVCheckEntryNamesLoop(xaAppendFast(x, tail(xs)), fnName, fnMap, seenAliases, errs);
    } else {
      return xaAirVCheckEntryNamesLoop(tail(xs), fnName, fnMap, seenAliases, errs);
    }
  }
}

/** Scans a function's attribute list to verify all (entry ...) alias declarations. */
export function xaAirVCheckFnEntryAliases(attrs: unknown, fnName: unknown, fnMap: unknown, seenAliases: unknown, errs: unknown): unknown {
  if ((attrs === null)) {
    return cons(seenAliases, errs);
  } else {
    const it = head(attrs);
    if ((pairp(it) && al_equal(stringDowncase(al_str(head(it))), "entry") && pairp(tail(it)))) {
      const res = xaAirVCheckEntryNamesLoop(tail(it), fnName, fnMap, seenAliases, errs);
      return xaAirVCheckFnEntryAliases(tail(attrs), fnName, fnMap, head(res), tail(res));
    } else {
      return xaAirVCheckFnEntryAliases(tail(attrs), fnName, fnMap, seenAliases, errs);
    }
  }
}

/** Verifies uniqueness and non-collision of (entry ...) aliases across every function in a module. */
export function xaAirVCheckAllEntryAliases(funcs: unknown, fnMap: unknown, seenAliases: unknown, errs: unknown): unknown {
  if ((funcs === null)) {
    return errs;
  } else {
    const fn = head(funcs);
    const res = xaAirVCheckFnEntryAliases(xaAirFnAttrs(fn), xaAirFnName(fn), fnMap, seenAliases, errs);
    return xaAirVCheckAllEntryAliases(tail(funcs), fnMap, head(res), tail(res));
  }
}

/** Verifies every function in a module sequentially and accumulates all verifier diagnostics. */
export function xaAirVVerifyFuncsLoop(funcs: unknown, modAttrs: unknown, fnMap: unknown, dataMap: unknown, allowPrivP: unknown, accErrs: unknown): unknown {
  if ((funcs === null)) {
    return accErrs;
  } else {
    const res = xaAirVVerifyFnOpts(head(funcs), modAttrs, fnMap, dataMap, allowPrivP);
    const ferrs = nth(1n, res);
    return xaAirVVerifyFuncsLoop(tail(funcs), modAttrs, fnMap, dataMap, allowPrivP, xaRevPrepend(ferrs, accErrs));
  }
}

/** Verifies an AIR module's attributes, static data, entry aliases, and functions with optional privilege allowance. */
export function xaAirVerifyModOpts(mod: unknown, allowPrivP: unknown): unknown {
  const funcs = xaAirModFuncs(mod);
  const modAttrs = xaAirModAttrs(mod);
  const dataList = xaAirModData(mod);
  const ep = (
    ((allowPrivP === null) && al_truthy(xaAirVHasAttrP(modAttrs, "privileged")))
      ? [("[AIR verify] " + (al_str(xaAirModName(mod)) + ": Module declares privileged attr without allow-privileged-p"))]
      : null
  );
  const modPrivP = (al_truthy(allowPrivP) ? xaAirVHasAttrP(modAttrs, "privileged") : null);
  const dmRes = xaAirVBuildDataMapOpts(dataList, new Map(), modPrivP, ep);
  const dataMap = head(dmRes);
  const e0 = tail(dmRes);
  const fmRes = xaAirVBuildFnMap(funcs, new Map(), e0);
  const fnMap = head(fmRes);
  const e1 = tail(fmRes);
  const e1b = xaAirVCheckAllEntryAliases(funcs, fnMap, new Map(), e1);
  const e2 = xaAirVVerifyFuncsLoop(funcs, modAttrs, fnMap, dataMap, allowPrivP, e1b);
  const errs = reverse(e2);
  return [al_bool((errs === null)), errs];
}

/** Public entry point verifying an unprivileged air-mod record. */
export function xaAirVerifyMod(mod: unknown): unknown {
  return xaAirVerifyModOpts(mod, null);
}

/** Parses and verifies textual AIR source as an unprivileged module. */
export function xaAirVerifyStr(src: unknown): unknown {
  const pr = xaAirParseStr(src);
  if ((head(pr) === null)) {
    return [null, [tail(pr)]];
  } else {
    return xaAirVerifyMod(tail(pr));
  }
}

/** Parses and verifies textual AIR source with privileged module features permitted. */
export function xaAirVerifyStrPriv(src: unknown): unknown {
  const pr = xaAirParseStr(src);
  if ((head(pr) === null)) {
    return [null, [tail(pr)]];
  } else {
    return xaAirVerifyModOpts(tail(pr), true);
  }
}

/** Self-test helper verifying expected byte offsets and non-scanned flags for M4a privileged TC slots. */
export function xaAirM4aCheckTcSlots(slots: unknown, errs: unknown): unknown {
  if ((slots === null)) {
    return errs;
  } else {
    const s = head(slots);
    const nm = head(s);
    const off = nth(1n, s);
    const info = xaAirTcSlotInfo(nm);
    const e1 = (
      (pairp(info) && al_equal(head(info), off) && (nth(1n, info) === null))
        ? errs
        : cons(("tc-slot mismatch: " + nm), errs)
    );
    return xaAirM4aCheckTcSlots(tail(slots), e1);
  }
}

/** Self-test helper asserting that every negative AIR test case parses cleanly but fails verification. */
export function xaAirM4aCheckRejectAll(cases: unknown, privOpt: unknown, errs: unknown): unknown {
  if ((cases === null)) {
    return errs;
  } else {
    const c = head(cases);
    const tag = head(c);
    const src = nth(1n, c);
    const pr = xaAirParseStr(src);
    const e1 = (
      (head(pr) === null)
        ? cons((tag + ": parse failed"), errs)
        : (() => {
          const vr = xaAirVerifyModOpts(tail(pr), privOpt);
          if ((head(vr) === null)) {
            return errs;
          } else {
            return cons((tag + ": expected reject, got pass"), errs);
          }
        })()
    );
    return xaAirM4aCheckRejectAll(tail(cases), privOpt, e1);
  }
}

/** Self-test helper asserting that every positive AIR test case parses and passes verification cleanly. */
export function xaAirM4aCheckPassAll(cases: unknown, privOpt: unknown, errs: unknown): unknown {
  if ((cases === null)) {
    return errs;
  } else {
    const c = head(cases);
    const tag = head(c);
    const src = nth(1n, c);
    const pr = xaAirParseStr(src);
    const e1 = (
      (head(pr) === null)
        ? cons(xaCat3(tag, ": parse failed: ", al_str(tail(pr))), errs)
        : (() => {
          const vr = xaAirVerifyModOpts(tail(pr), privOpt);
          if (al_truthy(head(vr))) {
            return errs;
          } else {
            return cons(xaCat3(tag, ": expected pass, got ", al_str(nth(1n, vr))), errs);
          }
        })()
    );
    return xaAirM4aCheckPassAll(tail(cases), privOpt, e1);
  }
}

/** Self-test helper asserting that every malformed AIR test case is rejected by the parser. */
export function xaAirM4aCheckParseReject(cases: unknown, errs: unknown): unknown {
  if ((cases === null)) {
    return errs;
  } else {
    const c = head(cases);
    const tag = head(c);
    const src = nth(1n, c);
    const pr = xaAirParseStr(src);
    const e1 = ((head(pr) === null) ? errs : cons((tag + ": expected parse reject, got pass"), errs));
    return xaAirM4aCheckParseReject(tail(cases), e1);
  }
}

/** True when some verifier error string in `vr-errs` contains `needle`. */
export function xaAirM4aErrsHaveP(vrErrs: unknown, needle: unknown): unknown {
  if ((!pairp(vrErrs))) {
    return null;
  } else if ((stringp(head(vrErrs)) && (stringFind(head(vrErrs), needle, 0n) >= 0n))) {
    return true;
  } else {
    return xaAirM4aErrsHaveP(tail(vrErrs), needle);
  }
}

/**
 * Self-test helper asserting each `(tag src needle)` case is rejected with an error containing `needle`, so an
 * unrelated rejection cannot mask a missing check.
 */
export function xaAirM4aCheckRejectMsg(cases: unknown, privOpt: unknown, errs: unknown): unknown {
  if ((cases === null)) {
    return errs;
  } else {
    const c = head(cases);
    const tag = head(c);
    const pr = xaAirParseStr(nth(1n, c));
    const e1 = (
      (head(pr) === null)
        ? cons((tag + ": parse failed"), errs)
        : (() => {
          const vr = xaAirVerifyModOpts(tail(pr), privOpt);
          if (al_truthy(head(vr))) {
            return cons((tag + ": expected reject, got pass"), errs);
          } else if (al_truthy(xaAirM4aErrsHaveP(nth(1n, vr), nth(2n, c)))) {
            return errs;
          } else {
            return cons(xaCat3(tag, ": rejected without the expected error: ", al_str(nth(1n, vr))), errs);
          }
        })()
    );
    return xaAirM4aCheckRejectMsg(tail(cases), privOpt, e1);
  }
}

/**
 * Raw ptr moved through memory: unprivileged rejects at the access, privileged Rule P1 poisons the reload after a
 * safepoint, and a reload before any safepoint (or as a laundered i64) stays legal privileged runtime code.
 */
export function xaAirM4aPtrMemErrs(errs: unknown): unknown {
  const helper = "(func helper ((x val)) -> (val) (attrs (effects alloc move hp) (caps)) (block entry ((x val)) (= (c val) (h.cons x x)) (ret c)))";
  const sig = "(func f ((x val)) -> (i64) (attrs (effects read write alloc move hp trap) (caps)) (block entry ((x val)) ";
  const viaMem = (sig + "(= (p ptr) (l.addr x)) (l.store (type ptr) x (i 8) p) (= (_c val) (call helper x)) " + "(= (p2 ptr) (l.load (type ptr) x (i 8))) (= (w i64) (l.load (type i64) p2 (i 0))) (ret w)))");
  const negUnpriv = [
    [
      "unpriv-ptr-through-memory",
      ("(air-module m " + helper + " " + viaMem + ")"),
      "moves a raw ptr through memory"
    ],
    [
      "unpriv-ptr-loadx",
      ("(air-module m " + sig + "(= (q ptr) (l.loadx (type ptr) x (i 0) (i 8) (i 7))) " + "(= (w i64) (l.load (type i64) q (i 0))) (ret w))))"),
      "l.loadx moves a raw ptr"
    ],
    [
      "unpriv-ptr-storex",
      ("(air-module m " + sig + "(= (p ptr) (l.addr x)) (l.storex (type ptr) x (i 0) (i 8) (i 7) p) (ret (i 0)))))"),
      "l.storex moves a raw ptr"
    ]
  ];
  const negPriv = [
    [
      "p1-ptr-through-memory",
      ("(air-module m (attrs privileged) " + helper + " " + viaMem + ")"),
      "Rule P1 violation: ptr p2 used after a safepoint"
    ],
    [
      "p1-ptr-through-memory-join",
      ("(air-module m (attrs privileged) " + helper + " " + "(func f ((x val) (k i64)) -> (i64) (attrs (effects read write alloc move hp trap) (caps)) " + "(block entry ((x val) (k i64)) (= (p ptr) (l.addr x)) (l.store (type ptr) x (i 8) p) " + "(= (c b1) (l.eq k (i 0))) (br c sp nosp)) " + "(block sp () (= (_c val) (call helper x)) (jump j)) (block nosp () (jump j)) " + "(block j () (= (p2 ptr) (l.load (type ptr) x (i 8))) (= (w i64) (l.load (type i64) p2 (i 0))) (ret w))))"),
      "Rule P1 violation: ptr p2 used after a safepoint"
    ]
  ];
  const posPriv = [
    [
      "p1-ptr-memory-before-safepoint",
      ("(air-module m (attrs privileged) " + helper + " " + sig + "(= (p ptr) (l.addr x)) (l.store (type ptr) x (i 8) p) (= (p2 ptr) (l.load (type ptr) x (i 8))) " + "(= (w i64) (l.load (type i64) p2 (i 0))) (= (_c val) (call helper x)) (ret w))))")
    ],
    [
      "p1-ptr-memory-laundered-i64",
      ("(air-module m (attrs privileged) " + helper + " " + sig + "(= (p ptr) (l.addr x)) (l.store (type ptr) x (i 8) p) (= (_c val) (call helper x)) " + "(= (w i64) (l.load (type i64) x (i 8))) (ret w))))")
    ]
  ];
  return xaAirM4aCheckPassAll(posPriv, true, xaAirM4aCheckRejectMsg(negPriv, true, xaAirM4aCheckRejectMsg(negUnpriv, null, errs)));
}

/** End-to-end M4a self-test covering privileged ops, round-trip printing, and negative privilege/P1/TC/data/entry cases. */
export function xaAirM4aSelftest(): unknown {
  const e0 = xaAirM4aCheckTcSlots([
    ["thread-kind", 8n],
    ["old-alt-start", 64n],
    ["old-alt-end", 72n],
    ["semi-size", 80n],
    ["is-major", 96n],
    ["weak-sym-head", 104n],
    ["weak-sym-dirty", 112n],
    ["gc-minor-cnt", 144n],
    ["gc-major-cnt", 152n],
    ["gc-bytes-alloc", 160n],
    ["gc-bytes-live", 168n],
    ["non-main", 272n],
    ["equal-depth", 440n],
    ["fmt-depth", 448n],
    ["errbuf", 65536n],
    ["efw", 66560n]
  ], null);
  const privSrc = "(air-module m4a_priv\n              (attrs privileged)\n              (data d_bytes bytes \"abc\")\n              (data d_bytes_list bytes (65 66 67))\n              (data d_raw raw (1 2 3 4))\n              (data d_str string \"ok\")\n              (func helper ((x val)) -> (val)\n                (attrs (effects alloc move hp) (caps))\n                (block entry ((x val))\n                  (= (c val) (h.cons x x))\n                  (ret c)))\n              (func rt_priv_fn ((x val) (n i64)) -> (val)\n                (attrs (effects read write alloc move hp trap div sync) noguard (entry \"rt_b_not\" \"rt_b_not2\"))\n                (block entry ((x val) (n i64))\n                  (= (hp0 i64) (l.hp.get))\n                  (= (hl0 i64) (l.hl.get))\n                  (= (fp0 i64) (l.fp.get))\n                  (= (sa i64) (l.sym.addr (sym rt_symtab)))\n                  (= (p0 ptr) (l.i64.to.ptr hp0))\n                  (= (p1 ptr) (l.ptr.add p0 (i 8)))\n                  (= (i1 i64) (l.ptr.to.i64 p1))\n                  (l.hp.set hp0)\n                  (l.hl.set hl0)\n                  (l.memcpy p1 p0 (i 8))\n                  (l.memset p1 (i 0) (i 8))\n                  (= (_wr i64) (l.sys write (i 1) p0 (i 8)))\n                  (= (ap ptr) (l.addr x))\n                  (= (ai i64) (l.ptr.to.i64 ap))\n                  (= (_c val) (call helper x))\n                  (= (ap2 ptr) (l.i64.to.ptr ai))\n                  (= (ap3 ptr) (l.ptr.add ap2 (i 8)))\n                  (l.store val ap3 (i 0) x)\n                  (= (abuf ptr) (l.alloca (i 24)))\n                  (l.store i64 abuf (i 0) (i 99))\n                  (= (abuf_i i64) (l.ptr.to.i64 abuf))\n                  (l.icache.flush abuf_i (i 32))\n                  (= (_stx i64) (l.sys statx (i -100) abuf (i 0) (i 0) abuf))\n                  (= (_prc i64) (l.sys prctl (i 15) abuf_i (i 0) (i 0) (i 0)))\n                  (= (_sec i64) (l.sys seccomp (i 0) (i 0) abuf))\n                  (= (_cr i64) (l.sys close_range (i 3) (i 10) (i 0)))\n                  (= (_fc i64) (l.sys fchmod (i 3) (i 420)))\n                  (= (_fca i64) (l.sys fchmodat (i -100) abuf (i 420) (i 0)))\n                  (= (_ac4 i64) (l.sys accept4 (i 3) abuf abuf (i 0)))\n                  (= (_prl i64) (l.sys prlimit64 (i 0) (i 7) abuf abuf))\n                  (= (v0 val) (l.val.from.i64 n))\n                  (= (tc0 i64) (l.tc.load i64 (sym gc-minor-cnt)))\n                  (l.tc.store i64 (sym gc-minor-cnt) tc0)\n                  (l.tc.store i64 (sym old-alt-start) n)\n                  (ret v0))))";
  const p1 = xaAirParseStr(privSrc);
  const e1 = (
    (head(p1) === null)
      ? cons(("priv-parse: " + al_str(tail(p1))), e0)
      : (() => {
        const s1 = xaAirPrintMod(tail(p1));
        const p2 = xaAirParseStr(s1);
        const vpriv = xaAirVerifyStrPriv(s1);
        const vunpriv = xaAirVerifyStr(s1);
        const eRt = (
          (al_truthy(head(p2)) && al_equal(s1, xaAirPrintMod(tail(p2))))
            ? e0
            : cons("priv-roundtrip mismatch", e0)
        );
        const eVp = (al_truthy(head(vpriv)) ? eRt : cons(("priv-verify failed: " + al_str(nth(1n, vpriv))), eRt));
        if ((head(vunpriv) === null)) {
          return eVp;
        } else {
          return cons("priv-mod unexpectedly passed unpriv verify", eVp);
        }
      })()
  );
  const posUnprivTc = xaAirVerifyStr("(air-module m_unpriv_tc\n                (func f () -> (val)\n                  (attrs (effects read) (caps))\n                  (block entry ()\n                    (= (v val) (l.tc.load extra-args (i 0)))\n                    (ret v))))");
  const e1b = (
    al_truthy(head(posUnprivTc))
      ? e1
      : cons(("pos-unpriv-tc failed: " + al_str(nth(1n, posUnprivTc))), e1)
  );
  const negUnpriv = [
    [
      "unpriv-ptr-to-i64",
      "(air-module m (func f ((p ptr)) -> (i64) (attrs (effects) (caps)) (block entry ((p ptr)) (= (r i64) (l.ptr.to.i64 p)) (ret r))))"
    ],
    [
      "unpriv-i64-to-ptr",
      "(air-module m (func f ((n i64)) -> (ptr) (attrs (effects) (caps)) (block entry ((n i64)) (= (p ptr) (l.i64.to.ptr n)) (ret p))))"
    ],
    [
      "unpriv-ptr-add",
      "(air-module m (func f ((p ptr) (n i64)) -> (ptr) (attrs (effects) (caps)) (block entry ((p ptr) (n i64)) (= (r ptr) (l.ptr.add p n)) (ret r))))"
    ],
    [
      "unpriv-val-from-i64",
      "(air-module m (func f ((n i64)) -> (val) (attrs (effects) (caps)) (block entry ((n i64)) (= (r val) (l.val.from.i64 n)) (ret r))))"
    ],
    [
      "unpriv-hp-get",
      "(air-module m (func f () -> (i64) (attrs (effects read) (caps)) (block entry () (= (r i64) (l.hp.get)) (ret r))))"
    ],
    [
      "unpriv-hp-set",
      "(air-module m (func f ((n i64)) -> (i64) (attrs (effects hp) (caps)) (block entry ((n i64)) (l.hp.set n) (ret n))))"
    ],
    [
      "unpriv-hl-get",
      "(air-module m (func f () -> (i64) (attrs (effects read) (caps)) (block entry () (= (r i64) (l.hl.get)) (ret r))))"
    ],
    [
      "unpriv-hl-set",
      "(air-module m (func f ((n i64)) -> (i64) (attrs (effects hp) (caps)) (block entry ((n i64)) (l.hl.set n) (ret n))))"
    ],
    [
      "unpriv-fp-get",
      "(air-module m (func f () -> (i64) (attrs (effects read) (caps)) (block entry () (= (r i64) (l.fp.get)) (ret r))))"
    ],
    [
      "unpriv-sym-addr",
      "(air-module m (func f () -> (i64) (attrs (effects) (caps)) (block entry () (= (r i64) (l.sym.addr (sym rt_symtab))) (ret r))))"
    ],
    [
      "unpriv-noguard",
      "(air-module m (func f ((n i64)) -> (i64) (attrs (effects) noguard (caps)) (block entry ((n i64)) (ret n))))"
    ],
    [
      "unpriv-entry",
      "(air-module m (func f ((n i64)) -> (i64) (attrs (effects) (entry \"bad\") (caps)) (block entry ((n i64)) (ret n))))"
    ],
    [
      "unpriv-entry-upper",
      "(air-module m (func f ((n i64)) -> (i64) (attrs (effects) (\"ENTRY\" \"foo\") (caps)) (block entry ((n i64)) (ret n))))"
    ],
    [
      "unpriv-tc-caps-mask",
      "(air-module m (func f ((n i64)) -> (i64) (attrs (effects write) (caps)) (block entry ((n i64)) (l.tc.store caps-mask n) (ret n))))"
    ],
    [
      "unpriv-tc-sandbox-store",
      "(air-module m (func f ((n i64)) -> (i64) (attrs (effects write) (caps)) (block entry ((n i64)) (l.tc.store sandbox n) (ret n))))"
    ],
    [
      "unpriv-tc-sandbox-index",
      "(air-module m (func f ((n i64)) -> (i64) (attrs (effects read) (caps)) (block entry ((n i64)) (= (r i64) (l.tc.load sandbox n)) (ret r))))"
    ],
    [
      "unpriv-tc-neg-idx",
      "(air-module m (func f ((v val)) -> (val) (attrs (effects write) (caps)) (block entry ((v val)) (l.tc.store extra-args (i -2) v) (ret v))))"
    ],
    [
      "unpriv-tc-oob-idx",
      "(air-module m (func f () -> (val) (attrs (effects read) (caps)) (block entry () (= (v val) (l.tc.load extra-args (i 1024))) (ret v))))"
    ],
    [
      "unpriv-tc-dyn-idx",
      "(air-module m (func f ((dyn_i i64)) -> (val) (attrs (effects read) (caps)) (block entry ((dyn_i i64)) (= (v val) (l.tc.load extra-args dyn_i)) (ret v))))"
    ],
    [
      "unpriv-alloca",
      "(air-module m (func f () -> (ptr) (attrs (effects) (caps)) (block entry () (= (p ptr) (l.alloca (i 16))) (ret p))))"
    ],
    [
      "unpriv-icache-flush",
      "(air-module m (func f ((a i64) (n i64)) -> (i64) (attrs (effects sync) (caps)) (block entry ((a i64) (n i64)) (l.icache.flush a n) (ret a))))"
    ]
  ];
  const e2 = xaAirM4aCheckRejectAll(negUnpriv, true, e1b);
  const negPriv = [
    [
      "p1-i64-to-ptr",
      "(air-module m (attrs privileged)\n                  (func helper ((x val)) -> (val) (attrs (effects alloc move hp) (caps)) (block entry ((x val)) (= (c val) (h.cons x x)) (ret c)))\n                  (func f ((x val) (a i64)) -> (i64)\n                    (attrs (effects read alloc move hp trap) (caps))\n                    (block entry ((x val) (a i64))\n                      (= (p ptr) (l.i64.to.ptr a))\n                      (= (_c val) (call helper x))\n                      (= (w i64) (l.load i64 p (i 0)))\n                      (ret w))))"
    ],
    [
      "p1-ptr-param",
      "(air-module m (attrs privileged)\n                  (func helper ((x val)) -> (val) (attrs (effects alloc move hp) (caps)) (block entry ((x val)) (= (c val) (h.cons x x)) (ret c)))\n                  (func f ((x val) (p ptr)) -> (i64)\n                    (attrs (effects read alloc move hp trap) (caps))\n                    (block entry ((x val) (p ptr))\n                      (= (_c val) (call helper x))\n                      (= (w i64) (l.load i64 p (i 0)))\n                      (ret w))))"
    ],
    [
      "p1-ptr-add-param",
      "(air-module m (attrs privileged)\n                  (func helper ((x val)) -> (val) (attrs (effects alloc move hp) (caps)) (block entry ((x val)) (= (c val) (h.cons x x)) (ret c)))\n                  (func f ((x val) (p ptr)) -> (i64)\n                    (attrs (effects read alloc move hp trap) (caps))\n                    (block entry ((x val) (p ptr))\n                      (= (p1 ptr) (l.ptr.add p (i 8)))\n                      (= (_c val) (call helper x))\n                      (= (w i64) (l.load i64 p1 (i 0)))\n                      (ret w))))"
    ],
    [
      "p1-load-ptr",
      "(air-module m (attrs privileged)\n                  (func helper ((x val)) -> (val) (attrs (effects alloc move hp) (caps)) (block entry ((x val)) (= (c val) (h.cons x x)) (ret c)))\n                  (func f ((x val) (p ptr)) -> (i64)\n                    (attrs (effects read alloc move hp trap) (caps))\n                    (block entry ((x val) (p ptr))\n                      (= (p1 ptr) (l.load ptr p (i 0)))\n                      (= (_c val) (call helper x))\n                      (= (w i64) (l.load i64 p1 (i 0)))\n                      (ret w))))"
    ],
    [
      "priv-tc-scalar-idx",
      "(air-module m (attrs privileged)\n                  (func f ((n i64)) -> (i64)\n                    (attrs (effects write) (caps))\n                    (block entry ((n i64))\n                      (l.tc.store gc-minor-cnt (i 0) n)\n                      (ret n))))"
    ],
    [
      "priv-tc-mv-oob",
      "(air-module m (attrs privileged)\n                  (func f () -> (val)\n                    (attrs (effects read) (caps))\n                    (block entry ()\n                      (= (v val) (l.tc.load val mv-roots (i 4)))\n                      (ret v))))"
    ],
    [
      "bad-sym-addr-imm",
      "(air-module m (attrs privileged)\n                  (func f () -> (i64)\n                    (attrs (effects) (caps))\n                    (block entry ()\n                      (= (r i64) (l.sym.addr (i 42)))\n                      (ret r))))"
    ],
    [
      "bad-ptr-to-i64",
      "(air-module m (attrs privileged)\n                  (func f ((a i64)) -> (i64)\n                    (attrs (effects) (caps))\n                    (block entry ((a i64))\n                      (= (r i64) (l.ptr.to.i64 a))\n                      (ret r))))"
    ],
    [
      "bad-sys-arg-val",
      "(air-module m (attrs privileged)\n                  (func f ((x val)) -> (i64)\n                    (attrs (effects read write trap div sync) (caps))\n                    (block entry ((x val))\n                      (= (r i64) (l.sys write x))\n                      (ret r))))"
    ],
    [
      "bad-sys-too-many",
      "(air-module m (attrs privileged)\n                  (func f ((a i64) (b i64) (c i64) (d i64) (e i64) (g i64) (extra i64)) -> (i64)\n                    (attrs (effects read write trap div sync) (caps))\n                    (block entry ((a i64) (b i64) (c i64) (d i64) (e i64) (g i64) (extra i64))\n                      (= (r i64) (l.sys write a b c d e g extra))\n                      (ret r))))"
    ],
    [
      "bad-sys-bogus",
      "(air-module m (attrs privileged)\n                  (func f () -> (i64)\n                    (attrs (effects read write trap div sync) (caps))\n                    (block entry ()\n                      (= (r i64) (l.sys bogus_sys))\n                      (ret r))))"
    ],
    [
      "bad-memcpy-arg",
      "(air-module m (attrs privileged)\n                  (func f ((p ptr)) -> (i64)\n                    (attrs (effects read write) (caps))\n                    (block entry ((p ptr))\n                      (l.memcpy p p p)\n                      (ret (i 0)))))"
    ],
    [
      "bad-memcpy-val",
      "(air-module m (attrs privileged)\n                  (func f ((x val)) -> (i64)\n                    (attrs (effects read write) (caps))\n                    (block entry ((x val))\n                      (l.memcpy x x (i 4))\n                      (ret (i 0)))))"
    ],
    [
      "bad-memset-arg",
      "(air-module m (attrs privileged)\n                  (func f ((p ptr)) -> (i64)\n                    (attrs (effects write) (caps))\n                    (block entry ((p ptr))\n                      (l.memset p p (i 8))\n                      (ret (i 0)))))"
    ],
    [
      "bad-memset-data",
      "(air-module m (attrs privileged)\n                  (data d string \"abc\")\n                  (func f () -> (i64)\n                    (attrs (effects write) (caps))\n                    (block entry ()\n                      (l.memset (data d) (i 65) (i 4))\n                      (ret (i 0)))))"
    ],
    [
      "dup-entry-alias",
      "(air-module m (attrs privileged)\n                  (func f1 () -> (i64) (attrs (effects) (entry \"dup\")) (block entry () (ret (i 1))))\n                  (func f2 () -> (i64) (attrs (effects) (entry \"dup\")) (block entry () (ret (i 2)))))"
    ],
    [
      "entry-fn-collision",
      "(air-module m (attrs privileged)\n                  (func foo () -> (i64) (attrs (effects)) (block entry () (ret (i 1))))\n                  (func bar () -> (i64) (attrs (effects) (entry \"foo\")) (block entry () (ret (i 2)))))"
    ],
    [
      "entry-reserved-collision",
      "(air-module m (attrs privileged)\n                  (func f1 () -> (i64) (attrs (effects) (entry \"_start\")) (block entry () (ret (i 1)))))"
    ],
    [
      "bad-alloca-zero",
      "(air-module m (attrs privileged)\n                  (func f () -> (ptr) (attrs (effects)) (block entry () (= (p ptr) (l.alloca (i 0))) (ret p))))"
    ],
    [
      "bad-alloca-too-big",
      "(air-module m (attrs privileged)\n                  (func f () -> (ptr) (attrs (effects)) (block entry () (= (p ptr) (l.alloca (i 99999))) (ret p))))"
    ],
    [
      "bad-alloca-dyn",
      "(air-module m (attrs privileged)\n                  (func f ((n i64)) -> (ptr) (attrs (effects)) (block entry ((n i64)) (= (p ptr) (l.alloca n)) (ret p))))"
    ],
    [
      "bad-alloca-dst-i64",
      "(air-module m (attrs privileged)\n                  (func f () -> (i64) (attrs (effects)) (block entry () (= (p i64) (l.alloca (i 16))) (ret p))))"
    ],
    [
      "bad-icache-arg0-ptr",
      "(air-module m (attrs privileged)\n                  (func f ((p ptr) (n i64)) -> (i64) (attrs (effects sync)) (block entry ((p ptr) (n i64)) (l.icache.flush p n) (ret n))))"
    ],
    [
      "bad-icache-no-sync",
      "(air-module m (attrs privileged)\n                  (func f ((a i64) (n i64)) -> (i64) (attrs (effects)) (block entry ((a i64) (n i64)) (l.icache.flush a n) (ret a))))"
    ],
    [
      "p1-alloca-across-call",
      "(air-module m (attrs privileged)\n                  (func helper ((x val)) -> (val) (attrs (effects alloc move hp) (caps)) (block entry ((x val)) (= (c val) (h.cons x x)) (ret c)))\n                  (func f ((x val)) -> (i64)\n                    (attrs (effects read alloc move hp trap) (caps))\n                    (block entry ((x val))\n                      (= (p ptr) (l.alloca (i 16)))\n                      (= (_c val) (call helper x))\n                      (= (w i64) (l.load i64 p (i 0)))\n                      (ret w))))"
    ]
  ];
  const e3 = xaAirM4aPtrMemErrs(xaAirM4aCheckRejectAll(negPriv, true, e2));
  const badDataParse = [
    [
      "bad-bytes-int",
      "(air-module m (data b bytes 123) (func f () -> () (attrs (effects)) (block entry () (ret))))"
    ],
    [
      "bad-bytes-300",
      "(air-module m (data b bytes (300)) (func f () -> () (attrs (effects)) (block entry () (ret))))"
    ],
    [
      "bad-raw-sym",
      "(air-module m (data r raw bad_sym) (func f () -> () (attrs (effects)) (block entry () (ret))))"
    ]
  ];
  const e3b = xaAirM4aCheckParseReject(badDataParse, e3);
  const astBadData = xaAirVerifyMod(xaAirMkMod("m_bad_data", [["b", "bytes", 123n]], null, null));
  const e3c = ((head(astBadData) === null) ? e3b : cons("ast-bad-data unexpectedly verified", e3b));
  const badEntry = xaAirParseStr("(air-module m (func f () -> () (attrs (entry)) (block entry () (ret))))");
  const e4 = ((head(badEntry) === null) ? e3c : cons("empty (entry) unexpectedly parsed", e3c));
  const r1NegUnpriv = [
    [
      "r1-3a-fill-raw-pair",
      "(air-module t_af\n                  (func f () -> (val)\n                    (attrs (effects alloc move hp))\n                    (block entry ()\n                      (= (p ptr) (l.alloc.fill (i 24) (i 6152) (i 1)))\n                      (= (v val) (l.tag p (i 1)))\n                      (ret v))))"
    ],
    [
      "r1-3a-fill-raw-vec",
      "(air-module t_af_vec\n                  (func f () -> (val)\n                    (attrs (effects alloc move hp))\n                    (block entry ()\n                      (= (p ptr) (l.alloc.fill (i 65536) (i 16777320) (i 1)))\n                      (= (v val) (l.tag p (i 5)))\n                      (ret v))))"
    ],
    [
      "r1-3b-dyn-sz-const-hdr",
      "(air-module t_af2\n                  (func f ((n i64)) -> (val)\n                    (attrs (effects write alloc move hp))\n                    (block entry ((n i64))\n                      (= (p ptr) (l.alloc n (i 6152)))\n                      (l.store.wb (type val) p (i 8) nil)\n                      (l.store.wb (type val) p (i 16) nil)\n                      (= (v val) (l.tag p (i 1)))\n                      (ret v))))"
    ],
    [
      "r1-3b-fill-dyn-sz-const-hdr",
      "(air-module t_af2b\n                  (func f ((n i64)) -> (val)\n                    (attrs (effects alloc move hp))\n                    (block entry ((n i64))\n                      (= (p ptr) (l.alloc.fill n (i 6152) nil))\n                      (= (v val) (l.tag p (i 1)))\n                      (ret v))))"
    ],
    [
      "r1-3c-dyn-hdr-unpriv",
      "(air-module t_af3\n                  (func f ((h i64)) -> (val)\n                    (attrs (effects alloc move hp))\n                    (block entry ((h i64))\n                      (= (p ptr) (l.alloc (i 24) h))\n                      (= (v val) (l.tag p (i 1)))\n                      (ret v))))"
    ],
    [
      "r1-7-vmovemask-bad-imm-type",
      "(air-module t_mm_bad\n                  (func f ((p ptr)) -> (i64)\n                    (attrs (effects read))\n                    (block entry ((p ptr))\n                      (= (v (vec i64 2)) (v.load (type (vec i64 2)) p (i 0)))\n                      (= (m i64) (v.movemask (type (vec i32 4)) v))\n                      (ret m))))"
    ],
    [
      "r1-7-vreduce-bad-imm-type",
      "(air-module t_red_bad\n                  (func f ((p ptr)) -> (i64)\n                    (attrs (effects read))\n                    (block entry ((p ptr))\n                      (= (v (vec i64 2)) (v.load (type (vec i64 2)) p (i 0)))\n                      (= (r i64) (v.reduce (sym min) (type (vec i32 4)) v))\n                      (ret r))))"
    ],
    [
      "rev-c1-fill-raw-data",
      "(air-module e1\n                  (data bad raw 956347510529)\n                  (func f () -> (val)\n                    (attrs (effects alloc move hp))\n                    (block entry ()\n                      (= (p ptr) (l.alloc.fill (i 24) (i 6152) (data bad)))\n                      (= (v val) (l.tag p (i 1)))\n                      (ret v))))"
    ],
    [
      "rev-c1-fill-f64-data",
      "(air-module e1f\n                  (data badf f64 1.5000000000000002)\n                  (func f () -> (val)\n                    (attrs (effects alloc move hp))\n                    (block entry ()\n                      (= (p ptr) (l.alloc.fill (i 24) (i 6152) (data badf)))\n                      (= (v val) (l.tag p (i 1)))\n                      (ret v))))"
    ],
    [
      "rev-c1-store-f64-data",
      "(air-module e1s\n                  (data badf f64 1.5000000000000002)\n                  (func f () -> (val)\n                    (attrs (effects write alloc move hp))\n                    (block entry ()\n                      (= (p ptr) (l.alloc (i 24) (i 6152)))\n                      (l.store (type val) p (i 8) (data badf))\n                      (l.store (type val) p (i 16) nil)\n                      (= (v val) (l.tag p (i 1)))\n                      (ret v))))"
    ],
    [
      "rev-c2-small-pair",
      "(air-module e3\n                  (func f () -> (val)\n                    (attrs (effects alloc move hp))\n                    (block entry ()\n                      (= (p ptr) (l.alloc.fill (i 8) (i 2056) nil))\n                      (= (v val) (l.tag p (i 1)))\n                      (ret v))))"
    ],
    [
      "rev-c2-small-cell",
      "(air-module e3c\n                  (func f () -> (val)\n                    (attrs (effects alloc move hp))\n                    (block entry ()\n                      (= (p ptr) (l.alloc.fill (i 8) (i 2088) nil))\n                      (= (v val) (l.tag p (i 5)))\n                      (ret v))))"
    ],
    [
      "rev-c3-vec-fill-no-len",
      "(air-module e4\n                  (func f () -> (val)\n                    (attrs (effects alloc move hp))\n                    (block entry ()\n                      (= (big val) (h.const (i 10000)))\n                      (= (p ptr) (l.alloc.fill (i 32) (i 8296) big))\n                      (= (v val) (l.tag p (i 5)))\n                      (ret v))))"
    ],
    [
      "rev-c3-vec-fill-oob-len",
      "(air-module e4b\n                  (func f () -> (val)\n                    (attrs (effects write alloc move hp))\n                    (block entry ()\n                      (= (p ptr) (l.alloc.fill (i 32) (i 8296) nil))\n                      (l.store (type i64) p (i 8) (i 3))\n                      (= (v val) (l.tag p (i 5)))\n                      (ret v))))"
    ],
    [
      "rev-c3-empty-vec-no-len",
      "(air-module e4c\n                  (func f () -> (val)\n                    (attrs (effects alloc move hp))\n                    (block entry ()\n                      (= (p ptr) (l.alloc (i 16) (i 4200)))\n                      (= (v val) (l.tag p (i 5)))\n                      (ret v))))"
    ],
    [
      "rev-c3-clo-fill",
      "(air-module e5b\n                  (func f () -> (val)\n                    (attrs (effects alloc move hp))\n                    (block entry ()\n                      (= (z val) (h.const (i 0)))\n                      (= (p ptr) (l.alloc.fill (i 40) (i 10272) z))\n                      (= (clo val) (l.tag p (i 4)))\n                      (ret clo))))"
    ],
    [
      "rev-c3-rawstruct-fill",
      "(air-module e5r\n                  (func f () -> (val)\n                    (attrs (effects alloc move hp))\n                    (block entry ()\n                      (= (p ptr) (l.alloc.fill (i 24) (i 6264) nil))\n                      (= (v val) (l.tag p (i 5)))\n                      (ret v))))"
    ],
    [
      "rev-c4-raw-store-untagged-pair",
      "(air-module e8\n                  (func f () -> (val)\n                    (attrs (effects write alloc move hp))\n                    (block entry ()\n                      (= (p ptr) (l.alloc.fill (i 24) (i 6152) nil))\n                      (l.store (type i64) p (i 8) (i 956347510529))\n                      (= (v val) (l.tag p (i 1)))\n                      (ret v))))"
    ],
    [
      "rev-c4-hdr-store-untagged",
      "(air-module e8h\n                  (func f () -> (val)\n                    (attrs (effects write alloc move hp))\n                    (block entry ()\n                      (= (p ptr) (l.alloc.fill (i 24) (i 6152) nil))\n                      (l.store (type i64) p (i 0) (i 0))\n                      (= (v val) (l.tag p (i 1)))\n                      (ret v))))"
    ],
    [
      "rev-h1-fill-ptr",
      "(air-module e6\n                  (func f () -> (val)\n                    (attrs (effects alloc move hp))\n                    (block entry ()\n                      (= (p ptr) (l.alloc.fill (i 24) (i 6152) nil))\n                      (= (vp val) (l.tag p (i 1)))\n                      (= (xp ptr) (l.addr vp))\n                      (= (q ptr) (l.alloc.fill (i 32) (i 8328) xp))\n                      (= (vq val) (l.tag q (i 5)))\n                      (ret vq))))"
    ],
    [
      "rev-h2-vreduce-bogus-op",
      "(air-module h2a\n                  (func f ((p ptr)) -> (i64)\n                    (attrs (effects read))\n                    (block entry ((p ptr))\n                      (= (v (vec i64 2)) (v.load (type (vec i64 2)) p (i 0)))\n                      (= (r i64) (v.reduce (sym bogus) v))\n                      (ret r))))"
    ],
    [
      "rev-h2-vreduce-two-vecs",
      "(air-module h2b\n                  (func f ((p ptr)) -> (i64)\n                    (attrs (effects read))\n                    (block entry ((p ptr))\n                      (= (v1 (vec i64 2)) (v.load (type (vec i64 2)) p (i 0)))\n                      (= (v2 (vec i64 2)) (v.load (type (vec i64 2)) p (i 0)))\n                      (= (r i64) (v.reduce v1 v2))\n                      (ret r))))"
    ],
    [
      "rev-h2-vreduce-float-and",
      "(air-module h2c\n                  (func f ((p ptr)) -> (f64)\n                    (attrs (effects read))\n                    (block entry ((p ptr))\n                      (= (vf (vec f64 2)) (v.load (type (vec f64 2)) p (i 0)))\n                      (= (r f64) (v.reduce (sym and) vf))\n                      (ret r))))"
    ],
    [
      "rev-h3-vmovemask-extra-arg",
      "(air-module h3a\n                  (func f ((p ptr)) -> (i64)\n                    (attrs (effects read))\n                    (block entry ((p ptr))\n                      (= (v (vec i64 2)) (v.load (type (vec i64 2)) p (i 0)))\n                      (= (m i64) (v.movemask v (i 999)))\n                      (ret m))))"
    ],
    [
      "rev-h3-vreduce-extra-arg",
      "(air-module h3b\n                  (func f ((p ptr)) -> (i64)\n                    (attrs (effects read))\n                    (block entry ((p ptr))\n                      (= (v (vec i64 2)) (v.load (type (vec i64 2)) p (i 0)))\n                      (= (r i64) (v.reduce (sym min) v (i 999)))\n                      (ret r))))"
    ],
    [
      "rev-h3-vreduce-type-extra-arg",
      "(air-module h3c\n                  (func f ((p ptr)) -> (i64)\n                    (attrs (effects read))\n                    (block entry ((p ptr))\n                      (= (v (vec i64 2)) (v.load (type (vec i64 2)) p (i 0)))\n                      (= (r i64) (v.reduce (type (vec i64 2)) v (i 999)))\n                      (ret r))))"
    ]
  ];
  const e5 = xaAirM4aCheckRejectAll(r1NegUnpriv, null, e4);
  const r1PosUnpriv = [
    [
      "r1-3-pos-fill-val-pair",
      "(air-module t_af_ok1\n                  (func f () -> (val)\n                    (attrs (effects alloc move hp))\n                    (block entry ()\n                      (= (p ptr) (l.alloc.fill (i 24) (i 6152) nil))\n                      (= (v val) (l.tag p (i 1)))\n                      (ret v))))"
    ],
    [
      "r1-3-pos-fill-raw-i64vec",
      "(air-module t_af_ok2\n                  (func f () -> (val)\n                    (attrs (effects alloc move hp))\n                    (block entry ()\n                      (= (p ptr) (l.alloc.fill (i 32) (i 8328) (i 0)))\n                      (= (v val) (l.tag p (i 5)))\n                      (ret v))))"
    ],
    [
      "rev-c3-pos-vec-fill-with-len",
      "(air-module t_af_vec_ok\n                  (func f () -> (val)\n                    (attrs (effects write alloc move hp))\n                    (block entry ()\n                      (= (p ptr) (l.alloc.fill (i 32) (i 8296) nil))\n                      (l.store (type i64) p (i 8) (i 2))\n                      (= (v val) (l.tag p (i 5)))\n                      (ret v))))"
    ],
    [
      "rev-h2-pos-vreduce-upper-min",
      "(air-module t_red_upper\n                  (func f ((p ptr)) -> (i64)\n                    (attrs (effects read))\n                    (block entry ((p ptr))\n                      (= (v (vec i64 2)) (v.load (type (vec i64 2)) p (i 0)))\n                      (= (r i64) (v.reduce \"MIN\" v))\n                      (ret r))))"
    ],
    [
      "r1-7-pos-vreduce-sym",
      "(air-module t_red\n                  (func f ((p ptr)) -> (i64)\n                    (attrs (effects read))\n                    (block entry ((p ptr))\n                      (= (v (vec i64 2)) (v.load (type (vec i64 2)) p (i 0)))\n                      (= (r1 i64) (v.reduce (sym min) v))\n                      (= (r2 i64) (v.reduce (sym add) (type (vec i64 2)) v))\n                      (= (r3 i64) (v.reduce (type (vec i64 2)) v))\n                      (= (r4 i64) (v.reduce v))\n                      (= (s1 i64) (l.add r1 r2))\n                      (= (s2 i64) (l.add r3 r4))\n                      (= (s3 i64) (l.add s1 s2))\n                      (ret s3))))"
    ],
    [
      "r1-7-pos-vmovemask-type",
      "(air-module t_mm\n                  (func f ((p ptr)) -> (i64)\n                    (attrs (effects read))\n                    (block entry ((p ptr))\n                      (= (v (vec i64 2)) (v.load (type (vec i64 2)) p (i 0)))\n                      (= (m1 i64) (v.movemask (type (vec i64 2)) v))\n                      (= (m2 i64) (v.movemask v))\n                      (= (s i64) (l.add m1 m2))\n                      (ret s))))"
    ]
  ];
  const e6 = xaAirM4aCheckPassAll(r1PosUnpriv, null, e5);
  const owNeg = [
    [
      "rev-ow-pair-tag5-far",
      "(air-module ow1 (func f ((x val)) -> (i64) (attrs (effects read) (caps))\n                  (block entry ((x val)) (= (p val) (h.refine x (kind pair))) (= (q val) (h.refine p (tag 5)))\n                    (= (w i64) (l.load i64 q (i 4096))) (ret w))))"
    ],
    [
      "rev-ow-pair-tag5-car",
      "(air-module ow2 (func f ((x val)) -> (val) (attrs (effects read) (caps))\n                  (block entry ((x val)) (= (p val) (h.refine x (kind pair))) (= (q val) (h.refine p (tag 5)))\n                    (= (w val) (l.load val q (i 7))) (ret w))))"
    ],
    [
      "rev-ow-string-tag5-past-hdr",
      "(air-module ow3 (func f ((x val)) -> (i64) (attrs (effects read) (caps))\n                  (block entry ((x val)) (= (p val) (h.refine x (kind string))) (= (q val) (h.refine p (tag 5)))\n                    (= (w i64) (l.load i64 q (i 3))) (ret w))))"
    ],
    [
      "rev-ow-pair-tag0-word",
      "(air-module ow4 (func f ((x val)) -> (i64) (attrs (effects read) (caps))\n                  (block entry ((x val)) (= (p val) (h.refine x (kind pair))) (= (q val) (h.refine p (tag 0)))\n                    (= (w i64) (l.load i64 q (i 8))) (ret w))))"
    ]
  ];
  const e7 = xaAirM4aCheckRejectAll(owNeg, null, e6);
  const owPos = [
    [
      "rev-ow-pos-string-tag5-hdr",
      "(air-module ow5 (func f ((x val)) -> (i64) (attrs (effects read) (caps))\n                  (block entry ((x val)) (= (p val) (h.refine x (kind string))) (= (q val) (h.refine p (tag 5)))\n                    (= (w i64) (l.load i64 q (i -5))) (ret w))))"
    ],
    [
      "rev-ow-pos-pair-tag1-cdr",
      "(air-module ow6 (func f ((x val)) -> (val) (attrs (effects read) (caps))\n                  (block entry ((x val)) (= (p val) (h.refine x (kind pair))) (= (q val) (h.refine p (tag 1)))\n                    (= (w val) (l.load val q (i 15))) (ret w))))"
    ]
  ];
  const e8 = xaAirM4aCheckPassAll(owPos, null, e7);
  if ((e8 === null)) {
    return [true, "xa-air-m4a-selftest"];
  } else {
    return [null, "xa-air-m4a-selftest", reverse(e8)];
  }
}

