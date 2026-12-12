// [Alien pure view (ts) | 133 fns, 0 structs | 0 effectful]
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
function al_sub(s: any, i: any, j: any): any { // sub: byte-string slice. APPROXIMATE: a cut inside a multi-byte character decodes to U+FFFD (JS strings cannot hold raw bytes)
  if (typeof s !== "string") return s.slice(al_idx(i), al_idx(j));
  return new TextDecoder().decode(al_bytes(s).slice(al_idx(i), al_idx(j)));
}
function al_vec_ref(v: any, i: any): any { // negative i counts from the end; out of range is an error
  const k = i < 0 ? v.length + al_idx(i) : al_idx(i);
  if (k < 0 || k >= v.length) throw new Error("Index out of bounds");
  return (v instanceof Uint8Array || v instanceof Int32Array) ? BigInt(v[k]) : v[k]; // integer-typed arrays hold Numbers: widen to BigInt
}
const al_wrap = (x: any): any => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

/** True for a reserved record term name (`" rec:<shape>"`). */
export function xaGtrecNameP(nm: unknown): unknown {
  return (stringp(nm) ? ((al_len(nm) >= 6n) ? stringEqAt(nm, 0n, " rec:") : null) : null);
}

/** True for a record term `("g" " rec:<shape>" args)`. */
export function xaGtrecTermP(t0: unknown): unknown {
  return (
    pairp(t0)
      ? (al_equal(head(t0), "g") ? (pairp(tail(t0)) ? xaGtrecNameP(nth(1n, t0)) : null) : null)
      : null
  );
}

/** Mode leaf of a record built from an annotation (rigid: unknown keys are errors). */
export function xaGtrecRigid(): unknown {
  return " rec-rigid";
}

/** Mode leaf of a record inferred from a literal (growable by `put`). */
export function xaGtrecLit(): unknown {
  return " rec-lit";
}

/** Appends the `:<len>:<key>:<r|o>` segment of every sorted field to the shape string `acc`. */
export function xaGtrecShapeLoop(fields: unknown, acc: unknown): unknown {
  if ((fields === null)) {
    return acc;
  } else {
    const k = head(head(fields));
    return xaGtrecShapeLoop(tail(fields), (acc + (":" + (al_str(al_len(k)) + (":" + (k + xaGtrecReqTag(nth(1n, head(fields)))))))));
  }
}

/**
 * Shape tag of a field's requiredness: `:r` required, `:h` required only by `has` narrowing (still deletable),
 * `:o` optional.
 */
export function xaGtrecReqTag(rq: unknown): unknown {
  if (al_eq(rq, sym("has"))) {
    return ":h";
  } else if (al_truthy(rq)) {
    return ":r";
  } else {
    return ":o";
  }
}

/** Injective shape name of a record: open flag, then each sorted key length-prefixed with its requiredness. */
export function xaGtrecShape(fields: unknown, openP: unknown): unknown {
  return xaGtrecShapeLoop(fields, (" rec:" + (al_truthy(openP) ? "o" : "c")));
}

/** Field types of a field list, in order. */
export function xaGtrecFieldTypes(fields: unknown, acc: unknown): unknown {
  if ((fields === null)) {
    return reverse(acc);
  } else {
    return xaGtrecFieldTypes(tail(fields), cons(nth(2n, head(fields)), acc));
  }
}

/**
 * Builds a record term from sorted fields `((key req type) ...)`, the open flag, the row (nil when none) and
 * the mode leaf. A row variable makes the record open.
 */
export function xaGtrecMk(fields: unknown, openP: unknown, row: unknown, mode: unknown): unknown {
  return [
    "g",
    xaGtrecShape(fields, (al_truthy(openP) ? openP : al_bool((!(row === null))))),
    xaAppendFast(xaGtrecFieldTypes(fields, null), [((row === null) ? " rec-nil" : row), mode])
  ];
}

/** Parses the `:<len>:<key>:<r|o>` segments of a shape name from index `i` into `((key req) ...)`. */
export function xaGtrecShapeFields(nm: unknown, i: unknown, acc: unknown): unknown {
  if ((i >= al_len(nm))) {
    return reverse(acc);
  } else {
    const j = stringFind(nm, ":", (i + 1n));
    const kl = xaParseUintStr(al_sub(nm, (i + 1n), j), 0n, 0n);
    const k = al_sub(nm, (j + 1n), (j + (1n + kl)));
    const rq = al_at(nm, (j + (2n + kl)));
    return xaGtrecShapeFields(nm, (j + (3n + kl)), cons([k, (al_equal(rq, 114n) ? true : (al_equal(rq, 104n) ? sym("has") : null))], acc));
  }
}

/** Zips parsed `(key req)` pairs with their argument types into fields; returns `(fields . rest-args)`. */
export function xaGtrecZip(krs: unknown, args: unknown, acc: unknown): unknown {
  if ((krs === null)) {
    return cons(reverse(acc), args);
  } else {
    return xaGtrecZip(tail(krs), tail(args), cons([head(head(krs)), nth(1n, head(krs)), head(args)], acc));
  }
}

/** Unflattened view `(fields open-p row mode)` of a record term (`row` nil when the slot holds `" rec-nil"`). */
export function xaGtrecView(t0: unknown): unknown {
  const nm = nth(1n, t0);
  const z = xaGtrecZip(xaGtrecShapeFields(nm, 6n, null), nth(2n, t0), null);
  const rest = tail(z);
  const row = (pairp(rest) ? head(rest) : null);
  const mode = ((pairp(rest) && pairp(tail(rest))) ? nth(1n, rest) : xaGtrecRigid());
  return [head(z), al_equal(al_at(nm, 5n), 111n), (al_equal(row, " rec-nil") ? null : row), mode];
}

/** Display name of a row variable term for diagnostics. */
export function xaGtrecRowName(row: unknown): unknown {
  if ((pairp(row) && al_equal(head(row), "tp"))) {
    return al_str(nth(1n, row));
  } else {
    return "r";
  }
}

/** Inserts field `f` into sorted fields `xs`, raising the row-label clash when the key is already present. */
export function xaGtrecMergeOne(f: unknown, xs: unknown, pre: unknown, row: unknown): unknown {
  if ((xs === null)) {
    return xaRevPrepend(pre, [f]);
  } else if (al_equal(head(f), head(head(xs)))) {
    throw new Error(("Type error: row " + (xaGtrecRowName(row) + (" already lacks key " + head(f)))));
  } else if (al_truthy(xaRecStrLt(head(f), head(head(xs))))) {
    return xaRevPrepend(pre, cons(f, xs));
  } else {
    return xaGtrecMergeOne(f, tail(xs), cons(head(xs), pre), row);
  }
}

/** Merges the fields a bound row contributes into the outer fields (duplicate labels rejected). */
export function xaGtrecMergeFields(fields: unknown, extra: unknown, row: unknown): unknown {
  if ((extra === null)) {
    return fields;
  } else {
    return xaGtrecMergeFields(xaGtrecMergeOne(head(extra), fields, null, row), tail(extra), row);
  }
}

/**
 * Flattening worker: follows bound rows, merging their fields, until an unbound row variable, a rigid row, an
 * anonymous open tail (`any`), or the end of a closed record.
 */
export function xaGtrecFlatLoop(fields: unknown, openP: unknown, row: unknown, mode: unknown, subst: unknown, n: unknown): unknown {
  if ((row === null)) {
    return [fields, openP, null, mode];
  } else {
    const d = xaGtypDeref(row, subst);
    if ((n > 64n)) {
      throw new Error("Type error: record row chain exceeds the type size budget");
    } else if (al_truthy(xaGtrecTermP(d))) {
      const v = xaGtrecView(d);
      return xaGtrecFlatLoop(xaGtrecMergeFields(fields, nth(0n, v), row), nth(1n, v), nth(2n, v), mode, subst, (n + 1n));
    } else if (((d === null) || stringp(d))) {
      return [fields, true, null, mode];
    } else {
      return [fields, true, d, mode];
    }
  }
}

/**
 * Flattened view `(fields open-p row mode)` of a record term under `subst`: bound rows are merged in, so `row` is
 * nil (closed or anonymous open) or an unbound / rigid row variable.
 */
export function xaGtrecFlat(t0: unknown, subst: unknown): unknown {
  const v = xaGtrecView(t0);
  return xaGtrecFlatLoop(nth(0n, v), nth(1n, v), nth(2n, v), nth(3n, v), subst, 0n);
}

/** Fields of a flattened view. */
export function xaGtrecFFields(fv: unknown): unknown {
  return nth(0n, fv);
}

/** True when a flattened view is open (an anonymous tail or a row variable). */
export function xaGtrecFOpen(fv: unknown): unknown {
  return al_or(nth(1n, fv), () => al_bool((!(nth(2n, fv) === null))));
}

/** Row variable of a flattened view, or nil. */
export function xaGtrecFRow(fv: unknown): unknown {
  return nth(2n, fv);
}

/** True when a flattened view comes from an annotation (rigid mode). */
export function xaGtrecFRigidP(fv: unknown): unknown {
  return al_bool((!(al_equal(nth(3n, fv), " rec-lit"))));
}

/** Rebuilds a term from a flattened view. */
export function xaGtrecOfFlat(fv: unknown): unknown {
  return xaGtrecMk(nth(0n, fv), nth(1n, fv), nth(2n, fv), nth(3n, fv));
}

/**
 * Normalizes a resolved record term (every row already substituted) into one flat term, so `xa-gtyp-resolve-eval`
 * never leaves a record nested in another's row slot; any other term is returned unchanged.
 */
export function xaGtrecResolvedFix(t0: unknown): unknown {
  if ((al_truthy(xaGtrecTermP(t0)) && al_truthy(xaGtrecTermP(nth(2n, xaGtrecView(t0)))))) {
    return xaGtrecOfFlat(xaGtrecFlat(t0, null));
  } else {
    return t0;
  }
}

/** Field of key `k` in sorted fields, or nil. */
export function xaGtrecField(fields: unknown, k: unknown): unknown {
  if ((fields === null)) {
    return null;
  } else if (al_equal(head(head(fields)), k)) {
    return head(fields);
  } else {
    return xaGtrecField(tail(fields), k);
  }
}

/** Fields with the entry of key `k` replaced (or inserted) by `(k req tp)`. */
export function xaGtrecFieldPut(fields: unknown, k: unknown, req: unknown, tp: unknown, pre: unknown): unknown {
  if ((fields === null)) {
    return xaRevPrepend(pre, [[k, req, tp]]);
  } else if (al_equal(head(head(fields)), k)) {
    return xaRevPrepend(pre, cons([k, req, tp], tail(fields)));
  } else if (al_truthy(xaRecStrLt(k, head(head(fields))))) {
    return xaRevPrepend(pre, cons([k, req, tp], fields));
  } else {
    return xaGtrecFieldPut(tail(fields), k, req, tp, cons(head(fields), pre));
  }
}

/** Fields without key `k`. */
export function xaGtrecFieldDel(fields: unknown, k: unknown, acc: unknown): unknown {
  if ((fields === null)) {
    return reverse(acc);
  } else if (al_equal(head(head(fields)), k)) {
    return xaRevPrepend(acc, tail(fields));
  } else {
    return xaGtrecFieldDel(tail(fields), k, cons(head(fields), acc));
  }
}

/**
 * Row term of a raw row variable name: its binding in `tmap` (an instantiated variable at a call site, a skolem in
 * its own body, `xa-gtyp-lr-get`), else a rigid `("tp" r)` when it is a declared type parameter, else nil (anonymous).
 */
export function xaGtrecRawRow(rv: unknown, tmap: unknown, st0: unknown): unknown {
  if ((rv === null)) {
    return null;
  } else {
    const hit = xaGtypLrGet(rv, tmap);
    if ((!(hit === null))) {
      return tail(hit);
    } else if (al_truthy(xaSbHasP(rv, xaSbGetVal(" ?all_tparams", st0)))) {
      return ["tp", rv];
    } else {
      return null;
    }
  }
}

/**
 * Starts evaluating a raw record annotation: parses it, then evaluates each field type through the raw
 * evaluator's frame kind 11 (`xa-gtrec-raw-cont`), building `("g" " rec:<shape>" ...)` in rigid mode.
 */
export function xaGtrecRawStart(rawt: unknown, tmap: unknown, st0: unknown, kstk: unknown): unknown {
  const pr = xaRecParse(rawt);
  const fields = xaRecPFields(pr);
  const row = xaGtrecRawRow(xaRecPRow(pr), tmap, st0);
  const openP = xaRecPOpen(pr);
  if ((fields === null)) {
    return xaGtypRawCont(xaGtrecMk(null, openP, row, xaGtrecRigid()), tmap, st0, kstk);
  } else {
    return xaGtypRawEval(
      nth(2n, head(fields)),
      tmap,
      st0,
      cons([11n, fields, null, tail(fields), openP, row], kstk)
    );
  }
}

/**
 * Frame kind 11 of `xa-gtyp-raw-cont`: records the evaluated type of the current field and either evaluates the
 * next field type or assembles the record term.
 */
export function xaGtrecRawCont(val: unknown, tmap: unknown, st0: unknown, fr: unknown, rem: unknown): unknown {
  const done = cons(val, nth(2n, fr));
  const todo = nth(3n, fr);
  if ((todo === null)) {
    return xaGtypRawCont(
      xaGtrecMk(xaGtrecZipTypes(nth(1n, fr), reverse(done), null), nth(4n, fr), nth(5n, fr), xaGtrecRigid()),
      tmap,
      st0,
      rem
    );
  } else {
    return xaGtypRawEval(
      nth(2n, head(todo)),
      tmap,
      st0,
      cons([11n, nth(1n, fr), done, tail(todo), nth(4n, fr), nth(5n, fr)], rem)
    );
  }
}

/** Pairs parsed raw fields `(key req rawT)` with their evaluated types. */
export function xaGtrecZipTypes(fields: unknown, ts: unknown, acc: unknown): unknown {
  if ((fields === null)) {
    return reverse(acc);
  } else {
    return xaGtrecZipTypes(tail(fields), tail(ts), cons([head(head(fields)), nth(1n, head(fields)), head(ts)], acc));
  }
}

/** Generic term of a record mono code (`"rec:<canon>"`), for signatures the checker reads from the mono table. */
export function xaGtrecFromCode(c: unknown): unknown {
  return xaGtypRawEval(xaRecCodeTree(c), null, null, null);
}

/**
 * Walks two sorted field lists (actual `as`, expected `es`) into `(ok pairs extra-actual missing-expected)`;
 * `ok` turns nil when an expected required key is only optional in the actual.
 */
export function xaGtrecCmp(as: unknown, es: unknown, ok: unknown, pairs: unknown, extra: unknown, missing: unknown): unknown {
  if (((as === null) && (es === null))) {
    return [ok, pairs, reverse(extra), reverse(missing)];
  } else if (((es === null) || ((!(as === null)) && al_truthy(xaRecStrLt(head(head(as)), head(head(es))))))) {
    return xaGtrecCmp(tail(as), es, ok, pairs, cons(head(as), extra), missing);
  } else if (((as === null) || al_truthy(xaRecStrLt(head(head(es)), head(head(as)))))) {
    return xaGtrecCmp(as, tail(es), ok, pairs, extra, cons(head(es), missing));
  } else {
    const a = head(as);
    const e = head(es);
    return xaGtrecCmp(tail(as), tail(es), (al_truthy(ok) ? ((nth(1n, e) === null) ? true : nth(1n, a)) : null), cons(cons(nth(2n, a), nth(2n, e)), pairs), extra, missing);
  }
}

/** True when every field of `fs` is optional. */
export function xaGtrecAllOptP(fs: unknown): unknown {
  if ((fs === null)) {
    return true;
  } else if (al_truthy(nth(1n, head(fs)))) {
    return null;
  } else {
    return xaGtrecAllOptP(tail(fs));
  }
}

/** Pushes every `(actual . expected)` pair onto the unifier worklist. */
export function xaGtrecPushPairs(ps: unknown, rem: unknown): unknown {
  if ((ps === null)) {
    return rem;
  } else {
    return xaGtrecPushPairs(tail(ps), cons(head(ps), rem));
  }
}

/** True when unbound row variable `rv` occurs in the actual's field types or row. */
export function xaGtrecRowOccursP(rv: unknown, fa: unknown, subst: unknown): unknown {
  return (
    pairp(rv)
      ? (
        al_equal(head(rv), "uv")
          ? xaGtypOccursP(
            nth(1n, rv),
            cons(
              ((xaGtrecFRow(fa) === null) ? " rec-nil" : xaGtrecFRow(fa)),
              xaGtrecFieldTypes(xaGtrecFFields(fa), null)
            ),
            subst
          )
          : null
      )
      : null
  );
}

/**
 * Record-against-record subtyping (Section 4.3): width rules for closed / open / row-polymorphic expected
 * records, optional-key rules, row binding (a rigid row absorbs no label), then covariant field pairs. An extra
 * actual field owing a negative effect claim is never forgotten: neither an anonymous `&open` tail nor a row
 * variable (whose generic body may widen it to a map) may absorb it, so the tail of every open record owes none.
 */
export function xaGtrecUnifyRr(fa: unknown, fe: unknown, rem: unknown, subst: unknown, n: unknown): unknown {
  const c = xaGtrecCmp(xaGtrecFFields(fa), xaGtrecFFields(fe), true, null, null, null);
  const extra = nth(2n, c);
  const missing = nth(3n, c);
  const aOpen = xaGtrecFOpen(fa);
  const erow = xaGtrecFRow(fe);
  const arow = xaGtrecFRow(fa);
  if ((nth(0n, c) === null)) {
    return cons(null, subst);
  } else if ((xaGtrecAllOptP(missing) === null)) {
    return cons(null, subst);
  } else if (((!(missing === null)) && al_truthy(aOpen))) {
    return cons(null, subst);
  } else if (((xaGtrecFOpen(fe) === null) && (al_truthy(aOpen) || (!(extra === null))))) {
    return cons(null, subst);
  } else if (al_truthy(xaGtrecNegClaimP(extra, subst))) {
    return cons(null, subst);
  } else if ((erow === null)) {
    return xaGtypUnifyLoopN(xaGtrecPushPairs(nth(1n, c), rem), subst, n);
  } else if (al_equal(head(erow), "uv")) {
    if (al_truthy(xaGtrecRowOccursP(erow, fa, subst))) {
      return cons(null, subst);
    } else {
      return xaGtypUnifyLoopN(
        xaGtrecPushPairs(nth(1n, c), rem),
        xaAvlPut(xaGtypUvKey(nth(1n, erow)), xaGtrecMk(extra, nth(1n, fa), arow, nth(3n, fa)), subst),
        n
      );
    }
  } else if (((extra === null) && (!(arow === null)) && al_equal(xaGtypDeref(arow, subst), erow))) {
    return xaGtypUnifyLoopN(xaGtrecPushPairs(nth(1n, c), rem), subst, n);
  } else {
    return cons(null, subst);
  }
}

/** True when some field type of a record makes a NEGATIVE effect claim, which widening to a map would erase. */
export function xaGtrecNegClaimP(fields: unknown, subst: unknown): unknown {
  if ((fields === null)) {
    return null;
  } else if (al_truthy(xaGtypEffClaimNegP(nth(2n, head(fields)), subst))) {
    return true;
  } else {
    return xaGtrecNegClaimP(tail(fields), subst);
  }
}

/**
 * Common type of all field types when they are equal, else nil (gradual `any`); the value type a closed record
 * binds an open `(map K V)` value variable to.
 */
export function xaGtrecCommonType(fields: unknown, subst: unknown, acc: unknown): unknown {
  if ((fields === null)) {
    return acc;
  } else if (al_eq(acc, sym("none"))) {
    return xaGtrecCommonType(tail(fields), subst, xaGtypResolveEval(nth(2n, head(fields)), subst, null));
  } else if (al_equal(xaGtypResolveEval(nth(2n, head(fields)), subst, null), acc)) {
    return xaGtrecCommonType(tail(fields), subst, acc);
  } else {
    return null;
  }
}

/** Pushes `(field-type . v)` for every field. */
export function xaGtrecPushToOne(fields: unknown, v: unknown, rem: unknown): unknown {
  if ((fields === null)) {
    return rem;
  } else {
    return xaGtrecPushToOne(tail(fields), v, cons(cons(nth(2n, head(fields)), v), rem));
  }
}

/** True when a type is unknown or an unbound unification variable. */
export function xaGtrecOpenOrAnyP(d: unknown): unknown {
  return (al_bool((d === null)) || (pairp(d) && al_equal(head(d), "uv")));
}

/**
 * Record actual against a non-record expected type: widening to bare `map` (and `any`), to `(map K V)` for closed
 * records (`sym <: K`, fields `<: V`), to `(map any any)` only for open ones, never when a field makes a negative
 * effect claim.
 */
export function xaGtrecUnifyRm(t1: unknown, t2: unknown, rem: unknown, subst: unknown, n: unknown): unknown {
  const fa = xaGtrecFlat(t1, subst);
  const fs = xaGtrecFFields(fa);
  if (al_truthy(xaGtrecNegClaimP(fs, subst))) {
    return cons(null, subst);
  } else if (al_equal(t2, "map")) {
    return xaGtypUnifyLoopN(rem, subst, n);
  } else if ((pairp(t2) &&
    (al_equal(head(t2), "g") || al_equal(head(t2), "m")) &&
    al_equal(nth(1n, t2), "map") &&
    al_equal(xaListLen(nth(2n, t2)), 2n))) {
    const dk = xaGtypDeref(nth(0n, nth(2n, t2)), subst);
    const dv = xaGtypDeref(nth(1n, nth(2n, t2)), subst);
    if (al_truthy(xaGtrecFOpen(fa))) {
      if ((al_truthy(xaGtrecOpenOrAnyP(dk)) && al_truthy(xaGtrecOpenOrAnyP(dv)))) {
        return xaGtypUnifyLoopN(cons(cons(null, dk), cons(cons(null, dv), rem)), subst, n);
      } else {
        return cons(null, subst);
      }
    } else if ((pairp(dv) && al_equal(head(dv), "uv"))) {
      const ct = xaGtrecCommonType(fs, subst, sym("none"));
      return xaGtypUnifyLoopN(
        cons(cons("sym", dk), rem),
        xaAvlPut(xaGtypUvKey(nth(1n, dv)), (al_eq(ct, sym("none")) ? null : ct), subst),
        n
      );
    } else {
      return xaGtypUnifyLoopN(cons(cons("sym", dk), xaGtrecPushToOne(fs, dv, rem)), subst, n);
    }
  } else {
    return cons(null, subst);
  }
}

/**
 * True for an empty inferred map builder `("m" "map" (uv uv))` (a fresh `(make-map)`), which is exactly the
 * closed empty record.
 */
export function xaGtrecEmptyBuilderP(t1: unknown, subst: unknown): unknown {
  return (
    pairp(t1)
      ? (
        al_equal(head(t1), "m")
          ? (
            al_equal(nth(1n, t1), "map")
              ? (
                al_equal(xaListLen(nth(2n, t1)), 2n)
                  ? (
                    al_truthy(xaGtrecOpenOrAnyP(xaGtypDeref(nth(0n, nth(2n, t1)), subst)))
                      ? xaGtrecOpenOrAnyP(xaGtypDeref(nth(1n, nth(2n, t1)), subst))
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

/**
 * Non-record actual against an expected record nested inside a type: an empty builder is the closed empty record;
 * anything else (a bare or typed map) proves no key and is rejected. A bare `map` is accepted only at a top-level
 * guarded boundary (`xa-gtrec-map-boundary-p`, from `xa-gtyp-unify-one`).
 */
export function xaGtrecUnifyMr(t1: unknown, t2: unknown, rem: unknown, subst: unknown, n: unknown): unknown {
  if (al_truthy(xaGtrecEmptyBuilderP(t1, subst))) {
    return xaGtrecUnifyRr([null, null, null, " rec-lit"], xaGtrecFlat(t2, subst), rem, subst, n);
  } else {
    return cons(null, subst);
  }
}

/** Entry of `xa-gtyp-unify-loop-n` when either side is a record (`t1` actual, `t2` expected, both dereferenced). */
export function xaGtrecUnify(t1: unknown, t2: unknown, rem: unknown, subst: unknown, n: unknown): unknown {
  if ((al_truthy(xaGtrecTermP(t1)) && al_truthy(xaGtrecTermP(t2)))) {
    return xaGtrecUnifyRr(xaGtrecFlat(t1, subst), xaGtrecFlat(t2, subst), rem, subst, n);
  } else if (al_truthy(xaGtrecTermP(t1))) {
    return xaGtrecUnifyRm(t1, t2, rem, subst, n);
  } else {
    return xaGtrecUnifyMr(t1, t2, rem, subst, n);
  }
}

/**
 * Key-paired children of two record terms for the any-against-claim walk (`xa-gtyp-any-claim-push`): records of
 * different shapes pair field types by key, never by position, and share their row slots.
 */
export function xaGtrecClaimPairs(a: unknown, b: unknown, rem: unknown): unknown {
  const va = xaGtrecView(a);
  const vb = xaGtrecView(b);
  const c = xaGtrecCmp(nth(0n, va), nth(0n, vb), true, null, null, null);
  const rows = (
    ((!(nth(2n, va) === null)) && (!(nth(2n, vb) === null)))
      ? cons(cons(nth(2n, va), nth(2n, vb)), rem)
      : rem
  );
  return xaGtrecPushPairs(nth(1n, c), rows);
}

/**
 * Invariant (`(pid ...)`) equality of two records: same keys, requiredness and openness, identical row, field
 * types compared pairwise; returns the extended worklist or `'fail`. The mode leaf is ignored, so a literal record
 * meets the same declared record.
 */
export function xaGtrecInvEqPush(a: unknown, b: unknown, subst: unknown, rem: unknown): unknown {
  const fa = xaGtrecFlat(a, subst);
  const fb = xaGtrecFlat(b, subst);
  const c = xaGtrecCmp(xaGtrecFFields(fa), xaGtrecFFields(fb), true, null, null, null);
  const ra = xaGtrecFRow(fa);
  const rb = xaGtrecFRow(fb);
  if ((al_truthy(nth(0n, c)) &&
    (nth(2n, c) === null) &&
    (nth(3n, c) === null) &&
    al_equal(xaGtrecFOpen(fa), xaGtrecFOpen(fb)) &&
    al_truthy(xaGtrecReqEqP(xaGtrecFFields(fa), xaGtrecFFields(fb))) &&
    (al_equal(ra, rb) ||
      (pairp(ra) && al_equal(head(ra), "uv")) ||
      (pairp(rb) && al_equal(head(rb), "uv"))))) {
    return xaGtrecPushPairs(nth(1n, c), rem);
  } else {
    return sym("fail");
  }
}

/** True when two key-equal sorted field lists agree on requiredness. */
export function xaGtrecReqEqP(as: unknown, bs: unknown): unknown {
  if (((as === null) || (bs === null))) {
    return true;
  } else if ((!(al_equal(al_bool((nth(1n, head(as)) === null)), al_bool((nth(1n, head(bs)) === null)))))) {
    return null;
  } else {
    return xaGtrecReqEqP(tail(as), tail(bs));
  }
}

/**
 * Explicit-stack test that a type holds a record somewhere an unchecked value would forge it: a record with a
 * named row (at any depth, even directly at a guarded boundary), or any record nested inside a container (whose
 * shallow guard never checks elements, length-indexed vectors included) or returned by a function type (a `functionp`
 * guard never checks results). `(? record)` at the top keeps the boundary guard and is allowed, and a `(pid M)` holds
 * no message value (its senders are checked), so it is not a container here.
 */
export function xaGtrecCastBadLoop(stk: unknown, subst: unknown, n: unknown): unknown {
  if (((stk === null) || (n > 4096n))) {
    return null;
  } else {
    const t0 = xaGtypDeref(head(head(stk)), subst);
    const inside = tail(head(stk));
    const rem = tail(stk);
    if (al_truthy(xaGtrecTermP(t0))) {
      const fv = xaGtrecFlat(t0, subst);
      if ((al_truthy(inside) ||
        al_truthy(xaGtrecRowVarP(nth(2n, xaGtrecView(t0)))) ||
        (!(xaGtrecFRow(fv) === null)))) {
        return true;
      } else {
        return xaGtrecCastBadLoop(xaGtrecPushInside(xaGtrecFieldTypes(xaGtrecFFields(fv), null), null, rem), subst, (n + 1n));
      }
    } else if ((pairp(t0) && al_equal(head(t0), "?"))) {
      return xaGtrecCastBadLoop(cons(cons(nth(1n, t0), inside), rem), subst, (n + 1n));
    } else if ((pairp(t0) && al_equal(head(t0), "g") && al_equal(nth(1n, t0), "pid"))) {
      return xaGtrecCastBadLoop(rem, subst, (n + 1n));
    } else if ((pairp(t0) && al_equal(head(t0), "vn"))) {
      return xaGtrecCastBadLoop(cons(cons(nth(2n, t0), true), rem), subst, (n + 1n));
    } else if ((pairp(t0) && al_equal(head(t0), "fn"))) {
      return xaGtrecCastBadLoop(cons(cons(nth(2n, t0), true), rem), subst, (n + 1n));
    } else if ((pairp(t0) && (al_equal(head(t0), "g") || al_equal(head(t0), "m") || al_equal(head(t0), "h")))) {
      return xaGtrecCastBadLoop(xaGtrecPushInside((al_equal(head(t0), "h") ? xaGtypHetElems(t0) : nth(2n, t0)), true, rem), subst, (n + 1n));
    } else if ((pairp(t0) && (al_equal(head(t0), "or") || al_equal(head(t0), "values")))) {
      return xaGtrecCastBadLoop(xaGtrecPushInside(nth(1n, t0), inside, rem), subst, (n + 1n));
    } else {
      return xaGtrecCastBadLoop(rem, subst, (n + 1n));
    }
  }
}

/**
 * True when a record's row slot holds a row variable term (instantiated or rigid), whatever it is bound to: the
 * cast checks run after an unknown actual already bound open variables to `any`.
 */
export function xaGtrecRowVarP(row: unknown): unknown {
  return (pairp(row) && (al_equal(head(row), "uv") || al_equal(head(row), "tp")));
}

/** Pushes each type of `xs` with the inside-container flag. */
export function xaGtrecPushInside(xs: unknown, inside: unknown, rem: unknown): unknown {
  if ((pairp(xs) === null)) {
    return rem;
  } else {
    return xaGtrecPushInside(tail(xs), inside, cons(cons(head(xs), inside), rem));
  }
}

/**
 * True when no unknown value may be cast to `t2` even at a guarded boundary (a named row, or a record nested in
 * a container); joined into `xa-gtyp-eff-cast-bad-p`.
 */
export function xaGtrecCastBadP(t2: unknown, subst: unknown): unknown {
  return xaGtrecCastBadLoop([cons(t2, null)], subst, 0n);
}

/**
 * True when a declared type holds a record at the top (directly, nullable, or as a union member), the binder
 * positions that reject an implicit cast.
 */
export function xaGtrecTopRecP(declt: unknown, subst: unknown): unknown {
  return xaGtrecTopAnyP([declt], subst, sym("rec"), 0n);
}

/**
 * Explicit-stack test that some member of the types in `stk`, looking through `?` and `or`, is a record (`what`
 * `'rec`) or an unchecked map-like actual (`'unchecked`: unknown, bare `map`, or a typed/inferred map).
 */
export function xaGtrecTopAnyP(stk: unknown, subst: unknown, what: unknown, n: unknown): unknown {
  if (((stk === null) || (n > 256n))) {
    return null;
  } else {
    const d = xaGtypDeref(head(stk), subst);
    if ((al_eq(what, sym("rec")) && al_truthy(xaGtrecTermP(d)))) {
      return true;
    } else if ((al_eq(what, sym("unchecked")) &&
      ((d === null) ||
        al_equal(d, "map") ||
        (pairp(d) && (al_equal(head(d), "g") || al_equal(head(d), "m")) && al_equal(nth(1n, d), "map"))))) {
      return true;
    } else if ((pairp(d) && al_equal(head(d), "?"))) {
      return xaGtrecTopAnyP(cons(nth(1n, d), tail(stk)), subst, what, (n + 1n));
    } else if (al_truthy(xaGtypOrP(d))) {
      return xaGtrecTopAnyP(xaAppendFast(nth(1n, d), tail(stk)), subst, what, (n + 1n));
    } else {
      return xaGtrecTopAnyP(tail(stk), subst, what, (n + 1n));
    }
  }
}

/**
 * True when a bare `map` (or `(? map)`) actual meets a record (or `(? record)`) at a top-level guarded boundary
 * (parameter, return or struct field): the runtime predicate checks it, so the gradual cast is allowed there.
 */
export function xaGtrecMapBoundaryP(t1: unknown, t2: unknown, subst: unknown): unknown {
  const d1 = xaGtypDeref(t1, subst);
  const d2 = xaGtypDeref(t2, subst);
  return (
    (al_equal(d1, "map") ||
      (pairp(d1) && al_equal(head(d1), "?") && al_equal(xaGtypDeref(nth(1n, d1), subst), "map")))
      ? (
        al_truthy(al_or(
          xaGtrecTermP(d2),
          () => (
            pairp(d2)
              ? (al_equal(head(d2), "?") ? xaGtrecTermP(xaGtypDeref(nth(1n, d2), subst)) : null)
              : null
          )
        ))
          ? al_bool((xaGtypEffCastBadP(d2, subst) === null))
          : null
      )
      : null
  );
}

/**
 * True for an actual a record binder cannot accept without a runtime guard: unknown, a bare `map`, or a typed or
 * inferred non-record map, also as a nullable or union member.
 */
export function xaGtrecUncheckActualP(cval: unknown, subst: unknown): unknown {
  return (
    (xaGtypDeref(cval, subst) === null)
      ? true
      : xaGtrecTopAnyP([cval], subst, sym("unchecked"), 0n)
  );
}

/**
 * Rejects an implicit cast of an unchecked value into a record at an unguarded binder (`let`, `bind`, `setq`):
 * only parameters, returns and struct fields carry the runtime guard a cast needs.
 */
export function xaGtrecChkBinderCast(cval: unknown, declt: unknown, subst: unknown, what: unknown): unknown {
  if ((al_truthy(xaGtrecTopRecP(declt, subst)) && al_truthy(xaGtrecUncheckActualP(cval, subst)))) {
    throw new Error(("Type error: cannot cast an untyped value into (record ...) at a " + (what + "; pass it through a typed function parameter")));
  } else {
    return true;
  }
}

/**
 * Joins the fields of two closed records: union of keys, a key on one side only (or optional on either) optional,
 * field types joined. Returns `(fields . dyn)`.
 */
export function xaGtrecJoinClosed(as: unknown, bs: unknown, dyn: unknown, strictP: unknown, acc: unknown): unknown {
  if (((as === null) && (bs === null))) {
    return cons(reverse(acc), dyn);
  } else if (((bs === null) || ((!(as === null)) && al_truthy(xaRecStrLt(head(head(as)), head(head(bs))))))) {
    return xaGtrecJoinClosed(tail(as), bs, dyn, strictP, cons([head(head(as)), null, nth(2n, head(as))], acc));
  } else if (((as === null) || al_truthy(xaRecStrLt(head(head(bs)), head(head(as)))))) {
    return xaGtrecJoinClosed(as, tail(bs), dyn, strictP, cons([head(head(bs)), null, nth(2n, head(bs))], acc));
  } else {
    const jr = xaGtypJoin2Strict(nth(2n, head(as)), nth(2n, head(bs)), dyn, strictP);
    return xaGtrecJoinClosed(tail(as), tail(bs), tail(jr), strictP, cons(
      [
        head(head(as)),
        ((al_truthy(nth(1n, head(as))) && al_truthy(nth(1n, head(bs)))) ? true : null),
        head(jr)
      ],
      acc
    ));
  }
}

/** Joins the common explicit keys of two records with an open side (keys on one side only drop into the open tail). */
export function xaGtrecJoinCommon(as: unknown, bs: unknown, dyn: unknown, strictP: unknown, acc: unknown): unknown {
  if (((as === null) || (bs === null))) {
    return cons(reverse(acc), dyn);
  } else if (al_truthy(xaRecStrLt(head(head(as)), head(head(bs))))) {
    return xaGtrecJoinCommon(tail(as), bs, dyn, strictP, acc);
  } else if (al_truthy(xaRecStrLt(head(head(bs)), head(head(as))))) {
    return xaGtrecJoinCommon(as, tail(bs), dyn, strictP, acc);
  } else {
    const jr = xaGtypJoin2Strict(nth(2n, head(as)), nth(2n, head(bs)), dyn, strictP);
    return xaGtrecJoinCommon(tail(as), tail(bs), tail(jr), strictP, cons(
      [
        head(head(as)),
        ((al_truthy(nth(1n, head(as))) && al_truthy(nth(1n, head(bs)))) ? true : null),
        head(jr)
      ],
      acc
    ));
  }
}

/**
 * Join of two records (Section 4.3): closed with closed over the union of keys; with an open side over the common
 * keys, keeping a row only when both rows are the same variable and no key was dropped (a dropped key would let the
 * shared row later claim it at another type). Mode is rigid iff both are rigid. Never fails.
 */
export function xaGtrecJoinRr(d1: unknown, d2: unknown, dyn: unknown, strictP: unknown): unknown {
  const f1 = xaGtrecFlat(d1, head(dyn));
  const f2 = xaGtrecFlat(d2, head(dyn));
  const mode = (
    (al_truthy(xaGtrecFRigidP(f1)) && al_truthy(xaGtrecFRigidP(f2)))
      ? xaGtrecRigid()
      : xaGtrecLit()
  );
  if (((xaGtrecFOpen(f1) === null) && (xaGtrecFOpen(f2) === null))) {
    const jr = xaGtrecJoinClosed(xaGtrecFFields(f1), xaGtrecFFields(f2), dyn, strictP, null);
    return cons(xaGtrecMk(head(jr), null, null, mode), tail(jr));
  } else {
    const jr = xaGtrecJoinCommon(xaGtrecFFields(f1), xaGtrecFFields(f2), dyn, strictP, null);
    const r1 = xaGtrecFRow(f1);
    const nj = xaListLen(head(jr));
    const row = (
      ((!(r1 === null)) &&
        al_equal(r1, xaGtrecFRow(f2)) &&
        al_equal(nj, xaListLen(xaGtrecFFields(f1))) &&
        al_equal(nj, xaListLen(xaGtrecFFields(f2))))
        ? r1
        : null
    );
    return cons(xaGtrecMk(head(jr), true, row, mode), tail(jr));
  }
}

/**
 * Join of a record with any other type: two records join structurally; a record with a map widens to bare `map`;
 * with a closed union it joins into the union (as does a record whose fields make a negative effect claim, which
 * widening would erase); anything else is gradual `any`, exactly as the map literal a record
 * literal replaces joined before Wave-T15 (so `(if c 'streamed (map ':streamed t))` keeps compiling).
 */
export function xaGtrecJoin(d1: unknown, d2: unknown, dyn: unknown, strictP: unknown): unknown {
  if ((al_truthy(xaGtrecTermP(d1)) && al_truthy(xaGtrecTermP(d2)))) {
    return xaGtrecJoinRr(d1, d2, dyn, strictP);
  } else if (al_truthy(xaGtrecNegClaimP(xaGtrecFFields(xaGtrecFlat((al_truthy(xaGtrecTermP(d1)) ? d1 : d2), head(dyn))), head(dyn)))) {
    return cons(xaGtypMkOrIn([d1, d2], head(dyn)), dyn);
  } else if ((al_equal(d1, "map") || al_equal(d2, "map"))) {
    return cons("map", dyn);
  } else if (((pairp(d1) &&
      (al_equal(head(d1), "g") || al_equal(head(d1), "m")) &&
      al_equal(nth(1n, d1), "map")) ||
    (pairp(d2) &&
      (al_equal(head(d2), "g") || al_equal(head(d2), "m")) &&
      al_equal(nth(1n, d2), "map")))) {
    return cons("map", dyn);
  } else if ((al_truthy(xaGtypOrP(d1)) || al_truthy(xaGtypOrP(d2)))) {
    return cons(xaGtypMkOrIn([d1, d2], head(dyn)), dyn);
  } else {
    return cons(null, dyn);
  }
}

/** Record operation a (builtin-resolved) call name denotes, or nil. */
export function xaGtrecOpName(hn: unknown): unknown {
  if (al_truthy(xaStrIn(hn, "get", "map-get"))) {
    return "get";
  } else if (al_truthy(xaStrIn(hn, "get-or", "map-get-or"))) {
    return "get-or";
  } else if (al_truthy(xaStrIn(hn, "has", "map-has"))) {
    return "has";
  } else if (al_truthy(xaStrIn(hn, "put", "map-put"))) {
    return "put";
  } else if (al_truthy(xaStrIn(hn, "del", "map-del"))) {
    return "del";
  } else if (al_truthy(xaStrIn(hn, "len", "map-len"))) {
    return "len";
  } else if (al_equal(hn, "map-keys")) {
    return "keys";
  } else if (al_equal(hn, "map-merge")) {
    return "merge";
  } else {
    return null;
  }
}

/** Arity each record operation takes. */
export function xaGtrecOpArity(op: unknown): unknown {
  if (al_truthy(xaStrIn(op, "get", "has", "del", "merge"))) {
    return 2n;
  } else if (al_truthy(xaStrIn(op, "get-or", "put"))) {
    return 3n;
  } else {
    return 1n;
  }
}

/** Keyword name a key's type pins (`"sym::host"` -> `":host"`), else nil. */
export function xaGtrecKeyLit(kt: unknown, subst: unknown): unknown {
  const d = xaGtypDeref(kt, subst);
  if ((al_truthy(xaSymLitP(d)) &&
    (al_len(xaSymLitName(d)) > 1n) &&
    al_equal(al_at(xaSymLitName(d), 0n), 58n))) {
    return xaSymLitName(d);
  } else {
    return null;
  }
}

/** True for an empty map literal `(make-map)` / `(map)` (unshadowed spelling), the start of a literal chain. */
export function xaGtrecEmptyMapExprP(e: unknown): unknown {
  return (
    pairp(e)
      ? (
        (tail(e) === null)
          ? (symbolp(head(e)) ? xaStrIn(xaBiName(al_str(head(e))), "make-map", "map") : null)
          : null
      )
      : null
  );
}

/**
 * True when a call is a record operation site: a record operation of the right arity whose map argument is a
 * record, or the first `put` of a keyword-key literal chain. `user-p` marks a user definition of the name.
 */
export function xaGtrecOpSiteP(hn: unknown, argc: unknown, args_orig: unknown, arg_vals: unknown, userP: unknown, subst: unknown): unknown {
  const op = xaGtrecOpName(xaBiName(hn));
  return (
    (!(op === null))
      ? (
        (userP === null)
          ? (
            al_equal(argc, xaGtrecOpArity(op))
              ? al_or(
                xaGtrecTermP(xaGtypDeref(head(arg_vals), subst)),
                () => al_or(
                  (al_equal(op, "merge") ? xaGtrecTermP(xaGtypDeref(nth(1n, arg_vals), subst)) : null),
                  () => (
                    al_equal(op, "put")
                      ? (
                        pairp(args_orig)
                          ? (
                            al_truthy(xaGtrecEmptyMapExprP(head(args_orig)))
                              ? al_bool((!(xaGtrecKeyLit(nth(1n, arg_vals), subst) === null)))
                              : null
                          )
                          : null
                      )
                      : null
                  )
                )
              )
              : null
          )
          : null
      )
      : null
  );
}

/** Raises a record diagnostic inside function `fn`. */
export function xaGtrecErr(state: unknown, msg: unknown): unknown {
  throw new Error(("Type error in " + (al_vec_ref(state, 0n) + (": " + msg))));
}

/** `record has no key :k (declared keys: ...)`. */
export function xaGtrecNoKey(state: unknown, k: unknown, fields: unknown): unknown {
  return xaGtrecErr(state, ("record has no key " + (k + (" (declared keys: " + (xaRecJoinKeys(xaRecFieldKeys(fields, null), "") + ")")))));
}

/** Value type of a field read: the field type, nullable when the key is optional. */
export function xaGtrecReadType(f: unknown): unknown {
  if (al_truthy(nth(1n, f))) {
    return nth(2n, f);
  } else {
    return xaGtypMkOpt(nth(2n, f));
  }
}

/** Join of every field's read type plus `acc` (`'none` when nothing joined yet); returns `(type . dyn)`. */
export function xaGtrecJoinAll(fields: unknown, acc: unknown, dyn: unknown, strictP: unknown): unknown {
  if ((fields === null)) {
    return cons((al_eq(acc, sym("none")) ? "nil" : acc), dyn);
  } else if (al_eq(acc, sym("none"))) {
    return xaGtrecJoinAll(tail(fields), nth(2n, head(fields)), dyn, strictP);
  } else {
    const jr = xaGtypJoin2Strict(acc, nth(2n, head(fields)), dyn, strictP);
    return xaGtrecJoinAll(tail(fields), head(jr), tail(jr), strictP);
  }
}

/** Keyword names of a closed union of keyword singletons (`(or ':a ':b)`), else nil. */
export function xaGtrecKeyUnion(kt: unknown, subst: unknown): unknown {
  const d = xaGtypDeref(kt, subst);
  const ms = xaSymMembersGen(d);
  if ((al_truthy(xaGtypOrP(d)) && pairp(ms))) {
    return xaGtrecLitNames(ms, null);
  } else {
    return null;
  }
}

/** Names of singleton members. */
export function xaGtrecLitNames(ms: unknown, acc: unknown): unknown {
  if ((ms === null)) {
    return reverse(acc);
  } else {
    return xaGtrecLitNames(tail(ms), cons(xaSymLitName(head(ms)), acc));
  }
}

/**
 * `get` over a union of keys: the join of the named fields' read types; an undeclared member is an error on a
 * rigid record and contributes `nil` on a literal one.
 */
export function xaGtrecGetUnion(ks: unknown, fv: unknown, acc: unknown, state: unknown, dyn: unknown): unknown {
  if ((ks === null)) {
    return cons((al_eq(acc, sym("none")) ? "nil" : acc), dyn);
  } else {
    const f = xaGtrecField(xaGtrecFFields(fv), head(ks));
    const tp = ((!(f === null)) ? xaGtrecReadType(f) : (al_truthy(xaGtrecFRigidP(fv)) ? xaGtrecNoKey(state, head(ks), xaGtrecFFields(fv)) : "nil"));
    const jr = (al_eq(acc, sym("none")) ? cons(tp, dyn) : xaGtypJoin2Strict(acc, tp, dyn, true));
    return xaGtrecGetUnion(tail(ks), fv, head(jr), state, tail(jr));
  }
}

/** Types `(get r k)` (Section 4.4). */
export function xaGtrecOpGet(fv: unknown, kt: unknown, state: unknown, dyn: unknown): unknown {
  const k = xaGtrecKeyLit(kt, head(dyn));
  const ks = ((k === null) ? xaGtrecKeyUnion(kt, head(dyn)) : null);
  const fs = xaGtrecFFields(fv);
  if ((!(k === null))) {
    const f = xaGtrecField(fs, k);
    if ((!(f === null))) {
      return cons(xaGtrecReadType(f), dyn);
    } else if (al_truthy(xaGtrecFRigidP(fv))) {
      return xaGtrecNoKey(state, k, fs);
    } else {
      return cons("nil", dyn);
    }
  } else if ((!(ks === null))) {
    return xaGtrecGetUnion(ks, fv, sym("none"), state, dyn);
  } else if ((al_truthy(xaGtrecFOpen(fv)) && al_truthy(al_vec_ref(state, 10n)))) {
    return xaGtrecErr(state, "dynamic-key read of an open record is any, rejected under --strict-types");
  } else if (al_truthy(xaGtrecFOpen(fv))) {
    return cons(null, dyn);
  } else {
    const jr = xaGtrecJoinAll(fs, sym("none"), dyn, al_vec_ref(state, 10n));
    return cons(xaGtypMkOpt(head(jr)), tail(jr));
  }
}

/**
 * Checks that a value of type `vt` fits field type `ft`, returning the updated dyn or nil. `put` and `get-or` carry
 * no runtime guard, so an unchecked value never fits a record-typed field, and an unknown one never fits a type
 * making an effect claim, a named row or a record inside a container (`xa-gtyp-eff-cast-bad-p`).
 */
export function xaGtrecFits(vt: unknown, ft: unknown, dyn: unknown): unknown {
  const d = xaGtypDeref(vt, head(dyn));
  if (al_equal(d, "__err__")) {
    return dyn;
  } else if ((al_truthy(xaGtrecTopRecP(ft, head(dyn))) && al_truthy(xaGtrecUncheckActualP(vt, head(dyn))))) {
    return null;
  } else if ((d === null)) {
    if (al_truthy(xaGtypEffCastBadP(ft, head(dyn)))) {
      return null;
    } else {
      return dyn;
    }
  } else {
    const ur = xaGtypCompatOne(vt, ft, dyn);
    if (al_truthy(head(ur))) {
      return tail(ur);
    } else {
      return null;
    }
  }
}

/**
 * Types `(get-or r k d)` (Section 4.4): presence-based, the default must fit the field's type on a declared record;
 * on an inferred literal record (pre-Wave-T15 map code such as a `'not-found` sentinel) the two types join.
 */
export function xaGtrecOpGetOr(fv: unknown, kt: unknown, dt: unknown, state: unknown, dyn: unknown): unknown {
  const k = xaGtrecKeyLit(kt, head(dyn));
  const fs = xaGtrecFFields(fv);
  const dd = xaGtypDeref(dt, head(dyn));
  const sp = al_vec_ref(state, 10n);
  if (((k === null) && al_truthy(xaGtrecFOpen(fv)) && al_truthy(sp))) {
    return xaGtrecErr(state, "dynamic-key read of an open record is any, rejected under --strict-types");
  } else if ((k === null)) {
    if (al_truthy(xaGtrecFOpen(fv))) {
      return cons(null, dyn);
    } else {
      return xaGtrecJoinAll(fs, dt, dyn, sp);
    }
  } else if ((xaGtrecField(fs, k) === null)) {
    if (al_truthy(xaGtrecFRigidP(fv))) {
      return xaGtrecNoKey(state, k, fs);
    } else {
      return cons(dt, dyn);
    }
  } else {
    const f = xaGtrecField(fs, k);
    const ft = nth(2n, f);
    const fit = (al_equal(dd, "nil") ? dyn : xaGtrecFits(dt, ft, dyn));
    if (((nth(1n, f) === null) && al_truthy(xaGtypJaWashP(dt, ft, head(dyn))))) {
      return xaGtypJoin2Strict(xaGtrecReadType(f), dt, dyn, sp);
    } else if (((fit === null) && (xaGtrecFRigidP(fv) === null) && (xaGtypEffCastBadP(ft, head(dyn)) === null))) {
      return xaGtypJoin2Strict(xaGtrecReadType(f), dt, dyn, sp);
    } else if ((fit === null)) {
      return xaGtrecErr(state, ("default for record key " + (k + (" expects " + (xaGtypFmtEval(ft, head(dyn), null) + (", got " + xaGtypFmtEval(dt, head(dyn), null)))))));
    } else if ((al_equal(dd, "nil") && (nth(1n, f) === null))) {
      return cons(xaGtypMkOpt(ft), fit);
    } else {
      return cons(ft, fit);
    }
  }
}

/** `record key :k expects T, got V`. */
export function xaGtrecBadVal(state: unknown, k: unknown, ft: unknown, vt: unknown, subst: unknown): unknown {
  return xaGtrecErr(state, ("record key " + (k + (" expects " + (xaGtypFmtEval(ft, subst, null) + (", got " + xaGtypFmtEval(vt, subst, null)))))));
}

/** Checks `put` of value type `vt` into every named key of a rigid record (a literal or a union key). */
export function xaGtrecPutRigidKeys(ks: unknown, fv: unknown, vt: unknown, state: unknown, dyn: unknown): unknown {
  if ((ks === null)) {
    return dyn;
  } else {
    const f = xaGtrecField(xaGtrecFFields(fv), head(ks));
    if ((f === null)) {
      return xaGtrecNoKey(state, head(ks), xaGtrecFFields(fv));
    } else {
      const d1 = xaGtrecFits(vt, nth(2n, f), dyn);
      if ((d1 === null)) {
        return xaGtrecBadVal(state, head(ks), nth(2n, f), vt, head(dyn));
      } else {
        return xaGtrecPutRigidKeys(tail(ks), fv, vt, state, d1);
      }
    }
  }
}

/** Map type a literal record widens to once a non-literal key is written: `(map (K join sym) (V join fields))`. */
export function xaGtrecWidenMap(fs: unknown, kt: unknown, vt: unknown, dyn: unknown, strictP: unknown): unknown {
  if (al_truthy(xaGtrecNegClaimP(fs, head(dyn)))) {
    throw new Error("Type error: a record whose fields make a negative effect claim cannot widen to a map");
  } else {
    const jk = xaGtypJoin2Strict(kt, "sym", dyn, strictP);
    const jv = (
      al_eq(vt, sym("none"))
        ? xaGtrecJoinAll(fs, sym("none"), tail(jk), strictP)
        : xaGtrecJoinAll(fs, vt, tail(jk), strictP)
    );
    return cons(["g", "map", [head(jk), head(jv)]], tail(jv));
  }
}

/**
 * Types `(put r k v)` (Section 4.4): rigid records keep their type and check the value; literal records grow or
 * replace the field; a non-literal key widens a literal record to a map.
 */
export function xaGtrecOpPut(t0: unknown, fv: unknown, kt: unknown, vt: unknown, state: unknown, dyn: unknown): unknown {
  const k = xaGtrecKeyLit(kt, head(dyn));
  const ks = ((k === null) ? xaGtrecKeyUnion(kt, head(dyn)) : [k]);
  const pv = xaGtypPrimaryType(vt, head(dyn));
  if (al_truthy(xaGtrecFRigidP(fv))) {
    if ((ks === null)) {
      return xaGtrecErr(state, ("put on a record needs a declared key, got " + xaGtypFmtEval(kt, head(dyn), null)));
    } else {
      return cons(xaGtypResolveEval(t0, head(dyn), null), xaGtrecPutRigidKeys(ks, fv, pv, state, dyn));
    }
  } else if ((!(k === null))) {
    return cons(
      xaGtrecMk(xaGtrecFieldPut(xaGtrecFFields(fv), k, true, pv, null), nth(1n, fv), nth(2n, fv), nth(3n, fv)),
      dyn
    );
  } else {
    return xaGtrecWidenMap(xaGtrecFFields(fv), kt, pv, dyn, al_vec_ref(state, 10n));
  }
}

/**
 * Types `(del r k)` (Section 4.4): a rigid record may drop only an optional declared key; a literal record removes
 * the field functionally.
 */
export function xaGtrecOpDel(t0: unknown, fv: unknown, kt: unknown, state: unknown, dyn: unknown): unknown {
  const k = xaGtrecKeyLit(kt, head(dyn));
  const fs = xaGtrecFFields(fv);
  const f = ((k === null) ? null : xaGtrecField(fs, k));
  if (((k === null) && al_truthy(xaGtrecFRigidP(fv)))) {
    return xaGtrecErr(state, ("del on a record needs a declared key, got " + xaGtypFmtEval(kt, head(dyn), null)));
  } else if ((k === null)) {
    return xaGtrecWidenMap(fs, kt, sym("none"), dyn, al_vec_ref(state, 10n));
  } else if (((f === null) && al_truthy(xaGtrecFRigidP(fv)))) {
    return xaGtrecNoKey(state, k, fs);
  } else if ((f === null)) {
    return cons(t0, dyn);
  } else if ((al_truthy(xaGtrecFRigidP(fv)) && al_eq(nth(1n, f), sym("has")))) {
    return cons(
      xaGtrecMk(xaGtrecFieldPut(fs, k, null, nth(2n, f), null), nth(1n, fv), nth(2n, fv), nth(3n, fv)),
      dyn
    );
  } else if (al_truthy(xaGtrecFRigidP(fv))) {
    if (al_truthy(nth(1n, f))) {
      return xaGtrecErr(state, ("cannot delete required record key " + k));
    } else {
      return cons(xaGtypResolveEval(t0, head(dyn), null), dyn);
    }
  } else {
    return cons(xaGtrecMk(xaGtrecFieldDel(fs, k, null), nth(1n, fv), nth(2n, fv), nth(3n, fv)), dyn);
  }
}

/** Singleton key types of a field list. */
export function xaGtrecKeyTypes(fields: unknown, acc: unknown): unknown {
  if ((fields === null)) {
    return reverse(acc);
  } else {
    return xaGtrecKeyTypes(tail(fields), cons(xaSymMk(head(head(fields))), acc));
  }
}

/**
 * Types `(map-keys r)`: a closed record lists the closed union of its keys (marked inferred for a literal record,
 * so the Wave-T12 open-dispatch rule applies under a catch-all); an open record lists `any`.
 */
export function xaGtrecOpKeys(fv: unknown, dyn: unknown): unknown {
  if (al_truthy(xaGtrecFOpen(fv))) {
    return cons(["g", "list", [null]], dyn);
  } else if ((xaGtrecFFields(fv) === null)) {
    return cons("nil", dyn);
  } else {
    return cons(
      [
        "g",
        "list",
        [
          xaGtypMkOrK(
            xaGtrecKeyTypes(xaGtrecFFields(fv), null),
            (al_truthy(xaGtrecFRigidP(fv)) ? null : sym("inf"))
          )
        ]
      ],
      dyn
    );
  }
}

/**
 * Merges two closed records' fields (Section 4.4): a key in one side keeps that side's field; in both with a
 * required right field takes the right field; with an optional right field joins both value types and is
 * required iff it is required in either input.
 */
export function xaGtrecMergeClosed(as: unknown, bs: unknown, dyn: unknown, acc: unknown): unknown {
  if (((as === null) && (bs === null))) {
    return cons(reverse(acc), dyn);
  } else if (((bs === null) || ((!(as === null)) && al_truthy(xaRecStrLt(head(head(as)), head(head(bs))))))) {
    return xaGtrecMergeClosed(tail(as), bs, dyn, cons(head(as), acc));
  } else if (((as === null) || al_truthy(xaRecStrLt(head(head(bs)), head(head(as)))))) {
    return xaGtrecMergeClosed(as, tail(bs), dyn, cons(head(bs), acc));
  } else if (al_truthy(nth(1n, head(bs)))) {
    return xaGtrecMergeClosed(tail(as), tail(bs), dyn, cons(head(bs), acc));
  } else {
    const jr = xaGtypJoin2Strict(nth(2n, head(as)), nth(2n, head(bs)), dyn, true);
    return xaGtrecMergeClosed(tail(as), tail(bs), tail(jr), cons([head(head(as)), nth(1n, head(as)), head(jr)], acc));
  }
}

/** Types `(map-merge r1 r2)`: two closed records merge per key; anything else widens to `map`. */
export function xaGtrecOpMerge(t1: unknown, t2: unknown, dyn: unknown): unknown {
  const d1 = xaGtypDeref(t1, head(dyn));
  const d2 = xaGtypDeref(t2, head(dyn));
  if ((al_truthy(xaGtrecTermP(d1)) &&
    al_truthy(xaGtrecTermP(d2)) &&
    (xaGtrecFOpen(xaGtrecFlat(d1, head(dyn))) === null) &&
    (xaGtrecFOpen(xaGtrecFlat(d2, head(dyn))) === null))) {
    const f1 = xaGtrecFlat(d1, head(dyn));
    const f2 = xaGtrecFlat(d2, head(dyn));
    const mr = xaGtrecMergeClosed(xaGtrecFFields(f1), xaGtrecFFields(f2), dyn, null);
    return cons(
      xaGtrecMk(head(mr), null, null, (
        (al_truthy(xaGtrecFRigidP(f1)) && al_truthy(xaGtrecFRigidP(f2)))
          ? xaGtrecRigid()
          : xaGtrecLit()
      )),
      tail(mr)
    );
  } else {
    return xaGtrecMergeWiden(d1, d2, dyn);
  }
}

/** `map-merge` result that widens to `map`; a record operand whose fields make a negative effect claim refuses. */
export function xaGtrecMergeWiden(d1: unknown, d2: unknown, dyn: unknown): unknown {
  if (((al_truthy(xaGtrecTermP(d1)) &&
      al_truthy(xaGtrecNegClaimP(xaGtrecFFields(xaGtrecFlat(d1, head(dyn))), head(dyn)))) ||
    (al_truthy(xaGtrecTermP(d2)) &&
      al_truthy(xaGtrecNegClaimP(xaGtrecFFields(xaGtrecFlat(d2, head(dyn))), head(dyn)))))) {
    throw new Error("Type error: a record whose fields make a negative effect claim cannot widen to a map");
  } else {
    return cons("map", dyn);
  }
}

/**
 * Type a unification variable binds to for actual `t1`: a closed literal record (inferred from `(map ':k v ...)`)
 * widens to `(map sym V)` like the map literal it replaces, so generic code over keyword maps (`(pick (map ':a 1)
 * (map ':b 2))`, a fold accumulator) keeps typing as before Wave-T15; declared records and negative claims stay.
 */
export function xaGtrecBindWiden(t1: unknown, subst: unknown): unknown {
  if ((xaGtrecTermP(t1) === null)) {
    return t1;
  } else {
    const fv = xaGtrecFlat(t1, subst);
    if ((al_truthy(xaGtrecFRigidP(fv)) ||
      al_truthy(xaGtrecFOpen(fv)) ||
      al_truthy(xaGtrecNegClaimP(xaGtrecFFields(fv), subst)))) {
      return t1;
    } else {
      const ct = xaGtrecCommonType(xaGtrecFFields(fv), subst, sym("none"));
      return ["g", "map", ["sym", (al_eq(ct, sym("none")) ? null : ct)]];
    }
  }
}

/**
 * Types a record operation site (`xa-gtrec-op-site-p`); returns `(type . dyn)`. The first `put` of a literal
 * chain `(map ':k v ...)` starts a closed literal record.
 */
export function xaGtrecOp(hn: unknown, args_orig: unknown, arg_vals: unknown, state: unknown, dyn: unknown): unknown {
  const op = xaGtrecOpName(xaBiName(hn));
  const t0 = xaGtypDeref(head(arg_vals), head(dyn));
  if (al_equal(op, "merge")) {
    return xaGtrecOpMerge(nth(0n, arg_vals), nth(1n, arg_vals), dyn);
  } else if ((al_equal(op, "put") && (xaGtrecTermP(t0) === null))) {
    return cons(
      xaGtrecMk([[xaGtrecKeyLit(nth(1n, arg_vals), head(dyn)), true, xaGtypPrimaryType(nth(2n, arg_vals), head(dyn))]], null, null, xaGtrecLit()),
      dyn
    );
  } else {
    const fv = xaGtrecFlat(t0, head(dyn));
    if (al_equal(op, "get")) {
      return xaGtrecOpGet(fv, nth(1n, arg_vals), state, dyn);
    } else if (al_equal(op, "get-or")) {
      return xaGtrecOpGetOr(fv, nth(1n, arg_vals), nth(2n, arg_vals), state, dyn);
    } else if (al_equal(op, "has")) {
      return cons("bool", dyn);
    } else if (al_equal(op, "put")) {
      return xaGtrecOpPut(t0, fv, nth(1n, arg_vals), nth(2n, arg_vals), state, dyn);
    } else if (al_equal(op, "del")) {
      return xaGtrecOpDel(t0, fv, nth(1n, arg_vals), state, dyn);
    } else if (al_equal(op, "len")) {
      return cons("i64", dyn);
    } else {
      return xaGtrecOpKeys(fv, dyn);
    }
  }
}

/**
 * `has` narrowing (Section 4.4.1): in the true branch of `(has r ':k)` on a local record `r`, an optional `:k`
 * becomes required (tagged `'has`, so `del` may still drop it). Returns the narrowed type, or nil when nothing narrows.
 */
export function xaGtrecNarrowHas(cur: unknown, k: unknown, subst: unknown): unknown {
  const d = xaGtypDeref(cur, subst);
  if ((xaGtrecTermP(d) === null)) {
    return null;
  } else {
    const fv = xaGtrecFlat(d, subst);
    const f = xaGtrecField(xaGtrecFFields(fv), k);
    if (((f === null) || al_truthy(nth(1n, f)))) {
      return null;
    } else {
      return xaGtrecMk(xaGtrecFieldPut(xaGtrecFFields(fv), k, sym("has"), nth(2n, f), null), nth(1n, fv), nth(2n, fv), nth(3n, fv));
    }
  }
}

/** Formats the fields of a record for diagnostics (`(:host str) (:timeout :opt i64)`). */
export function xaGtrecFmtFields(fields: unknown, subst: unknown, acc: unknown): unknown {
  if ((fields === null)) {
    return acc;
  } else {
    const f = head(fields);
    const s = ("(" + (head(f) + ((al_truthy(nth(1n, f)) ? " " : " :opt ") + (xaGtypFmtEval(nth(2n, f), subst, null) + ")"))));
    return xaGtrecFmtFields(tail(fields), subst, (al_equal(acc, "") ? s : (acc + (" " + s))));
  }
}

/** Surface spelling of a record term (`(record (:host str) (:port i64) &open)`). */
export function xaGtrecFmt(t0: unknown, subst: unknown): unknown {
  const fv = xaGtrecFlat(t0, subst);
  const body = xaGtrecFmtFields(xaGtrecFFields(fv), subst, "");
  const tail_2 = ((!(xaGtrecFRow(fv) === null)) ? ("&open " + xaGtrecRowName(xaGtrecFRow(fv))) : (al_truthy(xaGtrecFOpen(fv)) ? "&open" : ""));
  return ("(record" + ((al_equal(body, "") ? "" : (" " + body)) + ((al_equal(tail_2, "") ? "" : (" " + tail_2)) + ")")));
}

/** First field type mismatch between paired actual/expected field types, as a `record key :k expects ...` message. */
export function xaGtrecWhyPairs(as: unknown, es: unknown, subst: unknown): unknown {
  if (((as === null) || (es === null))) {
    return null;
  } else if (al_truthy(xaRecStrLt(head(head(as)), head(head(es))))) {
    return xaGtrecWhyPairs(tail(as), es, subst);
  } else if (al_truthy(xaRecStrLt(head(head(es)), head(head(as))))) {
    return xaGtrecWhyPairs(as, tail(es), subst);
  } else if ((head(xaGtypUnifyLoop([cons(nth(2n, head(as)), nth(2n, head(es)))], subst)) === null)) {
    return al_or(
      xaGtrecWhy(nth(2n, head(as)), nth(2n, head(es)), subst),
      () => ("record key " + (head(head(es)) + (" expects " + (xaGtypFmtEval(nth(2n, head(es)), subst, null) + (", got " + xaGtypFmtEval(nth(2n, head(as)), subst, null))))))
    );
  } else {
    return xaGtrecWhyPairs(tail(as), tail(es), subst);
  }
}

/** First required expected field missing from the actual, or an optional one an open actual cannot rule out. */
export function xaGtrecWhyMissing(missing: unknown, aOpen: unknown): unknown {
  if ((missing === null)) {
    return null;
  } else if (al_truthy(nth(1n, head(missing)))) {
    return ("record is missing required key " + head(head(missing)));
  } else if (al_truthy(aOpen)) {
    return ("open record may hold key " + (head(head(missing)) + " at another type"));
  } else {
    return xaGtrecWhyMissing(tail(missing), aOpen);
  }
}

/** First expected required key that is only optional in the actual. */
export function xaGtrecWhyOptreq(as: unknown, es: unknown): unknown {
  if (((as === null) || (es === null))) {
    return null;
  } else if (al_truthy(xaRecStrLt(head(head(as)), head(head(es))))) {
    return xaGtrecWhyOptreq(tail(as), es);
  } else if (al_truthy(xaRecStrLt(head(head(es)), head(head(as))))) {
    return xaGtrecWhyOptreq(as, tail(es));
  } else if ((al_truthy(nth(1n, head(es))) && (nth(1n, head(as)) === null))) {
    return ("optional record key " + (head(head(as)) + (" cannot satisfy required key " + head(head(es)))));
  } else {
    return xaGtrecWhyOptreq(tail(as), tail(es));
  }
}

/** Explanation of why actual record `fa` does not fit expected record `fe`, or nil. */
export function xaGtrecWhyRr(fa: unknown, fe: unknown, subst: unknown): unknown {
  const c = xaGtrecCmp(xaGtrecFFields(fa), xaGtrecFFields(fe), true, null, null, null);
  const aOpen = xaGtrecFOpen(fa);
  return al_or(
    xaGtrecWhyOptreq(xaGtrecFFields(fa), xaGtrecFFields(fe)),
    () => al_or(
      xaGtrecWhyMissing(nth(3n, c), aOpen),
      () => al_or(
        (
          ((xaGtrecFOpen(fe) === null) && pairp(nth(2n, c)))
            ? ("closed record does not accept key " + head(head(nth(2n, c))))
            : null
        ),
        () => al_or(
          (
            ((xaGtrecFOpen(fe) === null) && al_truthy(aOpen))
              ? ("open record " + (xaGtrecFmt(xaGtrecOfFlat(fa), subst) + " does not fit a closed record"))
              : null
          ),
          () => al_or(
            (
              (pairp(xaGtrecFRow(fe)) && al_equal(head(xaGtrecFRow(fe)), "tp") && pairp(nth(2n, c)))
                ? ("row " + (xaGtrecRowName(xaGtrecFRow(fe)) + (" is rigid and absorbs no key; got " + head(head(nth(2n, c))))))
                : null
            ),
            () => al_or(
              xaGtrecWhyNegExtra(nth(2n, c), subst),
              () => xaGtrecWhyPairs(xaGtrecFFields(fa), xaGtrecFFields(fe), subst)
            )
          )
        )
      )
    )
  );
}

/** First extra actual field owing a negative effect claim, which an open expected record or row would forget. */
export function xaGtrecWhyNegExtra(extra: unknown, subst: unknown): unknown {
  if ((extra === null)) {
    return null;
  } else if (al_truthy(xaGtypEffClaimNegP(nth(2n, head(extra)), subst))) {
    return ("record key " + (head(head(extra)) + " carries a negative effect claim and cannot be forgotten by an open record or row"));
  } else {
    return xaGtrecWhyNegExtra(tail(extra), subst);
  }
}

/**
 * Explanation of a record-related mismatch between an actual and an expected type (or nil when neither side is a
 * record): missing / extra / optional keys, wrong field types, and maps that prove no record key.
 */
export function xaGtrecWhy(ta: unknown, te: unknown, subst: unknown): unknown {
  const a = xaGtypDeref(ta, subst);
  const e = xaGtypDeref(te, subst);
  if ((pairp(e) && al_equal(head(e), "?") && al_truthy(xaGtrecTermP(xaGtypDeref(nth(1n, e), subst))))) {
    return xaGtrecWhy(a, nth(1n, e), subst);
  } else if ((al_truthy(xaGtrecTermP(a)) && al_truthy(xaGtrecTermP(e)))) {
    return xaGtrecWhyRr(xaGtrecFlat(a, subst), xaGtrecFlat(e, subst), subst);
  } else if ((al_truthy(xaGtrecTermP(e)) &&
    pairp(a) &&
    (al_equal(head(a), "g") || al_equal(head(a), "m")) &&
    al_equal(nth(1n, a), "map"))) {
    return (xaGtypFmtEval(a, subst, null) + (" does not prove the keys of " + xaGtrecFmt(e, subst)));
  } else if ((al_truthy(xaGtrecTermP(a)) &&
    al_truthy(xaGtrecNegClaimP(xaGtrecFFields(xaGtrecFlat(a, subst)), subst)))) {
    return ("record " + (xaGtrecFmt(a, subst) + " carries a negative effect claim and cannot widen to a map"));
  } else {
    return null;
  }
}

/**
 * Raises the precise record mismatch message for an actual/expected pair when one applies (prefixed by the
 * checker's usual `Type error in <fn>:`), else returns nil so the caller raises its generic mismatch.
 */
export function xaGtrecRaiseWhy(state: unknown, ta: unknown, te: unknown, subst: unknown): unknown {
  const w = xaGtrecWhy(ta, te, subst);
  if ((w === null)) {
    return null;
  } else {
    return xaGtrecErr(state, w);
  }
}

/** Rebinds local `vnm` to its `has`-narrowed record type in `env` (unchanged when nothing narrows). */
export function xaGtrecNarrowHasEnv(vnm: unknown, k: unknown, env: unknown, dyn: unknown): unknown {
  const hit = xaAvlGet(vnm, head(env));
  if ((hit === null)) {
    return env;
  } else {
    const nt = xaGtrecNarrowHas(tail(hit), k, head(dyn));
    if ((nt === null)) {
      return env;
    } else {
      return xaGtypEnvPut(vnm, nt, env);
    }
  }
}

/** True when `fs` does not statically rule out a tag-5 PTW packed-vector / strbuf container. */
// local
function xaAirPtwParamFactsOkP(fs: unknown): unknown {
  if ((fs === null)) {
    return true;
  } else {
    const f = head(fs);
    if ((al_equal(al_str(f), "fix") || al_equal(al_str(f), "non-ptr"))) {
      return null;
    } else if ((pairp(f) && al_equal(al_str(head(f)), "tag") && pairp(tail(f)) && (!(nth(1n, f) === 5n)))) {
      return null;
    } else if ((pairp(f) && al_equal(al_str(head(f)), "kind") && pairp(tail(f)))) {
      const k = al_str(nth(1n, f));
      if ((al_equal(k, "f64-vec") ||
        al_equal(k, "f32-vec") ||
        al_equal(k, "i64-vec") ||
        al_equal(k, "i32-vec") ||
        al_equal(k, "u8-vec") ||
        al_equal(k, "strbuf"))) {
        return xaAirPtwParamFactsOkP(tail(fs));
      } else {
        return null;
      }
    } else {
      return xaAirPtwParamFactsOkP(tail(fs));
    }
  }
}

/** Multi-param PTW helpers shared with `xa_comp_rec.aln`. */
export function xaAirPtwPickParams(params: unknown, idx: unknown, limit: unknown, acc: unknown): unknown {
  if (((params === null) || (limit <= 0n))) {
    return reverse(acc);
  } else {
    const p = head(params);
    if ((al_equal(al_str(xaAirVParamType(p)), "val") &&
      al_truthy(xaAirPtwParamFactsOkP(xaAirVParamFacts(p))))) {
      return xaAirPtwPickParams(tail(params), al_wrap((idx + 1n)), al_wrap((limit - 1n)), cons(cons(idx, xaAirVParamName(p)), acc));
    } else {
      return xaAirPtwPickParams(tail(params), al_wrap((idx + 1n)), limit, acc);
    }
  }
}

export function xaAirPtwSeedEst(plist: unknown, sk: unknown, acc: unknown): unknown {
  if ((plist === null)) {
    return acc;
  } else {
    return xaAirPtwSeedEst(tail(plist), sk, mapPut(acc, tail(head(plist)), sk));
  }
}

// local
function xaAirPtwLocalXfer(insts: unknown, i: unknown, n: unknown, st: unknown): unknown {
  if ((i >= n)) {
    return st;
  } else {
    const ins = xaAirVInstAt(insts, i);
    const op = xaAirPwfOp(ins);
    const args = xaAirInstArgs(ins);
    const dst = xaAirPwfDst(ins);
    if ((al_equal(op, "l.copy") || al_equal(op, "h.refine"))) {
      const v = (pairp(args) ? xaAirPwfVar(head(args)) : null);
      const vk = ((v === null) ? null : (st.get(v) ?? null));
      const st1 = ((dst === null) ? st : ((vk === null) ? xaAirPwfKill(st, dst) : mapPut(st, dst, vk)));
      return xaAirPtwLocalXfer(insts, al_wrap((i + 1n)), n, st1);
    } else if ((al_equal(op, "call.rt") && al_truthy(xaAirPtwFbipRtP(xaAirVCalleeName(args))))) {
      const fk = xaAirPwfRtKind(xaAirVCalleeName(args));
      const v = ((pairp(args) && pairp(tail(args))) ? xaAirPwfVar(nth(1n, args)) : null);
      const st1 = (
        ((!(v === null)) && al_eq((st.get(v) ?? null), fk) && (!(dst === null)))
          ? mapPut(st, dst, fk)
          : xaAirPtwKillDsts(xaAirInstDsts(ins), st)
      );
      return xaAirPtwLocalXfer(insts, al_wrap((i + 1n)), n, st1);
    } else {
      return xaAirPtwLocalXfer(insts, al_wrap((i + 1n)), n, xaAirPtwKillDsts(xaAirInstDsts(ins), st));
    }
  }
}

// local
function xaAirPtwLocalPass(rpo: unknown, blocks: unknown, preds: unknown, deadf: unknown, exits: unknown, entrySt: unknown, strictP: unknown): unknown {
  if ((rpo === null)) {
    return exits;
  } else {
    const b = head(rpo);
    if (deadf.has(b)) {
      return xaAirPtwLocalPass(tail(rpo), blocks, preds, deadf, exits, entrySt, strictP);
    } else {
      const blk = al_vec_ref(blocks, b);
      const es = (preds.get(b) ?? null);
      const bps = xaAirBlkParams(blk);
      const st0 = (((b === 0n) && (es === null)) ? entrySt : ((b === 0n) ? tail(xaAirPtwJoinEdges(es, exits, bps, entrySt, new Map(), null, strictP, deadf)) : (() => {
        const jr = xaAirPtwJoinEdges(es, exits, bps, new Map(), new Map(), true, strictP, deadf);
        return xaAirPtwMergeParams(mapKeys(tail(jr)), tail(jr), xaAirPtwKillParams(bps, head(jr)));
      })()));
      const insts = xaAirBlkInsts(blk);
      const st1 = xaAirPtwLocalXfer(insts, 0n, xaAirVNinsts(insts), st0);
      return xaAirPtwLocalPass(tail(rpo), blocks, preds, deadf, mapPut(exits, b, st1), entrySt, strictP);
    }
  }
}

// local
function xaAirPtwLocalFp(rpo: unknown, blocks: unknown, preds: unknown, deadf: unknown, est: unknown, exits: unknown, prev: unknown, rounds: unknown): unknown {
  if ((rounds <= 0n)) {
    return null;
  } else {
    const nex = xaAirPtwLocalPass(rpo, blocks, preds, deadf, exits, est, al_bool((!(prev === null))));
    if (((!(prev === null)) && al_equal(nex, prev))) {
      return nex;
    } else {
      return xaAirPtwLocalFp(rpo, blocks, preds, deadf, est, nex, nex, al_wrap((rounds - 1n)));
    }
  }
}

export function xaAirPtwLocalSitesOkP(rpo: unknown, blocks: unknown, preds: unknown, deadf: unknown, sites: unknown, plist: unknown, sk: unknown): unknown {
  const est = xaAirPtwSeedEst(plist, sk, new Map());
  const ex = xaAirPtwLocalFp(rpo, blocks, preds, deadf, est, new Map(), null, 8n);
  return ((!(ex === null)) ? xaAirPtwSitesOkP(sites, ex) : null);
}

/** Emit chained `(tag==5, subtag==sub, rt_w1d_vec_writable)` guard blocks for each `(pidx . _)` in `plist`. */
export function xaAirPtwWrapChecks(plist: unknown, k: unknown, bid: unknown, wvs: unknown, sub: unknown, fbref: unknown, acc: unknown): unknown {
  if ((plist === null)) {
    return reverse(acc);
  } else {
    const vp = nth(head(head(plist)), wvs);
    const ks = ((k === 0n) ? "" : ("_" + al_str(k)));
    const nxt = ((tail(plist) === null) ? "ptw_go" : ("ptw_tg_" + al_str(al_wrap((k + 1n)))));
    const vVb = ("ptw_vb" + ks);
    const vT = ("ptw_t" + ks);
    const vTc = ("ptw_tc" + ks);
    const vH = ("ptw_h" + ks);
    const vSt = ("ptw_st" + ks);
    const vHc = ("ptw_hc" + ks);
    const vOb = ("ptw_ob" + ks);
    const vOw = ("ptw_ow" + ks);
    const vOc = ("ptw_oc" + ks);
    const bTg = xaAirMkBlk(
      bid,
      ("ptw_tg" + ks),
      null,
      xaAirListToVec(
        [
          xaAirMkInst([[vVb, "i64"]], "l.val.bits", [vp], null, null, null),
          xaAirMkInst([[vT, "i64"]], "l.and", [[sym("var"), vVb], [sym("imm-i"), 7n]], null, null, null),
          xaAirMkInst([[vTc, "b1"]], "l.eq", [[sym("var"), vT], [sym("imm-i"), 5n]], null, null, null)
        ]
      ),
      xaAirMkTerm("br", [[sym("var"), vTc], [sym("blk-ref"), ("ptw_hd" + ks), null], fbref], null, null),
      null
    );
    const bHd = xaAirMkBlk(
      al_wrap((bid + 1n)),
      ("ptw_hd" + ks),
      null,
      xaAirListToVec(
        [
          xaAirMkInst(
            [[vH, "i64"]],
            "l.load",
            [[sym("imm-type"), "i64"], vp, [sym("imm-i"), -5n]],
            null,
            null,
            null
          ),
          xaAirMkInst([[vSt, "i64"]], "l.and", [[sym("var"), vH], [sym("imm-i"), 248n]], null, null, null),
          xaAirMkInst([[vHc, "b1"]], "l.eq", [[sym("var"), vSt], [sym("imm-i"), sub]], null, null, null)
        ]
      ),
      xaAirMkTerm("br", [[sym("var"), vHc], [sym("blk-ref"), ("ptw_ow" + ks), null], fbref], null, null),
      null
    );
    const bOw = xaAirMkBlk(
      al_wrap((bid + 2n)),
      ("ptw_ow" + ks),
      null,
      xaAirListToVec(
        [
          xaAirMkInst([[vOb, "i64"]], "l.sub", [[sym("var"), vVb], [sym("imm-i"), 5n]], null, null, null),
          xaAirMkInst(
            [[vOw, "i64"]],
            "call.rt",
            [[sym("imm-sym"), "rt_w1d_vec_writable"], [sym("var"), vOb]],
            null,
            null,
            null
          ),
          xaAirMkInst([[vOc, "b1"]], "l.ne", [[sym("var"), vOw], [sym("imm-i"), 0n]], null, null, null)
        ]
      ),
      xaAirMkTerm("br", [[sym("var"), vOc], [sym("blk-ref"), nxt, null], fbref], null, null),
      null
    );
    return xaAirPtwWrapChecks(tail(plist), al_wrap((k + 1n)), al_wrap((bid + 3n)), wvs, sub, fbref, cons(bOw, cons(bHd, cons(bTg, acc))));
  }
}

/** True when any callee in `cs` is an external tailcall or reaches a candidate already in `ext-tc`. */
// local
function xaAirPtwHasExtTcP(cs: unknown, cands: unknown, roFns: unknown, extTc: unknown): unknown {
  if ((cs === null)) {
    return null;
  } else {
    const c = head(cs);
    const tag = head(c);
    const cn = head(tail(c));
    if ((extTc.has(cn) || (al_eq(tag, sym("tc")) && (!cands.has(cn)) && (!roFns.has(cn))))) {
      return true;
    } else {
      return xaAirPtwHasExtTcP(tail(cs), cands, roFns, extTc);
    }
  }
}

/** One fixpoint pass marking candidates in `ks` that can exit via an external `tailcall`. */
// local
function xaAirPtwExtTcStep(ks: unknown, cands: unknown, roFns: unknown, extTc: unknown, chg: unknown): unknown {
  if ((ks === null)) {
    return cons(extTc, chg);
  } else {
    const nm = head(ks);
    if (extTc.has(nm)) {
      return xaAirPtwExtTcStep(tail(ks), cands, roFns, extTc, chg);
    } else {
      const r = (cands.get(nm) ?? null);
      if (al_truthy(xaAirPtwHasExtTcP(al_vec_ref(r, 5n), cands, roFns, extTc))) {
        return xaAirPtwExtTcStep(tail(ks), cands, roFns, mapPut(extTc, nm, true), true);
      } else {
        return xaAirPtwExtTcStep(tail(ks), cands, roFns, extTc, chg);
      }
    }
  }
}

/** Compute the closed set of candidates in `cands` that may transitively exit via an external `tailcall` (fails closed). */
export function xaAirPtwExtTcSet(cands: unknown, roFns: unknown, extTc: unknown, rounds: unknown): unknown {
  if ((rounds <= 0n)) {
    return cands;
  } else {
    const pr = xaAirPtwExtTcStep(mapKeys(cands), cands, roFns, extTc, null);
    if (al_truthy(tail(pr))) {
      return xaAirPtwExtTcSet(cands, roFns, head(pr), al_wrap((rounds - 1n)));
    } else {
      return head(pr);
    }
  }
}

/** Collect all parameter and instruction destination names in `blocks` into map `taken` for fresh SSA naming. */
// local
function xaAirBrsTakenInsts(insts: unknown, i: bigint, n: bigint, taken: unknown): unknown {
  if ((i >= n)) {
    return taken;
  } else {
    const ds = xaAirInstDsts(xaAirVInstAt(insts, i));
    return xaAirBrsTakenInsts(insts, al_wrap((i + 1n)), n, (pairp(ds) ? xaAirBrsTakenParams(ds, taken) : taken));
  }
}

/** Collect all block parameter and instruction destination names across `blocks[i..nb-1]`. */
// local
function xaAirBrsTakenBlks(blocks: unknown, i: bigint, nb: bigint, taken: unknown): unknown {
  if ((i >= nb)) {
    return taken;
  } else {
    const blk = al_vec_ref(blocks, i);
    const t1 = xaAirBrsTakenParams(xaAirBlkParams(blk), taken);
    const insts = xaAirBlkInsts(blk);
    return xaAirBrsTakenBlks(blocks, al_wrap((i + 1n)), nb, xaAirBrsTakenInsts(insts, 0n, xaAirVNinsts(insts), t1));
  }
}

/** Insert block parameter names into `taken`. */
// local
function xaAirBrsTakenParams(ps: unknown, taken: unknown): unknown {
  if ((ps === null)) {
    return taken;
  } else {
    return xaAirBrsTakenParams(tail(ps), mapPut(taken, xaAirVDstName(head(ps)), true));
  }
}

/** Build a map from block name to block vector for `blocks[i..nb-1]`. */
// local
function xaAirBrsBlkMap(blocks: unknown, i: bigint, nb: bigint, m: unknown): unknown {
  if ((i >= nb)) {
    return m;
  } else {
    const blk = al_vec_ref(blocks, i);
    return xaAirBrsBlkMap(blocks, al_wrap((i + 1n)), nb, mapPut(m, xaAirBlkName(blk), blk));
  }
}

/** Pick a fresh SSA name `brc_<k>` not in `taken`: returns `(name k1 taken1)`. */
// local
function xaAirBrsFresh(k: bigint, taken: unknown): unknown {
  const nm = ("brc_" + numberToString(k));
  if (taken.has(nm)) {
    return xaAirBrsFresh(al_wrap((k + 1n)), taken);
  } else {
    return [nm, al_wrap((k + 1n)), mapPut(taken, nm, true)];
  }
}

/** True when `op` is a valid typed operand for an `l.select` arm of type `ty` (`val` or `i64`). */
// local
function xaAirBrsArmOkP(op: unknown, ty: unknown): unknown {
  const tag = xaAirVOpTag(op);
  if (al_eq(tag, sym("var"))) {
    return true;
  } else if (al_equal(ty, "i64")) {
    return al_eq(tag, sym("imm-i"));
  } else if (al_equal(ty, "val")) {
    return (al_eq(tag, sym("imm-nil")) || al_eq(tag, sym("imm-t")));
  } else {
    return null;
  }
}

/** True when `ins` is a pure zero-effect scalar `h.const` (`(i N)`, `nil`, or `t`) safe to hoist into a dominating `br`. */
// local
function xaAirBrsSimpleConstP(ins: unknown): unknown {
  const op = xaAirOptLicmOpstr(xaAirInstOp(ins));
  const dsts = xaAirInstDsts(ins);
  const args = xaAirInstArgs(ins);
  return (
    al_equal(op, "h.const")
      ? (
        (xaAirInstAttrs(ins) === null)
          ? (
            pairp(dsts)
              ? (
                (tail(dsts) === null)
                  ? (
                    pairp(args)
                      ? (
                        (tail(args) === null)
                          ? (() => {
                            const tag = xaAirVOpTag(head(args));
                            return (al_eq(tag, sym("imm-i")) || (al_eq(tag, sym("imm-nil")) || al_eq(tag, sym("imm-t"))));
                          })()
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

/** Replace occurrences of `(var old-nm)` with `(var new-nm)` across jump argument list `args`. */
// local
function xaAirBrsSubstArgs(args: unknown, oldNm: unknown, newNm: unknown, acc: unknown): unknown {
  if ((args === null)) {
    return reverse(acc);
  } else {
    const a = head(args);
    return xaAirBrsSubstArgs(tail(args), oldNm, newNm, cons(
      ((al_truthy(xaAirOptLicmVarP(a)) && al_equal(xaAirVOpArg1(a), oldNm)) ? [sym("var"), newNm] : a),
      acc
    ));
  }
}

/** Count occurrences of `(var nm)` inside operand list `ops` (Stage-0 tail-only worklist). */
// local
function xaAirBrsCountInOps(ops: unknown, nm: unknown, acc: bigint): bigint {
  if ((ops === null)) {
    return acc;
  } else {
    const a = head(ops);
    const t0 = xaAirVOpTag(a);
    if ((al_eq(t0, sym("var")) && al_equal(xaAirVOpArg1(a), nm))) {
      return xaAirBrsCountInOps(tail(ops), nm, al_wrap((acc + 1n)));
    } else if (al_eq(t0, sym("blk-ref"))) {
      return xaAirBrsCountInOps(xaAppendFast(nth(2n, a), tail(ops)), nm, acc);
    } else if (al_eq(t0, sym("sw-arm"))) {
      return xaAirBrsCountInOps(cons(nth(2n, a), tail(ops)), nm, acc);
    } else {
      return xaAirBrsCountInOps(tail(ops), nm, acc);
    }
  }
}

/** Accumulate total SSA variable use counts across operand list `ops` into `uses-m` (Stage-0 tail-only worklist). */
// local
function xaAirBrsAddUsesOps(ops: unknown, usesM: unknown): unknown {
  if ((ops === null)) {
    return usesM;
  } else {
    const a = head(ops);
    const t0 = xaAirVOpTag(a);
    if (al_eq(t0, sym("var"))) {
      const nm = xaAirVOpArg1(a);
      const c = (usesM.get(nm) ?? null);
      return xaAirBrsAddUsesOps(tail(ops), mapPut(usesM, nm, ((c === null) ? 1n : al_wrap((c + 1n)))));
    } else if (al_eq(t0, sym("blk-ref"))) {
      return xaAirBrsAddUsesOps(xaAppendFast(nth(2n, a), tail(ops)), usesM);
    } else if (al_eq(t0, sym("sw-arm"))) {
      return xaAirBrsAddUsesOps(cons(nth(2n, a), tail(ops)), usesM);
    } else {
      return xaAirBrsAddUsesOps(tail(ops), usesM);
    }
  }
}

/** Accumulate SSA variable uses across instructions `insts[i..n-1]`. */
// local
function xaAirBrsAddUsesInsts(insts: unknown, i: bigint, n: bigint, usesM: unknown): unknown {
  if ((i >= n)) {
    return usesM;
  } else {
    return xaAirBrsAddUsesInsts(insts, al_wrap((i + 1n)), n, xaAirBrsAddUsesOps(xaAirInstArgs(xaAirVInstAt(insts, i)), usesM));
  }
}

/** Build a function-wide map from SSA variable name to total use count across `blocks[i..nb-1]`. */
// local
function xaAirBrsCountUsesBlks(blocks: unknown, i: bigint, nb: bigint, usesM: unknown): unknown {
  if ((i >= nb)) {
    return usesM;
  } else {
    const blk = al_vec_ref(blocks, i);
    const insts = xaAirBlkInsts(blk);
    const u1 = xaAirBrsAddUsesInsts(insts, 0n, xaAirVNinsts(insts), usesM);
    const tm = xaAirBlkTerm(blk);
    return xaAirBrsCountUsesBlks(blocks, al_wrap((i + 1n)), nb, ((tm === null) ? u1 : xaAirBrsAddUsesOps(xaAirTermArgs(tm), u1)));
  }
}

/**
 * Resolve branch target `bref` through at most one 0-param non-handler empty or 1-const `(jump J ...)` block,
 * refusing to bypass any 1-const block whose defined SSA value is referenced outside its own jump args.
 * Returns `(target-name hoisted-insts jump-args k1 taken1)`.
 */
// local
function xaAirBrsResolveArm(bref: unknown, blkName: unknown, bmap: unknown, usesM: unknown, k: bigint, taken: unknown): unknown {
  const tgt = nth(1n, bref);
  const args = nth(2n, bref);
  const b = (((args === null) && (!(al_equal(tgt, blkName)))) ? (bmap.get(tgt) ?? null) : null);
  const tm = ((b === null) ? null : xaAirBlkTerm(b));
  const tas = ((tm === null) ? null : xaAirTermArgs(tm));
  if (((!(b === null)) &&
    (xaAirBlkParams(b) === null) &&
    (!(al_truthy(xaAirOptTagsHasP(xaAirBlkAttrs(b), "handler")))) &&
    (!(tm === null)) &&
    al_equal(xaAirOptLicmOpstr(xaAirTermOp(tm)), "jump") &&
    pairp(tas) &&
    (tail(tas) === null) &&
    pairp(head(tas)) &&
    al_eq(head(head(tas)), sym("blk-ref")) &&
    (!(al_equal(nth(1n, head(tas)), tgt))) &&
    (!(al_equal(nth(1n, head(tas)), blkName))))) {
    const jref = head(tas);
    const jnm = nth(1n, jref);
    const jargs = nth(2n, jref);
    const insts = xaAirBlkInsts(b);
    const ni = xaAirVNinsts(insts);
    if ((ni === 0n)) {
      return [jnm, null, jargs, k, taken];
    } else if (((ni === 1n) && al_truthy(xaAirBrsSimpleConstP(xaAirVInstAt(insts, 0n))))) {
      const ins0 = xaAirVInstAt(insts, 0n);
      const d0 = head(xaAirInstDsts(ins0));
      const oldNm = xaAirVDstName(d0);
      const totU = (() => {
        const u = (usesM.get(oldNm) ?? null);
        if ((u === null)) {
          return 0n;
        } else {
          return u;
        }
      })();
      const jU = xaAirBrsCountInOps(jargs, oldNm, 0n);
      if ((!(totU === jU))) {
        return [tgt, null, args, k, taken];
      } else {
        const fr = xaAirBrsFresh(k, taken);
        const nm = nth(0n, fr);
        const cins = xaAirMkInst(
          [cons(nm, tail(d0))],
          "h.const",
          xaAirInstArgs(ins0),
          xaAirInstFacts(ins0),
          xaAirInstSrc(ins0),
          null
        );
        const nargs = xaAirBrsSubstArgs(jargs, oldNm, nm, null);
        return [jnm, [cins], nargs, nth(1n, fr), nth(2n, fr)];
      }
    } else {
      return [tgt, null, args, k, taken];
    }
  } else {
    return [tgt, null, args, k, taken];
  }
}

/** True when `fs` is a single `fix` fact list (`'(fix)` or `'("fix")`). */
// local
function xaAirBrsFixOnlyP(fs: unknown): unknown {
  return (pairp(fs) && (al_bool((tail(fs) === null)) && al_equal(al_str(head(fs)), "fix")));
}

/** True when `op` is a `var` in `fix-m` (freshly hoisted `h.const (i N)` with `fix` fact). */
// local
function xaAirBrsIsFixOpP(op: unknown, fixM: unknown): unknown {
  return (al_truthy(xaAirOptLicmVarP(op)) ? al_bool(fixM.has(xaAirVOpArg1(op))) : null);
}

/** Record hoisted `(h.const (i N))` var names into `fix-m` so `l.select` safely preserves `(facts fix)`. */
// local
function xaAirBrsMarkFix(cinsts: unknown, fixM: unknown): unknown {
  if ((cinsts === null)) {
    return fixM;
  } else {
    const ins = head(cinsts);
    const a0 = head(xaAirInstArgs(ins));
    const nm = xaAirVDstName(head(xaAirInstDsts(ins)));
    return xaAirBrsMarkFix(tail(cinsts), (
      (al_eq(xaAirVOpTag(a0), sym("imm-i")) && al_truthy(xaAirVHasFactP(xaAirInstFacts(ins), "fix")))
        ? mapPut(fixM, nm, true)
        : fixM
    ));
  }
}

/** Match `(tps, targs, fargs)` of a same-target `br cond (T targs) (T fargs)` into `(sels rargs k taken)` or nil. */
// local
function xaAirBrsMatch(condOp: unknown, tps: unknown, targs: unknown, fargs: unknown, ndiff: bigint, k: bigint, taken: unknown, fixM: unknown, sels: unknown, rargs: unknown): unknown {
  if (((tps === null) && (targs === null) && (fargs === null))) {
    return [reverse(sels), reverse(rargs), k, taken];
  } else if (((tps === null) || (targs === null) || (fargs === null))) {
    return null;
  } else if (al_equal(head(targs), head(fargs))) {
    return xaAirBrsMatch(condOp, tail(tps), tail(targs), tail(fargs), ndiff, k, taken, fixM, sels, cons(head(targs), rargs));
  } else if ((ndiff >= 2n)) {
    return null;
  } else {
    const p = head(tps);
    const ty = xaAirOptLicmOpstr(nth(1n, p));
    const pfs = ((xaListLen(p) >= 3n) ? nth(2n, p) : null);
    const ta = head(targs);
    const fa = head(fargs);
    const bothFix = (
      al_equal(ty, "val")
        ? (al_truthy(xaAirBrsIsFixOpP(ta, fixM)) ? xaAirBrsIsFixOpP(fa, fixM) : null)
        : null
    );
    const factsOk = ((pfs === null) ? true : (al_truthy(bothFix) ? xaAirBrsFixOnlyP(pfs) : null));
    if ((al_truthy(factsOk) &&
      (al_equal(ty, "val") || al_equal(ty, "i64")) &&
      al_truthy(xaAirBrsArmOkP(ta, ty)) &&
      al_truthy(xaAirBrsArmOkP(fa, ty)))) {
      const fr = xaAirBrsFresh(k, taken);
      const nm = nth(0n, fr);
      const sfs = (al_truthy(bothFix) ? ["fix"] : null);
      const ins = xaAirMkInst([[nm, ty]], "l.select", [condOp, ta, fa], sfs, null, null);
      return xaAirBrsMatch(condOp, tail(tps), tail(targs), tail(fargs), al_wrap((ndiff + 1n)), nth(1n, fr), nth(2n, fr), fixM, cons(ins, sels), cons([sym("var"), nm], rargs));
    } else {
      return null;
    }
  }
}

/** Append a small list of `h.const`/`l.select` instructions onto `insts` (vector). */
// local
function xaAirBrsAppendInsts(insts: unknown, extra: unknown): unknown {
  if ((extra === null)) {
    return insts;
  } else {
    const n = xaAirVNinsts(insts);
    const lst = xaAirBrsInstsToList(insts, 0n, n, null);
    return xaAirListToVec(xaAppendFast(lst, extra));
  }
}

/** Convert instruction vector `insts[i..n-1]` into a list. */
// local
function xaAirBrsInstsToList(insts: unknown, i: bigint, n: bigint, acc: unknown): unknown {
  if ((i >= n)) {
    return reverse(acc);
  } else {
    return xaAirBrsInstsToList(insts, al_wrap((i + 1n)), n, cons(xaAirVInstAt(insts, i), acc));
  }
}

/**
 * Rewrite same-target and 1-const-diamond `(br c T E)` blocks in `blocks[i..nb-1]` to `l.select` + `(jump (J r...))`.
 * Same-target `(br c T T)` folds directly to `T` without bypassing `T` (preserving SSA defs inside `T`).
 */
// local
function xaAirBrsRewriteBlks(blocks: unknown, i: bigint, nb: bigint, bmap: unknown, usesM: unknown, k: bigint, taken: unknown, acc: unknown, changed: unknown): unknown {
  if ((i >= nb)) {
    return cons(changed, xaAirListToVec(reverse(acc)));
  } else {
    const blk = al_vec_ref(blocks, i);
    const bnm = xaAirBlkName(blk);
    const term = xaAirBlkTerm(blk);
    const targs = ((term === null) ? null : xaAirTermArgs(term));
    const isBr = (
      (!(term === null))
        ? (
          al_equal(xaAirOptLicmOpstr(xaAirTermOp(term)), "br")
            ? (
              (xaListLen(targs) === 3n)
                ? (
                  al_truthy(xaAirOptLicmVarP(nth(0n, targs)))
                    ? (
                      pairp(nth(1n, targs)) &&
                      (
                        al_eq(head(nth(1n, targs)), sym("blk-ref")) &&
                        (pairp(nth(2n, targs)) && al_eq(head(nth(2n, targs)), sym("blk-ref")))
                      )
                    )
                    : null
                )
                : null
            )
            : null
        )
        : null
    );
    const rawSame = (al_truthy(isBr) ? al_equal(nth(1n, nth(1n, targs)), nth(1n, nth(2n, targs))) : null);
    const r1 = ((!al_truthy(isBr)) ? null : (al_truthy(rawSame) ? [nth(1n, nth(1n, targs)), null, nth(2n, nth(1n, targs)), k, taken] : xaAirBrsResolveArm(nth(1n, targs), bnm, bmap, usesM, k, taken)));
    const r2 = ((!al_truthy(isBr)) ? null : (al_truthy(rawSame) ? [nth(1n, nth(2n, targs)), null, nth(2n, nth(2n, targs)), k, taken] : xaAirBrsResolveArm(nth(2n, targs), bnm, bmap, usesM, nth(3n, r1), nth(4n, r1))));
    const sameJ = (
      al_truthy(isBr)
        ? (al_equal(nth(0n, r1), nth(0n, r2)) && al_bool((!(al_equal(nth(0n, r1), bnm)))))
        : null
    );
    const tblk = (al_truthy(sameJ) ? (bmap.get(nth(0n, r1)) ?? null) : null);
    const tblkOk = (
      al_bool((!(tblk === null))) &&
      al_bool((!(al_truthy(xaAirOptTagsHasP(xaAirBlkAttrs(tblk), "handler")))))
    );
    const fixM = (
      (!al_truthy(tblkOk))
        ? new Map()
        : xaAirBrsMarkFix(nth(1n, r2), xaAirBrsMarkFix(nth(1n, r1), new Map()))
    );
    const m = (
      (!al_truthy(tblkOk))
        ? null
        : xaAirBrsMatch(nth(0n, targs), xaAirBlkParams(tblk), nth(2n, r1), nth(2n, r2), 0n, nth(3n, r2), nth(4n, r2), fixM, null, null)
    );
    if ((m === null)) {
      return xaAirBrsRewriteBlks(blocks, al_wrap((i + 1n)), nb, bmap, usesM, k, taken, cons(blk, acc), changed);
    } else {
      const extra = xaAppendFast(nth(1n, r1), xaAppendFast(nth(1n, r2), nth(0n, m)));
      const ninsts = xaAirBrsAppendInsts(xaAirBlkInsts(blk), extra);
      const nterm = xaAirOptLoopJump([sym("blk-ref"), nth(0n, r1), nth(1n, m)]);
      const nblk = xaAirMkBlk(xaAirBlkId(blk), bnm, xaAirBlkParams(blk), ninsts, nterm, xaAirBlkAttrs(blk));
      return xaAirBrsRewriteBlks(blocks, al_wrap((i + 1n)), nb, bmap, usesM, nth(2n, m), nth(3n, m), cons(nblk, acc), true);
    }
  }
}

/** Fast O(nb) zero-allocation pre-check: true iff `blocks[i..nb-1]` contains at least one `br` terminator. */
// local
function xaAirBrsHasBrP(blocks: unknown, i: bigint, nb: bigint): boolean {
  if ((i >= nb)) {
    return null;
  } else {
    const tm = xaAirBlkTerm(al_vec_ref(blocks, i));
    if (((!(tm === null)) && al_equal(xaAirOptLicmOpstr(xaAirTermOp(tm)), "br"))) {
      return true;
    } else {
      return xaAirBrsHasBrP(blocks, al_wrap((i + 1n)), nb);
    }
  }
}

/** Bounded fixpoint driver collapsing cascading same-target and 1-const-diamond branches to `l.select` + `jump`. */
// local
function xaAirOptBrSelectLoop(fn: unknown, rem: bigint, anyChg: unknown): unknown {
  const blocks = xaAirFnBlocks(fn);
  const nb = al_len(blocks);
  if (((rem <= 0n) || (nb < 2n) || (!(al_truthy(xaAirBrsHasBrP(blocks, 0n, nb)))))) {
    return cons(anyChg, fn);
  } else {
    const bmap = xaAirBrsBlkMap(blocks, 0n, nb, new Map());
    const usesM = xaAirBrsCountUsesBlks(blocks, 0n, nb, new Map());
    const taken = xaAirBrsTakenBlks(blocks, 0n, nb, xaAirBrsTakenParams(xaAirFnParams(fn), new Map()));
    const res = xaAirBrsRewriteBlks(blocks, 0n, nb, bmap, usesM, 0n, taken, null, null);
    if (al_truthy(head(res))) {
      return xaAirOptBrSelectLoop(xaAirOptLCfgDce(xaAirOptRebuildFn(fn, tail(res))), al_wrap((rem - 1n)), true);
    } else {
      return cons(anyChg, fn);
    }
  }
}

/** Same-target and 1-const-diamond `br` -> `l.select` + `jump` if-conversion so `cmp + l.select` fuses to `cmovcc`/`csel`/`select`. */
export function xaAirOptBrSelectFn(fn: unknown): unknown {
  const r1 = xaAirOptBrSelectLoop(fn, 6n, null);
  if ((!al_truthy(head(r1)))) {
    return tail(r1);
  } else {
    return tail(xaAirOptBrSelectLoop(xaAirOptLFnCore(tail(r1)), 2n, null));
  }
}

/**
 * Regression test for `xa-air-opt-br-select-fn` 1-const-diamond if-conversion, `(facts fix)` preservation,
 * and SSA dominance preservation on same-target `(br c arm arm)` where `arm` defines a value used in `join`.
 */
export function xaAirOptStR1BrsCheck(): unknown {
  const src = ("(air-module r1_brs_st\n" + "  (func f_brs ((b i64)) -> (val)\n" + "    (block entry ((b i64)) (= (c b1) (l.eq b (i 0))) (br c thn els))\n" + "    (block thn () (= (v1 val) (h.const (i 1000)) (facts fix)) (jump join v1))\n" + "    (block els () (= (v2 val) (h.const (i 1800)) (facts fix)) (jump join v2))\n" + "    (block join ((r val (fix))) (ret r)))\n" + "  (func f_brs_dom ((b i64)) -> (val)\n" + "    (block entry ((b i64)) (= (c b1) (l.eq b (i 0))) (br c arm arm))\n" + "    (block arm () (= (x val) (h.const (i 1000)) (facts fix)) (jump join))\n" + "    (block join () (ret x))))\n");
  const pr = xaAirParseStr(src);
  const m0 = (al_truthy(xaAirErrP(pr)) ? null : tail(pr));
  const fn0 = ((m0 === null) ? null : xaAirOptStFindFn(m0, "f_brs"));
  const fn1 = ((fn0 === null) ? null : xaAirOptBrSelectFn(fn0));
  const fd0 = ((m0 === null) ? null : xaAirOptStFindFn(m0, "f_brs_dom"));
  const fd1 = ((fd0 === null) ? null : xaAirOptBrSelectFn(fd0));
  const m1 = (
    ((fn1 === null) || (fd1 === null))
      ? null
      : xaAirMkMod(xaAirModName(m0), xaAirModData(m0), [fn1, fd1], xaAirModAttrs(m0))
  );
  return xaAirOptStCheck(
    (
      (!(m1 === null))
        ? (
          al_truthy(head(xaAirVerifyModOpts(m1, true)))
            ? (
              al_bool((xaAirOptStCountOp(fn1, "l.select") === 1n)) &&
              (
                al_bool((al_len(xaAirFnBlocks(fn1)) === 1n)) &&
                al_bool((xaAirOptStCountOp(fd1, "h.const") === 1n))
              )
            )
            : null
        )
        : null
    ),
    "r1-brs-const-diamond-fix"
  );
}

