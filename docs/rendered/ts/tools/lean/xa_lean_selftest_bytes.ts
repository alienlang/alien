// [Alien pure view (ts) | 8 fns, 0 structs | 2 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s: string): symbol => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
const al_str = (x: any): string => (typeof x === "symbol" ? (Symbol.keyFor(x) ?? x.description ?? "") : (x === null ? "nil" : (x === true ? "t" : (x === false ? "nil" : String(x))))); // str: symbols by name, nil/bool as nil/t, integers without n
const al_truthy = (x: any) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)
const al_bool = (x: any): any => (x ? true : null); // Alien predicates return true or null (nil)
const al_eq = (a: any, b: any): any => (a === b ? true : null); // eq: identity (numbers by value; returns true or null)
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

/** Alien source of the bytes suite: one function per primitive family, typed where a `_typed` companion is expected. */
// local
function xalStBytesSrc(): string {
  return ("(def mulhi ((a i64) (b i64)) -> i64 (fxmulhi a b))\n" + "(def mulhi-any (a b) (fxmulhi a b))\n" + "(def le32 ((s str) (o i64)) -> i64 (bytes-u32-at s o))\n" + "(def loads (s) (list (bytes-u16-at s 0) (bytes-u56-at s 1) (bytes-u64-at s 0) (bytes-u16be-at s 0) (bytes-u32be-at s 4)))\n" + "(def byte-at (s i) (byte s i))\n" + "(def slice (s i j) (sub s i j))\n" + "(def rejoin (s) (cat (sub s 0 2) (sub s 2 (len s))))\n" + "(def pack ((x i64) (y i64)) -> str\n" + "  (let* (((b !strbuf) (strbuf-new 16))\n" + "         ((b !strbuf) (strbuf-push-byte! b x))\n" + "         ((b !strbuf) (strbuf-push-u16! b y))\n" + "         ((b !strbuf) (strbuf-push-u32! b y))\n" + "         ((b !strbuf) (strbuf-push-u56! b y))\n" + "         ((b !strbuf) (strbuf-push-u64! b y)))\n" + "    (strbuf-to-str b)))\n" + "(def push-any (b x) (strbuf-push-u64! b x))\n" + "(def clamp ((k str)) -> str (cat (bytes-byte (fxand (byte k 0) 248)) (sub k 1 3) (bytes-byte (fxor (fxand (byte k 3) 127) 64))))\n" + "(def raw () (cat (bytes-byte 255) (bytes-u32 -1)))\n" + "(def same-a () (equal (bytes-byte 97) \"a\"))\n" + "(def sym-of (s) (sym s))\n" + "(def crc-str ((seed i64) (s str) (off i64) (n i64)) -> i64 (crc32-ieee-str seed s off n))\n" + "(def crc-u8 ((seed i64) (v u8-vec) (off i64) (n i64)) -> i64 (crc32-ieee-u8-vec seed v off n))\n" + "(def adl-str ((st i64) (s str) (off i64) (n i64)) -> i64 (adler32-update st s off n))\n" + "(def adl-u8 ((st i64) (v u8-vec) (off i64) (n i64)) -> i64 (adler32-update st v off n))\n" + "(def adl-cmb ((a1 i64) (a2 i64) (n2 i64)) -> i64 (adler32-combine a1 a2 n2))\n" + "(def u8-rd ((v u8-vec) (o i64)) -> i64 (+ (u8-vec-u16-at v o) (+ (u8-vec-u32-at v o) (u8-vec-u56-at v o))))\n" + "(def u8-wr ((v u8-vec)) -> u8-vec (u8-vec-fill (u8-vec-copy (u8-vec-set-u56 (u8-vec-set-u32 (u8-vec-set-u16 v 0 -1) 2 305419896) 1 -1) 2 v 0 4) 6 2 -86))\n");
}

/** Runtime word model of `rt_b_fxmulhi` and its proof of exact agreement with the prelude's `aFxMulHiInt`. */
// local
function xalStBytesFxmulhiThms(): string {
  return ("def wrap64 (x : Int) : Int := (x + 2^63) % 2^64 - 2^63\n" + "-- rt_b_fxmulhi on tagged words 8a and 8b: (fix-word (and (shl (mulh wa wb) 1) -8)), read back by sar 3.\n" + "def rtFxMulHi (a b : Int) : Int :=\n" + "  let h := (8 * a) * (8 * b) / 2^64\n" + "  let w := wrap64 (2 * h)\n" + "  (w - w % 8) / 8\n" + "theorem fix_prod_bounds (a b : Int) (ha1 : -(2^60 : Int) ≤ a) (ha2 : a < 2^60) (hb1 : -(2^60 : Int) ≤ b)\n" + "    (hb2 : b < 2^60) : -(2^120 : Int) ≤ a * b ∧ a * b ≤ 2^120 := by\n" + "  have e1 := Int.mul_nonneg (show (0:Int) ≤ a + 2^60 by omega) (show (0:Int) ≤ b + 2^60 by omega)\n" + "  have e2 := Int.mul_nonneg (show (0:Int) ≤ 2^60 - a by omega) (show (0:Int) ≤ 2^60 - b by omega)\n" + "  have e3 := Int.mul_nonneg (show (0:Int) ≤ a + 2^60 by omega) (show (0:Int) ≤ 2^60 - b by omega)\n" + "  have e4 := Int.mul_nonneg (show (0:Int) ≤ 2^60 - a by omega) (show (0:Int) ≤ b + 2^60 by omega)\n" + "  simp only [Int.add_mul, Int.mul_add, Int.sub_mul, Int.mul_sub] at e1 e2 e3 e4\n" + "  omega\n" + "theorem fx_wrap_eq (n : Int) : BytesTest.aFxWrap n = if n % 2305843009213693952 >= 1152921504606846976 then n % 2305843009213693952 - 2305843009213693952 else n % 2305843009213693952 := rfl\n" + "theorem st_fxmulhi_runtime_word (a b : Int) (ha : BytesTest.aIsFix a = true) (hb : BytesTest.aIsFix b = true) :\n" + "    BytesTest.aFxMulHiInt a b = rtFxMulHi a b := by\n" + "  simp only [BytesTest.aIsFix, BytesTest.aFxHalf, decide_eq_true_eq] at ha hb\n" + "  have hwa : BytesTest.aFxWrap a = a := by rw [fx_wrap_eq]; split <;> omega\n" + "  have hwb : BytesTest.aFxWrap b = b := by rw [fx_wrap_eq]; split <;> omega\n" + "  have hp := fix_prod_bounds a b (by omega) (by omega) (by omega) (by omega)\n" + "  have h64 : (8 * a) * (8 * b) = 64 * (a * b) := by\n" + "    rw [Int.mul_assoc, Int.mul_left_comm a 8 b, ← Int.mul_assoc]; rfl\n" + "  simp only [BytesTest.aFxMulHiInt, hwa, hwb, rtFxMulHi, wrap64, h64, BytesTest.aFxHalf,\n" + "    Int.fdiv_eq_ediv_of_nonneg _ (by decide : (0:Int) ≤ 1152921504606846976)]\n" + "  generalize a * b = p at hp ⊢\n" + "  rw [fx_wrap_eq]\n" + "  split <;> omega\n" + "theorem st_fxmulhi_typed (a b : Int) : BytesTest.mulhi_typed a b = BytesTest.aFxMulHiInt a b := rfl\n" + "theorem st_fxmulhi_values :\n" + "    BytesTest.mulhi (.int 3) (.int 5) = .int 0 ∧\n" + "    BytesTest.mulhi (.int 576460752303423488) (.int 4) = .int 2 ∧\n" + "    BytesTest.mulhi (.int (-1)) (.int 1) = .int (-1) ∧\n" + "    BytesTest.mulhi (.int 0) (.int (-1152921504606846976)) = .int 0 ∧\n" + "    BytesTest.mulhi (.int 2251799813685375) (.int 85568392920044250) = .int 167125767421970 ∧\n" + "    BytesTest.mulhi (.int (-1152921504606846976)) (.int (-1152921504606846976)) = .int (-1152921504606846976) ∧\n" + "    BytesTest.mulhi_any (.int 1152921504606846976) (.int 1) = .err \"not-fixnum\" ∧\n" + "    BytesTest.mulhi_any (.int 1) (.int (-1152921504606846977)) = .err \"not-fixnum\" ∧\n" + "    BytesTest.mulhi_any (.str \"a\") (.int 1) = .err \"not-fixnum\" := by model_decide\n");
}

/** Kernel checks of the word loads, `byte` / `sub` index normalization and invalid UTF-8 byte strings. */
// local
function xalStBytesLoadThms(): string {
  return ("theorem st_bytes_loads :\n" + "    BytesTest.loads (.str [1, 2, 3, 4, 5, 6, 7, 8]) = BytesTest.aList [.int 513, .int 2259522249032450,\n" + "      .int 578437695752307201, .int 258, .int 84281096] ∧\n" + "    BytesTest.le32 (.str \"abcd\") (.int 0) = .int 1684234849 ∧\n" + "    BytesTest.aBytesU64At (.str [255, 255, 255, 255, 255, 255, 255, 255]) (.int 0) = .int 18446744073709551615 := by\n" + "  model_decide\n" + "theorem st_bytes_load_reject :\n" + "    BytesTest.le32 (.str \"abc\") (.int 0) = .err \"i64-range\" ∧ BytesTest.aBytesU32At (.str \"abc\") (.int 0) = .err \"oob\" ∧\n" + "    BytesTest.aBytesU32At (.str \"abcd\") (.int (-1)) = .err \"oob\" ∧\n" + "    BytesTest.aBytesU32At (.str \"abcde\") (.int 2) = .err \"oob\" ∧\n" + "    BytesTest.aBytesU32At (.str \"abcd\") (.int 1152921504606846976) = .err \"not-fixnum\" ∧\n" + "    BytesTest.aBytesU16At (.int 7) (.int 0) = .err \"not-str\" := by model_decide\n" + "theorem st_byte_index :\n" + "    BytesTest.byte_at (.str \"abc\") (.int (-1)) = .int 99 ∧ BytesTest.byte_at (.str \"abc\") (.int (-3)) = .int 97 ∧\n" + "    BytesTest.byte_at (.str \"abc\") (.int (-4)) = .err \"oob\" ∧ BytesTest.byte_at (.str \"abc\") (.int 3) = .err \"oob\" ∧\n" + "    BytesTest.byte_at (.str \"abc\") (.int 1152921504606846976) = .err \"not-fixnum\" ∧\n" + "    BytesTest.byte_at (.str [200, 255]) (.int 1) = .int 255 := by model_decide\n" + "theorem st_sub_bytes :\n" + "    BytesTest.slice (.str \"hello\") (.int (-3)) (.int 100) = .str \"llo\" ∧\n" + "    BytesTest.slice (.str \"hello\") (.int 4) (.int 1) = .str \"\" ∧\n" + "    BytesTest.slice (.str [104, 195, 169]) (.int 0) (.int 2) = .str [104, 195] ∧\n" + "    BytesTest.rejoin (.str [104, 195, 169]) = .str [104, 195, 169] ∧\n" + "    BytesTest.slice (.str \"hello\") (.int 0) (.int 1152921504606846976) = .err \"not-fixnum\" := by model_decide\n" + "theorem st_nonutf8_text :\n" + "    BytesTest.aStr (.str [255]) = .str [255] ∧ BytesTest.aHasUnprintable (.pair (.str [255]) .nil) = true ∧\n" + "    BytesTest.aDecodeUtf8 [255] = none ∧ BytesTest.aLen (.str [255, 0]) = .int 2 := by model_decide\n" + "theorem st_nonutf8_sym : BytesTest.sym_of (.str [255]) = BytesTest.aUnmodelled \"non-utf8-sym\" (.str [255]) := by\n" + "  have h : BytesTest.aDecodeUtf8 [255] = none := by decide +kernel\n" + "  simp [BytesTest.sym_of, BytesTest.aBytesToSym, h]\n");
}

/**
 * Kernel checks of the builder model: wrapping `push-byte!`, low-byte truncation of negative and BigInt words, the
 * capacity cap and the argument checks that precede any builder access.
 */
// local
function xalStBytesBuilderThms(): string {
  return ("theorem st_strbuf_pack :\n" + "    BytesTest.pack (.int 321) (.int (-2)) = .str [65, 254, 255, 254, 255, 255, 255, 254, 255, 255, 255, 255, 255, 255,\n" + "      254, 255, 255, 255, 255, 255, 255, 255] := by model_decide\n" + "theorem st_strbuf_words :\n" + "    BytesTest.push_any (.strbuf []) (.int 18446744073709551621) = .strbuf [5, 0, 0, 0, 0, 0, 0, 0] ∧\n" + "    BytesTest.push_any (.strbuf [1]) (.int (-18446744073709551617)) = .strbuf [1, 255, 255, 255, 255, 255, 255, 255, 255] ∧\n" + "    BytesTest.push_any (.strbuf []) (.str \"a\") = .err \"not-num\" ∧\n" + "    BytesTest.push_any (.str \"x\") (.int 1) = .err \"not-strbuf\" ∧\n" + "    BytesTest.aStrbufPushByte (.strbuf []) (.int 1152921504606846976) = .err \"not-num\" ∧\n" + "    BytesTest.aStrbufPushByte (.strbuf []) (.int (-1)) = .strbuf [255] := by model_decide\n" + "theorem st_strbuf_caps :\n" + "    BytesTest.aStrbufNew (.int 268435457) = .err \"oob\" ∧ BytesTest.aStrbufNew (.int (-1)) = .err \"oob\" ∧\n" + "    BytesTest.aStrbufNew (.int 268435456) = .strbuf [] ∧ BytesTest.aStrbufLen (.strbuf [1, 2]) = .int 2 ∧\n" + "    BytesTest.aStrbufToStr (.str \"a\") = .err \"not-strbuf\" := by model_decide\n" + "theorem st_bytes_ctors :\n" + "    BytesTest.clamp (.str [255, 1, 2, 255]) = .str [248, 1, 2, 127] ∧ BytesTest.raw = .str [255, 255, 255, 255, 255] ∧\n" + "    BytesTest.same_a = BytesTest.aTrue := by model_decide\n" + "theorem st_checksums_exact :\n" + "    BytesTest.crc_str (.int 0) (.str \"123456789\") (.int 0) (.int 9) = .int 3421780262 ∧\n" + "    BytesTest.crc_u8 (.int 0) (.u8vec [49, 50, 51, 52, 53, 54, 55, 56, 57]) (.int 0) (.int 9) = .int 3421780262 ∧\n" + "    BytesTest.crc_str (.int 305419896) (.str \"\") (.int 0) (.int 0) = .int 305419896 ∧\n" + "    BytesTest.adl_str (.int 1) (.str \"Wikipedia\") (.int 0) (.int 9) = .int 300286872 ∧\n" + "    BytesTest.adl_u8 (.int 1) (.u8vec [87, 105, 107, 105, 112, 101, 100, 105, 97]) (.int 0) (.int 9) = .int 300286872 ∧\n" + "    BytesTest.adl_cmb (.int 64618901) (.int 103285252) (.int 5) = .int 300286872 ∧\n" + "    BytesTest.aCrc32IeeeU8Vec (.str \"0\") (.i64vec [0, 0, 0, 0]) (.int 0) (.int 0) = .err \"type\" ∧\n" + "    BytesTest.aAdler32Update (.int 65521) (.str \"\") (.int 0) (.int 0) = .err \"adler32-state\" ∧\n" + "    BytesTest.aAdler32Combine (.int 1) (.int 1) (.int (-1)) = .err \"adler32-len\" := by\n" + "  simp [BytesTest.crc_str, BytesTest.crc_u8, BytesTest.adl_str, BytesTest.adl_u8, BytesTest.adl_cmb]\n" + "  decide +kernel\n" + "theorem st_u8_vec_r1_exact :\n" + "    BytesTest.aU8VecU16At (.u8vec [52, 18, 0]) (.int 0) = .int 4660 ∧\n" + "    BytesTest.aU8VecU32At (.u8vec [120, 86, 52, 18]) (.int 0) = .int 305419896 ∧\n" + "    BytesTest.aU8VecU56At (.u8vec [255, 255, 255, 255, 255, 255, 255]) (.int 0) = .int 72057594037927935 ∧\n" + "    BytesTest.aU8VecU56At (.u8vec [1, 2, 3, 4, 5, 6, 7]) (.int 1) = .err \"oob\" ∧\n" + "    BytesTest.aU8VecSetU16 (.u8vec [0, 0, 9]) (.int 0) (.int (-1)) = .u8vec [255, 255, 9] ∧\n" + "    BytesTest.aU8VecSetU56 (.u8vec [0, 0, 0, 0, 0, 0, 0, 99]) (.int 0) (.int (-1)) = .u8vec [255, 255, 255, 255, 255, 255, 255, 99] ∧\n" + "    BytesTest.aU8VecSetU32 (.u8vec [0, 0, 0, 0]) (.int 0) (.str \"x\") = .err \"not-num\" ∧\n" + "    BytesTest.aU8VecCopy (.u8vec [1, 2, 3, 4, 5]) (.int 1) (.u8vec [1, 2, 3, 4, 5]) (.int 0) (.int 4) = .u8vec [1, 1, 2, 3, 4] ∧\n" + "    BytesTest.aU8VecCopy (.u8vec [1, 2, 3, 4, 5]) (.int 0) (.u8vec [1, 2, 3, 4, 5]) (.int 1) (.int 4) = .u8vec [2, 3, 4, 5, 5] ∧\n" + "    BytesTest.aU8VecCopy (.u8vec [1, 2]) (.int 2) (.u8vec [1, 2]) (.int 2) (.int 0) = .u8vec [1, 2] ∧\n" + "    BytesTest.aU8VecFill (.u8vec [1, 2, 3, 4]) (.int 1) (.int 2) (.int (-86)) = .u8vec [1, 170, 170, 4] ∧\n" + "    BytesTest.aU8VecFill (.u8vec [1, 2]) (.int 2) (.int 0) (.str \"x\") = .err \"not-num\" ∧\n" + "    BytesTest.u8_rd (.u8vec [1, 0, 0, 0, 0, 0, 0]) (.int 0) = .int 3 ∧\n" + "    BytesTest.u8_wr (.u8vec [10, 20, 30, 40, 50, 60, 70, 80]) = .u8vec [255, 255, 10, 20, 30, 40, 170, 170] := by\n" + "  model_decide\n");
}

/** Theorem names of the suite, each followed by a `#print axioms` audit line. */
// local
function xalStBytesThmNames(): readonly string[] {
  return [
    "st_fxmulhi_runtime_word",
    "st_fxmulhi_typed",
    "st_fxmulhi_values",
    "st_bytes_loads",
    "st_bytes_load_reject",
    "st_byte_index",
    "st_sub_bytes",
    "st_nonutf8_text",
    "st_nonutf8_sym",
    "st_strbuf_pack",
    "st_strbuf_words",
    "st_strbuf_caps",
    "st_bytes_ctors",
    "st_checksums_exact",
    "st_u8_vec_r1_exact"
  ];
}

/** Renders the `#print axioms` audit block for the suite's theorems. */
// local
function xalStBytesAxiomLines(names: readonly string[], acc: readonly string[]): string {
  if ((names === null)) {
    return bytesConcat(reverse(acc));
  } else {
    return xalStBytesAxiomLines(tail(names), cons(("#print axioms " + head(names) + "\n"), acc));
  }
}

/** Prepares the bytes suite: extracts the source, checks the typed `fxmulhi` lowering and writes the Lean file. */
/** @caps !fs */
export function xalStPrepBytes(leanBin: unknown, tmpDir: unknown, usePre: unknown): unknown {
  if ((leanBin === null)) {
    return [sym("skip")];
  } else {
    const pres = xalParseLisp(xalStBytesSrc());
    if ((head(pres) === null)) {
      return [sym("done"), null, tail(pres)];
    } else {
      const [ok, leanCode, dcnt, lcnt] = xalTranslateProgramOpts(tail(pres), "BytesTest", usePre);
      if ((ok === null)) {
        return [sym("done"), null, leanCode];
      } else {
        const lpath = (tmpDir + "/bytes.lean");
        const hasTyped = xalStrContainsP(leanCode, "(aFxMulHiInt __xal_var_a __xal_var_b)");
        const hasBytes = xalStrContainsP(leanCode, "(AVal.str ([97] : List UInt8))");
        const extra = ("\n-- Exact fxmulhi and byte-string model kernel checks\n" + xalStBytesFxmulhiThms() + xalStBytesLoadThms() + xalStBytesBuilderThms() + xalStBytesAxiomLines(xalStBytesThmNames(), null));
        const fullLean = (leanCode + xalStLeanModelScope("BytesTest") + extra);
        const noSorrySrc = al_bool((!(al_truthy(xalStrContainsP(fullLean, "sorry")))));
        writeFile(lpath, fullLean);
        return [sym("run"), [["bytes", lpath]], [lpath, dcnt, lcnt, hasTyped, hasBytes, noSorrySrc]];
      }
    }
  }
}

/** Reports the bytes suite: Lean exit 0, no sorry or warnings, the typed fxmulhi lowering and byte-list literals. */
/** @caps (!io !exec) */
export function xalStFinishBytes(leanBin: unknown, tmpDir: unknown, prep: unknown, resMap: unknown, usePre: unknown): unknown {
  const tag = al_at(prep, 0n);
  if (al_eq(tag, sym("skip"))) {
    return xalStSkip("bytes-fxmulhi-exact-lean4");
  } else if (al_eq(tag, sym("done"))) {
    return xalStReport("bytes-fxmulhi-exact-lean4", al_at(prep, 1n), al_at(prep, 2n));
  } else {
    const st = al_at(prep, 2n);
    const ex = xalStGetLeanRes(leanBin, tmpDir, resMap, "bytes", al_at(st, 0n), usePre);
    const rc = nth(0n, ex);
    const out = nth(1n, ex);
    const err = nth(2n, ex);
    const noSorryAx = xalStNoSorryAxP(out, err);
    const noWarn = xalStNoWarnP(out, err);
    const pass = (
      (rc === 0n)
        ? (
          al_truthy(al_at(st, 3n))
            ? (
              al_truthy(al_at(st, 4n))
                ? (al_truthy(al_at(st, 5n)) ? (al_truthy(noSorryAx) ? noWarn : null) : null)
                : null
            )
            : null
        )
        : null
    );
    return xalStReport(
      "bytes-fxmulhi-exact-lean4",
      pass,
      (
        al_truthy(pass)
          ? ("exit=0 sorry=0 warnings=0 theorems=" + al_str(xalProperListLen(xalStBytesThmNames())) + " defuns=" + al_str(al_at(st, 1n)) + " lean_lines=" + al_str(al_at(st, 2n)))
          : ("rc=" + al_str(rc) + " typed=" + (al_truthy(al_at(st, 3n)) ? "t" : "nil") + " bytes=" + (al_truthy(al_at(st, 4n)) ? "t" : "nil") + " warn_ok=" + (al_truthy(noWarn) ? "t" : "nil") + " err=" + err + " out=" + out)
      )
    );
  }
}

