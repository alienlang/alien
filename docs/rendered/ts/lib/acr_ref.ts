// [Alien pure view (ts) | 2 fns, 0 structs | 2 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.

/** Process-local request references for code that uses the ACR actor runtime. */
export namespace acr_ref {
  // export: acr-make-ref

  /** ACR rewrites this effectful stub. Stock builds return nil without needing a new builtin. */
  // local
  /** @caps !actors */
  function __acr_rt_make_ref(): bigint | null {
    self();
    return null;
  }

  /** Allocate a positive reference unique to this process, or nil on the stock runtime. */
  /** @caps !actors */
  export function acrMakeRef(): bigint | null {
    return __acr_rt_make_ref();
  }

}

