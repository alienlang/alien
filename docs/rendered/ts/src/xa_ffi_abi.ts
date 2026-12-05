// [Alien pure view (ts) | 60 fns, 0 structs | 0 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s: string): symbol => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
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
const al_wrap = (x: any): any => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

/** Construct a normalized extern-c declaration record: (extern-c alien-name c-sym params-typed ret-type). */
export function xaFfiMkExtern(alienName: unknown, cSym: unknown, paramsTyped: unknown, retType: unknown): unknown {
  return [sym("extern-c"), alienName, cSym, paramsTyped, retType];
}

/** Construct a normalized export-c declaration record: (export-c c-sym alien-fn params-typed ret-type). */
export function xaFfiMkExport(cSym: unknown, alienFn: unknown, paramsTyped: unknown, retType: unknown): unknown {
  return [sym("export-c"), cSym, alienFn, paramsTyped, retType];
}

/** Return the Alien-side binding name of an extern-c declaration. */
export function xaFfiExtAlienName(d: unknown): unknown {
  return nth(1n, d);
}

/** Return the logical C linker symbol name of an extern-c declaration. */
export function xaFfiExtCSym(d: unknown): unknown {
  return nth(2n, d);
}

/** Return the typed parameter list ((name . ffi-ty) ...) of an extern-c declaration. */
export function xaFfiExtParams(d: unknown): unknown {
  return nth(3n, d);
}

/** Return the FFI return type string of an extern-c declaration. */
export function xaFfiExtRet(d: unknown): unknown {
  return nth(4n, d);
}

/** Return the logical C linker symbol name of an export-c declaration. */
export function xaFfiExpCSym(d: unknown): unknown {
  return nth(1n, d);
}

/** Return the target Alien function name of an export-c declaration. */
export function xaFfiExpAlienFn(d: unknown): unknown {
  return nth(2n, d);
}

/** Return the typed parameter list ((name . ffi-ty) ...) of an export-c declaration. */
export function xaFfiExpParams(d: unknown): unknown {
  return nth(3n, d);
}

/** Return the FFI return type string of an export-c declaration. */
export function xaFfiExpRet(d: unknown): unknown {
  return nth(4n, d);
}

/** Check whether an ASCII byte code is a valid C identifier leading character (`A-Z`, `a-z`, `_`). */
export function xaFfiCIdentStartP(c: unknown): unknown {
  return (
    (al_bool((c >= 65n)) && al_bool((c <= 90n))) ||
    ((al_bool((c >= 97n)) && al_bool((c <= 122n))) || al_bool((c === 95n)))
  );
}

/** Check whether an ASCII byte code is a valid C identifier continuation character (`A-Z`, `a-z`, `0-9`, `_`). */
export function xaFfiCIdentContP(c: unknown): unknown {
  return al_or(xaFfiCIdentStartP(c), () => (al_bool((c >= 48n)) && al_bool((c <= 57n))));
}

/** Tail-recursively verify every character in `s` from index `i` to `n` is a valid C identifier continuation. */
export function xaFfiCIdentLoop(s: unknown, i: unknown, n: unknown): unknown {
  if ((i >= n)) {
    return true;
  } else if (al_truthy(xaFfiCIdentContP(al_at(s, i)))) {
    return xaFfiCIdentLoop(s, al_wrap((i + 1n)), n);
  } else {
    return null;
  }
}

/** Return true when `s` is a non-empty string matching `^[A-Za-z_][A-Za-z0-9_]*$`. */
export function xaFfiCIdentP(s: unknown): unknown {
  if (((stringp(s) === null) || (al_len(s) === 0n))) {
    return null;
  } else if (al_truthy(xaFfiCIdentStartP(al_at(s, 0n)))) {
    return xaFfiCIdentLoop(s, 1n, al_len(s));
  } else {
    return null;
  }
}

/** Return true when `--lib-prefix` is empty or a valid C identifier. */
export function xaFfiLibPrefixValidP(pfx: unknown): unknown {
  return (stringp(pfx) ? ((al_len(pfx) === 0n) ? true : xaFfiCIdentP(pfx)) : null);
}

/** Tail-recursively compute the length of a proper list, returning -1 for improper lists. */
export function xaFfiListLenLoop(xs: unknown, n: unknown): unknown {
  if ((xs === null)) {
    return n;
  } else if (pairp(xs)) {
    return xaFfiListLenLoop(tail(xs), al_wrap((n + 1n)));
  } else {
    return -1n;
  }
}

/** Return the length of proper list `xs`, or -1 if `xs` is improper. */
export function xaFfiListLen(xs: unknown): unknown {
  return xaFfiListLenLoop(xs, 0n);
}

/** Test whether string `s` appears in string list `xs`. */
export function xaFfiStrInP(s: unknown, xs: unknown): unknown {
  if ((xs === null)) {
    return null;
  } else if (al_equal(s, head(xs))) {
    return true;
  } else {
    return xaFfiStrInP(s, tail(xs));
  }
}

/** Normalize an FFI type token (symbol or string) to a lowercase string, or nil if invalid. */
export function xaFfiTypeTok(x: unknown): unknown {
  if (symbolp(x)) {
    return stringDowncase(String(x));
  } else if (stringp(x)) {
    return stringDowncase(x);
  } else {
    return null;
  }
}

/** Return true when `ty` is in the v1 closed FFI parameter type subset (excludes `void`). */
export function xaFfiParamTypeValidP(ty: unknown): unknown {
  return (
    stringp(ty) &&
    (
      al_equal(ty, "i64") ||
      (
        al_equal(ty, "u64") ||
        (
          al_equal(ty, "i32") ||
          (
            al_equal(ty, "u32") ||
            (
              al_equal(ty, "f64") ||
              (
                al_equal(ty, "f32") ||
                (al_equal(ty, "bool") || (al_equal(ty, "c-ptr") || al_equal(ty, "c-str")))
              )
            )
          )
        )
      )
    )
  );
}

/** Return true when `ty` is in the v1 closed FFI return type subset (excludes `c-str`). */
export function xaFfiRetTypeValidP(ty: unknown): unknown {
  return (
    stringp(ty) &&
    (
      al_equal(ty, "i64") ||
      (
        al_equal(ty, "u64") ||
        (
          al_equal(ty, "i32") ||
          (
            al_equal(ty, "u32") ||
            (
              al_equal(ty, "f64") ||
              (
                al_equal(ty, "f32") ||
                (al_equal(ty, "bool") || (al_equal(ty, "c-ptr") || al_equal(ty, "void")))
              )
            )
          )
        )
      )
    )
  );
}

/** Return true when FFI type `ty` is passed/returned in a floating-point register (`f64` or `f32`). */
export function xaFfiTypeIsFprP(ty: unknown): unknown {
  return (al_equal(ty, "f64") || al_equal(ty, "f32"));
}

/** Map an FFI boundary type string to its gradual-type normal form (`1`=int/i64, `"f64"`, `"bool"`, `"str"`, `0`=any). */
export function xaFfiTypeToAlienNorm(ty: unknown): unknown {
  if ((al_equal(ty, "i64") ||
    al_equal(ty, "u64") ||
    al_equal(ty, "i32") ||
    al_equal(ty, "u32") ||
    al_equal(ty, "c-ptr"))) {
    return 1n;
  } else if ((al_equal(ty, "f64") || al_equal(ty, "f32"))) {
    return "f64";
  } else if (al_equal(ty, "bool")) {
    return "bool";
  } else if (al_equal(ty, "c-str")) {
    return "str";
  } else {
    return 0n;
  }
}

/** Extract the lowercased atomic raw type symbol string from `raw-ty`, or nil if absent/compound. */
export function xaFfiRawTypeAtom(rawTy: unknown): unknown {
  if ((rawTy === null)) {
    return null;
  } else if (symbolp(rawTy)) {
    return stringDowncase(String(rawTy));
  } else if (stringp(rawTy)) {
    return stringDowncase(rawTy);
  } else {
    return null;
  }
}

/** Check exact §3.2 Alien type compatibility between an FFI boundary type and an Alien param/return annotation. */
export function xaFfiAlienTypeCompatP(ffiTy: unknown, normTy: unknown, rawTy: unknown, isRetP: unknown): unknown {
  const ratom = xaFfiRawTypeAtom(rawTy);
  if ((al_truthy(isRetP) && al_equal(ffiTy, "void"))) {
    return true;
  } else if ((al_equal(normTy, 0n) && ((ratom === null) || al_equal(ratom, "any")))) {
    return true;
  } else if (al_equal(ffiTy, "i64")) {
    return (
      al_equal(normTy, 1n) &&
      (
        al_bool((ratom === null)) ||
        (al_equal(ratom, "int") || (al_equal(ratom, "i64") || al_equal(ratom, "fixnum")))
      )
    );
  } else if ((al_equal(ffiTy, "u64") || al_equal(ffiTy, "c-ptr"))) {
    return (al_equal(normTy, 1n) && (al_bool((ratom === null)) || al_equal(ratom, "int")));
  } else if ((al_equal(ffiTy, "i32") || al_equal(ffiTy, "u32"))) {
    return (
      al_equal(normTy, 1n) &&
      (
        al_bool((ratom === null)) ||
        (al_equal(ratom, "i64") || (al_equal(ratom, "int") || al_equal(ratom, "fixnum")))
      )
    );
  } else if ((al_equal(ffiTy, "f64") || al_equal(ffiTy, "f32"))) {
    return al_equal(normTy, "f64");
  } else if (al_equal(ffiTy, "bool")) {
    return al_equal(normTy, "bool");
  } else if (al_equal(ffiTy, "c-str")) {
    return al_equal(normTy, "str");
  } else {
    return null;
  }
}

/** Parse and validate a typed FFI parameter list `((p0 ty0) ...)` into `((name . ffi-ty) ...)`. */
export function xaFfiParseParamsLoop(ps: unknown, seen: unknown, acc: unknown, ctx: unknown): unknown {
  if ((ps === null)) {
    return reverse(acc);
  } else {
    const p = head(ps);
    if (((pairp(p) === null) || (!(xaFfiListLen(p) === 2n)) || (symbolp(head(p)) === null))) {
      throw new Error(("FFI error in " + (ctx + ": parameter must be (name type)")));
    } else {
      const pnm = String(head(p));
      const ty = xaFfiTypeTok(nth(1n, p));
      if (al_truthy(xaFfiStrInP(pnm, seen))) {
        throw new Error(("FFI error in " + (ctx + (": duplicate parameter name " + pnm))));
      } else if (al_equal(ty, "void")) {
        throw new Error(("FFI error in " + (ctx + ": void is only allowed as a return type")));
      } else if ((xaFfiParamTypeValidP(ty) === null)) {
        throw new Error(("FFI error in " + (ctx + (": invalid FFI parameter type " + String(nth(1n, p))))));
      } else {
        return xaFfiParseParamsLoop(tail(ps), cons(pnm, seen), cons(cons(pnm, ty), acc), ctx);
      }
    }
  }
}

/** Parse and validate a top-level `(extern-c alien-name "c_sym" ((p0 ty0) ...) -> ret-ty)` form. */
export function xaFfiParseExtern(form: unknown): unknown {
  if (((pairp(form) === null) || (!(xaFfiListLen(form) === 6n)))) {
    throw new Error("FFI error: extern-c requires (extern-c alien-name \"c_sym\" ((p0 ty0) ...) -> ret-ty)");
  } else {
    const anameSym = nth(1n, form);
    const cSym = nth(2n, form);
    const rawPs = nth(3n, form);
    const arrow = nth(4n, form);
    const rawRet = nth(5n, form);
    if (((symbolp(anameSym) === null) || (anameSym === null) || al_eq(anameSym, true))) {
      throw new Error("FFI error: extern-c alien-name must be a non-reserved symbol");
    } else if (al_truthy((() => {
      const low = stringDowncase(String(anameSym));
      return (al_bool((al_len(low) >= 5n)) && al_equal(al_sub(low, 0n, 5n), "__xa_"));
    })())) {
      throw new Error(("FFI error: extern-c alien-name cannot start with __xa_: " + String(anameSym)));
    } else if ((xaFfiCIdentP(cSym) === null)) {
      throw new Error(("FFI error: extern-c C symbol must be a valid C identifier: " + String(cSym)));
    } else if ((xaFfiListLen(rawPs) < 0n)) {
      throw new Error(("FFI error in extern-c " + (String(anameSym) + ": parameter list must be a proper list")));
    } else if (((symbolp(arrow) === null) || (!(al_equal(String(arrow), "->"))))) {
      throw new Error(("FFI error in extern-c " + (String(anameSym) + ": expected -> before return type")));
    } else {
      const ctx = ("extern-c " + String(anameSym));
      const params = xaFfiParseParamsLoop(rawPs, null, null, ctx);
      const rty = xaFfiTypeTok(rawRet);
      if (al_equal(rty, "c-str")) {
        throw new Error(("FFI error in " + (ctx + ": c-str is param-only and disallowed as return type in v1")));
      } else if ((xaFfiRetTypeValidP(rty) === null)) {
        throw new Error(("FFI error in " + (ctx + (": invalid FFI return type " + String(rawRet)))));
      } else {
        return xaFfiMkExtern(String(anameSym), cSym, params, rty);
      }
    }
  }
}

/** Parse and validate a top-level `(export-c "c_sym" alien-fn ((p0 ty0) ...) -> ret-ty)` form. */
export function xaFfiParseExport(form: unknown): unknown {
  if (((pairp(form) === null) || (!(xaFfiListLen(form) === 6n)))) {
    throw new Error("FFI error: export-c requires (export-c \"c_sym\" alien-fn ((p0 ty0) ...) -> ret-ty)");
  } else {
    const cSym = nth(1n, form);
    const afnSym = nth(2n, form);
    const rawPs = nth(3n, form);
    const arrow = nth(4n, form);
    const rawRet = nth(5n, form);
    if ((xaFfiCIdentP(cSym) === null)) {
      throw new Error(("FFI error: export-c C symbol must be a valid C identifier: " + String(cSym)));
    } else if (((symbolp(afnSym) === null) || (afnSym === null) || al_eq(afnSym, true))) {
      throw new Error("FFI error: export-c target function must be a non-reserved symbol");
    } else if ((xaFfiListLen(rawPs) < 0n)) {
      throw new Error(("FFI error in export-c " + (cSym + ": parameter list must be a proper list")));
    } else if (((symbolp(arrow) === null) || (!(al_equal(String(arrow), "->"))))) {
      throw new Error(("FFI error in export-c " + (cSym + ": expected -> before return type")));
    } else {
      const ctx = ("export-c " + cSym);
      const params = xaFfiParseParamsLoop(rawPs, null, null, ctx);
      const rty = xaFfiTypeTok(rawRet);
      if (al_equal(rty, "c-str")) {
        throw new Error(("FFI error in " + (ctx + ": c-str is param-only and disallowed as return type in v1")));
      } else if ((xaFfiRetTypeValidP(rty) === null)) {
        throw new Error(("FFI error in " + (ctx + (": invalid FFI return type " + String(rawRet)))));
      } else {
        return xaFfiMkExport(cSym, String(afnSym), params, rty);
      }
    }
  }
}

/** Tail-recursively count GPR and FPR arguments in a typed FFI parameter list. */
export function xaFfiCountRegsLoop(params: unknown, gpr: unknown, fpr: unknown): unknown {
  if ((params === null)) {
    return cons(gpr, fpr);
  } else {
    const ty = tail(head(params));
    if (al_truthy(xaFfiTypeIsFprP(ty))) {
      return xaFfiCountRegsLoop(tail(params), gpr, al_wrap((fpr + 1n)));
    } else {
      return xaFfiCountRegsLoop(tail(params), al_wrap((gpr + 1n)), fpr);
    }
  }
}

/** Enforce v1 register-only C ABI parameter limits (6 GPR + 8 FPR on x86-64; 8 GPR + 8 FPR on AArch64). */
export function xaFfiCheckAbiRegs(params: unknown, isa: unknown, ctx: unknown): unknown {
  const rc = xaFfiCountRegsLoop(params, 0n, 0n);
  const gpr = head(rc);
  const fpr = tail(rc);
  const maxGpr = (al_equal(isa, "aarch64") ? 8n : 6n);
  if ((gpr > maxGpr)) {
    throw new Error(("FFI error in " + (ctx + (": too many integer/pointer params (" + (String(gpr) + (", max " + (String(maxGpr) + (" on " + (isa + ")")))))))));
  } else if ((fpr > 8n)) {
    throw new Error(("FFI error in " + (ctx + (": too many floating-point params (" + (String(fpr) + ", max 8)")))));
  } else {
    return true;
  }
}

/** Return the 5 logical C lifecycle export names with `--lib-prefix` applied. */
export function xaFfiLifecycleNames(libPfx: unknown): unknown {
  return [
    (libPfx + "alien_abi_version"),
    (libPfx + "alien_lib_init"),
    (libPfx + "alien_lib_thread_detach"),
    (libPfx + "alien_lib_shutdown"),
    (libPfx + "alien_last_error")
  ];
}

/** Normalize a logical C symbol name to its target linker symbol name by prepending `sym-pfx`. */
export function xaFfiNormSym(symPfx: unknown, cName: unknown): unknown {
  return (symPfx + cName);
}

/** Compare two FFI parameter lists for identical boundary type sequences. */
export function xaFfiParamTypesEqP(p1: unknown, p2: unknown): unknown {
  if (((p1 === null) && (p2 === null))) {
    return true;
  } else if (((p1 === null) || (p2 === null))) {
    return null;
  } else if (al_equal(tail(head(p1)), tail(head(p2)))) {
    return xaFfiParamTypesEqP(tail(p1), tail(p2));
  } else {
    return null;
  }
}

/** Return true when two FFI declarations have identical C parameter types and return type. */
export function xaFfiSigsEqualP(p1: unknown, r1: unknown, p2: unknown, r2: unknown): unknown {
  return (al_equal(r1, r2) ? xaFfiParamTypesEqP(p1, p2) : null);
}

/**
 * Return the internal runtime namespace prefix ("rt_", "xa_" or "acr_") that C symbol s starts with, or nil:
 * the compiled object defines its runtime routines, trampolines and globals under these prefixes.
 */
export function xaFfiInternalPrefix(s: unknown): unknown {
  if (((al_len(s) >= 3n) && al_equal(al_sub(s, 0n, 3n), "rt_"))) {
    return "rt_";
  } else if (((al_len(s) >= 3n) && al_equal(al_sub(s, 0n, 3n), "xa_"))) {
    return "xa_";
  } else if (((al_len(s) >= 4n) && al_equal(al_sub(s, 0n, 4n), "acr_"))) {
    return "acr_";
  } else {
    return null;
  }
}

/** Test whether s is a core libc/libm/loader symbol that a library export must never interpose process-wide. */
export function xaFfiLibcReservedP(s: unknown): unknown {
  return xaFfiStrInP(s, [
    "malloc",
    "free",
    "calloc",
    "realloc",
    "reallocarray",
    "posix_memalign",
    "aligned_alloc",
    "memalign",
    "valloc",
    "pvalloc",
    "malloc_usable_size",
    "memcpy",
    "memmove",
    "memset",
    "memcmp",
    "memchr",
    "strlen",
    "strnlen",
    "strcmp",
    "strncmp",
    "strcpy",
    "strncpy",
    "strcat",
    "strdup",
    "strndup",
    "strchr",
    "strrchr",
    "strstr",
    "abort",
    "exit",
    "_exit",
    "_Exit",
    "atexit",
    "at_quick_exit",
    "quick_exit",
    "errno",
    "environ",
    "getauxval",
    "dlopen",
    "dlsym",
    "dlclose",
    "dlerror",
    "dladdr",
    "signal",
    "sigaction",
    "sigprocmask",
    "raise",
    "fork",
    "vfork",
    "execve",
    "execvp",
    "system",
    "getpid",
    "gettid",
    "syscall",
    "setjmp",
    "longjmp",
    "sigsetjmp",
    "siglongjmp",
    "printf",
    "fprintf",
    "sprintf",
    "snprintf",
    "puts",
    "fputs",
    "fwrite",
    "fread",
    "fflush",
    "fopen",
    "fclose",
    "stdin",
    "stdout",
    "stderr",
    "_init",
    "_fini"
  ]);
}

/**
 * Explain why an export-c C symbol is reserved (internal runtime namespace, C-reserved identifier, the pthread or
 * runtime-import namespace, or a core libc name whose global definition would interpose the host process), or nil.
 */
export function xaFfiExportReservedWhy(s: unknown, palImports: unknown): unknown {
  const ip = xaFfiInternalPrefix(s);
  if ((!(ip === null))) {
    return ("the internal runtime namespace " + ip);
  } else if (((al_len(s) >= 2n) && al_equal(al_sub(s, 0n, 2n), "__"))) {
    return "a reserved C identifier (leading __)";
  } else if (((al_len(s) >= 2n) && (al_at(s, 0n) === 95n) && (al_at(s, 1n) >= 65n) && (al_at(s, 1n) <= 90n))) {
    return "a reserved C identifier (leading _ and an uppercase letter)";
  } else if (((al_len(s) >= 8n) && al_equal(al_sub(s, 0n, 8n), "pthread_"))) {
    return "the pthread namespace the runtime imports";
  } else if (al_truthy(xaFfiStrInP(s, palImports))) {
    return "a libc/libSystem symbol the Alien runtime imports";
  } else if (al_truthy(xaFfiLibcReservedP(s))) {
    return "a core libc/loader symbol (a global definition would interpose it)";
  } else {
    return null;
  }
}

/**
 * Return the first reserved-name explanation (`<symbol> is reserved: <why>`) among the generated lifecycle symbol
 * names, or nil.
 */
export function xaFfiLifecycleReservedLoop(names: unknown): unknown {
  if ((names === null)) {
    return null;
  } else {
    const why = xaFfiExportReservedWhy(head(names), null);
    if ((why === null)) {
      return xaFfiLifecycleReservedLoop(tail(names));
    } else {
      return (head(names) + (" is reserved: " + why));
    }
  }
}

/**
 * Explain why `--lib-prefix` pfx is reserved, or nil: a leading underscore is reserved for C file-scope identifiers
 * (and turns into a double underscore in Apple Mach-O names), and every generated lifecycle symbol (pfx +
 * alien_lib_init, ...) must pass the export-c reserved-name rules (runtime rt_/xa_/acr_ namespaces, __, _[A-Z],
 * pthread_).
 */
export function xaFfiLibPrefixReservedWhy(pfx: unknown): unknown {
  if (((!stringp(pfx)) || (al_len(pfx) === 0n))) {
    return null;
  } else if ((al_at(pfx, 0n) === 95n)) {
    return "a leading underscore is reserved for C file-scope identifiers";
  } else {
    return xaFfiLifecycleReservedLoop(xaFfiLifecycleNames(pfx));
  }
}

/** Seed a symbol collision map with a list of normalized reserved/lifecycle symbol names. */
export function xaFfiSeedSymMap(names: unknown, symPfx: unknown, tag: unknown, tbl: unknown): unknown {
  if ((names === null)) {
    return tbl;
  } else {
    const nsym = xaFfiNormSym(symPfx, head(names));
    const hit = xaSbGetVal(nsym, tbl);
    if ((!(hit === null))) {
      throw new Error(("FFI error: linker symbol collision on " + nsym));
    } else {
      return xaFfiSeedSymMap(tail(names), symPfx, tag, xaSbPut(nsym, cons(tag, head(names)), tbl));
    }
  }
}

/**
 * Validate all `(extern-c ...)` declarations for ABI limits, internal runtime namespaces (an rt_/xa_/acr_ import
 * would bind to the object's own routine with the C ABI), duplicate or function-shadowing Alien bindings, and linker
 * symbol collisions.
 */
export function xaFfiValidateExternsLoop(exts: unknown, isa: unknown, symPfx: unknown, funs: unknown, tbl: unknown): unknown {
  if ((exts === null)) {
    return tbl;
  } else {
    const d = head(exts);
    const anm = xaFfiExtAlienName(d);
    const csym = xaFfiExtCSym(d);
    const ps = xaFfiExtParams(d);
    const rty = xaFfiExtRet(d);
    const nsym = xaFfiNormSym(symPfx, csym);
    const akey = (" ?extern-c-binding:" + stringDowncase(anm));
    const ahit = xaSbGetVal(akey, tbl);
    const ip = xaFfiInternalPrefix(csym);
    const _rok = xaFfiCheckAbiRegs(ps, isa, ("extern-c " + anm));
    const hit = xaSbGetVal(nsym, tbl);
    if ((!(ip === null))) {
      throw new Error(("FFI error: extern-c symbol " + (csym + (" uses the internal runtime namespace " + ip))));
    } else if (((!(ahit === null)) &&
      (!(al_equal(head(ahit), csym) &&
        al_truthy(xaFfiSigsEqualP(ps, rty, nth(1n, ahit), nth(2n, ahit))))))) {
      throw new Error(("FFI error: duplicate extern-c binding " + (anm + " with a different C symbol or signature")));
    } else if (((!(funs === null)) && (!(xaSbGetVal(stringDowncase(anm), funs) === null)))) {
      throw new Error(("FFI error: extern-c binding " + (anm + " collides with a defined function")));
    } else if ((hit === null)) {
      return xaFfiValidateExternsLoop(tail(exts), isa, symPfx, funs, xaSbPut(akey, [csym, ps, rty], xaSbPut(nsym, [sym("extern-c"), ps, rty, anm], tbl)));
    } else if (al_eq(head(hit), sym("extern-c"))) {
      if (al_truthy(xaFfiSigsEqualP(ps, rty, nth(1n, hit), nth(2n, hit)))) {
        return xaFfiValidateExternsLoop(tail(exts), isa, symPfx, funs, xaSbPut(akey, [csym, ps, rty], tbl));
      } else {
        throw new Error(("FFI error: conflicting extern-c signatures for C symbol " + csym));
      }
    } else {
      throw new Error(("FFI error: extern-c symbol collides with " + (String(head(hit)) + (" symbol " + nsym))));
    }
  }
}

/** Check every `(export-c ...)` parameter type against the target Alien function's normalized and raw types. */
export function xaFfiCheckExpParamsLoop(ffiPs: unknown, normPs: unknown, rawPs: unknown, idx: unknown, csym: unknown, afn: unknown): unknown {
  if ((ffiPs === null)) {
    return true;
  } else {
    const fty = tail(head(ffiPs));
    const nty = (pairp(normPs) ? head(normPs) : 0n);
    const rty = (pairp(rawPs) ? head(rawPs) : null);
    if (al_truthy(xaFfiAlienTypeCompatP(fty, nty, rty, null))) {
      return xaFfiCheckExpParamsLoop(tail(ffiPs), (pairp(normPs) ? tail(normPs) : null), (pairp(rawPs) ? tail(rawPs) : null), al_wrap((idx + 1n)), csym, afn);
    } else {
      throw new Error(("FFI error in export-c " + (csym + (": parameter " + (String(idx) + (" of " + (afn + (" is incompatible with FFI type " + fty))))))));
    }
  }
}

/**
 * Validate all `(export-c ...)` declarations against target functions, ABI limits, reserved names (internal runtime
 * namespaces, C-reserved identifiers, pthread/runtime imports and core libc symbols), and linker symbol uniqueness.
 */
export function xaFfiValidateExportsLoop(exps: unknown, mod: unknown, isa: unknown, symPfx: unknown, funs: unknown, ftypes: unknown, stypes: unknown, utbl: unknown, palImports: unknown, tbl: unknown): unknown {
  if ((exps === null)) {
    return tbl;
  } else {
    const d = head(exps);
    const csym = xaFfiExpCSym(d);
    const afn = xaFfiExpAlienFn(d);
    const ps = xaFfiExpParams(d);
    const rty = xaFfiExpRet(d);
    const nsym = xaFfiNormSym(symPfx, csym);
    const why = xaFfiExportReservedWhy(csym, palImports);
    const _why = (
      (why === null)
        ? true
        : (() => { throw new Error(("FFI error: export-c symbol " + (csym + (" is reserved: " + why)))); })()
    );
    const _rok = xaFfiCheckAbiRegs(ps, isa, ("export-c " + csym));
    const hit = xaSbGetVal(nsym, tbl);
    if ((!(hit === null))) {
      throw new Error(("FFI error: export-c symbol collides with " + (String(head(hit)) + (" symbol " + nsym))));
    } else {
      const frec = xaSbGetVal(afn, funs);
      if ((frec === null)) {
        throw new Error(("FFI error in export-c " + (csym + (": undefined target function " + afn))));
      } else if (((!(xaSbGetVal((" ?gfntp:" + afn), stypes) === null)) ||
        (!(xaSbGetVal((" ?gfneff:" + afn), stypes) === null)))) {
        throw new Error(("FFI error in export-c " + (csym + (": target function " + (afn + " cannot be generic")))));
      } else if (al_truthy((() => {
        const rc = xaCmodDeclaredRetcnt(afn, mod);
        return (numberp(rc) && al_bool((!(rc === 1n))));
      })())) {
        throw new Error(("FFI error in export-c " + (csym + (": target function " + (afn + " cannot return multiple values")))));
      } else if ((!(nth(1n, frec) === xaFfiListLen(ps)))) {
        throw new Error(("FFI error in export-c " + (csym + (": arity mismatch for " + (afn + (" (expected " + (String(nth(1n, frec)) + (", got " + (String(xaFfiListLen(ps)) + ")")))))))));
      } else if ((!(xaSbGetVal(afn, utbl) === null))) {
        throw new Error(("FFI error in export-c " + (csym + (": target function " + (afn + " cannot use affine !T types")))));
      } else {
        const ft = ((ftypes === null) ? null : xaSbGetVal(afn, ftypes));
        const normPs = (pairp(ft) ? head(ft) : null);
        const normRet = (pairp(ft) ? tail(ft) : 0n);
        const rawRec = ((stypes === null) ? null : xaSbGetVal((" ?ffi_raw:" + afn), stypes));
        const rawPs = (pairp(rawRec) ? head(rawRec) : null);
        const rawRet = (pairp(rawRec) ? tail(rawRec) : null);
        const _pok = xaFfiCheckExpParamsLoop(ps, normPs, rawPs, 0n, csym, afn);
        if ((xaFfiAlienTypeCompatP(rty, normRet, rawRet, true) === null)) {
          throw new Error(("FFI error in export-c " + (csym + (": return type of " + (afn + (" is incompatible with FFI type " + rty))))));
        } else {
          return xaFfiValidateExportsLoop(tail(exps), mod, isa, symPfx, funs, ftypes, stypes, utbl, palImports, xaSbPut(nsym, [sym("export-c"), ps, rty, afn], tbl));
        }
      }
    }
  }
}

/**
 * Reject any function whose declared capabilities intersect deny-mask (the target's denied set, plus ffi on builds
 * that are not --out-obj); sound because functions are pure by default (declared caps cover every inferred use).
 */
export function xaFfiCheckDeniedCapsLoop(names: unknown, fncaps: unknown, denyMask: unknown): unknown {
  if ((names === null)) {
    return true;
  } else {
    const fn = head(names);
    const cs = xaSbGetVal(fn, fncaps);
    const caps = (pairp(cs) ? head(cs) : null);
    const cmask = xaCapsToMask(caps);
    const bad = (cmask & denyMask);
    if ((!(bad === 0n))) {
      throw new Error(("Target error in " + (fn + (": capability not supported on target: " + head(xaMaskToCaps(bad))))));
    } else {
      return xaFfiCheckDeniedCapsLoop(tail(names), fncaps, denyMask);
    }
  }
}

/** Run full §2.1 and §3.3 static validation for FFI declarations, `--lib-prefix`, target-denied caps, and `--out-elf` gates. */
export function xaFfiValidateMod(mod: unknown): unknown {
  const td = xaCmodTargetDesc(mod);
  const isa = xaTgtIsa(td);
  const symPfx = xaTgtSymPfx(td);
  const outObjP = xaCmodOutObjP(mod);
  const libP = xaCmodLibModeP(mod);
  const libPfx = xaCmodLibPrefix(mod);
  const ffi = xaCmodFfi(mod);
  const exts = (pairp(ffi) ? head(ffi) : null);
  const exps = (pairp(ffi) ? tail(ffi) : null);
  if ((xaFfiLibPrefixValidP(libPfx) === null)) {
    throw new Error(("FFI error: invalid --lib-prefix identifier: " + String(libPfx)));
  } else if ((al_truthy(libP) && (!(xaFfiLibPrefixReservedWhy(libPfx) === null)))) {
    throw new Error(("FFI error: --lib-prefix " + (libPfx + (" is reserved: " + xaFfiLibPrefixReservedWhy(libPfx)))));
  } else if ((al_truthy(libP) && (!al_truthy(outObjP)))) {
    throw new Error("Target error: --lib requires --out-obj <path.o>");
  } else if ((al_truthy(libP) && (!(xaCmodXcmglobord(mod) === null)))) {
    throw new Error("FFI error: --lib mode forbids mutable defvar globals");
  } else if (((!al_truthy(outObjP)) && (!(exts === null)))) {
    throw new Error("FFI error: extern-c requires --out-obj <path.o> (not supported in static --out-elf mode)");
  } else if (((!al_truthy(libP)) && (!(exps === null)))) {
    throw new Error("FFI error: export-c requires --lib (C-callable exports run on the library lifecycle; use --out-obj <path.o> --lib)");
  } else {
    const effDeny = xaCapsEffDenyMask(mod);
    const _dok = (
      (effDeny === 0n)
        ? true
        : xaFfiCheckDeniedCapsLoop(xaCmodXcmfunord(mod), xaCmodFncaps(mod), effDeny)
    );
    const hasFfi = ((!(exts === null)) ? true : ((!(exps === null)) ? true : libP));
    if ((hasFfi === null)) {
      return mod;
    } else {
      const t0 = xaFfiSeedSymMap(["main", "_start"], symPfx, sym("reserved"), new Map());
      const t1 = xaFfiSeedSymMap(xaFfiLifecycleNames(libPfx), symPfx, sym("lifecycle"), t0);
      const t2 = xaFfiValidateExternsLoop(exts, isa, symPfx, xaCmodXcmfuns(mod), t1);
      const tt = xaCmodTyptbl(mod);
      const ftypes = ((tt === null) ? null : head(tt));
      const stypes = ((tt === null) ? null : head(tail(tt)));
      const palImports = ((exps === null) ? null : xaAirRtPalImportNames());
      const _t3 = xaFfiValidateExportsLoop(exps, mod, isa, symPfx, xaCmodXcmfuns(mod), ftypes, stypes, xaCmodUtbl(mod), palImports, t2);
      return mod;
    }
  }
}

/** Tail-recursively collect and parse `(extern-c ...)` and `(export-c ...)` forms from a top-level form list. */
export function xaFfiCollectDeclsLoop(forms: unknown, exts: unknown, exps: unknown): unknown {
  if ((forms === null)) {
    return cons(reverse(exts), reverse(exps));
  } else {
    const f = head(forms);
    const rem = tail(forms);
    if ((pairp(f) && symbolp(head(f)))) {
      const hn = stringDowncase(String(head(f)));
      if (al_equal(hn, "extern-c")) {
        return xaFfiCollectDeclsLoop(rem, cons(xaFfiParseExtern(f), exts), exps);
      } else if (al_equal(hn, "export-c")) {
        return xaFfiCollectDeclsLoop(rem, exts, cons(xaFfiParseExport(f), exps));
      } else {
        return xaFfiCollectDeclsLoop(rem, exts, exps);
      }
    } else {
      return xaFfiCollectDeclsLoop(rem, exts, exps);
    }
  }
}

/** Collect and parse all `(extern-c ...)` and `(export-c ...)` declarations from `forms`, returning `(externs . exports)`. */
export function xaFfiCollectDecls(forms: unknown): unknown {
  return xaFfiCollectDeclsLoop(forms, null, null);
}

/** Convert an ASCII string to uppercase for deterministic C header include guards. */
export function xaFfiUpperAsciiLoop(s: unknown, i: unknown, n: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return acc;
  } else {
    const c = al_at(s, i);
    const ch = (
      ((c >= 97n) && (c <= 122n))
        ? al_sub("ABCDEFGHIJKLMNOPQRSTUVWXYZ", al_wrap((c - 97n)), al_wrap((c - 96n)))
        : al_sub(s, i, al_wrap((i + 1n)))
    );
    return xaFfiUpperAsciiLoop(s, al_wrap((i + 1n)), n, (acc + ch));
  }
}

/** Return the uppercase ASCII version of string `s`. */
export function xaFfiUpperAscii(s: unknown): unknown {
  return xaFfiUpperAsciiLoop(s, 0n, al_len(s), "");
}

/** Map an FFI boundary type string to its C99 type spelling for `--emit-header`. */
export function xaFfiTypeToC99(ty: unknown): unknown {
  if (al_equal(ty, "i64")) {
    return "int64_t";
  } else if (al_equal(ty, "u64")) {
    return "uint64_t";
  } else if (al_equal(ty, "i32")) {
    return "int32_t";
  } else if (al_equal(ty, "u32")) {
    return "uint32_t";
  } else if (al_equal(ty, "f64")) {
    return "double";
  } else if (al_equal(ty, "f32")) {
    return "float";
  } else if (al_equal(ty, "bool")) {
    return "bool";
  } else if (al_equal(ty, "c-ptr")) {
    return "void *";
  } else if (al_equal(ty, "c-str")) {
    return "const char *";
  } else if (al_equal(ty, "void")) {
    return "void";
  } else {
    throw new Error(("FFI error: unknown FFI type for C99 header: " + String(ty)));
  }
}

/** Test whether `s` is a C99 or C++ keyword that cannot be used bare as a parameter name in a header. */
export function xaFfiCKeywordP(s: unknown): unknown {
  return xaFfiStrInP(s, [
    "auto",
    "break",
    "case",
    "char",
    "const",
    "continue",
    "default",
    "do",
    "double",
    "else",
    "enum",
    "extern",
    "float",
    "for",
    "goto",
    "if",
    "inline",
    "int",
    "long",
    "register",
    "restrict",
    "return",
    "short",
    "signed",
    "sizeof",
    "static",
    "struct",
    "switch",
    "typedef",
    "union",
    "unsigned",
    "void",
    "volatile",
    "while",
    "bool",
    "true",
    "false",
    "class",
    "namespace",
    "template",
    "typename",
    "new",
    "delete",
    "operator",
    "private",
    "protected",
    "public",
    "virtual",
    "this",
    "try",
    "catch",
    "throw",
    "using",
    "nullptr"
  ]);
}

/** Replace non-C-identifier characters in parameter name `s` with `_` for clean C99/C++ prototypes. */
export function xaFfiSanitizeParamLoop(s: unknown, i: unknown, n: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return acc;
  } else {
    const c = al_at(s, i);
    const ch = (al_truthy(xaFfiCIdentContP(c)) ? al_sub(s, i, al_wrap((i + 1n))) : "_");
    return xaFfiSanitizeParamLoop(s, al_wrap((i + 1n)), n, (acc + ch));
  }
}

/** Produce a valid, non-keyword C99/C++ parameter identifier from an Alien parameter name and index. */
export function xaFfiCParamName(raw: unknown, idx: unknown): unknown {
  const s0 = (
    (stringp(raw) && (al_len(raw) > 0n))
      ? xaFfiSanitizeParamLoop(raw, 0n, al_len(raw), "")
      : ("arg" + String(idx))
  );
  const s1 = (al_truthy(xaFfiCIdentStartP(al_at(s0, 0n))) ? s0 : ("p_" + s0));
  if (al_truthy(xaFfiCKeywordP(s1))) {
    return ("p_" + s1);
  } else {
    return s1;
  }
}

/** Format a C99 declaration pair (`type` + `name`) without a redundant space after `*`. */
export function xaFfiC99Decl(cty: unknown, name: unknown): unknown {
  const n = al_len(cty);
  if (((n > 0n) && (al_at(cty, al_wrap((n - 1n))) === 42n))) {
    return (cty + name);
  } else {
    return (cty + (" " + name));
  }
}

/** Suffix a colliding C99 parameter candidate with _<k> until unique in seen. */
export function xaFfiC99DedupParamK(cand: unknown, k: unknown, seen: unknown): unknown {
  const nm = (cand + ("_" + String(k)));
  if ((!seen.has(nm))) {
    return nm;
  } else {
    return xaFfiC99DedupParamK(cand, al_wrap((k + 1n)), seen);
  }
}

/** Resolve a sanitized C99 parameter name against seen names, appending _<idx> on collision. */
export function xaFfiC99DedupParam(base: unknown, idx: unknown, seen: unknown): unknown {
  if ((!seen.has(base))) {
    return base;
  } else {
    const cand = (base + ("_" + String(idx)));
    if ((!seen.has(cand))) {
      return cand;
    } else {
      return xaFfiC99DedupParamK(cand, 1n, seen);
    }
  }
}

/** Format a typed FFI parameter list into a C99 parameter list string (emitting `"void"` when empty). */
export function xaFfiC99ParamsLoop(ps: unknown, idx: unknown, seen: unknown, acc: unknown): unknown {
  if ((ps === null)) {
    if ((idx === 0n)) {
      return "void";
    } else {
      return acc;
    }
  } else {
    const p = head(ps);
    const pnm0 = xaFfiCParamName(head(p), idx);
    const pnm = xaFfiC99DedupParam(pnm0, idx, seen);
    const nseen = mapPut(seen, pnm, true);
    const cty = xaFfiTypeToC99(tail(p));
    const decl = xaFfiC99Decl(cty, pnm);
    const nacc = ((idx === 0n) ? decl : (acc + (", " + decl)));
    return xaFfiC99ParamsLoop(tail(ps), al_wrap((idx + 1n)), nseen, nacc);
  }
}

/** Format all `(export-c ...)` entries into C99 function prototype lines. */
export function xaFfiEmitExportsLoop(exps: unknown, acc: unknown): unknown {
  if ((exps === null)) {
    return acc;
  } else {
    const d = head(exps);
    const csym = xaFfiExpCSym(d);
    const ps = xaFfiExpParams(d);
    const rty = xaFfiExpRet(d);
    const retC = xaFfiTypeToC99(rty);
    const psC = xaFfiC99ParamsLoop(ps, 0n, new Map(), "");
    const line = (xaFfiC99Decl(retC, csym) + ("(" + (psC + ");\n")));
    return xaFfiEmitExportsLoop(tail(exps), (acc + line));
  }
}

/** Concatenate a list of strings in order into a single string. */
export function xaFfiJoinStrs(xs: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return acc;
  } else {
    return xaFfiJoinStrs(tail(xs), (acc + head(xs)));
  }
}

/** Emit a deterministic, C99/C++-compatible header declaring the 5 lifecycle exports and every `(export-c ...)` entry. */
export function xaFfiEmitHeader(exports: unknown, libPfx: unknown): unknown {
  const pfx = ((libPfx === null) ? "" : libPfx);
  if ((xaFfiLibPrefixValidP(pfx) === null)) {
    throw new Error(("FFI error: invalid --lib-prefix identifier: " + String(pfx)));
  } else {
    const guard = (
      (al_len(pfx) > 0n)
        ? ("ALIEN_FFI_" + (xaFfiUpperAscii(pfx) + "_EXPORTS_H"))
        : "ALIEN_FFI_EXPORTS_H"
    );
    const hdr = xaFfiJoinStrs([
      "/* Auto-generated by Alien (--emit-header). Do not edit by hand.\n",
      " *\n",
      " * Safety and ABI Contract (v1):\n",
      " * - c-str is param-only in v1 (disallowed as return values).\n",
      " * - ",
      pfx,
      "alien_last_error() returns a thread-local NUL-terminated UTF-8\n",
      " *   error string (or NULL) valid until the next Alien call or thread\n",
      " *   detach on the same thread.\n",
      " * - Throwing C++ exceptions, calling longjmp(), or POSIX thread\n",
      " *   cancellation across active Alien frames is Undefined Behavior.\n",
      " * - The host must quiesce all concurrent calls into this library and\n",
      " *   detach or join all worker threads before calling\n",
      " *   ",
      pfx,
      "alien_lib_shutdown() or dlclose().\n",
      " */\n#ifndef ",
      guard,
      "\n#define ",
      guard,
      "\n\n"
    ], "");
    const incs = ("#include <stdint.h>\n#include <stddef.h>\n#include <stdbool.h>\n\n" + "#ifdef __cplusplus\nextern \"C\" {\n#endif\n\n");
    const life = xaFfiJoinStrs([
      "/* Alien library lifecycle and error-reporting exports */\n",
      "uint32_t ",
      pfx,
      "alien_abi_version(void);\n",
      "int32_t ",
      pfx,
      "alien_lib_init(void);\n",
      "int32_t ",
      pfx,
      "alien_lib_thread_detach(void);\n",
      "int32_t ",
      pfx,
      "alien_lib_shutdown(void);\n",
      "const char *",
      pfx,
      "alien_last_error(void);\n\n"
    ], "");
    const body = (
      (exports === null)
        ? ""
        : ("/* User-exported Alien functions (export-c) */\n" + (xaFfiEmitExportsLoop(exports, "") + "\n"))
    );
    const ftr = ("#ifdef __cplusplus\n}\n#endif\n\n#endif /* " + (guard + " */\n"));
    return xaFfiJoinStrs([hdr, incs, life, body, ftr], "");
  }
}

