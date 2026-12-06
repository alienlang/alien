// [Alien pure view (go) | 12 fns, 0 structs | 0 effectful]
package alien

// Alien semantics helpers used below
type AlSym string

type AlPair struct {
	Head any
	Tail any
}

func alSym(s string) AlSym { return AlSym(s) }
func alWrap(x int64) int64 { return (x << 3) >> 3 } // 61-bit fixnum wrap
func alAt(v any, i int64) any {
	switch x := v.(type) {
	case string:
		if i < 0 { i += int64(len(x)) }
		return int64(x[i])
	case []any:
		if i < 0 { i += int64(len(x)) }
		return x[i]
	case []float64:
		if i < 0 { i += int64(len(x)) }
		return x[i]
	case []int64:
		if i < 0 { i += int64(len(x)) }
		return x[i]
	case []float32:
		if i < 0 { i += int64(len(x)) }
		return float64(x[i])
	case []int32:
		if i < 0 { i += int64(len(x)) }
		return int64(x[i])
	case []uint8:
		if i < 0 { i += int64(len(x)) }
		return int64(x[i])
	default:
		return nil
	}
}
func alLen(v any) int64 {
	switch x := v.(type) {
	case string:
		return int64(len(x))
	case []any:
		return int64(len(x))
	case []float64:
		return int64(len(x))
	case []int64:
		return int64(len(x))
	case []float32:
		return int64(len(x))
	case []int32:
		return int64(len(x))
	case []uint8:
		return int64(len(x))
	case map[any]any:
		return int64(len(x))
	default:
		return 0
	}
}
func alStr(x any) string {
	switch v := x.(type) {
	case string:
		return v
	case int64:
		if v == 0 { return "0" }
		neg := v < 0
		var u uint64
		if neg { u = uint64(-v) } else { u = uint64(v) }
		var buf [20]byte
		i := len(buf)
		for u > 0 { i--; buf[i] = byte('0' + u%10); u /= 10 }
		if neg { i--; buf[i] = '-' }
		return string(buf[i:])
	case int:
		return alStr(int64(v))
	case bool:
		if v { return "t" }
		return "nil"
	case nil:
		return "nil"
	default:
		return ""
	}
}
func alCat(parts ...any) string { out := ""; for _, p := range parts { if s, ok := p.(string); ok { out += s } }; return out }
func alCons(h, t any) AlPair { return AlPair{Head: h, Tail: t} }

// Emits an Alien string as a Lean `List UInt8` literal of its exact bytes, ascribed so an empty or numeric-only
// list never defaults to `List Nat`.
func xalLeanBytes(s string) string {
	return alCat("(", xalLeanBytesPat(s), " : List UInt8)")
}

// Emits an Alien string as a bare Lean list pattern of its bytes, for `match` arms and `case` keys.
func xalLeanBytesPat(s string) string {
	return alCat("[", xalLeanBytesLoop(s, alWrap((alLen(s) - 1)), nil), "]")
}

// Collects the decimal byte values from the last index down so the list is built without a reversal.
// local
func xalLeanBytesLoop(s string, i int64, acc []string) string {
	if (i < 0) {
		return xalJoin(acc, ", ")
	} else {
		return xalLeanBytesLoop(s, alWrap((i - 1)), alCons(alStr(alAt(s, i)), acc))
	}
}

// Native byte and word builtins with an exact AVal model, keyed by arity: `(name . lean-fn)` pairs.
func xalBytesBuiltinUnary(op any) any {
	__xar_case_k := op
	switch __xar_case_k {
	case alSym("strbuf-new"):
		return "aStrbufNew"
	case alSym("strbuf-len"):
		return "aStrbufLen"
	case alSym("strbuf-to-str"):
		return "aStrbufToStr"
	case alSym("bytes-byte"):
		return "aBytesByte"
	case alSym("bytes-u32"):
		return "aBytesU32"
	case alSym("bytes-u64"):
		return "aBytesU64"
	default:
		return nil
	}
}

// Two-argument word loads and builder appends whose AVal model lives in the bytes prelude chunk.
func xalBytesBuiltinBinary(op any) any {
	__xar_case_k := op
	switch __xar_case_k {
	case alSym("bytes-u16-at"):
		return "aBytesU16At"
	case alSym("bytes-u32-at"):
		return "aBytesU32At"
	case alSym("bytes-u56-at"):
		return "aBytesU56At"
	case alSym("bytes-u64-at"):
		return "aBytesU64At"
	case alSym("bytes-u16be-at"):
		return "aBytesU16BeAt"
	case alSym("bytes-u32be-at"):
		return "aBytesU32BeAt"
	case alSym("strbuf-push-byte!"):
		return "aStrbufPushByte"
	case alSym("strbuf-push-str!"):
		return "aStrbufPushStr"
	case alSym("strbuf-push-u16!"):
		return "aStrbufPushU16"
	case alSym("strbuf-push-u32!"):
		return "aStrbufPushU32"
	case alSym("strbuf-push-u56!"):
		return "aStrbufPushU56"
	case alSym("strbuf-push-u64!"):
		return "aStrbufPushU64"
	default:
		return nil
	}
}

// Admits the modelled byte builtins to the purity whitelist.
func xalBytesBuiltinP(op any) any {
	return ((!(xalBytesBuiltinUnary(op) == nil)) || (!(xalBytesBuiltinBinary(op) == nil)))
}

// Compiler arity of a modelled byte builtin as `(min . max)`, or nil when `op` is not one.
func xalBytesBuiltinArity(op any) any {
	if (!(xalBytesBuiltinUnary(op) == nil)) {
		return alCons(1, 1)
	} else if (!(xalBytesBuiltinBinary(op) == nil)) {
		return alCons(2, 2)
	} else {
		return nil
	}
}

// Core text chunk placed right after the `AVal` declaration: the UTF-8 entry point for source text and the decoder
// used where a UTF-8 reading is required (extracted code itself always carries literal byte lists).
func xalEmitPreludeBytesCore() string {
	return bytesConcat(
		[]any{
			"-- Alien strings are byte strings: source text enters as its exact UTF-8 bytes.\n",
			"@[simp] def aUtf8 (s : String) : List UInt8 := s.toUTF8.toList\n",
			"-- A UTF-8 reading of a byte string; none for bytes that are not UTF-8 (their text form stays unmodelled).\n",
			"def aDecodeUtf8 (bs : List UInt8) : Option String := String.fromUTF8? (ByteArray.mk bs.toArray)\n",
		},
	)
}

// Byte access, slicing and word loads: little-endian u16/u32/u56/u64 and big-endian u16/u32 at a checked offset.
// local
func xalEmitPreludeBytesLoads() string {
	return bytesConcat(
		[]any{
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
			"@[simp] def aBytesU32BeAt (s o : AVal) : AVal := aBytesLoad 4 true s o\n",
		},
	)
}

// Raw byte constructors and the immutable builder model with the runtime's 2^28-byte cap.
// local
func xalEmitPreludeBytesBuilders() string {
	return bytesConcat(
		[]any{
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
			"  | _ => AVal.err \"not-str\"\n",
		},
	)
}

// Bytes prelude chunk emitted after the text chunk: word loads, constructors and builders.
func xalEmitPreludeBytes() string {
	return alCat(xalEmitPreludeBytesLoads(), xalEmitPreludeBytesBuilders())
}

// AlienPrelude re-export names declared by the two bytes chunks, appended to `xal-emit-prelude-exports`.
func xalEmitPreludeBytesExports() string {
	return alCat("aUtf8 aDecodeUtf8 aLeNat aBytesLoad aBytesU16At aBytesU32At aBytesU56At aBytesU64At aBytesU16BeAt ", "aBytesU32BeAt aLeBytes aLowBytes aBytesOfInt aBytesByte aBytesU32 aBytesU64 aStrbufMax aIsStrbuf aStrbufAppend ", "aStrbufNew aStrbufLen aStrbufToStr aStrbufPushByte aStrbufPushWord aStrbufPushU16 aStrbufPushU32 ", "aStrbufPushU56 aStrbufPushU64 aStrbufPushStr")
}

