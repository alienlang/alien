% [Alien pure view (erlang) | 12 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xal_lean_bytes/1, xal_lean_bytes_pat/1, xal_bytes_builtin_unary/1, xal_bytes_builtin_binary/1, xal_bytes_builtin_p/1, xal_bytes_builtin_arity/1, xal_emit_prelude_bytes_core/0, xal_emit_prelude_bytes/0, xal_emit_prelude_bytes_exports/0]).

%% Emits an Alien string as a Lean `List UInt8` literal of its exact bytes, ascribed so an empty or numeric-only
%% list never defaults to `List Nat`.
% -spec xal_lean_bytes(string()) -> string().
xal_lean_bytes(S) ->
    ("(" ++ xal_lean_bytes_pat(S) ++ " : List UInt8)").

%% Emits an Alien string as a bare Lean list pattern of its bytes, for `match` arms and `case` keys.
% -spec xal_lean_bytes_pat(string()) -> string().
xal_lean_bytes_pat(S) ->
    ("[" ++ xal_lean_bytes_loop(S, al_wrap((al_len(S) - 1)), nil) ++ "]").

%% Collects the decimal byte values from the last index down so the list is built without a reversal.
% local
% -spec xal_lean_bytes_loop(string(), integer(), list(string())) -> string().
xal_lean_bytes_loop(S, I, Acc) ->
    case (I < 0) of
        true -> xal_join(Acc, ", ");
        false -> xal_lean_bytes_loop(S, al_wrap((I - 1)), al_cons(al_str(al_at(S, I)), Acc))
    end.

%% Native byte and word builtins with an exact AVal model, keyed by arity: `(name . lean-fn)` pairs.
xal_bytes_builtin_unary(Op) ->
    case Op of
        'strbuf-new' -> "aStrbufNew";
        'strbuf-len' -> "aStrbufLen";
        'strbuf-to-str' -> "aStrbufToStr";
        'bytes-byte' -> "aBytesByte";
        'bytes-u32' -> "aBytesU32";
        'bytes-u64' -> "aBytesU64";
        _ -> nil
    end.

%% Two-argument word loads and builder appends whose AVal model lives in the bytes prelude chunk.
xal_bytes_builtin_binary(Op) ->
    case Op of
        'bytes-u16-at' -> "aBytesU16At";
        'bytes-u32-at' -> "aBytesU32At";
        'bytes-u56-at' -> "aBytesU56At";
        'bytes-u64-at' -> "aBytesU64At";
        'bytes-u16be-at' -> "aBytesU16BeAt";
        'bytes-u32be-at' -> "aBytesU32BeAt";
        'strbuf-push-byte!' -> "aStrbufPushByte";
        'strbuf-push-str!' -> "aStrbufPushStr";
        'strbuf-push-u16!' -> "aStrbufPushU16";
        'strbuf-push-u32!' -> "aStrbufPushU32";
        'strbuf-push-u56!' -> "aStrbufPushU56";
        'strbuf-push-u64!' -> "aStrbufPushU64";
        _ -> nil
    end.

%% Admits the modelled byte builtins to the purity whitelist.
xal_bytes_builtin_p(Op) ->
    ((not al_null(xal_bytes_builtin_unary(Op))) orelse (not al_null(xal_bytes_builtin_binary(Op)))).

%% Compiler arity of a modelled byte builtin as `(min . max)`, or nil when `op` is not one.
xal_bytes_builtin_arity(Op) ->
    case (not al_null(xal_bytes_builtin_unary(Op))) of
        true -> al_cons(1, 1);
        false -> case (not al_null(xal_bytes_builtin_binary(Op))) of
            true -> al_cons(2, 2);
            false -> nil
        end
    end.

%% Core text chunk placed right after the `AVal` declaration: the UTF-8 entry point for source text and the decoder
%% used where a UTF-8 reading is required (extracted code itself always carries literal byte lists).
% -spec xal_emit_prelude_bytes_core() -> string().
xal_emit_prelude_bytes_core() ->
    bytes_concat(
        [
            "-- Alien strings are byte strings: source text enters as its exact UTF-8 bytes.\n",
            "@[simp] def aUtf8 (s : String) : List UInt8 := s.toUTF8.toList\n",
            "-- A UTF-8 reading of a byte string; none for bytes that are not UTF-8 (their text form stays unmodelled).\n",
            "def aDecodeUtf8 (bs : List UInt8) : Option String := String.fromUTF8? (ByteArray.mk bs.toArray)\n"
        ]
    ).

%% Byte access, slicing and word loads: little-endian u16/u32/u56/u64 and big-endian u16/u32 at a checked offset.
% local
% -spec xal_emit_prelude_bytes_loads() -> string().
xal_emit_prelude_bytes_loads() ->
    bytes_concat(
        [
            "-- rt_b_substring: negative indices count from the end, both ends clamp to [0, n]; exact on every byte string.\n",
            "@[simp] def aSubstring : AVal -> AVal -> AVal -> AVal\n",
            "  | AVal.str s, AVal.int i, AVal.int j =>\n",
            "    if !(aIsFix i && aIsFix j) then AVal.err \"not-fixnum\" else\n",
            "    let n := Int.ofNat s.length\n",
            "    let s0 := if i < 0 then i + n else i\n",
            "    let s1 := if s0 < 0 then 0 else if s0 > n then n else s0\n",
            "    let e0 := if j < 0 then j + n else j\n",
            "    let e1 := if e0 < 0 then 0 else if e0 > n then n else e0\n",
            "    if e1 <= s1 then AVal.str [] else AVal.str ((s.drop s1.toNat).take (e1 - s1).toNat)\n",
            "  | _, _, _ => AVal.err \"type\"\n",
            "-- rt_b_char_code_at (byte / char-code-at): a string and a fixnum index; a negative index counts from the end\n",
            "-- once; the byte 0..255 in bounds, else a trap.\n",
            "@[simp] def aCharCodeAt : AVal -> AVal -> AVal\n",
            "  | AVal.str s, AVal.int i =>\n",
            "    if !aIsFix i then AVal.err \"not-fixnum\" else\n",
            "    let ridx := if i < 0 then i + Int.ofNat s.length else i\n",
            "    if ridx < 0 then AVal.err \"oob\"\n",
            "    else match s[ridx.toNat]? with\n",
            "      | some b => AVal.int (Int.ofNat b.toNat)\n",
            "      | none => AVal.err \"oob\"\n",
            "  | AVal.str _, _ => AVal.err \"not-fixnum\"\n",
            "  | _, _ => AVal.err \"not-str\"\n",
            "-- Unsigned little-endian value of a byte list.\n",
            "@[simp] def aLeNat : List UInt8 -> Nat\n",
            "  | [] => 0\n",
            "  | b :: bs => b.toNat + 256 * aLeNat bs\n",
            "-- rt_b_bytes_uN_at: a string, then a fixnum offset with 0 <= off and off + w <= length, else a trap.\n",
            "@[simp] def aBytesLoad (w : Nat) (be : Bool) : AVal -> AVal -> AVal\n",
            "  | AVal.str bs, AVal.int o =>\n",
            "    if !aIsFix o then AVal.err \"not-fixnum\"\n",
            "    else if o < 0 ∨ bs.length < o.toNat + w then AVal.err \"oob\"\n",
            "    else\n",
            "      let ws := (bs.drop o.toNat).take w\n",
            "      AVal.int (Int.ofNat (aLeNat (if be then ws.reverse else ws)))\n",
            "  | AVal.str _, _ => AVal.err \"not-fixnum\"\n",
            "  | _, _ => AVal.err \"not-str\"\n",
            "@[simp] def aBytesU16At (s o : AVal) : AVal := aBytesLoad 2 false s o\n",
            "@[simp] def aBytesU32At (s o : AVal) : AVal := aBytesLoad 4 false s o\n",
            "@[simp] def aBytesU56At (s o : AVal) : AVal := aBytesLoad 7 false s o\n",
            "-- A value >= 2^60 is a BigInt at runtime: the model's Int is the same exact integer in [0, 2^64).\n",
            "@[simp] def aBytesU64At (s o : AVal) : AVal := aBytesLoad 8 false s o\n",
            "@[simp] def aBytesU16BeAt (s o : AVal) : AVal := aBytesLoad 2 true s o\n",
            "@[simp] def aBytesU32BeAt (s o : AVal) : AVal := aBytesLoad 4 true s o\n"
        ]
    ).

%% Raw byte constructors and the immutable builder model with the runtime's 2^28-byte cap.
% local
% -spec xal_emit_prelude_bytes_builders() -> string().
xal_emit_prelude_bytes_builders() ->
    bytes_concat(
        [
            "-- The first k little-endian bytes of n.\n",
            "@[simp] def aLeBytes : Nat -> Nat -> List UInt8\n",
            "  | 0, _ => []\n",
            "  | k + 1, n => UInt8.ofNat (n % 256) :: aLeBytes k (n / 256)\n",
            "-- The low k bytes of an exact integer in two's complement (a BigInt contributes its low 64 bits, a fixnum\n",
            "-- its sign-extended word), i.e. x mod 2^(8k).\n",
            "@[simp] def aLowBytes (k : Nat) (x : Int) : List UInt8 := aLeBytes k (Int.toNat (x % ((2 : Int) ^ (8 * k))))\n",
            "@[simp] def aBytesOfInt (k : Nat) : AVal -> AVal\n",
            "  | AVal.int x => AVal.str (aLowBytes k x)\n",
            "  | _ => AVal.err \"not-num\"\n",
            "@[simp] def aBytesByte (x : AVal) : AVal := aBytesOfInt 1 x\n",
            "@[simp] def aBytesU32 (x : AVal) : AVal := aBytesOfInt 4 x\n",
            "@[simp] def aBytesU64 (x : AVal) : AVal := aBytesOfInt 8 x\n",
            "abbrev aStrbufMax : Nat := 268435456\n",
            "@[simp] def aIsStrbuf : AVal -> Bool | AVal.strbuf _ => true | _ => false\n",
            "-- rt_w1d_strbuf_reserve: a builder whose new length stays within the cap, else a trap.\n",
            "@[simp] def aStrbufAppend (bs : List UInt8) : AVal -> AVal\n",
            "  | AVal.strbuf xs => if xs.length + bs.length ≤ aStrbufMax then AVal.strbuf (xs ++ bs) else AVal.err \"oob\"\n",
            "  | _ => AVal.err \"not-strbuf\"\n",
            "-- rt_b_strbuf_new: a fixnum capacity in [0, 2^28]; the capacity is not observable.\n",
            "@[simp] def aStrbufNew : AVal -> AVal\n",
            "  | AVal.int n => if 0 ≤ n ∧ n ≤ 268435456 then AVal.strbuf [] else AVal.err \"oob\"\n",
            "  | _ => AVal.err \"oob\"\n",
            "@[simp] def aStrbufLen : AVal -> AVal | AVal.strbuf xs => AVal.int xs.length | _ => AVal.err \"not-strbuf\"\n",
            "@[simp] def aStrbufToStr : AVal -> AVal | AVal.strbuf xs => AVal.str xs | _ => AVal.err \"not-strbuf\"\n",
            "-- push-byte! wraps a fixnum mod 256 like bytes-byte; the value is checked before the builder.\n",
            "@[simp] def aStrbufPushByte (sb : AVal) : AVal -> AVal\n",
            "  | AVal.int b => if aIsFix b then aStrbufAppend [UInt8.ofNat (Int.toNat (b % 256))] sb else AVal.err \"not-num\"\n",
            "  | _ => AVal.err \"not-num\"\n",
            "-- push-uN! appends the low N/8 bytes of any exact integer; a non-integer traps before the builder is read.\n",
            "@[simp] def aStrbufPushWord (k : Nat) (sb : AVal) : AVal -> AVal\n",
            "  | AVal.int x => aStrbufAppend (aLowBytes k x) sb\n",
            "  | _ => AVal.err \"not-num\"\n",
            "@[simp] def aStrbufPushU16 (sb x : AVal) : AVal := aStrbufPushWord 2 sb x\n",
            "@[simp] def aStrbufPushU32 (sb x : AVal) : AVal := aStrbufPushWord 4 sb x\n",
            "@[simp] def aStrbufPushU56 (sb x : AVal) : AVal := aStrbufPushWord 7 sb x\n",
            "@[simp] def aStrbufPushU64 (sb x : AVal) : AVal := aStrbufPushWord 8 sb x\n",
            "@[simp] def aStrbufPushStr (sb : AVal) : AVal -> AVal\n",
            "  | AVal.str bs => aStrbufAppend bs sb\n",
            "  | _ => AVal.err \"not-str\"\n"
        ]
    ).

%% Bytes prelude chunk emitted after the text chunk: word loads, constructors and builders.
% -spec xal_emit_prelude_bytes() -> string().
xal_emit_prelude_bytes() ->
    (xal_emit_prelude_bytes_loads() ++ xal_emit_prelude_bytes_builders()).

%% AlienPrelude re-export names declared by the two bytes chunks, appended to `xal-emit-prelude-exports`.
% -spec xal_emit_prelude_bytes_exports() -> string().
xal_emit_prelude_bytes_exports() ->
    ("aUtf8 aDecodeUtf8 aLeNat aBytesLoad aBytesU16At aBytesU32At aBytesU56At aBytesU64At aBytesU16BeAt " ++ "aBytesU32BeAt aLeBytes aLowBytes aBytesOfInt aBytesByte aBytesU32 aBytesU64 aStrbufMax aIsStrbuf aStrbufAppend " ++ "aStrbufNew aStrbufLen aStrbufToStr aStrbufPushByte aStrbufPushWord aStrbufPushU16 aStrbufPushU32 " ++ "aStrbufPushU56 aStrbufPushU64 aStrbufPushStr").

%% Alien semantics helpers

al_wrap(X) when is_integer(X) ->
    ((X + (1 bsl 60)) band ((1 bsl 61) - 1)) - (1 bsl 60).

al_at(nil, _) -> nil;
al_at({al_vec, L}, I) ->
    Len = length(L),
    K = case I < 0 of true -> Len + I; false -> I end,
    lists:nth(K + 1, L);
al_at(L, I) when is_list(L) ->
    Len = length(L),
    K = case I < 0 of true -> Len + I; false -> I end,
    lists:nth(K + 1, L).

al_len(nil) -> 0;
al_len({al_vec, L}) -> length(L);
al_len(M) when is_map(M) -> map_size(M);
al_len(L) when is_list(L) -> length(L);
al_len(B) when is_binary(B) -> byte_size(B).

al_cons(H, nil) -> [H];
al_cons(H, T) -> [H | T].

al_str(X) when is_integer(X) -> integer_to_list(X);
al_str(X) when is_float(X) -> float_to_list(X, [{decimals, 16}, compact]);
al_str(X) when is_atom(X) -> atom_to_list(X);
al_str(X) when is_list(X) -> X;
al_str(X) -> lists:flatten(io_lib:format("~p", [X])).

al_null(nil) -> true;
al_null([]) -> true;
al_null(_) -> false.

