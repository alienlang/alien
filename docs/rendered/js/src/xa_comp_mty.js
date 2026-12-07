// [Alien pure view (js) | 87 fns, 0 structs | 0 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s) => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
const al_str = (x) => (typeof x === "symbol" ? (Symbol.keyFor(x) ?? x.description ?? "") : (x === null ? "nil" : (x === true ? "t" : (x === false ? "nil" : String(x))))); // str: symbols by name, nil/bool as nil/t, integers without n
const al_truthy = (x) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)
const al_bool = (x) => (x ? true : null); // Alien predicates return true or null (nil)
const al_or = (a, b) => (al_truthy(a) ? a : b()); // Alien `or`: first non-nil operand
const al_eq = (a, b) => (a === b ? true : null); // eq: identity (numbers by value; returns true or null)
function al_equal(a, b) { // equal: structural; returns true or null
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
function al_bytes(s) { // UTF-8 bytes of a string; a lone surrogate U+DC80..U+DCFF stands for the raw byte 0x80..0xFF
  const out = [];
  for (const ch of s) {
    const c = ch.codePointAt(0);
    if (c >= 0xDC80 && c <= 0xDCFF) out.push(c - 0xDC00);
    else for (const b of new TextEncoder().encode(ch)) out.push(b);
  }
  return Uint8Array.from(out);
}
function al_idx(i) { // integer index (BigInt) -> JS Number for array/string access; a float index is an error as in Alien
  if (typeof i !== "bigint") throw new TypeError("index must be an integer");
  return Number(i);
}
function al_at(v, i) { // at: string -> byte code; negative i counts from the end (out of range raises as for vec; a list `at` yields nil)
  if (v === null) return null;
  const b = typeof v === "string" ? al_bytes(v) : v; // strings are byte strings (UTF-8)
  const k = i < 0 ? b.length + al_idx(i) : al_idx(i);
  if (k < 0 || k >= b.length) throw new Error("Index out of bounds");
  return (b instanceof Uint8Array || b instanceof Int32Array) ? BigInt(b[k]) : b[k]; // integer-typed arrays hold Numbers: widen to BigInt
}
function al_len(v) { // len: strings are byte strings (UTF-8 byte count), vectors by element count (BigInt)
  return BigInt(typeof v === "string" ? al_bytes(v).length : (v instanceof Map ? v.size : v.length));
}
function al_sub(s, i, j) { // sub: byte-string slice. APPROXIMATE: a cut inside a multi-byte character decodes to U+FFFD (JS strings cannot hold raw bytes)
  if (typeof s !== "string") return s.slice(al_idx(i), al_idx(j));
  return new TextDecoder().decode(al_bytes(s).slice(al_idx(i), al_idx(j)));
}
function al_vec_ref(v, i) { // negative i counts from the end; out of range is an error
  const k = i < 0 ? v.length + al_idx(i) : al_idx(i);
  if (k < 0 || k >= v.length) throw new Error("Index out of bounds");
  return (v instanceof Uint8Array || v instanceof Int32Array) ? BigInt(v[k]) : v[k]; // integer-typed arrays hold Numbers: widen to BigInt
}

/** Marker spec heads the checker types itself. */
function xaMtySpecP(q) {
  return (
    pairp(q)
      ? (
        symbolp(head(q))
          ? (
            (!(head(q) === null))
              ? xaStrIn(
                al_str(head(q)),
                "__xa_many",
                "__xa_mty",
                "__xa_msrc",
                "__xa_mexh",
                "__xa_nn",
                "__xa_mdflt",
                "__xa_mfld",
                "__xa_mchk"
              )
              : null
          )
          : null
      )
      : null
  );
}

/** Spec of a Wave-T18 marker `(__xa_uniq nil e nil (quote spec))` given its argument list, else nil. */
function xaMtyMarkerSpec(args) {
  if ((pairp(args) &&
    (head(args) === null) &&
    pairp(tail(args)) &&
    pairp(tail(tail(args))) &&
    (nth(2n, args) === null) &&
    pairp(tail(tail(tail(args)))) &&
    (tail(tail(tail(tail(args)))) === null))) {
    const q = nth(3n, args);
    if ((pairp(q) &&
      al_equal(head(q), sym("quote")) &&
      pairp(tail(q)) &&
      al_truthy(xaMtySpecP(nth(1n, q))))) {
      return nth(1n, q);
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/**
 * True for a marker whose wrapped code the legacy mono pass types as written (a typed match chain or a field
 * default); the other markers wrap compiler reads the legacy pass leaves unknown.
 */
function xaMtyLegacyInnerP(args) {
  const spec = xaMtyMarkerSpec(args);
  return (pairp(spec) ? xaStrIn(al_str(head(spec)), "__xa_mexh", "__xa_mdflt") : null);
}

/** Explicit-stack flattening of a type into its members: `or` and `?` are spread, `?` adds `"nil"`; `any` is nil. */
function xaMtyMembersLoop(stk, subst, acc) {
  if ((stk === null)) {
    return reverse(acc);
  } else {
    const d = xaGtypDeref(head(stk), subst);
    const rem = tail(stk);
    if ((pairp(d) && al_equal(head(d), "?"))) {
      return xaMtyMembersLoop(cons(nth(1n, d), cons("nil", rem)), subst, acc);
    } else if ((pairp(d) && al_equal(head(d), "or") && pairp(nth(1n, d)))) {
      return xaMtyMembersLoop(xaAppendFast(nth(1n, d), rem), subst, acc);
    } else if (al_truthy(xaGtypOrMemberP(d, acc))) {
      return xaMtyMembersLoop(rem, subst, acc);
    } else {
      return xaMtyMembersLoop(rem, subst, cons(d, acc));
    }
  }
}

/** Members of type `t0`. */
function xaMtyMembers(t0, subst) {
  return xaMtyMembersLoop([t0], subst, null);
}

/** Nominal (struct or ADT) name a member denotes, else nil. */
function xaMtyNom(m) {
  if ((stringp(m) && al_truthy(xaTypIsStructP(m)))) {
    return al_sub(m, 7n, al_len(m));
  } else if ((pairp(m) &&
    al_equal(head(m), "g") &&
    stringp(nth(1n, m)) &&
    (xaGtrecNameP(nth(1n, m)) === null) &&
    (xaStrIn(nth(1n, m), "vec", "list", "pvec", "map", "pair", "tuple", "pid", "future") === null))) {
    return nth(1n, m);
  } else {
    return null;
  }
}

/** Variant classes `"D:<variant>"` of an ADT's raw variant list. */
function xaMtyVarClasses(rawvars, acc) {
  if ((rawvars === null)) {
    return reverse(acc);
  } else {
    const v = head(rawvars);
    return xaMtyVarClasses(tail(rawvars), cons(("D:" + stringDowncase(al_str((pairp(v) ? head(v) : v)))), acc));
  }
}

/** Classes of a nominal: one per variant for an ADT, `"S"` for a struct. */
function xaMtyNomClasses(nm, st0) {
  const tm = xaSbGetVal((" ?typmeta:" + nm), st0);
  if ((pairp(tm) && al_truthy(nth(3n, tm)))) {
    return xaMtyVarClasses(nth(2n, tm), null);
  } else {
    return ["S"];
  }
}

/** Classes a base-type string occupies. */
function xaMtyBaseClasses(m, st0) {
  if (al_truthy(xaNtCodeP(m))) {
    return xaMtyNtClasses(xaNtCodeName(m), st0);
  } else if (al_truthy(xaStrIn(m, "i64", "fixnum"))) {
    return ["FIX"];
  } else if (al_truthy(xaStrIn(m, "int", "integer"))) {
    return ["FIX", "BIG"];
  } else if (al_truthy(xaStrIn(m, "num", "number"))) {
    return ["FIX", "BIG", "F64"];
  } else if (al_equal(m, "f64")) {
    return ["F64"];
  } else if (al_equal(m, "str")) {
    return ["STR"];
  } else if (al_equal(m, "sym")) {
    return ["SYM", "T"];
  } else if (al_truthy(xaSymLitP(m))) {
    return [("SYM:" + xaSymLitName(m))];
  } else if (al_equal(m, "bool")) {
    return ["T", "NIL"];
  } else if (al_equal(m, "nil")) {
    return ["NIL"];
  } else if (al_equal(m, "list")) {
    return ["NIL", "PAIR"];
  } else if (al_equal(m, "pair")) {
    return ["PAIR"];
  } else if (al_truthy(xaStrIn(m, "vec", "tuple"))) {
    return ["VEC"];
  } else if (al_equal(m, "pvec")) {
    return ["PVEC"];
  } else if (al_equal(m, "map")) {
    return ["MAP"];
  } else if (al_truthy(xaTypIsStructP(m))) {
    return xaMtyNomClasses(al_sub(m, 7n, al_len(m)), st0);
  } else {
    return [("K:" + m)];
  }
}

/** Classes of a newtype member: those of its erased base (a newtype has no runtime identity of its own). */
function xaMtyNtClasses(n, st0) {
  const c = xaNteNameCode(n, st0);
  if (al_equal(c, 0n)) {
    return ["ANY"];
  } else if (al_equal(c, 1n)) {
    return xaMtyBaseClasses("i64", st0);
  } else if (stringp(c)) {
    return xaMtyBaseClasses(c, st0);
  } else {
    return ["ANY"];
  }
}

/** Whether newtype pattern member `n` may accept class `cls`: exactly when its erased base's test does. */
function xaMtyNtMayP(n, m, cls, cx) {
  const c = xaNteNameCode(n, nth(1n, cx));
  if (al_equal(c, 0n)) {
    return true;
  } else if (al_equal(c, 1n)) {
    return xaMtyStrMayP("i64", m, cls, cx);
  } else if (stringp(c)) {
    return xaMtyStrMayP(c, m, cls, cx);
  } else {
    return true;
  }
}

/** Runtime classes of one member; unknown and parametric members are `"ANY"`. */
function xaMtyClasses(m, st0) {
  if ((m === null)) {
    return ["ANY"];
  } else if (stringp(m)) {
    return xaMtyBaseClasses(m, st0);
  } else if ((pairp(m) && al_equal(head(m), "g"))) {
    const nm = nth(1n, m);
    if ((!(xaNtRep(nm, st0) === null))) {
      return xaMtyNtClasses(nm, st0);
    } else if (al_truthy(xaGtrecNameP(nm))) {
      return ["R"];
    } else if (al_equal(nm, "list")) {
      return ["NIL", "PAIR"];
    } else if (al_equal(nm, "pair")) {
      return ["PAIR"];
    } else if (al_truthy(xaStrIn(nm, "vec", "tuple"))) {
      return ["VEC"];
    } else if (al_equal(nm, "pvec")) {
      return ["PVEC"];
    } else if (al_equal(nm, "map")) {
      return ["MAP"];
    } else if (al_truthy(xaStrIn(nm, "pid", "future"))) {
      return [("K:" + nm)];
    } else {
      return xaMtyNomClasses(nm, st0);
    }
  } else if ((pairp(m) && al_equal(head(m), "h"))) {
    if (al_equal(nth(1n, m), "vec")) {
      return ["VEC"];
    } else {
      return ["NIL", "PAIR"];
    }
  } else if ((pairp(m) && al_equal(head(m), "fn"))) {
    return ["K:fn"];
  } else {
    return ["ANY"];
  }
}

/** Atoms `(index . class)` of members `ms`. */
function xaMtyAtoms(ms, i, st0, acc) {
  if ((ms === null)) {
    return reverse(acc);
  } else {
    return xaMtyAtoms(tail(ms), (i + 1n), st0, xaMtyAtomsOf(xaMtyClasses(head(ms), st0), i, acc));
  }
}

/** Prepends one member's atoms. */
function xaMtyAtomsOf(cs, i, acc) {
  if ((cs === null)) {
    return acc;
  } else {
    return xaMtyAtomsOf(tail(cs), i, cons(cons(i, head(cs)), acc));
  }
}

/** True when an atom list holds an `"ANY"` atom. */
function xaMtyHasAnyP(atoms) {
  if ((atoms === null)) {
    return null;
  } else if (al_equal(tail(head(atoms)), "ANY")) {
    return true;
  } else {
    return xaMtyHasAnyP(tail(atoms));
  }
}

/** True when string `s` starts with `pfx`. */
function xaMtyPfxP(s, pfx) {
  return (stringp(s) ? ((al_len(s) >= al_len(pfx)) ? stringEqAt(s, 0n, pfx) : null) : null);
}

/**
 * Evaluates a raw pattern type into `(term . refined-p)`; the expander wraps types naming a refined alias in
 * `(__xa_refined T)` because refinement aliases are erased to their base before this point.
 */
function xaMtyTyTerm(rawt, cx) {
  if (al_equal(xaMpatHn(rawt), "__xa_refined")) {
    return cons(xaGtypRawEval(nth(1n, rawt), nth(2n, cx), nth(1n, cx), null), true);
  } else {
    return cons(xaGtypRawEval(rawt, nth(2n, cx), nth(1n, cx), null), null);
  }
}

/**
 * True when member `m` is statically a subtype of `tm`. `any` is never a subtype of a narrower type, and neither is a
 * member with an `any` hole (`(vec any)`, `(fn (any) i64)`) unless it equals `tm`: gradual unification would accept
 * it, but the runtime test checks no element, so the pattern would launder `any` into the narrower type.
 */
function xaMtySubP(m, tm, cx) {
  if ((tm === null)) {
    return true;
  } else if ((m === null)) {
    return null;
  } else if (al_equal(m, tm)) {
    return true;
  } else if (al_truthy(xaMtyHolesP([m], nth(0n, cx), 0n))) {
    return null;
  } else {
    return al_bool((!(head(xaGtypUnifyOne(m, tm, nth(3n, cx))) === null)));
  }
}

/**
 * True when a type term holds an `any` (nil) or unresolved variable slot below its top level, or is a bare container
 * (`vec`, `list`, `map`, `fn`, ...) whose elements are unknown.
 */
function xaMtyHolesP(stk, subst, n) {
  if (((stk === null) || (n > 4096n))) {
    return null;
  } else {
    const d = xaGtypDeref(head(stk), subst);
    const rem = tail(stk);
    if ((pairp(d) && al_truthy(xaStrIn(head(d), "g", "h")) && pairp(tail(d)) && pairp(tail(tail(d))))) {
      if (al_truthy(xaMpatMemberEqualP(null, nth(2n, d)))) {
        return true;
      } else {
        return xaMtyHolesP(xaAppendFast(nth(2n, d), rem), subst, (n + 1n));
      }
    } else if ((pairp(d) && al_equal(head(d), "fn"))) {
      if ((al_truthy(xaMpatMemberEqualP(null, nth(1n, d))) || (nth(2n, d) === null))) {
        return true;
      } else {
        return xaMtyHolesP(cons(nth(2n, d), xaAppendFast(nth(1n, d), rem)), subst, (n + 1n));
      }
    } else if ((pairp(d) && al_truthy(xaStrIn(head(d), "?", "or")))) {
      return xaMtyHolesP(xaAppendFast(xaMtyMembers(d, subst), rem), subst, (n + 1n));
    } else if ((pairp(d) && al_equal(head(d), "uv"))) {
      return true;
    } else if ((stringp(d) &&
      al_truthy(xaStrIn(d, "vec", "list", "map", "pvec", "pair", "tuple", "fn", "pid", "future")))) {
      return true;
    } else {
      return xaMtyHolesP(rem, subst, (n + 1n));
    }
  }
}

/** True when a type carries an effect claim of either polarity (what a runtime test cannot check). */
function xaMtyClaimP(t0, subst) {
  return al_or(
    xaGtypEffClaimPolP([cons(t0, true)], subst, 0n),
    () => xaGtypEffClaimPolP([cons(t0, null)], subst, 0n)
  );
}

/**
 * Explicit-stack exactness: passing the emitted test implies membership. Scalars, strict `bool`, singletons,
 * `any`, bare containers and monomorphic nominals are exact; records are exact when closed or anonymously open
 * with exact fields; parameterized types and row-variable records are not.
 */
function xaMtyExactLoop(stk, cx) {
  if ((stk === null)) {
    return true;
  } else {
    const d = xaGtypDeref(head(stk), nth(0n, cx));
    const rem = tail(stk);
    if ((d === null)) {
      return xaMtyExactLoop(rem, cx);
    } else if ((pairp(d) && (al_equal(head(d), "?") || al_equal(head(d), "or")))) {
      return xaMtyExactLoop(xaAppendFast(xaMtyMembers(d, nth(0n, cx)), rem), cx);
    } else if (al_truthy(xaNtCodeP(d))) {
      return null;
    } else if ((pairp(d) && al_equal(head(d), "g") && (!(xaNtRep(nth(1n, d), nth(1n, cx)) === null)))) {
      return null;
    } else if (stringp(d)) {
      if (al_truthy(xaTypIsStructP(d))) {
        const tm = xaSbGetVal((" ?typmeta:" + al_sub(d, 7n, al_len(d))), nth(1n, cx));
        if (((tm === null) || al_equal(nth(0n, tm), 0n))) {
          return xaMtyExactLoop(rem, cx);
        } else {
          return null;
        }
      } else {
        return xaMtyExactLoop(rem, cx);
      }
    } else if ((pairp(d) && al_equal(head(d), "g") && al_truthy(xaGtrecNameP(nth(1n, d))))) {
      const fv = xaGtrecFlat(d, nth(0n, cx));
      if ((xaGtrecFRow(fv) === null)) {
        return xaMtyExactLoop(xaMtyFieldTypes(xaGtrecFFields(fv), rem), cx);
      } else {
        return null;
      }
    } else {
      return null;
    }
  }
}

/** Pushes the types of record fields onto a worklist. */
function xaMtyFieldTypes(fs, rem) {
  if ((fs === null)) {
    return rem;
  } else {
    return xaMtyFieldTypes(tail(fs), cons(nth(2n, head(fs)), rem));
  }
}

/** Exactness of a pattern type term (claims make any type inexact). */
function xaMtyExactP(tm, refined, cx) {
  return (
    (refined === null)
      ? ((xaMtyClaimP(tm, nth(0n, cx)) === null) ? xaMtyExactLoop([tm], cx) : null)
      : null
  );
}

/** Classes the plain-vector predicate `vecp` passes. */
function xaMtyVecpClsP(cls) {
  return (
    al_equal(cls, "VEC")
      ? true
      : (al_equal(cls, "S") ? true : (al_equal(cls, "PVEC") ? true : xaMtyPfxP(cls, "D:")))
  );
}

/**
 * True when a vector member's slot 0 may hold a nominal header (a struct's tag symbol or an ADT's integer tag), so a
 * forged nominal value may hide in it.
 */
function xaMtyVecSymP(m, subst) {
  if (stringp(m)) {
    return true;
  } else if ((pairp(m) && al_equal(head(m), "g") && pairp(nth(2n, m)))) {
    const e = xaGtypDeref(head(nth(2n, m)), subst);
    return (
      (e === null)
        ? true
        : al_or(
          xaStrIn(e, "sym", "i64", "fixnum", "int", "integer", "num", "number"),
          () => al_or(xaSymLitP(e), () => (pairp(e) ? xaStrIn(head(e), "or", "?", "tp", "uv") : null))
        )
    );
  } else {
    return true;
  }
}

/** Nominal predicate inclusion: the nominal's own atoms, plus symbol-admitting plain vectors (forgeries). */
function xaMtyNomMayP(nm, m, cls, cx) {
  return al_or(
    (al_equal(cls, "VEC") ? xaMtyVecSymP(m, nth(0n, cx)) : null),
    () => (al_equal(xaMtyNom(m), nm) ? (al_equal(cls, "S") ? true : xaMtyPfxP(cls, "D:")) : null)
  );
}

/** Predicate inclusion for a base-type string member `tm` of a pattern type. */
function xaMtyStrMayP(tm, m, cls, cx) {
  if (al_truthy(xaNtCodeP(tm))) {
    return xaMtyNtMayP(xaNtCodeName(tm), m, cls, cx);
  } else if (al_truthy(xaStrIn(tm, "i64", "fixnum"))) {
    return al_equal(cls, "FIX");
  } else if (al_truthy(xaStrIn(tm, "int", "integer"))) {
    return xaStrIn(cls, "FIX", "BIG");
  } else if (al_truthy(xaStrIn(tm, "num", "number"))) {
    return xaStrIn(cls, "FIX", "BIG", "F64");
  } else if (al_equal(tm, "f64")) {
    return al_equal(cls, "F64");
  } else if (al_equal(tm, "str")) {
    return al_equal(cls, "STR");
  } else if (al_equal(tm, "sym")) {
    return (al_equal(cls, "SYM") ? true : (al_equal(cls, "T") ? true : xaMtyPfxP(cls, "SYM:")));
  } else if (al_truthy(xaSymLitP(tm))) {
    return (al_equal(cls, "SYM") || al_equal(cls, ("SYM:" + xaSymLitName(tm))));
  } else if (al_equal(tm, "bool")) {
    return xaStrIn(cls, "T", "NIL");
  } else if (al_equal(tm, "nil")) {
    return al_equal(cls, "NIL");
  } else if (al_equal(tm, "list")) {
    return xaStrIn(cls, "NIL", "PAIR");
  } else if (al_equal(tm, "pair")) {
    return al_equal(cls, "PAIR");
  } else if (al_truthy(xaStrIn(tm, "vec", "tuple"))) {
    return xaMtyVecpClsP(cls);
  } else if (al_equal(tm, "pvec")) {
    return al_equal(cls, "PVEC");
  } else if (al_equal(tm, "map")) {
    return xaStrIn(cls, "MAP", "R");
  } else if (al_truthy(xaTypIsStructP(tm))) {
    return xaMtyNomMayP(al_sub(tm, 7n, al_len(tm)), m, cls, cx);
  } else {
    return al_equal(cls, ("K:" + tm));
  }
}

/**
 * True when a record type member `tm` and a record member `m` are provably disjoint: a closed side lacks a key the
 * other requires, or a shared key carries two different singleton symbol types.
 */
function xaMtyRecsDisjointP(tm, m, cx) {
  const a = xaGtrecFlat(tm, nth(0n, cx));
  const b = xaGtrecFlat(m, nth(0n, cx));
  return al_or(
    xaMtyLacksReqP(xaGtrecFFields(a), b),
    () => al_or(
      xaMtyLacksReqP(xaGtrecFFields(b), a),
      () => xaMtySingClashP(xaGtrecFFields(a), xaGtrecFFields(b), nth(0n, cx))
    )
  );
}

/** True when closed record view `fv` lacks a key that field list `fs` requires. */
function xaMtyLacksReqP(fs, fv) {
  if (al_truthy(xaGtrecFOpen(fv))) {
    return null;
  } else if ((fs === null)) {
    return null;
  } else if ((al_truthy(nth(1n, head(fs))) && (xaGtrecField(xaGtrecFFields(fv), head(head(fs))) === null))) {
    return true;
  } else {
    return xaMtyLacksReqP(tail(fs), fv);
  }
}

/** True when some key of `as` and `bs` has two different singleton symbol types. */
function xaMtySingClashP(as, bs, subst) {
  if ((as === null)) {
    return null;
  } else {
    const f = head(as);
    const g = xaGtrecField(bs, head(f));
    const x = xaGtypDeref(nth(2n, f), subst);
    const y = ((g === null) ? null : xaGtypDeref(nth(2n, g), subst));
    if ((al_truthy(xaSymLitP(x)) && al_truthy(xaSymLitP(y)) && (!(al_equal(x, y))))) {
      return true;
    } else {
      return xaMtySingClashP(tail(as), bs, subst);
    }
  }
}

/** Predicate inclusion for one member `tm` of a pattern type against atom `(m . cls)`. */
function xaMtyTmMayP(tm, m, cls, cx) {
  if (al_truthy(xaTrdynMtyOpaqueP(tm, m))) {
    return xaMtyErr(cx, ("dyn values are opaque; call a trait method of " + xaTrdynMtyTrait(m)));
  } else if ((tm === null)) {
    return true;
  } else if (al_equal(cls, "ANY")) {
    return true;
  } else if (stringp(tm)) {
    return xaMtyStrMayP(tm, m, cls, cx);
  } else if ((pairp(tm) && al_equal(head(tm), "g"))) {
    const nm = nth(1n, tm);
    if (al_truthy(xaGtrecNameP(nm))) {
      return (
        al_equal(cls, "MAP") ||
        (al_equal(cls, "R") && al_bool((xaMtyRecsDisjointP(tm, m, cx) === null)))
      );
    } else if (al_equal(nm, "list")) {
      return xaStrIn(cls, "NIL", "PAIR");
    } else if (al_equal(nm, "pair")) {
      return al_equal(cls, "PAIR");
    } else if (al_truthy(xaStrIn(nm, "vec", "tuple"))) {
      return xaMtyVecpClsP(cls);
    } else if (al_equal(nm, "pvec")) {
      return al_equal(cls, "PVEC");
    } else if (al_equal(nm, "map")) {
      return xaStrIn(cls, "MAP", "R");
    } else if (al_truthy(xaStrIn(nm, "pid", "future"))) {
      return al_equal(cls, ("K:" + nm));
    } else if ((!(xaNtRep(nm, nth(1n, cx)) === null))) {
      return xaMtyNtMayP(nm, m, cls, cx);
    } else {
      return xaMtyNomMayP(nm, m, cls, cx);
    }
  } else if ((pairp(tm) && al_equal(head(tm), "fn"))) {
    return al_equal(cls, "K:fn");
  } else {
    return true;
  }
}

/**
 * True when every value of atom `(m . cls)` passes member `tm`'s test and is a value of `tm` (`ex`: the whole
 * pattern type is exact).
 */
function xaMtyTmCoversP(tm, m, cls, ex, cx) {
  if ((tm === null)) {
    return true;
  } else if (al_equal(cls, "ANY")) {
    return null;
  } else if ((xaMtyTmMayP(tm, m, cls, cx) === null)) {
    return null;
  } else if (al_equal(cls, "R")) {
    return xaMtySubP(m, tm, cx);
  } else if ((al_equal(cls, "VEC") && (!(xaMtyNom(tm) === null)))) {
    return null;
  } else if ((al_equal(cls, "MAP") &&
    pairp(tm) &&
    al_equal(head(tm), "g") &&
    al_truthy(xaGtrecNameP(nth(1n, tm))))) {
    return null;
  } else {
    return (al_truthy(ex) ? ex : xaMtySubP(m, tm, cx));
  }
}

/** True when some member of `tms` satisfies `xa-mty-tm-may-p`. */
function xaMtyTmsMayP(tms, m, cls, cx) {
  if ((tms === null)) {
    return null;
  } else if (al_truthy(xaMtyTmMayP(head(tms), m, cls, cx))) {
    return true;
  } else {
    return xaMtyTmsMayP(tail(tms), m, cls, cx);
  }
}

/** True when some member of `tms` covers the atom. */
function xaMtyTmsCoversP(tms, m, cls, ex, cx) {
  if ((tms === null)) {
    return null;
  } else if (al_truthy(xaMtyTmCoversP(head(tms), m, cls, ex, cx))) {
    return true;
  } else {
    return xaMtyTmsCoversP(tail(tms), m, cls, ex, cx);
  }
}

/** `(members . exact-p)` of a raw pattern type. */
function xaMtyTyInfo(rawt, cx) {
  const tr = xaMtyTyTerm(rawt, cx);
  return cons(xaMtyMembers(head(tr), nth(0n, cx)), xaMtyExactP(head(tr), tail(tr), cx));
}

/** True when a record pattern summary (fields `fs`, closed flag) can never match record member `m`. */
function xaMtyPatRecDisjointP(closed, fs, m, cx) {
  const fv = xaGtrecFlat(m, nth(0n, cx));
  return al_or(
    (al_truthy(closed) ? xaMtyOmitsReqP(xaGtrecFFields(fv), fs) : null),
    () => xaMtyPatKeyClashP(fs, fv, cx)
  );
}

/** True when a closed pattern's field summaries `fs` omit a required key of record fields `rfs`. */
function xaMtyOmitsReqP(rfs, fs) {
  if ((rfs === null)) {
    return null;
  } else if ((al_truthy(nth(1n, head(rfs))) && (assoc(head(head(rfs)), fs) === null))) {
    return true;
  } else {
    return xaMtyOmitsReqP(tail(rfs), fs);
  }
}

/**
 * True when a required pattern key is missing from a closed record, or a singleton literal sub-pattern meets a
 * different singleton field type.
 */
function xaMtyPatKeyClashP(fs, fv, cx) {
  if ((fs === null)) {
    return null;
  } else {
    const pf = head(fs);
    const rf = xaGtrecField(xaGtrecFFields(fv), head(pf));
    const sub = nth(2n, pf);
    const ft = ((rf === null) ? null : xaGtypDeref(nth(2n, rf), nth(0n, cx)));
    if (((rf === null) && (xaGtrecFOpen(fv) === null) && al_equal(nth(1n, pf), "req"))) {
      return true;
    } else if ((al_equal(head(sub), "sym") &&
      al_truthy(xaSymLitP(ft)) &&
      (!(al_equal(ft, ("sym:" + nth(1n, sub))))))) {
      return true;
    } else {
      return xaMtyPatKeyClashP(tail(fs), fv, cx);
    }
  }
}

/** Raises a checker diagnostic in the current function. */
function xaMtyErr(cx, msg) {
  throw new Error(("Type error in " + (nth(4n, cx) + (": " + msg))));
}

/** Display of a raw pattern type (a refined alias shows its own name). */
function xaMtyRawDisp(rawt) {
  if ((al_equal(xaMpatHn(rawt), "__xa_refined") && pairp(tail(tail(rawt))) && stringp(nth(2n, rawt)))) {
    return nth(2n, rawt);
  } else {
    return formatSexp(rawt);
  }
}

/** Display of a checker type term. */
function xaMtyFmt(t0, cx) {
  if ((t0 === null)) {
    return "any";
  } else {
    return xaGtypFmtEval(t0, nth(0n, cx), null);
  }
}

/** Predicate inclusion for a literal pattern of kind `k`. */
function xaMtyLitMayP(k, cls) {
  if (al_equal(k, "str")) {
    return al_equal(cls, "STR");
  } else if (al_equal(k, "fix")) {
    return al_equal(cls, "FIX");
  } else if (al_equal(k, "big")) {
    return al_equal(cls, "BIG");
  } else if (al_equal(k, "f64")) {
    return al_equal(cls, "F64");
  } else if (al_equal(k, "vec")) {
    return xaMtyVecpClsP(cls);
  } else {
    return true;
  }
}

/** True when some summary of `ss` may match the atom. */
function xaMtySumsMayP(ss, m, cls, cx) {
  if ((ss === null)) {
    return null;
  } else if (al_truthy(xaMtySumMayP(head(ss), m, cls, cx))) {
    return true;
  } else {
    return xaMtySumsMayP(tail(ss), m, cls, cx);
  }
}

/** True when a value of atom `(m . cls)` may match an arm with summary `s`. */
function xaMtySumMayP(s, m, cls, cx) {
  const k = head(s);
  if (al_equal(k, "or")) {
    return xaMtySumsMayP(nth(1n, s), m, cls, cx);
  } else if (al_equal(k, "w")) {
    return true;
  } else if (al_equal(cls, "ANY")) {
    return true;
  } else if (al_equal(k, "nil")) {
    return al_equal(cls, "NIL");
  } else if (al_equal(k, "t")) {
    return al_equal(cls, "T");
  } else if (al_equal(k, "sym")) {
    return (al_equal(cls, "SYM") || al_equal(cls, ("SYM:" + nth(1n, s))));
  } else if (al_equal(k, "lit")) {
    return xaMtyLitMayP(nth(1n, s), cls);
  } else if (al_equal(k, "pair")) {
    return al_equal(cls, "PAIR");
  } else if (al_equal(k, "vec")) {
    return xaMtyVecpClsP(cls);
  } else if (al_equal(k, "ty")) {
    return xaMtyTmsMayP(head(xaMtyTyInfo(nth(1n, s), cx)), m, cls, cx);
  } else if (al_equal(k, "rec")) {
    return (
      al_equal(cls, "MAP") ||
      (al_equal(cls, "R") && al_bool((xaMtyPatRecDisjointP(nth(1n, s), nth(2n, s), m, cx) === null)))
    );
  } else if (al_equal(k, "var")) {
    return al_or(
      (al_equal(cls, "VEC") ? xaMtyVecSymP(m, nth(0n, cx)) : null),
      () => (al_equal(cls, ("D:" + nth(2n, s))) && al_equal(xaMtyNom(m), nth(1n, s)))
    );
  } else if (al_equal(k, "struct")) {
    return al_or(
      (al_equal(cls, "VEC") ? xaMtyVecSymP(m, nth(0n, cx)) : null),
      () => (al_equal(cls, "S") && al_equal(xaMtyNom(m), nth(1n, s)))
    );
  } else {
    return true;
  }
}

/** True when some summary of `ss` covers the atom. */
function xaMtySumsCoversP(ss, m, cls, cx) {
  if ((ss === null)) {
    return null;
  } else if (al_truthy(xaMtySumCoversP(head(ss), m, cls, cx))) {
    return true;
  } else {
    return xaMtySumsCoversP(tail(ss), m, cls, cx);
  }
}

/** True when every value of atom `(m . cls)` matches an (unguarded) arm with summary `s`. */
function xaMtySumCoversP(s, m, cls, cx) {
  const k = head(s);
  if (al_equal(k, "or")) {
    return xaMtySumsCoversP(nth(1n, s), m, cls, cx);
  } else if (al_equal(k, "w")) {
    return true;
  } else if (al_equal(k, "nil")) {
    return al_equal(cls, "NIL");
  } else if (al_equal(k, "t")) {
    return al_equal(cls, "T");
  } else if (al_equal(k, "sym")) {
    return al_equal(cls, ("SYM:" + nth(1n, s)));
  } else if (al_equal(k, "pair")) {
    return (al_truthy(nth(1n, s)) ? al_equal(cls, "PAIR") : null);
  } else if (al_equal(k, "ty")) {
    return (
      al_truthy(nth(2n, s))
        ? (() => {
          const ti = xaMtyTyInfo(nth(1n, s), cx);
          return xaMtyTmsCoversP(head(ti), m, cls, tail(ti), cx);
        })()
        : null
    );
  } else if (al_equal(k, "rec")) {
    return xaMtyRecCoversP(nth(1n, s), nth(2n, s), m, cls, cx);
  } else if (al_equal(k, "var")) {
    return (
      al_truthy(nth(3n, s))
        ? (al_equal(cls, ("D:" + nth(2n, s))) && al_equal(xaMtyNom(m), nth(1n, s)))
        : null
    );
  } else if (al_equal(k, "struct")) {
    return (al_truthy(nth(2n, s)) ? (al_equal(cls, "S") && al_equal(xaMtyNom(m), nth(1n, s))) : null);
  } else {
    return null;
  }
}

/** True when a record field sub-pattern summary accepts every value of field type `ft`. */
function xaMtySubOkP(sub, ft, cx) {
  const d = xaGtypDeref(ft, nth(0n, cx));
  if (al_equal(head(sub), "w")) {
    return true;
  } else if (al_equal(head(sub), "sym")) {
    return al_equal(d, ("sym:" + nth(1n, sub)));
  } else if (al_equal(head(sub), "nil")) {
    return al_equal(d, "nil");
  } else if (al_equal(head(sub), "rec")) {
    return (al_truthy(xaGtrecTermP(d)) ? xaMtyRecCoversP(nth(1n, sub), nth(2n, sub), d, "R", cx) : null);
  } else if (al_equal(head(sub), "ty")) {
    return (al_truthy(nth(2n, sub)) ? xaMtyTyCoversAllP(nth(1n, sub), d, cx) : null);
  } else {
    return null;
  }
}

/** True when type pattern `rawt` covers every atom of type `d` (a nested type pattern on a record field). */
function xaMtyTyCoversAllP(rawt, d, cx) {
  const ti = xaMtyTyInfo(rawt, cx);
  const ms = xaMtyMembers(d, nth(0n, cx));
  return xaMtyCoversAtomsP(xaMtyAtoms(ms, 0n, nth(1n, cx), null), ms, head(ti), tail(ti), cx);
}

/** True when every atom is covered by some member of `tms`. */
function xaMtyCoversAtomsP(atoms, ms, tms, ex, cx) {
  if ((atoms === null)) {
    return true;
  } else if (al_truthy(xaMtyTmsCoversP(tms, nth(head(head(atoms)), ms), tail(head(atoms)), ex, cx))) {
    return xaMtyCoversAtomsP(tail(atoms), ms, tms, ex, cx);
  } else {
    return null;
  }
}

/** True when every pattern field summary matches every value of record view `fv`. */
function xaMtyRecFieldsOkP(fs, fv, cx) {
  if ((fs === null)) {
    return true;
  } else {
    const pf = head(fs);
    const mode = nth(1n, pf);
    const rf = xaGtrecField(xaGtrecFFields(fv), head(pf));
    const ok = ((rf === null) ? (
      al_equal(mode, "dflt") ||
      (
        al_equal(mode, "opt") &&
        (
          al_equal(head(nth(2n, pf)), "w") ||
          (al_equal(head(nth(2n, pf)), "nil") && al_bool((xaGtrecFOpen(fv) === null)))
        )
      )
    ) : (al_truthy(nth(1n, rf)) ? xaMtySubOkP(nth(2n, pf), nth(2n, rf), cx) : (al_equal(mode, "req") ? null : (al_equal(mode, "dflt") ? true : (al_equal(head(nth(2n, pf)), "w") && true)))));
    return (al_truthy(ok) ? xaMtyRecFieldsOkP(tail(fs), fv, cx) : null);
  }
}

/** True when every key of record fields `rfs` is listed in pattern fields `fs`. */
function xaMtyAllListedP(rfs, fs) {
  if ((rfs === null)) {
    return true;
  } else if ((assoc(head(head(rfs)), fs) === null)) {
    return null;
  } else {
    return xaMtyAllListedP(tail(rfs), fs);
  }
}

/**
 * Record pattern coverage: a closed pattern listing every key of a closed record, or an open pattern listing only
 * keys the record declares, with irrefutable (or the field's singleton) sub-patterns; `(record &open)` covers maps.
 */
function xaMtyRecCoversP(closed, fs, m, cls, cx) {
  if (al_equal(cls, "MAP")) {
    return (al_bool((!al_truthy(closed))) && al_bool((fs === null)));
  } else if (al_equal(cls, "R")) {
    const fv = xaGtrecFlat(m, nth(0n, cx));
    return (
      al_truthy((
        (!al_truthy(closed))
          ? true
          : ((xaGtrecFOpen(fv) === null) ? xaMtyAllListedP(xaGtrecFFields(fv), fs) : null)
      ))
        ? xaMtyRecFieldsOkP(fs, fv, cx)
        : null
    );
  } else {
    return null;
  }
}

/** Atoms of `atoms` not covered by any summary of `sums`. */
function xaMtyUncovered(atoms, sums, ms, cx, acc) {
  if ((atoms === null)) {
    return reverse(acc);
  } else {
    const a = head(atoms);
    return xaMtyUncovered(tail(atoms), sums, ms, cx, (al_truthy(xaMtySumsCoversP(sums, nth(head(a), ms), tail(a), cx)) ? acc : cons(a, acc)));
  }
}

/** True when summary `s` may match some atom of `atoms`. */
function xaMtyAnyMayP(s, atoms, ms, cx) {
  if ((atoms === null)) {
    return null;
  } else if (al_truthy(xaMtySumMayP(s, nth(head(head(atoms)), ms), tail(head(atoms)), cx))) {
    return true;
  } else {
    return xaMtyAnyMayP(s, tail(atoms), ms, cx);
  }
}

/** Display of an atom for the exhaustiveness diagnostic. */
function xaMtyAtomDisp(a, ms, cx) {
  const cls = tail(a);
  const m = nth(head(a), ms);
  if (al_equal(cls, "FIX")) {
    return "i64";
  } else if (al_equal(cls, "BIG")) {
    return "int outside i64";
  } else if (al_equal(cls, "F64")) {
    return "f64";
  } else if (al_equal(cls, "STR")) {
    return "str";
  } else if (al_equal(cls, "SYM")) {
    return "sym";
  } else if (al_equal(cls, "T")) {
    return "t";
  } else if (al_equal(cls, "NIL")) {
    return "nil";
  } else if (al_equal(cls, "PAIR")) {
    return "non-empty list";
  } else if (al_truthy(xaMtyPfxP(cls, "SYM:"))) {
    return ("'" + al_sub(cls, 4n, al_len(cls)));
  } else if (al_truthy(xaMtyPfxP(cls, "D:"))) {
    return ("variant " + (al_sub(cls, 2n, al_len(cls)) + (" of " + xaMtyFmt(m, cx))));
  } else {
    return xaMtyFmt(m, cx);
  }
}

/** Admissibility (rule 2) of a top-level type pattern against the residual atoms. */
function xaMtyChkAdmissible(s, res, ms, st, cx) {
  const tr = xaMtyTyTerm(nth(1n, s), cx);
  const tms = xaMtyMembers(head(tr), nth(0n, cx));
  const ex = xaMtyExactP(head(tr), tail(tr), cx);
  return xaMtyAdmLoop(res, tms, head(tr), ex, nth(1n, s), ms, st, cx);
}

/** Walks the residual atoms for `xa-mty-chk-admissible`. */
function xaMtyAdmLoop(res, tms, term, ex, rawt, ms, st, cx) {
  if ((res === null)) {
    return true;
  } else {
    const a = head(res);
    const m = nth(head(a), ms);
    const cls = tail(a);
    if ((al_truthy(xaMtyTmsMayP(tms, m, cls, cx)) &&
      (ex === null) &&
      (al_equal(cls, "ANY") || (xaMtySubP(m, term, cx) === null)))) {
      return xaMtyErr(cx, ("type pattern " + (xaMtyRawDisp(rawt) + (" cannot be decided against " + (xaMtyFmt(st, cx) + (": " + (xaMtyFmt(m, cx) + (" passes the same runtime test (match " + (xaMtyFmt(m, cx) + " first or test the elements)")))))))));
    } else {
      return xaMtyAdmLoop(tail(res), tms, term, ex, rawt, ms, st, cx);
    }
  }
}

/** Record members of `ms`. */
function xaMtyRecMembers(ms, acc) {
  if ((ms === null)) {
    return reverse(acc);
  } else if ((pairp(head(ms)) && al_equal(head(head(ms)), "g") && al_truthy(xaGtrecNameP(nth(1n, head(ms)))))) {
    return xaMtyRecMembers(tail(ms), cons(head(ms), acc));
  } else {
    return xaMtyRecMembers(tail(ms), acc);
  }
}

/**
 * Record pattern rules (rule 5) against a scrutinee with exactly one record member `r`: unknown keys and
 * `:opt` on a required key.
 */
function xaMtyChkRecSingle(fs, r, cx) {
  if ((fs === null)) {
    return true;
  } else {
    const pf = head(fs);
    const fv = xaGtrecFlat(r, nth(0n, cx));
    const rf = xaGtrecField(xaGtrecFFields(fv), head(pf));
    if (((rf === null) && (xaGtrecFOpen(fv) === null))) {
      return xaMtyErr(cx, ("record pattern key " + (head(pf) + (" is not a key of " + xaMtyFmt(r, cx)))));
    } else if (((!(rf === null)) && al_truthy(nth(1n, rf)) && (!(al_equal(nth(1n, pf), "req"))))) {
      return xaMtyErr(cx, ("key " + (head(pf) + (" is required in " + (xaMtyFmt(r, cx) + "; drop :opt")))));
    } else {
      return xaMtyChkRecSingle(tail(fs), r, cx);
    }
  }
}

/** Rule 5 for a top-level record arm `i`. */
function xaMtyChkRecArm(s, pat, i, atoms, ms, st, cx) {
  const rms = xaMtyRecMembers(ms, null);
  if ((pairp(rms) &&
    (tail(rms) === null) &&
    (xaMtyHasAnyP(atoms) === null) &&
    al_equal(xaListLen(ms), 1n))) {
    return xaMtyChkRecSingle(nth(2n, s), head(rms), cx);
  } else if ((pairp(rms) && (tail(rms) === null))) {
    return xaMtyChkRecOptOnly(nth(2n, s), head(rms), cx);
  } else {
    return true;
  }
}

/** `:opt` on a key the single record member requires. */
function xaMtyChkRecOptOnly(fs, r, cx) {
  if ((fs === null)) {
    return true;
  } else {
    const pf = head(fs);
    const rf = xaGtrecField(xaGtrecFFields(xaGtrecFlat(r, nth(0n, cx))), head(pf));
    if (((!(rf === null)) && al_truthy(nth(1n, rf)) && (!(al_equal(nth(1n, pf), "req"))))) {
      return xaMtyErr(cx, ("key " + (head(pf) + (" is required in " + (xaMtyFmt(r, cx) + "; drop :opt")))));
    } else {
      return xaMtyChkRecOptOnly(tail(fs), r, cx);
    }
  }
}

/** Reachability (rule 8) and the never-matching arm diagnostic (rule 5). */
function xaMtyChkReach(s, pat, i, res, atoms, ms, st, cx) {
  if (al_truthy(xaMtyAnyMayP(s, res, ms, cx))) {
    return true;
  } else if ((xaMtyAnyMayP(s, atoms, ms, cx) === null)) {
    return xaMtyErr(cx, ("match arm " + (al_str(i) + (" (" + (formatSexp(pat) + (") can never match " + xaMtyFmt(st, cx)))))));
  } else {
    return xaMtyErr(cx, ("unreachable match arm " + (al_str(i) + (" (" + (formatSexp(pat) + "): every value it matches is matched by an earlier arm")))));
  }
}

/** Missing variants recorded by the expander's matrix for data type `d`, or `'all` when `d` has no entry. */
function xaMtyInfoMissing(d, info) {
  if ((info === null)) {
    return sym("all");
  } else if (al_equal(head(head(info)), d)) {
    return nth(2n, head(info));
  } else {
    return xaMtyInfoMissing(d, tail(info));
  }
}

/** Exhaustiveness (rule 7): every residual atom must be covered by the variant matrix, unless an `any` atom exists. */
function xaMtyChkExhaust(res, atoms, ms, st, info, cx) {
  if (al_truthy(xaMtyHasAnyP(atoms))) {
    return true;
  } else if ((res === null)) {
    return true;
  } else {
    const a = head(res);
    const cls = tail(a);
    const miss = (
      al_truthy(xaMtyPfxP(cls, "D:"))
        ? xaMtyInfoMissing(xaMtyNom(nth(head(a), ms)), info)
        : sym("all")
    );
    if (((!(al_eq(miss, sym("all")))) &&
      (xaMpatMemberEqualP(al_sub(cls, 2n, al_len(cls)), miss) === null))) {
      return xaMtyChkExhaust(tail(res), atoms, ms, st, info, cx);
    } else {
      return xaMtyErr(cx, ("non-exhaustive match on " + (xaMtyFmt(st, cx) + (": missing " + xaMtyAtomDisp(a, ms, cx)))));
    }
  }
}

/** Walks the arms of a typed match: admissibility, record rules, reachability, then exhaustiveness. */
function xaMtyArmLoop(arms, i, res, atoms, ms, st, info, cx) {
  if ((arms === null)) {
    return xaMtyChkExhaust(res, atoms, ms, st, info, cx);
  } else {
    const a = head(arms);
    const pat = nth(0n, a);
    const s = nth(1n, a);
    const _adm = (al_equal(head(s), "ty") ? xaMtyChkAdmissible(s, res, ms, st, cx) : true);
    const _rec = (al_equal(head(s), "rec") ? xaMtyChkRecArm(s, pat, i, atoms, ms, st, cx) : true);
    const _reach = (al_truthy(nth(3n, a)) ? true : xaMtyChkReach(s, pat, i, res, atoms, ms, st, cx));
    const nres = (al_truthy(nth(2n, a)) ? res : xaMtyUncovered(res, [s], ms, cx, null));
    return xaMtyArmLoop(tail(arms), (i + 1n), nres, atoms, ms, st, info, cx);
  }
}

/** Analysis of a typed match over scrutinee type `st`. */
function xaMtyAnalyze(st, arms, info, cx) {
  const ms = xaMtyMembers(st, nth(0n, cx));
  const atoms = xaMtyAtoms(ms, 0n, nth(1n, cx), null);
  return xaMtyArmLoop(arms, 1n, atoms, atoms, ms, st, info, cx);
}

/** Analysis context from the checker state and the current `dyn`. */
function xaMtyCx(state, dyn) {
  return [head(dyn), al_vec_ref(state, 3n), al_vec_ref(state, 7n), dyn, al_vec_ref(state, 0n)];
}

/** Distinct member indices of `atoms` whose atom passes `pred` over `(m cls)` (`kind` selects the predicate). */
function xaMtyResIdx(atoms, ms, tms, cx, acc) {
  if ((atoms === null)) {
    return reverse(acc);
  } else {
    const a = head(atoms);
    return xaMtyResIdx(tail(atoms), ms, tms, cx, (
      ((xaMpatMemberEqualP(head(a), acc) === null) &&
        al_truthy(xaMtyTmsMayP(tms, nth(head(a), ms), tail(a), cx)))
        ? cons(head(a), acc)
        : acc
    ));
  }
}

/**
 * Join of candidate types; a `nil` candidate makes the join of the others optional (`str` + `nil` = `(? str)`)
 * rather than leaving it to the gradual join.
 */
function xaMtyJoinAll(ts, dflt, dyn) {
  if (al_truthy(xaMpatMemberEqualP("nil", ts))) {
    const r = xaMtyJoinRaw(xaMtyDropNil(ts, null), "nil", dyn);
    return cons((al_equal(head(r), "nil") ? "nil" : xaGtypMkOpt(head(r))), tail(r));
  } else {
    return xaMtyJoinRaw(ts, dflt, dyn);
  }
}

/** Candidates other than `nil`. */
function xaMtyDropNil(ts, acc) {
  if ((ts === null)) {
    return reverse(acc);
  } else if (al_equal(head(ts), "nil")) {
    return xaMtyDropNil(tail(ts), acc);
  } else {
    return xaMtyDropNil(tail(ts), cons(head(ts), acc));
  }
}

/** Joins a list of types into one `(type . dyn)`; an empty list yields `dflt`. */
function xaMtyJoinRaw(ts, dflt, dyn) {
  if ((ts === null)) {
    return cons(dflt, dyn);
  } else if ((tail(ts) === null)) {
    return cons(head(ts), dyn);
  } else {
    const r = xaGtypJoin2(head(ts), nth(1n, ts), dyn);
    return xaMtyJoinRaw(cons(head(r), tail(tail(ts))), dflt, tail(r));
  }
}

/** Clips each candidate member to the pattern type: a member already a subtype keeps its type, else the type. */
function xaMtyClip(idxs, ms, term, cx, acc) {
  if ((idxs === null)) {
    return reverse(acc);
  } else {
    const m = nth(head(idxs), ms);
    return xaMtyClip(tail(idxs), ms, term, cx, cons(((al_truthy(xaMtySubP(m, term, cx)) || al_truthy(xaMtySameAdtP(m, term, cx))) ? m : term), acc));
  }
}

/**
 * True when member `m` applies the parameterized nominal that a bare `"struct:<n>"` pattern type names (the variant
 * arm of a `(D T)` member): the bare name unifies with no instance, so the member keeps its own type arguments.
 */
function xaMtySameAdtP(m, term, cx) {
  const d = xaGtypDeref(m, nth(0n, cx));
  return (
    stringp(term) &&
    (
      pairp(d) &&
      (
        al_equal(head(d), "g") &&
        (pairp(tail(d)) && (stringp(nth(1n, d)) && al_equal(term, ("struct:" + nth(1n, d)))))
      )
    )
  );
}

/** Residual atoms of type `st` after the prior unguarded arm summaries `pri`, with its members: `(atoms . ms)`. */
function xaMtyResidual(st, pri, cx) {
  const ms = xaMtyMembers(st, nth(0n, cx));
  const atoms = xaMtyAtoms(ms, 0n, nth(1n, cx), null);
  return cons(((pri === null) ? atoms : xaMtyUncovered(atoms, pri, ms, cx, null)), ms);
}

/**
 * Admissibility (rule 2) of a type-pattern marker over the static type `st` of the value it reads (the residual
 * after `priors` at the top of an arm, the projection's type when nested); variant narrowing markers carry a fourth
 * element and are exempt, since their arm's header test decides them.
 */
function xaMtyChkAdmAt(st, spec, cx) {
  const rs = xaMtyResidual(st, nth(2n, spec), cx);
  return xaMtyChkAdmissible(["ty", nth(1n, spec), true], head(rs), tail(rs), st, cx);
}

/**
 * Rule 4 binder type under `(: x T)`: the join of the residual members whose atoms may pass `T`, each clipped to
 * `T`; returns `(type . dyn)`.
 */
function xaMtyBinderType(st, rawt, pri, cx) {
  const tr = xaMtyTyTerm(rawt, cx);
  const term = xaMtyOpenAdt(head(tr), cx);
  const rs = xaMtyResidual(st, pri, cx);
  const tms = xaMtyMembers(term, nth(0n, cx));
  const idxs = xaMtyResIdx(head(rs), tail(rs), tms, cx, null);
  return xaMtyJoinAll(xaMtyClip(idxs, tail(rs), term, cx, null), term, nth(3n, cx));
}

/**
 * A bare `"struct:<n>"` naming a parameterized ADT with no effect parameter becomes `(n ? ...)`, so an `any` member
 * clipped to a variant arm's type still reaches that ADT's accessors; any other type is returned unchanged.
 */
function xaMtyOpenAdt(term, cx) {
  const n = (
    (stringp(term) && (al_len(term) > 7n) && al_equal(al_sub(term, 0n, 7n), "struct:"))
      ? al_sub(term, 7n, al_len(term))
      : ""
  );
  const tm = (al_equal(n, "") ? null : xaSbGetVal((" ?typmeta:" + n), nth(1n, cx)));
  if ((pairp(tm) && (nth(0n, tm) > 0n) && al_truthy(xaMtyNoEffParamsP(nth(1n, tm))))) {
    return ["g", n, xaMtyNils(nth(0n, tm), null)];
  } else {
    return term;
  }
}

/** True when no declared parameter name carries the effect `!` prefix. */
function xaMtyNoEffParamsP(ps) {
  if ((ps === null)) {
    return true;
  } else if ((stringp(head(ps)) && (al_len(head(ps)) > 0n) && al_equal(al_at(head(ps), 0n), 33n))) {
    return null;
  } else {
    return xaMtyNoEffParamsP(tail(ps));
  }
}

/** A list of `n` gradual (`nil`) type arguments. */
function xaMtyNils(n, acc) {
  if ((n > 0n)) {
    return xaMtyNils((n - 1n), cons(null, acc));
  } else {
    return acc;
  }
}

/**
 * Field type of key `k` (mode `req`, `opt`, `dflt`) contributed by one member, or `'none` when it contributes
 * nothing (a closed record lacking the key under `req`/`dflt`, a non-map member); under `opt` such a record
 * contributes `nil`, the value an absent key binds.
 */
function xaMtyMemberField(m, k, mode, cx) {
  if ((m === null)) {
    return null;
  } else if ((pairp(m) && al_equal(head(m), "g") && al_truthy(xaGtrecNameP(nth(1n, m))))) {
    const fv = xaGtrecFlat(m, nth(0n, cx));
    const rf = xaGtrecField(xaGtrecFFields(fv), k);
    if ((rf === null)) {
      if (al_truthy(xaGtrecFOpen(fv))) {
        return null;
      } else if (al_equal(mode, "opt")) {
        return "nil";
      } else {
        return sym("none");
      }
    } else if ((al_equal(mode, "opt") && (nth(1n, rf) === null))) {
      return xaGtypMkOpt(nth(2n, rf));
    } else {
      return nth(2n, rf);
    }
  } else if ((pairp(m) && al_equal(head(m), "g") && al_equal(nth(1n, m), "map") && pairp(tail(nth(2n, m))))) {
    const v = nth(1n, nth(2n, m));
    if (al_equal(mode, "opt")) {
      return xaGtypMkOpt(v);
    } else {
      return v;
    }
  } else if (al_equal(m, "map")) {
    return null;
  } else {
    return sym("none");
  }
}

/** Field types of the residual members (distinct indices) of a record position. */
function xaMtyFieldCands(atoms, ms, k, mode, cx, seen, acc) {
  if ((atoms === null)) {
    return reverse(acc);
  } else {
    const i = head(head(atoms));
    if (al_truthy(xaMpatMemberEqualP(i, seen))) {
      return xaMtyFieldCands(tail(atoms), ms, k, mode, cx, seen, acc);
    } else {
      const ft = xaMtyMemberField(nth(i, ms), k, mode, cx);
      return xaMtyFieldCands(tail(atoms), ms, k, mode, cx, cons(i, seen), (al_eq(ft, sym("none")) ? acc : cons(ft, acc)));
    }
  }
}

/** Rule 4 field type over every record, map and `any` member the position may hold; returns `(type . dyn)`. */
function xaMtyFieldType(st, k, mode, pri, cx) {
  const rs = xaMtyResidual(st, pri, cx);
  return xaMtyJoinAll(xaMtyFieldCands(head(rs), tail(rs), al_str(k), stringDowncase(al_str(mode)), cx, null, null), null, nth(3n, cx));
}

/** Non-`nil` part of a type (for `__xa_nn`). */
function xaMtyNonnil(t0, subst) {
  const d = xaGtypDeref(t0, subst);
  if ((pairp(d) && al_equal(head(d), "?"))) {
    return nth(1n, d);
  } else {
    return d;
  }
}

/** Synchronously types expression `e` in `env`; returns `(type . dyn)`. */
function xaMtySync(e, env, state, dyn) {
  return xaGtypEval(e, env, null, state, dyn);
}

/** Joins the types of several static descriptors (one per `or` alternative); returns `(type . dyn)`. */
function xaMtyMsrc(sdxs, env, state, dyn, acc) {
  if ((sdxs === null)) {
    return xaMtyJoinAll(reverse(acc), null, dyn);
  } else {
    const r = xaMtySync(head(sdxs), env, state, dyn);
    return xaMtyMsrc(tail(sdxs), env, state, tail(r), cons(head(r), acc));
  }
}

/** Types a defaulted field's default against the field type (rule 5 default diagnostic); returns `(type . dyn)`. */
function xaMtyEvalDflt(spec, e, env, state, dyn) {
  const mr = xaMtySync(nth(1n, spec), env, state, dyn);
  const fr = xaMtyFieldType(head(mr), nth(2n, spec), sym("dflt"), nth(3n, spec), xaMtyCx(state, tail(mr)));
  const exp = head(fr);
  const dr = xaMtySync(e, env, state, tail(fr));
  if ((exp === null)) {
    return dr;
  } else if (al_truthy(head(xaGtypUnifyOne(head(dr), exp, tail(dr))))) {
    return cons(exp, tail(dr));
  } else {
    return xaMtyErr(xaMtyCx(state, tail(dr)), ("record pattern default for " + (al_str(nth(2n, spec)) + (" expected " + (xaMtyFmt(exp, xaMtyCx(state, tail(dr))) + (", got " + xaMtyFmt(head(dr), xaMtyCx(state, tail(dr)))))))));
  }
}

/**
 * Evaluates a Wave-T18 marker for the generic checker (dispatched from `xa-gtyp-eval-uniq` before any ADT field
 * marker): binder types come from the spec, never from the wrapped probe read.
 */
function xaMtyEval(spec, args, env, kstk, state, dyn) {
  const hd = al_str(head(spec));
  const e = nth(1n, args);
  if (al_equal(hd, "__xa_many")) {
    return xaGtypCont(null, env, kstk, state, dyn);
  } else if (al_equal(hd, "__xa_nn")) {
    const r = xaMtySync(e, env, state, dyn);
    return xaGtypCont(xaMtyNonnil(head(r), head(tail(r))), env, kstk, state, tail(r));
  } else if (al_equal(hd, "__xa_mty")) {
    const r = xaMtySync(e, env, state, dyn);
    const cx = xaMtyCx(state, tail(r));
    const _adm = (pairp(tail(tail(tail(spec)))) ? true : xaMtyChkAdmAt(head(r), spec, cx));
    const bt = xaMtyBinderType(head(r), nth(1n, spec), nth(2n, spec), cx);
    return xaGtypCont(head(bt), env, kstk, state, tail(bt));
  } else if (al_equal(hd, "__xa_msrc")) {
    const r = xaMtyMsrc(tail(spec), env, state, dyn, null);
    return xaGtypCont(head(r), env, kstk, state, tail(r));
  } else if (al_equal(hd, "__xa_mfld")) {
    const r = xaMtySync(nth(1n, spec), env, state, dyn);
    const ft = xaMtyFieldType(head(r), nth(2n, spec), nth(3n, spec), nth(4n, spec), xaMtyCx(state, tail(r)));
    return xaGtypCont(head(ft), env, kstk, state, tail(ft));
  } else if (al_equal(hd, "__xa_mdflt")) {
    const r = xaMtyEvalDflt(spec, e, env, state, dyn);
    return xaGtypCont(head(r), env, kstk, state, tail(r));
  } else if (al_equal(hd, "__xa_mchk")) {
    const r = xaMtySync(nth(1n, spec), env, state, dyn);
    return xaGtypCont("bool", env, kstk, state, tail(r));
  } else {
    const r = xaMtySync(nth(1n, spec), env, state, dyn);
    const _a = xaMtyAnalyze(head(r), nth(2n, spec), nth(3n, spec), xaMtyCx(state, tail(r)));
    return xaGtypEval(e, env, kstk, state, tail(r));
  }
}

