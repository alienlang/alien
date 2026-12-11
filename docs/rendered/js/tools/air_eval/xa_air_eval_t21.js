// [Alien pure view (js) | 24 fns, 0 structs | 3 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s) => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
const al_truthy = (x) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)
const al_eq = (a, b) => (a === b ? true : null); // eq: identity (numbers by value; returns true or null)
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
function al_len(v) { // len: nil -> 0n, strings are byte strings (UTF-8 byte count), vectors by element count (BigInt)
  if (v === null) return 0n;
  return BigInt(typeof v === "string" ? al_bytes(v).length : (v instanceof Map ? v.size : v.length));
}
function al_vec_ref(v, i) { // negative i counts from the end; out of range is an error
  const k = i < 0 ? v.length + al_idx(i) : al_idx(i);
  if (k < 0 || k >= v.length) throw new Error("Index out of bounds");
  return (v instanceof Uint8Array || v instanceof Int32Array) ? BigInt(v[k]) : v[k]; // integer-typed arrays hold Numbers: widen to BigInt
}
const al_wrap = (x) => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

/** Classifies a dereferenced value into one of the six supported vector families, or nil otherwise. */
// local
/** @param {unknown} v @returns {(string | null)} */
function xaireVecxFam(v) {
  if (vecp(v)) {
    return sym("vec");
  } else if (Array.isArray(v)) {
    return sym("i64");
  } else if ((v instanceof Float64Array)) {
    return sym("f64");
  } else if ((v instanceof Float32Array)) {
    return sym("f32");
  } else if ((v instanceof Int32Array)) {
    return sym("i32");
  } else if ((v instanceof Uint8Array)) {
    return sym("u8");
  } else {
    return null;
  }
}

/** Returns the element count of a classified vector value. */
// local
/** @param {string} fam @param {unknown} v @returns {bigint} */
function xaireVecxLen(fam, v) {
  switch (fam) {
    case sym("vec"):
    {
      return al_len(v);
    }
    case sym("i64"):
    {
      return al_len(v);
    }
    case sym("f64"):
    {
      return al_len(v);
    }
    case sym("f32"):
    {
      return al_len(v);
    }
    case sym("i32"):
    {
      return al_len(v);
    }
    default:
    {
      return al_len(v);
    }
  }
}

/** Returns the runtime maximum element count enforced for a vector family. */
// local
/** @param {string} fam @returns {bigint} */
function xaireVecxMax(fam) {
  switch (fam) {
    case sym("vec"):
    case sym("i64"):
    case sym("f64"):
    {
      return 33554432n;
    }
    case sym("f32"):
    case sym("i32"):
    {
      return 134217724n;
    }
    default:
    {
      return 268435456n;
    }
  }
}

/** Returns a native-style type name for a value (virtual wrapper or host value) in f64 conversion errors. */
// local
/** @param {unknown} v @param {XaaeMemMap} mem @returns {string} */
function xaireVecxTypeName(v, mem) {
  const vn = xaireVirtualTypeName(v, mem);
  if ((!(vn === null))) {
    return vn;
  } else if ((v === null)) {
    return "nil";
  } else if (al_eq(v, true)) {
    return "bool";
  } else if (symbolp(v)) {
    return "symbol";
  } else if (stringp(v)) {
    return "string";
  } else if (vecp(v)) {
    return "vec";
  } else if (Array.isArray(v)) {
    return "i64-vec";
  } else if ((v instanceof Float64Array)) {
    return "f64-vec";
  } else if ((v instanceof Float32Array)) {
    return "f32-vec";
  } else if ((v instanceof Int32Array)) {
    return "i32-vec";
  } else if ((v instanceof Uint8Array)) {
    return "u8-vec";
  } else if (mapp(v)) {
    return "map";
  } else if (pairp(v)) {
    return "pair";
  } else if (al_truthy(slicep(v))) {
    return "slice";
  } else if (al_truthy(pidp(v))) {
    return "pid";
  } else if (al_truthy(functionp(v))) {
    return "function";
  } else {
    return "object";
  }
}

/** Tail-recursively copies `cnt` boxed vector slots from `src[s-off..]` into unique `dst[d-off..]`. */
// local
/** @param {readonly unknown[]} dst @param {readonly unknown[]} src @param {bigint} sOff @param {bigint} dOff @param {bigint} cnt @unique dst: !vec, -> !vec @returns {readonly unknown[]} */
function xaireVecxCopyVec(dst, src, sOff, dOff, cnt) {
  if ((cnt <= 0n)) {
    return dst;
  } else {
    return xaireVecxCopyVec(vecSet(dst, dOff, al_vec_ref(src, sOff)), src, al_wrap((sOff + 1n)), al_wrap((dOff + 1n)), al_wrap((cnt - 1n)));
  }
}

/** Tail-recursively copies `cnt` i64-vec lanes from `src[s-off..]` into unique `dst[d-off..]`. */
// local
/** @param {bigint[]} dst @param {bigint[]} src @param {bigint} sOff @param {bigint} dOff @param {bigint} cnt @unique dst: !i64-vec, -> !i64-vec @returns {bigint[]} */
function xaireVecxCopyI64(dst, src, sOff, dOff, cnt) {
  if ((cnt <= 0n)) {
    return dst;
  } else {
    return xaireVecxCopyI64(i64VecSet(dst, dOff, al_vec_ref(src, sOff)), src, al_wrap((sOff + 1n)), al_wrap((dOff + 1n)), al_wrap((cnt - 1n)));
  }
}

/** Tail-recursively copies `cnt` f64-vec lanes from `src[s-off..]` into unique `dst[d-off..]`. */
// local
/** @param {Float64Array} dst @param {Float64Array} src @param {bigint} sOff @param {bigint} dOff @param {bigint} cnt @unique dst: !f64-vec, -> !f64-vec @returns {Float64Array} */
function xaireVecxCopyF64(dst, src, sOff, dOff, cnt) {
  if ((cnt <= 0n)) {
    return dst;
  } else {
    return xaireVecxCopyF64(f64VecSet(dst, dOff, al_vec_ref(src, sOff)), src, al_wrap((sOff + 1n)), al_wrap((dOff + 1n)), al_wrap((cnt - 1n)));
  }
}

/** Tail-recursively copies `cnt` f32-vec lanes from `src[s-off..]` into unique `dst[d-off..]`. */
// local
/** @param {Float32Array} dst @param {Float32Array} src @param {bigint} sOff @param {bigint} dOff @param {bigint} cnt @unique dst: !f32-vec, -> !f32-vec @returns {Float32Array} */
function xaireVecxCopyF32(dst, src, sOff, dOff, cnt) {
  if ((cnt <= 0n)) {
    return dst;
  } else {
    return xaireVecxCopyF32(f32VecSet(dst, dOff, al_vec_ref(src, sOff)), src, al_wrap((sOff + 1n)), al_wrap((dOff + 1n)), al_wrap((cnt - 1n)));
  }
}

/** Tail-recursively copies `cnt` i32-vec lanes from `src[s-off..]` into unique `dst[d-off..]`. */
// local
/** @param {Int32Array} dst @param {Int32Array} src @param {bigint} sOff @param {bigint} dOff @param {bigint} cnt @unique dst: !i32-vec, -> !i32-vec @returns {Int32Array} */
function xaireVecxCopyI32(dst, src, sOff, dOff, cnt) {
  if ((cnt <= 0n)) {
    return dst;
  } else {
    return xaireVecxCopyI32(i32VecSet(dst, dOff, al_vec_ref(src, sOff)), src, al_wrap((sOff + 1n)), al_wrap((dOff + 1n)), al_wrap((cnt - 1n)));
  }
}

/** Tail-recursively copies `cnt` u8-vec lanes from `src[s-off..]` into unique `dst[d-off..]`. */
// local
/** @param {Uint8Array} dst @param {Uint8Array} src @param {bigint} sOff @param {bigint} dOff @param {bigint} cnt @unique dst: !u8-vec, -> !u8-vec @returns {Uint8Array} */
function xaireVecxCopyU8(dst, src, sOff, dOff, cnt) {
  if ((cnt <= 0n)) {
    return dst;
  } else {
    return xaireVecxCopyU8(u8VecSet(dst, dOff, al_vec_ref(src, sOff)), src, al_wrap((sOff + 1n)), al_wrap((dOff + 1n)), al_wrap((cnt - 1n)));
  }
}

/** Allocates a fresh vector of `fam` containing `a[0..na)` followed by `b[0..nb)`. */
// local
/** @param {string} fam @param {unknown} a @param {unknown} b @param {bigint} na @param {bigint} nb @returns {unknown} */
function xaireVecxAppendFam(fam, a, b, na, nb) {
  const tot = al_wrap((na + nb));
  switch (fam) {
    case sym("vec"):
    {
      return xaireVecxCopyVec(xaireVecxCopyVec(new Array(al_idx(tot)).fill(null), a, 0n, 0n, na), b, 0n, na, nb);
    }
    case sym("i64"):
    {
      return xaireVecxCopyI64(xaireVecxCopyI64(new Array(al_idx(tot)).fill(0n), a, 0n, 0n, na), b, 0n, na, nb);
    }
    case sym("f64"):
    {
      return xaireVecxCopyF64(xaireVecxCopyF64(new Float64Array(al_idx(tot)).fill(Number(0.0)), a, 0n, 0n, na), b, 0n, na, nb);
    }
    case sym("f32"):
    {
      return xaireVecxCopyF32(xaireVecxCopyF32(new Float32Array(al_idx(tot)).fill(0.0), a, 0n, 0n, na), b, 0n, na, nb);
    }
    case sym("i32"):
    {
      return xaireVecxCopyI32(xaireVecxCopyI32(new Int32Array(al_idx(tot)).fill(Number(0n)), a, 0n, 0n, na), b, 0n, na, nb);
    }
    default:
    {
      return xaireVecxCopyU8(xaireVecxCopyU8(new Uint8Array(al_idx(tot)).fill(Number(0n)), a, 0n, 0n, na), b, 0n, na, nb);
    }
  }
}

/** Allocates a fresh vector of `fam` containing `v[0..n)` followed by validated element `x`. */
// local
/** @param {string} fam @param {unknown} v @param {bigint} n @param {unknown} x @returns {unknown} */
function xaireVecxPushFam(fam, v, n, x) {
  const tot = al_wrap((n + 1n));
  switch (fam) {
    case sym("vec"):
    {
      return vecSet(xaireVecxCopyVec(new Array(al_idx(tot)).fill(null), v, 0n, 0n, n), n, x);
    }
    case sym("i64"):
    {
      return i64VecSet(xaireVecxCopyI64(new Array(al_idx(tot)).fill(0n), v, 0n, 0n, n), n, x);
    }
    case sym("f64"):
    {
      return f64VecSet(xaireVecxCopyF64(new Float64Array(al_idx(tot)).fill(Number(0.0)), v, 0n, 0n, n), n, x);
    }
    case sym("f32"):
    {
      return f32VecSet(xaireVecxCopyF32(new Float32Array(al_idx(tot)).fill(0.0), v, 0n, 0n, n), n, x);
    }
    case sym("i32"):
    {
      return i32VecSet(xaireVecxCopyI32(new Int32Array(al_idx(tot)).fill(Number(0n)), v, 0n, 0n, n), n, x);
    }
    default:
    {
      return u8VecSet(xaireVecxCopyU8(new Uint8Array(al_idx(tot)).fill(Number(0n)), v, 0n, 0n, n), n, x);
    }
  }
}

/** Allocates a fresh vector of `fam` containing the slice `v[lo..lo+cnt)`. */
// local
/** @param {string} fam @param {unknown} v @param {bigint} lo @param {bigint} cnt @returns {unknown} */
function xaireVecxSubFam(fam, v, lo, cnt) {
  switch (fam) {
    case sym("vec"):
    {
      return xaireVecxCopyVec(new Array(al_idx(cnt)).fill(null), v, lo, 0n, cnt);
    }
    case sym("i64"):
    {
      return xaireVecxCopyI64(new Array(al_idx(cnt)).fill(0n), v, lo, 0n, cnt);
    }
    case sym("f64"):
    {
      return xaireVecxCopyF64(new Float64Array(al_idx(cnt)).fill(Number(0.0)), v, lo, 0n, cnt);
    }
    case sym("f32"):
    {
      return xaireVecxCopyF32(new Float32Array(al_idx(cnt)).fill(0.0), v, lo, 0n, cnt);
    }
    case sym("i32"):
    {
      return xaireVecxCopyI32(new Int32Array(al_idx(cnt)).fill(Number(0n)), v, lo, 0n, cnt);
    }
    default:
    {
      return xaireVecxCopyU8(new Uint8Array(al_idx(cnt)).fill(Number(0n)), v, lo, 0n, cnt);
    }
  }
}

/** Validates an element for `vec-push` according to the family's exact `<k>-set` conversion rules. */
// local
/** @param {string} fam @param {unknown} rawX @param {XaaeGenSet} dgen @param {XaaeIntMap} agen @param {XaaeMemMap} mem */
function xaireVecxChkElem(fam, rawX, dgen, agen, mem) {
  if (al_eq(fam, sym("vec"))) {
    return [true, rawX];
  } else {
    return xaireOkStar(
      (x(xairePackedDeref(rawX, dgen, agen, mem)))(),
      (() => {
        switch (fam) {
          case sym("i64"):
          {
            if (((!al_truthy(xaireRawP(x))) &&
              numberp(x) &&
              (!f64p(x)) &&
              (x >= -9223372036854775808n) &&
              (x <= 9223372036854775807n))) {
              return [true, x];
            } else {
              return xaireTrap("type", "Expected integer");
            }
          }
          case sym("f64"):
          {
            if (((!al_truthy(xaireRawP(x))) && (f64p(x) || numberp(x)))) {
              return [true, x];
            } else {
              return xaireTrap("type", ("expected an f64 value, got " + xaireVecxTypeName(x, mem)));
            }
          }
          case sym("f32"):
          {
            if (((!al_truthy(xaireRawP(x))) && (f64p(x) || numberp(x)))) {
              return [true, x];
            } else {
              return xaireTrap("type", "Expected integer");
            }
          }
          case sym("i32"):
          {
            if ((al_truthy(xaireRawP(x)) || (!numberp(x)) || f64p(x))) {
              return xaireTrap("type", "Expected integer");
            } else if (((x < -2147483648n) || (x > 2147483647n))) {
              return xaireTrap("type", "i32 element out of range (expected -2147483648..2147483647)");
            } else {
              return [true, x];
            }
          }
          default:
          {
            if ((al_truthy(xaireRawP(x)) || (!numberp(x)) || f64p(x))) {
              return xaireTrap("type", "Expected integer");
            } else if (((x < 0n) || (x > 255n))) {
              return xaireTrap("type", "u8 element out of range (expected 0..255)");
            } else {
              return [true, x];
            }
          }
        }
      })()
    );
  }
}

/** Requires a tagged 61-bit fixnum index for slicing forms, trapping with Runtime type error otherwise. */
// local
/** @param {unknown} v @param {XaaeGenSet} dgen @param {XaaeIntMap} agen @param {XaaeMemMap} mem */
function xaireVecxReqFx(v, dgen, agen, mem) {
  return xaireOkStar(
    (dv(xairePackedDeref(v, dgen, agen, mem)))(),
    (
      ((!al_truthy(xaireRawP(dv))) && (!f64p(dv)) && al_truthy(xaireFixnumP(dv)))
        ? [true, dv]
        : xaireTrap("type", "Runtime type error")
    )
  );
}

/** Executes `rt_b_vecx_append`: checks arg0 kind, arg1 matching family, and family size limit before copying. */
// local
/** @param {XaaeAnyList} vals @param {XaaeState} st */
function xaireRtVecxAppend(vals, st) {
  return xaireWithRtCtx(
    xaireReqArity(
      2n,
      "rt_b_vecx_append",
      vals,
      xaireOkStar(
        (a(xairePackedDeref(nth(0n, vals), dgen, agen, mem)))(),
        (() => {
          const fa = xaireVecxFam(a);
          if ((fa === null)) {
            return xaireTrap("type", "Runtime type error");
          } else {
            return xaireOkStar(
              (b(xairePackedDeref(nth(1n, vals), dgen, agen, mem)))(),
              (() => {
                const fb = xaireVecxFam(b);
                if ((!(al_eq(fa, fb)))) {
                  return xaireTrap("type", "Runtime type error");
                } else {
                  const na = xaireVecxLen(fa, a);
                  const nb = xaireVecxLen(fa, b);
                  if (((na + nb) > xaireVecxMax(fa))) {
                    return xaireTrap("bounds", "Index out of bounds");
                  } else {
                    return [true, [xaireWrapArena(xaireVecxAppendFam(fa, a, b, na, nb), astk)]];
                  }
                }
              })()
            );
          }
        })()
      )
    )
  );
}

/** Executes `rt_b_vecx_push`: checks arg0 kind, element conversion, and family size limit before copying. */
// local
/** @param {XaaeAnyList} vals @param {XaaeState} st */
function xaireRtVecxPush(vals, st) {
  return xaireWithRtCtx(
    xaireReqArity(
      2n,
      "rt_b_vecx_push",
      vals,
      xaireOkStar(
        (v(xairePackedDeref(nth(0n, vals), dgen, agen, mem)))(),
        (() => {
          const fam = xaireVecxFam(v);
          if ((fam === null)) {
            return xaireTrap("type", "Runtime type error");
          } else {
            return xaireOkStar(
              (x(xaireVecxChkElem(fam, nth(1n, vals), dgen, agen, mem)))(),
              (() => {
                const n = xaireVecxLen(fam, v);
                if (((n + 1n) > xaireVecxMax(fam))) {
                  return xaireTrap("bounds", "Index out of bounds");
                } else {
                  return [true, [xaireWrapArena(xaireVecxPushFam(fam, v, n, x), astk)]];
                }
              })()
            );
          }
        })()
      )
    )
  );
}

/** Executes `rt_b_vecx_sub`: checks arg0 kind, fixnum lo/hi, and 0 <= lo <= hi <= len before copying. */
// local
/** @param {XaaeAnyList} vals @param {XaaeState} st */
function xaireRtVecxSub(vals, st) {
  return xaireWithRtCtx(
    xaireReqArity(
      3n,
      "rt_b_vecx_sub",
      vals,
      xaireOkStar(
        (v(xairePackedDeref(nth(0n, vals), dgen, agen, mem)))(),
        (() => {
          const fam = xaireVecxFam(v);
          if ((fam === null)) {
            return xaireTrap("type", "Runtime type error");
          } else {
            return xaireOkStar(
              (lo(xaireVecxReqFx(nth(1n, vals), dgen, agen, mem)))(hi(xaireVecxReqFx(nth(2n, vals), dgen, agen, mem))),
              (() => {
                const n = xaireVecxLen(fam, v);
                if (((lo < 0n) || (hi < lo) || (hi > n))) {
                  return xaireTrap("bounds", "Index out of bounds");
                } else {
                  return [true, [xaireWrapArena(xaireVecxSubFam(fam, v, lo, al_wrap((hi - lo))), astk)]];
                }
              })()
            );
          }
        })()
      )
    )
  );
}

/** Executes `rt_b_vecx_take` or `rt_b_vecx_drop`: checks arg0 kind, fixnum k, and 0 <= k <= len before slicing. */
// local
/** @param {boolean} isTake @param {string} rname @param {XaaeAnyList} vals @param {XaaeState} st */
function xaireRtVecxTakeDrop(isTake, rname, vals, st) {
  return xaireWithRtCtx(
    xaireReqArity(
      2n,
      rname,
      vals,
      xaireOkStar(
        (v(xairePackedDeref(nth(0n, vals), dgen, agen, mem)))(),
        (() => {
          const fam = xaireVecxFam(v);
          if ((fam === null)) {
            return xaireTrap("type", "Runtime type error");
          } else {
            return xaireOkStar(
              (k(xaireVecxReqFx(nth(1n, vals), dgen, agen, mem)))(),
              (() => {
                const n = xaireVecxLen(fam, v);
                if (((k < 0n) || (k > n))) {
                  return xaireTrap("bounds", "Index out of bounds");
                } else {
                  const lo = (al_truthy(isTake) ? 0n : k);
                  const cnt = (al_truthy(isTake) ? k : al_wrap((n - k)));
                  return [true, [xaireWrapArena(xaireVecxSubFam(fam, v, lo, cnt), astk)]];
                }
              })()
            );
          }
        })()
      )
    )
  );
}

/** Executes `rt_b_vecx_tail`: checks arg0 kind and 1 <= len before returning slice [1, len). */
// local
/** @param {XaaeAnyList} vals @param {XaaeState} st */
function xaireRtVecxTail(vals, st) {
  return xaireWithRtCtx(
    xaireReqArity(
      1n,
      "rt_b_vecx_tail",
      vals,
      xaireOkStar(
        (v(xairePackedDeref(nth(0n, vals), dgen, agen, mem)))(),
        (() => {
          const fam = xaireVecxFam(v);
          if ((fam === null)) {
            return xaireTrap("type", "Runtime type error");
          } else {
            const n = xaireVecxLen(fam, v);
            if ((n < 1n)) {
              return xaireTrap("bounds", "Index out of bounds");
            } else {
              return [true, [xaireWrapArena(xaireVecxSubFam(fam, v, 1n, al_wrap((n - 1n))), astk)]];
            }
          }
        })()
      )
    )
  );
}

/** Dispatches the six Wave-T21 Pillar C vector runtime labels for direct and first-class calls. */
/** @param {string} rname @param {XaaeAnyList} vals @param {XaaeState} st */
function xaireRtVecx(rname, vals, st) {
  switch (rname) {
    case "rt_b_vecx_append":
    {
      return xaireRtVecxAppend(vals, st);
    }
    case "rt_b_vecx_push":
    {
      return xaireRtVecxPush(vals, st);
    }
    case "rt_b_vecx_sub":
    {
      return xaireRtVecxSub(vals, st);
    }
    case "rt_b_vecx_take":
    {
      return xaireRtVecxTakeDrop(true, rname, vals, st);
    }
    case "rt_b_vecx_drop":
    {
      return xaireRtVecxTakeDrop(null, rname, vals, st);
    }
    case "rt_b_vecx_tail":
    {
      return xaireRtVecxTail(vals, st);
    }
    default:
    {
      return xaireTrap("user", ("unknown runtime routine: " + rname));
    }
  }
}

/** Self-test group 20a: six-family value parity, fresh empty results, tailcall.rt, and first-class closures. */
// local
/** @param {XaaeStList} acc @caps (!io !try) @returns {XaaeStList} */
function xaireTests20aValues(acc) {
  const mVec = "(air-module m_t21a\n                   (func tail_wrap ((v val)) -> (val)\n                     (block entry ((v val))\n                       (tailcall.rt (sym rt_b_vecx_tail) v)))\n                   (func xa_main () -> (val)\n                     (block entry ()\n                       (= c1 (h.const 1)) (= c2 (h.const 2)) (= c3 (h.const 3)) (= c4 (h.const 4))\n                       (= c0 (h.const 0))\n                       (= va (call.rt (sym rt_b_vec) c1 c2))\n                       (= vb (call.rt (sym rt_b_vec) c3))\n                       (= ap (call.rt (sym rt_b_vecx_append) va vb))\n                       (= pu (call.rt (sym rt_b_vecx_push) ap c4))\n                       (= su (call.rt (sym rt_b_vecx_sub) pu c1 c3))\n                       (= tk (call.rt (sym rt_b_vecx_take) pu c2))\n                       (= dr (call.rt (sym rt_b_vecx_drop) pu c2))\n                       (= tl (call tail_wrap pu))\n                       (= e1 (call.rt (sym rt_b_vecx_sub) va c0 c0))\n                       (= e2 (call.rt (sym rt_b_vecx_sub) va c0 c0))\n                       (= clo_ap (h.clo.new __xa_b_vec-append))\n                       (= ap2 (call.clo clo_ap va vb))\n                       (= clo_pu (h.clo.new vec-push))\n                       (= pu2 (call.clo clo_pu ap2 c4))\n                       (= clo_eq (h.clo.new __xa_b_eq))\n                       (= fresh (call.clo clo_eq e1 e2))\n                       (= r (call.rt (sym rt_b_vec) ap pu su tk dr tl pu2 fresh))\n                       (ret r))))";
  const mPackedOk = "(air-module m_t21b\n                         (func xa_main () -> (val)\n                           (block entry ()\n                             (= c0 (h.const 0)) (= c1 (h.const 1)) (= c2 (h.const 2))\n                             (= c10 (h.const 10)) (= c20 (h.const 20)) (= c255 (h.const 255))\n                             (= f1 (call.rt (sym rt_b_f64) c1)) (= f2 (call.rt (sym rt_b_f64) c2))\n                             (= i64a (call.rt (sym rt_b_i64_vec_make) c1 c10))\n                             (= i64p (call.rt (sym rt_b_vecx_push) i64a c20))\n                             (= i64t (call.rt (sym rt_b_vecx_tail) i64p))\n                             (= f64a (call.rt (sym rt_b_f64_vec_make) c1 f1))\n                             (= f64b (call.rt (sym rt_b_vecx_append) f64a f64a))\n                             (= f64p (call.rt (sym rt_b_vecx_push) f64b f2))\n                             (= f32a (call.rt (sym rt_b_f32_vec_make) c1 f1))\n                             (= f32p (call.rt (sym rt_b_vecx_push) f32a f2))\n                             (= i32a (call.rt (sym rt_b_i32_vec_make) c1 c10))\n                             (= i32p (call.rt (sym rt_b_vecx_push) i32a c20))\n                             (= u8a (call.rt (sym rt_b_u8_vec_make) c1 c10))\n                             (= u8p (call.rt (sym rt_b_vecx_push) u8a c255))\n                             (= clo_tk (h.clo.new __xa_b_vec-take))\n                             (= u8tk (call.clo clo_tk u8p c1))\n                             (= clo_dr (h.clo.new __xa_b_vec-drop))\n                             (= u8dr (call.clo clo_dr u8p c1))\n                             (= clo_su (h.clo.new __xa_b_vec-sub))\n                             (= i32su (call.clo clo_su i32p c1 c2))\n                             (= clo_tl (h.clo.new __xa_b_vec-tail))\n                             (= f32tl (call.clo clo_tl f32p))\n                             (= i64_v (call.rt (sym rt_b_i64_vec_ref) i64t c0))\n                             (= f64_v (call.rt (sym rt_b_f64_vec_ref) f64p c2))\n                             (= f32_v (call.rt (sym rt_b_f32_vec_ref) f32tl c0))\n                             (= i32_v (call.rt (sym rt_b_i32_vec_ref) i32su c0))\n                             (= u8_0 (call.rt (sym rt_b_u8_vec_ref) u8tk c0))\n                             (= u8_1 (call.rt (sym rt_b_u8_vec_ref) u8dr c0))\n                             (= r (call.rt (sym rt_b_vec) i64_v f64_v f32_v i32_v u8_0 u8_1))\n                             (ret r))))";
  const __th_1 = acc;
  const __th_2 = xaireStCheck(
    "65a.t21c_vecx_vec_ops_and_fresh",
    mVec,
    "xa_main",
    null,
    20000n,
    null,
    sym("done"),
    "#(#(1 2 3) #(1 2 3 4) #(2 3) #(1 2) #(3 4) #(2 3 4) #(1 2 3 4) nil)",
    __th_1
  );
  return xaireStCheck(
    "65b.t21c_vecx_packed_six_families",
    mPackedOk,
    "xa_main",
    null,
    20000n,
    null,
    sym("done"),
    "#(20 2.0 2.0 20 10 255)",
    __th_2
  );
}

/** Self-test group 20b: exact signed 64-bit i64-vec lane bounds and all five error precedence levels. */
// local
/** @param {XaaeStList} acc @caps (!io !try) @returns {XaaeStList} */
function xaireTests20bSigned64AndErrors(acc) {
  const mS64 = "(air-module m_t21c\n                   (func th_hi () -> (val)\n                     (block entry ()\n                       (= c0 (h.const 0)) (= iv (call.rt (sym rt_b_i64_vec_make) c0 c0))\n                       (= hi (call.rt (sym rt_b_string_to_number) (str \"9223372036854775808\")))\n                       (= r (call.rt (sym rt_b_vecx_push) iv hi)) (ret r)))\n                   (func th_lo () -> (val)\n                     (block entry ()\n                       (= c0 (h.const 0)) (= iv (call.rt (sym rt_b_i64_vec_make) c0 c0))\n                       (= lo (call.rt (sym rt_b_string_to_number) (str \"-9223372036854775809\")))\n                       (= r (call.rt (sym rt_b_vecx_push) iv lo)) (ret r)))\n                   (func xa_main () -> (val)\n                     (block entry ()\n                       (= c0 (h.const 0)) (= c1 (h.const 1))\n                       (= iv0 (call.rt (sym rt_b_i64_vec_make) c0 c0))\n                       (= mx (call.rt (sym rt_b_string_to_number) (str \"9223372036854775807\")))\n                       (= mn (call.rt (sym rt_b_string_to_number) (str \"-9223372036854775808\")))\n                       (= iv1 (call.rt (sym rt_b_vecx_push) iv0 mx))\n                       (= iv2 (call.rt (sym rt_b_vecx_push) iv1 mn))\n                       (= v0 (call.rt (sym rt_b_i64_vec_ref) iv2 c0))\n                       (= v1 (call.rt (sym rt_b_i64_vec_ref) iv2 c1))\n                       (= c_hi (h.clo.new th_hi)) (= e_hi (call.rt (sym rt_b_xa_try) c_hi))\n                       (= c_lo (h.clo.new th_lo)) (= e_lo (call.rt (sym rt_b_xa_try) c_lo))\n                       (= r (call.rt (sym rt_b_vec) v0 v1 e_hi e_lo))\n                       (ret r))))";
  const mPrec = "(air-module m_t21d\n                    (func th_kind () -> (val)\n                      (block entry () (= c1 (h.const 1)) (= r (call.rt (sym rt_b_vecx_append) c1 c1)) (ret r)))\n                    (func th_fam () -> (val)\n                      (block entry ()\n                        (= c0 (h.const 0))\n                        (= v (call.rt (sym rt_b_vec)))\n                        (= iv (call.rt (sym rt_b_i64_vec_make) c0 c0))\n                        (= r (call.rt (sym rt_b_vecx_append) v iv)) (ret r)))\n                    (func th_sub_prec () -> (val)\n                      (block entry ()\n                        (= c1 (h.const 1)) (= cm1 (h.const -1)) (= s (h.const (str \"bad\")))\n                        (= v (call.rt (sym rt_b_vec) c1))\n                        (= r (call.rt (sym rt_b_vecx_sub) v cm1 s)) (ret r)))\n                    (func th_take_big () -> (val)\n                      (block entry ()\n                        (= c1 (h.const 1)) (= v (call.rt (sym rt_b_vec) c1))\n                        (= big (call.rt (sym rt_b_string_to_number) (str \"1152921504606846976\")))\n                        (= r (call.rt (sym rt_b_vecx_take) v big)) (ret r)))\n                    (func th_oob () -> (val)\n                      (block entry ()\n                        (= c1 (h.const 1)) (= cm1 (h.const -1))\n                        (= v (call.rt (sym rt_b_vec) c1))\n                        (= r (call.rt (sym rt_b_vecx_sub) v cm1 c1)) (ret r)))\n                    (func th_tail_empty () -> (val)\n                      (block entry ()\n                        (= v (call.rt (sym rt_b_vec)))\n                        (= r (call.rt (sym rt_b_vecx_tail) v)) (ret r)))\n                    (func th_u8_rng () -> (val)\n                      (block entry ()\n                        (= c0 (h.const 0)) (= c256 (h.const 256))\n                        (= v (call.rt (sym rt_b_u8_vec_make) c0 c0))\n                        (= r (call.rt (sym rt_b_vecx_push) v c256)) (ret r)))\n                    (func th_i32_rng () -> (val)\n                      (block entry ()\n                        (= c0 (h.const 0))\n                        (= big (call.rt (sym rt_b_string_to_number) (str \"2147483648\")))\n                        (= v (call.rt (sym rt_b_i32_vec_make) c0 c0))\n                        (= r (call.rt (sym rt_b_vecx_push) v big)) (ret r)))\n                    (func th_f64_conv () -> (val)\n                      (block entry ()\n                        (= c0 (h.const 0)) (= f0 (call.rt (sym rt_b_f64) c0))\n                        (= v (call.rt (sym rt_b_f64_vec_make) c0 f0))\n                        (= s (h.const (str \"no\")))\n                        (= r (call.rt (sym rt_b_vecx_push) v s)) (ret r)))\n                    (func th_f32_conv () -> (val)\n                      (block entry ()\n                        (= c0 (h.const 0)) (= f0 (call.rt (sym rt_b_f64) c0))\n                        (= v (call.rt (sym rt_b_f32_vec_make) c0 f0))\n                        (= s (h.const (str \"no\")))\n                        (= r (call.rt (sym rt_b_vecx_push) v s)) (ret r)))\n                    (func xa_main () -> (val)\n                      (block entry ()\n                        (= t0 (h.clo.new th_kind)) (= r0 (call.rt (sym rt_b_xa_try) t0))\n                        (= t1 (h.clo.new th_fam)) (= r1 (call.rt (sym rt_b_xa_try) t1))\n                        (= t2 (h.clo.new th_sub_prec)) (= r2 (call.rt (sym rt_b_xa_try) t2))\n                        (= t3 (h.clo.new th_take_big)) (= r3 (call.rt (sym rt_b_xa_try) t3))\n                        (= t4 (h.clo.new th_oob)) (= r4 (call.rt (sym rt_b_xa_try) t4))\n                        (= t5 (h.clo.new th_tail_empty)) (= r5 (call.rt (sym rt_b_xa_try) t5))\n                        (= t6 (h.clo.new th_u8_rng)) (= r6 (call.rt (sym rt_b_xa_try) t6))\n                        (= t7 (h.clo.new th_i32_rng)) (= r7 (call.rt (sym rt_b_xa_try) t7))\n                        (= t8 (h.clo.new th_f64_conv)) (= r8 (call.rt (sym rt_b_xa_try) t8))\n                        (= t9 (h.clo.new th_f32_conv)) (= r9 (call.rt (sym rt_b_xa_try) t9))\n                        (= out (call.rt (sym rt_b_vec) r0 r1 r2 r3 r4 r5 r6 r7 r8 r9))\n                        (ret out))))";
  const __th_1 = acc;
  const __th_2 = xaireStCheck(
    "65c.t21c_vecx_signed64_exact",
    mS64,
    "xa_main",
    null,
    20000n,
    null,
    sym("done"),
    "#(9223372036854775807 -9223372036854775808 #(err \"Expected integer\") #(err \"Expected integer\"))",
    __th_1
  );
  return xaireStCheck(
    "65d.t21c_vecx_error_precedence",
    mPrec,
    "xa_main",
    null,
    30000n,
    null,
    sym("done"),
    "#(#(err \"Runtime type error\") #(err \"Runtime type error\") #(err \"Runtime type error\") #(err \"Runtime type error\") #(err \"Index out of bounds\") #(err \"Index out of bounds\") #(err \"u8 element out of range (expected 0..255)\") #(err \"i32 element out of range (expected -2147483648..2147483647)\") #(err \"expected an f64 value, got string\") #(err \"Expected integer\"))",
    __th_2
  );
}

/** Runs the Wave-T21 Pillar C AIR-eval self-test group (part 20). */
/** @param {XaaeStList} acc @caps (!io !try) @returns {XaaeStList} */
function xaireTests20T21(acc) {
  const __th_1 = acc;
  const __th_2 = xaireTests20aValues(__th_1);
  return xaireTests20bSigned64AndErrors(__th_2);
}

