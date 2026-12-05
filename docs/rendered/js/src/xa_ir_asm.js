// [Alien pure view (js) | 411 fns, 0 structs | 0 effectful]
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
function al_div(a, b) { // integers (BigInt): floored division (rounds toward -infinity); f64: true division; mixing is an error
  if (typeof a === "bigint" && typeof b === "bigint") {
    if (b === 0n) throw new Error("division by zero");
    const q = a / b; return (a % b !== 0n && (a < 0n) !== (b < 0n)) ? q - 1n : q;
  }
  if (typeof a === "number" && typeof b === "number") return a / b;
  throw new TypeError("Cannot mix integer and float operands");
}
function al_mod(a, b) { // integer floored modulo: result has the sign of b
  if (typeof a !== "bigint" || typeof b !== "bigint") throw new TypeError("mod expects integer operands");
  if (b === 0n) throw new Error("division by zero");
  const m = a % b;
  return (m !== 0n && (m < 0n) !== (b < 0n)) ? m + b : m;
}
const al_wrap = (x) => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

/** List of string chunks, label names, or mnemonics used across IR and assembler passes. */
/** @typedef {readonly string[]} XaIrStrList */

/** List of fixnum integers used for register indices, opcodes, and packed byte chunks. */
/** @typedef {readonly bigint[]} XaIrIntList */

/** Pair of strings for two-part assembler and label records. */
/** @typedef {[string, string]} XaIrStrPair */

/** Pair of fixnum integers for offset/size and code/data records. */
/** @typedef {[bigint, bigint]} XaIrIntPair */

/** String-to-integer map alias for assembler label and symbol tables. */
/** @typedef {ReadonlyMap<string, bigint>} XaIrIdMap */

/** String membership set alias for assembler label and routine tables. */
/** @typedef {ReadonlyMap<string, boolean>} XaIrStrSet */

/** Concatenate three strings using Stage-0-safe fixed-arity cat. */
/** @param {string} s1 @param {string} s2 @param {string} s3 @returns {string} */
function xaCat3(s1, s2, s3) {
  return (s1 + s2 + s3);
}

/** Concatenate four strings without variadic cat overhead in Stage-0. */
/** @param {string} s1 @param {string} s2 @param {string} s3 @param {string} s4 @returns {string} */
function xaCat4(s1, s2, s3, s4) {
  return (s1 + (s2 + s3 + s4));
}

/** Concatenate five strings via nested fixed-arity cat calls for Stage-0 compatibility. */
/** @param {string} s1 @param {string} s2 @param {string} s3 @param {string} s4 @param {string} s5 @returns {string} */
function xaCat5(s1, s2, s3, s4, s5) {
  return (s1 + xaCat4(s2, s3, s4, s5));
}

/** Pairwise-merge adjacent strings in one O(n) pass so tree-joining avoids quadratic copying. */
/** @param {XaIrStrList} xs @param {XaIrStrList} acc @returns {XaIrStrList} */
function xaJoinPass(xs, acc) {
  if ((xs === null)) {
    return reverse(acc);
  } else if ((tail(xs) === null)) {
    return reverse(cons(head(xs), acc));
  } else {
    const merged = (head(xs) + nth(1n, xs));
    return xaJoinPass(tail(tail(xs)), cons(merged, acc));
  }
}

/** Concatenate a list of string chunks in O(n log n) via repeated pairwise merges. */
/** @param {XaIrStrList} xs @returns {string} */
function xaJoinChunks(xs) {
  if ((xs === null)) {
    return "";
  } else if ((tail(xs) === null)) {
    return head(xs);
  } else {
    return xaJoinChunks(xaJoinPass(xs, null));
  }
}

/** Reverse an accumulated string-chunk list and join it via balanced pairwise concatenation. */
/** @param {XaIrStrList} revxs @returns {string} */
function xaJoinRev(revxs) {
  return xaJoinChunks(reverse(revxs));
}

/** Prepend two cells at a time so the native compiler can combine their allocation checks. */
// local
function xaRevPrependPairs(xs, acc) {
  if (pairp(xs)) {
    const rest = tail(xs);
    if (pairp(rest)) {
      return xaRevPrependPairs(tail(rest), cons(head(rest), cons(head(xs), acc)));
    } else if ((rest === null)) {
      return cons(head(xs), acc);
    } else {
      throw new Error("Expected a proper list");
    }
  } else if ((xs === null)) {
    return acc;
  } else {
    throw new Error("Expected a proper list");
  }
}

/** Reverse-prepend without copying the destination tail. An empty tail needs only the native reverse. */
/** @param {readonly unknown[]} xs */
function xaRevPrepend(xs, acc) {
  if ((acc === null)) {
    return reverse(xs);
  } else {
    return xaRevPrependPairs(xs, acc);
  }
}

/** Append two lists, copying only the first rather than building and then copying its reversal. */
/** @param {readonly unknown[]} xs @param {readonly unknown[]} ys @returns {readonly unknown[]} */
function xaAppendFast(xs, ys) {
  return append(xs, ys);
}

/** Count a proper compiler list using the native unrolled list traversal. */
/** @param {readonly unknown[]} xs @returns {bigint} */
function xaListLen(xs) {
  return al_len(xs);
}

/** Abort compilation with an explicit diagnostic when an unknown x86-64 IR mnemonic is encountered. */
/** @param {string} op @returns {bigint} */
function xaOpIdBad(op) {
  throw new Error(("Unknown IR opcode: " + op));
}

/** Map 'a'-prefixed x86-64 IR mnemonics (add/and/adc/ascii/align/SSE add) to dense integer opcode IDs. */
/** @param {string} op @returns {bigint} */
function xaOpIdA(op) {
  if (al_equal(op, "add-ri")) {
    return 11n;
  } else if (al_equal(op, "add-rr")) {
    return 23n;
  } else if (al_equal(op, "and-ri")) {
    return 31n;
  } else if (al_equal(op, "and-rr")) {
    return 26n;
  } else if (al_equal(op, "adc-rr")) {
    return 29n;
  } else if (al_equal(op, "ascii")) {
    return 48n;
  } else if (al_equal(op, "align8")) {
    return 50n;
  } else if (al_equal(op, "align16")) {
    return 51n;
  } else if (al_equal(op, "addsd-xx")) {
    return 86n;
  } else if (al_equal(op, "addpd-xx")) {
    return 99n;
  } else if (al_equal(op, "addss-xx")) {
    return 118n;
  } else if (al_equal(op, "addps-xx")) {
    return 169n;
  } else {
    return xaOpIdBad(op);
  }
}

/** Map 'c'-prefixed x86-64 IR mnemonics (cmp/call/cpuid/cqo/cmovcc/FP conversions) to opcode IDs. */
/** @param {string} op @returns {bigint} */
function xaOpIdC(op) {
  if (al_equal(op, "cmp-ri")) {
    return 10n;
  } else if (al_equal(op, "cmp-rr")) {
    return 22n;
  } else if (al_equal(op, "call")) {
    return 9n;
  } else if (al_equal(op, "call-r")) {
    return 59n;
  } else if (al_equal(op, "cpuid")) {
    return 103n;
  } else if (al_equal(op, "cqo")) {
    return 52n;
  } else if (al_equal(op, "cmovcc")) {
    return 76n;
  } else if (al_equal(op, "cvtsi2sd-xr")) {
    return 92n;
  } else if (al_equal(op, "cvttsd2si-rx")) {
    return 93n;
  } else if (al_equal(op, "cvtss2sd-xx")) {
    return 116n;
  } else if (al_equal(op, "cvtsd2ss-xx")) {
    return 117n;
  } else {
    return xaOpIdBad(op);
  }
}

/** Map the primary 'm'-prefixed x86-64 IR mov/movzx mnemonics to dense integer opcode IDs. */
/** @param {string} op @returns {bigint} */
function xaOpIdM(op) {
  if (al_equal(op, "mov-rr")) {
    return 1n;
  } else if (al_equal(op, "mov-rm")) {
    return 2n;
  } else if (al_equal(op, "mov-mr")) {
    return 3n;
  } else if (al_equal(op, "mov-ri")) {
    return 4n;
  } else if (al_equal(op, "mov-rrip")) {
    return 16n;
  } else if (al_equal(op, "mov-ripr")) {
    return 17n;
  } else if (al_equal(op, "mov-mr8")) {
    return 39n;
  } else if (al_equal(op, "movzx-rm8")) {
    return 38n;
  } else if (al_equal(op, "movzx-rx8")) {
    return 40n;
  } else if (al_equal(op, "mov-xr8")) {
    return 41n;
  } else if (al_equal(op, "mov-rx32")) {
    return 42n;
  } else {
    return xaOpIdM2(op);
  }
}

/** Map extended 'm'-prefixed IR mnemonics (indexed/32-bit/16-bit/TLS/SSE/mul) to opcode IDs. */
/** @param {string} op @returns {bigint} */
function xaOpIdM2(op) {
  if (al_equal(op, "mov-xr32")) {
    return 43n;
  } else if (al_equal(op, "mov-rx64")) {
    return 44n;
  } else if (al_equal(op, "mov-xr64")) {
    return 45n;
  } else if (al_equal(op, "mov-rr32")) {
    return 56n;
  } else if (al_equal(op, "mov-rgs")) {
    return 70n;
  } else if (al_equal(op, "mov-gsr")) {
    return 71n;
  } else if (al_equal(op, "mul-r")) {
    return 63n;
  } else if (al_equal(op, "movq-xr")) {
    return 79n;
  } else if (al_equal(op, "movq-rx")) {
    return 80n;
  } else if (al_equal(op, "movdqu-xm")) {
    return 81n;
  } else if (al_equal(op, "mulsd-xx")) {
    return 88n;
  } else if (al_equal(op, "mulpd-xx")) {
    return 100n;
  } else if (al_equal(op, "movsd-xx")) {
    return 94n;
  } else if (al_equal(op, "movsd-xm")) {
    return 95n;
  } else if (al_equal(op, "movsd-mx")) {
    return 96n;
  } else if (al_equal(op, "movupd-xm")) {
    return 97n;
  } else if (al_equal(op, "movupd-mx")) {
    return 98n;
  } else if (al_equal(op, "movss-xm")) {
    return 114n;
  } else if (al_equal(op, "movss-mx")) {
    return 115n;
  } else if (al_equal(op, "mulss-xx")) {
    return 119n;
  } else if (al_equal(op, "mulps-xx")) {
    return 170n;
  } else if (al_equal(op, "movsxd-rx32")) {
    return 120n;
  } else if (al_equal(op, "mov-rm32")) {
    return 135n;
  } else if (al_equal(op, "mov-mr32")) {
    return 136n;
  } else if (al_equal(op, "movzx-rb")) {
    return 141n;
  } else if (al_equal(op, "mov-mi64")) {
    return 142n;
  } else if (al_equal(op, "movsx-rm16")) {
    return 143n;
  } else if (al_equal(op, "mov-mr16")) {
    return 144n;
  } else if (al_equal(op, "movsx-rr")) {
    return 145n;
  } else if (al_equal(op, "mov-gsi64")) {
    return 150n;
  } else if (al_equal(op, "movdqu-mx")) {
    return 151n;
  } else if (al_equal(op, "movdqa-xx")) {
    return 152n;
  } else {
    return xaOpIdBad(op);
  }
}

/** Map 'p'-prefixed IR mnemonics (push/pop/popcnt/pause/SSE/SSSE3 packed ops) to dense opcode IDs. */
/** @param {string} op @returns {bigint} */
function xaOpIdP(op) {
  if (al_equal(op, "push")) {
    return 18n;
  } else if (al_equal(op, "pop")) {
    return 19n;
  } else if (al_equal(op, "push-i")) {
    return 20n;
  } else if (al_equal(op, "popcnt-rr")) {
    return 69n;
  } else if (al_equal(op, "pause")) {
    return 75n;
  } else if (al_equal(op, "pcmpeqb-xx")) {
    return 82n;
  } else if (al_equal(op, "por-xx")) {
    return 83n;
  } else if (al_equal(op, "pmovmskb-rx")) {
    return 84n;
  } else if (al_equal(op, "punpcklqdq-xx")) {
    return 85n;
  } else if (al_equal(op, "punpckhqdq-xx")) {
    return 153n;
  } else if (al_equal(op, "paddd-xx")) {
    return 154n;
  } else if (al_equal(op, "paddb-xx")) {
    return 179n;
  } else if (al_equal(op, "pshufd-xxi")) {
    return 155n;
  } else if (al_equal(op, "pshufb-xx")) {
    return 156n;
  } else if (al_equal(op, "palignr-xxi")) {
    return 157n;
  } else if (al_equal(op, "pxor-xx")) {
    return 168n;
  } else {
    return xaOpIdBad(op);
  }
}

/** Map 's'-prefixed IR mnemonics (sub/sbb/shifts/syscall/SSE scalar/setcc/SHA-NI) to opcode IDs. */
/** @param {string} op @returns {bigint} */
function xaOpIdS(op) {
  if (al_equal(op, "sub-ri")) {
    return 12n;
  } else if (al_equal(op, "sub-rr")) {
    return 24n;
  } else if (al_equal(op, "sbb-rr")) {
    return 30n;
  } else if (al_equal(op, "shl-ri")) {
    return 34n;
  } else if (al_equal(op, "shr-ri")) {
    return 35n;
  } else if (al_equal(op, "sar-ri")) {
    return 36n;
  } else if (al_equal(op, "syscall")) {
    return 53n;
  } else if (al_equal(op, "shl-rcl")) {
    return 57n;
  } else if (al_equal(op, "shr-rcl")) {
    return 58n;
  } else if (al_equal(op, "sar-rcl")) {
    return 67n;
  } else if (al_equal(op, "subsd-xx")) {
    return 87n;
  } else if (al_equal(op, "sqrtsd-xx")) {
    return 90n;
  } else if (al_equal(op, "setcc")) {
    return 140n;
  } else if (al_equal(op, "sha256rnds2-xx")) {
    return 158n;
  } else if (al_equal(op, "sha256msg1-xx")) {
    return 159n;
  } else if (al_equal(op, "sha256msg2-xx")) {
    return 160n;
  } else {
    return xaOpIdBad(op);
  }
}

/** Map primary AVX/AVX2/FMA 'v'-prefixed f64 and vzeroupper IR mnemonics to opcode IDs. */
/** @param {string} op @returns {bigint} */
function xaOpIdV(op) {
  if (al_equal(op, "vzeroupper")) {
    return 105n;
  } else if (al_equal(op, "vmovupd-ym")) {
    return 106n;
  } else if (al_equal(op, "vmovupd-my")) {
    return 107n;
  } else if (al_equal(op, "vaddpd-yyy")) {
    return 108n;
  } else if (al_equal(op, "vmulpd-yyy")) {
    return 109n;
  } else if (al_equal(op, "vfmadd231pd-yyy")) {
    return 110n;
  } else if (al_equal(op, "vfmadd231sd-xxx")) {
    return 161n;
  } else if (al_equal(op, "vbroadcastsd-ym")) {
    return 111n;
  } else if (al_equal(op, "vextractf128-xyi")) {
    return 112n;
  } else if (al_equal(op, "vpxor-yyy")) {
    return 113n;
  } else {
    return xaOpIdV2(op);
  }
}

/** Map secondary AVX/AVX2/FMA 'v'-prefixed f32 and packed-integer IR mnemonics to opcode IDs. */
/** @param {string} op @returns {bigint} */
function xaOpIdV2(op) {
  if (al_equal(op, "vmovups-ym")) {
    return 121n;
  } else if (al_equal(op, "vmovups-my")) {
    return 122n;
  } else if (al_equal(op, "vaddps-yyy")) {
    return 123n;
  } else if (al_equal(op, "vmulps-yyy")) {
    return 124n;
  } else if (al_equal(op, "vfmadd231ps-yyy")) {
    return 125n;
  } else if (al_equal(op, "vfmadd231ss-xxx")) {
    return 162n;
  } else if (al_equal(op, "vbroadcastss-ym")) {
    return 126n;
  } else if (al_equal(op, "vmovdqu-ym")) {
    return 127n;
  } else if (al_equal(op, "vmovdqu-my")) {
    return 128n;
  } else if (al_equal(op, "vpaddd-yyy")) {
    return 129n;
  } else if (al_equal(op, "vpmulld-yyy")) {
    return 130n;
  } else if (al_equal(op, "vpcmpeqb-yyy")) {
    return 131n;
  } else if (al_equal(op, "vpmovmskb-ry")) {
    return 132n;
  } else if (al_equal(op, "vpbroadcastb-yx")) {
    return 133n;
  } else if (al_equal(op, "vcvtps2pd-ym")) {
    return 134n;
  } else if (al_equal(op, "vmovapd-yy")) {
    return 164n;
  } else if (al_equal(op, "vbroadcastsd-yx")) {
    return 165n;
  } else if (al_equal(op, "vbroadcastss-yx")) {
    return 166n;
  } else if (al_equal(op, "vcvtps2pd-yx")) {
    return 167n;
  } else if (al_equal(op, "vpmovsxdq-ym")) {
    return 171n;
  } else if (al_equal(op, "vpaddq-yyy")) {
    return 172n;
  } else if (al_equal(op, "vpmovsxdq-yx")) {
    return 173n;
  } else if (al_equal(op, "vpor-yyy")) {
    return 174n;
  } else if (al_equal(op, "vfmadd213pd-yyy")) {
    return 175n;
  } else if (al_equal(op, "vfmadd213ps-yyy")) {
    return 176n;
  } else {
    return xaOpIdBad(op);
  }
}

/** Dispatch an IR mnemonic string (or passthrough integer ID) by first byte to its numeric opcode. */
/** @returns {bigint} */
function xaOpId(op) {
  if (numberp(op)) {
    return op;
  } else if ((al_len(op) === 0n)) {
    throw new Error("Empty IR opcode");
  } else {
    switch (al_at(op, 0n)) {
      case 97n:
      {
        return xaOpIdA(op);
      }
      case 98n:
      {
        if (al_equal(op, "bsf-rr")) {
          return 78n;
        } else if (al_equal(op, "bsr-rr")) {
          return 139n;
        } else if (al_equal(op, "bswap32")) {
          return 138n;
        } else {
          return xaOpIdBad(op);
        }
      }
      case 99n:
      {
        return xaOpIdC(op);
      }
      case 100n:
      {
        if (al_equal(op, "div-r")) {
          return 65n;
        } else if (al_equal(op, "divsd-xx")) {
          return 89n;
        } else {
          return xaOpIdBad(op);
        }
      }
      case 105n:
      {
        if (al_equal(op, "imul-rr")) {
          return 37n;
        } else if (al_equal(op, "imul-r")) {
          return 64n;
        } else if (al_equal(op, "idiv-r")) {
          return 66n;
        } else if (al_equal(op, "imul-rri")) {
          return 77n;
        } else {
          return xaOpIdBad(op);
        }
      }
      case 106n:
      {
        if (al_equal(op, "jcc")) {
          return 5n;
        } else if (al_equal(op, "jcc-s")) {
          return 6n;
        } else if (al_equal(op, "jmp")) {
          return 7n;
        } else if (al_equal(op, "jmp-s")) {
          return 8n;
        } else if (al_equal(op, "jmp-r")) {
          return 60n;
        } else {
          return xaOpIdBad(op);
        }
      }
      case 108n:
      {
        if (al_equal(op, "label")) {
          return 0n;
        } else if (al_equal(op, "lea-rm")) {
          return 14n;
        } else if (al_equal(op, "lea-rip")) {
          return 15n;
        } else if (al_equal(op, "lea-sib")) {
          return 148n;
        } else if (al_equal(op, "lock-xadd-mr")) {
          return 72n;
        } else if (al_equal(op, "lock-xchg-mr")) {
          return 73n;
        } else if (al_equal(op, "lock-cmpxchg-mr")) {
          return 74n;
        } else {
          return xaOpIdBad(op);
        }
      }
      case 109n:
      {
        return xaOpIdM(op);
      }
      case 110n:
      {
        if (al_equal(op, "neg-r")) {
          return 61n;
        } else if (al_equal(op, "not-r")) {
          return 62n;
        } else {
          return xaOpIdBad(op);
        }
      }
      case 111n:
      {
        if (al_equal(op, "or-rr")) {
          return 25n;
        } else if (al_equal(op, "or-ri")) {
          return 32n;
        } else {
          return xaOpIdBad(op);
        }
      }
      case 112n:
      {
        return xaOpIdP(op);
      }
      case 113n:
      {
        if (al_equal(op, "quad-data")) {
          return 46n;
        } else if (al_equal(op, "quad-label")) {
          return 47n;
        } else {
          return xaOpIdBad(op);
        }
      }
      case 114n:
      {
        if (al_equal(op, "ret")) {
          return 21n;
        } else if (al_equal(op, "rep-movsb")) {
          return 54n;
        } else if (al_equal(op, "rep-movsq")) {
          return 55n;
        } else if (al_equal(op, "rdtsc")) {
          return 68n;
        } else if (al_equal(op, "ror-ri32")) {
          return 137n;
        } else if (al_equal(op, "rdgsbase")) {
          return 177n;
        } else {
          return xaOpIdBad(op);
        }
      }
      case 115n:
      {
        return xaOpIdS(op);
      }
      case 116n:
      {
        if (al_equal(op, "test-ri")) {
          return 13n;
        } else if (al_equal(op, "test-rr")) {
          return 28n;
        } else {
          return xaOpIdBad(op);
        }
      }
      case 117n:
      {
        if (al_equal(op, "ucomisd-xx")) {
          return 91n;
        } else if (al_equal(op, "unpcklpd-xx")) {
          return 101n;
        } else if (al_equal(op, "unpckhpd-xx")) {
          return 102n;
        } else {
          return xaOpIdBad(op);
        }
      }
      case 118n:
      {
        return xaOpIdV(op);
      }
      case 119n:
      {
        if (al_equal(op, "wrgsbase")) {
          return 178n;
        } else {
          return xaOpIdBad(op);
        }
      }
      case 120n:
      {
        if (al_equal(op, "xor-rr")) {
          return 27n;
        } else if (al_equal(op, "xor-rr32")) {
          return 163n;
        } else if (al_equal(op, "xor-ri")) {
          return 33n;
        } else if (al_equal(op, "xgetbv")) {
          return 104n;
        } else {
          return xaOpIdBad(op);
        }
      }
      case 122n:
      {
        if (al_equal(op, "zero-bytes")) {
          return 49n;
        } else {
          return xaOpIdBad(op);
        }
      }
      default:
      {
        return xaOpIdBad(op);
      }
    }
  }
}

/** Tail-recursively convert any string-head IR instructions into dense numeric-opcode form. */
function xaNormInstsLoop(xs, acc) {
  if ((xs === null)) {
    return reverse(acc);
  } else {
    const ins = head(xs);
    const op = head(ins);
    if (numberp(op)) {
      return xaNormInstsLoop(tail(xs), cons(ins, acc));
    } else {
      const nins = cons(xaOpId(op), tail(ins));
      return xaNormInstsLoop(tail(xs), cons(nins, acc));
    }
  }
}

/** Fast-path scan checking whether an instruction list still contains string mnemonics needing normalization. */
function xaHasStrOpP(xs) {
  if ((xs === null)) {
    return null;
  } else if ((numberp(head(head(xs))) === null)) {
    return true;
  } else {
    return xaHasStrOpP(tail(xs));
  }
}

/** Normalize an IR stream to numeric opcodes only if any string mnemonics are present. */
function xaNormInsts(xs) {
  if ((xaHasStrOpP(xs) === null)) {
    return xs;
  } else {
    return xaNormInstsLoop(xs, null);
  }
}

/** Prepend a zero-operand x86-64 IR instruction onto a reverse instruction accumulator. */
function xaOp0(op, acc) {
  return cons([xaOpId(op)], acc);
}

/** Prepend a one-operand x86-64 IR instruction onto a reverse instruction accumulator. */
function xaOp1(op, x, acc) {
  return cons([xaOpId(op), x], acc);
}

/** Prepend a two-operand x86-64 IR instruction onto a reverse instruction accumulator. */
function xaOp2(op, x, y, acc) {
  return cons([xaOpId(op), x, y], acc);
}

/** Prepend a three-operand x86-64 IR instruction onto a reverse instruction accumulator. */
function xaOp3(op, x, y, z, acc) {
  return cons([xaOpId(op), x, y, z], acc);
}

/** Detect symbols with the 'xa-' prefix so xa-asm/xa-emit pass helper calls through unchanged. */
function xaAsmIsXaSymP(s) {
  if ((symbolp(s) === null)) {
    return null;
  } else {
    const st = stringDowncase(al_str(s));
    return (al_bool((al_len(st) >= 3n)) && al_equal(al_sub(st, 0n, 3n), "xa-"));
  }
}

/** Reject nested xa-asm/xa-emit/xa-cmod-upd/xa-fnctx-upd macros inside instruction pipelines. */
function xaAsmForbidNestedP(s) {
  if ((symbolp(s) === null)) {
    return null;
  } else {
    const st = stringDowncase(al_str(s));
    return (
      al_equal(st, "xa-asm") ||
      (al_equal(st, "xa-emit") || (al_equal(st, "xa-cmod-upd") || al_equal(st, "xa-fnctx-upd")))
    );
  }
}

/** Verify an S-expression operand list is nil-terminated before macro-expanding IR steps. */
function xaAsmProperListP(xs) {
  if ((xs === null)) {
    return true;
  } else if (pairp(xs)) {
    return xaAsmProperListP(tail(xs));
  } else {
    return null;
  }
}

/** Lower one xa-asm step into a threaded xa-op0..3 call or pass through a valid xa-* helper. */
function xaAsmStep(op) {
  if ((symbolp(op) && (!(op === null)) && (!(al_eq(op, true))))) {
    if (al_truthy(xaAsmForbidNestedP(op))) {
      throw new Error(("xa-asm: nested macro step not allowed: " + al_str(op)));
    } else {
      return op;
    }
  } else if ((pairp(op) && al_truthy(xaAsmIsXaSymP(head(op))))) {
    if (al_truthy(xaAsmForbidNestedP(head(op)))) {
      throw new Error(("xa-asm: nested macro step not allowed: " + al_str(head(op))));
    } else {
      return op;
    }
  } else if ((pairp(op) && symbolp(head(op)) && al_truthy(xaAsmProperListP(tail(op))))) {
    const mn = stringDowncase(al_str(head(op)));
    const id = xaOpId(mn);
    const args = tail(op);
    const n = xaListLen(args);
    if (al_equal(n, 0n)) {
      return [sym("xa-op0"), id];
    } else if (al_equal(n, 1n)) {
      return [sym("xa-op1"), id, nth(0n, args)];
    } else if (al_equal(n, 2n)) {
      return [sym("xa-op2"), id, nth(0n, args), nth(1n, args)];
    } else if (al_equal(n, 3n)) {
      return [sym("xa-op3"), id, nth(0n, args), nth(1n, args), nth(2n, args)];
    } else {
      throw new Error(("xa-asm: invalid operand count for " + mn));
    }
  } else {
    throw new Error("xa-asm: invalid instruction form");
  }
}

/** Tail-recursively expand every step in an xa-asm body into a list of ->> pipeline forms. */
function xaAsmStepsLoop(ops, acc) {
  if ((ops === null)) {
    return reverse(acc);
  } else {
    return xaAsmStepsLoop(tail(ops), cons(xaAsmStep(head(ops)), acc));
  }
}

/** Compile-time macro threading x86-64 IR instructions onto a reverse accumulator via ->>. */
// macro
function xaAsm(acc, ...ops) {
  return cons(sym("->>"), cons(acc, xaAsmStepsLoop(ops, null)));
}

/** Lower one xa-emit step into an xa-cmod-emit call or pass through a valid xa-* module helper. */
function xaEmitStep(op) {
  if ((symbolp(op) && (!(op === null)) && (!(al_eq(op, true))))) {
    if (al_truthy(xaAsmForbidNestedP(op))) {
      throw new Error(("xa-emit: nested macro step not allowed: " + al_str(op)));
    } else {
      return op;
    }
  } else if ((pairp(op) && al_truthy(xaAsmIsXaSymP(head(op))))) {
    if (al_truthy(xaAsmForbidNestedP(head(op)))) {
      throw new Error(("xa-emit: nested macro step not allowed: " + al_str(head(op))));
    } else {
      return op;
    }
  } else if ((pairp(op) && symbolp(head(op)) && al_truthy(xaAsmProperListP(tail(op))))) {
    const mn = stringDowncase(al_str(head(op)));
    const id = xaOpId(mn);
    const args = tail(op);
    const n = xaListLen(args);
    if ((n > 4n)) {
      throw new Error(("xa-emit: invalid operand count for " + mn));
    } else {
      return [sym("xa-cmod-emit"), cons(sym("list"), cons(id, args))];
    }
  } else {
    throw new Error("xa-emit: invalid instruction form");
  }
}

/** Tail-recursively expand every step in an xa-emit body into a list of ->> pipeline forms. */
function xaEmitStepsLoop(ops, acc) {
  if ((ops === null)) {
    return reverse(acc);
  } else {
    return xaEmitStepsLoop(tail(ops), cons(xaEmitStep(head(ops)), acc));
  }
}

/** Compile-time macro threading x86-64 IR instructions directly onto a compiler module state via ->>. */
// macro
function xaEmit(mod, ...ops) {
  return cons(sym("->>"), cons(mod, xaEmitStepsLoop(ops, null)));
}

/** Linear membership test over small keyword, register, and label lists. */
/** @template A @param {A} x @param {readonly A[]} xs @returns {boolean} */
function xaSysMemq(x, xs) {
  if ((xs === null)) {
    return null;
  } else if (al_equal(head(xs), x)) {
    return true;
  } else {
    return xaSysMemq(x, tail(xs));
  }
}

/** Emit cnt pushes of rax (= tag 7 nil) to zero-initialize large GC root frames. */
function xaRtProLoop(cnt, acc) {
  if ((cnt <= 0n)) {
    return acc;
  } else {
    const buf = xaAsm(acc, push(0n));
    return xaRtProLoop((cnt - 1n), buf);
  }
}

/** Emit cnt compact push-imm 7 instructions to initialize small GC root slots to nil. */
function xaRtProPush7Loop(cnt, acc) {
  if ((cnt <= 0n)) {
    return acc;
  } else {
    const buf = xaAsm(acc, pushI(7n));
    return xaRtProPush7Loop((cnt - 1n), buf);
  }
}

/** Initialize extra GC-traced stack frame slots with tagged nil (7) using inline pushes or rax. */
function xaRtProSlots(extra, acc) {
  if ((extra <= 0n)) {
    return acc;
  } else if ((extra <= 4n)) {
    return xaRtProPush7Loop(extra, acc);
  } else {
    const buf = xaAsm(acc, movRi(0n, 7n));
    return xaRtProLoop(extra, buf);
  }
}

/**
 * Emit the standard Alien runtime GC-scannable frame prologue: push rbp, nslots tag, rbx/r14/r15, nil slots, and raw scratch.
 * A frame needing more GC slots than the walkers scan fails the compile (`xa-frame-slots-check`).
 */
function xaRtProWith(nslots, rawb, acc) {
  const _n = xaFrameSlotsCheck(nslots);
  const buf = xaAsm(acc, push(5n));
  const buf_2 = xaAsm(buf, movRr(5n, 4n));
  const buf_3 = xaAsm(buf_2, pushI(nslots));
  const buf_4 = xaAsm(buf_3, push(3n));
  const buf_5 = xaAsm(buf_4, push(14n));
  const buf_6 = xaAsm(buf_5, push(15n));
  const extra = (nslots - 3n);
  const buf_7 = xaRtProSlots(extra, buf_6);
  if ((rawb > 0n)) {
    return xaAsm(buf_7, subRi(4n, rawb));
  } else {
    return buf_7;
  }
}

/** Emit the standard Alien runtime frame epilogue restoring r15/r14/rbx/rsp/rbp and returning. */
function xaRtEpiOnto(acc) {
  return xaAsm(acc, movRm(15n, 5n, -32n), movRm(14n, 5n, -24n), movRm(3n, 5n, -16n), movRr(4n, 5n), pop(5n), ret());
}

/**
 * Emit a NUL-terminated 8-byte-aligned C string literal into .data under label lbl (shared by the
 * portable-runtime and AIR XAO data emitters).
 */
function xaRtDataCstr(lbl, text, acc) {
  return xaAsm(acc, label(lbl), ascii(text), zeroBytes(1n), align8());
}

/** Emit a labeled 64-bit integer scalar word into .data. */
function xaRtDataQ(lbl, val, acc) {
  const buf = xaAsm(acc, label(lbl));
  return xaAsm(buf, quadData(val));
}

/**
 * Convert a 0-based local frame slot index to its negative rbp byte offset below the saved prologue registers
 * (shared by the buffer-based init/quote emitters).
 */
/** @param {bigint} slot @returns {bigint} */
function xaSlotOff(slot) {
  const s8 = (slot * 8n);
  return (-40n - s8);
}

/**
 * Largest GC slot count a counted frame may declare in its `[fp-8]` header: the runtime GC stack walkers scan a frame
 * only while that header is below 65536, so the slots of a larger frame would never be traced or updated.
 */
/** @returns {bigint} */
function xaFrameMaxSlots() {
  return 65535n;
}

/**
 * Return `nslots` when a counted frame of that many GC slots stays within `xa-frame-max-slots`; otherwise fail the
 * compile, since the GC would silently skip the whole frame and leave its objects stale after the first collection.
 */
/** @param {bigint} nslots @returns {bigint} */
function xaFrameSlotsCheck(nslots) {
  if ((nslots > xaFrameMaxSlots())) {
    throw new Error(("Frame error: a counted GC frame needs " + (al_str(nslots) + " slots, above the 65535 the GC stack walkers scan (nest quoted literals less deeply or split the function)")));
  } else {
    return nslots;
  }
}

/**
 * Highest init-frame GC slot a quoted `#(...)` literal may stage its elements in for one `rt_b_vec` call (16 KiB of
 * slots, half the 4096-slot sandbox frame cap). A literal whose `n` staging slots would end past it is built in place in
 * a heap vector instead (one slot), which keeps every startup init frame small and far below `xa-frame-max-slots`
 * however wide its quoted vectors are.
 */
/** @returns {bigint} */
function xaInitQvecSlotBudget() {
  return 2048n;
}

/**
 * True when a quoted vector literal of `n` elements whose staging slots start at init-frame slot `slot` evaluates its
 * elements into consecutive GC slots for `rt_b_vec`; nil selects the in-place build (`rt_w2p_alloc_vec_nil`, then one
 * `rt_rem_slot` barrier store per element). Every x86-64 and AArch64 quote emitter and slot counter uses this test.
 */
/** @param {bigint} slot @param {bigint} n @returns {boolean} */
function xaInitQvecStagedP(slot, n) {
  return al_bool((al_wrap((slot + n)) <= xaInitQvecSlotBudget()));
}

/**
 * Emits one static 40-byte first-class builtin closure descriptor (header 10272, entry label, arity, nenv=0, self=nil),
 * self-aligned to 8 bytes: its tagged value is address + 4, so an odd start after an unaligned record reads as tag 5.
 */
function xaRtDataBclo(clbl, flbl, arity, acc) {
  return xaAsm(acc, align8(), label(clbl), quadData(10272n), quadLabel(flbl), quadData(arity), quadData(0n), quadData(7n));
}

/** Pack an even-length list of 32-bit unsigned constants into little-endian 64-bit .data quad words. */
function xaRtActEmitU32sOnto(xs, acc) {
  if ((xs === null)) {
    return acc;
  } else {
    const w0 = head(xs);
    const w1 = nth(1n, xs);
    const q = ((w1 * 4294967296n) + w0);
    return xaRtActEmitU32sOnto(tail(tail(xs)), xaAsm(acc, quadData(q)));
  }
}

/** Return the 64 FIPS 180-4 SHA-256 round constants K[0..63]. */
function xaRtActShaKList() {
  return [
    1116352408n,
    1899447441n,
    3049323471n,
    3921009573n,
    961987163n,
    1508970993n,
    2453635748n,
    2870763221n,
    3624381080n,
    310598401n,
    607225278n,
    1426881987n,
    1925078388n,
    2162078206n,
    2614888103n,
    3248222580n,
    3835390401n,
    4022224774n,
    264347078n,
    604807628n,
    770255983n,
    1249150122n,
    1555081692n,
    1996064986n,
    2554220882n,
    2821834349n,
    2952996808n,
    3210313671n,
    3336571891n,
    3584528711n,
    113926993n,
    338241895n,
    666307205n,
    773529912n,
    1294757372n,
    1396182291n,
    1695183700n,
    1986661051n,
    2177026350n,
    2456956037n,
    2730485921n,
    2820302411n,
    3259730800n,
    3345764771n,
    3516065817n,
    3600352804n,
    4094571909n,
    275423344n,
    430227734n,
    506948616n,
    659060556n,
    883997877n,
    958139571n,
    1322822218n,
    1537002063n,
    1747873779n,
    1955562222n,
    2024104815n,
    2227730452n,
    2361852424n,
    2428436474n,
    2756734187n,
    3204031479n,
    3329325298n
  ];
}

/**
 * Emit one 4-round Intel SHA-NI group g (0..15) with interleaved message schedule expansion.
 * Expects rsi=block64, r8=&K32[0], xmm1=STATE0[A,B,E,F], xmm2=STATE1[C,D,G,H], xmm8=SHUF_MASK.
 */
function xaRtActEmitShaniGroupOnto(g, acc) {
  const m0 = (3n + (g & 3n));
  const m1 = (3n + ((g + 1n) & 3n));
  const m3 = (3n + ((g + 3n) & 3n));
  const koff = (g * 16n);
  const a1 = ((g < 4n) ? xaAsm(acc, movdquXm(m0, 6n, koff), pshufbXx(m0, 8n)) : acc);
  const a2 = xaAsm(a1, movdquXm(0n, 8n, koff), padddXx(0n, m0), sha256rnds2Xx(2n, 1n));
  const a3 = (
    ((g >= 3n) && (g <= 14n))
      ? xaAsm(a2, movdqaXx(7n, m0), palignrXxi(7n, m3, 4n), padddXx(m1, 7n), sha256msg2Xx(m1, m0))
      : a2
  );
  const a4 = xaAsm(a3, pshufdXxi(0n, 0n, 14n), sha256rnds2Xx(1n, 2n));
  if (((g >= 1n) && (g <= 12n))) {
    return xaAsm(a4, sha256msg1Xx(m3, m0));
  } else {
    return a4;
  }
}

/** Tail-recursively emit all 16 4-round SHA-NI groups (rounds 0..63). */
function xaRtActEmitShaniGroupsLoop(g, acc) {
  if ((g >= 16n)) {
    return acc;
  } else {
    return xaRtActEmitShaniGroupsLoop((g + 1n), xaRtActEmitShaniGroupOnto(g, acc));
  }
}

/**
 * Emit the shared 64-round SHA-NI block compression core (saves initial STATE0/STATE1 in xmm9/xmm10 and adds back).
 * Preserves all GPRs and xmm8; clobbers xmm0, xmm3..7, xmm9..10 and updates xmm1/xmm2 in place.
 */
function xaRtActEmitShani64roundsOnto(acc) {
  const __th_1 = xaAsm(acc, movdqaXx(9n, 1n), movdqaXx(10n, 2n));
  const __th_2 = xaRtActEmitShaniGroupsLoop(0n, __th_1);
  const __th_3 = xaOp2("paddd-xx", 1n, 9n, __th_2);
  return xaOp2("paddd-xx", 2n, 10n, __th_3);
}

/** Compare two equal-length strings right-to-left so label suffixes (e.g. .L123) diverge immediately. */
/** @param {string} s1 @param {string} s2 @param {bigint} idx @returns {bigint} */
function xaStrCmpRev(s1, s2, idx) {
  if ((idx < 0n)) {
    return 0n;
  } else {
    const c1 = al_at(s1, idx);
    const c2 = al_at(s2, idx);
    if ((c1 < c2)) {
      return -1n;
    } else if ((c1 > c2)) {
      return 1n;
    } else {
      return xaStrCmpRev(s1, s2, al_wrap((idx - 1n)));
    }
  }
}

/** Fast length-first, reverse-byte string comparator providing a total order for AVL symbol trees. */
/** @param {string} s1 @param {string} s2 @returns {bigint} */
function xaStrCmp(s1, s2) {
  if (al_equal(s1, s2)) {
    return 0n;
  } else {
    const l1 = al_len(s1);
    const l2 = al_len(s2);
    if ((l1 < l2)) {
      return -1n;
    } else if ((l1 > l2)) {
      return 1n;
    } else {
      return xaStrCmpRev(s1, s2, al_wrap((l1 - 1n)));
    }
  }
}

/** Return the greater of two numbers (used for AVL subtree height maintenance). */
function xaMax2(x, y) {
  if ((x > y)) {
    return x;
  } else {
    return y;
  }
}

/** Insert or update a key-value entry in an immutable Stage-0 AVL map. */
function xaAvlPut(k, v, tr) {
  return mapPut(((tr === null) ? new Map() : tr), k, v);
}

/** Look up a string key in an AVL tree, returning (t . val) if present or nil if absent. */
function xaAvlGet(k, tr) {
  if ((tr === null)) {
    return null;
  } else {
    const v = tr.get(k);
    if ((v === null)) {
      if (tr.has(k)) {
        return cons(true, null);
      } else {
        return null;
      }
    } else {
      return cons(true, v);
    }
  }
}

/** Look up a key in a hash-map symbol table, returning (t . val) to disambiguate stored nil from absent. */
function xaSbGet(s, sb) {
  if ((sb === null)) {
    return null;
  } else {
    const v = sb.get(s);
    if ((v === null)) {
      if (sb.has(s)) {
        return cons(true, null);
      } else {
        return null;
      }
    } else {
      return cons(true, v);
    }
  }
}

/** Insert or update a key in a hash-map symbol table, lazily allocating the map when nil. */
function xaSbPut(s, v, sb) {
  return mapPut(((sb === null) ? new Map() : sb), s, v);
}

/**
 * Non-consing lookup: returns the stored value directly (nil if absent).
 * ONLY use on maps whose stored values are never nil (else absent vs nil is ambiguous).
 */
function xaSbGetVal(s, sb) {
  if ((sb === null)) {
    return null;
  } else {
    return sb.get(s);
  }
}

/** Non-consing membership test. */
function xaSbHasP(s, sb) {
  if ((sb === null)) {
    return null;
  } else {
    return al_bool(sb.has(s));
  }
}

/** Record a label's address/entry in the assembler label map, lazily creating the map if nil. */
function xaLblPut(lbl, v, ltbl) {
  return mapPut(((ltbl === null) ? new Map() : ltbl), lbl, v);
}

/** Map x86-64 GPR number 0..15 to its 64-bit Intel/GAS register name (rax..r15). */
/** @param {bigint} r @returns {string} */
function xaRegName(r) {
  switch (r) {
    case 0n:
    {
      return "rax";
    }
    case 1n:
    {
      return "rcx";
    }
    case 2n:
    {
      return "rdx";
    }
    case 3n:
    {
      return "rbx";
    }
    case 4n:
    {
      return "rsp";
    }
    case 5n:
    {
      return "rbp";
    }
    case 6n:
    {
      return "rsi";
    }
    case 7n:
    {
      return "rdi";
    }
    case 8n:
    {
      return "r8";
    }
    case 9n:
    {
      return "r9";
    }
    case 10n:
    {
      return "r10";
    }
    case 11n:
    {
      return "r11";
    }
    case 12n:
    {
      return "r12";
    }
    case 13n:
    {
      return "r13";
    }
    case 14n:
    {
      return "r14";
    }
    default:
    {
      return "r15";
    }
  }
}

/** Map x86-64 GPR number 0..15 to its low 8-bit register name (al..r15b). */
/** @param {bigint} r @returns {string} */
function xaReg8Name(r) {
  switch (r) {
    case 0n:
    {
      return "al";
    }
    case 1n:
    {
      return "cl";
    }
    case 2n:
    {
      return "dl";
    }
    case 3n:
    {
      return "bl";
    }
    case 4n:
    {
      return "spl";
    }
    case 5n:
    {
      return "bpl";
    }
    case 6n:
    {
      return "sil";
    }
    case 7n:
    {
      return "dil";
    }
    case 8n:
    {
      return "r8b";
    }
    case 9n:
    {
      return "r9b";
    }
    case 10n:
    {
      return "r10b";
    }
    case 11n:
    {
      return "r11b";
    }
    case 12n:
    {
      return "r12b";
    }
    case 13n:
    {
      return "r13b";
    }
    case 14n:
    {
      return "r14b";
    }
    default:
    {
      return "r15b";
    }
  }
}

/** Map x86-64 GPR number 0..15 to its 32-bit register name (eax..r15d). */
/** @param {bigint} r @returns {string} */
function xaReg32Name(r) {
  switch (r) {
    case 0n:
    {
      return "eax";
    }
    case 1n:
    {
      return "ecx";
    }
    case 2n:
    {
      return "edx";
    }
    case 3n:
    {
      return "ebx";
    }
    case 4n:
    {
      return "esp";
    }
    case 5n:
    {
      return "ebp";
    }
    case 6n:
    {
      return "esi";
    }
    case 7n:
    {
      return "edi";
    }
    case 8n:
    {
      return "r8d";
    }
    case 9n:
    {
      return "r9d";
    }
    case 10n:
    {
      return "r10d";
    }
    case 11n:
    {
      return "r11d";
    }
    case 12n:
    {
      return "r12d";
    }
    case 13n:
    {
      return "r13d";
    }
    case 14n:
    {
      return "r14d";
    }
    default:
    {
      return "r15d";
    }
  }
}

/** Map x86-64 GPR number 0..15 to its 16-bit register name (ax..r15w). */
/** @param {bigint} r @returns {string} */
function xaReg16Name(r) {
  switch (r) {
    case 0n:
    {
      return "ax";
    }
    case 1n:
    {
      return "cx";
    }
    case 2n:
    {
      return "dx";
    }
    case 3n:
    {
      return "bx";
    }
    case 4n:
    {
      return "sp";
    }
    case 5n:
    {
      return "bp";
    }
    case 6n:
    {
      return "si";
    }
    case 7n:
    {
      return "di";
    }
    case 8n:
    {
      return "r8w";
    }
    case 9n:
    {
      return "r9w";
    }
    case 10n:
    {
      return "r10w";
    }
    case 11n:
    {
      return "r11w";
    }
    case 12n:
    {
      return "r12w";
    }
    case 13n:
    {
      return "r13w";
    }
    case 14n:
    {
      return "r14w";
    }
    default:
    {
      return "r15w";
    }
  }
}

/** Format an XMM vector register index as its Intel/GAS name (xmm0..xmm15). */
/** @param {bigint} r @returns {string} */
function xaXmmName(r) {
  return ("xmm" + al_str(r));
}

/** Format a YMM AVX register index as its Intel/GAS name (ymm0..ymm15). */
/** @param {bigint} r @returns {string} */
function xaYmmName(r) {
  return ("ymm" + al_str(r));
}

/** Map a condition-code mnemonic string (o/b/e/l/g/...) to its 4-bit x86-64 opcode nibble 0..15. */
/** @param {string} cc @returns {bigint} */
function xaCcCode(cc) {
  if ((al_len(cc) === 0n)) {
    return 15n;
  } else {
    switch (al_at(cc, 0n)) {
      case 110n:
      {
        if (al_equal(cc, "ne")) {
          return 5n;
        } else if (al_equal(cc, "no")) {
          return 1n;
        } else if (al_equal(cc, "ns")) {
          return 9n;
        } else {
          return 15n;
        }
      }
      case 101n:
      {
        if (al_equal(cc, "e")) {
          return 4n;
        } else {
          return 15n;
        }
      }
      case 108n:
      {
        if (al_equal(cc, "l")) {
          return 12n;
        } else if (al_equal(cc, "le")) {
          return 14n;
        } else {
          return 15n;
        }
      }
      case 103n:
      {
        if (al_equal(cc, "ge")) {
          return 13n;
        } else {
          return 15n;
        }
      }
      case 97n:
      {
        if (al_equal(cc, "a")) {
          return 7n;
        } else if (al_equal(cc, "ae")) {
          return 3n;
        } else {
          return 15n;
        }
      }
      case 98n:
      {
        if (al_equal(cc, "b")) {
          return 2n;
        } else if (al_equal(cc, "be")) {
          return 6n;
        } else {
          return 15n;
        }
      }
      case 111n:
      {
        if (al_equal(cc, "o")) {
          return 0n;
        } else {
          return 15n;
        }
      }
      case 115n:
      {
        if (al_equal(cc, "s")) {
          return 8n;
        } else {
          return 15n;
        }
      }
      default:
      {
        return 15n;
      }
    }
  }
}

/** Format the low 8 bits of an integer as a two-character lowercase hex string via table slice. */
/** @param {bigint} b @returns {string} */
function xaHexByte(b) {
  const u = (b & 255n);
  const off = al_wrap((u << 1n));
  return al_sub("000102030405060708090a0b0c0d0e0f101112131415161718191a1b1c1d1e1f202122232425262728292a2b2c2d2e2f303132333435363738393a3b3c3d3e3f404142434445464748494a4b4c4d4e4f505152535455565758595a5b5c5d5e5f606162636465666768696a6b6c6d6e6f707172737475767778797a7b7c7d7e7f808182838485868788898a8b8c8d8e8f909192939495969798999a9b9c9d9e9fa0a1a2a3a4a5a6a7a8a9aaabacadaeafb0b1b2b3b4b5b6b7b8b9babbbcbdbebfc0c1c2c3c4c5c6c7c8c9cacbcccdcecfd0d1d2d3d4d5d6d7d8d9dadbdcdddedfe0e1e2e3e4e5e6e7e8e9eaebecedeeeff0f1f2f3f4f5f6f7f8f9fafbfcfdfeff", off, al_wrap((off + 2n)));
}

/** Build a hex string of cnt zero bytes using 8-byte chunks for fast padding. */
/** @param {bigint} cnt @param {XaIrStrList} acc @returns {string} */
function xaHexZerosLoop(cnt, acc) {
  if ((cnt <= 0n)) {
    return xaJoinRev(acc);
  } else if ((cnt >= 8n)) {
    return xaHexZerosLoop(al_wrap((cnt - 8n)), cons("0000000000000000", acc));
  } else {
    return xaHexZerosLoop(al_wrap((cnt - 1n)), cons("00", acc));
  }
}

/** Tail-recursively hex-encode bytes of an ASCII/raw string slice into a chunk accumulator. */
/** @param {string} s @param {bigint} idx @param {bigint} lim @param {XaIrStrList} acc @returns {string} */
function xaHexStrLoop(s, idx, lim, acc) {
  if ((idx >= lim)) {
    return xaJoinRev(acc);
  } else {
    const cc = al_at(s, idx);
    return xaHexStrLoop(s, al_wrap((idx + 1n)), lim, cons(xaHexByte(cc), acc));
  }
}

/** Encode a raw byte string into lowercase hex for ELF hex output. */
/** @param {string} s @returns {string} */
function xaHexAscii(s) {
  return xaHexStrLoop(s, 0n, al_len(s), null);
}

/** Pack 1 machine-code byte into a tagged fixnum chunk (byte count 1 in bits 56..63). */
/** @param {bigint} b0 @returns {bigint} */
function xaPk1(b0) {
  return (72057594037927936n | (b0 & 255n));
}

/** Pack 2 machine-code bytes little-endian into a single fixnum chunk (length 2 in high byte). */
/** @param {bigint} b0 @param {bigint} b1 @returns {bigint} */
function xaPk2(b0, b1) {
  return (144115188075855872n | ((b0 & 255n) | al_wrap(((b1 & 255n) << 8n))));
}

/** Pack 3 machine-code bytes little-endian into a single fixnum chunk (length 3 in high byte). */
/** @param {bigint} b0 @param {bigint} b1 @param {bigint} b2 @returns {bigint} */
function xaPk3(b0, b1, b2) {
  return (216172782113783808n | ((b0 & 255n) | (al_wrap(((b1 & 255n) << 8n)) | al_wrap(((b2 & 255n) << 16n)))));
}

/** Pack 4 machine-code bytes little-endian into a single fixnum chunk (length 4 in high byte). */
/** @param {bigint} b0 @param {bigint} b1 @param {bigint} b2 @param {bigint} b3 @returns {bigint} */
function xaPk4(b0, b1, b2, b3) {
  return (288230376151711744n | ((b0 & 255n) | (al_wrap(((b1 & 255n) << 8n)) | (al_wrap(((b2 & 255n) << 16n)) | al_wrap(((b3 & 255n) << 24n))))));
}

/** Pack 5 machine-code bytes little-endian into a single fixnum chunk (length 5 in high byte). */
/** @param {bigint} b0 @param {bigint} b1 @param {bigint} b2 @param {bigint} b3 @param {bigint} b4 @returns {bigint} */
function xaPk5(b0, b1, b2, b3, b4) {
  return (360287970189639680n | ((b0 & 255n) | (al_wrap(((b1 & 255n) << 8n)) | (al_wrap(((b2 & 255n) << 16n)) | (al_wrap(((b3 & 255n) << 24n)) | al_wrap(((b4 & 255n) << 32n)))))));
}

/** Pack 6 machine-code bytes little-endian into a single fixnum chunk (length 6 in high byte). */
/** @param {bigint} b0 @param {bigint} b1 @param {bigint} b2 @param {bigint} b3 @param {bigint} b4 @param {bigint} b5 @returns {bigint} */
function xaPk6(b0, b1, b2, b3, b4, b5) {
  return (432345564227567616n | ((b0 & 255n) | (al_wrap(((b1 & 255n) << 8n)) | (al_wrap(((b2 & 255n) << 16n)) | (al_wrap(((b3 & 255n) << 24n)) | (al_wrap(((b4 & 255n) << 32n)) | al_wrap(((b5 & 255n) << 40n))))))));
}

/** Pack a little-endian 32-bit word into a 4-byte fixnum chunk (length 4 in bits 56..63). */
/** @param {bigint} n @returns {bigint} */
function xaPkU32(n) {
  return (288230376151711744n | (n & 4294967295n));
}

/** Pack 1 prefix/opcode byte followed by a little-endian 32-bit word into a 5-byte fixnum chunk. */
/** @param {bigint} b0 @param {bigint} n @returns {bigint} */
function xaPk1U32(b0, n) {
  return (360287970189639680n | ((b0 & 255n) | al_wrap(((n & 4294967295n) << 8n))));
}

/** Pack 2 prefix/opcode bytes followed by a little-endian 32-bit word into a 6-byte fixnum chunk. */
/** @param {bigint} b0 @param {bigint} b1 @param {bigint} n @returns {bigint} */
function xaPk2U32(b0, b1, n) {
  return (432345564227567616n | ((b0 & 255n) | (al_wrap(((b1 & 255n) << 8n)) | al_wrap(((n & 4294967295n) << 16n)))));
}

/** Pack 3 prefix/opcode/ModRM bytes followed by a little-endian 32-bit word into a 7-byte fixnum chunk. */
/** @param {bigint} b0 @param {bigint} b1 @param {bigint} b2 @param {bigint} n @returns {bigint} */
function xaPk3U32(b0, b1, b2, n) {
  return (504403158265495552n | ((b0 & 255n) | (al_wrap(((b1 & 255n) << 8n)) | (al_wrap(((b2 & 255n) << 16n)) | al_wrap(((n & 4294967295n) << 24n))))));
}

/** Emit a 64-bit little-endian integer as two 4-byte packed chunks onto the raw byte stream. */
function xaPushU64Raw(n, acc) {
  if (((n >= 0n) && (n <= 1152921504606846975n))) {
    const lo = (n & 4294967295n);
    const hi = (n >> 32n);
    return cons(xaPkU32(hi), cons(xaPkU32(lo), acc));
  } else {
    const lo = al_mod(n, 4294967296n);
    const diff = (n - lo);
    const q = al_div(diff, 4294967296n);
    const hi = al_mod(q, 4294967296n);
    const a1 = cons(xaPkU32(lo), acc);
    return cons(xaPkU32(hi), a1);
  }
}

/**
 * Emit cnt bytes of NOP alignment padding as few instructions using pre-packed 1..7-byte fixnum chunks: the
 * recommended multi-byte forms 0F 1F /0 (3..7 bytes) and 90 / 90 90 for 1..2, so fall-through paths decode fast.
 */
function xaPushNopsRaw(cnt, acc) {
  if ((cnt <= 0n)) {
    return acc;
  } else if ((cnt >= 7n)) {
    return xaPushNopsRaw(al_wrap((cnt - 7n)), cons(504403158273892111n, acc));
  } else {
    switch (cnt) {
      case 6n:
      {
        return cons(432345565370453862n, acc);
      }
      case 5n:
      {
        return cons(360287970194104079n, acc);
      }
      case 4n:
      {
        return cons(288230376155913999n, acc);
      }
      case 3n:
      {
        return cons(216172782113791759n, acc);
      }
      case 2n:
      {
        return cons(144115188075892880n, acc);
      }
      default:
      {
        return cons(72057594037928080n, acc);
      }
    }
  }
}

/** Test whether an integer fits in unsigned 32-bit range [0, 2^32 - 1] (enables shorter mov r32, imm32). */
function xaU32Fits(n) {
  return (al_bool((n >= 0n)) && al_bool((n <= 4294967295n)));
}

/** Test whether an integer fits in signed 32-bit range [-2^31, 2^31 - 1]. */
function xaI32Fits(n) {
  return (al_bool((n >= -2147483648n)) && al_bool((n <= 2147483647n)));
}

/** Assert that a displacement, immediate, or branch offset fits in signed 32-bit range. */
function xaChkI32(n, ctx) {
  if (al_truthy(xaI32Fits(n))) {
    return n;
  } else {
    throw new Error(("32-bit immediate/disp/rel out of range: " + ctx));
  }
}

/** Verifies a signed 32-bit relocation fits in `i32`, formatting the label name only on overflow to keep the hot path allocation-free. */
// local
/** @param {bigint} n */
function xaChkI32Lbl(n, lbl) {
  if (((n >= -2147483648n) && (n <= 2147483647n))) {
    return n;
  } else {
    throw new Error(("32-bit immediate/disp/rel out of range: " + xaGasLbl(lbl)));
  }
}

/** Test whether a displacement, immediate, or short-branch offset fits in signed 8-bit [-128, 127]. */
/** @param {bigint} n @returns {boolean} */
function xaI8Fits(n) {
  return (al_bool((n >= -128n)) && al_bool((n <= 127n)));
}

/** Return 1 if register index is extended (r8..r15 / xmm8..xmm15), else 0 for REX/VEX encoding. */
/** @param {bigint} r @returns {bigint} */
function xaRegHi(r) {
  if ((r >= 8n)) {
    return 1n;
  } else {
    return 0n;
  }
}

/** Extract the low 3-bit hardware register encoding field (0..7). */
/** @param {bigint} r @returns {bigint} */
function xaRegLo(r) {
  return (r & 7n);
}

/** Compose an x86-64 REX prefix byte (0x40 | W<<3 | R<<2 | X<<1 | B). */
/** @param {bigint} w @param {bigint} r @param {bigint} x @param {bigint} b @returns {bigint} */
function xaRex(w, r, x, b) {
  return (64n | (al_wrap((w << 3n)) | (al_wrap((r << 2n)) | (al_wrap((x << 1n)) | b))));
}

/** Encodes a 64-bit x86-64 REX.W (`0x48`) prefix byte with `R` and `B` high-register bits and `X=0`. */
/** @param {bigint} rhi @param {bigint} bhi @returns {bigint} */
function xaRexW1(rhi, bhi) {
  return (72n | (al_wrap((rhi << 2n)) | bhi));
}

/** Encodes an x86-64 REX prefix byte with configurable `W`, `R`, and `B` bits and `X=0`. */
/** @param {bigint} w @param {bigint} rhi @param {bigint} bhi @returns {bigint} */
function xaRexRb(w, rhi, bhi) {
  return ((64n | al_wrap((w << 3n))) | (al_wrap((rhi << 2n)) | bhi));
}

/** Encodes a 64-bit REX.W (`0x48`) prefix byte with only the `B` register-extension bit set. */
/** @param {bigint} bhi @returns {bigint} */
function xaRexB(bhi) {
  return (72n | bhi);
}

/** Compose an x86-64 ModR/M byte (mod<<6 | reg<<3 | rm). */
/** @param {bigint} m @param {bigint} reg @param {bigint} rm @returns {bigint} */
function xaModrm(m, reg, rm) {
  return (al_wrap((m << 6n)) | (al_wrap((reg << 3n)) | rm));
}

/**
 * O1 streaming peephole emitter: folds push/pop, jmp-to-next-label, redundant movs, and dead imm loads.
 * It has no lookahead, so only flag-preserving shifts by 0 are dropped here (never `add/sub/or/xor r, 0`).
 */
function xaPeepEmit(ins, acc) {
  const op2 = head(ins);
  if ((acc === null)) {
    switch (op2) {
      case 1n:
      case 94n:
      {
        if ((head(tail(ins)) === head(tail(tail(ins))))) {
          return acc;
        } else {
          return cons(ins, acc);
        }
      }
      case 34n:
      case 35n:
      case 36n:
      {
        if (al_equal(head(tail(tail(ins))), 0n)) {
          return acc;
        } else {
          return cons(ins, acc);
        }
      }
      default:
      {
        return cons(ins, acc);
      }
    }
  } else {
    const prev = head(acc);
    const op1 = head(prev);
    switch (op2) {
      case 0n:
      {
        if ((((op1 === 7n) || (op1 === 8n)) && al_equal(head(tail(prev)), head(tail(ins))))) {
          return cons(ins, tail(acc));
        } else {
          return cons(ins, acc);
        }
      }
      case 1n:
      {
        if ((head(tail(ins)) === head(tail(tail(ins))))) {
          return acc;
        } else if ((op1 === 1n)) {
          return xaPeepFoldMovmov(prev, ins, acc);
        } else if (((op1 === 4n) && (head(tail(prev)) === head(tail(ins))))) {
          return xaPeepEmit(ins, tail(acc));
        } else {
          return cons(ins, acc);
        }
      }
      case 2n:
      {
        if (((op1 === 3n) &&
          (head(tail(prev)) === 5n) &&
          (head(tail(tail(ins))) === 5n) &&
          (head(tail(tail(prev))) === head(tail(tail(tail(ins))))))) {
          return xaPeepFoldStoreload(head(tail(tail(tail(prev)))), head(tail(ins)), acc);
        } else if (((op1 === 2n) &&
          (head(tail(prev)) === head(tail(ins))) &&
          (head(tail(tail(prev))) === head(tail(tail(ins)))) &&
          (head(tail(tail(tail(prev)))) === head(tail(tail(tail(ins))))) &&
          (!(head(tail(prev)) === head(tail(tail(prev))))))) {
          return acc;
        } else {
          if ((head(tail(tail(ins))) === 5n)) {
            const fw = xaPeepFwdStoreload2(ins, acc);
            if ((fw === null)) {
              return cons(ins, acc);
            } else {
              return fw;
            }
          } else {
            return cons(ins, acc);
          }
        }
      }
      case 4n:
      {
        if ((((op1 === 4n) || (op1 === 1n)) && (head(tail(prev)) === head(tail(ins))))) {
          return xaPeepEmit(ins, tail(acc));
        } else {
          return cons(ins, acc);
        }
      }
      case 34n:
      case 35n:
      case 36n:
      {
        if (al_equal(head(tail(tail(ins))), 0n)) {
          return acc;
        } else {
          return cons(ins, acc);
        }
      }
      case 19n:
      {
        if ((op1 === 18n)) {
          return xaPeepFoldPp(head(tail(prev)), head(tail(ins)), tail(acc));
        } else {
          return cons(ins, acc);
        }
      }
      case 79n:
      {
        if (((op1 === 79n) &&
          (head(tail(prev)) === head(tail(ins))) &&
          (head(tail(tail(prev))) === head(tail(tail(ins)))))) {
          return acc;
        } else {
          return cons(ins, acc);
        }
      }
      case 80n:
      {
        if ((((op1 === 79n) &&
            (head(tail(prev)) === head(tail(tail(ins)))) &&
            (head(tail(tail(prev))) === head(tail(ins)))) ||
          ((op1 === 80n) &&
            (head(tail(prev)) === head(tail(ins))) &&
            (head(tail(tail(prev))) === head(tail(tail(ins))))))) {
          return acc;
        } else {
          return cons(ins, acc);
        }
      }
      case 94n:
      {
        if ((head(tail(ins)) === head(tail(tail(ins))))) {
          return acc;
        } else if (((op1 === 94n) &&
          (((head(tail(prev)) === head(tail(tail(ins)))) && (head(tail(tail(prev))) === head(tail(ins)))) ||
            ((head(tail(prev)) === head(tail(ins))) && (head(tail(tail(prev))) === head(tail(tail(ins)))))))) {
          return acc;
        } else {
          return cons(ins, acc);
        }
      }
      default:
      {
        return cons(ins, acc);
      }
    }
  }
}

/** O1 peephole rule canceling back-to-back inverse or overwritten mov-rr pairs. */
function xaPeepFoldMovmov(prev, ins, acc) {
  const p1 = head(tail(prev));
  const p2 = head(tail(tail(prev)));
  const i1 = head(tail(ins));
  const i2 = head(tail(tail(ins)));
  if (((p1 === i2) && (p2 === i1))) {
    return acc;
  } else if ((p1 === i1)) {
    if ((p2 === i2)) {
      return acc;
    } else if ((!(i2 === i1))) {
      return xaPeepEmit(ins, tail(acc));
    } else {
      return cons(ins, acc);
    }
  } else {
    return cons(ins, acc);
  }
}

/** Fold push src; pop dst into nothing (same reg) or mov-rr dst, src during O1 peephole. */
function xaPeepFoldPp(src, dst, acc) {
  if ((src === dst)) {
    return acc;
  } else {
    return xaPeepEmit([1n, dst, src], acc);
  }
}

/** Forward a value stored to [rbp+off] directly into an immediate reload from the same stack slot. */
function xaPeepFoldStoreload(sreg, dreg, acc) {
  if ((sreg === dreg)) {
    return acc;
  } else {
    return xaPeepEmit([1n, dreg, sreg], acc);
  }
}

/**
 * Detect flag-preserving no-op IR instructions (self-moves, shifts by 0) to drop anywhere. `add/sub/or/xor r, 0`
 * are NOT listed: they rewrite ZF/SF/PF/CF/OF, so they may only be elided when the next real instruction kills EFLAGS.
 */
function xaPeepNopP(ins) {
  const op = head(ins);
  switch (op) {
    case 1n:
    case 94n:
    {
      return al_bool((nth(1n, ins) === nth(2n, ins)));
    }
    case 34n:
    case 35n:
    case 36n:
    {
      return al_equal(nth(2n, ins), 0n);
    }
    default:
    {
      return null;
    }
  }
}

/** Tail-recursively drive the O1 peephole pass over an IR stream; returns `'xa-need-norm` if symbolic opcodes appear. */
function xaPeepLoop(xs, acc) {
  if ((xs === null)) {
    return reverse(acc);
  } else {
    const i1 = head(xs);
    const r1 = tail(xs);
    const op = head(i1);
    switch (op) {
      case 0n:
      case 1n:
      case 2n:
      case 4n:
      case 19n:
      case 79n:
      case 80n:
      case 94n:
      {
        return xaPeepLoop(r1, xaPeepEmit(i1, acc));
      }
      case 34n:
      case 35n:
      case 36n:
      {
        if (al_equal(nth(2n, i1), 0n)) {
          return xaPeepLoop(r1, acc);
        } else {
          return xaPeepLoop(r1, cons(i1, acc));
        }
      }
      case 11n:
      case 12n:
      case 32n:
      case 33n:
      {
        if ((al_equal(nth(2n, i1), 0n) && al_truthy(xaPeepEflagsSafeNextP(xaPeepNextRealIns(r1))))) {
          return xaPeepLoop(r1, acc);
        } else {
          return xaPeepLoop(r1, cons(i1, acc));
        }
      }
      default:
      {
        if (numberp(op)) {
          return xaPeepLoop(r1, cons(i1, acc));
        } else {
          return sym("xa-need-norm");
        }
      }
    }
  }
}

/** Run the O1 peephole optimizer over an instruction list, normalizing symbolic opcodes lazily on demand. */
function xaPeephole(insts) {
  const res = xaPeepLoop(insts, null);
  if (al_eq(res, sym("xa-need-norm"))) {
    return xaPeepLoop(xaNormInstsLoop(insts, null), null);
  } else {
    return res;
  }
}

/** Test whether an instruction is a direct jmp or jcc targeting a specific label. */
function xaO2BranchToP(ins, lbl) {
  const op = head(ins);
  if (((op === 7n) || (op === 8n))) {
    return al_equal(nth(1n, ins), lbl);
  } else if (((op === 5n) || (op === 6n))) {
    return al_equal(nth(2n, ins), lbl);
  } else {
    return null;
  }
}

/** Test whether an instruction unconditionally overwrites a register without reading it first. */
function xaO2OverwritesRegP(ins, reg) {
  const op = head(ins);
  switch (op) {
    case 4n:
    case 16n:
    {
      return al_bool((nth(1n, ins) === reg));
    }
    case 1n:
    case 2n:
    case 14n:
    {
      return (al_bool((nth(1n, ins) === reg)) && al_bool((!(nth(2n, ins) === reg))));
    }
    default:
    {
      return null;
    }
  }
}

/** Advance past consecutive numeric label definitions to inspect the first real instruction at that address. */
function xaO2SkipLabels(xs) {
  if ((xs === null)) {
    return null;
  } else if (al_eq(head(head(xs)), 0n)) {
    return xaO2SkipLabels(tail(xs));
  } else {
    return xs;
  }
}

/** Promote a small jump-threading alist to a hash map when more than 8 labels are recorded. */
function xaO2FwdAlistToMap(xs, m) {
  if ((xs === null)) {
    return m;
  } else {
    const e = head(xs);
    return xaO2FwdAlistToMap(tail(xs), mapPut(m, head(e), tail(e)));
  }
}

/** Insert a label -> forward-target entry into the O2 jump-threading table (alist for <=8 entries, hash map above). */
function xaO2FwdPut(lbl, val, tbl, cnt) {
  if ((cnt < 8n)) {
    return cons(cons(lbl, val), tbl);
  } else if ((cnt === 8n)) {
    return mapPut(xaO2FwdAlistToMap(reverse(tbl), new Map()), lbl, val);
  } else {
    return mapPut(tbl, lbl, val);
  }
}

/**
 * Build the O2 jump-threading table mapping labels that land directly on jmp or ret to their targets;
 * returns `'xa-need-norm` if any symbolic (non-numeric) opcode is encountered.
 */
function xaO2BuildFwdLoop(xs, tbl, cnt) {
  if ((xs === null)) {
    return tbl;
  } else {
    const ins = head(xs);
    const op = head(ins);
    if (al_eq(op, 0n)) {
      const nxt = xaO2SkipLabels(tail(xs));
      if ((nxt === null)) {
        return xaO2BuildFwdLoop(tail(xs), tbl, cnt);
      } else {
        const lbl = nth(1n, ins);
        const ni = head(nxt);
        const nop = head(ni);
        if ((!numberp(nop))) {
          return sym("xa-need-norm");
        } else if (((nop === 7n) || (nop === 8n))) {
          const dst = nth(1n, ni);
          if ((!(al_equal(lbl, dst)))) {
            return xaO2BuildFwdLoop(tail(xs), xaO2FwdPut(lbl, cons(1n, dst), tbl, cnt), al_wrap((cnt + 1n)));
          } else {
            return xaO2BuildFwdLoop(tail(xs), tbl, cnt);
          }
        } else if ((nop === 21n)) {
          return xaO2BuildFwdLoop(tail(xs), xaO2FwdPut(lbl, cons(2n, true), tbl, cnt), al_wrap((cnt + 1n)));
        } else {
          return xaO2BuildFwdLoop(tail(xs), tbl, cnt);
        }
      }
    } else if (numberp(op)) {
      return xaO2BuildFwdLoop(tail(xs), tbl, cnt);
    } else {
      return sym("xa-need-norm");
    }
  }
}

/** Chase up to hops entries in the O2 jump-threading table, collapsing jump chains and jmp-to-ret. */
function xaO2ResolveLbl(lbl, ftbl, hops, isjmp) {
  if ((hops <= 0n)) {
    return cons(1n, lbl);
  } else {
    const ent = xaLblGetVal(lbl, ftbl);
    if ((ent === null)) {
      return cons(1n, lbl);
    } else if ((head(ent) === 2n)) {
      if (al_truthy(isjmp)) {
        return cons(2n, true);
      } else {
        return cons(1n, lbl);
      }
    } else {
      const dst = tail(ent);
      if (al_equal(dst, lbl)) {
        return cons(1n, lbl);
      } else {
        return xaO2ResolveLbl(dst, ftbl, al_wrap((hops - 1n)), isjmp);
      }
    }
  }
}

/** Rewrite jmp/jcc targets through the O2 jump-threading table (converting jmp-to-ret into ret). */
function xaO2ThreadInst(ins, ftbl) {
  if ((ftbl === null)) {
    return ins;
  } else {
    const op = head(ins);
    if (((op === 7n) || (op === 8n))) {
      const lbl = nth(1n, ins);
      const res = xaO2ResolveLbl(lbl, ftbl, 4n, true);
      if ((head(res) === 2n)) {
        return [21n];
      } else if ((!(al_equal(tail(res), lbl)))) {
        return [7n, tail(res)];
      } else {
        return ins;
      }
    } else if (((op === 5n) || (op === 6n))) {
      const lbl = nth(2n, ins);
      const res = xaO2ResolveLbl(lbl, ftbl, 4n, null);
      if ((!(al_equal(tail(res), lbl)))) {
        return [5n, nth(1n, ins), tail(res)];
      } else {
        return ins;
      }
    } else {
      return ins;
    }
  }
}

/**
 * Register-only instruction (no store, call, branch, label or implicit register) that a stack-slot reload may be
 * forwarded across: returns its destination register, -1 if it writes only flags, or nil if it is not such an op.
 */
function xaPeepFwdDst(x) {
  switch (head(x)) {
    case 1n:
    case 2n:
    case 4n:
    case 14n:
    case 15n:
    case 16n:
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
    case 77n:
    case 61n:
    case 62n:
    case 38n:
    case 40n:
    case 42n:
    case 44n:
    case 163n:
    {
      return nth(1n, x);
    }
    case 10n:
    case 13n:
    case 22n:
    case 28n:
    {
      return -1n;
    }
    default:
    {
      return null;
    }
  }
}

/**
 * Walk back over at most `k` already-emitted instructions looking for a store `mov [rbp+off], S` or prior load
 * `mov R, [rbp+off]` that a reload of [rbp+off] can be forwarded from; `wmask` accumulates registers written on the
 * way. Only register-only ops, conditional branches (fall-through path), and 8-byte stores (`mov-mr`/`mov-mi64`) to
 * OTHER, non-overlapping rbp slots may intervene; anything writing rbp is a blocker. Returns source reg, or nil.
 */
function xaPeepFwdFind(xs, off, k, wmask) {
  if (((xs === null) || (k <= 0n))) {
    return null;
  } else {
    const x = head(xs);
    const op = head(x);
    if ((op === 3n)) {
      if ((!(nth(1n, x) === 5n))) {
        return null;
      } else if ((nth(2n, x) === off)) {
        const sr = nth(3n, x);
        if (((sr === 5n) || (sr === 4n) || (!((wmask & al_wrap((1n << (sr & 63n)))) === 0n)))) {
          return null;
        } else {
          return sr;
        }
      } else if (((al_wrap((nth(2n, x) - off)) >= 8n) || (al_wrap((off - nth(2n, x))) >= 8n))) {
        return xaPeepFwdFind(tail(xs), off, al_wrap((k - 1n)), wmask);
      } else {
        return null;
      }
    } else if ((op === 142n)) {
      if (((nth(1n, x) === 5n) &&
        ((al_wrap((nth(2n, x) - off)) >= 8n) || (al_wrap((off - nth(2n, x))) >= 8n)))) {
        return xaPeepFwdFind(tail(xs), off, al_wrap((k - 1n)), wmask);
      } else {
        return null;
      }
    } else if ((op === 2n)) {
      const xd = nth(1n, x);
      if ((xd === 5n)) {
        return null;
      } else if (((nth(2n, x) === 5n) &&
        (nth(3n, x) === off) &&
        (!(xd === 4n)) &&
        ((wmask & al_wrap((1n << (xd & 63n)))) === 0n))) {
        return xd;
      } else {
        return xaPeepFwdFind(tail(xs), off, al_wrap((k - 1n)), (wmask | al_wrap((1n << (xd & 63n)))));
      }
    } else if (((op === 5n) || (op === 6n))) {
      return xaPeepFwdFind(tail(xs), off, al_wrap((k - 1n)), wmask);
    } else {
      const xd = xaPeepFwdDst(x);
      if ((xd === null)) {
        return null;
      } else if ((xd === -1n)) {
        return xaPeepFwdFind(tail(xs), off, al_wrap((k - 1n)), wmask);
      } else if ((xd === 5n)) {
        return null;
      } else {
        return xaPeepFwdFind(tail(xs), off, al_wrap((k - 1n)), (wmask | al_wrap((1n << (xd & 63n)))));
      }
    }
  }
}

/**
 * Store/load-to-load forwarding: `mov [rbp+off], S` or `mov S, [rbp+off]` followed by `mov D, [rbp+off]` becomes
 * `mov D, S` (or drops the reload when D = S) when intervening instructions leave S and the slot intact (no GC).
 * Returns the new accumulator, or nil when the pattern does not apply.
 */
function xaPeepFwdStoreload2(ins, acc) {
  if (((acc === null) || (!(head(tail(tail(ins))) === 5n)))) {
    return null;
  } else {
    const sr = xaPeepFwdFind(acc, head(tail(tail(tail(ins)))), 8n, 0n);
    if ((sr === null)) {
      return null;
    } else if ((sr === head(tail(ins)))) {
      return acc;
    } else {
      return cons([1n, head(tail(ins)), sr], acc);
    }
  }
}

/** O2 peephole rule folding dead lea overwrites and combining lea + mov-rm/lea displacements within i32. */
function xaPeepO2FoldLea(prev, ins, op2, acc, rem) {
  if ((nth(1n, prev) === nth(1n, ins))) {
    if ((op2 === 4n)) {
      return xaPeepO2Emit(ins, tail(acc), rem);
    } else if (((op2 === 1n) && (!(nth(2n, ins) === nth(1n, ins))))) {
      return xaPeepO2Emit(ins, tail(acc), rem);
    } else if ((((op2 === 2n) || (op2 === 14n)) && (nth(1n, prev) === nth(2n, ins)))) {
      const sum_2 = (nth(3n, prev) + nth(3n, ins));
      if (al_truthy(xaI32Fits(sum_2))) {
        return xaPeepO2Emit([op2, nth(1n, ins), nth(2n, prev), sum_2], tail(acc), rem);
      } else {
        return cons(ins, acc);
      }
    } else {
      return cons(ins, acc);
    }
  } else {
    return cons(ins, acc);
  }
}

/** Test whether an instruction writes a register or imposes a barrier to cross-instruction peephole copy tracking. */
function xaPeepOpModifiesRegP(ins, reg) {
  const op = head(ins);
  switch (op) {
    case 3n:
    case 10n:
    case 13n:
    case 17n:
    case 22n:
    case 28n:
    case 39n:
    case 41n:
    case 43n:
    case 45n:
    case 71n:
    case 75n:
    case 136n:
    case 142n:
    case 144n:
    case 150n:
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
    case 178n:
    case 179n:
    {
      return null;
    }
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
    case 163n:
    case 177n:
    {
      return al_bool((nth(1n, ins) === reg));
    }
    case 76n:
    case 140n:
    case 145n:
    {
      return al_bool((nth(2n, ins) === reg));
    }
    default:
    {
      return true;
    }
  }
}

/** Test whether a single lookahead instruction is guaranteed to clobber EFLAGS without reading them. */
function xaPeepEflagsSafeNextP(ins) {
  if ((pairp(ins) === null)) {
    return null;
  } else {
    switch (head(ins)) {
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
}

/**
 * Test whether EFLAGS is provably dead across at most `depth` straight-line non-flag-reading instructions before
 * reaching an instruction that unconditionally kills EFLAGS without reading them.
 */
function xaPeepEflagsDeadP(xs, depth) {
  if (((xs === null) || (depth <= 0n))) {
    return null;
  } else {
    const ins = head(xs);
    const op = head(ins);
    if (al_truthy(xaPeepNopP(ins))) {
      return xaPeepEflagsDeadP(tail(xs), depth);
    } else if (((op === 50n) || (op === 51n))) {
      return xaPeepEflagsDeadP(tail(xs), depth);
    } else if (al_truthy(xaPeepEflagsSafeNextP(ins))) {
      return true;
    } else {
      switch (op) {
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
        case 34n:
        case 35n:
        case 36n:
        case 38n:
        case 39n:
        case 40n:
        case 41n:
        case 42n:
        case 43n:
        case 44n:
        case 45n:
        case 56n:
        case 70n:
        case 71n:
        case 135n:
        case 136n:
        case 142n:
        case 150n:
        {
          return xaPeepEflagsDeadP(tail(xs), al_wrap((depth - 1n)));
        }
        default:
        {
          return null;
        }
      }
    }
  }
}

/** Scan lookahead instruction stream skipping nops and align directives to find the next real instruction. */
function xaPeepNextRealIns(xs) {
  if ((xs === null)) {
    return null;
  } else if (al_truthy(xaPeepNopP(head(xs)))) {
    return xaPeepNextRealIns(tail(xs));
  } else if (al_truthy((() => {
    const op = head(head(xs));
    return (al_eq(op, 50n) || al_eq(op, 51n));
  })())) {
    return xaPeepNextRealIns(tail(xs));
  } else {
    return head(xs);
  }
}

/**
 * Drop a dead pure register producer `prev2` sitting immediately behind a non-reading `mov-mr`/`mov-mi64` store
 * `prev` when `ins` unconditionally overwrites `prev2`'s destination register without reading it.
 */
function xaPeepO2DeadBeforeStore(prev, ins, acc, rem) {
  if ((tail(acc) === null)) {
    return null;
  } else {
    const prev2 = head(tail(acc));
    const op2a = head(prev2);
    if (((op2a === 1n) ||
      (op2a === 4n) ||
      (op2a === 14n) ||
      ((op2a === 2n) && (head(tail(tail(prev2))) === 5n)))) {
      const ra = head(tail(prev2));
      const op1 = head(prev);
      if ((al_truthy(xaO2OverwritesRegP(ins, ra)) &&
        (!(head(tail(prev)) === ra)) &&
        ((op1 === 142n) || (!(head(tail(tail(tail(prev)))) === ra))))) {
        return xaPeepO2Emit(ins, cons(prev, tail(tail(acc))), rem);
      } else {
        return null;
      }
    } else {
      return null;
    }
  }
}

/** Process mov-rr against immediate previous instruction in O2 peephole pass. */
// local
function xaPeepO2EmitMov(prev, op1, ins, acc, rem) {
  if ((op1 === 1n)) {
    return xaPeepO2FoldMovmov(prev, ins, acc, rem);
  } else if ((op1 === 14n)) {
    return xaPeepO2FoldLea(prev, ins, 1n, acc, rem);
  } else if (((op1 === 4n) &&
    (head(tail(prev)) === head(tail(ins))) &&
    (!(head(tail(tail(ins))) === head(tail(ins)))))) {
    return xaPeepO2Emit(ins, tail(acc), rem);
  } else if (((op1 === 2n) &&
    (head(tail(tail(prev))) === 5n) &&
    (head(tail(prev)) === head(tail(ins))) &&
    (!(head(tail(tail(ins))) === head(tail(ins)))))) {
    return xaPeepO2Emit(ins, tail(acc), rem);
  } else if (((op1 === 3n) || (op1 === 142n))) {
    const ds = xaPeepO2DeadBeforeStore(prev, ins, acc, rem);
    if ((ds === null)) {
      return cons(ins, acc);
    } else {
      return ds;
    }
  } else {
    return cons(ins, acc);
  }
}

/**
 * Fold `mov r, 0` into the shorter zero-latency `xor r64, r64` (`27`) when EFLAGS is provably dead and
 * the next instruction does not immediately overwrite or copy-fold `r`.
 */
function xaPeepO2ZeroRi(ins, acc, rem) {
  if ((al_equal(head(tail(tail(ins))), 0n) &&
    (!(pairp(rem) &&
      (al_truthy(xaO2OverwritesRegP(head(rem), head(tail(ins)))) ||
        ((head(head(rem)) === 1n) && (nth(2n, head(rem)) === head(tail(ins))))))) &&
    al_truthy(xaPeepEflagsDeadP(rem, 3n)))) {
    return cons([27n, head(tail(ins)), head(tail(ins))], acc);
  } else {
    return cons(ins, acc);
  }
}

/**
 * Primary O2 streaming peephole emitter adding label branch-fallthrough elimination, base forwarding, and lea folding.
 * EFLAGS-visible rewrites (zero-imm ALU elision, add/sub/shl/sar folds) lazily inspect `rem` for a flag-killing next instruction.
 */
function xaPeepO2Emit(ins, acc, rem) {
  const op2 = head(ins);
  if ((acc === null)) {
    if ((op2 === 4n)) {
      return xaPeepO2ZeroRi(ins, acc, rem);
    } else if ((((op2 === 11n) || (op2 === 12n) || (op2 === 32n) || (op2 === 33n)) &&
      al_equal(head(tail(tail(ins))), 0n) &&
      al_truthy(xaPeepEflagsSafeNextP(xaPeepNextRealIns(rem))))) {
      return acc;
    } else {
      return cons(ins, acc);
    }
  } else {
    const prev = head(acc);
    const op1 = head(prev);
    switch (op2) {
      case 0n:
      {
        return xaPeepO2EmitLbl(ins, acc, rem);
      }
      case 1n:
      {
        if ((head(tail(ins)) === head(tail(tail(ins))))) {
          return acc;
        } else if (((!(tail(acc) === null)) && (head(head(tail(acc))) === 1n))) {
          const prev2 = head(tail(acc));
          const ra = head(tail(prev2));
          const rb = head(tail(tail(prev2)));
          const i1 = head(tail(ins));
          const i2 = head(tail(tail(ins)));
          if (((((i1 === rb) && (i2 === ra)) || ((i1 === ra) && (i2 === rb))) &&
            (xaPeepOpModifiesRegP(prev, ra) === null) &&
            (xaPeepOpModifiesRegP(prev, rb) === null))) {
            return acc;
          } else {
            return xaPeepO2EmitMov(prev, op1, ins, acc, rem);
          }
        } else {
          return xaPeepO2EmitMov(prev, op1, ins, acc, rem);
        }
      }
      case 2n:
      {
        if ((op1 === 1n)) {
          if (((head(tail(prev)) === head(tail(ins))) && (head(tail(prev)) === head(tail(tail(ins)))))) {
            return xaPeepO2Emit([2n, head(tail(ins)), head(tail(tail(prev))), head(tail(tail(tail(ins))))], tail(acc), rem);
          } else {
            return xaPeepO2EmitCopy3(prev, ins, acc, rem);
          }
        } else if ((op1 === 14n)) {
          return xaPeepO2FoldLea(prev, ins, 2n, acc, rem);
        } else if (((op1 === 3n) &&
          (head(tail(prev)) === 5n) &&
          (head(tail(tail(ins))) === 5n) &&
          (head(tail(tail(prev))) === head(tail(tail(tail(ins))))))) {
          return xaPeepO2FoldStoreload(head(tail(tail(tail(prev)))), head(tail(ins)), acc, rem);
        } else if (((op1 === 2n) &&
          (head(tail(prev)) === head(tail(ins))) &&
          (head(tail(tail(prev))) === head(tail(tail(ins)))) &&
          (head(tail(tail(tail(prev)))) === head(tail(tail(tail(ins))))) &&
          (!(head(tail(prev)) === head(tail(tail(prev))))))) {
          return acc;
        } else {
          const ds = (((op1 === 3n) || (op1 === 142n)) ? xaPeepO2DeadBeforeStore(prev, ins, acc, rem) : null);
          if ((!(ds === null))) {
            return ds;
          } else if ((head(tail(tail(ins))) === 5n)) {
            const fw = xaPeepFwdStoreload2(ins, acc);
            if ((fw === null)) {
              return cons(ins, acc);
            } else {
              return fw;
            }
          } else {
            return cons(ins, acc);
          }
        }
      }
      case 3n:
      {
        if (((op1 === 1n) &&
          (head(tail(tail(tail(ins)))) === head(tail(prev))) &&
          (!(head(tail(prev)) === head(tail(tail(prev))))))) {
          return cons([3n, head(tail(ins)), head(tail(tail(ins))), head(tail(tail(prev)))], acc);
        } else if (((op1 === 2n) &&
          (head(tail(tail(prev))) === 5n) &&
          (head(tail(ins)) === 5n) &&
          (head(tail(prev)) === head(tail(tail(tail(ins))))) &&
          (head(tail(tail(tail(prev)))) === head(tail(tail(ins)))) &&
          (!(head(tail(prev)) === 5n)))) {
          return acc;
        } else if (((op1 === 3n) &&
          (head(tail(prev)) === 5n) &&
          (head(tail(ins)) === 5n) &&
          (head(tail(tail(prev))) === head(tail(tail(ins)))))) {
          return xaPeepO2Emit(ins, tail(acc), rem);
        } else {
          return cons(ins, acc);
        }
      }
      case 4n:
      {
        if ((op1 === 14n)) {
          return xaPeepO2FoldLea(prev, ins, 4n, acc, rem);
        } else if (((op1 === 4n) && (head(tail(prev)) === head(tail(ins))))) {
          return xaPeepO2Emit(ins, tail(acc), rem);
        } else if ((op1 === 1n)) {
          if ((head(tail(prev)) === head(tail(ins)))) {
            return xaPeepO2Emit(ins, tail(acc), rem);
          } else {
            return xaPeepO2EmitCopy3(prev, ins, acc, rem);
          }
        } else if (((op1 === 2n) && (head(tail(tail(prev))) === 5n) && (head(tail(prev)) === head(tail(ins))))) {
          return xaPeepO2Emit(ins, tail(acc), rem);
        } else if (((op1 === 3n) || (op1 === 142n))) {
          const ds = xaPeepO2DeadBeforeStore(prev, ins, acc, rem);
          if ((!(ds === null))) {
            return ds;
          } else {
            return xaPeepO2ZeroRi(ins, acc, rem);
          }
        } else {
          return xaPeepO2ZeroRi(ins, acc, rem);
        }
      }
      case 11n:
      {
        if ((al_equal(head(tail(tail(ins))), 0n) &&
          al_truthy(xaPeepEflagsSafeNextP(xaPeepNextRealIns(rem))))) {
          return acc;
        } else if (((op1 === 11n) &&
          (head(tail(prev)) === head(tail(ins))) &&
          al_truthy(xaPeepEflagsSafeNextP(xaPeepNextRealIns(rem))))) {
          const sum_2 = (head(tail(tail(prev))) + head(tail(tail(ins))));
          if (al_equal(sum_2, 0n)) {
            return tail(acc);
          } else if (al_truthy(xaI32Fits(sum_2))) {
            return xaPeepO2Emit([11n, head(tail(ins)), sum_2], tail(acc), rem);
          } else {
            return cons(ins, acc);
          }
        } else {
          return cons(ins, acc);
        }
      }
      case 12n:
      {
        if ((al_equal(head(tail(tail(ins))), 0n) &&
          al_truthy(xaPeepEflagsSafeNextP(xaPeepNextRealIns(rem))))) {
          return acc;
        } else if (((op1 === 12n) &&
          (head(tail(prev)) === head(tail(ins))) &&
          al_truthy(xaPeepEflagsSafeNextP(xaPeepNextRealIns(rem))))) {
          const sum_2 = (head(tail(tail(prev))) + head(tail(tail(ins))));
          if (al_equal(sum_2, 0n)) {
            return tail(acc);
          } else if (al_truthy(xaI32Fits(sum_2))) {
            return xaPeepO2Emit([12n, head(tail(ins)), sum_2], tail(acc), rem);
          } else {
            return cons(ins, acc);
          }
        } else {
          return cons(ins, acc);
        }
      }
      case 14n:
      {
        if ((op1 === 1n)) {
          if (((head(tail(prev)) === head(tail(ins))) && (head(tail(prev)) === head(tail(tail(ins)))))) {
            return xaPeepO2Emit([14n, head(tail(ins)), head(tail(tail(prev))), head(tail(tail(tail(ins))))], tail(acc), rem);
          } else {
            return xaPeepO2EmitCopy3(prev, ins, acc, rem);
          }
        } else if ((op1 === 14n)) {
          return xaPeepO2FoldLea(prev, ins, 14n, acc, rem);
        } else if (((op1 === 3n) || (op1 === 142n))) {
          const ds = xaPeepO2DeadBeforeStore(prev, ins, acc, rem);
          if ((ds === null)) {
            return cons(ins, acc);
          } else {
            return ds;
          }
        } else {
          return cons(ins, acc);
        }
      }
      case 16n:
      {
        if ((op1 === 1n)) {
          return xaPeepO2EmitCopy3(prev, ins, acc, rem);
        } else if (((op1 === 3n) || (op1 === 142n))) {
          const ds = xaPeepO2DeadBeforeStore(prev, ins, acc, rem);
          if ((ds === null)) {
            return cons(ins, acc);
          } else {
            return ds;
          }
        } else {
          return cons(ins, acc);
        }
      }
      case 19n:
      {
        if ((op1 === 18n)) {
          return xaPeepO2FoldPp(head(tail(prev)), head(tail(ins)), tail(acc), rem);
        } else {
          return cons(ins, acc);
        }
      }
      case 31n:
      {
        if (((op1 === 31n) && (head(tail(prev)) === head(tail(ins))))) {
          const k = (head(tail(tail(prev))) & head(tail(tail(ins))));
          return xaPeepO2Emit([31n, head(tail(ins)), k], tail(acc), rem);
        } else {
          return cons(ins, acc);
        }
      }
      case 34n:
      {
        if (al_equal(head(tail(tail(ins))), 0n)) {
          return acc;
        } else if (((op1 === 34n) &&
          (head(tail(prev)) === head(tail(ins))) &&
          al_truthy(xaPeepEflagsSafeNextP(xaPeepNextRealIns(rem))))) {
          const k1 = head(tail(tail(prev)));
          const k2 = head(tail(tail(ins)));
          const sum_2 = (k1 + k2);
          if (((k1 > 0n) && (k1 < 64n) && (k2 > 0n) && (k2 < 64n) && (sum_2 < 64n))) {
            return xaPeepO2Emit([34n, head(tail(ins)), sum_2], tail(acc), rem);
          } else {
            return cons(ins, acc);
          }
        } else {
          return cons(ins, acc);
        }
      }
      case 36n:
      {
        if (al_equal(head(tail(tail(ins))), 0n)) {
          return acc;
        } else if (((op1 === 36n) &&
          (head(tail(prev)) === head(tail(ins))) &&
          al_truthy(xaPeepEflagsSafeNextP(xaPeepNextRealIns(rem))))) {
          const k1 = head(tail(tail(prev)));
          const k2 = head(tail(tail(ins)));
          const sum_2 = (k1 + k2);
          if (((k1 > 0n) && (k1 < 64n) && (k2 > 0n) && (k2 < 64n) && (sum_2 < 64n))) {
            return xaPeepO2Emit([36n, head(tail(ins)), sum_2], tail(acc), rem);
          } else {
            return cons(ins, acc);
          }
        } else {
          return cons(ins, acc);
        }
      }
      case 35n:
      {
        if (al_equal(head(tail(tail(ins))), 0n)) {
          return acc;
        } else {
          return cons(ins, acc);
        }
      }
      case 32n:
      case 33n:
      {
        if ((al_equal(head(tail(tail(ins))), 0n) &&
          al_truthy(xaPeepEflagsSafeNextP(xaPeepNextRealIns(rem))))) {
          return acc;
        } else {
          return cons(ins, acc);
        }
      }
      default:
      {
        switch (op2) {
          case 79n:
          {
            if (((op1 === 79n) &&
              (head(tail(prev)) === head(tail(ins))) &&
              (head(tail(tail(prev))) === head(tail(tail(ins)))))) {
              return acc;
            } else {
              return cons(ins, acc);
            }
          }
          case 80n:
          {
            if ((((op1 === 79n) &&
                (head(tail(prev)) === head(tail(tail(ins)))) &&
                (head(tail(tail(prev))) === head(tail(ins)))) ||
              ((op1 === 80n) &&
                (head(tail(prev)) === head(tail(ins))) &&
                (head(tail(tail(prev))) === head(tail(tail(ins))))))) {
              return acc;
            } else {
              return cons(ins, acc);
            }
          }
          case 94n:
          {
            if (((op1 === 94n) &&
              (((head(tail(prev)) === head(tail(tail(ins)))) && (head(tail(tail(prev))) === head(tail(ins)))) ||
                ((head(tail(prev)) === head(tail(ins))) && (head(tail(tail(prev))) === head(tail(tail(ins)))))))) {
              return acc;
            } else {
              return cons(ins, acc);
            }
          }
          default:
          {
            return cons(ins, acc);
          }
        }
      }
    }
  }
}

/** Drop redundant jumps/conditional branches immediately preceding their target label (even across align16). */
function xaPeepO2EmitLbl(ins, acc, rem) {
  const lbl = nth(1n, ins);
  const prev = head(acc);
  if (al_truthy(xaO2BranchToP(prev, lbl))) {
    return xaPeepO2Emit(ins, tail(acc), rem);
  } else if (((head(prev) === 51n) &&
    (!(tail(acc) === null)) &&
    al_truthy(xaO2BranchToP(head(tail(acc)), lbl)))) {
    return xaPeepO2Emit(ins, cons(prev, tail(tail(acc))), rem);
  } else {
    return cons(ins, acc);
  }
}

/** Identify single-destination producer ops (mov/lea/mov-rrip) eligible for O2 3-instruction copy retargeting. */
function xaPeepO2Copy3SrcP(op) {
  return (
    al_bool((op === 1n)) ||
    (
      al_bool((op === 2n)) ||
      (al_bool((op === 14n)) || (al_bool((op === 4n)) || al_bool((op === 16n))))
    )
  );
}

/** Retarget a producer instruction directly to the final destination register in O2 copy3 folding. */
function xaPeepO2Copy3Rewrite(prev2, rc) {
  const op2a = head(prev2);
  if (((op2a === 2n) || (op2a === 14n))) {
    return [op2a, rc, nth(2n, prev2), nth(3n, prev2)];
  } else {
    return [op2a, rc, nth(2n, prev2)];
  }
}

/** Identify register-immediate ALU/shift opcodes eligible for O2 `mov rA,rB; op rA,imm; mov rB,rA; kill rA` folding. */
function xaPeepO2AluRiP(op) {
  return (
    al_bool((op === 11n)) ||
    (
      al_bool((op === 12n)) ||
      (
        al_bool((op === 31n)) ||
        (
          al_bool((op === 32n)) ||
          (
            al_bool((op === 33n)) ||
            (al_bool((op === 34n)) || (al_bool((op === 35n)) || al_bool((op === 36n))))
          )
        )
      )
    )
  );
}

/**
 * O2 3/4-instruction window collapsing `prod rB; mov rC, rB; kill rB` into `prod rC`, and collapsing
 * `mov rA, rB; alu-ri rA, imm; mov rB, rA; kill rA` directly into `alu-ri rB, imm` (exact same EFLAGS).
 */
function xaPeepO2EmitCopy3(prev, ins, acc, rem) {
  if (((!(tail(acc) === null)) && (head(prev) === 1n))) {
    const prev2 = head(tail(acc));
    const op2a = head(prev2);
    if ((al_truthy(xaPeepO2Copy3SrcP(op2a)) &&
      (head(tail(tail(prev))) === head(tail(prev2))) &&
      (!(head(tail(prev)) === head(tail(tail(prev))))) &&
      al_truthy(xaO2OverwritesRegP(ins, head(tail(prev2)))))) {
      const rc = head(tail(prev));
      if (((op2a === 1n) && (rc === head(tail(tail(prev2)))))) {
        return xaPeepO2Emit(ins, tail(tail(acc)), rem);
      } else {
        return xaPeepO2Emit(ins, cons(xaPeepO2Copy3Rewrite(prev2, rc), tail(tail(acc))), rem);
      }
    } else if ((al_truthy(xaPeepO2AluRiP(op2a)) &&
      (head(tail(tail(prev))) === head(tail(prev2))) &&
      (!(head(tail(prev)) === head(tail(tail(prev))))) &&
      (!(tail(tail(acc)) === null)) &&
      al_truthy(xaO2OverwritesRegP(ins, head(tail(prev2)))))) {
      const prev3 = head(tail(tail(acc)));
      if (((head(prev3) === 1n) &&
        (nth(1n, prev3) === head(tail(prev2))) &&
        (nth(2n, prev3) === head(tail(prev))))) {
        return xaPeepO2Emit(ins, cons([op2a, head(tail(prev)), head(tail(tail(prev2)))], tail(tail(tail(acc)))), rem);
      } else {
        return cons(ins, acc);
      }
    } else {
      return cons(ins, acc);
    }
  } else {
    return cons(ins, acc);
  }
}

/** O2 peephole rule canceling redundant/inverse mov-rr pairs or delegating to 3-instruction copy folding. */
function xaPeepO2FoldMovmov(prev, ins, acc, rem) {
  const p1 = head(tail(prev));
  const p2 = head(tail(tail(prev)));
  const i1 = head(tail(ins));
  const i2 = head(tail(tail(ins)));
  if (((p1 === i2) && (p2 === i1))) {
    return acc;
  } else if ((p1 === i1)) {
    if ((p2 === i2)) {
      return acc;
    } else if ((!(i2 === i1))) {
      return xaPeepO2Emit(ins, tail(acc), rem);
    } else {
      return cons(ins, acc);
    }
  } else {
    return xaPeepO2EmitCopy3(prev, ins, acc, rem);
  }
}

/** Fold push src; pop dst into nothing or mov-rr dst, src during O2 peephole. */
function xaPeepO2FoldPp(src, dst, acc, rem) {
  if ((src === dst)) {
    return acc;
  } else {
    return xaPeepO2Emit([1n, dst, src], acc, rem);
  }
}

/** Forward a stored rbp stack value directly into a subsequent reload during O2 peephole. */
function xaPeepO2FoldStoreload(sreg, dreg, acc, rem) {
  if ((sreg === dreg)) {
    return acc;
  } else {
    return xaPeepO2Emit([1n, dreg, sreg], acc, rem);
  }
}

/** Combine dead-code elimination, jump threading and folding. Return (insts . t) on change, else nil. */
// local
function xaPeepO2Loop(xs, acc, ftbl, dead, chg) {
  if ((xs === null)) {
    if (al_truthy(chg)) {
      return cons(reverse(acc), true);
    } else {
      return null;
    }
  } else {
    const orig = head(xs);
    const r1 = tail(xs);
    const op0 = head(orig);
    if (al_truthy(dead)) {
      if ((op0 === 0n)) {
        const a1 = xaPeepO2Emit(orig, acc, r1);
        return xaPeepO2Loop(r1, a1, ftbl, null, (
          al_truthy(chg)
            ? chg
            : al_bool((!(pairp(a1) && al_eq(head(a1), orig) && al_eq(tail(a1), acc))))
        ));
      } else if (((op0 >= 46n) && (op0 <= 51n))) {
        return xaPeepO2Loop(r1, cons(orig, acc), ftbl, true, chg);
      } else {
        return xaPeepO2Loop(r1, acc, ftbl, true, true);
      }
    } else {
      switch (op0) {
        case 0n:
        case 2n:
        case 3n:
        case 4n:
        case 11n:
        case 12n:
        case 16n:
        case 19n:
        case 31n:
        case 32n:
        case 33n:
        {
          const a1 = xaPeepO2Emit(orig, acc, r1);
          return xaPeepO2Loop(r1, a1, ftbl, null, (
            al_truthy(chg)
              ? chg
              : al_bool((!(pairp(a1) && al_eq(head(a1), orig) && al_eq(tail(a1), acc))))
          ));
        }
        case 1n:
        {
          if ((head(tail(orig)) === head(tail(tail(orig))))) {
            return xaPeepO2Loop(r1, acc, ftbl, null, true);
          } else {
            const a1 = xaPeepO2Emit(orig, acc, r1);
            return xaPeepO2Loop(r1, a1, ftbl, null, (
              al_truthy(chg)
                ? chg
                : al_bool((!(pairp(a1) && al_eq(head(a1), orig) && al_eq(tail(a1), acc))))
            ));
          }
        }
        case 14n:
        {
          const i0 = ((head(tail(tail(tail(orig)))) === 0n) ? [1n, head(tail(orig)), head(tail(tail(orig)))] : orig);
          if (((head(i0) === 1n) && (head(tail(i0)) === head(tail(tail(i0)))))) {
            return xaPeepO2Loop(r1, acc, ftbl, null, true);
          } else {
            const a1 = xaPeepO2Emit(i0, acc, r1);
            return xaPeepO2Loop(r1, a1, ftbl, null, (
              al_truthy(chg)
                ? chg
                : al_bool((!(al_eq(i0, orig) && pairp(a1) && al_eq(head(a1), orig) && al_eq(tail(a1), acc))))
            ));
          }
        }
        case 34n:
        case 36n:
        {
          if (al_equal(head(tail(tail(orig))), 0n)) {
            return xaPeepO2Loop(r1, acc, ftbl, null, true);
          } else {
            const a1 = xaPeepO2Emit(orig, acc, r1);
            return xaPeepO2Loop(r1, a1, ftbl, null, (
              al_truthy(chg)
                ? chg
                : al_bool((!(pairp(a1) && al_eq(head(a1), orig) && al_eq(tail(a1), acc))))
            ));
          }
        }
        case 35n:
        {
          if (al_equal(head(tail(tail(orig))), 0n)) {
            return xaPeepO2Loop(r1, acc, ftbl, null, true);
          } else {
            return xaPeepO2Loop(r1, cons(orig, acc), ftbl, null, chg);
          }
        }
        case 7n:
        case 8n:
        {
          const ti = ((ftbl === null) ? orig : xaO2ThreadInst(orig, ftbl));
          const nchg = (al_truthy(chg) ? chg : al_bool((!(al_eq(ti, orig)))));
          return xaPeepO2Loop(r1, cons(ti, acc), ftbl, true, nchg);
        }
        case 5n:
        case 6n:
        {
          const ti = ((ftbl === null) ? orig : xaO2ThreadInst(orig, ftbl));
          const nchg = (al_truthy(chg) ? chg : al_bool((!(al_eq(ti, orig)))));
          return xaPeepO2Loop(r1, cons(ti, acc), ftbl, null, nchg);
        }
        case 21n:
        {
          return xaPeepO2Loop(r1, cons(orig, acc), ftbl, true, chg);
        }
        default:
        {
          switch (op0) {
            case 60n:
            {
              return xaPeepO2Loop(r1, cons(orig, acc), ftbl, true, chg);
            }
            case 79n:
            case 80n:
            {
              const a1 = xaPeepO2Emit(orig, acc, r1);
              return xaPeepO2Loop(r1, a1, ftbl, null, (
                al_truthy(chg)
                  ? chg
                  : al_bool((!(pairp(a1) && al_eq(head(a1), orig) && al_eq(tail(a1), acc))))
              ));
            }
            case 94n:
            {
              if ((head(tail(orig)) === head(tail(tail(orig))))) {
                return xaPeepO2Loop(r1, acc, ftbl, null, true);
              } else {
                const a1 = xaPeepO2Emit(orig, acc, r1);
                return xaPeepO2Loop(r1, a1, ftbl, null, (
                  al_truthy(chg)
                    ? chg
                    : al_bool((!(pairp(a1) && al_eq(head(a1), orig) && al_eq(tail(a1), acc))))
                ));
              }
            }
            default:
            {
              return xaPeepO2Loop(r1, cons(orig, acc), ftbl, null, chg);
            }
          }
        }
      }
    }
  }
}

/** Reuse the original forward list if no rewrite changed any instruction or its position. */
// local
function xaPeepO2Run(insts, ftbl) {
  const res = xaPeepO2Loop(insts, null, ftbl, null, null);
  if ((res === null)) {
    return cons(insts, null);
  } else {
    return res;
  }
}

/** Runs one `-O2` IR peephole/jump-threading/DCE pass and returns `(insts . changed-p)` so `xa-peephole-o2` skips redundant passes. */
function xaPeepO2PassChg(insts) {
  const ftbl = xaO2BuildFwdLoop(insts, null, 0n);
  if (al_eq(ftbl, sym("xa-need-norm"))) {
    const n = xaNormInstsLoop(insts, null);
    return xaPeepO2Run(n, xaO2BuildFwdLoop(n, null, 0n));
  } else {
    return xaPeepO2Run(insts, ftbl);
  }
}

/** Build the jump-threading table and execute one full O2 optimization pass over an IR stream. */
function xaPeepO2Pass(insts) {
  return head(xaPeepO2PassChg(insts));
}

/** Run two consecutive O2 peephole/threading/DCE passes so secondary simplifications converge. */
function xaPeepholeO2(insts) {
  const p1 = xaPeepO2PassChg(insts);
  if (al_truthy(tail(p1))) {
    return xaPeepO2Pass(head(p1));
  } else {
    return head(p1);
  }
}

/** Bitmask with bits 0..k-1 set: the GC slots a running count of k scans. */
function xaGcdLowmask(k) {
  if ((k <= 0n)) {
    return 0n;
  } else {
    return al_wrap((al_wrap((1n << (k & 63n))) - 1n));
  }
}

/** Count of slots needed to cover a slot mask: one plus the index of its highest set bit (0 when empty). */
function xaGcdHibit(m, i) {
  if ((m === 0n)) {
    return i;
  } else {
    return xaGcdHibit((m >> 1n), al_wrap((i + 1n)));
  }
}

/**
 * Memory operand of an IR instruction as (base disp width kind): kind 0 load, 1 validating 8-byte store,
 * 2 other store, 3 read-modify-write, 4 lea, 5 indexed (disp/width unknown); nil when it has none.
 */
function xaGcdMemop(ins) {
  const op = head(ins);
  switch (op) {
    case 2n:
    case 135n:
    case 143n:
    case 38n:
    {
      return [
        nth(2n, ins),
        nth(3n, ins),
        (() => {
          switch (op) {
            case 2n:
            {
              return 8n;
            }
            case 135n:
            {
              return 4n;
            }
            case 143n:
            {
              return 2n;
            }
            default:
            {
              return 1n;
            }
          }
        })(),
        0n
      ];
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
      return [
        nth(2n, ins),
        nth(3n, ins),
        (() => {
          switch (op) {
            case 106n:
            case 121n:
            case 127n:
            {
              return 32n;
            }
            case 81n:
            case 97n:
            case 134n:
            case 171n:
            {
              return 16n;
            }
            case 114n:
            case 126n:
            {
              return 4n;
            }
            default:
            {
              return 8n;
            }
          }
        })(),
        0n
      ];
    }
    case 3n:
    {
      return [nth(1n, ins), nth(2n, ins), 8n, 1n];
    }
    case 142n:
    {
      return [
        nth(1n, ins),
        nth(2n, ins),
        8n,
        ((al_equal(nth(3n, ins), 7n) || ((nth(3n, ins) & 7n) === 0n)) ? 1n : 2n)
      ];
    }
    case 39n:
    case 136n:
    case 144n:
    case 96n:
    case 98n:
    case 107n:
    case 115n:
    case 122n:
    case 128n:
    case 151n:
    {
      return [
        nth(1n, ins),
        nth(2n, ins),
        (() => {
          switch (op) {
            case 39n:
            {
              return 1n;
            }
            case 144n:
            {
              return 2n;
            }
            case 136n:
            case 115n:
            {
              return 4n;
            }
            case 96n:
            {
              return 8n;
            }
            case 98n:
            case 151n:
            {
              return 16n;
            }
            default:
            {
              return 32n;
            }
          }
        })(),
        2n
      ];
    }
    case 72n:
    case 73n:
    case 74n:
    {
      return [nth(1n, ins), nth(2n, ins), 8n, 3n];
    }
    case 14n:
    {
      return [nth(2n, ins), nth(3n, ins), 0n, 4n];
    }
    case 40n:
    case 42n:
    case 44n:
    case 120n:
    case 148n:
    {
      return [nth(2n, ins), null, null, 5n];
    }
    case 41n:
    case 43n:
    case 45n:
    {
      return [nth(1n, ins), null, null, 5n];
    }
    default:
    {
      return null;
    }
  }
}

/** Register operand positions (excluding memory bases) of a known IR opcode, or 'unk for an opcode the pass does not model. */
function xaGcdRegpos(op) {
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
    case 103n:
    case 104n:
    case 105n:
    case 142n:
    case 150n:
    {
      return null;
    }
    case 1n:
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
    case 77n:
    case 78n:
    case 139n:
    case 163n:
    {
      return [1n, 2n];
    }
    case 4n:
    case 10n:
    case 11n:
    case 12n:
    case 13n:
    case 31n:
    case 32n:
    case 33n:
    case 34n:
    case 35n:
    case 36n:
    case 15n:
    case 16n:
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
    case 70n:
    case 80n:
    case 84n:
    case 93n:
    case 132n:
    case 137n:
    case 138n:
    case 141n:
    case 177n:
    case 178n:
    {
      return [1n];
    }
    case 2n:
    case 14n:
    case 38n:
    case 135n:
    case 143n:
    {
      return [1n];
    }
    case 3n:
    case 39n:
    case 136n:
    case 144n:
    case 72n:
    case 73n:
    case 74n:
    {
      return [3n];
    }
    case 17n:
    case 71n:
    case 79n:
    case 92n:
    case 140n:
    {
      return [2n];
    }
    case 40n:
    case 42n:
    case 44n:
    case 120n:
    case 148n:
    {
      return [1n, 3n];
    }
    case 41n:
    case 43n:
    case 45n:
    {
      return [2n, 3n];
    }
    case 76n:
    case 145n:
    {
      return [2n, 3n];
    }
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
    case 94n:
    case 95n:
    case 96n:
    case 97n:
    case 98n:
    case 99n:
    case 100n:
    case 101n:
    case 102n:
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
    case 179n:
    {
      return null;
    }
    default:
    {
      return sym("unk");
    }
  }
}

/** True when register r occupies one of the given operand positions of ins. */
function xaGcdRegAtP(ins, poss, r) {
  if ((poss === null)) {
    return null;
  } else if (al_equal(nth(head(poss), ins), r)) {
    return true;
  } else {
    return xaGcdRegAtP(ins, tail(poss), r);
  }
}

/**
 * Slot mask of the rbp-relative byte range [lo, lo+w) inside the GC area of an n-slot frame, or -1 when the range
 * touches the count header or straddles the GC area boundary (0 when it lies wholly outside the area).
 */
function xaGcdRangeMask(lo, w, n) {
  const hi = al_wrap((lo + al_wrap((((w < 1n) ? 1n : w) - 1n))));
  const gclo = al_wrap((-8n - al_wrap((8n * n))));
  if ((lo >= 0n)) {
    return 0n;
  } else if ((hi < gclo)) {
    return 0n;
  } else if ((hi >= -8n)) {
    return -1n;
  } else if ((lo < gclo)) {
    return -1n;
  } else {
    const ihi = (al_wrap((-9n - lo)) >> 3n);
    const ilo = (al_wrap((-9n - hi)) >> 3n);
    return (xaGcdLowmask(al_wrap((ihi + 1n))) & (xaGcdLowmask(ilo) ^ -1n));
  }
}

/**
 * True when ins may sit between a slot-address lea and the call that consumes it: a simple move/lea/store that
 * neither reads nor overwrites any pending staged-pointer register.
 */
function xaGcdWindowOkP(ins, regs) {
  const op = head(ins);
  switch (op) {
    case 4n:
    case 15n:
    case 16n:
    case 70n:
    {
      return al_bool((!(al_truthy(xaSysMemq(nth(1n, ins), regs)))));
    }
    case 1n:
    {
      return (
        al_bool((!(al_truthy(xaSysMemq(nth(1n, ins), regs))))) &&
        al_bool((!(al_truthy(xaSysMemq(nth(2n, ins), regs)))))
      );
    }
    case 2n:
    case 14n:
    {
      return (
        al_bool((!(al_truthy(xaSysMemq(nth(1n, ins), regs))))) &&
        al_bool((!(al_truthy(xaSysMemq(nth(2n, ins), regs)))))
      );
    }
    case 3n:
    {
      return (
        al_bool((!(al_truthy(xaSysMemq(nth(1n, ins), regs))))) &&
        al_bool((!(al_truthy(xaSysMemq(nth(3n, ins), regs)))))
      );
    }
    case 142n:
    {
      return al_bool((!(al_truthy(xaSysMemq(nth(1n, ins), regs)))));
    }
    default:
    {
      return null;
    }
  }
}

/** Caller-saved registers that may carry a staged-argument slot pointer into the call that consumes it. */
function xaGcdScratchRegP(r) {
  return xaSysMemq(r, [0n, 1n, 2n, 6n, 7n, 8n, 9n, 10n, 11n]);
}

/** Jump tables emitted to the data section, as label -> list of target labels (data entries in forward order). */
function xaGcdJtables(ds, cur, acc) {
  if ((ds === null)) {
    return acc;
  } else if ((head(head(ds)) === 0n)) {
    return xaGcdJtables(tail(ds), nth(1n, head(ds)), acc);
  } else if (((head(head(ds)) === 47n) && (!(cur === null)))) {
    return xaGcdJtables(tail(ds), cur, mapPut(acc, cur, cons(nth(1n, head(ds)), (acc.has(cur) ? acc.get(cur) : null))));
  } else {
    return xaGcdJtables(tail(ds), null, acc);
  }
}

/** Data entries a function added to the module data accumulator: the prefix of CUR before OLD, in forward order. */
function xaGcdNewData(cur, old, acc) {
  if (((cur === null) || al_eq(cur, old))) {
    return acc;
  } else {
    return xaGcdNewData(tail(cur), old, cons(head(cur), acc));
  }
}

/**
 * Label pre-pass over the instruction chunks: (ids leas jmpr-p count), IDS numbering the function's labels 0, 1,
 * ... in order (map label -> id), LEAS the labels materialized by lea-rip, JMPR-P whether it has an indirect jump,
 * COUNT the number of label definitions (more than the size of IDS only if a label is defined twice).
 */
function xaGcdLabelIds(xs, chunks, k, ids, leas, jr) {
  if ((xs === null)) {
    if ((chunks === null)) {
      return [ids, leas, jr, k];
    } else {
      return xaGcdLabelIds(head(chunks), tail(chunks), k, ids, leas, jr);
    }
  } else if (al_eq(head(head(xs)), 0n)) {
    return xaGcdLabelIds(tail(xs), chunks, al_wrap((k + 1n)), mapPut(ids, head(tail(head(xs))), k), leas, jr);
  } else if (al_eq(head(head(xs)), 15n)) {
    return xaGcdLabelIds(tail(xs), chunks, k, ids, cons(head(tail(tail(head(xs)))), leas), jr);
  } else if (al_eq(head(head(xs)), 60n)) {
    return xaGcdLabelIds(tail(xs), chunks, k, ids, leas, true);
  } else {
    return xaGcdLabelIds(tail(xs), chunks, k, ids, leas, jr);
  }
}

/** Ids of the labels of a list that the function defines (address-taken code labels = possible landing pads). */
function xaGcdLocalIds(ls, ids, acc) {
  if ((ls === null)) {
    return acc;
  } else if ((ids.has(head(ls)) && (!(al_truthy(xaSysMemq(ids.get(head(ls)), acc)))))) {
    return xaGcdLocalIds(tail(ls), ids, cons(ids.get(head(ls)), acc));
  } else {
    return xaGcdLocalIds(tail(ls), ids, acc);
  }
}

/**
 * True when ins may disturb a jump-table dispatch register rb between its table load and the jmp-r: control flow,
 * an opcode the pass does not model, or any use of rb as a register operand or memory base.
 */
function xaGcdJtTouchP(ins, rb) {
  const op = head(ins);
  const rp = xaGcdRegpos(op);
  const mo = xaGcdMemop(ins);
  return al_or(
    xaSysMemq(op, [0n, 5n, 6n, 7n, 8n, 9n, 21n, 46n, 47n, 48n, 49n, 59n, 60n]),
    () => (
      al_eq(rp, sym("unk"))
        ? true
        : al_or(xaGcdRegAtP(ins, rp, rb), () => (al_bool((!(mo === null))) && al_equal(head(mo), rb)))
    )
  );
}

/** True when the instructions after a table load, up to K of them, reach the jmp-r JINS itself without disturbing rb. */
function xaGcdJtGapOkP(xs, jins, rb, k) {
  if ((xs === null)) {
    return null;
  } else if (al_eq(head(xs), jins)) {
    return true;
  } else if (((k <= 0n) || al_truthy(xaGcdJtTouchP(head(xs), rb)))) {
    return null;
  } else {
    return xaGcdJtGapOkP(tail(xs), jins, rb, al_wrap((k - 1n)));
  }
}

/**
 * True when TAIL (the instruction list from a lea-rip of a jump table) is exactly a dispatch through it ending at the
 * jmp-r JINS: lea-rip rA, table; mov rB, [rA + idx*8]; up to two instructions that leave rB alone; jmp-r rB.
 */
function xaGcdJtMatchP(tail_2, jins) {
  const lea = head(tail_2);
  const ld = (pairp(tail(tail_2)) ? head(tail(tail_2)) : null);
  return (
    pairp(ld)
      ? (
        al_eq(head(lea), 15n)
          ? (
            al_eq(head(ld), 44n)
              ? (
                al_equal(nth(2n, ld), nth(1n, lea))
                  ? (
                    al_equal(nth(1n, ld), nth(1n, jins))
                      ? xaGcdJtGapOkP(tail(tail(tail_2)), jins, nth(1n, jins), 2n)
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

/** Ids of a jump table's targets, or 'all when a target is not a label of this function. */
function xaGcdTableIds(ls, ids, acc) {
  if ((ls === null)) {
    return acc;
  } else if (ids.has(head(ls))) {
    return xaGcdTableIds(tail(ls), ids, cons(ids.get(head(ls)), acc));
  } else {
    return sym("all");
  }
}

/** Flush the pending GC slot effects as an event. */
function xaGcdFlush(gen, kill, evs) {
  if (((gen === 0n) && (kill === 0n))) {
    return evs;
  } else {
    return cons([0n, gen, kill], evs);
  }
}

/** Effect of an rbp-based memory operand (base disp width kind) or 'bail: (gen kill st). */
function xaGcdFwdRbp(ins, i, mo, gen, kill, st) {
  const m = xaGcdRangeMask(nth(1n, mo), nth(2n, mo), al_vec_ref(st, 2n));
  const knd = nth(3n, mo);
  const pregs = al_vec_ref(st, 5n);
  if (al_truthy(al_vec_ref(st, 4n))) {
    return sym("bail");
  } else if ((knd === 5n)) {
    return sym("bail");
  } else if ((m < 0n)) {
    return sym("bail");
  } else if ((m === 0n)) {
    return [gen, kill, st];
  } else if (((!(pregs === null)) && (!(knd === 4n)))) {
    return sym("bail");
  } else if ((knd === 0n)) {
    return [(gen | (m & (kill ^ -1n))), kill, st];
  } else if (((knd === 1n) && ((nth(1n, mo) & 7n) === 0n) && (m === (m & al_wrap((0n - m)))))) {
    return [gen, (kill | m), st];
  } else if (((knd === 4n) &&
    al_truthy(xaGcdScratchRegP(nth(1n, ins))) &&
    (!(al_truthy(xaSysMemq(nth(1n, ins), pregs)))))) {
    return [
      gen,
      kill,
      mapPut(mapPut(((pregs === null) ? mapPut(st, 11n, i) : st), 5n, cons(nth(1n, ins), pregs)), 6n, (al_vec_ref(st, 6n) | xaGcdLowmask(xaGcdHibit(m, 0n))))
    ];
  } else {
    return sym("bail");
  }
}

/** Effect of any other instruction (register operands, memory operands, lea-rip) or 'bail: (gen kill st). */
function xaGcdFwdMem(ins, i, gen, kill, st) {
  const rp = xaGcdRegpos(head(ins));
  const pregs = al_vec_ref(st, 5n);
  if (al_eq(rp, sym("unk"))) {
    return sym("bail");
  } else if (al_truthy(xaGcdRegAtP(ins, rp, 5n))) {
    return sym("bail");
  } else if (((!(pregs === null)) && (!(al_truthy(xaGcdWindowOkP(ins, pregs)))))) {
    return sym("bail");
  } else if (al_eq(head(ins), 15n)) {
    return [gen, kill, mapPut(st, 7n, nth(2n, ins))];
  } else {
    const mo = xaGcdMemop(ins);
    if ((mo === null)) {
      return [gen, kill, st];
    } else if (al_eq(head(mo), 4n)) {
      if (((nth(3n, mo) === 4n) && al_truthy(al_vec_ref(st, 4n)))) {
        return [gen, kill, st];
      } else {
        return sym("bail");
      }
    } else if (al_eq(head(mo), 5n)) {
      return xaGcdFwdRbp(ins, i, mo, gen, kill, st);
    } else {
      return [gen, kill, st];
    }
  }
}

/** Generic forward step through xa-gcd-fwd-mem. */
function xaGcdFwdGen(xs, i, gen, kill, evs, st) {
  const r = xaGcdFwdMem(head(xs), i, gen, kill, st);
  if (al_eq(r, sym("bail"))) {
    return sym("bail");
  } else if (al_eq(head(head(xs)), 15n)) {
    return xaGcdFwd(tail(xs), al_wrap((i + 1n)), nth(0n, r), nth(1n, r), evs, mapPut(nth(2n, r), 8n, xs));
  } else {
    return xaGcdFwd(tail(xs), al_wrap((i + 1n)), nth(0n, r), nth(1n, r), evs, nth(2n, r));
  }
}

/** Close a block at an exit: flush, emit the exit event and leave frame-dead mode (no staged pointer may be pending). */
function xaGcdFwdExit(xs, i, gen, kill, evs, st) {
  if ((!(al_vec_ref(st, 5n) === null))) {
    return sym("bail");
  } else {
    return xaGcdFwd(tail(xs), al_wrap((i + 1n)), 0n, 0n, cons([4n], xaGcdFlush(gen, kill, evs)), (al_truthy(al_vec_ref(st, 4n)) ? mapPut(st, 4n, null) : st));
  }
}

/**
 * Forward validation pass over the instruction chunks: checks every rbp use, records GC slot effects, labels,
 * branches, calls and exits as reversed events. Returns (events . instruction-count) or 'bail. Code after the
 * epilogue's mov rsp, rbp may only pop rbp, use non-rbp operands and leave the function.
 */
function xaGcdFwd(xs, i, gen, kill, evs, st) {
  if ((xs === null)) {
    const more = al_vec_ref(st, 9n);
    if ((!(more === null))) {
      return xaGcdFwd(head(more), i, gen, kill, evs, mapPut(st, 9n, tail(more)));
    } else if (((!(al_vec_ref(st, 5n) === null)) || al_truthy(al_vec_ref(st, 4n)))) {
      return sym("bail");
    } else {
      return cons(xaGcdFlush(gen, kill, evs), i);
    }
  } else {
    const ins = head(xs);
    const op = head(ins);
    switch (op) {
      case 10n:
      case 11n:
      case 12n:
      case 13n:
      case 31n:
      case 32n:
      case 33n:
      case 34n:
      case 35n:
      case 36n:
      case 4n:
      case 61n:
      case 62n:
      case 63n:
      case 64n:
      case 65n:
      case 66n:
      case 57n:
      case 58n:
      case 67n:
      case 18n:
      case 20n:
      case 70n:
      case 137n:
      case 138n:
      {
        if ((al_eq(head(tail(ins)), 5n) || (!(al_vec_ref(st, 5n) === null)))) {
          return xaGcdFwdGen(xs, i, gen, kill, evs, st);
        } else {
          return xaGcdFwd(tail(xs), al_wrap((i + 1n)), gen, kill, evs, st);
        }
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
      case 77n:
      case 78n:
      case 139n:
      case 163n:
      {
        if ((al_eq(head(tail(ins)), 5n) ||
          al_eq(head(tail(tail(ins))), 5n) ||
          (!(al_vec_ref(st, 5n) === null)))) {
          return xaGcdFwdGen(xs, i, gen, kill, evs, st);
        } else {
          return xaGcdFwd(tail(xs), al_wrap((i + 1n)), gen, kill, evs, st);
        }
      }
      case 2n:
      {
        const b = head(tail(tail(ins)));
        if ((al_eq(b, 5n) &&
          (al_vec_ref(st, 5n) === null) &&
          (!(al_truthy(al_vec_ref(st, 4n)))) &&
          (!(al_eq(head(tail(ins)), 5n))))) {
          const m = xaGcdRangeMask(nth(3n, ins), 8n, al_vec_ref(st, 2n));
          if ((m === 0n)) {
            return xaGcdFwd(tail(xs), al_wrap((i + 1n)), gen, kill, evs, st);
          } else if ((m > 0n)) {
            return xaGcdFwd(tail(xs), al_wrap((i + 1n)), (gen | (m & (kill ^ -1n))), kill, evs, st);
          } else {
            return sym("bail");
          }
        } else if ((al_eq(b, 5n) || al_eq(b, 4n) || al_eq(head(tail(ins)), 5n) || (!(al_vec_ref(st, 5n) === null)))) {
          return xaGcdFwdGen(xs, i, gen, kill, evs, st);
        } else {
          return xaGcdFwd(tail(xs), al_wrap((i + 1n)), gen, kill, evs, st);
        }
      }
      case 3n:
      {
        const b = head(tail(ins));
        if ((al_eq(b, 5n) &&
          (al_vec_ref(st, 5n) === null) &&
          (!(al_truthy(al_vec_ref(st, 4n)))) &&
          (!(al_eq(nth(3n, ins), 5n))))) {
          const m = xaGcdRangeMask(nth(2n, ins), 8n, al_vec_ref(st, 2n));
          if ((m === 0n)) {
            return xaGcdFwd(tail(xs), al_wrap((i + 1n)), gen, kill, evs, st);
          } else if (((m > 0n) && ((nth(2n, ins) & 7n) === 0n))) {
            return xaGcdFwd(tail(xs), al_wrap((i + 1n)), gen, (kill | m), evs, st);
          } else {
            return sym("bail");
          }
        } else if ((al_eq(b, 5n) || al_eq(b, 4n) || al_eq(nth(3n, ins), 5n) || (!(al_vec_ref(st, 5n) === null)))) {
          return xaGcdFwdGen(xs, i, gen, kill, evs, st);
        } else {
          return xaGcdFwd(tail(xs), al_wrap((i + 1n)), gen, kill, evs, st);
        }
      }
      case 0n:
      {
        if ((al_truthy(al_vec_ref(st, 4n)) || (!(al_vec_ref(st, 5n) === null)))) {
          return sym("bail");
        } else {
          return xaGcdFwd(tail(xs), al_wrap((i + 1n)), 0n, 0n, cons([1n, (al_vec_ref(st, 0n)).get(head(tail(ins))), i], xaGcdFlush(gen, kill, evs)), st);
        }
      }
      case 5n:
      case 6n:
      {
        const id = (al_vec_ref(st, 0n)).get(nth(2n, ins));
        if ((al_truthy(al_vec_ref(st, 4n)) || (!(al_vec_ref(st, 5n) === null)))) {
          return sym("bail");
        } else if ((!(id === null))) {
          return xaGcdFwd(tail(xs), al_wrap((i + 1n)), 0n, 0n, cons([2n, id, i], xaGcdFlush(gen, kill, evs)), st);
        } else if (al_truthy(al_vec_ref(st, 1n))) {
          return xaGcdFwd(tail(xs), al_wrap((i + 1n)), 0n, 0n, cons([7n, i, 0n], xaGcdFlush(gen, kill, evs)), st);
        } else {
          return xaGcdFwd(tail(xs), al_wrap((i + 1n)), gen, kill, evs, st);
        }
      }
      case 7n:
      case 8n:
      {
        const id = (al_vec_ref(st, 0n)).get(head(tail(ins)));
        if ((!(al_vec_ref(st, 5n) === null))) {
          return sym("bail");
        } else if ((!(id === null))) {
          if (al_truthy(al_vec_ref(st, 4n))) {
            return sym("bail");
          } else {
            return xaGcdFwd(tail(xs), al_wrap((i + 1n)), 0n, 0n, cons([3n, id, i], xaGcdFlush(gen, kill, evs)), st);
          }
        } else if ((al_truthy(al_vec_ref(st, 1n)) && (!(al_truthy(al_vec_ref(st, 4n)))))) {
          return xaGcdFwd(tail(xs), al_wrap((i + 1n)), 0n, 0n, cons([4n], cons([7n, i, 1n], xaGcdFlush(gen, kill, evs))), st);
        } else {
          return xaGcdFwdExit(xs, i, gen, kill, evs, st);
        }
      }
      case 60n:
      {
        if (((!(al_vec_ref(st, 5n) === null)) || al_eq(head(tail(ins)), 5n))) {
          return sym("bail");
        } else if (al_truthy(al_vec_ref(st, 4n))) {
          return xaGcdFwdExit(xs, i, gen, kill, evs, st);
        } else {
          const tl = al_vec_ref(st, 7n);
          const jt = al_vec_ref(st, 10n);
          const tids = (
            ((!(tl === null)) &&
              pairp(al_vec_ref(st, 8n)) &&
              jt.has(tl) &&
              al_truthy(xaGcdJtMatchP(al_vec_ref(st, 8n), ins)))
              ? xaGcdTableIds(jt.get(tl), al_vec_ref(st, 0n), null)
              : sym("all")
          );
          return xaGcdFwd(tail(xs), al_wrap((i + 1n)), 0n, 0n, cons([5n, tids, i], xaGcdFlush(gen, kill, evs)), st);
        }
      }
      case 9n:
      case 59n:
      {
        if (al_truthy(al_vec_ref(st, 4n))) {
          return sym("bail");
        } else if ((al_eq(op, 59n) && al_eq(head(tail(ins)), 5n))) {
          return sym("bail");
        } else {
          const sp = ((al_eq(op, 9n) && (al_vec_ref(st, 3n)).has(head(tail(ins)))) ? 2n : 1n);
          return xaGcdFwd(tail(xs), al_wrap((i + 1n)), 0n, 0n, cons(
            [6n, i, al_vec_ref(st, 6n), sp, ((al_vec_ref(st, 5n) === null) ? i : al_vec_ref(st, 11n))],
            xaGcdFlush(gen, kill, evs)
          ), ((al_vec_ref(st, 5n) === null) ? st : mapPut(mapPut(st, 5n, null), 6n, 0n)));
        }
      }
      case 21n:
      {
        if (al_truthy(al_vec_ref(st, 4n))) {
          return xaGcdFwdExit(xs, i, gen, kill, evs, st);
        } else {
          return sym("bail");
        }
      }
      case 46n:
      case 47n:
      case 48n:
      case 49n:
      {
        if (al_truthy(al_vec_ref(st, 4n))) {
          return sym("bail");
        } else {
          return xaGcdFwdExit(xs, i, gen, kill, evs, st);
        }
      }
      case 1n:
      {
        if ((al_eq(head(tail(ins)), 4n) && al_eq(head(tail(tail(ins))), 5n))) {
          if ((al_truthy(al_vec_ref(st, 4n)) || (!(al_vec_ref(st, 5n) === null)))) {
            return sym("bail");
          } else {
            return xaGcdFwd(tail(xs), al_wrap((i + 1n)), 0n, 0n, cons([4n], xaGcdFlush(gen, kill, evs)), mapPut(st, 4n, true));
          }
        } else if ((al_eq(head(tail(ins)), 5n) ||
          al_eq(head(tail(tail(ins))), 5n) ||
          (!(al_vec_ref(st, 5n) === null)))) {
          return xaGcdFwdGen(xs, i, gen, kill, evs, st);
        } else {
          return xaGcdFwd(tail(xs), al_wrap((i + 1n)), gen, kill, evs, st);
        }
      }
      case 19n:
      {
        if (al_eq(head(tail(ins)), 5n)) {
          if (al_truthy(al_vec_ref(st, 4n))) {
            return xaGcdFwd(tail(xs), al_wrap((i + 1n)), gen, kill, evs, st);
          } else {
            return sym("bail");
          }
        } else {
          return xaGcdFwdGen(xs, i, gen, kill, evs, st);
        }
      }
      default:
      {
        return xaGcdFwdGen(xs, i, gen, kill, evs, st);
      }
    }
  }
}

/**
 * Live-in of label id t while walking backward: this pass's value when the label was already visited and is
 * near (CUR lists the visited labels k, k+1, ... in order), else -1 - (the previous pass's value), flagging staleness.
 */
function xaGcdLv(t1, k, cur, old) {
  const d = al_wrap((t1 - k));
  if (((d >= 0n) && (d < 48n))) {
    return nth(d, cur);
  } else {
    return al_wrap((-1n - al_vec_ref(old, t1)));
  }
}

/** Union of the live-ins of a list of label ids as (mask . stale-p). */
function xaGcdLvUnion(ts, k, cur, old, acc, stale) {
  if ((ts === null)) {
    return cons(acc, stale);
  } else {
    const v = xaGcdLv(head(ts), k, cur, old);
    if ((v < 0n)) {
      return xaGcdLvUnion(tail(ts), k, cur, old, (acc | al_wrap((-1n - v))), true);
    } else {
      return xaGcdLvUnion(tail(ts), k, cur, old, (acc | v), stale);
    }
  }
}

/** List of label ids 0..n-1. */
function xaGcdIota(n, acc) {
  if ((n <= 0n)) {
    return acc;
  } else {
    return xaGcdIota(al_wrap((n - 1n)), cons(al_wrap((n - 1n)), acc));
  }
}

/**
 * Backward state vector: 0 old (previous pass values), 1 handler ids, 2 n labels, 3 changed-p, 4 stale-p.
 * One backward liveness pass over the reversed events. LIVE is the GC slot set live at the current point, K the id
 * of the nearest following label (its block region), CUR this pass's label values. Records every GC safepoint as
 * (vec idx live-after region ins) in program order, INS the index its count store goes before. Returns (vec cur entry-live records changed-p stale-p).
 */
function xaGcdBwd(evs, live, k, cur, recs, bs) {
  if ((evs === null)) {
    return [cur, live, recs, al_vec_ref(bs, 3n), al_vec_ref(bs, 4n)];
  } else {
    const e = head(evs);
    const tag = al_vec_ref(e, 0n);
    switch (tag) {
      case 0n:
      {
        return xaGcdBwd(tail(evs), (al_vec_ref(e, 1n) | (live & (al_vec_ref(e, 2n) ^ -1n))), k, cur, recs, bs);
      }
      case 1n:
      {
        const id = al_vec_ref(e, 1n);
        return xaGcdBwd(tail(evs), live, id, cons(live, cur), recs, (
          (al_truthy(al_vec_ref(bs, 3n)) || (live === al_vec_ref(al_vec_ref(bs, 0n), id)))
            ? bs
            : mapPut(bs, 3n, true)
        ));
      }
      case 2n:
      case 3n:
      {
        const v = xaGcdLv(al_vec_ref(e, 1n), k, cur, al_vec_ref(bs, 0n));
        return xaGcdBwd(tail(evs), (((tag === 2n) ? live : 0n) | ((v < 0n) ? al_wrap((-1n - v)) : v)), k, cur, recs, (((v < 0n) && (!(al_truthy(al_vec_ref(bs, 4n))))) ? mapPut(bs, 4n, true) : bs));
      }
      case 4n:
      {
        return xaGcdBwd(tail(evs), 0n, k, cur, recs, bs);
      }
      case 5n:
      {
        const u = xaGcdLvUnion((al_eq(al_vec_ref(e, 1n), sym("all")) ? xaGcdIota(al_vec_ref(bs, 2n), null) : al_vec_ref(e, 1n)), k, cur, al_vec_ref(bs, 0n), 0n, null);
        return xaGcdBwd(tail(evs), head(u), k, cur, recs, ((al_truthy(tail(u)) && (!(al_truthy(al_vec_ref(bs, 4n))))) ? mapPut(bs, 4n, true) : bs));
      }
      case 6n:
      {
        const hu = (
          (al_vec_ref(bs, 1n) === null)
            ? cons(0n, null)
            : xaGcdLvUnion(al_vec_ref(bs, 1n), k, cur, al_vec_ref(bs, 0n), 0n, null)
        );
        const la = ((live | al_vec_ref(e, 2n)) | head(hu));
        const bs1 = ((al_truthy(tail(hu)) && (!(al_truthy(al_vec_ref(bs, 4n))))) ? mapPut(bs, 4n, true) : bs);
        return xaGcdBwd(tail(evs), la, k, cur, (
          al_eq(al_vec_ref(e, 3n), 1n)
            ? cons([al_vec_ref(e, 1n), la, k, al_vec_ref(e, 4n)], recs)
            : recs
        ), bs1);
      }
      case 7n:
      {
        const hu = xaGcdLvUnion(al_vec_ref(bs, 1n), k, cur, al_vec_ref(bs, 0n), 0n, null);
        const la = ((al_eq(al_vec_ref(e, 2n), 0n) ? live : 0n) | head(hu));
        const bs1 = ((al_truthy(tail(hu)) && (!(al_truthy(al_vec_ref(bs, 4n))))) ? mapPut(bs, 4n, true) : bs);
        return xaGcdBwd(tail(evs), la, k, cur, cons([al_vec_ref(e, 1n), la, k, al_vec_ref(e, 1n)], recs), bs1);
      }
      default:
      {
        return xaGcdBwd(tail(evs), live, k, cur, recs, bs);
      }
    }
  }
}

/** Iterate backward passes to a fixed point; returns (entry-live . records) or nil after 40 passes. */
function xaGcdSolve(evs, nl, hids, old, n) {
  if ((n > 40n)) {
    return null;
  } else {
    const r = xaGcdBwd(evs, 0n, nl, null, null, [old, hids, nl, null, null]);
    if ((al_truthy(al_vec_ref(r, 3n)) && al_truthy(al_vec_ref(r, 4n)))) {
      return xaGcdSolve(evs, nl, hids, vec(...(al_vec_ref(r, 0n))), al_wrap((n + 1n)));
    } else {
      return cons(al_vec_ref(r, 1n), al_vec_ref(r, 2n));
    }
  }
}

/** List of k zeros. */
function xaGcdZeros(k, acc) {
  if ((k <= 0n)) {
    return acc;
  } else {
    return xaGcdZeros(al_wrap((k - 1n)), cons(0n, acc));
  }
}

/**
 * Decide the count stores over the GC safepoint records in program order. BASE here is the count floor F: the
 * count in [rbp-8] never drops below it and slots below it stay valid (filled by the prologue, always scanned). The
 * count known to be in [rbp-8] is F at every block region start (label) and the stored need after each store; a
 * safepoint whose live slots reach past it stores its need (F or one past its highest live slot) after nil-filling
 * every dead slot between F and the need. Returns the plan ((idx fills count) ...) in ascending instruction order.
 */
function xaGcdDecide(recs, l, rg, base, acc) {
  if ((recs === null)) {
    return reverse(acc);
  } else {
    const rc = head(recs);
    const l1 = (al_eq(al_vec_ref(rc, 2n), rg) ? l : base);
    const le = al_vec_ref(rc, 1n);
    const h = xaGcdHibit(le, 0n);
    const nd = ((h > base) ? h : base);
    if ((l1 >= nd)) {
      return xaGcdDecide(tail(recs), l1, al_vec_ref(rc, 2n), base, acc);
    } else {
      return xaGcdDecide(tail(recs), nd, al_vec_ref(rc, 2n), base, cons([al_vec_ref(rc, 3n), (xaGcdLowmask(nd) & ((le | xaGcdLowmask(base)) ^ -1n)), nd], acc));
    }
  }
}

/** Prepend nil stores for every slot in mask m (slot i lives at [rbp-16-8i]) onto a reversed accumulator. */
function xaGcdEmitFills(m, i, acc) {
  if ((m === 0n)) {
    return acc;
  } else if (((m & 1n) === 1n)) {
    return xaGcdEmitFills((m >> 1n), al_wrap((i + 1n)), cons([142n, 5n, al_wrap((-16n - al_wrap((8n * i)))), 7n], acc));
  } else {
    return xaGcdEmitFills((m >> 1n), al_wrap((i + 1n)), acc);
  }
}

/** Instruction indices of the labels, in id order (label events arrive in reverse program order, highest id first). */
function xaGcdLabelPos(evs, acc) {
  if ((evs === null)) {
    return acc;
  } else if (al_eq(al_vec_ref(head(evs), 0n), 1n)) {
    return xaGcdLabelPos(tail(evs), cons(al_vec_ref(head(evs), 2n), acc));
  } else {
    return xaGcdLabelPos(tail(evs), acc);
  }
}

/** Smallest index among label ids TS whose position is at or before instruction i, or -1. */
function xaGcdMinBack(ts, pos, i, acc) {
  if ((ts === null)) {
    return acc;
  } else {
    const q = al_vec_ref(pos, head(ts));
    return xaGcdMinBack(tail(ts), pos, i, (((q <= i) && ((acc < 0n) || (q < acc))) ? q : acc));
  }
}

/**
 * Back-edge intervals (start . end) of the event CFG: a local jump, jump-table jump (any label for 'all) or, with
 * landing pads HIDS, a safepoint that may reach a label at or before it closes a possible cycle [start, end].
 */
function xaGcdBackEdges(evs, pos, hids, all, acc) {
  if ((evs === null)) {
    return acc;
  } else {
    const e = head(evs);
    const tag = al_vec_ref(e, 0n);
    const b = (() => {
      switch (tag) {
        case 2n:
        case 3n:
        {
          if ((al_vec_ref(pos, al_vec_ref(e, 1n)) <= al_vec_ref(e, 2n))) {
            return al_vec_ref(pos, al_vec_ref(e, 1n));
          } else {
            return -1n;
          }
        }
        case 5n:
        {
          return xaGcdMinBack((al_eq(al_vec_ref(e, 1n), sym("all")) ? all : al_vec_ref(e, 1n)), pos, al_vec_ref(e, 2n), -1n);
        }
        case 6n:
        case 7n:
        {
          if ((hids === null)) {
            return -1n;
          } else {
            return xaGcdMinBack(hids, pos, al_vec_ref(e, 1n), -1n);
          }
        }
        default:
        {
          return -1n;
        }
      }
    })();
    return xaGcdBackEdges(tail(evs), pos, hids, all, ((b < 0n) ? acc : cons(cons(b, ((tag >= 6n) ? al_vec_ref(e, 1n) : al_vec_ref(e, 2n))), acc)));
  }
}

/**
 * True when position q starts a back-edge interval closed from hot code (before COLD): a loop head label. Jumps
 * from the out-of-line slow paths back into the body are returns from rare paths, not loops.
 */
function xaGcdLoopHeadP(q, ivs, cold) {
  if ((ivs === null)) {
    return null;
  } else if (((head(head(ivs)) === q) && (tail(head(ivs)) < cold))) {
    return true;
  } else {
    return xaGcdLoopHeadP(q, tail(ivs), cold);
  }
}

/**
 * Largest count needed by a hot GC safepoint record (before instruction COLD) in a loop head's block region (the
 * label opening its region is a back-edge target, so it runs on every iteration that passes the head), at least M.
 * Those needs become the count floor set once by the prologue instead of count stores repeated per iteration;
 * safepoints elsewhere in a loop (one arm of a dispatch, slow paths) keep count stores on their own paths.
 */
function xaGcdLoopFloor(recs, cold, ivs, pos, m) {
  if ((recs === null)) {
    return m;
  } else {
    const rc = head(recs);
    const h = xaGcdHibit(al_vec_ref(rc, 1n), 0n);
    const k = al_vec_ref(rc, 2n);
    return xaGcdLoopFloor(tail(recs), cold, ivs, pos, (
      ((h > m) &&
        (al_vec_ref(rc, 0n) < cold) &&
        (k > 0n) &&
        al_truthy(xaGcdLoopHeadP(al_vec_ref(pos, al_wrap((k - 1n))), ivs, cold)))
        ? h
        : m
    ));
  }
}

/** True when some GC safepoint record needs more than M slots. */
function xaGcdNeedsAboveP(recs, m) {
  if ((recs === null)) {
    return null;
  } else if ((xaGcdHibit(al_vec_ref(head(recs), 1n), 0n) > m)) {
    return true;
  } else {
    return xaGcdNeedsAboveP(tail(recs), m);
  }
}

/**
 * Push the instruction chunks onto the reversed accumulator ACC (the caller's code buffer), each planned
 * safepoint preceded by its nil fills and its count store.
 */
function xaGcdRewrite(xs, chunks, i, plan, acc) {
  if ((xs === null)) {
    if ((chunks === null)) {
      return acc;
    } else {
      return xaGcdRewrite(head(chunks), tail(chunks), i, plan, acc);
    }
  } else if ((plan === null)) {
    return xaGcdRewrite(null, chunks, i, plan, xaRevPrepend(xs, acc));
  } else if ((i === head(head(plan)))) {
    const p = head(plan);
    return xaGcdRewrite(tail(xs), chunks, al_wrap((i + 1n)), tail(plan), cons(head(xs), cons([142n, 5n, -8n, nth(2n, p)], xaGcdEmitFills(nth(1n, p), 0n, acc))));
  } else {
    return xaGcdRewrite(tail(xs), chunks, al_wrap((i + 1n)), plan, cons(head(xs), acc));
  }
}

/**
 * Entry point. CHUNKS: a counted function's instructions after its prologue, as a list of forward instruction lists
 * (numeric opcodes; anything else makes the pass decline); NS: its GC slot count (slot i at [rbp-16-8i]); BASE:
 * slots 0..BASE-1 the prologue always fills (saved callee roots); DNEW/DOLD: the module data accumulator after and
 * before the function was compiled (its jump tables are the data entries in between, read only when it has an
 * indirect jump); NOGC: call targets that can neither collect nor unwind (map label -> t, nil = none); COLD: index of the first
 * instruction of the out-of-line cold code (slow paths), or a huge number. Returns (initmask plan count) for
 * xa-gcd-rewrite, or nil when the pass does not apply (keep the full nil-filling prologue). COUNT, the count the
 * prologue pushes, is the floor F: the largest need of the hot-code safepoints that may repeat inside a loop (BASE
 * when none). INITMASK = every non-base slot below F plus the slots read before written; PLAN = the count stores
 * raising the count above F where needed. nil when F = NS (that is the full prologue). In a function that
 * materializes the address of one of its own labels (a catch landing pad), every call and external jump may also
 * enter every such label.
 */
function xaGcdRun(chunks, ns, base, dnew, dold, nogc, cold) {
  if (((ns <= base) || (ns > 50n) || (chunks === null))) {
    return null;
  } else {
    const lp = xaGcdLabelIds(head(chunks), tail(chunks), 0n, new Map(), null, null);
    const ids = head(lp);
    const hids = xaGcdLocalIds(nth(1n, lp), ids, null);
    const jt = (
      al_truthy(nth(2n, lp))
        ? xaGcdJtables(xaGcdNewData(dnew, dold, null), null, new Map())
        : new Map()
    );
    const st0 = [
      ids,
      al_bool((!(hids === null))),
      ns,
      ((nogc === null) ? new Map() : nogc),
      null,
      null,
      0n,
      null,
      null,
      tail(chunks),
      jt,
      0n
    ];
    const fw = xaGcdFwd(head(chunks), 0n, 0n, 0n, null, st0);
    if ((al_eq(fw, sym("bail")) || (!(nth(3n, lp) === al_len(ids))))) {
      return null;
    } else {
      const nl = al_len(ids);
      const sol = xaGcdSolve(head(fw), nl, hids, vec(...(xaGcdZeros(nl, null))), 0n);
      const fl = ((sol === null) ? ns : ((!(al_truthy(xaGcdNeedsAboveP(tail(sol), base)))) ? base : (() => {
        const pos = vec(...(xaGcdLabelPos(head(fw), null)));
        return xaGcdLoopFloor(tail(sol), cold, xaGcdBackEdges(head(fw), pos, hids, xaGcdIota(nl, null), null), pos, base);
      })()));
      if ((fl >= ns)) {
        return null;
      } else {
        return [
          ((xaGcdLowmask(fl) | head(sol)) & (xaGcdLowmask(base) ^ -1n)),
          xaGcdDecide(tail(sol), fl, -1n, fl, null),
          fl
        ];
      }
    }
  }
}

/** Format a [base +/- disp] memory operand in Intel-syntax GAS assembly. */
/** @param {bigint} base @param {bigint} disp @returns {string} */
function xaGasMem(base, disp) {
  const bn = xaRegName(base);
  if (al_equal(disp, 0n)) {
    return xaCat3("[", bn, "]");
  } else if ((disp > 0n)) {
    return xaCat5("[", bn, " + ", al_str(disp), "]");
  } else {
    const negd = (0n - disp);
    return xaCat5("[", bn, " - ", al_str(negd), "]");
  }
}

/** Format a scaled SIB [base + idx*scale +/- disp] memory operand in Intel-syntax GAS assembly. */
/** @param {bigint} base @param {bigint} idx @param {bigint} scale @param {bigint} disp @returns {string} */
function xaGasIdxmemDisp(base, idx, scale, disp) {
  const bn = xaRegName(base);
  const iname = xaRegName(idx);
  const idxpart = (al_equal(scale, 1n) ? iname : (iname + ("*" + al_str(scale))));
  const dpart = (al_equal(disp, 0n) ? "" : ((disp > 0n) ? (" + " + al_str(disp)) : (" - " + al_str((0n - disp)))));
  return ("[" + (bn + (" + " + (idxpart + (dpart + "]")))));
}

/** Format a raw string's bytes as a comma-separated decimal list for GAS .byte directives. */
/** @param {string} s @param {bigint} idx @param {bigint} lim @param {XaIrStrList} acc @returns {string} */
function xaGasBytesLoop(s, idx, lim, acc) {
  if ((idx >= lim)) {
    return xaJoinRev(acc);
  } else {
    const cc = al_at(s, idx);
    const piece = al_str(cc);
    if ((acc === null)) {
      return xaGasBytesLoop(s, al_wrap((idx + 1n)), lim, [piece]);
    } else {
      return xaGasBytesLoop(s, al_wrap((idx + 1n)), lim, cons(piece, cons(", ", acc)));
    }
  }
}

/** Map numeric ALU/shift/compare IR opcodes to their GAS Intel mnemonic strings. */
/** @param {bigint} op @returns {string} */
function xaGasAluOp(op) {
  switch (op) {
    case 23n:
    case 11n:
    {
      return "add";
    }
    case 24n:
    case 12n:
    {
      return "sub";
    }
    case 26n:
    case 31n:
    {
      return "and";
    }
    case 25n:
    case 32n:
    {
      return "or";
    }
    case 27n:
    case 33n:
    {
      return "xor";
    }
    case 29n:
    {
      return "adc";
    }
    case 30n:
    {
      return "sbb";
    }
    case 22n:
    case 10n:
    {
      return "cmp";
    }
    case 28n:
    case 13n:
    {
      return "test";
    }
    case 34n:
    {
      return "shl";
    }
    case 35n:
    {
      return "shr";
    }
    case 36n:
    {
      return "sar";
    }
    default:
    {
      return "imul";
    }
  }
}

/** Render a raw byte string as a GAS .byte directive line (or empty string if length 0). */
/** @param {string} s @returns {string} */
function xaGasAscii(s) {
  if ((al_len(s) === 0n)) {
    return "";
  } else {
    const body = xaGasBytesLoop(s, 0n, al_len(s), null);
    return xaCat3("  .byte ", body, "\n");
  }
}

/** Format a label ID as a GAS symbol name, prefixing numeric local labels with '.L'. */
function xaGasLbl(lbl) {
  if (numberp(lbl)) {
    return (".L" + al_str(lbl));
  } else {
    return lbl;
  }
}

/** Render one normalized x86-64 IR instruction as an Intel-syntax GAS assembly line. */
function xaGasInst(ins) {
  const op = head(ins);
  switch (op) {
    case 0n:
    {
      return (xaGasLbl(nth(1n, ins)) + ":\n");
    }
    case 1n:
    {
      return xaCat5("  mov ", xaRegName(nth(1n, ins)), ", ", xaRegName(nth(2n, ins)), "\n");
    }
    case 2n:
    {
      return xaGasRm("  mov ", nth(1n, ins), nth(2n, ins), nth(3n, ins));
    }
    case 3n:
    {
      return xaGasMr("  mov qword ptr ", nth(1n, ins), nth(2n, ins), xaRegName(nth(3n, ins)));
    }
    case 4n:
    {
      return xaCat5("  mov ", xaRegName(nth(1n, ins)), ", ", al_str(nth(2n, ins)), "\n");
    }
    case 5n:
    case 6n:
    {
      return xaCat5("  j", nth(1n, ins), " ", xaGasLbl(nth(2n, ins)), "\n");
    }
    case 7n:
    case 8n:
    {
      return xaCat3("  jmp ", xaGasLbl(nth(1n, ins)), "\n");
    }
    case 9n:
    {
      return xaCat3("  call ", xaGasLbl(nth(1n, ins)), "\n");
    }
    case 10n:
    case 11n:
    case 12n:
    case 13n:
    case 31n:
    case 32n:
    case 33n:
    case 34n:
    case 35n:
    case 36n:
    {
      return xaGasAluLine(("  " + xaGasAluOp(op)), xaRegName(nth(1n, ins)), al_str(nth(2n, ins)));
    }
    case 14n:
    {
      return xaGasLearm(nth(1n, ins), nth(2n, ins), nth(3n, ins));
    }
    case 15n:
    {
      return xaCat5("  lea ", xaRegName(nth(1n, ins)), ", [rip + ", xaGasLbl(nth(2n, ins)), "]\n");
    }
    case 16n:
    {
      return xaCat5("  mov ", xaRegName(nth(1n, ins)), ", qword ptr [rip + ", xaGasLbl(nth(2n, ins)), "]\n");
    }
    case 17n:
    {
      return xaCat5("  mov qword ptr [rip + ", xaGasLbl(nth(1n, ins)), "], ", xaRegName(nth(2n, ins)), "\n");
    }
    case 18n:
    {
      return xaCat3("  push ", xaRegName(nth(1n, ins)), "\n");
    }
    case 19n:
    {
      return xaCat3("  pop ", xaRegName(nth(1n, ins)), "\n");
    }
    case 20n:
    {
      return xaCat3("  push ", al_str(nth(1n, ins)), "\n");
    }
    case 21n:
    {
      return "  ret\n";
    }
    case 38n:
    {
      return xaGasMovzxrm(nth(1n, ins), nth(2n, ins), nth(3n, ins));
    }
    case 39n:
    {
      return xaGasMr("  mov byte ptr ", nth(1n, ins), nth(2n, ins), xaReg8Name(nth(3n, ins)));
    }
    case 40n:
    {
      return xaGasRxDisp("  movzx ", xaRegName(nth(1n, ins)), ", byte ptr ", nth(2n, ins), nth(3n, ins), 1n, xaIdxDisp(ins));
    }
    case 41n:
    {
      return xaGasXrDisp("  mov byte ptr ", nth(1n, ins), nth(2n, ins), 1n, xaIdxDisp(ins), xaReg8Name(nth(3n, ins)));
    }
    case 42n:
    {
      return xaGasRxDisp("  mov ", xaReg32Name(nth(1n, ins)), ", dword ptr ", nth(2n, ins), nth(3n, ins), 4n, xaIdxDisp(ins));
    }
    case 43n:
    {
      return xaGasXrDisp("  mov dword ptr ", nth(1n, ins), nth(2n, ins), 4n, xaIdxDisp(ins), xaReg32Name(nth(3n, ins)));
    }
    case 44n:
    {
      return xaGasRxDisp("  mov ", xaRegName(nth(1n, ins)), ", qword ptr ", nth(2n, ins), nth(3n, ins), 8n, xaIdxDisp(ins));
    }
    case 45n:
    {
      return xaGasXrDisp("  mov qword ptr ", nth(1n, ins), nth(2n, ins), 8n, xaIdxDisp(ins), xaRegName(nth(3n, ins)));
    }
    case 46n:
    {
      return xaCat3("  .quad ", al_str(nth(1n, ins)), "\n");
    }
    case 47n:
    {
      return xaCat3("  .quad ", xaGasLbl(nth(1n, ins)), "\n");
    }
    case 48n:
    {
      return xaGasAscii(nth(1n, ins));
    }
    case 49n:
    {
      return xaCat3("  .zero ", al_str(nth(1n, ins)), "\n");
    }
    case 50n:
    {
      return "  .p2align 3\n";
    }
    case 51n:
    {
      return "  .p2align 4\n";
    }
    case 52n:
    {
      return "  cqo\n";
    }
    case 53n:
    {
      return "  syscall\n";
    }
    case 54n:
    {
      return "  rep movsb\n";
    }
    case 55n:
    {
      return "  rep movsq\n";
    }
    case 56n:
    {
      return xaCat5("  mov ", xaReg32Name(nth(1n, ins)), ", ", xaReg32Name(nth(2n, ins)), "\n");
    }
    case 135n:
    {
      return xaCat5("  mov ", xaReg32Name(nth(1n, ins)), ", dword ptr ", xaGasMem(nth(2n, ins), nth(3n, ins)), "\n");
    }
    case 136n:
    {
      return xaCat5("  mov dword ptr ", xaGasMem(nth(1n, ins), nth(2n, ins)), ", ", xaReg32Name(nth(3n, ins)), "\n");
    }
    case 137n:
    {
      return xaCat5("  ror ", xaReg32Name(nth(1n, ins)), ", ", al_str(nth(2n, ins)), "\n");
    }
    case 138n:
    {
      return xaCat3("  bswap ", xaReg32Name(nth(1n, ins)), "\n");
    }
    case 57n:
    {
      return xaCat3("  shl ", xaRegName(nth(1n, ins)), ", cl\n");
    }
    case 58n:
    {
      return xaCat3("  shr ", xaRegName(nth(1n, ins)), ", cl\n");
    }
    case 59n:
    {
      return xaCat3("  call ", xaRegName(nth(1n, ins)), "\n");
    }
    case 60n:
    {
      return xaCat3("  jmp ", xaRegName(nth(1n, ins)), "\n");
    }
    case 61n:
    {
      return xaCat3("  neg ", xaRegName(nth(1n, ins)), "\n");
    }
    case 62n:
    {
      return xaCat3("  not ", xaRegName(nth(1n, ins)), "\n");
    }
    case 63n:
    {
      return xaCat3("  mul ", xaRegName(nth(1n, ins)), "\n");
    }
    case 64n:
    {
      return xaCat3("  imul ", xaRegName(nth(1n, ins)), "\n");
    }
    case 65n:
    {
      return xaCat3("  div ", xaRegName(nth(1n, ins)), "\n");
    }
    case 66n:
    {
      return xaCat3("  idiv ", xaRegName(nth(1n, ins)), "\n");
    }
    case 67n:
    {
      return xaCat3("  sar ", xaRegName(nth(1n, ins)), ", cl\n");
    }
    case 68n:
    {
      return "  rdtsc\n";
    }
    case 69n:
    {
      return xaCat5("  popcnt ", xaRegName(nth(1n, ins)), ", ", xaRegName(nth(2n, ins)), "\n");
    }
    case 70n:
    {
      return xaCat5("  mov ", xaRegName(nth(1n, ins)), ", qword ptr gs:[", al_str(nth(2n, ins)), "]\n");
    }
    case 71n:
    {
      return xaCat5("  mov qword ptr gs:[", al_str(nth(1n, ins)), "], ", xaRegName(nth(2n, ins)), "\n");
    }
    case 72n:
    {
      return xaGasMr("  lock xadd qword ptr ", nth(1n, ins), nth(2n, ins), xaRegName(nth(3n, ins)));
    }
    case 73n:
    {
      return xaGasMr("  lock xchg qword ptr ", nth(1n, ins), nth(2n, ins), xaRegName(nth(3n, ins)));
    }
    case 74n:
    {
      return xaGasMr("  lock cmpxchg qword ptr ", nth(1n, ins), nth(2n, ins), xaRegName(nth(3n, ins)));
    }
    case 75n:
    {
      return "  pause\n";
    }
    case 76n:
    {
      return xaCat5("  cmov", nth(1n, ins), " ", xaRegName(nth(2n, ins)), xaCat3(", ", xaRegName(nth(3n, ins)), "\n"));
    }
    case 77n:
    {
      return xaCat5("  imul ", xaRegName(nth(1n, ins)), ", ", xaRegName(nth(2n, ins)), xaCat3(", ", al_str(nth(3n, ins)), "\n"));
    }
    case 78n:
    {
      return xaCat5("  bsf ", xaRegName(nth(1n, ins)), ", ", xaRegName(nth(2n, ins)), "\n");
    }
    case 139n:
    {
      return xaCat5("  bsr ", xaRegName(nth(1n, ins)), ", ", xaRegName(nth(2n, ins)), "\n");
    }
    case 79n:
    {
      return xaCat5("  movq ", xaXmmName(nth(1n, ins)), ", ", xaRegName(nth(2n, ins)), "\n");
    }
    case 80n:
    {
      return xaCat5("  movq ", xaRegName(nth(1n, ins)), ", ", xaXmmName(nth(2n, ins)), "\n");
    }
    case 81n:
    {
      return xaGasMovdquxm(nth(1n, ins), nth(2n, ins), nth(3n, ins));
    }
    case 82n:
    {
      return xaGasXx("  pcmpeqb ", nth(1n, ins), nth(2n, ins));
    }
    case 83n:
    {
      return xaGasXx("  por ", nth(1n, ins), nth(2n, ins));
    }
    case 84n:
    {
      return xaCat5("  pmovmskb ", xaReg32Name(nth(1n, ins)), ", ", xaXmmName(nth(2n, ins)), "\n");
    }
    case 85n:
    {
      return xaGasXx("  punpcklqdq ", nth(1n, ins), nth(2n, ins));
    }
    case 86n:
    {
      return xaGasXx("  addsd ", nth(1n, ins), nth(2n, ins));
    }
    case 87n:
    {
      return xaGasXx("  subsd ", nth(1n, ins), nth(2n, ins));
    }
    case 88n:
    {
      return xaGasXx("  mulsd ", nth(1n, ins), nth(2n, ins));
    }
    case 89n:
    {
      return xaGasXx("  divsd ", nth(1n, ins), nth(2n, ins));
    }
    case 90n:
    {
      return xaGasXx("  sqrtsd ", nth(1n, ins), nth(2n, ins));
    }
    case 91n:
    {
      return xaGasXx("  ucomisd ", nth(1n, ins), nth(2n, ins));
    }
    case 92n:
    {
      return xaCat5("  cvtsi2sd ", xaXmmName(nth(1n, ins)), ", ", xaRegName(nth(2n, ins)), "\n");
    }
    case 93n:
    {
      return xaCat5("  cvttsd2si ", xaRegName(nth(1n, ins)), ", ", xaXmmName(nth(2n, ins)), "\n");
    }
    case 94n:
    {
      return xaGasXx("  movsd ", nth(1n, ins), nth(2n, ins));
    }
    case 95n:
    {
      return xaGasMovsdxm(nth(1n, ins), nth(2n, ins), nth(3n, ins));
    }
    case 96n:
    {
      return xaGasMr("  movsd qword ptr ", nth(1n, ins), nth(2n, ins), xaXmmName(nth(3n, ins)));
    }
    case 97n:
    {
      return xaGasXm("  movupd ", "xmmword ptr ", nth(1n, ins), nth(2n, ins), nth(3n, ins));
    }
    case 98n:
    {
      return xaGasMr("  movupd xmmword ptr ", nth(1n, ins), nth(2n, ins), xaXmmName(nth(3n, ins)));
    }
    case 99n:
    {
      return xaGasXx("  addpd ", nth(1n, ins), nth(2n, ins));
    }
    case 100n:
    {
      return xaGasXx("  mulpd ", nth(1n, ins), nth(2n, ins));
    }
    case 101n:
    {
      return xaGasXx("  unpcklpd ", nth(1n, ins), nth(2n, ins));
    }
    case 102n:
    {
      return xaGasXx("  unpckhpd ", nth(1n, ins), nth(2n, ins));
    }
    case 103n:
    {
      return "  cpuid\n";
    }
    case 104n:
    {
      return "  xgetbv\n";
    }
    case 105n:
    {
      return "  vzeroupper\n";
    }
    case 106n:
    {
      return xaGasYm("  vmovupd ", "ymmword ptr ", nth(1n, ins), nth(2n, ins), nth(3n, ins));
    }
    case 107n:
    {
      return xaGasMr("  vmovupd ymmword ptr ", nth(1n, ins), nth(2n, ins), xaYmmName(nth(3n, ins)));
    }
    case 108n:
    {
      return xaGasYyy("  vaddpd ", nth(1n, ins), nth(2n, ins), nth(3n, ins));
    }
    case 109n:
    {
      return xaGasYyy("  vmulpd ", nth(1n, ins), nth(2n, ins), nth(3n, ins));
    }
    case 110n:
    {
      return xaGasYyy("  vfmadd231pd ", nth(1n, ins), nth(2n, ins), nth(3n, ins));
    }
    case 111n:
    {
      return xaGasYm("  vbroadcastsd ", "qword ptr ", nth(1n, ins), nth(2n, ins), nth(3n, ins));
    }
    case 112n:
    {
      return xaCat5("  vextractf128 ", xaXmmName(nth(1n, ins)), ", ", xaYmmName(nth(2n, ins)), xaCat3(", ", al_str(nth(3n, ins)), "\n"));
    }
    case 113n:
    {
      return xaGasYyy("  vpxor ", nth(1n, ins), nth(2n, ins), nth(3n, ins));
    }
    case 114n:
    {
      return xaGasXm("  movss ", "dword ptr ", nth(1n, ins), nth(2n, ins), nth(3n, ins));
    }
    case 115n:
    {
      return xaGasMr("  movss dword ptr ", nth(1n, ins), nth(2n, ins), xaXmmName(nth(3n, ins)));
    }
    case 116n:
    {
      return xaGasXx("  cvtss2sd ", nth(1n, ins), nth(2n, ins));
    }
    case 117n:
    {
      return xaGasXx("  cvtsd2ss ", nth(1n, ins), nth(2n, ins));
    }
    case 118n:
    {
      return xaGasXx("  addss ", nth(1n, ins), nth(2n, ins));
    }
    case 119n:
    {
      return xaGasXx("  mulss ", nth(1n, ins), nth(2n, ins));
    }
    case 120n:
    {
      return xaGasRxDisp("  movsxd ", xaRegName(nth(1n, ins)), ", dword ptr ", nth(2n, ins), nth(3n, ins), 4n, xaIdxDisp(ins));
    }
    case 121n:
    {
      return xaGasYm("  vmovups ", "ymmword ptr ", nth(1n, ins), nth(2n, ins), nth(3n, ins));
    }
    case 134n:
    {
      return xaGasYm("  vcvtps2pd ", "xmmword ptr ", nth(1n, ins), nth(2n, ins), nth(3n, ins));
    }
    case 122n:
    {
      return xaGasMr("  vmovups ymmword ptr ", nth(1n, ins), nth(2n, ins), xaYmmName(nth(3n, ins)));
    }
    case 123n:
    {
      return xaGasYyy("  vaddps ", nth(1n, ins), nth(2n, ins), nth(3n, ins));
    }
    case 124n:
    {
      return xaGasYyy("  vmulps ", nth(1n, ins), nth(2n, ins), nth(3n, ins));
    }
    case 125n:
    {
      return xaGasYyy("  vfmadd231ps ", nth(1n, ins), nth(2n, ins), nth(3n, ins));
    }
    case 126n:
    {
      return xaGasYm("  vbroadcastss ", "dword ptr ", nth(1n, ins), nth(2n, ins), nth(3n, ins));
    }
    case 127n:
    {
      return xaGasYm("  vmovdqu ", "ymmword ptr ", nth(1n, ins), nth(2n, ins), nth(3n, ins));
    }
    case 128n:
    {
      return xaGasMr("  vmovdqu ymmword ptr ", nth(1n, ins), nth(2n, ins), xaYmmName(nth(3n, ins)));
    }
    case 129n:
    {
      return xaGasYyy("  vpaddd ", nth(1n, ins), nth(2n, ins), nth(3n, ins));
    }
    case 130n:
    {
      return xaGasYyy("  vpmulld ", nth(1n, ins), nth(2n, ins), nth(3n, ins));
    }
    case 131n:
    {
      return xaGasYyy("  vpcmpeqb ", nth(1n, ins), nth(2n, ins), nth(3n, ins));
    }
    case 132n:
    {
      return xaCat5("  vpmovmskb ", xaReg32Name(nth(1n, ins)), ", ", xaYmmName(nth(2n, ins)), "\n");
    }
    case 133n:
    {
      return xaCat5("  vpbroadcastb ", xaYmmName(nth(1n, ins)), ", ", xaXmmName(nth(2n, ins)), "\n");
    }
    case 140n:
    {
      return xaCat5("  set", nth(1n, ins), " ", xaReg8Name(nth(2n, ins)), "\n");
    }
    case 141n:
    {
      return xaCat5("  movzx ", xaReg32Name(nth(1n, ins)), ", ", xaReg8Name(nth(1n, ins)), "\n");
    }
    case 142n:
    {
      return xaGasMr("  mov qword ptr ", nth(1n, ins), nth(2n, ins), al_str(nth(3n, ins)));
    }
    case 143n:
    {
      return xaCat5("  movsx ", xaRegName(nth(1n, ins)), ", word ptr ", xaGasMem(nth(2n, ins), nth(3n, ins)), "\n");
    }
    case 144n:
    {
      return xaGasMr("  mov word ptr ", nth(1n, ins), nth(2n, ins), xaReg16Name(nth(3n, ins)));
    }
    case 145n:
    {
      return xaGasMovsxRr(nth(1n, ins), nth(2n, ins), nth(3n, ins));
    }
    case 148n:
    {
      return xaCat5("  lea ", xaRegName(nth(1n, ins)), ", ", xaGasIdxmemDisp(nth(2n, ins), nth(3n, ins), al_wrap((1n << (nth(4n, ins) & 63n))), nth(5n, ins)), "\n");
    }
    case 150n:
    {
      return xaCat5("  mov qword ptr gs:[", al_str(nth(1n, ins)), "], ", al_str(nth(2n, ins)), "\n");
    }
    case 151n:
    {
      return xaGasMr("  movdqu xmmword ptr ", nth(1n, ins), nth(2n, ins), xaXmmName(nth(3n, ins)));
    }
    case 152n:
    {
      return xaGasXx("  movdqa ", nth(1n, ins), nth(2n, ins));
    }
    case 153n:
    {
      return xaGasXx("  punpckhqdq ", nth(1n, ins), nth(2n, ins));
    }
    case 154n:
    {
      return xaGasXx("  paddd ", nth(1n, ins), nth(2n, ins));
    }
    case 179n:
    {
      return xaGasXx("  paddb ", nth(1n, ins), nth(2n, ins));
    }
    case 155n:
    {
      return xaCat5("  pshufd ", xaXmmName(nth(1n, ins)), ", ", xaXmmName(nth(2n, ins)), xaCat3(", ", al_str(nth(3n, ins)), "\n"));
    }
    case 156n:
    {
      return xaGasXx("  pshufb ", nth(1n, ins), nth(2n, ins));
    }
    case 157n:
    {
      return xaCat5("  palignr ", xaXmmName(nth(1n, ins)), ", ", xaXmmName(nth(2n, ins)), xaCat3(", ", al_str(nth(3n, ins)), "\n"));
    }
    case 158n:
    {
      return xaCat5("  sha256rnds2 ", xaXmmName(nth(1n, ins)), ", ", xaXmmName(nth(2n, ins)), ", xmm0\n");
    }
    case 159n:
    {
      return xaGasXx("  sha256msg1 ", nth(1n, ins), nth(2n, ins));
    }
    case 160n:
    {
      return xaGasXx("  sha256msg2 ", nth(1n, ins), nth(2n, ins));
    }
    case 161n:
    {
      return xaGasXxx("  vfmadd231sd ", nth(1n, ins), nth(2n, ins), nth(3n, ins));
    }
    case 162n:
    {
      return xaGasXxx("  vfmadd231ss ", nth(1n, ins), nth(2n, ins), nth(3n, ins));
    }
    case 163n:
    {
      return xaCat5("  xor ", xaReg32Name(nth(1n, ins)), ", ", xaReg32Name(nth(2n, ins)), "\n");
    }
    case 164n:
    {
      return xaCat5("  vmovapd ", xaYmmName(nth(1n, ins)), ", ", xaYmmName(nth(2n, ins)), "\n");
    }
    case 165n:
    {
      return xaCat5("  vbroadcastsd ", xaYmmName(nth(1n, ins)), ", ", xaXmmName(nth(2n, ins)), "\n");
    }
    case 166n:
    {
      return xaCat5("  vbroadcastss ", xaYmmName(nth(1n, ins)), ", ", xaXmmName(nth(2n, ins)), "\n");
    }
    case 167n:
    {
      return xaCat5("  vcvtps2pd ", xaYmmName(nth(1n, ins)), ", ", xaXmmName(nth(2n, ins)), "\n");
    }
    case 168n:
    {
      return xaGasXx("  pxor ", nth(1n, ins), nth(2n, ins));
    }
    case 169n:
    {
      return xaGasXx("  addps ", nth(1n, ins), nth(2n, ins));
    }
    case 170n:
    {
      return xaGasXx("  mulps ", nth(1n, ins), nth(2n, ins));
    }
    case 171n:
    {
      return xaGasYm("  vpmovsxdq ", "xmmword ptr ", nth(1n, ins), nth(2n, ins), nth(3n, ins));
    }
    case 172n:
    {
      return xaGasYyy("  vpaddq ", nth(1n, ins), nth(2n, ins), nth(3n, ins));
    }
    case 173n:
    {
      return xaCat5("  vpmovsxdq ", xaYmmName(nth(1n, ins)), ", ", xaXmmName(nth(2n, ins)), "\n");
    }
    case 174n:
    {
      return xaGasYyy("  vpor ", nth(1n, ins), nth(2n, ins), nth(3n, ins));
    }
    case 175n:
    {
      return xaGasYyy("  vfmadd213pd ", nth(1n, ins), nth(2n, ins), nth(3n, ins));
    }
    case 176n:
    {
      return xaGasYyy("  vfmadd213ps ", nth(1n, ins), nth(2n, ins), nth(3n, ins));
    }
    case 177n:
    {
      return xaCat3("  rdgsbase ", xaRegName(nth(1n, ins)), "\n");
    }
    case 178n:
    {
      return xaCat3("  wrgsbase ", xaRegName(nth(1n, ins)), "\n");
    }
    default:
    {
      return xaGasAluLine(("  " + xaGasAluOp(op)), xaRegName(nth(1n, ins)), xaRegName(nth(2n, ins)));
    }
  }
}

/** Render a register-to-register sign-extension (8/16/32 -> 64) in Intel-syntax GAS. */
function xaGasMovsxRr(wty, rd, rs) {
  const dn = xaRegName(rd);
  switch (wty) {
    case 32n:
    {
      return xaCat5("  movsxd ", dn, ", ", xaReg32Name(rs), "\n");
    }
    case 16n:
    {
      return xaCat5("  movsx ", dn, ", ", xaReg16Name(rs), "\n");
    }
    default:
    {
      return xaCat5("  movsx ", dn, ", ", xaReg8Name(rs), "\n");
    }
  }
}

/** Render a 64-bit memory-to-register load instruction line in Intel-syntax GAS. */
function xaGasRm(pfx, dst, base, disp) {
  const m = xaGasMem(base, disp);
  return xaCat5(pfx, xaRegName(dst), ", qword ptr ", m, "\n");
}

/** Render a base+disp lea instruction line in Intel-syntax GAS. */
function xaGasLearm(dst, base, disp) {
  const m = xaGasMem(base, disp);
  return xaCat5("  lea ", xaRegName(dst), ", ", m, "\n");
}

/** Render a register/immediate-to-memory store instruction line in Intel-syntax GAS. */
function xaGasMr(pfx, base, disp, rname) {
  const m = xaGasMem(base, disp);
  return xaCat5(pfx, m, ", ", rname, "\n");
}

/** Render an indexed SIB memory-to-register load with optional displacement in GAS. */
function xaGasRxDisp(pfx, rname, mid, base, idx, sc, disp) {
  const m = xaGasIdxmemDisp(base, idx, sc, disp);
  return xaCat5(pfx, rname, mid, m, "\n");
}

/** Render an indexed SIB register-to-memory store with optional displacement in GAS. */
function xaGasXrDisp(pfx, base, idx, sc, disp, rname) {
  const m = xaGasIdxmemDisp(base, idx, sc, disp);
  return xaCat5(pfx, m, ", ", rname, "\n");
}

/** Render a zero-extending byte memory load (movzx r64, byte ptr [base+disp]) in GAS. */
function xaGasMovzxrm(dst, base, disp) {
  const m = xaGasMem(base, disp);
  return xaCat5("  movzx ", xaRegName(dst), ", byte ptr ", m, "\n");
}

/** Render an XMM memory-load instruction line with explicit pointer width in GAS. */
function xaGasXm(pfx, ptr, xmm, base, disp) {
  const m = xaGasMem(base, disp);
  return xaCat5(pfx, xaXmmName(xmm), (", " + ptr), m, "\n");
}

/** Render an unaligned 128-bit movdqu XMM load in Intel-syntax GAS. */
function xaGasMovdquxm(xmm, base, disp) {
  return xaGasXm("  movdqu ", "xmmword ptr ", xmm, base, disp);
}

/** Render a scalar 64-bit movsd XMM load in Intel-syntax GAS. */
function xaGasMovsdxm(xmm, base, disp) {
  return xaGasXm("  movsd ", "qword ptr ", xmm, base, disp);
}

/** Render a two-operand XMM-to-XMM SSE instruction line in Intel-syntax GAS. */
function xaGasXx(pfx, xdst, xsrc) {
  return xaCat5(pfx, xaXmmName(xdst), ", ", xaXmmName(xsrc), "\n");
}

/** Render a YMM memory-load/broadcast AVX instruction line in Intel-syntax GAS. */
function xaGasYm(pfx, ptr, ymm, base, disp) {
  const m = xaGasMem(base, disp);
  return xaCat5(pfx, xaYmmName(ymm), (", " + ptr), m, "\n");
}

/** Render a three-operand YMM AVX/AVX2/FMA instruction line in Intel-syntax GAS. */
function xaGasYyy(pfx, ydst, ysrc1, ysrc2) {
  return xaCat5(pfx, xaYmmName(ydst), ", ", xaYmmName(ysrc1), xaCat3(", ", xaYmmName(ysrc2), "\n"));
}

/** Render a scalar three-operand VEX instruction with XMM operands in Intel syntax. */
function xaGasXxx(pfx, dst, src1, src2) {
  return xaCat5(pfx, xaXmmName(dst), ", ", xaXmmName(src1), xaCat3(", ", xaXmmName(src2), "\n"));
}

/** Format a generic two-operand Intel-syntax GAS ALU instruction line. */
/** @param {string} pfx @param {string} lhs @param {string} rhs @returns {string} */
function xaGasAluLine(pfx, lhs, rhs) {
  const head_2 = (pfx + " ");
  const tail_2 = (", " + rhs);
  return xaCat4(head_2, lhs, tail_2, "\n");
}

/** Tail-recursively render an entire normalized IR list into Intel-syntax GAS text. */
/** @param {readonly unknown[]} insts @param {XaIrStrList} acc @returns {string} */
function xaEmitGasLoop(insts, acc) {
  if ((insts === null)) {
    return xaJoinRev(acc);
  } else {
    return xaEmitGasLoop(tail(insts), cons(xaGasInst(head(insts)), acc));
  }
}

/** Emit a complete Linux x86-64 .s assembly file (.text, .data, .bss) for optional GAS cross-checks. */
/** @param {readonly unknown[]} codeinsts @param {readonly unknown[]} datainsts @param {bigint} bsssize @returns {string} */
function xaEmitGas(codeinsts, datainsts, bsssize) {
  const hdr = ".intel_syntax noprefix\n.text\n.global _start\n";
  const ctxt = xaEmitGasLoop(xaNormInsts(codeinsts), null);
  const dhdr = "\n.data\n.p2align 3\n";
  const dtxt = xaEmitGasLoop(xaNormInsts(datainsts), null);
  const btxt = xaCat3("\n.bss\n.p2align 3\nxa_bss_base:\n  .zero ", al_str(bsssize), "\n");
  return xaCat5(hdr, ctxt, dhdr, dtxt, btxt);
}

/** Compute the encoded byte length of ModR/M + optional SIB (rsp/r12) + disp0/8/32 tail. */
/** @param {bigint} base @param {bigint} disp @returns {bigint} */
function xaMemTailLen(base, disp) {
  const bl = (base & 7n);
  const sib = ((bl === 4n) ? 1n : 0n);
  if (((disp === 0n) && (!(bl === 5n)))) {
    return al_wrap((1n + sib));
  } else if (((disp >= -128n) && (disp <= 127n))) {
    return al_wrap((2n + sib));
  } else {
    return al_wrap((5n + sib));
  }
}

/** Extract the optional 5th-element displacement from an indexed SIB IR instruction (default 0). */
/** @param {readonly unknown[]} ins @returns {bigint} */
function xaIdxDisp(ins) {
  const t4 = tail(tail(tail(tail(ins))));
  if (pairp(t4)) {
    return head(t4);
  } else {
    return 0n;
  }
}

/** Compute ModR/M + SIB + disp0/8/32 tail length for indexed SIB instructions (handling rbp/r13 disp0). */
/** @param {bigint} base @param {bigint} disp @returns {bigint} */
function xaIdxDispTailLen(base, disp) {
  const bl = (base & 7n);
  if (((disp === 0n) && (!(bl === 5n)))) {
    return 2n;
  } else if (((disp >= -128n) && (disp <= 127n))) {
    return 3n;
  } else {
    return 6n;
  }
}

/** Compute bytes (0..7) needed to align an offset or vaddr up to an 8-byte boundary. */
/** @param {bigint} n @returns {bigint} */
function xaAlign8Pad(n) {
  return (al_wrap((0n - n)) & 7n);
}

/** Compute bytes (0..15) needed to align an offset or vaddr up to a 16-byte boundary. */
/** @param {bigint} n @returns {bigint} */
function xaAlign16Pad(n) {
  return (al_wrap((0n - n)) & 15n);
}

/** Return exact encoded x86-64 machine-code byte length of any IR instruction (must match xa-enc-inst-raw). */
function xaInstSize(ins, pos) {
  switch (head(ins)) {
    case 0n:
    {
      return 0n;
    }
    case 2n:
    case 14n:
    {
      return al_wrap((2n + xaMemTailLen(nth(2n, ins), nth(3n, ins))));
    }
    case 3n:
    case 39n:
    {
      return al_wrap((2n + xaMemTailLen(nth(1n, ins), nth(2n, ins))));
    }
    case 135n:
    {
      return al_wrap(((((nth(1n, ins) >= 8n) || (nth(2n, ins) >= 8n)) ? 2n : 1n) + xaMemTailLen(nth(2n, ins), nth(3n, ins))));
    }
    case 136n:
    {
      return al_wrap(((((nth(3n, ins) >= 8n) || (nth(1n, ins) >= 8n)) ? 2n : 1n) + xaMemTailLen(nth(1n, ins), nth(2n, ins))));
    }
    case 137n:
    {
      if ((nth(1n, ins) >= 8n)) {
        return 4n;
      } else {
        return 3n;
      }
    }
    case 138n:
    {
      if ((nth(1n, ins) >= 8n)) {
        return 3n;
      } else {
        return 2n;
      }
    }
    case 4n:
    {
      return xaMovriSize(nth(1n, ins), nth(2n, ins));
    }
    case 5n:
    {
      return 6n;
    }
    case 6n:
    case 8n:
    case 52n:
    case 53n:
    case 54n:
    case 68n:
    case 75n:
    {
      return 2n;
    }
    case 7n:
    case 9n:
    case 69n:
    case 79n:
    case 80n:
    case 92n:
    case 93n:
    {
      return 5n;
    }
    case 10n:
    case 11n:
    case 12n:
    case 31n:
    case 32n:
    case 33n:
    {
      return xaAluriSize(nth(2n, ins));
    }
    case 13n:
    {
      return xaTestriSize(nth(1n, ins), nth(2n, ins));
    }
    case 15n:
    case 16n:
    case 17n:
    {
      return 7n;
    }
    case 18n:
    case 19n:
    {
      return al_wrap((1n + xaRegHi(nth(1n, ins))));
    }
    case 20n:
    {
      return xaPushiSize(nth(1n, ins));
    }
    case 21n:
    {
      return 1n;
    }
    case 34n:
    case 35n:
    case 36n:
    case 37n:
    case 76n:
    case 78n:
    case 139n:
    {
      return 4n;
    }
    case 38n:
    {
      return al_wrap((3n + xaMemTailLen(nth(2n, ins), nth(3n, ins))));
    }
    case 40n:
    {
      return al_wrap((3n + xaIdxDispTailLen(nth(2n, ins), xaIdxDisp(ins))));
    }
    case 41n:
    case 43n:
    case 45n:
    {
      return al_wrap((2n + xaIdxDispTailLen(nth(1n, ins), xaIdxDisp(ins))));
    }
    case 42n:
    case 44n:
    {
      return al_wrap((2n + xaIdxDispTailLen(nth(2n, ins), xaIdxDisp(ins))));
    }
    case 46n:
    case 47n:
    {
      return 8n;
    }
    case 48n:
    {
      return al_len(nth(1n, ins));
    }
    case 49n:
    {
      return nth(1n, ins);
    }
    case 50n:
    {
      return xaAlign8Pad(pos);
    }
    case 51n:
    {
      return xaAlign16Pad(pos);
    }
    case 59n:
    case 60n:
    {
      return al_wrap((2n + xaRegHi(nth(1n, ins))));
    }
    case 70n:
    case 71n:
    {
      return 9n;
    }
    case 72n:
    case 74n:
    {
      return al_wrap((4n + xaMemTailLen(nth(1n, ins), nth(2n, ins))));
    }
    case 73n:
    {
      return al_wrap((3n + xaMemTailLen(nth(1n, ins), nth(2n, ins))));
    }
    case 77n:
    {
      return xaAluriSize(nth(3n, ins));
    }
    case 81n:
    {
      const tl = xaMemTailLen(nth(2n, ins), nth(3n, ins));
      if (((nth(1n, ins) >= 8n) || (nth(2n, ins) >= 8n))) {
        return al_wrap((4n + tl));
      } else {
        return al_wrap((3n + tl));
      }
    }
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
    case 116n:
    case 117n:
    case 118n:
    case 119n:
    {
      if (((nth(1n, ins) >= 8n) || (nth(2n, ins) >= 8n))) {
        return 5n;
      } else {
        return 4n;
      }
    }
    case 84n:
    {
      if (((nth(1n, ins) >= 8n) || (nth(2n, ins) >= 8n))) {
        return 5n;
      } else {
        return 4n;
      }
    }
    case 95n:
    case 97n:
    case 114n:
    {
      const tl = xaMemTailLen(nth(2n, ins), nth(3n, ins));
      if (((nth(1n, ins) >= 8n) || (nth(2n, ins) >= 8n))) {
        return al_wrap((4n + tl));
      } else {
        return al_wrap((3n + tl));
      }
    }
    case 96n:
    case 98n:
    case 115n:
    {
      const tl = xaMemTailLen(nth(1n, ins), nth(2n, ins));
      if (((nth(1n, ins) >= 8n) || (nth(3n, ins) >= 8n))) {
        return al_wrap((4n + tl));
      } else {
        return al_wrap((3n + tl));
      }
    }
    case 103n:
    {
      return 2n;
    }
    case 104n:
    case 105n:
    {
      return 3n;
    }
    case 106n:
    case 111n:
    case 121n:
    case 126n:
    case 127n:
    case 134n:
    {
      return al_wrap((4n + xaMemTailLen(nth(2n, ins), nth(3n, ins))));
    }
    case 107n:
    case 122n:
    case 128n:
    {
      return al_wrap((4n + xaMemTailLen(nth(1n, ins), nth(2n, ins))));
    }
    case 108n:
    case 109n:
    case 110n:
    case 113n:
    case 123n:
    case 124n:
    case 125n:
    case 129n:
    case 130n:
    case 131n:
    case 132n:
    case 133n:
    case 161n:
    case 162n:
    {
      return 5n;
    }
    case 112n:
    {
      return 6n;
    }
    case 120n:
    {
      return al_wrap((2n + xaIdxDispTailLen(nth(2n, ins), xaIdxDisp(ins))));
    }
    case 140n:
    {
      if ((nth(2n, ins) >= 4n)) {
        return 4n;
      } else {
        return 3n;
      }
    }
    case 141n:
    {
      if ((nth(1n, ins) >= 4n)) {
        return 4n;
      } else {
        return 3n;
      }
    }
    case 142n:
    {
      return al_wrap((6n + xaMemTailLen(nth(1n, ins), nth(2n, ins))));
    }
    case 143n:
    {
      return al_wrap((3n + xaMemTailLen(nth(2n, ins), nth(3n, ins))));
    }
    case 144n:
    {
      return al_wrap(((((nth(1n, ins) >= 8n) || (nth(3n, ins) >= 8n)) ? 3n : 2n) + xaMemTailLen(nth(1n, ins), nth(2n, ins))));
    }
    case 145n:
    {
      if ((nth(1n, ins) === 32n)) {
        return 3n;
      } else {
        return 4n;
      }
    }
    case 148n:
    {
      return al_wrap((2n + xaIdxDispTailLen(nth(2n, ins), nth(5n, ins))));
    }
    case 150n:
    {
      return 13n;
    }
    case 151n:
    {
      const tl = xaMemTailLen(nth(1n, ins), nth(2n, ins));
      if (((nth(1n, ins) >= 8n) || (nth(3n, ins) >= 8n))) {
        return al_wrap((4n + tl));
      } else {
        return al_wrap((3n + tl));
      }
    }
    case 152n:
    case 153n:
    case 154n:
    case 158n:
    case 159n:
    case 160n:
    case 179n:
    {
      if (((nth(1n, ins) >= 8n) || (nth(2n, ins) >= 8n))) {
        return 5n;
      } else {
        return 4n;
      }
    }
    case 164n:
    case 165n:
    case 166n:
    case 167n:
    case 172n:
    case 173n:
    case 174n:
    case 175n:
    case 176n:
    case 177n:
    case 178n:
    {
      return 5n;
    }
    case 168n:
    {
      if (((nth(1n, ins) >= 8n) || (nth(2n, ins) >= 8n))) {
        return 5n;
      } else {
        return 4n;
      }
    }
    case 169n:
    case 170n:
    {
      if (((nth(1n, ins) >= 8n) || (nth(2n, ins) >= 8n))) {
        return 4n;
      } else {
        return 3n;
      }
    }
    case 171n:
    {
      return al_wrap((4n + xaMemTailLen(nth(2n, ins), nth(3n, ins))));
    }
    case 155n:
    case 156n:
    {
      if (((nth(1n, ins) >= 8n) || (nth(2n, ins) >= 8n))) {
        return 6n;
      } else {
        return 5n;
      }
    }
    case 157n:
    {
      if (((nth(1n, ins) >= 8n) || (nth(2n, ins) >= 8n))) {
        return 7n;
      } else {
        return 6n;
      }
    }
    case 163n:
    {
      if (((nth(1n, ins) >= 8n) || (nth(2n, ins) >= 8n))) {
        return 3n;
      } else {
        return 2n;
      }
    }
    default:
    {
      return 3n;
    }
  }
}

/** Return encoded byte size of push imm (2 bytes for i8, 5 bytes for i32). */
function xaPushiSize(imm) {
  if (al_truthy(xaI8Fits(imm))) {
    return 2n;
  } else {
    return 5n;
  }
}

/** Return exact byte size of mov-ri: 5/6 (u32 zero-ext), 7 (sign-ext i32), or 10 (full movabs i64). */
function xaMovriSize(dst, imm) {
  if (al_truthy(xaU32Fits(imm))) {
    return al_wrap((5n + xaRegHi(dst)));
  } else if (al_truthy(xaI32Fits(imm))) {
    return 7n;
  } else {
    return 10n;
  }
}

/** Return exact byte size of test-ri: compact 8-bit test for 0..127, else 7-byte REX.W test imm32. */
function xaTestriSize(dst, imm) {
  if (((imm >= 0n) && (imm <= 127n))) {
    return xaTestri8Size(dst);
  } else {
    return 7n;
  }
}

/** Return exact byte size of compact 8-bit test r8, imm8 (2 for al, 3 for cl/dl/bl, 4 with REX). */
function xaTestri8Size(dst) {
  if ((dst === 0n)) {
    return 2n;
  } else if ((dst <= 3n)) {
    return 3n;
  } else {
    return 4n;
  }
}

/** Return exact byte size of REX.W ALU r64, imm (4 bytes for sign-extended i8, else 7 for i32). */
function xaAluriSize(imm) {
  if (al_truthy(xaI8Fits(imm))) {
    return 4n;
  } else {
    return 7n;
  }
}

/** Map register-register ALU/compare/test IR opcodes to their primary x86-64 opcode byte. */
function xaAluRrOpcode(op) {
  switch (op) {
    case 23n:
    {
      return 1n;
    }
    case 25n:
    {
      return 9n;
    }
    case 29n:
    {
      return 17n;
    }
    case 30n:
    {
      return 25n;
    }
    case 26n:
    {
      return 33n;
    }
    case 24n:
    {
      return 41n;
    }
    case 27n:
    {
      return 49n;
    }
    case 22n:
    {
      return 57n;
    }
    case 28n:
    {
      return 133n;
    }
    default:
    {
      return 137n;
    }
  }
}

/** Map register-immediate ALU IR opcodes to their ModR/M /reg opcode extension (0..7). */
function xaAluRiExt(op) {
  switch (op) {
    case 11n:
    {
      return 0n;
    }
    case 32n:
    {
      return 1n;
    }
    case 31n:
    {
      return 4n;
    }
    case 12n:
    {
      return 5n;
    }
    case 33n:
    {
      return 6n;
    }
    default:
    {
      return 7n;
    }
  }
}

/** Map unary/wide-mul/div IR opcodes (61..66) to their 0xF7 ModR/M /reg extension (2..7). */
function xaUnaryExt(op) {
  switch (op) {
    case 62n:
    {
      return 2n;
    }
    case 61n:
    {
      return 3n;
    }
    case 63n:
    {
      return 4n;
    }
    case 64n:
    {
      return 5n;
    }
    case 65n:
    {
      return 6n;
    }
    default:
    {
      return 7n;
    }
  }
}

/** Map shift IR opcodes (shl/shr/sar) to their 0xC1/0xD3 ModR/M /reg extension (4/5/7). */
function xaShiftExt(op) {
  switch (op) {
    case 34n:
    {
      return 4n;
    }
    case 35n:
    {
      return 5n;
    }
    default:
    {
      return 7n;
    }
  }
}

/** Linearly looks up a key in a small `(key . val)` alist (returning `nil` if absent) so small functions avoid hash-map allocation. */
function xaAlistGetVal(k, xs) {
  if ((xs === null)) {
    return null;
  } else {
    const e = head(xs);
    if (al_equal(head(e), k)) {
      return tail(e);
    } else {
      return xaAlistGetVal(k, tail(xs));
    }
  }
}

/** Looks up a label in a polymorphic table (`nil`, small alist, or hash map), returning its bound value or `nil`. */
function xaLblGetVal(lbl, tbl) {
  if ((tbl === null)) {
    return null;
  } else if (pairp(tbl)) {
    return xaAlistGetVal(lbl, tbl);
  } else {
    return tbl.get(lbl);
  }
}

/** Resolve a label's virtual address from the symbol table or abort on an undefined label. */
function xaLookupLabel(lbl, tbl) {
  const dst = xaLblGetVal(lbl, tbl);
  if ((dst === null)) {
    throw new Error(("Unknown x86 label: " + xaGasLbl(lbl)));
  } else {
    return dst;
  }
}

/** Represent cnt zero-padding bytes compactly as a negative integer run-length chunk. */
function xaPushZerosRaw(cnt, acc) {
  if ((cnt <= 0n)) {
    return acc;
  } else {
    return cons(al_wrap((0n - cnt)), acc);
  }
}

/** Push a non-empty raw byte string directly onto the packed machine-code chunk list. */
function xaPushAsciiRaw(s, acc) {
  if ((al_len(s) === 0n)) {
    return acc;
  } else {
    return cons(s, acc);
  }
}

/** Pack a REX.W register-register encoding directly, without dispatching each REX and ModR/M field separately. */
/** @param {bigint} opc @param {bigint} dst @param {bigint} src @returns {bigint} */
function xaEncRrWord(opc, dst, src) {
  return (216172782126366792n | (((src >= 8n) ? 4n : 0n) | (((dst >= 8n) ? 1n : 0n) | (al_wrap((opc << 8n)) | (al_wrap(((src & 7n) << 19n)) | al_wrap(((dst & 7n) << 16n)))))));
}

/** Encode 64-bit register-to-register mov (REX.W 0x89 ModRM) into a packed 3-byte chunk. */
function xaEncMovrrRaw(dst, src, acc) {
  return cons(xaEncRrWord(137n, dst, src), acc);
}

/** Direct x86-64/SSE/AVX2/SHA-NI binary encoder emitting packed byte chunks. */
function xaEncInstRaw(ins, vaddr, lbls, acc) {
  const op = head(ins);
  switch (op) {
    case 0n:
    {
      return acc;
    }
    case 1n:
    {
      return xaEncMovrrRaw(nth(1n, ins), nth(2n, ins), acc);
    }
    case 2n:
    {
      return xaEncMemopRaw(1n, 139n, nth(1n, ins), nth(2n, ins), nth(3n, ins), acc);
    }
    case 135n:
    {
      return xaEncMemop32Raw(139n, nth(1n, ins), nth(2n, ins), nth(3n, ins), acc);
    }
    case 136n:
    {
      return xaEncMemop32Raw(137n, nth(3n, ins), nth(1n, ins), nth(2n, ins), acc);
    }
    case 137n:
    {
      return xaEncRor32Raw(nth(1n, ins), nth(2n, ins), acc);
    }
    case 138n:
    {
      return xaEncBswap32Raw(nth(1n, ins), acc);
    }
    case 3n:
    {
      return xaEncMemopRaw(1n, 137n, nth(3n, ins), nth(1n, ins), nth(2n, ins), acc);
    }
    case 4n:
    {
      return xaEncMovriRaw(nth(1n, ins), nth(2n, ins), acc);
    }
    case 5n:
    {
      return xaEncJccRaw(nth(1n, ins), nth(2n, ins), vaddr, lbls, acc);
    }
    case 6n:
    {
      return xaEncJccsRaw(nth(1n, ins), nth(2n, ins), vaddr, lbls, acc);
    }
    case 7n:
    {
      return xaEncRel5Raw(233n, nth(1n, ins), vaddr, lbls, acc);
    }
    case 8n:
    {
      return xaEncJmpsRawTo(nth(1n, ins), vaddr, lbls, acc);
    }
    case 9n:
    {
      return xaEncRel5Raw(232n, nth(1n, ins), vaddr, lbls, acc);
    }
    case 10n:
    case 11n:
    case 12n:
    case 31n:
    case 32n:
    case 33n:
    {
      return xaEncAluriRaw(op, nth(1n, ins), nth(2n, ins), acc);
    }
    case 13n:
    {
      return xaEncTestriRaw(nth(1n, ins), nth(2n, ins), acc);
    }
    case 14n:
    {
      return xaEncMemopRaw(1n, 141n, nth(1n, ins), nth(2n, ins), nth(3n, ins), acc);
    }
    case 15n:
    {
      return xaEncRipopRaw(141n, nth(1n, ins), nth(2n, ins), vaddr, lbls, acc);
    }
    case 16n:
    {
      return xaEncRipopRaw(139n, nth(1n, ins), nth(2n, ins), vaddr, lbls, acc);
    }
    case 17n:
    {
      return xaEncRipopRaw(137n, nth(2n, ins), nth(1n, ins), vaddr, lbls, acc);
    }
    case 18n:
    {
      return xaEncPushpopRaw(80n, nth(1n, ins), acc);
    }
    case 19n:
    {
      return xaEncPushpopRaw(88n, nth(1n, ins), acc);
    }
    case 20n:
    {
      return xaEncPushiRaw(nth(1n, ins), acc);
    }
    case 21n:
    {
      return cons(xaPk1(195n), acc);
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
    {
      return xaEncAlurrRaw(ins, op, acc);
    }
    case 34n:
    case 35n:
    case 36n:
    {
      return xaEncShiftrRaw(op, nth(1n, ins), nth(2n, ins), acc);
    }
    case 37n:
    {
      return xaEncImulrrRaw(nth(1n, ins), nth(2n, ins), acc);
    }
    case 38n:
    {
      return xaEncMovzxMemRaw(nth(1n, ins), nth(2n, ins), nth(3n, ins), acc);
    }
    case 39n:
    {
      return xaEncMemopRaw(0n, 136n, nth(3n, ins), nth(1n, ins), nth(2n, ins), acc);
    }
    case 40n:
    {
      return xaEncMovzxIdxDispRaw(nth(1n, ins), nth(2n, ins), nth(3n, ins), xaIdxDisp(ins), acc);
    }
    case 41n:
    {
      return xaEncIdxopDispRaw(0n, 136n, nth(3n, ins), nth(1n, ins), nth(2n, ins), 0n, xaIdxDisp(ins), acc);
    }
    case 42n:
    {
      return xaEncIdxopDispRaw(0n, 139n, nth(1n, ins), nth(2n, ins), nth(3n, ins), 2n, xaIdxDisp(ins), acc);
    }
    case 43n:
    {
      return xaEncIdxopDispRaw(0n, 137n, nth(3n, ins), nth(1n, ins), nth(2n, ins), 2n, xaIdxDisp(ins), acc);
    }
    case 44n:
    {
      return xaEncIdxopDispRaw(1n, 139n, nth(1n, ins), nth(2n, ins), nth(3n, ins), 3n, xaIdxDisp(ins), acc);
    }
    case 45n:
    {
      return xaEncIdxopDispRaw(1n, 137n, nth(3n, ins), nth(1n, ins), nth(2n, ins), 3n, xaIdxDisp(ins), acc);
    }
    case 46n:
    {
      return xaPushU64Raw(nth(1n, ins), acc);
    }
    case 47n:
    {
      return xaPushU64Raw(xaLookupLabel(nth(1n, ins), lbls), acc);
    }
    case 48n:
    {
      return xaPushAsciiRaw(nth(1n, ins), acc);
    }
    case 49n:
    {
      return xaPushZerosRaw(nth(1n, ins), acc);
    }
    case 50n:
    {
      return xaPushZerosRaw(xaAlign8Pad(vaddr), acc);
    }
    case 51n:
    {
      return xaPushNopsRaw(xaAlign16Pad(vaddr), acc);
    }
    case 52n:
    {
      return cons(xaPk2(72n, 153n), acc);
    }
    case 53n:
    {
      return cons(xaPk2(15n, 5n), acc);
    }
    case 54n:
    {
      return cons(xaPk2(243n, 164n), acc);
    }
    case 55n:
    {
      return cons(xaPk3(243n, 72n, 165n), acc);
    }
    case 56n:
    {
      return xaEncMovrr32Raw(nth(1n, ins), nth(2n, ins), acc);
    }
    case 57n:
    {
      return xaEncShiftclRaw(4n, nth(1n, ins), acc);
    }
    case 58n:
    {
      return xaEncShiftclRaw(5n, nth(1n, ins), acc);
    }
    case 59n:
    {
      return xaEncRegffRaw(2n, nth(1n, ins), acc);
    }
    case 60n:
    {
      return xaEncRegffRaw(4n, nth(1n, ins), acc);
    }
    case 67n:
    {
      return xaEncShiftclRaw(7n, nth(1n, ins), acc);
    }
    case 68n:
    {
      return cons(xaPk2(15n, 49n), acc);
    }
    case 69n:
    {
      return xaEncPopcntRaw(nth(1n, ins), nth(2n, ins), acc);
    }
    case 70n:
    {
      return xaEncGsopRaw(139n, nth(1n, ins), nth(2n, ins), acc);
    }
    case 71n:
    {
      return xaEncGsopRaw(137n, nth(2n, ins), nth(1n, ins), acc);
    }
    case 72n:
    {
      return xaEncLock0fRaw(193n, nth(3n, ins), nth(1n, ins), nth(2n, ins), acc);
    }
    case 73n:
    {
      return xaEncLockxchgRaw(nth(3n, ins), nth(1n, ins), nth(2n, ins), acc);
    }
    case 74n:
    {
      return xaEncLock0fRaw(177n, nth(3n, ins), nth(1n, ins), nth(2n, ins), acc);
    }
    case 75n:
    {
      return cons(xaPk2(243n, 144n), acc);
    }
    case 76n:
    {
      return xaEncCmovccRaw(nth(1n, ins), nth(2n, ins), nth(3n, ins), acc);
    }
    case 77n:
    {
      return xaEncImulrriRaw(nth(1n, ins), nth(2n, ins), nth(3n, ins), acc);
    }
    case 78n:
    {
      return xaEncBsfRaw(nth(1n, ins), nth(2n, ins), acc);
    }
    case 139n:
    {
      return xaEncBsrRaw(nth(1n, ins), nth(2n, ins), acc);
    }
    case 79n:
    {
      return xaEncPfxRexwXrRaw(102n, 110n, nth(1n, ins), nth(2n, ins), acc);
    }
    case 80n:
    {
      return xaEncPfxRexwXrRaw(102n, 126n, nth(2n, ins), nth(1n, ins), acc);
    }
    case 81n:
    {
      return xaEncMovdquxmRaw(nth(1n, ins), nth(2n, ins), nth(3n, ins), acc);
    }
    case 82n:
    {
      return xaEncXxRaw(102n, 116n, nth(1n, ins), nth(2n, ins), acc);
    }
    case 83n:
    {
      return xaEncXxRaw(102n, 235n, nth(1n, ins), nth(2n, ins), acc);
    }
    case 84n:
    {
      return xaEncPmovmskbRaw(nth(1n, ins), nth(2n, ins), acc);
    }
    case 85n:
    {
      return xaEncXxRaw(102n, 108n, nth(1n, ins), nth(2n, ins), acc);
    }
    case 86n:
    {
      return xaEncXxRaw(242n, 88n, nth(1n, ins), nth(2n, ins), acc);
    }
    case 87n:
    {
      return xaEncXxRaw(242n, 92n, nth(1n, ins), nth(2n, ins), acc);
    }
    case 88n:
    {
      return xaEncXxRaw(242n, 89n, nth(1n, ins), nth(2n, ins), acc);
    }
    case 89n:
    {
      return xaEncXxRaw(242n, 94n, nth(1n, ins), nth(2n, ins), acc);
    }
    case 90n:
    {
      return xaEncXxRaw(242n, 81n, nth(1n, ins), nth(2n, ins), acc);
    }
    case 91n:
    {
      return xaEncXxRaw(102n, 46n, nth(1n, ins), nth(2n, ins), acc);
    }
    case 92n:
    {
      return xaEncPfxRexwXrRaw(242n, 42n, nth(1n, ins), nth(2n, ins), acc);
    }
    case 93n:
    {
      return xaEncCvttsd2siRaw(nth(1n, ins), nth(2n, ins), acc);
    }
    case 94n:
    {
      return xaEncXxRaw(242n, 16n, nth(1n, ins), nth(2n, ins), acc);
    }
    case 95n:
    {
      return xaEncPfxXmemRaw(242n, 16n, nth(1n, ins), nth(2n, ins), nth(3n, ins), acc);
    }
    case 96n:
    {
      return xaEncPfxXmemRaw(242n, 17n, nth(3n, ins), nth(1n, ins), nth(2n, ins), acc);
    }
    case 97n:
    {
      return xaEncPfxXmemRaw(102n, 16n, nth(1n, ins), nth(2n, ins), nth(3n, ins), acc);
    }
    case 98n:
    {
      return xaEncPfxXmemRaw(102n, 17n, nth(3n, ins), nth(1n, ins), nth(2n, ins), acc);
    }
    case 99n:
    {
      return xaEncXxRaw(102n, 88n, nth(1n, ins), nth(2n, ins), acc);
    }
    case 100n:
    {
      return xaEncXxRaw(102n, 89n, nth(1n, ins), nth(2n, ins), acc);
    }
    case 101n:
    {
      return xaEncXxRaw(102n, 20n, nth(1n, ins), nth(2n, ins), acc);
    }
    case 102n:
    {
      return xaEncXxRaw(102n, 21n, nth(1n, ins), nth(2n, ins), acc);
    }
    case 103n:
    {
      return cons(xaPk2(15n, 162n), acc);
    }
    case 104n:
    {
      return cons(xaPk3(15n, 1n, 208n), acc);
    }
    case 105n:
    {
      return cons(xaPk3(197n, 248n, 119n), acc);
    }
    case 106n:
    {
      return xaEncVexYmemRaw(1n, 16n, nth(1n, ins), nth(2n, ins), nth(3n, ins), acc);
    }
    case 107n:
    {
      return xaEncVexYmemRaw(1n, 17n, nth(3n, ins), nth(1n, ins), nth(2n, ins), acc);
    }
    case 108n:
    {
      return xaEncVexYyyRaw(1n, 0n, 88n, nth(1n, ins), nth(2n, ins), nth(3n, ins), acc);
    }
    case 109n:
    {
      return xaEncVexYyyRaw(1n, 0n, 89n, nth(1n, ins), nth(2n, ins), nth(3n, ins), acc);
    }
    case 110n:
    {
      return xaEncVexYyyRaw(2n, 1n, 184n, nth(1n, ins), nth(2n, ins), nth(3n, ins), acc);
    }
    case 111n:
    {
      return xaEncVexYmemRaw(2n, 25n, nth(1n, ins), nth(2n, ins), nth(3n, ins), acc);
    }
    case 112n:
    {
      return xaEncVextractf128Raw(nth(1n, ins), nth(2n, ins), nth(3n, ins), acc);
    }
    case 113n:
    {
      return xaEncVexYyyRaw(1n, 0n, 239n, nth(1n, ins), nth(2n, ins), nth(3n, ins), acc);
    }
    case 114n:
    {
      return xaEncPfxXmemRaw(243n, 16n, nth(1n, ins), nth(2n, ins), nth(3n, ins), acc);
    }
    case 115n:
    {
      return xaEncPfxXmemRaw(243n, 17n, nth(3n, ins), nth(1n, ins), nth(2n, ins), acc);
    }
    case 116n:
    {
      return xaEncXxRaw(243n, 90n, nth(1n, ins), nth(2n, ins), acc);
    }
    case 117n:
    {
      return xaEncXxRaw(242n, 90n, nth(1n, ins), nth(2n, ins), acc);
    }
    case 118n:
    {
      return xaEncXxRaw(243n, 88n, nth(1n, ins), nth(2n, ins), acc);
    }
    case 119n:
    {
      return xaEncXxRaw(243n, 89n, nth(1n, ins), nth(2n, ins), acc);
    }
    case 120n:
    {
      return xaEncIdxopDispRaw(1n, 99n, nth(1n, ins), nth(2n, ins), nth(3n, ins), 2n, xaIdxDisp(ins), acc);
    }
    case 121n:
    {
      return xaEncVexYmemPpRaw(1n, 0n, 16n, nth(1n, ins), nth(2n, ins), nth(3n, ins), acc);
    }
    case 134n:
    {
      return xaEncVexYmemPpRaw(1n, 0n, 90n, nth(1n, ins), nth(2n, ins), nth(3n, ins), acc);
    }
    case 122n:
    {
      return xaEncVexYmemPpRaw(1n, 0n, 17n, nth(3n, ins), nth(1n, ins), nth(2n, ins), acc);
    }
    case 123n:
    {
      return xaEncVexYyyPpRaw(1n, 0n, 0n, 88n, nth(1n, ins), nth(2n, ins), nth(3n, ins), acc);
    }
    case 124n:
    {
      return xaEncVexYyyPpRaw(1n, 0n, 0n, 89n, nth(1n, ins), nth(2n, ins), nth(3n, ins), acc);
    }
    case 125n:
    {
      return xaEncVexYyyPpRaw(2n, 1n, 0n, 184n, nth(1n, ins), nth(2n, ins), nth(3n, ins), acc);
    }
    case 126n:
    {
      return xaEncVexYmemPpRaw(2n, 1n, 24n, nth(1n, ins), nth(2n, ins), nth(3n, ins), acc);
    }
    case 127n:
    {
      return xaEncVexYmemPpRaw(1n, 2n, 111n, nth(1n, ins), nth(2n, ins), nth(3n, ins), acc);
    }
    case 128n:
    {
      return xaEncVexYmemPpRaw(1n, 2n, 127n, nth(3n, ins), nth(1n, ins), nth(2n, ins), acc);
    }
    case 129n:
    {
      return xaEncVexYyyPpRaw(1n, 1n, 0n, 254n, nth(1n, ins), nth(2n, ins), nth(3n, ins), acc);
    }
    case 130n:
    {
      return xaEncVexYyyPpRaw(2n, 1n, 0n, 64n, nth(1n, ins), nth(2n, ins), nth(3n, ins), acc);
    }
    case 131n:
    {
      return xaEncVexYyyPpRaw(1n, 1n, 0n, 116n, nth(1n, ins), nth(2n, ins), nth(3n, ins), acc);
    }
    case 132n:
    {
      return xaEncVexYyPpRaw(1n, 1n, 215n, nth(1n, ins), nth(2n, ins), acc);
    }
    case 133n:
    {
      return xaEncVexYyPpRaw(2n, 1n, 120n, nth(1n, ins), nth(2n, ins), acc);
    }
    case 140n:
    {
      return xaEncSetccRaw(nth(1n, ins), nth(2n, ins), acc);
    }
    case 141n:
    {
      return xaEncMovzxRbRaw(nth(1n, ins), acc);
    }
    case 142n:
    {
      return xaEncMovMi64Raw(nth(1n, ins), nth(2n, ins), nth(3n, ins), acc);
    }
    case 143n:
    {
      return xaEncMovsxRm16Raw(nth(1n, ins), nth(2n, ins), nth(3n, ins), acc);
    }
    case 144n:
    {
      return xaEncMovMr16Raw(nth(1n, ins), nth(2n, ins), nth(3n, ins), acc);
    }
    case 145n:
    {
      return xaEncMovsxRrRaw(nth(1n, ins), nth(2n, ins), nth(3n, ins), acc);
    }
    case 148n:
    {
      return xaEncIdxopDispRaw(1n, 141n, nth(1n, ins), nth(2n, ins), nth(3n, ins), nth(4n, ins), nth(5n, ins), acc);
    }
    case 150n:
    {
      return xaEncMovGsi64Raw(nth(1n, ins), nth(2n, ins), acc);
    }
    case 151n:
    {
      return xaEncPfxXmemRaw(243n, 127n, nth(3n, ins), nth(1n, ins), nth(2n, ins), acc);
    }
    case 152n:
    {
      return xaEncXxRaw(102n, 111n, nth(1n, ins), nth(2n, ins), acc);
    }
    case 153n:
    {
      return xaEncXxRaw(102n, 109n, nth(1n, ins), nth(2n, ins), acc);
    }
    case 154n:
    {
      return xaEncXxRaw(102n, 254n, nth(1n, ins), nth(2n, ins), acc);
    }
    case 179n:
    {
      return xaEncXxRaw(102n, 252n, nth(1n, ins), nth(2n, ins), acc);
    }
    case 155n:
    {
      return xaEncXxiRaw(102n, 112n, nth(1n, ins), nth(2n, ins), nth(3n, ins), acc);
    }
    case 156n:
    {
      return xaEncPfx0f38XxRaw(102n, 0n, nth(1n, ins), nth(2n, ins), acc);
    }
    case 157n:
    {
      return xaEncPfx0f3aXxiRaw(102n, 15n, nth(1n, ins), nth(2n, ins), nth(3n, ins), acc);
    }
    case 158n:
    {
      return xaEnc0f38XxRaw(203n, nth(1n, ins), nth(2n, ins), acc);
    }
    case 159n:
    {
      return xaEnc0f38XxRaw(204n, nth(1n, ins), nth(2n, ins), acc);
    }
    case 160n:
    {
      return xaEnc0f38XxRaw(205n, nth(1n, ins), nth(2n, ins), acc);
    }
    case 161n:
    {
      return xaEncVexRrrPpRaw(2n, 1n, 1n, 0n, 185n, nth(1n, ins), nth(2n, ins), nth(3n, ins), acc);
    }
    case 162n:
    {
      return xaEncVexRrrPpRaw(2n, 1n, 0n, 0n, 185n, nth(1n, ins), nth(2n, ins), nth(3n, ins), acc);
    }
    case 163n:
    {
      return xaEncXorrr32Raw(nth(1n, ins), nth(2n, ins), acc);
    }
    case 164n:
    {
      return xaEncVexYyPpRaw(1n, 1n, 40n, nth(1n, ins), nth(2n, ins), acc);
    }
    case 165n:
    {
      return xaEncVexYyPpRaw(2n, 1n, 25n, nth(1n, ins), nth(2n, ins), acc);
    }
    case 166n:
    {
      return xaEncVexYyPpRaw(2n, 1n, 24n, nth(1n, ins), nth(2n, ins), acc);
    }
    case 167n:
    {
      return xaEncVexYyPpRaw(1n, 0n, 90n, nth(1n, ins), nth(2n, ins), acc);
    }
    case 168n:
    {
      return xaEncXxRaw(102n, 239n, nth(1n, ins), nth(2n, ins), acc);
    }
    case 169n:
    {
      return xaEnc0fXxRaw(88n, nth(1n, ins), nth(2n, ins), acc);
    }
    case 170n:
    {
      return xaEnc0fXxRaw(89n, nth(1n, ins), nth(2n, ins), acc);
    }
    case 171n:
    {
      return xaEncVexYmemPpRaw(2n, 1n, 37n, nth(1n, ins), nth(2n, ins), nth(3n, ins), acc);
    }
    case 172n:
    {
      return xaEncVexYyyPpRaw(1n, 1n, 0n, 212n, nth(1n, ins), nth(2n, ins), nth(3n, ins), acc);
    }
    case 173n:
    {
      return xaEncVexYyPpRaw(2n, 1n, 37n, nth(1n, ins), nth(2n, ins), acc);
    }
    case 174n:
    {
      return xaEncVexYyyPpRaw(1n, 1n, 0n, 235n, nth(1n, ins), nth(2n, ins), nth(3n, ins), acc);
    }
    case 175n:
    {
      return xaEncVexYyyRaw(2n, 1n, 168n, nth(1n, ins), nth(2n, ins), nth(3n, ins), acc);
    }
    case 176n:
    {
      return xaEncVexYyyPpRaw(2n, 1n, 0n, 168n, nth(1n, ins), nth(2n, ins), nth(3n, ins), acc);
    }
    case 177n:
    {
      return xaEncGsbaseRaw(1n, nth(1n, ins), acc);
    }
    case 178n:
    {
      return xaEncGsbaseRaw(3n, nth(1n, ins), acc);
    }
    default:
    {
      return xaEncUnaryRaw(op, nth(1n, ins), acc);
    }
  }
}

/** Encode rdgsbase (ext=1: F3 REX.W 0F AE /1) or wrgsbase (ext=3: F3 REX.W 0F AE /3) for 64-bit GPR r. */
function xaEncGsbaseRaw(ext, r, acc) {
  return cons(xaPk5(243n, xaRexB(xaRegHi(r)), 15n, 174n, xaModrm(3n, ext, xaRegLo(r))), acc);
}

/** Encode a 2-byte short unconditional jump (0xEB rel8), failing closed if target exceeds i8. */
function xaEncJmpsRawTo(lbl, vaddr, lbls, acc) {
  const dst = xaLookupLabel(lbl, lbls);
  const nxt = al_wrap((vaddr + 2n));
  const rel = al_wrap((dst - nxt));
  if ((xaI8Fits(rel) === null)) {
    throw new Error(("Short jmp out of range: " + xaGasLbl(lbl)));
  } else {
    return cons(xaPk2(235n, rel), acc);
  }
}

/** Encode a 2-byte short conditional jump (0x70+cc rel8), failing closed if target exceeds i8. */
function xaEncJccsRaw(cc, lbl, vaddr, lbls, acc) {
  const ccnum = xaCcCode(cc);
  const dst = xaLookupLabel(lbl, lbls);
  const nxt = al_wrap((vaddr + 2n));
  const rel = al_wrap((dst - nxt));
  if ((xaI8Fits(rel) === null)) {
    throw new Error(("Short jcc out of range: " + xaGasLbl(lbl)));
  } else {
    const opc = al_wrap((112n + ccnum));
    return cons(xaPk2(opc, rel), acc);
  }
}

/** Encodes a 5-byte PC-relative `jmp`/`call` (`opc` + checked `rel32` from `vaddr+5`) using a pre-resolved target address. */
function xaEncRel5Dst(opc, lbl, dst, vaddr, acc) {
  const nxt = al_wrap((vaddr + 5n));
  const rel = xaChkI32Lbl(al_wrap((dst - nxt)), lbl);
  return cons((360287970189639680n | (opc | al_wrap(((rel & 4294967295n) << 8n)))), acc);
}

/** Encode a 5-byte rel32 direct jmp (0xE9) or call (0xE8) relative to the next instruction vaddr. */
function xaEncRel5Raw(opc, lbl, vaddr, lbls, acc) {
  return xaEncRel5Dst(opc, lbl, xaLookupLabel(lbl, lbls), vaddr, acc);
}

/** Encodes a 6-byte near `jcc` (`0F 80+cc` + checked `rel32` from `vaddr+6`) using a pre-resolved target address. */
function xaEncJccDst(cc, lbl, dst, vaddr, acc) {
  const ccnum = xaCcCode(cc);
  const nxt = al_wrap((vaddr + 6n));
  const rel = xaChkI32Lbl(al_wrap((dst - nxt)), lbl);
  return cons(
    (432345564227567631n | (al_wrap((al_wrap((128n + ccnum)) << 8n)) | al_wrap(((rel & 4294967295n) << 16n)))),
    acc
  );
}

/** Encode a 6-byte near conditional jump (0x0F 0x80+cc rel32) relative to the next instruction vaddr. */
function xaEncJccRaw(cc, lbl, vaddr, lbls, acc) {
  return xaEncJccDst(cc, lbl, xaLookupLabel(lbl, lbls), vaddr, acc);
}

/** Encode a 32-bit zero-extending mov r32, r32 (REX 0x89 ModRM). */
function xaEncMovrr32Raw(dst, src, acc) {
  const rex = xaRex(0n, xaRegHi(src), 0n, xaRegHi(dst));
  const mrm = xaModrm(3n, xaRegLo(src), xaRegLo(dst));
  return cons(xaPk3(rex, 137n, mrm), acc);
}

/** Emit a 32-bit XOR with only the REX bits needed to address extended registers. */
function xaEncXorrr32Raw(dst, src, acc) {
  const r = xaRegHi(src);
  const b = xaRegHi(dst);
  const mrm = xaModrm(3n, xaRegLo(src), xaRegLo(dst));
  if (((r | b) === 0n)) {
    return cons(xaPk2(49n, mrm), acc);
  } else {
    return cons(xaPk3(xaRex(0n, r, 0n, b), 49n, mrm), acc);
  }
}

/** Assert that a register number lies in 0..15 before emitting REX/ModRM bits. */
function xaChkReg16(r, what) {
  if (((r >= 0n) && (r <= 15n))) {
    return r;
  } else {
    throw new Error((what + ": register out of range 0..15: " + al_str(r)));
  }
}

/**
 * 32-bit forms: the REX prefix (0x40|R<<2|B) is emitted only when an extension bit is needed
 * Encode 32-bit immediate rotate-right (optional REX.B 0xC1 /1 imm8) with range checks.
 */
function xaEncRor32Raw(dst, cnt, acc) {
  const d = xaChkReg16(dst, "ror-ri32");
  const mrm = xaModrm(3n, 1n, xaRegLo(d));
  const c = xaChkShift(cnt);
  if ((xaRegHi(d) === 1n)) {
    return cons(xaPk4(65n, 193n, mrm, c), acc);
  } else {
    return cons(xaPk3(193n, mrm, c), acc);
  }
}

/** Encode 32-bit byte-swap (optional REX.B 0x0F 0xC8+rd) for big-endian/hash conversions. */
function xaEncBswap32Raw(dst, acc) {
  const d = xaChkReg16(dst, "bswap32");
  if ((xaRegHi(d) === 1n)) {
    return cons(xaPk3(65n, 15n, al_wrap((200n + xaRegLo(d)))), acc);
  } else {
    return cons(xaPk2(15n, al_wrap((200n + xaRegLo(d)))), acc);
  }
}

/** mov r32,[m] (opc 139) / mov [m],r32 (opc 137): REX only for r8-r15 */
function xaEncMemop32Raw(opc, r, base, disp, acc) {
  const rr = xaChkReg16(r, "mov r32,[m]");
  const bb = xaChkReg16(base, "mov r32,[m]");
  if (((xaRegHi(rr) === 0n) && (xaRegHi(bb) === 0n))) {
    return xaEncMemop32Nr(opc, rr, bb, disp, acc);
  } else {
    return xaEncMemopRaw(0n, opc, rr, bb, disp, acc);
  }
}

/** Encode 32-bit memory load/store without a REX prefix when both registers are in rax..rdi. */
function xaEncMemop32Nr(opc, r, base, disp, acc) {
  const rl = xaRegLo(r);
  const bl = xaRegLo(base);
  const hassib = al_equal(bl, 4n);
  if ((al_equal(disp, 0n) && (!(al_equal(bl, 5n))))) {
    if (al_truthy(hassib)) {
      return cons(xaPk3(opc, xaModrm(0n, rl, bl), 36n), acc);
    } else {
      return cons(xaPk2(opc, xaModrm(0n, rl, bl)), acc);
    }
  } else if (al_truthy(xaI8Fits(disp))) {
    if (al_truthy(hassib)) {
      return cons(xaPk4(opc, xaModrm(1n, rl, bl), 36n, disp), acc);
    } else {
      return cons(xaPk3(opc, xaModrm(1n, rl, bl), disp), acc);
    }
  } else {
    const d32 = xaChkI32(disp, "mem32");
    if (al_truthy(hassib)) {
      return cons(xaPk1U32(36n, d32), cons(xaPk2(opc, xaModrm(2n, rl, bl)), acc));
    } else {
      return cons(xaPk2U32(opc, xaModrm(2n, rl, bl), d32), acc);
    }
  }
}

/** Validate that a 32-bit rotate immediate lies in 0..31 before encoding. */
function xaChkShift(n) {
  if (((n >= 0n) && (n <= 31n))) {
    return n;
  } else {
    throw new Error(("ror-ri32: rotate count out of range 0..31: " + al_str(n)));
  }
}

/** Encode 64-bit variable shift by cl (REX.W 0xD3 /ext). */
function xaEncShiftclRaw(ext, dst, acc) {
  const rex = xaRex(1n, 0n, 0n, xaRegHi(dst));
  const mrm = xaModrm(3n, ext, xaRegLo(dst));
  return cons(xaPk3(rex, 211n, mrm), acc);
}

/** Encode 64-bit push (0x50+rd) or pop (0x58+rd), prepending REX.B (0x41) for r8..r15. */
function xaEncPushpopRaw(baseop, r, acc) {
  const opb = al_wrap((baseop + xaRegLo(r)));
  if ((xaRegHi(r) === 1n)) {
    return cons(xaPk2(65n, opb), acc);
  } else {
    return cons(xaPk1(opb), acc);
  }
}

/** Encode push immediate using 2-byte sign-extended 0x6A for i8 or 5-byte 0x68 for i32. */
function xaEncPushiRaw(imm, acc) {
  if (al_truthy(xaI8Fits(imm))) {
    return cons(xaPk2(106n, imm), acc);
  } else {
    return cons(xaPk1U32(104n, xaChkI32(imm, "push-i")), acc);
  }
}

/** Encode indirect register call (0xFF /2) or jmp (0xFF /4) with optional REX.B for r8..r15. */
function xaEncRegffRaw(ext, r, acc) {
  const mrm = xaModrm(3n, ext, xaRegLo(r));
  if ((xaRegHi(r) === 1n)) {
    return cons(xaPk3(65n, 255n, mrm), acc);
  } else {
    return cons(xaPk2(255n, mrm), acc);
  }
}

/** Encode 64-bit conditional move (REX.W 0x0F 0x40+cc ModRM). */
function xaEncCmovccRaw(cc, dst, src, acc) {
  const rex = xaRex(1n, xaRegHi(dst), 0n, xaRegHi(src));
  const opc2 = (64n + xaCcCode(cc));
  const mrm = xaModrm(3n, xaRegLo(dst), xaRegLo(src));
  return cons(xaPk4(rex, 15n, opc2, mrm), acc);
}

/** Encode 3-operand 64-bit imul r64, r64, imm using 0x6B (i8) or 0x69 (i32). */
function xaEncImulrriRaw(dst, src, imm, acc) {
  const rex = xaRex(1n, xaRegHi(dst), 0n, xaRegHi(src));
  const mrm = xaModrm(3n, xaRegLo(dst), xaRegLo(src));
  if (al_truthy(xaI8Fits(imm))) {
    return cons(xaPk4(rex, 107n, mrm, imm), acc);
  } else {
    return cons(xaPk3U32(rex, 105n, mrm, xaChkI32(imm, "imul-rri")), acc);
  }
}

/** Encode 64-bit bit-scan-forward (REX.W 0x0F 0xBC ModRM) for trailing-zero counts. */
function xaEncBsfRaw(dst, src, acc) {
  const rex = xaRex(1n, xaRegHi(dst), 0n, xaRegHi(src));
  const mrm = xaModrm(3n, xaRegLo(dst), xaRegLo(src));
  return cons(xaPk4(rex, 15n, 188n, mrm), acc);
}

/** Encode 64-bit bit-scan-reverse (REX.W 0x0F 0xBD ModRM) for highest-set-bit/CLZ. */
function xaEncBsrRaw(dst, src, acc) {
  const rex = xaRex(1n, xaRegHi(dst), 0n, xaRegHi(src));
  const mrm = xaModrm(3n, xaRegLo(dst), xaRegLo(src));
  return cons(xaPk4(rex, 15n, 189n, mrm), acc);
}

/** Encode prefixed REX.W 0x0F XMM/GPR transfer or conversion ops (movq, cvtsi2sd). */
function xaEncPfxRexwXrRaw(pfx, opc2, xmm, gpr, acc) {
  const rex = xaRex(1n, xaRegHi(xmm), 0n, xaRegHi(gpr));
  const mrm = xaModrm(3n, xaRegLo(xmm), xaRegLo(gpr));
  return cons(xaPk5(pfx, rex, 15n, opc2, mrm), acc);
}

/** Encode prefixed 0x0F XMM memory load/store (movsd/movss/movupd/movdqu) with optional REX. */
function xaEncPfxXmemRaw(pfx, opc2, xmm, base, disp, acc) {
  const x = xaChkReg16(xmm, "pfx-xmem");
  const b = xaChkReg16(base, "pfx-xmem");
  const xhi = xaRegHi(x);
  const bhi = xaRegHi(b);
  const xlo = xaRegLo(x);
  const blo = xaRegLo(b);
  const a1 = (
    ((xhi === 1n) || (bhi === 1n))
      ? cons(xaPk4(pfx, xaRex(0n, xhi, 0n, bhi), 15n, opc2), acc)
      : cons(xaPk3(pfx, 15n, opc2), acc)
  );
  return xaEncMemTailRaw(xlo, blo, disp, a1);
}

/** Encode unaligned 128-bit XMM load (0xF3 [REX] 0x0F 0x6F [base+disp]). */
function xaEncMovdquxmRaw(xmm, base, disp, acc) {
  return xaEncPfxXmemRaw(243n, 111n, xmm, base, disp, acc);
}

/** Encode prefixed 0x0F XMM-to-XMM SSE2 ops (arithmetic, compare, unpack, move) with optional REX. */
function xaEncXxRaw(pfx, opc2, xdst, xsrc, acc) {
  const d = xaChkReg16(xdst, "xx");
  const s = xaChkReg16(xsrc, "xx");
  const dhi = xaRegHi(d);
  const shi = xaRegHi(s);
  const mrm = xaModrm(3n, xaRegLo(d), xaRegLo(s));
  if (((dhi === 1n) || (shi === 1n))) {
    return cons(xaPk5(pfx, xaRex(0n, dhi, 0n, shi), 15n, opc2, mrm), acc);
  } else {
    return cons(xaPk4(pfx, 15n, opc2, mrm), acc);
  }
}

/** Validate an unsigned 8-bit immediate (0..255) for SSE/SSSE3 immediate instructions. */
function xaChkU8(n, what) {
  if ((numberp(n) && (n >= 0n) && (n <= 255n))) {
    return n;
  } else {
    throw new Error(("Invalid u8 immediate in " + what + ": " + al_str(n)));
  }
}

/** Encode prefixed 0x0F XMM-to-XMM immediate ops (e.g. pshufd: 0x66 [REX] 0x0F opc2 ModRM imm8). */
function xaEncXxiRaw(pfx, opc2, xdst, xsrc, imm8, acc) {
  const d = xaChkReg16(xdst, "xxi");
  const s = xaChkReg16(xsrc, "xxi");
  const ib = xaChkU8(imm8, "xxi");
  const dhi = xaRegHi(d);
  const shi = xaRegHi(s);
  const mrm = xaModrm(3n, xaRegLo(d), xaRegLo(s));
  if (((dhi === 1n) || (shi === 1n))) {
    return cons(xaPk6(pfx, xaRex(0n, dhi, 0n, shi), 15n, opc2, mrm, ib), acc);
  } else {
    return cons(xaPk5(pfx, 15n, opc2, mrm, ib), acc);
  }
}

/** Encode prefixed 3-byte 0x0F 0x38 XMM-to-XMM ops (e.g. pshufb: 0x66 [REX] 0x0F 0x38 opc3 ModRM). */
function xaEncPfx0f38XxRaw(pfx, opc3, xdst, xsrc, acc) {
  const d = xaChkReg16(xdst, "pfx-0f38");
  const s = xaChkReg16(xsrc, "pfx-0f38");
  const dhi = xaRegHi(d);
  const shi = xaRegHi(s);
  const mrm = xaModrm(3n, xaRegLo(d), xaRegLo(s));
  if (((dhi === 1n) || (shi === 1n))) {
    return cons(xaPk6(pfx, xaRex(0n, dhi, 0n, shi), 15n, 56n, opc3, mrm), acc);
  } else {
    return cons(xaPk5(pfx, 15n, 56n, opc3, mrm), acc);
  }
}

/** Encode prefixed 3-byte 0x0F 0x3A XMM-to-XMM immediate ops (e.g. palignr: 0x66 [REX] 0x0F 0x3A opc3 ModRM imm8). */
function xaEncPfx0f3aXxiRaw(pfx, opc3, xdst, xsrc, imm8, acc) {
  const d = xaChkReg16(xdst, "pfx-0f3a");
  const s = xaChkReg16(xsrc, "pfx-0f3a");
  const ib = xaChkU8(imm8, "pfx-0f3a");
  const dhi = xaRegHi(d);
  const shi = xaRegHi(s);
  const mrm = xaModrm(3n, xaRegLo(d), xaRegLo(s));
  if (((dhi === 1n) || (shi === 1n))) {
    return cons(xaPk1(ib), cons(xaPk6(pfx, xaRex(0n, dhi, 0n, shi), 15n, 58n, opc3, mrm), acc));
  } else {
    return cons(xaPk6(pfx, 15n, 58n, opc3, mrm, ib), acc);
  }
}

/** Encode unprefixed 3-byte 0x0F 0x38 XMM-to-XMM SHA-NI ops ([REX] 0x0F 0x38 opc3 ModRM: sha256rnds2/msg1/msg2). */
function xaEnc0f38XxRaw(opc3, xdst, xsrc, acc) {
  const d = xaChkReg16(xdst, "0f38-xx");
  const s = xaChkReg16(xsrc, "0f38-xx");
  const dhi = xaRegHi(d);
  const shi = xaRegHi(s);
  const mrm = xaModrm(3n, xaRegLo(d), xaRegLo(s));
  if (((dhi === 1n) || (shi === 1n))) {
    return cons(xaPk5(xaRex(0n, dhi, 0n, shi), 15n, 56n, opc3, mrm), acc);
  } else {
    return cons(xaPk4(15n, 56n, opc3, mrm), acc);
  }
}

/** Encode unprefixed 2-byte 0x0F XMM-to-XMM packed-single SSE ops ([REX] 0x0F opc2 ModRM: addps/mulps). */
function xaEnc0fXxRaw(opc2, xdst, xsrc, acc) {
  const d = xaChkReg16(xdst, "0f-xx");
  const s = xaChkReg16(xsrc, "0f-xx");
  const dhi = xaRegHi(d);
  const shi = xaRegHi(s);
  const mrm = xaModrm(3n, xaRegLo(d), xaRegLo(s));
  if (((dhi === 1n) || (shi === 1n))) {
    return cons(xaPk4(xaRex(0n, dhi, 0n, shi), 15n, opc2, mrm), acc);
  } else {
    return cons(xaPk3(15n, opc2, mrm), acc);
  }
}

/** Encode SSE2 pmovmskb r32, xmm (0x66 [REX] 0x0F 0xD7) extracting 16 byte sign bits. */
function xaEncPmovmskbRaw(gpr, xsrc, acc) {
  const ghi = xaRegHi(gpr);
  const xhi = xaRegHi(xsrc);
  const mrm = xaModrm(3n, xaRegLo(gpr), xaRegLo(xsrc));
  if (((ghi === 1n) || (xhi === 1n))) {
    return cons(xaPk5(102n, xaRex(0n, ghi, 0n, xhi), 15n, 215n, mrm), acc);
  } else {
    return cons(xaPk4(102n, 15n, 215n, mrm), acc);
  }
}

/** Encode truncating f64-to-i64 conversion (0xF2 REX.W 0x0F 0x2C ModRM). */
function xaEncCvttsd2siRaw(gpr, xmm, acc) {
  const rex = xaRex(1n, xaRegHi(gpr), 0n, xaRegHi(xmm));
  const mrm = xaModrm(3n, xaRegLo(gpr), xaRegLo(xmm));
  return cons(xaPk5(242n, rex, 15n, 44n, mrm), acc);
}

/** Compose 3-byte VEX byte 1 (~R<<7 | ~X=1<<6 | ~B<<5 | mmmmm) with no SIB index extension. */
function xaVexB1(r, b, m5) {
  return ((al_wrap((al_wrap((1n - r)) << 7n)) | 64n) | (al_wrap((al_wrap((1n - b)) << 5n)) | m5));
}

/** Compose 3-byte VEX byte 2 (W<<7 | ~vvvv<<3 | L<<2 | pp) for AVX/AVX2/FMA. */
function xaVexB2Pp(w, vreg, l, pp) {
  return (al_wrap((w << 7n)) | (al_wrap((al_wrap((15n - (vreg & 15n))) << 3n)) | (al_wrap((l << 2n)) | pp)));
}

/** Compose 3-byte VEX byte 2 with fixed pp=0x66 (1) for double-precision AVX/FMA ops. */
function xaVexB2(w, vreg) {
  return xaVexB2Pp(w, vreg, 1n, 1n);
}

/** Encode a 3-operand VEX register instruction with the selected vector length. */
function xaEncVexRrrPpRaw(m5, pp, w, l, opc, dst, src1, src2, acc) {
  const b1 = xaVexB1(xaRegHi(dst), xaRegHi(src2), m5);
  const b2 = xaVexB2Pp(w, src1, l, pp);
  const mrm = xaModrm(3n, xaRegLo(dst), xaRegLo(src2));
  return cons(xaPk5(196n, b1, b2, opc, mrm), acc);
}

/** Encode a 3-operand 256-bit VEX register-register instruction (0xC4 b1 b2 opc ModRM). */
function xaEncVexYyyPpRaw(m5, pp, w, opc, ydst, ysrc1, ysrc2, acc) {
  return xaEncVexRrrPpRaw(m5, pp, w, 1n, opc, ydst, ysrc1, ysrc2, acc);
}

/** Encode a 3-operand 256-bit VEX instruction with mandatory 0x66 prefix (pp=1). */
function xaEncVexYyyRaw(m5, w, opc, ydst, ysrc1, ysrc2, acc) {
  return xaEncVexYyyPpRaw(m5, 1n, w, opc, ydst, ysrc1, ysrc2, acc);
}

/** Encode a 256-bit VEX YMM memory load/store/broadcast with base+disp tail. */
function xaEncVexYmemPpRaw(m5, pp, opc, yreg, base, disp, acc) {
  const b1 = xaVexB1(xaRegHi(yreg), xaRegHi(base), m5);
  const b2 = xaVexB2Pp(0n, 0n, 1n, pp);
  const a1 = cons(xaPk4(196n, b1, b2, opc), acc);
  return xaEncMemTailRaw(xaRegLo(yreg), xaRegLo(base), disp, a1);
}

/** Encode a 256-bit VEX YMM memory op with mandatory 0x66 prefix (pp=1). */
function xaEncVexYmemRaw(m5, opc, yreg, base, disp, acc) {
  return xaEncVexYmemPpRaw(m5, 1n, opc, yreg, base, disp, acc);
}

/** Encode a 2-operand 256-bit VEX register-register op (vpmovmskb, vpbroadcastb) with vvvv=0. */
function xaEncVexYyPpRaw(m5, pp, opc, dst, src, acc) {
  const b1 = xaVexB1(xaRegHi(dst), xaRegHi(src), m5);
  const b2 = xaVexB2Pp(0n, 0n, 1n, pp);
  const mrm = xaModrm(3n, xaRegLo(dst), xaRegLo(src));
  return cons(xaPk5(196n, b1, b2, opc, mrm), acc);
}

/** Encode AVX vextractf128 xmm, ymm, imm8 (3-byte VEX map 0F3A, opcode 0x19). */
function xaEncVextractf128Raw(xdst, ysrc, imm8, acc) {
  const b1 = xaVexB1(xaRegHi(ysrc), xaRegHi(xdst), 3n);
  const b2 = xaVexB2(0n, 0n);
  const mrm = xaModrm(3n, xaRegLo(ysrc), xaRegLo(xdst));
  return cons(xaPk6(196n, b1, b2, 25n, mrm, (imm8 & 255n)), acc);
}

/** Encode a register-register ALU/compare/test operation using its opcode and the shared REX.W register fields. */
function xaEncAlurrRaw(ins, op, acc) {
  const operands = tail(ins);
  return cons(xaEncRrWord(xaAluRrOpcode(op), head(operands), head(tail(operands))), acc);
}

/** Encodes a 7-byte REX.W RIP-relative instruction (`lea`/`mov` from `vaddr+7`) using a pre-resolved target address. */
function xaEncRipopDst(opc, r, lbl, dst, vaddr, acc) {
  const rex = xaRexW1(xaRegHi(r), 0n);
  const mrm = xaModrm(0n, xaRegLo(r), 5n);
  const nxt = al_wrap((vaddr + 7n));
  const rel = xaChkI32Lbl(al_wrap((dst - nxt)), lbl);
  return cons(
    (504403158265495552n | (rex | (al_wrap((opc << 8n)) | (al_wrap((mrm << 16n)) | al_wrap(((rel & 4294967295n) << 24n)))))),
    acc
  );
}

/** Encode a 7-byte RIP-relative 64-bit lea/load/store (REX.W opc ModRM(0,r,5) rel32). */
function xaEncRipopRaw(opc, r, lbl, vaddr, lbls, acc) {
  return xaEncRipopDst(opc, r, lbl, xaLookupLabel(lbl, lbls), vaddr, acc);
}

/** Encode 64-bit immediate load using shortest form: 32-bit zero-ext, sign-ext i32, or 10-byte movabs. */
function xaEncMovriRaw(dst, imm, acc) {
  const hi = xaRegHi(dst);
  const dlo = xaRegLo(dst);
  if (al_truthy(xaU32Fits(imm))) {
    return xaEncMovriU32(hi, dlo, imm, acc);
  } else {
    const rex = xaRex(1n, 0n, 0n, hi);
    if (al_truthy(xaI32Fits(imm))) {
      return cons(xaPk3U32(rex, 199n, xaModrm(3n, 0n, dlo), imm), acc);
    } else {
      const opb = (184n + dlo);
      const a1 = cons(xaPk2(rex, opb), acc);
      return xaPushU64Raw(imm, a1);
    }
  }
}

/** Encode 5/6-byte mov r32, imm32 which implicitly zero-extends to the full 64-bit GPR. */
function xaEncMovriU32(hi, dlo, imm, acc) {
  const opb = (184n + dlo);
  if (al_equal(hi, 1n)) {
    return cons(xaPk2U32(65n, opb, imm), acc);
  } else {
    return cons(xaPk1U32(opb, imm), acc);
  }
}

/** Encode base+disp memory load/store/lea with REX and automatic rsp/r12 SIB and rbp/r13 disp8 handling. */
function xaEncMemopRaw(w, opc, r, base, disp, acc) {
  const rex = xaRex(w, xaRegHi(r), 0n, xaRegHi(base));
  const rl = xaRegLo(r);
  const bl = xaRegLo(base);
  const hassib = al_equal(bl, 4n);
  if ((al_equal(disp, 0n) && (!(al_equal(bl, 5n))))) {
    return xaEncMem0Raw(rex, opc, xaModrm(0n, rl, bl), hassib, acc);
  } else if (al_truthy(xaI8Fits(disp))) {
    return xaEncMem8Raw(rex, opc, xaModrm(1n, rl, bl), hassib, disp, acc);
  } else {
    return xaEncMem32Raw(rex, opc, xaModrm(2n, rl, bl), hassib, disp, acc);
  }
}

/** Emit mod=00 memory encoding bytes with optional 0x24 SIB byte when base is rsp/r12. */
function xaEncMem0Raw(rex, opc, mrm, hassib, acc) {
  if (al_truthy(hassib)) {
    return cons(xaPk4(rex, opc, mrm, 36n), acc);
  } else {
    return cons(xaPk3(rex, opc, mrm), acc);
  }
}

/** Emit mod=01 disp8 memory encoding bytes with optional 0x24 SIB byte. */
function xaEncMem8Raw(rex, opc, mrm, hassib, disp, acc) {
  if (al_truthy(hassib)) {
    return cons(xaPk5(rex, opc, mrm, 36n, disp), acc);
  } else {
    return cons(xaPk4(rex, opc, mrm, disp), acc);
  }
}

/** Emit mod=10 disp32 memory encoding bytes with optional 0x24 SIB byte. */
function xaEncMem32Raw(rex, opc, mrm, hassib, disp, acc) {
  const d32 = xaChkI32(disp, "mem32");
  if (al_truthy(hassib)) {
    return cons(xaPk1U32(36n, d32), cons(xaPk3(rex, opc, mrm), acc));
  } else {
    return cons(xaPk3U32(rex, opc, mrm, d32), acc);
  }
}

/** Encode 64-bit population count (0xF3 REX.W 0x0F 0xB8 ModRM). */
function xaEncPopcntRaw(dst, src, acc) {
  const rex = xaRex(1n, xaRegHi(dst), 0n, xaRegHi(src));
  const mrm = xaModrm(3n, xaRegLo(dst), xaRegLo(src));
  return cons(xaPk5(243n, rex, 15n, 184n, mrm), acc);
}

/** Encode 9-byte GS-segment TLS load/store (0x65 REX.W opc ModRM(0,r,4) SIB(0x25) disp32). */
function xaEncGsopRaw(opc, r, off, acc) {
  const rex = xaRex(1n, xaRegHi(r), 0n, 0n);
  const mrm = xaModrm(0n, xaRegLo(r), 4n);
  const a1 = cons(xaPk5(101n, rex, opc, mrm, 37n), acc);
  return cons(xaPkU32(xaChkI32(off, "gs-offset")), a1);
}

/** Emit mod=00 ModRM(+SIB) tail bytes after a multi-byte prefix/opcode. */
function xaEncMemTail0Raw(rl, bl, hassib, acc) {
  const mrm = xaModrm(0n, rl, bl);
  if (al_truthy(hassib)) {
    return cons(xaPk2(mrm, 36n), acc);
  } else {
    return cons(xaPk1(mrm), acc);
  }
}

/** Emit mod=01 ModRM(+SIB)+disp8 tail bytes after a multi-byte prefix/opcode. */
function xaEncMemTail8Raw(rl, bl, hassib, disp, acc) {
  const mrm = xaModrm(1n, rl, bl);
  if (al_truthy(hassib)) {
    return cons(xaPk3(mrm, 36n, disp), acc);
  } else {
    return cons(xaPk2(mrm, disp), acc);
  }
}

/** Emit mod=10 ModRM(+SIB)+disp32 tail bytes after a multi-byte prefix/opcode. */
function xaEncMemTail32Raw(rl, bl, hassib, disp, acc) {
  const d32 = xaChkI32(disp, "mem-tail32");
  const mrm = xaModrm(2n, rl, bl);
  if (al_truthy(hassib)) {
    return cons(xaPk2U32(mrm, 36n, d32), acc);
  } else {
    return cons(xaPk1U32(mrm, d32), acc);
  }
}

/** Emit ModRM + optional rsp/r12 SIB + disp0/8/32 tail for SSE, VEX, LOCK, and 16-bit memory ops. */
function xaEncMemTailRaw(rl, bl, disp, acc) {
  const hassib = al_equal(bl, 4n);
  if ((al_equal(disp, 0n) && (!(al_equal(bl, 5n))))) {
    return xaEncMemTail0Raw(rl, bl, hassib, acc);
  } else if (al_truthy(xaI8Fits(disp))) {
    return xaEncMemTail8Raw(rl, bl, hassib, disp, acc);
  } else {
    return xaEncMemTail32Raw(rl, bl, hassib, disp, acc);
  }
}

/** Encode 64-bit LOCK 0x0F atomic memory ops (lock xadd 0xC1, lock cmpxchg 0xB1). */
function xaEncLock0fRaw(opc2, r, base, disp, acc) {
  const rex = xaRex(1n, xaRegHi(r), 0n, xaRegHi(base));
  const rl = xaRegLo(r);
  const bl = xaRegLo(base);
  const a1 = cons(xaPk4(240n, rex, 15n, opc2), acc);
  return xaEncMemTailRaw(rl, bl, disp, a1);
}

/** Encode 64-bit LOCK XCHG [base+disp], r64 (0xF0 REX.W 0x87 + memory tail). */
function xaEncLockxchgRaw(r, base, disp, acc) {
  const rex = xaRex(1n, xaRegHi(r), 0n, xaRegHi(base));
  const rl = xaRegLo(r);
  const bl = xaRegLo(base);
  const a1 = cons(xaPk3(240n, rex, 135n), acc);
  return xaEncMemTailRaw(rl, bl, disp, a1);
}

/** Encode 64-bit zero-extending byte memory load (REX.W 0x0F 0xB6 [base+disp]). */
function xaEncMovzxMemRaw(r, base, disp, acc) {
  const rex = xaRex(1n, xaRegHi(r), 0n, xaRegHi(base));
  const rl = xaRegLo(r);
  const bl = xaRegLo(base);
  const hassib = al_equal(bl, 4n);
  if ((al_equal(disp, 0n) && (!(al_equal(bl, 5n))))) {
    return xaEncMz0Raw(rex, xaModrm(0n, rl, bl), hassib, acc);
  } else if (al_truthy(xaI8Fits(disp))) {
    return xaEncMz8Raw(rex, xaModrm(1n, rl, bl), hassib, disp, acc);
  } else {
    return xaEncMz32Raw(rex, xaModrm(2n, rl, bl), hassib, disp, acc);
  }
}

/** Emit mod=00 encoding for movzx r64, byte ptr [base] with optional rsp/r12 SIB. */
function xaEncMz0Raw(rex, mrm, hassib, acc) {
  if (al_truthy(hassib)) {
    return cons(xaPk5(rex, 15n, 182n, mrm, 36n), acc);
  } else {
    return cons(xaPk4(rex, 15n, 182n, mrm), acc);
  }
}

/** Emit mod=01 disp8 encoding for movzx r64, byte ptr [base+disp8] with optional SIB. */
function xaEncMz8Raw(rex, mrm, hassib, disp, acc) {
  if (al_truthy(hassib)) {
    return cons(xaPk3(mrm, 36n, disp), cons(xaPk3(rex, 15n, 182n), acc));
  } else {
    return cons(xaPk5(rex, 15n, 182n, mrm, disp), acc);
  }
}

/** Emit mod=10 disp32 encoding for movzx r64, byte ptr [base+disp32] with optional SIB. */
function xaEncMz32Raw(rex, mrm, hassib, disp, acc) {
  const d32 = xaChkI32(disp, "mz32");
  const a1 = cons(xaPk3(rex, 15n, 182n), acc);
  if (al_truthy(hassib)) {
    return cons(xaPk2U32(mrm, 36n, d32), a1);
  } else {
    return cons(xaPk1U32(mrm, d32), a1);
  }
}

/** Encode indexed byte load movzx r64, byte ptr [base + idx + disp], rejecting rsp as SIB index. */
function xaEncMovzxIdxDispRaw(r, base, idx, disp, acc) {
  if (al_equal(idx, 4n)) {
    throw new Error("x86-64 SIB index cannot be rsp (reg 4)");
  } else {
    const rex = xaRex(1n, xaRegHi(r), xaRegHi(idx), xaRegHi(base));
    const rl = xaRegLo(r);
    const bl = xaRegLo(base);
    const il = xaRegLo(idx);
    const sib = ((il * 8n) + bl);
    if ((al_equal(disp, 0n) && (!(al_equal(bl, 5n))))) {
      return cons(xaPk5(rex, 15n, 182n, xaModrm(0n, rl, 4n), sib), acc);
    } else if (al_truthy(xaI8Fits(disp))) {
      return cons(xaPk3(xaModrm(1n, rl, 4n), sib, disp), cons(xaPk3(rex, 15n, 182n), acc));
    } else {
      const d32 = xaChkI32(disp, "mz-idx32");
      return cons(xaPkU32(d32), cons(xaPk5(rex, 15n, 182n, xaModrm(2n, rl, 4n), sib), acc));
    }
  }
}

/** Encode scaled SIB indexed load/store/lea [base + idx*(1<<sc) + disp], validating index != rsp and scale 0..3. */
function xaEncIdxopDispRaw(w, opc, r, base, idx, sc, disp, acc) {
  if (al_equal(idx, 4n)) {
    throw new Error("x86-64 SIB index cannot be rsp (reg 4)");
  } else {
    const _sc = (
      ((sc >= 0n) && (sc <= 3n))
        ? sc
        : (() => { throw new Error(("Invalid SIB scale log2: " + al_str(sc))); })()
    );
    const rex = xaRex(w, xaRegHi(r), xaRegHi(idx), xaRegHi(base));
    const rl = xaRegLo(r);
    const bl = xaRegLo(base);
    const il = xaRegLo(idx);
    const sib = (((_sc * 64n) + (il * 8n)) + bl);
    if ((al_equal(disp, 0n) && (!(al_equal(bl, 5n))))) {
      return cons(xaPk4(rex, opc, xaModrm(0n, rl, 4n), sib), acc);
    } else if (al_truthy(xaI8Fits(disp))) {
      return cons(xaPk5(rex, opc, xaModrm(1n, rl, 4n), sib, disp), acc);
    } else {
      const d32 = xaChkI32(disp, "idxop-disp32");
      return cons(xaPkU32(d32), cons(xaPk4(rex, opc, xaModrm(2n, rl, 4n), sib), acc));
    }
  }
}

/** Encode byte conditional set (0x0F 0x90+cc r8), inserting REX=0x40 for spl/bpl/sil/dil and 0x41 for r8b..r15b. */
function xaEncSetccRaw(cc, dst, acc) {
  const d = xaChkReg16(dst, "setcc");
  const opc2 = al_wrap((144n + xaCcCode(cc)));
  const mrm = xaModrm(3n, 0n, xaRegLo(d));
  if ((d <= 3n)) {
    return cons(xaPk3(15n, opc2, mrm), acc);
  } else if ((d <= 7n)) {
    return cons(xaPk4(64n, 15n, opc2, mrm), acc);
  } else {
    return cons(xaPk4(65n, 15n, opc2, mrm), acc);
  }
}

/** Encode in-place byte-to-64-bit zero-extension movzx r32, r8 with proper REX for regs 4..15. */
function xaEncMovzxRbRaw(dst, acc) {
  const d = xaChkReg16(dst, "movzx-rb");
  const dl = xaRegLo(d);
  const mrm = xaModrm(3n, dl, dl);
  if ((d <= 3n)) {
    return cons(xaPk3(15n, 182n, mrm), acc);
  } else if ((d <= 7n)) {
    return cons(xaPk4(64n, 15n, 182n, mrm), acc);
  } else {
    return cons(xaPk4(69n, 15n, 182n, mrm), acc);
  }
}

/** Encode sign-extended 32-bit immediate store to 64-bit memory (REX.W 0xC7 /0 [base+disp], imm32). */
function xaEncMovMi64Raw(base, disp, imm, acc) {
  const b = xaChkReg16(base, "mov-mi64");
  const i32 = xaChkI32(imm, "mov-mi64");
  const rex = xaRex(1n, 0n, 0n, xaRegHi(b));
  const __th_1 = acc;
  const __th_2 = cons(xaPk2(rex, 199n), __th_1);
  const __th_3 = xaEncMemTailRaw(0n, xaRegLo(b), disp, __th_2);
  return cons(xaPkU32(i32), __th_3);
}

/** Encode sign-extending 16-bit memory load (REX.W 0x0F 0xBF [base+disp]). */
function xaEncMovsxRm16Raw(rd, base, disp, acc) {
  const r = xaChkReg16(rd, "movsx-rm16");
  const b = xaChkReg16(base, "movsx-rm16");
  const rex = xaRex(1n, xaRegHi(r), 0n, xaRegHi(b));
  const a1 = cons(xaPk3(rex, 15n, 191n), acc);
  return xaEncMemTailRaw(xaRegLo(r), xaRegLo(b), disp, a1);
}

/** Encode 16-bit register store to memory (0x66 [REX] 0x89 [base+disp], r16). */
function xaEncMovMr16Raw(base, disp, rs, acc) {
  const b = xaChkReg16(base, "mov-mr16");
  const r = xaChkReg16(rs, "mov-mr16");
  const rhi = xaRegHi(r);
  const bhi = xaRegHi(b);
  const a1 = (
    ((rhi === 1n) || (bhi === 1n))
      ? cons(xaPk3(102n, xaRex(0n, rhi, 0n, bhi), 137n), acc)
      : cons(xaPk2(102n, 137n), acc)
  );
  return xaEncMemTailRaw(xaRegLo(r), xaRegLo(b), disp, a1);
}

/** Encode 8/16/32-to-64-bit sign-extending register move (0x0F 0xBE / 0x0F 0xBF / 0x63). */
function xaEncMovsxRrRaw(wty, rd, rs, acc) {
  const r = xaChkReg16(rd, "movsx-rr");
  const s = xaChkReg16(rs, "movsx-rr");
  const rex = xaRex(1n, xaRegHi(r), 0n, xaRegHi(s));
  const mrm = xaModrm(3n, xaRegLo(r), xaRegLo(s));
  switch (wty) {
    case 32n:
    {
      return cons(xaPk3(rex, 99n, mrm), acc);
    }
    case 16n:
    {
      return cons(xaPk4(rex, 15n, 191n, mrm), acc);
    }
    case 8n:
    {
      return cons(xaPk4(rex, 15n, 190n, mrm), acc);
    }
    default:
    {
      throw new Error(("movsx-rr: invalid width: " + al_str(wty)));
    }
  }
}

/** Encode 13-byte GS-segment 64-bit immediate store (0x65 0x48 0xC7 0x04 0x25 off32 imm32). */
function xaEncMovGsi64Raw(off, imm, acc) {
  const o32 = xaChkI32(off, "mov-gsi64-off");
  const i32 = xaChkI32(imm, "mov-gsi64-imm");
  const __th_1 = acc;
  const __th_2 = cons(xaPk5(101n, 72n, 199n, 4n, 37n), __th_1);
  const __th_3 = cons(xaPkU32(o32), __th_2);
  return cons(xaPkU32(i32), __th_3);
}

/** Encode 2-operand 64-bit signed multiply (REX.W 0x0F 0xAF ModRM). */
function xaEncImulrrRaw(dst, src, acc) {
  const rex = xaRex(1n, xaRegHi(dst), 0n, xaRegHi(src));
  const mrm = xaModrm(3n, xaRegLo(dst), xaRegLo(src));
  return cons(xaPk4(rex, 15n, 175n, mrm), acc);
}

/** Encode 64-bit immediate shift (REX.W 0xC1 /ext imm8). */
function xaEncShiftrRaw(op, dst, cnt, acc) {
  const rex = xaRex(1n, 0n, 0n, xaRegHi(dst));
  const mrm = xaModrm(3n, xaShiftExt(op), xaRegLo(dst));
  return cons(xaPk4(rex, 193n, mrm, cnt), acc);
}

/** Encode 64-bit 0xF7 unary/wide-mul/div ops (not, neg, mul, imul, div, idiv). */
function xaEncUnaryRaw(op, dst, acc) {
  const rex = xaRex(1n, 0n, 0n, xaRegHi(dst));
  const mrm = xaModrm(3n, xaUnaryExt(op), xaRegLo(dst));
  return cons(xaPk3(rex, 247n, mrm), acc);
}

/** Encode test r64, imm using compact 8-bit test for 0..127 or REX.W 0xF7 /0 imm32 otherwise. */
function xaEncTestriRaw(dst, imm, acc) {
  if (((imm >= 0n) && (imm <= 127n))) {
    return xaEncTestri8Raw(dst, imm, acc);
  } else {
    const rex = xaRex(1n, 0n, 0n, xaRegHi(dst));
    const mrm = xaModrm(3n, 0n, xaRegLo(dst));
    return cons(xaPk3U32(rex, 247n, mrm, xaChkI32(imm, "test-ri")), acc);
  }
}

/** Encode compact 8-bit test r8, imm8 (0xA8 for al, 0xF6 /0 with REX for spl..r15b). */
function xaEncTestri8Raw(dst, imm, acc) {
  if ((dst === 0n)) {
    return cons(xaPk2(168n, imm), acc);
  } else if ((dst <= 3n)) {
    return cons(xaPk3(246n, xaModrm(3n, 0n, dst), imm), acc);
  } else if ((dst <= 7n)) {
    return cons(xaPk4(64n, 246n, xaModrm(3n, 0n, dst), imm), acc);
  } else {
    return cons(xaPk4(65n, 246n, xaModrm(3n, 0n, xaRegLo(dst)), imm), acc);
  }
}

/** Encode 64-bit ALU/cmp r64, imm using 0x83 (sign-extended i8) or 0x81 (i32). */
function xaEncAluriRaw(op, dst, imm, acc) {
  const rex = xaRex(1n, 0n, 0n, xaRegHi(dst));
  const mrm = xaModrm(3n, xaAluRiExt(op), xaRegLo(dst));
  if (al_truthy(xaI8Fits(imm))) {
    return cons(xaPk4(rex, 131n, mrm, imm), acc);
  } else {
    return cons(xaPk3U32(rex, 129n, mrm, xaChkI32(imm, "alu-ri")), acc);
  }
}

/**
 * Assembler pass 1: walk numeric IR computing exact section size and recording label addresses.
 * Return nil on a symbolic opcode so callers with mixed input can normalize and retry.
 */
function xaPass1Loop(insts, pos, vbase, tbl) {
  if ((insts === null)) {
    return cons(pos, tbl);
  } else {
    const ins = head(insts);
    const rest = tail(insts);
    const op = head(ins);
    switch (op) {
      case 0n:
      {
        return xaPass1Loop(rest, pos, vbase, xaLblPut(head(tail(ins)), al_wrap((vbase + pos)), tbl));
      }
      case 46n:
      case 47n:
      {
        return xaPass1Loop(rest, al_wrap((pos + 8n)), vbase, tbl);
      }
      case 48n:
      {
        return xaPass1Loop(rest, al_wrap((pos + al_len(head(tail(ins))))), vbase, tbl);
      }
      case 49n:
      {
        return xaPass1Loop(rest, al_wrap((pos + head(tail(ins)))), vbase, tbl);
      }
      case 50n:
      {
        return xaPass1Loop(rest, al_wrap((pos + xaAlign8Pad(pos))), vbase, tbl);
      }
      default:
      {
        if (numberp(op)) {
          return xaPass1Loop(rest, al_wrap((pos + xaInstSize(ins, pos))), vbase, tbl);
        } else {
          return null;
        }
      }
    }
  }
}

/**
 * Fuse the all-numeric check into sizing when emitting data. A mixed stream retries from the original
 * position and label table, returning `(numeric-insts size . labels)` for pass 2.
 */
// local
function xaPass1Data(insts, pos, vbase, tbl) {
  const p1 = xaPass1Loop(insts, pos, vbase, tbl);
  if ((p1 === null)) {
    const norm = xaNormInstsLoop(insts, null);
    return cons(norm, xaPass1Loop(norm, pos, vbase, tbl));
  } else {
    return cons(insts, p1);
  }
}

/** Use one chunk for common data words. The generic encoder handles arbitrary-precision integers. */
function xaPushDataU64Raw(n, acc) {
  if (al_eq(n, 0n)) {
    return cons(-8n, acc);
  } else if (((n >= -1152921504606846976n) && (n <= 1152921504606846975n))) {
    return cons(bytesU64(n), acc);
  } else {
    return xaPushU64Raw(n, acc);
  }
}

/** Assembler pass 2: encode IR at its resolved vaddr, using one byte chunk per data word. */
function xaPass2RawLoop(insts, pos, vbase, lbls, acc) {
  if ((insts === null)) {
    return acc;
  } else {
    const ins = head(insts);
    const rest = tail(insts);
    const op = head(ins);
    switch (op) {
      case 0n:
      {
        return xaPass2RawLoop(rest, pos, vbase, lbls, acc);
      }
      case 46n:
      {
        return xaPass2RawLoop(rest, al_wrap((pos + 8n)), vbase, lbls, xaPushDataU64Raw(head(tail(ins)), acc));
      }
      case 47n:
      {
        return xaPass2RawLoop(rest, al_wrap((pos + 8n)), vbase, lbls, xaPushDataU64Raw(xaLookupLabel(head(tail(ins)), lbls), acc));
      }
      case 48n:
      {
        const s = head(tail(ins));
        const n = al_len(s);
        return xaPass2RawLoop(rest, al_wrap((pos + n)), vbase, lbls, ((n === 0n) ? acc : cons(s, acc)));
      }
      case 49n:
      {
        const n = head(tail(ins));
        return xaPass2RawLoop(rest, al_wrap((pos + n)), vbase, lbls, xaPushZerosRaw(n, acc));
      }
      case 50n:
      {
        const pad = xaAlign8Pad(pos);
        return xaPass2RawLoop(rest, al_wrap((pos + pad)), vbase, lbls, xaPushZerosRaw(xaAlign8Pad(al_wrap((vbase + pos))), acc));
      }
      default:
      {
        const sz = xaInstSize(ins, pos);
        const va = al_wrap((vbase + pos));
        const nacc = xaEncInstRaw(ins, va, lbls, acc);
        return xaPass2RawLoop(rest, al_wrap((pos + sz)), vbase, lbls, nacc);
      }
    }
  }
}

/** Round a byte offset up to the next 4096-byte Linux ELF page boundary. */
function xaPageAlign(n) {
  const rem = al_mod(n, 4096n);
  if (al_equal(rem, 0n)) {
    return n;
  } else {
    const diff = (4096n - rem);
    return (n + diff);
  }
}

/** Emit the 64-byte static Linux x86-64 ELF64 executable header (ET_EXEC, EM_X86_64) declaring `phnum` PHDRs at offset 64. */
function xaPushElfEhdrPhnumRaw(entry, phnum, acc) {
  const __th_1 = acc;
  const __th_2 = cons(xaPk4(127n, 69n, 76n, 70n), __th_1);
  const __th_3 = cons(xaPk4(2n, 1n, 1n, 0n), __th_2);
  const __th_4 = cons(-8n, __th_3);
  const __th_5 = cons(xaPk4(2n, 0n, 62n, 0n), __th_4);
  const __th_6 = cons(xaPk4(1n, 0n, 0n, 0n), __th_5);
  const __th_7 = xaPushU64Raw(entry, __th_6);
  const __th_8 = xaPushU64Raw(64n, __th_7);
  const __th_9 = cons(-12n, __th_8);
  const __th_10 = cons(xaPk4(64n, 0n, 56n, 0n), __th_9);
  const __th_11 = cons(xaPkU32(phnum), __th_10);
  return cons(-4n, __th_11);
}

/** Emit the 64-byte static Linux x86-64 ELF64 executable header (ET_EXEC, EM_X86_64, 2 PHDRs). */
function xaPushElfEhdrRaw(entry, acc) {
  return xaPushElfEhdrPhnumRaw(entry, 2n, acc);
}

/** First code byte offset of a 3-PHDR AIR ELF image: 64-byte header + 3 x 56-byte PHDRs + the 40-byte JIT note. */
function xaElfAirJitCodeOff() {
  return 272n;
}

/**
 * Emit the PT_NOTE PHDR (file offset 232, inside the first PT_LOAD) followed by the 40-byte `ALIEN_AIR_1` note
 * (type 0x41495201) whose NUL-terminated 15-char `desc` (`M4B_X64_JIT_V01`, `A64_AIR_JIT_V01`) tags JIT-capable
 * AIR compiler binaries; it must be the last PHDR so the note bytes land at 232..272.
 */
function xaPushAirJitNoteRaw(vbase, desc, acc) {
  if ((!(stringp(desc) && (al_len(desc) === 15n)))) {
    throw new Error("AIR JIT ELF note descriptor must be a 15-byte string");
  } else {
    const nva = (vbase + 232n);
    const __th_1 = acc;
    const __th_2 = cons(xaPkU32(4n), __th_1);
    const __th_3 = cons(xaPkU32(4n), __th_2);
    const __th_4 = xaPushU64Raw(232n, __th_3);
    const __th_5 = xaPushU64Raw(nva, __th_4);
    const __th_6 = xaPushU64Raw(nva, __th_5);
    const __th_7 = xaPushU64Raw(40n, __th_6);
    const __th_8 = xaPushU64Raw(40n, __th_7);
    const __th_9 = xaPushU64Raw(4n, __th_8);
    const __th_10 = cons(xaPkU32(12n), __th_9);
    const __th_11 = cons(xaPkU32(16n), __th_10);
    const __th_12 = cons(xaPkU32(1095324161n), __th_11);
    const __th_13 = cons(("ALIEN_" + "AIR_1"), __th_12);
    const __th_14 = cons(-1n, __th_13);
    const __th_15 = cons(desc, __th_14);
    return cons(-1n, __th_15);
  }
}

/** Emit one 56-byte PT_LOAD ELF64 program header with 4096-byte page alignment. */
function xaPushElfPhdrRaw(flags, off, vaddr, filesz, memsz, acc) {
  const __th_1 = acc;
  const __th_2 = cons(xaPkU32(1n), __th_1);
  const __th_3 = cons(xaPkU32(flags), __th_2);
  const __th_4 = xaPushU64Raw(off, __th_3);
  const __th_5 = xaPushU64Raw(vaddr, __th_4);
  const __th_6 = xaPushU64Raw(vaddr, __th_5);
  const __th_7 = xaPushU64Raw(filesz, __th_6);
  const __th_8 = xaPushU64Raw(memsz, __th_7);
  return xaPushU64Raw(4096n, __th_8);
}

/** Return the non-negative magnitude of an integer for branch-relaxation distance bounds. */
function xaAbsVal(n) {
  if ((n < 0n)) {
    return (0n - n);
  } else {
    return n;
  }
}

/** Pre-relaxation pass recording each label's initial vaddr and cumulative alignment-directive count. */
function xaPass1AlignLoop(insts, pos, vbase, acnt, tbl) {
  if ((insts === null)) {
    return cons(pos, tbl);
  } else {
    const ins = head(insts);
    const op = head(ins);
    if ((op === 0n)) {
      return xaPass1AlignLoop(tail(insts), pos, vbase, acnt, xaLblPut(nth(1n, ins), cons(al_wrap((vbase + pos)), acnt), tbl));
    } else {
      const sz = xaInstSize(ins, pos);
      if (((op === 51n) || (op === 50n))) {
        return xaPass1AlignLoop(tail(insts), al_wrap((pos + sz)), vbase, al_wrap((acnt + 1n)), tbl);
      } else {
        return xaPass1AlignLoop(tail(insts), al_wrap((pos + sz)), vbase, acnt, tbl);
      }
    }
  }
}

/** Conservatively prove a branch fits in rel8 even if intervening align directives add up to 15 bytes each. */
function xaCanShortBrP(lbl, va, acnt, tbl) {
  const info = xaSbGetVal(lbl, tbl);
  if ((info === null)) {
    return null;
  } else {
    const dstva = head(info);
    const dstac = tail(info);
    const delta = al_wrap((al_wrap((dstva - va)) - 2n));
    const dist = xaAbsVal(delta);
    const ddelta = al_wrap((dstac - acnt));
    const dac = xaAbsVal(ddelta);
    const pad = al_wrap((dac * 15n));
    return al_bool((al_wrap((dist + pad)) <= 120n));
  }
}

/** Single-pass branch relaxation: shrink qualifying jmp/jcc to 2-byte short forms while recording final label vaddrs. */
function xaRelaxPass1Loop(insts, oldp, newp, vbase, acnt, tbla, tbl1, acc) {
  if ((insts === null)) {
    return [newp, tbl1, reverse(acc)];
  } else {
    const ins = head(insts);
    const op = head(ins);
    if ((op === 0n)) {
      return xaRelaxPass1Loop(tail(insts), oldp, newp, vbase, acnt, tbla, xaLblPut(nth(1n, ins), al_wrap((vbase + newp)), tbl1), cons(ins, acc));
    } else if ((op === 51n)) {
      return xaRelaxP1Align16(ins, tail(insts), oldp, newp, vbase, acnt, tbla, tbl1, acc);
    } else if ((op === 50n)) {
      return xaRelaxP1Align8(ins, tail(insts), oldp, newp, vbase, acnt, tbla, tbl1, acc);
    } else {
      const va = al_wrap((vbase + oldp));
      if (((op === 5n) && al_truthy(xaCanShortBrP(nth(2n, ins), va, acnt, tbla)))) {
        return xaRelaxPass1Loop(tail(insts), al_wrap((oldp + 6n)), al_wrap((newp + 2n)), vbase, acnt, tbla, tbl1, cons([6n, nth(1n, ins), nth(2n, ins)], acc));
      } else if (((op === 7n) && al_truthy(xaCanShortBrP(nth(1n, ins), va, acnt, tbla)))) {
        return xaRelaxPass1Loop(tail(insts), al_wrap((oldp + 5n)), al_wrap((newp + 2n)), vbase, acnt, tbla, tbl1, cons([8n, nth(1n, ins)], acc));
      } else {
        const sz = xaInstSize(ins, oldp);
        return xaRelaxPass1Loop(tail(insts), al_wrap((oldp + sz)), al_wrap((newp + sz)), vbase, acnt, tbla, tbl1, cons(ins, acc));
      }
    }
  }
}

/** Track old vs relaxed 16-byte alignment padding deltas during branch relaxation. */
function xaRelaxP1Align16(ins, rem, oldp, newp, vbase, acnt, tbla, tbl1, acc) {
  const osz = xaAlign16Pad(oldp);
  const nsz = xaAlign16Pad(newp);
  return xaRelaxPass1Loop(rem, al_wrap((oldp + osz)), al_wrap((newp + nsz)), vbase, al_wrap((acnt + 1n)), tbla, tbl1, cons(ins, acc));
}

/** Track old vs relaxed 8-byte alignment padding deltas during branch relaxation. */
function xaRelaxP1Align8(ins, rem, oldp, newp, vbase, acnt, tbla, tbl1, acc) {
  const osz = xaAlign8Pad(oldp);
  const nsz = xaAlign8Pad(newp);
  return xaRelaxPass1Loop(rem, al_wrap((oldp + osz)), al_wrap((newp + nsz)), vbase, al_wrap((acnt + 1n)), tbla, tbl1, cons(ins, acc));
}

/** Normalize, pre-measure, and relax a code IR chunk into final size, label table, and shrunk IR. */
function xaRelaxCodeChunk(insts, startpos, vbase, seedtbl) {
  const ninsts = xaNormInsts(insts);
  const p1a = xaPass1AlignLoop(ninsts, startpos, vbase, 0n, null);
  return xaRelaxPass1Loop(ninsts, startpos, startpos, vbase, 0n, tail(p1a), seedtbl, null);
}

/** Assemble code/data/bss into a 2-segment (RX text + RW data/bss) static ELF64 image at vbase 0x400000. */
function xaEmitElfCore(codeinsts, datainsts, bsssize) {
  const vbase = 4194304n;
  const codeoff = 176n;
  const rel = xaRelaxCodeChunk(codeinsts, codeoff, vbase, null);
  const codeend = head(rel);
  const tbl1 = nth(1n, rel);
  const rcode = nth(2n, rel);
  const dnorm = xaNormInsts(datainsts);
  const dataoff = xaPageAlign(codeend);
  const datavaddr = (vbase + dataoff);
  const p1d = xaPass1Loop(dnorm, 0n, datavaddr, tbl1);
  const datasz = head(p1d);
  const tbl2 = tail(p1d);
  const bsspad = xaAlign8Pad(datasz);
  const bssvaddr = ((datavaddr + datasz) + bsspad);
  const tbl3 = xaLblPut("xa_bss_base", bssvaddr, tbl2);
  const entry = xaLookupLabel("_start", tbl3);
  const dmemsz = ((datasz + bsspad) + bsssize);
  const r0 = xaPushElfEhdrRaw(entry, null);
  const r1 = xaPushElfPhdrRaw(5n, 0n, vbase, codeend, codeend, r0);
  const r2 = xaPushElfPhdrRaw(6n, dataoff, datavaddr, datasz, dmemsz, r1);
  const r3 = xaPass2RawLoop(rcode, codeoff, vbase, tbl3, r2);
  const padlen = (dataoff - codeend);
  const r4 = xaPushZerosRaw(padlen, r3);
  const r5 = xaPass2RawLoop(dnorm, 0n, datavaddr, tbl3, r4);
  const chunks = reverse(r5);
  const totbytes = (dataoff + datasz);
  const codesz = (codeend - codeoff);
  return [chunks, totbytes, codesz, datasz, tbl3];
}

/** Assemble code/data/bss into (totbytes . packed-chunks) ready for direct binary ELF output. */
function xaEmitElfPacked(codeinsts, datainsts, bsssize) {
  const core = xaEmitElfCore(codeinsts, datainsts, bsssize);
  return cons(nth(1n, core), head(core));
}

/** Initialize a streaming incremental assembler state (current-pos global-label-map reverse-chunk-acc). */
function xaStreamNew(startpos, seedtbl) {
  return [startpos, seedtbl, null];
}

/** Emit a rel32 jmp/call opcode byte plus an unresolved (label . next-vaddr) patch placeholder. */
function xaStreamPushRel5(opc, lbl, vaddr, acc) {
  const pfx = xaPk1(opc);
  const a1 = cons(pfx, acc);
  const nxt = al_wrap((vaddr + 5n));
  const ref = cons(lbl, nxt);
  return cons(ref, a1);
}

/** Emit a resolved rel32 jmp/call immediately if target is known, else emit a streaming patch ref. */
function xaStreamEncRel5(opc, lbl, vaddr, lbls, acc) {
  const dst = xaLblGetVal(lbl, lbls);
  if ((dst === null)) {
    return xaStreamPushRel5(opc, lbl, vaddr, acc);
  } else {
    return xaEncRel5Dst(opc, lbl, dst, vaddr, acc);
  }
}

/** Emit a near jcc 2-byte opcode plus an unresolved (label . next-vaddr) patch placeholder. */
function xaStreamPushJcc(cc, lbl, vaddr, acc) {
  const ccnum = xaCcCode(cc);
  const opc2 = al_wrap((128n + ccnum));
  const pfx = xaPk2(15n, opc2);
  const a1 = cons(pfx, acc);
  const nxt = al_wrap((vaddr + 6n));
  const ref = cons(lbl, nxt);
  return cons(ref, a1);
}

/** Emit a resolved near jcc immediately if target is known, else emit a streaming patch ref. */
function xaStreamEncJcc(cc, lbl, vaddr, lbls, acc) {
  const dst = xaLblGetVal(lbl, lbls);
  if ((dst === null)) {
    return xaStreamPushJcc(cc, lbl, vaddr, acc);
  } else {
    return xaEncJccDst(cc, lbl, dst, vaddr, acc);
  }
}

/** Emit a RIP-relative op's REX+opcode+ModRM prefix plus an unresolved (label . next-vaddr) placeholder. */
function xaStreamPushRipop(opc, r, lbl, vaddr, acc) {
  const rex = xaRexW1(xaRegHi(r), 0n);
  const mrm = xaModrm(0n, xaRegLo(r), 5n);
  const pfx = (216172782113783808n | (rex | (al_wrap((opc << 8n)) | al_wrap((mrm << 16n)))));
  const a1 = cons(pfx, acc);
  const nxt = al_wrap((vaddr + 7n));
  const ref = cons(lbl, nxt);
  return cons(ref, a1);
}

/** Emit a resolved RIP-relative op immediately if target is known, else emit a streaming patch ref. */
function xaStreamEncRipop(opc, r, lbl, vaddr, lbls, acc) {
  const dst = xaLblGetVal(lbl, lbls);
  if ((dst === null)) {
    return xaStreamPushRipop(opc, r, lbl, vaddr, acc);
  } else {
    return xaEncRipopDst(opc, r, lbl, dst, vaddr, acc);
  }
}

/**
 * Packs a pass-1 byte offset and alignment count into one fixnum `(pos << 20) | acnt` (falling back to a
 * cons pair) for allocation-free short-branch checks.
 */
function xaPackPosAcnt(pos, acnt) {
  if (((pos >= 0n) && (pos < 1099511627776n) && (acnt >= 0n) && (acnt < 1048576n))) {
    return (al_wrap((pos << 20n)) | acnt);
  } else {
    return cons(pos, acnt);
  }
}

/**
 * Conservatively tests whether a branch can relax to a 2-byte `rel8` encoding, adding 15 bytes per
 * intervening align directive and requiring total distance <= 120.
 */
function xaCanShortBrPosP(lbl, pos, acnt, tbl) {
  const info = xaLblGetVal(lbl, tbl);
  if ((info === null)) {
    return null;
  } else {
    const dstp = (pairp(info) ? head(info) : (info >> 20n));
    const dstac = (pairp(info) ? tail(info) : (info & 1048575n));
    const delta = al_wrap((al_wrap((dstp - pos)) - 2n));
    const dist = ((delta < 0n) ? al_wrap((0n - delta)) : delta);
    const ddelta = al_wrap((dstac - acnt));
    const dac = ((ddelta < 0n) ? al_wrap((0n - ddelta)) : ddelta);
    const pad = al_wrap((dac * 15n));
    return al_bool((al_wrap((dist + pad)) <= 120n));
  }
}

/**
 * Fused pass-1 scan over one function's numeric IR. The public cursor is a byte run since the last event;
 * the inner loop keeps the run's origin fixed and only computes its length when it records an event.
 */
function xaStreamPass1AlignFn(insts, pos, run, evts, meta) {
  return xaStreamPass1AlignCursor(insts, pos, al_wrap((pos - run)), evts, meta);
}

/**
 * Sizes instructions and records compact label, branch and alignment events. `meta` packs
 * hasbr|acnt<<1|nlbls<<21. Returns nil if symbolic opcodes require normalization.
 */
// local
function xaStreamPass1AlignCursor(insts, pos, origin, evts, meta) {
  if ((insts === null)) {
    return [pos, al_wrap((pos - origin)), evts, (meta >> 21n), al_bool((!((meta & 1n) === 0n)))];
  } else {
    const ins = head(insts);
    const rest = tail(insts);
    const op = head(ins);
    switch (op) {
      case 0n:
      {
        const lbl = head(tail(ins));
        const pa = xaPackPosAcnt(pos, ((meta >> 1n) & 1048575n));
        return xaStreamPass1AlignCursor(rest, pos, pos, cons(cons(al_wrap((al_wrap((pos - origin)) << 6n)), cons(pa, lbl)), evts), al_wrap((meta + 2097152n)));
      }
      case 1n:
      case 22n:
      case 23n:
      case 24n:
      case 25n:
      case 26n:
      case 27n:
      case 28n:
      case 29n:
      case 30n:
      {
        return xaStreamPass1AlignCursor(rest, al_wrap((pos + 3n)), origin, evts, meta);
      }
      case 2n:
      case 14n:
      {
        const t1 = tail(ins);
        const t2 = tail(t1);
        const bl = (head(t2) & 7n);
        const disp = head(tail(t2));
        const sib = ((bl === 4n) ? 1n : 0n);
        const sz = (((disp === 0n) && (!(bl === 5n))) ? al_wrap((3n + sib)) : (((disp >= -128n) && (disp <= 127n)) ? al_wrap((4n + sib)) : al_wrap((7n + sib))));
        return xaStreamPass1AlignCursor(rest, al_wrap((pos + sz)), origin, evts, meta);
      }
      case 3n:
      case 39n:
      {
        const t1 = tail(ins);
        const bl = (head(t1) & 7n);
        const disp = head(tail(t1));
        const sib = ((bl === 4n) ? 1n : 0n);
        const sz = (((disp === 0n) && (!(bl === 5n))) ? al_wrap((3n + sib)) : (((disp >= -128n) && (disp <= 127n)) ? al_wrap((4n + sib)) : al_wrap((7n + sib))));
        return xaStreamPass1AlignCursor(rest, al_wrap((pos + sz)), origin, evts, meta);
      }
      case 4n:
      {
        const t1 = tail(ins);
        const sz = xaMovriSize(head(t1), head(tail(t1)));
        return xaStreamPass1AlignCursor(rest, al_wrap((pos + sz)), origin, evts, meta);
      }
      case 5n:
      {
        const lbl = head(tail(tail(ins)));
        const pa = xaPackPosAcnt(pos, ((meta >> 1n) & 1048575n));
        const next = al_wrap((pos + 6n));
        return xaStreamPass1AlignCursor(rest, next, next, cons(cons((al_wrap((al_wrap((pos - origin)) << 6n)) | 5n), cons(pa, lbl)), evts), (meta | 1n));
      }
      case 6n:
      case 8n:
      {
        return xaStreamPass1AlignCursor(rest, al_wrap((pos + 2n)), origin, evts, meta);
      }
      case 7n:
      {
        const lbl = head(tail(ins));
        const pa = xaPackPosAcnt(pos, ((meta >> 1n) & 1048575n));
        const next = al_wrap((pos + 5n));
        return xaStreamPass1AlignCursor(rest, next, next, cons(cons((al_wrap((al_wrap((pos - origin)) << 6n)) | 7n), cons(pa, lbl)), evts), (meta | 1n));
      }
      case 9n:
      {
        return xaStreamPass1AlignCursor(rest, al_wrap((pos + 5n)), origin, evts, meta);
      }
      case 10n:
      case 11n:
      case 12n:
      case 31n:
      case 32n:
      case 33n:
      {
        const imm = head(tail(tail(ins)));
        const sz = (((imm >= -128n) && (imm <= 127n)) ? 4n : 7n);
        return xaStreamPass1AlignCursor(rest, al_wrap((pos + sz)), origin, evts, meta);
      }
      case 13n:
      {
        const t1 = tail(ins);
        const sz = xaTestriSize(head(t1), head(tail(t1)));
        return xaStreamPass1AlignCursor(rest, al_wrap((pos + sz)), origin, evts, meta);
      }
      case 15n:
      case 16n:
      case 17n:
      {
        return xaStreamPass1AlignCursor(rest, al_wrap((pos + 7n)), origin, evts, meta);
      }
      case 18n:
      case 19n:
      {
        const sz = ((head(tail(ins)) >= 8n) ? 2n : 1n);
        return xaStreamPass1AlignCursor(rest, al_wrap((pos + sz)), origin, evts, meta);
      }
      case 21n:
      {
        return xaStreamPass1AlignCursor(rest, al_wrap((pos + 1n)), origin, evts, meta);
      }
      case 34n:
      case 35n:
      case 36n:
      case 37n:
      {
        return xaStreamPass1AlignCursor(rest, al_wrap((pos + 4n)), origin, evts, meta);
      }
      case 50n:
      case 51n:
      {
        const next = al_wrap((pos + ((op === 51n) ? xaAlign16Pad(pos) : xaAlign8Pad(pos))));
        return xaStreamPass1AlignCursor(rest, next, next, cons((al_wrap((al_wrap((pos - origin)) << 6n)) | op), evts), al_wrap((meta + 2n)));
      }
      default:
      {
        if (numberp(op)) {
          return xaStreamPass1AlignCursor(rest, al_wrap((pos + xaInstSize(ins, pos))), origin, evts, meta);
        } else {
          return null;
        }
      }
    }
  }
}

/** Populates a hash map of label -> packed `(pos, acnt)` from compact pass-1 events for branch-relaxation lookup (>8 labels). */
function xaBuildTblaMap(fevts, tbl) {
  if ((fevts === null)) {
    return tbl;
  } else {
    const ev = head(fevts);
    if ((pairp(ev) && ((head(ev) & 63n) === 0n))) {
      const pl = tail(ev);
      return xaBuildTblaMap(tail(fevts), mapPut(tbl, tail(pl), head(pl)));
    } else {
      return xaBuildTblaMap(tail(fevts), tbl);
    }
  }
}

/** Builds an alist of `(lbl . packed (pos, acnt))` from compact pass-1 events for branch relaxation (<=8 labels). */
function xaBuildTblaAlist(fevts, tbl) {
  if ((fevts === null)) {
    return tbl;
  } else {
    const ev = head(fevts);
    if ((pairp(ev) && ((head(ev) & 63n) === 0n))) {
      const pl = tail(ev);
      return xaBuildTblaAlist(tail(fevts), cons(cons(tail(pl), head(pl)), tbl));
    } else {
      return xaBuildTblaAlist(tail(fevts), tbl);
    }
  }
}

/** Commits final global and local label virtual addresses directly from compact pass-1 events when a function has no relaxable branches. */
function xaApplyEvtsNobr(fevts, vbase, usemap, gtbl, ltbl) {
  if ((fevts === null)) {
    return cons(gtbl, ltbl);
  } else {
    const ev = head(fevts);
    if ((pairp(ev) && ((head(ev) & 63n) === 0n))) {
      const pl = tail(ev);
      const pa = head(pl);
      const lbl = tail(pl);
      const pos = (pairp(pa) ? head(pa) : (pa >> 20n));
      const addr = al_wrap((vbase + pos));
      if (numberp(lbl)) {
        return xaApplyEvtsNobr(tail(fevts), vbase, usemap, gtbl, (al_truthy(usemap) ? mapPut(ltbl, lbl, addr) : cons(cons(lbl, addr), ltbl)));
      } else {
        return xaApplyEvtsNobr(tail(fevts), vbase, usemap, mapPut(((gtbl === null) ? new Map() : gtbl), lbl, addr), ltbl);
      }
    } else {
      return xaApplyEvtsNobr(tail(fevts), vbase, usemap, gtbl, ltbl);
    }
  }
}

/** Relax and stream-encode a top-level IR chunk, updating position, global labels, and chunk accumulator. */
function xaStreamAddIr(insts, vbase, sst) {
  return xaStreamAddFnIr(insts, vbase, sst);
}

/**
 * Walks compact pass-1 events in one pass to relax eligible `jcc`/`jmp` branches to 2-byte `rel8` form, recompute
 * align padding and label addresses, and record per-branch short flags.
 */
function xaRelaxFnEvents(evts, newp, vbase, tbla, usemap, gtbl, ltbl, brflags) {
  if ((evts === null)) {
    return [newp, gtbl, ltbl, reverse(brflags)];
  } else {
    const ev = head(evts);
    const rest = tail(evts);
    if (pairp(ev)) {
      const hdr = head(ev);
      const op = (hdr & 63n);
      const p0 = al_wrap((newp + (hdr >> 6n)));
      const pl = tail(ev);
      const pa = head(pl);
      const lbl = tail(pl);
      switch (op) {
        case 0n:
        {
          const addr = al_wrap((vbase + p0));
          if (numberp(lbl)) {
            return xaRelaxFnEvents(rest, p0, vbase, tbla, usemap, gtbl, (al_truthy(usemap) ? mapPut(ltbl, lbl, addr) : cons(cons(lbl, addr), ltbl)), brflags);
          } else {
            return xaRelaxFnEvents(rest, p0, vbase, tbla, usemap, mapPut(((gtbl === null) ? new Map() : gtbl), lbl, addr), ltbl, brflags);
          }
        }
        case 5n:
        {
          const oldp = (pairp(pa) ? head(pa) : (pa >> 20n));
          const acnt = (pairp(pa) ? tail(pa) : (pa & 1048575n));
          if (al_truthy(xaCanShortBrPosP(lbl, oldp, acnt, tbla))) {
            return xaRelaxFnEvents(rest, al_wrap((p0 + 2n)), vbase, tbla, usemap, gtbl, ltbl, cons(true, brflags));
          } else {
            return xaRelaxFnEvents(rest, al_wrap((p0 + 6n)), vbase, tbla, usemap, gtbl, ltbl, cons(null, brflags));
          }
        }
        default:
        {
          const oldp = (pairp(pa) ? head(pa) : (pa >> 20n));
          const acnt = (pairp(pa) ? tail(pa) : (pa & 1048575n));
          if (al_truthy(xaCanShortBrPosP(lbl, oldp, acnt, tbla))) {
            return xaRelaxFnEvents(rest, al_wrap((p0 + 2n)), vbase, tbla, usemap, gtbl, ltbl, cons(true, brflags));
          } else {
            return xaRelaxFnEvents(rest, al_wrap((p0 + 5n)), vbase, tbla, usemap, gtbl, ltbl, cons(null, brflags));
          }
        }
      }
    } else {
      const op = (ev & 63n);
      const p0 = al_wrap((newp + (ev >> 6n)));
      if ((op === 51n)) {
        return xaRelaxFnEvents(rest, al_wrap((p0 + xaAlign16Pad(p0))), vbase, tbla, usemap, gtbl, ltbl, brflags);
      } else {
        return xaRelaxFnEvents(rest, al_wrap((p0 + xaAlign8Pad(p0))), vbase, tbla, usemap, gtbl, ltbl, brflags);
      }
    }
  }
}

/** Per-function streaming encoder routing numeric local labels to ltbl and named labels to gtbl. */
function xaStreamFnEncInst(ins, vaddr, gtbl, ltbl, acc) {
  const op = head(ins);
  switch (op) {
    case 7n:
    {
      const lbl = nth(1n, ins);
      return xaStreamEncRel5(233n, lbl, vaddr, (numberp(lbl) ? ltbl : gtbl), acc);
    }
    case 9n:
    {
      const lbl = nth(1n, ins);
      return xaStreamEncRel5(232n, lbl, vaddr, (numberp(lbl) ? ltbl : gtbl), acc);
    }
    case 5n:
    {
      const lbl = nth(2n, ins);
      return xaStreamEncJcc(nth(1n, ins), lbl, vaddr, (numberp(lbl) ? ltbl : gtbl), acc);
    }
    case 15n:
    {
      const lbl = nth(2n, ins);
      return xaStreamEncRipop(141n, nth(1n, ins), lbl, vaddr, (numberp(lbl) ? ltbl : gtbl), acc);
    }
    case 16n:
    {
      const lbl = nth(2n, ins);
      return xaStreamEncRipop(139n, nth(1n, ins), lbl, vaddr, (numberp(lbl) ? ltbl : gtbl), acc);
    }
    case 17n:
    {
      const lbl = nth(1n, ins);
      return xaStreamEncRipop(137n, nth(2n, ins), lbl, vaddr, (numberp(lbl) ? ltbl : gtbl), acc);
    }
    case 6n:
    {
      const lbl = nth(2n, ins);
      return xaEncJccsRaw(nth(1n, ins), lbl, vaddr, (numberp(lbl) ? ltbl : gtbl), acc);
    }
    case 8n:
    {
      const lbl = nth(1n, ins);
      return xaEncJmpsRawTo(lbl, vaddr, (numberp(lbl) ? ltbl : gtbl), acc);
    }
    case 47n:
    {
      const lbl = nth(1n, ins);
      return xaEncInstRaw(ins, vaddr, (numberp(lbl) ? ltbl : gtbl), acc);
    }
    default:
    {
      return xaEncInstRaw(ins, vaddr, gtbl, acc);
    }
  }
}

/**
 * 6-register direct self-TCO pass-2 encoder for one function's relaxed IR (valid whenever `vbase` is 16-byte aligned).
 * Inlines the hot `memop`/`movri`/`aluri`/`testri` encoders to eliminate mutual tail-call frame churn.
 */
function xaStreamFnPass2Loop(insts, va, gtbl, ltbl, brflags, acc) {
  if ((insts === null)) {
    return acc;
  } else {
    const ins = head(insts);
    const rest = tail(insts);
    const op = head(ins);
    switch (op) {
      case 0n:
      {
        return xaStreamFnPass2Loop(rest, va, gtbl, ltbl, brflags, acc);
      }
      case 1n:
      {
        const fields = tail(ins);
        return xaStreamFnPass2Loop(rest, al_wrap((va + 3n)), gtbl, ltbl, brflags, cons(xaEncRrWord(137n, head(fields), head(tail(fields))), acc));
      }
      case 2n:
      case 14n:
      {
        const t1 = tail(ins);
        const t2 = tail(t1);
        const r = head(t1);
        const base = head(t2);
        const disp = head(tail(t2));
        const opc8 = ((op === 2n) ? 35584n : 36096n);
        const bl = (base & 7n);
        const hassib = al_bool((bl === 4n));
        const rex = (((r >= 8n) ? 76n : 72n) | ((base >= 8n) ? 1n : 0n));
        const hdr = ((rex | opc8) | al_wrap(((al_wrap(((r & 7n) << 3n)) | bl) << 16n)));
        if (((disp === 0n) && (!(bl === 5n)))) {
          if (al_truthy(hassib)) {
            return xaStreamFnPass2Loop(rest, al_wrap((va + 4n)), gtbl, ltbl, brflags, cons((288230376755691520n | hdr), acc));
          } else {
            return xaStreamFnPass2Loop(rest, al_wrap((va + 3n)), gtbl, ltbl, brflags, cons((216172782113783808n | hdr), acc));
          }
        } else if (((disp >= -128n) && (disp <= 127n))) {
          const h3 = (hdr | 4194304n);
          if (al_truthy(hassib)) {
            return xaStreamFnPass2Loop(rest, al_wrap((va + 5n)), gtbl, ltbl, brflags, cons((360287970793619456n | (h3 | al_wrap(((disp & 255n) << 32n)))), acc));
          } else {
            return xaStreamFnPass2Loop(rest, al_wrap((va + 4n)), gtbl, ltbl, brflags, cons((288230376151711744n | (h3 | al_wrap(((disp & 255n) << 24n)))), acc));
          }
        } else {
          const d32 = (xaChkI32(disp, "mem32") & 4294967295n);
          const h3 = (hdr | 8388608n);
          if (al_truthy(hassib)) {
            return xaStreamFnPass2Loop(rest, al_wrap((va + 8n)), gtbl, ltbl, brflags, cons((360287970189639716n | al_wrap((d32 << 8n))), cons((216172782113783808n | h3), acc)));
          } else {
            return xaStreamFnPass2Loop(rest, al_wrap((va + 7n)), gtbl, ltbl, brflags, cons((504403158265495552n | (h3 | al_wrap((d32 << 24n)))), acc));
          }
        }
      }
      case 3n:
      case 39n:
      {
        const t1 = tail(ins);
        const t2 = tail(t1);
        const base = head(t1);
        const disp = head(t2);
        const r = head(tail(t2));
        const is3 = al_bool((op === 3n));
        const opc8 = (al_truthy(is3) ? 35072n : 34816n);
        const bl = (base & 7n);
        const hassib = al_bool((bl === 4n));
        const rex = ((al_truthy(is3) ? 72n : 64n) | (((r >= 8n) ? 4n : 0n) | ((base >= 8n) ? 1n : 0n)));
        const hdr = ((rex | opc8) | al_wrap(((al_wrap(((r & 7n) << 3n)) | bl) << 16n)));
        if (((disp === 0n) && (!(bl === 5n)))) {
          if (al_truthy(hassib)) {
            return xaStreamFnPass2Loop(rest, al_wrap((va + 4n)), gtbl, ltbl, brflags, cons((288230376755691520n | hdr), acc));
          } else {
            return xaStreamFnPass2Loop(rest, al_wrap((va + 3n)), gtbl, ltbl, brflags, cons((216172782113783808n | hdr), acc));
          }
        } else if (((disp >= -128n) && (disp <= 127n))) {
          const h3 = (hdr | 4194304n);
          if (al_truthy(hassib)) {
            return xaStreamFnPass2Loop(rest, al_wrap((va + 5n)), gtbl, ltbl, brflags, cons((360287970793619456n | (h3 | al_wrap(((disp & 255n) << 32n)))), acc));
          } else {
            return xaStreamFnPass2Loop(rest, al_wrap((va + 4n)), gtbl, ltbl, brflags, cons((288230376151711744n | (h3 | al_wrap(((disp & 255n) << 24n)))), acc));
          }
        } else {
          const d32 = (xaChkI32(disp, "mem32") & 4294967295n);
          const h3 = (hdr | 8388608n);
          if (al_truthy(hassib)) {
            return xaStreamFnPass2Loop(rest, al_wrap((va + 8n)), gtbl, ltbl, brflags, cons((360287970189639716n | al_wrap((d32 << 8n))), cons((216172782113783808n | h3), acc)));
          } else {
            return xaStreamFnPass2Loop(rest, al_wrap((va + 7n)), gtbl, ltbl, brflags, cons((504403158265495552n | (h3 | al_wrap((d32 << 24n)))), acc));
          }
        }
      }
      case 4n:
      {
        const t1 = tail(ins);
        const dst = head(t1);
        const imm = head(tail(t1));
        const hi = xaRegHi(dst);
        const dlo = xaRegLo(dst);
        if (al_truthy(xaU32Fits(imm))) {
          const opb = al_wrap((184n + dlo));
          if ((hi === 1n)) {
            return xaStreamFnPass2Loop(rest, al_wrap((va + 6n)), gtbl, ltbl, brflags, cons((432345564227567681n | (al_wrap((opb << 8n)) | al_wrap((imm << 16n)))), acc));
          } else {
            return xaStreamFnPass2Loop(rest, al_wrap((va + 5n)), gtbl, ltbl, brflags, cons((360287970189639680n | (opb | al_wrap((imm << 8n)))), acc));
          }
        } else {
          const rex = xaRexB(hi);
          if (al_truthy(xaI32Fits(imm))) {
            return xaStreamFnPass2Loop(rest, al_wrap((va + 7n)), gtbl, ltbl, brflags, cons(
              (504403158265546496n | (rex | (al_wrap((xaModrm(3n, 0n, dlo) << 16n)) | al_wrap(((imm & 4294967295n) << 24n))))),
              acc
            ));
          } else {
            return xaStreamFnPass2Loop(rest, al_wrap((va + 10n)), gtbl, ltbl, brflags, xaPushU64Raw(imm, cons(xaPk2(rex, al_wrap((184n + dlo))), acc)));
          }
        }
      }
      case 5n:
      {
        const t1 = tail(ins);
        const cc = head(t1);
        const lbl = head(tail(t1));
        const issh = (pairp(brflags) ? head(brflags) : null);
        const nbr = (pairp(brflags) ? tail(brflags) : null);
        if (al_truthy(issh)) {
          return xaStreamFnPass2Loop(rest, al_wrap((va + 2n)), gtbl, ltbl, nbr, xaEncJccsRaw(cc, lbl, va, (numberp(lbl) ? ltbl : gtbl), acc));
        } else {
          return xaStreamFnPass2Loop(rest, al_wrap((va + 6n)), gtbl, ltbl, nbr, xaStreamEncJcc(cc, lbl, va, (numberp(lbl) ? ltbl : gtbl), acc));
        }
      }
      case 6n:
      {
        const t1 = tail(ins);
        const cc = head(t1);
        const lbl = head(tail(t1));
        return xaStreamFnPass2Loop(rest, al_wrap((va + 2n)), gtbl, ltbl, brflags, xaEncJccsRaw(cc, lbl, va, (numberp(lbl) ? ltbl : gtbl), acc));
      }
      case 7n:
      {
        const lbl = head(tail(ins));
        const issh = (pairp(brflags) ? head(brflags) : null);
        const nbr = (pairp(brflags) ? tail(brflags) : null);
        if (al_truthy(issh)) {
          return xaStreamFnPass2Loop(rest, al_wrap((va + 2n)), gtbl, ltbl, nbr, xaEncJmpsRawTo(lbl, va, (numberp(lbl) ? ltbl : gtbl), acc));
        } else {
          return xaStreamFnPass2Loop(rest, al_wrap((va + 5n)), gtbl, ltbl, nbr, xaStreamEncRel5(233n, lbl, va, (numberp(lbl) ? ltbl : gtbl), acc));
        }
      }
      case 8n:
      {
        const lbl = head(tail(ins));
        return xaStreamFnPass2Loop(rest, al_wrap((va + 2n)), gtbl, ltbl, brflags, xaEncJmpsRawTo(lbl, va, (numberp(lbl) ? ltbl : gtbl), acc));
      }
      case 9n:
      {
        const lbl = head(tail(ins));
        return xaStreamFnPass2Loop(rest, al_wrap((va + 5n)), gtbl, ltbl, brflags, xaStreamEncRel5(232n, lbl, va, (numberp(lbl) ? ltbl : gtbl), acc));
      }
      case 10n:
      case 11n:
      case 12n:
      case 31n:
      case 32n:
      case 33n:
      {
        const t1 = tail(ins);
        const dst = head(t1);
        const imm = head(tail(t1));
        const rex = xaRexB(xaRegHi(dst));
        const mrm = xaModrm(3n, xaAluRiExt(op), xaRegLo(dst));
        if (((imm >= -128n) && (imm <= 127n))) {
          return xaStreamFnPass2Loop(rest, al_wrap((va + 4n)), gtbl, ltbl, brflags, cons((288230376151745280n | (rex | (al_wrap((mrm << 16n)) | al_wrap(((imm & 255n) << 24n))))), acc));
        } else {
          return xaStreamFnPass2Loop(rest, al_wrap((va + 7n)), gtbl, ltbl, brflags, cons(
            (504403158265528576n | (rex | (al_wrap((mrm << 16n)) | al_wrap(((xaChkI32(imm, "alu-ri") & 4294967295n) << 24n))))),
            acc
          ));
        }
      }
      case 13n:
      {
        const t1 = tail(ins);
        const dst = head(t1);
        const imm = head(tail(t1));
        if (((imm >= 0n) && (imm <= 127n))) {
          if ((dst === 0n)) {
            return xaStreamFnPass2Loop(rest, al_wrap((va + 2n)), gtbl, ltbl, brflags, cons(xaPk2(168n, imm), acc));
          } else if ((dst <= 3n)) {
            return xaStreamFnPass2Loop(rest, al_wrap((va + 3n)), gtbl, ltbl, brflags, cons((216172782113784054n | (al_wrap((xaModrm(3n, 0n, dst) << 8n)) | al_wrap((imm << 16n)))), acc));
          } else if ((dst <= 7n)) {
            return xaStreamFnPass2Loop(rest, al_wrap((va + 4n)), gtbl, ltbl, brflags, cons((288230376151774784n | (al_wrap((xaModrm(3n, 0n, dst) << 16n)) | al_wrap((imm << 24n)))), acc));
          } else {
            return xaStreamFnPass2Loop(rest, al_wrap((va + 4n)), gtbl, ltbl, brflags, cons(
              (288230376151774785n | (al_wrap((xaModrm(3n, 0n, xaRegLo(dst)) << 16n)) | al_wrap((imm << 24n)))),
              acc
            ));
          }
        } else {
          const rex = xaRexB(xaRegHi(dst));
          const mrm = xaModrm(3n, 0n, xaRegLo(dst));
          return xaStreamFnPass2Loop(rest, al_wrap((va + 7n)), gtbl, ltbl, brflags, cons(
            (504403158265558784n | (rex | (al_wrap((mrm << 16n)) | al_wrap(((xaChkI32(imm, "test-ri") & 4294967295n) << 24n))))),
            acc
          ));
        }
      }
      case 15n:
      {
        const t1 = tail(ins);
        const r = head(t1);
        const lbl = head(tail(t1));
        return xaStreamFnPass2Loop(rest, al_wrap((va + 7n)), gtbl, ltbl, brflags, xaStreamEncRipop(141n, r, lbl, va, (numberp(lbl) ? ltbl : gtbl), acc));
      }
      case 16n:
      {
        const t1 = tail(ins);
        const r = head(t1);
        const lbl = head(tail(t1));
        return xaStreamFnPass2Loop(rest, al_wrap((va + 7n)), gtbl, ltbl, brflags, xaStreamEncRipop(139n, r, lbl, va, (numberp(lbl) ? ltbl : gtbl), acc));
      }
      case 17n:
      {
        const t1 = tail(ins);
        const lbl = head(t1);
        const r = head(tail(t1));
        return xaStreamFnPass2Loop(rest, al_wrap((va + 7n)), gtbl, ltbl, brflags, xaStreamEncRipop(137n, r, lbl, va, (numberp(lbl) ? ltbl : gtbl), acc));
      }
      case 18n:
      {
        const r = head(tail(ins));
        const hi = xaRegHi(r);
        const opb = al_wrap((80n + xaRegLo(r)));
        if ((hi === 1n)) {
          return xaStreamFnPass2Loop(rest, al_wrap((va + 2n)), gtbl, ltbl, brflags, cons((144115188075855937n | al_wrap((opb << 8n))), acc));
        } else {
          return xaStreamFnPass2Loop(rest, al_wrap((va + 1n)), gtbl, ltbl, brflags, cons((72057594037927936n | opb), acc));
        }
      }
      case 19n:
      {
        const r = head(tail(ins));
        const hi = xaRegHi(r);
        const opb = al_wrap((88n + xaRegLo(r)));
        if ((hi === 1n)) {
          return xaStreamFnPass2Loop(rest, al_wrap((va + 2n)), gtbl, ltbl, brflags, cons((144115188075855937n | al_wrap((opb << 8n))), acc));
        } else {
          return xaStreamFnPass2Loop(rest, al_wrap((va + 1n)), gtbl, ltbl, brflags, cons((72057594037927936n | opb), acc));
        }
      }
      case 21n:
      {
        return xaStreamFnPass2Loop(rest, al_wrap((va + 1n)), gtbl, ltbl, brflags, cons(72057594037928131n, acc));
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
      {
        const fields = tail(ins);
        return xaStreamFnPass2Loop(rest, al_wrap((va + 3n)), gtbl, ltbl, brflags, cons(xaEncRrWord(xaAluRrOpcode(op), head(fields), head(tail(fields))), acc));
      }
      case 34n:
      case 35n:
      case 36n:
      {
        const t1 = tail(ins);
        const dst = head(t1);
        const cnt = head(tail(t1));
        const ext = (() => {
          switch (op) {
            case 34n:
            {
              return 4n;
            }
            case 35n:
            {
              return 5n;
            }
            default:
            {
              return 7n;
            }
          }
        })();
        const rex = xaRexB(xaRegHi(dst));
        const mrm = xaModrm(3n, ext, xaRegLo(dst));
        return xaStreamFnPass2Loop(rest, al_wrap((va + 4n)), gtbl, ltbl, brflags, cons((288230376151761152n | (rex | (al_wrap((mrm << 16n)) | al_wrap(((cnt & 255n) << 24n))))), acc));
      }
      case 37n:
      {
        const t1 = tail(ins);
        return xaStreamFnPass2Loop(rest, al_wrap((va + 4n)), gtbl, ltbl, brflags, xaEncImulrrRaw(head(t1), head(tail(t1)), acc));
      }
      default:
      {
        const sz = xaInstSize(ins, va);
        const nacc = xaStreamFnEncInst(ins, va, gtbl, ltbl, acc);
        return xaStreamFnPass2Loop(rest, al_wrap((va + sz)), gtbl, ltbl, brflags, nacc);
      }
    }
  }
}

/** Fallback pass-2 loop for rare unaligned `vbase` values where `align8`/`align16` padding depends on `pos` rather than `vbase + pos`. */
function xaStreamFnPass2Unaligned(insts, pos, vbase, gtbl, ltbl, brflags, acc) {
  if ((insts === null)) {
    return acc;
  } else {
    const ins = head(insts);
    const rest = tail(insts);
    const op = head(ins);
    const va = al_wrap((vbase + pos));
    switch (op) {
      case 5n:
      {
        const t1 = tail(ins);
        const cc = head(t1);
        const lbl = head(tail(t1));
        const issh = (pairp(brflags) ? head(brflags) : null);
        const nbr = (pairp(brflags) ? tail(brflags) : null);
        if (al_truthy(issh)) {
          return xaStreamFnPass2Unaligned(rest, al_wrap((pos + 2n)), vbase, gtbl, ltbl, nbr, xaEncJccsRaw(cc, lbl, va, (numberp(lbl) ? ltbl : gtbl), acc));
        } else {
          return xaStreamFnPass2Unaligned(rest, al_wrap((pos + 6n)), vbase, gtbl, ltbl, nbr, xaStreamEncJcc(cc, lbl, va, (numberp(lbl) ? ltbl : gtbl), acc));
        }
      }
      case 7n:
      {
        const lbl = head(tail(ins));
        const issh = (pairp(brflags) ? head(brflags) : null);
        const nbr = (pairp(brflags) ? tail(brflags) : null);
        if (al_truthy(issh)) {
          return xaStreamFnPass2Unaligned(rest, al_wrap((pos + 2n)), vbase, gtbl, ltbl, nbr, xaEncJmpsRawTo(lbl, va, (numberp(lbl) ? ltbl : gtbl), acc));
        } else {
          return xaStreamFnPass2Unaligned(rest, al_wrap((pos + 5n)), vbase, gtbl, ltbl, nbr, xaStreamEncRel5(233n, lbl, va, (numberp(lbl) ? ltbl : gtbl), acc));
        }
      }
      default:
      {
        const sz = xaInstSize(ins, pos);
        const nacc = xaStreamFnEncInst(ins, va, gtbl, ltbl, acc);
        return xaStreamFnPass2Unaligned(rest, al_wrap((pos + sz)), vbase, gtbl, ltbl, brflags, nacc);
      }
    }
  }
}

/** Dispatch pass-2 encoding for one function to the 6-register aligned fast path or the unaligned fallback. */
function xaStreamFnPass2(insts, pos, vbase, gtbl, ltbl, brflags, acc) {
  if (((vbase & 15n) === 0n)) {
    return xaStreamFnPass2Loop(insts, al_wrap((vbase + pos)), gtbl, ltbl, brflags, acc);
  } else {
    return xaStreamFnPass2Unaligned(insts, pos, vbase, gtbl, ltbl, brflags, acc);
  }
}

/**
 * Per-function streaming assembler: runs pass-1 sizing (normalizing symbolic IR on demand), applies fast-path
 * or relaxed label layout, and encodes pass-2 bytes.
 */
function xaStreamAddFnIrNorm(ninsts, pos, vbase, gtbl, acc) {
  const p1 = xaStreamPass1AlignFn(ninsts, pos, 0n, null, 0n);
  if ((p1 === null)) {
    return xaStreamAddFnIrNorm(xaNormInstsLoop(ninsts, null), pos, vbase, gtbl, acc);
  } else {
    const endpos = nth(0n, p1);
    const tailrun = nth(1n, p1);
    const evts = nth(2n, p1);
    const nlbls = nth(3n, p1);
    const hasbr = nth(4n, p1);
    if ((nlbls === 0n)) {
      return [endpos, gtbl, xaStreamFnPass2(ninsts, pos, vbase, gtbl, null, null, acc)];
    } else if ((hasbr === null)) {
      const fevts = reverse(evts);
      const usemap = al_bool((nlbls > 8n));
      const tp = xaApplyEvtsNobr(fevts, vbase, usemap, gtbl, (al_truthy(usemap) ? new Map() : null));
      const gtbl1 = head(tp);
      const ltbl1 = tail(tp);
      const nacc = xaStreamFnPass2(ninsts, pos, vbase, gtbl1, ltbl1, null, acc);
      return [endpos, gtbl1, nacc];
    } else {
      const fevts = reverse(evts);
      const usemap = al_bool((nlbls > 8n));
      const tbla = (al_truthy(usemap) ? xaBuildTblaMap(fevts, new Map()) : xaBuildTblaAlist(fevts, null));
      const rel = xaRelaxFnEvents(fevts, pos, vbase, tbla, usemap, gtbl, (al_truthy(usemap) ? new Map() : null), null);
      const newpos = al_wrap((head(rel) + tailrun));
      const gtbl1 = nth(1n, rel);
      const ltbl1 = nth(2n, rel);
      const brflags = nth(3n, rel);
      const nacc = xaStreamFnPass2(ninsts, pos, vbase, gtbl1, ltbl1, brflags, acc);
      return [newpos, gtbl1, nacc];
    }
  }
}

/** Relax and stream-encode one function's IR without polluting the global label table with numeric local labels. */
function xaStreamAddFnIr(insts, vbase, sst) {
  return xaStreamAddFnIrNorm(insts, head(sst), vbase, nth(1n, sst), nth(2n, sst));
}

/**
 * Resolves reversed XAO chunk relocations against the final label table into an `i64-vec` of
 * `(fwd-idx, packed-rel32)` patches, failing on unknown labels or `i32` overflow.
 */
function xaStreamResolveRelsRev(rrels, last, cvbase, tbl, acc) {
  if ((rrels === null)) {
    return [...acc];
  } else {
    const rent = head(rrels);
    const fwdIdx = al_wrap((last - head(rent)));
    const el = tail(rent);
    const lbl = head(el);
    const dst = tbl.get(lbl);
    if ((dst === null)) {
      throw new Error(("Unknown x86 label: " + xaGasLbl(lbl)));
    } else {
      const nxt = al_wrap((cvbase + tail(el)));
      const rel = al_wrap((dst - nxt));
      if (((rel >= -2147483648n) && (rel <= 2147483647n))) {
        const pk = (288230376151711744n | (rel & 4294967295n));
        return xaStreamResolveRelsRev(tail(rrels), last, cvbase, tbl, cons(fwdIdx, cons(pk, acc)));
      } else {
        throw new Error(("32-bit immediate/disp/rel out of range: " + xaGasLbl(lbl)));
      }
    }
  }
}

/** Resolve deferred relocations for a pre-assembled XAO cache chunk into an i64-vec of (idx, packed-rel32) patches. */
function xaStreamResolveRels(rels, last, cvbase, tbl, acc) {
  if ((rels === null)) {
    return [...null];
  } else if ((tbl === null)) {
    throw new Error(("Unknown x86 label: " + xaGasLbl(head(tail(head(rels))))));
  } else {
    return xaStreamResolveRelsRev(reverse(rels), last, cvbase, tbl, null);
  }
}

/** Produce a patched (pvec rvec) pair for an XAO cached code chunk against the final global label map. */
function xaStreamResolveChunk(el, tbl) {
  const pvec = al_at(el, 0n);
  const plen = al_at(el, 1n);
  const rels = al_at(el, 2n);
  const cvbase = al_at(el, 3n);
  const rvec = xaStreamResolveRels(rels, al_wrap((plen - 1n)), cvbase, tbl, null);
  return [pvec, rvec];
}

/** Resolve one deferred streaming (label . next-vaddr) pair into a packed 4-byte rel32 chunk. */
function xaStreamResolveRef(el, rem, tbl, out) {
  const lbl = head(el);
  const dst = xaLookupLabel(lbl, tbl);
  const nxt = tail(el);
  const rel = xaChkI32Lbl(al_wrap((dst - nxt)), lbl);
  const pk = xaPkU32(rel);
  return xaStreamResolveLoop(rem, tbl, cons(pk, out));
}

/**
 * Worker resolving one `(el . tbl)` chunk-relocation task in parallel. It returns only the patch `i64-vec`: the code
 * `pvec` stays in the parent heap (the parent pairs them), so the worker result transfer never copies chunk code.
 */
function xaStreamResolveChunkTask(task) {
  const el = head(task);
  return xaStreamResolveRels(al_at(el, 2n), al_wrap((al_at(el, 1n) - 1n)), al_at(el, 3n), tail(task), null);
}

/** Collect all deferred XAO/parallel chunk vectors from `revacc` into a reverse task list for parallel resolution. */
function xaStreamCollectVecTasks(revacc, tbl, cnt, acc) {
  if ((revacc === null)) {
    return cons(cnt, acc);
  } else {
    const el = head(revacc);
    if (vecp(el)) {
      return xaStreamCollectVecTasks(tail(revacc), tbl, al_wrap((cnt + 1n)), cons(cons(el, tbl), acc));
    } else {
      return xaStreamCollectVecTasks(tail(revacc), tbl, cnt, acc);
    }
  }
}

/** Convert a list of tasks into a vector for `pmap-vec`. */
function xaStreamTasksToVec(xs) {
  if ((xs === null)) {
    return [];
  } else {
    return vec(...xs);
  }
}

/**
 * Reverse the streaming chunk accumulator while pairing each chunk's code with its pre-resolved patch vector and
 * patching scalar rel32 refs.
 */
function xaStreamResolveParLoop(revacc, tbl, resVec, vidx, out) {
  if ((revacc === null)) {
    return out;
  } else {
    const el = head(revacc);
    if (pairp(el)) {
      const lbl = head(el);
      const dst = xaLookupLabel(lbl, tbl);
      const nxt = tail(el);
      const rel = xaChkI32Lbl(al_wrap((dst - nxt)), lbl);
      const pk = xaPkU32(rel);
      return xaStreamResolveParLoop(tail(revacc), tbl, resVec, vidx, cons(pk, out));
    } else if (vecp(el)) {
      return xaStreamResolveParLoop(tail(revacc), tbl, resVec, al_wrap((vidx + 1n)), cons([al_at(el, 0n), al_at(resVec, vidx)], out));
    } else {
      return xaStreamResolveParLoop(tail(revacc), tbl, resVec, vidx, cons(el, out));
    }
  }
}

/** Resolve code chunks into the existing forward data tail, parallelizing when at least four vectors exist. */
function xaStreamResolveAll(revacc, tbl, out) {
  const vc = xaStreamCollectVecTasks(revacc, tbl, 0n, null);
  const cnt = head(vc);
  if ((cnt >= 4n)) {
    const tasks = xaStreamTasksToVec(reverse(tail(vc)));
    const resVec = pmapVec(xaStreamResolveChunkTask, tasks);
    return xaStreamResolveParLoop(revacc, tbl, resVec, 0n, out);
  } else {
    return xaStreamResolveLoop(revacc, tbl, out);
  }
}

/** Reverse the streaming chunk accumulator while patching every deferred relocation and XAO chunk vector. */
function xaStreamResolveLoop(revacc, tbl, out) {
  if ((revacc === null)) {
    return out;
  } else {
    const el = head(revacc);
    if (pairp(el)) {
      return xaStreamResolveRef(el, tail(revacc), tbl, out);
    } else if (vecp(el)) {
      return xaStreamResolveLoop(tail(revacc), tbl, cons(xaStreamResolveChunk(el, tbl), out));
    } else {
      return xaStreamResolveLoop(tail(revacc), tbl, cons(el, out));
    }
  }
}

/**
 * Only standalone runtime buffers may move. Other zero runs can be string padding, parts of
 * initialized records, or members of a range traversed through start/end labels.
 */
// local
function xaRtBssBufferP(lbl) {
  return (
    al_equal(lbl, "rt_actor_buckets") ||
    (
      al_equal(lbl, "rt_pool_l0_inline_job") ||
      (
        al_equal(lbl, "rt_pool_l1_inline_job") ||
        (
          al_equal(lbl, "rt_peer_buckets") ||
          (
            al_equal(lbl, "rt_conn_pend") ||
            (
              al_equal(lbl, "rt_hs_slots") ||
              (
                al_equal(lbl, "rt_unix_fd_tab") ||
                (
                  al_equal(lbl, "rt_shm_tab") ||
                  (
                    al_equal(lbl, "rt_proc_tab") ||
                    (al_equal(lbl, "rt_pal_futex_table") || al_equal(lbl, "rt_lib_init_errbuf"))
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

/** Recognize an optional alignment before the next object in either target's data IR. */
// local
function xaRtBssNextLabelP(forms, labelOp) {
  const op = caar(forms);
  return (
    al_bool((forms === null)) ||
    (
      al_eq(op, labelOp) ||
      (
        (al_eq(op, 50n) || (al_eq(op, 51n) || (al_eq(op, sym("align8")) || al_eq(op, sym("align16"))))) &&
        al_eq(head(head(tail(forms))), labelOp)
      )
    )
  );
}

/**
 * Collect NOBITS offsets without encoding zero bytes. Only remove whole aligned-size runs,
 * so every remaining directive sees the same offset modulo the strongest data alignment (16).
 */
// local
function xaRtBssSplitLoop(forms, labelOp, zeroOp, acc, size, labels) {
  if ((forms === null)) {
    return cons(reverse(acc), cons(size, reverse(labels)));
  } else {
    const f = head(forms);
    const rem = tail(forms);
    const z = head(rem);
    const n = ((al_eq(head(f), labelOp) && al_eq(head(z), zeroOp)) ? nth(1n, z) : 0n);
    if (((n > 0n) &&
      ((n & 15n) === 0n) &&
      al_truthy(xaRtBssBufferP(nth(1n, f))) &&
      (!(al_eq(caar(acc), labelOp))) &&
      al_truthy(xaRtBssNextLabelP(tail(rem), labelOp)))) {
      return xaRtBssSplitLoop(tail(rem), labelOp, zeroOp, acc, al_wrap((size + n)), cons(cons(nth(1n, f), size), labels));
    } else {
      return xaRtBssSplitLoop(rem, labelOp, zeroOp, cons(f, acc), size, labels);
    }
  }
}

/** Partition the runtime data IR before layout, returning (file-forms bss-size . bss-label-offsets). */
function xaRtBssSplit(forms, labelOp, zeroOp) {
  return xaRtBssSplitLoop(forms, labelOp, zeroOp, null, 0n, null);
}

/** Bind the relocated zero-buffer labels in a static address table or an object offset map. */
function xaRtBssBindLabels(labels, base, tbl) {
  if ((labels === null)) {
    return tbl;
  } else {
    const lblOff = head(labels);
    return xaRtBssBindLabels(tail(labels), base, xaLblPut(head(lblOff), al_wrap((base + tail(lblOff))), tbl));
  }
}

/**
 * Finalize a streaming assembler session with .data/.bss layout, ELF64 headers, and relocation patching; a non-nil
 * `note-desc` adds the AIR JIT capability PT_NOTE (the stream must then start at `xa-elf-air-jit-code-off`).
 */
function xaStreamFinishElfOpts(sst, rtdata, udata, bsssize, noteDesc) {
  const vbase = 4194304n;
  const codeend = head(sst);
  const tbl1 = nth(1n, sst);
  const codeacc = nth(2n, sst);
  const dataoff = xaPageAlign(codeend);
  const datavaddr = (vbase + dataoff);
  const rtSplit = xaRtBssSplit(rtdata, 0n, 49n);
  const prd = xaPass1Data(head(rtSplit), 0n, datavaddr, tbl1);
  const rtnorm = head(prd);
  const rtdsz = head(tail(prd));
  const pud = xaPass1Data(udata, rtdsz, datavaddr, tail(tail(prd)));
  const unorm = head(pud);
  const datasz = head(tail(pud));
  const tbl2 = tail(tail(pud));
  const bssbase = al_wrap((datasz + xaAlign8Pad(datasz)));
  const bssend = al_wrap((bssbase + bsssize));
  const rtBssSize = head(tail(rtSplit));
  const rtBssBase = ((rtBssSize === 0n) ? bssend : al_wrap((bssend + xaAlign16Pad(bssend))));
  const tbl3 = xaRtBssBindLabels(tail(tail(rtSplit)), al_wrap((datavaddr + rtBssBase)), xaLblPut("xa_bss_base", al_wrap((datavaddr + bssbase)), tbl2));
  const entry = xaLookupLabel("_start", tbl3);
  const dmemsz = al_wrap((rtBssBase + rtBssSize));
  const padlen = (dataoff - codeend);
  const r5a = xaPass2RawLoop(rtnorm, 0n, datavaddr, tbl3, null);
  const r5 = xaPass2RawLoop(unorm, rtdsz, datavaddr, tbl3, r5a);
  const datachunks = reverse(r5);
  const bodychunks = xaStreamResolveAll(codeacc, tbl3, xaPushZerosRaw(padlen, datachunks));
  const noteP = al_bool((!(noteDesc === null)));
  const h0 = xaPushElfEhdrPhnumRaw(entry, (al_truthy(noteP) ? 3n : 2n), null);
  const h1 = xaPushElfPhdrRaw(5n, 0n, vbase, codeend, codeend, h0);
  const h2 = xaPushElfPhdrRaw(6n, dataoff, datavaddr, datasz, dmemsz, h1);
  const h3 = (al_truthy(noteP) ? xaPushAirJitNoteRaw(vbase, noteDesc, h2) : h2);
  const chunks = xaRevPrepend(h3, bodychunks);
  const totbytes = (dataoff + datasz);
  return cons(totbytes, chunks);
}

/** Finalize a streaming W^X JIT session with page-aligned user data, relocation patching, and export addresses. */
function xaStreamFinishJit(sst, udata, jitvbase) {
  const codeend = head(sst);
  const tbl1 = nth(1n, sst);
  const codeacc = nth(2n, sst);
  const dnorm = xaNormInsts(udata);
  const dataoff = xaPageAlign(codeend);
  const datavaddr = (jitvbase + dataoff);
  const p1d = xaPass1Loop(dnorm, 0n, datavaddr, tbl1);
  const datasz = head(p1d);
  const tbl2 = tail(p1d);
  const initaddr = xaLookupLabel("xa_init_program", tbl2);
  const expaddr = xaLookupLabel("xa_exports_table", tbl2);
  const gsaddr = xaLookupLabel("xa_user_globals_start", tbl2);
  const geaddr = xaLookupLabel("xa_user_globals_end", tbl2);
  const padlen = (dataoff - codeend);
  const r2 = xaPushZerosRaw(padlen, codeacc);
  const r3 = xaPass2RawLoop(dnorm, 0n, datavaddr, tbl2, r2);
  const chunks = xaStreamResolveLoop(r3, tbl2, null);
  const totbytes = (dataoff + datasz);
  return [totbytes, dataoff, initaddr, expaddr, gsaddr, geaddr, chunks];
}

/** Decode cnt packed little-endian bytes from a fixnum chunk into lowercase hex text. */
/** @param {bigint} val @param {bigint} cnt @param {XaIrStrList} acc @returns {string} */
function xaPkHexLoop(val, cnt, acc) {
  if ((cnt <= 0n)) {
    return xaJoinRev(acc);
  } else {
    const b = (val & 255n);
    const nxt = (val >> 8n);
    return xaPkHexLoop(nxt, al_wrap((cnt - 1n)), cons(xaHexByte(b), acc));
  }
}

/** Hex-render an XAO i64-vec chunk while splicing patched relocation words from rvec in index order. */
/** @param {bigint[]} pvec @param {bigint} plen @param {bigint[]} rvec @param {bigint} rlen @param {bigint} pi @param {bigint} ri @param {XaIrStrList} acc @returns {string} */
function xaPvecChunkHexLoop(pvec, plen, rvec, rlen, pi, ri, acc) {
  if ((pi >= plen)) {
    return xaJoinRev(acc);
  } else {
    const hasRel = (al_bool((ri < rlen)) && al_bool((pi === al_vec_ref(rvec, ri))));
    const v = (al_truthy(hasRel) ? al_vec_ref(rvec, al_wrap((ri + 1n))) : al_vec_ref(pvec, pi));
    const nri = (al_truthy(hasRel) ? al_wrap((ri + 2n)) : ri);
    const h = ((v < 0n) ? xaHexZerosLoop((0n - v), null) : xaPkHexLoop(v, (v >> 56n), null));
    return xaPvecChunkHexLoop(pvec, plen, rvec, rlen, al_wrap((pi + 1n)), nri, cons(h, acc));
  }
}

/** Convert any emitted chunk form (string, XAO patch vector, negative zero-run, or packed fixnum) to hex. */
/** @returns {string} */
function xaChunkToHex(ch) {
  if (stringp(ch)) {
    return xaHexAscii(ch);
  } else if (vecp(ch)) {
    const pvec = al_at(ch, 0n);
    const rvec = al_at(ch, 1n);
    return xaPvecChunkHexLoop(pvec, al_len(pvec), rvec, al_len(rvec), 0n, 0n, null);
  } else if ((ch < 0n)) {
    return xaHexZerosLoop((0n - ch), null);
  } else {
    const cnt = (ch >> 56n);
    return xaPkHexLoop(ch, cnt, null);
  }
}

/** Tail-recursively convert an entire packed ELF chunk list into one hex string. */
/** @param {readonly unknown[]} xs @param {XaIrStrList} acc @returns {string} */
function xaChunksToHexLoop(xs, acc) {
  if ((xs === null)) {
    return xaJoinRev(acc);
  } else {
    return xaChunksToHexLoop(tail(xs), cons(xaChunkToHex(head(xs)), acc));
  }
}

/** Unpack cnt little-endian bytes from a packed fixnum chunk onto reversed byte list acc. */
function xaObjUnpackPk(val, cnt, acc) {
  if ((cnt <= 0n)) {
    return acc;
  } else {
    return xaObjUnpackPk((val >> 8n), al_wrap((cnt - 1n)), cons((val & 255n), acc));
  }
}

/** Push n zero bytes onto reversed byte list acc. */
function xaObjUnpackZeros(n, acc) {
  if ((n <= 0n)) {
    return acc;
  } else {
    return xaObjUnpackZeros(al_wrap((n - 1n)), cons(0n, acc));
  }
}

/** Push raw bytes of string s[i..lim) onto reversed byte list acc. */
function xaObjUnpackStr(s, i, lim, acc) {
  if ((i >= lim)) {
    return acc;
  } else {
    return xaObjUnpackStr(s, al_wrap((i + 1n)), lim, cons(al_at(s, i), acc));
  }
}

/** Convert a forward-ordered list of packed IR byte chunks into a forward byte list (0..255). */
function xaObjUnpackChunksLoop(xs, acc) {
  if ((xs === null)) {
    return reverse(acc);
  } else {
    const ch = head(xs);
    return xaObjUnpackChunksLoop(tail(xs), (stringp(ch) ? xaObjUnpackStr(ch, 0n, al_len(ch), acc) : ((ch < 0n) ? xaObjUnpackZeros((0n - ch), acc) : xaObjUnpackPk(ch, (ch >> 56n), acc))));
  }
}

/** Grow zero padding geometrically so a large .zero form never allocates one cell per byte. */
// local
function xaObjZeroStrLoop(n, zeros) {
  const sz = al_len(zeros);
  const left = al_wrap((n - sz));
  if ((left === 0n)) {
    return zeros;
  } else if ((left < 0n)) {
    return al_sub(zeros, 0n, n);
  } else if ((left < sz)) {
    return (zeros + al_sub(zeros, 0n, left));
  } else {
    return xaObjZeroStrLoop(n, (zeros + zeros));
  }
}

/** Decode one raw-encoder chunk without exploding its packed bytes into individual cells. */
// local
function xaObjChunkStr(ch) {
  if (stringp(ch)) {
    return ch;
  } else if ((ch < 0n)) {
    return xaObjZeroStrLoop(al_wrap((0n - ch)), bytesU64(0n));
  } else {
    const n = (ch >> 56n);
    switch (n) {
      case 1n:
      {
        return bytesByte((ch & 255n));
      }
      case 4n:
      {
        return bytesU32((ch & 4294967295n));
      }
      default:
      {
        return al_sub(bytesU64(ch), 0n, n);
      }
    }
  }
}

/** Read newest chunks first: prepending reverses each block and orders the finished blocks without another list copy. */
// local
function xaObjChunksStrLoop(xs, blk, nblk, done) {
  if ((xs === null)) {
    return bytesConcat(((blk === null) ? done : cons(bytesConcat(blk), done)));
  } else if ((nblk >= 1024n)) {
    return xaObjChunksStrLoop(xs, null, 0n, cons(bytesConcat(blk), done));
  } else {
    return xaObjChunksStrLoop(tail(xs), cons(xaObjChunkStr(head(xs)), blk), al_wrap((nblk + 1n)), done);
  }
}

/** Make a flat binary section from the encoders' reversed packed chunks using Stage-0 byte primitives. */
function xaObjChunksStr(xs) {
  return xaObjChunksStrLoop(xs, null, 0n, null);
}

/** Return true when label string starts with '.' (compiler-internal basic-block label). */
function xaObjDotLblP(s) {
  return (stringp(s) && (al_bool((al_len(s) > 0n)) && al_bool((al_at(s, 0n) === 46n))));
}

/**
 * Pass 1 for relocatable .text/.data: compute section size, label map (name -> off), and ordered (name . off) list;
 * a label defined twice is a hard error (it would silently alias two symbols, e.g. an export and a trampoline).
 */
function xaObjX64Pass1(insts, pos, lmap, revOrd) {
  if ((insts === null)) {
    return [pos, lmap, reverse(revOrd)];
  } else {
    const ins = head(insts);
    const op = head(ins);
    if ((op === 0n)) {
      const lbl = nth(1n, ins);
      if (lmap.has(lbl)) {
        throw new Error(("xa-emit-x64-obj-bundle: duplicate label definition: " + al_str(lbl)));
      } else {
        return xaObjX64Pass1(tail(insts), pos, mapPut(lmap, lbl, pos), cons(cons(lbl, pos), revOrd));
      }
    } else {
      return xaObjX64Pass1(tail(insts), al_wrap((pos + xaInstSize(ins, pos))), lmap, revOrd);
    }
  }
}

/** Find the next non-dot label offset in ordered (name . off) pairs, or sec-end if none. */
function xaObjX64NextNondotOff(ord, secEnd) {
  if ((ord === null)) {
    return secEnd;
  } else if (((!stringp(head(head(ord)))) || al_truthy(xaObjDotLblP(head(head(ord)))))) {
    return xaObjX64NextNondotOff(tail(ord), secEnd);
  } else {
    return tail(head(ord));
  }
}

/** Convert ordered (name . off) pairs into local symbol definitions with accurate function/object st_size. */
function xaObjX64MkSecSyms(ord, sec, secEnd, kind, acc) {
  if ((ord === null)) {
    return reverse(acc);
  } else {
    const cur = head(ord);
    const nm = head(cur);
    const off = tail(cur);
    if ((!stringp(nm))) {
      return xaObjX64MkSecSyms(tail(ord), sec, secEnd, kind, acc);
    } else {
      const sz = (al_truthy(xaObjDotLblP(nm)) ? 0n : (al_eq(kind, sym("func")) ? al_wrap((xaObjX64NextNondotOff(tail(ord), secEnd) - off)) : (pairp(tail(ord)) ? al_wrap((tail(head(tail(ord))) - off)) : al_wrap((secEnd - off)))));
      return xaObjX64MkSecSyms(tail(ord), sec, secEnd, kind, cons([nm, sec, off, ((sz < 0n) ? 0n : sz), kind], acc));
    }
  }
}

/** Look up which section symbol (text, data, bss, or ext) owns lbl, failing closed if undefined. */
function xaObjX64ClassifyLbl(lbl, textM, dataM, bssM, extM) {
  if (textM.has(lbl)) {
    return sym("text");
  } else if (dataM.has(lbl)) {
    return sym("data");
  } else if (bssM.has(lbl)) {
    return sym("bss");
  } else if (extM.has(lbl)) {
    return sym("ext");
  } else {
    throw new Error(("xa-emit-x64-obj-bundle: undefined symbol reference: " + lbl));
  }
}

/**
 * Pass 2 for relocatable .text: resolve intra-.text branches and RIP refs to gensym labels directly, record cross-section
 * RIP and external PLT32 relocs.
 */
function xaObjX64Pass2Code(insts, pos, textM, dataM, bssM, extM, bytesAcc, relsAcc) {
  if ((insts === null)) {
    return cons(bytesAcc, reverse(relsAcc));
  } else {
    const ins = head(insts);
    const op = head(ins);
    const sz = xaInstSize(ins, pos);
    switch (op) {
      case 0n:
      {
        return xaObjX64Pass2Code(tail(insts), pos, textM, dataM, bssM, extM, bytesAcc, relsAcc);
      }
      case 7n:
      case 9n:
      {
        const lbl = nth(1n, ins);
        if (textM.has(lbl)) {
          return xaObjX64Pass2Code(tail(insts), al_wrap((pos + sz)), textM, dataM, bssM, extM, xaEncRel5Dst(((op === 9n) ? 232n : 233n), lbl, textM.get(lbl), pos, bytesAcc), relsAcc);
        } else if (extM.has(lbl)) {
          return xaObjX64Pass2Code(tail(insts), al_wrap((pos + sz)), textM, dataM, bssM, extM, cons(xaPk1U32(((op === 9n) ? 232n : 233n), 0n), bytesAcc), cons([al_wrap((pos + 1n)), sym("x64-plt32"), sym("ext"), lbl, 0n, al_wrap((pos + 5n))], relsAcc));
        } else {
          throw new Error(("xa-emit-x64-obj-bundle: undefined call/jmp target: " + lbl));
        }
      }
      case 5n:
      case 6n:
      case 8n:
      {
        const lbl = ((op === 8n) ? nth(1n, ins) : nth(2n, ins));
        const dst = textM.get(lbl);
        if ((dst === null)) {
          throw new Error(("xa-emit-x64-obj-bundle: undefined intra-text branch target: " + lbl));
        } else {
          const nb = (() => {
            switch (op) {
              case 5n:
              {
                return xaEncJccDst(nth(1n, ins), lbl, dst, pos, bytesAcc);
              }
              case 6n:
              {
                return xaEncJccsRaw(nth(1n, ins), lbl, pos, textM, bytesAcc);
              }
              default:
              {
                return xaEncJmpsRawTo(lbl, pos, textM, bytesAcc);
              }
            }
          })();
          return xaObjX64Pass2Code(tail(insts), al_wrap((pos + sz)), textM, dataM, bssM, extM, nb, relsAcc);
        }
      }
      case 15n:
      case 16n:
      case 17n:
      {
        const lbl = ((op === 17n) ? nth(1n, ins) : nth(2n, ins));
        const r = ((op === 17n) ? nth(2n, ins) : nth(1n, ins));
        const opc = (() => {
          switch (op) {
            case 15n:
            {
              return 141n;
            }
            case 16n:
            {
              return 139n;
            }
            default:
            {
              return 137n;
            }
          }
        })();
        const skind = xaObjX64ClassifyLbl(lbl, textM, dataM, bssM, extM);
        const localP = (al_eq(skind, sym("text")) && al_bool((!stringp(lbl))));
        const disp = (al_truthy(localP) ? al_wrap((textM.get(lbl) - al_wrap((pos + 7n)))) : 0n);
        const nb = cons(xaPk3U32(xaRexW1(xaRegHi(r), 0n), opc, xaModrm(0n, xaRegLo(r), 5n), disp), bytesAcc);
        const nr = (
          al_truthy(localP)
            ? relsAcc
            : cons([al_wrap((pos + 3n)), sym("x64-pc32"), skind, lbl, 0n, al_wrap((pos + 7n))], relsAcc)
        );
        return xaObjX64Pass2Code(tail(insts), al_wrap((pos + sz)), textM, dataM, bssM, extM, nb, nr);
      }
      case 47n:
      {
        throw new Error(("xa-emit-x64-obj-bundle: quad-label (op 47) is not permitted in .text: " + al_str(nth(1n, ins))));
      }
      default:
      {
        return xaObjX64Pass2Code(tail(insts), al_wrap((pos + sz)), textM, dataM, bssM, extM, xaEncInstRaw(ins, pos, textM, bytesAcc), relsAcc);
      }
    }
  }
}

/** Pass 2 for relocatable .data: emit raw data bytes and record 64-bit relocations for quad-label entries. */
function xaObjX64Pass2Data(insts, pos, textM, dataM, bssM, extM, bytesAcc, relsAcc) {
  if ((insts === null)) {
    return cons(bytesAcc, reverse(relsAcc));
  } else {
    const ins = head(insts);
    const op = head(ins);
    const sz = xaInstSize(ins, pos);
    switch (op) {
      case 0n:
      {
        return xaObjX64Pass2Data(tail(insts), pos, textM, dataM, bssM, extM, bytesAcc, relsAcc);
      }
      case 46n:
      {
        return xaObjX64Pass2Data(tail(insts), al_wrap((pos + 8n)), textM, dataM, bssM, extM, xaPushDataU64Raw(nth(1n, ins), bytesAcc), relsAcc);
      }
      case 47n:
      {
        const lbl = nth(1n, ins);
        const skind = xaObjX64ClassifyLbl(lbl, textM, dataM, bssM, extM);
        return xaObjX64Pass2Data(tail(insts), al_wrap((pos + 8n)), textM, dataM, bssM, extM, xaPushZerosRaw(8n, bytesAcc), cons([pos, skind, lbl, 0n], relsAcc));
      }
      case 48n:
      {
        const s = nth(1n, ins);
        return xaObjX64Pass2Data(tail(insts), al_wrap((pos + al_len(s))), textM, dataM, bssM, extM, xaPushAsciiRaw(s, bytesAcc), relsAcc);
      }
      case 49n:
      {
        const n = nth(1n, ins);
        return xaObjX64Pass2Data(tail(insts), al_wrap((pos + n)), textM, dataM, bssM, extM, xaPushZerosRaw(n, bytesAcc), relsAcc);
      }
      case 50n:
      {
        const pad = xaAlign8Pad(pos);
        return xaObjX64Pass2Data(tail(insts), al_wrap((pos + pad)), textM, dataM, bssM, extM, xaPushZerosRaw(pad, bytesAcc), relsAcc);
      }
      case 51n:
      {
        const pad = xaAlign16Pad(pos);
        return xaObjX64Pass2Data(tail(insts), al_wrap((pos + pad)), textM, dataM, bssM, extM, xaPushZerosRaw(pad, bytesAcc), relsAcc);
      }
      default:
      {
        throw new Error(("xa-emit-x64-obj-bundle: unsupported .data opcode: " + al_str(op)));
      }
    }
  }
}

/** Build a lookup map from a list of string keys to t. */
function xaObjX64StrSet(xs, m) {
  if ((xs === null)) {
    return m;
  } else {
    return xaObjX64StrSet(tail(xs), mapPut(m, head(xs), true));
  }
}

/** Build a lookup map from an alist of (name . off) pairs and produce corresponding .bss local symbol records. */
function xaObjX64IndexBss(pairs, m, syms) {
  if ((pairs === null)) {
    return cons(m, reverse(syms));
  } else {
    const p = head(pairs);
    const nm = head(p);
    const off = tail(p);
    return xaObjX64IndexBss(tail(pairs), mapPut(m, nm, off), cons([nm, sym("bss"), off, 0n, sym("obj")], syms));
  }
}

/** Build a name -> sym-record lookup map from local symbol definitions. */
function xaObjX64SymMap(syms, m) {
  if ((syms === null)) {
    return m;
  } else {
    return xaObjX64SymMap(tail(syms), mapPut(m, nth(0n, head(syms)), head(syms)));
  }
}

/** Resolve global-defs entries (either symbol name strings or prebuilt 5-tuple records) against local-defs. */
function xaObjX64ResolveGlobals(gdefs, symM, acc) {
  if ((gdefs === null)) {
    return reverse(acc);
  } else {
    const g = head(gdefs);
    if (pairp(g)) {
      return xaObjX64ResolveGlobals(tail(gdefs), symM, cons(g, acc));
    } else {
      const hit = symM.get(g);
      if ((hit === null)) {
        throw new Error(("xa-emit-x64-obj-bundle: exported global symbol not defined: " + al_str(g)));
      } else {
        return xaObjX64ResolveGlobals(tail(gdefs), symM, cons(hit, acc));
      }
    }
  }
}

/** Look up an optional key in opts alist, returning default when absent. */
function xaObjX64OptGet(opts, key, defval) {
  if ((opts === null)) {
    return defval;
  } else if ((pairp(head(opts)) && al_equal(head(head(opts)), key))) {
    return tail(head(opts));
  } else {
    return xaObjX64OptGet(tail(opts), key, defval);
  }
}

/** Attach optional human-readable display names (6th tuple element) to local symbol definitions for .symtab profiling. */
function xaObjX64ApplySymNames(syms, nameM, acc) {
  if ((syms === null)) {
    return reverse(acc);
  } else {
    const s = head(syms);
    const hit = ((nameM === null) ? null : nameM.get(nth(0n, s)));
    return xaObjX64ApplySymNames(tail(syms), nameM, cons((stringp(hit) ? [nth(0n, s), nth(1n, s), nth(2n, s), nth(3n, s), nth(4n, s), hit] : s), acc));
  }
}

/** Keep raw list output for direct assembler callers without a target request; the CLI uses flat payloads. */
// local
function xaObjX64SectionPayload(chunks, flatP) {
  if (al_truthy(flatP)) {
    return xaObjChunksStr(chunks);
  } else {
    return xaObjUnpackChunksLoop(reverse(chunks), null);
  }
}

/** Assemble x86-64 code/data IR, selecting the payload representation after encoding the packed chunks. */
// local
function xaEmitX64ObjBundleFormat(codeInsts, dataInsts, bssSize, globalDefs, extSyms, opts, flatP) {
  const ncode = xaNormInsts(codeInsts);
  const ndata = xaNormInsts(dataInsts);
  const cp1 = xaObjX64Pass1(ncode, 0n, new Map(), null);
  const textSz = nth(0n, cp1);
  const textM = nth(1n, cp1);
  const textOrd = nth(2n, cp1);
  const dp1 = xaObjX64Pass1(ndata, 0n, new Map(), null);
  const dataSz = nth(0n, dp1);
  const dataM = nth(1n, dp1);
  const dataOrd = nth(2n, dp1);
  const bssPairs0 = xaObjX64OptGet(opts, sym("bss-labels"), null);
  const bssPairs = (
    (assoc("xa_bss_base", bssPairs0) === null)
      ? cons(cons("xa_bss_base", 0n), bssPairs0)
      : bssPairs0
  );
  const bssR = xaObjX64IndexBss(bssPairs, new Map(), null);
  const rtBssLabels = xaObjX64OptGet(opts, sym("rt-bss-labels"), null);
  const bssM = xaRtBssBindLabels(rtBssLabels, 0n, head(bssR));
  const bssSyms = xaAppendFast(tail(bssR), xaObjX64MkSecSyms(rtBssLabels, sym("bss"), bssSize, sym("obj"), null));
  const extM = xaObjX64StrSet(extSyms, new Map());
  const symNames = xaObjX64OptGet(opts, sym("sym-names"), null);
  const textSyms0 = xaObjX64MkSecSyms(textOrd, sym("text"), textSz, sym("func"), null);
  const textSyms = ((symNames === null) ? textSyms0 : xaObjX64ApplySymNames(textSyms0, symNames, null));
  const dataSyms = xaObjX64MkSecSyms(dataOrd, sym("data"), dataSz, sym("obj"), null);
  const localDefs = append(textSyms, append(dataSyms, bssSyms));
  const symM = xaObjX64SymMap(localDefs, new Map());
  const gdefsResolved = xaObjX64ResolveGlobals(globalDefs, symM, null);
  const cp2 = xaObjX64Pass2Code(ncode, 0n, textM, dataM, bssM, extM, null, null);
  const textBytes = xaObjX64SectionPayload(head(cp2), flatP);
  const dp2 = xaObjX64Pass2Data(ndata, 0n, textM, dataM, bssM, extM, null, null);
  const dataBytes = xaObjX64SectionPayload(head(dp2), flatP);
  const tmap = xaObjMapNumTrelocs(tail(cp2), textM, dataM, new Map(), null, null);
  const dmap = xaObjMapNumDrelocs(tail(dp2), textM, dataM, nth(2n, tmap), nth(1n, tmap), null);
  const trelocs = nth(0n, tmap);
  const drelocs = nth(0n, dmap);
  const localDefsAll = xaAppendFast(localDefs, reverse(nth(1n, dmap)));
  const libP = xaObjX64OptGet(opts, sym("lib-p"), null);
  const libPfx = xaObjX64OptGet(opts, sym("lib-pfx"), "");
  return [
    "x86-64",
    "linux",
    "elf64",
    libP,
    libPfx,
    0n,
    0n,
    textBytes,
    dataBytes,
    bssSize,
    trelocs,
    drelocs,
    localDefsAll,
    gdefsResolved,
    extSyms
  ];
}

/** Preserve the byte-list bundle interface for direct, unoptioned assembler callers. */
function xaEmitX64ObjBundle(codeInsts, dataInsts, bssSize, globalDefs, extSyms, opts) {
  return xaEmitX64ObjBundleFormat(codeInsts, dataInsts, bssSize, globalDefs, extSyms, opts, null);
}

/** Encode 7-byte r15-pinned TC load/store (REX.W|B opc ModRM(10,r,7) disp32). */
function xaEncR15opRaw(opc, r, off, acc) {
  const rex = xaRex(1n, xaRegHi(r), 0n, 1n);
  const mrm = xaModrm(2n, xaRegLo(r), 7n);
  const d32 = xaChkI32(off, "tc-r15-offset");
  return cons(xaPk3U32(rex, opc, mrm, d32), acc);
}

/** Encode 11-byte r15-pinned TC 64-bit immediate store (0x49 0xC7 0x87 off32 imm32). */
function xaEncMovR15i64Raw(off, imm, acc) {
  const o32 = xaChkI32(off, "tc-r15-imm-off");
  const i32 = xaChkI32(imm, "tc-r15-imm-val");
  const __th_1 = acc;
  const __th_2 = cons(xaPk3U32(73n, 199n, 135n, o32), __th_1);
  return cons(xaPkU32(i32), __th_2);
}

/** Return exact encoded byte length of an IR instruction, honoring tc-r15 sizing for ops 70/71/150 and Win64 probe op 180. */
function xaInstSizeOpts(ins, pos, tcR15P) {
  if (al_truthy(tcR15P)) {
    const op = head(ins);
    if (((op === 70n) || (op === 71n))) {
      return 7n;
    } else if ((op === 150n)) {
      return 11n;
    } else if ((op === 180n)) {
      return 8n;
    } else {
      return xaInstSize(ins, pos);
    }
  } else {
    return xaInstSize(ins, pos);
  }
}

/** Encode one x86-64 IR instruction honoring tc-r15 TC lowering and fail-closed target checks. */
function xaEncInstRawOpts(ins, vaddr, lbls, acc, tcR15P, win64P) {
  const op = head(ins);
  if ((al_truthy(win64P) && (op === 53n))) {
    throw new Error("xa-enc-inst-raw-opts: raw syscall instruction (op 53) is forbidden on Windows x64");
  } else if ((al_truthy(tcR15P) && ((op === 177n) || (op === 178n)))) {
    throw new Error("xa-enc-inst-raw-opts: rdgsbase/wrgsbase (ops 177/178) are forbidden in tc-r15 mode");
  } else if ((al_truthy(tcR15P) && (op === 70n))) {
    return xaEncR15opRaw(139n, nth(1n, ins), nth(2n, ins), acc);
  } else if ((al_truthy(tcR15P) && (op === 71n))) {
    return xaEncR15opRaw(137n, nth(2n, ins), nth(1n, ins), acc);
  } else if ((al_truthy(tcR15P) && (op === 150n))) {
    return xaEncMovR15i64Raw(nth(1n, ins), nth(2n, ins), acc);
  } else if ((al_truthy(win64P) && (op === 180n))) {
    return cons(xaPkU32(xaChkI32(nth(1n, ins), "win64-probe")), cons(xaPk4(72n, 133n, 164n, 36n), acc));
  } else {
    return xaEncInstRaw(ins, vaddr, lbls, acc);
  }
}

/** Pass 1 for relocatable .text/.data with optional tc-r15 instruction sizing (duplicate labels are a hard error). */
function xaObjX64Pass1Opts(insts, pos, lmap, revOrd, tcR15P) {
  if ((insts === null)) {
    return [pos, lmap, reverse(revOrd)];
  } else {
    const ins = head(insts);
    const op = head(ins);
    if ((op === 0n)) {
      const lbl = nth(1n, ins);
      if (lmap.has(lbl)) {
        throw new Error(("xa-emit-x64-obj-bundle-opts: duplicate label definition: " + al_str(lbl)));
      } else {
        return xaObjX64Pass1Opts(tail(insts), pos, mapPut(lmap, lbl, pos), cons(cons(lbl, pos), revOrd), tcR15P);
      }
    } else {
      return xaObjX64Pass1Opts(tail(insts), al_wrap((pos + xaInstSizeOpts(ins, pos, tcR15P))), lmap, revOrd, tcR15P);
    }
  }
}

/**
 * Pass 2 for relocatable .text honoring tc-r15 encoding, Win64 page probes and fail-closed checks (RIP refs to gensym labels
 * are resolved in place).
 */
function xaObjX64Pass2CodeOpts(insts, pos, textM, dataM, bssM, extM, bytesAcc, relsAcc, tcR15P, win64P) {
  if ((insts === null)) {
    return cons(bytesAcc, reverse(relsAcc));
  } else {
    const ins = head(insts);
    const op = head(ins);
    const sz = xaInstSizeOpts(ins, pos, tcR15P);
    switch (op) {
      case 0n:
      {
        return xaObjX64Pass2CodeOpts(tail(insts), pos, textM, dataM, bssM, extM, bytesAcc, relsAcc, tcR15P, win64P);
      }
      case 7n:
      case 9n:
      {
        const lbl = nth(1n, ins);
        if (textM.has(lbl)) {
          return xaObjX64Pass2CodeOpts(tail(insts), al_wrap((pos + sz)), textM, dataM, bssM, extM, xaEncRel5Dst(((op === 9n) ? 232n : 233n), lbl, textM.get(lbl), pos, bytesAcc), relsAcc, tcR15P, win64P);
        } else if (extM.has(lbl)) {
          return xaObjX64Pass2CodeOpts(tail(insts), al_wrap((pos + sz)), textM, dataM, bssM, extM, cons(xaPk1U32(((op === 9n) ? 232n : 233n), 0n), bytesAcc), cons([al_wrap((pos + 1n)), sym("x64-plt32"), sym("ext"), lbl, 0n, al_wrap((pos + 5n))], relsAcc), tcR15P, win64P);
        } else {
          throw new Error(("xa-emit-x64-obj-bundle-opts: undefined call/jmp target: " + lbl));
        }
      }
      case 5n:
      case 6n:
      case 8n:
      {
        const lbl = ((op === 8n) ? nth(1n, ins) : nth(2n, ins));
        const dst = textM.get(lbl);
        if ((dst === null)) {
          throw new Error(("xa-emit-x64-obj-bundle-opts: undefined intra-text branch target: " + lbl));
        } else {
          const nb = (() => {
            switch (op) {
              case 5n:
              {
                return xaEncJccDst(nth(1n, ins), lbl, dst, pos, bytesAcc);
              }
              case 6n:
              {
                return xaEncJccsRaw(nth(1n, ins), lbl, pos, textM, bytesAcc);
              }
              default:
              {
                return xaEncJmpsRawTo(lbl, pos, textM, bytesAcc);
              }
            }
          })();
          return xaObjX64Pass2CodeOpts(tail(insts), al_wrap((pos + sz)), textM, dataM, bssM, extM, nb, relsAcc, tcR15P, win64P);
        }
      }
      case 15n:
      case 16n:
      case 17n:
      {
        const lbl = ((op === 17n) ? nth(1n, ins) : nth(2n, ins));
        const r = ((op === 17n) ? nth(2n, ins) : nth(1n, ins));
        const opc = (() => {
          switch (op) {
            case 15n:
            {
              return 141n;
            }
            case 16n:
            {
              return 139n;
            }
            default:
            {
              return 137n;
            }
          }
        })();
        const skind = xaObjX64ClassifyLbl(lbl, textM, dataM, bssM, extM);
        const localP = (al_eq(skind, sym("text")) && al_bool((!stringp(lbl))));
        const disp = (al_truthy(localP) ? al_wrap((textM.get(lbl) - al_wrap((pos + 7n)))) : 0n);
        const nb = cons(xaPk3U32(xaRexW1(xaRegHi(r), 0n), opc, xaModrm(0n, xaRegLo(r), 5n), disp), bytesAcc);
        const nr = (
          al_truthy(localP)
            ? relsAcc
            : cons([al_wrap((pos + 3n)), sym("x64-pc32"), skind, lbl, 0n, al_wrap((pos + 7n))], relsAcc)
        );
        return xaObjX64Pass2CodeOpts(tail(insts), al_wrap((pos + sz)), textM, dataM, bssM, extM, nb, nr, tcR15P, win64P);
      }
      case 47n:
      {
        throw new Error(("xa-emit-x64-obj-bundle-opts: quad-label (op 47) is not permitted in .text: " + al_str(nth(1n, ins))));
      }
      default:
      {
        return xaObjX64Pass2CodeOpts(tail(insts), al_wrap((pos + sz)), textM, dataM, bssM, extM, xaEncInstRawOpts(ins, pos, textM, bytesAcc, tcR15P, win64P), relsAcc, tcR15P, win64P);
      }
    }
  }
}

/** Return true when x86-64 GPR number r is nonvolatile under the Windows x64 ABI (rbx,rbp,rsi,rdi,r12..r15). */
function xaObjX64Win64NonvolP(r) {
  return (
    al_bool((r === 3n)) ||
    (
      al_bool((r === 5n)) ||
      (
        al_bool((r === 6n)) ||
        (
          al_bool((r === 7n)) ||
          (
            al_bool((r === 12n)) ||
            (al_bool((r === 13n)) || (al_bool((r === 14n)) || al_bool((r === 15n))))
          )
        )
      )
    )
  );
}

/**
 * Return true when an IR instruction outside a frame (before the prologue) leaves rsp and rbp untouched: GPR-destination
 * ops must not target rsp/rbp, pop is rejected; stores, compares, branches, calls and SSE ops never write them.
 */
function xaObjX64UnwPreOkP(ins) {
  const op = head(ins);
  switch (op) {
    case 19n:
    {
      return null;
    }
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
    case 52n:
    case 56n:
    case 57n:
    case 58n:
    case 61n:
    case 62n:
    case 63n:
    case 64n:
    case 65n:
    case 66n:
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
    case 138n:
    case 139n:
    case 141n:
    case 143n:
    case 145n:
    case 148n:
    case 163n:
    {
      const d = nth(1n, ins);
      return al_bool((!(al_equal(d, 4n) || al_equal(d, 5n))));
    }
    case 76n:
    {
      const d = nth(2n, ins);
      return al_bool((!(al_equal(d, 4n) || al_equal(d, 5n))));
    }
    default:
    {
      return true;
    }
  }
}

/**
 * Close a push-rbp / mov-rbp-rsp prologue followed by nk pushes: pad with a virtual 8-byte alloc when nk is odd so
 * rbp == described rsp + 16*F, then append SET_FPREG(rbp, F) so later rsp moves in the body never affect unwinding.
 * With more than 30 pushes F would overflow the 4-bit FrameOffset (240 bytes), so SET_FPREG(rbp, 15) goes right after
 * the 30th push and the later pushes (8-byte allocations such as counted-frame nil slots) are left undescribed: the
 * unwinder resets rsp from rbp before undoing the first 30, and the prolog then ends at that SET_FPREG. Returns the
 * reversed op list; a nonvolatile register pushed past the 30th push cannot be described and fails compilation.
 */
function xaObjX64UnwFpClose(fn, ops, pro, nk) {
  if ((nk <= 30n)) {
    const pad = (((nk & 1n) === 1n) ? 8n : 0n);
    const f = (al_wrap((al_wrap((nk * 8n)) + pad)) >> 4n);
    const ops1 = ((pad === 8n) ? cons([sym("alloc"), pro, 8n], ops) : ops);
    return cons([sym("set-fpreg"), pro, 5n, f], ops1);
  } else {
    const kept = xaObjX64UnwDropAllocs(fn, ops, al_wrap((nk - 30n)));
    return cons([sym("set-fpreg"), nth(1n, head(kept)), 5n, 15n], kept);
  }
}

/**
 * Drop the k newest ops of a reversed rbp-frame push list for xa-obj-x64-unw-fp-close; each must be an 8-byte alloc
 * (an immediate or volatile register push), since a nonvolatile push there would never be restored by the unwinder.
 */
function xaObjX64UnwDropAllocs(fn, ops, k) {
  if ((k <= 0n)) {
    return ops;
  } else if (al_eq(head(head(ops)), sym("alloc"))) {
    return xaObjX64UnwDropAllocs(fn, tail(ops), al_wrap((k - 1n)));
  } else {
    throw new Error(("xa-emit-x64-obj-bundle-opts: Win64 unwind: nonvolatile push past the 30-push SET_FPREG window in " + al_str(fn)));
  }
}

/**
 * Fail closed when the 255-byte PrologSize limit cuts a prologue short: in an rbp frame the remaining run of pushes is
 * left to the frame register like the pushes past the 30th, so it must hold no nonvolatile register; in an rsp-only
 * prologue a push, stack allocation, xmm save or frame-register set past the limit could never be described.
 */
function xaObjX64UnwChkCutoff(fn, mode, insts) {
  if (al_eq(mode, sym("fppush"))) {
    return xaObjX64UnwChkTailPushes(fn, insts);
  } else if ((al_eq(mode, sym("nofp")) && pairp(insts) && al_truthy(xaObjX64UnwPrologOpP(head(insts))))) {
    throw new Error(("xa-emit-x64-obj-bundle-opts: Win64 unwind: prologue longer than 255 bytes in " + al_str(fn)));
  } else {
    return true;
  }
}

/** Walk the run of pushes (op 18 register, op 20 immediate) at the head of insts, rejecting any nonvolatile register. */
function xaObjX64UnwChkTailPushes(fn, insts) {
  if ((insts === null)) {
    return true;
  } else if ((head(head(insts)) === 20n)) {
    return xaObjX64UnwChkTailPushes(fn, tail(insts));
  } else if (((head(head(insts)) === 18n) && (!(al_truthy(xaObjX64Win64NonvolP(nth(1n, head(insts)))))))) {
    return xaObjX64UnwChkTailPushes(fn, tail(insts));
  } else if ((head(head(insts)) === 18n)) {
    throw new Error(("xa-emit-x64-obj-bundle-opts: Win64 unwind: nonvolatile push past the 30-push SET_FPREG window in " + al_str(fn)));
  } else {
    return true;
  }
}

/**
 * True for an instruction the rsp-only (nofp) prologue collector would describe: a push, sub rsp by a multiple of 8,
 * mov rbp, rsp, lea rbp, [rsp+d] or an aligned xmm save to [rsp+d].
 */
function xaObjX64UnwPrologOpP(ins) {
  const op = head(ins);
  return (
    al_bool((op === 18n)) ||
    (
      al_bool((op === 20n)) ||
      (
        (al_bool((op === 1n)) && (al_bool((nth(1n, ins) === 5n)) && al_bool((nth(2n, ins) === 4n)))) ||
        (
          (
            al_bool((op === 12n)) &&
            (
              al_bool((nth(1n, ins) === 4n)) &&
              (al_bool((nth(2n, ins) > 0n)) && al_bool(((nth(2n, ins) & 7n) === 0n)))
            )
          ) ||
          (
            (al_bool((op === 14n)) && (al_bool((nth(1n, ins) === 5n)) && al_bool((nth(2n, ins) === 4n)))) ||
            (
              (al_bool((op === 151n)) || al_bool((op === 98n))) &&
              (al_bool((nth(1n, ins) === 4n)) && al_bool((nth(3n, ins) >= 6n)))
            )
          )
        )
      )
    )
  );
}

/** Finish the reversed op list of the current collection mode (only an open rbp frame needs closing). */
function xaObjX64UnwFinal(fn, mode, ops, pro, nk) {
  if (al_eq(mode, sym("fppush"))) {
    return xaObjX64UnwFpClose(fn, ops, pro, nk);
  } else {
    return ops;
  }
}

/**
 * Append a finished unwind entry (fn-name start end prolog-size ops-asc) when the function described any op. The
 * prolog ends at the newest described op, which is pro except for a SET_FPREG capped by xa-obj-x64-unw-fp-close.
 */
function xaObjX64UnwEmit(fn, start, pos, pro, ops, acc) {
  if (((!(fn === null)) && pairp(ops))) {
    return cons([fn, start, pos, ((nth(1n, head(ops)) < pro) ? nth(1n, head(ops)) : pro), reverse(ops)], acc);
  } else {
    return acc;
  }
}

/**
 * Rewrite a reversed op list so every op applies from offset 0 (a continuation label entered with the frame of the
 * preceding function already established, e.g. rt_try_catch inside rt_b_xa_try's frame after rt_sb_longjmp).
 */
function xaObjX64UnwZeroOffs(ops, acc) {
  if ((ops === null)) {
    return reverse(acc);
  } else {
    const o = head(ops);
    return xaObjX64UnwZeroOffs(tail(ops), cons(cons(head(o), cons(0n, tail(tail(o)))), acc));
  }
}

/** Return the unwind op for a push of GPR r (PUSH_NONVOL for Win64 nonvolatile registers, else an 8-byte alloc). */
function xaObjX64UnwPushOp(r, rel) {
  if (al_truthy(xaObjX64Win64NonvolP(r))) {
    return [sym("push-nonvol"), rel, r];
  } else {
    return [sym("alloc"), rel, 8n];
  }
}

/**
 * Collect per-function Win64 SEH unwind records from normalized .text IR (design 5.3).
 * Modes: pre (stack check / tests before the frame), fpwait (after push rbp), fppush (rbp frame established; pushes
 * follow), nofp (rsp-only prologue: pushes, sub rsp, xmm saves, optional SET_FPREG last), done.
 * rbp frames are described with SET_FPREG so body pushes and call.ext areas stay unwindable; the continuation labels
 * rt_tail_guard_ret and rt_try_catch run inside an already established rbp frame and get offset-0 records.
 * Each record is (fn-name start-off end-off prolog-size ops-asc) in ascending function order.
 */
function xaObjX64CollectUnwind(insts, pos, tcR15P, fn, start, mode, pro, ops, nk, acc) {
  if ((insts === null)) {
    return reverse(xaObjX64UnwEmit(fn, start, pos, pro, xaObjX64UnwFinal(fn, mode, ops, pro, nk), acc));
  } else {
    const ins = head(insts);
    const op = head(ins);
    if ((op === 0n)) {
      const lbl = nth(1n, ins);
      if (al_equal(lbl, "rt_tail_guard_ret")) {
        return xaObjX64CollectUnwind(tail(insts), pos, tcR15P, lbl, pos, sym("done"), 0n, [[sym("set-fpreg"), 0n, 5n, 1n], [sym("alloc"), 0n, 16n], [sym("push-nonvol"), 0n, 5n]], 0n, xaObjX64UnwEmit(fn, start, pos, pro, xaObjX64UnwFinal(fn, mode, ops, pro, nk), acc));
      } else if (al_equal(lbl, "rt_try_catch")) {
        return xaObjX64CollectUnwind(tail(insts), pos, tcR15P, lbl, pos, sym("done"), 0n, xaObjX64UnwZeroOffs(xaObjX64UnwFinal(fn, mode, ops, pro, nk), null), 0n, xaObjX64UnwEmit(fn, start, pos, pro, xaObjX64UnwFinal(fn, mode, ops, pro, nk), acc));
      } else if ((stringp(lbl) && (!al_truthy(xaObjDotLblP(lbl))))) {
        return xaObjX64CollectUnwind(tail(insts), pos, tcR15P, lbl, pos, sym("pre"), 0n, null, 0n, xaObjX64UnwEmit(fn, start, pos, pro, xaObjX64UnwFinal(fn, mode, ops, pro, nk), acc));
      } else if (al_eq(mode, sym("pre"))) {
        return xaObjX64CollectUnwind(tail(insts), pos, tcR15P, fn, start, mode, pro, ops, nk, acc);
      } else {
        return xaObjX64CollectUnwind(tail(insts), pos, tcR15P, fn, start, sym("done"), pro, xaObjX64UnwFinal(fn, mode, ops, pro, nk), 0n, acc);
      }
    } else {
      const npos = al_wrap((pos + xaInstSizeOpts(ins, pos, tcR15P)));
      const rel = al_wrap((npos - start));
      if ((al_eq(mode, sym("done")) || ((!(al_eq(mode, sym("pre")))) && (rel > 255n)))) {
        const _cut = xaObjX64UnwChkCutoff(fn, mode, insts);
        return xaObjX64CollectUnwind(tail(insts), npos, tcR15P, fn, start, sym("done"), pro, xaObjX64UnwFinal(fn, mode, ops, pro, nk), 0n, acc);
      } else if (al_eq(mode, sym("pre"))) {
        if (((op === 18n) && (nth(1n, ins) === 5n))) {
          return xaObjX64CollectUnwind(tail(insts), npos, tcR15P, fn, pos, sym("fpwait"), al_wrap((npos - pos)), [[sym("push-nonvol"), al_wrap((npos - pos)), 5n]], 0n, acc);
        } else if (((op === 18n) || (op === 20n) || ((op === 12n) && (nth(1n, ins) === 4n)))) {
          return xaObjX64CollectUnwind(insts, pos, tcR15P, fn, pos, sym("nofp"), 0n, ops, nk, acc);
        } else if (al_truthy(xaObjX64UnwPreOkP(ins))) {
          return xaObjX64CollectUnwind(tail(insts), npos, tcR15P, fn, start, sym("pre"), pro, ops, nk, acc);
        } else {
          return xaObjX64CollectUnwind(tail(insts), npos, tcR15P, fn, start, sym("done"), pro, ops, 0n, acc);
        }
      } else if (al_eq(mode, sym("fpwait"))) {
        if (((op === 1n) && (nth(1n, ins) === 5n) && (nth(2n, ins) === 4n))) {
          return xaObjX64CollectUnwind(tail(insts), npos, tcR15P, fn, start, sym("fppush"), rel, ops, 0n, acc);
        } else {
          return xaObjX64CollectUnwind(insts, pos, tcR15P, fn, start, sym("nofp"), pro, ops, nk, acc);
        }
      } else if (al_eq(mode, sym("fppush"))) {
        if ((op === 18n)) {
          return xaObjX64CollectUnwind(tail(insts), npos, tcR15P, fn, start, sym("fppush"), rel, cons(xaObjX64UnwPushOp(nth(1n, ins), rel), ops), al_wrap((nk + 1n)), acc);
        } else if ((op === 20n)) {
          return xaObjX64CollectUnwind(tail(insts), npos, tcR15P, fn, start, sym("fppush"), rel, cons([sym("alloc"), rel, 8n], ops), al_wrap((nk + 1n)), acc);
        } else {
          return xaObjX64CollectUnwind(tail(insts), npos, tcR15P, fn, start, sym("done"), pro, xaObjX64UnwFpClose(fn, ops, pro, nk), 0n, acc);
        }
      } else {
        if ((op === 18n)) {
          return xaObjX64CollectUnwind(tail(insts), npos, tcR15P, fn, start, sym("nofp"), rel, cons(xaObjX64UnwPushOp(nth(1n, ins), rel), ops), nk, acc);
        } else if ((op === 20n)) {
          return xaObjX64CollectUnwind(tail(insts), npos, tcR15P, fn, start, sym("nofp"), rel, cons([sym("alloc"), rel, 8n], ops), nk, acc);
        } else if ((op === 180n)) {
          return xaObjX64CollectUnwind(tail(insts), npos, tcR15P, fn, start, sym("nofp"), pro, ops, nk, acc);
        } else if (((op === 1n) && (nth(1n, ins) === 5n) && (nth(2n, ins) === 4n))) {
          return xaObjX64CollectUnwind(tail(insts), npos, tcR15P, fn, start, sym("done"), rel, cons([sym("set-fpreg"), rel, 5n, 0n], ops), 0n, acc);
        } else if (((op === 12n) && (nth(1n, ins) === 4n) && (nth(2n, ins) > 0n) && ((nth(2n, ins) & 7n) === 0n))) {
          return xaObjX64CollectUnwind(tail(insts), npos, tcR15P, fn, start, sym("nofp"), rel, cons([sym("alloc"), rel, nth(2n, ins)], ops), nk, acc);
        } else if (((op === 14n) &&
          (nth(1n, ins) === 5n) &&
          (nth(2n, ins) === 4n) &&
          (nth(3n, ins) >= 0n) &&
          (nth(3n, ins) <= 240n) &&
          ((nth(3n, ins) & 15n) === 0n))) {
          return xaObjX64CollectUnwind(tail(insts), npos, tcR15P, fn, start, sym("done"), rel, cons([sym("set-fpreg"), rel, 5n, (nth(3n, ins) >> 4n)], ops), 0n, acc);
        } else if ((((op === 151n) || (op === 98n)) &&
          (nth(1n, ins) === 4n) &&
          (nth(3n, ins) >= 6n) &&
          (nth(2n, ins) >= 0n) &&
          ((nth(2n, ins) & 15n) === 0n))) {
          return xaObjX64CollectUnwind(tail(insts), npos, tcR15P, fn, start, sym("nofp"), rel, cons([sym("save-xmm128"), rel, nth(3n, ins), nth(2n, ins)], ops), nk, acc);
        } else {
          return xaObjX64CollectUnwind(tail(insts), npos, tcR15P, fn, start, sym("done"), pro, ops, 0n, acc);
        }
      }
    }
  }
}

/** Emit Win64 page probes (op 180 = test [rsp+d], rsp) for every 4 KiB page from rsp-4096 down to rsp-n. */
function xaObjX64Win64Probes(k, n, acc) {
  if ((k > n)) {
    if (((n & 4095n) === 0n)) {
      return acc;
    } else {
      return cons([180n, al_wrap((0n - n))], acc);
    }
  } else {
    return xaObjX64Win64Probes(al_wrap((k + 4096n)), n, cons([180n, al_wrap((0n - k))], acc));
  }
}

/**
 * Precede each Win64 `sub rsp, N` with N >= 4096 by page probes (the __chkstk rule) so a large frame can never
 * skip the thread's guard page on a partially committed stack.
 */
function xaObjX64Win64ProbeExpand(insts, acc) {
  if ((insts === null)) {
    return reverse(acc);
  } else {
    const ins = head(insts);
    if (((head(ins) === 12n) && (nth(1n, ins) === 4n) && (nth(2n, ins) >= 4096n))) {
      return xaObjX64Win64ProbeExpand(tail(insts), cons(ins, xaObjX64Win64Probes(4096n, nth(2n, ins), acc)));
    } else {
      return xaObjX64Win64ProbeExpand(tail(insts), cons(ins, acc));
    }
  }
}

/** Assemble x86-64 code/data IR honoring tc-r15 and Win64 unwind options; target-aware callers get flat sections. */
function xaEmitX64ObjBundleOpts(codeInsts, dataInsts, bssSize, globalDefs, extSyms, opts) {
  const tcR15P = al_bool((!(xaObjX64OptGet(opts, sym("tc-r15"), null) === null)));
  const win64P = al_bool((!(xaObjX64OptGet(opts, sym("win64"), null) === null)));
  const flatP = al_bool((!(assoc(sym("target"), opts) === null)));
  if (((!al_truthy(tcR15P)) && (!al_truthy(win64P)))) {
    return xaEmitX64ObjBundleFormat(codeInsts, dataInsts, bssSize, globalDefs, extSyms, opts, flatP);
  } else {
    const ncode0 = xaNormInsts(codeInsts);
    const ncode = (al_truthy(win64P) ? xaObjX64Win64ProbeExpand(ncode0, null) : ncode0);
    const ndata = xaNormInsts(dataInsts);
    const cp1 = xaObjX64Pass1Opts(ncode, 0n, new Map(), null, tcR15P);
    const textSz = nth(0n, cp1);
    const textM = nth(1n, cp1);
    const textOrd = nth(2n, cp1);
    const dp1 = xaObjX64Pass1Opts(ndata, 0n, new Map(), null, null);
    const dataSz = nth(0n, dp1);
    const dataM = nth(1n, dp1);
    const dataOrd = nth(2n, dp1);
    const bssPairs0 = xaObjX64OptGet(opts, sym("bss-labels"), null);
    const bssPairs = (
      (assoc("xa_bss_base", bssPairs0) === null)
        ? cons(cons("xa_bss_base", 0n), bssPairs0)
        : bssPairs0
    );
    const bssR = xaObjX64IndexBss(bssPairs, new Map(), null);
    const rtBssLabels = xaObjX64OptGet(opts, sym("rt-bss-labels"), null);
    const bssM = xaRtBssBindLabels(rtBssLabels, 0n, head(bssR));
    const bssSyms = xaAppendFast(tail(bssR), xaObjX64MkSecSyms(rtBssLabels, sym("bss"), bssSize, sym("obj"), null));
    const extM = xaObjX64StrSet(extSyms, new Map());
    const textSyms = xaObjX64MkSecSyms(textOrd, sym("text"), textSz, sym("func"), null);
    const dataSyms = xaObjX64MkSecSyms(dataOrd, sym("data"), dataSz, sym("obj"), null);
    const localDefs = append(textSyms, append(dataSyms, bssSyms));
    const symM = xaObjX64SymMap(localDefs, new Map());
    const gdefsResolved = xaObjX64ResolveGlobals(globalDefs, symM, null);
    const cp2 = xaObjX64Pass2CodeOpts(ncode, 0n, textM, dataM, bssM, extM, null, null, tcR15P, win64P);
    const textBytes = xaObjX64SectionPayload(head(cp2), flatP);
    const trelocs = tail(cp2);
    const dp2 = xaObjX64Pass2Data(ndata, 0n, textM, dataM, bssM, extM, null, null);
    const dataBytes = xaObjX64SectionPayload(head(dp2), flatP);
    const drelocs = tail(dp2);
    const libP = xaObjX64OptGet(opts, sym("lib-p"), null);
    const libPfx = xaObjX64OptGet(opts, sym("lib-pfx"), "");
    const osName = (al_truthy(win64P) ? "windows" : "android");
    const objFmt = (al_truthy(win64P) ? "coff64" : "elf64");
    if (al_truthy(win64P)) {
      const unw = xaObjX64CollectUnwind(ncode, 0n, tcR15P, null, 0n, sym("pre"), 0n, null, 0n, null);
      return [
        "x86-64",
        osName,
        objFmt,
        libP,
        libPfx,
        0n,
        0n,
        textBytes,
        dataBytes,
        bssSize,
        trelocs,
        drelocs,
        localDefs,
        gdefsResolved,
        extSyms,
        unw
      ];
    } else {
      return [
        "x86-64",
        osName,
        objFmt,
        libP,
        libPfx,
        0n,
        0n,
        textBytes,
        dataBytes,
        bssSize,
        trelocs,
        drelocs,
        localDefs,
        gdefsResolved,
        extSyms
      ];
    }
  }
}

