// [Alien pure view (rust) | 18 fns, 0 structs | 0 effectful]
fn cons<A, B, A0: Into<A>, B0: Into<B>>(a: A0, b: B0) -> (A, B) { (a.into(), b.into()) }
fn concat(a: impl AsRef<str>, b: impl AsRef<str>) -> String { format!("{}{}", a.as_ref(), b.as_ref()) }
// Alien semantics helpers used below
// al_truthy(v): false only for nil (0, "", empty vec are true); al_or(a, f): first non-nil
// al_eq(a, b): identity (numbers by value); al_equal: structural; al_at(v, i): string -> byte, i < 0 counts from the end
// al_vec_ref(v, i): negative i counts from the end, out of range is an error
// al_map_get_or(m, k, d): lookup preserving nil; al_map_fold(fn, init, m): unordered entry fold; al_vec_get_or(v, i, d): safe indexed get; al_list_head_or(xs, d): head or default
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

/// Emits an Alien string as a Lean `List UInt8` literal of its exact bytes, ascribed so an empty or numeric-only
/// list never defaults to `List Nat`.
pub fn xal_lean_bytes(s: String) -> String {
    concat("(", xal_lean_bytes_pat(s), " : List UInt8)")
}

/// Emits an Alien string as a bare Lean list pattern of its bytes, for `match` arms and `case` keys.
pub fn xal_lean_bytes_pat(s: String) -> String {
    concat("[", xal_lean_bytes_loop(s, al_wrap((s.len() - 1)), None), "]")
}

/// Collects the decimal byte values from the last index down so the list is built without a reversal.
// local
fn xal_lean_bytes_loop(s: String, i: i64, acc: Vec<String>) -> String {
    if (i < 0) {
        xal_join(acc, ", ")
    } else {
        xal_lean_bytes_loop(s, al_wrap((i - 1)), cons((al_at(s, i)).to_string(), acc))
    }
}

/// Native byte and word builtins with an exact AVal model, keyed by arity: `(name . lean-fn)` pairs.
pub fn xal_bytes_builtin_unary(op: Val) -> Val {
    let __xar_case_k = op;
    if __xar_case_k == sym("strbuf-new") {
        "aStrbufNew"
    } else if __xar_case_k == sym("strbuf-len") {
        "aStrbufLen"
    } else if __xar_case_k == sym("strbuf-to-str") {
        "aStrbufToStr"
    } else if __xar_case_k == sym("bytes-byte") {
        "aBytesByte"
    } else if __xar_case_k == sym("bytes-u32") {
        "aBytesU32"
    } else if __xar_case_k == sym("bytes-u64") {
        "aBytesU64"
    } else if __xar_case_k == sym("u64") {
        "aU64"
    } else if __xar_case_k == sym("u64->i64") {
        "aU64ToI64"
    } else if __xar_case_k == sym("u64-not") {
        "aU64Not"
    } else if __xar_case_k == sym("u64-bswap") {
        "aU64Bswap"
    } else {
        None
    }
}

/// Two-argument word loads and builder appends whose AVal model lives in the bytes prelude chunk.
pub fn xal_bytes_builtin_binary(op: Val) -> Val {
    let __xar_case_k = op;
    if __xar_case_k == sym("bytes-u16-at") {
        "aBytesU16At"
    } else if __xar_case_k == sym("bytes-u32-at") {
        "aBytesU32At"
    } else if __xar_case_k == sym("bytes-u56-at") {
        "aBytesU56At"
    } else if __xar_case_k == sym("bytes-u64-at") {
        "aBytesU64At"
    } else if __xar_case_k == sym("bytes-u16be-at") {
        "aBytesU16BeAt"
    } else if __xar_case_k == sym("bytes-u32be-at") {
        "aBytesU32BeAt"
    } else if __xar_case_k == sym("u8-vec-u16-at") {
        "aU8VecU16At"
    } else if __xar_case_k == sym("u8-vec-u32-at") {
        "aU8VecU32At"
    } else if __xar_case_k == sym("u8-vec-u56-at") {
        "aU8VecU56At"
    } else if __xar_case_k == sym("strbuf-push-byte!") {
        "aStrbufPushByte"
    } else if __xar_case_k == sym("strbuf-push-str!") {
        "aStrbufPushStr"
    } else if __xar_case_k == sym("strbuf-push-u16!") {
        "aStrbufPushU16"
    } else if __xar_case_k == sym("strbuf-push-u32!") {
        "aStrbufPushU32"
    } else if __xar_case_k == sym("strbuf-push-u56!") {
        "aStrbufPushU56"
    } else if __xar_case_k == sym("strbuf-push-u64!") {
        "aStrbufPushU64"
    } else if __xar_case_k == sym("u64+") {
        "aU64Add"
    } else if __xar_case_k == sym("u64-") {
        "aU64Sub"
    } else if __xar_case_k == sym("u64*") {
        "aU64Mul"
    } else if __xar_case_k == sym("u64-mulhi") {
        "aU64MulHi"
    } else if __xar_case_k == sym("u64-div") {
        "aU64Div"
    } else if __xar_case_k == sym("u64-rem") {
        "aU64Rem"
    } else if __xar_case_k == sym("u64-add-carry") {
        "aU64AddCarry"
    } else if __xar_case_k == sym("u64-sub-borrow") {
        "aU64SubBorrow"
    } else if __xar_case_k == sym("u64-and") {
        "aU64And"
    } else if __xar_case_k == sym("u64-or") {
        "aU64Or"
    } else if __xar_case_k == sym("u64-xor") {
        "aU64Xor"
    } else if __xar_case_k == sym("u64-shl") {
        "aU64Shl"
    } else if __xar_case_k == sym("u64-shr") {
        "aU64Shr"
    } else if __xar_case_k == sym("u64-sar") {
        "aU64Sar"
    } else if __xar_case_k == sym("u64-rotl") {
        "aU64Rotl"
    } else if __xar_case_k == sym("u64-rotr") {
        "aU64Rotr"
    } else if __xar_case_k == sym("u64=") {
        "aU64Eq"
    } else if __xar_case_k == sym("u64<") {
        "aU64Lt"
    } else if __xar_case_k == sym("u64<=") {
        "aU64Le"
    } else if __xar_case_k == sym("u64>") {
        "aU64Gt"
    } else if __xar_case_k == sym("u64>=") {
        "aU64Ge"
    } else {
        None
    }
}

/// Three-argument byte/checksum/u8-vec builtins whose AVal model lives in the bytes prelude chunk.
pub fn xal_bytes_builtin_ternary(op: Val) -> Val {
    let __xar_case_k = op;
    if __xar_case_k == sym("adler32-combine") {
        "aAdler32Combine"
    } else if __xar_case_k == sym("u8-vec-set-u16") {
        "aU8VecSetU16"
    } else if __xar_case_k == sym("u8-vec-set-u32") {
        "aU8VecSetU32"
    } else if __xar_case_k == sym("u8-vec-set-u56") {
        "aU8VecSetU56"
    } else {
        None
    }
}

/// Four-argument byte/checksum/u8-vec builtins whose AVal model lives in the bytes prelude chunk.
pub fn xal_bytes_builtin_quaternary(op: Val) -> Val {
    let __xar_case_k = op;
    if __xar_case_k == sym("crc32-ieee-str") {
        "aCrc32IeeeStr"
    } else if __xar_case_k == sym("crc32-ieee-u8-vec") {
        "aCrc32IeeeU8Vec"
    } else if __xar_case_k == sym("adler32-update") {
        "aAdler32Update"
    } else if __xar_case_k == sym("u8-vec-fill") {
        "aU8VecFill"
    } else {
        None
    }
}

/// Five-argument u8-vec copy builtin whose AVal model lives in the bytes prelude chunk.
pub fn xal_bytes_builtin_quinary(op: Val) -> Val {
    let __xar_case_k = op;
    if __xar_case_k == sym("u8-vec-copy") {
        "aU8VecCopy"
    } else {
        None
    }
}

/// Admits the modelled byte builtins to the purity whitelist.
pub fn xal_bytes_builtin_p(op: Val) -> Val {
    (
        (!xal_bytes_builtin_unary(op).is_none()) ||
        (
            (!xal_bytes_builtin_binary(op).is_none()) ||
            (
                (!xal_bytes_builtin_ternary(op).is_none()) ||
                ((!xal_bytes_builtin_quaternary(op).is_none()) || (!xal_bytes_builtin_quinary(op).is_none()))
            )
        )
    )
}

/// Compiler arity of a modelled byte builtin as `(min . max)`, or nil when `op` is not one.
pub fn xal_bytes_builtin_arity(op: Val) -> Val {
    if (!xal_bytes_builtin_unary(op).is_none()) {
        cons(1, 1)
    } else if (!xal_bytes_builtin_binary(op).is_none()) {
        cons(2, 2)
    } else if (!xal_bytes_builtin_ternary(op).is_none()) {
        cons(3, 3)
    } else if (!xal_bytes_builtin_quaternary(op).is_none()) {
        cons(4, 4)
    } else if (!xal_bytes_builtin_quinary(op).is_none()) {
        cons(5, 5)
    } else {
        None
    }
}

/// Core text chunk placed right after the `AVal` declaration: the UTF-8 entry point for source text and the decoder
/// used where a UTF-8 reading is required (extracted code itself always carries literal byte lists).
pub fn xal_emit_prelude_bytes_core() -> String {
    bytes_concat(
        vec![
            "-- Alien strings are byte strings: source text enters as its exact UTF-8 bytes.\n",
            "@[simp] def aUtf8 (s : String) : List UInt8 := s.toUTF8.toList\n",
            "-- A UTF-8 reading of a byte string; none for bytes that are not UTF-8 (their text form stays unmodelled).\n",
            "def aDecodeUtf8 (bs : List UInt8) : Option String := String.fromUTF8? (ByteArray.mk bs.toArray)\n"
        ]
    )
}

/// Byte access, slicing and word loads: little-endian u16/u32/u56/u64 and big-endian u16/u32 at a checked offset.
// local
fn xal_emit_prelude_bytes_loads() -> String {
    bytes_concat(
        vec![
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
    )
}

/// Raw byte constructors and the immutable builder model with the runtime's 2^28-byte cap.
// local
fn xal_emit_prelude_bytes_builders() -> String {
    bytes_concat(
        vec![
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
    )
}

/// Exact Init-only Lean 4 AVal models for IEEE 802.3 CRC-32 and RFC 1950 Adler-32.
// local
fn xal_emit_prelude_bytes_checksums() -> String {
    bytes_concat(
        vec![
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
    )
}

/// Exact Init-only Lean 4 AVal models for u8-vec little-endian word loads/stores, memmove copy, and fill.
// local
fn xal_emit_prelude_u8_word_ops() -> String {
    bytes_concat(
        vec![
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
    )
}

/// Exact Init-only Lean 4 `UInt64` semantics for all 25 native wrapping 64-bit `u64` ALU builtins.
// local
fn xal_emit_prelude_u64_ops() -> String {
    bytes_concat(
        vec![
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
    )
}

/// Bytes prelude chunk emitted after the text chunk: word loads, constructors, builders, checksums, u8-vec, and u64 ops.
pub fn xal_emit_prelude_bytes() -> String {
    bytes_concat(
        vec![
            xal_emit_prelude_bytes_loads(),
            xal_emit_prelude_bytes_builders(),
            xal_emit_prelude_bytes_checksums(),
            xal_emit_prelude_u8_word_ops(),
            xal_emit_prelude_u64_ops()
        ]
    )
}

/// AlienPrelude re-export names declared by the bytes chunks, appended to `xal-emit-prelude-exports`.
pub fn xal_emit_prelude_bytes_exports() -> String {
    concat("aUtf8 aDecodeUtf8 aLeNat aBytesLoad aBytesU16At aBytesU32At aBytesU56At aBytesU64At aBytesU16BeAt ", "aBytesU32BeAt aLeBytes aLowBytes aBytesOfInt aBytesByte aBytesU32 aBytesU64 aStrbufMax aIsStrbuf aStrbufAppend ", "aStrbufNew aStrbufLen aStrbufToStr aStrbufPushByte aStrbufPushWord aStrbufPushU16 aStrbufPushU32 ", "aStrbufPushU56 aStrbufPushU64 aStrbufPushStr ", "aCrc32IeeeBit aCrc32IeeeByte aCrc32IeeeBytes aCrc32IeeeSlice aCrc32IeeeStr aCrc32IeeeU8Vec ", "aAdler32Canon aAdler32Step aAdler32Slice aAdler32Update aAdler32Combine ", "aU8VecLoad aU8VecU16At aU8VecU32At aU8VecU56At aU8VecSetWord aU8VecSetU16 aU8VecSetU32 aU8VecSetU56 ", "aU64Mod aU64OfInt aU64Val aU64 aU64ToI64 aU64Not aU64BswapU aU64Bswap aU64Add aU64Sub aU64Mul aU64MulHi ", "aU64Div aU64Rem aU64AddCarry aU64SubBorrow aU64And aU64Or aU64Xor aU64Shl aU64Shr aU64Sar aU64Rotl aU64Rotr ", "aU64Eq aU64Lt aU64Le aU64Gt aU64Ge ", "aU8VecCopy aU8VecFill")
}

