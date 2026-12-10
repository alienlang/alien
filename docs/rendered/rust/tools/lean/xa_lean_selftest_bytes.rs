// [Alien pure view (rust) | 8 fns, 0 structs | 2 effectful]
fn cons<A, B, A0: Into<A>, B0: Into<B>>(a: A0, b: B0) -> (A, B) { (a.into(), b.into()) }
fn concat(a: impl AsRef<str>, b: impl AsRef<str>) -> String { format!("{}{}", a.as_ref(), b.as_ref()) }
// Alien semantics helpers used below
// al_truthy(v): false only for nil (0, "", empty vec are true); al_or(a, f): first non-nil
// al_eq(a, b): identity (numbers by value); al_equal: structural; al_at(v, i): string -> byte, i < 0 counts from the end
// al_vec_ref(v, i): negative i counts from the end, out of range is an error
// al_map_get_or(m, k, d): lookup preserving nil; al_map_fold(fn, init, m): unordered entry fold; al_vec_get_or(v, i, d): safe indexed get; al_list_head_or(xs, d): head or default
pub trait AlienTruthy { fn is_alien_truthy(&self) -> bool; } // nil is the only false value
impl AlienTruthy for bool { fn is_alien_truthy(&self) -> bool { *self } }
impl<T> AlienTruthy for Option<T> { fn is_alien_truthy(&self) -> bool { self.is_some() } } // nil is spelled None
impl<T> AlienTruthy for Vec<T> { fn is_alien_truthy(&self) -> bool { true } } // an empty vec is true in Alien
impl<T> AlienTruthy for [T] { fn is_alien_truthy(&self) -> bool { true } }
impl<T: AlienTruthy + ?Sized> AlienTruthy for &T { fn is_alien_truthy(&self) -> bool { (**self).is_alien_truthy() } }
macro_rules! alien_truthy_always { ($($t:ty),+) => { $(impl AlienTruthy for $t { fn is_alien_truthy(&self) -> bool { true } })+ }; }
alien_truthy_always!(i8, i16, i32, i64, i128, isize, u8, u16, u32, u64, u128, usize, f32, f64, char, str, String);
fn al_truthy<T: AlienTruthy + ?Sized>(x: &T) -> bool { x.is_alien_truthy() }

/// Alien source of the bytes suite: one function per primitive family, typed where a `_typed` companion is expected.
// local
fn xal_st_bytes_src() -> String {
    concat("(def mulhi ((a i64) (b i64)) -> i64 (fxmulhi a b))\n", "(def mulhi-any (a b) (fxmulhi a b))\n", "(def le32 ((s str) (o i64)) -> i64 (bytes-u32-at s o))\n", "(def loads (s) (list (bytes-u16-at s 0) (bytes-u56-at s 1) (bytes-u64-at s 0) (bytes-u16be-at s 0) (bytes-u32be-at s 4)))\n", "(def byte-at (s i) (byte s i))\n", "(def slice (s i j) (sub s i j))\n", "(def rejoin (s) (cat (sub s 0 2) (sub s 2 (len s))))\n", "(def pack ((x i64) (y i64)) -> str\n", "  (let* (((b !strbuf) (strbuf-new 16))\n", "         ((b !strbuf) (strbuf-push-byte! b x))\n", "         ((b !strbuf) (strbuf-push-u16! b y))\n", "         ((b !strbuf) (strbuf-push-u32! b y))\n", "         ((b !strbuf) (strbuf-push-u56! b y))\n", "         ((b !strbuf) (strbuf-push-u64! b y)))\n", "    (strbuf-to-str b)))\n", "(def push-any (b x) (strbuf-push-u64! b x))\n", "(def clamp ((k str)) -> str (cat (bytes-byte (fxand (byte k 0) 248)) (sub k 1 3) (bytes-byte (fxor (fxand (byte k 3) 127) 64))))\n", "(def raw () (cat (bytes-byte 255) (bytes-u32 -1)))\n", "(def same-a () (equal (bytes-byte 97) \"a\"))\n", "(def sym-of (s) (sym s))\n", "(def crc-str ((seed i64) (s str) (off i64) (n i64)) -> i64 (crc32-ieee-str seed s off n))\n", "(def crc-u8 ((seed i64) (v u8-vec) (off i64) (n i64)) -> i64 (crc32-ieee-u8-vec seed v off n))\n", "(def adl-str ((st i64) (s str) (off i64) (n i64)) -> i64 (adler32-update st s off n))\n", "(def adl-u8 ((st i64) (v u8-vec) (off i64) (n i64)) -> i64 (adler32-update st v off n))\n", "(def adl-cmb ((a1 i64) (a2 i64) (n2 i64)) -> i64 (adler32-combine a1 a2 n2))\n", "(def u8-rd ((v u8-vec) (o i64)) -> i64 (+ (u8-vec-u16-at v o) (+ (u8-vec-u32-at v o) (u8-vec-u56-at v o))))\n", "(def u8-wr ((v u8-vec)) -> u8-vec (u8-vec-fill (u8-vec-copy (u8-vec-set-u56 (u8-vec-set-u32 (u8-vec-set-u16 v 0 -1) 2 305419896) 1 -1) 2 v 0 4) 6 2 -86))\n")
}

/// Runtime word model of `rt_b_fxmulhi` and its proof of exact agreement with the prelude's `aFxMulHiInt`.
// local
fn xal_st_bytes_fxmulhi_thms() -> String {
    concat("def wrap64 (x : Int) : Int := (x + 2^63) % 2^64 - 2^63\n", "-- rt_b_fxmulhi on tagged words 8a and 8b: (fix-word (and (shl (mulh wa wb) 1) -8)), read back by sar 3.\n", "def rtFxMulHi (a b : Int) : Int :=\n", "  let h := (8 * a) * (8 * b) / 2^64\n", "  let w := wrap64 (2 * h)\n", "  (w - w % 8) / 8\n", "theorem fix_prod_bounds (a b : Int) (ha1 : -(2^60 : Int) ≤ a) (ha2 : a < 2^60) (hb1 : -(2^60 : Int) ≤ b)\n", "    (hb2 : b < 2^60) : -(2^120 : Int) ≤ a * b ∧ a * b ≤ 2^120 := by\n", "  have e1 := Int.mul_nonneg (show (0:Int) ≤ a + 2^60 by omega) (show (0:Int) ≤ b + 2^60 by omega)\n", "  have e2 := Int.mul_nonneg (show (0:Int) ≤ 2^60 - a by omega) (show (0:Int) ≤ 2^60 - b by omega)\n", "  have e3 := Int.mul_nonneg (show (0:Int) ≤ a + 2^60 by omega) (show (0:Int) ≤ 2^60 - b by omega)\n", "  have e4 := Int.mul_nonneg (show (0:Int) ≤ 2^60 - a by omega) (show (0:Int) ≤ b + 2^60 by omega)\n", "  simp only [Int.add_mul, Int.mul_add, Int.sub_mul, Int.mul_sub] at e1 e2 e3 e4\n", "  omega\n", "theorem fx_wrap_eq (n : Int) : BytesTest.aFxWrap n = if n % 2305843009213693952 >= 1152921504606846976 then n % 2305843009213693952 - 2305843009213693952 else n % 2305843009213693952 := rfl\n", "theorem st_fxmulhi_runtime_word (a b : Int) (ha : BytesTest.aIsFix a = true) (hb : BytesTest.aIsFix b = true) :\n", "    BytesTest.aFxMulHiInt a b = rtFxMulHi a b := by\n", "  simp only [BytesTest.aIsFix, BytesTest.aFxHalf, decide_eq_true_eq] at ha hb\n", "  have hwa : BytesTest.aFxWrap a = a := by rw [fx_wrap_eq]; split <;> omega\n", "  have hwb : BytesTest.aFxWrap b = b := by rw [fx_wrap_eq]; split <;> omega\n", "  have hp := fix_prod_bounds a b (by omega) (by omega) (by omega) (by omega)\n", "  have h64 : (8 * a) * (8 * b) = 64 * (a * b) := by\n", "    rw [Int.mul_assoc, Int.mul_left_comm a 8 b, ← Int.mul_assoc]; rfl\n", "  simp only [BytesTest.aFxMulHiInt, hwa, hwb, rtFxMulHi, wrap64, h64, BytesTest.aFxHalf,\n", "    Int.fdiv_eq_ediv_of_nonneg _ (by decide : (0:Int) ≤ 1152921504606846976)]\n", "  generalize a * b = p at hp ⊢\n", "  rw [fx_wrap_eq]\n", "  split <;> omega\n", "theorem st_fxmulhi_typed (a b : Int) : BytesTest.mulhi_typed a b = BytesTest.aFxMulHiInt a b := rfl\n", "theorem st_fxmulhi_values :\n", "    BytesTest.mulhi (.int 3) (.int 5) = .int 0 ∧\n", "    BytesTest.mulhi (.int 576460752303423488) (.int 4) = .int 2 ∧\n", "    BytesTest.mulhi (.int (-1)) (.int 1) = .int (-1) ∧\n", "    BytesTest.mulhi (.int 0) (.int (-1152921504606846976)) = .int 0 ∧\n", "    BytesTest.mulhi (.int 2251799813685375) (.int 85568392920044250) = .int 167125767421970 ∧\n", "    BytesTest.mulhi (.int (-1152921504606846976)) (.int (-1152921504606846976)) = .int (-1152921504606846976) ∧\n", "    BytesTest.mulhi_any (.int 1152921504606846976) (.int 1) = .err \"not-fixnum\" ∧\n", "    BytesTest.mulhi_any (.int 1) (.int (-1152921504606846977)) = .err \"not-fixnum\" ∧\n", "    BytesTest.mulhi_any (.str \"a\") (.int 1) = .err \"not-fixnum\" := by model_decide\n")
}

/// Kernel checks of the word loads, `byte` / `sub` index normalization and invalid UTF-8 byte strings.
// local
fn xal_st_bytes_load_thms() -> String {
    concat("theorem st_bytes_loads :\n", "    BytesTest.loads (.str [1, 2, 3, 4, 5, 6, 7, 8]) = BytesTest.aList [.int 513, .int 2259522249032450,\n", "      .int 578437695752307201, .int 258, .int 84281096] ∧\n", "    BytesTest.le32 (.str \"abcd\") (.int 0) = .int 1684234849 ∧\n", "    BytesTest.aBytesU64At (.str [255, 255, 255, 255, 255, 255, 255, 255]) (.int 0) = .int 18446744073709551615 := by\n", "  model_decide\n", "theorem st_bytes_load_reject :\n", "    BytesTest.le32 (.str \"abc\") (.int 0) = .err \"i64-range\" ∧ BytesTest.aBytesU32At (.str \"abc\") (.int 0) = .err \"oob\" ∧\n", "    BytesTest.aBytesU32At (.str \"abcd\") (.int (-1)) = .err \"oob\" ∧\n", "    BytesTest.aBytesU32At (.str \"abcde\") (.int 2) = .err \"oob\" ∧\n", "    BytesTest.aBytesU32At (.str \"abcd\") (.int 1152921504606846976) = .err \"not-fixnum\" ∧\n", "    BytesTest.aBytesU16At (.int 7) (.int 0) = .err \"not-str\" := by model_decide\n", "theorem st_byte_index :\n", "    BytesTest.byte_at (.str \"abc\") (.int (-1)) = .int 99 ∧ BytesTest.byte_at (.str \"abc\") (.int (-3)) = .int 97 ∧\n", "    BytesTest.byte_at (.str \"abc\") (.int (-4)) = .err \"oob\" ∧ BytesTest.byte_at (.str \"abc\") (.int 3) = .err \"oob\" ∧\n", "    BytesTest.byte_at (.str \"abc\") (.int 1152921504606846976) = .err \"not-fixnum\" ∧\n", "    BytesTest.byte_at (.str [200, 255]) (.int 1) = .int 255 := by model_decide\n", "theorem st_sub_bytes :\n", "    BytesTest.slice (.str \"hello\") (.int (-3)) (.int 100) = .str \"llo\" ∧\n", "    BytesTest.slice (.str \"hello\") (.int 4) (.int 1) = .str \"\" ∧\n", "    BytesTest.slice (.str [104, 195, 169]) (.int 0) (.int 2) = .str [104, 195] ∧\n", "    BytesTest.rejoin (.str [104, 195, 169]) = .str [104, 195, 169] ∧\n", "    BytesTest.slice (.str \"hello\") (.int 0) (.int 1152921504606846976) = .err \"not-fixnum\" := by model_decide\n", "theorem st_nonutf8_text :\n", "    BytesTest.aStr (.str [255]) = .str [255] ∧ BytesTest.aHasUnprintable (.pair (.str [255]) .nil) = true ∧\n", "    BytesTest.aDecodeUtf8 [255] = none ∧ BytesTest.aLen (.str [255, 0]) = .int 2 := by model_decide\n", "theorem st_nonutf8_sym : BytesTest.sym_of (.str [255]) = BytesTest.aUnmodelled \"non-utf8-sym\" (.str [255]) := by\n", "  have h : BytesTest.aDecodeUtf8 [255] = none := by decide +kernel\n", "  simp [BytesTest.sym_of, BytesTest.aBytesToSym, h]\n")
}

/// Kernel checks of the builder model: wrapping `push-byte!`, low-byte truncation of negative and BigInt words, the
/// capacity cap and the argument checks that precede any builder access.
// local
fn xal_st_bytes_builder_thms() -> String {
    concat("theorem st_strbuf_pack :\n", "    BytesTest.pack (.int 321) (.int (-2)) = .str [65, 254, 255, 254, 255, 255, 255, 254, 255, 255, 255, 255, 255, 255,\n", "      254, 255, 255, 255, 255, 255, 255, 255] := by model_decide\n", "theorem st_strbuf_words :\n", "    BytesTest.push_any (.strbuf []) (.int 18446744073709551621) = .strbuf [5, 0, 0, 0, 0, 0, 0, 0] ∧\n", "    BytesTest.push_any (.strbuf [1]) (.int (-18446744073709551617)) = .strbuf [1, 255, 255, 255, 255, 255, 255, 255, 255] ∧\n", "    BytesTest.push_any (.strbuf []) (.str \"a\") = .err \"not-num\" ∧\n", "    BytesTest.push_any (.str \"x\") (.int 1) = .err \"not-strbuf\" ∧\n", "    BytesTest.aStrbufPushByte (.strbuf []) (.int 1152921504606846976) = .err \"not-num\" ∧\n", "    BytesTest.aStrbufPushByte (.strbuf []) (.int (-1)) = .strbuf [255] := by model_decide\n", "theorem st_strbuf_caps :\n", "    BytesTest.aStrbufNew (.int 268435457) = .err \"oob\" ∧ BytesTest.aStrbufNew (.int (-1)) = .err \"oob\" ∧\n", "    BytesTest.aStrbufNew (.int 268435456) = .strbuf [] ∧ BytesTest.aStrbufLen (.strbuf [1, 2]) = .int 2 ∧\n", "    BytesTest.aStrbufToStr (.str \"a\") = .err \"not-strbuf\" := by model_decide\n", "theorem st_bytes_ctors :\n", "    BytesTest.clamp (.str [255, 1, 2, 255]) = .str [248, 1, 2, 127] ∧ BytesTest.raw = .str [255, 255, 255, 255, 255] ∧\n", "    BytesTest.same_a = BytesTest.aTrue := by model_decide\n", "theorem st_checksums_exact :\n", "    BytesTest.crc_str (.int 0) (.str \"123456789\") (.int 0) (.int 9) = .int 3421780262 ∧\n", "    BytesTest.crc_u8 (.int 0) (.u8vec [49, 50, 51, 52, 53, 54, 55, 56, 57]) (.int 0) (.int 9) = .int 3421780262 ∧\n", "    BytesTest.crc_str (.int 305419896) (.str \"\") (.int 0) (.int 0) = .int 305419896 ∧\n", "    BytesTest.adl_str (.int 1) (.str \"Wikipedia\") (.int 0) (.int 9) = .int 300286872 ∧\n", "    BytesTest.adl_u8 (.int 1) (.u8vec [87, 105, 107, 105, 112, 101, 100, 105, 97]) (.int 0) (.int 9) = .int 300286872 ∧\n", "    BytesTest.adl_cmb (.int 64618901) (.int 103285252) (.int 5) = .int 300286872 ∧\n", "    BytesTest.aCrc32IeeeU8Vec (.str \"0\") (.i64vec [0, 0, 0, 0]) (.int 0) (.int 0) = .err \"type\" ∧\n", "    BytesTest.aAdler32Update (.int 65521) (.str \"\") (.int 0) (.int 0) = .err \"adler32-state\" ∧\n", "    BytesTest.aAdler32Combine (.int 1) (.int 1) (.int (-1)) = .err \"adler32-len\" := by\n", "  simp [BytesTest.crc_str, BytesTest.crc_u8, BytesTest.adl_str, BytesTest.adl_u8, BytesTest.adl_cmb]\n", "  decide +kernel\n", "theorem st_u8_vec_r1_exact :\n", "    BytesTest.aU8VecU16At (.u8vec [52, 18, 0]) (.int 0) = .int 4660 ∧\n", "    BytesTest.aU8VecU32At (.u8vec [120, 86, 52, 18]) (.int 0) = .int 305419896 ∧\n", "    BytesTest.aU8VecU56At (.u8vec [255, 255, 255, 255, 255, 255, 255]) (.int 0) = .int 72057594037927935 ∧\n", "    BytesTest.aU8VecU56At (.u8vec [1, 2, 3, 4, 5, 6, 7]) (.int 1) = .err \"oob\" ∧\n", "    BytesTest.aU8VecSetU16 (.u8vec [0, 0, 9]) (.int 0) (.int (-1)) = .u8vec [255, 255, 9] ∧\n", "    BytesTest.aU8VecSetU56 (.u8vec [0, 0, 0, 0, 0, 0, 0, 99]) (.int 0) (.int (-1)) = .u8vec [255, 255, 255, 255, 255, 255, 255, 99] ∧\n", "    BytesTest.aU8VecSetU32 (.u8vec [0, 0, 0, 0]) (.int 0) (.str \"x\") = .err \"not-num\" ∧\n", "    BytesTest.aU8VecCopy (.u8vec [1, 2, 3, 4, 5]) (.int 1) (.u8vec [1, 2, 3, 4, 5]) (.int 0) (.int 4) = .u8vec [1, 1, 2, 3, 4] ∧\n", "    BytesTest.aU8VecCopy (.u8vec [1, 2, 3, 4, 5]) (.int 0) (.u8vec [1, 2, 3, 4, 5]) (.int 1) (.int 4) = .u8vec [2, 3, 4, 5, 5] ∧\n", "    BytesTest.aU8VecCopy (.u8vec [1, 2]) (.int 2) (.u8vec [1, 2]) (.int 2) (.int 0) = .u8vec [1, 2] ∧\n", "    BytesTest.aU8VecFill (.u8vec [1, 2, 3, 4]) (.int 1) (.int 2) (.int (-86)) = .u8vec [1, 170, 170, 4] ∧\n", "    BytesTest.aU8VecFill (.u8vec [1, 2]) (.int 2) (.int 0) (.str \"x\") = .err \"not-num\" ∧\n", "    BytesTest.u8_rd (.u8vec [1, 0, 0, 0, 0, 0, 0]) (.int 0) = .int 3 ∧\n", "    BytesTest.u8_wr (.u8vec [10, 20, 30, 40, 50, 60, 70, 80]) = .u8vec [255, 255, 10, 20, 30, 40, 170, 170] := by\n", "  model_decide\n")
}

/// Theorem names of the suite, each followed by a `#print axioms` audit line.
// local
fn xal_st_bytes_thm_names() -> Vec<String> {
    vec![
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
    ]
}

/// Renders the `#print axioms` audit block for the suite's theorems.
// local
fn xal_st_bytes_axiom_lines(names: Vec<String>, acc: Vec<String>) -> String {
    if names.is_none() {
        bytes_concat(reverse(acc))
    } else {
        xal_st_bytes_axiom_lines(tail(names), cons(concat("#print axioms ", head(names), "\n"), acc))
    }
}

/// Prepares the bytes suite: extracts the source, checks the typed `fxmulhi` lowering and writes the Lean file.
// !caps: !fs
pub fn xal_st_prep_bytes(lean_bin: Val, tmp_dir: Val, use_pre: Val) -> Val {
    if lean_bin.is_none() {
        vec![sym("skip")]
    } else {
        let pres = xal_parse_lisp(xal_st_bytes_src());
        if head(pres).is_none() {
            vec![sym("done"), None, tail(pres)]
        } else {
            let (ok, lean_code, dcnt, lcnt) = xal_translate_program_opts(tail(pres), "BytesTest", use_pre);
            if ok.is_none() {
                vec![sym("done"), None, lean_code]
            } else {
                let lpath = concat(tmp_dir, "/bytes.lean");
                let has_typed = xal_str_contains_p(lean_code, "(aFxMulHiInt __xal_var_a __xal_var_b)");
                let has_bytes = xal_str_contains_p(lean_code, "(AVal.str ([97] : List UInt8))");
                let extra = concat("\n-- Exact fxmulhi and byte-string model kernel checks\n", xal_st_bytes_fxmulhi_thms(), xal_st_bytes_load_thms(), xal_st_bytes_builder_thms(), xal_st_bytes_axiom_lines(xal_st_bytes_thm_names(), None));
                let full_lean = concat(lean_code, xal_st_lean_model_scope("BytesTest"), extra);
                let no_sorry_src = (!(al_truthy(&(xal_str_contains_p(full_lean, "sorry")))));
                write_file(lpath, full_lean);
                vec![
                    sym("run"),
                    vec![vec!["bytes", lpath]],
                    vec![lpath, dcnt, lcnt, has_typed, has_bytes, no_sorry_src]
                ]
            }
        }
    }
}

/// Reports the bytes suite: Lean exit 0, no sorry or warnings, the typed fxmulhi lowering and byte-list literals.
// !caps: (!io !exec)
pub fn xal_st_finish_bytes(lean_bin: Val, tmp_dir: Val, prep: Val, res_map: Val, use_pre: Val) -> Val {
    let tag = al_at(prep, 0);
    if al_eq(tag, sym("skip")) {
        xal_st_skip("bytes-fxmulhi-exact-lean4")
    } else if al_eq(tag, sym("done")) {
        xal_st_report("bytes-fxmulhi-exact-lean4", al_at(prep, 1), al_at(prep, 2))
    } else {
        let st = al_at(prep, 2);
        let ex = xal_st_get_lean_res(lean_bin, tmp_dir, res_map, "bytes", al_at(st, 0), use_pre);
        let rc = nth(0, ex);
        let out = nth(1, ex);
        let err = nth(2, ex);
        let no_sorry_ax = xal_st_no_sorry_ax_p(out, err);
        let no_warn = xal_st_no_warn_p(out, err);
        let pass = if (rc == 0) {
            if al_truthy(&(al_at(st, 3))) {
                if al_truthy(&(al_at(st, 4))) {
                    if al_truthy(&(al_at(st, 5))) {
                        (if al_truthy(&(no_sorry_ax)) { no_warn } else { None })
                    } else {
                        None
                    }
                } else {
                    None
                }
            } else {
                None
            }
        } else {
            None
        };
        xal_st_report(
            "bytes-fxmulhi-exact-lean4",
            pass,
            if al_truthy(&(pass)) {
                concat("exit=0 sorry=0 warnings=0 theorems=", xal_proper_list_len(xal_st_bytes_thm_names()).to_string(), " defuns=", (al_at(st, 1)).to_string(), " lean_lines=", (al_at(st, 2)).to_string())
            } else {
                concat("rc=", rc.to_string(), " typed=", (if al_truthy(&(al_at(st, 3))) { "t" } else { "nil" }), " bytes=", (if al_truthy(&(al_at(st, 4))) { "t" } else { "nil" }), " warn_ok=", (if al_truthy(&(no_warn)) { "t" } else { "nil" }), " err=", err, " out=", out)
            }
        )
    }
}

