# [Alien pure view (python) | 18 fns, 0 structs | 0 effectful]
from __future__ import annotations
# Alien semantics helpers used below
class _AlSym:  # an Alien symbol: interned by name, so == / is / case compare symbols by name (never equal to a string)
    __slots__ = ("name",)
    def __init__(self, name): self.name = name
    def __repr__(self): return self.name
_al_syms = {}
def sym(s): return _al_syms.setdefault(s, _AlSym(s))
def al_bool(x): return True if x else None  # Alien predicates return True or None (nil)
def al_equal(a, b):  # equal: structural (bool != int, int != float, NaN != NaN, type-exact dict keys); returns True or None
    if (a is None or a is False) and (b is None or b is False): return True
    if type(a) is not type(b): return None
    if type(a) is float: return True if a == b else None
    if isinstance(a, (list, tuple)): return True if len(a) == len(b) and all(al_equal(x, y) is True for x, y in zip(a, b)) else None
    if isinstance(a, dict):
        if len(a) != len(b): return None
        bm = {(type(bk), bk): (bk, bv) for bk, bv in b.items()}
        for k, v in a.items():
            hit = bm.get((type(k), k))
            if hit is None or al_equal(k, hit[0]) is not True or al_equal(v, hit[1]) is not True: return None
        return True
    if hasattr(a, "__dataclass_fields__"): return True if all(al_equal(getattr(a, f), getattr(b, f)) is True for f in a.__dataclass_fields__) else None
    return True if (a is b or a == b) else None
def al_at(v, i):  # at: string -> byte code; negative i counts from the end (out of range raises as for vec; a list `at` yields nil)
    if v is None: return None
    return v.encode("utf-8", "surrogateescape")[i] if isinstance(v, str) else v[i]
def al_len(v):  # len: nil -> 0, strings are byte strings (UTF-8 length), vectors/lists by element count
    return 0 if v is None else (len(v.encode("utf-8", "surrogateescape")) if isinstance(v, str) else len(v))
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# Emits an Alien string as a Lean `List UInt8` literal of its exact bytes, ascribed so an empty or numeric-only
# list never defaults to `List Nat`.
def xal_lean_bytes(s: str) -> str:
    return ("(" + xal_lean_bytes_pat(s) + " : List UInt8)")

# Emits an Alien string as a bare Lean list pattern of its bytes, for `match` arms and `case` keys.
def xal_lean_bytes_pat(s: str) -> str:
    return ("[" + xal_lean_bytes_loop(s, al_wrap((al_len(s) - 1)), None) + "]")

# Collects the decimal byte values from the last index down so the list is built without a reversal.
# local
def xal_lean_bytes_loop(s: str, i: int, acc: list[str]) -> str:
    if (i < 0):
        return xal_join(acc, ", ")
    else:
        return xal_lean_bytes_loop(s, al_wrap((i - 1)), cons(str(al_at(s, i)), acc))

# Native byte and word builtins with an exact AVal model, keyed by arity: `(name . lean-fn)` pairs.
def xal_bytes_builtin_unary(op):
    __xar_case_k = op
    if al_equal(__xar_case_k, sym("strbuf-new")):
        return "aStrbufNew"
    elif al_equal(__xar_case_k, sym("strbuf-len")):
        return "aStrbufLen"
    elif al_equal(__xar_case_k, sym("strbuf-to-str")):
        return "aStrbufToStr"
    elif al_equal(__xar_case_k, sym("bytes-byte")):
        return "aBytesByte"
    elif al_equal(__xar_case_k, sym("bytes-u32")):
        return "aBytesU32"
    elif al_equal(__xar_case_k, sym("bytes-u64")):
        return "aBytesU64"
    elif al_equal(__xar_case_k, sym("u64")):
        return "aU64"
    elif al_equal(__xar_case_k, sym("u64->i64")):
        return "aU64ToI64"
    elif al_equal(__xar_case_k, sym("u64-not")):
        return "aU64Not"
    elif al_equal(__xar_case_k, sym("u64-bswap")):
        return "aU64Bswap"
    else:
        return None

# Two-argument word loads and builder appends whose AVal model lives in the bytes prelude chunk.
def xal_bytes_builtin_binary(op):
    __xar_case_k = op
    if al_equal(__xar_case_k, sym("bytes-u16-at")):
        return "aBytesU16At"
    elif al_equal(__xar_case_k, sym("bytes-u32-at")):
        return "aBytesU32At"
    elif al_equal(__xar_case_k, sym("bytes-u56-at")):
        return "aBytesU56At"
    elif al_equal(__xar_case_k, sym("bytes-u64-at")):
        return "aBytesU64At"
    elif al_equal(__xar_case_k, sym("bytes-u16be-at")):
        return "aBytesU16BeAt"
    elif al_equal(__xar_case_k, sym("bytes-u32be-at")):
        return "aBytesU32BeAt"
    elif al_equal(__xar_case_k, sym("u8-vec-u16-at")):
        return "aU8VecU16At"
    elif al_equal(__xar_case_k, sym("u8-vec-u32-at")):
        return "aU8VecU32At"
    elif al_equal(__xar_case_k, sym("u8-vec-u56-at")):
        return "aU8VecU56At"
    elif al_equal(__xar_case_k, sym("strbuf-push-byte!")):
        return "aStrbufPushByte"
    elif al_equal(__xar_case_k, sym("strbuf-push-str!")):
        return "aStrbufPushStr"
    elif al_equal(__xar_case_k, sym("strbuf-push-u16!")):
        return "aStrbufPushU16"
    elif al_equal(__xar_case_k, sym("strbuf-push-u32!")):
        return "aStrbufPushU32"
    elif al_equal(__xar_case_k, sym("strbuf-push-u56!")):
        return "aStrbufPushU56"
    elif al_equal(__xar_case_k, sym("strbuf-push-u64!")):
        return "aStrbufPushU64"
    elif al_equal(__xar_case_k, sym("u64+")):
        return "aU64Add"
    elif al_equal(__xar_case_k, sym("u64-")):
        return "aU64Sub"
    elif al_equal(__xar_case_k, sym("u64*")):
        return "aU64Mul"
    elif al_equal(__xar_case_k, sym("u64-mulhi")):
        return "aU64MulHi"
    elif al_equal(__xar_case_k, sym("u64-div")):
        return "aU64Div"
    elif al_equal(__xar_case_k, sym("u64-rem")):
        return "aU64Rem"
    elif al_equal(__xar_case_k, sym("u64-add-carry")):
        return "aU64AddCarry"
    elif al_equal(__xar_case_k, sym("u64-sub-borrow")):
        return "aU64SubBorrow"
    elif al_equal(__xar_case_k, sym("u64-and")):
        return "aU64And"
    elif al_equal(__xar_case_k, sym("u64-or")):
        return "aU64Or"
    elif al_equal(__xar_case_k, sym("u64-xor")):
        return "aU64Xor"
    elif al_equal(__xar_case_k, sym("u64-shl")):
        return "aU64Shl"
    elif al_equal(__xar_case_k, sym("u64-shr")):
        return "aU64Shr"
    elif al_equal(__xar_case_k, sym("u64-sar")):
        return "aU64Sar"
    elif al_equal(__xar_case_k, sym("u64-rotl")):
        return "aU64Rotl"
    elif al_equal(__xar_case_k, sym("u64-rotr")):
        return "aU64Rotr"
    elif al_equal(__xar_case_k, sym("u64=")):
        return "aU64Eq"
    elif al_equal(__xar_case_k, sym("u64<")):
        return "aU64Lt"
    elif al_equal(__xar_case_k, sym("u64<=")):
        return "aU64Le"
    elif al_equal(__xar_case_k, sym("u64>")):
        return "aU64Gt"
    elif al_equal(__xar_case_k, sym("u64>=")):
        return "aU64Ge"
    else:
        return None

# Three-argument byte/checksum/u8-vec builtins whose AVal model lives in the bytes prelude chunk.
def xal_bytes_builtin_ternary(op):
    __xar_case_k = op
    if al_equal(__xar_case_k, sym("adler32-combine")):
        return "aAdler32Combine"
    elif al_equal(__xar_case_k, sym("u8-vec-set-u16")):
        return "aU8VecSetU16"
    elif al_equal(__xar_case_k, sym("u8-vec-set-u32")):
        return "aU8VecSetU32"
    elif al_equal(__xar_case_k, sym("u8-vec-set-u56")):
        return "aU8VecSetU56"
    else:
        return None

# Four-argument byte/checksum/u8-vec builtins whose AVal model lives in the bytes prelude chunk.
def xal_bytes_builtin_quaternary(op):
    __xar_case_k = op
    if al_equal(__xar_case_k, sym("crc32-ieee-str")):
        return "aCrc32IeeeStr"
    elif al_equal(__xar_case_k, sym("crc32-ieee-u8-vec")):
        return "aCrc32IeeeU8Vec"
    elif al_equal(__xar_case_k, sym("adler32-update")):
        return "aAdler32Update"
    elif al_equal(__xar_case_k, sym("u8-vec-fill")):
        return "aU8VecFill"
    else:
        return None

# Five-argument u8-vec copy builtin whose AVal model lives in the bytes prelude chunk.
def xal_bytes_builtin_quinary(op):
    __xar_case_k = op
    if al_equal(__xar_case_k, sym("u8-vec-copy")):
        return "aU8VecCopy"
    else:
        return None

# Admits the modelled byte builtins to the purity whitelist.
def xal_bytes_builtin_p(op):
    return (
        al_bool((not (xal_bytes_builtin_unary(op) is None))) or
        (
            al_bool((not (xal_bytes_builtin_binary(op) is None))) or
            (
                al_bool((not (xal_bytes_builtin_ternary(op) is None))) or
                (
                    al_bool((not (xal_bytes_builtin_quaternary(op) is None))) or
                    al_bool((not (xal_bytes_builtin_quinary(op) is None)))
                )
            )
        )
    )

# Compiler arity of a modelled byte builtin as `(min . max)`, or nil when `op` is not one.
def xal_bytes_builtin_arity(op):
    if (not (xal_bytes_builtin_unary(op) is None)):
        return cons(1, 1)
    elif (not (xal_bytes_builtin_binary(op) is None)):
        return cons(2, 2)
    elif (not (xal_bytes_builtin_ternary(op) is None)):
        return cons(3, 3)
    elif (not (xal_bytes_builtin_quaternary(op) is None)):
        return cons(4, 4)
    elif (not (xal_bytes_builtin_quinary(op) is None)):
        return cons(5, 5)
    else:
        return None

# Core text chunk placed right after the `AVal` declaration: the UTF-8 entry point for source text and the decoder
# used where a UTF-8 reading is required (extracted code itself always carries literal byte lists).
def xal_emit_prelude_bytes_core() -> str:
    return bytes_concat(
        [
            "-- Alien strings are byte strings: source text enters as its exact UTF-8 bytes.\n",
            "@[simp] def aUtf8 (s : String) : List UInt8 := s.toUTF8.toList\n",
            "-- A UTF-8 reading of a byte string; none for bytes that are not UTF-8 (their text form stays unmodelled).\n",
            "def aDecodeUtf8 (bs : List UInt8) : Option String := String.fromUTF8? (ByteArray.mk bs.toArray)\n"
        ]
    )

# Byte access, slicing and word loads: little-endian u16/u32/u56/u64 and big-endian u16/u32 at a checked offset.
# local
def xal_emit_prelude_bytes_loads() -> str:
    return bytes_concat(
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
    )

# Raw byte constructors and the immutable builder model with the runtime's 2^28-byte cap.
# local
def xal_emit_prelude_bytes_builders() -> str:
    return bytes_concat(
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
    )

# Exact Init-only Lean 4 AVal models for IEEE 802.3 CRC-32 and RFC 1950 Adler-32.
# local
def xal_emit_prelude_bytes_checksums() -> str:
    return bytes_concat(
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
    )

# Exact Init-only Lean 4 AVal models for u8-vec little-endian word loads/stores, memmove copy, and fill.
# local
def xal_emit_prelude_u8_word_ops() -> str:
    return bytes_concat(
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
    )

# Exact Init-only Lean 4 `UInt64` semantics for all 25 native wrapping 64-bit `u64` ALU builtins.
# local
def xal_emit_prelude_u64_ops() -> str:
    return bytes_concat(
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
    )

# Bytes prelude chunk emitted after the text chunk: word loads, constructors, builders, checksums, u8-vec, and u64 ops.
def xal_emit_prelude_bytes() -> str:
    return bytes_concat(
        [
            xal_emit_prelude_bytes_loads(),
            xal_emit_prelude_bytes_builders(),
            xal_emit_prelude_bytes_checksums(),
            xal_emit_prelude_u8_word_ops(),
            xal_emit_prelude_u64_ops()
        ]
    )

# AlienPrelude re-export names declared by the bytes chunks, appended to `xal-emit-prelude-exports`.
def xal_emit_prelude_bytes_exports() -> str:
    return ("aUtf8 aDecodeUtf8 aLeNat aBytesLoad aBytesU16At aBytesU32At aBytesU56At aBytesU64At aBytesU16BeAt " + "aBytesU32BeAt aLeBytes aLowBytes aBytesOfInt aBytesByte aBytesU32 aBytesU64 aStrbufMax aIsStrbuf aStrbufAppend " + "aStrbufNew aStrbufLen aStrbufToStr aStrbufPushByte aStrbufPushWord aStrbufPushU16 aStrbufPushU32 " + "aStrbufPushU56 aStrbufPushU64 aStrbufPushStr " + "aCrc32IeeeBit aCrc32IeeeByte aCrc32IeeeBytes aCrc32IeeeSlice aCrc32IeeeStr aCrc32IeeeU8Vec " + "aAdler32Canon aAdler32Step aAdler32Slice aAdler32Update aAdler32Combine " + "aU8VecLoad aU8VecU16At aU8VecU32At aU8VecU56At aU8VecSetWord aU8VecSetU16 aU8VecSetU32 aU8VecSetU56 " + "aU64Mod aU64OfInt aU64Val aU64 aU64ToI64 aU64Not aU64BswapU aU64Bswap aU64Add aU64Sub aU64Mul aU64MulHi " + "aU64Div aU64Rem aU64AddCarry aU64SubBorrow aU64And aU64Or aU64Xor aU64Shl aU64Shr aU64Sar aU64Rotl aU64Rotr " + "aU64Eq aU64Lt aU64Le aU64Gt aU64Ge " + "aU8VecCopy aU8VecFill")

