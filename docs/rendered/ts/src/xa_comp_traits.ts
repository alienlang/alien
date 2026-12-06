// [Alien pure view (ts) | 541 fns, 0 structs | 0 effectful]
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
const al_wrap = (x: any): any => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

/**
 * Caps the monomorphization chain so mutually instantiating constrained generics fail closed instead of
 * specializing forever.
 */
export function xaTrDepthCap(): unknown {
  return 16n;
}

/**
 * Tests whether a character code is ASCII lowercase or a digit, the bytes a z-encoded component keeps verbatim
 * (`z` itself excepted, which `xa-tr-zenc-loop` doubles).
 */
export function xaTrMangleOkP(c: unknown): unknown {
  return ((al_bool((c >= 97n)) && al_bool((c <= 122n))) || (al_bool((c >= 48n)) && al_bool((c <= 57n))));
}

/** Lowercase hex digit of one nibble, the alphabet of the `z<hh>` byte escape. */
export function xaTrHexDigit(v: unknown): unknown {
  return al_sub("0123456789abcdef", v, (v + 1n));
}

/**
 * Z-encodes a lowercased component byte by byte: `z` doubles to `zz`, `[a-y0-9]` is kept and any other byte
 * becomes `z` plus its two hex digits. Decoding is left to right and unambiguous (a `z` is followed by `z` or by
 * a hex digit), and the result never contains `_`, the separator of every generated name.
 */
export function xaTrZencLoop(s: unknown, i: unknown, n: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return acc;
  } else {
    const c = al_at(s, i);
    return xaTrZencLoop(s, (i + 1n), n, (acc + (al_equal(c, 122n) ? "zz" : (al_truthy(xaTrMangleOkP(c)) ? al_sub(s, i, (i + 1n)) : ("z" + (xaTrHexDigit(al_div(c, 16n)) + xaTrHexDigit((c - (16n * al_div(c, 16n))))))))));
  }
}

/** Lowercases a trait, type or method name and z-encodes it into one component of a generated name. */
export function xaTrZenc(s: unknown): unknown {
  const low = stringDowncase(s);
  return xaTrZencLoop(low, 0n, al_len(low), "");
}

/** Value of one lowercase hex digit of a `z<hh>` escape, or -1 for any other byte. */
export function xaTrHexVal(c: unknown): unknown {
  if (((c >= 48n) && (c <= 57n))) {
    return (c - 48n);
  } else if (((c >= 97n) && (c <= 102n))) {
    return (c - 87n);
  } else {
    return -1n;
  }
}

/**
 * Decodes one z-encoded component left to right, the inverse of `xa-tr-zenc-loop` (`zz` is `z`, `z<hh>` the byte
 * with those hex digits, any other byte itself); nil when the component is not a well-formed encoding.
 */
export function xaTrZdecLoop(s: unknown, i: unknown, n: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return acc;
  } else if ((!(al_equal(al_at(s, i), 122n)))) {
    return xaTrZdecLoop(s, (i + 1n), n, (acc + al_sub(s, i, (i + 1n))));
  } else if ((((i + 1n) < n) && al_equal(al_at(s, (i + 1n)), 122n))) {
    return xaTrZdecLoop(s, (i + 2n), n, (acc + "z"));
  } else if (((i + 2n) >= n)) {
    return null;
  } else {
    const hi = xaTrHexVal(al_at(s, (i + 1n)));
    const lo = xaTrHexVal(al_at(s, (i + 2n)));
    if (((hi < 0n) || (lo < 0n))) {
      return null;
    } else {
      return xaTrZdecLoop(s, (i + 3n), n, (acc + bytesByte(((hi * 16n) + lo))));
    }
  }
}

/**
 * Trait an impl helper `__xat_impl_<trait>_<type>_<method>` implements a method of, decoded from the first component
 * (`mz2ford` -> `m/ord`), or nil for any other name: a z-encoded component never contains `_`, so the first `_` after
 * the prefix ends it. Module privacy checks a helper reference as this trait (`xa-mod-priv-fail`).
 */
export function xaTrHelperTrait(nm: unknown): unknown {
  if (((al_len(nm) > 11n) &&
    al_equal(al_at(nm, 0n), 95n) &&
    al_equal(al_at(nm, 4n), 116n) &&
    al_equal(al_sub(nm, 0n, 11n), "__xat_impl_"))) {
    const e = stringFind(nm, "_", 11n);
    if ((e < 12n)) {
      return null;
    } else {
      return xaTrZdecLoop(al_sub(nm, 11n, e), 0n, (e - 11n), "");
    }
  } else {
    return null;
  }
}

/**
 * Base name of a possibly module-qualified lowercase name: everything after the last `/`, the name itself when
 * it carries no module prefix.
 */
export function xaTrBaseName(nm: unknown): unknown {
  const sl = xaModLastSlash(nm, 0n, -1n);
  if ((sl < 0n)) {
    return nm;
  } else {
    return al_sub(nm, (sl + 1n), al_len(nm));
  }
}

/** Module a qualified lowercase name belongs to, or nil for an unqualified one. */
export function xaTrNameMod(nm: unknown): unknown {
  const sl = xaModLastSlash(nm, 0n, -1n);
  if ((sl <= 0n)) {
    return null;
  } else {
    return al_sub(nm, 0n, sl);
  }
}

/**
 * Tests whether a declared trait or trait-method name is a plain name, or the `mod/name` form module flattening
 * gives a declaration written inside `(module ...)`: one `/`, a valid module name before it and a non-empty base
 * name after it. User source can spell neither (`xa-mod-rw-mem-name` rejects a `/` in a declared name), so this
 * keeps a forged qualified name out of the trait table.
 */
export function xaTrQualNameOkP(nm: unknown): unknown {
  const sl = xaModLastSlash(nm, 0n, -1n);
  if (al_equal(al_len(nm), 0n)) {
    return null;
  } else if ((sl < 0n)) {
    return true;
  } else if ((al_equal(sl, 0n) || al_equal(sl, (al_len(nm) - 1n)))) {
    return null;
  } else if ((stringFind(al_sub(nm, 0n, sl), "/", 0n) >= 0n)) {
    return null;
  } else {
    return xaModValidNameP(al_sub(nm, 0n, sl));
  }
}

/**
 * Builds the impl helper name `__xat_impl_<trait>_<type>_<method>` of the shared naming contract from an
 * already-mangled type component, which is one z-encoded name for a named target and the `_`-joined components
 * of the constructor and its arguments for a structured one (`list_i64`).
 */
export function xaTrImplNameC(tr: unknown, comp: unknown, m: unknown): unknown {
  return ("__xat_impl_" + (xaTrZenc(tr) + ("_" + (comp + ("_" + xaTrZenc(xaTrBaseName(m)))))));
}

/**
 * Builds the impl helper name `__xat_impl_<trait>_<type>_<method>` of the shared naming contract. The method
 * component is the trait's own base name: a trait declared inside `(module m ...)` names its methods `m/cmp`
 * and an impl written inside another module defines them under its own prefix, while both describe the one
 * method `cmp` of the one trait `m/Ord`, whose qualified name already keeps the helper apart from every other
 * trait's.
 */
export function xaTrImplName(tr: unknown, ty: unknown, m: unknown): unknown {
  return xaTrImplNameC(tr, xaTrZenc(ty), m);
}

/**
 * Name of the template definition one method of a parameterized impl lowers to. The template is an ordinary
 * constrained generic over the impl's own type parameters, from which Pass B monomorphizes the
 * `__xat_impl_<trait>_<target>_<method>` helper of each concrete target type it is asked for.
 */
export function xaTrBimplName(tr: unknown, hcomp: unknown, m: unknown): unknown {
  return ("__xat_bimpl_" + (xaTrZenc(tr) + ("_" + (hcomp + ("_" + xaTrZenc(xaTrBaseName(m)))))));
}

/**
 * Tests whether a lowered name is a parameterized impl's method template. Pass B registers one as a
 * constrained generic even when the impl constrains none of its type parameters, so an unconstrained blanket
 * impl is monomorphized through the same worklist as a constrained one.
 */
export function xaTrBimplNameP(nm: unknown): unknown {
  return (
    al_bool((!(nm === null))) &&
    (al_bool((al_len(nm) > 12n)) && al_equal(al_sub(nm, 0n, 12n), "__xat_bimpl_"))
  );
}

/** Appends one `_<component>` per concrete type argument of a monomorphized instance. */
export function xaTrSpecSfx(comps: unknown, acc: unknown): unknown {
  if ((comps === null)) {
    return acc;
  } else {
    return xaTrSpecSfx(tail(comps), (acc + ("_" + head(comps))));
  }
}

/**
 * Builds the specialization name `<fn>__xat_<type>...` of the shared naming contract from the mangled
 * components of its concrete type arguments.
 */
export function xaTrSpecName(fn: unknown, comps: unknown): unknown {
  return (stringDowncase(fn) + ("__xat" + xaTrSpecSfx(comps, "")));
}

/**
 * Builds the name `<fn>__xat__chk` of a template's abstract check copy. Its empty first type component sets it
 * apart from every specialization, whose components are never empty.
 */
export function xaTrChkName(fn: unknown): unknown {
  return (stringDowncase(fn) + "__xat__chk");
}

/**
 * Primitive types a trait may be implemented for, alongside named struct and ADT types. `int` and `num` are the
 * long-form spellings of the numeric builtins: an impl may target either, and a trait method signature or a
 * specialization may name either. Each keys as itself, so `int` and `i64` never share one impl.
 */
export function xaTrPrimTypeP(s: unknown): unknown {
  return xaStrIn(s, "i64", "f64", "str", "sym", "bool", "int", "num");
}

/**
 * Tests whether a type expression is a `(struct X)` reference, the spelling the alias expander gives a bare struct
 * or ADT name inside an alias body.
 */
export function xaTrStructRefP(ty: unknown): unknown {
  return (
    pairp(ty) &&
    (
      symbolp(head(ty)) &&
      (
        al_bool((!(head(ty) === null))) &&
        (
          al_equal(stringDowncase(al_str(head(ty))), "struct") &&
          (
            pairp(tail(ty)) &&
            (
              al_bool((tail(tail(ty)) === null)) &&
              (symbolp(head(tail(ty))) && al_bool((!(head(tail(ty)) === null))))
            )
          )
        )
      )
    )
  );
}

/**
 * Returns the lowercase name of a named type expression (a `(struct X)` reference names `x`), or nil for compound
 * and non-type shapes.
 */
export function xaTrTyname(ty: unknown): unknown {
  if ((ty === null)) {
    return null;
  } else if (symbolp(ty)) {
    return stringDowncase(al_str(ty));
  } else if (al_truthy(xaTrStructRefP(ty))) {
    return stringDowncase(al_str(head(tail(ty))));
  } else {
    return null;
  }
}

/** Renders a type expression for an error message or for structural type comparison. */
export function xaTrTyShow(ty: unknown): unknown {
  if ((ty === null)) {
    return "?";
  } else if (symbolp(ty)) {
    return al_str(ty);
  } else if (stringp(ty)) {
    return ty;
  } else {
    return formatSexp(ty);
  }
}

/**
 * Case-insensitive structural key of a type expression, the comparison used by every signature check. A
 * `(struct X)` reference left by alias expansion keys as `x`, the type it names.
 */
export function xaTrTyKey(ty: unknown): unknown {
  return stringDowncase(xaTrTyShow(xaTrUnstruct(ty, null)));
}

/**
 * Replaces every `(struct X)` reference inside a type expression with `X` itself, unless `X` is one of the type
 * variables `tvs` in scope (there the reference is what keeps the struct apart from the variable).
 */
export function xaTrUnstruct(ty: unknown, tvs: unknown): unknown {
  if ((pairp(ty) === null)) {
    return ty;
  } else if (al_truthy(xaTrStructRefP(ty))) {
    if (al_truthy(xaStrInListP(stringDowncase(al_str(head(tail(ty)))), tvs))) {
      return ty;
    } else {
      return head(tail(ty));
    }
  } else {
    return xaTrUnstructList(ty, tvs, null);
  }
}

/** Spine walk of `xa-tr-unstruct`, preserving a dotted tail. */
export function xaTrUnstructList(xs: unknown, tvs: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return reverse(acc);
  } else if ((pairp(xs) === null)) {
    return xaTrRevOnto(acc, xs);
  } else {
    return xaTrUnstructList(tail(xs), tvs, cons(xaTrUnstruct(head(xs), tvs), acc));
  }
}

/**
 * Canonical identity of an impl target type: the lowercase name of a named type, or the structural key of a
 * constructor application such as `(list i64)`. It keys the `i:` impl table and the `im:` method table, so a
 * concrete impl and the call site that dispatches to it always agree on one spelling for one type.
 */
export function xaTrTyIdent(ty: unknown): unknown {
  const nm = xaTrTyname(ty);
  if ((!(nm === null))) {
    return nm;
  } else if (pairp(ty)) {
    return xaTrTyKey(ty);
  } else {
    return null;
  }
}

/**
 * Mangled name component of a type expression: a named type gives its own z-encoding, and a constructor
 * application joins the z-encoded head and arguments with `_`, so `(list i64)` reads `list_i64` and
 * `(pair i64 str)` reads `pair_i64_str`. A `_` separator is the one byte a component may contain that a
 * z-encoded name may not, so two types of different nesting could in principle share a component;
 * `xa-tr-chk-impl-name-uniq` and `xa-tr-enqueue` compare the canonical owner key and reject that fail-closed,
 * which keeps one generated helper from silently answering two targets. nil for a non-type shape.
 */
export function xaTrTyComp(ty: unknown): unknown {
  const nm = xaTrTyname(ty);
  if ((!(nm === null))) {
    return xaTrZenc(nm);
  } else if ((pairp(ty) &&
    al_truthy(xaProperListP(ty)) &&
    symbolp(head(ty)) &&
    (!(head(ty) === null)) &&
    pairp(tail(ty)))) {
    return xaTrTyCompArgs(tail(ty), xaTrZenc(al_str(head(ty))));
  } else {
    return null;
  }
}

/** Appends one `_<component>` per type argument of a constructor application, nil when any argument has none. */
export function xaTrTyCompArgs(xs: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return acc;
  } else if (((pairp(xs) === null) || (acc === null))) {
    return null;
  } else {
    return xaTrTyCompArgs(tail(xs), xaTrTyCompJoin(acc, xaTrTyComp(head(xs))));
  }
}

/** Joins one more mangled component onto a constructor's, propagating the nil of an unmangleable argument. */
export function xaTrTyCompJoin(acc: unknown, c: unknown): unknown {
  if ((c === null)) {
    return null;
  } else {
    return (acc + ("_" + c));
  }
}

/**
 * Arity of a built-in impl target constructor, or -1 when the head names no built-in container. These are the
 * container types a parameterized or structured impl may target besides the program's own generic types.
 */
export function xaTrCtorArity(h: unknown): unknown {
  if (al_truthy(xaStrIn(h, "list", "vec", "pvec", "?"))) {
    return 1n;
  } else if (al_equal(h, "pair")) {
    return 2n;
  } else {
    return -1n;
  }
}

/** Diagnostic for a structured impl target whose constructor is applied to the wrong number of arguments. */
export function xaTrCtorArityErr(h: unknown, n: unknown, tdisp: unknown, tydisp: unknown): unknown {
  throw new Error(("Impl error: target " + (tydisp + (" of trait " + (tdisp + (" applies " + (h + (" to " + (al_str(n) + " type arguments")))))))));
}

/**
 * Validates the constructor of a structured impl target: one of the built-in containers at its own arity, or a
 * declared generic struct or ADT at its declared arity. A type seeded from a sibling interface publishes no
 * arity, so any non-empty one is accepted there and the typechecker reports a wrong one.
 */
export function xaTrChkCtor(h: unknown, n: unknown, tdisp: unknown, tydisp: unknown, ctx: unknown): unknown {
  const a = xaTrCtorArity(h);
  const hit = xaAvlGet(("tyn:" + h), ctx);
  if ((a >= 0n)) {
    if (al_equal(a, n)) {
      return true;
    } else {
      return xaTrCtorArityErr(h, n, tdisp, tydisp);
    }
  } else if ((xaSbHasP(("ty:" + h), ctx) === null)) {
    throw new Error(("Impl error: unknown target constructor " + (h + (" in " + (tydisp + (" for trait " + tdisp))))));
  } else if (((hit === null) || al_equal(tail(hit), n))) {
    return true;
  } else {
    return xaTrCtorArityErr(h, n, tdisp, tydisp);
  }
}

/**
 * Records the program's type aliases in the trait table when it has any: its own `(type ...)` declarations and the
 * `__xa_type_meta` records of the sibling interface `xa-tr-seed-ctx` stashed, with the struct and ADT names they
 * may not shadow. Pass A runs before the alias pass, so it expands trait signatures, impl signatures and field
 * types with the same tables the alias pass then applies to the rest of the program.
 */
export function xaTrAliasEnv(forms: unknown, ctx: unknown): unknown {
  const hit = xaAvlGet(" ?ifm", ctx);
  const ifm = ((hit === null) ? null : tail(hit));
  if ((xaTaHasAliasP(forms, ifm) === null)) {
    return ctx;
  } else {
    const sdmap = xaTaCollectSdLoop(ifm, xaTaCollectSdLoop(forms, null));
    const tamap = head(xaTaCollectAliases(forms, sdmap, xaTaSeedMetas(ifm, sdmap, null), null));
    const ctx1 = xaAvlPut(" ?ta", cons(sdmap, tamap), ctx);
    return xaTrExpSeeded(xaAvlKeysStk([ctx1], null), ctx1);
  }
}

/**
 * Re-reads every trait seeded from a sibling interface through the alias tables, so a sibling's signature written
 * against an alias it exports compares like this unit's own (expansion is idempotent on expanded types).
 */
export function xaTrExpSeeded(ks: unknown, ctx: unknown): unknown {
  if ((ks === null)) {
    return ctx;
  } else {
    const k = head(ks);
    const hit = (
      (stringp(k) && (al_len(k) > 2n) && al_equal(al_sub(k, 0n, 2n), "t:"))
        ? xaAvlGet(k, ctx)
        : null
    );
    return xaTrExpSeeded(tail(ks), (
      (hit === null)
        ? ctx
        : (() => {
          const rec = tail(hit);
          return xaAvlPut(k, [nth(0n, rec), nth(1n, rec), xaTrExpRecs(nth(2n, rec), nth(1n, rec), ctx, null)], ctx);
        })()
    ));
  }
}

/**
 * Expands the type aliases of one type expression the trait passes compare, the type variables `tvs` in scope
 * shadowing aliases of the same name, and unwraps the `(struct X)` references expansion writes. The identity
 * when the program declares no alias.
 */
export function xaTrExpTy(ty: unknown, tvs: unknown, ctx: unknown): unknown {
  const ta = xaAvlGet(" ?ta", ctx);
  if (((ta === null) || (ty === null))) {
    return ty;
  } else {
    return xaTrUnstruct(xaTaRwType(ty, xaTaTpsetSubmap(tvs, null), head(tail(ta)), tail(tail(ta)), xaTaTypeLim(0n)), tvs);
  }
}

/** Expands the declared type of every `(name . type)` parameter pair. */
export function xaTrExpParams(ps: unknown, tvs: unknown, ctx: unknown, acc: unknown): unknown {
  if ((pairp(ps) === null)) {
    return reverse(acc);
  } else {
    return xaTrExpParams(tail(ps), tvs, ctx, cons(cons(head(head(ps)), xaTrExpTy(tail(head(ps)), tvs, ctx)), acc));
  }
}

/**
 * Re-reads a trait's method signatures after alias expansion (the trait parameter shadowing any alias of the same
 * name), so call sites, impl checks and interface metadata all see the types the alias pass gives the program: a
 * `(k Num)` parameter under `(type Num i64)` then accepts an `i64` argument as an ordinary function does. A
 * defaulted method keeps its body in the eighth slot untouched: only its signature is expanded.
 */
export function xaTrExpRecs(recs: unknown, tp: unknown, ctx: unknown, acc: unknown): unknown {
  if ((xaAvlGet(" ?ta", ctx) === null)) {
    return recs;
  } else if ((recs === null)) {
    return reverse(acc);
  } else {
    const r = head(recs);
    return xaTrExpRecs(tail(recs), tp, ctx, cons(
      [
        nth(0n, r),
        nth(1n, r),
        xaTrExpParams(nth(2n, r), [tp], ctx, null),
        xaTrExpTy(nth(3n, r), [tp], ctx),
        nth(4n, r),
        nth(5n, r),
        xaNthSafe(6n, r),
        xaNthSafe(7n, r)
      ],
      acc
    ));
  }
}

/** Lowercase names of the type parameters of a struct or ADT header `(Name a ...)`, nil for a plain name. */
export function xaTrHdrTvs(hdr: unknown, acc: unknown): unknown {
  if ((pairp(hdr) === null)) {
    return reverse(acc);
  } else if ((symbolp(head(hdr)) && (!(head(hdr) === null)))) {
    return xaTrHdrTvs(tail(hdr), cons(stringDowncase(al_str(head(hdr))), acc));
  } else {
    return xaTrHdrTvs(tail(hdr), acc);
  }
}

/** Tests whether any `!`-prefixed uniqueness or effect token appears inside a type expression. */
export function xaTrHasBangLoop(stk: unknown): unknown {
  if ((stk === null)) {
    return null;
  } else {
    const x = head(stk);
    const rem = tail(stk);
    if ((x === null)) {
      return xaTrHasBangLoop(rem);
    } else if (symbolp(x)) {
      if (al_truthy(xaSymBangP(x))) {
        return true;
      } else {
        return xaTrHasBangLoop(rem);
      }
    } else if (pairp(x)) {
      return xaTrHasBangLoop(cons(head(x), cons(tail(x), rem)));
    } else {
      return xaTrHasBangLoop(rem);
    }
  }
}

/** Entry point of the `!unique` / `!effect` ban inside trait method parameter and return types. */
export function xaTrHasBangP(x: unknown): unknown {
  return xaTrHasBangLoop([x]);
}

/** Substitutes one type-parameter name with a concrete type inside a declared type expression. */
export function xaTrSubstTp(ty: unknown, tp: unknown, tysym: unknown): unknown {
  if ((ty === null)) {
    return ty;
  } else if (symbolp(ty)) {
    if (al_equal(stringDowncase(al_str(ty)), tp)) {
      return tysym;
    } else {
      return ty;
    }
  } else if (pairp(ty)) {
    return cons(xaTrSubstTp1(head(ty), tp, tysym), xaTrSubstTp1(tail(ty), tp, tysym));
  } else {
    return ty;
  }
}

/** Indirection keeping `xa-tr-subst-tp` free of non-tail direct self-recursion. */
export function xaTrSubstTp1(ty: unknown, tp: unknown, tysym: unknown): unknown {
  return xaTrSubstTp(ty, tp, tysym);
}

/** Substitutes a whole type-parameter environment inside a declared type expression. */
export function xaTrSubstEnv(ty: unknown, tyenv: unknown): unknown {
  if ((ty === null)) {
    return ty;
  } else if (symbolp(ty)) {
    const hit = xaAvlGet(stringDowncase(al_str(ty)), tyenv);
    if ((hit === null)) {
      return ty;
    } else {
      return tail(hit);
    }
  } else if (pairp(ty)) {
    return cons(xaTrSubstOne(head(ty), tyenv), xaTrSubstOne(tail(ty), tyenv));
  } else {
    return ty;
  }
}

/** Indirection keeping `xa-tr-subst-env` free of non-tail direct self-recursion. */
export function xaTrSubstOne(ty: unknown, tyenv: unknown): unknown {
  return xaTrSubstEnv(ty, tyenv);
}

/** Flattens a `(!io !fs)` capability list into lowercase names for order-insensitive comparison. */
export function xaTrNormEffsLoop(xs: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return reverse(acc);
  } else if (pairp(xs)) {
    return xaTrNormEffsLoop(tail(xs), cons(stringDowncase(al_str(head(xs))), acc));
  } else {
    return reverse(acc);
  }
}

/** Normalizes the optional effect clause of a trait or impl method into a comparable name list. */
export function xaTrNormEffs(has: unknown, raw: unknown): unknown {
  if ((has === null)) {
    return null;
  } else if (symbolp(raw)) {
    return [stringDowncase(al_str(raw))];
  } else {
    return xaTrNormEffsLoop(raw, null);
  }
}

/** Tests membership of one effect name inside a normalized clause. */
export function xaTrEffMemberP(e: unknown, xs: unknown): unknown {
  if ((xs === null)) {
    return null;
  } else if (al_equal(e, head(xs))) {
    return true;
  } else {
    return xaTrEffMemberP(e, tail(xs));
  }
}

/** Tests that every effect of the first clause appears in the second. */
export function xaTrEffSubsetP(as: unknown, bs: unknown): unknown {
  if ((as === null)) {
    return true;
  } else if (al_truthy(xaTrEffMemberP(head(as), bs))) {
    return xaTrEffSubsetP(tail(as), bs);
  } else {
    return null;
  }
}

/** Compares two effect clauses as sets so declaration order never changes acceptance. */
export function xaTrEffSameP(as: unknown, bs: unknown): unknown {
  return (al_truthy(xaTrEffSubsetP(as, bs)) ? xaTrEffSubsetP(bs, as) : null);
}

/**
 * Validates one typed trait method parameter, returning `(name . type)`. A parameter may not be named `result`,
 * the name a contract gives the return value: carried onto an impl, an `ensures` clause would read the argument.
 */
export function xaTrParseParam(p: unknown, mdisp: unknown, tdisp: unknown): unknown {
  if ((pairp(p) &&
    al_truthy(xaProperListP(p)) &&
    symbolp(head(p)) &&
    pairp(tail(p)) &&
    (tail(tail(p)) === null))) {
    if (al_equal(stringDowncase(al_str(head(p))), "result")) {
      throw new Error(("Trait error: method " + (mdisp + (" of trait " + (tdisp + " may not name a parameter result (result names the return value in contracts)")))));
    } else {
      return cons(stringDowncase(al_str(head(p))), nth(1n, p));
    }
  } else {
    throw new Error(("Trait error: method " + (mdisp + (" of trait " + (tdisp + " requires typed parameters ((x a) ...)")))));
  }
}

/** Tests whether a parameter list binds the name `result`. */
export function xaTrParamsBindResultP(ps: unknown): unknown {
  if ((pairp(ps) === null)) {
    return null;
  } else if ((symbolp(head(ps)) && al_equal(stringDowncase(al_str(head(ps))), "result"))) {
    return true;
  } else if ((pairp(head(ps)) &&
    symbolp(head(head(ps))) &&
    al_equal(stringDowncase(al_str(head(head(ps)))), "result"))) {
    return true;
  } else {
    return xaTrParamsBindResultP(tail(ps));
  }
}

/** Collects and validates the typed parameter list of one trait method. */
export function xaTrParseParams(ps: unknown, mdisp: unknown, tdisp: unknown, seen: unknown, acc: unknown): unknown {
  if ((ps === null)) {
    return reverse(acc);
  } else if ((pairp(ps) === null)) {
    throw new Error(("Trait error: method " + (mdisp + (" of trait " + (tdisp + " has a malformed parameter list")))));
  } else {
    const pr = xaTrParseParam(head(ps), mdisp, tdisp);
    const _dup = (
      al_truthy(xaSbHasP(head(pr), seen))
        ? (() => { throw new Error(("Trait error: duplicate parameter " + (head(pr) + (" in method " + (mdisp + (" of trait " + tdisp)))))); })()
        : true
    );
    return xaTrParseParams(tail(ps), mdisp, tdisp, xaAvlPut(head(pr), true, seen), cons(pr, acc));
  }
}

/** Index of the first parameter declared with the trait's own type parameter: the dispatch position. */
export function xaTrDispIdx(ps: unknown, tp: unknown, i: unknown): unknown {
  if ((ps === null)) {
    return -1n;
  } else if (al_equal(xaTrTyname(tail(head(ps))), tp)) {
    return i;
  } else {
    return xaTrDispIdx(tail(ps), tp, (i + 1n));
  }
}

/**
 * Tests whether a lowercase name belongs to the language itself: a runtime builtin, a special form or definition
 * keyword, a builtin type, a public embedded-stdlib helper, or a contract or declaration keyword. Calls resolve
 * by head name, so a trait method so named would redirect every ordinary call of the builtin (in this unit and in
 * every sibling seeded with the trait) to an impl of the trait author's choosing.
 */
export function xaTrBuiltinNameP(nm: unknown): unknown {
  return (
    (!(xaBuiltinInfo(nm) === null))
      ? true
      : al_or(
        xaMacThreadBadHeadP(nm),
        () => al_or(
          xaChkShapeSpecialP(nm),
          () => al_or(
            xaBuiltinTypeNameP(nm),
            () => al_or(
              xaPubStdNameP(nm),
              () => xaStrIn(
                nm,
                "t",
                "nil",
                "result",
                "requires",
                "ensures",
                "decreases",
                "trait",
                "impl",
                "type",
                "extern-c",
                "export-c",
                "law",
                "bidi-law",
                "verify-theorem",
                "->"
              )
            )
          )
        )
      )
  );
}

/** Tests whether a datum is a capability clause: a `!cap` symbol or a list headed by one. */
export function xaTrCapSpecP(x: unknown): unknown {
  return al_or(xaSymBangP(x), () => (pairp(x) ? xaSymBangP(head(x)) : null));
}

/**
 * Validates the contract clauses that may follow a trait method's return type and effect clause: each must be a
 * `(requires e)`, `(ensures e)` or `(decreases e ...)` form; anything else is a malformed effect clause.
 */
export function xaTrChkContracts(cs: unknown, mdisp: unknown, tdisp: unknown): unknown {
  if ((cs === null)) {
    return true;
  } else if ((pairp(cs) &&
    pairp(head(cs)) &&
    al_truthy(xaProperListP(head(cs))) &&
    symbolp(head(head(cs))) &&
    pairp(tail(head(cs))) &&
    al_truthy(xaStrIn(stringDowncase(al_str(head(head(cs)))), "requires", "ensures", "decreases")))) {
    return xaTrChkContracts(tail(cs), mdisp, tdisp);
  } else {
    throw new Error(("Trait error: method " + (mdisp + (" of trait " + (tdisp + " has a malformed effect clause")))));
  }
}

/**
 * Validates one trait method form `(m ((x a) ...) -> R [!eff] [(requires ...) (ensures ...) ...])` into
 * `(mlow mdisp params ret effs dispatch-index contracts)`. The method name may not contain `/`, take a reserved
 * `__xat_` name, or name a builtin, so a trait can never capture a module helper or a builtin call.
 */
export function xaTrParseMethod(m: unknown, tdisp: unknown, tp: unknown): unknown {
  const _sh = (
    (pairp(m) &&
      al_truthy(xaProperListP(m)) &&
      symbolp(head(m)) &&
      (!(head(m) === null)) &&
      pairp(tail(m)))
      ? true
      : (() => { throw new Error(("Trait error: malformed method in trait " + tdisp)); })()
  );
  const mdisp = al_str(head(m));
  const mlow = stringDowncase(mdisp);
  const _nm = ((al_equal(al_len(mdisp), 0n) ||
    (xaTrQualNameOkP(mlow) === null) ||
    al_truthy(xaSymBangP(head(m)))) ? (() => { throw new Error(("Trait error: invalid method name " + (mdisp + (" in trait " + tdisp)))); })() : (al_truthy(xaTrReservedNameP(mlow)) ? (() => { throw new Error(("Trait error: forbidden internal compiler name " + (mlow + ": the __xat_ prefix is reserved for trait lowering"))); })() : (al_truthy(xaTrBuiltinNameP(xaTrBaseName(mlow))) ? (() => { throw new Error(("Trait error: method " + (mdisp + (" of trait " + (tdisp + " may not take the name of a builtin, special form or keyword"))))); })() : true)));
  const ps = nth(1n, m);
  const rest = tail(tail(m));
  const _ret = (
    (pairp(rest) && symbolp(head(rest)) && al_equal(al_str(head(rest)), "->") && pairp(tail(rest)))
      ? true
      : (() => { throw new Error(("Trait error: method " + (mdisp + (" of trait " + (tdisp + " must declare a return type"))))); })()
  );
  const ret = nth(1n, rest);
  const tail_2 = tail(tail(rest));
  const has = (pairp(tail_2) ? xaTrCapSpecP(head(tail_2)) : null);
  const ctrs = (al_truthy(has) ? tail(tail_2) : tail_2);
  const _eok = xaTrChkContracts(ctrs, mdisp, tdisp);
  const effs = xaTrNormEffs(has, (al_truthy(has) ? head(tail_2) : null));
  const _bang = (
    (al_truthy(xaTrHasBangP(ps)) || al_truthy(xaTrHasBangP(ret)))
      ? (() => { throw new Error(("Trait error: uniqueness annotation ! is not supported in the signature of method " + (mdisp + (" of trait " + tdisp)))); })()
      : true
  );
  const params = xaTrParseParams(ps, mdisp, tdisp, null, null);
  const idx = xaTrDispIdx(params, tp, 0n);
  const _idx = (
    (idx < 0n)
      ? (() => { throw new Error(("Trait error: method " + (mdisp + (" of trait " + (tdisp + (" must take a parameter of type " + tp)))))); })()
      : true
  );
  return [mlow, mdisp, params, ret, effs, idx, ctrs];
}

/**
 * Tests whether a trait body entry is a default method definition rather than a body-less method header. The
 * head is matched by base name: module flattening qualifies the method name (`m/le`) and leaves the `def`
 * keyword bare, but a lowered form carrying an older qualified head (`m/def`) still reads as a default.
 */
export function xaTrDmethodP(m: unknown): unknown {
  return (
    pairp(m)
      ? (
        al_truthy(xaProperListP(m))
          ? (
            symbolp(head(m))
              ? (
                (!(head(m) === null))
                  ? (
                    al_truthy(xaStrIn(xaTrBaseName(stringDowncase(al_str(head(m)))), "def", "defun"))
                      ? (
                        pairp(tail(m)) &&
                        (symbolp(nth(1n, m)) && (al_bool((!(nth(1n, m) === null))) && pairp(tail(tail(m)))))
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

/**
 * Splits the leading `requires` / `ensures` / `decreases` clauses off a default method body, returning
 * `(contract-clauses . remaining-body)`.
 */
export function xaTrSplitCtrs(body: unknown, acc: unknown): unknown {
  if ((pairp(body) &&
    pairp(head(body)) &&
    symbolp(head(head(body))) &&
    (!(head(head(body)) === null)) &&
    al_truthy(xaStrIn(stringDowncase(al_str(head(head(body)))), "requires", "ensures", "decreases")))) {
    return xaTrSplitCtrs(tail(body), cons(head(body), acc));
  } else {
    return cons(reverse(acc), body);
  }
}

/**
 * Validates one default method `(def m ((x a) ...) -> R [!eff] [contracts] body ...)` written inside a trait.
 * Its signature is rebuilt into the body-less header shape and validated by `xa-tr-parse-method`, so a default
 * is held to the same rules as a required method (declared return type, typed parameters, no `!unique`, a
 * parameter at the trait's own type parameter). The record's eighth slot keeps the body, which an impl that
 * omits the method inherits at its own target type.
 */
export function xaTrParseDmethod(m: unknown, tdisp: unknown, tp: unknown): unknown {
  const mdisp = al_str(nth(1n, m));
  const sig = xaSplitDefunSig(tail(tail(tail(m))));
  const _r = (
    al_truthy(nth(0n, sig))
      ? true
      : (() => { throw new Error(("Trait error: default method " + (mdisp + (" of trait " + (tdisp + " must declare a return type"))))); })()
  );
  const sp = xaTrSplitCtrs(nth(4n, sig), null);
  const body = tail(sp);
  const _b = (
    pairp(body)
      ? true
      : (() => { throw new Error(("Trait error: default method " + (mdisp + (" of trait " + (tdisp + " has no body"))))); })()
  );
  const hdr = xaAppendFast(
    [nth(1n, m), nth(2n, m), sym("->"), nth(1n, sig)],
    xaAppendFast((al_truthy(nth(2n, sig)) ? [nth(3n, sig)] : null), head(sp))
  );
  return xaAppendFast(xaTrParseMethod(hdr, tdisp, tp), [body]);
}

/**
 * Validates every method of one trait, rejecting duplicates and collisions with other traits in scope. A
 * `(def m ...)` entry declares a default method, a bare `(m ((x a) ...) -> R)` entry a required one.
 * True for the two definition heads a `(trait ...)` body may use to introduce a default method. A trait method
 * is always a member of the trait, so the private `def-` and `defun-local` heads are not among them. Module
 * flattening, the interface scanner, the CLI scanners, the self-test audit and Stage-0 all answer this same
 * question, so none of them ever reads an entry as a default method that Pass A then rejects.
 */
export function xaTrTraitDefHeadP(hn: unknown): unknown {
  return xaStrIn(xaTrBaseName(hn), "def", "defun");
}

/**
 * Rejects a `def-` or `defun-local` entry in a trait body by name, instead of letting it fall through to the
 * bare-signature parser and be reported as a method called `def-`.
 */
export function xaTrChkTraitEntry(m: unknown, tdisp: unknown): unknown {
  if ((pairp(m) &&
    symbolp(head(m)) &&
    (!(head(m) === null)) &&
    al_truthy(xaStrIn(xaTrBaseName(stringDowncase(al_str(head(m)))), "def-", "defun-local")))) {
    throw new Error(("Trait error: trait " + (tdisp + (" may not declare a private " + (al_str(head(m)) + " method; every method of a trait is a member of it, so a default method is written (def ...)")))));
  } else {
    return true;
  }
}

export function xaTrParseMethods(ms: unknown, tdisp: unknown, tp: unknown, ctx: unknown, seen: unknown, acc: unknown): unknown {
  if ((ms === null)) {
    return reverse(acc);
  } else if ((pairp(ms) === null)) {
    throw new Error(("Trait error: malformed trait " + tdisp));
  } else {
    const _pv = xaTrChkTraitEntry(head(ms), tdisp);
    const rec = (
      al_truthy(xaTrDmethodP(head(ms)))
        ? xaTrParseDmethod(head(ms), tdisp, tp)
        : xaTrParseMethod(head(ms), tdisp, tp)
    );
    const mlow = nth(0n, rec);
    const _dup = (
      al_truthy(xaSbHasP(mlow, seen))
        ? (() => { throw new Error(("Trait error: duplicate method " + (nth(1n, rec) + (" in trait " + tdisp)))); })()
        : true
    );
    const hit = xaAvlGet(("m:" + mlow), ctx);
    const _col = (
      (hit === null)
        ? true
        : (() => { throw new Error(("Trait error: method " + (nth(1n, rec) + (" of trait " + (tdisp + (" collides with trait " + tail(hit))))))); })()
    );
    return xaTrParseMethods(tail(ms), tdisp, tp, ctx, xaAvlPut(mlow, true, seen), cons(rec, acc));
  }
}

/** Registers each method of a trait in the global method-to-trait index. */
export function xaTrAddMethods(recs: unknown, tlow: unknown, ctx: unknown): unknown {
  if ((recs === null)) {
    return ctx;
  } else {
    return xaTrAddMethods(tail(recs), tlow, xaAvlPut(("m:" + nth(0n, head(recs))), tlow, ctx));
  }
}

/**
 * Fails closed when a trait method is not owned by the trait's own module: module flattening qualifies every
 * method of a trait declared inside `(module m ...)` with that module, so a record naming another module (or a
 * qualified method on an unqualified trait) could only come from a forged lowered form. A default method is
 * the one exception: module flattening puts the module prefix on the `def` keyword that heads its entry
 * rather than on the method name, so its name arrives unqualified and stays a plain global call name.
 */
export function xaTrChkMethodMods(recs: unknown, tmod: unknown, tdisp: unknown): unknown {
  if ((recs === null)) {
    return true;
  } else if (al_equal(xaTrNameMod(nth(0n, head(recs))), tmod)) {
    return xaTrChkMethodMods(tail(recs), tmod, tdisp);
  } else if (((!(xaNthSafe(7n, head(recs)) === null)) && (xaTrNameMod(nth(0n, head(recs))) === null))) {
    return xaTrChkMethodMods(tail(recs), tmod, tdisp);
  } else {
    throw new Error(("Trait error: method " + (nth(1n, head(recs)) + (" of trait " + (tdisp + " is not owned by the module declaring the trait")))));
  }
}

/** Bound on the supertrait closure walk, so a forged or future cyclic trait table stops instead of looping. */
export function xaTrSuperCap(): unknown {
  return 256n;
}

/** Tests whether a trait body entry is the `:super` keyword introducing the supertrait clause. */
export function xaTrSuperKwP(x: unknown): unknown {
  return (symbolp(x) && (al_bool((!(x === null))) && al_equal(stringDowncase(al_str(x)), ":super")));
}

/**
 * Splits an optional `:super <spec>` clause off a trait body, returning `(spec-entries . remaining-methods)`.
 * A single supertrait may be written `(Eq a)` and several `((Eq a) (Show a))`; the two are told apart by
 * whether the first element of the spec is the trait name or a nested clause.
 */
export function xaTrSplitSuper(xs: unknown, disp: unknown): unknown {
  if (((pairp(xs) ? xaTrSuperKwP(head(xs)) : null) === null)) {
    return cons(null, xs);
  } else {
    const _p = (
      pairp(tail(xs))
        ? true
        : (() => { throw new Error(("Trait error: trait " + (disp + " declares :super with no supertrait"))); })()
    );
    const spec = nth(1n, xs);
    const _s = (
      (pairp(spec) && al_truthy(xaProperListP(spec)))
        ? true
        : (() => { throw new Error(("Trait error: trait " + (disp + " has a malformed :super clause"))); })()
    );
    const entries = (symbolp(head(spec)) ? [spec] : spec);
    return cons(entries, tail(tail(xs)));
  }
}

/**
 * Validates one `(Super a)` entry of a `:super` clause into the supertrait's lowercase name: the name must be
 * a trait already declared (a module-qualified `m/Eq` included) and must be applied to the declaring trait's
 * own type parameter, so a supertrait can never constrain an unrelated type.
 */
export function xaTrSuperName(e: unknown, disp: unknown, tp: unknown, low: unknown, ctx: unknown): unknown {
  const _sh = (
    (pairp(e) &&
      al_truthy(xaProperListP(e)) &&
      symbolp(head(e)) &&
      (!(head(e) === null)) &&
      pairp(tail(e)) &&
      (tail(tail(e)) === null) &&
      symbolp(nth(1n, e)) &&
      (!(nth(1n, e) === null)))
      ? true
      : (() => { throw new Error(("Trait error: trait " + (disp + " has a malformed :super clause"))); })()
  );
  const sdisp = al_str(head(e));
  const slow = stringDowncase(sdisp);
  const _tv = (
    al_equal(stringDowncase(al_str(nth(1n, e))), tp)
      ? true
      : (() => { throw new Error(("Trait error: supertrait " + (sdisp + (" of trait " + (disp + (" must be applied to the type parameter " + tp)))))); })()
  );
  const _self = (
    al_equal(slow, low)
      ? (() => { throw new Error(("Trait error: trait " + (disp + " is its own supertrait"))); })()
      : true
  );
  const _k = (
    al_truthy(xaSbHasP(("t:" + slow), ctx))
      ? true
      : (() => { throw new Error(("Trait error: unknown supertrait " + (sdisp + (" of trait " + disp)))); })()
  );
  const _cy = (
    al_truthy(xaTrEffMemberP(low, xaTrAllSupers(slow, ctx)))
      ? (() => { throw new Error(("Trait error: supertrait cycle between " + (disp + (" and " + sdisp)))); })()
      : true
  );
  return slow;
}

/** Validates every entry of a `:super` clause, dropping a repeated supertrait. */
export function xaTrSuperNames(es: unknown, disp: unknown, tp: unknown, low: unknown, ctx: unknown, acc: unknown): unknown {
  if ((pairp(es) === null)) {
    return reverse(acc);
  } else {
    const s = xaTrSuperName(head(es), disp, tp, low, ctx);
    return xaTrSuperNames(tail(es), disp, tp, low, ctx, (al_truthy(xaTrEffMemberP(s, acc)) ? acc : cons(s, acc)));
  }
}

/**
 * Direct supertraits recorded for one trait, nil for a trait with none and for one seeded from a sibling
 * interface (the XIF1 metadata carries no supertrait slot, so a seeded trait is read as having none).
 */
export function xaTrSupersOf(tlow: unknown, ctx: unknown): unknown {
  const h = xaAvlGet(("t:" + tlow), ctx);
  if ((h === null)) {
    return null;
  } else {
    return xaNthSafe(3n, tail(h));
  }
}

/** Breadth-first supertrait closure of a work list, each trait visited once and the walk bounded. */
export function xaTrSuperClose(work: unknown, ctx: unknown, seen: unknown, acc: unknown, n: unknown): unknown {
  if (((pairp(work) === null) || (n > xaTrSuperCap()))) {
    return reverse(acc);
  } else if (al_truthy(xaSbHasP(head(work), seen))) {
    return xaTrSuperClose(tail(work), ctx, seen, acc, (n + 1n));
  } else {
    return xaTrSuperClose(xaAppendFast(tail(work), xaTrSupersOf(head(work), ctx)), ctx, xaAvlPut(head(work), true, seen), cons(head(work), acc), (n + 1n));
  }
}

/**
 * Every supertrait of one trait, transitively and without the trait itself: the constraints a `(a Ord)` bound
 * implies and the impls an `(impl (Ord T) ...)` must find for `T`.
 */
export function xaTrAllSupers(tlow: unknown, ctx: unknown): unknown {
  return xaTrSuperClose(xaTrSupersOf(tlow, ctx), ctx, xaAvlPut(tlow, true, null), null, 0n);
}

/** Display name of a declared trait, falling back to its lowercase name for one seeded without a record. */
export function xaTrTraitDisp(tlow: unknown, ctx: unknown): unknown {
  const h = xaAvlGet(("t:" + tlow), ctx);
  if ((h === null)) {
    return tlow;
  } else {
    return nth(0n, tail(h));
  }
}

/** Validates one `(trait (Name a) [:super ...] (method ...) ...)` declaration into the shared trait table. */
export function xaTrAddTrait(f: unknown, ctx: unknown): unknown {
  const hdr = (pairp(tail(f)) ? nth(1n, f) : null);
  const _sh = (
    (al_truthy(xaProperListP(f)) &&
      pairp(hdr) &&
      al_truthy(xaProperListP(hdr)) &&
      symbolp(head(hdr)))
      ? true
      : (() => { throw new Error("Trait error: expected (trait (Name a) (method ((x a) ...) -> R) ...)"); })()
  );
  const disp = al_str(head(hdr));
  const low = stringDowncase(disp);
  const tps = tail(hdr);
  const _np = (
    (pairp(tps) && (tail(tps) === null) && symbolp(head(tps)))
      ? true
      : (() => { throw new Error(("Trait error: trait " + (disp + " expects exactly 1 type parameter"))); })()
  );
  const _eff = (
    al_truthy(xaSymBangP(head(tps)))
      ? (() => { throw new Error(("Trait error: effect parameters are not supported in the header of trait " + disp)); })()
      : true
  );
  const tpraw = al_str(head(tps));
  const tp = stringDowncase(tpraw);
  const _tpok = (
    (al_truthy(xaPrimTypeNameP(tp)) || (stringFind(tpraw, "/", 0n) >= 0n))
      ? (() => { throw new Error(("Trait error: invalid type parameter " + (tpraw + (" in trait " + disp)))); })()
      : true
  );
  const _nmok = (
    (al_truthy(xaBuiltinTypeNameP(xaTrBaseName(low))) || (xaTrQualNameOkP(low) === null))
      ? (() => { throw new Error(("Trait error: invalid trait name " + disp)); })()
      : true
  );
  const _dup = (
    al_truthy(xaSbHasP(("t:" + low), ctx))
      ? (() => { throw new Error(("Trait error: duplicate trait " + disp)); })()
      : true
  );
  const sp = xaTrSplitSuper(tail(tail(f)), disp);
  const supers = xaTrSuperNames(head(sp), disp, tp, low, ctx, null);
  const ms = tail(sp);
  const _m0 = (
    pairp(ms)
      ? true
      : (() => { throw new Error(("Trait error: trait " + (disp + " declares no methods"))); })()
  );
  const recs = xaTrExpRecs(xaTrParseMethods(ms, disp, tp, ctx, null, null), tp, ctx, null);
  const _mm = xaTrChkMethodMods(recs, xaTrNameMod(low), disp);
  const ctx1 = xaAvlPut(("t:" + low), [disp, tp, recs, supers], ctx);
  return xaTrAddMethods(recs, low, ctx1);
}

/**
 * Records a struct or variant field accessor so monomorphization can infer the type it reads back (after alias
 * expansion, the owner's type parameters `tvs` shadowing aliases of the same name).
 */
export function xaTrAddFields(owner: unknown, fields: unknown, tvs: unknown, ctx: unknown): unknown {
  if ((pairp(fields) === null)) {
    return ctx;
  } else {
    const fl = head(fields);
    const fname = (symbolp(fl) ? stringDowncase(al_str(fl)) : ((pairp(fl) && symbolp(head(fl))) ? stringDowncase(al_str(head(fl))) : null));
    const fty = ((pairp(fl) && pairp(tail(fl))) ? xaTrExpTy(nth(1n, fl), tvs, ctx) : null);
    const ctx1 = ((fname === null) ? ctx : xaAvlPut(("acc:" + (owner + ("-" + fname))), fty, ctx));
    return xaTrAddFields(owner, tail(fields), tvs, ctx1);
  }
}

/** Records every ADT variant constructor and its accessors under the owning data type. */
export function xaTrAddVariants(tlow: unknown, vars: unknown, tvs: unknown, ctx: unknown): unknown {
  if ((pairp(vars) === null)) {
    return ctx;
  } else {
    const v = head(vars);
    const vlow = (symbolp(v) ? stringDowncase(al_str(v)) : ((pairp(v) && symbolp(head(v))) ? stringDowncase(al_str(head(v))) : null));
    const ctx1 = ((vlow === null) ? ctx : xaAvlPut(("var:" + vlow), tlow, ctx));
    const ctx2 = ((al_truthy(vlow) && pairp(v)) ? xaTrAddFields(vlow, tail(v), tvs, ctx1) : ctx1);
    return xaTrAddVariants(tlow, tail(vars), tvs, ctx2);
  }
}

/** Display name of a user type header, or nil when the header is malformed. */
export function xaTrHdrDisp(hdr: unknown): unknown {
  if ((hdr === null)) {
    return null;
  } else if (symbolp(hdr)) {
    return al_str(hdr);
  } else if ((pairp(hdr) && symbolp(head(hdr)))) {
    return al_str(head(hdr));
  } else {
    return null;
  }
}

/** Collects every user type name, constructor and accessor a trait impl or type inference may name. */
export function xaTrCollectTypes(forms: unknown, ctx: unknown): unknown {
  if ((forms === null)) {
    return ctx;
  } else {
    const f = head(forms);
    if ((pairp(f) && symbolp(head(f)) && pairp(tail(f)))) {
      const hn = stringDowncase(al_str(head(f)));
      const disp = xaTrHdrDisp(nth(1n, f));
      if ((al_truthy(disp) && (al_equal(hn, "struct") || al_equal(hn, "defstruct")))) {
        const low = stringDowncase(disp);
        const tvs = xaTrHdrTvs((pairp(nth(1n, f)) ? tail(nth(1n, f)) : null), null);
        const c1 = xaAvlPut(("ty:" + low), disp, ctx);
        const c2 = xaAvlPut(("tyn:" + low), xaListLen(tvs), xaAvlPut(("mk:make-" + low), low, c1));
        return xaTrCollectTypes(tail(forms), xaTrAddFields(low, tail(tail(f)), tvs, c2));
      } else if ((al_truthy(disp) && al_equal(hn, "data"))) {
        const low = stringDowncase(disp);
        const tvs = xaTrHdrTvs((pairp(nth(1n, f)) ? tail(nth(1n, f)) : null), null);
        const c1 = xaAvlPut(("tyn:" + low), xaListLen(tvs), xaAvlPut(("ty:" + low), disp, ctx));
        return xaTrCollectTypes(tail(forms), xaTrAddVariants(low, tail(tail(f)), tvs, c1));
      } else if ((al_equal(hn, "__xa_struct_meta") && stringp(nth(1n, f)))) {
        const low = stringDowncase(nth(1n, f));
        return xaTrCollectTypes(tail(forms), xaAvlPut(("mk:make-" + low), low, xaAvlPut(("ty:" + low), low, ctx)));
      } else if ((al_equal(hn, "__xa_data_meta") && stringp(nth(1n, f)))) {
        const low = stringDowncase(nth(1n, f));
        return xaTrCollectTypes(tail(forms), xaAvlPut(("ty:" + low), low, ctx));
      } else {
        return xaTrCollectTypes(tail(forms), ctx);
      }
    } else {
      return xaTrCollectTypes(tail(forms), ctx);
    }
  }
}

/** Collects and validates every `(trait ...)` declaration of the program. */
export function xaTrCollectTraits(forms: unknown, ctx: unknown): unknown {
  if ((forms === null)) {
    return ctx;
  } else {
    const f = head(forms);
    if ((pairp(f) && symbolp(head(f)) && al_equal(stringDowncase(al_str(head(f))), "trait"))) {
      return xaTrCollectTraits(tail(forms), xaTrAddTrait(f, ctx));
    } else {
      return xaTrCollectTraits(tail(forms), ctx);
    }
  }
}

/** Display name of an impl target type, falling back to the lowercase name for primitives. */
export function xaTrTypeDisp(tylow: unknown, ctx: unknown): unknown {
  const hit = ((tylow === null) ? null : xaAvlGet(("ty:" + tylow), ctx));
  if ((hit === null)) {
    if ((tylow === null)) {
      return "?";
    } else {
      return tylow;
    }
  } else {
    return tail(hit);
  }
}

/** Looks up one declared method of a trait by its lowercase name. */
export function xaTrFindMethod(recs: unknown, mlow: unknown): unknown {
  if ((recs === null)) {
    return null;
  } else if (al_equal(nth(0n, head(recs)), mlow)) {
    return head(recs);
  } else if (al_equal(xaTrBaseName(nth(0n, head(recs))), xaTrBaseName(mlow))) {
    return head(recs);
  } else {
    return xaTrFindMethod(tail(recs), mlow);
  }
}

/**
 * Validates that an impl method's declared parameters match the trait signature at the target type, both sides
 * compared after type alias expansion.
 */
export function xaTrChkParams(ips: unknown, tps: unknown, tp: unknown, tysym: unknown, mdisp: unknown, tdisp: unknown, tydisp: unknown, i: unknown, ctx: unknown): unknown {
  if (((ips === null) && (tps === null))) {
    return true;
  } else if (((ips === null) || (tps === null))) {
    throw new Error(("Impl error: method " + (mdisp + (" of trait " + (tdisp + (" for " + (tydisp + " has the wrong parameter count")))))));
  } else {
    const ip = head(ips);
    const want = xaTrSubstTp(tail(head(tps)), tp, tysym);
    const _sh = (
      (pairp(ip) && al_truthy(xaProperListP(ip)) && symbolp(head(ip)) && pairp(tail(ip)))
        ? true
        : (() => { throw new Error(("Impl error: method " + (mdisp + (" of trait " + (tdisp + (" for " + (tydisp + " requires typed parameters"))))))); })()
    );
    const _ty = (
      al_equal(xaTrTyKey(xaTrExpTy(nth(1n, ip), null, ctx)), xaTrTyKey(want))
        ? true
        : (() => { throw new Error(("Impl error: parameter " + (al_str(head(ip)) + (" of method " + (mdisp + (" of trait " + (tdisp + (" for " + (tydisp + (" must have type " + xaTrTyShow(want))))))))))); })()
    );
    return xaTrChkParams(tail(ips), tail(tps), tp, tysym, mdisp, tdisp, tydisp, (i + 1n), ctx);
  }
}

/**
 * Generated name of one lowered impl method: the shared `__xat_impl_` contract for a concrete target, or the
 * `__xat_bimpl_` template name when `hps` names the type parameters of a parameterized impl.
 */
export function xaTrMethodSym(tlow: unknown, tycomp: unknown, mlow: unknown, hps: unknown): unknown {
  return stringToSymbol(((hps === null) ? xaTrImplNameC(tlow, tycomp, mlow) : xaTrBimplName(tlow, tycomp, mlow)));
}

/**
 * Header of one lowered impl method: the bare helper name, or a constrained generic header over the type
 * parameters of a parameterized impl.
 */
export function xaTrMethodHdr(nm: unknown, hps: unknown): unknown {
  if ((hps === null)) {
    return nm;
  } else {
    return cons(nm, hps);
  }
}

/** Lowers one impl method `def` to its mangled definition after checking it against the trait signature. */
export function xaTrLowerMethod(d: unknown, trec: unknown, tlow: unknown, tdisp: unknown, tycomp: unknown, tydisp: unknown, tysym: unknown, hps: unknown, seen: unknown, ctx: unknown): unknown {
  const _sh = (
    (pairp(d) &&
      symbolp(head(d)) &&
      al_truthy(xaProperListP(d)) &&
      al_truthy(xaStrIn(stringDowncase(al_str(head(d))), "def", "defun")) &&
      pairp(tail(d)) &&
      symbolp(nth(1n, d)) &&
      pairp(tail(tail(d))))
      ? true
      : (() => { throw new Error(("Impl error: expected (def method ((x T) ...) -> R body) in impl of trait " + (tdisp + (" for " + tydisp)))); })()
  );
  const mdisp = al_str(nth(1n, d));
  const mlow0 = stringDowncase(mdisp);
  const tp = nth(1n, trec);
  const mrec = xaTrFindMethod(nth(2n, trec), mlow0);
  const mlow = ((mrec === null) ? mlow0 : nth(0n, mrec));
  const _known = (
    (mrec === null)
      ? (() => { throw new Error(("Impl error: trait " + (tdisp + (" has no method " + mdisp)))); })()
      : true
  );
  const _dup = (
    al_truthy(xaSbHasP(mlow, seen))
      ? (() => { throw new Error(("Impl error: duplicate method " + (mdisp + (" in impl of trait " + (tdisp + (" for " + tydisp)))))); })()
      : true
  );
  const ips = nth(2n, d);
  const sig = xaSplitDefunSig(tail(tail(tail(d))));
  const hasret = nth(0n, sig);
  const rawret = nth(1n, sig);
  const hascap = nth(2n, sig);
  const rawcap = nth(3n, sig);
  const body = nth(4n, sig);
  const _r = (
    al_truthy(hasret)
      ? true
      : (() => { throw new Error(("Impl error: method " + (mdisp + (" of trait " + (tdisp + (" for " + (tydisp + " must declare a return type"))))))); })()
  );
  const _b = (
    pairp(body)
      ? true
      : (() => { throw new Error(("Impl error: method " + (mdisp + (" of trait " + (tdisp + (" for " + (tydisp + " has no body"))))))); })()
  );
  const _res = (
    al_truthy(xaTrParamsBindResultP(ips))
      ? (() => { throw new Error(("Impl error: method " + (mdisp + (" of trait " + (tdisp + (" for " + (tydisp + " may not name a parameter result (result names the return value in contracts)"))))))); })()
      : true
  );
  const _p = xaTrChkParams(ips, nth(2n, mrec), tp, tysym, mdisp, tdisp, tydisp, 0n, ctx);
  const want = xaTrSubstTp(nth(3n, mrec), tp, tysym);
  const _rt = (
    al_equal(xaTrTyKey(xaTrExpTy(rawret, null, ctx)), xaTrTyKey(want))
      ? true
      : (() => { throw new Error(("Impl error: method " + (mdisp + (" of trait " + (tdisp + (" for " + (tydisp + (" must return " + xaTrTyShow(want))))))))); })()
  );
  const _ef = (
    al_truthy(xaTrEffSameP(xaTrNormEffs(hascap, rawcap), nth(4n, mrec)))
      ? true
      : (() => { throw new Error(("Impl error: method " + (mdisp + (" of trait " + (tdisp + (" for " + (tydisp + " declares effects that differ from the trait"))))))); })()
  );
  const nm = xaTrMethodSym(tlow, tycomp, mlow, hps);
  const tctr = xaTrCarryCtrs(xaNthSafe(6n, mrec), xaTrCtrBinds(nth(2n, mrec), ips, null), null);
  const body2 = xaAppendFast(tctr, body);
  const tail_2 = (al_truthy(hascap) ? cons(rawcap, body2) : body2);
  return cons(
    mlow,
    cons(sym("def"), cons(xaTrMethodHdr(nm, hps), cons(ips, cons(sym("->"), cons(rawret, tail_2)))))
  );
}

/**
 * Positional `let` bindings carrying a trait method's parameters onto one impl's: `(x n)` binds the trait's name
 * `x` to the impl parameter `n` in the same slot. Slots whose names agree, and `result`, need no binding.
 */
export function xaTrCtrBinds(tps: unknown, ips: unknown, acc: unknown): unknown {
  if (((pairp(tps) === null) || (pairp(ips) === null))) {
    return reverse(acc);
  } else {
    const tn = head(head(tps));
    const ip = head(ips);
    const in_ = ((pairp(ip) && symbolp(head(ip)) && (!(head(ip) === null))) ? head(ip) : null);
    return xaTrCtrBinds(tail(tps), tail(ips), (
      ((in_ === null) ||
        (tn === null) ||
        al_equal(tn, stringDowncase(al_str(in_))) ||
        al_equal(tn, "result"))
        ? acc
        : cons([stringToSymbol(tn), in_], acc)
    ));
  }
}

/** Pushes the reversed prefix back onto a list tail, rebuilding a list in source order. */
export function xaTrRevOnto(acc: unknown, tail_2: unknown): unknown {
  if ((acc === null)) {
    return tail_2;
  } else {
    return xaTrRevOnto(tail(acc), cons(head(acc), tail_2));
  }
}

/** Wraps every predicate of one contract clause in the `let` of `binds`. */
export function xaTrWrapPreds(ps: unknown, binds: unknown, acc: unknown): unknown {
  if ((pairp(ps) === null)) {
    return reverse(acc);
  } else {
    return xaTrWrapPreds(tail(ps), binds, cons([sym("let"), binds, head(ps)], acc));
  }
}

/**
 * The `requires`/`ensures` clauses of a trait method carried onto one impl, in declaration order, every predicate
 * in scope of the trait's parameter names bound to the impl's: capture-free by construction (a local binder of the
 * contract shadows nothing it should not), the meaning alien-lean's capture-avoiding substitution gives the same
 * contract. They precede the impl's own contracts in its lowered body, so `--check-contracts` checks every impl
 * against the trait; a `decreases` clause only describes the trait and is skipped.
 */
export function xaTrCarryCtrs(cs: unknown, binds: unknown, acc: unknown): unknown {
  if ((pairp(cs) === null)) {
    return reverse(acc);
  } else if (al_truthy(xaStrIn(stringDowncase(al_str(head(head(cs)))), "requires", "ensures"))) {
    return xaTrCarryCtrs(tail(cs), binds, cons(
      ((binds === null) ? head(cs) : cons(head(head(cs)), xaTrWrapPreds(tail(head(cs)), binds, null))),
      acc
    ));
  } else {
    return xaTrCarryCtrs(tail(cs), binds, acc);
  }
}

/** Lowers each method of one impl, returning `(lowered-defs . implemented-method-set)`. */
export function xaTrLowerMethods(ds: unknown, trec: unknown, tlow: unknown, tdisp: unknown, tycomp: unknown, tydisp: unknown, tysym: unknown, hps: unknown, seen: unknown, acc: unknown, ctx: unknown): unknown {
  if ((ds === null)) {
    return cons(reverse(acc), seen);
  } else {
    const r = xaTrLowerMethod(head(ds), trec, tlow, tdisp, tycomp, tydisp, tysym, hps, seen, ctx);
    return xaTrLowerMethods(tail(ds), trec, tlow, tdisp, tycomp, tydisp, tysym, hps, xaAvlPut(head(r), true, seen), cons(tail(r), acc), ctx);
  }
}

/**
 * Typed parameters of an inherited default method at one impl's target type: the trait's own parameter names
 * keep their spelling, so the default body binds exactly the names it was written against.
 */
export function xaTrDefaultParams(ps: unknown, tp: unknown, tysym: unknown, acc: unknown): unknown {
  if ((pairp(ps) === null)) {
    return reverse(acc);
  } else {
    return xaTrDefaultParams(tail(ps), tp, tysym, cons([stringToSymbol(head(head(ps))), xaTrSubstTp(tail(head(ps)), tp, tysym)], acc));
  }
}

/**
 * Substitutes the trait's type parameter `tp` with one impl's target type inside every type annotation of an
 * inherited default method body. Module flattening already qualified the body's member references when the
 * trait was declared inside `(module m ...)` (`xa-mod-rw-trait-method` rewrites a default entry exactly as an
 * impl method), so nothing here touches a call head, a binder name or quoted data: re-qualifying them here
 * renamed the `cmp` of `(let ((cmp ...)) ...)` into a module member and unbound the body's own local.
 */
export function xaTrDmSubst(xs: unknown, tp: unknown, tysym: unknown): unknown {
  if ((pairp(xs) === null)) {
    return xs;
  } else {
    return xaTrDmList(xs, tp, tysym, null);
  }
}

/** Rewrites each element of a form's spine, preserving a dotted tail. */
export function xaTrDmList(xs: unknown, tp: unknown, tysym: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return reverse(acc);
  } else if ((pairp(xs) === null)) {
    return xaTrRevOnto(acc, xs);
  } else {
    return xaTrDmList(tail(xs), tp, tysym, cons(xaTrDmExpr(head(xs), tp, tysym), acc));
  }
}

/**
 * Rewrites one expression, descending into the binding forms that carry type annotations and stopping at
 * quoted data.
 */
export function xaTrDmExpr(x: unknown, tp: unknown, tysym: unknown): unknown {
  if ((pairp(x) === null)) {
    return x;
  } else {
    const hn = (symbolp(head(x)) ? stringDowncase(al_str(head(x))) : null);
    if ((hn === null)) {
      return xaTrDmList(x, tp, tysym, null);
    } else if (al_truthy(xaStrIn(hn, "quote", "quasiquote", "__xa_vec_lit"))) {
      return x;
    } else if ((al_truthy(xaStrIn(hn, "let", "let*", "par-let")) && pairp(tail(x)) && pairp(nth(1n, x)))) {
      return cons(
        head(x),
        cons(xaTrDmBnds(nth(1n, x), tp, tysym, null), xaTrDmList(tail(tail(x)), tp, tysym, null))
      );
    } else if ((al_equal(hn, "lambda") && pairp(tail(x)))) {
      return xaTrDmLambda(x, tp, tysym);
    } else if ((al_truthy(xaStrIn(hn, "bind", "mv-let")) && pairp(tail(x)) && pairp(tail(tail(x))))) {
      return cons(
        head(x),
        cons(xaTrDmBinders(nth(1n, x), tp, tysym, null), xaTrDmList(tail(tail(x)), tp, tysym, null))
      );
    } else {
      return xaTrDmList(x, tp, tysym, null);
    }
  }
}

/**
 * Rewrites one `let`/`let*`/`par-let` binding list: a typed `((x T) init)` binder substitutes `T` and every
 * initializer is rewritten, while the binder's own name is left exactly as written.
 */
export function xaTrDmBnds(bs: unknown, tp: unknown, tysym: unknown, acc: unknown): unknown {
  if ((pairp(bs) === null)) {
    return reverse(acc);
  } else {
    return xaTrDmBnds(tail(bs), tp, tysym, cons(xaTrDmBnd(head(bs), tp, tysym), acc));
  }
}

/** Rewrites one binding entry's binder and initializer. */
export function xaTrDmBnd(b: unknown, tp: unknown, tysym: unknown): unknown {
  if ((pairp(b) === null)) {
    return b;
  } else {
    return cons(xaTrDmBinder(head(b), tp, tysym), xaTrDmList(tail(b), tp, tysym, null));
  }
}

/**
 * Rewrites one binder: `(x T)` and `(x T pred)` substitute `T` (and rewrite the refinement predicate); a bare
 * `x` is a value name and is never substituted, so a local spelled like the type parameter keeps its name.
 */
export function xaTrDmBinder(v: unknown, tp: unknown, tysym: unknown): unknown {
  if ((pairp(v) && pairp(tail(v)))) {
    return cons(head(v), cons(xaTrSubstTp(nth(1n, v), tp, tysym), xaTrDmList(tail(tail(v)), tp, tysym, null)));
  } else {
    return v;
  }
}

/** Rewrites a typed binder list (`lambda` parameters, `bind` and `mv-let` binders). */
export function xaTrDmBinders(ps: unknown, tp: unknown, tysym: unknown, acc: unknown): unknown {
  if ((ps === null)) {
    return reverse(acc);
  } else if ((pairp(ps) === null)) {
    return xaTrRevOnto(acc, ps);
  } else {
    return xaTrDmBinders(tail(ps), tp, tysym, cons(xaTrDmBinder(head(ps), tp, tysym), acc));
  }
}

/** Rewrites a nested `lambda`: its typed parameters, then its optional `-> R` return annotation and body. */
export function xaTrDmLambda(x: unknown, tp: unknown, tysym: unknown): unknown {
  return cons(
    head(x),
    cons(xaTrDmBinders(nth(1n, x), tp, tysym, null), xaTrDmLamRest(tail(tail(x)), tp, tysym))
  );
}

/** Rewrites a lambda's optional `-> R` return annotation and then everything after it. */
export function xaTrDmLamRest(rest: unknown, tp: unknown, tysym: unknown): unknown {
  if ((pairp(rest) && symbolp(head(rest)) && al_equal(al_str(head(rest)), "->") && pairp(tail(rest)))) {
    return cons(
      head(rest),
      cons(xaTrSubstTp(nth(1n, rest), tp, tysym), xaTrDmList(tail(tail(rest)), tp, tysym, null))
    );
  } else {
    return xaTrDmList(rest, tp, tysym, null);
  }
}

/**
 * Capability clause of an inherited default method, or nil when the trait declares it pure: the clause a `def`
 * takes, which names no capability at all for a pure method.
 */
export function xaTrDefaultCaps(effs: unknown): unknown {
  if ((effs === null)) {
    return null;
  } else if ((tail(effs) === null)) {
    return stringToSymbol(head(effs));
  } else {
    return xaTrSyms(effs, null);
  }
}

/**
 * Builds the lowered definition one impl inherits for a defaulted trait method it omits: the trait's own
 * parameter names, signature, contracts and body at the impl's target type, under the impl helper name of the
 * shared naming contract. Every parameter is concrete there, so Pass B resolves the sibling and supertrait
 * method calls of the body to the target's own impls and the inherited method dispatches no more than a
 * written one. The trait's `requires`/`ensures`/`decreases` clauses travel with the body, exactly as
 * `xa-tr-lower-method` carries them onto a written impl method, and the trait's type parameter is substituted
 * through every type annotation the body declares.
 */
export function xaTrDefaultDef(mrec: unknown, tlow: unknown, tp: unknown, tycomp: unknown, tysym: unknown, hps: unknown, ctx: unknown): unknown {
  const nm = xaTrMethodSym(tlow, tycomp, nth(0n, mrec), hps);
  const ps = xaTrDefaultParams(nth(2n, mrec), tp, tysym, null);
  const ret = xaTrSubstTp(nth(3n, mrec), tp, tysym);
  const cap = xaTrDefaultCaps(nth(4n, mrec));
  const ctrs = xaTrDmSubst(xaTrCarryCtrs(xaNthSafe(6n, mrec), null, null), tp, tysym);
  const body = xaTrDmSubst(nth(7n, mrec), tp, tysym);
  const body2 = xaAppendFast(ctrs, body);
  const tail_2 = ((cap === null) ? body2 : cons(cap, body2));
  return cons(sym("def"), cons(xaTrMethodHdr(nm, hps), cons(ps, cons(sym("->"), cons(ret, tail_2)))));
}

/**
 * Fails closed when an impl leaves a required trait method unimplemented, and generates the inherited
 * definition of every defaulted method it omits.
 */
export function xaTrInheritMethods(recs: unknown, seen: unknown, tlow: unknown, tp: unknown, tdisp: unknown, tycomp: unknown, tydisp: unknown, tysym: unknown, hps: unknown, ctx: unknown, acc: unknown): unknown {
  if ((recs === null)) {
    return reverse(acc);
  } else if (al_truthy(xaSbHasP(nth(0n, head(recs)), seen))) {
    return xaTrInheritMethods(tail(recs), seen, tlow, tp, tdisp, tycomp, tydisp, tysym, hps, ctx, acc);
  } else if ((xaNthSafe(7n, head(recs)) === null)) {
    throw new Error(("Impl error: impl of trait " + (tdisp + (" for " + (tydisp + (" is missing method " + nth(1n, head(recs))))))));
  } else {
    return xaTrInheritMethods(tail(recs), seen, tlow, tp, tdisp, tycomp, tydisp, tysym, hps, ctx, cons(xaTrDefaultDef(head(recs), tlow, tp, tycomp, tysym, hps, ctx), acc));
  }
}

/**
 * Fail-closed backstop for the naming contract: rejects two distinct `(trait, type, method)` triples that would
 * generate one `__xat_impl_` name. The z-encoding of `xa-tr-zenc` is injective, so `(impl (Ord A-B) ...)` and
 * `(impl (Ord A_B) ...)` lower to `__xat_impl_ord_az2db_cmp` and `__xat_impl_ord_az5fb_cmp` and this never fires;
 * it keeps a later generated `def` from silently answering both dispatch sites should the encoding ever regress.
 */
export function xaTrChkImplNameUniq(mangled: unknown, owner: unknown, ctx: unknown): unknown {
  const prev = xaAvlGet(("mn:" + mangled), ctx);
  if (((prev === null) || al_equal(tail(prev), owner))) {
    return xaAvlPut(("mn:" + mangled), owner, ctx);
  } else {
    throw new Error(("Impl error: trait impl methods " + (tail(prev) + (" and " + (owner + (" both generate " + (mangled + "; rename one so the generated names stay distinct")))))));
  }
}

/**
 * Binds each of a trait's methods for one impl target to its generated helper name, checking first that no
 * other impl method already claims that name.
 */
export function xaTrRegImplMethods(recs: unknown, tlow: unknown, tyident: unknown, tycomp: unknown, ctx: unknown): unknown {
  if ((recs === null)) {
    return ctx;
  } else {
    const m = nth(0n, head(recs));
    const owner = (tlow + ("|" + (tyident + ("|" + m))));
    const mangled = xaTrImplNameC(tlow, tycomp, m);
    const ctx1 = xaTrChkImplNameUniq(mangled, owner, ctx);
    return xaTrRegImplMethods(tail(recs), tlow, tyident, tycomp, xaAvlPut(("im:" + owner), mangled, ctx1));
  }
}

/** Records one impl of the program for the supertrait check that runs once the whole top level is lowered. */
export function xaTrNoteImpl(tlow: unknown, tdisp: unknown, tysym: unknown, tydisp: unknown, pat: unknown, ctx: unknown): unknown {
  return xaAvlPut(" ?impls", cons([tlow, tdisp, tysym, tydisp, pat], xaTrImplNotes(ctx)), ctx);
}

/** The impl records noted so far, in reverse declaration order. */
export function xaTrImplNotes(ctx: unknown): unknown {
  const h = xaAvlGet(" ?impls", ctx);
  if ((h === null)) {
    return null;
  } else {
    return tail(h);
  }
}

/**
 * Validates one `(impl (Trait Type) (def method ...) ...)` and returns `(lowered-defs . ctx)`. The target is a
 * named type: a structured one such as `(list i64)` is implemented through a parameterized impl of its
 * constructor (`xa-tr-lower-pimpl`), which keeps one impl per trait and constructor and so keeps coherence
 * decidable without an overlap search.
 */
export function xaTrLowerImpl(f: unknown, ctx: unknown): unknown {
  const hdr = (pairp(tail(f)) ? nth(1n, f) : null);
  const _sh = (
    (al_truthy(xaProperListP(f)) &&
      pairp(hdr) &&
      al_truthy(xaProperListP(hdr)) &&
      symbolp(head(hdr)) &&
      pairp(tail(hdr)) &&
      (tail(tail(hdr)) === null))
      ? true
      : (() => { throw new Error("Impl error: expected (impl (Trait Type) (def method ((x T) ...) -> R body) ...)"); })()
  );
  const tdisp = al_str(head(hdr));
  const tlow = stringDowncase(tdisp);
  const trhit = xaAvlGet(("t:" + tlow), ctx);
  const _tk = (
    (trhit === null)
      ? (() => { throw new Error(("Impl error: unknown trait " + tdisp)); })()
      : true
  );
  const trec = tail(trhit);
  const tysym = nth(1n, hdr);
  const tydisp = xaTrTyShow(tysym);
  const tylow = xaTrTyname(tysym);
  const tyhit = ((tylow === null) ? null : xaAvlGet(("ty:" + tylow), ctx));
  const _tyk = (
    ((al_truthy(tylow) && al_truthy(xaTrPrimTypeP(tylow))) || (!(tyhit === null)))
      ? true
      : (() => { throw new Error(("Impl error: invalid target type " + (tydisp + (" for trait " + (tdisp + "; a structured target is implemented by (impl ((a Trait) ...) (Trait (C a ...)) ...)"))))); })()
  );
  const tycomp = xaTrZenc(tylow);
  const ikey = ("i:" + (tlow + ("|" + tylow)));
  const _dup = (
    al_truthy(xaSbHasP(ikey, ctx))
      ? (() => { throw new Error(("Impl error: duplicate impl of trait " + (tdisp + (" for " + tydisp)))); })()
      : true
  );
  const ds = tail(tail(f));
  const _d0 = (
    pairp(ds)
      ? true
      : (() => { throw new Error(("Impl error: impl of trait " + (tdisp + (" for " + (tydisp + " has no methods"))))); })()
  );
  const lr = xaTrLowerMethods(ds, trec, tlow, tdisp, tycomp, tydisp, tysym, null, null, null, ctx);
  const inh = xaTrInheritMethods(nth(2n, trec), tail(lr), tlow, nth(1n, trec), tdisp, tycomp, tydisp, tysym, null, ctx, null);
  const ctx1 = xaAvlPut(ikey, tydisp, ctx);
  return cons(
    xaAppendFast(head(lr), inh),
    xaTrRegImplMethods(nth(2n, trec), tlow, tylow, tycomp, xaTrNoteImpl(tlow, tdisp, tysym, tydisp, null, xaTrNoteInherited(inh, xaTrNameMod(tlow), ctx1)))
  );
}

/**
 * Tests whether an `(impl ...)` form is parameterized: its second element is the trait application and its
 * first the type-parameter list, where a concrete impl already holds a method definition.
 */
export function xaTrPimplFormP(f: unknown): unknown {
  return (
    pairp(tail(f)) &&
    (
      pairp(tail(tail(f))) &&
      (
        pairp(nth(1n, f)) &&
        (
          pairp(nth(2n, f)) &&
          (
            symbolp(head(nth(2n, f))) &&
            (
              al_bool((!(head(nth(2n, f)) === null))) &&
              al_bool((xaStrIn(stringDowncase(al_str(head(nth(2n, f)))), "def", "defun") === null))
            )
          )
        )
      )
    )
  );
}

/**
 * Parses the type-parameter list of a parameterized impl into `((name Trait ...) ...)` in declaration order,
 * accepting a bare `a` for an unconstrained parameter and `(a Ord ...)` for a constrained one.
 */
export function xaTrPimplTps(xs: unknown, disp: unknown, seen: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return reverse(acc);
  } else if ((pairp(xs) === null)) {
    throw new Error(("Impl error: malformed type parameter list of impl of trait " + disp));
  } else {
    const p = head(xs);
    const s = ((symbolp(p) && (!(p === null))) ? p : ((pairp(p) && al_truthy(xaProperListP(p)) && symbolp(head(p)) && (!(head(p) === null))) ? head(p) : (() => { throw new Error(("Impl error: malformed type parameter list of impl of trait " + disp)); })()));
    const nm = stringDowncase(al_str(s));
    const _v = (
      (al_truthy(xaPrimTypeNameP(nm)) ||
        al_truthy(xaSymBangP(s)) ||
        (stringFind(al_str(s), "/", 0n) >= 0n) ||
        al_truthy(xaSbHasP(nm, seen)))
        ? (() => { throw new Error(("Impl error: invalid type parameter " + (al_str(s) + (" of impl of trait " + disp)))); })()
        : true
    );
    const ts = (pairp(p) ? xaTrCnames(tail(p), ("impl of trait " + disp), al_str(s), null) : null);
    return xaTrPimplTps(tail(xs), disp, xaAvlPut(nm, true, seen), cons(cons(nm, ts), acc));
  }
}

/** Header type parameters of the templates one parameterized impl lowers to, mirroring its own declaration. */
export function xaTrPimplHps(tps: unknown, acc: unknown): unknown {
  if ((tps === null)) {
    return reverse(acc);
  } else {
    const p = head(tps);
    return xaTrPimplHps(tail(tps), cons(
      (
        (tail(p) === null)
          ? stringToSymbol(head(p))
          : cons(stringToSymbol(head(p)), xaTrSyms(tail(p), null))
      ),
      acc
    ));
  }
}

/**
 * Lowercase names of the target arguments of a parameterized impl `(C a b)`, or nil when any argument is not a
 * distinct type parameter the impl declares: a blanket impl abstracts over its whole target, never over part.
 */
export function xaTrTargNames(xs: unknown, tps: unknown, seen: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return reverse(acc);
  } else if ((pairp(xs) === null)) {
    return null;
  } else if (((symbolp(head(xs)) && al_bool((!(head(xs) === null)))) === null)) {
    return null;
  } else {
    const nm = stringDowncase(al_str(head(xs)));
    if (((xaTrCpMemberP(nm, tps) === null) || al_truthy(xaSbHasP(nm, seen)))) {
      return null;
    } else {
      return xaTrTargNames(tail(xs), tps, xaAvlPut(nm, true, seen), cons(nm, acc));
    }
  }
}

/** Validates every constraint of a parameterized impl's type parameters against the declared traits. */
export function xaTrChkPimplTps(tps: unknown, disp: unknown, ctx: unknown): unknown {
  if ((tps === null)) {
    return true;
  } else {
    const _c = xaTrChkTraits(tail(head(tps)), head(head(tps)), ("impl of trait " + disp), ctx);
    return xaTrChkPimplTps(tail(tps), disp, ctx);
  }
}

/**
 * Validates one `(impl ((a Trait) ...) (Trait (C a ...)) (def method ...) ...)` and returns
 * `(method-templates . ctx)`. Coherence is enforced here: one parameterized impl per trait and constructor,
 * and never alongside a concrete impl of the same trait for a target of that constructor.
 */
export function xaTrLowerPimpl(f: unknown, ctx: unknown): unknown {
  const tpsraw = nth(1n, f);
  const hdr = nth(2n, f);
  const _sh = (
    (al_truthy(xaProperListP(f)) &&
      al_truthy(xaProperListP(hdr)) &&
      symbolp(head(hdr)) &&
      pairp(tail(hdr)) &&
      (tail(tail(hdr)) === null))
      ? true
      : (() => { throw new Error("Impl error: expected (impl ((a Trait) ...) (Trait (C a ...)) (def method ...) ...)"); })()
  );
  const tdisp = al_str(head(hdr));
  const tlow = stringDowncase(tdisp);
  const trhit = xaAvlGet(("t:" + tlow), ctx);
  const _tk = (
    (trhit === null)
      ? (() => { throw new Error(("Impl error: unknown trait " + tdisp)); })()
      : true
  );
  const trec = tail(trhit);
  const tps = xaTrPimplTps(tpsraw, tdisp, null, null);
  const _ct = xaTrChkPimplTps(tps, tdisp, ctx);
  const tysym = nth(1n, hdr);
  const tydisp = xaTrTyShow(tysym);
  const _tc = (
    (pairp(tysym) &&
      al_truthy(xaProperListP(tysym)) &&
      symbolp(head(tysym)) &&
      (!(head(tysym) === null)) &&
      pairp(tail(tysym)))
      ? true
      : (() => { throw new Error(("Impl error: invalid target type " + (tydisp + (" for trait " + tdisp)))); })()
  );
  const chead = stringDowncase(al_str(head(tysym)));
  const targs = xaTrTargNames(tail(tysym), tps, null, null);
  const _ta = (
    (al_truthy(targs) && al_equal(xaListLen(targs), xaListLen(tps)))
      ? true
      : (() => { throw new Error(("Impl error: target " + (tydisp + (" of trait " + (tdisp + " must apply its constructor to each declared type parameter exactly once"))))); })()
  );
  const _ca = xaTrChkCtor(chead, xaListLen(targs), tdisp, tydisp, ctx);
  const pkey = ("p:" + (tlow + ("|" + chead)));
  const _dup = (
    al_truthy(xaSbHasP(pkey, ctx))
      ? (() => { throw new Error(("Impl error: overlapping impls of trait " + (tdisp + (" for " + (tydisp + " and for an earlier target of the same constructor"))))); })()
      : true
  );
  const hps = xaTrPimplHps(tps, null);
  const hcomp = xaTrZenc(chead);
  const ds = tail(tail(tail(f)));
  const _d0 = (
    pairp(ds)
      ? true
      : (() => { throw new Error(("Impl error: impl of trait " + (tdisp + (" for " + (tydisp + " has no methods"))))); })()
  );
  const lr = xaTrLowerMethods(ds, trec, tlow, tdisp, hcomp, tydisp, tysym, hps, null, null, ctx);
  const inh = xaTrInheritMethods(nth(2n, trec), tail(lr), tlow, nth(1n, trec), tdisp, hcomp, tydisp, tysym, hps, ctx, null);
  const ctx1 = xaAvlPut(pkey, [tps, targs, tysym, tydisp], ctx);
  return cons(
    xaAppendFast(head(lr), inh),
    xaTrNoteImpl(tlow, tdisp, tysym, tydisp, tps, xaTrNoteInherited(inh, xaTrNameMod(tlow), ctx1))
  );
}

/** Tests whether any header parameter carries a `(a Trait ...)` constraint list. */
export function xaTrCparamListP(ps: unknown): unknown {
  if ((ps === null)) {
    return null;
  } else if ((pairp(ps) === null)) {
    return null;
  } else if (pairp(head(ps))) {
    return true;
  } else {
    return xaTrCparamListP(tail(ps));
  }
}

/** Tests whether a `def` header declares at least one trait-constrained type parameter. */
export function xaTrCparamHdrP(hdr: unknown): unknown {
  if ((pairp(hdr) && al_truthy(xaProperListP(hdr)))) {
    return xaTrCparamListP(tail(hdr));
  } else {
    return null;
  }
}

/**
 * Lowercase name a `def`/`def-`/`defun`/`defun-local` header declares, or nil for a malformed header; both the
 * plain `(def f ...)` and the generic `(def (f a) ...)` spellings are accepted without validating them yet.
 */
export function xaTrDefName(f: unknown): unknown {
  const nm = xaDefHdrName(nth(1n, f));
  if (((nm === null) || (symbolp(nm) === null))) {
    return null;
  } else {
    return stringDowncase(al_str(nm));
  }
}

/**
 * Tests whether a name intrudes on the `__xat_` namespace the trait lowering owns (impl helpers
 * `__xat_impl_<trait>_<type>_<method>`, specializations `<fn>__xat_<type>...` and template checks).
 */
export function xaTrReservedNameP(nm: unknown): unknown {
  if ((nm === null)) {
    return null;
  } else {
    return al_bool((stringFind(nm, "__xat_", 0n) >= 0n));
  }
}

/**
 * Lowercase names of the fields of a struct or of one ADT variant (`f` or `(f T)` entries): every generated
 * accessor and updater name is derived from one of them.
 */
export function xaTrFieldNames(fields: unknown, acc: unknown): unknown {
  if ((pairp(fields) === null)) {
    return acc;
  } else {
    const fl = head(fields);
    const nm = ((symbolp(fl) && (!(fl === null))) ? stringDowncase(al_str(fl)) : ((pairp(fl) && symbolp(head(fl)) && (!(head(fl) === null))) ? stringDowncase(al_str(head(fl))) : null));
    return xaTrFieldNames(tail(fields), ((nm === null) ? acc : cons(nm, acc)));
  }
}

/** Lowercase names the variants of one `data` declaration bind: each constructor and its field names. */
export function xaTrVariantNames(vars: unknown, acc: unknown): unknown {
  if ((pairp(vars) === null)) {
    return acc;
  } else {
    const v = head(vars);
    return xaTrVariantNames(tail(vars), ((symbolp(v) && (!(v === null))) ? cons(stringDowncase(al_str(v)), acc) : ((pairp(v) && symbolp(head(v)) && (!(head(v) === null))) ? xaTrFieldNames(tail(v), cons(stringDowncase(al_str(head(v))), acc)) : acc)));
  }
}

/**
 * Lowercase names of the methods a trait declaration introduces as global call names, a default method's own
 * name included (its entry is headed by the `def` keyword, not by the method name).
 */
export function xaTrMethodNames(ms: unknown, acc: unknown): unknown {
  if ((pairp(ms) === null)) {
    return acc;
  } else {
    return xaTrMethodNames(tail(ms), xaTrConsMethodName(head(ms), acc));
  }
}

/**
 * Name one trait body entry binds as a global call name, or the accumulator unchanged for an entry that binds
 * none (the `:super` keyword and the supertrait clauses that follow it).
 */
export function xaTrConsMethodName(m: unknown, acc: unknown): unknown {
  if (al_truthy(xaTrDmethodP(m))) {
    return cons(stringDowncase(al_str(nth(1n, m))), acc);
  } else if ((pairp(m) && symbolp(head(m)) && (!(head(m) === null)))) {
    return cons(stringDowncase(al_str(head(m))), acc);
  } else {
    return acc;
  }
}

/**
 * Lowercase names one top-level form binds: a definition, macro, FFI import or `defvar` name, a struct or ADT
 * with its fields, variants and variant fields, a type alias, or a trait with its methods. A form left wrapped
 * by module flattening is read through its `__xa_mod_top` wrapper. Every name a generated helper (`make-`, `-p`,
 * accessor, updater, constructor) can be derived from is included.
 */
export function xaTrBinderNames(f: unknown): unknown {
  if (((pairp(f) && (symbolp(head(f)) && pairp(tail(f)))) === null)) {
    return null;
  } else {
    const hn = stringDowncase(al_str(head(f)));
    const disp = xaTrHdrDisp(nth(1n, f));
    if (al_equal(hn, "__xa_mod_top")) {
      if (pairp(tail(tail(f)))) {
        return xaTrBinderNames(nth(2n, f));
      } else {
        return null;
      }
    } else if (al_truthy(xaStrIn(hn, "def", "def-", "defun", "defun-local"))) {
      const nm = xaTrDefName(f);
      if ((nm === null)) {
        return null;
      } else {
        return [nm];
      }
    } else if (al_truthy(xaStrIn(hn, "defmacro", "extern-c", "defvar"))) {
      if ((symbolp(nth(1n, f)) && (!(nth(1n, f) === null)))) {
        return [stringDowncase(al_str(nth(1n, f)))];
      } else {
        return null;
      }
    } else if ((disp === null)) {
      return null;
    } else if (al_truthy(xaStrIn(hn, "struct", "defstruct"))) {
      return xaTrFieldNames(tail(tail(f)), [stringDowncase(disp)]);
    } else if (al_equal(hn, "data")) {
      return xaTrVariantNames(tail(tail(f)), [stringDowncase(disp)]);
    } else if (al_equal(hn, "type")) {
      return [stringDowncase(disp)];
    } else if (al_equal(hn, "trait")) {
      return xaTrMethodNames(tail(tail(f)), [stringDowncase(disp)]);
    } else {
      return null;
    }
  }
}

/** First name of a list that intrudes on the reserved `__xat_` namespace, or nil. */
export function xaTrFirstReserved(nms: unknown): unknown {
  if ((nms === null)) {
    return null;
  } else if (al_truthy(xaTrReservedNameP(head(nms)))) {
    return head(nms);
  } else {
    return xaTrFirstReserved(tail(nms));
  }
}

/**
 * Fails closed before the trait passes lower anything when user source binds a `__xat_` name at the top level:
 * a definition, an ADT constructor or field, a struct, macro, FFI import or alias so named would otherwise
 * silently take the place of a generated impl helper or specialization. Only binders are rejected, so a program
 * may still call a generated name by the shared naming contract.
 */
export function xaTrChkReserved(forms: unknown): unknown {
  if ((forms === null)) {
    return true;
  } else {
    const bad = xaTrFirstReserved(xaTrBinderNames(head(forms)));
    if ((bad === null)) {
      return xaTrChkReserved(tail(forms));
    } else {
      throw new Error(("Trait error: forbidden internal compiler name " + (bad + ": the __xat_ prefix is reserved for trait lowering")));
    }
  }
}

/**
 * Detects forms the compiler itself prepared: the embedded stdlib region `(__xa_std_begin)` is only added by
 * `xa-prep-std-forms` after a full expansion, and user source can never spell an `__xa_` form. The sandbox and
 * JIT front ends re-scan their own expansion through `xa-scan-top-loop`, so this marks a second run in which
 * every `__xat_` definition is a helper the first run generated.
 */
export function xaTrPreparedP(forms: unknown): unknown {
  if ((forms === null)) {
    return null;
  } else if ((pairp(head(forms)) && al_equal(head(head(forms)), sym("__xa_std_begin")))) {
    return true;
  } else {
    return xaTrPreparedP(tail(forms));
  }
}

/** Scans the top level for trait syntax, constrained generic headers, or a binder taking a reserved name. */
export function xaTrNeedsLoop(forms: unknown): unknown {
  if ((forms === null)) {
    return null;
  } else {
    const f = head(forms);
    if ((pairp(f) && symbolp(head(f)) && pairp(tail(f)))) {
      const hn = stringDowncase(al_str(head(f)));
      if ((al_equal(hn, "trait") || al_equal(hn, "impl"))) {
        return true;
      } else if ((al_truthy(xaStrIn(hn, "def", "def-", "defun", "defun-local")) &&
        al_truthy(xaTrCparamHdrP(nth(1n, f))))) {
        return true;
      } else if ((!(xaTrFirstReserved(xaTrBinderNames(f)) === null))) {
        return true;
      } else {
        return xaTrNeedsLoop(tail(forms));
      }
    } else {
      return xaTrNeedsLoop(tail(forms));
    }
  }
}

/**
 * Whole-program gate: both trait passes are skipped unless the program uses the feature at all. A binder taking
 * a reserved `__xat_` name counts, so Pass A reaches it and rejects it even in a trait-free program. Forms the
 * compiler already expanded (`xa-tr-prepared-p`) never need the passes again: re-running Pass A there would
 * reject the impl helpers and specializations the first run generated, so the passes are idempotent.
 */
export function xaTrNeedsP(forms: unknown): unknown {
  if (al_truthy(xaTrPreparedP(forms))) {
    return null;
  } else {
    return xaTrNeedsLoop(forms);
  }
}

/**
 * Separate-compilation gate: a unit with no trait syntax of its own still needs both passes when a sibling's
 * XIF1 preamble carries trait or impl metadata, which is the only way its trait-method calls resolve.
 */
export function xaTrIfmNeedsP(ifm: unknown): unknown {
  if ((ifm === null)) {
    return null;
  } else {
    const f = head(ifm);
    if ((pairp(f) &&
      symbolp(head(f)) &&
      al_truthy(xaStrIn(stringDowncase(al_str(head(f))), "__xa_trait_meta", "__xa_impl_meta")))) {
      return true;
    } else {
      return xaTrIfmNeedsP(tail(ifm));
    }
  }
}

/**
 * Module a surface `(impl ...)` block was written in: the prefix module flattening gave its method definitions,
 * or nil for an impl written at the top level. The lowered helpers of a module's impl keep that module's
 * privacy, so its methods may call the module's own private helpers exactly as its functions do.
 */
export function xaTrImplOwner(f: unknown): unknown {
  return xaTrImplOwnerLoop(tail(f));
}

/**
 * First module prefix a method definition inside an impl block carries, skipping the header forms that
 * precede it (a parameterized impl writes its type parameters and target before the first `def`).
 */
export function xaTrImplOwnerLoop(xs: unknown): unknown {
  if ((pairp(xs) === null)) {
    return null;
  } else if ((pairp(head(xs)) &&
    symbolp(head(head(xs))) &&
    (!(head(head(xs)) === null)) &&
    al_truthy(xaStrIn(stringDowncase(al_str(head(head(xs)))), "def", "defun")) &&
    pairp(tail(head(xs))) &&
    symbolp(nth(1n, head(xs))) &&
    (!(nth(1n, head(xs)) === null)))) {
    return xaTrNameMod(stringDowncase(al_str(nth(1n, head(xs)))));
  } else {
    return xaTrImplOwnerLoop(tail(xs));
  }
}

/**
 * Records the module that wrote one impl against each helper its methods lowered to, under the `io:` keys
 * `xa-tr-own-privs` reads back. The helpers carry the shared global naming contract, so their own names cannot
 * say which module's private helpers their bodies may call.
 */
export function xaTrNoteOwners(ds: unknown, owner: unknown, ctx: unknown): unknown {
  if ((ds === null)) {
    return ctx;
  } else {
    const nm = xaTrDefName(head(ds));
    return xaTrNoteOwners(tail(ds), owner, (
      ((nm === null) || al_truthy(xaSbHasP(("io:" + nm), ctx)))
        ? ctx
        : xaAvlPut(("io:" + nm), owner, ctx)
    ));
  }
}

/**
 * Records the trait's own module as the owner of every default method body an impl inherits. That body is the
 * trait declaration's code, copied verbatim from inside `(module m ...)`, so it keeps the privacy of the
 * module that wrote it and may call that module's `def-` helpers even when the impl itself is written outside
 * `m`. A written impl method records the module that wrote the impl instead, which `xa-tr-lower-loop` does
 * afterwards and which never overwrites an owner recorded here.
 */
export function xaTrNoteInherited(ds: unknown, tmod: unknown, ctx: unknown): unknown {
  if ((tmod === null)) {
    return ctx;
  } else {
    return xaTrNoteOwners(ds, tmod, ctx);
  }
}

/** Rewrites the program, dropping trait declarations and replacing each impl with its lowered methods. */
export function xaTrLowerLoop(forms: unknown, ctx: unknown, acc: unknown): unknown {
  if ((forms === null)) {
    return cons(reverse(acc), ctx);
  } else {
    const f = head(forms);
    if ((pairp(f) && symbolp(head(f)))) {
      const hn = stringDowncase(al_str(head(f)));
      if (al_equal(hn, "trait")) {
        return xaTrLowerLoop(tail(forms), ctx, acc);
      } else if (al_equal(hn, "impl")) {
        const r = (al_truthy(xaTrPimplFormP(f)) ? xaTrLowerPimpl(f, ctx) : xaTrLowerImpl(f, ctx));
        const own = xaTrImplOwner(f);
        const ctx1 = ((own === null) ? tail(r) : xaTrNoteOwners(head(r), own, tail(r)));
        return xaTrLowerLoop(tail(forms), ctx1, xaAppendFast(reverse(head(r)), acc));
      } else {
        return xaTrLowerLoop(tail(forms), ctx, cons(f, acc));
      }
    } else {
      return xaTrLowerLoop(tail(forms), ctx, cons(f, acc));
    }
  }
}

/**
 * Tests whether a type implements a trait through a registered impl of its exact shape, or through the
 * parameterized impl of its constructor: the structural coherence question a supertrait obligation asks.
 */
export function xaTrHasAnyImplP(tlow: unknown, ty: unknown, ctx: unknown): unknown {
  const ident = xaTrTyIdent(ty);
  const head_2 = xaTrTyHead(ty);
  return al_or(
    (al_truthy(ident) ? xaSbHasP(("i:" + (tlow + ("|" + ident))), ctx) : null),
    () => (
      pairp(ty)
        ? (al_truthy(head_2) ? xaSbHasP(("p:" + (tlow + ("|" + head_2))), ctx) : null)
        : null
    )
  );
}

/** Fails closed when one impl's target type implements the trait but not every supertrait the trait requires. */
export function xaTrChkSuperList(ss: unknown, rec: unknown, ctx: unknown): unknown {
  if ((ss === null)) {
    return true;
  } else if (al_truthy(xaTrSuperOkP(head(ss), rec, ctx))) {
    return xaTrChkSuperList(tail(ss), rec, ctx);
  } else {
    throw new Error(("Impl error: type " + (nth(3n, rec) + (" must implement supertrait " + (xaTrTraitDisp(head(ss), ctx) + (" required by " + nth(1n, rec)))))));
  }
}

/**
 * Tests one supertrait obligation of one impl. A concrete impl asks only whether its target implements the
 * supertrait; a parameterized impl is held to the same obligation structurally, over its whole constructor.
 */
export function xaTrSuperOkP(slow: unknown, rec: unknown, ctx: unknown): unknown {
  const ty = nth(2n, rec);
  const cps = xaNthSafe(4n, rec);
  if ((cps === null)) {
    return xaTrHasAnyImplP(slow, ty, ctx);
  } else {
    return xaTrPsuperOkP(slow, ty, cps, ctx);
  }
}

/**
 * Tests the supertrait obligation of a parameterized impl `(impl ((a Bounds) ...) (Trait (C a ...)) ...)`.
 * A concrete impl of the exact target satisfies it; otherwise the supertrait needs a parameterized impl of
 * the same constructor whose own element constraints this impl's bounds already entail. That is what rejects
 * `(impl (a) (Ord (list a)) ...)` beside `(impl ((a Eq)) (Eq (list a)) ...)`: the unconstrained `a` cannot
 * promise the `Eq a` the supertrait's impl demands, so no `Eq (list a)` exists for every `a`.
 */
export function xaTrPsuperOkP(slow: unknown, ty: unknown, cps: unknown, ctx: unknown): unknown {
  const ident = xaTrTyIdent(ty);
  const head_2 = ((pairp(ty) && al_truthy(xaProperListP(ty))) ? xaTrTyHead(ty) : null);
  const hit = ((head_2 === null) ? null : xaAvlGet(("p:" + (slow + ("|" + head_2))), ctx));
  if ((al_truthy(ident) && al_truthy(xaSbHasP(("i:" + (slow + ("|" + ident))), ctx)))) {
    return true;
  } else if ((hit === null)) {
    return null;
  } else {
    return xaTrEntailArgs(nth(0n, tail(hit)), tail(ty), cps, ctx);
  }
}

/**
 * Tests that every element constraint the supertrait's parameterized impl places on its type argument in one
 * position is already carried by the bound this impl declares on the parameter in that position.
 */
export function xaTrEntailArgs(stps: unknown, targs: unknown, cps: unknown, ctx: unknown): unknown {
  if ((stps === null)) {
    return true;
  } else if ((pairp(targs) === null)) {
    return null;
  } else if (al_truthy(xaTrEntailOne(tail(head(stps)), head(targs), cps, ctx))) {
    return xaTrEntailArgs(tail(stps), tail(targs), cps, ctx);
  } else {
    return null;
  }
}

/**
 * Tests that the bounds this impl declares on one of its type parameters cover every trait `need` lists, the
 * supertrait closure of those bounds included.
 */
export function xaTrEntailOne(need: unknown, a: unknown, cps: unknown, ctx: unknown): unknown {
  const nm = ((symbolp(a) && (!(a === null))) ? stringDowncase(al_str(a)) : null);
  const hit = ((nm === null) ? null : xaTrCpAssoc(nm, cps));
  const have = ((hit === null) ? null : xaTrLowList(xaTrCloseBounds(tail(hit), ctx), null));
  return xaTrTraitsCoverP(xaTrLowList(need, null), have);
}

/** The `(name . bounds)` entry one type parameter has in a constraint list, or nil when it is not there. */
export function xaTrCpAssoc(nm: unknown, cps: unknown): unknown {
  if ((cps === null)) {
    return null;
  } else if (al_equal(nm, head(head(cps)))) {
    return head(cps);
  } else {
    return xaTrCpAssoc(nm, tail(cps));
  }
}

/** Tests that every lowercase trait name of `need` occurs in `have`. */
export function xaTrTraitsCoverP(need: unknown, have: unknown): unknown {
  if ((need === null)) {
    return true;
  } else if (al_truthy(xaTrEffMemberP(head(need), have))) {
    return xaTrTraitsCoverP(tail(need), have);
  } else {
    return null;
  }
}

/**
 * Checks the supertrait obligation of every impl the unit lowered, concrete and parameterized alike. It runs
 * once the whole top level is lowered, so an `(impl (Eq T) ...)` may be written after the `(impl (Ord T) ...)`
 * whose supertrait it satisfies, and a parameterized target is satisfied by a parameterized supertrait impl of
 * the same constructor.
 */
export function xaTrChkSupers(notes: unknown, ctx: unknown): unknown {
  if ((notes === null)) {
    return true;
  } else {
    const _c = xaTrChkSuperList(xaTrAllSupers(nth(0n, head(notes)), ctx), head(notes), ctx);
    return xaTrChkSupers(tail(notes), ctx);
  }
}

/** Pass A entry point: `(forms . ctx)` with traits validated, impls lowered and declarations removed. */
export function xaTrPassA(forms: unknown, seedctx: unknown): unknown {
  const _rsv = xaTrChkReserved(forms);
  const ctx0 = xaTrAliasEnv(forms, seedctx);
  const r = xaTrLowerLoop(forms, xaTrCollectTraits(forms, xaTrCollectTypes(forms, ctx0)), null);
  const _sup = xaTrChkSupers(xaTrImplNotes(tail(r)), tail(r));
  return r;
}

/**
 * Renders one trait method as its metadata tuple `(<method> ((<param> <type>) ...) <ret> (<effect> ...))`, with a
 * fifth `((requires ...) (ensures ...) ...)` slot when the method declares contracts, so an impl in a sibling
 * unit carries the trait's contracts exactly as an impl in the declaring unit does.
 */
export function xaTrMetaMethods(recs: unknown, acc: unknown): unknown {
  if ((recs === null)) {
    return reverse(acc);
  } else {
    const r = head(recs);
    const ctrs = xaNthSafe(6n, r);
    const base = [nth(1n, r), xaTrMetaParams(nth(2n, r), null), nth(3n, r), nth(4n, r)];
    return xaTrMetaMethods(tail(recs), cons(((ctrs === null) ? base : xaAppendFast(base, [ctrs])), acc));
  }
}

/**
 * Renders a trait method's parameters as `(<name> <type>)` lists, the one shape the XIF1 line protocol, the
 * linker's validator and `xa-tr-seed-params` all agree on (the trait table's own `(name . type)` pairs never
 * cross a unit boundary).
 */
export function xaTrMetaParams(ps: unknown, acc: unknown): unknown {
  if ((pairp(ps) === null)) {
    return reverse(acc);
  } else {
    return xaTrMetaParams(tail(ps), cons([head(head(ps)), tail(head(ps))], acc));
  }
}

/** Rebuilds the `(name . type)` parameter pairs of a seeded trait method from its metadata tuple. */
export function xaTrSeedParams(ps: unknown, acc: unknown): unknown {
  if ((pairp(ps) === null)) {
    return reverse(acc);
  } else {
    return xaTrSeedParams(tail(ps), cons(cons(nth(0n, head(ps)), nth(1n, head(ps))), acc));
  }
}

/**
 * Metadata record of one trait the unit declares itself, read back from the validated trait table. A trait
 * with supertraits carries them in a sixth slot, so a sibling unit's `(impl (Ord T) ...)` is held to the same
 * supertrait obligation as one written beside the declaration; a trait with none keeps the five-slot record.
 */
export function xaTrTraitMeta(tlow: unknown, ctx: unknown): unknown {
  const hit = xaAvlGet(("t:" + tlow), ctx);
  if ((hit === null)) {
    return null;
  } else {
    const v = tail(hit);
    const sup = xaNthSafe(3n, v);
    const base = [sym("__xa_trait_meta"), tlow, nth(0n, v), nth(1n, v), xaTrMetaMethods(nth(2n, v), null)];
    if ((sup === null)) {
      return base;
    } else {
      return xaAppendFast(base, [sup]);
    }
  }
}

/**
 * Metadata record of one impl the unit provides, naming each method it defines under the shared mangling contract,
 * read from the impl block itself rather than the trait table. A parameterized impl passes its type-parameter list as `bp`: its record names the target CONSTRUCTOR, lists the `__xat_bimpl_` templates and carries a fifth constraint slot, so the linker rejects two units implementing one trait for one whole constructor.
 */
export function xaTrImplMeta(f: unknown, tlow: unknown, tylow: unknown, bp: unknown): unknown {
  const ms = (
    (tylow === null)
      ? null
      : xaTrImplMetaMethods((al_truthy(bp) ? tail(tail(tail(f))) : tail(tail(f))), tlow, tylow, bp, null)
  );
  if ((ms === null)) {
    return null;
  } else if (al_truthy(bp)) {
    return [sym("__xa_impl_meta"), tlow, tylow, ms, xaTrBimplCons(bp, null)];
  } else {
    return [sym("__xa_impl_meta"), tlow, tylow, ms];
  }
}

/** Collects the `(<method> <mangled>)` pairs of the methods one impl block defines. */
export function xaTrImplMetaMethods(ds: unknown, tlow: unknown, tylow: unknown, bp: unknown, acc: unknown): unknown {
  if ((pairp(ds) === null)) {
    return reverse(acc);
  } else {
    const d = head(ds);
    const nm = (
      (pairp(d) &&
        symbolp(head(d)) &&
        pairp(tail(d)) &&
        symbolp(nth(1n, d)) &&
        al_truthy(xaStrIn(stringDowncase(al_str(head(d))), "def", "defun")))
        ? xaTrBaseName(stringDowncase(al_str(nth(1n, d))))
        : null
    );
    return xaTrImplMetaMethods(tail(ds), tlow, tylow, bp, (
      (nm === null)
        ? acc
        : cons(
          [nm, (al_truthy(bp) ? xaTrBimplName(tlow, xaTrZenc(tylow), nm) : xaTrImplName(tlow, tylow, nm))],
          acc
        )
    ));
  }
}

/**
 * Walks the unit's own top level, emitting one metadata record per `trait` and per `impl` it declares. A trait
 * or impl seeded from a sibling's interface is deliberately not re-emitted: exactly one unit owns each, which
 * is what lets the linker reject a duplicate across units.
 */
export function xaTrMetasLoop(forms: unknown, ctx: unknown, acc: unknown): unknown {
  if ((forms === null)) {
    return reverse(acc);
  } else {
    const f = head(forms);
    if ((pairp(f) && symbolp(head(f)) && pairp(tail(f)))) {
      const hn = stringDowncase(al_str(head(f)));
      const hdr = nth(1n, f);
      const hok = (pairp(hdr) && symbolp(head(hdr)));
      if ((al_equal(hn, "trait") && al_truthy(hok))) {
        return xaTrMetasLoop(tail(forms), ctx, xaTrConsMeta(xaTrTraitMeta(stringDowncase(al_str(head(hdr))), ctx), acc));
      } else if (al_equal(hn, "impl")) {
        return xaTrMetasLoop(tail(forms), ctx, xaTrConsMeta(xaTrImplAnyMeta(f, hdr), acc));
      } else {
        return xaTrMetasLoop(tail(forms), ctx, acc);
      }
    } else {
      return xaTrMetasLoop(tail(forms), ctx, acc);
    }
  }
}

/**
 * Accumulates one metadata record, dropping the nil a malformed declaration yields (the unit's own compile
 * reports it; interface derivation never turns a diagnostic into a crash).
 */
export function xaTrConsMeta(m: unknown, acc: unknown): unknown {
  if ((m === null)) {
    return acc;
  } else {
    return cons(m, acc);
  }
}

/**
 * Exposes a unit's own trait and impl metadata for cross-unit seeding, nil for the common unit that declares
 * neither. `xa-xao-iface` emits each record as an XIF1 `M` line.
 */
export function xaTrMetas(forms: unknown): unknown {
  if ((xaTrDeclP(forms) === null)) {
    return null;
  } else {
    return xaTrMetasLoop(forms, xaTrCollectTraits(forms, xaTrAliasEnv(forms, null)), null);
  }
}

/** Cheap gate: does the unit declare any `trait` or `impl` of its own? */
export function xaTrDeclP(forms: unknown): unknown {
  if ((forms === null)) {
    return null;
  } else if ((pairp(head(forms)) &&
    symbolp(head(head(forms))) &&
    pairp(tail(head(forms))) &&
    al_truthy(xaStrIn(stringDowncase(al_str(head(head(forms)))), "trait", "impl")))) {
    return true;
  } else {
    return xaTrDeclP(tail(forms));
  }
}

/**
 * Rebuilds the trait table of a sibling unit from its `__xa_trait_meta` records, the supertraits of its
 * optional sixth slot included, so a supertrait obligation a sibling unit declared is enforced on an impl
 * written here exactly as on one written beside the declaration.
 */
export function xaTrSeedTrait(f: unknown, ctx: unknown): unknown {
  const tlow = nth(1n, f);
  const recs = xaTrSeedMethods(nth(4n, f), nth(3n, f), null);
  const sup = xaTrSeedSupers(xaNthSafe(5n, f), null);
  const ctx1 = xaAvlPut(("t:" + tlow), [nth(2n, f), nth(3n, f), recs, sup], ctx);
  return xaTrAddMethods(recs, tlow, ctx1);
}

/** Lowercases the supertrait names of a seeded trait record; the trait table holds every trait name lowercased. */
export function xaTrSeedSupers(ss: unknown, acc: unknown): unknown {
  if ((pairp(ss) === null)) {
    return reverse(acc);
  } else if (stringp(head(ss))) {
    return xaTrSeedSupers(tail(ss), cons(stringDowncase(head(ss)), acc));
  } else {
    return xaTrSeedSupers(tail(ss), acc);
  }
}

/**
 * Rebuilds the method records of a seeded trait, recomputing each dispatch index and keeping the contracts its
 * optional fifth slot carries.
 */
export function xaTrSeedMethods(ms: unknown, tp: unknown, acc: unknown): unknown {
  if ((ms === null)) {
    return reverse(acc);
  } else {
    const m = head(ms);
    const ps = xaTrSeedParams(nth(1n, m), null);
    return xaTrSeedMethods(tail(ms), tp, cons(
      [
        stringDowncase(nth(0n, m)),
        nth(0n, m),
        ps,
        nth(2n, m),
        nth(3n, m),
        xaTrDispIdx(ps, tp, 0n),
        xaNthSafe(4n, m)
      ],
      acc
    ));
  }
}

/**
 * Registers one seeded `__xa_impl_meta` record so its methods dispatch like a local impl. Seeded impls always name a
 * plain type, so the mangled component is that name's own z-encoding; a 5-slot blanket-impl coherence record names a constructor, not a type, and seeds nothing (the linker alone enforces it).
 */
export function xaTrSeedImpl(f: unknown, ctx: unknown): unknown {
  const trhit = xaAvlGet(("t:" + nth(1n, f)), ctx);
  if (((trhit === null) || al_equal(xaListLen(f), 5n))) {
    return ctx;
  } else {
    return xaTrRegImplMethods(nth(2n, tail(trhit)), nth(1n, f), nth(2n, f), xaTrZenc(nth(2n, f)), xaAvlPut(("i:" + (nth(1n, f) + ("|" + nth(2n, f)))), nth(2n, f), ctx));
  }
}

/**
 * Tests whether a metadata slot holds a non-empty string, the shape every name slot of a trait or impl record
 * must take before it may seed this unit's trait table.
 */
export function xaTrMetaStrP(x: unknown): unknown {
  return (stringp(x) && al_bool((al_len(x) > 0n)));
}

/** Validates the `(("<param>" <type>) ...)` parameter list of one seeded trait method. */
export function xaTrValidParamsP(ps: unknown): unknown {
  if ((ps === null)) {
    return true;
  } else if ((pairp(ps) === null)) {
    return null;
  } else if ((pairp(head(ps)) &&
    al_truthy(xaProperListP(head(ps))) &&
    al_equal(xaListLen(head(ps)), 2n) &&
    al_truthy(xaTrMetaStrP(head(head(ps)))))) {
    return xaTrValidParamsP(tail(ps));
  } else {
    return null;
  }
}

/** Validates the effect clause of one seeded trait method: a list of lowercase effect names. */
export function xaTrValidEffsP(es: unknown): unknown {
  if ((es === null)) {
    return true;
  } else if ((pairp(es) === null)) {
    return null;
  } else if (al_truthy(xaTrMetaStrP(head(es)))) {
    return xaTrValidEffsP(tail(es));
  } else {
    return null;
  }
}

/**
 * Validates the optional contract slot of a seeded trait method: a non-empty proper list of `requires` / `ensures`
 * / `decreases` clauses, each a proper list with at least one predicate.
 */
export function xaTrValidCtrsP(cs: unknown): unknown {
  if ((cs === null)) {
    return true;
  } else if ((pairp(cs) === null)) {
    return null;
  } else if ((pairp(head(cs)) &&
    al_truthy(xaProperListP(head(cs))) &&
    symbolp(head(head(cs))) &&
    pairp(tail(head(cs))) &&
    al_truthy(xaStrIn(stringDowncase(al_str(head(head(cs)))), "requires", "ensures", "decreases")))) {
    return xaTrValidCtrsP(tail(cs));
  } else {
    return null;
  }
}

/**
 * Validates the optional supertrait slot of a seeded `__xa_trait_meta` record: a proper list of non-empty
 * trait names. It mirrors `xal-xif-trait-supers-p` in `tools/xa_xao_linker.aln` exactly, so both ends of the
 * XIF1 interface accept the same records.
 */
export function xaTrValidSupersP(ss: unknown): unknown {
  if ((ss === null)) {
    return true;
  } else if ((pairp(ss) === null)) {
    return null;
  } else if (al_truthy(xaTrMetaStrP(head(ss)))) {
    return xaTrValidSupersP(tail(ss));
  } else {
    return null;
  }
}

/** Validates the method list of a seeded `__xa_trait_meta` record (four slots, or five with contracts). */
export function xaTrValidMethodsP(ms: unknown): unknown {
  if ((ms === null)) {
    return true;
  } else if ((pairp(ms) === null)) {
    return null;
  } else if ((pairp(head(ms)) &&
    al_truthy(xaProperListP(head(ms))) &&
    (al_equal(xaListLen(head(ms)), 4n) ||
      (al_equal(xaListLen(head(ms)), 5n) &&
        pairp(nth(4n, head(ms))) &&
        al_truthy(xaTrValidCtrsP(nth(4n, head(ms)))))) &&
    al_truthy(xaTrMetaStrP(nth(0n, head(ms)))) &&
    al_truthy(xaTrValidParamsP(nth(1n, head(ms)))) &&
    (!(nth(2n, head(ms)) === null)) &&
    al_truthy(xaTrValidEffsP(nth(3n, head(ms)))))) {
    return xaTrValidMethodsP(tail(ms));
  } else {
    return null;
  }
}

/** Validates the `(("<method>" "<mangled>") ...)` list of a seeded `__xa_impl_meta` record. */
export function xaTrValidImplMethodsP(ms: unknown): unknown {
  if ((ms === null)) {
    return true;
  } else if ((pairp(ms) === null)) {
    return null;
  } else if ((pairp(head(ms)) &&
    al_truthy(xaProperListP(head(ms))) &&
    al_equal(xaListLen(head(ms)), 2n) &&
    al_truthy(xaTrMetaStrP(nth(0n, head(ms)))) &&
    al_truthy(xaTrMetaStrP(nth(1n, head(ms)))))) {
    return xaTrValidImplMethodsP(tail(ms));
  } else {
    return null;
  }
}

/**
 * Tests whether a sibling unit's interface record is a well-formed trait or impl record; `xa-xao-chk-ifitems`
 * fails closed on anything else, so `xa-tr-seed-ctx` only ever walks shapes it can trust. The checks mirror
 * `xal-xif-valid-meta-p` in `tools/xa_xao_linker.aln` exactly, so both ends accept the same records.
 */
export function xaTrValidMetaP(m: unknown): unknown {
  const h = stringDowncase(al_str(head(m)));
  if (al_equal(h, "__xa_trait_meta")) {
    return (
      al_truthy(xaProperListP(m))
        ? (
          (xaListLen(m) >= 5n)
            ? (
              (xaListLen(m) <= 6n)
                ? (
                  al_truthy(xaTrMetaStrP(nth(1n, m)))
                    ? (
                      al_truthy(xaTrMetaStrP(nth(2n, m)))
                        ? (
                          al_truthy(xaTrMetaStrP(nth(3n, m)))
                            ? (
                              pairp(nth(4n, m))
                                ? (
                                  al_truthy(xaProperListP(nth(4n, m)))
                                    ? (
                                      al_truthy(xaTrValidMethodsP(nth(4n, m)))
                                        ? (
                                          al_equal(xaListLen(m), 5n)
                                            ? true
                                            : (al_truthy(xaProperListP(nth(5n, m))) ? xaTrValidSupersP(nth(5n, m)) : null)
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
  } else if (al_equal(h, "__xa_impl_meta")) {
    return (
      al_truthy(xaProperListP(m))
        ? (
          (xaListLen(m) >= 4n)
            ? (
              (xaListLen(m) <= 5n)
                ? (
                  al_truthy(xaTrMetaStrP(nth(1n, m)))
                    ? (
                      al_truthy(xaTrMetaStrP(nth(2n, m)))
                        ? (
                          pairp(nth(3n, m))
                            ? (
                              al_truthy(xaProperListP(nth(3n, m)))
                                ? (
                                  al_truthy(xaTrValidImplMethodsP(nth(3n, m)))
                                    ? (al_equal(xaListLen(m), 4n) ? true : xaTrValidImplConsP(nth(4n, m)))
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
  } else {
    return null;
  }
}

/**
 * Seeds the trait table from a sibling unit's interface metadata before Pass A validates this unit, stashing the
 * interface forms themselves so `xa-tr-alias-env` can read the type aliases they export.
 */
export function xaTrSeedCtx(forms: unknown, ctx: unknown): unknown {
  return xaTrSeedLoop(forms, xaAvlPut(" ?ifm", forms, ctx));
}

/**
 * Records the variant constructors of a sibling ADT (`(("<variant>" tag (field ...) ...) ...)` of its
 * `__xa_data_meta`) so a constructor call there infers the data type, as for a local `data` declaration.
 */
export function xaTrSeedVariants(vs: unknown, tlow: unknown, ctx: unknown): unknown {
  if ((pairp(vs) === null)) {
    return ctx;
  } else if ((pairp(head(vs)) && stringp(head(head(vs))))) {
    return xaTrSeedVariants(tail(vs), tlow, xaAvlPut(("var:" + stringDowncase(head(head(vs)))), tlow, ctx));
  } else {
    return xaTrSeedVariants(tail(vs), tlow, ctx);
  }
}

/**
 * Seeds the trait table with every trait and impl the sibling interface exports, and with the struct and ADT types
 * its `__xa_struct_meta` / `__xa_data_meta` records declare, so this unit may implement a trait for a sibling's type.
 */
export function xaTrSeedLoop(forms: unknown, ctx: unknown): unknown {
  if ((forms === null)) {
    return ctx;
  } else {
    const f = head(forms);
    if ((pairp(f) && symbolp(head(f)) && pairp(tail(f)))) {
      const hn = stringDowncase(al_str(head(f)));
      if (al_equal(hn, "__xa_trait_meta")) {
        return xaTrSeedLoop(tail(forms), xaTrSeedTrait(f, ctx));
      } else if (al_equal(hn, "__xa_impl_meta")) {
        return xaTrSeedLoop(tail(forms), xaTrSeedImpl(f, ctx));
      } else if ((al_equal(hn, "__xa_struct_meta") && stringp(nth(1n, f)))) {
        const low = stringDowncase(nth(1n, f));
        return xaTrSeedLoop(tail(forms), xaAvlPut(("mk:make-" + low), low, xaAvlPut(("ty:" + low), low, ctx)));
      } else if ((al_equal(hn, "__xa_data_meta") && stringp(nth(1n, f)))) {
        const low = stringDowncase(nth(1n, f));
        return xaTrSeedLoop(tail(forms), xaTrSeedVariants((pairp(tail(tail(tail(f)))) ? nth(3n, f) : null), low, xaAvlPut(("ty:" + low), low, ctx)));
      } else {
        return xaTrSeedLoop(tail(forms), ctx);
      }
    } else {
      return xaTrSeedLoop(tail(forms), ctx);
    }
  }
}

/** Returns the recorded gradual type of a local binding, or nil when it is unknown. */
export function xaTrEnvTy(nm: unknown, env: unknown): unknown {
  const hit = xaAvlGet(nm, env);
  if ((hit === null)) {
    return null;
  } else {
    return tail(hit);
  }
}

/**
 * Tests whether a name is bound by an enclosing parameter, `let` or `lambda` binder, which shadows
 * both trait methods and constrained generics in head position.
 */
export function xaTrEnvHasP(nm: unknown, env: unknown): unknown {
  return al_bool((!(xaAvlGet(nm, env) === null)));
}

/**
 * Rejects a local binder taking a reserved `__xat_` name: locals shadow globals in head position, so such a
 * binder would capture the impl helper or specialization calls Pass B writes inside its scope.
 */
export function xaTrChkLocal(nm: unknown): unknown {
  if (al_truthy(xaTrReservedNameP(nm))) {
    throw new Error(("Trait error: forbidden internal compiler name " + (nm + ": the __xat_ prefix is reserved for trait lowering")));
  } else {
    return nm;
  }
}

/** Binds every parameter of a definition or lambda to its declared type for call-site inference. */
export function xaTrParamsEnv(ps: unknown, env: unknown): unknown {
  if ((pairp(ps) === null)) {
    return env;
  } else {
    const p = head(ps);
    const nm = (symbolp(p) ? xaTrChkLocal(stringDowncase(al_str(p))) : ((pairp(p) && symbolp(head(p))) ? xaTrChkLocal(stringDowncase(al_str(head(p)))) : null));
    const ty = ((pairp(p) && pairp(tail(p))) ? nth(1n, p) : null);
    return xaTrParamsEnv(tail(ps), ((nm === null) ? env : xaAvlPut(nm, ty, env)));
  }
}

/** Binds every symbol of a `match` pattern as an unknown local so pattern binders shadow trait methods. */
export function xaTrPatEnv(stk: unknown, env: unknown): unknown {
  if ((stk === null)) {
    return env;
  } else {
    const x = head(stk);
    const rem = tail(stk);
    if ((x === null)) {
      return xaTrPatEnv(rem, env);
    } else if (symbolp(x)) {
      return xaTrPatEnv(rem, xaAvlPut(xaTrChkLocal(stringDowncase(al_str(x))), null, env));
    } else if (pairp(x)) {
      return xaTrPatEnv(cons(head(x), cons(tail(x), rem)), env);
    } else {
      return xaTrPatEnv(rem, env);
    }
  }
}

/**
 * Type arguments a scrutinee type supplies to its own declared type parameters: `(Box i64)` at owner `box`
 * yields `(i64)`, a bare `Box` or an unrelated type yields nil, leaving every parameter unbound.
 */
export function xaTrTyArgs(ty: unknown, owner: unknown): unknown {
  if ((pairp(ty) &&
    al_truthy(xaProperListP(ty)) &&
    symbolp(head(ty)) &&
    al_equal(stringDowncase(al_str(head(ty))), owner))) {
    return tail(ty);
  } else {
    return null;
  }
}

/** Binds a user type's declared parameters to the scrutinee's type arguments, stopping at the shorter list. */
export function xaTrBindTyArgs(tps: unknown, tys: unknown, acc: unknown): unknown {
  if (((pairp(tps) === null) || (pairp(tys) === null))) {
    return acc;
  } else {
    return xaTrBindTyArgs(tail(tps), tail(tys), xaAvlPut(head(tps), head(tys), acc));
  }
}

/** Tests whether a call head reads a vector slot, the shape the ADT `match` expansion emits for a field. */
export function xaTrVecrefHeadP(hn: unknown): unknown {
  return xaStrIn(hn, "vec-ref", "__xa_b_vec-ref");
}

/** Lowercase name of the variable a constant-index vector read targets, or nil for any other expression. */
export function xaTrVecrefVar(e: unknown): unknown {
  if ((pairp(e) &&
    symbolp(head(e)) &&
    al_truthy(xaProperListP(e)) &&
    al_truthy(xaTrVecrefHeadP(stringDowncase(al_str(head(e))))) &&
    pairp(tail(e)) &&
    symbolp(nth(1n, e)) &&
    (!(nth(1n, e) === null)) &&
    pairp(tail(tail(e))) &&
    numberp(nth(2n, e)) &&
    (f64p(nth(2n, e)) === null))) {
    return stringDowncase(al_str(nth(1n, e)));
  } else {
    return null;
  }
}

/**
 * Scrutinee variable of the tag-extraction expression the ADT `match` expansion puts in `case` key position
 * (`(if (and (vecp v) ...) (vec-ref v 0) -1)`), or nil for an ordinary `case`.
 */
export function xaTrCaseTagVar(e: unknown): unknown {
  if ((pairp(e) &&
    symbolp(head(e)) &&
    al_equal(stringDowncase(al_str(head(e))), "if") &&
    pairp(tail(e)) &&
    pairp(tail(tail(e))))) {
    const v = xaTrVecrefVar(nth(2n, e));
    if ((al_truthy(v) && al_equal(nth(2n, nth(2n, e)), 0n))) {
      return v;
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/** Extends a `case` arm's environment with the single ADT tag it selects, under a key no source name can take. */
export function xaTrCaseArmEnv(sv: unknown, keys: unknown, env: unknown): unknown {
  if ((al_truthy(sv) &&
    pairp(keys) &&
    al_truthy(xaProperListP(keys)) &&
    numberp(head(keys)) &&
    (f64p(head(keys)) === null) &&
    (tail(keys) === null))) {
    return xaAvlPut((" ?tag:" + sv), head(keys), env);
  } else {
    return env;
  }
}

/** Lowercase name of a metadata entry's variant, which arrives as a string or a symbol. */
export function xaTrNameLow(x: unknown): unknown {
  if ((x === null)) {
    return null;
  } else if (stringp(x)) {
    return stringDowncase(x);
  } else if (symbolp(x)) {
    return stringDowncase(al_str(x));
  } else {
    return null;
  }
}

/** Declared field types of one variant of an expanded `__xa_data_meta`, by variant name. */
export function xaTrRawvarTys(vname: unknown, rvs: unknown): unknown {
  if ((pairp(rvs) === null)) {
    return null;
  } else if ((pairp(head(rvs)) && al_equal(xaTrNameLow(head(head(rvs))), vname))) {
    return tail(head(rvs));
  } else {
    return xaTrRawvarTys(vname, tail(rvs));
  }
}

/** Normalizes a metadata type-parameter list into lowercase names. */
export function xaTrMetaTps(xs: unknown, acc: unknown): unknown {
  if ((pairp(xs) === null)) {
    return reverse(acc);
  } else {
    return xaTrMetaTps(tail(xs), cons(xaTrNameLow(head(xs)), acc));
  }
}

/** Records `(owner tparams field-types)` under each variant's runtime tag. */
export function xaTrAddVtags(vm: unknown, rvs: unknown, owner: unknown, tps: unknown, ctx: unknown): unknown {
  if ((pairp(vm) === null)) {
    return ctx;
  } else {
    const ve = head(vm);
    const vname = (pairp(ve) ? xaTrNameLow(nth(0n, ve)) : null);
    const tag = (
      (pairp(ve) && pairp(tail(ve)) && numberp(nth(1n, ve)) && (f64p(nth(1n, ve)) === null))
        ? nth(1n, ve)
        : null
    );
    return xaTrAddVtags(tail(vm), rvs, owner, tps, (
      ((vname === null) || (tag === null))
        ? ctx
        : xaAvlPut(("vtag:" + al_str(tag)), [owner, tps, xaTrRawvarTys(vname, rvs)], ctx)
    ));
  }
}

/**
 * Indexes one expanded `__xa_data_meta` by variant tag, the only handle Pass B has on a lowered ADT pattern,
 * and by owning type so a field read the arm's tag does not cover can still resolve when every variant
 * declares the same type there (always so for the single-variant ADTs a nested pattern leaves untagged).
 */
export function xaTrCollectDmeta(f: unknown, ctx: unknown): unknown {
  const owner = xaTrNameLow(nth(1n, f));
  const tps = xaTrMetaTps((pairp(tail(tail(tail(tail(tail(f)))))) ? nth(5n, f) : null), null);
  const rvs = (pairp(tail(tail(tail(tail(tail(tail(f))))))) ? nth(6n, f) : null);
  if ((owner === null)) {
    return ctx;
  } else {
    return xaTrAddVtags(nth(3n, f), rvs, owner, tps, xaAvlPut(("dv:" + owner), [tps, xaTrRawvarList(rvs, null)], ctx));
  }
}

/** Field-type lists of every variant of an expanded `__xa_data_meta`, in declaration order. */
export function xaTrRawvarList(rvs: unknown, acc: unknown): unknown {
  if ((pairp(rvs) === null)) {
    return reverse(acc);
  } else {
    return xaTrRawvarList(tail(rvs), cons((pairp(head(rvs)) ? tail(head(rvs)) : null), acc));
  }
}

/** Collects every expanded ADT's variant tags before Pass B rewrites the program. */
export function xaTrCollectDmetas(forms: unknown, ctx: unknown): unknown {
  if ((forms === null)) {
    return ctx;
  } else {
    const f = head(forms);
    if ((pairp(f) &&
      symbolp(head(f)) &&
      pairp(tail(f)) &&
      stringp(nth(1n, f)) &&
      al_equal(stringDowncase(al_str(head(f))), "__xa_data_meta") &&
      pairp(tail(tail(tail(f)))))) {
      return xaTrCollectDmetas(tail(forms), xaTrCollectDmeta(f, ctx));
    } else {
      return xaTrCollectDmetas(tail(forms), ctx);
    }
  }
}

/** Lowercase head name of a type expression: `box` for both `Box` and `(Box i64)`. */
export function xaTrTyHead(ty: unknown): unknown {
  if ((ty === null)) {
    return null;
  } else if (symbolp(ty)) {
    return stringDowncase(al_str(ty));
  } else if ((pairp(ty) && symbolp(head(ty)) && (!(head(ty) === null)))) {
    return stringDowncase(al_str(head(ty)));
  } else {
    return null;
  }
}

/** Field type every variant declares at index `i`, or nil when one lacks that field or they disagree. */
export function xaTrCommonFieldTy(vs: unknown, i: unknown, cur: unknown, first: unknown): unknown {
  if ((pairp(vs) === null)) {
    if (al_truthy(first)) {
      return null;
    } else {
      return cur;
    }
  } else {
    const fty = xaNthSafe(i, head(vs));
    if ((fty === null)) {
      return null;
    } else if (((first === null) && (al_equal(xaTrTyKey(fty), xaTrTyKey(cur)) === null))) {
      return null;
    } else {
      return xaTrCommonFieldTy(tail(vs), i, fty, null);
    }
  }
}

/** `(owner tparams field-type)` of the field at index `i` of the variant the arm's tag selected. */
export function xaTrVtagField(vt: unknown, i: unknown): unknown {
  const fty = xaNthSafe(i, nth(2n, vt));
  if ((fty === null)) {
    return null;
  } else {
    return [nth(0n, vt), nth(1n, vt), fty];
  }
}

/** The same, resolved from the scrutinee's own ADT type when every variant agrees at index `i`. */
export function xaTrDvField(owner: unknown, i: unknown, ctx: unknown): unknown {
  const h = ((owner === null) ? null : xaAvlGet(("dv:" + owner), ctx));
  if ((h === null)) {
    return null;
  } else {
    const fty = xaTrCommonFieldTy(nth(1n, tail(h)), i, null, true);
    if ((fty === null)) {
      return null;
    } else {
      return [owner, nth(0n, tail(h)), fty];
    }
  }
}

/**
 * Type of the ADT field a lowered `match` arm reads with `(vec-ref <scrutinee> <k>)`: the arm's tag names the
 * variant and the scrutinee's own type supplies its type arguments. nil whenever the shape, the variant or
 * the instantiation is unknown, which leaves the binding untyped exactly as before.
 */
export function xaTrAdtFieldTy(e: unknown, env: unknown, ctx: unknown): unknown {
  const v = xaTrVecrefVar(e);
  const i = ((v === null) ? -1n : (nth(2n, e) - 1n));
  if ((i < 0n)) {
    return null;
  } else {
    const vty = xaTrEnvTy(v, env);
    const th = xaAvlGet((" ?tag:" + v), env);
    const vt = ((th === null) ? null : xaAvlGet(("vtag:" + al_str(tail(th))), ctx));
    const fr = ((vt === null) ? xaTrDvField(xaTrTyHead(vty), i, ctx) : xaTrVtagField(tail(vt), i));
    if ((fr === null)) {
      return null;
    } else {
      const tps = nth(1n, fr);
      return xaTrInstTy(nth(2n, fr), xaTrBindTyArgs(tps, xaTrTyArgs(vty, nth(0n, fr)), null), xaStrListToAvl(tps, null));
    }
  }
}

/** Keeps the type parameters of `tpset` that `tyenv` leaves unbound. */
export function xaTrUnboundLoop(ks: unknown, tyenv: unknown, acc: unknown): unknown {
  if ((ks === null)) {
    return acc;
  } else if ((xaAvlGet(head(ks), tyenv) === null)) {
    return xaTrUnboundLoop(tail(ks), tyenv, xaAvlPut(head(ks), true, acc));
  } else {
    return xaTrUnboundLoop(tail(ks), tyenv, acc);
  }
}

/**
 * Instantiates a declared type over its own type parameters `tpset` bound by `tyenv`, or nil when it mentions a
 * parameter that stays unbound. Openness is decided before substitution, so an argument type that is one of
 * the caller's own type variables (a constrained generic's template check, where `a` may meet an ADT's `a`) is
 * never mistaken for an unbound parameter of the callee.
 */
export function xaTrInstTy(raw: unknown, tyenv: unknown, tpset: unknown): unknown {
  if (al_truthy(xaTrTyOpenP(raw, xaTrUnboundLoop(xaAvlKeysStk([tpset], null), tyenv, null)))) {
    return null;
  } else {
    return xaTrSubstEnv(raw, tyenv);
  }
}

/** Joins the result types of two branches: identical types survive, anything else widens to unknown. */
export function xaTrJoinTy(a: unknown, b: unknown): unknown {
  if ((a === null)) {
    return null;
  } else if ((b === null)) {
    return null;
  } else if (al_equal(xaTrTyKey(a), xaTrTyKey(b))) {
    return a;
  } else {
    return null;
  }
}

/**
 * Type of a quoted datum, so dispatch resolves on quoted literal arguments too. `'t` is the boolean `t` and types
 * as `bool`, exactly as the typechecker (`xa-gtyp-quote-eval`) and the evaluator see it, never as `sym`.
 */
export function xaTrQuoteTy(args: unknown): unknown {
  if ((pairp(args) === null)) {
    return null;
  } else {
    const q = head(args);
    if ((q === null)) {
      return null;
    } else if (al_eq(q, true)) {
      return sym("bool");
    } else if (stringp(q)) {
      return sym("str");
    } else if (f64p(q)) {
      return sym("f64");
    } else if (numberp(q)) {
      if (al_truthy(xaFixnumFits(q))) {
        return sym("i64");
      } else {
        return null;
      }
    } else if (symbolp(q)) {
      return sym("sym");
    } else {
      return null;
    }
  }
}

/**
 * Element type of a `(list T)`, `(vec T)`, `(vec T N)` or `(pvec T)` container, used to see through `car` and
 * every constant-index element read. A fixed-size `(vec T N)` carries the same element type as `(vec T)`.
 */
export function xaTrElemTy(ty: unknown): unknown {
  if ((pairp(ty) &&
    al_truthy(xaProperListP(ty)) &&
    symbolp(head(ty)) &&
    al_truthy(xaStrIn(stringDowncase(al_str(head(ty))), "list", "vec", "pvec")) &&
    (al_equal(xaListLen(ty), 2n) ||
      (al_equal(xaListLen(ty), 3n) && al_equal(stringDowncase(al_str(head(ty))), "vec"))))) {
    return nth(1n, ty);
  } else {
    return null;
  }
}

/**
 * Component types of a positionally typed container: the two sides of a `(pair A B)` or the slots of a
 * `(tuple T0 T1 ...)`. nil for every other type expression, element containers included.
 */
export function xaTrSlotTys(ty: unknown): unknown {
  if ((pairp(ty) &&
    al_truthy(xaProperListP(ty)) &&
    symbolp(head(ty)) &&
    (!(head(ty) === null)) &&
    al_truthy(xaStrIn(stringDowncase(al_str(head(ty))), "pair", "tuple")) &&
    pairp(tail(ty)))) {
    return tail(ty);
  } else {
    return null;
  }
}

/** The two component types of a `(pair A B)`, nil for anything else: the shape `car` and `cdr` take apart. */
export function xaTrPairTys(ty: unknown): unknown {
  if ((pairp(ty) &&
    al_truthy(xaProperListP(ty)) &&
    symbolp(head(ty)) &&
    (!(head(ty) === null)) &&
    al_equal(stringDowncase(al_str(head(ty))), "pair") &&
    al_equal(xaListLen(ty), 3n))) {
    return tail(ty);
  } else {
    return null;
  }
}

/**
 * Literal index of a constant-index element read `(at v 0)`, or -1 when the second argument is not a
 * non-negative fixnum literal; only a literal index can name a slot of a `pair` or `tuple`.
 */
export function xaTrLitIdx(args: unknown): unknown {
  const i = xaNthSafe(1n, args);
  if ((numberp(i) && (f64p(i) === null) && (i >= 0n))) {
    return i;
  } else {
    return -1n;
  }
}

/**
 * Call heads that read one element of a typed container: the slot readers `alien-verify` sees through, so a
 * receiver inferred here matches the one the verifier infers for the same call. `pvec-ref` is the persistent
 * vector's own reader, which `at` is statically rejected on.
 */
export function xaTrElemReadHeadP(hn: unknown): unknown {
  return xaStrIn(hn, "vec-ref", "at", "vec-get-or", "pvec-ref", "pvec-get", "pvec-get-or", "list-head-or");
}

/**
 * Type one element read yields: the element type of a `(list T)` / `(vec T)` / `(vec T N)` / `(pvec T)`, or the
 * component a literal index selects inside a `(pair A B)` or `(tuple T0 ...)`. nil when the container type, or
 * the index into a positional one, is unknown, which leaves the call untyped exactly as before.
 */
export function xaTrElemReadTy(cty: unknown, args: unknown): unknown {
  const e = xaTrElemTy(cty);
  if ((!(e === null))) {
    return e;
  } else {
    const slots = xaTrSlotTys(cty);
    const i = xaTrLitIdx(args);
    if (((slots === null) || (i < 0n))) {
      return null;
    } else {
      return xaNthSafe(i, slots);
    }
  }
}

/** Type `car` reads: the element type of a container, or the left side of a `(pair A B)`. */
export function xaTrCarTy(cty: unknown): unknown {
  const e = xaTrElemTy(cty);
  if ((!(e === null))) {
    return e;
  } else {
    const p = xaTrPairTys(cty);
    if ((p === null)) {
      return null;
    } else {
      return nth(0n, p);
    }
  }
}

/**
 * Type `cdr` reads: a `(list T)` spine keeps its own type and a `(pair A B)` yields `B`. A vector or tuple tail
 * has no type expression of its own, so it stays unknown.
 */
export function xaTrCdrTy(cty: unknown): unknown {
  if (al_truthy(xaTrListTyP(cty))) {
    return cty;
  } else {
    const p = xaTrPairTys(cty);
    if ((p === null)) {
      return null;
    } else {
      return nth(1n, p);
    }
  }
}

/** Tests whether a type expression is a `(list T)` spine that `cdr` preserves. */
export function xaTrListTyP(ty: unknown): unknown {
  return (pairp(ty) && (symbolp(head(ty)) && al_equal(stringDowncase(al_str(head(ty))), "list")));
}

/** Tests whether every type of a list equals `want`, used by the numeric builtin rules. */
export function xaTrAllTyP(tys: unknown, want: unknown): unknown {
  if ((tys === null)) {
    return true;
  } else if ((al_truthy(head(tys)) && al_equal(xaTrTyKey(head(tys)), want))) {
    return xaTrAllTyP(tail(tys), want);
  } else {
    return null;
  }
}

/** The one type every element of an argument list shares, or nil when any is unknown or two disagree. */
export function xaTrUniformTy(tys: unknown, first: unknown): unknown {
  if ((tys === null)) {
    return first;
  } else if ((head(tys) === null)) {
    return null;
  } else if ((first === null)) {
    return xaTrUniformTy(tail(tys), head(tys));
  } else if (al_equal(xaTrTyKey(head(tys)), xaTrTyKey(first))) {
    return xaTrUniformTy(tail(tys), first);
  } else {
    return null;
  }
}

/** Conservative result types of the builtins monomorphization must see through to resolve dispatch. */
export function xaTrBuiltinTy(hn: unknown, tys: unknown): unknown {
  if (al_truthy(xaStrIn(hn, "len", "fx+", "fx-", "fx*", "fx/", "string-find", "int", "byte"))) {
    return sym("i64");
  } else if (al_truthy(xaStrIn(hn, "cat", "str", "sub", "string-downcase", "string-upcase", "format-sexp"))) {
    return sym("str");
  } else if (al_equal(hn, "sym")) {
    return sym("sym");
  } else if (al_truthy(xaStrIn(
    hn,
    "null",
    "pairp",
    "vecp",
    "mapp",
    "numberp",
    "stringp",
    "symbolp",
    "f64p",
    "not",
    "equal",
    "eq",
    "<",
    ">",
    "<=",
    ">=",
    "=",
    "fx<",
    "fx>",
    "fx<=",
    "fx>=",
    "fx=",
    "f64<",
    "f64>",
    "f64="
  ))) {
    return sym("bool");
  } else if (al_truthy(xaStrIn(hn, "f64+", "f64-", "f64*", "f64/", "float"))) {
    return sym("f64");
  } else if (al_equal(hn, "list")) {
    const u = xaTrUniformTy(tys, null);
    if ((u === null)) {
      return null;
    } else {
      return [sym("list"), u];
    }
  } else if (al_truthy(xaStrIn(hn, "+", "-", "*"))) {
    if (al_truthy(xaTrAllTyP(tys, "i64"))) {
      return sym("i64");
    } else if (al_truthy(xaTrAllTyP(tys, "f64"))) {
      return sym("f64");
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/**
 * Result type of an ordinary call: a declared return type, a constructor, an accessor, a container element read
 * or a builtin. A plain generic's open return type (an ADT accessor's `a`) is instantiated from the argument
 * types at this call site, so reading a field of a `(Box i64)` yields `i64` and a trait method can dispatch on
 * it. `args` carries the call's own arguments, the only place a literal slot index can be read from.
 */
export function xaTrCallTy(hn0: unknown, tys: unknown, args: unknown, ctx: unknown): unknown {
  const hn = xaBiName(hn0);
  const fh = xaAvlGet(("f:" + hn0), ctx);
  const mk = xaAvlGet(("mk:" + hn0), ctx);
  const vr = xaAvlGet(("var:" + hn0), ctx);
  const ac = xaAvlGet(("acc:" + hn0), ctx);
  if ((!(fh === null))) {
    const rec = tail(fh);
    if ((nth(2n, rec) === null)) {
      return nth(1n, rec);
    } else {
      return xaTrInstRet(nth(3n, rec), nth(0n, rec), tys, nth(2n, rec));
    }
  } else if ((!(mk === null))) {
    return stringToSymbol(tail(mk));
  } else if ((!(vr === null))) {
    return stringToSymbol(tail(vr));
  } else if ((!(ac === null))) {
    return tail(ac);
  } else if ((al_equal(hn, "car") && pairp(tys))) {
    return xaTrCarTy(head(tys));
  } else if ((al_equal(hn, "cdr") && pairp(tys))) {
    return xaTrCdrTy(head(tys));
  } else if ((al_truthy(xaTrElemReadHeadP(hn)) && pairp(tys))) {
    return xaTrElemReadTy(head(tys), args);
  } else {
    return xaTrBuiltinTy(hn, tys);
  }
}

/**
 * Instantiates a generic function's declared return type from one call site's argument types; nil when the
 * result still mentions an unbound type parameter, exactly as an unannotated return does.
 */
export function xaTrInstRet(rawret: unknown, ps: unknown, tys: unknown, tpset: unknown): unknown {
  if ((rawret === null)) {
    return null;
  } else {
    return xaTrInstTy(rawret, xaTrUnifyParams(ps, tys, tpset, null), tpset);
  }
}

/** Binds a type parameter to the first concrete argument type that reaches its declared position. */
export function xaTrUnify(pat: unknown, ty: unknown, tpset: unknown, tyenv: unknown): unknown {
  if ((pat === null)) {
    return tyenv;
  } else if ((ty === null)) {
    return tyenv;
  } else if (symbolp(pat)) {
    const s = stringDowncase(al_str(pat));
    if ((al_truthy(xaSbHasP(s, tpset)) && (xaAvlGet(s, tyenv) === null))) {
      return xaAvlPut(s, ty, tyenv);
    } else {
      return tyenv;
    }
  } else if ((pairp(pat) && pairp(ty))) {
    return xaTrUnifyL(tail(pat), tail(ty), tpset, xaTrUnify1(head(pat), head(ty), tpset, tyenv));
  } else {
    return tyenv;
  }
}

/** Indirection keeping `xa-tr-unify` free of non-tail direct self-recursion. */
export function xaTrUnify1(pat: unknown, ty: unknown, tpset: unknown, tyenv: unknown): unknown {
  return xaTrUnify(pat, ty, tpset, tyenv);
}

/** Unifies the tails of two type expressions position by position. */
export function xaTrUnifyL(ps: unknown, ts: unknown, tpset: unknown, tyenv: unknown): unknown {
  if ((pairp(ps) && pairp(ts))) {
    return xaTrUnifyL(tail(ps), tail(ts), tpset, xaTrUnify1(head(ps), head(ts), tpset, tyenv));
  } else {
    return tyenv;
  }
}

/** Unifies every declared parameter type of a constrained generic with its inferred argument type. */
export function xaTrUnifyParams(ps: unknown, tys: unknown, tpset: unknown, tyenv: unknown): unknown {
  if ((pairp(ps) === null)) {
    return tyenv;
  } else {
    const pty = ((pairp(head(ps)) && pairp(tail(head(ps)))) ? nth(1n, head(ps)) : null);
    const aty = (pairp(tys) ? head(tys) : null);
    return xaTrUnifyParams(tail(ps), (pairp(tys) ? tail(tys) : null), tpset, xaTrUnify(pty, aty, tpset, tyenv));
  }
}

/** Resolves each constrained type parameter to the concrete type the call site inferred. */
export function xaTrCpTypes(cps: unknown, tyenv: unknown, fname: unknown, acc: unknown): unknown {
  if ((cps === null)) {
    return reverse(acc);
  } else {
    const nm = head(head(cps));
    const hit = xaAvlGet(nm, tyenv);
    if ((hit === null)) {
      throw new Error(("Type error: cannot infer type argument " + (nm + (" of constrained generic " + fname))));
    } else {
      return xaTrCpTypes(tail(cps), tyenv, fname, cons(tail(hit), acc));
    }
  }
}

/**
 * Rejects a type argument that cannot key one generated specialization, and returns the canonical identity of
 * each: a named type's own name, or the structural key of a constructor application such as `(list i64)`.
 */
export function xaTrCpIdents(tys: unknown, cps: unknown, fname: unknown, acc: unknown): unknown {
  if ((tys === null)) {
    return reverse(acc);
  } else {
    const nm = xaTrTyIdent(head(tys));
    if ((nm === null)) {
      throw new Error(("Type error: type " + (xaTrTyShow(head(tys)) + (" cannot instantiate type parameter " + (head(head(cps)) + (" of " + fname))))));
    } else {
      return xaTrCpIdents(tail(tys), tail(cps), fname, cons(nm, acc));
    }
  }
}

/** The mangled name component of each type argument of one instantiation, in declaration order. */
export function xaTrCpComps(tys: unknown, cps: unknown, fname: unknown, acc: unknown): unknown {
  if ((tys === null)) {
    return reverse(acc);
  } else {
    const c = xaTrTyComp(head(tys));
    if ((c === null)) {
      throw new Error(("Type error: type " + (xaTrTyShow(head(tys)) + (" cannot instantiate type parameter " + (head(head(cps)) + (" of " + fname))))));
    } else {
      return xaTrCpComps(tail(tys), tail(cps), fname, cons(c, acc));
    }
  }
}

/** Binds the type parameters of a parameterized impl to the type arguments of one concrete target. */
export function xaTrZipEnv(ns: unknown, tys: unknown, acc: unknown): unknown {
  if (((ns === null) || (pairp(tys) === null))) {
    return acc;
  } else {
    return xaTrZipEnv(tail(ns), tail(tys), xaAvlPut(head(ns), head(tys), acc));
  }
}

/** The concrete type bound to each type parameter of a parameterized impl, in declaration order. */
export function xaTrEnvTys(tps: unknown, tyenv: unknown, acc: unknown): unknown {
  if ((tps === null)) {
    return reverse(acc);
  } else {
    const h = xaAvlGet(head(head(tps)), tyenv);
    return xaTrEnvTys(tail(tps), tyenv, cons(((h === null) ? null : tail(h)), acc));
  }
}

/**
 * Tests whether `ty` implements trait `tlow`: directly, through a registered impl of its own shape, or through
 * the parameterized impl of its constructor once every element constraint that impl declares holds in turn.
 * The recursion is bounded by the monomorphization depth cap, so a constraint chain that never bottoms out
 * fails closed here exactly as the instantiation it would have driven does.
 */
export function xaTrHasImplP(tlow: unknown, ty: unknown, ctx: unknown, d: unknown): unknown {
  const ident = xaTrTyIdent(ty);
  if ((d > xaTrDepthCap())) {
    return null;
  } else if ((al_truthy(ident) && al_truthy(xaSbHasP(("i:" + (tlow + ("|" + ident))), ctx)))) {
    return true;
  } else {
    return xaTrHasPimplP(tlow, ty, ctx, d);
  }
}

/** Resolution of one trait obligation through the parameterized impl of the type's own constructor. */
export function xaTrHasPimplP(tlow: unknown, ty: unknown, ctx: unknown, d: unknown): unknown {
  const head_2 = ((pairp(ty) && al_truthy(xaProperListP(ty))) ? xaTrTyHead(ty) : null);
  const pr = ((head_2 === null) ? null : xaAvlGet(("p:" + (tlow + ("|" + head_2))), ctx));
  if ((pr === null)) {
    return null;
  } else {
    const rec = tail(pr);
    const args = tail(ty);
    if ((al_equal(xaListLen(nth(1n, rec)), xaListLen(args)) === null)) {
      return null;
    } else {
      return xaTrHasCpsP(nth(0n, rec), xaTrEnvTys(nth(0n, rec), xaTrZipEnv(nth(1n, rec), args, null), null), ctx, (d + 1n));
    }
  }
}

/** Tests every element constraint of a parameterized impl against the types one target binds to it. */
export function xaTrHasCpsP(tps: unknown, tys: unknown, ctx: unknown, d: unknown): unknown {
  if ((tps === null)) {
    return true;
  } else if (al_truthy(xaTrHasTraitsP(tail(head(tps)), head(tys), ctx, d))) {
    return xaTrHasCpsP(tail(tps), tail(tys), ctx, d);
  } else {
    return null;
  }
}

/**
 * Tests every trait of one bound against a concrete element type; an element whose type stayed unknown
 * satisfies nothing.
 */
export function xaTrHasTraitsP(traits: unknown, ty: unknown, ctx: unknown, d: unknown): unknown {
  if ((traits === null)) {
    return true;
  } else if ((ty === null)) {
    return null;
  } else if (al_truthy(xaTrHasImplP(stringDowncase(head(traits)), ty, ctx, d))) {
    return xaTrHasTraitsP(tail(traits), ty, ctx, d);
  } else {
    return null;
  }
}

/** Display name of a type in a diagnostic: a declared type's own spelling, or the type expression itself. */
export function xaTrTyDispOf(ty: unknown, ctx: unknown): unknown {
  const nm = xaTrTyname(ty);
  if ((nm === null)) {
    return xaTrTyShow(ty);
  } else {
    return xaTrTypeDisp(nm, ctx);
  }
}

/**
 * Enforces every trait constraint of one type parameter against the registered impls, resolving a structured
 * type argument through the parameterized impl of its constructor.
 */
export function xaTrChkOneImpl(traits: unknown, ty: unknown, ctx: unknown): unknown {
  if ((traits === null)) {
    return true;
  } else if (al_truthy(xaTrHasImplP(stringDowncase(head(traits)), ty, ctx, 0n))) {
    return xaTrChkOneImpl(tail(traits), ty, ctx);
  } else {
    throw new Error(("Type error: type " + (xaTrTyDispOf(ty, ctx) + (" does not implement trait " + head(traits)))));
  }
}

/** Enforces the trait constraints of every type parameter of one instantiation. */
export function xaTrChkImpls(cps: unknown, tys: unknown, ctx: unknown): unknown {
  if ((cps === null)) {
    return true;
  } else {
    const _c = xaTrChkOneImpl(tail(head(cps)), head(tys), ctx);
    return xaTrChkImpls(tail(cps), tail(tys), ctx);
  }
}

/** Binds the constrained type parameters of a specialization to their concrete type arguments. */
export function xaTrBindCps(cps: unknown, tys: unknown, tyenv: unknown): unknown {
  if ((cps === null)) {
    return tyenv;
  } else {
    return xaTrBindCps(tail(cps), tail(tys), xaAvlPut(head(head(cps)), head(tys), tyenv));
  }
}

/** Tests whether one type parameter carries a trait constraint on this generic. */
export function xaTrCpMemberP(nm: unknown, cps: unknown): unknown {
  if ((cps === null)) {
    return null;
  } else if (al_equal(nm, head(head(cps)))) {
    return true;
  } else {
    return xaTrCpMemberP(nm, tail(cps));
  }
}

/** Keeps the unconstrained type parameters of a generic, which survive into the specialized header. */
export function xaTrFreeTps(alltp: unknown, cps: unknown, acc: unknown): unknown {
  if ((alltp === null)) {
    return reverse(acc);
  } else if (al_truthy(xaTrCpMemberP(head(alltp), cps))) {
    return xaTrFreeTps(tail(alltp), cps, acc);
  } else {
    return xaTrFreeTps(tail(alltp), cps, cons(head(alltp), acc));
  }
}

/** Converts a list of type-parameter names back into header symbols. */
export function xaTrSyms(xs: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return reverse(acc);
  } else {
    return xaTrSyms(tail(xs), cons(stringToSymbol(head(xs)), acc));
  }
}

/**
 * Converts effect-parameter names back into `!e` header symbols, so a specialization re-declares every effect
 * parameter its inherited capability spec still mentions.
 */
export function xaTrEffSyms(xs: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return reverse(acc);
  } else {
    return xaTrEffSyms(tail(xs), cons(stringToSymbol(("!" + head(xs))), acc));
  }
}

/** Substitutes the concrete type arguments into the declared parameter list of a specialization. */
export function xaTrSubstParams(ps: unknown, tyenv: unknown, acc: unknown): unknown {
  if ((pairp(ps) === null)) {
    return reverse(acc);
  } else {
    const p = head(ps);
    return xaTrSubstParams(tail(ps), tyenv, cons(
      (
        (pairp(p) && pairp(tail(p)))
          ? cons(head(p), cons(xaTrSubstEnv(nth(1n, p), tyenv), tail(tail(p))))
          : p
      ),
      acc
    ));
  }
}

/**
 * Builds the canonical owner key `<fn>|<t1>|<t2>...` of a monomorphized instance so two distinct concrete
 * type-argument tuples whose z-encoded `<fn>__xat_...` symbols ever collide are detected as defense in depth.
 */
export function xaTrSpecOwnerLoop(names: unknown, acc: unknown): unknown {
  if ((names === null)) {
    return acc;
  } else {
    return xaTrSpecOwnerLoop(tail(names), (acc + ("|" + head(names))));
  }
}

/**
 * Queues one monomorphized instance, rejecting z-encoded specialization name collisions and depth cap
 * overflow. `benv` carries the complete type substitution of a parameterized impl's instance, which binds
 * every type parameter of its template rather than only the constrained ones; `owner` names the module that
 * wrote such an impl, so the generated helper keeps that module's privacy.
 */
export function xaTrEnqueue(fnlow: unknown, spec: unknown, names: unknown, tyargs: unknown, benv: unknown, owner: unknown, st: unknown): unknown {
  const okey = xaTrSpecOwnerLoop(names, fnlow);
  const prev = xaAvlGet(("s:" + spec), nth(0n, st));
  if (((!(prev === null)) && al_equal(tail(prev), okey))) {
    return st;
  } else if ((!(prev === null))) {
    throw new Error(("Impl error: trait specializations " + (tail(prev) + (" and " + (okey + (" both generate " + (spec + "; rename one so the generated names stay distinct")))))));
  } else {
    const d = (nth(2n, st) + 1n);
    if ((d > xaTrDepthCap())) {
      throw new Error(("Type error: trait specialization depth exceeded while instantiating " + fnlow));
    } else {
      return [
        xaAvlPut(
          ("s:" + spec),
          okey,
          ((owner === null) ? nth(0n, st) : xaAvlPut(("so:" + spec), owner, nth(0n, st)))
        ),
        cons([fnlow, spec, tyargs, d, benv], nth(1n, st)),
        nth(2n, st)
      ];
    }
  }
}

/** Concrete type-parameter substitution of the specialization being rewritten, or nil outside one. */
export function xaTrSubOf(tps: unknown): unknown {
  const h = xaAvlGet(" ?sub", tps);
  if ((h === null)) {
    return null;
  } else {
    return tail(h);
  }
}

/** Tests whether the rewriter is walking a template's abstract check copy. */
export function xaTrAbsP(tps: unknown): unknown {
  return xaSbHasP(" ?abs", tps);
}

/** Tests whether a template type variable carries a given trait among its declared bounds (abstract mode only). */
export function xaTrTvBoundP(nm: unknown, tlow: unknown, tps: unknown): unknown {
  const h = xaAvlGet(nm, tps);
  return ((!(h === null)) ? (pairp(tail(h)) ? xaTrEffMemberP(tlow, tail(h)) : null) : null);
}

/** Rewrites the declared type of one `(name T)` / `(name . T)` binder under a specialization's substitution. */
export function xaTrSubstBinder(v: unknown, sub: unknown): unknown {
  if (((sub === null) || (pairp(v) === null))) {
    return v;
  } else if (pairp(tail(v))) {
    return cons(head(v), cons(xaTrSubstEnv(nth(1n, v), sub), tail(tail(v))));
  } else if ((tail(v) === null)) {
    return v;
  } else {
    return cons(head(v), xaTrSubstEnv(tail(v), sub));
  }
}

/** Rewrites the declared types of a proper binder list (lambda parameters, `bind` binders) under a substitution. */
export function xaTrSubstPlist(ps: unknown, sub: unknown): unknown {
  if ((al_truthy(sub) && pairp(ps) && al_truthy(xaProperListP(ps)))) {
    return xaTrSubstParams(ps, sub, null);
  } else {
    return ps;
  }
}

/** Rewrites a list of argument expressions, returning `(arguments types state)`. */
export function xaTrRwArgs(xs: unknown, env: unknown, tps: unknown, ctx: unknown, st: unknown, acc: unknown, tacc: unknown): unknown {
  if ((pairp(xs) === null)) {
    return [reverse(acc), reverse(tacc), st];
  } else {
    const r = xaTrRwExpr(head(xs), env, tps, ctx, st);
    return xaTrRwArgs(tail(xs), env, tps, ctx, nth(2n, r), cons(nth(0n, r), acc), cons(nth(1n, r), tacc));
  }
}

/** Rewrites a body form list, returning `(forms type-of-last state)`. */
export function xaTrRwBody(xs: unknown, env: unknown, tps: unknown, ctx: unknown, st: unknown, acc: unknown): unknown {
  if ((pairp(xs) === null)) {
    return [reverse(acc), null, st];
  } else {
    const r = xaTrRwExpr(head(xs), env, tps, ctx, st);
    if (pairp(tail(xs))) {
      return xaTrRwBody(tail(xs), env, tps, ctx, nth(2n, r), cons(nth(0n, r), acc));
    } else {
      return [reverse(cons(nth(0n, r), acc)), nth(1n, r), nth(2n, r)];
    }
  }
}

/**
 * Rewrites `let` / `let*` / `par-let` bindings, extending the inference environment as it goes. Inside a
 * specialization each binder's declared type is instantiated, so `((tmp a) x)` binds `tmp` at the concrete type.
 */
export function xaTrRwBnds(bnds: unknown, ienv: unknown, benv: unknown, seq: unknown, tps: unknown, ctx: unknown, st: unknown, acc: unknown): unknown {
  if ((pairp(bnds) === null)) {
    return [reverse(acc), benv, st];
  } else {
    const b = head(bnds);
    const v = xaTrSubstBinder((pairp(b) ? head(b) : b), xaTrSubOf(tps));
    const init = ((pairp(b) && pairp(tail(b))) ? nth(1n, b) : null);
    const nm = (symbolp(v) ? xaTrChkLocal(stringDowncase(al_str(v))) : ((pairp(v) && symbolp(head(v))) ? xaTrChkLocal(stringDowncase(al_str(head(v)))) : null));
    const dty = ((pairp(v) === null) ? null : (pairp(tail(v)) ? nth(1n, v) : ((tail(v) === null) ? null : tail(v))));
    const r = xaTrRwExpr(init, ienv, tps, ctx, st);
    const ity = ((nth(1n, r) === null) ? xaTrAdtFieldTy(init, ienv, ctx) : nth(1n, r));
    const ty = ((dty === null) ? ity : dty);
    const benv2 = ((nm === null) ? benv : xaAvlPut(nm, ty, benv));
    const nb = (pairp(b) ? cons(v, cons(nth(0n, r), tail(tail(b)))) : b);
    return xaTrRwBnds(tail(bnds), (al_truthy(seq) ? benv2 : ienv), benv2, seq, tps, ctx, nth(2n, r), cons(nb, acc));
  }
}

/** Rewrites `cond` clauses, joining the result types of every arm. */
export function xaTrRwCls(cls: unknown, env: unknown, tps: unknown, ctx: unknown, st: unknown, acc: unknown, ty: unknown, first: unknown): unknown {
  if ((pairp(cls) === null)) {
    return [reverse(acc), ty, st];
  } else {
    const c = head(cls);
    const r = xaTrRwBody((pairp(c) ? c : null), env, tps, ctx, st, null);
    return xaTrRwCls(tail(cls), env, tps, ctx, nth(2n, r), cons((pairp(c) ? nth(0n, r) : c), acc), (al_truthy(first) ? nth(1n, r) : xaTrJoinTy(ty, nth(1n, r))), null);
  }
}

/**
 * Rewrites `case` clause bodies while leaving the key datums of each clause intact; `sv` names the scrutinee
 * variable when this `case` is a lowered ADT `match`, so each arm knows the variant its tag selects.
 */
export function xaTrRwCaseCls(cls: unknown, sv: unknown, env: unknown, tps: unknown, ctx: unknown, st: unknown, acc: unknown): unknown {
  if ((pairp(cls) === null)) {
    return [reverse(acc), st];
  } else {
    const c = head(cls);
    const benv = (pairp(c) ? xaTrCaseArmEnv(sv, head(c), env) : env);
    const r = xaTrRwBody((pairp(c) ? tail(c) : null), benv, tps, ctx, st, null);
    return xaTrRwCaseCls(tail(cls), sv, env, tps, ctx, nth(2n, r), cons((pairp(c) ? cons(head(c), nth(0n, r)) : c), acc));
  }
}

/** Rewrites `match` clause bodies with every pattern binder bound as an unknown local. */
export function xaTrRwMatchCls(cls: unknown, env: unknown, tps: unknown, ctx: unknown, st: unknown, acc: unknown): unknown {
  if ((pairp(cls) === null)) {
    return [reverse(acc), st];
  } else {
    const c = head(cls);
    const benv = (pairp(c) ? xaTrPatEnv([head(c)], env) : env);
    const r = xaTrRwBody((pairp(c) ? tail(c) : null), benv, tps, ctx, st, null);
    return xaTrRwMatchCls(tail(cls), env, tps, ctx, nth(2n, r), cons((pairp(c) ? cons(head(c), nth(0n, r)) : c), acc));
  }
}

/** Checks every argument of a resolved trait method call against the instantiated signature. */
export function xaTrChkArgs(ps: unknown, tys: unknown, tp: unknown, dty: unknown, mdisp: unknown, i: unknown): unknown {
  if ((ps === null)) {
    return true;
  } else {
    const want = xaTrSubstTp(tail(head(ps)), tp, dty);
    const got = (pairp(tys) ? head(tys) : null);
    if (((got === null) ||
      al_equal(xaTrTyKey(want), "any") ||
      al_equal(xaTrTyKey(got), xaTrTyKey(want)))) {
      return xaTrChkArgs(tail(ps), (pairp(tys) ? tail(tys) : null), tp, dty, mdisp, (i + 1n));
    } else {
      throw new Error(("Type error: argument " + (al_str((i + 1n)) + (" of trait method " + (mdisp + (" expects " + (xaTrTyShow(want) + (" but got " + xaTrTyShow(got)))))))));
    }
  }
}

/** Declared parameter types of a trait method instantiated at the receiver type. */
export function xaTrStubPtys(ps: unknown, tp: unknown, dty: unknown, acc: unknown): unknown {
  if ((pairp(ps) === null)) {
    return reverse(acc);
  } else {
    return xaTrStubPtys(tail(ps), tp, dty, cons(xaTrSubstTp(tail(head(ps)), tp, dty), acc));
  }
}

/** Typed stub parameters `((p0 T0) (p1 T1) ...)` over a list of parameter types. */
export function xaTrStubParams(ptys: unknown, i: unknown, acc: unknown): unknown {
  if ((pairp(ptys) === null)) {
    return reverse(acc);
  } else {
    return xaTrStubParams(tail(ptys), (i + 1n), cons([stringToSymbol(("p" + al_str(i))), head(ptys)], acc));
  }
}

/** Binds each argument of a stubbed call to a fresh `__xat_a<i>` temporary, returning the `let` binding list. */
export function xaTrStubTmps(args: unknown, i: unknown, acc: unknown): unknown {
  if ((pairp(args) === null)) {
    return reverse(acc);
  } else {
    return xaTrStubTmps(tail(args), (i + 1n), cons([stringToSymbol(("__xat_a" + al_str(i))), head(args)], acc));
  }
}

/**
 * Capability clause re-declaring a trait method's normalized effects (lowercase `!cap` names) on its stub type, or
 * `!pure` when it is pure (omitting the 3rd `fn` slot would leave the stub unannotated and require `!dyn` in any
 * module that also has escaping effectful closures).
 */
export function xaTrStubCaps(effs: unknown): unknown {
  if ((effs === null)) {
    return sym("!pure");
  } else if ((tail(effs) === null)) {
    return stringToSymbol(head(effs));
  } else {
    return xaTrSyms(effs, null);
  }
}

/**
 * Stands in for a trait method call on a template type variable inside the template's abstract check copy:
 *   (let ((__xat_a0 arg0) ...)
 *     (let ((__xat_stub (__xa_uniq nil (lambda ((p0 T0) ...) -> R (error ...)) '(fn (T0 ...) R !eff))))
 *       (funcall __xat_stub __xat_a0 ...)))
 * (the typed binder in the shape macro expansion gives every annotated `let`). The arguments are evaluated first,
 * outside every generated binder, and the declared function type carries the method's exact signature and
 * effects (`!pure` when pure) at that type variable, so the typechecker and capability checker see the call the
 * trait declares while no impl is chosen. The copy is never called, so the stub body never runs.
 */
export function xaTrStubCall(mrec: unknown, tp: unknown, dty: unknown, args: unknown): unknown {
  const ptys = xaTrStubPtys(nth(2n, mrec), tp, dty, null);
  const rty = xaTrSubstTp(nth(3n, mrec), tp, dty);
  const fty = [sym("fn"), ptys, rty, xaTrStubCaps(nth(4n, mrec))];
  const lam = [
    sym("lambda"),
    xaTrStubParams(ptys, 0n, null),
    sym("->"),
    rty,
    [sym("error"), ("unreachable trait method stub " + nth(1n, mrec))]
  ];
  const tmps = xaTrStubTmps(args, 0n, null);
  return [
    sym("let"),
    tmps,
    [
      sym("let"),
      [[sym("__xat_stub"), [sym("__xa_uniq"), null, lam, [sym("quote"), fty]]]],
      cons(sym("funcall"), cons(sym("__xat_stub"), xaTrBinderSyms(tmps, null)))
    ]
  ];
}

/** The binder symbols of a `let` binding list, in order. */
export function xaTrBinderSyms(bnds: unknown, acc: unknown): unknown {
  if ((pairp(bnds) === null)) {
    return reverse(acc);
  } else {
    return xaTrBinderSyms(tail(bnds), cons(head(head(bnds)), acc));
  }
}

/** Looks up the generated helper of one trait method at a concrete receiver type, named or structured. */
export function xaTrImplHit(tlow: unknown, dty: unknown, hn: unknown, ctx: unknown): unknown {
  const ident = xaTrTyIdent(dty);
  if ((ident === null)) {
    return null;
  } else {
    return xaAvlGet(("im:" + (tlow + ("|" + (ident + ("|" + hn))))), ctx);
  }
}

/**
 * Resolves a concrete trait-method call directly to its impl helper, with zero runtime dispatch. A receiver
 * typed by a type parameter is only legal inside a template's abstract check copy, and only when the trait is
 * among that variable's declared bounds; it becomes a typed stub there (`xa-tr-stub-call`). A structured
 * receiver with no impl of its own shape goes to the parameterized impl of its constructor.
 */
export function xaTrRwMethod(hn: unknown, args: unknown, tys: unknown, tps: unknown, ctx: unknown, st: unknown): unknown {
  const tlow = tail(xaAvlGet(("m:" + hn), ctx));
  const trec = tail(xaAvlGet(("t:" + tlow), ctx));
  const tdisp = nth(0n, trec);
  const tp = nth(1n, trec);
  const mrec = xaTrFindMethod(nth(2n, trec), hn);
  const ps = nth(2n, mrec);
  const mdisp = nth(1n, mrec);
  const _ar = (
    al_equal(xaListLen(args), xaListLen(ps))
      ? true
      : (() => { throw new Error(("Type error: trait method " + (mdisp + (" expects " + (al_str(xaListLen(ps)) + " arguments"))))); })()
  );
  const dty = nth(nth(5n, mrec), tys);
  const dname = xaTrTyname(dty);
  const _u = (
    (dty === null)
      ? (() => { throw new Error(("Type error: cannot infer the receiver type of trait method " + mdisp)); })()
      : true
  );
  const tvar = (al_truthy(dname) ? xaSbHasP(dname, tps) : null);
  const _tv = (
    (al_truthy(tvar) && (xaTrTvBoundP(dname, tlow, tps) === null))
      ? (() => { throw new Error(("Type error: type parameter " + (dname + (" lacks required trait constraint " + tdisp)))); })()
      : true
  );
  const rty = xaTrSubstTp(nth(3n, mrec), tp, dty);
  const _ck = xaTrChkArgs(ps, tys, tp, dty, mdisp, 0n);
  const impl = (al_truthy(tvar) ? null : xaTrImplHit(tlow, dty, hn, ctx));
  if (al_truthy(tvar)) {
    return [xaTrStubCall(mrec, tp, dty, args), rty, st];
  } else if ((!(impl === null))) {
    return [cons(stringToSymbol(tail(impl)), args), rty, st];
  } else {
    return xaTrRwBmethod(hn, args, tps, ctx, st, tlow, tdisp, tp, mrec, dty, rty);
  }
}

/**
 * Resolves a trait-method call whose receiver is a structured type through the parameterized impl of its
 * constructor: the impl's type parameters are bound from the receiver, every element constraint is enforced,
 * and the method template is monomorphized once per receiver type under the impl helper name of the shared
 * naming contract (`(Ord (list i64))` reaches `__xat_impl_ord_list_i64_cmp`). A recursive call on the same
 * receiver type finds that instance already queued, so the specialized body keeps its own tail recursion.
 * Inside a template's abstract check copy the call becomes a typed stub instead, once the bounds of the
 * template's own type variables are shown to cover the impl's element constraints.
 */
export function xaTrRwBmethod(hn: unknown, args: unknown, tps: unknown, ctx: unknown, st: unknown, tlow: unknown, tdisp: unknown, tp: unknown, mrec: unknown, dty: unknown, rty: unknown): unknown {
  const head_2 = ((pairp(dty) && al_truthy(xaProperListP(dty))) ? xaTrTyHead(dty) : null);
  const pr = ((head_2 === null) ? null : xaAvlGet(("p:" + (tlow + ("|" + head_2))), ctx));
  const _im = (
    (pr === null)
      ? (() => { throw new Error(("Type error: type " + (xaTrTyDispOf(dty, ctx) + (" does not implement trait " + tdisp)))); })()
      : true
  );
  const rec = tail(pr);
  const targs = nth(1n, rec);
  const tas = tail(dty);
  const _ar = (
    al_equal(xaListLen(targs), xaListLen(tas))
      ? true
      : (() => { throw new Error(("Type error: type " + (xaTrTyShow(dty) + (" does not implement trait " + tdisp)))); })()
  );
  const tyenv = xaTrZipEnv(targs, tas, null);
  const itps = nth(0n, rec);
  const itys = xaTrEnvTys(itps, tyenv, null);
  if (al_truthy(xaTrAbsP(tps))) {
    const _en = xaTrChkEntail(itps, itys, tps, ctx, tdisp);
    return [xaTrStubCall(mrec, tp, dty, args), rty, st];
  } else {
    const _el = xaTrChkImpls(itps, itys, ctx);
    const _sp = xaTrChkConcSupers(xaTrAllSupers(tlow, ctx), dty, tdisp, ctx);
    const comp = xaTrTyComp(dty);
    const _c = (
      (comp === null)
        ? (() => { throw new Error(("Type error: type " + (xaTrTyShow(dty) + (" cannot instantiate trait " + tdisp)))); })()
        : true
    );
    const tmpl = xaTrBimplName(tlow, xaTrZenc(head_2), hn);
    const own = xaAvlGet(("io:" + tmpl), ctx);
    const spec = xaTrImplNameC(tlow, comp, hn);
    const st1 = xaTrEnqueue(tmpl, spec, [xaTrTyIdent(dty)], itys, tyenv, ((own === null) ? null : tail(own)), st);
    return [cons(stringToSymbol(spec), args), rty, st1];
  }
}

/**
 * Re-checks every supertrait obligation at the concrete type one parameterized impl is instantiated for. Pass
 * A proves the obligation structurally over the whole constructor; this proves it again for the exact element
 * types the call supplies, so `(cmp (list (make-NoEq 1)) ...)` is rejected when `NoEq` has no `Eq` impl even
 * though `(list a)` does have one for every `a` that is `Eq`.
 */
export function xaTrChkConcSupers(ss: unknown, dty: unknown, tdisp: unknown, ctx: unknown): unknown {
  if ((ss === null)) {
    return true;
  } else if (al_truthy(xaTrHasImplP(head(ss), dty, ctx, 0n))) {
    return xaTrChkConcSupers(tail(ss), dty, tdisp, ctx);
  } else {
    throw new Error(("Type error: type " + (xaTrTyShow(dty) + (" must implement supertrait " + (xaTrTraitDisp(head(ss), ctx) + (" required by " + tdisp))))));
  }
}

/** Requires every trait of a callee constraint among the bounds of the template type variable bound to it. */
export function xaTrChkTvTraits(traits: unknown, nm: unknown, tps: unknown): unknown {
  if ((traits === null)) {
    return true;
  } else if (al_truthy(xaTrTvBoundP(nm, stringDowncase(head(traits)), tps))) {
    return xaTrChkTvTraits(tail(traits), nm, tps);
  } else {
    throw new Error(("Type error: type parameter " + (nm + (" lacks required trait constraint " + head(traits)))));
  }
}

/**
 * Entailment of one constraint by an open type argument inside a template's abstract check copy: the type's
 * constructor must carry a parameterized impl of the trait. The impl's own element constraints are enforced
 * when an instance is built, at the concrete types the caller supplies there.
 */
export function xaTrChkAbsTraits(traits: unknown, ty: unknown, ctx: unknown): unknown {
  const h = ((pairp(ty) && al_truthy(xaProperListP(ty))) ? xaTrTyHead(ty) : null);
  if ((h === null)) {
    throw new Error(("Type error: type " + (xaTrTyShow(ty) + " cannot instantiate a trait-constrained type parameter")));
  } else {
    return xaTrChkAbsLoop(traits, ty, h, ctx);
  }
}

/** Checks one open type argument against each trait of a bound, by the parameterized impls of its constructor. */
export function xaTrChkAbsLoop(traits: unknown, ty: unknown, h: unknown, ctx: unknown): unknown {
  if ((traits === null)) {
    return true;
  } else if (al_truthy(xaSbHasP(("p:" + (stringDowncase(head(traits)) + ("|" + h))), ctx))) {
    return xaTrChkAbsLoop(tail(traits), ty, h, ctx);
  } else {
    throw new Error(("Type error: type " + (xaTrTyShow(ty) + (" does not implement trait " + head(traits)))));
  }
}

/**
 * Checks the trait constraints of one constrained generic call made inside a template's abstract check copy: a
 * type argument that is one of the template's own type variables must carry every trait the callee requires
 * (bounded polymorphism), a concrete one must be a named type implementing each of them, and a structured one
 * must have a parameterized impl of each.
 */
export function xaTrChkEntail(cps: unknown, tys: unknown, tps: unknown, ctx: unknown, fname: unknown): unknown {
  if ((cps === null)) {
    return true;
  } else {
    const ty = head(tys);
    const nm = xaTrTyname(ty);
    const _c = ((al_truthy(nm) && al_truthy(xaSbHasP(nm, tps))) ? xaTrChkTvTraits(tail(head(cps)), nm, tps) : ((!(nm === null)) ? xaTrChkOneImpl(tail(head(cps)), ty, ctx) : (pairp(ty) ? xaTrChkAbsTraits(tail(head(cps)), ty, ctx) : (() => { throw new Error(("Type error: type " + (xaTrTyShow(ty) + (" cannot instantiate type parameter " + (head(head(cps)) + (" of " + fname)))))); })())));
    return xaTrChkEntail(tail(cps), tail(tys), tps, ctx, fname);
  }
}

/**
 * Rewrites a call of a constrained generic to its monomorphized instance, queueing the instance. Inside a
 * template's abstract check copy the call goes to the callee's own check copy instead, once the bounds of the
 * template's type variables are shown to cover the callee's constraints; no instance is queued from there.
 */
export function xaTrRwGeneric(hn: unknown, args: unknown, tys: unknown, tps: unknown, ctx: unknown, st: unknown): unknown {
  const g = tail(xaAvlGet(("g:" + hn), ctx));
  const ps = nth(2n, g);
  const cps = nth(8n, g);
  const tpset = nth(9n, g);
  const _ar = (
    al_equal(xaListLen(args), xaListLen(ps))
      ? true
      : (() => { throw new Error(("Type error: constrained generic " + (hn + (" expects " + (al_str(xaListLen(ps)) + " arguments"))))); })()
  );
  const tyenv = xaTrUnifyParams(ps, tys, tpset, null);
  const tyargs = xaTrCpTypes(cps, tyenv, hn, null);
  const rty = (al_truthy(nth(3n, g)) ? xaTrInstTy(nth(4n, g), tyenv, tpset) : null);
  if (al_truthy(xaTrAbsP(tps))) {
    const _en = xaTrChkEntail(cps, tyargs, tps, ctx, hn);
    return [cons(stringToSymbol(xaTrChkName(hn)), args), rty, st];
  } else {
    const idents = xaTrCpIdents(tyargs, cps, hn, null);
    const _im = xaTrChkImpls(cps, tyargs, ctx);
    const spec = xaTrSpecName(hn, xaTrCpComps(tyargs, cps, hn, null));
    const st1 = xaTrEnqueue(hn, spec, idents, tyargs, null, null, st);
    return [cons(stringToSymbol(spec), args), rty, st1];
  }
}

/** Tests whether a substituted type still mentions an unbound type parameter, making it unusable. */
export function xaTrTyOpenP(ty: unknown, tpset: unknown): unknown {
  return xaTrTyOpenLoop([ty], tpset);
}

/** Explicit-stack scan for leftover type parameters inside a substituted type expression. */
export function xaTrTyOpenLoop(stk: unknown, tpset: unknown): unknown {
  if ((stk === null)) {
    return null;
  } else {
    const x = head(stk);
    const rem = tail(stk);
    if ((x === null)) {
      return xaTrTyOpenLoop(rem, tpset);
    } else if (symbolp(x)) {
      if (al_truthy(xaSbHasP(stringDowncase(al_str(x)), tpset))) {
        return true;
      } else {
        return xaTrTyOpenLoop(rem, tpset);
      }
    } else if (pairp(x)) {
      return xaTrTyOpenLoop(cons(head(x), cons(tail(x), rem)), tpset);
    } else {
      return xaTrTyOpenLoop(rem, tpset);
    }
  }
}

/** Rewrites one call form, resolving trait methods and constrained generics by their argument types. */
export function xaTrRwCall(hn: unknown, e: unknown, env: unknown, tps: unknown, ctx: unknown, st: unknown): unknown {
  const r = xaTrRwArgs(tail(e), env, tps, ctx, st, null, null);
  if (al_truthy(xaTrEnvHasP(hn, env))) {
    return [cons(head(e), nth(0n, r)), null, nth(2n, r)];
  } else if (al_truthy(xaSbHasP(("f:" + hn), ctx))) {
    return [cons(head(e), nth(0n, r)), xaTrCallTy(hn, nth(1n, r), nth(0n, r), ctx), nth(2n, r)];
  } else if (al_truthy(xaSbHasP(("m:" + hn), ctx))) {
    return xaTrRwMethod(hn, nth(0n, r), nth(1n, r), tps, ctx, nth(2n, r));
  } else if (al_truthy(xaSbHasP(("g:" + hn), ctx))) {
    return xaTrRwGeneric(hn, nth(0n, r), nth(1n, r), tps, ctx, nth(2n, r));
  } else if ((stringFind(hn, "__xat__chk", 0n) >= 0n)) {
    throw new Error(("Trait error: forbidden internal compiler name " + (hn + ": a template check copy is never callable")));
  } else {
    return [cons(head(e), nth(0n, r)), xaTrCallTy(hn, nth(1n, r), nth(0n, r), ctx), nth(2n, r)];
  }
}

/**
 * Rewrites a `lambda`, binding its parameters before walking the body. Inside a specialization the parameter and
 * return annotations are instantiated at the concrete types.
 */
export function xaTrRwLambda(hd: unknown, args: unknown, env: unknown, tps: unknown, ctx: unknown, st: unknown): unknown {
  const lh = xaParseLambdaHdr(args);
  const sub = xaTrSubOf(tps);
  const lps = xaTrSubstPlist(nth(0n, lh), sub);
  const lret = ((sub === null) ? nth(3n, lh) : xaTrSubstEnv(nth(3n, lh), sub));
  const benv = xaTrParamsEnv(lps, env);
  const r = xaTrRwBody(nth(4n, lh), benv, tps, ctx, st, null);
  const pfx = (al_truthy(nth(2n, lh)) ? [hd, lps, sym("->"), lret] : [hd, lps]);
  return [xaAppendFast(pfx, nth(0n, r)), null, nth(2n, r)];
}

/**
 * Rewrites `bind` / `mv-let`: the producer under the enclosing scope, the body with every bare or typed `(x T)`
 * binder in scope at its declared type (instantiated inside a specialization); the form takes the body's type.
 */
export function xaTrRwBind(hd: unknown, args: unknown, e: unknown, env: unknown, tps: unknown, ctx: unknown, st: unknown): unknown {
  if (((pairp(args) && pairp(tail(args))) === null)) {
    return [e, null, st];
  } else {
    const bnds = xaTrSubstPlist(head(args), xaTrSubOf(tps));
    const rp = xaTrRwExpr(nth(1n, args), env, tps, ctx, st);
    const benv = (al_truthy(xaProperListP(bnds)) ? xaTrParamsEnv(bnds, env) : xaTrPatEnv([bnds], env));
    const r = xaTrRwBody(tail(tail(args)), benv, tps, ctx, nth(2n, rp), null);
    return [cons(hd, cons(bnds, cons(nth(0n, rp), nth(0n, r)))), nth(1n, r), nth(2n, r)];
  }
}

/** Rewrites `__xa_uniq`, instantiating its quoted type annotation inside a specialization. */
export function xaTrRwUniq(hd: unknown, args: unknown, env: unknown, tps: unknown, ctx: unknown, st: unknown): unknown {
  const r = xaTrRwArgs(args, env, tps, ctx, st, null, null);
  const q0 = xaNthSafe(2n, args);
  const qq = (pairp(q0) && (symbolp(head(q0)) && (al_equal(al_str(head(q0)), "quote") && pairp(tail(q0)))));
  const sub = xaTrSubOf(tps);
  const q = ((al_truthy(qq) && al_truthy(sub)) ? [sym("quote"), xaTrSubstEnv(nth(1n, q0), sub)] : q0);
  const ra = nth(0n, r);
  const na = (
    (al_truthy(qq) && al_truthy(sub))
      ? cons(head(ra), cons(nth(1n, ra), cons(q, tail(tail(tail(ra))))))
      : ra
  );
  return [cons(hd, na), (al_truthy(qq) ? nth(1n, q) : xaNthSafe(1n, nth(1n, r))), nth(2n, r)];
}

/** Rewrites one compound form, dispatching the binding forms before ordinary calls. */
export function xaTrRwForm(hd: unknown, hn: unknown, args: unknown, e: unknown, env: unknown, tps: unknown, ctx: unknown, st: unknown): unknown {
  if (al_truthy(xaStrIn(hn, "quote", "__xa_vec_lit"))) {
    return [e, (al_equal(hn, "quote") ? xaTrQuoteTy(args) : sym("vec")), st];
  } else if (al_truthy(xaStrIn(hn, "let", "let*", "par-let"))) {
    const seq = al_equal(hn, "let*");
    const rb = xaTrRwBnds(head(args), env, env, seq, tps, ctx, st, null);
    const r = xaTrRwBody(tail(args), nth(1n, rb), tps, ctx, nth(2n, rb), null);
    return [cons(hd, cons(nth(0n, rb), nth(0n, r))), nth(1n, r), nth(2n, r)];
  } else if (al_equal(hn, "lambda")) {
    return xaTrRwLambda(hd, args, env, tps, ctx, st);
  } else if (al_truthy(xaStrIn(hn, "mv-let", "bind"))) {
    return xaTrRwBind(hd, args, e, env, tps, ctx, st);
  } else if (al_equal(hn, "if")) {
    const r = xaTrRwArgs(args, env, tps, ctx, st, null, null);
    return [
      cons(hd, nth(0n, r)),
      (al_equal(xaListLen(args), 3n) ? xaTrJoinTy(nth(1n, nth(1n, r)), nth(2n, nth(1n, r))) : null),
      nth(2n, r)
    ];
  } else if (al_equal(hn, "cond")) {
    const r = xaTrRwCls(args, env, tps, ctx, st, null, null, true);
    return [cons(hd, nth(0n, r)), nth(1n, r), nth(2n, r)];
  } else if (al_equal(hn, "case")) {
    const rk = xaTrRwExpr(head(args), env, tps, ctx, st);
    const r = xaTrRwCaseCls(tail(args), xaTrCaseTagVar(head(args)), env, tps, ctx, nth(2n, rk), null);
    return [cons(hd, cons(nth(0n, rk), nth(0n, r))), null, nth(1n, r)];
  } else if (al_equal(hn, "match")) {
    const rk = xaTrRwExpr(head(args), env, tps, ctx, st);
    const r = xaTrRwMatchCls(tail(args), env, tps, ctx, nth(2n, rk), null);
    return [cons(hd, cons(nth(0n, rk), nth(0n, r))), null, nth(1n, r)];
  } else if (al_equal(hn, "recv-match")) {
    const r = xaTrRwMatchCls(args, env, tps, ctx, st, null);
    return [cons(hd, nth(0n, r)), null, nth(1n, r)];
  } else if (al_truthy(xaStrIn(hn, "progn", "with-arena", "catch-return"))) {
    const r = xaTrRwBody(args, env, tps, ctx, st, null);
    return [cons(hd, nth(0n, r)), nth(1n, r), nth(2n, r)];
  } else if (al_equal(hn, "__xa_uniq")) {
    return xaTrRwUniq(hd, args, env, tps, ctx, st);
  } else {
    return xaTrRwCall(hn, e, env, tps, ctx, st);
  }
}

/**
 * Receiver type of an integer literal during trait dispatch, matching `xa-typ-int-lit-type` exactly: a 61-bit
 * fixnum is `i64`; a BigInt literal still inside the signed 64-bit window stays unknown, because the
 * `allowbig` codegen path legitimately takes one where an `i64` is declared; anything wider is the exact
 * `int`, so `(sq 1000000000000000000000000)` dispatches to `(impl (Dbl int) ...)` instead of failing to infer
 * a receiver at all.
 */
export function xaTrLitTy(e: unknown): unknown {
  if (al_truthy(xaFixnumFits(e))) {
    return sym("i64");
  } else if (((e >= -9223372036854775808n) && (e <= 9223372036854775807n))) {
    return null;
  } else {
    return sym("int");
  }
}

/** Rewrites one expression, returning `(rewritten-form inferred-type state)`. */
export function xaTrRwExpr(e: unknown, env: unknown, tps: unknown, ctx: unknown, st: unknown): unknown {
  if ((e === null)) {
    return [e, null, st];
  } else if (stringp(e)) {
    return [e, sym("str"), st];
  } else if (f64p(e)) {
    return [e, sym("f64"), st];
  } else if (numberp(e)) {
    return [e, xaTrLitTy(e), st];
  } else if (symbolp(e)) {
    const s = stringDowncase(al_str(e));
    if ((al_truthy(xaSbHasP(("m:" + s), ctx)) && (xaTrEnvHasP(s, env) === null))) {
      throw new Error(("Unbound variable: " + s));
    } else {
      return [e, (al_equal(s, "t") ? sym("bool") : xaTrEnvTy(s, env)), st];
    }
  } else if ((pairp(e) === null)) {
    return [e, null, st];
  } else if ((symbolp(head(e)) === null)) {
    const r = xaTrRwArgs(e, env, tps, ctx, st, null, null);
    return [nth(0n, r), null, nth(2n, r)];
  } else {
    return xaTrRwForm(head(e), stringDowncase(al_str(head(e))), tail(e), e, env, tps, ctx, st);
  }
}

/** Validates a `(a Trait ...)` constraint list and returns its trait names. */
export function xaTrCnames(xs: unknown, fname: unknown, nm: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return reverse(acc);
  } else if ((pairp(xs) && symbolp(head(xs)) && (al_bool((head(xs) === null)) === null))) {
    return xaTrCnames(tail(xs), fname, nm, cons(al_str(head(xs)), acc));
  } else {
    throw new Error(("Type error: invalid trait constraint on type parameter " + (nm + (" of " + fname))));
  }
}

/** Collects the trait-constrained type parameters of one `def` header in declaration order. */
export function xaTrHdrCparams(ps: unknown, fname: unknown, acc: unknown): unknown {
  if ((pairp(ps) === null)) {
    return reverse(acc);
  } else if (pairp(head(ps))) {
    return xaTrHdrCparams(tail(ps), fname, cons(
      cons(
        stringDowncase(al_str(head(head(ps)))),
        xaTrCnames(tail(head(ps)), fname, al_str(head(head(ps))), null)
      ),
      acc
    ));
  } else {
    return xaTrHdrCparams(tail(ps), fname, acc);
  }
}

/** Fails closed when a constraint names a trait the program never declared. */
export function xaTrChkTraits(traits: unknown, nm: unknown, fname: unknown, ctx: unknown): unknown {
  if ((traits === null)) {
    return true;
  } else if (al_truthy(xaSbHasP(("t:" + stringDowncase(head(traits))), ctx))) {
    return xaTrChkTraits(tail(traits), nm, fname, ctx);
  } else {
    throw new Error(("Type error: unknown trait " + (head(traits) + (" in constraint on type parameter " + (nm + (" of " + fname))))));
  }
}

/** Validates every constraint of one constrained generic header. */
export function xaTrChkCparams(cps: unknown, fname: unknown, ctx: unknown): unknown {
  if ((cps === null)) {
    return true;
  } else {
    const _c = xaTrChkTraits(tail(head(cps)), head(head(cps)), fname, ctx);
    return xaTrChkCparams(tail(cps), fname, ctx);
  }
}

/**
 * Bounds of one constrained type parameter with the transitive supertraits of each declared bound appended, so
 * a `(a Ord)` parameter of a generic whose trait declares `:super (Eq a)` also carries `Eq`: its body may call
 * a supertrait method on `a` directly and pass `a` on to a generic constrained by the supertrait alone.
 */
export function xaTrCloseBounds(traits: unknown, ctx: unknown): unknown {
  return xaTrCloseBoundsLoop(traits, ctx, reverse(traits));
}

/** Appends the supertrait closure of each declared bound onto the reversed bound list. */
export function xaTrCloseBoundsLoop(todo: unknown, ctx: unknown, acc: unknown): unknown {
  if ((todo === null)) {
    return reverse(acc);
  } else {
    return xaTrCloseBoundsLoop(tail(todo), ctx, xaTrPushSupers(xaTrAllSupers(stringDowncase(head(todo)), ctx), ctx, acc));
  }
}

/** Pushes one supertrait closure onto a reversed bound list, skipping the traits it already names. */
export function xaTrPushSupers(ss: unknown, ctx: unknown, acc: unknown): unknown {
  if ((ss === null)) {
    return acc;
  } else {
    return xaTrPushSupers(tail(ss), ctx, (
      al_truthy(xaTrEffMemberP(head(ss), xaTrLowList(acc, null)))
        ? acc
        : cons(xaTrTraitDisp(head(ss), ctx), acc)
    ));
  }
}

/** Closes the bounds of every constrained type parameter of one generic header under supertraits. */
export function xaTrCpsWithSupers(cps: unknown, ctx: unknown, acc: unknown): unknown {
  if ((cps === null)) {
    return reverse(acc);
  } else {
    return xaTrCpsWithSupers(tail(cps), ctx, cons(cons(head(head(cps)), xaTrCloseBounds(tail(head(cps)), ctx)), acc));
  }
}

/**
 * Records one definition as either a constrained generic template or a plain callable signature. Slot 11 keeps
 * the header's effect parameters, which `xa-parse-fn-hdr` reports apart from the type parameters of slot 10 and
 * which every specialization must re-declare for its own `!e` capability spec to parse. A method template of a
 * parameterized impl is always recorded as a template, even when the impl constrains none of its type
 * parameters, so one worklist monomorphizes constrained and unconstrained blanket impls alike.
 */
export function xaTrAddSig(f: unknown, ctx: unknown): unknown {
  const hdr = nth(1n, f);
  const hi = xaParseFnHdr(hdr, "Function error");
  const fname = nth(0n, hi);
  const alltp = nth(2n, hi);
  const eps = nth(3n, hi);
  const tpset = xaStrListToAvl(alltp, null);
  const cps0 = (pairp(hdr) ? xaTrHdrCparams(tail(hdr), fname, null) : null);
  const sig = xaSplitDefunSig(tail(tail(tail(f))));
  const ret = (al_truthy(nth(0n, sig)) ? nth(1n, sig) : null);
  if (((cps0 === null) && (xaTrBimplNameP(fname) === null))) {
    return xaAvlPut(
      ("f:" + fname),
      [nth(2n, f), (al_truthy(xaTrTyOpenP(ret, tpset)) ? null : ret), tpset, ret],
      ctx
    );
  } else {
    const _c = xaTrChkCparams(cps0, fname, ctx);
    return xaAvlPut(
      ("g:" + fname),
      [
        head(f),
        hdr,
        nth(2n, f),
        nth(0n, sig),
        nth(1n, sig),
        nth(2n, sig),
        nth(3n, sig),
        nth(4n, sig),
        xaTrCpsWithSupers(cps0, ctx, null),
        tpset,
        alltp,
        eps
      ],
      ctx
    );
  }
}

/**
 * Collects every definition signature of the expanded program before monomorphization runs, reading a definition
 * left wrapped by module flattening through its `__xa_mod_top` wrapper, and records macro and FFI import names
 * (`x:`) so no trait method can take one.
 */
export function xaTrCollectSigs(forms: unknown, ctx: unknown): unknown {
  if ((forms === null)) {
    return ctx;
  } else {
    const f0 = head(forms);
    const f = (
      (pairp(f0) &&
        al_equal(head(f0), sym("__xa_mod_top")) &&
        pairp(tail(f0)) &&
        pairp(tail(tail(f0))))
        ? nth(2n, f0)
        : f0
    );
    const hn = ((pairp(f) && symbolp(head(f))) ? stringDowncase(al_str(head(f))) : "");
    if ((al_truthy(xaStrIn(hn, "defun", "defun-local", "def", "def-")) &&
      pairp(tail(f)) &&
      pairp(tail(tail(f))))) {
      return xaTrCollectSigs(tail(forms), xaTrAddSig(f, ctx));
    } else if ((al_truthy(xaStrIn(hn, "defmacro", "extern-c")) &&
      pairp(tail(f)) &&
      symbolp(nth(1n, f)) &&
      (!(nth(1n, f) === null)))) {
      return xaTrCollectSigs(tail(forms), xaAvlPut(("x:" + stringDowncase(al_str(nth(1n, f)))), true, ctx));
    } else {
      return xaTrCollectSigs(tail(forms), ctx);
    }
  }
}

/** Lowercase names of the top-level `defmacro` forms of a program. */
export function xaTrMacroNames(forms: unknown, acc: unknown): unknown {
  if ((forms === null)) {
    return acc;
  } else if ((pairp(head(forms)) &&
    symbolp(head(head(forms))) &&
    pairp(tail(head(forms))) &&
    al_equal(stringDowncase(al_str(head(head(forms)))), "defmacro") &&
    symbolp(nth(1n, head(forms))) &&
    (!(nth(1n, head(forms)) === null)))) {
    return xaTrMacroNames(tail(forms), xaAvlPut(stringDowncase(al_str(nth(1n, head(forms)))), true, acc));
  } else {
    return xaTrMacroNames(tail(forms), acc);
  }
}

/**
 * First `(method . trait)` of the top-level `trait` forms (and of the `__xa_trait_meta` records seeded from sibling
 * interfaces) whose method name is a user macro, or nil.
 */
export function xaTrMacroHit(forms: unknown, mset: unknown): unknown {
  if ((forms === null)) {
    return null;
  } else if ((pairp(head(forms)) && symbolp(head(head(forms))) && pairp(tail(head(forms))))) {
    const f = head(forms);
    const hn = stringDowncase(al_str(head(f)));
    const hit = ((al_equal(hn, "trait") && pairp(nth(1n, f)) && symbolp(head(nth(1n, f)))) ? xaTrMacroHitMs(tail(tail(f)), stringDowncase(al_str(head(nth(1n, f)))), mset, null) : ((al_equal(hn, "__xa_trait_meta") && pairp(tail(tail(tail(tail(f))))) && stringp(nth(1n, f))) ? xaTrMacroHitMs(nth(4n, f), nth(1n, f), mset, true) : null));
    if ((hit === null)) {
      return xaTrMacroHit(tail(forms), mset);
    } else {
      return hit;
    }
  } else {
    return xaTrMacroHit(tail(forms), mset);
  }
}

/** First method of one trait's method list (source signatures, or metadata tuples when `meta`) named like a macro. */
export function xaTrMacroHitMs(ms: unknown, tlow: unknown, mset: unknown, meta: unknown): unknown {
  if ((pairp(ms) === null)) {
    return null;
  } else {
    const m = head(ms);
    const nm = ((al_truthy(meta) && pairp(m) && stringp(head(m))) ? stringDowncase(head(m)) : (((meta === null) && pairp(m) && symbolp(head(m)) && (!(head(m) === null))) ? stringDowncase(al_str(head(m))) : null));
    if ((al_truthy(nm) && al_truthy(xaSbHasP(nm, mset)))) {
      return cons(nm, tlow);
    } else {
      return xaTrMacroHitMs(tail(ms), tlow, mset, meta);
    }
  }
}

/** Rejects any top-level `trait` in `forms` or seeded `__xa_trait_meta` in `ifm` whose method name is in `mset`. */
export function xaTrChkMacroSet(forms: unknown, ifm: unknown, mset: unknown): unknown {
  if ((mset === null)) {
    return true;
  } else {
    const hit = xaTrMacroHit(((ifm === null) ? forms : xaAppendFast(forms, ifm)), mset);
    if ((hit === null)) {
      return true;
    } else {
      throw new Error(("Trait error: method " + (head(hit) + (" of trait " + (tail(hit) + (" collides with the definition of " + (head(hit) + " in this unit")))))));
    }
  }
}

/**
 * Rejects a trait method named like a user macro before user macros are expanded and stripped: the macro would
 * silently rewrite every call of the method (and, through a seeded trait, a sibling unit's method) into its
 * expansion. Runs on the forms `xa-expand-user-macros-if` receives, with the sibling interface's metadata.
 */
export function xaTrChkMacroCollide(forms: unknown, ifm: unknown): unknown {
  return xaTrChkMacroSet(forms, ifm, xaTrMacroNames(forms, null));
}

/**
 * Rejects any top-level `trait` in `forms` or seeded `__xa_trait_meta` in `ifm` whose method name is bound by an
 * unqualified top-level `(import ...)` in `unqual` (`name -> (mod . "mod/name")`).
 */
export function xaTrChkUnqualImports(forms: unknown, ifm: unknown, unqual: unknown): unknown {
  if ((unqual === null)) {
    return true;
  } else {
    const hit = xaTrMacroHit(((ifm === null) ? forms : xaAppendFast(forms, ifm)), unqual);
    if ((hit === null)) {
      return true;
    } else {
      const uhit = xaAvlGet(head(hit), unqual);
      const qn = ((uhit === null) ? head(hit) : tail(tail(uhit)));
      throw new Error(("Trait error: method " + (head(hit) + (" of trait " + (tail(hit) + (" collides with imported " + (qn + " in this unit")))))));
    }
  }
}

/**
 * Fails closed when a trait method takes the name of a definition, macro or FFI import of this unit (generated
 * struct and ADT helpers included), or a builtin, module-qualified or reserved name. A trait seeded from a
 * sibling unit's interface is checked as well: calls resolve by head name, so such a method would silently
 * capture every call of the existing function in this unit, a private `def-` helper or a builtin alike.
 */
export function xaTrChkCollisions(ks: unknown, ctx: unknown): unknown {
  if ((ks === null)) {
    return true;
  } else if (((al_len(head(ks)) > 2n) && al_equal(al_sub(head(ks), 0n, 2n), "m:"))) {
    const nm = al_sub(head(ks), 2n, al_len(head(ks)));
    const tlow = tail(xaAvlGet(head(ks), ctx));
    if (((xaTrQualNameOkP(nm) === null) ||
      al_truthy(xaTrReservedNameP(nm)) ||
      al_truthy(xaTrBuiltinNameP(xaTrBaseName(nm))))) {
      throw new Error(("Trait error: invalid method name " + (nm + (" in trait " + tlow))));
    } else if ((al_truthy(xaSbHasP(("f:" + nm), ctx)) ||
      al_truthy(xaSbHasP(("g:" + nm), ctx)) ||
      al_truthy(xaSbHasP(("x:" + nm), ctx)))) {
      throw new Error(("Trait error: method " + (nm + (" of trait " + (tlow + (" collides with the definition of " + (nm + " in this unit")))))));
    } else {
      return xaTrChkCollisions(tail(ks), ctx);
    }
  } else {
    return xaTrChkCollisions(tail(ks), ctx);
  }
}

/**
 * Splits a declared return spec into `(type . refinement-predicate)`: a two-element `(T pred)` whose predicate
 * mentions `result` or starts with a comparison or type predicate (the shapes `xa-split-ret-refinement-tp` reads as
 * refinements) yields its predicate; any other spec yields `(spec . nil)`.
 */
export function xaTrSplitRet(rawret: unknown): unknown {
  if ((pairp(rawret) &&
    al_truthy(xaProperListP(rawret)) &&
    pairp(tail(rawret)) &&
    (tail(tail(rawret)) === null) &&
    pairp(nth(1n, rawret)) &&
    symbolp(head(rawret)) &&
    (!(head(rawret) === null)) &&
    (xaStrIn(stringDowncase(al_str(head(rawret))), "values", "fn", "struct", "?", "tuple") === null) &&
    (al_truthy(xaRetMentionsResultP(nth(1n, rawret))) || al_truthy(xaRetPredHeadP(nth(1n, rawret)))))) {
    return cons(head(rawret), nth(1n, rawret));
  } else {
    return cons(rawret, null);
  }
}

/**
 * Rewrites the refinement predicate of every `(x T pred)` parameter under the parameter environment, so a trait
 * call inside an inline refinement resolves like one in the body.
 */
export function xaTrRwPrefs(ps: unknown, env: unknown, tps: unknown, ctx: unknown, st: unknown, acc: unknown): unknown {
  if ((pairp(ps) === null)) {
    return [reverse(acc), st];
  } else {
    const p = head(ps);
    if ((pairp(p) && al_truthy(xaProperListP(p)) && pairp(tail(p)) && pairp(tail(tail(p))))) {
      const r = xaTrRwExpr(nth(2n, p), env, tps, ctx, st);
      return xaTrRwPrefs(tail(ps), env, tps, ctx, nth(2n, r), cons(cons(head(p), cons(nth(1n, p), cons(nth(0n, r), tail(tail(tail(p)))))), acc));
    } else {
      return xaTrRwPrefs(tail(ps), env, tps, ctx, st, cons(p, acc));
    }
  }
}

/**
 * Rewrites the leading `requires` / `ensures` / `decreases` clauses of a definition body, an `ensures` clause seeing
 * `result` at the declared return type through `renv`; returns `(clauses remaining-body state)`.
 */
export function xaTrRwCtrs(body: unknown, env: unknown, renv: unknown, tps: unknown, ctx: unknown, st: unknown, acc: unknown): unknown {
  if ((pairp(body) &&
    pairp(head(body)) &&
    symbolp(head(head(body))) &&
    (!(head(head(body)) === null)) &&
    al_truthy(xaStrIn(stringDowncase(al_str(head(head(body)))), "requires", "ensures", "decreases")))) {
    const c = head(body);
    const r = xaTrRwArgs(tail(c), (al_equal(stringDowncase(al_str(head(c))), "ensures") ? renv : env), tps, ctx, st, null, null);
    return xaTrRwCtrs(tail(body), env, renv, tps, ctx, nth(2n, r), cons(cons(head(c), nth(0n, r)), acc));
  } else {
    return [reverse(acc), body, st];
  }
}

/**
 * Rewrites a definition's signature and body: parameter refinements, the return refinement `rpred` and the leading
 * contract clauses (both seeing `result` at the declared return type `rty`), then the body. Returns
 * `(params return-predicate body state)`.
 */
export function xaTrRwSigBody(ps: unknown, body: unknown, env: unknown, rty: unknown, rpred: unknown, tps: unknown, ctx: unknown, st: unknown): unknown {
  const pr = xaTrRwPrefs(ps, env, tps, ctx, st, null);
  const renv = xaAvlPut("result", rty, env);
  const rr = ((rpred === null) ? [null, null, nth(1n, pr)] : xaTrRwExpr(rpred, renv, tps, ctx, nth(1n, pr)));
  const cr = xaTrRwCtrs(body, env, renv, tps, ctx, nth(2n, rr), null);
  const br = xaTrRwBody(nth(1n, cr), env, tps, ctx, nth(2n, cr), null);
  return [nth(0n, pr), nth(0n, rr), xaAppendFast(nth(0n, cr), nth(0n, br)), nth(2n, br)];
}

/** Rewrites one ordinary definition under its parameter environment: inline refinements, contracts and body. */
export function xaTrRwDef(f: unknown, hi: unknown, ctx: unknown, st: unknown): unknown {
  const ps = nth(2n, f);
  const sig = xaSplitDefunSig(tail(tail(tail(f))));
  const spl = (al_truthy(nth(0n, sig)) ? xaTrSplitRet(nth(1n, sig)) : cons(null, null));
  const r = xaTrRwSigBody(ps, nth(4n, sig), xaTrParamsEnv(ps, null), head(spl), tail(spl), xaStrListToAvl(nth(2n, hi), null), ctx, st);
  const ret = ((tail(spl) === null) ? nth(1n, sig) : [head(spl), nth(1n, r)]);
  const tail_2 = (al_truthy(nth(2n, sig)) ? cons(nth(3n, sig), nth(2n, r)) : nth(2n, r));
  const full = (al_truthy(nth(0n, sig)) ? cons(sym("->"), cons(ret, tail_2)) : tail_2);
  return [cons(head(f), cons(nth(1n, f), cons(nth(0n, r), full))), nth(3n, r)];
}

/**
 * Builds one monomorphized instance of a constrained generic, rewriting its body at the bound types. The
 * specialized header keeps the unconstrained type parameters and every effect parameter of the template, so a
 * `!e` capability spec carried over from the template still names a declared effect variable. The body is
 * walked with the concrete substitution in `tps`, so its local `let`, `lambda`, `bind` and `__xa_uniq`
 * annotations are instantiated as well as its header. An instance of a parameterized impl's method template
 * carries its own complete substitution, which binds every type parameter of the template and leaves none
 * abstract in the generated helper.
 */
export function xaTrMakeSpec(it: unknown, ctx: unknown, st: unknown): unknown {
  const fnlow = nth(0n, it);
  const g = tail(xaAvlGet(("g:" + fnlow), ctx));
  const cps = nth(8n, g);
  const benv = xaNthSafe(4n, it);
  const tyenv = ((benv === null) ? xaTrBindCps(cps, nth(2n, it), null) : benv);
  const rest = ((benv === null) ? xaTrFreeTps(nth(10n, g), cps, null) : null);
  const hps = xaAppendFast(xaTrSyms(rest, null), xaTrEffSyms(nth(11n, g), null));
  const nps = xaTrSubstParams(nth(2n, g), tyenv, null);
  const nhdr = ((hps === null) ? stringToSymbol(nth(1n, it)) : cons(stringToSymbol(nth(1n, it)), hps));
  const spl = (al_truthy(nth(3n, g)) ? xaTrSplitRet(nth(4n, g)) : cons(null, null));
  const rty = xaTrSubstEnv(head(spl), tyenv);
  const r = xaTrRwSigBody(nps, nth(7n, g), xaTrParamsEnv(nps, null), rty, tail(spl), xaAvlPut(" ?sub", tyenv, xaStrListToAvl(rest, null)), ctx, [nth(0n, st), nth(1n, st), nth(3n, it)]);
  const ret = ((tail(spl) === null) ? rty : [rty, nth(1n, r)]);
  const tail_2 = (al_truthy(nth(5n, g)) ? cons(nth(6n, g), nth(2n, r)) : nth(2n, r));
  const full = (al_truthy(nth(3n, g)) ? cons(sym("->"), cons(ret, tail_2)) : tail_2);
  const st2 = nth(3n, r);
  return cons(
    cons(nth(0n, g), cons(nhdr, cons(nth(0n, r), full))),
    [nth(0n, st2), nth(1n, st2), nth(2n, st)]
  );
}

/** Lowercase trait bounds of one type parameter of a template, or `t` when the template leaves it unconstrained. */
export function xaTrBoundsOf(nm: unknown, cps: unknown): unknown {
  if ((cps === null)) {
    return true;
  } else if (al_equal(nm, head(head(cps)))) {
    return xaTrLowList(tail(head(cps)), null);
  } else {
    return xaTrBoundsOf(nm, tail(cps));
  }
}

/** Lowercases every name of a list. */
export function xaTrLowList(xs: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return reverse(acc);
  } else {
    return xaTrLowList(tail(xs), cons(stringDowncase(head(xs)), acc));
  }
}

/** Maps every type parameter of a template to its bounds for the abstract-mode rewriter. */
export function xaTrAbsTps(alltp: unknown, cps: unknown, acc: unknown): unknown {
  if ((alltp === null)) {
    return acc;
  } else {
    return xaTrAbsTps(tail(alltp), cps, xaAvlPut(head(alltp), xaTrBoundsOf(head(alltp), cps), acc));
  }
}

/**
 * Builds the abstract check copy `<fn>__xat__chk` of a constrained generic template: the template with its type
 * variables kept abstract (constraints dropped) and its body rewritten in abstract mode, where a trait call on a
 * type variable must be covered by that variable's bounds and becomes a typed stub, and a constrained generic
 * call checks its constraints and calls the callee's own check copy. Emitted as a private definition, the copy
 * is typechecked and capability-checked like any dead code, so a template is checked even when nothing calls
 * it, while the tree shaker drops the copy from the binary; nothing ever calls it.
 */
export function xaTrMakeChk(fnlow: unknown, ctx: unknown, st: unknown): unknown {
  const g = tail(xaAvlGet(("g:" + fnlow), ctx));
  const alltp = nth(10n, g);
  const tps = xaAvlPut(" ?abs", true, xaTrAbsTps(alltp, nth(8n, g), null));
  const hps = xaAppendFast(xaTrSyms(alltp, null), xaTrEffSyms(nth(11n, g), null));
  const nhdr = cons(stringToSymbol(xaTrChkName(fnlow)), hps);
  const spl = (al_truthy(nth(3n, g)) ? xaTrSplitRet(nth(4n, g)) : cons(null, null));
  const r = xaTrRwSigBody(nth(2n, g), nth(7n, g), xaTrParamsEnv(nth(2n, g), null), head(spl), tail(spl), tps, ctx, st);
  const ret = ((tail(spl) === null) ? nth(4n, g) : [head(spl), nth(1n, r)]);
  const tail_2 = (al_truthy(nth(5n, g)) ? cons(nth(6n, g), nth(2n, r)) : nth(2n, r));
  const full = (al_truthy(nth(3n, g)) ? cons(sym("->"), cons(ret, tail_2)) : tail_2);
  return [cons(sym("defun-local"), cons(nhdr, cons(nth(0n, r), full))), nth(3n, r)];
}

/** Drains the specialization worklist, emitting each instance and queueing the ones it reaches. */
export function xaTrDrain(st: unknown, ctx: unknown, acc: unknown): unknown {
  if ((nth(1n, st) === null)) {
    return cons(reverse(acc), st);
  } else {
    const it = head(nth(1n, st));
    const r = xaTrMakeSpec(it, ctx, [nth(0n, st), tail(nth(1n, st)), nth(2n, st)]);
    return xaTrDrain(tail(r), ctx, cons(head(r), acc));
  }
}

/**
 * Walks the top level, replacing each constrained generic template by its abstract check copy and rewriting
 * every other definition and expression; a form left wrapped by module flattening is rewritten inside its
 * `__xa_mod_top` wrapper the same way.
 */
export function xaTrRwTop(forms: unknown, ctx: unknown, st: unknown, acc: unknown): unknown {
  if ((forms === null)) {
    return [reverse(acc), st];
  } else {
    const f = head(forms);
    if ((pairp(f) && symbolp(head(f)) && pairp(tail(f)))) {
      const hn = stringDowncase(al_str(head(f)));
      if ((al_truthy(xaStrIn(hn, "defun", "defun-local", "def", "def-")) && pairp(tail(tail(f))))) {
        const hi = xaParseFnHdr(nth(1n, f), "Function error");
        const r = (
          al_truthy(xaSbHasP(("g:" + nth(0n, hi)), ctx))
            ? xaTrMakeChk(nth(0n, hi), ctx, st)
            : xaTrRwDef(f, hi, ctx, st)
        );
        return xaTrRwTop(tail(forms), ctx, nth(1n, r), cons(nth(0n, r), acc));
      } else if (al_truthy(xaStrIn(
        hn,
        "export",
        "extern-c",
        "export-c",
        "defmacro",
        "__xa_mod_priv_meta",
        "__xa_type_meta",
        "__xa_struct_meta",
        "__xa_data_meta"
      ))) {
        return xaTrRwTop(tail(forms), ctx, st, cons(f, acc));
      } else if ((al_equal(hn, "__xa_mod_top") && pairp(tail(tail(f))))) {
        const r = xaTrRwTop1([nth(2n, f)], ctx, st);
        return xaTrRwTop(tail(forms), ctx, nth(1n, r), cons([sym("__xa_mod_top"), nth(1n, f), head(nth(0n, r))], acc));
      } else {
        const r = xaTrRwExpr(f, null, null, ctx, st);
        return xaTrRwTop(tail(forms), ctx, nth(2n, r), cons(nth(0n, r), acc));
      }
    } else {
      return xaTrRwTop(tail(forms), ctx, st, cons(f, acc));
    }
  }
}

/** Indirection keeping `xa-tr-rw-top` free of non-tail direct self-recursion. */
export function xaTrRwTop1(forms: unknown, ctx: unknown, st: unknown): unknown {
  return xaTrRwTop(forms, ctx, st, null);
}

/** Start index of the last `__xat_` marker of a generated name: the split point between `<fn>` and its suffix. */
export function xaTrLastXat(s: unknown, i: unknown, best: unknown): unknown {
  const j = stringFind(s, "__xat_", i);
  if ((j < 0n)) {
    return best;
  } else {
    return xaTrLastXat(s, (j + 1n), j);
  }
}

/**
 * Lowercase names of the module-qualified definitions the trait passes generated (the specializations and check
 * copy of a module's constrained generic): exactly the `__xat_` names containing `/`, since user code can bind
 * no `__xat_` name and an impl helper name never contains `/`.
 */
export function xaTrGenQualNames(forms: unknown, acc: unknown): unknown {
  if ((forms === null)) {
    return acc;
  } else {
    const f = head(forms);
    const nm = (
      (pairp(f) &&
        symbolp(head(f)) &&
        pairp(tail(f)) &&
        al_truthy(xaStrIn(stringDowncase(al_str(head(f))), "defun", "defun-local", "def", "def-")))
        ? xaTrDefName(f)
        : null
    );
    return xaTrGenQualNames(tail(forms), (
      (al_truthy(nm) && al_truthy(xaTrReservedNameP(nm)) && (stringFind(nm, "/", 0n) >= 0n))
        ? cons(nm, acc)
        : acc
    ));
  }
}

/** Grants one module authorization slot per generated module-qualified name. */
export function xaTrAuthCounts(names: unknown, ac: unknown): unknown {
  if ((names === null)) {
    return ac;
  } else {
    return xaTrAuthCounts(tail(names), xaModAcInc(("fn:" + head(names)), ac));
  }
}

/**
 * Gives each generated module-qualified name the privacy of its template: a specialization or check copy of a
 * module-private generic stays private to that module.
 */
export function xaTrAuthPriv(names: unknown, pm: unknown): unknown {
  if ((names === null)) {
    return pm;
  } else {
    const nm = head(names);
    const tm = xaAvlGet(al_sub(nm, 0n, xaTrLastXat(nm, 0n, 0n)), pm);
    return xaTrAuthPriv(tail(names), ((tm === null) ? pm : xaAvlPut(nm, tail(tm), pm)));
  }
}

/**
 * Carries the owning module of every impl helper Pass A lowered into the module privacy map, under the
 * `__xat_own:<helper>` keys the enforcement pass reads. A key of that shape names no symbol a program can
 * reference, so it extends the map without changing what it says about any name.
 */
export function xaTrOwnPrivs(owners: unknown, pm: unknown): unknown {
  if ((owners === null)) {
    return pm;
  } else {
    return xaTrOwnPrivs(tail(owners), xaAvlPut(("__xat_own:" + head(head(owners))), tail(head(owners)), pm));
  }
}

/**
 * Rewrites the first module privacy record with the generated names authorized and every module impl helper's
 * owning module recorded.
 */
export function xaTrAuthModLoop(forms: unknown, names: unknown, owners: unknown, done: unknown, acc: unknown): unknown {
  if ((forms === null)) {
    return reverse(acc);
  } else {
    const f = head(forms);
    if (((done === null) && pairp(f) && al_equal(head(f), sym("__xa_mod_priv_meta")) && pairp(tail(f)))) {
      return xaTrAuthModLoop(tail(forms), names, owners, true, cons(
        [
          sym("__xa_mod_priv_meta"),
          xaTrAuthPriv(names, xaTrOwnPrivs(owners, nth(1n, f))),
          xaTrAuthCounts(names, xaNthSafe(2n, f))
        ],
        acc
      ));
    } else {
      return xaTrAuthModLoop(tail(forms), names, owners, done, cons(f, acc));
    }
  }
}

/**
 * Module flattening authorizes every `mod/name` definition it emits, and the enforcement pass rejects any other
 * one as forged. A constrained generic declared inside a `(module ...)` is specialized under its qualified
 * name, so the generated names are authorized here, keeping each owned by its module for privacy; the impl
 * helpers of a module's `(impl ...)` keep that module's privacy through their recorded owner, and `extra`
 * carries the same record for the helpers a module's parameterized impl was monomorphized into.
 */
export function xaTrAuthMod(forms: unknown, ctx: unknown, extra: unknown): unknown {
  const names = xaTrGenQualNames(forms, null);
  const owners = xaAppendFast(xaTrOwnKs(xaAvlKeysStk([ctx], null), ctx, null), extra);
  if (((names === null) && (owners === null))) {
    return forms;
  } else {
    return xaTrAuthModLoop(forms, names, owners, null, null);
  }
}

/**
 * The owning module of every specialization Pass B built from a module's parameterized impl, read back from
 * the `so:` keys of the worklist state. Such a helper is named only when its instance is queued, so its owner
 * is carried through the worklist rather than through the trait table.
 */
export function xaTrSpecOwnerKs(ks: unknown, seen: unknown, acc: unknown): unknown {
  if ((ks === null)) {
    return reverse(acc);
  } else {
    const k = head(ks);
    return xaTrSpecOwnerKs(tail(ks), seen, (
      ((al_len(k) > 3n) && al_equal(al_sub(k, 0n, 3n), "so:"))
        ? cons(cons(al_sub(k, 3n, al_len(k)), tail(xaAvlGet(k, seen))), acc)
        : acc
    ));
  }
}

/**
 * The impl helpers a module's impl lowered to, each paired with the module that wrote it, read back from the
 * `io:` keys of the trait table.
 */
export function xaTrOwnKs(ks: unknown, ctx: unknown, acc: unknown): unknown {
  if ((ks === null)) {
    return reverse(acc);
  } else {
    const k = head(ks);
    return xaTrOwnKs(tail(ks), ctx, (
      ((al_len(k) > 3n) && al_equal(al_sub(k, 0n, 3n), "io:"))
        ? cons(cons(al_sub(k, 3n, al_len(k)), tail(xaAvlGet(k, ctx))), acc)
        : acc
    ));
  }
}

/**
 * Pass B entry point: rejects trait methods that would capture an existing name, then direct dispatch, one
 * abstract check copy per template, and every reachable monomorphized instance, appended in order.
 */
export function xaTrPassB(forms: unknown, ctx0: unknown): unknown {
  const ctx = xaTrCollectSigs(forms, xaTrCollectDmetas(forms, ctx0));
  const _col = xaTrChkCollisions(xaAvlKeysStk([ctx], null), ctx);
  const r = xaTrRwTop(forms, ctx, [null, null, 0n], null);
  const d = xaTrDrain(nth(1n, r), ctx, null);
  const seen = nth(0n, tail(d));
  return xaTrAuthMod(xaAppendFast(nth(0n, r), head(d)), ctx, xaTrSpecOwnerKs(xaAvlKeysStk([seen], null), seen, null));
}

/** Seeds the macro table with a sibling module's `__xa_struct_meta` declaration for separate `.xao` compilation. */
export function xaMacSeedStructMeta(f: unknown, stbl: unknown): unknown {
  const nstr = nth(1n, f);
  const nf = nth(2n, f);
  const ftypes = (pairp(tail(tail(tail(f)))) ? nth(3n, f) : null);
  const ntparams = ((pairp(tail(tail(tail(tail(f))))) && numberp(nth(4n, f))) ? nth(4n, f) : 0n);
  const tparams = (pairp(tail(tail(tail(tail(tail(tail(f))))))) ? nth(6n, f) : null);
  const isf64raw = (al_equal(ntparams, 0n) ? xaTypAllF64FieldsP(ftypes) : null);
  const isi64raw = (al_truthy(isf64raw) ? null : (al_equal(ntparams, 0n) ? xaTypAllI64FieldsP(ftypes) : null));
  const rk = (al_truthy(isf64raw) ? sym("f64") : (al_truthy(isi64raw) ? sym("i64") : null));
  const st1 = xaAvlPut(("__typ_decl:" + nstr), [null, ntparams, tparams], stbl);
  const st2 = ((rk === null) ? st1 : xaAvlPut(("__struct_raw:" + nstr), rk, st1));
  return xaAvlPut(nstr, cons(stringToSymbol(("__struct_" + nstr)), nf), st2);
}

/**
 * Seeds the macro table with a sibling module's `__xa_data_meta` ADT tags and variants for separate `.xao` compilation,
 * failing closed when a different type already owns the same tag base (two units must never share a discriminant range).
 */
export function xaMacSeedDataMeta(f: unknown, stbl: unknown): unknown {
  const tname = nth(1n, f);
  const base = nth(2n, f);
  const owner = xaAvlGet(("__data_base:" + al_str(base)), stbl);
  const _bchk = (
    ((owner === null) || al_equal(tail(owner), tname))
      ? true
      : (() => { throw new Error(("Data error: ADT tag base " + (al_str(base) + (" is shared by " + (tail(owner) + (" and " + tname)))))); })()
  );
  const vmeta = nth(3n, f);
  const ntparams = ((pairp(tail(tail(tail(tail(f))))) && numberp(nth(4n, f))) ? nth(4n, f) : 0n);
  const tparams = (pairp(tail(tail(tail(tail(tail(f)))))) ? nth(5n, f) : null);
  const rawvars = (pairp(tail(tail(tail(tail(tail(tail(f))))))) ? nth(6n, f) : null);
  const __th_1 = stbl;
  const __th_2 = xaAvlPut(("__data_base:" + al_str(base)), tname, __th_1);
  const __th_3 = xaAvlPut(("__data_type:" + tname), [tname, base, vmeta, ntparams, tparams, rawvars], __th_2);
  const __th_4 = xaAvlPut(("__typ_decl:" + tname), [true, ntparams, tparams], __th_3);
  return xaMacDataPutVars(vmeta, tname, base, vmeta, __th_4);
}

/** Extracts the generic type-parameter list from either `__xa_struct_meta` or `__xa_data_meta`. */
export function xaMacMetaTparams(f: unknown): unknown {
  if (al_equal(head(f), sym("__xa_struct_meta"))) {
    if (pairp(tail(tail(tail(tail(tail(tail(f)))))))) {
      return nth(6n, f);
    } else {
      return null;
    }
  } else if (pairp(tail(tail(tail(tail(tail(f))))))) {
    return nth(5n, f);
  } else {
    return null;
  }
}

/** Checks whether a qualified name `mod/base` belongs to a sibling module in `seed-mods` that does NOT export `base`. */
export function xaMacSeedIsPrivP(nm: unknown, seedMods: unknown): unknown {
  if ((seedMods === null)) {
    return null;
  } else {
    const sl = xaModLastSlash(nm, 0n, -1n);
    if ((sl <= 0n)) {
      return null;
    } else {
      const mhit = xaAvlGet(al_sub(nm, 0n, sl), seedMods);
      if ((mhit === null)) {
        return null;
      } else {
        return al_bool((xaSbHasP(al_sub(nm, (sl + 1n), al_len(nm)), nth(0n, tail(mhit))) === null));
      }
    }
  }
}

/** Filters a sibling `__xa_data_meta` variant list to exclude module-private variants before registering `__data_var:` pattern heads. */
export function xaMacSeedPubVmeta(vmeta: unknown, seedMods: unknown, acc: unknown): unknown {
  if ((vmeta === null)) {
    return reverse(acc);
  } else {
    const ent = head(vmeta);
    const vname = stringDowncase(head(ent));
    return xaMacSeedPubVmeta(tail(vmeta), seedMods, (al_truthy(xaMacSeedIsPrivP(vname, seedMods)) ? acc : cons(ent, acc)));
  }
}

/**
 * Registers a sibling `__xa_data_meta` into `stbl` while omitting module-private variants from pattern matching,
 * failing closed when a different type already owns the same tag base.
 */
export function xaMacSeedDataMetaVis(f: unknown, seedMods: unknown, stbl: unknown): unknown {
  const tname = stringDowncase(nth(1n, f));
  const base = nth(2n, f);
  const owner = xaAvlGet(("__data_base:" + al_str(base)), stbl);
  const _bchk = (
    ((owner === null) || al_equal(tail(owner), tname))
      ? true
      : (() => { throw new Error(("Data error: ADT tag base " + (al_str(base) + (" is shared by " + (tail(owner) + (" and " + tname)))))); })()
  );
  const vmeta = nth(3n, f);
  const ntparams = ((pairp(tail(tail(tail(tail(f))))) && numberp(nth(4n, f))) ? nth(4n, f) : 0n);
  const tparams = (pairp(tail(tail(tail(tail(tail(f)))))) ? nth(5n, f) : null);
  const rawvars = (pairp(tail(tail(tail(tail(tail(tail(f))))))) ? nth(6n, f) : null);
  const pubVmeta = ((seedMods === null) ? vmeta : xaMacSeedPubVmeta(vmeta, seedMods, null));
  const s0 = xaAvlPut(
    ("__data_base:" + al_str(base)),
    tname,
    xaAvlPut(
      ("__data_type:" + tname),
      [tname, base, vmeta, ntparams, tparams, rawvars],
      xaAvlPut(("__typ_decl:" + tname), [true, ntparams, tparams], stbl)
    )
  );
  return xaMacDataPutVars(pubVmeta, tname, base, vmeta, s0);
}

/** Tail-recursive worker for `xa-mac-seed-metas` respecting sibling module export privacy from `seed-mods`. */
export function xaMacSeedMetasLoop(ms: unknown, seedMods: unknown, stbl: unknown, alltp: unknown): unknown {
  if ((ms === null)) {
    return xaAvlPut("__all_tparams", alltp, stbl);
  } else {
    const f = head(ms);
    if ((pairp(f) && al_equal(head(f), sym("__xa_struct_meta")))) {
      const nm = stringDowncase(nth(1n, f));
      const s1 = (
        al_truthy(xaMacSeedIsPrivP(nm, seedMods))
          ? xaAvlPut(
            ("__typ_decl:" + nm),
            [
              true,
              ((pairp(tail(tail(tail(tail(f))))) && numberp(nth(4n, f))) ? nth(4n, f) : 0n),
              xaMacMetaTparams(f)
            ],
            stbl
          )
          : xaMacSeedStructMeta(f, stbl)
      );
      return xaMacSeedMetasLoop(tail(ms), seedMods, s1, xaStrListToAvl(xaMacMetaTparams(f), alltp));
    } else if ((pairp(f) && al_equal(head(f), sym("__xa_data_meta")))) {
      return xaMacSeedMetasLoop(tail(ms), seedMods, xaMacSeedDataMetaVis(f, seedMods, stbl), xaStrListToAvl(xaMacMetaTparams(f), alltp));
    } else if ((pairp(f) && al_equal(head(f), sym("__xa_data_base")))) {
      return xaMacSeedMetasLoop(tail(ms), seedMods, xaAvlPut(("__data_base_pin:" + stringDowncase(nth(1n, f))), nth(2n, f), stbl), alltp);
    } else {
      return xaMacSeedMetasLoop(tail(ms), seedMods, stbl, alltp);
    }
  }
}

/**
 * Populates an initial macro table and `__all_tparams` set from cross-module interface metadata forms. A linker
 * `(__xa_data_base "name" base)` pin records the whole-program tag base the unit's own `data name` must take.
 */
export function xaMacSeedMetas(ms: unknown, stbl: unknown, alltp: unknown): unknown {
  return xaMacSeedMetasLoop(ms, xaModIfmMods(ms, null), stbl, alltp);
}

/**
 * Runs macro expansion seeded with sibling-module `__xa_struct_meta`/`__xa_data_meta`/`__xa_type_meta` interfaces for
 * incremental `.xao` builds.
 */
export function xaExpandMacrosSeeded(forms0: unknown, ifm: unknown): unknown {
  if ((ifm === null)) {
    return xaExpandMacros(forms0);
  } else if (((xaMacTopNeedsP(forms0) === null) &&
    (xaTaHasAliasP(forms0, ifm) === null) &&
    (xaTrNeedsP(forms0) === null) &&
    (xaTrIfmNeedsP(ifm) === null))) {
    return forms0;
  } else {
    const _pre = xaModChkPrivsPre(forms0);
    const need = al_or(xaTrNeedsP(forms0), () => xaTrIfmNeedsP(ifm));
    const pa = (al_truthy(need) ? xaTrPassA(forms0, xaTrSeedCtx(ifm, null)) : null);
    const forms = xaExpandTypeAliasesIf((al_truthy(need) ? head(pa) : forms0), ifm);
    const seed = xaMacSeedMetas(ifm, null, null);
    const alltp = (() => {
      const h = xaAvlGet("__all_tparams", seed);
      if ((h === null)) {
        return null;
      } else {
        return tail(h);
      }
    })();
    const st1 = xaMacCollectHdrs(forms, seed, alltp);
    const stbl = xaMacCollectBodies(forms, st1);
    const res0 = xaMacExpandTopLoop(forms, stbl, cons(1n, xaMacUsedNames(forms, null)), null);
    return xaModEnforcePrivsOpts((al_truthy(need) ? xaTrPassB(res0, tail(pa)) : res0), null);
  }
}

/**
 * Reserved stdlib names: a program may define xa-std-* only when it carries the
 * complete genuine stdlib itself (the compiler compiling its own sources).
 * Predicate testing whether a symbol name starts with the reserved `xa-std-` embedded-stdlib prefix.
 */
export function xaPrepStdNameP(s: unknown): unknown {
  const low = stringDowncase(s);
  return (al_bool((al_len(low) >= 7n)) && al_equal(al_sub(low, 0n, 7n), "xa-std-"));
}

/**
 * Private embedded-stdlib entry points that library code (`lib/result.aln`) calls directly so a user override of the
 * public name (`pvec-len`, `pvec-ref`, `try-parse-lisp`) cannot hijack it; any reference embeds the stdlib.
 */
export function xaStdTwinNameP(nm: unknown): unknown {
  return (
    al_equal(nm, "xa-pvec-ok-p") ||
    (
      al_equal(nm, "xa-pvec-len") ||
      (al_equal(nm, "xa-pvec-ref") || al_equal(nm, "xa-std-parse-lisp-try"))
    )
  );
}

/**
 * Collects (as an AVL set) the lowercase names the embedded stdlib defines that are neither public API (users may
 * override `pvec-len`, `get-or`, ...) nor `xa-std-*` (guarded by the complete-stdlib rule): every private `xa-pvec-*`.
 */
export function xaPrepStdPrivateNames(std: unknown, acc: unknown): unknown {
  if ((std === null)) {
    return acc;
  } else {
    const f = head(std);
    if ((pairp(f) &&
      symbolp(head(f)) &&
      pairp(tail(f)) &&
      symbolp(nth(1n, f)) &&
      al_truthy(xaPrepDefHeadP(stringDowncase(al_str(head(f))))))) {
      const nm = stringDowncase(al_str(nth(1n, f)));
      return xaPrepStdPrivateNames(tail(std), (
        (al_truthy(xaPubStdNameP(nm)) || al_truthy(xaPrepStdNameP(nm)))
          ? acc
          : xaAvlPut(nm, true, acc)
      ));
    } else {
      return xaPrepStdPrivateNames(tail(std), acc);
    }
  }
}

/**
 * Returns the first user top-level definition whose name is a private embedded-stdlib helper (which would replace
 * it for every stdlib caller, e.g. `xa-pvec-empty-node` hijacking `pvec-empty`), or nil.
 */
export function xaPrepFirstPrivateDef(forms: unknown, priv: unknown): unknown {
  if ((forms === null)) {
    return null;
  } else {
    const f0 = head(forms);
    const f = (
      (pairp(f0) && al_equal(head(f0), sym("__xa_mod_top")) && pairp(tail(tail(f0))))
        ? nth(2n, f0)
        : f0
    );
    const nm = ((pairp(f) && symbolp(head(f)) && pairp(tail(f))) ? xaDefHdrName(nth(1n, f)) : null);
    if (((!(nm === null)) &&
      al_truthy(xaPrepDefHeadP(stringDowncase(al_str(head(f))))) &&
      (!(xaSbHasP(stringDowncase(al_str(nm)), priv) === null)))) {
      return al_str(nm);
    } else {
      return xaPrepFirstPrivateDef(tail(forms), priv);
    }
  }
}

/** Recognizes top-level value/function definition heads (`defun`, `defun-local`, `def`, `def-`, `defvar`). */
export function xaPrepDefHeadP(hn: unknown): unknown {
  return (
    al_equal(hn, "defun") ||
    (
      al_equal(hn, "defun-local") ||
      (al_equal(hn, "def") || (al_equal(hn, "def-") || al_equal(hn, "defvar")))
    )
  );
}

/** Collects all `xa-std-*` definitions written by user code into an AVL set for complete-stdlib verification. */
export function xaPrepUserStdDefs(forms: unknown, acc: unknown): unknown {
  if ((forms === null)) {
    return acc;
  } else {
    const f0 = head(forms);
    const f = (
      (pairp(f0) && al_equal(head(f0), sym("__xa_mod_top")) && pairp(tail(tail(f0))))
        ? nth(2n, f0)
        : f0
    );
    if ((pairp(f) && symbolp(head(f)))) {
      if ((al_truthy(xaPrepDefHeadP(stringDowncase(al_str(head(f))))) &&
        pairp(tail(f)) &&
        (!(xaDefHdrName(nth(1n, f)) === null)) &&
        al_truthy(xaPrepStdNameP(al_str(xaDefHdrName(nth(1n, f))))))) {
        return xaPrepUserStdDefs(tail(forms), xaAvlPut(stringDowncase(al_str(xaDefHdrName(nth(1n, f)))), true, acc));
      } else {
        return xaPrepUserStdDefs(tail(forms), acc);
      }
    } else {
      return xaPrepUserStdDefs(tail(forms), acc);
    }
  }
}

/** Returns the first embedded-stdlib `xa-std-*` function missing from user code, or nil if the full stdlib is present. */
export function xaPrepStdMissing(std: unknown, defs: unknown): unknown {
  if ((std === null)) {
    return null;
  } else {
    const f = head(std);
    if ((pairp(f) && symbolp(nth(1n, f)) && al_truthy(xaPrepStdNameP(al_str(nth(1n, f)))))) {
      if ((xaSbHasP(stringDowncase(al_str(nth(1n, f))), defs) === null)) {
        return al_str(nth(1n, f));
      } else {
        return xaPrepStdMissing(tail(std), defs);
      }
    } else {
      return xaPrepStdMissing(tail(std), defs);
    }
  }
}

/** Finds the first user-defined `xa-std-*` symbol name to report in reserved-name diagnostics. */
export function xaPrepFirstStdDef(forms: unknown): unknown {
  if ((forms === null)) {
    return "xa-std-";
  } else {
    const f0 = head(forms);
    const f = (
      (pairp(f0) && al_equal(head(f0), sym("__xa_mod_top")) && pairp(tail(tail(f0))))
        ? nth(2n, f0)
        : f0
    );
    const nm = ((pairp(f) && symbolp(head(f)) && pairp(tail(f))) ? xaDefHdrName(nth(1n, f)) : null);
    if (((!(nm === null)) &&
      al_truthy(xaPrepDefHeadP(stringDowncase(al_str(head(f))))) &&
      al_truthy(xaPrepStdNameP(al_str(nm))))) {
      return al_str(nm);
    } else {
      return xaPrepFirstStdDef(tail(forms));
    }
  }
}

/**
 * User programs may redefine builtin names (reverse, get, str, ...), including via generic headers
 * `(def (name tv...) ...)`. The embedded stdlib is compiled in the same namespace, so its calls to such
 * builtins are respelled __xa_b_<name> (always the real builtin) before it is parsed.
 * Collects builtin names redefined by user code so embedded-stdlib calls to them can be respelled `__xa_b_<name>`.
 */
export function xaPrepShadowNames(forms: unknown, acc: unknown): unknown {
  if ((forms === null)) {
    return acc;
  } else {
    const f0 = head(forms);
    const f = (
      (pairp(f0) && al_equal(head(f0), sym("__xa_mod_top")) && pairp(tail(tail(f0))))
        ? nth(2n, f0)
        : f0
    );
    const nm = ((pairp(f) && symbolp(head(f)) && pairp(tail(f))) ? xaDefHdrName(nth(1n, f)) : null);
    if (((!(nm === null)) &&
      al_truthy(xaPrepDefHeadP(stringDowncase(al_str(head(f))))) &&
      (al_bool((xaBuiltinInfo(stringDowncase(al_str(nm))) === null)) === null))) {
      return xaPrepShadowNames(tail(forms), cons(stringDowncase(al_str(nm)), acc));
    } else {
      return xaPrepShadowNames(tail(forms), acc);
    }
  }
}

/** Tests whether the byte following a candidate builtin name in stdlib source text is a Lisp token delimiter. */
export function xaPrepDelimP(txt: unknown, e: unknown): unknown {
  if ((e >= al_len(txt))) {
    return true;
  } else {
    const c = al_at(txt, e);
    return (al_equal(c, 32n) || (al_equal(c, 10n) || (al_equal(c, 41n) || al_equal(c, 9n))));
  }
}

/** Rewrites all call-position occurrences of `(<builtin>` in embedded-stdlib source text to `(__xa_b_<builtin>`. */
export function xaPrepRenameLoop(txt: unknown, pat: unknown, pos: unknown, acc: unknown): unknown {
  const p = stringFind(txt, pat, pos);
  if ((p < 0n)) {
    return xaJoinRev(cons(al_sub(txt, pos, al_len(txt)), acc));
  } else {
    const e = (p + al_len(pat));
    if (al_truthy(xaPrepDelimP(txt, e))) {
      return xaPrepRenameLoop(txt, pat, e, cons(("(__xa_b_" + al_sub(pat, 1n, al_len(pat))), cons(al_sub(txt, pos, p), acc)));
    } else {
      return xaPrepRenameLoop(txt, pat, e, cons(al_sub(txt, pos, e), acc));
    }
  }
}

/** Applies `__xa_b_` call-site renaming across embedded-stdlib source text for every user-shadowed builtin. */
export function xaPrepRenameAll(txt: unknown, names: unknown): unknown {
  if ((names === null)) {
    return txt;
  } else {
    return xaPrepRenameAll(xaPrepRenameLoop(txt, ("(" + head(names)), 0n, null), tail(names));
  }
}

/**
 * Embedded-stdlib call sites (and value refs like (apply vec ...)) that a user definition would otherwise
 * hijack are spelled __xa_b_<builtin>; they always resolve to the real builtin, never a user def.
 */
export function xaBiAliasP(hname: unknown): unknown {
  return (
    al_bool((al_len(hname) > 7n)) &&
    (
      al_bool((al_at(hname, 0n) === 95n)) &&
      (al_bool((al_at(hname, 1n) === 95n)) && al_equal(al_sub(hname, 0n, 7n), "__xa_b_"))
    )
  );
}

/** Strips the internal `__xa_b_` builtin-alias prefix when present to recover the canonical builtin name. */
export function xaBiName(hname: unknown): unknown {
  if (al_truthy(xaBiAliasP(hname))) {
    return al_sub(hname, 7n, al_len(hname));
  } else {
    return hname;
  }
}

/**
 * True when `nm` is bound by a top-level `(extern-c ...)` of this module (` ?extern_c:<name>` in the struct table
 * `st`). Lowering resolves such a name before any builtin of the same name (xa-air-l-plan-call-opts), as a call and
 * as a value, so every effect, capability and purity check must read it as a foreign function (`!ffi`), never as the
 * builtin it shadows. A `__xa_b_` alias is never an `extern-c` name, so it keeps the builtin, exactly as in lowering.
 */
export function xaExternCP(nm: unknown, st: unknown): unknown {
  return (
    (!(st === null))
      ? (al_truthy(xaSbHasP(" ?has_extern_c", st)) ? xaSbHasP((" ?extern_c:" + nm), st) : null)
      : null
  );
}

/** Literal substring replacement loop used to rewrite `(apply vec ` to `(apply __xa_b_vec ` in embedded stdlib text. */
export function xaPrepRenameSubLoop(txt: unknown, pat: unknown, rep: unknown, pos: unknown, acc: unknown): unknown {
  const p = stringFind(txt, pat, pos);
  if ((p < 0n)) {
    return xaJoinRev(cons(al_sub(txt, pos, al_len(txt)), acc));
  } else {
    const e = (p + al_len(pat));
    return xaPrepRenameSubLoop(txt, pat, rep, e, cons(rep, cons(al_sub(txt, pos, p), acc)));
  }
}

/** Returns parsed embedded-stdlib forms, reparsing with `__xa_b_` aliases only when user code shadows a builtin. */
export function xaPrepStdForms(expanded: unknown): unknown {
  const names = xaPrepShadowNames(expanded, null);
  const std0 = (
    (names === null)
      ? xaStdEmbeddedForms()
      : (() => {
        const txt0 = xaStdEmbeddedText();
        const txt1 = (
          al_truthy(xaStrInListP("vec", names))
            ? xaPrepRenameSubLoop(txt0, "(apply vec ", "(apply __xa_b_vec ", 0n, null)
            : txt0
        );
        return xaStdParseLisp(xaPrepRenameAll(txt1, names));
      })()
  );
  return cons([sym("__xa_std_begin")], xaAppendFast(std0, [[sym("__xa_std_end")]]));
}

/** Cheap pre-filter for `xa-prep-check-reserved-std`: does any expanded top-level def name start with `xa-`? */
export function xaPrepHasXaDefP(forms: unknown): unknown {
  if ((forms === null)) {
    return null;
  } else {
    const f0 = head(forms);
    const f = (
      (pairp(f0) && al_equal(head(f0), sym("__xa_mod_top")) && pairp(tail(tail(f0))))
        ? nth(2n, f0)
        : f0
    );
    const nm = (
      (pairp(f) &&
        symbolp(head(f)) &&
        pairp(tail(f)) &&
        al_truthy(xaPrepDefHeadP(stringDowncase(al_str(head(f))))))
        ? xaDefHdrName(nth(1n, f))
        : null
    );
    const ns = ((nm === null) ? "" : stringDowncase(al_str(nm)));
    if (((al_len(ns) >= 3n) && al_equal(al_sub(ns, 0n, 3n), "xa-") && (!(al_equal(ns, "xa-cli-main"))))) {
      return true;
    } else {
      return xaPrepHasXaDefP(tail(forms));
    }
  }
}

/**
 * Enforces the same private-stdlib and partial-`xa-std-*` reservation as `xa-prep-embed-std` even when
 * `embed` is nil (e.g. `air-m4b` / JIT fast paths that skip stdlib prepending).
 */
export function xaPrepCheckReservedStd(expanded: unknown): unknown {
  if ((xaPrepHasXaDefP(expanded) === null)) {
    return expanded;
  } else {
    const defs = xaPrepUserStdDefs(expanded, null);
    const std = xaStdEmbeddedForms();
    if ((defs === null)) {
      const pdef = xaPrepFirstPrivateDef(expanded, xaPrepStdPrivateNames(std, null));
      if ((pdef === null)) {
        return expanded;
      } else {
        throw new Error(("Reserved internal name: " + (pdef + " (private embedded stdlib helpers such as xa-pvec-* cannot be redefined)")));
      }
    } else {
      const miss = xaPrepStdMissing(std, defs);
      if ((miss === null)) {
        return expanded;
      } else {
        throw new Error(("Reserved internal name: " + (xaPrepFirstStdDef(expanded) + (" (xa-std-* names belong to the embedded stdlib; a program may only define them when it defines the complete stdlib, missing " + (miss + ")")))));
      }
    }
  }
}

/**
 * Prepends the embedded stdlib to expanded user forms (rejecting user redefinitions of its private helpers), or
 * validates a complete self-hosted stdlib when user defines `xa-std-*`.
 */
export function xaPrepEmbedStd(expanded: unknown): unknown {
  const defs = xaPrepUserStdDefs(expanded, null);
  const std = xaPrepStdForms(expanded);
  if ((defs === null)) {
    const pdef = xaPrepFirstPrivateDef(expanded, xaPrepStdPrivateNames(std, null));
    if ((pdef === null)) {
      return xaAppendFast(std, expanded);
    } else {
      throw new Error(("Reserved internal name: " + (pdef + " (private embedded stdlib helpers such as xa-pvec-* cannot be redefined)")));
    }
  } else {
    const miss = xaPrepStdMissing(std, defs);
    if ((miss === null)) {
      return expanded;
    } else {
      throw new Error(("Reserved internal name: " + (xaPrepFirstStdDef(expanded) + (" (xa-std-* names belong to the embedded stdlib; a program may only define them when it defines the complete stdlib, missing " + (miss + ")")))));
    }
  }
}

/**
 * Code handed to the compiler as DATA (xa-jit-sandbox / --eval-fast / daemon compile / --jit-aln forms parsed with the
 * stdlib parse-lisp) carries `#(...)` literals as real vector objects, whereas the file reader produces
 * (__xa_vec_lit ...) forms. Normalise them so a vector literal means the same thing on every path (quoted or not).
 * The same pass gives f64 literals (the readers return boxed f64 atoms for 1.5, -0.0, 1e5, ...) their meaning:
 * an f64 atom in code position becomes (quote <f64>) -- a boxed constant built once at init and typed "f64" -- an
 * f64 atom inside quoted data stays as is, and an f64 case key is a compile error (case keys compare with eq/equal
 * semantics that do not exist for floats; use if with f64= instead).
 * Visit kinds: 1 = code, 4 = quoted data, 5 = case clause, 6 = case key; frame kinds 2 / 3 rebuild a list / vec literal.
 */
export function xaNvlHasVecList(xs: unknown, rem: unknown): unknown {
  if (pairp(xs)) {
    const hd = head(xs);
    const tl = tail(xs);
    if ((vecp(hd) || f64p(hd))) {
      return true;
    } else if (pairp(hd)) {
      return xaNvlHasVecList(tl, cons(hd, rem));
    } else {
      return xaNvlHasVecList(tl, rem);
    }
  } else if ((vecp(xs) || f64p(xs))) {
    return true;
  } else {
    return xaNvlHasVec(rem);
  }
}

/** Fast-path scan detecting whether an AST contains any raw vector or f64 literal atoms needing normalization. */
export function xaNvlHasVec(stk: unknown): unknown {
  if ((stk === null)) {
    return null;
  } else if ((!pairp(stk))) {
    return (vecp(stk) || f64p(stk));
  } else {
    const x = head(stk);
    const rem = tail(stk);
    if (pairp(x)) {
      return xaNvlHasVecList(x, rem);
    } else if ((vecp(x) || f64p(x))) {
      return true;
    } else {
      return xaNvlHasVec(rem);
    }
  }
}

/** Pushes raw vector literal elements onto the normalization worklist in index order. */
export function xaNvlPushVecElems(v: unknown, i: unknown, mode: unknown, acc: unknown): unknown {
  if ((i < 0n)) {
    return acc;
  } else {
    return xaNvlPushVecElems(v, (i - 1n), mode, cons(cons(mode, al_vec_ref(v, i)), acc));
  }
}

/** Collects proper list spine elements in reverse order for `xa-nvl-pk3` worklist pushing. */
export function xaNvlRevKids(x: unknown, acc: unknown): unknown {
  if (pairp(x)) {
    return xaNvlRevKids(tail(x), cons(head(x), acc));
  } else {
    return acc;
  }
}

/** push the kids of list x (first kid ends on top); kid 0 gets visit kind ma, kid 1 mb, the rest mc */
export function xaNvlPk3(rev: unknown, i: unknown, ma: unknown, mb: unknown, mc: unknown, stk: unknown): unknown {
  if ((rev === null)) {
    return stk;
  } else {
    const m = (al_equal(i, 0n) ? ma : (al_equal(i, 1n) ? mb : mc));
    return xaNvlPk3(tail(rev), (i - 1n), ma, mb, mc, cons(cons(m, head(rev)), stk));
  }
}

/** Counts the proper prefix length of a possibly dotted list during literal normalization. */
export function xaNvlListLen(x: unknown, n: unknown): unknown {
  if (pairp(x)) {
    return xaNvlListLen(tail(x), (n + 1n));
  } else {
    return n;
  }
}

/** Returns the terminal cdr (nil or dotted atom) of a list during literal normalization. */
export function xaNvlListTail(x: unknown): unknown {
  if (pairp(x)) {
    return xaNvlListTail(tail(x));
  } else {
    return x;
  }
}

/** Pops `n` normalized values off the value stack and conses them onto `acc` to rebuild a list or vector literal. */
export function xaNvlPopN(n: unknown, vals: unknown, acc: unknown): unknown {
  if (al_equal(n, 0n)) {
    return cons(acc, vals);
  } else {
    return xaNvlPopN((n - 1n), tail(vals), cons(head(vals), acc));
  }
}

/** True when rebuilt spine `a` has every element and its terminal tail `eq` to `b` (for O(n) copy-on-write). */
export function xaNvlSameP(a: unknown, b: unknown): unknown {
  if (al_eq(a, b)) {
    return true;
  } else if ((pairp(a) && pairp(b) && al_eq(head(a), head(b)))) {
    return xaNvlSameP(tail(a), tail(b));
  } else {
    return null;
  }
}

/**
 * Normalizes an f64 atom: stays bare inside quotes and quasiquote templates, errors as a `case` key,
 * and wraps in `(quote <f64>)` in code.
 */
export function xaNvlF64Atom(kind: unknown, x: unknown): unknown {
  if ((al_equal(kind, 4n) || (kind >= 10n))) {
    return x;
  } else if (al_equal(kind, 6n)) {
    throw new Error("Float literal not allowed as a case key (case keys are symbols, integers and strings; compare floats with f64= in an if)");
  } else {
    return [sym("quote"), x];
  }
}

/** Chooses element visit mode for a raw vector literal (`6` inside `case` keys, same depth inside quasiquote, `4` otherwise). */
export function xaNvlVecMode(kind: unknown): unknown {
  if (al_equal(kind, 6n)) {
    return kind;
  } else if ((kind >= 10n)) {
    return kind;
  } else {
    return 4n;
  }
}

/** visit modes of (kid0 kid1 kid2+) for a list visited with `kind` whose head symbol is hn */
export function xaNvlModes(kind: unknown, hn: unknown): unknown {
  if (al_equal(kind, 4n)) {
    return [4n, 4n, 4n];
  } else if (al_equal(kind, 6n)) {
    return [6n, 6n, 6n];
  } else if (al_equal(kind, 5n)) {
    return [6n, 1n, 1n];
  } else if (al_equal(hn, "quote")) {
    return [1n, 4n, 4n];
  } else if (al_equal(hn, "quasiquote")) {
    return [1n, 10n, 10n];
  } else if (al_equal(hn, "case")) {
    return [1n, 1n, 5n];
  } else if (al_equal(hn, "__xa_vec_lit")) {
    return [4n, 4n, 4n];
  } else {
    return [1n, 1n, 1n];
  }
}

/**
 * Schedules child normalization for a cons pair inside a quasiquote template (kind >= 10), keeping
 * `__xa_vec_lit` elements at `kind`, stepping depth on 1-arg `unquote`/`unquote-splicing`/`quasiquote`,
 * and walking ordinary pairs cons-by-cons so dotted tails and tail unquotes normalize accurately.
 */
export function xaNvlVisitQqPair(kind: unknown, x: unknown, stk: unknown, vals: unknown): unknown {
  const hd = head(x);
  const tl = tail(x);
  const hn = (symbolp(hd) ? stringDowncase(al_str(hd)) : "");
  if (al_equal(hn, "__xa_vec_lit")) {
    const n = xaNvlListLen(x, 0n);
    const dtl = xaNvlListTail(x);
    const stk1 = (
      (!(dtl === null))
        ? cons(cons(kind, dtl), cons(cons(7n, cons(n, x)), stk))
        : cons(cons(2n, [n, null, x]), stk)
    );
    return xaNvlLoop(xaNvlPk3(xaNvlRevKids(x, null), (n - 1n), kind, kind, kind, stk1), vals);
  } else if (((al_equal(hn, "unquote") || al_equal(hn, "unquote-splicing")) &&
    pairp(tl) &&
    (tail(tl) === null))) {
    const nk = (al_equal(kind, 10n) ? 1n : (kind - 1n));
    return xaNvlLoop(cons(cons(1n, hd), cons(cons(nk, head(tl)), cons(cons(2n, [2n, null, x]), stk))), vals);
  } else if ((al_equal(hn, "quasiquote") && pairp(tl) && (tail(tl) === null))) {
    return xaNvlLoop(cons(cons(1n, hd), cons(cons((kind + 1n), head(tl)), cons(cons(2n, [2n, null, x]), stk))), vals);
  } else {
    return xaNvlLoop(cons(cons(kind, hd), cons(cons(kind, tl), cons(cons(8n, x), stk))), vals);
  }
}

/** Schedules child normalization for a cons list according to `xa-nvl-modes` and handles improper dotted tails. */
export function xaNvlVisitPair(kind: unknown, x: unknown, stk: unknown, vals: unknown): unknown {
  if ((kind >= 10n)) {
    return xaNvlVisitQqPair(kind, x, stk, vals);
  } else {
    const n = xaNvlListLen(x, 0n);
    const tl = xaNvlListTail(x);
    const hn = (symbolp(head(x)) ? stringDowncase(al_str(head(x))) : "");
    const md = xaNvlModes(kind, hn);
    const stk1 = (
      ((!(tl === null)) && (al_equal(kind, 4n) || (al_equal(kind, 6n) && f64p(tl))))
        ? cons(cons(nth(2n, md), tl), cons(cons(7n, cons(n, x)), stk))
        : cons(cons(2n, [n, tl, x]), stk)
    );
    return xaNvlLoop(xaNvlPk3(xaNvlRevKids(x, null), (n - 1n), head(md), nth(1n, md), nth(2n, md), stk1), vals);
  }
}

/** Dispatches literal normalization on pairs, raw vectors (to `__xa_vec_lit`), f64 atoms, and pass-through atoms. */
export function xaNvlVisit(kind: unknown, x: unknown, stk: unknown, vals: unknown): unknown {
  if (pairp(x)) {
    return xaNvlVisitPair(kind, x, stk, vals);
  } else if (vecp(x)) {
    const n = al_len(x);
    return xaNvlLoop(xaNvlPushVecElems(x, (n - 1n), xaNvlVecMode(kind), cons(cons(3n, n), stk)), vals);
  } else if (f64p(x)) {
    return xaNvlLoop(stk, cons(xaNvlF64Atom(kind, x), vals));
  } else {
    return xaNvlLoop(stk, cons(x, vals));
  }
}

/**
 * Explicit-stack driver normalizing raw `#(...)` vectors and f64 literals identically across file and
 * data-reader paths, reusing unchanged pairs by identity (`eq`) so shared datums never split.
 */
export function xaNvlLoop(stk: unknown, vals: unknown): unknown {
  if ((stk === null)) {
    return head(vals);
  } else {
    const fr = head(stk);
    const kind = head(fr);
    const x = tail(fr);
    if (al_equal(kind, 2n)) {
      const pr = xaNvlPopN(head(x), vals, nth(1n, x));
      return xaNvlLoop(tail(stk), cons((al_truthy(xaNvlSameP(head(pr), nth(2n, x))) ? nth(2n, x) : head(pr)), tail(pr)));
    } else if (al_equal(kind, 3n)) {
      const pr = xaNvlPopN(x, vals, null);
      return xaNvlLoop(tail(stk), cons(cons(sym("__xa_vec_lit"), head(pr)), tail(pr)));
    } else if (al_equal(kind, 7n)) {
      const pr = xaNvlPopN(head(x), tail(vals), head(vals));
      return xaNvlLoop(tail(stk), cons((al_truthy(xaNvlSameP(head(pr), tail(x))) ? tail(x) : head(pr)), tail(pr)));
    } else if (al_equal(kind, 8n)) {
      const a = head(tail(vals));
      const d = head(vals);
      return xaNvlLoop(tail(stk), cons(((al_eq(a, head(x)) && al_eq(d, tail(x))) ? x : cons(a, d)), tail(tail(vals))));
    } else {
      return xaNvlVisit(kind, x, tail(stk), vals);
    }
  }
}

/** Entry point normalizing raw vector and f64 literals per top-level form only when `xa-nvl-has-vec` detects them. */
export function xaNormVecLits(forms: unknown): unknown {
  if (al_truthy(xaNvlHasVec([forms]))) {
    return xaNvlForms(forms);
  } else {
    return forms;
  }
}

/**
 * Public embedded-stdlib functions (the only stdlib names user code may call; everything else in the stdlib is
 * xa-std-* internals). --jit-aln / xa-jit-call compile only embeds the stdlib when the program mentions one of them,
 * so an in-process JIT call stays a sub-millisecond operation.
 */
export function xaPubStdNameP(nm: unknown): unknown {
  return (
    al_equal(nm, "pvec-empty") ||
    (
      al_equal(nm, "pvecp") ||
      (
        al_equal(nm, "pvec-len") ||
        (
          al_equal(nm, "pvec-ref") ||
          (
            al_equal(nm, "pvec-set") ||
            (
              al_equal(nm, "pvec-push") ||
              (
                al_equal(nm, "map-get-or") ||
                (
                  al_equal(nm, "get-or") ||
                  (
                    al_equal(nm, "vec-get-or") ||
                    (
                      al_equal(nm, "pvec-get-or") ||
                      (al_equal(nm, "list-head-or") || al_equal(nm, "try-parse-lisp"))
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
 * Fast scan testing whether JIT user forms reference public stdlib (`pvec-*`), its private library entry points
 * (`xa-std-twin-name-p`), or `unquote-splicing`, avoiding unneeded stdlib embedding. Raw `#(...)` vectors in
 * data-built forms (`xa-jit-call` input, not yet normalized) are searched too, since a quasiquoted vector
 * template evaluates its `,`/`,@` elements.
 */
export function xaFormsUseStdP(stk: unknown): unknown {
  if ((stk === null)) {
    return null;
  } else {
    const x = head(stk);
    if (pairp(x)) {
      return xaFormsUseStdP(cons(head(x), cons(tail(x), tail(stk))));
    } else if (vecp(x)) {
      return xaFormsUseStdP(cons(xaQqVecToList(x, (al_len(x) - 1n), null), tail(stk)));
    } else if ((symbolp(x) && al_truthy(xaPubStdNameP(stringDowncase(al_str(x)))))) {
      return true;
    } else if ((symbolp(x) && al_truthy(xaStdTwinNameP(stringDowncase(al_str(x)))))) {
      return true;
    } else if ((symbolp(x) && al_equal(stringDowncase(al_str(x)), "unquote-splicing"))) {
      return true;
    } else {
      return xaFormsUseStdP(tail(stk));
    }
  }
}

/**
 * Fused single-pass frontend scan flags: 1=has_vec/f64, 2=has_mod, 4=needs_mac, 8=has_uniq.
 * Sets a feature bit in the fused frontend scan bitmask when `condp` holds.
 */
export function xaFeFlagSet(flags: unknown, bit: unknown, condp: unknown): unknown {
  if ((al_truthy(condp) && al_equal((flags & bit), 0n))) {
    return (flags | bit);
  } else {
    return flags;
  }
}

/** Checks `case` datum key lists for raw vector/f64 literals to set frontend bit 1. */
export function xaFeCaseKeysHasVec(cls: unknown, flags: unknown): unknown {
  if ((!(al_equal((flags & 1n), 0n)))) {
    return flags;
  } else if ((pairp(cls) === null)) {
    return flags;
  } else {
    const cl = head(cls);
    if ((pairp(cl) && al_truthy(xaNvlHasVec([head(cl)])))) {
      return (flags | 1n);
    } else {
      return xaFeCaseKeysHasVec(tail(cls), flags);
    }
  }
}

/** Checks `match`/`recv-match` patterns for raw vector/f64 literals to set frontend bit 1. */
export function xaFeMatchPatsHasVec(cls: unknown, flags: unknown): unknown {
  if ((!(al_equal((flags & 1n), 0n)))) {
    return flags;
  } else if ((pairp(cls) === null)) {
    return flags;
  } else {
    const cl = head(cls);
    if ((pairp(cl) && al_truthy(xaNvlHasVec([head(cl)])))) {
      return (flags | 1n);
    } else {
      return xaFeMatchPatsHasVec(tail(cls), flags);
    }
  }
}

/**
 * Validates `let`/`let*` binding names and type annotations against forbidden internal ops while pushing
 * binding RHS expressions onto the frontend scan stack.
 */
export function xaChkLetBndsRaw(bnds: unknown, acc: unknown): unknown {
  if ((bnds === null)) {
    return acc;
  } else if ((pairp(bnds) === null)) {
    return cons(bnds, acc);
  } else {
    const b = head(bnds);
    if (pairp(b)) {
      const v = head(b);
      const _ok = (symbolp(v) ? (
        al_truthy(xaChkBadBindP(al_str(v), true))
          ? (() => { throw new Error(("Forbidden internal compiler op in user code: " + al_str(v))); })()
          : true
      ) : (pairp(v) ? (() => {
        const vn = head(v);
        if (symbolp(vn)) {
          const _vok = (
            al_truthy(xaChkBadBindP(al_str(vn), true))
              ? (() => { throw new Error(("Forbidden internal compiler op in user code: " + al_str(vn))); })()
              : true
          );
          return xaChkDeclLoop(xaChkPushList(tail(v), null));
        } else {
          return xaChkDeclLoop([v]);
        }
      })() : true));
      return xaChkLetBndsRaw(tail(bnds), xaChkPushList(tail(b), acc));
    } else {
      const _ok = (
        (symbolp(b) && al_truthy(xaChkBadBindP(al_str(b), true)))
          ? (() => { throw new Error(("Forbidden internal compiler op in user code: " + al_str(b))); })()
          : true
      );
      return xaChkLetBndsRaw(tail(bnds), acc);
    }
  }
}

/** Flattens `cond` clause test and body expressions onto the frontend scan stack so `xa-fe-scan-expr` validates every subform. */
export function xaChkCondClsRaw(cls: unknown, acc: unknown): unknown {
  if ((cls === null)) {
    return acc;
  } else if ((pairp(cls) === null)) {
    return cons(cls, acc);
  } else {
    const cl = head(cls);
    if (pairp(cl)) {
      return xaChkCondClsRaw(tail(cls), xaChkPushList(cl, acc));
    } else {
      return xaChkCondClsRaw(tail(cls), cons(cl, acc));
    }
  }
}

/** Pushes `case` clause body expressions (skipping literal key datums) onto the frontend scan stack for `xa-fe-scan-expr`. */
export function xaChkCaseClsRaw(cls: unknown, acc: unknown): unknown {
  if ((cls === null)) {
    return acc;
  } else if ((pairp(cls) === null)) {
    return cons(cls, acc);
  } else {
    const cl = head(cls);
    if (pairp(cl)) {
      return xaChkCaseClsRaw(tail(cls), xaChkPushList(tail(cl), acc));
    } else {
      return xaChkCaseClsRaw(tail(cls), cons(cl, acc));
    }
  }
}

/**
 * Explicit-stack expression validator and feature-flag scanner for non-top-level forms; checks special-form
 * shapes/forbidden symbols and tracks literal-normalization (bit 1) and macro-expansion (bit 4) flags.
 */
export function xaFeScanExpr(stk: unknown, flags: unknown): unknown {
  if ((stk === null)) {
    return flags;
  } else {
    const expr = head(stk);
    const rem = tail(stk);
    if (symbolp(expr)) {
      const sn = al_str(expr);
      if (al_truthy(xaChkBadValSymP(sn))) {
        throw new Error(("Forbidden internal compiler op in user code: " + sn));
      } else {
        return xaFeScanExpr(rem, flags);
      }
    } else if ((pairp(expr) === null)) {
      return xaFeScanExpr(rem, xaFeFlagSet(flags, 1n, (vecp(expr) || f64p(expr))));
    } else {
      const hd = head(expr);
      const args = tail(expr);
      if (symbolp(hd)) {
        switch (hd) {
          case sym("if"):
          {
            const n = xaChkPlen(args, 0n);
            if (((n < 2n) || (n > 3n))) {
              if ((n < 0n)) {
                throw new Error("Malformed if: improper argument list");
              } else {
                throw new Error("Malformed if");
              }
            } else {
              return xaFeScanExpr(xaChkPushList(args, rem), flags);
            }
          }
          case sym("let"):
          {
            const n = xaChkPlen(args, 0n);
            if ((n < 0n)) {
              throw new Error("Malformed let: improper argument list");
            } else if ((n < 2n)) {
              throw new Error("Malformed let");
            } else {
              const bnds = head(args);
              const _sh = xaChkShapeLetBnds(bnds, "let");
              const _dp = xaChkDupLetBnds(bnds, null, "let");
              const f1 = xaFeFlagSet(flags, 4n, xaMacBndsTypedP(bnds));
              const f2 = xaFeFlagSet(f1, 1n, (((f1 & 1n) === 0n) ? xaNvlHasVec(bnds) : null));
              return xaFeScanExpr(xaChkPushList(tail(args), xaChkLetBndsRaw(bnds, rem)), f2);
            }
          }
          case sym("let*"):
          {
            const n = xaChkPlen(args, 0n);
            if ((n < 0n)) {
              throw new Error("Malformed let*: improper argument list");
            } else if ((n < 2n)) {
              throw new Error("Malformed let*");
            } else {
              const bnds = head(args);
              const _sh = xaChkShapeLetBnds(bnds, "let*");
              const f1 = xaFeFlagSet(flags, 4n, xaMacBndsTypedP(bnds));
              const f2 = xaFeFlagSet(f1, 1n, (((f1 & 1n) === 0n) ? xaNvlHasVec(bnds) : null));
              return xaFeScanExpr(xaChkPushList(tail(args), xaChkLetBndsRaw(bnds, rem)), f2);
            }
          }
          case sym("cond"):
          {
            if ((xaChkPlen(args, 0n) < 0n)) {
              throw new Error("Malformed cond: improper argument list");
            } else {
              const _sh = xaChkShapeCondCls(args);
              return xaFeScanExpr(xaChkCondClsRaw(args, rem), flags);
            }
          }
          case sym("case"):
          {
            const n = xaChkPlen(args, 0n);
            if ((n < 0n)) {
              throw new Error("Malformed case: improper argument list");
            } else if ((n < 1n)) {
              throw new Error("case requires a key expression");
            } else {
              const _sh = xaChkShapeCaseCls(tail(args), null);
              const _dp = xaChkCaseDups(tail(args), null);
              const f1 = xaFeCaseKeysHasVec(tail(args), flags);
              return xaFeScanExpr(cons(head(args), xaChkCaseClsRaw(tail(args), rem)), f1);
            }
          }
          case sym("quote"):
          {
            const n = xaChkPlen(args, 0n);
            if ((n < 0n)) {
              throw new Error("Malformed quote: improper argument list");
            } else if ((!(n === 1n))) {
              throw new Error("quote expects 1 arg");
            } else {
              const f1 = xaFeFlagSet(flags, 1n, (((flags & 1n) === 0n) ? xaNvlHasVec(args) : null));
              return xaFeScanExpr(rem, f1);
            }
          }
          case sym("and"):
          case sym("or"):
          case sym("progn"):
          case sym("values"):
          case sym("catch-return"):
          {
            if ((xaChkPlen(args, 0n) < 0n)) {
              throw new Error(("Malformed " + (al_str(hd) + ": improper argument list")));
            } else {
              return xaFeScanExpr(xaChkPushList(args, rem), flags);
            }
          }
          case sym("->>"):
          {
            const n = xaChkPlen(args, 0n);
            if ((n < 0n)) {
              throw new Error("Malformed ->>: improper argument list");
            } else if ((n < 1n)) {
              throw new Error("Syntax error: ->> requires at least 1 argument");
            } else {
              const _sh = xaChkShapeThreadSteps(tail(args));
              return xaFeScanExpr(xaChkPushList(args, rem), xaFeFlagSet(flags, 4n, true));
            }
          }
          case sym("quasiquote"):
          case sym("defmacro"):
          case sym("defvar"):
          case sym("setq"):
          case sym("while"):
          case sym("module"):
          case sym("import"):
          case sym("defstruct"):
          case sym("struct"):
          case sym("data"):
          case sym("type"):
          case sym("export"):
          case sym("defun"):
          case sym("defun-local"):
          case sym("def"):
          case sym("def-"):
          case sym("par-let"):
          case sym("match"):
          case sym("recv-match"):
          case sym("lambda"):
          case sym("mv-let"):
          case sym("bind"):
          case sym("future"):
          case sym("unquote"):
          case sym("unquote-splicing"):
          case sym("map"):
          case sym("with-arena"):
          case sym("return-val"):
          {
            return xaFeScanExpr(rem, xaFeScanForm(hd, al_str(hd), args, null, null, flags));
          }
          default:
          {
            const raw = al_str(hd);
            const n = al_len(raw);
            if ((n === 0n)) {
              return xaFeScanExpr(xaChkPushProperList(args, rem), flags);
            } else if ((al_at(raw, 0n) === 95n)) {
              return xaFeScanExpr(rem, xaFeScanForm(hd, stringDowncase(raw), args, null, null, flags));
            } else if (((n < 2n) || (n > 16n))) {
              return xaFeScanExpr(xaChkPushProperList(args, rem), flags);
            } else {
              switch (al_at(raw, 0n)) {
                case 65n:
                case 66n:
                case 67n:
                case 68n:
                case 69n:
                case 70n:
                case 73n:
                case 76n:
                case 77n:
                case 79n:
                case 80n:
                case 81n:
                case 82n:
                case 83n:
                case 85n:
                case 86n:
                case 87n:
                {
                  return xaFeScanExpr(rem, xaFeScanForm(hd, stringDowncase(raw), args, null, null, flags));
                }
                case 97n:
                case 98n:
                case 99n:
                case 100n:
                case 101n:
                case 102n:
                case 105n:
                case 108n:
                case 109n:
                case 111n:
                case 112n:
                case 113n:
                case 114n:
                case 115n:
                case 117n:
                case 118n:
                case 119n:
                {
                  if (al_truthy(xaStrHasUpperP(raw, 1n, n))) {
                    return xaFeScanExpr(rem, xaFeScanForm(hd, stringDowncase(raw), args, null, null, flags));
                  } else {
                    return xaFeScanExpr(xaChkPushProperList(args, rem), flags);
                  }
                }
                default:
                {
                  return xaFeScanExpr(xaChkPushProperList(args, rem), flags);
                }
              }
            }
          }
        }
      } else {
        return xaFeScanExpr(xaChkPushProperList(expr, rem), flags);
      }
    }
  }
}

/** Fused frontend validator/scanner for top-level `def`/`defun` forms checking internal ops, types, and pass-need flags. */
export function xaFeScanDefun(hn: unknown, args: unknown, rem: unknown, flags: unknown): unknown {
  const isgen = (pairp(args) && pairp(head(args)));
  const fn = (pairp(args) ? xaDefHdrName(head(args)) : null);
  const f0 = xaFeFlagSet(flags, 4n, (al_truthy(isgen) ? isgen : (al_equal(hn, "def") || al_equal(hn, "def-"))));
  if (((!(fn === null)) && pairp(tail(args)) && al_truthy(xaChkParamListP(nth(1n, args))))) {
    const _fnok = (
      al_truthy(xaChkBadBindP(al_str(fn), null))
        ? (() => { throw new Error(("Forbidden internal compiler op in user code: " + al_str(fn))); })()
        : true
    );
    const _hdok = (al_truthy(isgen) ? xaChkDeclLoop([head(args)]) : true);
    const _pok = xaChkTypedParams(nth(1n, args));
    const rest = tail(tail(args));
    const _rok = (al_truthy(xaDefunHasRetP(rest)) ? xaChkDeclLoop([nth(1n, rest)]) : true);
    const sig = xaSplitDefunSig(rest);
    const _cok = ((nth(3n, sig) === null) ? true : xaChkDeclLoop([nth(3n, sig)]));
    const f1 = xaFeFlagSet(f0, 4n, al_or(nth(2n, sig), () => xaMacRetNeedsP(head(sig), nth(1n, sig))));
    const f2 = xaFeFlagSet(f1, 1n, (al_equal((f1 & 1n), 0n) ? xaNvlHasVec([nth(1n, args), nth(1n, sig)]) : null));
    const fntps = (
      al_truthy(isgen)
        ? xaStrListToAvl(nth(2n, xaParseFnHdr(head(args), "Function error")), null)
        : null
    );
    const sp = (
      (al_truthy(head(sig)) && pairp(nth(1n, sig)))
        ? xaSplitRetRefinementTp(nth(1n, sig), null, null, fntps)
        : cons(null, null)
    );
    const s1 = xaChkPushList(nth(4n, sig), null);
    const s2 = ((tail(sp) === null) ? s1 : cons(tail(sp), s1));
    return xaFeScanLoop(rem, xaFeScanExpr(s2, f2));
  } else {
    const f1 = (
      ((!(fn === null)) && pairp(tail(args)) && pairp(tail(tail(args))))
        ? (() => {
          const sig = xaSplitDefunSig(tail(tail(args)));
          return xaFeFlagSet(f0, 4n, al_or(
            nth(2n, sig),
            () => al_or(xaMacParamsNeedP(nth(1n, args)), () => xaMacRetNeedsP(head(sig), nth(1n, sig)))
          ));
        })()
        : f0
    );
    return xaFeScanLoop(rem, xaFeScanExpr(xaChkPushList(args, null), f1));
  }
}

/** Fused single-pass dispatcher combining internal-op checks, `--pure` bans, module nesting checks, and pass-need flags. */
export function xaFeScanFormB(hd: unknown, hn: unknown, args: unknown, istop: unknown, rem: unknown, flags: unknown): unknown {
  if ((al_equal(hn, "quote") || al_equal(hn, "__xa_vec_lit"))) {
    const f1 = xaFeFlagSet(flags, 1n, (al_equal((flags & 1n), 0n) ? xaNvlHasVec(args) : null));
    return xaFeScanLoop(rem, f1);
  } else if (al_equal(hn, "quasiquote")) {
    const f1 = xaFeFlagSet(flags, 4n, true);
    const f2 = xaFeFlagSet(f1, 1n, (al_equal((f1 & 1n), 0n) ? xaNvlHasVec(args) : null));
    if ((pairp(args) && (tail(args) === null))) {
      return xaFeScanLoop(xaChkPushQqUnq([cons(head(args), 0n)], rem), f2);
    } else {
      return xaFeScanLoop(rem, f2);
    }
  } else if ((al_truthy(istop) && al_equal(hn, "defmacro"))) {
    if ((pairp(args) && pairp(tail(args)) && pairp(tail(tail(args))))) {
      const _mok = (
        (symbolp(head(args)) && al_truthy(xaChkBadBindP(al_str(head(args)), null)))
          ? (() => { throw new Error(("Forbidden internal compiler op in user code: " + al_str(head(args)))); })()
          : true
      );
      const _pok = xaChkDefmacroParamsBad(nth(1n, args));
      const f1 = xaFeFlagSet(flags, 1n, (al_equal((flags & 1n), 0n) ? xaNvlHasVec([head(args), nth(1n, args)]) : null));
      return xaFeScanLoop(xaChkPushExprs(tail(tail(args)), null, rem), f1);
    } else {
      return xaFeScanLoop(rem, flags);
    }
  } else if (al_truthy(xaChkBadOpHeadOpts(hn, al_bool((!(al_equal((flags & 16n), 0n))))))) {
    throw new Error(("Forbidden internal compiler op in user code: " + al_str(hd)));
  } else if (al_equal(hn, "defvar")) {
    const _ok = (
      (pairp(args) && symbolp(head(args)) && al_truthy(xaChkBadBindP(al_str(head(args)), null)))
        ? (() => { throw new Error(("Forbidden internal compiler op in user code: " + al_str(head(args)))); })()
        : true
    );
    throw new Error("Pure error: Alien is strictly pure; defvar is not supported");
  } else if (al_equal(hn, "setq")) {
    const _ok = (
      (pairp(args) && symbolp(head(args)) && al_truthy(xaChkBadBindP(al_str(head(args)), true)))
        ? (() => { throw new Error(("Forbidden internal compiler op in user code: " + al_str(head(args)))); })()
        : true
    );
    throw new Error("Pure error: Alien is strictly pure; setq is not supported");
  } else if (al_equal(hn, "while")) {
    throw new Error("Pure error: Alien is strictly pure; while is not supported");
  } else if (al_equal(hn, "module")) {
    if ((istop === null)) {
      throw new Error("Module error: module must be at top level");
    } else {
      const f1 = xaFeFlagSet(flags, 2n, true);
      if (pairp(args)) {
        return xaFeScanLoop(cons(cons(head(args), null), xaChkPushExprs(tail(args), true, rem)), f1);
      } else {
        return xaFeScanLoop(rem, f1);
      }
    }
  } else if (al_equal(hn, "import")) {
    if ((istop === null)) {
      throw new Error("Module error: (import ...) is only allowed at top level or inside (module ...)");
    } else {
      const _ok = xaChkDeclLoop(xaChkPushList(args, null));
      const f1 = xaFeFlagSet(flags, 2n, true);
      const f2 = xaFeFlagSet(f1, 1n, (al_equal((f1 & 1n), 0n) ? xaNvlHasVec(args) : null));
      return xaFeScanLoop(rem, f2);
    }
  } else if ((al_truthy(istop) &&
    (al_equal(hn, "defstruct") ||
      al_equal(hn, "struct") ||
      al_equal(hn, "data") ||
      al_equal(hn, "type")))) {
    const _dok = xaChkDeclLoop(xaChkPushList(args, null));
    const f1 = xaFeFlagSet(flags, 4n, true);
    const f2 = xaFeFlagSet(f1, 1n, (al_equal((f1 & 1n), 0n) ? xaNvlHasVec(args) : null));
    return xaFeScanLoop(rem, f2);
  } else if ((al_truthy(istop) && al_equal(hn, "trait"))) {
    const f1 = xaFeFlagSet(flags, 4n, true);
    const f2 = xaFeFlagSet(f1, 1n, (al_equal((f1 & 1n), 0n) ? xaNvlHasVec(args) : null));
    return xaFeScanLoop(xaChkTraitArgs(args, rem), f2);
  } else if ((al_truthy(istop) && al_equal(hn, "impl"))) {
    if (pairp(args)) {
      const _dok = xaChkDeclLoop([head(args)]);
      const f1 = xaFeFlagSet(flags, 4n, true);
      const f2 = xaFeFlagSet(f1, 1n, (al_equal((f1 & 1n), 0n) ? xaNvlHasVec(args) : null));
      return xaFeScanLoop(xaChkPushExprs(tail(args), true, rem), f2);
    } else {
      throw new Error("Impl error: expected (impl (Trait Type) (def method ((x T) ...) -> R body) ...)");
    }
  } else if ((al_truthy(istop) && al_equal(hn, "export"))) {
    const f1 = xaFeFlagSet(flags, 1n, (al_equal((flags & 1n), 0n) ? xaNvlHasVec(args) : null));
    return xaFeScanLoop(xaChkSymsOrExprs(args, null, rem), f1);
  } else if ((al_truthy(istop) && (al_equal(hn, "extern-c") || al_equal(hn, "export-c")))) {
    const _dok = xaChkDeclLoop(xaChkPushList(args, null));
    return xaFeScanLoop(rem, flags);
  } else if ((al_truthy(istop) &&
    (al_equal(hn, "defun") ||
      al_equal(hn, "defun-local") ||
      al_equal(hn, "def") ||
      al_equal(hn, "def-")))) {
    return xaFeScanDefun(hn, args, rem, flags);
  } else if ((al_equal(hn, "let") || al_equal(hn, "par-let") || al_equal(hn, "let*"))) {
    if (pairp(args)) {
      const f1 = xaFeFlagSet(flags, 4n, (al_equal(hn, "par-let") ? true : xaMacBndsTypedP(head(args))));
      const f2 = xaFeFlagSet(f1, 1n, (al_equal((f1 & 1n), 0n) ? xaNvlHasVec(head(args)) : null));
      return xaFeScanLoop(xaChkPushExprs(tail(args), null, xaChkLetBnds(head(args), rem)), f2);
    } else {
      return xaFeScanLoop(xaChkPushExprs(args, null, rem), xaFeFlagSet(flags, 4n, al_equal(hn, "par-let")));
    }
  } else if (al_equal(hn, "cond")) {
    return xaFeScanLoop(xaChkCondCls(args, rem), flags);
  } else if (al_equal(hn, "case")) {
    if (pairp(args)) {
      const f1 = xaFeCaseKeysHasVec(tail(args), flags);
      return xaFeScanLoop(cons(cons(head(args), null), xaChkCaseCls(tail(args), rem)), f1);
    } else {
      return xaFeScanLoop(xaChkPushExprs(args, null, rem), flags);
    }
  } else if (al_equal(hn, "match")) {
    const f1 = xaFeFlagSet(flags, 4n, true);
    if (pairp(args)) {
      const f2 = xaFeMatchPatsHasVec(tail(args), f1);
      return xaFeScanLoop(cons(cons(head(args), null), xaChkMatchCls(tail(args), rem)), f2);
    } else {
      return xaFeScanLoop(xaChkPushExprs(args, null, rem), f1);
    }
  } else if (al_equal(hn, "recv-match")) {
    const __th_1 = true;
    const __th_2 = xaFeFlagSet(flags, 4n, __th_1);
    const __th_3 = xaFeMatchPatsHasVec(args, __th_2);
    return xaFeScanLoop(xaChkRecvCls(args, rem), __th_3);
  } else if (al_equal(hn, "lambda")) {
    if (pairp(args)) {
      const _idok = xaPureIdChk(head(args));
      const _pok = xaChkTypedParams(head(args));
      const lh = xaParseLambdaHdr(args);
      const _rok = (al_truthy(nth(2n, lh)) ? xaChkDeclLoop([nth(3n, lh)]) : true);
      const f1 = xaFeFlagSet(flags, 1n, (al_equal((flags & 1n), 0n) ? xaNvlHasVec([nth(0n, lh), nth(3n, lh)]) : null));
      return xaFeScanLoop(xaChkPushExprs(nth(4n, lh), null, rem), f1);
    } else {
      return xaFeScanLoop(xaChkPushExprs(args, null, rem), flags);
    }
  } else if ((al_equal(hn, "mv-let") || al_equal(hn, "bind"))) {
    const f1 = xaFeFlagSet(flags, 4n, al_equal(hn, "bind"));
    if (pairp(args)) {
      const _idok = xaPureIdChk(head(args));
      const _pok = xaChkTypedParams(head(args));
      const f2 = xaFeFlagSet(f1, 1n, (al_equal((f1 & 1n), 0n) ? xaNvlHasVec([head(args)]) : null));
      return xaFeScanLoop(xaChkPushExprs(tail(args), null, rem), f2);
    } else {
      return xaFeScanLoop(xaChkPushExprs(args, null, rem), f1);
    }
  } else if ((al_equal(hn, "future") ||
    al_equal(hn, "->>") ||
    al_equal(hn, "unquote") ||
    al_equal(hn, "unquote-splicing") ||
    (al_equal(hn, "map") && al_truthy(xaMacEvenLenP(args))))) {
    return xaFeScanLoop(xaChkPushProperExprs(args, null, rem), xaFeFlagSet(flags, 4n, true));
  } else if (al_equal(hn, "with-arena")) {
    return xaFeScanLoop(xaChkPushProperExprs(args, null, rem), xaFeFlagSet(flags, 8n, true));
  } else {
    return xaFeScanLoop(xaChkPushProperExprs(args, null, rem), flags);
  }
}

/** Runs shape, duplicate-binder, and fused frontend checks on one compound form. */
export function xaFeScanForm(hd: unknown, hn: unknown, args: unknown, istop: unknown, rem: unknown, flags: unknown): unknown {
  const _shape = xaChkShapeForm(hn, args);
  if (al_equal(hn, "quote")) {
    const f1 = xaFeFlagSet(flags, 1n, (al_equal((flags & 1n), 0n) ? xaNvlHasVec(args) : null));
    return xaFeScanLoop(rem, f1);
  } else if (al_equal(hn, "__xa_vec_lit")) {
    if ((xaChkPlen(args, 0n) < 0n)) {
      throw new Error("Malformed vector literal: improper argument list");
    } else {
      const f1 = xaFeFlagSet(flags, 1n, (al_equal((flags & 1n), 0n) ? xaNvlHasVec(args) : null));
      return xaFeScanLoop(rem, f1);
    }
  } else {
    const _dup = xaChkDupForm(hn, args);
    return xaFeScanFormB(hd, hn, args, istop, rem, flags);
  }
}

/**
 * Selectively normalizes vector/f64 literals per top-level form via `xa-nvl-loop`, skipping forms that
 * contain none and falling back on improper lists.
 */
export function xaNvlFormsLoop(xs: unknown, orig: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return reverse(acc);
  } else if (pairp(xs)) {
    const f = head(xs);
    const nf = (al_truthy(xaNvlHasVec([f])) ? xaNvlLoop([cons(1n, f)], null) : f);
    return xaNvlFormsLoop(tail(xs), orig, cons(nf, acc));
  } else {
    return xaNvlLoop([cons(1n, orig)], null);
  }
}

/**
 * Entry point for vector/f64 literal normalization, dispatching single symbol-headed forms directly to
 * `xa-nvl-loop` and form lists through `xa-nvl-forms-loop`.
 */
export function xaNvlForms(forms0: unknown): unknown {
  if ((pairp(forms0) && symbolp(head(forms0)))) {
    return xaNvlLoop([cons(1n, forms0)], null);
  } else {
    return xaNvlFormsLoop(forms0, forms0, null);
  }
}

/** Explicit-stack single-pass frontend scan validating user forms and computing `(vec|mod|mac|uniq)` feature flags. */
export function xaFeScanLoop(stk: unknown, flags: unknown): unknown {
  if ((stk === null)) {
    return flags;
  } else {
    const top = head(stk);
    const rem = tail(stk);
    const expr = head(top);
    const istop = tail(top);
    if (symbolp(expr)) {
      const sn = al_str(expr);
      if (al_truthy(xaChkBadValSymP(sn))) {
        throw new Error(("Forbidden internal compiler op in user code: " + sn));
      } else {
        return xaFeScanLoop(rem, flags);
      }
    } else if ((pairp(expr) === null)) {
      const f1 = xaFeFlagSet(flags, 1n, (vecp(expr) || f64p(expr)));
      return xaFeScanLoop(rem, f1);
    } else {
      const hd = head(expr);
      const args = tail(expr);
      if (symbolp(hd)) {
        switch (hd) {
          case sym("if"):
          {
            const n = xaChkPlen(args, 0n);
            if (((n < 2n) || (n > 3n))) {
              if ((n < 0n)) {
                throw new Error("Malformed if: improper argument list");
              } else {
                throw new Error("Malformed if");
              }
            } else {
              return xaFeScanLoop(xaChkPushExprs(args, null, rem), flags);
            }
          }
          case sym("and"):
          case sym("or"):
          case sym("progn"):
          case sym("values"):
          case sym("catch-return"):
          {
            if ((xaChkPlen(args, 0n) < 0n)) {
              throw new Error(("Malformed " + (al_str(hd) + ": improper argument list")));
            } else {
              return xaFeScanLoop(xaChkPushExprs(args, null, rem), flags);
            }
          }
          case sym("quote"):
          case sym("quasiquote"):
          case sym("defmacro"):
          case sym("defvar"):
          case sym("setq"):
          case sym("while"):
          case sym("module"):
          case sym("import"):
          case sym("defstruct"):
          case sym("struct"):
          case sym("data"):
          case sym("type"):
          case sym("export"):
          case sym("defun"):
          case sym("defun-local"):
          case sym("def"):
          case sym("def-"):
          case sym("trait"):
          case sym("impl"):
          case sym("let"):
          case sym("par-let"):
          case sym("let*"):
          case sym("cond"):
          case sym("case"):
          case sym("match"):
          case sym("recv-match"):
          case sym("lambda"):
          case sym("mv-let"):
          case sym("bind"):
          case sym("future"):
          case sym("->>"):
          case sym("unquote"):
          case sym("unquote-splicing"):
          case sym("map"):
          case sym("with-arena"):
          case sym("return-val"):
          {
            return xaFeScanForm(hd, al_str(hd), args, istop, rem, flags);
          }
          default:
          {
            const raw = al_str(hd);
            const n = al_len(raw);
            if (((n > 0n) && (!(al_at(raw, 0n) === 95n)) && (xaStrHasUpperP(raw, 0n, n) === null))) {
              return xaFeScanLoop(xaChkPushProperExprs(args, null, rem), flags);
            } else {
              return xaFeScanForm(hd, stringDowncase(raw), args, istop, rem, flags);
            }
          }
        }
      } else {
        return xaFeScanLoop(xaChkPushProperExprs(expr, null, rem), flags);
      }
    }
  }
}

/** Entry point executing the fused frontend validation and feature-flag scan (flag bit 16 allows host stash ops). */
export function xaFeScanFormsOpts(forms: unknown, allowStash: unknown): unknown {
  return xaFeScanLoop(xaChkPushExprs(forms, true, null), (al_truthy(allowStash) ? 16n : 0n));
}

/**
 * Scans reversed top-level forms one by one in the exact order `xa-chk-push-exprs` pops them, recording which
 * individual forms set flag bit 1 (vector/f64 literal) so `xa-nvl-loop` skips all remaining forms.
 */
export function xaFeScanRevForms(rforms: unknown, baseFlags: unknown, allFlags: unknown, tagged: unknown): unknown {
  if ((rforms === null)) {
    return cons(allFlags, tagged);
  } else {
    const f = head(rforms);
    const ff = xaFeScanLoop([cons(f, true)], baseFlags);
    return xaFeScanRevForms(tail(rforms), baseFlags, (allFlags | ff), cons(cons(f, al_bool((!((ff & 1n) === 0n)))), tagged));
  }
}

/** Rebuilds top-level forms from `(form . has-vec)` tags, normalizing only forms that flagged bit 1. */
export function xaNvlApplyTagged(tagged: unknown, acc: unknown): unknown {
  if ((tagged === null)) {
    return reverse(acc);
  } else {
    const it = head(tagged);
    const f = head(it);
    return xaNvlApplyTagged(tail(tagged), cons((al_truthy(tail(it)) ? xaNvlLoop([cons(1n, f)], null) : f), acc));
  }
}

/**
 * Frontend pipeline running only the passes flagged by `xa-fe-scan-forms-opts`, optionally embedding stdlib
 * and allowing host stash ops in trusted evaluator builds. A program the scan finds nothing to expand in still
 * runs the expansion when `xa-tr-needs-p` sees trait syntax or a binder taking the reserved `__xat_` namespace, so
 * Pass A's reserved-name check covers a program of plain `defun` / `defun-local` / `extern-c` forms too.
 */
export function xaPrepFormsOpts(forms0: unknown, embed: unknown, allowStash: unknown): unknown {
  const properTop = (
    pairp(forms0)
      ? (pairp(tail(forms0)) ? ((!symbolp(head(forms0))) ? xaProperListP(forms0) : null) : null)
      : null
  );
  const sr = (
    al_truthy(properTop)
      ? xaFeScanRevForms(reverse(forms0), (al_truthy(allowStash) ? 16n : 0n), (al_truthy(allowStash) ? 16n : 0n), null)
      : null
  );
  const flags = (al_truthy(properTop) ? head(sr) : xaFeScanFormsOpts(forms0, allowStash));
  const forms = (((flags & 1n) === 0n) ? forms0 : (al_truthy(properTop) ? xaNvlApplyTagged(tail(sr), null) : xaNvlForms(forms0)));
  const hasmod = al_bool((!(al_equal((flags & 2n), 0n))));
  const modded = (al_truthy(hasmod) ? xaExpandModules(forms) : forms);
  const expanded = (al_truthy(hasmod) ? xaExpandMacros(modded) : ((!(al_equal((flags & 4n), 0n))) ? xaExpandMacrosBody(modded, 0n) : (al_truthy(xaTrNeedsP(modded)) ? xaExpandMacrosBody(modded, 0n) : modded)));
  if (al_truthy(embed)) {
    return xaPrepEmbedStd(expanded);
  } else {
    return xaPrepCheckReservedStd(expanded);
  }
}

/** Standard frontend pipeline running only the passes flagged by `xa-fe-scan-forms-opts`, optionally embedding the stdlib. */
export function xaPrepFormsWith(forms0: unknown, embed: unknown): unknown {
  return xaPrepFormsOpts(forms0, embed, null);
}

/**
 * Recognizes an applied packed vector head (`(f64-vec N)`, `(!u8-vec N)`), the only shape in which a packed
 * vector carries a compile-time length index and therefore needs its raw signature kept.
 */
export function xaVecnPackedHeadP(hs: unknown): unknown {
  if (((al_len(hs) > 1n) && al_equal(al_at(hs, 0n), 33n))) {
    return xaVecnPackedKindP(al_sub(hs, 1n, al_len(hs)));
  } else {
    return xaVecnPackedKindP(hs);
  }
}

/**
 * Explicit-stack scan testing whether a raw type expression tree contains any parameterized container
 * constructor (`vec`, `list`, `pvec`, `map`, `pair`, `!vec`, `!map`) that requires `xa-gtyp-check-mod-lim`.
 */
export function xaRawTypeHasParamLoop(stk: unknown): unknown {
  if ((stk === null)) {
    return null;
  } else {
    const x = head(stk);
    const rem = tail(stk);
    if ((pairp(x) && symbolp(head(x)))) {
      const hs = stringDowncase(al_str(head(x)));
      if ((al_equal(hs, "vec") ||
        al_equal(hs, "list") ||
        al_equal(hs, "pvec") ||
        al_equal(hs, "map") ||
        al_equal(hs, "pair") ||
        al_equal(hs, "!vec") ||
        al_equal(hs, "!map") ||
        al_equal(hs, "fn") ||
        al_equal(hs, "values") ||
        al_equal(hs, "?") ||
        al_equal(hs, "tuple") ||
        al_equal(hs, "pid") ||
        al_equal(hs, "or") ||
        al_truthy(xaVecnPackedHeadP(hs)) ||
        al_equal(hs, "future"))) {
        return true;
      } else {
        return xaRawTypeHasParamLoop(xaRevPrependSafe(tail(x), rem));
      }
    } else if (pairp(x)) {
      return xaRawTypeHasParamLoop(cons(head(x), cons(tail(x), rem)));
    } else {
      return xaRawTypeHasParamLoop(rem);
    }
  }
}

/** Predicate checking whether a single raw type expression mentions a parameterized container type. */
export function xaRawTypeHasParamP(rawt: unknown): unknown {
  return xaRawTypeHasParamLoop([rawt]);
}

/** Checks whether any ADT variant's raw field type list uses a parameterized container type. */
export function xaRawDataVarsHasParamP(rawvars: unknown): unknown {
  if ((rawvars === null)) {
    return null;
  } else if ((pairp(head(rawvars)) && al_truthy(xaRawTypeHasParamLoop(tail(head(rawvars)))))) {
    return true;
  } else {
    return xaRawDataVarsHasParamP(tail(rawvars));
  }
}

/** Checks whether any parameter in a `defun` parameter list carries a parameterized container annotation. */
export function xaScanPreParamsHasParamP(ps: unknown): unknown {
  if ((pairp(ps) === null)) {
    return null;
  } else {
    const p = head(ps);
    if ((pairp(p) && pairp(tail(p)) && al_truthy(xaRawTypeHasParamP(nth(1n, p))))) {
      return true;
    } else {
      return xaScanPreParamsHasParamP(tail(ps));
    }
  }
}

/**
 * Checks whether a `defun`/`defun-local` signature uses function-level type parameters or any parameterized
 * container/function type so `" ?has_gen"` can be set before `xa-scan-top-raw` scans any function.
 */
export function xaScanPreDefunHasParamP(f: unknown, stypes: unknown): unknown {
  if ((!(pairp(tail(f)) && pairp(tail(tail(f)))))) {
    return null;
  } else if (pairp(nth(1n, f))) {
    return true;
  } else if (al_truthy(xaScanPreParamsHasParamP(nth(2n, f)))) {
    return true;
  } else {
    const sig = xaSplitDefunSig(tail(tail(tail(f))));
    if ((al_truthy(head(sig)) && pairp(nth(1n, sig)))) {
      const retsp = xaSplitRetRefinementIn(nth(1n, sig), stypes, true);
      return xaRawTypeHasParamP(head(retsp));
    } else {
      return null;
    }
  }
}

/** Idempotently sets the `" ?has_gen"` flag in `mod`'s `stypes` table to enable `xa-gtyp-check-mod-lim`. */
export function xaScanPreMarkGen(mod: unknown): unknown {
  const tt = xaCmodTyptbl(mod);
  const ft = ((tt === null) ? null : head(tt));
  const st = ((tt === null) ? null : head(tail(tt)));
  if (((!(st === null)) && al_truthy(xaSbHasP(" ?has_gen", st)))) {
    return mod;
  } else {
    return xaCmodSetTyptbl(mod, [ft, xaSbPut(" ?has_gen", true, st)]);
  }
}

/** Registers a `__xa_struct_meta` form into `xa-cmod`'s `stypes` table, interning its tag symbol and generic metadata. */
export function xaScanPreStructMeta(f: unknown, mod: unknown): unknown {
  const nstr = nth(1n, f);
  const nf = nth(2n, f);
  const ftypes = nth(3n, f);
  const ntparams = ((pairp(tail(tail(tail(tail(f))))) && numberp(nth(4n, f))) ? nth(4n, f) : 0n);
  const rawftypes = (pairp(tail(tail(tail(tail(tail(f)))))) ? nth(5n, f) : null);
  const tparams = (pairp(tail(tail(tail(tail(tail(tail(f))))))) ? nth(6n, f) : null);
  const sname = ("struct:" + nstr);
  const sp = xaCmodInternSym(("__struct_" + nstr), mod);
  const mod1 = tail(sp);
  const tt = xaCmodTyptbl(mod1);
  const ft = ((tt === null) ? null : head(tt));
  const st = ((tt === null) ? null : head(tail(tt)));
  const st1 = xaSbPut(sname, cons(nf, ftypes), st);
  const _effok = xaValidateTdeclEffs(rawftypes, xaHdrEffparamsOnly(tparams, null));
  const hasgen = ((ntparams > 0n) ? true : xaRawTypeHasParamLoop(rawftypes));
  const st2a = xaSbPut((" ?typmeta:" + nstr), [ntparams, tparams, rawftypes, null], st1);
  const st2 = (al_truthy(hasgen) ? xaSbPut(" ?has_gen", true, st2a) : st2a);
  const oldall = (() => {
    const ah = xaSbGet(" ?all_tparams", st2);
    if ((ah === null)) {
      return null;
    } else {
      return tail(ah);
    }
  })();
  const newall = xaStrListToAvl(tparams, oldall);
  const st3 = xaSbPut(" ?all_tparams", newall, st2);
  return xaCmodSetTyptbl(mod1, [ft, st3]);
}

/** Flattens an ADT's `(VariantName FieldType ...)` list into one list of raw field type expressions. */
export function xaDataVarsRawTypes(rawvars: unknown, acc: unknown): unknown {
  if ((rawvars === null)) {
    return acc;
  } else {
    return xaDataVarsRawTypes(tail(rawvars), (pairp(head(rawvars)) ? xaRevPrepend(tail(head(rawvars)), acc) : acc));
  }
}

/**
 * Registers a `__xa_data_meta` ADT into `stypes` (data record, negative-arity struct entry, variant tags,
 * and generic metadata).
 */
export function xaScanPreDataMeta(f: unknown, mod: unknown): unknown {
  const tname = nth(1n, f);
  const base = nth(2n, f);
  const vmeta = nth(3n, f);
  const ntparams = ((pairp(tail(tail(tail(tail(f))))) && numberp(nth(4n, f))) ? nth(4n, f) : 0n);
  const tparams = (pairp(tail(tail(tail(tail(tail(f)))))) ? nth(5n, f) : null);
  const rawvars = (pairp(tail(tail(tail(tail(tail(tail(f))))))) ? nth(6n, f) : null);
  const dkey = ("data:" + tname);
  const skey = ("struct:" + tname);
  const tt = xaCmodTyptbl(mod);
  const ft = ((tt === null) ? null : head(tt));
  const st = ((tt === null) ? null : head(tail(tt)));
  const rec = [base, vmeta];
  const st1 = xaSbPut(dkey, rec, st);
  const st2 = xaSbPut(skey, cons(-1n, rec), st1);
  const st3 = xaScanDataPutTags(vmeta, skey, st2);
  const _effok = xaValidateTdeclEffs(xaDataVarsRawTypes(rawvars, null), xaHdrEffparamsOnly(tparams, null));
  const hasgen = ((ntparams > 0n) ? true : xaRawDataVarsHasParamP(rawvars));
  const st4a = xaSbPut((" ?typmeta:" + tname), [ntparams, tparams, rawvars, true], st3);
  const st4 = (al_truthy(hasgen) ? xaSbPut(" ?has_gen", true, st4a) : st4a);
  const oldall = (() => {
    const ah = xaSbGet(" ?all_tparams", st4);
    if ((ah === null)) {
      return null;
    } else {
      return tail(ah);
    }
  })();
  const newall = xaStrListToAvl(tparams, oldall);
  const st5 = xaSbPut(" ?all_tparams", newall, st4);
  return xaCmodSetTyptbl(mod, [ft, st5]);
}

/**
 * Records that user code defined a function shadowing a public stdlib name so polymorphic stdlib typing
 * does not override the user's definition.
 */
export function xaScanPreMarkUserStd(fname: unknown, mod: unknown): unknown {
  const tt = xaCmodTyptbl(mod);
  const ft = ((tt === null) ? null : head(tt));
  const st = ((tt === null) ? null : head(tail(tt)));
  return xaCmodSetTyptbl(mod, [ft, xaSbPut((" ?user_std:" + fname), true, st)]);
}

/**
 * Explicit-stack scan testing whether any nested expression (e.g. inside `xa-try`) contains a typed
 * `lambda` or typed `mv-let` binder without triggering `has_ho` / `has_ho_strong` on untyped `xa-try` thunks.
 */
export function xaScanPreHasTypedP(stk: unknown): unknown {
  if ((stk === null)) {
    return null;
  } else {
    const e = head(stk);
    const rem = tail(stk);
    if ((pairp(e) === null)) {
      return xaScanPreHasTypedP(rem);
    } else {
      const hd = head(e);
      const args = tail(e);
      if ((symbolp(hd) === null)) {
        return xaScanPreHasTypedP(xaRevPrepend(e, rem));
      } else {
        const hn = xaBiName(al_str(hd));
        if ((al_equal(hn, "quote") || al_equal(hn, "__xa_vec_lit"))) {
          return xaScanPreHasTypedP(rem);
        } else if ((al_equal(hn, "lambda") && pairp(args))) {
          const lh = xaParseLambdaHdr(args);
          if ((al_truthy(xaPureTypedBinderP(nth(0n, lh))) || al_truthy(nth(2n, lh)))) {
            return true;
          } else {
            return xaScanPreHasTypedP(xaRevPrepend(nth(4n, lh), rem));
          }
        } else if ((al_equal(hn, "mv-let") && pairp(args) && pairp(tail(args)))) {
          if (al_truthy(xaPureTypedBinderP(head(args)))) {
            return true;
          } else {
            return xaScanPreHasTypedP(cons(nth(1n, args), xaRevPrepend(tail(tail(args)), rem)));
          }
        } else {
          return xaScanPreHasTypedP(xaRevPrepend(args, rem));
        }
      }
    }
  }
}

/**
 * Explicit-stack scan classifying user higher-order constructs: `3` for typed lambda/mv-let, `2` for strong HO,
 * `1` for soft HO, `0` for none; keeps scanning past `2` so nested typed binders still trigger `" ?has_gen"`.
 */
export function xaScanPreHoLoop(stk: unknown, best: unknown): unknown {
  if ((stk === null)) {
    return best;
  } else {
    const it = head(stk);
    const rem = tail(stk);
    const e = head(it);
    const lex = tail(it);
    if ((pairp(e) === null)) {
      return xaScanPreHoLoop(rem, best);
    } else {
      const hd = head(e);
      const args = tail(e);
      if ((symbolp(hd) === null)) {
        const nb = ((pairp(hd) && symbolp(head(hd)) && al_equal(al_str(head(hd)), "lambda")) ? ((best < 2n) ? 2n : best) : ((best < 1n) ? 1n : best));
        return xaScanPreHoLoop(cons(cons(hd, lex), xaScanPrePushLex(args, lex, rem)), nb);
      } else {
        const hn = xaBiName(al_str(hd));
        if ((al_equal(hn, "quote") || al_equal(hn, "__xa_vec_lit"))) {
          return xaScanPreHoLoop(rem, best);
        } else if (al_equal(hn, "xa-try")) {
          if (al_truthy(xaScanPreHasTypedP(args))) {
            return 3n;
          } else {
            return xaScanPreHoLoop(rem, best);
          }
        } else if ((al_equal(hn, "funcall") ||
          al_equal(hn, "pfold") ||
          al_equal(hn, "pmap") ||
          al_equal(hn, "pmap-vec"))) {
          return xaScanPreHoLoop(xaScanPrePushLex(args, lex, rem), ((best < 2n) ? 2n : best));
        } else if ((!(xaSbHasP(al_str(hd), lex) === null))) {
          return xaScanPreHoLoop(xaScanPrePushLex(args, lex, rem), ((best < 2n) ? 2n : best));
        } else if (al_equal(hn, "lambda")) {
          if (pairp(args)) {
            const lh = xaParseLambdaHdr(args);
            if ((al_truthy(xaPureTypedBinderP(nth(0n, lh))) || al_truthy(nth(2n, lh)))) {
              return 3n;
            } else {
              const nlex = xaScanPreAddSyms(nth(1n, lh), lex);
              return xaScanPreHoLoop(xaScanPrePushLex(nth(4n, lh), nlex, rem), ((best < 1n) ? 1n : best));
            }
          } else {
            return xaScanPreHoLoop(rem, ((best < 1n) ? 1n : best));
          }
        } else if ((al_equal(hn, "let") || al_equal(hn, "let*"))) {
          if ((pairp(args) === null)) {
            return xaScanPreHoLoop(rem, best);
          } else {
            return xaScanPreHoLet(head(args), al_equal(hn, "let*"), lex, lex, tail(args), rem, best);
          }
        } else if (al_equal(hn, "mv-let")) {
          if (((pairp(args) === null) || (pairp(tail(args)) === null))) {
            return xaScanPreHoLoop(rem, best);
          } else if (al_truthy(xaPureTypedBinderP(head(args)))) {
            return 3n;
          } else {
            const nlex = xaScanPreAddSyms(head(args), lex);
            return xaScanPreHoLoop(cons(cons(nth(1n, args), lex), xaScanPrePushLex(tail(tail(args)), nlex, rem)), best);
          }
        } else if (al_equal(hn, "case")) {
          if ((pairp(args) === null)) {
            return xaScanPreHoLoop(rem, best);
          } else {
            return xaScanPreHoLoop(cons(cons(head(args), lex), xaScanPrePushCase(tail(args), lex, rem)), best);
          }
        } else if (al_equal(hn, "cond")) {
          return xaScanPreHoLoop(xaScanPrePushCond(args, lex, rem), best);
        } else if ((al_equal(hn, "if") && pairp(args) && pairp(tail(args)) && (tail(tail(args)) === null))) {
          return xaScanPreHoLoop(xaScanPrePushLex(args, lex, rem), ((best < 1n) ? 1n : best));
        } else if (al_equal(hn, "__xa_uniq")) {
          if (pairp(tail(args))) {
            return xaScanPreHoLoop(cons(cons(nth(1n, args), lex), rem), best);
          } else {
            return xaScanPreHoLoop(rem, best);
          }
        } else if (al_equal(hn, "__xa_setq")) {
          if (pairp(tail(args))) {
            return xaScanPreHoLoop(cons(cons(nth(1n, args), lex), rem), best);
          } else {
            return xaScanPreHoLoop(rem, best);
          }
        } else {
          return xaScanPreHoLoop(xaScanPrePushLex(args, lex, rem), best);
        }
      }
    }
  }
}

/** Adds bare or typed parameter names into an AVL lexical set for `xa-scan-pre-ho-loop`. */
export function xaScanPreAddSyms(ps: unknown, lex: unknown): unknown {
  if ((pairp(ps) === null)) {
    return lex;
  } else {
    const p = head(ps);
    const s = (pairp(p) ? head(p) : p);
    return xaScanPreAddSyms(tail(ps), (symbolp(s) ? xaAvlPut(al_str(s), true, lex) : lex));
  }
}

/** Pushes a list of expressions paired with `lex` onto the higher-order pre-scan stack. */
export function xaScanPrePushLex(xs: unknown, lex: unknown, stk: unknown): unknown {
  if ((pairp(xs) === null)) {
    return stk;
  } else {
    return xaScanPrePushLex(tail(xs), lex, cons(cons(head(xs), lex), stk));
  }
}

/** Pushes `case` clause bodies (skipping key datums) onto the higher-order pre-scan stack. */
export function xaScanPrePushCase(cls: unknown, lex: unknown, stk: unknown): unknown {
  if ((pairp(cls) === null)) {
    return stk;
  } else {
    const cl = head(cls);
    return xaScanPrePushCase(tail(cls), lex, (pairp(cl) ? xaScanPrePushLex(tail(cl), lex, stk) : stk));
  }
}

/** Pushes `cond` clause tests and bodies onto the higher-order pre-scan stack. */
export function xaScanPrePushCond(cls: unknown, lex: unknown, stk: unknown): unknown {
  if ((pairp(cls) === null)) {
    return stk;
  } else {
    const cl = head(cls);
    return xaScanPrePushCond(tail(cls), lex, (pairp(cl) ? xaScanPrePushLex(cl, lex, stk) : stk));
  }
}

/** Pushes `let`/`let*` initializers and body onto the higher-order pre-scan stack with accurate local scoping. */
export function xaScanPreHoLet(bnds: unknown, isstar: unknown, olex: unknown, clex: unknown, body: unknown, stk: unknown, best: unknown): unknown {
  if ((pairp(bnds) === null)) {
    return xaScanPreHoLoop(xaScanPrePushLex(body, clex, stk), best);
  } else {
    const b = head(bnds);
    const vn = (pairp(b) ? xaMacBndVar(b) : null);
    const nlex = (symbolp(vn) ? xaAvlPut(al_str(vn), true, clex) : clex);
    const evallex = (al_truthy(isstar) ? clex : olex);
    const nstk = ((pairp(b) && pairp(tail(b))) ? cons(cons(nth(1n, b), evallex), stk) : stk);
    return xaScanPreHoLet(tail(bnds), isstar, olex, nlex, body, nstk, best);
  }
}

/** Classifies higher-order constructs inside a `defun`/`defun-local` body (`2` strong, `1` soft, `0` none). */
export function xaScanPreDefunHo(f: unknown): unknown {
  if ((!(pairp(tail(f)) && pairp(tail(tail(f))) && pairp(tail(tail(tail(f))))))) {
    return 0n;
  } else {
    const sig = xaSplitDefunSig(tail(tail(tail(f))));
    const lex0 = xaScanPreAddSyms(nth(2n, f), null);
    return xaScanPreHoLoop(xaScanPrePushLex(nth(4n, sig), lex0, null), 0n);
  }
}

/** Records `" ?has_ho"` in the module's struct table so typed modules with lambdas/non-sym calls run `xa-gtyp-check-mod-lim`. */
export function xaScanPreMarkHo(mod: unknown): unknown {
  const tt = xaCmodTyptbl(mod);
  const ft = ((tt === null) ? null : head(tt));
  const st = ((tt === null) ? null : head(tail(tt)));
  if (((!(st === null)) &&
    (al_truthy(xaSbHasP(" ?has_gen", st)) || al_truthy(xaSbHasP(" ?has_ho", st))))) {
    return mod;
  } else {
    return xaCmodSetTyptbl(mod, [ft, xaSbPut(" ?has_ho", true, st)]);
  }
}

/** Records `" ?has_ho_strong"` (without setting `" ?has_gen"`) for modules using `funcall`, `pmap`, `pfold`, or local-var calls. */
export function xaScanPreMarkHoStrong(mod: unknown): unknown {
  const tt = xaCmodTyptbl(mod);
  const ft = ((tt === null) ? null : head(tt));
  const st = ((tt === null) ? null : head(tail(tt)));
  if (((!(st === null)) &&
    (al_truthy(xaSbHasP(" ?has_gen", st)) || al_truthy(xaSbHasP(" ?has_ho_strong", st))))) {
    return mod;
  } else {
    return xaCmodSetTyptbl(mod, [ft, xaSbPut(" ?has_ho_strong", true, st)]);
  }
}

/** Records `" ?has_gen"` and `" ?has_let_ann"` in `stypes` so typed `lambda`/`bind`/`mv-let` always run generic checking and stripping. */
export function xaScanPreMarkLetAnn(mod: unknown): unknown {
  const tt = xaCmodTyptbl(mod);
  const ft = ((tt === null) ? null : head(tt));
  const st = ((tt === null) ? null : head(tail(tt)));
  return xaCmodSetTyptbl(mod, [ft, xaSbPut(" ?has_let_ann", true, xaSbPut(" ?has_gen", true, st))]);
}

/** Records one key->val metadata flag in `mod`'s `stypes` table during pre-scanning. */
export function xaScanPreStPut(k: unknown, v: unknown, mod: unknown): unknown {
  const tt = xaCmodTyptbl(mod);
  const ft = ((tt === null) ? null : head(tt));
  const st = ((tt === null) ? null : head(tail(tt)));
  return xaCmodSetTyptbl(mod, [ft, xaSbPut(k, v, st)]);
}

/** Appends one entry onto a list-valued metadata key in `mod`'s `stypes` table. */
export function xaScanPreStCons(k: unknown, item: unknown, mod: unknown): unknown {
  const tt = xaCmodTyptbl(mod);
  const ft = ((tt === null) ? null : head(tt));
  const st = ((tt === null) ? null : head(tail(tt)));
  const old = ((st === null) ? null : xaSbGetVal(k, st));
  return xaCmodSetTyptbl(mod, [ft, xaSbPut(k, cons(item, old), st)]);
}

/** Counts the total compiler-generated `defun`s emitted after a `__xa_data_meta` (type predicate plus per-variant ctors/preds/accessors). */
export function xaDataGenfnCount(vmeta: unknown, acc: unknown): unknown {
  if ((vmeta === null)) {
    return acc;
  } else {
    return xaDataGenfnCount(tail(vmeta), (acc + (2n + xaListLen(nth(2n, head(vmeta))))));
  }
}

/**
 * Tail-recursive pre-pass registering `__xa_struct_meta`/`__xa_data_meta`/`__xa_type_meta`, tracking stdlib/generated defs
 * under `--strict-types`, and setting `" ?has_gen"` / `" ?has_let_ann"` / `" ?has_ho"` / `" ?has_ho_strong"`.
 */
export function xaScanPreMetasLoop(forms: unknown, mod: unknown, instd: unknown, genleft: unknown, strictP: unknown): unknown {
  if ((forms === null)) {
    return mod;
  } else {
    const f0 = head(forms);
    const f = (
      (pairp(f0) && al_equal(head(f0), sym("__xa_mod_top")) && pairp(tail(tail(f0))))
        ? nth(2n, f0)
        : f0
    );
    if ((pairp(f) && al_equal(head(f), sym("__xa_std_begin")))) {
      return xaScanPreMetasLoop(tail(forms), mod, true, 0n, strictP);
    } else if ((pairp(f) && al_equal(head(f), sym("__xa_std_end")))) {
      return xaScanPreMetasLoop(tail(forms), mod, null, 0n, strictP);
    } else if ((pairp(f) && al_equal(head(f), sym("__xa_type_meta")))) {
      const m1 = (
        (al_truthy(strictP) && (instd === null) && pairp(tail(tail(tail(tail(f))))))
          ? xaScanPreStCons(" ?user_taliases", cons(nth(1n, f), nth(4n, f)), mod)
          : mod
      );
      return xaScanPreMetasLoop(tail(forms), m1, instd, 0n, strictP);
    } else if ((pairp(f) && al_equal(head(f), sym("__xa_struct_meta")))) {
      const m1 = xaScanPreStructMeta(f, mod);
      const m2 = (
        (al_truthy(strictP) && (instd === null))
          ? xaScanPreStCons(" ?user_types", nth(1n, f), m1)
          : m1
      );
      const nf = ((pairp(tail(tail(f))) && numberp(nth(2n, f))) ? nth(2n, f) : 0n);
      return xaScanPreMetasLoop(tail(forms), m2, instd, (al_truthy(strictP) ? (2n + (2n * nf)) : 0n), strictP);
    } else if ((pairp(f) && al_equal(head(f), sym("__xa_data_meta")))) {
      const m1 = xaScanPreDataMeta(f, mod);
      const m2 = (
        (al_truthy(strictP) && (instd === null))
          ? xaScanPreStCons(" ?user_types", nth(1n, f), m1)
          : m1
      );
      const vm = (pairp(tail(tail(tail(f)))) ? nth(3n, f) : null);
      return xaScanPreMetasLoop(tail(forms), m2, instd, (al_truthy(strictP) ? (1n + xaDataGenfnCount(vm, 0n)) : 0n), strictP);
    } else if ((pairp(f) && (al_equal(head(f), sym("defun")) || al_equal(head(f), sym("defun-local"))))) {
      const fn0 = (pairp(tail(f)) ? xaDefHdrName(nth(1n, f)) : null);
      const mod0a = ((al_truthy(strictP) && al_truthy(instd) && (!(fn0 === null))) ? xaScanPreStPut((" ?std_fn:" + al_str(fn0)), true, mod) : ((al_truthy(strictP) && (instd === null) && al_equal(genleft, 0n) && (!(fn0 === null))) ? xaScanPreStPut((" ?std_fn:" + al_str(fn0)), null, mod) : mod));
      const mod0b = ((al_truthy(strictP) && (genleft > 0n) && (!(fn0 === null))) ? xaScanPreStPut((" ?genfn:" + al_str(fn0)), true, mod0a) : ((al_truthy(strictP) && (instd === null) && al_equal(genleft, 0n) && (!(fn0 === null))) ? xaScanPreStPut((" ?genfn:" + al_str(fn0)), null, mod0a) : mod0a));
      const ngl = ((genleft > 0n) ? (genleft - 1n) : 0n);
      const mod1 = (
        ((instd === null) && (!(fn0 === null)) && al_truthy(xaPubStdNameP(al_str(fn0))))
          ? xaScanPreMarkUserStd(al_str(fn0), mod0b)
          : mod0b
      );
      const tt = xaCmodTyptbl(mod1);
      const st = ((tt === null) ? null : head(tail(tt)));
      const hasg = ((!(st === null)) ? xaSbHasP(" ?has_gen", st) : null);
      const hasla = ((!(st === null)) ? xaSbHasP(" ?has_let_ann", st) : null);
      if ((al_truthy(hasg) && al_truthy(hasla))) {
        return xaScanPreMetasLoop(tail(forms), mod1, instd, ngl, strictP);
      } else if (((hasg === null) && al_truthy(xaScanPreDefunHasParamP(f, st)))) {
        const mod2 = xaScanPreMarkGen(mod1);
        const mod3 = (
          ((instd === null) && (hasla === null) && al_equal(xaScanPreDefunHo(f), 3n))
            ? xaScanPreMarkLetAnn(mod2)
            : mod2
        );
        return xaScanPreMetasLoop(tail(forms), mod3, instd, ngl, strictP);
      } else if ((instd === null)) {
        const hk = xaScanPreDefunHo(f);
        if (al_equal(hk, 3n)) {
          return xaScanPreMetasLoop(tail(forms), xaScanPreMarkLetAnn(mod1), instd, ngl, strictP);
        } else if (al_truthy(hasg)) {
          return xaScanPreMetasLoop(tail(forms), mod1, instd, ngl, strictP);
        } else if (al_equal(hk, 2n)) {
          return xaScanPreMetasLoop(tail(forms), xaScanPreMarkHoStrong(mod1), instd, ngl, strictP);
        } else if (al_equal(hk, 1n)) {
          return xaScanPreMetasLoop(tail(forms), xaScanPreMarkHo(mod1), instd, ngl, strictP);
        } else {
          return xaScanPreMetasLoop(tail(forms), mod1, instd, ngl, strictP);
        }
      } else {
        return xaScanPreMetasLoop(tail(forms), mod1, instd, ngl, strictP);
      }
    } else {
      const tt = xaCmodTyptbl(mod);
      const st = ((tt === null) ? null : head(tail(tt)));
      const hasg = ((!(st === null)) ? xaSbHasP(" ?has_gen", st) : null);
      const hasla = ((!(st === null)) ? xaSbHasP(" ?has_let_ann", st) : null);
      if (((instd === null) && ((hasg === null) || (hasla === null)))) {
        const hk = xaScanPreHoLoop([cons(f, null)], 0n);
        if (al_equal(hk, 3n)) {
          return xaScanPreMetasLoop(tail(forms), xaScanPreMarkLetAnn(mod), instd, 0n, strictP);
        } else if (al_truthy(hasg)) {
          return xaScanPreMetasLoop(tail(forms), mod, instd, 0n, strictP);
        } else if (al_equal(hk, 2n)) {
          return xaScanPreMetasLoop(tail(forms), xaScanPreMarkHoStrong(mod), instd, 0n, strictP);
        } else if (al_equal(hk, 1n)) {
          return xaScanPreMetasLoop(tail(forms), xaScanPreMarkHo(mod), instd, 0n, strictP);
        } else {
          return xaScanPreMetasLoop(tail(forms), mod, instd, 0n, strictP);
        }
      } else {
        return xaScanPreMetasLoop(tail(forms), mod, instd, 0n, strictP);
      }
    }
  }
}

/**
 * Pre-pass populating struct/data metas, user-shadowed stdlib names, and `" ?has_gen"` before scanning signatures; the
 * defmacro expander's scratch sandbox compile (`xa-macro-scratch-caps`) drops the host's `--strict-types`.
 */
export function xaScanPreMetas(forms: unknown, mod00: unknown): unknown {
  const _chk = xaCheckStrictNotcConflict(mod00);
  const cspec = xaCmodCaps(mod00);
  const mod = (
    (al_truthy(xaCmodStrictTypesP(mod00)) &&
      al_truthy(xaCmodSandboxP(mod00)) &&
      pairp(cspec) &&
      al_eq(head(cspec), sym("xa-macro-scratch")))
      ? xaCmodSetCflags(mod00, xaCflagsDropStrict(xaCmodCflags(mod00)))
      : mod00
  );
  const strictP = xaCmodStrictTypesP(mod);
  const mod0 = (al_truthy(strictP) ? xaScanPreMarkGen(mod) : mod);
  return xaScanPreMetasLoop(forms, mod0, null, 0n, strictP);
}

/** Returns `cflags` with slot 8 (`strict-tc`) cleared, preserving slots 0..7 (`no-tc` and `pend` included). */
export function xaCflagsDropStrict(cf: unknown): unknown {
  return [
    xaNthSafe(0n, cf),
    xaNthSafe(1n, cf),
    xaNthSafe(2n, cf),
    xaNthSafe(3n, cf),
    xaNthSafe(4n, cf),
    xaNthSafe(5n, cf),
    xaNthSafe(6n, cf),
    xaNthSafe(7n, cf)
  ];
}

/** Full compiler scan entry point running pure/module/seeded-macro expansion before collecting functions and metadata. */
export function xaScanTopLoopIf(forms: unknown, mod: unknown, ifm: unknown): unknown {
  const _pchk = xaCheckPureSyntax(forms);
  const _nchk = xaModChkNestedModimp(forms);
  const mforms = (al_truthy(xaModHasFormsP(forms)) ? xaExpandModulesIf(forms, ifm) : forms);
  const xforms = xaExpandMacrosSeeded(mforms, ifm);
  return xaScanTopRaw(xforms, xaScanPreMetas(xforms, mod));
}

/** Whole-program compiler scan entry point expanding modules/macros and building the `xa-cmod` symbol/function tables. */
export function xaScanTopLoop(forms: unknown, mod: unknown): unknown {
  return xaScanTopLoopIf(forms, mod, null);
}

/**
 * Fast entry when FORMS is already the exact output of xa-prep-forms-opts /
 * xa-prep-forms-with (pure-syntax, nested-modimp,
 * module expansion, and macro expansion have already run).
 */
export function xaScanTopLoopPre(forms: unknown, mod: unknown): unknown {
  return xaScanTopRaw(forms, xaScanPreMetas(forms, mod));
}

/** Walks already-expanded top-level forms to register functions, exports, FFI declarations, and top-level expressions in `xa-cmod`. */
export function xaScanTopRaw(forms: unknown, mod: unknown): unknown {
  if ((forms === null)) {
    const v = tail(tail(tail(mod)));
    const ffi0 = xaCmodFfi(mod);
    const mod0 = xaCmodWithV(
      mod,
      mapPut(mapPut(mapPut(v, 1n, reverse(al_at(v, 1n))), 4n, reverse(al_at(v, 4n))), 16n, reverse(al_at(v, 16n)))
    );
    const mod1 = (pairp(ffi0) ? xaCmodSetFfi(mod0, cons(reverse(head(ffi0)), reverse(tail(ffi0)))) : mod0);
    return xaScanFinishPendingContracts(mod1);
  } else {
    const rw = xaScanCbRewriteTop(head(forms));
    if ((!(tail(rw) === null))) {
      return xaScanTopRaw(cons(head(rw), tail(forms)), xaScanCbNote(tail(rw), mod));
    } else {
      const f = head(forms);
      const rem = tail(forms);
      if ((pairp(f) &&
        (al_equal(head(f), sym("__xa_struct_meta")) ||
          al_equal(head(f), sym("__xa_type_meta")) ||
          al_equal(head(f), sym("__xa_mod_priv_meta")) ||
          al_equal(head(f), sym("__xa_std_begin")) ||
          al_equal(head(f), sym("__xa_std_end"))))) {
        return xaScanTopRaw(rem, mod);
      } else if ((pairp(f) && al_equal(head(f), sym("__xa_data_meta")))) {
        return xaScanTopRaw(rem, mod);
      } else if ((pairp(f) && al_equal(head(f), sym("__xa_mod_top")))) {
        return xaScanTopRaw(cons(nth(2n, f), rem), mod);
      } else if ((pairp(f) && al_equal(head(f), sym("defun")))) {
        return xaScanDefun(f, null, rem, mod);
      } else if ((pairp(f) && al_equal(head(f), sym("defun-local")))) {
        return xaScanDefun(f, true, rem, mod);
      } else if ((pairp(f) && al_equal(head(f), sym("export")))) {
        return xaScanExport(tail(f), rem, mod);
      } else if ((pairp(f) && al_equal(head(f), sym("extern-c")))) {
        return xaScanExternC(f, rem, mod);
      } else if ((pairp(f) && al_equal(head(f), sym("export-c")))) {
        return xaScanExportC(f, rem, mod);
      } else if ((pairp(f) && al_equal(head(f), sym("defvar")))) {
        return xaScanDefvar(f, rem, mod);
      } else {
        const v = tail(tail(tail(mod)));
        const mod2 = xaCmodWithV(mod, mapPut(v, 4n, cons(f, al_at(v, 4n))));
        return xaScanTopRaw(rem, mod2);
      }
    }
  }
}

/** Zero-allocation spine-walking step for `xa-scan-has-ffi-cb-p`, pushing only nested compound subforms. */
export function xaScanFfiCbSpine(e: unknown, stk: unknown): unknown {
  if (pairp(e)) {
    const a = head(e);
    return xaScanFfiCbSpine(tail(e), (pairp(a) ? cons(a, stk) : stk));
  } else {
    return xaScanHasFfiCbP(stk);
  }
}

/** Fast explicit-stack predicate testing whether any raw `(ffi-callback ...)` form occurs outside quoted data. */
export function xaScanHasFfiCbP(stk: unknown): unknown {
  if ((stk === null)) {
    return null;
  } else {
    const e = head(stk);
    const rem = tail(stk);
    if ((pairp(e) === null)) {
      return xaScanHasFfiCbP(rem);
    } else {
      const hd = head(e);
      if (symbolp(hd)) {
        if ((al_eq(hd, sym("quote")) || al_eq(hd, sym("__xa_vec_lit")))) {
          return xaScanHasFfiCbP(rem);
        } else if (al_eq(hd, sym("ffi-callback"))) {
          return true;
        } else {
          const s = al_str(hd);
          const n = al_len(s);
          if (((n > 0n) && al_truthy(xaStrHasUpperP(s, 0n, n)))) {
            const low = stringDowncase(s);
            if ((al_equal(low, "quote") || al_equal(low, "__xa_vec_lit"))) {
              return xaScanHasFfiCbP(rem);
            } else if (al_equal(low, "ffi-callback")) {
              return true;
            } else {
              return xaScanFfiCbSpine(tail(e), rem);
            }
          } else {
            return xaScanFfiCbSpine(tail(e), rem);
          }
        }
      } else if (pairp(hd)) {
        return xaScanFfiCbSpine(tail(e), cons(hd, rem));
      } else {
        return xaScanFfiCbSpine(tail(e), rem);
      }
    }
  }
}

/**
 * Rewrites raw `(ffi-callback ...)` forms in the code of top-level form `f` into opaque `__xa_ffi_cb` forms,
 * returning `(new-form . callback-target-names)` (names nil when nothing was rewritten).
 */
export function xaScanCbRewriteTop(f: unknown): unknown {
  if ((pairp(f) === null)) {
    return cons(f, null);
  } else if (((al_eq(head(f), sym("defun")) || al_eq(head(f), sym("defun-local"))) &&
    pairp(tail(f)) &&
    pairp(tail(tail(f))))) {
    const bd = tail(tail(tail(f)));
    if ((xaScanHasFfiCbP(bd) === null)) {
      return cons(f, null);
    } else {
      const r = xaFfiCbRewriteBody(bd);
      if ((tail(r) === null)) {
        return cons(f, null);
      } else {
        return cons(cons(head(f), cons(nth(1n, f), cons(nth(2n, f), head(r)))), tail(r));
      }
    }
  } else if ((al_eq(head(f), sym("extern-c")) ||
    al_eq(head(f), sym("export-c")) ||
    al_eq(head(f), sym("export")) ||
    al_eq(head(f), sym("__xa_struct_meta")) ||
    al_eq(head(f), sym("__xa_type_meta")) ||
    al_eq(head(f), sym("__xa_data_meta")) ||
    al_eq(head(f), sym("__xa_mod_priv_meta")) ||
    al_eq(head(f), sym("__xa_std_begin")) ||
    al_eq(head(f), sym("__xa_std_end")))) {
    return cons(f, null);
  } else if (al_eq(head(f), sym("__xa_mod_top"))) {
    return cons(f, null);
  } else {
    if ((xaScanHasFfiCbP([f]) === null)) {
      return cons(f, null);
    } else {
      const r = xaFfiCbRewriteBody([f]);
      if ((tail(r) === null)) {
        return cons(f, null);
      } else {
        return cons(head(head(r)), tail(r));
      }
    }
  }
}

/**
 * Records callback target functions as export roots (kept by tree shaking, excluded from closed-world rewrites)
 * and sets the `" ?ffi_cb_used"` marker in `stypes` so callback collection can skip callback-free modules.
 */
export function xaScanCbNote(afns: unknown, mod: unknown): unknown {
  const v = tail(tail(tail(mod)));
  const mod1 = xaCmodWithV(mod, mapPut(v, 16n, xaRevPrepend(afns, al_at(v, 16n))));
  const tt = xaCmodTyptbl(mod1);
  const ft = ((tt === null) ? null : head(tt));
  const st = ((tt === null) ? null : head(tail(tt)));
  return xaCmodSetTyptbl(mod1, [ft, xaSbPut(" ?ffi_cb_used", true, st)]);
}

/** Maps FFI parameter descriptors `((name . ffi-ty) ...)` into normalized gradual parameter types for `ftypes`. */
export function xaScanFfiParamNorms(ps: unknown, acc: unknown): unknown {
  if ((ps === null)) {
    return reverse(acc);
  } else {
    return xaScanFfiParamNorms(tail(ps), cons(xaFfiTypeToAlienNorm(tail(head(ps))), acc));
  }
}

/** Parses and registers a top-level `(extern-c ...)` declaration in `xa-cmod`'s FFI list, `ftypes`, and `stypes`. */
export function xaScanExternC(f: unknown, rem: unknown, mod: unknown): unknown {
  const decl = xaFfiParseExtern(f);
  const anm = xaFfiExtAlienName(decl);
  const ps = xaFfiExtParams(decl);
  const rty = xaFfiExtRet(decl);
  const ffi0 = xaCmodFfi(mod);
  const exts0 = (pairp(ffi0) ? head(ffi0) : null);
  const exps0 = (pairp(ffi0) ? tail(ffi0) : null);
  const mod1 = xaCmodSetFfi(mod, cons(cons(decl, exts0), exps0));
  const pnorms = xaScanFfiParamNorms(ps, null);
  const rnorm = xaFfiTypeToAlienNorm(rty);
  const mod2 = xaScanRecordFntype(anm, pnorms, rnorm, true, mod1);
  const tt = xaCmodTyptbl(mod2);
  const ft = ((tt === null) ? null : head(tt));
  const __th_1 = ((tt === null) ? null : head(tail(tt)));
  const __th_2 = xaSbPut(" ?has_extern_c", true, __th_1);
  const __th_3 = xaSbPut((" ?extern_c:" + anm), true, __th_2);
  const __th_4 = [ft, __th_3];
  const __th_5 = xaCmodSetTyptbl(mod2, __th_4);
  return xaScanTopRaw(rem, __th_5);
}

/** Parses and registers a top-level `(export-c ...)` declaration in `xa-cmod`'s FFI list and export roots. */
export function xaScanExportC(f: unknown, rem: unknown, mod: unknown): unknown {
  const decl = xaFfiParseExport(f);
  const afn = xaFfiExpAlienFn(decl);
  const ffi0 = xaCmodFfi(mod);
  const exts0 = (pairp(ffi0) ? head(ffi0) : null);
  const exps0 = (pairp(ffi0) ? tail(ffi0) : null);
  const mod1 = xaCmodSetFfi(mod, cons(exts0, cons(decl, exps0)));
  const v = tail(tail(tail(mod1)));
  const mod2 = xaCmodWithV(mod1, mapPut(v, 16n, cons(afn, al_at(v, 16n))));
  return xaScanTopRaw(rem, mod2);
}

/** Maps each ADT variant's integer discriminant tag under `"datatag:<tag>"` in `stypes` for type inference. */
export function xaScanDataPutTags(vmeta: unknown, tkey: unknown, st: unknown): unknown {
  if ((vmeta === null)) {
    return st;
  } else {
    const tagk = nth(1n, head(vmeta));
    return xaScanDataPutTags(tail(vmeta), tkey, xaSbPut(("datatag:" + al_str(tagk)), tkey, st));
  }
}

/** Appends symbols from an `(export ...)` form into `xa-cmod`'s export list (slot 16). */
export function xaScanExport(syms: unknown, rem: unknown, mod: unknown): unknown {
  if ((syms === null)) {
    return xaScanTopRaw(rem, mod);
  } else {
    const sname = al_str(head(syms));
    const v = tail(tail(tail(mod)));
    const mod2 = xaCmodWithV(mod, mapPut(v, 16n, cons(sname, al_at(v, 16n))));
    return xaScanExport(tail(syms), rem, mod2);
  }
}

/**
 * Parses bare, typed `(x T)`, and refined `(x T pred)` `defun` parameters under an optional function `tpset`
 * into names, normalized types, preds, and raw types.
 */
export function xaParseTypedParamsTp(ps: unknown, stypes: unknown, tpset: unknown, nacc: unknown, tacc: unknown, reqacc: unknown, rawacc: unknown, hastyp: unknown): unknown {
  if ((ps === null)) {
    return [reverse(nacc), reverse(tacc), hastyp, reverse(reqacc), reverse(rawacc)];
  } else {
    const p = head(ps);
    if (pairp(p)) {
      if (((xaProperListP(p) === null) || (symbolp(head(p)) === null) || (pairp(tail(p)) === null))) {
        throw new Error("Invalid parameter specification");
      } else {
        const nm = head(p);
        const rawt = nth(1n, p);
        const _vchk = xaChkNotValuesType(rawt);
        const tp = xaNormTypeValIn(rawt, stypes, true, tpset, true);
        const tl2 = tail(tail(p));
        if ((tl2 === null)) {
          return xaParseTypedParamsTp(tail(ps), stypes, tpset, cons(nm, nacc), cons(tp, tacc), reqacc, cons(rawt, rawacc), (al_truthy(hastyp) ? hastyp : al_bool((!(al_equal(tp, 0n))))));
        } else if ((pairp(tl2) && (tail(tl2) === null))) {
          return xaParseTypedParamsTp(tail(ps), stypes, tpset, cons(nm, nacc), cons(tp, tacc), cons(head(tl2), reqacc), cons(rawt, rawacc), (al_truthy(hastyp) ? hastyp : al_bool((!(al_equal(tp, 0n))))));
        } else {
          throw new Error("Invalid parameter specification");
        }
      }
    } else if (al_truthy(xaRestMarkerP(p))) {
      const _rok = xaChkRestTailType(tail(ps));
      return xaParseTypedParamsTp(tail(ps), stypes, tpset, nacc, tacc, reqacc, rawacc, hastyp);
    } else {
      return xaParseTypedParamsTp(tail(ps), stypes, tpset, cons(p, nacc), cons(0n, tacc), reqacc, cons(null, rawacc), hastyp);
    }
  }
}

/** Stores or clears a function's normalized `(param-types . ret-type)` signature in `xa-cmod`'s gradual type table. */
export function xaScanRecordFntype(fname: unknown, ptypes: unknown, rtype: unknown, hastyp: unknown, mod: unknown): unknown {
  const tt = xaCmodTyptbl(mod);
  const ft = ((tt === null) ? null : head(tt));
  const st = ((tt === null) ? null : head(tail(tt)));
  if ((al_truthy(hastyp) || (!(al_equal(rtype, 0n))))) {
    return xaCmodSetTyptbl(mod, [xaSbPut(fname, cons(ptypes, rtype), ft), st]);
  } else if (((!(ft === null)) && (!(xaSbGet(fname, ft) === null)))) {
    return xaCmodSetTyptbl(mod, [xaSbPut(fname, cons(ptypes, 0n), ft), st]);
  } else {
    return mod;
  }
}

/**
 * Records the 0-based `&rest` marker position of a variadic function under `" ?rest:<name>"` and marks
 * `" ?has_gen"` so its raw signature is kept and the precise checker drives its call sites, plus
 * `" ?has_rest"` so `xa-rest-any-p` lets every later `&rest` lookup run. A later non-variadic
 * redefinition of the same name clears the entry instead of leaving the stale one behind, so the
 * redefinition's call sites stop packing a rest list the new parameter list has no slot for.
 */
export function xaScanRecordRest(fname: unknown, rawps: unknown, mod: unknown): unknown {
  const ridx = xaRestMarkerIdx(rawps, 0n);
  const tt = xaCmodTyptbl(mod);
  const ft = ((tt === null) ? null : head(tt));
  const st = ((tt === null) ? null : head(tail(tt)));
  if ((ridx >= 0n)) {
    const __th_1 = st;
    const __th_2 = xaSbPut((" ?rest:" + fname), ridx, __th_1);
    const __th_3 = xaSbPut(" ?has_gen", true, __th_2);
    const __th_4 = xaSbPut(" ?has_rest", true, __th_3);
    const __th_5 = [ft, __th_4];
    return xaCmodSetTyptbl(mod, __th_5);
  } else if ((al_truthy(xaRestAnyP(st)) && al_truthy(xaSbHasP((" ?rest:" + fname), st)))) {
    return xaCmodSetTyptbl(mod, [ft, mapDel(st, (" ?rest:" + fname))]);
  } else {
    return mod;
  }
}

/**
 * True when a module's struct table may hold a `" ?rest:<name>"` entry: the scanner recorded a variadic
 * definition (`" ?has_rest"`) or an imported variadic sibling was registered (`" ?rest_ext"`). Without either,
 * the `&rest` lookups are skipped, so a module without `&rest` builds no `" ?rest:"` key strings at all.
 */
export function xaRestAnyP(st: unknown): unknown {
  return al_or(xaSbHasP(" ?has_rest", st), () => xaSbHasP(" ?rest_ext", st));
}

/** Records un-erased raw parameter/return types under `" ?gfn:<name>"` when the module defines generic structs, ADTs, or functions. */
export function xaScanRecordRawFntype(fname: unknown, rawptypes: unknown, rawrtype: unknown, hasret: unknown, mod: unknown): unknown {
  const tt = xaCmodTyptbl(mod);
  const ft = ((tt === null) ? null : head(tt));
  const st = ((tt === null) ? null : head(tail(tt)));
  if (((st === null) || (xaSbGet(" ?has_gen", st) === null))) {
    return mod;
  } else {
    const nst = xaSbPut((" ?gfn:" + fname), cons(rawptypes, (al_truthy(hasret) ? rawrtype : null)), st);
    return xaCmodSetTyptbl(mod, [ft, nst]);
  }
}

/** Records explicit function-level type parameters under `" ?gfntp:<name>"` and marks `" ?has_gen"` in `stypes`. */
export function xaScanRecordFntparams(fname: unknown, fntparams: unknown, mod: unknown): unknown {
  if ((fntparams === null)) {
    return mod;
  } else {
    const tt = xaCmodTyptbl(mod);
    const ft = ((tt === null) ? null : head(tt));
    const __th_1 = ((tt === null) ? null : head(tail(tt)));
    const __th_2 = xaSbPut((" ?gfntp:" + fname), fntparams, __th_1);
    const __th_3 = xaSbPut(" ?has_gen", true, __th_2);
    const __th_4 = [ft, __th_3];
    return xaCmodSetTyptbl(mod, __th_4);
  }
}

/** Extracts per-parameter `!T` uniqueness base types from a `defun` parameter list for affine ownership checking. */
export function xaParseParamUniques(ps: unknown, uacc: unknown, hasu: unknown): unknown {
  if ((ps === null)) {
    return cons(reverse(uacc), hasu);
  } else {
    const p = head(ps);
    if ((pairp(p) && pairp(tail(p)))) {
      const rawt = nth(1n, p);
      if (al_truthy(xaTypeIsUniqueP(rawt))) {
        return xaParseParamUniques(tail(ps), cons(xaTypeUniqueBase(rawt), uacc), true);
      } else {
        return xaParseParamUniques(tail(ps), cons(null, uacc), hasu);
      }
    } else {
      return xaParseParamUniques(tail(ps), cons(null, uacc), hasu);
    }
  }
}

/**
 * Records a function's uniqueness signature in `utbl` (marking `?has_uniq` when used) and its capability
 * spec in `fncaps`.
 */
export function xaScanRecordFnmeta(fname: unknown, paramu: unknown, runiq: unknown, cspec: unknown, mod: unknown): unknown {
  const haspu = head(paramu);
  const hasu = (al_truthy(haspu) ? haspu : al_bool((!(runiq === null))));
  const uval = (al_truthy(hasu) ? cons(tail(paramu), runiq) : null);
  const ut0 = xaSbPut(fname, uval, xaCmodUtbl(mod));
  const low = stringDowncase(fname);
  const ut1 = (al_equal(low, fname) ? ut0 : xaSbPut(low, uval, ut0));
  const ut2 = (al_truthy(xaSbHasP(" ?saw_fnmeta", ut1)) ? ut1 : xaSbPut(" ?saw_fnmeta", true, ut1));
  const ut3 = (
    (al_truthy(hasu) && (xaSbHasP(" ?has_uniq", ut2) === null))
      ? xaSbPut(" ?has_uniq", true, ut2)
      : ut2
  );
  const ut4 = (al_truthy(haspu) ? xaSbPut(" ?uq_pfns", cons(fname, xaSbGetVal(" ?uq_pfns", ut3)), ut3) : ut3);
  const mod1 = xaCmodSetUtbl(mod, ut4);
  return xaCmodSetFncaps(mod1, xaSbPut(fname, cspec, xaCmodFncaps(mod1)));
}

/**
 * The inferred type describes the primary value independently of its arity.
 * Returns the declared multi-value return count for a function from `cflags` slot 5, or nil if single/undeclared.
 */
export function xaCmodDeclaredRetcnt(fname: unknown, mod: unknown): unknown {
  return xaSbGetVal(fname, xaNthSafe(5n, xaCmodCflags(mod)));
}

/**
 * Explicit-stack validator checking that every `(fn (A ...) R eff)` and effect-list type argument inside `stk`
 * only references effect variables declared in `effset`.
 */
export function xaValidateFnTypeEffs(stk: unknown, effset: unknown): unknown {
  if ((stk === null)) {
    return true;
  } else {
    const x = head(stk);
    const rem = tail(stk);
    if ((pairp(x) && al_truthy(xaProperListP(x)) && symbolp(head(x)))) {
      const hs = stringDowncase(al_str(head(x)));
      const args = tail(x);
      if ((al_equal(hs, "fn") && al_equal(xaListLen(args), 3n) && al_truthy(xaProperListP(head(args))))) {
        const _eok = xaParseFnTypeEff(nth(2n, args), effset, true);
        return xaValidateFnTypeEffs(xaRevPrepend(head(args), cons(nth(1n, args), rem)), effset);
      } else if ((al_equal(hs, "fn") && al_equal(xaListLen(args), 2n) && al_truthy(xaProperListP(head(args))))) {
        return xaValidateFnTypeEffs(xaRevPrepend(head(args), cons(nth(1n, args), rem)), effset);
      } else if (al_truthy(xaEffListTargP(x))) {
        const _eok = xaParseFnTypeEff(x, effset, true);
        return xaValidateFnTypeEffs(rem, effset);
      } else {
        return xaValidateFnTypeEffs(xaRevPrepend(args, rem), effset);
      }
    } else {
      const ev = xaEffTokenName(x);
      if ((stringp(ev) && ((effset === null) || (xaSbHasP(ev, effset) === null)))) {
        throw new Error(("Capability error: undeclared effect variable !" + ev));
      } else {
        return xaValidateFnTypeEffs(rem, effset);
      }
    }
  }
}

/**
 * Validates that a `struct`/`data`/`type` body only mentions effect variables its header declares,
 * rejecting a stray `!e` in a field, variant, or alias type with the same error a `def` signature raises.
 */
export function xaValidateTdeclEffs(rawts: unknown, effparams: unknown): unknown {
  return xaValidateFnTypeEffs(rawts, ((effparams === null) ? null : xaStrListToAvl(effparams, null)));
}

/** Records function-level effect parameters (` ?gfneff:`) and declared effect-var caps (` ?fneffdecl:`) in `stypes`. */
export function xaScanRecordFneff(fname: unknown, fneffparams: unknown, fneffdecl: unknown, mod: unknown): unknown {
  if (((fneffparams === null) && (fneffdecl === null))) {
    return mod;
  } else {
    const tt = xaCmodTyptbl(mod);
    const ft = ((tt === null) ? null : head(tt));
    const st0 = ((tt === null) ? null : head(tail(tt)));
    const st1 = (
      (fneffparams === null)
        ? st0
        : xaSbPut(" ?has_gen", true, xaSbPut((" ?gfneff:" + fname), fneffparams, st0))
    );
    const st2 = (
      (fneffdecl === null)
        ? st1
        : xaSbPut(" ?has_fneffdecl", true, xaSbPut((" ?fneffdecl:" + fname), fneffdecl, st1))
    );
    return xaCmodSetTyptbl(mod, [ft, st2]);
  }
}

/** Records raw parameter and return type annotations under `" ?ffi_raw:<name>"` in `stypes` for exact `export-c` checking. */
export function xaScanRecordFfiRawFntype(fname: unknown, rawptypes: unknown, rawrtype: unknown, hasret: unknown, mod: unknown): unknown {
  const tt = xaCmodTyptbl(mod);
  const ft = ((tt === null) ? null : head(tt));
  const __th_1 = ((tt === null) ? null : head(tail(tt)));
  const __th_2 = xaSbPut((" ?ffi_raw:" + fname), cons(rawptypes, (al_truthy(hasret) ? rawrtype : null)), __th_1);
  const __th_3 = [ft, __th_2];
  return xaCmodSetTyptbl(mod, __th_3);
}

/** Records a function's declared `values` return arity in `cflags` slot 5 while preserving slots 6..9 (`no-tc`, `pend`, `strict-tc`, `mt-opts`). */
export function xaScanRecordDeclaredRetcnt(fname: unknown, hasret: unknown, rawret: unknown, mod: unknown): unknown {
  const cf = xaCmodCflags(mod);
  const declared = xaNthSafe(5n, cf);
  const pend = xaNthSafe(7n, cf);
  const strict = xaNthSafe(8n, cf);
  const mt = xaNthSafe(9n, cf);
  if (((hasret === null) && (!(al_truthy(xaSbHasP(fname, declared)))))) {
    return mod;
  } else {
    const arity = (al_truthy(hasret) ? xaAirLRetCountFromType(rawret) : null);
    const updated = xaSbPut(fname, arity, declared);
    const ncf = ((!(mt === null)) ? [
      xaNthSafe(0n, cf),
      xaNthSafe(1n, cf),
      xaNthSafe(2n, cf),
      xaNthSafe(3n, cf),
      null,
      updated,
      xaNthSafe(6n, cf),
      pend,
      strict,
      mt
    ] : ((!(strict === null)) ? [
      xaNthSafe(0n, cf),
      xaNthSafe(1n, cf),
      xaNthSafe(2n, cf),
      xaNthSafe(3n, cf),
      null,
      updated,
      xaNthSafe(6n, cf),
      pend,
      strict
    ] : ((!(pend === null)) ? [
      xaNthSafe(0n, cf),
      xaNthSafe(1n, cf),
      xaNthSafe(2n, cf),
      xaNthSafe(3n, cf),
      null,
      updated,
      xaNthSafe(6n, cf),
      pend
    ] : [
      xaNthSafe(0n, cf),
      xaNthSafe(1n, cf),
      xaNthSafe(2n, cf),
      xaNthSafe(3n, cf),
      null,
      updated,
      xaNthSafe(6n, cf)
    ])));
    return xaCmodSetCflags(mod, ncf);
  }
}

/** Records or clears a deferred multi-value `ensures` contract spec in `cflags` slot 7 while preserving slots 8..9 (`strict-tc`, `mt-opts`). */
export function xaScanRecordPendingContract(fname: unknown, spec: unknown, mod: unknown): unknown {
  const cf = xaCmodCflags(mod);
  const pend = xaNthSafe(7n, cf);
  const strict = xaNthSafe(8n, cf);
  const mt = xaNthSafe(9n, cf);
  if (((spec === null) && ((pend === null) || (!(al_truthy(xaSbHasP(fname, pend))))))) {
    return mod;
  } else {
    const updated = xaSbPut(fname, spec, pend);
    return xaCmodSetCflags(
      mod,
      ((!(mt === null)) ? [
        xaNthSafe(0n, cf),
        xaNthSafe(1n, cf),
        xaNthSafe(2n, cf),
        xaNthSafe(3n, cf),
        xaNthSafe(4n, cf),
        xaNthSafe(5n, cf),
        xaNthSafe(6n, cf),
        updated,
        strict,
        mt
      ] : ((!(strict === null)) ? [
        xaNthSafe(0n, cf),
        xaNthSafe(1n, cf),
        xaNthSafe(2n, cf),
        xaNthSafe(3n, cf),
        xaNthSafe(4n, cf),
        xaNthSafe(5n, cf),
        xaNthSafe(6n, cf),
        updated,
        strict
      ] : [
        xaNthSafe(0n, cf),
        xaNthSafe(1n, cf),
        xaNthSafe(2n, cf),
        xaNthSafe(3n, cf),
        xaNthSafe(4n, cf),
        xaNthSafe(5n, cf),
        xaNthSafe(6n, cf),
        updated
      ]))
    );
  }
}

/** Builds AIR return-arity definition records from scanned module functions for deferred multi-value contract wrapping. */
export function xaContractRetcntDefs(names: unknown, funs: unknown, declarations: unknown, acc: unknown): unknown {
  if ((names === null)) {
    return acc;
  } else {
    const name = head(names);
    const fn = xaSbGetVal(name, funs);
    const body = nth(3n, fn);
    const externP = al_bool((body === null));
    const params = xaParamNamesList(nth(2n, fn), null);
    const scalarP = al_equal(xaSbGetVal(name, declarations), 1n);
    const arity = ((al_truthy(externP) && (!al_truthy(scalarP))) ? -1n : 1n);
    const item = [name, null, arity, 0n, body, null, null, null, (al_truthy(externP) ? externP : scalarP), params];
    return xaContractRetcntDefs(tail(names), funs, declarations, cons(item, acc));
  }
}

/** Wrap deferred `ensures` after all ownership signatures and return counts are known. */
export function xaWrapPendingContractsLoop(names: unknown, pend: unknown, counts: unknown, declarations: unknown, state: unknown, funs: unknown): unknown {
  if ((names === null)) {
    return funs;
  } else {
    const fname = head(names);
    const spec = xaSbGetVal(fname, pend);
    if ((spec === null)) {
      return xaWrapPendingContractsLoop(tail(names), pend, counts, declarations, state, funs);
    } else {
      const frec = xaSbGetVal(fname, funs);
      const params = nth(2n, frec);
      const realBody = nth(3n, frec);
      const decl = xaSbGetVal(fname, declarations);
      const infRc = xaAirLRetcntCapacity(xaAirLInferFnRetcnt(realBody, xaParamNamesList(params, null), counts));
      const retcnt = (al_equal(decl, 1n) ? 1n : (((!(decl === null)) && (decl > infRc)) ? decl : infRc));
      const enss = nth(1n, spec);
      const results = xaContractResultNames(((retcnt > 8n) ? 8n : retcnt), 0n, null);
      const copies = xaCcCopyBinds(fname, params, nth(3n, spec), enss, realBody, results, state);
      const wbody = xaWrapContractsMvUq(
        fname,
        nth(0n, spec),
        enss,
        nth(2n, spec),
        realBody,
        retcnt,
        copies,
        nth(4n, spec)
      );
      const nfrec = [nth(0n, frec), nth(1n, frec), params, wbody];
      return xaWrapPendingContractsLoop(tail(names), pend, counts, declarations, state, xaSbPut(fname, nfrec, funs));
    }
  }
}

/** Wraps deferred `ensures` contracts once all module functions and return declarations are scanned, clearing slot 7 and preserving slot 8 (`strict-tc`). */
export function xaScanFinishPendingContracts(mod: unknown): unknown {
  const cf = xaCmodCflags(mod);
  const pend = xaNthSafe(7n, cf);
  const strict = xaNthSafe(8n, cf);
  if ((pend === null)) {
    return mod;
  } else {
    const funs = xaCmodXcmfuns(mod);
    const names = xaCmodXcmfunord(mod);
    const declarations = xaNthSafe(5n, cf);
    const defs = xaContractRetcntDefs(names, funs, declarations, null);
    const seed = xaAirLFnsigsToRetmapDefs(defs, new Map());
    const counts = xaAirLRetcntFpLoop(defs, seed, al_wrap((xaListLen(defs) + 2n)));
    const globs = xaCmodXcmglobs(mod);
    const utbl = xaUqBuildTbl(funs, xaCmodUtbl(mod), globs);
    const stypes = nth(1n, xaCmodTyptbl(mod));
    const nfuns = xaWrapPendingContractsLoop(names, pend, counts, declarations, [funs, utbl, globs, stypes], funs);
    const v = tail(tail(tail(mod)));
    const mod1 = xaCmodWithV(mod, mapPut(v, 0n, nfuns));
    return xaCmodSetCflags(
      mod1,
      (
        (!(strict === null))
          ? [
            xaNthSafe(0n, cf),
            xaNthSafe(1n, cf),
            xaNthSafe(2n, cf),
            xaNthSafe(3n, cf),
            xaNthSafe(4n, cf),
            declarations,
            xaNthSafe(6n, cf),
            null,
            strict
          ]
          : [
            xaNthSafe(0n, cf),
            xaNthSafe(1n, cf),
            xaNthSafe(2n, cf),
            xaNthSafe(3n, cf),
            xaNthSafe(4n, cf),
            declarations,
            xaNthSafe(6n, cf)
          ]
      )
    );
  }
}

/**
 * Records pre-`-O2` compiler-generated raw-i64 struct accessors and constructors/updaters in `stypes` so
 * downstream `-O2` body rewrites on user wrapper functions never drop 61-bit `i64` runtime guards.
 */
export function xaScanRecordRawI64Fn(fname: unknown, body: unknown, rtype: unknown, mod: unknown): unknown {
  const isref = xaTypBodyIsRawI64RefP(body);
  const isctor = (
    (!al_truthy(isref))
      ? (al_truthy(xaTypStructAllI64P(rtype, mod)) ? xaTypBodyIsRawI64CtorP(body) : null)
      : null
  );
  const tt = xaCmodTyptbl(mod);
  const ft = ((tt === null) ? null : head(tt));
  const st0 = ((tt === null) ? null : head(tail(tt)));
  const rk = (" ?ri64ref:" + fname);
  const ck = (" ?ri64ctor:" + fname);
  if ((al_truthy(isref) || al_truthy(isctor))) {
    const __th_1 = st0;
    const __th_2 = xaSbPut(" ?ri64_tracked", true, __th_1);
    const __th_3 = xaSbPut(rk, (al_truthy(isref) ? true : null), __th_2);
    const __th_4 = xaSbPut(ck, (al_truthy(isctor) ? true : null), __th_3);
    const __th_5 = [ft, __th_4];
    return xaCmodSetTyptbl(mod, __th_5);
  } else if (((!(st0 === null)) && (al_truthy(xaSbHasP(rk, st0)) || al_truthy(xaSbHasP(ck, st0))))) {
    const st1 = (al_truthy(xaSbHasP(rk, st0)) ? xaSbPut(rk, null, st0) : st0);
    const st2 = (al_truthy(xaSbHasP(ck, st1)) ? xaSbPut(ck, null, st1) : st1);
    return xaCmodSetTyptbl(mod, [ft, st2]);
  } else {
    return mod;
  }
}

/** True when list `xs` contains at least one non-nil element (e.g. a raw parameter type normalizing to `any`). */
export function xaListHasNonnilP(xs: unknown): unknown {
  if ((xs === null)) {
    return null;
  } else if ((!(head(xs) === null))) {
    return true;
  } else {
    return xaListHasNonnilP(tail(xs));
  }
}

/** Register a function after validating its name, parameters, contracts, and capabilities. */
export function xaScanDefun(f: unknown, isloc: unknown, rem: unknown, mod: unknown): unknown {
  const hdr = nth(1n, f);
  const isgenfn = pairp(hdr);
  const hinfo = (al_truthy(isgenfn) ? xaParseFnHdr(hdr, "Function error") : null);
  const fname = (al_truthy(isgenfn) ? al_str(head(hdr)) : al_str(hdr));
  const _fok = (
    ((al_len(fname) === 12n) && al_equal(stringDowncase(fname), "ffi-callback"))
      ? (() => { throw new Error("Cannot define ffi-callback: it is a reserved form"); })()
      : true
  );
  const fntparams = (al_truthy(isgenfn) ? nth(2n, hinfo) : null);
  const fneffparams = (al_truthy(isgenfn) ? nth(3n, hinfo) : null);
  const fntpset = ((fntparams === null) ? null : xaStrListToAvl(fntparams, null));
  const fneffset = ((fneffparams === null) ? null : xaStrListToAvl(fneffparams, null));
  const _sbok = (
    al_truthy(xaCmodSandboxP(mod))
      ? (() => {
        const low = stringDowncase(fname);
        if (((al_len(low) >= 5n) && al_equal(al_sub(low, 0n, 5n), "__xa_"))) {
          throw new Error("Sandbox forbids redefining stdlib/internal functions");
        } else if (((al_len(low) >= 7n) &&
          (al_equal(al_sub(low, 0n, 7n), "xa-std-") ||
            ((al_len(low) >= 8n) && al_equal(al_sub(low, 0n, 8n), "xa-pvec-"))) &&
          (!(xaSbGet(fname, xaCmodXcmfuns(mod)) === null)))) {
          throw new Error("Sandbox forbids redefining stdlib/internal functions");
        } else {
          return true;
        }
      })()
      : true
  );
  const tt0 = xaCmodTyptbl(mod);
  const stypes = ((tt0 === null) ? null : head(tail(tt0)));
  const pr = xaParseTypedParamsTp(nth(2n, f), stypes, fntpset, null, null, null, null, null);
  const pu = xaParseParamUniques(nth(2n, f), null, null);
  const params = head(pr);
  const ptypes = nth(1n, pr);
  const hastyp = nth(2n, pr);
  const preqs = nth(3n, pr);
  const rawptypes = nth(4n, pr);
  const sig = xaSplitDefunSig(tail(tail(tail(f))));
  const retsp = (
    al_truthy(head(sig))
      ? xaSplitRetRefinementTp(nth(1n, sig), stypes, true, fntpset)
      : cons(null, null)
  );
  const rawret = head(retsp);
  const retpred = tail(retsp);
  const rtype = (al_truthy(head(sig)) ? xaNormTypeValIn(rawret, stypes, true, fntpset, true) : 0n);
  const _effok = (
    (al_truthy(hastyp) || al_truthy(head(sig)) || al_truthy(xaListHasNonnilP(rawptypes)))
      ? xaValidateFnTypeEffs((al_truthy(head(sig)) ? cons(rawret, rawptypes) : rawptypes), fneffset)
      : true
  );
  const runiq = ((al_truthy(head(sig)) && al_truthy(xaTypeIsUniqueP(rawret))) ? xaTypeUniqueBase(rawret) : null);
  const cres = (al_truthy(nth(2n, sig)) ? xaParseFnCapSpecIn(nth(3n, sig), fneffset) : null);
  const cspec = ((cres === null) ? null : nth(0n, cres));
  const fneffdecl = ((cres === null) ? null : nth(1n, cres));
  const cr = xaSplitDefunContracts(nth(4n, sig), null, null, null);
  const reqs = xaAppendFast(preqs, head(cr));
  const enss = ((retpred === null) ? nth(1n, cr) : cons(retpred, nth(1n, cr)));
  const decs = nth(2n, cr);
  const realBody = nth(3n, cr);
  const hascon = (al_bool((!(reqs === null))) || (al_bool((!(enss === null))) || al_bool((!(decs === null)))));
  const declRc = (al_truthy(head(sig)) ? xaAirLRetCountFromType(rawret) : null);
  const puniq = (al_truthy(tail(pu)) ? head(pu) : null);
  const deferEns = (
    al_truthy(xaCmodContractsP(mod))
      ? ((!(enss === null)) ? (al_truthy(puniq) ? puniq : al_bool((!(al_equal(declRc, 1n))))) : null)
      : null
  );
  const body = (
    (al_truthy(xaCmodContractsP(mod)) && al_truthy(hascon) && (deferEns === null))
      ? xaWrapContractsMvUq(fname, reqs, enss, decs, realBody, 1n, null, runiq)
      : realBody
  );
  const arity = ((xaRestMarkerIdx(params, 0n) < 0n) ? xaListLen(params) : -1n);
  const v0 = tail(tail(tail(mod)));
  const isnew = al_bool((xaSbGet(fname, al_at(v0, 0n)) === null));
  const nlocs = xaScanDefunLocflag(fname, isloc, al_at(v0, 15n));
  const mod0a0 = xaCmodWithV(mod, mapPut(v0, 15n, nlocs));
  const mod0a = (
    ((isnew === null) || al_truthy(hastyp) || (!(al_equal(rtype, 0n))))
      ? xaScanRecordFntype(fname, ptypes, rtype, hastyp, mod0a0)
      : mod0a0
  );
  const mod0r = (
    (al_truthy(isnew) && al_equal(rtype, 0n))
      ? mod0a
      : xaScanRecordRawI64Fn(fname, realBody, rtype, mod0a)
  );
  const mod0gt = (
    (al_truthy(isnew) && (fntparams === null))
      ? mod0r
      : xaScanRecordFntparams(fname, fntparams, mod0r)
  );
  const mod0g = (
    (al_truthy(isnew) && (fneffparams === null) && (fneffdecl === null))
      ? mod0gt
      : xaScanRecordFneff(fname, fneffparams, fneffdecl, mod0gt)
  );
  const mod0gr = xaScanRecordRest(fname, nth(2n, f), mod0g);
  const mod0b = xaScanRecordRawFntype(fname, rawptypes, rawret, head(sig), mod0gr);
  const mod0f = (
    (al_truthy(hastyp) || al_truthy(head(sig)))
      ? xaScanRecordFfiRawFntype(fname, rawptypes, rawret, head(sig), mod0b)
      : mod0b
  );
  const mod0t = (
    (al_truthy(isnew) && (head(sig) === null))
      ? mod0f
      : xaScanRecordDeclaredRetcnt(fname, head(sig), rawret, mod0f)
  );
  const mod0p = (
    (al_truthy(isnew) && (deferEns === null))
      ? mod0t
      : xaScanRecordPendingContract(fname, (al_truthy(deferEns) ? [reqs, enss, decs, puniq, runiq] : null), mod0t)
  );
  const mod0 = xaScanRecordFnmeta(fname, cons(tail(pu), head(pu)), runiq, cspec, mod0p);
  const hit = xaSbGet(fname, xaCmodXcmfuns(mod0));
  if ((al_bool((hit === null)) === null)) {
    return xaScanDefunUpdate(fname, tail(hit), arity, params, body, rem, mod0);
  } else {
    const pair = xaCmodNextId(mod0);
    const fid = head(pair);
    const mod2 = tail(pair);
    const rec = [fid, arity, params, body];
    const v2 = tail(tail(tail(mod2)));
    const nfuns = xaSbPut(fname, rec, al_at(v2, 0n));
    const __th_1 = 1n;
    const __th_2 = al_at(v2, __th_1);
    const __th_3 = cons(fname, __th_2);
    const __th_4 = mapPut(mapPut(v2, 0n, nfuns), 1n, __th_3);
    const __th_5 = xaCmodWithV(mod2, __th_4);
    return xaScanTopRaw(rem, __th_5);
  }
}

/** Updates the module's local-function visibility table (`xcmlocals`) for `defun` vs `defun-local`. */
export function xaScanDefunLocflag(fname: unknown, isloc: unknown, locs: unknown): unknown {
  if (al_truthy(isloc)) {
    return xaSbPut(fname, true, locs);
  } else {
    return xaSbPut(fname, null, locs);
  }
}

/** Updates an already-registered function's arity, params, and body in place while preserving its assigned function id. */
export function xaScanDefunUpdate(fname: unknown, oldrec: unknown, arity: unknown, params: unknown, body: unknown, rem: unknown, mod: unknown): unknown {
  const fid = head(oldrec);
  const rec = [fid, arity, params, body];
  const v = tail(tail(tail(mod)));
  const __th_1 = 0n;
  const __th_2 = al_at(v, __th_1);
  const __th_3 = xaSbPut(fname, rec, __th_2);
  const __th_4 = mapPut(v, 0n, __th_3);
  const __th_5 = xaCmodWithV(mod, __th_4);
  return xaScanTopRaw(rem, __th_5);
}

/** Rejects `defvar` during top-level scanning because Alien enforces strict purity. */
export function xaScanDefvar(f: unknown, rem: unknown, mod: unknown): unknown {
  throw new Error("Pure error: Alien is strictly pure; defvar is not supported");
}

/** Inserts a list of symbols (by string name) into a lexical-binding AVL set. */
export function xaSymSetAddList(syms: unknown, set_2: unknown): unknown {
  if ((syms === null)) {
    return set_2;
  } else {
    const nm = al_str(head(syms));
    return xaSymSetAddList(tail(syms), xaAvlPut(nm, true, set_2));
  }
}

/** Extracts the ordered list of variable symbols from a `let`/`let*` binding list. */
export function xaLetBindNames(bnds: unknown, acc: unknown): unknown {
  if ((bnds === null)) {
    return reverse(acc);
  } else {
    const b = head(bnds);
    return xaLetBindNames(tail(bnds), cons(head(b), acc));
  }
}

/** Pushes expressions paired with their active lexical bound-var set onto an explicit analysis stack. */
export function xaPushExprsWith(bnd: unknown, stk: unknown, xs: unknown): unknown {
  if ((xs === null)) {
    return stk;
  } else {
    const item = cons(head(xs), bnd);
    return xaPushExprsWith(bnd, cons(item, stk), tail(xs));
  }
}

/** Pushes `let` initializer RHS expressions paired with the outer lexical scope onto an analysis stack. */
export function xaPushLetRhss(bnds: unknown, bnd: unknown, stk: unknown): unknown {
  if ((bnds === null)) {
    return stk;
  } else {
    const b = head(bnds);
    const item = cons(nth(1n, b), bnd);
    return xaPushLetRhss(tail(bnds), bnd, cons(item, stk));
  }
}

/** Pushes `let*` initializer RHSs with incrementally extended lexical scope and returns `(final-bnd . stack)`. */
export function xaPushLetstar(bnds: unknown, bnd: unknown, stk: unknown): unknown {
  if ((bnds === null)) {
    return cons(bnd, stk);
  } else {
    const b = head(bnds);
    const item = cons(nth(1n, b), bnd);
    const nbnd = xaAvlPut(al_str(head(b)), true, bnd);
    return xaPushLetstar(tail(bnds), nbnd, cons(item, stk));
  }
}

/** Pushes all test and body expressions of `cond` clauses onto an analysis stack under `bnd`. */
export function xaPushCondClauses(cls: unknown, bnd: unknown, stk: unknown): unknown {
  if ((cls === null)) {
    return stk;
  } else {
    const __th_1 = cls;
    const __th_2 = head(__th_1);
    const __th_3 = xaPushExprsWith(bnd, stk, __th_2);
    return xaPushCondClauses(tail(cls), bnd, __th_3);
  }
}

/** Explicit-stack free-variable collector returning `(free-set . ordered-free-names)` for closure capture analysis. */
export function xaFreeVarsLoop(stk: unknown, outer: unknown, fset: unknown, forder: unknown): unknown {
  if ((stk === null)) {
    return cons(fset, reverse(forder));
  } else {
    const top = head(stk);
    const rem = tail(stk);
    const expr = head(top);
    const bnd = tail(top);
    if (symbolp(expr)) {
      return xaFreeVarSym(al_str(expr), bnd, rem, outer, fset, forder);
    } else if ((pairp(expr) === null)) {
      return xaFreeVarsLoop(rem, outer, fset, forder);
    } else {
      const hd = head(expr);
      const args = tail(expr);
      if (symbolp(hd)) {
        return xaFreeVarForm(al_str(hd), args, bnd, rem, outer, fset, forder);
      } else {
        const s1 = xaPushExprsWith(bnd, rem, expr);
        return xaFreeVarsLoop(s1, outer, fset, forder);
      }
    }
  }
}

/** Records a symbol as free if unbound locally (ignoring unshadowed `t`/`nil` constants) and not yet collected. */
export function xaFreeVarSym(nm: unknown, bnd: unknown, rem: unknown, outer: unknown, fset: unknown, forder: unknown): unknown {
  if ((al_bool((xaSbHasP(nm, bnd) === null)) === null)) {
    return xaFreeVarsLoop(rem, outer, fset, forder);
  } else if (((al_equal(nm, "t") || al_equal(nm, "nil")) && (xaSbHasP(nm, outer) === null))) {
    return xaFreeVarsLoop(rem, outer, fset, forder);
  } else if ((al_bool((xaSbHasP(nm, fset) === null)) === null)) {
    return xaFreeVarsLoop(rem, outer, fset, forder);
  } else {
    const nfset = xaAvlPut(nm, true, fset);
    return xaFreeVarsLoop(rem, outer, nfset, cons(nm, forder));
  }
}

/** Pushes `case` clause bodies onto the free-variable analysis stack while skipping literal keys. */
export function xaPushCaseClauses(cls: unknown, bnd: unknown, stk: unknown): unknown {
  if ((cls === null)) {
    return stk;
  } else {
    const __th_1 = cls;
    const __th_2 = head(__th_1);
    const __th_3 = tail(__th_2);
    const __th_4 = xaPushExprsWith(bnd, stk, __th_3);
    return xaPushCaseClauses(tail(cls), bnd, __th_4);
  }
}

/**
 * Special-form dispatcher for explicit-stack free-variable analysis across `let*`, `mv-let`, `lambda`,
 * `case`, and calls.
 */
export function xaFreeVarForm(hname: unknown, args: unknown, bnd: unknown, rem: unknown, outer: unknown, fset: unknown, forder: unknown): unknown {
  if ((al_equal(hname, "quote") || al_equal(hname, "__xa_vec_lit"))) {
    return xaFreeVarsLoop(rem, outer, fset, forder);
  } else if (al_equal(hname, "let")) {
    return xaFreeVarLet(args, bnd, rem, outer, fset, forder);
  } else if (al_equal(hname, "let*")) {
    return xaFreeVarLetstar(args, bnd, rem, outer, fset, forder);
  } else if (al_equal(hname, "mv-let")) {
    return xaFreeVarMvlet(args, bnd, rem, outer, fset, forder);
  } else if (al_equal(hname, "lambda")) {
    return xaFreeVarLambda(args, bnd, rem, outer, fset, forder);
  } else if (al_equal(hname, "cond")) {
    return xaFreeVarsLoop(xaPushCondClauses(args, bnd, rem), outer, fset, forder);
  } else if (al_equal(hname, "case")) {
    return xaFreeVarCase(args, bnd, rem, outer, fset, forder);
  } else if (al_equal(hname, "__xa_setq")) {
    return xaFreeVarSetq(args, bnd, rem, outer, fset, forder);
  } else if (al_equal(hname, "__xa_uniq")) {
    return xaFreeVarsLoop(xaPushExprsWith(bnd, rem, (pairp(tail(args)) ? [nth(1n, args)] : null)), outer, fset, forder);
  } else if ((al_equal(hname, "if") ||
    al_equal(hname, "and") ||
    al_equal(hname, "or") ||
    al_equal(hname, "progn") ||
    al_equal(hname, "__xa_while") ||
    al_equal(hname, "catch-return") ||
    al_equal(hname, "return-val") ||
    al_equal(hname, "values") ||
    al_equal(hname, "with-arena"))) {
    return xaFreeVarsLoop(xaPushExprsWith(bnd, rem, args), outer, fset, forder);
  } else {
    const s1 = xaPushExprsWith(bnd, rem, args);
    const hsym = stringToSymbol(hname);
    const hpair = cons(hsym, bnd);
    const s2 = cons(hpair, s1);
    return xaFreeVarsLoop(s2, outer, fset, forder);
  }
}

/** Free-variable step for `mv-let`: analyzes producer in outer scope and body with bound multi-value vars added. */
export function xaFreeVarMvlet(args: unknown, bnd: unknown, rem: unknown, outer: unknown, fset: unknown, forder: unknown): unknown {
  const vars = xaPureParamNames(head(args), null);
  const prod = nth(1n, args);
  const body = tail(tail(args));
  const s1 = cons(cons(prod, bnd), rem);
  const nbnd = xaSymSetAddList(vars, bnd);
  const s2 = xaPushExprsWith(nbnd, s1, body);
  return xaFreeVarsLoop(s2, outer, fset, forder);
}

/** Free-variable step for `case`: queues scrutinee and all clause bodies under `bnd`. */
export function xaFreeVarCase(args: unknown, bnd: unknown, rem: unknown, outer: unknown, fset: unknown, forder: unknown): unknown {
  const keye = head(args);
  const cls = tail(args);
  const s1 = cons(cons(keye, bnd), rem);
  const s2 = xaPushCaseClauses(cls, bnd, s1);
  return xaFreeVarsLoop(s2, outer, fset, forder);
}

/** Free-variable step for `let`: analyzes initializers in outer scope and body with all bound names added. */
export function xaFreeVarLet(args: unknown, bnd: unknown, rem: unknown, outer: unknown, fset: unknown, forder: unknown): unknown {
  const bnds = head(args);
  const body = tail(args);
  const s1 = xaPushLetRhss(bnds, bnd, rem);
  const bnames = xaLetBindNames(bnds, null);
  const nbnd = xaSymSetAddList(bnames, bnd);
  const s2 = xaPushExprsWith(nbnd, s1, body);
  return xaFreeVarsLoop(s2, outer, fset, forder);
}

/** Free-variable step for `let*`: analyzes initializers sequentially and body in the final extended scope. */
export function xaFreeVarLetstar(args: unknown, bnd: unknown, rem: unknown, outer: unknown, fset: unknown, forder: unknown): unknown {
  const bnds = head(args);
  const body = tail(args);
  const res = xaPushLetstar(bnds, bnd, rem);
  const nbnd = head(res);
  const s1 = tail(res);
  const s2 = xaPushExprsWith(nbnd, s1, body);
  return xaFreeVarsLoop(s2, outer, fset, forder);
}

/** Free-variable step for nested `lambda`: extends `bnd` with its parameters before queueing its body. */
export function xaFreeVarLambda(args: unknown, bnd: unknown, rem: unknown, outer: unknown, fset: unknown, forder: unknown): unknown {
  const lh = xaParseLambdaHdr(args);
  const ps = nth(1n, lh);
  const body = nth(4n, lh);
  const nbnd = xaSymSetAddList(ps, bnd);
  const s1 = xaPushExprsWith(nbnd, rem, body);
  return xaFreeVarsLoop(s1, outer, fset, forder);
}

/** Free-variable step for `__xa_setq`: treats both target variable and RHS expression as variable references. */
export function xaFreeVarSetq(args: unknown, bnd: unknown, rem: unknown, outer: unknown, fset: unknown, forder: unknown): unknown {
  const v = head(args);
  const rhs = nth(1n, args);
  const s1 = cons(cons(rhs, bnd), rem);
  const s2 = cons(cons(v, bnd), s1);
  return xaFreeVarsLoop(s2, outer, fset, forder);
}

/** Explicit-stack scan collecting mutated (`__xa_setq`) and closure-captured variable sets within a function body. */
export function xaScanMutcapLoop(stk: unknown, mset: unknown, cset: unknown): unknown {
  if ((stk === null)) {
    return cons(mset, cset);
  } else {
    const top = head(stk);
    const rem = tail(stk);
    const expr = head(top);
    const outer = tail(top);
    if ((pairp(expr) === null)) {
      return xaScanMutcapLoop(rem, mset, cset);
    } else {
      const hd = head(expr);
      const args = tail(expr);
      if ((symbolp(hd) === null)) {
        return xaScanMutcapLoop(xaPushExprsWith(outer, rem, expr), mset, cset);
      } else {
        switch (hd) {
          case sym("quote"):
          {
            return xaScanMutcapLoop(rem, mset, cset);
          }
          case sym("lambda"):
          {
            return xaScanMcLam(args, outer, rem, mset, cset);
          }
          case sym("let"):
          {
            return xaScanMcLet(args, outer, rem, mset, cset);
          }
          case sym("let*"):
          {
            return xaScanMcLetstar(args, outer, rem, mset, cset);
          }
          case sym("mv-let"):
          {
            const nouter = xaSymSetAddList(xaPureParamNames(head(args), null), outer);
            const s1 = xaPushExprsWith(nouter, rem, tail(tail(args)));
            return xaScanMutcapLoop(cons(cons(nth(1n, args), outer), s1), mset, cset);
          }
          case sym("cond"):
          {
            return xaScanMcCond(args, outer, rem, mset, cset);
          }
          case sym("case"):
          {
            return xaScanMcCase(args, outer, rem, mset, cset);
          }
          default:
          {
            const hname = al_str(hd);
            if (((al_len(hname) > 0n) && (al_at(hname, 0n) === 95n))) {
              if (al_equal(hname, "__xa_vec_lit")) {
                return xaScanMutcapLoop(rem, mset, cset);
              } else if (al_equal(hname, "__xa_setq")) {
                return xaScanMcSetq(args, outer, rem, mset, cset);
              } else {
                return xaScanMutcapLoop(xaPushExprsWith(outer, rem, args), mset, cset);
              }
            } else {
              return xaScanMutcapLoop(xaPushExprsWith(outer, rem, args), mset, cset);
            }
          }
        }
      }
    }
  }
}

/** Mutated/captured scan step for `case`, queueing scrutinee and clause bodies. */
export function xaScanMcCase(args: unknown, outer: unknown, rem: unknown, mset: unknown, cset: unknown): unknown {
  const s1 = cons(cons(head(args), outer), rem);
  return xaScanMcCaseCls(tail(args), outer, s1, mset, cset);
}

/** Queues every `case` clause body onto the mutated/captured scan worklist. */
export function xaScanMcCaseCls(cls: unknown, outer: unknown, rem: unknown, mset: unknown, cset: unknown): unknown {
  if ((cls === null)) {
    return xaScanMutcapLoop(rem, mset, cset);
  } else {
    const cl = head(cls);
    const s1 = xaPushExprsWith(outer, rem, tail(cl));
    return xaScanMcCaseCls(tail(cls), outer, s1, mset, cset);
  }
}

/** Records an `__xa_setq` target variable in the mutated-variables set and queues its RHS. */
export function xaScanMcSetq(args: unknown, outer: unknown, rem: unknown, mset: unknown, cset: unknown): unknown {
  const vname = al_str(head(args));
  const nmset = xaAvlPut(vname, true, mset);
  return xaScanMutcapLoop(cons(cons(nth(1n, args), outer), rem), nmset, cset);
}

/** Records a nested `lambda`'s outer free variables in the captured set and continues scanning its body. */
export function xaScanMcLam(args: unknown, outer: unknown, rem: unknown, mset: unknown, cset: unknown): unknown {
  const lh = xaParseLambdaHdr(args);
  const ps = nth(1n, lh);
  const body = nth(4n, lh);
  const bnd = xaSymSetAddList(ps, null);
  const fstk = xaPushExprsWith(bnd, null, body);
  const fres = xaFreeVarsLoop(fstk, outer, null, null);
  const ncset = xaAddNamesToSet(tail(fres), cset);
  const nouter = xaSymSetAddList(ps, outer);
  return xaScanMutcapLoop(xaPushExprsWith(nouter, rem, body), mset, ncset);
}

/** Inserts a list of variable-name strings into an AVL set. */
export function xaAddNamesToSet(names: unknown, set_2: unknown): unknown {
  if ((names === null)) {
    return set_2;
  } else {
    return xaAddNamesToSet(tail(names), xaAvlPut(head(names), true, set_2));
  }
}

/** Mutated/captured scan step for `let` tracking outer lexical scope across RHSs and body. */
export function xaScanMcLet(args: unknown, outer: unknown, rem: unknown, mset: unknown, cset: unknown): unknown {
  const bnds = head(args);
  const body = tail(args);
  const s1 = xaPushLetRhss(bnds, outer, rem);
  const nouter = xaSymSetAddList(xaLetBindNames(bnds, null), outer);
  return xaScanMutcapLoop(xaPushExprsWith(nouter, s1, body), mset, cset);
}

/** Mutated/captured scan step for `let*` extending outer scope sequentially across bindings. */
export function xaScanMcLetstar(args: unknown, outer: unknown, rem: unknown, mset: unknown, cset: unknown): unknown {
  const bnds = head(args);
  const body = tail(args);
  const res = xaPushLetstar(bnds, outer, rem);
  return xaScanMutcapLoop(xaPushExprsWith(head(res), tail(res), body), mset, cset);
}

/** Pushes all binding RHS expressions of a well-formed `let` onto a flat analysis stack. */
export function xaPushMcRhss(bnds: unknown, stk: unknown): unknown {
  if ((bnds === null)) {
    return stk;
  } else {
    const b = head(bnds);
    return xaPushMcRhss(tail(bnds), cons(nth(1n, b), stk));
  }
}

/** Malformed-tolerant helper pushing binding RHSs of `(var init)` pairs onto a flat analysis stack. */
export function xaPushMcRhssSafe(bnds: unknown, stk: unknown): unknown {
  if ((pairp(bnds) === null)) {
    return stk;
  } else {
    const b = head(bnds);
    const ns = ((pairp(b) && pairp(tail(b))) ? cons(nth(1n, b), stk) : stk);
    return xaPushMcRhssSafe(tail(bnds), ns);
  }
}

/** Queues all expressions in `cond` clauses onto the mutated/captured scan stack. */
export function xaScanMcCond(cls: unknown, outer: unknown, rem: unknown, mset: unknown, cset: unknown): unknown {
  if ((cls === null)) {
    return xaScanMutcapLoop(rem, mset, cset);
  } else {
    const cl = head(cls);
    const s1 = xaPushExprsWith(outer, rem, cl);
    return xaScanMcCond(tail(cls), outer, s1, mset, cset);
  }
}

/** Computes the AVL intersection of a key list against a second AVL set (used to detect mutated captures). */
export function xaIntersectSets(names: unknown, s2: unknown, acc: unknown): unknown {
  if ((names === null)) {
    return acc;
  } else {
    const nm = head(names);
    if ((al_bool((xaSbHasP(nm, s2) === null)) === null)) {
      return xaIntersectSets(tail(names), s2, xaAvlPut(nm, true, acc));
    } else {
      return xaIntersectSets(tail(names), s2, acc);
    }
  }
}

/** Explicit-stack traversal collecting all keys from an AVL tree without recursion depth risk. */
export function xaAvlKeysStk(stk: unknown, acc: unknown): unknown {
  if ((stk === null)) {
    return acc;
  } else {
    const tr = head(stk);
    const rem = tail(stk);
    if ((tr === null)) {
      return xaAvlKeysStk(rem, acc);
    } else {
      return xaAvlKeysStk(rem, xaRevPrepend(mapKeys(tr), acc));
    }
  }
}

/**
 * Analyzes a function body for mutations and captures, rejecting any mutated-and-captured variable
 * (`TAG_CELL` forbidden).
 */
export function xaAnalyzeFnBodyWith(params: unknown, body: unknown): unknown {
  const outer0 = xaSymSetAddList(params, null);
  const res = xaScanMutcapLoop(xaPushExprsWith(outer0, null, body), null, null);
  const mset = head(res);
  const cset = tail(res);
  if (((mset === null) || (cset === null))) {
    return [null, cset, mset];
  } else {
    const ckeys = mapKeys(cset);
    const boxed = xaIntersectSets(ckeys, mset, null);
    if ((boxed === null)) {
      return [null, cset, mset];
    } else {
      throw new Error("Pure error: TAG_CELL mutable closure box is not supported");
    }
  }
}

/** Converts a list of formal parameter symbols into an ordered list of parameter name strings. */
export function xaParamNamesList(params: unknown, acc: unknown): unknown {
  if ((params === null)) {
    return reverse(acc);
  } else {
    return xaParamNamesList(tail(params), cons(al_str(head(params)), acc));
  }
}

/** Linear string membership test used by capability allowlists and stdlib shadow detection. */
export function xaStrInListP(s: string, xs: XaCompAnaStrList): boolean {
  if ((xs === null)) {
    return null;
  } else if (al_equal(s, head(xs))) {
    return true;
  } else {
    return xaStrInListP(s, tail(xs));
  }
}

/**
 * Maps a builtin (or `__xa_b_` alias) to its required static capability (`io`, `fs-ro`, `fs-rw`, `net`,
 * `exec`, `actors`, `jit`, `try`).
 */
export function xaOpRequiredCap(hname0: unknown): unknown {
  const nm = xaBiName(hname0);
  const n = al_len(nm);
  if ((n < 4n)) {
    return null;
  } else {
    switch (al_at(nm, 0n)) {
      case 95n:
      {
        if ((al_equal(nm, "__xa_recv_stash_take") ||
          al_equal(nm, "__xa_recv_stash_put") ||
          al_equal(nm, "__xa_recv_deadline") ||
          al_equal(nm, "__xa_recv_mbox_raw"))) {
          return "actors";
        } else if (al_equal(nm, "__xa_ffi_cb")) {
          return "ffi";
        } else {
          return null;
        }
      }
      case 97n:
      {
        if (al_equal(nm, "append-file")) {
          return "fs-rw";
        } else {
          return null;
        }
      }
      case 98n:
      {
        if (al_equal(nm, "bytes-write-file")) {
          return "fs-rw";
        } else {
          return null;
        }
      }
      case 99n:
      {
        if (al_equal(nm, "cli-args")) {
          return "io";
        } else {
          return null;
        }
      }
      case 102n:
      {
        if ((al_equal(nm, "ffi-ptr-add") ||
          al_equal(nm, "ffi-read-bytes") ||
          al_equal(nm, "ffi-write-bytes") ||
          al_equal(nm, "ffi-read-str") ||
          al_equal(nm, "ffi-read-cstr") ||
          al_equal(nm, "ffi-read-i64") ||
          al_equal(nm, "ffi-write-i64") ||
          al_equal(nm, "ffi-read-f64") ||
          al_equal(nm, "ffi-write-f64") ||
          al_equal(nm, "ffi-alloc-buf") ||
          al_equal(nm, "ffi-free-buf") ||
          al_equal(nm, "ffi-read-u8") ||
          al_equal(nm, "ffi-write-u8") ||
          al_equal(nm, "ffi-memcpy") ||
          al_equal(nm, "ffi-copy-at") ||
          al_equal(nm, "ffi-memset") ||
          al_equal(nm, "ffi-find-json-special") ||
          al_equal(nm, "ffi-skip-json-ws") ||
          al_equal(nm, "ffi-span-eq") ||
          al_equal(nm, "ffi-scan-copy-json-str") ||
          al_equal(nm, "ffi-parse-i64-to") ||
          al_equal(nm, "ffi-parse-f64-to") ||
          al_equal(nm, "ffi-read-f64-vec") ||
          al_equal(nm, "ffi-read-f64-vec-into!") ||
          al_equal(nm, "ffi-write-f64-vec") ||
          al_equal(nm, "ffi-read-i64-vec") ||
          al_equal(nm, "ffi-write-i64-vec") ||
          al_equal(nm, "ffi-f64-dot-ptr") ||
          al_equal(nm, "ffi-f64-dot-norm-ptr"))) {
          return "ffi";
        } else if ((al_equal(nm, "fd-pread") ||
          al_equal(nm, "fd-pread-u8") ||
          al_equal(nm, "fd-size") ||
          al_equal(nm, "fd-mmap-ro") ||
          al_equal(nm, "fd-munmap") ||
          al_equal(nm, "fd-mmap-len") ||
          al_equal(nm, "fd-mmap-read-u8") ||
          al_equal(nm, "fd-mmap-read-i64") ||
          al_equal(nm, "fd-mmap-read-i64-vec") ||
          al_equal(nm, "fd-mmap-read-f64-vec"))) {
          return "fs-ro";
        } else if ((al_equal(nm, "fd-open") ||
          al_equal(nm, "fd-close") ||
          al_equal(nm, "fd-pwrite") ||
          al_equal(nm, "fd-write-append") ||
          al_equal(nm, "fd-pwrite-u8") ||
          al_equal(nm, "fd-fdatasync") ||
          al_equal(nm, "fd-ftruncate") ||
          al_equal(nm, "fd-fsync-dir") ||
          al_equal(nm, "fd-flock"))) {
          return "fs-rw";
        } else {
          return null;
        }
      }
      case 109n:
      {
        if (al_equal(nm, "mmap-file")) {
          return "fs-ro";
        } else if (al_equal(nm, "make-pid")) {
          return "net";
        } else if (al_equal(nm, "monitor")) {
          return "actors";
        } else {
          return null;
        }
      }
      case 110n:
      {
        if ((al_equal(nm, "node-listen") || al_equal(nm, "node-connect"))) {
          return "net";
        } else {
          return null;
        }
      }
      case 112n:
      {
        if ((al_equal(nm, "print") || al_equal(nm, "print-err"))) {
          return "io";
        } else if (al_equal(nm, "pmap")) {
          return "actors";
        } else if ((al_equal(nm, "proc-spawn") ||
          al_equal(nm, "proc-write") ||
          al_equal(nm, "proc-read-line") ||
          al_equal(nm, "proc-wait"))) {
          return "exec";
        } else {
          return null;
        }
      }
      case 114n:
      {
        if (al_equal(nm, "read-line")) {
          return "io";
        } else if (al_equal(nm, "read-file")) {
          return "fs-ro";
        } else if ((al_equal(nm, "recv") || al_equal(nm, "recv-timeout"))) {
          return "actors";
        } else {
          return null;
        }
      }
      case 115n:
      {
        if ((al_equal(nm, "sys-argv") || al_equal(nm, "sys-time-ns"))) {
          return "io";
        } else if (al_equal(nm, "sys-fd-read-bytes")) {
          return "io+fs-ro";
        } else if (al_equal(nm, "sys-fd-write-bytes")) {
          return "io+fs-rw";
        } else if ((al_equal(nm, "sys-fd-read-ptr") ||
          al_equal(nm, "sys-fd-read-exact-ptr") ||
          al_equal(nm, "sys-fd-write-ptr"))) {
          return "io+ffi";
        } else if ((al_equal(nm, "sys-stat") ||
          al_equal(nm, "sys-readdir") ||
          al_equal(nm, "sys-lstat") ||
          al_equal(nm, "sys-readlink") ||
          al_equal(nm, "sys-getcwd") ||
          al_equal(nm, "sys-random-bytes"))) {
          return "fs-ro";
        } else if ((al_equal(nm, "sys-mkdir") || al_equal(nm, "sys-rename") || al_equal(nm, "sys-unlink"))) {
          return "fs-rw";
        } else if (al_equal(nm, "sys-exec")) {
          return "exec";
        } else if ((al_equal(nm, "spawn") || al_equal(nm, "self") || al_equal(nm, "send"))) {
          return "actors";
        } else if ((al_equal(nm, "shm-ring-attach") ||
          al_equal(nm, "shm-ring-call") ||
          al_equal(nm, "shm-ring-close"))) {
          return "net";
        } else {
          return null;
        }
      }
      case 117n:
      {
        if ((al_equal(nm, "unix-listen") ||
          al_equal(nm, "unix-accept") ||
          al_equal(nm, "unix-connect") ||
          al_equal(nm, "unix-read-line") ||
          al_equal(nm, "unix-read-line-bounded") ||
          al_equal(nm, "unix-write") ||
          al_equal(nm, "unix-write-bounded") ||
          al_equal(nm, "unix-close"))) {
          return "net";
        } else if ((al_equal(nm, "uring-probe") || al_equal(nm, "uring-batch-pread-u8"))) {
          return "fs-ro";
        } else if (al_equal(nm, "uring-batch-pwrite-sync")) {
          return "fs-rw";
        } else {
          return null;
        }
      }
      case 119n:
      {
        if (al_equal(nm, "write-file")) {
          return "fs-rw";
        } else if (al_equal(nm, "write-stdout")) {
          return "io";
        } else {
          return null;
        }
      }
      case 120n:
      {
        if (al_equal(nm, "xa-try")) {
          return "try";
        } else if (al_equal(nm, "xa-write-elf-raw")) {
          return "fs-rw";
        } else if ((al_equal(nm, "xa-jit-call") ||
          al_equal(nm, "xa-jit-sandbox") ||
          al_equal(nm, "xa-jit-sandbox-stats") ||
          al_equal(nm, "xa-jit-sandbox-isolated"))) {
          return "jit";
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
}

/** Literal stdio fd test for a raw-fd byte builtin call: the first argument is the fixnum 0, 1 or 2. */
export function xaOpStdioFdLitP(args: unknown): unknown {
  return (
    pairp(args)
      ? (() => {
        const a = head(args);
        return (
          numberp(a) &&
          (al_bool((!f64p(a))) && (al_equal(a, 0n) || (al_equal(a, 1n) || al_equal(a, 2n))))
        );
      })()
      : null
  );
}

/** Whether `(nm . args)` is a `sys-fd-read-bytes` / `sys-fd-write-bytes` call on a literal stdin, stdout or stderr fd. */
export function xaOpStdioFdCallP(nm: unknown, args: unknown): unknown {
  return (
    (al_equal(nm, "sys-fd-read-bytes") || al_equal(nm, "sys-fd-write-bytes"))
      ? xaOpStdioFdLitP(args)
      : null
  );
}

/**
 * Call-site capability of builtin `hname0` on `args`: a raw-fd byte call on a literal stdio fd needs only `io`; any other
 * call or first-class reference keeps `xa-op-required-cap` (`io+fs-ro` / `io+fs-rw` contain `io`, so -O2 only weakens it).
 */
export function xaOpCallRequiredCap(hname0: unknown, args: unknown): unknown {
  if (al_truthy(xaOpStdioFdCallP(xaBiName(hname0), args))) {
    return "io";
  } else {
    return xaOpRequiredCap(hname0);
  }
}

/**
 * A sandbox can never be granted "jit" or "ffi" (both escape sandbox containment), nor an unknown or internal composite
 * token (`io+ffi`): only the single capability names the Tier-1 runtime parser (rt_sb_parse_cap_tok) grants survive.
 */
export function xaCapsDropJit(xs: XaCompAnaStrList, acc: XaCompAnaStrList): XaCompAnaStrList {
  if ((xs === null)) {
    return reverse(acc);
  } else if ((al_equal(head(xs), "jit") ||
    al_equal(head(xs), "ffi") ||
    (!al_truthy(xaCapNameValidP(head(xs)))))) {
    return xaCapsDropJit(tail(xs), acc);
  } else {
    return xaCapsDropJit(tail(xs), cons(head(xs), acc));
  }
}

/**
 * Checks whether a required capability is granted by an allowlist, including hierarchy rules (`fs` implies
 * `fs-ro`/`fs-rw`). A composite requirement (`io+ffi`, `io+fs-ro`, `io+fs-rw`) is always split into its parts first, so a
 * literal composite token in a caller-supplied allowlist (an `xa-jit-sandbox` caps string) never grants it.
 */
export function xaCapAllowedP(reqcap: string, allowedList: XaCompAnaStrList): boolean {
  if (al_equal(reqcap, "io+ffi")) {
    return (al_truthy(xaStrInListP("io", allowedList)) ? xaStrInListP("ffi", allowedList) : null);
  } else if (al_equal(reqcap, "io+fs-ro")) {
    return (
      al_truthy(xaStrInListP("io", allowedList))
        ? al_or(
          xaStrInListP("fs-ro", allowedList),
          () => al_or(xaStrInListP("fs", allowedList), () => xaStrInListP("fs-rw", allowedList))
        )
        : null
    );
  } else if (al_equal(reqcap, "io+fs-rw")) {
    return (
      al_truthy(xaStrInListP("io", allowedList))
        ? al_or(xaStrInListP("fs-rw", allowedList), () => xaStrInListP("fs", allowedList))
        : null
    );
  } else if (al_truthy(xaStrInListP(reqcap, allowedList))) {
    return true;
  } else if (al_equal(reqcap, "fs-ro")) {
    return al_or(xaStrInListP("fs", allowedList), () => xaStrInListP("fs-rw", allowedList));
  } else if (al_equal(reqcap, "fs-rw")) {
    return xaStrInListP("fs", allowedList);
  } else {
    return (
      al_equal(reqcap, "fs")
        ? (al_truthy(xaStrInListP("fs-ro", allowedList)) ? xaStrInListP("fs-rw", allowedList) : null)
        : null
    );
  }
}

/** Tail-recursive splitter breaking a comma-delimited `--caps` string into non-empty capability tokens. */
export function xaSplitCommaLoop(s: string, n: bigint, start: bigint, i: bigint, acc: XaCompAnaStrList): XaCompAnaStrList {
  if ((i >= n)) {
    const part = al_sub(s, start, n);
    if ((al_len(part) > 0n)) {
      return reverse(cons(part, acc));
    } else {
      return reverse(acc);
    }
  } else if ((al_at(s, i) === 44n)) {
    const part = al_sub(s, start, i);
    const nacc = ((al_len(part) > 0n) ? cons(part, acc) : acc);
    return xaSplitCommaLoop(s, n, (i + 1n), (i + 1n), nacc);
  } else {
    return xaSplitCommaLoop(s, n, start, (i + 1n), acc);
  }
}

/** Splits a comma-separated capability specification string into a list of capability names. */
export function xaSplitComma(s: string): XaCompAnaStrList {
  return xaSplitCommaLoop(s, al_len(s), 0n, 0n, null);
}

/** Converts a list of capability symbols or strings into plain strings. */
export function xaCapsToStrs(xs: unknown, acc: XaCompAnaStrList): XaCompAnaStrList {
  if ((xs === null)) {
    return reverse(acc);
  } else {
    const x = head(xs);
    const s = (stringp(x) ? x : al_str(x));
    return xaCapsToStrs(tail(xs), cons(s, acc));
  }
}

/** Parses a `--caps` flag (`all`/`*` -> nil unchecked, `none`/`""` -> `(t)`, or allowlist `(t . caps)`). */
export function xaParseCapsSpec(caps: unknown): unknown {
  if ((caps === null)) {
    return cons(true, null);
  } else if ((stringp(caps) || symbolp(caps))) {
    const s = (stringp(caps) ? caps : al_str(caps));
    if ((al_equal(s, "all") || al_equal(s, "*"))) {
      return null;
    } else if ((al_equal(s, "") || al_equal(s, "none"))) {
      return cons(true, null);
    } else {
      return cons(true, xaSplitComma(s));
    }
  } else if (pairp(caps)) {
    const lst = xaCapsToStrs(caps, null);
    if ((pairp(lst) && (tail(lst) === null))) {
      const s0 = head(lst);
      if ((al_equal(s0, "all") || al_equal(s0, "*"))) {
        return null;
      } else if ((al_equal(s0, "") || al_equal(s0, "none"))) {
        return cons(true, null);
      } else {
        return cons(true, lst);
      }
    } else {
      return cons(true, lst);
    }
  } else {
    return cons(true, null);
  }
}

/**
 * "all" / "*" parse to nil (= no static checks); for a sandbox they become an explicit allow-list that
 * still omits "jit", so the static check rejects xa-jit-call / xa-jit-sandbox(-stats) under every caps value.
 * The defmacro expander's `xa-macro-scratch-caps` also grants nothing but tags the spec (car `'xa-macro-scratch`).
 */
export function xaSandboxCapsSpec(caps: unknown): unknown {
  if (al_truthy(xaMacroScratchCapsP(caps))) {
    return [sym("xa-macro-scratch")];
  } else {
    const cspec = xaParseCapsSpec(caps);
    if ((cspec === null)) {
      return cons(true, ["io", "fs-ro", "fs", "net", "exec", "actors", "try"]);
    } else {
      return cons(true, xaCapsDropJit(tail(cspec), null));
    }
  }
}

/** Unforgeable compiler-private sentinel closure for defmacro scratch sandbox compiles (never exported). */
// local
function xaMacroScratchSentinel(): unknown {
  return null;
}

/**
 * Returns the unforgeable compiler-private sentinel closure for defmacro scratch sandboxes: the runtime treats
 * non-string/non-list caps as "none" (zero capabilities), and untrusted callers cannot forge `eq` identity with it.
 */
export function xaMacroScratchCaps(): unknown {
  return xaMacroScratchSentinel;
}

/** Recognizes `xa-macro-scratch-caps` by exact static closure pointer identity (`eq`). */
export function xaMacroScratchCapsP(caps: unknown): unknown {
  return al_eq(caps, xaMacroScratchSentinel);
}

/** Extracts bound variable symbols from `let` bindings for lexical shadowing during static capability checking. */
export function xaCapLetNames(bnds: unknown, acc: unknown): unknown {
  if ((bnds === null)) {
    return reverse(acc);
  } else {
    return xaCapLetNames(tail(bnds), cons(xaMacBndVar(head(bnds)), acc));
  }
}

/** Queues `let*` initializer RHSs with incrementally shadowed lexical scope for static capability checking. */
export function xaCapPushLetstar(bnds: unknown, bnd: unknown, stk: unknown): unknown {
  if ((bnds === null)) {
    return cons(bnd, stk);
  } else {
    const b = head(bnds);
    const item = cons(nth(1n, b), bnd);
    const nbnd = xaAvlPut(al_str(xaMacBndVar(b)), true, bnd);
    return xaCapPushLetstar(tail(bnds), nbnd, cons(item, stk));
  }
}

/** Static `--caps` checker step for `let`: checks RHSs in outer scope and body with bound names shadowing builtins. */
export function xaCapCheckLet(args: unknown, bnd: unknown, rem: unknown, allowed: unknown, exts: unknown, fnname: unknown): unknown {
  if ((pairp(args) === null)) {
    return xaCapCheckLoop(rem, allowed, exts, fnname);
  } else {
    const bnds = head(args);
    const body = tail(args);
    const s1 = xaPushLetRhss(bnds, bnd, rem);
    const bnames = xaCapLetNames(bnds, null);
    const nbnd = xaSymSetAddList(bnames, bnd);
    const s2 = xaPushExprsWith(nbnd, s1, body);
    return xaCapCheckLoop(s2, allowed, exts, fnname);
  }
}

/** Static `--caps` checker step for `let*` propagating lexical shadowing across sequential bindings. */
export function xaCapCheckLetstar(args: unknown, bnd: unknown, rem: unknown, allowed: unknown, exts: unknown, fnname: unknown): unknown {
  if ((pairp(args) === null)) {
    return xaCapCheckLoop(rem, allowed, exts, fnname);
  } else {
    const bnds = head(args);
    const body = tail(args);
    const res = xaCapPushLetstar(bnds, bnd, rem);
    const nbnd = head(res);
    const s1 = tail(res);
    const s2 = xaPushExprsWith(nbnd, s1, body);
    return xaCapCheckLoop(s2, allowed, exts, fnname);
  }
}

/** Static `--caps` checker step for `mv-let`, shadowing bound variables inside the body. */
export function xaCapCheckMvlet(args: unknown, bnd: unknown, rem: unknown, allowed: unknown, exts: unknown, fnname: unknown): unknown {
  if (((pairp(args) === null) || (pairp(tail(args)) === null))) {
    return xaCapCheckLoop(rem, allowed, exts, fnname);
  } else {
    const vars = xaPureParamNames(head(args), null);
    const prod = nth(1n, args);
    const body = tail(tail(args));
    const s1 = cons(cons(prod, bnd), rem);
    const nbnd = xaSymSetAddList(vars, bnd);
    const s2 = xaPushExprsWith(nbnd, s1, body);
    return xaCapCheckLoop(s2, allowed, exts, fnname);
  }
}

/** Static `--caps` checker step for `lambda`, shadowing parameter names inside the body. */
export function xaCapCheckLambda(args: unknown, bnd: unknown, rem: unknown, allowed: unknown, exts: unknown, fnname: unknown): unknown {
  if ((pairp(args) === null)) {
    return xaCapCheckLoop(rem, allowed, exts, fnname);
  } else {
    const lh = xaParseLambdaHdr(args);
    const ps = nth(1n, lh);
    const body = nth(4n, lh);
    const nbnd = xaSymSetAddList(ps, bnd);
    const s1 = xaPushExprsWith(nbnd, rem, body);
    return xaCapCheckLoop(s1, allowed, exts, fnname);
  }
}

/** Per-special-form dispatcher for static `--caps` verification; checks call heads as value/op references. */
export function xaCapCheckForm(hd: unknown, hname: unknown, args: unknown, bnd: unknown, rem: unknown, allowed: unknown, exts: unknown, fnname: unknown): unknown {
  if ((al_equal(hname, "quote") || al_equal(hname, "__xa_vec_lit"))) {
    return xaCapCheckLoop(rem, allowed, exts, fnname);
  } else if (al_equal(hname, "let")) {
    return xaCapCheckLet(args, bnd, rem, allowed, exts, fnname);
  } else if (al_equal(hname, "let*")) {
    return xaCapCheckLetstar(args, bnd, rem, allowed, exts, fnname);
  } else if (al_equal(hname, "mv-let")) {
    return xaCapCheckMvlet(args, bnd, rem, allowed, exts, fnname);
  } else if (al_equal(hname, "lambda")) {
    return xaCapCheckLambda(args, bnd, rem, allowed, exts, fnname);
  } else if (al_equal(hname, "cond")) {
    return xaCapCheckLoop(xaPushCondClauses(args, bnd, rem), allowed, exts, fnname);
  } else if (al_equal(hname, "case")) {
    if ((pairp(args) === null)) {
      return xaCapCheckLoop(rem, allowed, exts, fnname);
    } else {
      const s1 = cons(cons(head(args), bnd), rem);
      return xaCapCheckLoop(xaPushCaseClauses(tail(args), bnd, s1), allowed, exts, fnname);
    }
  } else if (al_equal(hname, "__xa_setq")) {
    if (pairp(tail(args))) {
      return xaCapCheckLoop(cons(cons(nth(1n, args), bnd), rem), allowed, exts, fnname);
    } else {
      return xaCapCheckLoop(rem, allowed, exts, fnname);
    }
  } else if (al_equal(hname, "__xa_uniq")) {
    return xaCapCheckLoop(xaPushExprsWith(bnd, rem, (pairp(tail(args)) ? [nth(1n, args)] : null)), allowed, exts, fnname);
  } else if ((al_equal(hname, "if") ||
    al_equal(hname, "and") ||
    al_equal(hname, "or") ||
    al_equal(hname, "progn") ||
    al_equal(hname, "__xa_while") ||
    al_equal(hname, "catch-return") ||
    al_equal(hname, "return-val") ||
    al_equal(hname, "values") ||
    al_equal(hname, "with-arena"))) {
    return xaCapCheckLoop(xaPushExprsWith(bnd, rem, args), allowed, exts, fnname);
  } else if ((al_truthy(xaOpStdioFdCallP(xaBiName(hname), args)) &&
    (al_truthy(xaBiAliasP(hname)) ||
      ((xaSbHasP(hname, bnd) === null) && (xaExternCP(hname, exts) === null))))) {
    if (al_truthy(xaCapAllowedP("io", allowed))) {
      return xaCapCheckLoop(xaPushExprsWith(bnd, rem, args), allowed, exts, fnname);
    } else {
      throw new Error(("Capability error in " + (fnname + (": " + (hname + " requires capability io")))));
    }
  } else {
    const s1 = xaPushExprsWith(bnd, rem, args);
    return xaCapCheckLoop(cons(cons(hd, bnd), s1), allowed, exts, fnname);
  }
}

/**
 * Explicit-stack static `--caps` verifier rejecting any unshadowed reference to a builtin lacking its capability.
 * A name bound by an `(extern-c ...)` of this module (`exts`) is a foreign function, not the builtin it shadows, so
 * it carries no builtin capability here: `xa-check-caps-mod` already gates every `extern-c` module on `ffi`.
 */
export function xaCapCheckLoop(stk: unknown, allowed: unknown, exts: unknown, fnname: unknown): unknown {
  if ((stk === null)) {
    return true;
  } else {
    const top = head(stk);
    const rem = tail(stk);
    const expr = head(top);
    const bnd = tail(top);
    if (symbolp(expr)) {
      const nm = al_str(expr);
      if (((xaSbHasP(nm, bnd) === null) && (xaExternCP(nm, exts) === null))) {
        const rc = xaOpRequiredCap(nm);
        if (((!(rc === null)) && (xaCapAllowedP(rc, allowed) === null))) {
          throw new Error(("Capability error in " + (fnname + (": " + (nm + (" requires capability " + rc))))));
        } else {
          return xaCapCheckLoop(rem, allowed, exts, fnname);
        }
      } else {
        return xaCapCheckLoop(rem, allowed, exts, fnname);
      }
    } else if ((pairp(expr) === null)) {
      return xaCapCheckLoop(rem, allowed, exts, fnname);
    } else {
      const hd = head(expr);
      const args = tail(expr);
      if (symbolp(hd)) {
        return xaCapCheckForm(hd, al_str(hd), args, bnd, rem, allowed, exts, fnname);
      } else {
        return xaCapCheckLoop(xaPushExprsWith(bnd, rem, expr), allowed, exts, fnname);
      }
    }
  }
}

/** Runs static `--caps` verification across every compiled function body in the module. */
export function xaCapCheckFuns(names: unknown, funs: unknown, allowed: unknown, exts: unknown): unknown {
  if ((names === null)) {
    return true;
  } else {
    const fname = head(names);
    const hit = xaSbGet(fname, funs);
    if ((hit === null)) {
      return xaCapCheckFuns(tail(names), funs, allowed, exts);
    } else {
      const frec = tail(hit);
      const params = nth(2n, frec);
      const body = nth(3n, frec);
      const bnd0 = xaSymSetAddList(params, null);
      const stk0 = xaPushExprsWith(bnd0, null, body);
      const ok = xaCapCheckLoop(stk0, allowed, exts, fname);
      if (al_truthy(ok)) {
        return xaCapCheckFuns(tail(names), funs, allowed, exts);
      } else {
        return null;
      }
    }
  }
}

/** Compute an allowlist of all non-denied capabilities from a target `deny-mask` (10-bit mask 0..1023). */
export function xaCapsFromDenyMask(denyMask: unknown): unknown {
  return xaMaskToCaps((1023n & (1023n ^ denyMask)));
}

/**
 * Return the target-level capability deny mask enforced on mod. Static zero-libc ELF builds allow PAL-backed
 * `!ffi` raw-buffer/FD builtins (while `extern-c` / `export-c` remain strictly gated on `--out-obj` / `--lib`).
 */
export function xaCapsEffDenyMask(mod: unknown): unknown {
  return xaTgtCapsDeny(xaCmodTargetDesc(mod));
}

/**
 * Module-level static `--caps`, target-denied capability, and FFI validation gate. Target denial walks every function
 * body and the top-level forms for builtin references the target denies: declared capabilities alone are not enough,
 * since a denied builtin passed as a value to a callee that never invokes it (an effect-polymorphic `!e` or typed
 * `!ffi` callback parameter) adds no capability to the caller yet still links its runtime closure.
 */
export function xaCheckCapsMod(mod: unknown): unknown {
  const _fok = xaFfiValidateMod(mod);
  const effDeny = xaCapsEffDenyMask(mod);
  const tt0 = xaCmodTyptbl(mod);
  const exts = ((tt0 === null) ? null : head(tail(tt0)));
  const _tok = (
    (effDeny === 0n)
      ? true
      : (() => {
        const tallow = xaCapsFromDenyMask(effDeny);
        const _t1 = xaCapCheckFuns(xaCmodXcmfunord(mod), xaCmodXcmfuns(mod), tallow, exts);
        const _t2 = xaCapCheckLoop(xaPushExprsWith(null, null, xaCmodXcmtops(mod)), tallow, exts, "<top-level>");
        return true;
      })()
  );
  const cspec = xaCmodCaps(mod);
  if ((cspec === null)) {
    return mod;
  } else {
    const allowed = tail(cspec);
    const tfn = xaCmodTraceFn(mod);
    const ffi = xaCmodFfi(mod);
    const hasExts = (pairp(ffi) && al_bool((!(head(ffi) === null))));
    if (((!(tfn === null)) && (xaCapAllowedP("io", allowed) === null))) {
      throw new Error("Capability error: --trace requires capability io");
    } else if ((al_truthy(hasExts) && (xaCapAllowedP("ffi", allowed) === null))) {
      throw new Error("Capability error: extern-c requires capability ffi");
    } else {
      const ok1 = xaCapCheckFuns(xaCmodXcmfunord(mod), xaCmodXcmfuns(mod), allowed, exts);
      const ok2 = xaCapCheckLoop(xaPushExprsWith(null, null, xaCmodXcmtops(mod)), allowed, exts, "<top-level>");
      if ((al_truthy(ok1) && al_truthy(ok2))) {
        return mod;
      } else {
        return mod;
      }
    }
  }
}

/** Pushes all test and body forms of `cond` clauses onto a flat analysis stack. */
export function xaLeafCondPush(cls: unknown, stk: unknown): unknown {
  if ((cls === null)) {
    return stk;
  } else {
    const cl = head(cls);
    return xaLeafCondPush(tail(cls), xaRevPrepend(cl, stk));
  }
}

/** Detects quoted pairs/vectors/maps whose static construction disqualifies a function from simple AST inlining. */
export function xaInlineCompoundQuoteP(args: unknown): unknown {
  return (pairp(args) && (pairp(head(args)) || (vecp(head(args)) || mapp(head(args)))));
}

/** Pushes `case` clause bodies onto the reachability/reference scan stack while skipping datum keys. */
export function xaRefScanPushCase(cls: unknown, stk: unknown): unknown {
  if ((cls === null)) {
    return stk;
  } else {
    const cl = head(cls);
    return xaRefScanPushCase(tail(cls), xaRevPrepend(tail(cl), stk));
  }
}

/** Explicit-stack reachability scanner finding all defined functions referenced by an expression or function body. */
export function xaRefScanLoop(stk: unknown, funs: unknown, vis: unknown, work: unknown): unknown {
  if ((stk === null)) {
    return cons(vis, work);
  } else {
    const expr = head(stk);
    const rem = tail(stk);
    if (symbolp(expr)) {
      return xaRefScanSym(al_str(expr), rem, funs, vis, work);
    } else if ((pairp(expr) === null)) {
      return xaRefScanLoop(rem, funs, vis, work);
    } else {
      const hd = head(expr);
      const args = tail(expr);
      if ((symbolp(hd) === null)) {
        return xaRefScanLoop(xaRevPrepend(expr, rem), funs, vis, work);
      } else {
        const hname = al_str(hd);
        if ((al_equal(hname, "quote") || al_equal(hname, "__xa_vec_lit"))) {
          return xaRefScanLoop(rem, funs, vis, work);
        } else if ((al_equal(hname, "__xa_ffi_cb") && pairp(args) && stringp(head(args)))) {
          return xaRefScanSym(head(args), rem, funs, vis, work);
        } else if (al_equal(hname, "__xa_uniq")) {
          return xaRefScanLoop((pairp(tail(args)) ? cons(nth(1n, args), rem) : rem), funs, vis, work);
        } else if (al_equal(hname, "case")) {
          return xaRefScanLoop(cons(head(args), xaRefScanPushCase(tail(args), rem)), funs, vis, work);
        } else if ((al_equal(hname, "let") || al_equal(hname, "let*"))) {
          return xaRefScanLet(args, rem, funs, vis, work);
        } else if (al_equal(hname, "mv-let")) {
          return xaRefScanLoop(xaRevPrepend(tail(args), rem), funs, vis, work);
        } else if (al_equal(hname, "lambda")) {
          return xaRefScanLoop(xaRevPrepend(nth(4n, xaParseLambdaHdr(args)), rem), funs, vis, work);
        } else if (al_equal(hname, "cond")) {
          return xaRefScanLoop(xaLeafCondPush(args, rem), funs, vis, work);
        } else {
          const s1 = xaRevPrepend(args, rem);
          return xaRefScanSym(hname, s1, funs, vis, work);
        }
      }
    }
  }
}

/** Queues `let`/`let*` RHSs and body forms during tree-shaking reference scanning. */
export function xaRefScanLet(args: unknown, rem: unknown, funs: unknown, vis: unknown, work: unknown): unknown {
  const bnds = head(args);
  const body = tail(args);
  const s1 = xaPushMcRhss(bnds, rem);
  return xaRefScanLoop(xaRevPrepend(body, s1), funs, vis, work);
}

/** Marks a referenced defined function visited and enqueues it onto the tree-shaking BFS worklist. */
export function xaRefScanSym(nm: unknown, rem: unknown, funs: unknown, vis: unknown, work: unknown): unknown {
  if ((xaSbHasP(nm, funs) === null)) {
    return xaRefScanLoop(rem, funs, vis, work);
  } else if (al_truthy(xaSbHasP(nm, vis))) {
    return xaRefScanLoop(rem, funs, vis, work);
  } else {
    const nvis = xaSbPut(nm, true, vis);
    return xaRefScanLoop(rem, funs, nvis, cons(nm, work));
  }
}

/** BFS reachability closure over the module call graph for dead-function elimination (tree shaking). */
export function xaShakeBfsLoop(work: unknown, funs: unknown, vis: unknown): unknown {
  if ((work === null)) {
    return vis;
  } else {
    const fname = head(work);
    const rem = tail(work);
    const frec = xaSbGetVal(fname, funs);
    if ((frec === null)) {
      return xaShakeBfsLoop(rem, funs, vis);
    } else {
      const body = nth(3n, frec);
      const res = xaRefScanLoop(body, funs, vis, rem);
      return xaShakeBfsLoop(tail(res), funs, head(res));
    }
  }
}

/** Seeds the tree-shaking visited set and BFS queue with root function names present in `funs`. */
export function xaShakeSeedNames(names: unknown, funs: unknown, vis: unknown, work: unknown): unknown {
  if ((names === null)) {
    return cons(vis, work);
  } else {
    const nm = head(names);
    if ((xaSbHasP(nm, funs) === null)) {
      return xaShakeSeedNames(tail(names), funs, vis, work);
    } else if (al_truthy(xaSbHasP(nm, vis))) {
      return xaShakeSeedNames(tail(names), funs, vis, work);
    } else {
      const nvis = xaSbPut(nm, true, vis);
      return xaShakeSeedNames(tail(names), funs, nvis, cons(nm, work));
    }
  }
}

/** Collects all non-`defun-local` functions as default roots when no explicit `(export ...)` list is given. */
export function xaShakeCollectPub(names: unknown, locs: unknown, acc: unknown): unknown {
  if ((names === null)) {
    return reverse(acc);
  } else {
    const nm = head(names);
    const hit = xaSbGet(nm, locs);
    if (((al_bool((hit === null)) === null) && al_truthy(tail(hit)))) {
      return xaShakeCollectPub(tail(names), locs, acc);
    } else {
      return xaShakeCollectPub(tail(names), locs, cons(nm, acc));
    }
  }
}

/** Filters `xcmfunord` down to reachable functions while preserving original deterministic emission order. */
export function xaShakeFilterOrd(names: unknown, vis: unknown, acc: unknown): unknown {
  if ((names === null)) {
    return reverse(acc);
  } else {
    const nm = head(names);
    if (al_truthy(xaSbHasP(nm, vis))) {
      return xaShakeFilterOrd(tail(names), vis, cons(nm, acc));
    } else {
      return xaShakeFilterOrd(tail(names), vis, acc);
    }
  }
}

/**
 * Tree-shaking pass pruning unreachable functions from `xcmfunord` while keeping exports, top-levels, and
 * runtime/trace stdlib hooks.
 */
export function xaShakeModOpts(mod: unknown, force_2: unknown, includeStdRoots: unknown): unknown {
  const exps = xaCmodXcmexports(mod);
  if (((exps === null) && (force_2 === null))) {
    return mod;
  } else {
    const funs = xaCmodXcmfuns(mod);
    const stds0 = (
      al_truthy(includeStdRoots)
        ? [
          "xa-std-parse-lisp",
          "xa-std-format-sexp",
          "xa-std-format-program",
          "xa-std-sort-keys",
          "xa-std-f64-parse"
        ]
        : null
    );
    const tfn = xaCmodTraceFn(mod);
    const stds = (((!(tfn === null)) && (al_len(tfn) > 0n)) ? cons("xa-std-json-str", stds0) : stds0);
    const r0 = xaShakeSeedNames(stds, funs, null, null);
    const roots = exps;
    if ((roots === null)) {
      return xaShakeModPub(mod, r0);
    } else {
      return xaShakeModFinish(mod, roots, r0);
    }
  }
}

/**
 * Default tree-shaking entry point including mandatory stdlib runtime hooks (`parse-lisp`, `format-*`,
 * `sort-keys`, `f64-parse`).
 */
export function xaShakeMod(mod: unknown, force_2: unknown): unknown {
  return xaShakeModOpts(mod, force_2, true);
}

/** Finishes tree shaking using all public (non-local) functions as roots when no explicit exports exist. */
export function xaShakeModPub(mod: unknown, r0: unknown): unknown {
  const pubs = xaShakeCollectPub(xaCmodXcmfunord(mod), xaCmodXcmlocals(mod), null);
  return xaShakeModFinish(mod, pubs, r0);
}

/** Runs BFS reachability from root names plus top-level forms and installs the pruned `xcmfunord` in `xa-cmod`. */
export function xaShakeModFinish(mod: unknown, roots: unknown, r0: unknown): unknown {
  const funs = xaCmodXcmfuns(mod);
  const r1 = xaShakeSeedNames(roots, funs, head(r0), tail(r0));
  const r2 = xaRefScanLoop(xaCmodXcmtops(mod), funs, head(r1), tail(r1));
  const vis = xaShakeBfsLoop(tail(r2), funs, head(r2));
  const kept = xaShakeFilterOrd(xaCmodXcmfunord(mod), vis, null);
  const v = tail(tail(tail(mod)));
  return xaCmodWithV(mod, mapPut(v, 1n, kept));
}

/**
 * Identifies expressions statically guaranteed to evaluate to a 61-bit tagged fixnum (literals and
 * unshadowed fixnum builtins).
 */
export function xaStaticFixExprP(expr: unknown, pfix: unknown, funs: unknown): unknown {
  if (numberp(expr)) {
    return xaFixnumFits(expr);
  } else if ((pairp(expr) === null)) {
    return null;
  } else {
    const hd = head(expr);
    if ((symbolp(hd) === null)) {
      return null;
    } else {
      const hn = al_str(hd);
      if (((!(xaSbHasP(hn, pfix) === null)) || al_truthy(xaSbHasP(hn, funs)))) {
        return null;
      } else {
        return xaStrIn(
          hn,
          "fx+",
          "fx-",
          "fx*",
          "fx/",
          "fxmod",
          "fxand",
          "fxor",
          "fxxor",
          "fxshl",
          "fxshr",
          "string-length",
          "char-code",
          "char-code-at",
          "byte",
          "length",
          "len",
          "vec-len",
          "map-len",
          "string-find",
          "bytes-skip-ws",
          "bytes-scan-atom",
          "bytes-find-byte",
          "slice-len",
          "slice-ref",
          "f64-vec-len",
          "i64-vec-len",
          "f32-vec-len",
          "i32-vec-len",
          "i32-vec-ref",
          "u8-vec-len",
          "u8-vec-ref",
          "u8-vec-sum"
        );
      }
    }
  }
}

/** Identifies runtime-invoked stdlib hook functions excluded from internal fixnum-parameter specialization. */
export function xaFpStdHookP(fn: unknown): unknown {
  return (
    al_equal(fn, "xa-std-parse-lisp") ||
    (
      al_equal(fn, "xa-std-format-sexp") ||
      (
        al_equal(fn, "xa-std-sort-keys") ||
        (al_equal(fn, "xa-std-format-program") || al_equal(fn, "xa-std-f64-parse"))
      )
    )
  );
}

/** Builds an AVL set of exported function names whose calling conventions must stay polymorphic. */
export function xaFpBuildExpSet(exps: unknown, set_2: unknown): unknown {
  if ((exps === null)) {
    return set_2;
  } else {
    return xaFpBuildExpSet(tail(exps), xaAvlPut(head(exps), true, set_2));
  }
}

/**
 * Decides whether a function has closed call sites (local or unexported in whole-program build) eligible
 * for fixparam inference.
 */
export function xaFpCanSeedP(fn: unknown, mod: unknown, hasexps: unknown, expset: unknown): unknown {
  if ((al_truthy(hasexps) && (al_bool((xaSbHasP(fn, expset) === null)) === null))) {
    return null;
  } else {
    const lhit = xaSbGet(fn, xaCmodXcmlocals(mod));
    if (((al_bool((lhit === null)) === null) && al_truthy(tail(lhit)))) {
      return true;
    } else if ((al_truthy(hasexps) && al_equal(al_len(xaCmodXcmobjpfx(mod)), 0n))) {
      if (al_truthy(xaFpStdHookP(fn))) {
        return null;
      } else {
        return true;
      }
    } else {
      return null;
    }
  }
}

/**
 * Seeds candidate internal functions into the fixparam table with initial per-parameter flags (1 if
 * unmutated, 0 if mutated).
 */
export function xaFpSeedLocals(names: unknown, mod: unknown, hasexps: unknown, expset: unknown, tbl: unknown): unknown {
  if ((names === null)) {
    return tbl;
  } else {
    const fn = head(names);
    if ((xaFpCanSeedP(fn, mod, hasexps, expset) === null)) {
      return xaFpSeedLocals(tail(names), mod, hasexps, expset, tbl);
    } else {
      const frec = xaSbGetVal(fn, xaCmodXcmfuns(mod));
      const arity = nth(1n, frec);
      if (al_equal(arity, 0n)) {
        return xaFpSeedLocals(tail(names), mod, hasexps, expset, tbl);
      } else {
        const body = nth(3n, frec);
        const mres = xaAnalyzeFnBodyWith(nth(2n, frec), body);
        const mset = nth(2n, mres);
        const flags = xaFpInitFlags(nth(2n, frec), mset, null);
        const ent = [0n, 0n, flags];
        return xaFpSeedLocals(tail(names), mod, hasexps, expset, xaSbPut(fn, ent, tbl));
      }
    }
  }
}

/** Initializes per-parameter fixnum candidate flags to `1` for unmutated parameters and `0` for mutated ones. */
export function xaFpInitFlags(params: unknown, mset: unknown, acc: unknown): unknown {
  if ((params === null)) {
    return reverse(acc);
  } else {
    const pn = al_str(head(params));
    if ((xaSbHasP(pn, mset) === null)) {
      return xaFpInitFlags(tail(params), mset, cons(1n, acc));
    } else {
      return xaFpInitFlags(tail(params), mset, cons(0n, acc));
    }
  }
}

/** Checks whether a variable name is currently proven fixnum in the local `pfix` AVL map. */
export function xaFpPfixHasP(nm: unknown, pfix: unknown): unknown {
  const hit = xaAvlGet(nm, pfix);
  return ((al_bool((hit === null)) === null) ? tail(hit) : null);
}

/** Tests whether a call argument is statically a fixnum expression or a known fixnum local variable. */
export function xaFpArgFixP(expr: unknown, pfix: unknown, funs: unknown): unknown {
  if (al_truthy(xaStaticFixExprP(expr, pfix, funs))) {
    return true;
  } else if (symbolp(expr)) {
    return xaFpPfixHasP(al_str(expr), pfix);
  } else {
    return null;
  }
}

/**
 * Intersects a call site's argument fixnum-ness with the callee's parameter flags (preserving self-passing
 * params in self-recursion).
 */
export function xaFpMergeArgs(args: unknown, pnames: unknown, flags: unknown, isself: unknown, pfix: unknown, funs: unknown, acc: unknown): unknown {
  if ((flags === null)) {
    return reverse(acc);
  } else {
    const flg = head(flags);
    if (al_equal(flg, 0n)) {
      return xaFpMergeArgs(tail(args), tail(pnames), tail(flags), isself, pfix, funs, cons(0n, acc));
    } else {
      const a0 = head(args);
      const pn = head(pnames);
      if ((al_truthy(isself) && symbolp(a0) && al_equal(al_str(a0), pn))) {
        return xaFpMergeArgs(tail(args), tail(pnames), tail(flags), isself, pfix, funs, cons(1n, acc));
      } else if (al_truthy(xaFpArgFixP(a0, pfix, funs))) {
        return xaFpMergeArgs(tail(args), tail(pnames), tail(flags), isself, pfix, funs, cons(1n, acc));
      } else {
        return xaFpMergeArgs(tail(args), tail(pnames), tail(flags), isself, pfix, funs, cons(0n, acc));
      }
    }
  }
}

/** Marks a function as escaped (first-class value or arity mismatch) so none of its parameters are assumed fixnum. */
export function xaFpMarkEscape(nm: unknown, tbl: unknown): unknown {
  const ent = xaSbGetVal(nm, tbl);
  if ((ent === null)) {
    return tbl;
  } else {
    const nent = [head(ent), 1n, nth(2n, ent)];
    return xaSbPut(nm, nent, tbl);
  }
}

/**
 * Records a direct call site against the fixparam table, intersecting argument fixnum proofs or marking
 * escape on arity mismatch.
 */
export function xaFpRecordCall(hname: unknown, args: unknown, curfn: unknown, pfix: unknown, mod: unknown, tbl: unknown): unknown {
  const ent = xaSbGetVal(hname, tbl);
  if ((ent === null)) {
    return tbl;
  } else if (al_equal(nth(1n, ent), 1n)) {
    return tbl;
  } else {
    const funs = xaCmodXcmfuns(mod);
    const frec = xaSbGetVal(hname, funs);
    if ((!(al_equal(xaListLen(args), nth(1n, frec))))) {
      return xaFpMarkEscape(hname, tbl);
    } else {
      const pnames = xaParamNamesList(nth(2n, frec), null);
      const isself = al_equal(hname, curfn);
      const nflags = xaFpMergeArgs(args, pnames, nth(2n, ent), isself, pfix, funs, null);
      if ((al_equal(head(ent), 1n) && al_equal(nflags, nth(2n, ent)))) {
        return tbl;
      } else {
        return xaSbPut(hname, [1n, 0n, nflags], tbl);
      }
    }
  }
}

/** Clears fixnum knowledge for newly bound local variables (`mv-let`/`lambda`) that shadow outer bindings. */
export function xaFpShadowSyms(syms: unknown, pfix: unknown): unknown {
  if ((syms === null)) {
    return pfix;
  } else {
    return xaFpShadowSyms(tail(syms), xaAvlPut(al_str(head(syms)), null, pfix));
  }
}

/** Seeds a function's local `pfix` map from the previous pass's proven fixnum-parameter flags. */
export function xaFpSeedPfix(params: unknown, flags: unknown, acc: unknown): unknown {
  if ((params === null)) {
    return acc;
  } else {
    const pn = al_str(head(params));
    const is1 = (pairp(flags) && al_equal(head(flags), 1n));
    const rflags = (pairp(flags) ? tail(flags) : null);
    return xaFpSeedPfix(tail(params), rflags, xaAvlPut(pn, is1, acc));
  }
}

/** Extends `pfix` for a `let` body with unmutated bindings whose RHS expressions are proven fixnums. */
export function xaFpLetBodyPfix(bnds: unknown, outerpfix: unknown, mset: unknown, funs: unknown, npfix: unknown): unknown {
  if ((bnds === null)) {
    return npfix;
  } else {
    const b = head(bnds);
    const vn = al_str(head(b));
    const rhs = nth(1n, b);
    if (((xaSbHasP(vn, mset) === null) && al_truthy(xaFpArgFixP(rhs, outerpfix, funs)))) {
      return xaFpLetBodyPfix(tail(bnds), outerpfix, mset, funs, xaAvlPut(vn, true, npfix));
    } else {
      return xaFpLetBodyPfix(tail(bnds), outerpfix, mset, funs, xaAvlPut(vn, null, npfix));
    }
  }
}

/** Queues `let*` RHSs and incrementally propagates proven fixnum bindings into `pfix`. */
export function xaFpPushLetstar(bnds: unknown, curpfix: unknown, mset: unknown, funs: unknown, stk: unknown): unknown {
  if ((bnds === null)) {
    return cons(curpfix, stk);
  } else {
    const b = head(bnds);
    const vn = al_str(head(b));
    const rhs = nth(1n, b);
    const s1 = cons(cons(rhs, curpfix), stk);
    const npfix = (
      ((xaSbHasP(vn, mset) === null) && al_truthy(xaFpArgFixP(rhs, curpfix, funs)))
        ? xaAvlPut(vn, true, curpfix)
        : xaAvlPut(vn, null, curpfix)
    );
    return xaFpPushLetstar(tail(bnds), npfix, mset, funs, s1);
  }
}

/** Pushes only compound forms and symbols present in `tbl` paired with `pfix` onto the fixparam scan stack. */
export function xaFpPushExprsTbl(pfix: unknown, tbl: unknown, acc: unknown, xs: unknown): unknown {
  if ((xs === null)) {
    return acc;
  } else {
    const x = head(xs);
    return xaFpPushExprsTbl(pfix, tbl, (
      (pairp(x) || (symbolp(x) && al_truthy(xaSbHasP(al_str(x), tbl))))
        ? cons(cons(x, pfix), acc)
        : acc
    ), tail(xs));
  }
}

/** Explicit-stack call-site and escape scanner driving inter-procedural fixnum-parameter inference. */
export function xaFpScanLoop(stk: unknown, curfn: unknown, mset: unknown, mod: unknown, tbl: unknown): unknown {
  if ((stk === null)) {
    return tbl;
  } else {
    const top = head(stk);
    const rem = tail(stk);
    const expr = head(top);
    const pfix = tail(top);
    if (symbolp(expr)) {
      const nm = al_str(expr);
      return xaFpScanLoop(rem, curfn, mset, mod, (al_truthy(xaSbHasP(nm, tbl)) ? xaFpMarkEscape(nm, tbl) : tbl));
    } else if ((pairp(expr) === null)) {
      return xaFpScanLoop(rem, curfn, mset, mod, tbl);
    } else {
      const hd = head(expr);
      const args = tail(expr);
      if ((symbolp(hd) === null)) {
        return xaFpScanLoop(xaFpPushExprsTbl(pfix, tbl, rem, expr), curfn, mset, mod, tbl);
      } else {
        switch (hd) {
          case sym("quote"):
          {
            return xaFpScanLoop(rem, curfn, mset, mod, tbl);
          }
          case sym("case"):
          {
            return xaFpScanLoop(cons(cons(head(args), pfix), xaPushCaseClauses(tail(args), pfix, rem)), curfn, mset, mod, tbl);
          }
          case sym("let"):
          {
            return xaFpScanLet(args, pfix, rem, curfn, mset, mod, tbl);
          }
          case sym("let*"):
          {
            return xaFpScanLetstar(args, pfix, rem, curfn, mset, mod, tbl);
          }
          case sym("mv-let"):
          {
            return xaFpScanMvlet(args, pfix, rem, curfn, mset, mod, tbl);
          }
          case sym("lambda"):
          {
            return xaFpScanLam(args, pfix, rem, curfn, mset, mod, tbl);
          }
          case sym("cond"):
          {
            return xaFpScanLoop(xaPushCondClauses(args, pfix, rem), curfn, mset, mod, tbl);
          }
          default:
          {
            const hname = al_str(hd);
            if (((al_len(hname) > 0n) && (al_at(hname, 0n) === 95n))) {
              if (al_equal(hname, "__xa_vec_lit")) {
                return xaFpScanLoop(rem, curfn, mset, mod, tbl);
              } else if (al_equal(hname, "__xa_uniq")) {
                return xaFpScanLoop((pairp(tail(args)) ? cons(cons(nth(1n, args), pfix), rem) : rem), curfn, mset, mod, tbl);
              } else {
                const tbl2 = (
                  (al_truthy(xaSbHasP(hname, tbl)) && (xaSbHasP(hname, pfix) === null))
                    ? xaFpRecordCall(hname, args, curfn, pfix, mod, tbl)
                    : tbl
                );
                return xaFpScanLoop(xaFpPushExprsTbl(pfix, tbl2, rem, args), curfn, mset, mod, tbl2);
              }
            } else {
              const tbl2 = (
                (al_truthy(xaSbHasP(hname, tbl)) && (xaSbHasP(hname, pfix) === null))
                  ? xaFpRecordCall(hname, args, curfn, pfix, mod, tbl)
                  : tbl
              );
              return xaFpScanLoop(xaFpPushExprsTbl(pfix, tbl2, rem, args), curfn, mset, mod, tbl2);
            }
          }
        }
      }
    }
  }
}

/** Fixparam scan step for `let`: scans RHSs in outer `pfix` and body with inferred fixnum bindings. */
export function xaFpScanLet(args: unknown, pfix: unknown, rem: unknown, curfn: unknown, mset: unknown, mod: unknown, tbl: unknown): unknown {
  const bnds = head(args);
  const body = tail(args);
  const s1 = xaPushLetRhss(bnds, pfix, rem);
  const bpfix = xaFpLetBodyPfix(bnds, pfix, mset, xaCmodXcmfuns(mod), pfix);
  return xaFpScanLoop(xaPushExprsWith(bpfix, s1, body), curfn, mset, mod, tbl);
}

/** Fixparam scan step for `let*` threading sequential fixnum binding facts through RHSs and body. */
export function xaFpScanLetstar(args: unknown, pfix: unknown, rem: unknown, curfn: unknown, mset: unknown, mod: unknown, tbl: unknown): unknown {
  const bnds = head(args);
  const body = tail(args);
  const res = xaFpPushLetstar(bnds, pfix, mset, xaCmodXcmfuns(mod), rem);
  return xaFpScanLoop(xaPushExprsWith(head(res), tail(res), body), curfn, mset, mod, tbl);
}

/** Fixparam scan step for `mv-let`, shadowing multi-value bound names to unknown in the body. */
export function xaFpScanMvlet(args: unknown, pfix: unknown, rem: unknown, curfn: unknown, mset: unknown, mod: unknown, tbl: unknown): unknown {
  const vars = xaPureParamNames(head(args), null);
  const prod = nth(1n, args);
  const body = tail(tail(args));
  const s1 = cons(cons(prod, pfix), rem);
  const npfix = xaFpShadowSyms(vars, pfix);
  return xaFpScanLoop(xaPushExprsWith(npfix, s1, body), curfn, mset, mod, tbl);
}

/** Fixparam scan step for `lambda`, shadowing parameter names to unknown in the body. */
export function xaFpScanLam(args: unknown, pfix: unknown, rem: unknown, curfn: unknown, mset: unknown, mod: unknown, tbl: unknown): unknown {
  const lh = xaParseLambdaHdr(args);
  const ps = nth(1n, lh);
  const body = nth(4n, lh);
  const npfix = xaFpShadowSyms(ps, pfix);
  return xaFpScanLoop(xaPushExprsWith(npfix, rem, body), curfn, mset, mod, tbl);
}

/** Precomputes `(fn params body mset)` records for functions mentioning any candidate in `raw0`, reusing `mres-tbl`. */
export function xaFpPrepareDefunsWith(names: unknown, funs: unknown, raw0: unknown, mresTbl: unknown, acc: unknown): unknown {
  if ((names === null)) {
    return reverse(acc);
  } else {
    const fn = head(names);
    const frec = xaSbGetVal(fn, funs);
    const body = nth(3n, frec);
    if (((body === null) || (xaO2BodyMentionsTblLoop(body, raw0) === null))) {
      return xaFpPrepareDefunsWith(tail(names), funs, raw0, mresTbl, acc);
    } else {
      const params = nth(2n, frec);
      const mhit = xaSbGetVal(fn, mresTbl);
      const mset = ((!(mhit === null)) ? nth(2n, mhit) : nth(2n, xaAnalyzeFnBodyWith(params, body)));
      return xaFpPrepareDefunsWith(tail(names), funs, raw0, mresTbl, cons([fn, params, body, mset], acc));
    }
  }
}

/** Scans all prepared function bodies using the current known fixparam table to refine callee parameter flags. */
export function xaFpScanDefuns(defs: unknown, known: unknown, mod: unknown, tbl: unknown): unknown {
  if ((defs === null)) {
    return tbl;
  } else {
    const rec = head(defs);
    const fn = head(rec);
    const params = nth(1n, rec);
    const body = nth(2n, rec);
    const mset = nth(3n, rec);
    const pfix0 = xaFpSeedPfix(params, xaSbGetVal(fn, known), null);
    const stk0 = xaPushExprsWith(pfix0, null, body);
    return xaFpScanDefuns(tail(defs), known, mod, xaFpScanLoop(stk0, fn, mset, mod, tbl));
  }
}

/** Extracts proven fixparam flag lists for non-escaped functions that were called at least once. */
export function xaFpFinalize(names: unknown, rawtbl: unknown, out: unknown): unknown {
  if ((names === null)) {
    return out;
  } else {
    const fn = head(names);
    const ent = xaSbGetVal(fn, rawtbl);
    if ((ent === null)) {
      return xaFpFinalize(tail(names), rawtbl, out);
    } else if ((al_equal(head(ent), 1n) && al_equal(nth(1n, ent), 0n))) {
      return xaFpFinalize(tail(names), rawtbl, xaSbPut(fn, nth(2n, ent), out));
    } else {
      return xaFpFinalize(tail(names), rawtbl, out);
    }
  }
}

/** Executes one full fixparam analysis sweep over all functions and top-level forms and finalizes proven flags. */
export function xaFpRunPass(names: unknown, defs: unknown, tops: unknown, known: unknown, mod: unknown, raw0: unknown): unknown {
  const r1 = xaFpScanDefuns(defs, known, mod, raw0);
  const r2 = (
    ((tops === null) || (xaO2BodyMentionsTblLoop(tops, r1) === null))
      ? r1
      : xaFpScanLoop(xaPushExprsWith(null, null, tops), "", null, mod, r1)
  );
  return xaFpFinalize(names, r2, null);
}

/** Up-to-3-pass inter-procedural fixnum-parameter inference reusing precomputed `mres-tbl` entries. */
export function xaInferFixparamsWith(mod: unknown, mresTbl: unknown): unknown {
  const exps = xaCmodXcmexports(mod);
  const hasexps = al_bool((al_bool((exps === null)) === null));
  const expset = xaFpBuildExpSet(exps, null);
  const names = xaCmodXcmfunord(mod);
  const raw0 = xaFpSeedLocals(names, mod, hasexps, expset, null);
  if ((raw0 === null)) {
    return mod;
  } else {
    const tops = xaCmodXcmtops(mod);
    const defs = xaFpPrepareDefunsWith(names, xaCmodXcmfuns(mod), raw0, mresTbl, null);
    const fix1 = xaFpRunPass(names, defs, tops, null, mod, raw0);
    const fix2 = ((fix1 === null) ? null : xaFpRunPass(names, defs, tops, fix1, mod, raw0));
    const fix3 = (al_equal(fix1, fix2) ? fix2 : xaFpRunPass(names, defs, tops, fix2, mod, raw0));
    const v = tail(tail(tail(mod)));
    return xaCmodWithV(mod, mapPut(v, 17n, fix3));
  }
}

/**
 * Up-to-3-pass inter-procedural fixnum-parameter inference populating `xcmfixparams` (slot 17) to skip
 * fixnum tag checks.
 */
export function xaInferFixparams(mod: unknown): unknown {
  return xaInferFixparamsWith(mod, null);
}

