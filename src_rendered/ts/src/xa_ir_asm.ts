// [Alien pure view (ts) | 546 fns, 0 structs | 0 effectful]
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
function al_mod(a: any, b: any): any { // integer floored modulo: result has the sign of b
  if (typeof a !== "bigint" || typeof b !== "bigint") throw new TypeError("mod expects integer operands");
  if (b === 0n) throw new Error("division by zero");
  const m = a % b;
  return (m !== 0n && (m < 0n) !== (b < 0n)) ? m + b : m;
}
const al_wrap = (x: any): any => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

/** List of string chunks, label names, or mnemonics used across IR and assembler passes. */
export type XaIrStrList = readonly string[];

/** List of fixnum integers used for register indices, opcodes, and packed byte chunks. */
export type XaIrIntList = readonly bigint[];

/** Pair of strings for two-part assembler and label records. */
export type XaIrStrPair = [string, string];

/** Pair of fixnum integers for offset/size and code/data records. */
export type XaIrIntPair = [bigint, bigint];

/** String-to-integer map alias for assembler label and symbol tables. */
export type XaIrIdMap = ReadonlyMap<string, bigint>;

/** String membership set alias for assembler label and routine tables. */
export type XaIrStrSet = ReadonlyMap<string, boolean>;

/** Construct an ELF emission result bundling hex text, byte size, code/data sizes, and resolved label map. */
export function makeXaElfres(xaerhex: string, xaerbytes: bigint, xaercode: bigint, xaerdata: bigint, xaerlabels: unknown): readonly unknown[] {
  return [xaerhex, xaerbytes, xaercode, xaerdata, xaerlabels];
}

/** Extract the hex-encoded ELF image string from an ELF emission result. */
export function xaElfresXaerhex(item: readonly unknown[]): string {
  return nth(0n, item);
}

/** Extract the total ELF file byte length from an ELF emission result. */
export function xaElfresXaerbytes(item: readonly unknown[]): bigint {
  return nth(1n, item);
}

/** Extract the .text machine-code byte length from an ELF emission result. */
export function xaElfresXaercode(item: readonly unknown[]): bigint {
  return nth(2n, item);
}

/** Extract the .data section byte length from an ELF emission result. */
export function xaElfresXaerdata(item: readonly unknown[]): bigint {
  return nth(3n, item);
}

/** Extract the final label-to-vaddr map from an ELF emission result. */
export function xaElfresXaerlabels(item: readonly unknown[]): unknown {
  return nth(4n, item);
}

/** Concatenate two strings using Stage-0-safe fixed-arity cat. */
export function xaCat2(s1: string, s2: string): string {
  return (s1 + s2);
}

/** Concatenate three strings using Stage-0-safe fixed-arity cat. */
export function xaCat3(s1: string, s2: string, s3: string): string {
  return (s1 + s2 + s3);
}

/** Concatenate four strings without variadic cat overhead in Stage-0. */
export function xaCat4(s1: string, s2: string, s3: string, s4: string): string {
  return (s1 + (s2 + s3 + s4));
}

/** Concatenate five strings via nested fixed-arity cat calls for Stage-0 compatibility. */
export function xaCat5(s1: string, s2: string, s3: string, s4: string, s5: string): string {
  return (s1 + xaCat4(s2, s3, s4, s5));
}

/** Pairwise-merge adjacent strings in one O(n) pass so tree-joining avoids quadratic copying. */
export function xaJoinPass(xs: XaIrStrList, acc: XaIrStrList): XaIrStrList {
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
export function xaJoinChunks(xs: XaIrStrList): string {
  if ((xs === null)) {
    return "";
  } else if ((tail(xs) === null)) {
    return head(xs);
  } else {
    return xaJoinChunks(xaJoinPass(xs, null));
  }
}

/** Reverse an accumulated string-chunk list and join it via balanced pairwise concatenation. */
export function xaJoinRev(revxs: XaIrStrList): string {
  return xaJoinChunks(reverse(revxs));
}

/** Prepend elements in reverse order, processing pairs of elements per tail-loop iteration. */
export function xaRevPrepend(xs: readonly unknown[], acc: unknown): unknown {
  if ((xs === null)) {
    return acc;
  } else {
    const rest = tail(xs);
    const out = cons(head(xs), acc);
    if ((rest === null)) {
      return out;
    } else {
      return xaRevPrepend(tail(rest), cons(head(rest), out));
    }
  }
}

/** Append two lists, copying only the first rather than building and then copying its reversal. */
export function xaAppendFast(xs: readonly unknown[], ys: readonly unknown[]): readonly unknown[] {
  return append(xs, ys);
}

/** Tail-recursive list-length counter used by IR and Alien-S validation. */
export function xaListLenLoop(xs: readonly unknown[], acc: bigint): bigint {
  if ((xs === null)) {
    return acc;
  } else {
    return xaListLenLoop(tail(xs), al_wrap((acc + 1n)));
  }
}

/** Compute the length of a proper list in O(n) without risking Stage-0 stack overflow. */
export function xaListLen(xs: readonly unknown[]): bigint {
  return xaListLenLoop(xs, 0n);
}

/** Abort compilation with an explicit diagnostic when an unknown x86-64 IR mnemonic is encountered. */
export function xaOpIdBad(op: string): bigint {
  throw new Error(("Unknown IR opcode: " + op));
}

/** Map 'a'-prefixed x86-64 IR mnemonics (add/and/adc/ascii/align/SSE add) to dense integer opcode IDs. */
export function xaOpIdA(op: string): bigint {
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
export function xaOpIdC(op: string): bigint {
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
export function xaOpIdM(op: string): bigint {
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
export function xaOpIdM2(op: string): bigint {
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
export function xaOpIdP(op: string): bigint {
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
export function xaOpIdS(op: string): bigint {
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
export function xaOpIdV(op: string): bigint {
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
export function xaOpIdV2(op: string): bigint {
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
export function xaOpId(op: unknown): bigint {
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
export function xaNormInstsLoop(xs: unknown, acc: unknown): unknown {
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
export function xaHasStrOpP(xs: unknown): unknown {
  if ((xs === null)) {
    return null;
  } else if ((numberp(head(head(xs))) === null)) {
    return true;
  } else {
    return xaHasStrOpP(tail(xs));
  }
}

/** Normalize an IR stream to numeric opcodes only if any string mnemonics are present. */
export function xaNormInsts(xs: unknown): unknown {
  if ((xaHasStrOpP(xs) === null)) {
    return xs;
  } else {
    return xaNormInstsLoop(xs, null);
  }
}

/** Prepend a zero-operand x86-64 IR instruction onto a reverse instruction accumulator. */
export function xaOp0(op: unknown, acc: unknown): unknown {
  return cons([xaOpId(op)], acc);
}

/** Prepend a one-operand x86-64 IR instruction onto a reverse instruction accumulator. */
export function xaOp1(op: unknown, x: unknown, acc: unknown): unknown {
  return cons([xaOpId(op), x], acc);
}

/** Prepend a two-operand x86-64 IR instruction onto a reverse instruction accumulator. */
export function xaOp2(op: unknown, x: unknown, y: unknown, acc: unknown): unknown {
  return cons([xaOpId(op), x, y], acc);
}

/** Prepend a three-operand x86-64 IR instruction onto a reverse instruction accumulator. */
export function xaOp3(op: unknown, x: unknown, y: unknown, z: unknown, acc: unknown): unknown {
  return cons([xaOpId(op), x, y, z], acc);
}

/** Detect symbols with the 'xa-' prefix so xa-asm/xa-emit pass helper calls through unchanged. */
export function xaAsmIsXaSymP(s: unknown): unknown {
  if ((symbolp(s) === null)) {
    return null;
  } else {
    const st = stringDowncase(String(s));
    return (al_bool((al_len(st) >= 3n)) && al_equal(al_sub(st, 0n, 3n), "xa-"));
  }
}

/** Reject nested xa-asm/xa-emit/xa-cmod-upd/xa-fnctx-upd macros inside instruction pipelines. */
export function xaAsmForbidNestedP(s: unknown): unknown {
  if ((symbolp(s) === null)) {
    return null;
  } else {
    const st = stringDowncase(String(s));
    return (
      al_equal(st, "xa-asm") ||
      (al_equal(st, "xa-emit") || (al_equal(st, "xa-cmod-upd") || al_equal(st, "xa-fnctx-upd")))
    );
  }
}

/** Verify an S-expression operand list is nil-terminated before macro-expanding IR steps. */
export function xaAsmProperListP(xs: unknown): unknown {
  if ((xs === null)) {
    return true;
  } else if (pairp(xs)) {
    return xaAsmProperListP(tail(xs));
  } else {
    return null;
  }
}

/** Lower one xa-asm step into a threaded xa-op0..3 call or pass through a valid xa-* helper. */
export function xaAsmStep(op: unknown): unknown {
  if ((symbolp(op) && (!(op === null)) && (!(al_eq(op, true))))) {
    if (al_truthy(xaAsmForbidNestedP(op))) {
      throw new Error(("xa-asm: nested macro step not allowed: " + String(op)));
    } else {
      return op;
    }
  } else if ((pairp(op) && al_truthy(xaAsmIsXaSymP(head(op))))) {
    if (al_truthy(xaAsmForbidNestedP(head(op)))) {
      throw new Error(("xa-asm: nested macro step not allowed: " + String(head(op))));
    } else {
      return op;
    }
  } else if ((pairp(op) && symbolp(head(op)) && al_truthy(xaAsmProperListP(tail(op))))) {
    const mn = stringDowncase(String(head(op)));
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
export function xaAsmStepsLoop(ops: unknown, acc: unknown): unknown {
  if ((ops === null)) {
    return reverse(acc);
  } else {
    return xaAsmStepsLoop(tail(ops), cons(xaAsmStep(head(ops)), acc));
  }
}

/** Compile-time macro threading x86-64 IR instructions onto a reverse accumulator via ->>. */
// macro
export function xaAsm(acc: unknown, ...ops: readonly unknown[]): unknown {
  return cons(sym("->>"), cons(acc, xaAsmStepsLoop(ops, null)));
}

/** Lower one xa-emit step into an xa-cmod-emit call or pass through a valid xa-* module helper. */
export function xaEmitStep(op: unknown): unknown {
  if ((symbolp(op) && (!(op === null)) && (!(al_eq(op, true))))) {
    if (al_truthy(xaAsmForbidNestedP(op))) {
      throw new Error(("xa-emit: nested macro step not allowed: " + String(op)));
    } else {
      return op;
    }
  } else if ((pairp(op) && al_truthy(xaAsmIsXaSymP(head(op))))) {
    if (al_truthy(xaAsmForbidNestedP(head(op)))) {
      throw new Error(("xa-emit: nested macro step not allowed: " + String(head(op))));
    } else {
      return op;
    }
  } else if ((pairp(op) && symbolp(head(op)) && al_truthy(xaAsmProperListP(tail(op))))) {
    const mn = stringDowncase(String(head(op)));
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
export function xaEmitStepsLoop(ops: unknown, acc: unknown): unknown {
  if ((ops === null)) {
    return reverse(acc);
  } else {
    return xaEmitStepsLoop(tail(ops), cons(xaEmitStep(head(ops)), acc));
  }
}

/** Compile-time macro threading x86-64 IR instructions directly onto a compiler module state via ->>. */
// macro
export function xaEmit(mod: unknown, ...ops: readonly unknown[]): unknown {
  return cons(sym("->>"), cons(mod, xaEmitStepsLoop(ops, null)));
}

/**
 * (xa-sys-fn-onto NAME PARAMS BODY ACC) lowers a routine body (the registry-gated public entry point; the ungated
 * emitter xa-sys-emit-routine is for the registry path and the frontend selftest only) to the SAME instruction list `xa-asm` builds (same
 * opcodes, same labels), so it can replace hand-written (xa-asm acc (mov-rr ..) ...) lists byte for byte. ACC is the
 * LAST argument, so it also works as a step inside (xa-asm acc ...) / (->> acc ...). PARAMS and BODY are quoted data
 * (quasiquote for computed label names); BODY = ATTR... STMT...
 *   NAME    "label" (no '.')               PARAMS  ((local reg) ...)  locals are bound to EXPLICIT registers
 *   ATTR    (result reg) (clobbers reg...) (may-gc)   -- no register allocator: the programmer names registers
 * Statements: (set D E) E = reg|int|(load64 p off)|(load8 p off)|(lea p off)|(tls off)|(sym "l")|(sym-val "l");
 *   (store64 p off v) (store8 p off v) (tls-store off v); (add|sub|and|or|xor|shl|shr|sar|mul D X); (cmp A B) (test A B);
 *   32-bit: (set D (load32 P OFF)) = zero-extending mov r32,[m]; (store32 P OFF V); (ror32 D N<32); (bswap32 D)
 *   atomics: (lock-xadd P OFF V) (lock-xchg P OFF V) (lock-cmpxchg P OFF V)  [lock xadd/xchg/cmpxchg qword [P+OFF], V; xadd/xchg write V, cmpxchg compares with and writes rax, flags are usable by jump-if]
 *   (neg r) (not r) (shl-cl r) (shr-cl r) (sar-cl r) (mul-wide r) (imul-wide r) (div r) (idiv r) (cqo) (cmov CC D S)
 *   (mul3 D S IMM32) (adc D S) (sbb D S) (rep-movsb) (jump-if sign|nosign T) (sign flag after test/arith)
 *   (mov32 D S) (syscall) (push r) (pop r) (call-r r [nogc]) (jump-r r [nogc]);
 *   indexed memory: (set D (load64x B I)) (set D (load8x B I)) (set D (load32x B I)) (store64x B I V) (store8x B I V) (store32x B I V)  [B + I*8 / B + I / B + I*4];
 *   leaf frame: (frame-enter N) ... (frame-leave)  (push rbp; mov rbp,rsp; sub rsp,N ; rbp-relative -N..-8);
 *   (alloca N D) scratch below the frame, address in D; (falls-into "next") continue into the next registered routine;
 *   (jump T) (jump-if CC T) (call T) (tail-call T) (label L) (entry "global-alias") (ret) (prologue N RAW) (epilogue)
 *   (epilogue-tail T) (reg local rN) (extern "name" gc|nogc|fatal) (raw (ir-op operand...));  T = "name" strings
 *   (if (CC A B) (then S...) [(else S...)]) (while (CC A B) S...) (loop S...) (break) (continue) (break-if (CC A B))
 * CC = eq ne ult uge ule ugt lt ge le gt ovf (jcc o).  (jump-r r fatal): unchecked noreturn indirect jump, allowed in a frame.  Registers: rax rcx rdx rbx rsp rbp rsi rdi r8..r15, heap-ptr=r12, heap-limit=r13.
 * WHAT THIS IS: an authoring discipline for TRUSTED compiler source, i.e. a lint that catches the classes of mistakes
 * found in review. It is NOT a security boundary and makes no claim against hostile input (its input is the
 * compiler's own runtime source), and it is not a verifier of the emitted machine code.
 * ENFORCED (each item has regression tests in xa-sys-selftest; nothing else is claimed):
 *  * shapes and operand ranges for every op, raw included: register operands 0..15, shift counts 0..63,
 *    displacements / compare / arithmetic immediates 32-bit, mov-ri constants in [-2^63, 2^64), no floats;
 *  * targets: every call/jump target is a known runtime ABI (xa-sys-abi-*, or an (extern ...) declared at the top
 *    level BEFORE its first use) or a label of this routine (labels must start with NAME. ; generated labels cannot
 *    be jumped to); unknown targets are rejected;
 *  * may-gc: a call/jump to a GC-capable routine (table, any rt_alloc* /rt_gc* /*_alloc* global name, extern gc, and
 *    every indirect call-r/jump-r unless written (... nogc), which is an ASSERTION nobody checks) is rejected unless
 *    the routine is marked (may-gc). The nogc/fatal ABI entries (tables, and the externs of every routine in
 *    xa-sys-ported-routines; xa-sys-fn-onto refuses unregistered routines) are machine-checked by xa-sys-selftest
 *    against the emitted runtime call graph, where call-r/jmp-r count as reaching the allocator. rt_fatal and
 *    rt_sb_unwind_cstr are axiomatic noreturn roots. NOT checked: that a (may-gc) routine spills and reloads its
 *    live pointers, and that caller-saved registers are not live across a call;
 *  * clobbers: a written callee-saved register (rbx rsp rbp r12-r15) must be listed in (clobbers ...) (caller-saved
 *    ones are rejected in the list). Implicit effects (mul/div/cqo write rax/rdx, syscall rax/rcx/r11, shifts read
 *    cl, div reads rdx:rax) are recorded but have NO effect on any check: implicit reads and writes are unchecked;
 *  * structured stack discipline: push/pop depth is tracked per path (unreachable paths do not contribute), pop
 *    needs a push, depth must be 0 at ret/external jumps/tail-calls/epilogues (local jumps and labels carry a recorded depth, all paths must agree), if arms and loop exits must agree and
 *    loop bodies must balance. rsp (and rbp in a prologued routine) may appear only as a destination, a memory base
 *    or a compare operand: copying or combining it into another register is rejected for EVERY op, stores with base
 *    rsp and lea of rsp are rejected. A routine that writes rsp directly needs (clobbers rsp) and is then on its own;
 *  * reachability: a statement after a terminator (ret/jump/tail-call/epilogue/epilogue-tail/jump-r/break/continue/
 *    call to a fatal routine) is rejected until the next label, and a routine whose end is reachable is rejected;
 *  * frames: (prologue N RAW) appears once at the top level (never inside if/while/loop, never after an (entry) or
 *    (frame-enter)); only straight-line FRAMELESS code may precede it (no label/entry, empty push stack, no jump/call/
 *    address-of a label of this routine, no write to a callee-saved register without (clobbers ...), no memory access
 *    through rbp, which would be the caller's frame); a jump to a machine-checked fatal ABI routine is allowed from
 *    inside a frame; (jump-r r fatal) is an UNCHECKED author assertion that every target never returns; N in 3..4096, RAW a multiple of 8
 *    (existing hand asm does not 16-byte align frames); rbp is never written; DIRECT rbp-relative accesses (sys and
 *    raw) must hit the local slots -40 .. -(8*(N+1)+RAW); ret and any jump/tail-call to a non-local target are
 *    rejected in a prologued routine (use (epilogue) / (epilogue-tail T), T outside the routine); the epilogue must
 *    be present, and code after it is unreachable. (frame-enter N) is the same discipline for the plain leaf frame
 *    (window -N .. -8, left by frame-leave); indexed accesses with an rbp base inside a frame are rejected, and the
 *    address (alloca N D) returns is NOT tracked. NOT checked: pointers derived with (lea rbp ..) and then moved or
 *    offset through another register;
 *  * labels: local labels start with NAME. , no duplicates, no NAME.L<digits>; entry aliases are global, unique and
 *    never after a prologue; a routine may not redefine a label already in ACC; routine names may not contain '.'.
 *    A collision with a label of a hand-written routine emitted LATER is detected only by the selftest (duplicate
 *    labels in the emitted runtime).
 * NOT checked: the PARAMS registers and (result r) are documentation plus local-name aliases (distinct registers
 * required); `raw` accepts only the same whitelist of straight-line ops as the statements; stack depth, memory
 * safety and machine-code correctness are otherwise the author's responsibility.
 * Generated labels are NAME.L<n> with a per-routine counter (deterministic).
 * Map Alien-S register names (rax..r15 plus heap-ptr=r12, heap-limit=r13) to hardware numbers 0..15.
 */
export function xaSysRegNum(nm: unknown): unknown {
  if (al_equal(nm, "rax")) {
    return 0n;
  } else if (al_equal(nm, "rcx")) {
    return 1n;
  } else if (al_equal(nm, "rdx")) {
    return 2n;
  } else if (al_equal(nm, "rbx")) {
    return 3n;
  } else if (al_equal(nm, "rsp")) {
    return 4n;
  } else if (al_equal(nm, "rbp")) {
    return 5n;
  } else if (al_equal(nm, "rsi")) {
    return 6n;
  } else if (al_equal(nm, "rdi")) {
    return 7n;
  } else if (al_equal(nm, "r8")) {
    return 8n;
  } else if (al_equal(nm, "r9")) {
    return 9n;
  } else if (al_equal(nm, "r10")) {
    return 10n;
  } else if (al_equal(nm, "r11")) {
    return 11n;
  } else if (al_equal(nm, "r12")) {
    return 12n;
  } else if (al_equal(nm, "r13")) {
    return 13n;
  } else if (al_equal(nm, "r14")) {
    return 14n;
  } else if (al_equal(nm, "r15")) {
    return 15n;
  } else if (al_equal(nm, "heap-ptr")) {
    return 12n;
  } else if (al_equal(nm, "heap-limit")) {
    return 13n;
  } else {
    return null;
  }
}

/** Convert a non-boolean symbol into its lowercased Alien-S identifier string, or nil otherwise. */
export function xaSysSymName(x: unknown): unknown {
  if ((symbolp(x) && (!(x === null)) && (!(al_eq(x, true))))) {
    return stringDowncase(String(x));
  } else {
    return null;
  }
}

/** Check that an Alien-S numeric literal is a non-float fixnum within the 63-bit signed range. */
export function xaSysIntP(v: unknown): unknown {
  return (
    numberp(v) &&
    (
      al_bool((!f64p(v))) &&
      (al_bool((v >= -4611686018427387904n)) && al_bool((v <= 4611686018427387903n)))
    )
  );
}

/** Validate that an Alien-S immediate or displacement fits in a signed 32-bit x86-64 encoding. */
export function xaSysI32P(v: unknown): unknown {
  return (al_truthy(xaSysIntP(v)) ? (al_bool((v >= -2147483648n)) && al_bool((v <= 2147483647n))) : null);
}

/** Validate that an Alien-S 64-bit shift count is an integer in 0..63. */
export function xaSysShiftP(v: unknown): unknown {
  return (al_truthy(xaSysIntP(v)) ? (al_bool((v >= 0n)) && al_bool((v <= 63n))) : null);
}

/** Validate that an integer register operand is a valid x86-64 GPR index 0..15. */
export function xaSysRegP(v: unknown): unknown {
  return (al_truthy(xaSysIntP(v)) ? (al_bool((v >= 0n)) && al_bool((v <= 15n))) : null);
}

/** Validate that an Alien-S 64-bit immediate fits in [-2^63, 2^64) and is not an f64. */
export function xaSysI64P(v: unknown): unknown {
  return (
    numberp(v) &&
    (
      al_bool((!f64p(v))) &&
      (
        al_bool((v >= (0n - (2147483648n * 4294967296n)))) &&
        al_bool((v < (4294967296n * 4294967296n)))
      )
    )
  );
}

/** Test whether a string begins with a given prefix without allocating slices when too short. */
export function xaSysPrefixP(str1: string, pfx: string): boolean {
  return (al_bool((al_len(str1) >= al_len(pfx))) && al_equal(al_sub(str1, 0n, al_len(pfx)), pfx));
}

/** Linear substring search used to classify Alien-S label names and allocator patterns. */
export function xaSysContainsLoop(str1: string, pat: string, i: bigint): boolean {
  if (((i + al_len(pat)) > al_len(str1))) {
    return null;
  } else if (al_equal(al_sub(str1, i, (i + al_len(pat))), pat)) {
    return true;
  } else {
    return xaSysContainsLoop(str1, pat, (i + 1n));
  }
}

/** Verify that a label suffix consists solely of ASCII decimal digits (for NAME.L<n> reservation). */
export function xaSysDigitsP(str1: string, i: bigint): boolean {
  if ((i >= al_len(str1))) {
    return true;
  } else if (((al_at(str1, i) >= 48n) && (al_at(str1, i) <= 57n))) {
    return xaSysDigitsP(str1, (i + 1n));
  } else {
    return null;
  }
}

/** Detect labels matching the compiler-reserved NAME.L<digits> pattern so user labels cannot collide. */
export function xaSysGenNameP(nm: string, pfx: string): boolean {
  return (
    al_truthy(xaSysPrefixP(nm, (pfx + ".L")))
      ? ((al_len(nm) > (al_len(pfx) + 2n)) ? xaSysDigitsP(nm, (al_len(pfx) + 2n)) : null)
      : null
  );
}

/** Look up a local register alias in the Alien-S parameter/reg association list. */
export function xaSysEnvFind(env: readonly unknown[], nm: string): unknown {
  if ((env === null)) {
    return null;
  } else if (al_equal(head(head(env)), nm)) {
    return nth(1n, head(env));
  } else {
    return xaSysEnvFind(tail(env), nm);
  }
}

/** Resolve an Alien-S register symbol through local aliases first, then hardware register names. */
export function xaSysRegOf(x: unknown, env: readonly unknown[]): unknown {
  const nm = xaSysSymName(x);
  if ((nm === null)) {
    return null;
  } else {
    const b = xaSysEnvFind(env, nm);
    if ((b === null)) {
      return xaSysRegNum(nm);
    } else {
      return b;
    }
  }
}

/** Linear membership test over Alien-S keyword, ABI, register, and label lists. */
export function xaSysMemq<A>(x: A, xs: readonly A[]): boolean {
  if ((xs === null)) {
    return null;
  } else if (al_equal(head(xs), x)) {
    return true;
  } else {
    return xaSysMemq(x, tail(xs));
  }
}

/** Tail-recursively reverse-append a prefix list onto a tail list for Alien-S state updates. */
export function xaSysRevapp<A>(acc: readonly A[], tail_2: readonly A[]): readonly A[] {
  if ((acc === null)) {
    return tail_2;
  } else {
    return xaSysRevapp(tail(acc), cons(head(acc), tail_2));
  }
}

/**
 * compile state: (steps ctr err env written may-gc loops used defined pro prefix clobbers externs epilogue
 *                 frame-bytes depth reachable nest window-top falls-into label-depth-table rbp-unframed-use)   [slots 0..21]
 * Slots added after the original layout are NAMED (never a bare literal, so two features cannot silently share one):
 * xa-sys-slot-falls = 19, xa-sys-slot-ldepth = 20, xa-sys-slot-rbpuse = 21 (set when memory is addressed through rbp with no frame yet); xa-sys-state-size is the length of the initial state in xa-sys-compile.
 * tests/alien_s_selftest.aln asserts the names are distinct, in range, and that no bare 19/20 slot index appears here.
 * Named index (19) of the falls-into target slot in the 22-element Alien-S compile state.
 */
export function xaSysSlotFalls(): unknown {
  return 19n;
}

/** Named index (20) of the local-label push-depth table in the Alien-S compile state. */
export function xaSysSlotLdepth(): unknown {
  return 20n;
}

/** Named index (21) recording unframed rbp memory reads so a later prologue rejects them. */
export function xaSysSlotRbpuse(): unknown {
  return 21n;
}

/** Named index (22) recording an explicit (caller-frame lo hi) window for frameless rbp stores. */
export function xaSysSlotCframe(): unknown {
  return 22n;
}

/** Expected tuple length (23) of the Alien-S compile state vector, verified by selftest. */
export function xaSysStateSize(): unknown {
  return 23n;
}

/** Tail-recursively rebuild the Alien-S compile state list with one slot replaced. */
export function xaSysStSetLoop(xs: unknown, i: unknown, v: unknown, k: unknown, acc: unknown): unknown {
  if (al_equal(k, i)) {
    return xaSysRevapp(acc, cons(v, tail(xs)));
  } else {
    return xaSysStSetLoop(tail(xs), i, v, (k + 1n), cons(head(xs), acc));
  }
}

/** Functionally update a single numbered slot in the immutable Alien-S compile state. */
export function xaSysStSet(st: unknown, i: unknown, v: unknown): unknown {
  return xaSysStSetLoop(st, i, v, 0n, null);
}

/** Record the first Alien-S lint/compile error in state slot 2 while preserving earlier errors. */
export function xaSysErr(st: unknown, msg: unknown): unknown {
  if ((nth(2n, st) === null)) {
    return xaSysStSet(st, 2n, msg);
  } else {
    return st;
  }
}

/** Prepend one lowered IR step or frame marker onto the Alien-S state's step list. */
export function xaSysEmit(st: unknown, step: unknown): unknown {
  return xaSysStSet(st, 0n, cons(step, nth(0n, st)));
}

/** Build a zero-operand numeric-opcode IR instruction list for Alien-S emission. */
export function xaSysOp0(mn: unknown): unknown {
  return [xaOpId(mn)];
}

/** Build a one-operand numeric-opcode IR instruction list for Alien-S emission. */
export function xaSysOp1(mn: unknown, a: unknown): unknown {
  return [xaOpId(mn), a];
}

/** Build a two-operand numeric-opcode IR instruction list for Alien-S emission. */
export function xaSysOp2(mn: unknown, a: unknown, b: unknown): unknown {
  return [xaOpId(mn), a, b];
}

/** Build a three-operand numeric-opcode IR instruction list for Alien-S emission. */
export function xaSysOp3(mn: unknown, a: unknown, b: unknown, c: unknown): unknown {
  return [xaOpId(mn), a, b, c];
}

/** Verify an Alien-S form is a proper nil-terminated list before inspecting its head or length. */
export function xaSysProperP(f: unknown): unknown {
  return xaAsmProperListP(f);
}

/** Extract the lowercased operator name of a well-formed Alien-S S-expression statement. */
export function xaSysHead(f: unknown): unknown {
  if ((pairp(f) && al_truthy(xaSysProperP(f)))) {
    return xaSysSymName(head(f));
  } else {
    return null;
  }
}

/** label operand: a string (build computed names with quasiquote/cat in the calling emitter), else nil */
export function xaSysLblOp(x: unknown): unknown {
  if (stringp(x)) {
    return x;
  } else {
    return null;
  }
}

/** Format a deterministic per-routine generated control-flow label NAME.L<n>. */
export function xaSysGenLabel(st: unknown, n: unknown): unknown {
  return (nth(10n, st) + ".L" + String(n));
}

/**
 * ---- known routine ABIs ----
 * "gc" = may allocate / collect; "nogc" = never reaches rt_alloc/rt_gc; "fatal" = never returns to its caller
 * (error exit). Every nogc and fatal entry is machine-checked against the emitted runtime by xa-sys-selftest;
 * the two roots are axioms (rt_fatal prints and exit_group(1)s or unwinds to a catch frame; rt_sb_unwind_cstr
 * restores the sandbox host context). A routine may also declare (extern "x" nogc|fatal|gc) in its own body: the
 * selftest verifies the registered routines' nogc/fatal externs the same way.
 * Return the built-in table of runtime routines known to allocate or trigger GC.
 */
export function xaSysAbiGcNames(): unknown {
  return [
    "rt_alloc",
    "rt_alloc_big",
    "rt_alloc_cell",
    "rt_alloc_clo",
    "rt_alloc_large",
    "rt_alloc_retry",
    "rt_alloc_slow",
    "rt_gc",
    "rt_gc_copy",
    "rt_gc_chkmin",
    "rt_gc_major",
    "rt_gc_msz",
    "rt_b_cons",
    "rt_cons_slow"
  ];
}

/** Return the built-in table of runtime helpers machine-checked to never reach GC. */
export function xaSysAbiNogcNames(): unknown {
  return [
    "rt_b_car",
    "rt_b_cdr",
    "rt_b_cadr",
    "rt_b_cddr",
    "rt_b_caar",
    "rt_b_cdar",
    "rt_ret_nil",
    "rt_ret_t"
  ];
}

/** Return the axiomatic noreturn fatal error roots (rt_fatal and rt_sb_unwind_cstr). */
export function xaSysAbiFatalRoots(): unknown {
  return ["rt_fatal", "rt_sb_unwind_cstr"];
}

/** Return built-in error helper routines machine-checked to never return to callers. */
export function xaSysAbiFatalHelpers(): unknown {
  return [
    "rt_err_pair",
    "rt_sandbox_fuel_err",
    "rt_bytes_notstr",
    "rt_prim_oob",
    "rt_io_err",
    "rt_os_notstr",
    "rt_sandbox_mem_err",
    "rt_ux_notnum"
  ];
}

/** Heuristically classify any rt_alloc*, rt_gc*, or *_alloc* runtime label as GC-capable. */
export function xaSysGcByNameP(nm: unknown): unknown {
  return al_or(
    xaSysPrefixP(nm, "rt_alloc"),
    () => al_or(xaSysPrefixP(nm, "rt_gc"), () => xaSysContainsLoop(nm, "_alloc", 0n))
  );
}

/** Look up a routine's static GC/nogc/fatal ABI classification from the built-in tables. */
export function xaSysAbiStatic(nm: unknown): unknown {
  if (al_truthy(xaSysMemq(nm, xaSysAbiGcNames()))) {
    return "gc";
  } else if (al_truthy(xaSysMemq(nm, xaSysAbiFatalRoots()))) {
    return "fatal";
  } else if (al_truthy(xaSysGcByNameP(nm))) {
    return "gc";
  } else if (al_truthy(xaSysMemq(nm, xaSysAbiNogcNames()))) {
    return "nogc";
  } else if (al_truthy(xaSysMemq(nm, xaSysAbiFatalHelpers()))) {
    return "fatal";
  } else {
    return null;
  }
}

/** Look up a routine's ABI classification from per-routine (extern ...) declarations. */
export function xaSysAbiExtern(nm: unknown, xs: unknown): unknown {
  if ((xs === null)) {
    return null;
  } else if (al_equal(head(head(xs)), nm)) {
    return nth(1n, head(xs));
  } else {
    return xaSysAbiExtern(nm, tail(xs));
  }
}

/** Resolve a target label's effective ABI class (static tables first, then local externs). */
export function xaSysAbiOf(nm: unknown, st: unknown): unknown {
  const g = xaSysAbiStatic(nm);
  if ((g === null)) {
    return xaSysAbiExtern(nm, nth(12n, st));
  } else {
    return g;
  }
}

/** Reject calls or jumps to GC-capable routines unless the enclosing Alien-S routine declares (may-gc). */
export function xaSysCheckGc(st: unknown, g: unknown, what: unknown): unknown {
  if ((al_equal(g, "gc") && (nth(5n, st) === null))) {
    return xaSysErr(st, ("call to GC-capable routine " + what + " from a routine not marked (may-gc)"));
  } else {
    return st;
  }
}

/** Test whether a label string belongs to the current Alien-S routine (prefixed with NAME.). */
export function xaSysLocalP(x: unknown, st: unknown): unknown {
  return xaSysPrefixP(x, (nth(10n, st) + "."));
}

/** register a call/jump target (local labels are never classified by name) */
export function xaSysTargetSt(x: unknown, st: unknown): unknown {
  if ((!stringp(x))) {
    return xaSysErr(st, "bad call/jump target");
  } else if (al_truthy(xaSysLocalP(x, st))) {
    return xaSysStSet(st, 7n, cons(x, nth(7n, st)));
  } else {
    const g = xaSysAbiOf(x, st);
    if ((g === null)) {
      return xaSysStSet(st, 7n, cons(x, nth(7n, st)));
    } else {
      return xaSysCheckGc(st, g, x);
    }
  }
}

/** Validate and return a call/jump target operand string for Alien-S emission. */
export function xaSysTargetOp(x: unknown): unknown {
  return xaSysLblOp(x);
}

/**
 * ---- condition codes ----
 * Translate an Alien-S condition keyword (eq/ult/lt/ovf/...) to the x86-64 IR condition code.
 */
export function xaSysCc(nm: unknown): unknown {
  if (al_equal(nm, "eq")) {
    return "e";
  } else if (al_equal(nm, "ne")) {
    return "ne";
  } else if (al_equal(nm, "ult")) {
    return "b";
  } else if (al_equal(nm, "uge")) {
    return "ae";
  } else if (al_equal(nm, "ule")) {
    return "be";
  } else if (al_equal(nm, "ugt")) {
    return "a";
  } else if (al_equal(nm, "lt")) {
    return "l";
  } else if (al_equal(nm, "ge")) {
    return "ge";
  } else if (al_equal(nm, "le")) {
    return "le";
  } else if (al_equal(nm, "gt")) {
    return "g";
  } else if (al_equal(nm, "ovf")) {
    return "o";
  } else {
    return null;
  }
}

/** Translate an Alien-S condition keyword to its negated x86-64 IR condition code for branch inversion. */
export function xaSysCcInv(nm: unknown): unknown {
  if (al_equal(nm, "eq")) {
    return "ne";
  } else if (al_equal(nm, "ne")) {
    return "e";
  } else if (al_equal(nm, "ult")) {
    return "ae";
  } else if (al_equal(nm, "uge")) {
    return "b";
  } else if (al_equal(nm, "ule")) {
    return "a";
  } else if (al_equal(nm, "ugt")) {
    return "be";
  } else if (al_equal(nm, "lt")) {
    return "ge";
  } else if (al_equal(nm, "ge")) {
    return "l";
  } else if (al_equal(nm, "le")) {
    return "g";
  } else if (al_equal(nm, "gt")) {
    return "le";
  } else if (al_equal(nm, "ovf")) {
    return "no";
  } else {
    return null;
  }
}

/** Validate that a raw condition-code string is one of the 14 supported x86-64 Jcc/CMOVcc codes. */
export function xaSysCcRawP(c: unknown): unknown {
  return xaSysMemq(c, ["o", "no", "b", "ae", "e", "ne", "be", "a", "s", "ns", "l", "ge", "le", "g"]);
}

/**
 * ---- the single checked instruction emitter (statements and raw both go through it) ----
 * operand roles: r register, i 32-bit imm, I 64-bit imm, d 32-bit displacement, s shift 0..63, t 32-bit tls offset,
 * l label string, c condition-code string
 */
export function xaSysSpec(mn: unknown): unknown {
  if (al_equal(mn, "mov-rr")) {
    return "rr";
  } else if (al_equal(mn, "mov-ri")) {
    return "rI";
  } else if (al_equal(mn, "mov-rm")) {
    return "rrd";
  } else if (al_equal(mn, "mov-mr")) {
    return "rdr";
  } else if (al_equal(mn, "mov-mr8")) {
    return "rdr";
  } else if (al_equal(mn, "movzx-rm8")) {
    return "rrd";
  } else if (al_equal(mn, "lea-rm")) {
    return "rrd";
  } else if (al_equal(mn, "lea-rip")) {
    return "rl";
  } else if (al_equal(mn, "mov-rrip")) {
    return "rl";
  } else if (al_equal(mn, "mov-rgs")) {
    return "rt";
  } else if (al_equal(mn, "mov-gsr")) {
    return "tr";
  } else if (al_equal(mn, "mov-rm32")) {
    return "rrd";
  } else if (al_equal(mn, "mov-mr32")) {
    return "rdr";
  } else if (al_truthy(xaSysMemq(mn, ["lock-xadd-mr", "lock-xchg-mr", "lock-cmpxchg-mr"]))) {
    return "rdr";
  } else if (al_equal(mn, "ror-ri32")) {
    return "rk";
  } else if (al_equal(mn, "bswap32")) {
    return "r";
  } else if (al_truthy(xaSysMemq(mn, ["mov-rx64", "mov-xr64", "movzx-rx8", "mov-xr8", "mov-rx32", "mov-xr32"]))) {
    return "rrr";
  } else {
    return xaSysSpec2(mn);
  }
}

/** Return the operand-role format string for ALU, shift, unary, and zero-operand Alien-S ops. */
export function xaSysSpec2(mn: unknown): unknown {
  if (al_truthy(xaSysMemq(mn, ["add-ri", "sub-ri", "and-ri", "or-ri", "xor-ri", "cmp-ri", "test-ri"]))) {
    return "ri";
  } else if (al_truthy(xaSysMemq(mn, [
    "add-rr",
    "sub-rr",
    "and-rr",
    "or-rr",
    "xor-rr",
    "cmp-rr",
    "test-rr",
    "imul-rr",
    "mov-rr32",
    "popcnt-rr",
    "bsf-rr",
    "bsr-rr",
    "adc-rr",
    "sbb-rr"
  ]))) {
    return "rr";
  } else if (al_truthy(xaSysMemq(mn, ["shl-ri", "shr-ri", "sar-ri"]))) {
    return "rs";
  } else if (al_equal(mn, "imul-rri")) {
    return "rri";
  } else if (al_equal(mn, "cmovcc")) {
    return "crr";
  } else if (al_truthy(xaSysMemq(mn, [
    "neg-r",
    "not-r",
    "push",
    "pop",
    "shl-rcl",
    "shr-rcl",
    "sar-rcl",
    "mul-r",
    "imul-r",
    "div-r",
    "idiv-r",
    "call-r",
    "jmp-r"
  ]))) {
    return "r";
  } else if (al_truthy(xaSysMemq(mn, ["cqo", "syscall", "rep-movsb"]))) {
    return "";
  } else {
    return null;
  }
}

/** Validate one lowered operand against its single-character role code (r/i/I/d/s/k/t/l/c). */
export function xaSysArgBad(c: unknown, a: unknown): unknown {
  if (al_equal(c, "r")) {
    return al_bool((!al_truthy(xaSysRegP(a))));
  } else if (al_equal(c, "i")) {
    return al_bool((!al_truthy(xaSysI32P(a))));
  } else if (al_equal(c, "I")) {
    return al_bool((!al_truthy(xaSysI64P(a))));
  } else if (al_equal(c, "d")) {
    return al_bool((!al_truthy(xaSysI32P(a))));
  } else if (al_equal(c, "s")) {
    return al_bool((!al_truthy(xaSysShiftP(a))));
  } else if (al_equal(c, "k")) {
    return al_bool((!(al_truthy(xaSysShiftP(a)) && (a <= 31n))));
  } else if (al_equal(c, "t")) {
    return al_bool((!al_truthy(xaSysI32P(a))));
  } else if (al_equal(c, "l")) {
    return al_bool((!stringp(a)));
  } else if (al_equal(c, "c")) {
    return al_bool((!(stringp(a) && al_truthy(xaSysCcRawP(a)))));
  } else {
    return true;
  }
}

/** Scan lowered operands against an op's spec string, returning the first failing index or nil. */
export function xaSysArgsBadAt(spec: unknown, args: unknown, i: unknown): unknown {
  if ((args === null)) {
    if (al_equal(i, al_len(spec))) {
      return null;
    } else {
      return i;
    }
  } else if ((i >= al_len(spec))) {
    return i;
  } else if (al_truthy(xaSysArgBad(al_sub(spec, i, (i + 1n)), head(args)))) {
    return i;
  } else {
    return xaSysArgsBadAt(spec, tail(args), (i + 1n));
  }
}

/** write class: which registers an op writes */
export function xaSysFirstWriteOps(): unknown {
  return [
    "mov-rr",
    "mov-ri",
    "mov-rm",
    "movzx-rm8",
    "lea-rm",
    "lea-rip",
    "mov-rrip",
    "mov-rgs",
    "add-ri",
    "add-rr",
    "sub-ri",
    "sub-rr",
    "and-ri",
    "and-rr",
    "or-ri",
    "or-rr",
    "xor-ri",
    "xor-rr",
    "shl-ri",
    "shr-ri",
    "sar-ri",
    "imul-rr",
    "imul-rri",
    "neg-r",
    "not-r",
    "pop",
    "shl-rcl",
    "shr-rcl",
    "sar-rcl",
    "mov-rr32",
    "popcnt-rr",
    "bsf-rr",
    "bsr-rr",
    "mov-rx64",
    "movzx-rx8",
    "mov-rx32",
    "mov-rm32",
    "ror-ri32",
    "bswap32",
    "adc-rr",
    "sbb-rr"
  ];
}

/** Return the list of hardware register indices (explicit and implicit) modified by an IR instruction. */
export function xaSysWrites(mn: unknown, args: unknown): unknown {
  if (al_truthy(xaSysMemq(mn, xaSysFirstWriteOps()))) {
    return [head(args)];
  } else if (al_equal(mn, "cmovcc")) {
    return [nth(1n, args)];
  } else if (al_truthy(xaSysMemq(mn, ["lock-xadd-mr", "lock-xchg-mr"]))) {
    return [nth(2n, args)];
  } else if (al_equal(mn, "lock-cmpxchg-mr")) {
    return [0n];
  } else if (al_truthy(xaSysMemq(mn, ["mul-r", "imul-r", "div-r", "idiv-r"]))) {
    return [0n, 2n];
  } else if (al_equal(mn, "cqo")) {
    return [2n];
  } else if (al_equal(mn, "rep-movsb")) {
    return [1n, 6n, 7n];
  } else if (al_equal(mn, "syscall")) {
    return [0n, 1n, 11n];
  } else {
    return null;
  }
}

/** Mark every register in a write list as modified in the Alien-S compile state. */
export function xaSysWrittenAll(st: unknown, rs: unknown): unknown {
  if ((rs === null)) {
    return st;
  } else {
    return xaSysWrittenAll(xaSysWritten(st, head(rs)), tail(rs));
  }
}

/** Record a modified register and reject writes to rbp once a prologue/frame is active. */
export function xaSysWritten(st: unknown, r: unknown): unknown {
  if ((al_equal(r, 5n) && al_truthy(nth(9n, st)))) {
    return xaSysErr(st, "writes rbp inside a routine with a prologue (the frame pointer is fixed)");
  } else if (al_truthy(xaSysMemq(r, nth(4n, st)))) {
    return st;
  } else {
    return xaSysStSet(st, 4n, cons(r, nth(4n, st)));
  }
}

/** memory roles: (base-index off-index kind) */
export function xaSysMemrole(mn: unknown): unknown {
  if (al_equal(mn, "mov-rm")) {
    return [1n, 2n, "load"];
  } else if (al_equal(mn, "movzx-rm8")) {
    return [1n, 2n, "load"];
  } else if (al_equal(mn, "mov-mr")) {
    return [0n, 1n, "store"];
  } else if (al_equal(mn, "mov-mr8")) {
    return [0n, 1n, "store"];
  } else if (al_equal(mn, "lea-rm")) {
    return [1n, 2n, "lea"];
  } else if (al_equal(mn, "mov-rm32")) {
    return [1n, 2n, "load"];
  } else if (al_equal(mn, "mov-mr32")) {
    return [0n, 1n, "store"];
  } else if (al_truthy(xaSysMemq(mn, ["lock-xadd-mr", "lock-xchg-mr", "lock-cmpxchg-mr"]))) {
    return [0n, 1n, "store"];
  } else if (al_equal(mn, "mov-rx64")) {
    return [1n, null, "load"];
  } else if (al_equal(mn, "movzx-rx8")) {
    return [1n, null, "load"];
  } else if (al_equal(mn, "mov-xr64")) {
    return [0n, null, "store"];
  } else if (al_equal(mn, "mov-xr8")) {
    return [0n, null, "store"];
  } else if (al_equal(mn, "mov-rx32")) {
    return [1n, null, "load"];
  } else if (al_equal(mn, "mov-xr32")) {
    return [0n, null, "store"];
  } else {
    return null;
  }
}

/**
 * index of a register operand whose VALUE is copied into another register / pushed
 * Enforce Alien-S memory safety rules: forbid rsp stores/lea, frameless rbp stores/lea (unless caller-frame bounded), and out-of-window or indexed rbp accesses.
 */
export function xaSysMemErr(what: unknown, mn: unknown, args: unknown, st: unknown): unknown {
  const r = xaSysMemrole(mn);
  if ((r === null)) {
    return null;
  } else {
    const b = nth(nth(0n, r), args);
    const off = ((nth(1n, r) === null) ? null : nth(nth(1n, r), args));
    const k = nth(2n, r);
    if ((al_equal(b, 4n) && al_equal(k, "store"))) {
      return (what + ": stores through rsp are rejected (the return address lives there)");
    } else if ((al_equal(b, 4n) && al_equal(k, "lea"))) {
      return (what + ": lea of rsp is rejected (stack aliasing)");
    } else if ((al_equal(b, 5n) && (nth(9n, st) === null) && (al_equal(k, "store") || al_equal(k, "lea")))) {
      const cf = nth(xaSysSlotCframe(), st);
      if ((cf === null)) {
        return (what + (
          al_equal(k, "lea")
            ? ": lea through rbp in a frameless routine is rejected (use prologue, frame-enter, or caller-frame)"
            : ": stores through rbp in a frameless routine are rejected (use prologue, frame-enter, or caller-frame)"
        ));
      } else if ((off === null)) {
        return (what + ": an indexed store with an rbp base in a frameless routine cannot be window-checked (rejected)");
      } else if ((!((off >= head(cf)) && (off <= tail(cf))))) {
        return (what + (
          al_equal(k, "lea")
            ? ": rbp lea offset outside the declared caller-frame window"
            : ": rbp store offset outside the declared caller-frame window"
        ));
      } else {
        return null;
      }
    } else if ((al_equal(b, 5n) && al_truthy(nth(9n, st)) && (off === null))) {
      return (what + ": an indexed access with an rbp base inside a frame cannot be window-checked (rejected)");
    } else if ((al_equal(b, 5n) &&
      al_truthy(nth(9n, st)) &&
      (!((off <= nth(18n, st)) && (off >= (0n - nth(14n, st))))))) {
      return (what + ": rbp offset outside the prologue's local slots (-40 .. -frame)");
    } else {
      return null;
    }
  }
}

/** a memory operand based on rbp while no frame exists addresses the CALLER's frame: remember it (a later prologue rejects it) */
export function xaSysNoteRbp(mn: unknown, args: unknown, st: unknown): unknown {
  const r = xaSysMemrole(mn);
  if (((!(r === null)) && al_equal(nth(nth(0n, r), args), 5n) && (nth(9n, st) === null))) {
    return xaSysStSet(st, xaSysSlotRbpuse(), true);
  } else {
    return st;
  }
}

/** operand index that is the destination register of OP (nil: none; implicit destinations are not operands) */
export function xaSysDestIdx(mn: unknown): unknown {
  if (al_truthy(xaSysMemq(mn, xaSysFirstWriteOps()))) {
    return 0n;
  } else if (al_equal(mn, "cmovcc")) {
    return 1n;
  } else {
    return null;
  }
}

/** Recognize flag-only compare/test ops whose register reads do not copy rsp/rbp values. */
export function xaSysCompareOpP(mn: unknown): unknown {
  return xaSysMemq(mn, ["cmp-ri", "cmp-rr", "test-ri", "test-rr"]);
}

/**
 * STRUCTURAL rule: rsp and rbp may appear as a register operand only as the destination,
 * as a memory base (the memory checks above then apply), in a compare, or (for frameless rbp) in push;
 * every other read is rejected so no op can copy or combine it into another register.
 */
export function xaSysCopyScan(spec: unknown, args: unknown, i: unknown, mn: unknown, st: unknown): unknown {
  if ((args === null)) {
    return null;
  } else if ((al_equal(al_sub(spec, i, (i + 1n)), "r") &&
    (al_equal(head(args), 4n) ||
      (al_equal(head(args), 5n) && (al_truthy(nth(9n, st)) || (!(al_equal(mn, "push")))))) &&
    (!(al_equal(i, xaSysDestIdx(mn)))) &&
    (!(al_truthy(xaSysMemrole(mn)) && al_equal(i, nth(0n, xaSysMemrole(mn))))) &&
    (!al_truthy(xaSysCompareOpP(mn))))) {
    return true;
  } else {
    return xaSysCopyScan(spec, tail(args), (i + 1n), mn, st);
  }
}

/** Return an error message if an instruction leaks rsp (or framed rbp) into another register. */
export function xaSysCopyErr(what: unknown, mn: unknown, args: unknown, st: unknown): unknown {
  if (al_truthy(xaSysCopyScan(xaSysSpec(mn), args, 0n, mn, st))) {
    return (what + ": copying rsp (or rbp in a prologued routine) into another register is rejected");
  } else {
    return null;
  }
}

/** Update the tracked push/pop stack depth for push/pop ops and reject stack underflow. */
export function xaSysDepthSt(mn: unknown, st: unknown): unknown {
  if (al_equal(mn, "push")) {
    return xaSysStSet(st, 15n, (nth(15n, st) + 1n));
  } else if (al_equal(mn, "pop")) {
    if ((nth(15n, st) <= 0n)) {
      return xaSysErr(st, "pop without a matching push");
    } else {
      return xaSysStSet(st, 15n, (nth(15n, st) - 1n));
    }
  } else {
    return st;
  }
}

/** Single checked Alien-S instruction gateway enforcing spec, ranges, memory, copy, write, and push rules. */
export function xaSysEmitOp(what: unknown, mn: unknown, args: unknown, st: unknown): unknown {
  const spec = xaSysSpec(mn);
  const bad = ((spec === null) ? null : xaSysArgsBadAt(spec, args, 0n));
  if ((spec === null)) {
    return xaSysErr(st, (what + ": op " + mn + " is not supported"));
  } else if ((!(bad === null))) {
    return xaSysErr(st, (what + ": operand " + String(bad) + " of " + mn + " is missing, out of range or has the wrong type"));
  } else if ((!(xaSysMemErr(what, mn, args, st) === null))) {
    return xaSysErr(st, xaSysMemErr(what, mn, args, st));
  } else if ((!(xaSysCopyErr(what, mn, args, st) === null))) {
    return xaSysErr(st, xaSysCopyErr(what, mn, args, st));
  } else {
    return xaSysEmit(xaSysDepthSt(mn, xaSysWrittenAll(xaSysNoteRbp(mn, args, st), xaSysWrites(mn, args))), cons(xaOpId(mn), args));
  }
}

/**
 * ---- statements ----
 * Verify that the tracked push/pop stack depth is zero before a frame exit or external transfer.
 */
export function xaSysNeedDepth0(st: unknown, what: unknown): unknown {
  if (al_equal(nth(15n, st), 0n)) {
    return null;
  } else {
    return xaSysErr(st, (what + ": needs an empty push stack (control flow must not depend on stack contents)"));
  }
}

/** Resolve a register or local-alias token against the current Alien-S state environment. */
export function xaSysR(x: unknown, st: unknown): unknown {
  return xaSysRegOf(x, nth(3n, st));
}

/** Lower (set D (load64|load32|load8|lea P OFF)) with 32-bit displacement validation. */
export function xaSysHSetMem(d: unknown, mn: unknown, e: unknown, st: unknown): unknown {
  const p = xaSysR(nth(1n, e), st);
  const off = nth(2n, e);
  if ((al_equal(xaListLen(e), 3n) && (!(p === null)) && numberp(off))) {
    if (al_truthy(xaSysI32P(off))) {
      return xaSysEmitOp(xaSysHead(e), mn, [d, p, off], st);
    } else {
      return xaSysErr(st, (xaSysHead(e) + ": displacement is not a 32-bit integer"));
    }
  } else {
    return xaSysErr(st, (xaSysHead(e) + ": expected (" + xaSysHead(e) + " <reg> <int offset>)"));
  }
}

/** Lower indexed memory loads (load64x/load32x/load8x) into scaled SIB IR instructions. */
export function xaSysHSetIdx(d: unknown, mn: unknown, e: unknown, st: unknown): unknown {
  const b = xaSysR(nth(1n, e), st);
  const i = xaSysR(nth(2n, e), st);
  if ((al_equal(xaListLen(e), 3n) && (!(b === null)) && (!(i === null)))) {
    return xaSysEmitOp(xaSysHead(e), mn, [d, b, i], st);
  } else {
    return xaSysErr(st, (xaSysHead(e) + ": expected (" + xaSysHead(e) + " <base reg> <index reg>)"));
  }
}

/** Lower RIP-relative symbol address/value loads (sym/sym-val) into lea-rip or mov-rrip. */
export function xaSysHSetLbl(d: unknown, mn: unknown, e: unknown, st: unknown): unknown {
  const l = xaSysLblOp(nth(1n, e));
  if ((al_equal(xaListLen(e), 2n) && (!(l === null)))) {
    return xaSysEmitOp(xaSysHead(e), mn, [d, l], st);
  } else {
    return xaSysErr(st, (xaSysHead(e) + ": expected a label"));
  }
}

/** Dispatch compound RHS expressions of (set D ...) covering loads, lea, RIP symbols, and TLS. */
export function xaSysHSetPair(d: unknown, e: unknown, st: unknown): unknown {
  const h = xaSysHead(e);
  if (al_equal(h, "load64")) {
    return xaSysHSetMem(d, "mov-rm", e, st);
  } else if (al_equal(h, "load8")) {
    return xaSysHSetMem(d, "movzx-rm8", e, st);
  } else if (al_equal(h, "lea")) {
    return xaSysHSetMem(d, "lea-rm", e, st);
  } else if (al_equal(h, "load64x")) {
    return xaSysHSetIdx(d, "mov-rx64", e, st);
  } else if (al_equal(h, "load8x")) {
    return xaSysHSetIdx(d, "movzx-rx8", e, st);
  } else if (al_equal(h, "load32x")) {
    return xaSysHSetIdx(d, "mov-rx32", e, st);
  } else if (al_equal(h, "sym")) {
    return xaSysHSetLbl(d, "lea-rip", e, st);
  } else if (al_equal(h, "sym-val")) {
    return xaSysHSetLbl(d, "mov-rrip", e, st);
  } else if ((al_equal(h, "tls") && al_equal(xaListLen(e), 2n) && al_truthy(xaSysI32P(nth(1n, e))))) {
    return xaSysEmitOp("tls", "mov-rgs", [d, nth(1n, e)], st);
  } else if (al_equal(h, "tls")) {
    return xaSysErr(st, "tls: expected (tls <32-bit integer offset>)");
  } else if (al_equal(h, "load32")) {
    return xaSysHSetMem(d, "mov-rm32", e, st);
  } else {
    return xaSysErr(st, "set: unknown expression op");
  }
}

/** Lower the RHS of (set D E) across 64-bit immediates, compound memory/TLS ops, and registers. */
export function xaSysHSetExpr(d: unknown, e: unknown, st: unknown): unknown {
  if ((numberp(e) || f64p(e))) {
    if (al_truthy(xaSysI64P(e))) {
      return xaSysEmitOp("set", "mov-ri", [d, e], st);
    } else {
      return xaSysErr(st, "set: immediate must be an integer in [-2^63, 2^64)");
    }
  } else if (pairp(e)) {
    return xaSysHSetPair(d, e, st);
  } else {
    const s = xaSysR(e, st);
    if ((s === null)) {
      return xaSysErr(st, "set: bad register name");
    } else {
      return xaSysEmitOp("set", "mov-rr", [d, s], st);
    }
  }
}

/** Validate and lower an Alien-S (set <reg> <expr>) assignment statement. */
export function xaSysHSet(f: unknown, st: unknown): unknown {
  const d = xaSysR(nth(1n, f), st);
  if ((!(al_equal(xaListLen(f), 3n)))) {
    return xaSysErr(st, "set: expected (set <reg> <expr>)");
  } else if ((d === null)) {
    return xaSysErr(st, "set: bad register name");
  } else {
    return xaSysHSetExpr(d, nth(2n, f), st);
  }
}

/** Validate and lower base+disp32 stores and LOCK atomic memory updates (store64/32/8, lock-*). */
export function xaSysHStore(mn: unknown, f: unknown, st: unknown): unknown {
  const p = xaSysR(nth(1n, f), st);
  const v = xaSysR(nth(3n, f), st);
  if ((!(al_equal(xaListLen(f), 4n) && (!(p === null)) && numberp(nth(2n, f)) && (!(v === null))))) {
    return xaSysErr(st, (xaSysHead(f) + ": expected (" + xaSysHead(f) + " <reg> <int offset> <reg>)"));
  } else if ((!(al_truthy(xaSysI32P(nth(2n, f)))))) {
    return xaSysErr(st, (xaSysHead(f) + ": displacement is not a 32-bit integer"));
  } else {
    return xaSysEmitOp(xaSysHead(f), mn, [p, nth(2n, f), v], st);
  }
}

/** Validate and lower indexed stores (store64x/store32x/store8x) using base and index registers. */
export function xaSysHStoreIdx(mn: unknown, f: unknown, st: unknown): unknown {
  const b = xaSysR(nth(1n, f), st);
  const i = xaSysR(nth(2n, f), st);
  const v = xaSysR(nth(3n, f), st);
  if ((al_equal(xaListLen(f), 4n) && (!(b === null)) && (!(i === null)) && (!(v === null)))) {
    return xaSysEmitOp(xaSysHead(f), mn, [b, i, v], st);
  } else {
    return xaSysErr(st, (xaSysHead(f) + ": expected (" + xaSysHead(f) + " <base reg> <index reg> <reg>)"));
  }
}

/** Validate and lower a GS-segment TLS store (tls-store <disp32> <reg>). */
export function xaSysHTlsStore(f: unknown, st: unknown): unknown {
  const v = xaSysR(nth(2n, f), st);
  if ((al_equal(xaListLen(f), 3n) && al_truthy(xaSysI32P(nth(1n, f))) && (!(v === null)))) {
    return xaSysEmitOp("tls-store", "mov-gsr", [nth(1n, f), v], st);
  } else {
    return xaSysErr(st, "tls-store: expected (tls-store <32-bit integer offset> <reg>)");
  }
}

/** two-operand arithmetic / compare (A op= X) with a register or immediate X */
export function xaSysHArith(mnRr: unknown, mnRi: unknown, write: unknown, f: unknown, st: unknown): unknown {
  const d = xaSysR(nth(1n, f), st);
  const x = nth(2n, f);
  const rx = xaSysR(x, st);
  const what = mnRr;
  if (((!(al_equal(xaListLen(f), 3n))) || (d === null))) {
    return xaSysErr(st, (xaSysHead(f) + ": expected (" + xaSysHead(f) + " <reg> <reg|int>) with a valid register"));
  } else if (numberp(x)) {
    if (al_truthy(xaSysI32P(x))) {
      return xaSysEmitOp(what, mnRi, [d, x], st);
    } else {
      return xaSysErr(st, (what + ": immediate is not a 32-bit integer"));
    }
  } else if ((rx === null)) {
    return xaSysErr(st, (what + ": bad register name"));
  } else {
    return xaSysEmitOp(what, mnRr, [d, rx], st);
  }
}

/** Validate and lower constant-count 64-bit shift statements (shl/shr/sar) with shift in 0..63. */
export function xaSysHShift(mn: unknown, f: unknown, st: unknown): unknown {
  const d = xaSysR(nth(1n, f), st);
  if ((!(al_equal(xaListLen(f), 3n) && (!(d === null))))) {
    return xaSysErr(st, (xaSysHead(f) + ": expected (" + xaSysHead(f) + " <reg> <int 0..63>)"));
  } else if ((!(al_truthy(xaSysShiftP(nth(2n, f)))))) {
    return xaSysErr(st, (xaSysHead(f) + ": shift count must be an integer in 0..63"));
  } else {
    return xaSysEmitOp(xaSysHead(f), mn, [d, nth(2n, f)], st);
  }
}

/** Validate and lower 32-bit immediate rotate-right (ror32) with count in 0..31. */
export function xaSysHRor32(f: unknown, st: unknown): unknown {
  const d = xaSysR(nth(1n, f), st);
  if ((!(al_equal(xaListLen(f), 3n) && (!(d === null))))) {
    return xaSysErr(st, "ror32: expected (ror32 <reg> <int 0..31>)");
  } else if ((!(al_truthy(xaSysShiftP(nth(2n, f))) && (nth(2n, f) <= 31n)))) {
    return xaSysErr(st, "ror32: rotate count must be an integer in 0..31");
  } else {
    return xaSysEmitOp("ror32", "ror-ri32", [d, nth(2n, f)], st);
  }
}

/** Validate and lower two-operand signed multiply into imul-rr or imul-rri (D = D * imm32). */
export function xaSysHMul(f: unknown, st: unknown): unknown {
  const d = xaSysR(nth(1n, f), st);
  const x = nth(2n, f);
  const rx = xaSysR(x, st);
  if (((!(al_equal(xaListLen(f), 3n))) || (d === null))) {
    return xaSysErr(st, "mul: expected (mul <reg> <reg|int>)");
  } else if ((numberp(x) && (!al_truthy(xaSysI32P(x))))) {
    return xaSysErr(st, "mul: immediate is not a 32-bit integer");
  } else if (numberp(x)) {
    return xaSysEmitOp("mul", "imul-rri", [d, d, x], st);
  } else if ((rx === null)) {
    return xaSysErr(st, "mul: bad register name");
  } else {
    return xaSysEmitOp("mul", "imul-rr", [d, rx], st);
  }
}

/** (mul3 D S IMM): D = S * IMM (imul r64, r/m64, imm32) */
export function xaSysHMul3(f: unknown, st: unknown): unknown {
  const d = xaSysR(nth(1n, f), st);
  const sr = xaSysR(nth(2n, f), st);
  const x = nth(3n, f);
  if ((al_equal(xaListLen(f), 4n) && (!(d === null)) && (!(sr === null)) && al_truthy(xaSysI32P(x)))) {
    return xaSysEmitOp("mul3", "imul-rri", [d, sr, x], st);
  } else {
    return xaSysErr(st, "mul3: expected (mul3 <reg> <reg> <32-bit integer>)");
  }
}

/** one-register statements: (neg r) (not r) (shl-cl r) ... (mul-wide r) (div r) */
export function xaSysHReg1(mn: unknown, f: unknown, st: unknown): unknown {
  const r = xaSysR(nth(1n, f), st);
  if ((al_equal(xaListLen(f), 2n) && (!(r === null)))) {
    return xaSysEmitOp(xaSysHead(f), mn, [r], st);
  } else {
    return xaSysErr(st, (xaSysHead(f) + ": expected (" + xaSysHead(f) + " <reg>)"));
  }
}

/** Validate and lower zero-operand Alien-S statements (cqo, syscall, rep-movsb). */
export function xaSysHReg0(mn: unknown, f: unknown, st: unknown): unknown {
  if (al_equal(xaListLen(f), 1n)) {
    return xaSysEmitOp(xaSysHead(f), mn, null, st);
  } else {
    return xaSysErr(st, (xaSysHead(f) + ": takes no operands"));
  }
}

/** Validate and lower two-register Alien-S statements (adc, sbb, mov32). */
export function xaSysHReg2(mn: unknown, f: unknown, st: unknown): unknown {
  const d = xaSysR(nth(1n, f), st);
  const s = xaSysR(nth(2n, f), st);
  if ((al_equal(xaListLen(f), 3n) && (!(d === null)) && (!(s === null)))) {
    return xaSysEmitOp(xaSysHead(f), mn, [d, s], st);
  } else {
    return xaSysErr(st, (xaSysHead(f) + ": expected (" + xaSysHead(f) + " <reg> <reg>)"));
  }
}

/** Validate and lower conditional register move (cmov <cc> D S), rejecting ovf. */
export function xaSysHCmov(f: unknown, st: unknown): unknown {
  const cc = xaSysCc(xaSysSymName(nth(1n, f)));
  const d = xaSysR(nth(2n, f), st);
  const s = xaSysR(nth(3n, f), st);
  if ((al_equal(xaListLen(f), 4n) &&
    (!(cc === null)) &&
    (!(al_equal(xaSysSymName(nth(1n, f)), "ovf"))) &&
    (!(d === null)) &&
    (!(s === null)))) {
    return xaSysEmitOp("cmov", "cmovcc", [cc, d, s], st);
  } else {
    return xaSysErr(st, "cmov: expected (cmov <cc> <reg> <reg>)");
  }
}

/** Validate and lower (push r) and (pop r) through the depth-tracked checked emitter. */
export function xaSysHPushpop(mn: unknown, f: unknown, st: unknown): unknown {
  const r = xaSysR(nth(1n, f), st);
  if ((al_equal(xaListLen(f), 2n) && (!(r === null)))) {
    return xaSysEmitOp(xaSysHead(f), mn, [r], st);
  } else {
    return xaSysErr(st, (xaSysHead(f) + ": expected a register"));
  }
}

/** Check whether an indirect call/jump form carries the trailing nogc assertion flag. */
export function xaSysFlagNogcP(f: unknown, n: unknown): unknown {
  return (al_equal(xaListLen(f), n) && al_equal(xaSysSymName(nth((n - 1n), f)), "nogc"));
}

/**
 * indirect (call-r r [nogc]) / (jump-r r [nogc|fatal]): the target is unknown, so it counts as GC-capable unless nogc
 * Check whether an indirect jump form carries the trailing unchecked fatal assertion flag.
 */
export function xaSysFlagFatalP(f: unknown): unknown {
  return (al_equal(xaListLen(f), 3n) && al_equal(xaSysSymName(nth(2n, f)), "fatal"));
}

/**
 * (jump-r r fatal): an indirect jump the author ASSERTS never returns (every target is a fatal routine); unlike the
 * machine-checked fatal ABI entries this claim is NOT verified. It is the only indirect jump allowed in a frame.
 */
export function xaSysHIndirect(mn: unknown, f: unknown, st: unknown): unknown {
  const r = xaSysR(nth(1n, f), st);
  if ((!((!(r === null)) &&
    (al_equal(xaListLen(f), 2n) ||
      al_truthy(xaSysFlagNogcP(f, 3n)) ||
      (al_equal(mn, "jmp-r") && al_truthy(xaSysFlagFatalP(f))))))) {
    return xaSysErr(st, (xaSysHead(f) + ": expected (" + xaSysHead(f) + " <reg> [nogc])"));
  } else if ((al_equal(mn, "jmp-r") && al_truthy(nth(9n, st)) && (!al_truthy(xaSysFlagFatalP(f))))) {
    return xaSysErr(st, "jump-r in a routine with a prologue (use (epilogue) first, or (jump-r r fatal))");
  } else if ((al_equal(mn, "jmp-r") && (!(xaSysNeedDepth0(st, "jump-r") === null)))) {
    return xaSysNeedDepth0(st, "jump-r");
  } else {
    const st2 = xaSysEmitOp(xaSysHead(f), mn, [r], (
      (al_truthy(xaSysFlagNogcP(f, 3n)) || al_truthy(xaSysFlagFatalP(f)))
        ? st
        : xaSysCheckGc(st, "gc", ("(" + xaSysHead(f) + " ...) indirect target"))
    ));
    if (al_equal(mn, "jmp-r")) {
      return xaSysDead(st2);
    } else {
      return st2;
    }
  }
}

/**
 * a jump to an external (known-ABI) routine from a prologued routine would leave the frame without the epilogue
 * a jump to ANY non-local target (an external routine, the routine's own name, an entry alias) from a prologued
 * routine would leave or restart the frame without the epilogue
 */
export function xaSysLeavesFrameP(x: unknown, st: unknown): unknown {
  return (
    al_truthy(nth(9n, st))
      ? (
        stringp(x) &&
        (
          al_bool((!(al_truthy(xaSysLocalP(x, st))))) &&
          al_bool((!(al_equal(xaSysAbiOf(x, st), "fatal"))))
        )
      )
      : null
  );
}

/** Mark subsequent straight-line Alien-S statements unreachable until the next label or entry. */
export function xaSysDead(st: unknown): unknown {
  return xaSysStSet(st, 16n, null);
}

/** Validate and lower direct (call T) and (jump T), checking GC ABI, frame exit, depth, and reachability. */
export function xaSysHCall(mn: unknown, f: unknown, st: unknown): unknown {
  const st0 = xaSysTargetSt(nth(1n, f), st);
  const o = xaSysTargetOp(nth(1n, f));
  const st1 = (
    (al_equal(mn, "jmp") && (!(o === null)) && al_equal(xaListLen(f), 2n))
      ? xaSysJumpDepth(st0, o, xaSysHead(f))
      : st0
  );
  if (((!(al_equal(xaListLen(f), 2n))) || (o === null))) {
    return xaSysErr(st1, (xaSysHead(f) + ": expected (" + xaSysHead(f) + " <target>)"));
  } else if ((!(nth(2n, st1) === null))) {
    return st1;
  } else if ((al_equal(mn, "jmp") && al_truthy(xaSysLeavesFrameP(o, st)))) {
    return xaSysErr(st1, "jump to an external routine from a routine with a prologue (use (epilogue) first)");
  } else if (al_equal(mn, "jmp")) {
    return xaSysDead(xaSysEmit(st1, xaSysOp1(mn, o)));
  } else if (al_equal(xaSysAbiOf(o, st1), "fatal")) {
    return xaSysDead(xaSysEmit(st1, xaSysOp1(mn, o)));
  } else {
    return xaSysEmit(st1, xaSysOp1(mn, o));
  }
}

/** Lower (tail-call T) as a direct jump while rejecting it inside framed routines. */
export function xaSysHTailCall(f: unknown, st: unknown): unknown {
  if (al_truthy(nth(9n, st))) {
    return xaSysErr(st, "tail-call in a routine with a prologue (use (epilogue) first)");
  } else {
    return xaSysHCall("jmp", f, st);
  }
}

/** Extend Alien-S condition codes with sign/nosign flag tests for (jump-if ...) statements. */
export function xaSysJcc(nm: unknown): unknown {
  if (al_equal(nm, "sign")) {
    return "s";
  } else if (al_equal(nm, "nosign")) {
    return "ns";
  } else {
    return xaSysCc(nm);
  }
}

/** Validate and lower conditional (jump-if <cc> T) with target ABI, depth-merge, and frame-exit checks. */
export function xaSysHJumpIf(f: unknown, st: unknown): unknown {
  const cc = xaSysJcc(xaSysSymName(nth(1n, f)));
  const st0 = xaSysTargetSt(nth(2n, f), st);
  const o = xaSysTargetOp(nth(2n, f));
  const st1 = (((!(o === null)) && al_equal(xaListLen(f), 3n)) ? xaSysJumpDepth(st0, o, "jump-if") : st0);
  if ((!(al_equal(xaListLen(f), 3n)))) {
    return xaSysErr(st, "jump-if: expected (jump-if <cc> <target>)");
  } else if ((cc === null)) {
    return xaSysErr(st, "jump-if: bad condition code");
  } else if ((o === null)) {
    return xaSysErr(st1, "jump-if: bad target");
  } else if ((!(nth(2n, st1) === null))) {
    return st1;
  } else if (al_truthy(xaSysLeavesFrameP(o, st))) {
    return xaSysErr(st1, "jump to an external routine from a routine with a prologue (use (epilogue) first)");
  } else {
    return xaSysEmit(st1, xaSysOp2("jcc", cc, o));
  }
}

/** Validate and lower frameless (ret), requiring empty push stack and marking subsequent code dead. */
export function xaSysHRet(f: unknown, st: unknown): unknown {
  if ((!(al_equal(xaListLen(f), 1n)))) {
    return xaSysErr(st, "ret: takes no operands");
  } else if (al_truthy(nth(9n, st))) {
    return xaSysErr(st, "ret in a routine with a prologue (use (epilogue))");
  } else if ((!(xaSysNeedDepth0(st, "ret") === null))) {
    return xaSysNeedDepth0(st, "ret");
  } else {
    return xaSysDead(xaSysEmit(st, xaSysOp0("ret")));
  }
}

/** Validate and lower (epilogue) for prologued GC frames, recording epilogue presence and ending reachability. */
export function xaSysHEpilogue(f: unknown, st: unknown): unknown {
  if ((!(al_equal(xaListLen(f), 1n)))) {
    return xaSysErr(st, "epilogue: takes no operands");
  } else if ((nth(9n, st) === null)) {
    return xaSysErr(st, "epilogue without a prologue");
  } else if ((!(al_equal(nth(18n, st), -40n)))) {
    return xaSysErr(st, "epilogue after frame-enter (use frame-leave)");
  } else if ((!(xaSysNeedDepth0(st, "epilogue") === null))) {
    return xaSysNeedDepth0(st, "epilogue");
  } else {
    return xaSysDead(xaSysEmit(xaSysStSet(st, 13n, true), [sym("epi")]));
  }
}

/** (epilogue-tail T): pop the frame and jump to T (the frame-pop-then-tail-jump idiom) */
export function xaSysHEpilogueTail(f: unknown, st: unknown): unknown {
  const st1 = xaSysTargetSt(nth(1n, f), st);
  const o = xaSysTargetOp(nth(1n, f));
  if ((!(al_equal(xaListLen(f), 2n) && (!(o === null))))) {
    return xaSysErr(st1, "epilogue-tail: expected (epilogue-tail <target>)");
  } else if ((nth(9n, st) === null)) {
    return xaSysErr(st1, "epilogue-tail without a prologue");
  } else if ((!(al_equal(nth(18n, st), -40n)))) {
    return xaSysErr(st1, "epilogue-tail after frame-enter (use frame-leave)");
  } else if (al_truthy(xaSysLocalP(o, st))) {
    return xaSysErr(st1, "epilogue-tail: the target must be outside the routine (frame code after the pop would run without a frame)");
  } else if ((!(xaSysNeedDepth0(st1, "epilogue-tail") === null))) {
    return xaSysNeedDepth0(st1, "epilogue-tail");
  } else {
    return xaSysDead(xaSysEmit(xaSysEmit(xaSysStSet(st1, 13n, true), [sym("epinr")]), xaSysOp1("jmp", o)));
  }
}

/** Reset Alien-S control-flow state to reachable at push depth 0 for a new global entry point. */
export function xaSysLabelLive(st: unknown): unknown {
  return xaSysStSet(xaSysStSet(st, 16n, true), 15n, 0n);
}

/**
 * Stack depth across LOCAL jumps (slot (xa-sys-slot-ldepth) = ((label depth) ...)): a jump or jump-if to a local label records the push
 * depth it arrives with (or must equal the depth another path recorded); the label then continues at that depth, so a
 * value pushed on one path may be popped after the merge. Every path into a label must agree; any other transfer
 * (external jump, tail-call, ret, epilogue, ...) still needs an empty push stack.
 * Look up a local label's recorded incoming push-stack depth in the label-depth table.
 */
export function xaSysLdFind(tbl: unknown, l: unknown): unknown {
  if ((tbl === null)) {
    return null;
  } else if (al_equal(nth(0n, head(tbl)), l)) {
    return head(tbl);
  } else {
    return xaSysLdFind(tail(tbl), l);
  }
}

/** Record or verify the incoming push-stack depth for local jumps, or require depth 0 externally. */
export function xaSysJumpDepth(st: unknown, o: unknown, what: unknown): unknown {
  if ((!(stringp(o) && al_truthy(xaSysLocalP(o, st))))) {
    const d0 = xaSysNeedDepth0(st, what);
    if ((d0 === null)) {
      return st;
    } else {
      return d0;
    }
  } else {
    const e = xaSysLdFind(nth(xaSysSlotLdepth(), st), o);
    if ((e === null)) {
      return xaSysStSet(st, xaSysSlotLdepth(), cons([o, nth(15n, st)], nth(xaSysSlotLdepth(), st)));
    } else if (al_equal(nth(1n, e), nth(15n, st))) {
      return st;
    } else {
      return xaSysErr(st, (what + ": push depth differs from another path into " + o));
    }
  }
}

/** Reconcile fallthrough and branch-target push-stack depths when defining a local label. */
export function xaSysLabelDepth(st: unknown, l: unknown): unknown {
  const e = xaSysLdFind(nth(xaSysSlotLdepth(), st), l);
  if ((e === null)) {
    if (al_truthy(nth(16n, st))) {
      return xaSysStSet(st, xaSysSlotLdepth(), cons([l, nth(15n, st)], nth(xaSysSlotLdepth(), st)));
    } else {
      return xaSysStSet(xaSysStSet(st, 15n, 0n), xaSysSlotLdepth(), cons([l, 0n], nth(xaSysSlotLdepth(), st)));
    }
  } else if ((!(al_truthy(nth(16n, st))))) {
    return xaSysStSet(st, 15n, nth(1n, e));
  } else if (al_equal(nth(1n, e), nth(15n, st))) {
    return st;
  } else {
    return xaSysErr(st, ("label " + l + ": push depth differs from another path into it"));
  }
}

/** Validate and define a routine-local NAME.* label, enforcing uniqueness, naming, and depth agreement. */
export function xaSysHLabel(f: unknown, st: unknown): unknown {
  const l = xaSysLblOp(nth(1n, f));
  const pfx = (nth(10n, st) + ".");
  if ((!(al_equal(xaListLen(f), 2n) && (!(l === null))))) {
    return xaSysErr(st, "label: expected (label \"name\")");
  } else if ((!(al_truthy(xaSysPrefixP(l, pfx))))) {
    return xaSysErr(st, ("label: local labels must start with " + pfx));
  } else if (al_truthy(xaSysGenNameP(l, nth(10n, st)))) {
    return xaSysErr(st, ("label: " + l + " is reserved for generated labels (NAME.L<digits>)"));
  } else if (al_truthy(xaSysMemq(l, nth(8n, st)))) {
    return xaSysErr(st, ("label: duplicate label " + l));
  } else {
    const st2 = xaSysLabelDepth(st, l);
    if ((nth(2n, st2) === null)) {
      return xaSysEmit(xaSysStSet(xaSysStSet(st2, 8n, cons(l, nth(8n, st2))), 16n, true), xaSysOp1("label", l));
    } else {
      return st2;
    }
  }
}

/** (entry "name"): a second GLOBAL label at the current address (e.g. rt_b_null / rt_b_not share one body) */
export function xaSysHEntry(f: unknown, st: unknown): unknown {
  const l = xaSysLblOp(nth(1n, f));
  if ((!(al_equal(xaListLen(f), 2n) && (!(l === null))))) {
    return xaSysErr(st, "entry: expected (entry \"name\")");
  } else if (al_equal(al_len(l), 0n)) {
    return xaSysErr(st, "entry: the name may not be empty");
  } else if (al_truthy(nth(9n, st))) {
    return xaSysErr(st, "entry after a prologue is rejected (an alias would enter the frame code without a frame)");
  } else if (al_truthy(xaSysContainsLoop(l, ".", 0n))) {
    return xaSysErr(st, "entry: a global entry name may not contain '.'");
  } else if (al_truthy(xaSysMemq(l, nth(8n, st)))) {
    return xaSysErr(st, ("entry: duplicate label " + l));
  } else if ((al_truthy(nth(16n, st)) && (!(xaSysNeedDepth0(st, "entry") === null)))) {
    return xaSysNeedDepth0(st, "entry");
  } else {
    return xaSysEmit(xaSysLabelLive(xaSysStSet(st, 8n, cons(l, nth(8n, st)))), xaSysOp1("label", l));
  }
}

/**
 * steps (newest first) that name a label of this routine in ANY operand (jmp, jcc, call, lea-rip, mov-rrip, ...); used to keep
 * frameless code before a prologue free of references into the framed region
 */
export function xaSysStepNamesLocalP(args: unknown, nm: unknown): unknown {
  if ((args === null)) {
    return null;
  } else if ((stringp(head(args)) && al_truthy(xaSysPrefixP(head(args), (nm + "."))))) {
    return true;
  } else {
    return xaSysStepNamesLocalP(tail(args), nm);
  }
}

/** Detect any pre-prologue step referencing a local label so frameless prefixes stay straight-line. */
export function xaSysLocalJumpBeforeP(steps: unknown, nm: unknown): unknown {
  if ((steps === null)) {
    return null;
  } else if ((pairp(head(steps)) && al_truthy(xaSysStepNamesLocalP(tail(head(steps)), nm)))) {
    return true;
  } else {
    return xaSysLocalJumpBeforeP(tail(steps), nm);
  }
}

/** Validate and emit a GC-safe (prologue N RAW) frame setup, rejecting unsafe pre-prologue prefixes. */
export function xaSysHPrologue(f: unknown, st: unknown): unknown {
  const n = nth(1n, f);
  const raw = nth(2n, f);
  if ((!(al_equal(xaListLen(f), 3n) && al_truthy(xaSysIntP(n)) && al_truthy(xaSysIntP(raw))))) {
    return xaSysErr(st, "prologue: expected (prologue <nslots> <rawbytes>)");
  } else if ((!(al_equal(nth(17n, st), 0n)))) {
    return xaSysErr(st, "prologue: only valid at the top level of a routine (not inside if/while/loop)");
  } else if ((!(nth(9n, st) === null))) {
    return xaSysErr(st, "prologue must appear once (and not after frame-enter)");
  } else if ((!(tail(nth(8n, st)) === null))) {
    return xaSysErr(st, "prologue: no label or entry may precede it (frameless code before the prologue must be straight-line)");
  } else if ((!(al_equal(nth(15n, st), 0n)))) {
    return xaSysErr(st, "prologue: needs an empty push stack");
  } else if (al_truthy(xaSysLocalJumpBeforeP(nth(0n, st), nth(10n, st)))) {
    return xaSysErr(st, "prologue: a jump, call or address-of a local label before the prologue could skip it");
  } else if ((!(xaSysClobberBad(nth(4n, st), st) === null))) {
    return xaSysErr(st, "prologue: the frameless prefix writes a callee-saved register without (clobbers ...) (the prologue would save the modified value)");
  } else if ((!(nth(xaSysSlotCframe(), st) === null))) {
    return xaSysErr(st, "prologue: incompatible with (caller-frame ...)");
  } else if (al_truthy(nth(xaSysSlotRbpuse(), st))) {
    return xaSysErr(st, "prologue: the frameless prefix addresses memory through rbp (the caller's frame; unchecked)");
  } else if (((n < 3n) || (n > 4096n))) {
    return xaSysErr(st, "prologue: nslots must be in 3..4096");
  } else if (((raw < 0n) || (raw > 1048576n) || (!(al_equal(al_mod(raw, 8n), 0n))))) {
    return xaSysErr(st, "prologue: rawbytes must be a multiple of 8 in 0..1048576");
  } else {
    return xaSysEmit(xaSysStSet(xaSysStSet(xaSysStSet(st, 9n, true), 14n, ((8n * (n + 1n)) + raw)), 18n, -40n), [sym("pro"), n, raw]);
  }
}

/**
 * (frame-enter N): the leaf frame  push rbp; mov rbp,rsp; sub rsp,N  (no saved registers, no GC marker);
 * rbp-relative accesses must hit -N .. -8. Left with (frame-leave).
 */
export function xaSysHFrameEnter(f: unknown, st: unknown): unknown {
  const n = nth(1n, f);
  if ((!(al_equal(xaListLen(f), 2n) && al_truthy(xaSysIntP(n))))) {
    return xaSysErr(st, "frame-enter: expected (frame-enter <bytes>)");
  } else if ((!(al_equal(xaListLen(nth(0n, st)), 1n)))) {
    return xaSysErr(st, "frame-enter must be the first statement (and appear once)");
  } else if ((!(nth(xaSysSlotCframe(), st) === null))) {
    return xaSysErr(st, "frame-enter: incompatible with (caller-frame ...)");
  } else if (((n < 8n) || (n > 1048576n) || (!(al_equal(al_mod(n, 8n), 0n))))) {
    return xaSysErr(st, "frame-enter: bytes must be a multiple of 8 in 8..1048576");
  } else {
    return xaSysEmit(xaSysEmit(xaSysEmit(xaSysStSet(xaSysStSet(xaSysStSet(st, 9n, true), 14n, n), 18n, -8n), xaSysOp1("push", 5n)), xaSysOp2("mov-rr", 5n, 4n)), xaSysOp2("sub-ri", 4n, n));
  }
}

/** Validate and emit the leaf-frame teardown (mov rsp,rbp; pop rbp; ret) matching frame-enter. */
export function xaSysHFrameLeave(f: unknown, st: unknown): unknown {
  if ((!(al_equal(xaListLen(f), 1n)))) {
    return xaSysErr(st, "frame-leave: takes no operands");
  } else if ((!(al_equal(nth(18n, st), -8n)))) {
    return xaSysErr(st, "frame-leave without a frame-enter");
  } else if ((!(xaSysNeedDepth0(st, "frame-leave") === null))) {
    return xaSysNeedDepth0(st, "frame-leave");
  } else {
    return xaSysDead(xaSysEmit(xaSysEmit(xaSysEmit(xaSysStSet(st, 13n, true), xaSysOp2("mov-rr", 4n, 5n)), xaSysOp1("pop", 5n)), xaSysOp0("ret")));
  }
}

/**
 * (alloca N dst): reserve N bytes of scratch below the frame and put its address in dst (the only way to take a
 * stack address; the pointer's later use is NOT checked)
 */
export function xaSysHAlloca(f: unknown, st: unknown): unknown {
  const n = nth(1n, f);
  const d = xaSysR(nth(2n, f), st);
  if ((!(al_equal(xaListLen(f), 3n) && al_truthy(xaSysIntP(n)) && (!(d === null))))) {
    return xaSysErr(st, "alloca: expected (alloca <bytes> <reg>)");
  } else if ((nth(9n, st) === null)) {
    return xaSysErr(st, "alloca: only inside a frame (prologue / frame-enter)");
  } else if ((al_equal(d, 4n) || al_equal(d, 5n))) {
    return xaSysErr(st, "alloca: the destination may not be rsp/rbp");
  } else if (((n < 8n) || (n > 1048576n) || (!(al_equal(al_mod(n, 8n), 0n))))) {
    return xaSysErr(st, "alloca: bytes must be a multiple of 8 in 8..1048576");
  } else {
    return xaSysEmit(xaSysEmit(xaSysWritten(st, d), xaSysOp2("sub-ri", 4n, n)), xaSysOp2("mov-rr", d, 4n));
  }
}

/** (falls-into "name"): the routine intentionally continues into the next registered routine (no code emitted) */
export function xaSysHFallsInto(f: unknown, st: unknown): unknown {
  if ((!(al_equal(xaListLen(f), 2n) && stringp(nth(1n, f))))) {
    return xaSysErr(st, "falls-into: expected (falls-into \"name\")");
  } else if (al_truthy(nth(9n, st))) {
    return xaSysErr(st, "falls-into in a routine with a frame");
  } else if ((!(xaSysNeedDepth0(st, "falls-into") === null))) {
    return xaSysNeedDepth0(st, "falls-into");
  } else {
    return xaSysDead(xaSysStSet(xaSysEmit(st, [sym("falls"), nth(1n, f)]), xaSysSlotFalls(), nth(1n, f)));
  }
}

/** Bind a fresh local alias name to an existing hardware register in the Alien-S environment. */
export function xaSysHReg(f: unknown, st: unknown): unknown {
  const nm = xaSysSymName(nth(1n, f));
  const r = xaSysR(nth(2n, f), st);
  if ((al_equal(xaListLen(f), 3n) &&
    (!(nm === null)) &&
    (xaSysRegNum(nm) === null) &&
    (!(r === null)) &&
    (xaSysEnvFind(nth(3n, st), nm) === null))) {
    return xaSysStSet(st, 3n, cons([nm, r], nth(3n, st)));
  } else {
    return xaSysErr(st, "reg: expected (reg <new-name> <register>)");
  }
}

/**
 * (extern "name" gc|nogc|fatal): declare an external routine's ABI BEFORE its first use. gc is conservative;
 * nogc/fatal are claims that xa-sys-selftest verifies against the emitted runtime for every registered routine.
 */
export function xaSysHExtern(f: unknown, st: unknown): unknown {
  const g = xaSysSymName(nth(2n, f));
  if ((!(al_equal(nth(17n, st), 0n)))) {
    return xaSysErr(st, "extern: only valid at the top level of a routine (not inside if/while/loop)");
  } else if ((!(al_equal(xaListLen(f), 3n) &&
    stringp(nth(1n, f)) &&
    al_truthy(xaSysMemq(g, ["gc", "nogc", "fatal"]))))) {
    return xaSysErr(st, "extern: expected (extern \"name\" gc|nogc|fatal)");
  } else if ((!(xaSysAbiStatic(nth(1n, f)) === null))) {
    return xaSysErr(st, ("extern: " + nth(1n, f) + " already has a known ABI"));
  } else if (al_truthy(xaSysLocalP(nth(1n, f), st))) {
    return xaSysErr(st, "extern: a local label cannot be declared extern");
  } else if ((!(xaSysAbiExtern(nth(1n, f), nth(12n, st)) === null))) {
    return xaSysErr(st, ("extern: " + nth(1n, f) + " is already declared"));
  } else if (al_truthy(xaSysMemq(nth(1n, f), nth(7n, st)))) {
    return xaSysErr(st, ("extern: " + nth(1n, f) + " must be declared before its first use"));
  } else {
    return xaSysStSet(st, 12n, cons([nth(1n, f), g], nth(12n, st)));
  }
}

/** Escape hatch emitting a whitelisted straight-line IR op through the full Alien-S safety checker. */
export function xaSysHRaw(f: unknown, st: unknown): unknown {
  const r = nth(1n, f);
  const mn = (al_equal(xaListLen(f), 2n) ? xaSysHead(r) : null);
  if ((mn === null)) {
    return xaSysErr(st, "raw: expected (raw (<ir-op> operand...))");
  } else if (((xaSysSpec(mn) === null) || al_equal(mn, "call-r") || al_equal(mn, "jmp-r"))) {
    return xaSysErr(st, ("raw: op " + mn + " is not allowed (control flow, labels and ops the checker cannot analyse are rejected)"));
  } else {
    return xaSysEmitOp("raw", mn, tail(r), st);
  }
}

/**
 * ---- structured control flow (mutually recursive with xa-sys-forms) ----
 * Emit an unconditional internal jump used when lowering structured Alien-S control flow.
 */
export function xaSysJmpTo(l: unknown, st: unknown): unknown {
  return xaSysEmit(st, xaSysOp1("jmp", l));
}

/** Emit a compiler-generated label used when lowering structured Alien-S if/while/loop constructs. */
export function xaSysLblAt(l: unknown, st: unknown): unknown {
  return xaSysEmit(st, xaSysOp1("label", l));
}

/** Emit an inverted conditional branch to skip an Alien-S if-arm or exit a while-loop. */
export function xaSysJccInv(c: unknown, l: unknown, st: unknown): unknown {
  return xaSysEmit(st, xaSysOp2("jcc", xaSysCcInv(xaSysHead(c)), l));
}

/** Validate structured control-flow comparison shapes (cc A B), rejecting flag-only ovf. */
export function xaSysCondOkP(c: unknown): unknown {
  return (
    al_equal(xaListLen(c), 3n) &&
    (al_bool((!(xaSysCc(xaSysHead(c)) === null))) && al_bool((!(al_equal(xaSysHead(c), "ovf")))))
  );
}

/** Lower a structured (cc A B) comparison condition into cmp-rr or cmp-ri. */
export function xaSysEmitCond(c: unknown, st: unknown): unknown {
  if (al_truthy(xaSysCondOkP(c))) {
    return xaSysHArith("cmp-rr", "cmp-ri", null, cons(sym("cmp"), tail(c)), st);
  } else {
    return xaSysErr(st, "bad condition: expected (eq|ne|ult|uge|ule|ugt|lt|ge|le|gt A B)");
  }
}

/** Validate that an Alien-S (if cond (then ...) [(else ...)]) form has well-formed arm wrappers. */
export function xaSysIfShapeOkP(f: unknown): unknown {
  const th = nth(2n, f);
  const el = nth(3n, f);
  const n = xaListLen(f);
  return (
    al_bool((n >= 3n)) &&
    (
      al_bool((n <= 4n)) &&
      (al_equal(xaSysHead(th), "then") && (al_equal(n, 3n) || al_equal(xaSysHead(el), "else")))
    )
  );
}

/** merge the two arms of an if: unreachable arms do not contribute a depth */
export function xaSysIfMerge(st: unknown, r1: unknown, d1: unknown, r2: unknown, d2: unknown, d0: unknown): unknown {
  if ((al_truthy(r1) && al_truthy(r2))) {
    if (al_equal(d1, d2)) {
      return xaSysStSet(xaSysStSet(st, 16n, true), 15n, d1);
    } else {
      return xaSysErr(st, "if: the arms leave different push depths");
    }
  } else if (al_truthy(r1)) {
    return xaSysStSet(xaSysStSet(st, 16n, true), 15n, d1);
  } else if (al_truthy(r2)) {
    return xaSysStSet(xaSysStSet(st, 16n, true), 15n, d2);
  } else {
    return xaSysStSet(xaSysStSet(st, 16n, null), 15n, d0);
  }
}

/** Lower a nested statement block while incrementing/restoring nesting depth to guard top-level-only ops. */
export function xaSysArm(forms: unknown, st: unknown): unknown {
  const n0 = nth(17n, st);
  return xaSysStSet(xaSysForms(forms, xaSysStSet(st, 17n, (n0 + 1n))), 17n, n0);
}

/** Lower structured Alien-S (if ...) with generated labels and merged push-depth/reachability tracking. */
export function xaSysHIf(f: unknown, st0: unknown): unknown {
  if (((xaSysIfShapeOkP(f) === null) || (xaSysCondOkP(nth(1n, f)) === null))) {
    return xaSysErr(st0, "if: expected (if (cc a b) (then stmt...) [(else stmt...)])");
  } else {
    const c = nth(1n, f);
    const n = nth(1n, st0);
    const d0 = nth(15n, st0);
    const lend = xaSysGenLabel(st0, n);
    const lelse = xaSysGenLabel(st0, (n + 1n));
    const hasElse = al_equal(xaListLen(f), 4n);
    const st1 = xaSysStSet(st0, 1n, (n + 2n));
    const st2 = xaSysEmitCond(c, st1);
    const st3 = xaSysJccInv(c, (al_truthy(hasElse) ? lelse : lend), st2);
    const st4 = xaSysArm(tail(nth(2n, f)), st3);
    if (al_truthy(hasElse)) {
      const r1 = nth(16n, st4);
      const d1 = nth(15n, st4);
      const st5 = xaSysStSet(xaSysStSet((al_truthy(r1) ? xaSysJmpTo(lend, st4) : st4), 15n, d0), 16n, true);
      const st6 = xaSysLblAt(lelse, st5);
      const st7 = xaSysArm(tail(nth(3n, f)), st6);
      return xaSysIfMerge(xaSysLblAt(lend, st7), r1, d1, nth(16n, st7), nth(15n, st7), d0);
    } else {
      return xaSysIfMerge(xaSysLblAt(lend, st4), nth(16n, st4), nth(15n, st4), true, d0, d0);
    }
  }
}

/** loop stack entry: (break-label continue-label entry-depth exit-depth broke) */
export function xaSysPushLoop(st: unknown, brk: unknown, cont: unknown, exit0: unknown): unknown {
  return xaSysStSet(st, 6n, cons([brk, cont, nth(15n, st), exit0, null], nth(6n, st)));
}

/** Tail-recursively replace one field in the active loop descriptor tuple. */
export function xaSysLoopUpdLoop(xs: unknown, i: unknown, v: unknown, k: unknown, acc: unknown): unknown {
  if (al_equal(k, i)) {
    return xaSysRevapp(acc, cons(v, tail(xs)));
  } else {
    return xaSysLoopUpdLoop(tail(xs), i, v, (k + 1n), cons(head(xs), acc));
  }
}

/** Update one field of the innermost active loop descriptor on the Alien-S loop stack. */
export function xaSysLoopUpd(st: unknown, i: unknown, v: unknown): unknown {
  return xaSysStSet(st, 6n, cons(xaSysLoopUpdLoop(head(nth(6n, st)), i, v, 0n, null), tail(nth(6n, st))));
}

/** leave a loop: the body end (if reachable) must be balanced; the state after the loop is its exit state */
export function xaSysPopLoop(st: unknown, kind: unknown): unknown {
  const top = head(nth(6n, st));
  const entry = nth(2n, top);
  const st1 = (
    (al_truthy(nth(16n, st)) && (!(al_equal(nth(15n, st), entry))))
      ? xaSysErr(st, "loop body leaves a net push/pop")
      : st
  );
  const st2 = xaSysStSet(st1, 6n, tail(nth(6n, st1)));
  if (al_equal(kind, "while")) {
    return xaSysStSet(xaSysStSet(st2, 16n, true), 15n, entry);
  } else {
    return xaSysStSet(xaSysStSet(st2, 16n, nth(4n, top)), 15n, (al_truthy(nth(4n, top)) ? nth(3n, top) : entry));
  }
}

/** Lower structured Alien-S (while (cc A B) ...) with balanced push-depth checking. */
export function xaSysHWhile(f: unknown, st0: unknown): unknown {
  if (((xaListLen(f) < 2n) || (xaSysCondOkP(nth(1n, f)) === null))) {
    return xaSysErr(st0, "while: expected (while (cc a b) stmt...)");
  } else {
    const c = nth(1n, f);
    const n = nth(1n, st0);
    const ltop = xaSysGenLabel(st0, n);
    const lend = xaSysGenLabel(st0, (n + 1n));
    const st1 = xaSysLblAt(ltop, xaSysStSet(st0, 1n, (n + 2n)));
    const st2 = xaSysJccInv(c, lend, xaSysEmitCond(c, st1));
    const st3 = xaSysArm(tail(tail(f)), xaSysPushLoop(st2, lend, ltop, nth(15n, st2)));
    const st4 = xaSysLblAt(lend, xaSysJmpTo(ltop, st3));
    return xaSysPopLoop(st4, "while");
  }
}

/** Lower infinite Alien-S (loop ...) whose post-loop reachability depends on break/break-if exits. */
export function xaSysHLoop(f: unknown, st0: unknown): unknown {
  const n = nth(1n, st0);
  const ltop = xaSysGenLabel(st0, n);
  const lend = xaSysGenLabel(st0, (n + 1n));
  const st1 = xaSysLblAt(ltop, xaSysStSet(st0, 1n, (n + 2n)));
  const st2 = xaSysArm(tail(f), xaSysPushLoop(st1, lend, ltop, null));
  const st3 = xaSysLblAt(lend, xaSysJmpTo(ltop, st2));
  return xaSysPopLoop(st3, "loop");
}

/** record a loop exit at the current depth; all exits of one loop must agree */
export function xaSysNoteExit(st: unknown, what: unknown): unknown {
  const top = head(nth(6n, st));
  const ex = nth(3n, top);
  if ((al_truthy(ex) && (!(al_equal(ex, nth(15n, st)))))) {
    return xaSysErr(st, (what + ": push depth differs from the other exits of the loop"));
  } else {
    return xaSysLoopUpd(xaSysLoopUpd(st, 3n, nth(15n, st)), 4n, true);
  }
}

/** Lower (break) and (continue) against the innermost loop while enforcing consistent exit/entry push depths. */
export function xaSysHBreak(idx: unknown, f: unknown, st: unknown): unknown {
  if ((!(al_equal(xaListLen(f), 1n)))) {
    return xaSysErr(st, (xaSysHead(f) + ": takes no operands"));
  } else if ((nth(6n, st) === null)) {
    return xaSysErr(st, (xaSysHead(f) + ": outside of a loop"));
  } else if ((al_equal(idx, 1n) && (!(al_equal(nth(15n, st), nth(2n, head(nth(6n, st)))))))) {
    return xaSysErr(st, "continue: push depth differs from the loop entry");
  } else if (al_equal(idx, 1n)) {
    return xaSysDead(xaSysJmpTo(nth(1n, head(nth(6n, st))), st));
  } else {
    const st1 = xaSysNoteExit(st, "break");
    return xaSysDead(xaSysJmpTo(nth(0n, head(nth(6n, st))), st1));
  }
}

/** Lower conditional loop exit (break-if (cc A B)) and record its push depth on the loop descriptor. */
export function xaSysHBreakIf(f: unknown, st: unknown): unknown {
  if (((!(al_equal(xaListLen(f), 2n))) || (xaSysCondOkP(nth(1n, f)) === null))) {
    return xaSysErr(st, "break-if: expected (break-if (cc a b))");
  } else if ((nth(6n, st) === null)) {
    return xaSysErr(st, "break-if: outside of a loop");
  } else {
    const st1 = xaSysNoteExit(st, "break-if");
    return xaSysEmit(xaSysEmitCond(nth(1n, f), st1), xaSysOp2("jcc", xaSysCc(xaSysHead(nth(1n, f))), nth(0n, head(nth(6n, st)))));
  }
}

/** Primary Alien-S statement dispatcher covering assignments, stores, atomics, ALU, shifts, and multiplies. */
export function xaSysFormA(h: unknown, f: unknown, st: unknown): unknown {
  if (al_equal(h, "set")) {
    return xaSysHSet(f, st);
  } else if (al_equal(h, "store64")) {
    return xaSysHStore("mov-mr", f, st);
  } else if (al_equal(h, "store8")) {
    return xaSysHStore("mov-mr8", f, st);
  } else if (al_equal(h, "store32")) {
    return xaSysHStore("mov-mr32", f, st);
  } else if (al_equal(h, "lock-xadd")) {
    return xaSysHStore("lock-xadd-mr", f, st);
  } else if (al_equal(h, "lock-xchg")) {
    return xaSysHStore("lock-xchg-mr", f, st);
  } else if (al_equal(h, "lock-cmpxchg")) {
    return xaSysHStore("lock-cmpxchg-mr", f, st);
  } else if (al_equal(h, "tls-store")) {
    return xaSysHTlsStore(f, st);
  } else if (al_equal(h, "store64x")) {
    return xaSysHStoreIdx("mov-xr64", f, st);
  } else if (al_equal(h, "store8x")) {
    return xaSysHStoreIdx("mov-xr8", f, st);
  } else if (al_equal(h, "store32x")) {
    return xaSysHStoreIdx("mov-xr32", f, st);
  } else if (al_equal(h, "add")) {
    return xaSysHArith("add-rr", "add-ri", true, f, st);
  } else if (al_equal(h, "sub")) {
    return xaSysHArith("sub-rr", "sub-ri", true, f, st);
  } else if (al_equal(h, "and")) {
    return xaSysHArith("and-rr", "and-ri", true, f, st);
  } else if (al_equal(h, "or")) {
    return xaSysHArith("or-rr", "or-ri", true, f, st);
  } else if (al_equal(h, "xor")) {
    return xaSysHArith("xor-rr", "xor-ri", true, f, st);
  } else if (al_equal(h, "cmp")) {
    return xaSysHArith("cmp-rr", "cmp-ri", null, f, st);
  } else if (al_equal(h, "test")) {
    return xaSysHArith("test-rr", "test-ri", null, f, st);
  } else if (al_equal(h, "shl")) {
    return xaSysHShift("shl-ri", f, st);
  } else if (al_equal(h, "shr")) {
    return xaSysHShift("shr-ri", f, st);
  } else if (al_equal(h, "sar")) {
    return xaSysHShift("sar-ri", f, st);
  } else if (al_equal(h, "mul")) {
    return xaSysHMul(f, st);
  } else if (al_equal(h, "mul3")) {
    return xaSysHMul3(f, st);
  } else {
    return xaSysFormB(h, f, st);
  }
}

/** Secondary Alien-S statement dispatcher covering unary ops, wide mul/div, syscall, cmov, stack, and indirect calls. */
export function xaSysFormB(h: unknown, f: unknown, st: unknown): unknown {
  if (al_equal(h, "bswap32")) {
    return xaSysHReg1("bswap32", f, st);
  } else if (al_equal(h, "ror32")) {
    return xaSysHRor32(f, st);
  } else if (al_equal(h, "neg")) {
    return xaSysHReg1("neg-r", f, st);
  } else if (al_equal(h, "not")) {
    return xaSysHReg1("not-r", f, st);
  } else if (al_equal(h, "shl-cl")) {
    return xaSysHReg1("shl-rcl", f, st);
  } else if (al_equal(h, "shr-cl")) {
    return xaSysHReg1("shr-rcl", f, st);
  } else if (al_equal(h, "sar-cl")) {
    return xaSysHReg1("sar-rcl", f, st);
  } else if (al_equal(h, "mul-wide")) {
    return xaSysHReg1("mul-r", f, st);
  } else if (al_equal(h, "imul-wide")) {
    return xaSysHReg1("imul-r", f, st);
  } else if (al_equal(h, "div")) {
    return xaSysHReg1("div-r", f, st);
  } else if (al_equal(h, "idiv")) {
    return xaSysHReg1("idiv-r", f, st);
  } else if (al_equal(h, "cqo")) {
    return xaSysHReg0("cqo", f, st);
  } else if (al_equal(h, "rep-movsb")) {
    return xaSysHReg0("rep-movsb", f, st);
  } else if (al_equal(h, "adc")) {
    return xaSysHReg2("adc-rr", f, st);
  } else if (al_equal(h, "sbb")) {
    return xaSysHReg2("sbb-rr", f, st);
  } else if (al_equal(h, "syscall")) {
    return xaSysHReg0("syscall", f, st);
  } else if (al_equal(h, "mov32")) {
    return xaSysHReg2("mov-rr32", f, st);
  } else if (al_equal(h, "cmov")) {
    return xaSysHCmov(f, st);
  } else if (al_equal(h, "push")) {
    return xaSysHPushpop("push", f, st);
  } else if (al_equal(h, "pop")) {
    return xaSysHPushpop("pop", f, st);
  } else if (al_equal(h, "call-r")) {
    return xaSysHIndirect("call-r", f, st);
  } else if (al_equal(h, "jump-r")) {
    return xaSysHIndirect("jmp-r", f, st);
  } else {
    return xaSysFormC(h, f, st);
  }
}

/** Tertiary Alien-S statement dispatcher covering direct calls/jumps, labels, frames, externs, and raw ops. */
export function xaSysFormC(h: unknown, f: unknown, st: unknown): unknown {
  if (al_equal(h, "jump")) {
    return xaSysHCall("jmp", f, st);
  } else if (al_equal(h, "tail-call")) {
    return xaSysHTailCall(f, st);
  } else if (al_equal(h, "call")) {
    return xaSysHCall("call", f, st);
  } else if (al_equal(h, "jump-if")) {
    return xaSysHJumpIf(f, st);
  } else if (al_equal(h, "label")) {
    return xaSysHLabel(f, st);
  } else if (al_equal(h, "entry")) {
    return xaSysHEntry(f, st);
  } else if (al_equal(h, "ret")) {
    return xaSysHRet(f, st);
  } else if (al_equal(h, "prologue")) {
    return xaSysHPrologue(f, st);
  } else if (al_equal(h, "epilogue")) {
    return xaSysHEpilogue(f, st);
  } else if (al_equal(h, "frame-enter")) {
    return xaSysHFrameEnter(f, st);
  } else if (al_equal(h, "frame-leave")) {
    return xaSysHFrameLeave(f, st);
  } else if (al_equal(h, "alloca")) {
    return xaSysHAlloca(f, st);
  } else if (al_equal(h, "falls-into")) {
    return xaSysHFallsInto(f, st);
  } else if (al_equal(h, "epilogue-tail")) {
    return xaSysHEpilogueTail(f, st);
  } else if (al_equal(h, "reg")) {
    return xaSysHReg(f, st);
  } else if (al_equal(h, "extern")) {
    return xaSysHExtern(f, st);
  } else if (al_equal(h, "raw")) {
    return xaSysHRaw(f, st);
  } else {
    return xaSysFormD(h, f, st);
  }
}

/** Structured control-flow dispatcher for Alien-S if, while, loop, break, continue, and break-if. */
export function xaSysFormD(h: unknown, f: unknown, st: unknown): unknown {
  if (al_equal(h, "if")) {
    return xaSysHIf(f, st);
  } else if (al_equal(h, "while")) {
    return xaSysHWhile(f, st);
  } else if (al_equal(h, "loop")) {
    return xaSysHLoop(f, st);
  } else if (al_equal(h, "break")) {
    return xaSysHBreak(0n, f, st);
  } else if (al_equal(h, "continue")) {
    return xaSysHBreak(1n, f, st);
  } else if (al_equal(h, "break-if")) {
    return xaSysHBreakIf(f, st);
  } else {
    return xaSysErr(st, ("unknown Alien-S op: " + ((h === null) ? "?" : h)));
  }
}

/** Validate statement shape and reachability before dispatching an Alien-S form. */
export function xaSysForm(f: unknown, st: unknown): unknown {
  const h = xaSysHead(f);
  if ((h === null)) {
    return xaSysErr(st, "bad statement: expected (op args...)");
  } else if (((nth(16n, st) === null) && (!(al_equal(h, "label"))) && (!(al_equal(h, "entry"))))) {
    return xaSysErr(st, "unreachable statement after a terminator (ret/jump/tail-call/epilogue/break/continue/fatal call)");
  } else {
    return xaSysFormA(h, f, st);
  }
}

/** Sequentially lower a list of Alien-S statements, short-circuiting on the first recorded error. */
export function xaSysForms(fs: unknown, st: unknown): unknown {
  if (((fs === null) || (!(nth(2n, st) === null)))) {
    return st;
  } else {
    return xaSysForms(tail(fs), xaSysForm(head(fs), st));
  }
}

/**
 * ---- routine header + finalisation ----
 * Check whether a hardware register is already bound to an earlier Alien-S parameter alias.
 */
export function xaSysParamsRegUsed(env: unknown, r: unknown): unknown {
  if ((env === null)) {
    return null;
  } else if (al_equal(nth(1n, head(env)), r)) {
    return true;
  } else {
    return xaSysParamsRegUsed(tail(env), r);
  }
}

/** Validate and build the initial parameter-to-register alias map with distinct registers and names. */
export function xaSysParams(ps: unknown, env: unknown): unknown {
  if ((ps === null)) {
    return env;
  } else if (stringp(env)) {
    return env;
  } else {
    const p = head(ps);
    const nm = ((pairp(p) && al_equal(xaListLen(p), 2n)) ? xaSysSymName(nth(0n, p)) : null);
    const r = ((nm === null) ? null : xaSysRegNum(xaSysSymName(nth(1n, p))));
    if (((nm === null) || (r === null))) {
      return "params: expected ((name reg) ...) with a valid register name";
    } else if ((!(xaSysRegNum(nm) === null))) {
      return ("params: local name shadows a machine register: " + nm);
    } else if ((!(xaSysEnvFind(env, nm) === null))) {
      return ("params: duplicate local " + nm);
    } else if (al_truthy(xaSysParamsRegUsed(env, r))) {
      return ("params: two locals are bound to the same register (" + nm + ")");
    } else {
      return xaSysParams(tail(ps), cons([nm, r], env));
    }
  }
}

/** Convert a list of register symbols in (clobbers ...) into validated hardware register numbers. */
export function xaSysRegList(xs: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return reverse(acc);
  } else if ((xaSysRegNum(xaSysSymName(head(xs))) === null)) {
    return null;
  } else {
    return xaSysRegList(tail(xs), cons(xaSysRegNum(xaSysSymName(head(xs))), acc));
  }
}

/** Identify x86-64 callee-saved / runtime-pinned registers (rbx, rsp, rbp, r12-r15). */
export function xaSysCalleeSavedP(r: unknown): unknown {
  return (
    al_equal(r, 3n) ||
    (al_equal(r, 4n) || (al_equal(r, 5n) || (al_bool((r >= 12n)) && al_bool((r <= 15n)))))
  );
}

/** Detect whether a (clobbers ...) register list mistakenly names caller-saved registers. */
export function xaSysCallerSavedAny(rs: unknown): unknown {
  if ((rs === null)) {
    return null;
  } else if (al_truthy(xaSysCalleeSavedP(head(rs)))) {
    return xaSysCallerSavedAny(tail(rs));
  } else {
    return true;
  }
}

/** leading attribute forms (result r) (clobbers r...) (may-gc); returns (state body), or (message) on error */
export function xaSysAttrs(fs: unknown, st: unknown): unknown {
  const h = ((fs === null) ? null : xaSysHead(head(fs)));
  if (al_equal(h, "may-gc")) {
    return xaSysAttrs(tail(fs), xaSysStSet(st, 5n, true));
  } else if (al_equal(h, "result")) {
    if ((al_equal(xaListLen(head(fs)), 2n) &&
      (!(xaSysRegNum(xaSysSymName(nth(1n, head(fs)))) === null)))) {
      return xaSysAttrs(tail(fs), st);
    } else {
      return cons("result: bad register name", null);
    }
  } else if (al_equal(h, "clobbers")) {
    const rs = xaSysRegList(tail(head(fs)), null);
    if (((rs === null) && pairp(tail(head(fs))))) {
      return cons("clobbers: bad register name", null);
    } else if (al_truthy(xaSysCallerSavedAny(rs))) {
      return cons("clobbers: caller-saved registers are always writable; list only rbx rsp rbp r12-r15", null);
    } else {
      return xaSysAttrs(tail(fs), xaSysStSet(st, 11n, xaSysRevapp(rs, nth(11n, st))));
    }
  } else if (al_equal(h, "caller-frame")) {
    if ((!(al_equal(xaListLen(head(fs)), 3n)))) {
      return cons("caller-frame: expected (caller-frame <lo> <hi>)", null);
    } else {
      const lo = nth(1n, head(fs));
      const hi = nth(2n, head(fs));
      if ((!(al_truthy(xaSysIntP(lo)) && al_truthy(xaSysIntP(hi))))) {
        return cons("caller-frame: expected (caller-frame <lo> <hi>)", null);
      } else if (((lo < -1048576n) || (hi > -40n) || (lo > hi))) {
        return cons("caller-frame: window must satisfy -1048576 <= lo <= hi <= -40", null);
      } else if ((!(nth(xaSysSlotCframe(), st) === null))) {
        return cons("caller-frame: duplicate declaration", null);
      } else {
        return xaSysAttrs(tail(fs), xaSysStSet(st, xaSysSlotCframe(), cons(lo, hi)));
      }
    }
  } else {
    return [st, fs];
  }
}

/** Find the first modified callee-saved register not permitted by (clobbers ...) or a GC prologue. */
export function xaSysClobberBad(ws: unknown, st: unknown): unknown {
  if ((ws === null)) {
    return null;
  } else if ((al_truthy(xaSysCalleeSavedP(head(ws))) &&
    (!(al_truthy(xaSysMemq(head(ws), nth(11n, st))))) &&
    (!(al_truthy(nth(9n, st)) &&
      (al_equal(head(ws), 3n) || al_equal(head(ws), 14n) || al_equal(head(ws), 15n)))))) {
    return head(ws);
  } else {
    return xaSysClobberBad(tail(ws), st);
  }
}

/** Find the first referenced target label neither defined locally nor declared via ABI/extern. */
export function xaSysUndefTarget(us: unknown, defs: unknown): unknown {
  if ((us === null)) {
    return null;
  } else if (al_truthy(xaSysMemq(head(us), defs))) {
    return xaSysUndefTarget(tail(us), defs);
  } else {
    return head(us);
  }
}

/** Run end-of-routine Alien-S checks (clobbers, targets, epilogue, push depth, non-falloff) and return steps. */
export function xaSysFinish(st: unknown): unknown {
  const bad = xaSysClobberBad(nth(4n, st), st);
  const und = xaSysUndefTarget(nth(7n, st), nth(8n, st));
  if ((!(nth(2n, st) === null))) {
    return ["err", nth(2n, st)];
  } else if ((!(bad === null))) {
    return ["err", ("writes callee-saved register " + String(bad) + " without (clobbers ...)")];
  } else if ((!(und === null))) {
    return ["err", ("unknown call/jump target (declare it with (extern ...)): " + und)];
  } else if ((al_truthy(nth(9n, st)) && (nth(13n, st) === null))) {
    return ["err", "prologue without a matching (epilogue)"];
  } else if ((!(al_equal(nth(15n, st), 0n)))) {
    return ["err", "unbalanced push/pop at the end of the routine"];
  } else if (al_truthy(nth(16n, st))) {
    return [
      "err",
      "the routine can fall off its end (finish with ret/jump/tail-call/epilogue/epilogue-tail/jump-r or a fatal call)"
    ];
  } else {
    return ["ok", reverse(nth(0n, st))];
  }
}

/** Emit the routine entry label, lower the body statements, and finalize Alien-S validation. */
export function xaSysRun(nameOp: unknown, attrsRes: unknown): unknown {
  if (stringp(head(attrsRes))) {
    return ["err", head(attrsRes)];
  } else {
    const st = head(attrsRes);
    const st1 = xaSysEmit(xaSysStSet(st, 8n, [nameOp]), xaSysOp1("label", nameOp));
    return xaSysFinish(xaSysForms(nth(1n, attrsRes), st1));
  }
}

/** Reject empty routine names or names containing '.' which would confuse local-label prefixing. */
export function xaSysNameBadP(nm: unknown): unknown {
  return al_or(xaSysContainsLoop(nm, ".", 0n), () => al_equal(al_len(nm), 0n));
}

/**
 * (xa-sys-compile name params forms) -> ("ok" steps) | ("err" message)
 * the initial compile state; its length must equal xa-sys-state-size (asserted by the selftest)
 */
export function xaSysSt0(nameOp: unknown, env: unknown): unknown {
  return [
    null,
    0n,
    null,
    (stringp(env) ? null : env),
    null,
    null,
    null,
    null,
    null,
    null,
    nameOp,
    null,
    null,
    null,
    null,
    0n,
    true,
    0n,
    null,
    null,
    null,
    null,
    null
  ];
}

/** Compile and lint one Alien-S routine into ("ok" steps) or ("err" message) without touching accumulators. */
export function xaSysCompile(name: unknown, params: unknown, forms: unknown): unknown {
  const nameOp = xaSysLblOp(name);
  const env = xaSysParams(params, null);
  const st0 = xaSysSt0(nameOp, env);
  if ((nameOp === null)) {
    return ["err", "sys-fn: name must be a string"];
  } else if (al_truthy(xaSysNameBadP(nameOp))) {
    return ["err", "sys-fn: a routine name may not be empty or contain '.'"];
  } else if (stringp(env)) {
    return ["err", env];
  } else if ((!al_truthy(xaSysProperP(forms)))) {
    return ["err", "sys-fn: malformed body"];
  } else {
    return xaSysRun(nameOp, xaSysAttrs(forms, st0));
  }
}

/** Expand one Alien-S marker (pro/epi/epinr/falls) or raw IR step onto an xa-asm accumulator. */
export function xaSysApplyOne(s: unknown, acc: unknown): unknown {
  if (al_equal(head(s), sym("pro"))) {
    return xaRtProWith(nth(1n, s), nth(2n, s), acc);
  } else if (al_equal(head(s), sym("epi"))) {
    return xaRtEpiOnto(acc);
  } else if (al_equal(head(s), sym("falls"))) {
    return acc;
  } else if (al_equal(head(s), sym("epinr"))) {
    return xaAsm(acc, movRm(15n, 5n, -32n), movRm(14n, 5n, -24n), movRm(3n, 5n, -16n), movRr(4n, 5n), pop(5n));
  } else {
    return cons(s, acc);
  }
}

/** Apply a validated list of lowered Alien-S steps onto an xa-asm instruction accumulator. */
export function xaSysApply(steps: unknown, acc: unknown): unknown {
  if ((steps === null)) {
    return acc;
  } else {
    return xaSysApply(tail(steps), xaSysApplyOne(head(steps), acc));
  }
}

/** labels this routine defines must not already exist in ACC (second definition of the same routine name etc.) */
export function xaSysAccDup(acc: unknown, defs: unknown): unknown {
  if ((acc === null)) {
    return null;
  } else if ((al_equal(head(head(acc)), 0n) && al_truthy(xaSysMemq(nth(1n, head(acc)), defs)))) {
    return nth(1n, head(acc));
  } else {
    return xaSysAccDup(tail(acc), defs);
  }
}

/** Collect every label string defined in a lowered Alien-S step list for duplicate detection. */
export function xaSysStepLabels(steps: unknown, acc: unknown): unknown {
  if ((steps === null)) {
    return acc;
  } else if (al_equal(head(head(steps)), 0n)) {
    return xaSysStepLabels(tail(steps), cons(nth(1n, head(steps)), acc));
  } else {
    return xaSysStepLabels(tail(steps), acc);
  }
}

/**
 * (xa-sys-fn-onto NAME PARAMS BODY ACC): emit one Alien-S routine onto ACC (an `xa-asm` accumulator), so it is usable
 * as a step inside (xa-asm acc ...). PARAMS/BODY are DATA ('(...) or quasiquote for computed names); a malformed
 * routine raises a compile error naming the routine. (A function, not a macro: macro helper sets are capped at 10000
 * source elements by the compiler's sandbox guard.)
 */
export function xaSysEmitRoutine(name: unknown, params: unknown, body: unknown, acc: unknown): unknown {
  const r = xaSysCompile(name, params, body);
  if (al_equal(head(r), "ok")) {
    const dup = xaSysAccDup(acc, xaSysStepLabels(nth(1n, r), null));
    if ((dup === null)) {
      return xaSysApply(nth(1n, r), acc);
    } else {
      throw new Error(("xa-sys-fn " + String(name) + ": label already defined earlier: " + dup));
    }
  } else {
    throw new Error(("xa-sys-fn " + String(name) + ": " + nth(1n, r)));
  }
}

/** Emit cnt pushes of rax (= tag 7 nil) to zero-initialize large GC root frames. */
export function xaRtProLoop(cnt: unknown, acc: unknown): unknown {
  if ((cnt <= 0n)) {
    return acc;
  } else {
    const buf = xaAsm(acc, push(0n));
    return xaRtProLoop((cnt - 1n), buf);
  }
}

/** Emit cnt compact push-imm 7 instructions to initialize small GC root slots to nil. */
export function xaRtProPush7Loop(cnt: unknown, acc: unknown): unknown {
  if ((cnt <= 0n)) {
    return acc;
  } else {
    const buf = xaAsm(acc, pushI(7n));
    return xaRtProPush7Loop((cnt - 1n), buf);
  }
}

/** Initialize extra GC-traced stack frame slots with tagged nil (7) using inline pushes or rax. */
export function xaRtProSlots(extra: unknown, acc: unknown): unknown {
  if ((extra <= 0n)) {
    return acc;
  } else if ((extra <= 4n)) {
    return xaRtProPush7Loop(extra, acc);
  } else {
    const buf = xaAsm(acc, movRi(0n, 7n));
    return xaRtProLoop(extra, buf);
  }
}

/** Emit the standard Alien runtime GC-scannable frame prologue: push rbp, nslots tag, rbx/r14/r15, nil slots, and raw scratch. */
export function xaRtProWith(nslots: unknown, rawb: unknown, acc: unknown): unknown {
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
export function xaRtEpiOnto(acc: unknown): unknown {
  return xaAsm(acc, movRm(15n, 5n, -32n), movRm(14n, 5n, -24n), movRm(3n, 5n, -16n), movRr(4n, 5n), pop(5n), ret());
}

/**
 * Emit a NUL-terminated 8-byte-aligned C string literal into .data under label lbl (shared by the legacy,
 * portable-runtime, and AIR XAO data emitters).
 */
export function xaRtDataCstr(lbl: unknown, text: unknown, acc: unknown): unknown {
  return xaAsm(acc, label(lbl), ascii(text), zeroBytes(1n), align8());
}

/** Emit a labeled 64-bit integer scalar word into .data. */
export function xaRtDataQ(lbl: unknown, val: unknown, acc: unknown): unknown {
  const buf = xaAsm(acc, label(lbl));
  return xaAsm(buf, quadData(val));
}

/**
 * Convert a 0-based local frame slot index to its negative rbp byte offset below the saved prologue registers
 * (shared by the legacy code generator and the buffer-based init/quote emitters).
 */
export function xaSlotOff(slot: bigint): bigint {
  const s8 = (slot * 8n);
  return (-40n - s8);
}

/**
 * Emits one static 40-byte first-class builtin closure descriptor (header 10272, entry label, arity, nenv=0, self=nil),
 * self-aligned to 8 bytes: its tagged value is address + 4, so an odd start after an unaligned record reads as tag 5.
 */
export function xaRtDataBclo(clbl: unknown, flbl: unknown, arity: unknown, acc: unknown): unknown {
  return xaAsm(acc, align8(), label(clbl), quadData(10272n), quadLabel(flbl), quadData(arity), quadData(0n), quadData(7n));
}

/** Pack an even-length list of 32-bit unsigned constants into little-endian 64-bit .data quad words. */
export function xaRtActEmitU32sOnto(xs: unknown, acc: unknown): unknown {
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
export function xaRtActShaKList(): unknown {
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
export function xaRtActEmitShaniGroupOnto(g: unknown, acc: unknown): unknown {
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
export function xaRtActEmitShaniGroupsLoop(g: unknown, acc: unknown): unknown {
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
export function xaRtActEmitShani64roundsOnto(acc: unknown): unknown {
  const __th_1 = xaAsm(acc, movdqaXx(9n, 1n), movdqaXx(10n, 2n));
  const __th_2 = xaRtActEmitShaniGroupsLoop(0n, __th_1);
  const __th_3 = xaOp2("paddd-xx", 1n, 9n, __th_2);
  return xaOp2("paddd-xx", 2n, 10n, __th_3);
}

/** Compare two equal-length strings right-to-left so label suffixes (e.g. .L123) diverge immediately. */
export function xaStrCmpRev(s1: string, s2: string, idx: bigint): bigint {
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
export function xaStrCmp(s1: string, s2: string): bigint {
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
export function xaMax2(x: unknown, y: unknown): unknown {
  if ((x > y)) {
    return x;
  } else {
    return y;
  }
}

/** Insert or update a key-value entry in an immutable Stage-0 AVL map. */
export function xaAvlPut(k: unknown, v: unknown, tr: unknown): unknown {
  return mapPut(((tr === null) ? new Map() : tr), k, v);
}

/** Look up a string key in an AVL tree, returning (t . val) if present or nil if absent. */
export function xaAvlGet(k: unknown, tr: unknown): unknown {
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
export function xaSbGet(s: unknown, sb: unknown): unknown {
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
export function xaSbPut(s: unknown, v: unknown, sb: unknown): unknown {
  return mapPut(((sb === null) ? new Map() : sb), s, v);
}

/**
 * Non-consing lookup: returns the stored value directly (nil if absent).
 * ONLY use on maps whose stored values are never nil (else absent vs nil is ambiguous).
 */
export function xaSbGetVal(s: unknown, sb: unknown): unknown {
  if ((sb === null)) {
    return null;
  } else {
    return sb.get(s);
  }
}

/** Non-consing membership test. */
export function xaSbHasP(s: unknown, sb: unknown): unknown {
  if ((sb === null)) {
    return null;
  } else {
    return al_bool(sb.has(s));
  }
}

/** Look up a label's address/entry in the assembler label map, returning (t . val) or nil. */
export function xaLblGet(lbl: unknown, ltbl: unknown): unknown {
  if ((ltbl === null)) {
    return null;
  } else {
    const v = ltbl.get(lbl);
    if ((v === null)) {
      if (ltbl.has(lbl)) {
        return cons(true, null);
      } else {
        return null;
      }
    } else {
      return cons(true, v);
    }
  }
}

/** Record a label's address/entry in the assembler label map, lazily creating the map if nil. */
export function xaLblPut(lbl: unknown, v: unknown, ltbl: unknown): unknown {
  return mapPut(((ltbl === null) ? new Map() : ltbl), lbl, v);
}

/** Map x86-64 GPR number 0..15 to its 64-bit Intel/GAS register name (rax..r15). */
export function xaRegName(r: bigint): string {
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
export function xaReg8Name(r: bigint): string {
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
export function xaReg32Name(r: bigint): string {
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
export function xaReg16Name(r: bigint): string {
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
export function xaXmmName(r: bigint): string {
  return ("xmm" + String(r));
}

/** Format a YMM AVX register index as its Intel/GAS name (ymm0..ymm15). */
export function xaYmmName(r: bigint): string {
  return ("ymm" + String(r));
}

/** Map a condition-code mnemonic string (o/b/e/l/g/...) to its 4-bit x86-64 opcode nibble 0..15. */
export function xaCcCode(cc: string): bigint {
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
export function xaHexByte(b: bigint): string {
  const u = (b & 255n);
  const off = al_wrap((u << 1n));
  return al_sub("000102030405060708090a0b0c0d0e0f101112131415161718191a1b1c1d1e1f202122232425262728292a2b2c2d2e2f303132333435363738393a3b3c3d3e3f404142434445464748494a4b4c4d4e4f505152535455565758595a5b5c5d5e5f606162636465666768696a6b6c6d6e6f707172737475767778797a7b7c7d7e7f808182838485868788898a8b8c8d8e8f909192939495969798999a9b9c9d9e9fa0a1a2a3a4a5a6a7a8a9aaabacadaeafb0b1b2b3b4b5b6b7b8b9babbbcbdbebfc0c1c2c3c4c5c6c7c8c9cacbcccdcecfd0d1d2d3d4d5d6d7d8d9dadbdcdddedfe0e1e2e3e4e5e6e7e8e9eaebecedeeeff0f1f2f3f4f5f6f7f8f9fafbfcfdfeff", off, al_wrap((off + 2n)));
}

/** Format a 16-bit integer as four little-endian lowercase hex characters. */
export function xaHexU16(n: bigint): string {
  const u = (n & 65535n);
  const b0 = (u & 255n);
  const b1 = (u >> 8n);
  return (xaHexByte(b0) + xaHexByte(b1));
}

/** Format a 32-bit integer as eight little-endian lowercase hex characters. */
export function xaHexU32(n: bigint): string {
  const u = (n & 4294967295n);
  const lo = (u & 65535n);
  const hi = (u >> 16n);
  return (xaHexU16(lo) + xaHexU16(hi));
}

/** Format a 64-bit integer as sixteen little-endian lowercase hex characters. */
export function xaHexU64(n: unknown): string {
  const lo = al_mod(n, 4294967296n);
  const diff = (n - lo);
  const q = al_div(diff, 4294967296n);
  const hi = al_mod(q, 4294967296n);
  return (xaHexU32(lo) + xaHexU32(hi));
}

/** Build a hex string of cnt zero bytes using 8-byte chunks for fast padding. */
export function xaHexZerosLoop(cnt: bigint, acc: XaIrStrList): string {
  if ((cnt <= 0n)) {
    return xaJoinRev(acc);
  } else if ((cnt >= 8n)) {
    return xaHexZerosLoop(al_wrap((cnt - 8n)), cons("0000000000000000", acc));
  } else {
    return xaHexZerosLoop(al_wrap((cnt - 1n)), cons("00", acc));
  }
}

/** Tail-recursively hex-encode bytes of an ASCII/raw string slice into a chunk accumulator. */
export function xaHexStrLoop(s: string, idx: bigint, lim: bigint, acc: XaIrStrList): string {
  if ((idx >= lim)) {
    return xaJoinRev(acc);
  } else {
    const cc = al_at(s, idx);
    return xaHexStrLoop(s, al_wrap((idx + 1n)), lim, cons(xaHexByte(cc), acc));
  }
}

/** Encode a raw byte string into lowercase hex for ELF hex output. */
export function xaHexAscii(s: string): string {
  return xaHexStrLoop(s, 0n, al_len(s), null);
}

/** Pack 1 machine-code byte into a tagged fixnum chunk (byte count 1 in bits 56..63). */
export function xaPk1(b0: bigint): bigint {
  return (72057594037927936n | (b0 & 255n));
}

/** Pack 2 machine-code bytes little-endian into a single fixnum chunk (length 2 in high byte). */
export function xaPk2(b0: bigint, b1: bigint): bigint {
  return (144115188075855872n | ((b0 & 255n) | al_wrap(((b1 & 255n) << 8n))));
}

/** Pack 3 machine-code bytes little-endian into a single fixnum chunk (length 3 in high byte). */
export function xaPk3(b0: bigint, b1: bigint, b2: bigint): bigint {
  return (216172782113783808n | ((b0 & 255n) | (al_wrap(((b1 & 255n) << 8n)) | al_wrap(((b2 & 255n) << 16n)))));
}

/** Pack 4 machine-code bytes little-endian into a single fixnum chunk (length 4 in high byte). */
export function xaPk4(b0: bigint, b1: bigint, b2: bigint, b3: bigint): bigint {
  return (288230376151711744n | ((b0 & 255n) | (al_wrap(((b1 & 255n) << 8n)) | (al_wrap(((b2 & 255n) << 16n)) | al_wrap(((b3 & 255n) << 24n))))));
}

/** Pack 5 machine-code bytes little-endian into a single fixnum chunk (length 5 in high byte). */
export function xaPk5(b0: bigint, b1: bigint, b2: bigint, b3: bigint, b4: bigint): bigint {
  return (360287970189639680n | ((b0 & 255n) | (al_wrap(((b1 & 255n) << 8n)) | (al_wrap(((b2 & 255n) << 16n)) | (al_wrap(((b3 & 255n) << 24n)) | al_wrap(((b4 & 255n) << 32n)))))));
}

/** Pack 6 machine-code bytes little-endian into a single fixnum chunk (length 6 in high byte). */
export function xaPk6(b0: bigint, b1: bigint, b2: bigint, b3: bigint, b4: bigint, b5: bigint): bigint {
  return (432345564227567616n | ((b0 & 255n) | (al_wrap(((b1 & 255n) << 8n)) | (al_wrap(((b2 & 255n) << 16n)) | (al_wrap(((b3 & 255n) << 24n)) | (al_wrap(((b4 & 255n) << 32n)) | al_wrap(((b5 & 255n) << 40n))))))));
}

/** Pack a little-endian 32-bit word into a 4-byte fixnum chunk (length 4 in bits 56..63). */
export function xaPkU32(n: bigint): bigint {
  return (288230376151711744n | (n & 4294967295n));
}

/** Pack 1 prefix/opcode byte followed by a little-endian 32-bit word into a 5-byte fixnum chunk. */
export function xaPk1U32(b0: bigint, n: bigint): bigint {
  return (360287970189639680n | ((b0 & 255n) | al_wrap(((n & 4294967295n) << 8n))));
}

/** Pack 2 prefix/opcode bytes followed by a little-endian 32-bit word into a 6-byte fixnum chunk. */
export function xaPk2U32(b0: bigint, b1: bigint, n: bigint): bigint {
  return (432345564227567616n | ((b0 & 255n) | (al_wrap(((b1 & 255n) << 8n)) | al_wrap(((n & 4294967295n) << 16n)))));
}

/** Pack 3 prefix/opcode/ModRM bytes followed by a little-endian 32-bit word into a 7-byte fixnum chunk. */
export function xaPk3U32(b0: bigint, b1: bigint, b2: bigint, n: bigint): bigint {
  return (504403158265495552n | ((b0 & 255n) | (al_wrap(((b1 & 255n) << 8n)) | (al_wrap(((b2 & 255n) << 16n)) | al_wrap(((n & 4294967295n) << 24n))))));
}

/** Emit a 64-bit little-endian integer as two 4-byte packed chunks onto the raw byte stream. */
export function xaPushU64Raw(n: unknown, acc: unknown): unknown {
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
export function xaPushNopsRaw(cnt: unknown, acc: unknown): unknown {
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
export function xaU32Fits(n: unknown): unknown {
  return (al_bool((n >= 0n)) && al_bool((n <= 4294967295n)));
}

/** Test whether an integer fits in signed 32-bit range [-2^31, 2^31 - 1]. */
export function xaI32Fits(n: unknown): unknown {
  return (al_bool((n >= -2147483648n)) && al_bool((n <= 2147483647n)));
}

/** Assert that a displacement, immediate, or branch offset fits in signed 32-bit range. */
export function xaChkI32(n: unknown, ctx: unknown): unknown {
  if (al_truthy(xaI32Fits(n))) {
    return n;
  } else {
    throw new Error(("32-bit immediate/disp/rel out of range: " + ctx));
  }
}

/** Verifies a signed 32-bit relocation fits in `i32`, formatting the label name only on overflow to keep the hot path allocation-free. */
export function xaChkI32Lbl(n: unknown, lbl: unknown): unknown {
  if (((n >= -2147483648n) && (n <= 2147483647n))) {
    return n;
  } else {
    throw new Error(("32-bit immediate/disp/rel out of range: " + xaGasLbl(lbl)));
  }
}

/** Test whether a displacement, immediate, or short-branch offset fits in signed 8-bit [-128, 127]. */
export function xaI8Fits(n: bigint): boolean {
  return (al_bool((n >= -128n)) && al_bool((n <= 127n)));
}

/** Return 1 if register index is extended (r8..r15 / xmm8..xmm15), else 0 for REX/VEX encoding. */
export function xaRegHi(r: bigint): bigint {
  if ((r >= 8n)) {
    return 1n;
  } else {
    return 0n;
  }
}

/** Extract the low 3-bit hardware register encoding field (0..7). */
export function xaRegLo(r: bigint): bigint {
  return (r & 7n);
}

/** Compose an x86-64 REX prefix byte (0x40 | W<<3 | R<<2 | X<<1 | B). */
export function xaRex(w: bigint, r: bigint, x: bigint, b: bigint): bigint {
  return (64n | (al_wrap((w << 3n)) | (al_wrap((r << 2n)) | (al_wrap((x << 1n)) | b))));
}

/** Encodes a 64-bit x86-64 REX.W (`0x48`) prefix byte with `R` and `B` high-register bits and `X=0`. */
export function xaRexW1(rhi: bigint, bhi: bigint): bigint {
  return (72n | (al_wrap((rhi << 2n)) | bhi));
}

/** Encodes an x86-64 REX prefix byte with configurable `W`, `R`, and `B` bits and `X=0`. */
export function xaRexRb(w: bigint, rhi: bigint, bhi: bigint): bigint {
  return ((64n | al_wrap((w << 3n))) | (al_wrap((rhi << 2n)) | bhi));
}

/** Encodes a 64-bit REX.W (`0x48`) prefix byte with only the `B` register-extension bit set. */
export function xaRexB(bhi: bigint): bigint {
  return (72n | bhi);
}

/** Compose an x86-64 ModR/M byte (mod<<6 | reg<<3 | rm). */
export function xaModrm(m: bigint, reg: bigint, rm: bigint): bigint {
  return (al_wrap((m << 6n)) | (al_wrap((reg << 3n)) | rm));
}

/**
 * O1 streaming peephole emitter: folds push/pop, jmp-to-next-label, redundant movs, and dead imm loads.
 * It has no lookahead, so only flag-preserving shifts by 0 are dropped here (never `add/sub/or/xor r, 0`).
 */
export function xaPeepEmit(ins: unknown, acc: unknown): unknown {
  const op2 = head(ins);
  if ((acc === null)) {
    switch (op2) {
      case 1n:
      case 94n:
      {
        if ((nth(1n, ins) === nth(2n, ins))) {
          return acc;
        } else {
          return cons(ins, acc);
        }
      }
      case 34n:
      case 35n:
      case 36n:
      {
        if (al_equal(nth(2n, ins), 0n)) {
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
        if ((((op1 === 7n) || (op1 === 8n)) && al_equal(nth(1n, prev), nth(1n, ins)))) {
          return cons(ins, tail(acc));
        } else {
          return cons(ins, acc);
        }
      }
      case 1n:
      {
        if ((nth(1n, ins) === nth(2n, ins))) {
          return acc;
        } else if ((op1 === 1n)) {
          return xaPeepFoldMovmov(prev, ins, acc);
        } else if (((op1 === 4n) && (nth(1n, prev) === nth(1n, ins)))) {
          return xaPeepEmit(ins, tail(acc));
        } else {
          return cons(ins, acc);
        }
      }
      case 2n:
      {
        if (((op1 === 3n) &&
          (nth(1n, prev) === 5n) &&
          (nth(2n, ins) === 5n) &&
          (nth(2n, prev) === nth(3n, ins)))) {
          return xaPeepFoldStoreload(nth(3n, prev), nth(1n, ins), acc);
        } else if (((op1 === 2n) &&
          (nth(1n, prev) === nth(1n, ins)) &&
          (nth(2n, prev) === nth(2n, ins)) &&
          (nth(3n, prev) === nth(3n, ins)) &&
          (!(nth(1n, prev) === nth(2n, prev))))) {
          return acc;
        } else {
          if ((nth(2n, ins) === 5n)) {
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
        if ((((op1 === 4n) || (op1 === 1n)) && (nth(1n, prev) === nth(1n, ins)))) {
          return xaPeepEmit(ins, tail(acc));
        } else {
          return cons(ins, acc);
        }
      }
      case 34n:
      case 35n:
      case 36n:
      {
        if (al_equal(nth(2n, ins), 0n)) {
          return acc;
        } else {
          return cons(ins, acc);
        }
      }
      case 19n:
      {
        if ((op1 === 18n)) {
          return xaPeepFoldPp(nth(1n, prev), nth(1n, ins), tail(acc));
        } else {
          return cons(ins, acc);
        }
      }
      case 79n:
      {
        if (((op1 === 79n) && (nth(1n, prev) === nth(1n, ins)) && (nth(2n, prev) === nth(2n, ins)))) {
          return acc;
        } else {
          return cons(ins, acc);
        }
      }
      case 80n:
      {
        if ((((op1 === 79n) && (nth(1n, prev) === nth(2n, ins)) && (nth(2n, prev) === nth(1n, ins))) ||
          ((op1 === 80n) && (nth(1n, prev) === nth(1n, ins)) && (nth(2n, prev) === nth(2n, ins))))) {
          return acc;
        } else {
          return cons(ins, acc);
        }
      }
      case 94n:
      {
        if ((nth(1n, ins) === nth(2n, ins))) {
          return acc;
        } else if (((op1 === 94n) &&
          (((nth(1n, prev) === nth(2n, ins)) && (nth(2n, prev) === nth(1n, ins))) ||
            ((nth(1n, prev) === nth(1n, ins)) && (nth(2n, prev) === nth(2n, ins)))))) {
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
export function xaPeepFoldMovmov(prev: unknown, ins: unknown, acc: unknown): unknown {
  const p1 = nth(1n, prev);
  const p2 = nth(2n, prev);
  const i1 = nth(1n, ins);
  const i2 = nth(2n, ins);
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
export function xaPeepFoldPp(src: unknown, dst: unknown, acc: unknown): unknown {
  if ((src === dst)) {
    return acc;
  } else {
    return xaPeepEmit([1n, dst, src], acc);
  }
}

/** Forward a value stored to [rbp+off] directly into an immediate reload from the same stack slot. */
export function xaPeepFoldStoreload(sreg: unknown, dreg: unknown, acc: unknown): unknown {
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
export function xaPeepNopP(ins: unknown): unknown {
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
export function xaPeepLoop(xs: unknown, acc: unknown): unknown {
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
export function xaPeephole(insts: unknown): unknown {
  const res = xaPeepLoop(insts, null);
  if (al_eq(res, sym("xa-need-norm"))) {
    return xaPeepLoop(xaNormInstsLoop(insts, null), null);
  } else {
    return res;
  }
}

/** Identify data/alignment pseudo-ops (opcodes 46..51) that must survive dead-code stripping at O2. */
export function xaO2PseudoP(op: unknown): unknown {
  return (al_bool((op >= 46n)) && al_bool((op <= 51n)));
}

/** Identify unconditional control-flow terminators (jmp, jmp-s, ret, jmp-r) that start dead-code regions at O2. */
export function xaO2TermP(op: unknown): unknown {
  return (
    al_bool((op === 7n)) ||
    (al_bool((op === 8n)) || (al_bool((op === 21n)) || al_bool((op === 60n))))
  );
}

/** Test whether an instruction is a direct jmp or jcc targeting a specific label. */
export function xaO2BranchToP(ins: unknown, lbl: unknown): unknown {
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
export function xaO2OverwritesRegP(ins: unknown, reg: unknown): unknown {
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
export function xaO2SkipLabels(xs: unknown): unknown {
  if ((xs === null)) {
    return null;
  } else if (al_eq(head(head(xs)), 0n)) {
    return xaO2SkipLabels(tail(xs));
  } else {
    return xs;
  }
}

/** Promote a small jump-threading alist to a hash map when more than 8 labels are recorded. */
export function xaO2FwdAlistToMap(xs: unknown, m: unknown): unknown {
  if ((xs === null)) {
    return m;
  } else {
    const e = head(xs);
    return xaO2FwdAlistToMap(tail(xs), mapPut(m, head(e), tail(e)));
  }
}

/** Insert a label -> forward-target entry into the O2 jump-threading table (alist for <=8 entries, hash map above). */
export function xaO2FwdPut(lbl: unknown, val: unknown, tbl: unknown, cnt: unknown): unknown {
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
export function xaO2BuildFwdLoop(xs: unknown, tbl: unknown, cnt: unknown): unknown {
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
export function xaO2ResolveLbl(lbl: unknown, ftbl: unknown, hops: unknown, isjmp: unknown): unknown {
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
export function xaO2ThreadInst(ins: unknown, ftbl: unknown): unknown {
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
export function xaPeepFwdDst(x: unknown): unknown {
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
export function xaPeepFwdFind(xs: unknown, off: unknown, k: unknown, wmask: unknown): unknown {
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
export function xaPeepFwdStoreload2(ins: unknown, acc: unknown): unknown {
  if (((acc === null) || (!(nth(2n, ins) === 5n)))) {
    return null;
  } else {
    const sr = xaPeepFwdFind(acc, nth(3n, ins), 8n, 0n);
    if ((sr === null)) {
      return null;
    } else if ((sr === nth(1n, ins))) {
      return acc;
    } else {
      return cons([1n, nth(1n, ins), sr], acc);
    }
  }
}

/** O2 peephole rule folding dead lea overwrites and combining lea + mov-rm/lea displacements within i32. */
export function xaPeepO2FoldLea(prev: unknown, ins: unknown, op2: unknown, acc: unknown, rem: unknown): unknown {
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
export function xaPeepOpModifiesRegP(ins: unknown, reg: unknown): unknown {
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
export function xaPeepEflagsSafeNextP(ins: unknown): unknown {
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
export function xaPeepEflagsDeadP(xs: unknown, depth: unknown): unknown {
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

/**
 * Detect `add/sub/or/xor r, 0`: its only effect is on EFLAGS, so it is droppable only when the next real
 * instruction overwrites EFLAGS without reading them (else `je`/`jo`/`setcc` would observe stale flags).
 */
export function xaPeepDeadZeroAluP(ins: unknown, nextIns: unknown): unknown {
  const op = head(ins);
  return (
    ((op === 11n) || (op === 12n) || (op === 32n) || (op === 33n))
      ? (al_equal(nth(2n, ins), 0n) ? xaPeepEflagsSafeNextP(nextIns) : null)
      : null
  );
}

/** Scan lookahead instruction stream skipping nops and align directives to find the next real instruction. */
export function xaPeepNextRealIns(xs: unknown): unknown {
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
export function xaPeepO2DeadBeforeStore(prev: unknown, ins: unknown, acc: unknown, rem: unknown): unknown {
  if ((tail(acc) === null)) {
    return null;
  } else {
    const prev2 = head(tail(acc));
    const op2a = head(prev2);
    if (((op2a === 1n) || (op2a === 4n) || (op2a === 14n) || ((op2a === 2n) && (nth(2n, prev2) === 5n)))) {
      const ra = nth(1n, prev2);
      const op1 = head(prev);
      if ((al_truthy(xaO2OverwritesRegP(ins, ra)) &&
        (!(nth(1n, prev) === ra)) &&
        ((op1 === 142n) || (!(nth(3n, prev) === ra))))) {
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
export function xaPeepO2EmitMov(prev: unknown, ins: unknown, acc: unknown, rem: unknown): unknown {
  const op1 = head(prev);
  if ((op1 === 1n)) {
    return xaPeepO2FoldMovmov(prev, ins, acc, rem);
  } else if ((op1 === 14n)) {
    return xaPeepO2FoldLea(prev, ins, 1n, acc, rem);
  } else if (((op1 === 4n) && (nth(1n, prev) === nth(1n, ins)) && (!(nth(2n, ins) === nth(1n, ins))))) {
    return xaPeepO2Emit(ins, tail(acc), rem);
  } else if (((op1 === 2n) &&
    (nth(2n, prev) === 5n) &&
    (nth(1n, prev) === nth(1n, ins)) &&
    (!(nth(2n, ins) === nth(1n, ins))))) {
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
export function xaPeepO2ZeroRi(ins: unknown, acc: unknown, rem: unknown): unknown {
  if ((al_equal(nth(2n, ins), 0n) &&
    (!(pairp(rem) &&
      (al_truthy(xaO2OverwritesRegP(head(rem), nth(1n, ins))) ||
        ((head(head(rem)) === 1n) && (nth(2n, head(rem)) === nth(1n, ins)))))) &&
    al_truthy(xaPeepEflagsDeadP(rem, 3n)))) {
    return cons([27n, nth(1n, ins), nth(1n, ins)], acc);
  } else {
    return cons(ins, acc);
  }
}

/**
 * Primary O2 streaming peephole emitter adding label branch-fallthrough elimination, base forwarding, and lea folding.
 * EFLAGS-visible rewrites (zero-imm ALU elision, add/sub/shl/sar folds) lazily inspect `rem` for a flag-killing next instruction.
 */
export function xaPeepO2Emit(ins: unknown, acc: unknown, rem: unknown): unknown {
  const op2 = head(ins);
  if ((acc === null)) {
    if ((op2 === 4n)) {
      return xaPeepO2ZeroRi(ins, acc, rem);
    } else if ((((op2 === 11n) || (op2 === 12n) || (op2 === 32n) || (op2 === 33n)) &&
      al_equal(nth(2n, ins), 0n) &&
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
        if ((nth(1n, ins) === nth(2n, ins))) {
          return acc;
        } else if (((!(tail(acc) === null)) && (head(head(tail(acc))) === 1n))) {
          const prev2 = head(tail(acc));
          const ra = nth(1n, prev2);
          const rb = nth(2n, prev2);
          const i1 = nth(1n, ins);
          const i2 = nth(2n, ins);
          if (((((i1 === rb) && (i2 === ra)) || ((i1 === ra) && (i2 === rb))) &&
            (xaPeepOpModifiesRegP(prev, ra) === null) &&
            (xaPeepOpModifiesRegP(prev, rb) === null))) {
            return acc;
          } else {
            return xaPeepO2EmitMov(prev, ins, acc, rem);
          }
        } else {
          return xaPeepO2EmitMov(prev, ins, acc, rem);
        }
      }
      case 2n:
      {
        if ((op1 === 1n)) {
          if (((nth(1n, prev) === nth(1n, ins)) && (nth(1n, prev) === nth(2n, ins)))) {
            return xaPeepO2Emit([2n, nth(1n, ins), nth(2n, prev), nth(3n, ins)], tail(acc), rem);
          } else {
            return xaPeepO2EmitCopy3(prev, ins, acc, rem);
          }
        } else if ((op1 === 14n)) {
          return xaPeepO2FoldLea(prev, ins, 2n, acc, rem);
        } else if (((op1 === 3n) &&
          (nth(1n, prev) === 5n) &&
          (nth(2n, ins) === 5n) &&
          (nth(2n, prev) === nth(3n, ins)))) {
          return xaPeepO2FoldStoreload(nth(3n, prev), nth(1n, ins), acc, rem);
        } else if (((op1 === 2n) &&
          (nth(1n, prev) === nth(1n, ins)) &&
          (nth(2n, prev) === nth(2n, ins)) &&
          (nth(3n, prev) === nth(3n, ins)) &&
          (!(nth(1n, prev) === nth(2n, prev))))) {
          return acc;
        } else {
          const ds = (((op1 === 3n) || (op1 === 142n)) ? xaPeepO2DeadBeforeStore(prev, ins, acc, rem) : null);
          if ((!(ds === null))) {
            return ds;
          } else if ((nth(2n, ins) === 5n)) {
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
        if (((op1 === 1n) && (nth(3n, ins) === nth(1n, prev)) && (!(nth(1n, prev) === nth(2n, prev))))) {
          return cons([3n, nth(1n, ins), nth(2n, ins), nth(2n, prev)], acc);
        } else if (((op1 === 2n) &&
          (nth(2n, prev) === 5n) &&
          (nth(1n, ins) === 5n) &&
          (nth(1n, prev) === nth(3n, ins)) &&
          (nth(3n, prev) === nth(2n, ins)) &&
          (!(nth(1n, prev) === 5n)))) {
          return acc;
        } else if (((op1 === 3n) &&
          (nth(1n, prev) === 5n) &&
          (nth(1n, ins) === 5n) &&
          (nth(2n, prev) === nth(2n, ins)))) {
          return xaPeepO2Emit(ins, tail(acc), rem);
        } else {
          return cons(ins, acc);
        }
      }
      case 4n:
      {
        if ((op1 === 14n)) {
          return xaPeepO2FoldLea(prev, ins, 4n, acc, rem);
        } else if (((op1 === 4n) && (nth(1n, prev) === nth(1n, ins)))) {
          return xaPeepO2Emit(ins, tail(acc), rem);
        } else if ((op1 === 1n)) {
          if ((nth(1n, prev) === nth(1n, ins))) {
            return xaPeepO2Emit(ins, tail(acc), rem);
          } else {
            return xaPeepO2EmitCopy3(prev, ins, acc, rem);
          }
        } else if (((op1 === 2n) && (nth(2n, prev) === 5n) && (nth(1n, prev) === nth(1n, ins)))) {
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
        if ((al_equal(nth(2n, ins), 0n) && al_truthy(xaPeepEflagsSafeNextP(xaPeepNextRealIns(rem))))) {
          return acc;
        } else if (((op1 === 11n) &&
          (nth(1n, prev) === nth(1n, ins)) &&
          al_truthy(xaPeepEflagsSafeNextP(xaPeepNextRealIns(rem))))) {
          const sum_2 = (nth(2n, prev) + nth(2n, ins));
          if (al_equal(sum_2, 0n)) {
            return tail(acc);
          } else if (al_truthy(xaI32Fits(sum_2))) {
            return xaPeepO2Emit([11n, nth(1n, ins), sum_2], tail(acc), rem);
          } else {
            return cons(ins, acc);
          }
        } else {
          return cons(ins, acc);
        }
      }
      case 12n:
      {
        if ((al_equal(nth(2n, ins), 0n) && al_truthy(xaPeepEflagsSafeNextP(xaPeepNextRealIns(rem))))) {
          return acc;
        } else if (((op1 === 12n) &&
          (nth(1n, prev) === nth(1n, ins)) &&
          al_truthy(xaPeepEflagsSafeNextP(xaPeepNextRealIns(rem))))) {
          const sum_2 = (nth(2n, prev) + nth(2n, ins));
          if (al_equal(sum_2, 0n)) {
            return tail(acc);
          } else if (al_truthy(xaI32Fits(sum_2))) {
            return xaPeepO2Emit([12n, nth(1n, ins), sum_2], tail(acc), rem);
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
          if (((nth(1n, prev) === nth(1n, ins)) && (nth(1n, prev) === nth(2n, ins)))) {
            return xaPeepO2Emit([14n, nth(1n, ins), nth(2n, prev), nth(3n, ins)], tail(acc), rem);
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
          return xaPeepO2FoldPp(nth(1n, prev), nth(1n, ins), tail(acc), rem);
        } else {
          return cons(ins, acc);
        }
      }
      case 31n:
      {
        if (((op1 === 31n) && (nth(1n, prev) === nth(1n, ins)))) {
          const k = (nth(2n, prev) & nth(2n, ins));
          return xaPeepO2Emit([31n, nth(1n, ins), k], tail(acc), rem);
        } else {
          return cons(ins, acc);
        }
      }
      case 34n:
      {
        if (al_equal(nth(2n, ins), 0n)) {
          return acc;
        } else if (((op1 === 34n) &&
          (nth(1n, prev) === nth(1n, ins)) &&
          al_truthy(xaPeepEflagsSafeNextP(xaPeepNextRealIns(rem))))) {
          const k1 = nth(2n, prev);
          const k2 = nth(2n, ins);
          const sum_2 = (k1 + k2);
          if (((k1 > 0n) && (k1 < 64n) && (k2 > 0n) && (k2 < 64n) && (sum_2 < 64n))) {
            return xaPeepO2Emit([34n, nth(1n, ins), sum_2], tail(acc), rem);
          } else {
            return cons(ins, acc);
          }
        } else {
          return cons(ins, acc);
        }
      }
      case 36n:
      {
        if (al_equal(nth(2n, ins), 0n)) {
          return acc;
        } else if (((op1 === 36n) &&
          (nth(1n, prev) === nth(1n, ins)) &&
          al_truthy(xaPeepEflagsSafeNextP(xaPeepNextRealIns(rem))))) {
          const k1 = nth(2n, prev);
          const k2 = nth(2n, ins);
          const sum_2 = (k1 + k2);
          if (((k1 > 0n) && (k1 < 64n) && (k2 > 0n) && (k2 < 64n) && (sum_2 < 64n))) {
            return xaPeepO2Emit([36n, nth(1n, ins), sum_2], tail(acc), rem);
          } else {
            return cons(ins, acc);
          }
        } else {
          return cons(ins, acc);
        }
      }
      case 35n:
      {
        if (al_equal(nth(2n, ins), 0n)) {
          return acc;
        } else {
          return cons(ins, acc);
        }
      }
      case 32n:
      case 33n:
      {
        if ((al_equal(nth(2n, ins), 0n) && al_truthy(xaPeepEflagsSafeNextP(xaPeepNextRealIns(rem))))) {
          return acc;
        } else {
          return cons(ins, acc);
        }
      }
      case 79n:
      {
        if (((op1 === 79n) && (nth(1n, prev) === nth(1n, ins)) && (nth(2n, prev) === nth(2n, ins)))) {
          return acc;
        } else {
          return cons(ins, acc);
        }
      }
      case 80n:
      {
        if ((((op1 === 79n) && (nth(1n, prev) === nth(2n, ins)) && (nth(2n, prev) === nth(1n, ins))) ||
          ((op1 === 80n) && (nth(1n, prev) === nth(1n, ins)) && (nth(2n, prev) === nth(2n, ins))))) {
          return acc;
        } else {
          return cons(ins, acc);
        }
      }
      case 94n:
      {
        if (((op1 === 94n) &&
          (((nth(1n, prev) === nth(2n, ins)) && (nth(2n, prev) === nth(1n, ins))) ||
            ((nth(1n, prev) === nth(1n, ins)) && (nth(2n, prev) === nth(2n, ins)))))) {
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

/** Drop redundant jumps/conditional branches immediately preceding their target label (even across align16). */
export function xaPeepO2EmitLbl(ins: unknown, acc: unknown, rem: unknown): unknown {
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
export function xaPeepO2Copy3SrcP(op: unknown): unknown {
  return (
    al_bool((op === 1n)) ||
    (
      al_bool((op === 2n)) ||
      (al_bool((op === 14n)) || (al_bool((op === 4n)) || al_bool((op === 16n))))
    )
  );
}

/** Retarget a producer instruction directly to the final destination register in O2 copy3 folding. */
export function xaPeepO2Copy3Rewrite(prev2: unknown, rc: unknown): unknown {
  const op2a = head(prev2);
  if (((op2a === 2n) || (op2a === 14n))) {
    return [op2a, rc, nth(2n, prev2), nth(3n, prev2)];
  } else {
    return [op2a, rc, nth(2n, prev2)];
  }
}

/** Identify register-immediate ALU/shift opcodes eligible for O2 `mov rA,rB; op rA,imm; mov rB,rA; kill rA` folding. */
export function xaPeepO2AluRiP(op: unknown): unknown {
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
export function xaPeepO2EmitCopy3(prev: unknown, ins: unknown, acc: unknown, rem: unknown): unknown {
  if (((!(tail(acc) === null)) && (head(prev) === 1n))) {
    const prev2 = head(tail(acc));
    const op2a = head(prev2);
    if ((al_truthy(xaPeepO2Copy3SrcP(op2a)) &&
      (nth(2n, prev) === nth(1n, prev2)) &&
      (!(nth(1n, prev) === nth(2n, prev))) &&
      al_truthy(xaO2OverwritesRegP(ins, nth(1n, prev2))))) {
      const rc = nth(1n, prev);
      if (((op2a === 1n) && (rc === nth(2n, prev2)))) {
        return xaPeepO2Emit(ins, tail(tail(acc)), rem);
      } else {
        return xaPeepO2Emit(ins, cons(xaPeepO2Copy3Rewrite(prev2, rc), tail(tail(acc))), rem);
      }
    } else if ((al_truthy(xaPeepO2AluRiP(op2a)) &&
      (nth(2n, prev) === nth(1n, prev2)) &&
      (!(nth(1n, prev) === nth(2n, prev))) &&
      (!(tail(tail(acc)) === null)) &&
      al_truthy(xaO2OverwritesRegP(ins, nth(1n, prev2))))) {
      const prev3 = head(tail(tail(acc)));
      if (((head(prev3) === 1n) &&
        (nth(1n, prev3) === nth(1n, prev2)) &&
        (nth(2n, prev3) === nth(1n, prev)))) {
        return xaPeepO2Emit(ins, cons([op2a, nth(1n, prev), nth(2n, prev2)], tail(tail(tail(acc)))), rem);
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
export function xaPeepO2FoldMovmov(prev: unknown, ins: unknown, acc: unknown, rem: unknown): unknown {
  const p1 = nth(1n, prev);
  const p2 = nth(2n, prev);
  const i1 = nth(1n, ins);
  const i2 = nth(2n, ins);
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
export function xaPeepO2FoldPp(src: unknown, dst: unknown, acc: unknown, rem: unknown): unknown {
  if ((src === dst)) {
    return acc;
  } else {
    return xaPeepO2Emit([1n, dst, src], acc, rem);
  }
}

/** Forward a stored rbp stack value directly into a subsequent reload during O2 peephole. */
export function xaPeepO2FoldStoreload(sreg: unknown, dreg: unknown, acc: unknown, rem: unknown): unknown {
  if ((sreg === dreg)) {
    return acc;
  } else {
    return xaPeepO2Emit([1n, dreg, sreg], acc, rem);
  }
}

/** Canonicalize zero-offset (lea-rm dst src 0) into (mov-rr dst src) so O2 copy folds apply. */
export function xaPeepO2NormLea(ins: unknown): unknown {
  if (((head(ins) === 14n) && (nth(3n, ins) === 0n))) {
    return [1n, nth(1n, ins), nth(2n, ins)];
  } else {
    return ins;
  }
}

/** Tail-recursively run one O2 pass combining dead-code elimination, jump threading, and peephole folding. */
export function xaPeepO2Loop(xs: unknown, acc: unknown, ftbl: unknown, dead: unknown, chg: unknown): unknown {
  if ((xs === null)) {
    return cons(reverse(acc), chg);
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
        case 1n:
        {
          if ((nth(1n, orig) === nth(2n, orig))) {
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
          const i0 = ((nth(3n, orig) === 0n) ? [1n, nth(1n, orig), nth(2n, orig)] : orig);
          if (((head(i0) === 1n) && (nth(1n, i0) === nth(2n, i0)))) {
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
          if (al_equal(nth(2n, orig), 0n)) {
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
          if (al_equal(nth(2n, orig), 0n)) {
            return xaPeepO2Loop(r1, acc, ftbl, null, true);
          } else {
            return xaPeepO2Loop(r1, cons(orig, acc), ftbl, null, chg);
          }
        }
        case 94n:
        {
          if ((nth(1n, orig) === nth(2n, orig))) {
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
        case 60n:
        {
          return xaPeepO2Loop(r1, cons(orig, acc), ftbl, true, chg);
        }
        default:
        {
          return xaPeepO2Loop(r1, cons(orig, acc), ftbl, null, chg);
        }
      }
    }
  }
}

/** Runs one `-O2` IR peephole/jump-threading/DCE pass and returns `(insts . changed-p)` so `xa-peephole-o2` skips redundant passes. */
export function xaPeepO2PassChg(insts: unknown): unknown {
  const ftbl = xaO2BuildFwdLoop(insts, null, 0n);
  if (al_eq(ftbl, sym("xa-need-norm"))) {
    const n = xaNormInstsLoop(insts, null);
    const ftbl2 = xaO2BuildFwdLoop(n, null, 0n);
    return xaPeepO2Loop(n, null, ftbl2, null, null);
  } else {
    return xaPeepO2Loop(insts, null, ftbl, null, null);
  }
}

/** Build the jump-threading table and execute one full O2 optimization pass over an IR stream. */
export function xaPeepO2Pass(insts: unknown): unknown {
  return head(xaPeepO2PassChg(insts));
}

/** Run two consecutive O2 peephole/threading/DCE passes so secondary simplifications converge. */
export function xaPeepholeO2(insts: unknown): unknown {
  const p1 = xaPeepO2PassChg(insts);
  if (al_truthy(tail(p1))) {
    return xaPeepO2Pass(head(p1));
  } else {
    return head(p1);
  }
}

/** Bitmask with bits 0..k-1 set: the GC slots a running count of k scans. */
export function xaGcdLowmask(k: unknown): unknown {
  if ((k <= 0n)) {
    return 0n;
  } else {
    return al_wrap((al_wrap((1n << (k & 63n))) - 1n));
  }
}

/** Count of slots needed to cover a slot mask: one plus the index of its highest set bit (0 when empty). */
export function xaGcdHibit(m: unknown, i: unknown): unknown {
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
export function xaGcdMemop(ins: unknown): unknown {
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
export function xaGcdRegpos(op: unknown): unknown {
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
export function xaGcdRegAtP(ins: unknown, poss: unknown, r: unknown): unknown {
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
export function xaGcdRangeMask(lo: unknown, w: unknown, n: unknown): unknown {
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
export function xaGcdWindowOkP(ins: unknown, regs: unknown): unknown {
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
export function xaGcdScratchRegP(r: unknown): unknown {
  return xaSysMemq(r, [0n, 1n, 2n, 6n, 7n, 8n, 9n, 10n, 11n]);
}

/** Jump tables emitted to the data section, as label -> list of target labels (data entries in forward order). */
export function xaGcdJtables(ds: unknown, cur: unknown, acc: unknown): unknown {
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
export function xaGcdNewData(cur: unknown, old: unknown, acc: unknown): unknown {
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
export function xaGcdLabelIds(xs: unknown, chunks: unknown, k: unknown, ids: unknown, leas: unknown, jr: unknown): unknown {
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
export function xaGcdLocalIds(ls: unknown, ids: unknown, acc: unknown): unknown {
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
export function xaGcdJtTouchP(ins: unknown, rb: unknown): unknown {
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
export function xaGcdJtGapOkP(xs: unknown, jins: unknown, rb: unknown, k: unknown): unknown {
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
export function xaGcdJtMatchP(tail_2: unknown, jins: unknown): unknown {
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
export function xaGcdTableIds(ls: unknown, ids: unknown, acc: unknown): unknown {
  if ((ls === null)) {
    return acc;
  } else if (ids.has(head(ls))) {
    return xaGcdTableIds(tail(ls), ids, cons(ids.get(head(ls)), acc));
  } else {
    return sym("all");
  }
}

/** Copy the forward state with field k replaced. */
export function xaGcdSt(st: unknown, k: unknown, v: unknown): unknown {
  return mapPut(st, k, v);
}

/** Flush the pending GC slot effects as an event. */
export function xaGcdFlush(gen: unknown, kill: unknown, evs: unknown): unknown {
  if (((gen === 0n) && (kill === 0n))) {
    return evs;
  } else {
    return cons([0n, gen, kill], evs);
  }
}

/** Effect of an rbp-based memory operand (base disp width kind) or 'bail: (gen kill st). */
export function xaGcdFwdRbp(ins: unknown, i: unknown, mo: unknown, gen: unknown, kill: unknown, st: unknown): unknown {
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
export function xaGcdFwdMem(ins: unknown, i: unknown, gen: unknown, kill: unknown, st: unknown): unknown {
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
export function xaGcdFwdGen(xs: unknown, i: unknown, gen: unknown, kill: unknown, evs: unknown, st: unknown): unknown {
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
export function xaGcdFwdExit(xs: unknown, i: unknown, gen: unknown, kill: unknown, evs: unknown, st: unknown): unknown {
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
export function xaGcdFwd(xs: unknown, i: unknown, gen: unknown, kill: unknown, evs: unknown, st: unknown): unknown {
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
export function xaGcdLv(t1: unknown, k: unknown, cur: unknown, old: unknown): unknown {
  const d = al_wrap((t1 - k));
  if (((d >= 0n) && (d < 48n))) {
    return nth(d, cur);
  } else {
    return al_wrap((-1n - al_vec_ref(old, t1)));
  }
}

/** Union of the live-ins of a list of label ids as (mask . stale-p). */
export function xaGcdLvUnion(ts: unknown, k: unknown, cur: unknown, old: unknown, acc: unknown, stale: unknown): unknown {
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
export function xaGcdIota(n: unknown, acc: unknown): unknown {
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
export function xaGcdBwd(evs: unknown, live: unknown, k: unknown, cur: unknown, recs: unknown, bs: unknown): unknown {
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
export function xaGcdSolve(evs: unknown, nl: unknown, hids: unknown, old: unknown, n: unknown): unknown {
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
export function xaGcdZeros(k: unknown, acc: unknown): unknown {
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
export function xaGcdDecide(recs: unknown, l: unknown, rg: unknown, base: unknown, acc: unknown): unknown {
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
export function xaGcdEmitFills(m: unknown, i: unknown, acc: unknown): unknown {
  if ((m === 0n)) {
    return acc;
  } else if (((m & 1n) === 1n)) {
    return xaGcdEmitFills((m >> 1n), al_wrap((i + 1n)), cons([142n, 5n, al_wrap((-16n - al_wrap((8n * i)))), 7n], acc));
  } else {
    return xaGcdEmitFills((m >> 1n), al_wrap((i + 1n)), acc);
  }
}

/** Instruction indices of the labels, in id order (label events arrive in reverse program order, highest id first). */
export function xaGcdLabelPos(evs: unknown, acc: unknown): unknown {
  if ((evs === null)) {
    return acc;
  } else if (al_eq(al_vec_ref(head(evs), 0n), 1n)) {
    return xaGcdLabelPos(tail(evs), cons(al_vec_ref(head(evs), 2n), acc));
  } else {
    return xaGcdLabelPos(tail(evs), acc);
  }
}

/** Smallest index among label ids TS whose position is at or before instruction i, or -1. */
export function xaGcdMinBack(ts: unknown, pos: unknown, i: unknown, acc: unknown): unknown {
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
export function xaGcdBackEdges(evs: unknown, pos: unknown, hids: unknown, all: unknown, acc: unknown): unknown {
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
export function xaGcdLoopHeadP(q: unknown, ivs: unknown, cold: unknown): unknown {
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
export function xaGcdLoopFloor(recs: unknown, cold: unknown, ivs: unknown, pos: unknown, m: unknown): unknown {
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
export function xaGcdNeedsAboveP(recs: unknown, m: unknown): unknown {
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
export function xaGcdRewrite(xs: unknown, chunks: unknown, i: unknown, plan: unknown, acc: unknown): unknown {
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

/** Push instruction chunks unchanged onto a reversed accumulator. */
export function xaGcdPushChunks(chunks: unknown, acc: unknown): unknown {
  if ((chunks === null)) {
    return acc;
  } else {
    return xaGcdPushChunks(tail(chunks), xaRevPrepend(head(chunks), acc));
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
export function xaGcdRun(chunks: unknown, ns: unknown, base: unknown, dnew: unknown, dold: unknown, nogc: unknown, cold: unknown): unknown {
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
export function xaGasMem(base: bigint, disp: bigint): string {
  const bn = xaRegName(base);
  if (al_equal(disp, 0n)) {
    return xaCat3("[", bn, "]");
  } else if ((disp > 0n)) {
    return xaCat5("[", bn, " + ", String(disp), "]");
  } else {
    const negd = (0n - disp);
    return xaCat5("[", bn, " - ", String(negd), "]");
  }
}

/** Format a scaled SIB [base + idx*scale +/- disp] memory operand in Intel-syntax GAS assembly. */
export function xaGasIdxmemDisp(base: bigint, idx: bigint, scale: bigint, disp: bigint): string {
  const bn = xaRegName(base);
  const iname = xaRegName(idx);
  const idxpart = (al_equal(scale, 1n) ? iname : (iname + ("*" + String(scale))));
  const dpart = (al_equal(disp, 0n) ? "" : ((disp > 0n) ? (" + " + String(disp)) : (" - " + String((0n - disp)))));
  return ("[" + (bn + (" + " + (idxpart + (dpart + "]")))));
}

/** Format a zero-displacement scaled SIB [base + idx*scale] operand in Intel-syntax GAS assembly. */
export function xaGasIdxmem(base: bigint, idx: bigint, scale: bigint): string {
  return xaGasIdxmemDisp(base, idx, scale, 0n);
}

/** Format a raw string's bytes as a comma-separated decimal list for GAS .byte directives. */
export function xaGasBytesLoop(s: string, idx: bigint, lim: bigint, acc: XaIrStrList): string {
  if ((idx >= lim)) {
    return xaJoinRev(acc);
  } else {
    const cc = al_at(s, idx);
    const piece = String(cc);
    if ((acc === null)) {
      return xaGasBytesLoop(s, al_wrap((idx + 1n)), lim, [piece]);
    } else {
      return xaGasBytesLoop(s, al_wrap((idx + 1n)), lim, cons(piece, cons(", ", acc)));
    }
  }
}

/** Map numeric ALU/shift/compare IR opcodes to their GAS Intel mnemonic strings. */
export function xaGasAluOp(op: bigint): string {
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
export function xaGasAscii(s: string): string {
  if ((al_len(s) === 0n)) {
    return "";
  } else {
    const body = xaGasBytesLoop(s, 0n, al_len(s), null);
    return xaCat3("  .byte ", body, "\n");
  }
}

/** Format a label ID as a GAS symbol name, prefixing numeric local labels with '.L'. */
export function xaGasLbl(lbl: unknown): unknown {
  if (numberp(lbl)) {
    return (".L" + String(lbl));
  } else {
    return lbl;
  }
}

/** Render one normalized x86-64 IR instruction as an Intel-syntax GAS assembly line. */
export function xaGasInst(ins: unknown): unknown {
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
      return xaCat5("  mov ", xaRegName(nth(1n, ins)), ", ", String(nth(2n, ins)), "\n");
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
      return xaGasAluLine(("  " + xaGasAluOp(op)), xaRegName(nth(1n, ins)), String(nth(2n, ins)));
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
      return xaCat3("  push ", String(nth(1n, ins)), "\n");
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
      return xaCat3("  .quad ", String(nth(1n, ins)), "\n");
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
      return xaCat3("  .zero ", String(nth(1n, ins)), "\n");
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
      return xaCat5("  ror ", xaReg32Name(nth(1n, ins)), ", ", String(nth(2n, ins)), "\n");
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
      return xaCat5("  mov ", xaRegName(nth(1n, ins)), ", qword ptr gs:[", String(nth(2n, ins)), "]\n");
    }
    case 71n:
    {
      return xaCat5("  mov qword ptr gs:[", String(nth(1n, ins)), "], ", xaRegName(nth(2n, ins)), "\n");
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
      return xaCat5("  imul ", xaRegName(nth(1n, ins)), ", ", xaRegName(nth(2n, ins)), xaCat3(", ", String(nth(3n, ins)), "\n"));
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
      return xaCat5("  vextractf128 ", xaXmmName(nth(1n, ins)), ", ", xaYmmName(nth(2n, ins)), xaCat3(", ", String(nth(3n, ins)), "\n"));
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
      return xaGasMr("  mov qword ptr ", nth(1n, ins), nth(2n, ins), String(nth(3n, ins)));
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
      return xaCat5("  mov qword ptr gs:[", String(nth(1n, ins)), "], ", String(nth(2n, ins)), "\n");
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
    case 155n:
    {
      return xaCat5("  pshufd ", xaXmmName(nth(1n, ins)), ", ", xaXmmName(nth(2n, ins)), xaCat3(", ", String(nth(3n, ins)), "\n"));
    }
    case 156n:
    {
      return xaGasXx("  pshufb ", nth(1n, ins), nth(2n, ins));
    }
    case 157n:
    {
      return xaCat5("  palignr ", xaXmmName(nth(1n, ins)), ", ", xaXmmName(nth(2n, ins)), xaCat3(", ", String(nth(3n, ins)), "\n"));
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
    default:
    {
      return xaGasAluLine(("  " + xaGasAluOp(op)), xaRegName(nth(1n, ins)), xaRegName(nth(2n, ins)));
    }
  }
}

/** Render a register-to-register sign-extension (8/16/32 -> 64) in Intel-syntax GAS. */
export function xaGasMovsxRr(wty: unknown, rd: unknown, rs: unknown): unknown {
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
export function xaGasRm(pfx: unknown, dst: unknown, base: unknown, disp: unknown): unknown {
  const m = xaGasMem(base, disp);
  return xaCat5(pfx, xaRegName(dst), ", qword ptr ", m, "\n");
}

/** Render a base+disp lea instruction line in Intel-syntax GAS. */
export function xaGasLearm(dst: unknown, base: unknown, disp: unknown): unknown {
  const m = xaGasMem(base, disp);
  return xaCat5("  lea ", xaRegName(dst), ", ", m, "\n");
}

/** Render a register/immediate-to-memory store instruction line in Intel-syntax GAS. */
export function xaGasMr(pfx: unknown, base: unknown, disp: unknown, rname: unknown): unknown {
  const m = xaGasMem(base, disp);
  return xaCat5(pfx, m, ", ", rname, "\n");
}

/** Render an indexed SIB memory-to-register load with optional displacement in GAS. */
export function xaGasRxDisp(pfx: unknown, rname: unknown, mid: unknown, base: unknown, idx: unknown, sc: unknown, disp: unknown): unknown {
  const m = xaGasIdxmemDisp(base, idx, sc, disp);
  return xaCat5(pfx, rname, mid, m, "\n");
}

/** Render an indexed SIB register-to-memory store with optional displacement in GAS. */
export function xaGasXrDisp(pfx: unknown, base: unknown, idx: unknown, sc: unknown, disp: unknown, rname: unknown): unknown {
  const m = xaGasIdxmemDisp(base, idx, sc, disp);
  return xaCat5(pfx, m, ", ", rname, "\n");
}

/** Render a zero-displacement indexed SIB memory load in Intel-syntax GAS. */
export function xaGasRx(pfx: unknown, rname: unknown, mid: unknown, base: unknown, idx: unknown, sc: unknown): unknown {
  return xaGasRxDisp(pfx, rname, mid, base, idx, sc, 0n);
}

/** Render a zero-displacement indexed SIB memory store in Intel-syntax GAS. */
export function xaGasXr(pfx: unknown, base: unknown, idx: unknown, sc: unknown, rname: unknown): unknown {
  return xaGasXrDisp(pfx, base, idx, sc, 0n, rname);
}

/** Render a zero-extending byte memory load (movzx r64, byte ptr [base+disp]) in GAS. */
export function xaGasMovzxrm(dst: unknown, base: unknown, disp: unknown): unknown {
  const m = xaGasMem(base, disp);
  return xaCat5("  movzx ", xaRegName(dst), ", byte ptr ", m, "\n");
}

/** Render an XMM memory-load instruction line with explicit pointer width in GAS. */
export function xaGasXm(pfx: unknown, ptr: unknown, xmm: unknown, base: unknown, disp: unknown): unknown {
  const m = xaGasMem(base, disp);
  return xaCat5(pfx, xaXmmName(xmm), (", " + ptr), m, "\n");
}

/** Render an unaligned 128-bit movdqu XMM load in Intel-syntax GAS. */
export function xaGasMovdquxm(xmm: unknown, base: unknown, disp: unknown): unknown {
  return xaGasXm("  movdqu ", "xmmword ptr ", xmm, base, disp);
}

/** Render a scalar 64-bit movsd XMM load in Intel-syntax GAS. */
export function xaGasMovsdxm(xmm: unknown, base: unknown, disp: unknown): unknown {
  return xaGasXm("  movsd ", "qword ptr ", xmm, base, disp);
}

/** Render a two-operand XMM-to-XMM SSE instruction line in Intel-syntax GAS. */
export function xaGasXx(pfx: unknown, xdst: unknown, xsrc: unknown): unknown {
  return xaCat5(pfx, xaXmmName(xdst), ", ", xaXmmName(xsrc), "\n");
}

/** Render a YMM memory-load/broadcast AVX instruction line in Intel-syntax GAS. */
export function xaGasYm(pfx: unknown, ptr: unknown, ymm: unknown, base: unknown, disp: unknown): unknown {
  const m = xaGasMem(base, disp);
  return xaCat5(pfx, xaYmmName(ymm), (", " + ptr), m, "\n");
}

/** Render a three-operand YMM AVX/AVX2/FMA instruction line in Intel-syntax GAS. */
export function xaGasYyy(pfx: unknown, ydst: unknown, ysrc1: unknown, ysrc2: unknown): unknown {
  return xaCat5(pfx, xaYmmName(ydst), ", ", xaYmmName(ysrc1), xaCat3(", ", xaYmmName(ysrc2), "\n"));
}

/** Render a scalar three-operand VEX instruction with XMM operands in Intel syntax. */
export function xaGasXxx(pfx: unknown, dst: unknown, src1: unknown, src2: unknown): unknown {
  return xaCat5(pfx, xaXmmName(dst), ", ", xaXmmName(src1), xaCat3(", ", xaXmmName(src2), "\n"));
}

/** Format a generic two-operand Intel-syntax GAS ALU instruction line. */
export function xaGasAluLine(pfx: string, lhs: string, rhs: string): string {
  const head_2 = (pfx + " ");
  const tail_2 = (", " + rhs);
  return xaCat4(head_2, lhs, tail_2, "\n");
}

/** Tail-recursively render an entire normalized IR list into Intel-syntax GAS text. */
export function xaEmitGasLoop(insts: readonly unknown[], acc: XaIrStrList): string {
  if ((insts === null)) {
    return xaJoinRev(acc);
  } else {
    return xaEmitGasLoop(tail(insts), cons(xaGasInst(head(insts)), acc));
  }
}

/** Emit a complete Linux x86-64 .s assembly file (.text, .data, .bss) for optional GAS cross-checks. */
export function xaEmitGas(codeinsts: readonly unknown[], datainsts: readonly unknown[], bsssize: bigint): string {
  const hdr = ".intel_syntax noprefix\n.text\n.global _start\n";
  const ctxt = xaEmitGasLoop(xaNormInsts(codeinsts), null);
  const dhdr = "\n.data\n.p2align 3\n";
  const dtxt = xaEmitGasLoop(xaNormInsts(datainsts), null);
  const btxt = xaCat3("\n.bss\n.p2align 3\nxa_bss_base:\n  .zero ", String(bsssize), "\n");
  return xaCat5(hdr, ctxt, dhdr, dtxt, btxt);
}

/** Compute the encoded byte length of ModR/M + optional SIB (rsp/r12) + disp0/8/32 tail. */
export function xaMemTailLen(base: bigint, disp: bigint): bigint {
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
export function xaIdxDisp(ins: readonly unknown[]): bigint {
  const t4 = tail(tail(tail(tail(ins))));
  if (pairp(t4)) {
    return head(t4);
  } else {
    return 0n;
  }
}

/** Compute ModR/M + SIB + disp0/8/32 tail length for indexed SIB instructions (handling rbp/r13 disp0). */
export function xaIdxDispTailLen(base: bigint, disp: bigint): bigint {
  const bl = (base & 7n);
  if (((disp === 0n) && (!(bl === 5n)))) {
    return 2n;
  } else if (((disp >= -128n) && (disp <= 127n))) {
    return 3n;
  } else {
    return 6n;
  }
}

/** Compute the zero-displacement indexed SIB ModR/M+SIB(+disp8 for rbp/r13) byte length. */
export function xaIdxTailLen(base: bigint): bigint {
  return xaIdxDispTailLen(base, 0n);
}

/** Compute bytes (0..7) needed to align an offset or vaddr up to an 8-byte boundary. */
export function xaAlign8Pad(n: bigint): bigint {
  return (al_wrap((0n - n)) & 7n);
}

/** Compute bytes (0..15) needed to align an offset or vaddr up to a 16-byte boundary. */
export function xaAlign16Pad(n: bigint): bigint {
  return (al_wrap((0n - n)) & 15n);
}

/** Return exact encoded x86-64 machine-code byte length of any IR instruction (must match xa-enc-inst-raw). */
export function xaInstSize(ins: unknown, pos: unknown): unknown {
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

/** Add 1 to an instruction tail size (Stage-0 sizing helper). */
export function xaSzPlus1(n: unknown): unknown {
  return al_wrap((1n + n));
}

/** Add 2 to an instruction tail size (Stage-0 sizing helper). */
export function xaSzPlus2(n: unknown): unknown {
  return al_wrap((2n + n));
}

/** Add 3 to an instruction tail size (Stage-0 sizing helper). */
export function xaSzPlus3(n: unknown): unknown {
  return al_wrap((3n + n));
}

/** Add 4 to an instruction tail size (Stage-0 sizing helper). */
export function xaSzPlus4(n: unknown): unknown {
  return al_wrap((4n + n));
}

/** Return encoded byte size of push imm (2 bytes for i8, 5 bytes for i32). */
export function xaPushiSize(imm: unknown): unknown {
  if (al_truthy(xaI8Fits(imm))) {
    return 2n;
  } else {
    return 5n;
  }
}

/** Test whether an indexed IR opcode is a store (41/43/45) rather than a load. */
export function xaOpIsXr(op: unknown): unknown {
  return (al_bool((op === 41n)) || (al_bool((op === 43n)) || al_bool((op === 45n))));
}

/** Compute zero-displacement indexed load/store byte size by selecting the base register operand. */
export function xaIdxSizePick(ins: unknown, op: unknown): unknown {
  if (al_truthy(xaOpIsXr(op))) {
    return al_wrap((2n + xaIdxTailLen(nth(1n, ins))));
  } else {
    return al_wrap((2n + xaIdxTailLen(nth(2n, ins))));
  }
}

/** Return exact byte size of mov-ri: 5/6 (u32 zero-ext), 7 (sign-ext i32), or 10 (full movabs i64). */
export function xaMovriSize(dst: unknown, imm: unknown): unknown {
  if (al_truthy(xaU32Fits(imm))) {
    return al_wrap((5n + xaRegHi(dst)));
  } else if (al_truthy(xaI32Fits(imm))) {
    return 7n;
  } else {
    return 10n;
  }
}

/** Return exact byte size of test-ri: compact 8-bit test for 0..127, else 7-byte REX.W test imm32. */
export function xaTestriSize(dst: unknown, imm: unknown): unknown {
  if (((imm >= 0n) && (imm <= 127n))) {
    return xaTestri8Size(dst);
  } else {
    return 7n;
  }
}

/** Return exact byte size of compact 8-bit test r8, imm8 (2 for al, 3 for cl/dl/bl, 4 with REX). */
export function xaTestri8Size(dst: unknown): unknown {
  if ((dst === 0n)) {
    return 2n;
  } else if ((dst <= 3n)) {
    return 3n;
  } else {
    return 4n;
  }
}

/** Return exact byte size of REX.W ALU r64, imm (4 bytes for sign-extended i8, else 7 for i32). */
export function xaAluriSize(imm: unknown): unknown {
  if (al_truthy(xaI8Fits(imm))) {
    return 4n;
  } else {
    return 7n;
  }
}

/** Alias delegating to xa-inst-size for exact instruction sizing. */
export function xaInstSizeClean(ins: unknown, pos: unknown): unknown {
  return xaInstSize(ins, pos);
}

/** Map register-register ALU/compare/test IR opcodes to their primary x86-64 opcode byte. */
export function xaAluRrOpcode(op: unknown): unknown {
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
export function xaAluRiExt(op: unknown): unknown {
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
export function xaUnaryExt(op: unknown): unknown {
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
export function xaShiftExt(op: unknown): unknown {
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
export function xaAlistGetVal(k: unknown, xs: unknown): unknown {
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
export function xaLblGetVal(lbl: unknown, tbl: unknown): unknown {
  if ((tbl === null)) {
    return null;
  } else if (pairp(tbl)) {
    return xaAlistGetVal(lbl, tbl);
  } else {
    return tbl.get(lbl);
  }
}

/** Resolve a label's virtual address from the symbol table or abort on an undefined label. */
export function xaLookupLabel(lbl: unknown, tbl: unknown): unknown {
  const dst = xaLblGetVal(lbl, tbl);
  if ((dst === null)) {
    throw new Error(("Unknown x86 label: " + xaGasLbl(lbl)));
  } else {
    return dst;
  }
}

/** Represent cnt zero-padding bytes compactly as a negative integer run-length chunk. */
export function xaPushZerosRaw(cnt: unknown, acc: unknown): unknown {
  if ((cnt <= 0n)) {
    return acc;
  } else {
    return cons(al_wrap((0n - cnt)), acc);
  }
}

/** Push a non-empty raw byte string directly onto the packed machine-code chunk list. */
export function xaPushAsciiRaw(s: unknown, acc: unknown): unknown {
  if ((al_len(s) === 0n)) {
    return acc;
  } else {
    return cons(s, acc);
  }
}

/** Pack a REX.W register-register encoding directly; its prefix and ModR/M fields already fit in one byte. */
export function xaEncRrWord(opc: bigint, dst: bigint, src: bigint): bigint {
  const rex = xaRexW1(xaRegHi(src), xaRegHi(dst));
  const mrm = xaModrm(3n, xaRegLo(src), xaRegLo(dst));
  return (216172782113783808n | (rex | (al_wrap((opc << 8n)) | al_wrap((mrm << 16n)))));
}

/** Encode 64-bit register-to-register mov (REX.W 0x89 ModRM) into a packed 3-byte chunk. */
export function xaEncMovrrRaw(dst: unknown, src: unknown, acc: unknown): unknown {
  return cons(xaEncRrWord(137n, dst, src), acc);
}

/** Direct x86-64/SSE/AVX2/SHA-NI binary encoder emitting packed byte chunks. */
export function xaEncInstRaw(ins: unknown, vaddr: unknown, lbls: unknown, acc: unknown): unknown {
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
    default:
    {
      return xaEncUnaryRaw(op, nth(1n, ins), acc);
    }
  }
}

/** Encode a 2-byte short unconditional jump (0xEB rel8), failing closed if target exceeds i8. */
export function xaEncJmpsRawTo(lbl: unknown, vaddr: unknown, lbls: unknown, acc: unknown): unknown {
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
export function xaEncJccsRaw(cc: unknown, lbl: unknown, vaddr: unknown, lbls: unknown, acc: unknown): unknown {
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
export function xaEncRel5Dst(opc: unknown, lbl: unknown, dst: unknown, vaddr: unknown, acc: unknown): unknown {
  const nxt = al_wrap((vaddr + 5n));
  const rel = xaChkI32Lbl(al_wrap((dst - nxt)), lbl);
  return cons((360287970189639680n | (opc | al_wrap(((rel & 4294967295n) << 8n)))), acc);
}

/** Encode a 5-byte rel32 direct jmp (0xE9) or call (0xE8) relative to the next instruction vaddr. */
export function xaEncRel5Raw(opc: unknown, lbl: unknown, vaddr: unknown, lbls: unknown, acc: unknown): unknown {
  return xaEncRel5Dst(opc, lbl, xaLookupLabel(lbl, lbls), vaddr, acc);
}

/** Encodes a 6-byte near `jcc` (`0F 80+cc` + checked `rel32` from `vaddr+6`) using a pre-resolved target address. */
export function xaEncJccDst(cc: unknown, lbl: unknown, dst: unknown, vaddr: unknown, acc: unknown): unknown {
  const ccnum = xaCcCode(cc);
  const nxt = al_wrap((vaddr + 6n));
  const rel = xaChkI32Lbl(al_wrap((dst - nxt)), lbl);
  return cons(
    (432345564227567631n | (al_wrap((al_wrap((128n + ccnum)) << 8n)) | al_wrap(((rel & 4294967295n) << 16n)))),
    acc
  );
}

/** Encode a 6-byte near conditional jump (0x0F 0x80+cc rel32) relative to the next instruction vaddr. */
export function xaEncJccRaw(cc: unknown, lbl: unknown, vaddr: unknown, lbls: unknown, acc: unknown): unknown {
  return xaEncJccDst(cc, lbl, xaLookupLabel(lbl, lbls), vaddr, acc);
}

/** Encode a 32-bit zero-extending mov r32, r32 (REX 0x89 ModRM). */
export function xaEncMovrr32Raw(dst: unknown, src: unknown, acc: unknown): unknown {
  const rex = xaRex(0n, xaRegHi(src), 0n, xaRegHi(dst));
  const mrm = xaModrm(3n, xaRegLo(src), xaRegLo(dst));
  return cons(xaPk3(rex, 137n, mrm), acc);
}

/** Emit a 32-bit XOR with only the REX bits needed to address extended registers. */
export function xaEncXorrr32Raw(dst: unknown, src: unknown, acc: unknown): unknown {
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
export function xaChkReg16(r: unknown, what: unknown): unknown {
  if (((r >= 0n) && (r <= 15n))) {
    return r;
  } else {
    throw new Error((what + ": register out of range 0..15: " + String(r)));
  }
}

/**
 * 32-bit forms: the REX prefix (0x40|R<<2|B) is emitted only when an extension bit is needed
 * Encode 32-bit immediate rotate-right (optional REX.B 0xC1 /1 imm8) with range checks.
 */
export function xaEncRor32Raw(dst: unknown, cnt: unknown, acc: unknown): unknown {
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
export function xaEncBswap32Raw(dst: unknown, acc: unknown): unknown {
  const d = xaChkReg16(dst, "bswap32");
  if ((xaRegHi(d) === 1n)) {
    return cons(xaPk3(65n, 15n, al_wrap((200n + xaRegLo(d)))), acc);
  } else {
    return cons(xaPk2(15n, al_wrap((200n + xaRegLo(d)))), acc);
  }
}

/** mov r32,[m] (opc 139) / mov [m],r32 (opc 137): REX only for r8-r15 */
export function xaEncMemop32Raw(opc: unknown, r: unknown, base: unknown, disp: unknown, acc: unknown): unknown {
  const rr = xaChkReg16(r, "mov r32,[m]");
  const bb = xaChkReg16(base, "mov r32,[m]");
  if (((xaRegHi(rr) === 0n) && (xaRegHi(bb) === 0n))) {
    return xaEncMemop32Nr(opc, rr, bb, disp, acc);
  } else {
    return xaEncMemopRaw(0n, opc, rr, bb, disp, acc);
  }
}

/** Encode 32-bit memory load/store without a REX prefix when both registers are in rax..rdi. */
export function xaEncMemop32Nr(opc: unknown, r: unknown, base: unknown, disp: unknown, acc: unknown): unknown {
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
export function xaChkShift(n: unknown): unknown {
  if (((n >= 0n) && (n <= 31n))) {
    return n;
  } else {
    throw new Error(("ror-ri32: rotate count out of range 0..31: " + String(n)));
  }
}

/** Encode 64-bit variable shift by cl (REX.W 0xD3 /ext). */
export function xaEncShiftclRaw(ext: unknown, dst: unknown, acc: unknown): unknown {
  const rex = xaRex(1n, 0n, 0n, xaRegHi(dst));
  const mrm = xaModrm(3n, ext, xaRegLo(dst));
  return cons(xaPk3(rex, 211n, mrm), acc);
}

/** Encode 64-bit push (0x50+rd) or pop (0x58+rd), prepending REX.B (0x41) for r8..r15. */
export function xaEncPushpopRaw(baseop: unknown, r: unknown, acc: unknown): unknown {
  const opb = al_wrap((baseop + xaRegLo(r)));
  if ((xaRegHi(r) === 1n)) {
    return cons(xaPk2(65n, opb), acc);
  } else {
    return cons(xaPk1(opb), acc);
  }
}

/** Encode push immediate using 2-byte sign-extended 0x6A for i8 or 5-byte 0x68 for i32. */
export function xaEncPushiRaw(imm: unknown, acc: unknown): unknown {
  if (al_truthy(xaI8Fits(imm))) {
    return cons(xaPk2(106n, imm), acc);
  } else {
    return cons(xaPk1U32(104n, xaChkI32(imm, "push-i")), acc);
  }
}

/** Encode indirect register call (0xFF /2) or jmp (0xFF /4) with optional REX.B for r8..r15. */
export function xaEncRegffRaw(ext: unknown, r: unknown, acc: unknown): unknown {
  const mrm = xaModrm(3n, ext, xaRegLo(r));
  if ((xaRegHi(r) === 1n)) {
    return cons(xaPk3(65n, 255n, mrm), acc);
  } else {
    return cons(xaPk2(255n, mrm), acc);
  }
}

/** Encode 64-bit conditional move (REX.W 0x0F 0x40+cc ModRM). */
export function xaEncCmovccRaw(cc: unknown, dst: unknown, src: unknown, acc: unknown): unknown {
  const rex = xaRex(1n, xaRegHi(dst), 0n, xaRegHi(src));
  const opc2 = (64n + xaCcCode(cc));
  const mrm = xaModrm(3n, xaRegLo(dst), xaRegLo(src));
  return cons(xaPk4(rex, 15n, opc2, mrm), acc);
}

/** Encode 3-operand 64-bit imul r64, r64, imm using 0x6B (i8) or 0x69 (i32). */
export function xaEncImulrriRaw(dst: unknown, src: unknown, imm: unknown, acc: unknown): unknown {
  const rex = xaRex(1n, xaRegHi(dst), 0n, xaRegHi(src));
  const mrm = xaModrm(3n, xaRegLo(dst), xaRegLo(src));
  if (al_truthy(xaI8Fits(imm))) {
    return cons(xaPk4(rex, 107n, mrm, imm), acc);
  } else {
    return cons(xaPk3U32(rex, 105n, mrm, xaChkI32(imm, "imul-rri")), acc);
  }
}

/** Encode 64-bit bit-scan-forward (REX.W 0x0F 0xBC ModRM) for trailing-zero counts. */
export function xaEncBsfRaw(dst: unknown, src: unknown, acc: unknown): unknown {
  const rex = xaRex(1n, xaRegHi(dst), 0n, xaRegHi(src));
  const mrm = xaModrm(3n, xaRegLo(dst), xaRegLo(src));
  return cons(xaPk4(rex, 15n, 188n, mrm), acc);
}

/** Encode 64-bit bit-scan-reverse (REX.W 0x0F 0xBD ModRM) for highest-set-bit/CLZ. */
export function xaEncBsrRaw(dst: unknown, src: unknown, acc: unknown): unknown {
  const rex = xaRex(1n, xaRegHi(dst), 0n, xaRegHi(src));
  const mrm = xaModrm(3n, xaRegLo(dst), xaRegLo(src));
  return cons(xaPk4(rex, 15n, 189n, mrm), acc);
}

/** Encode prefixed REX.W 0x0F XMM/GPR transfer or conversion ops (movq, cvtsi2sd). */
export function xaEncPfxRexwXrRaw(pfx: unknown, opc2: unknown, xmm: unknown, gpr: unknown, acc: unknown): unknown {
  const rex = xaRex(1n, xaRegHi(xmm), 0n, xaRegHi(gpr));
  const mrm = xaModrm(3n, xaRegLo(xmm), xaRegLo(gpr));
  return cons(xaPk5(pfx, rex, 15n, opc2, mrm), acc);
}

/** Encode prefixed 0x0F XMM memory load/store (movsd/movss/movupd/movdqu) with optional REX. */
export function xaEncPfxXmemRaw(pfx: unknown, opc2: unknown, xmm: unknown, base: unknown, disp: unknown, acc: unknown): unknown {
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
export function xaEncMovdquxmRaw(xmm: unknown, base: unknown, disp: unknown, acc: unknown): unknown {
  return xaEncPfxXmemRaw(243n, 111n, xmm, base, disp, acc);
}

/** Encode prefixed 0x0F XMM-to-XMM SSE2 ops (arithmetic, compare, unpack, move) with optional REX. */
export function xaEncXxRaw(pfx: unknown, opc2: unknown, xdst: unknown, xsrc: unknown, acc: unknown): unknown {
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
export function xaChkU8(n: unknown, what: unknown): unknown {
  if ((numberp(n) && (n >= 0n) && (n <= 255n))) {
    return n;
  } else {
    throw new Error(("Invalid u8 immediate in " + what + ": " + String(n)));
  }
}

/** Encode prefixed 0x0F XMM-to-XMM immediate ops (e.g. pshufd: 0x66 [REX] 0x0F opc2 ModRM imm8). */
export function xaEncXxiRaw(pfx: unknown, opc2: unknown, xdst: unknown, xsrc: unknown, imm8: unknown, acc: unknown): unknown {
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
export function xaEncPfx0f38XxRaw(pfx: unknown, opc3: unknown, xdst: unknown, xsrc: unknown, acc: unknown): unknown {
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
export function xaEncPfx0f3aXxiRaw(pfx: unknown, opc3: unknown, xdst: unknown, xsrc: unknown, imm8: unknown, acc: unknown): unknown {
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
export function xaEnc0f38XxRaw(opc3: unknown, xdst: unknown, xsrc: unknown, acc: unknown): unknown {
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
export function xaEnc0fXxRaw(opc2: unknown, xdst: unknown, xsrc: unknown, acc: unknown): unknown {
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

/** Encode scalar f64 movsd memory load or store with 0xF2 prefix. */
export function xaEncMovsdmemRaw(opc2: unknown, xmm: unknown, base: unknown, disp: unknown, acc: unknown): unknown {
  return xaEncPfxXmemRaw(242n, opc2, xmm, base, disp, acc);
}

/** Encode SSE2 pmovmskb r32, xmm (0x66 [REX] 0x0F 0xD7) extracting 16 byte sign bits. */
export function xaEncPmovmskbRaw(gpr: unknown, xsrc: unknown, acc: unknown): unknown {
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
export function xaEncCvttsd2siRaw(gpr: unknown, xmm: unknown, acc: unknown): unknown {
  const rex = xaRex(1n, xaRegHi(gpr), 0n, xaRegHi(xmm));
  const mrm = xaModrm(3n, xaRegLo(gpr), xaRegLo(xmm));
  return cons(xaPk5(242n, rex, 15n, 44n, mrm), acc);
}

/** Compose 3-byte VEX byte 1 (~R<<7 | ~X=1<<6 | ~B<<5 | mmmmm) with no SIB index extension. */
export function xaVexB1(r: unknown, b: unknown, m5: unknown): unknown {
  return ((al_wrap((al_wrap((1n - r)) << 7n)) | 64n) | (al_wrap((al_wrap((1n - b)) << 5n)) | m5));
}

/** Compose 3-byte VEX byte 2 (W<<7 | ~vvvv<<3 | L<<2 | pp) for AVX/AVX2/FMA. */
export function xaVexB2Pp(w: unknown, vreg: unknown, l: unknown, pp: unknown): unknown {
  return (al_wrap((w << 7n)) | (al_wrap((al_wrap((15n - (vreg & 15n))) << 3n)) | (al_wrap((l << 2n)) | pp)));
}

/** Compose 3-byte VEX byte 2 with fixed pp=0x66 (1) for double-precision AVX/FMA ops. */
export function xaVexB2(w: unknown, vreg: unknown): unknown {
  return xaVexB2Pp(w, vreg, 1n, 1n);
}

/** Encode a 3-operand VEX register instruction with the selected vector length. */
export function xaEncVexRrrPpRaw(m5: unknown, pp: unknown, w: unknown, l: unknown, opc: unknown, dst: unknown, src1: unknown, src2: unknown, acc: unknown): unknown {
  const b1 = xaVexB1(xaRegHi(dst), xaRegHi(src2), m5);
  const b2 = xaVexB2Pp(w, src1, l, pp);
  const mrm = xaModrm(3n, xaRegLo(dst), xaRegLo(src2));
  return cons(xaPk5(196n, b1, b2, opc, mrm), acc);
}

/** Encode a 3-operand 256-bit VEX register-register instruction (0xC4 b1 b2 opc ModRM). */
export function xaEncVexYyyPpRaw(m5: unknown, pp: unknown, w: unknown, opc: unknown, ydst: unknown, ysrc1: unknown, ysrc2: unknown, acc: unknown): unknown {
  return xaEncVexRrrPpRaw(m5, pp, w, 1n, opc, ydst, ysrc1, ysrc2, acc);
}

/** Encode a 3-operand 256-bit VEX instruction with mandatory 0x66 prefix (pp=1). */
export function xaEncVexYyyRaw(m5: unknown, w: unknown, opc: unknown, ydst: unknown, ysrc1: unknown, ysrc2: unknown, acc: unknown): unknown {
  return xaEncVexYyyPpRaw(m5, 1n, w, opc, ydst, ysrc1, ysrc2, acc);
}

/** Encode a 256-bit VEX YMM memory load/store/broadcast with base+disp tail. */
export function xaEncVexYmemPpRaw(m5: unknown, pp: unknown, opc: unknown, yreg: unknown, base: unknown, disp: unknown, acc: unknown): unknown {
  const b1 = xaVexB1(xaRegHi(yreg), xaRegHi(base), m5);
  const b2 = xaVexB2Pp(0n, 0n, 1n, pp);
  const a1 = cons(xaPk4(196n, b1, b2, opc), acc);
  return xaEncMemTailRaw(xaRegLo(yreg), xaRegLo(base), disp, a1);
}

/** Encode a 256-bit VEX YMM memory op with mandatory 0x66 prefix (pp=1). */
export function xaEncVexYmemRaw(m5: unknown, opc: unknown, yreg: unknown, base: unknown, disp: unknown, acc: unknown): unknown {
  return xaEncVexYmemPpRaw(m5, 1n, opc, yreg, base, disp, acc);
}

/** Encode a 2-operand 256-bit VEX register-register op (vpmovmskb, vpbroadcastb) with vvvv=0. */
export function xaEncVexYyPpRaw(m5: unknown, pp: unknown, opc: unknown, dst: unknown, src: unknown, acc: unknown): unknown {
  const b1 = xaVexB1(xaRegHi(dst), xaRegHi(src), m5);
  const b2 = xaVexB2Pp(0n, 0n, 1n, pp);
  const mrm = xaModrm(3n, xaRegLo(dst), xaRegLo(src));
  return cons(xaPk5(196n, b1, b2, opc, mrm), acc);
}

/** Encode AVX vextractf128 xmm, ymm, imm8 (3-byte VEX map 0F3A, opcode 0x19). */
export function xaEncVextractf128Raw(xdst: unknown, ysrc: unknown, imm8: unknown, acc: unknown): unknown {
  const b1 = xaVexB1(xaRegHi(ysrc), xaRegHi(xdst), 3n);
  const b2 = xaVexB2(0n, 0n);
  const mrm = xaModrm(3n, xaRegLo(ysrc), xaRegLo(xdst));
  return cons(xaPk6(196n, b1, b2, 25n, mrm, (imm8 & 255n)), acc);
}

/** Encode a register-register ALU/compare/test operation using its opcode and the shared REX.W register fields. */
export function xaEncAlurrRaw(ins: unknown, op: unknown, acc: unknown): unknown {
  const operands = tail(ins);
  return cons(xaEncRrWord(xaAluRrOpcode(op), head(operands), head(tail(operands))), acc);
}

/** Encodes a 7-byte REX.W RIP-relative instruction (`lea`/`mov` from `vaddr+7`) using a pre-resolved target address. */
export function xaEncRipopDst(opc: unknown, r: unknown, lbl: unknown, dst: unknown, vaddr: unknown, acc: unknown): unknown {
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
export function xaEncRipopRaw(opc: unknown, r: unknown, lbl: unknown, vaddr: unknown, lbls: unknown, acc: unknown): unknown {
  return xaEncRipopDst(opc, r, lbl, xaLookupLabel(lbl, lbls), vaddr, acc);
}

/** Encode 64-bit immediate load using shortest form: 32-bit zero-ext, sign-ext i32, or 10-byte movabs. */
export function xaEncMovriRaw(dst: unknown, imm: unknown, acc: unknown): unknown {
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

/** Encode 32-bit xor r32, r32 zero-idiom helper (currently unused by movri-raw to keep sizing simple). */
export function xaEncMovriZero(hi: unknown, dlo: unknown, acc: unknown): unknown {
  const mrm = xaModrm(3n, dlo, dlo);
  if (al_equal(hi, 1n)) {
    return cons(xaPk3(69n, 49n, mrm), acc);
  } else {
    return cons(xaPk2(49n, mrm), acc);
  }
}

/** Encode 5/6-byte mov r32, imm32 which implicitly zero-extends to the full 64-bit GPR. */
export function xaEncMovriU32(hi: unknown, dlo: unknown, imm: unknown, acc: unknown): unknown {
  const opb = (184n + dlo);
  if (al_equal(hi, 1n)) {
    return cons(xaPk2U32(65n, opb, imm), acc);
  } else {
    return cons(xaPk1U32(opb, imm), acc);
  }
}

/** Encode base+disp memory load/store/lea with REX and automatic rsp/r12 SIB and rbp/r13 disp8 handling. */
export function xaEncMemopRaw(w: unknown, opc: unknown, r: unknown, base: unknown, disp: unknown, acc: unknown): unknown {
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
export function xaEncMem0Raw(rex: unknown, opc: unknown, mrm: unknown, hassib: unknown, acc: unknown): unknown {
  if (al_truthy(hassib)) {
    return cons(xaPk4(rex, opc, mrm, 36n), acc);
  } else {
    return cons(xaPk3(rex, opc, mrm), acc);
  }
}

/** Emit mod=01 disp8 memory encoding bytes with optional 0x24 SIB byte. */
export function xaEncMem8Raw(rex: unknown, opc: unknown, mrm: unknown, hassib: unknown, disp: unknown, acc: unknown): unknown {
  if (al_truthy(hassib)) {
    return cons(xaPk5(rex, opc, mrm, 36n, disp), acc);
  } else {
    return cons(xaPk4(rex, opc, mrm, disp), acc);
  }
}

/** Emit mod=10 disp32 memory encoding bytes with optional 0x24 SIB byte. */
export function xaEncMem32Raw(rex: unknown, opc: unknown, mrm: unknown, hassib: unknown, disp: unknown, acc: unknown): unknown {
  const d32 = xaChkI32(disp, "mem32");
  if (al_truthy(hassib)) {
    return cons(xaPk1U32(36n, d32), cons(xaPk3(rex, opc, mrm), acc));
  } else {
    return cons(xaPk3U32(rex, opc, mrm, d32), acc);
  }
}

/** Encode 64-bit population count (0xF3 REX.W 0x0F 0xB8 ModRM). */
export function xaEncPopcntRaw(dst: unknown, src: unknown, acc: unknown): unknown {
  const rex = xaRex(1n, xaRegHi(dst), 0n, xaRegHi(src));
  const mrm = xaModrm(3n, xaRegLo(dst), xaRegLo(src));
  return cons(xaPk5(243n, rex, 15n, 184n, mrm), acc);
}

/** Encode 9-byte GS-segment TLS load/store (0x65 REX.W opc ModRM(0,r,4) SIB(0x25) disp32). */
export function xaEncGsopRaw(opc: unknown, r: unknown, off: unknown, acc: unknown): unknown {
  const rex = xaRex(1n, xaRegHi(r), 0n, 0n);
  const mrm = xaModrm(0n, xaRegLo(r), 4n);
  const a1 = cons(xaPk5(101n, rex, opc, mrm, 37n), acc);
  return cons(xaPkU32(xaChkI32(off, "gs-offset")), a1);
}

/** Emit mod=00 ModRM(+SIB) tail bytes after a multi-byte prefix/opcode. */
export function xaEncMemTail0Raw(rl: unknown, bl: unknown, hassib: unknown, acc: unknown): unknown {
  const mrm = xaModrm(0n, rl, bl);
  if (al_truthy(hassib)) {
    return cons(xaPk2(mrm, 36n), acc);
  } else {
    return cons(xaPk1(mrm), acc);
  }
}

/** Emit mod=01 ModRM(+SIB)+disp8 tail bytes after a multi-byte prefix/opcode. */
export function xaEncMemTail8Raw(rl: unknown, bl: unknown, hassib: unknown, disp: unknown, acc: unknown): unknown {
  const mrm = xaModrm(1n, rl, bl);
  if (al_truthy(hassib)) {
    return cons(xaPk3(mrm, 36n, disp), acc);
  } else {
    return cons(xaPk2(mrm, disp), acc);
  }
}

/** Emit mod=10 ModRM(+SIB)+disp32 tail bytes after a multi-byte prefix/opcode. */
export function xaEncMemTail32Raw(rl: unknown, bl: unknown, hassib: unknown, disp: unknown, acc: unknown): unknown {
  const d32 = xaChkI32(disp, "mem-tail32");
  const mrm = xaModrm(2n, rl, bl);
  if (al_truthy(hassib)) {
    return cons(xaPk2U32(mrm, 36n, d32), acc);
  } else {
    return cons(xaPk1U32(mrm, d32), acc);
  }
}

/** Emit ModRM + optional rsp/r12 SIB + disp0/8/32 tail for SSE, VEX, LOCK, and 16-bit memory ops. */
export function xaEncMemTailRaw(rl: unknown, bl: unknown, disp: unknown, acc: unknown): unknown {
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
export function xaEncLock0fRaw(opc2: unknown, r: unknown, base: unknown, disp: unknown, acc: unknown): unknown {
  const rex = xaRex(1n, xaRegHi(r), 0n, xaRegHi(base));
  const rl = xaRegLo(r);
  const bl = xaRegLo(base);
  const a1 = cons(xaPk4(240n, rex, 15n, opc2), acc);
  return xaEncMemTailRaw(rl, bl, disp, a1);
}

/** Encode 64-bit LOCK XCHG [base+disp], r64 (0xF0 REX.W 0x87 + memory tail). */
export function xaEncLockxchgRaw(r: unknown, base: unknown, disp: unknown, acc: unknown): unknown {
  const rex = xaRex(1n, xaRegHi(r), 0n, xaRegHi(base));
  const rl = xaRegLo(r);
  const bl = xaRegLo(base);
  const a1 = cons(xaPk3(240n, rex, 135n), acc);
  return xaEncMemTailRaw(rl, bl, disp, a1);
}

/** Encode 64-bit zero-extending byte memory load (REX.W 0x0F 0xB6 [base+disp]). */
export function xaEncMovzxMemRaw(r: unknown, base: unknown, disp: unknown, acc: unknown): unknown {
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
export function xaEncMz0Raw(rex: unknown, mrm: unknown, hassib: unknown, acc: unknown): unknown {
  if (al_truthy(hassib)) {
    return cons(xaPk5(rex, 15n, 182n, mrm, 36n), acc);
  } else {
    return cons(xaPk4(rex, 15n, 182n, mrm), acc);
  }
}

/** Emit mod=01 disp8 encoding for movzx r64, byte ptr [base+disp8] with optional SIB. */
export function xaEncMz8Raw(rex: unknown, mrm: unknown, hassib: unknown, disp: unknown, acc: unknown): unknown {
  if (al_truthy(hassib)) {
    return cons(xaPk3(mrm, 36n, disp), cons(xaPk3(rex, 15n, 182n), acc));
  } else {
    return cons(xaPk5(rex, 15n, 182n, mrm, disp), acc);
  }
}

/** Emit mod=10 disp32 encoding for movzx r64, byte ptr [base+disp32] with optional SIB. */
export function xaEncMz32Raw(rex: unknown, mrm: unknown, hassib: unknown, disp: unknown, acc: unknown): unknown {
  const d32 = xaChkI32(disp, "mz32");
  const a1 = cons(xaPk3(rex, 15n, 182n), acc);
  if (al_truthy(hassib)) {
    return cons(xaPk2U32(mrm, 36n, d32), a1);
  } else {
    return cons(xaPk1U32(mrm, d32), a1);
  }
}

/** Encode indexed byte load movzx r64, byte ptr [base + idx + disp], rejecting rsp as SIB index. */
export function xaEncMovzxIdxDispRaw(r: unknown, base: unknown, idx: unknown, disp: unknown, acc: unknown): unknown {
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

/** Encode zero-displacement indexed byte load movzx r64, byte ptr [base + idx]. */
export function xaEncMovzxIdxRaw(r: unknown, base: unknown, idx: unknown, acc: unknown): unknown {
  return xaEncMovzxIdxDispRaw(r, base, idx, 0n, acc);
}

/** Encode scaled SIB indexed load/store/lea [base + idx*(1<<sc) + disp], validating index != rsp and scale 0..3. */
export function xaEncIdxopDispRaw(w: unknown, opc: unknown, r: unknown, base: unknown, idx: unknown, sc: unknown, disp: unknown, acc: unknown): unknown {
  if (al_equal(idx, 4n)) {
    throw new Error("x86-64 SIB index cannot be rsp (reg 4)");
  } else {
    const _sc = (
      ((sc >= 0n) && (sc <= 3n))
        ? sc
        : (() => { throw new Error(("Invalid SIB scale log2: " + String(sc))); })()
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

/** Encode zero-displacement scaled SIB indexed load/store/lea. */
export function xaEncIdxopRaw(w: unknown, opc: unknown, r: unknown, base: unknown, idx: unknown, sc: unknown, acc: unknown): unknown {
  return xaEncIdxopDispRaw(w, opc, r, base, idx, sc, 0n, acc);
}

/** Encode byte conditional set (0x0F 0x90+cc r8), inserting REX=0x40 for spl/bpl/sil/dil and 0x41 for r8b..r15b. */
export function xaEncSetccRaw(cc: unknown, dst: unknown, acc: unknown): unknown {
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
export function xaEncMovzxRbRaw(dst: unknown, acc: unknown): unknown {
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
export function xaEncMovMi64Raw(base: unknown, disp: unknown, imm: unknown, acc: unknown): unknown {
  const b = xaChkReg16(base, "mov-mi64");
  const i32 = xaChkI32(imm, "mov-mi64");
  const rex = xaRex(1n, 0n, 0n, xaRegHi(b));
  const __th_1 = acc;
  const __th_2 = cons(xaPk2(rex, 199n), __th_1);
  const __th_3 = xaEncMemTailRaw(0n, xaRegLo(b), disp, __th_2);
  return cons(xaPkU32(i32), __th_3);
}

/** Encode sign-extending 16-bit memory load (REX.W 0x0F 0xBF [base+disp]). */
export function xaEncMovsxRm16Raw(rd: unknown, base: unknown, disp: unknown, acc: unknown): unknown {
  const r = xaChkReg16(rd, "movsx-rm16");
  const b = xaChkReg16(base, "movsx-rm16");
  const rex = xaRex(1n, xaRegHi(r), 0n, xaRegHi(b));
  const a1 = cons(xaPk3(rex, 15n, 191n), acc);
  return xaEncMemTailRaw(xaRegLo(r), xaRegLo(b), disp, a1);
}

/** Encode 16-bit register store to memory (0x66 [REX] 0x89 [base+disp], r16). */
export function xaEncMovMr16Raw(base: unknown, disp: unknown, rs: unknown, acc: unknown): unknown {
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
export function xaEncMovsxRrRaw(wty: unknown, rd: unknown, rs: unknown, acc: unknown): unknown {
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
      throw new Error(("movsx-rr: invalid width: " + String(wty)));
    }
  }
}

/** Encode 13-byte GS-segment 64-bit immediate store (0x65 0x48 0xC7 0x04 0x25 off32 imm32). */
export function xaEncMovGsi64Raw(off: unknown, imm: unknown, acc: unknown): unknown {
  const o32 = xaChkI32(off, "mov-gsi64-off");
  const i32 = xaChkI32(imm, "mov-gsi64-imm");
  const __th_1 = acc;
  const __th_2 = cons(xaPk5(101n, 72n, 199n, 4n, 37n), __th_1);
  const __th_3 = cons(xaPkU32(o32), __th_2);
  return cons(xaPkU32(i32), __th_3);
}

/** Encode 2-operand 64-bit signed multiply (REX.W 0x0F 0xAF ModRM). */
export function xaEncImulrrRaw(dst: unknown, src: unknown, acc: unknown): unknown {
  const rex = xaRex(1n, xaRegHi(dst), 0n, xaRegHi(src));
  const mrm = xaModrm(3n, xaRegLo(dst), xaRegLo(src));
  return cons(xaPk4(rex, 15n, 175n, mrm), acc);
}

/** Encode 64-bit immediate shift (REX.W 0xC1 /ext imm8). */
export function xaEncShiftrRaw(op: unknown, dst: unknown, cnt: unknown, acc: unknown): unknown {
  const rex = xaRex(1n, 0n, 0n, xaRegHi(dst));
  const mrm = xaModrm(3n, xaShiftExt(op), xaRegLo(dst));
  return cons(xaPk4(rex, 193n, mrm, cnt), acc);
}

/** Encode 64-bit 0xF7 unary/wide-mul/div ops (not, neg, mul, imul, div, idiv). */
export function xaEncUnaryRaw(op: unknown, dst: unknown, acc: unknown): unknown {
  const rex = xaRex(1n, 0n, 0n, xaRegHi(dst));
  const mrm = xaModrm(3n, xaUnaryExt(op), xaRegLo(dst));
  return cons(xaPk3(rex, 247n, mrm), acc);
}

/** Encode test r64, imm using compact 8-bit test for 0..127 or REX.W 0xF7 /0 imm32 otherwise. */
export function xaEncTestriRaw(dst: unknown, imm: unknown, acc: unknown): unknown {
  if (((imm >= 0n) && (imm <= 127n))) {
    return xaEncTestri8Raw(dst, imm, acc);
  } else {
    const rex = xaRex(1n, 0n, 0n, xaRegHi(dst));
    const mrm = xaModrm(3n, 0n, xaRegLo(dst));
    return cons(xaPk3U32(rex, 247n, mrm, xaChkI32(imm, "test-ri")), acc);
  }
}

/** Encode compact 8-bit test r8, imm8 (0xA8 for al, 0xF6 /0 with REX for spl..r15b). */
export function xaEncTestri8Raw(dst: unknown, imm: unknown, acc: unknown): unknown {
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
export function xaEncAluriRaw(op: unknown, dst: unknown, imm: unknown, acc: unknown): unknown {
  const rex = xaRex(1n, 0n, 0n, xaRegHi(dst));
  const mrm = xaModrm(3n, xaAluRiExt(op), xaRegLo(dst));
  if (al_truthy(xaI8Fits(imm))) {
    return cons(xaPk4(rex, 131n, mrm, imm), acc);
  } else {
    return cons(xaPk3U32(rex, 129n, mrm, xaChkI32(imm, "alu-ri")), acc);
  }
}

/** Assembler pass 1: walk an IR stream computing exact section size and recording label virtual addresses. */
export function xaPass1Loop(insts: unknown, pos: unknown, vbase: unknown, tbl: unknown): unknown {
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
        return xaPass1Loop(rest, al_wrap((pos + xaInstSize(ins, pos))), vbase, tbl);
      }
    }
  }
}

/** Use one chunk for common data words. The generic encoder handles arbitrary-precision integers. */
export function xaPushDataU64Raw(n: unknown, acc: unknown): unknown {
  if (al_eq(n, 0n)) {
    return cons(-8n, acc);
  } else if (((n >= -1152921504606846976n) && (n <= 1152921504606846975n))) {
    return cons(bytesU64(n), acc);
  } else {
    return xaPushU64Raw(n, acc);
  }
}

/** Assembler pass 2: encode IR at its resolved vaddr, using one byte chunk per data word. */
export function xaPass2RawLoop(insts: unknown, pos: unknown, vbase: unknown, lbls: unknown, acc: unknown): unknown {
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
export function xaPageAlign(n: unknown): unknown {
  const rem = al_mod(n, 4096n);
  if (al_equal(rem, 0n)) {
    return n;
  } else {
    const diff = (4096n - rem);
    return (n + diff);
  }
}

/** Emit the 64-byte static Linux x86-64 ELF64 executable header (ET_EXEC, EM_X86_64) declaring `phnum` PHDRs at offset 64. */
export function xaPushElfEhdrPhnumRaw(entry: unknown, phnum: unknown, acc: unknown): unknown {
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
export function xaPushElfEhdrRaw(entry: unknown, acc: unknown): unknown {
  return xaPushElfEhdrPhnumRaw(entry, 2n, acc);
}

/** First code byte offset of a 3-PHDR AIR ELF image: 64-byte header + 3 x 56-byte PHDRs + the 40-byte JIT note. */
export function xaElfAirJitCodeOff(): unknown {
  return 272n;
}

/**
 * Emit the PT_NOTE PHDR (file offset 232, inside the first PT_LOAD) followed by the 40-byte `ALIEN_AIR_1` note
 * (type 0x41495201) whose NUL-terminated 15-char `desc` (`M4B_X64_JIT_V01`, `A64_AIR_JIT_V01`) tags JIT-capable
 * AIR compiler binaries; it must be the last PHDR so the note bytes land at 232..272.
 */
export function xaPushAirJitNoteRaw(vbase: unknown, desc: unknown, acc: unknown): unknown {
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
export function xaPushElfPhdrRaw(flags: unknown, off: unknown, vaddr: unknown, filesz: unknown, memsz: unknown, acc: unknown): unknown {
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
export function xaAbsVal(n: unknown): unknown {
  if ((n < 0n)) {
    return (0n - n);
  } else {
    return n;
  }
}

/** Pre-relaxation pass recording each label's initial vaddr and cumulative alignment-directive count. */
export function xaPass1AlignLoop(insts: unknown, pos: unknown, vbase: unknown, acnt: unknown, tbl: unknown): unknown {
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
export function xaCanShortBrP(lbl: unknown, va: unknown, acnt: unknown, tbl: unknown): unknown {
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
export function xaRelaxPass1Loop(insts: unknown, oldp: unknown, newp: unknown, vbase: unknown, acnt: unknown, tbla: unknown, tbl1: unknown, acc: unknown): unknown {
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
export function xaRelaxP1Align16(ins: unknown, rem: unknown, oldp: unknown, newp: unknown, vbase: unknown, acnt: unknown, tbla: unknown, tbl1: unknown, acc: unknown): unknown {
  const osz = xaAlign16Pad(oldp);
  const nsz = xaAlign16Pad(newp);
  return xaRelaxPass1Loop(rem, al_wrap((oldp + osz)), al_wrap((newp + nsz)), vbase, al_wrap((acnt + 1n)), tbla, tbl1, cons(ins, acc));
}

/** Track old vs relaxed 8-byte alignment padding deltas during branch relaxation. */
export function xaRelaxP1Align8(ins: unknown, rem: unknown, oldp: unknown, newp: unknown, vbase: unknown, acnt: unknown, tbla: unknown, tbl1: unknown, acc: unknown): unknown {
  const osz = xaAlign8Pad(oldp);
  const nsz = xaAlign8Pad(newp);
  return xaRelaxPass1Loop(rem, al_wrap((oldp + osz)), al_wrap((newp + nsz)), vbase, al_wrap((acnt + 1n)), tbla, tbl1, cons(ins, acc));
}

/** Normalize, pre-measure, and relax a code IR chunk into final size, label table, and shrunk IR. */
export function xaRelaxCodeChunk(insts: unknown, startpos: unknown, vbase: unknown, seedtbl: unknown): unknown {
  const ninsts = xaNormInsts(insts);
  const p1a = xaPass1AlignLoop(ninsts, startpos, vbase, 0n, null);
  return xaRelaxPass1Loop(ninsts, startpos, startpos, vbase, 0n, tail(p1a), seedtbl, null);
}

/** Assemble code/data/bss into a 2-segment (RX text + RW data/bss) static ELF64 image at vbase 0x400000. */
export function xaEmitElfCore(codeinsts: unknown, datainsts: unknown, bsssize: unknown): unknown {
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

/** Assemble a static ELF64 binary by reusing a pre-relaxed runtime prefix chunk for fast incremental builds. */
export function xaEmitElfPfx(pfx: unknown, ucode: unknown, udata: unknown, bsssize: unknown): unknown {
  const vbase = 4194304n;
  const codeoff = 176n;
  const rtrcode = head(pfx);
  const rtend = nth(1n, pfx);
  const rttbl = nth(2n, pfx);
  const rtdata = nth(3n, pfx);
  const urel = xaRelaxCodeChunk(ucode, rtend, vbase, rttbl);
  const codeend = head(urel);
  const tbl1 = nth(1n, urel);
  const urcode = nth(2n, urel);
  const dataoff = xaPageAlign(codeend);
  const datavaddr = (vbase + dataoff);
  const p1rd = xaPass1Loop(rtdata, 0n, datavaddr, tbl1);
  const rtdsz = head(p1rd);
  const p1ud = xaPass1Loop(udata, rtdsz, datavaddr, tail(p1rd));
  const datasz = head(p1ud);
  const tbl2 = tail(p1ud);
  const bsspad = xaAlign8Pad(datasz);
  const bssvaddr = ((datavaddr + datasz) + bsspad);
  const tbl3 = xaLblPut("xa_bss_base", bssvaddr, tbl2);
  const entry = xaLookupLabel("_start", tbl3);
  const dmemsz = ((datasz + bsspad) + bsssize);
  const r0 = xaPushElfEhdrRaw(entry, null);
  const r1 = xaPushElfPhdrRaw(5n, 0n, vbase, codeend, codeend, r0);
  const r2 = xaPushElfPhdrRaw(6n, dataoff, datavaddr, datasz, dmemsz, r1);
  const r3a = xaPass2RawLoop(rtrcode, codeoff, vbase, tbl3, r2);
  const r3 = xaPass2RawLoop(urcode, rtend, vbase, tbl3, r3a);
  const padlen = (dataoff - codeend);
  const r4 = xaPushZerosRaw(padlen, r3);
  const r5a = xaPass2RawLoop(rtdata, 0n, datavaddr, tbl3, r4);
  const r5 = xaPass2RawLoop(udata, rtdsz, datavaddr, tbl3, r5a);
  const chunks = reverse(r5);
  const totbytes = (dataoff + datasz);
  return cons(totbytes, chunks);
}

/** Assemble code/data/bss into (totbytes . packed-chunks) ready for direct binary ELF output. */
export function xaEmitElfPacked(codeinsts: unknown, datainsts: unknown, bsssize: unknown): unknown {
  const core = xaEmitElfCore(codeinsts, datainsts, bsssize);
  return cons(nth(1n, core), head(core));
}

/** Seed an assembler label map from an association list of host runtime symbol addresses for JIT linking. */
export function xaBuildSymTblLoop(alist: unknown, tbl: unknown): unknown {
  if ((alist === null)) {
    return tbl;
  } else {
    const ent = head(alist);
    return xaBuildSymTblLoop(tail(alist), xaLblPut(head(ent), tail(ent), tbl));
  }
}

/** Assemble W^X JIT code+page-aligned data at jitvbase against host symbols, returning entry/globals addresses. */
export function xaEmitJitPacked(ucode: unknown, udata: unknown, symalist: unknown, jitvbase: unknown): unknown {
  const seedtbl = xaBuildSymTblLoop(symalist, null);
  const urel = xaRelaxCodeChunk(ucode, 0n, jitvbase, seedtbl);
  const codeend = head(urel);
  const tbl1 = nth(1n, urel);
  const urcode = nth(2n, urel);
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
  const r1 = xaPass2RawLoop(urcode, 0n, jitvbase, tbl2, null);
  const padlen = (dataoff - codeend);
  const r2 = xaPushZerosRaw(padlen, r1);
  const r3 = xaPass2RawLoop(dnorm, 0n, datavaddr, tbl2, r2);
  const chunks = reverse(r3);
  const totbytes = (dataoff + datasz);
  return [totbytes, dataoff, initaddr, expaddr, gsaddr, geaddr, chunks];
}

/** Initialize a streaming incremental assembler state (current-pos global-label-map reverse-chunk-acc). */
export function xaStreamNew(startpos: unknown, seedtbl: unknown): unknown {
  return [startpos, seedtbl, null];
}

/** Emit a rel32 jmp/call opcode byte plus an unresolved (label . next-vaddr) patch placeholder. */
export function xaStreamPushRel5(opc: unknown, lbl: unknown, vaddr: unknown, acc: unknown): unknown {
  const pfx = xaPk1(opc);
  const a1 = cons(pfx, acc);
  const nxt = al_wrap((vaddr + 5n));
  const ref = cons(lbl, nxt);
  return cons(ref, a1);
}

/** Emit a resolved rel32 jmp/call immediately if target is known, else emit a streaming patch ref. */
export function xaStreamEncRel5(opc: unknown, lbl: unknown, vaddr: unknown, lbls: unknown, acc: unknown): unknown {
  const dst = xaLblGetVal(lbl, lbls);
  if ((dst === null)) {
    return xaStreamPushRel5(opc, lbl, vaddr, acc);
  } else {
    return xaEncRel5Dst(opc, lbl, dst, vaddr, acc);
  }
}

/** Emit a near jcc 2-byte opcode plus an unresolved (label . next-vaddr) patch placeholder. */
export function xaStreamPushJcc(cc: unknown, lbl: unknown, vaddr: unknown, acc: unknown): unknown {
  const ccnum = xaCcCode(cc);
  const opc2 = al_wrap((128n + ccnum));
  const pfx = xaPk2(15n, opc2);
  const a1 = cons(pfx, acc);
  const nxt = al_wrap((vaddr + 6n));
  const ref = cons(lbl, nxt);
  return cons(ref, a1);
}

/** Emit a resolved near jcc immediately if target is known, else emit a streaming patch ref. */
export function xaStreamEncJcc(cc: unknown, lbl: unknown, vaddr: unknown, lbls: unknown, acc: unknown): unknown {
  const dst = xaLblGetVal(lbl, lbls);
  if ((dst === null)) {
    return xaStreamPushJcc(cc, lbl, vaddr, acc);
  } else {
    return xaEncJccDst(cc, lbl, dst, vaddr, acc);
  }
}

/** Emit a RIP-relative op's REX+opcode+ModRM prefix plus an unresolved (label . next-vaddr) placeholder. */
export function xaStreamPushRipop(opc: unknown, r: unknown, lbl: unknown, vaddr: unknown, acc: unknown): unknown {
  const rex = xaRexW1(xaRegHi(r), 0n);
  const mrm = xaModrm(0n, xaRegLo(r), 5n);
  const pfx = (216172782113783808n | (rex | (al_wrap((opc << 8n)) | al_wrap((mrm << 16n)))));
  const a1 = cons(pfx, acc);
  const nxt = al_wrap((vaddr + 7n));
  const ref = cons(lbl, nxt);
  return cons(ref, a1);
}

/** Emit a resolved RIP-relative op immediately if target is known, else emit a streaming patch ref. */
export function xaStreamEncRipop(opc: unknown, r: unknown, lbl: unknown, vaddr: unknown, lbls: unknown, acc: unknown): unknown {
  const dst = xaLblGetVal(lbl, lbls);
  if ((dst === null)) {
    return xaStreamPushRipop(opc, r, lbl, vaddr, acc);
  } else {
    return xaEncRipopDst(opc, r, lbl, dst, vaddr, acc);
  }
}

/** Streaming pass-2 instruction encoder deferring forward rel32/RIP references as patch pairs. */
export function xaStreamEncInst(ins: unknown, vaddr: unknown, lbls: unknown, acc: unknown): unknown {
  const op = head(ins);
  switch (op) {
    case 7n:
    {
      return xaStreamEncRel5(233n, nth(1n, ins), vaddr, lbls, acc);
    }
    case 9n:
    {
      return xaStreamEncRel5(232n, nth(1n, ins), vaddr, lbls, acc);
    }
    case 5n:
    {
      return xaStreamEncJcc(nth(1n, ins), nth(2n, ins), vaddr, lbls, acc);
    }
    case 15n:
    {
      return xaStreamEncRipop(141n, nth(1n, ins), nth(2n, ins), vaddr, lbls, acc);
    }
    case 16n:
    {
      return xaStreamEncRipop(139n, nth(1n, ins), nth(2n, ins), vaddr, lbls, acc);
    }
    case 17n:
    {
      return xaStreamEncRipop(137n, nth(2n, ins), nth(1n, ins), vaddr, lbls, acc);
    }
    default:
    {
      return xaEncInstRaw(ins, vaddr, lbls, acc);
    }
  }
}

/** Tail-recursively encode one relaxed IR chunk in streaming mode onto the shared chunk accumulator. */
export function xaStreamPass2Loop(insts: unknown, pos: unknown, vbase: unknown, lbls: unknown, acc: unknown): unknown {
  if ((insts === null)) {
    return acc;
  } else {
    const ins = head(insts);
    const sz = xaInstSize(ins, pos);
    const va = al_wrap((vbase + pos));
    const nacc = xaStreamEncInst(ins, va, lbls, acc);
    return xaStreamPass2Loop(tail(insts), al_wrap((pos + sz)), vbase, lbls, nacc);
  }
}

/**
 * Packs a pass-1 byte offset and alignment count into one fixnum `(pos << 20) | acnt` (falling back to a
 * cons pair) for allocation-free short-branch checks.
 */
export function xaPackPosAcnt(pos: unknown, acnt: unknown): unknown {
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
export function xaCanShortBrPosP(lbl: unknown, pos: unknown, acnt: unknown, tbl: unknown): unknown {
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
 * Fused pass-1 scan over one function's numeric IR that sizes instructions and records compact label,
 * relaxable-branch, and align events in 5 registers (`meta` packs hasbr|acnt<<1|nlbls<<21); returns `nil`
 * if symbolic opcodes require normalization.
 */
export function xaStreamPass1AlignFn(insts: unknown, pos: unknown, run: unknown, evts: unknown, meta: unknown): unknown {
  if ((insts === null)) {
    return [pos, run, evts, (meta >> 21n), al_bool((!((meta & 1n) === 0n)))];
  } else {
    const ins = head(insts);
    const rest = tail(insts);
    const op = head(ins);
    switch (op) {
      case 0n:
      {
        const lbl = head(tail(ins));
        const pa = xaPackPosAcnt(pos, ((meta >> 1n) & 1048575n));
        return xaStreamPass1AlignFn(rest, pos, 0n, cons(cons(al_wrap((run << 6n)), cons(pa, lbl)), evts), al_wrap((meta + 2097152n)));
      }
      case 1n:
      {
        return xaStreamPass1AlignFn(rest, al_wrap((pos + 3n)), al_wrap((run + 3n)), evts, meta);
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
        return xaStreamPass1AlignFn(rest, al_wrap((pos + sz)), al_wrap((run + sz)), evts, meta);
      }
      case 3n:
      case 39n:
      {
        const t1 = tail(ins);
        const bl = (head(t1) & 7n);
        const disp = head(tail(t1));
        const sib = ((bl === 4n) ? 1n : 0n);
        const sz = (((disp === 0n) && (!(bl === 5n))) ? al_wrap((3n + sib)) : (((disp >= -128n) && (disp <= 127n)) ? al_wrap((4n + sib)) : al_wrap((7n + sib))));
        return xaStreamPass1AlignFn(rest, al_wrap((pos + sz)), al_wrap((run + sz)), evts, meta);
      }
      case 4n:
      {
        const t1 = tail(ins);
        const sz = xaMovriSize(head(t1), head(tail(t1)));
        return xaStreamPass1AlignFn(rest, al_wrap((pos + sz)), al_wrap((run + sz)), evts, meta);
      }
      case 5n:
      {
        const lbl = head(tail(tail(ins)));
        const pa = xaPackPosAcnt(pos, ((meta >> 1n) & 1048575n));
        return xaStreamPass1AlignFn(rest, al_wrap((pos + 6n)), 0n, cons(cons((al_wrap((run << 6n)) | 5n), cons(pa, lbl)), evts), (meta | 1n));
      }
      case 6n:
      case 8n:
      case 52n:
      case 53n:
      case 54n:
      case 68n:
      case 75n:
      {
        return xaStreamPass1AlignFn(rest, al_wrap((pos + 2n)), al_wrap((run + 2n)), evts, meta);
      }
      case 7n:
      {
        const lbl = head(tail(ins));
        const pa = xaPackPosAcnt(pos, ((meta >> 1n) & 1048575n));
        return xaStreamPass1AlignFn(rest, al_wrap((pos + 5n)), 0n, cons(cons((al_wrap((run << 6n)) | 7n), cons(pa, lbl)), evts), (meta | 1n));
      }
      case 9n:
      case 69n:
      case 79n:
      case 80n:
      case 92n:
      case 93n:
      {
        return xaStreamPass1AlignFn(rest, al_wrap((pos + 5n)), al_wrap((run + 5n)), evts, meta);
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
        return xaStreamPass1AlignFn(rest, al_wrap((pos + sz)), al_wrap((run + sz)), evts, meta);
      }
      case 13n:
      {
        const t1 = tail(ins);
        const sz = xaTestriSize(head(t1), head(tail(t1)));
        return xaStreamPass1AlignFn(rest, al_wrap((pos + sz)), al_wrap((run + sz)), evts, meta);
      }
      case 15n:
      case 16n:
      case 17n:
      {
        return xaStreamPass1AlignFn(rest, al_wrap((pos + 7n)), al_wrap((run + 7n)), evts, meta);
      }
      case 18n:
      case 19n:
      {
        const sz = ((head(tail(ins)) >= 8n) ? 2n : 1n);
        return xaStreamPass1AlignFn(rest, al_wrap((pos + sz)), al_wrap((run + sz)), evts, meta);
      }
      case 21n:
      {
        return xaStreamPass1AlignFn(rest, al_wrap((pos + 1n)), al_wrap((run + 1n)), evts, meta);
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
        return xaStreamPass1AlignFn(rest, al_wrap((pos + 3n)), al_wrap((run + 3n)), evts, meta);
      }
      case 34n:
      case 35n:
      case 36n:
      case 37n:
      case 76n:
      case 78n:
      case 139n:
      {
        return xaStreamPass1AlignFn(rest, al_wrap((pos + 4n)), al_wrap((run + 4n)), evts, meta);
      }
      case 51n:
      {
        return xaStreamPass1AlignFn(rest, al_wrap((pos + xaAlign16Pad(pos))), 0n, cons((al_wrap((run << 6n)) | 51n), evts), al_wrap((meta + 2n)));
      }
      case 50n:
      {
        return xaStreamPass1AlignFn(rest, al_wrap((pos + xaAlign8Pad(pos))), 0n, cons((al_wrap((run << 6n)) | 50n), evts), al_wrap((meta + 2n)));
      }
      default:
      {
        if (numberp(op)) {
          const sz = xaInstSize(ins, pos);
          return xaStreamPass1AlignFn(rest, al_wrap((pos + sz)), al_wrap((run + sz)), evts, meta);
        } else {
          return null;
        }
      }
    }
  }
}

/** Populates a hash map of label -> packed `(pos, acnt)` from compact pass-1 events for branch-relaxation lookup (>8 labels). */
export function xaBuildTblaMap(fevts: unknown, tbl: unknown): unknown {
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
export function xaBuildTblaAlist(fevts: unknown, tbl: unknown): unknown {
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
export function xaApplyEvtsNobr(fevts: unknown, vbase: unknown, usemap: unknown, gtbl: unknown, ltbl: unknown): unknown {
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
export function xaStreamAddIr(insts: unknown, vbase: unknown, sst: unknown): unknown {
  return xaStreamAddFnIr(insts, vbase, sst);
}

/**
 * Walks compact pass-1 events in one pass to relax eligible `jcc`/`jmp` branches to 2-byte `rel8` form, recompute
 * align padding and label addresses, and record per-branch short flags.
 */
export function xaRelaxFnEvents(evts: unknown, newp: unknown, vbase: unknown, tbla: unknown, usemap: unknown, gtbl: unknown, ltbl: unknown, brflags: unknown): unknown {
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
export function xaStreamFnEncInst(ins: unknown, vaddr: unknown, gtbl: unknown, ltbl: unknown, acc: unknown): unknown {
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
export function xaStreamFnPass2Loop(insts: unknown, va: unknown, gtbl: unknown, ltbl: unknown, brflags: unknown, acc: unknown): unknown {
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
        const t1 = tail(ins);
        const dst = head(t1);
        const src = head(tail(t1));
        const rex = xaRexW1(xaRegHi(src), xaRegHi(dst));
        const mrm = xaModrm(3n, xaRegLo(src), xaRegLo(dst));
        return xaStreamFnPass2Loop(rest, al_wrap((va + 3n)), gtbl, ltbl, brflags, cons((216172782113818880n | (rex | al_wrap((mrm << 16n)))), acc));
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
        const hdr = (xaRexW1(xaRegHi(r), xaRegHi(base)) | opc8);
        const rl = xaRegLo(r);
        const bl = xaRegLo(base);
        const hassib = al_bool((bl === 4n));
        if (((disp === 0n) && (!(bl === 5n)))) {
          const h3 = (hdr | al_wrap((xaModrm(0n, rl, bl) << 16n)));
          if (al_truthy(hassib)) {
            return xaStreamFnPass2Loop(rest, al_wrap((va + 4n)), gtbl, ltbl, brflags, cons((288230376755691520n | h3), acc));
          } else {
            return xaStreamFnPass2Loop(rest, al_wrap((va + 3n)), gtbl, ltbl, brflags, cons((216172782113783808n | h3), acc));
          }
        } else if (((disp >= -128n) && (disp <= 127n))) {
          const h3 = (hdr | al_wrap((xaModrm(1n, rl, bl) << 16n)));
          if (al_truthy(hassib)) {
            return xaStreamFnPass2Loop(rest, al_wrap((va + 5n)), gtbl, ltbl, brflags, cons((360287970793619456n | (h3 | al_wrap(((disp & 255n) << 32n)))), acc));
          } else {
            return xaStreamFnPass2Loop(rest, al_wrap((va + 4n)), gtbl, ltbl, brflags, cons((288230376151711744n | (h3 | al_wrap(((disp & 255n) << 24n)))), acc));
          }
        } else {
          const d32 = (xaChkI32(disp, "mem32") & 4294967295n);
          const h3 = (hdr | al_wrap((xaModrm(2n, rl, bl) << 16n)));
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
        const hdr = (xaRexRb((al_truthy(is3) ? 1n : 0n), xaRegHi(r), xaRegHi(base)) | opc8);
        const rl = xaRegLo(r);
        const bl = xaRegLo(base);
        const hassib = al_bool((bl === 4n));
        if (((disp === 0n) && (!(bl === 5n)))) {
          const h3 = (hdr | al_wrap((xaModrm(0n, rl, bl) << 16n)));
          if (al_truthy(hassib)) {
            return xaStreamFnPass2Loop(rest, al_wrap((va + 4n)), gtbl, ltbl, brflags, cons((288230376755691520n | h3), acc));
          } else {
            return xaStreamFnPass2Loop(rest, al_wrap((va + 3n)), gtbl, ltbl, brflags, cons((216172782113783808n | h3), acc));
          }
        } else if (((disp >= -128n) && (disp <= 127n))) {
          const h3 = (hdr | al_wrap((xaModrm(1n, rl, bl) << 16n)));
          if (al_truthy(hassib)) {
            return xaStreamFnPass2Loop(rest, al_wrap((va + 5n)), gtbl, ltbl, brflags, cons((360287970793619456n | (h3 | al_wrap(((disp & 255n) << 32n)))), acc));
          } else {
            return xaStreamFnPass2Loop(rest, al_wrap((va + 4n)), gtbl, ltbl, brflags, cons((288230376151711744n | (h3 | al_wrap(((disp & 255n) << 24n)))), acc));
          }
        } else {
          const d32 = (xaChkI32(disp, "mem32") & 4294967295n);
          const h3 = (hdr | al_wrap((xaModrm(2n, rl, bl) << 16n)));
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
          return xaStreamFnPass2Loop(rest, al_wrap((va + 2n)), gtbl, ltbl, brflags, cons(xaPk2(65n, opb), acc));
        } else {
          return xaStreamFnPass2Loop(rest, al_wrap((va + 1n)), gtbl, ltbl, brflags, cons(xaPk1(opb), acc));
        }
      }
      case 19n:
      {
        const r = head(tail(ins));
        const hi = xaRegHi(r);
        const opb = al_wrap((88n + xaRegLo(r)));
        if ((hi === 1n)) {
          return xaStreamFnPass2Loop(rest, al_wrap((va + 2n)), gtbl, ltbl, brflags, cons(xaPk2(65n, opb), acc));
        } else {
          return xaStreamFnPass2Loop(rest, al_wrap((va + 1n)), gtbl, ltbl, brflags, cons(xaPk1(opb), acc));
        }
      }
      case 21n:
      {
        return xaStreamFnPass2Loop(rest, al_wrap((va + 1n)), gtbl, ltbl, brflags, cons(xaPk1(195n), acc));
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
        const t1 = tail(ins);
        const dst = head(t1);
        const src = head(tail(t1));
        const opc = xaAluRrOpcode(op);
        const rex = xaRexW1(xaRegHi(src), xaRegHi(dst));
        const mrm = xaModrm(3n, xaRegLo(src), xaRegLo(dst));
        return xaStreamFnPass2Loop(rest, al_wrap((va + 3n)), gtbl, ltbl, brflags, cons((216172782113783808n | (rex | (al_wrap((opc << 8n)) | al_wrap((mrm << 16n))))), acc));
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
export function xaStreamFnPass2Unaligned(insts: unknown, pos: unknown, vbase: unknown, gtbl: unknown, ltbl: unknown, brflags: unknown, acc: unknown): unknown {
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
export function xaStreamFnPass2(insts: unknown, pos: unknown, vbase: unknown, gtbl: unknown, ltbl: unknown, brflags: unknown, acc: unknown): unknown {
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
export function xaStreamAddFnIrNorm(ninsts: unknown, pos: unknown, vbase: unknown, gtbl: unknown, acc: unknown): unknown {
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
export function xaStreamAddFnIr(insts: unknown, vbase: unknown, sst: unknown): unknown {
  return xaStreamAddFnIrNorm(insts, head(sst), vbase, nth(1n, sst), nth(2n, sst));
}

/**
 * Resolves reversed XAO chunk relocations against the final label table into an `i64-vec` of
 * `(fwd-idx, packed-rel32)` patches, failing on unknown labels or `i32` overflow.
 */
export function xaStreamResolveRelsRev(rrels: unknown, last: unknown, cvbase: unknown, tbl: unknown, acc: unknown): unknown {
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
export function xaStreamResolveRels(rels: unknown, last: unknown, cvbase: unknown, tbl: unknown, acc: unknown): unknown {
  if ((rels === null)) {
    return [...null];
  } else if ((tbl === null)) {
    throw new Error(("Unknown x86 label: " + xaGasLbl(head(tail(head(rels))))));
  } else {
    return xaStreamResolveRelsRev(reverse(rels), last, cvbase, tbl, null);
  }
}

/** Produce a patched (pvec rvec) pair for an XAO cached code chunk against the final global label map. */
export function xaStreamResolveChunk(el: unknown, tbl: unknown): unknown {
  const pvec = al_at(el, 0n);
  const plen = al_at(el, 1n);
  const rels = al_at(el, 2n);
  const cvbase = al_at(el, 3n);
  const rvec = xaStreamResolveRels(rels, al_wrap((plen - 1n)), cvbase, tbl, null);
  return [pvec, rvec];
}

/** Resolve one deferred streaming (label . next-vaddr) pair into a packed 4-byte rel32 chunk. */
export function xaStreamResolveRef(el: unknown, rem: unknown, tbl: unknown, out: unknown): unknown {
  const lbl = head(el);
  const dst = xaLookupLabel(lbl, tbl);
  const nxt = tail(el);
  const rel = xaChkI32Lbl(al_wrap((dst - nxt)), lbl);
  const pk = xaPkU32(rel);
  return xaStreamResolveLoop(rem, tbl, cons(pk, out));
}

/** Worker resolving one `(el . tbl)` chunk-relocation task in parallel. */
export function xaStreamResolveChunkTask(task: unknown): unknown {
  return xaStreamResolveChunk(head(task), tail(task));
}

/** Collect all deferred XAO/parallel chunk vectors from `revacc` into a reverse task list for parallel resolution. */
export function xaStreamCollectVecTasks(revacc: unknown, tbl: unknown, cnt: unknown, acc: unknown): unknown {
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
export function xaStreamTasksToVec(xs: unknown): unknown {
  if ((xs === null)) {
    return [];
  } else {
    return vec(...xs);
  }
}

/** Reverse the streaming chunk accumulator while substituting pre-resolved chunk vectors and patching scalar rel32 refs. */
export function xaStreamResolveParLoop(revacc: unknown, tbl: unknown, resVec: unknown, vidx: unknown, out: unknown): unknown {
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
      return xaStreamResolveParLoop(tail(revacc), tbl, resVec, al_wrap((vidx + 1n)), cons(al_at(resVec, vidx), out));
    } else {
      return xaStreamResolveParLoop(tail(revacc), tbl, resVec, vidx, cons(el, out));
    }
  }
}

/** Resolve code chunks into the existing forward data tail, parallelizing when at least four vectors exist. */
export function xaStreamResolveAll(revacc: unknown, tbl: unknown, out: unknown): unknown {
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
export function xaStreamResolveLoop(revacc: unknown, tbl: unknown, out: unknown): unknown {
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
 * Finalize a streaming assembler session with .data/.bss layout, ELF64 headers, and relocation patching; a non-nil
 * `note-desc` adds the AIR JIT capability PT_NOTE (the stream must then start at `xa-elf-air-jit-code-off`).
 */
export function xaStreamFinishElfOpts(sst: unknown, rtdata: unknown, udata: unknown, bsssize: unknown, noteDesc: unknown): unknown {
  const vbase = 4194304n;
  const codeend = head(sst);
  const tbl1 = nth(1n, sst);
  const codeacc = nth(2n, sst);
  const rtnorm = xaNormInsts(rtdata);
  const unorm = xaNormInsts(udata);
  const dataoff = xaPageAlign(codeend);
  const datavaddr = (vbase + dataoff);
  const p1rd = xaPass1Loop(rtnorm, 0n, datavaddr, tbl1);
  const rtdsz = head(p1rd);
  const p1ud = xaPass1Loop(unorm, rtdsz, datavaddr, tail(p1rd));
  const datasz = head(p1ud);
  const tbl2 = tail(p1ud);
  const bsspad = xaAlign8Pad(datasz);
  const bssvaddr = ((datavaddr + datasz) + bsspad);
  const tbl3 = xaLblPut("xa_bss_base", bssvaddr, tbl2);
  const entry = xaLookupLabel("_start", tbl3);
  const dmemsz = ((datasz + bsspad) + bsssize);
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

/** Finalize a streaming assembler session into a plain 2-PHDR static ELF64 image. */
export function xaStreamFinishElf(sst: unknown, rtdata: unknown, udata: unknown, bsssize: unknown): unknown {
  return xaStreamFinishElfOpts(sst, rtdata, udata, bsssize, null);
}

/** Finalize a streaming W^X JIT session with page-aligned user data, relocation patching, and export addresses. */
export function xaStreamFinishJit(sst: unknown, udata: unknown, jitvbase: unknown): unknown {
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
export function xaPkHexLoop(val: bigint, cnt: bigint, acc: XaIrStrList): string {
  if ((cnt <= 0n)) {
    return xaJoinRev(acc);
  } else {
    const b = (val & 255n);
    const nxt = (val >> 8n);
    return xaPkHexLoop(nxt, al_wrap((cnt - 1n)), cons(xaHexByte(b), acc));
  }
}

/** Hex-render an XAO i64-vec chunk while splicing patched relocation words from rvec in index order. */
export function xaPvecChunkHexLoop(pvec: bigint[], plen: bigint, rvec: bigint[], rlen: bigint, pi: bigint, ri: bigint, acc: XaIrStrList): string {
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
export function xaChunkToHex(ch: unknown): string {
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
export function xaChunksToHexLoop(xs: readonly unknown[], acc: XaIrStrList): string {
  if ((xs === null)) {
    return xaJoinRev(acc);
  } else {
    return xaChunksToHexLoop(tail(xs), cons(xaChunkToHex(head(xs)), acc));
  }
}

/** Assemble code/data/bss into an xa-elfres record containing the full hex-encoded ELF64 image. */
export function xaEmitElfHex(codeinsts: unknown, datainsts: unknown, bsssize: unknown): unknown {
  const core = xaEmitElfCore(codeinsts, datainsts, bsssize);
  const fullhex = xaChunksToHexLoop(head(core), null);
  return makeXaElfres(fullhex, nth(1n, core), nth(2n, core), nth(3n, core), nth(4n, core));
}

