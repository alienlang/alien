// [Alien pure view (js) | 604 fns, 0 structs | 3 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s) => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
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
function al_mod(a, b) { // integer floored modulo: result has the sign of b
  if (typeof a !== "bigint" || typeof b !== "bigint") throw new TypeError("mod expects integer operands");
  if (b === 0n) throw new Error("division by zero");
  const m = a % b;
  return (m !== 0n && (m < 0n) !== (b < 0n)) ? m + b : m;
}
const al_wrap = (x) => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

/** List of x86-64 register names, labels, or symbol strings. */
/** @typedef {readonly string[]} XaBeX64StrList */

/** List of 64-bit integer register IDs, offsets, or immediates for x86-64 codegen. */
/** @typedef {readonly bigint[]} XaBeX64I64List */

/** Pair of 64-bit integers representing x86-64 offsets, bounds, or register pairs. */
/** @typedef {[bigint, bigint]} XaBeX64I64Pair */

/** Map from integer vreg or slot indices to 64-bit stack frame offsets. */
/** @typedef {ReadonlyMap<bigint, bigint>} XaBeX64SlotMap */

/** Association list pairing physical register names with saved stack offsets. */
/** @typedef {readonly [string, bigint][]} XaBeX64RegOffList */

/** Generic association list mapping keys of type `k` to values of type `v`. */
/** @template K, V @typedef {readonly [K, V][]} XaBeX64Alist */

/**
 * Check whether a signed integer fits in Alien's 61-bit tagged fixnum range
 * ([-2^60, 2^60 - 1]) so immediate constants can avoid heap bigint boxing.
 */
function xaBeX64FixnumFits(n) {
  return (al_bool((n >= -1152921504606846976n)) && al_bool((n <= 1152921504606846975n)));
}

/**
 * Check whether a signed integer fits in x86-64's sign-extended imm32/disp32
 * encoding window ([-2^31, 2^31 - 1]) for compact ALU and memory forms.
 */
function xaBeX64I32Fits(n) {
  return (al_bool((n >= -2147483648n)) && al_bool((n <= 2147483647n)));
}

/**
 * Round a non-negative byte size up to the next multiple of the alignment
 * boundary for stack frames, SIMD spill slots, and static data objects.
 */
/** @param {bigint} n @param {bigint} align @returns {bigint} */
function xaBeX64AlignUp(n, align) {
  if (((align <= 1n) || (n <= 0n))) {
    if ((n < 0n)) {
      return 0n;
    } else {
      return n;
    }
  } else {
    const rem = al_mod(n, align);
    if ((rem === 0n)) {
      return n;
    } else {
      return al_wrap((n + al_wrap((align - rem))));
    }
  }
}

/** Return the larger of two fixnums; used when sizing per-function staging slots. */
/** @param {bigint} a @param {bigint} b @returns {bigint} */
function xaBeX64Max2(a, b) {
  if ((a >= b)) {
    return a;
  } else {
    return b;
  }
}

/**
 * Structural membership predicate over a list; used to avoid forbidden scratch
 * registers when picking temporary GPRs or XMM registers.
 */
/** @template A @param {A} x @param {readonly A[]} xs @returns {boolean} */
function xaBeX64InListP(x, xs) {
  if ((xs === null)) {
    return null;
  } else if (al_equal(x, head(xs))) {
    return true;
  } else {
    return xaBeX64InListP(x, tail(xs));
  }
}

/** Tail-recursive accumulator that joins diagnostic items with "; " separators. */
function xaBeX64JoinErrsLoop(errs, acc) {
  if ((errs === null)) {
    return acc;
  } else if (pairp(errs)) {
    const s = (stringp(head(errs)) ? head(errs) : formatSexp(head(errs)));
    return xaBeX64JoinErrsLoop(tail(errs), (al_equal(acc, "") ? s : xaCat3(acc, "; ", s)));
  } else {
    if (stringp(errs)) {
      return errs;
    } else {
      return formatSexp(errs);
    }
  }
}

/** Format a list of verification or checker error objects into one diagnostic string. */
function xaBeX64JoinErrs(errs) {
  return xaBeX64JoinErrsLoop(errs, "");
}

/** Convert an ASCII code point for '0'-'9', 'a'-'f', or 'A'-'F' to 0..15, or -1. */
/** @param {bigint} cc @returns {bigint} */
function xaBeX64HexDigit(cc) {
  if (((cc >= 48n) && (cc <= 57n))) {
    return al_wrap((cc - 48n));
  } else if (((cc >= 97n) && (cc <= 102n))) {
    return al_wrap((10n + al_wrap((cc - 97n))));
  } else if (((cc >= 65n) && (cc <= 70n))) {
    return al_wrap((10n + al_wrap((cc - 65n))));
  } else {
    return -1n;
  }
}

/** Tail-recursively parse hexadecimal digits into an unsigned integer accumulator. */
function xaBeX64ParseHexLoop(s, i, n, acc) {
  if ((i >= n)) {
    return acc;
  } else {
    const d = xaBeX64HexDigit(al_at(s, i));
    if ((d < 0n)) {
      return acc;
    } else {
      return xaBeX64ParseHexLoop(s, al_wrap((i + 1n)), n, ((acc * 16n) + d));
    }
  }
}

/** Reinterpret an unsigned 64-bit integer above INT64_MAX as a signed two's-complement i64. */
function xaBeX64U64ToI64(u) {
  if ((u > 9223372036854775807n)) {
    return (u - 18446744073709551616n);
  } else {
    return u;
  }
}

/** Parse a "0x..." hex float bit-pattern literal into a signed 64-bit bit pattern. */
function xaBeX64ParseHexI64(s) {
  return xaBeX64U64ToI64(xaBeX64ParseHexLoop(s, 2n, al_len(s), 0n));
}

/**
 * Map symbolic IEEE-754 special float literals (+inf, -inf, nan) to their
 * signed 64-bit bit patterns for static f64 boxing and immediate loads.
 */
function xaBeX64FloatSpecialBits(s) {
  const low = stringDowncase(s);
  if ((al_equal(low, "inf") || al_equal(low, "+inf"))) {
    return 9218868437227405312n;
  } else if (al_equal(low, "-inf")) {
    return -4503599627370496n;
  } else if (al_equal(low, "nan")) {
    return 9221120237041090560n;
  } else {
    return null;
  }
}

/** Push vector elements in reverse index order onto the quote-normalizer work stack. */
function xaBeX64NormQvalPushVec(v, i, n, stk) {
  if ((i < 0n)) {
    return stk;
  } else {
    return xaBeX64NormQvalPushVec(v, al_wrap((i - 1n)), n, cons([sym("eval"), al_vec_ref(v, i)], stk));
  }
}

/** Convert a compile-time map literal into an association list for quote serialization. */
/** @template Tk, Tv @param {readonly Tk[]} ks @param {ReadonlyMap<Tk, Tv>} m @param {XaBeX64Alist<Tk, Tv>} acc @returns {XaBeX64Alist<Tk, Tv>} */
function xaBeX64NormQvalMapAlist(ks, m, acc) {
  if ((ks === null)) {
    return reverse(acc);
  } else {
    const k = head(ks);
    return xaBeX64NormQvalMapAlist(tail(ks), m, cons(cons(k, m.get(k)), acc));
  }
}

/**
 * Iterative stack machine that rewrites maps and vectors inside quoted AIR data
 * into tagged __xa_map_lit / __xa_vec_lit lists consumable by xa-cmod-add-quote.
 */
function xaBeX64NormQvalLoop(stk, valstk) {
  if ((stk === null)) {
    if (pairp(valstk)) {
      return head(valstk);
    } else {
      return null;
    }
  } else {
    const cmd = head(stk);
    const rem = tail(stk);
    const tag = head(cmd);
    if (al_eq(tag, sym("eval"))) {
      const x = nth(1n, cmd);
      if (mapp(x)) {
        const alist = xaBeX64NormQvalMapAlist(mapKeys(x), x, null);
        return xaBeX64NormQvalLoop(cons([sym("eval"), alist], cons([sym("mkmap")], rem)), valstk);
      } else if (vecp(x)) {
        const n = al_len(x);
        return xaBeX64NormQvalLoop(xaBeX64NormQvalPushVec(x, al_wrap((n - 1n)), n, cons([sym("mkvec"), n], rem)), valstk);
      } else if (pairp(x)) {
        return xaBeX64NormQvalLoop(cons([sym("eval"), head(x)], cons([sym("eval"), tail(x)], cons([sym("mkcons")], rem))), valstk);
      } else {
        return xaBeX64NormQvalLoop(rem, cons(x, valstk));
      }
    } else if (al_eq(tag, sym("mkcons"))) {
      const d = head(valstk);
      const a = head(tail(valstk));
      return xaBeX64NormQvalLoop(rem, cons(cons(a, d), tail(tail(valstk))));
    } else if (al_eq(tag, sym("mkmap"))) {
      return xaBeX64NormQvalLoop(rem, cons(cons(sym("__xa_map_lit"), head(valstk)), tail(valstk)));
    } else if (al_eq(tag, sym("mkvec"))) {
      return xaBeX64NormQvalTake(nth(1n, cmd), rem, valstk, null);
    } else {
      return xaBeX64NormQvalLoop(rem, valstk);
    }
  }
}

/** Pop k normalized elements off the value stack and wrap them in a __xa_vec_lit form. */
function xaBeX64NormQvalTake(k, rem, valstk, acc) {
  if ((k <= 0n)) {
    return xaBeX64NormQvalLoop(rem, cons(cons(sym("__xa_vec_lit"), acc), valstk));
  } else {
    return xaBeX64NormQvalTake(al_wrap((k - 1n)), rem, tail(valstk), cons(head(valstk), acc));
  }
}

/** Normalize a quoted constant datum (pairs, vectors, maps) for module quote interning. */
function xaBeX64NormQval(x) {
  return xaBeX64NormQvalLoop([[sym("eval"), x]], null);
}

/** Resolve an AIR function name to its x86-64 code label, defaulting to "xfn_<name>". */
function xaBeX64FnLbl(fname, fnLblMap) {
  const h = ((fnLblMap === null) ? null : fnLblMap.get(fname));
  if ((h === null)) {
    return ("xfn_" + fname);
  } else {
    return nth(0n, h);
  }
}

/**
 * Resolve a function or __xa_b_ builtin name to its static closure label, keeping
 * builtin closure lookup immune to user-function label map hijacking.
 */
function xaBeX64CloLbl(fname, fnLblMap) {
  if (((al_len(fname) >= 7n) && al_equal(al_sub(fname, 0n, 7n), "__xa_b_"))) {
    const bi = xaBuiltinInfo(al_sub(fname, 7n, al_len(fname)));
    if ((!(bi === null))) {
      return nth(2n, bi);
    } else {
      return null;
    }
  } else {
    const h = ((fnLblMap === null) ? null : fnLblMap.get(fname));
    if ((!(h === null))) {
      return nth(1n, h);
    } else {
      const bi = xaBuiltinInfo(fname);
      if ((!(bi === null))) {
        return nth(2n, bi);
      } else {
        return ("xclo_" + fname);
      }
    }
  }
}

/** Look up a compiled function's declared fixed arity in the function label table, or -1. */
function xaBeX64FnArity(fname, fnLblMap) {
  const h = ((fnLblMap === null) ? null : fnLblMap.get(fname));
  if ((h === null)) {
    return -1n;
  } else {
    return nth(2n, h);
  }
}

/**
 * Return all 25 caller-saved x86-64 registers (9 GPRs + 16 XMMs) clobbered
 * across C/runtime ABI calls.
 */
/** @returns {XaBeX64StrList} */
function xaBeX64CClobbers() {
  return [
    "rax",
    "rcx",
    "rdx",
    "rsi",
    "rdi",
    "r8",
    "r9",
    "r10",
    "r11",
    "xmm0",
    "xmm1",
    "xmm2",
    "xmm3",
    "xmm4",
    "xmm5",
    "xmm6",
    "xmm7",
    "xmm8",
    "xmm9",
    "xmm10",
    "xmm11",
    "xmm12",
    "xmm13",
    "xmm14",
    "xmm15"
  ];
}

/**
 * Identify runtime entry points that use the variadic (argc, argv_ptr) ABI
 * instead of fixed SysV argument registers (O(1) char-bucketed dispatch).
 */
/** @param {string} rtName @returns {boolean} */
function xaBeX64RtVariadicP(rtName) {
  if (((al_len(rtName) < 8n) || (!(al_at(rtName, 3n) === 98n)) || (!(al_at(rtName, 4n) === 95n)))) {
    return null;
  } else {
    switch (al_at(rtName, 5n)) {
      case 97n:
      {
        return (
          al_equal(rtName, "rt_b_append") ||
          (al_equal(rtName, "rt_b_apply") || al_equal(rtName, "rt_b_add"))
        );
      }
      case 101n:
      {
        return al_equal(rtName, "rt_b_error");
      }
      case 102n:
      {
        return (al_equal(rtName, "rt_b_funcall") || al_equal(rtName, "rt_b_fx_sub_v"));
      }
      case 108n:
      {
        return al_equal(rtName, "rt_b_list");
      }
      case 109n:
      {
        return al_equal(rtName, "rt_b_mul");
      }
      case 112n:
      {
        return (al_equal(rtName, "rt_b_print") || al_equal(rtName, "rt_b_print_err"));
      }
      case 115n:
      {
        return (al_equal(rtName, "rt_b_string_append") || al_equal(rtName, "rt_b_sub"));
      }
      case 118n:
      {
        return al_equal(rtName, "rt_b_vec");
      }
      case 120n:
      {
        return (
          al_equal(rtName, "rt_b_xa_jit_sandbox") ||
          (
            al_equal(rtName, "rt_b_xa_jit_sandbox_stats") ||
            al_equal(rtName, "rt_b_xa_jit_sandbox_isolated")
          )
        );
      }
      default:
      {
        return null;
      }
    }
  }
}

/**
 * Whitelist runtime routines proven not to trigger GC so call.rt sites can omit
 * safepoint flags and avoid forcing a counted GC frame (O(1) char-bucketed dispatch).
 */
/** @param {string} rtName @returns {boolean} */
function xaBeX64RtNogcP(rtName) {
  if ((al_len(rtName) < 6n)) {
    return null;
  } else if (((al_at(rtName, 3n) === 98n) && (al_at(rtName, 4n) === 95n))) {
    switch (al_at(rtName, 5n)) {
      case 98n:
      {
        return (
          al_equal(rtName, "rt_b_bytes_byte") ||
          (
            al_equal(rtName, "rt_b_bytes_u32_at") ||
            (al_equal(rtName, "rt_b_bytes_find_byte") || al_equal(rtName, "rt_b_bytes_skip_ws"))
          )
        );
      }
      case 99n:
      {
        return (al_equal(rtName, "rt_b_char_code") || al_equal(rtName, "rt_b_char_code_at"));
      }
      case 101n:
      {
        return (al_equal(rtName, "rt_b_eq") || al_equal(rtName, "rt_b_equal"));
      }
      case 102n:
      {
        return (
          al_equal(rtName, "rt_b_fx_add") ||
          (
            al_equal(rtName, "rt_b_fx_sub") ||
            (
              al_equal(rtName, "rt_b_fx_mul") ||
              (
                al_equal(rtName, "rt_b_fx_div") ||
                (
                  al_equal(rtName, "rt_b_fx_mod") ||
                  (
                    al_equal(rtName, "rt_b_fx_lt") ||
                    (
                      al_equal(rtName, "rt_b_fx_gt") ||
                      (
                        al_equal(rtName, "rt_b_fx_le") ||
                        (
                          al_equal(rtName, "rt_b_fx_ge") ||
                          (
                            al_equal(rtName, "rt_b_fx_eq") ||
                            (
                              al_equal(rtName, "rt_b_fxand") ||
                              (
                                al_equal(rtName, "rt_b_fxor") ||
                                (
                                  al_equal(rtName, "rt_b_fxxor") ||
                                  (
                                    al_equal(rtName, "rt_b_fxshl") ||
                                    (
                                      al_equal(rtName, "rt_b_fxshr") ||
                                      (
                                        al_equal(rtName, "rt_b_fx_sub_v") ||
                                        (
                                          al_equal(rtName, "rt_b_functionp") ||
                                          (
                                            al_equal(rtName, "rt_b_futurep") ||
                                            (
                                              al_equal(rtName, "rt_b_f64p") ||
                                              (
                                                al_equal(rtName, "rt_b_f64_vecp") ||
                                                (
                                                  al_equal(rtName, "rt_b_f32_vecp") ||
                                                  (
                                                    al_equal(rtName, "rt_b_f64_vec_len") ||
                                                    (
                                                      al_equal(rtName, "rt_b_f32_vec_len") ||
                                                      (
                                                        al_equal(rtName, "rt_b_f64_lt") ||
                                                        (al_equal(rtName, "rt_b_f64_gt") || al_equal(rtName, "rt_b_f64_eq"))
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
      case 103n:
      {
        return (al_equal(rtName, "rt_b_gt") || al_equal(rtName, "rt_b_ge"));
      }
      case 105n:
      {
        return (
          al_equal(rtName, "rt_b_i64_vecp") ||
          (
            al_equal(rtName, "rt_b_i32_vecp") ||
            (
              al_equal(rtName, "rt_b_i64_vec_len") ||
              (al_equal(rtName, "rt_b_i32_vec_len") || al_equal(rtName, "rt_b_i32_vec_ref"))
            )
          )
        );
      }
      case 108n:
      {
        return (
          al_equal(rtName, "rt_b_len") ||
          (
            al_equal(rtName, "rt_b_length") ||
            (al_equal(rtName, "rt_b_lt") || al_equal(rtName, "rt_b_le"))
          )
        );
      }
      case 109n:
      {
        return (
          al_equal(rtName, "rt_b_map_get") ||
          (
            al_equal(rtName, "rt_b_map_has") ||
            (
              al_equal(rtName, "rt_b_map_len") ||
              (
                al_equal(rtName, "rt_b_mapp") ||
                (
                  al_equal(rtName, "rt_b_map_get_raw") ||
                  (
                    al_equal(rtName, "rt_b_map_has_raw") ||
                    (al_equal(rtName, "rt_b_map_get_sym_raw") || al_equal(rtName, "rt_b_map_has_sym_raw"))
                  )
                )
              )
            )
          )
        );
      }
      case 110n:
      {
        return (
          al_equal(rtName, "rt_b_null") ||
          (
            al_equal(rtName, "rt_b_not") ||
            (
              al_equal(rtName, "rt_b_numberp") ||
              (al_equal(rtName, "rt_b_num_eq") || al_equal(rtName, "rt_b_nth"))
            )
          )
        );
      }
      case 112n:
      {
        return (al_equal(rtName, "rt_b_pairp") || al_equal(rtName, "rt_b_pidp"));
      }
      case 114n:
      {
        return (
          al_equal(rtName, "rt_b_recv_stash_take") ||
          (al_equal(rtName, "rt_b_recv_stash_put") || al_equal(rtName, "rt_b_recv_deadline"))
        );
      }
      case 115n:
      {
        return (
          al_equal(rtName, "rt_b_symbolp") ||
          (
            al_equal(rtName, "rt_b_stringp") ||
            (
              al_equal(rtName, "rt_b_slicep") ||
              (
                al_equal(rtName, "rt_b_string_length") ||
                (
                  al_equal(rtName, "rt_b_slice_len") ||
                  (
                    al_equal(rtName, "rt_b_string_eq_at") ||
                    (
                      al_equal(rtName, "rt_b_string_find") ||
                      (al_equal(rtName, "rt_b_slice_ref") || al_equal(rtName, "rt_b_slice_eq"))
                    )
                  )
                )
              )
            )
          )
        );
      }
      case 117n:
      {
        return (
          al_equal(rtName, "rt_b_u8_vecp") ||
          (
            al_equal(rtName, "rt_b_u8_vec_len") ||
            (
              al_equal(rtName, "rt_b_u8_vec_ref") ||
              (
                al_equal(rtName, "rt_b_u8_vec_find") ||
                (al_equal(rtName, "rt_b_u8_vec_sum") || al_equal(rtName, "rt_b_unix_close"))
              )
            )
          )
        );
      }
      case 118n:
      {
        return (al_equal(rtName, "rt_b_vecp") || al_equal(rtName, "rt_b_vec_len"));
      }
      default:
      {
        return null;
      }
    }
  } else {
    switch (al_at(rtName, 3n)) {
      case 97n:
      {
        return (
          al_equal(rtName, "rt_arena_enter") ||
          (
            al_equal(rtName, "rt_arena_exit_mv") ||
            (al_equal(rtName, "rt_arena_unwind_to") || al_equal(rtName, "rt_arena_unwind_to_depth"))
          )
        );
      }
      case 98n:
      {
        return al_equal(rtName, "rt_big_cmp_abs");
      }
      case 99n:
      {
        return (al_equal(rtName, "rt_cmp") || al_equal(rtName, "rt_cmp_i"));
      }
      case 101n:
      {
        return (al_equal(rtName, "rt_equal_bool") || al_equal(rtName, "rt_el_core"));
      }
      case 102n:
      {
        return (al_equal(rtName, "rt_f64_unbox") || al_equal(rtName, "rt_f64_both"));
      }
      case 109n:
      {
        return al_equal(rtName, "rt_map_get_str_range");
      }
      case 114n:
      {
        return (al_equal(rtName, "rt_rem_slot") || al_equal(rtName, "rt_ryu_ent_mv"));
      }
      case 115n:
      {
        return (
          al_equal(rtName, "rt_slice_chk") ||
          (al_equal(rtName, "rt_str_range_eq") || al_equal(rtName, "rt_sha256_blocks_shani"))
        );
      }
      case 118n:
      {
        return (al_equal(rtName, "rt_val_to_i64") || al_equal(rtName, "rt_val_to_raw_i64"));
      }
      default:
      {
        return null;
      }
    }
  }
}

/** Fast O(1) char-bucketed arity lookup for `rt_b_*` fixed-arity runtime helpers (returns -1 if unknown). */
function xaBeX64RtFixedArityB(rtName) {
  switch (al_at(rtName, 5n)) {
    case 97n:
    {
      if ((al_equal(rtName, "rt_b_at") ||
        al_equal(rtName, "rt_b_assoc") ||
        al_equal(rtName, "rt_b_append_file"))) {
        return 2n;
      } else {
        return -1n;
      }
    }
    case 98n:
    {
      if ((al_equal(rtName, "rt_b_bytes_byte") ||
        al_equal(rtName, "rt_b_bytes_u32") ||
        al_equal(rtName, "rt_b_bytes_u64") ||
        al_equal(rtName, "rt_b_bytes_concat"))) {
        return 1n;
      } else if ((al_equal(rtName, "rt_b_bytes_u32_at") ||
        al_equal(rtName, "rt_b_bytes_u64_at") ||
        al_equal(rtName, "rt_b_bytes_i64_at") ||
        al_equal(rtName, "rt_b_bytes_skip_ws") ||
        al_equal(rtName, "rt_b_bytes_scan_atom"))) {
        return 2n;
      } else if ((al_equal(rtName, "rt_b_bytes_patch_u32") ||
        al_equal(rtName, "rt_b_bytes_write_file") ||
        al_equal(rtName, "rt_b_bytes_find_byte"))) {
        return 3n;
      } else {
        return -1n;
      }
    }
    case 99n:
    {
      if (al_equal(rtName, "rt_b_cons")) {
        return 2n;
      } else if ((al_equal(rtName, "rt_b_car") ||
        al_equal(rtName, "rt_b_cdr") ||
        al_equal(rtName, "rt_b_cadr") ||
        al_equal(rtName, "rt_b_cddr") ||
        al_equal(rtName, "rt_b_caar") ||
        al_equal(rtName, "rt_b_cdar") ||
        al_equal(rtName, "rt_b_char_code"))) {
        return 1n;
      } else if (al_equal(rtName, "rt_b_char_code_at")) {
        return 2n;
      } else if (al_equal(rtName, "rt_b_cli_args")) {
        return 0n;
      } else {
        return -1n;
      }
    }
    case 101n:
    {
      if ((al_equal(rtName, "rt_b_eq") || al_equal(rtName, "rt_b_equal") || al_equal(rtName, "rt_b_elt"))) {
        return 2n;
      } else {
        return -1n;
      }
    }
    case 102n:
    {
      if ((al_equal(rtName, "rt_b_fx_add") ||
        al_equal(rtName, "rt_b_fx_sub") ||
        al_equal(rtName, "rt_b_fx_mul") ||
        al_equal(rtName, "rt_b_fx_div") ||
        al_equal(rtName, "rt_b_fx_mod") ||
        al_equal(rtName, "rt_b_fx_lt") ||
        al_equal(rtName, "rt_b_fx_gt") ||
        al_equal(rtName, "rt_b_fx_le") ||
        al_equal(rtName, "rt_b_fx_ge") ||
        al_equal(rtName, "rt_b_fx_eq") ||
        al_equal(rtName, "rt_b_fxand") ||
        al_equal(rtName, "rt_b_fxor") ||
        al_equal(rtName, "rt_b_fxxor") ||
        al_equal(rtName, "rt_b_fxshl") ||
        al_equal(rtName, "rt_b_fxshr") ||
        al_equal(rtName, "rt_b_f64_add") ||
        al_equal(rtName, "rt_b_f64_sub") ||
        al_equal(rtName, "rt_b_f64_mul") ||
        al_equal(rtName, "rt_b_f64_div") ||
        al_equal(rtName, "rt_b_f64_lt") ||
        al_equal(rtName, "rt_b_f64_gt") ||
        al_equal(rtName, "rt_b_f64_eq") ||
        al_equal(rtName, "rt_b_f64_vec_ref") ||
        al_equal(rtName, "rt_b_f64_vec_dot") ||
        al_equal(rtName, "rt_b_f64_vec_add") ||
        al_equal(rtName, "rt_b_f64_vec_mul") ||
        al_equal(rtName, "rt_b_f64_vec_scale") ||
        al_equal(rtName, "rt_b_f32_vec_make") ||
        al_equal(rtName, "rt_b_f32_vec_ref") ||
        al_equal(rtName, "rt_b_f32_vec_dot") ||
        al_equal(rtName, "rt_b_f32_vec_add") ||
        al_equal(rtName, "rt_b_f32_vec_scale"))) {
        return 2n;
      } else if ((al_equal(rtName, "rt_b_functionp") ||
        al_equal(rtName, "rt_b_futurep") ||
        al_equal(rtName, "rt_b_f64p") ||
        al_equal(rtName, "rt_b_f64_vecp") ||
        al_equal(rtName, "rt_b_f32_vecp") ||
        al_equal(rtName, "rt_b_f64") ||
        al_equal(rtName, "rt_b_f64_to_int") ||
        al_equal(rtName, "rt_b_f64_to_str") ||
        al_equal(rtName, "rt_b_f64_sqrt") ||
        al_equal(rtName, "rt_b_format_sexp") ||
        al_equal(rtName, "rt_b_format_program") ||
        al_equal(rtName, "rt_b_force") ||
        al_equal(rtName, "rt_b_future") ||
        al_equal(rtName, "rt_b_f64_vec_from_list") ||
        al_equal(rtName, "rt_b_f64_vec_len") ||
        al_equal(rtName, "rt_b_f64_vec_sum") ||
        al_equal(rtName, "rt_b_f32_vec_from_list") ||
        al_equal(rtName, "rt_b_f32_vec_len") ||
        al_equal(rtName, "rt_b_f32_vec_sum"))) {
        return 1n;
      } else if ((al_equal(rtName, "rt_b_f64_vec_axpy") ||
        al_equal(rtName, "rt_b_f64_vec_set") ||
        al_equal(rtName, "rt_b_f32_vec_set"))) {
        return 3n;
      } else {
        return -1n;
      }
    }
    case 103n:
    {
      if ((al_equal(rtName, "rt_b_gt") || al_equal(rtName, "rt_b_ge"))) {
        return 2n;
      } else {
        return -1n;
      }
    }
    case 104n:
    {
      if (al_equal(rtName, "rt_b_hmac_sha256")) {
        return 2n;
      } else {
        return -1n;
      }
    }
    case 105n:
    {
      if ((al_equal(rtName, "rt_b_int") ||
        al_equal(rtName, "rt_b_i64_vecp") ||
        al_equal(rtName, "rt_b_i32_vecp") ||
        al_equal(rtName, "rt_b_i64_vec_from_list") ||
        al_equal(rtName, "rt_b_i64_vec_len") ||
        al_equal(rtName, "rt_b_i64_vec_sum") ||
        al_equal(rtName, "rt_b_i32_vec_from_list") ||
        al_equal(rtName, "rt_b_i32_vec_len") ||
        al_equal(rtName, "rt_b_i32_vec_sum"))) {
        return 1n;
      } else if ((al_equal(rtName, "rt_b_i64_vec_make") ||
        al_equal(rtName, "rt_b_i64_vec_ref") ||
        al_equal(rtName, "rt_b_i32_vec_make") ||
        al_equal(rtName, "rt_b_i32_vec_ref") ||
        al_equal(rtName, "rt_b_i32_vec_add") ||
        al_equal(rtName, "rt_b_i32_vec_dot"))) {
        return 2n;
      } else if ((al_equal(rtName, "rt_b_i64_vec_set") || al_equal(rtName, "rt_b_i32_vec_set"))) {
        return 3n;
      } else {
        return -1n;
      }
    }
    case 108n:
    {
      if ((al_equal(rtName, "rt_b_len") || al_equal(rtName, "rt_b_length"))) {
        return 1n;
      } else if ((al_equal(rtName, "rt_b_lt") || al_equal(rtName, "rt_b_le"))) {
        return 2n;
      } else {
        return -1n;
      }
    }
    case 109n:
    {
      if ((al_equal(rtName, "rt_b_map_get") ||
        al_equal(rtName, "rt_b_map_has") ||
        al_equal(rtName, "rt_b_map_del") ||
        al_equal(rtName, "rt_b_map_get_raw") ||
        al_equal(rtName, "rt_b_map_has_raw") ||
        al_equal(rtName, "rt_b_map_get_sym_raw") ||
        al_equal(rtName, "rt_b_map_has_sym_raw") ||
        al_equal(rtName, "rt_b_map_merge") ||
        al_equal(rtName, "rt_b_member") ||
        al_equal(rtName, "rt_b_make_pid"))) {
        return 2n;
      } else if (al_equal(rtName, "rt_b_map_put")) {
        return 3n;
      } else if ((al_equal(rtName, "rt_b_mapp") ||
        al_equal(rtName, "rt_b_map_len") ||
        al_equal(rtName, "rt_b_map_keys") ||
        al_equal(rtName, "rt_b_map_from_pairs") ||
        al_equal(rtName, "rt_b_mmap_file") ||
        al_equal(rtName, "rt_b_monitor"))) {
        return 1n;
      } else if (al_equal(rtName, "rt_b_make_map")) {
        return 0n;
      } else {
        return -1n;
      }
    }
    case 110n:
    {
      if (al_equal(rtName, "rt_b_nth")) {
        return 2n;
      } else if ((al_equal(rtName, "rt_b_null") ||
        al_equal(rtName, "rt_b_not") ||
        al_equal(rtName, "rt_b_numberp") ||
        al_equal(rtName, "rt_b_number_to_string"))) {
        return 1n;
      } else if ((al_equal(rtName, "rt_b_num_eq") || al_equal(rtName, "rt_b_node_listen"))) {
        return 2n;
      } else if (al_equal(rtName, "rt_b_node_connect")) {
        return 3n;
      } else {
        return -1n;
      }
    }
    case 112n:
    {
      if ((al_equal(rtName, "rt_b_pairp") ||
        al_equal(rtName, "rt_b_pidp") ||
        al_equal(rtName, "rt_b_parse_lisp") ||
        al_equal(rtName, "rt_b_par_run") ||
        al_equal(rtName, "rt_b_proc_spawn") ||
        al_equal(rtName, "rt_b_proc_read_line") ||
        al_equal(rtName, "rt_b_proc_wait"))) {
        return 1n;
      } else if ((al_equal(rtName, "rt_b_pmap") ||
        al_equal(rtName, "rt_b_pmap_vec") ||
        al_equal(rtName, "rt_b_proc_write"))) {
        return 2n;
      } else if (al_equal(rtName, "rt_b_put")) {
        return 3n;
      } else if (al_equal(rtName, "rt_b_pfold")) {
        return 4n;
      } else {
        return -1n;
      }
    }
    case 114n:
    {
      if ((al_equal(rtName, "rt_b_reverse") ||
        al_equal(rtName, "rt_b_read_file") ||
        al_equal(rtName, "rt_b_recv_timeout") ||
        al_equal(rtName, "rt_b_recv_deadline") ||
        al_equal(rtName, "rt_b_recv_mbox_raw") ||
        al_equal(rtName, "rt_b_recv_stash_put"))) {
        return 1n;
      } else if ((al_equal(rtName, "rt_b_read_line") ||
        al_equal(rtName, "rt_b_recv") ||
        al_equal(rtName, "rt_b_recv_stash_take"))) {
        return 0n;
      } else {
        return -1n;
      }
    }
    case 115n:
    {
      if ((al_equal(rtName, "rt_b_symbolp") ||
        al_equal(rtName, "rt_b_stringp") ||
        al_equal(rtName, "rt_b_slicep") ||
        al_equal(rtName, "rt_b_string_length") ||
        al_equal(rtName, "rt_b_slice_len") ||
        al_equal(rtName, "rt_b_str") ||
        al_equal(rtName, "rt_b_sym") ||
        al_equal(rtName, "rt_b_string_downcase") ||
        al_equal(rtName, "rt_b_string_to_symbol") ||
        al_equal(rtName, "rt_b_symbol_to_string") ||
        al_equal(rtName, "rt_b_string_to_number") ||
        al_equal(rtName, "rt_b_sha256") ||
        al_equal(rtName, "rt_b_sys_stat") ||
        al_equal(rtName, "rt_b_sys_lstat") ||
        al_equal(rtName, "rt_b_sys_readlink") ||
        al_equal(rtName, "rt_b_sys_mkdir") ||
        al_equal(rtName, "rt_b_sys_unlink") ||
        al_equal(rtName, "rt_b_sys_readdir") ||
        al_equal(rtName, "rt_b_slice_to_string") ||
        al_equal(rtName, "rt_b_slice_to_symbol"))) {
        return 1n;
      } else if ((al_equal(rtName, "rt_b_string_ref") ||
        al_equal(rtName, "rt_b_string_join") ||
        al_equal(rtName, "rt_b_spawn") ||
        al_equal(rtName, "rt_b_send") ||
        al_equal(rtName, "rt_b_sys_rename") ||
        al_equal(rtName, "rt_b_sys_exec") ||
        al_equal(rtName, "rt_b_slice_ref") ||
        al_equal(rtName, "rt_b_slice_eq"))) {
        return 2n;
      } else if ((al_equal(rtName, "rt_b_substring") ||
        al_equal(rtName, "rt_b_string_eq_at") ||
        al_equal(rtName, "rt_b_string_find") ||
        al_equal(rtName, "rt_b_slice"))) {
        return 3n;
      } else if ((al_equal(rtName, "rt_b_sys_argv") ||
        al_equal(rtName, "rt_b_sys_time_ns") ||
        al_equal(rtName, "rt_b_sys_getcwd") ||
        al_equal(rtName, "rt_b_self"))) {
        return 0n;
      } else {
        return -1n;
      }
    }
    case 117n:
    {
      if ((al_equal(rtName, "rt_b_unix_listen") ||
        al_equal(rtName, "rt_b_unix_accept") ||
        al_equal(rtName, "rt_b_unix_connect") ||
        al_equal(rtName, "rt_b_unix_read_line") ||
        al_equal(rtName, "rt_b_unix_close") ||
        al_equal(rtName, "rt_b_u8_vecp") ||
        al_equal(rtName, "rt_b_u8_vec_from_list") ||
        al_equal(rtName, "rt_b_u8_vec_len") ||
        al_equal(rtName, "rt_b_u8_vec_sum"))) {
        return 1n;
      } else if ((al_equal(rtName, "rt_b_unix_write") ||
        al_equal(rtName, "rt_b_u8_vec_make") ||
        al_equal(rtName, "rt_b_u8_vec_ref"))) {
        return 2n;
      } else if ((al_equal(rtName, "rt_b_unix_read_line_bounded") ||
        al_equal(rtName, "rt_b_unix_write_bounded") ||
        al_equal(rtName, "rt_b_u8_vec_set") ||
        al_equal(rtName, "rt_b_u8_vec_find"))) {
        return 3n;
      } else {
        return -1n;
      }
    }
    case 118n:
    {
      if (al_equal(rtName, "rt_b_vec_ref")) {
        return 2n;
      } else if ((al_equal(rtName, "rt_b_vecp") || al_equal(rtName, "rt_b_vec_len"))) {
        return 1n;
      } else if (al_equal(rtName, "rt_b_vec_set")) {
        return 3n;
      } else {
        return -1n;
      }
    }
    case 119n:
    {
      if (al_equal(rtName, "rt_b_write_stdout")) {
        return 1n;
      } else if ((al_equal(rtName, "rt_b_write_file") || al_equal(rtName, "rt_b_write_elf_raw"))) {
        return 2n;
      } else {
        return -1n;
      }
    }
    case 120n:
    {
      if (al_equal(rtName, "rt_b_xa_try")) {
        return 1n;
      } else if (al_equal(rtName, "rt_b_xa_jit_call")) {
        return 3n;
      } else {
        return -1n;
      }
    }
    default:
    {
      return -1n;
    }
  }
}

/** Lookup table for fixed-arity runtime helpers (O(1) char-bucketed dispatch; returns -1 if unknown). */
function xaBeX64RtFixedArity1(rtName) {
  if ((al_len(rtName) < 6n)) {
    return -1n;
  } else if (((al_at(rtName, 3n) === 98n) && (al_at(rtName, 4n) === 95n))) {
    return xaBeX64RtFixedArityB(rtName);
  } else {
    return xaBeX64RtFixedArity2(rtName);
  }
}

/** Lookup table for non-`rt_b_*` fixed-arity runtime helpers, or -1 if unknown. */
function xaBeX64RtFixedArity2(rtName) {
  switch (al_at(rtName, 3n)) {
    case 97n:
    {
      if (al_equal(rtName, "rt_alloc")) {
        return 1n;
      } else if (al_equal(rtName, "rt_add2")) {
        return 2n;
      } else if (al_equal(rtName, "rt_alloc_clo")) {
        return 4n;
      } else if ((al_equal(rtName, "rt_arena_enter") || al_equal(rtName, "rt_arena_exit_mv"))) {
        return 0n;
      } else if (al_equal(rtName, "rt_arena_exit")) {
        return 1n;
      } else if ((al_equal(rtName, "rt_arena_unwind_to") || al_equal(rtName, "rt_arena_unwind_to_depth"))) {
        return 2n;
      } else {
        return -1n;
      }
    }
    case 99n:
    {
      if ((al_equal(rtName, "rt_cmp") ||
        al_equal(rtName, "rt_cmp_i") ||
        al_equal(rtName, "rt_cstr_to_num") ||
        al_equal(rtName, "rt_call_clo_vec"))) {
        return 2n;
      } else if (al_equal(rtName, "rt_call_clo")) {
        return 3n;
      } else if (al_equal(rtName, "rt_clone_thread")) {
        return 4n;
      } else {
        return -1n;
      }
    }
    case 100n:
    {
      if (al_equal(rtName, "rt_div2")) {
        return 2n;
      } else {
        return -1n;
      }
    }
    case 101n:
    {
      if (al_equal(rtName, "rt_equal_bool")) {
        return 2n;
      } else {
        return -1n;
      }
    }
    case 102n:
    {
      if ((al_equal(rtName, "rt_f64_unbox") ||
        al_equal(rtName, "rt_f64_box") ||
        al_equal(rtName, "rt_f64_box_slow") ||
        al_equal(rtName, "rt_f64_to_str_raw") ||
        al_equal(rtName, "rt_fbip_reverse"))) {
        return 1n;
      } else if ((al_equal(rtName, "rt_fbip_vec_set") || al_equal(rtName, "rt_fbip_map_put"))) {
        return 3n;
      } else {
        return -1n;
      }
    }
    case 105n:
    {
      if (al_equal(rtName, "rt_i64_to_val")) {
        return 1n;
      } else {
        return -1n;
      }
    }
    case 106n:
    {
      if (al_equal(rtName, "rt_jit_invoke_tramp")) {
        return 7n;
      } else {
        return -1n;
      }
    }
    case 109n:
    {
      if ((al_equal(rtName, "rt_mul2") || al_equal(rtName, "rt_mod2"))) {
        return 2n;
      } else if (al_equal(rtName, "rt_map_get_str_range")) {
        return 4n;
      } else {
        return -1n;
      }
    }
    case 110n:
    {
      if (al_equal(rtName, "rt_neg")) {
        return 1n;
      } else {
        return -1n;
      }
    }
    case 112n:
    {
      if ((al_equal(rtName, "rt_prim_oob") || al_equal(rtName, "rt_prim_oob_val"))) {
        return 0n;
      } else {
        return -1n;
      }
    }
    case 114n:
    {
      if (al_equal(rtName, "rt_rem_slot")) {
        return 2n;
      } else {
        return -1n;
      }
    }
    case 115n:
    {
      if ((al_equal(rtName, "rt_sub2") || al_equal(rtName, "rt_str_append2"))) {
        return 2n;
      } else if (al_equal(rtName, "rt_sb_longjmp")) {
        return 1n;
      } else if ((al_equal(rtName, "rt_slice_chk") ||
        al_equal(rtName, "rt_str_range_to_str") ||
        al_equal(rtName, "rt_str_range_to_sym") ||
        al_equal(rtName, "rt_sha256_blocks_shani"))) {
        return 3n;
      } else if (al_equal(rtName, "rt_str_range_eq")) {
        return 4n;
      } else {
        return -1n;
      }
    }
    case 117n:
    {
      if ((al_equal(rtName, "rt_unwind_return") || al_equal(rtName, "rt_u64_to_val"))) {
        return 1n;
      } else {
        return -1n;
      }
    }
    case 118n:
    {
      if ((al_equal(rtName, "rt_val_to_i64") || al_equal(rtName, "rt_val_to_raw_i64"))) {
        return 1n;
      } else if ((al_equal(rtName, "rt_vref_f64s") || al_equal(rtName, "rt_vref_i64s"))) {
        return 2n;
      } else {
        return -1n;
      }
    }
    default:
    {
      return -1n;
    }
  }
}

/**
 * Build the runtime ABI descriptor (name, arity, variadic-p, gc-p, clobbers, kind)
 * driving MIR safepoint flags and call.rt / tailcall.rt lowering.
 */
function xaBeX64RtAbi(rtName) {
  const varP = xaBeX64RtVariadicP(rtName);
  const arity = (al_truthy(varP) ? -1n : xaBeX64RtFixedArity1(rtName));
  const gcP = al_bool((!al_truthy(xaBeX64RtNogcP(rtName))));
  const clobs = xaBeX64CClobbers();
  const kind = (al_truthy(varP) ? sym("variadic") : sym("fixed"));
  return [rtName, arity, varP, gcP, clobs, kind];
}

/** Map an x86-64 GPR name ("rax".."r15") to its hardware encoding index 0..15, or -1. */
function xaBeX64GprId(rname) {
  if ((!stringp(rname))) {
    return -1n;
  } else {
    const n = al_len(rname);
    if ((n === 3n)) {
      if ((!(al_at(rname, 0n) === 114n))) {
        return -1n;
      } else {
        switch (al_at(rname, 1n)) {
          case 97n:
          {
            if ((al_at(rname, 2n) === 120n)) {
              return 0n;
            } else {
              return -1n;
            }
          }
          case 99n:
          {
            if ((al_at(rname, 2n) === 120n)) {
              return 1n;
            } else {
              return -1n;
            }
          }
          case 100n:
          {
            switch (al_at(rname, 2n)) {
              case 120n:
              {
                return 2n;
              }
              case 105n:
              {
                return 7n;
              }
              default:
              {
                return -1n;
              }
            }
          }
          case 98n:
          {
            switch (al_at(rname, 2n)) {
              case 120n:
              {
                return 3n;
              }
              case 112n:
              {
                return 5n;
              }
              default:
              {
                return -1n;
              }
            }
          }
          case 115n:
          {
            switch (al_at(rname, 2n)) {
              case 112n:
              {
                return 4n;
              }
              case 105n:
              {
                return 6n;
              }
              default:
              {
                return -1n;
              }
            }
          }
          case 49n:
          {
            const c2 = al_at(rname, 2n);
            if (((c2 >= 48n) && (c2 <= 53n))) {
              return al_wrap((10n + al_wrap((c2 - 48n))));
            } else {
              return -1n;
            }
          }
          default:
          {
            return -1n;
          }
        }
      }
    } else if ((n === 2n)) {
      if ((!(al_at(rname, 0n) === 114n))) {
        return -1n;
      } else {
        switch (al_at(rname, 1n)) {
          case 56n:
          {
            return 8n;
          }
          case 57n:
          {
            return 9n;
          }
          default:
          {
            return -1n;
          }
        }
      }
    } else {
      return -1n;
    }
  }
}

/** Map an x86-64 XMM register name ("xmm0".."xmm15") to its index 0..15, or -1. */
function xaBeX64XmmId(rname) {
  if ((!stringp(rname))) {
    return -1n;
  } else {
    const n = al_len(rname);
    if (((n === 4n) &&
      (al_at(rname, 0n) === 120n) &&
      (al_at(rname, 1n) === 109n) &&
      (al_at(rname, 2n) === 109n))) {
      const c3 = al_at(rname, 3n);
      if (((c3 >= 48n) && (c3 <= 57n))) {
        return al_wrap((c3 - 48n));
      } else {
        return -1n;
      }
    } else if (((n === 5n) &&
      (al_at(rname, 0n) === 120n) &&
      (al_at(rname, 1n) === 109n) &&
      (al_at(rname, 2n) === 109n) &&
      (al_at(rname, 3n) === 49n))) {
      const c4 = al_at(rname, 4n);
      if (((c4 >= 48n) && (c4 <= 53n))) {
        return al_wrap((10n + al_wrap((c4 - 48n))));
      } else {
        return -1n;
      }
    } else {
      return -1n;
    }
  }
}

/**
 * Parse a 256-bit "ymmN" edge-copy location name (tagged by `xa-be-x64-ymm-loc` for 32-byte vector vregs) to its
 * register id, or -1.
 */
function xaBeX64YmmId(rname) {
  if ((!stringp(rname))) {
    return -1n;
  } else {
    const n = al_len(rname);
    if (((n === 4n) &&
      (al_at(rname, 0n) === 121n) &&
      (al_at(rname, 1n) === 109n) &&
      (al_at(rname, 2n) === 109n))) {
      const c3 = al_at(rname, 3n);
      if (((c3 >= 48n) && (c3 <= 57n))) {
        return al_wrap((c3 - 48n));
      } else {
        return -1n;
      }
    } else if (((n === 5n) &&
      (al_at(rname, 0n) === 121n) &&
      (al_at(rname, 1n) === 109n) &&
      (al_at(rname, 2n) === 109n) &&
      (al_at(rname, 3n) === 49n))) {
      const c4 = al_at(rname, 4n);
      if (((c4 >= 48n) && (c4 <= 53n))) {
        return al_wrap((10n + al_wrap((c4 - 48n))));
      } else {
        return -1n;
      }
    } else {
      return -1n;
    }
  }
}

/**
 * Retag an XMM register location of a 32-byte vector vreg as "ymmN" so parallel copies move all 256 bits; a
 * 256-bit vector is never spilled (its 16-byte slots cannot hold it), so any other location fails closed.
 */
function xaBeX64YmmLoc(loc) {
  const xid = xaBeX64XmmId(loc);
  if ((xid >= 0n)) {
    return ("ymm" + String(xid));
  } else {
    throw new Error(("x64 SIMD: 256-bit vector not register-resident at a block edge: " + formatSexp(loc)));
  }
}

/**
 * Frame descriptor:
 * (vec 'x64-frame counted-p frameless-p n-gc-ra max-stage-slots n-tot
 *      stage-start saved-roots-regs saved-raw-offs raw-off-map
 *      tmp0-off tmp1-off tmp2-off tmp3-off raw-sub total-frame-bytes vrep-m has-simd live-m
 *      prof-fid prof-off alloca-base alloca-map
 *      pos-after-prof top-used xloc-map)
 * Frame accessor: whether the prologue emits a GC-scanned counted slot header.
 */
function xaBeX64FrCountedP(fr) {
  return al_at(fr, 1n);
}

/** Frame accessor: whether the function omits push rbp / mov rbp, rsp completely. */
function xaBeX64FrFramelessP(fr) {
  return al_at(fr, 2n);
}

/** Frame accessor: count of RA-assigned GC spill slots plus saved callee-root slots. */
function xaBeX64FrNGcRa(fr) {
  return al_at(fr, 3n);
}

/** Frame accessor: peak GC-rooted call/closure/arena staging slots needed in this function. */
function xaBeX64FrMaxStage(fr) {
  return al_at(fr, 4n);
}

/** Frame accessor: total GC-scanned qwords pushed below rbp (RA GC slots + staging slots). */
function xaBeX64FrNTot(fr) {
  return al_at(fr, 5n);
}

/** Frame accessor: starting GC-slot index of the reusable call/closure staging area. */
function xaBeX64FrStageStart(fr) {
  return al_at(fr, 6n);
}

/** Frame accessor: ordered list of callee-saved root GPR names preserved across the call. */
function xaBeX64FrSavedRoots(fr) {
  return al_at(fr, 7n);
}

/** Frame accessor: (reg . rbp-disp) pairs for saving callee-saved roots in uncounted frames. */
function xaBeX64FrSavedRawOffs(fr) {
  return al_at(fr, 8n);
}

/** Frame accessor: map from RA raw/SIMD spill slot index to negative rbp byte displacement. */
function xaBeX64FrRawMap(fr) {
  return al_at(fr, 9n);
}

/** Frame accessor: rbp offset of 16B-aligned backend scratch region tmp0. */
function xaBeX64FrTmp0(fr) {
  return al_at(fr, 10n);
}

/** Frame accessor: rbp offset of 16B-aligned backend scratch region tmp1. */
function xaBeX64FrTmp1(fr) {
  return al_at(fr, 11n);
}

/** Frame accessor: rbp offset of 16B-aligned backend scratch region tmp2. */
function xaBeX64FrTmp2(fr) {
  return al_at(fr, 12n);
}

/** Frame accessor: rbp offset of 16B-aligned backend scratch region tmp3. */
function xaBeX64FrTmp3(fr) {
  return al_at(fr, 13n);
}

/** Frame accessor: bytes to subtract from rsp below the pushed GC header+slots. */
function xaBeX64FrRawSub(fr) {
  return al_at(fr, 14n);
}

/** Frame accessor: total 16B-aligned frame bytes allocated below saved rbp. */
function xaBeX64FrTotBytes(fr) {
  return al_at(fr, 15n);
}

/** Frame accessor: map from vreg id to normalized representation (e.g. "simd", "f64", "val"). */
function xaBeX64FrVrepM(fr) {
  return al_at(fr, 16n);
}

/** Frame accessor: whether any vreg uses 128-bit SIMD, forcing 16-byte XMM save/restore. */
function xaBeX64FrHasSimd(fr) {
  return al_at(fr, 17n);
}

/** Frame accessor: set of vreg ids with non-negative live intervals (filters dead defs/params). */
function xaBeX64FrLiveM(fr) {
  return al_at(fr, 18n);
}

/** Frame accessor: numeric profiler function id from (prof-fid N), or nil when unprofiled. */
function xaBeX64FrProfFid(fr) {
  return al_at(fr, 19n);
}

/** Frame accessor: rbp offset of the 8-byte RDTSC entry timestamp slot when profiling is enabled. */
function xaBeX64FrProfOff(fr) {
  return al_at(fr, 20n);
}

/** Frame accessor: lowest negative rbp displacement anchoring l.alloca raw stack buffers. */
function xaBeX64FrAllocaBase(fr) {
  return al_at(fr, 21n);
}

/** Frame accessor: map from l.alloca destination vreg name to byte offset from alloca-base. */
function xaBeX64FrAllocaMap(fr) {
  return al_at(fr, 22n);
}

/** Frame accessor: frame byte offset immediately after the optional profiler timestamp slot. */
function xaBeX64FrPosAfterProf(fr) {
  return al_at(fr, 23n);
}

/** Frame accessor: total bytes occupied by GC header and slots above the raw frame area. */
function xaBeX64FrTopUsed(fr) {
  return al_at(fr, 24n);
}

/** Frame accessor: pre-resolved map from AIR vreg name directly to its concrete x86-64 operand. */
function xaBeX64FrXlocMap(fr) {
  return al_at(fr, 25n);
}

/** Test whether an AIR attribute list carries a truthy boolean flag (bare or (key val)). */
function xaBeX64AttrFlagP(attrs, key) {
  const h = xaAirVGetAttr(attrs, key);
  if ((h === null)) {
    return xaAirVHasAttrP(attrs, key);
  } else {
    return al_bool((!(tail(h) === null)));
  }
}

/**
 * True when operand `op` is a vreg defined by `l.shl x k` with a constant 3 <= k < 64: its low three bits are
 * already zero, so an `l.fix.word` tag mask on it is a no-op.
 */
function xaBeX64OpShl3P(op, airFn) {
  if ((!(al_eq(xaAirVOpTag(op), sym("var"))))) {
    return null;
  } else {
    const ve = xaAirVValEntry(xaAirVOpArg1(op), xaAirFnValtbl(airFn));
    if (((ve === null) ||
      (!(al_equal(String(nth(5n, ve)), "l.shl"))) ||
      (!(numberp(nth(3n, ve)))) ||
      (!(numberp(nth(4n, ve)))) ||
      (nth(3n, ve) < 0n) ||
      (nth(4n, ve) < 0n) ||
      (nth(3n, ve) >= xaAirVNblks(xaAirFnBlocks(airFn))))) {
      return null;
    } else {
      const blk = xaAirVBlkAt(xaAirFnBlocks(airFn), nth(3n, ve));
      const insts = xaAirBlkInsts(blk);
      const dins = ((nth(4n, ve) < xaAirVNinsts(insts)) ? xaAirVInstAt(insts, nth(4n, ve)) : null);
      const dds = ((dins === null) ? null : xaAirInstDsts(dins));
      const a = ((dins === null) ? null : xaAirInstArgs(dins));
      return (
        al_bool((!(dins === null))) &&
        (
          al_equal(String(xaAirInstOp(dins)), "l.shl") &&
          (
            pairp(dds) &&
            (
              al_bool((tail(dds) === null)) &&
              (
                al_equal(xaAirVDstName(head(dds)), xaAirVOpArg1(op)) &&
                (
                  al_equal(String(xaAirVDstType(head(dds))), "i64") &&
                  (
                    pairp(a) &&
                    (
                      pairp(tail(a)) &&
                      (
                        al_eq(xaAirVOpTag(nth(1n, a)), sym("imm-i")) &&
                        (
                          numberp(xaAirVOpArg1(nth(1n, a))) &&
                          (al_bool((xaAirVOpArg1(nth(1n, a)) >= 3n)) && al_bool((xaAirVOpArg1(nth(1n, a)) < 64n)))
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
  }
}

/** Verify all switch arm keys are fixnum-sized integers and find their [min, max] bounds. */
function xaBeX64SwitchJtblScan(arms, scrutValP, mn, mx, n) {
  if ((arms === null)) {
    return [n, mn, mx];
  } else {
    const key = xaAirVOpArg1(head(arms));
    if (((!numberp(key)) || f64p(key) || (!al_truthy(xaBeX64FixnumFits(key))))) {
      return null;
    } else {
      const nmn = (((mn === null) || (key < mn)) ? key : mn);
      const nmx = (((mx === null) || (key > mx)) ? key : mx);
      return xaBeX64SwitchJtblScan(tail(arms), scrutValP, nmn, nmx, al_wrap((n + 1n)));
    }
  }
}

/**
 * Decide whether a switch terminator qualifies for dense jump-table lowering
 * (>=4 integer arms, span <= 256, density <= 2*n + 8) and extract its dispatch descriptor.
 */
function xaBeX64SwitchJtblInfo(args, valtbl) {
  if ((!pairp(args))) {
    return null;
  } else {
    const opScrut = head(args);
    const sty = xaAirVOpType(opScrut, valtbl);
    const scrutValP = xaAirVTypeIsP(sty, "val");
    const revRest = reverse(tail(args));
    const defBref = head(revRest);
    const arms = reverse(tail(revRest));
    const sc = xaBeX64SwitchJtblScan(arms, scrutValP, null, null, 0n);
    if ((sc === null)) {
      return null;
    } else {
      const n = nth(0n, sc);
      const mn = nth(1n, sc);
      const mx = nth(2n, sc);
      const span = ((mx - mn) + 1n);
      if (((n >= 4n) && (span > 0n) && (span <= 256n) && (span <= (al_wrap((2n * n)) + 8n)))) {
        return [opScrut, scrutValP, mn, span, arms, defBref];
      } else {
        return null;
      }
    }
  }
}

/** Scan allocated vregs to find the highest raw-slot index and mark which slots hold 16B SIMD values. */
function xaBeX64ScanRawSlots(vregs, i, n, locMap, simdM, maxIdx) {
  if ((i >= n)) {
    return cons(simdM, maxIdx);
  } else {
    const vr = al_vec_ref(vregs, i);
    const vid = xaAirRaVregId(vr);
    const rep = xaAirRaVregRep(vr);
    const loc = locMap.get(vid);
    if (((!(loc === null)) && al_truthy(xaAirRaRawSlotP(loc)))) {
      const sidx = nth(1n, loc);
      const nmax = ((sidx > maxIdx) ? sidx : maxIdx);
      const nsm = (al_equal(rep, "simd") ? mapPut(simdM, sidx, true) : simdM);
      return xaBeX64ScanRawSlots(vregs, al_wrap((i + 1n)), n, locMap, nsm, nmax);
    } else {
      return xaBeX64ScanRawSlots(vregs, al_wrap((i + 1n)), n, locMap, simdM, maxIdx);
    }
  }
}

/** Detect whether any MIR vreg has "simd" representation so XMM helpers preserve full 128-bit lanes. */
function xaBeX64VregsHasSimdP(vregs, i, n) {
  if ((i >= n)) {
    return null;
  } else if (al_equal(xaAirRaVregRep(al_vec_ref(vregs, i)), "simd")) {
    return true;
  } else {
    return xaBeX64VregsHasSimdP(vregs, al_wrap((i + 1n)), n);
  }
}

/** Partition raw spill slot indices 0..max into 16-byte SIMD slots and 8-byte scalar slots. */
/** @param {bigint} i @param {bigint} maxIdx @param {XaBeX64I64List} s16Acc @param {XaBeX64I64List} s8Acc @returns {[XaBeX64I64List, XaBeX64I64List]} */
function xaBeX64SplitRawSlots(i, maxIdx, simdM, s16Acc, s8Acc) {
  if ((i > maxIdx)) {
    return cons(reverse(s16Acc), reverse(s8Acc));
  } else if (simdM.has(i)) {
    return xaBeX64SplitRawSlots(al_wrap((i + 1n)), maxIdx, simdM, cons(i, s16Acc), s8Acc);
  } else {
    return xaBeX64SplitRawSlots(al_wrap((i + 1n)), maxIdx, simdM, s16Acc, cons(i, s8Acc));
  }
}

/** Assign 16-byte-aligned negative rbp offsets to each SIMD raw spill slot. */
/** @param {XaBeX64I64List} slots @param {bigint} basePos @param {XaBeX64SlotMap} m @returns {XaBeX64SlotMap} */
function xaBeX64Map16bSlots(slots, basePos, m) {
  if ((slots === null)) {
    return m;
  } else {
    const npos = al_wrap((basePos + 16n));
    return xaBeX64Map16bSlots(tail(slots), npos, mapPut(m, head(slots), al_wrap((0n - npos))));
  }
}

/** Assign 8-byte negative rbp offsets to each scalar raw spill slot. */
/** @param {XaBeX64I64List} slots @param {bigint} basePos @param {XaBeX64SlotMap} m @returns {XaBeX64SlotMap} */
function xaBeX64Map8bSlots(slots, basePos, m) {
  if ((slots === null)) {
    return m;
  } else {
    const npos = al_wrap((basePos + 8n));
    return xaBeX64Map8bSlots(tail(slots), npos, mapPut(m, head(slots), al_wrap((0n - npos))));
  }
}

/** Unwrap RA saved-root entries into a plain list of callee-saved GPR names. */
/** @param {XaBeX64StrList} acc @returns {XaBeX64StrList} */
function xaBeX64ExtractRootRegs(savedRoots, acc) {
  if ((savedRoots === null)) {
    return reverse(acc);
  } else {
    const it = head(savedRoots);
    const r = (pairp(it) ? tail(it) : it);
    return xaBeX64ExtractRootRegs(tail(savedRoots), cons(r, acc));
  }
}

/** Assign 8-byte negative rbp save offsets for callee-saved roots in uncounted frames. */
/** @param {XaBeX64StrList} regs @param {bigint} basePos @param {XaBeX64RegOffList} acc @returns {XaBeX64RegOffList} */
function xaBeX64MapSavedRegs(regs, basePos, acc) {
  if ((regs === null)) {
    return reverse(acc);
  } else {
    const npos = al_wrap((basePos + 8n));
    return xaBeX64MapSavedRegs(tail(regs), npos, cons(cons(head(regs), al_wrap((0n - npos))), acc));
  }
}

/** Count GPR versus FP/SIMD function parameters to detect SysV register overflow (>6 GPR or >8 XMM). */
/** @param {bigint} gcnt @param {bigint} fcnt @returns {XaBeX64I64Pair} */
function xaBeX64CountParamsKinds(params, gcnt, fcnt) {
  if ((params === null)) {
    return cons(gcnt, fcnt);
  } else {
    const pty = xaAirVParamType(head(params));
    const rk = xaAirRaRepKind(xaAirRaNormRep(((pty === null) ? "val" : pty)));
    if ((al_eq(rk, sym("fp")) || al_eq(rk, sym("simd")))) {
      return xaBeX64CountParamsKinds(tail(params), gcnt, al_wrap((fcnt + 1n)));
    } else {
      return xaBeX64CountParamsKinds(tail(params), al_wrap((gcnt + 1n)), fcnt);
    }
  }
}

/** Count GPR versus FP/SIMD call arguments to detect extra-arg staging needs. */
/** @param {bigint} gcnt @param {bigint} fcnt @returns {XaBeX64I64Pair} */
function xaBeX64CountArgsKinds(args, gcnt, fcnt, valtbl) {
  if ((args === null)) {
    return cons(gcnt, fcnt);
  } else {
    const oty = xaAirVOpType(head(args), valtbl);
    const rk = xaAirRaRepKind(xaAirRaNormRep(((oty === null) ? "val" : oty)));
    if ((al_eq(rk, sym("fp")) || al_eq(rk, sym("simd")))) {
      return xaBeX64CountArgsKinds(tail(args), gcnt, al_wrap((fcnt + 1n)), valtbl);
    } else {
      return xaBeX64CountArgsKinds(tail(args), al_wrap((gcnt + 1n)), fcnt, valtbl);
    }
  }
}

/** Return true if a call's arguments exceed x86-64's 6 GPR or 8 XMM argument registers. */
function xaBeX64ExtraArgsNeedP(args, valtbl) {
  const kc = xaBeX64CountArgsKinds(args, 0n, 0n, valtbl);
  return (al_bool((head(kc) > 6n)) || al_bool((tail(kc) > 8n)));
}

/** Check whether a resolved parallel-copy sequence touches frame-relative scratch slots. */
function xaBeX64MovsNeedTmpP(movs) {
  if ((movs === null)) {
    return null;
  } else if (al_truthy((() => {
    const d = nth(1n, head(movs));
    const s = nth(2n, head(movs));
    return (
      (
        pairp(d) &&
        (
          al_eq(head(d), sym("scratch-slot")) ||
          (
            al_eq(head(d), sym("fp-tmp")) ||
            (
              al_eq(head(d), sym("fp-tmp2")) ||
              (
                al_eq(head(d), sym("simd-tmp")) ||
                (al_eq(head(d), sym("simd-tmp2")) || al_eq(head(d), sym("ymm-tmp")))
              )
            )
          )
        )
      ) ||
      (
        pairp(s) &&
        (
          al_eq(head(s), sym("scratch-slot")) ||
          (
            al_eq(head(s), sym("fp-tmp")) ||
            (
              al_eq(head(s), sym("fp-tmp2")) ||
              (
                al_eq(head(s), sym("simd-tmp")) ||
                (al_eq(head(s), sym("simd-tmp2")) || al_eq(head(s), sym("ymm-tmp")))
              )
            )
          )
        )
      )
    );
  })())) {
    return true;
  } else {
    return xaBeX64MovsNeedTmpP(tail(movs));
  }
}

/** Check whether any RA-generated parallel copy in the function requires frame scratch slots. */
function xaBeX64ParcopiesNeedTmpP(pcs) {
  if ((pcs === null)) {
    return null;
  } else if (al_truthy(xaBeX64MovsNeedTmpP(nth(2n, head(pcs))))) {
    return true;
  } else {
    return xaBeX64ParcopiesNeedTmpP(tail(pcs));
  }
}

/**
 * Scan all blocks to determine if any instruction or terminator can invoke a runtime/callee
 * (disqualifying frameless leaf emission).
 */
function xaBeX64FnHasAnyCallP(blks, i, n) {
  if ((i >= n)) {
    return null;
  } else {
    const blk = xaAirVBlkAt(blks, i);
    const insts = xaAirBlkInsts(blk);
    const ni = xaAirVNinsts(insts);
    const term = xaAirBlkTerm(blk);
    const tmOp = ((term === null) ? "" : String(xaAirTermOp(term)));
    if ((al_truthy(xaBeX64InstsHaveCallP(insts, 0n, ni)) ||
      al_equal(tmOp, "tailcall.clo") ||
      al_equal(tmOp, "tailcall.rt") ||
      al_equal(tmOp, "h.catch-ret") ||
      (al_equal(tmOp, "trap") &&
        pairp(xaAirTermArgs(term)) &&
        al_equal(String(xaAirVOpArg1(head(xaAirTermArgs(term)))), "user")))) {
      return true;
    } else {
      return xaBeX64FnHasAnyCallP(blks, al_wrap((i + 1n)), n);
    }
  }
}

/** Check whether a block's instruction vector contains any call, allocation, WB, arena, catch, or memset op. */
function xaBeX64InstsHaveCallP(insts, i, n) {
  if ((i >= n)) {
    return null;
  } else {
    const ins = xaAirVInstAt(insts, i);
    const op = String(xaAirInstOp(ins));
    const args = xaAirInstArgs(ins);
    if ((al_equal(op, "call") ||
      al_equal(op, "call.u") ||
      al_equal(op, "call.clo") ||
      al_equal(op, "call.rt") ||
      al_equal(op, "h.mv.call") ||
      al_equal(op, "l.alloc") ||
      al_equal(op, "l.alloc.fill") ||
      al_equal(op, "l.store.wb") ||
      al_equal(op, "h.arena.enter") ||
      al_equal(op, "h.arena.exit") ||
      al_equal(op, "h.catch.enter") ||
      al_equal(op, "l.memset") ||
      (al_equal(op, "h.clo.new") && (xaListLen(args) > 1n)))) {
      return true;
    } else {
      return xaBeX64InstsHaveCallP(insts, al_wrap((i + 1n)), n);
    }
  }
}

/**
 * Compute how many GC-rooted staging qwords one instruction needs across a safepoint
 * (closure/variadic argv, multi-value arena exit, closure env capture, or alloc.fill).
 */
function xaBeX64InstStageNeed(ins) {
  const op = String(xaAirInstOp(ins));
  const args = xaAirInstArgs(ins);
  const dsts = xaAirInstDsts(ins);
  if ((al_equal(op, "call.clo") || al_equal(op, "h.mv.call"))) {
    return xaBeX64Max2(0n, al_wrap((xaListLen(args) - 1n)));
  } else if (al_equal(op, "call.rt")) {
    const rtName = xaAirVCalleeName(args);
    if ((stringp(rtName) && al_truthy(xaBeX64RtVariadicP(rtName)))) {
      return xaBeX64Max2(0n, al_wrap((xaListLen(args) - 1n)));
    } else {
      return 0n;
    }
  } else if (al_equal(op, "h.arena.exit")) {
    if ((xaListLen(dsts) > 1n)) {
      return xaListLen(args);
    } else {
      return 0n;
    }
  } else if ((al_equal(op, "h.clo.new") && (xaListLen(args) > 1n))) {
    return xaListLen(args);
  } else if (al_equal(op, "l.alloc.fill")) {
    return 1n;
  } else {
    return 0n;
  }
}

/** Compute GC-rooted staging qwords required by tailcall.clo, variadic tailcall.rt, or user trap. */
function xaBeX64TermStageNeed(term) {
  if ((term === null)) {
    return 0n;
  } else {
    const op = String(xaAirTermOp(term));
    const args = xaAirTermArgs(term);
    if (al_equal(op, "tailcall.clo")) {
      return xaBeX64Max2(0n, al_wrap((xaListLen(args) - 1n)));
    } else if (al_equal(op, "tailcall.rt")) {
      const rtName = xaAirVCalleeName(args);
      if ((stringp(rtName) && al_truthy(xaBeX64RtVariadicP(rtName)))) {
        return xaBeX64Max2(0n, al_wrap((xaListLen(args) - 1n)));
      } else {
        return 0n;
      }
    } else if (al_equal(op, "trap")) {
      if ((pairp(args) && al_equal(String(xaAirVOpArg1(head(args))), "user"))) {
        return xaBeX64Max2(0n, al_wrap((xaListLen(args) - 1n)));
      } else {
        return 0n;
      }
    } else {
      return 0n;
    }
  }
}

/** Compute the maximum staging slot requirement across a single block's instructions. */
function xaBeX64BlkMaxStage(insts, i, n, mx) {
  if ((i >= n)) {
    return mx;
  } else {
    const need = xaBeX64InstStageNeed(xaAirVInstAt(insts, i));
    return xaBeX64BlkMaxStage(insts, al_wrap((i + 1n)), n, xaBeX64Max2(mx, need));
  }
}

/** Conservatively detect instructions whose lowering may spill a register to [rbp+tmp0..tmp3]. */
function xaBeX64InstMayUseTmpP(ins) {
  const op = String(xaAirInstOp(ins));
  return (
    al_equal(op, "l.bswap") ||
    (
      al_equal(op, "l.rotr32") ||
      (
        al_equal(op, "l.cpu.has") ||
        (
          al_equal(op, "l.fence") ||
          (
            al_equal(op, "l.sys") ||
            (
              al_equal(op, "l.xchg") ||
              (
                al_equal(op, "l.xadd") ||
                (
                  al_equal(op, "l.cas") ||
                  (
                    al_equal(op, "l.fma") ||
                    (
                      al_equal(op, "l.fsqrt") ||
                      (
                        al_equal(op, "l.fadd") ||
                        (
                          al_equal(op, "l.fsub") ||
                          (
                            al_equal(op, "l.fmul") ||
                            (
                              al_equal(op, "l.fdiv") ||
                              (
                                al_equal(op, "l.fcmp") ||
                                (
                                  al_equal(op, "l.cvt.i64.f64") ||
                                  (
                                    al_equal(op, "l.cvt.f64.i64") ||
                                    (
                                      al_equal(op, "l.cvt.f32.f64") ||
                                      (
                                        al_equal(op, "l.cvt.f64.f32") ||
                                        (
                                          al_equal(op, "l.add.ovf") ||
                                          (
                                            al_equal(op, "l.sub.ovf") ||
                                            (
                                              al_equal(op, "l.mul.ovf") ||
                                              (
                                                al_equal(op, "l.add.c") ||
                                                (
                                                  al_equal(op, "l.sub.c") ||
                                                  (
                                                    al_equal(op, "l.load") ||
                                                    (
                                                      al_equal(op, "l.load.imm") ||
                                                      (
                                                        al_equal(op, "l.load.vol") ||
                                                        (
                                                          al_equal(op, "l.load.acq") ||
                                                          (
                                                            al_equal(op, "l.load.sc") ||
                                                            (
                                                              al_equal(op, "l.loadx") ||
                                                              (
                                                                al_equal(op, "l.store") ||
                                                                (
                                                                  al_equal(op, "l.store.rel") ||
                                                                  (
                                                                    al_equal(op, "l.store.sc") ||
                                                                    (
                                                                      al_equal(op, "l.storex") ||
                                                                      (
                                                                        al_equal(op, "l.tc.load") ||
                                                                        (
                                                                          al_equal(op, "l.tc.store") ||
                                                                          (
                                                                            al_equal(op, "v.load") ||
                                                                            (
                                                                              al_equal(op, "v.store") ||
                                                                              (
                                                                                al_equal(op, "v.add") ||
                                                                                (
                                                                                  al_equal(op, "v.mul") ||
                                                                                  (
                                                                                    al_equal(op, "v.fma") ||
                                                                                    (
                                                                                      al_equal(op, "v.cmpeq") ||
                                                                                      (
                                                                                        al_equal(op, "v.movemask") ||
                                                                                        (
                                                                                          al_equal(op, "v.broadcast") ||
                                                                                          (
                                                                                            al_equal(op, "v.reduce") ||
                                                                                            (
                                                                                              al_equal(op, "l.eq") ||
                                                                                              (
                                                                                                al_equal(op, "l.ne") ||
                                                                                                (
                                                                                                  al_equal(op, "l.lt") ||
                                                                                                  (
                                                                                                    al_equal(op, "l.le") ||
                                                                                                    (
                                                                                                      al_equal(op, "l.gt") ||
                                                                                                      (
                                                                                                        al_equal(op, "l.ge") ||
                                                                                                        (
                                                                                                          al_equal(op, "l.ult") ||
                                                                                                          (al_equal(op, "l.ule") || (al_equal(op, "l.ugt") || al_equal(op, "l.uge")))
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

/**
 * Conservatively detect terminators (multi-arg tailcalls, jump-table switches, MV ret)
 * that may require rbp-relative scratch slots.
 */
function xaBeX64TermMayUseTmpP(tm, valtbl) {
  if ((tm === null)) {
    return null;
  } else {
    const op = String(xaAirTermOp(tm));
    const args = xaAirTermArgs(tm);
    return al_or(
      (
        (al_equal(op, "tailcall") || al_equal(op, "tailcall.u") || al_equal(op, "tailcall.rt"))
          ? (
            pairp(args)
              ? (() => {
                const kc = xaBeX64CountArgsKinds(tail(args), 0n, 0n, valtbl);
                return (al_bool((head(kc) > 6n)) || al_bool((tail(kc) >= 2n)));
              })()
              : null
          )
          : null
      ),
      () => (
        (
          al_equal(op, "switch") &&
          (
            pairp(args) &&
            (
              al_bool((!(al_eq(xaAirVOpTag(head(args)), sym("var"))))) ||
              al_bool((!(xaBeX64SwitchJtblInfo(args, valtbl) === null)))
            )
          )
        ) ||
        (al_equal(op, "ret") && al_bool((xaListLen(args) > 1n)))
      )
    );
  }
}

/** Check whether any instruction in a block may use frame scratch slots. */
function xaBeX64BlkUsesTmpP(insts, i, n) {
  if ((i >= n)) {
    return null;
  } else if (al_truthy(xaBeX64InstMayUseTmpP(xaAirVInstAt(insts, i)))) {
    return true;
  } else {
    return xaBeX64BlkUsesTmpP(insts, al_wrap((i + 1n)), n);
  }
}

/** Check whether any block or terminator in a function may require rbp-relative scratch slots. */
function xaBeX64FnUsesTmpP(blks, i, n, valtbl) {
  if ((i >= n)) {
    return null;
  } else {
    const blk = xaAirVBlkAt(blks, i);
    const insts = xaAirBlkInsts(blk);
    if ((al_truthy(xaBeX64BlkUsesTmpP(insts, 0n, xaAirVNinsts(insts))) ||
      al_truthy(xaBeX64TermMayUseTmpP(xaAirBlkTerm(blk), valtbl)))) {
      return true;
    } else {
      return xaBeX64FnUsesTmpP(blks, al_wrap((i + 1n)), n, valtbl);
    }
  }
}

/** Compute the peak GC-rooted staging slot count across all blocks and terminators of a function. */
function xaBeX64FnMaxStage(blks, i, n, mx) {
  if ((i >= n)) {
    return mx;
  } else {
    const blk = xaAirVBlkAt(blks, i);
    const insts = xaAirBlkInsts(blk);
    const m1 = xaBeX64BlkMaxStage(insts, 0n, xaAirVNinsts(insts), mx);
    const m2 = xaBeX64TermStageNeed(xaAirBlkTerm(blk));
    return xaBeX64FnMaxStage(blks, al_wrap((i + 1n)), n, xaBeX64Max2(m1, m2));
  }
}

/**
 * Single-pass scan for (cons max-stage flags) over a block's instructions;
 * flags bits: 1=has-call, 2=has-alloca, 4=has-fp-get, 8=has-switch.
 */
function xaBeX64ScanBlkFrame(insts, i, n, mx, fl) {
  if ((i >= n)) {
    return cons(mx, fl);
  } else {
    const ins = xaAirVInstAt(insts, i);
    const op0 = xaAirInstOp(ins);
    const op = (stringp(op0) ? op0 : (symbolp(op0) ? symbolToString(op0) : String(op0)));
    const c0 = ((al_len(op) > 0n) ? al_at(op, 0n) : 0n);
    if ((c0 === 108n)) {
      const c2 = ((al_len(op) > 2n) ? al_at(op, 2n) : 0n);
      if ((c2 === 97n)) {
        if (al_equal(op, "l.alloc.fill")) {
          return xaBeX64ScanBlkFrame(insts, al_wrap((i + 1n)), n, xaBeX64Max2(mx, 1n), (fl | 1n));
        } else if (al_equal(op, "l.alloc")) {
          return xaBeX64ScanBlkFrame(insts, al_wrap((i + 1n)), n, mx, (fl | 1n));
        } else if (al_equal(op, "l.alloca")) {
          return xaBeX64ScanBlkFrame(insts, al_wrap((i + 1n)), n, mx, (fl | 2n));
        } else {
          return xaBeX64ScanBlkFrame(insts, al_wrap((i + 1n)), n, mx, fl);
        }
      } else if (((c2 === 115n) && al_equal(op, "l.store.wb"))) {
        return xaBeX64ScanBlkFrame(insts, al_wrap((i + 1n)), n, mx, (fl | 1n));
      } else if (((c2 === 109n) && al_equal(op, "l.memset"))) {
        return xaBeX64ScanBlkFrame(insts, al_wrap((i + 1n)), n, mx, (fl | 1n));
      } else if (((c2 === 102n) && al_equal(op, "l.fp.get"))) {
        return xaBeX64ScanBlkFrame(insts, al_wrap((i + 1n)), n, mx, (fl | 4n));
      } else {
        return xaBeX64ScanBlkFrame(insts, al_wrap((i + 1n)), n, mx, fl);
      }
    } else if ((c0 === 99n)) {
      const need = (al_equal(op, "call.clo") ? xaBeX64Max2(0n, al_wrap((xaListLen(xaAirInstArgs(ins)) - 1n))) : (al_equal(op, "call.rt") ? (() => {
        const args = xaAirInstArgs(ins);
        const rtName = xaAirVCalleeName(args);
        if ((stringp(rtName) && al_truthy(xaBeX64RtVariadicP(rtName)))) {
          return xaBeX64Max2(0n, al_wrap((xaListLen(args) - 1n)));
        } else {
          return 0n;
        }
      })() : 0n));
      return xaBeX64ScanBlkFrame(insts, al_wrap((i + 1n)), n, xaBeX64Max2(mx, need), (fl | 1n));
    } else if ((c0 === 104n)) {
      if (al_equal(op, "h.mv.call")) {
        const need = xaBeX64Max2(0n, al_wrap((xaListLen(xaAirInstArgs(ins)) - 1n)));
        return xaBeX64ScanBlkFrame(insts, al_wrap((i + 1n)), n, xaBeX64Max2(mx, need), (fl | 1n));
      } else if (al_equal(op, "h.arena.exit")) {
        const need = ((xaListLen(xaAirInstDsts(ins)) > 1n) ? xaListLen(xaAirInstArgs(ins)) : 0n);
        return xaBeX64ScanBlkFrame(insts, al_wrap((i + 1n)), n, xaBeX64Max2(mx, need), (fl | 1n));
      } else if (al_equal(op, "h.clo.new")) {
        const na = xaListLen(xaAirInstArgs(ins));
        if ((na > 1n)) {
          return xaBeX64ScanBlkFrame(insts, al_wrap((i + 1n)), n, xaBeX64Max2(mx, na), (fl | 1n));
        } else {
          return xaBeX64ScanBlkFrame(insts, al_wrap((i + 1n)), n, mx, fl);
        }
      } else if ((al_equal(op, "h.arena.enter") || al_equal(op, "h.catch.enter"))) {
        return xaBeX64ScanBlkFrame(insts, al_wrap((i + 1n)), n, mx, (fl | 1n));
      } else {
        return xaBeX64ScanBlkFrame(insts, al_wrap((i + 1n)), n, mx, fl);
      }
    } else {
      return xaBeX64ScanBlkFrame(insts, al_wrap((i + 1n)), n, mx, fl);
    }
  }
}

/** Single-pass function scan returning (cons max-stage flags) with bits 1=call, 2=alloca, 4=fp.get, 8=switch. */
function xaBeX64ScanFnFrame(blks, i, n, mx, fl) {
  if ((i >= n)) {
    return cons(mx, fl);
  } else {
    const blk = xaAirVBlkAt(blks, i);
    const insts = xaAirBlkInsts(blk);
    const r1 = xaBeX64ScanBlkFrame(insts, 0n, xaAirVNinsts(insts), mx, fl);
    const mx1 = head(r1);
    const fl1 = tail(r1);
    const term = xaAirBlkTerm(blk);
    if ((term === null)) {
      return xaBeX64ScanFnFrame(blks, al_wrap((i + 1n)), n, mx1, fl1);
    } else {
      const tmOp0 = xaAirTermOp(term);
      const tmOp = (stringp(tmOp0) ? tmOp0 : (symbolp(tmOp0) ? symbolToString(tmOp0) : String(tmOp0)));
      const c0 = ((al_len(tmOp) > 0n) ? al_at(tmOp, 0n) : 0n);
      if ((c0 === 116n)) {
        const targs = xaAirTermArgs(term);
        const tneed = xaBeX64TermStageNeed(term);
        const thc = (
          al_equal(tmOp, "tailcall.clo") ||
          (
            al_equal(tmOp, "tailcall.rt") ||
            (
              al_equal(tmOp, "trap") &&
              (pairp(targs) && al_equal(String(xaAirVOpArg1(head(targs))), "user"))
            )
          )
        );
        const tdtc = (al_equal(tmOp, "tailcall") || al_equal(tmOp, "tailcall.u"));
        const fl2 = (al_truthy(thc) ? (fl1 | 1n) : fl1);
        const fl3 = (al_truthy(tdtc) ? (fl2 | 16n) : fl2);
        return xaBeX64ScanFnFrame(blks, al_wrap((i + 1n)), n, xaBeX64Max2(mx1, tneed), fl3);
      } else if (((c0 === 115n) && al_equal(tmOp, "switch"))) {
        return xaBeX64ScanFnFrame(blks, al_wrap((i + 1n)), n, mx1, (fl1 | 8n));
      } else if (((c0 === 104n) && al_equal(tmOp, "h.catch-ret"))) {
        return xaBeX64ScanFnFrame(blks, al_wrap((i + 1n)), n, mx1, (fl1 | 1n));
      } else {
        return xaBeX64ScanFnFrame(blks, al_wrap((i + 1n)), n, mx1, fl1);
      }
    }
  }
}

/** Pre-resolve every allocated vreg's concrete x86-64 operand into a single `vname -> xloc` map once per function. */
function xaBeX64BuildXlocMap(vregs, i, n, locMap, rmap1, tmp0, tmp1, acc) {
  if ((i >= n)) {
    return acc;
  } else {
    const vr = al_vec_ref(vregs, i);
    const vid = xaAirRaVregId(vr);
    const loc = locMap.get(vid);
    if ((loc === null)) {
      return xaBeX64BuildXlocMap(vregs, al_wrap((i + 1n)), n, locMap, rmap1, tmp0, tmp1, acc);
    } else {
      const vname = xaAirRaVregName(vr);
      const xloc = (stringp(loc) ? (() => {
        const gid = xaBeX64GprId(loc);
        if ((gid >= 0n)) {
          return cons(sym("gpr"), gid);
        } else {
          const xid = xaBeX64XmmId(loc);
          if ((xid >= 0n)) {
            return cons(sym("xmm"), xid);
          } else {
            return null;
          }
        }
      })() : (pairp(loc) ? (() => {
        const tag = head(loc);
        if (al_eq(tag, sym("gc-slot"))) {
          return cons(sym("mem"), al_wrap((-16n - al_wrap((8n * nth(1n, loc))))));
        } else if (al_eq(tag, sym("raw-slot"))) {
          const off = rmap1.get(nth(1n, loc));
          if ((off === null)) {
            return null;
          } else {
            return cons((al_equal(xaAirRaVregRep(vr), "simd") ? sym("mem-simd") : sym("mem")), off);
          }
        } else if (al_eq(tag, sym("simd-slot"))) {
          const off = rmap1.get(nth(1n, loc));
          if ((off === null)) {
            return null;
          } else {
            return cons(sym("mem-simd"), off);
          }
        } else if (al_eq(tag, sym("scratch-slot"))) {
          return cons(sym("mem"), tmp0);
        } else if (al_eq(tag, sym("fp-tmp"))) {
          return cons(sym("mem-16tmp"), tmp0);
        } else if (al_eq(tag, sym("fp-tmp2"))) {
          return cons(sym("mem-16tmp"), tmp1);
        } else if (al_eq(tag, sym("simd-tmp"))) {
          return cons(sym("mem-simd"), tmp0);
        } else if (al_eq(tag, sym("simd-tmp2"))) {
          return cons(sym("mem-simd"), tmp1);
        } else {
          return null;
        }
      })() : null));
      const nacc = ((xloc === null) ? acc : mapPut(acc, vname, xloc));
      return xaBeX64BuildXlocMap(vregs, al_wrap((i + 1n)), n, locMap, rmap1, tmp0, tmp1, nacc);
    }
  }
}

/**
 * Compute the complete x86-64 stack frame layout (counted vs uncounted vs frameless,
 * GC header/slots, 16B SIMD + 8B raw spill offsets, tmp0..tmp3, prof slot, and l.alloca area).
 */
function xaBeX64BuildFrameOpts(airFn, mfn, raRes, vrepM, framelessMode) {
  const blks = xaAirFnBlocks(airFn);
  const nb = xaAirVNblks(blks);
  const valtbl = xaAirFnValtbl(airFn);
  const vregs = xaAirRaMfnVregs(mfn);
  const nv = al_len(vregs);
  const locMap = xaAirRaResLocMap(raRes);
  const raCounted = xaAirRaResCountedP(raRes);
  const raNgc = xaAirRaResNGcSlots(raRes);
  const fscan = xaBeX64ScanFnFrame(blks, 0n, nb, 0n, 0n);
  const maxStage = head(fscan);
  const fscanFl = tail(fscan);
  const hasCall = al_bool((!((fscanFl & 1n) === 0n)));
  const hasSimd = xaBeX64VregsHasSimdP(vregs, 0n, nv);
  const liveM = xaBeX64LiveVidsMap(xaAirRaIvinfoIvs(xaAirRaResIvinfo(raRes)), new Map());
  const pcTmp = xaBeX64ParcopiesNeedTmpP(xaAirRaResParcopies(raRes));
  const savedRoots = xaBeX64ExtractRootRegs(xaAirRaResSavedRoots(raRes), null);
  const kRoots = xaListLen(savedRoots);
  const effCounted = (al_truthy(raCounted) ? raCounted : al_bool((maxStage > 0n)));
  const effNgcRa = (al_truthy(effCounted) ? (al_truthy(raCounted) ? raNgc : kRoots) : 0n);
  const nTot = (al_truthy(effCounted) ? al_wrap((effNgcRa + maxStage)) : 0n);
  const stageStart = effNgcRa;
  const rscan = xaBeX64ScanRawSlots(vregs, 0n, nv, locMap, new Map(), -1n);
  const simdM = head(rscan);
  const maxRawIdx = xaBeX64PlanMaxRaw(xaAirRaResSavePlan(raRes), tail(rscan));
  const hasRaw = al_bool((maxRawIdx >= 0n));
  const profH = xaAirVGetAttr(xaAirFnAttrs(airFn), "prof-fid");
  const profFid = (((!(profH === null)) && numberp(tail(profH))) ? tail(profH) : null);
  const allocaScan = (((fscanFl & 2n) === 0n) ? cons(0n, new Map()) : xaAirRaScanAllocas(airFn));
  const totalAllocaBytes = head(allocaScan);
  const allocaOffsMap = tail(allocaScan);
  const hasAlloca = al_bool((totalAllocaBytes > 0n));
  const hasMvExtras = al_bool((xaListLen(xaAirFnRets(airFn)) > 4n));
  const canFramelessBase = (
    al_bool((!al_truthy(effCounted))) &&
    (
      al_bool((!al_truthy(hasCall))) &&
      (
        al_bool((savedRoots === null)) &&
        (
          al_bool((!al_truthy(hasRaw))) &&
          (
            al_bool((profFid === null)) &&
            (al_bool((!al_truthy(hasAlloca))) && al_bool((!al_truthy(hasMvExtras))))
          )
        )
      )
    )
  );
  const framelessP = (al_eq(framelessMode, sym("force-frame")) ? null : (al_eq(framelessMode, sym("try-frameless")) ? (al_truthy(canFramelessBase) ? al_bool((!al_truthy(pcTmp))) : null) : (
    al_truthy(canFramelessBase)
      ? (
        (!al_truthy(pcTmp))
          ? (
            (!al_truthy(hasSimd))
              ? (
                al_truthy((() => {
                  const pk = xaBeX64CountParamsKinds(xaAirFnParams(airFn), 0n, 0n);
                  return (al_bool((head(pk) <= 6n)) && al_bool((tail(pk) < 2n)));
                })())
                  ? al_bool((!(al_truthy(xaBeX64FnUsesTmpP(blks, 0n, nb, valtbl)))))
                  : null
              )
              : null
          )
          : null
      )
      : null
  )));
  const rsplit = (al_truthy(hasRaw) ? xaBeX64SplitRawSlots(0n, maxRawIdx, simdM, null, null) : cons(null, null));
  const s16 = head(rsplit);
  const s8 = tail(rsplit);
  const n16 = xaListLen(s16);
  const n8 = xaListLen(s8);
  const topUsed = al_wrap((8n * al_wrap((1n + nTot))));
  const savedRawRegs = (al_truthy(effCounted) ? null : savedRoots);
  const nSavedRaw = xaListLen(savedRawRegs);
  const posAfter16 = (
    (n16 > 0n)
      ? (() => {
        const first16 = xaBeX64AlignUp(topUsed, 16n);
        return al_wrap((first16 + al_wrap((16n * n16))));
      })()
      : topUsed
  );
  const rmap0 = ((n16 > 0n) ? xaBeX64Map16bSlots(s16, xaBeX64AlignUp(topUsed, 16n), new Map()) : new Map());
  const savedRawOffs = xaBeX64MapSavedRegs(savedRawRegs, posAfter16, null);
  const posAfterSaved = al_wrap((posAfter16 + al_wrap((8n * nSavedRaw))));
  const rmap1 = xaBeX64Map8bSlots(s8, posAfterSaved, rmap0);
  const posAfter8 = al_wrap((posAfterSaved + al_wrap((8n * n8))));
  const profOff = ((profFid === null) ? 0n : al_wrap((0n - al_wrap((posAfter8 + 8n)))));
  const posAfterProf = ((profFid === null) ? posAfter8 : al_wrap((posAfter8 + 8n)));
  const tmpBase = xaBeX64AlignUp(posAfterProf, 16n);
  const tmp0Off = al_wrap((0n - al_wrap((tmpBase + 16n))));
  const tmp1Off = al_wrap((0n - al_wrap((tmpBase + 32n))));
  const tmp2Off = al_wrap((0n - al_wrap((tmpBase + 48n))));
  const tmp3Off = al_wrap((0n - al_wrap((tmpBase + 64n))));
  const allocaStartPos = xaBeX64AlignUp(al_wrap((tmpBase + 64n)), 16n);
  const allocaEndPos = xaBeX64AlignUp(al_wrap((allocaStartPos + totalAllocaBytes)), 16n);
  const allocaBaseRbpOff = (al_truthy(hasAlloca) ? al_wrap((0n - allocaEndPos)) : 0n);
  const totalBelow = (al_truthy(framelessP) ? 0n : (al_truthy(hasAlloca) ? allocaEndPos : xaBeX64AlignUp(al_wrap((tmpBase + 64n)), 16n)));
  const rawSub = (al_truthy(framelessP) ? 0n : al_wrap((totalBelow - topUsed)));
  const xlocMap = xaBeX64BuildXlocMap(vregs, 0n, nv, locMap, rmap1, tmp0Off, tmp1Off, new Map());
  return [
    sym("x64-frame"),
    effCounted,
    framelessP,
    effNgcRa,
    maxStage,
    nTot,
    stageStart,
    savedRoots,
    savedRawOffs,
    rmap1,
    tmp0Off,
    tmp1Off,
    tmp2Off,
    tmp3Off,
    rawSub,
    totalBelow,
    vrepM,
    hasSimd,
    liveM,
    profFid,
    profOff,
    allocaBaseRbpOff,
    allocaOffsMap,
    posAfterProf,
    topUsed,
    xlocMap,
    fscanFl
  ];
}

/** Build the default x86-64 frame descriptor using conservative frameless eligibility. */
function xaBeX64BuildFrame(airFn, mfn, raRes, vrepM) {
  return xaBeX64BuildFrameOpts(airFn, mfn, raRes, vrepM, null);
}

/**
 * Convert RA loc -> concrete x64 operand:
 * (cons 'gpr id) | (cons 'xmm id) | (cons 'mem off) | (cons 'mem-simd off) | (cons 'mem-16tmp off)
 */
function xaBeX64ResolveLocTyped(loc, simdP, fr) {
  if (stringp(loc)) {
    const gid = xaBeX64GprId(loc);
    if ((gid >= 0n)) {
      return cons(sym("gpr"), gid);
    } else {
      const xid = xaBeX64XmmId(loc);
      if ((xid >= 0n)) {
        return cons(sym("xmm"), xid);
      } else {
        const yid = xaBeX64YmmId(loc);
        if ((yid >= 0n)) {
          return cons(sym("ymm"), yid);
        } else {
          throw new Error(("Unknown x64 register: " + loc));
        }
      }
    }
  } else if (pairp(loc)) {
    const tag = head(loc);
    if (al_eq(tag, sym("gc-slot"))) {
      return cons(sym("mem"), al_wrap((-16n - al_wrap((8n * nth(1n, loc))))));
    } else if (al_eq(tag, sym("raw-slot"))) {
      const off = xaBeX64FrRawMap(fr).get(nth(1n, loc));
      if ((off === null)) {
        throw new Error(("Missing raw-slot offset: " + String(nth(1n, loc))));
      } else {
        return cons((al_truthy(simdP) ? sym("mem-simd") : sym("mem")), off);
      }
    } else if (al_eq(tag, sym("simd-slot"))) {
      const off = xaBeX64FrRawMap(fr).get(nth(1n, loc));
      if ((off === null)) {
        throw new Error(("Missing simd-slot offset: " + String(nth(1n, loc))));
      } else {
        return cons(sym("mem-simd"), off);
      }
    } else if (al_eq(tag, sym("scratch-slot"))) {
      return cons(sym("mem"), xaBeX64FrTmp0(fr));
    } else if (al_eq(tag, sym("fp-tmp"))) {
      return cons(sym("mem-16tmp"), xaBeX64FrTmp0(fr));
    } else if (al_eq(tag, sym("fp-tmp2"))) {
      return cons(sym("mem-16tmp"), xaBeX64FrTmp1(fr));
    } else if (al_eq(tag, sym("simd-tmp"))) {
      return cons(sym("mem-simd"), xaBeX64FrTmp0(fr));
    } else if (al_eq(tag, sym("simd-tmp2"))) {
      return cons(sym("mem-simd"), xaBeX64FrTmp1(fr));
    } else if (al_eq(tag, sym("ymm-tmp"))) {
      return cons(sym("mem-ymm"), xaBeX64FrTmp3(fr));
    } else {
      throw new Error(("Unsupported loc: " + formatSexp(loc)));
    }
  } else {
    throw new Error(("Invalid loc: " + formatSexp(loc)));
  }
}

/** Resolve an RA location to a non-SIMD concrete x86-64 operand (gpr, xmm, or rbp-relative mem). */
function xaBeX64ResolveLoc(loc, fr) {
  return xaBeX64ResolveLocTyped(loc, null, fr);
}

/** Compute the rbp displacement for counted GC slot s: -16 - 8*s (below saved rbp and slot-count header). */
function xaBeX64GcSlotOff(s) {
  return al_wrap((-16n - al_wrap((8n * s))));
}

/** Compute the rbp displacement for reusable GC staging slot idx. */
function xaBeX64StageSlotOff(fr, idx) {
  return xaBeX64GcSlotOff(al_wrap((xaBeX64FrStageStart(fr) + idx)));
}

/** Return the lowest rbp displacement of a reversed-order staged argv array so [argv + 8*j] ascends. */
function xaBeX64StageArgvOff(fr, argc) {
  return xaBeX64GcSlotOff(al_wrap((xaBeX64FrStageStart(fr) + al_wrap((argc - 1n)))));
}

/**
 * State threaded through codegen:
 * (list acc cold-acc cmod)
 * Prepend one x86-64 IR instruction onto the hot code accumulator in codegen state.
 */
function xaBeX64Emit(ins, st) {
  return cons(cons(ins, head(st)), tail(st));
}

/** Prepend one x86-64 IR instruction onto the out-of-line cold code accumulator. */
function xaBeX64EmitCold(ins, st) {
  return [nth(0n, st), cons(ins, nth(1n, st)), nth(2n, st)];
}

/** Allocate a fresh local code label from the module state while preserving accumulators. */
function xaBeX64NewLbl(pfx, st) {
  const lp = xaCmodLabel(pfx, nth(2n, st));
  return cons(head(lp), [nth(0n, st), nth(1n, st), tail(lp)]);
}

/** Extract the hardware GPR id (0..15) from a resolved operand, or -1 if memory/XMM. */
function xaBeX64OpGprId(xloc) {
  if ((pairp(xloc) && al_eq(head(xloc), sym("gpr")))) {
    return tail(xloc);
  } else {
    return -1n;
  }
}

/** Extract the hardware XMM id (0..15) from a resolved operand, or -1 if memory/GPR. */
function xaBeX64OpXmmId(xloc) {
  if ((pairp(xloc) && al_eq(head(xloc), sym("xmm")))) {
    return tail(xloc);
  } else {
    return -1n;
  }
}

/** Return the first candidate register id not present in the forbidden set. */
/** @param {XaBeX64I64List} cands @param {XaBeX64I64List} forbid @returns {bigint} */
function xaBeX64PickTempLoop(cands, forbid) {
  if ((cands === null)) {
    return 0n;
  } else if (al_truthy(xaBeX64InListP(head(cands), forbid))) {
    return xaBeX64PickTempLoop(tail(cands), forbid);
  } else {
    return head(cands);
  }
}

/** Pick a temporary GPR outside the forbidden list (preferring caller-saved regs) for save/restore use. */
/** @param {XaBeX64I64List} forbid @returns {bigint} */
function xaBeX64PickGprTemp(forbid) {
  return xaBeX64PickTempLoop([0n, 1n, 2n, 6n, 7n, 8n, 9n, 10n], forbid);
}

/** Pick a temporary XMM register outside the forbidden list (preferring xmm15/xmm14 first). */
/** @param {XaBeX64I64List} forbid @returns {bigint} */
function xaBeX64PickXmmTemp(forbid) {
  return xaBeX64PickTempLoop([15n, 14n, 0n, 1n, 2n, 3n], forbid);
}

/**
 * Emit a move loading a resolved GPR, any rbp-relative slot (8 bytes), or XMM operand into a target GPR; a dead
 * (nil) location is a no-op and any other location fails closed.
 */
function xaBeX64LoadGpr(xloc, reg, st) {
  const tag = (pairp(xloc) ? head(xloc) : null);
  const val = (pairp(xloc) ? tail(xloc) : null);
  if (al_eq(tag, sym("gpr"))) {
    if ((val === reg)) {
      return st;
    } else {
      return xaBeX64Emit([1n, reg, val], st);
    }
  } else if ((al_eq(tag, sym("mem")) ||
    al_eq(tag, sym("mem-simd")) ||
    al_eq(tag, sym("mem-16tmp")) ||
    al_eq(tag, sym("mem-ymm")))) {
    return xaBeX64Emit([2n, reg, 5n, val], st);
  } else if (al_eq(tag, sym("xmm"))) {
    return xaBeX64Emit([80n, reg, val], st);
  } else if ((tag === null)) {
    return st;
  } else {
    throw new Error(("x64: GPR load from unsupported location " + formatSexp(xloc)));
  }
}

/**
 * Emit a move storing a GPR value into a resolved GPR, any rbp-relative slot (8 bytes), or XMM operand; a dead
 * (nil) location is a no-op and any other location fails closed.
 */
function xaBeX64StoreGpr(xloc, reg, st) {
  const tag = (pairp(xloc) ? head(xloc) : null);
  const val = (pairp(xloc) ? tail(xloc) : null);
  if (al_eq(tag, sym("gpr"))) {
    if ((val === reg)) {
      return st;
    } else {
      return xaBeX64Emit([1n, val, reg], st);
    }
  } else if ((al_eq(tag, sym("mem")) ||
    al_eq(tag, sym("mem-simd")) ||
    al_eq(tag, sym("mem-16tmp")) ||
    al_eq(tag, sym("mem-ymm")))) {
    return xaBeX64Emit([3n, 5n, val, reg], st);
  } else if (al_eq(tag, sym("xmm"))) {
    return xaBeX64Emit([79n, val, reg], st);
  } else if ((tag === null)) {
    return st;
  } else {
    throw new Error(("x64: GPR store to unsupported location " + formatSexp(xloc)));
  }
}

/**
 * Load a resolved operand into an XMM register, preserving full 128-bit lanes via tmp3
 * when the function uses SIMD (since movsd only copies the low 64 bits).
 */
function xaBeX64LoadXmm(xloc, xreg, fr, st) {
  const tag = head(xloc);
  const val = tail(xloc);
  if (al_eq(tag, sym("xmm"))) {
    if ((val === xreg)) {
      return st;
    } else if (al_truthy(xaBeX64FrHasSimd(fr))) {
      const tmp3 = xaBeX64FrTmp3(fr);
      const __th_1 = st;
      const __th_2 = xaBeX64Emit([98n, 5n, tmp3, val], __th_1);
      return xaBeX64Emit([97n, xreg, 5n, tmp3], __th_2);
    } else {
      return xaBeX64Emit([94n, xreg, val], st);
    }
  } else if (al_eq(tag, sym("mem"))) {
    return xaBeX64Emit([95n, xreg, 5n, val], st);
  } else if ((al_eq(tag, sym("mem-simd")) || al_eq(tag, sym("mem-16tmp")))) {
    return xaBeX64Emit([97n, xreg, 5n, val], st);
  } else if (al_eq(tag, sym("gpr"))) {
    return xaBeX64Emit([79n, xreg, val], st);
  } else if ((al_eq(tag, sym("ymm")) || al_eq(tag, sym("mem-ymm")))) {
    throw new Error(("x64 SIMD: 128-bit load from a 256-bit location " + formatSexp(xloc)));
  } else {
    return st;
  }
}

/** Construct a width-appropriate XMM save instruction (movups if SIMD is active, else movsd). */
function xaBeX64XmmSaveIns(fr, base, disp, xreg) {
  return [(al_truthy(xaBeX64FrHasSimd(fr)) ? 98n : 96n), base, disp, xreg];
}

/** Construct a width-appropriate XMM restore instruction (movups if SIMD is active, else movsd). */
function xaBeX64XmmRestIns(fr, xreg, base, disp) {
  return [(al_truthy(xaBeX64FrHasSimd(fr)) ? 97n : 95n), xreg, base, disp];
}

/** Store an XMM register into a resolved destination, preserving 128-bit SIMD lanes when active. */
function xaBeX64StoreXmm(xloc, xreg, fr, st) {
  const tag = head(xloc);
  const val = tail(xloc);
  if (al_eq(tag, sym("xmm"))) {
    if ((val === xreg)) {
      return st;
    } else if (al_truthy(xaBeX64FrHasSimd(fr))) {
      const tmp3 = xaBeX64FrTmp3(fr);
      const __th_1 = st;
      const __th_2 = xaBeX64Emit([98n, 5n, tmp3, xreg], __th_1);
      return xaBeX64Emit([97n, val, 5n, tmp3], __th_2);
    } else {
      return xaBeX64Emit([94n, val, xreg], st);
    }
  } else if (al_eq(tag, sym("mem"))) {
    return xaBeX64Emit([96n, 5n, val, xreg], st);
  } else if ((al_eq(tag, sym("mem-simd")) || al_eq(tag, sym("mem-16tmp")))) {
    return xaBeX64Emit([98n, 5n, val, xreg], st);
  } else if (al_eq(tag, sym("gpr"))) {
    return xaBeX64Emit([80n, val, xreg], st);
  } else if ((al_eq(tag, sym("ymm")) || al_eq(tag, sym("mem-ymm")))) {
    throw new Error(("x64 SIMD: 128-bit store to a 256-bit location " + formatSexp(xloc)));
  } else {
    return st;
  }
}

/** Narrow a widened 256-bit location to its 128-bit view: `ymm` -> `xmm` register, `mem-ymm` temp -> `mem-simd`. */
function xaBeX64NarrowXloc(xloc) {
  if (al_eq(head(xloc), sym("ymm"))) {
    return cons(sym("xmm"), tail(xloc));
  } else if (al_eq(head(xloc), sym("mem-ymm"))) {
    return cons(sym("mem-simd"), tail(xloc));
  } else {
    return xloc;
  }
}

/**
 * Emit a move between any two resolved x86-64 locations, routing mem-to-mem copies through
 * unallocated scratch r11 (two 8-byte moves for 16-byte SIMD slots). 256-bit `ymm` registers move to each other
 * (`vmovapd`) and to the 32-byte `mem-ymm` cycle temp (`vmovupd`); any other `ymm`/`mem-ymm` move is narrowed.
 */
function xaBeX64MovXloc(dstXloc, srcXloc, fr, st) {
  if (al_equal(dstXloc, srcXloc)) {
    return st;
  } else {
    const dt = head(dstXloc);
    const dv = tail(dstXloc);
    const sT = head(srcXloc);
    const sv = tail(srcXloc);
    if ((al_eq(dt, sym("ymm")) ||
      al_eq(sT, sym("ymm")) ||
      al_eq(dt, sym("mem-ymm")) ||
      al_eq(sT, sym("mem-ymm")))) {
      if ((al_eq(dt, sym("ymm")) && al_eq(sT, sym("ymm")))) {
        return xaBeX64Emit([164n, dv, sv], st);
      } else if ((al_eq(dt, sym("ymm")) && al_eq(sT, sym("mem-ymm")))) {
        return xaBeX64Emit([106n, dv, 5n, sv], st);
      } else if ((al_eq(dt, sym("mem-ymm")) && al_eq(sT, sym("ymm")))) {
        return xaBeX64Emit([107n, 5n, dv, sv], st);
      } else if ((al_eq(dt, sym("mem-ymm")) && al_eq(sT, sym("mem-ymm")))) {
        throw new Error("x64 SIMD: 256-bit cycle temp copied onto itself");
      } else {
        return xaBeX64MovXloc(xaBeX64NarrowXloc(dstXloc), xaBeX64NarrowXloc(srcXloc), fr, st);
      }
    } else if (al_eq(dt, sym("gpr"))) {
      return xaBeX64LoadGpr(srcXloc, dv, st);
    } else if (al_eq(sT, sym("gpr"))) {
      return xaBeX64StoreGpr(dstXloc, sv, st);
    } else if (al_eq(dt, sym("xmm"))) {
      return xaBeX64LoadXmm(srcXloc, dv, fr, st);
    } else if (al_eq(sT, sym("xmm"))) {
      return xaBeX64StoreXmm(dstXloc, sv, fr, st);
    } else if (((al_eq(dt, sym("mem-simd")) || al_eq(dt, sym("mem-16tmp"))) &&
      (al_eq(sT, sym("mem-simd")) || al_eq(sT, sym("mem-16tmp"))))) {
      const __th_1 = st;
      const __th_2 = xaBeX64Emit([2n, 11n, 5n, sv], __th_1);
      const __th_3 = xaBeX64Emit([3n, 5n, dv, 11n], __th_2);
      const __th_4 = xaBeX64Emit([2n, 11n, 5n, al_wrap((sv + 8n))], __th_3);
      return xaBeX64Emit([3n, 5n, al_wrap((dv + 8n)), 11n], __th_4);
    } else {
      const __th_1 = st;
      const __th_2 = xaBeX64Emit([2n, 11n, 5n, sv], __th_1);
      return xaBeX64Emit([3n, 5n, dv, 11n], __th_2);
    }
  }
}

/** Lower a cycle-free sequence of RA parallel-copy moves into concrete x86-64 instructions. */
function xaBeX64EmitParcopyMovs(movs, fr, st) {
  if ((movs === null)) {
    return st;
  } else {
    const m = head(movs);
    const dloc = xaBeX64ResolveLoc(nth(1n, m), fr);
    const sloc = xaBeX64ResolveLoc(nth(2n, m), fr);
    return xaBeX64EmitParcopyMovs(tail(movs), fr, xaBeX64MovXloc(dloc, sloc, fr, st));
  }
}

/** Allocate a parallel-safe, unique static data label prefixed with the module's object prefix. */
function xaBeX64NewDataLbl(pfx, st) {
  const lp = xaCmodNextId(nth(2n, st));
  const cm1 = tail(lp);
  return cons(xaObjSym(pfx, head(lp), cm1), [nth(0n, st), nth(1n, st), cm1]);
}

/**
 * Emit an 8B-aligned immutable static f64 heap box (header 4312 + raw bits) in .data
 * and load its tag-5 pointer into reg.
 */
function xaBeX64EmitStaticF64Box(bits, reg, st) {
  const lp = xaBeX64NewDataLbl("xbx_df64_", st);
  const lbl = head(lp);
  const st1 = tail(lp);
  const __th_1 = (() => {
    const __th_1 = nth(2n, st1);
    const __th_2 = xaCmodEmitData([50n], __th_1);
    const __th_3 = xaCmodEmitData([0n, lbl], __th_2);
    const __th_4 = xaCmodEmitData([46n, 4312n], __th_3);
    return xaCmodEmitData([46n, bits], __th_4);
  })();
  const __th_2 = [nth(0n, st1), nth(1n, st1), __th_1];
  const __th_3 = xaBeX64Emit([15n, reg, lbl], __th_2);
  return xaBeX64Emit([11n, reg, 5n], __th_3);
}

/**
 * Append a raw string .data record: 8-aligned label, the bytes, then 1..8 NULs so it stays NUL-terminated AND ends
 * 8-aligned. Records after it assume an aligned start (a static closure at an odd address tags as 5, "Not callable").
 */
function xaBeX64EmitRawStrData(lbl, payload, cm) {
  const n = al_len(payload);
  const __th_1 = cm;
  const __th_2 = xaCmodEmitData([50n], __th_1);
  const __th_3 = xaCmodEmitData([0n, lbl], __th_2);
  const __th_4 = xaCmodEmitData([48n, payload], __th_3);
  return xaCmodEmitData([49n, al_wrap((xaBeX64AlignUp(al_wrap((n + 1n)), 8n) - n))], __th_4);
}

/**
 * Self-test helper: a (data "rs" "raw" s) operand of every length n..0, materialized by xa-be-x64-load-const-reg and laid
 * out from an odd offset, must get an 8-aligned label and >= 1 NUL, and end 8-aligned.
 */
function xaBeX64RawStrAlignOkP(n) {
  if ((n < 0n)) {
    return true;
  } else {
    const dm = mapPut(new Map(), "rs", ["raw", al_sub("0123456789abcdefghijklmnopqrstuvwxyz", 0n, n)]);
    const st = xaBeX64LoadConstReg([sym("imm-data"), "rs"], 0n, null, dm, [null, null, xaCmodNew()]);
    const items = reverse(xaCmodXcmdata(nth(2n, st)));
    const p1 = xaPass1Loop(items, 3n, 0n, null);
    const li = nth(1n, items);
    if (((head(li) === 0n) &&
      (xaLookupLabel(nth(1n, li), tail(p1)) === 8n) &&
      (head(p1) === al_wrap((8n + xaBeX64AlignUp(al_wrap((n + 1n)), 8n)))))) {
      return xaBeX64RawStrAlignOkP(al_wrap((n - 1n)));
    } else {
      return null;
    }
  }
}

/**
 * Self-test helper: an xa-rt-data-bclo static closure record laid out from an odd offset must self-align to 8 (its
 * tagged value is address + 4) and span exactly 40 bytes.
 */
function xaBeX64BcloAlignOkP() {
  const p1 = xaPass1Loop(reverse(xaRtDataBclo("c", "f", 1n, null)), 3n, 0n, null);
  return (al_bool((xaLookupLabel("c", tail(p1)) === 8n)) && al_bool((head(p1) === 48n)));
}

/** Pack a list of byte values little-endian into 64-bit data words in the module data section. */
function xaBeX64EmitByteListData(xs, cm) {
  if ((xs === null)) {
    return cm;
  } else {
    const b0 = (head(xs) & 255n);
    const r1 = tail(xs);
    const b1 = (pairp(r1) ? (head(r1) & 255n) : 0n);
    const r2 = (pairp(r1) ? tail(r1) : null);
    const b2 = (pairp(r2) ? (head(r2) & 255n) : 0n);
    const r3 = (pairp(r2) ? tail(r2) : null);
    const b3 = (pairp(r3) ? (head(r3) & 255n) : 0n);
    const r4 = (pairp(r3) ? tail(r3) : null);
    const b4 = (pairp(r4) ? (head(r4) & 255n) : 0n);
    const r5 = (pairp(r4) ? tail(r4) : null);
    const b5 = (pairp(r5) ? (head(r5) & 255n) : 0n);
    const r6 = (pairp(r5) ? tail(r5) : null);
    const b6 = (pairp(r6) ? (head(r6) & 255n) : 0n);
    const r7 = (pairp(r6) ? tail(r6) : null);
    const b7 = (pairp(r7) ? (head(r7) & 255n) : 0n);
    const rest = (pairp(r7) ? tail(r7) : null);
    const lo32 = (b0 + ((b1 * 256n) + ((b2 * 65536n) + (b3 * 16777216n))));
    const hi32 = (b4 + ((b5 * 256n) + ((b6 * 65536n) + (b7 * 16777216n))));
    const qw = xaBeX64U64ToI64((lo32 + (hi32 * 4294967296n)));
    return xaBeX64EmitByteListData(rest, xaCmodEmitData([46n, qw], cm));
  }
}

/** Emit a sequence of 64-bit integer words into the module data section. */
function xaBeX64EmitI64ListData(xs, cm) {
  if ((xs === null)) {
    return cm;
  } else {
    return xaBeX64EmitI64ListData(tail(xs), xaCmodEmitData([46n, head(xs)], cm));
  }
}

/** Pack pairs of 32-bit integers little-endian into 64-bit words in the module data section. */
function xaBeX64EmitI32ListData(xs, cm) {
  if ((xs === null)) {
    return cm;
  } else {
    const w0 = al_mod((head(xs) + 4294967296n), 4294967296n);
    const w1 = (pairp(tail(xs)) ? al_mod((head(tail(xs)) + 4294967296n), 4294967296n) : 0n);
    const rest = (pairp(tail(xs)) ? tail(tail(xs)) : null);
    const qw = xaBeX64U64ToI64((w0 + (w1 * 4294967296n)));
    return xaBeX64EmitI32ListData(rest, xaCmodEmitData([46n, qw], cm));
  }
}

/** Tail-recursively convert a vector slice to a list. */
/** @template A @param {readonly A[]} v @param {bigint} i @param {bigint} n @param {readonly A[]} acc @returns {readonly A[]} */
function xaBeX64VecToListLoop(v, i, n, acc) {
  if ((i >= n)) {
    return reverse(acc);
  } else {
    return xaBeX64VecToListLoop(v, al_wrap((i + 1n)), n, cons(al_vec_ref(v, i), acc));
  }
}

/** Normalize a compile-time vector or list datum into a plain list for static data emission. */
function xaBeX64VecToList(v) {
  if (vecp(v)) {
    return xaBeX64VecToListLoop(v, 0n, al_len(v), null);
  } else {
    return v;
  }
}

/** Load constant operand into GPR `reg`, updating `cmod` in `st` */
function xaBeX64LoadConstReg(op, reg, boxIntP, dataMap, st) {
  const tag = xaAirVOpTag(op);
  const a1 = xaAirVOpArg1(op);
  if (al_eq(tag, sym("imm-nil"))) {
    return xaBeX64Emit([4n, reg, 7n], st);
  } else if (al_eq(tag, sym("imm-t"))) {
    return xaBeX64Emit([16n, reg, "rt_val_t"], st);
  } else if (al_eq(tag, sym("imm-i"))) {
    if (al_truthy(boxIntP)) {
      if (al_truthy(xaBeX64FixnumFits(a1))) {
        return xaBeX64Emit([4n, reg, (a1 * 8n)], st);
      } else {
        const pair = xaCmodInternBig(numberToString(a1), nth(2n, st));
        const lbl = xaObjSym("xbig_", head(pair), tail(pair));
        const st1 = [nth(0n, st), nth(1n, st), tail(pair)];
        return xaBeX64Emit([16n, reg, lbl], st1);
      }
    } else {
      return xaBeX64Emit([4n, reg, a1], st);
    }
  } else if (al_eq(tag, sym("imm-sym"))) {
    const low = stringDowncase(a1);
    if (al_equal(low, "t")) {
      return xaBeX64Emit([16n, reg, "rt_val_t"], st);
    } else {
      const pair = xaCmodInternSym(low, nth(2n, st));
      const lbl = xaObjSym("xsym_", head(pair), tail(pair));
      const st1 = [nth(0n, st), nth(1n, st), tail(pair)];
      return xaBeX64Emit([16n, reg, lbl], st1);
    }
  } else if (al_eq(tag, sym("imm-str"))) {
    if ((al_len(a1) === 0n)) {
      return xaBeX64Emit([16n, reg, "rt_val_empty_str"], st);
    } else {
      const pair = xaCmodInternStr(a1, nth(2n, st));
      const lbl = xaObjSym("xstr_", head(pair), tail(pair));
      const st1 = [nth(0n, st), nth(1n, st), tail(pair)];
      const __th_1 = st1;
      const __th_2 = xaBeX64Emit([15n, reg, lbl], __th_1);
      return xaBeX64Emit([11n, reg, 2n], __th_2);
    }
  } else if (al_eq(tag, sym("imm-f"))) {
    const spbits = xaBeX64FloatSpecialBits(a1);
    if ((!(spbits === null))) {
      if (al_truthy(boxIntP)) {
        return xaBeX64EmitStaticF64Box(spbits, reg, st);
      } else {
        return xaBeX64Emit([4n, reg, spbits], st);
      }
    } else if (al_truthy(xaAirHexImmP(a1))) {
      const hbits = xaBeX64ParseHexI64(a1);
      if (al_truthy(boxIntP)) {
        return xaBeX64EmitStaticF64Box(hbits, reg, st);
      } else {
        return xaBeX64Emit([4n, reg, hbits], st);
      }
    } else {
      const fv = f64(a1);
      const pair = xaCmodAddQuote(fv, nth(2n, st));
      const lbl = xaObjSym("xq_", head(pair), tail(pair));
      const st1 = [nth(0n, st), nth(1n, st), tail(pair)];
      if (al_truthy(boxIntP)) {
        return xaBeX64Emit([16n, reg, lbl], st1);
      } else {
        const __th_1 = st1;
        const __th_2 = xaBeX64Emit([16n, reg, lbl], __th_1);
        return xaBeX64Emit([2n, reg, reg, 3n], __th_2);
      }
    }
  } else if (al_eq(tag, sym("imm-data"))) {
    const entry = ((dataMap === null) ? null : dataMap.get(a1));
    if ((entry === null)) {
      return xaBeX64Emit([4n, reg, 7n], st);
    } else {
      const kind = nth(0n, entry);
      const payload = nth(1n, entry);
      if (al_equal(kind, "string")) {
        return xaBeX64LoadConstReg([sym("imm-str"), payload], reg, boxIntP, dataMap, st);
      } else if (al_equal(kind, "bytes")) {
        if (stringp(payload)) {
          return xaBeX64LoadConstReg([sym("imm-str"), payload], reg, boxIntP, dataMap, st);
        } else {
          const lp = xaBeX64NewDataLbl("xbx_db_", st);
          const lbl = head(lp);
          const st1 = tail(lp);
          const bs = xaBeX64VecToList(payload);
          const n = xaListLen(bs);
          const aligned = xaBeX64AlignUp((17n + n), 8n);
          const hdr = (16n + (aligned * 256n));
          const cm0 = (() => {
            const __th_1 = nth(2n, st1);
            const __th_2 = xaCmodEmitData([50n], __th_1);
            const __th_3 = xaCmodEmitData([0n, lbl], __th_2);
            const __th_4 = xaCmodEmitData([46n, hdr], __th_3);
            const __th_5 = xaCmodEmitData([46n, n], __th_4);
            return xaBeX64EmitByteListData(bs, __th_5);
          })();
          const cm1 = ((al_mod(n, 8n) === 0n) ? xaCmodEmitData([46n, 0n], cm0) : cm0);
          const __th_1 = [nth(0n, st1), nth(1n, st1), cm1];
          const __th_2 = xaBeX64Emit([15n, reg, lbl], __th_1);
          return xaBeX64Emit([11n, reg, 2n], __th_2);
        }
      } else if (al_equal(kind, "raw")) {
        if (numberp(payload)) {
          return xaBeX64Emit([4n, reg, payload], st);
        } else if (stringp(payload)) {
          const lp = xaBeX64NewDataLbl("xbx_dr_", st);
          const lbl = head(lp);
          const st1 = tail(lp);
          const cm1 = xaBeX64EmitRawStrData(lbl, payload, nth(2n, st1));
          return xaBeX64Emit([15n, reg, lbl], [nth(0n, st1), nth(1n, st1), cm1]);
        } else if ((pairp(payload) || vecp(payload))) {
          const lp = xaBeX64NewDataLbl("xbx_dr_", st);
          const lbl = head(lp);
          const st1 = tail(lp);
          const bs = xaBeX64VecToList(payload);
          const cm1 = xaBeX64EmitByteListData(bs, xaCmodEmitData([0n, lbl], xaCmodEmitData([50n], nth(2n, st1))));
          return xaBeX64Emit([15n, reg, lbl], [nth(0n, st1), nth(1n, st1), cm1]);
        } else {
          return xaBeX64Emit([4n, reg, 0n], st);
        }
      } else if (al_equal(kind, "symbol")) {
        return xaBeX64LoadConstReg([sym("imm-sym"), String(payload)], reg, boxIntP, dataMap, st);
      } else if (al_equal(kind, "bigint")) {
        const dec = (stringp(payload) ? payload : numberToString(payload));
        const pair = xaCmodInternBig(dec, nth(2n, st));
        const lbl = xaObjSym("xbig_", head(pair), tail(pair));
        const st1 = [nth(0n, st), nth(1n, st), tail(pair)];
        return xaBeX64Emit([16n, reg, lbl], st1);
      } else if (al_equal(kind, "f64")) {
        const s = (f64p(payload) ? f64ToStr(payload) : String(payload));
        return xaBeX64LoadConstReg([sym("imm-f"), s], reg, boxIntP, dataMap, st);
      } else if ((al_equal(kind, "u8-vec") || al_equal(kind, "i32-vec") || al_equal(kind, "i64-vec"))) {
        const lp = xaBeX64NewDataLbl("xbx_dtv_", st);
        const lbl = head(lp);
        const st1 = tail(lp);
        const xs = ((payload === null) ? null : xaBeX64VecToList(payload));
        const n = xaListLen(xs);
        const knum = (al_equal(kind, "u8-vec") ? 248n : (al_equal(kind, "i32-vec") ? 184n : 136n));
        const eb = (al_equal(kind, "u8-vec") ? 1n : (al_equal(kind, "i32-vec") ? 4n : 8n));
        const aligned = xaBeX64AlignUp((16n + (n * eb)), 8n);
        const hdr = (knum + (aligned * 256n));
        const cm1 = (() => {
          const __th_1 = nth(2n, st1);
          const __th_2 = xaCmodEmitData([50n], __th_1);
          const __th_3 = xaCmodEmitData([0n, lbl], __th_2);
          const __th_4 = xaCmodEmitData([46n, hdr], __th_3);
          return xaCmodEmitData([46n, n], __th_4);
        })();
        const __th_1 = (al_equal(kind, "u8-vec") ? xaBeX64EmitByteListData(xs, cm1) : (al_equal(kind, "i32-vec") ? xaBeX64EmitI32ListData(xs, cm1) : xaBeX64EmitI64ListData(xs, cm1)));
        const __th_2 = [nth(0n, st1), nth(1n, st1), __th_1];
        const __th_3 = xaBeX64Emit([15n, reg, lbl], __th_2);
        return xaBeX64Emit([11n, reg, 5n], __th_3);
      } else if ((al_equal(kind, "pair") || al_equal(kind, "vec") || al_equal(kind, "map"))) {
        const qv = xaBeX64NormQval(payload);
        const pair = xaCmodAddQuote(qv, nth(2n, st));
        const lbl = xaObjSym("xq_", head(pair), tail(pair));
        const st1 = [nth(0n, st), nth(1n, st), tail(pair)];
        return xaBeX64Emit([16n, reg, lbl], st1);
      } else {
        return xaBeX64Emit([4n, reg, 7n], st);
      }
    }
  } else {
    return xaBeX64Emit([4n, reg, 7n], st);
  }
}

/** Look up an AIR vreg's pre-resolved concrete x86-64 operand in O(1), falling back to exact error diagnostics on miss. */
function xaBeX64VregLoc(vname, locMap, vmap, fr) {
  const xloc = (al_at(fr, 25n)).get(vname);
  if ((!(xloc === null))) {
    return xloc;
  } else {
    const vid = vmap.get(vname);
    if ((vid === null)) {
      throw new Error(("Unknown AIR vreg: " + vname));
    } else {
      const loc = locMap.get(vid);
      if ((loc === null)) {
        throw new Error(("Unallocated AIR vreg: " + vname));
      } else if (stringp(loc)) {
        const gid = xaBeX64GprId(loc);
        if ((gid >= 0n)) {
          return cons(sym("gpr"), gid);
        } else {
          const xid = xaBeX64XmmId(loc);
          if ((xid >= 0n)) {
            return cons(sym("xmm"), xid);
          } else {
            throw new Error(("Unknown x64 register: " + loc));
          }
        }
      } else {
        const rep = xaBeX64FrVrepM(fr).get(vid);
        const simdP = (al_bool((!(rep === null))) && al_equal(rep, "simd"));
        return xaBeX64ResolveLocTyped(loc, simdP, fr);
      }
    }
  }
}

/** Load either a vreg or a constant AIR operand into a target GPR. */
function xaBeX64LoadOpGpr(op, reg, locMap, vmap, fr, boxIntP, dataMap, st) {
  if (al_eq(xaAirVOpTag(op), sym("var"))) {
    return xaBeX64LoadGpr(xaBeX64VregLoc(xaAirVOpArg1(op), locMap, vmap, fr), reg, st);
  } else {
    return xaBeX64LoadConstReg(op, reg, boxIntP, dataMap, st);
  }
}

/** Load a vreg or constant AIR operand into an XMM register (routing immediates via r11 + movq). */
function xaBeX64LoadOpXmm(op, xreg, locMap, vmap, fr, dataMap, st) {
  const tag = xaAirVOpTag(op);
  if (al_eq(tag, sym("var"))) {
    return xaBeX64LoadXmm(xaBeX64VregLoc(xaAirVOpArg1(op), locMap, vmap, fr), xreg, fr, st);
  } else {
    const __th_1 = st;
    const __th_2 = xaBeX64LoadConstReg(op, 11n, null, dataMap, __th_1);
    return xaBeX64Emit([79n, xreg, 11n], __th_2);
  }
}

/** Extract a sign-extended imm32 value for direct mov qword [mem], imm32 stores, or nil if unencodable. */
function xaBeX64ConstI32IfOk(op, boxIntP, dataMap) {
  const tag = xaAirVOpTag(op);
  const a1 = xaAirVOpArg1(op);
  if (al_eq(tag, sym("imm-nil"))) {
    return 7n;
  } else if (al_eq(tag, sym("imm-i"))) {
    if (al_truthy(boxIntP)) {
      if (al_truthy(xaBeX64FixnumFits(a1))) {
        const v = (a1 * 8n);
        if (al_truthy(xaBeX64I32Fits(v))) {
          return v;
        } else {
          return null;
        }
      } else {
        return null;
      }
    } else if (al_truthy(xaBeX64I32Fits(a1))) {
      return a1;
    } else {
      return null;
    }
  } else if (al_eq(tag, sym("imm-data"))) {
    const entry = ((dataMap === null) ? null : dataMap.get(a1));
    if (((!(entry === null)) &&
      al_equal(nth(0n, entry), "raw") &&
      numberp(nth(1n, entry)) &&
      al_truthy(xaBeX64I32Fits(nth(1n, entry))))) {
      return nth(1n, entry);
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/** Materialize a constant AIR operand directly into a GPR or memory slot (using mov-mi64 when imm32 fits). */
function xaBeX64StoreConstXloc(dstXloc, op, boxIntP, dataMap, st) {
  if (al_eq(head(dstXloc), sym("gpr"))) {
    return xaBeX64LoadConstReg(op, tail(dstXloc), boxIntP, dataMap, st);
  } else {
    const imm32 = (al_eq(head(dstXloc), sym("mem")) ? xaBeX64ConstI32IfOk(op, boxIntP, dataMap) : null);
    if ((!(imm32 === null))) {
      return xaBeX64Emit([142n, 5n, tail(dstXloc), imm32], st);
    } else {
      const __th_1 = st;
      const __th_2 = xaBeX64LoadConstReg(op, 11n, boxIntP, dataMap, __th_1);
      return xaBeX64StoreGpr(dstXloc, 11n, __th_2);
    }
  }
}

/** Move any AIR operand (vreg or constant) into any resolved destination (GPR, XMM, or memory). */
function xaBeX64MoveOpToXloc(dstXloc, op, locMap, vmap, fr, boxIntP, dataMap, st) {
  if (al_eq(xaAirVOpTag(op), sym("var"))) {
    const sloc = xaBeX64VregLoc(xaAirVOpArg1(op), locMap, vmap, fr);
    return xaBeX64MovXloc(dstXloc, sloc, fr, st);
  } else if (al_eq(head(dstXloc), sym("xmm"))) {
    return xaBeX64LoadOpXmm(op, tail(dstXloc), locMap, vmap, fr, dataMap, st);
  } else {
    return xaBeX64StoreConstXloc(dstXloc, op, boxIntP, dataMap, st);
  }
}

/** Classify an AIR-L opcode's fixed x86-64 input register constraint family (0 none, 1 div/mulh, 2 shift, 3 cas, 4 memcpy, 5 sys). */
function xaBeX64MirUseKind(opstr) {
  const n = al_len(opstr);
  if (((n < 4n) || (!(al_at(opstr, 0n) === 108n)))) {
    return 0n;
  } else {
    switch (al_at(opstr, 2n)) {
      case 115n:
      {
        if ((al_equal(opstr, "l.sdiv") || al_equal(opstr, "l.srem"))) {
          return 1n;
        } else if ((al_equal(opstr, "l.shl") || al_equal(opstr, "l.shr") || al_equal(opstr, "l.sar"))) {
          return 2n;
        } else if (al_equal(opstr, "l.sys")) {
          return 5n;
        } else {
          return 0n;
        }
      }
      case 117n:
      {
        if ((al_equal(opstr, "l.udiv") || al_equal(opstr, "l.urem") || al_equal(opstr, "l.umulh"))) {
          return 1n;
        } else {
          return 0n;
        }
      }
      case 109n:
      {
        if (al_equal(opstr, "l.mulh")) {
          return 1n;
        } else if (al_equal(opstr, "l.memcpy")) {
          return 4n;
        } else {
          return 0n;
        }
      }
      case 99n:
      {
        if (al_equal(opstr, "l.cas")) {
          return 3n;
        } else {
          return 0n;
        }
      }
      default:
      {
        return 0n;
      }
    }
  }
}

/**
 * Pack per-instruction register-constraint configuration (op name, arg/ret regs, CAS index)
 * for MIR use-list construction.
 */
function xaBeX64MirMkUseCfg(opstr, rawArgs, target, fixedCallP, retP) {
  const ukind = (al_truthy(fixedCallP) ? 0n : xaBeX64MirUseKind(opstr));
  const argRegs = (
    al_truthy(fixedCallP)
      ? (al_truthy(retP) ? xaAirRaTgtRets(target) : xaAirRaTgtArgs(target))
      : null
  );
  const nTargs = ((argRegs === null) ? 0n : xaListLen(argRegs));
  const tfp = (al_truthy(fixedCallP) ? xaAirRaTgtFp(target) : null);
  const casOldIdx = (
    ((ukind === 3n) && pairp(rawArgs) && al_eq(xaAirVOpTag(head(rawArgs)), sym("imm-type")))
      ? 3n
      : 2n
  );
  return [ukind, argRegs, tfp, fixedCallP, casOldIdx, nTargs];
}

/**
 * Fast path when an instruction has NO fixed-register operand constraints (90%+ of MIR instructions).
 * When `has-fp-p` is nil, skips `vrep-m` lookup and 3 string comparisons per operand.
 */
function xaBeX64MirAddUsesNofixedInt(rawArgs, vmap, acc) {
  if ((rawArgs === null)) {
    return reverse(acc);
  } else {
    const a = head(rawArgs);
    if ((!(al_eq(xaAirVOpTag(a), sym("var"))))) {
      return xaBeX64MirAddUsesNofixedInt(tail(rawArgs), vmap, acc);
    } else {
      const vid = vmap.get(xaAirVOpArg1(a));
      if ((vid === null)) {
        return xaBeX64MirAddUsesNofixedInt(tail(rawArgs), vmap, acc);
      } else {
        return xaBeX64MirAddUsesNofixedInt(tail(rawArgs), vmap, cons(xaAirRaMkUse(vid, sym("any")), acc));
      }
    }
  }
}

/** Fast path when an instruction has NO fixed-register operand constraints in a function with FP/SIMD vregs. */
function xaBeX64MirAddUsesNofixed(rawArgs, vmap, vrepM, acc) {
  if ((rawArgs === null)) {
    return reverse(acc);
  } else {
    const a = head(rawArgs);
    if ((!(al_eq(xaAirVOpTag(a), sym("var"))))) {
      return xaBeX64MirAddUsesNofixed(tail(rawArgs), vmap, vrepM, acc);
    } else {
      const vid = vmap.get(xaAirVOpArg1(a));
      if ((vid === null)) {
        return xaBeX64MirAddUsesNofixed(tail(rawArgs), vmap, vrepM, acc);
      } else {
        const rep0 = vrepM.get(vid);
        const con = (
          ((!(rep0 === null)) &&
            (al_equal(rep0, "f64") || al_equal(rep0, "f32") || al_equal(rep0, "simd")))
            ? sym("fp")
            : sym("any")
        );
        return xaBeX64MirAddUsesNofixed(tail(rawArgs), vmap, vrepM, cons(xaAirRaMkUse(vid, con), acc));
      }
    }
  }
}

/** Detect whether any vreg in the function has FP or SIMD representation so integer-only functions skip vrep-m lookups. */
function xaBeX64VregsHasFpP(vregs, i, n) {
  if ((i >= n)) {
    return null;
  } else {
    const rep = xaAirRaVregRep(al_vec_ref(vregs, i));
    if ((al_equal(rep, "f64") || al_equal(rep, "f32") || al_equal(rep, "simd"))) {
      return true;
    } else {
      return xaBeX64VregsHasFpP(vregs, al_wrap((i + 1n)), n);
    }
  }
}

/**
 * Translate AIR operand uses into MIR RA use constraints (SysV call/ret regs, rax for div/mulh/cas,
 * rcx for shifts, rdi/rsi/rdx for memcpy, Linux syscall regs), relaxing duplicate fixed uses of one vreg.
 */
function xaBeX64MirAddUsesRaw(rawArgs, rawIdx, vmap, vrepM, ucfg, gidx, fidx, fixedSeen, acc) {
  if ((rawArgs === null)) {
    return reverse(acc);
  } else {
    const a = head(rawArgs);
    if ((!(al_eq(xaAirVOpTag(a), sym("var"))))) {
      return xaBeX64MirAddUsesRaw(tail(rawArgs), al_wrap((rawIdx + 1n)), vmap, vrepM, ucfg, gidx, fidx, fixedSeen, acc);
    } else {
      const vid = vmap.get(xaAirVOpArg1(a));
      if ((vid === null)) {
        return xaBeX64MirAddUsesRaw(tail(rawArgs), al_wrap((rawIdx + 1n)), vmap, vrepM, ucfg, gidx, fidx, fixedSeen, acc);
      } else {
        const rep0 = ((vrepM === null) ? null : vrepM.get(vid));
        const fpOrSimd = (
          al_bool((!(rep0 === null))) &&
          (al_equal(rep0, "f64") || (al_equal(rep0, "f32") || al_equal(rep0, "simd")))
        );
        const ukind = nth(0n, ucfg);
        const targs = nth(1n, ucfg);
        const tfp = nth(2n, ucfg);
        const fixedCallP = nth(3n, ucfg);
        const casOldIdx = nth(4n, ucfg);
        const nTargs = nth(5n, ucfg);
        const conRaw = (al_truthy(fixedCallP) ? (al_truthy(fpOrSimd) ? ((fidx < 8n) ? [sym("fixed"), nth(fidx, tfp)] : sym("fp")) : ((gidx < nTargs) ? [sym("fixed"), nth(gidx, targs)] : sym("any"))) : (((ukind === 1n) && (rawIdx === 0n)) ? [sym("fixed"), "rax"] : (((ukind === 2n) && (rawIdx === 1n)) ? [sym("fixed"), "rcx"] : (((ukind === 3n) && (rawIdx === casOldIdx)) ? [sym("fixed"), "rax"] : (((ukind === 4n) && (rawIdx === 0n)) ? [sym("fixed"), "rdi"] : (((ukind === 4n) && (rawIdx === 1n)) ? [sym("fixed"), "rsi"] : (((ukind === 4n) && (rawIdx === 2n)) ? [sym("fixed"), "rdx"] : (((ukind === 5n) && (rawIdx < 7n)) ? [sym("fixed"), nth(rawIdx, ["rax", "rdi", "rsi", "rdx", "r10", "r8", "r9"])] : (al_truthy(fpOrSimd) ? sym("fp") : sym("any"))))))))));
        const isFixed = (pairp(conRaw) && al_eq(head(conRaw), sym("fixed")));
        const dupFixed = (al_truthy(isFixed) ? (al_bool((!(fixedSeen === null))) && al_bool(fixedSeen.has(vid))) : null);
        const con = (al_truthy(dupFixed) ? (al_truthy(fpOrSimd) ? sym("fp") : sym("any")) : conRaw);
        const fseen1 = (
          (al_truthy(isFixed) && (!al_truthy(dupFixed)))
            ? mapPut(((fixedSeen === null) ? new Map() : fixedSeen), vid, true)
            : fixedSeen
        );
        const gidx1 = ((al_truthy(fixedCallP) && (!al_truthy(fpOrSimd))) ? al_wrap((gidx + 1n)) : gidx);
        const fidx1 = ((al_truthy(fixedCallP) && al_truthy(fpOrSimd)) ? al_wrap((fidx + 1n)) : fidx);
        return xaBeX64MirAddUsesRaw(tail(rawArgs), al_wrap((rawIdx + 1n)), vmap, vrepM, ucfg, gidx1, fidx1, fseen1, cons(xaAirRaMkUse(vid, con), acc));
      }
    }
  }
}

/** Identify x86-64 two-address ALU/FP ops whose destination prefers tying to operand 0 in RA. */
function xaBeX64Mir2addrP(opstr) {
  if (((al_len(opstr) < 4n) || (!(al_at(opstr, 0n) === 108n)))) {
    return null;
  } else {
    switch (al_at(opstr, 2n)) {
      case 97n:
      {
        return (al_equal(opstr, "l.add") || (al_equal(opstr, "l.and") || al_equal(opstr, "l.add.ovf")));
      }
      case 115n:
      {
        return (
          al_equal(opstr, "l.sub") ||
          (
            al_equal(opstr, "l.shl") ||
            (al_equal(opstr, "l.shr") || (al_equal(opstr, "l.sar") || al_equal(opstr, "l.sub.ovf")))
          )
        );
      }
      case 111n:
      {
        return al_equal(opstr, "l.or");
      }
      case 120n:
      {
        return al_equal(opstr, "l.xor");
      }
      case 102n:
      {
        return (
          al_equal(opstr, "l.fadd") ||
          (al_equal(opstr, "l.fsub") || (al_equal(opstr, "l.fmul") || al_equal(opstr, "l.fdiv")))
        );
      }
      case 112n:
      {
        return al_equal(opstr, "l.ptr.add");
      }
      default:
      {
        return null;
      }
    }
  }
}

/**
 * Use index the destination of a SIMD op prefers to share (RA `tied` hint), or nil: `v.fma` accumulates into its
 * addend (vfmadd231 dst = a*b + dst), 128-bit `v.add`/`v.mul`/`v.cmpeq` are 2-address SSE (dst op= src), and a
 * `v.extract`/`v.widen` reusing its dying source register needs no copy.
 */
function xaBeX64MirVTieIdx(opstr, rawArgs, dsts) {
  if (al_equal(opstr, "v.fma")) {
    if (((xaListLen(rawArgs) === 3n) &&
      al_eq(xaAirVOpTag(nth(0n, rawArgs)), sym("var")) &&
      al_eq(xaAirVOpTag(nth(1n, rawArgs)), sym("var")) &&
      al_eq(xaAirVOpTag(nth(2n, rawArgs)), sym("var")))) {
      return 2n;
    } else {
      return null;
    }
  } else if ((al_equal(opstr, "v.add") ||
    al_equal(opstr, "v.mul") ||
    al_equal(opstr, "v.cmpeq") ||
    al_equal(opstr, "v.or"))) {
    if ((pairp(rawArgs) &&
      al_eq(xaAirVOpTag(head(rawArgs)), sym("var")) &&
      pairp(dsts) &&
      (xaAirTypeBytes(xaAirVDstType(head(dsts))) <= 16n))) {
      return 0n;
    } else {
      return null;
    }
  } else if ((al_equal(opstr, "v.extract") || al_equal(opstr, "v.widen"))) {
    const src = (
      (pairp(rawArgs) && al_eq(xaAirVOpTag(head(rawArgs)), sym("imm-type")))
        ? tail(rawArgs)
        : rawArgs
    );
    if ((pairp(src) && al_eq(xaAirVOpTag(head(src)), sym("var")))) {
      return 0n;
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/**
 * Attach x86-64 RA definition constraints (fixed rax/rdx for div/rem/mulh/cas/cycles/sys,
 * tied-0 for 2-address ops, ABI return registers for calls) to an instruction's defs.
 */
function xaBeX64MirDefFixed0(opstr) {
  if (((al_len(opstr) < 4n) || (!(al_at(opstr, 0n) === 108n)))) {
    return null;
  } else {
    switch (al_at(opstr, 2n)) {
      case 115n:
      {
        if (al_equal(opstr, "l.sdiv")) {
          return "rax";
        } else if (al_equal(opstr, "l.srem")) {
          return "rdx";
        } else if (al_equal(opstr, "l.sys")) {
          return "rax";
        } else {
          return null;
        }
      }
      case 117n:
      {
        if (al_equal(opstr, "l.udiv")) {
          return "rax";
        } else if ((al_equal(opstr, "l.urem") || al_equal(opstr, "l.umulh"))) {
          return "rdx";
        } else {
          return null;
        }
      }
      case 99n:
      {
        if ((al_equal(opstr, "l.cas") || al_equal(opstr, "l.cycles"))) {
          return "rax";
        } else {
          return null;
        }
      }
      case 109n:
      {
        if (al_equal(opstr, "l.mulh")) {
          return "rdx";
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

/** Fast-path def list builder for integer/val-only functions (no FP/SIMD vregs, skips vrep-m lookups). */
function xaBeX64MirBuildDefsInt(dvids, idx, fixed0, trets, nTrets, callOrRet, tied0Ok, gidx, acc) {
  if ((dvids === null)) {
    return reverse(acc);
  } else {
    const vid = head(dvids);
    const con = (((idx === 0n) && (!(fixed0 === null))) ? [sym("fixed"), fixed0] : (((idx === 0n) && al_truthy(tied0Ok)) ? [sym("tied"), (numberp(tied0Ok) ? tied0Ok : 0n)] : (al_truthy(callOrRet) ? ((gidx < nTrets) ? [sym("fixed"), nth(gidx, trets)] : sym("any")) : sym("any"))));
    const gidx1 = (al_truthy(callOrRet) ? al_wrap((gidx + 1n)) : gidx);
    return xaBeX64MirBuildDefsInt(tail(dvids), al_wrap((idx + 1n)), fixed0, trets, nTrets, callOrRet, tied0Ok, gidx1, cons(xaAirRaMkDef(vid, con), acc));
  }
}

/** Attach x86-64 RA definition constraints across both GPR and FP/SIMD vregs. */
function xaBeX64MirBuildDefsLoop(dvids, idx, vrepM, fixed0, trets, nTrets, tfp, callOrRet, tied0Ok, gidx, fidx, acc) {
  if ((vrepM === null)) {
    return xaBeX64MirBuildDefsInt(dvids, idx, fixed0, trets, nTrets, callOrRet, tied0Ok, gidx, acc);
  } else if ((dvids === null)) {
    return reverse(acc);
  } else {
    const vid = head(dvids);
    const rep0 = vrepM.get(vid);
    const fpOrSimd = (
      al_bool((!(rep0 === null))) &&
      (al_equal(rep0, "f64") || (al_equal(rep0, "f32") || al_equal(rep0, "simd")))
    );
    const con = (((idx === 0n) && (!(fixed0 === null))) ? [sym("fixed"), fixed0] : (((idx === 0n) && al_truthy(tied0Ok)) ? [sym("tied"), (numberp(tied0Ok) ? tied0Ok : 0n)] : (al_truthy(callOrRet) ? (al_truthy(fpOrSimd) ? ((fidx < 8n) ? [sym("fixed"), nth(fidx, tfp)] : sym("fp")) : ((gidx < nTrets) ? [sym("fixed"), nth(gidx, trets)] : sym("any"))) : (al_truthy(fpOrSimd) ? sym("fp") : sym("any")))));
    const gidx1 = ((al_truthy(callOrRet) && (!al_truthy(fpOrSimd))) ? al_wrap((gidx + 1n)) : gidx);
    const fidx1 = ((al_truthy(callOrRet) && al_truthy(fpOrSimd)) ? al_wrap((fidx + 1n)) : fidx);
    return xaBeX64MirBuildDefsLoop(tail(dvids), al_wrap((idx + 1n)), vrepM, fixed0, trets, nTrets, tfp, callOrRet, tied0Ok, gidx1, fidx1, cons(xaAirRaMkDef(vid, con), acc));
  }
}

function xaBeX64MirBuildDefs(dvids, idx, vrepM, opstr, target, callP, retP, tied0Ok, gidx, fidx, acc) {
  const callOrRet = (al_truthy(callP) ? callP : retP);
  const fixed0 = (al_truthy(callOrRet) ? null : xaBeX64MirDefFixed0(opstr));
  const trets = (al_truthy(callOrRet) ? xaAirRaTgtRets(target) : null);
  const nTrets = (al_truthy(callOrRet) ? xaListLen(trets) : 0n);
  const tfp = (al_truthy(callOrRet) ? xaAirRaTgtFp(target) : null);
  return xaBeX64MirBuildDefsLoop(dvids, idx, vrepM, fixed0, trets, nTrets, tfp, callOrRet, tied0Ok, gidx, fidx, acc);
}

/**
 * Lower one AIR instruction to an RA MIR instruction with exact safepoint/call/arena/catch
 * flags, hardware clobber sets, and fixed/tied operand constraints.
 */
function xaBeX64MirInst(ins, vmap, vrepM, target, allCallerClobs) {
  const op0 = xaAirInstOp(ins);
  const opstr = (stringp(op0) ? op0 : (symbolp(op0) ? symbolToString(op0) : String(op0)));
  const c0 = ((al_len(opstr) > 0n) ? al_at(opstr, 0n) : 0n);
  const rawArgs = xaAirInstArgs(ins);
  const dsts = xaAirInstDsts(ins);
  const defVids = ((dsts === null) ? null : ((tail(dsts) === null) ? (() => {
    const dv = vmap.get(xaAirVDstName(head(dsts)));
    if ((dv === null)) {
      return null;
    } else {
      return [dv];
    }
  })() : xaAirRaBridgeDstVids(dsts, vmap, null)));
  if ((c0 === 108n)) {
    const c2 = ((al_len(opstr) > 2n) ? al_at(opstr, 2n) : 0n);
    const allocP = (al_bool((c2 === 97n)) && (al_equal(opstr, "l.alloc") || al_equal(opstr, "l.alloc.fill")));
    const coldAllocP = (al_truthy(allocP) ? al_equal(opstr, "l.alloc") : null);
    const wbP = (al_bool((c2 === 115n)) && al_equal(opstr, "l.store.wb"));
    const memsetP = (al_bool((c2 === 109n)) && al_equal(opstr, "l.memset"));
    const flags = (al_truthy(coldAllocP) ? 257n : (al_truthy(allocP) ? 1n : 0n));
    const clobbers = (al_truthy(coldAllocP) ? ["rax", "rcx"] : ((al_truthy(allocP) || al_truthy(wbP) || al_truthy(memsetP)) ? allCallerClobs : ((c2 === 115n) ? (al_equal(opstr, "l.sys") ? ["rax", "rcx", "r11", "rdi", "rsi", "rdx", "r10", "r8", "r9"] : ((al_equal(opstr, "l.sdiv") || al_equal(opstr, "l.srem")) ? ["rax", "rdx"] : (((al_equal(opstr, "l.shl") || al_equal(opstr, "l.shr") || al_equal(opstr, "l.sar")) &&
      pairp(tail(rawArgs)) &&
      (!(al_eq(xaAirVOpTag(nth(1n, rawArgs)), sym("imm-i"))))) ? ["rcx"] : null))) : ((c2 === 117n) ? (
      (al_equal(opstr, "l.udiv") || al_equal(opstr, "l.urem") || al_equal(opstr, "l.umulh"))
        ? ["rax", "rdx"]
        : null
    ) : ((c2 === 99n) ? (al_equal(opstr, "l.cas") ? ["rax"] : (al_equal(opstr, "l.cpu.has") ? ["rax", "rcx", "rdx"] : (al_equal(opstr, "l.cycles") ? ["rax", "rdx"] : null))) : ((c2 === 109n) ? (al_equal(opstr, "l.memcpy") ? ["rdi", "rsi", "rdx", "rcx"] : (al_equal(opstr, "l.mulh") ? ["rax", "rdx"] : null)) : null))))));
    const ukind = xaBeX64MirUseKind(opstr);
    const uses = (
      (ukind === 0n)
        ? (
          (vrepM === null)
            ? xaBeX64MirAddUsesNofixedInt(rawArgs, vmap, null)
            : xaBeX64MirAddUsesNofixed(rawArgs, vmap, vrepM, null)
        )
        : (() => {
          const casOldIdx = (
            ((ukind === 3n) && pairp(rawArgs) && al_eq(xaAirVOpTag(head(rawArgs)), sym("imm-type")))
              ? 3n
              : 2n
          );
          return xaBeX64MirAddUsesRaw(rawArgs, 0n, vmap, vrepM, [ukind, null, null, null, casOldIdx, 0n], 0n, 0n, null, null);
        })()
    );
    const tied0Ok = (
      al_truthy(xaBeX64Mir2addrP(opstr))
        ? (al_truthy(xaAirRaBridgeRawArg0VarP(rawArgs)) ? (pairp(uses) && pairp(defVids)) : null)
        : null
    );
    const defs = ((defVids === null) ? null : (((c2 === 99n) && al_equal(opstr, "l.clo.self")) ? null : (((vrepM === null) && (tail(defVids) === null)) ? (() => {
      const fixed0 = xaBeX64MirDefFixed0(opstr);
      return [
        xaAirRaMkDef(
          head(defVids),
          ((!(fixed0 === null)) ? [sym("fixed"), fixed0] : (al_truthy(tied0Ok) ? [sym("tied"), 0n] : sym("any")))
        )
      ];
    })() : (() => {
      const fixed0 = xaBeX64MirDefFixed0(opstr);
      return xaBeX64MirBuildDefsLoop(defVids, 0n, vrepM, fixed0, null, 0n, null, null, tied0Ok, 0n, 0n, null);
    })())));
    return xaAirRaMkMinst(opstr, uses, defs, clobbers, flags);
  } else if ((c0 === 118n)) {
    const uses = xaBeX64MirAddUsesNofixed(rawArgs, vmap, vrepM, null);
    const tie = ((pairp(uses) && pairp(defVids)) ? xaBeX64MirVTieIdx(opstr, rawArgs, xaAirInstDsts(ins)) : null);
    const defs = (
      (defVids === null)
        ? null
        : xaBeX64MirBuildDefsLoop(defVids, 0n, vrepM, null, null, 0n, null, null, tie, 0n, 0n, null)
    );
    return xaAirRaMkMinst(opstr, uses, defs, null, 0n);
  } else {
    const attrs = xaAirInstAttrs(ins);
    const callP = (
      (c0 === 99n)
        ? (
          al_equal(opstr, "call") ||
          (al_equal(opstr, "call.u") || (al_equal(opstr, "call.clo") || al_equal(opstr, "call.rt")))
        )
        : al_equal(opstr, "h.mv.call")
    );
    const cloCallP = (al_equal(opstr, "call.clo") || al_equal(opstr, "h.mv.call"));
    const rtCallP = (al_bool((c0 === 99n)) && al_equal(opstr, "call.rt"));
    const rtCallee = ((al_truthy(rtCallP) && pairp(rawArgs)) ? xaAirVCalleeName(rawArgs) : null);
    const rtGcP = ((rtCallee === null) ? true : al_bool((!al_truthy(xaBeX64RtNogcP(rtCallee)))));
    const nogcCallP = (
      al_truthy(rtCallP)
        ? (
          al_truthy((
            (!al_truthy(rtGcP))
              ? true
              : (
                pairp(attrs)
                  ? (() => {
                    const ngAttr = xaAirVGetAttr(attrs, "nogc");
                    return (
                      al_bool((!(ngAttr === null))) &&
                      (
                        al_bool((!(tail(ngAttr) === null))) &&
                        al_bool(((tail(xaAirVAttrEffMask(attrs, 0n, null)) & 28n) === 0n))
                      )
                    );
                  })()
                  : null
              )
          ))
            ? (al_bool((attrs === null)) || al_bool((xaAirVHasAttrP(attrs, "safepoint") === null)))
            : null
        )
        : null
    );
    const arenaEnterP = (al_bool((c0 === 104n)) && al_equal(opstr, "h.arena.enter"));
    const arenaExitP = (al_bool((c0 === 104n)) && al_equal(opstr, "h.arena.exit"));
    const catchEnterP = (al_bool((c0 === 104n)) && al_equal(opstr, "h.catch.enter"));
    const catchExitP = (al_bool((c0 === 104n)) && al_equal(opstr, "h.catch.exit"));
    const cloNewSpP = (al_bool((c0 === 104n)) && (al_equal(opstr, "h.clo.new") && al_bool((xaListLen(rawArgs) > 1n))));
    const safepointP = al_or(
      (al_truthy(callP) ? al_bool((!al_truthy(nogcCallP))) : null),
      () => (
        al_truthy(arenaExitP)
          ? arenaExitP
          : (
            al_truthy(catchEnterP)
              ? catchEnterP
              : (al_truthy(cloNewSpP) ? cloNewSpP : ((c0 === 104n) ? xaAirRaBridgeIsHGcOpP(opstr) : null))
          )
      )
    );
    const f0 = (al_truthy(safepointP) ? 1n : 0n);
    const f1 = (al_truthy(callP) ? (f0 | 2n) : f0);
    const f4 = (al_truthy(arenaEnterP) ? (f1 | 16n) : f1);
    const f5 = (al_truthy(arenaExitP) ? (f4 | 32n) : f4);
    const f6 = (al_truthy(catchEnterP) ? (f5 | 64n) : f5);
    const flags = (al_truthy(catchExitP) ? (f6 | 128n) : f6);
    const clobbers = (
      (al_truthy(callP) || al_truthy(arenaExitP) || al_truthy(safepointP) || al_truthy(arenaEnterP))
        ? allCallerClobs
        : null
    );
    const varRtP = (al_truthy(rtCallP) ? ((!(rtCallee === null)) ? xaBeX64RtVariadicP(rtCallee) : null) : null);
    const fixedCallP = (al_truthy(callP) ? (al_bool((!al_truthy(cloCallP))) && al_bool((!al_truthy(varRtP)))) : null);
    const uses = (al_truthy(fixedCallP) ? (() => {
      const ucfg = xaBeX64MirMkUseCfg(opstr, rawArgs, target, true, null);
      return xaBeX64MirAddUsesRaw(rawArgs, 0n, vmap, vrepM, ucfg, 0n, 0n, null, null);
    })() : ((vrepM === null) ? xaBeX64MirAddUsesNofixedInt(rawArgs, vmap, null) : xaBeX64MirAddUsesNofixed(rawArgs, vmap, vrepM, null)));
    const defs = (
      (defVids === null)
        ? null
        : xaBeX64MirBuildDefs(defVids, 0n, vrepM, opstr, target, callP, null, null, 0n, 0n, null)
    );
    return xaAirRaMkMinst(opstr, uses, defs, clobbers, flags);
  }
}

/** Collect vreg ids defined by l.clo.self in a block so they are captured from r10 at function entry. */
function xaBeX64CollectCloSelfInsts(insts, i, n, vmap, acc) {
  if ((i >= n)) {
    return acc;
  } else {
    const ins = xaAirVInstAt(insts, i);
    const op = xaAirInstOp(ins);
    if ((al_eq(op, sym("l.clo.self")) || al_equal(op, "l.clo.self"))) {
      const dvids = xaAirRaBridgeDstVids(xaAirInstDsts(ins), vmap, null);
      return xaBeX64CollectCloSelfInsts(insts, al_wrap((i + 1n)), n, vmap, xaRevPrepend(dvids, acc));
    } else {
      return xaBeX64CollectCloSelfInsts(insts, al_wrap((i + 1n)), n, vmap, acc);
    }
  }
}

/** Scan all blocks for l.clo.self destinations so entry block parameters keep closure-self live. */
function xaBeX64CollectCloSelfBlks(blocks, i, n, vmap, acc) {
  if ((i >= n)) {
    return reverse(acc);
  } else {
    const blk = xaAirVBlkAt(blocks, i);
    const insts = xaAirBlkInsts(blk);
    const acc1 = xaBeX64CollectCloSelfInsts(insts, 0n, xaAirVNinsts(insts), vmap, acc);
    return xaBeX64CollectCloSelfBlks(blocks, al_wrap((i + 1n)), n, vmap, acc1);
  }
}

/** Convert a block's AIR instructions into a list of RA MIR instructions. */
function xaBeX64MirInstsLoop(insts, i, n, vmap, vrepM, target, allCallerClobs, acc) {
  if ((i >= n)) {
    return reverse(acc);
  } else {
    return xaBeX64MirInstsLoop(insts, al_wrap((i + 1n)), n, vmap, vrepM, target, allCallerClobs, cons(xaBeX64MirInst(xaAirVInstAt(insts, i), vmap, vrepM, target, allCallerClobs), acc));
  }
}

/** Lower a block's AIR instructions into reversed RA MIR order while OR-ing their safepoint/call/catch flag bitmask. */
function xaBeX64MirInstsRev(insts, i, n, vmap, vrepM, target, allCallerClobs, acc, fmask) {
  if ((i >= n)) {
    return cons(acc, fmask);
  } else {
    const mi = xaBeX64MirInst(xaAirVInstAt(insts, i), vmap, vrepM, target, allCallerClobs);
    return xaBeX64MirInstsRev(insts, al_wrap((i + 1n)), n, vmap, vrepM, target, allCallerClobs, cons(mi, acc), (fmask | xaAirRaMinstFlags(mi)));
  }
}

/**
 * Runtime error routines (rt_err_* and fatal/OOB diagnostics) that mark a calling block as an error path; only a
 * layout/spill-weight hint, so a wrong or missing name costs speed, never correctness.
 */
function xaBeX64NoreturnRtP(nm) {
  return (
    stringp(nm) &&
    (
      (al_bool((al_len(nm) > 7n)) && al_equal(al_sub(nm, 0n, 7n), "rt_err_")) ||
      (
        al_equal(nm, "rt_prim_oob") ||
        (
          al_equal(nm, "rt_prim_oob_val") ||
          (
            al_equal(nm, "rt_div_zero") ||
            (
              al_equal(nm, "rt_fatal_str") ||
              (
                al_equal(nm, "rt_gc_oom") ||
                (
                  al_equal(nm, "rt_sb_stack_err") ||
                  (al_equal(nm, "rt_b_error") || al_equal(nm, "rt_sandbox_fuel_err"))
                )
              )
            )
          )
        )
      )
    )
  );
}

/** True when an AIR block calls a never-returning runtime routine (so the RA lays it out and weighs it as cold). */
function xaBeX64BlkNoreturnCallP(insts, i, n) {
  if ((i >= n)) {
    return null;
  } else {
    const ins = xaAirVInstAt(insts, i);
    const op0 = xaAirInstOp(ins);
    const op = (stringp(op0) ? op0 : String(op0));
    if (((al_equal(op, "call.rt") || al_equal(op, "call") || al_equal(op, "call.u")) &&
      al_truthy(xaBeX64NoreturnRtP(xaAirVCalleeName(xaAirInstArgs(ins)))))) {
      return true;
    } else {
      return xaBeX64BlkNoreturnCallP(insts, al_wrap((i + 1n)), n);
    }
  }
}

/**
 * Lower every AIR block and terminator into RA MIR blocks, marking frame-retaining
 * tailcalls (tailcall.clo, variadic tailcall.rt) as safepoint calls and wiring abnormal catch edges.
 */
function xaBeX64MirBlocksLoop(blocks, i, n, bmap, bpvids, vmap, vrepM, abnEdgesM, target, allCallerClobs, cloSelfVids, blkAcc, spP, catchP) {
  if ((i >= n)) {
    return [xaAirListToVec(reverse(blkAcc)), spP, catchP];
  } else {
    const blk = xaAirVBlkAt(blocks, i);
    const bname = xaAirBlkName(blk);
    const battrs = xaAirBlkAttrs(blk);
    const insts = xaAirBlkInsts(blk);
    const ni = xaAirVNinsts(insts);
    const coldP = al_or(
      (pairp(battrs) ? xaAirVHasAttrP(battrs, "cold") : null),
      () => ((i > 0n) ? xaBeX64BlkNoreturnCallP(insts, 0n, ni) : null)
    );
    const handlerP = (pairp(battrs) ? xaAirVHasAttrP(battrs, "handler") : null);
    const params0 = al_vec_ref(bpvids, i);
    const params = (((i === 0n) && pairp(cloSelfVids)) ? xaAppendFast(params0, cloSelfVids) : params0);
    const miRes = xaBeX64MirInstsRev(insts, 0n, ni, vmap, vrepM, target, allCallerClobs, null, 0n);
    const minstsRev = head(miRes);
    const bodyFmask = tail(miRes);
    const tm = xaAirBlkTerm(blk);
    const tmOp0 = xaAirTermOp(tm);
    const tmOp = (stringp(tmOp0) ? tmOp0 : String(tmOp0));
    const tmArgs = xaAirTermArgs(tm);
    const tcallP = xaAirVTailcallOpP(tmOp);
    const cloTcallP = al_equal(tmOp, "tailcall.clo");
    const retP = al_equal(tmOp, "ret");
    const cretP = al_equal(tmOp, "h.catch-ret");
    const userTrapP = (
      al_equal(tmOp, "trap") &&
      (pairp(tmArgs) && al_equal(String(xaAirVOpArg1(head(tmArgs))), "user"))
    );
    const varTrtP = (
      al_equal(tmOp, "tailcall.rt")
        ? (pairp(tmArgs) ? xaBeX64RtVariadicP(xaAirVCalleeName(tmArgs)) : null)
        : null
    );
    const tmFixedCallP = (
      al_truthy((al_truthy(retP) ? retP : tcallP))
        ? (al_bool((!al_truthy(cloTcallP))) && al_bool((!al_truthy(varTrtP))))
        : null
    );
    const tmUses = (al_truthy(tmFixedCallP) ? (() => {
      const tmUcfg = xaBeX64MirMkUseCfg(tmOp, tmArgs, target, true, retP);
      return xaBeX64MirAddUsesRaw(tmArgs, 0n, vmap, vrepM, tmUcfg, 0n, 0n, null, null);
    })() : ((vrepM === null) ? xaBeX64MirAddUsesNofixedInt(tmArgs, vmap, null) : xaBeX64MirAddUsesNofixed(tmArgs, vmap, vrepM, null)));
    const retainingCallP = (al_truthy(cloTcallP) ? cloTcallP : varTrtP);
    const tmFlags = ((al_truthy(retainingCallP) ? 2n : 0n) | ((al_truthy(retainingCallP) || al_truthy(cretP) || al_truthy(userTrapP)) ? 1n : 0n));
    const tmMinst = xaAirRaMkMinst(tmOp, tmUses, null, null, tmFlags);
    const minsts = reverse(cons(tmMinst, minstsRev));
    const allFmask = (bodyFmask | tmFlags);
    const hcaseRefs = xaAirRaBridgeHcaseRefsInsts(insts, 0n, ni, bmap, bpvids, vmap, null, null);
    const trefs = xaAirRaBridgeBlkRefsLoop(tmArgs, bmap, bpvids, vmap, null, null);
    const abnSuccs = abnEdgesM.get(i);
    const succs = xaAirRaIsetFromList(xaAppendFast(abnSuccs, xaAppendFast(head(hcaseRefs), head(trefs))));
    const ecs = xaAppendFast(tail(hcaseRefs), tail(trefs));
    const blkCatch = (al_truthy(handlerP) ? handlerP : ((!((allFmask & 192n) === 0n)) ? true : cretP));
    const blkSp = (al_truthy(blkCatch) ? blkCatch : al_bool((!((allFmask & 1n) === 0n))));
    const mblk = xaAirRaMkMblkH(i, bname, coldP, handlerP, params, minsts, succs, ecs);
    return xaBeX64MirBlocksLoop(blocks, al_wrap((i + 1n)), n, bmap, bpvids, vmap, vrepM, abnEdgesM, target, allCallerClobs, cloSelfVids, cons(mblk, blkAcc), (al_truthy(spP) ? spP : blkSp), (al_truthy(catchP) ? catchP : blkCatch));
  }
}

/**
 * Build the x86-64 MIR function, vreg/block maps, representation map, and closure-self
 * vreg list needed to drive register allocation.
 */
function xaBeX64BuildMir(airFn, target) {
  const blocks = xaAirFnBlocks(airFn);
  const nblks = xaAirVNblks(blocks);
  const valtbl = xaAirFnValtbl(airFn);
  const vars = xaAirVOrderedVars(airFn);
  const vr = xaAirRaBridgeVregsLoop(vars, valtbl, 0n, new Map(), new Map(), null);
  const vmap = nth(0n, vr);
  const vrepM = nth(1n, vr);
  const vregs = nth(2n, vr);
  const bmap = xaAirRaBridgeBlkMapLoop(blocks, 0n, nblks, new Map());
  const bpvids = xaAirRaBridgeBlkParamVidsLoop(blocks, 0n, nblks, vmap, null);
  const cloSelfVids = xaBeX64CollectCloSelfBlks(blocks, 0n, nblks, vmap, null);
  const allCallerClobs = xaAirRaTgtAllCaller(target);
  const abnEdgesM = (
    ((nblks === 0n) || (!(al_truthy(xaAirRaBlocksHaveHandlerP(blocks, 0n, nblks)))))
      ? new Map()
      : xaAirRaBridgeCatchWl(
        xaAirRaQPush(0n, cons(null, null)),
        mapPut(new Map(), 0n, true),
        blocks,
        bmap,
        mapPut(new Map(), 0n, null),
        new Map()
      )
  );
  const mirVrepM = (al_truthy(xaBeX64VregsHasFpP(vregs, 0n, al_len(vregs))) ? vrepM : null);
  const bres = xaBeX64MirBlocksLoop(blocks, 0n, nblks, bmap, bpvids, vmap, mirVrepM, abnEdgesM, target, allCallerClobs, cloSelfVids, null, null, null);
  return [
    xaAirRaMkMfn(
      xaAirFnName(airFn),
      vregs,
      nth(0n, bres),
      nth(1n, bres),
      nth(2n, bres),
      xaAirFnAttrs(airFn)
    ),
    vmap,
    vrepM,
    bmap,
    cloSelfVids
  ];
}

/**
 * Emit prologue + entry parameter setup
 * Push `cnt` tagged-nil (7) qwords in a counted prologue to zero-initialize GC spill/staging slots.
 */
function xaBeX64PushNilSlots(cnt, st) {
  if ((cnt <= 0n)) {
    return st;
  } else {
    return xaBeX64PushNilSlots(al_wrap((cnt - 1n)), xaBeX64Emit([20n, 7n], st));
  }
}

/** Push callee-saved root GPRs directly into the counted GC frame area so GC scans and updates them. */
function xaBeX64PushRoots(regs, st) {
  if ((regs === null)) {
    return st;
  } else {
    return xaBeX64PushRoots(tail(regs), xaBeX64Emit([18n, xaBeX64GprId(head(regs))], st));
  }
}

/** Save callee-saved GPRs to their raw rbp-relative slots in uncounted (non-GC) frames. */
function xaBeX64SaveRawRoots(pairs, st) {
  if ((pairs === null)) {
    return st;
  } else {
    const p = head(pairs);
    const rid = xaBeX64GprId(head(p));
    const off = tail(p);
    return xaBeX64SaveRawRoots(tail(pairs), xaBeX64Emit([3n, 5n, off, rid], st));
  }
}

/** Reload callee-saved root GPRs from the counted GC slots [rbp - 16 - 8*idx] during epilogue or catch entry. */
function xaBeX64RestoreRootsCounted(regs, idx, st) {
  if ((regs === null)) {
    return st;
  } else {
    const rid = xaBeX64GprId(head(regs));
    const off = xaBeX64GcSlotOff(idx);
    return xaBeX64RestoreRootsCounted(tail(regs), al_wrap((idx + 1n)), xaBeX64Emit([2n, rid, 5n, off], st));
  }
}

/** Reload callee-saved GPRs from their raw rbp-relative save slots in uncounted epilogues. */
function xaBeX64RestoreRootsRaw(pairs, st) {
  if ((pairs === null)) {
    return st;
  } else {
    const p = head(pairs);
    const rid = xaBeX64GprId(head(p));
    const off = tail(p);
    return xaBeX64RestoreRootsRaw(tail(pairs), xaBeX64Emit([2n, rid, 5n, off], st));
  }
}

/** When (prof-fid N) is set, increment call counter xpc_N_c and record entry RDTSC into the frame. */
function xaBeX64EmitProfEntry(fr, st) {
  const fid = xaBeX64FrProfFid(fr);
  if ((fid === null)) {
    return st;
  } else {
    const clbl = ("xpc_" + String(fid) + "_c");
    const poff = xaBeX64FrProfOff(fr);
    const __th_1 = st;
    const __th_2 = xaBeX64Emit([16n, 11n, clbl], __th_1);
    const __th_3 = xaBeX64Emit([11n, 11n, 1n], __th_2);
    const __th_4 = xaBeX64Emit([17n, clbl, 11n], __th_3);
    const __th_5 = xaBeX64Emit([18n, 2n], __th_4);
    const __th_6 = xaBeX64Emit([18n, 0n], __th_5);
    const __th_7 = xaBeX64Emit([68n], __th_6);
    const __th_8 = xaBeX64Emit([34n, 2n, 32n], __th_7);
    const __th_9 = xaBeX64Emit([25n, 0n, 2n], __th_8);
    const __th_10 = xaBeX64Emit([3n, 5n, poff, 0n], __th_9);
    const __th_11 = xaBeX64Emit([19n, 0n], __th_10);
    return xaBeX64Emit([19n, 2n], __th_11);
  }
}

/** When (prof-fid N) is set, add elapsed RDTSC cycles since entry into accumulator xpc_N_t. */
function xaBeX64EmitProfExit(fr, st) {
  const fid = xaBeX64FrProfFid(fr);
  if ((fid === null)) {
    return st;
  } else {
    const tlbl = ("xpc_" + String(fid) + "_t");
    const poff = xaBeX64FrProfOff(fr);
    const __th_1 = st;
    const __th_2 = xaBeX64Emit([18n, 2n], __th_1);
    const __th_3 = xaBeX64Emit([18n, 0n], __th_2);
    const __th_4 = xaBeX64Emit([68n], __th_3);
    const __th_5 = xaBeX64Emit([34n, 2n, 32n], __th_4);
    const __th_6 = xaBeX64Emit([25n, 0n, 2n], __th_5);
    const __th_7 = xaBeX64Emit([2n, 11n, 5n, poff], __th_6);
    const __th_8 = xaBeX64Emit([24n, 0n, 11n], __th_7);
    const __th_9 = xaBeX64Emit([16n, 11n, tlbl], __th_8);
    const __th_10 = xaBeX64Emit([23n, 11n, 0n], __th_9);
    const __th_11 = xaBeX64Emit([17n, tlbl, 11n], __th_10);
    const __th_12 = xaBeX64Emit([19n, 0n], __th_11);
    return xaBeX64Emit([19n, 2n], __th_12);
  }
}

/** Flatten string/symbol/list entry alias specifications into a list of assembly label names. */
function xaBeX64CollectEntryNames(xs, acc) {
  if ((xs === null)) {
    return acc;
  } else {
    const x = head(xs);
    if (stringp(x)) {
      return xaBeX64CollectEntryNames(tail(xs), cons(x, acc));
    } else if (symbolp(x)) {
      return xaBeX64CollectEntryNames(tail(xs), cons(symbolToString(x), acc));
    } else if (pairp(x)) {
      if (al_truthy(xaAirProperListP(x))) {
        return xaBeX64CollectEntryNames(xaAppendFast(x, tail(xs)), acc);
      } else {
        return xaBeX64CollectEntryNames(tail(xs), acc);
      }
    } else {
      return xaBeX64CollectEntryNames(tail(xs), acc);
    }
  }
}

/** Extract additional public entry labels declared via (entry ...) function attributes. */
function xaBeX64FnEntryAliases(attrs, acc) {
  if ((attrs === null)) {
    return reverse(acc);
  } else {
    const it = head(attrs);
    if ((pairp(it) && al_equal(String(head(it)), "entry") && pairp(tail(it)))) {
      return xaBeX64FnEntryAliases(tail(attrs), xaBeX64CollectEntryNames(tail(it), acc));
    } else {
      return xaBeX64FnEntryAliases(tail(attrs), acc);
    }
  }
}

/** Emit label definitions for all extra function entry aliases at the function's start address. */
function xaBeX64EmitEntryAliases(aliases, st) {
  if ((aliases === null)) {
    return st;
  } else {
    return xaBeX64EmitEntryAliases(tail(aliases), xaBeX64Emit([0n, head(aliases)], st));
  }
}

/**
 * Emit the sandbox fuel tick: decrement the gs:[328] budget through r11 and `jl rt_sandbox_fuel_err` once it goes
 * negative (direct jump: only valid where rsp == 8 mod 16, i.e. a function entry or a frameless body).
 */
function xaBeX64EmitSbFuel(st) {
  const __th_1 = st;
  const __th_2 = xaBeX64Emit([70n, 11n, 328n], __th_1);
  const __th_3 = xaBeX64Emit([12n, 11n, 1n], __th_2);
  const __th_4 = xaBeX64Emit([71n, 328n, 11n], __th_3);
  return xaBeX64Emit([5n, "l", "rt_sandbox_fuel_err"], __th_4);
}

/**
 * Loop-header sandbox fuel tick: frameless functions keep rsp == 8 (mod 16) so the direct `jl` matches the callee
 * ABI; framed bodies sit at rsp == 0 (mod 16), so branch to a cold stub that CALLs rt_sandbox_fuel_err instead.
 */
function xaBeX64EmitSbFuelLoop(framelessP, st) {
  if (al_truthy(framelessP)) {
    return xaBeX64EmitSbFuel(st);
  } else {
    const lr = xaBeX64NewLbl(".Lsbf_", st);
    const lsbf = head(lr);
    const __th_1 = tail(lr);
    const __th_2 = xaBeX64Emit([70n, 11n, 328n], __th_1);
    const __th_3 = xaBeX64Emit([12n, 11n, 1n], __th_2);
    const __th_4 = xaBeX64Emit([71n, 328n, 11n], __th_3);
    const __th_5 = xaBeX64Emit([5n, "l", lsbf], __th_4);
    const __th_6 = xaBeX64EmitCold([0n, lsbf], __th_5);
    const __th_7 = xaBeX64EmitCold([9n, "rt_sandbox_fuel_err"], __th_6);
    return xaBeX64EmitCold([75n], __th_7);
  }
}

/**
 * Emit the function entry label(s), gs:[504] stack overflow guard (unless noguard), the sandbox frame-size cap and
 * fuel tick (sandbox JIT units), counted/uncounted/frameless frame setup, callee-root saves, and optional profiler hook.
 */
function xaBeX64EmitPrologueOpts(fnLbl, aliases, noguardP, fr, st) {
  const countedP = xaBeX64FrCountedP(fr);
  const framelessP = xaBeX64FrFramelessP(fr);
  const nTot = xaBeX64FrNTot(fr);
  const savedRoots = xaBeX64FrSavedRoots(fr);
  const kRoots = xaListLen(savedRoots);
  const rawSub = xaBeX64FrRawSub(fr);
  const sbP = ((!al_truthy(noguardP)) ? xaCmodSandboxP(nth(2n, st)) : null);
  const _sbFchk = (
    (al_truthy(sbP) && (xaBeX64FrTotBytes(fr) > 32768n))
      ? (() => { throw new Error("Sandbox frame size limit exceeded"); })()
      : true
  );
  const st0 = xaBeX64EmitEntryAliases(aliases, xaBeX64Emit([0n, fnLbl], st));
  const st1a = (
    al_truthy(noguardP)
      ? st0
      : (() => {
        const __th_1 = st0;
        const __th_2 = xaBeX64Emit([70n, 11n, 504n], __th_1);
        const __th_3 = xaBeX64Emit([22n, 4n, 11n], __th_2);
        return xaBeX64Emit([5n, "be", "rt_sb_stack_err"], __th_3);
      })()
  );
  const st1 = (al_truthy(sbP) ? xaBeX64EmitSbFuel(st1a) : st1a);
  if (al_truthy(framelessP)) {
    return st1;
  } else if (al_truthy(countedP)) {
    const st2 = (() => {
      const __th_1 = st1;
      const __th_2 = xaBeX64Emit([18n, 5n], __th_1);
      const __th_3 = xaBeX64Emit([1n, 5n, 4n], __th_2);
      return xaBeX64Emit([20n, nTot], __th_3);
    })();
    const st3 = xaBeX64PushRoots(savedRoots, st2);
    const st4 = xaBeX64PushNilSlots(al_wrap((nTot - kRoots)), st3);
    const st5 = ((rawSub > 0n) ? xaBeX64Emit([12n, 4n, rawSub], st4) : st4);
    return xaBeX64EmitProfEntry(fr, st5);
  } else {
    const st2 = (() => {
      const __th_1 = st1;
      const __th_2 = xaBeX64Emit([18n, 5n], __th_1);
      const __th_3 = xaBeX64Emit([1n, 5n, 4n], __th_2);
      return xaBeX64Emit([20n, 0n], __th_3);
    })();
    const __th_1 = ((rawSub > 0n) ? xaBeX64Emit([12n, 4n, rawSub], st2) : st2);
    const __th_2 = xaBeX64SaveRawRoots(xaBeX64FrSavedRawOffs(fr), __th_1);
    return xaBeX64EmitProfEntry(fr, __th_2);
  }
}

/** Emit the standard guarded prologue with no extra entry aliases. */
function xaBeX64EmitPrologue(fnLbl, fr, st) {
  return xaBeX64EmitPrologueOpts(fnLbl, null, null, fr, st);
}

/** Restore callee-saved roots and tear down the rbp/rsp stack frame (no-op for frameless leaves). */
function xaBeX64EmitEpilogue(fr, st) {
  if (al_truthy(xaBeX64FrFramelessP(fr))) {
    return st;
  } else if (al_truthy(xaBeX64FrCountedP(fr))) {
    const __th_1 = st;
    const __th_2 = xaBeX64RestoreRootsCounted(xaBeX64FrSavedRoots(fr), 0n, __th_1);
    const __th_3 = xaBeX64Emit([1n, 4n, 5n], __th_2);
    return xaBeX64Emit([19n, 5n], __th_3);
  } else {
    const __th_1 = st;
    const __th_2 = xaBeX64RestoreRootsRaw(xaBeX64FrSavedRawOffs(fr), __th_1);
    const __th_3 = xaBeX64Emit([1n, 4n, 5n], __th_2);
    return xaBeX64Emit([19n, 5n], __th_3);
  }
}

/** Build a fast lookup set of vreg ids whose RA live interval has a valid start position. */
function xaBeX64LiveVidsMap(ivs, m) {
  if ((ivs === null)) {
    return m;
  } else {
    const iv = head(ivs);
    const s = xaAirRaIvStart(iv);
    return xaBeX64LiveVidsMap(tail(ivs), ((s >= 0n) ? mapPut(m, xaAirRaIvVid(iv), true) : m));
  }
}

/** Bounds-check an overflow argument slot against the 1024-qword gs:[512..] thread-context buffer. */
function xaBeX64ExtraArgSlotOkP(eidx, rk) {
  const nq = (al_eq(rk, sym("simd")) ? 2n : 1n);
  return al_bool((al_wrap((eidx + nq)) <= 1024n));
}

/**
 * Split incoming parameters into SysV register parcopy pairs (6 GPR, 8 XMM) and gs:[512..]
 * overflow loads, skipping dead parameters.
 */
function xaBeX64EntryParamSplit(params, gidx, fidx, eidx, locMap, vmap, liveM, target, regPairs, extras) {
  if ((params === null)) {
    if ((eidx > 1024n)) {
      throw new Error(("x64 entry extra-args overflow: max 1024 qwords, got " + String(eidx)));
    } else {
      return [reverse(regPairs), reverse(extras)];
    }
  } else {
    const p = head(params);
    const pname = xaAirVParamName(p);
    const pty = xaAirVParamType(p);
    const rk = xaAirRaRepKind(xaAirRaNormRep(pty));
    const fpOrSimd = (al_eq(rk, sym("fp")) || al_eq(rk, sym("simd")));
    const simdP = al_eq(rk, sym("simd"));
    const vid0 = vmap.get(pname);
    const vid = ((vid0 === null) ? -1n : vid0);
    const liveP = (al_bool((vid >= 0n)) && al_bool(liveM.has(vid)));
    const locRaw = ((!al_truthy(liveP)) ? null : locMap.get(vid));
    const loc = (
      ((!(locRaw === null)) && al_truthy(simdP) && al_truthy(xaAirRaRawSlotP(locRaw)))
        ? [sym("simd-slot"), nth(1n, locRaw)]
        : locRaw
    );
    const targs = xaAirRaTgtArgs(target);
    const tfp = xaAirRaTgtFp(target);
    if (al_truthy(fpOrSimd)) {
      if ((fidx < 8n)) {
        return xaBeX64EntryParamSplit(tail(params), gidx, al_wrap((fidx + 1n)), eidx, locMap, vmap, liveM, target, ((loc === null) ? regPairs : cons(cons(loc, nth(fidx, tfp)), regPairs)), extras);
      } else {
        const nextEidx = al_wrap((eidx + (al_truthy(simdP) ? 2n : 1n)));
        if ((!(al_truthy(xaBeX64ExtraArgSlotOkP(eidx, rk))))) {
          throw new Error(("x64 entry extra-args overflow at slot " + String(eidx)));
        } else {
          return xaBeX64EntryParamSplit(tail(params), gidx, al_wrap((fidx + 1n)), nextEidx, locMap, vmap, liveM, target, regPairs, ((loc === null) ? extras : cons([eidx, rk, loc], extras)));
        }
      }
    } else if ((gidx < 6n)) {
      return xaBeX64EntryParamSplit(tail(params), al_wrap((gidx + 1n)), fidx, eidx, locMap, vmap, liveM, target, ((loc === null) ? regPairs : cons(cons(loc, nth(gidx, targs)), regPairs)), extras);
    } else {
      if ((!(al_truthy(xaBeX64ExtraArgSlotOkP(eidx, sym("gpr")))))) {
        throw new Error(("x64 entry extra-args overflow at slot " + String(eidx)));
      } else {
        return xaBeX64EntryParamSplit(tail(params), al_wrap((gidx + 1n)), fidx, al_wrap((eidx + 1n)), locMap, vmap, liveM, target, regPairs, ((loc === null) ? extras : cons([eidx, rk, loc], extras)));
      }
    }
  }
}

/** Load overflow parameters (>6 GPR / >8 XMM) from gs:[512..] and clear gs:[200] extra-argc. */
function xaBeX64LoadExtraParams(extras, fr, st) {
  if ((extras === null)) {
    return st;
  } else {
    const __th_1 = st;
    const __th_2 = xaBeX64LoadExtraParamsLoop(extras, fr, __th_1);
    return xaBeX64Emit([150n, 200n, 0n], __th_2);
  }
}

/** Emit per-slot loads from the thread-context extra-args buffer into allocated GPR/XMM/stack locations. */
function xaBeX64LoadExtraParamsLoop(extras, fr, st) {
  if ((extras === null)) {
    return st;
  } else {
    const it = head(extras);
    const eidx = nth(0n, it);
    const rk = nth(1n, it);
    const _chk = (
      al_truthy(xaBeX64ExtraArgSlotOkP(eidx, rk))
        ? null
        : (() => { throw new Error(("x64 callee extra-args overflow at slot " + String(eidx))); })()
    );
    const xloc = xaBeX64ResolveLocTyped(nth(2n, it), al_eq(rk, sym("simd")), fr);
    const off = al_wrap((512n + al_wrap((8n * eidx))));
    const st1 = (al_eq(rk, sym("simd")) ? (
      al_eq(head(xloc), sym("xmm"))
        ? (() => {
          const __th_1 = st;
          const __th_2 = xaBeX64Emit([70n, 11n, 0n], __th_1);
          return xaBeX64Emit([97n, tail(xloc), 11n, off], __th_2);
        })()
        : (() => {
          const tx = xaBeX64PickXmmTemp(null);
          const tmp0 = xaBeX64FrTmp0(fr);
          const __th_1 = st;
          const __th_2 = xaBeX64Emit([98n, 5n, tmp0, tx], __th_1);
          const __th_3 = xaBeX64Emit([70n, 11n, 0n], __th_2);
          const __th_4 = xaBeX64Emit([97n, tx, 11n, off], __th_3);
          const __th_5 = xaBeX64StoreXmm(xloc, tx, fr, __th_4);
          return xaBeX64Emit([97n, tx, 5n, tmp0], __th_5);
        })()
    ) : (al_eq(rk, sym("fp")) ? (
      al_eq(head(xloc), sym("xmm"))
        ? (() => {
          const __th_1 = st;
          const __th_2 = xaBeX64Emit([70n, 11n, off], __th_1);
          return xaBeX64Emit([79n, tail(xloc), 11n], __th_2);
        })()
        : (() => {
          const __th_1 = st;
          const __th_2 = xaBeX64Emit([70n, 11n, off], __th_1);
          return xaBeX64StoreGpr(xloc, 11n, __th_2);
        })()
    ) : (al_eq(head(xloc), sym("gpr")) ? xaBeX64Emit([70n, tail(xloc), off], st) : (() => {
      const __th_1 = st;
      const __th_2 = xaBeX64Emit([70n, 11n, off], __th_1);
      return xaBeX64StoreGpr(xloc, 11n, __th_2);
    })())));
    return xaBeX64LoadExtraParamsLoop(tail(extras), fr, st1);
  }
}

/** Build entry parallel-copy pairs capturing closure-self from r10 for live l.clo.self vregs. */
function xaBeX64CloSelfPairs(vids, locMap, liveM, acc) {
  if ((vids === null)) {
    return reverse(acc);
  } else {
    const vid = head(vids);
    const liveP = al_bool(liveM.has(vid));
    const loc = (al_truthy(liveP) ? locMap.get(vid) : null);
    return xaBeX64CloSelfPairs(tail(vids), locMap, liveM, ((loc === null) ? acc : cons(cons(loc, "r10"), acc)));
  }
}

/** Resolve and emit cycle-free entry parameter and r10 closure-self copies plus overflow arg loads. */
function xaBeX64EmitEntryParams(airFn, raRes, locMap, vmap, fr, target, cloSelfVids, st) {
  const params = xaAirFnParams(airFn);
  const liveM = xaBeX64FrLiveM(fr);
  const sp = xaBeX64EntryParamSplit(params, 0n, 0n, 0n, locMap, vmap, liveM, target, null, null);
  const cloPairs = xaBeX64CloSelfPairs(cloSelfVids, locMap, liveM, null);
  const regPairs = xaAppendFast(nth(0n, sp), cloPairs);
  const extras = nth(1n, sp);
  const movs = ((regPairs === null) ? null : xaAirRaResolveParcopy(regPairs, "r11"));
  if ((pairp(movs) && al_eq(head(movs), sym("err")))) {
    throw new Error(("Entry parcopy error: " + nth(1n, movs)));
  } else {
    const st1 = xaBeX64EmitParcopyMovs(movs, fr, st);
    return xaBeX64LoadExtraParams(extras, fr, st1);
  }
}

/** Map immediate multipliers 3, 5, and 9 to LEA SIB scale shifts (1, 2, 3) for single-cycle multiply. */
function xaBeX64MulLeaSc(imm) {
  if ((imm === 3n)) {
    return 1n;
  } else if ((imm === 5n)) {
    return 2n;
  } else if ((imm === 9n)) {
    return 3n;
  } else {
    return 0n;
  }
}

/** Count trailing zero bits of a positive integer to compute log2 for power-of-two shift lowering, or -1 if non-power-of-two. */
function xaBeX64Pow2ShiftLoop(n, sh) {
  if ((n === 1n)) {
    return sh;
  } else if (((n & 1n) === 1n)) {
    return -1n;
  } else {
    return xaBeX64Pow2ShiftLoop((n >> 1n), al_wrap((sh + 1n)));
  }
}

/** Return log2(imm) when `imm >= 2` is an exact power of two for shift strength reduction, or -1 otherwise. */
function xaBeX64Pow2Shift(imm) {
  if (((imm >= 2n) && ((imm & al_wrap((imm - 1n))) === 0n))) {
    return xaBeX64Pow2ShiftLoop(imm, 0n);
  } else {
    return -1n;
  }
}

/** Return true if an AIR type string is a 64-bit GPR-wide value (`i64`, `val`, or `ptr`). */
function xaBeX64W64P(dty) {
  return (al_equal(dty, "i64") || (al_equal(dty, "val") || al_equal(dty, "ptr")));
}

/** Helper for 2-operand ALU on GPRs (handles any combination of reg/mem/imm) */
function xaBeX64EmitAluGpr(rrOp, riOp, dstXloc, opA0, opB0, dty, locMap, vmap, fr, dataMap, st) {
  const commP = (
    al_bool((rrOp === 23n)) ||
    (
      al_bool((rrOp === 37n)) ||
      (al_bool((rrOp === 26n)) || (al_bool((rrOp === 25n)) || al_bool((rrOp === 27n))))
    )
  );
  const swapAb = (
    al_truthy(commP)
      ? (al_eq(xaAirVOpTag(opA0), sym("imm-i")) && al_bool((!(al_eq(xaAirVOpTag(opB0), sym("imm-i"))))))
      : null
  );
  const opA = (al_truthy(swapAb) ? opB0 : opA0);
  const opB = (al_truthy(swapAb) ? opA0 : opB0);
  const aVarP = al_eq(xaAirVOpTag(opA), sym("var"));
  const bVarP = al_eq(xaAirVOpTag(opB), sym("var"));
  const aXloc = (al_truthy(aVarP) ? xaBeX64VregLoc(xaAirVOpArg1(opA), locMap, vmap, fr) : null);
  const bXloc = (al_truthy(bVarP) ? xaBeX64VregLoc(xaAirVOpArg1(opB), locMap, vmap, fr) : null);
  const dg = xaBeX64OpGprId(dstXloc);
  const ag = (al_truthy(aVarP) ? xaBeX64OpGprId(aXloc) : -1n);
  const bg = (al_truthy(bVarP) ? xaBeX64OpGprId(bXloc) : -1n);
  const bImmOk = (
    (!(riOp === null))
      ? (al_eq(xaAirVOpTag(opB), sym("imm-i")) ? xaBeX64I32Fits(xaAirVOpArg1(opB)) : null)
      : null
  );
  if (((rrOp === 24n) &&
    al_eq(xaAirVOpTag(opA), sym("imm-i")) &&
    al_equal(xaAirVOpArg1(opA), 0n) &&
    al_truthy(bVarP))) {
    const rD = ((dg >= 0n) ? dg : 11n);
    const __th_1 = st;
    const __th_2 = xaBeX64LoadOpGpr(opB, rD, locMap, vmap, fr, null, dataMap, __th_1);
    const __th_3 = xaBeX64Emit([61n, rD], __th_2);
    const __th_4 = xaBeX64WrapRegWidth(rD, dty, true, __th_3);
    return xaBeX64StoreGpr(dstXloc, rD, __th_4);
  } else if (al_truthy(bImmOk)) {
    const rD = ((dg >= 0n) ? dg : 11n);
    const imm = xaAirVOpArg1(opB);
    const w64P = xaBeX64W64P(dty);
    const mulSc = (((riOp === 77n) && (ag >= 0n) && (!((ag & 7n) === 4n))) ? xaBeX64MulLeaSc(imm) : 0n);
    const mulSh = ((riOp === 77n) ? xaBeX64Pow2Shift(imm) : -1n);
    const st1 = ((al_truthy(w64P) &&
      (imm === 0n) &&
      ((riOp === 11n) || (riOp === 12n) || (riOp === 32n) || (riOp === 33n))) ? xaBeX64LoadOpGpr(opA, rD, locMap, vmap, fr, null, dataMap, st) : ((al_truthy(w64P) && (((riOp === 31n) && (imm === -1n)) || ((riOp === 77n) && (imm === 1n)))) ? xaBeX64LoadOpGpr(opA, rD, locMap, vmap, fr, null, dataMap, st) : (((imm === 0n) && ((riOp === 77n) || (riOp === 31n))) ? xaBeX64Emit([4n, rD, 0n], st) : (((riOp === 77n) && (imm === 2n) && (ag >= 0n) && (!(rD === ag)) && (!((ag & 7n) === 4n))) ? xaBeX64Emit([148n, rD, ag, ag, 0n, 0n], st) : (((riOp === 77n) && (mulSh > 0n) && (mulSh < 64n)) ? (() => {
      const __th_1 = st;
      const __th_2 = xaBeX64LoadOpGpr(opA, rD, locMap, vmap, fr, null, dataMap, __th_1);
      return xaBeX64Emit([34n, rD, mulSh], __th_2);
    })() : ((mulSc > 0n) ? xaBeX64Emit([148n, rD, ag, ag, mulSc, 0n], st) : (((riOp === 11n) && (ag >= 0n) && (!(rD === ag))) ? xaBeX64Emit([14n, rD, ag, imm], st) : (((riOp === 12n) && (ag >= 0n) && (!(rD === ag)) && al_truthy(xaBeX64I32Fits((0n - imm)))) ? xaBeX64Emit([14n, rD, ag, (0n - imm)], st) : (() => {
      const __th_1 = st;
      const __th_2 = xaBeX64LoadOpGpr(opA, rD, locMap, vmap, fr, null, dataMap, __th_1);
      return xaBeX64Emit(((riOp === 77n) ? [77n, rD, rD, imm] : [riOp, rD, imm]), __th_2);
    })()))))))));
    const __th_1 = st1;
    const __th_2 = xaBeX64WrapRegWidth(rD, dty, true, __th_1);
    return xaBeX64StoreGpr(dstXloc, rD, __th_2);
  } else if ((dg >= 0n)) {
    const addSwap = al_bool(((bg & 7n) === 4n));
    const addBase = (al_truthy(addSwap) ? bg : ag);
    const addIdx = (al_truthy(addSwap) ? ag : bg);
    const canLea3 = (
      al_bool((rrOp === 23n)) &&
      (
        al_bool((ag >= 0n)) &&
        (al_bool((bg >= 0n)) && (al_bool((!(dg === ag))) && al_bool((!((addIdx & 7n) === 4n)))))
      )
    );
    if (al_truthy(canLea3)) {
      const __th_1 = st;
      const __th_2 = xaBeX64Emit([148n, dg, addBase, addIdx, 0n, 0n], __th_1);
      return xaBeX64WrapRegWidth(dg, dty, true, __th_2);
    } else if ((al_truthy(commP) && (bg === dg) && (!(ag === dg)))) {
      const st1 = ((ag >= 0n) ? st : xaBeX64LoadOpGpr(opA, 11n, locMap, vmap, fr, null, dataMap, st));
      const __th_1 = st1;
      const __th_2 = xaBeX64Emit([rrOp, dg, ((ag >= 0n) ? ag : 11n)], __th_1);
      return xaBeX64WrapRegWidth(dg, dty, true, __th_2);
    } else if (((bg === dg) && (!(al_equal(aXloc, bXloc))))) {
      const __th_1 = st;
      const __th_2 = xaBeX64Emit([1n, 11n, bg], __th_1);
      const __th_3 = xaBeX64LoadOpGpr(opA, dg, locMap, vmap, fr, null, dataMap, __th_2);
      const __th_4 = xaBeX64Emit([rrOp, dg, 11n], __th_3);
      return xaBeX64WrapRegWidth(dg, dty, true, __th_4);
    } else {
      const st1 = xaBeX64LoadOpGpr(opA, dg, locMap, vmap, fr, null, dataMap, st);
      if ((bg >= 0n)) {
        const __th_1 = st1;
        const __th_2 = xaBeX64Emit([rrOp, dg, bg], __th_1);
        return xaBeX64WrapRegWidth(dg, dty, true, __th_2);
      } else {
        const __th_1 = st1;
        const __th_2 = xaBeX64LoadOpGpr(opB, 11n, locMap, vmap, fr, null, dataMap, __th_1);
        const __th_3 = xaBeX64Emit([rrOp, dg, 11n], __th_2);
        return xaBeX64WrapRegWidth(dg, dty, true, __th_3);
      }
    }
  } else if ((bg >= 0n)) {
    const addSwap = al_bool(((bg & 7n) === 4n));
    const addBase = (al_truthy(addSwap) ? bg : ag);
    const addIdx = (al_truthy(addSwap) ? ag : bg);
    const canLea3 = (al_bool((rrOp === 23n)) && (al_bool((ag >= 0n)) && al_bool((!((addIdx & 7n) === 4n)))));
    const st1 = (
      al_truthy(canLea3)
        ? xaBeX64Emit([148n, 11n, addBase, addIdx, 0n, 0n], st)
        : (() => {
          const __th_1 = st;
          const __th_2 = xaBeX64LoadOpGpr(opA, 11n, locMap, vmap, fr, null, dataMap, __th_1);
          return xaBeX64Emit([rrOp, 11n, bg], __th_2);
        })()
    );
    const __th_1 = st1;
    const __th_2 = xaBeX64WrapRegWidth(11n, dty, true, __th_1);
    return xaBeX64StoreGpr(dstXloc, 11n, __th_2);
  } else {
    const t0 = xaBeX64PickGprTemp(((ag >= 0n) ? [ag] : null));
    const tmp0 = xaBeX64FrTmp0(fr);
    const __th_1 = st;
    const __th_2 = xaBeX64Emit([3n, 5n, tmp0, t0], __th_1);
    const __th_3 = xaBeX64LoadOpGpr(opA, t0, locMap, vmap, fr, null, dataMap, __th_2);
    const __th_4 = xaBeX64LoadOpGpr(opB, 11n, locMap, vmap, fr, null, dataMap, __th_3);
    const __th_5 = xaBeX64Emit([rrOp, t0, 11n], __th_4);
    const __th_6 = xaBeX64WrapRegWidth(t0, dty, true, __th_5);
    const __th_7 = xaBeX64StoreGpr(dstXloc, t0, __th_6);
    return xaBeX64Emit([2n, t0, 5n, tmp0], __th_7);
  }
}

/** Emit ovf/carry arithmetic: sets res_dst and RFLAGS; optionally materializes flag_dst */
function xaBeX64EmitAluOvfCore(rrOp, cc, dRes, dFlag, matFlagP, opA, opB, locMap, vmap, fr, dataMap, st) {
  const dg = xaBeX64OpGprId(dRes);
  const fg = (al_truthy(matFlagP) ? xaBeX64OpGprId(dFlag) : 0n);
  const aVarP = al_eq(xaAirVOpTag(opA), sym("var"));
  const bVarP = al_eq(xaAirVOpTag(opB), sym("var"));
  const aXloc = (al_truthy(aVarP) ? xaBeX64VregLoc(xaAirVOpArg1(opA), locMap, vmap, fr) : null);
  const bXloc = (al_truthy(bVarP) ? xaBeX64VregLoc(xaAirVOpArg1(opB), locMap, vmap, fr) : null);
  const ag = (al_truthy(aVarP) ? xaBeX64OpGprId(aXloc) : -1n);
  const bg = (al_truthy(bVarP) ? xaBeX64OpGprId(bXloc) : -1n);
  const needT0 = ((dg < 0n) ? true : (al_truthy(matFlagP) ? al_bool((fg < 0n)) : null));
  const forb = (() => {
    const f1 = ((dg >= 0n) ? [dg] : null);
    const f2 = ((al_truthy(matFlagP) && (fg >= 0n)) ? cons(fg, f1) : f1);
    const f3 = ((ag >= 0n) ? cons(ag, f2) : f2);
    if ((bg >= 0n)) {
      return cons(bg, f3);
    } else {
      return f3;
    }
  })();
  const t0 = (al_truthy(needT0) ? xaBeX64PickGprTemp(forb) : -1n);
  const tmp0 = xaBeX64FrTmp0(fr);
  const rRes = ((dg >= 0n) ? dg : t0);
  const rFlg = ((al_truthy(matFlagP) && (fg >= 0n)) ? fg : t0);
  const st0 = (al_truthy(needT0) ? xaBeX64Emit([3n, 5n, tmp0, t0], st) : st);
  const st1 = (
    ((bg === rRes) && (!(al_equal(aXloc, bXloc))))
      ? (() => {
        const __th_1 = st0;
        const __th_2 = xaBeX64Emit([1n, 11n, bg], __th_1);
        const __th_3 = xaBeX64LoadOpGpr(opA, rRes, locMap, vmap, fr, null, dataMap, __th_2);
        return xaBeX64Emit([rrOp, rRes, 11n], __th_3);
      })()
      : (() => {
        const s1 = xaBeX64LoadOpGpr(opA, rRes, locMap, vmap, fr, null, dataMap, st0);
        if ((bg >= 0n)) {
          return xaBeX64Emit([rrOp, rRes, bg], s1);
        } else {
          const __th_1 = s1;
          const __th_2 = xaBeX64LoadOpGpr(opB, 11n, locMap, vmap, fr, null, dataMap, __th_1);
          return xaBeX64Emit([rrOp, rRes, 11n], __th_2);
        }
      })()
  );
  const st2 = ((dg < 0n) ? xaBeX64StoreGpr(dRes, rRes, st1) : st1);
  const st4 = (
    (!al_truthy(matFlagP))
      ? st2
      : (() => {
        const st3 = (() => {
          const __th_1 = st2;
          const __th_2 = xaBeX64Emit([140n, cc, rFlg], __th_1);
          return xaBeX64Emit([141n, rFlg], __th_2);
        })();
        if ((fg < 0n)) {
          return xaBeX64StoreGpr(dFlag, rFlg, st3);
        } else {
          return st3;
        }
      })()
  );
  if (al_truthy(needT0)) {
    return xaBeX64Emit([2n, t0, 5n, tmp0], st4);
  } else {
    return st4;
  }
}

/** Emit overflow- or carry-checked arithmetic that materializes both result and b1 flag. */
function xaBeX64EmitAluOvf(rrOp, cc, dRes, dFlag, opA, opB, locMap, vmap, fr, dataMap, st) {
  return xaBeX64EmitAluOvfCore(rrOp, cc, dRes, dFlag, true, opA, opB, locMap, vmap, fr, dataMap, st);
}

/** Map zero-comparison condition codes to flag predicates valid after `test r, r` (identical ZF/SF/OF=0/CF=0 to `cmp r, 0`). */
function xaBeX64Test0Cc(cc) {
  if ((al_equal(cc, "e") || al_equal(cc, "ne") || al_equal(cc, "le") || al_equal(cc, "g"))) {
    return cc;
  } else if (al_equal(cc, "l")) {
    return "s";
  } else if (al_equal(cc, "ge")) {
    return "ns";
  } else if (al_equal(cc, "a")) {
    return "ne";
  } else if (al_equal(cc, "be")) {
    return "e";
  } else {
    return null;
  }
}

/** Reverse an x86-64 condition code for swapped comparison operands (`a < b` -> `b > a`), or nil if unknown. */
function xaBeX64SwapCc(cc) {
  if (al_equal(cc, "e")) {
    return "e";
  } else if (al_equal(cc, "ne")) {
    return "ne";
  } else if (al_equal(cc, "l")) {
    return "g";
  } else if (al_equal(cc, "g")) {
    return "l";
  } else if (al_equal(cc, "le")) {
    return "ge";
  } else if (al_equal(cc, "ge")) {
    return "le";
  } else if (al_equal(cc, "b")) {
    return "a";
  } else if (al_equal(cc, "a")) {
    return "b";
  } else if (al_equal(cc, "be")) {
    return "ae";
  } else if (al_equal(cc, "ae")) {
    return "be";
  } else {
    return null;
  }
}

/** Emit integer comparison into RFLAGS without clobbering any vreg; returns (cons eff-cc st1) */
function xaBeX64EmitCmpFlagsCc(cc0, forbid, opA0, opB0, locMap, vmap, fr, dataMap, st) {
  const swapCc = (
    ((!(cc0 === null)) &&
      al_eq(xaAirVOpTag(opA0), sym("imm-i")) &&
      al_truthy(xaBeX64I32Fits(xaAirVOpArg1(opA0))) &&
      al_eq(xaAirVOpTag(opB0), sym("var")))
      ? xaBeX64SwapCc(cc0)
      : null
  );
  const cc = ((swapCc === null) ? cc0 : swapCc);
  const opA = ((swapCc === null) ? opA0 : opB0);
  const opB = ((swapCc === null) ? opB0 : opA0);
  const aVarP = al_eq(xaAirVOpTag(opA), sym("var"));
  const bVarP = al_eq(xaAirVOpTag(opB), sym("var"));
  const aXloc = (al_truthy(aVarP) ? xaBeX64VregLoc(xaAirVOpArg1(opA), locMap, vmap, fr) : null);
  const bXloc = (al_truthy(bVarP) ? xaBeX64VregLoc(xaAirVOpArg1(opB), locMap, vmap, fr) : null);
  const ag = (al_truthy(aVarP) ? xaBeX64OpGprId(aXloc) : -1n);
  const bg = (al_truthy(bVarP) ? xaBeX64OpGprId(bXloc) : -1n);
  const bImmOk = (al_eq(xaAirVOpTag(opB), sym("imm-i")) ? xaBeX64I32Fits(xaAirVOpArg1(opB)) : null);
  const t0cc = ((al_truthy(bImmOk) && (xaAirVOpArg1(opB) === 0n)) ? xaBeX64Test0Cc(cc) : null);
  if (((ag >= 0n) && (!(t0cc === null)))) {
    return cons(t0cc, xaBeX64Emit([28n, ag, ag], st));
  } else if (((ag >= 0n) && al_truthy(bImmOk))) {
    return cons(cc, xaBeX64Emit([10n, ag, xaAirVOpArg1(opB)], st));
  } else if (((ag >= 0n) && (bg >= 0n))) {
    return cons(cc, xaBeX64Emit([22n, ag, bg], st));
  } else if ((ag >= 0n)) {
    return cons(
      cc,
      (() => {
        const __th_1 = st;
        const __th_2 = xaBeX64LoadOpGpr(opB, 11n, locMap, vmap, fr, null, dataMap, __th_1);
        return xaBeX64Emit([22n, ag, 11n], __th_2);
      })()
    );
  } else if ((!(t0cc === null))) {
    return cons(
      t0cc,
      (() => {
        const __th_1 = st;
        const __th_2 = xaBeX64LoadOpGpr(opA, 11n, locMap, vmap, fr, null, dataMap, __th_1);
        return xaBeX64Emit([28n, 11n, 11n], __th_2);
      })()
    );
  } else if (al_truthy(bImmOk)) {
    return cons(
      cc,
      (() => {
        const __th_1 = st;
        const __th_2 = xaBeX64LoadOpGpr(opA, 11n, locMap, vmap, fr, null, dataMap, __th_1);
        return xaBeX64Emit([10n, 11n, xaAirVOpArg1(opB)], __th_2);
      })()
    );
  } else if ((bg >= 0n)) {
    return cons(
      cc,
      (() => {
        const __th_1 = st;
        const __th_2 = xaBeX64LoadOpGpr(opA, 11n, locMap, vmap, fr, null, dataMap, __th_1);
        return xaBeX64Emit([22n, 11n, bg], __th_2);
      })()
    );
  } else {
    const t0 = xaBeX64PickGprTemp(forbid);
    const tmp0 = xaBeX64FrTmp0(fr);
    return cons(
      cc,
      (() => {
        const __th_1 = st;
        const __th_2 = xaBeX64Emit([3n, 5n, tmp0, t0], __th_1);
        const __th_3 = xaBeX64LoadOpGpr(opA, t0, locMap, vmap, fr, null, dataMap, __th_2);
        const __th_4 = xaBeX64LoadOpGpr(opB, 11n, locMap, vmap, fr, null, dataMap, __th_3);
        const __th_5 = xaBeX64Emit([22n, t0, 11n], __th_4);
        return xaBeX64Emit([2n, t0, 5n, tmp0], __th_5);
      })()
    );
  }
}

/** Emit an integer comparison into RFLAGS discarding any `test r, r` condition-code remapping. */
function xaBeX64EmitCmpFlags(forbid, opA, opB, locMap, vmap, fr, dataMap, st) {
  return tail(xaBeX64EmitCmpFlagsCc(null, forbid, opA, opB, locMap, vmap, fr, dataMap, st));
}

/** Emit integer comparison -> 0/1 in d-xloc */
function xaBeX64EmitCmpB1(cc, dXloc, opA, opB, locMap, vmap, fr, dataMap, st) {
  const dg = xaBeX64OpGprId(dXloc);
  const cres = xaBeX64EmitCmpFlagsCc(cc, ((dg >= 0n) ? [dg] : null), opA, opB, locMap, vmap, fr, dataMap, st);
  const effCc = head(cres);
  const st1 = tail(cres);
  if ((dg >= 0n)) {
    const __th_1 = st1;
    const __th_2 = xaBeX64Emit([140n, effCc, dg], __th_1);
    return xaBeX64Emit([141n, dg], __th_2);
  } else {
    const __th_1 = st1;
    const __th_2 = xaBeX64Emit([140n, effCc, 11n], __th_1);
    const __th_3 = xaBeX64Emit([141n, 11n], __th_2);
    return xaBeX64StoreGpr(dXloc, 11n, __th_3);
  }
}

/** Emit shifts (l.shl=34/57, l.shr=35/58, l.sar=36/67) */
function xaBeX64EmitShift(riOp, rclOp, skind, dty, dstXloc, opA, opB, locMap, vmap, fr, dataMap, st) {
  const dg = xaBeX64OpGprId(dstXloc);
  const isShr = al_equal(skind, "shr");
  const isSar = al_equal(skind, "sar");
  if (al_eq(xaAirVOpTag(opB), sym("imm-i"))) {
    const cnt = al_mod(xaAirVOpArg1(opB), 64n);
    const rD = ((dg >= 0n) ? dg : 11n);
    const w64P = xaBeX64W64P(dty);
    const ag = (
      al_eq(xaAirVOpTag(opA), sym("var"))
        ? xaBeX64OpGprId(xaBeX64VregLoc(xaAirVOpArg1(opA), locMap, vmap, fr))
        : -1n
    );
    if ((al_truthy(w64P) && (cnt === 0n))) {
      const __th_1 = st;
      const __th_2 = xaBeX64LoadOpGpr(opA, rD, locMap, vmap, fr, null, dataMap, __th_1);
      return xaBeX64StoreGpr(dstXloc, rD, __th_2);
    } else if ((al_truthy(w64P) &&
      (riOp === 34n) &&
      (cnt === 1n) &&
      (ag >= 0n) &&
      (!(rD === ag)) &&
      (!((ag & 7n) === 4n)))) {
      const __th_1 = st;
      const __th_2 = xaBeX64Emit([148n, rD, ag, ag, 0n, 0n], __th_1);
      return xaBeX64StoreGpr(dstXloc, rD, __th_2);
    } else {
      const s0 = xaBeX64LoadOpGpr(opA, rD, locMap, vmap, fr, null, dataMap, st);
      const s1 = (al_truthy(isShr) ? xaBeX64WrapRegWidth(rD, dty, null, s0) : (al_truthy(isSar) ? xaBeX64WrapRegWidth(rD, dty, true, s0) : s0));
      const __th_1 = s1;
      const __th_2 = xaBeX64Emit([riOp, rD, cnt], __th_1);
      const __th_3 = xaBeX64WrapRegWidth(rD, dty, true, __th_2);
      return xaBeX64StoreGpr(dstXloc, rD, __th_3);
    }
  } else {
    const aVarP = al_eq(xaAirVOpTag(opA), sym("var"));
    const aXloc = (al_truthy(aVarP) ? xaBeX64VregLoc(xaAirVOpArg1(opA), locMap, vmap, fr) : null);
    const bXloc = xaBeX64VregLoc(xaAirVOpArg1(opB), locMap, vmap, fr);
    const ag = (al_truthy(aVarP) ? xaBeX64OpGprId(aXloc) : -1n);
    const bg = xaBeX64OpGprId(bXloc);
    if (((dg >= 0n) && (!(dg === 1n)))) {
      const st1 = (((ag === 1n) && (bg === dg)) ? (() => {
        const __th_1 = st;
        const __th_2 = xaBeX64Emit([1n, 11n, dg], __th_1);
        const __th_3 = xaBeX64Emit([1n, dg, 1n], __th_2);
        return xaBeX64Emit([1n, 1n, 11n], __th_3);
      })() : ((ag === 1n) ? (() => {
        const __th_1 = st;
        const __th_2 = xaBeX64LoadOpGpr(opA, dg, locMap, vmap, fr, null, dataMap, __th_1);
        return xaBeX64LoadGpr(bXloc, 1n, __th_2);
      })() : (() => {
        const __th_1 = st;
        const __th_2 = xaBeX64LoadGpr(bXloc, 1n, __th_1);
        return xaBeX64LoadOpGpr(opA, dg, locMap, vmap, fr, null, dataMap, __th_2);
      })()));
      const st1b = (al_truthy(isShr) ? xaBeX64WrapRegWidth(dg, dty, null, st1) : (al_truthy(isSar) ? xaBeX64WrapRegWidth(dg, dty, true, st1) : st1));
      const __th_1 = st1b;
      const __th_2 = xaBeX64Emit([rclOp, dg], __th_1);
      return xaBeX64WrapRegWidth(dg, dty, true, __th_2);
    } else {
      const st1 = (
        (ag === 1n)
          ? (() => {
            const __th_1 = st;
            const __th_2 = xaBeX64LoadOpGpr(opA, 11n, locMap, vmap, fr, null, dataMap, __th_1);
            return xaBeX64LoadGpr(bXloc, 1n, __th_2);
          })()
          : (() => {
            const __th_1 = st;
            const __th_2 = xaBeX64LoadGpr(bXloc, 1n, __th_1);
            return xaBeX64LoadOpGpr(opA, 11n, locMap, vmap, fr, null, dataMap, __th_2);
          })()
      );
      const st1b = (al_truthy(isShr) ? xaBeX64WrapRegWidth(11n, dty, null, st1) : (al_truthy(isSar) ? xaBeX64WrapRegWidth(11n, dty, true, st1) : st1));
      const st2 = (() => {
        const __th_1 = st1b;
        const __th_2 = xaBeX64Emit([rclOp, 11n], __th_1);
        return xaBeX64WrapRegWidth(11n, dty, true, __th_2);
      })();
      return xaBeX64StoreGpr(dstXloc, 11n, st2);
    }
  }
}

/**
 * Emit signed/unsigned div/rem (opstr: l.sdiv/l.udiv/l.srem/l.urem)
 * Narrow and sign- or zero-extend a GPR to match sub-64-bit AIR integer widths (i8, i16, i32).
 */
function xaBeX64WrapRegWidth(reg, wty, signedP, st) {
  if (al_equal(wty, "i8")) {
    if (al_truthy(signedP)) {
      return xaBeX64Emit([145n, 8n, reg, reg], st);
    } else {
      return xaBeX64Emit([31n, reg, 255n], st);
    }
  } else if (al_equal(wty, "i16")) {
    if (al_truthy(signedP)) {
      return xaBeX64Emit([145n, 16n, reg, reg], st);
    } else {
      return xaBeX64Emit([31n, reg, 65535n], st);
    }
  } else if (al_equal(wty, "i32")) {
    if (al_truthy(signedP)) {
      return xaBeX64Emit([145n, 32n, reg, reg], st);
    } else {
      return xaBeX64Emit([56n, reg, reg], st);
    }
  } else {
    return st;
  }
}

/**
 * Lower signed/unsigned division and remainder with explicit zero-divisor trap (rt_div_zero)
 * and signed INT64_MIN / -1 overflow guard so x86-64 idiv never raises #DE.
 */
function xaBeX64EmitDivrem(opstr, d0Ty, dstXloc, opA, opB, locMap, vmap, fr, dataMap, st) {
  const signedP = (al_equal(opstr, "l.sdiv") || al_equal(opstr, "l.srem"));
  const remP = (al_equal(opstr, "l.srem") || al_equal(opstr, "l.urem"));
  const wty = String(d0Ty);
  const lzR = xaBeX64NewLbl(".Ldivz_", st);
  const ldivz = head(lzR);
  const st1 = (() => {
    const __th_1 = tail(lzR);
    const __th_2 = xaBeX64LoadOpGpr(opB, 11n, locMap, vmap, fr, null, dataMap, __th_1);
    const __th_3 = xaBeX64LoadOpGpr(opA, 0n, locMap, vmap, fr, null, dataMap, __th_2);
    const __th_4 = xaBeX64WrapRegWidth(11n, wty, signedP, __th_3);
    const __th_5 = xaBeX64WrapRegWidth(0n, wty, signedP, __th_4);
    const __th_6 = xaBeX64Emit([28n, 11n, 11n], __th_5);
    const __th_7 = xaBeX64Emit([5n, "e", ldivz], __th_6);
    const __th_8 = xaBeX64EmitCold([0n, ldivz], __th_7);
    return xaBeX64EmitTrapCallCold("rt_div_zero", fr, __th_8);
  })();
  if (al_truthy(signedP)) {
    const l1 = xaBeX64NewLbl(".Ldivok_", st1);
    const lok = head(l1);
    const l2 = xaBeX64NewLbl(".Ldivdn_", tail(l1));
    const ldn = head(l2);
    const resR = (al_truthy(remP) ? 2n : 0n);
    const st2 = (() => {
      const __th_1 = tail(l2);
      const __th_2 = xaBeX64Emit([10n, 11n, -1n], __th_1);
      const __th_3 = xaBeX64Emit([5n, "ne", lok], __th_2);
      const __th_4 = xaBeX64Emit([4n, 2n, -9223372036854775808n], __th_3);
      const __th_5 = xaBeX64Emit([22n, 0n, 2n], __th_4);
      const __th_6 = xaBeX64Emit([5n, "ne", lok], __th_5);
      const __th_7 = xaBeX64Emit([4n, resR, (al_truthy(remP) ? 0n : -9223372036854775808n)], __th_6);
      const __th_8 = xaBeX64Emit([7n, ldn], __th_7);
      const __th_9 = xaBeX64Emit([0n, lok], __th_8);
      const __th_10 = xaBeX64Emit([52n], __th_9);
      const __th_11 = xaBeX64Emit([66n, 11n], __th_10);
      const __th_12 = xaBeX64Emit([0n, ldn], __th_11);
      return xaBeX64WrapRegWidth(resR, wty, signedP, __th_12);
    })();
    return xaBeX64StoreGpr(dstXloc, resR, st2);
  } else {
    const resR = (al_truthy(remP) ? 2n : 0n);
    const st2 = (() => {
      const __th_1 = st1;
      const __th_2 = xaBeX64Emit([27n, 2n, 2n], __th_1);
      const __th_3 = xaBeX64Emit([65n, 11n], __th_2);
      return xaBeX64WrapRegWidth(resR, wty, true, __th_3);
    })();
    return xaBeX64StoreGpr(dstXloc, resR, st2);
  }
}

/** Compute byte address (base + off) into `addr-reg` */
function xaBeX64EmitAddrAdd(addrReg, opBase, opOff, locMap, vmap, fr, dataMap, st) {
  const bVarP = al_eq(xaAirVOpTag(opBase), sym("var"));
  const bXloc = (al_truthy(bVarP) ? xaBeX64VregLoc(xaAirVOpArg1(opBase), locMap, vmap, fr) : null);
  const bg = (al_truthy(bVarP) ? xaBeX64OpGprId(bXloc) : -1n);
  const offImmP = (al_eq(xaAirVOpTag(opOff), sym("imm-i")) ? xaBeX64I32Fits(xaAirVOpArg1(opOff)) : null);
  if (((bg >= 0n) && al_truthy(offImmP))) {
    const imm = xaAirVOpArg1(opOff);
    if ((imm === 0n)) {
      if ((addrReg === bg)) {
        return st;
      } else {
        return xaBeX64Emit([1n, addrReg, bg], st);
      }
    } else {
      return xaBeX64Emit([14n, addrReg, bg, imm], st);
    }
  } else if (al_truthy(offImmP)) {
    const imm = xaAirVOpArg1(opOff);
    if ((imm === 0n)) {
      return xaBeX64LoadOpGpr(opBase, addrReg, locMap, vmap, fr, null, dataMap, st);
    } else {
      const __th_1 = st;
      const __th_2 = xaBeX64LoadOpGpr(opBase, addrReg, locMap, vmap, fr, null, dataMap, __th_1);
      return xaBeX64Emit([11n, addrReg, imm], __th_2);
    }
  } else {
    const oVarP = al_eq(xaAirVOpTag(opOff), sym("var"));
    const oXloc = (al_truthy(oVarP) ? xaBeX64VregLoc(xaAirVOpArg1(opOff), locMap, vmap, fr) : null);
    const og = (al_truthy(oVarP) ? xaBeX64OpGprId(oXloc) : -1n);
    if (((bg >= 0n) && (og >= 0n) && ((!((og & 7n) === 4n)) || (!((bg & 7n) === 4n))))) {
      const swapBo = al_bool(((og & 7n) === 4n));
      const lb = (al_truthy(swapBo) ? og : bg);
      const li = (al_truthy(swapBo) ? bg : og);
      return xaBeX64Emit([148n, addrReg, lb, li, 0n, 0n], st);
    } else if ((al_truthy(oVarP) && (og >= 0n) && (!(og === addrReg)))) {
      const __th_1 = st;
      const __th_2 = xaBeX64LoadOpGpr(opBase, addrReg, locMap, vmap, fr, null, dataMap, __th_1);
      return xaBeX64Emit([23n, addrReg, og], __th_2);
    } else {
      const t0 = xaBeX64PickGprTemp(((bg >= 0n) ? [addrReg, bg] : [addrReg]));
      const tmp2 = xaBeX64FrTmp2(fr);
      const __th_1 = st;
      const __th_2 = xaBeX64Emit([3n, 5n, tmp2, t0], __th_1);
      const __th_3 = xaBeX64LoadOpGpr(opOff, t0, locMap, vmap, fr, null, dataMap, __th_2);
      const __th_4 = xaBeX64LoadOpGpr(opBase, addrReg, locMap, vmap, fr, null, dataMap, __th_3);
      const __th_5 = xaBeX64Emit([23n, addrReg, t0], __th_4);
      return xaBeX64Emit([2n, t0, 5n, tmp2], __th_5);
    }
  }
}

/** Load width `ty` from `[base_reg + disp]` into `dst-xloc` (using `r11` or `t0` if needed) */
function xaBeX64LoadFromMem(dstXloc, ty, baseReg, disp, fr, st) {
  if (al_equal(ty, "f64")) {
    const dx = xaBeX64OpXmmId(dstXloc);
    if ((dx >= 0n)) {
      return xaBeX64Emit([95n, dx, baseReg, disp], st);
    } else {
      const __th_1 = st;
      const __th_2 = xaBeX64Emit([2n, 11n, baseReg, disp], __th_1);
      return xaBeX64StoreGpr(dstXloc, 11n, __th_2);
    }
  } else if (al_equal(ty, "f32")) {
    const dx = xaBeX64OpXmmId(dstXloc);
    if ((dx >= 0n)) {
      return xaBeX64Emit([114n, dx, baseReg, disp], st);
    } else {
      const __th_1 = st;
      const __th_2 = xaBeX64Emit([135n, 11n, baseReg, disp], __th_1);
      return xaBeX64StoreGpr(dstXloc, 11n, __th_2);
    }
  } else if (al_equal(ty, "b1")) {
    const dg = xaBeX64OpGprId(dstXloc);
    if ((dg >= 0n)) {
      const __th_1 = st;
      const __th_2 = xaBeX64Emit([38n, dg, baseReg, disp], __th_1);
      const __th_3 = xaBeX64Emit([28n, dg, dg], __th_2);
      const __th_4 = xaBeX64Emit([140n, "ne", dg], __th_3);
      return xaBeX64Emit([141n, dg], __th_4);
    } else {
      const t0 = xaBeX64PickGprTemp(null);
      const tmp1 = xaBeX64FrTmp1(fr);
      const __th_1 = st;
      const __th_2 = xaBeX64Emit([3n, 5n, tmp1, t0], __th_1);
      const __th_3 = xaBeX64Emit([38n, t0, baseReg, disp], __th_2);
      const __th_4 = xaBeX64Emit([28n, t0, t0], __th_3);
      const __th_5 = xaBeX64Emit([140n, "ne", t0], __th_4);
      const __th_6 = xaBeX64Emit([141n, t0], __th_5);
      const __th_7 = xaBeX64StoreGpr(dstXloc, t0, __th_6);
      return xaBeX64Emit([2n, t0, 5n, tmp1], __th_7);
    }
  } else if (al_equal(ty, "i8")) {
    const dg = xaBeX64OpGprId(dstXloc);
    if ((dg >= 0n)) {
      const __th_1 = st;
      const __th_2 = xaBeX64Emit([38n, dg, baseReg, disp], __th_1);
      return xaBeX64WrapRegWidth(dg, "i8", true, __th_2);
    } else {
      const __th_1 = st;
      const __th_2 = xaBeX64Emit([38n, 11n, baseReg, disp], __th_1);
      const __th_3 = xaBeX64WrapRegWidth(11n, "i8", true, __th_2);
      return xaBeX64StoreGpr(dstXloc, 11n, __th_3);
    }
  } else if (al_equal(ty, "i16")) {
    const dg = xaBeX64OpGprId(dstXloc);
    if ((dg >= 0n)) {
      return xaBeX64Emit([143n, dg, baseReg, disp], st);
    } else {
      const __th_1 = st;
      const __th_2 = xaBeX64Emit([143n, 11n, baseReg, disp], __th_1);
      return xaBeX64StoreGpr(dstXloc, 11n, __th_2);
    }
  } else if (al_equal(ty, "i32")) {
    const dg = xaBeX64OpGprId(dstXloc);
    if ((dg >= 0n)) {
      const __th_1 = st;
      const __th_2 = xaBeX64Emit([135n, dg, baseReg, disp], __th_1);
      return xaBeX64WrapRegWidth(dg, "i32", true, __th_2);
    } else {
      const __th_1 = st;
      const __th_2 = xaBeX64Emit([135n, 11n, baseReg, disp], __th_1);
      const __th_3 = xaBeX64WrapRegWidth(11n, "i32", true, __th_2);
      return xaBeX64StoreGpr(dstXloc, 11n, __th_3);
    }
  } else {
    const dg = xaBeX64OpGprId(dstXloc);
    if ((dg >= 0n)) {
      return xaBeX64Emit([2n, dg, baseReg, disp], st);
    } else {
      const __th_1 = st;
      const __th_2 = xaBeX64Emit([2n, 11n, baseReg, disp], __th_1);
      return xaBeX64StoreGpr(dstXloc, 11n, __th_2);
    }
  }
}

/** Clean 16-bit load via movsx r64, word ptr [base+disp] (Op 143) */
function xaBeX64LoadI16Safe(dstXloc, baseReg, disp, fr, st) {
  const dg = xaBeX64OpGprId(dstXloc);
  if ((dg >= 0n)) {
    return xaBeX64Emit([143n, dg, baseReg, disp], st);
  } else if ((!(baseReg === 11n))) {
    const __th_1 = st;
    const __th_2 = xaBeX64Emit([143n, 11n, baseReg, disp], __th_1);
    return xaBeX64StoreGpr(dstXloc, 11n, __th_2);
  } else {
    const t0 = xaBeX64PickGprTemp([baseReg]);
    const tmp1 = xaBeX64FrTmp1(fr);
    const __th_1 = st;
    const __th_2 = xaBeX64Emit([3n, 5n, tmp1, t0], __th_1);
    const __th_3 = xaBeX64Emit([143n, t0, baseReg, disp], __th_2);
    const __th_4 = xaBeX64StoreGpr(dstXloc, t0, __th_3);
    return xaBeX64Emit([2n, t0, 5n, tmp1], __th_4);
  }
}

/** Single-copy atomic 16-bit load via 8B-aligned qword read (for l.load.acq / l.load.sc / l.load.vol) */
function xaBeX64LoadI16Atomic(dstXloc, opBase, opOff, locMap, vmap, fr, dataMap, st) {
  const dg = xaBeX64OpGprId(dstXloc);
  const needSaveRcx = al_bool((!(dg === 1n)));
  const t0 = (((dg >= 0n) && (!(dg === 1n))) ? dg : xaBeX64PickGprTemp([1n]));
  const needSaveT0 = al_bool((!(dg === t0)));
  const tmp1 = xaBeX64FrTmp1(fr);
  const tmp3 = xaBeX64FrTmp3(fr);
  const s0 = (al_truthy(needSaveRcx) ? xaBeX64Emit([3n, 5n, tmp1, 1n], st) : st);
  const s1 = (al_truthy(needSaveT0) ? xaBeX64Emit([3n, 5n, tmp3, t0], s0) : s0);
  const s2 = (() => {
    const __th_1 = s1;
    const __th_2 = xaBeX64EmitAddrAdd(11n, opBase, opOff, locMap, vmap, fr, dataMap, __th_1);
    const __th_3 = xaBeX64Emit([1n, 1n, 11n], __th_2);
    const __th_4 = xaBeX64Emit([31n, 1n, 7n], __th_3);
    const __th_5 = xaBeX64Emit([34n, 1n, 3n], __th_4);
    const __th_6 = xaBeX64Emit([31n, 11n, -8n], __th_5);
    const __th_7 = xaBeX64Emit([2n, t0, 11n, 0n], __th_6);
    const __th_8 = xaBeX64Emit([58n, t0], __th_7);
    const __th_9 = xaBeX64Emit([31n, t0, 65535n], __th_8);
    return xaBeX64WrapRegWidth(t0, "i16", true, __th_9);
  })();
  const s3 = (al_truthy(needSaveRcx) ? xaBeX64Emit([2n, 1n, 5n, tmp1], s2) : s2);
  const s4 = xaBeX64StoreGpr(dstXloc, t0, s3);
  if (al_truthy(needSaveT0)) {
    return xaBeX64Emit([2n, t0, 5n, tmp3], s4);
  } else {
    return s4;
  }
}

/**
 * Lower l.load / l.load.imm / l.load.vol / l.load.acq / l.load.sc, dispatching base+disp32
 * direct loads, computed addresses, and single-copy atomic 16-bit loads.
 */
function xaBeX64EmitLoadEx(dstXloc, args, dty, atomP, zextP, locMap, vmap, fr, dataMap, st) {
  const hasTy = (pairp(args) && al_eq(xaAirVOpTag(head(args)), sym("imm-type")));
  const mty = String((al_truthy(hasTy) ? xaAirVOpArg1(head(args)) : dty));
  const rem = (al_truthy(hasTy) ? tail(args) : args);
  const opBase = nth(0n, rem);
  const opOff = nth(1n, rem);
  const bVarP = al_eq(xaAirVOpTag(opBase), sym("var"));
  const bXloc = (al_truthy(bVarP) ? xaBeX64VregLoc(xaAirVOpArg1(opBase), locMap, vmap, fr) : null);
  const bg = (al_truthy(bVarP) ? xaBeX64OpGprId(bXloc) : -1n);
  const offImmP = (al_eq(xaAirVOpTag(opOff), sym("imm-i")) ? xaBeX64I32Fits(xaAirVOpArg1(opOff)) : null);
  const oVarP = al_eq(xaAirVOpTag(opOff), sym("var"));
  const og = (al_truthy(oVarP) ? xaBeX64OpGprId(xaBeX64VregLoc(xaAirVOpArg1(opOff), locMap, vmap, fr)) : -1n);
  const dg = xaBeX64OpGprId(dstXloc);
  if ((al_truthy(atomP) && al_equal(mty, "i16"))) {
    return xaBeX64LoadI16Atomic(dstXloc, opBase, opOff, locMap, vmap, fr, dataMap, st);
  } else if (((bg >= 0n) && al_truthy(offImmP))) {
    const disp = xaAirVOpArg1(opOff);
    if ((al_truthy(zextP) && al_equal(mty, "i8"))) {
      const rd = ((dg >= 0n) ? dg : 11n);
      const __th_1 = st;
      const __th_2 = xaBeX64Emit([38n, rd, bg, disp], __th_1);
      return xaBeX64StoreGpr(dstXloc, rd, __th_2);
    } else if ((al_truthy(zextP) && al_equal(mty, "i32"))) {
      const rd = ((dg >= 0n) ? dg : 11n);
      const __th_1 = st;
      const __th_2 = xaBeX64Emit([135n, rd, bg, disp], __th_1);
      return xaBeX64StoreGpr(dstXloc, rd, __th_2);
    } else if (al_equal(mty, "i16")) {
      return xaBeX64LoadI16Safe(dstXloc, bg, disp, fr, st);
    } else {
      return xaBeX64LoadFromMem(dstXloc, mty, bg, disp, fr, st);
    }
  } else if (((al_equal(mty, "i8") || al_equal(mty, "b1")) &&
    (al_truthy(xaBeX64SibRegsOkP(bg, og)) || al_truthy(xaBeX64SibRegsOkP(og, bg))))) {
    const swapBo = al_bool((!(al_truthy(xaBeX64SibRegsOkP(bg, og)))));
    const sb = (al_truthy(swapBo) ? og : bg);
    const si = (al_truthy(swapBo) ? bg : og);
    const rd = ((dg >= 0n) ? dg : 11n);
    if (al_equal(mty, "b1")) {
      const __th_1 = st;
      const __th_2 = xaBeX64Emit([40n, rd, sb, si], __th_1);
      const __th_3 = xaBeX64Emit([28n, rd, rd], __th_2);
      const __th_4 = xaBeX64Emit([140n, "ne", rd], __th_3);
      const __th_5 = xaBeX64Emit([141n, rd], __th_4);
      return xaBeX64StoreGpr(dstXloc, rd, __th_5);
    } else if (al_truthy(zextP)) {
      const __th_1 = st;
      const __th_2 = xaBeX64Emit([40n, rd, sb, si], __th_1);
      return xaBeX64StoreGpr(dstXloc, rd, __th_2);
    } else {
      const __th_1 = st;
      const __th_2 = xaBeX64Emit([40n, rd, sb, si], __th_1);
      const __th_3 = xaBeX64WrapRegWidth(rd, "i8", true, __th_2);
      return xaBeX64StoreGpr(dstXloc, rd, __th_3);
    }
  } else {
    const useT0 = (
      al_bool((dg < 0n)) &&
      (al_bool((!(al_equal(mty, "f64")))) && al_bool((!(al_equal(mty, "f32")))))
    );
    const areg = (al_truthy(useT0) ? xaBeX64PickGprTemp(null) : 11n);
    const tmp0 = xaBeX64FrTmp0(fr);
    const disp = (al_truthy(offImmP) ? xaAirVOpArg1(opOff) : 0n);
    const st0 = (al_truthy(useT0) ? xaBeX64Emit([3n, 5n, tmp0, areg], st) : st);
    const st1 = (
      al_truthy(offImmP)
        ? xaBeX64LoadOpGpr(opBase, areg, locMap, vmap, fr, null, dataMap, st0)
        : xaBeX64EmitAddrAdd(areg, opBase, opOff, locMap, vmap, fr, dataMap, st0)
    );
    const st2 = ((al_truthy(zextP) && al_equal(mty, "i8")) ? (() => {
      const rd = ((dg >= 0n) ? dg : 11n);
      const __th_1 = st1;
      const __th_2 = xaBeX64Emit([38n, rd, areg, disp], __th_1);
      return xaBeX64StoreGpr(dstXloc, rd, __th_2);
    })() : ((al_truthy(zextP) && al_equal(mty, "i32")) ? (() => {
      const rd = ((dg >= 0n) ? dg : 11n);
      const __th_1 = st1;
      const __th_2 = xaBeX64Emit([135n, rd, areg, disp], __th_1);
      return xaBeX64StoreGpr(dstXloc, rd, __th_2);
    })() : (al_equal(mty, "i16") ? xaBeX64LoadI16Safe(dstXloc, areg, disp, fr, st1) : xaBeX64LoadFromMem(dstXloc, mty, areg, disp, fr, st1))));
    if (al_truthy(useT0)) {
      return xaBeX64Emit([2n, areg, 5n, tmp0], st2);
    } else {
      return st2;
    }
  }
}

/** Lower `l.load*` without forced zero-extension via `xa-be-x64-emit-load-ex`. */
function xaBeX64EmitLoad(dstXloc, args, dty, atomP, locMap, vmap, fr, dataMap, st) {
  return xaBeX64EmitLoadEx(dstXloc, args, dty, atomP, null, locMap, vmap, fr, dataMap, st);
}

/** Emit a sequentially-consistent memory barrier via locked `xchg [rbp+tmp2], r11`. */
function xaBeX64EmitScFence(fr, st) {
  const __th_1 = st;
  const __th_2 = xaBeX64Emit([4n, 11n, 0n], __th_1);
  return xaBeX64Emit([73n, 5n, xaBeX64FrTmp2(fr), 11n], __th_2);
}

/**
 * Emit a typed store (f64/f32/b1/i8/i16/i32/i64/val) to [base+disp], using xchg or a
 * trailing SC fence when sequential consistency is required.
 */
function xaBeX64StoreToMem(ty, baseReg, disp, opVal, scP, locMap, vmap, fr, dataMap, st) {
  const vVarP = al_eq(xaAirVOpTag(opVal), sym("var"));
  const vXloc = (al_truthy(vVarP) ? xaBeX64VregLoc(xaAirVOpArg1(opVal), locMap, vmap, fr) : null);
  const vg = (al_truthy(vVarP) ? xaBeX64OpGprId(vXloc) : -1n);
  const vx = (al_truthy(vVarP) ? xaBeX64OpXmmId(vXloc) : -1n);
  const st1 = (al_equal(ty, "f64") ? (
    (vx >= 0n)
      ? xaBeX64Emit([96n, baseReg, disp, vx], st)
      : (() => {
        const t0 = xaBeX64PickXmmTemp(null);
        const tmp1 = xaBeX64FrTmp1(fr);
        const __th_1 = st;
        const __th_2 = xaBeX64Emit(xaBeX64XmmSaveIns(fr, 5n, tmp1, t0), __th_1);
        const __th_3 = xaBeX64LoadOpXmm(opVal, t0, locMap, vmap, fr, dataMap, __th_2);
        const __th_4 = xaBeX64Emit([96n, baseReg, disp, t0], __th_3);
        return xaBeX64Emit(xaBeX64XmmRestIns(fr, t0, 5n, tmp1), __th_4);
      })()
  ) : (al_equal(ty, "f32") ? (() => {
    const needCvt = (al_bool((!al_truthy(vVarP))) && al_bool((!(al_eq(xaAirVOpTag(opVal), sym("imm-i"))))));
    if (((vx >= 0n) && (!al_truthy(needCvt)))) {
      return xaBeX64Emit([115n, baseReg, disp, vx], st);
    } else {
      const t0 = xaBeX64PickXmmTemp(null);
      const tmp1 = xaBeX64FrTmp1(fr);
      const s0 = xaBeX64Emit(xaBeX64XmmSaveIns(fr, 5n, tmp1, t0), st);
      const s1 = xaBeX64LoadOpXmm(opVal, t0, locMap, vmap, fr, dataMap, s0);
      const s2 = (al_truthy(needCvt) ? xaBeX64Emit([117n, t0, t0], s1) : s1);
      const __th_1 = s2;
      const __th_2 = xaBeX64Emit([115n, baseReg, disp, t0], __th_1);
      return xaBeX64Emit(xaBeX64XmmRestIns(fr, t0, 5n, tmp1), __th_2);
    }
  })() : (al_equal(ty, "b1") ? (
    (!(baseReg === 11n))
      ? (() => {
        const __th_1 = st;
        const __th_2 = xaBeX64LoadOpGpr(opVal, 11n, locMap, vmap, fr, null, dataMap, __th_1);
        const __th_3 = xaBeX64Emit([28n, 11n, 11n], __th_2);
        const __th_4 = xaBeX64Emit([140n, "ne", 11n], __th_3);
        const __th_5 = xaBeX64Emit([141n, 11n], __th_4);
        return xaBeX64Emit([39n, baseReg, disp, 11n], __th_5);
      })()
      : (() => {
        const t0 = xaBeX64PickGprTemp([baseReg]);
        const tmp1 = xaBeX64FrTmp1(fr);
        const __th_1 = st;
        const __th_2 = xaBeX64Emit([3n, 5n, tmp1, t0], __th_1);
        const __th_3 = xaBeX64LoadOpGpr(opVal, t0, locMap, vmap, fr, null, dataMap, __th_2);
        const __th_4 = xaBeX64Emit([28n, t0, t0], __th_3);
        const __th_5 = xaBeX64Emit([140n, "ne", t0], __th_4);
        const __th_6 = xaBeX64Emit([141n, t0], __th_5);
        const __th_7 = xaBeX64Emit([39n, baseReg, disp, t0], __th_6);
        return xaBeX64Emit([2n, t0, 5n, tmp1], __th_7);
      })()
  ) : (al_equal(ty, "i8") ? ((vg >= 0n) ? xaBeX64Emit([39n, baseReg, disp, vg], st) : ((!(baseReg === 11n)) ? (() => {
    const __th_1 = st;
    const __th_2 = xaBeX64LoadOpGpr(opVal, 11n, locMap, vmap, fr, null, dataMap, __th_1);
    return xaBeX64Emit([39n, baseReg, disp, 11n], __th_2);
  })() : (() => {
    const t0 = xaBeX64PickGprTemp([baseReg]);
    const tmp1 = xaBeX64FrTmp1(fr);
    const __th_1 = st;
    const __th_2 = xaBeX64Emit([3n, 5n, tmp1, t0], __th_1);
    const __th_3 = xaBeX64LoadOpGpr(opVal, t0, locMap, vmap, fr, null, dataMap, __th_2);
    const __th_4 = xaBeX64Emit([39n, baseReg, disp, t0], __th_3);
    return xaBeX64Emit([2n, t0, 5n, tmp1], __th_4);
  })())) : (al_equal(ty, "i16") ? ((vg >= 0n) ? xaBeX64Emit([144n, baseReg, disp, vg], st) : ((!(baseReg === 11n)) ? (() => {
    const __th_1 = st;
    const __th_2 = xaBeX64LoadOpGpr(opVal, 11n, locMap, vmap, fr, null, dataMap, __th_1);
    return xaBeX64Emit([144n, baseReg, disp, 11n], __th_2);
  })() : (() => {
    const t0 = xaBeX64PickGprTemp([baseReg]);
    const tmp1 = xaBeX64FrTmp1(fr);
    const __th_1 = st;
    const __th_2 = xaBeX64Emit([3n, 5n, tmp1, t0], __th_1);
    const __th_3 = xaBeX64LoadOpGpr(opVal, t0, locMap, vmap, fr, null, dataMap, __th_2);
    const __th_4 = xaBeX64Emit([144n, baseReg, disp, t0], __th_3);
    return xaBeX64Emit([2n, t0, 5n, tmp1], __th_4);
  })())) : (al_equal(ty, "i32") ? ((vg >= 0n) ? xaBeX64Emit([136n, baseReg, disp, vg], st) : ((!(baseReg === 11n)) ? (() => {
    const __th_1 = st;
    const __th_2 = xaBeX64LoadOpGpr(opVal, 11n, locMap, vmap, fr, null, dataMap, __th_1);
    return xaBeX64Emit([136n, baseReg, disp, 11n], __th_2);
  })() : (() => {
    const t0 = xaBeX64PickGprTemp([baseReg]);
    const tmp1 = xaBeX64FrTmp1(fr);
    const __th_1 = st;
    const __th_2 = xaBeX64Emit([3n, 5n, tmp1, t0], __th_1);
    const __th_3 = xaBeX64LoadOpGpr(opVal, t0, locMap, vmap, fr, null, dataMap, __th_2);
    const __th_4 = xaBeX64Emit([136n, baseReg, disp, t0], __th_3);
    return xaBeX64Emit([2n, t0, 5n, tmp1], __th_4);
  })())) : (al_truthy(scP) ? (
    (!(baseReg === 11n))
      ? (() => {
        const __th_1 = st;
        const __th_2 = xaBeX64LoadOpGpr(opVal, 11n, locMap, vmap, fr, null, dataMap, __th_1);
        return xaBeX64Emit([73n, baseReg, disp, 11n], __th_2);
      })()
      : (() => {
        const t0 = xaBeX64PickGprTemp([baseReg]);
        const tmp1 = xaBeX64FrTmp1(fr);
        const __th_1 = st;
        const __th_2 = xaBeX64Emit([3n, 5n, tmp1, t0], __th_1);
        const __th_3 = xaBeX64LoadOpGpr(opVal, t0, locMap, vmap, fr, null, dataMap, __th_2);
        const __th_4 = xaBeX64Emit([73n, baseReg, disp, t0], __th_3);
        return xaBeX64Emit([2n, t0, 5n, tmp1], __th_4);
      })()
  ) : (
    (vg >= 0n)
      ? xaBeX64Emit([3n, baseReg, disp, vg], st)
      : (() => {
        const imm32 = xaBeX64ConstI32IfOk(opVal, null, dataMap);
        if ((!(imm32 === null))) {
          return xaBeX64Emit([142n, baseReg, disp, imm32], st);
        } else if ((!(baseReg === 11n))) {
          const __th_1 = st;
          const __th_2 = xaBeX64LoadOpGpr(opVal, 11n, locMap, vmap, fr, null, dataMap, __th_1);
          return xaBeX64Emit([3n, baseReg, disp, 11n], __th_2);
        } else {
          const t0 = xaBeX64PickGprTemp([baseReg]);
          const tmp1 = xaBeX64FrTmp1(fr);
          const __th_1 = st;
          const __th_2 = xaBeX64Emit([3n, 5n, tmp1, t0], __th_1);
          const __th_3 = xaBeX64LoadOpGpr(opVal, t0, locMap, vmap, fr, null, dataMap, __th_2);
          const __th_4 = xaBeX64Emit([3n, baseReg, disp, t0], __th_3);
          return xaBeX64Emit([2n, t0, 5n, tmp1], __th_4);
        }
      })()
  ))))))));
  if ((al_truthy(scP) &&
    (al_equal(ty, "b1") ||
      al_equal(ty, "i8") ||
      al_equal(ty, "i16") ||
      al_equal(ty, "i32") ||
      al_equal(ty, "f32") ||
      al_equal(ty, "f64")))) {
    return xaBeX64EmitScFence(fr, st1);
  } else {
    return st1;
  }
}

/** Lower l.store / l.store.rel / l.store.sc using direct [base+disp32] or an address temp. */
function xaBeX64EmitStore(args, scP, locMap, vmap, fr, dataMap, st) {
  const hasTy = (pairp(args) && al_eq(xaAirVOpTag(head(args)), sym("imm-type")));
  const rem = (al_truthy(hasTy) ? tail(args) : args);
  const opBase = nth(0n, rem);
  const opOff = nth(1n, rem);
  const opVal = nth(2n, rem);
  const mty = String((al_truthy(hasTy) ? xaAirVOpArg1(head(args)) : (al_eq(xaAirVOpTag(opVal), sym("var")) ? ((vmap.get(xaAirVOpArg1(opVal)) === null) ? "i64" : "val") : "i64")));
  const bVarP = al_eq(xaAirVOpTag(opBase), sym("var"));
  const bXloc = (al_truthy(bVarP) ? xaBeX64VregLoc(xaAirVOpArg1(opBase), locMap, vmap, fr) : null);
  const bg = (al_truthy(bVarP) ? xaBeX64OpGprId(bXloc) : -1n);
  const offImmP = (al_eq(xaAirVOpTag(opOff), sym("imm-i")) ? xaBeX64I32Fits(xaAirVOpArg1(opOff)) : null);
  const oVarP = al_eq(xaAirVOpTag(opOff), sym("var"));
  const og = (al_truthy(oVarP) ? xaBeX64OpGprId(xaBeX64VregLoc(xaAirVOpArg1(opOff), locMap, vmap, fr)) : -1n);
  const vVarP = al_eq(xaAirVOpTag(opVal), sym("var"));
  const vXloc = (al_truthy(vVarP) ? xaBeX64VregLoc(xaAirVOpArg1(opVal), locMap, vmap, fr) : null);
  const vg = (al_truthy(vVarP) ? xaBeX64OpGprId(vXloc) : -1n);
  if (((bg >= 0n) && al_truthy(offImmP))) {
    return xaBeX64StoreToMem(mty, bg, xaAirVOpArg1(opOff), opVal, scP, locMap, vmap, fr, dataMap, st);
  } else if (((!al_truthy(scP)) &&
    al_equal(mty, "i8") &&
    (al_truthy(xaBeX64SibRegsOkP(bg, og)) || al_truthy(xaBeX64SibRegsOkP(og, bg))))) {
    const swapBo = al_bool((!(al_truthy(xaBeX64SibRegsOkP(bg, og)))));
    const sb = (al_truthy(swapBo) ? og : bg);
    const si = (al_truthy(swapBo) ? bg : og);
    if ((vg >= 0n)) {
      return xaBeX64Emit([41n, sb, si, vg], st);
    } else {
      const __th_1 = st;
      const __th_2 = xaBeX64LoadOpGpr(opVal, 11n, locMap, vmap, fr, null, dataMap, __th_1);
      return xaBeX64Emit([41n, sb, si, 11n], __th_2);
    }
  } else if (((!al_truthy(scP)) &&
    (!(al_equal(mty, "b1"))) &&
    ((vg >= 0n) ||
      (al_truthy(xaBeX64W64P(mty)) && (!(xaBeX64ConstI32IfOk(opVal, null, dataMap) === null)))))) {
    const disp = (al_truthy(offImmP) ? xaAirVOpArg1(opOff) : 0n);
    const st1 = (
      al_truthy(offImmP)
        ? xaBeX64LoadOpGpr(opBase, 11n, locMap, vmap, fr, null, dataMap, st)
        : xaBeX64EmitAddrAdd(11n, opBase, opOff, locMap, vmap, fr, dataMap, st)
    );
    return xaBeX64StoreToMem(mty, 11n, disp, opVal, null, locMap, vmap, fr, dataMap, st1);
  } else {
    const areg = xaBeX64PickGprTemp(((vg >= 0n) ? [vg] : null));
    const tmp0 = xaBeX64FrTmp0(fr);
    const disp = (al_truthy(offImmP) ? xaAirVOpArg1(opOff) : 0n);
    const st0 = xaBeX64Emit([3n, 5n, tmp0, areg], st);
    const st1 = (
      al_truthy(offImmP)
        ? xaBeX64LoadOpGpr(opBase, areg, locMap, vmap, fr, null, dataMap, st0)
        : xaBeX64EmitAddrAdd(areg, opBase, opOff, locMap, vmap, fr, dataMap, st0)
    );
    const __th_1 = st1;
    const __th_2 = xaBeX64StoreToMem(mty, areg, disp, opVal, scP, locMap, vmap, fr, dataMap, __th_1);
    return xaBeX64Emit([2n, areg, 5n, tmp0], __th_2);
  }
}

/** Compute indexed byte address `base + idx * scale + disp` into areg without clobbering live vregs. */
function xaBeX64EmitIdxAddrClean(areg, opBase, opIdx, opSc, opDisp, locMap, vmap, fr, dataMap, st) {
  const bVarP = al_eq(xaAirVOpTag(opBase), sym("var"));
  const bg = (
    al_truthy(bVarP)
      ? xaBeX64OpGprId(xaBeX64VregLoc(xaAirVOpArg1(opBase), locMap, vmap, fr))
      : -1n
  );
  const scVarP = (al_bool((!(opSc === null))) && al_eq(xaAirVOpTag(opSc), sym("var")));
  const sg = (al_truthy(scVarP) ? xaBeX64OpGprId(xaBeX64VregLoc(xaAirVOpArg1(opSc), locMap, vmap, fr)) : -1n);
  const dispVarP = (al_bool((!(opDisp === null))) && al_eq(xaAirVOpTag(opDisp), sym("var")));
  const dg = (
    al_truthy(dispVarP)
      ? xaBeX64OpGprId(xaBeX64VregLoc(xaAirVOpArg1(opDisp), locMap, vmap, fr))
      : -1n
  );
  const scImmP = (al_bool((!(opSc === null))) && al_eq(xaAirVOpTag(opSc), sym("imm-i")));
  const scVal = ((opSc === null) ? 8n : (al_truthy(scImmP) ? xaAirVOpArg1(opSc) : -1n));
  const dispImmOk = (
    (opDisp === null)
      ? true
      : (al_eq(xaAirVOpTag(opDisp), sym("imm-i")) ? xaBeX64I32Fits(xaAirVOpArg1(opDisp)) : null)
  );
  const dispVal = ((opDisp === null) ? 0n : (al_truthy(dispImmOk) ? xaAirVOpArg1(opDisp) : 0n));
  const forb0 = ((bg >= 0n) ? [areg, bg] : [areg]);
  const forb1 = ((sg >= 0n) ? cons(sg, forb0) : forb0);
  const forb = ((dg >= 0n) ? cons(dg, forb1) : forb1);
  const t0 = xaBeX64PickGprTemp(forb);
  const tmp1 = xaBeX64FrTmp1(fr);
  const st0 = xaBeX64Emit([3n, 5n, tmp1, t0], st);
  const st1 = xaBeX64LoadOpGpr(opIdx, t0, locMap, vmap, fr, null, dataMap, st0);
  const st2 = ((scVal === 1n) ? st1 : ((scVal === 2n) ? xaBeX64Emit([34n, t0, 1n], st1) : ((scVal === 4n) ? xaBeX64Emit([34n, t0, 2n], st1) : ((scVal === 8n) ? xaBeX64Emit([34n, t0, 3n], st1) : (((scVal >= 0n) && al_truthy(xaBeX64I32Fits(scVal))) ? xaBeX64Emit([77n, t0, t0, scVal], st1) : (() => {
    const __th_1 = st1;
    const __th_2 = xaBeX64LoadOpGpr(opSc, 11n, locMap, vmap, fr, null, dataMap, __th_1);
    return xaBeX64Emit([37n, t0, 11n], __th_2);
  })())))));
  const st3 = (
    ((!(opDisp === null)) && (!al_truthy(dispImmOk)))
      ? (() => {
        const __th_1 = st2;
        const __th_2 = xaBeX64LoadOpGpr(opDisp, 11n, locMap, vmap, fr, null, dataMap, __th_1);
        return xaBeX64Emit([23n, t0, 11n], __th_2);
      })()
      : st2
  );
  const st4 = (() => {
    const __th_1 = st3;
    const __th_2 = xaBeX64LoadOpGpr(opBase, areg, locMap, vmap, fr, null, dataMap, __th_1);
    return xaBeX64Emit([23n, areg, t0], __th_2);
  })();
  const st5 = ((al_truthy(dispImmOk) && (!(dispVal === 0n))) ? xaBeX64Emit([11n, areg, dispVal], st4) : st4);
  return xaBeX64Emit([2n, t0, 5n, tmp1], st5);
}

/** Extract an optional disp32 displacement for x86-64 SIB addressing, or nil if dynamic/out-of-range. */
function xaBeX64SibDispVal(opDisp) {
  if ((opDisp === null)) {
    return 0n;
  } else if ((al_eq(xaAirVOpTag(opDisp), sym("imm-i")) && al_truthy(xaBeX64I32Fits(xaAirVOpArg1(opDisp))))) {
    return xaAirVOpArg1(opDisp);
  } else {
    return null;
  }
}

/** Extract an immediate index scale factor (default 8 when omitted), or -1 if dynamic. */
function xaBeX64ImmScale(opSc) {
  if ((opSc === null)) {
    return 8n;
  } else if (al_eq(xaAirVOpTag(opSc), sym("imm-i"))) {
    return xaAirVOpArg1(opSc);
  } else {
    return -1n;
  }
}

/** Verify base/index GPRs are valid for direct x86-64 SIB encoding (rejecting r11 scratch and rsp/r12 index). */
function xaBeX64SibRegsOkP(bg, ig) {
  return (
    al_bool((bg >= 0n)) &&
    (
      al_bool((!(bg === 11n))) &&
      (al_bool((ig >= 0n)) && (al_bool((!(ig === 11n))) && al_bool((!((ig & 7n) === 4n)))))
    )
  );
}

/** Lower indexed l.loadx using direct x86-64 SIB loads (scales 1/4/8) when legal, else clean address calc. */
function xaBeX64EmitLoadxEx(dstXloc, args, dty, zextP, locMap, vmap, fr, dataMap, st) {
  const hasTy = (pairp(args) && al_eq(xaAirVOpTag(head(args)), sym("imm-type")));
  const mty = String((al_truthy(hasTy) ? xaAirVOpArg1(head(args)) : dty));
  const rem = (al_truthy(hasTy) ? tail(args) : args);
  const opBase = nth(0n, rem);
  const opIdx = nth(1n, rem);
  const nrem = xaListLen(rem);
  const opSc = ((nrem >= 3n) ? nth(2n, rem) : null);
  const opDisp = ((nrem >= 4n) ? nth(3n, rem) : null);
  const dg = xaBeX64OpGprId(dstXloc);
  const bg = (
    al_eq(xaAirVOpTag(opBase), sym("var"))
      ? xaBeX64OpGprId(xaBeX64VregLoc(xaAirVOpArg1(opBase), locMap, vmap, fr))
      : -1n
  );
  const ig = (
    al_eq(xaAirVOpTag(opIdx), sym("var"))
      ? xaBeX64OpGprId(xaBeX64VregLoc(xaAirVOpArg1(opIdx), locMap, vmap, fr))
      : -1n
  );
  const scVal = xaBeX64ImmScale(opSc);
  const dispVal = xaBeX64SibDispVal(opDisp);
  const sibBoth = xaBeX64SibRegsOkP(bg, ig);
  const sibLoadIdx = (
    al_bool((!al_truthy(sibBoth))) &&
    (al_bool((bg >= 0n)) && (al_bool((!(bg === 11n))) && al_bool((ig < 0n))))
  );
  const sibLoadBase = (
    al_bool((!al_truthy(sibBoth))) &&
    (
      al_bool((bg < 0n)) &&
      (al_bool((ig >= 0n)) && (al_bool((!(ig === 11n))) && al_bool((!((ig & 7n) === 4n)))))
    )
  );
  const sibOk = (
    (!(dispVal === null))
      ? (al_truthy(sibBoth) ? sibBoth : (al_truthy(sibLoadIdx) ? sibLoadIdx : sibLoadBase))
      : null
  );
  const sibB = (al_truthy(sibLoadBase) ? 11n : bg);
  const sibI = (al_truthy(sibLoadIdx) ? 11n : ig);
  if ((al_truthy(sibOk) &&
    (scVal === 8n) &&
    (al_equal(mty, "i64") || al_equal(mty, "val") || al_equal(mty, "ptr")))) {
    const rd = ((dg >= 0n) ? dg : 11n);
    const st0 = (al_truthy(sibLoadIdx) ? xaBeX64LoadOpGpr(opIdx, 11n, locMap, vmap, fr, null, dataMap, st) : (al_truthy(sibLoadBase) ? xaBeX64LoadOpGpr(opBase, 11n, locMap, vmap, fr, null, dataMap, st) : st));
    const __th_1 = st0;
    const __th_2 = xaBeX64Emit(((dispVal === 0n) ? [44n, rd, sibB, sibI] : [44n, rd, sibB, sibI, dispVal]), __th_1);
    return xaBeX64StoreGpr(dstXloc, rd, __th_2);
  } else if ((al_truthy(sibOk) && (scVal === 4n) && al_equal(mty, "i32"))) {
    const rd = ((dg >= 0n) ? dg : 11n);
    const opc = (al_truthy(zextP) ? 42n : 120n);
    const st0 = (al_truthy(sibLoadIdx) ? xaBeX64LoadOpGpr(opIdx, 11n, locMap, vmap, fr, null, dataMap, st) : (al_truthy(sibLoadBase) ? xaBeX64LoadOpGpr(opBase, 11n, locMap, vmap, fr, null, dataMap, st) : st));
    const __th_1 = st0;
    const __th_2 = xaBeX64Emit(((dispVal === 0n) ? [opc, rd, sibB, sibI] : [opc, rd, sibB, sibI, dispVal]), __th_1);
    return xaBeX64StoreGpr(dstXloc, rd, __th_2);
  } else if ((al_truthy(sibOk) && (scVal === 1n) && al_equal(mty, "i8"))) {
    const rd = ((dg >= 0n) ? dg : 11n);
    const st0 = (al_truthy(sibLoadIdx) ? xaBeX64LoadOpGpr(opIdx, 11n, locMap, vmap, fr, null, dataMap, st) : (al_truthy(sibLoadBase) ? xaBeX64LoadOpGpr(opBase, 11n, locMap, vmap, fr, null, dataMap, st) : st));
    if (al_truthy(zextP)) {
      const __th_1 = st0;
      const __th_2 = xaBeX64Emit(((dispVal === 0n) ? [40n, rd, sibB, sibI] : [40n, rd, sibB, sibI, dispVal]), __th_1);
      return xaBeX64StoreGpr(dstXloc, rd, __th_2);
    } else {
      const __th_1 = st0;
      const __th_2 = xaBeX64Emit(((dispVal === 0n) ? [40n, rd, sibB, sibI] : [40n, rd, sibB, sibI, dispVal]), __th_1);
      const __th_3 = xaBeX64WrapRegWidth(rd, "i8", true, __th_2);
      return xaBeX64StoreGpr(dstXloc, rd, __th_3);
    }
  } else if ((al_truthy(sibOk) && (scVal === 1n) && al_equal(mty, "b1") && (dg >= 0n))) {
    const st0 = (al_truthy(sibLoadIdx) ? xaBeX64LoadOpGpr(opIdx, 11n, locMap, vmap, fr, null, dataMap, st) : (al_truthy(sibLoadBase) ? xaBeX64LoadOpGpr(opBase, 11n, locMap, vmap, fr, null, dataMap, st) : st));
    const __th_1 = st0;
    const __th_2 = xaBeX64Emit(((dispVal === 0n) ? [40n, dg, sibB, sibI] : [40n, dg, sibB, sibI, dispVal]), __th_1);
    const __th_3 = xaBeX64Emit([28n, dg, dg], __th_2);
    const __th_4 = xaBeX64Emit([140n, "ne", dg], __th_3);
    return xaBeX64Emit([141n, dg], __th_4);
  } else {
    const useT0 = (
      al_bool((dg < 0n)) &&
      (al_bool((!(al_equal(mty, "f64")))) && al_bool((!(al_equal(mty, "f32")))))
    );
    const areg = (al_truthy(useT0) ? xaBeX64PickGprTemp(null) : 11n);
    const tmp0 = xaBeX64FrTmp0(fr);
    const st0 = (al_truthy(useT0) ? xaBeX64Emit([3n, 5n, tmp0, areg], st) : st);
    const st1 = xaBeX64EmitIdxAddrClean(areg, opBase, opIdx, opSc, opDisp, locMap, vmap, fr, dataMap, st0);
    const st2 = ((al_truthy(zextP) && al_equal(mty, "i8")) ? (() => {
      const rd = ((dg >= 0n) ? dg : 11n);
      const __th_1 = st1;
      const __th_2 = xaBeX64Emit([38n, rd, areg, 0n], __th_1);
      return xaBeX64StoreGpr(dstXloc, rd, __th_2);
    })() : ((al_truthy(zextP) && al_equal(mty, "i32")) ? (() => {
      const rd = ((dg >= 0n) ? dg : 11n);
      const __th_1 = st1;
      const __th_2 = xaBeX64Emit([135n, rd, areg, 0n], __th_1);
      return xaBeX64StoreGpr(dstXloc, rd, __th_2);
    })() : (al_equal(mty, "i16") ? xaBeX64LoadI16Safe(dstXloc, areg, 0n, fr, st1) : xaBeX64LoadFromMem(dstXloc, mty, areg, 0n, fr, st1))));
    if (al_truthy(useT0)) {
      return xaBeX64Emit([2n, areg, 5n, tmp0], st2);
    } else {
      return st2;
    }
  }
}

/** Lower indexed `l.loadx` without forced zero-extension via `xa-be-x64-emit-loadx-ex`. */
function xaBeX64EmitLoadx(dstXloc, args, dty, locMap, vmap, fr, dataMap, st) {
  return xaBeX64EmitLoadxEx(dstXloc, args, dty, null, locMap, vmap, fr, dataMap, st);
}

/** Lower indexed l.storex using direct x86-64 SIB stores (scales 1/4/8) when legal, else clean address calc. */
function xaBeX64EmitStorex(args, valtbl, locMap, vmap, fr, dataMap, st) {
  const hasTy = (pairp(args) && al_eq(xaAirVOpTag(head(args)), sym("imm-type")));
  const rem = (al_truthy(hasTy) ? tail(args) : args);
  const opBase = nth(0n, rem);
  const opIdx = nth(1n, rem);
  const nrem = xaListLen(rem);
  const opVal = head(reverse(rem));
  const vty = xaAirVOpType(opVal, valtbl);
  const mty = String((al_truthy(hasTy) ? xaAirVOpArg1(head(args)) : ((!(vty === null)) ? vty : "i64")));
  const opSc = ((nrem >= 4n) ? nth(2n, rem) : null);
  const opDisp = ((nrem >= 5n) ? nth(3n, rem) : null);
  const vVarP = al_eq(xaAirVOpTag(opVal), sym("var"));
  const vXloc = (al_truthy(vVarP) ? xaBeX64VregLoc(xaAirVOpArg1(opVal), locMap, vmap, fr) : null);
  const vg = (al_truthy(vVarP) ? xaBeX64OpGprId(vXloc) : -1n);
  const bg = (
    al_eq(xaAirVOpTag(opBase), sym("var"))
      ? xaBeX64OpGprId(xaBeX64VregLoc(xaAirVOpArg1(opBase), locMap, vmap, fr))
      : -1n
  );
  const ig = (
    al_eq(xaAirVOpTag(opIdx), sym("var"))
      ? xaBeX64OpGprId(xaBeX64VregLoc(xaAirVOpArg1(opIdx), locMap, vmap, fr))
      : -1n
  );
  const scVal = xaBeX64ImmScale(opSc);
  const dispVal = xaBeX64SibDispVal(opDisp);
  const sibBoth = xaBeX64SibRegsOkP(bg, ig);
  const sibLoadIdx = (
    al_bool((!al_truthy(sibBoth))) &&
    (
      al_bool((bg >= 0n)) &&
      (
        al_bool((!(bg === 11n))) &&
        (al_bool((ig < 0n)) && (al_bool((vg >= 0n)) && al_bool((!(vg === 11n)))))
      )
    )
  );
  const sibLoadBase = (
    al_bool((!al_truthy(sibBoth))) &&
    (
      al_bool((bg < 0n)) &&
      (
        al_bool((ig >= 0n)) &&
        (
          al_bool((!(ig === 11n))) &&
          (al_bool((!((ig & 7n) === 4n))) && (al_bool((vg >= 0n)) && al_bool((!(vg === 11n)))))
        )
      )
    )
  );
  const sibOk = (
    (!(dispVal === null))
      ? (al_truthy(sibBoth) ? sibBoth : (al_truthy(sibLoadIdx) ? sibLoadIdx : sibLoadBase))
      : null
  );
  const sibOp = ((al_truthy(sibOk) &&
    (scVal === 8n) &&
    (al_equal(mty, "i64") || al_equal(mty, "val") || al_equal(mty, "ptr"))) ? 45n : ((al_truthy(sibOk) && (scVal === 4n) && al_equal(mty, "i32")) ? 43n : ((al_truthy(sibOk) && (scVal === 1n) && al_equal(mty, "i8")) ? 41n : 0n)));
  if ((sibOp > 0n)) {
    if (al_truthy(sibLoadIdx)) {
      const __th_1 = st;
      const __th_2 = xaBeX64LoadOpGpr(opIdx, 11n, locMap, vmap, fr, null, dataMap, __th_1);
      return xaBeX64Emit(((dispVal === 0n) ? [sibOp, bg, 11n, vg] : [sibOp, bg, 11n, vg, dispVal]), __th_2);
    } else if (al_truthy(sibLoadBase)) {
      const __th_1 = st;
      const __th_2 = xaBeX64LoadOpGpr(opBase, 11n, locMap, vmap, fr, null, dataMap, __th_1);
      return xaBeX64Emit(((dispVal === 0n) ? [sibOp, 11n, ig, vg] : [sibOp, 11n, ig, vg, dispVal]), __th_2);
    } else if ((vg >= 0n)) {
      return xaBeX64Emit(((dispVal === 0n) ? [sibOp, bg, ig, vg] : [sibOp, bg, ig, vg, dispVal]), st);
    } else {
      const __th_1 = st;
      const __th_2 = xaBeX64LoadOpGpr(opVal, 11n, locMap, vmap, fr, null, dataMap, __th_1);
      return xaBeX64Emit(((dispVal === 0n) ? [sibOp, bg, ig, 11n] : [sibOp, bg, ig, 11n, dispVal]), __th_2);
    }
  } else {
    const areg = xaBeX64PickGprTemp(((vg >= 0n) ? [vg] : null));
    const tmp0 = xaBeX64FrTmp0(fr);
    const __th_1 = st;
    const __th_2 = xaBeX64Emit([3n, 5n, tmp0, areg], __th_1);
    const __th_3 = xaBeX64EmitIdxAddrClean(areg, opBase, opIdx, opSc, opDisp, locMap, vmap, fr, dataMap, __th_2);
    const __th_4 = xaBeX64StoreToMem(mty, areg, 0n, opVal, null, locMap, vmap, fr, dataMap, __th_3);
    return xaBeX64Emit([2n, areg, 5n, tmp0], __th_4);
  }
}

/**
 * Lower l.store.wb: store the value, fast-skip fixnums/nil and nursery-only writes with no
 * active arena, and call rt_rem_slot only for old-gen or arena-active heap pointer writes.
 */
function xaBeX64EmitStoreWb(args, locMap, vmap, fr, dataMap, st) {
  const hasTy = (pairp(args) && al_eq(xaAirVOpTag(head(args)), sym("imm-type")));
  const rem = (al_truthy(hasTy) ? tail(args) : args);
  const opBase = nth(0n, rem);
  const opOff = nth(1n, rem);
  const opVal = nth(2n, rem);
  const vVarP = al_eq(xaAirVOpTag(opVal), sym("var"));
  const vg = (al_truthy(vVarP) ? xaBeX64OpGprId(xaBeX64VregLoc(xaAirVOpArg1(opVal), locMap, vmap, fr)) : -1n);
  const tmp0 = xaBeX64FrTmp0(fr);
  const lskipR = xaBeX64NewLbl(".Lwbs_", st);
  const lskip = head(lskipR);
  const lcallR = xaBeX64NewLbl(".Lwbc_", tail(lskipR));
  const lcall = head(lcallR);
  const st0 = tail(lcallR);
  const st1 = (
    (vg === 7n)
      ? (() => {
        const __th_1 = st0;
        const __th_2 = xaBeX64Emit([3n, 5n, tmp0, 7n], __th_1);
        const __th_3 = xaBeX64EmitAddrAdd(7n, opBase, opOff, locMap, vmap, fr, dataMap, __th_2);
        return xaBeX64Emit([2n, 6n, 5n, tmp0], __th_3);
      })()
      : (() => {
        const __th_1 = st0;
        const __th_2 = xaBeX64EmitAddrAdd(7n, opBase, opOff, locMap, vmap, fr, dataMap, __th_1);
        return xaBeX64LoadOpGpr(opVal, 6n, locMap, vmap, fr, null, dataMap, __th_2);
      })()
  );
  const __th_1 = st1;
  const __th_2 = xaBeX64Emit([3n, 7n, 0n, 6n], __th_1);
  const __th_3 = xaBeX64Emit([1n, 0n, 6n], __th_2);
  const __th_4 = xaBeX64Emit([31n, 0n, 7n], __th_3);
  const __th_5 = xaBeX64Emit([5n, "e", lskip], __th_4);
  const __th_6 = xaBeX64Emit([10n, 0n, 7n], __th_5);
  const __th_7 = xaBeX64Emit([5n, "e", lskip], __th_6);
  const __th_8 = xaBeX64Emit([70n, 10n, 16n], __th_7);
  const __th_9 = xaBeX64Emit([1n, 11n, 7n], __th_8);
  const __th_10 = xaBeX64Emit([24n, 11n, 10n], __th_9);
  const __th_11 = xaBeX64Emit([70n, 10n, 32n], __th_10);
  const __th_12 = xaBeX64Emit([22n, 11n, 10n], __th_11);
  const __th_13 = xaBeX64Emit([5n, "ae", lcall], __th_12);
  const __th_14 = xaBeX64Emit([70n, 10n, 65496n], __th_13);
  const __th_15 = xaBeX64Emit([28n, 10n, 10n], __th_14);
  const __th_16 = xaBeX64Emit([5n, "ne", lcall], __th_15);
  const __th_17 = xaBeX64Emit([0n, lskip], __th_16);
  const __th_18 = xaBeX64EmitCold([0n, lcall], __th_17);
  const __th_19 = xaBeX64EmitCold([9n, "rt_rem_slot"], __th_18);
  return xaBeX64EmitCold([7n, lskip], __th_19);
}

/** Indexes the RA cold-safepoint save plan by linear instruction position. */
function xaBeX64SavePlanMap(plan, m) {
  if ((plan === null)) {
    return m;
  } else {
    return xaBeX64SavePlanMap(tail(plan), mapPut(m, head(head(plan)), tail(head(plan))));
  }
}

/** Save pairs `((reg save-loc rk) ...)` the RA planned for the cold safepoint at linear position `ipos`, or nil. */
function xaBeX64CspSaves(ctx, ipos) {
  if ((al_len(ctx) > 11n)) {
    return (al_at(ctx, 11n)).get(ipos);
  } else {
    return null;
  }
}

/** Highest raw save slot index in the pairs of one save-plan position, at least `mx`. */
function xaBeX64PairsMaxRaw(pairs, mx) {
  if ((pairs === null)) {
    return mx;
  } else if (al_truthy(xaAirRaRawSlotP(nth(1n, head(pairs))))) {
    return xaBeX64PairsMaxRaw(tail(pairs), xaBeX64Max2(mx, nth(1n, nth(1n, head(pairs)))));
  } else {
    return xaBeX64PairsMaxRaw(tail(pairs), mx);
  }
}

/** Highest raw save slot index of a cold-safepoint save plan, at least `mx` (the frame must lay those slots out). */
function xaBeX64PlanMaxRaw(plan, mx) {
  if ((plan === null)) {
    return mx;
  } else {
    return xaBeX64PlanMaxRaw(tail(plan), xaBeX64PairsMaxRaw(tail(head(plan)), mx));
  }
}

/**
 * Emit, on the cold path before the slow call's argument setup, the stores of every register a cold safepoint must
 * preserve into its save slot (GPRs by mov, FP values by movsd).
 */
function xaBeX64EmitCspSavesCold(saves, fr, st) {
  if ((saves === null)) {
    return st;
  } else {
    const sv = head(saves);
    const rx = xaBeX64ResolveLoc(nth(0n, sv), fr);
    const sx = xaBeX64ResolveLoc(nth(1n, sv), fr);
    return xaBeX64EmitCspSavesCold(tail(saves), fr, xaBeX64EmitCold((al_eq(head(rx), sym("xmm")) ? [96n, 5n, tail(sx), tail(rx)] : [3n, 5n, tail(sx), tail(rx)]), st));
  }
}

/**
 * Emit, on the cold path right after the slow call, the reloads of the saved registers; each GC save slot is then
 * reset to nil so no stale root outlives the call.
 */
function xaBeX64EmitCspRestoresCold(saves, fr, st) {
  if ((saves === null)) {
    return st;
  } else {
    const sv = head(saves);
    const rx = xaBeX64ResolveLoc(nth(0n, sv), fr);
    const sx = xaBeX64ResolveLoc(nth(1n, sv), fr);
    const st1 = xaBeX64EmitCold((al_eq(head(rx), sym("xmm")) ? [95n, tail(rx), 5n, tail(sx)] : [2n, tail(rx), 5n, tail(sx)]), st);
    return xaBeX64EmitCspRestoresCold(tail(saves), fr, (al_truthy(xaAirRaGcSlotP(nth(1n, sv))) ? xaBeX64EmitCold([142n, 5n, tail(sx), 7n], st1) : st1));
  }
}

/** Store a newly allocated object's 64-bit header word at `[r-dst + 0]`, using an immediate store when it fits in i32. */
function xaBeX64EmitAllocHdr(rDst, hdr, st) {
  if (al_truthy(xaBeX64I32Fits(hdr))) {
    return xaBeX64Emit([142n, rDst, 0n, hdr], st);
  } else {
    const __th_1 = st;
    const __th_2 = xaBeX64Emit([4n, 11n, hdr], __th_1);
    return xaBeX64Emit([3n, rDst, 0n, 11n], __th_2);
  }
}

/**
 * Emit fast bump-pointer allocation (r12/r13) for constant 8B-aligned sizes, supporting
 * batched nursery checks (alloc-batch-total / alloc-batch-member) and cold rt_alloc fallback.
 */
function xaBeX64EmitAllocConstFast(dstXloc, n, ntot, hdr, batchMemberP, saves, fr, st) {
  const dg = xaBeX64OpGprId(dstXloc);
  const rDst = ((dg >= 0n) ? dg : 0n);
  if (al_truthy(batchMemberP)) {
    const __th_1 = st;
    const __th_2 = xaBeX64Emit([1n, rDst, 12n], __th_1);
    const __th_3 = xaBeX64Emit([11n, 12n, n], __th_2);
    const __th_4 = xaBeX64EmitAllocHdr(rDst, hdr, __th_3);
    return xaBeX64StoreGpr(dstXloc, rDst, __th_4);
  } else {
    const lslowR = xaBeX64NewLbl(".Lalslow_", st);
    const lslow = head(lslowR);
    const ldoneR = xaBeX64NewLbl(".Laldon_", tail(lslowR));
    const ldone = head(ldoneR);
    const st0 = tail(ldoneR);
    const st1 = (() => {
      const __th_1 = st0;
      const __th_2 = xaBeX64Emit([14n, 11n, 12n, ntot], __th_1);
      const __th_3 = xaBeX64Emit([22n, 11n, 13n], __th_2);
      const __th_4 = xaBeX64Emit([5n, "a", lslow], __th_3);
      const __th_5 = xaBeX64Emit([1n, rDst, 12n], __th_4);
      return xaBeX64Emit(((ntot === n) ? [1n, 12n, 11n] : [11n, 12n, n]), __th_5);
    })();
    const st2 = (() => {
      const __th_1 = st1;
      const __th_2 = xaBeX64EmitCold([0n, lslow], __th_1);
      const __th_3 = xaBeX64EmitCspSavesCold(saves, fr, __th_2);
      const __th_4 = xaBeX64EmitCold([4n, 7n, ntot], __th_3);
      const __th_5 = xaBeX64EmitCold([9n, "rt_alloc"], __th_4);
      return xaBeX64EmitCspRestoresCold(saves, fr, __th_5);
    })();
    const st3 = ((ntot > n) ? xaBeX64EmitCold([14n, 12n, 0n, n], st2) : st2);
    const st4 = ((rDst === 0n) ? st3 : xaBeX64EmitCold([1n, rDst, 0n], st3));
    const st5 = (() => {
      const __th_1 = st4;
      const __th_2 = xaBeX64EmitCold([7n, ldone], __th_1);
      const __th_3 = xaBeX64Emit([0n, ldone], __th_2);
      return xaBeX64EmitAllocHdr(rDst, hdr, __th_3);
    })();
    return xaBeX64StoreGpr(dstXloc, rDst, st5);
  }
}

/**
 * Lower l.alloc and l.alloc.fill: fast const bump path or dynamic size validation/alignment,
 * cold rt_alloc slow path, fill loop, and conditional old-gen/arena write-barrier recording.
 */
function xaBeX64EmitAlloc(dstXloc, args, attrs, fillP, valtbl, locMap, vmap, fr, dataMap, saves, st) {
  const opSz = nth(0n, args);
  const opHdr = nth(1n, args);
  const szImmP = (al_eq(xaAirVOpTag(opSz), sym("imm-i")) ? xaBeX64I32Fits(xaAirVOpArg1(opSz)) : null);
  const immRawSz = (al_truthy(szImmP) ? xaAirVOpArg1(opSz) : 0n);
  const immOob = (al_truthy(szImmP) ? (al_bool((immRawSz < 0n)) || al_bool((immRawSz > 536870912n))) : null);
  const immEffSz = (
    (al_truthy(szImmP) && (!al_truthy(immOob)))
      ? (() => {
        const a = xaBeX64AlignUp(immRawSz, 8n);
        if ((a < 8n)) {
          return 8n;
        } else {
          return a;
        }
      })()
      : 0n
  );
  const constFastP = (
    (!al_truthy(fillP))
      ? (
        al_truthy(szImmP)
          ? (
            al_bool((!al_truthy(immOob))) &&
            (
              al_bool((immRawSz > 0n)) &&
              (al_bool((al_mod(immRawSz, 8n) === 0n)) && al_eq(xaAirVOpTag(opHdr), sym("imm-i")))
            )
          )
          : null
      )
      : null
  );
  if (al_truthy(constFastP)) {
    const batchMemberP = xaBeX64AttrFlagP(attrs, "alloc-batch-member");
    const btH = xaAirVGetAttr(attrs, "alloc-batch-total");
    const ntot = (
      ((!(btH === null)) && numberp(tail(btH)) && (tail(btH) >= immEffSz) && (tail(btH) <= 32768n))
        ? tail(btH)
        : immEffSz
    );
    return xaBeX64EmitAllocConstFast(dstXloc, immEffSz, ntot, xaAirVOpArg1(opHdr), batchMemberP, saves, fr, st);
  } else {
    const opFill = (al_truthy(fillP) ? nth(2n, args) : null);
    const valFillP = (
      al_truthy(fillP)
        ? (() => {
          const ft = xaAirVOpTag(opFill);
          if (al_eq(ft, sym("var"))) {
            const fty = xaAirVOpType(opFill, valtbl);
            return (al_bool((fty === null)) || al_equal(String(fty), "val"));
          } else {
            return (
              al_eq(ft, sym("imm-nil")) ||
              (
                al_eq(ft, sym("imm-t")) ||
                (
                  al_eq(ft, sym("imm-sym")) ||
                  (al_eq(ft, sym("imm-str")) || (al_eq(ft, sym("imm-data")) || al_eq(ft, sym("imm-quote"))))
                )
              )
            );
          }
        })()
        : null
    );
    const lslowR = xaBeX64NewLbl(".Lalslow_", st);
    const lslow = head(lslowR);
    const ldoneR = xaBeX64NewLbl(".Laldon_", tail(lslowR));
    const ldone = head(ldoneR);
    const st0 = tail(ldoneR);
    const tmp0 = xaBeX64FrTmp0(fr);
    const tmp1 = xaBeX64FrTmp1(fr);
    const tmp2 = xaBeX64FrTmp2(fr);
    const tmp3 = xaBeX64FrTmp3(fr);
    const fillStageOff = xaBeX64StageSlotOff(fr, 0n);
    const fillSlot = (al_truthy(valFillP) ? fillStageOff : tmp2);
    const st1 = (() => {
      const __th_1 = st0;
      const __th_2 = xaBeX64LoadOpGpr(opSz, 11n, locMap, vmap, fr, null, dataMap, __th_1);
      const __th_3 = xaBeX64Emit([3n, 5n, tmp0, 11n], __th_2);
      const __th_4 = xaBeX64LoadOpGpr(opHdr, 11n, locMap, vmap, fr, null, dataMap, __th_3);
      return xaBeX64Emit([3n, 5n, tmp1, 11n], __th_4);
    })();
    const st2a = (
      al_truthy(fillP)
        ? (() => {
          const __th_1 = st1;
          const __th_2 = xaBeX64LoadOpGpr(opFill, 11n, locMap, vmap, fr, valFillP, dataMap, __th_1);
          return xaBeX64Emit([3n, 5n, fillSlot, 11n], __th_2);
        })()
        : st1
    );
    const st2 = (() => {
      const __th_1 = st2a;
      const __th_2 = xaBeX64Emit([2n, 0n, 5n, tmp0], __th_1);
      return xaBeX64Emit([2n, 1n, 5n, tmp1], __th_2);
    })();
    const st3 = (al_truthy(immOob) ? xaBeX64Emit([7n, lslow], st2) : (al_truthy(szImmP) ? (() => {
      const __th_1 = st2;
      const __th_2 = xaBeX64Emit([4n, 11n, immEffSz], __th_1);
      const __th_3 = xaBeX64Emit([3n, 5n, tmp0, 11n], __th_2);
      return xaBeX64Emit([14n, 11n, 12n, immEffSz], __th_3);
    })() : (() => {
      const lnzR = xaBeX64NewLbl(".Laln0_", st2);
      const lnz = head(lnzR);
      const __th_1 = tail(lnzR);
      const __th_2 = xaBeX64Emit([10n, 0n, 536870912n], __th_1);
      const __th_3 = xaBeX64Emit([5n, "a", lslow], __th_2);
      const __th_4 = xaBeX64Emit([10n, 0n, 0n], __th_3);
      const __th_5 = xaBeX64Emit([5n, "g", lnz], __th_4);
      const __th_6 = xaBeX64Emit([4n, 0n, 8n], __th_5);
      const __th_7 = xaBeX64Emit([0n, lnz], __th_6);
      const __th_8 = xaBeX64Emit([11n, 0n, 7n], __th_7);
      const __th_9 = xaBeX64Emit([31n, 0n, -8n], __th_8);
      const __th_10 = xaBeX64Emit([3n, 5n, tmp0, 0n], __th_9);
      const __th_11 = xaBeX64Emit([1n, 11n, 12n], __th_10);
      return xaBeX64Emit([23n, 11n, 0n], __th_11);
    })()));
    const st4 = (
      al_truthy(immOob)
        ? st3
        : (() => {
          const __th_1 = st3;
          const __th_2 = xaBeX64Emit([22n, 11n, 13n], __th_1);
          const __th_3 = xaBeX64Emit([5n, "a", lslow], __th_2);
          const __th_4 = xaBeX64Emit([1n, 0n, 12n], __th_3);
          const __th_5 = xaBeX64Emit([1n, 12n, 11n], __th_4);
          return xaBeX64Emit([3n, 0n, 0n, 1n], __th_5);
        })()
    );
    const st5 = (() => {
      const __th_1 = st4;
      const __th_2 = xaBeX64EmitCold([0n, lslow], __th_1);
      const __th_3 = xaBeX64EmitCspSavesCold(saves, fr, __th_2);
      const __th_4 = xaBeX64EmitCold([2n, 7n, 5n, tmp0], __th_3);
      const __th_5 = xaBeX64EmitCold([9n, "rt_alloc"], __th_4);
      const __th_6 = xaBeX64EmitCspRestoresCold(saves, fr, __th_5);
      const __th_7 = xaBeX64EmitCold([2n, 1n, 5n, tmp1], __th_6);
      const __th_8 = xaBeX64EmitCold([3n, 0n, 0n, 1n], __th_7);
      return xaBeX64EmitCold([7n, ldone], __th_8);
    })();
    const st6 = xaBeX64Emit([0n, ldone], st5);
    if ((!al_truthy(fillP))) {
      return xaBeX64StoreGpr(dstXloc, 0n, st6);
    } else {
      const lloopR = xaBeX64NewLbl(".Lalfill_", st6);
      const lloop = head(lloopR);
      const lfendR = xaBeX64NewLbl(".Lalfdn_", tail(lloopR));
      const lfend = head(lfendR);
      const st7 = (() => {
        const __th_1 = tail(lfendR);
        const __th_2 = xaBeX64Emit([2n, 1n, 5n, tmp0], __th_1);
        const __th_3 = xaBeX64Emit([2n, 2n, 5n, fillSlot], __th_2);
        const __th_4 = xaBeX64Emit([14n, 8n, 0n, 8n], __th_3);
        const __th_5 = xaBeX64Emit([1n, 9n, 0n], __th_4);
        const __th_6 = xaBeX64Emit([23n, 9n, 1n], __th_5);
        const __th_7 = xaBeX64Emit([0n, lloop], __th_6);
        const __th_8 = xaBeX64Emit([22n, 8n, 9n], __th_7);
        const __th_9 = xaBeX64Emit([5n, "ae", lfend], __th_8);
        const __th_10 = xaBeX64Emit([3n, 8n, 0n, 2n], __th_9);
        const __th_11 = xaBeX64Emit([11n, 8n, 8n], __th_10);
        const __th_12 = xaBeX64Emit([7n, lloop], __th_11);
        return xaBeX64Emit([0n, lfend], __th_12);
      })();
      if (((!al_truthy(valFillP)) ||
        (al_eq(xaAirVOpTag(opHdr), sym("imm-i")) &&
          (!(al_truthy(xaAirVHdrKindHasValP(al_mod(xaAirVOpArg1(opHdr), 256n)))))))) {
        return xaBeX64StoreGpr(dstXloc, 0n, st7);
      } else {
        const lwbR = xaBeX64NewLbl(".Lalwb_", st7);
        const lwb = head(lwbR);
        const lwbnR = xaBeX64NewLbl(".Lalwbn_", tail(lwbR));
        const lwbn = head(lwbnR);
        const lwbdnR = xaBeX64NewLbl(".Lalwbdn_", tail(lwbnR));
        const lwbdn = head(lwbdnR);
        const lskipR = xaBeX64NewLbl(".Lalwbsk_", tail(lwbdnR));
        const lskip = head(lskipR);
        const wbStart = (
          (al_eq(xaAirVOpTag(opHdr), sym("imm-i")) && (al_mod(xaAirVOpArg1(opHdr), 256n) === 104n))
            ? 16n
            : 8n
        );
        const st8 = (() => {
          const __th_1 = tail(lskipR);
          const __th_2 = xaBeX64Emit([1n, 11n, 2n], __th_1);
          const __th_3 = xaBeX64Emit([31n, 11n, 7n], __th_2);
          const __th_4 = xaBeX64Emit([5n, "e", lskip], __th_3);
          const __th_5 = xaBeX64Emit([10n, 11n, 7n], __th_4);
          const __th_6 = xaBeX64Emit([5n, "e", lskip], __th_5);
          const __th_7 = xaBeX64Emit([70n, 8n, 16n], __th_6);
          const __th_8 = xaBeX64Emit([1n, 11n, 0n], __th_7);
          const __th_9 = xaBeX64Emit([24n, 11n, 8n], __th_8);
          const __th_10 = xaBeX64Emit([70n, 8n, 32n], __th_9);
          const __th_11 = xaBeX64Emit([22n, 11n, 8n], __th_10);
          const __th_12 = xaBeX64Emit([5n, "ae", lwb], __th_11);
          const __th_13 = xaBeX64Emit([70n, 11n, 65496n], __th_12);
          const __th_14 = xaBeX64Emit([28n, 11n, 11n], __th_13);
          const __th_15 = xaBeX64Emit([5n, "ne", lwb], __th_14);
          const __th_16 = xaBeX64Emit([7n, lskip], __th_15);
          const __th_17 = xaBeX64Emit([0n, lwb], __th_16);
          const __th_18 = xaBeX64Emit([3n, 5n, tmp1, 0n], __th_17);
          const __th_19 = xaBeX64Emit([14n, 8n, 0n, wbStart], __th_18);
          const __th_20 = xaBeX64Emit([3n, 5n, tmp2, 8n], __th_19);
          const __th_21 = xaBeX64Emit([3n, 5n, tmp3, 9n], __th_20);
          const __th_22 = xaBeX64Emit([0n, lwbn], __th_21);
          const __th_23 = xaBeX64Emit([2n, 8n, 5n, tmp2], __th_22);
          const __th_24 = xaBeX64Emit([2n, 9n, 5n, tmp3], __th_23);
          const __th_25 = xaBeX64Emit([22n, 8n, 9n], __th_24);
          const __th_26 = xaBeX64Emit([5n, "ae", lwbdn], __th_25);
          const __th_27 = xaBeX64Emit([1n, 7n, 8n], __th_26);
          const __th_28 = xaBeX64Emit([2n, 6n, 5n, fillStageOff], __th_27);
          const __th_29 = xaBeX64Emit([9n, "rt_rem_slot"], __th_28);
          const __th_30 = xaBeX64Emit([2n, 8n, 5n, tmp2], __th_29);
          const __th_31 = xaBeX64Emit([11n, 8n, 8n], __th_30);
          const __th_32 = xaBeX64Emit([3n, 5n, tmp2, 8n], __th_31);
          const __th_33 = xaBeX64Emit([7n, lwbn], __th_32);
          const __th_34 = xaBeX64Emit([0n, lwbdn], __th_33);
          const __th_35 = xaBeX64Emit([2n, 0n, 5n, tmp1], __th_34);
          const __th_36 = xaBeX64Emit([0n, lskip], __th_35);
          const __th_37 = xaBeX64Emit([4n, 11n, 7n], __th_36);
          return xaBeX64Emit([3n, 5n, fillStageOff, 11n], __th_37);
        })();
        return xaBeX64StoreGpr(dstXloc, 0n, st8);
      }
    }
  }
}

/** Populate a newly allocated closure's captured environment slots via rt_rem_slot write barriers. */
function xaBeX64EmitFillCloEnv(envs, idx, fr, st) {
  if ((envs === null)) {
    return st;
  } else {
    const cloOff = xaBeX64StageSlotOff(fr, 0n);
    const envOff = xaBeX64StageSlotOff(fr, al_wrap((idx + 1n)));
    const slotOff = al_wrap((36n + al_wrap((8n * idx))));
    return xaBeX64EmitFillCloEnv(tail(envs), al_wrap((idx + 1n)), fr, (() => {
      const __th_1 = st;
      const __th_2 = xaBeX64Emit([2n, 7n, 5n, cloOff], __th_1);
      const __th_3 = xaBeX64Emit([14n, 7n, 7n, slotOff], __th_2);
      const __th_4 = xaBeX64Emit([2n, 6n, 5n, envOff], __th_3);
      return xaBeX64Emit([9n, "rt_rem_slot"], __th_4);
    })());
  }
}

/** Store argument operands sequentially into GC-rooted staging slots before a safepoint call. */
function xaBeX64StageArgsLoop(args, idx, baseSlot, locMap, vmap, fr, dataMap, st) {
  if ((args === null)) {
    return st;
  } else {
    const off = xaBeX64GcSlotOff(al_wrap((baseSlot + idx)));
    return xaBeX64StageArgsLoop(tail(args), al_wrap((idx + 1n)), baseSlot, locMap, vmap, fr, dataMap, xaBeX64MoveOpToXloc(cons(sym("mem"), off), head(args), locMap, vmap, fr, null, dataMap, st));
  }
}

/** Stage arguments `a0..a{k-1}` in reverse GC-slot order so [argv_ptr + 8*j] is ascending! */
function xaBeX64StageArgvLoop(args, j, argc, fr, locMap, vmap, dataMap, st) {
  if ((args === null)) {
    return st;
  } else {
    const off = xaBeX64GcSlotOff(al_wrap((xaBeX64FrStageStart(fr) + al_wrap((al_wrap((argc - 1n)) - j)))));
    return xaBeX64StageArgvLoop(tail(args), al_wrap((j + 1n)), argc, fr, locMap, vmap, dataMap, xaBeX64MoveOpToXloc(cons(sym("mem"), off), head(args), locMap, vmap, fr, null, dataMap, st));
  }
}

/** Overwrite used GC staging slots with tagged nil (7) after a call so dead pointers are not retained. */
function xaBeX64ScrubStageSlots(cnt, fr, st) {
  if ((cnt <= 0n)) {
    return st;
  } else if ((cnt === 1n)) {
    return xaBeX64Emit([142n, 5n, xaBeX64StageSlotOff(fr, 0n), 7n], st);
  } else {
    const st1 = xaBeX64Emit([4n, 11n, 7n], st);
    return xaBeX64ScrubStageSlotsLoop(0n, cnt, fr, st1);
  }
}

/** Tail-recursive loop storing tagged nil (r11=7) into each staged GC slot. */
function xaBeX64ScrubStageSlotsLoop(idx, cnt, fr, st) {
  if ((idx >= cnt)) {
    return st;
  } else {
    const off = xaBeX64StageSlotOff(fr, idx);
    return xaBeX64ScrubStageSlotsLoop(al_wrap((idx + 1n)), cnt, fr, xaBeX64Emit([3n, 5n, off, 11n], st));
  }
}

/**
 * Lower h.clo.new: load static closure pointer (tag 4) when 0 captures, else stage captures,
 * allocate via rt_alloc_clo, fill env slots with write barriers, and scrub staging slots.
 */
function xaBeX64EmitCloNew(dstXloc, args, fnLblMap, locMap, vmap, fr, dataMap, st) {
  const fname = xaAirVCalleeName(args);
  const envs = tail(args);
  const nenv = xaListLen(envs);
  if ((nenv === 0n)) {
    const clbl = xaBeX64CloLbl(fname, fnLblMap);
    if ((clbl === null)) {
      throw new Error(("Unknown builtin closure: " + fname));
    } else {
      const rD = ((xaBeX64OpGprId(dstXloc) >= 0n) ? xaBeX64OpGprId(dstXloc) : 11n);
      const __th_1 = st;
      const __th_2 = xaBeX64Emit([15n, rD, clbl], __th_1);
      const __th_3 = xaBeX64Emit([11n, rD, 4n], __th_2);
      return xaBeX64StoreGpr(dstXloc, rD, __th_3);
    }
  } else {
    const flbl = xaBeX64FnLbl(fname, fnLblMap);
    const fh = ((fnLblMap === null) ? null : fnLblMap.get(fname));
    const arity = ((fh === null) ? 0n : nth(2n, fh));
    const cloOff = xaBeX64StageSlotOff(fr, 0n);
    const st1 = xaBeX64StageArgsLoop(envs, 1n, xaBeX64FrStageStart(fr), locMap, vmap, fr, dataMap, st);
    const __th_1 = (() => {
      const __th_1 = st1;
      const __th_2 = xaBeX64Emit([15n, 7n, flbl], __th_1);
      const __th_3 = xaBeX64Emit([4n, 6n, arity], __th_2);
      const __th_4 = xaBeX64Emit([4n, 2n, nenv], __th_3);
      const __th_5 = xaBeX64Emit([4n, 1n, 7n], __th_4);
      const __th_6 = xaBeX64Emit([9n, "rt_alloc_clo"], __th_5);
      return xaBeX64Emit([3n, 5n, cloOff, 0n], __th_6);
    })();
    const __th_2 = xaBeX64EmitFillCloEnv(envs, 0n, fr, __th_1);
    const __th_3 = xaBeX64LoadGpr(cons(sym("mem"), cloOff), 0n, __th_2);
    const __th_4 = xaBeX64ScrubStageSlots(al_wrap((1n + nenv)), fr, __th_3);
    return xaBeX64StoreGpr(dstXloc, 0n, __th_4);
  }
}

/** Direct fixed-arg call setup (a0..a5 -> rdi..r9, xmm0..xmm7, overflow -> gs:[512..]) */
function xaBeX64SplitCallArgs(args, gidx, fidx, eidx, vmap, valtbl, locMap, regPairs, immRegs, extras) {
  if ((args === null)) {
    if ((eidx > 1024n)) {
      throw new Error(("x64 call extra-args overflow: max 1024 qwords, got " + String(eidx)));
    } else {
      return [reverse(regPairs), reverse(immRegs), reverse(extras), eidx];
    }
  } else {
    const op = head(args);
    const tag = xaAirVOpTag(op);
    const oty = xaAirVOpType(op, valtbl);
    const rk = xaAirRaRepKind(xaAirRaNormRep(((oty === null) ? "val" : oty)));
    const fpOrSimd = (al_eq(rk, sym("fp")) || al_eq(rk, sym("simd")));
    const simdP = al_eq(rk, sym("simd"));
    const targs = ["rdi", "rsi", "rdx", "rcx", "r8", "r9"];
    const tfp = ["xmm0", "xmm1", "xmm2", "xmm3", "xmm4", "xmm5", "xmm6", "xmm7"];
    if (al_truthy(fpOrSimd)) {
      if ((fidx < 8n)) {
        const dstReg = nth(fidx, tfp);
        if (al_eq(tag, sym("var"))) {
          const loc0 = locMap.get(vmap.get(xaAirVOpArg1(op)));
          const loc = (
            (al_truthy(simdP) && al_truthy(xaAirRaRawSlotP(loc0)))
              ? [sym("simd-slot"), nth(1n, loc0)]
              : loc0
          );
          return xaBeX64SplitCallArgs(tail(args), gidx, al_wrap((fidx + 1n)), eidx, vmap, valtbl, locMap, cons(cons(dstReg, loc), regPairs), immRegs, extras);
        } else {
          return xaBeX64SplitCallArgs(tail(args), gidx, al_wrap((fidx + 1n)), eidx, vmap, valtbl, locMap, regPairs, cons(cons(dstReg, op), immRegs), extras);
        }
      } else if ((!(al_truthy(xaBeX64ExtraArgSlotOkP(eidx, rk))))) {
        throw new Error(("x64 call extra-args overflow at slot " + String(eidx)));
      } else {
        return xaBeX64SplitCallArgs(tail(args), gidx, al_wrap((fidx + 1n)), al_wrap((eidx + (al_truthy(simdP) ? 2n : 1n))), vmap, valtbl, locMap, regPairs, immRegs, cons([eidx, rk, op], extras));
      }
    } else if ((gidx < 6n)) {
      const dstReg = nth(gidx, targs);
      if (al_eq(tag, sym("var"))) {
        const loc = locMap.get(vmap.get(xaAirVOpArg1(op)));
        return xaBeX64SplitCallArgs(tail(args), al_wrap((gidx + 1n)), fidx, eidx, vmap, valtbl, locMap, cons(cons(dstReg, loc), regPairs), immRegs, extras);
      } else {
        return xaBeX64SplitCallArgs(tail(args), al_wrap((gidx + 1n)), fidx, eidx, vmap, valtbl, locMap, regPairs, cons(cons(dstReg, op), immRegs), extras);
      }
    } else {
      if ((!(al_truthy(xaBeX64ExtraArgSlotOkP(eidx, sym("gpr")))))) {
        throw new Error(("x64 call extra-args overflow at slot " + String(eidx)));
      } else {
        return xaBeX64SplitCallArgs(tail(args), al_wrap((gidx + 1n)), fidx, al_wrap((eidx + 1n)), vmap, valtbl, locMap, regPairs, immRegs, cons([eidx, sym("gpr"), op], extras));
      }
    }
  }
}

/** Spill >6 GPR / >8 XMM call arguments into gs:[512..] and publish the qword count in gs:[200]. */
function xaBeX64StoreExtraCallArgs(extras, nQwords, locMap, vmap, fr, dataMap, st) {
  if ((extras === null)) {
    return st;
  } else {
    const __th_1 = st;
    const __th_2 = xaBeX64StoreExtraCallArgsLoop(extras, 0n, 0n, locMap, vmap, fr, dataMap, __th_1);
    return xaBeX64Emit([150n, 200n, nQwords], __th_2);
  }
}

/** Store each overflow call argument into its gs:[512 + 8*idx] slot without clobbering saved t0. */
function xaBeX64StoreExtraCallArgsLoop(extras, t0, tmp0, locMap, vmap, fr, dataMap, st) {
  if ((extras === null)) {
    return st;
  } else {
    const it = head(extras);
    const eidx = nth(0n, it);
    const rk = nth(1n, it);
    const _chk = (
      al_truthy(xaBeX64ExtraArgSlotOkP(eidx, rk))
        ? null
        : (() => { throw new Error(("x64 call extra-args overflow at slot " + String(eidx))); })()
    );
    const op = nth(2n, it);
    const off = al_wrap((512n + al_wrap((8n * eidx))));
    const st1 = (al_eq(rk, sym("simd")) ? (() => {
      const tx = xaBeX64PickXmmTemp(null);
      const tmp1 = xaBeX64FrTmp1(fr);
      const __th_1 = st;
      const __th_2 = xaBeX64Emit([98n, 5n, tmp1, tx], __th_1);
      const __th_3 = xaBeX64LoadOpXmm(op, tx, locMap, vmap, fr, dataMap, __th_2);
      const __th_4 = xaBeX64Emit([70n, 11n, 0n], __th_3);
      const __th_5 = xaBeX64Emit([98n, 11n, off, tx], __th_4);
      return xaBeX64Emit([97n, tx, 5n, tmp1], __th_5);
    })() : (al_eq(rk, sym("fp")) ? (() => {
      const vVarP = al_eq(xaAirVOpTag(op), sym("var"));
      const vxloc = (al_truthy(vVarP) ? xaBeX64VregLoc(xaAirVOpArg1(op), locMap, vmap, fr) : null);
      const vx = (al_truthy(vVarP) ? xaBeX64OpXmmId(vxloc) : -1n);
      if ((vx >= 0n)) {
        const __th_1 = st;
        const __th_2 = xaBeX64Emit([80n, 11n, vx], __th_1);
        return xaBeX64Emit([71n, off, 11n], __th_2);
      } else {
        const __th_1 = st;
        const __th_2 = xaBeX64LoadOpGpr(op, 11n, locMap, vmap, fr, null, dataMap, __th_1);
        return xaBeX64Emit([71n, off, 11n], __th_2);
      }
    })() : (() => {
      const vVarP = al_eq(xaAirVOpTag(op), sym("var"));
      const vg = (al_truthy(vVarP) ? xaBeX64OpGprId(xaBeX64VregLoc(xaAirVOpArg1(op), locMap, vmap, fr)) : -1n);
      if ((vg >= 0n)) {
        return xaBeX64Emit([71n, off, vg], st);
      } else {
        const imm32 = xaBeX64ConstI32IfOk(op, null, dataMap);
        if ((!(imm32 === null))) {
          return xaBeX64Emit([150n, off, imm32], st);
        } else {
          const __th_1 = st;
          const __th_2 = xaBeX64LoadOpGpr(op, 11n, locMap, vmap, fr, null, dataMap, __th_1);
          return xaBeX64Emit([71n, off, 11n], __th_2);
        }
      }
    })()));
    return xaBeX64StoreExtraCallArgsLoop(tail(extras), t0, tmp0, locMap, vmap, fr, dataMap, st1);
  }
}

/** Materialize immediate GPR and XMM call arguments after register-to-register parcopies complete. */
function xaBeX64LoadImmCallArgs(immRegs, locMap, vmap, fr, dataMap, st) {
  if ((immRegs === null)) {
    return st;
  } else {
    const it = head(immRegs);
    const rname = head(it);
    const op = tail(it);
    const gid = xaBeX64GprId(rname);
    if ((gid >= 0n)) {
      return xaBeX64LoadImmCallArgs(tail(immRegs), locMap, vmap, fr, dataMap, xaBeX64LoadConstReg(op, gid, null, dataMap, st));
    } else {
      const xid = xaBeX64XmmId(rname);
      return xaBeX64LoadImmCallArgs(tail(immRegs), locMap, vmap, fr, dataMap, xaBeX64LoadOpXmm(op, xid, locMap, vmap, fr, dataMap, st));
    }
  }
}

/**
 * Set up all arguments for a fixed-arity direct call: overflow args to gs:[512..],
 * cycle-free register parcopy into rdi..r9 / xmm0..xmm7, then immediate loads.
 */
function xaBeX64EmitFixedArgsSetup(args, extraPairs, valtbl, locMap, vmap, fr, dataMap, st) {
  const sp = xaBeX64SplitCallArgs(args, 0n, 0n, 0n, vmap, valtbl, locMap, null, null, null);
  const regPairs = xaAppendFast(nth(0n, sp), extraPairs);
  const immRegs = nth(1n, sp);
  const extras = nth(2n, sp);
  const nQwords = nth(3n, sp);
  const st1 = xaBeX64StoreExtraCallArgs(extras, nQwords, locMap, vmap, fr, dataMap, st);
  const movs = ((regPairs === null) ? null : xaAirRaResolveParcopy(regPairs, "r11"));
  if ((pairp(movs) && al_eq(head(movs), sym("err")))) {
    throw new Error(("Call parcopy error: " + nth(1n, movs)));
  } else {
    const __th_1 = st1;
    const __th_2 = xaBeX64EmitParcopyMovs(movs, fr, __th_1);
    return xaBeX64LoadImmCallArgs(immRegs, locMap, vmap, fr, dataMap, __th_2);
  }
}

/**
 * Receive 1 or multiple return values into dsts
 * Map multi-value return index 0..3 to its x86-64 return GPR (rax, rdx, rcx, r8).
 */
function xaBeX64MvRegForIdx(i) {
  switch (i) {
    case 0n:
    {
      return "rax";
    }
    case 1n:
    {
      return "rdx";
    }
    case 2n:
    {
      return "rcx";
    }
    case 3n:
    {
      return "r8";
    }
    default:
    {
      return null;
    }
  }
}

/** Fill live excess multi-value destination slots with tagged nil when a callee returned a single value. */
function xaBeX64EmitRecvFillNilXlocs(xlocs, lives, st) {
  if (((xlocs === null) || (lives === null))) {
    return st;
  } else {
    return xaBeX64EmitRecvFillNilXlocs(tail(xlocs), tail(lives), (
      al_truthy(head(lives))
        ? xaBeX64StoreConstXloc(head(xlocs), [sym("imm-nil")], null, null, st)
        : st
    ));
  }
}

/** Build parallel-copy pairs moving secondary return values (rdx, rcx, r8) into live destinations. */
function xaBeX64MvBuildParcopy123(rawLocs, lives, idx, acc) {
  if (((rawLocs === null) || (lives === null) || (idx >= 4n))) {
    return reverse(acc);
  } else if (al_truthy(head(lives))) {
    return xaBeX64MvBuildParcopy123(tail(rawLocs), tail(lives), al_wrap((idx + 1n)), cons(cons(head(rawLocs), xaBeX64MvRegForIdx(idx)), acc));
  } else {
    return xaBeX64MvBuildParcopy123(tail(rawLocs), tail(lives), al_wrap((idx + 1n)), acc);
  }
}

/** Bounds-check multi-value return index >=4 against the 4-qword thread-context mv-roots area (TC 232..263). */
function xaBeX64MvOffOkP(idx) {
  return al_bool((al_wrap((232n + al_wrap((8n * al_wrap((idx - 4n)))))) < 264n));
}

/** Verify FP/SIMD return count fits within the 8 XMM return registers (xmm0..xmm7). */
function xaBeX64FpRetCountOkP(n) {
  return al_bool((n <= 8n));
}

/** Receive multi-value return slots 4..7 from gs:[232..256], clamping missing values to nil via mv-count. */
function xaBeX64EmitRecvMvExtra4plus(xlocs, lives, idx, fr, st) {
  if (((xlocs === null) || (lives === null))) {
    return st;
  } else if ((!al_truthy(xaBeX64MvOffOkP(idx)))) {
    throw new Error(("x64 MV recv overflow: mv-roots max 4 qwords (TC 232..263), got idx " + String(idx)));
  } else if ((!al_truthy(head(lives)))) {
    return xaBeX64EmitRecvMvExtra4plus(tail(xlocs), tail(lives), al_wrap((idx + 1n)), fr, st);
  } else {
    const xloc = head(xlocs);
    const tmp1 = xaBeX64FrTmp1(fr);
    const gsOff = al_wrap((232n + al_wrap((8n * al_wrap((idx - 4n))))));
    const lnilR = xaBeX64NewLbl(".Lmv4n_", st);
    const lnil = head(lnilR);
    const ldoneR = xaBeX64NewLbl(".Lmv4d_", tail(lnilR));
    const ldone = head(ldoneR);
    const st1 = (() => {
      const __th_1 = tail(ldoneR);
      const __th_2 = xaBeX64Emit([2n, 11n, 5n, tmp1], __th_1);
      const __th_3 = xaBeX64Emit([10n, 11n, idx], __th_2);
      return xaBeX64Emit([5n, "le", lnil], __th_3);
    })();
    const st2 = (
      al_eq(head(xloc), sym("gpr"))
        ? xaBeX64Emit([70n, tail(xloc), gsOff], st1)
        : (() => {
          const __th_1 = st1;
          const __th_2 = xaBeX64Emit([70n, 11n, gsOff], __th_1);
          return xaBeX64StoreGpr(xloc, 11n, __th_2);
        })()
    );
    const st3 = (() => {
      const __th_1 = st2;
      const __th_2 = xaBeX64Emit([7n, ldone], __th_1);
      const __th_3 = xaBeX64Emit([0n, lnil], __th_2);
      const __th_4 = xaBeX64StoreConstXloc(xloc, [sym("imm-nil")], null, null, __th_3);
      return xaBeX64Emit([0n, ldone], __th_4);
    })();
    return xaBeX64EmitRecvMvExtra4plus(tail(xlocs), tail(lives), al_wrap((idx + 1n)), fr, st3);
  }
}

/** Advance past the first n elements of a list (used to slice return destinations 4+). */
function xaBeX64DropFirstN(xs, n) {
  if (((xs === null) || (n <= 0n))) {
    return xs;
  } else {
    return xaBeX64DropFirstN(tail(xs), al_wrap((n - 1n)));
  }
}

/**
 * Cycle-free multi-value GPR receiver (shared by call return & catch handler entry!):
 * Expects raw RA locations (`ra-locs`), resolved x64 locations (`xlocs`), and `live-flags` (len >= 2).
 */
function xaBeX64EmitMvGprRecvCore(raLocs, xlocs, liveFlags, fr, skipClearMarkerP, st) {
  const n = xaListLen(xlocs);
  const lsngR = xaBeX64NewLbl(".Lmvsng_", st);
  const lsng = head(lsngR);
  const ldoneR = xaBeX64NewLbl(".Lmvdon_", tail(lsngR));
  const ldone = head(ldoneR);
  const xloc0 = head(xlocs);
  const live0 = head(liveFlags);
  const tmp0 = xaBeX64FrTmp0(fr);
  const tmp1 = xaBeX64FrTmp1(fr);
  const pairs123 = xaBeX64MvBuildParcopy123(tail(raLocs), tail(liveFlags), 1n, null);
  const movs123 = ((pairs123 === null) ? null : xaAirRaResolveParcopy(pairs123, "r11"));
  const st0 = tail(ldoneR);
  const st1 = (() => {
    const __th_1 = st0;
    const __th_2 = xaBeX64Emit([70n, 11n, 224n], __th_1);
    const __th_3 = xaBeX64Emit([22n, 11n, 4n], __th_2);
    const __th_4 = xaBeX64Emit([5n, "ne", lsng], __th_3);
    const __th_5 = xaBeX64Emit([3n, 5n, tmp0, 0n], __th_4);
    const __th_6 = xaBeX64Emit([70n, 11n, 216n], __th_5);
    const __th_7 = xaBeX64Emit([3n, 5n, tmp1, 11n], __th_6);
    const __th_8 = xaBeX64Emit([4n, 0n, 7n], __th_7);
    const __th_9 = xaBeX64Emit([10n, 11n, 1n], __th_8);
    return xaBeX64Emit([76n, "le", 2n, 0n], __th_9);
  })();
  const st2 = (
    (n >= 3n)
      ? (() => {
        const __th_1 = st1;
        const __th_2 = xaBeX64Emit([10n, 11n, 2n], __th_1);
        return xaBeX64Emit([76n, "le", 1n, 0n], __th_2);
      })()
      : st1
  );
  const st3 = (
    (n >= 4n)
      ? (() => {
        const __th_1 = st2;
        const __th_2 = xaBeX64Emit([10n, 11n, 3n], __th_1);
        return xaBeX64Emit([76n, "le", 8n, 0n], __th_2);
      })()
      : st2
  );
  const st4 = (
    (pairp(movs123) && al_eq(head(movs123), sym("err")))
      ? (() => { throw new Error(("MV recv parcopy error: " + nth(1n, movs123))); })()
      : xaBeX64EmitParcopyMovs(movs123, fr, st3)
  );
  const rest4 = xaBeX64DropFirstN(xlocs, 4n);
  const rest4L = xaBeX64DropFirstN(liveFlags, 4n);
  const st4b = xaBeX64EmitRecvMvExtra4plus(rest4, rest4L, 4n, fr, st4);
  const st4c = (
    al_truthy(live0)
      ? (() => {
        const __th_1 = st4b;
        const __th_2 = xaBeX64Emit([2n, 11n, 5n, tmp0], __th_1);
        return xaBeX64StoreGpr(xloc0, 11n, __th_2);
      })()
      : st4b
  );
  const st4d = (() => {
    const __th_1 = st4c;
    const __th_2 = xaBeX64Emit([7n, ldone], __th_1);
    return xaBeX64Emit([0n, lsng], __th_2);
  })();
  const st4e = (al_truthy(live0) ? xaBeX64StoreGpr(xloc0, 0n, st4d) : st4d);
  const st5 = (() => {
    const __th_1 = st4e;
    const __th_2 = xaBeX64EmitRecvFillNilXlocs(tail(xlocs), tail(liveFlags), __th_1);
    return xaBeX64Emit([0n, ldone], __th_2);
  })();
  if (al_truthy(skipClearMarkerP)) {
    return st5;
  } else {
    const __th_1 = st5;
    const __th_2 = xaBeX64Emit([4n, 11n, 0n], __th_1);
    return xaBeX64Emit([71n, 224n, 11n], __th_2);
  }
}

/** Check whether a named AIR vreg has a live RA interval (used to skip storing dead results). */
function xaBeX64VnameLiveP(vname, vmap, liveM) {
  const vid = vmap.get(vname);
  return (al_bool((!(vid === null))) && al_bool(liveM.has(vid)));
}

/** Partition call return destinations into GPR return lanes and xmm0..xmm7 FP/SIMD parcopy pairs. */
function xaBeX64SplitRecvDsts(dsts, locMap, vmap, fr, fidx, gprRa, gprXl, gprLive, fpPairs) {
  if ((dsts === null)) {
    return [reverse(gprRa), reverse(gprXl), reverse(gprLive), reverse(fpPairs)];
  } else {
    const d = head(dsts);
    const dname = xaAirVDstName(d);
    const dty = xaAirVDstType(d);
    const rk = xaAirRaRepKind(xaAirRaNormRep(dty));
    const fpOrSimd = (al_eq(rk, sym("fp")) || al_eq(rk, sym("simd")));
    const vid = vmap.get(dname);
    const liveP = al_bool(xaBeX64FrLiveM(fr).has(vid));
    const loc0 = locMap.get(vid);
    const loc = (
      (al_eq(rk, sym("simd")) && al_truthy(xaAirRaRawSlotP(loc0)))
        ? [sym("simd-slot"), nth(1n, loc0)]
        : loc0
    );
    const tfp = ["xmm0", "xmm1", "xmm2", "xmm3", "xmm4", "xmm5", "xmm6", "xmm7"];
    if (al_truthy(fpOrSimd)) {
      if ((!(al_truthy(xaBeX64FpRetCountOkP(al_wrap((fidx + 1n))))))) {
        throw new Error(("x64 recv FP overflow: max 8 FP/SIMD return regs, got idx " + String(fidx)));
      } else {
        const np = (al_truthy(liveP) ? cons(cons(loc, nth(fidx, tfp)), fpPairs) : fpPairs);
        return xaBeX64SplitRecvDsts(tail(dsts), locMap, vmap, fr, al_wrap((fidx + 1n)), gprRa, gprXl, gprLive, np);
      }
    } else {
      return xaBeX64SplitRecvDsts(tail(dsts), locMap, vmap, fr, fidx, cons(loc, gprRa), cons(xaBeX64ResolveLoc(loc, fr), gprXl), cons(liveP, gprLive), fpPairs);
    }
  }
}

/** Lower single- or multi-value call return reception across both XMM and GPR/TC return lanes. */
function xaBeX64EmitRecvResults(dsts, locMap, vmap, fr, st) {
  if ((dsts === null)) {
    return st;
  } else {
    const sp = xaBeX64SplitRecvDsts(dsts, locMap, vmap, fr, 0n, null, null, null, null);
    const gprRa = nth(0n, sp);
    const gprXl = nth(1n, sp);
    const gprLive = nth(2n, sp);
    const fpPairs = nth(3n, sp);
    const fpMovs = ((fpPairs === null) ? null : xaAirRaResolveParcopy(fpPairs, "r11"));
    const st1 = (
      (pairp(fpMovs) && al_eq(head(fpMovs), sym("err")))
        ? (() => { throw new Error(("Recv FP parcopy error: " + nth(1n, fpMovs))); })()
        : xaBeX64EmitParcopyMovs(fpMovs, fr, st)
    );
    const ng = xaListLen(gprXl);
    if ((ng === 0n)) {
      return st1;
    } else if ((ng === 1n)) {
      if (al_truthy(head(gprLive))) {
        return xaBeX64StoreGpr(head(gprXl), 0n, st1);
      } else {
        return st1;
      }
    } else {
      return xaBeX64EmitMvGprRecvCore(gprRa, gprXl, gprLive, fr, null, st1);
    }
  }
}

/** True when no destination in `dsts` has a use (operand of any instruction, terminator or edge copy). */
function xaBeX64DstsUnusedP(dsts, useCntM) {
  if ((dsts === null)) {
    return true;
  } else if ((!(useCntM.get(xaAirVDstName(head(dsts))) === null))) {
    return null;
  } else {
    return xaBeX64DstsUnusedP(tail(dsts), useCntM);
  }
}

/**
 * Destinations a call must receive: a multi-result call whose results after the first are never used receives only
 * its first result (no MV-marker pre-clear, check or nil fill); `xa-be-x64-mv-post-clear` then clears the marker.
 */
function xaBeX64MvLiveDsts(dsts, useCntM) {
  if ((pairp(dsts) && pairp(tail(dsts)) && al_truthy(xaBeX64DstsUnusedP(tail(dsts), useCntM)))) {
    return [head(dsts)];
  } else {
    return dsts;
  }
}

/**
 * After a call whose unused extra results were dropped, clear gs:[224] so no MV marker the callee published
 * outlives the call site (the same final marker state as the full MV receive sequence).
 */
function xaBeX64MvPostClear(dsts, rdsts, st) {
  if ((xaListLen(dsts) > xaListLen(rdsts))) {
    return xaBeX64Emit([150n, 224n, 0n], st);
  } else {
    return st;
  }
}

/**
 * Receive an `mv-exact` call's results (xa-air-l-exact-mv-loop): rax/rdx/rcx/r8 by one parallel copy, 4..7 from
 * gs:[232..256], no marker/count check or nil fill; then clear the marker as after any MV receive.
 */
function xaBeX64EmitRecvExact(dsts, locMap, vmap, fr, st) {
  const sp = xaBeX64SplitRecvDsts(dsts, locMap, vmap, fr, 0n, null, null, null, null);
  const gprRa = nth(0n, sp);
  const gprXl = nth(1n, sp);
  const gprLive = nth(2n, sp);
  const fpPairs = nth(3n, sp);
  const fpMovs = ((fpPairs === null) ? null : xaAirRaResolveParcopy(fpPairs, "r11"));
  const st1 = (
    (pairp(fpMovs) && al_eq(head(fpMovs), sym("err")))
      ? (() => { throw new Error(("Recv FP parcopy error: " + nth(1n, fpMovs))); })()
      : xaBeX64EmitParcopyMovs(fpMovs, fr, st)
  );
  const pairs = xaBeX64MvBuildParcopy123(gprRa, gprLive, 0n, null);
  const movs = ((pairs === null) ? null : xaAirRaResolveParcopy(pairs, "r11"));
  const __th_1 = (
    (pairp(movs) && al_eq(head(movs), sym("err")))
      ? (() => { throw new Error(("MV exact recv parcopy error: " + nth(1n, movs))); })()
      : xaBeX64EmitParcopyMovs(movs, fr, st1)
  );
  const __th_2 = xaBeX64EmitRecvExact4plus(xaBeX64DropFirstN(gprXl, 4n), xaBeX64DropFirstN(gprLive, 4n), 4n, __th_1);
  return xaBeX64Emit([150n, 224n, 0n], __th_2);
}

/** Load exact-MV results 4..7 from the thread-context mv-roots area gs:[232..256] into their live destinations. */
function xaBeX64EmitRecvExact4plus(xlocs, lives, idx, st) {
  if (((xlocs === null) || (lives === null))) {
    return st;
  } else if ((!al_truthy(xaBeX64MvOffOkP(idx)))) {
    throw new Error(("x64 MV recv overflow: mv-roots max 4 qwords (TC 232..263), got idx " + String(idx)));
  } else if ((!al_truthy(head(lives)))) {
    return xaBeX64EmitRecvExact4plus(tail(xlocs), tail(lives), al_wrap((idx + 1n)), st);
  } else {
    const xloc = head(xlocs);
    const gsOff = al_wrap((232n + al_wrap((8n * al_wrap((idx - 4n))))));
    const st1 = (
      al_eq(head(xloc), sym("gpr"))
        ? xaBeX64Emit([70n, tail(xloc), gsOff], st)
        : (() => {
          const __th_1 = st;
          const __th_2 = xaBeX64Emit([70n, 11n, gsOff], __th_1);
          return xaBeX64StoreGpr(xloc, 11n, __th_2);
        })()
    );
    return xaBeX64EmitRecvExact4plus(tail(xlocs), tail(lives), al_wrap((idx + 1n)), st1);
  }
}

/** Return true when all closure-call arguments are GPR/val (eligible for the inline direct-call fast path). */
function xaBeX64ArgsAllGprP(args, valtbl) {
  if ((args === null)) {
    return true;
  } else {
    const oty = xaAirVOpType(head(args), valtbl);
    const rk = xaAirRaRepKind(xaAirRaNormRep(((oty === null) ? "val" : oty)));
    if ((al_eq(rk, sym("fp")) || al_eq(rk, sym("simd")))) {
      return null;
    } else {
      return xaBeX64ArgsAllGprP(tail(args), valtbl);
    }
  }
}

/**
 * Lower call.clo / h.mv.call: inline tag-4 + arity check with direct indirect call for <=6 GPR args,
 * falling back to GC-staged argv + rt_call_clo for variadic, mismatched, or multi-value calls.
 */
function xaBeX64EmitCallClo(dsts, args, locMap, vmap, fr, valtbl, dataMap, st) {
  const opClo = head(args);
  const cargs = tail(args);
  const argc = xaListLen(cargs);
  if (((argc <= 6n) && (xaListLen(dsts) <= 1n) && al_truthy(xaBeX64ArgsAllGprP(cargs, valtbl)))) {
    const lslowR = xaBeX64NewLbl(".Lccslw_", st);
    const lslow = head(lslowR);
    const ldoneR = xaBeX64NewLbl(".Lccdn_", tail(lslowR));
    const ldone = head(ldoneR);
    const st0 = tail(ldoneR);
    const st1 = (() => {
      const __th_1 = st0;
      const __th_2 = xaBeX64LoadOpGpr(opClo, 11n, locMap, vmap, fr, null, dataMap, __th_1);
      const __th_3 = xaBeX64Emit([31n, 11n, 7n], __th_2);
      const __th_4 = xaBeX64Emit([10n, 11n, 4n], __th_3);
      const __th_5 = xaBeX64Emit([5n, "ne", lslow], __th_4);
      const __th_6 = xaBeX64LoadOpGpr(opClo, 11n, locMap, vmap, fr, null, dataMap, __th_5);
      const __th_7 = xaBeX64Emit([2n, 11n, 11n, 12n], __th_6);
      const __th_8 = xaBeX64Emit([10n, 11n, argc], __th_7);
      return xaBeX64Emit([5n, "ne", lslow], __th_8);
    })();
    const cloPair = (
      al_eq(xaAirVOpTag(opClo), sym("var"))
        ? [cons("r10", locMap.get(vmap.get(xaAirVOpArg1(opClo))))]
        : null
    );
    const st2 = xaBeX64EmitFixedArgsSetup(cargs, cloPair, valtbl, locMap, vmap, fr, dataMap, st1);
    const st3 = (
      al_eq(xaAirVOpTag(opClo), sym("var"))
        ? st2
        : xaBeX64LoadOpGpr(opClo, 10n, locMap, vmap, fr, null, dataMap, st2)
    );
    const st4 = (() => {
      const __th_1 = st3;
      const __th_2 = xaBeX64Emit([2n, 11n, 10n, 4n], __th_1);
      const __th_3 = xaBeX64Emit([59n, 11n], __th_2);
      return xaBeX64Emit([0n, ldone], __th_3);
    })();
    const st5a = xaBeX64StageArgvLoop(cargs, 0n, argc, fr, locMap, vmap, dataMap, [cons([0n, lslow], nth(1n, st4)), nth(0n, st4), nth(2n, st4)]);
    const st5b = (() => {
      const __th_1 = st5a;
      const __th_2 = xaBeX64LoadOpGpr(opClo, 7n, locMap, vmap, fr, null, dataMap, __th_1);
      const __th_3 = xaBeX64Emit([4n, 6n, argc], __th_2);
      const __th_4 = xaBeX64Emit(((argc === 0n) ? [4n, 2n, 0n] : [14n, 2n, 5n, xaBeX64StageArgvOff(fr, argc)]), __th_3);
      const __th_5 = xaBeX64Emit([9n, "rt_call_clo"], __th_4);
      const __th_6 = xaBeX64ScrubStageSlots(argc, fr, __th_5);
      return xaBeX64Emit([7n, ldone], __th_6);
    })();
    const st5 = [nth(1n, st5b), nth(0n, st5b), nth(2n, st5b)];
    return xaBeX64EmitRecvResults(dsts, locMap, vmap, fr, st5);
  } else {
    const st0 = ((xaListLen(dsts) > 1n) ? xaBeX64Emit([150n, 224n, 0n], st) : st);
    const st1 = xaBeX64StageArgvLoop(cargs, 0n, argc, fr, locMap, vmap, dataMap, st0);
    const st2 = xaBeX64LoadOpGpr(opClo, 7n, locMap, vmap, fr, null, dataMap, st1);
    const __th_1 = (() => {
      const __th_1 = st2;
      const __th_2 = xaBeX64Emit([4n, 6n, argc], __th_1);
      const __th_3 = xaBeX64Emit(((argc === 0n) ? [4n, 2n, 0n] : [14n, 2n, 5n, xaBeX64StageArgvOff(fr, argc)]), __th_2);
      return xaBeX64Emit([9n, "rt_call_clo"], __th_3);
    })();
    const __th_2 = xaBeX64ScrubStageSlots(argc, fr, __th_1);
    return xaBeX64EmitRecvResults(dsts, locMap, vmap, fr, __th_2);
  }
}

/** Lower call.rt using either GC-staged (argc, argv) for variadic runtime entries or fixed SysV setup. */
function xaBeX64EmitCallRt(dsts, args, locMap, vmap, fr, valtbl, dataMap, st) {
  const rtName = xaAirVCalleeName(args);
  const cargs = tail(args);
  const varP = xaBeX64RtVariadicP(rtName);
  const st0 = ((xaListLen(dsts) > 1n) ? xaBeX64Emit([150n, 224n, 0n], st) : st);
  if (al_truthy(varP)) {
    const argc = xaListLen(cargs);
    const st1 = xaBeX64StageArgvLoop(cargs, 0n, argc, fr, locMap, vmap, dataMap, st0);
    const __th_1 = (() => {
      const __th_1 = st1;
      const __th_2 = xaBeX64Emit([4n, 7n, argc], __th_1);
      const __th_3 = xaBeX64Emit(((argc === 0n) ? [4n, 6n, 0n] : [14n, 6n, 5n, xaBeX64StageArgvOff(fr, argc)]), __th_2);
      return xaBeX64Emit([9n, rtName], __th_3);
    })();
    const __th_2 = xaBeX64ScrubStageSlots(argc, fr, __th_1);
    return xaBeX64EmitRecvResults(dsts, locMap, vmap, fr, __th_2);
  } else {
    const st1 = (() => {
      const __th_1 = st0;
      const __th_2 = xaBeX64EmitFixedArgsSetup(cargs, null, valtbl, locMap, vmap, fr, dataMap, __th_1);
      return xaBeX64Emit([9n, rtName], __th_2);
    })();
    return xaBeX64EmitRecvResults(dsts, locMap, vmap, fr, st1);
  }
}

/** Write tagged nil into RA-scheduled dead GC slots before arena exit so stale arena pointers are not evacuated. */
function xaBeX64EmitScrubList(locs, fr, st) {
  if ((locs === null)) {
    return st;
  } else {
    const xloc = xaBeX64ResolveLoc(head(locs), fr);
    return xaBeX64EmitScrubList(tail(locs), fr, xaBeX64StoreConstXloc(xloc, [sym("imm-nil")], null, null, st));
  }
}

/** Look up the list of GC locations to scrub at a given arena-exit instruction position. */
function xaBeX64FindScrubLocs(aePos, plan) {
  if ((plan === null)) {
    return null;
  } else if ((nth(0n, head(plan)) === aePos)) {
    return nth(1n, head(plan));
  } else {
    return xaBeX64FindScrubLocs(aePos, tail(plan));
  }
}

/** Copy evacuated multi-value results out of GC staging slots into h.arena.exit destinations. */
function xaBeX64MoveStageToDsts(dsts, idx, argc, fr, locMap, vmap, st) {
  if ((dsts === null)) {
    return st;
  } else {
    const d = head(dsts);
    const xloc = xaBeX64VregLoc(xaAirVDstName(d), locMap, vmap, fr);
    const st1 = (
      (idx < argc)
        ? xaBeX64MovXloc(xloc, cons(sym("mem"), xaBeX64StageSlotOff(fr, idx)), fr, st)
        : xaBeX64StoreConstXloc(xloc, [sym("imm-nil")], null, null, st)
    );
    return xaBeX64MoveStageToDsts(tail(dsts), al_wrap((idx + 1n)), argc, fr, locMap, vmap, st1);
  }
}

/** Lower h.arena.exit: scrub dead arena refs and call rt_arena_exit (single) or stage + rt_arena_exit_mv (multi). */
function xaBeX64EmitArenaExit(dsts, args, ipos, raRes, locMap, vmap, fr, dataMap, st) {
  const nd = xaListLen(dsts);
  const slocs = xaBeX64FindScrubLocs(ipos, xaAirRaResScrubPlan(raRes));
  if ((nd <= 1n)) {
    const st1 = (
      pairp(args)
        ? xaBeX64LoadOpGpr(head(args), 7n, locMap, vmap, fr, null, dataMap, st)
        : xaBeX64Emit([4n, 7n, 7n], st)
    );
    const st2 = xaBeX64EmitScrubList(slocs, fr, st1);
    const st3 = (() => {
      const __th_1 = st2;
      const __th_2 = xaBeX64Emit([4n, 11n, 0n], __th_1);
      const __th_3 = xaBeX64Emit([71n, 224n, 11n], __th_2);
      return xaBeX64Emit([9n, "rt_arena_exit"], __th_3);
    })();
    if ((nd === 1n)) {
      return xaBeX64StoreGpr(xaBeX64VregLoc(xaAirVDstName(head(dsts)), locMap, vmap, fr), 0n, st3);
    } else {
      return st3;
    }
  } else {
    const argc = xaListLen(args);
    const __th_1 = st;
    const __th_2 = xaBeX64StageArgsLoop(args, 0n, xaBeX64FrStageStart(fr), locMap, vmap, fr, dataMap, __th_1);
    const __th_3 = xaBeX64EmitScrubList(slocs, fr, __th_2);
    const __th_4 = xaBeX64Emit([9n, "rt_arena_exit_mv"], __th_3);
    const __th_5 = xaBeX64MoveStageToDsts(dsts, 0n, argc, fr, locMap, vmap, __th_4);
    return xaBeX64ScrubStageSlots(argc, fr, __th_5);
  }
}

/**
 * Lower h.catch.enter: push a 32-byte catch frame (prev, rbp, rsp, handler-rip) onto the
 * thread-context catch stack (gs:[208]) with overflow trap to rt_err_catch_depth.
 */
function xaBeX64EmitCatchEnter(args, blkLblMap, bmap, st) {
  const bref = head(args);
  const hbid = bmap.get(xaAirVOpArg1(bref));
  const hlbl = blkLblMap.get(hbid);
  const lzR = xaBeX64NewLbl(".Lctz_", st);
  const lzer = head(lzR);
  const lpR = xaBeX64NewLbl(".Lctp_", tail(lzR));
  const lpush = head(lpR);
  const leR = xaBeX64NewLbl(".Lcte_", tail(lpR));
  const lerr = head(leR);
  const __th_1 = tail(leR);
  const __th_2 = xaBeX64Emit([70n, 1n, 208n], __th_1);
  const __th_3 = xaBeX64Emit([10n, 1n, 0n], __th_2);
  const __th_4 = xaBeX64Emit([5n, "e", lzer], __th_3);
  const __th_5 = xaBeX64Emit([14n, 2n, 1n, 32n], __th_4);
  const __th_6 = xaBeX64Emit([70n, 0n, 0n], __th_5);
  const __th_7 = xaBeX64Emit([11n, 0n, 63392n], __th_6);
  const __th_8 = xaBeX64Emit([22n, 2n, 0n], __th_7);
  const __th_9 = xaBeX64Emit([5n, "ae", lerr], __th_8);
  const __th_10 = xaBeX64EmitCold([0n, lerr], __th_9);
  const __th_11 = xaBeX64EmitCold([9n, "rt_err_catch_depth"], __th_10);
  const __th_12 = xaBeX64EmitCold([75n], __th_11);
  const __th_13 = xaBeX64Emit([7n, lpush], __th_12);
  const __th_14 = xaBeX64Emit([0n, lzer], __th_13);
  const __th_15 = xaBeX64Emit([70n, 2n, 0n], __th_14);
  const __th_16 = xaBeX64Emit([11n, 2n, 8704n], __th_15);
  const __th_17 = xaBeX64Emit([0n, lpush], __th_16);
  const __th_18 = xaBeX64Emit([3n, 2n, 0n, 1n], __th_17);
  const __th_19 = xaBeX64Emit([3n, 2n, 8n, 5n], __th_18);
  const __th_20 = xaBeX64Emit([3n, 2n, 16n, 4n], __th_19);
  const __th_21 = xaBeX64Emit([15n, 0n, hlbl], __th_20);
  const __th_22 = xaBeX64Emit([3n, 2n, 24n, 0n], __th_21);
  return xaBeX64Emit([71n, 208n, 2n], __th_22);
}

/** Lower l.clz via `bsr` + `xor 63` with an explicit zero branch returning 64 (baseline x86-64, no LZCNT required). */
function xaBeX64EmitClzClean(dstXloc, opA, locMap, vmap, fr, dataMap, st) {
  const dg = xaBeX64OpGprId(dstXloc);
  const rD = ((dg >= 0n) ? dg : 11n);
  const ag = (
    al_eq(xaAirVOpTag(opA), sym("var"))
      ? xaBeX64OpGprId(xaBeX64VregLoc(xaAirVOpArg1(opA), locMap, vmap, fr))
      : -1n
  );
  const srcR = (((ag >= 0n) && (!(ag === rD))) ? ag : 11n);
  const lzeroR = xaBeX64NewLbl(".Lclz0_", st);
  const lzero = head(lzeroR);
  const ldnR = xaBeX64NewLbl(".Lclzd_", tail(lzeroR));
  const ldn = head(ldnR);
  const st0 = (
    (srcR === ag)
      ? tail(ldnR)
      : xaBeX64LoadOpGpr(opA, 11n, locMap, vmap, fr, null, dataMap, tail(ldnR))
  );
  if (((!(rD === 11n)) && (!(srcR === 11n)))) {
    const __th_1 = st0;
    const __th_2 = xaBeX64Emit([4n, 11n, 127n], __th_1);
    const __th_3 = xaBeX64Emit([139n, rD, srcR], __th_2);
    const __th_4 = xaBeX64Emit([76n, "e", rD, 11n], __th_3);
    const __th_5 = xaBeX64Emit([33n, rD, 63n], __th_4);
    return xaBeX64StoreGpr(dstXloc, rD, __th_5);
  } else if ((!(rD === 11n))) {
    const __th_1 = st0;
    const __th_2 = xaBeX64Emit([4n, rD, 127n], __th_1);
    const __th_3 = xaBeX64Emit([139n, 11n, 11n], __th_2);
    const __th_4 = xaBeX64Emit([76n, "ne", rD, 11n], __th_3);
    const __th_5 = xaBeX64Emit([33n, rD, 63n], __th_4);
    return xaBeX64StoreGpr(dstXloc, rD, __th_5);
  } else {
    const __th_1 = st0;
    const __th_2 = xaBeX64Emit([28n, srcR, srcR], __th_1);
    const __th_3 = xaBeX64Emit([5n, "e", lzero], __th_2);
    const __th_4 = xaBeX64Emit([139n, rD, srcR], __th_3);
    const __th_5 = xaBeX64Emit([33n, rD, 63n], __th_4);
    const __th_6 = xaBeX64Emit([7n, ldn], __th_5);
    const __th_7 = xaBeX64Emit([0n, lzero], __th_6);
    const __th_8 = xaBeX64Emit([4n, rD, 64n], __th_7);
    const __th_9 = xaBeX64Emit([0n, ldn], __th_8);
    return xaBeX64StoreGpr(dstXloc, rD, __th_9);
  }
}

/** Load an operand into an XMM register, narrowing f64 immediates to f32 via cvtsd2ss when ety is "f32". */
function xaBeX64LoadOpXmmTyped(op, ety, xreg, locMap, vmap, fr, dataMap, st) {
  const st1 = xaBeX64LoadOpXmm(op, xreg, locMap, vmap, fr, dataMap, st);
  if ((al_equal(ety, "f32") && (!(al_eq(xaAirVOpTag(op), sym("var")))))) {
    return xaBeX64Emit([117n, xreg, xreg], st1);
  } else {
    return st1;
  }
}

/** Float/SIMD binary op helper on XMM (dst = a op b; `f32-cvt-p` promotes f32->f64->op->f32; `simd16-p` uses 128b save/restore) */
function xaBeX64EmitXmmBinopEx(xxOp, dstXloc, opA, opB, locMap, vmap, fr, dataMap, st, ety, f32CvtP, simd16P) {
  const dx = xaBeX64OpXmmId(dstXloc);
  const bVarP = al_eq(xaAirVOpTag(opB), sym("var"));
  const bXloc = (al_truthy(bVarP) ? xaBeX64VregLoc(xaAirVOpArg1(opB), locMap, vmap, fr) : null);
  const aXloc = (
    al_eq(xaAirVOpTag(opA), sym("var"))
      ? xaBeX64VregLoc(xaAirVOpArg1(opA), locMap, vmap, fr)
      : null
  );
  const bx = (al_truthy(bVarP) ? xaBeX64OpXmmId(bXloc) : -1n);
  const ax = ((aXloc === null) ? -1n : xaBeX64OpXmmId(aXloc));
  const tmp0 = xaBeX64FrTmp0(fr);
  const tmp1 = xaBeX64FrTmp1(fr);
  const ldOp = ((al_truthy(simd16P) || al_truthy(xaBeX64FrHasSimd(fr))) ? 97n : 95n);
  const stOp = ((al_truthy(simd16P) || al_truthy(xaBeX64FrHasSimd(fr))) ? 98n : 96n);
  const immBF32 = (al_equal(ety, "f32") && al_bool((!al_truthy(bVarP))));
  const rD = ((dx >= 0n) ? dx : xaBeX64PickXmmTemp(((bx >= 0n) ? [bx] : null)));
  const st0 = ((dx < 0n) ? xaBeX64Emit([stOp, 5n, tmp0, rD], st) : st);
  if ((al_truthy(f32CvtP) ||
    al_truthy(immBF32) ||
    ((bx >= 0n) && (bx === rD) && (!(al_equal(aXloc, bXloc)))))) {
    const t1 = xaBeX64PickXmmTemp([rD, ((ax >= 0n) ? ax : -1n), ((bx >= 0n) ? bx : -1n)]);
    const s1 = (() => {
      const __th_1 = st0;
      const __th_2 = xaBeX64Emit([stOp, 5n, tmp1, t1], __th_1);
      const __th_3 = xaBeX64LoadOpXmmTyped(opB, ety, t1, locMap, vmap, fr, dataMap, __th_2);
      return xaBeX64LoadOpXmmTyped(opA, ety, rD, locMap, vmap, fr, dataMap, __th_3);
    })();
    const s2 = (
      al_truthy(f32CvtP)
        ? (() => {
          const __th_1 = s1;
          const __th_2 = xaBeX64Emit([116n, rD, rD], __th_1);
          const __th_3 = xaBeX64Emit([116n, t1, t1], __th_2);
          const __th_4 = xaBeX64Emit([xxOp, rD, t1], __th_3);
          return xaBeX64Emit([117n, rD, rD], __th_4);
        })()
        : xaBeX64Emit([xxOp, rD, t1], s1)
    );
    const s3 = (() => {
      const __th_1 = s2;
      const __th_2 = xaBeX64Emit([ldOp, t1, 5n, tmp1], __th_1);
      return xaBeX64StoreXmm(dstXloc, rD, fr, __th_2);
    })();
    if ((dx < 0n)) {
      return xaBeX64Emit([ldOp, rD, 5n, tmp0], s3);
    } else {
      return s3;
    }
  } else {
    const st1 = xaBeX64LoadOpXmmTyped(opA, ety, rD, locMap, vmap, fr, dataMap, st0);
    const st2 = (
      (bx >= 0n)
        ? xaBeX64Emit([xxOp, rD, bx], st1)
        : (() => {
          const t1 = xaBeX64PickXmmTemp([rD]);
          const __th_1 = st1;
          const __th_2 = xaBeX64Emit([stOp, 5n, tmp1, t1], __th_1);
          const __th_3 = xaBeX64LoadOpXmmTyped(opB, ety, t1, locMap, vmap, fr, dataMap, __th_2);
          const __th_4 = xaBeX64Emit([xxOp, rD, t1], __th_3);
          return xaBeX64Emit([ldOp, t1, 5n, tmp1], __th_4);
        })()
    );
    const st3 = xaBeX64StoreXmm(dstXloc, rD, fr, st2);
    if ((dx < 0n)) {
      return xaBeX64Emit([ldOp, rD, 5n, tmp0], st3);
    } else {
      return st3;
    }
  }
}

/**
 * Emit `ucomisd` (promoting f32 operands via cvtss2sd and swapping operands for lt/le/ugt/uge)
 * without clobbering live XMM vregs, returning the normalized predicate.
 */
function xaBeX64EmitFcmpFlags(args, valtbl, locMap, vmap, fr, dataMap, st) {
  const hasPred = (pairp(args) && al_eq(xaAirVOpTag(head(args)), sym("imm-sym")));
  const pred0 = (al_truthy(hasPred) ? stringDowncase(xaAirVOpArg1(head(args))) : "eq");
  const pred = (al_equal(pred0, "==") ? "eq" : (al_equal(pred0, "!=") ? "une" : (al_equal(pred0, "<") ? "olt" : (al_equal(pred0, "<=") ? "ole" : (al_equal(pred0, ">") ? "ogt" : (al_equal(pred0, ">=") ? "oge" : pred0))))));
  const rem = (al_truthy(hasPred) ? tail(args) : args);
  const opA = nth(0n, rem);
  const opB = nth(1n, rem);
  const f32P = al_or(
    xaAirVTypeIsP(xaAirVOpType(opA, valtbl), "f32"),
    () => xaAirVTypeIsP(xaAirVOpType(opB, valtbl), "f32")
  );
  const swapP = (
    al_equal(pred, "olt") ||
    (
      al_equal(pred, "lt") ||
      (
        al_equal(pred, "ole") ||
        (al_equal(pred, "le") || (al_equal(pred, "ugt") || al_equal(pred, "uge")))
      )
    )
  );
  const lhs = (al_truthy(swapP) ? opB : opA);
  const rhs = (al_truthy(swapP) ? opA : opB);
  const lx = (
    al_eq(xaAirVOpTag(lhs), sym("var"))
      ? xaBeX64OpXmmId(xaBeX64VregLoc(xaAirVOpArg1(lhs), locMap, vmap, fr))
      : -1n
  );
  const rx = (
    al_eq(xaAirVOpTag(rhs), sym("var"))
      ? xaBeX64OpXmmId(xaBeX64VregLoc(xaAirVOpArg1(rhs), locMap, vmap, fr))
      : -1n
  );
  const tmp0 = xaBeX64FrTmp0(fr);
  const tmp1 = xaBeX64FrTmp1(fr);
  const needTl = (al_truthy(f32P) ? f32P : al_bool((lx < 0n)));
  const needTr = (al_truthy(f32P) ? f32P : al_bool((rx < 0n)));
  const tl = ((!al_truthy(needTl)) ? lx : xaBeX64PickXmmTemp(((rx >= 0n) ? [rx] : null)));
  const tr = ((!al_truthy(needTr)) ? rx : xaBeX64PickXmmTemp([tl, ((lx >= 0n) ? lx : -1n)]));
  const s0 = (
    al_truthy(needTl)
      ? (() => {
        const __th_1 = st;
        const __th_2 = xaBeX64Emit(xaBeX64XmmSaveIns(fr, 5n, tmp0, tl), __th_1);
        return xaBeX64LoadOpXmmTyped(lhs, (al_truthy(f32P) ? "f32" : "f64"), tl, locMap, vmap, fr, dataMap, __th_2);
      })()
      : st
  );
  const s0b = (al_truthy(f32P) ? xaBeX64Emit([116n, tl, tl], s0) : s0);
  const s1 = (
    al_truthy(needTr)
      ? (() => {
        const __th_1 = s0b;
        const __th_2 = xaBeX64Emit(xaBeX64XmmSaveIns(fr, 5n, tmp1, tr), __th_1);
        return xaBeX64LoadOpXmmTyped(rhs, (al_truthy(f32P) ? "f32" : "f64"), tr, locMap, vmap, fr, dataMap, __th_2);
      })()
      : s0b
  );
  const s1b = (al_truthy(f32P) ? xaBeX64Emit([116n, tr, tr], s1) : s1);
  const s2 = xaBeX64Emit([91n, tl, tr], s1b);
  const s3 = (al_truthy(needTr) ? xaBeX64Emit(xaBeX64XmmRestIns(fr, tr, 5n, tmp1), s2) : s2);
  const s4 = (al_truthy(needTl) ? xaBeX64Emit(xaBeX64XmmRestIns(fr, tl, 5n, tmp0), s3) : s3);
  return cons(pred, s4);
}

/** Materialize an IEEE-754 floating-point comparison (ordered/unordered NaN semantics) to 0/1 in a GPR. */
function xaBeX64EmitFcmp(dstXloc, args, valtbl, locMap, vmap, fr, dataMap, st) {
  const res = xaBeX64EmitFcmpFlags(args, valtbl, locMap, vmap, fr, dataMap, st);
  const pred = head(res);
  const s4 = tail(res);
  const tmp0 = xaBeX64FrTmp0(fr);
  const dg = xaBeX64OpGprId(dstXloc);
  const t0 = ((dg < 0n) ? xaBeX64PickGprTemp(null) : -1n);
  const rd2 = ((dg >= 0n) ? dg : t0);
  const s5 = ((dg < 0n) ? xaBeX64Emit([3n, 5n, tmp0, rd2], s4) : s4);
  const s6 = ((al_equal(pred, "oeq") || al_equal(pred, "eq")) ? (() => {
    const __th_1 = s5;
    const __th_2 = xaBeX64Emit([140n, "e", rd2], __th_1);
    const __th_3 = xaBeX64Emit([141n, rd2], __th_2);
    const __th_4 = xaBeX64Emit([4n, 11n, 0n], __th_3);
    return xaBeX64Emit([76n, "b", rd2, 11n], __th_4);
  })() : (al_equal(pred, "ueq") ? (() => {
    const __th_1 = s5;
    const __th_2 = xaBeX64Emit([140n, "e", rd2], __th_1);
    return xaBeX64Emit([141n, rd2], __th_2);
  })() : (al_equal(pred, "one") ? (() => {
    const __th_1 = s5;
    const __th_2 = xaBeX64Emit([140n, "ne", rd2], __th_1);
    return xaBeX64Emit([141n, rd2], __th_2);
  })() : ((al_equal(pred, "une") || al_equal(pred, "ne")) ? (() => {
    const __th_1 = s5;
    const __th_2 = xaBeX64Emit([140n, "ne", rd2], __th_1);
    const __th_3 = xaBeX64Emit([141n, rd2], __th_2);
    const __th_4 = xaBeX64Emit([4n, 11n, 1n], __th_3);
    return xaBeX64Emit([76n, "b", rd2, 11n], __th_4);
  })() : ((al_equal(pred, "ult") || al_equal(pred, "ugt")) ? (() => {
    const __th_1 = s5;
    const __th_2 = xaBeX64Emit([140n, "b", rd2], __th_1);
    return xaBeX64Emit([141n, rd2], __th_2);
  })() : ((al_equal(pred, "ule") || al_equal(pred, "uge")) ? (() => {
    const __th_1 = s5;
    const __th_2 = xaBeX64Emit([140n, "be", rd2], __th_1);
    return xaBeX64Emit([141n, rd2], __th_2);
  })() : (al_equal(pred, "ord") ? (() => {
    const __th_1 = s5;
    const __th_2 = xaBeX64Emit([140n, "ae", rd2], __th_1);
    const __th_3 = xaBeX64Emit([141n, rd2], __th_2);
    const __th_4 = xaBeX64Emit([4n, 11n, 1n], __th_3);
    return xaBeX64Emit([76n, "ne", rd2, 11n], __th_4);
  })() : (al_equal(pred, "uno") ? (() => {
    const __th_1 = s5;
    const __th_2 = xaBeX64Emit([140n, "b", rd2], __th_1);
    const __th_3 = xaBeX64Emit([141n, rd2], __th_2);
    const __th_4 = xaBeX64Emit([4n, 11n, 0n], __th_3);
    return xaBeX64Emit([76n, "ne", rd2, 11n], __th_4);
  })() : (() => {
    const cc = (
      (al_equal(pred, "ole") || al_equal(pred, "le") || al_equal(pred, "oge") || al_equal(pred, "ge"))
        ? "ae"
        : "a"
    );
    const __th_1 = s5;
    const __th_2 = xaBeX64Emit([140n, cc, rd2], __th_1);
    return xaBeX64Emit([141n, rd2], __th_2);
  })()))))))));
  if ((dg >= 0n)) {
    return s6;
  } else {
    const __th_1 = s6;
    const __th_2 = xaBeX64StoreGpr(dstXloc, rd2, __th_1);
    return xaBeX64Emit([2n, rd2, 5n, tmp0], __th_2);
  }
}

/**
 * Emit a runtime CPUID feature-bit probe (preserving rbx, checking max leaf and optional
 * OSXSAVE/XGETBV YMM state) returning 0/1.
 */
function xaBeX64EmitCpuidBit(leaf, subleaf, regId, mask, needXgetbv, d0Xloc, fr, st) {
  const tmp0 = xaBeX64FrTmp0(fr);
  const lfailR = xaBeX64NewLbl(".Lcpf_", st);
  const lfail = head(lfailR);
  const ldoneR = xaBeX64NewLbl(".Lcpd_", tail(lfailR));
  const ldone = head(ldoneR);
  const isExt = al_bool((leaf >= 2147483648n));
  const st1 = (() => {
    const __th_1 = tail(ldoneR);
    const __th_2 = xaBeX64Emit([3n, 5n, tmp0, 3n], __th_1);
    const __th_3 = xaBeX64Emit([4n, 0n, (al_truthy(isExt) ? 2147483648n : 0n)], __th_2);
    const __th_4 = xaBeX64Emit([103n], __th_3);
    const __th_5 = xaBeX64Emit([4n, 11n, leaf], __th_4);
    const __th_6 = xaBeX64Emit([22n, 0n, 11n], __th_5);
    return xaBeX64Emit([5n, "b", lfail], __th_6);
  })();
  const st2 = (
    al_truthy(needXgetbv)
      ? (() => {
        const __th_1 = st1;
        const __th_2 = xaBeX64Emit([4n, 0n, 1n], __th_1);
        const __th_3 = xaBeX64Emit([103n], __th_2);
        const __th_4 = xaBeX64Emit([31n, 1n, 402653184n], __th_3);
        const __th_5 = xaBeX64Emit([10n, 1n, 402653184n], __th_4);
        const __th_6 = xaBeX64Emit([5n, "ne", lfail], __th_5);
        const __th_7 = xaBeX64Emit([27n, 1n, 1n], __th_6);
        const __th_8 = xaBeX64Emit([104n], __th_7);
        const __th_9 = xaBeX64Emit([31n, 0n, 6n], __th_8);
        const __th_10 = xaBeX64Emit([10n, 0n, 6n], __th_9);
        return xaBeX64Emit([5n, "ne", lfail], __th_10);
      })()
      : st1
  );
  const st3 = (() => {
    const __th_1 = st2;
    const __th_2 = xaBeX64Emit([4n, 0n, leaf], __th_1);
    const __th_3 = xaBeX64Emit([4n, 1n, subleaf], __th_2);
    const __th_4 = xaBeX64Emit([103n], __th_3);
    const __th_5 = xaBeX64Emit([4n, 11n, mask], __th_4);
    const __th_6 = xaBeX64Emit([28n, regId, 11n], __th_5);
    const __th_7 = xaBeX64Emit([5n, "e", lfail], __th_6);
    const __th_8 = xaBeX64Emit([4n, 11n, 1n], __th_7);
    const __th_9 = xaBeX64Emit([7n, ldone], __th_8);
    const __th_10 = xaBeX64Emit([0n, lfail], __th_9);
    const __th_11 = xaBeX64Emit([4n, 11n, 0n], __th_10);
    const __th_12 = xaBeX64Emit([0n, ldone], __th_11);
    return xaBeX64Emit([2n, 3n, 5n, tmp0], __th_12);
  })();
  return xaBeX64StoreGpr(d0Xloc, 11n, st3);
}

/** Lower l.cpu.has for named x86-64 ISA features (sse2, sse4.2, popcnt, fma, avx2, bmi1/tzcnt, bmi2, lzcnt). */
function xaBeX64EmitCpuHas(d0Xloc, args, fr, st) {
  const a0 = (pairp(args) ? head(args) : null);
  const raw = (((!(a0 === null)) && stringp(xaAirVOpArg1(a0))) ? stringDowncase(xaAirVOpArg1(a0)) : "");
  const dg = xaBeX64OpGprId(d0Xloc);
  if (al_equal(raw, "sse2")) {
    return xaBeX64EmitCpuidBit(1n, 0n, 2n, 67108864n, null, d0Xloc, fr, st);
  } else if (al_equal(raw, "sse4.2")) {
    return xaBeX64EmitCpuidBit(1n, 0n, 1n, 1048576n, null, d0Xloc, fr, st);
  } else if (al_equal(raw, "popcnt")) {
    return xaBeX64EmitCpuidBit(1n, 0n, 1n, 8388608n, null, d0Xloc, fr, st);
  } else if (al_equal(raw, "fma")) {
    return xaBeX64EmitCpuidBit(1n, 0n, 1n, 4096n, true, d0Xloc, fr, st);
  } else if (al_equal(raw, "avx2")) {
    return xaBeX64EmitCpuidBit(7n, 0n, 3n, 32n, true, d0Xloc, fr, st);
  } else if ((al_equal(raw, "bmi1") || al_equal(raw, "tzcnt"))) {
    return xaBeX64EmitCpuidBit(7n, 0n, 3n, 8n, null, d0Xloc, fr, st);
  } else if (al_equal(raw, "bmi2")) {
    return xaBeX64EmitCpuidBit(7n, 0n, 3n, 256n, null, d0Xloc, fr, st);
  } else if (al_equal(raw, "lzcnt")) {
    return xaBeX64EmitCpuidBit(2147483649n, 0n, 1n, 32n, null, d0Xloc, fr, st);
  } else {
    return xaBeX64StoreConstXloc(d0Xloc, [sym("imm-i"), 0n], null, null, st);
  }
}

/** Lower l.tc.load from a named thread-context `gs:` slot (direct displacement or indexed off `gs:[0]`). */
function xaBeX64EmitTcLoad(dstXloc, args, d0Ty, locMap, vmap, fr, dataMap, st) {
  const hasTy = (pairp(args) && al_eq(xaAirVOpTag(head(args)), sym("imm-type")));
  const rem = (al_truthy(hasTy) ? tail(args) : args);
  const sname = xaAirVTcSlotName(head(rem));
  const sinfo = xaAirTcSlotInfo(sname);
  const off = nth(0n, sinfo);
  const hasIdx = al_bool((xaListLen(rem) >= 2n));
  const opIdx = (al_truthy(hasIdx) ? nth(1n, rem) : null);
  const idxImm = (
    al_truthy(hasIdx)
      ? (
        al_eq(xaAirVOpTag(opIdx), sym("imm-i"))
          ? xaBeX64I32Fits((off + (8n * xaAirVOpArg1(opIdx))))
          : null
      )
      : null
  );
  const effOff = (al_truthy(idxImm) ? (off + (8n * xaAirVOpArg1(opIdx))) : off);
  if (((!al_truthy(hasIdx)) || al_truthy(idxImm))) {
    if (al_truthy(xaAirVFloatTypeP(d0Ty))) {
      const dx = xaBeX64OpXmmId(dstXloc);
      if ((dx >= 0n)) {
        const __th_1 = st;
        const __th_2 = xaBeX64Emit([70n, 11n, effOff], __th_1);
        return xaBeX64Emit([79n, dx, 11n], __th_2);
      } else {
        const __th_1 = st;
        const __th_2 = xaBeX64Emit([70n, 11n, effOff], __th_1);
        return xaBeX64StoreGpr(dstXloc, 11n, __th_2);
      }
    } else {
      const dg = xaBeX64OpGprId(dstXloc);
      if ((dg >= 0n)) {
        return xaBeX64Emit([70n, dg, effOff], st);
      } else {
        const __th_1 = st;
        const __th_2 = xaBeX64Emit([70n, 11n, effOff], __th_1);
        return xaBeX64StoreGpr(dstXloc, 11n, __th_2);
      }
    }
  } else {
    const dg = xaBeX64OpGprId(dstXloc);
    const areg = xaBeX64PickGprTemp(((dg >= 0n) ? [dg] : null));
    const t0 = xaBeX64PickGprTemp(((dg >= 0n) ? [dg, areg] : [areg]));
    const tmp0 = xaBeX64FrTmp0(fr);
    const tmp1 = xaBeX64FrTmp1(fr);
    const mty = (al_truthy(xaAirVFloatTypeP(d0Ty)) ? "f64" : "i64");
    const __th_1 = st;
    const __th_2 = xaBeX64Emit([3n, 5n, tmp0, areg], __th_1);
    const __th_3 = xaBeX64Emit([3n, 5n, tmp1, t0], __th_2);
    const __th_4 = xaBeX64LoadOpGpr(opIdx, areg, locMap, vmap, fr, null, dataMap, __th_3);
    const __th_5 = xaBeX64Emit([34n, areg, 3n], __th_4);
    const __th_6 = xaBeX64Emit([70n, t0, 0n], __th_5);
    const __th_7 = xaBeX64Emit([23n, areg, t0], __th_6);
    const __th_8 = xaBeX64Emit([2n, t0, 5n, tmp1], __th_7);
    const __th_9 = xaBeX64LoadFromMem(dstXloc, mty, areg, off, fr, __th_8);
    return xaBeX64Emit([2n, areg, 5n, tmp0], __th_9);
  }
}

/** Emit a direct store into thread-context slot `[gs:off]` from a GPR, XMM register, i32 immediate, or materialized operand. */
function xaBeX64EmitTcStoreDirect(off, opV, locMap, vmap, fr, dataMap, st) {
  const vVarP = al_eq(xaAirVOpTag(opV), sym("var"));
  const vxloc = (al_truthy(vVarP) ? xaBeX64VregLoc(xaAirVOpArg1(opV), locMap, vmap, fr) : null);
  const vg = (al_truthy(vVarP) ? xaBeX64OpGprId(vxloc) : -1n);
  const vx = (al_truthy(vVarP) ? xaBeX64OpXmmId(vxloc) : -1n);
  if ((vg >= 0n)) {
    return xaBeX64Emit([71n, off, vg], st);
  } else if ((vx >= 0n)) {
    const __th_1 = st;
    const __th_2 = xaBeX64Emit([80n, 11n, vx], __th_1);
    return xaBeX64Emit([71n, off, 11n], __th_2);
  } else {
    const imm32 = xaBeX64ConstI32IfOk(opV, null, dataMap);
    if ((!(imm32 === null))) {
      return xaBeX64Emit([150n, off, imm32], st);
    } else {
      const __th_1 = st;
      const __th_2 = xaBeX64LoadOpGpr(opV, 11n, locMap, vmap, fr, null, dataMap, __th_1);
      return xaBeX64Emit([71n, off, 11n], __th_2);
    }
  }
}

/** Lower l.tc.store into a named thread-context `gs:` slot (2-arg direct or 3-arg indexed). */
function xaBeX64EmitTcStore(args, locMap, vmap, fr, dataMap, st) {
  const hasTy = (pairp(args) && al_eq(xaAirVOpTag(head(args)), sym("imm-type")));
  const rem = (al_truthy(hasTy) ? tail(args) : args);
  const sname = xaAirVTcSlotName(head(rem));
  const sinfo = xaAirTcSlotInfo(sname);
  const off = nth(0n, sinfo);
  const nrem = xaListLen(rem);
  if ((nrem === 2n)) {
    return xaBeX64EmitTcStoreDirect(off, nth(1n, rem), locMap, vmap, fr, dataMap, st);
  } else {
    const opIdx = nth(1n, rem);
    const opV = nth(2n, rem);
    const idxImm = (
      al_eq(xaAirVOpTag(opIdx), sym("imm-i"))
        ? xaBeX64I32Fits((off + (8n * xaAirVOpArg1(opIdx))))
        : null
    );
    const vg = (
      al_eq(xaAirVOpTag(opV), sym("var"))
        ? xaBeX64OpGprId(xaBeX64VregLoc(xaAirVOpArg1(opV), locMap, vmap, fr))
        : -1n
    );
    const mty = (al_truthy(hasTy) ? String(xaAirVOpArg1(head(args))) : "i64");
    if (al_truthy(idxImm)) {
      return xaBeX64EmitTcStoreDirect((off + (8n * xaAirVOpArg1(opIdx))), opV, locMap, vmap, fr, dataMap, st);
    } else {
      const areg = xaBeX64PickGprTemp(((vg >= 0n) ? [vg] : null));
      const tmp0 = xaBeX64FrTmp0(fr);
      const __th_1 = st;
      const __th_2 = xaBeX64Emit([3n, 5n, tmp0, areg], __th_1);
      const __th_3 = xaBeX64LoadOpGpr(opIdx, areg, locMap, vmap, fr, null, dataMap, __th_2);
      const __th_4 = xaBeX64Emit([34n, areg, 3n], __th_3);
      const __th_5 = xaBeX64Emit([70n, 11n, 0n], __th_4);
      const __th_6 = xaBeX64Emit([23n, areg, 11n], __th_5);
      const __th_7 = xaBeX64StoreToMem(mty, areg, off, opV, null, locMap, vmap, fr, dataMap, __th_6);
      return xaBeX64Emit([2n, areg, 5n, tmp0], __th_7);
    }
  }
}

/** Return the lane bitmask (0xff, 0xffff, or 0xffffffff) for sub-64-bit atomic emulation. */
function xaBeX64Sub64Mask(mty) {
  if ((al_equal(mty, "b1") || al_equal(mty, "i8"))) {
    return 255n;
  } else if (al_equal(mty, "i16")) {
    return 65535n;
  } else {
    return 4294967295n;
  }
}

/** Atomic CAS retry loop for <64b widths (i8, i16, i32, f32) mapped onto aligned 64-bit qword */
function xaBeX64EmitSub64Atomic(kind, mty, dsts, args, locMap, vmap, fr, dataMap, st) {
  const opBase = nth(0n, args);
  const opOff = nth(1n, args);
  const isCas = al_equal(kind, "cas");
  const isXadd = al_equal(kind, "xadd");
  const isStore = al_equal(kind, "store");
  const opOld = (al_truthy(isCas) ? nth(2n, args) : null);
  const opVal = (al_truthy(isCas) ? nth(3n, args) : nth(2n, args));
  const mask = xaBeX64Sub64Mask(mty);
  const d0Xloc = (pairp(dsts) ? xaBeX64VregLoc(xaAirVDstName(nth(0n, dsts)), locMap, vmap, fr) : null);
  const d1Xloc = (
    (al_truthy(isCas) && (xaListLen(dsts) >= 2n))
      ? xaBeX64VregLoc(xaAirVDstName(nth(1n, dsts)), locMap, vmap, fr)
      : null
  );
  const d0g = ((d0Xloc === null) ? -1n : xaBeX64OpGprId(d0Xloc));
  const d1g = ((d1Xloc === null) ? -1n : xaBeX64OpGprId(d1Xloc));
  const saveRax = (al_bool((!(d0g === 0n))) && al_bool((!(d1g === 0n))));
  const t0 = xaBeX64PickGprTemp([0n, 1n]);
  const t1 = xaBeX64PickGprTemp([0n, 1n, t0]);
  const t2 = xaBeX64PickGprTemp([0n, 1n, t0, t1]);
  const tmp0 = xaBeX64FrTmp0(fr);
  const tmp1 = xaBeX64FrTmp1(fr);
  const tmp2 = xaBeX64FrTmp2(fr);
  const tmp3 = xaBeX64FrTmp3(fr);
  const lloopR = xaBeX64NewLbl(".Ls64lp_", st);
  const lloop = head(lloopR);
  const lfailR = xaBeX64NewLbl(".Ls64fl_", tail(lloopR));
  const lfail = head(lfailR);
  const ldoneR = xaBeX64NewLbl(".Ls64dn_", tail(lfailR));
  const ldone = head(ldoneR);
  const s0 = (() => {
    const __th_1 = tail(ldoneR);
    const __th_2 = xaBeX64Emit([18n, 1n], __th_1);
    const __th_3 = xaBeX64Emit([18n, t0], __th_2);
    const __th_4 = xaBeX64Emit([18n, t1], __th_3);
    return xaBeX64Emit([18n, t2], __th_4);
  })();
  const s0b = (al_truthy(saveRax) ? xaBeX64Emit([18n, 0n], s0) : s0);
  const s1 = (() => {
    const __th_1 = s0b;
    const __th_2 = xaBeX64LoadOpGpr(opVal, 11n, locMap, vmap, fr, null, dataMap, __th_1);
    return xaBeX64Emit([3n, 5n, tmp1, 11n], __th_2);
  })();
  const s1b = (
    al_truthy(isCas)
      ? (() => {
        const __th_1 = s1;
        const __th_2 = xaBeX64LoadOpGpr(opOld, 11n, locMap, vmap, fr, null, dataMap, __th_1);
        return xaBeX64Emit([3n, 5n, tmp3, 11n], __th_2);
      })()
      : s1
  );
  const s2 = (() => {
    const __th_1 = s1b;
    const __th_2 = xaBeX64EmitAddrAdd(11n, opBase, opOff, locMap, vmap, fr, dataMap, __th_1);
    const __th_3 = xaBeX64Emit([1n, 1n, 11n], __th_2);
    const __th_4 = xaBeX64Emit([31n, 1n, 7n], __th_3);
    const __th_5 = xaBeX64Emit([34n, 1n, 3n], __th_4);
    const __th_6 = xaBeX64Emit([1n, t0, 11n], __th_5);
    const __th_7 = xaBeX64Emit([31n, t0, -8n], __th_6);
    const __th_8 = xaBeX64Emit([4n, 11n, mask], __th_7);
    const __th_9 = xaBeX64Emit([57n, 11n], __th_8);
    const __th_10 = xaBeX64Emit([62n, 11n], __th_9);
    const __th_11 = xaBeX64Emit([3n, 5n, tmp0, 11n], __th_10);
    return xaBeX64Emit([2n, t1, 5n, tmp1], __th_11);
  })();
  const s2b = (al_equal(mty, "b1") ? (() => {
    const __th_1 = s2;
    const __th_2 = xaBeX64Emit([28n, t1, t1], __th_1);
    const __th_3 = xaBeX64Emit([140n, "ne", t1], __th_2);
    return xaBeX64Emit([141n, t1], __th_3);
  })() : (al_equal(mty, "i8") ? xaBeX64Emit([31n, t1, 255n], s2) : (al_equal(mty, "i16") ? xaBeX64Emit([31n, t1, 65535n], s2) : xaBeX64Emit([56n, t1, t1], s2))));
  const s3 = (
    al_truthy(isCas)
      ? (() => {
        const stO = xaBeX64Emit([2n, t2, 5n, tmp3], s2b);
        if (al_equal(mty, "b1")) {
          const __th_1 = stO;
          const __th_2 = xaBeX64Emit([28n, t2, t2], __th_1);
          const __th_3 = xaBeX64Emit([140n, "ne", t2], __th_2);
          return xaBeX64Emit([141n, t2], __th_3);
        } else if (al_equal(mty, "i8")) {
          return xaBeX64Emit([31n, t2, 255n], stO);
        } else if (al_equal(mty, "i16")) {
          return xaBeX64Emit([31n, t2, 65535n], stO);
        } else {
          return xaBeX64Emit([56n, t2, t2], stO);
        }
      })()
      : s2b
  );
  const s4 = (() => {
    const __th_1 = s3;
    const __th_2 = xaBeX64Emit([2n, 0n, t0, 0n], __th_1);
    const __th_3 = xaBeX64Emit([0n, lloop], __th_2);
    const __th_4 = xaBeX64Emit([3n, 5n, tmp1, 0n], __th_3);
    return xaBeX64Emit([58n, 0n], __th_4);
  })();
  const s4b = (al_equal(mty, "b1") ? (() => {
    const __th_1 = s4;
    const __th_2 = xaBeX64Emit([31n, 0n, 255n], __th_1);
    const __th_3 = xaBeX64Emit([28n, 0n, 0n], __th_2);
    const __th_4 = xaBeX64Emit([140n, "ne", 0n], __th_3);
    return xaBeX64Emit([141n, 0n], __th_4);
  })() : (al_equal(mty, "i8") ? xaBeX64Emit([31n, 0n, 255n], s4) : (al_equal(mty, "i16") ? xaBeX64Emit([31n, 0n, 65535n], s4) : xaBeX64Emit([56n, 0n, 0n], s4))));
  const s4c = xaBeX64Emit([3n, 5n, tmp2, 0n], s4b);
  const s5 = (al_truthy(isCas) ? (() => {
    const __th_1 = s4c;
    const __th_2 = xaBeX64Emit([22n, 0n, t2], __th_1);
    const __th_3 = xaBeX64Emit([5n, "ne", lfail], __th_2);
    return xaBeX64Emit([1n, 0n, t1], __th_3);
  })() : (al_truthy(isXadd) ? (() => {
    const __th_1 = s4c;
    return xaBeX64Emit([23n, 0n, t1], __th_1);
  })() : (() => {
    const __th_1 = s4c;
    return xaBeX64Emit([1n, 0n, t1], __th_1);
  })()));
  const s5b = (al_equal(mty, "b1") ? xaBeX64Emit([31n, 0n, 1n], s5) : (al_equal(mty, "i8") ? xaBeX64Emit([31n, 0n, 255n], s5) : (al_equal(mty, "i16") ? xaBeX64Emit([31n, 0n, 65535n], s5) : xaBeX64Emit([56n, 0n, 0n], s5))));
  const s6 = (() => {
    const __th_1 = s5b;
    const __th_2 = xaBeX64Emit([57n, 0n], __th_1);
    const __th_3 = xaBeX64Emit([2n, 11n, 5n, tmp1], __th_2);
    const __th_4 = xaBeX64Emit([18n, 0n], __th_3);
    const __th_5 = xaBeX64Emit([2n, 0n, 5n, tmp0], __th_4);
    const __th_6 = xaBeX64Emit([26n, 11n, 0n], __th_5);
    const __th_7 = xaBeX64Emit([19n, 0n], __th_6);
    const __th_8 = xaBeX64Emit([25n, 11n, 0n], __th_7);
    const __th_9 = xaBeX64Emit([2n, 0n, 5n, tmp1], __th_8);
    const __th_10 = xaBeX64Emit([74n, t0, 0n, 11n], __th_9);
    const __th_11 = xaBeX64Emit([5n, "ne", lloop], __th_10);
    const __th_12 = xaBeX64Emit([4n, 11n, 1n], __th_11);
    const __th_13 = xaBeX64Emit([3n, 5n, tmp3, 11n], __th_12);
    const __th_14 = xaBeX64Emit([7n, ldone], __th_13);
    const __th_15 = xaBeX64Emit([0n, lfail], __th_14);
    const __th_16 = xaBeX64Emit([4n, 11n, 0n], __th_15);
    const __th_17 = xaBeX64Emit([3n, 5n, tmp3, 11n], __th_16);
    return xaBeX64Emit([0n, ldone], __th_17);
  })();
  const s9 = (al_truthy(saveRax) ? xaBeX64Emit([19n, 0n], s6) : s6);
  const s10 = (() => {
    const __th_1 = s9;
    const __th_2 = xaBeX64Emit([19n, t2], __th_1);
    const __th_3 = xaBeX64Emit([19n, t1], __th_2);
    const __th_4 = xaBeX64Emit([19n, t0], __th_3);
    return xaBeX64Emit([19n, 1n], __th_4);
  })();
  const s11 = (
    (d0Xloc === null)
      ? s10
      : (() => {
        const __th_1 = s10;
        const __th_2 = xaBeX64Emit([2n, 11n, 5n, tmp2], __th_1);
        const __th_3 = xaBeX64WrapRegWidth(11n, mty, true, __th_2);
        return xaBeX64StoreGpr(d0Xloc, 11n, __th_3);
      })()
  );
  if ((!(d1Xloc === null))) {
    const __th_1 = s11;
    const __th_2 = xaBeX64Emit([2n, 11n, 5n, tmp3], __th_1);
    return xaBeX64StoreGpr(d1Xloc, 11n, __th_2);
  } else {
    return s11;
  }
}

/** SIMD type helper: (list ety lanes eb tot-bytes) */
function xaBeX64VecInfo(vty) {
  if ((pairp(vty) && al_eq(head(vty), sym("vec")))) {
    const ety = String(nth(1n, vty));
    const lanes = nth(2n, vty);
    const eb = xaAirScalarTypeBytes(ety);
    return [ety, lanes, eb, al_wrap((lanes * eb))];
  } else {
    return ["f64", 2n, 8n, 16n];
  }
}

/** Lower 128-bit (or sub-128-bit 4B/8B) vector memory loads into an XMM register or SIMD spill slot. */
function xaBeX64EmitVLoad(d0Xloc, d0Ty, rem, locMap, vmap, fr, dataMap, st) {
  const vi = xaBeX64VecInfo(d0Ty);
  const tb = nth(3n, vi);
  const dx = xaBeX64OpXmmId(d0Xloc);
  const tx = ((dx >= 0n) ? dx : xaBeX64PickXmmTemp(null));
  const areg = xaBeX64PickGprTemp(null);
  const tmp0 = xaBeX64FrTmp0(fr);
  const tmp1 = xaBeX64FrTmp1(fr);
  const s0 = ((dx < 0n) ? xaBeX64Emit([98n, 5n, tmp0, tx], st) : st);
  const s1 = (() => {
    const __th_1 = s0;
    const __th_2 = xaBeX64Emit([3n, 5n, tmp1, areg], __th_1);
    const __th_3 = xaBeX64EmitAddrAdd(areg, nth(0n, rem), nth(1n, rem), locMap, vmap, fr, dataMap, __th_2);
    const __th_4 = xaBeX64Emit(((tb <= 4n) ? [114n, tx, areg, 0n] : ((tb <= 8n) ? [95n, tx, areg, 0n] : [97n, tx, areg, 0n])), __th_3);
    const __th_5 = xaBeX64Emit([2n, areg, 5n, tmp1], __th_4);
    return xaBeX64StoreXmm(d0Xloc, tx, fr, __th_5);
  })();
  if ((dx < 0n)) {
    return xaBeX64Emit([97n, tx, 5n, tmp0], s1);
  } else {
    return s1;
  }
}

/** Lower 128-bit (or sub-128-bit 4B/8B) vector memory stores from an XMM operand. */
function xaBeX64EmitVStore(vty, rem, locMap, vmap, fr, dataMap, st) {
  const vi = xaBeX64VecInfo(vty);
  const tb = nth(3n, vi);
  const tx = xaBeX64PickXmmTemp(null);
  const areg = xaBeX64PickGprTemp(null);
  const tmp0 = xaBeX64FrTmp0(fr);
  const tmp1 = xaBeX64FrTmp1(fr);
  const __th_1 = st;
  const __th_2 = xaBeX64Emit([98n, 5n, tmp0, tx], __th_1);
  const __th_3 = xaBeX64Emit([3n, 5n, tmp1, areg], __th_2);
  const __th_4 = xaBeX64EmitAddrAdd(areg, nth(0n, rem), nth(1n, rem), locMap, vmap, fr, dataMap, __th_3);
  const __th_5 = xaBeX64LoadOpXmm(nth(2n, rem), tx, locMap, vmap, fr, dataMap, __th_4);
  const __th_6 = xaBeX64Emit(((tb <= 4n) ? [115n, areg, 0n, tx] : ((tb <= 8n) ? [96n, areg, 0n, tx] : [98n, areg, 0n, tx])), __th_5);
  const __th_7 = xaBeX64Emit([2n, areg, 5n, tmp1], __th_6);
  return xaBeX64Emit([97n, tx, 5n, tmp0], __th_7);
}

/** Lower v.broadcast by replicating a scalar across all 128-bit XMM lanes (movddup, shifts+punpcklqdq, or byte-splat multiply). */
function xaBeX64EmitVBroadcast(d0Xloc, d0Ty, srcOp, locMap, vmap, fr, dataMap, st) {
  const vi = xaBeX64VecInfo(d0Ty);
  const ety = nth(0n, vi);
  const dx = xaBeX64OpXmmId(d0Xloc);
  const tx = ((dx >= 0n) ? dx : xaBeX64PickXmmTemp(null));
  const tmp0 = xaBeX64FrTmp0(fr);
  const tmp1 = xaBeX64FrTmp1(fr);
  const s0 = ((dx < 0n) ? xaBeX64Emit([98n, 5n, tmp0, tx], st) : st);
  const s1 = (al_equal(ety, "f64") ? (() => {
    const __th_1 = s0;
    const __th_2 = xaBeX64LoadOpXmm(srcOp, tx, locMap, vmap, fr, dataMap, __th_1);
    return xaBeX64Emit([101n, tx, tx], __th_2);
  })() : (al_equal(ety, "f32") ? (() => {
    const t0 = xaBeX64PickGprTemp(null);
    const __th_1 = s0;
    const __th_2 = xaBeX64Emit([3n, 5n, tmp1, t0], __th_1);
    const __th_3 = xaBeX64LoadOpXmmTyped(srcOp, "f32", tx, locMap, vmap, fr, dataMap, __th_2);
    const __th_4 = xaBeX64Emit([80n, 11n, tx], __th_3);
    const __th_5 = xaBeX64Emit([56n, 11n, 11n], __th_4);
    const __th_6 = xaBeX64Emit([1n, t0, 11n], __th_5);
    const __th_7 = xaBeX64Emit([34n, t0, 32n], __th_6);
    const __th_8 = xaBeX64Emit([25n, 11n, t0], __th_7);
    const __th_9 = xaBeX64Emit([79n, tx, 11n], __th_8);
    const __th_10 = xaBeX64Emit([85n, tx, tx], __th_9);
    return xaBeX64Emit([2n, t0, 5n, tmp1], __th_10);
  })() : (al_equal(ety, "i64") ? (() => {
    const __th_1 = s0;
    const __th_2 = xaBeX64LoadOpGpr(srcOp, 11n, locMap, vmap, fr, null, dataMap, __th_1);
    const __th_3 = xaBeX64Emit([79n, tx, 11n], __th_2);
    return xaBeX64Emit([85n, tx, tx], __th_3);
  })() : (al_equal(ety, "i32") ? (() => {
    const t0 = xaBeX64PickGprTemp(null);
    const __th_1 = s0;
    const __th_2 = xaBeX64Emit([3n, 5n, tmp1, t0], __th_1);
    const __th_3 = xaBeX64LoadOpGpr(srcOp, 11n, locMap, vmap, fr, null, dataMap, __th_2);
    const __th_4 = xaBeX64Emit([56n, 11n, 11n], __th_3);
    const __th_5 = xaBeX64Emit([1n, t0, 11n], __th_4);
    const __th_6 = xaBeX64Emit([34n, t0, 32n], __th_5);
    const __th_7 = xaBeX64Emit([25n, 11n, t0], __th_6);
    const __th_8 = xaBeX64Emit([79n, tx, 11n], __th_7);
    const __th_9 = xaBeX64Emit([85n, tx, tx], __th_8);
    return xaBeX64Emit([2n, t0, 5n, tmp1], __th_9);
  })() : (() => {
    const t0 = xaBeX64PickGprTemp(null);
    const mask = (al_equal(ety, "i16") ? 65535n : 255n);
    const mulK = (al_equal(ety, "i16") ? 281479271743489n : 72340172838076673n);
    const __th_1 = s0;
    const __th_2 = xaBeX64Emit([3n, 5n, tmp1, t0], __th_1);
    const __th_3 = xaBeX64LoadOpGpr(srcOp, 11n, locMap, vmap, fr, null, dataMap, __th_2);
    const __th_4 = xaBeX64Emit([31n, 11n, mask], __th_3);
    const __th_5 = xaBeX64Emit([4n, t0, mulK], __th_4);
    const __th_6 = xaBeX64Emit([37n, 11n, t0], __th_5);
    const __th_7 = xaBeX64Emit([79n, tx, 11n], __th_6);
    const __th_8 = xaBeX64Emit([85n, tx, tx], __th_7);
    return xaBeX64Emit([2n, t0, 5n, tmp1], __th_8);
  })()))));
  const s2 = xaBeX64StoreXmm(d0Xloc, tx, fr, s1);
  if ((dx < 0n)) {
    return xaBeX64Emit([97n, tx, 5n, tmp0], s2);
  } else {
    return s2;
  }
}

/** Emit scalar emulation for one SIMD lane (f32 or integer i8/i16/i32/i64) operating in tmp0/tmp1/tmp2. */
function xaBeX64SimdLaneStep(opstr, ety, off, tmp0, tmp1, tmp2, tx, t2, st) {
  const dA = al_wrap((tmp0 + off));
  const dB = al_wrap((tmp1 + off));
  const dC = al_wrap((tmp2 + off));
  if (al_equal(ety, "f64")) {
    return st;
  } else if (al_equal(ety, "f32")) {
    if (al_equal(opstr, "v.add")) {
      const __th_1 = st;
      const __th_2 = xaBeX64Emit([114n, tx, 5n, dA], __th_1);
      const __th_3 = xaBeX64Emit([114n, t2, 5n, dB], __th_2);
      const __th_4 = xaBeX64Emit([118n, tx, t2], __th_3);
      return xaBeX64Emit([115n, 5n, dA, tx], __th_4);
    } else if (al_equal(opstr, "v.mul")) {
      const __th_1 = st;
      const __th_2 = xaBeX64Emit([114n, tx, 5n, dA], __th_1);
      const __th_3 = xaBeX64Emit([114n, t2, 5n, dB], __th_2);
      const __th_4 = xaBeX64Emit([119n, tx, t2], __th_3);
      return xaBeX64Emit([115n, 5n, dA, tx], __th_4);
    } else if (al_equal(opstr, "v.fma")) {
      const __th_1 = st;
      const __th_2 = xaBeX64Emit([114n, tx, 5n, dA], __th_1);
      const __th_3 = xaBeX64Emit([114n, t2, 5n, dB], __th_2);
      const __th_4 = xaBeX64Emit([116n, tx, tx], __th_3);
      const __th_5 = xaBeX64Emit([116n, t2, t2], __th_4);
      const __th_6 = xaBeX64Emit([88n, tx, t2], __th_5);
      const __th_7 = xaBeX64Emit([114n, t2, 5n, dC], __th_6);
      const __th_8 = xaBeX64Emit([116n, t2, t2], __th_7);
      const __th_9 = xaBeX64Emit([86n, tx, t2], __th_8);
      const __th_10 = xaBeX64Emit([117n, tx, tx], __th_9);
      return xaBeX64Emit([115n, 5n, dA, tx], __th_10);
    } else {
      const lfR = xaBeX64NewLbl(".Lvf32cf_", st);
      const lf = head(lfR);
      const ldnR = xaBeX64NewLbl(".Lvf32cd_", tail(lfR));
      const ldn = head(ldnR);
      const __th_1 = tail(ldnR);
      const __th_2 = xaBeX64Emit([114n, tx, 5n, dA], __th_1);
      const __th_3 = xaBeX64Emit([114n, t2, 5n, dB], __th_2);
      const __th_4 = xaBeX64Emit([116n, tx, tx], __th_3);
      const __th_5 = xaBeX64Emit([116n, t2, t2], __th_4);
      const __th_6 = xaBeX64Emit([91n, tx, t2], __th_5);
      const __th_7 = xaBeX64Emit([5n, "b", lf], __th_6);
      const __th_8 = xaBeX64Emit([5n, "ne", lf], __th_7);
      const __th_9 = xaBeX64Emit([4n, 11n, -1n], __th_8);
      const __th_10 = xaBeX64Emit([7n, ldn], __th_9);
      const __th_11 = xaBeX64Emit([0n, lf], __th_10);
      const __th_12 = xaBeX64Emit([4n, 11n, 0n], __th_11);
      const __th_13 = xaBeX64Emit([0n, ldn], __th_12);
      return xaBeX64Emit([136n, 5n, dA, 11n], __th_13);
    }
  } else {
    const ldIns = (al_equal(ety, "i8") ? 38n : (al_equal(ety, "i32") ? 135n : 2n));
    const s1 = (
      al_equal(ety, "i16")
        ? (() => {
          const __th_1 = st;
          const __th_2 = xaBeX64Emit([38n, 0n, 5n, dA], __th_1);
          const __th_3 = xaBeX64Emit([38n, 11n, 5n, al_wrap((dA + 1n))], __th_2);
          const __th_4 = xaBeX64Emit([34n, 11n, 8n], __th_3);
          return xaBeX64Emit([25n, 0n, 11n], __th_4);
        })()
        : xaBeX64Emit([ldIns, 0n, 5n, dA], st)
    );
    const s2 = (
      al_equal(ety, "i16")
        ? (() => {
          const __th_1 = s1;
          const __th_2 = xaBeX64Emit([38n, 11n, 5n, dB], __th_1);
          const __th_3 = xaBeX64Emit([18n, 0n], __th_2);
          const __th_4 = xaBeX64Emit([38n, 0n, 5n, al_wrap((dB + 1n))], __th_3);
          const __th_5 = xaBeX64Emit([34n, 0n, 8n], __th_4);
          const __th_6 = xaBeX64Emit([25n, 11n, 0n], __th_5);
          return xaBeX64Emit([19n, 0n], __th_6);
        })()
        : xaBeX64Emit([ldIns, 11n, 5n, dB], s1)
    );
    const s3 = (al_equal(opstr, "v.add") ? xaBeX64Emit([23n, 0n, 11n], s2) : (al_equal(opstr, "v.mul") ? xaBeX64Emit([37n, 0n, 11n], s2) : (al_equal(opstr, "v.fma") ? (() => {
      const s3a = xaBeX64Emit([37n, 0n, 11n], s2);
      if (al_equal(ety, "i16")) {
        const __th_1 = s3a;
        const __th_2 = xaBeX64Emit([38n, 11n, 5n, dC], __th_1);
        const __th_3 = xaBeX64Emit([23n, 0n, 11n], __th_2);
        const __th_4 = xaBeX64Emit([38n, 11n, 5n, al_wrap((dC + 1n))], __th_3);
        const __th_5 = xaBeX64Emit([34n, 11n, 8n], __th_4);
        return xaBeX64Emit([23n, 0n, 11n], __th_5);
      } else {
        const __th_1 = s3a;
        const __th_2 = xaBeX64Emit([ldIns, 11n, 5n, dC], __th_1);
        return xaBeX64Emit([23n, 0n, 11n], __th_2);
      }
    })() : (() => {
      const __th_1 = s2;
      const __th_2 = xaBeX64Emit([22n, 0n, 11n], __th_1);
      const __th_3 = xaBeX64Emit([4n, 0n, 0n], __th_2);
      const __th_4 = xaBeX64Emit([4n, 11n, -1n], __th_3);
      return xaBeX64Emit([76n, "e", 0n, 11n], __th_4);
    })())));
    if (al_equal(ety, "i8")) {
      return xaBeX64Emit([39n, 5n, dA, 0n], s3);
    } else if (al_equal(ety, "i16")) {
      const __th_1 = s3;
      const __th_2 = xaBeX64Emit([39n, 5n, dA, 0n], __th_1);
      const __th_3 = xaBeX64Emit([35n, 0n, 8n], __th_2);
      return xaBeX64Emit([39n, 5n, al_wrap((dA + 1n)), 0n], __th_3);
    } else if (al_equal(ety, "i32")) {
      return xaBeX64Emit([136n, 5n, dA, 0n], s3);
    } else {
      return xaBeX64Emit([3n, 5n, dA, 0n], s3);
    }
  }
}

/** Unroll scalar lane-by-lane emulation for SIMD ops without a baseline SSE2 instruction (e.g. v.cmpeq f64, i32/f32 ops). */
function xaBeX64SimdLaneLoop(opstr, ety, idx, lanes, eb, tmp0, tmp1, tmp2, tx, t2, st) {
  if ((idx >= lanes)) {
    return st;
  } else {
    const off = al_wrap((idx * eb));
    const st1 = (
      (al_equal(ety, "f64") && al_equal(opstr, "v.cmpeq"))
        ? (() => {
          const lfR = xaBeX64NewLbl(".Lvf64cf_", st);
          const lf = head(lfR);
          const ldnR = xaBeX64NewLbl(".Lvf64cd_", tail(lfR));
          const ldn = head(ldnR);
          const __th_1 = tail(ldnR);
          const __th_2 = xaBeX64Emit([95n, tx, 5n, al_wrap((tmp0 + off))], __th_1);
          const __th_3 = xaBeX64Emit([95n, t2, 5n, al_wrap((tmp1 + off))], __th_2);
          const __th_4 = xaBeX64Emit([91n, tx, t2], __th_3);
          const __th_5 = xaBeX64Emit([5n, "b", lf], __th_4);
          const __th_6 = xaBeX64Emit([5n, "ne", lf], __th_5);
          const __th_7 = xaBeX64Emit([4n, 11n, -1n], __th_6);
          const __th_8 = xaBeX64Emit([7n, ldn], __th_7);
          const __th_9 = xaBeX64Emit([0n, lf], __th_8);
          const __th_10 = xaBeX64Emit([4n, 11n, 0n], __th_9);
          const __th_11 = xaBeX64Emit([0n, ldn], __th_10);
          return xaBeX64Emit([3n, 5n, al_wrap((tmp0 + off)), 11n], __th_11);
        })()
        : xaBeX64SimdLaneStep(opstr, ety, off, tmp0, tmp1, tmp2, tx, t2, st)
    );
    return xaBeX64SimdLaneLoop(opstr, ety, al_wrap((idx + 1n)), lanes, eb, tmp0, tmp1, tmp2, tx, t2, st1);
  }
}

/** Spill vector inputs into tmp0..tmp2, run scalar lane-by-lane emulation, and reload the 128-bit result. */
function xaBeX64EmitVLaneOp(opstr, d0Xloc, vty, opA, opB, opC, locMap, vmap, fr, dataMap, st) {
  const vi = xaBeX64VecInfo(vty);
  const ety = nth(0n, vi);
  const lanes = nth(1n, vi);
  const eb = nth(2n, vi);
  const tmp0 = xaBeX64FrTmp0(fr);
  const tmp1 = xaBeX64FrTmp1(fr);
  const tmp2 = xaBeX64FrTmp2(fr);
  const bx = (
    ((!(opB === null)) && al_eq(xaAirVOpTag(opB), sym("var")))
      ? xaBeX64OpXmmId(xaBeX64VregLoc(xaAirVOpArg1(opB), locMap, vmap, fr))
      : -1n
  );
  const cx = (
    ((!(opC === null)) && al_eq(xaAirVOpTag(opC), sym("var")))
      ? xaBeX64OpXmmId(xaBeX64VregLoc(xaAirVOpArg1(opC), locMap, vmap, fr))
      : -1n
  );
  const tx = xaBeX64PickXmmTemp([bx, cx]);
  const t2 = xaBeX64PickXmmTemp([tx, bx, cx]);
  const isFl = (al_equal(ety, "f64") || al_equal(ety, "f32"));
  const s0 = (() => {
    const __th_1 = st;
    const __th_2 = xaBeX64Emit([12n, 4n, 32n], __th_1);
    const __th_3 = xaBeX64Emit([98n, 4n, 0n, tx], __th_2);
    return xaBeX64Emit([98n, 4n, 16n, t2], __th_3);
  })();
  const s1 = (al_truthy(isFl) ? s0 : xaBeX64Emit([18n, 0n], s0));
  const s2 = (() => {
    const __th_1 = s1;
    const __th_2 = xaBeX64LoadOpXmm(opA, tx, locMap, vmap, fr, dataMap, __th_1);
    const __th_3 = xaBeX64Emit([98n, 5n, tmp0, tx], __th_2);
    const __th_4 = xaBeX64LoadOpXmm(opB, tx, locMap, vmap, fr, dataMap, __th_3);
    return xaBeX64Emit([98n, 5n, tmp1, tx], __th_4);
  })();
  const s3 = (
    (opC === null)
      ? s2
      : (() => {
        const __th_1 = s2;
        const __th_2 = xaBeX64LoadOpXmm(opC, tx, locMap, vmap, fr, dataMap, __th_1);
        return xaBeX64Emit([98n, 5n, tmp2, tx], __th_2);
      })()
  );
  const s4 = xaBeX64SimdLaneLoop(opstr, ety, 0n, lanes, eb, tmp0, tmp1, tmp2, tx, t2, s3);
  const s5 = (al_truthy(isFl) ? s4 : xaBeX64Emit([19n, 0n], s4));
  const s6 = (() => {
    const __th_1 = s5;
    const __th_2 = xaBeX64Emit([97n, t2, 4n, 16n], __th_1);
    const __th_3 = xaBeX64Emit([97n, tx, 4n, 0n], __th_2);
    return xaBeX64Emit([12n, 4n, -32n], __th_3);
  })();
  const dx = xaBeX64OpXmmId(d0Xloc);
  if ((dx >= 0n)) {
    return xaBeX64Emit([97n, dx, 5n, tmp0], s6);
  } else {
    return xaBeX64MovXloc(d0Xloc, cons(sym("mem-simd"), tmp0), fr, s6);
  }
}

/** Lower v.add, v.mul, and v.cmpeq using native SSE2 (addpd, mulpd, pcmpeqb) when available, else lane emulation. */
function xaBeX64EmitVBinop(opstr, d0Xloc, args, valtbl, locMap, vmap, fr, dataMap, st) {
  const opA = nth(0n, args);
  const opB = nth(1n, args);
  const vty = xaAirVOpType(opA, valtbl);
  const vi = xaBeX64VecInfo(vty);
  const ety = nth(0n, vi);
  const lanes = nth(1n, vi);
  if ((al_equal(opstr, "v.add") && al_equal(ety, "f64") && (lanes === 2n))) {
    return xaBeX64EmitXmmBinopEx(99n, d0Xloc, opA, opB, locMap, vmap, fr, dataMap, st, "f64", null, true);
  } else if ((al_equal(opstr, "v.mul") && al_equal(ety, "f64") && (lanes === 2n))) {
    return xaBeX64EmitXmmBinopEx(100n, d0Xloc, opA, opB, locMap, vmap, fr, dataMap, st, "f64", null, true);
  } else if ((al_equal(opstr, "v.cmpeq") && al_equal(ety, "i8") && (lanes === 16n))) {
    return xaBeX64EmitXmmBinopEx(82n, d0Xloc, opA, opB, locMap, vmap, fr, dataMap, st, "i64", null, true);
  } else {
    return xaBeX64EmitVLaneOp(opstr, d0Xloc, vty, opA, opB, null, locMap, vmap, fr, dataMap, st);
  }
}

/** Find an allocated XMM operand, or report that it needs materialization. */
function xaBeX64OpXmmReg(op, locMap, vmap, fr) {
  if (al_eq(xaAirVOpTag(op), sym("var"))) {
    return xaBeX64OpXmmId(xaBeX64VregLoc(xaAirVOpArg1(op), locMap, vmap, fr));
  } else {
    return -1n;
  }
}

/** Emit the SSE2 fallback with private temporaries for its destructive multiply/add. */
function xaBeX64EmitSoftFma(simd16P, ety, d0Xloc, opA, opB, opC, locMap, vmap, fr, dataMap, st) {
  const f32P = al_equal(ety, "f32");
  const dx = xaBeX64OpXmmId(d0Xloc);
  const rD = ((dx >= 0n) ? dx : xaBeX64PickXmmTemp(null));
  const bx = xaBeX64OpXmmReg(opB, locMap, vmap, fr);
  const cx = xaBeX64OpXmmReg(opC, locMap, vmap, fr);
  const t1 = xaBeX64PickXmmTemp([rD, cx, bx]);
  const t2 = xaBeX64PickXmmTemp([rD, t1, cx]);
  const tmp0 = xaBeX64FrTmp0(fr);
  const tmp1 = xaBeX64FrTmp1(fr);
  const tmp2 = xaBeX64FrTmp2(fr);
  const s0 = ((dx < 0n) ? xaBeX64Emit(xaBeX64XmmSaveIns(fr, 5n, tmp0, rD), st) : st);
  const s1 = (() => {
    const __th_1 = s0;
    const __th_2 = xaBeX64Emit(xaBeX64XmmSaveIns(fr, 5n, tmp1, t1), __th_1);
    const __th_3 = xaBeX64Emit(xaBeX64XmmSaveIns(fr, 5n, tmp2, t2), __th_2);
    const __th_4 = xaBeX64LoadOpXmmTyped(opA, ety, t1, locMap, vmap, fr, dataMap, __th_3);
    const __th_5 = xaBeX64LoadOpXmmTyped(opB, ety, t2, locMap, vmap, fr, dataMap, __th_4);
    return xaBeX64LoadOpXmmTyped(opC, ety, rD, locMap, vmap, fr, dataMap, __th_5);
  })();
  const s2 = (al_truthy(f32P) ? (() => {
    const __th_1 = s1;
    const __th_2 = xaBeX64Emit([116n, t1, t1], __th_1);
    const __th_3 = xaBeX64Emit([116n, t2, t2], __th_2);
    const __th_4 = xaBeX64Emit([116n, rD, rD], __th_3);
    const __th_5 = xaBeX64Emit([88n, t1, t2], __th_4);
    const __th_6 = xaBeX64Emit([86n, rD, t1], __th_5);
    return xaBeX64Emit([117n, rD, rD], __th_6);
  })() : ((!al_truthy(simd16P)) ? (() => {
    const __th_1 = s1;
    const __th_2 = xaBeX64Emit([88n, t1, t2], __th_1);
    return xaBeX64Emit([86n, rD, t1], __th_2);
  })() : (() => {
    const __th_1 = s1;
    const __th_2 = xaBeX64Emit([100n, t1, t2], __th_1);
    return xaBeX64Emit([99n, rD, t1], __th_2);
  })()));
  const s3 = (() => {
    const __th_1 = s2;
    const __th_2 = xaBeX64Emit(xaBeX64XmmRestIns(fr, t2, 5n, tmp2), __th_1);
    const __th_3 = xaBeX64Emit(xaBeX64XmmRestIns(fr, t1, 5n, tmp1), __th_2);
    return xaBeX64StoreXmm(d0Xloc, rD, fr, __th_3);
  })();
  if ((dx < 0n)) {
    return xaBeX64Emit(xaBeX64XmmRestIns(fr, rD, 5n, tmp0), s3);
  } else {
    return s3;
  }
}

/**
 * Reuse allocated multiplicands and select scalar XMM or packed YMM FMA for the result.
 * Borrow a register for a spilled input or when loading the addend would overwrite a multiplicand.
 */
function xaBeX64EmitHwFma(packedP, ety, dst, opA, opB, opC, locMap, vmap, fr, dataMap, st) {
  const dx = xaBeX64OpXmmId(dst);
  const ax = xaBeX64OpXmmReg(opA, locMap, vmap, fr);
  const bx = xaBeX64OpXmmReg(opB, locMap, vmap, fr);
  const cx = xaBeX64OpXmmReg(opC, locMap, vmap, fr);
  const rd = ((dx >= 0n) ? dx : xaBeX64PickXmmTemp([ax, bx, cx]));
  const forbid = [rd, ax, bx, cx];
  const saveA = (al_bool((ax < 0n)) || (al_bool((ax === rd)) && al_bool((!(cx === rd)))));
  const ra = (al_truthy(saveA) ? xaBeX64PickXmmTemp(forbid) : ax);
  const sameAb = (al_truthy(saveA) ? al_equal(opA, opB) : null);
  const saveB = (
    al_bool((!al_truthy(sameAb))) &&
    (al_bool((bx < 0n)) || (al_bool((bx === rd)) && al_bool((!(cx === rd)))))
  );
  const rb = (al_truthy(sameAb) ? ra : (al_truthy(saveB) ? xaBeX64PickXmmTemp(cons(ra, forbid)) : bx));
  const tmp0 = xaBeX64FrTmp0(fr);
  const tmp1 = xaBeX64FrTmp1(fr);
  const tmp2 = xaBeX64FrTmp2(fr);
  const s0 = ((dx < 0n) ? xaBeX64Emit(xaBeX64XmmSaveIns(fr, 5n, tmp0, rd), st) : st);
  const s1 = (
    al_truthy(saveA)
      ? (() => {
        const __th_1 = s0;
        const __th_2 = xaBeX64Emit(xaBeX64XmmSaveIns(fr, 5n, tmp1, ra), __th_1);
        return xaBeX64LoadOpXmmTyped(opA, ety, ra, locMap, vmap, fr, dataMap, __th_2);
      })()
      : s0
  );
  const s2 = (
    al_truthy(saveB)
      ? (() => {
        const __th_1 = s1;
        const __th_2 = xaBeX64Emit(xaBeX64XmmSaveIns(fr, 5n, tmp2, rb), __th_1);
        return xaBeX64LoadOpXmmTyped(opB, ety, rb, locMap, vmap, fr, dataMap, __th_2);
      })()
      : s1
  );
  const opc = (al_truthy(packedP) ? (al_equal(ety, "f32") ? 125n : 110n) : (al_equal(ety, "f32") ? 162n : 161n));
  const s3 = (() => {
    const __th_1 = s2;
    const __th_2 = xaBeX64LoadOpXmmTyped(opC, ety, rd, locMap, vmap, fr, dataMap, __th_1);
    return xaBeX64Emit([opc, rd, ra, rb], __th_2);
  })();
  const s3a = (al_truthy(packedP) ? xaBeX64Emit([105n], s3) : s3);
  const s4 = (al_truthy(saveB) ? xaBeX64Emit(xaBeX64XmmRestIns(fr, rb, 5n, tmp2), s3a) : s3a);
  const s5 = (al_truthy(saveA) ? xaBeX64Emit(xaBeX64XmmRestIns(fr, ra, 5n, tmp1), s4) : s4);
  const s6 = xaBeX64StoreXmm(dst, rd, fr, s5);
  if ((dx < 0n)) {
    return xaBeX64Emit(xaBeX64XmmRestIns(fr, rd, 5n, tmp0), s6);
  } else {
    return s6;
  }
}

/** Guard FMA3 with the existing CPU/OS feature flag and keep the SSE2 fallback out of the hot path. */
function xaBeX64EmitHwFmaCore(simd16P, ety, dst, opA, opB, opC, locMap, vmap, fr, dataMap, st) {
  const ls = xaBeX64NewLbl(".Lfmasf_", st);
  const ld = xaBeX64NewLbl(".Lfmadn_", tail(ls));
  const s0 = (() => {
    const __th_1 = tail(ld);
    const __th_2 = xaBeX64Emit([16n, 11n, "rt_has_avx2_fma"], __th_1);
    const __th_3 = xaBeX64Emit([28n, 11n, 11n], __th_2);
    const __th_4 = xaBeX64Emit([5n, "e", head(ls)], __th_3);
    const __th_5 = xaBeX64EmitHwFma(simd16P, ety, dst, opA, opB, opC, locMap, vmap, fr, dataMap, __th_4);
    return xaBeX64Emit([0n, head(ld)], __th_5);
  })();
  const s1 = [[[0n, head(ls)]], null, nth(2n, s0)];
  const s2 = (
    (al_truthy(simd16P) && al_equal(ety, "f32"))
      ? xaBeX64EmitVLaneOp("v.fma", dst, [sym("vec"), sym("f32"), 4n], opA, opB, opC, locMap, vmap, fr, dataMap, s1)
      : xaBeX64EmitSoftFma(simd16P, ety, dst, opA, opB, opC, locMap, vmap, fr, dataMap, s1)
  );
  return [nth(0n, s0), xaAppendFast(cons([7n, head(ld)], nth(0n, s2)), nth(1n, s0)), nth(2n, s2)];
}

/** Lower v.fma using runtime-checked FMA3 for (vec f64 2) and (vec f32 4), or lane emulation for other vector types. */
function xaBeX64EmitVFma(d0Xloc, args, valtbl, locMap, vmap, fr, dataMap, st) {
  const opA = nth(0n, args);
  const opB = nth(1n, args);
  const opC = nth(2n, args);
  const vty = xaAirVOpType(opA, valtbl);
  const vi = xaBeX64VecInfo(vty);
  const ety = nth(0n, vi);
  const lanes = nth(1n, vi);
  if (((al_equal(ety, "f64") && (lanes === 2n)) || (al_equal(ety, "f32") && (lanes === 4n)))) {
    return xaBeX64EmitHwFmaCore(true, ety, d0Xloc, opA, opB, opC, locMap, vmap, fr, dataMap, st);
  } else {
    return xaBeX64EmitVLaneOp("v.fma", d0Xloc, vty, opA, opB, opC, locMap, vmap, fr, dataMap, st);
  }
}

/** Extract the high-byte sign bit of each multi-byte lane from a pmovmskb result into consecutive low bits. */
function xaBeX64PackMovemaskLoop(idx, lanes, eb, rd, tmp0, st) {
  if ((idx >= lanes)) {
    return st;
  } else {
    const st1 = (() => {
      const __th_1 = st;
      const __th_2 = xaBeX64Emit([2n, 11n, 5n, tmp0], __th_1);
      const __th_3 = xaBeX64Emit([35n, 11n, al_wrap((al_wrap((idx * eb)) + al_wrap((eb - 1n))))], __th_2);
      return xaBeX64Emit([31n, 11n, 1n], __th_3);
    })();
    return xaBeX64PackMovemaskLoop(al_wrap((idx + 1n)), lanes, eb, rd, tmp0, (
      (idx === 0n)
        ? xaBeX64Emit([25n, rd, 11n], st1)
        : (() => {
          const __th_1 = st1;
          const __th_2 = xaBeX64Emit([34n, 11n, idx], __th_1);
          return xaBeX64Emit([25n, rd, 11n], __th_2);
        })()
    ));
  }
}

/** Lower v.movemask via SSE2 `pmovmskb`, masking for sub-16-byte vectors or packing wider-lane sign bits. */
function xaBeX64EmitVMovemask(d0Xloc, srcOp, valtbl, locMap, vmap, fr, dataMap, st) {
  const vty = xaAirVOpType(srcOp, valtbl);
  const vi = xaBeX64VecInfo(vty);
  const lanes = nth(1n, vi);
  const eb = nth(2n, vi);
  const dg = xaBeX64OpGprId(d0Xloc);
  const t0 = ((dg >= 0n) ? dg : xaBeX64PickGprTemp(null));
  const tx = xaBeX64PickXmmTemp(null);
  const tmp0 = xaBeX64FrTmp0(fr);
  const tmp1 = xaBeX64FrTmp1(fr);
  const s0 = ((dg < 0n) ? xaBeX64Emit([3n, 5n, tmp1, t0], st) : st);
  const s1 = (() => {
    const __th_1 = s0;
    const __th_2 = xaBeX64Emit([98n, 5n, tmp0, tx], __th_1);
    const __th_3 = xaBeX64LoadOpXmm(srcOp, tx, locMap, vmap, fr, dataMap, __th_2);
    const __th_4 = xaBeX64Emit([84n, t0, tx], __th_3);
    return xaBeX64Emit([97n, tx, 5n, tmp0], __th_4);
  })();
  const s2 = (
    (eb === 1n)
      ? (() => {
        const lmask = al_wrap((al_wrap((1n << (lanes & 63n))) - 1n));
        if ((lanes < 16n)) {
          return xaBeX64Emit([31n, t0, lmask], s1);
        } else {
          return s1;
        }
      })()
      : (() => {
        const __th_1 = s1;
        const __th_2 = xaBeX64Emit([3n, 5n, tmp0, t0], __th_1);
        const __th_3 = xaBeX64Emit([4n, t0, 0n], __th_2);
        return xaBeX64PackMovemaskLoop(0n, lanes, eb, t0, tmp0, __th_3);
      })()
  );
  const s3 = xaBeX64StoreGpr(d0Xloc, t0, s2);
  if ((dg < 0n)) {
    return xaBeX64Emit([2n, t0, 5n, tmp1], s3);
  } else {
    return s3;
  }
}

/** Emit one horizontal floating-point reduction step (add, mul, or NaN-propagating min/max) on XMM accumulators. */
function xaBeX64SimdRedFloatStep(rop, ety, dX, tx, t2, st) {
  const s0 = (
    al_equal(ety, "f32")
      ? (() => {
        const __th_1 = st;
        const __th_2 = xaBeX64Emit([114n, t2, 5n, dX], __th_1);
        return xaBeX64Emit([116n, t2, t2], __th_2);
      })()
      : xaBeX64Emit([95n, t2, 5n, dX], st)
  );
  if (al_equal(rop, "mul")) {
    return xaBeX64Emit([88n, tx, t2], s0);
  } else if ((al_equal(rop, "min") || al_equal(rop, "max"))) {
    const lskR = xaBeX64NewLbl(".Lvrfs_", s0);
    const lsk = head(lskR);
    const lcpR = xaBeX64NewLbl(".Lvrfc_", tail(lskR));
    const lcp = head(lcpR);
    const cc = (al_equal(rop, "min") ? "ae" : "be");
    const __th_1 = tail(lcpR);
    const __th_2 = xaBeX64Emit([91n, tx, tx], __th_1);
    const __th_3 = xaBeX64Emit([5n, "b", lsk], __th_2);
    const __th_4 = xaBeX64Emit([91n, t2, t2], __th_3);
    const __th_5 = xaBeX64Emit([5n, "b", lcp], __th_4);
    const __th_6 = xaBeX64Emit([91n, t2, tx], __th_5);
    const __th_7 = xaBeX64Emit([5n, cc, lsk], __th_6);
    const __th_8 = xaBeX64Emit([0n, lcp], __th_7);
    const __th_9 = xaBeX64Emit([94n, tx, t2], __th_8);
    return xaBeX64Emit([0n, lsk], __th_9);
  } else {
    return xaBeX64Emit([86n, tx, t2], s0);
  }
}

/** Unroll horizontal floating-point vector reduction across lanes 1..N-1. */
function xaBeX64SimdRedFloatLoop(rop, ety, idx, lanes, eb, tmp0, tx, t2, st) {
  if ((idx >= lanes)) {
    return st;
  } else {
    return xaBeX64SimdRedFloatLoop(rop, ety, al_wrap((idx + 1n)), lanes, eb, tmp0, tx, t2, xaBeX64SimdRedFloatStep(rop, ety, al_wrap((tmp0 + al_wrap((idx * eb)))), tx, t2, st));
  }
}

/** Unroll horizontal integer vector reduction (add/mul/and/or/xor/signed min/max) across lanes 1..N-1. */
function xaBeX64SimdRedIntLoop(rop, ety, idx, lanes, eb, tmp0, rAcc, st) {
  if ((idx >= lanes)) {
    return st;
  } else {
    const dX = al_wrap((tmp0 + al_wrap((idx * eb))));
    const s1 = (al_equal(ety, "i8") ? xaBeX64Emit([38n, 11n, 5n, dX], st) : (al_equal(ety, "i16") ? (() => {
      const __th_1 = st;
      const __th_2 = xaBeX64Emit([38n, 11n, 5n, dX], __th_1);
      const __th_3 = xaBeX64Emit([18n, rAcc], __th_2);
      const __th_4 = xaBeX64Emit([38n, rAcc, 5n, al_wrap((dX + 1n))], __th_3);
      const __th_5 = xaBeX64Emit([34n, rAcc, 8n], __th_4);
      const __th_6 = xaBeX64Emit([25n, 11n, rAcc], __th_5);
      return xaBeX64Emit([19n, rAcc], __th_6);
    })() : (al_equal(ety, "i32") ? xaBeX64Emit([135n, 11n, 5n, dX], st) : xaBeX64Emit([2n, 11n, 5n, dX], st))));
    const sh = (al_equal(ety, "i8") ? 56n : (al_equal(ety, "i16") ? 48n : (al_equal(ety, "i32") ? 32n : 0n)));
    const s2 = (
      ((al_equal(rop, "min") || al_equal(rop, "max")) && (sh > 0n))
        ? (() => {
          const __th_1 = s1;
          const __th_2 = xaBeX64Emit([34n, 11n, sh], __th_1);
          return xaBeX64Emit([36n, 11n, sh], __th_2);
        })()
        : s1
    );
    const s3 = (al_equal(rop, "mul") ? xaBeX64Emit([37n, rAcc, 11n], s2) : (al_equal(rop, "and") ? xaBeX64Emit([26n, rAcc, 11n], s2) : (al_equal(rop, "or") ? xaBeX64Emit([25n, rAcc, 11n], s2) : (al_equal(rop, "xor") ? xaBeX64Emit([27n, rAcc, 11n], s2) : (al_equal(rop, "min") ? (() => {
      const __th_1 = s2;
      const __th_2 = xaBeX64Emit([22n, 11n, rAcc], __th_1);
      return xaBeX64Emit([76n, "l", rAcc, 11n], __th_2);
    })() : (al_equal(rop, "max") ? (() => {
      const __th_1 = s2;
      const __th_2 = xaBeX64Emit([22n, 11n, rAcc], __th_1);
      return xaBeX64Emit([76n, "g", rAcc, 11n], __th_2);
    })() : xaBeX64Emit([23n, rAcc, 11n], s2)))))));
    return xaBeX64SimdRedIntLoop(rop, ety, al_wrap((idx + 1n)), lanes, eb, tmp0, rAcc, s3);
  }
}

/** Lower v.reduce by spilling the vector to tmp0 and folding all lanes into a scalar GPR or XMM result. */
function xaBeX64EmitVReduce(d0Xloc, args, valtbl, locMap, vmap, fr, dataMap, st) {
  const a0 = head(args);
  const hasRop = (pairp(args) && al_eq(xaAirVOpTag(a0), sym("imm-sym")));
  const rop = (al_truthy(hasRop) ? stringDowncase(xaAirVOpArg1(a0)) : "add");
  const rem = (al_truthy(hasRop) ? tail(args) : args);
  const hasTy = (pairp(rem) && al_eq(xaAirVOpTag(head(rem)), sym("imm-type")));
  const srcOp = (al_truthy(hasTy) ? nth(1n, rem) : head(rem));
  const vty = xaAirVOpType(srcOp, valtbl);
  const vi = xaBeX64VecInfo(vty);
  const ety = nth(0n, vi);
  const lanes = nth(1n, vi);
  const eb = nth(2n, vi);
  const isFl = (al_equal(ety, "f64") || al_equal(ety, "f32"));
  const tmp0 = xaBeX64FrTmp0(fr);
  const tmp1 = xaBeX64FrTmp1(fr);
  const tx = ((xaBeX64OpXmmId(d0Xloc) >= 0n) ? xaBeX64OpXmmId(d0Xloc) : xaBeX64PickXmmTemp(null));
  if (al_truthy(isFl)) {
    const dx = xaBeX64OpXmmId(d0Xloc);
    const t2 = xaBeX64PickXmmTemp([tx]);
    const s0 = ((dx < 0n) ? xaBeX64Emit([98n, 5n, tmp1, tx], st) : st);
    const s1 = (() => {
      const __th_1 = s0;
      const __th_2 = xaBeX64Emit([12n, 4n, 16n], __th_1);
      const __th_3 = xaBeX64Emit([98n, 4n, 0n, t2], __th_2);
      const __th_4 = xaBeX64LoadOpXmm(srcOp, tx, locMap, vmap, fr, dataMap, __th_3);
      return xaBeX64Emit([98n, 5n, tmp0, tx], __th_4);
    })();
    const s2 = (
      al_equal(ety, "f32")
        ? (() => {
          const __th_1 = s1;
          return xaBeX64Emit([116n, tx, tx], __th_1);
        })()
        : s1
    );
    const s3 = xaBeX64SimdRedFloatLoop(rop, ety, 1n, lanes, eb, tmp0, tx, t2, s2);
    const s4 = (al_equal(ety, "f32") ? xaBeX64Emit([117n, tx, tx], s3) : s3);
    const s5 = (() => {
      const __th_1 = s4;
      const __th_2 = xaBeX64Emit([97n, t2, 4n, 0n], __th_1);
      const __th_3 = xaBeX64Emit([12n, 4n, -16n], __th_2);
      return xaBeX64StoreXmm(d0Xloc, tx, fr, __th_3);
    })();
    if ((dx < 0n)) {
      return xaBeX64Emit([97n, tx, 5n, tmp1], s5);
    } else {
      return s5;
    }
  } else {
    const dg = xaBeX64OpGprId(d0Xloc);
    const rd = ((dg >= 0n) ? dg : xaBeX64PickGprTemp(null));
    const s0 = ((dg < 0n) ? xaBeX64Emit([3n, 5n, tmp1, rd], st) : st);
    const s1 = (() => {
      const __th_1 = s0;
      const __th_2 = xaBeX64Emit([12n, 4n, 16n], __th_1);
      const __th_3 = xaBeX64Emit([98n, 4n, 0n, tx], __th_2);
      const __th_4 = xaBeX64LoadOpXmm(srcOp, tx, locMap, vmap, fr, dataMap, __th_3);
      const __th_5 = xaBeX64Emit([98n, 5n, tmp0, tx], __th_4);
      const __th_6 = xaBeX64Emit([97n, tx, 4n, 0n], __th_5);
      return xaBeX64Emit([12n, 4n, -16n], __th_6);
    })();
    const s2 = (al_equal(ety, "i8") ? xaBeX64Emit([38n, rd, 5n, tmp0], s1) : (al_equal(ety, "i16") ? (() => {
      const __th_1 = s1;
      const __th_2 = xaBeX64Emit([38n, rd, 5n, tmp0], __th_1);
      const __th_3 = xaBeX64Emit([38n, 11n, 5n, al_wrap((tmp0 + 1n))], __th_2);
      const __th_4 = xaBeX64Emit([34n, 11n, 8n], __th_3);
      return xaBeX64Emit([25n, rd, 11n], __th_4);
    })() : (al_equal(ety, "i32") ? xaBeX64Emit([135n, rd, 5n, tmp0], s1) : xaBeX64Emit([2n, rd, 5n, tmp0], s1))));
    const sh = (al_equal(ety, "i8") ? 56n : (al_equal(ety, "i16") ? 48n : (al_equal(ety, "i32") ? 32n : 0n)));
    const s2b = (
      ((al_equal(rop, "min") || al_equal(rop, "max")) && (sh > 0n))
        ? (() => {
          const __th_1 = s2;
          const __th_2 = xaBeX64Emit([34n, rd, sh], __th_1);
          return xaBeX64Emit([36n, rd, sh], __th_2);
        })()
        : s2
    );
    const s3 = xaBeX64SimdRedIntLoop(rop, ety, 1n, lanes, eb, tmp0, rd, s2b);
    const s4 = xaBeX64WrapRegWidth(rd, ety, true, s3);
    const s5 = xaBeX64StoreGpr(d0Xloc, rd, s4);
    if ((dg < 0n)) {
      return xaBeX64Emit([2n, rd, 5n, tmp1], s5);
    } else {
      return s5;
    }
  }
}

/** Test whether an AIR opcode name is one of the 10 integer comparison ops (l.eq..l.uge). */
function xaBeX64CmpOpP(opstr) {
  const n = al_len(opstr);
  if (((n < 4n) || (n > 5n) || (!(al_at(opstr, 0n) === 108n)))) {
    return null;
  } else {
    switch (al_at(opstr, 2n)) {
      case 101n:
      {
        return al_equal(opstr, "l.eq");
      }
      case 110n:
      {
        return al_equal(opstr, "l.ne");
      }
      case 108n:
      {
        return (al_equal(opstr, "l.lt") || al_equal(opstr, "l.le"));
      }
      case 103n:
      {
        return (al_equal(opstr, "l.gt") || al_equal(opstr, "l.ge"));
      }
      case 117n:
      {
        return (
          al_equal(opstr, "l.ult") ||
          (al_equal(opstr, "l.ule") || (al_equal(opstr, "l.ugt") || al_equal(opstr, "l.uge")))
        );
      }
      default:
      {
        return null;
      }
    }
  }
}

/** Map an AIR integer comparison opcode to its x86-64 condition code string (e, ne, l, le, g, ge, b, be, a, ae). */
function xaBeX64CmpOpCc(opstr) {
  if (al_equal(opstr, "l.eq")) {
    return "e";
  } else if (al_equal(opstr, "l.ne")) {
    return "ne";
  } else if (al_equal(opstr, "l.lt")) {
    return "l";
  } else if (al_equal(opstr, "l.le")) {
    return "le";
  } else if (al_equal(opstr, "l.gt")) {
    return "g";
  } else if (al_equal(opstr, "l.ge")) {
    return "ge";
  } else if (al_equal(opstr, "l.ult")) {
    return "b";
  } else if (al_equal(opstr, "l.ule")) {
    return "be";
  } else if (al_equal(opstr, "l.ugt")) {
    return "a";
  } else {
    return "ae";
  }
}

/** Return an operand's allocated GPR id if it is a GPR-resident vreg, or -1. */
function xaBeX64SelOpGpr(op, locMap, vmap, fr) {
  if (al_eq(xaAirVOpTag(op), sym("var"))) {
    return xaBeX64OpGprId(xaBeX64VregLoc(xaAirVOpArg1(op), locMap, vmap, fr));
  } else {
    return -1n;
  }
}

/** Check whether a select arm can feed branchless cmovcc (either a constant or a GPR-resident vreg). */
function xaBeX64SelArmOkP(op, locMap, vmap, fr) {
  return (
    al_bool((!(al_eq(xaAirVOpTag(op), sym("var"))))) ||
    al_bool((xaBeX64SelOpGpr(op, locMap, vmap, fr) >= 0n))
  );
}

/** Check whether materializing a constant operand leaves RFLAGS untouched (avoiding `add` on string tags). */
function xaBeX64ConstFlagsSafeP(op) {
  const tag = xaAirVOpTag(op);
  return (
    al_eq(tag, sym("imm-nil")) ||
    (
      al_eq(tag, sym("imm-t")) ||
      (
        al_eq(tag, sym("imm-i")) ||
        (
          al_eq(tag, sym("imm-sym")) ||
          (al_eq(tag, sym("imm-str")) && al_bool((al_len(xaAirVOpArg1(op)) === 0n)))
        )
      )
    )
  );
}

/** Load a select arm (already in a GPR or constant) into a target GPR for branchless cmov setup. */
function xaBeX64EmitSelLoadGpr(op, reg, gprId, dataMap, st) {
  if ((gprId >= 0n)) {
    if ((reg === gprId)) {
      return st;
    } else {
      return xaBeX64Emit([1n, reg, gprId], st);
    }
  } else {
    return xaBeX64LoadConstReg(op, reg, null, dataMap, st);
  }
}

/** Emit the minimal branchless `cmovcc` sequence given RFLAGS set from the select condition and aliasing info. */
function xaBeX64EmitSelCmov(dg, opT, tg, opF, fg, dataMap, st) {
  if (((dg === tg) && (dg === fg))) {
    return st;
  } else if ((dg === tg)) {
    const st1 = ((fg >= 0n) ? st : xaBeX64LoadConstReg(opF, 11n, null, dataMap, st));
    return xaBeX64Emit([76n, "e", dg, ((fg >= 0n) ? fg : 11n)], st1);
  } else if ((dg === fg)) {
    const st1 = ((tg >= 0n) ? st : xaBeX64LoadConstReg(opT, 11n, null, dataMap, st));
    return xaBeX64Emit([76n, "ne", dg, ((tg >= 0n) ? tg : 11n)], st1);
  } else {
    const st1 = xaBeX64EmitSelLoadGpr(opF, dg, fg, dataMap, st);
    const st2 = ((tg >= 0n) ? st1 : xaBeX64LoadConstReg(opT, 11n, null, dataMap, st1));
    return xaBeX64Emit([76n, "ne", dg, ((tg >= 0n) ? tg : 11n)], st2);
  }
}

/** Fallback lowering for l.select using a conditional branch when operands are spilled, XMM, or flag-clobbering. */
function xaBeX64EmitSelBranch(d0Xloc, opC, opT, opF, locMap, vmap, fr, dataMap, st) {
  const lfR = xaBeX64NewLbl(".Lself_", st);
  const lf = head(lfR);
  const ldnR = xaBeX64NewLbl(".Lseldn_", tail(lfR));
  const ldn = head(ldnR);
  const __th_1 = tail(ldnR);
  const __th_2 = xaBeX64LoadOpGpr(opC, 11n, locMap, vmap, fr, null, dataMap, __th_1);
  const __th_3 = xaBeX64Emit([28n, 11n, 11n], __th_2);
  const __th_4 = xaBeX64Emit([5n, "e", lf], __th_3);
  const __th_5 = xaBeX64MoveOpToXloc(d0Xloc, opT, locMap, vmap, fr, null, dataMap, __th_4);
  const __th_6 = xaBeX64Emit([7n, ldn], __th_5);
  const __th_7 = xaBeX64Emit([0n, lf], __th_6);
  const __th_8 = xaBeX64MoveOpToXloc(d0Xloc, opF, locMap, vmap, fr, null, dataMap, __th_7);
  return xaBeX64Emit([0n, ldn], __th_8);
}

/** Lower l.select: use branchless `test` + `cmovcc` when safe (handling dst==cond/true/false aliases), else branch. */
function xaBeX64EmitSelect(d0Xloc, opC, opT, opF, locMap, vmap, fr, dataMap, st) {
  const dg = xaBeX64OpGprId(d0Xloc);
  if ((!((dg >= 0n) &&
    al_truthy(xaBeX64SelArmOkP(opT, locMap, vmap, fr)) &&
    al_truthy(xaBeX64SelArmOkP(opF, locMap, vmap, fr))))) {
    return xaBeX64EmitSelBranch(d0Xloc, opC, opT, opF, locMap, vmap, fr, dataMap, st);
  } else {
    const tg = xaBeX64SelOpGpr(opT, locMap, vmap, fr);
    const fg = xaBeX64SelOpGpr(opF, locMap, vmap, fr);
    const cg = xaBeX64SelOpGpr(opC, locMap, vmap, fr);
    const safeT = ((tg >= 0n) ? true : xaBeX64ConstFlagsSafeP(opT));
    const safeF = ((fg >= 0n) ? true : xaBeX64ConstFlagsSafeP(opF));
    if ((al_truthy(safeT) && al_truthy(safeF))) {
      const st1 = (
        (cg >= 0n)
          ? xaBeX64Emit([28n, cg, cg], st)
          : (() => {
            const __th_1 = st;
            const __th_2 = xaBeX64LoadOpGpr(opC, 11n, locMap, vmap, fr, null, dataMap, __th_1);
            return xaBeX64Emit([28n, 11n, 11n], __th_2);
          })()
      );
      return xaBeX64EmitSelCmov(dg, opT, tg, opF, fg, dataMap, st1);
    } else if (((cg >= 0n) && (!(cg === dg)))) {
      if (((dg === tg) && (dg === fg))) {
        return st;
      } else if ((dg === tg)) {
        const st1 = ((fg >= 0n) ? st : xaBeX64LoadConstReg(opF, 11n, null, dataMap, st));
        const __th_1 = st1;
        const __th_2 = xaBeX64Emit([28n, cg, cg], __th_1);
        return xaBeX64Emit([76n, "e", dg, ((fg >= 0n) ? fg : 11n)], __th_2);
      } else if ((dg === fg)) {
        const st1 = ((tg >= 0n) ? st : xaBeX64LoadConstReg(opT, 11n, null, dataMap, st));
        const __th_1 = st1;
        const __th_2 = xaBeX64Emit([28n, cg, cg], __th_1);
        return xaBeX64Emit([76n, "ne", dg, ((tg >= 0n) ? tg : 11n)], __th_2);
      } else {
        const st1 = xaBeX64EmitSelLoadGpr(opF, dg, fg, dataMap, st);
        const st2 = ((tg >= 0n) ? st1 : xaBeX64LoadConstReg(opT, 11n, null, dataMap, st1));
        const __th_1 = st2;
        const __th_2 = xaBeX64Emit([28n, cg, cg], __th_1);
        return xaBeX64Emit([76n, "ne", dg, ((tg >= 0n) ? tg : 11n)], __th_2);
      }
    } else {
      return xaBeX64EmitSelBranch(d0Xloc, opC, opT, opF, locMap, vmap, fr, dataMap, st);
    }
  }
}

/** Emit unrolled 8-byte load/store pairs (rsi -> rdi via r11) for small constant-length l.memcpy. */
function xaBeX64EmitMemcpyImmQwords(off, rem, st) {
  if ((rem < 8n)) {
    return cons(off, st);
  } else {
    return xaBeX64EmitMemcpyImmQwords(al_wrap((off + 8n)), al_wrap((rem - 8n)), (() => {
      const __th_1 = st;
      const __th_2 = xaBeX64Emit([2n, 11n, 6n, off], __th_1);
      return xaBeX64Emit([3n, 7n, off, 11n], __th_2);
    })());
  }
}

/** Emit unrolled 1-byte load/store pairs for trailing bytes (<4) of a constant-length l.memcpy. */
function xaBeX64EmitMemcpyImmBytes(off, rem, st) {
  if ((rem <= 0n)) {
    return st;
  } else {
    return xaBeX64EmitMemcpyImmBytes(al_wrap((off + 1n)), al_wrap((rem - 1n)), (() => {
      const __th_1 = st;
      const __th_2 = xaBeX64Emit([38n, 11n, 6n, off], __th_1);
      return xaBeX64Emit([39n, 7n, off, 11n], __th_2);
    })());
  }
}

/** Emit a fully unrolled 8B/4B/1B copy sequence for constant l.memcpy lengths <= 64 bytes. */
function xaBeX64EmitMemcpyImm(off, rem, st) {
  const qr = xaBeX64EmitMemcpyImmQwords(off, rem, st);
  const off1 = head(qr);
  const st1 = tail(qr);
  const rem1 = (rem & 7n);
  const has4 = al_bool((rem1 >= 4n));
  const st2 = (
    al_truthy(has4)
      ? (() => {
        const __th_1 = st1;
        const __th_2 = xaBeX64Emit([135n, 11n, 6n, off1], __th_1);
        return xaBeX64Emit([136n, 7n, off1, 11n], __th_2);
      })()
      : st1
  );
  const off2 = (al_truthy(has4) ? al_wrap((off1 + 4n)) : off1);
  const rem2 = (al_truthy(has4) ? al_wrap((rem1 - 4n)) : rem1);
  return xaBeX64EmitMemcpyImmBytes(off2, rem2, st2);
}

/** XMM register id of a vector var operand, or -1 (a spilled vreg or a constant). */
function xaBeX64VOpXid(op, locMap, vmap, fr) {
  if ((pairp(op) && al_eq(xaAirVOpTag(op), sym("var")))) {
    return xaBeX64OpXmmId(xaBeX64VregLoc(xaAirVOpArg1(op), locMap, vmap, fr));
  } else {
    return -1n;
  }
}

/** Byte width of an AIR vector type, or 0 for a non-vector type. */
function xaBeX64VBytes(vty) {
  if ((pairp(vty) && al_eq(head(vty), sym("vec")))) {
    return nth(3n, xaBeX64VecInfo(vty));
  } else {
    return 0n;
  }
}

/**
 * Resolve a register-resident SIMD address `base + off` (base in a GPR) to `(list base-reg disp st)`: an i32
 * immediate offset folds into the displacement, a GPR offset is summed into scratch r11 with one lea. Returns nil
 * when the base or offset is not register-resident, leaving the memory-staged lowering to handle it.
 */
function xaBeX64VAddr(opBase, opOff, locMap, vmap, fr, st) {
  const bg = xaBeX64SelOpGpr(opBase, locMap, vmap, fr);
  if ((bg < 0n)) {
    return null;
  } else if ((al_eq(xaAirVOpTag(opOff), sym("imm-i")) && al_truthy(xaBeX64I32Fits(xaAirVOpArg1(opOff))))) {
    return [bg, xaAirVOpArg1(opOff), st];
  } else {
    const og = xaBeX64SelOpGpr(opOff, locMap, vmap, fr);
    if (((og < 0n) || (og === 4n))) {
      return null;
    } else {
      return [11n, 0n, xaBeX64Emit([148n, 11n, bg, og, 0n, 0n], st)];
    }
  }
}

/**
 * Opcode of a register-resident vector binop: 3-operand VEX for 32-byte vectors (AVX/AVX2) and 2-address SSE2/SSE
 * for 16-byte vectors; nil for a lane type without a native form (the lane-emulation lowering handles it).
 */
function xaBeX64VBinopOpc(opstr, ety, tb) {
  if ((tb === 32n)) {
    if (al_equal(opstr, "v.add")) {
      if (al_equal(ety, "f64")) {
        return 108n;
      } else if (al_equal(ety, "f32")) {
        return 123n;
      } else if (al_equal(ety, "i32")) {
        return 129n;
      } else if (al_equal(ety, "i64")) {
        return 172n;
      } else {
        return null;
      }
    } else if (al_equal(opstr, "v.mul")) {
      if (al_equal(ety, "f64")) {
        return 109n;
      } else if (al_equal(ety, "f32")) {
        return 124n;
      } else if (al_equal(ety, "i32")) {
        return 130n;
      } else {
        return null;
      }
    } else if (al_equal(opstr, "v.cmpeq")) {
      if (al_equal(ety, "i8")) {
        return 131n;
      } else {
        return null;
      }
    } else if (al_equal(opstr, "v.or")) {
      return 174n;
    } else {
      return null;
    }
  } else if ((tb === 16n)) {
    if (al_equal(opstr, "v.add")) {
      if (al_equal(ety, "f64")) {
        return 99n;
      } else if (al_equal(ety, "f32")) {
        return 169n;
      } else if (al_equal(ety, "i32")) {
        return 154n;
      } else {
        return null;
      }
    } else if (al_equal(opstr, "v.mul")) {
      if (al_equal(ety, "f64")) {
        return 100n;
      } else if (al_equal(ety, "f32")) {
        return 170n;
      } else {
        return null;
      }
    } else if (al_equal(opstr, "v.cmpeq")) {
      if (al_equal(ety, "i8")) {
        return 82n;
      } else {
        return null;
      }
    } else if (al_equal(opstr, "v.or")) {
      return 83n;
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/**
 * Register-resident vector binop: 32-byte forms are 3-operand VEX; 16-byte forms are 2-address SSE, computing
 * `a op b` in place when dst = a, after a register copy when dst is distinct, and commuted for integer lanes or the
 * bitwise `v.or` when dst = b (float arithmetic keeps the `a op b` operand order, so NaN-payload selection matches
 * the scalar path).
 */
function xaBeX64VFastBinop(opstr, args, d0Xloc, d0Ty, valtbl, locMap, vmap, fr, st) {
  const opA = nth(0n, args);
  const opB = nth(1n, args);
  const vty = xaAirVOpType(opA, valtbl);
  const vi = xaBeX64VecInfo(vty);
  const ety = nth(0n, vi);
  const tb = xaBeX64VBytes(vty);
  const opc = xaBeX64VBinopOpc(opstr, ety, tb);
  const dx = xaBeX64OpXmmId(d0Xloc);
  const ax = xaBeX64VOpXid(opA, locMap, vmap, fr);
  const bx = xaBeX64VOpXid(opB, locMap, vmap, fr);
  if (((opc === null) || (dx < 0n) || (ax < 0n) || (bx < 0n))) {
    return null;
  } else if ((tb === 32n)) {
    return xaBeX64Emit([opc, dx, ax, bx], st);
  } else if ((dx === ax)) {
    return xaBeX64Emit([opc, dx, bx], st);
  } else if ((!(dx === bx))) {
    const __th_1 = st;
    const __th_2 = xaBeX64Emit([152n, dx, ax], __th_1);
    return xaBeX64Emit([opc, dx, bx], __th_2);
  } else if ((al_truthy(xaBeX64VFloatP(ety)) && (!(al_equal(opstr, "v.or"))))) {
    return null;
  } else {
    return xaBeX64Emit([opc, dx, ax], st);
  }
}

/** Whether a vector lane element type is floating point. */
function xaBeX64VFloatP(ety) {
  return (al_equal(ety, "f64") || al_equal(ety, "f32"));
}

/**
 * Register-resident 32-byte `v.fma` (dst = a*b + c) as `vfmadd231` accumulating into the addend's register: the RA
 * ties dst to c, otherwise c is first copied into a distinct dst. The 231 form keeps the operand order of the
 * legacy kernels (and of their NaN-payload selection). When the RA gives dst a dying multiplicand's register
 * instead (c stays live), `vfmadd213` computes the same single-rounding a*b + c in place.
 */
function xaBeX64VFastFma(args, d0Xloc, d0Ty, locMap, vmap, fr, st) {
  const vi = xaBeX64VecInfo(d0Ty);
  const ety = nth(0n, vi);
  const tb = nth(3n, vi);
  const opc = ((tb === 32n) ? (al_equal(ety, "f64") ? 110n : (al_equal(ety, "f32") ? 125n : null)) : null);
  const opc213 = (al_equal(ety, "f64") ? 175n : 176n);
  const dx = xaBeX64OpXmmId(d0Xloc);
  const ax = xaBeX64VOpXid(nth(0n, args), locMap, vmap, fr);
  const bx = xaBeX64VOpXid(nth(1n, args), locMap, vmap, fr);
  const cx = xaBeX64VOpXid(nth(2n, args), locMap, vmap, fr);
  if (((opc === null) || (dx < 0n) || (ax < 0n) || (bx < 0n) || (cx < 0n))) {
    return null;
  } else if ((dx === cx)) {
    return xaBeX64Emit([opc, dx, ax, bx], st);
  } else if ((dx === ax)) {
    return xaBeX64Emit([opc213, dx, bx, cx], st);
  } else if ((dx === bx)) {
    return xaBeX64Emit([opc213, dx, ax, cx], st);
  } else {
    const __th_1 = st;
    const __th_2 = xaBeX64Emit([164n, dx, cx], __th_1);
    return xaBeX64Emit([opc, dx, ax, bx], __th_2);
  }
}

/**
 * Register-resident `v.broadcast`: a zero splat is the xor idiom; 32-byte f64/f32/i8 splats are AVX2
 * vbroadcastsd/vbroadcastss/vpbroadcastb from a register; a 16-byte i8 splat multiplies the low byte by 0x01010101
 * in r11 and pshufd-replicates the dword; a 16-byte f64 splat is unpcklpd. Other forms return nil.
 */
function xaBeX64VFastBroadcast(srcOp, d0Xloc, d0Ty, locMap, vmap, fr, st) {
  const vi = xaBeX64VecInfo(d0Ty);
  const ety = nth(0n, vi);
  const tb = nth(3n, vi);
  const dx = xaBeX64OpXmmId(d0Xloc);
  const tag = xaAirVOpTag(srcOp);
  const zeroP = (
    (al_eq(tag, sym("imm-i")) && al_equal(xaAirVOpArg1(srcOp), 0n)) ||
    (al_eq(tag, sym("imm-f")) && al_equal(xaAirVOpArg1(srcOp), "0.0"))
  );
  if ((dx < 0n)) {
    return null;
  } else if (al_truthy(zeroP)) {
    if ((tb === 32n)) {
      return xaBeX64Emit([113n, dx, dx, dx], st);
    } else if ((tb === 16n)) {
      return xaBeX64Emit([168n, dx, dx], st);
    } else {
      return null;
    }
  } else if (((tb === 32n) && (al_equal(ety, "f64") || al_equal(ety, "f32")))) {
    const sx = xaBeX64VOpXid(srcOp, locMap, vmap, fr);
    if ((sx < 0n)) {
      return null;
    } else {
      return xaBeX64Emit([(al_equal(ety, "f64") ? 165n : 166n), dx, sx], st);
    }
  } else if (((tb === 32n) && al_equal(ety, "i8"))) {
    const sg = xaBeX64SelOpGpr(srcOp, locMap, vmap, fr);
    if ((sg < 0n)) {
      return null;
    } else {
      const __th_1 = st;
      const __th_2 = xaBeX64Emit([79n, dx, sg], __th_1);
      return xaBeX64Emit([133n, dx, dx], __th_2);
    }
  } else if (((tb === 16n) && al_equal(ety, "i8"))) {
    const sg = xaBeX64SelOpGpr(srcOp, locMap, vmap, fr);
    if ((sg < 0n)) {
      return null;
    } else {
      const __th_1 = st;
      const __th_2 = xaBeX64Emit([1n, 11n, sg], __th_1);
      const __th_3 = xaBeX64Emit([31n, 11n, 255n], __th_2);
      const __th_4 = xaBeX64Emit([77n, 11n, 11n, 16843009n], __th_3);
      const __th_5 = xaBeX64Emit([79n, dx, 11n], __th_4);
      return xaBeX64Emit([155n, dx, dx, 0n], __th_5);
    }
  } else if (((tb === 16n) && al_equal(ety, "f64"))) {
    const sx = xaBeX64VOpXid(srcOp, locMap, vmap, fr);
    if ((sx < 0n)) {
      return null;
    } else if ((sx === dx)) {
      return xaBeX64Emit([101n, dx, dx], st);
    } else {
      const __th_1 = st;
      const __th_2 = xaBeX64Emit([152n, dx, sx], __th_1);
      return xaBeX64Emit([101n, dx, dx], __th_2);
    }
  } else if (((tb === 16n) && al_equal(ety, "f32"))) {
    const sx = xaBeX64VOpXid(srcOp, locMap, vmap, fr);
    if ((sx < 0n)) {
      return null;
    } else {
      return xaBeX64Emit([155n, dx, sx, 0n], st);
    }
  } else {
    return null;
  }
}

/**
 * Register-resident SIMD lowering (the hot path of the runtime vector kernels): vector operands in XMM/YMM
 * registers and addresses as a base GPR plus an i32 immediate or a GPR offset, so each v.* op is one or two
 * instructions with no stack staging. Returns nil when an operand is spilled or a form has no native encoding;
 * the caller then uses the memory-staged 128-bit lowering, and fails closed for 256-bit vectors.
 */
function xaBeX64EmitVFast(opstr, args, d0Xloc, d0Ty, valtbl, locMap, vmap, fr, st) {
  const hasTy = (pairp(args) && al_eq(xaAirVOpTag(head(args)), sym("imm-type")));
  const rem = (al_truthy(hasTy) ? tail(args) : args);
  if (al_equal(opstr, "v.load")) {
    const vi = xaBeX64VecInfo(d0Ty);
    const fl = xaBeX64VFloatP(nth(0n, vi));
    const tb = nth(3n, vi);
    const dx = xaBeX64OpXmmId(d0Xloc);
    const opc = ((tb === 32n) ? (al_truthy(fl) ? 106n : 127n) : ((tb === 16n) ? (al_truthy(fl) ? 97n : 81n) : null));
    const ad = (
      ((opc === null) || (dx < 0n))
        ? null
        : xaBeX64VAddr(nth(0n, rem), nth(1n, rem), locMap, vmap, fr, st)
    );
    if ((ad === null)) {
      return null;
    } else {
      return xaBeX64Emit([opc, dx, nth(0n, ad), nth(1n, ad)], nth(2n, ad));
    }
  } else if (al_equal(opstr, "v.store")) {
    const vty = (al_truthy(hasTy) ? xaAirVOpArg1(head(args)) : xaAirVOpType(nth(2n, rem), valtbl));
    const vi = xaBeX64VecInfo(vty);
    const fl = xaBeX64VFloatP(nth(0n, vi));
    const tb = xaBeX64VBytes(vty);
    const sx = xaBeX64VOpXid(nth(2n, rem), locMap, vmap, fr);
    const opc = ((tb === 32n) ? (al_truthy(fl) ? 107n : 128n) : ((tb === 16n) ? (al_truthy(fl) ? 98n : 151n) : null));
    const ad = (
      ((opc === null) || (sx < 0n))
        ? null
        : xaBeX64VAddr(nth(0n, rem), nth(1n, rem), locMap, vmap, fr, st)
    );
    if ((ad === null)) {
      return null;
    } else {
      return xaBeX64Emit([opc, nth(0n, ad), nth(1n, ad), sx], nth(2n, ad));
    }
  } else if ((al_equal(opstr, "v.add") ||
    al_equal(opstr, "v.mul") ||
    al_equal(opstr, "v.cmpeq") ||
    al_equal(opstr, "v.or"))) {
    return xaBeX64VFastBinop(opstr, args, d0Xloc, d0Ty, valtbl, locMap, vmap, fr, st);
  } else if (al_equal(opstr, "v.fma")) {
    return xaBeX64VFastFma(args, d0Xloc, d0Ty, locMap, vmap, fr, st);
  } else if (al_equal(opstr, "v.broadcast")) {
    return xaBeX64VFastBroadcast(head(rem), d0Xloc, d0Ty, locMap, vmap, fr, st);
  } else if (al_equal(opstr, "v.movemask")) {
    const srcOp = head(rem);
    const sty = xaAirVOpType(srcOp, valtbl);
    const ety = nth(0n, xaBeX64VecInfo(sty));
    const tb = xaBeX64VBytes(sty);
    const sx = xaBeX64VOpXid(srcOp, locMap, vmap, fr);
    const opc = ((!(al_equal(ety, "i8"))) ? null : ((tb === 32n) ? 132n : ((tb === 16n) ? 84n : null)));
    const dg = xaBeX64OpGprId(d0Xloc);
    if (((opc === null) || (sx < 0n))) {
      return null;
    } else if ((dg >= 0n)) {
      return xaBeX64Emit([opc, dg, sx], st);
    } else {
      const __th_1 = st;
      const __th_2 = xaBeX64Emit([opc, 11n, sx], __th_1);
      return xaBeX64StoreGpr(d0Xloc, 11n, __th_2);
    }
  } else if (al_equal(opstr, "v.widen")) {
    const tb = xaBeX64VBytes(d0Ty);
    const ety = nth(0n, xaBeX64VecInfo(d0Ty));
    const dx = xaBeX64OpXmmId(d0Xloc);
    const sx = xaBeX64VOpXid(head(rem), locMap, vmap, fr);
    if (((tb === 32n) && (dx >= 0n) && (sx >= 0n))) {
      return xaBeX64Emit([(al_equal(ety, "f64") ? 167n : 173n), dx, sx], st);
    } else {
      return null;
    }
  } else if (al_equal(opstr, "v.zeroupper")) {
    return xaBeX64Emit([105n], st);
  } else if (al_equal(opstr, "v.extract")) {
    return xaBeX64VFastExtract(head(rem), xaAirVOpArg1(nth(1n, rem)), d0Xloc, d0Ty, valtbl, locMap, vmap, fr, st);
  } else {
    return null;
  }
}

/**
 * Register-resident `v.extract`: the high 16-byte half of a 32-byte vector is vextractf128 (the low half is the
 * register itself, copied with a VEX move); f64 lane k is half k/2 then unpckhpd for odd k; f32 lane k is half k/4
 * then pshufd. Copies of 16-byte sources stay legacy-SSE (valid on SSE2-only hosts). Other forms return nil.
 */
function xaBeX64VFastExtract(srcOp, k, d0Xloc, d0Ty, valtbl, locMap, vmap, fr, st) {
  const sty = xaAirVOpType(srcOp, valtbl);
  const sb = xaBeX64VBytes(sty);
  const ety = nth(0n, xaBeX64VecInfo(sty));
  const sx = xaBeX64VOpXid(srcOp, locMap, vmap, fr);
  const dx = xaBeX64OpXmmId(d0Xloc);
  const copyOp = ((sb === 32n) ? 164n : 152n);
  if (((sx < 0n) || (dx < 0n) || (!numberp(k)))) {
    return null;
  } else if ((pairp(d0Ty) && al_eq(head(d0Ty), sym("vec")))) {
    if ((!((xaBeX64VBytes(d0Ty) === 16n) && (sb === 32n)))) {
      return null;
    } else if ((k === 0n)) {
      if ((dx === sx)) {
        return st;
      } else {
        return xaBeX64Emit([164n, dx, sx], st);
      }
    } else if ((k === 1n)) {
      return xaBeX64Emit([112n, dx, sx, 1n], st);
    } else {
      return null;
    }
  } else if (al_equal(ety, "f64")) {
    const hiP = (al_bool((sb === 32n)) && al_bool((k >= 2n)));
    const s1 = (al_truthy(hiP) ? xaBeX64Emit([112n, dx, sx, 1n], st) : ((dx === sx) ? st : xaBeX64Emit([copyOp, dx, sx], st)));
    if (((k & 1n) === 1n)) {
      return xaBeX64Emit([102n, dx, dx], s1);
    } else {
      return s1;
    }
  } else if (al_equal(ety, "f32")) {
    const hiP = (al_bool((sb === 32n)) && al_bool((k >= 4n)));
    const s1 = (al_truthy(hiP) ? xaBeX64Emit([112n, dx, sx, 1n], st) : st);
    const src = (al_truthy(hiP) ? dx : sx);
    const kk = (k & 3n);
    if ((!(kk === 0n))) {
      return xaBeX64Emit([155n, dx, src, kk], s1);
    } else if ((dx === src)) {
      return s1;
    } else {
      return xaBeX64Emit([copyOp, dx, src], s1);
    }
  } else {
    return null;
  }
}

/**
 * Whether a SIMD instruction touches a 32-byte vector (its result, stored value or movemask source), whose only
 * lowering is the register-resident fast path: the 16-byte memory-staged paths would silently truncate it.
 */
function xaBeX64VWideInstP(opstr, args, d0Ty, valtbl) {
  return al_or(xaBeX64WideTyP(d0Ty), () => xaBeX64WideOpsP(args, valtbl));
}

/**
 * Memory-staged `v.extract` from a source of at most 16 bytes in any location (spilled vector, integer lane, 16-byte
 * sub-vector): the source is staged into tmp0 through a saved XMM temp; a float lane or a 4/8/16-byte sub-vector is
 * loaded from tmp0 into the destination through that temp, an integer lane loads 8 bytes into r11 and is
 * sign-extended from its width (the AArch64 lowering's convention). 256-bit sources never get here (fail closed).
 */
function xaBeX64EmitVExtractMem(srcOp, k, d0Xloc, d0Ty, valtbl, locMap, vmap, fr, dataMap, st) {
  const sty = xaAirVOpType(srcOp, valtbl);
  const svi = xaBeX64VecInfo(sty);
  const ety = nth(0n, svi);
  const eb = nth(2n, svi);
  const vecP = (pairp(d0Ty) && al_eq(head(d0Ty), sym("vec")));
  const db = (al_truthy(vecP) ? xaBeX64VBytes(d0Ty) : eb);
  const tmp0 = xaBeX64FrTmp0(fr);
  const off = al_wrap((tmp0 + al_wrap((k * db))));
  const dx = xaBeX64OpXmmId(d0Xloc);
  const tx = xaBeX64PickXmmTemp(((dx >= 0n) ? [dx] : null));
  const s0 = (() => {
    const __th_1 = st;
    const __th_2 = xaBeX64Emit([12n, 4n, 16n], __th_1);
    const __th_3 = xaBeX64Emit([98n, 4n, 0n, tx], __th_2);
    const __th_4 = xaBeX64LoadOpXmm(srcOp, tx, locMap, vmap, fr, dataMap, __th_3);
    return xaBeX64Emit([98n, 5n, tmp0, tx], __th_4);
  })();
  const s1 = (
    (al_truthy(vecP) || al_truthy(xaBeX64VFloatP(ety)))
      ? (() => {
        const ld = ((db === 16n) ? 97n : ((db === 8n) ? 95n : ((db === 4n) ? 114n : (() => { throw new Error(("x64 SIMD: v.extract of a " + (String(db) + "-byte part is unsupported"))); })())));
        const __th_1 = s0;
        const __th_2 = xaBeX64Emit([ld, tx, 5n, off], __th_1);
        return xaBeX64StoreXmm(d0Xloc, tx, fr, __th_2);
      })()
      : (() => {
        const sh = al_wrap((64n - al_wrap((8n * eb))));
        const s2 = xaBeX64Emit([2n, 11n, 5n, off], s0);
        const s3 = (
          (sh > 0n)
            ? (() => {
              const __th_1 = s2;
              const __th_2 = xaBeX64Emit([34n, 11n, sh], __th_1);
              return xaBeX64Emit([36n, 11n, sh], __th_2);
            })()
            : s2
        );
        return xaBeX64StoreGpr(d0Xloc, 11n, s3);
      })()
  );
  const __th_1 = s1;
  const __th_2 = xaBeX64Emit([97n, tx, 4n, 0n], __th_1);
  return xaBeX64Emit([12n, 4n, -16n], __th_2);
}

/**
 * Memory-staged `v.widen` into a destination of at most 16 bytes (f32 lanes to f64, i32 lanes to i64, sign-extended)
 * for operands in any location: the source is staged into tmp0 through a saved XMM temp, each low lane is
 * converted into tmp1 (cvtss2sd, or an r11 shl/sar sign extension), and tmp1 is stored to the destination.
 */
function xaBeX64EmitVWidenMem(srcOp, d0Xloc, d0Ty, locMap, vmap, fr, dataMap, st) {
  const vi = xaBeX64VecInfo(d0Ty);
  const lanes = nth(1n, vi);
  const flP = al_equal(nth(0n, vi), "f64");
  const tmp0 = xaBeX64FrTmp0(fr);
  const tmp1 = xaBeX64FrTmp1(fr);
  const dx = xaBeX64OpXmmId(d0Xloc);
  const tx = xaBeX64PickXmmTemp(((dx >= 0n) ? [dx] : null));
  const __th_1 = (() => {
    const __th_1 = st;
    const __th_2 = xaBeX64Emit([12n, 4n, 16n], __th_1);
    const __th_3 = xaBeX64Emit([98n, 4n, 0n, tx], __th_2);
    const __th_4 = xaBeX64LoadOpXmm(srcOp, tx, locMap, vmap, fr, dataMap, __th_3);
    return xaBeX64Emit([98n, 5n, tmp0, tx], __th_4);
  })();
  const __th_2 = xaBeX64EmitVWidenLanes(0n, lanes, flP, tmp0, tmp1, tx, __th_1);
  const __th_3 = xaBeX64Emit([97n, tx, 5n, tmp1], __th_2);
  const __th_4 = xaBeX64StoreXmm(d0Xloc, tx, fr, __th_3);
  const __th_5 = xaBeX64Emit([97n, tx, 4n, 0n], __th_4);
  return xaBeX64Emit([12n, 4n, -16n], __th_5);
}

/** Converts staged lanes k..lanes-1 of `xa-be-x64-emit-v-widen-mem` (4-byte sources in tmp0, 8-byte results in tmp1). */
function xaBeX64EmitVWidenLanes(k, lanes, flP, tmp0, tmp1, tx, st) {
  if ((k >= lanes)) {
    return st;
  } else {
    return xaBeX64EmitVWidenLanes(al_wrap((k + 1n)), lanes, flP, tmp0, tmp1, tx, (
      al_truthy(flP)
        ? (() => {
          const __th_1 = st;
          const __th_2 = xaBeX64Emit([114n, tx, 5n, al_wrap((tmp0 + al_wrap((4n * k))))], __th_1);
          const __th_3 = xaBeX64Emit([116n, tx, tx], __th_2);
          return xaBeX64Emit([96n, 5n, al_wrap((tmp1 + al_wrap((8n * k)))), tx], __th_3);
        })()
        : (() => {
          const __th_1 = st;
          const __th_2 = xaBeX64Emit([2n, 11n, 5n, al_wrap((tmp0 + al_wrap((4n * k))))], __th_1);
          const __th_3 = xaBeX64Emit([34n, 11n, 32n], __th_2);
          const __th_4 = xaBeX64Emit([36n, 11n, 32n], __th_3);
          return xaBeX64Emit([3n, 5n, al_wrap((tmp1 + al_wrap((8n * k)))), 11n], __th_4);
        })()
    ));
  }
}

/** Whether an AIR type is a vector wider than 16 bytes (a 256-bit AVX value). */
function xaBeX64WideTyP(ty) {
  return al_bool((xaBeX64VBytes(ty) > 16n));
}

/** Whether any operand is a 256-bit vector: an `imm-type` payload, or a variable whose declared type is one. */
function xaBeX64WideOpsP(ops, valtbl) {
  if ((!pairp(ops))) {
    return null;
  } else if (al_truthy((() => {
    const op = head(ops);
    return (
      pairp(op)
        ? al_or(
          (al_eq(xaAirVOpTag(op), sym("imm-type")) ? xaBeX64WideTyP(xaAirVOpArg1(op)) : null),
          () => (al_eq(xaAirVOpTag(op), sym("var")) ? xaBeX64WideTyP(xaAirVOpType(op, valtbl)) : null)
        )
        : null
    );
  })())) {
    return true;
  } else {
    return xaBeX64WideOpsP(tail(ops), valtbl);
  }
}

/** Whether any parameter entry has a 256-bit vector type. */
function xaBeX64WideParamsP(ps) {
  if ((!pairp(ps))) {
    return null;
  } else if (al_truthy(xaBeX64WideTyP(xaAirVParamType(head(ps))))) {
    return true;
  } else {
    return xaBeX64WideParamsP(tail(ps));
  }
}

/** Whether any type of a list is a 256-bit vector. */
function xaBeX64WideTysP(ts) {
  if ((!pairp(ts))) {
    return null;
  } else if (al_truthy(xaBeX64WideTyP(head(ts)))) {
    return true;
  } else {
    return xaBeX64WideTysP(tail(ts));
  }
}

/** Whether any (name type) destination has a 256-bit vector type. */
function xaBeX64WideDstsP(ds) {
  if ((!pairp(ds))) {
    return null;
  } else if (al_truthy(xaBeX64WideTyP(xaAirVDstType(head(ds))))) {
    return true;
  } else {
    return xaBeX64WideDstsP(tail(ds));
  }
}

/** Whether an AIR-L instruction op transfers values through the call ABI (arguments in registers or gs:[512..]). */
function xaBeX64CallOpP(opstr) {
  return (
    al_equal(opstr, "call") ||
    (
      al_equal(opstr, "call.u") ||
      (al_equal(opstr, "call.rt") || (al_equal(opstr, "call.clo") || al_equal(opstr, "h.mv.call")))
    )
  );
}

/**
 * Names the first place where air-fn would pass a 256-bit vector across a function boundary (a parameter, a return
 * type, a call argument or result, a tail-call or return operand), or returns nil. The SysV parameter, return and
 * overflow-slot lowering moves at most 128 bits per SIMD value, so such code fails closed (256-bit values are
 * leaf-local: register-resident inside one function, crossing only block edges).
 */
function xaBeX64WideAbiSite(airFn) {
  const valtbl = xaAirFnValtbl(airFn);
  const blks = xaAirFnBlocks(airFn);
  if (al_truthy(xaBeX64WideParamsP(xaAirFnParams(airFn)))) {
    return "a parameter";
  } else if (al_truthy(xaBeX64WideTysP(xaAirFnRets(airFn)))) {
    return "a return value";
  } else {
    return xaBeX64WideAbiBlks(blks, 0n, xaAirVNblks(blks), valtbl);
  }
}

/** Scans blocks b..nb-1 for a call, tail-call or return that would carry a 256-bit vector; returns its description. */
function xaBeX64WideAbiBlks(blks, b, nb, valtbl) {
  if ((b >= nb)) {
    return null;
  } else {
    const blk = xaAirVBlkAt(blks, b);
    const insts = xaAirBlkInsts(blk);
    const hit = xaBeX64WideAbiInsts(insts, 0n, xaAirVNinsts(insts), valtbl);
    const tm = xaAirBlkTerm(blk);
    const top = (pairp(tm) ? String(xaAirTermOp(tm)) : "");
    if ((!(hit === null))) {
      return hit;
    } else if (((al_equal(top, "ret") || al_truthy(xaAirVTailcallOpP(top))) &&
      al_truthy(xaBeX64WideOpsP(xaAirTermArgs(tm), valtbl)))) {
      return ("a " + (top + " operand"));
    } else {
      return xaBeX64WideAbiBlks(blks, al_wrap((b + 1n)), nb, valtbl);
    }
  }
}

/** Scans instructions i..n-1 for a call whose argument or result is a 256-bit vector; returns its description. */
function xaBeX64WideAbiInsts(insts, i, n, valtbl) {
  if ((i >= n)) {
    return null;
  } else {
    const ins = xaAirVInstAt(insts, i);
    const opstr = String(xaAirInstOp(ins));
    if ((al_truthy(xaBeX64CallOpP(opstr)) &&
      (al_truthy(xaBeX64WideDstsP(xaAirInstDsts(ins))) ||
        al_truthy(xaBeX64WideOpsP(xaAirInstArgs(ins), valtbl))))) {
      return ("a " + (opstr + " argument or result"));
    } else {
      return xaBeX64WideAbiInsts(insts, al_wrap((i + 1n)), n, valtbl);
    }
  }
}

/** Check whether an `l.cas` AIR-L instruction operates on a full 64-bit word (not sub-64-bit). */
function xaBeX64Cas64P(ins) {
  const args = xaAirInstArgs(ins);
  const dsts = xaAirInstDsts(ins);
  const hasTy = (pairp(args) && al_eq(xaAirVOpTag(head(args)), sym("imm-type")));
  const mty = (al_truthy(hasTy) ? String(xaAirVOpArg1(head(args))) : (pairp(dsts) ? String(xaAirVDstType(head(dsts))) : "i64"));
  return al_bool((!(al_equal(mty, "b1") ||
    al_equal(mty, "i8") ||
    al_equal(mty, "i16") ||
    al_equal(mty, "i32") ||
    al_equal(mty, "f32"))));
}

/**
 * Emit a 64-bit `lock cmpxchg` and store the previous value to `d0-xloc`, leaving ZF=1 on success.
 * Uses direct `[base+off]` addressing and avoids `tmp0` temp-save spills when `base`/`new` are in non-RAX GPRs.
 */
function xaBeX64EmitCas64Core(d0Xloc, opBase, opOff, opOld, opNew, locMap, vmap, fr, dataMap, st) {
  const bg = (
    al_eq(xaAirVOpTag(opBase), sym("var"))
      ? xaBeX64OpGprId(xaBeX64VregLoc(xaAirVOpArg1(opBase), locMap, vmap, fr))
      : -1n
  );
  const offImm = (
    (al_eq(xaAirVOpTag(opOff), sym("imm-i")) && al_truthy(xaBeX64I32Fits(xaAirVOpArg1(opOff))))
      ? xaAirVOpArg1(opOff)
      : null
  );
  const ng = (
    al_eq(xaAirVOpTag(opNew), sym("var"))
      ? xaBeX64OpGprId(xaBeX64VregLoc(xaAirVOpArg1(opNew), locMap, vmap, fr))
      : -1n
  );
  const directBaseP = (
    al_bool((bg >= 0n)) &&
    (
      al_bool((!(bg === 0n))) &&
      (
        al_bool((!(bg === 4n))) &&
        (
          al_bool((!(bg === 5n))) &&
          (
            al_bool((!(bg === 11n))) &&
            (al_bool((!(bg === 12n))) && (al_bool((!(bg === 13n))) && al_bool((!(offImm === null)))))
          )
        )
      )
    )
  );
  const directNewP = (al_bool((ng >= 0n)) && (al_bool((!(ng === 0n))) && al_bool((!(ng === 11n)))));
  if ((al_truthy(directBaseP) && al_truthy(directNewP))) {
    const __th_1 = st;
    const __th_2 = xaBeX64LoadOpGpr(opOld, 0n, locMap, vmap, fr, null, dataMap, __th_1);
    const __th_3 = xaBeX64Emit([74n, bg, offImm, ng], __th_2);
    return xaBeX64StoreGpr(d0Xloc, 0n, __th_3);
  } else if (al_truthy(directBaseP)) {
    const __th_1 = st;
    const __th_2 = xaBeX64LoadOpGpr(opNew, 11n, locMap, vmap, fr, null, dataMap, __th_1);
    const __th_3 = xaBeX64LoadOpGpr(opOld, 0n, locMap, vmap, fr, null, dataMap, __th_2);
    const __th_4 = xaBeX64Emit([74n, bg, offImm, 11n], __th_3);
    return xaBeX64StoreGpr(d0Xloc, 0n, __th_4);
  } else if (al_truthy(directNewP)) {
    const __th_1 = st;
    const __th_2 = xaBeX64EmitAddrAdd(11n, opBase, opOff, locMap, vmap, fr, dataMap, __th_1);
    const __th_3 = xaBeX64LoadOpGpr(opOld, 0n, locMap, vmap, fr, null, dataMap, __th_2);
    const __th_4 = xaBeX64Emit([74n, 11n, 0n, ng], __th_3);
    return xaBeX64StoreGpr(d0Xloc, 0n, __th_4);
  } else {
    const og = (
      al_eq(xaAirVOpTag(opOld), sym("var"))
        ? xaBeX64OpGprId(xaBeX64VregLoc(xaAirVOpArg1(opOld), locMap, vmap, fr))
        : -1n
    );
    const t0 = xaBeX64PickGprTemp(((og >= 0n) ? [0n, og] : [0n]));
    const tmp0 = xaBeX64FrTmp0(fr);
    const __th_1 = st;
    const __th_2 = xaBeX64Emit([3n, 5n, tmp0, t0], __th_1);
    const __th_3 = xaBeX64EmitAddrAdd(11n, opBase, opOff, locMap, vmap, fr, dataMap, __th_2);
    const __th_4 = xaBeX64LoadOpGpr(opNew, t0, locMap, vmap, fr, null, dataMap, __th_3);
    const __th_5 = xaBeX64LoadOpGpr(opOld, 0n, locMap, vmap, fr, null, dataMap, __th_4);
    const __th_6 = xaBeX64Emit([74n, 11n, 0n, t0], __th_5);
    const __th_7 = xaBeX64Emit([2n, t0, 5n, tmp0], __th_6);
    return xaBeX64StoreGpr(d0Xloc, 0n, __th_7);
  }
}

/** Fast first-char dispatch in main per-instruction lowering dispatcher */
function xaBeX64LowerInst(ins, ipos, airFn, ctx, st) {
  const op0 = xaAirInstOp(ins);
  const opstr = (stringp(op0) ? op0 : String(op0));
  const c0 = ((al_len(opstr) > 0n) ? al_at(opstr, 0n) : 0n);
  const args = xaAirInstArgs(ins);
  const dsts = xaAirInstDsts(ins);
  const fnLblMap = al_at(ctx, 0n);
  const dataMap = al_at(ctx, 1n);
  const locMap = al_at(ctx, 2n);
  const vmap = al_at(ctx, 3n);
  const fr = al_at(ctx, 4n);
  const raRes = al_at(ctx, 5n);
  const blkLblMap = al_at(ctx, 6n);
  const bmap = al_at(ctx, 7n);
  const valtbl = xaAirFnValtbl(airFn);
  const hasD0 = pairp(dsts);
  const d0 = (al_truthy(hasD0) ? head(dsts) : null);
  const d0Ty = (al_truthy(hasD0) ? xaAirVDstType(d0) : "val");
  const d0Xloc = (al_truthy(hasD0) ? xaBeX64VregLoc(xaAirVDstName(d0), locMap, vmap, fr) : null);
  if ((c0 === 99n)) {
    const rdsts = xaBeX64MvLiveDsts(dsts, al_at(ctx, 8n));
    if ((al_equal(opstr, "call") || al_equal(opstr, "call.u"))) {
      const cname = xaAirVCalleeName(args);
      const flbl = xaBeX64FnLbl(cname, fnLblMap);
      const exactP = (
        al_bool((xaListLen(rdsts) > 1n)) &&
        al_bool((!(xaAirVGetAttr(xaAirInstAttrs(ins), "mv-exact") === null)))
      );
      const st0 = (((xaListLen(rdsts) > 1n) && (!al_truthy(exactP))) ? xaBeX64Emit([150n, 224n, 0n], st) : st);
      const st1 = (() => {
        const __th_1 = st0;
        const __th_2 = xaBeX64EmitFixedArgsSetup(tail(args), null, valtbl, locMap, vmap, fr, dataMap, __th_1);
        return xaBeX64Emit([9n, flbl], __th_2);
      })();
      if (al_truthy(exactP)) {
        return xaBeX64EmitRecvExact(rdsts, locMap, vmap, fr, st1);
      } else {
        return xaBeX64MvPostClear(dsts, rdsts, xaBeX64EmitRecvResults(rdsts, locMap, vmap, fr, st1));
      }
    } else if (al_equal(opstr, "call.rt")) {
      return xaBeX64MvPostClear(dsts, rdsts, xaBeX64EmitCallRt(rdsts, args, locMap, vmap, fr, valtbl, dataMap, st));
    } else if (al_equal(opstr, "call.clo")) {
      return xaBeX64MvPostClear(dsts, rdsts, xaBeX64EmitCallClo(rdsts, args, locMap, vmap, fr, valtbl, dataMap, st));
    } else {
      throw new Error(("Unsupported AIR-L instruction in xa_be_x64: " + opstr));
    }
  } else if ((c0 === 104n)) {
    if (al_equal(opstr, "h.const")) {
      return xaBeX64StoreConstXloc(d0Xloc, head(args), true, dataMap, st);
    } else if (al_equal(opstr, "h.refine")) {
      return xaBeX64MoveOpToXloc(d0Xloc, head(args), locMap, vmap, fr, null, dataMap, st);
    } else if (al_equal(opstr, "h.clo.new")) {
      return xaBeX64EmitCloNew(d0Xloc, args, fnLblMap, locMap, vmap, fr, dataMap, st);
    } else if (al_equal(opstr, "h.mv.call")) {
      return xaBeX64EmitCallClo(dsts, args, locMap, vmap, fr, valtbl, dataMap, st);
    } else if (al_equal(opstr, "h.arena.enter")) {
      return xaBeX64Emit([9n, "rt_arena_enter"], st);
    } else if (al_equal(opstr, "h.arena.exit")) {
      return xaBeX64EmitArenaExit(dsts, args, ipos, raRes, locMap, vmap, fr, dataMap, st);
    } else if (al_equal(opstr, "h.catch.enter")) {
      return xaBeX64EmitCatchEnter(args, blkLblMap, bmap, st);
    } else if (al_equal(opstr, "h.catch.exit")) {
      const __th_1 = st;
      const __th_2 = xaBeX64Emit([70n, 11n, 208n], __th_1);
      const __th_3 = xaBeX64Emit([2n, 11n, 11n, 0n], __th_2);
      return xaBeX64Emit([71n, 208n, 11n], __th_3);
    } else {
      throw new Error(("Unsupported AIR-L instruction in xa_be_x64: " + opstr));
    }
  } else if ((c0 === 118n)) {
    const fast = xaBeX64EmitVFast(opstr, args, d0Xloc, d0Ty, valtbl, locMap, vmap, fr, st);
    if ((!(fast === null))) {
      return fast;
    } else if (al_truthy(xaBeX64VWideInstP(opstr, args, d0Ty, valtbl))) {
      throw new Error(("x64 SIMD: 256-bit " + (opstr + (" has no lowering for these operands (it needs register-resident vectors and a supported op and lane type): dst " + (formatSexp(d0Xloc) + (" args " + formatSexp(args)))))));
    } else if (al_equal(opstr, "v.load")) {
      const hasTy = (pairp(args) && al_eq(xaAirVOpTag(head(args)), sym("imm-type")));
      const rem = (al_truthy(hasTy) ? tail(args) : args);
      return xaBeX64EmitVLoad(d0Xloc, d0Ty, rem, locMap, vmap, fr, dataMap, st);
    } else if (al_equal(opstr, "v.store")) {
      const hasTy = (pairp(args) && al_eq(xaAirVOpTag(head(args)), sym("imm-type")));
      const rem = (al_truthy(hasTy) ? tail(args) : args);
      const vty = (al_truthy(hasTy) ? xaAirVOpArg1(head(args)) : xaAirVOpType(nth(2n, rem), valtbl));
      return xaBeX64EmitVStore(vty, rem, locMap, vmap, fr, dataMap, st);
    } else if ((al_equal(opstr, "v.add") || al_equal(opstr, "v.mul") || al_equal(opstr, "v.cmpeq"))) {
      return xaBeX64EmitVBinop(opstr, d0Xloc, args, valtbl, locMap, vmap, fr, dataMap, st);
    } else if (al_equal(opstr, "v.fma")) {
      return xaBeX64EmitVFma(d0Xloc, args, valtbl, locMap, vmap, fr, dataMap, st);
    } else if (al_equal(opstr, "v.movemask")) {
      const hasTy = (pairp(args) && al_eq(xaAirVOpTag(head(args)), sym("imm-type")));
      const srcOp = (al_truthy(hasTy) ? nth(1n, args) : head(args));
      return xaBeX64EmitVMovemask(d0Xloc, srcOp, valtbl, locMap, vmap, fr, dataMap, st);
    } else if (al_equal(opstr, "v.broadcast")) {
      const hasTy = (pairp(args) && al_eq(xaAirVOpTag(head(args)), sym("imm-type")));
      const srcOp = (al_truthy(hasTy) ? nth(1n, args) : head(args));
      return xaBeX64EmitVBroadcast(d0Xloc, d0Ty, srcOp, locMap, vmap, fr, dataMap, st);
    } else if (al_equal(opstr, "v.reduce")) {
      return xaBeX64EmitVReduce(d0Xloc, args, valtbl, locMap, vmap, fr, dataMap, st);
    } else if (al_equal(opstr, "v.or")) {
      return xaBeX64EmitXmmBinopEx(83n, d0Xloc, nth(0n, args), nth(1n, args), locMap, vmap, fr, dataMap, st, "i64", null, true);
    } else if (al_equal(opstr, "v.widen")) {
      const hasTy = (pairp(args) && al_eq(xaAirVOpTag(head(args)), sym("imm-type")));
      const srcOp = (al_truthy(hasTy) ? nth(1n, args) : head(args));
      return xaBeX64EmitVWidenMem(srcOp, d0Xloc, d0Ty, locMap, vmap, fr, dataMap, st);
    } else if (al_equal(opstr, "v.extract")) {
      const hasTy = (pairp(args) && al_eq(xaAirVOpTag(head(args)), sym("imm-type")));
      const rem = (al_truthy(hasTy) ? tail(args) : args);
      return xaBeX64EmitVExtractMem(nth(0n, rem), xaAirVOpArg1(nth(1n, rem)), d0Xloc, d0Ty, valtbl, locMap, vmap, fr, dataMap, st);
    } else {
      throw new Error(("Unsupported AIR-L instruction in xa_be_x64: " + opstr));
    }
  } else if ((c0 === 108n)) {
    switch (((al_len(opstr) > 2n) ? al_at(opstr, 2n) : 0n)) {
      case 108n:
      {
        if ((al_equal(opstr, "l.load") || al_equal(opstr, "l.load.imm"))) {
          return xaBeX64EmitLoad(d0Xloc, args, d0Ty, null, locMap, vmap, fr, dataMap, st);
        } else if (al_equal(opstr, "l.loadx")) {
          return xaBeX64EmitLoadx(d0Xloc, args, d0Ty, locMap, vmap, fr, dataMap, st);
        } else if (al_equal(opstr, "l.lt")) {
          return xaBeX64EmitCmpB1("l", d0Xloc, nth(0n, args), nth(1n, args), locMap, vmap, fr, dataMap, st);
        } else if (al_equal(opstr, "l.le")) {
          return xaBeX64EmitCmpB1("le", d0Xloc, nth(0n, args), nth(1n, args), locMap, vmap, fr, dataMap, st);
        } else if ((al_equal(opstr, "l.load.vol") || al_equal(opstr, "l.load.acq") || al_equal(opstr, "l.load.sc"))) {
          return xaBeX64EmitLoad(d0Xloc, args, d0Ty, (al_equal(opstr, "l.load.acq") || al_equal(opstr, "l.load.sc")), locMap, vmap, fr, dataMap, st);
        } else {
          throw new Error(("Unsupported AIR-L instruction in xa_be_x64: " + opstr));
        }
      }
      case 97n:
      {
        if (al_equal(opstr, "l.add")) {
          return xaBeX64EmitAluGpr(23n, 11n, d0Xloc, nth(0n, args), nth(1n, args), String(d0Ty), locMap, vmap, fr, dataMap, st);
        } else if (al_equal(opstr, "l.and")) {
          return xaBeX64EmitAluGpr(26n, 31n, d0Xloc, nth(0n, args), nth(1n, args), String(d0Ty), locMap, vmap, fr, dataMap, st);
        } else if (al_equal(opstr, "l.alloc")) {
          return xaBeX64EmitAlloc(d0Xloc, args, xaAirInstAttrs(ins), null, valtbl, locMap, vmap, fr, dataMap, xaBeX64CspSaves(ctx, ipos), st);
        } else if (al_equal(opstr, "l.addr")) {
          const rD = ((xaBeX64OpGprId(d0Xloc) >= 0n) ? xaBeX64OpGprId(d0Xloc) : 11n);
          const __th_1 = st;
          const __th_2 = xaBeX64LoadOpGpr(nth(0n, args), rD, locMap, vmap, fr, null, dataMap, __th_1);
          const __th_3 = xaBeX64Emit([31n, rD, -8n], __th_2);
          return xaBeX64StoreGpr(d0Xloc, rD, __th_3);
        } else if ((al_equal(opstr, "l.add.ovf") || al_equal(opstr, "l.add.c"))) {
          const d1Xloc = xaBeX64VregLoc(xaAirVDstName(nth(1n, dsts)), locMap, vmap, fr);
          return xaBeX64EmitAluOvf(23n, (al_equal(opstr, "l.add.c") ? "b" : "o"), d0Xloc, d1Xloc, nth(0n, args), nth(1n, args), locMap, vmap, fr, dataMap, st);
        } else if (al_equal(opstr, "l.alloc.fill")) {
          return xaBeX64EmitAlloc(d0Xloc, args, xaAirInstAttrs(ins), true, valtbl, locMap, vmap, fr, dataMap, null, st);
        } else if (al_equal(opstr, "l.alloca")) {
          const dname = String(xaAirVDstName(d0));
          const aoff = xaBeX64FrAllocaMap(fr).get(dname);
          if ((aoff === null)) {
            throw new Error(("Missing alloca frame slot for: " + dname));
          } else {
            const effOff = (xaBeX64FrAllocaBase(fr) + aoff);
            const dg = xaBeX64OpGprId(d0Xloc);
            const rD = ((dg >= 0n) ? dg : 11n);
            const st1 = (
              al_truthy(xaBeX64I32Fits(effOff))
                ? xaBeX64Emit([14n, rD, 5n, effOff], st)
                : (() => {
                  const __th_1 = st;
                  const __th_2 = xaBeX64Emit([4n, rD, effOff], __th_1);
                  return xaBeX64Emit([23n, rD, 5n], __th_2);
                })()
            );
            return xaBeX64StoreGpr(d0Xloc, rD, st1);
          }
        } else {
          throw new Error(("Unsupported AIR-L instruction in xa_be_x64: " + opstr));
        }
      }
      case 115n:
      {
        if (al_equal(opstr, "l.store")) {
          return xaBeX64EmitStore(args, null, locMap, vmap, fr, dataMap, st);
        } else if (al_equal(opstr, "l.sub")) {
          return xaBeX64EmitAluGpr(24n, 12n, d0Xloc, nth(0n, args), nth(1n, args), String(d0Ty), locMap, vmap, fr, dataMap, st);
        } else if (al_equal(opstr, "l.shl")) {
          return xaBeX64EmitShift(34n, 57n, "shl", String(d0Ty), d0Xloc, nth(0n, args), nth(1n, args), locMap, vmap, fr, dataMap, st);
        } else if (al_equal(opstr, "l.shr")) {
          return xaBeX64EmitShift(35n, 58n, "shr", String(d0Ty), d0Xloc, nth(0n, args), nth(1n, args), locMap, vmap, fr, dataMap, st);
        } else if (al_equal(opstr, "l.sar")) {
          return xaBeX64EmitShift(36n, 67n, "sar", String(d0Ty), d0Xloc, nth(0n, args), nth(1n, args), locMap, vmap, fr, dataMap, st);
        } else if (al_equal(opstr, "l.storex")) {
          return xaBeX64EmitStorex(args, valtbl, locMap, vmap, fr, dataMap, st);
        } else if (al_equal(opstr, "l.store.wb")) {
          return xaBeX64EmitStoreWb(args, locMap, vmap, fr, dataMap, st);
        } else if (al_equal(opstr, "l.select")) {
          return xaBeX64EmitSelect(d0Xloc, nth(0n, args), nth(1n, args), nth(2n, args), locMap, vmap, fr, dataMap, st);
        } else if (al_equal(opstr, "l.sym.addr")) {
          const lbl = String(xaAirVOpArg1(nth(0n, args)));
          const dg = xaBeX64OpGprId(d0Xloc);
          const rD = ((dg >= 0n) ? dg : 11n);
          const __th_1 = st;
          const __th_2 = xaBeX64Emit([15n, rD, lbl], __th_1);
          return xaBeX64StoreGpr(d0Xloc, rD, __th_2);
        } else if (al_equal(opstr, "l.sext")) {
          const hasTy = (pairp(args) && al_eq(xaAirVOpTag(head(args)), sym("imm-type")));
          const srcOp = (al_truthy(hasTy) ? nth(1n, args) : head(args));
          const sty = String(xaAirVOpType(srcOp, valtbl));
          const w = (al_equal(sty, "i8") ? 8n : (al_equal(sty, "i16") ? 16n : (al_equal(sty, "i32") ? 32n : 0n)));
          const dg = xaBeX64OpGprId(d0Xloc);
          const rD = ((dg >= 0n) ? dg : 11n);
          const sg = (
            al_eq(xaAirVOpTag(srcOp), sym("var"))
              ? xaBeX64OpGprId(xaBeX64VregLoc(xaAirVOpArg1(srcOp), locMap, vmap, fr))
              : -1n
          );
          if ((w > 0n)) {
            if ((sg >= 0n)) {
              const __th_1 = st;
              const __th_2 = xaBeX64Emit([145n, w, rD, sg], __th_1);
              return xaBeX64StoreGpr(d0Xloc, rD, __th_2);
            } else {
              const __th_1 = st;
              const __th_2 = xaBeX64LoadOpGpr(srcOp, rD, locMap, vmap, fr, null, dataMap, __th_1);
              const __th_3 = xaBeX64Emit([145n, w, rD, rD], __th_2);
              return xaBeX64StoreGpr(d0Xloc, rD, __th_3);
            }
          } else {
            return xaBeX64MoveOpToXloc(d0Xloc, srcOp, locMap, vmap, fr, null, dataMap, st);
          }
        } else if ((al_equal(opstr, "l.sub.ovf") || al_equal(opstr, "l.sub.c"))) {
          const d1Xloc = xaBeX64VregLoc(xaAirVDstName(nth(1n, dsts)), locMap, vmap, fr);
          return xaBeX64EmitAluOvf(24n, (al_equal(opstr, "l.sub.c") ? "b" : "o"), d0Xloc, d1Xloc, nth(0n, args), nth(1n, args), locMap, vmap, fr, dataMap, st);
        } else if ((al_equal(opstr, "l.sdiv") || al_equal(opstr, "l.srem"))) {
          return xaBeX64EmitDivrem(opstr, d0Ty, d0Xloc, nth(0n, args), nth(1n, args), locMap, vmap, fr, dataMap, st);
        } else if ((al_equal(opstr, "l.store.rel") || al_equal(opstr, "l.store.sc"))) {
          const hasTy = (pairp(args) && al_eq(xaAirVOpTag(head(args)), sym("imm-type")));
          const mty = (al_truthy(hasTy) ? String(xaAirVOpArg1(head(args))) : "i64");
          const rem = (al_truthy(hasTy) ? tail(args) : args);
          if (al_equal(mty, "i16")) {
            return xaBeX64EmitSub64Atomic("store", "i16", null, rem, locMap, vmap, fr, dataMap, st);
          } else {
            return xaBeX64EmitStore(args, al_equal(opstr, "l.store.sc"), locMap, vmap, fr, dataMap, st);
          }
        } else if (al_equal(opstr, "l.sys")) {
          const sysRegs = ["rax", "rdi", "rsi", "rdx", "r10", "r8", "r9"];
          const a0 = head(args);
          const sysArgs = (
            al_eq(xaAirVOpTag(a0), sym("imm-sym"))
              ? (() => {
                const sname = stringDowncase(xaAirVOpArg1(a0));
                const snum = xaBeX64SysNum(sname);
                if ((snum === null)) {
                  throw new Error(("Unknown Linux x86-64 syscall name in l.sys: " + sname));
                } else {
                  return cons([sym("imm-i"), snum], tail(args));
                }
              })()
              : args
          );
          const sp = xaBeX64MvRegPairsTyped(sysArgs, sysRegs, null, locMap, vmap, null, null);
          const movs = ((head(sp) === null) ? null : xaAirRaResolveParcopy(head(sp), "r11"));
          const __th_1 = (
            (pairp(movs) && al_eq(head(movs), sym("err")))
              ? (() => { throw new Error(("Syscall parcopy error: " + nth(1n, movs))); })()
              : xaBeX64EmitParcopyMovs(movs, fr, st)
          );
          const __th_2 = xaBeX64LoadImmTypedArgs(tail(sp), locMap, vmap, fr, dataMap, __th_1);
          const __th_3 = xaBeX64Emit([53n], __th_2);
          return xaBeX64StoreGpr(d0Xloc, 0n, __th_3);
        } else if (al_equal(opstr, "l.spin-hint")) {
          return xaBeX64Emit([75n], st);
        } else {
          throw new Error(("Unsupported AIR-L instruction in xa_be_x64: " + opstr));
        }
      }
      case 118n:
      {
        if ((al_equal(opstr, "l.val.bits") || al_equal(opstr, "l.val.from.i64"))) {
          return xaBeX64MoveOpToXloc(d0Xloc, head(args), locMap, vmap, fr, null, dataMap, st);
        } else {
          throw new Error(("Unsupported AIR-L instruction in xa_be_x64: " + opstr));
        }
      }
      case 116n:
      {
        if (al_equal(opstr, "l.tag")) {
          const opA = nth(0n, args);
          const tg = xaAirVOpArg1(nth(1n, args));
          const dg = xaBeX64OpGprId(d0Xloc);
          const rD = ((dg >= 0n) ? dg : 11n);
          const ag = (
            al_eq(xaAirVOpTag(opA), sym("var"))
              ? xaBeX64OpGprId(xaBeX64VregLoc(xaAirVOpArg1(opA), locMap, vmap, fr))
              : -1n
          );
          if ((tg === 0n)) {
            return xaBeX64MoveOpToXloc(d0Xloc, opA, locMap, vmap, fr, null, dataMap, st);
          } else if (((ag >= 0n) && (!(rD === ag)) && al_truthy(xaBeX64I32Fits(tg)))) {
            const __th_1 = st;
            const __th_2 = xaBeX64Emit([14n, rD, ag, tg], __th_1);
            return xaBeX64StoreGpr(d0Xloc, rD, __th_2);
          } else {
            const __th_1 = st;
            const __th_2 = xaBeX64LoadOpGpr(opA, rD, locMap, vmap, fr, null, dataMap, __th_1);
            const __th_3 = xaBeX64Emit([11n, rD, tg], __th_2);
            return xaBeX64StoreGpr(d0Xloc, rD, __th_3);
          }
        } else if (al_equal(opstr, "l.tc.load")) {
          return xaBeX64EmitTcLoad(d0Xloc, args, d0Ty, locMap, vmap, fr, dataMap, st);
        } else if (al_equal(opstr, "l.tc.store")) {
          return xaBeX64EmitTcStore(args, locMap, vmap, fr, dataMap, st);
        } else if (al_equal(opstr, "l.trunc")) {
          const hasTy = (pairp(args) && al_eq(xaAirVOpTag(head(args)), sym("imm-type")));
          const srcOp = (al_truthy(hasTy) ? nth(1n, args) : head(args));
          const rD = ((xaBeX64OpGprId(d0Xloc) >= 0n) ? xaBeX64OpGprId(d0Xloc) : 11n);
          const __th_1 = st;
          const __th_2 = xaBeX64LoadOpGpr(srcOp, rD, locMap, vmap, fr, null, dataMap, __th_1);
          const __th_3 = xaBeX64WrapRegWidth(rD, String(d0Ty), true, __th_2);
          return xaBeX64StoreGpr(d0Xloc, rD, __th_3);
        } else {
          throw new Error(("Unsupported AIR-L instruction in xa_be_x64: " + opstr));
        }
      }
      case 101n:
      {
        if (al_equal(opstr, "l.eq")) {
          return xaBeX64EmitCmpB1("e", d0Xloc, nth(0n, args), nth(1n, args), locMap, vmap, fr, dataMap, st);
        } else {
          throw new Error(("Unsupported AIR-L instruction in xa_be_x64: " + opstr));
        }
      }
      case 110n:
      {
        if (al_equal(opstr, "l.ne")) {
          return xaBeX64EmitCmpB1("ne", d0Xloc, nth(0n, args), nth(1n, args), locMap, vmap, fr, dataMap, st);
        } else if (al_equal(opstr, "l.not")) {
          const rD = ((xaBeX64OpGprId(d0Xloc) >= 0n) ? xaBeX64OpGprId(d0Xloc) : 11n);
          const __th_1 = st;
          const __th_2 = xaBeX64LoadOpGpr(head(args), rD, locMap, vmap, fr, null, dataMap, __th_1);
          const __th_3 = xaBeX64Emit([62n, rD], __th_2);
          const __th_4 = xaBeX64WrapRegWidth(rD, String(d0Ty), true, __th_3);
          return xaBeX64StoreGpr(d0Xloc, rD, __th_4);
        } else if (al_equal(opstr, "l.neg")) {
          const rD = ((xaBeX64OpGprId(d0Xloc) >= 0n) ? xaBeX64OpGprId(d0Xloc) : 11n);
          const __th_1 = st;
          const __th_2 = xaBeX64LoadOpGpr(head(args), rD, locMap, vmap, fr, null, dataMap, __th_1);
          const __th_3 = xaBeX64Emit([61n, rD], __th_2);
          const __th_4 = xaBeX64WrapRegWidth(rD, String(d0Ty), true, __th_3);
          return xaBeX64StoreGpr(d0Xloc, rD, __th_4);
        } else {
          throw new Error(("Unsupported AIR-L instruction in xa_be_x64: " + opstr));
        }
      }
      case 112n:
      {
        if (al_equal(opstr, "l.ptr.add")) {
          return xaBeX64EmitAluGpr(23n, 11n, d0Xloc, nth(0n, args), nth(1n, args), "i64", locMap, vmap, fr, dataMap, st);
        } else if (al_equal(opstr, "l.ptr.to.i64")) {
          return xaBeX64MoveOpToXloc(d0Xloc, head(args), locMap, vmap, fr, null, dataMap, st);
        } else if (al_equal(opstr, "l.popcnt")) {
          const rD = ((xaBeX64OpGprId(d0Xloc) >= 0n) ? xaBeX64OpGprId(d0Xloc) : 11n);
          const dty = String(d0Ty);
          const opA = head(args);
          const ag = (
            (al_truthy(xaBeX64W64P(dty)) && al_eq(xaAirVOpTag(opA), sym("var")))
              ? xaBeX64OpGprId(xaBeX64VregLoc(xaAirVOpArg1(opA), locMap, vmap, fr))
              : -1n
          );
          if ((ag >= 0n)) {
            const __th_1 = st;
            const __th_2 = xaBeX64Emit([69n, rD, ag], __th_1);
            return xaBeX64StoreGpr(d0Xloc, rD, __th_2);
          } else {
            const s0 = xaBeX64LoadOpGpr(opA, 11n, locMap, vmap, fr, null, dataMap, st);
            const s1 = (al_equal(dty, "i8") ? xaBeX64Emit([31n, 11n, 255n], s0) : (al_equal(dty, "i16") ? xaBeX64Emit([31n, 11n, 65535n], s0) : (al_equal(dty, "i32") ? xaBeX64Emit([56n, 11n, 11n], s0) : s0)));
            const __th_1 = s1;
            const __th_2 = xaBeX64Emit([69n, rD, 11n], __th_1);
            return xaBeX64StoreGpr(d0Xloc, rD, __th_2);
          }
        } else {
          throw new Error(("Unsupported AIR-L instruction in xa_be_x64: " + opstr));
        }
      }
      case 103n:
      {
        if (al_equal(opstr, "l.gt")) {
          return xaBeX64EmitCmpB1("g", d0Xloc, nth(0n, args), nth(1n, args), locMap, vmap, fr, dataMap, st);
        } else if (al_equal(opstr, "l.ge")) {
          return xaBeX64EmitCmpB1("ge", d0Xloc, nth(0n, args), nth(1n, args), locMap, vmap, fr, dataMap, st);
        } else {
          throw new Error(("Unsupported AIR-L instruction in xa_be_x64: " + opstr));
        }
      }
      case 117n:
      {
        if (al_equal(opstr, "l.ult")) {
          return xaBeX64EmitCmpB1("b", d0Xloc, nth(0n, args), nth(1n, args), locMap, vmap, fr, dataMap, st);
        } else if (al_equal(opstr, "l.ule")) {
          return xaBeX64EmitCmpB1("be", d0Xloc, nth(0n, args), nth(1n, args), locMap, vmap, fr, dataMap, st);
        } else if (al_equal(opstr, "l.ugt")) {
          return xaBeX64EmitCmpB1("a", d0Xloc, nth(0n, args), nth(1n, args), locMap, vmap, fr, dataMap, st);
        } else if (al_equal(opstr, "l.uge")) {
          return xaBeX64EmitCmpB1("ae", d0Xloc, nth(0n, args), nth(1n, args), locMap, vmap, fr, dataMap, st);
        } else if ((al_equal(opstr, "l.udiv") || al_equal(opstr, "l.urem"))) {
          return xaBeX64EmitDivrem(opstr, d0Ty, d0Xloc, nth(0n, args), nth(1n, args), locMap, vmap, fr, dataMap, st);
        } else if (al_equal(opstr, "l.umulh")) {
          return xaBeX64EmitMulWide(63n, nth(0n, args), nth(1n, args), null, d0Xloc, locMap, vmap, fr, dataMap, st);
        } else {
          throw new Error(("Unsupported AIR-L instruction in xa_be_x64: " + opstr));
        }
      }
      case 122n:
      {
        if (al_equal(opstr, "l.zext")) {
          const hasTy = (pairp(args) && al_eq(xaAirVOpTag(head(args)), sym("imm-type")));
          const srcOp = (al_truthy(hasTy) ? nth(1n, args) : head(args));
          const sty = String(xaAirVOpType(srcOp, valtbl));
          const rD = ((xaBeX64OpGprId(d0Xloc) >= 0n) ? xaBeX64OpGprId(d0Xloc) : 11n);
          const st1 = xaBeX64LoadOpGpr(srcOp, rD, locMap, vmap, fr, null, dataMap, st);
          const __th_1 = ((!(al_equal(sty, "b1"))) ? xaBeX64WrapRegWidth(rD, sty, null, st1) : (al_truthy(xaAirOptLCmpResultP(srcOp, valtbl)) ? st1 : xaBeX64Emit([31n, rD, 1n], st1)));
          const __th_2 = xaBeX64WrapRegWidth(rD, String(d0Ty), true, __th_1);
          return xaBeX64StoreGpr(d0Xloc, rD, __th_2);
        } else {
          throw new Error(("Unsupported AIR-L instruction in xa_be_x64: " + opstr));
        }
      }
      case 111n:
      {
        if (al_equal(opstr, "l.or")) {
          return xaBeX64EmitAluGpr(25n, 32n, d0Xloc, nth(0n, args), nth(1n, args), String(d0Ty), locMap, vmap, fr, dataMap, st);
        } else {
          throw new Error(("Unsupported AIR-L instruction in xa_be_x64: " + opstr));
        }
      }
      case 120n:
      {
        if (al_equal(opstr, "l.xor")) {
          return xaBeX64EmitAluGpr(27n, 33n, d0Xloc, nth(0n, args), nth(1n, args), String(d0Ty), locMap, vmap, fr, dataMap, st);
        } else if ((al_equal(opstr, "l.xchg") || al_equal(opstr, "l.xadd"))) {
          const hasTy = (pairp(args) && al_eq(xaAirVOpTag(head(args)), sym("imm-type")));
          const mty = (al_truthy(hasTy) ? String(xaAirVOpArg1(head(args))) : String(d0Ty));
          const rem = (al_truthy(hasTy) ? tail(args) : args);
          if ((al_equal(mty, "b1") ||
            al_equal(mty, "i8") ||
            al_equal(mty, "i16") ||
            al_equal(mty, "i32") ||
            al_equal(mty, "f32"))) {
            return xaBeX64EmitSub64Atomic((al_equal(opstr, "l.xchg") ? "xchg" : "xadd"), mty, dsts, rem, locMap, vmap, fr, dataMap, st);
          } else {
            const opBase = nth(0n, rem);
            const opOff = nth(1n, rem);
            const opVal = nth(2n, rem);
            const dg = xaBeX64OpGprId(d0Xloc);
            const t0 = ((dg >= 0n) ? dg : xaBeX64PickGprTemp(null));
            const tmp0 = xaBeX64FrTmp0(fr);
            const lckOp = (al_equal(opstr, "l.xchg") ? 73n : 72n);
            const s0 = ((dg < 0n) ? xaBeX64Emit([3n, 5n, tmp0, t0], st) : st);
            const s1 = (() => {
              const __th_1 = s0;
              const __th_2 = xaBeX64EmitAddrAdd(11n, opBase, opOff, locMap, vmap, fr, dataMap, __th_1);
              const __th_3 = xaBeX64LoadOpGpr(opVal, t0, locMap, vmap, fr, null, dataMap, __th_2);
              const __th_4 = xaBeX64Emit([lckOp, 11n, 0n, t0], __th_3);
              return xaBeX64StoreGpr(d0Xloc, t0, __th_4);
            })();
            if ((dg < 0n)) {
              return xaBeX64Emit([2n, t0, 5n, tmp0], s1);
            } else {
              return s1;
            }
          }
        } else {
          throw new Error(("Unsupported AIR-L instruction in xa_be_x64: " + opstr));
        }
      }
      case 109n:
      {
        if (al_equal(opstr, "l.mul")) {
          return xaBeX64EmitAluGpr(37n, 77n, d0Xloc, nth(0n, args), nth(1n, args), String(d0Ty), locMap, vmap, fr, dataMap, st);
        } else if (al_equal(opstr, "l.mul.ovf")) {
          const d1Xloc = xaBeX64VregLoc(xaAirVDstName(nth(1n, dsts)), locMap, vmap, fr);
          return xaBeX64EmitAluOvf(37n, "o", d0Xloc, d1Xloc, nth(0n, args), nth(1n, args), locMap, vmap, fr, dataMap, st);
        } else if (al_equal(opstr, "l.mulh")) {
          return xaBeX64EmitMulWide(64n, nth(0n, args), nth(1n, args), null, d0Xloc, locMap, vmap, fr, dataMap, st);
        } else if (al_equal(opstr, "l.memcpy")) {
          const lenOp = nth(2n, args);
          const immLenP = al_eq(xaAirVOpTag(lenOp), sym("imm-i"));
          const immN = (al_truthy(immLenP) ? xaAirVOpArg1(lenOp) : 0n);
          if ((al_truthy(immLenP) && (immN <= 0n))) {
            return st;
          } else if ((al_truthy(immLenP) && (immN <= 64n))) {
            const __th_1 = st;
            const __th_2 = xaBeX64EmitFixedArgsSetup([nth(0n, args), nth(1n, args)], null, valtbl, locMap, vmap, fr, dataMap, __th_1);
            return xaBeX64EmitMemcpyImm(0n, immN, __th_2);
          } else {
            const lqR = xaBeX64NewLbl(".Lmcpq_", st);
            const lq = head(lqR);
            const lbR = xaBeX64NewLbl(".Lmcpb_", tail(lqR));
            const lb = head(lbR);
            const lbtR = xaBeX64NewLbl(".Lmcpt_", tail(lbR));
            const lbt = head(lbtR);
            const lrepR = xaBeX64NewLbl(".Lmcpr_", tail(lbtR));
            const lrep = head(lrepR);
            const ldnR = xaBeX64NewLbl(".Lmcdn_", tail(lrepR));
            const ldn = head(ldnR);
            const __th_1 = tail(ldnR);
            const __th_2 = xaBeX64EmitFixedArgsSetup(args, null, valtbl, locMap, vmap, fr, dataMap, __th_1);
            const __th_3 = xaBeX64Emit([28n, 2n, 2n], __th_2);
            const __th_4 = xaBeX64Emit([5n, "le", ldn], __th_3);
            const __th_5 = xaBeX64Emit([1n, 1n, 2n], __th_4);
            const __th_6 = xaBeX64Emit([10n, 1n, 64n], __th_5);
            const __th_7 = xaBeX64Emit([5n, "ae", lrep], __th_6);
            const __th_8 = xaBeX64Emit([35n, 1n, 3n], __th_7);
            const __th_9 = xaBeX64Emit([5n, "e", lbt], __th_8);
            const __th_10 = xaBeX64Emit([0n, lq], __th_9);
            const __th_11 = xaBeX64Emit([2n, 11n, 6n, 0n], __th_10);
            const __th_12 = xaBeX64Emit([3n, 7n, 0n, 11n], __th_11);
            const __th_13 = xaBeX64Emit([11n, 6n, 8n], __th_12);
            const __th_14 = xaBeX64Emit([11n, 7n, 8n], __th_13);
            const __th_15 = xaBeX64Emit([12n, 1n, 1n], __th_14);
            const __th_16 = xaBeX64Emit([5n, "ne", lq], __th_15);
            const __th_17 = xaBeX64Emit([0n, lbt], __th_16);
            const __th_18 = xaBeX64Emit([31n, 2n, 7n], __th_17);
            const __th_19 = xaBeX64Emit([5n, "e", ldn], __th_18);
            const __th_20 = xaBeX64Emit([0n, lb], __th_19);
            const __th_21 = xaBeX64Emit([38n, 11n, 6n, 0n], __th_20);
            const __th_22 = xaBeX64Emit([39n, 7n, 0n, 11n], __th_21);
            const __th_23 = xaBeX64Emit([11n, 6n, 1n], __th_22);
            const __th_24 = xaBeX64Emit([11n, 7n, 1n], __th_23);
            const __th_25 = xaBeX64Emit([12n, 2n, 1n], __th_24);
            const __th_26 = xaBeX64Emit([5n, "ne", lb], __th_25);
            const __th_27 = xaBeX64Emit([7n, ldn], __th_26);
            const __th_28 = xaBeX64Emit([0n, lrep], __th_27);
            const __th_29 = xaBeX64Emit([35n, 1n, 3n], __th_28);
            const __th_30 = xaBeX64Emit([55n], __th_29);
            const __th_31 = xaBeX64Emit([31n, 2n, 7n], __th_30);
            const __th_32 = xaBeX64Emit([5n, "e", ldn], __th_31);
            const __th_33 = xaBeX64Emit([1n, 1n, 2n], __th_32);
            const __th_34 = xaBeX64Emit([54n], __th_33);
            return xaBeX64Emit([0n, ldn], __th_34);
          }
        } else if (al_equal(opstr, "l.memset")) {
          const lqwR = xaBeX64NewLbl(".Lmsqw_", st);
          const lqw = head(lqwR);
          const ltlR = xaBeX64NewLbl(".Lmstl_", tail(lqwR));
          const ltl = head(ltlR);
          const lbR = xaBeX64NewLbl(".Lmset_", tail(ltlR));
          const lb = head(lbR);
          const ldnR = xaBeX64NewLbl(".Lmsdn_", tail(lbR));
          const ldn = head(ldnR);
          const __th_1 = tail(ldnR);
          const __th_2 = xaBeX64EmitFixedArgsSetup(args, null, valtbl, locMap, vmap, fr, dataMap, __th_1);
          const __th_3 = xaBeX64Emit([28n, 2n, 2n], __th_2);
          const __th_4 = xaBeX64Emit([5n, "le", ldn], __th_3);
          const __th_5 = xaBeX64Emit([10n, 2n, 8n], __th_4);
          const __th_6 = xaBeX64Emit([5n, "l", ltl], __th_5);
          const __th_7 = xaBeX64Emit([31n, 6n, 255n], __th_6);
          const __th_8 = xaBeX64Emit([4n, 0n, 72340172838076673n], __th_7);
          const __th_9 = xaBeX64Emit([37n, 0n, 6n], __th_8);
          const __th_10 = xaBeX64Emit([0n, lqw], __th_9);
          const __th_11 = xaBeX64Emit([3n, 7n, 0n, 0n], __th_10);
          const __th_12 = xaBeX64Emit([11n, 7n, 8n], __th_11);
          const __th_13 = xaBeX64Emit([12n, 2n, 8n], __th_12);
          const __th_14 = xaBeX64Emit([10n, 2n, 8n], __th_13);
          const __th_15 = xaBeX64Emit([5n, "ge", lqw], __th_14);
          const __th_16 = xaBeX64Emit([0n, ltl], __th_15);
          const __th_17 = xaBeX64Emit([28n, 2n, 2n], __th_16);
          const __th_18 = xaBeX64Emit([5n, "e", ldn], __th_17);
          const __th_19 = xaBeX64Emit([0n, lb], __th_18);
          const __th_20 = xaBeX64Emit([39n, 7n, 0n, 6n], __th_19);
          const __th_21 = xaBeX64Emit([11n, 7n, 1n], __th_20);
          const __th_22 = xaBeX64Emit([12n, 2n, 1n], __th_21);
          const __th_23 = xaBeX64Emit([5n, "ne", lb], __th_22);
          return xaBeX64Emit([0n, ldn], __th_23);
        } else {
          throw new Error(("Unsupported AIR-L instruction in xa_be_x64: " + opstr));
        }
      }
      case 102n:
      {
        if (al_equal(opstr, "l.fix.word")) {
          if ((al_truthy(xaBeX64AttrFlagP(xaAirInstAttrs(ins), "tag0")) ||
            al_truthy(xaBeX64OpShl3P(head(args), airFn)))) {
            return xaBeX64MoveOpToXloc(d0Xloc, head(args), locMap, vmap, fr, null, dataMap, st);
          } else {
            const rD = ((xaBeX64OpGprId(d0Xloc) >= 0n) ? xaBeX64OpGprId(d0Xloc) : 11n);
            const __th_1 = st;
            const __th_2 = xaBeX64LoadOpGpr(head(args), rD, locMap, vmap, fr, null, dataMap, __th_1);
            const __th_3 = xaBeX64Emit([31n, rD, -8n], __th_2);
            return xaBeX64StoreGpr(d0Xloc, rD, __th_3);
          }
        } else if (al_equal(opstr, "l.fp.get")) {
          return xaBeX64StoreGpr(d0Xloc, 5n, st);
        } else if (al_equal(opstr, "l.fadd")) {
          const f32P = al_equal(String(d0Ty), "f32");
          return xaBeX64EmitXmmBinopEx((al_truthy(f32P) ? 118n : 86n), d0Xloc, nth(0n, args), nth(1n, args), locMap, vmap, fr, dataMap, st, (al_truthy(f32P) ? "f32" : "f64"), null, null);
        } else if (al_equal(opstr, "l.fsub")) {
          const f32P = al_equal(String(d0Ty), "f32");
          return xaBeX64EmitXmmBinopEx(87n, d0Xloc, nth(0n, args), nth(1n, args), locMap, vmap, fr, dataMap, st, (al_truthy(f32P) ? "f32" : "f64"), f32P, null);
        } else if (al_equal(opstr, "l.fmul")) {
          const f32P = al_equal(String(d0Ty), "f32");
          return xaBeX64EmitXmmBinopEx((al_truthy(f32P) ? 119n : 88n), d0Xloc, nth(0n, args), nth(1n, args), locMap, vmap, fr, dataMap, st, (al_truthy(f32P) ? "f32" : "f64"), null, null);
        } else if (al_equal(opstr, "l.fdiv")) {
          const f32P = al_equal(String(d0Ty), "f32");
          return xaBeX64EmitXmmBinopEx(89n, d0Xloc, nth(0n, args), nth(1n, args), locMap, vmap, fr, dataMap, st, (al_truthy(f32P) ? "f32" : "f64"), f32P, null);
        } else if (al_equal(opstr, "l.fsqrt")) {
          const f32P = al_equal(String(d0Ty), "f32");
          const ety = (al_truthy(f32P) ? "f32" : "f64");
          const dx = xaBeX64OpXmmId(d0Xloc);
          const tx = ((dx >= 0n) ? dx : xaBeX64PickXmmTemp(null));
          const tmp0 = xaBeX64FrTmp0(fr);
          const s0 = ((dx < 0n) ? xaBeX64Emit(xaBeX64XmmSaveIns(fr, 5n, tmp0, tx), st) : st);
          const s1 = xaBeX64LoadOpXmmTyped(head(args), ety, tx, locMap, vmap, fr, dataMap, s0);
          const s2 = (al_truthy(f32P) ? xaBeX64Emit([116n, tx, tx], s1) : s1);
          const s3 = xaBeX64Emit([90n, tx, tx], s2);
          const s4 = (al_truthy(f32P) ? xaBeX64Emit([117n, tx, tx], s3) : s3);
          const s5 = xaBeX64StoreXmm(d0Xloc, tx, fr, s4);
          if ((dx < 0n)) {
            return xaBeX64Emit(xaBeX64XmmRestIns(fr, tx, 5n, tmp0), s5);
          } else {
            return s5;
          }
        } else if (al_equal(opstr, "l.fma")) {
          return xaBeX64EmitFma(d0Xloc, d0Ty, nth(0n, args), nth(1n, args), nth(2n, args), locMap, vmap, fr, dataMap, st);
        } else if (al_equal(opstr, "l.fcmp")) {
          return xaBeX64EmitFcmp(d0Xloc, args, valtbl, locMap, vmap, fr, dataMap, st);
        } else if (al_equal(opstr, "l.fence")) {
          const ord = (() => {
            const h = xaAirVGetAttr(xaAirInstAttrs(ins), "ord");
            if ((h === null)) {
              return "sc";
            } else {
              return String(tail(h));
            }
          })();
          if ((al_equal(ord, "sc") || al_equal(ord, "acqrel"))) {
            const __th_1 = st;
            const __th_2 = xaBeX64Emit([4n, 11n, 0n], __th_1);
            return xaBeX64Emit([73n, 5n, xaBeX64FrTmp2(fr), 11n], __th_2);
          } else {
            return st;
          }
        } else {
          throw new Error(("Unsupported AIR-L instruction in xa_be_x64: " + opstr));
        }
      }
      case 99n:
      {
        if (al_equal(opstr, "l.clo.self")) {
          return st;
        } else if (al_equal(opstr, "l.ctz")) {
          const rD = ((xaBeX64OpGprId(d0Xloc) >= 0n) ? xaBeX64OpGprId(d0Xloc) : 11n);
          const opA = head(args);
          const ag = (
            al_eq(xaAirVOpTag(opA), sym("var"))
              ? xaBeX64OpGprId(xaBeX64VregLoc(xaAirVOpArg1(opA), locMap, vmap, fr))
              : -1n
          );
          const srcR = ((ag >= 0n) ? ag : 11n);
          const lzeroR = xaBeX64NewLbl(".Lctz0_", st);
          const lzero = head(lzeroR);
          const ldnR = xaBeX64NewLbl(".Lctzd_", tail(lzeroR));
          const ldn = head(ldnR);
          const st0 = (
            (srcR === ag)
              ? tail(ldnR)
              : xaBeX64LoadOpGpr(opA, 11n, locMap, vmap, fr, null, dataMap, tail(ldnR))
          );
          if (((!(rD === 11n)) && (!(srcR === 11n)))) {
            const __th_1 = st0;
            const __th_2 = xaBeX64Emit([4n, 11n, 64n], __th_1);
            const __th_3 = xaBeX64Emit([78n, rD, srcR], __th_2);
            const __th_4 = xaBeX64Emit([76n, "e", rD, 11n], __th_3);
            return xaBeX64StoreGpr(d0Xloc, rD, __th_4);
          } else if ((!(rD === 11n))) {
            const __th_1 = st0;
            const __th_2 = xaBeX64Emit([4n, rD, 64n], __th_1);
            const __th_3 = xaBeX64Emit([78n, 11n, 11n], __th_2);
            const __th_4 = xaBeX64Emit([76n, "ne", rD, 11n], __th_3);
            return xaBeX64StoreGpr(d0Xloc, rD, __th_4);
          } else {
            const __th_1 = st0;
            const __th_2 = xaBeX64Emit([28n, srcR, srcR], __th_1);
            const __th_3 = xaBeX64Emit([5n, "e", lzero], __th_2);
            const __th_4 = xaBeX64Emit([78n, rD, srcR], __th_3);
            const __th_5 = xaBeX64Emit([7n, ldn], __th_4);
            const __th_6 = xaBeX64Emit([0n, lzero], __th_5);
            const __th_7 = xaBeX64Emit([4n, rD, 64n], __th_6);
            const __th_8 = xaBeX64Emit([0n, ldn], __th_7);
            return xaBeX64StoreGpr(d0Xloc, rD, __th_8);
          }
        } else if (al_equal(opstr, "l.clz")) {
          return xaBeX64EmitClzClean(d0Xloc, head(args), locMap, vmap, fr, dataMap, st);
        } else if (al_equal(opstr, "l.cvt.i64.f64")) {
          const dx = xaBeX64OpGprId(d0Xloc);
          const rD = ((dx >= 0n) ? dx : 11n);
          const tx = xaBeX64PickXmmTemp(null);
          const tmp0 = xaBeX64FrTmp0(fr);
          const s0 = (() => {
            const __th_1 = st;
            const __th_2 = xaBeX64Emit(xaBeX64XmmSaveIns(fr, 5n, tmp0, tx), __th_1);
            const __th_3 = xaBeX64LoadOpXmm(head(args), tx, locMap, vmap, fr, dataMap, __th_2);
            const __th_4 = xaBeX64Emit([93n, rD, tx], __th_3);
            return xaBeX64Emit(xaBeX64XmmRestIns(fr, tx, 5n, tmp0), __th_4);
          })();
          return xaBeX64StoreGpr(d0Xloc, rD, s0);
        } else if (al_equal(opstr, "l.cvt.f64.i64")) {
          const dx = xaBeX64OpXmmId(d0Xloc);
          const tx = ((dx >= 0n) ? dx : xaBeX64PickXmmTemp(null));
          const tmp0 = xaBeX64FrTmp0(fr);
          const s0 = ((dx < 0n) ? xaBeX64Emit(xaBeX64XmmSaveIns(fr, 5n, tmp0, tx), st) : st);
          const s1 = (() => {
            const __th_1 = s0;
            const __th_2 = xaBeX64LoadOpGpr(head(args), 11n, locMap, vmap, fr, null, dataMap, __th_1);
            const __th_3 = xaBeX64Emit([92n, tx, 11n], __th_2);
            return xaBeX64StoreXmm(d0Xloc, tx, fr, __th_3);
          })();
          if ((dx < 0n)) {
            return xaBeX64Emit(xaBeX64XmmRestIns(fr, tx, 5n, tmp0), s1);
          } else {
            return s1;
          }
        } else if (al_equal(opstr, "l.cvt.f32.f64")) {
          const dx = xaBeX64OpXmmId(d0Xloc);
          const tx = ((dx >= 0n) ? dx : xaBeX64PickXmmTemp(null));
          const tmp0 = xaBeX64FrTmp0(fr);
          const s0 = ((dx < 0n) ? xaBeX64Emit(xaBeX64XmmSaveIns(fr, 5n, tmp0, tx), st) : st);
          const s1 = (() => {
            const __th_1 = s0;
            const __th_2 = xaBeX64LoadOpXmm(head(args), tx, locMap, vmap, fr, dataMap, __th_1);
            const __th_3 = xaBeX64Emit([117n, tx, tx], __th_2);
            return xaBeX64StoreXmm(d0Xloc, tx, fr, __th_3);
          })();
          if ((dx < 0n)) {
            return xaBeX64Emit(xaBeX64XmmRestIns(fr, tx, 5n, tmp0), s1);
          } else {
            return s1;
          }
        } else if (al_equal(opstr, "l.cvt.f64.f32")) {
          const dx = xaBeX64OpXmmId(d0Xloc);
          const tx = ((dx >= 0n) ? dx : xaBeX64PickXmmTemp(null));
          const tmp0 = xaBeX64FrTmp0(fr);
          const s0 = ((dx < 0n) ? xaBeX64Emit(xaBeX64XmmSaveIns(fr, 5n, tmp0, tx), st) : st);
          const s1 = (() => {
            const __th_1 = s0;
            const __th_2 = xaBeX64LoadOpXmm(head(args), tx, locMap, vmap, fr, dataMap, __th_1);
            const __th_3 = xaBeX64Emit([116n, tx, tx], __th_2);
            return xaBeX64StoreXmm(d0Xloc, tx, fr, __th_3);
          })();
          if ((dx < 0n)) {
            return xaBeX64Emit(xaBeX64XmmRestIns(fr, tx, 5n, tmp0), s1);
          } else {
            return s1;
          }
        } else if (al_equal(opstr, "l.cas")) {
          const hasTy = (pairp(args) && al_eq(xaAirVOpTag(head(args)), sym("imm-type")));
          const mty = (al_truthy(hasTy) ? String(xaAirVOpArg1(head(args))) : String(d0Ty));
          const rem = (al_truthy(hasTy) ? tail(args) : args);
          if ((al_equal(mty, "b1") ||
            al_equal(mty, "i8") ||
            al_equal(mty, "i16") ||
            al_equal(mty, "i32") ||
            al_equal(mty, "f32"))) {
            return xaBeX64EmitSub64Atomic("cas", mty, dsts, rem, locMap, vmap, fr, dataMap, st);
          } else {
            const s1 = xaBeX64EmitCas64Core(d0Xloc, nth(0n, rem), nth(1n, rem), nth(2n, rem), nth(3n, rem), locMap, vmap, fr, dataMap, st);
            if ((xaListLen(dsts) >= 2n)) {
              const d1Xloc = xaBeX64VregLoc(xaAirVDstName(nth(1n, dsts)), locMap, vmap, fr);
              const d1g = xaBeX64OpGprId(d1Xloc);
              if ((d1g >= 0n)) {
                const __th_1 = s1;
                const __th_2 = xaBeX64Emit([140n, "e", d1g], __th_1);
                return xaBeX64Emit([141n, d1g], __th_2);
              } else {
                const t0 = xaBeX64PickGprTemp([0n]);
                const tmp0 = xaBeX64FrTmp0(fr);
                const __th_1 = s1;
                const __th_2 = xaBeX64Emit([3n, 5n, tmp0, t0], __th_1);
                const __th_3 = xaBeX64Emit([140n, "e", t0], __th_2);
                const __th_4 = xaBeX64Emit([141n, t0], __th_3);
                const __th_5 = xaBeX64StoreGpr(d1Xloc, t0, __th_4);
                return xaBeX64Emit([2n, t0, 5n, tmp0], __th_5);
              }
            } else {
              return s1;
            }
          }
        } else if (al_equal(opstr, "l.cycles")) {
          const __th_1 = st;
          const __th_2 = xaBeX64Emit([68n], __th_1);
          const __th_3 = xaBeX64Emit([34n, 2n, 32n], __th_2);
          const __th_4 = xaBeX64Emit([25n, 0n, 2n], __th_3);
          return xaBeX64StoreGpr(d0Xloc, 0n, __th_4);
        } else if (al_equal(opstr, "l.cpu.has")) {
          return xaBeX64EmitCpuHas(d0Xloc, args, fr, st);
        } else {
          throw new Error(("Unsupported AIR-L instruction in xa_be_x64: " + opstr));
        }
      }
      case 104n:
      {
        if (al_equal(opstr, "l.hp.get")) {
          return xaBeX64StoreGpr(d0Xloc, 12n, st);
        } else if (al_equal(opstr, "l.hp.set")) {
          return xaBeX64LoadOpGpr(head(args), 12n, locMap, vmap, fr, null, dataMap, st);
        } else if (al_equal(opstr, "l.hl.get")) {
          return xaBeX64StoreGpr(d0Xloc, 13n, st);
        } else if (al_equal(opstr, "l.hl.set")) {
          return xaBeX64LoadOpGpr(head(args), 13n, locMap, vmap, fr, null, dataMap, st);
        } else {
          throw new Error(("Unsupported AIR-L instruction in xa_be_x64: " + opstr));
        }
      }
      case 105n:
      {
        if (al_equal(opstr, "l.i64.to.ptr")) {
          return xaBeX64MoveOpToXloc(d0Xloc, head(args), locMap, vmap, fr, null, dataMap, st);
        } else if (al_equal(opstr, "l.icache.flush")) {
          return st;
        } else {
          throw new Error(("Unsupported AIR-L instruction in xa_be_x64: " + opstr));
        }
      }
      case 98n:
      {
        if (al_equal(opstr, "l.bitcast")) {
          const hasTy = (pairp(args) && al_eq(xaAirVOpTag(head(args)), sym("imm-type")));
          const srcOp = (al_truthy(hasTy) ? nth(1n, args) : head(args));
          const dty = String(d0Ty);
          if ((al_equal(dty, "f32") && al_eq(xaAirVOpTag(srcOp), sym("imm-f")))) {
            const dx = xaBeX64OpXmmId(d0Xloc);
            const tx = ((dx >= 0n) ? dx : xaBeX64PickXmmTemp(null));
            const tmp0 = xaBeX64FrTmp0(fr);
            const s0 = ((dx < 0n) ? xaBeX64Emit(xaBeX64XmmSaveIns(fr, 5n, tmp0, tx), st) : st);
            const s1 = (() => {
              const __th_1 = s0;
              const __th_2 = xaBeX64LoadOpXmmTyped(srcOp, "f32", tx, locMap, vmap, fr, dataMap, __th_1);
              return xaBeX64StoreXmm(d0Xloc, tx, fr, __th_2);
            })();
            if ((dx < 0n)) {
              return xaBeX64Emit(xaBeX64XmmRestIns(fr, tx, 5n, tmp0), s1);
            } else {
              return s1;
            }
          } else if (al_equal(dty, "i32")) {
            const s1 = xaBeX64MoveOpToXloc(d0Xloc, srcOp, locMap, vmap, fr, null, dataMap, st);
            const dg = xaBeX64OpGprId(d0Xloc);
            if ((dg >= 0n)) {
              return xaBeX64WrapRegWidth(dg, "i32", true, s1);
            } else {
              const __th_1 = s1;
              const __th_2 = xaBeX64LoadGpr(d0Xloc, 11n, __th_1);
              const __th_3 = xaBeX64WrapRegWidth(11n, "i32", true, __th_2);
              return xaBeX64StoreGpr(d0Xloc, 11n, __th_3);
            }
          } else {
            return xaBeX64MoveOpToXloc(d0Xloc, srcOp, locMap, vmap, fr, null, dataMap, st);
          }
        } else if (al_equal(opstr, "l.bswap")) {
          const rD = ((xaBeX64OpGprId(d0Xloc) >= 0n) ? xaBeX64OpGprId(d0Xloc) : 11n);
          const t0 = xaBeX64PickGprTemp([rD]);
          const tmp0 = xaBeX64FrTmp0(fr);
          const dty = String(d0Ty);
          if (al_equal(dty, "i8")) {
            const __th_1 = st;
            const __th_2 = xaBeX64LoadOpGpr(head(args), rD, locMap, vmap, fr, null, dataMap, __th_1);
            const __th_3 = xaBeX64WrapRegWidth(rD, "i8", true, __th_2);
            return xaBeX64StoreGpr(d0Xloc, rD, __th_3);
          } else if (al_equal(dty, "i16")) {
            const __th_1 = st;
            const __th_2 = xaBeX64LoadOpGpr(head(args), rD, locMap, vmap, fr, null, dataMap, __th_1);
            const __th_3 = xaBeX64Emit([138n, rD], __th_2);
            const __th_4 = xaBeX64Emit([35n, rD, 16n], __th_3);
            const __th_5 = xaBeX64WrapRegWidth(rD, "i16", true, __th_4);
            return xaBeX64StoreGpr(d0Xloc, rD, __th_5);
          } else if (al_equal(dty, "i32")) {
            const __th_1 = st;
            const __th_2 = xaBeX64LoadOpGpr(head(args), rD, locMap, vmap, fr, null, dataMap, __th_1);
            const __th_3 = xaBeX64Emit([138n, rD], __th_2);
            const __th_4 = xaBeX64WrapRegWidth(rD, "i32", true, __th_3);
            return xaBeX64StoreGpr(d0Xloc, rD, __th_4);
          } else {
            const __th_1 = st;
            const __th_2 = xaBeX64Emit([3n, 5n, tmp0, t0], __th_1);
            const __th_3 = xaBeX64LoadOpGpr(head(args), rD, locMap, vmap, fr, null, dataMap, __th_2);
            const __th_4 = xaBeX64Emit([1n, t0, rD], __th_3);
            const __th_5 = xaBeX64Emit([138n, t0], __th_4);
            const __th_6 = xaBeX64Emit([34n, t0, 32n], __th_5);
            const __th_7 = xaBeX64Emit([35n, rD, 32n], __th_6);
            const __th_8 = xaBeX64Emit([138n, rD], __th_7);
            const __th_9 = xaBeX64Emit([25n, rD, t0], __th_8);
            const __th_10 = xaBeX64Emit([2n, t0, 5n, tmp0], __th_9);
            return xaBeX64StoreGpr(d0Xloc, rD, __th_10);
          }
        } else {
          throw new Error(("Unsupported AIR-L instruction in xa_be_x64: " + opstr));
        }
      }
      case 114n:
      {
        if (al_equal(opstr, "l.rotr32")) {
          const dg = xaBeX64OpGprId(d0Xloc);
          const rD = (((dg >= 0n) && (!(dg === 1n))) ? dg : 11n);
          const dty = String(d0Ty);
          const wrapTy = (al_equal(dty, "i32") ? "i32" : "i64");
          if (al_eq(xaAirVOpTag(nth(1n, args)), sym("imm-i"))) {
            const ri = ((dg >= 0n) ? dg : 11n);
            const __th_1 = st;
            const __th_2 = xaBeX64LoadOpGpr(nth(0n, args), ri, locMap, vmap, fr, null, dataMap, __th_1);
            const __th_3 = xaBeX64Emit([137n, ri, al_mod(xaAirVOpArg1(nth(1n, args)), 32n)], __th_2);
            const __th_4 = xaBeX64WrapRegWidth(ri, wrapTy, true, __th_3);
            return xaBeX64StoreGpr(d0Xloc, ri, __th_4);
          } else {
            const aXloc = (
              al_eq(xaAirVOpTag(nth(0n, args)), sym("var"))
                ? xaBeX64VregLoc(xaAirVOpArg1(nth(0n, args)), locMap, vmap, fr)
                : null
            );
            const bXloc = (
              al_eq(xaAirVOpTag(nth(1n, args)), sym("var"))
                ? xaBeX64VregLoc(xaAirVOpArg1(nth(1n, args)), locMap, vmap, fr)
                : null
            );
            const ag = ((aXloc === null) ? -1n : xaBeX64OpGprId(aXloc));
            const bg = ((bXloc === null) ? -1n : xaBeX64OpGprId(bXloc));
            const f0 = ((bg >= 0n) ? [rD, 1n, bg] : [rD, 1n]);
            const forb = ((ag >= 0n) ? cons(ag, f0) : f0);
            const t0 = xaBeX64PickGprTemp(forb);
            const tmp0 = xaBeX64FrTmp0(fr);
            const tmp1 = xaBeX64FrTmp1(fr);
            const needSaveRcx = al_bool((!(dg === 1n)));
            const s0 = xaBeX64Emit([3n, 5n, tmp0, t0], st);
            const s1 = (al_truthy(needSaveRcx) ? xaBeX64Emit([3n, 5n, tmp1, 1n], s0) : s0);
            const s2 = (() => {
              const __th_1 = s1;
              const __th_2 = xaBeX64LoadOpGpr(nth(0n, args), t0, locMap, vmap, fr, null, dataMap, __th_1);
              const __th_3 = xaBeX64Emit([56n, t0, t0], __th_2);
              const __th_4 = xaBeX64LoadOpGpr(nth(1n, args), 1n, locMap, vmap, fr, null, dataMap, __th_3);
              const __th_5 = xaBeX64Emit([31n, 1n, 31n], __th_4);
              const __th_6 = xaBeX64Emit([1n, rD, t0], __th_5);
              const __th_7 = xaBeX64Emit([58n, rD], __th_6);
              const __th_8 = xaBeX64Emit([61n, 1n], __th_7);
              const __th_9 = xaBeX64Emit([11n, 1n, 32n], __th_8);
              const __th_10 = xaBeX64Emit([31n, 1n, 31n], __th_9);
              const __th_11 = xaBeX64Emit([57n, t0], __th_10);
              const __th_12 = xaBeX64Emit([56n, t0, t0], __th_11);
              const __th_13 = xaBeX64Emit([25n, rD, t0], __th_12);
              return xaBeX64WrapRegWidth(rD, wrapTy, true, __th_13);
            })();
            const s3 = (al_truthy(needSaveRcx) ? xaBeX64Emit([2n, 1n, 5n, tmp1], s2) : s2);
            const __th_1 = s3;
            const __th_2 = xaBeX64Emit([2n, t0, 5n, tmp0], __th_1);
            return xaBeX64StoreGpr(d0Xloc, rD, __th_2);
          }
        } else {
          throw new Error(("Unsupported AIR-L instruction in xa_be_x64: " + opstr));
        }
      }
      default:
      {
        throw new Error(("Unsupported AIR-L instruction in xa_be_x64: " + opstr));
      }
    }
  } else {
    throw new Error(("Unsupported AIR-L instruction in xa_be_x64: " + opstr));
  }
}

/** Map a symbolic Linux x86-64 syscall name (read, mmap, statx, close_range, etc.) to its ABI syscall number. */
function xaBeX64SysNum(sname) {
  if (al_equal(sname, "read")) {
    return 0n;
  } else if (al_equal(sname, "write")) {
    return 1n;
  } else if (al_equal(sname, "open")) {
    return 2n;
  } else if (al_equal(sname, "close")) {
    return 3n;
  } else if (al_equal(sname, "stat")) {
    return 4n;
  } else if (al_equal(sname, "fstat")) {
    return 5n;
  } else if (al_equal(sname, "lstat")) {
    return 6n;
  } else if (al_equal(sname, "poll")) {
    return 7n;
  } else if (al_equal(sname, "lseek")) {
    return 8n;
  } else if (al_equal(sname, "mmap")) {
    return 9n;
  } else if (al_equal(sname, "mprotect")) {
    return 10n;
  } else if (al_equal(sname, "munmap")) {
    return 11n;
  } else if (al_equal(sname, "brk")) {
    return 12n;
  } else if (al_equal(sname, "rt_sigaction")) {
    return 13n;
  } else if (al_equal(sname, "ioctl")) {
    return 16n;
  } else if (al_equal(sname, "pread64")) {
    return 17n;
  } else if (al_equal(sname, "pwrite64")) {
    return 18n;
  } else if (al_equal(sname, "pipe")) {
    return 22n;
  } else if (al_equal(sname, "sched_yield")) {
    return 24n;
  } else if (al_equal(sname, "dup")) {
    return 32n;
  } else if (al_equal(sname, "dup2")) {
    return 33n;
  } else if (al_equal(sname, "nanosleep")) {
    return 35n;
  } else if (al_equal(sname, "getpid")) {
    return 39n;
  } else if (al_equal(sname, "socket")) {
    return 41n;
  } else if (al_equal(sname, "connect")) {
    return 42n;
  } else if (al_equal(sname, "accept")) {
    return 43n;
  } else if (al_equal(sname, "sendto")) {
    return 44n;
  } else if (al_equal(sname, "recvfrom")) {
    return 45n;
  } else if (al_equal(sname, "shutdown")) {
    return 48n;
  } else if (al_equal(sname, "bind")) {
    return 49n;
  } else if (al_equal(sname, "listen")) {
    return 50n;
  } else if (al_equal(sname, "setsockopt")) {
    return 54n;
  } else if (al_equal(sname, "getsockopt")) {
    return 55n;
  } else if (al_equal(sname, "clone")) {
    return 56n;
  } else if (al_equal(sname, "fork")) {
    return 57n;
  } else if (al_equal(sname, "execve")) {
    return 59n;
  } else if (al_equal(sname, "exit")) {
    return 60n;
  } else if (al_equal(sname, "wait4")) {
    return 61n;
  } else if (al_equal(sname, "kill")) {
    return 62n;
  } else if (al_equal(sname, "fcntl")) {
    return 72n;
  } else if (al_equal(sname, "flock")) {
    return 73n;
  } else if (al_equal(sname, "fsync")) {
    return 74n;
  } else if (al_equal(sname, "fdatasync")) {
    return 75n;
  } else if (al_equal(sname, "ftruncate")) {
    return 77n;
  } else if (al_equal(sname, "getcwd")) {
    return 79n;
  } else if (al_equal(sname, "chdir")) {
    return 80n;
  } else if (al_equal(sname, "rename")) {
    return 82n;
  } else if (al_equal(sname, "mkdir")) {
    return 83n;
  } else if (al_equal(sname, "rmdir")) {
    return 84n;
  } else if (al_equal(sname, "unlink")) {
    return 87n;
  } else if (al_equal(sname, "readlink")) {
    return 89n;
  } else if (al_equal(sname, "chmod")) {
    return 90n;
  } else if (al_equal(sname, "fchmod")) {
    return 91n;
  } else if (al_equal(sname, "umask")) {
    return 95n;
  } else if (al_equal(sname, "getrlimit")) {
    return 97n;
  } else if (al_equal(sname, "getuid")) {
    return 102n;
  } else if (al_equal(sname, "getgid")) {
    return 104n;
  } else if (al_equal(sname, "geteuid")) {
    return 107n;
  } else if (al_equal(sname, "getegid")) {
    return 108n;
  } else if (al_equal(sname, "getppid")) {
    return 110n;
  } else if (al_equal(sname, "prctl")) {
    return 157n;
  } else if (al_equal(sname, "arch_prctl")) {
    return 158n;
  } else if (al_equal(sname, "gettid")) {
    return 186n;
  } else if (al_equal(sname, "futex")) {
    return 202n;
  } else if (al_equal(sname, "getdents64")) {
    return 217n;
  } else if (al_equal(sname, "clock_gettime")) {
    return 228n;
  } else if (al_equal(sname, "exit_group")) {
    return 231n;
  } else if (al_equal(sname, "openat")) {
    return 257n;
  } else if (al_equal(sname, "mkdirat")) {
    return 258n;
  } else if (al_equal(sname, "newfstatat")) {
    return 262n;
  } else if (al_equal(sname, "unlinkat")) {
    return 263n;
  } else if (al_equal(sname, "renameat")) {
    return 264n;
  } else if (al_equal(sname, "readlinkat")) {
    return 267n;
  } else if (al_equal(sname, "fchmodat")) {
    return 268n;
  } else if (al_equal(sname, "ppoll")) {
    return 271n;
  } else if (al_equal(sname, "accept4")) {
    return 288n;
  } else if (al_equal(sname, "dup3")) {
    return 292n;
  } else if (al_equal(sname, "pipe2")) {
    return 293n;
  } else if (al_equal(sname, "prlimit64")) {
    return 302n;
  } else if (al_equal(sname, "renameat2")) {
    return 316n;
  } else if (al_equal(sname, "seccomp")) {
    return 317n;
  } else if (al_equal(sname, "getrandom")) {
    return 318n;
  } else if (al_equal(sname, "statx")) {
    return 332n;
  } else if (al_equal(sname, "close_range")) {
    return 436n;
  } else {
    return null;
  }
}

/** Exact hardware FMA (via rt_has_avx2_fma) + clean scalar fallback */
function xaBeX64EmitFma(dstXloc, d0Ty, opA, opB, opC, locMap, vmap, fr, dataMap, st) {
  const ety = (al_equal(String(d0Ty), "f32") ? "f32" : "f64");
  return xaBeX64EmitHwFmaCore(null, ety, dstXloc, opA, opB, opC, locMap, vmap, fr, dataMap, st);
}

/**
 * Collect (dst-param-loc . src-arg-loc) parallel-copy pairs for variable arguments on a block edge; 32-byte vector
 * params move as "ymmN" register pairs (all 256 bits), never through 16-byte slots.
 */
function xaBeX64BrefVarPairs(bparams, argOps, vmap, locMap, vrepM, acc) {
  if (((bparams === null) || (argOps === null))) {
    return reverse(acc);
  } else {
    const p = head(bparams);
    const aop = head(argOps);
    if ((!(al_eq(xaAirVOpTag(aop), sym("var"))))) {
      return xaBeX64BrefVarPairs(tail(bparams), tail(argOps), vmap, locMap, vrepM, acc);
    } else {
      const dvid = vmap.get(xaAirVParamName(p));
      const svid = vmap.get(xaAirVOpArg1(aop));
      if (((dvid === null) || (svid === null))) {
        return xaBeX64BrefVarPairs(tail(bparams), tail(argOps), vmap, locMap, vrepM, acc);
      } else {
        const dloc = locMap.get(dvid);
        const sloc = locMap.get(svid);
        if (((dloc === null) || (sloc === null))) {
          return xaBeX64BrefVarPairs(tail(bparams), tail(argOps), vmap, locMap, vrepM, acc);
        } else if ((xaBeX64VBytes(xaAirVParamType(p)) > 16n)) {
          return xaBeX64BrefVarPairs(tail(bparams), tail(argOps), vmap, locMap, vrepM, cons(cons(xaBeX64YmmLoc(dloc), xaBeX64YmmLoc(sloc)), acc));
        } else {
          return xaBeX64BrefVarPairs(tail(bparams), tail(argOps), vmap, locMap, vrepM, cons(cons(xaAirRaParcopyTagLoc(dvid, dloc, vrepM), xaAirRaParcopyTagLoc(svid, sloc, vrepM)), acc));
        }
      }
    }
  }
}

/** Whether any edge-copy pair moves a 256-bit "ymmN" register location. */
function xaBeX64PairsHaveYmmP(pairs) {
  if ((pairs === null)) {
    return null;
  } else if (((xaBeX64YmmId(head(head(pairs))) >= 0n) || (xaBeX64YmmId(tail(head(pairs))) >= 0n))) {
    return true;
  } else {
    return xaBeX64PairsHaveYmmP(tail(pairs));
  }
}

/**
 * Rename every "xmmN" register location of an edge holding a 256-bit copy to "ymmN", so the parallel-copy
 * scheduler sees one name per physical register (its dependency order compares names) and register moves copy
 * all 256 bits; a narrower value moving to or from a slot keeps its XMM width (see `xa-be-x64-mov-xloc`).
 */
function xaBeX64PairsWiden(pairs, acc) {
  if ((pairs === null)) {
    return reverse(acc);
  } else {
    const p = head(pairs);
    const d = head(p);
    const s = tail(p);
    const d1 = ((xaBeX64XmmId(d) >= 0n) ? ("ymm" + String(xaBeX64XmmId(d))) : d);
    const s1 = ((xaBeX64XmmId(s) >= 0n) ? ("ymm" + String(xaBeX64XmmId(s))) : s);
    return xaBeX64PairsWiden(tail(pairs), cons(cons(d1, s1), acc));
  }
}

/**
 * Resolve SSA block-argument variable transfers on an outgoing edge into a cycle-free move list
 * (fast-pathing 0/1-move non-SIMD edges to skip YMM widening and full parallel-copy cycle resolution).
 */
function xaBeX64BrefEdgeMovs(bref, airFn, ctx) {
  const bargs = xaAirVOpArg2(bref);
  if ((bargs === null)) {
    return null;
  } else {
    const fr = al_at(ctx, 4n);
    const dstBid = (al_at(ctx, 7n)).get(xaAirVOpArg1(bref));
    const dblk = xaAirVBlkAt(xaAirFnBlocks(airFn), dstBid);
    const pairs0 = xaBeX64BrefVarPairs(xaAirBlkParams(dblk), bargs, al_at(ctx, 3n), al_at(ctx, 2n), xaBeX64FrVrepM(fr), null);
    if ((pairs0 === null)) {
      return null;
    } else {
      const pairs = (
        (al_truthy(xaBeX64FrHasSimd(fr)) && al_truthy(xaBeX64PairsHaveYmmP(pairs0)))
          ? xaBeX64PairsWiden(pairs0, null)
          : pairs0
      );
      if ((tail(pairs) === null)) {
        const d = head(head(pairs));
        const s = tail(head(pairs));
        if (al_equal(d, s)) {
          return null;
        } else {
          return [[sym("mov"), d, s]];
        }
      } else {
        const movs = xaAirRaResolveParcopy(pairs, "r11");
        if ((pairp(movs) && al_eq(head(movs), sym("err")))) {
          throw new Error(("Edge parcopy error: " + nth(1n, movs)));
        } else {
          return movs;
        }
      }
    }
  }
}

/** Materialize constant block arguments into their target block-parameter locations on an outgoing edge. */
function xaBeX64ConstEdgeArgs(bparams, argOps, locMap, vmap, fr, dataMap, st) {
  if (((bparams === null) || (argOps === null))) {
    return st;
  } else {
    const p = head(bparams);
    const aop = head(argOps);
    if (al_eq(xaAirVOpTag(aop), sym("var"))) {
      return xaBeX64ConstEdgeArgs(tail(bparams), tail(argOps), locMap, vmap, fr, dataMap, st);
    } else {
      const ploc = xaBeX64VregLoc(xaAirVParamName(p), locMap, vmap, fr);
      const boxP = xaAirVTypeIsP(xaAirVParamType(p), "val");
      return xaBeX64ConstEdgeArgs(tail(bparams), tail(argOps), locMap, vmap, fr, dataMap, xaBeX64MoveOpToXloc(ploc, aop, locMap, vmap, fr, boxP, dataMap, st));
    }
  }
}

/** Return true if a block reference passes any non-variable (constant) edge argument. */
function xaBeX64EdgeHasConstP(argOps) {
  if ((argOps === null)) {
    return null;
  } else if ((!(al_eq(xaAirVOpTag(head(argOps)), sym("var"))))) {
    return true;
  } else {
    return xaBeX64EdgeHasConstP(tail(argOps));
  }
}

/** Check whether branching to a block reference requires emitting any variable or constant edge copies. */
function xaBeX64BrefHasCopiesP(bref, airFn, ctx) {
  const bargs = xaAirVOpArg2(bref);
  if ((bargs === null)) {
    return null;
  } else {
    return al_or(xaBeX64EdgeHasConstP(bargs), () => pairp(xaBeX64BrefEdgeMovs(bref, airFn, ctx)));
  }
}

/** Emit pre-resolved variable parcopy moves followed by constant argument materializations for an edge. */
function xaBeX64EmitEdgeCopiesMovs(movs, bref, airFn, ctx, st) {
  const bargs = xaAirVOpArg2(bref);
  if (((movs === null) && (bargs === null))) {
    return st;
  } else {
    const fr = al_at(ctx, 4n);
    const st1 = ((movs === null) ? st : xaBeX64EmitParcopyMovs(movs, fr, st));
    if ((bargs === null)) {
      return st1;
    } else {
      const dstBid = (al_at(ctx, 7n)).get(xaAirVOpArg1(bref));
      const dblk = xaAirVBlkAt(xaAirFnBlocks(airFn), dstBid);
      return xaBeX64ConstEdgeArgs(xaAirBlkParams(dblk), bargs, al_at(ctx, 2n), al_at(ctx, 3n), fr, al_at(ctx, 1n), st1);
    }
  }
}

/** Resolve and emit all variable and constant SSA block-argument transfers for one CFG edge. */
function xaBeX64EmitEdgeCopies(srcBid, bref, airFn, ctx, st) {
  if ((xaAirVOpArg2(bref) === null)) {
    return st;
  } else {
    return xaBeX64EmitEdgeCopiesMovs(xaBeX64BrefEdgeMovs(bref, airFn, ctx), bref, airFn, ctx, st);
  }
}

/** Emit edge copies for a block reference and jump to its label unless it falls through to next-bid. */
function xaBeX64EmitJumpToBref(srcBid, bref0, nextBid, airFn, ctx, st) {
  const bjoinM = al_at(ctx, 9n);
  const bref = ((bjoinM === null) ? bref0 : xaBeX64ResolveBref(bref0, bjoinM, 6n));
  const bname = xaAirVOpArg1(bref);
  const dstBid = (al_at(ctx, 7n)).get(bname);
  const dstLbl = (al_at(ctx, 6n)).get(dstBid);
  const st1 = xaBeX64EmitEdgeCopies(srcBid, bref, airFn, ctx, st);
  if (((!(nextBid === null)) && (dstBid === nextBid))) {
    return st1;
  } else {
    return xaBeX64Emit([7n, dstLbl], st1);
  }
}

/** Materialize immediate arguments (with per-item boxing and f32/f64 typing) into target GPR/XMM regs. */
function xaBeX64LoadImmTypedArgs(items, locMap, vmap, fr, dataMap, st) {
  if ((items === null)) {
    return st;
  } else {
    const it = head(items);
    const rname = nth(0n, it);
    const op = nth(1n, it);
    const boxP = nth(2n, it);
    const ety = nth(3n, it);
    const gid = xaBeX64GprId(rname);
    if ((gid >= 0n)) {
      return xaBeX64LoadImmTypedArgs(tail(items), locMap, vmap, fr, dataMap, xaBeX64LoadConstReg(op, gid, boxP, dataMap, st));
    } else {
      const xid = xaBeX64XmmId(rname);
      return xaBeX64LoadImmTypedArgs(tail(items), locMap, vmap, fr, dataMap, xaBeX64LoadOpXmmTyped(op, ety, xid, locMap, vmap, fr, dataMap, st));
    }
  }
}

/** Split `ret` operands into GPR return items and FP/SIMD return items while preserving vector types. */
function xaBeX64PartitionRetArgs(args, rets, valtbl, gacc, facc) {
  if ((args === null)) {
    return cons(reverse(gacc), reverse(facc));
  } else {
    const op = head(args);
    const rty0 = (pairp(rets) ? head(rets) : xaAirVOpType(op, valtbl));
    const rty = ((rty0 === null) ? null : (pairp(rty0) ? rty0 : String(rty0)));
    const rk = xaAirRaRepKind(xaAirRaNormRep(((rty === null) ? "val" : rty)));
    const fpOrSimd = (al_eq(rk, sym("fp")) || al_eq(rk, sym("simd")));
    const item = cons(op, rty);
    const nrets = (pairp(rets) ? tail(rets) : null);
    if (al_truthy(fpOrSimd)) {
      return xaBeX64PartitionRetArgs(tail(args), nrets, valtbl, gacc, cons(item, facc));
    } else {
      return xaBeX64PartitionRetArgs(tail(args), nrets, valtbl, cons(item, gacc), facc);
    }
  }
}

/** Separate typed operands into register parcopy pairs (for vregs) and immediate load descriptors. */
function xaBeX64TypedRegPairs(items, regs, rkSimdP, vmap, locMap, regAcc, immAcc) {
  if (((items === null) || (regs === null))) {
    return cons(reverse(regAcc), reverse(immAcc));
  } else {
    const it = head(items);
    const op = head(it);
    const rty = tail(it);
    const rname = head(regs);
    const rk = xaAirRaRepKind(xaAirRaNormRep(((rty === null) ? "val" : rty)));
    const simdP = (al_truthy(rkSimdP) ? al_eq(rk, sym("simd")) : null);
    const boxP = al_equal(String(rty), "val");
    if (al_eq(xaAirVOpTag(op), sym("var"))) {
      const loc0 = locMap.get(vmap.get(xaAirVOpArg1(op)));
      const loc = (
        (al_truthy(simdP) && al_truthy(xaAirRaRawSlotP(loc0)))
          ? [sym("simd-slot"), nth(1n, loc0)]
          : loc0
      );
      return xaBeX64TypedRegPairs(tail(items), tail(regs), rkSimdP, vmap, locMap, cons(cons(rname, loc), regAcc), immAcc);
    } else {
      return xaBeX64TypedRegPairs(tail(items), tail(regs), rkSimdP, vmap, locMap, regAcc, cons([rname, op, boxP, rty], immAcc));
    }
  }
}

/** Store multi-value GPR return values at indices 4..7 into thread-context mv-roots (gs:[232..256]). */
function xaBeX64StoreMvExtraTyped(items, idx, locMap, vmap, fr, dataMap, st) {
  if ((items === null)) {
    return st;
  } else if ((idx < 4n)) {
    return xaBeX64StoreMvExtraTyped(tail(items), al_wrap((idx + 1n)), locMap, vmap, fr, dataMap, st);
  } else if ((!al_truthy(xaBeX64MvOffOkP(idx)))) {
    throw new Error(("x64 MV return overflow: mv-roots max 4 qwords (TC 232..263), got idx " + String(idx)));
  } else {
    const it = head(items);
    const op = head(it);
    const boxP = al_equal(String(tail(it)), "val");
    const gsOff = al_wrap((232n + al_wrap((8n * al_wrap((idx - 4n))))));
    return xaBeX64StoreMvExtraTyped(tail(items), al_wrap((idx + 1n)), locMap, vmap, fr, dataMap, (() => {
      const __th_1 = st;
      const __th_2 = xaBeX64LoadOpGpr(op, 11n, locMap, vmap, fr, boxP, dataMap, __th_1);
      return xaBeX64Emit([71n, gsOff, 11n], __th_2);
    })());
  }
}

/**
 * Lower `ret`: populate xmm0..xmm7 and GPR return lanes (setting gs:[216]/gs:[224] for MV returns
 * or clearing gs:[224] for single returns), run profiler exit + epilogue, and emit `ret`.
 */
function xaBeX64EmitRet(args, airFn, ctx, st) {
  const fr = al_at(ctx, 4n);
  const locMap = al_at(ctx, 2n);
  const vmap = al_at(ctx, 3n);
  const dataMap = al_at(ctx, 1n);
  const valtbl = xaAirFnValtbl(airFn);
  const part = xaBeX64PartitionRetArgs(args, xaAirFnRets(airFn), valtbl, null, null);
  const gprItems = head(part);
  const fpItems = tail(part);
  const _fpChk = (
    al_truthy(xaBeX64FpRetCountOkP(xaListLen(fpItems)))
      ? null
      : (() => { throw new Error(("x64 ret FP overflow: max 8 FP/SIMD return regs, got " + String(xaListLen(fpItems)))); })()
  );
  const tfp = ["xmm0", "xmm1", "xmm2", "xmm3", "xmm4", "xmm5", "xmm6", "xmm7"];
  const fpSp = (
    (fpItems === null)
      ? cons(null, null)
      : xaBeX64TypedRegPairs(fpItems, tfp, true, vmap, locMap, null, null)
  );
  const fpMovs = ((head(fpSp) === null) ? null : xaAirRaResolveParcopy(head(fpSp), "r11"));
  const stFp = (
    (pairp(fpMovs) && al_eq(head(fpMovs), sym("err")))
      ? (() => { throw new Error(("Ret FP parcopy error: " + nth(1n, fpMovs))); })()
      : (() => {
        const __th_1 = st;
        const __th_2 = xaBeX64EmitParcopyMovs(fpMovs, fr, __th_1);
        return xaBeX64LoadImmTypedArgs(tail(fpSp), locMap, vmap, fr, dataMap, __th_2);
      })()
  );
  const ng = xaListLen(gprItems);
  if ((ng === 0n)) {
    const __th_1 = stFp;
    const __th_2 = xaBeX64Emit([4n, 0n, 7n], __th_1);
    const __th_3 = xaBeX64Emit([150n, 224n, 0n], __th_2);
    const __th_4 = xaBeX64EmitProfExit(fr, __th_3);
    const __th_5 = xaBeX64EmitEpilogue(fr, __th_4);
    return xaBeX64Emit([21n], __th_5);
  } else if ((ng === 1n)) {
    const it0 = head(gprItems);
    const a0 = head(it0);
    const box0 = al_equal(String(tail(it0)), "val");
    const __th_1 = stFp;
    const __th_2 = xaBeX64LoadOpGpr(a0, 0n, locMap, vmap, fr, box0, dataMap, __th_1);
    const __th_3 = xaBeX64Emit([150n, 224n, 0n], __th_2);
    const __th_4 = xaBeX64EmitProfExit(fr, __th_3);
    const __th_5 = xaBeX64EmitEpilogue(fr, __th_4);
    return xaBeX64Emit([21n], __th_5);
  } else {
    const st1 = xaBeX64StoreMvExtraTyped(gprItems, 0n, locMap, vmap, fr, dataMap, stFp);
    const mvPairs = xaBeX64TypedRegPairs(gprItems, ["rax", "rdx", "rcx", "r8"], null, vmap, locMap, null, null);
    const regPairs = head(mvPairs);
    const immItems = tail(mvPairs);
    const movs = ((regPairs === null) ? null : xaAirRaResolveParcopy(regPairs, "r11"));
    const st2 = (
      (pairp(movs) && al_eq(head(movs), sym("err")))
        ? (() => { throw new Error(("Ret MV parcopy error: " + nth(1n, movs))); })()
        : xaBeX64EmitParcopyMovs(movs, fr, st1)
    );
    const st3 = xaBeX64LoadImmTypedArgs(immItems, locMap, vmap, fr, dataMap, st2);
    const framelessP = xaBeX64FrFramelessP(fr);
    const st4 = (() => {
      const __th_1 = st3;
      const __th_2 = xaBeX64Emit([4n, 11n, ng], __th_1);
      const __th_3 = xaBeX64Emit([71n, 216n, 11n], __th_2);
      const __th_4 = xaBeX64Emit((al_truthy(framelessP) ? [14n, 11n, 4n, 8n] : [14n, 11n, 5n, 16n]), __th_3);
      return xaBeX64Emit([71n, 224n, 11n], __th_4);
    })();
    const __th_1 = st4;
    const __th_2 = xaBeX64EmitProfExit(fr, __th_1);
    const __th_3 = xaBeX64EmitEpilogue(fr, __th_2);
    return xaBeX64Emit([21n], __th_3);
  }
}

/** Store extra multi-value catch-ret operands (index >= 4) into thread-context mv-roots (gs:[232..256]). */
function xaBeX64StoreMvExtra(args, idx, boxP, locMap, vmap, fr, dataMap, st) {
  if ((args === null)) {
    return st;
  } else if ((idx < 4n)) {
    return xaBeX64StoreMvExtra(tail(args), al_wrap((idx + 1n)), boxP, locMap, vmap, fr, dataMap, st);
  } else if ((!al_truthy(xaBeX64MvOffOkP(idx)))) {
    throw new Error(("x64 MV catch-ret overflow: mv-roots max 4 qwords (TC 232..263), got idx " + String(idx)));
  } else {
    const gsOff = al_wrap((232n + al_wrap((8n * al_wrap((idx - 4n))))));
    return xaBeX64StoreMvExtra(tail(args), al_wrap((idx + 1n)), boxP, locMap, vmap, fr, dataMap, (() => {
      const __th_1 = st;
      const __th_2 = xaBeX64LoadOpGpr(head(args), 11n, locMap, vmap, fr, boxP, dataMap, __th_1);
      return xaBeX64Emit([71n, gsOff, 11n], __th_2);
    })());
  }
}

/** Partition operands for MV catch-ret or l.sys into fixed-register parcopy pairs and immediate items. */
function xaBeX64MvRegPairsTyped(args, regs, boxP, locMap, vmap, regAcc, immAcc) {
  if (((args === null) || (regs === null))) {
    return cons(reverse(regAcc), reverse(immAcc));
  } else {
    const op = head(args);
    const rname = head(regs);
    if (al_eq(xaAirVOpTag(op), sym("var"))) {
      const loc = locMap.get(vmap.get(xaAirVOpArg1(op)));
      return xaBeX64MvRegPairsTyped(tail(args), tail(regs), boxP, locMap, vmap, cons(cons(rname, loc), regAcc), immAcc);
    } else {
      return xaBeX64MvRegPairsTyped(tail(args), tail(regs), boxP, locMap, vmap, regAcc, cons([rname, op, boxP, "val"], immAcc));
    }
  }
}

/**
 * Forward an active multi-value return across a frame-retaining tailcall by re-stamping
 * gs:[224] with the caller's expected rsp before running epilogue and `ret`.
 */
function xaBeX64EmitMvFwdEpilogue(fr, st) {
  const lskipR = xaBeX64NewLbl(".Lmvfw_", st);
  const lskip = head(lskipR);
  const __th_1 = tail(lskipR);
  const __th_2 = xaBeX64Emit([70n, 9n, 224n], __th_1);
  const __th_3 = xaBeX64Emit([22n, 9n, 4n], __th_2);
  const __th_4 = xaBeX64Emit([5n, "ne", lskip], __th_3);
  const __th_5 = xaBeX64Emit([14n, 9n, 5n, 16n], __th_4);
  const __th_6 = xaBeX64Emit([71n, 224n, 9n], __th_5);
  const __th_7 = xaBeX64Emit([0n, lskip], __th_6);
  const __th_8 = xaBeX64EmitProfExit(fr, __th_7);
  const __th_9 = xaBeX64EmitEpilogue(fr, __th_8);
  return xaBeX64Emit([21n], __th_9);
}

/** Map an AIR tailcall `(attr ret-guard <kind>)` attribute to its x86-64 `rt_tail_guard` descriptor code (0..21), or nil. */
function xaBeX64RetguardCode(attrs) {
  const a = xaAirVGetAttr(attrs, "ret-guard");
  if ((a === null)) {
    return null;
  } else {
    const k = tail(a);
    if (al_equal(k, "any")) {
      return 0n;
    } else if (al_equal(k, "fix")) {
      return 1n;
    } else if (al_equal(k, "f64")) {
      return 2n;
    } else if ((al_equal(k, "string") || al_equal(k, "str"))) {
      return 3n;
    } else if ((al_equal(k, "symbol") || al_equal(k, "sym"))) {
      return 4n;
    } else if (al_equal(k, "pair")) {
      return 5n;
    } else if (al_equal(k, "list")) {
      return 6n;
    } else if (al_equal(k, "vec")) {
      return 7n;
    } else if (al_equal(k, "map")) {
      return 8n;
    } else if ((al_equal(k, "closure") || al_equal(k, "clo") || al_equal(k, "fn"))) {
      return 9n;
    } else if (al_equal(k, "slice")) {
      return 10n;
    } else if (al_equal(k, "pid")) {
      return 11n;
    } else if (al_equal(k, "i64-vec")) {
      return 12n;
    } else if (al_equal(k, "f64-vec")) {
      return 13n;
    } else if (al_equal(k, "f32-vec")) {
      return 14n;
    } else if (al_equal(k, "i32-vec")) {
      return 15n;
    } else if (al_equal(k, "u8-vec")) {
      return 16n;
    } else if (al_equal(k, "number")) {
      return 17n;
    } else if (al_equal(k, "bigint")) {
      return 18n;
    } else if (al_equal(k, "future")) {
      return 19n;
    } else if (al_equal(k, "raw-f64-struct")) {
      return 20n;
    } else if (al_equal(k, "raw-i64-struct")) {
      return 21n;
    } else {
      return null;
    }
  }
}

/**
 * Lower tailcall.clo: inline tag-4/arity check + true tail jump (or rt_tail_guard) for matching closures,
 * falling back to GC-staged rt_call_clo + MV-forwarding or ret-guard epilogue for variadic or mismatched calls.
 */
function xaBeX64EmitTailcallClo(args, attrs, airFn, ctx, st) {
  const opClo = head(args);
  const cargs = tail(args);
  const argc = xaListLen(cargs);
  const fr = al_at(ctx, 4n);
  const locMap = al_at(ctx, 2n);
  const vmap = al_at(ctx, 3n);
  const dataMap = al_at(ctx, 1n);
  const valtbl = xaAirFnValtbl(airFn);
  const tg = xaBeX64RetguardCode(attrs);
  const lslowR = xaBeX64NewLbl(".Ltcslw_", st);
  const lslow = head(lslowR);
  const st0 = tail(lslowR);
  const st1 = (() => {
    const __th_1 = st0;
    const __th_2 = xaBeX64LoadOpGpr(opClo, 11n, locMap, vmap, fr, null, dataMap, __th_1);
    const __th_3 = xaBeX64Emit([31n, 11n, 7n], __th_2);
    const __th_4 = xaBeX64Emit([10n, 11n, 4n], __th_3);
    const __th_5 = xaBeX64Emit([5n, "ne", lslow], __th_4);
    const __th_6 = xaBeX64LoadOpGpr(opClo, 11n, locMap, vmap, fr, null, dataMap, __th_5);
    const __th_7 = xaBeX64Emit([2n, 11n, 11n, 12n], __th_6);
    const __th_8 = xaBeX64Emit([10n, 11n, argc], __th_7);
    return xaBeX64Emit([5n, "ne", lslow], __th_8);
  })();
  const cloPair = (
    al_eq(xaAirVOpTag(opClo), sym("var"))
      ? [cons("r10", locMap.get(vmap.get(xaAirVOpArg1(opClo))))]
      : null
  );
  const st2 = xaBeX64EmitFixedArgsSetup(cargs, cloPair, valtbl, locMap, vmap, fr, dataMap, st1);
  const st3 = (
    al_eq(xaAirVOpTag(opClo), sym("var"))
      ? st2
      : xaBeX64LoadOpGpr(opClo, 10n, locMap, vmap, fr, null, dataMap, st2)
  );
  const st4a = (() => {
    const __th_1 = st3;
    const __th_2 = xaBeX64EmitProfExit(fr, __th_1);
    const __th_3 = xaBeX64EmitEpilogue(fr, __th_2);
    return xaBeX64Emit([2n, 11n, 10n, 4n], __th_3);
  })();
  const st4 = (
    (tg === null)
      ? xaBeX64Emit([60n, 11n], st4a)
      : (() => {
        const __th_1 = st4a;
        const __th_2 = xaBeX64Emit([4n, 0n, tg], __th_1);
        return xaBeX64Emit([7n, "rt_tail_guard"], __th_2);
      })()
  );
  const st5 = (() => {
    const __th_1 = st4;
    const __th_2 = xaBeX64Emit([0n, lslow], __th_1);
    const __th_3 = xaBeX64StageArgvLoop(cargs, 0n, argc, fr, locMap, vmap, dataMap, __th_2);
    const __th_4 = xaBeX64LoadOpGpr(opClo, 7n, locMap, vmap, fr, null, dataMap, __th_3);
    const __th_5 = xaBeX64Emit([4n, 6n, argc], __th_4);
    const __th_6 = xaBeX64Emit(((argc === 0n) ? [4n, 2n, 0n] : [14n, 2n, 5n, xaBeX64StageArgvOff(fr, argc)]), __th_5);
    const __th_7 = xaBeX64Emit([4n, 11n, 0n], __th_6);
    const __th_8 = xaBeX64Emit([71n, 224n, 11n], __th_7);
    const __th_9 = xaBeX64Emit([9n, "rt_call_clo"], __th_8);
    return xaBeX64ScrubStageSlots(argc, fr, __th_9);
  })();
  if ((tg === null)) {
    return xaBeX64EmitMvFwdEpilogue(fr, st5);
  } else {
    const __th_1 = st5;
    const __th_2 = xaBeX64Emit([4n, 11n, tg], __th_1);
    const __th_3 = xaBeX64Emit([9n, "rt_tail_guard_chk"], __th_2);
    const __th_4 = xaBeX64EmitProfExit(fr, __th_3);
    const __th_5 = xaBeX64EmitEpilogue(fr, __th_4);
    return xaBeX64Emit([21n], __th_5);
  }
}

/** Lower a sparse `switch` terminator as a linear chain of compare-and-branch arm checks. */
function xaBeX64EmitSwitchArms(srcBid, opScrut, scrutValP, arms, defBref, nextBid, airFn, ctx, st) {
  if ((arms === null)) {
    return xaBeX64EmitJumpToBref(srcBid, defBref, nextBid, airFn, ctx, st);
  } else {
    const arm = head(arms);
    const key = xaAirVOpArg1(arm);
    const bref = xaAirVOpArg2(arm);
    const bname = xaAirVOpArg1(bref);
    const dstBid = (al_at(ctx, 7n)).get(bname);
    const dstLbl = (al_at(ctx, 6n)).get(dstBid);
    const fr = al_at(ctx, 4n);
    const locMap = al_at(ctx, 2n);
    const vmap = al_at(ctx, 3n);
    const dataMap = al_at(ctx, 1n);
    const keyOp = (stringp(key) ? [sym("imm-sym"), key] : (al_truthy(scrutValP) ? [sym("imm-i"), key] : [sym("imm-i"), key]));
    const sg = (
      al_eq(xaAirVOpTag(opScrut), sym("var"))
        ? xaBeX64OpGprId(xaBeX64VregLoc(xaAirVOpArg1(opScrut), locMap, vmap, fr))
        : -1n
    );
    const movs = xaBeX64BrefEdgeMovs(bref, airFn, ctx);
    const hasEc = al_or(xaBeX64EdgeHasConstP(xaAirVOpArg2(bref)), () => pairp(movs));
    const stCmp = (((sg >= 0n) &&
      numberp(key) &&
      al_truthy((() => {
        const kval = (al_truthy(scrutValP) ? (al_truthy(xaBeX64FixnumFits(key)) ? (key * 8n) : null) : key);
        return ((!(kval === null)) ? xaBeX64I32Fits(kval) : null);
      })())) ? (() => {
      const kval = (al_truthy(scrutValP) ? (key * 8n) : key);
      return xaBeX64Emit([10n, sg, kval], st);
    })() : ((sg >= 0n) ? (() => {
      const __th_1 = st;
      const __th_2 = xaBeX64LoadConstReg(keyOp, 11n, scrutValP, dataMap, __th_1);
      return xaBeX64Emit([22n, sg, 11n], __th_2);
    })() : (() => {
      const t0 = xaBeX64PickGprTemp(null);
      const tmp0 = xaBeX64FrTmp0(fr);
      const __th_1 = st;
      const __th_2 = xaBeX64Emit([3n, 5n, tmp0, t0], __th_1);
      const __th_3 = xaBeX64LoadOpGpr(opScrut, t0, locMap, vmap, fr, null, dataMap, __th_2);
      const __th_4 = xaBeX64LoadConstReg(keyOp, 11n, scrutValP, dataMap, __th_3);
      const __th_5 = xaBeX64Emit([22n, t0, 11n], __th_4);
      return xaBeX64Emit([2n, t0, 5n, tmp0], __th_5);
    })()));
    if ((!al_truthy(hasEc))) {
      return xaBeX64EmitSwitchArms(srcBid, opScrut, scrutValP, tail(arms), defBref, nextBid, airFn, ctx, xaBeX64Emit([5n, "e", dstLbl], stCmp));
    } else {
      const lnxtR = xaBeX64NewLbl(".Lswn_", stCmp);
      const lnxt = head(lnxtR);
      const st2 = (() => {
        const __th_1 = tail(lnxtR);
        const __th_2 = xaBeX64Emit([5n, "ne", lnxt], __th_1);
        const __th_3 = xaBeX64EmitEdgeCopiesMovs(movs, bref, airFn, ctx, __th_2);
        const __th_4 = xaBeX64Emit([7n, dstLbl], __th_3);
        return xaBeX64Emit([0n, lnxt], __th_4);
      })();
      return xaBeX64EmitSwitchArms(srcBid, opScrut, scrutValP, tail(arms), defBref, nextBid, airFn, ctx, st2);
    }
  }
}

/** Collect target block ids of a switch's arms + default (resolved through bjoin-m) into a set map. */
function xaBeX64JtblCollectArms(arms, bmap, bjoinM, acc) {
  if ((arms === null)) {
    return acc;
  } else {
    const bref0 = xaAirVOpArg2(head(arms));
    const bref = ((bjoinM === null) ? bref0 : xaBeX64ResolveBref(bref0, bjoinM, 6n));
    const bid = bmap.get(xaAirVOpArg1(bref));
    return xaBeX64JtblCollectArms(tail(arms), bmap, bjoinM, (((bid === null) || acc.has(bid)) ? acc : mapPut(acc, bid, true)));
  }
}

/**
 * Scan blocks for jump-table switch terminators and allocate one global `xjta_b_*` label per unique target block
 * (starting with `xjta_` so `alien-ir-verify` resolves it as a jump-table target) with zero trampoline jumps.
 */
function xaBeX64AllocJtblBlkLblsLoop(bids, lblM, cmod) {
  if ((bids === null)) {
    return cons(lblM, cmod);
  } else {
    const bid = head(bids);
    const lp = xaCmodNextId(cmod);
    const cm1 = tail(lp);
    const jbl = xaObjSym("xjta_b_", head(lp), cm1);
    return xaBeX64AllocJtblBlkLblsLoop(tail(bids), mapPut(lblM, bid, jbl), cm1);
  }
}

/** Scan all blocks of `air-fn` for dense switch jump-table target blocks and allocate their global string labels. */
function xaBeX64ScanJtblTargets(blks, i, n, valtbl, bmap, bjoinM, acc) {
  if ((i >= n)) {
    return acc;
  } else {
    const blk = xaAirVBlkAt(blks, i);
    const tm = xaAirBlkTerm(blk);
    if (((!(tm === null)) &&
      al_truthy((() => {
        const top = xaAirTermOp(tm);
        return (al_eq(top, sym("switch")) || al_equal(String(top), "switch"));
      })()))) {
      const jinfo = xaBeX64SwitchJtblInfo(xaAirTermArgs(tm), valtbl);
      if ((jinfo === null)) {
        return xaBeX64ScanJtblTargets(blks, al_wrap((i + 1n)), n, valtbl, bmap, bjoinM, acc);
      } else {
        const acc1 = xaBeX64JtblCollectArms(nth(4n, jinfo), bmap, bjoinM, acc);
        const dbref0 = nth(5n, jinfo);
        const dbref = ((bjoinM === null) ? dbref0 : xaBeX64ResolveBref(dbref0, bjoinM, 6n));
        const dbid = bmap.get(xaAirVOpArg1(dbref));
        const acc2 = (((dbid === null) || acc1.has(dbid)) ? acc1 : mapPut(acc1, dbid, true));
        return xaBeX64ScanJtblTargets(blks, al_wrap((i + 1n)), n, valtbl, bmap, bjoinM, acc2);
      }
    } else {
      return xaBeX64ScanJtblTargets(blks, al_wrap((i + 1n)), n, valtbl, bmap, bjoinM, acc);
    }
  }
}

/** Allocate global `xjta_b_*` entry alias labels for every block targeted by a dense jump-table switch. */
function xaBeX64AllocJtblBlkLbls(airFn, bmap, bjoinM, cmod) {
  const blks = xaAirFnBlocks(airFn);
  const tset = xaBeX64ScanJtblTargets(blks, 0n, xaAirVNblks(blks), xaAirFnValtbl(airFn), bmap, bjoinM, new Map());
  if ((al_len(tset) === 0n)) {
    return cons(null, cmod);
  } else {
    return xaBeX64AllocJtblBlkLblsLoop(mapKeys(tset), new Map(), cmod);
  }
}

/**
 * Assign jump-table targets for each distinct switch key (keeping first arm on duplicates):
 * copy-free arms point straight to the target block's global `xjta_b_*` alias with zero trampoline.
 */
function xaBeX64JtblPrepArms(srcBid, arms, kmap, tramps, airFn, ctx, st) {
  if ((arms === null)) {
    return [kmap, reverse(tramps), st];
  } else {
    const arm = head(arms);
    const key = xaAirVOpArg1(arm);
    const bref0 = xaAirVOpArg2(arm);
    if (kmap.has(key)) {
      return xaBeX64JtblPrepArms(srcBid, tail(arms), kmap, tramps, airFn, ctx, st);
    } else {
      const bjoinM = al_at(ctx, 9n);
      const bref = ((bjoinM === null) ? bref0 : xaBeX64ResolveBref(bref0, bjoinM, 6n));
      const bname = xaAirVOpArg1(bref);
      const dstBid = (al_at(ctx, 7n)).get(bname);
      const dstLbl = (al_at(ctx, 6n)).get(dstBid);
      const jbl = (((al_len(ctx) > 12n) && (!(al_at(ctx, 12n) === null))) ? (al_at(ctx, 12n)).get(dstBid) : null);
      const movs = xaBeX64BrefEdgeMovs(bref, airFn, ctx);
      const hasEc = al_or(xaBeX64EdgeHasConstP(xaAirVOpArg2(bref)), () => pairp(movs));
      if (((!al_truthy(hasEc)) && (!(jbl === null)))) {
        return xaBeX64JtblPrepArms(srcBid, tail(arms), mapPut(kmap, key, jbl), tramps, airFn, ctx, st);
      } else {
        const lp = xaBeX64NewDataLbl("xjta_", st);
        const tlbl = head(lp);
        return xaBeX64JtblPrepArms(srcBid, tail(arms), mapPut(kmap, key, tlbl), cons([tlbl, bref, dstLbl], tramps), airFn, ctx, tail(lp));
      }
    }
  }
}

/** Emit contiguous 8-byte label relocation entries in .data for a dense switch jump table. */
function xaBeX64EmitJtblData(cur, lim, kmap, defTarget, cm) {
  if ((cur >= lim)) {
    return cm;
  } else {
    const hit = kmap.get(cur);
    return xaBeX64EmitJtblData((cur + 1n), lim, kmap, defTarget, xaCmodEmitData([47n, ((hit === null) ? defTarget : hit)], cm));
  }
}

/** Emit per-arm jump-table landing pads that execute SSA edge copies before jumping to the target block. */
function xaBeX64EmitJtblTramps(srcBid, tramps, airFn, ctx, st) {
  if ((tramps === null)) {
    return st;
  } else {
    const tr = head(tramps);
    const tlbl = nth(0n, tr);
    const bref = nth(1n, tr);
    const dstLbl = nth(2n, tr);
    const st1 = (() => {
      const __th_1 = st;
      const __th_2 = xaBeX64Emit([0n, tlbl], __th_1);
      const __th_3 = xaBeX64EmitEdgeCopies(srcBid, bref, airFn, ctx, __th_2);
      return xaBeX64Emit([7n, dstLbl], __th_3);
    })();
    return xaBeX64EmitJtblTramps(srcBid, tail(tramps), airFn, ctx, st1);
  }
}

/**
 * Lower a dense integer `switch` into an O(1) bounds-checked jump table (handling fixnum tag check/untag
 * for val scrutinees, indirect `jmp r11`, direct copy-free targets, and safe temp restoration).
 */
function xaBeX64EmitSwitchJtbl(srcBid, info, nextBid, airFn, ctx, st) {
  const opScrut = nth(0n, info);
  const scrutValP = nth(1n, info);
  const mn = nth(2n, info);
  const span = nth(3n, info);
  const arms = nth(4n, info);
  const defBref0 = nth(5n, info);
  const bjoinM = al_at(ctx, 9n);
  const defBref = ((bjoinM === null) ? defBref0 : xaBeX64ResolveBref(defBref0, bjoinM, 6n));
  const fr = al_at(ctx, 4n);
  const locMap = al_at(ctx, 2n);
  const vmap = al_at(ctx, 3n);
  const dataMap = al_at(ctx, 1n);
  const bmap = al_at(ctx, 7n);
  const blkLblMap = al_at(ctx, 6n);
  const defBid = bmap.get(xaAirVOpArg1(defBref));
  const defLbl = blkLblMap.get(defBid);
  const defJbl = (((al_len(ctx) > 12n) && (!(al_at(ctx, 12n) === null))) ? (al_at(ctx, 12n)).get(defBid) : null);
  const defHasEc = xaBeX64BrefHasCopiesP(defBref, airFn, ctx);
  const directDefP = (al_bool((!al_truthy(defHasEc))) && al_bool((!(defJbl === null))));
  const sg = (
    al_eq(xaAirVOpTag(opScrut), sym("var"))
      ? xaBeX64OpGprId(xaBeX64VregLoc(xaAirVOpArg1(opScrut), locMap, vmap, fr))
      : -1n
  );
  const directRegP = (
    al_bool((mn === 0n)) &&
    (
      al_bool((!al_truthy(scrutValP))) &&
      (al_bool((sg >= 0n)) && (al_bool((!(sg === 11n))) && al_bool((!((sg & 7n) === 4n)))))
    )
  );
  const dlR = (al_truthy(directRegP) ? cons(null, st) : xaBeX64NewLbl(".Lswdr_", st));
  const defEntry = head(dlR);
  const dtR = (al_truthy(directDefP) ? cons(defJbl, tail(dlR)) : xaBeX64NewDataLbl("xjtd_", tail(dlR)));
  const defTarget = head(dtR);
  const pr = xaBeX64JtblPrepArms(srcBid, arms, new Map(), null, airFn, ctx, tail(dtR));
  const kmap = nth(0n, pr);
  const tramps = nth(1n, pr);
  const st1 = nth(2n, pr);
  const jlp = xaBeX64NewDataLbl("xjtbl_", st1);
  const jtblLbl = head(jlp);
  const st2 = tail(jlp);
  const cm1 = (() => {
    const __th_1 = nth(2n, st2);
    const __th_2 = xaCmodEmitData([50n], __th_1);
    const __th_3 = xaCmodEmitData([0n, jtblLbl], __th_2);
    return xaBeX64EmitJtblData(mn, (mn + span), kmap, defTarget, __th_3);
  })();
  const st3 = [nth(0n, st2), nth(1n, st2), cm1];
  if (al_truthy(directRegP)) {
    const st4 = (
      al_truthy(xaBeX64SwitchMaskedP(airFn, srcBid, xaAirVOpArg1(opScrut), span))
        ? st3
        : (() => {
          const __th_1 = st3;
          const __th_2 = xaBeX64Emit([10n, sg, span], __th_1);
          return xaBeX64Emit([5n, "ae", (al_truthy(directDefP) ? defLbl : defTarget)], __th_2);
        })()
    );
    const st5 = (() => {
      const __th_1 = st4;
      const __th_2 = xaBeX64Emit([15n, 11n, jtblLbl], __th_1);
      const __th_3 = xaBeX64Emit([44n, 11n, 11n, sg], __th_2);
      const __th_4 = xaBeX64Emit([60n, 11n], __th_3);
      return xaBeX64EmitJtblTramps(srcBid, tramps, airFn, ctx, __th_4);
    })();
    if (al_truthy(directDefP)) {
      return st5;
    } else {
      const __th_1 = st5;
      const __th_2 = xaBeX64Emit([0n, defTarget], __th_1);
      return xaBeX64EmitJumpToBref(srcBid, defBref, nextBid, airFn, ctx, __th_2);
    }
  } else {
    return xaBeX64EmitSwitchJtblTmp(srcBid, opScrut, scrutValP, mn, span, defBref, defEntry, defTarget, directDefP, jtblLbl, tramps, nextBid, airFn, ctx, st3);
  }
}

/**
 * General jump-table dispatch: loads the scrutinee into a saved temp, untags/rebases it, bounds-checks against the
 * span and restores the temp on both the table and default paths.
 */
function xaBeX64EmitSwitchJtblTmp(srcBid, opScrut, scrutValP, mn, span, defBref, defEntry, defTarget, directDefP, jtblLbl, tramps, nextBid, airFn, ctx, st3) {
  const fr = al_at(ctx, 4n);
  const locMap = al_at(ctx, 2n);
  const vmap = al_at(ctx, 3n);
  const dataMap = al_at(ctx, 1n);
  const t0 = xaBeX64PickGprTemp(null);
  const tmp0 = xaBeX64FrTmp0(fr);
  const st4 = (() => {
    const __th_1 = st3;
    const __th_2 = xaBeX64Emit([3n, 5n, tmp0, t0], __th_1);
    return xaBeX64LoadOpGpr(opScrut, t0, locMap, vmap, fr, null, dataMap, __th_2);
  })();
  const st5 = (
    al_truthy(scrutValP)
      ? (() => {
        const __th_1 = st4;
        const __th_2 = xaBeX64Emit([13n, t0, 7n], __th_1);
        const __th_3 = xaBeX64Emit([5n, "ne", defEntry], __th_2);
        return xaBeX64Emit([36n, t0, 3n], __th_3);
      })()
      : st4
  );
  const st6 = ((mn === 0n) ? st5 : (al_truthy(xaBeX64I32Fits(mn)) ? xaBeX64Emit([12n, t0, mn], st5) : (() => {
    const __th_1 = st5;
    const __th_2 = xaBeX64Emit([4n, 11n, mn], __th_1);
    return xaBeX64Emit([24n, t0, 11n], __th_2);
  })()));
  const st7 = (() => {
    const __th_1 = st6;
    const __th_2 = xaBeX64Emit([10n, t0, span], __th_1);
    const __th_3 = xaBeX64Emit([5n, "ae", defEntry], __th_2);
    const __th_4 = xaBeX64Emit([15n, 11n, jtblLbl], __th_3);
    const __th_5 = xaBeX64Emit([44n, 11n, 11n, t0], __th_4);
    const __th_6 = xaBeX64Emit([2n, t0, 5n, tmp0], __th_5);
    const __th_7 = xaBeX64Emit([60n, 11n], __th_6);
    const __th_8 = xaBeX64EmitJtblTramps(srcBid, tramps, airFn, ctx, __th_7);
    const __th_9 = xaBeX64Emit([0n, defEntry], __th_8);
    return xaBeX64Emit([2n, t0, 5n, tmp0], __th_9);
  })();
  const st8 = (al_truthy(directDefP) ? st7 : xaBeX64Emit([0n, defTarget], st7));
  return xaBeX64EmitJumpToBref(srcBid, defBref, nextBid, airFn, ctx, st8);
}

/**
 * True when switch scrutinee `nm` is defined in block `bid` by `l.and` with a constant mask in [0, span), so the
 * table index is always in range and its bounds check is redundant.
 */
function xaBeX64SwitchMaskedP(airFn, bid, nm, span) {
  const insts = xaAirBlkInsts(xaAirVBlkAt(xaAirFnBlocks(airFn), bid));
  return xaBeX64SwitchMaskedLoop(insts, al_wrap((xaAirVNinsts(insts) - 1n)), nm, span);
}

/**
 * Scans a block backwards for the definition of `nm` (see xa-be-x64-switch-masked-p). Narrow results are kept
 * sign-extended in their 64-bit register, so the mask must also clear the type's sign bit (i8 needs a mask below
 * 128; i16/i32/i64 are covered by span <= 256); other result types never qualify.
 */
function xaBeX64SwitchMaskedLoop(insts, i, nm, span) {
  if ((i < 0n)) {
    return null;
  } else {
    const ins = xaAirVInstAt(insts, i);
    const dsts = xaAirInstDsts(ins);
    if ((pairp(dsts) && al_equal(xaAirVDstName(head(dsts)), nm))) {
      const args = xaAirInstArgs(ins);
      const a1 = ((pairp(args) && pairp(tail(args))) ? nth(1n, args) : null);
      const m = ((pairp(a1) && al_eq(xaAirVOpTag(a1), sym("imm-i"))) ? xaAirVOpArg1(a1) : null);
      const dty = String(xaAirVDstType(head(dsts)));
      const lim = ((al_equal(dty, "i64") || al_equal(dty, "i32") || al_equal(dty, "i16")) ? span : (al_equal(dty, "i8") ? ((span < 128n) ? span : 128n) : 0n));
      return (
        al_equal(String(xaAirInstOp(ins)), "l.and") &&
        (numberp(m) && (al_bool((m >= 0n)) && al_bool((m < lim))))
      );
    } else {
      return xaBeX64SwitchMaskedLoop(insts, al_wrap((i - 1n)), nm, span);
    }
  }
}

/** Return the logical inverse of an x86-64 condition code (e.g. "e" <-> "ne", "l" <-> "ge"). */
function xaBeX64InvertCc(cc) {
  if (al_equal(cc, "e")) {
    return "ne";
  } else if (al_equal(cc, "ne")) {
    return "e";
  } else if (al_equal(cc, "l")) {
    return "ge";
  } else if (al_equal(cc, "ge")) {
    return "l";
  } else if (al_equal(cc, "le")) {
    return "g";
  } else if (al_equal(cc, "g")) {
    return "le";
  } else if (al_equal(cc, "b")) {
    return "ae";
  } else if (al_equal(cc, "ae")) {
    return "b";
  } else if (al_equal(cc, "be")) {
    return "a";
  } else if (al_equal(cc, "a")) {
    return "be";
  } else if (al_equal(cc, "o")) {
    return "no";
  } else if (al_equal(cc, "no")) {
    return "o";
  } else if (al_equal(cc, "s")) {
    return "ns";
  } else if (al_equal(cc, "ns")) {
    return "s";
  } else {
    throw new Error(("x64: cannot invert condition code " + String(cc)));
  }
}

/** Emit a cold out-of-line edge-copy stub into `cold-acc` and return the updated codegen state. */
function xaBeX64EmitColdEdgeStub(lbl, movs, bref, tgtLbl, airFn, ctx, st) {
  const sc0 = [cons([0n, lbl], nth(1n, st)), nth(0n, st), nth(2n, st)];
  const sc1 = xaBeX64EmitEdgeCopiesMovs(movs, bref, airFn, ctx, sc0);
  const sc2 = xaBeX64Emit([7n, tgtLbl], sc1);
  return [nth(1n, sc2), nth(0n, sc2), nth(2n, sc2)];
}

/**
 * Emit a conditional branch from live RFLAGS with fallthrough optimization and out-of-line cold edge-copy stubs
 * whenever the copy-free arm falls straight through to `next-bid`.
 */
function xaBeX64EmitCcBr(cc, bid, tbref0, fbref0, nextBid, airFn, ctx, st) {
  const blkLblMap = al_at(ctx, 6n);
  const bmap = al_at(ctx, 7n);
  const bjoinM = al_at(ctx, 9n);
  const tbref = ((bjoinM === null) ? tbref0 : xaBeX64ResolveBref(tbref0, bjoinM, 6n));
  const fbref = ((bjoinM === null) ? fbref0 : xaBeX64ResolveBref(fbref0, bjoinM, 6n));
  const tbid = bmap.get(xaAirVOpArg1(tbref));
  const fbid = bmap.get(xaAirVOpArg1(fbref));
  const tlbl = blkLblMap.get(tbid);
  const flbl = blkLblMap.get(fbid);
  const tmovs = xaBeX64BrefEdgeMovs(tbref, airFn, ctx);
  const fmovs = xaBeX64BrefEdgeMovs(fbref, airFn, ctx);
  const tecP = al_or(xaBeX64EdgeHasConstP(xaAirVOpArg2(tbref)), () => pairp(tmovs));
  const fecP = al_or(xaBeX64EdgeHasConstP(xaAirVOpArg2(fbref)), () => pairp(fmovs));
  const invCc = xaBeX64InvertCc(cc);
  if (((!al_truthy(tecP)) && (!al_truthy(fecP)))) {
    if (((!(nextBid === null)) && (fbid === nextBid))) {
      return xaBeX64Emit([5n, cc, tlbl], st);
    } else if (((!(nextBid === null)) && (tbid === nextBid))) {
      return xaBeX64Emit([5n, invCc, flbl], st);
    } else {
      const __th_1 = st;
      const __th_2 = xaBeX64Emit([5n, cc, tlbl], __th_1);
      return xaBeX64Emit([7n, flbl], __th_2);
    }
  } else if ((al_truthy(tecP) && (!al_truthy(fecP)))) {
    if (((!(nextBid === null)) && (fbid === nextBid) && (!(tbid === fbid)))) {
      const ltR = xaBeX64NewLbl(".Lbte_", st);
      const lt = head(ltR);
      const st1 = xaBeX64Emit([5n, cc, lt], tail(ltR));
      return xaBeX64EmitColdEdgeStub(lt, tmovs, tbref, tlbl, airFn, ctx, st1);
    } else {
      const st1 = (() => {
        const __th_1 = st;
        const __th_2 = xaBeX64Emit([5n, invCc, flbl], __th_1);
        return xaBeX64EmitEdgeCopiesMovs(tmovs, tbref, airFn, ctx, __th_2);
      })();
      if (((!(nextBid === null)) && (tbid === nextBid))) {
        return st1;
      } else {
        return xaBeX64Emit([7n, tlbl], st1);
      }
    }
  } else if (((!al_truthy(tecP)) && al_truthy(fecP))) {
    if (((!(nextBid === null)) && (tbid === nextBid) && (!(tbid === fbid)))) {
      const lfR = xaBeX64NewLbl(".Lbfe_", st);
      const lf = head(lfR);
      const st1 = xaBeX64Emit([5n, invCc, lf], tail(lfR));
      return xaBeX64EmitColdEdgeStub(lf, fmovs, fbref, flbl, airFn, ctx, st1);
    } else {
      const st1 = (() => {
        const __th_1 = st;
        const __th_2 = xaBeX64Emit([5n, cc, tlbl], __th_1);
        return xaBeX64EmitEdgeCopiesMovs(fmovs, fbref, airFn, ctx, __th_2);
      })();
      if (((!(nextBid === null)) && (fbid === nextBid))) {
        return st1;
      } else {
        return xaBeX64Emit([7n, flbl], st1);
      }
    }
  } else {
    const lfR = xaBeX64NewLbl(".Lbrf_", st);
    const lf = head(lfR);
    const st1 = (() => {
      const __th_1 = tail(lfR);
      const __th_2 = xaBeX64Emit([5n, invCc, lf], __th_1);
      const __th_3 = xaBeX64EmitEdgeCopiesMovs(tmovs, tbref, airFn, ctx, __th_2);
      const __th_4 = xaBeX64Emit([7n, tlbl], __th_3);
      const __th_5 = xaBeX64Emit([0n, lf], __th_4);
      return xaBeX64EmitEdgeCopiesMovs(fmovs, fbref, airFn, ctx, __th_5);
    })();
    if (((!(nextBid === null)) && (fbid === nextBid))) {
      return st1;
    } else {
      return xaBeX64Emit([7n, flbl], st1);
    }
  }
}

/** Emit the 2-branch RFLAGS sequence required for compound IEEE-754 predicates (oeq, une, ord, uno) after ucomisd. */
function xaBeX64EmitFcmp2Br(pred, bid, tbref0, fbref0, nextBid, airFn, ctx, st) {
  const blkLblMap = al_at(ctx, 6n);
  const bmap = al_at(ctx, 7n);
  const bjoinM = al_at(ctx, 9n);
  const tbref = ((bjoinM === null) ? tbref0 : xaBeX64ResolveBref(tbref0, bjoinM, 6n));
  const fbref = ((bjoinM === null) ? fbref0 : xaBeX64ResolveBref(fbref0, bjoinM, 6n));
  const tbid = bmap.get(xaAirVOpArg1(tbref));
  const fbid = bmap.get(xaAirVOpArg1(fbref));
  const tlbl = blkLblMap.get(tbid);
  const flbl = blkLblMap.get(fbid);
  const tmovs = xaBeX64BrefEdgeMovs(tbref, airFn, ctx);
  const fmovs = xaBeX64BrefEdgeMovs(fbref, airFn, ctx);
  const tecP = al_or(xaBeX64EdgeHasConstP(xaAirVOpArg2(tbref)), () => pairp(tmovs));
  const fecP = al_or(xaBeX64EdgeHasConstP(xaAirVOpArg2(fbref)), () => pairp(fmovs));
  const trR = (al_truthy(tecP) ? xaBeX64NewLbl(".Lft_", st) : cons(tlbl, st));
  const tEdge = head(trR);
  const frR = (al_truthy(fecP) ? xaBeX64NewLbl(".Lff_", tail(trR)) : cons(flbl, tail(trR)));
  const fEdge = head(frR);
  const s0 = tail(frR);
  const s1 = ((al_equal(pred, "oeq") || al_equal(pred, "eq")) ? (() => {
    const __th_1 = s0;
    const __th_2 = xaBeX64Emit([5n, "b", fEdge], __th_1);
    const __th_3 = xaBeX64Emit([5n, "e", tEdge], __th_2);
    return xaBeX64Emit([7n, fEdge], __th_3);
  })() : ((al_equal(pred, "une") || al_equal(pred, "ne")) ? (() => {
    const __th_1 = s0;
    const __th_2 = xaBeX64Emit([5n, "ne", tEdge], __th_1);
    const __th_3 = xaBeX64Emit([5n, "b", tEdge], __th_2);
    return xaBeX64Emit([7n, fEdge], __th_3);
  })() : (al_equal(pred, "ord") ? (() => {
    const __th_1 = s0;
    const __th_2 = xaBeX64Emit([5n, "ne", tEdge], __th_1);
    const __th_3 = xaBeX64Emit([5n, "ae", tEdge], __th_2);
    return xaBeX64Emit([7n, fEdge], __th_3);
  })() : (() => {
    const __th_1 = s0;
    const __th_2 = xaBeX64Emit([5n, "ne", fEdge], __th_1);
    const __th_3 = xaBeX64Emit([5n, "b", tEdge], __th_2);
    return xaBeX64Emit([7n, fEdge], __th_3);
  })())));
  const s2 = (
    al_truthy(tecP)
      ? (() => {
        const st1 = (() => {
          const __th_1 = s1;
          const __th_2 = xaBeX64Emit([0n, tEdge], __th_1);
          return xaBeX64EmitEdgeCopiesMovs(tmovs, tbref, airFn, ctx, __th_2);
        })();
        if (((!(nextBid === null)) && (tbid === nextBid) && (!al_truthy(fecP)))) {
          return st1;
        } else {
          return xaBeX64Emit([7n, tlbl], st1);
        }
      })()
      : s1
  );
  if (al_truthy(fecP)) {
    const st2 = (() => {
      const __th_1 = s2;
      const __th_2 = xaBeX64Emit([0n, fEdge], __th_1);
      return xaBeX64EmitEdgeCopiesMovs(fmovs, fbref, airFn, ctx, __th_2);
    })();
    if (((!(nextBid === null)) && (fbid === nextBid))) {
      return st2;
    } else {
      return xaBeX64Emit([7n, flbl], st2);
    }
  } else {
    return s2;
  }
}

/** Tail-recursive flat counter for vreg uses inside a `blk-ref` or `sw-arm` argument list (zero worklist consing). */
function xaBeX64CountBargs(ops, m) {
  if ((ops === null)) {
    return m;
  } else {
    const op = head(ops);
    if (al_eq(xaAirVOpTag(op), sym("var"))) {
      const vn = xaAirVOpArg1(op);
      const c = m.get(vn);
      return xaBeX64CountBargs(tail(ops), mapPut(m, vn, ((c === null) ? 1n : al_wrap((c + 1n)))));
    } else {
      return xaBeX64CountBargs(tail(ops), m);
    }
  }
}

/** Direct 100%-tail-recursive traversal counting vreg occurrences across operands, block refs, and switch arms. */
function xaBeX64CountOpsWl(wl, m) {
  if ((wl === null)) {
    return m;
  } else {
    const op = head(wl);
    const rest = tail(wl);
    const tag = xaAirVOpTag(op);
    if (al_eq(tag, sym("var"))) {
      const vn = xaAirVOpArg1(op);
      const c = m.get(vn);
      return xaBeX64CountOpsWl(rest, mapPut(m, vn, ((c === null) ? 1n : al_wrap((c + 1n)))));
    } else if (al_eq(tag, sym("blk-ref"))) {
      const bargs = xaAirVOpArg2(op);
      return xaBeX64CountOpsWl(rest, ((bargs === null) ? m : xaBeX64CountBargs(bargs, m)));
    } else if (al_eq(tag, sym("sw-arm"))) {
      const bargs = xaAirVOpArg2(xaAirVOpArg2(op));
      return xaBeX64CountOpsWl(rest, ((bargs === null) ? m : xaBeX64CountBargs(bargs, m)));
    } else {
      return xaBeX64CountOpsWl(rest, m);
    }
  }
}

/** Accumulate vreg use counts across all instructions in a block. */
function xaBeX64CountInstsUses(insts, i, n, m) {
  if ((i >= n)) {
    return m;
  } else {
    const ins = xaAirVInstAt(insts, i);
    return xaBeX64CountInstsUses(insts, al_wrap((i + 1n)), n, xaBeX64CountOpsWl(xaAirInstArgs(ins), m));
  }
}

/** Compute per-vreg use counts across a whole function to identify single-use compare/ovf flags for branch fusion. */
function xaBeX64CountFnUsesBlks(blks, i, n, m) {
  if ((i >= n)) {
    return m;
  } else {
    const blk = xaAirVBlkAt(blks, i);
    const insts = xaAirBlkInsts(blk);
    const m1 = xaBeX64CountInstsUses(insts, 0n, xaAirVNinsts(insts), m);
    const tm = xaAirBlkTerm(blk);
    const m2 = ((tm === null) ? m1 : xaBeX64CountOpsWl(xaAirTermArgs(tm), m1));
    return xaBeX64CountFnUsesBlks(blks, al_wrap((i + 1n)), n, m2);
  }
}

/** Count occurrences of variable `cname` in a block-reference argument list. */
function xaBeX64BrefVarCountLoop(cname, ops, acc) {
  if ((ops === null)) {
    return acc;
  } else {
    const op = head(ops);
    return xaBeX64BrefVarCountLoop(cname, tail(ops), (
      (al_eq(xaAirVOpTag(op), sym("var")) && al_equal(xaAirVOpArg1(op), cname))
        ? al_wrap((acc + 1n))
        : acc
    ));
  }
}

/** Check that substituting an integer constant for `cname` in edge arguments never feeds a `val`-typed block parameter. */
function xaBeX64BrefSubstSafeLoop(cname, bparams, ops) {
  if (((bparams === null) || (ops === null))) {
    return true;
  } else if ((al_eq(xaAirVOpTag(head(ops)), sym("var")) &&
    al_equal(xaAirVOpArg1(head(ops)), cname) &&
    al_truthy(xaAirVTypeIsP(xaAirVParamType(head(bparams)), "val")))) {
    return null;
  } else {
    return xaBeX64BrefSubstSafeLoop(cname, tail(bparams), tail(ops));
  }
}

/** Check whether replacing condition variable `cname` with a boolean immediate in `bref` is type-safe for its target block. */
function xaBeX64BrefSubstSafeP(cname, bref, airFn, bmap) {
  const bname = xaAirVOpArg1(bref);
  const bargs = xaAirVOpArg2(bref);
  if ((bargs === null)) {
    return true;
  } else {
    const dstBid = bmap.get(bname);
    const dblk = xaAirVBlkAt(xaAirFnBlocks(airFn), dstBid);
    return xaBeX64BrefSubstSafeLoop(cname, xaAirBlkParams(dblk), bargs);
  }
}

/** Replace every variable reference to `cname` in an edge argument list with `(imm-i imm-val)`. */
function xaBeX64BrefSubstArgs(cname, immVal, ops, acc) {
  if ((ops === null)) {
    return reverse(acc);
  } else {
    const op = head(ops);
    return xaBeX64BrefSubstArgs(cname, immVal, tail(ops), cons(
      (
        (al_eq(xaAirVOpTag(op), sym("var")) && al_equal(xaAirVOpArg1(op), cname))
          ? [sym("imm-i"), immVal]
          : op
      ),
      acc
    ));
  }
}

/** Substitute known branch condition value `imm-val` for `cname` inside a block reference's arguments. */
function xaBeX64BrefSubst(cname, immVal, bref) {
  const bargs = xaAirVOpArg2(bref);
  if ((bargs === null)) {
    return bref;
  } else {
    return [sym("blk-ref"), xaAirVOpArg1(bref), xaBeX64BrefSubstArgs(cname, immVal, bargs, null)];
  }
}

/** Low-bit mask m = 2^n - 1 (1 <= m <= 127) whose `test` stays the compact imm8 form, as a predicate. */
function xaBeX64LowMaskP(m) {
  switch (m) {
    case 1n:
    case 3n:
    case 7n:
    case 15n:
    case 31n:
    case 63n:
    case 127n:
    {
      return true;
    }
    default:
    {
      return null;
    }
  }
}

/**
 * Recognize a single-use `t = l.and x m` (64-bit, low-bit mask m, x a vreg) compared by `l.eq`/`l.ne` against a
 * nonzero k with k <= m. `(x & m) == k` holds exactly when `((x - k) & m) == 0`, so the tag check lowers to
 * `lea s, [x - k]; test s, m` (one instruction less than `mov`/`and`/`cmp`, and `x` stays intact for copy
 * propagation). Returns `(list 'lea cc x-op k m t-name)` or nil.
 */
function xaBeX64AndTagInfo(prevIns, lastIns, useCntM) {
  const pop0 = xaAirInstOp(prevIns);
  const pop = (stringp(pop0) ? pop0 : String(pop0));
  const largs = (al_equal(pop, "l.and") ? xaAirInstArgs(lastIns) : null);
  const la0 = nth(0n, largs);
  const la1 = nth(1n, largs);
  const tk = ((largs === null) ? null : ((al_eq(xaAirVOpTag(la0), sym("var")) && al_eq(xaAirVOpTag(la1), sym("imm-i"))) ? cons(xaAirVOpArg1(la0), xaAirVOpArg1(la1)) : ((al_eq(xaAirVOpTag(la1), sym("var")) && al_eq(xaAirVOpTag(la0), sym("imm-i"))) ? cons(xaAirVOpArg1(la1), xaAirVOpArg1(la0)) : null)));
  const pdsts = ((tk === null) ? null : xaAirInstDsts(prevIns));
  if (((tk === null) ||
    (!numberp(tail(tk))) ||
    (!(al_equal(useCntM.get(head(tk)), 1n))) ||
    (!(pairp(pdsts) &&
      (tail(pdsts) === null) &&
      al_equal(xaAirVDstName(head(pdsts)), head(tk)) &&
      al_truthy(xaBeX64W64P(String(xaAirVDstType(head(pdsts))))))))) {
    return null;
  } else {
    const k = tail(tk);
    const pargs = xaAirInstArgs(prevIns);
    const p0 = nth(0n, pargs);
    const p1 = nth(1n, pargs);
    const xm = ((al_eq(xaAirVOpTag(p0), sym("var")) && al_eq(xaAirVOpTag(p1), sym("imm-i"))) ? cons(p0, xaAirVOpArg1(p1)) : ((al_eq(xaAirVOpTag(p1), sym("var")) && al_eq(xaAirVOpTag(p0), sym("imm-i"))) ? cons(p1, xaAirVOpArg1(p0)) : null));
    if (((!(xm === null)) &&
      numberp(tail(xm)) &&
      al_truthy(xaBeX64LowMaskP(tail(xm))) &&
      (k >= 1n) &&
      (k <= tail(xm)))) {
      return [
        sym("lea"),
        (al_equal(String(xaAirInstOp(lastIns)), "l.eq") ? "e" : "ne"),
        head(xm),
        k,
        tail(xm),
        head(tk)
      ];
    } else {
      return null;
    }
  }
}

/**
 * Check if (l.and ...) + (l.eq/l.ne t 0) can fuse into a single x86 test + jcc; a compare against a nonzero
 * constant falls back to the `lea`+`test` form of `xa-be-x64-and-tag-info`.
 */
function xaBeX64AndTestInfo(prevIns, lastIns, useCntM, locMap, vmap, fr) {
  const lop0 = xaAirInstOp(lastIns);
  const lop = (stringp(lop0) ? lop0 : String(lop0));
  if ((!(al_equal(lop, "l.eq") || al_equal(lop, "l.ne")))) {
    return null;
  } else {
    const largs = xaAirInstArgs(lastIns);
    const la0 = nth(0n, largs);
    const la1 = nth(1n, largs);
    const tname = ((al_eq(xaAirVOpTag(la0), sym("var")) &&
      al_eq(xaAirVOpTag(la1), sym("imm-i")) &&
      al_equal(xaAirVOpArg1(la1), 0n)) ? xaAirVOpArg1(la0) : ((al_eq(xaAirVOpTag(la1), sym("var")) &&
      al_eq(xaAirVOpTag(la0), sym("imm-i")) &&
      al_equal(xaAirVOpArg1(la0), 0n)) ? xaAirVOpArg1(la1) : null));
    const pop0 = xaAirInstOp(prevIns);
    const pop = (stringp(pop0) ? pop0 : String(pop0));
    if (((tname === null) || (!(al_equal(useCntM.get(tname), 1n))) || (!(al_equal(pop, "l.and"))))) {
      if ((tname === null)) {
        return xaBeX64AndTagInfo(prevIns, lastIns, useCntM);
      } else {
        return null;
      }
    } else {
      const pdsts = xaAirInstDsts(prevIns);
      if ((!(pairp(pdsts) &&
        (tail(pdsts) === null) &&
        al_equal(xaAirVDstName(head(pdsts)), tname) &&
        al_truthy(xaBeX64W64P(String(xaAirVDstType(head(pdsts)))))))) {
        return null;
      } else {
        const pargs = xaAirInstArgs(prevIns);
        const p0 = nth(0n, pargs);
        const p1 = nth(1n, pargs);
        const cc = (al_equal(lop, "l.eq") ? "e" : "ne");
        if ((al_eq(xaAirVOpTag(p1), sym("imm-i")) && al_truthy(xaBeX64I32Fits(xaAirVOpArg1(p1))))) {
          return [sym("imm"), cc, p0, xaAirVOpArg1(p1)];
        } else if ((al_eq(xaAirVOpTag(p0), sym("imm-i")) && al_truthy(xaBeX64I32Fits(xaAirVOpArg1(p0))))) {
          return [sym("imm"), cc, p1, xaAirVOpArg1(p0)];
        } else if ((al_eq(xaAirVOpTag(p1), sym("imm-i")) && al_eq(xaAirVOpTag(p0), sym("var")) && (!(fr === null)))) {
          const g0 = xaBeX64OpGprId(xaBeX64VregLoc(xaAirVOpArg1(p0), locMap, vmap, fr));
          if ((g0 >= 0n)) {
            return [sym("imm64"), cc, g0, xaAirVOpArg1(p1)];
          } else {
            return null;
          }
        } else if ((al_eq(xaAirVOpTag(p0), sym("imm-i")) && al_eq(xaAirVOpTag(p1), sym("var")) && (!(fr === null)))) {
          const g1 = xaBeX64OpGprId(xaBeX64VregLoc(xaAirVOpArg1(p1), locMap, vmap, fr));
          if ((g1 >= 0n)) {
            return [sym("imm64"), cc, g1, xaAirVOpArg1(p0)];
          } else {
            return null;
          }
        } else if ((al_eq(xaAirVOpTag(p0), sym("var")) && al_eq(xaAirVOpTag(p1), sym("var")))) {
          const g0 = xaBeX64OpGprId(xaBeX64VregLoc(xaAirVOpArg1(p0), locMap, vmap, fr));
          const g1 = xaBeX64OpGprId(xaBeX64VregLoc(xaAirVOpArg1(p1), locMap, vmap, fr));
          if (((g0 >= 0n) && (g1 >= 0n))) {
            return [sym("rr"), cc, g0, g1];
          } else {
            return null;
          }
        } else {
          return null;
        }
      }
    }
  }
}

/**
 * Returns 0 (not fusible), 1 (1-insn cmp/fcmp/ovf+br), or 2 (2-insn l.and + l.eq/ne 0 + br)
 * When from-bjoin-p is true, tbref/fbref came from a bool-join block J (not exclusively this block),
 * so edge-arg substitution is disallowed and uc == 1 is required strictly.
 */
function xaBeX64FusibleBrKind(insts, ni, term, useCntM, airFn, ctx, fromBjoinP) {
  if (((ni <= 0n) ||
    (term === null) ||
    al_truthy((() => {
      const top = xaAirTermOp(term);
      return al_bool((!(al_equal((stringp(top) ? top : String(top)), "br"))));
    })()))) {
    return 0n;
  } else {
    const targs = xaAirTermArgs(term);
    if (((targs === null) || (!(al_eq(xaAirVOpTag(head(targs)), sym("var")))))) {
      return 0n;
    } else {
      const cname = xaAirVOpArg1(head(targs));
      const uc = useCntM.get(cname);
      const tbref = nth(1n, targs);
      const fbref = nth(2n, targs);
      const ntUses = (al_truthy(fromBjoinP) ? 0n : xaBeX64BrefVarCountLoop(cname, xaAirVOpArg2(tbref), 0n));
      const nfUses = (al_truthy(fromBjoinP) ? 0n : xaBeX64BrefVarCountLoop(cname, xaAirVOpArg2(fbref), 0n));
      const nEdge = al_wrap((ntUses + nfUses));
      if (((uc === null) || (!(uc === al_wrap((1n + nEdge)))))) {
        return 0n;
      } else if (((nEdge > 0n) &&
        ((!(al_truthy(xaBeX64BrefSubstSafeP(cname, tbref, airFn, al_at(ctx, 7n))))) ||
          (!(al_truthy(xaBeX64BrefSubstSafeP(cname, fbref, airFn, al_at(ctx, 7n)))))))) {
        return 0n;
      } else {
        const lastIns = xaAirVInstAt(insts, al_wrap((ni - 1n)));
        const lop0 = xaAirInstOp(lastIns);
        const lop = (stringp(lop0) ? lop0 : String(lop0));
        const ldsts = xaAirInstDsts(lastIns);
        if ((al_truthy(xaBeX64CmpOpP(lop)) || al_equal(lop, "l.fcmp"))) {
          if ((pairp(ldsts) && (tail(ldsts) === null) && al_equal(xaAirVDstName(head(ldsts)), cname))) {
            if (((ni >= 2n) &&
              (!(xaBeX64AndTestInfo(xaAirVInstAt(insts, al_wrap((ni - 2n))), lastIns, useCntM, al_at(ctx, 2n), al_at(ctx, 3n), al_at(ctx, 4n)) === null)))) {
              return 2n;
            } else {
              return 1n;
            }
          } else {
            return 0n;
          }
        } else if ((al_equal(lop, "l.add.ovf") ||
          al_equal(lop, "l.sub.ovf") ||
          al_equal(lop, "l.mul.ovf") ||
          al_equal(lop, "l.add.c") ||
          al_equal(lop, "l.sub.c"))) {
          if ((pairp(ldsts) && pairp(tail(ldsts)) && al_equal(xaAirVDstName(nth(1n, ldsts)), cname))) {
            return 1n;
          } else {
            return 0n;
          }
        } else if (al_equal(lop, "l.cas")) {
          if ((pairp(ldsts) &&
            pairp(tail(ldsts)) &&
            al_equal(xaAirVDstName(nth(1n, ldsts)), cname) &&
            al_truthy(xaBeX64Cas64P(lastIns)))) {
            return 1n;
          } else {
            return 0n;
          }
        } else {
          return 0n;
        }
      }
    }
  }
}

/** Check if a block's `br` consumes a single-use flag produced by the immediately preceding cmp/fcmp/ovf/cas op. */
function xaBeX64FusibleBrP(insts, ni, term, useCntM) {
  if (((ni <= 0n) ||
    (term === null) ||
    al_truthy((() => {
      const top = xaAirTermOp(term);
      return al_bool((!(al_equal((stringp(top) ? top : String(top)), "br"))));
    })()))) {
    return null;
  } else {
    const targs = xaAirTermArgs(term);
    if (((targs === null) || (!(al_eq(xaAirVOpTag(head(targs)), sym("var")))))) {
      return null;
    } else {
      const cname = xaAirVOpArg1(head(targs));
      const uc = useCntM.get(cname);
      if (((uc === null) || (!(uc === 1n)))) {
        return null;
      } else {
        const lastIns = xaAirVInstAt(insts, al_wrap((ni - 1n)));
        const lop0 = xaAirInstOp(lastIns);
        const lop = (stringp(lop0) ? lop0 : String(lop0));
        const ldsts = xaAirInstDsts(lastIns);
        if ((al_truthy(xaBeX64CmpOpP(lop)) || al_equal(lop, "l.fcmp"))) {
          return (
            pairp(ldsts) &&
            (al_bool((tail(ldsts) === null)) && al_equal(xaAirVDstName(head(ldsts)), cname))
          );
        } else if ((al_equal(lop, "l.add.ovf") ||
          al_equal(lop, "l.sub.ovf") ||
          al_equal(lop, "l.mul.ovf") ||
          al_equal(lop, "l.add.c") ||
          al_equal(lop, "l.sub.c"))) {
          return (pairp(ldsts) && (pairp(tail(ldsts)) && al_equal(xaAirVDstName(nth(1n, ldsts)), cname)));
        } else if (al_equal(lop, "l.cas")) {
          return (
            pairp(ldsts)
              ? (
                pairp(tail(ldsts))
                  ? (al_equal(xaAirVDstName(nth(1n, ldsts)), cname) ? xaBeX64Cas64P(lastIns) : null)
                  : null
              )
              : null
          );
        } else {
          return null;
        }
      }
    }
  }
}

/** Lower a fused `l.and` + `l.eq`/`l.ne 0` + `br` sequence directly into x86-64 `test` and conditional jump. */
function xaBeX64LowerFusedAndBr(bid, prevIns, lastIns, term, nextBid, airFn, ctx, st) {
  const targs = xaAirTermArgs(term);
  const cname = xaAirVOpArg1(head(targs));
  const tbref = xaBeX64BrefSubst(cname, 1n, nth(1n, targs));
  const fbref = xaBeX64BrefSubst(cname, 0n, nth(2n, targs));
  const dataMap = al_at(ctx, 1n);
  const locMap = al_at(ctx, 2n);
  const vmap = al_at(ctx, 3n);
  const fr = al_at(ctx, 4n);
  const tinfo = xaBeX64AndTestInfo(prevIns, lastIns, al_at(ctx, 8n), locMap, vmap, fr);
  const kind = nth(0n, tinfo);
  const cc = nth(1n, tinfo);
  const st1 = (al_eq(kind, sym("lea")) ? (() => {
    const opX = nth(2n, tinfo);
    const k = nth(3n, tinfo);
    const mask = nth(4n, tinfo);
    const sg0 = xaBeX64OpGprId(xaBeX64VregLoc(nth(5n, tinfo), locMap, vmap, fr));
    const sg = (((sg0 >= 0n) && (!(sg0 === 4n)) && (!(sg0 === 5n))) ? sg0 : 11n);
    const xg = xaBeX64OpGprId(xaBeX64VregLoc(xaAirVOpArg1(opX), locMap, vmap, fr));
    if (((xg >= 0n) && (!(xg === 4n)))) {
      const __th_1 = st;
      const __th_2 = xaBeX64Emit([14n, sg, xg, al_wrap((0n - k))], __th_1);
      return xaBeX64Emit([13n, sg, mask], __th_2);
    } else {
      const __th_1 = st;
      const __th_2 = xaBeX64LoadOpGpr(opX, sg, locMap, vmap, fr, null, dataMap, __th_1);
      const __th_3 = xaBeX64Emit([14n, sg, sg, al_wrap((0n - k))], __th_2);
      return xaBeX64Emit([13n, sg, mask], __th_3);
    }
  })() : (al_eq(kind, sym("imm")) ? (() => {
    const opX = nth(2n, tinfo);
    const mask = nth(3n, tinfo);
    const xg = (
      al_eq(xaAirVOpTag(opX), sym("var"))
        ? xaBeX64OpGprId(xaBeX64VregLoc(xaAirVOpArg1(opX), locMap, vmap, fr))
        : -1n
    );
    if ((xg >= 0n)) {
      return xaBeX64Emit([13n, xg, mask], st);
    } else {
      const __th_1 = st;
      const __th_2 = xaBeX64LoadOpGpr(opX, 11n, locMap, vmap, fr, null, dataMap, __th_1);
      return xaBeX64Emit([13n, 11n, mask], __th_2);
    }
  })() : (al_eq(kind, sym("imm64")) ? (() => {
    const __th_1 = st;
    const __th_2 = xaBeX64Emit([4n, 11n, nth(3n, tinfo)], __th_1);
    return xaBeX64Emit([28n, nth(2n, tinfo), 11n], __th_2);
  })() : xaBeX64Emit([28n, nth(2n, tinfo), nth(3n, tinfo)], st))));
  return xaBeX64EmitCcBr(cc, bid, tbref, fbref, nextBid, airFn, ctx, st1);
}

/** Lower a fused compare/fcmp/ovf + `br` pair directly from RFLAGS without materializing a b1 boolean. */
function xaBeX64LowerFusedBr(bid, lastIns, term, nextBid, airFn, ctx, st) {
  const lop0 = xaAirInstOp(lastIns);
  const lop = (stringp(lop0) ? lop0 : String(lop0));
  const largs = xaAirInstArgs(lastIns);
  const ldsts = xaAirInstDsts(lastIns);
  const targs = xaAirTermArgs(term);
  const cname = xaAirVOpArg1(head(targs));
  const tbref = xaBeX64BrefSubst(cname, 1n, nth(1n, targs));
  const fbref = xaBeX64BrefSubst(cname, 0n, nth(2n, targs));
  const dataMap = al_at(ctx, 1n);
  const locMap = al_at(ctx, 2n);
  const vmap = al_at(ctx, 3n);
  const fr = al_at(ctx, 4n);
  const valtbl = xaAirFnValtbl(airFn);
  if (al_truthy(xaBeX64CmpOpP(lop))) {
    const cc0 = xaBeX64CmpOpCc(lop);
    const cres = xaBeX64EmitCmpFlagsCc(cc0, null, nth(0n, largs), nth(1n, largs), locMap, vmap, fr, dataMap, st);
    return xaBeX64EmitCcBr(head(cres), bid, tbref, fbref, nextBid, airFn, ctx, tail(cres));
  } else if (al_equal(lop, "l.fcmp")) {
    const fres = xaBeX64EmitFcmpFlags(largs, valtbl, locMap, vmap, fr, dataMap, st);
    const pred = head(fres);
    const st1 = tail(fres);
    if ((al_equal(pred, "oeq") ||
      al_equal(pred, "eq") ||
      al_equal(pred, "une") ||
      al_equal(pred, "ne") ||
      al_equal(pred, "ord") ||
      al_equal(pred, "uno"))) {
      return xaBeX64EmitFcmp2Br(pred, bid, tbref, fbref, nextBid, airFn, ctx, st1);
    } else if (al_equal(pred, "ueq")) {
      return xaBeX64EmitCcBr("e", bid, tbref, fbref, nextBid, airFn, ctx, st1);
    } else if (al_equal(pred, "one")) {
      return xaBeX64EmitCcBr("ne", bid, tbref, fbref, nextBid, airFn, ctx, st1);
    } else if ((al_equal(pred, "ult") || al_equal(pred, "ugt"))) {
      return xaBeX64EmitCcBr("b", bid, tbref, fbref, nextBid, airFn, ctx, st1);
    } else if ((al_equal(pred, "ule") || al_equal(pred, "uge"))) {
      return xaBeX64EmitCcBr("be", bid, tbref, fbref, nextBid, airFn, ctx, st1);
    } else if ((al_equal(pred, "ole") || al_equal(pred, "le") || al_equal(pred, "oge") || al_equal(pred, "ge"))) {
      return xaBeX64EmitCcBr("ae", bid, tbref, fbref, nextBid, airFn, ctx, st1);
    } else {
      return xaBeX64EmitCcBr("a", bid, tbref, fbref, nextBid, airFn, ctx, st1);
    }
  } else if (al_equal(lop, "l.cas")) {
    const hasTy = (pairp(largs) && al_eq(xaAirVOpTag(head(largs)), sym("imm-type")));
    const rem = (al_truthy(hasTy) ? tail(largs) : largs);
    const d0Xloc = xaBeX64VregLoc(xaAirVDstName(head(ldsts)), locMap, vmap, fr);
    const st1 = xaBeX64EmitCas64Core(d0Xloc, nth(0n, rem), nth(1n, rem), nth(2n, rem), nth(3n, rem), locMap, vmap, fr, dataMap, st);
    return xaBeX64EmitCcBr("e", bid, tbref, fbref, nextBid, airFn, ctx, st1);
  } else {
    const d0Xloc = xaBeX64VregLoc(xaAirVDstName(head(ldsts)), locMap, vmap, fr);
    const rrOp = ((al_equal(lop, "l.add.ovf") || al_equal(lop, "l.add.c")) ? 23n : ((al_equal(lop, "l.sub.ovf") || al_equal(lop, "l.sub.c")) ? 24n : 37n));
    const cc = ((al_equal(lop, "l.add.c") || al_equal(lop, "l.sub.c")) ? "b" : "o");
    const st1 = xaBeX64EmitAluOvfCore(rrOp, cc, d0Xloc, null, null, nth(0n, largs), nth(1n, largs), locMap, vmap, fr, dataMap, st);
    return xaBeX64EmitCcBr(cc, bid, tbref, fbref, nextBid, airFn, ctx, st1);
  }
}

/** Emit an x86-64 inline trap call, establishing an rbp frame first when frameless so backtraces include the leaf. */
function xaBeX64EmitTrapCall(lbl, fr, st) {
  const st1 = (
    al_truthy(xaBeX64FrFramelessP(fr))
      ? (() => {
        const __th_1 = st;
        const __th_2 = xaBeX64Emit([18n, 5n], __th_1);
        return xaBeX64Emit([1n, 5n, 4n], __th_2);
      })()
      : st
  );
  const __th_1 = st1;
  const __th_2 = xaBeX64Emit([9n, lbl], __th_1);
  return xaBeX64Emit([75n], __th_2);
}

/** Emit a cold-path x86-64 trap call with a minimal rbp frame when frameless so backtraces preserve the trapping leaf. */
function xaBeX64EmitTrapCallCold(lbl, fr, st) {
  const st1 = (
    al_truthy(xaBeX64FrFramelessP(fr))
      ? (() => {
        const __th_1 = st;
        const __th_2 = xaBeX64EmitCold([18n, 5n], __th_1);
        return xaBeX64EmitCold([1n, 5n, 4n], __th_2);
      })()
      : st
  );
  const __th_1 = st1;
  const __th_2 = xaBeX64EmitCold([9n, lbl], __th_1);
  return xaBeX64EmitCold([75n], __th_2);
}

/** Map an AIR trap kind (type, bounds, div0, arity, overflow, cap, stack, fuel, oom, etc.) to its runtime trap symbol. */
function xaBeX64TrapLabel(kind) {
  if (al_equal(kind, "type")) {
    return "rt_err_type";
  } else if (al_equal(kind, "pair")) {
    return "rt_err_pair";
  } else if (al_equal(kind, "int")) {
    return "rt_err_not_num";
  } else if (al_equal(kind, "i64")) {
    return "rt_err_i64_val";
  } else if (al_equal(kind, "bounds")) {
    return "rt_prim_oob";
  } else if (al_equal(kind, "div0")) {
    return "rt_div_zero";
  } else if (al_equal(kind, "arity")) {
    return "rt_err_arity";
  } else if (al_equal(kind, "overflow")) {
    return "rt_err_i64raw_ovf";
  } else if (al_equal(kind, "cap")) {
    return "rt_sb_cap_err";
  } else if (al_equal(kind, "stack")) {
    return "rt_sb_stack_err";
  } else if (al_equal(kind, "fuel")) {
    return "rt_sandbox_fuel_err";
  } else if (al_equal(kind, "oom")) {
    return "rt_gc_oom";
  } else {
    return "rt_err_type";
  }
}

/** Lower all AIR block terminators (jump, br, switch, ret, tailcall/*, h.catch-ret with arena unwind, trap, unreachable). */
function xaBeX64LowerTerm(bid, term, nextBid, airFn, ctx, st) {
  if ((term === null)) {
    return st;
  } else {
    const op0 = xaAirTermOp(term);
    const opstr = (stringp(op0) ? op0 : String(op0));
    const args = xaAirTermArgs(term);
    const fnLblMap = al_at(ctx, 0n);
    const dataMap = al_at(ctx, 1n);
    const locMap = al_at(ctx, 2n);
    const vmap = al_at(ctx, 3n);
    const fr = al_at(ctx, 4n);
    const raRes = al_at(ctx, 5n);
    const blkLblMap = al_at(ctx, 6n);
    const bmap = al_at(ctx, 7n);
    const valtbl = xaAirFnValtbl(airFn);
    const pcs = xaAirRaResParcopies(raRes);
    if (al_equal(opstr, "jump")) {
      return xaBeX64EmitJumpToBref(bid, head(args), nextBid, airFn, ctx, st);
    } else if (al_equal(opstr, "br")) {
      const opC = nth(0n, args);
      const tbref = nth(1n, args);
      const fbref = nth(2n, args);
      const cg = (
        al_eq(xaAirVOpTag(opC), sym("var"))
          ? xaBeX64OpGprId(xaBeX64VregLoc(xaAirVOpArg1(opC), locMap, vmap, fr))
          : -1n
      );
      const stTst = (
        (cg >= 0n)
          ? xaBeX64Emit([28n, cg, cg], st)
          : (() => {
            const __th_1 = st;
            const __th_2 = xaBeX64LoadOpGpr(opC, 11n, locMap, vmap, fr, null, dataMap, __th_1);
            return xaBeX64Emit([28n, 11n, 11n], __th_2);
          })()
      );
      return xaBeX64EmitCcBr("ne", bid, tbref, fbref, nextBid, airFn, ctx, stTst);
    } else if (al_equal(opstr, "switch")) {
      const jinfo = xaBeX64SwitchJtblInfo(args, valtbl);
      if ((!(jinfo === null))) {
        return xaBeX64EmitSwitchJtbl(bid, jinfo, nextBid, airFn, ctx, st);
      } else {
        const opScrut = head(args);
        const sty = xaAirVOpType(opScrut, valtbl);
        const scrutValP = xaAirVTypeIsP(sty, "val");
        const revRest = reverse(tail(args));
        const defBref = head(revRest);
        const arms = reverse(tail(revRest));
        return xaBeX64EmitSwitchArms(bid, opScrut, scrutValP, arms, defBref, nextBid, airFn, ctx, st);
      }
    } else if (al_equal(opstr, "ret")) {
      return xaBeX64EmitRet(args, airFn, ctx, st);
    } else if ((al_equal(opstr, "tailcall") || al_equal(opstr, "tailcall.u"))) {
      const cname = xaAirVCalleeName(args);
      const flbl = xaBeX64FnLbl(cname, fnLblMap);
      const tg = xaBeX64RetguardCode(xaAirTermAttrs(term));
      const st1 = (() => {
        const __th_1 = st;
        const __th_2 = xaBeX64EmitFixedArgsSetup(tail(args), null, valtbl, locMap, vmap, fr, dataMap, __th_1);
        const __th_3 = xaBeX64EmitProfExit(fr, __th_2);
        return xaBeX64EmitEpilogue(fr, __th_3);
      })();
      if ((tg === null)) {
        return xaBeX64Emit([7n, flbl], st1);
      } else {
        const __th_1 = st1;
        const __th_2 = xaBeX64Emit([15n, 11n, flbl], __th_1);
        const __th_3 = xaBeX64Emit([4n, 0n, tg], __th_2);
        return xaBeX64Emit([7n, "rt_tail_guard"], __th_3);
      }
    } else if (al_equal(opstr, "tailcall.clo")) {
      return xaBeX64EmitTailcallClo(args, xaAirTermAttrs(term), airFn, ctx, st);
    } else if (al_equal(opstr, "tailcall.rt")) {
      const rtName = xaAirVCalleeName(args);
      const cargs = tail(args);
      const varP = xaBeX64RtVariadicP(rtName);
      const tg = xaBeX64RetguardCode(xaAirTermAttrs(term));
      if (al_truthy(varP)) {
        const argc = xaListLen(cargs);
        const st1 = (() => {
          const __th_1 = st;
          const __th_2 = xaBeX64StageArgvLoop(cargs, 0n, argc, fr, locMap, vmap, dataMap, __th_1);
          const __th_3 = xaBeX64Emit([4n, 7n, argc], __th_2);
          const __th_4 = xaBeX64Emit(((argc === 0n) ? [4n, 6n, 0n] : [14n, 6n, 5n, xaBeX64StageArgvOff(fr, argc)]), __th_3);
          const __th_5 = xaBeX64Emit([150n, 224n, 0n], __th_4);
          const __th_6 = xaBeX64Emit([9n, rtName], __th_5);
          return xaBeX64ScrubStageSlots(argc, fr, __th_6);
        })();
        if ((tg === null)) {
          return xaBeX64EmitMvFwdEpilogue(fr, st1);
        } else {
          const __th_1 = st1;
          const __th_2 = xaBeX64Emit([4n, 11n, tg], __th_1);
          const __th_3 = xaBeX64Emit([9n, "rt_tail_guard_chk"], __th_2);
          const __th_4 = xaBeX64EmitProfExit(fr, __th_3);
          const __th_5 = xaBeX64EmitEpilogue(fr, __th_4);
          return xaBeX64Emit([21n], __th_5);
        }
      } else {
        const st1 = (() => {
          const __th_1 = st;
          const __th_2 = xaBeX64EmitFixedArgsSetup(cargs, null, valtbl, locMap, vmap, fr, dataMap, __th_1);
          const __th_3 = xaBeX64EmitProfExit(fr, __th_2);
          return xaBeX64EmitEpilogue(fr, __th_3);
        })();
        if ((tg === null)) {
          return xaBeX64Emit([7n, rtName], st1);
        } else {
          const __th_1 = st1;
          const __th_2 = xaBeX64Emit([15n, 11n, rtName], __th_1);
          const __th_3 = xaBeX64Emit([4n, 0n, tg], __th_2);
          return xaBeX64Emit([7n, "rt_tail_guard"], __th_3);
        }
      }
    } else if (al_equal(opstr, "h.catch-ret")) {
      const m = xaListLen(args);
      if ((m === 0n)) {
        const __th_1 = st;
        const __th_2 = xaBeX64Emit([150n, 224n, 0n], __th_1);
        const __th_3 = xaBeX64Emit([4n, 7n, 7n], __th_2);
        return xaBeX64Emit([7n, "rt_unwind_return"], __th_3);
      } else if ((m === 1n)) {
        const __th_1 = st;
        const __th_2 = xaBeX64Emit([150n, 224n, 0n], __th_1);
        const __th_3 = xaBeX64LoadOpGpr(head(args), 7n, locMap, vmap, fr, true, dataMap, __th_2);
        return xaBeX64Emit([7n, "rt_unwind_return"], __th_3);
      } else {
        const lnoaR = xaBeX64NewLbl(".Lcrna_", st);
        const lnoa = head(lnoaR);
        const st1 = xaBeX64StoreMvExtra(args, 0n, true, locMap, vmap, fr, dataMap, tail(lnoaR));
        const mvPairs = xaBeX64MvRegPairsTyped(args, ["rdi", "rdx", "rcx", "r8"], true, locMap, vmap, null, null);
        const movs = ((head(mvPairs) === null) ? null : xaAirRaResolveParcopy(head(mvPairs), "r11"));
        const __th_1 = (
          (pairp(movs) && al_eq(head(movs), sym("err")))
            ? (() => { throw new Error(("catch-ret parcopy err: " + nth(1n, movs))); })()
            : xaBeX64EmitParcopyMovs(movs, fr, st1)
        );
        const __th_2 = xaBeX64LoadImmTypedArgs(tail(mvPairs), locMap, vmap, fr, dataMap, __th_1);
        const __th_3 = xaBeX64Emit([70n, 9n, 208n], __th_2);
        const __th_4 = xaBeX64Emit([10n, 9n, 0n], __th_3);
        const __th_5 = xaBeX64Emit([5n, "e", "rt_unwind_return"], __th_4);
        const __th_6 = xaBeX64Emit([70n, 0n, 65496n], __th_5);
        const __th_7 = xaBeX64Emit([10n, 0n, 0n], __th_6);
        const __th_8 = xaBeX64Emit([5n, "e", lnoa], __th_7);
        const __th_9 = xaBeX64Emit([18n, 7n], __th_8);
        const __th_10 = xaBeX64Emit([18n, 2n], __th_9);
        const __th_11 = xaBeX64Emit([18n, 1n], __th_10);
        const __th_12 = xaBeX64Emit([18n, 8n], __th_11);
        const __th_13 = xaBeX64Emit([18n, 9n], __th_12);
        const __th_14 = xaBeX64Emit([1n, 10n, 4n], __th_13);
        const __th_15 = xaBeX64Emit([31n, 4n, -16n], __th_14);
        const __th_16 = xaBeX64Emit([18n, 10n], __th_15);
        const __th_17 = xaBeX64Emit([12n, 4n, 8n], __th_16);
        const __th_18 = xaBeX64Emit([2n, 7n, 9n, 8n], __th_17);
        const __th_19 = xaBeX64Emit([1n, 6n, 9n], __th_18);
        const __th_20 = xaBeX64Emit([9n, "rt_arena_unwind_to"], __th_19);
        const __th_21 = xaBeX64Emit([11n, 4n, 8n], __th_20);
        const __th_22 = xaBeX64Emit([19n, 10n], __th_21);
        const __th_23 = xaBeX64Emit([1n, 4n, 10n], __th_22);
        const __th_24 = xaBeX64Emit([19n, 9n], __th_23);
        const __th_25 = xaBeX64Emit([19n, 8n], __th_24);
        const __th_26 = xaBeX64Emit([19n, 1n], __th_25);
        const __th_27 = xaBeX64Emit([19n, 2n], __th_26);
        const __th_28 = xaBeX64Emit([19n, 7n], __th_27);
        const __th_29 = xaBeX64Emit([0n, lnoa], __th_28);
        const __th_30 = xaBeX64Emit([4n, 11n, m], __th_29);
        const __th_31 = xaBeX64Emit([71n, 216n, 11n], __th_30);
        const __th_32 = xaBeX64Emit([2n, 10n, 9n, 16n], __th_31);
        const __th_33 = xaBeX64Emit([71n, 224n, 10n], __th_32);
        const __th_34 = xaBeX64Emit([2n, 10n, 9n, 0n], __th_33);
        const __th_35 = xaBeX64Emit([71n, 208n, 10n], __th_34);
        const __th_36 = xaBeX64Emit([2n, 5n, 9n, 8n], __th_35);
        const __th_37 = xaBeX64Emit([2n, 4n, 9n, 16n], __th_36);
        const __th_38 = xaBeX64Emit([2n, 11n, 9n, 24n], __th_37);
        const __th_39 = xaBeX64Emit([1n, 0n, 7n], __th_38);
        return xaBeX64Emit([60n, 11n], __th_39);
      }
    } else if (al_equal(opstr, "trap")) {
      const kind = String(xaAirVOpArg1(head(args)));
      if (al_equal(kind, "user")) {
        const targs = tail(args);
        const argc = xaListLen(targs);
        const __th_1 = st;
        const __th_2 = xaBeX64StageArgvLoop(targs, 0n, argc, fr, locMap, vmap, dataMap, __th_1);
        const __th_3 = xaBeX64Emit([4n, 7n, argc], __th_2);
        const __th_4 = xaBeX64Emit(((argc === 0n) ? [4n, 6n, 0n] : [14n, 6n, 5n, xaBeX64StageArgvOff(fr, argc)]), __th_3);
        const __th_5 = xaBeX64Emit([9n, "rt_b_error"], __th_4);
        const __th_6 = xaBeX64ScrubStageSlots(argc, fr, __th_5);
        return xaBeX64EmitMvFwdEpilogue(fr, __th_6);
      } else if ((al_equal(kind, "i64") && pairp(tail(args)))) {
        const __th_1 = st;
        const __th_2 = xaBeX64LoadOpGpr(nth(1n, args), 7n, locMap, vmap, fr, null, dataMap, __th_1);
        const __th_3 = xaBeX64Emit([1n, 6n, 7n], __th_2);
        return xaBeX64EmitTrapCall(xaBeX64TrapLabel(kind), fr, __th_3);
      } else {
        return xaBeX64EmitTrapCall(xaBeX64TrapLabel(kind), fr, st);
      }
    } else if (al_equal(opstr, "unreachable")) {
      return xaBeX64EmitTrapCall("rt_err_type", fr, st);
    } else {
      throw new Error(("Unknown AIR terminator: " + opstr));
    }
  }
}

/** Gather RA locations, resolved x64 operands, and liveness flags for a catch handler block's parameters. */
function xaBeX64CollectHandlerParams(params, locMap, vmap, fr, raAcc, xlAcc, liveAcc) {
  if ((params === null)) {
    return [reverse(raAcc), reverse(xlAcc), reverse(liveAcc)];
  } else {
    const pname = xaAirVParamName(head(params));
    const vid = vmap.get(pname);
    const liveP = al_bool(xaBeX64FrLiveM(fr).has(vid));
    const raloc = locMap.get(vid);
    const xloc = xaBeX64ResolveLoc(raloc, fr);
    return xaBeX64CollectHandlerParams(tail(params), locMap, vmap, fr, cons(raloc, raAcc), cons(xloc, xlAcc), cons(liveP, liveAcc));
  }
}

/**
 * Emit catch-handler landing-pad prologue: restore callee-saved roots from the counted frame
 * and receive single- or multi-value caught payloads while clearing the MV marker.
 */
function xaBeX64EmitHandlerEntry(blk, ctx, st) {
  const fr = al_at(ctx, 4n);
  const locMap = al_at(ctx, 2n);
  const vmap = al_at(ctx, 3n);
  const params = xaAirBlkParams(blk);
  const np = xaListLen(params);
  const st1 = xaBeX64RestoreRootsCounted(xaBeX64FrSavedRoots(fr), 0n, st);
  if ((np === 0n)) {
    return xaBeX64Emit([150n, 224n, 0n], st1);
  } else if ((np === 1n)) {
    const p0 = head(params);
    const pname = xaAirVParamName(p0);
    const live0 = xaBeX64VnameLiveP(pname, vmap, xaBeX64FrLiveM(fr));
    const st2 = (al_truthy(live0) ? xaBeX64StoreGpr(xaBeX64VregLoc(pname, locMap, vmap, fr), 0n, st1) : st1);
    return xaBeX64Emit([150n, 224n, 0n], st2);
  } else {
    const hp = xaBeX64CollectHandlerParams(params, locMap, vmap, fr, null, null, null);
    return xaBeX64EmitMvGprRecvCore(nth(0n, hp), nth(1n, hp), nth(2n, hp), fr, null, st1);
  }
}

/** Check if ins0 (l.load* /l.loadx of i8/i32) + ins1 (l.zext to i64/i32) can fuse directly */
function xaBeX64FusibleLoadZextP(ins0, ins1, useCntM) {
  const op1Raw = xaAirInstOp(ins1);
  const op1 = (stringp(op1Raw) ? op1Raw : String(op1Raw));
  if ((!(al_equal(op1, "l.zext")))) {
    return null;
  } else {
    const op0Raw = xaAirInstOp(ins0);
    const op0 = (stringp(op0Raw) ? op0Raw : String(op0Raw));
    if ((!(al_equal(op0, "l.load") ||
      al_equal(op0, "l.load.imm") ||
      al_equal(op0, "l.load.vol") ||
      al_equal(op0, "l.load.acq") ||
      al_equal(op0, "l.load.sc") ||
      al_equal(op0, "l.loadx")))) {
      return null;
    } else {
      const d0s = xaAirInstDsts(ins0);
      const d1s = xaAirInstDsts(ins1);
      if ((!(pairp(d0s) && (tail(d0s) === null) && pairp(d1s) && (tail(d1s) === null)))) {
        return null;
      } else {
        const ld0 = head(d0s);
        const vname = xaAirVDstName(ld0);
        const dty0 = String(xaAirVDstType(ld0));
        const args0 = xaAirInstArgs(ins0);
        const hasTy0 = (pairp(args0) && al_eq(xaAirVOpTag(head(args0)), sym("imm-type")));
        const mty0 = (al_truthy(hasTy0) ? String(xaAirVOpArg1(head(args0))) : dty0);
        const args1 = xaAirInstArgs(ins1);
        const hasTy1 = (pairp(args1) && al_eq(xaAirVOpTag(head(args1)), sym("imm-type")));
        const src1 = (al_truthy(hasTy1) ? nth(1n, args1) : head(args1));
        const dty1 = String(xaAirVDstType(head(d1s)));
        return (
          al_equal(useCntM.get(vname), 1n) &&
          (
            al_eq(xaAirVOpTag(src1), sym("var")) &&
            (
              al_equal(xaAirVOpArg1(src1), vname) &&
              (
                (
                  al_equal(mty0, "i8") &&
                  (al_equal(dty0, "i8") && (al_equal(dty1, "i64") || al_equal(dty1, "i32")))
                ) ||
                (al_equal(mty0, "i32") && (al_equal(dty0, "i32") && al_equal(dty1, "i64")))
              )
            )
          )
        );
      }
    }
  }
}

/**
 * Fuse a single-use integer comparison immediately feeding `l.select` into direct `cmp` + `cmovcc`,
 * avoiding `setcc` + `movzx` + `test` materialization while respecting operand aliasing and flag safety.
 */
function xaBeX64TryCmpSelect(ins0, ins1, ctx, st) {
  const op1Raw = xaAirInstOp(ins1);
  const op1 = (stringp(op1Raw) ? op1Raw : String(op1Raw));
  if ((!(al_equal(op1, "l.select")))) {
    return null;
  } else {
    const op0Raw = xaAirInstOp(ins0);
    const op0 = (stringp(op0Raw) ? op0Raw : String(op0Raw));
    if ((!al_truthy(xaBeX64CmpOpP(op0)))) {
      return null;
    } else {
      const d0s = xaAirInstDsts(ins0);
      const d1s = xaAirInstDsts(ins1);
      const a1s = xaAirInstArgs(ins1);
      if ((!(pairp(d0s) &&
        (tail(d0s) === null) &&
        pairp(d1s) &&
        (tail(d1s) === null) &&
        pairp(a1s) &&
        al_eq(xaAirVOpTag(head(a1s)), sym("var"))))) {
        return null;
      } else {
        const cname = xaAirVDstName(head(d0s));
        if ((!(al_equal(xaAirVOpArg1(head(a1s)), cname) && al_equal((al_at(ctx, 8n)).get(cname), 1n)))) {
          return null;
        } else {
          const dataMap = al_at(ctx, 1n);
          const locMap = al_at(ctx, 2n);
          const vmap = al_at(ctx, 3n);
          const fr = al_at(ctx, 4n);
          const dstXloc = xaBeX64VregLoc(xaAirVDstName(head(d1s)), locMap, vmap, fr);
          const dg = xaBeX64OpGprId(dstXloc);
          const opT = nth(1n, a1s);
          const opF = nth(2n, a1s);
          if ((!((dg >= 0n) &&
            al_truthy(xaBeX64SelArmOkP(opT, locMap, vmap, fr)) &&
            al_truthy(xaBeX64SelArmOkP(opF, locMap, vmap, fr))))) {
            return null;
          } else {
            const a0s = xaAirInstArgs(ins0);
            const opA = nth(0n, a0s);
            const opB = nth(1n, a0s);
            const ag = xaBeX64SelOpGpr(opA, locMap, vmap, fr);
            const bg = xaBeX64SelOpGpr(opB, locMap, vmap, fr);
            const tg = xaBeX64SelOpGpr(opT, locMap, vmap, fr);
            const fg = xaBeX64SelOpGpr(opF, locMap, vmap, fr);
            const safeT = ((tg >= 0n) ? true : xaBeX64ConstFlagsSafeP(opT));
            const safeF = ((fg >= 0n) ? true : xaBeX64ConstFlagsSafeP(opF));
            const cc0 = xaBeX64CmpOpCc(op0);
            const dgFree = (al_bool((!(dg === ag))) && al_bool((!(dg === bg))));
            if (((dg === tg) && (dg === fg))) {
              return st;
            } else if (((dg === tg) && al_truthy(safeF))) {
              const cres = xaBeX64EmitCmpFlagsCc(cc0, [dg], opA, opB, locMap, vmap, fr, dataMap, st);
              const inv = xaBeX64InvertCc(head(cres));
              const s1 = ((fg >= 0n) ? tail(cres) : xaBeX64LoadConstReg(opF, 11n, null, dataMap, tail(cres)));
              return xaBeX64Emit([76n, inv, dg, ((fg >= 0n) ? fg : 11n)], s1);
            } else if (((dg === fg) && al_truthy(safeT))) {
              const cres = xaBeX64EmitCmpFlagsCc(cc0, [dg], opA, opB, locMap, vmap, fr, dataMap, st);
              const eff = head(cres);
              const s1 = ((tg >= 0n) ? tail(cres) : xaBeX64LoadConstReg(opT, 11n, null, dataMap, tail(cres)));
              return xaBeX64Emit([76n, eff, dg, ((tg >= 0n) ? tg : 11n)], s1);
            } else if ((al_truthy(dgFree) && al_truthy(safeT))) {
              const s0 = xaBeX64EmitSelLoadGpr(opF, dg, fg, dataMap, st);
              const forb = ((tg >= 0n) ? [dg, tg] : [dg]);
              const cres = xaBeX64EmitCmpFlagsCc(cc0, forb, opA, opB, locMap, vmap, fr, dataMap, s0);
              const eff = head(cres);
              const s1 = ((tg >= 0n) ? tail(cres) : xaBeX64LoadConstReg(opT, 11n, null, dataMap, tail(cres)));
              return xaBeX64Emit([76n, eff, dg, ((tg >= 0n) ? tg : 11n)], s1);
            } else if ((al_truthy(dgFree) && al_truthy(safeF))) {
              const s0 = xaBeX64EmitSelLoadGpr(opT, dg, tg, dataMap, st);
              const forb = ((fg >= 0n) ? [dg, fg] : [dg]);
              const cres = xaBeX64EmitCmpFlagsCc(cc0, forb, opA, opB, locMap, vmap, fr, dataMap, s0);
              const inv = xaBeX64InvertCc(head(cres));
              const s1 = ((fg >= 0n) ? tail(cres) : xaBeX64LoadConstReg(opF, 11n, null, dataMap, tail(cres)));
              return xaBeX64Emit([76n, inv, dg, ((fg >= 0n) ? fg : 11n)], s1);
            } else if ((al_truthy(safeT) && al_truthy(safeF))) {
              const cres = xaBeX64EmitCmpFlagsCc(cc0, null, opA, opB, locMap, vmap, fr, dataMap, st);
              const eff = head(cres);
              const s1 = xaBeX64EmitSelLoadGpr(opF, dg, fg, dataMap, tail(cres));
              const s2 = ((tg >= 0n) ? s1 : xaBeX64LoadConstReg(opT, 11n, null, dataMap, s1));
              return xaBeX64Emit([76n, eff, dg, ((tg >= 0n) ? tg : 11n)], s2);
            } else {
              return null;
            }
          }
        }
      }
    }
  }
}

/**
 * Fuse `(l.shl idx k)` (k in 1..3) + `(l.add|l.ptr.add base s)` [+ `(l.load|l.store p disp)` [+ `l.zext`]]
 * into a single SIB `lea-sib` or indexed SIB load/store, and `(l.add|l.ptr.add base idx)` + i8 load/store into SIB.
 * Returns `(cons consumed-count new-st)` on match, else nil.
 */
function xaBeX64TryShlAddMem(insts, i, n, airFn, ctx, st) {
  const ins0 = xaAirVInstAt(insts, i);
  const op0Raw = xaAirInstOp(ins0);
  const op0 = (stringp(op0Raw) ? op0Raw : String(op0Raw));
  const d0s = xaAirInstDsts(ins0);
  const useCntM = al_at(ctx, 8n);
  const dataMap = al_at(ctx, 1n);
  const locMap = al_at(ctx, 2n);
  const vmap = al_at(ctx, 3n);
  const fr = al_at(ctx, 4n);
  if ((al_equal(op0, "l.shl") &&
    pairp(d0s) &&
    (tail(d0s) === null) &&
    al_truthy(xaBeX64W64P(String(xaAirVDstType(head(d0s))))))) {
    const sname = xaAirVDstName(head(d0s));
    const a0s = xaAirInstArgs(ins0);
    const opIdx = nth(0n, a0s);
    const opK = nth(1n, a0s);
    const k = (al_eq(xaAirVOpTag(opK), sym("imm-i")) ? xaAirVOpArg1(opK) : -1n);
    const ig = xaBeX64SelOpGpr(opIdx, locMap, vmap, fr);
    if ((!(numberp(k) &&
      (k >= 1n) &&
      (k <= 3n) &&
      (ig >= 0n) &&
      (!((ig & 7n) === 4n)) &&
      al_equal(useCntM.get(sname), 1n)))) {
      return null;
    } else {
      const ins1 = xaAirVInstAt(insts, al_wrap((i + 1n)));
      const op1Raw = xaAirInstOp(ins1);
      const op1 = (stringp(op1Raw) ? op1Raw : String(op1Raw));
      const d1s = xaAirInstDsts(ins1);
      if ((!((al_equal(op1, "l.add") || al_equal(op1, "l.ptr.add")) &&
        pairp(d1s) &&
        (tail(d1s) === null) &&
        al_truthy(xaBeX64W64P(String(xaAirVDstType(head(d1s)))))))) {
        return null;
      } else {
        const a1s = xaAirInstArgs(ins1);
        const x0 = nth(0n, a1s);
        const x1 = nth(1n, a1s);
        const opBase = ((al_eq(xaAirVOpTag(x1), sym("var")) && al_equal(xaAirVOpArg1(x1), sname)) ? x0 : ((al_eq(xaAirVOpTag(x0), sym("var")) && al_equal(xaAirVOpArg1(x0), sname)) ? x1 : null));
        const bg = ((opBase === null) ? -1n : xaBeX64SelOpGpr(opBase, locMap, vmap, fr));
        const pname = xaAirVDstName(head(d1s));
        if ((bg < 0n)) {
          return null;
        } else {
          const mem3 = (
            ((al_wrap((i + 2n)) < n) &&
              al_equal(useCntM.get(pname), 1n) &&
              al_truthy(xaBeX64SibRegsOkP(bg, ig)) &&
              ((k === 3n) || (k === 2n)))
              ? xaBeX64TrySibMemTail(insts, al_wrap((i + 2n)), n, pname, bg, ig, k, airFn, ctx, st)
              : null
          );
          if ((!(mem3 === null))) {
            return cons(al_wrap((2n + head(mem3))), tail(mem3));
          } else {
            const pXloc = xaBeX64VregLoc(pname, locMap, vmap, fr);
            const dg = xaBeX64OpGprId(pXloc);
            const rd = ((dg >= 0n) ? dg : 11n);
            return cons(
              2n,
              (() => {
                const __th_1 = st;
                const __th_2 = xaBeX64Emit([148n, rd, bg, ig, k, 0n], __th_1);
                return xaBeX64StoreGpr(pXloc, rd, __th_2);
              })()
            );
          }
        }
      }
    }
  } else if (((al_equal(op0, "l.add") || al_equal(op0, "l.ptr.add")) &&
    pairp(d0s) &&
    (tail(d0s) === null) &&
    al_truthy(xaBeX64W64P(String(xaAirVDstType(head(d0s))))))) {
    const pname = xaAirVDstName(head(d0s));
    const a0s = xaAirInstArgs(ins0);
    const g0 = xaBeX64SelOpGpr(nth(0n, a0s), locMap, vmap, fr);
    const g1 = xaBeX64SelOpGpr(nth(1n, a0s), locMap, vmap, fr);
    if ((!(al_equal(useCntM.get(pname), 1n) &&
      (al_truthy(xaBeX64SibRegsOkP(g0, g1)) || al_truthy(xaBeX64SibRegsOkP(g1, g0)))))) {
      return null;
    } else {
      const swapP = al_bool((!(al_truthy(xaBeX64SibRegsOkP(g0, g1)))));
      const sb = (al_truthy(swapP) ? g1 : g0);
      const si = (al_truthy(swapP) ? g0 : g1);
      const mem2 = xaBeX64TrySibMemTail(insts, al_wrap((i + 1n)), n, pname, sb, si, 0n, airFn, ctx, st);
      if ((mem2 === null)) {
        return null;
      } else {
        return cons(al_wrap((1n + head(mem2))), tail(mem2));
      }
    }
  } else {
    return null;
  }
}

/**
 * Match a trailing non-atomic `l.load`/`l.load.imm` (plus optional `l.zext`) or `l.store` consuming pointer `pname`
 * computed as `bg + ig*(1<<k)` (k in {0,2,3}) and emit one direct x86-64 SIB memory op.
 */
function xaBeX64TrySibMemTail(insts, mIdx, n, pname, bg, ig, k, airFn, ctx, st) {
  const ins = xaAirVInstAt(insts, mIdx);
  const opRaw = xaAirInstOp(ins);
  const op = (stringp(opRaw) ? opRaw : String(opRaw));
  const args = xaAirInstArgs(ins);
  const hasTy = (pairp(args) && al_eq(xaAirVOpTag(head(args)), sym("imm-type")));
  const rem = (al_truthy(hasTy) ? tail(args) : args);
  const opB = (pairp(rem) ? nth(0n, rem) : null);
  const opOff = ((pairp(rem) && pairp(tail(rem))) ? nth(1n, rem) : null);
  const disp = (
    ((!(opOff === null)) &&
      al_eq(xaAirVOpTag(opOff), sym("imm-i")) &&
      al_truthy(xaBeX64I32Fits(xaAirVOpArg1(opOff))))
      ? xaAirVOpArg1(opOff)
      : null
  );
  const dataMap = al_at(ctx, 1n);
  const locMap = al_at(ctx, 2n);
  const vmap = al_at(ctx, 3n);
  const fr = al_at(ctx, 4n);
  if ((!((!(opB === null)) &&
    al_eq(xaAirVOpTag(opB), sym("var")) &&
    al_equal(xaAirVOpArg1(opB), pname) &&
    (!(disp === null)) &&
    (!((bg === 5n) && (disp < 0n)))))) {
    return null;
  } else if ((al_equal(op, "l.load") || al_equal(op, "l.load.imm"))) {
    const dsts = xaAirInstDsts(ins);
    const d0 = head(dsts);
    const dty = String(xaAirVDstType(d0));
    const mty = (al_truthy(hasTy) ? String(xaAirVOpArg1(head(args))) : dty);
    if (((k === 3n) && al_truthy(xaBeX64W64P(mty)) && al_truthy(xaBeX64W64P(dty)))) {
      const dx = xaBeX64VregLoc(xaAirVDstName(d0), locMap, vmap, fr);
      const dg = xaBeX64OpGprId(dx);
      const rd = ((dg >= 0n) ? dg : 11n);
      return cons(
        1n,
        (() => {
          const __th_1 = st;
          const __th_2 = xaBeX64Emit(((disp === 0n) ? [44n, rd, bg, ig] : [44n, rd, bg, ig, disp]), __th_1);
          return xaBeX64StoreGpr(dx, rd, __th_2);
        })()
      );
    } else if (((k === 2n) && al_equal(mty, "i32") && al_equal(dty, "i32"))) {
      if (((al_wrap((mIdx + 1n)) < n) &&
        al_truthy(xaBeX64FusibleLoadZextP(ins, xaAirVInstAt(insts, al_wrap((mIdx + 1n))), al_at(ctx, 8n))))) {
        const zd0 = head(xaAirInstDsts(xaAirVInstAt(insts, al_wrap((mIdx + 1n)))));
        const zdx = xaBeX64VregLoc(xaAirVDstName(zd0), locMap, vmap, fr);
        const zdg = xaBeX64OpGprId(zdx);
        const rd = ((zdg >= 0n) ? zdg : 11n);
        return cons(
          2n,
          (() => {
            const __th_1 = st;
            const __th_2 = xaBeX64Emit(((disp === 0n) ? [42n, rd, bg, ig] : [42n, rd, bg, ig, disp]), __th_1);
            return xaBeX64StoreGpr(zdx, rd, __th_2);
          })()
        );
      } else {
        const dx = xaBeX64VregLoc(xaAirVDstName(d0), locMap, vmap, fr);
        const dg = xaBeX64OpGprId(dx);
        const rd = ((dg >= 0n) ? dg : 11n);
        return cons(
          1n,
          (() => {
            const __th_1 = st;
            const __th_2 = xaBeX64Emit(((disp === 0n) ? [120n, rd, bg, ig] : [120n, rd, bg, ig, disp]), __th_1);
            return xaBeX64StoreGpr(dx, rd, __th_2);
          })()
        );
      }
    } else if (((k === 0n) && al_equal(mty, "i8") && al_equal(dty, "i8"))) {
      if (((al_wrap((mIdx + 1n)) < n) &&
        al_truthy(xaBeX64FusibleLoadZextP(ins, xaAirVInstAt(insts, al_wrap((mIdx + 1n))), al_at(ctx, 8n))))) {
        const zd0 = head(xaAirInstDsts(xaAirVInstAt(insts, al_wrap((mIdx + 1n)))));
        const zdx = xaBeX64VregLoc(xaAirVDstName(zd0), locMap, vmap, fr);
        const zdg = xaBeX64OpGprId(zdx);
        const rd = ((zdg >= 0n) ? zdg : 11n);
        return cons(
          2n,
          (() => {
            const __th_1 = st;
            const __th_2 = xaBeX64Emit(((disp === 0n) ? [40n, rd, bg, ig] : [40n, rd, bg, ig, disp]), __th_1);
            return xaBeX64StoreGpr(zdx, rd, __th_2);
          })()
        );
      } else {
        const dx = xaBeX64VregLoc(xaAirVDstName(d0), locMap, vmap, fr);
        const dg = xaBeX64OpGprId(dx);
        const rd = ((dg >= 0n) ? dg : 11n);
        return cons(
          1n,
          (() => {
            const __th_1 = st;
            const __th_2 = xaBeX64Emit(((disp === 0n) ? [40n, rd, bg, ig] : [40n, rd, bg, ig, disp]), __th_1);
            const __th_3 = xaBeX64WrapRegWidth(rd, "i8", true, __th_2);
            return xaBeX64StoreGpr(dx, rd, __th_3);
          })()
        );
      }
    } else {
      return null;
    }
  } else if (al_equal(op, "l.store")) {
    const opVal = nth(2n, rem);
    const vty = xaAirVOpType(opVal, xaAirFnValtbl(airFn));
    const mty = String((al_truthy(hasTy) ? xaAirVOpArg1(head(args)) : ((!(vty === null)) ? vty : "i64")));
    const sop = (((k === 3n) && al_truthy(xaBeX64W64P(mty))) ? 45n : (((k === 2n) && al_equal(mty, "i32")) ? 43n : (((k === 0n) && al_equal(mty, "i8")) ? 41n : 0n)));
    if ((sop === 0n)) {
      return null;
    } else {
      const vg = xaBeX64SelOpGpr(opVal, locMap, vmap, fr);
      if ((vg >= 0n)) {
        return cons(1n, xaBeX64Emit(((disp === 0n) ? [sop, bg, ig, vg] : [sop, bg, ig, vg, disp]), st));
      } else {
        return cons(
          1n,
          (() => {
            const __th_1 = st;
            const __th_2 = xaBeX64LoadOpGpr(opVal, 11n, locMap, vmap, fr, null, dataMap, __th_1);
            return xaBeX64Emit(((disp === 0n) ? [sop, bg, ig, 11n] : [sop, bg, ig, 11n, disp]), __th_2);
          })()
        );
      }
    }
  } else {
    return null;
  }
}

/**
 * Emit one widening 64x64->128-bit `mul` (63) or `imul` (64) using commutativity to avoid copies into rax/r11,
 * storing the low 64 bits (rax) to `d-lo-xloc` when non-nil and the high 64 bits (rdx) to `d-hi-xloc`.
 */
function xaBeX64EmitMulWide(mulOp, opA, opB, dLoXloc, dHiXloc, locMap, vmap, fr, dataMap, st) {
  const ag = xaBeX64SelOpGpr(opA, locMap, vmap, fr);
  const bg = xaBeX64SelOpGpr(opB, locMap, vmap, fr);
  const st1 = (((ag === 0n) && (bg >= 0n)) ? xaBeX64Emit([mulOp, bg], st) : (((bg === 0n) && (ag >= 0n)) ? xaBeX64Emit([mulOp, ag], st) : (((bg >= 0n) && (!(bg === 0n))) ? (() => {
    const __th_1 = st;
    const __th_2 = xaBeX64LoadOpGpr(opA, 0n, locMap, vmap, fr, null, dataMap, __th_1);
    return xaBeX64Emit([mulOp, bg], __th_2);
  })() : (((ag >= 0n) && (!(ag === 0n))) ? (() => {
    const __th_1 = st;
    const __th_2 = xaBeX64LoadOpGpr(opB, 0n, locMap, vmap, fr, null, dataMap, __th_1);
    return xaBeX64Emit([mulOp, ag], __th_2);
  })() : (() => {
    const __th_1 = st;
    const __th_2 = xaBeX64LoadOpGpr(opB, 11n, locMap, vmap, fr, null, dataMap, __th_1);
    const __th_3 = xaBeX64LoadOpGpr(opA, 0n, locMap, vmap, fr, null, dataMap, __th_2);
    return xaBeX64Emit([mulOp, 11n], __th_3);
  })()))));
  if ((dLoXloc === null)) {
    return xaBeX64StoreGpr(dHiXloc, 2n, st1);
  } else {
    const lg = xaBeX64OpGprId(dLoXloc);
    const hg = xaBeX64OpGprId(dHiXloc);
    if (((lg === 2n) && (hg === 0n))) {
      const __th_1 = st1;
      const __th_2 = xaBeX64Emit([1n, 11n, 0n], __th_1);
      const __th_3 = xaBeX64Emit([1n, 0n, 2n], __th_2);
      return xaBeX64Emit([1n, 2n, 11n], __th_3);
    } else if ((lg === 2n)) {
      const __th_1 = st1;
      const __th_2 = xaBeX64StoreGpr(dHiXloc, 2n, __th_1);
      return xaBeX64StoreGpr(dLoXloc, 0n, __th_2);
    } else {
      const __th_1 = st1;
      const __th_2 = xaBeX64StoreGpr(dLoXloc, 0n, __th_1);
      return xaBeX64StoreGpr(dHiXloc, 2n, __th_2);
    }
  }
}

/**
 * Fuse adjacent `(l.mul a b)` and `(l.umulh|l.mulh a b)` (in either instruction or operand order) into one widening
 * `mul`/`imul` instruction producing both low (rax) and high (rdx) 64-bit products; returns updated state or nil.
 */
function xaBeX64TryMulMulh(ins0, ins1, ctx, st) {
  const op0Raw = xaAirInstOp(ins0);
  const op0 = (stringp(op0Raw) ? op0Raw : String(op0Raw));
  const op1Raw = xaAirInstOp(ins1);
  const op1 = (stringp(op1Raw) ? op1Raw : String(op1Raw));
  const fwdP = (al_equal(op0, "l.mul") && (al_equal(op1, "l.umulh") || al_equal(op1, "l.mulh")));
  const revP = (
    al_bool((!al_truthy(fwdP))) &&
    (al_equal(op1, "l.mul") && (al_equal(op0, "l.umulh") || al_equal(op0, "l.mulh")))
  );
  if ((!(al_truthy(fwdP) || al_truthy(revP)))) {
    return null;
  } else {
    const d0s = xaAirInstDsts(ins0);
    const d1s = xaAirInstDsts(ins1);
    if ((!(pairp(d0s) &&
      (tail(d0s) === null) &&
      pairp(d1s) &&
      (tail(d1s) === null) &&
      al_truthy(xaBeX64W64P(String(xaAirVDstType(head(d0s))))) &&
      al_truthy(xaBeX64W64P(String(xaAirVDstType(head(d1s)))))))) {
      return null;
    } else {
      const a0s = xaAirInstArgs(ins0);
      const a1s = xaAirInstArgs(ins1);
      const x0 = nth(0n, a0s);
      const y0 = nth(1n, a0s);
      const x1 = nth(0n, a1s);
      const y1 = nth(1n, a1s);
      const sameArgs = ((al_equal(x0, x1) && al_equal(y0, y1)) || (al_equal(x0, y1) && al_equal(y0, x1)));
      if ((!al_truthy(sameArgs))) {
        return null;
      } else {
        const dataMap = al_at(ctx, 1n);
        const locMap = al_at(ctx, 2n);
        const vmap = al_at(ctx, 3n);
        const fr = al_at(ctx, 4n);
        const loD = (al_truthy(fwdP) ? head(d0s) : head(d1s));
        const hiD = (al_truthy(fwdP) ? head(d1s) : head(d0s));
        const loXloc = xaBeX64VregLoc(xaAirVDstName(loD), locMap, vmap, fr);
        const hiXloc = xaBeX64VregLoc(xaAirVDstName(hiD), locMap, vmap, fr);
        if (al_equal(loXloc, hiXloc)) {
          return null;
        } else {
          const mulOp = (al_equal((al_truthy(fwdP) ? op1 : op0), "l.umulh") ? 63n : 64n);
          return xaBeX64EmitMulWide(mulOp, x0, y0, loXloc, hiXloc, locMap, vmap, fr, dataMap, st);
        }
      }
    }
  }
}

/**
 * Sequentially lower a block's non-fused instructions, threading RA instruction positions for arena scrubbing.
 * Fast-paths multi-instruction fusion checks by opcode prefix byte so ordinary instructions pay O(1) dispatch.
 */
function xaBeX64LowerBlkInsts(insts, i, n, bstart, airFn, ctx, st) {
  if ((i >= n)) {
    return st;
  } else {
    const ins = xaAirVInstAt(insts, i);
    const op0Raw = xaAirInstOp(ins);
    const opstr = (stringp(op0Raw) ? op0Raw : (symbolp(op0Raw) ? symbolToString(op0Raw) : String(op0Raw)));
    const oplen = al_len(opstr);
    const c0 = ((oplen > 0n) ? al_at(opstr, 0n) : 0n);
    const c2 = ((oplen > 2n) ? al_at(opstr, 2n) : 0n);
    const hasNext = al_bool((al_wrap((i + 1n)) < n));
    const ins1 = (al_truthy(hasNext) ? xaAirVInstAt(insts, al_wrap((i + 1n))) : null);
    const vfused = ((al_truthy(hasNext) && (c0 === 118n)) ? xaBeX64TryVloadWiden(ins, ins1, ctx, st) : null);
    if ((!(vfused === null))) {
      return xaBeX64LowerBlkInsts(insts, al_wrap((i + 2n)), n, bstart, airFn, ctx, vfused);
    } else if ((al_truthy(hasNext) &&
      (c0 === 108n) &&
      (c2 === 108n) &&
      al_truthy(xaBeX64FusibleLoadZextP(ins, ins1, al_at(ctx, 8n))))) {
      const zd0 = head(xaAirInstDsts(ins1));
      const zd0Xloc = xaBeX64VregLoc(xaAirVDstName(zd0), al_at(ctx, 2n), al_at(ctx, 3n), al_at(ctx, 4n));
      const dty0 = xaAirVDstType(head(xaAirInstDsts(ins)));
      const st1 = (
        al_equal(opstr, "l.loadx")
          ? xaBeX64EmitLoadxEx(zd0Xloc, xaAirInstArgs(ins), dty0, true, al_at(ctx, 2n), al_at(ctx, 3n), al_at(ctx, 4n), al_at(ctx, 1n), st)
          : xaBeX64EmitLoadEx(zd0Xloc, xaAirInstArgs(ins), dty0, (al_equal(opstr, "l.load.acq") || al_equal(opstr, "l.load.sc")), true, al_at(ctx, 2n), al_at(ctx, 3n), al_at(ctx, 4n), al_at(ctx, 1n), st)
      );
      return xaBeX64LowerBlkInsts(insts, al_wrap((i + 2n)), n, bstart, airFn, ctx, st1);
    } else {
      const mmSt = (
        (al_truthy(hasNext) && (c0 === 108n) && ((c2 === 109n) || (c2 === 117n)))
          ? xaBeX64TryMulMulh(ins, ins1, ctx, st)
          : null
      );
      if ((!(mmSt === null))) {
        return xaBeX64LowerBlkInsts(insts, al_wrap((i + 2n)), n, bstart, airFn, ctx, mmSt);
      } else {
        const csSt = (
          (al_truthy(hasNext) &&
            (c0 === 108n) &&
            ((c2 === 101n) || (c2 === 110n) || (c2 === 108n) || (c2 === 103n) || (c2 === 117n)))
            ? xaBeX64TryCmpSelect(ins, ins1, ctx, st)
            : null
        );
        if ((!(csSt === null))) {
          return xaBeX64LowerBlkInsts(insts, al_wrap((i + 2n)), n, bstart, airFn, ctx, csSt);
        } else {
          const sam = (
            (al_truthy(hasNext) && (c0 === 108n) && ((c2 === 115n) || (c2 === 97n) || (c2 === 112n)))
              ? xaBeX64TryShlAddMem(insts, i, n, airFn, ctx, st)
              : null
          );
          if ((!(sam === null))) {
            return xaBeX64LowerBlkInsts(insts, al_wrap((i + head(sam))), n, bstart, airFn, ctx, tail(sam));
          } else {
            const ipos = al_wrap((bstart + al_wrap((2n * al_wrap((i + 1n))))));
            const st1 = (
              ((c0 === 108n) && (c2 === 102n) && al_equal(opstr, "l.fma"))
                ? (() => {
                  const args = xaAirInstArgs(ins);
                  const d0 = head(xaAirInstDsts(ins));
                  const d0Xloc = xaBeX64VregLoc(xaAirVDstName(d0), al_at(ctx, 2n), al_at(ctx, 3n), al_at(ctx, 4n));
                  return xaBeX64EmitFma(d0Xloc, xaAirVDstType(d0), nth(0n, args), nth(1n, args), nth(2n, args), al_at(ctx, 2n), al_at(ctx, 3n), al_at(ctx, 4n), al_at(ctx, 1n), st);
                })()
                : xaBeX64LowerInst(ins, ipos, airFn, ctx, st)
            );
            return xaBeX64LowerBlkInsts(insts, al_wrap((i + 1n)), n, bstart, airFn, ctx, st1);
          }
        }
      }
    }
  }
}

/**
 * Fuse `t = v.load (vec f32 4)|(vec i32 4) base off` with a following `v.widen` to 32 bytes of t (t's only use)
 * into one widening load (vcvtps2pd / vpmovsxdq ymm, m128, as the legacy kernels do). Returns the new codegen state,
 * or nil when the pair does not match or an operand is not register-resident (both are then lowered separately).
 */
function xaBeX64TryVloadWiden(ins0, ins1, ctx, st) {
  if ((!(al_equal(String(xaAirInstOp(ins0)), "v.load") &&
    al_equal(String(xaAirInstOp(ins1)), "v.widen")))) {
    return null;
  } else {
    const d0s = xaAirInstDsts(ins0);
    const d1s = xaAirInstDsts(ins1);
    const a0 = xaAirInstArgs(ins0);
    const a1 = xaAirInstArgs(ins1);
    const rem0 = ((pairp(a0) && al_eq(xaAirVOpTag(head(a0)), sym("imm-type"))) ? tail(a0) : a0);
    const src1 = ((pairp(a1) && al_eq(xaAirVOpTag(head(a1)), sym("imm-type"))) ? nth(1n, a1) : head(a1));
    if ((!(pairp(d0s) &&
      (tail(d0s) === null) &&
      pairp(d1s) &&
      (tail(d1s) === null) &&
      pairp(src1) &&
      al_eq(xaAirVOpTag(src1), sym("var")) &&
      al_equal(xaAirVOpArg1(src1), xaAirVDstName(head(d0s))) &&
      al_equal((al_at(ctx, 8n)).get(xaAirVDstName(head(d0s))), 1n) &&
      (xaBeX64VBytes(xaAirVDstType(head(d0s))) === 16n) &&
      (xaBeX64VBytes(xaAirVDstType(head(d1s))) === 32n)))) {
      return null;
    } else {
      const locMap = al_at(ctx, 2n);
      const vmap = al_at(ctx, 3n);
      const fr = al_at(ctx, 4n);
      const opc = (al_equal(nth(0n, xaBeX64VecInfo(xaAirVDstType(head(d1s)))), "f64") ? 134n : 171n);
      const dx = xaBeX64OpXmmId(xaBeX64VregLoc(xaAirVDstName(head(d1s)), locMap, vmap, fr));
      const ad = ((dx < 0n) ? null : xaBeX64VAddr(nth(0n, rem0), nth(1n, rem0), locMap, vmap, fr, st));
      if ((ad === null)) {
        return null;
      } else {
        return xaBeX64Emit([opc, dx, nth(0n, ad), nth(1n, ad)], nth(2n, ad));
      }
    }
  }
}

/**
 * Detect pure boolean-join trampoline blocks J(p) -> (br p T F) [with optional 1-insn b1-normalize/eq0/ne0]
 * Soundness: p (and optional q) have total function use-cnt == 1, so neither T nor F nor any block reads p/q.
 */
function xaBeX64BoolJoinInfo(blk, bid, useCntM) {
  if ((bid === 0n)) {
    return null;
  } else {
    const battrs = xaAirBlkAttrs(blk);
    if ((pairp(battrs) &&
      (al_truthy(xaAirVHasAttrP(battrs, "handler")) ||
        al_truthy(xaAirVHasAttrP(battrs, "loop-header"))))) {
      return null;
    } else {
      const params = xaAirBlkParams(blk);
      const tm = xaAirBlkTerm(blk);
      if (((params === null) ||
        pairp(tail(params)) ||
        (tm === null) ||
        (!(al_equal(String(xaAirTermOp(tm)), "br"))))) {
        return null;
      } else {
        const p0 = head(params);
        const pname = xaAirVParamName(p0);
        const pty = xaAirVParamType(p0);
        const bname = xaAirBlkName(blk);
        const targs = xaAirTermArgs(tm);
        const tc = head(targs);
        const tbref = nth(1n, targs);
        const fbref = nth(2n, targs);
        const insts = xaAirBlkInsts(blk);
        const ni = xaAirVNinsts(insts);
        if ((al_truthy(xaAirVTypeIsP(pty, "val")) ||
          (!(al_eq(xaAirVOpTag(tc), sym("var")))) ||
          (!(al_equal(useCntM.get(pname), 1n))) ||
          al_equal(xaAirVOpArg1(tbref), bname) ||
          al_equal(xaAirVOpArg1(fbref), bname))) {
          return null;
        } else {
          const cname = xaAirVOpArg1(tc);
          if (((ni === 0n) && al_equal(cname, pname))) {
            return [tbref, fbref];
          } else if ((ni === 1n)) {
            const ins0 = xaAirVInstAt(insts, 0n);
            const op0Raw = xaAirInstOp(ins0);
            const op0 = (stringp(op0Raw) ? op0Raw : String(op0Raw));
            const d0s = xaAirInstDsts(ins0);
            const a0s = xaAirInstArgs(ins0);
            if ((!(pairp(d0s) &&
              (tail(d0s) === null) &&
              al_equal(xaAirVDstName(head(d0s)), cname) &&
              al_equal(useCntM.get(cname), 1n)))) {
              return null;
            } else if (((al_equal(op0, "l.ne") || al_equal(op0, "l.eq")) &&
              al_truthy((() => {
                const x0 = nth(0n, a0s);
                const x1 = nth(1n, a0s);
                return (
                  (
                    al_eq(xaAirVOpTag(x0), sym("var")) &&
                    (
                      al_equal(xaAirVOpArg1(x0), pname) &&
                      (al_eq(xaAirVOpTag(x1), sym("imm-i")) && al_equal(xaAirVOpArg1(x1), 0n))
                    )
                  ) ||
                  (
                    al_eq(xaAirVOpTag(x1), sym("var")) &&
                    (
                      al_equal(xaAirVOpArg1(x1), pname) &&
                      (al_eq(xaAirVOpTag(x0), sym("imm-i")) && al_equal(xaAirVOpArg1(x0), 0n))
                    )
                  )
                );
              })()))) {
              if (al_equal(op0, "l.eq")) {
                return [fbref, tbref];
              } else {
                return [tbref, fbref];
              }
            } else if ((al_truthy(xaAirVTypeIsP(pty, "b1")) &&
              al_equal(op0, "l.and") &&
              al_truthy((() => {
                const x0 = nth(0n, a0s);
                const x1 = nth(1n, a0s);
                return (
                  (
                    al_eq(xaAirVOpTag(x0), sym("var")) &&
                    (
                      al_equal(xaAirVOpArg1(x0), pname) &&
                      (al_eq(xaAirVOpTag(x1), sym("imm-i")) && al_equal(xaAirVOpArg1(x1), 1n))
                    )
                  ) ||
                  (
                    al_eq(xaAirVOpTag(x1), sym("var")) &&
                    (
                      al_equal(xaAirVOpArg1(x1), pname) &&
                      (al_eq(xaAirVOpTag(x0), sym("imm-i")) && al_equal(xaAirVOpArg1(x0), 1n))
                    )
                  )
                );
              })()))) {
              return [tbref, fbref];
            } else if ((al_truthy(xaAirVTypeIsP(pty, "b1")) && al_equal(op0, "l.zext"))) {
              const hasTy = (pairp(a0s) && al_eq(xaAirVOpTag(head(a0s)), sym("imm-type")));
              const s0 = (al_truthy(hasTy) ? nth(1n, a0s) : head(a0s));
              if ((al_eq(xaAirVOpTag(s0), sym("var")) && al_equal(xaAirVOpArg1(s0), pname))) {
                return [tbref, fbref];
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
      }
    }
  }
}

/** Build a map of single-parameter boolean-join blocks that branch directly on their parameter for jump threading. */
function xaBeX64BuildBoolJoins(blks, i, n, useCntM, m) {
  if ((i >= n)) {
    return m;
  } else {
    const blk = xaAirVBlkAt(blks, i);
    const info = xaBeX64BoolJoinInfo(blk, i, useCntM);
    return xaBeX64BuildBoolJoins(blks, al_wrap((i + 1n)), n, useCntM, ((info === null) ? m : mapPut(m, xaAirBlkName(blk), info)));
  }
}

/** Thread a block reference with a constant integer argument through boolean-join blocks up to `hops` steps. */
function xaBeX64ResolveBref(bref, bjoinM, hops) {
  if (((hops <= 0n) || (bjoinM === null))) {
    return bref;
  } else {
    const bname = xaAirVOpArg1(bref);
    const bargs = xaAirVOpArg2(bref);
    const ent = ((pairp(bargs) && (tail(bargs) === null)) ? bjoinM.get(bname) : null);
    if (((!(ent === null)) && al_eq(xaAirVOpTag(head(bargs)), sym("imm-i")))) {
      const nxt = (al_equal(xaAirVOpArg1(head(bargs)), 0n) ? nth(1n, ent) : nth(0n, ent));
      return xaBeX64ResolveBref(nxt, bjoinM, al_wrap((hops - 1n)));
    } else {
      return bref;
    }
  }
}

/** Rewrite a `jump` into a boolean-join block into a direct `br` (for var arg) or threaded `jump` (for const arg). */
function xaBeX64NormTermBjoin(term, bjoinM) {
  if (((term === null) ||
    (bjoinM === null) ||
    al_truthy((() => {
      const top = xaAirTermOp(term);
      return al_bool((!(al_equal((stringp(top) ? top : String(top)), "jump"))));
    })()))) {
    return term;
  } else {
    const bref = head(xaAirTermArgs(term));
    const bname = xaAirVOpArg1(bref);
    const bargs = xaAirVOpArg2(bref);
    const ent = ((pairp(bargs) && (tail(bargs) === null)) ? bjoinM.get(bname) : null);
    if ((ent === null)) {
      return term;
    } else {
      const a0 = head(bargs);
      if (al_eq(xaAirVOpTag(a0), sym("var"))) {
        return xaAirMkTerm(
          sym("br"),
          [a0, xaBeX64ResolveBref(nth(0n, ent), bjoinM, 5n), xaBeX64ResolveBref(nth(1n, ent), bjoinM, 5n)],
          null,
          null
        );
      } else if (al_eq(xaAirVOpTag(a0), sym("imm-i"))) {
        return xaAirMkTerm(sym("jump"), [xaBeX64ResolveBref(bref, bjoinM, 6n)], null, null);
      } else {
        return term;
      }
    }
  }
}

/**
 * Emit all blocks in hot-before-cold order with 16B loop-header alignment, sandbox loop-header fuel ticks, handler
 * entries, and cmp+br fusion.
 */
function xaBeX64LowerBlksLoop(ord, airFn, ctx, st) {
  if ((ord === null)) {
    return st;
  } else {
    const bid = head(ord);
    const nextBid = (pairp(tail(ord)) ? head(tail(ord)) : null);
    const blk = xaAirVBlkAt(xaAirFnBlocks(airFn), bid);
    const blbl = (al_at(ctx, 6n)).get(bid);
    const ivinfo = xaAirRaResIvinfo(al_at(ctx, 5n));
    const bsh = xaAirRaIvinfoBlkSpans(ivinfo).get(bid);
    const bstart = ((bsh === null) ? 0n : head(bsh));
    const battrs = xaAirBlkAttrs(blk);
    const alignM = al_at(ctx, 10n);
    const alignRecord = ((alignM === null) ? null : alignM.get(bid));
    const lhAlignP = (
      al_eq(alignRecord, sym("body"))
        ? true
        : (
          (alignRecord === null)
            ? ((!(bid === 0n)) ? (pairp(battrs) ? xaAirVHasAttrP(battrs, "loop-header") : null) : null)
            : null
        )
    );
    const stAl = (al_truthy(lhAlignP) ? xaBeX64Emit([51n], st) : st);
    const st0a = xaBeX64Emit([0n, blbl], stAl);
    const jbl = (((al_len(ctx) > 12n) && (!(al_at(ctx, 12n) === null))) ? (al_at(ctx, 12n)).get(bid) : null);
    const st0 = ((jbl === null) ? st0a : xaBeX64Emit([0n, jbl], st0a));
    const lhTickP = (
      al_truthy(xaCmodSandboxP(nth(2n, st0)))
        ? (
          pairp(battrs)
            ? (
              al_truthy(xaAirVHasAttrP(battrs, "loop-header"))
                ? al_bool((!(al_truthy(xaAirVHasAttrP(xaAirFnAttrs(airFn), "noguard")))))
                : null
            )
            : null
        )
        : null
    );
    const st0b = (al_truthy(lhTickP) ? xaBeX64EmitSbFuelLoop(xaBeX64FrFramelessP(al_at(ctx, 4n)), st0) : st0);
    const handlerP = (pairp(battrs) ? xaAirVHasAttrP(battrs, "handler") : null);
    const st1 = (al_truthy(handlerP) ? xaBeX64EmitHandlerEntry(blk, ctx, st0b) : st0b);
    const insts = xaAirBlkInsts(blk);
    const ni = xaAirVNinsts(insts);
    const origTerm = xaAirBlkTerm(blk);
    const term = xaBeX64NormTermBjoin(origTerm, al_at(ctx, 9n));
    const fromBjoinP = al_bool((!(al_eq(term, origTerm))));
    const fkind = xaBeX64FusibleBrKind(insts, ni, term, al_at(ctx, 8n), airFn, ctx, fromBjoinP);
    const emitN = ((fkind === 2n) ? al_wrap((ni - 2n)) : ((fkind === 1n) ? al_wrap((ni - 1n)) : ni));
    const st2 = xaBeX64LowerBlkInsts(insts, 0n, emitN, bstart, airFn, ctx, st1);
    const st3 = ((fkind === 2n) ? xaBeX64LowerFusedAndBr(bid, xaAirVInstAt(insts, al_wrap((ni - 2n))), xaAirVInstAt(insts, al_wrap((ni - 1n))), term, nextBid, airFn, ctx, st2) : ((fkind === 1n) ? xaBeX64LowerFusedBr(bid, xaAirVInstAt(insts, al_wrap((ni - 1n))), term, nextBid, airFn, ctx, st2) : xaBeX64LowerTerm(bid, term, nextBid, airFn, ctx, st2)));
    return xaBeX64LowerBlksLoop(tail(ord), airFn, ctx, st3);
  }
}

/** Partition the RA block order so non-entry `cold` blocks are deferred after hot blocks to improve I-cache locality. */
function xaBeX64PartitionColdOrderEx(ord, blks, bjoinM, hotAcc, coldAcc) {
  if ((ord === null)) {
    return xaAppendFast(reverse(hotAcc), reverse(coldAcc));
  } else {
    const bid = head(ord);
    const blk = xaAirVBlkAt(blks, bid);
    const coldP = (
      (!(bid === 0n))
        ? al_or(
          (pairp(xaAirBlkAttrs(blk)) ? xaAirVHasAttrP(xaAirBlkAttrs(blk), "cold") : null),
          () => (al_bool((!(bjoinM === null))) && al_bool(bjoinM.has(xaAirBlkName(blk))))
        )
        : null
    );
    if (al_truthy(coldP)) {
      return xaBeX64PartitionColdOrderEx(tail(ord), blks, bjoinM, hotAcc, cons(bid, coldAcc));
    } else {
      return xaBeX64PartitionColdOrderEx(tail(ord), blks, bjoinM, cons(bid, hotAcc), coldAcc);
    }
  }
}

/** Partition RA block order with cold blocks deferred and no boolean-join cold overrides. */
function xaBeX64PartitionColdOrder(ord, blks, hotAcc, coldAcc) {
  return xaBeX64PartitionColdOrderEx(ord, blks, null, hotAcc, coldAcc);
}

/** Pre-allocate a unique `.Lb_*` code label for every block id in the function. */
function xaBeX64AllocBlkLbls(i, n, lblMap, cmod) {
  if ((i >= n)) {
    return cons(lblMap, cmod);
  } else {
    const lp = xaCmodLabel(".Lb_", cmod);
    return xaBeX64AllocBlkLbls(al_wrap((i + 1n)), n, mapPut(lblMap, i, head(lp)), tail(lp));
  }
}

/** Validate that an IR register operand is an integer hardware register index in 0..15. */
function xaBeX64ChkRegP(r) {
  return (numberp(r) && (al_bool((r >= 0n)) && al_bool((r <= 15n))));
}

/** Validate that a condition code string is a legal x86-64 jcc/setcc/cmovcc mnemonic. */
function xaBeX64ChkCcP(cc) {
  return (
    stringp(cc) &&
    (
      al_equal(cc, "o") ||
      (
        al_equal(cc, "no") ||
        (
          al_equal(cc, "b") ||
          (
            al_equal(cc, "ae") ||
            (
              al_equal(cc, "e") ||
              (
                al_equal(cc, "ne") ||
                (
                  al_equal(cc, "be") ||
                  (
                    al_equal(cc, "a") ||
                    (
                      al_equal(cc, "s") ||
                      (
                        al_equal(cc, "ns") ||
                        (al_equal(cc, "l") || (al_equal(cc, "ge") || (al_equal(cc, "le") || al_equal(cc, "g"))))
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
 * Validate one emitted x86-64 IR instruction's opcode range, register indices, imm32 bounds,
 * shift counts, and SIB index legality (rejecting rsp as SIB index).
 */
function xaBeX64ChkOneInst(ins, idx, errs) {
  if ((!pairp(ins))) {
    return cons(("non-pair IR instruction at #" + String(idx)), errs);
  } else {
    const op = head(ins);
    if ((!numberp(op))) {
      return cons(("non-integer opcode at #" + String(idx)), errs);
    } else if (((op < 0n) || (op > 176n) || (op === 146n) || (op === 147n) || (op === 149n))) {
      return cons(("opcode out of range 0..176 at #" + String(idx)), errs);
    } else if ((op === 0n)) {
      if ((nth(1n, ins) === null)) {
        return cons(("missing label name at #" + String(idx)), errs);
      } else {
        return errs;
      }
    } else if (((op === 7n) || (op === 8n) || (op === 9n))) {
      if ((nth(1n, ins) === null)) {
        return cons(("missing jump/call target at #" + String(idx)), errs);
      } else {
        return errs;
      }
    } else if (((op === 5n) || (op === 6n))) {
      if ((al_truthy(xaBeX64ChkCcP(nth(1n, ins))) && (!(nth(2n, ins) === null)))) {
        return errs;
      } else {
        return cons(("invalid jcc operand at #" + String(idx)), errs);
      }
    } else if ((op === 4n)) {
      if ((al_truthy(xaBeX64ChkRegP(nth(1n, ins))) && numberp(nth(2n, ins)))) {
        return errs;
      } else {
        return cons(("invalid mov-ri operand at #" + String(idx)), errs);
      }
    } else if (((op === 10n) ||
      (op === 11n) ||
      (op === 12n) ||
      (op === 13n) ||
      (op === 31n) ||
      (op === 32n) ||
      (op === 33n))) {
      if ((al_truthy(xaBeX64ChkRegP(nth(1n, ins))) &&
        numberp(nth(2n, ins)) &&
        al_truthy(xaBeX64I32Fits(nth(2n, ins))))) {
        return errs;
      } else {
        return cons(("invalid reg-imm32 operand at #" + String(idx)), errs);
      }
    } else if (((op === 34n) || (op === 35n) || (op === 36n) || (op === 137n))) {
      if ((al_truthy(xaBeX64ChkRegP(nth(1n, ins))) &&
        numberp(nth(2n, ins)) &&
        (nth(2n, ins) >= 0n) &&
        (nth(2n, ins) <= 63n))) {
        return errs;
      } else {
        return cons(("invalid shift/rot imm operand at #" + String(idx)), errs);
      }
    } else if (((op === 15n) || (op === 16n))) {
      if ((al_truthy(xaBeX64ChkRegP(nth(1n, ins))) && (!(nth(2n, ins) === null)))) {
        return errs;
      } else {
        return cons(("invalid rip load operand at #" + String(idx)), errs);
      }
    } else if ((op === 17n)) {
      if (((!(nth(1n, ins) === null)) && al_truthy(xaBeX64ChkRegP(nth(2n, ins))))) {
        return errs;
      } else {
        return cons(("invalid rip store operand at #" + String(idx)), errs);
      }
    } else if (((op === 18n) ||
      (op === 19n) ||
      (op === 57n) ||
      (op === 58n) ||
      (op === 59n) ||
      (op === 60n) ||
      (op === 61n) ||
      (op === 62n) ||
      (op === 63n) ||
      (op === 64n) ||
      (op === 65n) ||
      (op === 66n) ||
      (op === 67n) ||
      (op === 138n))) {
      if (al_truthy(xaBeX64ChkRegP(nth(1n, ins)))) {
        return errs;
      } else {
        return cons(("invalid unary/shift reg operand at #" + String(idx)), errs);
      }
    } else if ((op === 20n)) {
      if ((numberp(nth(1n, ins)) && al_truthy(xaBeX64I32Fits(nth(1n, ins))))) {
        return errs;
      } else {
        return cons(("invalid push-i operand at #" + String(idx)), errs);
      }
    } else if ((op === 70n)) {
      if ((al_truthy(xaBeX64ChkRegP(nth(1n, ins))) &&
        numberp(nth(2n, ins)) &&
        al_truthy(xaBeX64I32Fits(nth(2n, ins))))) {
        return errs;
      } else {
        return cons(("invalid mov-rgs operand at #" + String(idx)), errs);
      }
    } else if ((op === 71n)) {
      if ((numberp(nth(1n, ins)) &&
        al_truthy(xaBeX64I32Fits(nth(1n, ins))) &&
        al_truthy(xaBeX64ChkRegP(nth(2n, ins))))) {
        return errs;
      } else {
        return cons(("invalid mov-gsr operand at #" + String(idx)), errs);
      }
    } else if ((op === 77n)) {
      if ((al_truthy(xaBeX64ChkRegP(nth(1n, ins))) &&
        al_truthy(xaBeX64ChkRegP(nth(2n, ins))) &&
        numberp(nth(3n, ins)) &&
        al_truthy(xaBeX64I32Fits(nth(3n, ins))))) {
        return errs;
      } else {
        return cons(("invalid imul-rri operand at #" + String(idx)), errs);
      }
    } else if (((op === 1n) ||
      (op === 22n) ||
      (op === 23n) ||
      (op === 24n) ||
      (op === 25n) ||
      (op === 26n) ||
      (op === 27n) ||
      (op === 28n) ||
      (op === 29n) ||
      (op === 30n) ||
      (op === 37n) ||
      (op === 56n) ||
      (op === 69n) ||
      (op === 78n) ||
      (op === 79n) ||
      (op === 80n) ||
      (op === 82n) ||
      (op === 83n) ||
      (op === 84n) ||
      (op === 85n) ||
      (op === 86n) ||
      (op === 87n) ||
      (op === 88n) ||
      (op === 89n) ||
      (op === 90n) ||
      (op === 91n) ||
      (op === 92n) ||
      (op === 93n) ||
      (op === 94n) ||
      (op === 99n) ||
      (op === 100n) ||
      (op === 101n) ||
      (op === 102n) ||
      (op === 116n) ||
      (op === 117n) ||
      (op === 118n) ||
      (op === 119n) ||
      (op === 132n) ||
      (op === 133n) ||
      (op === 139n) ||
      (op === 163n) ||
      (op === 152n) ||
      (op === 153n) ||
      (op === 154n) ||
      (op === 156n) ||
      (op === 158n) ||
      (op === 159n) ||
      (op === 160n) ||
      (op === 164n) ||
      (op === 165n) ||
      (op === 166n) ||
      (op === 167n) ||
      (op === 168n) ||
      (op === 169n) ||
      (op === 170n) ||
      (op === 173n))) {
      if ((al_truthy(xaBeX64ChkRegP(nth(1n, ins))) && al_truthy(xaBeX64ChkRegP(nth(2n, ins))))) {
        return errs;
      } else {
        return cons(("invalid reg operand at #" + String(idx)), errs);
      }
    } else if (((op === 155n) || (op === 157n))) {
      if ((al_truthy(xaBeX64ChkRegP(nth(1n, ins))) &&
        al_truthy(xaBeX64ChkRegP(nth(2n, ins))) &&
        numberp(nth(3n, ins)) &&
        (nth(3n, ins) >= 0n) &&
        (nth(3n, ins) <= 255n))) {
        return errs;
      } else {
        return cons(("invalid xxi imm8 operand at #" + String(idx)), errs);
      }
    } else if (((op === 2n) ||
      (op === 14n) ||
      (op === 38n) ||
      (op === 81n) ||
      (op === 95n) ||
      (op === 97n) ||
      (op === 114n) ||
      (op === 135n) ||
      (op === 143n) ||
      (op === 106n) ||
      (op === 111n) ||
      (op === 121n) ||
      (op === 126n) ||
      (op === 127n) ||
      (op === 134n) ||
      (op === 171n))) {
      if ((al_truthy(xaBeX64ChkRegP(nth(1n, ins))) &&
        al_truthy(xaBeX64ChkRegP(nth(2n, ins))) &&
        numberp(nth(3n, ins)))) {
        return errs;
      } else {
        return cons(("invalid mem load operand at #" + String(idx)), errs);
      }
    } else if (((op === 3n) ||
      (op === 39n) ||
      (op === 72n) ||
      (op === 73n) ||
      (op === 74n) ||
      (op === 96n) ||
      (op === 98n) ||
      (op === 115n) ||
      (op === 136n) ||
      (op === 144n) ||
      (op === 107n) ||
      (op === 122n) ||
      (op === 128n) ||
      (op === 151n))) {
      if ((al_truthy(xaBeX64ChkRegP(nth(1n, ins))) &&
        numberp(nth(2n, ins)) &&
        al_truthy(xaBeX64ChkRegP(nth(3n, ins))))) {
        return errs;
      } else {
        return cons(("invalid mem store operand at #" + String(idx)), errs);
      }
    } else if ((op === 140n)) {
      if ((al_truthy(xaBeX64ChkCcP(nth(1n, ins))) && al_truthy(xaBeX64ChkRegP(nth(2n, ins))))) {
        return errs;
      } else {
        return cons(("invalid setcc operand at #" + String(idx)), errs);
      }
    } else if ((op === 141n)) {
      if (al_truthy(xaBeX64ChkRegP(nth(1n, ins)))) {
        return errs;
      } else {
        return cons(("invalid movzx-rb operand at #" + String(idx)), errs);
      }
    } else if ((op === 142n)) {
      if ((al_truthy(xaBeX64ChkRegP(nth(1n, ins))) &&
        numberp(nth(2n, ins)) &&
        al_truthy(xaBeX64I32Fits(nth(2n, ins))) &&
        numberp(nth(3n, ins)) &&
        al_truthy(xaBeX64I32Fits(nth(3n, ins))))) {
        return errs;
      } else {
        return cons(("invalid mov-mi64 operand at #" + String(idx)), errs);
      }
    } else if ((op === 145n)) {
      const wty = nth(1n, ins);
      if ((numberp(wty) &&
        ((wty === 8n) || (wty === 16n) || (wty === 32n)) &&
        al_truthy(xaBeX64ChkRegP(nth(2n, ins))) &&
        al_truthy(xaBeX64ChkRegP(nth(3n, ins))))) {
        return errs;
      } else {
        return cons(("invalid movsx-rr operand at #" + String(idx)), errs);
      }
    } else if ((op === 148n)) {
      const sc = nth(4n, ins);
      const dp = nth(5n, ins);
      if ((!(al_truthy(xaBeX64ChkRegP(nth(1n, ins))) &&
        al_truthy(xaBeX64ChkRegP(nth(2n, ins))) &&
        al_truthy(xaBeX64ChkRegP(nth(3n, ins)))))) {
        return cons(("invalid lea-sib reg at #" + String(idx)), errs);
      } else if ((nth(3n, ins) === 4n)) {
        return cons(("illegal rsp lea-sib index at #" + String(idx)), errs);
      } else if ((!(numberp(sc) && (sc >= 0n) && (sc <= 3n) && numberp(dp) && al_truthy(xaBeX64I32Fits(dp))))) {
        return cons(("invalid lea-sib scale/disp at #" + String(idx)), errs);
      } else {
        return errs;
      }
    } else if ((op === 150n)) {
      if ((numberp(nth(1n, ins)) &&
        al_truthy(xaBeX64I32Fits(nth(1n, ins))) &&
        numberp(nth(2n, ins)) &&
        al_truthy(xaBeX64I32Fits(nth(2n, ins))))) {
        return errs;
      } else {
        return cons(("invalid mov-gsi64 operand at #" + String(idx)), errs);
      }
    } else if (((op === 40n) ||
      (op === 41n) ||
      (op === 42n) ||
      (op === 43n) ||
      (op === 44n) ||
      (op === 45n) ||
      (op === 120n))) {
      const idxR = (((op === 41n) || (op === 43n) || (op === 45n)) ? nth(2n, ins) : nth(3n, ins));
      const t4 = tail(tail(tail(tail(ins))));
      if ((!(al_truthy(xaBeX64ChkRegP(nth(1n, ins))) &&
        al_truthy(xaBeX64ChkRegP(nth(2n, ins))) &&
        al_truthy(xaBeX64ChkRegP(nth(3n, ins)))))) {
        return cons(("invalid SIB reg at #" + String(idx)), errs);
      } else if ((idxR === 4n)) {
        return cons(("illegal rsp SIB index at #" + String(idx)), errs);
      } else if ((pairp(t4) && (!(numberp(head(t4)) && al_truthy(xaBeX64I32Fits(head(t4))))))) {
        return cons(("invalid SIB disp at #" + String(idx)), errs);
      } else {
        return errs;
      }
    } else if (((op === 108n) ||
      (op === 109n) ||
      (op === 110n) ||
      (op === 113n) ||
      (op === 123n) ||
      (op === 124n) ||
      (op === 125n) ||
      (op === 129n) ||
      (op === 130n) ||
      (op === 131n) ||
      (op === 161n) ||
      (op === 162n) ||
      (op === 172n) ||
      (op === 174n) ||
      (op === 175n) ||
      (op === 176n))) {
      if ((al_truthy(xaBeX64ChkRegP(nth(1n, ins))) &&
        al_truthy(xaBeX64ChkRegP(nth(2n, ins))) &&
        al_truthy(xaBeX64ChkRegP(nth(3n, ins))))) {
        return errs;
      } else {
        return cons(("invalid 3-reg AVX operand at #" + String(idx)), errs);
      }
    } else if ((op === 112n)) {
      if ((al_truthy(xaBeX64ChkRegP(nth(1n, ins))) &&
        al_truthy(xaBeX64ChkRegP(nth(2n, ins))) &&
        numberp(nth(3n, ins)))) {
        return errs;
      } else {
        return cons(("invalid vextractf128 operand at #" + String(idx)), errs);
      }
    } else if ((op === 76n)) {
      if ((al_truthy(xaBeX64ChkCcP(nth(1n, ins))) &&
        al_truthy(xaBeX64ChkRegP(nth(2n, ins))) &&
        al_truthy(xaBeX64ChkRegP(nth(3n, ins))))) {
        return errs;
      } else {
        return cons(("invalid cmovcc at #" + String(idx)), errs);
      }
    } else {
      return errs;
    }
  }
}

/**
 * Detect an instruction addressing `[rbp - k]` (k > 0); used for frameless retry and post-emission frame checks, so
 * its store list must stay in sync with `xa-be-x64-ins-rbp-below-p` (incl. SHA-NI `movdqu-mx`, opcode 151).
 */
function xaBeX64ChkNegRbpP(ins) {
  if ((!pairp(ins))) {
    return null;
  } else {
    switch (head(ins)) {
      case 2n:
      case 14n:
      case 38n:
      case 81n:
      case 95n:
      case 97n:
      case 106n:
      case 111n:
      case 114n:
      case 121n:
      case 126n:
      case 127n:
      case 134n:
      case 135n:
      case 143n:
      case 171n:
      {
        return (al_equal(nth(2n, ins), 5n) && (numberp(nth(3n, ins)) && al_bool((nth(3n, ins) < 0n))));
      }
      case 3n:
      case 39n:
      case 72n:
      case 73n:
      case 74n:
      case 96n:
      case 98n:
      case 107n:
      case 115n:
      case 122n:
      case 128n:
      case 136n:
      case 142n:
      case 144n:
      case 151n:
      {
        return (al_equal(nth(1n, ins), 5n) && (numberp(nth(2n, ins)) && al_bool((nth(2n, ins) < 0n))));
      }
      case 148n:
      {
        return (al_equal(nth(2n, ins), 5n) && (numberp(nth(5n, ins)) && al_bool((nth(5n, ins) < 0n))));
      }
      case 40n:
      case 42n:
      case 44n:
      case 120n:
      {
        const t4 = tail(tail(tail(tail(ins))));
        return (al_equal(nth(2n, ins), 5n) && (pairp(t4) && (numberp(head(t4)) && al_bool((head(t4) < 0n)))));
      }
      case 41n:
      case 43n:
      case 45n:
      {
        const t4 = tail(tail(tail(tail(ins))));
        return (al_equal(nth(1n, ins), 5n) && (pairp(t4) && (numberp(head(t4)) && al_bool((head(t4) < 0n)))));
      }
      default:
      {
        return null;
      }
    }
  }
}

/** Scan an emitted IR list for any negative `[rbp - k]` access to trigger 2-pass frameless fallback. */
function xaBeX64IrUsesNegRbpP(ir) {
  if ((ir === null)) {
    return null;
  } else if (al_truthy(xaBeX64ChkNegRbpP(head(ir)))) {
    return true;
  } else {
    return xaBeX64IrUsesNegRbpP(tail(ir));
  }
}

/**
 * Single-pass IR scanner verifying per-instruction syntax, stack guard presence, frame prologue,
 * push-i GC header, negative rbp usage, and local label definitions/references.
 */
function xaBeX64ChkScanLoop(xs, idx, hasGuard, hasPushRbp, hasMovRbp, pushIVal, usesNegRbp, definedLbls, refLbls, errs) {
  if ((xs === null)) {
    return [hasGuard, hasPushRbp, hasMovRbp, pushIVal, definedLbls, refLbls, errs, usesNegRbp];
  } else {
    const ins = head(xs);
    const op = (pairp(ins) ? head(ins) : -1n);
    const e1 = xaBeX64ChkOneInst(ins, idx, errs);
    const hg1 = (
      al_truthy(hasGuard)
        ? hasGuard
        : (
          pairp(tail(xs)) &&
          (
            pairp(tail(tail(xs))) &&
            (
              al_equal(ins, [70n, 11n, 504n]) &&
              (
                al_equal(head(tail(xs)), [22n, 4n, 11n]) &&
                al_equal(head(tail(tail(xs))), [5n, "be", "rt_sb_stack_err"])
              )
            )
          )
        )
    );
    const hpr = (al_truthy(hasPushRbp) ? hasPushRbp : al_equal(ins, [18n, 5n]));
    const hmr = (al_truthy(hasMovRbp) ? hasMovRbp : al_equal(ins, [1n, 5n, 4n]));
    const unr = (al_truthy(usesNegRbp) ? usesNegRbp : xaBeX64ChkNegRbpP(ins));
    const piv = (((pushIVal === null) && (op === 20n) && pairp(tail(ins))) ? nth(1n, ins) : pushIVal);
    const dl1 = ((op === 0n) ? mapPut(definedLbls, nth(1n, ins), true) : definedLbls);
    const rl1 = (((op === 7n) || (op === 8n)) ? cons(nth(1n, ins), refLbls) : (((op === 5n) || (op === 6n)) ? cons(nth(2n, ins), refLbls) : refLbls));
    return xaBeX64ChkScanLoop(tail(xs), al_wrap((idx + 1n)), hg1, hpr, hmr, piv, unr, dl1, rl1, e1);
  }
}

/** Verify that every numeric local branch target referenced in the IR has a matching label definition. */
function xaBeX64ChkLocalRefs(refs, definedLbls, errs) {
  if ((refs === null)) {
    return errs;
  } else {
    const lbl = head(refs);
    if ((numberp(lbl) && (!definedLbls.has(lbl)))) {
      return xaBeX64ChkLocalRefs(tail(refs), definedLbls, cons(("undefined local numeric label: " + String(lbl)), errs));
    } else {
      return xaBeX64ChkLocalRefs(tail(refs), definedLbls, errs);
    }
  }
}

/**
 * Run post-emission structural verification on a compiled x86-64 IR function (entry label,
 * stack guard, frameless safety, counted frame header >= n-gc-slots, and resolved local labels).
 */
function xaBeX64CheckIrOpts(x86IrList, countedP, nGcSlots, noguardP) {
  if (((x86IrList === null) || (!pairp(head(x86IrList))) || (!(al_equal(head(head(x86IrList)), 0n))))) {
    return cons(null, ["x86-ir-list must start with (0 fn-lbl)"]);
  } else {
    const sr = xaBeX64ChkScanLoop(x86IrList, 0n, null, null, null, null, null, new Map(), null, null);
    const hasGuard = nth(0n, sr);
    const hasPush = nth(1n, sr);
    const hasMov = nth(2n, sr);
    const pushIVal = nth(3n, sr);
    const defLbls = nth(4n, sr);
    const refLbls = nth(5n, sr);
    const e0 = nth(6n, sr);
    const usesNegRbp = nth(7n, sr);
    const e1 = (
      (al_truthy(noguardP) || al_truthy(hasGuard))
        ? e0
        : cons("missing entry stack guard (gs:[504])", e0)
    );
    const e1b = (
      (al_truthy(usesNegRbp) && (!(al_truthy(hasPush) && al_truthy(hasMov))))
        ? cons("frameless function accesses negative [rbp-k] frame offset", e1)
        : e1
    );
    const e2 = (
      al_truthy(countedP)
        ? ((!(al_truthy(hasPush) && al_truthy(hasMov))) ? cons("counted frame missing push rbp; mov rbp, rsp", e1b) : (((pushIVal === null) || (pushIVal < nGcSlots)) ? cons("counted frame push-i header smaller than n-gc-slots", e1b) : e1b))
        : e1b
    );
    const e3 = xaBeX64ChkLocalRefs(refLbls, defLbls, e2);
    const finalErrs = reverse(e3);
    return cons(al_bool((finalErrs === null)), finalErrs);
  }
}

/**
 * Value of the first push-i of a function's IR (its counted-frame header), or nil. At -O2 a header below n-gc-slots
 * is the xa-gcd-run prologue (running or floor count); the checker then only requires it to cover the saved roots.
 */
function xaBeX64IrFirstPushi(xs) {
  if ((xs === null)) {
    return null;
  } else if ((head(head(xs)) === 20n)) {
    return nth(1n, head(xs));
  } else {
    return xaBeX64IrFirstPushi(tail(xs));
  }
}

/** Run post-emission x86-64 IR verification with stack guard enforcement enabled. */
function xaBeX64CheckIr(x86IrList, countedP, nGcSlots) {
  return xaBeX64CheckIrOpts(x86IrList, countedP, nGcSlots, null);
}

/** Emit prologue, entry parameter setup, and lowered hot+cold blocks into one x86-64 IR instruction list. */
function xaBeX64PeepAlGet(k, al) {
  if ((al === null)) {
    return null;
  } else if ((head(head(al)) === k)) {
    return tail(head(al));
  } else {
    return xaBeX64PeepAlGet(k, tail(al));
  }
}

/** Remove all register-copy cache entries involving GPR `r` as either destination or source. */
function xaBeX64PeepAlDelCopy(r, al, acc) {
  if ((al === null)) {
    return acc;
  } else {
    const p = head(al);
    if (((head(p) === r) || (tail(p) === r))) {
      return xaBeX64PeepAlDelCopy(r, tail(al), acc);
    } else {
      return xaBeX64PeepAlDelCopy(r, tail(al), cons(p, acc));
    }
  }
}

/** Remove all cached `and`-mask facts involving GPR `r` as either result or input register. */
function xaBeX64PeepAlDelAnd(r, al, acc) {
  if ((al === null)) {
    return acc;
  } else {
    const p = head(al);
    if (((head(p) === r) || (head(tail(p)) === r))) {
      return xaBeX64PeepAlDelAnd(r, tail(al), acc);
    } else {
      return xaBeX64PeepAlDelAnd(r, tail(al), cons(p, acc));
    }
  }
}

/** Invalidate stack-slot cache entries whose cached value currently resides in GPR `r`. */
function xaBeX64PeepAlDelSlotReg(r, al, acc) {
  if ((al === null)) {
    return acc;
  } else {
    const p = head(al);
    if ((tail(p) === r)) {
      return xaBeX64PeepAlDelSlotReg(r, tail(al), acc);
    } else {
      return xaBeX64PeepAlDelSlotReg(r, tail(al), cons(p, acc));
    }
  }
}

/** Invalidate the stack-slot cache entry for frame offset `off` after a store to that slot. */
function xaBeX64PeepAlDelSlotOff(off, al, acc) {
  if ((al === null)) {
    return acc;
  } else {
    const p = head(al);
    if ((head(p) === off)) {
      return xaBeX64PeepAlDelSlotOff(off, tail(al), acc);
    } else {
      return xaBeX64PeepAlDelSlotOff(off, tail(al), cons(p, acc));
    }
  }
}

/**
 * Drops leading local labels that no jump references (fallthrough-only block entries) from an IR suffix
 * (`ref-m` is the `(referenced-labels . flag-users)` pair of `xa-be-x64-peep-label-info`).
 */
function xaBeX64PeepSkipUnrefLbls(xs, refM) {
  if ((pairp(xs) &&
    (head(head(xs)) === 0n) &&
    al_truthy(xaBeX64PeepLocalLblP(nth(1n, head(xs)))) &&
    (!(head(refM).has(nth(1n, head(xs))))))) {
    return xaBeX64PeepSkipUnrefLbls(tail(xs), refM);
  } else {
    return xs;
  }
}

/** Return true if `lbl` is a function-local label (numeric ID or `.L`-prefixed string). */
function xaBeX64PeepLocalLblP(lbl) {
  return (
    numberp(lbl) ||
    (
      stringp(lbl) &&
      (
        al_bool((al_len(lbl) >= 2n)) &&
        (al_bool((al_at(lbl, 0n) === 46n)) && al_bool((al_at(lbl, 1n) === 76n)))
      )
    )
  );
}

/**
 * Single-pass IR label scan collecting referenced labels (`ref-m`), flag-discarding label entries (`flag-m`),
 * backward/indirect targets (`back-m`), and uniform jump-predecessor store/copy invariants (`pre-slot-m`/`pre-copy-m`)
 * so cold-stub merges can still prove `[rbp+off]==reg` or `d==s` across all incoming edges.
 */
function xaBeX64PeepLabelInfoR2(xs, refM, flagM, seen, backM, preSlotM, preCopyM, prevIns) {
  if ((xs === null)) {
    return [refM, flagM, backM, preSlotM, preCopyM];
  } else {
    const ins = head(xs);
    const op = head(ins);
    switch (op) {
      case 0n:
      {
        const l = nth(1n, ins);
        return xaBeX64PeepLabelInfoR2(tail(xs), refM, (al_truthy(xaBeX64PeepFlagsDeadNextP(tail(xs), null, 8n)) ? mapPut(flagM, l, true) : flagM), mapPut(seen, l, true), backM, preSlotM, preCopyM, null);
      }
      case 51n:
      {
        return xaBeX64PeepLabelInfoR2(tail(xs), refM, flagM, seen, backM, preSlotM, preCopyM, prevIns);
      }
      case 5n:
      case 6n:
      {
        const l = nth(2n, ins);
        return xaBeX64PeepLabelInfoR2(tail(xs), (refM.has(l) ? refM : mapPut(refM, l, true)), flagM, seen, (seen.has(l) ? mapPut(backM, l, true) : backM), mapPut(preSlotM, l, sym("bad")), mapPut(preCopyM, l, sym("bad")), null);
      }
      case 7n:
      case 8n:
      {
        const l = nth(1n, ins);
        const ps = (
          (pairp(prevIns) &&
            (head(prevIns) === 3n) &&
            (nth(1n, prevIns) === 5n) &&
            (nth(2n, prevIns) < 0n) &&
            (!(nth(3n, prevIns) === 5n)))
            ? cons(nth(2n, prevIns), nth(3n, prevIns))
            : null
        );
        const psm1 = ((ps === null) ? mapPut(preSlotM, l, sym("bad")) : ((!preSlotM.has(l)) ? mapPut(preSlotM, l, ps) : (al_equal(preSlotM.get(l), ps) ? preSlotM : mapPut(preSlotM, l, sym("bad")))));
        const pc = (
          (pairp(prevIns) &&
            (head(prevIns) === 1n) &&
            al_truthy((() => {
              const d = nth(1n, prevIns);
              const s = nth(2n, prevIns);
              return (
                al_bool((!(d === s))) &&
                (
                  al_bool((!(d === 4n))) &&
                  (al_bool((!(d === 5n))) && (al_bool((!(s === 4n))) && al_bool((!(s === 5n)))))
                )
              );
            })()))
            ? cons(nth(1n, prevIns), nth(2n, prevIns))
            : null
        );
        const pcm1 = ((pc === null) ? mapPut(preCopyM, l, sym("bad")) : ((!preCopyM.has(l)) ? mapPut(preCopyM, l, pc) : (al_equal(preCopyM.get(l), pc) ? preCopyM : mapPut(preCopyM, l, sym("bad")))));
        return xaBeX64PeepLabelInfoR2(tail(xs), (refM.has(l) ? refM : mapPut(refM, l, true)), flagM, seen, (seen.has(l) ? mapPut(backM, l, true) : backM), psm1, pcm1, null);
      }
      case 15n:
      case 16n:
      {
        const l = nth(2n, ins);
        return xaBeX64PeepLabelInfoR2(tail(xs), (refM.has(l) ? refM : mapPut(refM, l, true)), flagM, seen, mapPut(backM, l, true), mapPut(preSlotM, l, sym("bad")), mapPut(preCopyM, l, sym("bad")), null);
      }
      case 17n:
      case 47n:
      {
        const l = nth(1n, ins);
        return xaBeX64PeepLabelInfoR2(tail(xs), (refM.has(l) ? refM : mapPut(refM, l, true)), flagM, seen, mapPut(backM, l, true), mapPut(preSlotM, l, sym("bad")), mapPut(preCopyM, l, sym("bad")), null);
      }
      default:
      {
        return xaBeX64PeepLabelInfoR2(tail(xs), refM, flagM, seen, backM, preSlotM, preCopyM, ins);
      }
    }
  }
}

/**
 * Single-pass IR label scan collecting referenced labels, flag-discarding label entries, and backward/indirect
 * targets (`back-m`), returning `(list ref-m flag-m back-m)` so forward-only labels can safely intersect `copy-m`.
 */
function xaBeX64PeepLabelInfoEx(xs, refM, flagM, seen, backM) {
  const r = xaBeX64PeepLabelInfoR2(xs, refM, flagM, seen, backM, new Map(), new Map(), null);
  return [nth(0n, r), nth(1n, r), nth(2n, r)];
}

/** Collect referenced labels and independently prove which label entries discard incoming flags. */
function xaBeX64PeepLabelInfo(xs, refM, flagM) {
  const r = xaBeX64PeepLabelInfoEx(xs, refM, flagM, new Map(), new Map());
  return cons(nth(0n, r), nth(1n, r));
}

/** Follow copy-m chains (max 4 hops) to find the canonical GPR holding the same value as r. */
function xaBeX64PeepCopyRoot(r, copyM, fuel) {
  if (((copyM === null) || (fuel <= 0n))) {
    return r;
  } else {
    const hit = xaBeX64PeepAlGet(r, copyM);
    if ((hit === null)) {
      return r;
    } else {
      return xaBeX64PeepCopyRoot(hit, copyM, al_wrap((fuel - 1n)));
    }
  }
}

/**
 * Substitute READ-ONLY GPR source operands of `ins` using `copy-m` so redundant copies become dead.
 * Never substitutes into destination/RMW operands, never places rsp/r12 in a SIB index, never substitutes rbp
 * (copy-m excludes rsp/rbp), and never rewrites `mov-ripr` to source r11 (far JIT invariant).
 */
function xaBeX64PeepSubstIns(ins, copyM) {
  if ((copyM === null)) {
    return ins;
  } else {
    const op = head(ins);
    switch (op) {
      case 1n:
      {
        const d = nth(1n, ins);
        const s = nth(2n, ins);
        const s1 = xaBeX64PeepCopyRoot(s, copyM, 4n);
        if ((s1 === s)) {
          return ins;
        } else {
          return [1n, d, s1];
        }
      }
      case 10n:
      case 13n:
      {
        const r = nth(1n, ins);
        const r1 = xaBeX64PeepCopyRoot(r, copyM, 4n);
        if ((r1 === r)) {
          return ins;
        } else {
          return [op, r1, nth(2n, ins)];
        }
      }
      case 22n:
      case 28n:
      {
        const a = nth(1n, ins);
        const b = nth(2n, ins);
        const a1 = xaBeX64PeepCopyRoot(a, copyM, 4n);
        const b1 = xaBeX64PeepCopyRoot(b, copyM, 4n);
        if (((a1 === a) && (b1 === b))) {
          return ins;
        } else {
          return [op, a1, b1];
        }
      }
      case 2n:
      case 14n:
      case 38n:
      case 135n:
      case 143n:
      {
        const b = nth(2n, ins);
        const b1 = ((b === 5n) ? 5n : xaBeX64PeepCopyRoot(b, copyM, 4n));
        if ((b1 === b)) {
          return ins;
        } else {
          return [op, nth(1n, ins), b1, nth(3n, ins)];
        }
      }
      case 3n:
      case 39n:
      case 136n:
      case 144n:
      {
        const b = nth(1n, ins);
        const v = nth(3n, ins);
        const b1 = ((b === 5n) ? 5n : xaBeX64PeepCopyRoot(b, copyM, 4n));
        const v1 = xaBeX64PeepCopyRoot(v, copyM, 4n);
        if (((b1 === b) && (v1 === v))) {
          return ins;
        } else {
          return [op, b1, nth(2n, ins), v1];
        }
      }
      case 148n:
      {
        const b = nth(2n, ins);
        const idx = nth(3n, ins);
        const b1 = ((b === 5n) ? 5n : xaBeX64PeepCopyRoot(b, copyM, 4n));
        const i0 = xaBeX64PeepCopyRoot(idx, copyM, 4n);
        const i1 = (((i0 & 7n) === 4n) ? idx : i0);
        if (((b1 === b) && (i1 === idx))) {
          return ins;
        } else {
          return [148n, nth(1n, ins), b1, i1, nth(4n, ins), nth(5n, ins)];
        }
      }
      case 40n:
      case 42n:
      case 44n:
      case 120n:
      {
        const b = nth(2n, ins);
        const idx = nth(3n, ins);
        const b1 = ((b === 5n) ? 5n : xaBeX64PeepCopyRoot(b, copyM, 4n));
        const i0 = xaBeX64PeepCopyRoot(idx, copyM, 4n);
        const i1 = (((i0 & 7n) === 4n) ? idx : i0);
        if (((b1 === b) && (i1 === idx))) {
          return ins;
        } else {
          const t4 = tail(tail(tail(tail(ins))));
          if (pairp(t4)) {
            return [op, nth(1n, ins), b1, i1, head(t4)];
          } else {
            return [op, nth(1n, ins), b1, i1];
          }
        }
      }
      case 41n:
      case 43n:
      case 45n:
      {
        const b = nth(1n, ins);
        const idx = nth(2n, ins);
        const v = nth(3n, ins);
        const b1 = ((b === 5n) ? 5n : xaBeX64PeepCopyRoot(b, copyM, 4n));
        const i0 = xaBeX64PeepCopyRoot(idx, copyM, 4n);
        const i1 = (((i0 & 7n) === 4n) ? idx : i0);
        const v1 = xaBeX64PeepCopyRoot(v, copyM, 4n);
        if (((b1 === b) && (i1 === idx) && (v1 === v))) {
          return ins;
        } else {
          const t4 = tail(tail(tail(tail(ins))));
          if (pairp(t4)) {
            return [op, b1, i1, v1, head(t4)];
          } else {
            return [op, b1, i1, v1];
          }
        }
      }
      case 23n:
      case 24n:
      case 25n:
      case 26n:
      case 27n:
      case 37n:
      case 56n:
      case 69n:
      case 78n:
      case 79n:
      case 92n:
      case 139n:
      {
        const d = nth(1n, ins);
        const s = nth(2n, ins);
        if (((op === 27n) && (d === s))) {
          return ins;
        } else {
          const s1 = xaBeX64PeepCopyRoot(s, copyM, 4n);
          if ((s1 === s)) {
            return ins;
          } else {
            return [op, d, s1];
          }
        }
      }
      case 77n:
      {
        const s = nth(2n, ins);
        const s1 = xaBeX64PeepCopyRoot(s, copyM, 4n);
        if ((s1 === s)) {
          return ins;
        } else {
          return [77n, nth(1n, ins), s1, nth(3n, ins)];
        }
      }
      case 76n:
      {
        const s = nth(3n, ins);
        const s1 = xaBeX64PeepCopyRoot(s, copyM, 4n);
        if ((s1 === s)) {
          return ins;
        } else {
          return [76n, nth(1n, ins), nth(2n, ins), s1];
        }
      }
      case 145n:
      {
        const s = nth(3n, ins);
        const s1 = xaBeX64PeepCopyRoot(s, copyM, 4n);
        if ((s1 === s)) {
          return ins;
        } else {
          return [145n, nth(1n, ins), nth(2n, ins), s1];
        }
      }
      case 71n:
      {
        const v = nth(2n, ins);
        const v1 = xaBeX64PeepCopyRoot(v, copyM, 4n);
        if ((v1 === v)) {
          return ins;
        } else {
          return [71n, nth(1n, ins), v1];
        }
      }
      case 17n:
      {
        const v = nth(2n, ins);
        const v0 = xaBeX64PeepCopyRoot(v, copyM, 4n);
        const v1 = ((v0 === 11n) ? v : v0);
        if ((v1 === v)) {
          return ins;
        } else {
          return [17n, nth(1n, ins), v1];
        }
      }
      default:
      {
        return ins;
      }
    }
  }
}

/**
 * Preserve non-logic `last-flags` (`cmp-ri`/`cmp-rr`/`test-ri`/`test-rr`) across flag-free defs that do not modify
 * any compared register; `'logic` is invalidated to preserve existing `test`-after-`mov` expectations.
 */
function xaBeX64PeepFlagsOnDef(lastFlags, d) {
  if (((lastFlags === null) || al_eq(head(lastFlags), sym("logic")))) {
    return null;
  } else {
    const tag = head(lastFlags);
    if ((al_eq(tag, sym("cmp-ri")) || al_eq(tag, sym("test-ri")))) {
      if ((nth(1n, lastFlags) === d)) {
        return null;
      } else {
        return lastFlags;
      }
    } else if ((al_eq(tag, sym("cmp-rr")) || al_eq(tag, sym("test-rr")))) {
      if (((nth(1n, lastFlags) === d) || (nth(2n, lastFlags) === d))) {
        return null;
      } else {
        return lastFlags;
      }
    } else {
      return null;
    }
  }
}

/**
 * Recognize complete arithmetic flag overwrites and AIR ABI calls/returns/indirect tailcalls, which pass no flags.
 * Return true if `op` overwrites RFLAGS without reading it (O(1) jump-table dispatch).
 */
function xaBeX64PeepFlagSinkP(op) {
  switch (op) {
    case 9n:
    case 10n:
    case 11n:
    case 12n:
    case 13n:
    case 21n:
    case 22n:
    case 23n:
    case 24n:
    case 25n:
    case 26n:
    case 27n:
    case 28n:
    case 31n:
    case 32n:
    case 33n:
    case 59n:
    case 60n:
    case 69n:
    case 91n:
    case 163n:
    {
      return true;
    }
    default:
    {
      return null;
    }
  }
}

/** Allow straight-line copies and address calculations between a zero and its flag overwrite. */
function xaBeX64PeepFlagTranspP(op) {
  switch (op) {
    case 0n:
    case 1n:
    case 2n:
    case 3n:
    case 4n:
    case 14n:
    case 15n:
    case 16n:
    case 17n:
    case 18n:
    case 19n:
    case 20n:
    case 38n:
    case 39n:
    case 40n:
    case 41n:
    case 42n:
    case 43n:
    case 44n:
    case 45n:
    case 51n:
    case 56n:
    case 70n:
    case 71n:
    case 79n:
    case 80n:
    case 81n:
    case 92n:
    case 93n:
    case 94n:
    case 95n:
    case 96n:
    case 97n:
    case 98n:
    case 114n:
    case 115n:
    case 120n:
    case 135n:
    case 136n:
    case 141n:
    case 142n:
    case 143n:
    case 144n:
    case 145n:
    case 148n:
    case 150n:
    case 151n:
    case 152n:
    {
      return true;
    }
    default:
    {
      return null;
    }
  }
}

/** Look through a bounded run of transparent instructions or to a separately proven jump target or non-local tailcall. */
function xaBeX64PeepFlagsDeadNextP(rest, flagM, fuel) {
  if (((rest === null) || (fuel <= 0n))) {
    return null;
  } else {
    const ins = head(rest);
    const op = head(ins);
    if (al_truthy(xaBeX64PeepFlagSinkP(op))) {
      return al_bool((!al_truthy(xaPeepNopP(ins))));
    } else if (((op === 7n) || (op === 8n))) {
      const tgt = nth(1n, ins);
      return (
        al_bool((!al_truthy(xaBeX64PeepLocalLblP(tgt)))) ||
        (al_bool((!(flagM === null))) && al_bool(flagM.has(tgt)))
      );
    } else if (al_truthy(xaBeX64PeepFlagTranspP(op))) {
      return xaBeX64PeepFlagsDeadNextP(tail(rest), flagM, al_wrap((fuel - 1n)));
    } else {
      return null;
    }
  }
}

/** Check whether target-lbl appears among consecutive leading labels or align16 NOPs of xs. */
function xaBeX64PeepLeadingLblP(xs, targetLbl) {
  if ((xs === null)) {
    return null;
  } else {
    const ins = head(xs);
    const op = head(ins);
    if ((op === 0n)) {
      if (al_equal(nth(1n, ins), targetLbl)) {
        return true;
      } else {
        return xaBeX64PeepLeadingLblP(tail(xs), targetLbl);
      }
    } else if ((op === 51n)) {
      return xaBeX64PeepLeadingLblP(tail(xs), targetLbl);
    } else {
      return null;
    }
  }
}

/** Strictly check whether ins1 unconditionally overwrites GPR d without reading d. */
function xaBeX64PeepOverwritesGprP(ins1, d) {
  const op1 = head(ins1);
  if ((op1 === 1n)) {
    return (al_bool((nth(1n, ins1) === d)) && al_bool((!(nth(2n, ins1) === d))));
  } else if ((op1 === 4n)) {
    return al_bool((nth(1n, ins1) === d));
  } else if ((op1 === 2n)) {
    return (al_bool((nth(1n, ins1) === d)) && al_bool((!(nth(2n, ins1) === d))));
  } else if ((op1 === 14n)) {
    return (al_bool((nth(1n, ins1) === d)) && al_bool((!(nth(2n, ins1) === d))));
  } else if (((op1 === 27n) || (op1 === 163n))) {
    return (al_bool((nth(1n, ins1) === d)) && al_bool((nth(2n, ins1) === d)));
  } else {
    return null;
  }
}

/** Clean up fallthrough jmp/jcc or jcc-over-jmp at the tail of acc immediately before label lbl. */
function xaBeX64PeepTrimAccLbl(acc, lbl) {
  if ((acc === null)) {
    return acc;
  } else {
    const p0 = head(acc);
    const op0 = head(p0);
    if (((op0 === 7n) && al_equal(nth(1n, p0), lbl))) {
      return xaBeX64PeepTrimAccLbl(tail(acc), lbl);
    } else if (((op0 === 5n) && al_equal(nth(2n, p0), lbl))) {
      return xaBeX64PeepTrimAccLbl(tail(acc), lbl);
    } else if (((op0 === 7n) &&
      pairp(tail(acc)) &&
      (head(head(tail(acc))) === 5n) &&
      al_equal(nth(2n, head(tail(acc))), lbl) &&
      al_truthy(xaBeX64PeepLocalLblP(nth(1n, p0))))) {
      return cons([5n, xaBeX64InvertCc(nth(1n, head(tail(acc)))), nth(1n, p0)], tail(tail(acc)));
    } else {
      return acc;
    }
  }
}

/** Return true if `op` defines a single destination GPR in operand slot 1 (O(1) jump-table dispatch). */
function xaBeX64PeepSingleGprDefP(op) {
  switch (op) {
    case 1n:
    case 2n:
    case 4n:
    case 11n:
    case 12n:
    case 14n:
    case 15n:
    case 16n:
    case 23n:
    case 24n:
    case 25n:
    case 26n:
    case 27n:
    case 29n:
    case 30n:
    case 31n:
    case 32n:
    case 33n:
    case 34n:
    case 35n:
    case 36n:
    case 37n:
    case 38n:
    case 40n:
    case 42n:
    case 44n:
    case 56n:
    case 57n:
    case 58n:
    case 61n:
    case 62n:
    case 67n:
    case 69n:
    case 70n:
    case 77n:
    case 78n:
    case 80n:
    case 84n:
    case 93n:
    case 120n:
    case 132n:
    case 135n:
    case 137n:
    case 138n:
    case 139n:
    case 141n:
    case 143n:
    case 148n:
    {
      return true;
    }
    default:
    {
      return null;
    }
  }
}

/** Return true if an x86-64 IR opcode is a bitwise logic op (`and`/`or`/`xor` reg or imm) that sets ZF/SF on its result. */
function xaBeX64PeepLogicOpP(op) {
  return (
    al_bool((op === 25n)) ||
    (
      al_bool((op === 26n)) ||
      (
        al_bool((op === 27n)) ||
        (al_bool((op === 31n)) || (al_bool((op === 32n)) || al_bool((op === 33n))))
      )
    )
  );
}

/** Return true if an x86-64 IR opcode is an `add`/`sub` reg or imm op that sets flags on its result. */
function xaBeX64PeepAddsubOpP(op) {
  return (
    al_bool((op === 11n)) ||
    (al_bool((op === 12n)) || (al_bool((op === 23n)) || al_bool((op === 24n))))
  );
}

/** Fold `(14 r base disp)` + load OR scale-0 `lea-sib` consuming `r` and overwriting `r`. */
function xaBeX64PeepFoldLeaLoad(ins, ins1) {
  const r = nth(1n, ins);
  const base = nth(2n, ins);
  const disp = nth(3n, ins);
  const op1 = head(ins1);
  if ((((op1 === 40n) || (op1 === 42n) || (op1 === 44n) || (op1 === 120n)) &&
    (nth(1n, ins1) === r) &&
    (nth(2n, ins1) === r) &&
    (!(nth(3n, ins1) === r)) &&
    al_truthy(xaBeX64SibRegsOkP(base, nth(3n, ins1))))) {
    const t4 = tail(tail(tail(tail(ins1))));
    const disp2 = (pairp(t4) ? head(t4) : 0n);
    const sum_2 = (disp + disp2);
    if ((al_truthy(xaBeX64I32Fits(sum_2)) && (!((base === 5n) && (sum_2 < 0n))))) {
      if ((sum_2 === 0n)) {
        return [op1, r, base, nth(3n, ins1)];
      } else {
        return [op1, r, base, nth(3n, ins1), sum_2];
      }
    } else {
      return null;
    }
  } else if ((((op1 === 2n) || (op1 === 38n) || (op1 === 135n) || (op1 === 143n)) &&
    (nth(1n, ins1) === r) &&
    (nth(2n, ins1) === r))) {
    const sum_2 = (disp + nth(3n, ins1));
    if ((al_truthy(xaBeX64I32Fits(sum_2)) && (!((base === 5n) && (sum_2 < 0n))))) {
      return [op1, r, base, sum_2];
    } else {
      return null;
    }
  } else if (((op1 === 148n) && (nth(1n, ins1) === r) && (nth(4n, ins1) === 0n))) {
    const b2 = nth(2n, ins1);
    const i2 = nth(3n, ins1);
    const sum_2 = (disp + nth(5n, ins1));
    if ((!al_truthy(xaBeX64I32Fits(sum_2)))) {
      return null;
    } else if (((i2 === r) && (!(b2 === r)) && (!((base & 7n) === 4n)) && (!((b2 === 5n) && (sum_2 < 0n))))) {
      return [148n, r, b2, base, 0n, sum_2];
    } else if (((b2 === r) && (!(i2 === r)) && (!((i2 & 7n) === 4n)) && (!((base === 5n) && (sum_2 < 0n))))) {
      return [148n, r, base, i2, 0n, sum_2];
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/** Retarget an address calculation copied back to its base when the next instruction kills the temporary. */
function xaBeX64PeepFoldLeaCopy(ins, rest) {
  const mv = head(rest);
  const tmp = nth(1n, ins);
  const base = nth(2n, ins);
  if (((head(mv) === 1n) &&
    (nth(1n, mv) === base) &&
    (nth(2n, mv) === tmp) &&
    (!(base === tmp)) &&
    (!((base === 4n) || (base === 5n) || (tmp === 4n) || (tmp === 5n))) &&
    pairp(tail(rest)))) {
    const kill = head(tail(rest));
    const kOp = head(kill);
    if ((((kOp === 1n) || (kOp === 4n) || (kOp === 14n)) &&
      (nth(1n, kill) === tmp) &&
      ((kOp === 4n) || (!(nth(2n, kill) === tmp))))) {
      return [14n, base, base, nth(3n, ins)];
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/** Intersect two alists keyed by integer, keeping only exact `(k . v)` pairs equal in both (`copy-m`/`slot-m`/`const-m`). */
function xaBeX64PeepAlIsect(a1, a2, acc) {
  if (((a1 === null) || (a2 === null))) {
    return acc;
  } else {
    const p = head(a1);
    const hit = xaBeX64PeepAlGet(head(p), a2);
    if (((!(hit === null)) && al_equal(hit, tail(p)))) {
      return xaBeX64PeepAlIsect(tail(a1), a2, cons(p, acc));
    } else {
      return xaBeX64PeepAlIsect(tail(a1), a2, acc);
    }
  }
}

/** Intersect two `copy-m` alists, keeping only exact `(dst . src)` register equalities present in both. */
function xaBeX64PeepCopyIsect(cm1, cm2, acc) {
  return xaBeX64PeepAlIsect(cm1, cm2, acc);
}

/** Extract the back-edge map from `cfg-m` (either a bare map/nil or a `#(back-m pre-slot-m pre-copy-m ref0)` vector). */
function xaBeX64PeepCfgBm(cfg) {
  if (vecp(cfg)) {
    return al_vec_ref(cfg, 0n);
  } else {
    return cfg;
  }
}

/** Record `(list copy-m slot-m const-m)` along a forward local edge to `tgt` into `edge-cm` (intersecting on join). */
function xaBeX64PeepRecordEdgeEx(tgt, copyM, slotM, constM, backM, edgeCm) {
  const bm = xaBeX64PeepCfgBm(backM);
  if (((bm === null) || (!al_truthy(xaBeX64PeepLocalLblP(tgt))) || bm.has(tgt))) {
    return edgeCm;
  } else if (edgeCm.has(tgt)) {
    const prev = edgeCm.get(tgt);
    return mapPut(edgeCm, tgt, [
      xaBeX64PeepAlIsect(nth(0n, prev), copyM, null),
      xaBeX64PeepAlIsect(nth(1n, prev), slotM, null),
      xaBeX64PeepAlIsect(nth(2n, prev), constM, null)
    ]);
  } else {
    return mapPut(edgeCm, tgt, [copyM, slotM, constM]);
  }
}

/** Backwards-compatible forward-edge recorder carrying `copy-m` only. */
function xaBeX64PeepRecordEdge(tgt, copyM, backM, edgeCm) {
  return xaBeX64PeepRecordEdgeEx(tgt, copyM, null, null, backM, edgeCm);
}

/** Remove any constant-reg binding for `r` from `const-m`. */
function xaBeX64PeepAlDelConst(r, al, acc) {
  if ((al === null)) {
    return acc;
  } else {
    const p = head(al);
    if ((head(p) === r)) {
      return xaBeX64PeepAlDelConst(r, tail(al), acc);
    } else {
      return xaBeX64PeepAlDelConst(r, tail(al), cons(p, acc));
    }
  }
}

/** Fold `(148 r base idx sc disp)` (`lea-sib`) + following load `(2/38/135 r r disp2)` into one direct SIB load. */
function xaBeX64PeepFoldLeasibLoad(ins, ins1) {
  const r = nth(1n, ins);
  const base = nth(2n, ins);
  const idx = nth(3n, ins);
  const sc = nth(4n, ins);
  const disp = nth(5n, ins);
  const op1 = head(ins1);
  const sop = (((op1 === 2n) && (sc === 3n)) ? 44n : (((op1 === 135n) && (sc === 2n)) ? 42n : (((op1 === 38n) && (sc === 0n)) ? 40n : 0n)));
  if (((!(sop === 0n)) &&
    (nth(1n, ins1) === r) &&
    (nth(2n, ins1) === r) &&
    al_truthy(xaBeX64SibRegsOkP(base, idx)))) {
    const sum_2 = (disp + nth(3n, ins1));
    if ((al_truthy(xaBeX64I32Fits(sum_2)) && (!((base === 5n) && (sum_2 < 0n))))) {
      if ((sum_2 === 0n)) {
        return [sop, r, base, idx];
      } else {
        return [sop, r, base, idx, sum_2];
      }
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/**
 * Forward streaming x86-64 peephole with constant-reg propagation (`const-m`), copy propagation (including
 * exact intersection across forward-only local CFG edges via `back-m`/`edge-cm`), redundant cmp/test/mov/reload/store
 * elimination, 3-op mov+add/lea+add -> lea/lea-sib, lea-sib+load -> SIB load, lea-rip+mov-rm -> mov-rrip, and branch cleanup.
 */
function xaBeX64PeepRunEx(xs, refM, safeSlotMin, hasJtblP, copyM, andM, slotM, constM, lastFlags, backM, edgeCm, acc) {
  if ((xs === null)) {
    return reverse(acc);
  } else {
    const ins0 = head(xs);
    const ins = xaBeX64PeepSubstIns(ins0, copyM);
    const r1 = tail(xs);
    const op = head(ins);
    switch (op) {
      case 0n:
      {
        const lbl = nth(1n, ins);
        const fallP = (
          pairp(acc)
            ? (() => {
              const pop = head(head(acc));
              return al_bool((!((pop === 7n) || (pop === 8n) || (pop === 21n) || (pop === 60n))));
            })()
            : null
        );
        const acc1 = xaBeX64PeepTrimAccLbl(acc, lbl);
        const bm = xaBeX64PeepCfgBm(backM);
        if (((!al_truthy(hasJtblP)) && al_truthy(xaBeX64PeepLocalLblP(lbl)) && (!head(refM).has(lbl)))) {
          return xaBeX64PeepRunEx(r1, refM, safeSlotMin, hasJtblP, copyM, andM, slotM, constM, lastFlags, backM, edgeCm, cons(ins, acc1));
        } else if (((!(bm === null)) && (!bm.has(lbl)) && al_truthy(xaBeX64PeepLocalLblP(lbl)) && edgeCm.has(lbl))) {
          const ec = edgeCm.get(lbl);
          const ecCm = nth(0n, ec);
          const ecSm = nth(1n, ec);
          const ecKm = nth(2n, ec);
          const cmIn = (al_truthy(fallP) ? xaBeX64PeepAlIsect(copyM, ecCm, null) : ecCm);
          const smIn = (al_truthy(fallP) ? xaBeX64PeepAlIsect(slotM, ecSm, null) : ecSm);
          const kmIn = (al_truthy(fallP) ? xaBeX64PeepAlIsect(constM, ecKm, null) : ecKm);
          return xaBeX64PeepRunEx(r1, refM, safeSlotMin, hasJtblP, cmIn, null, smIn, kmIn, null, backM, edgeCm, cons(ins, acc1));
        } else if ((vecp(backM) && al_truthy(xaBeX64PeepLocalLblP(lbl)) && (!(al_vec_ref(backM, 3n)).has(lbl)))) {
          const psm = al_vec_ref(backM, 1n);
          const pcm = al_vec_ref(backM, 2n);
          const ps = psm.get(lbl);
          const smIn = (
            (pairp(ps) &&
              (head(ps) >= safeSlotMin) &&
              ((!al_truthy(fallP)) ||
                al_truthy((() => {
                  const h = xaBeX64PeepAlGet(head(ps), slotM);
                  return (al_bool((!(h === null))) && al_bool((h === tail(ps))));
                })())))
              ? [ps]
              : null
          );
          const pc = pcm.get(lbl);
          const cmIn = (
            (pairp(pc) &&
              ((!al_truthy(fallP)) ||
                al_truthy((() => {
                  const h1 = xaBeX64PeepAlGet(head(pc), copyM);
                  const h2 = xaBeX64PeepAlGet(tail(pc), copyM);
                  return (
                    (al_bool((!(h1 === null))) && al_bool((h1 === tail(pc)))) ||
                    (al_bool((!(h2 === null))) && al_bool((h2 === head(pc))))
                  );
                })())))
              ? [pc]
              : null
          );
          return xaBeX64PeepRunEx(r1, refM, safeSlotMin, hasJtblP, cmIn, null, smIn, null, null, backM, edgeCm, cons(ins, acc1));
        } else {
          return xaBeX64PeepRunEx(r1, refM, safeSlotMin, hasJtblP, null, null, null, null, null, backM, edgeCm, cons(ins, acc1));
        }
      }
      case 51n:
      {
        return xaBeX64PeepRunEx(r1, refM, safeSlotMin, hasJtblP, copyM, andM, slotM, constM, lastFlags, backM, edgeCm, cons(ins, acc));
      }
      case 1n:
      {
        const d = nth(1n, ins);
        const s = nth(2n, ins);
        const sc = ((constM === null) ? null : xaBeX64PeepAlGet(s, constM));
        const fcl = (
          (pairp(r1) && (!(d === 4n)) && (!(d === 5n)) && (!(d === s)))
            ? xaBeX64PeepFoldLeaLoad([14n, d, s, 0n], head(r1))
            : null
        );
        if ((d === s)) {
          return xaBeX64PeepRunEx(r1, refM, safeSlotMin, hasJtblP, copyM, andM, slotM, constM, lastFlags, backM, edgeCm, acc);
        } else if ((!(fcl === null))) {
          return xaBeX64PeepRunEx(cons(fcl, tail(r1)), refM, safeSlotMin, hasJtblP, copyM, andM, slotM, constM, lastFlags, backM, edgeCm, acc);
        } else if (((!(d === 4n)) &&
          (!(d === 5n)) &&
          pairp(r1) &&
          al_truthy(xaBeX64PeepOverwritesGprP(head(r1), d)))) {
          return xaBeX64PeepRunEx(r1, refM, safeSlotMin, hasJtblP, copyM, andM, slotM, constM, lastFlags, backM, edgeCm, acc);
        } else if ((pairp(r1) && (head(head(r1)) === 31n) && (nth(1n, head(r1)) === d))) {
          const ins1 = head(r1);
          const imm = nth(2n, ins1);
          const r2 = tail(r1);
          const curAnd = ((andM === null) ? null : xaBeX64PeepAlGet(d, andM));
          const nextCmpP = (
            (!(curAnd === null))
              ? (
                (head(curAnd) === s)
                  ? (
                    (tail(curAnd) === imm)
                      ? (
                        pairp(r2)
                          ? (() => {
                            const op2 = head(head(r2));
                            return (
                              (al_bool((op2 === 10n)) && al_bool((nth(1n, head(r2)) === d))) ||
                              (
                                al_bool((op2 === 22n)) &&
                                (al_bool((nth(1n, head(r2)) === d)) || al_bool((nth(2n, head(r2)) === d)))
                              )
                            );
                          })()
                          : null
                      )
                      : null
                  )
                  : null
              )
              : null
          );
          if (al_truthy(nextCmpP)) {
            return xaBeX64PeepRunEx(r2, refM, safeSlotMin, hasJtblP, copyM, andM, slotM, constM, null, backM, edgeCm, acc);
          } else {
            const cm1 = ((copyM === null) ? null : xaBeX64PeepAlDelCopy(d, copyM, null));
            const am1 = cons(cons(d, cons(s, imm)), ((andM === null) ? null : xaBeX64PeepAlDelAnd(d, andM, null)));
            const sm1 = ((slotM === null) ? null : xaBeX64PeepAlDelSlotReg(d, slotM, null));
            const km1 = ((constM === null) ? null : xaBeX64PeepAlDelConst(d, constM, null));
            return xaBeX64PeepRunEx(r2, refM, safeSlotMin, hasJtblP, cm1, am1, sm1, km1, cons(sym("logic"), d), backM, edgeCm, cons(ins1, cons(ins, acc)));
          }
        } else if (((!(copyM === null)) &&
          al_truthy((() => {
            const c1 = xaBeX64PeepAlGet(d, copyM);
            const c2 = xaBeX64PeepAlGet(s, copyM);
            return (
              (al_bool((!(c1 === null))) && al_bool((c1 === s))) ||
              (al_bool((!(c2 === null))) && al_bool((c2 === d)))
            );
          })()))) {
          return xaBeX64PeepRunEx(r1, refM, safeSlotMin, hasJtblP, copyM, andM, slotM, constM, lastFlags, backM, edgeCm, acc);
        } else if (((!(d === 4n)) && (!(d === 5n)) && (!(sc === null)) && al_truthy(xaBeX64I32Fits(sc)))) {
          return xaBeX64PeepRunEx(cons([4n, d, sc], r1), refM, safeSlotMin, hasJtblP, copyM, andM, slotM, constM, lastFlags, backM, edgeCm, acc);
        } else if (((!(d === 4n)) &&
          (!(s === 4n)) &&
          (!(d === 5n)) &&
          (!(s === 5n)) &&
          pairp(r1) &&
          ((head(head(r1)) === 11n) || (head(head(r1)) === 12n)) &&
          (nth(1n, head(r1)) === d) &&
          al_truthy((() => {
            const disp = ((head(head(r1)) === 11n) ? nth(2n, head(r1)) : al_wrap((0n - nth(2n, head(r1)))));
            return (al_truthy(xaBeX64I32Fits(disp)) ? xaBeX64PeepFlagsDeadNextP(tail(r1), tail(refM), 8n) : null);
          })()))) {
          const disp = ((head(head(r1)) === 11n) ? nth(2n, head(r1)) : al_wrap((0n - nth(2n, head(r1)))));
          if ((disp === 0n)) {
            return xaBeX64PeepRunEx(cons(ins, tail(r1)), refM, safeSlotMin, hasJtblP, copyM, andM, slotM, constM, lastFlags, backM, edgeCm, acc);
          } else {
            const cmPost = ((copyM === null) ? null : xaBeX64PeepAlDelCopy(d, copyM, null));
            return xaBeX64PeepRunEx(cons([14n, d, s, disp], tail(r1)), refM, safeSlotMin, hasJtblP, cmPost, andM, slotM, constM, lastFlags, backM, edgeCm, acc);
          }
        } else if (((!(d === 4n)) &&
          (!(s === 4n)) &&
          (!(d === 5n)) &&
          (!(s === 5n)) &&
          pairp(r1) &&
          (head(head(r1)) === 23n) &&
          (nth(1n, head(r1)) === d) &&
          al_truthy((() => {
            const rawR2 = nth(2n, head(r1));
            const cmD = ((copyM === null) ? null : xaBeX64PeepAlDelCopy(d, copyM, null));
            const r2 = xaBeX64PeepCopyRoot(rawR2, cmD, 4n);
            return (
              (!(rawR2 === d))
                ? (
                  (!(r2 === d))
                    ? (
                      (!(r2 === 4n))
                        ? (
                          (!(r2 === 5n))
                            ? (
                              ((!((r2 & 7n) === 4n)) || (!((s & 7n) === 4n)))
                                ? xaBeX64PeepFlagsDeadNextP(tail(r1), tail(refM), 8n)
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
          })()))) {
          const cmD = ((copyM === null) ? null : xaBeX64PeepAlDelCopy(d, copyM, null));
          const r2 = xaBeX64PeepCopyRoot(nth(2n, head(r1)), cmD, 4n);
          const swp = al_bool(((r2 & 7n) === 4n));
          const lb = (al_truthy(swp) ? r2 : s);
          const li = (al_truthy(swp) ? s : r2);
          return xaBeX64PeepRunEx(cons([148n, d, lb, li, 0n, 0n], tail(r1)), refM, safeSlotMin, hasJtblP, copyM, andM, slotM, constM, lastFlags, backM, edgeCm, acc);
        } else if (((!(d === 4n)) &&
          (!(s === 4n)) &&
          (!(d === 5n)) &&
          (!(s === 5n)) &&
          (!((s & 7n) === 4n)) &&
          pairp(r1) &&
          (head(head(r1)) === 34n) &&
          (nth(1n, head(r1)) === d) &&
          (nth(2n, head(r1)) === 1n) &&
          al_truthy(xaBeX64PeepFlagsDeadNextP(tail(r1), tail(refM), 8n)))) {
          return xaBeX64PeepRunEx(cons([148n, d, s, s, 0n, 0n], tail(r1)), refM, safeSlotMin, hasJtblP, copyM, andM, slotM, constM, lastFlags, backM, edgeCm, acc);
        } else {
          const cm0 = ((copyM === null) ? null : xaBeX64PeepAlDelCopy(d, copyM, null));
          const cm1 = (((d === 4n) || (d === 5n) || (s === 4n) || (s === 5n)) ? cm0 : cons(cons(d, s), cm0));
          const am1 = ((andM === null) ? null : xaBeX64PeepAlDelAnd(d, andM, null));
          const sm1 = ((slotM === null) ? null : xaBeX64PeepAlDelSlotReg(d, slotM, null));
          const km1 = ((constM === null) ? null : xaBeX64PeepAlDelConst(d, constM, null));
          const lf1 = xaBeX64PeepFlagsOnDef(lastFlags, d);
          return xaBeX64PeepRunEx(r1, refM, safeSlotMin, hasJtblP, cm1, am1, sm1, km1, lf1, backM, edgeCm, cons(ins, acc));
        }
      }
      case 2n:
      {
        const r = nth(1n, ins);
        const base = nth(2n, ins);
        const off = nth(3n, ins);
        if (((base === 5n) && (off < 0n) && (off >= safeSlotMin))) {
          const cached = ((slotM === null) ? null : xaBeX64PeepAlGet(off, slotM));
          if (((!(cached === null)) && (cached === r))) {
            return xaBeX64PeepRunEx(r1, refM, safeSlotMin, hasJtblP, copyM, andM, slotM, constM, lastFlags, backM, edgeCm, acc);
          } else if ((!(cached === null))) {
            return xaBeX64PeepRunEx(cons([1n, r, cached], r1), refM, safeSlotMin, hasJtblP, copyM, andM, slotM, constM, lastFlags, backM, edgeCm, acc);
          } else {
            const cm1 = ((copyM === null) ? null : xaBeX64PeepAlDelCopy(r, copyM, null));
            const am1 = ((andM === null) ? null : xaBeX64PeepAlDelAnd(r, andM, null));
            const sm0 = (
              (slotM === null)
                ? null
                : xaBeX64PeepAlDelSlotReg(r, xaBeX64PeepAlDelSlotOff(off, slotM, null), null)
            );
            const sm1 = ((r === 5n) ? sm0 : cons(cons(off, r), sm0));
            const km1 = ((constM === null) ? null : xaBeX64PeepAlDelConst(r, constM, null));
            const lf1 = xaBeX64PeepFlagsOnDef(lastFlags, r);
            return xaBeX64PeepRunEx(r1, refM, safeSlotMin, hasJtblP, cm1, am1, sm1, km1, lf1, backM, edgeCm, cons(ins, acc));
          }
        } else {
          const cm1 = ((copyM === null) ? null : xaBeX64PeepAlDelCopy(r, copyM, null));
          const am1 = ((andM === null) ? null : xaBeX64PeepAlDelAnd(r, andM, null));
          const sm1 = ((slotM === null) ? null : xaBeX64PeepAlDelSlotReg(r, slotM, null));
          const km1 = ((constM === null) ? null : xaBeX64PeepAlDelConst(r, constM, null));
          const lf1 = xaBeX64PeepFlagsOnDef(lastFlags, r);
          return xaBeX64PeepRunEx(r1, refM, safeSlotMin, hasJtblP, cm1, am1, sm1, km1, lf1, backM, edgeCm, cons(ins, acc));
        }
      }
      case 3n:
      {
        const base = nth(1n, ins);
        const off = nth(2n, ins);
        const r = nth(3n, ins);
        if ((!(base === 5n))) {
          const rc = ((constM === null) ? null : xaBeX64PeepAlGet(r, constM));
          if (((!(rc === null)) && al_truthy(xaBeX64I32Fits(rc)))) {
            return xaBeX64PeepRunEx(r1, refM, safeSlotMin, hasJtblP, copyM, andM, slotM, constM, lastFlags, backM, edgeCm, cons([142n, base, off, rc], acc));
          } else {
            return xaBeX64PeepRunEx(r1, refM, safeSlotMin, hasJtblP, copyM, andM, slotM, constM, lastFlags, backM, edgeCm, cons(ins, acc));
          }
        } else if (((off < 0n) && (off >= safeSlotMin))) {
          const cached = ((slotM === null) ? null : xaBeX64PeepAlGet(off, slotM));
          if (((!(cached === null)) && (cached === r))) {
            return xaBeX64PeepRunEx(r1, refM, safeSlotMin, hasJtblP, copyM, andM, slotM, constM, lastFlags, backM, edgeCm, acc);
          } else {
            const sm0 = ((slotM === null) ? null : xaBeX64PeepAlDelSlotOff(off, slotM, null));
            const sm1 = ((r === 5n) ? sm0 : cons(cons(off, r), sm0));
            return xaBeX64PeepRunEx(r1, refM, safeSlotMin, hasJtblP, copyM, andM, sm1, constM, lastFlags, backM, edgeCm, cons(ins, acc));
          }
        } else {
          return xaBeX64PeepRunEx(r1, refM, safeSlotMin, hasJtblP, copyM, andM, null, constM, lastFlags, backM, edgeCm, cons(ins, acc));
        }
      }
      case 4n:
      {
        const r = nth(1n, ins);
        const imm = nth(2n, ins);
        const curK = ((constM === null) ? null : xaBeX64PeepAlGet(r, constM));
        if (((!(curK === null)) && al_equal(curK, imm))) {
          return xaBeX64PeepRunEx(r1, refM, safeSlotMin, hasJtblP, copyM, andM, slotM, constM, lastFlags, backM, edgeCm, acc);
        } else {
          const cm1 = ((copyM === null) ? null : xaBeX64PeepAlDelCopy(r, copyM, null));
          const am1 = ((andM === null) ? null : xaBeX64PeepAlDelAnd(r, andM, null));
          const sm1 = ((slotM === null) ? null : xaBeX64PeepAlDelSlotReg(r, slotM, null));
          const km0 = ((constM === null) ? null : xaBeX64PeepAlDelConst(r, constM, null));
          const km1 = (((r === 4n) || (r === 5n)) ? km0 : cons(cons(r, imm), km0));
          if ((al_equal(imm, 0n) && al_truthy(xaBeX64PeepFlagsDeadNextP(r1, tail(refM), 8n)))) {
            return xaBeX64PeepRunEx(r1, refM, safeSlotMin, hasJtblP, cm1, am1, sm1, km1, cons(sym("logic"), r), backM, edgeCm, cons([163n, r, r], acc));
          } else {
            return xaBeX64PeepRunEx(r1, refM, safeSlotMin, hasJtblP, cm1, am1, sm1, km1, xaBeX64PeepFlagsOnDef(lastFlags, r), backM, edgeCm, cons(ins, acc));
          }
        }
      }
      case 5n:
      {
        const r1s = (al_truthy(hasJtblP) ? r1 : xaBeX64PeepSkipUnrefLbls(r1, refM));
        if (al_truthy(xaBeX64PeepLeadingLblP(r1, nth(2n, ins)))) {
          return xaBeX64PeepRunEx(r1, refM, safeSlotMin, hasJtblP, copyM, andM, slotM, constM, lastFlags, backM, edgeCm, acc);
        } else if ((pairp(r1s) &&
          (head(head(r1s)) === 7n) &&
          al_truthy(xaBeX64PeepLocalLblP(nth(1n, head(r1s)))) &&
          al_truthy(xaBeX64PeepLeadingLblP(tail(r1s), nth(2n, ins))))) {
          const tgt2 = nth(1n, head(r1s));
          const inv = [5n, xaBeX64InvertCc(nth(1n, ins)), tgt2];
          const dropInv = xaBeX64PeepLeadingLblP(tail(r1s), tgt2);
          const ecm1 = (
            al_truthy(dropInv)
              ? edgeCm
              : xaBeX64PeepRecordEdgeEx(tgt2, copyM, slotM, constM, backM, edgeCm)
          );
          return xaBeX64PeepRunEx(tail(r1s), refM, safeSlotMin, hasJtblP, copyM, andM, slotM, constM, lastFlags, backM, ecm1, (al_truthy(dropInv) ? acc : cons(inv, acc)));
        } else {
          const ecm1 = xaBeX64PeepRecordEdgeEx(nth(2n, ins), copyM, slotM, constM, backM, edgeCm);
          return xaBeX64PeepRunEx(r1, refM, safeSlotMin, hasJtblP, copyM, andM, slotM, constM, lastFlags, backM, ecm1, cons(ins, acc));
        }
      }
      case 6n:
      {
        const ecm1 = xaBeX64PeepRecordEdgeEx(nth(2n, ins), copyM, slotM, constM, backM, edgeCm);
        return xaBeX64PeepRunEx(r1, refM, safeSlotMin, hasJtblP, copyM, andM, slotM, constM, lastFlags, backM, ecm1, cons(ins, acc));
      }
      case 7n:
      {
        if (al_truthy(xaBeX64PeepLeadingLblP(r1, nth(1n, ins)))) {
          return xaBeX64PeepRunEx(r1, refM, safeSlotMin, hasJtblP, copyM, andM, slotM, constM, lastFlags, backM, edgeCm, acc);
        } else if ((pairp(acc) &&
          (head(head(acc)) === 5n) &&
          al_truthy(xaBeX64PeepLocalLblP(nth(1n, ins))) &&
          al_truthy(xaBeX64PeepLeadingLblP(r1, nth(2n, head(acc)))))) {
          const inv = [5n, xaBeX64InvertCc(nth(1n, head(acc))), nth(1n, ins)];
          const ecm1 = xaBeX64PeepRecordEdgeEx(nth(1n, ins), copyM, slotM, constM, backM, edgeCm);
          return xaBeX64PeepRunEx(r1, refM, safeSlotMin, hasJtblP, null, null, null, null, null, backM, ecm1, cons(inv, tail(acc)));
        } else {
          const ecm1 = xaBeX64PeepRecordEdgeEx(nth(1n, ins), copyM, slotM, constM, backM, edgeCm);
          return xaBeX64PeepRunEx(r1, refM, safeSlotMin, hasJtblP, null, null, null, null, null, backM, ecm1, cons(ins, acc));
        }
      }
      case 8n:
      {
        const ecm1 = xaBeX64PeepRecordEdgeEx(nth(1n, ins), copyM, slotM, constM, backM, edgeCm);
        return xaBeX64PeepRunEx(r1, refM, safeSlotMin, hasJtblP, null, null, null, null, null, backM, ecm1, cons(ins, acc));
      }
      case 10n:
      {
        const r = nth(1n, ins);
        const imm = nth(2n, ins);
        if (((!(lastFlags === null)) &&
          al_eq(head(lastFlags), sym("cmp-ri")) &&
          (nth(1n, lastFlags) === r) &&
          al_equal(nth(2n, lastFlags), imm))) {
          return xaBeX64PeepRunEx(r1, refM, safeSlotMin, hasJtblP, copyM, andM, slotM, constM, lastFlags, backM, edgeCm, acc);
        } else {
          return xaBeX64PeepRunEx(r1, refM, safeSlotMin, hasJtblP, copyM, andM, slotM, constM, [sym("cmp-ri"), r, imm], backM, edgeCm, cons(ins, acc));
        }
      }
      case 13n:
      {
        const r = nth(1n, ins);
        const imm = nth(2n, ins);
        if (((!(lastFlags === null)) &&
          al_eq(head(lastFlags), sym("test-ri")) &&
          (nth(1n, lastFlags) === r) &&
          al_equal(nth(2n, lastFlags), imm))) {
          return xaBeX64PeepRunEx(r1, refM, safeSlotMin, hasJtblP, copyM, andM, slotM, constM, lastFlags, backM, edgeCm, acc);
        } else {
          return xaBeX64PeepRunEx(r1, refM, safeSlotMin, hasJtblP, copyM, andM, slotM, constM, [sym("test-ri"), r, imm], backM, edgeCm, cons(ins, acc));
        }
      }
      case 22n:
      {
        const a = nth(1n, ins);
        const b = nth(2n, ins);
        const bc = ((constM === null) ? null : xaBeX64PeepAlGet(b, constM));
        if (((!(bc === null)) && al_truthy(xaBeX64I32Fits(bc)))) {
          return xaBeX64PeepRunEx(cons([10n, a, bc], r1), refM, safeSlotMin, hasJtblP, copyM, andM, slotM, constM, lastFlags, backM, edgeCm, acc);
        } else if (((!(lastFlags === null)) &&
          al_eq(head(lastFlags), sym("cmp-rr")) &&
          (nth(1n, lastFlags) === a) &&
          (nth(2n, lastFlags) === b))) {
          return xaBeX64PeepRunEx(r1, refM, safeSlotMin, hasJtblP, copyM, andM, slotM, constM, lastFlags, backM, edgeCm, acc);
        } else {
          return xaBeX64PeepRunEx(r1, refM, safeSlotMin, hasJtblP, copyM, andM, slotM, constM, [sym("cmp-rr"), a, b], backM, edgeCm, cons(ins, acc));
        }
      }
      case 28n:
      {
        const a = nth(1n, ins);
        const b = nth(2n, ins);
        if (((!(lastFlags === null)) &&
          (a === b) &&
          al_eq(head(lastFlags), sym("logic")) &&
          (tail(lastFlags) === a))) {
          return xaBeX64PeepRunEx(r1, refM, safeSlotMin, hasJtblP, copyM, andM, slotM, constM, lastFlags, backM, edgeCm, acc);
        } else if (((!(lastFlags === null)) &&
          al_eq(head(lastFlags), sym("test-rr")) &&
          (((nth(1n, lastFlags) === a) && (nth(2n, lastFlags) === b)) ||
            ((nth(1n, lastFlags) === b) && (nth(2n, lastFlags) === a))))) {
          return xaBeX64PeepRunEx(r1, refM, safeSlotMin, hasJtblP, copyM, andM, slotM, constM, lastFlags, backM, edgeCm, acc);
        } else {
          return xaBeX64PeepRunEx(r1, refM, safeSlotMin, hasJtblP, copyM, andM, slotM, constM, [sym("test-rr"), a, b], backM, edgeCm, cons(ins, acc));
        }
      }
      case 15n:
      {
        const r = nth(1n, ins);
        const lbl = nth(2n, ins);
        if ((pairp(r1) &&
          (head(head(r1)) === 2n) &&
          (nth(1n, head(r1)) === r) &&
          (nth(2n, head(r1)) === r) &&
          (nth(3n, head(r1)) === 0n))) {
          const cm1 = ((copyM === null) ? null : xaBeX64PeepAlDelCopy(r, copyM, null));
          const am1 = ((andM === null) ? null : xaBeX64PeepAlDelAnd(r, andM, null));
          const sm1 = ((slotM === null) ? null : xaBeX64PeepAlDelSlotReg(r, slotM, null));
          const km1 = ((constM === null) ? null : xaBeX64PeepAlDelConst(r, constM, null));
          const lf1 = xaBeX64PeepFlagsOnDef(lastFlags, r);
          return xaBeX64PeepRunEx(tail(r1), refM, safeSlotMin, hasJtblP, cm1, am1, sm1, km1, lf1, backM, edgeCm, cons([16n, r, lbl], acc));
        } else {
          const cm1 = ((copyM === null) ? null : xaBeX64PeepAlDelCopy(r, copyM, null));
          const am1 = ((andM === null) ? null : xaBeX64PeepAlDelAnd(r, andM, null));
          const sm1 = ((slotM === null) ? null : xaBeX64PeepAlDelSlotReg(r, slotM, null));
          const km1 = ((constM === null) ? null : xaBeX64PeepAlDelConst(r, constM, null));
          const lf1 = xaBeX64PeepFlagsOnDef(lastFlags, r);
          return xaBeX64PeepRunEx(r1, refM, safeSlotMin, hasJtblP, cm1, am1, sm1, km1, lf1, backM, edgeCm, cons(ins, acc));
        }
      }
      case 14n:
      {
        const folded = (
          pairp(r1)
            ? al_or(xaBeX64PeepFoldLeaCopy(ins, r1), () => xaBeX64PeepFoldLeaLoad(ins, head(r1)))
            : null
        );
        if ((!(folded === null))) {
          const r = nth(1n, folded);
          const cm1 = ((copyM === null) ? null : xaBeX64PeepAlDelCopy(r, copyM, null));
          const am1 = ((andM === null) ? null : xaBeX64PeepAlDelAnd(r, andM, null));
          const sm1 = ((slotM === null) ? null : xaBeX64PeepAlDelSlotReg(r, slotM, null));
          const km1 = ((constM === null) ? null : xaBeX64PeepAlDelConst(r, constM, null));
          const lf1 = xaBeX64PeepFlagsOnDef(lastFlags, r);
          return xaBeX64PeepRunEx(tail(r1), refM, safeSlotMin, hasJtblP, cm1, am1, sm1, km1, lf1, backM, edgeCm, cons(folded, acc));
        } else if ((pairp(r1) &&
          al_truthy((() => {
            const d = nth(1n, ins);
            const base = nth(2n, ins);
            const ins1 = head(r1);
            return (
              (!(d === 4n))
                ? (
                  (!(d === 5n))
                    ? (
                      (!(base === 4n))
                        ? (
                          (!(base === 5n))
                            ? (
                              ((head(ins1) === 11n) || (head(ins1) === 12n))
                                ? (
                                  (nth(1n, ins1) === d)
                                    ? (() => {
                                      const sum_2 = (nth(3n, ins) + ((head(ins1) === 11n) ? nth(2n, ins1) : al_wrap((0n - nth(2n, ins1)))));
                                      return (al_truthy(xaBeX64I32Fits(sum_2)) ? xaBeX64PeepFlagsDeadNextP(tail(r1), tail(refM), 8n) : null);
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
          })()))) {
          const d = nth(1n, ins);
          const base = nth(2n, ins);
          const ins1 = head(r1);
          const sum_2 = (nth(3n, ins) + ((head(ins1) === 11n) ? nth(2n, ins1) : al_wrap((0n - nth(2n, ins1)))));
          if (((sum_2 === 0n) && (d === base))) {
            return xaBeX64PeepRunEx(tail(r1), refM, safeSlotMin, hasJtblP, copyM, andM, slotM, constM, null, backM, edgeCm, acc);
          } else if ((sum_2 === 0n)) {
            const cmPost = ((copyM === null) ? null : xaBeX64PeepAlDelCopy(d, copyM, null));
            return xaBeX64PeepRunEx(cons([1n, d, base], tail(r1)), refM, safeSlotMin, hasJtblP, cmPost, andM, slotM, constM, null, backM, edgeCm, acc);
          } else {
            const cmPost = ((copyM === null) ? null : xaBeX64PeepAlDelCopy(d, copyM, null));
            return xaBeX64PeepRunEx(cons([14n, d, base, sum_2], tail(r1)), refM, safeSlotMin, hasJtblP, cmPost, andM, slotM, constM, null, backM, edgeCm, acc);
          }
        } else if ((pairp(r1) &&
          (head(head(r1)) === 23n) &&
          (nth(1n, head(r1)) === nth(1n, ins)) &&
          al_truthy((() => {
            const d = nth(1n, ins);
            const base = nth(2n, ins);
            const rawR2 = nth(2n, head(r1));
            const cmD = ((copyM === null) ? null : xaBeX64PeepAlDelCopy(d, copyM, null));
            const r2 = xaBeX64PeepCopyRoot(rawR2, cmD, 4n);
            return (
              (!(d === 4n))
                ? (
                  (!(d === 5n))
                    ? (
                      (!(base === 4n))
                        ? (
                          (!(base === 5n))
                            ? (
                              (!(rawR2 === d))
                                ? (
                                  (!(r2 === d))
                                    ? (
                                      (!(r2 === 4n))
                                        ? (
                                          (!(r2 === 5n))
                                            ? (
                                              ((!((r2 & 7n) === 4n)) || (!((base & 7n) === 4n)))
                                                ? xaBeX64PeepFlagsDeadNextP(tail(r1), tail(refM), 8n)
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
          })()))) {
          const d = nth(1n, ins);
          const base = nth(2n, ins);
          const cmD = ((copyM === null) ? null : xaBeX64PeepAlDelCopy(d, copyM, null));
          const r2 = xaBeX64PeepCopyRoot(nth(2n, head(r1)), cmD, 4n);
          const swp = al_bool(((r2 & 7n) === 4n));
          const lb = (al_truthy(swp) ? r2 : base);
          const li = (al_truthy(swp) ? base : r2);
          return xaBeX64PeepRunEx(cons([148n, d, lb, li, 0n, nth(3n, ins)], tail(r1)), refM, safeSlotMin, hasJtblP, cmD, andM, slotM, constM, null, backM, edgeCm, acc);
        } else {
          const d = nth(1n, ins);
          const cm1 = ((copyM === null) ? null : xaBeX64PeepAlDelCopy(d, copyM, null));
          const am1 = ((andM === null) ? null : xaBeX64PeepAlDelAnd(d, andM, null));
          const sm1 = (((nth(2n, ins) === 5n) && (nth(3n, ins) < 0n)) ? null : ((slotM === null) ? null : xaBeX64PeepAlDelSlotReg(d, slotM, null)));
          const km1 = ((constM === null) ? null : xaBeX64PeepAlDelConst(d, constM, null));
          const lf1 = xaBeX64PeepFlagsOnDef(lastFlags, d);
          return xaBeX64PeepRunEx(r1, refM, safeSlotMin, hasJtblP, cm1, am1, sm1, km1, lf1, backM, edgeCm, cons(ins, acc));
        }
      }
      case 148n:
      {
        const fls = (pairp(r1) ? xaBeX64PeepFoldLeasibLoad(ins, head(r1)) : null);
        if ((!(fls === null))) {
          const r = nth(1n, fls);
          const cm1 = ((copyM === null) ? null : xaBeX64PeepAlDelCopy(r, copyM, null));
          const am1 = ((andM === null) ? null : xaBeX64PeepAlDelAnd(r, andM, null));
          const sm1 = ((slotM === null) ? null : xaBeX64PeepAlDelSlotReg(r, slotM, null));
          const km1 = ((constM === null) ? null : xaBeX64PeepAlDelConst(r, constM, null));
          const lf1 = xaBeX64PeepFlagsOnDef(lastFlags, r);
          return xaBeX64PeepRunEx(tail(r1), refM, safeSlotMin, hasJtblP, cm1, am1, sm1, km1, lf1, backM, edgeCm, cons(fls, acc));
        } else {
          const d = nth(1n, ins);
          const cm1 = ((copyM === null) ? null : xaBeX64PeepAlDelCopy(d, copyM, null));
          const am1 = ((andM === null) ? null : xaBeX64PeepAlDelAnd(d, andM, null));
          const sm1 = ((slotM === null) ? null : xaBeX64PeepAlDelSlotReg(d, slotM, null));
          const km1 = ((constM === null) ? null : xaBeX64PeepAlDelConst(d, constM, null));
          const lf1 = xaBeX64PeepFlagsOnDef(lastFlags, d);
          return xaBeX64PeepRunEx(r1, refM, safeSlotMin, hasJtblP, cm1, am1, sm1, km1, lf1, backM, edgeCm, cons(ins, acc));
        }
      }
      case 145n:
      {
        if (((nth(1n, ins) === 8n) &&
          (nth(2n, ins) === nth(3n, ins)) &&
          pairp(r1) &&
          (head(head(r1)) === 31n) &&
          (nth(1n, head(r1)) === nth(2n, ins)) &&
          (nth(2n, head(r1)) === 255n))) {
          return xaBeX64PeepRunEx(r1, refM, safeSlotMin, hasJtblP, copyM, andM, slotM, constM, lastFlags, backM, edgeCm, acc);
        } else {
          const d = nth(2n, ins);
          const cm1 = ((copyM === null) ? null : xaBeX64PeepAlDelCopy(d, copyM, null));
          const am1 = ((andM === null) ? null : xaBeX64PeepAlDelAnd(d, andM, null));
          const sm1 = ((slotM === null) ? null : xaBeX64PeepAlDelSlotReg(d, slotM, null));
          const km1 = ((constM === null) ? null : xaBeX64PeepAlDelConst(d, constM, null));
          const lf1 = xaBeX64PeepFlagsOnDef(lastFlags, d);
          return xaBeX64PeepRunEx(r1, refM, safeSlotMin, hasJtblP, cm1, am1, sm1, km1, lf1, backM, edgeCm, cons(ins, acc));
        }
      }
      case 76n:
      case 140n:
      {
        const d = nth(2n, ins);
        const cm1 = ((copyM === null) ? null : xaBeX64PeepAlDelCopy(d, copyM, null));
        const am1 = ((andM === null) ? null : xaBeX64PeepAlDelAnd(d, andM, null));
        const sm1 = ((slotM === null) ? null : xaBeX64PeepAlDelSlotReg(d, slotM, null));
        const km1 = ((constM === null) ? null : xaBeX64PeepAlDelConst(d, constM, null));
        const lf1 = xaBeX64PeepFlagsOnDef(lastFlags, d);
        return xaBeX64PeepRunEx(r1, refM, safeSlotMin, hasJtblP, cm1, am1, sm1, km1, lf1, backM, edgeCm, cons(ins, acc));
      }
      case 17n:
      case 41n:
      case 43n:
      case 45n:
      case 71n:
      case 150n:
      case 79n:
      case 94n:
      case 95n:
      case 97n:
      case 114n:
      {
        return xaBeX64PeepRunEx(r1, refM, safeSlotMin, hasJtblP, copyM, andM, slotM, constM, lastFlags, backM, edgeCm, cons(ins, acc));
      }
      case 142n:
      {
        const base = nth(1n, ins);
        const off = nth(2n, ins);
        if ((!(base === 5n))) {
          return xaBeX64PeepRunEx(r1, refM, safeSlotMin, hasJtblP, copyM, andM, slotM, constM, lastFlags, backM, edgeCm, cons(ins, acc));
        } else if (((off < 0n) && (off >= safeSlotMin))) {
          const sm1 = ((slotM === null) ? null : xaBeX64PeepAlDelSlotOff(off, slotM, null));
          return xaBeX64PeepRunEx(r1, refM, safeSlotMin, hasJtblP, copyM, andM, sm1, constM, lastFlags, backM, edgeCm, cons(ins, acc));
        } else {
          return xaBeX64PeepRunEx(r1, refM, safeSlotMin, hasJtblP, copyM, andM, null, constM, lastFlags, backM, edgeCm, cons(ins, acc));
        }
      }
      case 39n:
      case 136n:
      case 144n:
      case 96n:
      case 98n:
      case 115n:
      {
        if ((!(nth(1n, ins) === 5n))) {
          return xaBeX64PeepRunEx(r1, refM, safeSlotMin, hasJtblP, copyM, andM, slotM, constM, lastFlags, backM, edgeCm, cons(ins, acc));
        } else {
          return xaBeX64PeepRunEx(r1, refM, safeSlotMin, hasJtblP, copyM, andM, null, constM, lastFlags, backM, edgeCm, cons(ins, acc));
        }
      }
      case 25n:
      case 26n:
      case 27n:
      case 31n:
      case 32n:
      case 33n:
      {
        const d = nth(1n, ins);
        const cm1 = ((copyM === null) ? null : xaBeX64PeepAlDelCopy(d, copyM, null));
        const am1 = ((andM === null) ? null : xaBeX64PeepAlDelAnd(d, andM, null));
        const sm1 = ((slotM === null) ? null : xaBeX64PeepAlDelSlotReg(d, slotM, null));
        const zself = (al_bool((op === 27n)) && al_bool((d === nth(2n, ins))));
        const km0 = ((constM === null) ? null : xaBeX64PeepAlDelConst(d, constM, null));
        const km1 = ((al_truthy(zself) && (!(d === 4n)) && (!(d === 5n))) ? cons(cons(d, 0n), km0) : km0);
        return xaBeX64PeepRunEx(r1, refM, safeSlotMin, hasJtblP, cm1, am1, sm1, km1, (al_truthy(xaPeepNopP(ins)) ? null : cons(sym("logic"), d)), backM, edgeCm, cons((al_truthy(zself) ? [163n, d, d] : ins), acc));
      }
      case 11n:
      case 12n:
      {
        const d = nth(1n, ins);
        const dRoot = (((copyM === null) || (d === 4n) || (d === 5n)) ? d : xaBeX64PeepCopyRoot(d, copyM, 4n));
        const disp0 = ((op === 11n) ? nth(2n, ins) : al_wrap((0n - nth(2n, ins))));
        if (((!(d === 4n)) &&
          (!(d === 5n)) &&
          pairp(r1) &&
          ((head(head(r1)) === 11n) || (head(head(r1)) === 12n)) &&
          (nth(1n, head(r1)) === d) &&
          al_truthy((() => {
            const op1 = head(head(r1));
            const d2 = ((op1 === 11n) ? nth(2n, head(r1)) : al_wrap((0n - nth(2n, head(r1)))));
            const delta = al_wrap((disp0 + d2));
            return (
              (delta >= -2147483647n)
                ? ((delta <= 2147483647n) ? xaBeX64PeepFlagsDeadNextP(tail(r1), tail(refM), 8n) : null)
                : null
            );
          })()))) {
          const op1 = head(head(r1));
          const d2 = ((op1 === 11n) ? nth(2n, head(r1)) : al_wrap((0n - nth(2n, head(r1)))));
          const delta = al_wrap((disp0 + d2));
          if ((delta === 0n)) {
            return xaBeX64PeepRunEx(tail(r1), refM, safeSlotMin, hasJtblP, copyM, andM, slotM, constM, null, backM, edgeCm, acc);
          } else {
            const folded = ((delta > 0n) ? [11n, d, delta] : [12n, d, al_wrap((0n - delta))]);
            return xaBeX64PeepRunEx(cons(folded, tail(r1)), refM, safeSlotMin, hasJtblP, copyM, andM, slotM, constM, null, backM, edgeCm, acc);
          }
        } else if (((!(dRoot === d)) &&
          (!(dRoot === 4n)) &&
          (!(dRoot === 5n)) &&
          (!(disp0 === 0n)) &&
          al_truthy(xaBeX64I32Fits(disp0)) &&
          al_truthy(xaBeX64PeepFlagsDeadNextP(r1, tail(refM), 8n)))) {
          const cmPost = ((copyM === null) ? null : xaBeX64PeepAlDelCopy(d, copyM, null));
          return xaBeX64PeepRunEx(cons([14n, d, dRoot, disp0], r1), refM, safeSlotMin, hasJtblP, cmPost, andM, slotM, constM, lastFlags, backM, edgeCm, acc);
        } else {
          const cm1 = ((copyM === null) ? null : xaBeX64PeepAlDelCopy(d, copyM, null));
          const am1 = ((andM === null) ? null : xaBeX64PeepAlDelAnd(d, andM, null));
          const sm1 = ((slotM === null) ? null : xaBeX64PeepAlDelSlotReg(d, slotM, null));
          const km1 = ((constM === null) ? null : xaBeX64PeepAlDelConst(d, constM, null));
          return xaBeX64PeepRunEx(r1, refM, safeSlotMin, hasJtblP, cm1, am1, sm1, km1, null, backM, edgeCm, cons(ins, acc));
        }
      }
      case 16n:
      case 38n:
      case 40n:
      case 42n:
      case 44n:
      case 56n:
      case 70n:
      case 80n:
      case 84n:
      case 93n:
      case 120n:
      case 132n:
      case 135n:
      case 141n:
      case 143n:
      {
        const d = nth(1n, ins);
        const cm1 = ((copyM === null) ? null : xaBeX64PeepAlDelCopy(d, copyM, null));
        const am1 = ((andM === null) ? null : xaBeX64PeepAlDelAnd(d, andM, null));
        const sm1 = ((slotM === null) ? null : xaBeX64PeepAlDelSlotReg(d, slotM, null));
        const km1 = ((constM === null) ? null : xaBeX64PeepAlDelConst(d, constM, null));
        const lf1 = xaBeX64PeepFlagsOnDef(lastFlags, d);
        return xaBeX64PeepRunEx(r1, refM, safeSlotMin, hasJtblP, cm1, am1, sm1, km1, lf1, backM, edgeCm, cons(ins, acc));
      }
      case 77n:
      {
        const d = nth(1n, ins);
        const s = nth(2n, ins);
        const imm = nth(3n, ins);
        const sc = (
          ((!(d === 4n)) &&
            (!(d === 5n)) &&
            (!(s === 4n)) &&
            (!(s === 5n)) &&
            (!((s & 7n) === 4n)) &&
            al_truthy(xaBeX64PeepFlagsDeadNextP(r1, tail(refM), 8n)))
            ? xaBeX64MulLeaSc(imm)
            : 0n
        );
        if ((sc > 0n)) {
          return xaBeX64PeepRunEx(cons([148n, d, s, s, sc, 0n], r1), refM, safeSlotMin, hasJtblP, copyM, andM, slotM, constM, lastFlags, backM, edgeCm, acc);
        } else {
          const cm1 = ((copyM === null) ? null : xaBeX64PeepAlDelCopy(d, copyM, null));
          const am1 = ((andM === null) ? null : xaBeX64PeepAlDelAnd(d, andM, null));
          const sm1 = ((slotM === null) ? null : xaBeX64PeepAlDelSlotReg(d, slotM, null));
          const km1 = ((constM === null) ? null : xaBeX64PeepAlDelConst(d, constM, null));
          return xaBeX64PeepRunEx(r1, refM, safeSlotMin, hasJtblP, cm1, am1, sm1, km1, null, backM, edgeCm, cons(ins, acc));
        }
      }
      case 23n:
      case 24n:
      case 29n:
      case 30n:
      case 34n:
      case 35n:
      case 36n:
      case 37n:
      case 57n:
      case 58n:
      case 61n:
      case 62n:
      case 67n:
      case 69n:
      case 78n:
      case 137n:
      case 138n:
      case 139n:
      case 163n:
      {
        const d = nth(1n, ins);
        const cm1 = ((copyM === null) ? null : xaBeX64PeepAlDelCopy(d, copyM, null));
        const am1 = ((andM === null) ? null : xaBeX64PeepAlDelAnd(d, andM, null));
        const sm1 = ((slotM === null) ? null : xaBeX64PeepAlDelSlotReg(d, slotM, null));
        const km0 = ((constM === null) ? null : xaBeX64PeepAlDelConst(d, constM, null));
        const km1 = (
          ((op === 163n) && (d === nth(2n, ins)) && (!(d === 4n)) && (!(d === 5n)))
            ? cons(cons(d, 0n), km0)
            : km0
        );
        return xaBeX64PeepRunEx(r1, refM, safeSlotMin, hasJtblP, cm1, am1, sm1, km1, null, backM, edgeCm, cons(ins, acc));
      }
      default:
      {
        return xaBeX64PeepRunEx(r1, refM, safeSlotMin, hasJtblP, null, null, null, null, null, backM, edgeCm, cons(ins, acc));
      }
    }
  }
}

/** Backwards-compatible 9-argument entry point for direct selftests and callers without an initial `const-m`. */
function xaBeX64PeepRun(xs, refM, safeSlotMin, hasJtblP, copyM, andM, slotM, lastFlags, acc) {
  return xaBeX64PeepRunEx(xs, refM, safeSlotMin, hasJtblP, copyM, andM, slotM, null, lastFlags, null, null, acc);
}

/** Scan all blocks of an AIR function and return `(has-switch-p . has-fp-get-p)` for peephole safety bounds. */
function xaBeX64FnHasJtblOrFpP(blks, i, n, hasSw, hasFp) {
  if ((i >= n)) {
    return cons(hasSw, hasFp);
  } else {
    const blk = xaAirVBlkAt(blks, i);
    const tm = xaAirBlkTerm(blk);
    const sw1 = (
      al_truthy(hasSw)
        ? hasSw
        : (al_bool((!(tm === null))) && al_equal(String(xaAirTermOp(tm)), "switch"))
    );
    const fp1 = (
      al_truthy(hasFp)
        ? hasFp
        : xaBeX64BlkHasFpGetP(xaAirBlkInsts(blk), 0n, xaAirVNinsts(xaAirBlkInsts(blk)))
    );
    return xaBeX64FnHasJtblOrFpP(blks, al_wrap((i + 1n)), n, sw1, fp1);
  }
}

/** Return true if any instruction in a block is `l.fp.get`, which may alias stack slots via raw frame pointers. */
function xaBeX64BlkHasFpGetP(insts, i, n) {
  if ((i >= n)) {
    return null;
  } else if (al_truthy((() => {
    const op = xaAirInstOp(xaAirVInstAt(insts, i));
    return (al_eq(op, sym("l.fp.get")) || al_equal(op, "l.fp.get"));
  })())) {
    return true;
  } else {
    return xaBeX64BlkHasFpGetP(insts, al_wrap((i + 1n)), n);
  }
}

/** Collect `(47 lbl)` data-table relocation labels appended between `d-old` and `d-new` into `ref-m`. */
function xaBeX64PeepCollectDataLbls(dNew, dOld, refM) {
  if (((dNew === null) || al_eq(dNew, dOld))) {
    return refM;
  } else {
    const it = head(dNew);
    if ((pairp(it) && (head(it) === 47n))) {
      const l = nth(1n, it);
      return xaBeX64PeepCollectDataLbls(tail(dNew), dOld, (refM.has(l) ? refM : mapPut(refM, l, true)));
    } else {
      return xaBeX64PeepCollectDataLbls(tail(dNew), dOld, refM);
    }
  }
}

/** Scan a block's instructions for direct user calls and record `flbl -> declared-arity` (0..5) in `m`. */
function xaBeX64CollectBlkArities(insts, i, n, fnLblMap, m) {
  if ((i >= n)) {
    return m;
  } else {
    const ins = xaAirVInstAt(insts, i);
    const op0 = xaAirInstOp(ins);
    const op = (stringp(op0) ? op0 : (symbolp(op0) ? symbolToString(op0) : String(op0)));
    if (((al_len(op) > 0n) &&
      (al_at(op, 0n) === 99n) &&
      (al_equal(op, "call") || al_equal(op, "call.u")))) {
      const cname = xaAirVCalleeName(xaAirInstArgs(ins));
      const h = (((cname === null) || (fnLblMap === null)) ? null : fnLblMap.get(cname));
      if (((!(h === null)) && numberp(nth(2n, h)) && (nth(2n, h) >= 0n) && (nth(2n, h) <= 5n))) {
        return xaBeX64CollectBlkArities(insts, al_wrap((i + 1n)), n, fnLblMap, mapPut(m, nth(0n, h), nth(2n, h)));
      } else {
        return xaBeX64CollectBlkArities(insts, al_wrap((i + 1n)), n, fnLblMap, m);
      }
    } else {
      return xaBeX64CollectBlkArities(insts, al_wrap((i + 1n)), n, fnLblMap, m);
    }
  }
}

/** Collect declared fixed arities (0..5) of direct user callees/tailcallees referenced by one function. */
function xaBeX64CollectFnArities(blks, i, n, fnLblMap, m) {
  if (((i >= n) || (fnLblMap === null))) {
    return m;
  } else {
    const blk = xaAirVBlkAt(blks, i);
    const insts = xaAirBlkInsts(blk);
    const m1 = xaBeX64CollectBlkArities(insts, 0n, xaAirVNinsts(insts), fnLblMap, m);
    const tm = xaAirBlkTerm(blk);
    if ((tm === null)) {
      return xaBeX64CollectFnArities(blks, al_wrap((i + 1n)), n, fnLblMap, m1);
    } else {
      const top0 = xaAirTermOp(tm);
      const top = (stringp(top0) ? top0 : (symbolp(top0) ? symbolToString(top0) : String(top0)));
      if (((al_len(top) > 0n) &&
        (al_at(top, 0n) === 116n) &&
        (al_equal(top, "tailcall") || al_equal(top, "tailcall.u")))) {
        const cname = xaAirVCalleeName(xaAirTermArgs(tm));
        const h = ((cname === null) ? null : fnLblMap.get(cname));
        if (((!(h === null)) && numberp(nth(2n, h)) && (nth(2n, h) >= 0n) && (nth(2n, h) <= 5n))) {
          return xaBeX64CollectFnArities(blks, al_wrap((i + 1n)), n, fnLblMap, mapPut(m1, nth(0n, h), nth(2n, h)));
        } else {
          return xaBeX64CollectFnArities(blks, al_wrap((i + 1n)), n, fnLblMap, m1);
        }
      } else {
        return xaBeX64CollectFnArities(blks, al_wrap((i + 1n)), n, fnLblMap, m1);
      }
    }
  }
}

/** Map a known fixed call arity `k` (0..5) to the SysV GPR argument mask plus `r10`, `rsp`, `rbp`, `r12`, `r13`. */
function xaBeX64LvArityUseMask(k) {
  switch (k) {
    case 0n:
    {
      return 13360n;
    }
    case 1n:
    {
      return 13488n;
    }
    case 2n:
    {
      return 13552n;
    }
    case 3n:
    {
      return 13556n;
    }
    case 4n:
    {
      return 13558n;
    }
    case 5n:
    {
      return 13814n;
    }
    default:
    {
      return 14326n;
    }
  }
}

/** Return the exact conservative GPR use mask read by a direct call to `tgt` (using `call-arity-m` and known RT ABIs). */
function xaBeX64LvCallUseMask(tgt, callArityM) {
  if ((al_equal(tgt, "rt_tail_guard_chk") || al_equal(tgt, "rt_tail_guard"))) {
    return 65535n;
  } else if (((!(callArityM === null)) && callArityM.has(tgt))) {
    return xaBeX64LvArityUseMask(callArityM.get(tgt));
  } else if ((stringp(tgt) &&
    (al_len(tgt) >= 4n) &&
    (al_at(tgt, 0n) === 114n) &&
    (al_at(tgt, 1n) === 116n) &&
    (al_at(tgt, 2n) === 95n))) {
    if ((al_equal(tgt, "rt_prim_oob") ||
      al_equal(tgt, "rt_prim_oob_val") ||
      al_equal(tgt, "rt_gc_oom") ||
      al_equal(tgt, "rt_sandbox_fuel_err") ||
      al_equal(tgt, "rt_sb_stack_err") ||
      al_equal(tgt, "rt_err_catch_depth"))) {
      return 13360n;
    } else if (al_equal(tgt, "rt_fatal_str")) {
      return 13488n;
    } else if (al_truthy(xaBeX64RtVariadicP(tgt))) {
      return 13552n;
    } else if ((al_equal(tgt, "rt_err_type") ||
      al_equal(tgt, "rt_err_pair") ||
      al_equal(tgt, "rt_err_not_num") ||
      al_equal(tgt, "rt_err_i64_val") ||
      al_equal(tgt, "rt_err_arity") ||
      al_equal(tgt, "rt_err_i64raw_ovf") ||
      al_equal(tgt, "rt_err_not_str") ||
      al_equal(tgt, "rt_err_not_vec") ||
      al_equal(tgt, "rt_err_not_map") ||
      al_equal(tgt, "rt_err_not_slice") ||
      al_equal(tgt, "rt_err_notfn") ||
      al_equal(tgt, "rt_err_expects"))) {
      return 13552n;
    } else {
      const rk = xaBeX64RtFixedArity1(tgt);
      if ((rk >= 0n)) {
        return xaBeX64LvArityUseMask(rk);
      } else {
        return 14326n;
      }
    }
  } else {
    return 14326n;
  }
}

/**
 * Compute the 17-bit liveness mask (bits 0..15 = GPRs, bit 16 = RFLAGS) immediately BEFORE `ins` given `live` after.
 * Conservatively over-approximates reads and under-approximates defs for every x86-64 IR opcode 0..176.
 */
function xaBeX64LvStep(ins, live, lblToBid, liveInM, callArityM, retMask) {
  const op = head(ins);
  switch (op) {
    case 0n:
    case 51n:
    case 75n:
    {
      return live;
    }
    case 5n:
    case 6n:
    {
      const tgt = nth(2n, ins);
      const tbid = lblToBid.get(tgt);
      const tRaw = ((tbid === null) ? null : liveInM.get(tbid));
      const tIn = ((!(tbid === null)) ? ((tRaw === null) ? 0n : tRaw) : (al_equal(tgt, "rt_sb_stack_err") ? 13360n : 65535n));
      return (live | (65536n | tIn));
    }
    case 7n:
    case 8n:
    {
      const tgt = nth(1n, ins);
      const tbid = lblToBid.get(tgt);
      if ((!(tbid === null))) {
        const tr = liveInM.get(tbid);
        if ((tr === null)) {
          return 0n;
        } else {
          return tr;
        }
      } else {
        return ((retMask & 49160n) | xaBeX64LvCallUseMask(tgt, callArityM));
      }
    }
    case 21n:
    {
      return retMask;
    }
    case 60n:
    {
      return 65535n;
    }
    case 9n:
    {
      const tgt = nth(1n, ins);
      if (al_equal(tgt, "rt_tail_guard_chk")) {
        return 65535n;
      } else {
        return ((live & 61496n) | xaBeX64LvCallUseMask(tgt, callArityM));
      }
    }
    case 59n:
    {
      return ((live & 61496n) | (14326n | al_wrap((1n << (nth(1n, ins) & 63n)))));
    }
    case 1n:
    {
      return ((live & (131071n ^ al_wrap((1n << (nth(1n, ins) & 63n))))) | al_wrap((1n << (nth(2n, ins) & 63n))));
    }
    case 2n:
    case 14n:
    case 38n:
    case 135n:
    case 143n:
    {
      return ((live & (131071n ^ al_wrap((1n << (nth(1n, ins) & 63n))))) | al_wrap((1n << (nth(2n, ins) & 63n))));
    }
    case 3n:
    case 39n:
    case 136n:
    case 144n:
    {
      return (live | (al_wrap((1n << (nth(1n, ins) & 63n))) | al_wrap((1n << (nth(3n, ins) & 63n)))));
    }
    case 4n:
    case 15n:
    case 16n:
    case 70n:
    case 80n:
    case 84n:
    case 93n:
    case 132n:
    {
      return (live & (131071n ^ al_wrap((1n << (nth(1n, ins) & 63n)))));
    }
    case 10n:
    case 13n:
    {
      return ((live & 65535n) | al_wrap((1n << (nth(1n, ins) & 63n))));
    }
    case 11n:
    case 12n:
    case 31n:
    case 32n:
    case 33n:
    {
      const db = al_wrap((1n << (nth(1n, ins) & 63n)));
      if (al_truthy(xaPeepNopP(ins))) {
        return (live | db);
      } else {
        return ((live & 65535n) | db);
      }
    }
    case 17n:
    case 71n:
    case 79n:
    case 92n:
    {
      return (live | al_wrap((1n << (nth(2n, ins) & 63n))));
    }
    case 18n:
    {
      return (live | (16n | al_wrap((1n << (nth(1n, ins) & 63n)))));
    }
    case 19n:
    {
      return ((live & (131071n ^ al_wrap((1n << (nth(1n, ins) & 63n))))) | 16n);
    }
    case 20n:
    {
      return (live | 16n);
    }
    case 22n:
    case 28n:
    {
      return ((live & 65535n) | (al_wrap((1n << (nth(1n, ins) & 63n))) | al_wrap((1n << (nth(2n, ins) & 63n)))));
    }
    case 23n:
    case 24n:
    case 25n:
    case 26n:
    {
      return ((live & 65535n) | (al_wrap((1n << (nth(1n, ins) & 63n))) | al_wrap((1n << (nth(2n, ins) & 63n)))));
    }
    case 27n:
    case 163n:
    {
      const d = nth(1n, ins);
      const s = nth(2n, ins);
      if ((d === s)) {
        return (live & (131071n ^ (65536n | al_wrap((1n << (d & 63n))))));
      } else {
        return ((live & 65535n) | (al_wrap((1n << (d & 63n))) | al_wrap((1n << (s & 63n)))));
      }
    }
    case 29n:
    case 30n:
    {
      return (live | (65536n | (al_wrap((1n << (nth(1n, ins) & 63n))) | al_wrap((1n << (nth(2n, ins) & 63n))))));
    }
    case 34n:
    case 35n:
    case 36n:
    case 61n:
    case 62n:
    case 137n:
    case 138n:
    case 141n:
    {
      return (live | al_wrap((1n << (nth(1n, ins) & 63n))));
    }
    case 37n:
    {
      return (live | (al_wrap((1n << (nth(1n, ins) & 63n))) | al_wrap((1n << (nth(2n, ins) & 63n)))));
    }
    case 40n:
    case 42n:
    case 44n:
    case 120n:
    case 148n:
    {
      return ((live & (131071n ^ al_wrap((1n << (nth(1n, ins) & 63n))))) | (al_wrap((1n << (nth(2n, ins) & 63n))) | al_wrap((1n << (nth(3n, ins) & 63n)))));
    }
    case 41n:
    case 43n:
    case 45n:
    {
      return (live | (al_wrap((1n << (nth(1n, ins) & 63n))) | (al_wrap((1n << (nth(2n, ins) & 63n))) | al_wrap((1n << (nth(3n, ins) & 63n))))));
    }
    case 52n:
    {
      return ((live & (131071n ^ 4n)) | 1n);
    }
    case 54n:
    case 55n:
    {
      return (live | 194n);
    }
    case 56n:
    case 77n:
    case 78n:
    case 139n:
    {
      return ((live & (131071n ^ al_wrap((1n << (nth(1n, ins) & 63n))))) | al_wrap((1n << (nth(2n, ins) & 63n))));
    }
    case 57n:
    case 58n:
    case 67n:
    {
      return (live | (2n | al_wrap((1n << (nth(1n, ins) & 63n)))));
    }
    case 63n:
    case 64n:
    {
      return ((live & (131071n ^ 5n)) | (1n | al_wrap((1n << (nth(1n, ins) & 63n)))));
    }
    case 65n:
    case 66n:
    {
      return (live | (5n | al_wrap((1n << (nth(1n, ins) & 63n)))));
    }
    case 68n:
    {
      return (live & (131071n ^ 5n));
    }
    case 69n:
    {
      return ((live & (131071n ^ (65536n | al_wrap((1n << (nth(1n, ins) & 63n)))))) | al_wrap((1n << (nth(2n, ins) & 63n))));
    }
    case 72n:
    case 73n:
    {
      return (live | (al_wrap((1n << (nth(1n, ins) & 63n))) | al_wrap((1n << (nth(3n, ins) & 63n)))));
    }
    case 74n:
    {
      return ((live & 65535n) | (1n | (al_wrap((1n << (nth(1n, ins) & 63n))) | al_wrap((1n << (nth(3n, ins) & 63n))))));
    }
    case 76n:
    {
      return (live | (65536n | (al_wrap((1n << (nth(2n, ins) & 63n))) | al_wrap((1n << (nth(3n, ins) & 63n))))));
    }
    case 140n:
    {
      return (live | (65536n | al_wrap((1n << (nth(2n, ins) & 63n)))));
    }
    case 142n:
    {
      return (live | al_wrap((1n << (nth(1n, ins) & 63n))));
    }
    case 145n:
    {
      return ((live & (131071n ^ al_wrap((1n << (nth(2n, ins) & 63n))))) | al_wrap((1n << (nth(3n, ins) & 63n))));
    }
    case 150n:
    {
      return live;
    }
    case 91n:
    {
      return (live & 65535n);
    }
    case 81n:
    case 95n:
    case 97n:
    case 106n:
    case 111n:
    case 114n:
    case 121n:
    case 126n:
    case 127n:
    case 134n:
    case 171n:
    {
      return (live | al_wrap((1n << (nth(2n, ins) & 63n))));
    }
    case 96n:
    case 98n:
    case 107n:
    case 115n:
    case 122n:
    case 128n:
    case 151n:
    {
      return (live | al_wrap((1n << (nth(1n, ins) & 63n))));
    }
    case 82n:
    case 83n:
    case 85n:
    case 86n:
    case 87n:
    case 88n:
    case 89n:
    case 90n:
    case 94n:
    case 99n:
    case 100n:
    case 101n:
    case 102n:
    case 105n:
    case 108n:
    case 109n:
    case 110n:
    case 112n:
    case 113n:
    case 116n:
    case 117n:
    case 118n:
    case 119n:
    case 123n:
    case 124n:
    case 125n:
    case 129n:
    case 130n:
    case 131n:
    case 133n:
    case 152n:
    case 153n:
    case 154n:
    case 155n:
    case 156n:
    case 157n:
    case 158n:
    case 159n:
    case 160n:
    case 161n:
    case 162n:
    case 164n:
    case 165n:
    case 166n:
    case 167n:
    case 168n:
    case 169n:
    case 170n:
    case 172n:
    case 173n:
    case 174n:
    case 175n:
    case 176n:
    {
      return live;
    }
    default:
    {
      return 131071n;
    }
  }
}

/**
 * Summarize a straight-line basic-block body (reversed, excluding trailing terminator) in one O(|blk|) pass,
 * returning a packed fixnum `(fxor blk-use (fxshl blk-kill 17))` for O(1)-per-block fixpoint iteration.
 */
function xaBeX64LvBodyUd(revBody, u, k, callArityM) {
  if ((revBody === null)) {
    return (u | al_wrap((k << 17n)));
  } else {
    const ins = head(revBody);
    const op = head(ins);
    const rem = tail(revBody);
    switch (op) {
      case 0n:
      case 51n:
      case 75n:
      case 150n:
      case 82n:
      case 83n:
      case 85n:
      case 86n:
      case 87n:
      case 88n:
      case 89n:
      case 90n:
      case 94n:
      case 99n:
      case 100n:
      case 101n:
      case 102n:
      case 105n:
      case 108n:
      case 109n:
      case 110n:
      case 112n:
      case 113n:
      case 116n:
      case 117n:
      case 118n:
      case 119n:
      case 123n:
      case 124n:
      case 125n:
      case 129n:
      case 130n:
      case 131n:
      case 133n:
      case 152n:
      case 153n:
      case 154n:
      case 155n:
      case 156n:
      case 157n:
      case 158n:
      case 159n:
      case 160n:
      case 161n:
      case 162n:
      case 164n:
      case 165n:
      case 166n:
      case 167n:
      case 168n:
      case 169n:
      case 170n:
      case 172n:
      case 173n:
      case 174n:
      case 175n:
      case 176n:
      {
        return xaBeX64LvBodyUd(rem, u, k, callArityM);
      }
      case 9n:
      {
        const tgt = nth(1n, ins);
        if (al_equal(tgt, "rt_tail_guard_chk")) {
          return xaBeX64LvBodyUd(rem, 65535n, (k | 65536n), callArityM);
        } else {
          return xaBeX64LvBodyUd(rem, ((u & 61496n) | xaBeX64LvCallUseMask(tgt, callArityM)), (k | 69575n), callArityM);
        }
      }
      case 59n:
      {
        return xaBeX64LvBodyUd(rem, ((u & 61496n) | (14326n | al_wrap((1n << (nth(1n, ins) & 63n))))), (k | 69575n), callArityM);
      }
      case 1n:
      case 2n:
      case 14n:
      case 38n:
      case 56n:
      case 77n:
      case 78n:
      case 135n:
      case 139n:
      case 143n:
      {
        const db = al_wrap((1n << (nth(1n, ins) & 63n)));
        return xaBeX64LvBodyUd(rem, ((u & (131071n ^ db)) | al_wrap((1n << (nth(2n, ins) & 63n)))), (k | db), callArityM);
      }
      case 3n:
      case 39n:
      case 136n:
      case 144n:
      case 72n:
      case 73n:
      {
        return xaBeX64LvBodyUd(rem, (u | (al_wrap((1n << (nth(1n, ins) & 63n))) | al_wrap((1n << (nth(3n, ins) & 63n))))), k, callArityM);
      }
      case 4n:
      case 15n:
      case 16n:
      case 70n:
      case 80n:
      case 84n:
      case 93n:
      case 132n:
      {
        const db = al_wrap((1n << (nth(1n, ins) & 63n)));
        return xaBeX64LvBodyUd(rem, (u & (131071n ^ db)), (k | db), callArityM);
      }
      case 10n:
      case 13n:
      {
        return xaBeX64LvBodyUd(rem, ((u & 65535n) | al_wrap((1n << (nth(1n, ins) & 63n)))), (k | 65536n), callArityM);
      }
      case 11n:
      case 12n:
      case 31n:
      case 32n:
      case 33n:
      {
        const db = al_wrap((1n << (nth(1n, ins) & 63n)));
        if (al_truthy(xaPeepNopP(ins))) {
          return xaBeX64LvBodyUd(rem, (u | db), k, callArityM);
        } else {
          return xaBeX64LvBodyUd(rem, ((u & 65535n) | db), (k | 65536n), callArityM);
        }
      }
      case 17n:
      case 71n:
      case 79n:
      case 92n:
      {
        return xaBeX64LvBodyUd(rem, (u | al_wrap((1n << (nth(2n, ins) & 63n)))), k, callArityM);
      }
      case 18n:
      {
        return xaBeX64LvBodyUd(rem, (u | (16n | al_wrap((1n << (nth(1n, ins) & 63n))))), k, callArityM);
      }
      case 19n:
      {
        const db = al_wrap((1n << (nth(1n, ins) & 63n)));
        return xaBeX64LvBodyUd(rem, ((u & (131071n ^ db)) | 16n), (k | db), callArityM);
      }
      case 20n:
      {
        return xaBeX64LvBodyUd(rem, (u | 16n), k, callArityM);
      }
      case 22n:
      case 23n:
      case 24n:
      case 25n:
      case 26n:
      case 28n:
      {
        return xaBeX64LvBodyUd(rem, ((u & 65535n) | (al_wrap((1n << (nth(1n, ins) & 63n))) | al_wrap((1n << (nth(2n, ins) & 63n))))), (k | 65536n), callArityM);
      }
      case 27n:
      case 163n:
      {
        const d = nth(1n, ins);
        const s = nth(2n, ins);
        if ((d === s)) {
          const db = (65536n | al_wrap((1n << (d & 63n))));
          return xaBeX64LvBodyUd(rem, (u & (131071n ^ db)), (k | db), callArityM);
        } else {
          return xaBeX64LvBodyUd(rem, ((u & 65535n) | (al_wrap((1n << (d & 63n))) | al_wrap((1n << (s & 63n))))), (k | 65536n), callArityM);
        }
      }
      case 29n:
      case 30n:
      {
        return xaBeX64LvBodyUd(rem, (u | (65536n | (al_wrap((1n << (nth(1n, ins) & 63n))) | al_wrap((1n << (nth(2n, ins) & 63n)))))), k, callArityM);
      }
      case 34n:
      case 35n:
      case 36n:
      case 61n:
      case 62n:
      case 137n:
      case 138n:
      case 141n:
      case 142n:
      case 96n:
      case 98n:
      case 107n:
      case 115n:
      case 122n:
      case 128n:
      case 151n:
      {
        return xaBeX64LvBodyUd(rem, (u | al_wrap((1n << (nth(1n, ins) & 63n)))), k, callArityM);
      }
      case 37n:
      {
        return xaBeX64LvBodyUd(rem, (u | (al_wrap((1n << (nth(1n, ins) & 63n))) | al_wrap((1n << (nth(2n, ins) & 63n))))), k, callArityM);
      }
      case 40n:
      case 42n:
      case 44n:
      case 120n:
      case 148n:
      {
        const db = al_wrap((1n << (nth(1n, ins) & 63n)));
        return xaBeX64LvBodyUd(rem, ((u & (131071n ^ db)) | (al_wrap((1n << (nth(2n, ins) & 63n))) | al_wrap((1n << (nth(3n, ins) & 63n))))), (k | db), callArityM);
      }
      case 41n:
      case 43n:
      case 45n:
      {
        return xaBeX64LvBodyUd(rem, (u | (al_wrap((1n << (nth(1n, ins) & 63n))) | (al_wrap((1n << (nth(2n, ins) & 63n))) | al_wrap((1n << (nth(3n, ins) & 63n)))))), k, callArityM);
      }
      case 52n:
      {
        return xaBeX64LvBodyUd(rem, ((u & (131071n ^ 4n)) | 1n), (k | 4n), callArityM);
      }
      case 54n:
      case 55n:
      {
        return xaBeX64LvBodyUd(rem, (u | 194n), k, callArityM);
      }
      case 57n:
      case 58n:
      case 67n:
      {
        return xaBeX64LvBodyUd(rem, (u | (2n | al_wrap((1n << (nth(1n, ins) & 63n))))), k, callArityM);
      }
      case 63n:
      case 64n:
      {
        return xaBeX64LvBodyUd(rem, ((u & (131071n ^ 5n)) | (1n | al_wrap((1n << (nth(1n, ins) & 63n))))), (k | 5n), callArityM);
      }
      case 65n:
      case 66n:
      {
        return xaBeX64LvBodyUd(rem, (u | (5n | al_wrap((1n << (nth(1n, ins) & 63n))))), k, callArityM);
      }
      case 68n:
      {
        return xaBeX64LvBodyUd(rem, (u & (131071n ^ 5n)), (k | 5n), callArityM);
      }
      case 69n:
      {
        const db = (65536n | al_wrap((1n << (nth(1n, ins) & 63n))));
        return xaBeX64LvBodyUd(rem, ((u & (131071n ^ db)) | al_wrap((1n << (nth(2n, ins) & 63n)))), (k | db), callArityM);
      }
      case 74n:
      {
        return xaBeX64LvBodyUd(rem, ((u & 65535n) | (1n | (al_wrap((1n << (nth(1n, ins) & 63n))) | al_wrap((1n << (nth(3n, ins) & 63n)))))), (k | 65536n), callArityM);
      }
      case 76n:
      {
        return xaBeX64LvBodyUd(rem, (u | (65536n | (al_wrap((1n << (nth(2n, ins) & 63n))) | al_wrap((1n << (nth(3n, ins) & 63n)))))), k, callArityM);
      }
      case 140n:
      {
        return xaBeX64LvBodyUd(rem, (u | (65536n | al_wrap((1n << (nth(2n, ins) & 63n))))), k, callArityM);
      }
      case 145n:
      {
        const db = al_wrap((1n << (nth(2n, ins) & 63n)));
        return xaBeX64LvBodyUd(rem, ((u & (131071n ^ db)) | al_wrap((1n << (nth(3n, ins) & 63n)))), (k | db), callArityM);
      }
      case 91n:
      {
        return xaBeX64LvBodyUd(rem, (u & 65535n), (k | 65536n), callArityM);
      }
      case 81n:
      case 95n:
      case 97n:
      case 106n:
      case 111n:
      case 114n:
      case 121n:
      case 126n:
      case 127n:
      case 134n:
      case 171n:
      {
        return xaBeX64LvBodyUd(rem, (u | al_wrap((1n << (nth(2n, ins) & 63n)))), k, callArityM);
      }
      default:
      {
        return xaBeX64LvBodyUd(rem, 131071n, k, callArityM);
      }
    }
  }
}

/**
 * Split a flat x86-64 IR list into basic blocks at labels and unconditional terminators (keeping mid-block jccs
 * inside their block to keep block counts small), dropping unreferenced local labels inline (preserving `cold-first`),
 * tracking per-block `has-jcc-p` and whole-function `mv-ret-p` in a single pass.
 */
function xaBeX64LvSplit(xs, refM, coldFirst, bid, curLbls, curRev, curJcc, mvP, blksAcc, lblMap) {
  if ((xs === null)) {
    const bFinal = (
      ((curLbls === null) && (curRev === null))
        ? blksAcc
        : cons([bid, reverse(curLbls), curRev, null, curJcc], blksAcc)
    );
    return [reverse(bFinal), lblMap, mvP];
  } else {
    const ins = head(xs);
    const op = head(ins);
    if ((op === 0n)) {
      const lbl = nth(1n, ins);
      if (((!(refM === null)) &&
        al_truthy(xaBeX64PeepLocalLblP(lbl)) &&
        (!refM.has(lbl)) &&
        (!(al_equal(ins, coldFirst))))) {
        return xaBeX64LvSplit(tail(xs), refM, coldFirst, bid, curLbls, curRev, curJcc, mvP, blksAcc, lblMap);
      } else if ((curRev === null)) {
        return xaBeX64LvSplit(tail(xs), refM, coldFirst, bid, cons(ins, curLbls), null, null, mvP, blksAcc, mapPut(lblMap, lbl, bid));
      } else {
        const nbid = al_wrap((bid + 1n));
        return xaBeX64LvSplit(tail(xs), refM, coldFirst, nbid, [ins], null, null, mvP, cons([bid, reverse(curLbls), curRev, true, curJcc], blksAcc), mapPut(lblMap, lbl, nbid));
      }
    } else if (((op === 7n) || (op === 8n) || (op === 21n) || (op === 60n))) {
      const nbid = al_wrap((bid + 1n));
      return xaBeX64LvSplit(tail(xs), refM, coldFirst, nbid, null, null, null, mvP, cons([bid, reverse(curLbls), cons(ins, curRev), null, curJcc], blksAcc), lblMap);
    } else if (((op === 5n) || (op === 6n))) {
      return xaBeX64LvSplit(tail(xs), refM, coldFirst, bid, curLbls, cons(ins, curRev), true, mvP, blksAcc, lblMap);
    } else {
      const mv1 = (
        al_truthy(mvP)
          ? mvP
          : (
            (
              al_bool((op === 71n)) &&
              (al_bool((nth(1n, ins) === 216n)) || al_bool((nth(1n, ins) === 224n)))
            ) ||
            (al_bool((op === 70n)) && al_bool((nth(2n, ins) === 224n)))
          )
      );
      return xaBeX64LvSplit(tail(xs), refM, coldFirst, bid, curLbls, cons(ins, curRev), curJcc, mv1, blksAcc, lblMap);
    }
  }
}

/** Walk one block's reversed instruction list backward to compute its live-in 17-bit mask (for blocks with mid-block jccs). */
function xaBeX64LvBlkIn(revInsts, live, lblToBid, liveInM, callArityM, retMask) {
  if ((revInsts === null)) {
    return live;
  } else {
    return xaBeX64LvBlkIn(tail(revInsts), xaBeX64LvStep(head(revInsts), live, lblToBid, liveInM, callArityM, retMask), lblToBid, liveInM, callArityM, retMask);
  }
}

/**
 * Precompute per-block `(blk-use, blk-kill, term-kind, term-arg)` summaries for blocks without mid-block jccs so
 * fixpoint sweeps run in O(1)/block; blocks with mid-block jccs use `term-kind = 4` (`lv-blk-in`).
 */
function xaBeX64LvPrepBlks(blksList, lblToBid, callArityM, retMask, acc) {
  if ((blksList === null)) {
    return xaAirListToVec(reverse(acc));
  } else {
    const b = head(blksList);
    const revInsts = al_at(b, 2n);
    const ftP = al_at(b, 3n);
    const hasJcc = al_at(b, 4n);
    if (al_truthy(hasJcc)) {
      return xaBeX64LvPrepBlks(tail(blksList), lblToBid, callArityM, retMask, cons([al_at(b, 0n), al_at(b, 1n), revInsts, ftP, 0n, 0n, 4n, 0n], acc));
    } else {
      const lastIns = (pairp(revInsts) ? head(revInsts) : null);
      const lop = ((lastIns === null) ? -1n : head(lastIns));
      if (((lop === 7n) || (lop === 8n))) {
        const tgt = nth(1n, lastIns);
        const tbid = lblToBid.get(tgt);
        const uk = xaBeX64LvBodyUd(tail(revInsts), 0n, 0n, callArityM);
        if ((!(tbid === null))) {
          return xaBeX64LvPrepBlks(tail(blksList), lblToBid, callArityM, retMask, cons([al_at(b, 0n), al_at(b, 1n), revInsts, null, (uk & 131071n), (uk >> 17n), 2n, tbid], acc));
        } else {
          return xaBeX64LvPrepBlks(tail(blksList), lblToBid, callArityM, retMask, cons(
            [
              al_at(b, 0n),
              al_at(b, 1n),
              revInsts,
              null,
              (uk & 131071n),
              (uk >> 17n),
              3n,
              ((retMask & 49160n) | xaBeX64LvCallUseMask(tgt, callArityM))
            ],
            acc
          ));
        }
      } else if ((lop === 21n)) {
        const uk = xaBeX64LvBodyUd(tail(revInsts), 0n, 0n, callArityM);
        return xaBeX64LvPrepBlks(tail(blksList), lblToBid, callArityM, retMask, cons([al_at(b, 0n), al_at(b, 1n), revInsts, null, (uk & 131071n), (uk >> 17n), 3n, retMask], acc));
      } else if ((lop === 60n)) {
        const uk = xaBeX64LvBodyUd(tail(revInsts), 0n, 0n, callArityM);
        return xaBeX64LvPrepBlks(tail(blksList), lblToBid, callArityM, retMask, cons([al_at(b, 0n), al_at(b, 1n), revInsts, null, (uk & 131071n), (uk >> 17n), 3n, 65535n], acc));
      } else {
        const uk = xaBeX64LvBodyUd(revInsts, 0n, 0n, callArityM);
        return xaBeX64LvPrepBlks(tail(blksList), lblToBid, callArityM, retMask, cons([al_at(b, 0n), al_at(b, 1n), revInsts, ftP, (uk & 131071n), (uk >> 17n), 0n, 0n], acc));
      }
    }
  }
}

/** One backward sweep over blocks `nb-1 .. 0` using O(1) summaries for straight-line blocks and `lv-blk-in` for jcc blocks. */
function xaBeX64LvSweep(blks, i, nb, lblToBid, liveInM, callArityM, retMask, chg) {
  if ((i < 0n)) {
    return cons(liveInM, chg);
  } else {
    const blk = al_vec_ref(blks, i);
    const ftP = al_at(blk, 3n);
    const tk = al_at(blk, 6n);
    const ftRaw = ((al_truthy(ftP) && (al_wrap((i + 1n)) < nb)) ? liveInM.get(al_wrap((i + 1n))) : null);
    const ftIn = ((ftRaw === null) ? 0n : ftRaw);
    const oldRaw = liveInM.get(i);
    const oldIn = ((oldRaw === null) ? 0n : oldRaw);
    const newIn = (
      (tk === 4n)
        ? xaBeX64LvBlkIn(al_at(blk, 2n), ftIn, lblToBid, liveInM, callArityM, retMask)
        : (() => {
          const ta = al_at(blk, 7n);
          const liveTerm = (() => {
            switch (tk) {
              case 0n:
              {
                return ftIn;
              }
              case 2n:
              {
                const tr = liveInM.get(ta);
                if ((tr === null)) {
                  return 0n;
                } else {
                  return tr;
                }
              }
              default:
              {
                return ta;
              }
            }
          })();
          return (al_at(blk, 4n) | (liveTerm & (131071n ^ al_at(blk, 5n))));
        })()
    );
    if ((newIn === oldIn)) {
      return xaBeX64LvSweep(blks, al_wrap((i - 1n)), nb, lblToBid, liveInM, callArityM, retMask, chg);
    } else {
      return xaBeX64LvSweep(blks, al_wrap((i - 1n)), nb, lblToBid, mapPut(liveInM, i, newIn), callArityM, retMask, true);
    }
  }
}

/** Run backward liveness fixpoint (bounded at 24 iterations; returns nil on non-convergence to fail closed). */
function xaBeX64LvSolve(blks, nb, lblToBid, liveInM, callArityM, retMask, iter) {
  if ((iter >= 24n)) {
    return null;
  } else {
    const sr = xaBeX64LvSweep(blks, al_wrap((nb - 1n)), nb, lblToBid, liveInM, callArityM, retMask, null);
    if (al_truthy(tail(sr))) {
      return xaBeX64LvSolve(blks, nb, lblToBid, head(sr), callArityM, retMask, al_wrap((iter + 1n)));
    } else {
      return head(sr);
    }
  }
}

/**
 * Check whether `ins` is a pure single-GPR-defining instruction safe to delete when its destination is dead
 * (respecting stack-only loads for non-faulting safety and requiring flags dead for flag-setting ops).
 */
function xaBeX64LvDeadDefP(ins, live) {
  const op = head(ins);
  switch (op) {
    case 1n:
    case 4n:
    case 14n:
    case 15n:
    case 16n:
    case 56n:
    case 70n:
    case 141n:
    case 148n:
    {
      const d = nth(1n, ins);
      return (
        al_bool((!(d === 4n))) &&
        (al_bool((!(d === 5n))) && al_bool(((live & al_wrap((1n << (d & 63n)))) === 0n)))
      );
    }
    case 76n:
    case 140n:
    case 145n:
    {
      const d = nth(2n, ins);
      return (
        al_bool((!(d === 4n))) &&
        (al_bool((!(d === 5n))) && al_bool(((live & al_wrap((1n << (d & 63n)))) === 0n)))
      );
    }
    case 2n:
    case 38n:
    case 135n:
    case 143n:
    {
      const d = nth(1n, ins);
      return (
        al_bool((nth(2n, ins) === 5n)) &&
        (
          al_bool((!(d === 4n))) &&
          (al_bool((!(d === 5n))) && al_bool(((live & al_wrap((1n << (d & 63n)))) === 0n)))
        )
      );
    }
    case 11n:
    case 12n:
    case 23n:
    case 24n:
    case 25n:
    case 26n:
    case 27n:
    case 31n:
    case 32n:
    case 33n:
    case 34n:
    case 35n:
    case 36n:
    case 37n:
    case 61n:
    case 62n:
    case 69n:
    case 77n:
    case 137n:
    case 138n:
    case 163n:
    {
      const d = nth(1n, ins);
      return (
        al_bool((!(d === 4n))) &&
        (
          al_bool((!(d === 5n))) &&
          (al_bool(((live & al_wrap((1n << (d & 63n)))) === 0n)) && al_bool(((live & 65536n) === 0n)))
        )
      );
    }
    default:
    {
      return null;
    }
  }
}

/**
 * Retarget a single-def producer instruction's destination GPR from `r` to `dst`, returning the rewritten
 * instruction (or `'drop` if `(1 dst dst)`), or nil when `ins` is not a retargetable producer of `r`.
 */
function xaBeX64LvRetargetProd(ins, r, dst, flagFreeOnlyP) {
  const op = head(ins);
  switch (op) {
    case 1n:
    {
      if ((nth(1n, ins) === r)) {
        if ((dst === nth(2n, ins))) {
          return sym("drop");
        } else {
          return [1n, dst, nth(2n, ins)];
        }
      } else {
        return null;
      }
    }
    case 4n:
    case 15n:
    case 16n:
    case 56n:
    case 70n:
    case 80n:
    case 84n:
    case 93n:
    case 132n:
    {
      if ((nth(1n, ins) === r)) {
        return [op, dst, nth(2n, ins)];
      } else {
        return null;
      }
    }
    case 2n:
    case 14n:
    case 38n:
    case 135n:
    case 143n:
    {
      if ((nth(1n, ins) === r)) {
        return [op, dst, nth(2n, ins), nth(3n, ins)];
      } else {
        return null;
      }
    }
    case 145n:
    {
      if ((nth(2n, ins) === r)) {
        return [145n, nth(1n, ins), dst, nth(3n, ins)];
      } else {
        return null;
      }
    }
    case 148n:
    {
      if ((nth(1n, ins) === r)) {
        return [148n, dst, nth(2n, ins), nth(3n, ins), nth(4n, ins), nth(5n, ins)];
      } else {
        return null;
      }
    }
    case 40n:
    case 42n:
    case 44n:
    case 120n:
    {
      if ((nth(1n, ins) === r)) {
        const t4 = tail(tail(tail(tail(ins))));
        if (pairp(t4)) {
          return [op, dst, nth(2n, ins), nth(3n, ins), head(t4)];
        } else {
          return [op, dst, nth(2n, ins), nth(3n, ins)];
        }
      } else {
        return null;
      }
    }
    case 163n:
    {
      if (((!al_truthy(flagFreeOnlyP)) && (nth(1n, ins) === r) && (nth(2n, ins) === r))) {
        return [163n, dst, dst];
      } else {
        return null;
      }
    }
    case 69n:
    case 78n:
    case 139n:
    {
      if (((!al_truthy(flagFreeOnlyP)) && (nth(1n, ins) === r))) {
        return [op, dst, nth(2n, ins)];
      } else {
        return null;
      }
    }
    case 77n:
    {
      if (((!al_truthy(flagFreeOnlyP)) && (nth(1n, ins) === r))) {
        return [77n, dst, nth(2n, ins), nth(3n, ins)];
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

/** Retarget a 2-op read-modify-write ALU instruction on `r` to operate on `dst` (when `dst` is not its rhs). */
function xaBeX64LvRetargetRmw(ins, r, dst) {
  const op = head(ins);
  switch (op) {
    case 11n:
    case 12n:
    case 31n:
    case 32n:
    case 33n:
    case 34n:
    case 35n:
    case 36n:
    {
      if ((nth(1n, ins) === r)) {
        return [op, dst, nth(2n, ins)];
      } else {
        return null;
      }
    }
    case 61n:
    case 62n:
    {
      if ((nth(1n, ins) === r)) {
        return [op, dst];
      } else {
        return null;
      }
    }
    case 23n:
    case 24n:
    case 25n:
    case 26n:
    case 27n:
    case 37n:
    {
      if (((nth(1n, ins) === r) && (!(nth(2n, ins) === dst)))) {
        return [op, dst, ((nth(2n, ins) === r) ? dst : nth(2n, ins))];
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

/** Extract the read GPR bitmask of a flag-free producer instruction (for 1-instruction commute hazard check). */
function xaBeX64LvProdUseMask(ins) {
  switch (head(ins)) {
    case 1n:
    case 2n:
    case 14n:
    case 38n:
    case 56n:
    case 135n:
    case 143n:
    {
      return al_wrap((1n << (nth(2n, ins) & 63n)));
    }
    case 145n:
    {
      return al_wrap((1n << (nth(3n, ins) & 63n)));
    }
    case 40n:
    case 42n:
    case 44n:
    case 120n:
    case 148n:
    {
      return (al_wrap((1n << (nth(2n, ins) & 63n))) | al_wrap((1n << (nth(3n, ins) & 63n))));
    }
    default:
    {
      return 0n;
    }
  }
}

/**
 * Fold `(14 r base disp)` into a directly following memory op `ins1` whose base is `r` (when `r` is dead after `ins1`,
 * even when `dst != r`), returning the folded memory op or nil.
 */
function xaBeX64LvFoldLeaMem(r, base, disp, ins1) {
  const op1 = head(ins1);
  if ((((op1 === 2n) || (op1 === 38n) || (op1 === 135n) || (op1 === 143n)) && (nth(2n, ins1) === r))) {
    const sum_2 = (disp + nth(3n, ins1));
    if ((al_truthy(xaBeX64I32Fits(sum_2)) && (!((base === 5n) && (sum_2 < 0n))))) {
      return [op1, nth(1n, ins1), base, sum_2];
    } else {
      return null;
    }
  } else if ((((op1 === 3n) || (op1 === 39n) || (op1 === 136n) || (op1 === 144n)) &&
    (nth(1n, ins1) === r) &&
    (!(nth(3n, ins1) === r)))) {
    const sum_2 = (disp + nth(2n, ins1));
    if ((al_truthy(xaBeX64I32Fits(sum_2)) && (!((base === 5n) && (sum_2 < 0n))))) {
      return [op1, base, sum_2, nth(3n, ins1)];
    } else {
      return null;
    }
  } else if ((((op1 === 40n) || (op1 === 42n) || (op1 === 44n) || (op1 === 120n)) &&
    (nth(2n, ins1) === r) &&
    (!(nth(3n, ins1) === r)) &&
    al_truthy(xaBeX64SibRegsOkP(base, nth(3n, ins1))))) {
    const t4 = tail(tail(tail(tail(ins1))));
    const disp2 = (pairp(t4) ? head(t4) : 0n);
    const sum_2 = (disp + disp2);
    if ((al_truthy(xaBeX64I32Fits(sum_2)) && (!((base === 5n) && (sum_2 < 0n))))) {
      if ((sum_2 === 0n)) {
        return [op1, nth(1n, ins1), base, nth(3n, ins1)];
      } else {
        return [op1, nth(1n, ins1), base, nth(3n, ins1), sum_2];
      }
    } else {
      return null;
    }
  } else if ((((op1 === 41n) || (op1 === 43n) || (op1 === 45n)) &&
    (nth(1n, ins1) === r) &&
    (!(nth(2n, ins1) === r)) &&
    (!(nth(3n, ins1) === r)) &&
    al_truthy(xaBeX64SibRegsOkP(base, nth(2n, ins1))))) {
    const t4 = tail(tail(tail(tail(ins1))));
    const disp2 = (pairp(t4) ? head(t4) : 0n);
    const sum_2 = (disp + disp2);
    if ((al_truthy(xaBeX64I32Fits(sum_2)) && (!((base === 5n) && (sum_2 < 0n))))) {
      if ((sum_2 === 0n)) {
        return [op1, base, nth(2n, ins1), nth(3n, ins1)];
      } else {
        return [op1, base, nth(2n, ins1), nth(3n, ins1), sum_2];
      }
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/** Check whether a flag-free instruction `ins` touches (reads or writes) register `r` (for `setcc+cmovcc` collapse). */
function xaBeX64LvTranspTouchesP(ins, r) {
  const op = head(ins);
  switch (op) {
    case 4n:
    case 15n:
    case 16n:
    {
      return al_bool((nth(1n, ins) === r));
    }
    case 1n:
    case 2n:
    case 14n:
    case 38n:
    case 135n:
    case 143n:
    {
      return (al_bool((nth(1n, ins) === r)) || al_bool((nth(2n, ins) === r)));
    }
    case 148n:
    {
      return (
        al_bool((nth(1n, ins) === r)) ||
        (al_bool((nth(2n, ins) === r)) || al_bool((nth(3n, ins) === r)))
      );
    }
    default:
    {
      return true;
    }
  }
}

/** Check whether `ins` is a pure flag-free GPR/load op safe to keep across `setcc+movzx+test+cmovcc` collapse. */
function xaBeX64LvCmovTranspP(ins) {
  switch (head(ins)) {
    case 1n:
    case 2n:
    case 4n:
    case 14n:
    case 15n:
    case 16n:
    case 38n:
    case 135n:
    case 143n:
    case 148n:
    {
      return true;
    }
    default:
    {
      return null;
    }
  }
}

/** Scan up to `rem` flag-transparent instructions after `test r, r` to find a `(76 "e"|"ne" dst src)` with flags dead. */
function xaBeX64LvFindCmovPost(xs, ls, rem, postAcc) {
  if ((xs === null)) {
    return null;
  } else {
    const x = head(xs);
    const lx = head(ls);
    const op = head(x);
    if (((op === 76n) &&
      (al_equal(nth(1n, x), "e") || al_equal(nth(1n, x), "ne")) &&
      ((lx & 65536n) === 0n))) {
      return [reverse(postAcc), x, lx, tail(xs), tail(ls)];
    } else if (((rem > 0n) && al_truthy(xaBeX64LvCmovTranspP(x)))) {
      return xaBeX64LvFindCmovPost(tail(xs), tail(ls), al_wrap((rem - 1n)), cons(x, postAcc));
    } else {
      return null;
    }
  }
}

/** Scan up to `rem` flag-transparent instructions (not touching `r`) after `movzx-rb r` to find `(28 r r)` + `cmovcc`. */
function xaBeX64LvFindCmovPre(r, xs, ls, rem, preAcc) {
  if ((xs === null)) {
    return null;
  } else {
    const x = head(xs);
    const lx = head(ls);
    const op = head(x);
    if (((op === 28n) &&
      (nth(1n, x) === r) &&
      (nth(2n, x) === r) &&
      ((lx & al_wrap((1n << (r & 63n)))) === 0n))) {
      const post = xaBeX64LvFindCmovPost(tail(xs), tail(ls), 2n, null);
      if ((post === null)) {
        return null;
      } else {
        return cons(reverse(preAcc), post);
      }
    } else if (((rem > 0n) &&
      al_truthy(xaBeX64LvCmovTranspP(x)) &&
      (!(al_truthy(xaBeX64LvTranspTouchesP(x, r)))))) {
      return xaBeX64LvFindCmovPre(r, tail(xs), tail(ls), al_wrap((rem - 1n)), cons(x, preAcc));
    } else {
      return null;
    }
  }
}

/** Prepend a reversed list of rewritten instructions onto `(out . out-lives)` recomputing exact live-after masks. */
function xaBeX64LvPrependRewritten(revXs, live, out, outLives, lblToBid, liveInM, callArityM, retMask) {
  if ((revXs === null)) {
    return [live, out, outLives];
  } else {
    const x = head(revXs);
    const nl = xaBeX64LvStep(x, live, lblToBid, liveInM, callArityM, retMask);
    return xaBeX64LvPrependRewritten(tail(revXs), nl, cons(x, out), cons(live, outLives), lblToBid, liveInM, callArityM, retMask);
  }
}

/** Return the bitmask of GPRs read or written by a straight-line instruction allowed inside spill-cache promotion, or -1 if disallowed. */
function xaBeX64LvScRwMask(ins, off) {
  const op = head(ins);
  switch (op) {
    case 1n:
    case 22n:
    case 23n:
    case 24n:
    case 25n:
    case 26n:
    case 27n:
    case 28n:
    case 37n:
    case 56n:
    case 77n:
    case 163n:
    {
      return (al_wrap((1n << (nth(1n, ins) & 63n))) | al_wrap((1n << (nth(2n, ins) & 63n))));
    }
    case 4n:
    case 10n:
    case 11n:
    case 12n:
    case 13n:
    case 15n:
    case 16n:
    case 31n:
    case 32n:
    case 33n:
    case 34n:
    case 35n:
    case 36n:
    case 61n:
    case 62n:
    case 70n:
    case 141n:
    {
      return al_wrap((1n << (nth(1n, ins) & 63n)));
    }
    case 71n:
    {
      return al_wrap((1n << (nth(2n, ins) & 63n)));
    }
    case 150n:
    {
      return 0n;
    }
    case 2n:
    case 38n:
    case 135n:
    case 143n:
    {
      return (al_wrap((1n << (nth(1n, ins) & 63n))) | al_wrap((1n << (nth(2n, ins) & 63n))));
    }
    case 14n:
    {
      if (((nth(2n, ins) === 5n) && (nth(3n, ins) < 0n))) {
        return -1n;
      } else {
        return (al_wrap((1n << (nth(1n, ins) & 63n))) | al_wrap((1n << (nth(2n, ins) & 63n))));
      }
    }
    case 3n:
    case 39n:
    case 136n:
    case 144n:
    {
      if (((nth(1n, ins) === 5n) &&
        (nth(2n, ins) <= al_wrap((off + 7n))) &&
        (nth(2n, ins) >= al_wrap((off - 7n))))) {
        return -1n;
      } else {
        return (al_wrap((1n << (nth(1n, ins) & 63n))) | al_wrap((1n << (nth(3n, ins) & 63n))));
      }
    }
    case 142n:
    {
      if (((nth(1n, ins) === 5n) &&
        (nth(2n, ins) <= al_wrap((off + 7n))) &&
        (nth(2n, ins) >= al_wrap((off - 7n))))) {
        return -1n;
      } else {
        return al_wrap((1n << (nth(1n, ins) & 63n)));
      }
    }
    case 40n:
    case 42n:
    case 44n:
    case 120n:
    {
      return (al_wrap((1n << (nth(1n, ins) & 63n))) | (al_wrap((1n << (nth(2n, ins) & 63n))) | al_wrap((1n << (nth(3n, ins) & 63n)))));
    }
    case 148n:
    {
      if (((nth(2n, ins) === 5n) && (nth(5n, ins) < 0n))) {
        return -1n;
      } else {
        return (al_wrap((1n << (nth(1n, ins) & 63n))) | (al_wrap((1n << (nth(2n, ins) & 63n))) | al_wrap((1n << (nth(3n, ins) & 63n)))));
      }
    }
    case 41n:
    case 43n:
    case 45n:
    {
      if ((nth(1n, ins) === 5n)) {
        return -1n;
      } else {
        return (al_wrap((1n << (nth(1n, ins) & 63n))) | (al_wrap((1n << (nth(2n, ins) & 63n))) | al_wrap((1n << (nth(3n, ins) & 63n)))));
      }
    }
    case 76n:
    {
      return (al_wrap((1n << (nth(2n, ins) & 63n))) | al_wrap((1n << (nth(3n, ins) & 63n))));
    }
    case 140n:
    {
      return al_wrap((1n << (nth(2n, ins) & 63n)));
    }
    case 145n:
    {
      return (al_wrap((1n << (nth(2n, ins) & 63n))) | al_wrap((1n << (nth(3n, ins) & 63n))));
    }
    default:
    {
      return -1n;
    }
  }
}

/** Pick a free caller-saved GPR from `(10 0 1 2 6 7 8 9)` not set in `busy-m`, preferring `pref` when eligible. */
function xaBeX64LvPickFreeSc(pref, busyM, cands) {
  if (((pref >= 0n) &&
    ((pref === 0n) ||
      (pref === 1n) ||
      (pref === 2n) ||
      (pref === 6n) ||
      (pref === 7n) ||
      (pref === 8n) ||
      (pref === 9n) ||
      (pref === 10n)) &&
    ((busyM & al_wrap((1n << (pref & 63n)))) === 0n))) {
    return pref;
  } else if ((cands === null)) {
    return -1n;
  } else if (((busyM & al_wrap((1n << (head(cands) & 63n)))) === 0n)) {
    return head(cands);
  } else {
    return xaBeX64LvPickFreeSc(-1n, busyM, tail(cands));
  }
}

/**
 * Scan up to `steps` straight-line instructions after `(3 5 off 11)` for a reload `(2 r_use 5 off)` where a free
 * caller-saved GPR can cache `[rbp+off]` in place of `r11`, avoiding the store-to-load reload stall.
 */
function xaBeX64LvScFind(xs, ls, off, steps, busyM, midRev) {
  if (((xs === null) || (steps <= 0n))) {
    return null;
  } else {
    const x = head(xs);
    const lx = head(ls);
    const xop = head(x);
    if (((xop === 2n) &&
      (nth(2n, x) === 5n) &&
      (nth(3n, x) === off) &&
      (!(nth(1n, x) === 4n)) &&
      (!(nth(1n, x) === 5n)))) {
      const rUse = nth(1n, x);
      const rf = xaBeX64LvPickFreeSc(rUse, busyM, [10n, 0n, 1n, 2n, 6n, 7n, 8n, 9n]);
      if ((rf < 0n)) {
        return null;
      } else {
        return [rf, rUse, midRev, lx, tail(xs), tail(ls)];
      }
    } else {
      const rw = xaBeX64LvScRwMask(x, off);
      if ((rw < 0n)) {
        return null;
      } else {
        return xaBeX64LvScFind(tail(xs), tail(ls), off, al_wrap((steps - 1n)), (busyM | (lx | rw)), cons(x, midRev));
      }
    }
  }
}

/**
 * Try Rule 5/5b/5c/6 when the next emitted instruction `o0` is a register move `(1 dst r)` with `r` dead in `l0`,
 * returning `(list next-rem nlive new-out new-lives)` or nil.
 */
function xaBeX64LvTryMovNext(ins, op, rem, o0, l0, out, outLives, lblToBid, liveInM, callArityM, retMask) {
  const dst = nth(1n, o0);
  const r = nth(2n, o0);
  if (((dst === r) ||
    (dst === 4n) ||
    (dst === 5n) ||
    (r === 4n) ||
    (r === 5n) ||
    (!((l0 & al_wrap((1n << (r & 63n)))) === 0n)))) {
    return null;
  } else {
    const rw1 = xaBeX64LvRetargetProd(ins, r, dst, null);
    if ((!(rw1 === null))) {
      if (al_eq(rw1, sym("drop"))) {
        return [rem, l0, tail(out), tail(outLives)];
      } else {
        const nlive = xaBeX64LvStep(rw1, l0, lblToBid, liveInM, callArityM, retMask);
        return [rem, nlive, cons(rw1, tail(out)), cons(l0, tail(outLives))];
      }
    } else if ((((op === 23n) || (op === 25n) || (op === 26n) || (op === 27n) || (op === 37n)) &&
      (nth(1n, ins) === r) &&
      (nth(2n, ins) === dst))) {
      const nins = [op, dst, r];
      const nlive = xaBeX64LvStep(nins, l0, lblToBid, liveInM, callArityM, retMask);
      return [rem, nlive, cons(nins, tail(out)), cons(l0, tail(outLives))];
    } else if ((((op === 11n) || (op === 12n)) &&
      (nth(1n, ins) === r) &&
      ((l0 & 65536n) === 0n) &&
      al_truthy((() => {
        const disp = ((op === 11n) ? nth(2n, ins) : al_wrap((0n - nth(2n, ins))));
        return xaBeX64I32Fits(disp);
      })()))) {
      const disp = ((op === 11n) ? nth(2n, ins) : al_wrap((0n - nth(2n, ins))));
      const nins = ((disp === 0n) ? [1n, dst, r] : [14n, dst, r, disp]);
      const nlive = xaBeX64LvStep(nins, l0, lblToBid, liveInM, callArityM, retMask);
      return [rem, nlive, cons(nins, tail(out)), cons(l0, tail(outLives))];
    } else if (((op === 23n) &&
      (nth(1n, ins) === r) &&
      ((l0 & 65536n) === 0n) &&
      al_truthy((() => {
        const s = nth(2n, ins);
        return (
          al_bool((!(s === 4n))) &&
          (al_bool((!(s === 5n))) && (al_bool((!((r & 7n) === 4n))) || al_bool((!((s & 7n) === 4n)))))
        );
      })()))) {
      const s = nth(2n, ins);
      const swp = al_bool(((s & 7n) === 4n));
      const nins = [148n, dst, (al_truthy(swp) ? s : r), (al_truthy(swp) ? r : s), 0n, 0n];
      const nlive = xaBeX64LvStep(nins, l0, lblToBid, liveInM, callArityM, retMask);
      return [rem, nlive, cons(nins, tail(out)), cons(l0, tail(outLives))];
    } else if (pairp(rem)) {
      const aluRw = xaBeX64LvRetargetRmw(ins, r, dst);
      if ((aluRw === null)) {
        return null;
      } else {
        const prodRw = xaBeX64LvRetargetProd(head(rem), r, dst, null);
        if ((prodRw === null)) {
          return null;
        } else {
          const lMid = xaBeX64LvStep(aluRw, l0, lblToBid, liveInM, callArityM, retMask);
          if (al_eq(prodRw, sym("drop"))) {
            return [tail(rem), lMid, cons(aluRw, tail(out)), cons(l0, tail(outLives))];
          } else {
            const lPre = xaBeX64LvStep(prodRw, lMid, lblToBid, liveInM, callArityM, retMask);
            return [tail(rem), lPre, cons(prodRw, cons(aluRw, tail(out))), cons(lMid, cons(l0, tail(outLives)))];
          }
        }
      }
    } else {
      return null;
    }
  }
}

/**
 * Try Rule 5d/7 (1-instruction commute past `o0` into `o1 = (1 dst r)` with `r` dead in `l1`),
 * returning `(list nlive new-out new-lives)` or nil.
 */
function xaBeX64LvTryMovNext2(ins, op, o0, o1, l1, out, outLives, lblToBid, liveInM, callArityM, retMask) {
  const op0 = head(o0);
  const dst = nth(1n, o1);
  const r = nth(2n, o1);
  if (((dst === r) ||
    (dst === 4n) ||
    (dst === 5n) ||
    (r === 4n) ||
    (r === 5n) ||
    (!((l1 & al_wrap((1n << (r & 63n)))) === 0n)))) {
    return null;
  } else if ((((op === 11n) || (op === 12n)) &&
    (nth(1n, ins) === r) &&
    ((l1 & 65536n) === 0n) &&
    ((op0 === 1n) || (op0 === 2n) || (op0 === 4n) || (op0 === 14n)) &&
    (!(nth(1n, o0) === r)) &&
    (!(nth(1n, o0) === dst)) &&
    ((op0 === 4n) || (!(nth(2n, o0) === r))) &&
    al_truthy(xaBeX64I32Fits(((op === 11n) ? nth(2n, ins) : al_wrap((0n - nth(2n, ins)))))))) {
    const disp = ((op === 11n) ? nth(2n, ins) : al_wrap((0n - nth(2n, ins))));
    const nins = ((disp === 0n) ? [1n, dst, r] : [14n, dst, r, disp]);
    const lMid = xaBeX64LvStep(nins, l1, lblToBid, liveInM, callArityM, retMask);
    const nlive = xaBeX64LvStep(o0, lMid, lblToBid, liveInM, callArityM, retMask);
    return [nlive, cons(o0, cons(nins, tail(tail(out)))), cons(lMid, cons(l1, tail(tail(outLives))))];
  } else if (((op0 === 1n) || (op0 === 4n) || (op0 === 14n))) {
    const rw = xaBeX64LvRetargetProd(ins, r, dst, true);
    if ((rw === null)) {
      return null;
    } else {
      const d0 = nth(1n, o0);
      const u0 = ((op0 === 4n) ? 0n : al_wrap((1n << (nth(2n, o0) & 63n))));
      const uins = xaBeX64LvProdUseMask(ins);
      if ((((u0 & al_wrap((1n << (r & 63n)))) === 0n) &&
        ((al_wrap((1n << (d0 & 63n))) & ((al_wrap((1n << (r & 63n))) | al_wrap((1n << (dst & 63n)))) | uins)) === 0n))) {
        const rest2 = tail(tail(out));
        const rest2L = tail(tail(outLives));
        if (al_eq(rw, sym("drop"))) {
          const nlive = xaBeX64LvStep(o0, l1, lblToBid, liveInM, callArityM, retMask);
          return [nlive, cons(o0, rest2), cons(l1, rest2L)];
        } else {
          const lMid = xaBeX64LvStep(rw, l1, lblToBid, liveInM, callArityM, retMask);
          const nlive = xaBeX64LvStep(o0, lMid, lblToBid, liveInM, callArityM, retMask);
          return [nlive, cons(o0, cons(rw, rest2)), cons(lMid, cons(l1, rest2L))];
        }
      } else {
        return null;
      }
    }
  } else {
    return null;
  }
}

/**
 * Rewrite one basic block backwards using exact 17-bit liveness (`out-lives` parallels `out`, holding the exact
 * live-after mask of each instruction in `out`): fast-dispatched dead-def deletion, zero-idiom `xor32`, dead-dst
 * `and->test`, `setcc+movzx+test+jcc/cmovcc` collapse, `lea-rip`/`lea+mem` folding, `movzx+shl 3+cmp`, spill-cache
 * promotion, commutative RMW-to-copy, `add/sub+mov -> lea`, and 1-op/2-op/commuted producer-to-copy retargeting.
 */
function xaBeX64LvRewriteBlk(revInsts, live, out, outLives, lblToBid, liveInM, callArityM, retMask, safeSlotMin) {
  if ((revInsts === null)) {
    return out;
  } else {
    const ins0 = head(revInsts);
    const rem = tail(revInsts);
    const op0In = head(ins0);
    const ins = (((op0In === 4n) && al_equal(nth(2n, ins0), 0n) && ((live & 65536n) === 0n)) ? [163n, nth(1n, ins0), nth(1n, ins0)] : (((op0In === 31n) &&
      (!(nth(1n, ins0) === 4n)) &&
      (!(nth(1n, ins0) === 5n)) &&
      (nth(2n, ins0) >= 0n) &&
      (nth(2n, ins0) <= 127n) &&
      ((live & al_wrap((1n << (nth(1n, ins0) & 63n)))) === 0n) &&
      (!((live & 65536n) === 0n))) ? [13n, nth(1n, ins0), nth(2n, ins0)] : (((op0In === 26n) &&
      (!(nth(1n, ins0) === 4n)) &&
      (!(nth(1n, ins0) === 5n)) &&
      ((live & al_wrap((1n << (nth(1n, ins0) & 63n)))) === 0n) &&
      (!((live & 65536n) === 0n))) ? [28n, nth(1n, ins0), nth(2n, ins0)] : (((op0In === 77n) &&
      ((live & 65536n) === 0n) &&
      al_truthy((() => {
        const d = nth(1n, ins0);
        const s = nth(2n, ins0);
        return (
          al_bool((!(d === 4n))) &&
          (
            al_bool((!(d === 5n))) &&
            (
              al_bool((!(s === 4n))) &&
              (
                al_bool((!(s === 5n))) &&
                (al_bool((!((s & 7n) === 4n))) && al_bool((xaBeX64MulLeaSc(nth(3n, ins0)) > 0n)))
              )
            )
          )
        );
      })())) ? [148n, nth(1n, ins0), nth(2n, ins0), nth(2n, ins0), xaBeX64MulLeaSc(nth(3n, ins0)), 0n] : ins0))));
    const op = head(ins);
    if (al_truthy(xaBeX64LvDeadDefP(ins, live))) {
      return xaBeX64LvRewriteBlk(rem, live, out, outLives, lblToBid, liveInM, callArityM, retMask, safeSlotMin);
    } else if ((out === null)) {
      const nlive = xaBeX64LvStep(ins, live, lblToBid, liveInM, callArityM, retMask);
      return xaBeX64LvRewriteBlk(rem, nlive, cons(ins, out), cons(live, outLives), lblToBid, liveInM, callArityM, retMask, safeSlotMin);
    } else {
      const o0 = head(out);
      const o0Op = head(o0);
      const l0 = head(outLives);
      const resSp = (
        ((o0Op === 3n) &&
          (!(safeSlotMin === null)) &&
          (nth(1n, o0) === 5n) &&
          (nth(3n, o0) === 11n) &&
          (nth(2n, o0) < 0n) &&
          (nth(2n, o0) >= safeSlotMin) &&
          ((l0 & 2048n) === 0n) &&
          (!(xaBeX64LvRetargetProd(ins, 11n, 10n, true) === null)))
          ? xaBeX64LvScFind(tail(out), tail(outLives), nth(2n, o0), 6n, l0, null)
          : null
      );
      if ((!(resSp === null))) {
        const off = nth(2n, o0);
        const rf = nth(0n, resSp);
        const rUse = nth(1n, resSp);
        const midRev = nth(2n, resSp);
        const lLd = nth(3n, resSp);
        const tailO = nth(4n, resSp);
        const tailL = nth(5n, resSp);
        const insRw = xaBeX64LvRetargetProd(ins, 11n, rf, true);
        const o0Rw = [3n, 5n, off, rf];
        const preRev = ((rf === rUse) ? midRev : cons([1n, rUse, rf], midRev));
        const allRev = (() => {
          const w0 = xaAppendFast(preRev, [o0Rw]);
          if (al_eq(insRw, sym("drop"))) {
            return w0;
          } else {
            return xaAppendFast(w0, [insRw]);
          }
        })();
        const res = xaBeX64LvPrependRewritten(allRev, lLd, tailO, tailL, lblToBid, liveInM, callArityM, retMask);
        return xaBeX64LvRewriteBlk(rem, nth(0n, res), nth(1n, res), nth(2n, res), lblToBid, liveInM, callArityM, retMask, safeSlotMin);
      } else {
        const opHit = (() => {
          switch (op) {
            case 140n:
            {
              if (((o0Op === 141n) && (nth(1n, o0) === nth(2n, ins)))) {
                const r = nth(2n, ins);
                if ((pairp(tail(out)) &&
                  pairp(tail(tail(out))) &&
                  al_truthy((() => {
                    const o1 = nth(1n, out);
                    const o2 = nth(2n, out);
                    const l2 = nth(2n, outLives);
                    return (
                      (((head(o1) === 28n) && (nth(1n, o1) === r) && (nth(2n, o1) === r)) ||
                        ((head(o1) === 10n) && (nth(1n, o1) === r) && al_equal(nth(2n, o1), 0n)))
                        ? (
                          ((head(o2) === 5n) || (head(o2) === 6n))
                            ? (
                              (al_equal(nth(1n, o2), "e") || al_equal(nth(1n, o2), "ne"))
                                ? (
                                  ((l2 & 65536n) === 0n)
                                    ? (() => {
                                      const tbid = lblToBid.get(nth(2n, o2));
                                      return (
                                        (!(tbid === null))
                                          ? (() => {
                                            const tr = liveInM.get(tbid);
                                            return al_bool(((((tr === null) ? 0n : tr) & 65536n) === 0n));
                                          })()
                                          : null
                                      );
                                    })()
                                    : null
                                )
                                : null
                            )
                            : null
                        )
                        : null
                    );
                  })()))) {
                  const o2 = nth(2n, out);
                  const l1 = nth(1n, outLives);
                  const l2 = nth(2n, outLives);
                  const cc = nth(1n, ins);
                  const effCc = (al_equal(nth(1n, o2), "e") ? xaBeX64InvertCc(cc) : cc);
                  const njcc = [head(o2), effCc, nth(2n, o2)];
                  const tailO = tail(tail(tail(out)));
                  const tailL = tail(tail(tail(outLives)));
                  if (((l1 & al_wrap((1n << (r & 63n)))) === 0n)) {
                    const nlive = xaBeX64LvStep(njcc, l2, lblToBid, liveInM, callArityM, retMask);
                    return [rem, nlive, cons(njcc, tailO), cons(l2, tailL)];
                  } else {
                    const lj = xaBeX64LvStep(njcc, l2, lblToBid, liveInM, callArityM, retMask);
                    const lzx = xaBeX64LvStep(o0, lj, lblToBid, liveInM, callArityM, retMask);
                    const nlive = xaBeX64LvStep(ins, lzx, lblToBid, liveInM, callArityM, retMask);
                    return [rem, nlive, cons(ins, cons(o0, cons(njcc, tailO))), cons(lzx, cons(lj, cons(l2, tailL)))];
                  }
                } else {
                  const m = xaBeX64LvFindCmovPre(r, tail(out), tail(outLives), 2n, null);
                  if ((m === null)) {
                    return null;
                  } else {
                    const preTs = nth(0n, m);
                    const postTs = nth(1n, m);
                    const cmov = nth(2n, m);
                    const lCmov = nth(3n, m);
                    const tailO = nth(4n, m);
                    const tailL = nth(5n, m);
                    const effCc = (al_equal(nth(1n, cmov), "e") ? xaBeX64InvertCc(nth(1n, ins)) : nth(1n, ins));
                    const cmovRw = [76n, effCc, nth(2n, cmov), nth(3n, cmov)];
                    const revSeq = cons(cmovRw, xaAppendFast(reverse(postTs), reverse(preTs)));
                    const res = xaBeX64LvPrependRewritten(revSeq, lCmov, tailO, tailL, lblToBid, liveInM, callArityM, retMask);
                    return [rem, nth(0n, res), nth(1n, res), nth(2n, res)];
                  }
                }
              } else {
                return null;
              }
            }
            case 38n:
            case 40n:
            {
              if (((o0Op === 34n) &&
                pairp(tail(out)) &&
                al_truthy((() => {
                  const r = nth(1n, ins);
                  const o1 = nth(1n, out);
                  const l1 = nth(1n, outLives);
                  return (
                    (nth(1n, o0) === r)
                      ? (
                        (nth(2n, o0) === 3n)
                          ? (
                            (head(o1) === 10n)
                              ? (
                                (nth(1n, o1) === r)
                                  ? (
                                    al_truthy((() => {
                                      const imm = nth(2n, o1);
                                      return (
                                        numberp(imm) &&
                                        (al_bool((imm >= 0n)) && (al_bool((imm <= 2040n)) && al_bool(((imm & 7n) === 0n))))
                                      );
                                    })())
                                      ? al_bool(((l1 & al_wrap((1n << (r & 63n)))) === 0n))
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
                })()))) {
                const o1 = nth(1n, out);
                const l1 = nth(1n, outLives);
                const ncmp = [10n, nth(1n, o1), (nth(2n, o1) >> 3n)];
                const lMid = xaBeX64LvStep(ncmp, l1, lblToBid, liveInM, callArityM, retMask);
                const nlive = xaBeX64LvStep(ins, lMid, lblToBid, liveInM, callArityM, retMask);
                return [rem, nlive, cons(ins, cons(ncmp, tail(tail(out)))), cons(lMid, cons(l1, tail(tail(outLives))))];
              } else {
                return null;
              }
            }
            case 15n:
            {
              const r = nth(1n, ins);
              if ((((l0 & al_wrap((1n << (r & 63n)))) === 0n) &&
                (((o0Op === 2n) && (nth(2n, o0) === r) && (nth(3n, o0) === 0n)) ||
                  ((o0Op === 3n) &&
                    (nth(1n, o0) === r) &&
                    (nth(2n, o0) === 0n) &&
                    (!(nth(3n, o0) === r)) &&
                    (!(nth(3n, o0) === 11n)))))) {
                const lbl = nth(2n, ins);
                const nins = ((o0Op === 2n) ? [16n, nth(1n, o0), lbl] : [17n, lbl, nth(3n, o0)]);
                const nlive = xaBeX64LvStep(nins, l0, lblToBid, liveInM, callArityM, retMask);
                return [rem, nlive, cons(nins, tail(out)), cons(l0, tail(outLives))];
              } else {
                return null;
              }
            }
            case 14n:
            {
              const r = nth(1n, ins);
              const base = nth(2n, ins);
              const disp = nth(3n, ins);
              const f0 = (((l0 & al_wrap((1n << (r & 63n)))) === 0n) ? xaBeX64LvFoldLeaMem(r, base, disp, o0) : null);
              if ((!(f0 === null))) {
                const nlive = xaBeX64LvStep(f0, l0, lblToBid, liveInM, callArityM, retMask);
                return [rem, nlive, cons(f0, tail(out)), cons(l0, tail(outLives))];
              } else if ((pairp(tail(out)) &&
                ((nth(1n, outLives) & al_wrap((1n << (r & 63n)))) === 0n) &&
                ((o0Op === 1n) ||
                  (o0Op === 2n) ||
                  (o0Op === 4n) ||
                  (o0Op === 14n) ||
                  (o0Op === 15n) ||
                  (o0Op === 16n) ||
                  (o0Op === 38n) ||
                  (o0Op === 135n) ||
                  (o0Op === 143n)) &&
                (!(nth(1n, o0) === r)) &&
                (!(nth(1n, o0) === base)) &&
                ((o0Op === 4n) || (o0Op === 15n) || (o0Op === 16n) || (!(nth(2n, o0) === r))))) {
                const f1 = xaBeX64LvFoldLeaMem(r, base, disp, nth(1n, out));
                if ((f1 === null)) {
                  return null;
                } else {
                  const l1 = nth(1n, outLives);
                  const lMid = xaBeX64LvStep(f1, l1, lblToBid, liveInM, callArityM, retMask);
                  const nlive = xaBeX64LvStep(o0, lMid, lblToBid, liveInM, callArityM, retMask);
                  return [rem, nlive, cons(o0, cons(f1, tail(tail(out)))), cons(lMid, cons(l1, tail(tail(outLives))))];
                }
              } else {
                return null;
              }
            }
            case 1n:
            {
              const r = nth(1n, ins);
              const s = nth(2n, ins);
              if (((!(r === s)) &&
                (!(r === 4n)) &&
                (!(r === 5n)) &&
                (!(s === 4n)) &&
                (!(s === 5n)) &&
                ((l0 & al_wrap((1n << (r & 63n)))) === 0n))) {
                const nins = (() => {
                  switch (o0Op) {
                    case 10n:
                    case 13n:
                    {
                      if ((nth(1n, o0) === r)) {
                        return [o0Op, s, nth(2n, o0)];
                      } else {
                        return null;
                      }
                    }
                    case 31n:
                    {
                      if (((nth(1n, o0) === r) && al_truthy(xaBeX64I32Fits(nth(2n, o0))))) {
                        return [13n, s, nth(2n, o0)];
                      } else {
                        return null;
                      }
                    }
                    case 22n:
                    case 28n:
                    {
                      if (((nth(1n, o0) === r) || (nth(2n, o0) === r))) {
                        return [o0Op, ((nth(1n, o0) === r) ? s : nth(1n, o0)), ((nth(2n, o0) === r) ? s : nth(2n, o0))];
                      } else {
                        return null;
                      }
                    }
                    case 2n:
                    case 14n:
                    case 38n:
                    case 135n:
                    case 143n:
                    {
                      if (((nth(2n, o0) === r) && (!(nth(1n, o0) === r)))) {
                        return [o0Op, nth(1n, o0), s, nth(3n, o0)];
                      } else {
                        return null;
                      }
                    }
                    case 3n:
                    case 39n:
                    case 136n:
                    case 144n:
                    {
                      if (((nth(1n, o0) === r) || (nth(3n, o0) === r))) {
                        return [
                          o0Op,
                          ((nth(1n, o0) === r) ? s : nth(1n, o0)),
                          nth(2n, o0),
                          ((nth(3n, o0) === r) ? s : nth(3n, o0))
                        ];
                      } else {
                        return null;
                      }
                    }
                    case 142n:
                    {
                      if ((nth(1n, o0) === r)) {
                        return [142n, s, nth(2n, o0), nth(3n, o0)];
                      } else {
                        return null;
                      }
                    }
                    case 23n:
                    case 24n:
                    case 25n:
                    case 26n:
                    case 27n:
                    case 37n:
                    case 56n:
                    case 69n:
                    case 78n:
                    case 139n:
                    {
                      if (((nth(2n, o0) === r) && (!(nth(1n, o0) === r)))) {
                        return [o0Op, nth(1n, o0), s];
                      } else {
                        return null;
                      }
                    }
                    case 77n:
                    {
                      if (((nth(2n, o0) === r) && (!(nth(1n, o0) === r)))) {
                        return [77n, nth(1n, o0), s, nth(3n, o0)];
                      } else {
                        return null;
                      }
                    }
                    case 76n:
                    {
                      if (((nth(3n, o0) === r) && (!(nth(2n, o0) === r)))) {
                        return [76n, nth(1n, o0), nth(2n, o0), s];
                      } else {
                        return null;
                      }
                    }
                    case 145n:
                    {
                      if (((nth(3n, o0) === r) && (!(nth(2n, o0) === r)))) {
                        return [145n, nth(1n, o0), nth(2n, o0), s];
                      } else {
                        return null;
                      }
                    }
                    case 17n:
                    case 71n:
                    case 79n:
                    case 92n:
                    {
                      if ((nth(2n, o0) === r)) {
                        return [o0Op, nth(1n, o0), s];
                      } else {
                        return null;
                      }
                    }
                    case 81n:
                    case 95n:
                    case 97n:
                    case 106n:
                    case 111n:
                    case 114n:
                    case 121n:
                    case 126n:
                    case 127n:
                    case 134n:
                    case 171n:
                    {
                      if ((nth(2n, o0) === r)) {
                        return [o0Op, nth(1n, o0), s, nth(3n, o0)];
                      } else {
                        return null;
                      }
                    }
                    case 96n:
                    case 98n:
                    case 107n:
                    case 115n:
                    case 122n:
                    case 128n:
                    case 151n:
                    {
                      if ((nth(1n, o0) === r)) {
                        return [o0Op, s, nth(2n, o0), nth(3n, o0)];
                      } else {
                        return null;
                      }
                    }
                    default:
                    {
                      return null;
                    }
                  }
                })();
                if ((nins === null)) {
                  return null;
                } else {
                  const nlive = xaBeX64LvStep(nins, l0, lblToBid, liveInM, callArityM, retMask);
                  return [rem, nlive, cons(nins, tail(out)), cons(l0, tail(outLives))];
                }
              } else {
                return null;
              }
            }
            default:
            {
              return null;
            }
          }
        })();
        if ((!(opHit === null))) {
          return xaBeX64LvRewriteBlk(nth(0n, opHit), nth(1n, opHit), nth(2n, opHit), nth(3n, opHit), lblToBid, liveInM, callArityM, retMask, safeSlotMin);
        } else {
          const mv1 = (
            (o0Op === 1n)
              ? xaBeX64LvTryMovNext(ins, op, rem, o0, l0, out, outLives, lblToBid, liveInM, callArityM, retMask)
              : null
          );
          if ((!(mv1 === null))) {
            return xaBeX64LvRewriteBlk(nth(0n, mv1), nth(1n, mv1), nth(2n, mv1), nth(3n, mv1), lblToBid, liveInM, callArityM, retMask, safeSlotMin);
          } else {
            const mv2 = (
              (pairp(tail(out)) && (head(nth(1n, out)) === 1n))
                ? xaBeX64LvTryMovNext2(ins, op, o0, nth(1n, out), nth(1n, outLives), out, outLives, lblToBid, liveInM, callArityM, retMask)
                : null
            );
            if ((!(mv2 === null))) {
              return xaBeX64LvRewriteBlk(rem, nth(0n, mv2), nth(1n, mv2), nth(2n, mv2), lblToBid, liveInM, callArityM, retMask, safeSlotMin);
            } else {
              const nlive = xaBeX64LvStep(ins, live, lblToBid, liveInM, callArityM, retMask);
              return xaBeX64LvRewriteBlk(rem, nlive, cons(ins, out), cons(live, outLives), lblToBid, liveInM, callArityM, retMask, safeSlotMin);
            }
          }
        }
      }
    }
  }
}

/** Rewrite all blocks 0..nb-1 using solved liveness and concatenate back into one flat IR list. */
function xaBeX64LvEmitBlks(blks, i, nb, lblToBid, liveInM, callArityM, retMask, safeSlotMin, acc) {
  if ((i >= nb)) {
    return reverse(acc);
  } else {
    const blk = al_vec_ref(blks, i);
    const hdrLbls = al_at(blk, 1n);
    const revInsts = al_at(blk, 2n);
    const ftP = al_at(blk, 3n);
    const ftRaw = ((al_truthy(ftP) && (al_wrap((i + 1n)) < nb)) ? liveInM.get(al_wrap((i + 1n))) : null);
    const liveOut = ((ftRaw === null) ? 0n : ftRaw);
    const rwInsts = xaBeX64LvRewriteBlk(revInsts, liveOut, null, null, lblToBid, liveInM, callArityM, retMask, safeSlotMin);
    const __th_1 = acc;
    const __th_2 = xaRevPrepend(hdrLbls, __th_1);
    const __th_3 = xaRevPrepend(rwInsts, __th_2);
    return xaBeX64LvEmitBlks(blks, al_wrap((i + 1n)), nb, lblToBid, liveInM, callArityM, retMask, safeSlotMin, __th_3);
  }
}

/**
 * Exact 17-bit (16 GPR + RFLAGS) backward liveness and dead-def/copy-retarget optimization over one function's IR,
 * stripping unreferenced local labels inline (preserving `cold-first`), fast-pathing single-block leaf functions,
 * and using pre-summarized O(1) block fixpoint sweeps for multi-block functions.
 */
function xaBeX64LivenessOptR2(irList, refM, coldFirst, callArityM, safeSlotMin) {
  if ((irList === null)) {
    return irList;
  } else {
    const sp = xaBeX64LvSplit(irList, refM, coldFirst, 0n, null, null, null, null, null, new Map());
    const blksRaw = nth(0n, sp);
    const lblToBid = nth(1n, sp);
    const retMask = (al_truthy(nth(2n, sp)) ? 61759n : 61497n);
    if ((blksRaw === null)) {
      return irList;
    } else if (((tail(blksRaw) === null) && (!(al_truthy(al_at(head(blksRaw), 4n)))))) {
      const b0 = head(blksRaw);
      const rev0 = al_at(b0, 2n);
      const lop = (pairp(rev0) ? head(head(rev0)) : -1n);
      const selfJmp = ((al_bool((lop === 7n)) || al_bool((lop === 8n))) && al_bool(lblToBid.has(nth(1n, head(rev0)))));
      if ((!al_truthy(selfJmp))) {
        const rw0 = xaBeX64LvRewriteBlk(rev0, 0n, null, null, lblToBid, new Map(), callArityM, retMask, safeSlotMin);
        return xaAppendFast(al_at(b0, 1n), rw0);
      } else {
        const blks = xaBeX64LvPrepBlks(blksRaw, lblToBid, callArityM, retMask, null);
        const liveInM = xaBeX64LvSolve(blks, 1n, lblToBid, new Map(), callArityM, retMask, 0n);
        if ((liveInM === null)) {
          return irList;
        } else {
          return xaBeX64LvEmitBlks(blks, 0n, 1n, lblToBid, liveInM, callArityM, retMask, safeSlotMin, null);
        }
      }
    } else {
      const blks = xaBeX64LvPrepBlks(blksRaw, lblToBid, callArityM, retMask, null);
      const nb = al_len(blks);
      const liveInM = xaBeX64LvSolve(blks, nb, lblToBid, new Map(), callArityM, retMask, 0n);
      if ((liveInM === null)) {
        return irList;
      } else {
        return xaBeX64LvEmitBlks(blks, 0n, nb, lblToBid, liveInM, callArityM, retMask, safeSlotMin, null);
      }
    }
  }
}

/** Backwards-compatible 4-argument liveness pass entry point (spill-cache promotion disabled). */
function xaBeX64LivenessOptEx(irList, refM, coldFirst, callArityM) {
  return xaBeX64LivenessOptR2(irList, refM, coldFirst, callArityM, null);
}

/** Backwards-compatible 1-argument liveness pass entry point. */
function xaBeX64LivenessOpt(irList) {
  return xaBeX64LivenessOptEx(irList, null, null, null);
}

/**
 * Single-pass post-liveness branch trim collapsing newly exposed fallthrough `jmp L; L:`, `jcc L; L:`, and `jcc L; jmp M; L:`,
 * returning `(cons ir1 has-local-jmp-p)` so single-block functions skip stub scanning.
 */
function xaBeX64BrCleanLoop(xs, hasLj, acc) {
  if ((xs === null)) {
    return cons(reverse(acc), hasLj);
  } else {
    const ins = head(xs);
    const r1 = tail(xs);
    const op = head(ins);
    if (((op === 7n) && al_truthy(xaBeX64PeepLeadingLblP(r1, nth(1n, ins))))) {
      return xaBeX64BrCleanLoop(r1, hasLj, acc);
    } else if (((op === 5n) && al_truthy(xaBeX64PeepLeadingLblP(r1, nth(2n, ins))))) {
      return xaBeX64BrCleanLoop(r1, hasLj, acc);
    } else if (((op === 5n) &&
      pairp(r1) &&
      (head(head(r1)) === 7n) &&
      al_truthy(xaBeX64PeepLocalLblP(nth(1n, head(r1)))) &&
      al_truthy(xaBeX64PeepLeadingLblP(tail(r1), nth(2n, ins))))) {
      const tgt2 = nth(1n, head(r1));
      const dropInv = xaBeX64PeepLeadingLblP(tail(r1), tgt2);
      return xaBeX64BrCleanLoop(tail(r1), hasLj, (al_truthy(dropInv) ? acc : cons([5n, xaBeX64InvertCc(nth(1n, ins)), tgt2], acc)));
    } else if (((op === 7n) &&
      pairp(acc) &&
      (head(head(acc)) === 5n) &&
      al_truthy(xaBeX64PeepLocalLblP(nth(1n, ins))) &&
      al_truthy(xaBeX64PeepLeadingLblP(r1, nth(2n, head(acc)))))) {
      return xaBeX64BrCleanLoop(r1, hasLj, cons([5n, xaBeX64InvertCc(nth(1n, head(acc))), nth(1n, ins)], tail(acc)));
    } else {
      return xaBeX64BrCleanLoop(r1, (al_truthy(hasLj) ? hasLj : ((op === 7n) ? xaBeX64PeepLocalLblP(nth(1n, ins)) : null)), cons(ins, acc));
    }
  }
}

/** Scan IR to count direct branch refs to local labels, detect fallthrough/aliased labels, and mark indirect targets. */
function xaBeX64StubScan(xs, prevTermP, refCnt, fallM, badM) {
  if ((xs === null)) {
    return [refCnt, fallM, badM];
  } else {
    const ins = head(xs);
    const r1 = tail(xs);
    const op = head(ins);
    switch (op) {
      case 0n:
      {
        const l = nth(1n, ins);
        const nextLbl = (pairp(r1) && al_bool((head(head(r1)) === 0n)));
        const fm1 = (((!al_truthy(prevTermP)) || al_truthy(nextLbl)) ? mapPut(fallM, l, true) : fallM);
        return xaBeX64StubScan(r1, null, refCnt, fm1, badM);
      }
      case 5n:
      case 6n:
      {
        const l = nth(2n, ins);
        const c = refCnt.get(l);
        return xaBeX64StubScan(r1, null, mapPut(refCnt, l, ((c === null) ? 1n : al_wrap((c + 1n)))), fallM, badM);
      }
      case 7n:
      case 8n:
      {
        const l = nth(1n, ins);
        const c = refCnt.get(l);
        return xaBeX64StubScan(r1, true, mapPut(refCnt, l, ((c === null) ? 1n : al_wrap((c + 1n)))), fallM, badM);
      }
      case 21n:
      case 60n:
      {
        return xaBeX64StubScan(r1, true, refCnt, fallM, badM);
      }
      case 15n:
      case 16n:
      {
        return xaBeX64StubScan(r1, null, refCnt, fallM, mapPut(badM, nth(2n, ins), true));
      }
      case 17n:
      case 47n:
      {
        return xaBeX64StubScan(r1, null, refCnt, fallM, mapPut(badM, nth(1n, ins), true));
      }
      default:
      {
        return xaBeX64StubScan(r1, null, refCnt, fallM, badM);
      }
    }
  }
}

/** Extract a 1..4-instruction straight-line stub body followed by `(7 tgt)`, returning `(cons body tgt)` or nil. */
function xaBeX64StubBody(xs, k, acc) {
  if ((xs === null)) {
    return null;
  } else {
    const ins = head(xs);
    const op = head(ins);
    if (((op === 7n) && (k > 0n))) {
      return cons(reverse(acc), nth(1n, ins));
    } else if (((k >= 4n) ||
      (op === 0n) ||
      (op === 5n) ||
      (op === 6n) ||
      (op === 7n) ||
      (op === 8n) ||
      (op === 9n) ||
      (op === 21n) ||
      (op === 51n) ||
      (op === 59n) ||
      (op === 60n) ||
      (op === 75n))) {
      return null;
    } else {
      return xaBeX64StubBody(tail(xs), al_wrap((k + 1n)), cons(ins, acc));
    }
  }
}

/**
 * Identify hoistable single-predecessor edge stubs `L_stub: <1..4 insns>; jmp L_tgt` where `L_tgt` has refcount 1
 * and no fallthrough; returns `(list drop-m redir-m splice-m)`.
 */
function xaBeX64StubCollect(xs, refCnt, fallM, badM, keepLbl, dropM, redirM, spliceM, usedM) {
  if ((xs === null)) {
    return [dropM, redirM, spliceM];
  } else {
    const ins = head(xs);
    if (((head(ins) === 0n) &&
      al_truthy((() => {
        const ls = nth(1n, ins);
        return (
          al_truthy(xaBeX64PeepLocalLblP(ls))
            ? (
              (!(al_equal(ls, keepLbl)))
                ? (
                  (!fallM.has(ls))
                    ? (
                      (!badM.has(ls))
                        ? (
                          (!usedM.has(ls))
                            ? (() => {
                              const sc = refCnt.get(ls);
                              return (al_bool((!(sc === null))) && al_bool((sc >= 1n)));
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
        );
      })()))) {
      const ls = nth(1n, ins);
      const sb = xaBeX64StubBody(tail(xs), 0n, null);
      if (((!(sb === null)) &&
        al_truthy((() => {
          const lt = tail(sb);
          return (
            al_truthy(xaBeX64PeepLocalLblP(lt))
              ? (
                al_bool((!(al_equal(ls, lt)))) &&
                (
                  al_bool((!(al_equal(lt, keepLbl)))) &&
                  (
                    al_equal(refCnt.get(lt), 1n) &&
                    (al_bool((!fallM.has(lt))) && (al_bool((!badM.has(lt))) && al_bool((!usedM.has(lt)))))
                  )
                )
              )
              : null
          );
        })()))) {
        const lt = tail(sb);
        return xaBeX64StubCollect(tail(xs), refCnt, fallM, badM, keepLbl, mapPut(dropM, ls, true), mapPut(redirM, ls, lt), mapPut(spliceM, lt, head(sb)), mapPut(mapPut(usedM, ls, true), lt, true));
      } else {
        return xaBeX64StubCollect(tail(xs), refCnt, fallM, badM, keepLbl, dropM, redirM, spliceM, usedM);
      }
    } else {
      return xaBeX64StubCollect(tail(xs), refCnt, fallM, badM, keepLbl, dropM, redirM, spliceM, usedM);
    }
  }
}

/** Skip a dropped stub's instructions up through its terminating `(7 tgt)`. */
function xaBeX64StubSkip(xs) {
  if ((xs === null)) {
    return null;
  } else if ((head(head(xs)) === 7n)) {
    return tail(xs);
  } else {
    return xaBeX64StubSkip(tail(xs));
  }
}

/** Apply single-predecessor stub hoisting: drop hoisted stubs, redirect branches to `L_tgt`, and splice body at `L_tgt`. */
function xaBeX64StubRewrite(xs, dropM, redirM, spliceM, acc) {
  if ((xs === null)) {
    return reverse(acc);
  } else {
    const ins = head(xs);
    const op = head(ins);
    if (((op === 0n) && dropM.has(nth(1n, ins)))) {
      return xaBeX64StubRewrite(xaBeX64StubSkip(tail(xs)), dropM, redirM, spliceM, acc);
    } else if (((op === 0n) && spliceM.has(nth(1n, ins)))) {
      return xaBeX64StubRewrite(tail(xs), dropM, redirM, spliceM, xaRevPrepend(spliceM.get(nth(1n, ins)), cons(ins, acc)));
    } else if ((((op === 5n) || (op === 6n)) && redirM.has(nth(2n, ins)))) {
      return xaBeX64StubRewrite(tail(xs), dropM, redirM, spliceM, cons([op, nth(1n, ins), redirM.get(nth(2n, ins))], acc));
    } else if ((((op === 7n) || (op === 8n)) && redirM.has(nth(1n, ins)))) {
      return xaBeX64StubRewrite(tail(xs), dropM, redirM, spliceM, cons([op, redirM.get(nth(1n, ins))], acc));
    } else {
      return xaBeX64StubRewrite(tail(xs), dropM, redirM, spliceM, cons(ins, acc));
    }
  }
}

/** Hoist single-predecessor cold edge stubs into their unique target blocks and collapse exposed fallthrough branches. */
function xaBeX64PostLvBrClean(ir, ref0, coldFirst, countedP) {
  const bc1 = xaBeX64BrCleanLoop(ir, null, null);
  const ir1 = head(bc1);
  if ((!al_truthy(tail(bc1)))) {
    return ir1;
  } else {
    const keepLbl = (
      (al_truthy(countedP) && pairp(coldFirst) && (head(coldFirst) === 0n))
        ? nth(1n, coldFirst)
        : null
    );
    const sc = xaBeX64StubScan(ir1, null, new Map(), new Map(), ref0);
    const col = xaBeX64StubCollect(ir1, nth(0n, sc), nth(1n, sc), nth(2n, sc), keepLbl, new Map(), new Map(), new Map(), new Map());
    if ((al_len(nth(0n, col)) === 0n)) {
      return ir1;
    } else {
      return head(xaBeX64BrCleanLoop(xaBeX64StubRewrite(ir1, nth(0n, col), nth(1n, col), nth(2n, col), null), null, null));
    }
  }
}

/** Mark an 8-byte aligned range `[off .. off + n - 8]` in `used-m` for dead stack-slot store analysis. */
function xaBeX64DssMarkSpan(off, n, usedM) {
  if ((n <= 0n)) {
    return usedM;
  } else {
    return xaBeX64DssMarkSpan(al_wrap((off + 8n)), al_wrap((n - 8n)), (usedM.has(off) ? usedM : mapPut(usedM, off, true)));
  }
}

/** Scan IR for all read/address-taken `[rbp + off]` slots; returns `'bail` if any negative-rbp address escapes or is unaligned. */
function xaBeX64DssScan(xs, usedM) {
  if ((xs === null)) {
    return usedM;
  } else {
    const ins = head(xs);
    const op = head(ins);
    switch (op) {
      case 2n:
      case 38n:
      case 135n:
      case 143n:
      {
        if ((nth(2n, ins) === 5n)) {
          const off = nth(3n, ins);
          if ((off < 0n)) {
            if ((!((off & 7n) === 0n))) {
              return sym("bail");
            } else {
              return xaBeX64DssScan(tail(xs), (usedM.has(off) ? usedM : mapPut(usedM, off, true)));
            }
          } else {
            return xaBeX64DssScan(tail(xs), usedM);
          }
        } else {
          return xaBeX64DssScan(tail(xs), usedM);
        }
      }
      case 95n:
      case 114n:
      {
        if (((nth(2n, ins) === 5n) && (nth(3n, ins) < 0n))) {
          if ((!((nth(3n, ins) & 7n) === 0n))) {
            return sym("bail");
          } else {
            return xaBeX64DssScan(tail(xs), mapPut(usedM, nth(3n, ins), true));
          }
        } else {
          return xaBeX64DssScan(tail(xs), usedM);
        }
      }
      case 81n:
      case 97n:
      case 111n:
      case 126n:
      case 134n:
      case 171n:
      {
        if (((nth(2n, ins) === 5n) && (nth(3n, ins) < 0n))) {
          if ((!((nth(3n, ins) & 7n) === 0n))) {
            return sym("bail");
          } else {
            return xaBeX64DssScan(tail(xs), xaBeX64DssMarkSpan(nth(3n, ins), 16n, usedM));
          }
        } else {
          return xaBeX64DssScan(tail(xs), usedM);
        }
      }
      case 106n:
      case 121n:
      case 127n:
      {
        if (((nth(2n, ins) === 5n) && (nth(3n, ins) < 0n))) {
          if ((!((nth(3n, ins) & 7n) === 0n))) {
            return sym("bail");
          } else {
            return xaBeX64DssScan(tail(xs), xaBeX64DssMarkSpan(nth(3n, ins), 32n, usedM));
          }
        } else {
          return xaBeX64DssScan(tail(xs), usedM);
        }
      }
      case 98n:
      case 151n:
      {
        if (((nth(1n, ins) === 5n) && (nth(2n, ins) < 0n))) {
          if ((!((nth(2n, ins) & 7n) === 0n))) {
            return sym("bail");
          } else {
            return xaBeX64DssScan(tail(xs), xaBeX64DssMarkSpan(nth(2n, ins), 16n, usedM));
          }
        } else {
          return xaBeX64DssScan(tail(xs), usedM);
        }
      }
      case 107n:
      case 122n:
      case 128n:
      {
        if (((nth(1n, ins) === 5n) && (nth(2n, ins) < 0n))) {
          if ((!((nth(2n, ins) & 7n) === 0n))) {
            return sym("bail");
          } else {
            return xaBeX64DssScan(tail(xs), xaBeX64DssMarkSpan(nth(2n, ins), 32n, usedM));
          }
        } else {
          return xaBeX64DssScan(tail(xs), usedM);
        }
      }
      case 39n:
      case 136n:
      case 144n:
      case 96n:
      case 115n:
      {
        if (((nth(1n, ins) === 5n) && (nth(2n, ins) < 0n))) {
          if ((!((nth(2n, ins) & 7n) === 0n))) {
            return sym("bail");
          } else {
            return xaBeX64DssScan(tail(xs), mapPut(usedM, nth(2n, ins), true));
          }
        } else {
          return xaBeX64DssScan(tail(xs), usedM);
        }
      }
      case 14n:
      case 148n:
      {
        if (((nth(2n, ins) === 5n) && (((op === 14n) ? nth(3n, ins) : nth(5n, ins)) < 0n))) {
          return sym("bail");
        } else {
          return xaBeX64DssScan(tail(xs), usedM);
        }
      }
      case 40n:
      case 42n:
      case 44n:
      case 120n:
      {
        if ((nth(2n, ins) === 5n)) {
          return sym("bail");
        } else {
          return xaBeX64DssScan(tail(xs), usedM);
        }
      }
      case 41n:
      case 43n:
      case 45n:
      case 72n:
      case 73n:
      case 74n:
      {
        if ((nth(1n, ins) === 5n)) {
          return sym("bail");
        } else {
          return xaBeX64DssScan(tail(xs), usedM);
        }
      }
      default:
      {
        return xaBeX64DssScan(tail(xs), usedM);
      }
    }
  }
}

/** Drop stores `(3 5 off r)` / `(142 5 off imm)` to raw/tmp slots strictly below `gc-floor` that are never read. */
function xaBeX64DssFilter(xs, gcFloor, safeSlotMin, usedM, acc) {
  if ((xs === null)) {
    return reverse(acc);
  } else {
    const ins = head(xs);
    const op = head(ins);
    if ((((op === 3n) || (op === 142n)) &&
      (nth(1n, ins) === 5n) &&
      al_truthy((() => {
        const off = nth(2n, ins);
        return (al_bool((off < gcFloor)) && (al_bool((off >= safeSlotMin)) && al_bool((!usedM.has(off)))));
      })()))) {
      return xaBeX64DssFilter(tail(xs), gcFloor, safeSlotMin, usedM, acc);
    } else {
      return xaBeX64DssFilter(tail(xs), gcFloor, safeSlotMin, usedM, cons(ins, acc));
    }
  }
}

/** Eliminate dead stores to non-GC raw/scratch stack slots (`off < gc-floor`, `off >= safe-slot-min`) with zero reads. */
function xaBeX64DeadSlotStores(ir, fr, safeSlotMin, hasFpGetP) {
  const gcFloor = (al_truthy(xaBeX64FrCountedP(fr)) ? al_wrap((-8n - al_wrap((8n * xaBeX64FrNTot(fr))))) : -8n);
  if ((al_truthy(hasFpGetP) ||
    al_truthy(xaBeX64FrFramelessP(fr)) ||
    (safeSlotMin >= gcFloor) ||
    (al_wrap((0n - xaBeX64FrTotBytes(fr))) >= gcFloor))) {
    return ir;
  } else {
    const usedM = xaBeX64DssScan(ir, new Map());
    if (al_eq(usedM, sym("bail"))) {
      return ir;
    } else {
      return xaBeX64DssFilter(ir, gcFloor, safeSlotMin, usedM, null);
    }
  }
}

/** Drop every lea fact `(d . (s . disp))` of alist `lm` that defines or reads register `r`. */
function xaBeX64LcseKill(lm, r, acc) {
  if ((lm === null)) {
    return acc;
  } else if (((head(head(lm)) === r) || (head(tail(head(lm))) === r))) {
    return xaBeX64LcseKill(tail(lm), r, acc);
  } else {
    return xaBeX64LcseKill(tail(lm), r, cons(head(lm), acc));
  }
}

/**
 * One pre-scan for the post-forward passes: returns `(list has-align16 lea-cse-worth jmp-targets)`, where
 * lea-cse-worth is true once `n` register-based `lea d, [s + disp]` (d != s, the only shape `xa-be-x64-lea-cse`
 * drops) have been seen and jmp-targets maps every label an unconditional `(7 L)` targets.
 */
function xaBeX64LlPrescan(xs, n, a16, jm) {
  if ((xs === null)) {
    return [a16, al_bool((n <= 0n)), jm];
  } else {
    const ins = head(xs);
    const op = head(ins);
    if ((op === 7n)) {
      return xaBeX64LlPrescan(tail(xs), n, a16, mapPut(jm, nth(1n, ins), true));
    } else if ((op === 51n)) {
      return xaBeX64LlPrescan(tail(xs), n, true, jm);
    } else if (((op === 14n) &&
      (!(nth(1n, ins) === nth(2n, ins))) &&
      (!(nth(2n, ins) === 4n)) &&
      (!(nth(2n, ins) === 5n)))) {
      return xaBeX64LlPrescan(tail(xs), al_wrap((n - 1n)), a16, jm);
    } else {
      return xaBeX64LlPrescan(tail(xs), n, a16, jm);
    }
  }
}

/**
 * Forward redundant-`lea` elimination over the peepholed IR: `lea d, [s + disp]` is dropped when d already holds
 * exactly s + disp (the same lea executed earlier on every path, with neither d nor s written since). Facts survive
 * fallthrough-only labels and the fallthrough of a jcc, and are dropped at referenced labels, unconditional
 * transfers, calls and any instruction whose GPR writes are not known exactly.
 */
function xaBeX64LeaCse(xs, ref, lm, acc) {
  if ((xs === null)) {
    return reverse(acc);
  } else {
    const ins = head(xs);
    const op = head(ins);
    const r1 = tail(xs);
    if (((op === 1n) || (op === 2n) || (op === 4n))) {
      return xaBeX64LeaCse(r1, ref, ((lm === null) ? lm : xaBeX64LcseKill(lm, nth(1n, ins), null)), cons(ins, acc));
    } else if ((op === 3n)) {
      return xaBeX64LeaCse(r1, ref, lm, cons(ins, acc));
    } else if ((op === 0n)) {
      return xaBeX64LeaCse(r1, ref, ((ref.has(nth(1n, ins)) || (!(al_truthy(xaBeX64PeepLocalLblP(nth(1n, ins)))))) ? null : lm), cons(ins, acc));
    } else if (al_truthy((() => {
      switch (op) {
        case 5n:
        case 6n:
        case 10n:
        case 13n:
        case 22n:
        case 28n:
        case 51n:
        case 91n:
        {
          return true;
        }
        default:
        {
          return null;
        }
      }
    })())) {
      return xaBeX64LeaCse(r1, ref, lm, cons(ins, acc));
    } else if ((op === 14n)) {
      const d = nth(1n, ins);
      const b = nth(2n, ins);
      const disp = nth(3n, ins);
      if (((!(d === b)) &&
        (!(b === 4n)) &&
        (!(b === 5n)) &&
        al_truthy((() => {
          const h = xaBeX64PeepAlGet(d, lm);
          return (pairp(h) && (al_bool((head(h) === b)) && al_equal(tail(h), disp)));
        })()))) {
        return xaBeX64LeaCse(r1, ref, lm, acc);
      } else if (((d === b) || (b === 4n) || (b === 5n) || (d === 4n) || (d === 5n))) {
        return xaBeX64LeaCse(r1, ref, xaBeX64LcseKill(lm, d, null), cons(ins, acc));
      } else {
        return xaBeX64LeaCse(r1, ref, cons(cons(d, cons(b, disp)), xaBeX64LcseKill(lm, d, null)), cons(ins, acc));
      }
    } else if (al_truthy((() => {
      switch (op) {
        case 39n:
        case 41n:
        case 43n:
        case 45n:
        case 71n:
        case 96n:
        case 98n:
        case 107n:
        case 115n:
        case 122n:
        case 128n:
        case 136n:
        case 142n:
        case 144n:
        case 150n:
        case 151n:
        {
          return true;
        }
        default:
        {
          return null;
        }
      }
    })())) {
      return xaBeX64LeaCse(r1, ref, lm, cons(ins, acc));
    } else if ((al_truthy(xaBeX64PeepSingleGprDefP(op)) || (op === 163n))) {
      return xaBeX64LeaCse(r1, ref, ((lm === null) ? lm : xaBeX64LcseKill(lm, nth(1n, ins), null)), cons(ins, acc));
    } else if (((op === 76n) || (op === 140n) || (op === 145n))) {
      return xaBeX64LeaCse(r1, ref, ((lm === null) ? lm : xaBeX64LcseKill(lm, nth(2n, ins), null)), cons(ins, acc));
    } else if (al_truthy((() => {
      switch (op) {
        case 79n:
        case 81n:
        case 82n:
        case 83n:
        case 85n:
        case 86n:
        case 87n:
        case 88n:
        case 89n:
        case 90n:
        case 92n:
        case 94n:
        case 95n:
        case 97n:
        case 99n:
        case 100n:
        case 101n:
        case 102n:
        case 105n:
        case 106n:
        case 108n:
        case 109n:
        case 110n:
        case 111n:
        case 112n:
        case 113n:
        case 114n:
        case 116n:
        case 117n:
        case 118n:
        case 119n:
        case 121n:
        case 123n:
        case 124n:
        case 125n:
        case 126n:
        case 127n:
        case 129n:
        case 130n:
        case 131n:
        case 133n:
        case 134n:
        case 152n:
        case 153n:
        case 154n:
        case 155n:
        case 156n:
        case 157n:
        case 158n:
        case 159n:
        case 160n:
        case 161n:
        case 162n:
        case 164n:
        case 165n:
        case 166n:
        case 167n:
        case 168n:
        case 169n:
        case 170n:
        case 171n:
        case 172n:
        case 173n:
        case 174n:
        case 175n:
        case 176n:
        {
          return true;
        }
        default:
        {
          return null;
        }
      }
    })())) {
      return xaBeX64LeaCse(r1, ref, lm, cons(ins, acc));
    } else {
      return xaBeX64LeaCse(r1, ref, null, cons(ins, acc));
    }
  }
}

/** True for the condition codes `xa-be-x64-invert-cc` accepts (integer and overflow/sign flags; never parity). */
function xaBeX64InvertibleCcP(cc) {
  return (
    stringp(cc) &&
    (
      al_equal(cc, "e") ||
      (
        al_equal(cc, "ne") ||
        (
          al_equal(cc, "l") ||
          (
            al_equal(cc, "ge") ||
            (
              al_equal(cc, "le") ||
              (
                al_equal(cc, "g") ||
                (
                  al_equal(cc, "b") ||
                  (
                    al_equal(cc, "ae") ||
                    (
                      al_equal(cc, "be") ||
                      (
                        al_equal(cc, "a") ||
                        (al_equal(cc, "o") || (al_equal(cc, "no") || (al_equal(cc, "s") || al_equal(cc, "ns"))))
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
 * True for straight-line ops a moved or duplicated loop test or return block may contain: anything but a label,
 * branch, call, return, pause, syscall, data or alignment directive.
 */
function xaBeX64RotPlainOpP(op) {
  switch (op) {
    case 0n:
    case 5n:
    case 6n:
    case 7n:
    case 8n:
    case 9n:
    case 21n:
    case 46n:
    case 47n:
    case 48n:
    case 49n:
    case 50n:
    case 51n:
    case 53n:
    case 59n:
    case 60n:
    case 75n:
    {
      return null;
    }
    default:
    {
      return true;
    }
  }
}

/**
 * Parse a loop-header test right after its label: 1..12 straight-line instructions, one `(5 cc E)` exit with an
 * invertible integer cc to a local label, then the body's local label `(0 B1)`. Returns
 * `(list rev-code cc E B1 rest)` (rest follows the `(0 B1)`), or nil.
 */
function xaBeX64RotHdr(xs, k, acc) {
  if (((xs === null) || (k > 12n))) {
    return null;
  } else {
    const ins = head(xs);
    const op = head(ins);
    if (((op === 5n) &&
      (k > 0n) &&
      al_truthy(xaBeX64InvertibleCcP(nth(1n, ins))) &&
      al_truthy(xaBeX64PeepLocalLblP(nth(2n, ins))) &&
      pairp(tail(xs)) &&
      (head(head(tail(xs))) === 0n) &&
      al_truthy(xaBeX64PeepLocalLblP(nth(1n, head(tail(xs))))) &&
      (!(al_equal(nth(1n, head(tail(xs))), nth(2n, ins)))))) {
      return [acc, nth(1n, ins), nth(2n, ins), nth(1n, head(tail(xs))), tail(tail(xs))];
    } else if (al_truthy(xaBeX64RotPlainOpP(op))) {
      return xaBeX64RotHdr(tail(xs), al_wrap((k + 1n)), cons(ins, acc));
    } else {
      return null;
    }
  }
}

/**
 * Scan the hot remainder `xs` (stopping at `cold-first`) for the LAST unconditional back edge `(7 h)`, counting
 * calls before it. Returns `(list idx calls-before)` for that jump, or nil when there is none.
 */
function xaBeX64RotLastBack(xs, h, coldFirst, i, calls, best) {
  if (((xs === null) || ((!(coldFirst === null)) && al_equal(head(xs), coldFirst)))) {
    return best;
  } else {
    const ins = head(xs);
    const op = head(ins);
    if (((op === 7n) && al_equal(nth(1n, ins), h))) {
      return xaBeX64RotLastBack(tail(xs), h, coldFirst, al_wrap((i + 1n)), calls, [i, calls]);
    } else if (((op === 9n) || (op === 59n))) {
      return xaBeX64RotLastBack(tail(xs), h, coldFirst, al_wrap((i + 1n)), al_wrap((calls + 1n)), best);
    } else {
      return xaBeX64RotLastBack(tail(xs), h, coldFirst, al_wrap((i + 1n)), calls, best);
    }
  }
}

/** Split `xs` after `n` elements, returning `(cons reversed-prefix suffix)`. */
function xaBeX64RotSplit(xs, n, acc) {
  if (((n <= 0n) || (xs === null))) {
    return cons(acc, xs);
  } else {
    return xaBeX64RotSplit(tail(xs), al_wrap((n - 1n)), cons(head(xs), acc));
  }
}

/** True when the last emitted instruction `(car acc)` can fall through into what follows it. */
function xaBeX64RotFallsP(acc) {
  if ((acc === null)) {
    return true;
  } else {
    const op = head(head(acc));
    return al_bool((!((op === 7n) || (op === 8n) || (op === 21n) || (op === 60n))));
  }
}

/**
 * Turn the reversed loop body `rev` into forward order, replacing every other latch `(7 h)` by the inverted test copy
 * `test; j!cc B1; jmp E` (`rtest` is the reversed test code), so no iteration pays a jump to the bottom test plus the
 * jump back.
 */
function xaBeX64RotLatches(rev, h, rtest, invCc, b1, eLbl, acc) {
  if ((rev === null)) {
    return acc;
  } else if (((head(head(rev)) === 7n) && al_equal(nth(1n, head(rev)), h))) {
    return xaBeX64RotLatches(tail(rev), h, rtest, invCc, b1, eLbl, xaRevPrepend(rtest, cons([5n, invCc, b1], cons([7n, eLbl], acc))));
  } else {
    return xaBeX64RotLatches(tail(rev), h, rtest, invCc, b1, eLbl, cons(head(rev), acc));
  }
}

/**
 * Rotate aligned loops of the forward-peepholed IR (before liveness) so their exit test sits at the bottom:
 *   [P] (51) H: test; jcc E; B1: body; jmp H          ->  [P] [jmp H] (51) B1: body; H: test; j!cc B1; jmp E
 * Every CFG edge is kept (H's exit and fallthrough edges become the inverted jcc and the explicit jmp E; the old
 * fallthrough into H becomes jmp H), so the back-edge jmp disappears from every iteration and the 16-byte padding
 * now follows an unconditional jump instead of executing on loop entry. Other latches `jmp H` inside the body get
 * their own copy of a test of at most 6 instructions (`test; j!cc B1; jmp E`). Loops whose body (up to the last back
 * edge) contains a call are not rotated and lose their alignment padding, which only costs NOPs there. Only the hot
 * region (before `cold-first`) is searched for back edges. Returns `(cons ir referenced-label-map)`.
 */
function xaBeX64RotateLoops(xs, ref, coldFirst, acc) {
  if ((xs === null)) {
    return cons(reverse(acc), ref);
  } else if (((head(head(xs)) === 51n) &&
    pairp(tail(xs)) &&
    (head(head(tail(xs))) === 0n) &&
    al_truthy(xaBeX64PeepLocalLblP(nth(1n, head(tail(xs))))))) {
    const h = nth(1n, head(tail(xs)));
    const hdr = xaBeX64RotHdr(tail(tail(xs)), 0n, null);
    const scanFrom = ((hdr === null) ? tail(tail(xs)) : nth(4n, hdr));
    const lb = xaBeX64RotLastBack(scanFrom, h, coldFirst, 0n, 0n, null);
    if (((!(lb === null)) && (nth(1n, lb) > 0n))) {
      return xaBeX64RotateLoops(tail(xs), ref, coldFirst, acc);
    } else if (((hdr === null) || (lb === null))) {
      return xaBeX64RotateLoops(tail(xs), ref, coldFirst, cons(head(xs), acc));
    } else {
      const cc = nth(1n, hdr);
      const eLbl = nth(2n, hdr);
      const b1 = nth(3n, hdr);
      const sp = xaBeX64RotSplit(nth(4n, hdr), nth(0n, lb), null);
      const tail_2 = tail(tail(sp));
      const acc1 = (al_truthy(xaBeX64RotFallsP(acc)) ? cons([7n, h], acc) : acc);
      const acc2 = cons([0n, b1], cons([51n], acc1));
      const inv = xaBeX64InvertCc(cc);
      const body = (
        al_truthy(xaBeX64ListLongerP(nth(0n, hdr), 6n))
          ? reverse(head(sp))
          : xaBeX64RotLatches(head(sp), h, nth(0n, hdr), inv, b1, eLbl, null)
      );
      const moved = cons([0n, h], xaRevPrepend(nth(0n, hdr), cons([5n, inv, b1], cons([7n, eLbl], tail_2))));
      return xaBeX64RotateLoops(xaAppendFast(body, moved), mapPut(ref, b1, true), coldFirst, acc2);
    }
  } else {
    return xaBeX64RotateLoops(tail(xs), ref, coldFirst, cons(head(xs), acc));
  }
}

/** True when list `xs` has more than `n` elements (stops after n + 1). */
function xaBeX64ListLongerP(xs, n) {
  if ((xs === null)) {
    return null;
  } else if ((n <= 0n)) {
    return true;
  } else {
    return xaBeX64ListLongerP(tail(xs), al_wrap((n - 1n)));
  }
}

/**
 * Collect `label -> (list rev-code cc E B1)` for unaligned loop-header candidates of the hot IR (a local label some
 * `jmp` targets, per `jm`, whose block is a 1..6 instruction straight-line test, one invertible `jcc E`, then the body
 * label B1).
 */
function xaBeX64DupHdrs(xs, coldFirst, prevOp, jm, hdrs) {
  if (((xs === null) || ((!(coldFirst === null)) && al_equal(head(xs), coldFirst)))) {
    return hdrs;
  } else if (((head(head(xs)) === 0n) &&
    (!(prevOp === 51n)) &&
    jm.has(nth(1n, head(xs))) &&
    al_truthy(xaBeX64PeepLocalLblP(nth(1n, head(xs)))))) {
    const hdr = xaBeX64RotHdr(tail(xs), 0n, null);
    return xaBeX64DupHdrs(tail(xs), coldFirst, 0n, jm, (
      ((!(hdr === null)) && (!(al_truthy(xaBeX64ListLongerP(nth(0n, hdr), 6n)))))
        ? mapPut(hdrs, nth(1n, head(xs)), [nth(0n, hdr), nth(1n, hdr), nth(2n, hdr), nth(3n, hdr)])
        : hdrs
    ));
  } else {
    return xaBeX64DupHdrs(tail(xs), coldFirst, head(head(xs)), jm, hdrs);
  }
}

/**
 * Replace each hot back-edge `jmp H` to a collected unaligned loop header by a copy of H's test that branches back
 * into the body: `H-test; j!cc B1; jmp E` (loop inversion by duplication). Every iteration then skips the jump to
 * the header while the loop entry still falls into the original test. `seen` holds the headers already passed.
 */
function xaBeX64DupBackEdges(xs, hdrs, seen, coldFirst, inCold, acc, ref) {
  if ((xs === null)) {
    return cons(reverse(acc), ref);
  } else {
    const ins = head(xs);
    const op = head(ins);
    const cold1 = (al_truthy(inCold) ? inCold : (al_bool((!(coldFirst === null))) && al_equal(ins, coldFirst)));
    if (((op === 0n) && hdrs.has(nth(1n, ins)))) {
      return xaBeX64DupBackEdges(tail(xs), hdrs, mapPut(seen, nth(1n, ins), true), coldFirst, cold1, cons(ins, acc), ref);
    } else if (((op === 7n) && (!al_truthy(cold1)) && seen.has(nth(1n, ins)))) {
      const h = hdrs.get(nth(1n, ins));
      const b1 = nth(3n, h);
      const acc1 = cons([7n, nth(2n, h)], cons([5n, xaBeX64InvertCc(nth(1n, h)), b1], xaAppendFast(nth(0n, h), acc)));
      return xaBeX64DupBackEdges(tail(xs), hdrs, seen, coldFirst, cold1, acc1, mapPut(ref, b1, true));
    } else {
      return xaBeX64DupBackEdges(tail(xs), hdrs, seen, coldFirst, cold1, cons(ins, acc), ref);
    }
  }
}

/**
 * Collect `label -> code` for small return blocks some `jmp` targets (per `jm`): a local label followed by at most 4
 * straight-line instructions and `ret` (the code includes the `ret`). Only blocks that end the function path are
 * copied, so no edge is lost.
 */
function xaBeX64RetBlocks(xs, jm, m) {
  if ((xs === null)) {
    return m;
  } else {
    const ins = head(xs);
    if (((head(ins) === 0n) && jm.has(nth(1n, ins)) && al_truthy(xaBeX64PeepLocalLblP(nth(1n, ins))))) {
      const body = xaBeX64RetBody(tail(xs), 0n, null);
      return xaBeX64RetBlocks(tail(xs), jm, ((body === null) ? m : mapPut(m, nth(1n, ins), body)));
    } else {
      return xaBeX64RetBlocks(tail(xs), jm, m);
    }
  }
}

/** Return the forward code of a return block body (up to and including `ret`, at most 4 plain instructions), or nil. */
function xaBeX64RetBody(xs, k, acc) {
  if (((xs === null) || (k > 4n))) {
    return null;
  } else if ((head(head(xs)) === 21n)) {
    return reverse(cons(head(xs), acc));
  } else if (al_truthy(xaBeX64RotPlainOpP(head(head(xs))))) {
    return xaBeX64RetBody(tail(xs), al_wrap((k + 1n)), cons(head(xs), acc));
  } else {
    return null;
  }
}

/** Replace hot `jmp L` to a small return block by a copy of that block (saving the jump on every such exit). */
function xaBeX64DupRetJumps(xs, rets, coldFirst, inCold, acc) {
  if ((xs === null)) {
    return reverse(acc);
  } else {
    const ins = head(xs);
    const cold1 = (al_truthy(inCold) ? inCold : (al_bool((!(coldFirst === null))) && al_equal(ins, coldFirst)));
    if (((head(ins) === 7n) && (!al_truthy(cold1)) && rets.has(nth(1n, ins)))) {
      return xaBeX64DupRetJumps(tail(xs), rets, coldFirst, cold1, xaRevPrepend(rets.get(nth(1n, ins)), acc));
    } else {
      return xaBeX64DupRetJumps(tail(xs), rets, coldFirst, cold1, cons(ins, acc));
    }
  }
}

/**
 * Collect every label an instruction of `xs` references (jump, jcc, rip-relative address or data `.quad`) into map
 * `m` (seeded with the jump-table data labels): the same reference set `xa-be-x64-peep-label-info-r2` builds.
 */
function xaBeX64CollectRefLbls(xs, m) {
  if ((xs === null)) {
    return m;
  } else {
    const ins = head(xs);
    const op = head(ins);
    switch (op) {
      case 5n:
      case 6n:
      case 15n:
      case 16n:
      {
        return xaBeX64CollectRefLbls(tail(xs), mapPut(m, nth(2n, ins), true));
      }
      case 7n:
      case 8n:
      case 17n:
      case 47n:
      {
        return xaBeX64CollectRefLbls(tail(xs), mapPut(m, nth(1n, ins), true));
      }
      default:
      {
        return xaBeX64CollectRefLbls(tail(xs), m);
      }
    }
  }
}

/** Collect the labels targeted by an unconditional `(7 L)` into map `m`. */
function xaBeX64JmpTgts(xs, m) {
  if ((xs === null)) {
    return m;
  } else if ((head(head(xs)) === 7n)) {
    return xaBeX64JmpTgts(tail(xs), mapPut(m, nth(1n, head(xs)), true));
  } else {
    return xaBeX64JmpTgts(tail(xs), m);
  }
}

/** Add the exit label E of every collected header (`label -> (list rev-code cc E B1)`) to map `m`. */
function xaBeX64HdrExits(ks, hdrs, m) {
  if ((ks === null)) {
    return m;
  } else {
    return xaBeX64HdrExits(tail(ks), hdrs, mapPut(m, nth(2n, hdrs.get(head(ks))), true));
  }
}

/**
 * Loop layout and exit cleanup between the forward passes and liveness: rotate aligned loops, invert small unaligned
 * loops by duplicating their test at each back edge, then copy small return blocks over the jumps that reach them.
 * `jm0` maps the `jmp` targets of `xs`. Returns `(cons ir referenced-label-map)`; the IR is the input list itself
 * (`eq`) when nothing applied.
 */
function xaBeX64LoopLayout(xs, ref, coldFirst, has51P, jm0) {
  const rot = (al_truthy(has51P) ? xaBeX64RotateLoops(xs, ref, coldFirst, null) : cons(xs, ref));
  const jm = (al_truthy(has51P) ? xaBeX64JmpTgts(head(rot), new Map()) : jm0);
  const hdrs = ((al_len(jm) === 0n) ? jm : xaBeX64DupHdrs(head(rot), coldFirst, 0n, jm, new Map()));
  const dup = (
    (al_len(hdrs) === 0n)
      ? rot
      : xaBeX64DupBackEdges(head(rot), hdrs, new Map(), coldFirst, null, null, tail(rot))
  );
  const jm2 = xaBeX64HdrExits(mapKeys(hdrs), hdrs, jm);
  const rets = ((al_len(jm2) === 0n) ? jm2 : xaBeX64RetBlocks(head(dup), jm2, new Map()));
  if ((al_len(rets) === 0n)) {
    return dup;
  } else {
    return cons(xaBeX64DupRetJumps(head(dup), rets, coldFirst, null, null), tail(dup));
  }
}

/**
 * Run the full x86-64 peephole pipeline with exact jump-table data label seeding, forward-edge & cold-stub merge
 * propagation, arity-aware 17-bit GPR+flag backward liveness, single-pred stub hoisting, and dead stack-slot store removal.
 */
function xaBeX64PeepholeEx(irList, fr, hasJtblP, hasFpGetP, cmodIn, cmodOut, coldFirst, callArityM) {
  if ((irList === null)) {
    return irList;
  } else {
    const ref0 = (
      (al_truthy(hasJtblP) && (!(cmodOut === null)))
        ? xaBeX64PeepCollectDataLbls(xaCmodXcmdata(cmodOut), ((cmodIn === null) ? null : xaCmodXcmdata(cmodIn)), new Map())
        : new Map()
    );
    const li = xaBeX64PeepLabelInfoR2(irList, ref0, new Map(), new Map(), ref0, new Map(), new Map(), null);
    const refM = cons(nth(0n, li), nth(1n, li));
    const cfgM = [nth(2n, li), nth(3n, li), nth(4n, li), ref0];
    const safeSlotMin = (al_truthy(hasFpGetP) ? 0n : ((xaBeX64FrAllocaBase(fr) < 0n) ? xaBeX64FrTmp3(fr) : -1000000000n));
    const p1 = xaBeX64PeepRunEx(irList, refM, safeSlotMin, null, null, null, null, null, null, cfgM, new Map(), null);
    const pre = xaBeX64LlPrescan(p1, 2n, null, new Map());
    const lc = (al_truthy(nth(1n, pre)) ? xaBeX64LeaCse(p1, head(refM), null, null) : p1);
    const rot = xaBeX64LoopLayout(lc, head(refM), coldFirst, nth(0n, pre), nth(2n, pre));
    const ref2 = xaBeX64CollectRefLbls(head(rot), ref0);
    const p2 = xaBeX64LivenessOptR2(head(rot), ref2, coldFirst, callArityM, (al_truthy(hasFpGetP) ? null : safeSlotMin));
    const p3 = xaBeX64PostLvBrClean(p2, ref0, coldFirst, xaBeX64FrCountedP(fr));
    return xaBeX64DeadSlotStores(p3, fr, safeSlotMin, hasFpGetP);
  }
}

/** Run the x86 peephole with label and frame-slot facts gathered for this function. */
function xaBeX64Peephole(irList, fr, hasJtblP, hasFpGetP) {
  return xaBeX64PeepholeEx(irList, fr, hasJtblP, hasFpGetP, null, null, null, null);
}

/** Check whether any instruction in `ir` addresses `[rbp + disp]` with `disp < limit` (O(1) jump-table dispatch). */
function xaBeX64InsRbpBelowP(ins, limit) {
  if ((!pairp(ins))) {
    return null;
  } else {
    switch (head(ins)) {
      case 2n:
      case 14n:
      case 38n:
      case 81n:
      case 95n:
      case 97n:
      case 106n:
      case 111n:
      case 114n:
      case 121n:
      case 126n:
      case 127n:
      case 134n:
      case 135n:
      case 143n:
      case 171n:
      {
        return (al_equal(nth(2n, ins), 5n) && (numberp(nth(3n, ins)) && al_bool((nth(3n, ins) < limit))));
      }
      case 3n:
      case 39n:
      case 72n:
      case 73n:
      case 74n:
      case 96n:
      case 98n:
      case 107n:
      case 115n:
      case 122n:
      case 128n:
      case 136n:
      case 142n:
      case 144n:
      case 151n:
      {
        return (al_equal(nth(1n, ins), 5n) && (numberp(nth(2n, ins)) && al_bool((nth(2n, ins) < limit))));
      }
      case 148n:
      {
        return (al_equal(nth(2n, ins), 5n) && (numberp(nth(5n, ins)) && al_bool((nth(5n, ins) < limit))));
      }
      case 40n:
      case 42n:
      case 44n:
      case 120n:
      {
        const t4 = tail(tail(tail(tail(ins))));
        return (
          al_equal(nth(2n, ins), 5n) &&
          (pairp(t4) && (numberp(head(t4)) && al_bool((head(t4) < limit))))
        );
      }
      case 41n:
      case 43n:
      case 45n:
      {
        const t4 = tail(tail(tail(tail(ins))));
        return (
          al_equal(nth(1n, ins), 5n) &&
          (pairp(t4) && (numberp(head(t4)) && al_bool((head(t4) < limit))))
        );
      }
      default:
      {
        return null;
      }
    }
  }
}

/** Return true if any instruction in an x86-64 IR list accesses `[rbp + disp]` below `limit`. */
function xaBeX64IrUsesRbpBelowP(ir, limit) {
  if ((ir === null)) {
    return null;
  } else if (al_truthy(xaBeX64InsRbpBelowP(head(ir), limit))) {
    return true;
  } else {
    return xaBeX64IrUsesRbpBelowP(tail(ir), limit);
  }
}

/** Rewrite (or drop when 0) the prologue `sub rsp, old-sub` instruction before the first body block label. */
function xaBeX64PatchPrologueSub(xs, oldSub, newSub, seenPro, acc) {
  if ((xs === null)) {
    return reverse(acc);
  } else {
    const ins = head(xs);
    const op = head(ins);
    if ((al_truthy(seenPro) && (op === 12n) && (nth(1n, ins) === 4n) && (nth(2n, ins) === oldSub))) {
      if ((newSub > 0n)) {
        return xaRevPrepend(acc, cons([12n, 4n, newSub], tail(xs)));
      } else {
        return xaRevPrepend(acc, tail(xs));
      }
    } else if ((al_truthy(seenPro) && (op === 0n))) {
      return xaRevPrepend(acc, xs);
    } else {
      return xaBeX64PatchPrologueSub(tail(xs), oldSub, newSub, (
        al_truthy(seenPro)
          ? seenPro
          : (al_bool((op === 1n)) && (al_bool((nth(1n, ins) === 5n)) && al_bool((nth(2n, ins) === 4n))))
      ), cons(ins, acc));
    }
  }
}

/** Shrink a framed function's prologue `sub rsp` when scratch slots below `pos-after-prof` were never referenced. */
function xaBeX64TrimFrame(irList, fr) {
  const posProf = xaBeX64FrPosAfterProf(fr);
  const topUsed = xaBeX64FrTopUsed(fr);
  if ((al_truthy(xaBeX64FrFramelessP(fr)) ||
    (xaBeX64FrAllocaBase(fr) < 0n) ||
    (posProf === null) ||
    (topUsed === null))) {
    return irList;
  } else {
    const oldRawSub = xaBeX64FrRawSub(fr);
    const newTot = xaBeX64AlignUp(posProf, 16n);
    const newRawSub = al_wrap((newTot - topUsed));
    if (((newRawSub >= 0n) &&
      (newRawSub < oldRawSub) &&
      (!(al_truthy(xaBeX64IrUsesRbpBelowP(irList, al_wrap((0n - posProf)))))))) {
      return xaBeX64PatchPrologueSub(irList, oldRawSub, newRawSub, null, null);
    } else {
      return irList;
    }
  }
}

/** Build `(list cs-pairs cs-off-m cs-mask)` from `saved-raw-offs` (`((reg-name . off) ...)`). */
function xaBeX64RcsBuildSaved(rawOffs, pairs, offM, mask) {
  if ((rawOffs === null)) {
    return [reverse(pairs), offM, mask];
  } else {
    const p = head(rawOffs);
    const gid = xaBeX64GprId(head(p));
    const off = tail(p);
    return xaBeX64RcsBuildSaved(tail(rawOffs), cons(cons(gid, off), pairs), mapPut(offM, off, gid), (mask | al_wrap((1n << (gid & 63n)))));
  }
}

/**
 * Verify every reference to a saved-callee slot `[rbp+off]` is strictly its canonical save/restore and check for
 * disqualifying instructions (`lea [rbp-...]`, `syscall`, `cpuid`, `xgetbv`, `jmp-r`); returns `(cons ok-p has-call-p)`.
 */
function xaBeX64RcsCheck(xs, csOffM, hasCall) {
  if ((xs === null)) {
    return cons(true, hasCall);
  } else {
    const ins = head(xs);
    const op = head(ins);
    switch (op) {
      case 53n:
      case 60n:
      case 103n:
      case 104n:
      {
        return cons(null, null);
      }
      case 9n:
      case 59n:
      {
        return xaBeX64RcsCheck(tail(xs), csOffM, true);
      }
      case 3n:
      {
        if (((nth(1n, ins) === 5n) && csOffM.has(nth(2n, ins)))) {
          if ((nth(3n, ins) === csOffM.get(nth(2n, ins)))) {
            return xaBeX64RcsCheck(tail(xs), csOffM, hasCall);
          } else {
            return cons(null, null);
          }
        } else {
          return xaBeX64RcsCheck(tail(xs), csOffM, hasCall);
        }
      }
      case 2n:
      {
        if (((nth(2n, ins) === 5n) && csOffM.has(nth(3n, ins)))) {
          if ((nth(1n, ins) === csOffM.get(nth(3n, ins)))) {
            return xaBeX64RcsCheck(tail(xs), csOffM, hasCall);
          } else {
            return cons(null, null);
          }
        } else {
          return xaBeX64RcsCheck(tail(xs), csOffM, hasCall);
        }
      }
      case 14n:
      case 148n:
      {
        if (((nth(2n, ins) === 5n) && (((op === 14n) ? nth(3n, ins) : nth(5n, ins)) < 0n))) {
          return cons(null, null);
        } else {
          return xaBeX64RcsCheck(tail(xs), csOffM, hasCall);
        }
      }
      case 38n:
      case 135n:
      case 143n:
      {
        if (((nth(2n, ins) === 5n) && csOffM.has(nth(3n, ins)))) {
          return cons(null, null);
        } else {
          return xaBeX64RcsCheck(tail(xs), csOffM, hasCall);
        }
      }
      case 39n:
      case 136n:
      case 142n:
      case 144n:
      {
        if (((nth(1n, ins) === 5n) && csOffM.has(nth(2n, ins)))) {
          return cons(null, null);
        } else {
          return xaBeX64RcsCheck(tail(xs), csOffM, hasCall);
        }
      }
      case 40n:
      case 42n:
      case 44n:
      case 120n:
      {
        if ((nth(2n, ins) === 5n)) {
          return cons(null, null);
        } else {
          return xaBeX64RcsCheck(tail(xs), csOffM, hasCall);
        }
      }
      case 41n:
      case 43n:
      case 45n:
      case 72n:
      case 73n:
      case 74n:
      {
        if ((nth(1n, ins) === 5n)) {
          return cons(null, null);
        } else {
          return xaBeX64RcsCheck(tail(xs), csOffM, hasCall);
        }
      }
      default:
      {
        return xaBeX64RcsCheck(tail(xs), csOffM, hasCall);
      }
    }
  }
}

/** Strip canonical callee-saved saves/restores for slots in `off-m` from IR (used for interference analysis). */
function xaBeX64RcsMaskSr(xs, offM, acc) {
  if ((xs === null)) {
    return reverse(acc);
  } else {
    const ins = head(xs);
    const op = head(ins);
    if ((((op === 3n) && (nth(1n, ins) === 5n) && offM.has(nth(2n, ins))) ||
      ((op === 2n) && (nth(2n, ins) === 5n) && offM.has(nth(3n, ins))))) {
      return xaBeX64RcsMaskSr(tail(xs), offM, acc);
    } else {
      return xaBeX64RcsMaskSr(tail(xs), offM, cons(ins, acc));
    }
  }
}

/**
 * Return the 16-bit mask of GPRs written or implicitly clobbered by `ins` (65535 on unmodeled ops).
 * Local jumps `(7|8 lbl)` with `lbl` in `lbl-to-bid` clobber nothing; external tailcalls clobber caller-saved regs.
 */
function xaBeX64RcsDefMask(ins, lblToBid) {
  const op = head(ins);
  switch (op) {
    case 0n:
    case 3n:
    case 5n:
    case 6n:
    case 10n:
    case 13n:
    case 17n:
    case 18n:
    case 20n:
    case 21n:
    case 22n:
    case 28n:
    case 39n:
    case 41n:
    case 43n:
    case 45n:
    case 51n:
    case 71n:
    case 75n:
    case 79n:
    case 81n:
    case 82n:
    case 83n:
    case 85n:
    case 86n:
    case 87n:
    case 88n:
    case 89n:
    case 90n:
    case 91n:
    case 92n:
    case 94n:
    case 95n:
    case 96n:
    case 97n:
    case 98n:
    case 99n:
    case 100n:
    case 101n:
    case 102n:
    case 105n:
    case 106n:
    case 107n:
    case 108n:
    case 109n:
    case 110n:
    case 111n:
    case 112n:
    case 113n:
    case 114n:
    case 115n:
    case 116n:
    case 117n:
    case 118n:
    case 119n:
    case 121n:
    case 122n:
    case 123n:
    case 124n:
    case 125n:
    case 126n:
    case 127n:
    case 128n:
    case 129n:
    case 130n:
    case 131n:
    case 133n:
    case 134n:
    case 136n:
    case 142n:
    case 144n:
    case 150n:
    case 151n:
    case 152n:
    case 153n:
    case 154n:
    case 155n:
    case 156n:
    case 157n:
    case 158n:
    case 159n:
    case 160n:
    case 161n:
    case 162n:
    case 164n:
    case 165n:
    case 166n:
    case 167n:
    case 168n:
    case 169n:
    case 170n:
    case 171n:
    case 172n:
    case 173n:
    case 174n:
    case 175n:
    case 176n:
    {
      return 0n;
    }
    case 7n:
    case 8n:
    {
      if (((!(lblToBid === null)) && (!(lblToBid.get(nth(1n, ins)) === null)))) {
        return 0n;
      } else {
        return 4039n;
      }
    }
    case 9n:
    case 59n:
    {
      return 4039n;
    }
    case 1n:
    case 2n:
    case 4n:
    case 11n:
    case 12n:
    case 14n:
    case 15n:
    case 16n:
    case 19n:
    case 23n:
    case 24n:
    case 25n:
    case 26n:
    case 27n:
    case 29n:
    case 30n:
    case 31n:
    case 32n:
    case 33n:
    case 34n:
    case 35n:
    case 36n:
    case 37n:
    case 38n:
    case 40n:
    case 42n:
    case 44n:
    case 56n:
    case 61n:
    case 62n:
    case 69n:
    case 70n:
    case 77n:
    case 78n:
    case 80n:
    case 84n:
    case 93n:
    case 120n:
    case 132n:
    case 135n:
    case 137n:
    case 138n:
    case 139n:
    case 141n:
    case 143n:
    case 148n:
    case 163n:
    {
      return al_wrap((1n << (nth(1n, ins) & 63n)));
    }
    case 76n:
    case 140n:
    case 145n:
    {
      return al_wrap((1n << (nth(2n, ins) & 63n)));
    }
    case 72n:
    case 73n:
    {
      return al_wrap((1n << (nth(3n, ins) & 63n)));
    }
    case 74n:
    {
      return 1n;
    }
    case 52n:
    {
      return 4n;
    }
    case 54n:
    case 55n:
    {
      return 194n;
    }
    case 57n:
    case 58n:
    case 67n:
    {
      return (2n | al_wrap((1n << (nth(1n, ins) & 63n))));
    }
    case 63n:
    case 64n:
    case 65n:
    case 66n:
    case 68n:
    {
      return 5n;
    }
    default:
    {
      return 65535n;
    }
  }
}

/** Update interference bitmasks for every callee-saved GPR in `cs-list` at one instruction with `def-m`, `live`, `nlive`. */
function xaBeX64RcsUpdInterf(csList, defM, live, nlive, interf) {
  if ((csList === null)) {
    return interf;
  } else {
    const cs = head(head(csList));
    const csb = al_wrap((1n << (cs & 63n)));
    const touch = (
      al_bool((!((defM & csb) === 0n))) ||
      (al_bool((!((live & csb) === 0n))) || al_bool((!((nlive & csb) === 0n))))
    );
    return xaBeX64RcsUpdInterf(tail(csList), defM, live, nlive, (
      al_truthy(touch)
        ? (() => {
          const cur = interf.get(cs);
          return mapPut(interf, cs, (((cur === null) ? 0n : cur) | ((defM | (live | nlive)) & 65535n)));
        })()
        : interf
    ));
  }
}

/** Walk one block's reversed instructions backward accumulating exact GPR interference for `cs-list`. */
function xaBeX64RcsInterfBlk(revInsts, live, csList, lblToBid, liveInM, callArityM, retMask, interf) {
  if ((revInsts === null)) {
    return interf;
  } else {
    const ins = head(revInsts);
    const nlive = xaBeX64LvStep(ins, live, lblToBid, liveInM, callArityM, retMask);
    const defM = xaBeX64RcsDefMask(ins, lblToBid);
    const i1 = xaBeX64RcsUpdInterf(csList, defM, live, nlive, interf);
    return xaBeX64RcsInterfBlk(tail(revInsts), nlive, csList, lblToBid, liveInM, callArityM, retMask, i1);
  }
}

/** Accumulate exact GPR interference across all blocks `0..nb-1`. */
function xaBeX64RcsInterfBlks(blks, i, nb, csList, lblToBid, liveInM, callArityM, retMask, interf) {
  if ((i >= nb)) {
    return interf;
  } else {
    const blk = al_vec_ref(blks, i);
    const ftP = al_at(blk, 3n);
    const ftRaw = ((al_truthy(ftP) && (al_wrap((i + 1n)) < nb)) ? liveInM.get(al_wrap((i + 1n))) : null);
    const liveOut = ((ftRaw === null) ? 0n : ftRaw);
    const i1 = xaBeX64RcsInterfBlk(al_at(blk, 2n), liveOut, csList, lblToBid, liveInM, callArityM, retMask, interf);
    return xaBeX64RcsInterfBlks(blks, al_wrap((i + 1n)), nb, csList, lblToBid, liveInM, callArityM, retMask, i1);
  }
}

/** Greedily assign free caller-saved GPRs from `(10 0 1 2 6 7 8 9)` to non-interfering callee-saved GPRs in `cs-list`. */
function xaBeX64RcsAssign(csList, interf, usedT, remapM, dropOffM) {
  if ((csList === null)) {
    return cons(remapM, dropOffM);
  } else {
    const p = head(csList);
    const cs = head(p);
    const off = tail(p);
    const im0 = interf.get(cs);
    const im = (((im0 === null) ? 0n : im0) | usedT);
    const tReg = xaBeX64LvPickFreeSc(-1n, im, [10n, 0n, 1n, 2n, 6n, 7n, 8n, 9n]);
    if ((tReg < 0n)) {
      return xaBeX64RcsAssign(tail(csList), interf, usedT, remapM, dropOffM);
    } else {
      return xaBeX64RcsAssign(tail(csList), interf, (usedT | al_wrap((1n << (tReg & 63n)))), mapPut(remapM, cs, tReg), mapPut(dropOffM, off, cs));
    }
  }
}

/** Lookup remapped GPR id for `r` in `remap-m`, returning `r` when unmapped. */
function xaBeX64RcsR(r, remapM) {
  const h = remapM.get(r);
  if ((h === null)) {
    return r;
  } else {
    return h;
  }
}

/** Substitute all GPR operands of `ins` according to `remap-m` (returns `'drop` on self-move `(1 r r)`). */
function xaBeX64RcsSubstIns(ins, remapM) {
  const op = head(ins);
  switch (op) {
    case 0n:
    case 5n:
    case 6n:
    case 7n:
    case 8n:
    case 9n:
    case 20n:
    case 21n:
    case 46n:
    case 47n:
    case 48n:
    case 49n:
    case 50n:
    case 51n:
    case 52n:
    case 53n:
    case 54n:
    case 55n:
    case 68n:
    case 75n:
    case 82n:
    case 83n:
    case 85n:
    case 86n:
    case 87n:
    case 88n:
    case 89n:
    case 90n:
    case 91n:
    case 94n:
    case 99n:
    case 100n:
    case 101n:
    case 102n:
    case 103n:
    case 104n:
    case 105n:
    case 108n:
    case 109n:
    case 110n:
    case 112n:
    case 113n:
    case 116n:
    case 117n:
    case 118n:
    case 119n:
    case 123n:
    case 124n:
    case 125n:
    case 129n:
    case 130n:
    case 131n:
    case 133n:
    case 150n:
    case 152n:
    case 153n:
    case 154n:
    case 155n:
    case 156n:
    case 157n:
    case 158n:
    case 159n:
    case 160n:
    case 161n:
    case 162n:
    case 164n:
    case 165n:
    case 166n:
    case 167n:
    case 168n:
    case 169n:
    case 170n:
    case 172n:
    case 173n:
    case 174n:
    case 175n:
    case 176n:
    {
      return ins;
    }
    case 1n:
    {
      const d = xaBeX64RcsR(nth(1n, ins), remapM);
      const s = xaBeX64RcsR(nth(2n, ins), remapM);
      if ((d === s)) {
        return sym("drop");
      } else {
        return [1n, d, s];
      }
    }
    case 18n:
    case 19n:
    case 57n:
    case 58n:
    case 59n:
    case 60n:
    case 61n:
    case 62n:
    case 63n:
    case 64n:
    case 65n:
    case 66n:
    case 67n:
    case 138n:
    case 141n:
    {
      return [op, xaBeX64RcsR(nth(1n, ins), remapM)];
    }
    case 4n:
    case 10n:
    case 11n:
    case 12n:
    case 13n:
    case 15n:
    case 16n:
    case 31n:
    case 32n:
    case 33n:
    case 34n:
    case 35n:
    case 36n:
    case 70n:
    case 80n:
    case 84n:
    case 93n:
    case 132n:
    case 137n:
    {
      return [op, xaBeX64RcsR(nth(1n, ins), remapM), nth(2n, ins)];
    }
    case 17n:
    case 71n:
    case 79n:
    case 92n:
    {
      return [op, nth(1n, ins), xaBeX64RcsR(nth(2n, ins), remapM)];
    }
    case 22n:
    case 23n:
    case 24n:
    case 25n:
    case 26n:
    case 27n:
    case 28n:
    case 29n:
    case 30n:
    case 37n:
    case 56n:
    case 69n:
    case 78n:
    case 139n:
    case 163n:
    {
      return [op, xaBeX64RcsR(nth(1n, ins), remapM), xaBeX64RcsR(nth(2n, ins), remapM)];
    }
    case 2n:
    case 14n:
    case 38n:
    case 77n:
    case 135n:
    case 143n:
    {
      return [op, xaBeX64RcsR(nth(1n, ins), remapM), xaBeX64RcsR(nth(2n, ins), remapM), nth(3n, ins)];
    }
    case 3n:
    case 39n:
    case 72n:
    case 73n:
    case 74n:
    case 136n:
    case 144n:
    {
      return [op, xaBeX64RcsR(nth(1n, ins), remapM), nth(2n, ins), xaBeX64RcsR(nth(3n, ins), remapM)];
    }
    case 142n:
    {
      return [142n, xaBeX64RcsR(nth(1n, ins), remapM), nth(2n, ins), nth(3n, ins)];
    }
    case 76n:
    {
      return [76n, nth(1n, ins), xaBeX64RcsR(nth(2n, ins), remapM), xaBeX64RcsR(nth(3n, ins), remapM)];
    }
    case 140n:
    {
      return [140n, nth(1n, ins), xaBeX64RcsR(nth(2n, ins), remapM)];
    }
    case 145n:
    {
      return [145n, nth(1n, ins), xaBeX64RcsR(nth(2n, ins), remapM), xaBeX64RcsR(nth(3n, ins), remapM)];
    }
    case 148n:
    {
      return [
        148n,
        xaBeX64RcsR(nth(1n, ins), remapM),
        xaBeX64RcsR(nth(2n, ins), remapM),
        xaBeX64RcsR(nth(3n, ins), remapM),
        nth(4n, ins),
        nth(5n, ins)
      ];
    }
    case 40n:
    case 42n:
    case 44n:
    case 120n:
    {
      const t4 = tail(tail(tail(tail(ins))));
      if (pairp(t4)) {
        return [
          op,
          xaBeX64RcsR(nth(1n, ins), remapM),
          xaBeX64RcsR(nth(2n, ins), remapM),
          xaBeX64RcsR(nth(3n, ins), remapM),
          head(t4)
        ];
      } else {
        return [
          op,
          xaBeX64RcsR(nth(1n, ins), remapM),
          xaBeX64RcsR(nth(2n, ins), remapM),
          xaBeX64RcsR(nth(3n, ins), remapM)
        ];
      }
    }
    case 41n:
    case 43n:
    case 45n:
    {
      const t4 = tail(tail(tail(tail(ins))));
      if (pairp(t4)) {
        return [
          op,
          xaBeX64RcsR(nth(1n, ins), remapM),
          xaBeX64RcsR(nth(2n, ins), remapM),
          xaBeX64RcsR(nth(3n, ins), remapM),
          head(t4)
        ];
      } else {
        return [
          op,
          xaBeX64RcsR(nth(1n, ins), remapM),
          xaBeX64RcsR(nth(2n, ins), remapM),
          xaBeX64RcsR(nth(3n, ins), remapM)
        ];
      }
    }
    case 81n:
    case 95n:
    case 97n:
    case 106n:
    case 111n:
    case 114n:
    case 121n:
    case 126n:
    case 127n:
    case 134n:
    case 171n:
    {
      return [op, nth(1n, ins), xaBeX64RcsR(nth(2n, ins), remapM), nth(3n, ins)];
    }
    case 96n:
    case 98n:
    case 107n:
    case 115n:
    case 122n:
    case 128n:
    case 151n:
    {
      return [op, xaBeX64RcsR(nth(1n, ins), remapM), nth(2n, ins), nth(3n, ins)];
    }
    default:
    {
      return ins;
    }
  }
}

/** Rewrite IR applying `remap-m` and dropping saves/restores for slots in `drop-off-m`. */
function xaBeX64RcsRewrite(xs, remapM, dropOffM, acc) {
  if ((xs === null)) {
    return reverse(acc);
  } else {
    const ins = head(xs);
    const op = head(ins);
    if ((((op === 3n) && (nth(1n, ins) === 5n) && dropOffM.has(nth(2n, ins))) ||
      ((op === 2n) && (nth(2n, ins) === 5n) && dropOffM.has(nth(3n, ins))))) {
      return xaBeX64RcsRewrite(tail(xs), remapM, dropOffM, acc);
    } else {
      const rw = xaBeX64RcsSubstIns(ins, remapM);
      return xaBeX64RcsRewrite(tail(xs), remapM, dropOffM, (al_eq(rw, sym("drop")) ? acc : cons(rw, acc)));
    }
  }
}

/**
 * Check whether an uncounted leaf IR list uses `rbp` (5) or `rsp` (4) ONLY in canonical frame setup/teardown
 * and the entry stack guard `(22 4 11)`.
 */
function xaBeX64RcsCanStripFrameP(xs, seenPro) {
  if ((xs === null)) {
    return seenPro;
  } else {
    const ins = head(xs);
    const op = head(ins);
    if (al_equal(ins, [22n, 4n, 11n])) {
      return xaBeX64RcsCanStripFrameP(tail(xs), seenPro);
    } else if (((!al_truthy(seenPro)) &&
      al_equal(ins, [18n, 5n]) &&
      pairp(tail(xs)) &&
      al_equal(nth(1n, xs), [1n, 5n, 4n]) &&
      pairp(tail(tail(xs))) &&
      al_equal(nth(2n, xs), [20n, 0n]))) {
      const after3 = tail(tail(tail(xs)));
      if ((pairp(after3) && (head(head(after3)) === 12n) && (nth(1n, head(after3)) === 4n))) {
        return xaBeX64RcsCanStripFrameP(tail(after3), true);
      } else {
        return xaBeX64RcsCanStripFrameP(after3, true);
      }
    } else if ((al_truthy(seenPro) &&
      al_equal(ins, [1n, 4n, 5n]) &&
      pairp(tail(xs)) &&
      al_equal(nth(1n, xs), [19n, 5n]))) {
      return xaBeX64RcsCanStripFrameP(tail(tail(xs)), true);
    } else {
      const u = xaBeX64LvScRwMask(ins, 0n);
      if (((op === 0n) ||
        (op === 5n) ||
        (op === 6n) ||
        (op === 7n) ||
        (op === 8n) ||
        (op === 21n) ||
        (op === 51n) ||
        (op === 52n) ||
        (op === 54n) ||
        (op === 55n) ||
        (op === 68n) ||
        (op === 75n))) {
        return xaBeX64RcsCanStripFrameP(tail(xs), seenPro);
      } else if (((op === 57n) ||
        (op === 58n) ||
        (op === 63n) ||
        (op === 64n) ||
        (op === 65n) ||
        (op === 66n) ||
        (op === 67n) ||
        (op === 137n) ||
        (op === 138n))) {
        if (((nth(1n, ins) === 4n) || (nth(1n, ins) === 5n))) {
          return null;
        } else {
          return xaBeX64RcsCanStripFrameP(tail(xs), seenPro);
        }
      } else if (((op === 69n) || (op === 78n) || (op === 139n))) {
        if (((nth(1n, ins) === 4n) ||
          (nth(1n, ins) === 5n) ||
          (nth(2n, ins) === 4n) ||
          (nth(2n, ins) === 5n))) {
          return null;
        } else {
          return xaBeX64RcsCanStripFrameP(tail(xs), seenPro);
        }
      } else if (((u >= 0n) && ((u & 48n) === 0n))) {
        return xaBeX64RcsCanStripFrameP(tail(xs), seenPro);
      } else {
        return null;
      }
    }
  }
}

/** Strip canonical uncounted frame setup `(18 5) (1 5 4) (20 0) [(12 4 N)]` and epilogues `(1 4 5) (19 5)`. */
function xaBeX64RcsStripFrame(xs, seenPro, acc) {
  if ((xs === null)) {
    return reverse(acc);
  } else {
    const ins = head(xs);
    if (((!al_truthy(seenPro)) &&
      al_equal(ins, [18n, 5n]) &&
      pairp(tail(xs)) &&
      al_equal(nth(1n, xs), [1n, 5n, 4n]) &&
      pairp(tail(tail(xs))) &&
      al_equal(nth(2n, xs), [20n, 0n]))) {
      const after3 = tail(tail(tail(xs)));
      if ((pairp(after3) && (head(head(after3)) === 12n) && (nth(1n, head(after3)) === 4n))) {
        return xaBeX64RcsStripFrame(tail(after3), true, acc);
      } else {
        return xaBeX64RcsStripFrame(after3, true, acc);
      }
    } else if ((al_truthy(seenPro) &&
      al_equal(ins, [1n, 4n, 5n]) &&
      pairp(tail(xs)) &&
      al_equal(nth(1n, xs), [19n, 5n]))) {
      return xaBeX64RcsStripFrame(tail(tail(xs)), true, acc);
    } else {
      return xaBeX64RcsStripFrame(tail(xs), seenPro, cons(ins, acc));
    }
  }
}

/** Mark any callee-saved GPR unexpectedly live at function entry as non-remappable (65535). */
function xaBeX64RcsBanEntryLive(csList, entryIn, interf) {
  if ((csList === null)) {
    return interf;
  } else {
    const cs = head(head(csList));
    return xaBeX64RcsBanEntryLive(tail(csList), entryIn, ((!((entryIn & al_wrap((1n << (cs & 63n)))) === 0n)) ? mapPut(interf, cs, 65535n) : interf));
  }
}

/**
 * Post-liveness callee-saved register remapper for uncounted framed functions: uses exact 17-bit interference to
 * remap callee-saved `rbx`/`r14`/`r15` into free caller-saved GPRs, drops their saves/restores, and recovers a
 * 100% frameless leaf whenever all callee-saved regs, calls, and frame accesses are eliminated.
 */
function xaBeX64RemapCalleeSaved(ir, fr, cloSelfVids, hasFpGetP, callArityM) {
  if (((ir === null) ||
    al_truthy(xaBeX64FrFramelessP(fr)) ||
    al_truthy(xaBeX64FrCountedP(fr)) ||
    (xaBeX64FrSavedRawOffs(fr) === null) ||
    (!(xaBeX64FrProfFid(fr) === null)) ||
    al_truthy(xaBeX64FrHasSimd(fr)) ||
    (xaBeX64FrAllocaBase(fr) < 0n) ||
    al_truthy(hasFpGetP))) {
    return ir;
  } else {
    const sb = xaBeX64RcsBuildSaved(xaBeX64FrSavedRawOffs(fr), null, new Map(), 0n);
    const csList = nth(0n, sb);
    const csOffM = nth(1n, sb);
    const csMask = nth(2n, sb);
    const chk = xaBeX64RcsCheck(ir, csOffM, null);
    if ((!al_truthy(head(chk)))) {
      return ir;
    } else {
      const hasCall = tail(chk);
      const irM = xaBeX64RcsMaskSr(ir, csOffM, null);
      const sp = xaBeX64LvSplit(irM, null, null, 0n, null, null, null, null, null, new Map());
      const blksRaw = nth(0n, sp);
      const lblToBid = nth(1n, sp);
      const retMask = ((al_truthy(nth(2n, sp)) ? 61759n : 61497n) & (131071n ^ csMask));
      if ((blksRaw === null)) {
        return ir;
      } else {
        const blks = xaBeX64LvPrepBlks(blksRaw, lblToBid, callArityM, retMask, null);
        const nb = al_len(blks);
        const liveInM = xaBeX64LvSolve(blks, nb, lblToBid, new Map(), callArityM, retMask, 0n);
        if ((liveInM === null)) {
          return ir;
        } else {
          const entryIn0 = liveInM.get(0n);
          const entryIn = (((entryIn0 === null) ? 0n : entryIn0) | (pairp(cloSelfVids) ? 1024n : 0n));
          const initInterf = xaBeX64RcsBanEntryLive(csList, entryIn, new Map());
          const i0 = xaBeX64RcsInterfBlks(blks, 0n, nb, csList, lblToBid, liveInM, callArityM, retMask, initInterf);
          const asgn = xaBeX64RcsAssign(csList, i0, (pairp(cloSelfVids) ? 1024n : 0n), new Map(), new Map());
          const remapM = head(asgn);
          const dropOffM = tail(asgn);
          if ((al_len(remapM) === 0n)) {
            return ir;
          } else {
            const irRw = xaBeX64RcsRewrite(ir, remapM, dropOffM, null);
            if (((!al_truthy(hasCall)) &&
              (al_len(dropOffM) === xaListLen(csList)) &&
              al_truthy(xaBeX64RcsCanStripFrameP(irRw, null)))) {
              return xaBeX64RcsStripFrame(irRw, null, null);
            } else {
              return irRw;
            }
          }
        }
      }
    }
  }
}

/**
 * Return the bitmask of GPRs read or written by a pure/load/cmp instruction allowed in shrink-wrap hoisted prefixes
 * or clean early-exit bodies (returns -1 on disallowed ops such as calls, stores, push/pop, or branches).
 */
function xaBeX64SwPureRw(ins, allowGsiP) {
  const op = head(ins);
  switch (op) {
    case 1n:
    case 22n:
    case 23n:
    case 24n:
    case 25n:
    case 26n:
    case 27n:
    case 28n:
    case 37n:
    case 56n:
    case 69n:
    case 77n:
    case 78n:
    case 139n:
    case 163n:
    {
      return (al_wrap((1n << (nth(1n, ins) & 63n))) | al_wrap((1n << (nth(2n, ins) & 63n))));
    }
    case 4n:
    case 10n:
    case 11n:
    case 12n:
    case 13n:
    case 15n:
    case 16n:
    case 31n:
    case 32n:
    case 33n:
    case 34n:
    case 35n:
    case 36n:
    case 61n:
    case 62n:
    case 70n:
    case 137n:
    case 138n:
    case 141n:
    {
      return al_wrap((1n << (nth(1n, ins) & 63n)));
    }
    case 2n:
    case 14n:
    case 38n:
    case 135n:
    case 143n:
    {
      return (al_wrap((1n << (nth(1n, ins) & 63n))) | al_wrap((1n << (nth(2n, ins) & 63n))));
    }
    case 40n:
    case 42n:
    case 44n:
    case 120n:
    case 148n:
    {
      return (al_wrap((1n << (nth(1n, ins) & 63n))) | (al_wrap((1n << (nth(2n, ins) & 63n))) | al_wrap((1n << (nth(3n, ins) & 63n)))));
    }
    case 76n:
    {
      return (al_wrap((1n << (nth(2n, ins) & 63n))) | al_wrap((1n << (nth(3n, ins) & 63n))));
    }
    case 140n:
    {
      return al_wrap((1n << (nth(2n, ins) & 63n)));
    }
    case 145n:
    {
      return (al_wrap((1n << (nth(2n, ins) & 63n))) | al_wrap((1n << (nth(3n, ins) & 63n))));
    }
    case 150n:
    {
      if (al_truthy(allowGsiP)) {
        return 0n;
      } else {
        return -1n;
      }
    }
    default:
    {
      return -1n;
    }
  }
}

/**
 * Split a framed function IR into `(list pre-pro pro-rev rest spill-reg-mask)` for early-exit shrink-wrapping,
 * absorbing up to 2 initial entry-param spills `(3 5 off caller-reg)` right after the prologue; returns nil on mismatch.
 */
function xaBeX64SwSplitPro(xs, phase, preAcc, proAcc, nsp, spillM) {
  if ((xs === null)) {
    return null;
  } else {
    const ins = head(xs);
    const op = head(ins);
    switch (phase) {
      case 0n:
      {
        if (((op === 0n) ||
          al_equal(ins, [70n, 11n, 504n]) ||
          al_equal(ins, [22n, 4n, 11n]) ||
          al_equal(ins, [5n, "be", "rt_sb_stack_err"]))) {
          return xaBeX64SwSplitPro(tail(xs), 0n, cons(ins, preAcc), proAcc, nsp, spillM);
        } else if (al_equal(ins, [18n, 5n])) {
          return xaBeX64SwSplitPro(tail(xs), 1n, preAcc, cons(ins, proAcc), nsp, spillM);
        } else {
          return null;
        }
      }
      case 1n:
      {
        if (al_equal(ins, [1n, 5n, 4n])) {
          return xaBeX64SwSplitPro(tail(xs), 2n, preAcc, cons(ins, proAcc), nsp, spillM);
        } else {
          return null;
        }
      }
      case 2n:
      {
        if (((op === 20n) && numberp(nth(1n, ins)))) {
          return xaBeX64SwSplitPro(tail(xs), 3n, preAcc, cons(ins, proAcc), nsp, spillM);
        } else {
          return null;
        }
      }
      case 3n:
      {
        if ((((op === 18n) &&
            al_truthy((() => {
              const r = nth(1n, ins);
              return (al_bool((r === 3n)) || (al_bool((r === 14n)) || al_bool((r === 15n))));
            })())) ||
          al_equal(ins, [20n, 7n]))) {
          return xaBeX64SwSplitPro(tail(xs), 3n, preAcc, cons(ins, proAcc), nsp, spillM);
        } else if (((op === 12n) && (nth(1n, ins) === 4n))) {
          return xaBeX64SwSplitPro(tail(xs), 4n, preAcc, cons(ins, proAcc), nsp, spillM);
        } else {
          return xaBeX64SwSplitPro(xs, 4n, preAcc, proAcc, nsp, spillM);
        }
      }
      case 4n:
      {
        if (((op === 3n) &&
          (nth(1n, ins) === 5n) &&
          (nth(2n, ins) < -8n) &&
          al_truthy((() => {
            const r = nth(3n, ins);
            return (al_bool((r === 3n)) || (al_bool((r === 14n)) || al_bool((r === 15n))));
          })()))) {
          return xaBeX64SwSplitPro(tail(xs), 4n, preAcc, cons(ins, proAcc), nsp, spillM);
        } else if (((op === 142n) && (nth(1n, ins) === 5n) && (nth(2n, ins) < -8n) && al_equal(nth(3n, ins), 7n))) {
          return xaBeX64SwSplitPro(tail(xs), 4n, preAcc, cons(ins, proAcc), nsp, spillM);
        } else {
          return xaBeX64SwSplitPro(xs, 5n, preAcc, proAcc, nsp, spillM);
        }
      }
      case 5n:
      {
        if (((nsp < 2n) &&
          (op === 3n) &&
          (nth(1n, ins) === 5n) &&
          (nth(2n, ins) < -8n) &&
          al_truthy((() => {
            const r = nth(3n, ins);
            return (
              al_bool((r === 0n)) ||
              (
                al_bool((r === 1n)) ||
                (
                  al_bool((r === 2n)) ||
                  (al_bool((r === 6n)) || (al_bool((r === 7n)) || (al_bool((r === 8n)) || al_bool((r === 9n)))))
                )
              )
            );
          })()))) {
          return xaBeX64SwSplitPro(tail(xs), 5n, preAcc, cons(ins, proAcc), al_wrap((nsp + 1n)), (spillM | al_wrap((1n << (nth(3n, ins) & 63n)))));
        } else {
          return [reverse(preAcc), reverse(proAcc), xs, spillM];
        }
      }
      default:
      {
        return null;
      }
    }
  }
}

/** Parse a clean epilogue tail `[0..3 callee restores]; (1 4 5); (19 5); (21) | (7 ext-lbl)`, returning the terminator or nil. */
function xaBeX64SwParseEpi(xs, nrest) {
  if ((xs === null)) {
    return null;
  } else if (((nrest < 3n) &&
    (head(head(xs)) === 2n) &&
    (nth(2n, head(xs)) === 5n) &&
    (nth(3n, head(xs)) < 0n) &&
    al_truthy((() => {
      const r = nth(1n, head(xs));
      return (al_bool((r === 3n)) || (al_bool((r === 14n)) || al_bool((r === 15n))));
    })()))) {
    return xaBeX64SwParseEpi(tail(xs), al_wrap((nrest + 1n)));
  } else if ((al_equal(head(xs), [1n, 4n, 5n]) &&
    pairp(tail(xs)) &&
    al_equal(nth(1n, xs), [19n, 5n]) &&
    pairp(tail(tail(xs))))) {
    const tm = nth(2n, xs);
    const top = head(tm);
    if ((top === 21n)) {
      return tm;
    } else if (((top === 7n) && (!(al_truthy(xaBeX64PeepLocalLblP(nth(1n, tm))))))) {
      return tm;
    } else {
      return null;
    }
  } else {
    return null;
  }
}

/**
 * Parse a clean early-exit block body (0..6 pure ops + clean epilogue), returning `(cons body term)` or nil.
 * When `allow-empty-tail-p` is nil, reject empty-body external tailcalls `(7 ext)` so downstream `xa-peep-opt`
 * never threads `(5 cc L); L: (7 ext)` into a cross-function `jcc` disallowed by `alien-ir-verify`.
 */
function xaBeX64SwParseExitBody(xs, k, acc, allowEmptyTailP) {
  const epi = xaBeX64SwParseEpi(xs, 0n);
  if ((!(epi === null))) {
    if (((acc === null) && (head(epi) === 7n) && (!al_truthy(allowEmptyTailP)))) {
      return null;
    } else {
      return cons(reverse(acc), epi);
    }
  } else if (((xs === null) || (k >= 6n))) {
    return null;
  } else {
    const ins = head(xs);
    const rw = xaBeX64SwPureRw(ins, true);
    const dm = xaBeX64RcsDefMask(ins, null);
    if (((rw >= 0n) && ((rw & 48n) === 0n) && ((dm & 61496n) === 0n))) {
      return xaBeX64SwParseExitBody(tail(xs), al_wrap((k + 1n)), cons(ins, acc), allowEmptyTailP);
    } else {
      return null;
    }
  }
}

/**
 * Collect candidate local `jcc` target labels reachable in the pure straight-line entry prefix (fast O(1) filter
 * avoiding a full-function exit scan on functions whose entry has no hoistable branch).
 */
function xaBeX64SwPrefixCands(xs, forbidWmask, candM) {
  if ((xs === null)) {
    return candM;
  } else {
    const ins = head(xs);
    const op = head(ins);
    if ((op === 5n)) {
      const tgt = nth(2n, ins);
      if (al_truthy(xaBeX64PeepLocalLblP(tgt))) {
        return xaBeX64SwPrefixCands(tail(xs), forbidWmask, mapPut(((candM === null) ? new Map() : candM), tgt, true));
      } else {
        return candM;
      }
    } else {
      const rw = xaBeX64SwPureRw(ins, null);
      const dm = xaBeX64RcsDefMask(ins, null);
      if (((rw >= 0n) && ((rw & 48n) === 0n) && ((dm & forbidWmask) === 0n))) {
        return xaBeX64SwPrefixCands(tail(xs), forbidWmask, candM);
      } else {
        return candM;
      }
    }
  }
}

/** Collect clean early-exit blocks ONLY for local labels present in `cand-m` (`L -> (cons body term)`). */
function xaBeX64SwCollectExits(xs, candM, allowEmptyTailP, m) {
  if ((xs === null)) {
    return m;
  } else {
    const ins = head(xs);
    if (((head(ins) === 0n) && candM.has(nth(1n, ins)))) {
      const eb = xaBeX64SwParseExitBody(tail(xs), 0n, null, allowEmptyTailP);
      return xaBeX64SwCollectExits(tail(xs), candM, allowEmptyTailP, ((eb === null) ? m : mapPut(m, nth(1n, ins), eb)));
    } else {
      return xaBeX64SwCollectExits(tail(xs), candM, allowEmptyTailP, m);
    }
  }
}

/**
 * Scan the straight-line entry prefix of `rest` for the longest hoistable sequence ending at a clean early-exit `jcc`
 * where RFLAGS is dead before entering the prologue (since `sub rsp` modifies RFLAGS). Returns `(cons rev-pfx rem)` or nil.
 */
function xaBeX64SwScanPrefix(xs, cleanExits, forbidWmask, pfxAcc, best) {
  if ((xs === null)) {
    return best;
  } else {
    const ins = head(xs);
    const r1 = tail(xs);
    const op = head(ins);
    if ((op === 5n)) {
      if ((!(cleanExits.has(nth(2n, ins))))) {
        return best;
      } else {
        const pfx1 = cons(ins, pfxAcc);
        const nbest = (al_truthy(xaBeX64PeepFlagsDeadNextP(r1, null, 6n)) ? cons(pfx1, r1) : best);
        return xaBeX64SwScanPrefix(r1, cleanExits, forbidWmask, pfx1, nbest);
      }
    } else {
      const rw = xaBeX64SwPureRw(ins, null);
      const dm = xaBeX64RcsDefMask(ins, null);
      if (((rw >= 0n) && ((rw & 48n) === 0n) && ((dm & forbidWmask) === 0n))) {
        return xaBeX64SwScanPrefix(r1, cleanExits, forbidWmask, cons(ins, pfxAcc), best);
      } else {
        return best;
      }
    }
  }
}

/**
 * Rewrite hoisted prefix `(5 cc L_exit)` branches to fresh frameless local `.Lsw_` exit stubs (keeping all `jcc`
 * targets strictly local for `alien-ir-verify` compatibility, while tail-jumping via `(7 ext-lbl)` or returning via `(21)`).
 */
function xaBeX64SwRewritePfx(xs, cleanExits, stubLblM, cmod, pfxAcc, stubsAcc) {
  if ((xs === null)) {
    return [reverse(pfxAcc), reverse(stubsAcc), cmod];
  } else {
    const ins = head(xs);
    if ((head(ins) === 5n)) {
      const cc = nth(1n, ins);
      const lex = nth(2n, ins);
      const eb = cleanExits.get(lex);
      const body = head(eb);
      const term = tail(eb);
      if (stubLblM.has(lex)) {
        return xaBeX64SwRewritePfx(tail(xs), cleanExits, stubLblM, cmod, cons([5n, cc, stubLblM.get(lex)], pfxAcc), stubsAcc);
      } else {
        const lp = xaCmodLabel(".Lsw_", cmod);
        const slbl = head(lp);
        const cmod1 = tail(lp);
        const st1 = cons(term, xaRevPrepend(body, cons([0n, slbl], stubsAcc)));
        return xaBeX64SwRewritePfx(tail(xs), cleanExits, mapPut(stubLblM, lex, slbl), cmod1, cons([5n, cc, slbl], pfxAcc), st1);
      }
    } else {
      return xaBeX64SwRewritePfx(tail(xs), cleanExits, stubLblM, cmod, cons(ins, pfxAcc), stubsAcc);
    }
  }
}

/**
 * Early-exit prologue shrink-wrapping: hoist straight-line pure entry checks and early-exit branches above `push rbp`
 * (sinking up to 2 entry-param spills into the prologue) so fast-exit paths execute frameless with zero stack ops.
 */
function xaBeX64ShrinkWrap(ir, fr, fnLbl, noguardP, cmod) {
  if (((ir === null) ||
    al_truthy(xaBeX64FrFramelessP(fr)) ||
    (!(xaBeX64FrProfFid(fr) === null)) ||
    (xaBeX64FrAllocaBase(fr) < 0n) ||
    al_truthy(xaCmodSandboxP(cmod)))) {
    return cons(ir, cmod);
  } else {
    const sp = xaBeX64SwSplitPro(ir, 0n, null, null, 0n, 0n);
    if ((sp === null)) {
      return cons(ir, cmod);
    } else {
      const prePro = nth(0n, sp);
      const pro = nth(1n, sp);
      const rest = nth(2n, sp);
      const spillM = nth(3n, sp);
      const forbidWm = (61496n | spillM);
      const candM = xaBeX64SwPrefixCands(rest, forbidWm, null);
      if ((candM === null)) {
        return cons(ir, cmod);
      } else {
        const allowEt = (
          al_truthy(noguardP)
            ? (
              stringp(fnLbl) &&
              (
                al_bool((al_len(fnLbl) >= 3n)) &&
                (
                  al_bool((al_at(fnLbl, 0n) === 114n)) &&
                  (al_bool((al_at(fnLbl, 1n) === 116n)) && al_bool((al_at(fnLbl, 2n) === 95n)))
                )
              )
            )
            : null
        );
        const cleanExits = xaBeX64SwCollectExits(rest, candM, allowEt, new Map());
        if ((al_len(cleanExits) === 0n)) {
          return cons(ir, cmod);
        } else {
          const cut = xaBeX64SwScanPrefix(rest, cleanExits, forbidWm, null, null);
          if ((cut === null)) {
            return cons(ir, cmod);
          } else {
            const rw = xaBeX64SwRewritePfx(reverse(head(cut)), cleanExits, new Map(), cmod, null, null);
            const pfxRw = nth(0n, rw);
            const stubs = nth(1n, rw);
            const cmod1 = nth(2n, rw);
            const ir1 = xaAppendFast(
              prePro,
              xaAppendFast(
                pfxRw,
                xaAppendFast(pro, ((stubs === null) ? tail(cut) : xaAppendFast(tail(cut), stubs)))
              )
            );
            return cons(ir1, cmod1);
          }
        }
      }
    }
  }
}

/** Emit prologue, entry parameter setup, and lowered hot+cold blocks into one x86-64 IR instruction list. */
function xaBeX64EmitFnBodyEx(airLFn, raRes, locMap, vmap, fr, fnLblMap, dataMap, fnLbl, entryAliases, noguardP, blkLblMap, bmap, useCntM, bjoinM, emitOrd, target, cloSelfVids, cmod1) {
  const blks = xaAirFnBlocks(airLFn);
  const fscanFl = ((al_len(fr) > 26n) ? al_at(fr, 26n) : null);
  const hasSw = (
    (fscanFl === null)
      ? head(xaBeX64FnHasJtblOrFpP(blks, 0n, xaAirVNblks(blks), null, null))
      : al_bool((!((fscanFl & 8n) === 0n)))
  );
  const hasFpGet = (
    (fscanFl === null)
      ? tail(xaBeX64FnHasJtblOrFpP(blks, 0n, xaAirVNblks(blks), null, null))
      : al_bool((!((fscanFl & 4n) === 0n)))
  );
  const jblRes = (al_truthy(hasSw) ? xaBeX64AllocJtblBlkLbls(airLFn, bmap, bjoinM, cmod1) : cons(null, cmod1));
  const jtblBlkM = head(jblRes);
  const cmod2 = tail(jblRes);
  const layout = xaAirOptLoopLayout(emitOrd, blks, bmap, null, null);
  const ctx = [
    fnLblMap,
    dataMap,
    locMap,
    vmap,
    fr,
    raRes,
    blkLblMap,
    bmap,
    useCntM,
    bjoinM,
    tail(layout),
    xaBeX64SavePlanMap(xaAirRaResSavePlan(raRes), new Map()),
    jtblBlkM
  ];
  const st0 = [null, null, cmod2];
  const st1 = xaBeX64EmitPrologueOpts(fnLbl, entryAliases, noguardP, fr, st0);
  const st2 = xaBeX64EmitEntryParams(airLFn, raRes, locMap, vmap, fr, target, cloSelfVids, st1);
  const st3 = xaBeX64LowerBlksLoop(head(layout), airLFn, ctx, st2);
  const irRaw = xaAppendFast(reverse(nth(0n, st3)), reverse(nth(1n, st3)));
  const coldFirst = xaBeX64GcdLast(nth(1n, st3));
  const callArM = (
    ((((fscanFl === null) ? 17n : fscanFl) & 17n) === 0n)
      ? null
      : xaBeX64CollectFnArities(blks, 0n, xaAirVNblks(blks), fnLblMap, new Map())
  );
  const irPeep = xaBeX64PeepholeEx(irRaw, fr, hasSw, hasFpGet, cmod1, nth(2n, st3), coldFirst, callArM);
  const irRcs = xaBeX64RemapCalleeSaved(irPeep, fr, cloSelfVids, hasFpGet, callArM);
  const irGcd = xaBeX64Gcd(xaBeX64TrimFrame(irRcs, fr), fr, cmod1, nth(2n, st3), coldFirst);
  return xaBeX64ShrinkWrap(irGcd, fr, fnLbl, noguardP, nth(2n, st3));
}

/**
 * Split a counted frame's IR at the end of its prologue: entry labels, optional stack guard, push rbp,
 * mov rbp, rsp, push-i N-TOT, the saved-root pushes ROOTS, exactly N-TOT - |ROOTS| nil pushes, then an optional
 * sub rsp. Returns (reversed-prefix-with-push-i-of-|ROOTS| raw-sub rest), or nil for any other shape.
 */
function xaBeX64GcdSplit(xs, nTot, roots, k, phase, acc) {
  if ((xs === null)) {
    return null;
  } else {
    const ins = head(xs);
    switch (phase) {
      case 0n:
      {
        if ((head(ins) === 0n)) {
          return xaBeX64GcdSplit(tail(xs), nTot, roots, k, 0n, cons(ins, acc));
        } else if (al_equal(ins, [70n, 11n, 504n])) {
          return xaBeX64GcdSplit(tail(xs), nTot, roots, k, 0n, cons(ins, acc));
        } else if (al_equal(ins, [22n, 4n, 11n])) {
          return xaBeX64GcdSplit(tail(xs), nTot, roots, k, 0n, cons(ins, acc));
        } else if (al_equal(ins, [5n, "be", "rt_sb_stack_err"])) {
          return xaBeX64GcdSplit(tail(xs), nTot, roots, k, 0n, cons(ins, acc));
        } else if (al_equal(ins, [18n, 5n])) {
          return xaBeX64GcdSplit(tail(xs), nTot, roots, k, 1n, cons(ins, acc));
        } else {
          return null;
        }
      }
      case 1n:
      {
        if (al_equal(ins, [1n, 5n, 4n])) {
          return xaBeX64GcdSplit(tail(xs), nTot, roots, k, 2n, cons(ins, acc));
        } else {
          return null;
        }
      }
      case 2n:
      {
        if (al_equal(ins, [20n, nTot])) {
          return xaBeX64GcdSplit(tail(xs), nTot, roots, k, 3n, cons([20n, k], acc));
        } else {
          return null;
        }
      }
      case 3n:
      {
        if ((!(roots === null))) {
          if (al_equal(ins, [18n, xaBeX64GprId(head(roots))])) {
            return xaBeX64GcdSplit(tail(xs), nTot, tail(roots), k, 3n, cons(ins, acc));
          } else {
            return null;
          }
        } else {
          return xaBeX64GcdSkipNils(xs, al_wrap((nTot - k)), acc);
        }
      }
      default:
      {
        return null;
      }
    }
  }
}

/** Drop exactly n nil pushes (push-i 7) and an optional following sub rsp (see xa-be-x64-gcd-split). */
function xaBeX64GcdSkipNils(xs, n, acc) {
  if ((n > 0n)) {
    if (((!(xs === null)) && al_equal(head(xs), [20n, 7n]))) {
      return xaBeX64GcdSkipNils(tail(xs), al_wrap((n - 1n)), acc);
    } else {
      return null;
    }
  } else if (((!(xs === null)) &&
    (head(head(xs)) === 12n) &&
    al_equal(nth(1n, head(xs)), 4n) &&
    numberp(nth(2n, head(xs))))) {
    return [acc, nth(2n, head(xs)), tail(xs)];
  } else {
    return [acc, 0n, xs];
  }
}

/**
 * True when `lbl` is a machine-checked fatal runtime trap emitted by `xa-be-x64-emit-trap-call*` or fuel tick
 * that never returns to the instruction after `call` (so the trailing `pause` is an unreachable exit for `xa-gcd-run`).
 */
function xaBeX64GcdNoreturnLblP(lbl) {
  return (
    stringp(lbl) &&
    (
      (al_bool((al_len(lbl) > 7n)) && al_equal(al_sub(lbl, 0n, 7n), "rt_err_")) ||
      (
        al_equal(lbl, "rt_prim_oob") ||
        (
          al_equal(lbl, "rt_prim_oob_val") ||
          (
            al_equal(lbl, "rt_div_zero") ||
            (
              al_equal(lbl, "rt_sb_cap_err") ||
              (
                al_equal(lbl, "rt_sb_stack_err") ||
                (
                  al_equal(lbl, "rt_sandbox_fuel_err") ||
                  (al_equal(lbl, "rt_gc_oom") || al_equal(lbl, "rt_fatal_str"))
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
 * Produce a 1-to-1 same-index shadow instruction list for `xa-gcd-run` where any `(75)` (`pause`) immediately after
 * a fatal trap call becomes `(46 0)` (an unreachable exit event in `xa-gcd-fwd`), preventing GC-slot liveness from
 * bleeding backward from unrelated cold blocks through `pause` to function entry.
 */
function xaBeX64GcdMarkTraps(xs, prevTrapP, acc) {
  if ((xs === null)) {
    return reverse(acc);
  } else {
    const ins = head(xs);
    const op = head(ins);
    if ((al_truthy(prevTrapP) && (op === 75n))) {
      return xaBeX64GcdMarkTraps(tail(xs), null, cons([46n, 0n], acc));
    } else {
      return xaBeX64GcdMarkTraps(tail(xs), ((op === 9n) ? xaBeX64GcdNoreturnLblP(nth(1n, ins)) : null), cons(ins, acc));
    }
  }
}

/**
 * Running GC slot counts for a counted -O2 frame (see xa-gcd-run): the prologue pushes the saved-root count instead
 * of n-tot and reserves the remaining GC slots without nil-filling them; count stores and nil fills precede the
 * safepoints that need them. Returns IR unchanged when the prologue has another shape or the pass declines.
 */
function xaBeX64Gcd(ir, fr, cmodIn, cmodOut, coldFirst) {
  if (((!al_truthy(xaBeX64FrCountedP(fr))) ||
    al_truthy(xaBeX64FrFramelessP(fr)) ||
    (!al_truthy(xaCmodO2P(cmodOut))))) {
    return ir;
  } else {
    const nTot = xaBeX64FrNTot(fr);
    const roots = xaBeX64FrSavedRoots(fr);
    const k = xaListLen(roots);
    const sp = ((k < nTot) ? xaBeX64GcdSplit(ir, nTot, roots, k, 0n, null) : null);
    const bodyGcd = ((sp === null) ? null : xaBeX64GcdMarkTraps(nth(2n, sp), null, null));
    const dyn = (
      (sp === null)
        ? null
        : xaGcdRun(
          [bodyGcd],
          nTot,
          k,
          xaCmodXcmdata(cmodOut),
          xaCmodXcmdata(cmodIn),
          new Map(),
          xaBeX64GcdColdIdx(nth(2n, sp), coldFirst, 0n)
        )
    );
    if ((dyn === null)) {
      return ir;
    } else {
      const sub = al_wrap((al_wrap((8n * al_wrap((nTot - k)))) + nth(1n, sp)));
      const pre = xaBeX64GcdSetCount(nth(0n, sp), k, nth(2n, dyn), null);
      const acc = ((sub > 0n) ? cons([12n, 4n, sub], pre) : pre);
      return reverse(xaGcdRewrite(nth(2n, sp), null, 0n, nth(1n, dyn), xaGcdEmitFills(head(dyn), 0n, acc)));
    }
  }
}

/** Last element of a list (the first instruction of a reversed cold-code accumulator), or nil. */
function xaBeX64GcdLast(xs) {
  if ((xs === null)) {
    return null;
  } else if ((tail(xs) === null)) {
    return head(xs);
  } else {
    return xaBeX64GcdLast(tail(xs));
  }
}

/**
 * Index in XS of the label instruction COLD-FIRST that starts the out-of-line cold code (xa-gcd-run treats safepoints
 * from there on as slow paths), or a huge index when it is absent or not a label.
 */
function xaBeX64GcdColdIdx(xs, coldFirst, i) {
  if (((xs === null) || (!pairp(coldFirst)) || (!(al_eq(head(coldFirst), 0n))))) {
    return 1073741824n;
  } else if ((al_eq(head(head(xs)), 0n) && al_equal(head(xs), coldFirst))) {
    return i;
  } else {
    return xaBeX64GcdColdIdx(tail(xs), coldFirst, al_wrap((i + 1n)));
  }
}

/**
 * Replace the prologue header push-i of the split prefix (a reversed list holding exactly one (20 k)) by the count
 * xa-gcd-run chose (k in running mode, the largest needed count in static mode).
 */
function xaBeX64GcdSetCount(xs, k, c, acc) {
  if ((k === c)) {
    return xs;
  } else if ((xs === null)) {
    return reverse(acc);
  } else if (al_equal(head(xs), [20n, k])) {
    return xaRevPrepend(acc, cons([20n, c], tail(xs)));
  } else {
    return xaBeX64GcdSetCount(tail(xs), k, c, cons(head(xs), acc));
  }
}

/** Emit a function body via `xa-be-x64-emit-fn-body-ex` with boolean-join jump threading disabled. */
function xaBeX64EmitFnBody(airLFn, raRes, locMap, vmap, fr, fnLblMap, dataMap, fnLbl, entryAliases, noguardP, blkLblMap, bmap, useCntM, emitOrd, target, cloSelfVids, cmod1) {
  return xaBeX64EmitFnBodyEx(airLFn, raRes, locMap, vmap, fr, fnLblMap, dataMap, fnLbl, entryAliases, noguardP, blkLblMap, bmap, useCntM, null, emitOrd, target, cloSelfVids, cmod1);
}

/**
 * Compile one AIR-L function to x86-64 IR, returning an error value (fail closed) when a 256-bit vector would cross
 * a function boundary, which the SysV lowering cannot carry; otherwise `xa-be-x64-compile-fn-ra` does the work.
 */
function xaBeX64CompileFnWithTgt(airLFn, fnLblMap, dataMap, cmod, fastRaP, checkP, target) {
  const wideSite = xaBeX64WideAbiSite(airLFn);
  if ((wideSite === null)) {
    return xaBeX64CompileFnRa(airLFn, fnLblMap, dataMap, cmod, fastRaP, checkP, target);
  } else {
    return xaAirErr(("x64 SIMD: 256-bit vector crosses a function boundary as " + (wideSite + (" in " + String(xaAirFnName(airLFn))))));
  }
}

/**
 * Lower one ABI-checked AIR-L function: MIR build, full or fast RA, optional post-RA check, optimistic frameless
 * emission with automatic framed retry on negative-rbp access, and IR check.
 */
function xaBeX64CompileFnRa(airLFn, fnLblMap, dataMap, cmod, fastRaP, checkP, target) {
  const mirRes = xaBeX64BuildMir(airLFn, target);
  const mfn = nth(0n, mirRes);
  const vmap = nth(1n, mirRes);
  const vrepM = nth(2n, mirRes);
  const bmap = nth(3n, mirRes);
  const cloSelfVids = nth(4n, mirRes);
  const raRes = (
    al_truthy(fastRaP)
      ? xaAirRaAllocateFastOpts(mfn, target, checkP)
      : xaAirRaAllocateOpts(mfn, target, checkP)
  );
  const raChk = (al_truthy(checkP) ? xaAirRaCheckResult(mfn, target, raRes) : [true, null]);
  if ((nth(0n, raChk) === null)) {
    return xaAirErr(("Post-RA check failed in " + (xaAirFnName(airLFn) + (": " + xaBeX64JoinErrs(nth(1n, raChk))))));
  } else {
    const fname = xaAirFnName(airLFn);
    const fnLbl = xaBeX64FnLbl(fname, fnLblMap);
    const fattrs = xaAirFnAttrs(airLFn);
    const noguardP = xaAirVHasAttrP(fattrs, "noguard");
    const entryAliases = xaBeX64FnEntryAliases(fattrs, null);
    const blks = xaAirFnBlocks(airLFn);
    const nblks = xaAirVNblks(blks);
    const blRes = xaBeX64AllocBlkLbls(0n, nblks, new Map(), cmod);
    const blkLblMap = head(blRes);
    const cmod1 = tail(blRes);
    const locMap = xaAirRaResLocMap(raRes);
    const useCntM = xaBeX64CountFnUsesBlks(blks, 0n, nblks, new Map());
    const bjoinM = xaBeX64BuildBoolJoins(blks, 0n, nblks, useCntM, new Map());
    const emitOrd = xaBeX64PartitionColdOrderEx(xaAirRaResOrder(raRes), blks, bjoinM, null, null);
    const fr0 = xaBeX64BuildFrameOpts(airLFn, mfn, raRes, vrepM, sym("try-frameless"));
    const res0 = xaBeX64EmitFnBodyEx(airLFn, raRes, locMap, vmap, fr0, fnLblMap, dataMap, fnLbl, entryAliases, noguardP, blkLblMap, bmap, useCntM, bjoinM, emitOrd, target, cloSelfVids, cmod1);
    const needRetry = (al_truthy(xaBeX64FrFramelessP(fr0)) ? xaBeX64IrUsesNegRbpP(head(res0)) : null);
    const fr = (
      al_truthy(needRetry)
        ? xaBeX64BuildFrameOpts(airLFn, mfn, raRes, vrepM, sym("force-frame"))
        : fr0
    );
    const res1 = (
      al_truthy(needRetry)
        ? xaBeX64EmitFnBodyEx(airLFn, raRes, locMap, vmap, fr, fnLblMap, dataMap, fnLbl, entryAliases, noguardP, blkLblMap, bmap, useCntM, bjoinM, emitOrd, target, cloSelfVids, cmod1)
        : res0
    );
    const irList = head(res1);
    const newCmod = tail(res1);
    const nVregs = al_len(xaAirRaMfnVregs(mfn));
    const nGcSlots = xaBeX64FrNTot(fr);
    const totBytes = xaBeX64FrTotBytes(fr);
    const pushi0 = xaBeX64IrFirstPushi(irList);
    const nGcMin = (
      (numberp(pushi0) && (pushi0 < nGcSlots) && al_truthy(xaCmodO2P(cmod1)))
        ? xaListLen(xaBeX64FrSavedRoots(fr))
        : nGcSlots
    );
    const chk = (
      al_truthy(checkP)
        ? xaBeX64CheckIrOpts(irList, xaBeX64FrCountedP(fr), nGcMin, noguardP)
        : cons(true, null)
    );
    if ((head(chk) === null)) {
      return xaAirErr(("Post-emission IR check failed in " + (fname + (": " + xaBeX64JoinErrs(tail(chk))))));
    } else {
      return xaAirOk([irList, newCmod, [nVregs, nGcSlots, totBytes, xaAirRaResMode(raRes)]]);
    }
  }
}

/** Compile one AIR-L function to x86-64 IR using the default x86-64 RA target descriptor and caller-chosen check flags. */
function xaBeX64CompileFnOpts(airLFn, fnLblMap, dataMap, cmod, fastRaP, checkP) {
  return xaBeX64CompileFnWithTgt(airLFn, fnLblMap, dataMap, cmod, fastRaP, checkP, xaAirRaTargetX64());
}

/** Compile one AIR-L function to x86-64 IR with post-RA and post-emission checks enabled. */
function xaBeX64CompileFn(airLFn, fnLblMap, dataMap, cmod, fastRaP) {
  return xaBeX64CompileFnOpts(airLFn, fnLblMap, dataMap, cmod, fastRaP, true);
}

/** Build a lookup map from AIR module `(data name kind payload)` entries for constant lowering. */
function xaBeX64BuildDataMapLoop(entries, dm) {
  if ((entries === null)) {
    return dm;
  } else {
    const d = head(entries);
    return xaBeX64BuildDataMapLoop(tail(entries), mapPut(dm, String(nth(0n, d)), [String(nth(1n, d)), nth(2n, d)]));
  }
}

/** Compile every function in an AIR-L module sequentially using a hoisted target descriptor. */
function xaBeX64CompileModLoopTgt(funcs, fnLblMap, dataMap, cmod, fastRaP, checkP, target, acc) {
  if ((funcs === null)) {
    return xaAirOk([reverse(acc), cmod]);
  } else {
    const res = xaBeX64CompileFnWithTgt(head(funcs), fnLblMap, dataMap, cmod, fastRaP, checkP, target);
    if (al_truthy(xaAirErrP(res))) {
      return res;
    } else {
      const payload = tail(res);
      const fnIr = nth(0n, payload);
      const cmod1 = nth(1n, payload);
      return xaBeX64CompileModLoopTgt(tail(funcs), fnLblMap, dataMap, cmod1, fastRaP, checkP, target, cons(fnIr, acc));
    }
  }
}

/** Compile every function in an AIR-L module sequentially while threading updated cmod intern tables. */
function xaBeX64CompileModLoopOpts(funcs, fnLblMap, dataMap, cmod, fastRaP, checkP, acc) {
  return xaBeX64CompileModLoopTgt(funcs, fnLblMap, dataMap, cmod, fastRaP, checkP, xaAirRaTargetX64(), acc);
}

/** Compile a module's function list with post-RA and post-emission checks enabled. */
function xaBeX64CompileModLoop(funcs, fnLblMap, dataMap, cmod, fastRaP, acc) {
  return xaBeX64CompileModLoopOpts(funcs, fnLblMap, dataMap, cmod, fastRaP, true, acc);
}

/** Verify and compile an entire AIR-L module to x86-64 IR lists with explicit privilege and check flags. */
function xaBeX64CompileModFullOpts(airLMod, fnLblMap, cmod, fastRaP, allowPrivP, verifyP, checkP) {
  const vres = (al_truthy(verifyP) ? xaAirVerifyModOpts(airLMod, allowPrivP) : [true, null]);
  if ((nth(0n, vres) === null)) {
    return xaAirErr(("AIR module verification failed: " + xaBeX64JoinErrs(nth(1n, vres))));
  } else {
    const dm = xaBeX64BuildDataMapLoop(xaAirModData(airLMod), new Map());
    return xaBeX64CompileModLoopOpts(xaAirModFuncs(airLMod), fnLblMap, dm, cmod, fastRaP, checkP, null);
  }
}

/** Verify and compile an AIR-L module with checks enabled and configurable privileged-op permission. */
function xaBeX64CompileModOpts(airLMod, fnLblMap, cmod, fastRaP, allowPrivP) {
  return xaBeX64CompileModFullOpts(airLMod, fnLblMap, cmod, fastRaP, allowPrivP, true, true);
}

/** Public entry point to verify and compile a standard (non-privileged) AIR-L module to x86-64 IR. */
function xaBeX64CompileMod(airLMod, fnLblMap, cmod, fastRaP) {
  return xaBeX64CompileModOpts(airLMod, fnLblMap, cmod, fastRaP, null);
}

/** Build the external-symbol map (host runtime name -> absolute address) from the `rt_jit_symtab` alist. */
function xaBeX64JitExtTbl(symalist, tbl) {
  if ((symalist === null)) {
    return tbl;
  } else {
    const ent = head(symalist);
    return xaBeX64JitExtTbl(tail(symalist), mapPut(tbl, head(ent), tail(ent)));
  }
}

/**
 * Seed the assembler's global label table with host symbols not shadowed by a unit-local label, so a forward
 * reference to a local definition can never be pre-bound to a same-named runtime address.
 */
function xaBeX64JitSeedTbl(symalist, localLbls, tbl) {
  if ((symalist === null)) {
    return tbl;
  } else {
    const ent = head(symalist);
    return xaBeX64JitSeedTbl(tail(symalist), localLbls, (localLbls.has(head(ent)) ? tbl : xaLblPut(head(ent), tail(ent), tbl)));
  }
}

/** Look up an external host symbol address, failing closed on names missing from `rt_jit_symtab`. */
function xaBeX64JitLookupExt(sym_2, extTbl) {
  const hit = extTbl.get(sym_2);
  if ((hit === null)) {
    throw new Error(("Unknown x86-64 JIT symbol: " + String(sym_2)));
  } else {
    return hit;
  }
}

/**
 * True iff a rel32/RIP-relative reference from anywhere inside the 32 MiB (+64 KiB) JIT buffer at `jitvbase`
 * reaches `addr` without signed 32-bit displacement overflow.
 */
function xaBeX64JitRel32SafeP(addr, jitvbase) {
  return (
    al_bool(((addr - (jitvbase + 33619968n)) >= -2147483648n)) &&
    al_bool(((addr - jitvbase) <= 2147483647n))
  );
}

/** Record every string label defined in a normalized IR/data list (numeric labels stay function-local). */
function xaBeX64JitCollectLbls(insts, tbl) {
  if ((insts === null)) {
    return tbl;
  } else {
    const ins = head(insts);
    if ((pairp(ins) && (head(ins) === 0n) && stringp(nth(1n, ins)))) {
      return xaBeX64JitCollectLbls(tail(insts), mapPut(tbl, nth(1n, ins), true));
    } else {
      return xaBeX64JitCollectLbls(tail(insts), tbl);
    }
  }
}

/** Record the string labels of every normalized function IR in `irs`. */
function xaBeX64JitCollectIrsLbls(irs, tbl) {
  if ((irs === null)) {
    return tbl;
  } else {
    return xaBeX64JitCollectIrsLbls(tail(irs), xaBeX64JitCollectLbls(head(irs), tbl));
  }
}

/** Normalize every function IR in `irs` to numeric opcodes, preserving order. */
function xaBeX64JitNormIrs(irs, acc) {
  if ((irs === null)) {
    return reverse(acc);
  } else {
    return xaBeX64JitNormIrs(tail(irs), cons(xaNormInsts(head(irs)), acc));
  }
}

/** External target of a label operand: a string label not defined by the unit itself, else nil. */
function xaBeX64JitExtTarget(lbl, localLbls) {
  if ((stringp(lbl) && (!localLbls.has(lbl)))) {
    return lbl;
  } else {
    return null;
  }
}

/**
 * Clear the hot and cold code accumulators of an xa-cmod. Plain functions stand in for `xa-cmod-upd` here: that
 * macro is defined in a later module, which the single-pass Stage-0 VM cannot expand inside this file.
 */
function xaBeX64CmodResetCode(mod) {
  return cons(null, cons(null, tail(tail(mod))));
}

/** Clear only the hot code accumulator of an xa-cmod, keeping its cold code, id counter, and metadata. */
function xaBeX64CmodResetHot(mod) {
  return cons(null, tail(mod));
}

/** Set the pure flag (metadata slot 20) and `xcmo2` (slot 21) of an xa-cmod, as for sandboxed JIT modules. */
function xaBeX64CmodSetPureO2(mod, o2val) {
  return xaCmodWithV(mod, mapPut(mapPut(tail(tail(tail(mod))), 20n, true), 21n, o2val));
}

/** First veneer id at or after `id` whose `.Ljit_ven_<id>` label collides with no unit-local or external label. */
function xaBeX64JitFreeVenId(id, localLbls, extTbl) {
  const vlbl = (".Ljit_ven_" + String(id));
  if ((localLbls.has(vlbl) || extTbl.has(vlbl))) {
    return xaBeX64JitFreeVenId(al_wrap((id + 1n)), localLbls, extTbl);
  } else {
    return id;
  }
}

/**
 * Return (label next-id ven-map ven-rev) for the deduplicated register-free far veneer
 * `jmp qword ptr [rip + 2]; ud2; .quad addr` (`FF 25 02 00 00 00 0F 0B` = 796855659068007935 LE + 8-byte addr).
 * Preserves every GPR (including r11 live into rt_tail_guard / rt_tail_guard_chk), flags, and stack.
 */
function xaBeX64JitAddVeneer(sym_2, jc, nextId, venMap, venRev) {
  const hit = venMap.get(sym_2);
  if ((!(hit === null))) {
    return [hit, nextId, venMap, venRev];
  } else {
    const addr = xaBeX64JitLookupExt(sym_2, nth(1n, jc));
    const vid = xaBeX64JitFreeVenId(nextId, nth(0n, jc), nth(1n, jc));
    const vlbl = (".Ljit_ven_" + String(vid));
    const venRev2 = cons([46n, addr], cons([46n, 796855659068007935n], cons([0n, vlbl], venRev)));
    return [vlbl, al_wrap((vid + 1n)), mapPut(venMap, sym_2, vlbl), venRev2];
  }
}

/**
 * Rewrite one branch (`op`/`cc` prefix + external `ext`) as a rel32 form when near, else through a far veneer;
 * short rel8 forms are widened since external targets are never within rel8 range.
 */
function xaBeX64JitRwBranch(wop, cc, ext, jc, nextId, venMap, venRev, acc) {
  const addr = xaBeX64JitLookupExt(ext, nth(1n, jc));
  if (al_truthy(xaBeX64JitRel32SafeP(addr, nth(2n, jc)))) {
    return [cons(((cc === null) ? [wop, ext] : [wop, cc, ext]), acc), nextId, venMap, venRev];
  } else {
    const vr = xaBeX64JitAddVeneer(ext, jc, nextId, venMap, venRev);
    const vlbl = nth(0n, vr);
    return [cons(((cc === null) ? [wop, vlbl] : [wop, cc, vlbl]), acc), nth(1n, vr), nth(2n, vr), nth(3n, vr)];
  }
}

/**
 * Rewrite one normalized instruction against the JIT link context `jc` = (local-lbls ext-tbl jitvbase), returning
 * (acc next-id ven-map ven-rev): far `lea-rip`/`mov-rrip` become `movabs` (+ load), far `mov-ripr` stores go
 * through r11, and external `quad-label` words become absolute quads.
 */
function xaBeX64JitRwIns(ins, jc, nextId, venMap, venRev, acc) {
  const op = head(ins);
  const localLbls = nth(0n, jc);
  const extTbl = nth(1n, jc);
  const jitvbase = nth(2n, jc);
  if (((op === 7n) || (op === 8n) || (op === 9n))) {
    const ext = xaBeX64JitExtTarget(nth(1n, ins), localLbls);
    if ((ext === null)) {
      return [cons(ins, acc), nextId, venMap, venRev];
    } else {
      return xaBeX64JitRwBranch(((op === 9n) ? 9n : 7n), null, ext, jc, nextId, venMap, venRev, acc);
    }
  } else if (((op === 5n) || (op === 6n))) {
    const ext = xaBeX64JitExtTarget(nth(2n, ins), localLbls);
    if ((ext === null)) {
      return [cons(ins, acc), nextId, venMap, venRev];
    } else {
      return xaBeX64JitRwBranch(5n, nth(1n, ins), ext, jc, nextId, venMap, venRev, acc);
    }
  } else if (((op === 15n) || (op === 16n))) {
    const ext = xaBeX64JitExtTarget(nth(2n, ins), localLbls);
    if ((ext === null)) {
      return [cons(ins, acc), nextId, venMap, venRev];
    } else {
      const addr = xaBeX64JitLookupExt(ext, extTbl);
      const reg = nth(1n, ins);
      if (al_truthy(xaBeX64JitRel32SafeP(addr, jitvbase))) {
        return [cons(ins, acc), nextId, venMap, venRev];
      } else if ((op === 15n)) {
        return [cons([4n, reg, addr], acc), nextId, venMap, venRev];
      } else {
        return [cons([2n, reg, reg, 0n], cons([4n, reg, addr], acc)), nextId, venMap, venRev];
      }
    }
  } else if ((op === 17n)) {
    const ext = xaBeX64JitExtTarget(nth(1n, ins), localLbls);
    if ((ext === null)) {
      return [cons(ins, acc), nextId, venMap, venRev];
    } else {
      const addr = xaBeX64JitLookupExt(ext, extTbl);
      const reg = nth(2n, ins);
      if (al_truthy(xaBeX64JitRel32SafeP(addr, jitvbase))) {
        return [cons(ins, acc), nextId, venMap, venRev];
      } else if ((reg === 11n)) {
        throw new Error("x86-64 JIT far mov-ripr from r11 unsupported");
      } else {
        return [cons([3n, 11n, 0n, reg], cons([4n, 11n, addr], acc)), nextId, venMap, venRev];
      }
    }
  } else if ((op === 47n)) {
    const ext = xaBeX64JitExtTarget(nth(1n, ins), localLbls);
    if ((ext === null)) {
      return [cons(ins, acc), nextId, venMap, venRev];
    } else {
      return [cons([46n, xaBeX64JitLookupExt(ext, extTbl)], acc), nextId, venMap, venRev];
    }
  } else {
    return [cons(ins, acc), nextId, venMap, venRev];
  }
}

/** Rewrite normalized function IR, threading veneer state only for opcodes with possible external references. */
function xaBeX64JitRwLoop(insts, jc, nextId, venMap, venRev, acc) {
  if ((insts === null)) {
    return [reverse(acc), nextId, venMap, venRev];
  } else {
    const ins = head(insts);
    switch (head(ins)) {
      case 5n:
      case 6n:
      case 7n:
      case 8n:
      case 9n:
      case 15n:
      case 16n:
      case 17n:
      case 47n:
      {
        const r = xaBeX64JitRwIns(ins, jc, nextId, venMap, venRev, acc);
        return xaBeX64JitRwLoop(tail(insts), jc, nth(1n, r), nth(2n, r), nth(3n, r), nth(0n, r));
      }
      default:
      {
        return xaBeX64JitRwLoop(tail(insts), jc, nextId, venMap, venRev, cons(ins, acc));
      }
    }
  }
}

/** Resolve external `quad-label` words in JIT data to absolute host addresses (all data references are absolute). */
function xaBeX64JitRewriteData(dforms, localLbls, extTbl, acc) {
  if ((dforms === null)) {
    return reverse(acc);
  } else {
    const ins = head(dforms);
    const ext = ((head(ins) === 47n) ? xaBeX64JitExtTarget(nth(1n, ins), localLbls) : null);
    return xaBeX64JitRewriteData(tail(dforms), localLbls, extTbl, cons(((ext === null) ? ins : [46n, xaBeX64JitLookupExt(ext, extTbl)]), acc));
  }
}

/**
 * Rewrite and stream each function IR into `sst` (per-function numeric label scopes), threading veneer state;
 * returns (sst next-id ven-map ven-rev).
 */
function xaBeX64JitStreamIrs(irs, jc, nextId, venMap, venRev, sst) {
  if ((irs === null)) {
    return [sst, nextId, venMap, venRev];
  } else {
    const rw = xaBeX64JitRwLoop(head(irs), jc, nextId, venMap, venRev, null);
    return xaBeX64JitStreamIrs(tail(irs), jc, nth(1n, rw), nth(2n, rw), nth(3n, rw), xaStreamAddFnIr(nth(0n, rw), nth(2n, jc), sst));
  }
}

/**
 * Link user, init, and top-level IR plus data into a W^X JIT package at `jitvbase`: user functions precede
 * `xa_init_program` (the backtrace symbolization bound), top-level code and far veneers follow it.
 */
function xaBeX64EmitJit(uIrs, initIr, topIrs, udata, symalist, jitvbase) {
  const uN = xaBeX64JitNormIrs(uIrs, null);
  const initN = xaNormInsts(initIr);
  const topN = xaBeX64JitNormIrs(topIrs, null);
  const udataN = xaNormInsts(udata);
  const localLbls = (() => {
    const __th_1 = new Map();
    const __th_2 = xaBeX64JitCollectIrsLbls(uN, __th_1);
    const __th_3 = xaBeX64JitCollectLbls(initN, __th_2);
    const __th_4 = xaBeX64JitCollectIrsLbls(topN, __th_3);
    return xaBeX64JitCollectLbls(udataN, __th_4);
  })();
  const extTbl = xaBeX64JitExtTbl(symalist, new Map());
  const jc = [localLbls, extTbl, jitvbase];
  const sst0 = xaStreamNew(0n, xaBeX64JitSeedTbl(symalist, localLbls, null));
  const r1 = xaBeX64JitStreamIrs(uN, jc, 0n, new Map(), null, sst0);
  const r2 = xaBeX64JitStreamIrs([initN], jc, nth(1n, r1), nth(2n, r1), nth(3n, r1), nth(0n, r1));
  const r3 = xaBeX64JitStreamIrs(topN, jc, nth(1n, r2), nth(2n, r2), nth(3n, r2), nth(0n, r2));
  const venRev = nth(3n, r3);
  const sst4 = ((venRev === null) ? nth(0n, r3) : xaStreamAddIr(reverse(venRev), jitvbase, nth(0n, r3)));
  return xaStreamFinishJit(sst4, xaBeX64JitRewriteData(udataN, localLbls, extTbl, null), jitvbase);
}

/**
 * Synthesize the JIT unit's `xa_init_program`: frame-sized gs:[504] stack check, sandbox fuel tick, counted frame,
 * symbol/bigint/quote init, then a call to the post-init top-level function (no standalone const freeze or
 * sandbox-worker skip: those belong to the host binary); returns (cmod . peepholed-ir).
 */
function xaBeX64JitInitProgramIr(cmod, topFn, fnLblMap) {
  const initregs = [3n, 14n, 15n];
  const ctx0 = makeXaFnctx("", "", null, null, 0n, 0n, null, null, null, null, null, initregs, 0n, null);
  const qmod0 = xaBeX64CmodResetCode(cmod);
  const rq = xaInitQuotesLoop(reverse(xaCmodXcmquos(qmod0)), ctx0, qmod0);
  const qmod1 = tail(rq);
  const quocode = reverse(xaCmodXcmcode(qmod1));
  const smod2 = xaBeX64CmodResetHot(qmod1);
  const objpfx = xaCmodXcmobjpfx(smod2);
  const nslots0 = al_wrap((3n + xaFnctxXfcmaxslot(head(rq))));
  const nslots = (((nslots0 & 1n) === 0n) ? al_wrap((nslots0 + 1n)) : nslots0);
  const sbP = xaCmodSandboxP(smod2);
  const _sbFchk = (
    (al_truthy(sbP) && (nslots > 4096n))
      ? (() => { throw new Error("Sandbox frame size limit exceeded"); })()
      : true
  );
  const b0 = xaAsm(
    null,
    label("xa_init_program"),
    movRgs(11n, 504n),
    addRi(11n, al_wrap((8n * al_wrap((((nslots > 4096n) ? 4096n : nslots) + 4n))))),
    cmpRr(4n, 11n),
    jcc("be", "rt_sb_stack_err")
  );
  const b1 = (
    al_truthy(sbP)
      ? xaAsm(b0, movRgs(11n, 328n), subRi(11n, 1n), movGsr(328n, 11n), jcc("l", "rt_sandbox_fuel_err"))
      : b0
  );
  const b2 = xaRtProWith(nslots, 0n, b1);
  const b3 = xaInitSymsBuf(reverse(xaCmodXcmsymord(smod2)), objpfx, b2);
  const b4 = xaInitBigsBuf(reverse(xaCmodXcmbigord(smod2)), objpfx, b3);
  const b5 = xaRevPrepend(quocode, b4);
  const b6 = ((xaCmodXcmtops(smod2) === null) ? b5 : xaAsm(b5, call(xaBeX64FnLbl(topFn, fnLblMap))));
  const b7 = xaRtEpiOnto(b6);
  return cons(smod2, xaPeepholeForMod(reverse(b7), smod2));
}

/**
 * Compile AIR-L functions to peepholed x86-64 IR lists (`o2-peep-p`: the AOT O2 peephole used for non-sandbox
 * user code, else the module peephole), threading cmod intern tables; returns (irs . cmod).
 */
function xaBeX64JitCompileIrs(funcs, fnLblMap, dataMap, cmod, fastRaP, checkP, o2PeepP, target, acc) {
  if ((funcs === null)) {
    return cons(reverse(acc), cmod);
  } else {
    const res = xaBeX64CompileFnWithTgt(head(funcs), fnLblMap, dataMap, cmod, fastRaP, checkP, target);
    if (al_truthy(xaAirErrP(res))) {
      throw new Error(tail(res));
    } else {
      const payload = tail(res);
      const cmod1 = xaBeX64CmodResetHot(nth(1n, payload));
      const ir = nth(0n, payload);
      const opt = (al_truthy(o2PeepP) ? xaPeepholeO2(ir) : xaPeepholeForMod(ir, cmod1));
      return xaBeX64JitCompileIrs(tail(funcs), fnLblMap, dataMap, cmod1, fastRaP, checkP, o2PeepP, target, cons(opt, acc));
    }
  }
}

/**
 * Lower a prepared cmod through AIR (full H/L optimization, or verify-only with fast RA and post-RA checks for
 * sandboxes) to x86-64 and link a W^X JIT package; the top-level function and its lifted lambdas are split past
 * `xa_init_program` exactly like the AOT layout so top-level quotes and backtraces behave identically.
 */
function xaBeX64CompileJitFromCmod(cmod0, symalist, jitvbase) {
  const topFn = xaAirPickTopFn(xaCmodXcmfuns(cmod0), 0n);
  const fnLblMap0 = xaAirBuildFnLblMap(cmod0, topFn);
  const lr = xaAirLLowerModCmodOpts(cmod0, topFn, ["jit", true, null]);
  const hmod = (al_truthy(xaAirErrP(lr)) ? (() => { throw new Error(tail(lr)); })() : tail(lr));
  const hfuncs0 = xaAirModFuncs(hmod);
  const fnLblMap = xaAirRegLiftedLamsLoop(hfuncs0, fnLblMap0, 0n);
  const cmod0b = xaAirEmitLamClos(hfuncs0, fnLblMap, topFn, cmod0);
  const dataMap = xaAirBuildDataMapLoop(xaAirModData(hmod), new Map());
  const sb = al_bool((!(xaCmodSandboxP(cmod0b) === null)));
  const lmod = (al_truthy(sb) ? xaAirOptVerifyHmod(true, hmod) : xaAirOptCompileHmod(null, hmod));
  const target = xaAirRaTargetX64();
  const fSp = xaAirSplitTopFn(xaAirModFuncs(lmod), topFn, xaCmodXcmfuns(cmod0b), null, null);
  const upr = xaBeX64JitCompileIrs(head(fSp), fnLblMap, dataMap, cmod0b, sb, sb, al_bool((!al_truthy(sb))), target, null);
  const tpr = xaBeX64JitCompileIrs(tail(fSp), fnLblMap, dataMap, tail(upr), sb, sb, null, target, null);
  const ipr = xaBeX64JitInitProgramIr(tail(tpr), topFn, fnLblMap);
  return xaBeX64EmitJit(head(upr), tail(ipr), head(tpr), xaBuildUserData(head(ipr)), symalist, jitvbase);
}

/**
 * Compile raw Alien forms (user macros, std prelude, scan, shake, fixparam and type inference) into an x86-64
 * AIR W^X JIT package linked against the host runtime symbols in `symalist`.
 */
/** @caps (!jit !io !try) */
function xaBeX64CompileJit(forms, symalist, jitvbase) {
  const uforms = xaExpandUserMacros(forms);
  const mforms = xaPrepFormsWith(uforms, xaFormsUseStdP([uforms]));
  const noTc = xaCliNoTypecheckP();
  const mod0a = xaCmodNew();
  const mod0 = (al_truthy(noTc) ? xaCmodSetO2(mod0a, [null, null, null, xaCflagsWithNoTc(null, true)]) : mod0a);
  const mod1 = xaScanTopLoopPre(mforms, mod0);
  const mod1s = xaShakeMod(xaCheckUniqueMod(xaCheckFnCapsMod(xaCheckJitExportUniq(mod1), null)), null);
  const mod1f = xaInferFixparams(mod1s);
  const mod1ty = xaInferTypesMod(mod1f);
  return xaBeX64CompileJitFromCmod(mod1ty, symalist, jitvbase);
}

/**
 * Hardened sandbox front end (AST shape/cost budget, purity, no defmacro, no std redefinition, static caps) that
 * compiles untrusted forms into a fuel-ticked x86-64 AIR W^X JIT package.
 */
/** @caps !io */
function xaBeX64CompileJitSandbox(forms0, symalist, jitvbase, caps) {
  const forms = xaNormVecLits(forms0);
  const _dchk = xaSbxCheckDepth(forms);
  const _chk = xaCheckNoInternalOps(forms);
  const _pchk = xaCheckPureSyntax(forms);
  const _sbok = xaSbValidateAst(forms);
  const _nchk = xaModChkNestedModimp(forms);
  const mforms = (al_truthy(xaModHasFormsP(forms)) ? xaExpandModules(forms) : forms);
  const _nomac = (
    al_truthy(xaUmacHasDefmacroP(mforms))
      ? (() => { throw new Error("defmacro is not supported inside xa-jit-sandbox; pre-expand macros first"); })()
      : true
  );
  const expanded = xaExpandMacrosLim(mforms, 20000n);
  const _dchk2 = xaSbxCheckDepth(expanded);
  const _nstd = xaSbCheckNoStdRedef(expanded);
  const pforms = xaAppendFast(xaPrepStdForms(expanded), expanded);
  const cspec = xaSandboxCapsSpec(caps);
  const cf = xaCflagsWithNoTc([null, cspec, true], xaCliNoTypecheckDirectP());
  const mod0a = xaCmodNew();
  const mod0 = xaBeX64CmodSetPureO2(mod0a, [null, null, null, cf]);
  const mod1 = xaScanTopLoop(pforms, mod0);
  const mod1u = xaCheckUniqueMod(xaCheckFnCapsMod(xaCheckJitExportUniq(mod1), true));
  const mod1s = xaShakeMod(mod1u, null);
  const mod1c = xaCheckCapsMod(xaCheckFnCapsMod(mod1s, true));
  const mod1f = xaInferFixparams(mod1c);
  const mod1ty = xaInferTypesMod(mod1f);
  return xaBeX64CompileJitFromCmod(mod1ty, symalist, jitvbase);
}

/** Re-run the post-emission IR checker across every compiled function in a selftest module. */
function xaBeX64CheckAllFnsIr(fnIrs, fns) {
  if ((fnIrs === null)) {
    return true;
  } else {
    const f = head(fns);
    const counted = ((!(xaAirFnAttrs(f) === null)) ? null : null);
    const noguardP = xaAirVHasAttrP(xaAirFnAttrs(f), "noguard");
    const ir = head(fnIrs);
    const hasPushI = xaBeX64IrHasPushiP(ir);
    const c = xaBeX64CheckIrOpts(ir, hasPushI, 0n, noguardP);
    if (al_truthy(head(c))) {
      return xaBeX64CheckAllFnsIr(tail(fnIrs), tail(fns));
    } else {
      return null;
    }
  }
}

/** Selftest helper: check whether an IR list emits a counted-frame `push imm` (opcode 20). */
function xaBeX64IrHasPushiP(ir) {
  if ((ir === null)) {
    return null;
  } else if ((pairp(head(ir)) && (head(head(ir)) === 20n))) {
    return true;
  } else {
    return xaBeX64IrHasPushiP(tail(ir));
  }
}

/** Selftest helper: check whether an IR list contains any instruction with the given opcode number. */
function xaBeX64IrHasOpP(ir, op) {
  if ((ir === null)) {
    return null;
  } else if ((pairp(head(ir)) && (head(head(ir)) === op))) {
    return true;
  } else {
    return xaBeX64IrHasOpP(tail(ir), op);
  }
}

/** Selftest helper: check whether an IR list contains an instruction matching an exact tuple. */
function xaBeX64IrHasExactOpP(ir, pat) {
  if ((ir === null)) {
    return null;
  } else if (al_equal(head(ir), pat)) {
    return true;
  } else {
    return xaBeX64IrHasExactOpP(tail(ir), pat);
  }
}

/** Selftest helper: return the 0-based index of the first IR instruction matching `pat`, or -1 if absent. */
function xaBeX64IrIndexExact(ir, pat, idx) {
  if ((ir === null)) {
    return -1n;
  } else if (al_equal(head(ir), pat)) {
    return idx;
  } else {
    return xaBeX64IrIndexExact(tail(ir), pat, al_wrap((idx + 1n)));
  }
}

/** Selftest helper: verify that an IR list copies closure-self out of entry register r10 (id 10). */
function xaBeX64IrHasR10CopyP(ir) {
  if ((ir === null)) {
    return null;
  } else if ((pairp(head(ir)) &&
    al_truthy((() => {
      const ins = head(ir);
      return (
        (al_bool((head(ins) === 1n)) && al_bool((nth(2n, ins) === 10n))) ||
        (al_bool((head(ins) === 3n)) && al_bool((nth(3n, ins) === 10n)))
      );
    })()))) {
    return true;
  } else {
    return xaBeX64IrHasR10CopyP(tail(ir));
  }
}

/** Selftest helper: check whether an IR list references a given RIP-relative symbol label. */
function xaBeX64IrHasLblRefP(ir, lbl) {
  if ((ir === null)) {
    return null;
  } else if ((pairp(head(ir)) &&
    al_truthy((() => {
      const ins = head(ir);
      return (
        ((al_bool((head(ins) === 16n)) || al_bool((head(ins) === 15n))) && al_equal(nth(2n, ins), lbl)) ||
        (al_bool((head(ins) === 17n)) && al_equal(nth(1n, ins), lbl))
      );
    })()))) {
    return true;
  } else {
    return xaBeX64IrHasLblRefP(tail(ir), lbl);
  }
}

/** Selftest helper: check whether an IR list defines a given assembly label (opcode 0). */
function xaBeX64IrHasLblDefP(ir, lbl) {
  if ((ir === null)) {
    return null;
  } else if ((pairp(head(ir)) && (head(head(ir)) === 0n) && al_equal(nth(1n, head(ir)), lbl))) {
    return true;
  } else {
    return xaBeX64IrHasLblDefP(tail(ir), lbl);
  }
}

/**
 * Selftest helper: check whether an IR list moves from or into a specific GPR id (e.g. hp=r12, hl=r13).
 * Selftest helper: check whether an IR list references a specific GPR id in a mov/load/store/lea/alu op.
 */
function xaBeX64IrHasMovRegP(ir, reg) {
  if ((ir === null)) {
    return null;
  } else if ((pairp(head(ir)) &&
    al_truthy((() => {
      const ins = head(ir);
      const op = head(ins);
      return (
        (al_bool((op === 1n)) && (al_bool((nth(1n, ins) === reg)) || al_bool((nth(2n, ins) === reg)))) ||
        (
          (al_bool((op === 2n)) && (al_bool((nth(1n, ins) === reg)) || al_bool((nth(2n, ins) === reg)))) ||
          (
            (al_bool((op === 3n)) && al_bool((nth(3n, ins) === reg))) ||
            (
              (al_bool((op === 14n)) && al_bool((nth(2n, ins) === reg))) ||
              (
                (al_bool((op === 148n)) && (al_bool((nth(2n, ins) === reg)) || al_bool((nth(3n, ins) === reg)))) ||
                (
                  (al_bool((op === 23n)) || al_bool((op === 24n))) &&
                  (al_bool((nth(1n, ins) === reg)) || al_bool((nth(2n, ins) === reg)))
                )
              )
            )
          )
        )
      );
    })()))) {
    return true;
  } else {
    return xaBeX64IrHasMovRegP(tail(ir), reg);
  }
}

/** Selftest helper: check whether an IR list reads a specific GPR id as a move/store source. */
function xaBeX64IrHasSrcRegP(ir, reg) {
  if ((ir === null)) {
    return null;
  } else if ((pairp(head(ir)) &&
    al_truthy((() => {
      const ins = head(ir);
      const op = head(ins);
      return (
        (al_bool((op === 1n)) && al_bool((nth(2n, ins) === reg))) ||
        (al_bool((op === 3n)) && al_bool((nth(3n, ins) === reg)))
      );
    })()))) {
    return true;
  } else {
    return xaBeX64IrHasSrcRegP(tail(ir), reg);
  }
}

/** Selftest helper: count occurrences of a specific numeric opcode in an IR list. */
function xaBeX64IrCountOp(ir, op, acc) {
  if ((ir === null)) {
    return acc;
  } else if ((pairp(head(ir)) && (head(head(ir)) === op))) {
    return xaBeX64IrCountOp(tail(ir), op, al_wrap((acc + 1n)));
  } else {
    return xaBeX64IrCountOp(tail(ir), op, acc);
  }
}

/** Verify tailcall frame-retention and safepoint invariants across fixture functions for x64 or a64. */
function xaBeX64TailFrameTestLoop(fns, target, a64P, fastP) {
  if ((fns === null)) {
    return true;
  } else {
    const f = head(fns);
    const name = xaAirFnName(f);
    const retains = (
      al_equal(name, "closure_zero") ||
      (al_equal(name, "variadic_zero") || al_equal(name, "variadic_one"))
    );
    const counted = (al_truthy(retains) ? retains : al_equal(name, "normal_call"));
    const pr = (al_truthy(a64P) ? xaBeA64BuildMir(f, target) : xaBeX64BuildMir(f, target));
    const mfn = nth(0n, pr);
    const minsts = xaAirRaMblkMinsts(al_vec_ref(xaAirRaMfnBlks(mfn), 0n));
    const flags = xaAirRaMinstFlags(al_vec_ref(minsts, al_wrap((al_len(minsts) - 1n))));
    const ra = (al_truthy(fastP) ? xaAirRaAllocateFast(mfn, target) : xaAirRaAllocate(mfn, target));
    const fr = (
      al_truthy(a64P)
        ? xaBeA64BuildFrame(f, mfn, ra, nth(2n, pr))
        : xaBeX64BuildFrame(f, mfn, ra, nth(2n, pr))
    );
    const frCounted = (al_truthy(a64P) ? xaBeA64FrCountedP(fr) : xaBeX64FrCountedP(fr));
    const stage = (al_truthy(a64P) ? xaBeA64FrMaxStage(fr) : xaBeX64FrMaxStage(fr));
    const rawRoots = (al_truthy(a64P) ? xaBeA64FrSavedRawOffs(fr) : xaBeX64FrSavedRawOffs(fr));
    if ((al_equal(al_bool((!(xaAirRaMfnHasSafepoint(mfn) === null))), counted) &&
      al_equal(al_bool((!(xaAirRaResCountedP(ra) === null))), counted) &&
      al_equal(al_bool((!(frCounted === null))), counted) &&
      al_truthy((al_truthy(retains) ? al_bool(((flags & 3n) === 3n)) : al_bool(((flags & 1n) === 0n)))) &&
      (stage === (al_equal(name, "variadic_one") ? 1n : 0n)) &&
      ((!al_truthy(counted)) || (rawRoots === null)) &&
      al_truthy(head(xaAirRaCheckResult(mfn, target, ra))))) {
      return xaBeX64TailFrameTestLoop(tail(fns), target, a64P, fastP);
    } else {
      throw new Error(("tail frame layout mismatch in " + xaAirRaTgtName(target) + " " + name));
    }
  }
}

/** Selftest helper: dense switch arm text `(k (blk))` for keys lo..hi-1. */
function xaBeX64JtblArmsText(k, hi, blk, acc) {
  if ((k >= hi)) {
    return stringJoin(reverse(acc), " ");
  } else {
    return xaBeX64JtblArmsText(al_wrap((k + 1n)), hi, blk, cons(("(" + (String(k) + (" (" + (blk + "))")))), acc));
  }
}

/** Selftest helper: true when an IR list compares some register against immediate `imm` (op 10). */
function xaBeX64IrHasCmpImmP(ir, imm) {
  if ((ir === null)) {
    return null;
  } else if ((pairp(head(ir)) && (head(head(ir)) === 10n) && al_equal(nth(2n, head(ir)), imm))) {
    return true;
  } else {
    return xaBeX64IrHasCmpImmP(tail(ir), imm);
  }
}

/**
 * Edge-copy adjacency regression: a block param holding its source's register from their shared boundary must not be
 * evicted by another interval starting there (it would touch that source in the same register). Compiles the
 * triggering program through the checked AIR dump pipeline (post-RA checker on), which raises on an overlap.
 */
/** @caps (!jit !io !try) */
function xaBeX64AdjEvictSelftest() {
  const src = "(def opaque (x n) (if (<= n 0) x (opaque x (- n 1))))\n              (def trigger (c a b)\n                (mv-let (p1 p2)\n                  (if c\n                    (let* ((x1 (opaque a 0)) (y1 (opaque b 0))) (values x1 y1))\n                    (let* ((x2 (opaque a 0)) (y2 (opaque b 0))) (values x2 y2)))\n                  (opaque p2 1) (opaque p2 2) (opaque p2 3) (opaque p2 4) (opaque p2 5)\n                  (opaque a 1) (opaque a 2) (opaque a 3) (opaque a 4) (opaque a 5)\n                  (opaque b 1) (opaque b 2) (opaque b 3) (opaque b 4) (opaque b 5)\n                  (opaque a 6) (opaque b 6)\n                  (if (null p1) 1 2)))\n              (print (list (trigger t 10 20) (trigger nil 30 40)))";
  return stringp(xaDumpAirMirSexpCore(xaStdParseLisp(src), null, null));
}

/**
 * Jump-table bounds regression: a masked switch index elides its bounds check only when the mask also clears the
 * result type's sign bit (an i8 `l.and` with mask 128 is sign-extended negative and must keep `cmp idx, span`); an
 * i64 index masked below the span drops it. Raises on failure.
 */
function xaBeX64JtblMaskSelftest() {
  const src = stringJoin(
    [
      "(air-module jtbl_mask (func sw_i8 ((a i8)) -> (i64) (block entry ((a i8))",
      "(= (x i8) (l.and a (i 128))) (switch x",
      xaBeX64JtblArmsText(0n, 64n, "b0", null),
      "(128 (b1)) (default (bd)))) (block b0 () (ret (i 10))) (block b1 () (ret (i 128)))",
      "(block bd () (ret (i 42)))) (func sw_i64 ((a i64)) -> (i64) (block entry ((a i64))",
      "(= (x i64) (l.and a (i 7))) (switch x",
      xaBeX64JtblArmsText(0n, 8n, "b0", null),
      "(default (bd)))) (block b0 () (ret (i 1))) (block bd () (ret (i 2)))))"
    ],
    " "
  );
  const pr = xaAirParseStr(src);
  const res = (
    al_truthy(head(pr))
      ? xaBeX64CompileMod(tail(pr), new Map(), xaCmodNew(), null)
      : xaAirErr("jtbl fixture parse")
  );
  const irs = (al_truthy(xaAirErrP(res)) ? null : nth(0n, tail(res)));
  if ((pairp(irs) &&
    pairp(tail(irs)) &&
    al_truthy(xaBeX64IrHasOpP(head(irs), 60n)) &&
    al_truthy(xaBeX64IrHasCmpImmP(head(irs), 129n)) &&
    al_truthy(xaBeX64IrHasOpP(nth(1n, irs), 60n)) &&
    (!(al_truthy(xaBeX64IrHasCmpImmP(nth(1n, irs), 8n)))))) {
    return true;
  } else {
    throw new Error("x64 selftest: jump-table mask bounds check regression");
  }
}

/** Run tailcall frame-layout regression checks under both full and fast RA on x64 or a64. */
function xaBeX64TailFrameSelftest(a64P) {
  const src = "(air-module tail_frame\n             (func closure_zero ((c val)) -> (val)\n               (block entry ((c val)) (tailcall.clo c)))\n             (func variadic_zero () -> (val)\n               (block entry () (tailcall.rt (sym rt_b_vec))))\n             (func variadic_one ((v val)) -> (val)\n               (block entry ((v val)) (tailcall.rt (sym rt_b_vec) v)))\n             (func normal_call () -> (val)\n               (block entry ()\n                 (= (v val) (call.rt (sym rt_b_vec)))\n                 (ret v)))\n             (func fixed_jump ((v val)) -> (val)\n               (block entry ((v val)) (tailcall.rt (sym rt_b_car) v)))\n             (func user_jump () -> (val)\n               (block entry () (tailcall variadic_zero))))";
  const parsed = xaAirParseStr(src);
  const fns = (
    al_truthy(head(parsed))
      ? xaAirModFuncs(tail(parsed))
      : (() => { throw new Error(("tail frame fixture: " + tail(parsed))); })()
  );
  const target = (al_truthy(a64P) ? xaAirRaTargetA64() : xaAirRaTargetX64());
  return (
    al_truthy(xaBeX64TailFrameTestLoop(fns, target, a64P, null))
      ? xaBeX64TailFrameTestLoop(fns, target, a64P, true)
      : null
  );
}

/** Selftest helper: collect the `jl` targets of every contiguous sandbox fuel tick (gs:[328] load, `sub 1`, store, `jl`). */
function xaBeX64IrFuelTickTgts(ir, acc) {
  if ((ir === null)) {
    return reverse(acc);
  } else if ((al_equal(head(ir), [70n, 11n, 328n]) &&
    al_equal(nth(1n, ir), [12n, 11n, 1n]) &&
    al_equal(nth(2n, ir), [71n, 328n, 11n]) &&
    pairp(nth(3n, ir)) &&
    (head(nth(3n, ir)) === 5n) &&
    al_equal(nth(1n, nth(3n, ir)), "l"))) {
    return xaBeX64IrFuelTickTgts(tail(ir), cons(nth(2n, nth(3n, ir)), acc));
  } else {
    return xaBeX64IrFuelTickTgts(tail(ir), acc);
  }
}

/** Selftest helper: true iff `ir` defines label `lbl` immediately followed by `call rt_sandbox_fuel_err; pause`. */
function xaBeX64IrHasFuelStubP(ir, lbl) {
  if ((ir === null)) {
    return null;
  } else if ((al_equal(head(ir), [0n, lbl]) &&
    al_equal(nth(1n, ir), [9n, "rt_sandbox_fuel_err"]) &&
    al_equal(nth(2n, ir), [75n]))) {
    return true;
  } else {
    return xaBeX64IrHasFuelStubP(tail(ir), lbl);
  }
}

/**
 * Selftest helper: every loop-header tick target is a direct `rt_sandbox_fuel_err` (`cold-p` nil) or a local label
 * whose cold stub CALLs it (`cold-p` t).
 */
function xaBeX64FuelLoopTgtsOkP(ir, tgts, coldP) {
  if ((tgts === null)) {
    return true;
  } else if (al_truthy((
    al_truthy(coldP)
      ? (numberp(head(tgts)) ? xaBeX64IrHasFuelStubP(ir, head(tgts)) : null)
      : al_equal(head(tgts), "rt_sandbox_fuel_err")
  ))) {
    return xaBeX64FuelLoopTgtsOkP(ir, tail(tgts), coldP);
  } else {
    return null;
  }
}

/**
 * Selftest helper: true iff `ir` carries exactly one direct prologue fuel tick followed by `n-loop` loop-header ticks
 * of the expected kind (direct `jl` when frameless, cold CALL stub when framed).
 */
function xaBeX64FuelTicksOkP(ir, nLoop, coldP) {
  const tgts = xaBeX64IrFuelTickTgts(ir, null);
  return (
    (xaListLen(tgts) === al_wrap((1n + nLoop)))
      ? (
        al_equal(head(tgts), "rt_sandbox_fuel_err")
          ? xaBeX64FuelLoopTgtsOkP(ir, tail(tgts), coldP)
          : null
      )
      : null
  );
}

/** Selftest helper: true iff `ir` references the sandbox fuel trap anywhere (it must not in non-sandbox code). */
function xaBeX64IrRefsFuelP(ir) {
  return al_or(
    xaBeX64IrHasExactOpP(ir, [5n, "l", "rt_sandbox_fuel_err"]),
    () => al_or(
      xaBeX64IrHasExactOpP(ir, [9n, "rt_sandbox_fuel_err"]),
      () => al_bool((!(xaBeX64IrFuelTickTgts(ir, null) === null)))
    )
  );
}

/**
 * Selftest for the M6 x86-64 AIR JIT: sandbox prologue/loop-header fuel ticks (direct `jl` in frameless bodies,
 * cold CALL stub in framed ones) that survive both peepholes and stay out of non-sandbox code, plus near/far
 * external-reference rewriting, data relocation, and shadow-safe seeding. Returns t or a diagnostic list.
 */
function xaBeX64JitSelftest(cmod0) {
  const pr = xaAirParseStr("(air-module jit_sb_x64\n                  (func jsb_framed ((n i64) (f f64)) -> (i64)\n                    (attrs (effects read write alloc move hp trap div) (caps))\n                    (block entry ((n i64) (f f64))\n                      (jump (lh n)))\n                    (block lh ((k i64)) (attrs loop-header)\n                      (= (s val) (call.rt (sym rt_f64_to_str_raw) f))\n                      (= (k1 i64) (l.sub k (i 1)))\n                      (= (done b1) (l.eq k1 (i 0)))\n                      (br done (ex k1) (lh k1)))\n                    (block ex ((res i64))\n                      (ret res)))\n                  (func jsb_leaf ((x i64)) -> (i64)\n                    (attrs (effects div) (caps))\n                    (block entry ((x i64))\n                      (jump (lh2 x)))\n                    (block lh2 ((k i64)) (attrs loop-header)\n                      (= (k1 i64) (l.sub k (i 1)))\n                      (= (done b1) (l.eq k1 (i 0)))\n                      (br done (ex2 k1) (lh2 k1)))\n                    (block ex2 ((res i64))\n                      (ret res))))");
  const amod = (al_truthy(head(pr)) ? tail(pr) : null);
  const sbCmod = xaBeX64CmodSetPureO2(cmod0, [null, null, null, [null, null, true]]);
  const faRes = ((amod === null) ? xaAirErr("jit parse") : xaBeX64CompileMod(amod, new Map(), sbCmod, true));
  const fuRes = ((amod === null) ? xaAirErr("jit parse") : xaBeX64CompileMod(amod, new Map(), sbCmod, null));
  const plRes = ((amod === null) ? xaAirErr("jit parse") : xaBeX64CompileMod(amod, new Map(), cmod0, null));
  const faIrs = (al_truthy(xaAirErrP(faRes)) ? null : nth(0n, tail(faRes)));
  const fuIrs = (al_truthy(xaAirErrP(fuRes)) ? null : nth(0n, tail(fuRes)));
  const plIrs = (al_truthy(xaAirErrP(plRes)) ? null : nth(0n, tail(plRes)));
  const frIr = nth(0n, faIrs);
  const lfIr = nth(1n, fuIrs);
  const fuelOk = (
    (!al_truthy(xaAirErrP(faRes)))
      ? (
        (!al_truthy(xaAirErrP(fuRes)))
          ? (
            (!al_truthy(xaAirErrP(plRes)))
              ? (
                al_truthy(xaBeX64IrHasExactOpP(frIr, [18n, 5n]))
                  ? (
                    al_truthy(xaBeX64FuelTicksOkP(frIr, 1n, true))
                      ? (
                        al_truthy(xaBeX64FuelTicksOkP(xaPeepholeForMod(frIr, sbCmod), 1n, true))
                          ? (
                            al_truthy(xaBeX64FuelTicksOkP(xaPeepholeO2(frIr), 1n, true))
                              ? (
                                (!(al_truthy(xaBeX64IrHasExactOpP(lfIr, [18n, 5n]))))
                                  ? (
                                    al_truthy(xaBeX64FuelTicksOkP(lfIr, 1n, null))
                                      ? (
                                        al_truthy(xaBeX64FuelTicksOkP(xaPeepholeForMod(lfIr, sbCmod), 1n, null))
                                          ? (
                                            al_truthy(xaBeX64FuelTicksOkP(xaPeepholeO2(lfIr), 1n, null))
                                              ? (
                                                al_bool((!(al_truthy(xaBeX64IrHasExactOpP(lfIr, [9n, "rt_sandbox_fuel_err"]))))) &&
                                                (
                                                  al_bool((!(al_truthy(xaBeX64IrRefsFuelP(nth(0n, plIrs)))))) &&
                                                  al_bool((!(al_truthy(xaBeX64IrRefsFuelP(nth(1n, plIrs))))))
                                                )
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
          )
          : null
      )
      : null
  );
  const ext = xaBeX64JitExtTbl([cons("rt_alloc", 4200000n), cons("rt_val_t", 4204096n), cons("rt_clo_x", 4208192n)], new Map());
  const lcl = mapPut(new Map(), "xfn_f", true);
  const src = [
    [0n, "xfn_f"],
    [9n, "rt_alloc"],
    [6n, "e", "rt_alloc"],
    [8n, "rt_alloc"],
    [16n, 0n, "rt_val_t"],
    [15n, 1n, "rt_clo_x"],
    [17n, "rt_val_t", 2n],
    [9n, "xfn_f"],
    [21n]
  ];
  const far = xaBeX64JitRwLoop(src, [lcl, ext, 139637976727552n], 0n, new Map(), null, null);
  const near = xaBeX64JitRwLoop(src, [lcl, ext, 134217728n], 0n, new Map(), null, null);
  const rwOk = (
    al_equal(nth(0n, far), [
      [0n, "xfn_f"],
      [9n, ".Ljit_ven_0"],
      [5n, "e", ".Ljit_ven_0"],
      [7n, ".Ljit_ven_0"],
      [4n, 0n, 4204096n],
      [2n, 0n, 0n, 0n],
      [4n, 1n, 4208192n],
      [4n, 11n, 4204096n],
      [3n, 11n, 0n, 2n],
      [9n, "xfn_f"],
      [21n]
    ])
      ? (
        (nth(1n, far) === 1n)
          ? (
            al_equal(reverse(nth(3n, far)), [[0n, ".Ljit_ven_0"], [46n, 796855659068007935n], [46n, 4200000n]])
              ? (
                al_equal(nth(0n, near), [
                  [0n, "xfn_f"],
                  [9n, "rt_alloc"],
                  [5n, "e", "rt_alloc"],
                  [7n, "rt_alloc"],
                  [16n, 0n, "rt_val_t"],
                  [15n, 1n, "rt_clo_x"],
                  [17n, "rt_val_t", 2n],
                  [9n, "xfn_f"],
                  [21n]
                ])
                  ? (
                    (nth(3n, near) === null)
                      ? (
                        al_equal(xaBeX64JitRewriteData([[47n, "rt_clo_x"], [47n, "xfn_f"], [46n, 5n]], lcl, ext, null), [[46n, 4208192n], [47n, "xfn_f"], [46n, 5n]])
                          ? (
                            al_truthy((() => {
                              const seed = xaBeX64JitSeedTbl([cons("xfn_f", 1n), cons("rt_alloc", 4200000n)], lcl, null);
                              return (al_equal(seed.get("rt_alloc"), 4200000n) && al_bool((!seed.has("xfn_f"))));
                            })())
                              ? (
                                al_truthy((() => {
                                  const cv = xaBeX64JitRwLoop([[9n, "rt_alloc"], [9n, ".Ljit_ven_0"]], [mapPut(lcl, ".Ljit_ven_0", true), ext, 139637976727552n], 0n, new Map(), null, null);
                                  return (
                                    al_equal(nth(0n, cv), [[9n, ".Ljit_ven_1"], [9n, ".Ljit_ven_0"]]) &&
                                    (
                                      al_bool((nth(1n, cv) === 2n)) &&
                                      al_equal(reverse(nth(3n, cv)), [[0n, ".Ljit_ven_1"], [46n, 796855659068007935n], [46n, 4200000n]])
                                    )
                                  );
                                })())
                                  ? (
                                    al_truthy(xaBeX64JitRel32SafeP((134217728n + 2147483647n), 134217728n))
                                      ? (
                                        (!(al_truthy(xaBeX64JitRel32SafeP((134217728n + 2147483648n), 134217728n))))
                                          ? (
                                            al_truthy(xaBeX64JitRel32SafeP(((134217728n + 33619968n) - 2147483648n), 134217728n))
                                              ? al_bool((!(al_truthy(xaBeX64JitRel32SafeP(((134217728n + 33619968n) - 2147483649n), 134217728n)))))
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
      )
      : null
  );
  if ((al_truthy(fuelOk) && al_truthy(rwOk))) {
    return true;
  } else {
    return [
      sym("fuel"),
      fuelOk,
      sym("errs"),
      [
        (al_truthy(xaAirErrP(faRes)) ? tail(faRes) : true),
        (al_truthy(xaAirErrP(fuRes)) ? tail(fuRes) : true),
        (al_truthy(xaAirErrP(plRes)) ? tail(plRes) : true)
      ],
      sym("framed"),
      xaBeX64IrFuelTickTgts(frIr, null),
      sym("leaf"),
      [xaBeX64IrHasExactOpP(lfIr, [18n, 5n]), xaBeX64IrFuelTickTgts(lfIr, null)],
      sym("rw"),
      rwOk,
      sym("far"),
      nth(0n, far)
    ];
  }
}

/**
 * Regression checks for the AIR SIMD backend fixes: memory-staged v.or/v.widen/v.extract, vfmadd213 aliasing,
 * the post-emission opcode range, and fail-closed 256-bit function boundaries and operands. Returns t or failures.
 */
function xaBeX64SimdSelftest() {
  const posSrc = "(air-module simd_pos (attrs privileged)\n              (func t_vz ((p ptr)) -> ()\n                (attrs (effects read write) noguard)\n                (block b0 ((p ptr))\n                  (= (z (vec f32 4)) (v.broadcast (type (vec f32 4)) (f 0.0)))\n                  (v.store (type (vec f32 4)) p (i 0) z)\n                  (ret)))\n              (func t_or ((p ptr)) -> ()\n                (attrs (effects read write) noguard)\n                (block b0 ((p ptr))\n                  (= (v0 (vec i8 16)) (v.load (type (vec i8 16)) p (i 0)))\n                  (= (v1 (vec i8 16)) (v.load (type (vec i8 16)) p (i 16)))\n                  (= (v2 (vec i8 16)) (v.load (type (vec i8 16)) p (i 32)))\n                  (= (v3 (vec i8 16)) (v.load (type (vec i8 16)) p (i 48)))\n                  (= (v4 (vec i8 16)) (v.load (type (vec i8 16)) p (i 64)))\n                  (= (v5 (vec i8 16)) (v.load (type (vec i8 16)) p (i 80)))\n                  (= (v6 (vec i8 16)) (v.load (type (vec i8 16)) p (i 96)))\n                  (= (v7 (vec i8 16)) (v.load (type (vec i8 16)) p (i 112)))\n                  (= (v8 (vec i8 16)) (v.load (type (vec i8 16)) p (i 128)))\n                  (= (v9 (vec i8 16)) (v.load (type (vec i8 16)) p (i 144)))\n                  (= (v10 (vec i8 16)) (v.load (type (vec i8 16)) p (i 160)))\n                  (= (v11 (vec i8 16)) (v.load (type (vec i8 16)) p (i 176)))\n                  (= (v12 (vec i8 16)) (v.load (type (vec i8 16)) p (i 192)))\n                  (= (v13 (vec i8 16)) (v.load (type (vec i8 16)) p (i 208)))\n                  (= (v14 (vec i8 16)) (v.load (type (vec i8 16)) p (i 224)))\n                  (= (v15 (vec i8 16)) (v.load (type (vec i8 16)) p (i 240)))\n                  (= (v16 (vec i8 16)) (v.load (type (vec i8 16)) p (i 256)))\n                  (= (v17 (vec i8 16)) (v.load (type (vec i8 16)) p (i 272)))\n                  (= (o1 (vec i8 16)) (v.or v17 v16))\n                  (= (o2 (vec i8 16)) (v.or o1 v15))\n                  (= (o3 (vec i8 16)) (v.or o2 v14))\n                  (= (o4 (vec i8 16)) (v.or o3 v13))\n                  (= (o5 (vec i8 16)) (v.or o4 v12))\n                  (= (o6 (vec i8 16)) (v.or o5 v11))\n                  (= (o7 (vec i8 16)) (v.or o6 v10))\n                  (= (o8 (vec i8 16)) (v.or o7 v9))\n                  (= (o9 (vec i8 16)) (v.or o8 v8))\n                  (= (o10 (vec i8 16)) (v.or o9 v7))\n                  (= (o11 (vec i8 16)) (v.or o10 v6))\n                  (= (o12 (vec i8 16)) (v.or o11 v5))\n                  (= (o13 (vec i8 16)) (v.or o12 v4))\n                  (= (o14 (vec i8 16)) (v.or o13 v3))\n                  (= (o15 (vec i8 16)) (v.or o14 v2))\n                  (= (o16 (vec i8 16)) (v.or o15 v1))\n                  (= (o17 (vec i8 16)) (v.or o16 v0))\n                  (v.store (type (vec i8 16)) p (i 0) o17)\n                  (ret)))\n              (func t_we ((p ptr)) -> (i64)\n                (attrs (effects read write) noguard)\n                (block b0 ((p ptr))\n                  (= (a (vec f32 4)) (v.load (type (vec f32 4)) p (i 0)))\n                  (= (w (vec f64 2)) (v.widen (type (vec f64 2)) a))\n                  (v.store (type (vec f64 2)) p (i 16) w)\n                  (= (b (vec i32 4)) (v.load (type (vec i32 4)) p (i 32)))\n                  (= (wi (vec i64 2)) (v.widen (type (vec i64 2)) b))\n                  (v.store (type (vec i64 2)) p (i 48) wi)\n                  (= (h (vec f64 2)) (v.extract (type (vec f64 2)) w (i 0)))\n                  (v.store (type (vec f64 2)) p (i 64) h)\n                  (= (e i32) (v.extract (type i32) b (i 2)))\n                  (= (r i64) (l.sext (type i64) e))\n                  (ret r)))\n              (func t_fma ((p ptr)) -> ()\n                (attrs (effects read write sync) noguard)\n                (block b0 ((p ptr))\n                  (= (a (vec f64 4)) (v.load (type (vec f64 4)) p (i 0)))\n                  (= (b (vec f64 4)) (v.load (type (vec f64 4)) p (i 32)))\n                  (= (c (vec f64 4)) (v.load (type (vec f64 4)) p (i 64)))\n                  (= (d (vec f64 4)) (v.fma a b c))\n                  (= (e (vec f64 4)) (v.add d c))\n                  (v.store (type (vec f64 4)) p (i 96) e)\n                  (v.zeroupper)\n                  (ret))))";
  const negSrc = "(air-module simd_neg (attrs privileged)\n              (func t_p256 ((v (vec f64 4))) -> ()\n                (attrs noguard)\n                (block b0 ((v (vec f64 4)))\n                  (ret))))";
  const posPr = xaAirParseStr(posSrc);
  const negPr = xaAirParseStr(negSrc);
  const posRes = (
    al_truthy(head(posPr))
      ? xaBeX64CompileModFullOpts(tail(posPr), new Map(), xaCmodNew(), null, true, true, true)
      : xaAirErr(("parse: " + String(tail(posPr))))
  );
  const negRes = (
    al_truthy(head(negPr))
      ? xaBeX64CompileModFullOpts(tail(negPr), new Map(), xaCmodNew(), null, true, true, true)
      : xaAirErr(("parse: " + String(tail(negPr))))
  );
  const negMsg = (al_truthy(xaAirErrP(negRes)) ? String(tail(negRes)) : "");
  const v4 = [sym("vec"), "f64", 4n];
  const v2 = [sym("vec"), "f64", 2n];
  const vt = mapPut(mapPut(new Map(), "n", ["n", v2]), "w", ["w", v4]);
  const redWide = xaBeX64VWideInstP("v.reduce", [[sym("imm-sym"), "add"], [sym("var"), "w"]], "f64", vt);
  const redNarrow = xaBeX64VWideInstP("v.reduce", [[sym("imm-sym"), "add"], [sym("var"), "n"]], "f64", vt);
  const lgIr = reverse(nth(0n, xaBeX64LoadGpr(cons(sym("mem-ymm"), -64n), 0n, [null, null, xaCmodNew()])));
  const sgIr = reverse(nth(0n, xaBeX64StoreGpr(cons(sym("mem-simd"), -48n), 2n, [null, null, xaCmodNew()])));
  const fails = (() => {
    const __th_1 = null;
    const __th_2 = cons((al_truthy(xaAirErrP(posRes)) ? [sym("pos"), tail(posRes)] : null), __th_1);
    const __th_3 = cons(
      (
        (al_truthy(xaAirErrP(negRes)) &&
          al_truthy(stringFind(negMsg, "crosses a function boundary", 0n)))
          ? null
          : [sym("neg-abi"), negMsg]
      ),
      __th_2
    );
    const __th_4 = cons(
      (
        (al_truthy(redWide) && (!al_truthy(redNarrow)))
          ? null
          : [sym("wide-reduce"), redWide, redNarrow]
      ),
      __th_3
    );
    const __th_5 = cons(
      (
        (al_truthy(xaBeA64VWideTyP(v4)) && (!al_truthy(xaBeA64VWideTyP(v2))))
          ? null
          : [sym("a64-wide")]
      ),
      __th_4
    );
    return cons(
      (
        (al_equal(lgIr, [[2n, 0n, 5n, -64n]]) && al_equal(sgIr, [[3n, 5n, -48n, 2n]]))
          ? null
          : [sym("gpr-slot-moves"), lgIr, sgIr]
      ),
      __th_5
    );
  })();
  const bad = xaBeX64SimdStNonnil(fails, null);
  if ((bad === null)) {
    return true;
  } else {
    return bad;
  }
}

/** Collects the non-nil entries of a failure list. */
function xaBeX64SimdStNonnil(xs, acc) {
  if ((xs === null)) {
    return reverse(acc);
  } else if ((head(xs) === null)) {
    return xaBeX64SimdStNonnil(tail(xs), acc);
  } else {
    return xaBeX64SimdStNonnil(tail(xs), cons(head(xs), acc));
  }
}

/**
 * Regression tests for Round 2 peepholes, Rev-NeonPerf3 fixes (stale copy-m on `add d, d` and `jmp-s` edge
 * recording), `imul->lea-sib`, dead-dst `and->test`, `setcc+cmovcc` collapse, and callee-saved frameless recovery.
 */
function xaBeX64R2Selftest() {
  const fr0 = [
    sym("x64-frame"),
    null,
    null,
    0n,
    0n,
    0n,
    0n,
    null,
    null,
    new Map(),
    -32n,
    -48n,
    -64n,
    -80n,
    96n,
    96n,
    new Map(),
    null,
    new Map(),
    null,
    0n,
    0n,
    new Map(),
    0n,
    0n,
    new Map()
  ];
  const frCs = [
    sym("x64-frame"),
    null,
    null,
    0n,
    0n,
    0n,
    0n,
    null,
    [cons("rbx", -16n)],
    new Map(),
    -32n,
    -48n,
    -64n,
    -80n,
    32n,
    32n,
    new Map(),
    null,
    new Map(),
    null,
    0n,
    0n,
    new Map(),
    0n,
    0n,
    new Map()
  ];
  const rev1Mov = xaBeX64Peephole([[0n, "xfn_rev1m"], [1n, 1n, 7n], [1n, 1n, 0n], [23n, 1n, 1n], [1n, 0n, 1n], [21n]], fr0, null, null);
  const rev1Lea = xaBeX64Peephole([[0n, "xfn_rev1l"], [1n, 1n, 7n], [14n, 1n, 0n, 8n], [23n, 1n, 1n], [1n, 0n, 1n], [21n]], fr0, null, null);
  const rev2Jmps = xaBeX64Peephole([
    [0n, "xfn_rev2"],
    [1n, 1n, 7n],
    [8n, 10n],
    [0n, 11n],
    [4n, 0n, 0n],
    [21n],
    [0n, 10n],
    [10n, 1n, 7n],
    [5n, "e", 11n],
    [1n, 0n, 7n],
    [21n]
  ], fr0, null, null);
  const w2Ir = xaBeX64Peephole([
    [0n, "xfn_w2"],
    [77n, 0n, 7n, 5n],
    [1n, 2n, 6n],
    [34n, 2n, 1n],
    [1n, 1n, 0n],
    [31n, 1n, 7n],
    [5n, "e", 30n],
    [22n, 0n, 2n],
    [140n, "l", 8n],
    [141n, 8n],
    [28n, 8n, 8n],
    [76n, "ne", 0n, 2n],
    [0n, 30n],
    [21n]
  ], fr0, null, null);
  const w3Ir = xaBeX64RemapCalleeSaved([
    [0n, "xfn_w3"],
    [18n, 5n],
    [1n, 5n, 4n],
    [20n, 0n],
    [12n, 4n, 8n],
    [3n, 5n, -16n, 3n],
    [1n, 3n, 7n],
    [11n, 3n, 1n],
    [1n, 0n, 3n],
    [2n, 3n, 5n, -16n],
    [1n, 4n, 5n],
    [19n, 5n],
    [21n]
  ], frCs, null, null, null);
  const checks = [
    cons(
      sym("rev1m-1"),
      al_bool((!(al_truthy(xaBeX64IrHasExactOpP(rev1Mov, [148n, 1n, 0n, 7n, 0n, 0n])))))
    ),
    cons(
      sym("rev1m-2"),
      al_bool((!(al_truthy(xaBeX64IrHasExactOpP(rev1Mov, [148n, 0n, 0n, 7n, 0n, 0n])))))
    ),
    cons(
      sym("rev1l-1"),
      al_bool((!(al_truthy(xaBeX64IrHasExactOpP(rev1Lea, [148n, 1n, 0n, 7n, 0n, 8n])))))
    ),
    cons(
      sym("rev1l-2"),
      al_bool((!(al_truthy(xaBeX64IrHasExactOpP(rev1Lea, [148n, 0n, 0n, 7n, 0n, 8n])))))
    ),
    cons(sym("rev2-jmps"), xaBeX64IrHasExactOpP(rev2Jmps, [10n, 7n, 7n])),
    cons(sym("w2-mul5"), xaBeX64IrHasExactOpP(w2Ir, [148n, 0n, 7n, 7n, 2n, 0n])),
    cons(sym("w2-shl1"), xaBeX64IrHasExactOpP(w2Ir, [148n, 2n, 6n, 6n, 0n, 0n])),
    cons(sym("w2-test"), xaBeX64IrHasExactOpP(w2Ir, [13n, 0n, 7n])),
    cons(sym("w2-no-setcc"), al_bool((!(al_truthy(xaBeX64IrHasOpP(w2Ir, 140n)))))),
    cons(sym("w2-cmov"), xaBeX64IrHasExactOpP(w2Ir, [76n, "l", 0n, 2n])),
    cons(sym("w3-no-push"), al_bool((!(al_truthy(xaBeX64IrHasOpP(w3Ir, 18n)))))),
    cons(sym("w3-no-pop"), al_bool((!(al_truthy(xaBeX64IrHasOpP(w3Ir, 19n))))))
  ];
  if (al_truthy(xaBeX64AllPairsT(checks))) {
    return true;
  } else {
    return checks;
  }
}

/** Selftest helper: true when some instruction of `ir` has opcode `op` and operand `val` at index `idx`. */
function xaBeX64IrHasOpAtP(ir, op, idx, val) {
  if ((ir === null)) {
    return null;
  } else if ((pairp(head(ir)) && (head(head(ir)) === op) && al_equal(nth(idx, head(ir)), val))) {
    return true;
  } else {
    return xaBeX64IrHasOpAtP(tail(ir), op, idx, val);
  }
}

/**
 * Round-3 codegen regressions: fused `lea`+`test` tag checks (and the multi-use mutant that must keep `and`),
 * loop rotation of an aligned loop, back-edge test duplication of an unaligned loop, alignment dropped for a loop
 * that calls, small return-block duplication, redundant-lea elimination and branch-free ctz/clz.
 */
function xaBeX64Cg3Selftest() {
  const fr0 = [
    sym("x64-frame"),
    null,
    null,
    0n,
    0n,
    0n,
    0n,
    null,
    null,
    new Map(),
    -32n,
    -48n,
    -64n,
    -80n,
    96n,
    96n,
    new Map(),
    null,
    new Map(),
    null,
    0n,
    0n,
    new Map(),
    0n,
    0n,
    new Map()
  ];
  const cmod0 = xaCmodNew();
  const src = "(air-module cg3_mod\n                 (func cg3_tag ((x val)) -> (val)\n                   (attrs (effects read) (caps))\n                   (block entry ((x val))\n                     (= (l0 i64) (l.val.bits x))\n                     (= (l1 i64) (l.and l0 (i 7)))\n                     (= (c b1) (l.eq l1 (i 1)))\n                     (br c yes no))\n                   (block yes () (ret x))\n                   (block no () (= (v val) (h.const nil)) (ret v)))\n                 (func cg3_tag2 ((x val)) -> (i64)\n                   (attrs (effects read) (caps))\n                   (block entry ((x val))\n                     (= (l0 i64) (l.val.bits x))\n                     (= (l1 i64) (l.and l0 (i 7)))\n                     (= (c b1) (l.eq l1 (i 1)))\n                     (br c yes no))\n                   (block yes () (ret l1))\n                   (block no () (ret l1)))\n                 (func cg3_ctz ((x i64)) -> (i64)\n                   (attrs (effects) (caps))\n                   (block entry ((x i64))\n                     (= (tz i64) (l.ctz x))\n                     (= (lz i64) (l.clz x))\n                     (= (sm i64) (l.add tz lz))\n                     (ret sm))))";
  const pr = xaAirParseStr(src);
  const md = (al_truthy(head(pr)) ? tail(pr) : null);
  const res = ((md === null) ? xaAirErr("cg3 parse") : xaBeX64CompileMod(md, new Map(), cmod0, null));
  const irs = (al_truthy(xaAirErrP(res)) ? null : nth(0n, tail(res)));
  const tagIr = ((irs === null) ? null : nth(0n, irs));
  const tag2Ir = ((irs === null) ? null : nth(1n, irs));
  const ctzIr = ((irs === null) ? null : nth(2n, irs));
  const rotIr = xaBeX64Peephole([
    [0n, "xfn_cg3r"],
    [4n, 0n, 0n],
    [4n, 1n, 10n],
    [51n],
    [0n, 20n],
    [22n, 0n, 1n],
    [5n, "ge", 30n],
    [0n, 21n],
    [11n, 0n, 1n],
    [7n, 20n],
    [0n, 30n],
    [21n]
  ], fr0, null, null);
  const invIr = xaBeX64Peephole([
    [0n, "xfn_cg3i"],
    [4n, 0n, 0n],
    [0n, 20n],
    [10n, 0n, 100n],
    [5n, "ge", 30n],
    [0n, 21n],
    [11n, 0n, 1n],
    [7n, 20n],
    [0n, 30n],
    [21n]
  ], fr0, null, null);
  const callIr = xaBeX64Peephole([
    [0n, "xfn_cg3c"],
    [4n, 3n, 0n],
    [51n],
    [0n, 20n],
    [10n, 3n, 100n],
    [5n, "ge", 30n],
    [0n, 21n],
    [9n, "rt_cg3_probe"],
    [11n, 3n, 1n],
    [7n, 20n],
    [0n, 30n],
    [1n, 0n, 3n],
    [21n]
  ], fr0, null, null);
  const leaIr = xaBeX64Peephole([
    [0n, "xfn_cg3l"],
    [14n, 0n, 7n, -1n],
    [13n, 0n, 7n],
    [5n, "ne", 30n],
    [0n, 21n],
    [14n, 0n, 7n, -1n],
    [2n, 1n, 0n, 16n],
    [23n, 1n, 0n],
    [1n, 0n, 1n],
    [21n],
    [0n, 30n],
    [4n, 0n, 7n],
    [21n]
  ], fr0, null, null);
  const checks = [
    cons(sym("parse"), al_bool((!(md === null)))),
    cons(sym("compile"), al_bool((!al_truthy(xaAirErrP(res))))),
    cons(sym("ir-check"), ((!(irs === null)) ? xaBeX64CheckAllFnsIr(irs, xaAirModFuncs(md)) : null)),
    cons(sym("tag-test"), xaBeX64IrHasOpAtP(tagIr, 13n, 2n, 7n)),
    cons(sym("tag-lea"), xaBeX64IrHasOpAtP(tagIr, 14n, 3n, -1n)),
    cons(sym("tag-no-and"), al_bool((!(al_truthy(xaBeX64IrHasOpP(tagIr, 31n)))))),
    cons(sym("tag-no-cmp1"), al_bool((!(al_truthy(xaBeX64IrHasCmpImmP(tagIr, 1n)))))),
    cons(sym("tag2-keeps-and"), xaBeX64IrHasOpP(tag2Ir, 31n)),
    cons(sym("ctz-bsf"), xaBeX64IrHasOpP(ctzIr, 78n)),
    cons(sym("clz-bsr"), xaBeX64IrHasOpP(ctzIr, 139n)),
    cons(sym("ctz-cmov"), al_bool((xaBeX64IrCountOp(ctzIr, 76n, 0n) >= 2n))),
    cons(sym("rot-inv"), xaBeX64IrHasExactOpP(rotIr, [5n, "l", 21n])),
    cons(sym("rot-no-exit"), al_bool((!(al_truthy(xaBeX64IrHasExactOpP(rotIr, [5n, "ge", 30n])))))),
    cons(sym("rot-entry"), xaBeX64IrHasExactOpP(rotIr, [7n, 20n])),
    cons(sym("rot-align"), xaBeX64IrHasOpP(rotIr, 51n)),
    cons(
      sym("rot-order"),
      al_bool((xaBeX64IrIndexExact(rotIr, [0n, 21n], 0n) < xaBeX64IrIndexExact(rotIr, [0n, 20n], 0n)))
    ),
    cons(sym("inv-copy"), xaBeX64IrHasExactOpP(invIr, [5n, "l", 21n])),
    cons(sym("inv-ret-dup"), al_bool((xaBeX64IrCountOp(invIr, 21n, 0n) === 2n))),
    cons(sym("call-no-align"), al_bool((!(al_truthy(xaBeX64IrHasOpP(callIr, 51n)))))),
    cons(sym("lea-cse"), al_bool((xaBeX64IrCountOp(leaIr, 14n, 0n) === 1n)))
  ];
  if (al_truthy(xaBeX64AllPairsT(checks))) {
    return true;
  } else {
    return checks;
  }
}

/** Return true if every `(name . ok)` pair in `xs` has a truthy `cdr`. */
function xaBeX64AllPairsT(xs) {
  if ((xs === null)) {
    return true;
  } else if ((!al_truthy(tail(head(xs))))) {
    return null;
  } else {
    return xaBeX64AllPairsT(tail(xs));
  }
}

/**
 * Comprehensive built-in self-test covering runtime ABIs, full/fast RA codegen, SIMD/FP/atomics,
 * arenas/catches, privileged ops, SIB addressing, branch fusion, jump tables, and frameless retry.
 */
function xaBeX64Selftest() {
  const _tailFrameCheck = xaBeX64TailFrameSelftest(null);
  const _jtblMaskCheck = xaBeX64JtblMaskSelftest();
  const abiVec = xaBeX64RtAbi("rt_b_vec");
  const abiCons = xaBeX64RtAbi("rt_b_cons");
  const abiFxadd = xaBeX64RtAbi("rt_b_fx_add");
  const abiVsum = xaBeX64RtAbi("rt_b_i64_vec_sum");
  const abiAuw = xaBeX64RtAbi("rt_arena_unwind_to");
  const abiSelf = xaBeX64RtAbi("rt_b_self");
  const abiUnk = xaBeX64RtAbi("rt_b_custom_unknown");
  const abiSchk = xaBeX64RtAbi("rt_slice_chk");
  const abiSrstr = xaBeX64RtAbi("rt_str_range_to_str");
  const abiSrsym = xaBeX64RtAbi("rt_str_range_to_sym");
  const abiMgsr = xaBeX64RtAbi("rt_map_get_str_range");
  const abiSreq = xaBeX64RtAbi("rt_str_range_eq");
  const abiNump = xaBeX64RtAbi("rt_b_numberp");
  const abiV2i = xaBeX64RtAbi("rt_val_to_i64");
  const abiI2v = xaBeX64RtAbi("rt_i64_to_val");
  const abiFbox = xaBeX64RtAbi("rt_f64_box_slow");
  const abiRst = xaBeX64RtAbi("rt_b_recv_stash_take");
  const abiRsp = xaBeX64RtAbi("rt_b_recv_stash_put");
  const abiRdl = xaBeX64RtAbi("rt_b_recv_deadline");
  const abiRmb = xaBeX64RtAbi("rt_b_recv_mbox_raw");
  const abiPar = xaBeX64RtAbi("rt_b_par_run");
  const abiFut = xaBeX64RtAbi("rt_b_future");
  const abiFrc = xaBeX64RtAbi("rt_b_force");
  const abiSpw = xaBeX64RtAbi("rt_b_spawn");
  const abiSnd = xaBeX64RtAbi("rt_b_send");
  const abiRcv = xaBeX64RtAbi("rt_b_recv");
  const abiRtm = xaBeX64RtAbi("rt_b_recv_timeout");
  const abiMon = xaBeX64RtAbi("rt_b_monitor");
  const abiPmp = xaBeX64RtAbi("rt_b_pmap");
  const abiPmv = xaBeX64RtAbi("rt_b_pmap_vec");
  const abiPfd = xaBeX64RtAbi("rt_b_pfold");
  const abiHmc = xaBeX64RtAbi("rt_b_hmac_sha256");
  const hijackFm = mapPut(mapPut(new Map(), "__xa_b_bogus", ["xfn_evil2", "xclo_evil2", 1n]), "__xa_b_car", ["xfn_evil", "xclo_evil", 1n]);
  const abiOk = (
    al_equal(nth(2n, abiVec), true) &&
    (
      al_eq(nth(5n, abiVec), sym("variadic")) &&
      (
        al_equal(nth(3n, abiVec), true) &&
        (
          al_bool((nth(2n, abiCons) === null)) &&
          (
            al_eq(nth(5n, abiCons), sym("fixed")) &&
            (
              al_equal(nth(1n, abiCons), 2n) &&
              (
                al_bool((nth(2n, abiFxadd) === null)) &&
                (
                  al_bool((nth(3n, abiFxadd) === null)) &&
                  (
                    al_equal(nth(3n, abiVsum), true) &&
                    (
                      al_equal(nth(3n, abiSelf), true) &&
                      (
                        al_bool((nth(3n, abiAuw) === null)) &&
                        (
                          al_bool((nth(2n, abiUnk) === null)) &&
                          (
                            al_equal(nth(3n, abiUnk), true) &&
                            (
                              al_bool((xaListLen(nth(4n, abiUnk)) === 25n)) &&
                              (
                                al_equal(nth(1n, abiSchk), 3n) &&
                                (
                                  al_bool((nth(2n, abiSchk) === null)) &&
                                  (
                                    al_bool((nth(3n, abiSchk) === null)) &&
                                    (
                                      al_equal(nth(1n, abiSrstr), 3n) &&
                                      (
                                        al_bool((nth(2n, abiSrstr) === null)) &&
                                        (
                                          al_equal(nth(3n, abiSrstr), true) &&
                                          (
                                            al_equal(nth(1n, abiSrsym), 3n) &&
                                            (
                                              al_bool((nth(2n, abiSrsym) === null)) &&
                                              (
                                                al_equal(nth(3n, abiSrsym), true) &&
                                                (
                                                  al_equal(nth(1n, abiMgsr), 4n) &&
                                                  (
                                                    al_bool((nth(2n, abiMgsr) === null)) &&
                                                    (
                                                      al_bool((nth(3n, abiMgsr) === null)) &&
                                                      (
                                                        al_equal(nth(1n, abiSreq), 4n) &&
                                                        (
                                                          al_bool((nth(2n, abiSreq) === null)) &&
                                                          (
                                                            al_bool((nth(3n, abiSreq) === null)) &&
                                                            (
                                                              al_equal(nth(1n, abiNump), 1n) &&
                                                              (
                                                                al_bool((nth(2n, abiNump) === null)) &&
                                                                (
                                                                  al_bool((nth(3n, abiNump) === null)) &&
                                                                  (
                                                                    al_equal(nth(1n, abiV2i), 1n) &&
                                                                    (
                                                                      al_bool((nth(2n, abiV2i) === null)) &&
                                                                      (
                                                                        al_bool((nth(3n, abiV2i) === null)) &&
                                                                        (
                                                                          al_equal(nth(1n, abiI2v), 1n) &&
                                                                          (
                                                                            al_bool((nth(2n, abiI2v) === null)) &&
                                                                            (
                                                                              al_equal(nth(3n, abiI2v), true) &&
                                                                              (
                                                                                al_equal(nth(1n, abiFbox), 1n) &&
                                                                                (
                                                                                  al_bool((nth(2n, abiFbox) === null)) &&
                                                                                  (
                                                                                    al_equal(nth(3n, abiFbox), true) &&
                                                                                    (
                                                                                      al_equal(nth(1n, abiRst), 0n) &&
                                                                                      (
                                                                                        al_bool((nth(2n, abiRst) === null)) &&
                                                                                        (
                                                                                          al_bool((nth(3n, abiRst) === null)) &&
                                                                                          (
                                                                                            al_equal(nth(1n, abiRsp), 1n) &&
                                                                                            (
                                                                                              al_bool((nth(2n, abiRsp) === null)) &&
                                                                                              (
                                                                                                al_bool((nth(3n, abiRsp) === null)) &&
                                                                                                (
                                                                                                  al_equal(nth(1n, abiRdl), 1n) &&
                                                                                                  (
                                                                                                    al_bool((nth(2n, abiRdl) === null)) &&
                                                                                                    (
                                                                                                      al_bool((nth(3n, abiRdl) === null)) &&
                                                                                                      (
                                                                                                        al_equal(nth(1n, abiRmb), 1n) &&
                                                                                                        (
                                                                                                          al_bool((nth(2n, abiRmb) === null)) &&
                                                                                                          (
                                                                                                            al_equal(nth(3n, abiRmb), true) &&
                                                                                                            (
                                                                                                              al_equal(nth(1n, abiPar), 1n) &&
                                                                                                              (
                                                                                                                al_bool((nth(2n, abiPar) === null)) &&
                                                                                                                (
                                                                                                                  al_equal(nth(3n, abiPar), true) &&
                                                                                                                  (
                                                                                                                    al_equal(nth(1n, abiFut), 1n) &&
                                                                                                                    (
                                                                                                                      al_bool((nth(2n, abiFut) === null)) &&
                                                                                                                      (
                                                                                                                        al_equal(nth(3n, abiFut), true) &&
                                                                                                                        (
                                                                                                                          al_equal(nth(1n, abiFrc), 1n) &&
                                                                                                                          (
                                                                                                                            al_bool((nth(2n, abiFrc) === null)) &&
                                                                                                                            (
                                                                                                                              al_equal(nth(3n, abiFrc), true) &&
                                                                                                                              (
                                                                                                                                al_equal(nth(1n, abiSpw), 2n) &&
                                                                                                                                (
                                                                                                                                  al_bool((nth(2n, abiSpw) === null)) &&
                                                                                                                                  (
                                                                                                                                    al_equal(nth(3n, abiSpw), true) &&
                                                                                                                                    (
                                                                                                                                      al_equal(nth(1n, abiSnd), 2n) &&
                                                                                                                                      (
                                                                                                                                        al_bool((nth(2n, abiSnd) === null)) &&
                                                                                                                                        (
                                                                                                                                          al_equal(nth(3n, abiSnd), true) &&
                                                                                                                                          (
                                                                                                                                            al_equal(nth(1n, abiRcv), 0n) &&
                                                                                                                                            (
                                                                                                                                              al_bool((nth(2n, abiRcv) === null)) &&
                                                                                                                                              (
                                                                                                                                                al_equal(nth(3n, abiRcv), true) &&
                                                                                                                                                (
                                                                                                                                                  al_equal(nth(1n, abiRtm), 1n) &&
                                                                                                                                                  (
                                                                                                                                                    al_bool((nth(2n, abiRtm) === null)) &&
                                                                                                                                                    (
                                                                                                                                                      al_equal(nth(3n, abiRtm), true) &&
                                                                                                                                                      (
                                                                                                                                                        al_equal(nth(1n, abiMon), 1n) &&
                                                                                                                                                        (
                                                                                                                                                          al_bool((nth(2n, abiMon) === null)) &&
                                                                                                                                                          (
                                                                                                                                                            al_equal(nth(3n, abiMon), true) &&
                                                                                                                                                            (
                                                                                                                                                              al_equal(nth(1n, abiPmp), 2n) &&
                                                                                                                                                              (
                                                                                                                                                                al_bool((nth(2n, abiPmp) === null)) &&
                                                                                                                                                                (
                                                                                                                                                                  al_equal(nth(3n, abiPmp), true) &&
                                                                                                                                                                  (
                                                                                                                                                                    al_equal(nth(1n, abiPmv), 2n) &&
                                                                                                                                                                    (
                                                                                                                                                                      al_bool((nth(2n, abiPmv) === null)) &&
                                                                                                                                                                      (
                                                                                                                                                                        al_equal(nth(3n, abiPmv), true) &&
                                                                                                                                                                        (
                                                                                                                                                                          al_equal(nth(1n, abiPfd), 4n) &&
                                                                                                                                                                          (
                                                                                                                                                                            al_bool((nth(2n, abiPfd) === null)) &&
                                                                                                                                                                            (
                                                                                                                                                                              al_equal(nth(3n, abiPfd), true) &&
                                                                                                                                                                              (
                                                                                                                                                                                al_equal(nth(1n, abiHmc), 2n) &&
                                                                                                                                                                                (
                                                                                                                                                                                  al_bool((nth(2n, abiHmc) === null)) &&
                                                                                                                                                                                  (
                                                                                                                                                                                    al_equal(nth(3n, abiHmc), true) &&
                                                                                                                                                                                    (
                                                                                                                                                                                      al_equal(xaBeX64CloLbl("__xa_b_car", hijackFm), "rt_clo_car") &&
                                                                                                                                                                                      al_bool((xaBeX64CloLbl("__xa_b_bogus", hijackFm) === null))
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
              )
            )
          )
        )
      )
    )
  );
  const airSrc = "(air-module be_x64_test\n              (data d_str string \"hello\")\n              (data d_big bigint 123456789012345678901234567890)\n              (data d_f64 f64 3.5)\n              (data d_pair pair (1 . 2))\n              (func helper ((a val) (b val) (c val) (d val) (e val) (f val) (g val)) -> (val val)\n                (attrs (effects read write alloc move hp) (caps))\n                (block entry ((a val) (b val) (c val) (d val) (e val) (f val) (g val))\n                  (= (p ptr) (l.alloc (i 24) (i 6152)))\n                  (l.store (type val) p (i 8) a)\n                  (l.store (type val) p (i 16) g)\n                  (= (pv val) (l.tag p (i 1)))\n                  (l.store.wb (type val) pv (i 7) b)\n                  (ret pv g)))\n              (func arith_ops ((x i64) (y i64) (fx f64) (fy f64)) -> (i64)\n                (attrs (effects div trap) (caps))\n                (block entry ((x i64) (y i64) (fx f64) (fy f64))\n                  (= ((s i64) (ovf b1)) (l.add.ovf x y))\n                  (= (q i64) (l.sdiv s y))\n                  (= (r i64) (l.srem x y))\n                  (= (sh i64) (l.shl q r))\n                  (= (rt i32) (l.trunc q))\n                  (= (r32 i32) (l.trunc r))\n                  (= (rr i32) (l.rotr32 rt r32))\n                  (= (pc i64) (l.popcnt sh))\n                  (= (lz i64) (l.clz pc))\n                  (= (tz i64) (l.ctz lz))\n                  (= (has_sse2 b1) (l.cpu.has (sym sse2)))\n                  (= (fz f64) (l.fadd fx fy))\n                  (= (fm f64) (l.fma fx fy fz))\n                  (= (fs f64) (l.fsqrt fm))\n                  (= (fc b1) (l.fcmp (sym ult) fx fs))\n                  (= (f32a f32) (l.cvt.f32.f64 fx))\n                  (= (f32b f32) (l.cvt.f32.f64 fy))\n                  (= (f32m f32) (l.fma f32a f32b f32a))\n                  (= (f32s f32) (l.fsqrt f32m))\n                  (= (f32c b1) (l.fcmp (sym oeq) f32a f32s))\n                  (= (fc64 i64) (l.zext fc))\n                  (= (f32c64 i64) (l.zext f32c))\n                  (= (cboth i64) (l.or fc64 f32c64))\n                  (= (tzc i64) (l.add tz cboth))\n                  (= (rri i64) (l.zext rr))\n                  (= (tzi i64) (l.add tzc rri))\n                  (= (fi i64) (l.cvt.i64.f64 fm))\n                  (= (sel i64) (l.select ovf fi tzi))\n                  (switch sel ((i 0) (b0 sel)) ((i 1) (b1 sel)) (default (bdef sel))))\n                (block b0 ((v0 i64))\n                  (= (b0v i64) (l.add v0 (i 10)))\n                  (ret b0v))\n                (block b1 ((v1 i64))\n                  (= (b1v i64) (l.sub v1 (i 1)))\n                  (ret b1v))\n                (block bdef ((vd i64))\n                  (ret vd)))\n              (func fp10_mix ((a0 f64) (a1 f64) (a2 f64) (a3 f64) (a4 f64) (a5 f64) (a6 f64) (a7 f64) (a8 f64) (a9 f64) (unused val)) -> (val f64)\n                (attrs (effects) (caps))\n                (block entry ((a0 f64) (a1 f64) (a2 f64) (a3 f64) (a4 f64) (a5 f64) (a6 f64) (a7 f64) (a8 f64) (a9 f64) (unused val))\n                  (= (s89 f64) (l.fadd a8 a9))\n                  (= (s f64) (l.fadd a0 s89))\n                  (= (cinf val) (h.const (f inf)))\n                  (ret cinf s)))\n              (func simd_mem ((p ptr) (n i64)) -> (i64)\n                (attrs (effects read write alloc move hp sync) (caps))\n                (block entry ((p ptr) (n i64))\n                  (l.storex (type i64) p n (i 8) (i 0) (i 42))\n                  (= (lv i64) (l.loadx (type i64) p n (i 8) (i 0)))\n                  (= (c1 i32) (l.trunc (i 1)))\n                  (= (c2 i32) (l.trunc (i 2)))\n                  (= ((old32 i32) (ok b1)) (l.cas (type i32) p (i 0) c1 c2) (ord sc))\n                  (= (cnil val) (h.const nil))\n                  (= (dynp ptr) (l.alloc.fill (i 24) (i 6152) cnil))\n                  (= (dynt val) (l.tag dynp (i 1)))\n                  (= (va (vec f64 2)) (v.broadcast (type (vec f64 2)) (f 1.5)))\n                  (= (vb (vec f64 2)) (v.load (type (vec f64 2)) dynp (i 0)))\n                  (= (vc (vec f64 2)) (v.fma va vb va))\n                  (v.store (type (vec f64 2)) dynp (i 0) vc)\n                  (= (rsum f64) (v.reduce vc))\n                  (= (c7 i32) (l.trunc (i 7)))\n                  (= (vi (vec i32 4)) (v.broadcast (type (vec i32 4)) c7))\n                  (= (vj (vec i32 4)) (v.add vi vi))\n                  (= (vceq (vec i32 4)) (v.cmpeq vj vi))\n                  (= (msk i64) (v.movemask vceq))\n                  (= (ri i64) (l.cvt.i64.f64 rsum))\n                  (= (s1 i64) (l.add msk ri))\n                  (= (s2 i64) (l.add lv s1))\n                  (ret s2)))\n              (func arena_catch_mv ((x val) (n i64)) -> (val)\n                (attrs (effects read write alloc move hp trap div) (caps dyn))\n                (block entry ((x val) (n i64))\n                  (= cnil (h.const nil))\n                  (= ct (h.const t))\n                  (= csym (h.const (sym foo)))\n                  (= cstr (h.const \"hi\"))\n                  (= cs (h.const (data d_str)))\n                  (= cb (h.const (data d_big)))\n                  (= cf (h.const (data d_f64)))\n                  (= cp (h.const (data d_pair)))\n                  (= clo0 (h.clo.new (sym helper)))\n                  (= ((r0 val) (r1 val)) (call helper cnil ct csym cstr cs cb cf))\n                  (h.arena.enter)\n                  (= (p ptr) (l.alloc (i 24) (i 6152)))\n                  (l.store (type val) p (i 8) r0)\n                  (l.store (type val) p (i 16) r1)\n                  (= (av val) (l.tag p (i 1)))\n                  (= ((e0 val) (e1 val)) (h.arena.exit av cp))\n                  (= (vv val) (call.rt (sym rt_b_vec) e0 e1))\n                  (h.catch.enter (blk hblk))\n                  (= (cv val) (call.clo clo0 e0 vv cnil ct csym cstr cs))\n                  (h.catch.exit)\n                  (ret cv))\n                (block hblk ((hv0 val) (unused1 val) (unused2 val)) (attrs handler)\n                  (ret hv0)))\n              (func tc_catch ((c val) (a0 val) (a1 val)) -> (val)\n                (attrs (effects read write alloc move hp trap div sync noreturn) (caps dyn))\n                (block entry ((c val) (a0 val) (a1 val))\n                  (= (x0 i64) (l.tc.load (type i64) (sym extra-argc)))\n                  (l.tc.store (sym mv-roots) (i 1) a0)\n                  (l.tc.store (type i64) (sym mv-count) x0)\n                  (h.catch.enter (blk hblk))\n                  (h.catch-ret a0 a1))\n                (block hblk ((hv0 val) (hv1 val)) (attrs handler)\n                  (tailcall.clo c hv0 hv1 c c c c c)))\n              (func tail_fp_target ((a f64) (b f64)) -> (f64)\n                (attrs (effects) (caps))\n                (block entry ((a f64) (b f64))\n                  (= (s f64) (l.fadd a b))\n                  (ret s)))\n              (func tail_fp_swap ((a f64) (b f64)) -> (f64)\n                (attrs (effects) (caps))\n                (block entry ((a f64) (b f64))\n                  (tailcall tail_fp_target b a)))\n              (func tail_leaf ((x i64) (y i64)) -> (i64)\n                (attrs (effects) (caps))\n                (block entry ((x i64) (y i64))\n                  (= (c b1) (l.lt x y))\n                  (br c tblk fblk))\n                (block tblk ()\n                  (ret x))\n                (block fblk ()\n                  (ret y)))\n              (func self_gc ((x val)) -> (val)\n                (attrs (effects read write alloc move hp trap div) (caps))\n                (block entry ((x val))\n                  (= (me val) (call.rt (sym rt_b_self)))\n                  (l.store.wb (type val) x (i 7) me)\n                  (ret x)))\n              (func m3_features ((x val) (y i64) (fx f64) (fy f64)) -> (val)\n                (attrs (effects read write alloc move hp) (caps) (prof-fid 42))\n                (block entry ((x val) (y i64) (fx f64) (fy f64))\n                  (= (p1 ptr) (l.alloc (i 24) (i 6152)) (attr alloc-batch-total 48))\n                  (l.store (type val) p1 (i 8) x)\n                  (l.store (type val) p1 (i 16) x)\n                  (= (t1 val) (l.tag p1 (i 1)))\n                  (= (p2 ptr) (l.alloc (i 24) (i 6152)) (attr alloc-batch-member t))\n                  (l.store (type val) p2 (i 8) t1)\n                  (l.store (type val) p2 (i 16) t1)\n                  (= (t2 val) (l.tag p2 (i 1)))\n                  (= (clo1 val) (h.clo.new (sym tail_leaf) t1 t2))\n                  (= (w1 i64) (l.shl y (i 3)))\n                  (= (v1 val) (l.fix.word w1) (attr tag0 t))\n                  (= ((s i64) (ovf b1)) (l.add.ovf y (i 1)))\n                  (br ovf (bovf s) (bfcmp s)))\n                (block bovf ((sv i64))\n                  (= (fv val) (l.fix.word sv))\n                  (ret fv))\n                (block bfcmp ((sv2 i64))\n                  (= (fc2 b1) (l.fcmp (sym oeq) fx fy))\n                  (br fc2 (bsw x) (bdef x)))\n                (block bsw ((k val))\n                  (switch k\n                    ((i 10) (barm0 k))\n                    ((i 11) (barm1 k))\n                    ((i 12) (barm0 k))\n                    ((i 13) (barm1 k))\n                    ((i 14) (barm0 k))\n                    (default (bdef k))))\n                (block barm0 ((a0 val))\n                  (ret a0))\n                (block barm1 ((a1 val))\n                  (ret a1))\n                (block bdef ((ad val))\n                  (ret ad))))";
  const pr = xaAirParseStr(airSrc);
  const parsedOk = head(pr);
  const modIr = (al_truthy(parsedOk) ? tail(pr) : null);
  const fnLblMap = (() => {
    const m = new Map();
    const m_2 = mapPut(m, "helper", ["xfn_helper", "xclo_helper", 7n]);
    const m_3 = mapPut(m_2, "arith_ops", ["xfn_arith_ops", "xclo_arith_ops", 4n]);
    const m_4 = mapPut(m_3, "fp10_mix", ["xfn_fp10_mix", "xclo_fp10_mix", 11n]);
    const m_5 = mapPut(m_4, "simd_mem", ["xfn_simd_mem", "xclo_simd_mem", 2n]);
    const m_6 = mapPut(m_5, "arena_catch_mv", ["xfn_arena_catch_mv", "xclo_arena_catch_mv", 2n]);
    const m_7 = mapPut(m_6, "tc_catch", ["xfn_tc_catch", "xclo_tc_catch", 3n]);
    const m_8 = mapPut(m_7, "tail_fp_target", ["xfn_tail_fp_target", "xclo_tail_fp_target", 2n]);
    const m_9 = mapPut(m_8, "tail_fp_swap", ["xfn_tail_fp_swap", "xclo_tail_fp_swap", 2n]);
    const m_10 = mapPut(m_9, "tail_leaf", ["xfn_tail_leaf", "xclo_tail_leaf", 2n]);
    const m_11 = mapPut(m_10, "self_gc", ["xfn_self_gc", "xclo_self_gc", 1n]);
    const m_12 = mapPut(m_11, "m3_features", ["xfn_m3_features", "xclo_m3_features", 4n]);
    return m_12;
  })();
  const cmod0 = xaCmodNew();
  const resFull = (
    al_truthy(parsedOk)
      ? xaBeX64CompileMod(modIr, fnLblMap, cmod0, null)
      : xaAirErr("parse failed")
  );
  const resFast = (
    al_truthy(parsedOk)
      ? xaBeX64CompileMod(modIr, fnLblMap, cmod0, true)
      : xaAirErr("parse failed")
  );
  const fullOk = (
    (!al_truthy(xaAirErrP(resFull)))
      ? xaBeX64CheckAllFnsIr(nth(0n, tail(resFull)), xaAirModFuncs(modIr))
      : null
  );
  const fastOk = (
    (!al_truthy(xaAirErrP(resFast)))
      ? xaBeX64CheckAllFnsIr(nth(0n, tail(resFast)), xaAirModFuncs(modIr))
      : null
  );
  const m3Ir = (al_truthy(fullOk) ? head(reverse(nth(0n, tail(resFull)))) : null);
  const arithIr = (al_truthy(fullOk) ? nth(1n, nth(0n, tail(resFull))) : null);
  const simdIr = (al_truthy(fullOk) ? nth(3n, nth(0n, tail(resFull))) : null);
  const leafIr = (al_truthy(fullOk) ? nth(8n, nth(0n, tail(resFull))) : null);
  const selfGcIr = (al_truthy(fullOk) ? nth(9n, nth(0n, tail(resFull))) : null);
  const m3Checks = (
    al_truthy(fullOk)
      ? (
        al_truthy(xaBeX64IrHasOpP(arithIr, 161n))
          ? (
            al_truthy(xaBeX64IrHasOpP(arithIr, 162n))
              ? (
                (!(al_truthy(xaBeX64IrHasOpP(arithIr, 105n))))
                  ? (
                    al_truthy(xaBeX64IrHasOpP(simdIr, 110n))
                      ? (
                        al_truthy(xaBeX64IrHasOpP(simdIr, 105n))
                          ? (
                            (!(al_truthy(xaBeX64IrHasOpP(leafIr, 76n))))
                              ? (
                                (!(al_truthy(xaBeX64IrHasOpP(leafIr, 28n))))
                                  ? (
                                    al_truthy(xaBeX64IrHasOpP(m3Ir, 44n))
                                      ? (
                                        al_truthy(xaBeX64IrHasOpP(m3Ir, 60n))
                                          ? (
                                            al_truthy(xaBeX64IrHasOpP(m3Ir, 68n))
                                              ? (
                                                al_truthy(xaBeX64IrHasLblRefP(m3Ir, "xpc_42_c"))
                                                  ? xaBeX64IrHasLblRefP(m3Ir, "xpc_42_t")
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
          )
          : null
      )
      : null
  );
  const peepOk = (
    al_truthy(fullOk)
      ? (() => {
        const p0 = xaPeepholeForMod(head(nth(0n, tail(resFull))), nth(1n, tail(resFull)));
        return (pairp(p0) && al_equal(head(p0), [0n, "xfn_helper"]));
      })()
      : null
  );
  const vbSrc = "(air-module vb_mod\n              (func vb_test ((x val)) -> (val)\n                (attrs (effects) (caps))\n                (block entry ((x val))\n                  (= (w i64) (l.val.bits x))\n                  (= (y val) (l.fix.word w) (attr tag0 t))\n                  (ret y))))";
  const vbPr = xaAirParseStr(vbSrc);
  const vbRes = (
    al_truthy(head(vbPr))
      ? xaBeX64CompileFn(head(xaAirModFuncs(tail(vbPr))), fnLblMap, new Map(), cmod0, null)
      : xaAirErr("vb parse failed")
  );
  const vbOk = (
    (!al_truthy(xaAirErrP(vbRes)))
      ? (
        al_truthy(head(xaBeX64CheckIr(nth(0n, tail(vbRes)), null, 0n)))
          ? al_bool((!(al_truthy(xaBeX64IrHasOpP(nth(0n, tail(vbRes)), 31n)))))
          : null
      )
      : null
  );
  const csSrc = "(air-module cs_mod\n              (func cs_fn ((x val)) -> (val)\n                (attrs (effects read write alloc move hp) (caps))\n                (block entry ((x val))\n                  (= (me val) (h.const nil))\n                  (= (p val) (call.rt (sym rt_b_cons) me x))\n                  (= (r val) (call.rt (sym rt_b_cons) p me))\n                  (ret r))))";
  const csPr = xaAirParseStr(csSrc);
  const csFn0 = (al_truthy(head(csPr)) ? head(xaAirModFuncs(tail(csPr))) : null);
  const csBlk0 = ((csFn0 === null) ? null : xaAirVBlkAt(xaAirFnBlocks(csFn0), 0n));
  const csInsts = (
    (csBlk0 === null)
      ? null
      : xaAirListToVec(
        [
          xaAirMkInst([["me", "val"]], "l.clo.self", null, null, null, null),
          xaAirVInstAt(xaAirBlkInsts(csBlk0), 1n),
          xaAirVInstAt(xaAirBlkInsts(csBlk0), 2n)
        ]
      )
  );
  const csFn1 = (
    (csFn0 === null)
      ? null
      : xaAirMkFn(
        xaAirFnName(csFn0),
        xaAirFnParams(csFn0),
        xaAirFnRets(csFn0),
        xaAirFnEffects(csFn0),
        xaAirFnCaps(csFn0),
        xaAirListToVec(
          [
            xaAirMkBlk(
              0n,
              "entry",
              xaAirBlkParams(csBlk0),
              csInsts,
              xaAirBlkTerm(csBlk0),
              xaAirBlkAttrs(csBlk0)
            )
          ]
        ),
        xaAirFnValtbl(csFn0),
        xaAirFnValord(csFn0),
        xaAirFnBlkidx(csFn0),
        xaAirFnAttrs(csFn0)
      )
  );
  const csResFull = (
    (csFn1 === null)
      ? xaAirErr("cs parse")
      : xaBeX64CompileFn(csFn1, fnLblMap, new Map(), cmod0, null)
  );
  const csResFast = (
    (csFn1 === null)
      ? xaAirErr("cs parse")
      : xaBeX64CompileFn(csFn1, fnLblMap, new Map(), cmod0, true)
  );
  const csOk = (
    (!al_truthy(xaAirErrP(csResFull)))
      ? (
        (!al_truthy(xaAirErrP(csResFast)))
          ? (
            al_truthy(xaBeX64IrHasPushiP(nth(0n, tail(csResFull))))
              ? (
                al_truthy(xaBeX64IrHasPushiP(nth(0n, tail(csResFast))))
                  ? (
                    al_truthy(xaBeX64IrHasR10CopyP(nth(0n, tail(csResFull))))
                      ? xaBeX64IrHasR10CopyP(nth(0n, tail(csResFast)))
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
  const parCmod = makeXaCmod(
    xaCmodXcmcode(cmod0),
    xaCmodXcmcold(cmod0),
    xaCmodXcmid(cmod0),
    xaCmodXcmfuns(cmod0),
    xaCmodXcmfunord(cmod0),
    xaCmodXcmglobs(cmod0),
    xaCmodXcmglobord(cmod0),
    xaCmodXcmtops(cmod0),
    xaCmodXcmlams(cmod0),
    xaCmodXcmsyms(cmod0),
    xaCmodXcmsymord(cmod0),
    xaCmodXcmstrs(cmod0),
    xaCmodXcmstrord(cmod0),
    xaCmodXcmbigs(cmod0),
    xaCmodXcmbigord(cmod0),
    xaCmodXcmquos(cmod0),
    xaCmodXcmdata(cmod0),
    xaCmodXcminline(cmod0),
    xaCmodXcmlocals(cmod0),
    xaCmodXcmexports(cmod0),
    xaCmodXcmfixparams(cmod0),
    xaCmodXcmprof(cmod0),
    "_p2_",
    xaCmodXcmpure(cmod0),
    xaCmodXcmo2(cmod0)
  );
  const parLblOk = al_equal(head(xaBeX64NewDataLbl("xjtbl_", [null, null, parCmod])), "_p2_xjtbl_1");
  const negChk = xaBeX64CheckIr([[0n, "xfn_bad"], [21n]], true, 2n);
  const negOk = al_bool((head(negChk) === null));
  const h2Src = "(air-module h2_mod\n              (func h2_fn ((x val)) -> (val)\n                (attrs (effects) (caps))\n                (block entry ((x val))\n                  (= (c val) (h.const 576460752303423488))\n                  (= (w i64) (l.val.bits c))\n                  (= (s i64) (l.shl (i 1) w))\n                  (= (r i64) (l.rotr32 (i 305419896) w))\n                  (= (sm i64) (l.add s r))\n                  (= (sh i64) (l.shl sm (i 3)))\n                  (= (out val) (l.fix.word sh) (attr tag0 t))\n                  (ret out))))";
  const h2Pr = xaAirParseStr(h2Src);
  const h2Opt = (al_truthy(head(h2Pr)) ? xaAirOptLFn(head(xaAirModFuncs(tail(h2Pr)))) : null);
  const h2Res = (
    (h2Opt === null)
      ? xaAirErr("h2 parse failed")
      : xaBeX64CompileFn(h2Opt, fnLblMap, new Map(), cmod0, null)
  );
  const h2Ok = ((!al_truthy(xaAirErrP(h2Res))) ? head(xaBeX64CheckIr(nth(0n, tail(h2Res)), null, 0n)) : null);
  const selfCountedOk = (al_truthy(fullOk) ? xaBeX64IrHasPushiP(selfGcIr) : null);
  const privSrc = "(air-module priv_mod\n              (attrs privileged)\n              (func rt_priv_test ((x i64)) -> (val)\n                (attrs (effects read hp) noguard (entry \"rt_alias_test\"))\n                (block entry ((x i64))\n                  (= (hp i64) (l.hp.get))\n                  (= (hl i64) (l.hl.get))\n                  (= (fp i64) (l.fp.get))\n                  (= (p0 ptr) (l.i64.to.ptr hp))\n                  (= (p1 ptr) (l.ptr.add p0 (i 16)))\n                  (= (p2 ptr) (l.ptr.add p1 x))\n                  (= (a0 i64) (l.ptr.to.i64 p2))\n                  (= (sa i64) (l.sym.addr (sym rt_val_t)))\n                  (= (sum0 i64) (l.add a0 hl))\n                  (= (sum1 i64) (l.add sum0 fp))\n                  (= (sum2 i64) (l.add sum1 sa))\n                  (l.hp.set hp)\n                  (l.hl.set hl)\n                  (= (out val) (l.val.from.i64 sum2))\n                  (ret out))))";
  const privPr = xaAirParseStr(privSrc);
  const privMod = (al_truthy(head(privPr)) ? tail(privPr) : null);
  const privNoprivErr = ((privMod === null) ? null : xaAirErrP(xaBeX64CompileMod(privMod, fnLblMap, cmod0, null)));
  const privResFull = (
    (privMod === null)
      ? xaAirErr("priv parse")
      : xaBeX64CompileModOpts(privMod, fnLblMap, cmod0, null, true)
  );
  const privResFast = (
    (privMod === null)
      ? xaAirErr("priv parse")
      : xaBeX64CompileModOpts(privMod, fnLblMap, cmod0, true, true)
  );
  const privIrFull = (al_truthy(xaAirErrP(privResFull)) ? null : head(nth(0n, tail(privResFull))));
  const privIrFast = (al_truthy(xaAirErrP(privResFast)) ? null : head(nth(0n, tail(privResFast))));
  const privOk = (
    (!(privMod === null))
      ? (
        al_truthy(privNoprivErr)
          ? (
            (!al_truthy(xaAirErrP(privResFull)))
              ? (
                (!al_truthy(xaAirErrP(privResFast)))
                  ? (
                    al_truthy(xaBeX64IrHasLblDefP(privIrFull, "xfn_rt_priv_test"))
                      ? (
                        al_truthy(xaBeX64IrHasLblDefP(privIrFull, "rt_alias_test"))
                          ? (
                            al_truthy(xaBeX64IrHasLblDefP(privIrFast, "xfn_rt_priv_test"))
                              ? (
                                al_truthy(xaBeX64IrHasLblDefP(privIrFast, "rt_alias_test"))
                                  ? (
                                    (!(al_truthy(xaBeX64IrHasOpP(privIrFull, 70n))))
                                      ? (
                                        (!(al_truthy(xaBeX64IrHasOpP(privIrFast, 70n))))
                                          ? (
                                            al_truthy(xaBeX64IrHasLblRefP(privIrFull, "rt_val_t"))
                                              ? (
                                                al_truthy(xaBeX64IrHasLblRefP(privIrFast, "rt_val_t"))
                                                  ? (
                                                    al_truthy(al_or(
                                                      xaBeX64IrHasOpP(privIrFull, 11n),
                                                      () => al_or(xaBeX64IrHasOpP(privIrFull, 14n), () => xaBeX64IrHasOpP(privIrFull, 148n))
                                                    ))
                                                      ? (
                                                        al_truthy(al_or(
                                                          xaBeX64IrHasOpP(privIrFast, 11n),
                                                          () => al_or(xaBeX64IrHasOpP(privIrFast, 14n), () => xaBeX64IrHasOpP(privIrFast, 148n))
                                                        ))
                                                          ? (
                                                            al_truthy(al_or(xaBeX64IrHasOpP(privIrFull, 23n), () => xaBeX64IrHasOpP(privIrFull, 148n)))
                                                              ? (
                                                                al_truthy(al_or(xaBeX64IrHasOpP(privIrFast, 23n), () => xaBeX64IrHasOpP(privIrFast, 148n)))
                                                                  ? (
                                                                    al_truthy(xaBeX64IrHasMovRegP(privIrFull, 12n))
                                                                      ? (
                                                                        al_truthy(xaBeX64IrHasMovRegP(privIrFast, 12n))
                                                                          ? (
                                                                            al_truthy(xaBeX64IrHasMovRegP(privIrFull, 13n))
                                                                              ? (
                                                                                al_truthy(xaBeX64IrHasMovRegP(privIrFast, 13n))
                                                                                  ? (
                                                                                    al_truthy(xaBeX64IrHasSrcRegP(privIrFull, 5n))
                                                                                      ? (
                                                                                        al_truthy(xaBeX64IrHasSrcRegP(privIrFast, 5n))
                                                                                          ? (
                                                                                            al_truthy(head(xaBeX64CheckIrOpts(privIrFull, null, 0n, true)))
                                                                                              ? head(xaBeX64CheckIrOpts(privIrFast, null, 0n, true))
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
                  )
                  : null
              )
              : null
          )
          : null
      )
      : null
  );
  const m4bSysOk = (
    al_equal(xaBeX64SysNum("fchmod"), 91n) &&
    (
      al_equal(xaBeX64SysNum("prctl"), 157n) &&
      (
        al_equal(xaBeX64SysNum("accept4"), 288n) &&
        (
          al_equal(xaBeX64SysNum("prlimit64"), 302n) &&
          (
            al_equal(xaBeX64SysNum("seccomp"), 317n) &&
            (al_equal(xaBeX64SysNum("statx"), 332n) && al_equal(xaBeX64SysNum("close_range"), 436n))
          )
        )
      )
    )
  );
  const m4bSrc = "(air-module m4b_x64_mod (attrs privileged)\n              (func m4b_alloca_only ((n i64)) -> (i64)\n                (attrs (effects read write) (caps))\n                (block entry ((n i64))\n                  (= (buf0 ptr) (l.alloca (i 24)))\n                  (= (buf1 ptr) (l.alloca (i 16)))\n                  (l.store (type i64) buf0 (i 0) n)\n                  (l.store (type i64) buf1 (i 0) (i 7))\n                  (= (v0 i64) (l.load (type i64) buf0 (i 0)))\n                  (= (v1 i64) (l.load (type i64) buf1 (i 0)))\n                  (= (a0 i64) (l.ptr.to.i64 buf0))\n                  (= (a1 i64) (l.ptr.to.i64 buf1))\n                  (= (s0 i64) (l.add v0 v1))\n                  (= (s1 i64) (l.xor a0 a1))\n                  (= (out i64) (l.add s0 s1))\n                  (ret out)))\n              (func m4b_flush_only ((p i64) (n i64)) -> (i64)\n                (attrs (effects sync) (caps))\n                (block entry ((p i64) (n i64))\n                  (l.icache.flush p n)\n                  (ret n)))\n              (func m4b_sys ((p i64)) -> (i64)\n                (attrs (effects read write trap div sync) (caps io))\n                (block entry ((p i64))\n                  (= (buf ptr) (l.alloca (i 256)))\n                  (= (bi i64) (l.ptr.to.i64 buf))\n                  (= (s0 i64) (l.sys (sym prctl) (i 0) (i 0) (i 0) (i 0) (i 0)))\n                  (= (s1 i64) (l.sys (sym statx) (i -100) p (i 0) (i 0) bi))\n                  (= (s2 i64) (l.sys (sym seccomp) (i 0) (i 0) (i 0)))\n                  (= (r0 i64) (l.add s0 s1))\n                  (= (out i64) (l.add r0 s2))\n                  (ret out))))";
  const m4bPr = xaAirParseStr(m4bSrc);
  const m4bMod = (al_truthy(head(m4bPr)) ? tail(m4bPr) : null);
  const m4bRes = (
    (m4bMod === null)
      ? xaAirErr("m4b parse")
      : xaBeX64CompileModOpts(m4bMod, fnLblMap, cmod0, null, true)
  );
  const m4bIrs = (al_truthy(xaAirErrP(m4bRes)) ? null : nth(0n, tail(m4bRes)));
  const m4bAlIr = ((m4bIrs === null) ? null : nth(0n, m4bIrs));
  const m4bFlIr = ((m4bIrs === null) ? null : nth(1n, m4bIrs));
  const m4bSyIr = ((m4bIrs === null) ? null : nth(2n, m4bIrs));
  const m4bOk = (
    al_truthy(m4bSysOk)
      ? (
        (!(m4bMod === null))
          ? (
            (!al_truthy(xaAirErrP(m4bRes)))
              ? (
                al_truthy(xaBeX64IrHasOpP(m4bAlIr, 18n))
                  ? (
                    al_truthy(xaBeX64IrHasOpP(m4bAlIr, 14n))
                      ? (
                        al_truthy(head(xaBeX64CheckIrOpts(m4bAlIr, null, 0n, true)))
                          ? (
                            (!(al_truthy(xaBeX64IrHasOpP(m4bFlIr, 18n))))
                              ? (
                                al_truthy(head(xaBeX64CheckIrOpts(m4bFlIr, null, 0n, true)))
                                  ? (
                                    al_truthy(xaBeX64IrHasOpP(m4bSyIr, 53n))
                                      ? head(xaBeX64CheckIrOpts(m4bSyIr, null, 0n, true))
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
  const shFr = [
    sym("x64-frame"),
    null,
    null,
    0n,
    0n,
    0n,
    0n,
    null,
    null,
    new Map(),
    -16n,
    -24n,
    -32n,
    -40n,
    48n,
    48n,
    new Map(),
    null,
    new Map(),
    null,
    0n,
    0n,
    new Map(),
    0n,
    0n,
    new Map()
  ];
  const shVm = mapPut(mapPut(new Map(), "b", 1n), "a", 0n);
  const shLm = mapPut(mapPut(new Map(), 1n, "rax"), 0n, "rcx");
  const shIr = reverse(
    nth(
      0n,
      xaBeX64EmitShift(57n, 57n, "shl", "i64", cons(sym("gpr"), 0n), [sym("var"), "a"], [sym("var"), "b"], shLm, shVm, shFr, new Map(), [null, null, cmod0])
    )
  );
  const shOk = (
    al_truthy(xaBeX64IrHasExactOpP(shIr, [1n, 11n, 0n]))
      ? (
        al_truthy(xaBeX64IrHasExactOpP(shIr, [1n, 0n, 1n]))
          ? xaBeX64IrHasExactOpP(shIr, [1n, 1n, 11n])
          : null
      )
      : null
  );
  const limOk = (
    al_truthy(xaBeX64MvOffOkP(7n))
      ? (
        (!al_truthy(xaBeX64MvOffOkP(8n)))
          ? (
            al_truthy(xaBeX64FpRetCountOkP(8n))
              ? (
                (!al_truthy(xaBeX64FpRetCountOkP(9n)))
                  ? (
                    al_truthy(xaBeX64ExtraArgSlotOkP(1023n, sym("gpr")))
                      ? (
                        (!(al_truthy(xaBeX64ExtraArgSlotOkP(1024n, sym("gpr")))))
                          ? (
                            al_truthy(xaBeX64ExtraArgSlotOkP(1022n, sym("simd")))
                              ? al_bool((!(al_truthy(xaBeX64ExtraArgSlotOkP(1023n, sym("simd"))))))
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
  const sxVm = mapPut(mapPut(mapPut(mapPut(mapPut(mapPut(mapPut(new Map(), "r12", 6n), "sp", 5n), "r13", 4n), "bp", 3n), "v", 2n), "i", 1n), "b", 0n);
  const sxLm = mapPut(mapPut(mapPut(mapPut(mapPut(mapPut(mapPut(new Map(), 6n, "r12"), 5n, "rsp"), 4n, "r13"), 3n, "rbp"), 2n, "rdx"), 1n, "rcx"), 0n, "rax");
  const sxL64 = reverse(
    nth(
      0n,
      xaBeX64EmitLoadx(cons(sym("gpr"), 2n), [
        [sym("imm-type"), "i64"],
        [sym("var"), "b"],
        [sym("var"), "i"],
        [sym("imm-i"), 8n],
        [sym("imm-i"), 0n]
      ], "i64", sxLm, sxVm, shFr, new Map(), [null, null, cmod0])
    )
  );
  const sxL32 = reverse(
    nth(
      0n,
      xaBeX64EmitLoadx(cons(sym("gpr"), 2n), [
        [sym("imm-type"), "i32"],
        [sym("var"), "b"],
        [sym("var"), "i"],
        [sym("imm-i"), 4n],
        [sym("imm-i"), 0n]
      ], "i32", sxLm, sxVm, shFr, new Map(), [null, null, cmod0])
    )
  );
  const sxL8 = reverse(
    nth(
      0n,
      xaBeX64EmitLoadx(cons(sym("gpr"), 2n), [
        [sym("imm-type"), "i8"],
        [sym("var"), "b"],
        [sym("var"), "i"],
        [sym("imm-i"), 1n],
        [sym("imm-i"), 0n]
      ], "i8", sxLm, sxVm, shFr, new Map(), [null, null, cmod0])
    )
  );
  const sxS64 = reverse(
    nth(
      0n,
      xaBeX64EmitStorex([
        [sym("imm-type"), "i64"],
        [sym("var"), "b"],
        [sym("var"), "i"],
        [sym("imm-i"), 8n],
        [sym("imm-i"), 0n],
        [sym("var"), "v"]
      ], new Map(), sxLm, sxVm, shFr, new Map(), [null, null, cmod0])
    )
  );
  const sxS32 = reverse(
    nth(
      0n,
      xaBeX64EmitStorex([
        [sym("imm-type"), "i32"],
        [sym("var"), "b"],
        [sym("var"), "i"],
        [sym("imm-i"), 4n],
        [sym("imm-i"), 0n],
        [sym("var"), "v"]
      ], new Map(), sxLm, sxVm, shFr, new Map(), [null, null, cmod0])
    )
  );
  const sxS8 = reverse(
    nth(
      0n,
      xaBeX64EmitStorex([
        [sym("imm-type"), "i8"],
        [sym("var"), "b"],
        [sym("var"), "i"],
        [sym("imm-i"), 1n],
        [sym("imm-i"), 0n],
        [sym("var"), "v"]
      ], new Map(), sxLm, sxVm, shFr, new Map(), [null, null, cmod0])
    )
  );
  const sxRbp = reverse(
    nth(
      0n,
      xaBeX64EmitLoadx(cons(sym("gpr"), 2n), [
        [sym("imm-type"), "i64"],
        [sym("var"), "bp"],
        [sym("var"), "i"],
        [sym("imm-i"), 8n],
        [sym("imm-i"), 0n]
      ], "i64", sxLm, sxVm, shFr, new Map(), [null, null, cmod0])
    )
  );
  const sxR13 = reverse(
    nth(
      0n,
      xaBeX64EmitLoadx(cons(sym("gpr"), 2n), [
        [sym("imm-type"), "i64"],
        [sym("var"), "r13"],
        [sym("var"), "i"],
        [sym("imm-i"), 8n],
        [sym("imm-i"), 0n]
      ], "i64", sxLm, sxVm, shFr, new Map(), [null, null, cmod0])
    )
  );
  const sxRsp = reverse(
    nth(
      0n,
      xaBeX64EmitLoadx(cons(sym("gpr"), 2n), [
        [sym("imm-type"), "i64"],
        [sym("var"), "b"],
        [sym("var"), "sp"],
        [sym("imm-i"), 8n],
        [sym("imm-i"), 0n]
      ], "i64", sxLm, sxVm, shFr, new Map(), [null, null, cmod0])
    )
  );
  const sxR12 = reverse(
    nth(
      0n,
      xaBeX64EmitLoadx(cons(sym("gpr"), 2n), [
        [sym("imm-type"), "i64"],
        [sym("var"), "b"],
        [sym("var"), "r12"],
        [sym("imm-i"), 8n],
        [sym("imm-i"), 0n]
      ], "i64", sxLm, sxVm, shFr, new Map(), [null, null, cmod0])
    )
  );
  const sxD16 = reverse(
    nth(
      0n,
      xaBeX64EmitLoadx(cons(sym("gpr"), 2n), [
        [sym("imm-type"), "i64"],
        [sym("var"), "b"],
        [sym("var"), "i"],
        [sym("imm-i"), 8n],
        [sym("imm-i"), 16n]
      ], "i64", sxLm, sxVm, shFr, new Map(), [null, null, cmod0])
    )
  );
  const sxSd16 = reverse(
    nth(
      0n,
      xaBeX64EmitStorex([
        [sym("imm-type"), "i64"],
        [sym("var"), "b"],
        [sym("var"), "i"],
        [sym("imm-i"), 8n],
        [sym("imm-i"), 16n],
        [sym("var"), "v"]
      ], new Map(), sxLm, sxVm, shFr, new Map(), [null, null, cmod0])
    )
  );
  const sxOk = (
    al_truthy(xaBeX64IrHasExactOpP(sxL64, [44n, 2n, 0n, 1n]))
      ? (
        (xaListLen(sxL64) === 1n)
          ? (
            al_truthy(xaBeX64IrHasExactOpP(sxL32, [120n, 2n, 0n, 1n]))
              ? (
                (xaBeX64IrCountOp(sxL32, 34n, 0n) === 0n)
                  ? (
                    (xaBeX64IrCountOp(sxL32, 36n, 0n) === 0n)
                      ? (
                        al_truthy(xaBeX64IrHasExactOpP(sxL8, [40n, 2n, 0n, 1n]))
                          ? (
                            al_truthy(xaBeX64IrHasExactOpP(sxS64, [45n, 0n, 1n, 2n]))
                              ? (
                                (xaListLen(sxS64) === 1n)
                                  ? (
                                    al_truthy(xaBeX64IrHasExactOpP(sxS32, [43n, 0n, 1n, 2n]))
                                      ? (
                                        (xaListLen(sxS32) === 1n)
                                          ? (
                                            al_truthy(xaBeX64IrHasExactOpP(sxS8, [41n, 0n, 1n, 2n]))
                                              ? (
                                                (xaListLen(sxS8) === 1n)
                                                  ? (
                                                    al_truthy(xaBeX64IrHasExactOpP(sxRbp, [44n, 2n, 5n, 1n]))
                                                      ? (
                                                        al_truthy(xaBeX64IrHasExactOpP(sxR13, [44n, 2n, 13n, 1n]))
                                                          ? (
                                                            (!(al_truthy(xaBeX64IrHasOpP(sxRsp, 44n))))
                                                              ? (
                                                                al_truthy(xaBeX64IrHasOpP(sxRsp, 34n))
                                                                  ? (
                                                                    (!(al_truthy(xaBeX64IrHasOpP(sxR12, 44n))))
                                                                      ? (
                                                                        al_truthy(xaBeX64IrHasOpP(sxR12, 34n))
                                                                          ? (
                                                                            al_truthy(xaBeX64IrHasExactOpP(sxD16, [44n, 2n, 0n, 1n, 16n]))
                                                                              ? (
                                                                                al_truthy(xaBeX64IrHasExactOpP(sxSd16, [45n, 0n, 1n, 2n, 16n]))
                                                                                  ? (
                                                                                    al_truthy(head(xaBeX64CheckIrOpts(cons([0n, "xfn_sx"], xaAppendFast(sxRbp, [[21n]])), null, 0n, true)))
                                                                                      ? head(xaBeX64CheckIrOpts(cons([0n, "xfn_sx"], xaAppendFast(sxR13, [[21n]])), null, 0n, true))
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
          )
          : null
      )
      : null
  );
  const r3NogcOk = (
    al_bool((nth(3n, xaBeX64RtAbi("rt_b_lt")) === null)) &&
    (
      al_bool((nth(3n, xaBeX64RtAbi("rt_b_gt")) === null)) &&
      (
        al_bool((nth(3n, xaBeX64RtAbi("rt_b_le")) === null)) &&
        (
          al_bool((nth(3n, xaBeX64RtAbi("rt_b_ge")) === null)) &&
          (
            al_bool((nth(3n, xaBeX64RtAbi("rt_b_num_eq")) === null)) &&
            (
              al_bool((nth(3n, xaBeX64RtAbi("rt_b_nth")) === null)) &&
              (
                al_bool((nth(3n, xaBeX64RtAbi("rt_f64_both")) === null)) &&
                (
                  al_bool((nth(3n, xaBeX64RtAbi("rt_big_cmp_abs")) === null)) &&
                  (
                    al_bool((nth(3n, xaBeX64RtAbi("rt_el_core")) === null)) &&
                    (
                      al_bool((nth(3n, xaBeX64RtAbi("rt_ryu_ent_mv")) === null)) &&
                      (
                        al_equal(nth(3n, xaBeX64RtAbi("rt_b_int")), true) &&
                        (
                          al_equal(nth(3n, xaBeX64RtAbi("rt_b_f64_to_int")), true) &&
                          (
                            al_equal(nth(3n, xaBeX64RtAbi("rt_b_string_to_number")), true) &&
                            (
                              al_equal(nth(3n, xaBeX64RtAbi("rt_b_string_ref")), true) &&
                              al_equal(nth(3n, xaBeX64RtAbi("rt_b_elt")), true)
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
  const r3Src = "(air-module r3_mod\n              (func r3_clz_leaf ((x i64)) -> (i64)\n                (attrs (effects) (caps))\n                (block entry ((x i64))\n                  (= (z i64) (l.clz x))\n                  (ret z)))\n              (func r3_sel_leaf ((c b1) (a i64) (b i64)) -> (i64)\n                (attrs (effects) (caps))\n                (block entry ((c b1) (a i64) (b i64))\n                  (= (s i64) (l.select c a b))\n                  (ret s)))\n              (func r3_load_leaf ((p ptr)) -> (i64)\n                (attrs (effects read) (caps))\n                (block entry ((p ptr))\n                  (= (v i64) (l.load (type i64) p (i 8)))\n                  (= (w i64) (l.shl v (i 2)))\n                  (ret w)))\n              (func r3_bswap_fallback ((x i64)) -> (i64)\n                (attrs (effects) (caps))\n                (block entry ((x i64))\n                  (= (y i64) (l.bswap x))\n                  (ret y)))\n              (func r3_mem_ops ((d ptr) (s ptr) (n i64)) -> (i64)\n                (attrs (effects read write) (caps))\n                (block entry ((d ptr) (s ptr) (n i64))\n                  (l.memset d (i 65) n)\n                  (l.memcpy d s n)\n                  (ret n))))";
  const r3Pr = xaAirParseStr(r3Src);
  const r3Mod = (al_truthy(head(r3Pr)) ? tail(r3Pr) : null);
  const r3FnMap = (() => {
    const m = new Map();
    const m_2 = mapPut(m, "r3_clz_leaf", ["xfn_r3_clz", "xclo_r3_clz", 1n]);
    const m_3 = mapPut(m_2, "r3_sel_leaf", ["xfn_r3_sel", "xclo_r3_sel", 3n]);
    const m_4 = mapPut(m_3, "r3_load_leaf", ["xfn_r3_load", "xclo_r3_load", 1n]);
    const m_5 = mapPut(m_4, "r3_bswap_fallback", ["xfn_r3_bswap", "xclo_r3_bswap", 1n]);
    const m_6 = mapPut(m_5, "r3_mem_ops", ["xfn_r3_mem", "xclo_r3_mem", 3n]);
    return m_6;
  })();
  const r3Res = ((r3Mod === null) ? xaAirErr("r3 parse") : xaBeX64CompileMod(r3Mod, r3FnMap, cmod0, null));
  const r3Irs = (al_truthy(xaAirErrP(r3Res)) ? null : nth(0n, tail(r3Res)));
  const r3ClzIr = ((r3Irs === null) ? null : nth(0n, r3Irs));
  const r3SelIr = ((r3Irs === null) ? null : nth(1n, r3Irs));
  const r3LoadIr = ((r3Irs === null) ? null : nth(2n, r3Irs));
  const r3BswIr = ((r3Irs === null) ? null : nth(3n, r3Irs));
  const r3MemIr = ((r3Irs === null) ? null : nth(4n, r3Irs));
  const selVm = mapPut(mapPut(mapPut(new Map(), "f", 2n), "t", 1n), "c", 0n);
  const selLmC = mapPut(mapPut(mapPut(new Map(), 2n, "rdx"), 1n, "rcx"), 0n, "rax");
  const selCAlias = reverse(
    nth(
      0n,
      xaBeX64EmitSelect(cons(sym("gpr"), 0n), [sym("var"), "c"], [sym("var"), "t"], [sym("imm-i"), 9n], selLmC, selVm, shFr, new Map(), [null, null, cmod0])
    )
  );
  const selTAlias = reverse(
    nth(
      0n,
      xaBeX64EmitSelect(cons(sym("gpr"), 1n), [sym("var"), "c"], [sym("var"), "t"], [sym("imm-i"), 9n], selLmC, selVm, shFr, new Map(), [null, null, cmod0])
    )
  );
  const selFAlias = reverse(
    nth(
      0n,
      xaBeX64EmitSelect(cons(sym("gpr"), 2n), [sym("var"), "c"], [sym("imm-i"), 4n], [sym("var"), "f"], selLmC, selVm, shFr, new Map(), [null, null, cmod0])
    )
  );
  const selStrC = reverse(
    nth(
      0n,
      xaBeX64EmitSelect(cons(sym("gpr"), 0n), [sym("var"), "c"], [sym("imm-str"), "hi"], [sym("imm-nil")], selLmC, selVm, shFr, new Map(), [null, null, cmod0])
    )
  );
  const clzAlias = reverse(
    nth(
      0n,
      xaBeX64EmitClzClean(cons(sym("gpr"), 0n), [sym("var"), "c"], selLmC, selVm, shFr, new Map(), [null, null, cmod0])
    )
  );
  const r3Ok = (
    al_truthy(r3NogcOk)
      ? (
        (!(r3Mod === null))
          ? (
            (!al_truthy(xaAirErrP(r3Res)))
              ? (
                al_truthy(xaBeX64CheckAllFnsIr(r3Irs, xaAirModFuncs(r3Mod)))
                  ? (
                    al_truthy(xaBeX64IrHasOpP(r3ClzIr, 139n))
                      ? (
                        al_truthy(xaBeX64IrHasOpP(r3ClzIr, 33n))
                          ? (
                            (!(al_truthy(xaBeX64IrHasOpP(r3ClzIr, 18n))))
                              ? (
                                al_truthy(xaBeX64IrHasExactOpP(clzAlias, [1n, 11n, 0n]))
                                  ? (
                                    al_truthy(xaBeX64IrHasExactOpP(clzAlias, [4n, 0n, 127n]))
                                      ? (
                                        al_truthy(xaBeX64IrHasExactOpP(clzAlias, [139n, 11n, 11n]))
                                          ? (
                                            al_truthy(xaBeX64IrHasExactOpP(clzAlias, [76n, "ne", 0n, 11n]))
                                              ? (
                                                al_truthy(xaBeX64IrHasExactOpP(r3MemIr, [4n, 0n, 72340172838076673n]))
                                                  ? (
                                                    al_truthy(xaBeX64IrHasOpP(r3MemIr, 37n))
                                                      ? (
                                                        al_truthy(xaBeX64IrHasExactOpP(r3MemIr, [3n, 7n, 0n, 0n]))
                                                          ? (
                                                            al_truthy(xaBeX64IrHasOpP(r3MemIr, 39n))
                                                              ? (
                                                                al_truthy(xaBeX64IrHasOpP(r3MemIr, 55n))
                                                                  ? (
                                                                    al_truthy(xaBeX64IrHasOpP(r3MemIr, 54n))
                                                                      ? (
                                                                        al_truthy(xaBeX64IrHasOpP(r3SelIr, 76n))
                                                                          ? (
                                                                            (xaBeX64IrCountOp(r3SelIr, 5n, 0n) === 1n)
                                                                              ? (
                                                                                (!(al_truthy(xaBeX64IrHasOpP(r3SelIr, 7n))))
                                                                                  ? (
                                                                                    (!(al_truthy(xaBeX64IrHasOpP(r3SelIr, 18n))))
                                                                                      ? (
                                                                                        al_truthy(xaBeX64IrHasExactOpP(selCAlias, [28n, 0n, 0n]))
                                                                                          ? (
                                                                                            al_truthy(xaBeX64IrHasExactOpP(selCAlias, [76n, "ne", 0n, 1n]))
                                                                                              ? (
                                                                                                al_truthy(xaBeX64IrHasExactOpP(selTAlias, [76n, "e", 1n, 11n]))
                                                                                                  ? (
                                                                                                    al_truthy(xaBeX64IrHasExactOpP(selFAlias, [76n, "ne", 2n, 11n]))
                                                                                                      ? (
                                                                                                        al_truthy(xaBeX64IrHasOpP(selStrC, 5n))
                                                                                                          ? ((!(al_truthy(xaBeX64IrHasOpP(r3LoadIr, 18n)))) ? xaBeX64IrHasOpP(r3BswIr, 18n) : null)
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
  const r4eSrc = "(air-module r4e_mod\n              (func r4e_mcp_imm ((d ptr) (s ptr)) -> (i64)\n                (attrs (effects read write) (caps))\n                (block entry ((d ptr) (s ptr))\n                  (l.memcpy d s (i 15))\n                  (ret (i 15))))\n              (func r4e_call_clo_fast ((c val) (a val)) -> (val)\n                (attrs (effects read write alloc move hp trap div sync) (caps dyn))\n                (block entry ((c val) (a val))\n                  (= (r val) (call.clo c c a))\n                  (ret r))))";
  const r4ePr = xaAirParseStr(r4eSrc);
  const r4eMod = (al_truthy(head(r4ePr)) ? tail(r4ePr) : null);
  const r4eRes = ((r4eMod === null) ? xaAirErr("r4e parse") : xaBeX64CompileMod(r4eMod, new Map(), cmod0, null));
  const r4eIrs = (al_truthy(xaAirErrP(r4eRes)) ? null : nth(0n, tail(r4eRes)));
  const r4eMcpIr = ((r4eIrs === null) ? null : nth(0n, r4eIrs));
  const r4eCloIr = ((r4eIrs === null) ? null : nth(1n, r4eIrs));
  const r4eOk = (
    (!(r4eMod === null))
      ? (
        (!al_truthy(xaAirErrP(r4eRes)))
          ? (
            al_truthy(xaBeX64CheckAllFnsIr(r4eIrs, xaAirModFuncs(r4eMod)))
              ? (
                (!(al_truthy(xaBeX64IrHasOpP(r4eMcpIr, 55n))))
                  ? (
                    (!(al_truthy(xaBeX64IrHasOpP(r4eMcpIr, 54n))))
                      ? (
                        al_truthy(xaBeX64IrHasOpP(r4eMcpIr, 2n))
                          ? (
                            al_truthy(xaBeX64IrHasOpP(r4eMcpIr, 3n))
                              ? (
                                al_truthy(xaBeX64IrHasOpP(r4eMcpIr, 135n))
                                  ? (
                                    al_truthy(xaBeX64IrHasOpP(r4eMcpIr, 136n))
                                      ? (
                                        al_truthy(xaBeX64IrHasOpP(r4eMcpIr, 38n))
                                          ? (
                                            al_truthy(xaBeX64IrHasOpP(r4eMcpIr, 39n))
                                              ? (
                                                al_truthy(xaBeX64IrHasCmpImmP(r3MemIr, 64n))
                                                  ? (
                                                    al_truthy(xaBeX64IrHasOpP(r3MemIr, 38n))
                                                      ? (
                                                        al_truthy(xaBeX64IrHasExactOpP(r4eCloIr, [59n, 11n]))
                                                          ? xaBeX64IrHasExactOpP(r4eCloIr, [9n, "rt_call_clo"])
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
                  )
                  : null
              )
              : null
          )
          : null
      )
      : null
  );
  const abiF64str = xaBeX64RtAbi("rt_f64_to_str_raw");
  const r5Src = "(air-module r5_mod\n              (func r5_ops ((p ptr) (x i64) (y i64)) -> (i64)\n                (attrs (effects read write div) (caps))\n                (block entry ((p ptr) (x i64) (y i64))\n                  (l.store (type i64) p (i 8) (i 0))\n                  (= (w16 i16) (l.load (type i16) p (i 16)))\n                  (l.store (type i16) p (i 16) w16)\n                  (= (w32 i32) (l.trunc x))\n                  (= (w32e i64) (l.sext w32))\n                  (= (m5 i64) (l.mul x (i 5)))\n                  (= (a3 i64) (l.add y w32e))\n                  (= (negp b1) (l.lt x (i 0)))\n                  (= (neg64 i64) (l.zext negp))\n                  (= (s0 i64) (l.add m5 a3))\n                  (= (s1 i64) (l.add s0 neg64))\n                  (jump (loop_hdr s1)))\n                (block loop_hdr ((k i64)) (attrs loop-header)\n                  (= (k1 i64) (l.sub k (i 1)))\n                  (= (done b1) (l.eq k1 (i 0)))\n                  (br done (exit_b k1) (loop_hdr k1)))\n                (block exit_b ((res i64))\n                  (ret res)))\n              (func r5_f64_str ((f f64)) -> (val)\n                (attrs (effects read write alloc move hp trap div) (caps))\n                (block entry ((f f64))\n                  (= (s val) (call.rt (sym rt_f64_to_str_raw) f))\n                  (ret s)))\n              (func r5_cret ((a0 val) (a1 val)) -> (val)\n                (attrs (effects read write move hp trap noreturn) (caps))\n                (block entry ((a0 val) (a1 val))\n                  (h.catch-ret a0 a1))))";
  const r5Pr = xaAirParseStr(r5Src);
  const r5Mod = (al_truthy(head(r5Pr)) ? tail(r5Pr) : null);
  const r5Res = ((r5Mod === null) ? xaAirErr("r5 parse") : xaBeX64CompileMod(r5Mod, new Map(), cmod0, null));
  const r5Irs = (al_truthy(xaAirErrP(r5Res)) ? null : nth(0n, tail(r5Res)));
  const r5OpsIr = ((r5Irs === null) ? null : nth(0n, r5Irs));
  const r5F64Ir = ((r5Irs === null) ? null : nth(1n, r5Irs));
  const r5CrIr = ((r5Irs === null) ? null : nth(2n, r5Irs));
  const tcAuwIdx = xaBeX64IrIndexExact(r5CrIr, [9n, "rt_arena_unwind_to"], 0n);
  const tcMvcIdx = xaBeX64IrIndexExact(r5CrIr, [71n, 216n, 11n], 0n);
  const tcMvmIdx = xaBeX64IrIndexExact(r5CrIr, [71n, 224n, 10n], 0n);
  const wbOnlyPr = xaAirParseStr("(air-module wb_only_x64\n                (func wb ((p val) (v val)) -> (val)\n                  (attrs (effects write) (caps))\n                  (block entry ((p val) (v val))\n                    (l.store.wb (type val) p (i 7) v)\n                    (ret p))))");
  const wbOnlyRefs = (al_truthy(head(wbOnlyPr)) ? xaAirRtShakeScanModFns(xaAirModFuncs(tail(wbOnlyPr)), null) : null);
  const r5Cmp0 = reverse(
    nth(
      0n,
      xaBeX64EmitCmpB1("l", cons(sym("gpr"), 0n), [sym("var"), "b"], [sym("imm-i"), 0n], sxLm, sxVm, shFr, new Map(), [null, null, cmod0])
    )
  );
  const r5Ok = (
    al_equal(nth(1n, abiF64str), 1n)
      ? (
        (nth(2n, abiF64str) === null)
          ? (
            al_equal(nth(3n, abiF64str), true)
              ? (
                (!(r5Mod === null))
                  ? (
                    (!al_truthy(xaAirErrP(r5Res)))
                      ? (
                        al_truthy(xaBeX64CheckAllFnsIr(r5Irs, xaAirModFuncs(r5Mod)))
                          ? (
                            (tcAuwIdx >= 0n)
                              ? (
                                (tcAuwIdx < tcMvcIdx)
                                  ? (
                                    (tcAuwIdx < tcMvmIdx)
                                      ? (
                                        al_truthy(xaAirRtInListP("rt_rem_slot", wbOnlyRefs))
                                          ? (
                                            al_truthy(xaBeX64IrHasExactOpP(r5Cmp0, [28n, 0n, 0n]))
                                              ? (
                                                al_truthy(xaBeX64IrHasExactOpP(r5Cmp0, [140n, "s", 0n]))
                                                  ? (
                                                    al_truthy(xaBeX64IrHasExactOpP(r5Cmp0, [141n, 0n]))
                                                      ? (
                                                        al_truthy(xaBeX64IrHasOpP(r5OpsIr, 140n))
                                                          ? (
                                                            al_truthy(xaBeX64IrHasOpP(r5OpsIr, 141n))
                                                              ? (
                                                                (!(al_truthy(xaBeX64IrHasOpP(r5OpsIr, 31n))))
                                                                  ? (
                                                                    al_truthy(xaBeX64IrHasOpP(r5OpsIr, 142n))
                                                                      ? (
                                                                        al_truthy(xaBeX64IrHasOpP(r5OpsIr, 143n))
                                                                          ? (
                                                                            al_truthy(xaBeX64IrHasOpP(r5OpsIr, 144n))
                                                                              ? (
                                                                                al_truthy(xaBeX64IrHasOpP(r5OpsIr, 145n))
                                                                                  ? (
                                                                                    al_truthy(xaBeX64IrHasOpP(r5OpsIr, 148n))
                                                                                      ? (
                                                                                        al_truthy(xaBeX64IrHasExactOpP(r5OpsIr, [150n, 224n, 0n]))
                                                                                          ? (
                                                                                            al_truthy(xaBeX64IrHasOpP(r5OpsIr, 51n))
                                                                                              ? (
                                                                                                al_truthy(xaBeX64IrHasExactOpP(r5F64Ir, [9n, "rt_f64_to_str_raw"]))
                                                                                                  ? (
                                                                                                    (!(al_truthy(xaBeX64IrHasOpP(r5F64Ir, 80n))))
                                                                                                      ? xaBeX64IrHasExactOpP(r5F64Ir, [150n, 224n, 0n])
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
  const bjPr = xaAirParseStr("(air-module bj_mod (attrs privileged)\n                     (func bj_bug ((a i64) (b i64)) -> (i64)\n                       (attrs (effects div) (caps))\n                       (block entry ((a i64) (b i64))\n                         (= (c b1) (l.lt a b))\n                         (jump (j c)))\n                       (block j ((p b1))\n                         (br p (exit c) (retry)))\n                       (block retry ()\n                         (= (t1 b1) (l.eq a a))\n                         (jump (j t1)))\n                       (block exit ((res b1))\n                         (= (z i64) (l.zext res))\n                         (ret z))))");
  const bjMod = (
    al_truthy(head(bjPr))
      ? tail(bjPr)
      : (() => { throw new Error(("bj parse: " + tail(bjPr))); })()
  );
  const bjFmap = mapPut(new Map(), "bj_bug", ["xfn_bj_bug", "xclo_bj_bug", 2n]);
  const bjRes = xaBeX64CompileModOpts(bjMod, bjFmap, cmod0, null, true);
  const bjIr = (al_truthy(xaAirErrP(bjRes)) ? null : nth(0n, nth(0n, tail(bjRes))));
  const biAndOk = al_bool((xaBeX64AndTestInfo(xaAirMkInst([["t", "i64"]], "l.and", [[sym("var"), "x"], [sym("imm-i"), 7n]], null, null, null), xaAirMkInst(
    [["c", "b1"]],
    "l.eq",
    [[sym("var"), "t"], [sym("imm-i"), -9223372036854775808n]],
    null,
    null,
    null
  ), mapPut(new Map(), "t", 1n), new Map(), new Map(), null) === null));
  const biBjOk = al_bool((xaBeX64BoolJoinInfo([
    sym("air-blk"),
    1n,
    "j",
    [["p", "i64", null]],
    xaAirListToVec(
      [
        xaAirMkInst(
          [["q", "b1"]],
          "l.eq",
          [[sym("var"), "p"], [sym("imm-i"), -9223372036854775808n]],
          null,
          null,
          null
        )
      ]
    ),
    xaAirMkTerm(
      sym("br"),
      [[sym("var"), "q"], [sym("blk-ref"), "t", null], [sym("blk-ref"), "f", null]],
      null,
      null
    ),
    null
  ], 1n, mapPut(mapPut(new Map(), "q", 1n), "p", 1n)) === null));
  const flPeep = xaBeX64PeepRun([[23n, 0n, 1n], [28n, 0n, 0n], [5n, "e", 10n], [10n, 3n, 0n], [0n, 10n], [76n, "o", 2n, 1n]], cons(mapPut(new Map(), 10n, true), new Map()), -1000000000n, true, null, null, null, null, null);
  const liveFlags = [[22n, 2n, 3n], [4n, 8n, 0n], [7n, 10n], [0n, 9n], [21n], [0n, 10n], [76n, "b", 8n, 9n]];
  const zeroLive = xaBeX64PeepRun(liveFlags, xaBeX64PeepLabelInfo(liveFlags, new Map(), new Map()), -1000000000n, null, null, null, null, null, null);
  const jumpDead = [[4n, 8n, 0n], [7n, 10n], [0n, 9n], [21n], [0n, 10n], [22n, 2n, 3n], [21n]];
  const zeroJump = xaBeX64PeepRun(jumpDead, xaBeX64PeepLabelInfo(jumpDead, new Map(), new Map()), -1000000000n, null, null, null, null, null, null);
  const zeroDead = xaBeX64PeepRun([[4n, 8n, 0n], [1n, 3n, 2n], [28n, 8n, 8n], [21n]], cons(new Map(), new Map()), -1000000000n, null, null, null, null, null, null);
  const removedSink = [
    [10n, 7n, 0n],
    [4n, 11n, 0n],
    [1n, 8n, 9n],
    [1n, 10n, 12n],
    [32n, 6n, 0n],
    [5n, "e", 9n],
    [4n, 0n, 7n],
    [0n, 9n],
    [21n]
  ];
  const zeroThroughO2 = xaPeepholeO2(xaBeX64PeepRun(removedSink, xaBeX64PeepLabelInfo(removedSink, new Map(), new Map()), -1000000000n, null, null, null, null, null, null));
  const testAfterNop = [[32n, 6n, 0n], [28n, 6n, 6n], [5n, "e", 9n], [4n, 0n, 1n], [0n, 9n], [21n]];
  const testThroughO2 = xaPeepholeO2(xaBeX64PeepRun(testAfterNop, cons(new Map(), new Map()), -1000000000n, null, null, null, null, null, null));
  const testO2Tail = [[5n, "e", 9n], [4n, 0n, 1n], [0n, 9n], [21n]];
  const leaCopy = xaBeX64PeepRun([[14n, 11n, 2n, 8n], [1n, 2n, 11n], [14n, 11n, 2n, 8n], [21n]], cons(new Map(), new Map()), -1000000000n, null, null, null, null, null, null);
  const leaLive = [[14n, 11n, 2n, 8n], [1n, 2n, 11n], [14n, 11n, 11n, 8n], [21n]];
  const pInv = xaBeX64PeepRun([[5n, "e", 10n], [7n, 20n], [51n], [0n, 9n], [0n, 10n], [7n, 11n], [0n, 11n], [0n, 20n]], cons(mapPut(mapPut(mapPut(new Map(), 20n, true), 11n, true), 10n, true), new Map()), -1000000000n, true, null, null, null, null, null);
  const pDmv = xaBeX64PeepRun([[1n, 3n, 11n], [1n, 3n, 10n], [4n, 1n, 0n], [51n], [0n, 10n], [14n, 2n, 3n, 8n], [22n, 2n, 1n]], cons(mapPut(new Map(), 10n, true), new Map()), -1000000000n, true, null, null, null, null, null);
  const pAdd = xaBeX64PeepRun([[11n, 0n, 16n], [11n, 0n, 7n], [1n, 1n, 3n], [12n, 1n, 5n], [2n, 1n, 1n, 16n], [21n]], cons(new Map(), new Map()), -1000000000n, true, null, null, null, null, null);
  const sxSpVm = mapPut(mapPut(mapPut(new Map(), "v", 2n), "i", 1n), "b", 0n);
  const sxSpLm = mapPut(mapPut(mapPut(new Map(), 2n, "rdx"), 1n, [sym("raw-slot"), 0n]), 0n, "rax");
  const sxSpFr = [
    sym("x64-frame"),
    null,
    null,
    0n,
    0n,
    0n,
    0n,
    null,
    null,
    mapPut(new Map(), 0n, -16n),
    -32n,
    -48n,
    -64n,
    -80n,
    96n,
    96n,
    new Map(),
    null,
    new Map(),
    null,
    0n,
    0n,
    new Map(),
    0n,
    0n,
    new Map()
  ];
  const sxSpSt = reverse(
    nth(
      0n,
      xaBeX64EmitStorex([
        [sym("imm-type"), "i32"],
        [sym("var"), "b"],
        [sym("var"), "i"],
        [sym("imm-i"), 4n],
        [sym("imm-i"), 16n],
        [sym("var"), "v"]
      ], new Map(), sxSpLm, sxSpVm, sxSpFr, new Map(), [null, null, cmod0])
    )
  );
  const sxSpLd = reverse(
    nth(
      0n,
      xaBeX64EmitLoadx(cons(sym("gpr"), 2n), [
        [sym("imm-type"), "i64"],
        [sym("var"), "b"],
        [sym("var"), "i"],
        [sym("imm-i"), 8n],
        [sym("imm-i"), 16n]
      ], "i64", sxSpLm, sxSpVm, sxSpFr, new Map(), [null, null, cmod0])
    )
  );
  const advOk = (
    (!al_truthy(xaAirErrP(bjRes)))
      ? (
        al_truthy(xaBeX64IrHasOpP(bjIr, 140n))
          ? (
            al_truthy(biAndOk)
              ? (
                al_truthy(biBjOk)
                  ? (
                    al_equal(zeroLive, liveFlags)
                      ? (
                        al_equal(zeroJump, cons([163n, 8n, 8n], tail(jumpDead)))
                          ? (
                            al_equal(zeroDead, [[163n, 8n, 8n], [1n, 3n, 2n], [28n, 8n, 8n], [21n]])
                              ? (
                                al_truthy(xaBeX64IrHasExactOpP(zeroThroughO2, [32n, 6n, 0n]))
                                  ? (
                                    al_truthy(al_or(
                                      xaBeX64IrHasExactOpP(zeroThroughO2, [4n, 11n, 0n]),
                                      () => xaBeX64IrHasExactOpP(zeroThroughO2, [163n, 11n, 11n])
                                    ))
                                      ? (
                                        (al_equal(testThroughO2, cons([32n, 6n, 0n], testO2Tail)) ||
                                          al_equal(testThroughO2, cons([28n, 6n, 6n], testO2Tail)) ||
                                          al_equal(testThroughO2, cons([32n, 6n, 0n], cons([28n, 6n, 6n], testO2Tail))))
                                          ? (
                                            al_equal(leaCopy, [[14n, 2n, 2n, 8n], [14n, 11n, 2n, 8n], [21n]])
                                              ? (
                                                al_equal(leaLive, xaBeX64PeepRun(leaLive, cons(new Map(), new Map()), -1000000000n, null, null, null, null, null, null))
                                                  ? (
                                                    al_truthy(xaBeX64IrHasExactOpP(flPeep, [28n, 0n, 0n]))
                                                      ? (
                                                        al_truthy(xaBeX64IrHasExactOpP(pInv, [5n, "ne", 20n]))
                                                          ? (
                                                            (!(al_truthy(xaBeX64IrHasOpP(pInv, 7n))))
                                                              ? (
                                                                (!(al_truthy(xaBeX64IrHasExactOpP(pDmv, [1n, 3n, 11n]))))
                                                                  ? (
                                                                    al_truthy(xaBeX64IrHasExactOpP(pDmv, [163n, 1n, 1n]))
                                                                      ? (
                                                                        al_truthy(xaBeX64IrHasExactOpP(pAdd, [11n, 0n, 23n]))
                                                                          ? (
                                                                            al_truthy(xaBeX64IrHasExactOpP(pAdd, [2n, 1n, 3n, 11n]))
                                                                              ? (
                                                                                al_truthy(xaBeX64IrHasExactOpP(sxSpSt, [2n, 11n, 5n, -16n]))
                                                                                  ? (
                                                                                    al_truthy(xaBeX64IrHasExactOpP(sxSpSt, [43n, 0n, 11n, 2n, 16n]))
                                                                                      ? (
                                                                                        (xaListLen(sxSpSt) === 2n)
                                                                                          ? (
                                                                                            al_truthy(xaBeX64IrHasExactOpP(sxSpLd, [2n, 11n, 5n, -16n]))
                                                                                              ? (
                                                                                                al_truthy(xaBeX64IrHasExactOpP(sxSpLd, [44n, 2n, 0n, 11n, 16n]))
                                                                                                  ? al_bool((xaListLen(sxSpLd) === 2n))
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
  const p2Src = "(air-module p2_opt_mod (attrs privileged)\n              (func p2_cmp_sel ((x i64)) -> (i64)\n                (attrs (effects) (caps))\n                (block entry ((x i64))\n                  (= (c b1) (l.ult x (i 4)))\n                  (= (r i64) (l.select c x (i 4)))\n                  (ret r)))\n              (func p2_sib_ld ((b ptr) (i i64)) -> (i64)\n                (attrs (effects read) (caps))\n                (block entry ((b ptr) (i i64))\n                  (= (s i64) (l.shl i (i 3)))\n                  (= (p ptr) (l.ptr.add b s))\n                  (= (v i64) (l.load (type i64) p (i 0)))\n                  (ret v)))\n              (func p2_neg ((x i64)) -> (i64)\n                (attrs (effects) (caps))\n                (block entry ((x i64))\n                  (= (r i64) (l.sub (i 0) x))\n                  (ret r))))";
  const p2Pr = xaAirParseStr(p2Src);
  const p2Mod = (al_truthy(head(p2Pr)) ? tail(p2Pr) : null);
  const p2Res = (
    (p2Mod === null)
      ? xaAirErr("p2 parse")
      : xaBeX64CompileModOpts(p2Mod, new Map(), cmod0, null, true)
  );
  const p2Irs = (al_truthy(xaAirErrP(p2Res)) ? null : nth(0n, tail(p2Res)));
  const p2Cs = ((p2Irs === null) ? null : nth(0n, p2Irs));
  const p2Sl = ((p2Irs === null) ? null : nth(1n, p2Irs));
  const p2Ng = ((p2Irs === null) ? null : nth(2n, p2Irs));
  const p2DupCmp = xaBeX64PeepRun([
    [10n, 0n, 10n],
    [5n, "g", 1n],
    [10n, 0n, 10n],
    [5n, "e", 2n],
    [21n],
    [0n, 1n],
    [21n],
    [0n, 2n],
    [21n]
  ], cons(mapPut(mapPut(new Map(), 1n, true), 2n, true), new Map()), -1000000000n, null, null, null, null, null, null);
  const p2Lr = xaBeX64PeepRun([[15n, 0n, "g_sym"], [2n, 0n, 0n, 0n], [148n, 1n, 2n, 3n, 3n, 0n], [2n, 1n, 1n, 8n], [21n]], cons(new Map(), new Map()), -1000000000n, null, null, null, null, null, null);
  const p2Lv = xaBeX64LivenessOpt([
    [0n, "xfn_lv"],
    [1n, 8n, 7n],
    [10n, 7n, 4n],
    [140n, "b", 9n],
    [141n, 9n],
    [28n, 9n, 9n],
    [5n, "ne", 1n],
    [14n, 10n, 7n, 8n],
    [1n, 0n, 10n],
    [21n],
    [0n, 1n],
    [4n, 0n, 0n],
    [21n]
  ]);
  const p2FwdIr = xaBeX64Peephole([
    [0n, "xfn_fwd"],
    [1n, 1n, 7n],
    [10n, 6n, 0n],
    [5n, "e", 10n],
    [10n, 6n, 1n],
    [5n, "e", 10n],
    [4n, 0n, 1n],
    [21n],
    [0n, 10n],
    [10n, 1n, 7n],
    [1n, 0n, 1n],
    [21n]
  ], sxSpFr, null, null);
  const p2LoopIr = xaBeX64Peephole([
    [0n, "xfn_lp"],
    [1n, 1n, 7n],
    [0n, 20n],
    [10n, 1n, 0n],
    [5n, "e", 21n],
    [12n, 1n, 1n],
    [7n, 20n],
    [0n, 21n],
    [1n, 0n, 1n],
    [21n]
  ], sxSpFr, null, null);
  const p2DblMov = xaBeX64Peephole([[0n, "xfn_dm"], [1n, 8n, 9n], [3n, 6n, 0n, 8n], [1n, 8n, 7n], [23n, 8n, 8n], [1n, 0n, 8n], [21n]], sxSpFr, null, null);
  const p2DblLea = xaBeX64Peephole([
    [0n, "xfn_dl"],
    [1n, 8n, 9n],
    [3n, 6n, 0n, 8n],
    [14n, 8n, 7n, 5n],
    [23n, 8n, 8n],
    [1n, 0n, 8n],
    [21n]
  ], sxSpFr, null, null);
  const p2Boom5 = xaBeX64Peephole([[0n, "xfn_b5"], [1n, 8n, 7n], [3n, 6n, 0n, 8n], [11n, 8n, 5n], [23n, 8n, 8n], [1n, 0n, 8n], [21n]], sxSpFr, null, null);
  const p2Jmps = xaBeX64Peephole([
    [0n, "xfn_js"],
    [1n, 1n, 7n],
    [10n, 6n, 0n],
    [5n, "e", 30n],
    [1n, 1n, 2n],
    [8n, 30n],
    [0n, 30n],
    [1n, 0n, 1n],
    [21n]
  ], sxSpFr, null, null);
  const peep2Ok = (
    (!(p2Mod === null))
      ? (
        (!al_truthy(xaAirErrP(p2Res)))
          ? (
            al_truthy(xaBeX64IrHasOpP(p2Cs, 76n))
              ? (
                (!(al_truthy(xaBeX64IrHasOpP(p2Cs, 140n))))
                  ? (
                    (!(al_truthy(xaBeX64IrHasOpP(p2Cs, 141n))))
                      ? (
                        al_truthy(xaBeX64IrHasOpP(p2Sl, 44n))
                          ? (
                            (!(al_truthy(xaBeX64IrHasOpP(p2Sl, 34n))))
                              ? (
                                al_truthy(xaBeX64IrHasOpP(p2Ng, 61n))
                                  ? (
                                    (xaBeX64IrCountOp(p2DupCmp, 10n, 0n) === 1n)
                                      ? (
                                        al_truthy(xaBeX64IrHasExactOpP(p2Lr, [16n, 0n, "g_sym"]))
                                          ? (
                                            al_truthy(xaBeX64IrHasExactOpP(p2Lr, [44n, 1n, 2n, 3n, 8n]))
                                              ? (
                                                (!(al_truthy(xaBeX64IrHasExactOpP(p2Lv, [1n, 8n, 7n]))))
                                                  ? (
                                                    (!(al_truthy(xaBeX64IrHasOpP(p2Lv, 140n))))
                                                      ? (
                                                        al_truthy(xaBeX64IrHasExactOpP(p2Lv, [5n, "b", 1n]))
                                                          ? (
                                                            al_truthy(xaBeX64IrHasExactOpP(p2Lv, [14n, 0n, 7n, 8n]))
                                                              ? (
                                                                al_truthy(xaBeX64IrHasExactOpP(p2Lv, [163n, 0n, 0n]))
                                                                  ? (
                                                                    al_truthy(xaBeX64IrHasExactOpP(p2FwdIr, [10n, 7n, 7n]))
                                                                      ? (
                                                                        (!(al_truthy(xaBeX64IrHasExactOpP(p2FwdIr, [1n, 1n, 7n]))))
                                                                          ? (
                                                                            al_truthy(xaBeX64IrHasExactOpP(p2LoopIr, [10n, 1n, 0n]))
                                                                              ? (
                                                                                al_truthy(xaBeX64IrHasExactOpP(p2LoopIr, [1n, 1n, 7n]))
                                                                                  ? (
                                                                                    al_truthy(xaBeX64IrHasExactOpP(p2DblMov, [148n, 0n, 8n, 7n, 0n, 0n]))
                                                                                      ? (
                                                                                        al_truthy(xaBeX64IrHasExactOpP(p2DblLea, [148n, 0n, 8n, 8n, 0n, 0n]))
                                                                                          ? (
                                                                                            al_truthy(xaBeX64IrHasExactOpP(p2Boom5, [148n, 0n, 8n, 8n, 0n, 0n]))
                                                                                              ? xaBeX64IrHasExactOpP(p2Jmps, [1n, 0n, 1n])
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
                  )
                  : null
              )
              : null
          )
          : null
      )
      : null
  );
  const r2St = xaBeX64R2Selftest();
  const r2Ok = al_eq(r2St, true);
  const cg3St = xaBeX64Cg3Selftest();
  const cg3Ok = al_eq(cg3St, true);
  const rawOk = (al_truthy(xaBeX64RawStrAlignOkP(24n)) ? xaBeX64BcloAlignOkP() : null);
  const jitRes = xaBeX64JitSelftest(cmod0);
  const jitOk = al_eq(jitRes, true);
  const simdSt = xaBeX64SimdSelftest();
  const simdOk = al_eq(simdSt, true);
  const allOk = (
    al_truthy(abiOk)
      ? (
        al_truthy(parsedOk)
          ? (
            al_truthy(fullOk)
              ? (
                al_truthy(fastOk)
                  ? (
                    al_truthy(m3Checks)
                      ? (
                        al_truthy(peepOk)
                          ? (
                            al_truthy(vbOk)
                              ? (
                                al_truthy(csOk)
                                  ? (
                                    al_truthy(parLblOk)
                                      ? (
                                        al_truthy(negOk)
                                          ? (
                                            al_truthy(h2Ok)
                                              ? (
                                                al_truthy(selfCountedOk)
                                                  ? (
                                                    al_truthy(privOk)
                                                      ? (
                                                        al_truthy(m4bOk)
                                                          ? (
                                                            al_truthy(shOk)
                                                              ? (
                                                                al_truthy(limOk)
                                                                  ? (
                                                                    al_truthy(sxOk)
                                                                      ? (
                                                                        al_truthy(r3Ok)
                                                                          ? (
                                                                            al_truthy(r4eOk)
                                                                              ? (
                                                                                al_truthy(r5Ok)
                                                                                  ? (
                                                                                    al_truthy(advOk)
                                                                                      ? (
                                                                                        al_truthy(peep2Ok)
                                                                                          ? (
                                                                                            al_truthy(r2Ok)
                                                                                              ? (al_truthy(cg3Ok) ? (al_truthy(rawOk) ? (al_truthy(jitOk) ? simdOk : null) : null) : null)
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
                  )
                  : null
              )
              : null
          )
          : null
      )
      : null
  );
  if (al_truthy(allOk)) {
    return xaAirOk(
      [
        sym("abi"),
        abiOk,
        sym("full"),
        fullOk,
        sym("fast"),
        fastOk,
        sym("m3"),
        m3Checks,
        sym("peephole"),
        peepOk,
        sym("val-bits"),
        vbOk,
        sym("clo-self"),
        csOk,
        sym("par-lbl"),
        parLblOk,
        sym("neg-caught"),
        negOk,
        sym("h2-big-shift"),
        h2Ok,
        sym("priv"),
        privOk,
        sym("m4b"),
        m4bOk,
        sym("shift-clobber"),
        shOk,
        sym("limits"),
        limOk,
        sym("sib-loadx-storex"),
        sxOk,
        sym("r3"),
        r3Ok,
        sym("r4e"),
        r4eOk,
        sym("r5"),
        r5Ok,
        sym("peep2"),
        peep2Ok,
        sym("r2"),
        r2Ok,
        sym("cg3"),
        cg3Ok,
        sym("raw-data"),
        rawOk,
        sym("jit"),
        jitOk,
        sym("simd"),
        simdOk,
        sym("n-funcs"),
        (al_truthy(fullOk) ? xaListLen(nth(0n, tail(resFull))) : 0n)
      ]
    );
  } else {
    return xaAirErr(
      [
        sym("abi"),
        abiOk,
        sym("parsed"),
        (al_truthy(parsedOk) ? true : tail(pr)),
        sym("full"),
        (al_truthy(xaAirErrP(resFull)) ? tail(resFull) : fullOk),
        sym("fast"),
        (al_truthy(xaAirErrP(resFast)) ? tail(resFast) : fastOk),
        sym("m3"),
        m3Checks,
        sym("peephole"),
        peepOk,
        sym("val-bits"),
        (al_truthy(xaAirErrP(vbRes)) ? tail(vbRes) : vbOk),
        sym("clo-self"),
        (al_truthy(xaAirErrP(csResFull)) ? tail(csResFull) : csOk),
        sym("par-lbl"),
        parLblOk,
        sym("neg-caught"),
        negOk,
        sym("h2-big-shift"),
        (al_truthy(xaAirErrP(h2Res)) ? tail(h2Res) : h2Ok),
        sym("priv"),
        (al_truthy(xaAirErrP(privResFull)) ? tail(privResFull) : privOk),
        sym("m4b"),
        (al_truthy(xaAirErrP(m4bRes)) ? tail(m4bRes) : (al_truthy(m4bOk) ? true : [
          sym("sys"),
          m4bSysOk,
          sym("al18"),
          xaBeX64IrHasOpP(m4bAlIr, 18n),
          sym("al14"),
          xaBeX64IrHasOpP(m4bAlIr, 14n),
          sym("alchk"),
          xaBeX64CheckIrOpts(m4bAlIr, null, 0n, true),
          sym("fl18"),
          xaBeX64IrHasOpP(m4bFlIr, 18n),
          sym("flchk"),
          xaBeX64CheckIrOpts(m4bFlIr, null, 0n, true),
          sym("sy53"),
          xaBeX64IrHasOpP(m4bSyIr, 53n),
          sym("sychk"),
          xaBeX64CheckIrOpts(m4bSyIr, null, 0n, true)
        ])),
        sym("shift-clobber"),
        shOk,
        sym("limits"),
        limOk,
        sym("sib-loadx-storex"),
        [
          sym("l64"),
          xaBeX64IrHasExactOpP(sxL64, [44n, 2n, 0n, 1n]),
          sym("l64len"),
          xaListLen(sxL64),
          sym("l32"),
          xaBeX64IrHasExactOpP(sxL32, [120n, 2n, 0n, 1n]),
          sym("l32sh"),
          xaBeX64IrCountOp(sxL32, 34n, 0n),
          sym("l32sa"),
          xaBeX64IrCountOp(sxL32, 36n, 0n),
          sym("l8"),
          xaBeX64IrHasExactOpP(sxL8, [40n, 2n, 0n, 1n]),
          sym("s64"),
          xaBeX64IrHasExactOpP(sxS64, [45n, 0n, 1n, 2n]),
          sym("s32"),
          xaBeX64IrHasExactOpP(sxS32, [43n, 0n, 1n, 2n]),
          sym("s8"),
          xaBeX64IrHasExactOpP(sxS8, [41n, 0n, 1n, 2n]),
          sym("rbp"),
          xaBeX64IrHasExactOpP(sxRbp, [44n, 2n, 5n, 1n]),
          sym("r13"),
          xaBeX64IrHasExactOpP(sxR13, [44n, 2n, 13n, 1n]),
          sym("rsp"),
          [al_bool((!(al_truthy(xaBeX64IrHasOpP(sxRsp, 44n))))), xaBeX64IrHasOpP(sxRsp, 34n)],
          sym("r12"),
          [al_bool((!(al_truthy(xaBeX64IrHasOpP(sxR12, 44n))))), xaBeX64IrHasOpP(sxR12, 34n)],
          sym("d16"),
          xaBeX64IrHasExactOpP(sxD16, [44n, 2n, 0n, 1n, 16n]),
          sym("sd16"),
          xaBeX64IrHasExactOpP(sxSd16, [45n, 0n, 1n, 2n, 16n]),
          sym("chk1"),
          xaBeX64CheckIrOpts(cons([0n, "xfn_sx"], xaAppendFast(sxRbp, [[21n]])), null, 0n, true),
          sym("chk2"),
          xaBeX64CheckIrOpts(cons([0n, "xfn_sx"], xaAppendFast(sxR13, [[21n]])), null, 0n, true)
        ],
        sym("r3"),
        (al_truthy(xaAirErrP(r3Res)) ? tail(r3Res) : (al_truthy(r3Ok) ? true : [
          sym("nogc"),
          r3NogcOk,
          sym("chk"),
          xaBeX64CheckAllFnsIr(r3Irs, xaAirModFuncs(r3Mod)),
          sym("clz"),
          [xaBeX64IrHasOpP(r3ClzIr, 139n), al_bool((!(al_truthy(xaBeX64IrHasOpP(r3ClzIr, 18n)))))],
          sym("mem"),
          [
            xaBeX64IrHasExactOpP(r3MemIr, [4n, 0n, 72340172838076673n]),
            xaBeX64IrHasOpP(r3MemIr, 37n),
            xaBeX64IrHasExactOpP(r3MemIr, [3n, 7n, 0n, 0n]),
            xaBeX64IrHasOpP(r3MemIr, 39n),
            xaBeX64IrHasOpP(r3MemIr, 55n),
            xaBeX64IrHasOpP(r3MemIr, 54n)
          ],
          sym("sel"),
          [
            xaBeX64IrHasOpP(r3SelIr, 76n),
            xaBeX64IrCountOp(r3SelIr, 5n, 0n),
            al_bool((!(al_truthy(xaBeX64IrHasOpP(r3SelIr, 7n))))),
            al_bool((!(al_truthy(xaBeX64IrHasOpP(r3SelIr, 18n))))),
            xaBeX64IrHasExactOpP(selCAlias, [28n, 0n, 0n]),
            xaBeX64IrHasExactOpP(selCAlias, [76n, "ne", 0n, 1n]),
            xaBeX64IrHasExactOpP(selTAlias, [76n, "e", 1n, 11n]),
            xaBeX64IrHasExactOpP(selFAlias, [76n, "ne", 2n, 11n]),
            xaBeX64IrHasOpP(selStrC, 5n)
          ],
          sym("frameless"),
          [al_bool((!(al_truthy(xaBeX64IrHasOpP(r3LoadIr, 18n))))), xaBeX64IrHasOpP(r3BswIr, 18n)]
        ])),
        sym("r4e"),
        (al_truthy(xaAirErrP(r4eRes)) ? tail(r4eRes) : r4eOk),
        sym("r5"),
        (al_truthy(xaAirErrP(r5Res)) ? tail(r5Res) : r5Ok),
        sym("peep2"),
        (al_truthy(xaAirErrP(p2Res)) ? tail(p2Res) : peep2Ok),
        sym("r2"),
        r2St,
        sym("cg3"),
        cg3St,
        sym("raw-data"),
        rawOk,
        sym("jit"),
        jitRes,
        sym("simd"),
        simdSt
      ]
    );
  }
}

