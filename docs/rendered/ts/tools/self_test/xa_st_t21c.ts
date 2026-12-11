// [Alien pure view (ts) | 9 fns, 0 structs | 2 effectful]
// effects: sys-exec=1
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

/** Isolates a named AIR function so a worker cannot satisfy an assertion about its wrapper. */
export function xatT21cAirFunc(air: string, name: string): string {
  const at0 = stringFind(air, ("\n  (func " + (name + " ")), 0n);
  if ((at0 < 0n)) {
    return "";
  } else {
    const end = stringFind(air, "\n  (func ", (at0 + 1n));
    return al_sub(air, at0, ((end < 0n) ? al_len(air) : end));
  }
}

/** Checks that typed guard rewrapping took place and the specific wrapper still has the relation. */
export function xatT21cGuardShape(air: string, dual: boolean): boolean {
  const name = (al_truthy(dual) ? "dual-tail" : "cw-tail");
  const fn = xatT21cAirFunc(air, name);
  const anchor = stringFind(fn, "(sym rt_b_len)", 0n);
  const sum_2 = ((anchor < 0n) ? -1n : stringFind(fn, "(h.add ", anchor));
  const test = ((sum_2 < 0n) ? -1n : stringFind(fn, "(h.ge ", sum_2));
  const worker = "__air_lam_dual-tail_f64";
  const target = (al_truthy(dual) ? ("(tailcall (sym " + (worker + ")")) : "(sym rt_b_print)");
  return (
    (test >= 0n)
      ? (
        (stringFind(fn, target, test) >= 0n)
          ? (
            al_truthy(dual)
              ? al_bool((!(al_equal(xatT21cAirFunc(air, worker), ""))))
              : al_bool((stringFind(fn, "__struct_t21guardbox", 0n) < 0n))
          )
          : null
      )
      : null
  );
}

/** Inspects the live -O2 AIR of one guard fixture before relying on its runtime result. */
/** @caps !exec */
export function xatT21cGuardCase(cfg: unknown, dual: unknown): unknown {
  const stem = (al_truthy(dual) ? "dual" : "cw_rewrap");
  const src = ((cfg.get("regress-dir") ?? null) + ("/t21c_ret_only_guard_" + (stem + "_trap.aln")));
  const argv = [
    (cfg.get("cli") ?? null),
    "--compiler",
    (cfg.get("compiler") ?? null),
    "-O2",
    "--emit-air",
    "--file",
    src
  ];
  const ex = sysExec(argv, "");
  if ((!(al_equal(nth(0n, ex), 0n)))) {
    return (src + (": failed to emit AIR: " + nth(2n, ex)));
  } else if ((!(al_truthy(xatT21cGuardShape(nth(1n, ex), dual))))) {
    return (src + ": missing rewrap or its return-only guard");
  } else {
    return null;
  }
}

/** Both paths must retain the return-only entry precondition after closed-world rewriting. */
/** @caps !exec */
export function xatT21cRetGuards(cfg: unknown): unknown {
  return al_or(xatT21cGuardCase(cfg, null), () => xatT21cGuardCase(cfg, true));
}

/** Identifies the vector length slots whose compound syntax Stage-0 may only skip in declarations. */
export function xatT21cCompoundTypeP(ty: unknown): unknown {
  if (((!pairp(ty)) || (!symbolp(head(ty))))) {
    return null;
  } else {
    const raw = stringDowncase(al_str(head(ty)));
    const nm = (
      ((al_len(raw) > 1n) && ((al_at(raw, 0n) === 33n) || (al_at(raw, 0n) === 38n)))
        ? al_sub(raw, 1n, al_len(raw))
        : raw
    );
    const n = xatListLen(ty);
    return (
      (al_equal(nm, "vec") && (al_bool((n === 3n)) && pairp(nth(2n, ty)))) ||
      (
        al_bool((n === 2n)) &&
        (
          pairp(nth(1n, ty)) &&
          (
            al_equal(nm, "i64-vec") ||
            (
              al_equal(nm, "f64-vec") ||
              (al_equal(nm, "f32-vec") || (al_equal(nm, "i32-vec") || al_equal(nm, "u8-vec")))
            )
          )
        )
      )
    );
  }
}

/** Scans type trees separately from value expressions, including nested type arguments. */
export function xatT21cTypeTree(stk: unknown): unknown {
  if ((stk === null)) {
    return null;
  } else if (al_truthy(xatT21cCompoundTypeP(head(stk)))) {
    return formatSexp(head(stk));
  } else if (pairp(head(stk))) {
    return xatT21cTypeTree(cons(head(head(stk)), cons(tail(head(stk)), tail(stk))));
  } else {
    return xatT21cTypeTree(tail(stk));
  }
}

/** Extracts a definition's type slots without scanning its body in type mode. */
export function xatT21cDefTypes(params: unknown, tail_2: unknown): unknown {
  const p = xatT21cTypeTree([params]);
  if (al_truthy(p)) {
    return p;
  } else if ((pairp(tail_2) && al_eq(head(tail_2), sym("->")) && pairp(tail(tail_2)))) {
    return xatT21cTypeTree([nth(1n, tail_2)]);
  } else {
    return null;
  }
}

/** Finds the first feature Stage-0 cannot run, ignoring quoted data and compiler-internal strings. */
export function xatT21cSourceGuard(stk: unknown): unknown {
  if ((stk === null)) {
    return null;
  } else {
    const x = head(stk);
    const rest = tail(stk);
    const hd = (pairp(x) ? head(x) : null);
    if ((!pairp(x))) {
      return xatT21cSourceGuard(rest);
    } else if (al_eq(hd, sym("quote"))) {
      return xatT21cSourceGuard(rest);
    } else if ((al_eq(hd, sym("vec-append")) ||
      al_eq(hd, sym("vec-push")) ||
      al_eq(hd, sym("vec-sub")) ||
      al_eq(hd, sym("vec-take")) ||
      al_eq(hd, sym("vec-drop")) ||
      al_eq(hd, sym("vec-tail")))) {
      return al_str(hd);
    } else if (((al_eq(hd, sym("def")) ||
        al_eq(hd, sym("def-")) ||
        al_eq(hd, sym("defun")) ||
        al_eq(hd, sym("defun-local"))) &&
      pairp(tail(x)) &&
      pairp(tail(tail(x))))) {
      const tail_2 = tail(tail(tail(x)));
      const bad = xatT21cDefTypes(nth(2n, x), tail_2);
      if (al_truthy(bad)) {
        return bad;
      } else {
        return xatT21cSourceGuard(cons(tail_2, rest));
      }
    } else {
      return xatT21cSourceGuard(cons(hd, cons(tail(x), rest)));
    }
  }
}

/** Checks both rejection paths before using the Stage-0 source guard on the compiler corpus. */
export function xatPhase0T21Selfcheck(forms: unknown): unknown {
  if ((!(al_equal(xatT21cSourceGuard([[sym("def"), sym("x"), null, [sym("vec-tail"), sym("v")]]]), "vec-tail")))) {
    return "call guard did not reject";
  } else if ((xatT21cSourceGuard([[sym("def"), sym("x"), [[sym("v"), [sym("vec"), sym("i64"), [sym("+"), 1n, sym("n")]]]], sym("v")]]) === null)) {
    return "annotation guard did not reject";
  } else if (al_truthy(xatT21cSourceGuard([[sym("def"), sym("x"), null, [sym("quote"), [sym("vec-tail"), sym("v")]]]]))) {
    return "guard rejected quoted data";
  } else {
    return xatT21cSourceGuard(forms);
  }
}

