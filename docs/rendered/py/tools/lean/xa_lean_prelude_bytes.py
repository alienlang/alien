# [Alien pure view (python) | 12 fns, 0 structs | 0 effectful]
from __future__ import annotations
# Alien semantics helpers used below
class _AlSym:  # an Alien symbol: interned by name, so == / is / case compare symbols by name (never equal to a string)
    __slots__ = ("name",)
    def __init__(self, name): self.name = name
    def __repr__(self): return self.name
_al_syms = {}
def sym(s): return _al_syms.setdefault(s, _AlSym(s))
def al_bool(x): return True if x else None  # Alien predicates return True or None (nil)
def al_equal(a, b):  # equal: structural (bool != int, int != float, type-exact dict keys); returns True or None
    if a is b: return True
    if (a is None or a is False) and (b is None or b is False): return True
    if type(a) is not type(b): return None
    if isinstance(a, (list, tuple)): return True if len(a) == len(b) and all(al_equal(x, y) is True for x, y in zip(a, b)) else None
    if isinstance(a, dict):
        if len(a) != len(b): return None
        bm = {(type(bk), bk): (bk, bv) for bk, bv in b.items()}
        for k, v in a.items():
            hit = bm.get((type(k), k))
            if hit is None or al_equal(k, hit[0]) is not True or al_equal(v, hit[1]) is not True: return None
        return True
    if hasattr(a, "__dataclass_fields__"): return True if all(al_equal(getattr(a, f), getattr(b, f)) is True for f in a.__dataclass_fields__) else None
    return True if a == b else None
def al_at(v, i):  # at: string -> byte code; negative i counts from the end (out of range raises as for vec; a list `at` yields nil)
    if v is None: return None
    return v.encode("utf-8", "surrogateescape")[i] if isinstance(v, str) else v[i]
def al_len(v):  # len: strings are byte strings (UTF-8 length), vectors/lists by element count
    return len(v.encode("utf-8", "surrogateescape")) if isinstance(v, str) else len(v)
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
    else:
        return None

# Admits the modelled byte builtins to the purity whitelist.
def xal_bytes_builtin_p(op):
    return (
        al_bool((not (xal_bytes_builtin_unary(op) is None))) or
        al_bool((not (xal_bytes_builtin_binary(op) is None)))
    )

# Compiler arity of a modelled byte builtin as `(min . max)`, or nil when `op` is not one.
def xal_bytes_builtin_arity(op):
    if (not (xal_bytes_builtin_unary(op) is None)):
        return cons(1, 1)
    elif (not (xal_bytes_builtin_binary(op) is None)):
        return cons(2, 2)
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

# Bytes prelude chunk emitted after the text chunk: word loads, constructors and builders.
def xal_emit_prelude_bytes() -> str:
    return (xal_emit_prelude_bytes_loads() + xal_emit_prelude_bytes_builders())

# AlienPrelude re-export names declared by the two bytes chunks, appended to `xal-emit-prelude-exports`.
def xal_emit_prelude_bytes_exports() -> str:
    return ("aUtf8 aDecodeUtf8 aLeNat aBytesLoad aBytesU16At aBytesU32At aBytesU56At aBytesU64At aBytesU16BeAt " + "aBytesU32BeAt aLeBytes aLowBytes aBytesOfInt aBytesByte aBytesU32 aBytesU64 aStrbufMax aIsStrbuf aStrbufAppend " + "aStrbufNew aStrbufLen aStrbufToStr aStrbufPushByte aStrbufPushWord aStrbufPushU16 aStrbufPushU32 " + "aStrbufPushU56 aStrbufPushU64 aStrbufPushStr")

