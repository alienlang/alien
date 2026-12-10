// [Alien pure view (ts) | 6 fns, 0 structs | 0 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const al_truthy = (x: any) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)
const al_bool = (x: any): any => (x ? true : null); // Alien predicates return true or null (nil)

/**
 * Closed-world dyn elimination for alien-lean: thread forms are expanded first (the Lean front end expands them
 * only after the trait pass), the reach set honours `--roots`, and `pre` is the program before module flattening.
 */
export function xalT21DynDesugar(forms: unknown, pre: unknown, roots: unknown): unknown {
  if ((!al_truthy(xat21HasDynP([forms])))) {
    return cons(true, forms);
  } else {
    return xalLetOk(
      xf(xalExpandThreadForms(forms))(),
      xat21DynDesugar(xf, pre, xalT18bComputeReach(xf, roots))
    );
  }
}

/** True for a `(dyn spec)` type form. */
export function xalT21DynTypeP(e: unknown): boolean {
  return (pairp(e) ? (al_truthy(xat21Is(head(e), "dyn")) ? al_bool((xat21Plen(e) === 2n)) : null) : null);
}

/**
 * Module rewriting of a `dyn` spec: the trait head names a definition (traits live in the module's definition
 * map, not its type map), so it is qualified like a function name; the rest of the spec is rewritten as types.
 */
export function xalT21RwDynSpec(spec: unknown, tpset: unknown, env: unknown): unknown {
  if (al_truthy(xat21NameP(spec))) {
    return xalModRwSym(spec, null, null, env);
  } else if ((pairp(spec) && al_truthy(xat21NameP(head(spec))))) {
    return xalLetOk(
      (hd(xalModRwSym(head(spec), null, null, env)))(tl(xalModRwType(tail(spec), tpset, env))),
      cons(true, cons(hd, tl))
    );
  } else {
    return xalModRwType(spec, tpset, env);
  }
}

/** Module rewriting of a `(dyn spec)` type form. */
export function xalT21RwDynType(e: unknown, tpset: unknown, env: unknown): unknown {
  return xalLetOk((sp(xalT21RwDynSpec(nth(1n, e), tpset, env)))(), cons(true, [head(e), sp]));
}

/** Scope-aware closedness (Section 5.5 rule 1): `xal-t12-pred-closed-p` delegates here. */
export function xalT21PredClosedP(e: unknown, binder: unknown): boolean {
  return al_bool((xat21PredFreeBad([e], [binder]) === null));
}

/** Refinement front end for alien-lean (Sections 5.4 and 5.5), run on the raw program. */
export function xalT21RefineDesugar(forms: unknown): unknown {
  return xat21RefineDesugar(forms);
}

