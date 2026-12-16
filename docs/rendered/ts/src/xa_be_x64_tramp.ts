// [Alien pure view (ts) | 126 fns, 0 structs | 0 effectful]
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

/** Parse unsigned decimal integer in `s[i..end)`. */
// local
function xaBeX64TrampDecUint(s: unknown, i: unknown, end: unknown, acc: unknown): unknown {
  if ((i >= end)) {
    return acc;
  } else {
    return xaBeX64TrampDecUint(s, al_wrap((i + 1n)), end, al_wrap((al_wrap((acc * 10n)) + al_wrap((al_at(s, i) - 48n)))));
  }
}

/** Parse signed decimal integer in `s[i..end)` (optional leading `-` at `i` only). */
// local
function xaBeX64TrampDecInt(s: unknown, i: unknown, end: unknown): unknown {
  if (((i < end) && (al_at(s, i) === 45n))) {
    return al_wrap((0n - xaBeX64TrampDecUint(s, al_wrap((i + 1n)), end, 0n)));
  } else {
    return xaBeX64TrampDecUint(s, i, end, 0n);
  }
}

/**
 * Decode one space-separated instruction segment `s[i..end)` into `(op a1 ...)`.
 * Grammar: non-empty single-space-separated tokens where signed integers start with `0-9` or `-` followed by `0-9`,
 * and all other tokens are raw symbol/condition strings (no spaces, quotes, or `;`).
 */
// local
function xaBeX64TrampDecIns(s: unknown, i: unknown, end: unknown, acc: unknown): unknown {
  if ((i >= end)) {
    return reverse(acc);
  } else {
    const sp = stringFind(s, " ", i);
    const nx = (((sp < 0n) || (sp > end)) ? end : sp);
    const b0 = al_at(s, i);
    const isInt = (
      ((b0 >= 48n) && (b0 <= 57n))
        ? true
        : (
          (b0 === 45n)
            ? (
              (al_wrap((i + 1n)) < nx)
                ? (() => {
                  const b1 = al_at(s, al_wrap((i + 1n)));
                  return (al_bool((b1 >= 48n)) && al_bool((b1 <= 57n)));
                })()
                : null
            )
            : null
        )
    );
    const tok = (al_truthy(isInt) ? xaBeX64TrampDecInt(s, i, nx) : al_sub(s, i, nx));
    return xaBeX64TrampDecIns(s, al_wrap((nx + 1n)), end, cons(tok, acc));
  }
}

/** Decode `;`-separated constant x86-64 IR instructions from compact string `spec` onto reversed accumulator `acc`. */
// local
function xaBeX64TrampEmitConstLoop(spec: unknown, i: unknown, n: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return acc;
  } else {
    const sc = stringFind(spec, ";", i);
    const end = ((sc < 0n) ? n : sc);
    return xaBeX64TrampEmitConstLoop(spec, al_wrap((end + 1n)), n, cons(xaBeX64TrampDecIns(spec, i, end, null), acc));
  }
}

/** Append constant x86-64 IR instructions encoded in `spec` onto reversed accumulator `acc`. */
// local
function xaBeX64TrampEmitConst(spec: unknown, acc: unknown): unknown {
  return xaBeX64TrampEmitConstLoop(spec, 0n, al_len(spec), acc);
}

/** Emit nil-fill (tagged 7) for all M counted GC slots [rbp-16 .. rbp-8*(M+1)] in one non-allocating block. */
export function xaBeX64TrampNilSlots(idx: unknown, m: unknown, acc: unknown): unknown {
  if ((idx >= m)) {
    return acc;
  } else {
    return xaBeX64TrampNilSlots(al_wrap((idx + 1n)), m, cons([142n, 5n, al_wrap((-16n - al_wrap((idx * 8n)))), 7n], acc));
  }
}

/** Save a list of TC offsets into [rbp + base-off - idx*8] onto reversed IR accumulator. */
export function xaBeX64TrampSaveTc(offs: unknown, idx: unknown, baseOff: unknown, acc: unknown): unknown {
  if ((offs === null)) {
    return acc;
  } else {
    const tcOff = head(offs);
    const slotOff = al_wrap((baseOff - al_wrap((idx * 8n))));
    const __th_1 = acc;
    const __th_2 = cons([70n, 11n, tcOff], __th_1);
    const __th_3 = cons([3n, 5n, slotOff, 11n], __th_2);
    return xaBeX64TrampSaveTc(tail(offs), al_wrap((idx + 1n)), baseOff, __th_3);
  }
}

/** Restore a list of TC offsets from [rbp + base-off - idx*8] onto reversed IR accumulator. */
export function xaBeX64TrampRestoreTc(offs: unknown, idx: unknown, baseOff: unknown, acc: unknown): unknown {
  if ((offs === null)) {
    return acc;
  } else {
    const tcOff = head(offs);
    const slotOff = al_wrap((baseOff - al_wrap((idx * 8n))));
    const __th_1 = acc;
    const __th_2 = cons([2n, 11n, 5n, slotOff], __th_1);
    const __th_3 = cons([71n, tcOff, 11n], __th_2);
    return xaBeX64TrampRestoreTc(tail(offs), al_wrap((idx + 1n)), baseOff, __th_3);
  }
}

/**
 * Emit host gs: restoration sequence (restoring previous TC[70032] via tc in r11 and host old_gs) using
 * r10 = outer_c_rsp; skips TC[70032] store and wrgsbase / arch_prctl when old_gs == tc (already installed).
 */
export function xaBeX64TrampEmitGsRestore(lprctl: unknown, ldone: unknown, acc: unknown): unknown {
  const __th_1 = acc;
  const __th_2 = cons([2n, 6n, 10n, 112n], __th_1);
  const __th_3 = xaBeX64TrampEmitConst("2 11 10 120;22 6 11", __th_2);
  const __th_4 = cons([5n, "e", ldone], __th_3);
  const __th_5 = xaBeX64TrampEmitConst("2 0 10 128;3 11 70032 0;16 11 rt_has_fsgsbase;28 11 11", __th_4);
  const __th_6 = cons([5n, "e", lprctl], __th_5);
  const __th_7 = cons([178n, 6n], __th_6);
  const __th_8 = cons([7n, ldone], __th_7);
  const __th_9 = cons([0n, lprctl], __th_8);
  const __th_10 = cons([4n, 0n, 158n], __th_9);
  const __th_11 = cons([4n, 7n, 4097n], __th_10);
  const __th_12 = cons([53n], __th_11);
  return cons([0n, ldone], __th_12);
}

/**
 * Emit tail host gs: restoration ending in `ret` (zero `jmp` on the fast FSGSBASE path), restoring TC[70032]
 * via `tc` (`r11`) only when `old_gs != tc`.
 */
// local
function xaBeX64TrampEmitGsRestoreRet(lprctl: unknown, ldone: unknown, acc: unknown): unknown {
  const __th_1 = acc;
  const __th_2 = xaBeX64TrampEmitConst("2 6 10 112;2 11 10 120;22 6 11", __th_1);
  const __th_3 = cons([5n, "e", ldone], __th_2);
  const __th_4 = xaBeX64TrampEmitConst("2 0 10 128;3 11 70032 0;16 11 rt_has_fsgsbase;28 11 11", __th_3);
  const __th_5 = cons([5n, "e", lprctl], __th_4);
  const __th_6 = cons([178n, 6n], __th_5);
  const __th_7 = cons([0n, ldone], __th_6);
  const __th_8 = cons([21n], __th_7);
  const __th_9 = cons([0n, lprctl], __th_8);
  const __th_10 = xaBeX64TrampEmitConst("4 0 158;4 7 4097;53", __th_9);
  return cons([21n], __th_10);
}

/** Save only the incoming C GPR argument registers (0..ngpr-1) into [rsp + 0..40]. */
export function xaBeX64TrampSaveGprs(i: unknown, n: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return acc;
  } else {
    const reg = nth(i, [7n, 6n, 2n, 1n, 8n, 9n]);
    return xaBeX64TrampSaveGprs(al_wrap((i + 1n)), n, cons([3n, 4n, al_wrap((i * 8n)), reg], acc));
  }
}

/** Save only the incoming C XMM argument registers (0..nfpr-1) into [rsp + 48..104]. */
export function xaBeX64TrampSaveFprs(i: unknown, n: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return acc;
  } else {
    return xaBeX64TrampSaveFprs(al_wrap((i + 1n)), n, cons([96n, 4n, al_wrap((48n + al_wrap((i * 8n)))), i], acc));
  }
}

/** Load marshaled Alien val arguments from GC slots [rbp - 16 - idx*8] into Alien SysV GPR arg registers (and gs:[512..] if >6 args). */
export function xaBeX64TrampLoadAlienArgs(idx: unknown, n: unknown, acc: unknown): unknown {
  if ((idx >= n)) {
    if ((n > 6n)) {
      return cons([150n, 200n, al_wrap((n - 6n))], acc);
    } else {
      return acc;
    }
  } else {
    const slotOff = al_wrap((-16n - al_wrap((idx * 8n))));
    if ((idx < 6n)) {
      const reg = nth(idx, [7n, 6n, 2n, 1n, 8n, 9n]);
      return xaBeX64TrampLoadAlienArgs(al_wrap((idx + 1n)), n, cons([2n, reg, 5n, slotOff], acc));
    } else {
      const exOff = al_wrap((512n + al_wrap((al_wrap((idx - 6n)) * 8n))));
      const __th_1 = acc;
      const __th_2 = cons([2n, 11n, 5n, slotOff], __th_1);
      const __th_3 = cons([71n, exOff, 11n], __th_2);
      return xaBeX64TrampLoadAlienArgs(al_wrap((idx + 1n)), n, __th_3);
    }
  }
}

/**
 * Emit return-value unmarshaling directly from `rax` into `[outer_c_rsp + 0]`, inlining register-only fixnum fast
 * paths for scalar returns (non-allocating `rt_ffi_val_to_*` slow fallbacks).
 */
export function xaBeX64TrampUnmarshalRet(retTy: unknown, outerOff: unknown, cSym: unknown, acc: unknown): unknown {
  if (al_equal(retTy, "void")) {
    return acc;
  } else if ((al_equal(retTy, "i64") || al_equal(retTy, "int"))) {
    const lSl = (".Ltramp_ri64s_" + cSym);
    const lDn = (".Ltramp_ri64d_" + cSym);
    const __th_1 = acc;
    const __th_2 = cons([13n, 0n, 7n], __th_1);
    const __th_3 = cons([5n, "ne", lSl], __th_2);
    const __th_4 = cons([36n, 0n, 3n], __th_3);
    const __th_5 = cons([7n, lDn], __th_4);
    const __th_6 = cons([0n, lSl], __th_5);
    const __th_7 = xaBeX64TrampEmitConst("1 7 0;9 rt_ffi_val_to_i64", __th_6);
    const __th_8 = cons([0n, lDn], __th_7);
    const __th_9 = cons([2n, 10n, 5n, outerOff], __th_8);
    return cons([3n, 10n, 0n, 0n], __th_9);
  } else if ((al_equal(retTy, "u64") || al_equal(retTy, "c-ptr"))) {
    const lSl = (".Ltramp_ru64s_" + cSym);
    const lDn = (".Ltramp_ru64d_" + cSym);
    const __th_1 = acc;
    const __th_2 = cons([13n, 0n, 7n], __th_1);
    const __th_3 = cons([5n, "ne", lSl], __th_2);
    const __th_4 = cons([28n, 0n, 0n], __th_3);
    const __th_5 = cons([5n, "l", lSl], __th_4);
    const __th_6 = cons([36n, 0n, 3n], __th_5);
    const __th_7 = cons([7n, lDn], __th_6);
    const __th_8 = cons([0n, lSl], __th_7);
    const __th_9 = xaBeX64TrampEmitConst("1 7 0;9 rt_ffi_val_to_u64", __th_8);
    const __th_10 = cons([0n, lDn], __th_9);
    const __th_11 = cons([2n, 10n, 5n, outerOff], __th_10);
    return cons([3n, 10n, 0n, 0n], __th_11);
  } else if (al_equal(retTy, "i32")) {
    const lSl = (".Ltramp_ri32s_" + cSym);
    const lDn = (".Ltramp_ri32d_" + cSym);
    const __th_1 = acc;
    const __th_2 = cons([13n, 0n, 7n], __th_1);
    const __th_3 = cons([5n, "ne", lSl], __th_2);
    const __th_4 = xaBeX64TrampEmitConst("1 11 0;36 11 3;145 32 1 11;22 11 1", __th_3);
    const __th_5 = cons([5n, "ne", lSl], __th_4);
    const __th_6 = cons([1n, 0n, 11n], __th_5);
    const __th_7 = cons([7n, lDn], __th_6);
    const __th_8 = cons([0n, lSl], __th_7);
    const __th_9 = xaBeX64TrampEmitConst("1 7 0;9 rt_ffi_val_to_i32", __th_8);
    const __th_10 = cons([0n, lDn], __th_9);
    const __th_11 = cons([2n, 10n, 5n, outerOff], __th_10);
    return cons([3n, 10n, 0n, 0n], __th_11);
  } else if (al_equal(retTy, "u32")) {
    const lSl = (".Ltramp_ru32s_" + cSym);
    const lDn = (".Ltramp_ru32d_" + cSym);
    const __th_1 = acc;
    const __th_2 = cons([13n, 0n, 7n], __th_1);
    const __th_3 = cons([5n, "ne", lSl], __th_2);
    const __th_4 = xaBeX64TrampEmitConst("1 11 0;35 11 35;28 11 11", __th_3);
    const __th_5 = cons([5n, "ne", lSl], __th_4);
    const __th_6 = cons([35n, 0n, 3n], __th_5);
    const __th_7 = cons([7n, lDn], __th_6);
    const __th_8 = cons([0n, lSl], __th_7);
    const __th_9 = xaBeX64TrampEmitConst("1 7 0;9 rt_ffi_val_to_u32", __th_8);
    const __th_10 = cons([0n, lDn], __th_9);
    const __th_11 = cons([2n, 10n, 5n, outerOff], __th_10);
    return cons([3n, 10n, 0n, 0n], __th_11);
  } else if (al_equal(retTy, "bool")) {
    const __th_1 = acc;
    const __th_2 = xaBeX64TrampEmitConst("10 0 7;140 ne 0;141 0", __th_1);
    const __th_3 = cons([2n, 10n, 5n, outerOff], __th_2);
    return cons([3n, 10n, 0n, 0n], __th_3);
  } else if (al_equal(retTy, "f64")) {
    const __th_1 = acc;
    const __th_2 = xaBeX64TrampEmitConst("1 7 0;9 rt_ffi_val_to_f64", __th_1);
    const __th_3 = cons([2n, 10n, 5n, outerOff], __th_2);
    return cons([96n, 10n, 0n, 0n], __th_3);
  } else if (al_equal(retTy, "f32")) {
    const __th_1 = acc;
    const __th_2 = xaBeX64TrampEmitConst("1 7 0;9 rt_ffi_val_to_f64;117 0 0", __th_1);
    const __th_3 = cons([2n, 10n, 5n, outerOff], __th_2);
    return cons([115n, 10n, 0n, 0n], __th_3);
  } else {
    throw new Error(("xa-be-x64-emit-export-c-tramp: unsupported FFI return type: " + retTy));
  }
}

/** Emit SysV gs: x86-64 C-ABI export trampoline IR by delegating to the unified FFI v2 trampoline. */
export function xaBeX64EmitExportCTrampLblOpts(exportDecl: unknown, libPfx: unknown, alienFnLbl: unknown): unknown {
  return xaBeX64EmitExportCTrampSysvV2Err(xaFfiExpCSym(exportDecl), (stringp(alienFnLbl) ? alienFnLbl : al_str(xaFfiExpAlienFn(exportDecl))), xaFfiExpParams(exportDecl), al_str(xaFfiExpRet(exportDecl)), null, xaFfiExpOnError(exportDecl));
}

/** Emit x86-64 C-ABI export trampoline IR for one export-c declaration targeting resolved AIR label alien-fn-lbl. */
export function xaBeX64EmitExportCTrampLbl(exportDecl: unknown, libPfx: unknown, alienFnLbl: unknown): unknown {
  return xaBeX64EmitExportCTrampLblOpts(exportDecl, libPfx, alienFnLbl);
}

/** Emit x86-64 C-ABI export trampoline IR for one export-c declaration per §§5.3-5.4. */
export function xaBeX64EmitExportCTramp(exportDecl: unknown, libPfx: unknown): unknown {
  return xaBeX64EmitExportCTrampLbl(exportDecl, libPfx, al_str(xaFfiExpAlienFn(exportDecl)));
}

/** Emit the 13 R2 ext-bytes C-ABI tail-jump wrappers with `--lib-prefix` applied. */
export function xaBeX64EmitEbLifecycleWrappers(pfx: unknown): unknown {
  return [
    [0n, (pfx + "alien_ext_bytes_registry_init")],
    [7n, "rt_lib_ext_bytes_registry_init"],
    [0n, (pfx + "alien_ext_bytes_bind_registry")],
    [7n, "rt_lib_ext_bytes_bind_registry"],
    [0n, (pfx + "alien_ext_bytes_disable_host_reg")],
    [7n, "rt_lib_ext_bytes_disable_host_reg"],
    [0n, (pfx + "alien_ext_bytes_set_va_cap")],
    [7n, "rt_lib_ext_bytes_set_va_cap"],
    [0n, (pfx + "alien_ext_bytes_va_reserve")],
    [7n, "rt_lib_ext_bytes_va_reserve"],
    [0n, (pfx + "alien_ext_bytes_va_release")],
    [7n, "rt_lib_ext_bytes_va_release"],
    [0n, (pfx + "alien_ext_bytes_va_quarantine_raw")],
    [7n, "rt_lib_ext_bytes_va_quarantine_raw"],
    [0n, (pfx + "alien_ext_bytes_register")],
    [7n, "rt_lib_ext_bytes_register"],
    [0n, (pfx + "alien_ext_bytes_pin")],
    [7n, "rt_lib_ext_bytes_pin"],
    [0n, (pfx + "alien_ext_bytes_unpin")],
    [7n, "rt_lib_ext_bytes_unpin"],
    [0n, (pfx + "alien_ext_bytes_revoke")],
    [7n, "rt_lib_ext_bytes_revoke"],
    [0n, (pfx + "alien_ext_bytes_force_revoke_tag")],
    [7n, "rt_lib_ext_bytes_force_revoke_tag"],
    [0n, (pfx + "alien_ext_bytes_force_revoke_thread")],
    [7n, "rt_lib_ext_bytes_force_revoke_thread"]
  ];
}

/** Emit the 6 core C-ABI library lifecycle wrappers (plus 13 R2 ext-bytes wrappers when `eb-p`), `rt_lib_enter`, and `rt_lib_run_init_on_tc`. */
export function xaBeX64EmitLibLifecycleWrappersOpt(libPfx: unknown, ebP: unknown): unknown {
  const pfx = (stringp(libPfx) ? libPfx : "");
  return xaAppendFast(
    (al_truthy(ebP) ? xaBeX64EmitEbLifecycleWrappers(pfx) : null),
    xaAppendFast(
      [
        [0n, (pfx + "alien_abi_version")],
        [4n, 0n, 1n],
        [21n],
        [0n, (pfx + "alien_lib_init")],
        [7n, "rt_lib_init"],
        [0n, (pfx + "alien_lib_thread_detach")],
        [7n, "rt_lib_thread_detach"],
        [0n, (pfx + "alien_lib_thread_trim")],
        [7n, "rt_lib_thread_trim"],
        [0n, (pfx + "alien_lib_shutdown")],
        [7n, "rt_lib_shutdown"],
        [0n, (pfx + "alien_last_error")],
        [7n, "rt_lib_last_error"],
        [0n, "rt_lib_enter"],
        [12n, 4n, 8n],
        [16n, 0n, "rt_lib_init_state"],
        [10n, 0n, 1n],
        [5n, "ne", ".Lrt_lib_enter_slow"],
        [16n, 7n, "rt_lib_tc_key"],
        [9n, "pthread_getspecific"],
        [28n, 0n, 0n],
        [5n, "e", ".Lrt_lib_enter_slow"],
        [0n, ".Lrt_lib_enter_got"],
        [16n, 11n, "rt_has_fsgsbase"],
        [28n, 11n, 11n],
        [5n, "e", ".Lrt_lib_enter_prctl"],
        [177n, 2n],
        [22n, 0n, 2n],
        [5n, "e", ".Lrt_lib_enter_gs_done"],
        [178n, 0n],
        [0n, ".Lrt_lib_enter_gs_done"],
        [11n, 4n, 8n],
        [21n],
        [0n, ".Lrt_lib_enter_slow"],
        [9n, "rt_lib_attach_tc_slow"],
        [28n, 0n, 0n],
        [5n, "ne", ".Lrt_lib_enter_got"],
        [163n, 2n, 2n],
        [11n, 4n, 8n],
        [21n],
        [0n, ".Lrt_lib_enter_prctl"],
        [1n, 8n, 0n],
        [12n, 4n, 16n],
        [4n, 0n, 158n],
        [4n, 7n, 4100n],
        [1n, 6n, 4n],
        [53n],
        [2n, 2n, 4n, 0n],
        [22n, 8n, 2n],
        [5n, "e", ".Lrt_lib_enter_prdone"],
        [4n, 0n, 158n],
        [4n, 7n, 4097n],
        [1n, 6n, 8n],
        [53n],
        [2n, 2n, 4n, 0n],
        [0n, ".Lrt_lib_enter_prdone"],
        [1n, 0n, 8n],
        [11n, 4n, 24n],
        [21n],
        [0n, "rt_lib_run_init_on_tc"],
        [18n, 3n],
        [18n, 5n],
        [18n, 12n],
        [18n, 13n],
        [18n, 14n],
        [18n, 15n],
        [12n, 4n, 24n],
        [3n, 4n, 8n, 7n],
        [16n, 11n, "rt_has_fsgsbase"],
        [10n, 11n, 0n],
        [5n, "e", ".Lrt_init_gs_prctl"],
        [177n, 2n],
        [3n, 4n, 0n, 2n],
        [178n, 7n],
        [7n, ".Lrt_init_gs_done"],
        [0n, ".Lrt_init_gs_prctl"],
        [4n, 0n, 158n],
        [4n, 7n, 4100n],
        [1n, 6n, 4n],
        [53n],
        [4n, 0n, 158n],
        [4n, 7n, 4097n],
        [2n, 6n, 4n, 8n],
        [53n],
        [0n, ".Lrt_init_gs_done"],
        [2n, 2n, 4n, 0n],
        [71n, 70032n, 2n],
        [70n, 12n, 70016n],
        [70n, 13n, 70024n],
        [4n, 3n, 7n],
        [4n, 14n, 7n],
        [4n, 15n, 7n],
        [1n, 10n, 4n],
        [20n, 0n],
        [1n, 5n, 4n],
        [20n, 0n],
        [12n, 4n, 16n],
        [3n, 5n, -16n, 10n],
        [71n, 344n, 5n],
        [71n, 352n, 4n],
        [15n, 11n, ".Lrt_init_catch"],
        [71n, 360n, 11n],
        [150n, 320n, 3n],
        [9n, "rt_lib_init_globals_on_tc"],
        [71n, 70016n, 12n],
        [71n, 70024n, 13n],
        [2n, 10n, 5n, -16n],
        [1n, 4n, 10n],
        [4n, 3n, 0n],
        [7n, ".Lrt_init_restore_gs"],
        [0n, ".Lrt_init_catch"],
        [4n, 3n, 7n],
        [4n, 14n, 7n],
        [4n, 15n, 7n],
        [1n, 7n, 0n],
        [9n, "rt_ffi_set_last_err_val"],
        [4n, 7n, 0n],
        [9n, "rt_ffi_cleanup_unwind"],
        [71n, 70016n, 12n],
        [71n, 70024n, 13n],
        [2n, 10n, 5n, -16n],
        [1n, 4n, 10n],
        [4n, 3n, -1n],
        [0n, ".Lrt_init_restore_gs"],
        [2n, 6n, 4n, 0n],
        [16n, 11n, "rt_has_fsgsbase"],
        [10n, 11n, 0n],
        [5n, "e", ".Lrt_init_rs_prctl"],
        [178n, 6n],
        [7n, ".Lrt_init_done"],
        [0n, ".Lrt_init_rs_prctl"],
        [4n, 0n, 158n],
        [4n, 7n, 4097n],
        [53n],
        [0n, ".Lrt_init_done"],
        [1n, 0n, 3n],
        [11n, 4n, 24n],
        [19n, 15n],
        [19n, 14n],
        [19n, 13n],
        [19n, 12n],
        [19n, 5n],
        [19n, 3n],
        [21n]
      ],
      xaBeX64EmitGsRunTrimGc()
    )
  );
}

/** Emit `%gs:` internal `rt_lib_run_trim_gc_on_tc(rdi=tc) -> 0/-1`: safely runs a major GC on an idle attached `--lib` TC. */
// local
function xaBeX64EmitGsRunTrimGc(): unknown {
  return [
    [0n, "rt_lib_run_trim_gc_on_tc"],
    [18n, 3n],
    [18n, 5n],
    [18n, 12n],
    [18n, 13n],
    [18n, 14n],
    [18n, 15n],
    [12n, 4n, 24n],
    [3n, 4n, 8n, 7n],
    [16n, 11n, "rt_has_fsgsbase"],
    [10n, 11n, 0n],
    [5n, "e", ".Lrt_tgc_gs_prctl"],
    [177n, 2n],
    [3n, 4n, 0n, 2n],
    [178n, 7n],
    [7n, ".Lrt_tgc_gs_done"],
    [0n, ".Lrt_tgc_gs_prctl"],
    [4n, 0n, 158n],
    [4n, 7n, 4100n],
    [1n, 6n, 4n],
    [53n],
    [4n, 0n, 158n],
    [4n, 7n, 4097n],
    [2n, 6n, 4n, 8n],
    [53n],
    [0n, ".Lrt_tgc_gs_done"],
    [2n, 2n, 4n, 0n],
    [71n, 70032n, 2n],
    [70n, 12n, 70016n],
    [70n, 13n, 70024n],
    [4n, 3n, 7n],
    [4n, 14n, 7n],
    [4n, 15n, 7n],
    [1n, 10n, 4n],
    [20n, 0n],
    [1n, 5n, 4n],
    [20n, 0n],
    [12n, 4n, 16n],
    [3n, 5n, -16n, 10n],
    [150n, 200n, 0n],
    [150n, 224n, 0n],
    [150n, 208n, 0n],
    [150n, 63392n, 0n],
    [71n, 344n, 5n],
    [71n, 352n, 4n],
    [15n, 11n, ".Lrt_tgc_catch"],
    [71n, 360n, 11n],
    [150n, 320n, 3n],
    [150n, 70040n, 1n],
    [9n, "rt_lib_trim_gc_body"],
    [71n, 70016n, 12n],
    [71n, 70024n, 13n],
    [150n, 200n, 0n],
    [150n, 224n, 0n],
    [150n, 208n, 0n],
    [150n, 70040n, 0n],
    [2n, 10n, 5n, -16n],
    [1n, 4n, 10n],
    [4n, 3n, 0n],
    [7n, ".Lrt_tgc_restore_gs"],
    [0n, ".Lrt_tgc_catch"],
    [4n, 3n, 7n],
    [4n, 14n, 7n],
    [4n, 15n, 7n],
    [70n, 5n, 344n],
    [70n, 4n, 352n],
    [1n, 7n, 0n],
    [9n, "rt_ffi_set_last_err_val"],
    [70n, 11n, 73808n],
    [71n, 504n, 11n],
    [150n, 208n, 0n],
    [150n, 63392n, 0n],
    [150n, 200n, 0n],
    [150n, 224n, 0n],
    [150n, 320n, 3n],
    [71n, 70016n, 12n],
    [71n, 70024n, 13n],
    [150n, 70040n, 0n],
    [2n, 10n, 5n, -16n],
    [1n, 4n, 10n],
    [4n, 3n, -1n],
    [0n, ".Lrt_tgc_restore_gs"],
    [2n, 6n, 4n, 0n],
    [16n, 11n, "rt_has_fsgsbase"],
    [10n, 11n, 0n],
    [5n, "e", ".Lrt_tgc_rs_prctl"],
    [178n, 6n],
    [7n, ".Lrt_tgc_done"],
    [0n, ".Lrt_tgc_rs_prctl"],
    [4n, 0n, 158n],
    [4n, 7n, 4097n],
    [53n],
    [0n, ".Lrt_tgc_done"],
    [1n, 0n, 3n],
    [11n, 4n, 24n],
    [19n, 15n],
    [19n, 14n],
    [19n, 13n],
    [19n, 12n],
    [19n, 5n],
    [19n, 3n],
    [21n]
  ];
}

/** Compatibility wrapper emitting all 19 x86-64 `--lib` lifecycle wrappers (6 core + 13 ext-bytes). */
export function xaBeX64EmitLibLifecycleWrappers(libPfx: unknown): unknown {
  return xaBeX64EmitLibLifecycleWrappersOpt(libPfx, true);
}

/** Link a newly started standalone pthread's TC (`rbx`) into `rt_sa_thr_head` under `rt_sa_thr_lock`. */
// local
function xaBeX64PthreadSaLinkIr(): unknown {
  return [
    [3n, 3n, 70088n, 4n],
    [15n, 11n, "rt_sa_thr_lock"],
    [0n, ".Lrt_thr_sa_lk1"],
    [4n, 0n, 1n],
    [73n, 11n, 0n, 0n],
    [28n, 0n, 0n],
    [5n, "e", ".Lrt_thr_sa_in"],
    [75n],
    [7n, ".Lrt_thr_sa_lk1"],
    [0n, ".Lrt_thr_sa_in"],
    [16n, 10n, "rt_sa_thr_head"],
    [3n, 3n, 70096n, 10n],
    [142n, 3n, 70104n, 0n],
    [28n, 10n, 10n],
    [5n, "e", ".Lrt_thr_sa_h1"],
    [3n, 10n, 70104n, 3n],
    [0n, ".Lrt_thr_sa_h1"],
    [17n, "rt_sa_thr_head", 3n],
    [142n, 11n, 0n, 0n]
  ];
}

/** Unlink an exiting standalone pthread's TC (`rbx`) from `rt_sa_thr_head` under `rt_sa_thr_lock`. */
// local
function xaBeX64PthreadSaUnlinkIr(): unknown {
  return [
    [15n, 11n, "rt_sa_thr_lock"],
    [0n, ".Lrt_thr_sa_lk2"],
    [4n, 0n, 1n],
    [73n, 11n, 0n, 0n],
    [28n, 0n, 0n],
    [5n, "e", ".Lrt_thr_sa_out"],
    [75n],
    [7n, ".Lrt_thr_sa_lk2"],
    [0n, ".Lrt_thr_sa_out"],
    [2n, 10n, 3n, 70104n],
    [2n, 9n, 3n, 70096n],
    [28n, 10n, 10n],
    [5n, "e", ".Lrt_thr_sa_unh"],
    [3n, 10n, 70096n, 9n],
    [7n, ".Lrt_thr_sa_unn"],
    [0n, ".Lrt_thr_sa_unh"],
    [17n, "rt_sa_thr_head", 9n],
    [0n, ".Lrt_thr_sa_unn"],
    [28n, 9n, 9n],
    [5n, "e", ".Lrt_thr_sa_done"],
    [3n, 9n, 70104n, 10n],
    [0n, ".Lrt_thr_sa_done"],
    [142n, 3n, 70096n, 0n],
    [142n, 3n, 70104n, 0n],
    [142n, 11n, 0n, 0n]
  ];
}

/**
 * Emit SysV x86-64 pthread start trampoline (`rt_thr_pthread_start(void *desc)`), registering/unlinking the thread in
 * `rt_sa_thr_head` when `sa-p` (standalone object with export-c/ffi-callback) so standalone `rt_lib_enter` finds actors.
 */
export function xaBeX64EmitPthreadStartTramp(saP: unknown): unknown {
  return xaAppendFast(
    [
      [0n, "rt_thr_pthread_start"],
      [18n, 3n],
      [18n, 5n],
      [18n, 12n],
      [18n, 13n],
      [18n, 14n],
      [18n, 15n],
      [12n, 4n, 24n],
      [3n, 4n, 8n, 7n],
      [2n, 3n, 7n, 16n],
      [3n, 3n, 0n, 3n],
      [2n, 0n, 7n, 24n],
      [3n, 3n, 70032n, 0n],
      [16n, 11n, "rt_has_fsgsbase"],
      [10n, 11n, 0n],
      [5n, "e", ".Lrt_thr_start_prctl"],
      [178n, 3n],
      [7n, ".Lrt_thr_start_gs"],
      [0n, ".Lrt_thr_start_prctl"],
      [4n, 0n, 158n],
      [4n, 7n, 4097n],
      [1n, 6n, 3n],
      [53n],
      [0n, ".Lrt_thr_start_gs"],
      [70n, 12n, 16n],
      [70n, 13n, 24n],
      [70n, 0n, 504n],
      [10n, 0n, 0n],
      [5n, "ne", ".Lrt_thr_start_slok"],
      [1n, 0n, 4n],
      [12n, 0n, 262144n],
      [71n, 504n, 0n],
      [0n, ".Lrt_thr_start_slok"]
    ],
    xaAppendFast(
      (al_truthy(saP) ? xaBeX64PthreadSaLinkIr() : null),
      xaAppendFast(
        [
          [2n, 10n, 4n, 8n],
          [2n, 0n, 10n, 0n],
          [2n, 7n, 10n, 8n],
          [4n, 5n, 0n],
          [4n, 3n, 7n],
          [4n, 14n, 7n],
          [4n, 15n, 7n],
          [59n, 0n],
          [70n, 3n, 0n]
        ],
        xaAppendFast(
          (al_truthy(saP) ? xaBeX64PthreadSaUnlinkIr() : null),
          [
            [2n, 6n, 3n, 70032n],
            [16n, 11n, "rt_has_fsgsbase"],
            [10n, 11n, 0n],
            [5n, "e", ".Lrt_thr_end_prctl"],
            [178n, 6n],
            [7n, ".Lrt_thr_end_gs"],
            [0n, ".Lrt_thr_end_prctl"],
            [4n, 0n, 158n],
            [4n, 7n, 4097n],
            [53n],
            [0n, ".Lrt_thr_end_gs"],
            [11n, 4n, 24n],
            [19n, 15n],
            [19n, 14n],
            [19n, 13n],
            [19n, 12n],
            [19n, 5n],
            [19n, 3n],
            [163n, 0n, 0n],
            [21n]
          ]
        )
      )
    )
  );
}

/**
 * Emit Linux tc-r15 pthread start trampoline (`rt_thr_pthread_start(void *desc)`): pins r15=tc with zero %gs,
 * rdgsbase, wrgsbase, or arch_prctl touches and never scrubs r15=7.
 */
export function xaBeX64EmitPthreadStartTrampR15(saP: unknown): unknown {
  return xaAppendFast(
    [
      [0n, "rt_thr_pthread_start"],
      [18n, 3n],
      [18n, 5n],
      [18n, 12n],
      [18n, 13n],
      [18n, 14n],
      [18n, 15n],
      [12n, 4n, 24n],
      [3n, 4n, 8n, 7n],
      [2n, 15n, 7n, 16n],
      [3n, 15n, 0n, 15n],
      [2n, 0n, 7n, 24n],
      [3n, 15n, 70032n, 0n],
      [70n, 12n, 16n],
      [70n, 13n, 24n],
      [70n, 0n, 504n],
      [10n, 0n, 0n],
      [5n, "ne", ".Lrt_thr_start_slok"],
      [1n, 0n, 4n],
      [12n, 0n, 262144n],
      [71n, 504n, 0n],
      [0n, ".Lrt_thr_start_slok"]
    ],
    xaAppendFast(
      (al_truthy(saP) ? cons([1n, 3n, 15n], xaBeX64PthreadSaLinkIr()) : null),
      xaAppendFast(
        [
          [2n, 10n, 4n, 8n],
          [2n, 0n, 10n, 0n],
          [2n, 7n, 10n, 8n],
          [4n, 5n, 0n],
          [4n, 3n, 7n],
          [4n, 14n, 7n],
          [59n, 0n]
        ],
        xaAppendFast(
          (al_truthy(saP) ? cons([1n, 3n, 15n], xaBeX64PthreadSaUnlinkIr()) : null),
          [
            [11n, 4n, 24n],
            [19n, 15n],
            [19n, 14n],
            [19n, 13n],
            [19n, 12n],
            [19n, 5n],
            [19n, 3n],
            [163n, 0n, 0n],
            [21n]
          ]
        )
      )
    )
  );
}

/** Emit tc-r15 internal `rt_lib_run_init_on_tc(rdi=tc) -> 0/-1` (shared by POSIX tc-r15 and Win64). */
export function xaBeX64EmitTcR15RunInit(): unknown {
  return [
    [0n, "rt_lib_run_init_on_tc"],
    [18n, 3n],
    [18n, 5n],
    [18n, 12n],
    [18n, 13n],
    [18n, 14n],
    [18n, 15n],
    [12n, 4n, 8n],
    [1n, 5n, 4n],
    [1n, 15n, 7n],
    [70n, 12n, 70016n],
    [70n, 13n, 70024n],
    [4n, 3n, 7n],
    [4n, 14n, 7n],
    [1n, 10n, 4n],
    [4n, 11n, 0n],
    [3n, 4n, 0n, 11n],
    [20n, 0n],
    [12n, 4n, 24n],
    [3n, 5n, -16n, 10n],
    [71n, 344n, 5n],
    [71n, 352n, 4n],
    [15n, 11n, ".Lrt_init_catch"],
    [71n, 360n, 11n],
    [150n, 320n, 3n],
    [9n, "rt_lib_init_globals_on_tc"],
    [71n, 70016n, 12n],
    [71n, 70024n, 13n],
    [2n, 10n, 5n, -16n],
    [1n, 4n, 10n],
    [4n, 0n, 0n],
    [7n, ".Lrt_init_done"],
    [0n, ".Lrt_init_catch"],
    [4n, 3n, 7n],
    [4n, 14n, 7n],
    [1n, 7n, 0n],
    [9n, "rt_ffi_set_last_err_val"],
    [4n, 7n, 0n],
    [9n, "rt_ffi_cleanup_unwind"],
    [71n, 70016n, 12n],
    [71n, 70024n, 13n],
    [2n, 10n, 5n, -16n],
    [1n, 4n, 10n],
    [4n, 0n, -1n],
    [0n, ".Lrt_init_done"],
    [11n, 4n, 8n],
    [19n, 15n],
    [19n, 14n],
    [19n, 13n],
    [19n, 12n],
    [19n, 5n],
    [19n, 3n],
    [21n],
    [0n, "rt_lib_run_trim_gc_on_tc"],
    [18n, 3n],
    [18n, 5n],
    [18n, 12n],
    [18n, 13n],
    [18n, 14n],
    [18n, 15n],
    [12n, 4n, 8n],
    [1n, 15n, 7n],
    [70n, 12n, 70016n],
    [70n, 13n, 70024n],
    [4n, 3n, 7n],
    [4n, 14n, 7n],
    [1n, 10n, 4n],
    [20n, 0n],
    [1n, 5n, 4n],
    [20n, 0n],
    [12n, 4n, 16n],
    [3n, 5n, -16n, 10n],
    [150n, 200n, 0n],
    [150n, 224n, 0n],
    [150n, 208n, 0n],
    [150n, 63392n, 0n],
    [71n, 344n, 5n],
    [71n, 352n, 4n],
    [15n, 11n, ".Lrt_tgc_catch"],
    [71n, 360n, 11n],
    [150n, 320n, 3n],
    [150n, 70040n, 1n],
    [9n, "rt_lib_trim_gc_body"],
    [71n, 70016n, 12n],
    [71n, 70024n, 13n],
    [150n, 200n, 0n],
    [150n, 224n, 0n],
    [150n, 208n, 0n],
    [150n, 70040n, 0n],
    [2n, 10n, 5n, -16n],
    [1n, 4n, 10n],
    [4n, 0n, 0n],
    [7n, ".Lrt_tgc_done"],
    [0n, ".Lrt_tgc_catch"],
    [4n, 3n, 7n],
    [4n, 14n, 7n],
    [70n, 5n, 344n],
    [70n, 4n, 352n],
    [1n, 7n, 0n],
    [9n, "rt_ffi_set_last_err_val"],
    [70n, 11n, 73808n],
    [71n, 504n, 11n],
    [150n, 208n, 0n],
    [150n, 63392n, 0n],
    [150n, 200n, 0n],
    [150n, 224n, 0n],
    [150n, 320n, 3n],
    [71n, 70016n, 12n],
    [71n, 70024n, 13n],
    [150n, 70040n, 0n],
    [2n, 10n, 5n, -16n],
    [1n, 4n, 10n],
    [4n, 0n, -1n],
    [0n, ".Lrt_tgc_done"],
    [11n, 4n, 8n],
    [19n, 15n],
    [19n, 14n],
    [19n, 13n],
    [19n, 12n],
    [19n, 5n],
    [19n, 3n],
    [21n]
  ];
}

/**
 * Emit POSIX tc-r15 internal `rt_lib_enter` (inline rt_lib_init_state==1 -> pthread_getspecific fast path,
 * tail-jumping to rt_lib_attach_tc_slow on miss; zero %gs/FSGSBASE/arch_prctl) and `rt_lib_run_init_on_tc`.
 */
export function xaBeX64EmitPosixR15LibHelpers(): unknown {
  return xaAppendFast(
    [
      [0n, "rt_lib_enter"],
      [12n, 4n, 8n],
      [16n, 0n, "rt_lib_init_state"],
      [10n, 0n, 1n],
      [5n, "ne", ".Lrt_lib_enter_slow"],
      [16n, 7n, "rt_lib_tc_key"],
      [9n, "pthread_getspecific"],
      [28n, 0n, 0n],
      [5n, "e", ".Lrt_lib_enter_slow"],
      [11n, 4n, 8n],
      [21n],
      [0n, ".Lrt_lib_enter_slow"],
      [11n, 4n, 8n],
      [7n, "rt_lib_attach_tc_slow"]
    ],
    xaBeX64EmitTcR15RunInit()
  );
}

/**
 * Emit Win64 COFF internal `rt_lib_enter` (inline rt_lib_init_state==1 -> TlsGetValue(rcx) with 32B shadow space
 * + 8B alignment, tail-jumping to rt_lib_attach_tc_slow on miss; called inside GetLastError/SetLastError) and
 * `rt_lib_run_init_on_tc`.
 */
export function xaBeX64EmitWin64LibHelpers(): unknown {
  return xaAppendFast(
    [
      [0n, "rt_lib_enter"],
      [12n, 4n, 40n],
      [16n, 0n, "rt_lib_init_state"],
      [10n, 0n, 1n],
      [5n, "ne", ".Lrt_lib_enter_slow"],
      [16n, 1n, "rt_lib_tc_key"],
      [9n, "TlsGetValue"],
      [28n, 0n, 0n],
      [5n, "e", ".Lrt_lib_enter_slow"],
      [11n, 4n, 40n],
      [21n],
      [0n, ".Lrt_lib_enter_slow"],
      [11n, 4n, 40n],
      [7n, "rt_lib_attach_tc_slow"]
    ],
    xaBeX64EmitTcR15RunInit()
  );
}

/**
 * Emit SysV standalone `rt_lib_enter` stub: checks the main-thread stack anchor (`rt_sa_main_tc`/`rt_sa_main_sp_hi`)
 * lock-free and falls back to live spawned threads in `rt_sa_thr_head` under `rt_sa_thr_lock`, returning `old_gs` in
 * `rdx` and installing `gs: = tc` when needed (failing closed with 0 on foreign pthreads and before `main`).
 */
export function xaBeX64StandaloneCbEnterSysvIr(): unknown {
  return [
    [0n, "rt_lib_enter"],
    [16n, 0n, "rt_sa_main_tc"],
    [10n, 0n, 0n],
    [5n, "e", ".Lrt_sa_enter_fail"],
    [16n, 1n, "rt_sa_main_sp_hi"],
    [22n, 4n, 1n],
    [5n, "ae", ".Lrt_sa_enter_thr"],
    [2n, 1n, 0n, 504n],
    [12n, 1n, 65536n],
    [5n, "b", ".Lrt_sa_enter_ok"],
    [22n, 4n, 1n],
    [5n, "ae", ".Lrt_sa_enter_ok"],
    [0n, ".Lrt_sa_enter_thr"],
    [16n, 0n, "rt_sa_thr_head"],
    [28n, 0n, 0n],
    [5n, "e", ".Lrt_sa_enter_fail"],
    [15n, 11n, "rt_sa_thr_lock"],
    [0n, ".Lrt_sa_enter_lk"],
    [4n, 1n, 1n],
    [73n, 11n, 0n, 1n],
    [28n, 1n, 1n],
    [5n, "e", ".Lrt_sa_enter_scan"],
    [75n],
    [7n, ".Lrt_sa_enter_lk"],
    [0n, ".Lrt_sa_enter_scan"],
    [16n, 0n, "rt_sa_thr_head"],
    [0n, ".Lrt_sa_enter_lp"],
    [28n, 0n, 0n],
    [5n, "e", ".Lrt_sa_enter_unlk_fail"],
    [2n, 1n, 0n, 70088n],
    [22n, 4n, 1n],
    [5n, "ae", ".Lrt_sa_enter_nxt"],
    [2n, 1n, 0n, 504n],
    [12n, 1n, 65536n],
    [5n, "b", ".Lrt_sa_enter_found"],
    [22n, 4n, 1n],
    [5n, "ae", ".Lrt_sa_enter_found"],
    [0n, ".Lrt_sa_enter_nxt"],
    [2n, 0n, 0n, 70096n],
    [7n, ".Lrt_sa_enter_lp"],
    [0n, ".Lrt_sa_enter_found"],
    [142n, 11n, 0n, 0n],
    [0n, ".Lrt_sa_enter_ok"],
    [16n, 11n, "rt_has_fsgsbase"],
    [10n, 11n, 0n],
    [5n, "e", ".Lrt_sa_enter_prctl"],
    [177n, 2n],
    [22n, 2n, 0n],
    [5n, "e", ".Lrt_sa_enter_ret"],
    [178n, 0n],
    [0n, ".Lrt_sa_enter_ret"],
    [21n],
    [0n, ".Lrt_sa_enter_prctl"],
    [1n, 8n, 0n],
    [12n, 4n, 16n],
    [4n, 0n, 158n],
    [4n, 7n, 4100n],
    [1n, 6n, 4n],
    [53n],
    [2n, 2n, 4n, 0n],
    [22n, 2n, 8n],
    [5n, "e", ".Lrt_sa_enter_prdone"],
    [4n, 0n, 158n],
    [4n, 7n, 4097n],
    [1n, 6n, 8n],
    [53n],
    [2n, 2n, 4n, 0n],
    [0n, ".Lrt_sa_enter_prdone"],
    [1n, 0n, 8n],
    [11n, 4n, 16n],
    [21n],
    [0n, ".Lrt_sa_enter_unlk_fail"],
    [142n, 11n, 0n, 0n],
    [0n, ".Lrt_sa_enter_fail"],
    [163n, 0n, 0n],
    [163n, 2n, 2n],
    [21n]
  ];
}

/** Emit tc-r15/Win64 standalone `rt_lib_enter` stub checking the registered main-thread stack range lock-free. */
export function xaBeX64StandaloneCbEnterTcr15Ir(): unknown {
  return [
    [0n, "rt_lib_enter"],
    [16n, 0n, "rt_sa_main_tc"],
    [10n, 0n, 0n],
    [5n, "e", ".Lrt_sa_enter_fail"],
    [16n, 1n, "rt_sa_main_sp_hi"],
    [22n, 4n, 1n],
    [5n, "ae", ".Lrt_sa_enter_fail"],
    [2n, 1n, 0n, 504n],
    [12n, 1n, 65536n],
    [5n, "b", ".Lrt_sa_enter_ok"],
    [22n, 4n, 1n],
    [5n, "b", ".Lrt_sa_enter_fail"],
    [0n, ".Lrt_sa_enter_ok"],
    [21n],
    [0n, ".Lrt_sa_enter_fail"],
    [4n, 0n, 0n],
    [21n]
  ];
}

/** Return the x86-64 IR instructions that store the main TC (`r15` under tc-r15/Win64, else `gs:[0]`) and main rsp. */
export function xaBeX64SaAnchorIns(tcR15P: unknown): unknown {
  if (al_truthy(tcR15P)) {
    return [[17n, "rt_sa_main_tc", 15n], [17n, "rt_sa_main_sp_hi", 4n]];
  } else {
    return [[70n, 0n, 0n], [17n, "rt_sa_main_tc", 0n], [17n, "rt_sa_main_sp_hi", 4n]];
  }
}

/** Emit C-ABI main(argc, argv) wrapper for x86-64-linux --out-obj standalone (non---lib) executables. */
export function xaBeX64EmitX64CMain(entryFnLbl: unknown, nurseryBytes: unknown): unknown {
  const a0 = [
    [0n, "main"],
    [18n, 3n],
    [18n, 5n],
    [18n, 12n],
    [18n, 13n],
    [18n, 14n],
    [18n, 15n],
    [12n, 4n, 40n],
    [3n, 4n, 0n, 7n],
    [3n, 4n, 8n, 6n],
    [9n, "rt_pal_init_fsgsbase"],
    [4n, 7n, 131072n],
    [9n, "rt_pal_mmap_anon_raw"],
    [10n, 0n, 0n],
    [5n, "le", ".Lx64_cmain_fail"],
    [3n, 4n, 24n, 0n],
    [3n, 0n, 0n, 0n],
    [16n, 11n, "rt_has_fsgsbase"],
    [10n, 11n, 0n],
    [5n, "e", ".Lx64_cmain_prctl"],
    [177n, 2n],
    [3n, 4n, 16n, 2n],
    [178n, 0n],
    [7n, ".Lx64_cmain_gs_ok"],
    [0n, ".Lx64_cmain_prctl"],
    [4n, 0n, 158n],
    [4n, 7n, 4100n],
    [1n, 6n, 4n],
    [11n, 6n, 16n],
    [53n],
    [4n, 0n, 158n],
    [4n, 7n, 4097n],
    [2n, 6n, 4n, 24n],
    [53n],
    [0n, ".Lx64_cmain_gs_ok"],
    [2n, 2n, 4n, 16n],
    [71n, 70032n, 2n],
    [1n, 0n, 4n],
    [12n, 0n, 6291456n],
    [71n, 504n, 0n],
    [2n, 7n, 4n, 0n],
    [2n, 6n, 4n, 8n],
    [4n, 2n, nurseryBytes],
    [9n, "rt_init_main_tc"],
    [70n, 12n, 70016n],
    [70n, 13n, 70024n],
    [4n, 3n, 7n],
    [4n, 14n, 7n],
    [4n, 15n, 7n],
    [20n, 0n],
    [1n, 5n, 4n],
    [20n, 0n],
    [9n, "xa_init_program"]
  ];
  const a1 = (
    (stringp(entryFnLbl) && (al_len(entryFnLbl) > 0n))
      ? xaAppendFast(a0, [[9n, "rt_freeze_const_globals"], [9n, entryFnLbl]])
      : xaAppendFast(a0, [[163n, 0n, 0n]])
  );
  const a2 = [
    [1n, 11n, 0n],
    [31n, 11n, 7n],
    [10n, 11n, 0n],
    [5n, "ne", ".Lx64_cmain_zret"],
    [36n, 0n, 3n],
    [7n, ".Lx64_cmain_ret"],
    [0n, ".Lx64_cmain_zret"],
    [163n, 0n, 0n],
    [0n, ".Lx64_cmain_ret"],
    [1n, 3n, 0n],
    [11n, 4n, 16n],
    [2n, 6n, 4n, 16n],
    [16n, 11n, "rt_has_fsgsbase"],
    [10n, 11n, 0n],
    [5n, "e", ".Lx64_cmain_rs_prctl"],
    [178n, 6n],
    [7n, ".Lx64_cmain_done"],
    [0n, ".Lx64_cmain_rs_prctl"],
    [4n, 0n, 158n],
    [4n, 7n, 4097n],
    [53n],
    [0n, ".Lx64_cmain_done"],
    [1n, 0n, 3n],
    [11n, 4n, 40n],
    [19n, 15n],
    [19n, 14n],
    [19n, 13n],
    [19n, 12n],
    [19n, 5n],
    [19n, 3n],
    [21n],
    [0n, ".Lx64_cmain_fail"],
    [4n, 0n, 1n],
    [11n, 4n, 40n],
    [19n, 15n],
    [19n, 14n],
    [19n, 13n],
    [19n, 12n],
    [19n, 5n],
    [19n, 3n],
    [21n]
  ];
  return xaAppendFast(a1, a2);
}

/** Compile one AIR-L function to x86-64 IR with explicit RA target, target descriptor td, nogc set, and no-heap-regs context. */
export function xaBeX64CompileFnTdNhr(fn: unknown, fnLblMap: unknown, dataMap: unknown, cmod: unknown, fastRaP: unknown, checkP: unknown, raTgt: unknown, td: unknown, nogcFns: unknown, nhrCtx: unknown): unknown {
  const wideSite = xaBeX64WideAbiSite(fn);
  if ((wideSite === null)) {
    return xaBeX64CompileFnRaSvTdNhr(
      fn,
      fnLblMap,
      dataMap,
      cmod,
      fastRaP,
      checkP,
      raTgt,
      null,
      td,
      nogcFns,
      nhrCtx
    );
  } else {
    return xaAirErr(("x64 SIMD: 256-bit vector crosses a function boundary as " + (wideSite + (" in " + al_str(xaAirFnName(fn))))));
  }
}

/** Compile one AIR-L function to x86-64 IR with explicit RA target and target descriptor td. */
export function xaBeX64CompileFnTdNogc(fn: unknown, fnLblMap: unknown, dataMap: unknown, cmod: unknown, fastRaP: unknown, checkP: unknown, raTgt: unknown, td: unknown, nogcFns: unknown): unknown {
  return xaBeX64CompileFnTdNhr(fn, fnLblMap, dataMap, cmod, fastRaP, checkP, raTgt, td, nogcFns, sym("local"));
}

/** Compile one AIR-L function to x86-64 IR with explicit RA target and target descriptor td. */
export function xaBeX64CompileFnTd(fn: unknown, fnLblMap: unknown, dataMap: unknown, cmod: unknown, fastRaP: unknown, checkP: unknown, raTgt: unknown, td: unknown): unknown {
  return xaBeX64CompileFnTdNogc(fn, fnLblMap, dataMap, cmod, fastRaP, checkP, raTgt, td, null);
}

/** Extract FFI type string from a parameter entry (supporting (name . ty), (name ty), or bare ty). */
export function xaBeX64ParamFty(p: unknown): unknown {
  if ((!pairp(p))) {
    return al_str(p);
  } else if (pairp(tail(p))) {
    return al_str(head(tail(p)));
  } else {
    return al_str(tail(p));
  }
}

/**
 * Emit SysV FFI v2 argument marshaling tracking `r10` liveness across inline scalar args (reloading `r10`
 * only after slow-path or heap-allocating calls) and placing the final register arg (`idx < 6`) directly into
 * its target SysV register to avoid a store-to-load stall before `call alien-fn`.
 */
// local
function xaBeX64TrampMarshalArgsSysvGo(params: unknown, idx: unknown, gi: unknown, fi: unknown, so: unknown, outerOff: unknown, cSym: unknown, r10LiveP: unknown, acc: unknown): unknown {
  if ((params === null)) {
    return acc;
  } else {
    const fty = xaBeX64ParamFty(head(params));
    const rest = tail(params);
    const moreP = pairp(rest);
    const lastRegP = (al_bool((rest === null)) && al_bool((idx < 6n)));
    const dstReg = (al_truthy(lastRegP) ? nth(idx, [7n, 6n, 2n, 1n, 8n, 9n]) : -1n);
    const gcOff = al_wrap((-16n - al_wrap((idx * 8n))));
    const isFp = (al_equal(fty, "f64") || al_equal(fty, "f32"));
    const inStack = (al_truthy(isFp) ? al_bool((fi >= 8n)) : al_bool((gi >= 6n)));
    const srcOff = (al_truthy(inStack) ? al_wrap((208n + so)) : (al_truthy(isFp) ? al_wrap((48n + al_wrap((fi * 8n)))) : al_wrap((gi * 8n))));
    const ngi = ((al_truthy(isFp) || al_truthy(inStack)) ? gi : al_wrap((gi + 1n)));
    const nfi = (((!al_truthy(isFp)) || al_truthy(inStack)) ? fi : al_wrap((fi + 1n)));
    const nso = (al_truthy(inStack) ? al_wrap((so + 8n)) : so);
    const a0 = (al_truthy(r10LiveP) ? acc : cons([2n, 10n, 5n, outerOff], acc));
    if ((al_equal(fty, "i64") || al_equal(fty, "int"))) {
      const lDn = (".Ltramp_ai64_" + (cSym + ("_" + al_str(idx))));
      const a1 = (() => {
        const __th_1 = a0;
        const __th_2 = cons([2n, 7n, 10n, srcOff], __th_1);
        const __th_3 = xaBeX64TrampEmitConst("1 0 7;34 0 3;1 11 0;36 11 3;22 7 11", __th_2);
        const __th_4 = cons([5n, "e", lDn], __th_3);
        return cons([9n, "rt_ffi_i64_to_val"], __th_4);
      })();
      const a2 = (al_truthy(moreP) ? cons([2n, 10n, 5n, outerOff], a1) : a1);
      const a3 = cons([0n, lDn], a2);
      const a4 = (al_truthy(lastRegP) ? cons([1n, dstReg, 0n], a3) : cons([3n, 5n, gcOff, 0n], a3));
      return xaBeX64TrampMarshalArgsSysvGo(rest, al_wrap((idx + 1n)), ngi, nfi, nso, outerOff, cSym, true, a4);
    } else if ((al_equal(fty, "u64") || al_equal(fty, "c-ptr"))) {
      const lDn = (".Ltramp_au64_" + (cSym + ("_" + al_str(idx))));
      const a1 = (() => {
        const __th_1 = a0;
        const __th_2 = cons([2n, 7n, 10n, srcOff], __th_1);
        const __th_3 = xaBeX64TrampEmitConst("1 11 7;35 11 60;1 0 7;34 0 3;28 11 11", __th_2);
        const __th_4 = cons([5n, "e", lDn], __th_3);
        return cons([9n, "rt_ffi_u64_to_val"], __th_4);
      })();
      const a2 = (al_truthy(moreP) ? cons([2n, 10n, 5n, outerOff], a1) : a1);
      const a3 = cons([0n, lDn], a2);
      const a4 = (al_truthy(lastRegP) ? cons([1n, dstReg, 0n], a3) : cons([3n, 5n, gcOff, 0n], a3));
      return xaBeX64TrampMarshalArgsSysvGo(rest, al_wrap((idx + 1n)), ngi, nfi, nso, outerOff, cSym, true, a4);
    } else if (al_equal(fty, "i32")) {
      const r = (al_truthy(lastRegP) ? dstReg : 0n);
      const a1 = (() => {
        const __th_1 = a0;
        const __th_2 = cons([2n, r, 10n, srcOff], __th_1);
        const __th_3 = cons([145n, 32n, r, r], __th_2);
        return cons([34n, r, 3n], __th_3);
      })();
      const a2 = (al_truthy(lastRegP) ? a1 : cons([3n, 5n, gcOff, 0n], a1));
      return xaBeX64TrampMarshalArgsSysvGo(rest, al_wrap((idx + 1n)), ngi, nfi, nso, outerOff, cSym, true, a2);
    } else if (al_equal(fty, "u32")) {
      const r = (al_truthy(lastRegP) ? dstReg : 0n);
      const a1 = (() => {
        const __th_1 = a0;
        const __th_2 = cons([2n, r, 10n, srcOff], __th_1);
        const __th_3 = cons([56n, r, r], __th_2);
        return cons([34n, r, 3n], __th_3);
      })();
      const a2 = (al_truthy(lastRegP) ? a1 : cons([3n, 5n, gcOff, 0n], a1));
      return xaBeX64TrampMarshalArgsSysvGo(rest, al_wrap((idx + 1n)), ngi, nfi, nso, outerOff, cSym, true, a2);
    } else if (al_equal(fty, "bool")) {
      const r = (al_truthy(lastRegP) ? dstReg : 11n);
      const a1 = (() => {
        const __th_1 = a0;
        const __th_2 = cons([38n, 0n, 10n, srcOff], __th_1);
        const __th_3 = cons([28n, 0n, 0n], __th_2);
        const __th_4 = cons([4n, r, 7n], __th_3);
        const __th_5 = cons([16n, 0n, "rt_val_t"], __th_4);
        return cons([76n, "ne", r, 0n], __th_5);
      })();
      const a2 = (al_truthy(lastRegP) ? a1 : cons([3n, 5n, gcOff, 11n], a1));
      return xaBeX64TrampMarshalArgsSysvGo(rest, al_wrap((idx + 1n)), ngi, nfi, nso, outerOff, cSym, true, a2);
    } else if (al_equal(fty, "f64")) {
      const a1 = (() => {
        const __th_1 = a0;
        const __th_2 = cons([95n, 0n, 10n, srcOff], __th_1);
        return cons([9n, "rt_ffi_box_f64"], __th_2);
      })();
      const a2 = (al_truthy(lastRegP) ? cons([1n, dstReg, 0n], a1) : cons([3n, 5n, gcOff, 0n], a1));
      return xaBeX64TrampMarshalArgsSysvGo(rest, al_wrap((idx + 1n)), ngi, nfi, nso, outerOff, cSym, null, a2);
    } else if (al_equal(fty, "f32")) {
      const a1 = (() => {
        const __th_1 = a0;
        const __th_2 = cons([114n, 0n, 10n, srcOff], __th_1);
        return xaBeX64TrampEmitConst("116 0 0;9 rt_ffi_box_f64", __th_2);
      })();
      const a2 = (al_truthy(lastRegP) ? cons([1n, dstReg, 0n], a1) : cons([3n, 5n, gcOff, 0n], a1));
      return xaBeX64TrampMarshalArgsSysvGo(rest, al_wrap((idx + 1n)), ngi, nfi, nso, outerOff, cSym, null, a2);
    } else if (al_equal(fty, "c-str")) {
      const a1 = (() => {
        const __th_1 = a0;
        const __th_2 = cons([2n, 7n, 10n, srcOff], __th_1);
        return cons([9n, "rt_ffi_cstr_to_val"], __th_2);
      })();
      const a2 = (al_truthy(lastRegP) ? cons([1n, dstReg, 0n], a1) : cons([3n, 5n, gcOff, 0n], a1));
      return xaBeX64TrampMarshalArgsSysvGo(rest, al_wrap((idx + 1n)), ngi, nfi, nso, outerOff, cSym, null, a2);
    } else if ((al_equal(fty, "c-bytes") || al_equal(fty, "c-bytes-view") || al_equal(fty, "c-mut-bytes"))) {
      const lenInStk = al_bool((ngi >= 6n));
      const lenOff = (al_truthy(lenInStk) ? al_wrap((208n + nso)) : al_wrap((ngi * 8n)));
      const ngi2 = (al_truthy(lenInStk) ? ngi : al_wrap((ngi + 1n)));
      const nso2 = (al_truthy(lenInStk) ? al_wrap((nso + 8n)) : nso);
      const rtFn = (al_equal(fty, "c-mut-bytes") ? "rt_ffi_cmutbytes_to_val" : (al_equal(fty, "c-bytes-view") ? "rt_ffi_cbytes_view_to_val" : "rt_ffi_cbytes_to_val"));
      const a1 = (() => {
        const __th_1 = a0;
        const __th_2 = cons([2n, 7n, 10n, srcOff], __th_1);
        const __th_3 = cons([2n, 6n, 10n, lenOff], __th_2);
        return cons([9n, rtFn], __th_3);
      })();
      const a2 = (al_truthy(lastRegP) ? cons([1n, dstReg, 0n], a1) : cons([3n, 5n, gcOff, 0n], a1));
      return xaBeX64TrampMarshalArgsSysvGo(rest, al_wrap((idx + 1n)), ngi2, nfi, nso2, outerOff, cSym, null, a2);
    } else {
      throw new Error(("xa-be-x64-emit-export-c-tramp: unsupported FFI param type: " + fty));
    }
  }
}

/**
 * Emit SysV FFI v2 argument marshaling (0..16 params: GPR 0..5 at [r10+gi*8], FPR 0..7 at [r10+48+fi*8],
 * stack at [r10+208+so]), inlining the 61-bit/60-bit fixnum fast path for i64/int/u64/c-ptr arguments.
 */
export function xaBeX64TrampMarshalArgsSysv(params: unknown, idx: unknown, gi: unknown, fi: unknown, so: unknown, outerOff: unknown, cSym: unknown, acc: unknown): unknown {
  return xaBeX64TrampMarshalArgsSysvGo(params, idx, gi, fi, so, outerOff, cSym, null, acc);
}

/** Compute Win64 trampoline saved-arg / stack-arg offset from outer_c_rsp for positional slot `slot`. */
// local
function xaBeX64Win64SlotOff(slot: unknown, isFp: unknown): unknown {
  if ((slot < 4n)) {
    return al_wrap(((al_truthy(isFp) ? 224n : 192n) + al_wrap((slot * 8n))));
  } else {
    return al_wrap((368n + al_wrap((al_wrap((slot - 4n)) * 8n))));
  }
}

/** Emit Win64 FFI v2 argument marshaling tracking positional `slot` separately from GC slot `idx` (`c-bytes` uses 2 slots). */
// local
function xaBeX64TrampMarshalArgsWin64At(params: unknown, idx: unknown, slot: unknown, outerOff: unknown, acc: unknown): unknown {
  if ((params === null)) {
    return acc;
  } else {
    const fty = xaBeX64ParamFty(head(params));
    const gcOff = al_wrap((-16n - al_wrap((idx * 8n))));
    const isFp = (al_equal(fty, "f64") || al_equal(fty, "f32"));
    const srcOff = xaBeX64Win64SlotOff(slot, isFp);
    const a0 = cons([2n, 10n, 5n, outerOff], acc);
    if ((al_equal(fty, "i64") || al_equal(fty, "int"))) {
      const __th_1 = a0;
      const __th_2 = cons([2n, 7n, 10n, srcOff], __th_1);
      const __th_3 = cons([9n, "rt_ffi_i64_to_val"], __th_2);
      const __th_4 = cons([3n, 5n, gcOff, 0n], __th_3);
      return xaBeX64TrampMarshalArgsWin64At(tail(params), al_wrap((idx + 1n)), al_wrap((slot + 1n)), outerOff, __th_4);
    } else if ((al_equal(fty, "u64") || al_equal(fty, "c-ptr"))) {
      const __th_1 = a0;
      const __th_2 = cons([2n, 7n, 10n, srcOff], __th_1);
      const __th_3 = cons([9n, "rt_ffi_u64_to_val"], __th_2);
      const __th_4 = cons([3n, 5n, gcOff, 0n], __th_3);
      return xaBeX64TrampMarshalArgsWin64At(tail(params), al_wrap((idx + 1n)), al_wrap((slot + 1n)), outerOff, __th_4);
    } else if (al_equal(fty, "i32")) {
      const __th_1 = a0;
      const __th_2 = cons([2n, 0n, 10n, srcOff], __th_1);
      const __th_3 = cons([145n, 32n, 0n, 0n], __th_2);
      const __th_4 = cons([34n, 0n, 3n], __th_3);
      const __th_5 = cons([3n, 5n, gcOff, 0n], __th_4);
      return xaBeX64TrampMarshalArgsWin64At(tail(params), al_wrap((idx + 1n)), al_wrap((slot + 1n)), outerOff, __th_5);
    } else if (al_equal(fty, "u32")) {
      const __th_1 = a0;
      const __th_2 = cons([2n, 0n, 10n, srcOff], __th_1);
      const __th_3 = cons([56n, 0n, 0n], __th_2);
      const __th_4 = cons([34n, 0n, 3n], __th_3);
      const __th_5 = cons([3n, 5n, gcOff, 0n], __th_4);
      return xaBeX64TrampMarshalArgsWin64At(tail(params), al_wrap((idx + 1n)), al_wrap((slot + 1n)), outerOff, __th_5);
    } else if (al_equal(fty, "bool")) {
      const __th_1 = a0;
      const __th_2 = cons([38n, 0n, 10n, srcOff], __th_1);
      const __th_3 = cons([141n, 0n], __th_2);
      const __th_4 = cons([10n, 0n, 0n], __th_3);
      const __th_5 = cons([4n, 11n, 7n], __th_4);
      const __th_6 = cons([16n, 10n, "rt_val_t"], __th_5);
      const __th_7 = cons([76n, "ne", 11n, 10n], __th_6);
      const __th_8 = cons([3n, 5n, gcOff, 11n], __th_7);
      return xaBeX64TrampMarshalArgsWin64At(tail(params), al_wrap((idx + 1n)), al_wrap((slot + 1n)), outerOff, __th_8);
    } else if (al_equal(fty, "f64")) {
      const __th_1 = a0;
      const __th_2 = cons([95n, 0n, 10n, srcOff], __th_1);
      const __th_3 = cons([9n, "rt_ffi_box_f64"], __th_2);
      const __th_4 = cons([3n, 5n, gcOff, 0n], __th_3);
      return xaBeX64TrampMarshalArgsWin64At(tail(params), al_wrap((idx + 1n)), al_wrap((slot + 1n)), outerOff, __th_4);
    } else if (al_equal(fty, "f32")) {
      const __th_1 = a0;
      const __th_2 = cons([114n, 0n, 10n, srcOff], __th_1);
      const __th_3 = cons([116n, 0n, 0n], __th_2);
      const __th_4 = cons([9n, "rt_ffi_box_f64"], __th_3);
      const __th_5 = cons([3n, 5n, gcOff, 0n], __th_4);
      return xaBeX64TrampMarshalArgsWin64At(tail(params), al_wrap((idx + 1n)), al_wrap((slot + 1n)), outerOff, __th_5);
    } else if (al_equal(fty, "c-str")) {
      const __th_1 = a0;
      const __th_2 = cons([2n, 7n, 10n, srcOff], __th_1);
      const __th_3 = cons([9n, "rt_ffi_cstr_to_val"], __th_2);
      const __th_4 = cons([3n, 5n, gcOff, 0n], __th_3);
      return xaBeX64TrampMarshalArgsWin64At(tail(params), al_wrap((idx + 1n)), al_wrap((slot + 1n)), outerOff, __th_4);
    } else if ((al_equal(fty, "c-bytes") || al_equal(fty, "c-bytes-view") || al_equal(fty, "c-mut-bytes"))) {
      const lenOff = xaBeX64Win64SlotOff(al_wrap((slot + 1n)), null);
      const rtFn = (al_equal(fty, "c-mut-bytes") ? "rt_ffi_cmutbytes_to_val" : (al_equal(fty, "c-bytes-view") ? "rt_ffi_cbytes_view_to_val" : "rt_ffi_cbytes_to_val"));
      const __th_1 = a0;
      const __th_2 = cons([2n, 7n, 10n, srcOff], __th_1);
      const __th_3 = cons([2n, 6n, 10n, lenOff], __th_2);
      const __th_4 = cons([9n, rtFn], __th_3);
      const __th_5 = cons([3n, 5n, gcOff, 0n], __th_4);
      return xaBeX64TrampMarshalArgsWin64At(tail(params), al_wrap((idx + 1n)), al_wrap((slot + 2n)), outerOff, __th_5);
    } else {
      throw new Error(("xa-be-x64-emit-export-c-tramp-win64: unsupported FFI param type: " + fty));
    }
  }
}

/** Emit Win64 FFI v2 argument marshaling (0..16 params: slots 0..3 from [r10+192/224+slot*8], 4..15 from [r10+368+(slot-4)*8]). */
export function xaBeX64TrampMarshalArgsWin64(params: unknown, idx: unknown, outerOff: unknown, acc: unknown): unknown {
  return xaBeX64TrampMarshalArgsWin64At(params, idx, idx, outerOff, acc);
}

/** Emit Win64 return-value unmarshaling from GC slot [rbp - 16] into [outer_c_rsp + 192]. */
export function xaBeX64TrampUnmarshalRetOff(retTy: unknown, outerOff: unknown, dstOff: unknown, acc: unknown): unknown {
  if (al_equal(retTy, "void")) {
    return acc;
  } else if ((al_equal(retTy, "i64") || al_equal(retTy, "int"))) {
    const __th_1 = acc;
    const __th_2 = xaBeX64TrampEmitConst("2 7 5 -16;9 rt_ffi_val_to_i64", __th_1);
    const __th_3 = cons([2n, 10n, 5n, outerOff], __th_2);
    return cons([3n, 10n, dstOff, 0n], __th_3);
  } else if ((al_equal(retTy, "u64") || al_equal(retTy, "c-ptr"))) {
    const __th_1 = acc;
    const __th_2 = xaBeX64TrampEmitConst("2 7 5 -16;9 rt_ffi_val_to_u64", __th_1);
    const __th_3 = cons([2n, 10n, 5n, outerOff], __th_2);
    return cons([3n, 10n, dstOff, 0n], __th_3);
  } else if (al_equal(retTy, "i32")) {
    const __th_1 = acc;
    const __th_2 = xaBeX64TrampEmitConst("2 7 5 -16;9 rt_ffi_val_to_i32", __th_1);
    const __th_3 = cons([2n, 10n, 5n, outerOff], __th_2);
    return cons([3n, 10n, dstOff, 0n], __th_3);
  } else if (al_equal(retTy, "u32")) {
    const __th_1 = acc;
    const __th_2 = xaBeX64TrampEmitConst("2 7 5 -16;9 rt_ffi_val_to_u32", __th_1);
    const __th_3 = cons([2n, 10n, 5n, outerOff], __th_2);
    return cons([3n, 10n, dstOff, 0n], __th_3);
  } else if (al_equal(retTy, "bool")) {
    const __th_1 = acc;
    const __th_2 = xaBeX64TrampEmitConst("2 11 5 -16;10 11 7;140 ne 0;141 0", __th_1);
    const __th_3 = cons([2n, 10n, 5n, outerOff], __th_2);
    return cons([3n, 10n, dstOff, 0n], __th_3);
  } else if (al_equal(retTy, "f64")) {
    const __th_1 = acc;
    const __th_2 = xaBeX64TrampEmitConst("2 7 5 -16;9 rt_ffi_val_to_f64", __th_1);
    const __th_3 = cons([2n, 10n, 5n, outerOff], __th_2);
    return cons([96n, 10n, dstOff, 0n], __th_3);
  } else if (al_equal(retTy, "f32")) {
    const __th_1 = acc;
    const __th_2 = xaBeX64TrampEmitConst("2 7 5 -16;9 rt_ffi_val_to_f64;117 0 0", __th_1);
    const __th_3 = cons([2n, 10n, 5n, outerOff], __th_2);
    return cons([115n, 10n, dstOff, 0n], __th_3);
  } else {
    throw new Error(("xa-be-x64-emit-export-c-tramp: unsupported FFI return type: " + retTy));
  }
}

/** Emit Win64 movdqu saves for xmm6..xmm15 into [rsp + 32..176] onto reversed accumulator. */
export function xaBeX64Win64SaveXmms(k: unknown, acc: unknown): unknown {
  if ((k > 15n)) {
    return acc;
  } else {
    return xaBeX64Win64SaveXmms(al_wrap((k + 1n)), cons([151n, 4n, al_wrap((32n + al_wrap((al_wrap((k - 6n)) * 16n)))), k], acc));
  }
}

/** Emit Win64 movdqu restores for xmm6..xmm15 from [rsp + 32..176] onto reversed accumulator. */
export function xaBeX64Win64RestoreXmms(k: unknown, acc: unknown): unknown {
  if ((k > 15n)) {
    return acc;
  } else {
    return xaBeX64Win64RestoreXmms(al_wrap((k + 1n)), cons([81n, k, 4n, al_wrap((32n + al_wrap((al_wrap((k - 6n)) * 16n))))], acc));
  }
}

/** Emit the C-ABI error return sentinel into rax (plus xmm0=0 for f32/f64); on-err=0 keeps xor eax, eax byte-identical. */
export function xaBeX64TrampErrRetOnto(retTy: unknown, onErr: unknown, acc: unknown): unknown {
  const fpRetP = (al_equal(retTy, "f64") || al_equal(retTy, "f32"));
  const r0 = (
    ((onErr === null) || al_equal(onErr, 0n))
      ? cons([163n, 0n, 0n], acc)
      : cons([4n, 0n, onErr], acc)
  );
  if (al_truthy(fpRetP)) {
    return cons([168n, 0n, 0n], r0);
  } else {
    return r0;
  }
}

/**
 * Emit Win64 FFI v2 TC entry setup (4-slot fast path when TC[70040]==TC[70072]==TC[70064]==0, else 15-slot
 * reentrant path); reuses SEH-described [r10+256] strictly after SetLastError finishes as the fast/reentrant flag.
 */
// local
function xaBeX64TrampWin64EntryOnto(cSym: unknown, tcOffs: unknown, baseOff: unknown, acc: unknown): unknown {
  const lReentIn = (".Ltramp_rin_" + cSym);
  const lBody = (".Ltramp_body_" + cSym);
  const lCatchF = (".Ltramp_catf_" + cSym);
  const lCatchR = (".Ltramp_catr_" + cSym);
  const lClrIn = (".Ltramp_clrin_" + cSym);
  const __th_1 = (() => {
    const __th_1 = acc;
    const __th_2 = xaBeX64TrampEmitConst("70 0 70040;70 11 70072;25 11 0;70 1 70064;25 11 1", __th_1);
    const __th_3 = cons([5n, "ne", lReentIn], __th_2);
    const __th_4 = xaBeX64TrampEmitConst("142 10 256 0;150 70040 1;70 11 320", __th_3);
    const __th_5 = cons([3n, 5n, al_wrap((baseOff - 16n)), 11n], __th_4);
    const __th_6 = cons([70n, 11n, 504n], __th_5);
    const __th_7 = cons([3n, 5n, al_wrap((baseOff - 24n)), 11n], __th_6);
    const __th_8 = cons([70n, 11n, 65496n], __th_7);
    const __th_9 = cons([3n, 5n, al_wrap((baseOff - 80n)), 11n], __th_8);
    const __th_10 = cons([70n, 11n, 216n], __th_9);
    const __th_11 = cons([3n, 5n, al_wrap((baseOff - 96n)), 11n], __th_10);
    const __th_12 = xaBeX64TrampEmitConst("71 344 5;71 352 4", __th_11);
    const __th_13 = cons([15n, 11n, lCatchF], __th_12);
    const __th_14 = xaBeX64TrampEmitConst("71 360 11;14 2 15 8704;142 2 0 0;3 2 8 5;3 2 16 4;15 0 rt_bad_ret;3 2 24 0;71 208 2", __th_13);
    const __th_15 = cons([7n, lBody], __th_14);
    const __th_16 = cons([0n, lReentIn], __th_15);
    return xaBeX64TrampEmitConst("142 10 256 1;11 0 1;71 70040 0", __th_16);
  })();
  const __th_2 = xaBeX64TrampSaveTc(tcOffs, 0n, baseOff, __th_1);
  const __th_3 = xaBeX64TrampEmitConst("150 63392 0;150 320 3;150 200 0;150 224 0;71 344 5;71 352 4", __th_2);
  const __th_4 = cons([15n, 11n, lCatchR], __th_3);
  const __th_5 = cons([71n, 360n, 11n], __th_4);
  const __th_6 = xaBeX64TrampCatchBarrierOnto(cSym, __th_5);
  const __th_7 = cons([0n, lBody], __th_6);
  const __th_8 = xaBeX64TrampEmitConst("70 11 70048;28 11 11", __th_7);
  const __th_9 = cons([5n, "e", lClrIn], __th_8);
  const __th_10 = cons([9n, "rt_ffi_clear_last_err"], __th_9);
  return cons([0n, lClrIn], __th_10);
}

/** Emit Win64 FFI v2 normal-return TC restoration with inline TC[70064] cleanup guards (4-slot fast vs 15-slot reentrant). */
// local
function xaBeX64TrampWin64ExitOnto(cSym: unknown, tcOffs: unknown, baseOff: unknown, outerOff: unknown, acc: unknown): unknown {
  const lReentEx = (".Ltramp_rex_" + cSym);
  const lClnF = (".Ltramp_clnf_" + cSym);
  const lClnR = (".Ltramp_clnr_" + cSym);
  const lEpiOk = (".Ltramp_epok_" + cSym);
  const lClrEx = (".Ltramp_clrex_" + cSym);
  const __th_1 = (() => {
    const __th_1 = acc;
    const __th_2 = cons([2n, 10n, 5n, outerOff], __th_1);
    const __th_3 = xaBeX64TrampEmitConst("2 11 10 256;28 11 11", __th_2);
    const __th_4 = cons([5n, "ne", lReentEx], __th_3);
    const __th_5 = xaBeX64TrampEmitConst("70 11 70064;28 11 11", __th_4);
    const __th_6 = cons([5n, "e", lClnF], __th_5);
    const __th_7 = xaBeX64TrampEmitConst("163 7 7;9 rt_ffi_cleanup_unwind", __th_6);
    const __th_8 = cons([0n, lClnF], __th_7);
    const __th_9 = xaBeX64TrampEmitConst("150 208 0;150 200 0;150 224 0", __th_8);
    const __th_10 = cons([2n, 11n, 5n, al_wrap((baseOff - 16n))], __th_9);
    const __th_11 = cons([71n, 320n, 11n], __th_10);
    const __th_12 = cons([2n, 11n, 5n, al_wrap((baseOff - 24n))], __th_11);
    const __th_13 = cons([71n, 504n, 11n], __th_12);
    const __th_14 = cons([2n, 11n, 5n, al_wrap((baseOff - 80n))], __th_13);
    const __th_15 = cons([71n, 65496n, 11n], __th_14);
    const __th_16 = cons([2n, 11n, 5n, al_wrap((baseOff - 96n))], __th_15);
    const __th_17 = xaBeX64TrampEmitConst("71 216 11;150 70040 0", __th_16);
    const __th_18 = cons([7n, lEpiOk], __th_17);
    const __th_19 = cons([0n, lReentEx], __th_18);
    const __th_20 = cons([2n, 7n, 5n, al_wrap((baseOff - 112n))], __th_19);
    const __th_21 = xaBeX64TrampEmitConst("70 11 70064;22 11 7", __th_20);
    const __th_22 = cons([5n, "e", lClnR], __th_21);
    const __th_23 = cons([9n, "rt_ffi_cleanup_unwind"], __th_22);
    return cons([0n, lClnR], __th_23);
  })();
  const __th_2 = xaBeX64TrampRestoreTc(tcOffs, 0n, baseOff, __th_1);
  const __th_3 = xaBeX64TrampEmitConst("70 11 70040;12 11 1;71 70040 11", __th_2);
  const __th_4 = cons([0n, lEpiOk], __th_3);
  const __th_5 = xaBeX64TrampEmitConst("70 11 70048;28 11 11", __th_4);
  const __th_6 = cons([5n, "e", lClrEx], __th_5);
  const __th_7 = cons([9n, "rt_ffi_clear_last_err"], __th_6);
  const __th_8 = cons([0n, lClrEx], __th_7);
  const __th_9 = xaBeX64TrampEmitConst("71 70016 12;71 70024 13", __th_8);
  return cons([2n, 10n, 5n, outerOff], __th_9);
}

/** Emit Win64 FFI v2 nogc fast and reentrant catch handlers (2-root: scrub rbx, r14; never touch r15). */
// local
function xaBeX64TrampWin64CatchOnto(cSym: unknown, tcOffs: unknown, baseOff: unknown, outerOff: unknown, acc: unknown): unknown {
  const lCatchF = (".Ltramp_catf_" + cSym);
  const lCatchR = (".Ltramp_catr_" + cSym);
  const lEpiEr = (".Ltramp_eper_" + cSym);
  const af = (() => {
    const __th_1 = acc;
    const __th_2 = cons([0n, lCatchF], __th_1);
    const __th_3 = xaBeX64TrampEmitConst("4 3 7;4 14 7;1 7 0;9 rt_ffi_set_last_err_val", __th_2);
    const __th_4 = cons([2n, 7n, 5n, al_wrap((baseOff - 80n))], __th_3);
    const __th_5 = xaBeX64TrampEmitConst("4 6 1;9 rt_arena_unwind_to_depth;163 7 7;9 rt_ffi_cleanup_unwind;150 208 0;150 63392 0;150 200 0;150 224 0", __th_4);
    const __th_6 = cons([2n, 11n, 5n, al_wrap((baseOff - 16n))], __th_5);
    const __th_7 = cons([71n, 320n, 11n], __th_6);
    const __th_8 = cons([2n, 11n, 5n, al_wrap((baseOff - 24n))], __th_7);
    const __th_9 = cons([71n, 504n, 11n], __th_8);
    const __th_10 = cons([2n, 11n, 5n, al_wrap((baseOff - 80n))], __th_9);
    const __th_11 = cons([71n, 65496n, 11n], __th_10);
    const __th_12 = cons([2n, 11n, 5n, al_wrap((baseOff - 96n))], __th_11);
    const __th_13 = xaBeX64TrampEmitConst("71 216 11;71 70016 12;71 70024 13;150 70040 0", __th_12);
    const __th_14 = cons([2n, 10n, 5n, outerOff], __th_13);
    return cons([7n, lEpiEr], __th_14);
  })();
  const ar = (() => {
    const __th_1 = af;
    const __th_2 = cons([0n, lCatchR], __th_1);
    const __th_3 = xaBeX64TrampEmitConst("4 3 7;4 14 7;1 7 0;9 rt_ffi_set_last_err_val", __th_2);
    const __th_4 = cons([2n, 7n, 5n, al_wrap((baseOff - 80n))], __th_3);
    const __th_5 = xaBeX64TrampEmitConst("4 6 1;9 rt_arena_unwind_to_depth", __th_4);
    const __th_6 = cons([2n, 7n, 5n, al_wrap((baseOff - 112n))], __th_5);
    return cons([9n, "rt_ffi_cleanup_unwind"], __th_6);
  })();
  const __th_1 = xaBeX64TrampRestoreTc(tcOffs, 0n, baseOff, ar);
  const __th_2 = xaBeX64TrampEmitConst("150 70048 1;71 70016 12;71 70024 13;70 11 70040;12 11 1;71 70040 11", __th_1);
  const __th_3 = cons([2n, 10n, 5n, outerOff], __th_2);
  return cons([0n, lEpiEr], __th_3);
}

/**
 * Emit Win64 C-ABI export-c / callback trampoline with explicit `:on-error` sentinel (saves nonvol GPRs + xmm6..15,
 * preserves LastError, pins r15=tc, uses 4-slot fast path when TC[70040]==TC[70072]==TC[70064]==0).
 */
export function xaBeX64EmitExportCTrampWin64Err(cSym: unknown, alienFn: unknown, params: unknown, retTy: unknown, onErr: unknown): unknown {
  const nparams = xaListLen(params);
  const mSlots = ((nparams > 0n) ? nparams : 1n);
  const baseOff = al_wrap((-16n - al_wrap((mSlots * 8n))));
  const outerOff = al_wrap((baseOff - 120n));
  const rawFrame = al_wrap((al_wrap((mSlots * 8n)) + 128n));
  const frameSz = (((rawFrame & 15n) === 0n) ? rawFrame : al_wrap((rawFrame + 8n)));
  const tcOffs = [208n, 63392n, 320n, 504n, 344n, 352n, 360n, 376n, 384n, 392n, 65496n, 200n, 216n, 224n, 70064n];
  const lFail = (".Ltramp_fail_" + cSym);
  const a0 = xaBeX64Win64SaveXmms(6n, [
    [12n, 4n, 264n],
    [18n, 15n],
    [18n, 14n],
    [18n, 13n],
    [18n, 12n],
    [18n, 6n],
    [18n, 7n],
    [18n, 5n],
    [18n, 3n],
    [0n, cSym]
  ]);
  const a1 = (() => {
    const __th_1 = a0;
    const __th_2 = xaBeX64TrampEmitConst("1 5 4;3 4 192 1;3 4 200 2;3 4 208 8;3 4 216 9;96 4 224 0;96 4 232 1;96 4 240 2;96 4 248 3;9 GetLastError;3 4 256 0;9 rt_lib_enter;1 15 0;2 1 4 256;9 SetLastError;10 15 0", __th_1);
    const __th_3 = cons([5n, "e", lFail], __th_2);
    const __th_4 = xaBeX64TrampEmitConst("70 12 70016;70 13 70024;4 3 7;4 14 7;1 10 4;4 11 0;3 4 0 11", __th_3);
    const __th_5 = cons([20n, mSlots], __th_4);
    const __th_6 = cons([12n, 4n, al_wrap((frameSz + 8n))], __th_5);
    return cons([3n, 5n, outerOff, 10n], __th_6);
  })();
  const a2 = xaBeX64TrampNilSlots(0n, mSlots, a1);
  const a4 = xaBeX64TrampWin64EntryOnto(cSym, tcOffs, baseOff, a2);
  const a5 = xaBeX64TrampMarshalArgsWin64(params, 0n, outerOff, a4);
  const a6 = xaBeX64TrampLoadAlienArgs(0n, nparams, a5);
  const a7 = (() => {
    const __th_1 = a6;
    const __th_2 = cons([9n, alienFn], __th_1);
    return cons([3n, 5n, -16n, 0n], __th_2);
  })();
  const a8 = xaBeX64TrampUnmarshalRetOff(retTy, outerOff, 192n, a7);
  const a11 = xaBeX64TrampWin64ExitOnto(cSym, tcOffs, baseOff, outerOff, a8);
  const a12 = (al_equal(retTy, "void") ? a11 : (al_equal(retTy, "f64") ? cons([95n, 0n, 10n, 192n], a11) : (al_equal(retTy, "f32") ? cons([114n, 0n, 10n, 192n], a11) : cons([2n, 0n, 10n, 192n], a11))));
  const a13 = xaBeX64Win64RestoreXmms(6n, cons([1n, 4n, 10n], a12));
  const a14 = (() => {
    const __th_1 = a13;
    const __th_2 = cons([11n, 4n, 264n], __th_1);
    const __th_3 = cons([19n, 15n], __th_2);
    const __th_4 = cons([19n, 14n], __th_3);
    const __th_5 = cons([19n, 13n], __th_4);
    const __th_6 = cons([19n, 12n], __th_5);
    const __th_7 = cons([19n, 6n], __th_6);
    const __th_8 = cons([19n, 7n], __th_7);
    const __th_9 = cons([19n, 5n], __th_8);
    const __th_10 = cons([19n, 3n], __th_9);
    return cons([21n], __th_10);
  })();
  const a17 = xaBeX64TrampWin64CatchOnto(cSym, tcOffs, baseOff, outerOff, a14);
  const a18 = xaBeX64TrampErrRetOnto(retTy, onErr, a17);
  const a19 = xaBeX64Win64RestoreXmms(6n, cons([1n, 4n, 10n], a18));
  const a20 = (() => {
    const __th_1 = a19;
    const __th_2 = cons([11n, 4n, 264n], __th_1);
    const __th_3 = cons([19n, 15n], __th_2);
    const __th_4 = cons([19n, 14n], __th_3);
    const __th_5 = cons([19n, 13n], __th_4);
    const __th_6 = cons([19n, 12n], __th_5);
    const __th_7 = cons([19n, 6n], __th_6);
    const __th_8 = cons([19n, 7n], __th_7);
    const __th_9 = cons([19n, 5n], __th_8);
    const __th_10 = cons([19n, 3n], __th_9);
    return cons([21n], __th_10);
  })();
  const a22 = xaBeX64TrampErrRetOnto(retTy, onErr, cons([0n, lFail], a20));
  const a23 = xaBeX64Win64RestoreXmms(6n, a22);
  const a24 = (() => {
    const __th_1 = a23;
    const __th_2 = cons([11n, 4n, 264n], __th_1);
    const __th_3 = cons([19n, 15n], __th_2);
    const __th_4 = cons([19n, 14n], __th_3);
    const __th_5 = cons([19n, 13n], __th_4);
    const __th_6 = cons([19n, 12n], __th_5);
    const __th_7 = cons([19n, 6n], __th_6);
    const __th_8 = cons([19n, 7n], __th_7);
    const __th_9 = cons([19n, 5n], __th_8);
    const __th_10 = cons([19n, 3n], __th_9);
    return cons([21n], __th_10);
  })();
  return reverse(a24);
}

/** Save 15 TC offsets into `[rdi - idx*8]` using `r11` for the shared outlined `__xa_x64_tramp_tc_save` helper. */
// local
function xaBeX64TrampSaveTcPtr(offs: unknown, idx: unknown, acc: unknown): unknown {
  if ((offs === null)) {
    return cons([21n], acc);
  } else {
    const __th_1 = acc;
    const __th_2 = cons([70n, 11n, head(offs)], __th_1);
    const __th_3 = cons([3n, 7n, al_wrap((0n - al_wrap((idx * 8n)))), 11n], __th_2);
    return xaBeX64TrampSaveTcPtr(tail(offs), al_wrap((idx + 1n)), __th_3);
  }
}

/** Restore 15 TC offsets from `[rdi - idx*8]` using `r11` for the shared outlined `__xa_x64_tramp_tc_rest` helper. */
// local
function xaBeX64TrampRestTcPtr(offs: unknown, idx: unknown, acc: unknown): unknown {
  if ((offs === null)) {
    return cons([21n], acc);
  } else {
    const __th_1 = acc;
    const __th_2 = cons([2n, 11n, 7n, al_wrap((0n - al_wrap((idx * 8n))))], __th_1);
    const __th_3 = cons([71n, head(offs), 11n], __th_2);
    return xaBeX64TrampRestTcPtr(tail(offs), al_wrap((idx + 1n)), __th_3);
  }
}

/**
 * Shared outlined SysV catch-barrier helper body using `r9` as record pointer and `r8` as saved caller `rsp`
 * (preserving `rdx`/`rsi`/`rdi` and storing exact caller `rsp` = `rsp + 8` inside `__xa_x64_tramp_sysv_entry`).
 */
// local
function xaBeX64TrampShCatchBarrier(tcR15P: unknown, acc: unknown): unknown {
  const a0 = (() => {
    const __th_1 = acc;
    return xaBeX64TrampEmitConst("70 1 208;10 1 0;5 e .Ltramp_sh_cbz;14 9 1 32", __th_1);
  })();
  const a1 = (
    al_truthy(tcR15P)
      ? (() => {
        const __th_1 = a0;
        return cons([14n, 0n, 15n, 63392n], __th_1);
      })()
      : (() => {
        const __th_1 = a0;
        const __th_2 = cons([70n, 0n, 0n], __th_1);
        return cons([11n, 0n, 63392n], __th_2);
      })()
  );
  const a2 = (() => {
    const __th_1 = a1;
    return xaBeX64TrampEmitConst("22 9 0;5 ne .Ltramp_sh_cbc", __th_1);
  })();
  const a3 = (
    al_truthy(tcR15P)
      ? (() => {
        const __th_1 = a2;
        const __th_2 = cons([14n, 9n, 15n, 66624n], __th_1);
        const __th_3 = cons([7n, ".Ltramp_sh_cbp"], __th_2);
        const __th_4 = cons([0n, ".Ltramp_sh_cbc"], __th_3);
        return cons([14n, 0n, 15n, 69632n], __th_4);
      })()
      : (() => {
        const __th_1 = a2;
        const __th_2 = cons([70n, 9n, 0n], __th_1);
        const __th_3 = cons([11n, 9n, 66624n], __th_2);
        const __th_4 = cons([7n, ".Ltramp_sh_cbp"], __th_3);
        const __th_5 = cons([0n, ".Ltramp_sh_cbc"], __th_4);
        const __th_6 = cons([70n, 0n, 0n], __th_5);
        return cons([11n, 0n, 69632n], __th_6);
      })()
  );
  const a4 = (() => {
    const __th_1 = a3;
    return xaBeX64TrampEmitConst("22 9 0;5 ae rt_err_catch_depth;7 .Ltramp_sh_cbp;0 .Ltramp_sh_cbz", __th_1);
  })();
  const a5 = (
    al_truthy(tcR15P)
      ? cons([14n, 9n, 15n, 8704n], a4)
      : cons([11n, 9n, 8704n], cons([70n, 9n, 0n], a4))
  );
  const __th_1 = a5;
  return xaBeX64TrampEmitConst("0 .Ltramp_sh_cbp;3 9 0 1;3 9 8 5;3 9 16 8;15 0 rt_bad_ret;3 9 24 0;71 208 9", __th_1);
}

/**
 * Shared outlined SysV entry helper `__xa_x64_tramp_sysv_entry` (`rdi=&rbp[base-off]`, `rsi=l_catch_f`,
 * `rdx=l_catch_r`, `r10=outer_rsp`, `rbp=tramp_rbp`, `rsp=tramp_rsp-8`). Outermost non-reentrant host entries skip
 * the 4-slot TC save (TC[320]=3, TC[504]=TC[73808], TC[65496]=0, TC[216]=0 on catch) and catch-return barrier
 * (TC[208] is already 0, which rt_unwind_return dispatches directly to rt_bad_ret).
 */
// local
function xaBeX64TrampShEntry(tcR15P: unknown, acc: unknown): unknown {
  const a0 = (() => {
    const __th_1 = acc;
    const __th_2 = cons([0n, "__xa_x64_tramp_sysv_entry"], __th_1);
    return xaBeX64TrampEmitConst("14 8 4 8;70 0 70040;70 11 70072;25 11 0;70 1 70064;25 11 1;5 ne .Ltramp_sh_rin;142 10 136 0;150 70040 1", __th_2);
  })();
  const a1 = xaBeX64TrampClearErrOnto(".Ltramp_sh_clrf", a0);
  const a4 = (() => {
    const __th_1 = a1;
    const __th_2 = xaBeX64TrampEmitConst("71 344 5;71 352 8;71 360 6", __th_1);
    const __th_3 = cons([21n], __th_2);
    const __th_4 = xaBeX64TrampEmitConst("0 .Ltramp_sh_rin;142 10 136 1;11 0 1;71 70040 0", __th_3);
    const __th_5 = cons([9n, "__xa_x64_tramp_tc_save"], __th_4);
    const __th_6 = xaBeX64TrampEmitConst("150 63392 0;150 320 3;150 200 0;150 224 0", __th_5);
    const __th_7 = xaBeX64TrampClearErrOnto(".Ltramp_sh_clrr", __th_6);
    return xaBeX64TrampEmitConst("71 344 5;71 352 8;71 360 2", __th_7);
  })();
  return cons([21n], xaBeX64TrampShCatchBarrier(tcR15P, a4));
}

/**
 * Shared outlined SysV normal-exit helper `__xa_x64_tramp_sysv_exit` (`rdi=&rbp[base-off]`, returns `r10=outer_rsp`).
 * Inlines the fast trim guard before `rt_lib_exit_maybe_trim` (clearing `[rbp-8]=0`, `TC[200]`, and `TC[224]` before
 * trim and `TC[208]` after so OOM/traps stay caught with zero stale GC roots) and skips 4-slot TC restoration on
 * outermost host exit; `%gs:` mode fuses host `%gs:` restoration at the tail. Single stack layout (`push rdi`/`pop rdi`).
 */
// local
function xaBeX64TrampShExit(tcR15P: unknown, acc: unknown): unknown {
  const a0 = (() => {
    const __th_1 = acc;
    const __th_2 = cons([0n, "__xa_x64_tramp_sysv_exit"], __th_1);
    const __th_3 = xaBeX64TrampEmitConst("18 7;2 10 7 -120;2 11 10 136;28 11 11;5 ne .Ltramp_sh_rex;70 11 70064;28 11 11;5 e .Ltramp_sh_clnf;163 7 7;9 rt_ffi_cleanup_unwind;0 .Ltramp_sh_clnf", __th_2);
    const __th_4 = xaBeX64TrampClearErrOnto(".Ltramp_sh_cexf", __th_3);
    return xaBeX64TrampEmitConst("70 11 69704;15 0 rt_slab_pool;2 0 0 16;25 11 0;5 ne .Ltramp_sh_trm;70 0 152;11 0 1;70 11 70136;22 0 11;5 ne .Ltramp_sh_trm;70 11 16;70 0 24;24 0 11;10 0 4194304;5 a .Ltramp_sh_trm;1 0 12;24 0 11;10 0 4194304;5 a .Ltramp_sh_trm;70 0 56;70 11 40;24 0 11;10 0 4194304;5 be .Ltramp_sh_ntrm;0 .Ltramp_sh_trm;163 0 0;3 5 -8 0;71 200 0;71 224 0;9 rt_lib_exit_maybe_trim;0 .Ltramp_sh_ntrm;163 0 0;71 208 0;71 200 0;71 224 0;71 70016 12;71 70024 13;71 70040 0;19 7;2 10 7 -120", __th_4);
  })();
  const a1 = (
    al_truthy(tcR15P)
      ? cons([21n], a0)
      : xaBeX64TrampEmitGsRestoreRet(".Ltramp_sh_ex_gsp", ".Ltramp_sh_ex_gsd", cons([0n, ".Ltramp_sh_ex_gs"], a0))
  );
  const a2 = (() => {
    const __th_1 = a1;
    const __th_2 = xaBeX64TrampEmitConst("0 .Ltramp_sh_rex;2 7 7 -112;70 11 70064;22 11 7;5 e .Ltramp_sh_clnr;9 rt_ffi_cleanup_unwind;0 .Ltramp_sh_clnr;2 7 4 0", __th_1);
    const __th_3 = cons([9n, "__xa_x64_tramp_tc_rest"], __th_2);
    const __th_4 = xaBeX64TrampClearErrOnto(".Ltramp_sh_cexr", __th_3);
    return xaBeX64TrampEmitConst("71 70016 12;71 70024 13;70 11 70040;12 11 1;71 70040 11;19 7;2 10 7 -120", __th_4);
  })();
  if (al_truthy(tcR15P)) {
    return cons([21n], a2);
  } else {
    return cons([7n, ".Ltramp_sh_ex_gs"], a2);
  }
}

/**
 * Shared outlined SysV fast & reentrant catch helpers `__xa_x64_tramp_sysv_catch_f` / `_catch_r`
 * (`rdi=&rbp[base-off]`, `rax=err_val`, returns `r10=outer_rsp`).
 */
// local
function xaBeX64TrampShCatch(tcR15P: unknown, acc: unknown): unknown {
  const af0 = (() => {
    const __th_1 = acc;
    const __th_2 = cons([0n, "__xa_x64_tramp_sysv_catch_f"], __th_1);
    return xaBeX64TrampEmitConst("18 7;4 3 7;4 14 7", __th_2);
  })();
  const af1 = (al_truthy(tcR15P) ? af0 : cons([4n, 15n, 7n], af0));
  const af = (() => {
    const __th_1 = af1;
    const __th_2 = xaBeX64TrampEmitConst("1 7 0;9 rt_ffi_set_last_err_val;163 7 7;4 6 1;9 rt_arena_unwind_to_depth;163 7 7;9 rt_ffi_cleanup_unwind;150 208 0;150 63392 0;150 200 0;150 224 0;150 216 0;150 320 3;70 11 73808;71 504 11;71 70016 12;71 70024 13;150 70040 0;19 7;2 10 7 -120", __th_1);
    return cons([21n], __th_2);
  })();
  const ar0 = (() => {
    const __th_1 = af;
    const __th_2 = cons([0n, "__xa_x64_tramp_sysv_catch_r"], __th_1);
    return xaBeX64TrampEmitConst("18 7;4 3 7;4 14 7", __th_2);
  })();
  const ar1 = (al_truthy(tcR15P) ? ar0 : cons([4n, 15n, 7n], ar0));
  const __th_1 = ar1;
  const __th_2 = xaBeX64TrampEmitConst("1 7 0;9 rt_ffi_set_last_err_val;2 7 4 0;2 7 7 -80;4 6 1;9 rt_arena_unwind_to_depth;2 7 4 0;2 7 7 -112;9 rt_ffi_cleanup_unwind;2 7 4 0", __th_1);
  const __th_3 = cons([9n, "__xa_x64_tramp_tc_rest"], __th_2);
  const __th_4 = xaBeX64TrampEmitConst("150 70048 1;71 70016 12;71 70024 13;70 11 70040;12 11 1;71 70040 11;19 7;2 10 7 -120", __th_3);
  return cons([21n], __th_4);
}

/** Emit once-per-object shared SysV export-c TC save/restore, entry/exit/catch, and `gs:` restore helpers. */
export function xaBeX64TrampSharedHelpers(tcR15P: unknown): unknown {
  const tcOffs = [208n, 63392n, 320n, 504n, 344n, 352n, 360n, 376n, 384n, 392n, 65496n, 200n, 216n, 224n, 70064n];
  const a1 = xaBeX64TrampSaveTcPtr(tcOffs, 0n, [[0n, "__xa_x64_tramp_tc_save"]]);
  const a2 = xaBeX64TrampRestTcPtr(tcOffs, 0n, cons([0n, "__xa_x64_tramp_tc_rest"], a1));
  const __th_1 = (
    al_truthy(tcR15P)
      ? a2
      : xaBeX64TrampEmitGsRestoreRet(".Ltramp_sh_gsp", ".Ltramp_sh_gsd", cons([0n, "__xa_x64_tramp_gs_rest"], a2))
  );
  const __th_2 = xaBeX64TrampShEntry(tcR15P, __th_1);
  const __th_3 = xaBeX64TrampShExit(tcR15P, __th_2);
  const __th_4 = xaBeX64TrampShCatch(tcR15P, __th_3);
  return reverse(__th_4);
}

/** Emit inline or outlined 15-slot TC save onto reversed IR accumulator `acc`. */
// local
function xaBeX64TrampSaveTcOpt(tcOffs: unknown, baseOff: unknown, outP: unknown, acc: unknown): unknown {
  if (al_truthy(outP)) {
    return cons([9n, "__xa_x64_tramp_tc_save"], cons([14n, 7n, 5n, baseOff], acc));
  } else {
    return xaBeX64TrampSaveTc(tcOffs, 0n, baseOff, acc);
  }
}

/** Emit inline or outlined 15-slot TC restore onto reversed IR accumulator `acc`. */
// local
function xaBeX64TrampRestTcOpt(tcOffs: unknown, baseOff: unknown, outP: unknown, acc: unknown): unknown {
  if (al_truthy(outP)) {
    return cons([9n, "__xa_x64_tramp_tc_rest"], cons([14n, 7n, 5n, baseOff], acc));
  } else {
    return xaBeX64TrampRestoreTc(tcOffs, 0n, baseOff, acc);
  }
}

/**
 * Emit SysV FFI v2 TC entry setup with optional outlined shared helper (`out-p`). Both `gs:` and `tc-r15`
 * admit the 4-slot fast path strictly when `TC[70040]==TC[70072]==TC[70064]==0` and clear ffi-last-err through
 * `xa-be-x64-tramp-clear-err-onto`, keeping `rt_lib_err_active` balanced on every export and callback.
 */
export function xaBeX64TrampSysvEntryOntoOpt(cSym: unknown, tcOffs: unknown, baseOff: unknown, tcR15P: unknown, outP: unknown, acc: unknown): unknown {
  const lCatchF = (".Ltramp_catf_" + cSym);
  const lCatchR = (".Ltramp_catr_" + cSym);
  if (al_truthy(outP)) {
    const __th_1 = acc;
    const __th_2 = cons([14n, 7n, 5n, baseOff], __th_1);
    const __th_3 = cons([15n, 6n, lCatchF], __th_2);
    const __th_4 = cons([15n, 2n, lCatchR], __th_3);
    return cons([9n, "__xa_x64_tramp_sysv_entry"], __th_4);
  } else {
    const lReentIn = (".Ltramp_rin_" + cSym);
    const lBody = (".Ltramp_body_" + cSym);
    const aF0 = (() => {
      const __th_1 = acc;
      const __th_2 = xaBeX64TrampEmitConst("70 0 70040;70 11 70072;25 11 0;70 1 70064;25 11 1", __th_1);
      const __th_3 = cons([5n, "ne", lReentIn], __th_2);
      return xaBeX64TrampEmitConst("142 10 136 0;150 70040 1", __th_3);
    })();
    const aF1 = xaBeX64TrampClearErrOnto((".Ltramp_clrf_" + cSym), aF0);
    const aF2 = (() => {
      const __th_1 = aF1;
      const __th_2 = cons([70n, 11n, 320n], __th_1);
      const __th_3 = cons([3n, 5n, al_wrap((baseOff - 16n)), 11n], __th_2);
      const __th_4 = cons([70n, 11n, 504n], __th_3);
      const __th_5 = cons([3n, 5n, al_wrap((baseOff - 24n)), 11n], __th_4);
      const __th_6 = cons([70n, 11n, 65496n], __th_5);
      const __th_7 = cons([3n, 5n, al_wrap((baseOff - 80n)), 11n], __th_6);
      const __th_8 = cons([70n, 11n, 216n], __th_7);
      const __th_9 = cons([3n, 5n, al_wrap((baseOff - 96n)), 11n], __th_8);
      const __th_10 = xaBeX64TrampEmitConst("71 344 5;71 352 4", __th_9);
      const __th_11 = cons([15n, 11n, lCatchF], __th_10);
      return cons([71n, 360n, 11n], __th_11);
    })();
    const aF3 = (
      al_truthy(tcR15P)
        ? cons([14n, 2n, 15n, 8704n], aF2)
        : cons([11n, 2n, 8704n], cons([70n, 2n, 0n], aF2))
    );
    const aR0 = (() => {
      const __th_1 = aF3;
      const __th_2 = xaBeX64TrampEmitConst("142 2 0 0;3 2 8 5;3 2 16 4;15 0 rt_bad_ret;3 2 24 0;71 208 2", __th_1);
      const __th_3 = cons([7n, lBody], __th_2);
      const __th_4 = cons([0n, lReentIn], __th_3);
      return xaBeX64TrampEmitConst("142 10 136 1;11 0 1;71 70040 0", __th_4);
    })();
    const aR1 = xaBeX64TrampSaveTcOpt(tcOffs, baseOff, null, aR0);
    const aR2 = (() => {
      const __th_1 = aR1;
      const __th_2 = xaBeX64TrampEmitConst("150 63392 0;150 320 3;150 200 0;150 224 0", __th_1);
      return xaBeX64TrampClearErrOnto((".Ltramp_clrr_" + cSym), __th_2);
    })();
    const __th_1 = aR2;
    const __th_2 = xaBeX64TrampEmitConst("71 344 5;71 352 4", __th_1);
    const __th_3 = cons([15n, 11n, lCatchR], __th_2);
    const __th_4 = cons([71n, 360n, 11n], __th_3);
    const __th_5 = xaBeX64TrampCatchBarrierOnto(cSym, __th_4);
    return cons([0n, lBody], __th_5);
  }
}

/** Emit SysV FFI v2 normal-return TC restoration with optional outlined shared helper (`out-p`). */
export function xaBeX64TrampSysvExitOntoOpt(cSym: unknown, tcOffs: unknown, baseOff: unknown, outerOff: unknown, nparams: unknown, tcR15P: unknown, outP: unknown, acc: unknown): unknown {
  if (al_truthy(outP)) {
    const __th_1 = acc;
    const __th_2 = cons([14n, 7n, 5n, baseOff], __th_1);
    return cons([9n, "__xa_x64_tramp_sysv_exit"], __th_2);
  } else {
    const lClnR = (".Ltramp_clnr_" + cSym);
    const lReentEx = (".Ltramp_rex_" + cSym);
    const lClnF = (".Ltramp_clnf_" + cSym);
    const lEpiOk = (".Ltramp_epok_" + cSym);
    const af0 = (() => {
      const __th_1 = acc;
      const __th_2 = cons([2n, 10n, 5n, outerOff], __th_1);
      const __th_3 = xaBeX64TrampEmitConst("2 11 10 136;28 11 11", __th_2);
      const __th_4 = cons([5n, "ne", lReentEx], __th_3);
      const __th_5 = xaBeX64TrampEmitConst("70 11 70064;28 11 11", __th_4);
      const __th_6 = cons([5n, "e", lClnF], __th_5);
      const __th_7 = xaBeX64TrampEmitConst("163 7 7;9 rt_ffi_cleanup_unwind", __th_6);
      const __th_8 = cons([0n, lClnF], __th_7);
      const __th_9 = xaBeX64TrampClearErrOnto((".Ltramp_cexf_" + cSym), __th_8);
      return xaBeX64TrampEmitConst("150 208 0;150 200 0;150 224 0", __th_9);
    })();
    const __th_1 = (() => {
      const __th_1 = af0;
      const __th_2 = cons([2n, 11n, 5n, al_wrap((baseOff - 16n))], __th_1);
      const __th_3 = cons([71n, 320n, 11n], __th_2);
      const __th_4 = cons([2n, 11n, 5n, al_wrap((baseOff - 24n))], __th_3);
      const __th_5 = cons([71n, 504n, 11n], __th_4);
      const __th_6 = cons([2n, 11n, 5n, al_wrap((baseOff - 80n))], __th_5);
      const __th_7 = cons([71n, 65496n, 11n], __th_6);
      const __th_8 = cons([2n, 11n, 5n, al_wrap((baseOff - 96n))], __th_7);
      const __th_9 = xaBeX64TrampEmitConst("71 216 11;71 70016 12;71 70024 13;150 70040 0", __th_8);
      const __th_10 = cons([2n, 10n, 5n, outerOff], __th_9);
      const __th_11 = cons([7n, lEpiOk], __th_10);
      const __th_12 = cons([0n, lReentEx], __th_11);
      const __th_13 = cons([2n, 7n, 5n, al_wrap((baseOff - 112n))], __th_12);
      const __th_14 = xaBeX64TrampEmitConst("70 11 70064;22 11 7", __th_13);
      const __th_15 = cons([5n, "e", lClnR], __th_14);
      const __th_16 = cons([9n, "rt_ffi_cleanup_unwind"], __th_15);
      return cons([0n, lClnR], __th_16);
    })();
    const __th_2 = xaBeX64TrampRestTcOpt(tcOffs, baseOff, null, __th_1);
    const __th_3 = xaBeX64TrampClearErrOnto((".Ltramp_cexr_" + cSym), __th_2);
    const __th_4 = xaBeX64TrampEmitConst("71 70016 12;71 70024 13;70 11 70040;12 11 1;71 70040 11", __th_3);
    const __th_5 = cons([2n, 10n, 5n, outerOff], __th_4);
    return cons([0n, lEpiOk], __th_5);
  }
}

/** Emit SysV FFI v2 nogc fast and reentrant catch handlers with optional outlined shared helpers (`out-p`). */
export function xaBeX64TrampSysvCatchOntoOpt(cSym: unknown, tcOffs: unknown, baseOff: unknown, outerOff: unknown, tcR15P: unknown, outP: unknown, acc: unknown): unknown {
  const lCatchF = (".Ltramp_catf_" + cSym);
  const lCatchR = (".Ltramp_catr_" + cSym);
  const lEpiEr = (".Ltramp_eper_" + cSym);
  if (al_truthy(outP)) {
    const __th_1 = acc;
    const __th_2 = cons([0n, lCatchF], __th_1);
    const __th_3 = cons([14n, 7n, 5n, baseOff], __th_2);
    const __th_4 = cons([9n, "__xa_x64_tramp_sysv_catch_f"], __th_3);
    const __th_5 = cons([7n, lEpiEr], __th_4);
    const __th_6 = cons([0n, lCatchR], __th_5);
    const __th_7 = cons([14n, 7n, 5n, baseOff], __th_6);
    const __th_8 = cons([9n, "__xa_x64_tramp_sysv_catch_r"], __th_7);
    return cons([0n, lEpiEr], __th_8);
  } else {
    const af0 = (() => {
      const __th_1 = acc;
      const __th_2 = cons([0n, lCatchF], __th_1);
      return xaBeX64TrampEmitConst("4 3 7;4 14 7", __th_2);
    })();
    const af1 = (al_truthy(tcR15P) ? af0 : cons([4n, 15n, 7n], af0));
    const af = (() => {
      const __th_1 = af1;
      const __th_2 = xaBeX64TrampEmitConst("1 7 0;9 rt_ffi_set_last_err_val", __th_1);
      const __th_3 = cons([2n, 7n, 5n, al_wrap((baseOff - 80n))], __th_2);
      const __th_4 = xaBeX64TrampEmitConst("4 6 1;9 rt_arena_unwind_to_depth;163 7 7;9 rt_ffi_cleanup_unwind;150 208 0;150 63392 0;150 200 0;150 224 0", __th_3);
      const __th_5 = cons([2n, 11n, 5n, al_wrap((baseOff - 16n))], __th_4);
      const __th_6 = cons([71n, 320n, 11n], __th_5);
      const __th_7 = cons([2n, 11n, 5n, al_wrap((baseOff - 24n))], __th_6);
      const __th_8 = cons([71n, 504n, 11n], __th_7);
      const __th_9 = cons([2n, 11n, 5n, al_wrap((baseOff - 80n))], __th_8);
      const __th_10 = cons([71n, 65496n, 11n], __th_9);
      const __th_11 = cons([2n, 11n, 5n, al_wrap((baseOff - 96n))], __th_10);
      const __th_12 = xaBeX64TrampEmitConst("71 216 11;71 70016 12;71 70024 13;150 70040 0", __th_11);
      const __th_13 = cons([2n, 10n, 5n, outerOff], __th_12);
      return cons([7n, lEpiEr], __th_13);
    })();
    const ar0 = (() => {
      const __th_1 = af;
      const __th_2 = cons([0n, lCatchR], __th_1);
      return xaBeX64TrampEmitConst("4 3 7;4 14 7", __th_2);
    })();
    const ar1 = (al_truthy(tcR15P) ? ar0 : cons([4n, 15n, 7n], ar0));
    const __th_1 = (() => {
      const __th_1 = ar1;
      const __th_2 = xaBeX64TrampEmitConst("1 7 0;9 rt_ffi_set_last_err_val", __th_1);
      const __th_3 = cons([2n, 7n, 5n, al_wrap((baseOff - 80n))], __th_2);
      const __th_4 = xaBeX64TrampEmitConst("4 6 1;9 rt_arena_unwind_to_depth", __th_3);
      const __th_5 = cons([2n, 7n, 5n, al_wrap((baseOff - 112n))], __th_4);
      return cons([9n, "rt_ffi_cleanup_unwind"], __th_5);
    })();
    const __th_2 = xaBeX64TrampRestTcOpt(tcOffs, baseOff, null, __th_1);
    const __th_3 = xaBeX64TrampEmitConst("150 70048 1;71 70016 12;71 70024 13;70 11 70040;12 11 1;71 70040 11", __th_2);
    const __th_4 = cons([2n, 10n, 5n, outerOff], __th_3);
    return cons([0n, lEpiEr], __th_4);
  }
}

/**
 * Return t when `params`/`ret-ty` qualify for the inline scalar register-direct Tier-0 fast path (0..6 GPR scalar params,
 * scalar/void return).
 */
// local
function xaBeX64TrampFastSigP(params: unknown, retTy: unknown, n: unknown): unknown {
  if ((params === null)) {
    return (
      al_equal(retTy, "i64") ||
      (
        al_equal(retTy, "int") ||
        (
          al_equal(retTy, "u64") ||
          (
            al_equal(retTy, "c-ptr") ||
            (
              al_equal(retTy, "i32") ||
              (al_equal(retTy, "u32") || (al_equal(retTy, "bool") || al_equal(retTy, "void")))
            )
          )
        )
      )
    );
  } else {
    const fty = xaBeX64ParamFty(head(params));
    return (
      (n < 6n)
        ? (
          (al_equal(fty, "i64") ||
            al_equal(fty, "int") ||
            al_equal(fty, "u64") ||
            al_equal(fty, "c-ptr") ||
            al_equal(fty, "i32") ||
            al_equal(fty, "u32") ||
            al_equal(fty, "bool"))
            ? xaBeX64TrampFastSigP(tail(params), retTy, al_wrap((n + 1n)))
            : null
        )
        : null
    );
  }
}

/**
 * Emit non-destructive in-place fixnum range checks for 0..6 scalar GPR args (branching to `l-sl` on overflow
 * before modifying any incoming C argument register).
 */
// local
function xaBeX64TrampFastChkArgs(params: unknown, idx: unknown, lSl: unknown, acc: unknown): unknown {
  if ((params === null)) {
    return acc;
  } else {
    const fty = xaBeX64ParamFty(head(params));
    const reg = nth(idx, [7n, 6n, 2n, 1n, 8n, 9n]);
    return xaBeX64TrampFastChkArgs(tail(params), al_wrap((idx + 1n)), lSl, ((al_equal(fty, "u64") || al_equal(fty, "c-ptr")) ? (() => {
      const __th_1 = acc;
      const __th_2 = cons([1n, 11n, reg], __th_1);
      const __th_3 = cons([35n, 11n, 60n], __th_2);
      const __th_4 = cons([28n, 11n, 11n], __th_3);
      return cons([5n, "ne", lSl], __th_4);
    })() : ((al_equal(fty, "i64") || al_equal(fty, "int")) ? (() => {
      const __th_1 = acc;
      const __th_2 = cons([1n, 11n, reg], __th_1);
      const __th_3 = cons([34n, 11n, 3n], __th_2);
      const __th_4 = cons([36n, 11n, 3n], __th_3);
      const __th_5 = cons([22n, reg, 11n], __th_4);
      return cons([5n, "ne", lSl], __th_5);
    })() : acc)));
  }
}

/** Tag 0..6 validated scalar GPR args in-place in SysV registers `rdi..r9` (zero stack spills/reloads). */
// local
function xaBeX64TrampFastTagArgs(params: unknown, idx: unknown, acc: unknown): unknown {
  if ((params === null)) {
    return acc;
  } else {
    const fty = xaBeX64ParamFty(head(params));
    const reg = nth(idx, [7n, 6n, 2n, 1n, 8n, 9n]);
    return xaBeX64TrampFastTagArgs(tail(params), al_wrap((idx + 1n)), ((al_equal(fty, "i64") || al_equal(fty, "int") || al_equal(fty, "u64") || al_equal(fty, "c-ptr")) ? cons([34n, reg, 3n], acc) : (al_equal(fty, "i32") ? (() => {
      const __th_1 = acc;
      const __th_2 = cons([145n, 32n, reg, reg], __th_1);
      return cons([34n, reg, 3n], __th_2);
    })() : (al_equal(fty, "u32") ? (() => {
      const __th_1 = acc;
      const __th_2 = cons([56n, reg, reg], __th_1);
      return cons([34n, reg, 3n], __th_2);
    })() : (al_equal(fty, "bool") ? (() => {
      const __th_1 = acc;
      const __th_2 = cons([31n, reg, 255n], __th_1);
      const __th_3 = cons([28n, reg, reg], __th_2);
      const __th_4 = cons([4n, 11n, 7n], __th_3);
      const __th_5 = cons([16n, 10n, "rt_val_t"], __th_4);
      const __th_6 = cons([76n, "ne", 11n, 10n], __th_5);
      return cons([1n, reg, 11n], __th_6);
    })() : acc)))));
  }
}

/** Return t when `params` contains any 64-bit integer/pointer type that can overflow 61/60-bit fixnum range. */
// local
function xaBeX64TrampHasOvfArgP(params: unknown): unknown {
  if ((params === null)) {
    return null;
  } else {
    const fty = xaBeX64ParamFty(head(params));
    return (
      al_equal(fty, "i64")
        ? true
        : (
          al_equal(fty, "int")
            ? true
            : (
              al_equal(fty, "u64")
                ? true
                : (al_equal(fty, "c-ptr") ? true : xaBeX64TrampHasOvfArgP(tail(params)))
            )
        )
    );
  }
}

/** Load 0..6 saved C GPR args from `[r10 + i*8]` directly into `rdi..r9` onto reversed `acc`. */
// local
function xaBeX64TrampFastLoadCargs(i: unknown, n: unknown, acc: unknown): unknown {
  if ((i >= n)) {
    return acc;
  } else {
    return xaBeX64TrampFastLoadCargs(al_wrap((i + 1n)), n, cons([2n, nth(i, [7n, 6n, 2n, 1n, 8n, 9n]), 10n, al_wrap((i * 8n))], acc));
  }
}

/**
 * Emit SysV x86-64 FFI v2 (0..16 params) export-c / callback trampoline with optional outlined cold helpers (`out-p`).
 * Single unified frame (`rbp+216`) for exact DWARF CFI across all normal/catch paths; 0..6 scalar GPR exports skip
 * GC-slot nil-fills and stack marshaling on the fixnum fast path, falling back to cold `.Ltramp_msl` on BigInt overflow.
 */
export function xaBeX64EmitExportCTrampSysvV2Opt(cSym: unknown, alienFn: unknown, params: unknown, retTy: unknown, tcR15P: unknown, onErr: unknown, outP: unknown): unknown {
  const nparams = xaListLen(params);
  const argCnts = xaBeX64CountParamTys(params, 0n, 0n);
  const ngpr = head(argCnts);
  const nfpr = tail(argCnts);
  const mSlots = ((nparams > 0n) ? nparams : 1n);
  const baseOff = al_wrap((-16n - al_wrap((mSlots * 8n))));
  const outerOff = al_wrap((baseOff - 120n));
  const rawFrame = al_wrap((al_wrap((mSlots * 8n)) + 128n));
  const frameSz = (((rawFrame & 15n) === 0n) ? rawFrame : al_wrap((rawFrame + 8n)));
  const tcOffs = [208n, 63392n, 320n, 504n, 344n, 352n, 360n, 376n, 384n, 392n, 65496n, 200n, 216n, 224n, 70064n];
  const lFail = (".Ltramp_fail_" + cSym);
  const lPrOk = (".Ltramp_prok_" + cSym);
  const lDnOk = (".Ltramp_dnok_" + cSym);
  const lPrEr = (".Ltramp_prer_" + cSym);
  const lDnEr = (".Ltramp_dner_" + cSym);
  const lGsKeep = (".Ltramp_gsk_" + cSym);
  const lMsl = (".Ltramp_msl_" + cSym);
  const lGo = (".Ltramp_go_" + cSym);
  const scFastP = (al_truthy(outP) ? xaBeX64TrampFastSigP(params, retTy, 0n) : null);
  const a0Pre = (() => {
    const __th_1 = [[0n, cSym]];
    const __th_2 = cons([18n, 3n], __th_1);
    const __th_3 = cons([18n, 5n], __th_2);
    const __th_4 = cons([18n, 12n], __th_3);
    const __th_5 = cons([18n, 13n], __th_4);
    const __th_6 = cons([18n, 14n], __th_5);
    const __th_7 = cons([18n, 15n], __th_6);
    return cons([12n, 4n, 152n], __th_7);
  })();
  const a0G = xaBeX64TrampSaveGprs(0n, ((ngpr > 6n) ? 6n : ngpr), a0Pre);
  const a0F = xaBeX64TrampSaveFprs(0n, ((nfpr > 8n) ? 8n : nfpr), a0G);
  const a0 = cons([9n, "rt_lib_enter"], a0F);
  const a1a = (() => {
    const __th_1 = a0;
    const __th_2 = cons([28n, 0n, 0n], __th_1);
    return cons([5n, "e", lFail], __th_2);
  })();
  const a1b = (
    al_truthy(tcR15P)
      ? (() => {
        const __th_1 = a1a;
        return xaBeX64TrampEmitConst("1 15 0;70 12 70016;70 13 70024;4 3 7;4 14 7", __th_1);
      })()
      : (() => {
        const __th_1 = a1a;
        const __th_2 = xaBeX64TrampEmitConst("3 4 112 2;3 4 120 0;2 11 0 70032;3 4 128 11;22 2 0", __th_1);
        const __th_3 = cons([5n, "e", lGsKeep], __th_2);
        const __th_4 = cons([3n, 0n, 70032n, 2n], __th_3);
        const __th_5 = cons([0n, lGsKeep], __th_4);
        return xaBeX64TrampEmitConst("2 12 0 70016;2 13 0 70024;4 3 7;4 14 7;4 15 7", __th_5);
      })()
  );
  const a1 = (() => {
    const __th_1 = a1b;
    const __th_2 = xaBeX64TrampEmitConst("1 10 4;20 0;1 5 4", __th_1);
    const __th_3 = cons([20n, (al_truthy(scFastP) ? 0n : mSlots)], __th_2);
    const __th_4 = cons([12n, 4n, frameSz], __th_3);
    return cons([3n, 5n, outerOff, 10n], __th_4);
  })();
  const a2 = (al_truthy(scFastP) ? a1 : xaBeX64TrampNilSlots(0n, mSlots, a1));
  const a4 = xaBeX64TrampSysvEntryOntoOpt(cSym, tcOffs, baseOff, tcR15P, outP, a2);
  const a6 = (
    al_truthy(scFastP)
      ? (() => {
        const __th_1 = a4;
        const __th_2 = cons([2n, 10n, 5n, outerOff], __th_1);
        const __th_3 = xaBeX64TrampFastLoadCargs(0n, nparams, __th_2);
        const __th_4 = xaBeX64TrampFastChkArgs(params, 0n, lMsl, __th_3);
        const __th_5 = xaBeX64TrampFastTagArgs(params, 0n, __th_4);
        return cons([0n, lGo], __th_5);
      })()
      : (() => {
        const a5 = xaBeX64TrampMarshalArgsSysv(params, 0n, 0n, 0n, 0n, outerOff, cSym, a4);
        return xaBeX64TrampLoadAlienArgs(0n, (((nparams > 0n) && (nparams <= 6n)) ? al_wrap((nparams - 1n)) : nparams), a5);
      })()
  );
  const a7 = cons([9n, alienFn], a6);
  const a8 = xaBeX64TrampUnmarshalRet(retTy, outerOff, cSym, a7);
  const a11 = xaBeX64TrampSysvExitOntoOpt(cSym, tcOffs, baseOff, outerOff, nparams, tcR15P, outP, a8);
  const a12 = (al_truthy(tcR15P) ? a11 : (al_truthy(outP) ? a11 : xaBeX64TrampEmitGsRestore(lPrOk, lDnOk, a11)));
  const a13 = (al_equal(retTy, "void") ? a12 : (al_equal(retTy, "f64") ? cons([95n, 0n, 10n, 0n], a12) : (al_equal(retTy, "f32") ? cons([114n, 0n, 10n, 0n], a12) : cons([2n, 0n, 10n, 0n], a12))));
  const lEp = (".Ltramp_ep_" + cSym);
  const a14 = (() => {
    const __th_1 = a13;
    const __th_2 = cons([1n, 4n, 10n], __th_1);
    const __th_3 = cons([0n, lEp], __th_2);
    const __th_4 = cons([11n, 4n, 152n], __th_3);
    const __th_5 = cons([19n, 15n], __th_4);
    const __th_6 = cons([19n, 14n], __th_5);
    const __th_7 = cons([19n, 13n], __th_6);
    const __th_8 = cons([19n, 12n], __th_7);
    const __th_9 = cons([19n, 5n], __th_8);
    const __th_10 = cons([19n, 3n], __th_9);
    return cons([21n], __th_10);
  })();
  const a15 = (
    (al_truthy(scFastP) && al_truthy(xaBeX64TrampHasOvfArgP(params)))
      ? (() => {
        const __th_1 = cons([142n, 5n, -8n, mSlots], cons([0n, lMsl], a14));
        const __th_2 = xaBeX64TrampNilSlots(0n, mSlots, __th_1);
        const __th_3 = xaBeX64TrampMarshalArgsSysv(params, 0n, 0n, 0n, 0n, outerOff, cSym, __th_2);
        const __th_4 = xaBeX64TrampLoadAlienArgs(0n, al_wrap((nparams - 1n)), __th_3);
        return cons([7n, lGo], __th_4);
      })()
      : a14
  );
  const a17 = xaBeX64TrampSysvCatchOntoOpt(cSym, tcOffs, baseOff, outerOff, tcR15P, outP, a15);
  const a18 = (al_truthy(tcR15P) ? a17 : (al_truthy(outP) ? cons([9n, "__xa_x64_tramp_gs_rest"], a17) : xaBeX64TrampEmitGsRestore(lPrEr, lDnEr, a17)));
  const a19 = xaBeX64TrampErrRetOnto(retTy, onErr, a18);
  const __th_1 = (() => {
    const __th_1 = a19;
    const __th_2 = cons([1n, 4n, 10n], __th_1);
    return cons([7n, lEp], __th_2);
  })();
  const __th_2 = cons([0n, lFail], __th_1);
  const __th_3 = xaBeX64TrampErrRetOnto(retTy, onErr, __th_2);
  const __th_4 = cons([7n, lEp], __th_3);
  return reverse(__th_4);
}

/** Emit self-contained SysV x86-64 FFI v2 export-c / callback trampoline with explicit `:on-error` sentinel. */
export function xaBeX64EmitExportCTrampSysvV2Err(cSym: unknown, alienFn: unknown, params: unknown, retTy: unknown, tcR15P: unknown, onErr: unknown): unknown {
  return xaBeX64EmitExportCTrampSysvV2Opt(cSym, alienFn, params, retTy, tcR15P, onErr, null);
}

/** Count GPR and FP parameters in an export-c parameter list (`c-bytes` consumes 2 GPR slots), returning (cons ng nf). */
export function xaBeX64CountParamTys(params: unknown, ng: unknown, nf: unknown): unknown {
  if ((params === null)) {
    return cons(ng, nf);
  } else {
    const fty = xaBeX64ParamFty(head(params));
    if ((al_equal(fty, "f64") || al_equal(fty, "f32"))) {
      return xaBeX64CountParamTys(tail(params), ng, al_wrap((nf + 1n)));
    } else if ((al_equal(fty, "c-bytes") || al_equal(fty, "c-bytes-view") || al_equal(fty, "c-mut-bytes"))) {
      return xaBeX64CountParamTys(tail(params), al_wrap((ng + 2n)), nf);
    } else {
      return xaBeX64CountParamTys(tail(params), al_wrap((ng + 1n)), nf);
    }
  }
}

/** Emit x86-64 export-c trampoline IR with optional shared-helper outlining (`out-p`). */
export function xaBeX64EmitExportCTrampLblTdOpt(exportDecl: unknown, libPfx: unknown, flbl: unknown, td: unknown, outP: unknown): unknown {
  const cSym = xaFfiExpCSym(exportDecl);
  const alienFn = (stringp(flbl) ? flbl : al_str(xaFfiExpAlienFn(exportDecl)));
  const params = xaFfiExpParams(exportDecl);
  const retTy = al_str(xaFfiExpRet(exportDecl));
  const onErr = xaFfiExpOnError(exportDecl);
  const win64P = ((!(td === null)) ? xaTgtWin64AbiP(td) : null);
  const tcR15P = ((!(td === null)) ? xaTgtTcR15P(td) : null);
  if (al_truthy(win64P)) {
    return xaBeX64EmitExportCTrampWin64Err(cSym, alienFn, params, retTy, onErr);
  } else if (al_truthy(tcR15P)) {
    return xaBeX64EmitExportCTrampSysvV2Opt(cSym, alienFn, params, retTy, true, onErr, outP);
  } else {
    return xaBeX64EmitExportCTrampSysvV2Opt(cSym, alienFn, params, retTy, null, onErr, outP);
  }
}

/** Emit x86-64 export-c trampoline IR for target descriptor td (SysV 0..16, Android-x64 tc-r15, Win64). */
export function xaBeX64EmitExportCTrampLblTd(exportDecl: unknown, libPfx: unknown, flbl: unknown, td: unknown): unknown {
  return xaBeX64EmitExportCTrampLblTdOpt(exportDecl, libPfx, flbl, td, null);
}

/**
 * Push a catch-return barrier record {prev, rbp, rsp, rt_bad_ret} above the outer frames' records onto the reversed
 * trampoline IR (gs:[208] is saved and restored by the caller on both exits), matching the SysV v1 export-c trampoline:
 * nested catch-return frames never overwrite outer records and an escaping return-val traps into the catch path.
 */
export function xaBeX64TrampCatchBarrierOnto(cSym: unknown, acc: unknown): unknown {
  const lCbZero = (".Ltramp_cbz_" + cSym);
  const lCbChk = (".Ltramp_cbc_" + cSym);
  const lCbPush = (".Ltramp_cbp_" + cSym);
  const __th_1 = acc;
  const __th_2 = xaBeX64TrampEmitConst("70 1 208;10 1 0", __th_1);
  const __th_3 = cons([5n, "e", lCbZero], __th_2);
  const __th_4 = xaBeX64TrampEmitConst("14 2 1 32;70 0 0;11 0 63392;22 2 0", __th_3);
  const __th_5 = cons([5n, "ne", lCbChk], __th_4);
  const __th_6 = xaBeX64TrampEmitConst("70 2 0;11 2 66624", __th_5);
  const __th_7 = cons([7n, lCbPush], __th_6);
  const __th_8 = cons([0n, lCbChk], __th_7);
  const __th_9 = xaBeX64TrampEmitConst("70 0 0;11 0 69632;22 2 0;5 ae rt_err_catch_depth", __th_8);
  const __th_10 = cons([7n, lCbPush], __th_9);
  const __th_11 = cons([0n, lCbZero], __th_10);
  const __th_12 = xaBeX64TrampEmitConst("70 2 0;11 2 8704", __th_11);
  const __th_13 = cons([0n, lCbPush], __th_12);
  return xaBeX64TrampEmitConst("3 2 0 1;3 2 8 5;3 2 16 4;15 0 rt_bad_ret;3 2 24 0;71 208 2", __th_13);
}

/**
 * Clear this thread's ffi-last-err (TC[70048]) and, only on its 1 -> 0 transition, lock-decrement rt_lib_err_active
 * inline (r10/r11 scratch, flags clobbered) as rt_ffi_clear_last_err does, with no call or extra runtime root: the
 * count then equals the number of TCs holding an unread alien_last_error, which the TC-free leaf entry guard needs.
 * Every SysV v2 entry and normal exit (`gs:` and `tc-r15`, exports and static callbacks) clears through it.
 */
export function xaBeX64TrampClearErrOnto(lSkip: unknown, acc: unknown): unknown {
  const __th_1 = acc;
  const __th_2 = xaBeX64TrampEmitConst("70 11 70048;28 11 11", __th_1);
  const __th_3 = cons([5n, "e", lSkip], __th_2);
  const __th_4 = xaBeX64TrampEmitConst("150 70048 0;15 11 rt_lib_err_active;4 10 -1;72 11 0 10", __th_3);
  return cons([0n, lSkip], __th_4);
}

// local
function xaBeX64PpSldHasCandP(xs: unknown): boolean {
  if (((xs === null) || (tail(xs) === null))) {
    return null;
  } else {
    const i0 = head(xs);
    const op = head(i0);
    const r1 = tail(xs);
    if ((!((op === 42n) || (op === 120n)))) {
      return xaBeX64PpSldHasCandP(r1);
    } else {
      const d = nth(1n, i0);
      const rc = (((head(head(r1)) === 0n) && pairp(tail(r1))) ? tail(r1) : r1);
      const i1 = head(rc);
      const o1 = head(i1);
      if ((pairp(tail(rc)) &&
        al_truthy((() => {
          const o2 = head(head(tail(rc)));
          return (
            (al_bool((o2 === 5n)) || al_bool((o2 === 6n))) &&
            (
              (
                (al_bool((o1 === 22n)) || al_bool((o1 === 28n))) &&
                (al_bool((!(nth(1n, i1) === d))) && al_bool((!(nth(2n, i1) === d))))
              ) ||
              (al_bool((o1 === 10n)) && al_bool((!(nth(1n, i1) === d))))
            )
          );
        })()))) {
        return true;
      } else {
        return xaBeX64PpSldHasCandP(r1);
      }
    }
  }
}

export function xaBeX64PpSldLvCtx(ir: unknown, noMvRetP: unknown, lvCtx: unknown): unknown {
  if ((!(lvCtx === null))) {
    return lvCtx;
  } else {
    const refM = xaBeX64CollectRefLbls(ir, new Map());
    const sp = xaBeX64LvSplit(
      ir,
      refM,
      null,
      0n,
      null,
      null,
      null,
      al_bool((!al_truthy(noMvRetP))),
      null,
      new Map()
    );
    const blksRaw = nth(0n, sp);
    const lblToBid = nth(1n, sp);
    const retMask = (al_truthy(xaBeX64LvHasLcallP(ir, null, null)) ? 131071n : (al_truthy(nth(2n, sp)) ? 61759n : (al_eq(noMvRetP, sym("sr1")) ? 61497n : 61501n)));
    const blks = ((blksRaw === null) ? null : xaBeX64LvPrepBlks(blksRaw, lblToBid, null, retMask, null));
    const liveInM = ((blks === null) ? null : xaBeX64LvSolve(blks, al_len(blks)));
    if ((liveInM === null)) {
      return null;
    } else {
      return [lblToBid, liveInM, retMask, -1n];
    }
  }
}

/**
 * Explicit allowlist of strictly 0-argument non-returning runtime traps (excludes returning `rt_err_i64_msg`,
 * `rt_err_user`, and all argument-taking `rt_err_*` routines).
 */
export function xaBeX64PpSldTrapCallP(tgt: unknown): boolean {
  return (
    stringp(tgt) &&
    (
      al_equal(tgt, "rt_prim_oob") ||
      (
        al_equal(tgt, "rt_prim_oob_val") ||
        (
          al_equal(tgt, "rt_div_zero") ||
          (
            al_equal(tgt, "rt_gc_oom") ||
            (
              al_equal(tgt, "rt_sb_stack_err") ||
              (
                al_equal(tgt, "rt_sandbox_fuel_err") ||
                (
                  al_equal(tgt, "rt_err_pair") ||
                  (
                    al_equal(tgt, "rt_err_pair_val") ||
                    (
                      al_equal(tgt, "rt_err_not_num") ||
                      (
                        al_equal(tgt, "rt_err_not_num_val") ||
                        (
                          al_equal(tgt, "rt_err_not_str") ||
                          (
                            al_equal(tgt, "rt_err_not_str_val") ||
                            (
                              al_equal(tgt, "rt_err_not_vec") ||
                              (
                                al_equal(tgt, "rt_err_str_big") ||
                                (
                                  al_equal(tgt, "rt_err_str_big_val") ||
                                  (
                                    al_equal(tgt, "rt_err_arity") ||
                                    (
                                      al_equal(tgt, "rt_err_notfn") ||
                                      (
                                        al_equal(tgt, "rt_err_type") ||
                                        (
                                          al_equal(tgt, "rt_err_type_val") ||
                                          (
                                            al_equal(tgt, "rt_err_match_arity") ||
                                            (
                                              al_equal(tgt, "rt_err_match_fail") ||
                                              (
                                                al_equal(tgt, "rt_err_i64raw_ovf") ||
                                                (
                                                  al_equal(tgt, "rt_err_catch_depth") ||
                                                  (
                                                    al_equal(tgt, "rt_err_not_map") ||
                                                    (
                                                      al_equal(tgt, "rt_err_not_slice") ||
                                                      (
                                                        al_equal(tgt, "rt_err_depth") ||
                                                        (
                                                          al_equal(tgt, "rt_err_i32_rng") ||
                                                          (
                                                            al_equal(tgt, "rt_err_u8_rng") ||
                                                            (
                                                              al_equal(tgt, "rt_err_f32add_len") ||
                                                              (
                                                                al_equal(tgt, "rt_err_i32add_len") ||
                                                                (
                                                                  al_equal(tgt, "rt_err_nul") ||
                                                                  (
                                                                    al_equal(tgt, "rt_err_io") ||
                                                                    (al_equal(tgt, "rt_err_f64_int") || al_equal(tgt, "rt_err_arena_depth"))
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
 * Stage-0 tail-recursive CFG deadness proof for non-pointer-proven `d` (treats strictly 0-arg noreturn runtime
 * traps as dead exits; treats `op 75` (`pause`) as fallthrough; fails closed on all other calls or budget exhaustion).
 */
// local
function xaBeX64PpSldDeadCfgP(d: bigint, xs: unknown, ltM: unknown, wl: unknown, seen: unknown, fuel: bigint, em: unknown, ev: unknown, retM: bigint): boolean {
  if ((fuel <= 0n)) {
    return null;
  } else if ((xs === null)) {
    if ((wl === null)) {
      return true;
    } else {
      const nx = head(wl);
      if (seen.has(nx)) {
        return xaBeX64PpSldDeadCfgP(d, null, ltM, tail(wl), seen, fuel, em, ev, retM);
      } else {
        const tl = (ltM.get(nx) ?? null);
        if ((tl === null)) {
          return null;
        } else {
          return xaBeX64PpSldDeadCfgP(d, tl, ltM, tail(wl), mapPut(seen, nx, true), fuel, em, ev, retM);
        }
      }
    }
  } else {
    const ins = head(xs);
    const r1 = tail(xs);
    const op = head(ins);
    const bit = al_wrap((1n << (d & 63n)));
    if ((op === 0n)) {
      const lbl = nth(1n, ins);
      if (seen.has(lbl)) {
        return xaBeX64PpSldDeadCfgP(d, null, ltM, wl, seen, fuel, em, ev, retM);
      } else {
        return xaBeX64PpSldDeadCfgP(d, r1, ltM, wl, mapPut(seen, lbl, true), al_wrap((fuel - 1n)), em, ev, retM);
      }
    } else if (((op === 51n) || (op === 75n) || (op === 191n) || (op === 267n))) {
      return xaBeX64PpSldDeadCfgP(d, r1, ltM, wl, seen, al_wrap((fuel - 1n)), em, ev, retM);
    } else if ((op === 21n)) {
      if (((retM & bit) === 0n)) {
        return xaBeX64PpSldDeadCfgP(d, null, ltM, wl, seen, al_wrap((fuel - 1n)), em, ev, retM);
      } else {
        return null;
      }
    } else if ((op === 9n)) {
      if (al_truthy(xaBeX64PpSldTrapCallP(nth(1n, ins)))) {
        return xaBeX64PpSldDeadCfgP(d, null, ltM, wl, seen, al_wrap((fuel - 1n)), em, ev, retM);
      } else {
        return null;
      }
    } else if (((op === 7n) || (op === 8n))) {
      const tgt = nth(1n, ins);
      if (al_truthy(xaBeX64PeepLocalLblP(tgt))) {
        return xaBeX64PpSldDeadCfgP(d, null, ltM, cons(tgt, wl), seen, al_wrap((fuel - 1n)), em, ev, retM);
      } else {
        return null;
      }
    } else if (((op === 5n) || (op === 6n))) {
      const tgt = nth(2n, ins);
      if (al_truthy(xaBeX64PeepLocalLblP(tgt))) {
        return xaBeX64PpSldDeadCfgP(d, r1, ltM, cons(tgt, wl), seen, al_wrap((fuel - 1n)), em, ev, retM);
      } else {
        return null;
      }
    } else if (((op === 59n) || (op === 60n))) {
      return null;
    } else {
      const u0 = xaBeX64LvStep(ins, 0n, em, ev, null, 0n);
      if ((!((u0 & bit) === 0n))) {
        return null;
      } else {
        const u1 = xaBeX64LvStep(ins, bit, em, ev, null, 0n);
        if (((u1 & bit) === 0n)) {
          return xaBeX64PpSldDeadCfgP(d, null, ltM, wl, seen, al_wrap((fuel - 1n)), em, ev, retM);
        } else {
          return xaBeX64PpSldDeadCfgP(d, r1, ltM, wl, seen, al_wrap((fuel - 1n)), em, ev, retM);
        }
      }
    }
  }
}

/** Exact deadness check for register `d` starting at `xs` (peephole bounded scan + exact CFG `lv-ctx`). */
export function xaBeX64PpSldDeadP(d: bigint, xs: unknown, ltM: unknown, noMvRetP: unknown, lvCtx: unknown): boolean {
  return al_or(
    xaBeX64PpR2DeadSrP(d, xs, ltM, noMvRetP, 96n),
    () => (
      (!(lvCtx === null))
        ? (
          (!(d === nth(3n, lvCtx)))
            ? xaBeX64PpHbmRegDeadP(d, xs, nth(0n, lvCtx), nth(1n, lvCtx), nth(2n, lvCtx))
            : null
        )
        : null
    )
  );
}

/** Deadness check for non-pointer-proven `d` (adds CFG traversal treating 0-arg noreturn traps as dead exits). */
// local
function xaBeX64PpSldDeadNonptrP(d: bigint, xs: unknown, ltM: unknown, noMvRetP: unknown, lvCtx: unknown): boolean {
  return al_or(
    xaBeX64PpSldDeadP(d, xs, ltM, noMvRetP, lvCtx),
    () => (
      ((lvCtx === null) || (!(d === nth(3n, lvCtx))))
        ? (() => {
          const rm = ((lvCtx === null) ? 61501n : nth(2n, lvCtx));
          return xaBeX64PpSldDeadCfgP(d, xs, ltM, null, new Map(), 2400n, new Map(), null, rm);
        })()
        : null
    )
  );
}

/** Exact deadness check for register `d` at local branch target `lbl`. */
export function xaBeX64PpSldDeadLblP(d: bigint, lbl: unknown, ltM: unknown, noMvRetP: unknown, lvCtx: unknown, nonptrP: boolean): boolean {
  return al_or(
    (
      (!(lvCtx === null))
        ? (
          (!(d === nth(3n, lvCtx)))
            ? (() => {
              const bid = ((nth(0n, lvCtx)).get(lbl) ?? null);
              return (
                al_bool((!(bid === null))) &&
                al_bool(((al_vec_ref(nth(1n, lvCtx), bid) & al_wrap((1n << (d & 63n)))) === 0n))
              );
            })()
            : null
        )
        : null
    ),
    () => (() => {
      const tl = (ltM.get(lbl) ?? null);
      return (
        (!(tl === null))
          ? (
            al_truthy(nonptrP)
              ? xaBeX64PpSldDeadNonptrP(d, tl, ltM, noMvRetP, lvCtx)
              : xaBeX64PpSldDeadP(d, tl, ltM, noMvRetP, lvCtx)
          )
          : null
      );
    })()
  );
}

/** O(1) check: `(120 d ...)` consumed only by `(test d, d | cmp d, K); je/jne` (`0 <= K <= 2^31 - 1`) with `d` dead after. */
// local
function xaBeX64PpSldEqDeadP(d: bigint, xs0: unknown, ltM: unknown, noMvRetP: unknown, lvCtx: unknown): boolean {
  const xs = ((pairp(xs0) && (head(head(xs0)) === 0n)) ? tail(xs0) : xs0);
  if (((!pairp(xs)) || (!pairp(tail(xs))))) {
    return null;
  } else {
    const c1 = head(xs);
    const j1 = head(tail(xs));
    const rest = tail(tail(xs));
    const oc = head(c1);
    const oj = head(j1);
    return (
      ((oj === 5n) || (oj === 6n))
        ? (
          (al_equal(nth(1n, j1), "e") || al_equal(nth(1n, j1), "ne"))
            ? (
              (((oc === 28n) && (nth(1n, c1) === d) && (nth(2n, c1) === d)) ||
                ((oc === 10n) &&
                  (nth(1n, c1) === d) &&
                  numberp(nth(2n, c1)) &&
                  (!(f64p(nth(2n, c1)))) &&
                  (nth(2n, c1) >= 0n) &&
                  (nth(2n, c1) <= 2147483647n)))
                ? (() => {
                  const lbl = nth(2n, j1);
                  const tl = (ltM.get(nth(2n, j1)) ?? null);
                  return (
                    (!(tl === null))
                      ? (
                        al_truthy(xaBeX64PpR2FlagsDeadLtP(rest, ltM, 16n))
                          ? (
                            al_truthy(xaBeX64PpR2FlagsDeadLtP(tl, ltM, 16n))
                              ? (
                                al_truthy(xaBeX64PpSldDeadNonptrP(d, rest, ltM, noMvRetP, lvCtx))
                                  ? xaBeX64PpSldDeadLblP(d, lbl, ltM, noMvRetP, lvCtx, true)
                                  : null
                              )
                              : null
                          )
                          : null
                      )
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
}

/** O(1) check: `(120 d ...)` immediately followed by `[(0 L)] (145 32 d2 d)` with `d` dead after -> safe to demote to `op 42`. */
// local
function xaBeX64PpSldSextDeadP(d: bigint, xs0: unknown, ltM: unknown, noMvRetP: unknown, lvCtx: unknown): boolean {
  const xs = ((pairp(xs0) && (head(head(xs0)) === 0n)) ? tail(xs0) : xs0);
  return (
    pairp(xs)
      ? (() => {
        const nx = head(xs);
        return (
          (head(nx) === 145n)
            ? (
              (nth(1n, nx) === 32n)
                ? (
                  (nth(3n, nx) === d)
                    ? ((nth(2n, nx) === d) ? true : xaBeX64PpSldDeadNonptrP(d, tail(xs), ltM, noMvRetP, lvCtx))
                    : null
                )
                : null
            )
            : null
        );
      })()
      : null
  );
}

/**
 * Extract length-prefixed bijective function tag `<len>_<name>` from entry label `(0 name)`.
 * Because the leading decimal length uniquely delimits `<name>`, distinct functions never share prefixes.
 */
// local
function xaBeX64PpFnTag(ir: unknown): string {
  const s = ((pairp(ir) && (head(head(ir)) === 0n)) ? al_str(nth(1n, head(ir))) : "fn");
  return (al_str(al_len(s)) + "_" + s);
}

/** Allocate a fresh local label `(cat pfx sid)` unused in `lt-m` and `ref-m`, returning `(cons lbl next-sid)`. */
// local
function xaBeX64PpSldFreshLbl(pfx: string, sid: bigint, ltM: unknown, refM: unknown): unknown {
  const cand = (pfx + al_str(sid));
  if ((ltM.has(cand) || refM.has(cand))) {
    return xaBeX64PpSldFreshLbl(pfx, al_wrap((sid + 1n)), ltM, refM);
  } else {
    return cons(cand, al_wrap((sid + 1n)));
  }
}

/**
 * Rewrite pass for `xa-be-x64-pp-sink-ld32-cmp-ex`: sink pure indexed 32-bit loads past independent compares/branches
 * and apply exact-CFG `movsxd -> movl` demotion, prefixing any cold `(0 L_mid)` stubs with `fn-pfx`.
 */
// local
function xaBeX64PpSldRw(xs: unknown, ltM: unknown, refM: unknown, noMvRetP: unknown, lvCtx: unknown, stubOkP: boolean, fnPfx: string, sid: bigint, chg: boolean, acc: unknown, stubs: unknown): unknown {
  if ((xs === null)) {
    if ((!al_truthy(chg))) {
      return null;
    } else {
      return xaRevPrepend(acc, reverse(stubs));
    }
  } else {
    const i0 = head(xs);
    const r1 = tail(xs);
    const op0 = head(i0);
    if ((op0 === 6n)) {
      return xaBeX64PpSldRw(r1, ltM, refM, noMvRetP, lvCtx, stubOkP, fnPfx, sid, chg, cons([5n, nth(1n, i0), nth(2n, i0)], acc), stubs);
    } else if ((op0 === 8n)) {
      return xaBeX64PpSldRw(r1, ltM, refM, noMvRetP, lvCtx, stubOkP, fnPfx, sid, chg, cons([7n, nth(1n, i0)], acc), stubs);
    } else if ((!((op0 === 42n) || (op0 === 120n)))) {
      return xaBeX64PpSldRw(r1, ltM, refM, noMvRetP, lvCtx, stubOkP, fnPfx, sid, chg, cons(i0, acc), stubs);
    } else {
      const d = nth(1n, i0);
      const npP = al_bool(((61448n & al_wrap((1n << (d & 63n)))) === 0n));
      const midL = (
        (pairp(r1) && (head(head(r1)) === 0n) && al_truthy(xaBeX64PeepLocalLblP(nth(1n, head(r1)))))
          ? nth(1n, head(r1))
          : null
      );
      const rc = ((midL === null) ? r1 : tail(r1));
      if ((((midL === null) || al_truthy(stubOkP)) &&
        (!(d === 4n)) &&
        (!(d === 5n)) &&
        pairp(rc) &&
        pairp(tail(rc)) &&
        al_truthy((() => {
          const i1 = head(rc);
          const i2 = head(tail(rc));
          const o1 = head(i1);
          const o2 = head(i2);
          return (
            ((o2 === 5n) || (o2 === 6n))
              ? (
                ((((o1 === 22n) || (o1 === 28n)) && (!(nth(1n, i1) === d)) && (!(nth(2n, i1) === d))) ||
                  ((o1 === 10n) && (!(nth(1n, i1) === d))))
                  ? xaBeX64PpSldDeadLblP(d, nth(2n, i2), ltM, noMvRetP, lvCtx, npP)
                  : null
              )
              : null
          );
        })()))) {
        const r2 = tail(tail(rc));
        const i1 = head(rc);
        const i2 = head(tail(rc));
        const j2 = ((head(i2) === 6n) ? [5n, nth(1n, i2), nth(2n, i2)] : i2);
        const dem = (
          (op0 === 120n)
            ? al_or(
              xaBeX64PpSldEqDeadP(d, r2, ltM, noMvRetP, lvCtx),
              () => xaBeX64PpSldSextDeadP(d, r2, ltM, noMvRetP, lvCtx)
            )
            : null
        );
        const ld1 = (al_truthy(dem) ? cons(42n, tail(i0)) : i0);
        if ((midL === null)) {
          return xaBeX64PpSldRw(r2, ltM, refM, noMvRetP, lvCtx, stubOkP, fnPfx, sid, true, cons(ld1, cons(j2, cons(i1, acc))), stubs);
        } else {
          const fr = xaBeX64PpSldFreshLbl(fnPfx, sid, ltM, refM);
          const pl = head(fr);
          const sb = [[0n, midL], i1, j2, [7n, pl]];
          return xaBeX64PpSldRw(r2, ltM, refM, noMvRetP, lvCtx, stubOkP, fnPfx, tail(fr), true, cons([0n, pl], cons(ld1, cons(j2, cons(i1, acc)))), xaRevPrepend(sb, stubs));
        }
      } else if (((op0 === 120n) &&
        (!(d === 4n)) &&
        (!(d === 5n)) &&
        pairp(r1) &&
        (al_truthy(xaBeX64PpSldEqDeadP(d, r1, ltM, noMvRetP, lvCtx)) ||
          al_truthy(xaBeX64PpSldSextDeadP(d, r1, ltM, noMvRetP, lvCtx))))) {
        return xaBeX64PpSldRw(r1, ltM, refM, noMvRetP, lvCtx, stubOkP, fnPfx, sid, true, cons(cons(42n, tail(i0)), acc), stubs);
      } else {
        return xaBeX64PpSldRw(r1, ltM, refM, noMvRetP, lvCtx, stubOkP, fnPfx, sid, chg, cons(i0, acc), stubs);
      }
    }
  }
}

/**
 * True when the last instruction of `xs` cannot fall through into appended cold stubs: `7`/`8`/`21`/`60`,
 * or a strictly 0-arg noreturn runtime trap `(9 tgt)` optionally followed by trailing `(75)` (`pause`).
 */
// local
function xaBeX64PpSldLastNftP(xs: unknown, ok: boolean): boolean {
  if ((xs === null)) {
    return ok;
  } else {
    const ins = head(xs);
    const op = head(ins);
    const ok1 = (((op === 7n) || (op === 8n) || (op === 21n) || (op === 60n)) ? true : ((op === 9n) ? xaBeX64PpSldTrapCallP(nth(1n, ins)) : ((op === 75n) ? ok : null)));
    return xaBeX64PpSldLastNftP(tail(xs), ok1);
  }
}

/** Public entry for R25-4: sink pure indexed 32-bit loads past independent branches + exact-CFG `movsxd -> movl` demotion. */
export function xaBeX64PpSinkLd32CmpEx(ir: unknown, noMvRetP: unknown, lvCtx: unknown): unknown {
  if (((!al_truthy(xaBeX64PpSldHasCandP(ir))) || al_truthy(xaBeX64PpLocalCtlP(ir, null, null)))) {
    return cons(ir, lvCtx);
  } else {
    const ltM = xaBeX64PpDm120LblMap(ir, new Map());
    const refM = xaBeX64CollectRefLbls(ir, new Map());
    const ctx = xaBeX64PpSldLvCtx(ir, noMvRetP, lvCtx);
    const stubOkP = (
      al_truthy(xaBeX64PpSldLastNftP(ir, null))
        ? al_bool((!(al_truthy(xaBeX64PpCsfFrameSplitP(tail(ir), null)))))
        : null
    );
    const fnPfx = (".Lsld_" + xaBeX64PpFnTag(ir) + "_p_");
    const rw = xaBeX64PpSldRw(ir, ltM, refM, noMvRetP, ctx, stubOkP, fnPfx, 0n, null, null, null);
    return cons(((rw === null) ? ir : rw), ctx);
  }
}

/** Store-free, label-free opcodes permitted in the straight-line loop prefix between `(0 H)` and the forwarded load. */
// local
function xaBeX64LcNoStoreP(op: bigint): boolean {
  switch (op) {
    case 1n:
    case 2n:
    case 4n:
    case 5n:
    case 6n:
    case 10n:
    case 11n:
    case 12n:
    case 13n:
    case 14n:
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
    case 34n:
    case 35n:
    case 36n:
    case 37n:
    case 38n:
    case 40n:
    case 42n:
    case 44n:
    case 51n:
    case 56n:
    case 61n:
    case 62n:
    case 76n:
    case 120n:
    case 135n:
    case 140n:
    case 141n:
    case 143n:
    case 145n:
    case 148n:
    case 163n:
    case 187n:
    case 191n:
    case 245n:
    case 246n:
    case 247n:
    case 261n:
    case 263n:
    case 267n:
    {
      return true;
    }
    default:
    {
      return null;
    }
  }
}

/** Return `(cons read-write-mask def-mask)` for known x86-64 MIR instruction `ins`, or `nil` on unknown/complex ops. */
export function xaBeX64LcRwDef(ins: unknown): unknown {
  const op = head(ins);
  switch (op) {
    case 0n:
    case 5n:
    case 6n:
    case 7n:
    case 8n:
    case 51n:
    case 75n:
    case 191n:
    case 267n:
    {
      return cons(0n, 0n);
    }
    case 1n:
    case 2n:
    case 14n:
    case 38n:
    case 56n:
    case 77n:
    case 135n:
    case 143n:
    case 245n:
    case 261n:
    {
      const d = al_wrap((1n << (nth(1n, ins) & 63n)));
      return cons((d | al_wrap((1n << (nth(2n, ins) & 63n)))), d);
    }
    case 4n:
    case 15n:
    case 16n:
    {
      const d = al_wrap((1n << (nth(1n, ins) & 63n)));
      return cons(d, d);
    }
    case 10n:
    case 13n:
    {
      return cons(al_wrap((1n << (nth(1n, ins) & 63n))), 0n);
    }
    case 11n:
    case 12n:
    case 31n:
    case 32n:
    case 33n:
    case 34n:
    case 35n:
    case 36n:
    case 61n:
    case 62n:
    case 141n:
    case 266n:
    {
      const d = al_wrap((1n << (nth(1n, ins) & 63n)));
      return cons(d, d);
    }
    case 22n:
    case 28n:
    case 263n:
    {
      return cons((al_wrap((1n << (nth(1n, ins) & 63n))) | al_wrap((1n << (nth(2n, ins) & 63n)))), 0n);
    }
    case 23n:
    case 24n:
    case 25n:
    case 26n:
    case 27n:
    case 37n:
    case 163n:
    {
      const d = al_wrap((1n << (nth(1n, ins) & 63n)));
      return cons((d | al_wrap((1n << (nth(2n, ins) & 63n)))), d);
    }
    case 40n:
    case 42n:
    case 44n:
    case 120n:
    case 148n:
    case 187n:
    case 246n:
    case 247n:
    {
      const d = al_wrap((1n << (nth(1n, ins) & 63n)));
      return cons((d | (al_wrap((1n << (nth(2n, ins) & 63n))) | al_wrap((1n << (nth(3n, ins) & 63n))))), d);
    }
    case 41n:
    case 43n:
    case 45n:
    case 188n:
    case 248n:
    {
      return cons(
        (al_wrap((1n << (nth(1n, ins) & 63n))) | (al_wrap((1n << (nth(2n, ins) & 63n))) | al_wrap((1n << (nth(3n, ins) & 63n))))),
        0n
      );
    }
    case 3n:
    case 39n:
    case 136n:
    case 144n:
    {
      return cons((al_wrap((1n << (nth(1n, ins) & 63n))) | al_wrap((1n << (nth(3n, ins) & 63n)))), 0n);
    }
    case 52n:
    {
      return cons(5n, 4n);
    }
    case 63n:
    case 64n:
    case 65n:
    case 66n:
    case 238n:
    {
      return cons((5n | al_wrap((1n << (nth(1n, ins) & 63n)))), 5n);
    }
    case 19n:
    {
      const d = al_wrap((1n << (nth(1n, ins) & 63n)));
      return cons((d | 16n), (d | 16n));
    }
    case 21n:
    {
      return cons(0n, 0n);
    }
    case 76n:
    case 145n:
    {
      const d = al_wrap((1n << (nth(2n, ins) & 63n)));
      return cons((d | al_wrap((1n << (nth(3n, ins) & 63n)))), d);
    }
    case 140n:
    {
      const d = al_wrap((1n << (nth(2n, ins) & 63n)));
      return cons(d, d);
    }
    default:
    {
      return null;
    }
  }
}

/** Peel optional single leading local label `(0 L)` from `xs` -> `(cons opt-lbl rest)`. */
// local
function xaBeX64LcPeelLbl(xs: unknown): unknown {
  if ((pairp(xs) && (head(head(xs)) === 0n) && al_truthy(xaBeX64PeepLocalLblP(nth(1n, head(xs)))))) {
    return cons(nth(1n, head(xs)), tail(xs));
  } else {
    return cons(null, xs);
  }
}

/** Match `(22 ri lim) (5|6 "ae" Lt) [(0 L1)] [(34 ri K)] (42|120 rv A ri [disp])` -> `(list lop rv A ri lim shk disp Lt L1 rest)` or nil. */
// local
function xaBeX64LcMatchLd(xs: unknown): unknown {
  if (((xs === null) || (tail(xs) === null) || (tail(tail(xs)) === null))) {
    return null;
  } else {
    const i0 = head(xs);
    const i1 = head(tail(xs));
    const p2 = xaBeX64LcPeelLbl(tail(tail(xs)));
    const l1 = head(p2);
    const r2 = tail(p2);
    const okC = (
      pairp(r2) &&
      (
        al_bool((head(i0) === 22n)) &&
        ((al_bool((head(i1) === 5n)) || al_bool((head(i1) === 6n))) && al_equal(nth(1n, i1), "ae"))
      )
    );
    if ((!al_truthy(okC))) {
      return null;
    } else {
      const ri = nth(1n, i0);
      const lim = nth(2n, i0);
      const lt = nth(2n, i1);
      const i2 = head(r2);
      const hasS = (
        al_bool((head(i2) === 34n)) &&
        (
          al_bool((nth(1n, i2) === ri)) &&
          (
            numberp(nth(2n, i2)) &&
            (al_bool((nth(2n, i2) >= 1n)) && (al_bool((nth(2n, i2) <= 4n)) && pairp(tail(r2))))
          )
        )
      );
      const shk = (al_truthy(hasS) ? nth(2n, i2) : 0n);
      const ld = (al_truthy(hasS) ? head(tail(r2)) : i2);
      const rest = (al_truthy(hasS) ? tail(tail(r2)) : tail(r2));
      const lop = head(ld);
      if ((((lop === 42n) || (lop === 120n)) &&
        (nth(3n, ld) === ri) &&
        al_truthy((() => {
          const rv = nth(1n, ld);
          const a = nth(2n, ld);
          return (
            al_bool((!(rv === 4n))) &&
            (
              al_bool((!(rv === 5n))) &&
              (
                al_bool((!(ri === 4n))) &&
                (
                  al_bool((!(ri === 5n))) &&
                  (
                    al_bool((!(a === 4n))) &&
                    (
                      al_bool((!(a === 5n))) &&
                      (
                        al_bool((!(lim === 4n))) &&
                        (
                          al_bool((!(lim === 5n))) &&
                          (
                            al_bool((!(rv === ri))) &&
                            (
                              al_bool((!(rv === a))) &&
                              (al_bool((!(rv === lim))) && (al_bool((!(ri === a))) && al_bool((!(ri === lim)))))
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
        })()))) {
        return [lop, nth(1n, ld), nth(2n, ld), ri, lim, shk, xaIdxDisp(ld), lt, l1, rest];
      } else {
        return null;
      }
    }
  }
}

/**
 * Match `[(0 Lgot)] (22 rw lim) (5|6 "ae" Lt2) [(0 L2)] [(34 rw K)] (43 A rw rv [disp]) (11 iv 1) (22 iv end) (5|6 cc H)`.
 * When `(0 L2)` is present and referenced in `ref-m`, requires `after-be` to start with a local `(7|8 ex-l)` so the
 * cold `(0 L2)` stub can invalidate `k1`, store `rv` without poisoning the cache, and execute the loop back-edge safely.
 */
// local
function xaBeX64LcMatchSt(xs0: unknown, a: unknown, lim: unknown, rv: unknown, shk: bigint, disp: bigint, hdr: unknown, refM: unknown): unknown {
  const p0 = xaBeX64LcPeelLbl(xs0);
  const lgot = head(p0);
  const xs = tail(p0);
  if (((xs === null) || (tail(xs) === null) || (tail(tail(xs)) === null))) {
    return null;
  } else {
    const i0 = head(xs);
    const i1 = head(tail(xs));
    const p2 = xaBeX64LcPeelLbl(tail(tail(xs)));
    const l20 = head(p2);
    const r2 = tail(p2);
    const l2 = (((!(l20 === null)) && refM.has(l20)) ? l20 : null);
    if ((!(pairp(r2) &&
      (head(i0) === 22n) &&
      (nth(2n, i0) === lim) &&
      ((head(i1) === 5n) || (head(i1) === 6n)) &&
      al_equal(nth(1n, i1), "ae")))) {
      return null;
    } else {
      const rw = nth(1n, i0);
      const lt2 = nth(2n, i1);
      const hasS = al_bool((shk > 0n));
      const shOk = (
        al_bool((!al_truthy(hasS))) ||
        (pairp(r2) && (pairp(tail(r2)) && al_equal(head(r2), [34n, rw, shk])))
      );
      const st = ((al_truthy(shOk) && pairp(r2)) ? (al_truthy(hasS) ? head(tail(r2)) : head(r2)) : null);
      const r3 = ((al_truthy(shOk) && pairp(r2)) ? (al_truthy(hasS) ? tail(tail(r2)) : tail(r2)) : null);
      if ((!(al_truthy(shOk) &&
        pairp(st) &&
        (head(st) === 43n) &&
        (nth(1n, st) === a) &&
        (nth(2n, st) === rw) &&
        (nth(3n, st) === rv) &&
        al_equal(xaIdxDisp(st), disp) &&
        (!(rw === 4n)) &&
        (!(rw === 5n)) &&
        (!(rw === a)) &&
        (!(rw === lim)) &&
        (!(rw === rv)) &&
        pairp(r3) &&
        pairp(tail(r3)) &&
        pairp(tail(tail(r3)))))) {
        return null;
      } else {
        const b0 = head(r3);
        const b1 = head(tail(r3));
        const b2 = nth(2n, r3);
        const r4 = tail(tail(tail(r3)));
        const exOk = (
          (l2 === null)
            ? true
            : (
              pairp(r4)
                ? (
                  ((head(head(r4)) === 7n) || (head(head(r4)) === 8n))
                    ? xaBeX64PeepLocalLblP(nth(1n, head(r4)))
                    : null
                )
                : null
            )
        );
        if ((al_truthy(exOk) &&
          (head(b0) === 11n) &&
          (head(b1) === 22n) &&
          ((head(b2) === 5n) || (head(b2) === 6n)) &&
          al_equal(nth(2n, b2), hdr) &&
          (!(nth(1n, b0) === a)) &&
          (!(nth(1n, b0) === lim)))) {
          return [rw, lt2, [b0, b1, b2], r4, lgot, l2];
        } else {
          return null;
        }
      }
    }
  }
}

/**
 * Walk straight-line store-free prefix from `(0 hdr)` looking for `match-ld` + `match-st`.
 * Interior labels `(0 L)` are admitted strictly when `L` is local and unreferenced in `ref-m` (fallthrough-only).
 */
// local
function xaBeX64LcScanPath(xs: unknown, hdr: unknown, fuel: bigint, refM: unknown, revPfx: unknown, prw: bigint, pfxExits: unknown): unknown {
  if (((xs === null) || (fuel <= 0n))) {
    return null;
  } else {
    const lm = xaBeX64LcMatchLd(xs);
    const sm = (
      (lm === null)
        ? null
        : xaBeX64LcMatchSt(nth(9n, lm), nth(2n, lm), nth(4n, lm), nth(1n, lm), nth(5n, lm), nth(6n, lm), hdr, refM)
    );
    if ((!(sm === null))) {
      const rw1 = (prw | (al_wrap((1n << (nth(1n, lm) & 63n))) | (al_wrap((1n << (nth(2n, lm) & 63n))) | (al_wrap((1n << (nth(3n, lm) & 63n))) | (al_wrap((1n << (nth(4n, lm) & 63n))) | al_wrap((1n << (nth(0n, sm) & 63n))))))));
      const b0 = nth(0n, nth(2n, sm));
      const b1 = nth(1n, nth(2n, sm));
      const rw2 = (rw1 | (al_wrap((1n << (nth(1n, b0) & 63n))) | (al_wrap((1n << (nth(1n, b1) & 63n))) | al_wrap((1n << (nth(2n, b1) & 63n))))));
      return [revPfx, lm, sm, rw2, cons(nth(7n, lm), cons(nth(1n, sm), pfxExits)), pfxExits];
    } else {
      const ins = head(xs);
      const op = head(ins);
      const rwd = xaBeX64LcRwDef(ins);
      if ((op === 0n)) {
        if ((al_truthy(xaBeX64PeepLocalLblP(nth(1n, ins))) && (!(refM.has(nth(1n, ins)))))) {
          return xaBeX64LcScanPath(tail(xs), hdr, al_wrap((fuel - 1n)), refM, cons(ins, revPfx), prw, pfxExits);
        } else {
          return null;
        }
      } else if (((!al_truthy(xaBeX64LcNoStoreP(op))) || (rwd === null))) {
        return null;
      } else {
        const ex1 = (((op === 5n) || (op === 6n)) ? cons(nth(2n, ins), pfxExits) : pfxExits);
        return xaBeX64LcScanPath(tail(xs), hdr, al_wrap((fuel - 1n)), refM, cons(ins, revPfx), (prw | head(rwd)), ex1);
      }
    }
  }
}

/** True when straight-line block starting at `xs` ends in `(21)` (`ret`) with no branches/calls (an exit epilogue). */
// local
function xaBeX64LcEpilogueP(xs: unknown, k: bigint): boolean {
  if (((xs === null) || (k <= 0n))) {
    return null;
  } else {
    const op = head(head(xs));
    if ((op === 21n)) {
      return true;
    } else if (((op === 5n) ||
      (op === 6n) ||
      (op === 7n) ||
      (op === 8n) ||
      (op === 9n) ||
      (op === 59n) ||
      (op === 60n))) {
      return null;
    } else {
      return xaBeX64LcEpilogueP(tail(xs), al_wrap((k - 1n)));
    }
  }
}

/** True when `xs` starts with a strictly 0-arg noreturn runtime trap call, which can never reach `hdr`. */
// local
function xaBeX64LcTrapBlkP(xs: unknown): boolean {
  return (pairp(xs) ? ((head(head(xs)) === 9n) ? xaBeX64PpSldTrapCallP(nth(1n, head(xs))) : null) : null);
}

/**
 * Scan one straight-line block starting at `xs` until terminator (`7`/`8`/`21`/fallthrough `(0 L)`), pushing every
 * reachable local target (including fallthrough `(0 L)`) onto `wl`. Returns `'bad` on any call/indirect-jmp or write to `a`/`lim`.
 */
// local
function xaBeX64LcScanBlk(xs: unknown, a: bigint, lim: bigint, wl: unknown): unknown {
  if ((xs === null)) {
    return wl;
  } else if (al_truthy(xaBeX64LcTrapBlkP(xs))) {
    return wl;
  } else if (al_truthy(xaBeX64LcEpilogueP(xs, 24n))) {
    return wl;
  } else {
    const ins = head(xs);
    const op = head(ins);
    const rwd = xaBeX64LcRwDef(ins);
    if ((op === 0n)) {
      if (al_truthy(xaBeX64PeepLocalLblP(nth(1n, ins)))) {
        return cons(nth(1n, ins), wl);
      } else {
        return sym("bad");
      }
    } else if (((op === 9n) ||
      (op === 59n) ||
      (op === 60n) ||
      (op === 15n) ||
      (op === 16n) ||
      (op === 17n) ||
      (op === 47n) ||
      (op === 180n) ||
      (rwd === null))) {
      return sym("bad");
    } else if ((!((tail(rwd) & (al_wrap((1n << (a & 63n))) | al_wrap((1n << (lim & 63n))))) === 0n))) {
      return sym("bad");
    } else if (((op === 7n) || (op === 8n))) {
      if (al_truthy(xaBeX64PeepLocalLblP(nth(1n, ins)))) {
        return cons(nth(1n, ins), wl);
      } else {
        return sym("bad");
      }
    } else if (((op === 5n) || (op === 6n))) {
      if (al_truthy(xaBeX64PeepLocalLblP(nth(2n, ins)))) {
        return xaBeX64LcScanBlk(tail(xs), a, lim, cons(nth(2n, ins), wl));
      } else {
        return sym("bad");
      }
    } else {
      return xaBeX64LcScanBlk(tail(xs), a, lim, wl);
    }
  }
}

/**
 * BFS over all blocks reachable from `hdr` (excluding `ret` epilogues and 0-arg noreturn traps):
 * verifies zero calls/indirect jumps and neither `a` nor `lim` is ever written on any path reachable from `hdr`.
 */
// local
function xaBeX64LcReachOkP(wl: unknown, seen: unknown, a: bigint, lim: bigint, ltM: unknown, fuel: bigint): boolean {
  if ((wl === null)) {
    return true;
  } else if ((fuel <= 0n)) {
    return null;
  } else if (seen.has(head(wl))) {
    return xaBeX64LcReachOkP(tail(wl), seen, a, lim, ltM, fuel);
  } else {
    const lbl = head(wl);
    const tl = (ltM.get(lbl) ?? null);
    if ((tl === null)) {
      return null;
    } else {
      const wl1 = xaBeX64LcScanBlk(tl, a, lim, tail(wl));
      if (al_eq(wl1, sym("bad"))) {
        return null;
      } else {
        return xaBeX64LcReachOkP(wl1, mapPut(seen, lbl, true), a, lim, ltM, al_wrap((fuel - 1n)));
      }
    }
  }
}

/** True when register `r` is dead at every exit label in `exits`. */
// local
function xaBeX64LcDeadExitsP(r: bigint, exits: unknown, ltM: unknown, noMvRetP: unknown, lvCtx: unknown): boolean {
  if ((exits === null)) {
    return true;
  } else {
    const tl = (ltM.get(head(exits)) ?? null);
    return (
      (!(tl === null))
        ? (
          al_truthy(xaBeX64PpSldDeadP(r, tl, ltM, noMvRetP, lvCtx))
            ? xaBeX64LcDeadExitsP(r, tail(exits), ltM, noMvRetP, lvCtx)
            : null
        )
        : null
    );
  }
}

/** Pick the first register in `cands` not in `forb`, dead at `hdr-tail`, `after-be`, and every exit in `exits`. */
// local
function xaBeX64LcPickReg(cands: unknown, forb: bigint, hdrTail: unknown, afterBe: unknown, exits: unknown, ltM: unknown, noMvRetP: unknown, lvCtx: unknown): bigint {
  if ((cands === null)) {
    return -1n;
  } else {
    const r = head(cands);
    if ((((forb & al_wrap((1n << (r & 63n)))) === 0n) &&
      (!(r === nth(3n, lvCtx))) &&
      al_truthy(xaBeX64PpSldDeadP(r, hdrTail, ltM, noMvRetP, lvCtx)) &&
      al_truthy(xaBeX64PpSldDeadP(r, afterBe, ltM, noMvRetP, lvCtx)) &&
      al_truthy(xaBeX64LcDeadExitsP(r, exits, ltM, noMvRetP, lvCtx)))) {
      return r;
    } else {
      return xaBeX64LcPickReg(tail(cands), forb, hdrTail, afterBe, exits, ltM, noMvRetP, lvCtx);
    }
  }
}

/** Collect callee-saved GPRs (`rbx`, `r12..r15`) saved in the function prologue before the first branch/call. */
// local
function xaBeX64LcProSaved(xs: unknown, k: bigint, acc: unknown): unknown {
  if (((xs === null) || (k <= 0n))) {
    return acc;
  } else {
    const ins = head(xs);
    const op = head(ins);
    if (((op === 3n) &&
      (nth(1n, ins) === 5n) &&
      al_truthy((() => {
        const r = nth(3n, ins);
        return (al_bool((r === 3n)) || (al_bool((r >= 12n)) && al_bool((r <= 15n))));
      })()))) {
      return xaBeX64LcProSaved(tail(xs), al_wrap((k - 1n)), cons(nth(3n, ins), acc));
    } else if (((op === 5n) && al_equal(nth(2n, ins), "rt_sb_stack_err"))) {
      return xaBeX64LcProSaved(tail(xs), al_wrap((k - 1n)), acc);
    } else if (((op === 5n) || (op === 6n) || (op === 7n) || (op === 8n) || (op === 9n) || (op === 21n))) {
      return acc;
    } else {
      return xaBeX64LcProSaved(tail(xs), al_wrap((k - 1n)), acc);
    }
  }
}

/**
 * True when `ri` is provably a 32-bit sign/zero-extended value (`op 42`/`120`/`135`/`261`/`145 32`) in `rev-pfx`,
 * guaranteeing `ri` can never equal the 64-bit sentinel `2^62 = 4611686018427387904`.
 */
// local
function xaBeX64LcRi32P(ri: bigint, revPfx: unknown): boolean {
  if ((revPfx === null)) {
    return null;
  } else {
    const ins = head(revPfx);
    const op = head(ins);
    const rwd = xaBeX64LcRwDef(ins);
    if ((rwd === null)) {
      return null;
    } else if (((tail(rwd) & al_wrap((1n << (ri & 63n)))) === 0n)) {
      return xaBeX64LcRi32P(ri, tail(revPfx));
    } else if (((op === 42n) || (op === 120n) || (op === 135n) || (op === 261n))) {
      return true;
    } else if (((op === 145n) && (nth(1n, ins) === 32n))) {
      return true;
    } else {
      return null;
    }
  }
}

/**
 * Find the first back-edge loop header matching `lc-scan-path` with loop-invariant `a`/`lim`, proven 32-bit `ri`,
 * and two dead cache registers `(k1, k2)`.
 */
// local
function xaBeX64LcFind(xs: unknown, bm: unknown, cands: unknown, ltM: unknown, refM: unknown, noMvRetP: unknown, lvCtx: unknown): unknown {
  if ((xs === null)) {
    return null;
  } else {
    const ins = head(xs);
    const r1 = tail(xs);
    if ((!((head(ins) === 0n) && bm.has(nth(1n, ins))))) {
      return xaBeX64LcFind(r1, bm, cands, ltM, refM, noMvRetP, lvCtx);
    } else {
      const hdr = nth(1n, ins);
      const hit = xaBeX64LcScanPath(r1, hdr, 24n, refM, null, 0n, null);
      if ((hit === null)) {
        return xaBeX64LcFind(r1, bm, cands, ltM, refM, noMvRetP, lvCtx);
      } else {
        const revPfx = nth(0n, hit);
        const lm = nth(1n, hit);
        const sm = nth(2n, hit);
        const rwm = nth(3n, hit);
        const exits = nth(4n, hit);
        const pfxExits = nth(5n, hit);
        const a = nth(2n, lm);
        const ri = nth(3n, lm);
        const lim = nth(4n, lm);
        const afterLd = nth(9n, lm);
        const afterBe = nth(3n, sm);
        const okRi = (
          al_truthy(xaBeX64LcRi32P(ri, revPfx))
            ? xaBeX64PpSldDeadP(ri, afterLd, ltM, noMvRetP, lvCtx)
            : null
        );
        const okInv = (al_truthy(okRi) ? xaBeX64LcReachOkP([hdr], new Map(), a, lim, ltM, 512n) : null);
        const k1 = (
          al_truthy(okInv)
            ? xaBeX64LcPickReg(cands, rwm, r1, afterBe, exits, ltM, noMvRetP, lvCtx)
            : -1n
        );
        const k2 = (
          (k1 >= 0n)
            ? xaBeX64LcPickReg(cands, (rwm | al_wrap((1n << (k1 & 63n)))), r1, afterBe, exits, ltM, noMvRetP, lvCtx)
            : -1n
        );
        if ((k2 >= 0n)) {
          return [hdr, k1, k2, lm, sm, reverse(revPfx), r1, pfxExits];
        } else {
          return xaBeX64LcFind(r1, bm, cands, ltM, refM, noMvRetP, lvCtx);
        }
      }
    }
  }
}

/** True when `pfx` tail neither reads nor writes any register in `mask` (`iv`/`lim2`), and every branch target has dead RFLAGS. */
// local
function xaBeX64LcU2PfxOkP(xs: unknown, mask: bigint, ltM: unknown): boolean {
  if ((xs === null)) {
    return true;
  } else {
    const ins = head(xs);
    const op = head(ins);
    const rwd = xaBeX64LcRwDef(ins);
    return (
      (!(rwd === null))
        ? (
          ((head(rwd) & mask) === 0n)
            ? (
              al_truthy((
                (!((op === 5n) || (op === 6n)))
                  ? true
                  : (() => {
                    const tl = (ltM.get(nth(2n, ins)) ?? null);
                    return ((!(tl === null)) ? xaBeX64PpR2FlagsDeadLtP(tl, ltM, 16n) : null);
                  })()
              ))
                ? xaBeX64LcU2PfxOkP(tail(xs), mask, ltM)
                : null
            )
            : null
        )
        : null
    );
  }
}

/**
 * Rewrite `pfx` for unrolled lane `step` (`0..k-1`): strip unreferenced fallthrough labels `(0 L)` so zero duplicate
 * labels are emitted across lanes, bump first load's disp by `4 * step`, and redirect every `(5|6 cc L)` to a cold bridge.
 */
// local
function xaBeX64LcU2RwPfx(xs: unknown, first: boolean, iv: bigint, lim2: bigint, step: bigint, rAdj: bigint, tag: unknown, bi: bigint, acc: unknown, stubs: unknown): unknown {
  if ((xs === null)) {
    return [reverse(acc), stubs];
  } else {
    const ins = head(xs);
    const op = head(ins);
    if ((op === 0n)) {
      return xaBeX64LcU2RwPfx(tail(xs), first, iv, lim2, step, rAdj, tag, bi, acc, stubs);
    } else if ((al_truthy(first) && (step > 0n))) {
      const d1 = al_wrap((xaIdxDisp(ins) + al_wrap((4n * step))));
      const i1 = [op, nth(1n, ins), nth(2n, ins), nth(3n, ins), d1];
      return xaBeX64LcU2RwPfx(tail(xs), null, iv, lim2, step, rAdj, tag, bi, cons(i1, acc), stubs);
    } else if (((op === 5n) || (op === 6n))) {
      const bl = (tag + al_str(bi));
      const br = (
        (step > 0n)
          ? [[0n, bl], [11n, lim2, rAdj], [11n, iv, step], [7n, nth(2n, ins)]]
          : [[0n, bl], [11n, lim2, rAdj], [7n, nth(2n, ins)]]
      );
      return xaBeX64LcU2RwPfx(tail(xs), null, iv, lim2, step, rAdj, tag, al_wrap((bi + 1n)), cons([5n, nth(1n, ins), bl], acc), xaRevPrepend(br, stubs));
    } else {
      return xaBeX64LcU2RwPfx(tail(xs), null, iv, lim2, step, rAdj, tag, bi, cons(ins, acc), stubs);
    }
  }
}

/** Build lanes `step .. n-1` of the `n`-way unrolled zero-copy fast loop using module-unique prefix `lp`. */
// local
function xaBeX64LcU4Lanes(step: bigint, n: bigint, pfx: unknown, iv: bigint, lim2: bigint, k1: bigint, k2: bigint, lm: unknown, sm: unknown, ldIns: unknown, stIns: unknown, shRi: unknown, shRw: unknown, lp: string, bacc: unknown, stubs: unknown): unknown {
  if ((step >= n)) {
    return [bacc, stubs];
  } else {
    const rAdj = al_wrap((n - 1n));
    const ss = al_str(step);
    const rv = nth(1n, lm);
    const ri = nth(3n, lm);
    const lim = nth(4n, lm);
    const lt1 = nth(7n, lm);
    const rw = nth(0n, sm);
    const lt2 = nth(1n, sm);
    const ml = (lp + "um" + ss);
    const gl = (lp + "ug" + ss);
    const mtl = (lp + "umt" + ss);
    const tl = (lp + "ut" + ss);
    const rp = xaBeX64LcU2RwPfx(pfx, true, iv, lim2, step, rAdj, (lp + "ub" + ss + "_"), 0n, null, stubs);
    const rIv = ((step > 0n) ? [[11n, iv, step]] : null);
    const ms = xaAppendFast(
      [[0n, ml], [22n, ri, lim], [5n, "ae", mtl]],
      xaAppendFast(
        shRi,
        xaAppendFast(
          [ldIns, [7n, gl], [0n, mtl], [11n, lim2, rAdj]],
          xaAppendFast(
            rIv,
            xaAppendFast(
              [[7n, lt1], [0n, tl], [56n, rv, k2], [11n, lim2, rAdj]],
              xaAppendFast(rIv, [[7n, lt2]])
            )
          )
        )
      )
    );
    const bdy = xaAppendFast(
      nth(0n, rp),
      xaAppendFast(
        [[22n, ri, k1], [5n, "ne", ml], [0n, gl], [22n, rw, lim], [5n, "ae", tl], [1n, k1, rw]],
        xaAppendFast(shRw, [stIns])
      )
    );
    return xaBeX64LcU4Lanes(al_wrap((step + 1n)), n, pfx, iv, lim2, k1, k2, lm, sm, ldIns, stIns, shRi, shRw, lp, xaRevPrepend(bdy, bacc), xaRevPrepend(ms, nth(1n, rp)));
  }
}

/**
 * Build 4x unrolled zero-copy fast loop `<lp>u2` (entered from scalar `hot-seq` after `(11 iv 1) (22 iv lim2) (5 "l" <lp>u2_ent)`
 * so `k1`/`k2` are already warm; checks `(11 lim2 -3) (5 "o" <lp>u2_fin)` for zero signed underflow on all 2^64 `lim2`).
 */
// local
function xaBeX64LcU2Build(pfx: unknown, hdr: unknown, k1: bigint, k2: bigint, lm: unknown, sm: unknown, lp: string, ltM: unknown, noMvRetP: unknown, lvCtx: unknown, stubs: unknown): unknown {
  const lop = nth(0n, lm);
  const rv = nth(1n, lm);
  const a = nth(2n, lm);
  const ri = nth(3n, lm);
  const lim = nth(4n, lm);
  const shk = nth(5n, lm);
  const disp = nth(6n, lm);
  const lt1 = nth(7n, lm);
  const rw = nth(0n, sm);
  const lt2 = nth(1n, sm);
  const bt0 = nth(2n, sm);
  const afterBe = nth(3n, sm);
  const lgot0 = nth(4n, sm);
  const b0 = nth(0n, bt0);
  const b1 = nth(1n, bt0);
  const b2 = nth(2n, bt0);
  const iv = nth(1n, b0);
  const lim2 = nth(2n, b1);
  const exL = (
    (pairp(afterBe) && ((head(head(afterBe)) === 7n) || (head(head(afterBe)) === 8n)))
      ? nth(1n, head(afterBe))
      : null
  );
  const p0 = (pairp(pfx) ? head(pfx) : null);
  const p0Op = ((p0 === null) ? -1n : head(p0));
  const p0D = (((p0Op === 42n) || (p0Op === 120n)) ? xaIdxDisp(p0) : 2147483647n);
  const forb = (al_wrap((1n << (a & 63n))) | (al_wrap((1n << (lim & 63n))) | (al_wrap((1n << (ri & 63n))) | (al_wrap((1n << (rw & 63n))) | (al_wrap((1n << (rv & 63n))) | (al_wrap((1n << (k1 & 63n))) | al_wrap((1n << (k2 & 63n)))))))));
  const mIl = (al_wrap((1n << (iv & 63n))) | al_wrap((1n << (lim2 & 63n))));
  if ((!((lop === 42n) &&
    (lgot0 === null) &&
    (!(exL === null)) &&
    al_truthy(xaBeX64PeepLocalLblP(exL)) &&
    (nth(2n, b0) === 1n) &&
    (nth(1n, b1) === iv) &&
    (!(iv === lim2)) &&
    al_equal(nth(1n, b2), "l") &&
    (!(iv === 4n)) &&
    (!(iv === 5n)) &&
    (!(lim2 === 4n)) &&
    (!(lim2 === 5n)) &&
    ((forb & mIl) === 0n) &&
    al_truthy(xaBeX64PpSldDeadP(rv, afterBe, ltM, noMvRetP, lvCtx)) &&
    ((p0Op === 42n) || (p0Op === 120n)) &&
    (nth(3n, p0) === iv) &&
    (!(nth(1n, p0) === iv)) &&
    (!(nth(2n, p0) === iv)) &&
    (!(nth(1n, p0) === lim2)) &&
    (!(nth(2n, p0) === lim2)) &&
    numberp(p0D) &&
    (p0D <= 2147483635n) &&
    al_truthy(xaBeX64LcU2PfxOkP(tail(pfx), mIl, ltM)) &&
    al_truthy(xaBeX64PpR2FlagsDeadLtP((ltM.get(lt1) ?? null), ltM, 16n)) &&
    al_truthy(xaBeX64PpR2FlagsDeadLtP((ltM.get(lt2) ?? null), ltM, 16n))))) {
    return null;
  } else {
    const ldIns = ((disp === 0n) ? [42n, k2, a, ri] : [42n, k2, a, ri, disp]);
    const stIns = ((disp === 0n) ? [43n, a, rw, k2] : [43n, a, rw, k2, disp]);
    const shRi = ((shk > 0n) ? [[34n, ri, shk]] : null);
    const shRw = ((shk > 0n) ? [[34n, rw, shk]] : null);
    const u2Ent = (lp + "u2_ent");
    const u2Lbl = (lp + "u2");
    const u2Fin = (lp + "u2_fin");
    const ls = xaBeX64LcU4Lanes(0n, 4n, pfx, iv, lim2, k1, k2, lm, sm, ldIns, stIns, shRi, shRw, lp, null, stubs);
    const pre = [
      [0n, u2Ent],
      [11n, lim2, -3n],
      [5n, "o", u2Fin],
      [22n, iv, lim2],
      [5n, "ge", u2Fin],
      [267n],
      [0n, u2Lbl]
    ];
    const post = [
      [11n, iv, 4n],
      [22n, iv, lim2],
      [5n, "l", u2Lbl],
      [0n, u2Fin],
      [11n, lim2, 3n],
      [22n, iv, lim2],
      [5n, "ge", exL],
      [7n, hdr]
    ];
    const seq = xaAppendFast(pre, xaAppendFast(reverse(nth(0n, ls)), post));
    return xaRevPrepend(seq, nth(1n, ls));
  }
}

/**
 * Collect `pfx` side-exit targets occurring BEFORE `pfx` unconditionally writes `rv` (any exit after `pfx`
 * overwrites `rv` observes `pfx`'s fresh value, never the previous iteration's loaded `A[ri]`).
 */
// local
function xaBeX64LcZcPfxExits(xs: unknown, rv: bigint, acc: unknown): unknown {
  if ((xs === null)) {
    return acc;
  } else {
    const ins = head(xs);
    const op = head(ins);
    const rwd = xaBeX64LcRwDef(ins);
    if (((op === 5n) || (op === 6n))) {
      return xaBeX64LcZcPfxExits(tail(xs), rv, cons(nth(2n, ins), acc));
    } else if (((!(rwd === null)) && (!((tail(rwd) & al_wrap((1n << (rv & 63n)))) === 0n)))) {
      return acc;
    } else {
      return xaBeX64LcZcPfxExits(tail(xs), rv, acc);
    }
  }
}

/**
 * True when zero-copy `k2` mode is sound: `rv` is dead at `hdr-tail`, `after-be`, `lt1`, and every `pfx` side-exit
 * reached before `pfx` overwrites `rv`, and `rv` is neither the loop counter `iv` nor the loop bound `lim2`.
 */
// local
function xaBeX64LcZcOkP(rv: bigint, pfx: unknown, hdrTail: unknown, afterBe: unknown, lt1: unknown, bt0: unknown, ltM: unknown, noMvRetP: unknown, lvCtx: unknown): boolean {
  const b0 = nth(0n, bt0);
  const b1 = nth(1n, bt0);
  const ex = cons(lt1, xaBeX64LcZcPfxExits(pfx, rv, null));
  return (
    (!(rv === nth(1n, b0)))
      ? (
        (!(rv === nth(1n, b1)))
          ? (
            (!(rv === nth(2n, b1)))
              ? (
                al_truthy(xaBeX64PpSldDeadP(rv, hdrTail, ltM, noMvRetP, lvCtx))
                  ? (
                    al_truthy(xaBeX64PpSldDeadP(rv, afterBe, ltM, noMvRetP, lvCtx))
                      ? xaBeX64LcDeadExitsP(rv, ex, ltM, noMvRetP, lvCtx)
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
 * Emit rewritten scalar forwarding body (and optional 4x unrolled fast loop) for `xa-be-x64-pp-lc-stlf`.
 * Any referenced `(0 L2)` is routed to a cold stub that resets `k1 = sentinel` and stores `rv` directly (never poisoning `k1`/`k2`).
 */
// local
function xaBeX64LcRwBody(xs: unknown, hdr: unknown, k1: bigint, k2: bigint, lm: unknown, sm: unknown, pfx: unknown, hdrTail: unknown, pfxExits: unknown, lp: string, missL: unknown, gotL: unknown, stL: unknown, t2L: unknown, ltM: unknown, noMvRetP: unknown, lvCtx: unknown, acc: unknown, stubs: unknown): unknown {
  const lop = nth(0n, lm);
  const rv = nth(1n, lm);
  const a = nth(2n, lm);
  const ri = nth(3n, lm);
  const lim = nth(4n, lm);
  const shk = nth(5n, lm);
  const disp = nth(6n, lm);
  const lt1 = nth(7n, lm);
  const l1 = nth(8n, lm);
  const rw = nth(0n, sm);
  const lt2 = nth(1n, sm);
  const bt0 = nth(2n, sm);
  const afterBe = nth(3n, sm);
  const lgot0 = nth(4n, sm);
  const l2 = nth(5n, sm);
  const gl = ((lgot0 === null) ? gotL : lgot0);
  const b20 = nth(2n, bt0);
  const zcP = (
    (lop === 42n)
      ? (
        (lgot0 === null)
          ? xaBeX64LcZcOkP(rv, pfx, hdrTail, afterBe, lt1, bt0, ltM, noMvRetP, lvCtx)
          : null
      )
      : null
  );
  const u2St = (
    al_truthy(zcP)
      ? xaBeX64LcU2Build(pfx, hdr, k1, k2, lm, sm, lp, ltM, noMvRetP, lvCtx, stubs)
      : null
  );
  const beTgt = ((u2St === null) ? nth(2n, b20) : (lp + "u2_ent"));
  const bt = [nth(0n, bt0), nth(1n, bt0), [5n, nth(1n, b20), beTgt]];
  const ldDst = (al_truthy(zcP) ? k2 : rv);
  const stSrc = (al_truthy(zcP) ? k2 : rv);
  const ldIns = ((disp === 0n) ? [lop, ldDst, a, ri] : [lop, ldDst, a, ri, disp]);
  const stIns = ((disp === 0n) ? [43n, a, rw, stSrc] : [43n, a, rw, stSrc, disp]);
  const stRv = ((disp === 0n) ? [43n, a, rw, rv] : [43n, a, rw, rv, disp]);
  const hitMv = ((lop === 42n) ? [56n, rv, k2] : [145n, 32n, rv, k2]);
  const missBlk = xaAppendFast(
    [[0n, missL], [22n, ri, lim], [5n, "ae", lt1]],
    xaAppendFast(
      ((l1 === null) ? null : [[0n, l1]]),
      xaAppendFast(((shk > 0n) ? [[34n, ri, shk]] : null), [ldIns, [7n, gl]])
    )
  );
  const l2Stub = (
    (l2 === null)
      ? null
      : (() => {
        const exL = nth(1n, head(afterBe));
        return xaAppendFast(
          (
            (k2 === 10n)
              ? [[0n, l2], [4n, 10n, 0n], [4n, k1, 4611686018427387904n]]
              : [[0n, l2], [4n, k1, 4611686018427387904n]]
          ),
          xaAppendFast(
            ((shk > 0n) ? [[34n, rw, shk]] : null),
            [stRv, nth(0n, bt0), nth(1n, bt0), [5n, nth(1n, b20), hdr], [7n, exL]]
          )
        );
      })()
  );
  const zcStubs = xaAppendFast(((!al_truthy(zcP)) ? null : [[0n, t2L], [56n, rv, k2], [7n, lt2]]), l2Stub);
  const stubs1 = ((u2St === null) ? stubs : u2St);
  const hotSeq = (
    al_truthy(zcP)
      ? xaAppendFast(
        [
          [22n, ri, k1],
          [5n, "ne", missL],
          [0n, gl],
          [22n, rw, lim],
          [5n, "ae", t2L],
          [0n, stL],
          [1n, k1, rw]
        ],
        xaAppendFast(((shk > 0n) ? [[34n, rw, shk]] : null), cons(stIns, bt))
      )
      : xaAppendFast(
        [
          [22n, ri, k1],
          [5n, "ne", missL],
          hitMv,
          [0n, gl],
          [22n, rw, lim],
          [5n, "ae", lt2],
          [1n, k1, rw],
          [56n, k2, rv]
        ],
        xaAppendFast(((shk > 0n) ? [[34n, rw, shk]] : null), cons(stIns, bt))
      )
  );
  return [afterBe, xaRevPrepend(hotSeq, acc), xaRevPrepend(zcStubs, xaRevPrepend(missBlk, stubs1))];
}

/** Push sentinel init for `k1` (plus zero-init for `k2` when `k2 == 10`, preventing MIR closure-env false-read on `r10`). */
// local
function xaBeX64LcPushInit(k1: bigint, k2: bigint, sent: unknown, acc: unknown): unknown {
  if ((k2 === 10n)) {
    return cons([4n, k1, sent], cons([4n, 10n, 0n], acc));
  } else {
    return cons([4n, k1, sent], acc);
  }
}

/** Rewrite function IR with sentinel initialization on every entry/back-edge to `hdr` and forwarded loop body. */
// local
function xaBeX64LcRwFn(xs: unknown, hdr: unknown, k1: bigint, k2: bigint, lm: unknown, sm: unknown, pfx: unknown, hdrTail: unknown, pfxExits: unknown, lp: string, inHdr: boolean, done: boolean, prevOp: bigint, sid: bigint, ltM: unknown, noMvRetP: unknown, lvCtx: unknown, acc: unknown, stubs: unknown): unknown {
  if ((xs === null)) {
    return xaRevPrepend(acc, reverse(stubs));
  } else {
    const ins = head(xs);
    const r1 = tail(xs);
    const op = head(ins);
    const sent = 4611686018427387904n;
    if ((al_truthy(inHdr) && (!al_truthy(done)) && al_equal(xaBeX64LcMatchLd(xs), lm))) {
      const ml = (lp + "m_" + al_str(sid));
      const gl = (lp + "g_" + al_str(sid));
      const sl = (lp + "s_" + al_str(sid));
      const tl = (lp + "t_" + al_str(sid));
      const rb = xaBeX64LcRwBody(xs, hdr, k1, k2, lm, sm, pfx, hdrTail, pfxExits, lp, ml, gl, sl, tl, ltM, noMvRetP, lvCtx, acc, stubs);
      return xaBeX64LcRwFn(nth(0n, rb), hdr, k1, k2, lm, sm, pfx, hdrTail, pfxExits, lp, null, true, 5n, al_wrap((sid + 1n)), ltM, noMvRetP, lvCtx, nth(1n, rb), nth(2n, rb));
    } else if (((op === 0n) && al_equal(nth(1n, ins), hdr))) {
      const hasAln = (
        (al_bool((prevOp === 51n)) || (al_bool((prevOp === 191n)) || al_bool((prevOp === 267n)))) &&
        pairp(acc)
      );
      const fallP = al_bool((!((prevOp === 7n) ||
        (prevOp === 8n) ||
        (prevOp === 21n) ||
        (prevOp === 60n) ||
        (al_truthy(hasAln) &&
          pairp(tail(acc)) &&
          al_truthy((() => {
            const pp = head(head(tail(acc)));
            return (
              al_bool((pp === 7n)) ||
              (al_bool((pp === 8n)) || (al_bool((pp === 21n)) || al_bool((pp === 60n))))
            );
          })())))));
      const acc1 = ((!al_truthy(fallP)) ? cons(ins, acc) : (al_truthy(hasAln) ? cons(ins, cons(head(acc), xaBeX64LcPushInit(k1, k2, sent, tail(acc)))) : cons(ins, xaBeX64LcPushInit(k1, k2, sent, acc))));
      return xaBeX64LcRwFn(r1, hdr, k1, k2, lm, sm, pfx, hdrTail, pfxExits, lp, al_bool((!al_truthy(done))), done, 0n, sid, ltM, noMvRetP, lvCtx, acc1, stubs);
    } else if ((((op === 7n) || (op === 8n)) && al_equal(nth(1n, ins), hdr))) {
      return xaBeX64LcRwFn(r1, hdr, k1, k2, lm, sm, pfx, hdrTail, pfxExits, lp, null, done, 7n, sid, ltM, noMvRetP, lvCtx, cons([7n, hdr], xaBeX64LcPushInit(k1, k2, sent, acc)), stubs);
    } else if ((((op === 5n) || (op === 6n)) && al_equal(nth(2n, ins), hdr))) {
      if ((al_truthy(xaBeX64PpSldDeadP(k1, r1, ltM, noMvRetP, lvCtx)) &&
        ((!(k2 === 10n)) || al_truthy(xaBeX64PpSldDeadP(10n, r1, ltM, noMvRetP, lvCtx))))) {
        const p0 = (pairp(acc) ? head(acc) : null);
        const po = ((p0 === null) ? -1n : head(p0));
        const fuseP = (
          (
            (al_bool((po === 22n)) || al_bool((po === 28n))) &&
            (
              al_bool((!(nth(1n, p0) === k1))) &&
              (
                al_bool((!(nth(2n, p0) === k1))) &&
                (
                  al_bool((!(k2 === 10n))) ||
                  (al_bool((!(nth(1n, p0) === 10n))) && al_bool((!(nth(2n, p0) === 10n))))
                )
              )
            )
          ) ||
          (
            al_bool((po === 10n)) &&
            (
              al_bool((!(nth(1n, p0) === k1))) &&
              (al_bool((!(k2 === 10n))) || al_bool((!(nth(1n, p0) === 10n))))
            )
          )
        );
        const acc1 = (
          al_truthy(fuseP)
            ? cons([5n, nth(1n, ins), hdr], cons(p0, xaBeX64LcPushInit(k1, k2, sent, tail(acc))))
            : cons([5n, nth(1n, ins), hdr], xaBeX64LcPushInit(k1, k2, sent, acc))
        );
        return xaBeX64LcRwFn(r1, hdr, k1, k2, lm, sm, pfx, hdrTail, pfxExits, lp, inHdr, done, 5n, sid, ltM, noMvRetP, lvCtx, acc1, stubs);
      } else {
        const rl = (lp + "r_" + al_str(sid));
        return xaBeX64LcRwFn(r1, hdr, k1, k2, lm, sm, pfx, hdrTail, pfxExits, lp, inHdr, done, 5n, al_wrap((sid + 1n)), ltM, noMvRetP, lvCtx, cons([5n, nth(1n, ins), rl], acc), cons([7n, hdr], xaBeX64LcPushInit(k1, k2, sent, cons([0n, rl], stubs))));
      }
    } else if ((op === 6n)) {
      return xaBeX64LcRwFn(r1, hdr, k1, k2, lm, sm, pfx, hdrTail, pfxExits, lp, inHdr, done, 5n, sid, ltM, noMvRetP, lvCtx, cons([5n, nth(1n, ins), nth(2n, ins)], acc), stubs);
    } else if ((op === 8n)) {
      return xaBeX64LcRwFn(r1, hdr, k1, k2, lm, sm, pfx, hdrTail, pfxExits, lp, null, done, 7n, sid, ltM, noMvRetP, lvCtx, cons([7n, nth(1n, ins)], acc), stubs);
    } else {
      return xaBeX64LcRwFn(r1, hdr, k1, k2, lm, sm, pfx, hdrTail, pfxExits, lp, inHdr, done, op, sid, ltM, noMvRetP, lvCtx, cons(ins, acc), stubs);
    }
  }
}

/** True when any key in `ks` starts with prefix `pfx`. */
// local
function xaBeX64LcPfxUsedP(ks: unknown, pfx: string): boolean {
  if ((ks === null)) {
    return null;
  } else if ((stringp(head(ks)) &&
    (al_len(head(ks)) >= al_len(pfx)) &&
    al_truthy(stringEqAt(head(ks), 0n, pfx)))) {
    return true;
  } else {
    return xaBeX64LcPfxUsedP(tail(ks), pfx);
  }
}

/** Pick a module-unique bijective label prefix `.Llc_<len>_<fn>_<k>_` colliding with no label in `lt-m` or `ref-m`. */
// local
function xaBeX64LcFreshPfx(tag: string, ltM: unknown, refM: unknown, k: bigint): string {
  const cand = (".Llc_" + tag + "_" + al_str(k) + "_");
  if ((al_truthy(xaBeX64LcPfxUsedP(mapKeys(ltM), cand)) ||
    al_truthy(xaBeX64LcPfxUsedP(mapKeys(refM), cand)))) {
    return xaBeX64LcFreshPfx(tag, ltM, refM, al_wrap((k + 1n)));
  } else {
    return cand;
  }
}

/** Fast O(N) pre-check: true only when `ir` contains both an indexed 32-bit load (`42`/`120`) and store (`43`). */
// local
function xaBeX64LcHasLdstP(xs: unknown, hasLd: boolean, hasSt: boolean): boolean {
  if ((al_truthy(hasLd) && al_truthy(hasSt))) {
    return true;
  } else if ((xs === null)) {
    return null;
  } else {
    const op = head(head(xs));
    return xaBeX64LcHasLdstP(tail(xs), (al_truthy(hasLd) ? hasLd : (al_bool((op === 42n)) || al_bool((op === 120n)))), (al_truthy(hasSt) ? hasSt : al_bool((op === 43n))));
  }
}

/** Fast O(N) pattern pre-check: true only when some back-edge header matches `lc-scan-path` (skips `lv-solve` on 99% of fns). */
// local
function xaBeX64LcAnyPatP(xs: unknown, bm: unknown, refM: unknown): boolean {
  if ((xs === null)) {
    return null;
  } else {
    const ins = head(xs);
    const r1 = tail(xs);
    if (((head(ins) === 0n) &&
      bm.has(nth(1n, ins)) &&
      (!(xaBeX64LcScanPath(r1, nth(1n, ins), 24n, refM, null, 0n, null) === null)))) {
      return true;
    } else {
      return xaBeX64LcAnyPatP(r1, bm, refM);
    }
  }
}

/** Stage-0 tail-recursive scan collecting all local branch candidates `(list rev-pfx cc tgt rw-mask def-mask)` in `pfx0`. */
// local
function xaBeX64LcfScanPfx0(xs: unknown, rem: bigint, refM: unknown, rwm: unknown, dm: unknown, rev: unknown, acc: unknown): unknown {
  if (((xs === null) || (rem <= 0n))) {
    return reverse(acc);
  } else {
    const ins = head(xs);
    const r1 = tail(xs);
    const op = head(ins);
    if ((op === 0n)) {
      const l = nth(1n, ins);
      if ((al_truthy(xaBeX64PeepLocalLblP(l)) && (!refM.has(l)))) {
        return xaBeX64LcfScanPfx0(r1, al_wrap((rem - 1n)), refM, rwm, dm, rev, acc);
      } else {
        return reverse(acc);
      }
    } else if (((op === 5n) || (op === 6n))) {
      const tgt = nth(2n, ins);
      if ((al_truthy(xaBeX64PeepLocalLblP(tgt)) && (!(rev === null)))) {
        return xaBeX64LcfScanPfx0(r1, al_wrap((rem - 1n)), refM, rwm, dm, cons(ins, rev), cons([rev, nth(1n, ins), tgt, rwm, dm], acc));
      } else {
        return reverse(acc);
      }
    } else if ((!al_truthy(xaBeX64LcNoStoreP(op)))) {
      return reverse(acc);
    } else {
      const rwd = xaBeX64LcRwDef(ins);
      if ((rwd === null)) {
        return reverse(acc);
      } else {
        return xaBeX64LcfScanPfx0(r1, al_wrap((rem - 1n)), refM, (rwm | head(rwd)), (dm | tail(rwd)), cons(ins, rev), acc);
      }
    }
  }
}

/** Match `pfx1` (leading cmp+br + pure non-branch loads) before `ld1` -> `(list p1-head p1-tail ld1 rw-m def-m hd-rw)`. */
// local
function xaBeX64LcfScanPfx1(xs: unknown, rem: bigint, refM: unknown, inTail: boolean, rwm: unknown, dm: unknown, hrw: unknown, hd: unknown, tl: unknown): unknown {
  if (((xs === null) || (rem <= 0n))) {
    return null;
  } else {
    const c1 = xaBeX64LcfMatchCld(xs);
    if ((!(c1 === null))) {
      return [reverse(hd), reverse(tl), c1, rwm, dm, hrw];
    } else {
      const ins = head(xs);
      const r1 = tail(xs);
      const op = head(ins);
      if ((op === 0n)) {
        if ((al_truthy(xaBeX64PeepLocalLblP(nth(1n, ins))) && (!(refM.has(nth(1n, ins)))))) {
          return xaBeX64LcfScanPfx1(r1, al_wrap((rem - 1n)), refM, inTail, rwm, dm, hrw, hd, tl);
        } else {
          return null;
        }
      } else if (((op === 5n) || (op === 6n))) {
        if ((al_truthy(inTail) || (!(al_truthy(xaBeX64PeepLocalLblP(nth(2n, ins))))))) {
          return null;
        } else {
          return xaBeX64LcfScanPfx1(r1, al_wrap((rem - 1n)), refM, true, rwm, dm, hrw, cons(ins, hd), tl);
        }
      } else if ((!al_truthy(xaBeX64LcNoStoreP(op)))) {
        return null;
      } else {
        const rwd = xaBeX64LcRwDef(ins);
        if ((rwd === null)) {
          return null;
        } else if (al_truthy(inTail)) {
          return xaBeX64LcfScanPfx1(r1, al_wrap((rem - 1n)), refM, true, (rwm | head(rwd)), (dm | tail(rwd)), hrw, hd, cons(ins, tl));
        } else {
          return xaBeX64LcfScanPfx1(r1, al_wrap((rem - 1n)), refM, null, (rwm | head(rwd)), (dm | tail(rwd)), (hrw | head(rwd)), cons(ins, hd), tl);
        }
      }
    }
  }
}

/**
 * Match `pfx2` (store-free, never reading/writing `keep-m` = `r1i|rv1|r2i|rv2`, never reading RFLAGS
 * before a full-flag-defining op since `chk` replaces `ld2`'s `shl` flags) up to `ld3`.
 * Returns `(list pfx2 ld3 rw-mask def-mask)` or nil.
 */
// local
function xaBeX64LcfScanPfx2(xs: unknown, rem: bigint, refM: unknown, a: unknown, lim: unknown, shk: bigint, disp: bigint, keepM: bigint, fok: boolean, rwm: unknown, dm: unknown, acc: unknown): unknown {
  if (((xs === null) || (rem <= 0n))) {
    return null;
  } else {
    const lm = xaBeX64LcMatchLd(xaBeX64LcfSkipLbls(xs));
    if (((!(lm === null)) &&
      (nth(0n, lm) === 120n) &&
      (nth(2n, lm) === a) &&
      (nth(4n, lm) === lim) &&
      (nth(5n, lm) === shk) &&
      (nth(6n, lm) === disp))) {
      return [reverse(acc), lm, rwm, dm];
    } else {
      const ins = head(xs);
      const r1 = tail(xs);
      const op = head(ins);
      if ((op === 0n)) {
        if ((al_truthy(xaBeX64PeepLocalLblP(nth(1n, ins))) && (!(refM.has(nth(1n, ins)))))) {
          return xaBeX64LcfScanPfx2(r1, al_wrap((rem - 1n)), refM, a, lim, shk, disp, keepM, fok, rwm, dm, acc);
        } else {
          return null;
        }
      } else if (((op === 5n) || (op === 6n))) {
        if ((al_truthy(fok) && al_truthy(xaBeX64PeepLocalLblP(nth(2n, ins))))) {
          return xaBeX64LcfScanPfx2(r1, al_wrap((rem - 1n)), refM, a, lim, shk, disp, keepM, true, rwm, dm, cons(ins, acc));
        } else {
          return null;
        }
      } else if ((!al_truthy(xaBeX64LcNoStoreP(op)))) {
        return null;
      } else if (((!al_truthy(fok)) && ((op === 76n) || (op === 140n)))) {
        return null;
      } else {
        const rwd = xaBeX64LcRwDef(ins);
        const fok1 = (
          al_truthy(fok)
            ? fok
            : (
              al_bool((op === 10n)) ||
              (
                al_bool((op === 11n)) ||
                (
                  al_bool((op === 12n)) ||
                  (
                    al_bool((op === 13n)) ||
                    (
                      al_bool((op === 22n)) ||
                      (
                        al_bool((op === 23n)) ||
                        (
                          al_bool((op === 24n)) ||
                          (
                            al_bool((op === 25n)) ||
                            (
                              al_bool((op === 26n)) ||
                              (
                                al_bool((op === 27n)) ||
                                (
                                  al_bool((op === 28n)) ||
                                  (
                                    al_bool((op === 31n)) ||
                                    (
                                      al_bool((op === 32n)) ||
                                      (al_bool((op === 33n)) || (al_bool((op === 61n)) || al_bool((op === 163n))))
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
        if (((rwd === null) || (!((head(rwd) & keepM) === 0n)))) {
          return null;
        } else {
          return xaBeX64LcfScanPfx2(r1, al_wrap((rem - 1n)), refM, a, lim, shk, disp, keepM, fok1, (rwm | head(rwd)), (dm | tail(rwd)), cons(ins, acc));
        }
      }
    }
  }
}

/**
 * Match FMA + i32 range-check + store + loop latch after `ld3` (inline or via 1-test threaded latch block).
 * Returns `(list rdst iv end cc ex-l tail-inc thr-p dm-fma)` or nil.
 */
// local
function xaBeX64LcfMatchFma(xs: unknown, rv: bigint, r1: bigint, r2: bigint, a: bigint, lim: bigint, shk: bigint, disp: bigint, hdr: unknown, ltM: unknown): unknown {
  if ((xaListLen(xs) < 14n)) {
    return null;
  } else {
    const i0 = nth(0n, xs);
    const i1 = nth(1n, xs);
    const i2 = nth(2n, xs);
    const i3 = nth(3n, xs);
    const i4 = nth(4n, xs);
    if ((!((head(i0) === 37n) &&
      (nth(1n, i0) === rv) &&
      (nth(2n, i0) === r1) &&
      (head(i1) === 23n) &&
      (nth(1n, i1) === rv) &&
      (nth(2n, i1) === r2) &&
      (head(i2) === 34n) &&
      (nth(1n, i2) === rv) &&
      al_equal(nth(2n, i2), 3n) &&
      (head(i3) === 22n) &&
      (nth(2n, i3) === lim) &&
      ((head(i4) === 5n) || (head(i4) === 6n)) &&
      al_equal(nth(1n, i4), "ae")))) {
      return null;
    } else {
      const rdst = nth(1n, i3);
      const xs5 = xaBeX64LcfSkipLbls(tail(tail(tail(tail(tail(xs))))));
      const hmw = (pairp(xs5) && (al_bool((head(head(xs5)) === 1n)) && al_bool((nth(2n, head(xs5)) === rdst))));
      const rw = (al_truthy(hmw) ? nth(1n, head(xs5)) : rdst);
      const xs6 = (al_truthy(hmw) ? tail(xs5) : xs5);
      if ((!(pairp(xs6) &&
        (head(head(xs6)) === 34n) &&
        (nth(1n, head(xs6)) === rw) &&
        al_equal(nth(2n, head(xs6)), shk)))) {
        return null;
      } else {
        const xs7 = tail(xs6);
        const hmt = (pairp(xs7) && (al_bool((head(head(xs7)) === 1n)) && al_bool((nth(2n, head(xs7)) === rv))));
        const rt = (al_truthy(hmt) ? nth(1n, head(xs7)) : rv);
        const xs8 = (al_truthy(hmt) ? tail(xs7) : xs7);
        if ((!(pairp(xs8) &&
          pairp(tail(xs8)) &&
          (head(head(xs8)) === 36n) &&
          (nth(1n, head(xs8)) === rt) &&
          al_equal(nth(2n, head(xs8)), 3n) &&
          (head(head(tail(xs8))) === 145n) &&
          (nth(1n, head(tail(xs8))) === 32n) &&
          (nth(3n, head(tail(xs8))) === rt)))) {
          return null;
        } else {
          const rres = nth(2n, head(tail(xs8)));
          const xs9 = tail(tail(xs8));
          const hmx = (pairp(xs9) && (al_bool((head(head(xs9)) === 1n)) && al_bool((nth(2n, head(xs9)) === rres))));
          const rxm = (al_truthy(hmx) ? al_wrap((1n << (nth(1n, head(xs9)) & 63n))) : 0n);
          const xs10 = (al_truthy(hmx) ? tail(xs9) : xs9);
          if ((!(pairp(xs10) &&
            pairp(tail(xs10)) &&
            (head(head(xs10)) === 22n) &&
            (((nth(1n, head(xs10)) === rres) && (nth(2n, head(xs10)) === rt)) ||
              ((nth(1n, head(xs10)) === rt) && (nth(2n, head(xs10)) === rres))) &&
            ((head(head(tail(xs10))) === 5n) || (head(head(tail(xs10))) === 6n)) &&
            al_equal(nth(1n, head(tail(xs10))), "ne")))) {
            return null;
          } else {
            const xs11 = xaBeX64LcfSkipLbls(tail(tail(xs10)));
            const xs12 = (pairp(xs11) ? xaBeX64LcfSkipLbls(tail(xs11)) : null);
            if (((xs11 === null) || (xaListLen(xs12) < 2n))) {
              return null;
            } else {
              const st = head(xs11);
              const inc = nth(0n, xs12);
              const j1 = nth(1n, xs12);
              const thrP = (((head(j1) === 7n) || (head(j1) === 8n)) ? xaBeX64PeepLocalLblP(nth(1n, j1)) : null);
              const ltl = (al_truthy(thrP) ? (ltM.get(nth(1n, j1)) ?? null) : tail(xs12));
              if ((xaListLen(ltl) < 3n)) {
                return null;
              } else {
                const cmp = nth(0n, ltl);
                const be = nth(1n, ltl);
                const ex = nth(2n, ltl);
                const bIs5 = (al_bool((head(be) === 5n)) || al_bool((head(be) === 6n)));
                const eIs7 = (al_bool((head(ex) === 7n)) || al_bool((head(ex) === 8n)));
                const normP = (
                  al_truthy(bIs5)
                    ? (
                      al_truthy(eIs7)
                        ? (
                          al_equal(nth(2n, be), hdr)
                            ? (al_equal(nth(1n, be), "l") ? xaBeX64PeepLocalLblP(nth(1n, ex)) : null)
                            : null
                        )
                        : null
                    )
                    : null
                );
                const swapP = (
                  al_truthy(bIs5)
                    ? (
                      al_truthy(eIs7)
                        ? (
                          al_equal(nth(1n, ex), hdr)
                            ? (al_equal(nth(1n, be), "ge") ? xaBeX64PeepLocalLblP(nth(2n, be)) : null)
                            : null
                        )
                        : null
                    )
                    : null
                );
                const cc = "l";
                const exL = (al_truthy(normP) ? nth(1n, ex) : nth(2n, be));
                const dmFma = (al_wrap((1n << (rv & 63n))) | ((al_truthy(hmw) ? al_wrap((1n << (rw & 63n))) : 0n) | (al_wrap((1n << (rt & 63n))) | (al_wrap((1n << (rres & 63n))) | rxm))));
                if (((al_truthy(normP) || al_truthy(swapP)) &&
                  (!(rw === rv)) &&
                  (!(rt === rw)) &&
                  (!(rres === rw)) &&
                  (!(rres === rt)) &&
                  ((!al_truthy(hmw)) || (!(rw === rdst))) &&
                  ((rxm & (al_wrap((1n << (rw & 63n))) | al_wrap((1n << (rt & 63n))))) === 0n) &&
                  (head(st) === 43n) &&
                  (nth(1n, st) === a) &&
                  (nth(2n, st) === rw) &&
                  (nth(3n, st) === rres) &&
                  (xaIdxDisp(st) === disp) &&
                  (head(inc) === 11n) &&
                  al_equal(nth(2n, inc), 1n) &&
                  (head(cmp) === 22n) &&
                  (nth(1n, cmp) === nth(1n, inc)) &&
                  (!(nth(1n, inc) === nth(2n, cmp))) &&
                  (!(nth(1n, inc) === 4n)) &&
                  (!(nth(1n, inc) === 5n)) &&
                  (!(nth(2n, cmp) === 4n)) &&
                  (!(nth(2n, cmp) === 5n)))) {
                  return [rdst, nth(1n, inc), nth(2n, cmp), cc, exL, xs12, thrP, dmFma, hmw];
                } else {
                  return null;
                }
              }
            }
          }
        }
      }
    }
  }
}

/** Prove every register bit in `m` is dead at both `hdr-tail` and `ex-l` (no non-trap consumer or read-before-write). */
// local
function xaBeX64LcfDeadMaskP(m: bigint, r: bigint, hdrTail: unknown, exL: unknown, ltM: unknown, noMvRetP: unknown, lvCtx: unknown): boolean {
  if ((r >= 16n)) {
    return true;
  } else if (((m & al_wrap((1n << (r & 63n)))) === 0n)) {
    return xaBeX64LcfDeadMaskP(m, al_wrap((r + 1n)), hdrTail, exL, ltM, noMvRetP, lvCtx);
  } else if ((al_truthy(xaBeX64PpSldDeadNonptrP(r, hdrTail, ltM, noMvRetP, lvCtx)) &&
    al_truthy(xaBeX64PpSldDeadLblP(r, exL, ltM, noMvRetP, lvCtx, true)))) {
    return xaBeX64LcfDeadMaskP(m, al_wrap((r + 1n)), hdrTail, exL, ltM, noMvRetP, lvCtx);
  } else {
    return null;
  }
}

/**
 * Pick `n` distinct dead registers at `hdr` and `ex-l` from `cands` avoiding `forb`.
 * Non-GC-root regs appear first in `cands`; any picked GC-root reg `{rbx,r14,r15}` is zeroed to tagged
 * fixnum `0` on every exit/bailout stub before any reachable call or runtime trap can scan it.
 */
// local
function xaBeX64LcfPickRegs(cands: unknown, forb: bigint, n: bigint, hdrTail: unknown, exL: unknown, ltM: unknown, noMvRetP: unknown, lvCtx: unknown, acc: unknown): unknown {
  if ((n <= 0n)) {
    return reverse(acc);
  } else if ((cands === null)) {
    return null;
  } else {
    const r = head(cands);
    if ((((forb & al_wrap((1n << (r & 63n)))) === 0n) &&
      al_truthy(xaBeX64PpSldDeadNonptrP(r, hdrTail, ltM, noMvRetP, lvCtx)) &&
      al_truthy(xaBeX64PpSldDeadLblP(r, exL, ltM, noMvRetP, lvCtx, true)))) {
      return xaBeX64LcfPickRegs(tail(cands), (forb | al_wrap((1n << (r & 63n)))), al_wrap((n - 1n)), hdrTail, exL, ltM, noMvRetP, lvCtx, cons(r, acc));
    } else {
      return xaBeX64LcfPickRegs(tail(cands), forb, n, hdrTail, exL, ltM, noMvRetP, lvCtx, acc);
    }
  }
}

/** Try each branch candidate `p0` from `hdr` in order, returning the first full FMA match tuple or nil. */
// local
function xaBeX64LcfTryP0s(p0s: unknown, hdr: unknown, r1: unknown, cands: unknown, ltM: unknown, refM: unknown, noMvRetP: unknown, lvCtx: unknown): unknown {
  if ((p0s === null)) {
    return null;
  } else {
    const p0 = head(p0s);
    const midTl = (ltM.get(nth(2n, p0)) ?? null);
    const p1 = ((midTl === null) ? null : xaBeX64LcfScanPfx1(midTl, 12n, refM, null, 0n, 0n, 0n, null, null));
    const ld1 = ((p1 === null) ? null : nth(2n, p1));
    const ld2 = ((ld1 === null) ? null : xaBeX64LcfMatchCld(xaBeX64LcfSkipLbls(nth(8n, ld1))));
    if (((ld2 === null) ||
      (!(nth(2n, ld1) === nth(2n, ld2))) ||
      (!(nth(3n, ld1) === nth(3n, ld2))) ||
      (!(nth(5n, ld1) === nth(5n, ld2))) ||
      (!(nth(6n, ld1) === nth(6n, ld2))) ||
      (!(nth(7n, ld1) === nth(7n, ld2))) ||
      (nth(1n, ld1) === nth(1n, ld2)) ||
      (nth(1n, ld1) === nth(0n, ld2)))) {
      return xaBeX64LcfTryP0s(tail(p0s), hdr, r1, cands, ltM, refM, noMvRetP, lvCtx);
    } else {
      const r1i = nth(0n, ld1);
      const rv1 = nth(1n, ld1);
      const a = nth(2n, ld1);
      const breg = nth(3n, ld1);
      const lim = nth(5n, ld1);
      const shk = nth(6n, ld1);
      const disp = nth(7n, ld1);
      const r2i = nth(0n, ld2);
      const rv2 = nth(1n, ld2);
      const keepM = (al_wrap((1n << (r1i & 63n))) | (al_wrap((1n << (rv1 & 63n))) | (al_wrap((1n << (r2i & 63n))) | al_wrap((1n << (rv2 & 63n))))));
      const p2 = xaBeX64LcfScanPfx2(nth(8n, ld2), 8n, refM, a, lim, shk, disp, keepM, null, 0n, 0n, null);
      const ld3 = ((p2 === null) ? null : nth(1n, p2));
      const fm = (
        (ld3 === null)
          ? null
          : xaBeX64LcfMatchFma(xaBeX64LcfSkipLbls(nth(9n, ld3)), nth(1n, ld3), rv1, rv2, a, lim, shk, disp, hdr, ltM)
      );
      if ((fm === null)) {
        return xaBeX64LcfTryP0s(tail(p0s), hdr, r1, cands, ltM, refM, noMvRetP, lvCtx);
      } else {
        const pfx0 = reverse(nth(0n, p0));
        const fi0 = head(pfx0);
        const p1Hd = nth(0n, p1);
        const p1Tl = nth(1n, p1);
        const pfx2 = nth(0n, p2);
        const rsrc = nth(3n, ld3);
        const rv = nth(1n, ld3);
        const rdst = nth(0n, fm);
        const iv = nth(1n, fm);
        const end = nth(2n, fm);
        const cc = nth(3n, fm);
        const exL = nth(4n, fm);
        const tailSt = nth(5n, fm);
        const thrP = nth(6n, fm);
        const dmFma = nth(7n, fm);
        const hmwP = nth(8n, fm);
        const p1m = xaBeX64LcfPureBldsMask(p1Tl, a, breg, 0n);
        const ivem = (al_wrap((1n << (iv & 63n))) | al_wrap((1n << (end & 63n))));
        const sdm = (al_wrap((1n << (rsrc & 63n))) | al_wrap((1n << (rdst & 63n))));
        const rdstBit = al_wrap((1n << (rdst & 63n)));
        const pfxDm = (nth(4n, p0) | (nth(4n, p1) | nth(3n, p2)));
        const allDm = (pfxDm | (keepM | (al_wrap((1n << (rsrc & 63n))) | dmFma)));
        const rdstPresP = (
          al_bool(((49160n & rdstBit) === 0n)) &&
          (
            al_bool((((nth(3n, p0) | nth(5n, p1)) & rdstBit) === 0n)) &&
            al_bool((((keepM | (dmFma | nth(3n, p2))) & rdstBit) === 0n))
          )
        );
        const rdstDeadP = xaBeX64LcfDeadMaskP(rdstBit, 0n, r1, exL, ltM, noMvRetP, lvCtx);
        const copyRdstP = (al_truthy(hmwP) ? al_bool((!al_truthy(rdstDeadP))) : null);
        const chkDm = (
          (al_truthy(rdstDeadP) || al_truthy(rdstPresP))
            ? (allDm & (65535n ^ rdstBit))
            : (allDm | rdstBit)
        );
        const invM = (ivem | (al_wrap((1n << (a & 63n))) | al_wrap((1n << (lim & 63n)))));
        const okIv = (
          (!(xaBeX64LcfInvCc(nth(1n, p0)) === null))
            ? (
              ((head(fi0) === 120n) || (head(fi0) === 42n))
                ? (
                  (nth(2n, fi0) === a)
                    ? (
                      (nth(3n, fi0) === iv)
                        ? (
                          (xaIdxDisp(fi0) <= 2147483600n)
                            ? (
                              (((allDm | rdstBit) & (invM | 48n)) === 0n)
                                ? (
                                  ((keepM & (p1m | al_wrap((1n << (rv & 63n))))) === 0n)
                                    ? (
                                      al_truthy(xaBeX64LcU2PfxOkP(tail(pfx0), ivem, ltM))
                                        ? (
                                          (p1m >= 0n)
                                            ? (
                                              ((p1m & sdm) === sdm)
                                                ? (
                                                  (((nth(3n, p1) | nth(2n, p2)) & ivem) === 0n)
                                                    ? (
                                                      ((nth(3n, p2) & sdm) === 0n)
                                                        ? (
                                                          ((al_wrap((1n << (breg & 63n))) & invM) === 0n)
                                                            ? (
                                                              (!(rsrc === rdst))
                                                                ? (
                                                                  (!(rsrc === rv))
                                                                    ? (
                                                                      (!(rdst === rv))
                                                                        ? (
                                                                          (((sdm | al_wrap((1n << (rv & 63n)))) & (al_wrap((1n << (a & 63n))) | al_wrap((1n << (lim & 63n))))) === 0n)
                                                                            ? (
                                                                              ((sdm & al_wrap((1n << (breg & 63n)))) === 0n)
                                                                                ? (
                                                                                  al_truthy(xaBeX64PpR2FlagsDeadLtP(r1, ltM, 16n))
                                                                                    ? (
                                                                                      al_truthy((() => {
                                                                                        const et = (ltM.get(exL) ?? null);
                                                                                        return ((!(et === null)) ? xaBeX64PpR2FlagsDeadLtP(et, ltM, 16n) : null);
                                                                                      })())
                                                                                        ? (
                                                                                          al_truthy(xaBeX64LcfDeadMaskP(chkDm, 0n, r1, exL, ltM, noMvRetP, lvCtx))
                                                                                            ? (
                                                                                              al_truthy(xaBeX64LcReachOkP([hdr], new Map(), a, lim, ltM, 512n))
                                                                                                ? xaBeX64LcReachOkP([hdr], new Map(), end, lim, ltM, 512n)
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
        const forb = ((nth(3n, p0) | (nth(3n, p1) | nth(2n, p2))) | (invM | (al_wrap((1n << (breg & 63n))) | (sdm | al_wrap((1n << (rv & 63n)))))));
        const ks = (
          al_truthy(okIv)
            ? xaBeX64LcfPickRegs(cands, forb, 4n, r1, exL, ltM, noMvRetP, lvCtx, null)
            : null
        );
        if ((ks === null)) {
          return xaBeX64LcfTryP0s(tail(p0s), hdr, r1, cands, ltM, refM, noMvRetP, lvCtx);
        } else {
          const fastDm = (pfxDm | (sdm | (al_wrap((1n << (rv & 63n))) | (al_wrap((1n << (nth(0n, ks) & 63n))) | (al_wrap((1n << (nth(1n, ks) & 63n))) | (al_wrap((1n << (nth(2n, ks) & 63n))) | al_wrap((1n << (nth(3n, ks) & 63n)))))))));
          return [
            hdr,
            pfx0,
            nth(1n, p0),
            p1Hd,
            p1Tl,
            pfx2,
            a,
            breg,
            nth(4n, ld1),
            nth(4n, ld2),
            lim,
            shk,
            disp,
            rsrc,
            rdst,
            rv,
            iv,
            end,
            cc,
            exL,
            tailSt,
            ks,
            thrP,
            fastDm,
            copyRdstP
          ];
        }
      }
    }
  }
}

/** Find a qualifying FMA loop in `ir`, returning match tuple or nil. */
// local
function xaBeX64LcfFind(xs: unknown, bm: unknown, cands: unknown, ltM: unknown, refM: unknown, noMvRetP: unknown, lvCtx: unknown): unknown {
  if ((xs === null)) {
    return null;
  } else {
    const ins = head(xs);
    const r1 = tail(xs);
    if ((!((head(ins) === 0n) && bm.has(nth(1n, ins))))) {
      return xaBeX64LcfFind(r1, bm, cands, ltM, refM, noMvRetP, lvCtx);
    } else {
      const hit = xaBeX64LcfTryP0s(xaBeX64LcfScanPfx0(r1, 16n, refM, 0n, 0n, null, null), nth(1n, ins), r1, cands, ltM, refM, noMvRetP, lvCtx);
      if ((!(hit === null))) {
        return hit;
      } else {
        return xaBeX64LcfFind(r1, bm, cands, ltM, refM, noMvRetP, lvCtx);
      }
    }
  }
}

/** Pick bijective prefix `.Llf_<len>_<fn>_<k>_` unused in `lt-m` and `ref-m`. */
// local
function xaBeX64LcfFreshPfx(tag: string, ltM: unknown, refM: unknown, k: bigint): string {
  const cand = (".Llf_" + tag + "_" + al_str(k) + "_");
  if ((al_truthy(xaBeX64LcPfxUsedP(mapKeys(ltM), cand)) ||
    al_truthy(xaBeX64LcPfxUsedP(mapKeys(refM), cand)))) {
    return xaBeX64LcfFreshPfx(tag, ltM, refM, al_wrap((k + 1n)));
  } else {
    return cand;
  }
}

/** Public entry for R26-2: loop-carried repeated-index affine-FMA cache + 2x unrolled fast loop. */
export function xaBeX64PpLcFma(ir: unknown, noMvRetP: unknown, lvCtx: unknown): unknown {
  if (((!al_truthy(xaBeX64LcfHasMulP(ir))) ||
    (!(al_truthy(xaBeX64LcHasLdstP(ir, null, null)))) ||
    al_truthy(xaBeX64PpHasIndOr60P(ir)) ||
    (!(al_truthy(xaBeX64PpSldLastNftP(ir, null)))) ||
    al_truthy(xaBeX64PpCsfFrameSplitP(tail(ir), null)))) {
    return ir;
  } else {
    const bm = xaBeX64PpAblScan(ir, 0n, new Map(), new Map());
    if ((al_len(bm) === 0n)) {
      return ir;
    } else {
      const refM = xaBeX64CollectRefLbls(ir, new Map());
      const ltM = xaBeX64PpDm120LblMap(ir, new Map());
      const ctx = xaBeX64PpSldLvCtx(ir, noMvRetP, lvCtx);
      if ((ctx === null)) {
        return ir;
      } else {
        const cands = xaAppendFast([11n, 10n, 9n, 8n, 6n, 2n, 1n, 0n], xaBeX64LcProSaved(ir, 20n, null));
        const hit = xaBeX64LcfFind(ir, bm, cands, ltM, refM, noMvRetP, ctx);
        if ((hit === null)) {
          return ir;
        } else {
          const lp = xaBeX64LcfFreshPfx(xaBeX64PpFnTag(ir), ltM, refM, 0n);
          const stubs = xaBeX64LcfBuildStubs(hit, lp);
          return xaBeX64LcfRwFn(
            ir,
            nth(20n, hit),
            nth(22n, hit),
            nth(16n, hit),
            nth(17n, hit),
            nth(18n, hit),
            nth(19n, hit),
            (lp + "seed"),
            null,
            stubs
          );
        }
      }
    }
  }
}

/** Public entry for R25-5: loop-carried STLF register forwarding + zero-copy 4x fast-loop unroller. */
export function xaBeX64PpLcStlf(ir: unknown, noMvRetP: unknown, lvCtx: unknown): unknown {
  if (((!(al_truthy(xaBeX64LcHasLdstP(ir, null, null)))) ||
    al_truthy(xaBeX64PpHasIndOr60P(ir)) ||
    (!(al_truthy(xaBeX64PpSldLastNftP(ir, null)))) ||
    al_truthy(xaBeX64PpCsfFrameSplitP(tail(ir), null)))) {
    return ir;
  } else {
    const bm = xaBeX64PpAblScan(ir, 0n, new Map(), new Map());
    if ((al_len(bm) === 0n)) {
      return ir;
    } else {
      const refM = xaBeX64CollectRefLbls(ir, new Map());
      if ((!(al_truthy(xaBeX64LcAnyPatP(ir, bm, refM))))) {
        return ir;
      } else {
        const ltM = xaBeX64PpDm120LblMap(ir, new Map());
        const ctx = xaBeX64PpSldLvCtx(ir, noMvRetP, lvCtx);
        if ((ctx === null)) {
          return ir;
        } else {
          const cands = xaAppendFast([11n, 9n, 8n, 6n, 2n, 1n, 0n, 10n], xaBeX64LcProSaved(ir, 20n, null));
          const hit = xaBeX64LcFind(ir, bm, cands, ltM, refM, noMvRetP, ctx);
          if ((hit === null)) {
            return ir;
          } else {
            const lp = xaBeX64LcFreshPfx(xaBeX64PpFnTag(ir), ltM, refM, 0n);
            return xaBeX64LcRwFn(ir, nth(0n, hit), nth(1n, hit), nth(2n, hit), nth(3n, hit), nth(4n, hit), nth(5n, hit), nth(6n, hit), nth(7n, hit), lp, null, null, -1n, 0n, ltM, noMvRetP, ctx, null, null);
          }
        }
      }
    }
  }
}

