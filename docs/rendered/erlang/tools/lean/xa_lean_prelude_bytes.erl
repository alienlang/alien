% [Alien pure view (erlang) | 18 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xal_lean_bytes/1, xal_lean_bytes_pat/1, xal_bytes_builtin_unary/1, xal_bytes_builtin_binary/1, xal_bytes_builtin_ternary/1, xal_bytes_builtin_quaternary/1, xal_bytes_builtin_quinary/1, xal_bytes_builtin_p/1, xal_bytes_builtin_arity/1, xal_emit_prelude_bytes_core/0, xal_emit_prelude_bytes/0, xal_emit_prelude_bytes_exports/0]).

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
        u64 -> "aU64";
        'u64->i64' -> "aU64ToI64";
        'u64-not' -> "aU64Not";
        'u64-bswap' -> "aU64Bswap";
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
        'u8-vec-u16-at' -> "aU8VecU16At";
        'u8-vec-u32-at' -> "aU8VecU32At";
        'u8-vec-u56-at' -> "aU8VecU56At";
        'strbuf-push-byte!' -> "aStrbufPushByte";
        'strbuf-push-str!' -> "aStrbufPushStr";
        'strbuf-push-u16!' -> "aStrbufPushU16";
        'strbuf-push-u32!' -> "aStrbufPushU32";
        'strbuf-push-u56!' -> "aStrbufPushU56";
        'strbuf-push-u64!' -> "aStrbufPushU64";
        'u64+' -> "aU64Add";
        'u64-' -> "aU64Sub";
        'u64*' -> "aU64Mul";
        'u64-mulhi' -> "aU64MulHi";
        'u64-div' -> "aU64Div";
        'u64-rem' -> "aU64Rem";
        'u64-add-carry' -> "aU64AddCarry";
        'u64-sub-borrow' -> "aU64SubBorrow";
        'u64-and' -> "aU64And";
        'u64-or' -> "aU64Or";
        'u64-xor' -> "aU64Xor";
        'u64-shl' -> "aU64Shl";
        'u64-shr' -> "aU64Shr";
        'u64-sar' -> "aU64Sar";
        'u64-rotl' -> "aU64Rotl";
        'u64-rotr' -> "aU64Rotr";
        'u64=' -> "aU64Eq";
        'u64<' -> "aU64Lt";
        'u64<=' -> "aU64Le";
        'u64>' -> "aU64Gt";
        'u64>=' -> "aU64Ge";
        _ -> nil
    end.

%% Three-argument byte/checksum/u8-vec builtins whose AVal model lives in the bytes prelude chunk.
xal_bytes_builtin_ternary(Op) ->
    case Op of
        'adler32-combine' -> "aAdler32Combine";
        'u8-vec-set-u16' -> "aU8VecSetU16";
        'u8-vec-set-u32' -> "aU8VecSetU32";
        'u8-vec-set-u56' -> "aU8VecSetU56";
        _ -> nil
    end.

%% Four-argument byte/checksum/u8-vec builtins whose AVal model lives in the bytes prelude chunk.
xal_bytes_builtin_quaternary(Op) ->
    case Op of
        'crc32-ieee-str' -> "aCrc32IeeeStr";
        'crc32-ieee-u8-vec' -> "aCrc32IeeeU8Vec";
        'adler32-update' -> "aAdler32Update";
        'u8-vec-fill' -> "aU8VecFill";
        _ -> nil
    end.

%% Five-argument u8-vec copy builtin whose AVal model lives in the bytes prelude chunk.
xal_bytes_builtin_quinary(Op) ->
    case Op of
        'u8-vec-copy' -> "aU8VecCopy";
        _ -> nil
    end.

%% Admits the modelled byte builtins to the purity whitelist.
xal_bytes_builtin_p(Op) ->
    ((not al_null(xal_bytes_builtin_unary(Op))) orelse
        (not al_null(xal_bytes_builtin_binary(Op))) orelse
        (not al_null(xal_bytes_builtin_ternary(Op))) orelse
        (not al_null(xal_bytes_builtin_quaternary(Op))) orelse
        (not al_null(xal_bytes_builtin_quinary(Op)))).

%% Compiler arity of a modelled byte builtin as `(min . max)`, or nil when `op` is not one.
xal_bytes_builtin_arity(Op) ->
    case (not al_null(xal_bytes_builtin_unary(Op))) of
        true -> al_cons(1, 1);
        false -> case (not al_null(xal_bytes_builtin_binary(Op))) of
            true -> al_cons(2, 2);
            false -> case (not al_null(xal_bytes_builtin_ternary(Op))) of
                true -> al_cons(3, 3);
                false -> case (not al_null(xal_bytes_builtin_quaternary(Op))) of
                    true -> al_cons(4, 4);
                    false -> case (not al_null(xal_bytes_builtin_quinary(Op))) of
                        true -> al_cons(5, 5);
                        false -> nil
                    end
                end
            end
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

%% Exact Init-only Lean 4 AVal models for IEEE 802.3 CRC-32 and RFC 1950 Adler-32.
% local
% -spec xal_emit_prelude_bytes_checksums() -> string().
xal_emit_prelude_bytes_checksums() ->
    bytes_concat(
        [
            "-- One reflected IEEE 802.3 CRC-32 byte step (polynomial 0xEDB88320) over Nat u32.\n",
            "def aCrc32IeeeBit (c : Nat) : Nat := if c % 2 == 1 then Nat.xor (c / 2) 3988292384 else c / 2\n",
            "def aCrc32IeeeByte (c : Nat) (b : UInt8) : Nat :=\n",
            "  aCrc32IeeeBit (aCrc32IeeeBit (aCrc32IeeeBit (aCrc32IeeeBit\n",
            "    (aCrc32IeeeBit (aCrc32IeeeBit (aCrc32IeeeBit (aCrc32IeeeBit (Nat.xor c b.toNat))))))))\n",
            "def aCrc32IeeeBytes (crc : Nat) : List UInt8 -> Nat\n",
            "  | [] => crc\n",
            "  | b :: bs => aCrc32IeeeBytes (aCrc32IeeeByte crc b) bs\n",
            "def aCrc32IeeeSlice (seed off count : Int) (bs : List UInt8) : AVal :=\n",
            "  if !(aIsFix seed && aIsFix off && aIsFix count) then AVal.err \"not-num\"\n",
            "  else if off < 0 ∨ count < 0 ∨ bs.length < off.toNat + count.toNat then AVal.err \"oob\"\n",
            "  else\n",
            "    let s32 := Int.toNat (seed % 4294967296)\n",
            "    if count == 0 then AVal.int (Int.ofNat s32)\n",
            "    else\n",
            "      let out := Nat.xor (aCrc32IeeeBytes (Nat.xor s32 4294967295) ((bs.drop off.toNat).take count.toNat)) 4294967295\n",
            "      AVal.int (Int.ofNat out)\n",
            "def aCrc32IeeeStr : AVal -> AVal -> AVal -> AVal -> AVal\n",
            "  | AVal.int seed, AVal.str bs, AVal.int off, AVal.int count => aCrc32IeeeSlice seed off count bs\n",
            "  | _, AVal.str _, _, _ => AVal.err \"not-num\"\n",
            "  | _, _, _, _ => AVal.err \"not-str\"\n",
            "def aCrc32IeeeU8Vec : AVal -> AVal -> AVal -> AVal -> AVal\n",
            "  | AVal.int seed, AVal.u8vec xs, AVal.int off, AVal.int count =>\n",
            "    aCrc32IeeeSlice seed off count (xs.map (fun x => UInt8.ofNat (Int.toNat (aU8Wrap x))))\n",
            "  | _, AVal.u8vec _, _, _ => AVal.err \"not-num\"\n",
            "  | _, _, _, _ => AVal.err \"type\"\n",
            "-- Canonical RFC 1950 Adler-32 state predicate: 0 <= st <= 0xFFFFFFFF and both a, b in 0..65520.\n",
            "def aAdler32Canon (st : Int) : Bool :=\n",
            "  aIsFix st && decide (0 ≤ st ∧ st ≤ 4294967295 ∧ st % 65536 < 65521 ∧ st / 65536 < 65521)\n",
            "def aAdler32Step (a b : Nat) : List UInt8 -> Nat × Nat\n",
            "  | [] => (a, b)\n",
            "  | x :: xs => let a1 := (a + x.toNat) % 65521; aAdler32Step a1 ((b + a1) % 65521) xs\n",
            "def aAdler32Slice (st off count : Int) (bs : List UInt8) : AVal :=\n",
            "  if !(aIsFix st && aIsFix off && aIsFix count) then AVal.err \"not-num\"\n",
            "  else if !aAdler32Canon st then AVal.err \"adler32-state\"\n",
            "  else if off < 0 ∨ count < 0 ∨ bs.length < off.toNat + count.toNat then AVal.err \"oob\"\n",
            "  else if count == 0 then AVal.int st\n",
            "  else\n",
            "    let r := aAdler32Step (st.toNat % 65536) (st.toNat / 65536) ((bs.drop off.toNat).take count.toNat)\n",
            "    AVal.int (Int.ofNat (r.2 * 65536 + r.1))\n",
            "def aAdler32Update : AVal -> AVal -> AVal -> AVal -> AVal\n",
            "  | AVal.int st, AVal.str bs, AVal.int off, AVal.int count => aAdler32Slice st off count bs\n",
            "  | AVal.int st, AVal.u8vec xs, AVal.int off, AVal.int count =>\n",
            "    aAdler32Slice st off count (xs.map (fun x => UInt8.ofNat (Int.toNat (aU8Wrap x))))\n",
            "  | _, AVal.str _, _, _ => AVal.err \"not-num\"\n",
            "  | _, AVal.u8vec _, _, _ => AVal.err \"not-num\"\n",
            "  | _, _, _, _ => AVal.err \"type\"\n",
            "def aAdler32Combine : AVal -> AVal -> AVal -> AVal\n",
            "  | AVal.int s1, AVal.int s2, AVal.int len2 =>\n",
            "    if !(aIsFix s1 && aIsFix s2 && aIsFix len2) then AVal.err \"not-num\"\n",
            "    else if !(aAdler32Canon s1 && aAdler32Canon s2) then AVal.err \"adler32-state\"\n",
            "    else if len2 < 0 then AVal.err \"adler32-len\"\n",
            "    else\n",
            "      let rem := len2.toNat % 65521\n",
            "      let a1 := s1.toNat % 65536\n",
            "      let sum1 := (a1 + s2.toNat % 65536 + 65520) % 65521\n",
            "      let sum2 := ((rem * a1) % 65521 + s1.toNat / 65536 + s2.toNat / 65536 + 65521 - rem) % 65521\n",
            "      AVal.int (Int.ofNat (sum2 * 65536 + sum1))\n",
            "  | _, _, _ => AVal.err \"not-num\"\n"
        ]
    ).

%% Exact Init-only Lean 4 AVal models for u8-vec little-endian word loads/stores, memmove copy, and fill.
% local
% -spec xal_emit_prelude_u8_word_ops() -> string().
xal_emit_prelude_u8_word_ops() ->
    bytes_concat(
        [
            "-- Little-endian unsigned word loads on u8-vec (width 2, 4, or 7): checks 0 <= off and off + w <= len.\n",
            "@[simp] def aU8VecLoad (w : Nat) : AVal -> AVal -> AVal\n",
            "  | AVal.u8vec xs, AVal.int o =>\n",
            "    if !aIsFix o then AVal.err \"oob\"\n",
            "    else if o < 0 ∨ xs.length < o.toNat + w then AVal.err \"oob\"\n",
            "    else\n",
            "      let ws := ((xs.drop o.toNat).take w).map (fun x => UInt8.ofNat (Int.toNat (aU8Wrap x)))\n",
            "      AVal.int (Int.ofNat (aLeNat ws))\n",
            "  | AVal.u8vec _, _ => AVal.err \"oob\"\n",
            "  | _, _ => AVal.err \"type\"\n",
            "@[simp] def aU8VecU16At (v o : AVal) : AVal := aU8VecLoad 2 v o\n",
            "@[simp] def aU8VecU32At (v o : AVal) : AVal := aU8VecLoad 4 v o\n",
            "@[simp] def aU8VecU56At (v o : AVal) : AVal := aU8VecLoad 7 v o\n",
            "-- Little-endian word stores on u8-vec (width 2, 4, or 7): validates receiver, bounds, and fixnum val.\n",
            "@[simp] def aU8VecSetWord (w : Nat) : AVal -> AVal -> AVal -> AVal\n",
            "  | AVal.u8vec xs, AVal.int o, AVal.int x =>\n",
            "    if !aIsFix o then AVal.err \"oob\"\n",
            "    else if o < 0 ∨ xs.length < o.toNat + w then AVal.err \"oob\"\n",
            "    else if !aIsFix x then AVal.err \"not-num\"\n",
            "    else\n",
            "      let bs := (aLowBytes w x).map (fun b => Int.ofNat b.toNat)\n",
            "      AVal.u8vec (xs.take o.toNat ++ bs ++ xs.drop (o.toNat + w))\n",
            "  | AVal.u8vec xs, AVal.int o, _ =>\n",
            "    if !aIsFix o ∨ o < 0 ∨ xs.length < o.toNat + w then AVal.err \"oob\"\n",
            "    else AVal.err \"not-num\"\n",
            "  | AVal.u8vec _, _, _ => AVal.err \"oob\"\n",
            "  | _, _, _ => AVal.err \"type\"\n",
            "@[simp] def aU8VecSetU16 (v o x : AVal) : AVal := aU8VecSetWord 2 v o x\n",
            "@[simp] def aU8VecSetU32 (v o x : AVal) : AVal := aU8VecSetWord 4 v o x\n",
            "@[simp] def aU8VecSetU56 (v o x : AVal) : AVal := aU8VecSetWord 7 v o x\n",
            "-- Memmove-safe bulk copy between u8-vecs: reads src before updating dst, checking both spans first.\n",
            "@[simp] def aU8VecCopy : AVal -> AVal -> AVal -> AVal -> AVal -> AVal\n",
            "  | AVal.u8vec ds, AVal.int doff, AVal.u8vec ss, AVal.int soff, AVal.int cnt =>\n",
            "    if !(aIsFix doff && aIsFix soff && aIsFix cnt) then AVal.err \"oob\"\n",
            "    else if doff < 0 ∨ soff < 0 ∨ cnt < 0 ∨ ds.length < doff.toNat + cnt.toNat ∨ ss.length < soff.toNat + cnt.toNat then\n",
            "      AVal.err \"oob\"\n",
            "    else if cnt == 0 then AVal.u8vec ds\n",
            "    else\n",
            "      let mid := ((ss.drop soff.toNat).take cnt.toNat).map aU8Wrap\n",
            "      AVal.u8vec (ds.take doff.toNat ++ mid ++ ds.drop (doff.toNat + cnt.toNat))\n",
            "  | AVal.u8vec _, _, AVal.u8vec _, _, _ => AVal.err \"oob\"\n",
            "  | _, _, _, _, _ => AVal.err \"type\"\n",
            "-- Bulk byte fill on u8-vec: validates receiver, bounds, and fixnum byte before empty-span return.\n",
            "@[simp] def aU8VecFill : AVal -> AVal -> AVal -> AVal -> AVal\n",
            "  | AVal.u8vec ds, AVal.int o, AVal.int cnt, AVal.int b =>\n",
            "    if !(aIsFix o && aIsFix cnt) then AVal.err \"oob\"\n",
            "    else if o < 0 ∨ cnt < 0 ∨ ds.length < o.toNat + cnt.toNat then AVal.err \"oob\"\n",
            "    else if !aIsFix b then AVal.err \"not-num\"\n",
            "    else if cnt == 0 then AVal.u8vec ds\n",
            "    else AVal.u8vec (ds.take o.toNat ++ List.replicate cnt.toNat (aU8Wrap b) ++ ds.drop (o.toNat + cnt.toNat))\n",
            "  | AVal.u8vec ds, AVal.int o, AVal.int cnt, _ =>\n",
            "    if !(aIsFix o && aIsFix cnt) ∨ o < 0 ∨ cnt < 0 ∨ ds.length < o.toNat + cnt.toNat then AVal.err \"oob\"\n",
            "    else AVal.err \"not-num\"\n",
            "  | AVal.u8vec _, _, _, _ => AVal.err \"oob\"\n",
            "  | _, _, _, _ => AVal.err \"type\"\n"
        ]
    ).

%% Exact Init-only Lean 4 `UInt64` semantics for all 25 native wrapping 64-bit `u64` ALU builtins.
% local
% -spec xal_emit_prelude_u64_ops() -> string().
xal_emit_prelude_u64_ops() ->
    bytes_concat(
        [
            "-- Native 64-bit wrapping unsigned ALU builtins, exact UInt64 (mod 2^64) semantics.\n",
            "@[simp] def aU64Mod : Int := 18446744073709551616\n",
            "@[simp] def aU64OfInt (n : Int) : UInt64 := UInt64.ofNat (Int.emod n aU64Mod).toNat\n",
            "@[simp] def aU64Val (u : UInt64) : AVal := AVal.int (Int.ofNat u.toNat)\n",
            "@[simp] def aU64 : AVal -> AVal | AVal.int x => aU64Val (aU64OfInt x) | _ => AVal.err \"not-num\"\n",
            "@[simp] def aU64ToI64 : AVal -> AVal\n",
            "  | AVal.int x => let u := (aU64OfInt x).toNat; AVal.int (if u >= 9223372036854775808 then Int.ofNat u - aU64Mod else Int.ofNat u)\n",
            "  | _ => AVal.err \"not-num\"\n",
            "@[simp] def aU64Not : AVal -> AVal | AVal.int x => aU64Val (~~~(aU64OfInt x)) | _ => AVal.err \"not-num\"\n",
            "@[simp] def aU64BswapU (u : UInt64) : UInt64 :=\n",
            "  ((u &&& 0xFF) <<< 56) ||| (((u >>> 8) &&& 0xFF) <<< 48) ||| (((u >>> 16) &&& 0xFF) <<< 40) ||| (((u >>> 24) &&& 0xFF) <<< 32) |||\n",
            "  (((u >>> 32) &&& 0xFF) <<< 24) ||| (((u >>> 40) &&& 0xFF) <<< 16) ||| (((u >>> 48) &&& 0xFF) <<< 8) ||| ((u >>> 56) &&& 0xFF)\n",
            "@[simp] def aU64Bswap : AVal -> AVal | AVal.int x => aU64Val (aU64BswapU (aU64OfInt x)) | _ => AVal.err \"not-num\"\n",
            "@[simp] def aU64Add : AVal -> AVal -> AVal | AVal.int a, AVal.int b => aU64Val (aU64OfInt a + aU64OfInt b) | _, _ => AVal.err \"not-num\"\n",
            "@[simp] def aU64Sub : AVal -> AVal -> AVal | AVal.int a, AVal.int b => aU64Val (aU64OfInt a - aU64OfInt b) | _, _ => AVal.err \"not-num\"\n",
            "@[simp] def aU64Mul : AVal -> AVal -> AVal | AVal.int a, AVal.int b => aU64Val (aU64OfInt a * aU64OfInt b) | _, _ => AVal.err \"not-num\"\n",
            "@[simp] def aU64MulHi : AVal -> AVal -> AVal\n",
            "  | AVal.int a, AVal.int b => AVal.int (Int.ofNat (((aU64OfInt a).toNat * (aU64OfInt b).toNat) / 18446744073709551616))\n",
            "  | _, _ => AVal.err \"not-num\"\n",
            "@[simp] def aU64Div : AVal -> AVal -> AVal\n",
            "  | AVal.int a, AVal.int b => let ub := aU64OfInt b; if ub == 0 then AVal.err \"div0\" else aU64Val (aU64OfInt a / ub)\n",
            "  | _, _ => AVal.err \"not-num\"\n",
            "@[simp] def aU64Rem : AVal -> AVal -> AVal\n",
            "  | AVal.int a, AVal.int b => let ub := aU64OfInt b; if ub == 0 then AVal.err \"div0\" else aU64Val (aU64OfInt a % ub)\n",
            "  | _, _ => AVal.err \"not-num\"\n",
            "@[simp] def aU64AddCarry : AVal -> AVal -> AVal\n",
            "  | AVal.int a, AVal.int b => AVal.int (if (aU64OfInt a).toNat + (aU64OfInt b).toNat >= 18446744073709551616 then 1 else 0)\n",
            "  | _, _ => AVal.err \"not-num\"\n",
            "@[simp] def aU64SubBorrow : AVal -> AVal -> AVal\n",
            "  | AVal.int a, AVal.int b => AVal.int (if (aU64OfInt a).toNat < (aU64OfInt b).toNat then 1 else 0)\n",
            "  | _, _ => AVal.err \"not-num\"\n",
            "@[simp] def aU64And : AVal -> AVal -> AVal | AVal.int a, AVal.int b => aU64Val (aU64OfInt a &&& aU64OfInt b) | _, _ => AVal.err \"not-num\"\n",
            "@[simp] def aU64Or  : AVal -> AVal -> AVal | AVal.int a, AVal.int b => aU64Val (aU64OfInt a ||| aU64OfInt b) | _, _ => AVal.err \"not-num\"\n",
            "@[simp] def aU64Xor : AVal -> AVal -> AVal | AVal.int a, AVal.int b => aU64Val (aU64OfInt a ^^^ aU64OfInt b) | _, _ => AVal.err \"not-num\"\n",
            "@[simp] def aU64Shl : AVal -> AVal -> AVal | AVal.int a, AVal.int b => aU64Val (aU64OfInt a <<< (aU64OfInt b &&& 63)) | _, _ => AVal.err \"not-num\"\n",
            "@[simp] def aU64Shr : AVal -> AVal -> AVal | AVal.int a, AVal.int b => aU64Val (aU64OfInt a >>> (aU64OfInt b &&& 63)) | _, _ => AVal.err \"not-num\"\n",
            "@[simp] def aU64Sar : AVal -> AVal -> AVal\n",
            "  | AVal.int a, AVal.int b =>\n",
            "    let ua := (aU64OfInt a).toNat\n",
            "    let sa : Int := if ua >= 9223372036854775808 then Int.ofNat ua - aU64Mod else Int.ofNat ua\n",
            "    aU64Val (aU64OfInt (Int.fdiv sa ((2 : Int) ^ ((aU64OfInt b &&& 63).toNat))))\n",
            "  | _, _ => AVal.err \"not-num\"\n",
            "@[simp] def aU64Rotl : AVal -> AVal -> AVal\n",
            "  | AVal.int a, AVal.int b =>\n",
            "    let ua := aU64OfInt a; let k := aU64OfInt b &&& 63\n",
            "    aU64Val ((ua <<< k) ||| (ua >>> ((64 - k) &&& 63)))\n",
            "  | _, _ => AVal.err \"not-num\"\n",
            "@[simp] def aU64Rotr : AVal -> AVal -> AVal\n",
            "  | AVal.int a, AVal.int b =>\n",
            "    let ua := aU64OfInt a; let k := aU64OfInt b &&& 63\n",
            "    aU64Val ((ua >>> k) ||| (ua <<< ((64 - k) &&& 63)))\n",
            "  | _, _ => AVal.err \"not-num\"\n",
            "@[simp] def aU64Eq : AVal -> AVal -> AVal | AVal.int a, AVal.int b => aBool (aU64OfInt a == aU64OfInt b) | _, _ => AVal.err \"not-num\"\n",
            "@[simp] def aU64Lt : AVal -> AVal -> AVal | AVal.int a, AVal.int b => aBool (decide ((aU64OfInt a).toNat < (aU64OfInt b).toNat)) | _, _ => AVal.err \"not-num\"\n",
            "@[simp] def aU64Le : AVal -> AVal -> AVal | AVal.int a, AVal.int b => aBool (decide ((aU64OfInt a).toNat <= (aU64OfInt b).toNat)) | _, _ => AVal.err \"not-num\"\n",
            "@[simp] def aU64Gt : AVal -> AVal -> AVal | AVal.int a, AVal.int b => aBool (decide ((aU64OfInt a).toNat > (aU64OfInt b).toNat)) | _, _ => AVal.err \"not-num\"\n",
            "@[simp] def aU64Ge : AVal -> AVal -> AVal | AVal.int a, AVal.int b => aBool (decide ((aU64OfInt a).toNat >= (aU64OfInt b).toNat)) | _, _ => AVal.err \"not-num\"\n"
        ]
    ).

%% Bytes prelude chunk emitted after the text chunk: word loads, constructors, builders, checksums, u8-vec, and u64 ops.
% -spec xal_emit_prelude_bytes() -> string().
xal_emit_prelude_bytes() ->
    bytes_concat(
        [
            xal_emit_prelude_bytes_loads(),
            xal_emit_prelude_bytes_builders(),
            xal_emit_prelude_bytes_checksums(),
            xal_emit_prelude_u8_word_ops(),
            xal_emit_prelude_u64_ops()
        ]
    ).

%% AlienPrelude re-export names declared by the bytes chunks, appended to `xal-emit-prelude-exports`.
% -spec xal_emit_prelude_bytes_exports() -> string().
xal_emit_prelude_bytes_exports() ->
    ("aUtf8 aDecodeUtf8 aLeNat aBytesLoad aBytesU16At aBytesU32At aBytesU56At aBytesU64At aBytesU16BeAt " ++ "aBytesU32BeAt aLeBytes aLowBytes aBytesOfInt aBytesByte aBytesU32 aBytesU64 aStrbufMax aIsStrbuf aStrbufAppend " ++ "aStrbufNew aStrbufLen aStrbufToStr aStrbufPushByte aStrbufPushWord aStrbufPushU16 aStrbufPushU32 " ++ "aStrbufPushU56 aStrbufPushU64 aStrbufPushStr " ++ "aCrc32IeeeBit aCrc32IeeeByte aCrc32IeeeBytes aCrc32IeeeSlice aCrc32IeeeStr aCrc32IeeeU8Vec " ++ "aAdler32Canon aAdler32Step aAdler32Slice aAdler32Update aAdler32Combine " ++ "aU8VecLoad aU8VecU16At aU8VecU32At aU8VecU56At aU8VecSetWord aU8VecSetU16 aU8VecSetU32 aU8VecSetU56 " ++ "aU64Mod aU64OfInt aU64Val aU64 aU64ToI64 aU64Not aU64BswapU aU64Bswap aU64Add aU64Sub aU64Mul aU64MulHi " ++ "aU64Div aU64Rem aU64AddCarry aU64SubBorrow aU64And aU64Or aU64Xor aU64Shl aU64Shr aU64Sar aU64Rotl aU64Rotr " ++ "aU64Eq aU64Lt aU64Le aU64Gt aU64Ge " ++ "aU8VecCopy aU8VecFill").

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

