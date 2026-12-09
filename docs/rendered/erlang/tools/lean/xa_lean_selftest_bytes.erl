% [Alien pure view (erlang) | 8 fns, 0 structs | 2 effectful]
-module(alien_mod).
-export([xal_st_prep_bytes/3, xal_st_finish_bytes/5]).

%% Alien source of the bytes suite: one function per primitive family, typed where a `_typed` companion is expected.
% local
% -spec xal_st_bytes_src() -> string().
xal_st_bytes_src() ->
    ("(def mulhi ((a i64) (b i64)) -> i64 (fxmulhi a b))\n" ++ "(def mulhi-any (a b) (fxmulhi a b))\n" ++ "(def le32 ((s str) (o i64)) -> i64 (bytes-u32-at s o))\n" ++ "(def loads (s) (list (bytes-u16-at s 0) (bytes-u56-at s 1) (bytes-u64-at s 0) (bytes-u16be-at s 0) (bytes-u32be-at s 4)))\n" ++ "(def byte-at (s i) (byte s i))\n" ++ "(def slice (s i j) (sub s i j))\n" ++ "(def rejoin (s) (cat (sub s 0 2) (sub s 2 (len s))))\n" ++ "(def pack ((x i64) (y i64)) -> str\n" ++ "  (let* (((b !strbuf) (strbuf-new 16))\n" ++ "         ((b !strbuf) (strbuf-push-byte! b x))\n" ++ "         ((b !strbuf) (strbuf-push-u16! b y))\n" ++ "         ((b !strbuf) (strbuf-push-u32! b y))\n" ++ "         ((b !strbuf) (strbuf-push-u56! b y))\n" ++ "         ((b !strbuf) (strbuf-push-u64! b y)))\n" ++ "    (strbuf-to-str b)))\n" ++ "(def push-any (b x) (strbuf-push-u64! b x))\n" ++ "(def clamp ((k str)) -> str (cat (bytes-byte (fxand (byte k 0) 248)) (sub k 1 3) (bytes-byte (fxor (fxand (byte k 3) 127) 64))))\n" ++ "(def raw () (cat (bytes-byte 255) (bytes-u32 -1)))\n" ++ "(def same-a () (equal (bytes-byte 97) \"a\"))\n" ++ "(def sym-of (s) (sym s))\n" ++ "(def crc-str ((seed i64) (s str) (off i64) (n i64)) -> i64 (crc32-ieee-str seed s off n))\n" ++ "(def crc-u8 ((seed i64) (v u8-vec) (off i64) (n i64)) -> i64 (crc32-ieee-u8-vec seed v off n))\n" ++ "(def adl-str ((st i64) (s str) (off i64) (n i64)) -> i64 (adler32-update st s off n))\n" ++ "(def adl-u8 ((st i64) (v u8-vec) (off i64) (n i64)) -> i64 (adler32-update st v off n))\n" ++ "(def adl-cmb ((a1 i64) (a2 i64) (n2 i64)) -> i64 (adler32-combine a1 a2 n2))\n" ++ "(def u8-rd ((v u8-vec) (o i64)) -> i64 (+ (u8-vec-u16-at v o) (+ (u8-vec-u32-at v o) (u8-vec-u56-at v o))))\n" ++ "(def u8-wr ((v u8-vec)) -> u8-vec (u8-vec-fill (u8-vec-copy (u8-vec-set-u56 (u8-vec-set-u32 (u8-vec-set-u16 v 0 -1) 2 305419896) 1 -1) 2 v 0 4) 6 2 -86))\n").

%% Runtime word model of `rt_b_fxmulhi` and its proof of exact agreement with the prelude's `aFxMulHiInt`.
% local
% -spec xal_st_bytes_fxmulhi_thms() -> string().
xal_st_bytes_fxmulhi_thms() ->
    ("def wrap64 (x : Int) : Int := (x + 2^63) % 2^64 - 2^63\n" ++ "-- rt_b_fxmulhi on tagged words 8a and 8b: (fix-word (and (shl (mulh wa wb) 1) -8)), read back by sar 3.\n" ++ "def rtFxMulHi (a b : Int) : Int :=\n" ++ "  let h := (8 * a) * (8 * b) / 2^64\n" ++ "  let w := wrap64 (2 * h)\n" ++ "  (w - w % 8) / 8\n" ++ "theorem fix_prod_bounds (a b : Int) (ha1 : -(2^60 : Int) ≤ a) (ha2 : a < 2^60) (hb1 : -(2^60 : Int) ≤ b)\n" ++ "    (hb2 : b < 2^60) : -(2^120 : Int) ≤ a * b ∧ a * b ≤ 2^120 := by\n" ++ "  have e1 := Int.mul_nonneg (show (0:Int) ≤ a + 2^60 by omega) (show (0:Int) ≤ b + 2^60 by omega)\n" ++ "  have e2 := Int.mul_nonneg (show (0:Int) ≤ 2^60 - a by omega) (show (0:Int) ≤ 2^60 - b by omega)\n" ++ "  have e3 := Int.mul_nonneg (show (0:Int) ≤ a + 2^60 by omega) (show (0:Int) ≤ 2^60 - b by omega)\n" ++ "  have e4 := Int.mul_nonneg (show (0:Int) ≤ 2^60 - a by omega) (show (0:Int) ≤ b + 2^60 by omega)\n" ++ "  simp only [Int.add_mul, Int.mul_add, Int.sub_mul, Int.mul_sub] at e1 e2 e3 e4\n" ++ "  omega\n" ++ "theorem fx_wrap_eq (n : Int) : BytesTest.aFxWrap n = if n % 2305843009213693952 >= 1152921504606846976 then n % 2305843009213693952 - 2305843009213693952 else n % 2305843009213693952 := rfl\n" ++ "theorem st_fxmulhi_runtime_word (a b : Int) (ha : BytesTest.aIsFix a = true) (hb : BytesTest.aIsFix b = true) :\n" ++ "    BytesTest.aFxMulHiInt a b = rtFxMulHi a b := by\n" ++ "  simp only [BytesTest.aIsFix, BytesTest.aFxHalf, decide_eq_true_eq] at ha hb\n" ++ "  have hwa : BytesTest.aFxWrap a = a := by rw [fx_wrap_eq]; split <;> omega\n" ++ "  have hwb : BytesTest.aFxWrap b = b := by rw [fx_wrap_eq]; split <;> omega\n" ++ "  have hp := fix_prod_bounds a b (by omega) (by omega) (by omega) (by omega)\n" ++ "  have h64 : (8 * a) * (8 * b) = 64 * (a * b) := by\n" ++ "    rw [Int.mul_assoc, Int.mul_left_comm a 8 b, ← Int.mul_assoc]; rfl\n" ++ "  simp only [BytesTest.aFxMulHiInt, hwa, hwb, rtFxMulHi, wrap64, h64, BytesTest.aFxHalf,\n" ++ "    Int.fdiv_eq_ediv_of_nonneg _ (by decide : (0:Int) ≤ 1152921504606846976)]\n" ++ "  generalize a * b = p at hp ⊢\n" ++ "  rw [fx_wrap_eq]\n" ++ "  split <;> omega\n" ++ "theorem st_fxmulhi_typed (a b : Int) : BytesTest.mulhi_typed a b = BytesTest.aFxMulHiInt a b := rfl\n" ++ "theorem st_fxmulhi_values :\n" ++ "    BytesTest.mulhi (.int 3) (.int 5) = .int 0 ∧\n" ++ "    BytesTest.mulhi (.int 576460752303423488) (.int 4) = .int 2 ∧\n" ++ "    BytesTest.mulhi (.int (-1)) (.int 1) = .int (-1) ∧\n" ++ "    BytesTest.mulhi (.int 0) (.int (-1152921504606846976)) = .int 0 ∧\n" ++ "    BytesTest.mulhi (.int 2251799813685375) (.int 85568392920044250) = .int 167125767421970 ∧\n" ++ "    BytesTest.mulhi (.int (-1152921504606846976)) (.int (-1152921504606846976)) = .int (-1152921504606846976) ∧\n" ++ "    BytesTest.mulhi_any (.int 1152921504606846976) (.int 1) = .err \"not-fixnum\" ∧\n" ++ "    BytesTest.mulhi_any (.int 1) (.int (-1152921504606846977)) = .err \"not-fixnum\" ∧\n" ++ "    BytesTest.mulhi_any (.str \"a\") (.int 1) = .err \"not-fixnum\" := by model_decide\n").

%% Kernel checks of the word loads, `byte` / `sub` index normalization and invalid UTF-8 byte strings.
% local
% -spec xal_st_bytes_load_thms() -> string().
xal_st_bytes_load_thms() ->
    ("theorem st_bytes_loads :\n" ++ "    BytesTest.loads (.str [1, 2, 3, 4, 5, 6, 7, 8]) = BytesTest.aList [.int 513, .int 2259522249032450,\n" ++ "      .int 578437695752307201, .int 258, .int 84281096] ∧\n" ++ "    BytesTest.le32 (.str \"abcd\") (.int 0) = .int 1684234849 ∧\n" ++ "    BytesTest.aBytesU64At (.str [255, 255, 255, 255, 255, 255, 255, 255]) (.int 0) = .int 18446744073709551615 := by\n" ++ "  model_decide\n" ++ "theorem st_bytes_load_reject :\n" ++ "    BytesTest.le32 (.str \"abc\") (.int 0) = .err \"i64-range\" ∧ BytesTest.aBytesU32At (.str \"abc\") (.int 0) = .err \"oob\" ∧\n" ++ "    BytesTest.aBytesU32At (.str \"abcd\") (.int (-1)) = .err \"oob\" ∧\n" ++ "    BytesTest.aBytesU32At (.str \"abcde\") (.int 2) = .err \"oob\" ∧\n" ++ "    BytesTest.aBytesU32At (.str \"abcd\") (.int 1152921504606846976) = .err \"not-fixnum\" ∧\n" ++ "    BytesTest.aBytesU16At (.int 7) (.int 0) = .err \"not-str\" := by model_decide\n" ++ "theorem st_byte_index :\n" ++ "    BytesTest.byte_at (.str \"abc\") (.int (-1)) = .int 99 ∧ BytesTest.byte_at (.str \"abc\") (.int (-3)) = .int 97 ∧\n" ++ "    BytesTest.byte_at (.str \"abc\") (.int (-4)) = .err \"oob\" ∧ BytesTest.byte_at (.str \"abc\") (.int 3) = .err \"oob\" ∧\n" ++ "    BytesTest.byte_at (.str \"abc\") (.int 1152921504606846976) = .err \"not-fixnum\" ∧\n" ++ "    BytesTest.byte_at (.str [200, 255]) (.int 1) = .int 255 := by model_decide\n" ++ "theorem st_sub_bytes :\n" ++ "    BytesTest.slice (.str \"hello\") (.int (-3)) (.int 100) = .str \"llo\" ∧\n" ++ "    BytesTest.slice (.str \"hello\") (.int 4) (.int 1) = .str \"\" ∧\n" ++ "    BytesTest.slice (.str [104, 195, 169]) (.int 0) (.int 2) = .str [104, 195] ∧\n" ++ "    BytesTest.rejoin (.str [104, 195, 169]) = .str [104, 195, 169] ∧\n" ++ "    BytesTest.slice (.str \"hello\") (.int 0) (.int 1152921504606846976) = .err \"not-fixnum\" := by model_decide\n" ++ "theorem st_nonutf8_text :\n" ++ "    BytesTest.aStr (.str [255]) = .str [255] ∧ BytesTest.aHasUnprintable (.pair (.str [255]) .nil) = true ∧\n" ++ "    BytesTest.aDecodeUtf8 [255] = none ∧ BytesTest.aLen (.str [255, 0]) = .int 2 := by model_decide\n" ++ "theorem st_nonutf8_sym : BytesTest.sym_of (.str [255]) = BytesTest.aUnmodelled \"non-utf8-sym\" (.str [255]) := by\n" ++ "  have h : BytesTest.aDecodeUtf8 [255] = none := by decide +kernel\n" ++ "  simp [BytesTest.sym_of, BytesTest.aBytesToSym, h]\n").

%% Kernel checks of the builder model: wrapping `push-byte!`, low-byte truncation of negative and BigInt words, the
%% capacity cap and the argument checks that precede any builder access.
% local
% -spec xal_st_bytes_builder_thms() -> string().
xal_st_bytes_builder_thms() ->
    ("theorem st_strbuf_pack :\n" ++ "    BytesTest.pack (.int 321) (.int (-2)) = .str [65, 254, 255, 254, 255, 255, 255, 254, 255, 255, 255, 255, 255, 255,\n" ++ "      254, 255, 255, 255, 255, 255, 255, 255] := by model_decide\n" ++ "theorem st_strbuf_words :\n" ++ "    BytesTest.push_any (.strbuf []) (.int 18446744073709551621) = .strbuf [5, 0, 0, 0, 0, 0, 0, 0] ∧\n" ++ "    BytesTest.push_any (.strbuf [1]) (.int (-18446744073709551617)) = .strbuf [1, 255, 255, 255, 255, 255, 255, 255, 255] ∧\n" ++ "    BytesTest.push_any (.strbuf []) (.str \"a\") = .err \"not-num\" ∧\n" ++ "    BytesTest.push_any (.str \"x\") (.int 1) = .err \"not-strbuf\" ∧\n" ++ "    BytesTest.aStrbufPushByte (.strbuf []) (.int 1152921504606846976) = .err \"not-num\" ∧\n" ++ "    BytesTest.aStrbufPushByte (.strbuf []) (.int (-1)) = .strbuf [255] := by model_decide\n" ++ "theorem st_strbuf_caps :\n" ++ "    BytesTest.aStrbufNew (.int 268435457) = .err \"oob\" ∧ BytesTest.aStrbufNew (.int (-1)) = .err \"oob\" ∧\n" ++ "    BytesTest.aStrbufNew (.int 268435456) = .strbuf [] ∧ BytesTest.aStrbufLen (.strbuf [1, 2]) = .int 2 ∧\n" ++ "    BytesTest.aStrbufToStr (.str \"a\") = .err \"not-strbuf\" := by model_decide\n" ++ "theorem st_bytes_ctors :\n" ++ "    BytesTest.clamp (.str [255, 1, 2, 255]) = .str [248, 1, 2, 127] ∧ BytesTest.raw = .str [255, 255, 255, 255, 255] ∧\n" ++ "    BytesTest.same_a = BytesTest.aTrue := by model_decide\n" ++ "theorem st_checksums_exact :\n" ++ "    BytesTest.crc_str (.int 0) (.str \"123456789\") (.int 0) (.int 9) = .int 3421780262 ∧\n" ++ "    BytesTest.crc_u8 (.int 0) (.u8vec [49, 50, 51, 52, 53, 54, 55, 56, 57]) (.int 0) (.int 9) = .int 3421780262 ∧\n" ++ "    BytesTest.crc_str (.int 305419896) (.str \"\") (.int 0) (.int 0) = .int 305419896 ∧\n" ++ "    BytesTest.adl_str (.int 1) (.str \"Wikipedia\") (.int 0) (.int 9) = .int 300286872 ∧\n" ++ "    BytesTest.adl_u8 (.int 1) (.u8vec [87, 105, 107, 105, 112, 101, 100, 105, 97]) (.int 0) (.int 9) = .int 300286872 ∧\n" ++ "    BytesTest.adl_cmb (.int 64618901) (.int 103285252) (.int 5) = .int 300286872 ∧\n" ++ "    BytesTest.aCrc32IeeeU8Vec (.str \"0\") (.i64vec [0, 0, 0, 0]) (.int 0) (.int 0) = .err \"type\" ∧\n" ++ "    BytesTest.aAdler32Update (.int 65521) (.str \"\") (.int 0) (.int 0) = .err \"adler32-state\" ∧\n" ++ "    BytesTest.aAdler32Combine (.int 1) (.int 1) (.int (-1)) = .err \"adler32-len\" := by\n" ++ "  simp [BytesTest.crc_str, BytesTest.crc_u8, BytesTest.adl_str, BytesTest.adl_u8, BytesTest.adl_cmb]\n" ++ "  decide +kernel\n" ++ "theorem st_u8_vec_r1_exact :\n" ++ "    BytesTest.aU8VecU16At (.u8vec [52, 18, 0]) (.int 0) = .int 4660 ∧\n" ++ "    BytesTest.aU8VecU32At (.u8vec [120, 86, 52, 18]) (.int 0) = .int 305419896 ∧\n" ++ "    BytesTest.aU8VecU56At (.u8vec [255, 255, 255, 255, 255, 255, 255]) (.int 0) = .int 72057594037927935 ∧\n" ++ "    BytesTest.aU8VecU56At (.u8vec [1, 2, 3, 4, 5, 6, 7]) (.int 1) = .err \"oob\" ∧\n" ++ "    BytesTest.aU8VecSetU16 (.u8vec [0, 0, 9]) (.int 0) (.int (-1)) = .u8vec [255, 255, 9] ∧\n" ++ "    BytesTest.aU8VecSetU56 (.u8vec [0, 0, 0, 0, 0, 0, 0, 99]) (.int 0) (.int (-1)) = .u8vec [255, 255, 255, 255, 255, 255, 255, 99] ∧\n" ++ "    BytesTest.aU8VecSetU32 (.u8vec [0, 0, 0, 0]) (.int 0) (.str \"x\") = .err \"not-num\" ∧\n" ++ "    BytesTest.aU8VecCopy (.u8vec [1, 2, 3, 4, 5]) (.int 1) (.u8vec [1, 2, 3, 4, 5]) (.int 0) (.int 4) = .u8vec [1, 1, 2, 3, 4] ∧\n" ++ "    BytesTest.aU8VecCopy (.u8vec [1, 2, 3, 4, 5]) (.int 0) (.u8vec [1, 2, 3, 4, 5]) (.int 1) (.int 4) = .u8vec [2, 3, 4, 5, 5] ∧\n" ++ "    BytesTest.aU8VecCopy (.u8vec [1, 2]) (.int 2) (.u8vec [1, 2]) (.int 2) (.int 0) = .u8vec [1, 2] ∧\n" ++ "    BytesTest.aU8VecFill (.u8vec [1, 2, 3, 4]) (.int 1) (.int 2) (.int (-86)) = .u8vec [1, 170, 170, 4] ∧\n" ++ "    BytesTest.aU8VecFill (.u8vec [1, 2]) (.int 2) (.int 0) (.str \"x\") = .err \"not-num\" ∧\n" ++ "    BytesTest.u8_rd (.u8vec [1, 0, 0, 0, 0, 0, 0]) (.int 0) = .int 3 ∧\n" ++ "    BytesTest.u8_wr (.u8vec [10, 20, 30, 40, 50, 60, 70, 80]) = .u8vec [255, 255, 10, 20, 30, 40, 170, 170] := by\n" ++ "  model_decide\n").

%% Theorem names of the suite, each followed by a `#print axioms` audit line.
% local
% -spec xal_st_bytes_thm_names() -> list(string()).
xal_st_bytes_thm_names() ->
    [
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
    ].

%% Renders the `#print axioms` audit block for the suite's theorems.
% local
% -spec xal_st_bytes_axiom_lines(list(string()), list(string())) -> string().
xal_st_bytes_axiom_lines(Names, Acc) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> bytes_concat(lists:reverse(Acc));
        false -> xal_st_bytes_axiom_lines(al_cdr(Names), al_cons(("#print axioms " ++ al_car(Names) ++ "\n"), Acc))
    end.

%% Prepares the bytes suite: extracts the source, checks the typed `fxmulhi` lowering and writes the Lean file.
% !caps: !fs
xal_st_prep_bytes(LeanBin, TmpDir, UsePre) ->
    case (LeanBin =:= nil orelse LeanBin =:= []) of
        true -> al_vec([skip]);
        false ->
            Pres = xal_parse_lisp(xal_st_bytes_src()),
            case al_null(al_car(Pres)) of
                true -> al_vec([done, nil, al_cdr(Pres)]);
                false ->
                    {values, Ok, LeanCode, Dcnt, Lcnt} = xal_translate_program_opts(al_cdr(Pres), "BytesTest", UsePre),
                    case (Ok =:= nil orelse Ok =:= []) of
                        true -> al_vec([done, nil, LeanCode]);
                        false ->
                            Lpath = (TmpDir ++ "/bytes.lean"),
                            HasTyped = xal_str_contains_p(LeanCode, "(aFxMulHiInt __xal_var_a __xal_var_b)"),
                            HasBytes = xal_str_contains_p(LeanCode, "(AVal.str ([97] : List UInt8))"),
                            Extra = ("\n-- Exact fxmulhi and byte-string model kernel checks\n" ++ xal_st_bytes_fxmulhi_thms() ++ xal_st_bytes_load_thms() ++ xal_st_bytes_builder_thms() ++ xal_st_bytes_axiom_lines(xal_st_bytes_thm_names(), nil)),
                            FullLean = (LeanCode ++ xal_st_lean_model_scope("BytesTest") ++ Extra),
                            NoSorrySrc = (not al_truthy(xal_str_contains_p(FullLean, "sorry"))),
                            write_file(Lpath, FullLean),
                            al_vec([run, [["bytes", Lpath]], al_vec([Lpath, Dcnt, Lcnt, HasTyped, HasBytes, NoSorrySrc])])
                    end
            end
    end.

%% Reports the bytes suite: Lean exit 0, no sorry or warnings, the typed fxmulhi lowering and byte-list literals.
% !caps: (!io !exec)
xal_st_finish_bytes(LeanBin, TmpDir, Prep, ResMap, UsePre) ->
    Tag = al_at(Prep, 0),
    case (Tag =:= skip) of
        true -> xal_st_skip("bytes-fxmulhi-exact-lean4");
        false -> case (Tag =:= done) of
            true -> xal_st_report("bytes-fxmulhi-exact-lean4", al_at(Prep, 1), al_at(Prep, 2));
            false -> St = al_at(Prep, 2),
            Ex = xal_st_get_lean_res(LeanBin, TmpDir, ResMap, "bytes", al_at(St, 0), UsePre),
            Rc = al_nth(0, Ex),
            Out = al_nth(1, Ex),
            Err = al_nth(2, Ex),
            NoSorryAx = xal_st_no_sorry_ax_p(Out, Err),
            NoWarn = xal_st_no_warn_p(Out, Err),
            Pass = case (Rc =:= 0) of
                true ->
                    case al_truthy(al_at(St, 3)) of
                        true ->
                            case al_truthy(al_at(St, 4)) of
                                true ->
                                    case al_truthy(al_at(St, 5)) of
                                        true ->
                                            case al_truthy(NoSorryAx) of true -> NoWarn; false -> nil end;
                                        false -> nil
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end,
            xal_st_report(
                "bytes-fxmulhi-exact-lean4",
                Pass,
                case al_truthy(Pass) of
                    true -> ("exit=0 sorry=0 warnings=0 theorems=" ++ al_str(xal_proper_list_len(xal_st_bytes_thm_names())) ++ " defuns=" ++ al_str(al_at(St, 1)) ++ " lean_lines=" ++ al_str(al_at(St, 2)));
                    false ->
                        ("rc=" ++ al_str(Rc) ++ " typed=" ++ case al_truthy(al_at(St, 3)) of
                    true -> "t";
                    false -> "nil"
                end ++ " bytes=" ++ case al_truthy(al_at(St, 4)) of
                    true -> "t";
                    false -> "nil"
                end ++ " warn_ok=" ++ case al_truthy(NoWarn) of
                    true -> "t";
                    false -> "nil"
                end ++ " err=" ++ Err ++ " out=" ++ Out)
                end
            )
        end
    end.

%% Alien semantics helpers

al_truthy(nil) -> false;
al_truthy(false) -> false;
al_truthy(_) -> true.

al_vec(Xs) -> {al_vec, Xs}.

al_at(nil, _) -> nil;
al_at({al_vec, L}, I) ->
    Len = length(L),
    K = case I < 0 of true -> Len + I; false -> I end,
    lists:nth(K + 1, L);
al_at(L, I) when is_list(L) ->
    Len = length(L),
    K = case I < 0 of true -> Len + I; false -> I end,
    lists:nth(K + 1, L).

al_nth(I, L) when is_list(L), I >= 0 ->
    case I < length(L) of
        true -> lists:nth(I + 1, L);
        false -> nil
    end;
al_nth(_, _) -> nil.

al_cons(H, nil) -> [H];
al_cons(H, T) -> [H | T].

al_car([H | _]) -> H;
al_car(_) -> nil.

al_cdr([_ | T]) -> T;
al_cdr(_) -> nil.

al_str(X) when is_integer(X) -> integer_to_list(X);
al_str(X) when is_float(X) -> float_to_list(X, [{decimals, 16}, compact]);
al_str(X) when is_atom(X) -> atom_to_list(X);
al_str(X) when is_list(X) -> X;
al_str(X) -> lists:flatten(io_lib:format("~p", [X])).

al_null(nil) -> true;
al_null([]) -> true;
al_null(_) -> false.

