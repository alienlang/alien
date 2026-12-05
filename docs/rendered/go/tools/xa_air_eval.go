// [Alien pure view (go) | 475 fns, 0 structs | 33 effectful]
package alien

// Alien semantics helpers used below
type AlSym string

type AlPair struct {
	Head any
	Tail any
}

func alSym(s string) AlSym { return AlSym(s) }
func alTruthy(x any) bool { return x != nil && x != false } // only nil is false (0, "", [] are true)
func alAnd(a any, b func() any) any { if alTruthy(a) { return b() }; return nil }
func alOr(a any, b func() any) any { if alTruthy(a) { return a }; return b() }
func alEq(a, b any) (eq bool) {
	switch a.(type) {
	case []any, map[any]any:
		return false
	}
	defer func() {
		if recover() != nil {
			eq = false
		}
	}()
	return a == b
}
func alEqual(a, b any) bool { // structural equality
	switch x := a.(type) {
	case []any:
		y, ok := b.([]any)
		if !ok || len(x) != len(y) {
			return false
		}
		for i := range x {
			if !alEqual(x[i], y[i]) {
				return false
			}
		}
		return true
	case map[any]any:
		y, ok := b.(map[any]any)
		if !ok || len(x) != len(y) {
			return false
		}
		for k, v := range x {
			yv, exists := y[k]
			if !exists || !alEqual(v, yv) {
				return false
			}
		}
		return true
	default:
		return alEq(a, b)
	}
}
func alDiv(a, b int64) int64 { q := a / b; if a%b != 0 && (a < 0) != (b < 0) { return q - 1 }; return q } // floored
func alMod(a, b int64) int64 { m := a % b; if m != 0 && (m < 0) != (b < 0) { return m + b }; return m } // floored
func alWrap(x int64) int64 { return (x << 3) >> 3 } // 61-bit fixnum wrap
func alShl(a, b int64) int64 { return int64(uint64(a) << (uint(b) & 63)) }
func alShr(a, b int64) int64 { return a >> (uint(b) & 63) }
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
func alVecRef(v any, i int64) any { return alAt(v, i) }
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
func alSub(s any, i, j int64) any {
	switch x := s.(type) {
	case string:
		return x[i:j]
	case []any:
		return x[i:j]
	default:
		return nil
	}
}
func alInt(x any) int64 {
	switch v := x.(type) {
	case int64:
		return v
	case float64:
		return int64(v)
	default:
		return 0
	}
}
func alStr(x any) string { if s, ok := x.(string); ok { return s }; return "" }
func alCat(parts ...any) string { out := ""; for _, p := range parts { if s, ok := p.(string); ok { out += s } }; return out }
func alCons(h, t any) AlPair { return AlPair{Head: h, Tail: t} }
func alHead(x any) any { return x.(AlPair).Head }
func alListHeadOr(xs any, d any) any {
	if xs == nil {
		return d
	}
	switch v := xs.(type) {
	case AlPair:
		return v.Head
	case []any:
		if len(v) == 0 {
			return d
		}
		return v[0]
	default:
		panic("list-head-or: expected list")
	}
}
func alTail(x any) any { return x.(AlPair).Tail }
func alList(xs ...any) []any { return xs }
func alGet(m map[any]any, k any) any { return m[k] }
func alMapGetOr(m any, k any, d any) any {
	mp, ok := m.(map[any]any)
	if !ok {
		panic("map-get-or: expected map")
	}
	if v, found := mp[k]; found {
		return v
	}
	return d
}
func alPut(m any, k, v any) any {
	if mp, ok := m.(map[any]any); ok {
		out := make(map[any]any, len(mp)+1)
		for mk, mv := range mp { out[mk] = mv }
		out[k] = v
		return out
	}
	return m
}
func alHas(m map[any]any, k any) bool { _, ok := m[k]; return ok }
func alDel(m map[any]any, k any) map[any]any {
	out := make(map[any]any, len(m))
	for mk, mv := range m { if mk != k { out[mk] = mv } }
	return out
}
func alApply(fn any, args any) any { _ = args; return fn }
func alBigInt(s string) any { return s } // arbitrary-precision Alien integer
func alQuasiquote(x any) any { return x }
func alUnquote(x any) any { return x }
func alValues(xs ...any) []any { return xs }

// Homogeneous list of strings (formatted tokens, function order, CLI args).
type XaaeStrList = []string

// Homogeneous list of fixnum integers (0..255 byte lists, kind metadata, unpacked float parts).
type XaaeIntList = []int64

// Set of exited/dead arena generation ids (`gen -> bool`).
type XaaeGenSet = map[int64]bool

// Map from virtual addresses to fixnum metadata (arena generation ids or allocation byte sizes).
type XaaeIntMap = map[int64]int64

// Sparse word-addressed virtual memory and Thread Context slot map (`addr/offset -> word/val`).
type XaaeMemMap = map[int64]any

// String-keyed metadata table (blocks, functions, data labels, SSA valtypes, CLI config).
type XaaeStrMap = map[string]any

// Runtime SSA environment mapping string var names and symbol MV-count tags to values.
type XaaeEnvMap = map[any]any

// Stack of active arena frames pairing `(gen-id . owner-frame-id)`.
type XaaeArenaStack = []struct{ Head int64; Tail int64 }

// Explicit tail-recursive formatter stack of `(0 . literal-str)` and `(1 . runtime-val)` entries.
type XaaeFmtStk = []struct{ Head int64; Tail any }

// Parser result pair `(t . value)` on success or `(nil . error-msg)` on failure.
type XaaeParseRes = struct{ Head bool; Tail any }

// Homogeneous list of key-value or element pairs.
type XaaePairList[A any, B any] = []struct{ Head A; Tail B }

// Unary predicate function type.
type XaaePred[A any] = func(A) bool

// Homogeneous list of arbitrary runtime or AST values.
type XaaeAnyList = []any

// Homogeneous flat vector of arbitrary runtime or AST values.
type XaaeAnyVec = []any

// Self-test case outcome #(name passed-p got-str expected-str).
type XaaeStResult = []any

// List of recorded self-test case outcomes.
type XaaeStList = []XaaeStResult

// Minimum signed 61-bit Alien fixnum (-2^60), lower bound for unboxed fixnum arithmetic.
func xaireFxMin() any {
	return -1152921504606846976
}

// Maximum signed 61-bit Alien fixnum (2^60 - 1), upper bound before BigInt promotion.
func xaireFxMax() any {
	return 1152921504606846975
}

// Half-modulus (2^60) used for two's-complement sign folding of 61-bit fixnums.
func xaireFxHalf() any {
	return 1152921504606846976
}

// Full 61-bit wraparound modulus (2^61) for h.fx.* wrapping arithmetic.
func xaireFxMod() any {
	return 2305843009213693952
}

// Signed 64-bit minimum (-2^63), also used as the IEEE-754 f64->i64 overflow/NaN sentinel.
func xaireI64Min() any {
	return -9223372036854775808
}

// Signed 64-bit maximum (2^63 - 1) for AIR-L i64 bounds and overflow checks.
func xaireI64Max() any {
	return 9223372036854775807
}

// Unsigned 64-bit sign-bit threshold (2^63) for two's-complement wrapping and f64 sign bits.
func xaireI64Half() any {
	return alBigInt("9223372036854775808")
}

// Full 64-bit modulus (2^64) for AIR-L unsigned wrapping and high-half multiply scaling.
func xaireU64Mod() any {
	return alBigInt("18446744073709551616")
}

// Full 32-bit modulus (2^32) for splitting 64-bit bitwise ops into fixnum-safe halves.
func xaireU32Mod() any {
	return 4294967296
}

// Checks whether a runtime value is a non-float integer within the signed 61-bit fixnum range.
func xaireFixnumP(v any) bool {
	return (numberp(v) && (v >= -1152921504606846976) && (v <= 1152921504606846975))
}

// Wraps an arbitrary integer into signed 61-bit two's-complement range for h.fx.* ops.
func xaireFxWrap(n any) any {
	r := alMod(n, xaireFxMod())
	if (r >= xaireFxHalf()) {
		return (r - xaireFxMod())
	} else {
		return r
	}
}

// Host fixnums fit in signed i64. Keep the original modulo path for boxed integers.
func xaireI64Wrap(n any) any {
	if alTruthy(xaireFixnumP(n)) {
		return n
	} else {
		r := alMod(n, xaireU64Mod())
		if (r >= xaireI64Half()) {
			return (r - xaireU64Mod())
		} else {
			return r
		}
	}
}

// Tail-recursive accumulator for computing 2^k in chunked 16/4/1-bit steps.
func xairePow2Loop(k any, acc any) any {
	if (k <= 0) {
		return acc
	} else if (k >= 16) {
		return xairePow2Loop((k - 16), (acc * 65536))
	} else if (k >= 4) {
		return xairePow2Loop((k - 4), (acc * 16))
	} else {
		return xairePow2Loop((k - 1), (acc * 2))
	}
}

// Computes exact integer 2^k (clamping non-positive exponents to 1) for bit-width masks and shifts.
func xairePow2(k any) any {
	if (k <= 0) {
		return 1
	} else {
		return xairePow2Loop(k, 1)
	}
}

// Maps an AIR scalar type name to its bit width (1..64) for integer wrapping and sign/zero extension.
func xaireTypeBits(ty any) int64 {
	if alEqual(ty, "i8") {
		return 8
	} else if alEqual(ty, "i16") {
		return 16
	} else if alEqual(ty, "i32") {
		return 32
	} else if alEqual(ty, "i64") {
		return 64
	} else if alEqual(ty, "f32") {
		return 32
	} else if alEqual(ty, "f64") {
		return 64
	} else if alEqual(ty, "ptr") {
		return 64
	} else if alEqual(ty, "val") {
		return 64
	} else if alEqual(ty, "b1") {
		return 1
	} else {
		return 64
	}
}

// Computes byte size of an AIR scalar or SIMD vector type for memory alignment and stride calculations.
func xaireTypeBytes(ty any) int64 {
	if stringp(ty) {
		if alEqual(ty, "i8") {
			return 1
		} else if alEqual(ty, "i16") {
			return 2
		} else if alEqual(ty, "i32") {
			return 4
		} else if alEqual(ty, "f32") {
			return 4
		} else if alEqual(ty, "b1") {
			return 1
		} else if (alEqual(ty, "i64") || alEqual(ty, "f64") || alEqual(ty, "ptr") || alEqual(ty, "val")) {
			return 8
		} else {
			return 8
		}
	} else if (pairp(ty) && alEqual(alHead(ty), alSym("vec"))) {
		return (xaireTypeBytes(nth(1, ty)) * nth(2, ty))
	} else {
		return 8
	}
}

// Wraps an integer into signed two's-complement range for an arbitrary AIR integer bit width.
func xaireIntWrap(n any, w any) any {
	if (w == 64) {
		return xaireI64Wrap(n)
	} else {
		m := xairePow2(w)
		h := xairePow2((w - 1))
		r := alMod(n, m)
		if (r >= h) {
			return (r - m)
		} else {
			return r
		}
	}
}

// Masks an integer into unsigned [0, 2^w) range for bitwise, shift, and unsigned AIR-L operations.
func xaireUwrap(n any, w any) any {
	if (w == 64) {
		return alMod(n, xaireU64Mod())
	} else {
		return alMod(n, xairePow2(w))
	}
}

// Splits 64-bit values into 32-bit halves so bitwise AND/OR/XOR stay within 61-bit host fixnums.
func xaireU64Binop(a any, b any, kind any) any {
	ua := xaireUwrap(a, 64)
	ub := xaireUwrap(b, 64)
	m := xaireU32Mod()
	alo := alMod(ua, m)
	ahi := alDiv(ua, m)
	blo := alMod(ub, m)
	bhi := alDiv(ub, m)
	rlo := func() any {
		__xar_case_k := kind
		switch __xar_case_k {
		case 0:
			return (alo & blo)
		case 1:
			return (alo | blo)
		default:
			return (alo ^ blo)
		}
	}()
	rhi := func() any {
		__xar_case_k := kind
		switch __xar_case_k {
		case 0:
			return (ahi & bhi)
		case 1:
			return (ahi | bhi)
		default:
			return (ahi ^ bhi)
		}
	}()
	return ((rhi * m) + rlo)
}

// Exact 64-bit unsigned bitwise AND implemented via 32-bit fixnum half-words.
func xaireU64And(a any, b any) any {
	return xaireU64Binop(a, b, 0)
}

// Exact 64-bit unsigned bitwise OR implemented via 32-bit fixnum half-words.
func xaireU64Or(a any, b any) any {
	return xaireU64Binop(a, b, 1)
}

// Exact 64-bit unsigned bitwise XOR implemented via 32-bit fixnum half-words.
func xaireU64Xor(a any, b any) any {
	return xaireU64Binop(a, b, 2)
}

// Computes width-masked bitwise complement by subtracting from 2^w - 1.
func xaireU64Not(a any, w any) any {
	u := xaireUwrap(a, w)
	m := func() any { if (w == 64) { return xaireU64Mod() }; return xairePow2(w) }()
	return ((m - 1) - u)
}

// Tail-recursive bit-counting loop over an unsigned integer for l.popcnt.
func xairePopcntLoop(u any, acc any) any {
	if (u <= 0) {
		return acc
	} else {
		return xairePopcntLoop(alDiv(u, 2), (acc + alMod(u, 2)))
	}
}

// Counts set bits in a width-masked integer for the AIR-L l.popcnt instruction.
func xairePopcnt(a any, w any) any {
	return xairePopcntLoop(xaireUwrap(a, w), 0)
}

// Tail-recursive bit-length counter used by l.clz and dyadic float normalization.
func xaireBitlenLoop(u any, acc any) any {
	if (u <= 0) {
		return acc
	} else {
		return xaireBitlenLoop(alDiv(u, 2), (acc + 1))
	}
}

// Counts leading zeros in a 64-bit unsigned value, returning 64 for zero per AIR-L l.clz.
func xaireClz64(a any) any {
	u := xaireUwrap(a, 64)
	if (u == 0) {
		return 64
	} else {
		return (64 - xaireBitlenLoop(u, 0))
	}
}

// Tail-recursive trailing-zero counter that halts at the lowest set bit.
func xaireCtzLoop(u any, acc any) any {
	if ((u <= 0) || (alMod(u, 2) == 1)) {
		return acc
	} else {
		return xaireCtzLoop(alDiv(u, 2), (acc + 1))
	}
}

// Counts trailing zeros in a 64-bit unsigned value, returning 64 for zero per AIR-L l.ctz.
func xaireCtz64(a any) any {
	u := xaireUwrap(a, 64)
	if (u == 0) {
		return 64
	} else {
		return xaireCtzLoop(u, 0)
	}
}

// Tail-recursive byte-reversal loop shifting one octet per step for l.bswap.
func xaireBswapLoop(u any, nbytes any, acc any) any {
	if (nbytes <= 0) {
		return acc
	} else {
		return xaireBswapLoop(alDiv(u, 256), (nbytes - 1), ((acc * 256) + alMod(u, 256)))
	}
}

// Reverses byte order of a w-bit integer and re-wraps as signed for AIR-L l.bswap.
func xaireBswap(a any, w any) any {
	nb := alDiv(w, 8)
	return xaireIntWrap(xaireBswapLoop(xaireUwrap(a, w), nb, 0), w)
}

// Performs 32-bit right rotation modulo 32, wrapping signed only when the destination width is i32.
func xaireRotr32(a any, k any, w any) any {
	u := xaireUwrap(a, 32)
	r := alMod(k, 32)
	res := func() any {
		if (r == 0) {
			return u
		} else {
			p := xairePow2(r)
			p2 := xairePow2((32 - r))
			lo := alMod(u, p)
			hi := alDiv(u, p)
			return ((lo * p2) + hi)
		}
	}()
	if (w == 32) {
		return xaireIntWrap(res, 32)
	} else {
		return res
	}
}

// Truncated-toward-zero integer division matching x86-64 IDIV/AIR-L l.sdiv semantics.
func xaireTruncDiv(a any, b any) any {
	neg := (!(alEqual((a < 0), (b < 0))))
	aa := func() any { if (a < 0) { return (0 - a) }; return a }()
	bb := func() any { if (b < 0) { return (0 - b) }; return b }()
	q := alDiv(aa, bb)
	if alTruthy(neg) {
		return (0 - q)
	} else {
		return q
	}
}

// Truncated-toward-zero integer remainder whose sign matches the dividend for AIR-L l.srem.
func xaireTruncRem(a any, b any) any {
	return (a - (xaireTruncDiv(a, b) * b))
}

// Tail-recursive counter for computing proper-list length without host stack growth.
func xaireListLenLoop[A any](xs []A, n int64) int64 {
	if (xs == nil) {
		return n
	} else {
		return xaireListLenLoop(alTail(xs), alWrap((n + 1)))
	}
}

// Computes the length of a proper list in O(n) tail-recursively.
func xaireListLen[A any](xs []A) int64 {
	return xaireListLenLoop(xs, 0)
}

// Verifies that a host value is a nil-terminated proper list (rejecting dotted pairs).
func xaireProperListP(xs any) bool {
	if (xs == nil) {
		return true
	} else if pairp(xs) {
		return xaireProperListP(alTail(xs))
	} else {
		return nil
	}
}

// Tail-recursively reverses a prefix list onto a tail list.
func xaireRevAppend[A any](rxs []A, tail []A) []A {
	if (rxs == nil) {
		return tail
	} else {
		return xaireRevAppend(alTail(rxs), alCons(alHead(rxs), tail))
	}
}

// Tail-recursive list concatenation built on reverse and xaire-rev-append.
func xaireAppend[A any](xs []A, ys []A) []A {
	return xaireRevAppend(reverse(xs), ys)
}

// Tail-recursive loop rebuilding a list with one indexed element replaced.
func xaireListSetLoop[A any](xs []A, idx int64, v A, i int64, acc []A) []A {
	if (xs == nil) {
		return reverse(acc)
	} else {
		return xaireListSetLoop(
			alTail(xs),
			idx,
			v,
			(i + 1),
			alCons(func() any { if (i == idx) { return v }; return alHead(xs) }(), acc),
		)
	}
}

// Functional indexed update for struct field lists without mutating host state.
func xaireListSet[A any](xs []A, idx int64, v A) []A {
	return xaireListSetLoop(xs, idx, v, 0, nil)
}

// Tail-recursively checks whether every element of a list satisfies an effect-polymorphic unary predicate.
// !caps: !e
func xaireListEvery[A any](pred func(A) bool, xs []A) bool {
	if (xs == nil) {
		return true
	} else if alTruthy(pred(alHead(xs))) {
		return xaireListEvery(pred, alTail(xs))
	} else {
		return nil
	}
}

// Tail-recursively maps an effect-polymorphic unary function over a list, preserving element order.
// !caps: !e
func xaireListMapLoop[A any, B any](f func(A) B, xs []A, acc []B) []B {
	if (xs == nil) {
		return reverse(acc)
	} else {
		return xaireListMapLoop(f, alTail(xs), alCons(f(alHead(xs)), acc))
	}
}

// Tail-recursive loop interspersing single spaces between string fragments.
func xaireJoinSpLoop(xs XaaeStrList, acc XaaeStrList) string {
	if (xs == nil) {
		return bytesConcat(reverse(acc))
	} else {
		nxt := alTail(xs)
		if (nxt == nil) {
			return bytesConcat(reverse(alCons(alHead(xs), acc)))
		} else {
			return xaireJoinSpLoop(nxt, alCons(" ", alCons(alHead(xs), acc)))
		}
	}
}

// Joins a list of formatted strings with spaces for multi-value and trap output.
func xaireJoinSp(xs XaaeStrList) string {
	if (xs == nil) {
		return ""
	} else {
		return xaireJoinSpLoop(xs, nil)
	}
}

// Decodes an ASCII hex digit code point to 0..15, returning -1 on invalid characters.
func xaireHexVal(cc int64) int64 {
	if ((cc >= 48) && (cc <= 57)) {
		return alWrap((cc - 48))
	} else if ((cc >= 97) && (cc <= 102)) {
		return alWrap((cc - 87))
	} else if ((cc >= 65) && (cc <= 70)) {
		return alWrap((cc - 55))
	} else {
		return -1
	}
}

// Tail-recursive hex accumulator returning nil if any character is non-hexadecimal.
func xaireParseHexLoop(s string, i int64, n int64, acc any) any {
	if (i >= n) {
		return acc
	} else {
		d := xaireHexVal(alAt(s, i))
		if (d < 0) {
			return nil
		} else {
			return xaireParseHexLoop(s, alWrap((i + 1)), n, ((acc * 16) + d))
		}
	}
}

// Parses an unsigned hexadecimal string for #x... IEEE-754 bit-pattern float literals.
func xaireParseHex(s string) any {
	n := alLen(s)
	if (n == 0) {
		return nil
	} else {
		return xaireParseHexLoop(s, 0, n, 0)
	}
}

// Checks that every character in a string slice is an ASCII decimal digit.
func xaireAllDigitsP(s string, i int64, n int64) bool {
	if (i >= n) {
		return true
	} else {
		cc := alAt(s, i)
		if ((cc >= 48) && (cc <= 57)) {
			return xaireAllDigitsP(s, alWrap((i + 1)), n)
		} else {
			panic("non-exhaustive")
		}
	}
}

// Safely parses an optional-sign decimal integer string (e.g., --fuel), returning nil on invalid text.
func xaireParseIntStr(s string) any {
	n := alLen(s)
	if (n == 0) {
		return nil
	} else if ((n > 1) && (alAt(s, 0) == 45) && alTruthy(xaireAllDigitsP(s, 1, n))) {
		return alInt(s)
	} else if alTruthy(xaireAllDigitsP(s, 0, n)) {
		return alInt(s)
	} else {
		return nil
	}
}

// Converts a nibble 0..15 to its lowercase ASCII hexadecimal single-byte string.
func xaireHexDigitCh(d int64) string {
	if (d < 10) {
		return bytesByte(alWrap((48 + d)))
	} else {
		return bytesByte(alWrap((87 + d)))
	}
}

// Tail-recursive unsigned integer to lowercase hex digit accumulator.
func xaireToHexLoop(u any, acc XaaeStrList) string {
	if (u == 0) {
		if (acc == nil) {
			return "0"
		} else {
			return bytesConcat(acc)
		}
	} else {
		return xaireToHexLoop(alDiv(u, 16), alCons(xaireHexDigitCh(alMod(u, 16)), acc))
	}
}

// Formats a 64-bit unsigned address or value in lowercase hexadecimal for diagnostics and ptr printing.
func xaireToHex(u any) string {
	return xaireToHexLoop(xaireUwrap(u, 64), nil)
}

// Normalizes an AIR symbol or string token to a non-empty identifier string (lowercasing strings).
func xaireIdentStr(x any) *string {
	if symbolp(x) {
		s := symbolToString(x)
		if (alLen(s) > 0) {
			return s
		} else {
			panic("non-exhaustive")
		}
	} else if stringp(x) {
		if (alLen(x) > 0) {
			return stringDowncase(x)
		} else {
			panic("non-exhaustive")
		}
	} else {
		return nil
	}
}

// Extracts a valid AIR SSA variable or parameter identifier, rejecting the reserved boolean symbol t.
func xaireValIdentStr(x any) *string {
	s := xaireIdentStr(x)
	if ((s == nil) || alEqual(s, "t")) {
		return nil
	} else {
		return s
	}
}

// Converts a host list to a host vector, handling the empty-list case cleanly.
func xaireListToVec[A any](xs []A) []A {
	if (xs == nil) {
		return []any{}
	} else {
		return alApply(vec, xs)
	}
}

// Tail-recursive reverse-index traversal converting a host vector into a list.
func xaireVecToListLoop[A any](v []A, i int64, acc []A) []A {
	if (i < 0) {
		return acc
	} else {
		return xaireVecToListLoop(v, alWrap((i - 1)), alCons(alVecRef(v, i), acc))
	}
}

// Materializes a host vector's elements as a list for uniform traversal and formatting.
func xaireVecToList[A any](v []A) []A {
	return xaireVecToListLoop(v, alWrap((alLen(v) - 1)), nil)
}

// Constant f64 value 2^64 used to accelerate large-exponent ldexp scaling.
func xaireF64Two64() float64 {
	return (f64(4294967296) * f64(4294967296))
}

// Constructs IEEE-754 negative zero (-0.0) to preserve signed-zero rounding rules.
func xaireF64NegZero() float64 {
	return (f64(0) * f64(-1))
}

// Constructs a canonical IEEE-754 quiet NaN via 0.0 / 0.0.
func xaireF64Nan() float64 {
	return (f64(0) / f64(0))
}

// Constructs IEEE-754 positive infinity (+inf).
func xaireF64Inf() float64 {
	return f64("inf")
}

// Constructs IEEE-754 negative infinity (-inf).
func xaireF64Ninf() float64 {
	return f64("-inf")
}

// Tests IEEE-754 NaN via reflexivity failure (x != x).
func xaireF64NanP(x float64) bool {
	return (!(x == x))
}

// Distinguishes -0.0 from +0.0 using the sign of 1.0 / x.
func xaireF64NegZeroP(x float64) bool {
	return ((x == f64(0)) && ((f64(1) / x) < f64(0)))
}

// Tail-recursive power-of-two scaling (x * 2^k) in 64-bit and 1-bit steps without libm.
func xaireF64Ldexp(x float64, k int64) float64 {
	if (k == 0) {
		return x
	} else if (k >= 64) {
		return xaireF64Ldexp((x * xaireF64Two64()), (k - 64))
	} else if (k >= 1) {
		return xaireF64Ldexp((x * f64(2)), (k - 1))
	} else if (k <= -64) {
		return xaireF64Ldexp((x / xaireF64Two64()), (k + 64))
	} else {
		return xaireF64Ldexp((x / f64(2)), (k + 1))
	}
}

// Decodes a raw 64-bit IEEE-754 bit pattern (normals, subnormals, inf, NaN, -0.0) into an f64.
func xaireBitsToF64(u64 any) float64 {
	u := xaireUwrap(u64, 64)
	sign := alDiv(u, xaireI64Half())
	rem1 := alMod(u, xaireI64Half())
	p52 := 4503599627370496
	exp := alDiv(rem1, p52)
	frac := alMod(rem1, p52)
	mag := func() any {
		if (exp == 2047) {
			if (frac == 0) {
				return xaireF64Inf()
			} else {
				return xaireF64Nan()
			}
		} else if (exp == 0) {
			if (frac == 0) {
				return f64(0)
			} else {
				return xaireF64Ldexp(f64(frac), -1074)
			}
		} else {
			return xaireF64Ldexp(f64((p52 + frac)), (exp - 1075))
		}
	}()
	if alTruthy(xaireF64NanP(mag)) {
		return mag
	} else if (sign == 1) {
		return (mag * f64(-1))
	} else {
		return mag
	}
}

// Normalizes a positive f64 into [2^52, 2^53) while tracking its biased IEEE-754 exponent.
func xaireF64ScaleStep(ax float64, e int64, lo float64, hi float64) struct{ Head float64; Tail int64 } {
	if (ax < lo) {
		return xaireF64ScaleStep((ax * f64(2)), (e - 1), lo, hi)
	} else if (!(ax < hi)) {
		return xaireF64ScaleStep((ax / f64(2)), (e + 1), lo, hi)
	} else {
		return alCons(ax, e)
	}
}

// Encodes an f64 into its exact 64-bit IEEE-754 bit pattern (canonical qNaN for NaN, preserving -0.0).
func xaireF64ToBits(x float64) any {
	if alTruthy(xaireF64NanP(x)) {
		return 9221120237041090560
	} else if (x == xaireF64Inf()) {
		return 9218868437227405312
	} else if (x == xaireF64Ninf()) {
		return alBigInt("18442240474082181120")
	} else if (x == f64(0)) {
		if alTruthy(xaireF64NegZeroP(x)) {
			return xaireI64Half()
		} else {
			return 0
		}
	} else {
		sign := func() any { if (x < f64(0)) { return 1 }; return 0 }()
		ax := func() any { if (sign == 1) { return (x * f64(-1)) }; return x }()
		p52 := 4503599627370496
		minNorm := xaireF64Ldexp(f64(1), -1022)
		signBit := (sign * xaireI64Half())
		if (ax < minNorm) {
			frac := f64ToInt(xaireF64Ldexp(ax, 1074))
			return (signBit + frac)
		} else {
			lo := f64(p52)
			hi := f64((p52 * 2))
			sc := xaireF64ScaleStep(ax, 1075, lo, hi)
			mant := f64ToInt(alHead(sc))
			exp := alTail(sc)
			frac := (mant - p52)
			return (signBit + ((exp * p52) + frac))
		}
	}
}

// Decodes a 32-bit IEEE-754 binary32 bit pattern into an exact f64 representation.
func xaireBits32ToF64(u32 any) float64 {
	u := xaireUwrap(u32, 32)
	p31 := 2147483648
	p23 := 8388608
	sign := alDiv(u, p31)
	rem1 := alMod(u, p31)
	exp := alDiv(rem1, p23)
	frac := alMod(rem1, p23)
	mag := func() any {
		if (exp == 255) {
			if (frac == 0) {
				return xaireF64Inf()
			} else {
				return xaireF64Nan()
			}
		} else if (exp == 0) {
			if (frac == 0) {
				return f64(0)
			} else {
				return xaireF64Ldexp(f64(frac), -149)
			}
		} else {
			return xaireF64Ldexp(f64((p23 + frac)), (exp - 150))
		}
	}()
	if alTruthy(xaireF64NanP(mag)) {
		return mag
	} else if (sign == 1) {
		return (mag * f64(-1))
	} else {
		return mag
	}
}

// Rounds an f64 to IEEE-754 binary32 bits using exact round-to-nearest-even across normal and subnormal ranges.
func xaireF64ToBits32(x float64) int64 {
	if alTruthy(xaireF64NanP(x)) {
		return 2143289344
	} else if (x == xaireF64Inf()) {
		return 2139095040
	} else if (x == xaireF64Ninf()) {
		return 4286578688
	} else if (x == f64(0)) {
		if alTruthy(xaireF64NegZeroP(x)) {
			return 2147483648
		} else {
			return 0
		}
	} else {
		u64 := xaireF64ToBits(x)
		p52 := 4503599627370496
		sign := alDiv(u64, xaireI64Half())
		rem1 := alMod(u64, xaireI64Half())
		exp64 := alDiv(rem1, p52)
		frac64 := alMod(rem1, p52)
		mant53 := (p52 + frac64)
		e64 := (exp64 - 1075)
		sb32 := (sign * 2147483648)
		if (e64 <= -203) {
			return sb32
		} else {
			shift := (-126 - (e64 + 52))
			totalR := func() any { if (shift > 0) { return (29 + shift) }; return 29 }()
			den := xairePow2(totalR)
			q := alDiv(mant53, den)
			rem := alMod(mant53, den)
			half := alDiv(den, 2)
			up := ((rem > half) || ((rem == half) && (alMod(q, 2) == 1)))
			q1 := func() any { if alTruthy(up) { return (q + 1) }; return q }()
			if (shift > 0) {
				if (q1 >= 8388608) {
					return (sb32 + 8388608)
				} else {
					return (sb32 + q1)
				}
			} else {
				exp32 := ((exp64 - 896) + func() any { if (q1 >= 16777216) { return 1 }; return 0 }())
				q2 := func() any { if (q1 >= 16777216) { return alDiv(q1, 2) }; return q1 }()
				if (exp32 >= 255) {
					return (sb32 + 2139095040)
				} else {
					return (sb32 + ((exp32 * 8388608) + (q2 - 8388608)))
				}
			}
		}
	}
}

// Rounds an f64 value to single-precision binary32 semantics via binary32 bit round-trip.
func xaireRoundF32(x float64) float64 {
	return xaireBits32ToF64(xaireF64ToBits32(x))
}

// Implements AIR-L l.cvt.i64.f64 truncating toward zero and returning INT64_MIN on NaN, inf, or |x| >= 2^63.
func xaireCvtF64ToI64(x float64) any {
	u := xaireF64ToBits(x)
	p52 := 4503599627370496
	sign := alDiv(u, xaireI64Half())
	rem1 := alMod(u, xaireI64Half())
	exp := alDiv(rem1, p52)
	frac := alMod(rem1, p52)
	if (exp == 2047) {
		return xaireI64Min()
	} else if (exp < 1023) {
		return 0
	} else {
		ub := (exp - 1023)
		if (ub >= 63) {
			return xaireI64Min()
		} else {
			m := (p52 + frac)
			mag := func() any { if (ub >= 52) { return (m * xairePow2((ub - 52))) }; return alDiv(m, xairePow2((52 - ub))) }()
			if (sign == 1) {
				return (0 - mag)
			} else {
				return mag
			}
		}
	}
}

// Rounds an exact arbitrary-precision dyadic integer (sign, mag * 2^exp) to binary64 round-to-nearest-even.
func xaireRoundDyadicF64(mag any, exp int64, sign int64) float64 {
	if (mag == 0) {
		if (sign == 1) {
			return xaireF64NegZero()
		} else {
			return f64(0)
		}
	} else {
		bl := xaireBitlenLoop(mag, 0)
		sh := (bl - 53)
		eTop := (exp + (bl - 1))
		if (eTop > 1023) {
			if (sign == 1) {
				return xaireF64Ninf()
			} else {
				return xaireF64Inf()
			}
		} else if (eTop < -1075) {
			if (sign == 1) {
				return xaireF64NegZero()
			} else {
				return f64(0)
			}
		} else {
			sh1 := func() any { if (eTop < -1022) { return (-1074 - exp) }; return sh }()
			mant := func() any {
				if (sh1 <= 0) {
					return (mag * xairePow2((0 - sh1)))
				} else {
					d := xairePow2(sh1)
					q := alDiv(mag, d)
					rem := alMod(mag, d)
					half := alDiv(d, 2)
					up := ((rem > half) || ((rem == half) && (alMod(q, 2) == 1)))
					if alTruthy(up) {
						return (q + 1)
					} else {
						return q
					}
				}
			}()
			exp1 := (exp + sh1)
			p52 := 4503599627370496
			p53 := 9007199254740992
			normMant := func() any { if (mant >= p53) { return alDiv(mant, 2) }; return mant }()
			normExp := func() any { if (mant >= p53) { return (exp1 + 1) }; return exp1 }()
			topE := (normExp + 52)
			if (topE > 1023) {
				if (sign == 1) {
					return xaireF64Ninf()
				} else {
					return xaireF64Inf()
				}
			} else if (normMant < p52) {
				return xaireBitsToF64(((sign * xaireI64Half()) + normMant))
			} else {
				biased := (topE + 1023)
				return xaireBitsToF64(((sign * xaireI64Half()) + ((biased * p52) + (normMant - p52))))
			}
		}
	}
}

// Rounds an exact arbitrary-precision dyadic integer (sign, mag * 2^exp) directly to binary32 without double rounding.
func xaireRoundDyadicF32(mag any, exp int64, sign int64) float64 {
	if (mag == 0) {
		if (sign == 1) {
			return xaireF64NegZero()
		} else {
			return f64(0)
		}
	} else {
		bl := xaireBitlenLoop(mag, 0)
		sh := (bl - 24)
		eTop := (exp + (bl - 1))
		if (eTop > 127) {
			if (sign == 1) {
				return xaireF64Ninf()
			} else {
				return xaireF64Inf()
			}
		} else if (eTop < -150) {
			if (sign == 1) {
				return xaireF64NegZero()
			} else {
				return f64(0)
			}
		} else {
			sh1 := func() any { if (eTop < -126) { return (-149 - exp) }; return sh }()
			mant := func() any {
				if (sh1 <= 0) {
					return (mag * xairePow2((0 - sh1)))
				} else {
					d := xairePow2(sh1)
					q := alDiv(mag, d)
					rem := alMod(mag, d)
					half := alDiv(d, 2)
					up := ((rem > half) || ((rem == half) && (alMod(q, 2) == 1)))
					if alTruthy(up) {
						return (q + 1)
					} else {
						return q
					}
				}
			}()
			exp1 := (exp + sh1)
			p23 := 8388608
			p24 := 16777216
			normMant := func() any { if (mant >= p24) { return alDiv(mant, 2) }; return mant }()
			normExp := func() any { if (mant >= p24) { return (exp1 + 1) }; return exp1 }()
			topE := (normExp + 23)
			if (topE > 127) {
				if (sign == 1) {
					return xaireF64Ninf()
				} else {
					return xaireF64Inf()
				}
			} else if (normMant < p23) {
				return xaireBits32ToF64(((sign * 2147483648) + normMant))
			} else {
				biased := (topE + 127)
				return xaireBits32ToF64(((sign * 2147483648) + ((biased * p23) + (normMant - p23))))
			}
		}
	}
}

// Unpacks a finite f64 into exact integer components (list sign significand exponent) for software FMA.
func xaireF64UnpackFin(x float64) XaaeIntList {
	u := xaireF64ToBits(x)
	p52 := 4503599627370496
	sign := alDiv(u, xaireI64Half())
	rem1 := alMod(u, xaireI64Half())
	exp := alDiv(rem1, p52)
	frac := alMod(rem1, p52)
	if ((exp == 0) && (frac == 0)) {
		return []any{sign, 0, 0}
	} else if (exp == 0) {
		return []any{sign, frac, -1074}
	} else {
		return []any{sign, (p52 + frac), (exp - 1075)}
	}
}

// Computes single-rounding IEEE-754 fused multiply-add (a*b + c) for f64/f32 using exact BigInt arithmetic and sticky bits.
func xaireFmaCore(a float64, b float64, c float64, isF32 bool) float64 {
	if (alTruthy(xaireF64NanP(a)) || alTruthy(xaireF64NanP(b)) || alTruthy(xaireF64NanP(c))) {
		return xaireF64Nan()
	} else if ((a == xaireF64Inf()) || (a == xaireF64Ninf()) || (b == xaireF64Inf()) || (b == xaireF64Ninf())) {
		if ((a == f64(0)) || (b == f64(0))) {
			return xaireF64Nan()
		} else {
			p := (a * b)
			pneg := (p < f64(0))
			if ((c == xaireF64Inf()) && alTruthy(pneg)) {
				return xaireF64Nan()
			} else if ((c == xaireF64Ninf()) && (!alTruthy(pneg))) {
				return xaireF64Nan()
			} else {
				return p
			}
		}
	} else if ((c == xaireF64Inf()) || (c == xaireF64Ninf())) {
		return c
	} else {
		ua := xaireF64UnpackFin(a)
		ub := xaireF64UnpackFin(b)
		uc := xaireF64UnpackFin(c)
		sa := nth(0, ua)
		ma := nth(1, ua)
		ea := nth(2, ua)
		sb := nth(0, ub)
		mb := nth(1, ub)
		eb := nth(2, ub)
		sc := nth(0, uc)
		mc := nth(1, uc)
		ec := nth(2, uc)
		psign := func() any { if (sa == sb) { return 0 }; return 1 }()
		pmag := (ma * mb)
		pexp := (ea + eb)
		if ((pmag == 0) && (mc == 0)) {
			if ((psign == 1) && (sc == 1)) {
				return xaireF64NegZero()
			} else {
				return f64(0)
			}
		} else if (pmag == 0) {
			if alTruthy(isF32) {
				return xaireRoundF32(c)
			} else {
				return c
			}
		} else if (mc == 0) {
			if alTruthy(isF32) {
				return xaireRoundDyadicF32(pmag, pexp, psign)
			} else {
				return xaireRoundDyadicF64(pmag, pexp, psign)
			}
		} else {
			pSigned := func() any { if (psign == 1) { return (0 - pmag) }; return pmag }()
			cSigned := func() any { if (sc == 1) { return (0 - mc) }; return mc }()
			diff := (pexp - ec)
			if (diff > 120) {
				sh := (diff - 120)
				d := xairePow2(sh)
				cHi := xaireTruncDiv(cSigned, d)
				cStk := func() any {
					if (alMod(cSigned, d) == 0) {
						return 0
					} else if (cSigned < 0) {
						return -1
					} else {
						return 1
					}
				}()
				pSc := (pSigned * xairePow2(120))
				tot := (pSc + (cHi + cStk))
				tsign := func() any { if (tot < 0) { return 1 }; return 0 }()
				tmag := func() any { if (tot < 0) { return (0 - tot) }; return tot }()
				if (tot == 0) {
					return f64(0)
				} else if alTruthy(isF32) {
					return xaireRoundDyadicF32(tmag, (pexp - 120), tsign)
				} else {
					return xaireRoundDyadicF64(tmag, (pexp - 120), tsign)
				}
			} else if (diff < -120) {
				sh := (-120 - diff)
				d := xairePow2(sh)
				pHi := xaireTruncDiv(pSigned, d)
				pStk := func() any {
					if (alMod(pSigned, d) == 0) {
						return 0
					} else if (pSigned < 0) {
						return -1
					} else {
						return 1
					}
				}()
				cSc := (cSigned * xairePow2(120))
				tot := (cSc + (pHi + pStk))
				tsign := func() any { if (tot < 0) { return 1 }; return 0 }()
				tmag := func() any { if (tot < 0) { return (0 - tot) }; return tot }()
				if (tot == 0) {
					return f64(0)
				} else if alTruthy(isF32) {
					return xaireRoundDyadicF32(tmag, (ec - 120), tsign)
				} else {
					return xaireRoundDyadicF64(tmag, (ec - 120), tsign)
				}
			} else {
				baseE := func() any { if (pexp < ec) { return pexp }; return ec }()
				pSc := (pSigned * xairePow2((pexp - baseE)))
				cSc := (cSigned * xairePow2((ec - baseE)))
				tot := (pSc + cSc)
				if (tot == 0) {
					return f64(0)
				} else {
					tsign := func() any { if (tot < 0) { return 1 }; return 0 }()
					tmag := func() any { if (tot < 0) { return (0 - tot) }; return tot }()
					if alTruthy(isF32) {
						return xaireRoundDyadicF32(tmag, baseE, tsign)
					} else {
						return xaireRoundDyadicF64(tmag, baseE, tsign)
					}
				}
			}
		}
	}
}

// Double-precision single-rounding FMA wrapper for AIR-L l.fma and SIMD f64 v.fma.
func xaireF64Fma(a float64, b float64, c float64) float64 {
	return xaireFmaCore(a, b, c, nil)
}

// Single-precision single-rounding FMA wrapper avoiding double rounding via direct binary32 rounding.
func xaireF32Fma(a float64, b float64, c float64) float64 {
	return xaireFmaCore(a, b, c, true)
}

// Evaluates ordered and unordered IEEE-754 floating-point comparison predicates for AIR-L l.fcmp.
func xaireFcmp(pred string, a float64, b float64) bool {
	ord := ((a == a) && (b == b))
	if (alEqual(pred, "eq") || alEqual(pred, "oeq") || alEqual(pred, "==")) {
		return alAnd(ord, func() any { return (a == b) })
	} else if (alEqual(pred, "ne") || alEqual(pred, "une") || alEqual(pred, "!=")) {
		return ((!alTruthy(ord)) || (!(a == b)))
	} else if alEqual(pred, "one") {
		return alAnd(ord, func() any { return (!(a == b)) })
	} else if alEqual(pred, "ueq") {
		return ((!alTruthy(ord)) || (a == b))
	} else if (alEqual(pred, "lt") || alEqual(pred, "olt") || alEqual(pred, "<")) {
		return alAnd(ord, func() any { return (a < b) })
	} else if (alEqual(pred, "le") || alEqual(pred, "ole") || alEqual(pred, "<=")) {
		return alAnd(ord, func() any { return ((a < b) || (a == b)) })
	} else if (alEqual(pred, "gt") || alEqual(pred, "ogt") || alEqual(pred, ">")) {
		return alAnd(ord, func() any { return (a > b) })
	} else if (alEqual(pred, "ge") || alEqual(pred, "oge") || alEqual(pred, ">=")) {
		return alAnd(ord, func() any { return ((a > b) || (a == b)) })
	} else if alEqual(pred, "ult") {
		return ((!alTruthy(ord)) || (a < b))
	} else if alEqual(pred, "ule") {
		return ((!alTruthy(ord)) || (a < b) || (a == b))
	} else if alEqual(pred, "ugt") {
		return ((!alTruthy(ord)) || (a > b))
	} else if alEqual(pred, "uge") {
		return ((!alTruthy(ord)) || (a > b) || (a == b))
	} else if alEqual(pred, "ord") {
		return ord
	} else if alEqual(pred, "uno") {
		return (!alTruthy(ord))
	} else {
		return alAnd(ord, func() any { return (a == b) })
	}
}

// Wraps a signed 64-bit wrapped integer as a tagged AIR-L raw i64 runtime value.
func xaireMkI64(n any) any {
	return []any{alSym("xaire-i64"), xaireI64Wrap(n)}
}

// Wraps an integer masked to the signed bit width of an AIR integer type as a raw i64 value.
func xaireMkIntTyped(n any, ty any) any {
	return []any{alSym("xaire-i64"), xaireIntWrap(n, xaireTypeBits(ty))}
}

// Wraps an unboxed host f64 as a tagged AIR-L raw float value.
func xaireMkF64(x any) any {
	return []any{alSym("xaire-f64"), x}
}

// Wraps an unsigned 64-bit address as a tagged AIR-L raw pointer value.
func xaireMkPtr(addr any) any {
	return []any{alSym("xaire-ptr"), xaireUwrap(addr, 64)}
}

// Wraps a boolean condition as a tagged AIR b1 value using pre-allocated singleton pairs.
func xaireMkB1(b any) any {
	if (b == nil) {
		return []any{alSym("xaire-b1"), nil}
	} else {
		return []any{alSym("xaire-b1"), true}
	}
}

// Constructs a tagged SIMD vector value pairing its element type name with a list of raw lane values.
func xaireMkVec(ety any, elems any) any {
	return []any{alSym("xaire-vec"), ety, elems}
}

// Constructs a tagged AIR-L heap reference pairing a 64-bit aligned base address with a 3-bit Alien value tag.
func xaireMkHref(addr any, tag any) any {
	return []any{alSym("xaire-href"), xaireUwrap(addr, 64), tag}
}

// Constructs a tagged AIR-H closure value holding the target function name and captured environment list.
func xaireMkClo(fnName any, caps any) any {
	return []any{alSym("xaire-clo"), fnName, caps}
}

// Constructs a tagged AIR-H struct value pairing its kind name with an ordered field list.
func xaireMkStruct(kind any, fields any) any {
	return []any{alSym("xaire-struct"), kind, fields}
}

// Wraps an arena-allocated value with its generation id so use-after-free can be detected after arena exit.
func xaireMkAobj(gen any, payload any) any {
	return []any{alSym("xaire-aobj"), gen, payload}
}

// Checks whether a runtime value is an internal tagged record with a specific symbol head.
func xaireTagHeadP(v any, tag AlSym) bool {
	return (pairp(v) && alEq(alHead(v), tag))
}

// Recognizes unboxed AIR-L raw values (i64, f64, ptr, b1, SIMD vec) distinct from boxed val objects.
func xaireRawP(v any) bool {
	return (pairp(v) &&
		(alEq(alHead(v), alSym("xaire-i64")) ||
			alEq(alHead(v), alSym("xaire-f64")) ||
			alEq(alHead(v), alSym("xaire-ptr")) ||
			alEq(alHead(v), alSym("xaire-b1")) ||
			alEq(alHead(v), alSym("xaire-vec"))))
}

// Wraps a closure thunk as an interpreter future value for `rt_b_future`/`rt_b_force`.
func xaireMkFut(clo any) any {
	return []any{alSym("xaire-fut"), clo}
}

// Recognizes interpreter-internal boxed wrapper records that must not be treated as user cons pairs.
func xaireSpecialValP(v any) bool {
	return (pairp(v) &&
		(alEq(alHead(v), alSym("xaire-href")) ||
			alEq(alHead(v), alSym("xaire-clo")) ||
			alEq(alHead(v), alSym("xaire-fut")) ||
			alEq(alHead(v), alSym("xaire-struct")) ||
			alEq(alHead(v), alSym("xaire-aobj")) ||
			alEq(alHead(v), alSym("xaire-hamt-fallback"))))
}

// Extracts an integer from raw i64/ptr/b1 or boxed integer values for permissive AIR-L integer consumers.
func xaireUnwrapInt(v any) any {
	if alTruthy(xaireTagHeadP(v, alSym("xaire-i64"))) {
		return nth(1, v)
	} else if alTruthy(xaireTagHeadP(v, alSym("xaire-ptr"))) {
		return nth(1, v)
	} else if alTruthy(xaireTagHeadP(v, alSym("xaire-b1"))) {
		if alTruthy(nth(1, v)) {
			return 1
		} else {
			return 0
		}
	} else if numberp(v) {
		return v
	} else {
		return nil
	}
}

// Extracts an integer only from raw i64 or boxed integer values, rejecting pointers and b1 booleans.
func xaireUnwrapStrictInt(v any) any {
	if alTruthy(xaireTagHeadP(v, alSym("xaire-i64"))) {
		return nth(1, v)
	} else if numberp(v) {
		return v
	} else {
		return nil
	}
}

// Extracts a host f64 from either a raw xaire-f64 wrapper or a boxed host f64.
func xaireUnwrapF64(v any) any {
	if alTruthy(xaireTagHeadP(v, alSym("xaire-f64"))) {
		return nth(1, v)
	} else if f64p(v) {
		return v
	} else {
		return nil
	}
}

// Interprets a b1, raw i64 (nonzero), or boxed val (non-nil) as a branch/select truth value.
func xaireB1TrueP(v any) bool {
	if pairp(v) {
		h := alHead(v)
		if alEq(h, alSym("xaire-b1")) {
			return (!(alHead(alTail(v)) == nil))
		} else if alEq(h, alSym("xaire-i64")) {
			return (!(alHead(alTail(v)) == 0))
		} else {
			return true
		}
	} else {
		return (!(v == nil))
	}
}

// Dereference arena wrapper (checking dead_gens). Returns (values ok v-or-trap).
func xaireDeref(v any, deadGens XaaeGenSet) (bool, any) {
	if (pairp(v) && alEq(alHead(v), alSym("xaire-aobj"))) {
		gen := alHead(alTail(v))
		payload := alHead(alTail(alTail(v)))
		if alHas(deadGens, gen) {
			return nil, []any{
				alSym("trap"),
				"arena-use-after-free",
				alCat("deref of dead arena generation ", alStr(gen)),
			}
		} else {
			return xaireDeref(payload, deadGens)
		}
	} else {
		return true, v
	}
}

// Tags a newly allocated value with the innermost active arena generation, or leaves it bare outside arenas.
func xaireWrapArena(v any, arenaStack XaaeArenaStack) any {
	if (arenaStack == nil) {
		return v
	} else {
		return xaireMkAobj(alHead(alHead(arenaStack)), v)
	}
}

// Tail-recursive deep check ensuring no nested dead arena objects exist
// Prepends a list of values onto the dead-arena traversal worklist.
func xairePushAllWl[A any](xs []A, wl []A) []A {
	if (xs == nil) {
		return wl
	} else {
		return xairePushAllWl(alTail(xs), alCons(alHead(xs), wl))
	}
}

// Pushes all keys and values of a map onto the dead-arena traversal worklist.
func xairePushMapWl[Kt any, Vt any](ks []Kt, m map[Kt]Vt, wl XaaeAnyList) XaaeAnyList {
	if (ks == nil) {
		return wl
	} else {
		k := alHead(ks)
		return xairePushMapWl(alTail(ks), m, alCons(k, alCons(alGet(m, k), wl)))
	}
}

// Iteratively walks nested values and hrefs via an explicit worklist, trapping on any dead arena generation.
func xaireCheckNoDeadWl(wl XaaeAnyList, deadGens XaaeGenSet, agen XaaeIntMap) (bool, any) {
	if (wl == nil) {
		return true, nil
	} else {
		cur := alHead(wl)
		rem := alTail(wl)
		ok, dv := xaireDeref(cur, deadGens)
		if (ok == nil) {
			return nil, dv
		} else if alTruthy(xaireTagHeadP(dv, alSym("xaire-href"))) {
			addr := nth(1, dv)
			g := alGet(agen, addr)
			if (numberp(g) && alHas(deadGens, g)) {
				return nil, []any{alSym("trap"), "arena-use-after-free", alCat("dead arena href 0x", xaireToHex(addr))}
			} else {
				return xaireCheckNoDeadWl(rem, deadGens, agen)
			}
		} else if alTruthy(xaireRawP(dv)) {
			return xaireCheckNoDeadWl(rem, deadGens, agen)
		} else if alTruthy(xaireTagHeadP(dv, alSym("xaire-clo"))) {
			return xaireCheckNoDeadWl(xairePushAllWl(nth(2, dv), rem), deadGens, agen)
		} else if alTruthy(xaireTagHeadP(dv, alSym("xaire-fut"))) {
			return xaireCheckNoDeadWl(alCons(nth(1, dv), rem), deadGens, agen)
		} else if alTruthy(xaireTagHeadP(dv, alSym("xaire-struct"))) {
			return xaireCheckNoDeadWl(xairePushAllWl(nth(2, dv), rem), deadGens, agen)
		} else if pairp(dv) {
			return xaireCheckNoDeadWl(alCons(alHead(dv), alCons(alTail(dv), rem)), deadGens, agen)
		} else if vecp(dv) {
			return xaireCheckNoDeadWl(xairePushAllWl(xaireVecToList(dv), rem), deadGens, agen)
		} else if mapp(dv) {
			return xaireCheckNoDeadWl(xairePushMapWl(mapKeys(dv), dv, rem), deadGens, agen)
		} else {
			return xaireCheckNoDeadWl(rem, deadGens, agen)
		}
	}
}

// Tail-recursive deep structural equality (checking dead-gens at every level; closures compared by eq)
// Pushes element-wise pairs from two lists onto the deep structural-equality worklist.
func xairePushZipWl[A any, B any](xs []A, ys []B, wl XaaePairList[A, B]) XaaePairList[A, B] {
	if ((xs == nil) || (ys == nil)) {
		return wl
	} else {
		return xairePushZipWl(alTail(xs), alTail(ys), alCons(alCons(alHead(xs), alHead(ys)), wl))
	}
}

// Verifies matching map keys and pushes corresponding value pairs onto the deep equality worklist.
func xairePushMapCmpWl[Kt any, Vt any](ks []Kt, m1 map[Kt]Vt, m2 map[Kt]Vt, wl XaaePairList[Vt, Vt]) (bool, XaaePairList[Vt, Vt]) {
	if (ks == nil) {
		return true, wl
	} else {
		k := alHead(ks)
		if (!(alHas(m2, k))) {
			return nil, nil
		} else {
			return xairePushMapCmpWl(alTail(ks), m1, m2, alCons(alCons(alGet(m1, k), alGet(m2, k)), wl))
		}
	}
}

// Accumulates 32-bit little-endian unsigned limbs of a tag-6 heap BigInt href from highest to lowest limb.
func xaireHrefBigintMag(mem XaaeMemMap, addr any, i int64, acc any) any {
	if (i < 0) {
		return acc
	} else {
		limb := xaireReadBytesLeLoop(mem, (addr + 24 + (i * 4)), 0, 4, 0)
		return xaireHrefBigintMag(mem, addr, (i - 1), ((acc * 4294967296) + limb))
	}
}

// Reconstructs the signed host integer value of a tag-6 heap BigInt href (header kind 48, sign at +8, nlimbs at +16, u32 limbs at +24).
func xaireHrefBigintVal(addr any, mem XaaeMemMap) any {
	hk := xaireHrefHdrKind(addr, mem)
	sign := xaireUnwrapInt(xaireMemLoad(mem, (addr + 8), "i64"))
	nl := xaireUnwrapInt(xaireMemLoad(mem, (addr + 16), "i64"))
	if (numberp(hk) && (hk == 48) && numberp(sign) && numberp(nl) && (nl >= 0) && (nl <= 16384)) {
		mag := xaireHrefBigintMag(mem, addr, (nl - 1), 0)
		if (sign < 0) {
			return (0 - mag)
		} else {
			return mag
		}
	} else {
		return nil
	}
}

// Reads raw f64 or i64 fields from a kind-120/152 heap struct href (starting at offset 16 up to totb) as host values.
func xaireHrefRawStructFields(mem XaaeMemMap, addr any, off int64, totb int64, isF64 bool, acc XaaeAnyList) XaaeAnyList {
	if (off >= totb) {
		return reverse(acc)
	} else {
		el := func() any { if alTruthy(isF64) { return xaireUnwrapF64(xaireMemLoad(mem, (addr + off), "f64")) }; return xaireUnwrapInt(xaireMemLoad(mem, (addr + off), "i64")) }()
		return xaireHrefRawStructFields(mem, addr, (off + 8), totb, isF64, alCons(el, acc))
	}
}

// Dereferences arena wrappers and reifies single-level heap hrefs (pairs, vecs, boxed f64, BigInt) from virtual memory.
func xaireDerefMem(v any, deadGens XaaeGenSet, mem XaaeMemMap) (bool, any) {
	if (!pairp(v)) {
		return true, v
	} else {
		ok, dv := xaireDeref(v, deadGens)
		if (ok == nil) {
			return nil, dv
		} else if (pairp(dv) && alEq(alHead(dv), alSym("xaire-href")) && (!(mem == nil))) {
			addr := alHead(alTail(dv))
			htag := alHead(alTail(alTail(dv)))
			if (htag == 1) {
				return true, alCons(xaireMemLoad(mem, (addr + 8), "val"), xaireMemLoad(mem, (addr + 16), "val"))
			} else if (htag == 5) {
				hk := xaireHrefHdrKind(addr, mem)
				if (numberp(hk) && (hk == 104)) {
					vlen := xaireUnwrapInt(xaireMemLoad(mem, (addr + 8), "i64"))
					return true, xaireListToVec(xaireHrefVecToList(mem, addr, 0, vlen, nil))
				} else if (numberp(hk) && (hk == 216)) {
					return true, xaireUnwrapF64(xaireMemLoad(mem, (addr + 8), "f64"))
				} else {
					return true, dv
				}
			} else if (htag == 6) {
				iv := xaireHrefBigintVal(addr, mem)
				if numberp(iv) {
					return true, iv
				} else {
					return true, dv
				}
			} else {
				return true, dv
			}
		} else {
			return true, dv
		}
	}
}

// Walks a cons spine (unwrapping arena wrappers and tag-1 heap hrefs) for top-level result reification.
func xaireReifyMemCollectSpine(cur any, mem XaaeMemMap, revAcc XaaeAnyList) any {
	if alTruthy(xaireTagHeadP(cur, alSym("xaire-aobj"))) {
		return xaireReifyMemCollectSpine(nth(2, cur), mem, revAcc)
	} else if (cur == nil) {
		return alValues(reverse(revAcc), nil)
	} else if (alTruthy(xaireTagHeadP(cur, alSym("xaire-href"))) && (nth(2, cur) == 1) && (!(mem == nil))) {
		addr := nth(1, cur)
		return xaireReifyMemCollectSpine(
			xaireMemLoad(mem, (addr + 16), "val"),
			mem,
			alCons(xaireMemLoad(mem, (addr + 8), "val"), revAcc),
		)
	} else if (pairp(cur) && (!alTruthy(xaireRawP(cur))) && (!alTruthy(xaireSpecialValP(cur)))) {
		return xaireReifyMemCollectSpine(alTail(cur), mem, alCons(alHead(cur), revAcc))
	} else {
		return alValues(reverse(revAcc), cur)
	}
}

// Explicit-stack iterative loop materializing AIR-L heap hrefs and arena wrappers at arbitrary nesting depth.
func xaireReifyMemLoop(mode AlSym, v any, stk XaaeAnyList, mem XaaeMemMap) any {
	if alEq(mode, alSym("enter")) {
		if alTruthy(xaireTagHeadP(v, alSym("xaire-aobj"))) {
			return xaireReifyMemLoop(alSym("enter"), nth(2, v), stk, mem)
		} else if (alTruthy(xaireTagHeadP(v, alSym("xaire-href"))) && (!(mem == nil))) {
			addr := nth(1, v)
			htag := nth(2, v)
			if (htag == 1) {
				elems, tail := xaireReifyMemCollectSpine(v, mem, nil)
				return xaireReifyMemLoop(
					alSym("enter"),
					alHead(elems),
					alCons([]any{alSym("list-elems"), alTail(elems), nil, (!(tail == nil)), tail}, stk),
					mem,
				)
			} else if (htag == 5) {
				hk := xaireHrefHdrKind(addr, mem)
				if (numberp(hk) && (hk == 104)) {
					vlen := xaireUnwrapInt(xaireMemLoad(mem, (addr + 8), "i64"))
					if (numberp(vlen) && (vlen >= 0)) {
						items := xaireHrefVecToList(mem, addr, 0, vlen, nil)
						if (items == nil) {
							return xaireReifyMemLoop(alSym("ret"), []any{}, stk, mem)
						} else {
							return xaireReifyMemLoop(
								alSym("enter"),
								alHead(items),
								alCons([]any{alSym("vec-items"), alTail(items), nil}, stk),
								mem,
							)
						}
					} else {
						return xaireReifyMemLoop(alSym("ret"), v, stk, mem)
					}
				} else if (numberp(hk) && ((hk == 120) || (hk == 152))) {
					totb := xaireHrefTotb(addr, mem)
					if (totb >= 16) {
						fs := xaireHrefRawStructFields(mem, addr, 16, totb, (hk == 120), nil)
						return xaireReifyMemLoop(
							alSym("enter"),
							xaireMemLoad(mem, (addr + 8), "val"),
							alCons([]any{alSym("raw-struct"), fs}, stk),
							mem,
						)
					} else {
						return xaireReifyMemLoop(alSym("ret"), v, stk, mem)
					}
				} else if (numberp(hk) && (hk == 216)) {
					return xaireReifyMemLoop(alSym("ret"), xaireUnwrapF64(xaireMemLoad(mem, (addr + 8), "f64")), stk, mem)
				} else {
					return xaireReifyMemLoop(alSym("ret"), v, stk, mem)
				}
			} else if (htag == 6) {
				iv := xaireHrefBigintVal(addr, mem)
				return xaireReifyMemLoop(
					alSym("ret"),
					func() any { if numberp(iv) { return iv }; return v }(),
					stk,
					mem,
				)
			} else {
				return xaireReifyMemLoop(alSym("ret"), v, stk, mem)
			}
		} else if (pairp(v) && (!alTruthy(xaireRawP(v))) && (!alTruthy(xaireSpecialValP(v)))) {
			elems, tail := xaireReifyMemCollectSpine(v, mem, nil)
			return xaireReifyMemLoop(
				alSym("enter"),
				alHead(elems),
				alCons([]any{alSym("list-elems"), alTail(elems), nil, (!(tail == nil)), tail}, stk),
				mem,
			)
		} else if vecp(v) {
			items := xaireVecToList(v)
			if (items == nil) {
				return xaireReifyMemLoop(alSym("ret"), []any{}, stk, mem)
			} else {
				return xaireReifyMemLoop(
					alSym("enter"),
					alHead(items),
					alCons([]any{alSym("vec-items"), alTail(items), nil}, stk),
					mem,
				)
			}
		} else if mapp(v) {
			kvs := xaireMapPlainPairs(v)
			if (kvs == nil) {
				return xaireReifyMemLoop(alSym("ret"), map[any]any{}, stk, mem)
			} else {
				return xaireReifyMemLoop(
					alSym("enter"),
					alHead(alHead(kvs)),
					alCons([]any{alSym("map-kvs"), alTail(kvs), nil, alSym("key"), alTail(alHead(kvs)), nil}, stk),
					mem,
				)
			}
		} else {
			return xaireReifyMemLoop(alSym("ret"), v, stk, mem)
		}
	} else if (stk == nil) {
		return v
	} else {
		fr := alHead(stk)
		rest := alTail(stk)
		ftag := alHead(fr)
		if alEq(ftag, alSym("vec-items")) {
			rem := nth(1, fr)
			ndone := alCons(v, nth(2, fr))
			if (rem == nil) {
				return xaireReifyMemLoop(alSym("ret"), xaireListToVec(reverse(ndone)), rest, mem)
			} else {
				return xaireReifyMemLoop(
					alSym("enter"),
					alHead(rem),
					alCons([]any{alSym("vec-items"), alTail(rem), ndone}, rest),
					mem,
				)
			}
		} else if alEq(ftag, alSym("raw-struct")) {
			return xaireReifyMemLoop(alSym("ret"), xaireListToVec(alCons(v, nth(1, fr))), rest, mem)
		} else if alEq(ftag, alSym("list-elems")) {
			rem := nth(1, fr)
			ndone := alCons(v, nth(2, fr))
			hasTail := nth(3, fr)
			rawTail := nth(4, fr)
			if (!(rem == nil)) {
				return xaireReifyMemLoop(
					alSym("enter"),
					alHead(rem),
					alCons([]any{alSym("list-elems"), alTail(rem), ndone, hasTail, rawTail}, rest),
					mem,
				)
			} else if alTruthy(hasTail) {
				return xaireReifyMemLoop(alSym("enter"), rawTail, alCons([]any{alSym("list-tail"), ndone}, rest), mem)
			} else {
				return xaireReifyMemLoop(alSym("ret"), reverse(ndone), rest, mem)
			}
		} else if alEq(ftag, alSym("list-tail")) {
			return xaireReifyMemLoop(alSym("ret"), xaireRtAppendPrefix(nth(1, fr), v), rest, mem)
		} else {
			remKvs := nth(1, fr)
			phase := nth(3, fr)
			slot := nth(4, fr)
			rpairs := nth(5, fr)
			if alEq(phase, alSym("key")) {
				return xaireReifyMemLoop(
					alSym("enter"),
					slot,
					alCons([]any{alSym("map-kvs"), remKvs, nil, alSym("val"), v, rpairs}, rest),
					mem,
				)
			} else {
				np := alCons(alCons(slot, v), rpairs)
				if (remKvs == nil) {
					return xaireReifyMemLoop(alSym("ret"), xaireMapFromReified(np, map[any]any{}), rest, mem)
				} else {
					return xaireReifyMemLoop(
						alSym("enter"),
						alHead(alHead(remKvs)),
						alCons([]any{alSym("map-kvs"), alTail(remKvs), nil, alSym("key"), alTail(alHead(remKvs)), np}, rest),
						mem,
					)
				}
			}
		}
	}
}

// Host map of reified (key . value) entries; a key containing NaN gets its own entry with its value kept in the map's
// registry (as xaire-map-put-key does), so displaying the reified map still shows it.
func xaireMapFromReified(ps XaaePairList[any, any], m XaaeEnvMap) XaaeEnvMap {
	if (ps == nil) {
		return m
	} else {
		k := alHead(alHead(ps))
		v := alTail(alHead(ps))
		return xaireMapFromReified(
			alTail(ps),
			func() any { if alEqual(k, k) { return alPut(m, k, v) }; return alPut(alPut(m, k, xaireMkvTag), xaireNanregKey(), alCons([]any{xaireMkvTag, k, v, k}, xaireMapNanreg(m))) }(),
		)
	}
}

// Converts AIR-L heap hrefs (pairs, vecs, raw structs, boxed f64, BigInt) and arena wrappers into host values iteratively.
func xaireReifyMemVal(v any, mem XaaeMemMap) any {
	return xaireReifyMemLoop(alSym("enter"), v, nil, mem)
}

// Worklist walk: true when a (dereferenced) map key is an AIR-L heap href, or reaches an href, arena wrapper, or
// internal map-entry box (xaire-mkv / nanreg) through pairs, vectors, structs or maps; such keys need a canonical form
// because host `equal` would compare their addresses, generations, or internal wrapper boxes.
func xaireKeyCanonLoop(wl XaaeAnyList, top bool) bool {
	if (wl == nil) {
		return nil
	} else {
		v := alHead(wl)
		rem := alTail(wl)
		if alTruthy(xaireTagHeadP(v, alSym("xaire-href"))) {
			return true
		} else if alTruthy(xaireTagHeadP(v, alSym("xaire-aobj"))) {
			if alTruthy(top) {
				return xaireKeyCanonLoop(alCons(nth(2, v), rem), nil)
			} else {
				return true
			}
		} else if alTruthy(xaireTagHeadP(v, alSym("xaire-struct"))) {
			return xaireKeyCanonLoop(append(nth(2, v), rem), nil)
		} else if (alTruthy(xaireMkvP(v)) || alTruthy(xaireNanregKeyP(v))) {
			return true
		} else if (pairp(v) && (!alTruthy(xaireRawP(v))) && (!alTruthy(xaireSpecialValP(v)))) {
			return xaireKeyCanonLoop(alCons(alHead(v), alCons(alTail(v), rem)), nil)
		} else if vecp(v) {
			return xaireKeyCanonLoop(append(xaireVecToList(v), rem), nil)
		} else if mapp(v) {
			return xaireKeyCanonLoop(xairePushMapWl(mapKeys(v), v, rem), nil)
		} else {
			return xaireKeyCanonLoop(rem, nil)
		}
	}
}

// Canonical host map key: a key reaching AIR-L heap hrefs (raw structs, pairs, vecs, boxed f64, BigInt) is reified to a
// host value, so lookups use the same structural `equal` (and map-keys the same order) as native code and alien-eval
// instead of the virtual address of one particular copy; other keys are used as-is.
func xaireMapKey(dk any, mem XaaeMemMap) any {
	if ((!(mem == nil)) && alTruthy(xaireKeyCanonLoop([]any{dk}, true))) {
		return xaireReifyMemVal(dk, mem)
	} else {
		return dk
	}
}

// Unforgeable private tag of a map entry stored under a canonical key: #(tag original-key value), or
// #(tag original-key value canonical-key) for an entry whose key contains NaN (see xaire-map-put-key).
func xaireMkvTag(x any) any {
	return x
}

// True when a stored map value is a canonical-key entry box.
func xaireMkvP(v any) bool {
	return (vecp(v) && (alLen(v) >= 3) && (alLen(v) <= 4) && alEq(alAt(v, 0), xaireMkvTag))
}

// Stored map value -> program value (unboxing a canonical-key entry).
func xaireMkvVal(v any) any {
	if alTruthy(xaireMkvP(v)) {
		return alAt(v, 2)
	} else {
		return v
	}
}

// Stored map key/value -> the key object the program inserted (raw-struct hrefs stay usable by accessors).
func xaireMkvKey(k any, v any) any {
	if alTruthy(xaireMkvP(v)) {
		return alAt(v, 1)
	} else {
		return k
	}
}

// Host key of a map's NaN-key registry: it holds a private host closure, so no program key is ever equal to it.
func xaireNanregKey() any {
	return []any{xaireMkvTag, alSym("nanreg")}
}

// True for the registry key in a host key list.
func xaireNanregKeyP(k any) bool {
	return (vecp(k) && (alLen(k) == 2) && alEq(alAt(k, 0), xaireMkvTag))
}

// The NaN-key entry boxes #(tag original-key value canonical-key) of a host map (nil when it has none).
func xaireMapNanreg(m XaaeEnvMap) XaaeAnyList {
	return alMapGetOr(m, xaireNanregKey(), nil)
}

// Insert KEY -> VAL with structural key semantics. A key needing canonicalization is stored under its reified form with
// the value boxed together with the original key object, so map-keys returns what the program put. A key containing
// NaN never equals itself, so (exactly as natively) each such put adds an entry that no get/has/del can find; its host
// entry only orders it among the keys, and its data lives in the map's registry, matched back by xaire-map-entries.
func xaireMapPutKey(m XaaeEnvMap, k any, v any, mem XaaeMemMap) XaaeEnvMap {
	ck := xaireMapKey(k, mem)
	if (!(alEqual(ck, ck))) {
		return alPut(alPut(m, ck, xaireMkvTag), xaireNanregKey(), alCons([]any{xaireMkvTag, k, v, ck}, xaireMapNanreg(m)))
	} else if alEq(ck, k) {
		return alPut(m, k, v)
	} else {
		return alPut(m, ck, []any{xaireMkvTag, k, v})
	}
}

// Look up KEY with structural key semantics, unboxing canonical-key entries (nil when absent).
func xaireMapGetKey(m XaaeEnvMap, k any, mem XaaeMemMap) any {
	return xaireMkvVal(alGet(m, xaireMapKey(k, mem)))
}

// Number of program entries of a host map (the NaN-key registry is not one).
func xaireMapCount(m XaaeEnvMap) int64 {
	if alHas(m, xaireNanregKey()) {
		return (alLen(m) - 1)
	} else {
		return alLen(m)
	}
}

// Merge two host maps like map-merge: NaN-key entries never collide, so both registries survive.
func xaireMapMerge(a XaaeEnvMap, b XaaeEnvMap) XaaeEnvMap {
	ra := xaireMapNanreg(a)
	rb := xaireMapNanreg(b)
	m := mapMerge(a, b)
	if ((ra == nil) || (rb == nil)) {
		return m
	} else {
		return alPut(m, xaireNanregKey(), append(rb, ra))
	}
}

// Element-wise equality of two f64-vec or f32-vec values treating two NaNs as equal.
func xaireFvecNanEqP(a any, b any, i int64, n int64, isF32 bool) bool {
	if (i >= n) {
		return true
	} else {
		x := func() any { if alTruthy(isF32) { return alVecRef(a, i) }; return alVecRef(a, i) }()
		y := func() any { if alTruthy(isF32) { return alVecRef(b, i) }; return alVecRef(b, i) }()
		if ((alTruthy(xaireF64NanP(x)) && alTruthy(xaireF64NanP(y))) || alEqual(x, y)) {
			return xaireFvecNanEqP(a, b, (i + 1), n, isF32)
		} else {
			panic("non-exhaustive")
		}
	}
}

// Structural equality treating two NaNs as equal (worklist of pairs), used to match a NaN host key to its registry box.
func xaireNanEqualWl(wl XaaePairList[any, any]) bool {
	if (wl == nil) {
		return true
	} else {
		a := alHead(alHead(wl))
		b := alTail(alHead(wl))
		rem := alTail(wl)
		if (f64p(a) && f64p(b)) {
			if ((alTruthy(xaireF64NanP(a)) && alTruthy(xaireF64NanP(b))) || alEqual(a, b)) {
				return xaireNanEqualWl(rem)
			} else {
				panic("non-exhaustive")
			}
		} else if (pairp(a) && pairp(b)) {
			return xaireNanEqualWl(alCons(alCons(alHead(a), alHead(b)), alCons(alCons(alTail(a), alTail(b)), rem)))
		} else if (vecp(a) && vecp(b)) {
			if (alLen(a) == alLen(b)) {
				return xaireNanEqualWl(xairePushZipWl(xaireVecToList(a), xaireVecToList(b), rem))
			} else {
				panic("non-exhaustive")
			}
		} else if (mapp(a) && mapp(b)) {
			if (xaireMapCount(a) == xaireMapCount(b)) {
				return xaireNanEqualWl(xairePushZipWl(xaireMapPlainPairs(a), xaireMapPlainPairs(b), rem))
			} else {
				panic("non-exhaustive")
			}
		} else if (f64Vecp(a) && f64Vecp(b)) {
			if ((alLen(a) == alLen(b)) && alTruthy(xaireFvecNanEqP(a, b, 0, alLen(a), nil))) {
				return xaireNanEqualWl(rem)
			} else {
				panic("non-exhaustive")
			}
		} else if (f32Vecp(a) && f32Vecp(b)) {
			if ((alLen(a) == alLen(b)) && alTruthy(xaireFvecNanEqP(a, b, 0, alLen(a), true))) {
				return xaireNanEqualWl(rem)
			} else {
				panic("non-exhaustive")
			}
		} else if alEqual(a, b) {
			return xaireNanEqualWl(rem)
		} else {
			return nil
		}
	}
}

// Remove and return the first registry box whose canonical key matches CK up to NaN: (values box rest-of-registry).
func xaireNanregTake(reg XaaeAnyList, ck any, acc XaaeAnyList) any {
	if (reg == nil) {
		return alValues(nil, reverse(acc))
	} else if alTruthy(xaireNanEqualWl([]any{alCons(alAt(alHead(reg), 3), ck)})) {
		return alValues(alHead(reg), append(reverse(acc), alTail(reg)))
	} else {
		return xaireNanregTake(alTail(reg), ck, alCons(alHead(reg), acc))
	}
}

// (host-key . stored-value) entries of a host map in its (canonical, native-matching) key order, without the registry;
// each NaN key takes one matching registry box (entries with equal-up-to-NaN keys are indistinguishable natively).
func xaireMapEntriesLoop(ks XaaeAnyList, m XaaeEnvMap, reg XaaeAnyList, acc XaaePairList[any, any]) XaaePairList[any, any] {
	if (ks == nil) {
		return reverse(acc)
	} else if alTruthy(xaireNanregKeyP(alHead(ks))) {
		return xaireMapEntriesLoop(alTail(ks), m, reg, acc)
	} else if alEqual(alHead(ks), alHead(ks)) {
		return xaireMapEntriesLoop(alTail(ks), m, reg, alCons(alCons(alHead(ks), alGet(m, alHead(ks))), acc))
	} else {
		box, reg1 := xaireNanregTake(reg, alHead(ks), nil)
		return xaireMapEntriesLoop(alTail(ks), m, reg1, alCons(alCons(alHead(ks), box), acc))
	}
}

// All program entries of a host map as (host-key . stored-value), in key order.
func xaireMapEntries(m XaaeEnvMap) XaaePairList[any, any] {
	return xaireMapEntriesLoop(mapKeys(m), m, xaireMapNanreg(m), nil)
}

// Original key objects of a host map in its (canonical, native-matching) key order.
func xaireMapOrigKeys(m XaaeEnvMap) XaaeAnyList {
	return xaireEntriesOrigKeys(xaireMapEntries(m), nil)
}

// Original key objects of host-map entries.
func xaireEntriesOrigKeys(es XaaePairList[any, any], acc XaaeAnyList) XaaeAnyList {
	if (es == nil) {
		return reverse(acc)
	} else {
		return xaireEntriesOrigKeys(
			alTail(es),
			alCons(xaireMkvKey(alHead(alHead(es)), alTail(alHead(es))), acc),
		)
	}
}

// True when any stored value of the map is a canonical-key entry box.
func xaireMapHasMkvP(ks XaaeAnyList, m XaaeEnvMap) bool {
	if (ks == nil) {
		return nil
	} else if alTruthy(xaireMkvP(alGet(m, alHead(ks)))) {
		return true
	} else {
		return xaireMapHasMkvP(alTail(ks), m)
	}
}

// Rebuild a host map with canonical-key entry boxes replaced by their values and no registry (for printing, equality
// and reification, where the canonical key prints and compares exactly like the original object).
func xaireMapPlain(m XaaeEnvMap) XaaeEnvMap {
	if ((!(alHas(m, xaireNanregKey()))) && (!(alTruthy(xaireMapHasMkvP(mapKeys(m), m))))) {
		return m
	} else {
		return xairePlainFromEntries(xaireMapEntries(m), map[any]any{})
	}
}

// Host map of (host-key -> program-value) from entries (a NaN key is re-added as its own entry, as natively).
func xairePlainFromEntries(es XaaePairList[any, any], acc XaaeEnvMap) XaaeEnvMap {
	if (es == nil) {
		return acc
	} else {
		return xairePlainFromEntries(
			alTail(es),
			alPut(acc, alHead(alHead(es)), xaireMkvVal(alTail(alHead(es)))),
		)
	}
}

// (canonical-key . program-value) pairs of a host map in key order, unboxing canonical-key entries.
func xaireMapPlainPairs(m XaaeEnvMap) XaaePairList[any, any] {
	return xaireEntriesPlainPairs(xaireMapEntries(m), nil)
}

// (host-key . program-value) pairs of host-map entries.
func xaireEntriesPlainPairs(es XaaePairList[any, any], acc XaaePairList[any, any]) XaaePairList[any, any] {
	if (es == nil) {
		return reverse(acc)
	} else {
		return xaireEntriesPlainPairs(
			alTail(es),
			alCons(alCons(alHead(alHead(es)), xaireMkvVal(alTail(alHead(es)))), acc),
		)
	}
}

// Reifies a list of return values from virtual memory before finalizing interpreter output.
func xaireReifyMemList(vals XaaeAnyList, mem XaaeMemMap, dgen XaaeGenSet, acc XaaeAnyList) XaaeAnyList {
	if (vals == nil) {
		return reverse(acc)
	} else {
		return xaireReifyMemList(alTail(vals), mem, dgen, alCons(xaireReifyMemVal(alHead(vals), mem), acc))
	}
}

// Compares raw f64 or i64 payload words of two raw-struct heap objects word-by-word.
func xaireHrefRawPayloadEq(a1 any, a2 any, off int64, totb int64, isF64 bool, mem XaaeMemMap) bool {
	if (off >= totb) {
		return true
	} else if alTruthy(isF64) {
		f1 := xaireUnwrapF64(xaireMemLoad(mem, (a1 + off), "f64"))
		f2 := xaireUnwrapF64(xaireMemLoad(mem, (a2 + off), "f64"))
		if (f64p(f1) && f64p(f2) && (f1 == f2)) {
			return xaireHrefRawPayloadEq(a1, a2, (off + 8), totb, isF64, mem)
		} else {
			panic("non-exhaustive")
		}
	} else {
		i1 := xaireUnwrapInt(xaireMemLoad(mem, (a1 + off), "i64"))
		i2 := xaireUnwrapInt(xaireMemLoad(mem, (a2 + off), "i64"))
		if (numberp(i1) && numberp(i2) && (i1 == i2)) {
			return xaireHrefRawPayloadEq(a1, a2, (off + 8), totb, isF64, mem)
		} else {
			panic("non-exhaustive")
		}
	}
}

// Pushes element pairs of two heap-allocated vec hrefs onto the structural-equality worklist.
func xaireHrefVecPushWl(a1 any, a2 any, i int64, n int64, wl XaaePairList[any, any], mem XaaeMemMap) XaaePairList[any, any] {
	if (i >= n) {
		return wl
	} else {
		e1 := xaireMemLoad(mem, (a1 + 16 + (i * 8)), "val")
		e2 := xaireMemLoad(mem, (a2 + 16 + (i * 8)), "val")
		return xaireHrefVecPushWl(a1, a2, (i + 1), n, alCons(alCons(e1, e2), wl), mem)
	}
}

// Compares raw-f64/raw-i64 heap struct payload fields against a host vector's boxed elements.
func xaireHrefRawVsVecEq(a1 any, v2 XaaeAnyVec, i int64, k int64, isF64 bool, deadGens XaaeGenSet, mem XaaeMemMap) (any, any) {
	if (i > k) {
		return true, true
	} else {
		ok2, el2 := xaireDerefMem(alVecRef(v2, i), deadGens, mem)
		if (ok2 == nil) {
			return nil, el2
		} else if alTruthy(isF64) {
			f1 := xaireUnwrapF64(xaireMemLoad(mem, (a1 + 8 + (i * 8)), "f64"))
			f2 := xaireUnwrapF64(el2)
			if (f64p(f1) && f64p(f2) && (f1 == f2)) {
				return xaireHrefRawVsVecEq(a1, v2, (i + 1), k, isF64, deadGens, mem)
			} else {
				return true, nil
			}
		} else {
			i1 := xaireUnwrapInt(xaireMemLoad(mem, (a1 + 8 + (i * 8)), "i64"))
			i2 := xaireUnwrapStrictInt(el2)
			if (numberp(i1) && numberp(i2) && (i1 == i2)) {
				return xaireHrefRawVsVecEq(a1, v2, (i + 1), k, isF64, deadGens, mem)
			} else {
				return true, nil
			}
		}
	}
}

// Tail-recursive structural equality across host values and heap hrefs, checking dead arenas and comparing closures by eq.
func xaireDeepEqualWl(wl XaaePairList[any, any], deadGens XaaeGenSet, mem XaaeMemMap) (any, any) {
	if (wl == nil) {
		return true, true
	} else {
		pr := alHead(wl)
		rem := alTail(wl)
		ok1, dx := xaireDerefMem(alHead(pr), deadGens, mem)
		if (ok1 == nil) {
			return nil, dx
		} else {
			ok2, dy := xaireDerefMem(alTail(pr), deadGens, mem)
			if (ok2 == nil) {
				return nil, dy
			} else if (alTruthy(xaireTagHeadP(dx, alSym("xaire-clo"))) &&
				alTruthy(xaireTagHeadP(dy, alSym("xaire-clo")))) {
				if alEq(dx, dy) {
					return xaireDeepEqualWl(rem, deadGens, mem)
				} else {
					return true, nil
				}
			} else if (alTruthy(xaireTagHeadP(dx, alSym("xaire-clo"))) ||
				alTruthy(xaireTagHeadP(dy, alSym("xaire-clo")))) {
				return true, nil
			} else if (alTruthy(xaireTagHeadP(dx, alSym("xaire-fut"))) &&
				alTruthy(xaireTagHeadP(dy, alSym("xaire-fut")))) {
				if alEq(dx, dy) {
					return xaireDeepEqualWl(rem, deadGens, mem)
				} else {
					return true, nil
				}
			} else if (alTruthy(xaireTagHeadP(dx, alSym("xaire-fut"))) ||
				alTruthy(xaireTagHeadP(dy, alSym("xaire-fut")))) {
				return true, nil
			} else if (alTruthy(xaireTagHeadP(dx, alSym("xaire-href"))) &&
				alTruthy(xaireTagHeadP(dy, alSym("xaire-href")))) {
				if ((nth(1, dx) == nth(1, dy)) &&
					(nth(2, dx) == nth(2, dy)) &&
					(!((nth(2, dx) == 5) && (!(mem == nil)) && alEqual(xaireHrefHdrKind(nth(1, dx), mem), 120)))) {
					return xaireDeepEqualWl(rem, deadGens, mem)
				} else if ((nth(2, dx) == 5) && (nth(2, dy) == 5) && (!(mem == nil))) {
					a1 := nth(1, dx)
					a2 := nth(1, dy)
					hk1 := xaireHrefHdrKind(a1, mem)
					hk2 := xaireHrefHdrKind(a2, mem)
					tb1 := xaireHrefTotb(a1, mem)
					tb2 := xaireHrefTotb(a2, mem)
					if (numberp(hk1) &&
						numberp(hk2) &&
						(hk1 == hk2) &&
						((hk1 == 120) || (hk1 == 152)) &&
						(tb1 == tb2) &&
						(tb1 >= 16)) {
						if alTruthy(xaireHrefRawPayloadEq(a1, a2, 16, tb1, (hk1 == 120), mem)) {
							t1 := xaireMemLoad(mem, (a1 + 8), "val")
							t2 := xaireMemLoad(mem, (a2 + 8), "val")
							return xaireDeepEqualWl(alCons(alCons(t1, t2), rem), deadGens, mem)
						} else {
							return true, nil
						}
					} else if (numberp(hk1) && numberp(hk2) && (hk1 == 104) && (hk2 == 104)) {
						n1 := xaireUnwrapInt(xaireMemLoad(mem, (a1 + 8), "i64"))
						n2 := xaireUnwrapInt(xaireMemLoad(mem, (a2 + 8), "i64"))
						if (numberp(n1) && numberp(n2) && (n1 == n2)) {
							return xaireDeepEqualWl(xaireHrefVecPushWl(a1, a2, 0, n1, rem, mem), deadGens, mem)
						} else {
							return true, nil
						}
					} else {
						return true, nil
					}
				} else {
					return true, nil
				}
			} else if (((alTruthy(xaireTagHeadP(dx, alSym("xaire-href"))) && (nth(2, dx) == 5) && vecp(dy)) ||
					(alTruthy(xaireTagHeadP(dy, alSym("xaire-href"))) && (nth(2, dy) == 5) && vecp(dx))) &&
				(!(mem == nil))) {
				hv := func() any { if alTruthy(xaireTagHeadP(dx, alSym("xaire-href"))) { return dx }; return dy }()
				vv := func() any { if alTruthy(xaireTagHeadP(dx, alSym("xaire-href"))) { return dy }; return dx }()
				a1 := nth(1, hv)
				hk := xaireHrefHdrKind(a1, mem)
				tb := xaireHrefTotb(a1, mem)
				if (numberp(hk) && ((hk == 120) || (hk == 152)) && (tb >= 16) && (alLen(vv) == alDiv((tb - 8), 8))) {
					k := alDiv((tb - 16), 8)
					okc, eqp := xaireHrefRawVsVecEq(a1, vv, 1, k, (hk == 120), deadGens, mem)
					if (okc == nil) {
						return nil, eqp
					} else if (eqp == nil) {
						return true, nil
					} else {
						t1 := xaireMemLoad(mem, (a1 + 8), "val")
						return xaireDeepEqualWl(alCons(alCons(t1, alVecRef(vv, 0)), rem), deadGens, mem)
					}
				} else {
					return true, nil
				}
			} else if (alTruthy(xaireTagHeadP(dx, alSym("xaire-struct"))) &&
				alTruthy(xaireTagHeadP(dy, alSym("xaire-struct")))) {
				fx_2 := nth(2, dx)
				fy := nth(2, dy)
				if (alEqual(nth(1, dx), nth(1, dy)) && (xaireListLen(fx_2) == xaireListLen(fy))) {
					return xaireDeepEqualWl(xairePushZipWl(fx_2, fy, rem), deadGens, mem)
				} else {
					return true, nil
				}
			} else if (pairp(dx) &&
				(!alTruthy(xaireRawP(dx))) &&
				(!alTruthy(xaireSpecialValP(dx))) &&
				pairp(dy) &&
				(!alTruthy(xaireRawP(dy))) &&
				(!alTruthy(xaireSpecialValP(dy)))) {
				return xaireDeepEqualWl(
					alCons(alCons(alHead(dx), alHead(dy)), alCons(alCons(alTail(dx), alTail(dy)), rem)),
					deadGens,
					mem,
				)
			} else if (vecp(dx) && vecp(dy)) {
				if (alLen(dx) == alLen(dy)) {
					return xaireDeepEqualWl(xairePushZipWl(xaireVecToList(dx), xaireVecToList(dy), rem), deadGens, mem)
				} else {
					return true, nil
				}
			} else if (mapp(dx) && mapp(dy)) {
				if (!(xaireMapCount(dx) == xaireMapCount(dy))) {
					return true, nil
				} else {
					okm, nwl := xairePushMapCmpWl(mapKeys(xaireMapPlain(dx)), xaireMapPlain(dx), xaireMapPlain(dy), rem)
					if (okm == nil) {
						return true, nil
					} else {
						return xaireDeepEqualWl(nwl, deadGens, mem)
					}
				}
			} else if alEqual(dx, dy) {
				return xaireDeepEqualWl(rem, deadGens, mem)
			} else {
				return true, nil
			}
		}
	}
}

// Computes proper-list length while dereferencing each cons link against dead-arena generations.
func xaireListLenDeref(xs any, deadGens XaaeGenSet, n int64) any {
	ok, dv := xaireDeref(xs, deadGens)
	if (ok == nil) {
		return alValues(nil, dv)
	} else if (dv == nil) {
		return alValues(true, n)
	} else if (pairp(dv) && (!alTruthy(xaireRawP(dv))) && (!alTruthy(xaireSpecialValP(dv)))) {
		return xaireListLenDeref(alTail(dv), deadGens, alWrap((n + 1)))
	} else {
		return alValues(true, nil)
	}
}

// Computes runtime list length across both host cons lists and tag-1 heap pair hrefs for rt_b_length.
func xaireRtListLength(xs any, deadGens XaaeGenSet, mem XaaeMemMap, n int64) any {
	ok, dv := xaireDeref(xs, deadGens)
	if (ok == nil) {
		return alValues(nil, dv)
	} else if (alTruthy(xaireTagHeadP(dv, alSym("xaire-href"))) && (nth(2, dv) == 1)) {
		return xaireRtListLength(xaireMemLoad(mem, (nth(1, dv) + 16), "val"), deadGens, mem, alWrap((n + 1)))
	} else if (pairp(dv) && (!alTruthy(xaireRawP(dv))) && (!alTruthy(xaireSpecialValP(dv)))) {
		return xaireRtListLength(alTail(dv), deadGens, mem, alWrap((n + 1)))
	} else {
		return alValues(true, []any{n})
	}
}

// Reverses a list (host pairs or tag-1 hrefs) onto a tail while checking arena liveness; traps on improper lists.
func xaireRevAppendDeref(xs any, tail XaaeAnyList, deadGens XaaeGenSet, mem XaaeMemMap) any {
	ok, dv := xaireDerefMem(xs, deadGens, mem)
	if (ok == nil) {
		return alValues(nil, dv)
	} else if (dv == nil) {
		return alValues(true, tail)
	} else if (pairp(dv) && (!alTruthy(xaireRawP(dv))) && (!alTruthy(xaireSpecialValP(dv)))) {
		return xaireRevAppendDeref(alTail(dv), alCons(alHead(dv), tail), deadGens, mem)
	} else {
		return alValues(nil, []any{alSym("trap"), "type", "h.rev.reuse expects proper list"})
	}
}

// Marks every 8-byte aligned word of a heap allocation with its owning arena generation for UAF checks.
func xaireRecordAllocGen(agen XaaeIntMap, base any, off int64, limit int64, gen int64) XaaeIntMap {
	if (off >= limit) {
		return agen
	} else {
		return xaireRecordAllocGen(alPut(agen, (base + off), gen), base, (off + 8), limit, gen)
	}
}

// Tail-recursive explicit-stack evacuator for h.arena.exit and h.catch-ret.
// evst = (list mem hp agen asize)
func xaireEvacHrefStep(srcAddr any, dstBase any, off int64, limit int64, tag int64, stk XaaeAnyList, deadGens XaaeGenSet, outerGen int64, evst XaaeAnyList) any {
	if (off >= limit) {
		return xaireEvacFinish(xaireMkHref(dstBase, tag), stk, deadGens, outerGen, evst)
	} else {
		mem := nth(0, evst)
		sw := alGet(mem, (srcAddr + off))
		if alTruthy(xaireTagHeadP(sw, alSym("wval"))) {
			return xaireEvacPush(
				nth(1, sw),
				alCons([]any{alSym("ev-href-slot"), srcAddr, dstBase, off, limit, tag}, stk),
				deadGens,
				outerGen,
				evst,
			)
		} else if (sw == nil) {
			return xaireEvacHrefStep(srcAddr, dstBase, (off + 8), limit, tag, stk, deadGens, outerGen, evst)
		} else {
			nm := alPut(mem, (dstBase + off), sw)
			return xaireEvacHrefStep(
				srcAddr,
				dstBase,
				(off + 8),
				limit,
				tag,
				stk,
				deadGens,
				outerGen,
				[]any{nm, nth(1, evst), nth(2, evst), nth(3, evst)},
			)
		}
	}
}

// Unwinds explicit evacuation continuation frames, rebuilding copied values in the surviving outer generation.
func xaireEvacFinish(val any, stk XaaeAnyList, deadGens XaaeGenSet, outerGen int64, evst XaaeAnyList) (any, any) {
	if (stk == nil) {
		return true, alCons(val, evst)
	} else {
		fr := alHead(stk)
		rem := alTail(stk)
		tag := nth(0, fr)
		if alEq(tag, alSym("ev-aobj")) {
			og := nth(1, fr)
			return xaireEvacFinish(
				func() any { if (og == 0) { return val }; return xaireMkAobj(og, val) }(),
				rem,
				deadGens,
				outerGen,
				evst,
			)
		} else if alEq(tag, alSym("ev-href-slot")) {
			srcAddr := nth(1, fr)
			dstBase := nth(2, fr)
			off := nth(3, fr)
			limit := nth(4, fr)
			htag := nth(5, fr)
			nm := alPut(nth(0, evst), (dstBase + off), []any{alSym("wval"), val})
			nev := []any{nm, nth(1, evst), nth(2, evst), nth(3, evst)}
			return xaireEvacHrefStep(srcAddr, dstBase, (off + 8), limit, htag, rem, deadGens, outerGen, nev)
		} else if alEq(tag, alSym("ev-cons-l")) {
			return xaireEvacPush(
				nth(2, fr),
				alCons([]any{alSym("ev-cons-r"), nth(1, fr), val}, rem),
				deadGens,
				outerGen,
				evst,
			)
		} else if alEq(tag, alSym("ev-cons-r")) {
			p := alCons(nth(2, fr), val)
			return xaireEvacFinish(p, rem, deadGens, outerGen, evst)
		} else if alEq(tag, alSym("ev-vec")) {
			done := alCons(val, nth(2, fr))
			todo := nth(3, fr)
			if (todo == nil) {
				return xaireEvacFinish(xaireListToVec(reverse(done)), rem, deadGens, outerGen, evst)
			} else {
				return xaireEvacPush(
					alHead(todo),
					alCons([]any{alSym("ev-vec"), nth(1, fr), done, alTail(todo)}, rem),
					deadGens,
					outerGen,
					evst,
				)
			}
		} else if alEq(tag, alSym("ev-struct")) {
			done := alCons(val, nth(3, fr))
			todo := nth(4, fr)
			if (todo == nil) {
				return xaireEvacFinish(xaireMkStruct(nth(2, fr), reverse(done)), rem, deadGens, outerGen, evst)
			} else {
				return xaireEvacPush(
					alHead(todo),
					alCons([]any{alSym("ev-struct"), nth(1, fr), nth(2, fr), done, alTail(todo)}, rem),
					deadGens,
					outerGen,
					evst,
				)
			}
		} else if alEq(tag, alSym("ev-clo")) {
			done := alCons(val, nth(3, fr))
			todo := nth(4, fr)
			if (todo == nil) {
				return xaireEvacFinish(xaireMkClo(nth(2, fr), reverse(done)), rem, deadGens, outerGen, evst)
			} else {
				return xaireEvacPush(
					alHead(todo),
					alCons([]any{alSym("ev-clo"), nth(1, fr), nth(2, fr), done, alTail(todo)}, rem),
					deadGens,
					outerGen,
					evst,
				)
			}
		} else if alEq(tag, alSym("ev-fut")) {
			return xaireEvacFinish(xaireMkFut(val), rem, deadGens, outerGen, evst)
		} else if alEq(tag, alSym("ev-map-k")) {
			curPair := nth(1, fr)
			return xaireEvacPush(
				alTail(curPair),
				alCons([]any{alSym("ev-map-v"), val, nth(2, fr), nth(3, fr)}, rem),
				deadGens,
				outerGen,
				evst,
			)
		} else if alEq(tag, alSym("ev-map-v")) {
			done := alCons(alCons(nth(1, fr), val), nth(3, fr))
			todo := nth(2, fr)
			if (todo == nil) {
				return xaireEvacFinish(mapFromPairs(reverse(done)), rem, deadGens, outerGen, evst)
			} else {
				return xaireEvacPush(
					alHead(alHead(todo)),
					alCons([]any{alSym("ev-map-k"), alHead(todo), alTail(todo), done}, rem),
					deadGens,
					outerGen,
					evst,
				)
			}
		} else {
			return xaireEvacFinish(val, rem, deadGens, outerGen, evst)
		}
	}
}

// Extracts a map's entries into an explicit (key . val) list for tail-recursive evacuation and formatting.
func xaireEvacMapPairs[Kt any, Vt any](ks []Kt, m map[Kt]Vt, acc XaaePairList[Kt, Vt]) XaaePairList[Kt, Vt] {
	if (ks == nil) {
		return reverse(acc)
	} else {
		k := alHead(ks)
		return xaireEvacMapPairs(alTail(ks), m, alCons(alCons(k, alGet(m, k)), acc))
	}
}

// Inspects a value during arena evacuation, deep-copying younger-generation aobj/href allocations into outer-gen.
func xaireEvacPush(v any, stk XaaeAnyList, deadGens XaaeGenSet, outerGen int64, evst XaaeAnyList) any {
	if alTruthy(xaireTagHeadP(v, alSym("xaire-aobj"))) {
		gen := nth(1, v)
		pl := nth(2, v)
		if alHas(deadGens, gen) {
			return alValues(nil, []any{
				alSym("trap"),
				"arena-use-after-free",
				alCat("evacuate dead arena generation ", alStr(gen)),
			})
		} else if (gen > outerGen) {
			return xaireEvacPush(pl, alCons([]any{alSym("ev-aobj"), outerGen}, stk), deadGens, outerGen, evst)
		} else {
			return xaireEvacFinish(v, stk, deadGens, outerGen, evst)
		}
	} else if alTruthy(xaireRawP(v)) {
		return xaireEvacFinish(v, stk, deadGens, outerGen, evst)
	} else if alTruthy(xaireTagHeadP(v, alSym("xaire-href"))) {
		addr := nth(1, v)
		htag := nth(2, v)
		agen := nth(2, evst)
		g := alGet(agen, addr)
		if (numberp(g) && alHas(deadGens, g)) {
			return alValues(nil, []any{
				alSym("trap"),
				"arena-use-after-free",
				alCat("evacuate dead arena href 0x", xaireToHex(addr)),
			})
		} else if (numberp(g) && (g > outerGen)) {
			asize := nth(3, evst)
			asz := alMapGetOr(asize, addr, 8)
			hp := nth(1, evst)
			nhp := (hp + asz)
			agen1 := func() any { if (outerGen > 0) { return xaireRecordAllocGen(agen, hp, 0, asz, outerGen) }; return agen }()
			__th_1 := asz
			__th_2 := alPut(asize, hp, __th_1)
			__th_3 := []any{nth(0, evst), nhp, agen1, __th_2}
			return xaireEvacHrefStep(addr, hp, 0, asz, htag, stk, deadGens, outerGen, __th_3)
		} else {
			return xaireEvacFinish(v, stk, deadGens, outerGen, evst)
		}
	} else if alTruthy(xaireTagHeadP(v, alSym("xaire-clo"))) {
		caps := nth(2, v)
		if (caps == nil) {
			return xaireEvacFinish(v, stk, deadGens, outerGen, evst)
		} else {
			return xaireEvacPush(
				alHead(caps),
				alCons([]any{alSym("ev-clo"), 0, nth(1, v), nil, alTail(caps)}, stk),
				deadGens,
				outerGen,
				evst,
			)
		}
	} else if alTruthy(xaireTagHeadP(v, alSym("xaire-fut"))) {
		return xaireEvacPush(nth(1, v), alCons([]any{alSym("ev-fut")}, stk), deadGens, outerGen, evst)
	} else if alTruthy(xaireTagHeadP(v, alSym("xaire-struct"))) {
		fs := nth(2, v)
		if (fs == nil) {
			return xaireEvacFinish(v, stk, deadGens, outerGen, evst)
		} else {
			return xaireEvacPush(
				alHead(fs),
				alCons([]any{alSym("ev-struct"), 0, nth(1, v), nil, alTail(fs)}, stk),
				deadGens,
				outerGen,
				evst,
			)
		}
	} else if pairp(v) {
		return xaireEvacPush(
			alHead(v),
			alCons([]any{alSym("ev-cons-l"), 0, alTail(v)}, stk),
			deadGens,
			outerGen,
			evst,
		)
	} else if vecp(v) {
		xs := xaireVecToList(v)
		if (xs == nil) {
			return xaireEvacFinish(v, stk, deadGens, outerGen, evst)
		} else {
			return xaireEvacPush(
				alHead(xs),
				alCons([]any{alSym("ev-vec"), 0, nil, alTail(xs)}, stk),
				deadGens,
				outerGen,
				evst,
			)
		}
	} else if mapp(v) {
		ks := mapKeys(v)
		if (ks == nil) {
			return xaireEvacFinish(v, stk, deadGens, outerGen, evst)
		} else {
			kvs := xaireEvacMapPairs(ks, v, nil)
			return xaireEvacPush(
				alHead(alHead(kvs)),
				alCons([]any{alSym("ev-map-k"), alHead(kvs), alTail(kvs), nil}, stk),
				deadGens,
				outerGen,
				evst,
			)
		}
	} else {
		return xaireEvacFinish(v, stk, deadGens, outerGen, evst)
	}
}

// Evacuates a list of escaping values (from h.arena.exit or h.catch-ret) out of dying arena generations.
func xaireEvacuateList(vals XaaeAnyList, deadGens XaaeGenSet, outerGen int64, evst XaaeAnyList, acc XaaeAnyList) (any, any) {
	if (vals == nil) {
		return true, alCons(reverse(acc), evst)
	} else {
		ok, res := xaireEvacPush(alHead(vals), nil, deadGens, outerGen, evst)
		if (ok == nil) {
			return nil, res
		} else {
			return xaireEvacuateList(alTail(vals), deadGens, outerGen, alTail(res), alCons(alHead(res), acc))
		}
	}
}

// Canonical formatter (tail-recursive explicit stack)
// Formats a host f64 using canonical lowercase nan, inf, and -inf spellings for non-finite values.
func xaireFmtF64(x float64) string {
	if alTruthy(xaireF64NanP(x)) {
		return "nan"
	} else if (x == xaireF64Inf()) {
		return "inf"
	} else if (x == xaireF64Ninf()) {
		return "-inf"
	} else {
		return f64ToStr(x)
	}
}

// Joins a list of strings with a separator string using tail-recursive accumulation.
func xaireFmtListJoin(xs XaaeStrList, sep string, acc XaaeStrList) string {
	if (xs == nil) {
		return bytesConcat(reverse(acc))
	} else {
		nxt := alTail(xs)
		if (nxt == nil) {
			return bytesConcat(reverse(alCons(alHead(xs), acc)))
		} else {
			return xaireFmtListJoin(nxt, sep, alCons(sep, alCons(alHead(xs), acc)))
		}
	}
}

// Schedules reversed map key:value entries onto the explicit formatter stack.
func xairePushMapFmtRev(rkvs XaaePairList[any, any], stk XaaeFmtStk) XaaeFmtStk {
	if (rkvs == nil) {
		return stk
	} else {
		kv := alHead(rkvs)
		nxt := alTail(rkvs)
		s1 := alCons(alCons(1, alHead(kv)), alCons(alCons(0, ":"), alCons(alCons(1, alTail(kv)), stk)))
		if (nxt == nil) {
			return s1
		} else {
			return xairePushMapFmtRev(nxt, alCons(alCons(0, " "), s1))
		}
	}
}

// Decodes raw f64/f32 bit lanes of a SIMD vector into printable floats before formatting.
func xaireFmtVecElems(ety string, elems XaaeAnyList, acc XaaeAnyList) XaaeAnyList {
	if (elems == nil) {
		return reverse(acc)
	} else {
		el := alHead(elems)
		return xaireFmtVecElems(
			ety,
			alTail(elems),
			alCons(func() any {
				if alEqual(ety, "f64") {
					return xaireBitsToF64(el)
				} else if alEqual(ety, "f32") {
					return xaireBits32ToF64(el)
				} else {
					return el
				}
			}(), acc),
		)
	}
}

// Tail-recursive explicit-stack value printer handling raw AIR values, hrefs, closures, structs, lists, vecs, and maps.
func xaireFmtLoop(stk XaaeFmtStk, out XaaeStrList) string {
	if (stk == nil) {
		return bytesConcat(reverse(out))
	} else {
		top := alHead(stk)
		rem := alTail(stk)
		tag := alHead(top)
		item := alTail(top)
		if (tag == 0) {
			return xaireFmtLoop(rem, alCons(item, out))
		} else if alTruthy(xaireTagHeadP(item, alSym("xaire-aobj"))) {
			return xaireFmtLoop(alCons(alCons(1, nth(2, item)), rem), out)
		} else if alTruthy(xaireTagHeadP(item, alSym("xaire-i64"))) {
			return xaireFmtLoop(rem, alCons(alStr(nth(1, item)), out))
		} else if alTruthy(xaireTagHeadP(item, alSym("xaire-f64"))) {
			return xaireFmtLoop(rem, alCons(xaireFmtF64(nth(1, item)), out))
		} else if alTruthy(xaireTagHeadP(item, alSym("xaire-b1"))) {
			return xaireFmtLoop(
				rem,
				alCons(func() any { if alTruthy(nth(1, item)) { return "t" }; return "nil" }(), out),
			)
		} else if alTruthy(xaireTagHeadP(item, alSym("xaire-ptr"))) {
			return xaireFmtLoop(rem, alCons(alCat("#<ptr 0x", alCat(xaireToHex(nth(1, item)), ">")), out))
		} else if alTruthy(xaireTagHeadP(item, alSym("xaire-href"))) {
			return xaireFmtLoop(
				rem,
				alCons(alCat("#<href 0x", alCat(xaireToHex((nth(1, item) + nth(2, item))), ">")), out),
			)
		} else if alTruthy(xaireTagHeadP(item, alSym("xaire-clo"))) {
			return xaireFmtLoop(rem, alCons(alCat("#<closure ", alCat(nth(1, item), ">")), out))
		} else if alTruthy(xaireTagHeadP(item, alSym("xaire-fut"))) {
			return xaireFmtLoop(rem, alCons("#<future>", out))
		} else if alTruthy(xaireTagHeadP(item, alSym("xaire-hamt-fallback"))) {
			return xaireFmtLoop(rem, alCons("#<hamt-fallback>", out))
		} else if alTruthy(xaireTagHeadP(item, alSym("xaire-struct"))) {
			fs := nth(2, item)
			return xaireFmtLoop(
				xairePushSepItems(fs, alCons(alCons(0, ">"), rem)),
				alCons(alCat("#<struct ", alCat(nth(1, item), " ")), out),
			)
		} else if alTruthy(xaireTagHeadP(item, alSym("xaire-vec"))) {
			es := xaireFmtVecElems(nth(1, item), nth(2, item), nil)
			return xaireFmtLoop(xairePushSepItems(es, alCons(alCons(0, ")"), rem)), alCons("#(", out))
		} else if pairp(item) {
			col := xaireCollectPair(item, nil)
			if ((alTail(col) == nil) && alTruthy(xaireQuoteFormRevP(alHead(col)))) {
				return xaireFmtLoop(alCons(alCons(1, alHead(alHead(col))), rem), alCons("'", out))
			} else {
				return xaireFmtLoop(
					xairePushSepItems(
						reverse(alHead(col)),
						func() any { if (alTail(col) == nil) { return alCons(alCons(0, ")"), rem) }; return alCons(alCons(0, " . "), alCons(alCons(1, alTail(col)), alCons(alCons(0, ")"), rem))) }(),
					),
					alCons("(", out),
				)
			}
		} else if vecp(item) {
			es := xaireVecToList(item)
			return xaireFmtLoop(xairePushSepItems(es, alCons(alCons(0, ")"), rem)), alCons("#(", out))
		} else if mapp(item) {
			ks := mapKeys(item)
			if (ks == nil) {
				return xaireFmtLoop(rem, alCons("#{}", out))
			} else {
				kvs := xaireMapPlainPairs(item)
				return xaireFmtLoop(xairePushMapFmtRev(reverse(kvs), alCons(alCons(0, "}"), rem)), alCons("#{", out))
			}
		} else if f64p(item) {
			return xaireFmtLoop(rem, alCons(xaireFmtF64(item), out))
		} else {
			return xaireFmtLoop(rem, alCons(formatSexp(item), out))
		}
	}
}

// True when reversed proper-list elements spell `(quote x)`, which the native printer abbreviates as `'x`.
func xaireQuoteFormRevP(ritems XaaeAnyList) bool {
	return (pairp(ritems) &&
		pairp(alTail(ritems)) &&
		(alTail(alTail(ritems)) == nil) &&
		alEq(alHead(alTail(ritems)), alSym("quote")))
}

// Walks a cons spine (unwrapping arena objects) to separate list elements from any non-nil dotted tail.
func xaireCollectPair(p any, acc XaaeAnyList) struct{ Head XaaeAnyList; Tail any } {
	if alTruthy(xaireTagHeadP(p, alSym("xaire-aobj"))) {
		return xaireCollectPair(nth(2, p), acc)
	} else if (pairp(p) && (!alTruthy(xaireRawP(p))) && (!alTruthy(xaireSpecialValP(p)))) {
		return xaireCollectPair(alTail(p), alCons(alHead(p), acc))
	} else {
		return alCons(acc, p)
	}
}

// Pushes reversed items separated by space tokens onto the explicit formatter stack.
func xairePushSepItemsRev(ritems XaaeAnyList, stk XaaeFmtStk) XaaeFmtStk {
	if (ritems == nil) {
		return stk
	} else {
		it := alHead(ritems)
		nxt := alTail(ritems)
		s1 := alCons(alCons(1, it), stk)
		if (nxt == nil) {
			return s1
		} else {
			return xairePushSepItemsRev(nxt, alCons(alCons(0, " "), s1))
		}
	}
}

// Schedules a sequence of values onto the formatter stack in forward order with space separators.
func xairePushSepItems(items XaaeAnyList, stk XaaeFmtStk) XaaeFmtStk {
	return xairePushSepItemsRev(reverse(items), stk)
}

// Formats any interpreter runtime value into its canonical printable string representation.
func xaireFormatVal(v any) string {
	return xaireFmtLoop([]any{alCons(1, v)}, nil)
}

// Kind info: (list kind-num tag)
func xaireKindInfo(name string) XaaeIntList {
	if alEqual(name, "pair") {
		return []any{8, 1}
	} else if alEqual(name, "string") {
		return []any{16, 2}
	} else if alEqual(name, "symbol") {
		return []any{24, 3}
	} else if alEqual(name, "closure") {
		return []any{32, 4}
	} else if alEqual(name, "cell") {
		return []any{40, 5}
	} else if alEqual(name, "bigint") {
		return []any{48, 6}
	} else if alEqual(name, "f64-vec") {
		return []any{56, 5}
	} else if alEqual(name, "pid") {
		return []any{72, 5}
	} else if alEqual(name, "f32-vec") {
		return []any{88, 5}
	} else if alEqual(name, "vec") {
		return []any{104, 5}
	} else if alEqual(name, "raw-f64-struct") {
		return []any{120, 5}
	} else if alEqual(name, "i64-vec") {
		return []any{136, 5}
	} else if alEqual(name, "raw-i64-struct") {
		return []any{152, 5}
	} else if alEqual(name, "map") {
		return []any{168, 5}
	} else if alEqual(name, "future") {
		return []any{176, 5}
	} else if alEqual(name, "i32-vec") {
		return []any{184, 5}
	} else if alEqual(name, "slice") {
		return []any{200, 5}
	} else if alEqual(name, "strbuf") {
		return []any{208, 5}
	} else if alEqual(name, "f64") {
		return []any{216, 5}
	} else if alEqual(name, "hnode") {
		return []any{232, 5}
	} else if alEqual(name, "u8-vec") {
		return []any{248, 5}
	} else {
		return nil
	}
}

// Maps a Thread Context (TC) slot name to its byte offset and GC-root boolean flag per the Alien runtime ABI.
func xaireTcSlotInfo(name string) XaaeAnyList {
	if alEqual(name, "base") {
		return []any{0, nil}
	} else if alEqual(name, "thread-kind") {
		return []any{8, nil}
	} else if alEqual(name, "nursery-start") {
		return []any{16, nil}
	} else if alEqual(name, "nursery-end") {
		return []any{24, nil}
	} else if alEqual(name, "nursery-size") {
		return []any{32, nil}
	} else if alEqual(name, "old-start") {
		return []any{40, nil}
	} else if alEqual(name, "old-end") {
		return []any{48, nil}
	} else if alEqual(name, "old-bump") {
		return []any{56, nil}
	} else if alEqual(name, "old-alt-start") {
		return []any{64, nil}
	} else if alEqual(name, "old-alt-end") {
		return []any{72, nil}
	} else if alEqual(name, "semi-size") {
		return []any{80, nil}
	} else if alEqual(name, "is-major") {
		return []any{96, nil}
	} else if alEqual(name, "weak-sym-head") {
		return []any{104, nil}
	} else if alEqual(name, "weak-sym-dirty") {
		return []any{112, nil}
	} else if alEqual(name, "remset-buf") {
		return []any{120, nil}
	} else if alEqual(name, "remset-count") {
		return []any{128, nil}
	} else if alEqual(name, "remset-cap") {
		return []any{136, nil}
	} else if alEqual(name, "gc-minor-cnt") {
		return []any{144, nil}
	} else if alEqual(name, "gc-major-cnt") {
		return []any{152, nil}
	} else if alEqual(name, "gc-bytes-alloc") {
		return []any{160, nil}
	} else if alEqual(name, "gc-bytes-live") {
		return []any{168, nil}
	} else if alEqual(name, "extra-argc") {
		return []any{200, nil}
	} else if alEqual(name, "catch-top") {
		return []any{208, nil}
	} else if alEqual(name, "mv-count") {
		return []any{216, nil}
	} else if alEqual(name, "mv-marker") {
		return []any{224, nil}
	} else if alEqual(name, "mv-roots") {
		return []any{232, true}
	} else if alEqual(name, "non-main") {
		return []any{272, nil}
	} else if alEqual(name, "jit-roots") {
		return []any{280, true}
	} else if alEqual(name, "sandbox") {
		return []any{320, nil}
	} else if alEqual(name, "jit-chain") {
		return []any{400, true}
	} else if alEqual(name, "equal-depth") {
		return []any{440, nil}
	} else if alEqual(name, "fmt-depth") {
		return []any{448, nil}
	} else if alEqual(name, "caps-mask") {
		return []any{496, nil}
	} else if alEqual(name, "stack-limit") {
		return []any{504, nil}
	} else if alEqual(name, "extra-args") {
		return []any{512, true}
	} else if alEqual(name, "catch-records") {
		return []any{8704, nil}
	} else if alEqual(name, "arena-stack") {
		return []any{63424, nil}
	} else if alEqual(name, "sb-stack-limit") {
		return []any{65472, nil}
	} else if alEqual(name, "root-stash") {
		return []any{65480, true}
	} else if alEqual(name, "arena-base") {
		return []any{65488, nil}
	} else if alEqual(name, "arena-depth") {
		return []any{65496, nil}
	} else if alEqual(name, "errbuf") {
		return []any{65536, nil}
	} else if alEqual(name, "efw") {
		return []any{66560, nil}
	} else if alEqual(name, "ffi-saved-hp") {
		return []any{70016, nil}
	} else if alEqual(name, "ffi-saved-hl") {
		return []any{70024, nil}
	} else if alEqual(name, "ffi-host-gs") {
		return []any{70032, nil}
	} else if alEqual(name, "ffi-depth") {
		return []any{70040, nil}
	} else if alEqual(name, "ffi-last-err") {
		return []any{70048, nil}
	} else if alEqual(name, "ffi-saved-fp") {
		return []any{70056, nil}
	} else if alEqual(name, "ffi-cleanup-top") {
		return []any{70064, nil}
	} else if alEqual(name, "ffi-tramp-prev") {
		return []any{70072, nil}
	} else {
		return nil
	}
}

// Returns the qword array capacity of a named TC slot for bounds-checking indexed l.tc.load/l.tc.store.
func xaireTcSlotQwords(name string) int64 {
	if alEqual(name, "mv-roots") {
		return 4
	} else if alEqual(name, "extra-args") {
		return 1024
	} else if alEqual(name, "jit-roots") {
		return 2
	} else if alEqual(name, "sandbox") {
		return 10
	} else if alEqual(name, "catch-records") {
		return 6836
	} else if alEqual(name, "arena-stack") {
		return 256
	} else if alEqual(name, "errbuf") {
		return 128
	} else if alEqual(name, "efw") {
		return 8
	} else if (!(xaireTcSlotInfo(name) == nil)) {
		return 1
	} else {
		return 0
	}
}

// Computes the 3-bit Alien runtime tag (0..7, or -1 for raw values) of a dereferenced value for (tag N) fact checks.
func xaireValTag(v any, deadGens XaaeGenSet, mem XaaeMemMap) (any, any) {
	ok, dv := xaireDeref(v, deadGens)
	if (ok == nil) {
		return nil, dv
	} else {
		return true, func() any {
			if alTruthy(xaireRawP(dv)) {
				return -1
			} else if alTruthy(xaireTagHeadP(dv, alSym("xaire-href"))) {
				return nth(2, dv)
			} else if alTruthy(xaireFixnumP(dv)) {
				return 0
			} else if numberp(dv) {
				return 6
			} else if (dv == nil) {
				return 7
			} else if stringp(dv) {
				return 2
			} else if symbolp(dv) {
				return 3
			} else if alTruthy(xaireTagHeadP(dv, alSym("xaire-clo"))) {
				return 4
			} else if alTruthy(xaireTagHeadP(dv, alSym("xaire-fut"))) {
				return 5
			} else if alTruthy(xaireTagHeadP(dv, alSym("xaire-struct"))) {
				return 5
			} else if alTruthy(xaireTagHeadP(dv, alSym("xaire-hamt-fallback"))) {
				return 5
			} else if pairp(dv) {
				return 1
			} else if (vecp(dv) ||
				mapp(dv) ||
				f64p(dv) ||
				f64Vecp(dv) ||
				f32Vecp(dv) ||
				i64Vecp(dv) ||
				i32Vecp(dv) ||
				u8Vecp(dv) ||
				alTruthy(slicep(dv)) ||
				alTruthy(strbufp(dv)) ||
				alTruthy(pidp(dv)) ||
				alTruthy(futurep(dv))) {
				return 5
			} else {
				return -1
			}
		}()
	}
}

// Reads the masked object-kind subtag (bits 3..7) from an AIR-L heap object's header word at its base address.
func xaireHrefHdrKind(addr any, mem XaaeMemMap) any {
	w := alGet(mem, addr)
	if (w == nil) {
		return nil
	} else if alTruthy(xaireTagHeadP(w, alSym("wraw"))) {
		return (alMod(nth(1, w), 256) & 248)
	} else if numberp(w) {
		return (alMod(w, 256) & 248)
	} else {
		return nil
	}
}

// Recognizes special guard categories (fix, nil, number, list) alongside heap-header kinds.
func xaireGuardKindP(k any) bool {
	return (stringp(k) &&
		((!(xaireKindInfo(k) == nil)) ||
			alEqual(k, "fix") ||
			alEqual(k, "nil") ||
			alEqual(k, "number") ||
			alEqual(k, "list")))
}

// Checks whether a dereferenced value or heap href matches an AIR kind name (fix, nil, number, list, pair, vec, etc.).
func xaireValIsKindP(v any, kname string, deadGens XaaeGenSet, mem XaaeMemMap) any {
	ok, dv := xaireDeref(v, deadGens)
	if (ok == nil) {
		return alValues(nil, dv)
	} else if alEqual(kname, "fix") {
		return alValues(true, xaireFixnumP(dv))
	} else if alEqual(kname, "nil") {
		return alValues(true, (dv == nil))
	} else if alEqual(kname, "number") {
		return alValues(true, func() any {
			if alTruthy(xaireTagHeadP(dv, alSym("xaire-href"))) {
				tg := nth(2, dv)
				hk := xaireHrefHdrKind(nth(1, dv), mem)
				return ((tg == 6) || ((tg == 5) && numberp(hk) && (hk == 216)))
			} else {
				return (numberp(dv) || f64p(dv))
			}
		}())
	} else if alEqual(kname, "list") {
		return alValues(true, func() any {
			if alTruthy(xaireTagHeadP(dv, alSym("xaire-href"))) {
				return (nth(2, dv) == 1)
			} else {
				return ((dv == nil) || (pairp(dv) && (!alTruthy(xaireRawP(dv))) && (!alTruthy(xaireSpecialValP(dv)))))
			}
		}())
	} else if alTruthy(xaireTagHeadP(dv, alSym("xaire-href"))) {
		ki := xaireKindInfo(kname)
		addr := nth(1, dv)
		tg := nth(2, dv)
		hk := xaireHrefHdrKind(addr, mem)
		return alValues(true, func() any { if alEqual(kname, "vec") { return ((tg == 5) && numberp(hk) && ((hk == 104) || (hk == 120) || (hk == 152))) }; return ((!(ki == nil)) && (tg == nth(1, ki)) && numberp(hk) && (hk == nth(0, ki))) }())
	} else {
		return alValues(true, func() any {
			if alTruthy(xaireRawP(dv)) {
				return nil
			} else if alEqual(kname, "pair") {
				return (pairp(dv) && (!alTruthy(xaireSpecialValP(dv))))
			} else if alEqual(kname, "string") {
				return stringp(dv)
			} else if alEqual(kname, "symbol") {
				return ((!(dv == nil)) && symbolp(dv))
			} else if alEqual(kname, "closure") {
				return xaireTagHeadP(dv, alSym("xaire-clo"))
			} else if alEqual(kname, "bigint") {
				return (numberp(dv) && (!alTruthy(xaireFixnumP(dv))))
			} else if alEqual(kname, "f64-vec") {
				return f64Vecp(dv)
			} else if alEqual(kname, "pid") {
				return pidp(dv)
			} else if alEqual(kname, "f32-vec") {
				return f32Vecp(dv)
			} else if alEqual(kname, "vec") {
				return alOr(
					vecp(dv),
					func() any {
						return alAnd(
							xaireTagHeadP(dv, alSym("xaire-struct")),
							func() any {
								return (alEqual(nth(1, dv), "vec") ||
									alEqual(nth(1, dv), "raw-f64-struct") ||
									alEqual(nth(1, dv), "raw-i64-struct"))
							},
						)
					},
				)
			} else if alEqual(kname, "raw-f64-struct") {
				return alAnd(
					xaireTagHeadP(dv, alSym("xaire-struct")),
					func() any {
						return alEqual(nth(1, dv), "raw-f64-struct")
					},
				)
			} else if alEqual(kname, "i64-vec") {
				return i64Vecp(dv)
			} else if alEqual(kname, "raw-i64-struct") {
				return alAnd(
					xaireTagHeadP(dv, alSym("xaire-struct")),
					func() any {
						return alEqual(nth(1, dv), "raw-i64-struct")
					},
				)
			} else if alEqual(kname, "map") {
				return mapp(dv)
			} else if alEqual(kname, "future") {
				return alOr(futurep(dv), func() any { return xaireTagHeadP(dv, alSym("xaire-fut")) })
			} else if alEqual(kname, "i32-vec") {
				return i32Vecp(dv)
			} else if alEqual(kname, "slice") {
				return slicep(dv)
			} else if alEqual(kname, "strbuf") {
				return strbufp(dv)
			} else if alEqual(kname, "f64") {
				return f64p(dv)
			} else if alEqual(kname, "u8-vec") {
				return u8Vecp(dv)
			} else if alEqual(kname, "cell") {
				return alAnd(
					xaireTagHeadP(dv, alSym("xaire-struct")),
					func() any {
						return alEqual(nth(1, dv), "cell")
					},
				)
			} else if alEqual(kname, "hnode") {
				return alAnd(
					xaireTagHeadP(dv, alSym("xaire-struct")),
					func() any {
						return alEqual(nth(1, dv), "hnode")
					},
				)
			} else {
				return nil
			}
		}())
	}
}

// Computes logical length of a collection, string, struct, href, or list for dynamic (len-of ...) fact verification.
func xaireValLen(v any, deadGens XaaeGenSet, mem XaaeMemMap) any {
	ok, dv := xaireDeref(v, deadGens)
	if (ok == nil) {
		return alValues(nil, dv)
	} else if vecp(dv) {
		return alValues(true, alLen(dv))
	} else if stringp(dv) {
		return alValues(true, alLen(dv))
	} else if mapp(dv) {
		return alValues(true, xaireMapCount(dv))
	} else if f64Vecp(dv) {
		return alValues(true, alLen(dv))
	} else if f32Vecp(dv) {
		return alValues(true, alLen(dv))
	} else if i64Vecp(dv) {
		return alValues(true, alLen(dv))
	} else if i32Vecp(dv) {
		return alValues(true, alLen(dv))
	} else if u8Vecp(dv) {
		return alValues(true, alLen(dv))
	} else if alTruthy(slicep(dv)) {
		return alValues(true, alLen(dv))
	} else if alTruthy(xaireTagHeadP(dv, alSym("xaire-struct"))) {
		return alValues(true, xaireListLen(nth(2, dv)))
	} else if (alTruthy(xaireTagHeadP(dv, alSym("xaire-href"))) && (!(mem == nil))) {
		addr := nth(1, dv)
		htag := nth(2, dv)
		if (htag == 1) {
			okl, rlen := xaireRtListLength(dv, deadGens, mem, 0)
			if (okl == nil) {
				return alValues(nil, rlen)
			} else {
				return alValues(true, alHead(rlen))
			}
		} else if (htag == 5) {
			hk := xaireHrefHdrKind(addr, mem)
			if (alEqual(hk, 104) ||
				alEqual(hk, 168) ||
				alEqual(hk, 56) ||
				alEqual(hk, 88) ||
				alEqual(hk, 136) ||
				alEqual(hk, 184) ||
				alEqual(hk, 248)) {
				return alValues(true, xaireUnwrapInt(xaireMemLoad(mem, (addr + 8), "i64")))
			} else if (alEqual(hk, 120) || alEqual(hk, 152)) {
				return alValues(true, alDiv((xaireHrefTotb(addr, mem) - 8), 8))
			} else if alEqual(hk, 200) {
				return alValues(true, xaireUnwrapInt(xaireMemLoad(mem, (addr + 24), "i64")))
			} else {
				return alValues(true, nil)
			}
		} else {
			return alValues(true, nil)
		}
	} else if (pairp(dv) && (!alTruthy(xaireRawP(dv))) && (!alTruthy(xaireSpecialValP(dv)))) {
		return xaireListLenDeref(dv, deadGens, 0)
	} else if (dv == nil) {
		return alValues(true, 0)
	} else {
		return alValues(true, nil)
	}
}

// Dynamically verifies a single AIR §4.2 fact (fix, nonzero, kind, tag, range, len-of) under --check-facts.
func xaireCheckFact(v any, fact any, env XaaeEnvMap, deadGens XaaeGenSet, mem XaaeMemMap, ctx string) any {
	ok0, dv := xaireDeref(v, deadGens)
	if (ok0 == nil) {
		return alValues(nil, dv)
	} else if stringp(fact) {
		if alEqual(fact, "fix") {
			if alTruthy(xaireFixnumP(dv)) {
				return alValues(true, nil)
			} else {
				return alValues(nil, []any{alSym("fact-fail"), alCat(ctx, ": expected fix, got ", xaireFormatVal(v))})
			}
		} else if alEqual(fact, "nonzero") {
			nv := xaireUnwrapStrictInt(dv)
			fv := xaireUnwrapF64(dv)
			if numberp(nv) {
				if (!(nv == 0)) {
					return alValues(true, nil)
				} else {
					return alValues(nil, []any{alSym("fact-fail"), alCat(ctx, ": expected nonzero, got 0")})
				}
			} else if f64p(fv) {
				if (!(fv == f64(0))) {
					return alValues(true, nil)
				} else {
					return alValues(nil, []any{alSym("fact-fail"), alCat(ctx, ": expected nonzero f64, got 0.0")})
				}
			} else {
				return alValues(nil, []any{alSym("fact-fail"), alCat(ctx, ": nonzero on non-numeric ", xaireFormatVal(v))})
			}
		} else {
			return alValues(true, nil)
		}
	} else if pairp(fact) {
		hd := alHead(fact)
		if alEqual(hd, "kind") {
			k := nth(1, fact)
			ok, res := xaireValIsKindP(dv, k, deadGens, mem)
			if (ok == nil) {
				return alValues(nil, res)
			} else if alTruthy(res) {
				return alValues(true, nil)
			} else {
				return alValues(nil, []any{
					alSym("fact-fail"),
					alCat(ctx, ": expected (kind ", alCat(k, alCat("), got ", xaireFormatVal(v)))),
				})
			}
		} else if alEqual(hd, "tag") {
			tg := nth(1, fact)
			ok, actual := xaireValTag(dv, deadGens, mem)
			if (ok == nil) {
				return alValues(nil, actual)
			} else if (actual == tg) {
				return alValues(true, nil)
			} else {
				return alValues(nil, []any{
					alSym("fact-fail"),
					alCat(ctx, ": expected (tag ", alCat(alStr(tg), alCat("), got tag ", alStr(actual)))),
				})
			}
		} else if alEqual(hd, "range") {
			lo := nth(1, fact)
			hi := nth(2, fact)
			nv := xaireUnwrapStrictInt(dv)
			if (numberp(nv) && (nv >= lo) && (nv <= hi)) {
				return alValues(true, nil)
			} else {
				return alValues(nil, []any{
					alSym("fact-fail"),
					alCat(ctx, ": expected (range ", alCat(alStr(lo), alCat(" ", alCat(alStr(hi), alCat("), got ", xaireFormatVal(v)))))),
				})
			}
		} else if alEqual(hd, "len-of") {
			tname := nth(1, fact)
			nv := xaireUnwrapStrictInt(dv)
			th := alHas(env, tname)
			if (!alTruthy(th)) {
				return alValues(nil, []any{alSym("fact-fail"), alCat(ctx, ": len-of target not in scope: ", tname)})
			} else {
				ok, tlen := xaireValLen(alGet(env, tname), deadGens, mem)
				if (ok == nil) {
					return alValues(nil, tlen)
				} else if (numberp(nv) && numberp(tlen) && (nv == tlen)) {
					return alValues(true, nil)
				} else {
					return alValues(nil, []any{
						alSym("fact-fail"),
						alCat(ctx, ": expected (len-of ", alCat(tname, alCat(")=", alCat(alStr(tlen), alCat(", got ", xaireFormatVal(v)))))),
					})
				}
			}
		} else {
			return alValues(true, nil)
		}
	} else {
		return alValues(true, nil)
	}
}

// Checks a list of AIR facts against a value, halting on the first fact-fail or dead-arena trap.
func xaireCheckFactsList(v any, facts XaaeAnyList, env XaaeEnvMap, deadGens XaaeGenSet, mem XaaeMemMap, ctx string) (any, any) {
	if (facts == nil) {
		return true, nil
	} else {
		ok, err := xaireCheckFact(v, alHead(facts), env, deadGens, mem, ctx)
		if (ok == nil) {
			return nil, err
		} else {
			return xaireCheckFactsList(v, alTail(facts), env, deadGens, mem, ctx)
		}
	}
}

// Initial virtual heap bump pointer (0x10000000) above the raw data segment.
func xaireHpInit() int64 {
	return 268435456
}

// Initializes the simulated Thread Context map with nursery bounds, caps-mask, and virtual stack pointer.
func xaireTcInit() XaaeMemMap {
	tc := map[any]any{}
	tc_2 := alPut(tc, 0, 0)
	tc_3 := alPut(tc_2, 16, 268435456)
	tc_4 := alPut(tc_3, 24, 268500992)
	tc_5 := alPut(tc_4, 32, 65536)
	tc_6 := alPut(tc_5, 200, 0)
	tc_7 := alPut(tc_6, 208, 0)
	tc_8 := alPut(tc_7, 216, 0)
	tc_9 := alPut(tc_8, 496, 1023)
	tc_10 := alPut(tc_9, 65496, 0)
	tc_11 := alPut(tc_10, -1, 268500992)
	tc_12 := alPut(tc_11, -2, 536870912)
	return tc_12
}

// Encodes a runtime value into its 64-bit tagged Alien machine word representation (nil=7, t=19, fixnum<<3, href|tag).
func xaireValToWord64(v any) any {
	if alTruthy(xaireTagHeadP(v, alSym("xaire-href"))) {
		return xaireUwrap((nth(1, v) + nth(2, v)), 64)
	} else if alTruthy(xaireTagHeadP(v, alSym("xaire-ptr"))) {
		return nth(1, v)
	} else if alTruthy(xaireTagHeadP(v, alSym("xaire-i64"))) {
		return xaireUwrap(nth(1, v), 64)
	} else if alTruthy(xaireTagHeadP(v, alSym("xaire-f64"))) {
		return xaireF64ToBits(nth(1, v))
	} else if alTruthy(xaireTagHeadP(v, alSym("xaire-b1"))) {
		if alTruthy(nth(1, v)) {
			return 1
		} else {
			return 0
		}
	} else if (v == nil) {
		return 7
	} else if alEq(v, true) {
		return 19
	} else if alTruthy(xaireFixnumP(v)) {
		return xaireUwrap((v * 8), 64)
	} else if f64p(v) {
		return xaireF64ToBits(v)
	} else {
		return 0
	}
}

// Decodes a 64-bit tagged Alien machine word back into nil, t, a signed fixnum, or a tagged heap href.
func xaireWord64ToVal(u64 any) any {
	tg := alMod(u64, 8)
	if (u64 == 7) {
		return nil
	} else if (u64 == 19) {
		return true
	} else if (tg == 0) {
		return alDiv(xaireI64Wrap(u64), 8)
	} else {
		return xaireMkHref((u64 - tg), tg)
	}
}

// Decode as a signed word, then arithmetically shift past the three tag bits.
// This also discards nonzero tag bits on inputs that were not already aligned.
func xaireFixWordToVal(w any) any {
	n := xaireI64Wrap(w)
	if alTruthy(xaireFixnumP(n)) {
		return alShr(n, 3)
	} else {
		return alDiv(n, 8)
	}
}

// Extracts a 64-bit unsigned integer from a virtual-memory word cell (wraw, wval, or bare int).
func xaireWordAsU64(w any) any {
	if (w == nil) {
		return 0
	} else if alTruthy(xaireTagHeadP(w, alSym("wraw"))) {
		return nth(1, w)
	} else if alTruthy(xaireTagHeadP(w, alSym("wval"))) {
		return xaireValToWord64(nth(1, w))
	} else if numberp(w) {
		return xaireUwrap(w, 64)
	} else {
		return 0
	}
}

// Extracts a boxed runtime value from a virtual-memory word cell, preserving host objects stored as wval.
func xaireWordAsVal(w any) any {
	if (w == nil) {
		return nil
	} else if alTruthy(xaireTagHeadP(w, alSym("wval"))) {
		return nth(1, w)
	} else if alTruthy(xaireTagHeadP(w, alSym("wraw"))) {
		return xaireWord64ToVal(nth(1, w))
	} else if numberp(w) {
		return xaireWord64ToVal(xaireUwrap(w, 64))
	} else {
		return w
	}
}

// Reads a single byte from an arbitrary byte address inside the 8-byte-aligned word memory map.
func xaireReadByte(mem XaaeMemMap, addr any) int64 {
	off := alMod(addr, 8)
	waddr := (addr - off)
	u := xaireWordAsU64(alGet(mem, waddr))
	return alMod(alDiv(u, xairePow2((off * 8))), 256)
}

// Updates a single byte inside an 8-byte word cell, converting the touched word into raw wraw bits.
func xaireWriteByte(mem XaaeMemMap, addr any, b any) XaaeMemMap {
	off := alMod(addr, 8)
	waddr := (addr - off)
	u := xaireWordAsU64(alGet(mem, waddr))
	sh := xairePow2((off * 8))
	oldb := alMod(alDiv(u, sh), 256)
	nu := ((u - (oldb * sh)) + (alMod(b, 256) * sh))
	return alPut(mem, waddr, []any{alSym("wraw"), nu})
}

// Tail-recursively reads n little-endian bytes from virtual memory into an unsigned integer.
func xaireReadBytesLeLoop(mem XaaeMemMap, addr any, i int64, n int64, acc any) any {
	if (i >= n) {
		return acc
	} else {
		b := xaireReadByte(mem, (addr + i))
		return xaireReadBytesLeLoop(mem, addr, alWrap((i + 1)), n, (acc + (b * xairePow2((i * 8)))))
	}
}

// Tail-recursively writes the low n little-endian bytes of an unsigned integer into virtual memory.
func xaireWriteBytesLeLoop(mem XaaeMemMap, addr any, u any, i int64, n int64) XaaeMemMap {
	if (i >= n) {
		return mem
	} else {
		return xaireWriteBytesLeLoop(
			xaireWriteByte(mem, (addr + i), alMod(u, 256)),
			addr,
			alDiv(u, 256),
			alWrap((i + 1)),
			n,
		)
	}
}

// Loads a typed AIR value (val, ptr, f64, f32, b1, i64..i8) from virtual memory, preserving wval on aligned val loads.
func xaireMemLoad(mem XaaeMemMap, addr any, ty any) any {
	if (alEqual(ty, "val") && (alMod(addr, 8) == 0)) {
		return xaireWordAsVal(alGet(mem, addr))
	} else if alEqual(ty, "val") {
		return xaireWord64ToVal(xaireReadBytesLeLoop(mem, addr, 0, 8, 0))
	} else if alEqual(ty, "ptr") {
		u := func() any { if (alMod(addr, 8) == 0) { return xaireWordAsU64(alGet(mem, addr)) }; return xaireReadBytesLeLoop(mem, addr, 0, 8, 0) }()
		return xaireMkPtr(u)
	} else if alEqual(ty, "f64") {
		u := func() any { if (alMod(addr, 8) == 0) { return xaireWordAsU64(alGet(mem, addr)) }; return xaireReadBytesLeLoop(mem, addr, 0, 8, 0) }()
		return xaireMkF64(xaireBitsToF64(u))
	} else if alEqual(ty, "f32") {
		u := xaireReadBytesLeLoop(mem, addr, 0, 4, 0)
		return xaireMkF64(xaireBits32ToF64(u))
	} else if alEqual(ty, "b1") {
		b := xaireReadByte(mem, addr)
		return xaireMkB1((!(b == 0)))
	} else if alEqual(ty, "i64") {
		u := func() any { if (alMod(addr, 8) == 0) { return xaireWordAsU64(alGet(mem, addr)) }; return xaireReadBytesLeLoop(mem, addr, 0, 8, 0) }()
		return xaireMkI64(u)
	} else if (alEqual(ty, "i32") || alEqual(ty, "i16") || alEqual(ty, "i8")) {
		w := xaireTypeBits(ty)
		nb := alDiv(w, 8)
		u := xaireReadBytesLeLoop(mem, addr, 0, nb, 0)
		return xaireMkIntTyped(u, ty)
	} else {
		return xaireMkI64(xaireReadBytesLeLoop(mem, addr, 0, 8, 0))
	}
}

// Stores a typed AIR value into virtual memory, using wval for aligned val stores and little-endian bytes otherwise.
func xaireMemStore(mem XaaeMemMap, addr any, ty any, v any) XaaeMemMap {
	if (alEqual(ty, "val") && (alMod(addr, 8) == 0)) {
		return alPut(mem, addr, []any{alSym("wval"), v})
	} else if alEqual(ty, "val") {
		return xaireWriteBytesLeLoop(mem, addr, xaireValToWord64(v), 0, 8)
	} else if alEqual(ty, "ptr") {
		u := xaireUwrap(xaireUnwrapInt(v), 64)
		if (alMod(addr, 8) == 0) {
			return alPut(mem, addr, []any{alSym("wraw"), u})
		} else {
			return xaireWriteBytesLeLoop(mem, addr, u, 0, 8)
		}
	} else if alEqual(ty, "f64") {
		u := xaireF64ToBits(xaireUnwrapF64(v))
		if (alMod(addr, 8) == 0) {
			return alPut(mem, addr, []any{alSym("wraw"), u})
		} else {
			return xaireWriteBytesLeLoop(mem, addr, u, 0, 8)
		}
	} else if alEqual(ty, "f32") {
		u := xaireF64ToBits32(xaireUnwrapF64(v))
		return xaireWriteBytesLeLoop(mem, addr, u, 0, 4)
	} else if alEqual(ty, "b1") {
		return xaireWriteByte(mem, addr, func() any { if alTruthy(xaireB1TrueP(v)) { return 1 }; return 0 }())
	} else if alEqual(ty, "i64") {
		u := xaireUwrap(xaireUnwrapInt(v), 64)
		if (alMod(addr, 8) == 0) {
			return alPut(mem, addr, []any{alSym("wraw"), u})
		} else {
			return xaireWriteBytesLeLoop(mem, addr, u, 0, 8)
		}
	} else if (alEqual(ty, "i32") || alEqual(ty, "i16") || alEqual(ty, "i8")) {
		w := xaireTypeBits(ty)
		nb := alDiv(w, 8)
		u := xaireUwrap(xaireUnwrapInt(v), w)
		return xaireWriteBytesLeLoop(mem, addr, u, 0, nb)
	} else {
		return xaireWriteBytesLeLoop(mem, addr, xaireUwrap(xaireUnwrapInt(v), 64), 0, 8)
	}
}

// Validates that the stored value matches the float or integer/pointer memory type before calling xaire-mem-store.
func xaireMemStoreSafe(mem XaaeMemMap, addr any, ty any, v any, op string) any {
	if (alEqual(ty, "f64") || alEqual(ty, "f32")) {
		fv := xaireUnwrapF64(v)
		if f64p(fv) {
			return alValues(true, xaireMemStore(mem, addr, ty, v))
		} else {
			return alValues(nil, []any{alSym("trap"), "type", alCat(op, ": expected f64 for ", alCat(ty, " store"))})
		}
	} else if (alEqual(ty, "ptr") ||
		alEqual(ty, "i64") ||
		alEqual(ty, "i32") ||
		alEqual(ty, "i16") ||
		alEqual(ty, "i8")) {
		iv := xaireUnwrapInt(v)
		if numberp(iv) {
			return alValues(true, xaireMemStore(mem, addr, ty, v))
		} else {
			return alValues(nil, []any{alSym("trap"), "type", alCat(op, ": expected int/ptr for ", alCat(ty, " store"))})
		}
	} else {
		return alValues(true, xaireMemStore(mem, addr, ty, v))
	}
}

// Checks whether the 8-byte word containing an address belongs to a dead arena generation, trapping on UAF.
func xaireCheckAddrLive(addr any, deadGens XaaeGenSet, allocGens XaaeIntMap) (any, any) {
	aligned := (addr - alMod(addr, 8))
	agen := alGet(allocGens, aligned)
	if (numberp(agen) && alHas(deadGens, agen)) {
		return nil, []any{
			alSym("trap"),
			"arena-use-after-free",
			alCat("access to dead arena address 0x", xaireToHex(addr)),
		}
	} else {
		return true, addr
	}
}

// Extracts an effective base address from a ptr, tag-folded href (base + tag), or int and verifies arena liveness.
func xaireBaseAddr(base any, deadGens XaaeGenSet, allocGens XaaeIntMap) (any, any) {
	ok, dv := xaireDeref(base, deadGens)
	if (ok == nil) {
		return nil, dv
	} else {
		addr := func() any {
			if alTruthy(xaireTagHeadP(dv, alSym("xaire-ptr"))) {
				return nth(1, dv)
			} else if alTruthy(xaireTagHeadP(dv, alSym("xaire-href"))) {
				return (nth(1, dv) + nth(2, dv))
			} else if numberp(dv) {
				return dv
			} else {
				return nil
			}
		}()
		if (addr == nil) {
			return nil, []any{alSym("trap"), "type", alCat("expected ptr/val address, got ", xaireFormatVal(base))}
		} else {
			return xaireCheckAddrLive(addr, deadGens, allocGens)
		}
	}
}

// Forward word-granularity copy loop preserving wval boxed entries when src, dst, and length are 8-byte aligned.
func xaireMemcpyWordsLoop(mem XaaeMemMap, dst any, src any, i any, n any) XaaeMemMap {
	if (i >= n) {
		return mem
	} else {
		w := alGet(mem, (src + i))
		nm := func() any { if (w == nil) { return alDel(mem, (dst + i)) }; return alPut(mem, (dst + i), w) }()
		return xaireMemcpyWordsLoop(nm, dst, src, (i + 8), n)
	}
}

// Zero-initializes 8-byte words across an allocated stack buffer for l.alloca.
func xaireZeroMemLoop(mem XaaeMemMap, base any, off int64, limit int64) XaaeMemMap {
	if (off >= limit) {
		return mem
	} else {
		return xaireZeroMemLoop(alPut(mem, (base + off), []any{alSym("wraw"), 0}), base, (off + 8), limit)
	}
}

// Backward word-granularity copy loop preserving wval entries for overlapping aligned regions.
func xaireMemcpyWordsRevLoop(mem XaaeMemMap, dst any, src any, i any) XaaeMemMap {
	if (i < 0) {
		return mem
	} else {
		w := alGet(mem, (src + i))
		nm := func() any { if (w == nil) { return alDel(mem, (dst + i)) }; return alPut(mem, (dst + i), w) }()
		return xaireMemcpyWordsRevLoop(nm, dst, src, (i - 8))
	}
}

// Forward byte-by-byte memory copy loop for unaligned transfers.
func xaireMemcpyLoop(mem XaaeMemMap, dst any, src any, i any, n any) XaaeMemMap {
	if (i >= n) {
		return mem
	} else {
		b := xaireReadByte(mem, (src + i))
		return xaireMemcpyLoop(xaireWriteByte(mem, (dst + i), b), dst, src, (i + 1), n)
	}
}

// Backward byte-by-byte memory copy loop handling overlapping unaligned transfers safely.
func xaireMemcpyRevLoop(mem XaaeMemMap, dst any, src any, i any) XaaeMemMap {
	if (i < 0) {
		return mem
	} else {
		b := xaireReadByte(mem, (src + i))
		return xaireMemcpyRevLoop(xaireWriteByte(mem, (dst + i), b), dst, src, (i - 1))
	}
}

// Copies n bytes in virtual memory, preserving wval objects on aligned copies and handling overlap safely.
func xaireMemcpy(mem XaaeMemMap, dst any, src any, n any) XaaeMemMap {
	if (n <= 0) {
		return mem
	} else if ((alMod(dst, 8) == 0) && (alMod(src, 8) == 0) && (alMod(n, 8) == 0)) {
		if ((dst > src) && (dst < (src + n))) {
			return xaireMemcpyWordsRevLoop(mem, dst, src, (n - 8))
		} else {
			return xaireMemcpyWordsLoop(mem, dst, src, 0, n)
		}
	} else if ((dst > src) && (dst < (src + n))) {
		return xaireMemcpyRevLoop(mem, dst, src, (n - 1))
	} else {
		return xaireMemcpyLoop(mem, dst, src, 0, n)
	}
}

// Tail-recursive byte fill loop implementing AIR-L l.memset.
func xaireMemsetLoop(mem XaaeMemMap, dst any, bytev any, i any, n any) XaaeMemMap {
	if (i >= n) {
		return mem
	} else {
		return xaireMemsetLoop(xaireWriteByte(mem, (dst + i), bytev), dst, bytev, (i + 1), n)
	}
}

// Wraps a successful parser result as (t . value).
func xaireOk(v any) XaaeParseRes {
	return alCons(true, v)
}

// Wraps a parser failure diagnostic as (nil . message).
func xaireErr(msg string) XaaeParseRes {
	return alCons(nil, msg)
}

// Tests whether a parser result pair represents an error.
func xaireErrP(r XaaeParseRes) bool {
	return (alHead(r) == nil)
}

// Tail-recursively maps an effect-polymorphic fallible parser function over a list, short-circuiting on the first error.
// !caps: !e
func xaireParseMapLoop[A any](parseFn func(A) XaaeParseRes, xs []A, acc XaaeAnyList) XaaeParseRes {
	if (xs == nil) {
		return xaireOk(reverse(acc))
	} else {
		r := parseFn(alHead(xs))
		if alTruthy(xaireErrP(r)) {
			return r
		} else {
			return xaireParseMapLoop(parseFn, alTail(xs), alCons(alTail(r), acc))
		}
	}
}

// Parses S-expressions non-trappingly via `try-parse-lisp` (skipping an optional `#!` shebang),
// returning `(t . forms)` on success or `(nil . msg)` on syntax error.
func xaireSafeParseLisp(src string) XaaeParseRes {
	r := tryParseLisp(src)
	if alEq(alVecRef(r, 0), alSym("ok")) {
		return xaireOk(alVecRef(r, 1))
	} else {
		return xaireErr(alVecRef(r, 1))
	}
}

// Recognizes valid AIR scalar type names (val, i64/i32/i16/i8, f64/f32, ptr, b1).
func xaireScalarTypeP(ty any) bool {
	return (alEqual(ty, "val") ||
		alEqual(ty, "i64") ||
		alEqual(ty, "i32") ||
		alEqual(ty, "i16") ||
		alEqual(ty, "i8") ||
		alEqual(ty, "f64") ||
		alEqual(ty, "f32") ||
		alEqual(ty, "ptr") ||
		alEqual(ty, "b1"))
}

// Recognizes valid SIMD vector lane element types (i64..i8, f64, f32).
func xaireVecElemP(ty any) bool {
	return (alEqual(ty, "i64") ||
		alEqual(ty, "i32") ||
		alEqual(ty, "i16") ||
		alEqual(ty, "i8") ||
		alEqual(ty, "f64") ||
		alEqual(ty, "f32"))
}

// Parses an AIR scalar type name or SIMD vector type form `(v|vec ELEM LANES)`.
func xaireParseType(form any) XaaeParseRes {
	if symbolp(form) {
		s := symbolToString(form)
		if alTruthy(xaireScalarTypeP(s)) {
			return xaireOk(s)
		} else {
			return xaireErr(alCat("invalid type ", s))
		}
	} else if stringp(form) {
		if alTruthy(xaireScalarTypeP(form)) {
			return xaireOk(form)
		} else {
			return xaireErr(alCat("invalid type ", form))
		}
	} else if (pairp(form) && alTruthy(xaireProperListP(form)) && (xaireListLen(form) == 3)) {
		hd := xaireIdentStr(alHead(form))
		el := xaireIdentStr(nth(1, form))
		lanes := nth(2, form)
		if ((alEqual(hd, "v") || alEqual(hd, "vec")) &&
			stringp(el) &&
			alTruthy(xaireVecElemP(el)) &&
			numberp(lanes) &&
			(lanes >= 1) &&
			(lanes <= 65536)) {
			return xaireOk([]any{alSym("vec"), el, lanes})
		} else {
			return xaireErr("invalid vector type")
		}
	} else {
		return xaireErr("invalid type form")
	}
}

// Recognizes valid bare symbolic AIR §4.2 fact names (fix, nonzero, immutable, unique, young, noescape).
func xaireFactValidStrP(s any) bool {
	return (alEqual(s, "fix") ||
		alEqual(s, "nonzero") ||
		alEqual(s, "immutable") ||
		alEqual(s, "unique") ||
		alEqual(s, "young") ||
		alEqual(s, "noescape"))
}

// Parses a single AIR fact annotation: bare fact name or structured `(kind K)`, `(tag N)`, `(range LO HI)`, `(len-of V)`.
func xaireParseFact(form any) XaaeParseRes {
	if symbolp(form) {
		s := symbolToString(form)
		if alTruthy(xaireFactValidStrP(s)) {
			return xaireOk(s)
		} else {
			return xaireErr(alCat("invalid fact ", s))
		}
	} else if stringp(form) {
		if alTruthy(xaireFactValidStrP(form)) {
			return xaireOk(form)
		} else {
			return xaireErr(alCat("invalid fact ", form))
		}
	} else if (pairp(form) && alTruthy(xaireProperListP(form))) {
		hd := xaireIdentStr(alHead(form))
		n := xaireListLen(form)
		if (alEqual(hd, "kind") && (n == 2)) {
			k := xaireIdentStr(nth(1, form))
			if (stringp(k) && (!(xaireKindInfo(k) == nil))) {
				return xaireOk([]any{"kind", k})
			} else {
				return xaireErr("invalid kind in fact")
			}
		} else if (alEqual(hd, "tag") && (n == 2)) {
			tg := nth(1, form)
			if (numberp(tg) && (tg >= 0) && (tg <= 7)) {
				return xaireOk([]any{"tag", tg})
			} else {
				return xaireErr("invalid tag in fact")
			}
		} else if (alEqual(hd, "range") && (n == 3)) {
			lo := nth(1, form)
			hi := nth(2, form)
			if (numberp(lo) && numberp(hi) && (lo <= hi)) {
				return xaireOk([]any{"range", lo, hi})
			} else {
				return xaireErr("invalid range in fact")
			}
		} else if (alEqual(hd, "len-of") && (n == 2)) {
			vn := xaireValIdentStr(nth(1, form))
			if stringp(vn) {
				return xaireOk([]any{"len-of", vn})
			} else {
				return xaireErr("invalid len-of in fact")
			}
		} else {
			return xaireErr("invalid fact form")
		}
	} else {
		return xaireErr("invalid fact form")
	}
}

// Tail-recursively parses a list of AIR fact annotations, short-circuiting on the first error.
func xaireParseFactsLoop(xs XaaeAnyList, acc XaaeAnyList) XaaeParseRes {
	return xaireParseMapLoop(xaireParseFact, xs, acc)
}

// Parses a function or block parameter as bare `name` (default val) or `(name type [facts...])`.
func xaireParseParam(form any) XaaeParseRes {
	if symbolp(form) {
		nm := xaireValIdentStr(form)
		if (nm == nil) {
			return xaireErr("invalid param name")
		} else {
			return xaireOk([]any{nm, "val", nil})
		}
	} else if (pairp(form) && alTruthy(xaireProperListP(form)) && (xaireListLen(form) >= 2)) {
		nm := xaireValIdentStr(alHead(form))
		if (nm == nil) {
			return xaireErr("invalid param name")
		} else {
			tr := xaireParseType(nth(1, form))
			if alTruthy(xaireErrP(tr)) {
				return tr
			} else {
				rest := alTail(alTail(form))
				if (rest == nil) {
					return xaireOk([]any{nm, alTail(tr), nil})
				} else if (alTail(rest) == nil) {
					f1 := alHead(rest)
					if (f1 == nil) {
						return xaireOk([]any{nm, alTail(tr), nil})
					} else {
						sfr := xaireParseFact(f1)
						if (!alTruthy(xaireErrP(sfr))) {
							return xaireOk([]any{nm, alTail(tr), []any{alTail(sfr)}})
						} else if (pairp(f1) && alTruthy(xaireProperListP(f1))) {
							lfr := xaireParseFactsLoop(f1, nil)
							if alTruthy(xaireErrP(lfr)) {
								return lfr
							} else {
								return xaireOk([]any{nm, alTail(tr), alTail(lfr)})
							}
						} else {
							return sfr
						}
					}
				} else {
					fr := xaireParseFactsLoop(rest, nil)
					if alTruthy(xaireErrP(fr)) {
						return fr
					} else {
						return xaireOk([]any{nm, alTail(tr), alTail(fr)})
					}
				}
			}
		}
	} else {
		return xaireErr("malformed parameter")
	}
}

// Parses a parameter list into `(name type facts)` triples.
func xaireParseParamsLoop(xs XaaeAnyList, acc XaaeAnyList) XaaeParseRes {
	return xaireParseMapLoop(xaireParseParam, xs, acc)
}

// Parses the return type list following `->` in a function signature.
func xaireParseRetsLoop(xs XaaeAnyList, acc XaaeAnyList) XaaeParseRes {
	return xaireParseMapLoop(xaireParseType, xs, acc)
}

// Checks whether a string uses the `#x...` / `#X...` 64-bit IEEE-754 hex float literal prefix.
func xaireHexImmP(s string) bool {
	n := alLen(s)
	if ((n < 3) || (n > 18)) {
		return nil
	} else {
		return ((alAt(s, 0) == 35) && ((alAt(s, 1) == 120) || (alAt(s, 1) == 88)))
	}
}

// Advances an index past contiguous ASCII decimal digits for float literal validation.
func xaireScanDigits(s string, i int64, n int64) int64 {
	if ((i >= n) || (alAt(s, i) < 48) || (alAt(s, i) > 57)) {
		return i
	} else {
		return xaireScanDigits(s, alWrap((i + 1)), n)
	}
}

// Validates decimal/scientific float literal syntax so invalid text traps cleanly before calling host `f64`.
func xaireFlLitValidP(s string) bool {
	n := alLen(s)
	c0 := func() any { if (n > 0) { return alAt(s, 0) }; return 0 }()
	i1 := func() any { if ((c0 == 45) || (c0 == 43)) { return 1 }; return 0 }()
	e1 := xaireScanDigits(s, i1, n)
	if (e1 == i1) {
		return nil
	} else {
		dot := ((e1 < n) && (alAt(s, e1) == 46))
		e2 := func() any { if alTruthy(dot) { return xaireScanDigits(s, alWrap((e1 + 1)), n) }; return e1 }()
		if (alTruthy(dot) && (e2 == alWrap((e1 + 1)))) {
			return nil
		} else {
			e3 := func() any {
				if ((e2 < n) && ((alAt(s, e2) == 101) || (alAt(s, e2) == 69))) {
					j := func() any {
						if ((alWrap((e2 + 1)) < n) &&
							((alAt(s, alWrap((e2 + 1))) == 45) || (alAt(s, alWrap((e2 + 1))) == 43))) {
							return alWrap((e2 + 2))
						} else {
							return alWrap((e2 + 1))
						}
					}()
					k := xaireScanDigits(s, j, n)
					if (k == j) {
						return -1
					} else {
						return k
					}
				} else {
					return e2
				}
			}()
			return (e3 == n)
		}
	}
}

// Parses a float token string supporting `#x` IEEE-754 bit patterns, +/-inf, nan, and validated decimal literals.
func xaireParseF64Str(s string) any {
	low := stringDowncase(s)
	if alTruthy(xaireHexImmP(s)) {
		u := xaireParseHex(alSub(s, 2, alLen(s)))
		if (u == nil) {
			return nil
		} else {
			return xaireBitsToF64(u)
		}
	} else if (alEqual(low, "inf") || alEqual(low, "+inf")) {
		return xaireF64Inf()
	} else if alEqual(low, "-inf") {
		return xaireF64Ninf()
	} else if alEqual(low, "nan") {
		return xaireF64Nan()
	} else if alTruthy(xaireFlLitValidP(s)) {
		return f64(s)
	} else {
		return nil
	}
}

// Parses the argument of an `(f ...)` immediate float operand into an `imm-f` AST node.
func xaireParseFOperand(v any) XaaeParseRes {
	if f64p(v) {
		return xaireOk([]any{alSym("imm-f"), v})
	} else if numberp(v) {
		return xaireOk([]any{alSym("imm-f"), f64(v)})
	} else if (symbolp(v) || stringp(v)) {
		s := func() any { if symbolp(v) { return symbolToString(v) }; return v }()
		fv := xaireParseF64Str(s)
		if f64p(fv) {
			return xaireOk([]any{alSym("imm-f"), fv})
		} else {
			return xaireErr(alCat("invalid float literal ", s))
		}
	} else {
		return xaireErr("invalid (f ...) operand")
	}
}

// Parses a non-block AIR operand: variable, literal, or tagged form (quote, i, f, sym, str, data, type, kind, fact, vec).
func xaireParseSimpleOp(form any) XaaeParseRes {
	if (form == nil) {
		return xaireOk([]any{alSym("imm-nil")})
	} else if alEqual(form, true) {
		return xaireOk([]any{alSym("imm-t")})
	} else if symbolp(form) {
		s := symbolToString(form)
		if (alLen(s) > 0) {
			return xaireOk([]any{alSym("var"), s})
		} else {
			return xaireErr("empty var name")
		}
	} else if numberp(form) {
		return xaireOk([]any{alSym("imm-i"), form})
	} else if f64p(form) {
		return xaireOk([]any{alSym("imm-f"), form})
	} else if stringp(form) {
		return xaireOk([]any{alSym("imm-str"), form})
	} else if (pairp(form) && alTruthy(xaireProperListP(form))) {
		hd := xaireIdentStr(alHead(form))
		n := xaireListLen(form)
		if (alEqual(hd, "quote") && (n == 2)) {
			return xaireOk([]any{alSym("imm-quote"), nth(1, form)})
		} else if (alEqual(hd, "i") && (n == 2) && numberp(nth(1, form))) {
			return xaireOk([]any{alSym("imm-i"), nth(1, form)})
		} else if (alEqual(hd, "f") && (n == 2)) {
			return xaireParseFOperand(nth(1, form))
		} else if (alEqual(hd, "sym") && (n == 2)) {
			v := nth(1, form)
			if symbolp(v) {
				return xaireOk([]any{alSym("imm-sym"), symbolToString(v)})
			} else if stringp(v) {
				return xaireOk([]any{alSym("imm-sym"), stringDowncase(v)})
			} else {
				return xaireErr("invalid (sym ...)")
			}
		} else if (alEqual(hd, "str") && (n == 2) && stringp(nth(1, form))) {
			return xaireOk([]any{alSym("imm-str"), nth(1, form)})
		} else if (alEqual(hd, "data") && (n == 2)) {
			lbl := xaireIdentStr(nth(1, form))
			if (lbl == nil) {
				return xaireErr("invalid (data ...)")
			} else {
				return xaireOk([]any{alSym("imm-data"), lbl})
			}
		} else if (alEqual(hd, "type") && (n == 2)) {
			tr := xaireParseType(nth(1, form))
			if alTruthy(xaireErrP(tr)) {
				return tr
			} else {
				return xaireOk([]any{alSym("imm-type"), alTail(tr)})
			}
		} else if (alEqual(hd, "kind") && (n == 2)) {
			k := xaireIdentStr(nth(1, form))
			if alTruthy(xaireGuardKindP(k)) {
				return xaireOk([]any{alSym("imm-kind"), k})
			} else {
				return xaireErr("unknown kind")
			}
		} else if (alEqual(hd, "fact") && (n == 2)) {
			fr := xaireParseFact(nth(1, form))
			if alTruthy(xaireErrP(fr)) {
				return fr
			} else {
				return xaireOk([]any{alSym("imm-fact"), alTail(fr)})
			}
		} else if (alEqual(hd, "v") || alEqual(hd, "vec")) {
			tr := xaireParseType(form)
			if alTruthy(xaireErrP(tr)) {
				return tr
			} else {
				return xaireOk([]any{alSym("imm-type"), alTail(tr)})
			}
		} else {
			return xaireErr("malformed operand form")
		}
	} else {
		return xaireErr("malformed operand")
	}
}

// Parses the edge-argument operand list of a block target reference.
func xaireParseBlkRefArgs(xs XaaeAnyList, acc XaaeAnyList) XaaeParseRes {
	return xaireParseMapLoop(xaireParseSimpleOp, xs, acc)
}

// Parses a block target reference `bname` or `(bname arg...)` into a `blk-ref` AST node.
func xaireParseBlkRef(form any) XaaeParseRes {
	if (symbolp(form) || stringp(form)) {
		bn := xaireIdentStr(form)
		if (bn == nil) {
			return xaireErr("empty block ref")
		} else {
			return xaireOk([]any{alSym("blk-ref"), bn, nil})
		}
	} else if (pairp(form) && alTruthy(xaireProperListP(form))) {
		bn := xaireIdentStr(alHead(form))
		if (bn == nil) {
			return xaireErr("empty block ref")
		} else {
			ar := xaireParseBlkRefArgs(alTail(form), nil)
			if alTruthy(xaireErrP(ar)) {
				return ar
			} else {
				return xaireOk([]any{alSym("blk-ref"), bn, alTail(ar)})
			}
		}
	} else {
		return xaireErr("malformed block ref")
	}
}

// Parse `(blk name ...)` specially; avoid walking other operand lists twice.
func xaireParseOperand(form any) XaaeParseRes {
	if (pairp(form) &&
		pairp(alTail(form)) &&
		alEqual(xaireIdentStr(alHead(form)), "blk") &&
		alTruthy(xaireProperListP(alTail(form)))) {
		return xaireParseBlkRef(alTail(form))
	} else {
		return xaireParseSimpleOp(form)
	}
}

// Tail-recursively parses a sequence of general AIR operands.
func xaireParseOpList(xs XaaeAnyList, acc XaaeAnyList) XaaeParseRes {
	return xaireParseMapLoop(xaireParseOperand, xs, acc)
}

// Identifies memory, atomic, and SIMD load/store ops that accept an optional leading type operand.
func xaireOpTakesType0P(op string) bool {
	return (alEqual(op, "l.load") ||
		alEqual(op, "l.load.imm") ||
		alEqual(op, "l.load.vol") ||
		alEqual(op, "l.store") ||
		alEqual(op, "l.loadx") ||
		alEqual(op, "l.storex") ||
		alEqual(op, "l.load.acq") ||
		alEqual(op, "l.load.sc") ||
		alEqual(op, "l.store.rel") ||
		alEqual(op, "l.store.sc") ||
		alEqual(op, "l.cas") ||
		alEqual(op, "l.xchg") ||
		alEqual(op, "l.xadd") ||
		alEqual(op, "v.load") ||
		alEqual(op, "v.store"))
}

// Identifies call, closure, CPU, syscall, symbol-address, and trap ops whose first operand is a bare symbol name.
func xaireOpTakesSym0P(op string) bool {
	return (alEqual(op, "call") ||
		alEqual(op, "call.u") ||
		alEqual(op, "call.rt") ||
		alEqual(op, "call.ext") ||
		alEqual(op, "call.ext.raw") ||
		alEqual(op, "tailcall") ||
		alEqual(op, "tailcall.u") ||
		alEqual(op, "tailcall.rt") ||
		alEqual(op, "h.clo.new") ||
		alEqual(op, "l.cpu.has") ||
		alEqual(op, "l.sys") ||
		alEqual(op, "l.sym.addr") ||
		alEqual(op, "trap"))
}

// Tests whether a raw S-expression form is an explicit `(type ...)` wrapper or valid bare AIR type.
func xaireTypeFormP(x any) bool {
	return alOr(
		alAnd(
			pairp(x),
			func() any {
				return alAnd(xaireProperListP(x), func() any { return alEqual(xaireIdentStr(alHead(x)), "type") })
			},
		),
		func() any {
			return (!alTruthy(xaireErrP(xaireParseType(x))))
		},
	)
}

// Parses a leading type operand (explicit `(type T)` or bare `T`) into an `imm-type` node.
func xaireParseTypeArg0(a0 any) XaaeParseRes {
	if (pairp(a0) && alTruthy(xaireProperListP(a0)) && alEqual(xaireIdentStr(alHead(a0)), "type")) {
		return xaireParseSimpleOp(a0)
	} else {
		tr := xaireParseType(a0)
		if alTruthy(xaireErrP(tr)) {
			return tr
		} else {
			return xaireOk([]any{alSym("imm-type"), alTail(tr)})
		}
	}
}

// Parses a leading bare symbol or string name as an `imm-sym` node, falling back to general operand parsing.
func xaireParseSymArg0(a0 any) XaaeParseRes {
	if (symbolp(a0) && (!(alEqual(a0, true)))) {
		s := symbolToString(a0)
		if (alLen(s) > 0) {
			return xaireOk([]any{alSym("imm-sym"), s})
		} else {
			return xaireErr("empty sym arg0")
		}
	} else if stringp(a0) {
		if (alLen(a0) > 0) {
			return xaireOk([]any{alSym("imm-sym"), a0})
		} else {
			return xaireErr("empty str arg0")
		}
	} else {
		return xaireParseOperand(a0)
	}
}

// Parses the kind operand of `h.is` / `h.check` (bare kind or `(kind K)`), including `fix`, `nil`, `number`, and `list`.
func xaireParseKindArg0(a0 any) XaaeParseRes {
	if (pairp(a0) && alTruthy(xaireProperListP(a0)) && alEqual(xaireIdentStr(alHead(a0)), "kind")) {
		return xaireParseSimpleOp(a0)
	} else {
		k := xaireIdentStr(a0)
		if alTruthy(xaireGuardKindP(k)) {
			return xaireOk([]any{alSym("imm-kind"), k})
		} else {
			return xaireErr("unknown kind")
		}
	}
}

// Parses the fact operand of `h.refine` (bare fact or `(fact F)`) into an `imm-fact` node.
func xaireParseFactArg(a1 any) XaaeParseRes {
	if (pairp(a1) && alTruthy(xaireProperListP(a1)) && alEqual(xaireIdentStr(alHead(a1)), "fact")) {
		return xaireParseSimpleOp(a1)
	} else {
		fr := xaireParseFact(a1)
		if alTruthy(xaireErrP(fr)) {
			return fr
		} else {
			return xaireOk([]any{alSym("imm-fact"), alTail(fr)})
		}
	}
}

// Parses a `switch` / `h.case` dispatch key (nil, t, int, symbol, string, or tagged `(i|sym|str ...)`).
func xaireParseSwKey(k any) XaaeParseRes {
	if (k == nil) {
		return xaireOk([]any{alSym("k-nil")})
	} else if alEq(k, true) {
		return xaireOk([]any{alSym("k-t")})
	} else if numberp(k) {
		return xaireOk([]any{alSym("k-int"), k})
	} else if symbolp(k) {
		return xaireOk([]any{alSym("k-sym"), symbolToString(k)})
	} else if stringp(k) {
		return xaireOk([]any{alSym("k-str"), k})
	} else if (pairp(k) && alTruthy(xaireProperListP(k)) && (xaireListLen(k) == 2)) {
		hd := xaireIdentStr(alHead(k))
		if (alEqual(hd, "i") && numberp(nth(1, k))) {
			return xaireOk([]any{alSym("k-int"), nth(1, k)})
		} else if alEqual(hd, "sym") {
			s := xaireIdentStr(nth(1, k))
			if stringp(s) {
				return xaireOk([]any{alSym("k-sym"), s})
			} else {
				return xaireErr("invalid switch key")
			}
		} else if (alEqual(hd, "str") && stringp(nth(1, k))) {
			return xaireOk([]any{alSym("k-str"), nth(1, k)})
		} else {
			return xaireErr("invalid switch key")
		}
	} else {
		return xaireErr("invalid switch key")
	}
}

// Distinguishes a single tagged switch key `(i|sym|str V)` from a grouped list of multiple keys sharing one arm.
func xaireSwKeyTagListP(k any) bool {
	return alAnd(
		pairp(k),
		func() any {
			return alAnd(
				xaireProperListP(k),
				func() any {
					return alAnd(
						(xaireListLen(k) == 2),
						func() any {
							return func() any {
								hd := xaireIdentStr(alHead(k))
								return (alEqual(hd, "i") || alEqual(hd, "sym") || alEqual(hd, "str"))
							}()
						},
					)
				},
			)
		},
	)
}

// Expands a multi-key arm `((k1 k2 ...) target)` into individual `sw-arm` nodes targeting the same block.
func xaireParseSwKeyGroup(ks XaaeAnyList, bref any, acc XaaeAnyList) XaaeParseRes {
	if (ks == nil) {
		return xaireOk(reverse(acc))
	} else {
		kr := xaireParseSwKey(alHead(ks))
		if alTruthy(xaireErrP(kr)) {
			return kr
		} else {
			return xaireParseSwKeyGroup(alTail(ks), bref, alCons([]any{alSym("sw-arm"), alTail(kr), bref}, acc))
		}
	}
}

// Parses a single `(key-or-keys target)` arm of a `switch` or `h.case` dispatch.
func xaireParseSwArm(arm any) XaaeParseRes {
	if (!(pairp(arm) && alTruthy(xaireProperListP(arm)) && (xaireListLen(arm) == 2))) {
		return xaireErr("malformed switch arm")
	} else {
		kform := alHead(arm)
		br := xaireParseBlkRef(nth(1, arm))
		if alTruthy(xaireErrP(br)) {
			return br
		} else if (pairp(kform) && alTruthy(xaireProperListP(kform)) && (!alTruthy(xaireSwKeyTagListP(kform)))) {
			return xaireParseSwKeyGroup(kform, alTail(br), nil)
		} else {
			kr := xaireParseSwKey(kform)
			if alTruthy(xaireErrP(kr)) {
				return kr
			} else {
				return xaireOk([]any{[]any{alSym("sw-arm"), alTail(kr), alTail(br)}})
			}
		}
	}
}

// Parses switch arms in order and accumulates their flattened keys in reverse for a single final reversal.
func xaireParseSwArms(xs XaaeAnyList, revArms XaaeAnyList) XaaeParseRes {
	if (xs == nil) {
		return xaireOk(reverse(revArms))
	} else {
		ar := xaireParseSwArm(alHead(xs))
		if alTruthy(xaireErrP(ar)) {
			return ar
		} else {
			return xaireParseSwArms(alTail(xs), xaireRevAppend(alTail(ar), revArms))
		}
	}
}

// Checks whether every element of a list has the 2-element shape of a switch arm.
func xaireAllSwArmsP(xs XaaeAnyList) bool {
	return xaireListEvery(
		func(x any) bool {
			return alAnd(
				pairp(x),
				func() any {
					return alAnd(xaireProperListP(x), func() any { return (xaireListLen(x) == 2) })
				},
			)
		},
		xs,
	)
}

// Detects grouped `((k1 b1) (k2 b2) ...)` switch-arm syntax without misclassifying a tagged `(i|sym|str ...)` operand.
func xaireGroupedSwArmsP(r1 any) bool {
	if (r1 == nil) {
		return true
	} else if (pairp(r1) && alTruthy(xaireProperListP(r1)) && alTruthy(xaireAllSwArmsP(r1))) {
		a0 := alHead(r1)
		hd := xaireIdentStr(alHead(a0))
		return (((!(alEqual(hd, "i"))) && (!(alEqual(hd, "sym"))) && (!(alEqual(hd, "str")))) ||
			pairp(nth(1, a0)))
	} else {
		return nil
	}
}

// Recognizes a `(default target)` clause in `switch` and `h.case`.
func xaireDefaultClauseP(x any) bool {
	return alAnd(
		pairp(x),
		func() any {
			return alAnd(
				xaireProperListP(x),
				func() any {
					return ((xaireListLen(x) == 2) && alEqual(xaireIdentStr(alHead(x)), "default"))
				},
			)
		},
	)
}

// Recognizes head tags of structured operands (i, f, sym, str, data, type, kind, fact, blk) to disambiguate flat `h.case` arms.
func xaireOpTagHdP(hd any) bool {
	return (alEqual(hd, "i") ||
		alEqual(hd, "f") ||
		alEqual(hd, "sym") ||
		alEqual(hd, "str") ||
		alEqual(hd, "data") ||
		alEqual(hd, "type") ||
		alEqual(hd, "kind") ||
		alEqual(hd, "fact") ||
		alEqual(hd, "blk"))
}

// Parses ungrouped `h.case` tail entries supporting `(default ...)`, `(key target)` arms, and bare trailing default targets.
func xaireParseHcaseFlat(xs XaaeAnyList, acc XaaeAnyList) XaaeParseRes {
	if (xs == nil) {
		return xaireOk(acc)
	} else {
		x := alHead(xs)
		rem := alTail(xs)
		if (pairp(x) && alTruthy(xaireProperListP(x)) && (xaireListLen(x) == 2)) {
			hd := xaireIdentStr(alHead(x))
			x1 := nth(1, x)
			if alEqual(hd, "default") {
				dr := xaireParseBlkRef(x1)
				if alTruthy(xaireErrP(dr)) {
					return dr
				} else {
					return xaireParseHcaseFlat(rem, xaireAppend(acc, []any{alTail(dr)}))
				}
			} else if (alTruthy(xaireOpTagHdP(hd)) && (!pairp(x1))) {
				or1 := xaireParseOperand(x)
				if alTruthy(xaireErrP(or1)) {
					return or1
				} else {
					return xaireParseHcaseFlat(rem, xaireAppend(acc, []any{alTail(or1)}))
				}
			} else {
				ar := xaireParseSwArm(x)
				if alTruthy(xaireErrP(ar)) {
					return ar
				} else {
					return xaireParseHcaseFlat(rem, xaireAppend(acc, alTail(ar)))
				}
			}
		} else if ((rem == nil) && (symbolp(x) || stringp(x))) {
			dr := xaireParseBlkRef(x)
			if alTruthy(xaireErrP(dr)) {
				return dr
			} else {
				return xaireParseHcaseFlat(rem, xaireAppend(acc, []any{alTail(dr)}))
			}
		} else {
			or1 := xaireParseOperand(x)
			if alTruthy(xaireErrP(or1)) {
				return or1
			} else {
				return xaireParseHcaseFlat(rem, xaireAppend(acc, []any{alTail(or1)}))
			}
		}
	}
}

// Parses the arm list and optional `(default ...)` clause of an `h.case` instruction or terminator.
func xaireParseHcaseTail(rest XaaeAnyList) XaaeParseRes {
	if (rest == nil) {
		return xaireOk(nil)
	} else {
		r1 := alHead(rest)
		tail := alTail(rest)
		if (alTruthy(xaireGroupedSwArmsP(r1)) &&
			((tail == nil) || alTruthy(xaireDefaultClauseP(alHead(tail))))) {
			ar := xaireParseSwArms(r1, nil)
			if alTruthy(xaireErrP(ar)) {
				return ar
			} else if (tail == nil) {
				return xaireOk(alTail(ar))
			} else {
				dr := xaireParseBlkRef(nth(1, alHead(tail)))
				rr := xaireParseOpList(alTail(tail), nil)
				if alTruthy(xaireErrP(dr)) {
					return dr
				} else if alTruthy(xaireErrP(rr)) {
					return rr
				} else {
					return xaireOk(xaireAppend(alTail(ar), alCons(alTail(dr), alTail(rr))))
				}
			}
		} else {
			return xaireParseHcaseFlat(rest, nil)
		}
	}
}

// Parses a leading type operand followed by ordinary operands for typed AIR-L instructions.
func xaireParseTyped0Rest(a0 any, rest XaaeAnyList) XaaeParseRes {
	r0 := xaireParseTypeArg0(a0)
	if alTruthy(xaireErrP(r0)) {
		return r0
	} else {
		rr := xaireParseOpList(rest, nil)
		if alTruthy(xaireErrP(rr)) {
			return rr
		} else {
			return xaireOk(alCons(alTail(r0), alTail(rr)))
		}
	}
}

// Parses a leading symbol operand followed by ordinary operands for named-target instructions.
func xaireParseSym0Rest(a0 any, rest XaaeAnyList) XaaeParseRes {
	r0 := xaireParseSymArg0(a0)
	if alTruthy(xaireErrP(r0)) {
		return r0
	} else {
		rr := xaireParseOpList(rest, nil)
		if alTruthy(xaireErrP(rr)) {
			return rr
		} else {
			return xaireOk(alCons(alTail(r0), alTail(rr)))
		}
	}
}

// Dispatches op-specific argument parsing rules (types, symbols, kinds, facts, TC slots, predicates, and `h.case`).
func xaireParseOpArgs(op string, rawArgs XaaeAnyList) XaaeParseRes {
	if (rawArgs == nil) {
		return xaireOk(nil)
	} else {
		a0 := alHead(rawArgs)
		rest := alTail(rawArgs)
		n := xaireListLen(rawArgs)
		if alTruthy(xaireOpTakesType0P(op)) {
			if alTruthy(xaireTypeFormP(a0)) {
				return xaireParseTyped0Rest(a0, rest)
			} else {
				return xaireParseOpList(rawArgs, nil)
			}
		} else if (alEqual(op, "l.tc.load") || alEqual(op, "l.tc.store")) {
			if (((alEqual(op, "l.tc.load") && (n >= 2)) || (alEqual(op, "l.tc.store") && (n >= 3))) &&
				alTruthy(xaireTypeFormP(a0))) {
				r0 := xaireParseTypeArg0(a0)
				r1 := xaireParseSymArg0(alHead(rest))
				rr := xaireParseOpList(alTail(rest), nil)
				if alTruthy(xaireErrP(r0)) {
					return r0
				} else if alTruthy(xaireErrP(r1)) {
					return r1
				} else if alTruthy(xaireErrP(rr)) {
					return rr
				} else {
					return xaireOk(alCons(alTail(r0), alCons(alTail(r1), alTail(rr))))
				}
			} else {
				return xaireParseSym0Rest(a0, rest)
			}
		} else if (alEqual(op, "l.store.wb") && (n == 4) && alTruthy(xaireTypeFormP(a0))) {
			return xaireParseTyped0Rest(a0, rest)
		} else if ((alEqual(op, "l.zext") ||
				alEqual(op, "l.sext") ||
				alEqual(op, "l.trunc") ||
				alEqual(op, "l.bitcast") ||
				alEqual(op, "v.broadcast") ||
				alEqual(op, "v.movemask") ||
				alEqual(op, "v.widen")) &&
			(n == 2) &&
			alTruthy(xaireTypeFormP(a0))) {
			return xaireParseTyped0Rest(a0, rest)
		} else if (alEqual(op, "v.extract") && (n == 3) && alTruthy(xaireTypeFormP(a0))) {
			return xaireParseTyped0Rest(a0, rest)
		} else if alTruthy(xaireOpTakesSym0P(op)) {
			return xaireParseSym0Rest(a0, rest)
		} else if (alEqual(op, "h.is") || alEqual(op, "h.check")) {
			r0 := xaireParseKindArg0(a0)
			rr := xaireParseOpList(rest, nil)
			if alTruthy(xaireErrP(r0)) {
				return r0
			} else if alTruthy(xaireErrP(rr)) {
				return rr
			} else {
				return xaireOk(alCons(alTail(r0), alTail(rr)))
			}
		} else if (alEqual(op, "h.refine") && (n == 2)) {
			r0 := xaireParseOperand(a0)
			r1 := xaireParseFactArg(nth(1, rawArgs))
			if alTruthy(xaireErrP(r0)) {
				return r0
			} else if alTruthy(xaireErrP(r1)) {
				return r1
			} else {
				return xaireOk([]any{alTail(r0), alTail(r1)})
			}
		} else if (alEqual(op, "h.catch.enter") && (n == 1)) {
			br1 := func() any { if (pairp(a0) && alTruthy(xaireProperListP(a0)) && alEqual(xaireIdentStr(alHead(a0)), "blk")) { return xaireParseBlkRef(alTail(a0)) }; return xaireParseBlkRef(a0) }()
			if alTruthy(xaireErrP(br1)) {
				return br1
			} else {
				return xaireOk([]any{alTail(br1)})
			}
		} else if (alEqual(op, "l.fcmp") &&
			(n == 3) &&
			(symbolp(a0) ||
				stringp(a0) ||
				(pairp(a0) && alTruthy(xaireProperListP(a0)) && alEqual(xaireIdentStr(alHead(a0)), "sym")))) {
			return xaireParseSym0Rest(a0, rest)
		} else if (alEqual(op, "v.reduce") &&
			((n == 2) || (n == 3)) &&
			(symbolp(a0) ||
				stringp(a0) ||
				(pairp(a0) && alTruthy(xaireProperListP(a0)) && alEqual(xaireIdentStr(alHead(a0)), "sym")))) {
			return xaireParseSym0Rest(a0, rest)
		} else if (alEqual(op, "l.fence") && (n == 1) && symbolp(a0)) {
			return xaireOk([]any{[]any{alSym("imm-sym"), symbolToString(a0)}})
		} else if (alEqual(op, "h.struct.new") || (alEqual(op, "h.struct.get") && (n == 3))) {
			k0 := xaireIdentStr(a0)
			if (stringp(k0) && (!(xaireKindInfo(k0) == nil))) {
				rr := xaireParseOpList(rest, nil)
				if alTruthy(xaireErrP(rr)) {
					return rr
				} else {
					return xaireOk(alCons([]any{alSym("imm-kind"), k0}, alTail(rr)))
				}
			} else {
				return xaireParseOpList(rawArgs, nil)
			}
		} else if alEqual(op, "h.case") {
			r0 := xaireParseOperand(a0)
			rr := xaireParseHcaseTail(rest)
			if alTruthy(xaireErrP(r0)) {
				return r0
			} else if alTruthy(xaireErrP(rr)) {
				return rr
			} else {
				return xaireOk(alCons(alTail(r0), alTail(rr)))
			}
		} else {
			return xaireParseOpList(rawArgs, nil)
		}
	}
}

// Identifies trailing instruction metadata clauses: `facts`, `src`, `ord`, `reuse`, `cap`, `eff`, `attr`.
func xaireClauseHeadP(x any) bool {
	if (pairp(x) && alTruthy(xaireProperListP(x))) {
		hd := xaireIdentStr(alHead(x))
		return (alEqual(hd, "facts") ||
			alEqual(hd, "src") ||
			alEqual(hd, "ord") ||
			alEqual(hd, "reuse") ||
			alEqual(hd, "cap") ||
			alEqual(hd, "eff") ||
			alEqual(hd, "attr"))
	} else {
		panic("non-exhaustive")
	}
}

// Peels recognized trailing metadata clauses off a reversed argument list, preserving operand order.
func xaireSplitTailClauses(revXs XaaeAnyList, clauses XaaeAnyList) struct{ Head XaaeAnyList; Tail XaaeAnyList } {
	if (pairp(revXs) && alTruthy(xaireClauseHeadP(alHead(revXs)))) {
		return xaireSplitTailClauses(alTail(revXs), alCons(alHead(revXs), clauses))
	} else {
		return alCons(reverse(revXs), clauses)
	}
}

// Parses trailing metadata clauses into `(facts src attrs)` for instructions and terminators.
func xaireParseClauses(xs XaaeAnyList, facts XaaeAnyList, src any, attrs XaaeAnyList) XaaeParseRes {
	if (xs == nil) {
		return xaireOk([]any{facts, src, reverse(attrs)})
	} else {
		cl := alHead(xs)
		if (!(pairp(cl) && alTruthy(xaireProperListP(cl)))) {
			return xaireErr("malformed trailing clause")
		} else {
			hd := xaireIdentStr(alHead(cl))
			if alEqual(hd, "facts") {
				fr := xaireParseFactsLoop(alTail(cl), nil)
				if alTruthy(xaireErrP(fr)) {
					return fr
				} else {
					return xaireParseClauses(alTail(xs), xaireAppend(facts, alTail(fr)), src, attrs)
				}
			} else if alEqual(hd, "src") {
				return xaireParseClauses(alTail(xs), facts, nth(1, cl), attrs)
			} else if alEqual(hd, "ord") {
				return xaireParseClauses(
					alTail(xs),
					facts,
					src,
					alCons([]any{"ord", xaireIdentStr(nth(1, cl))}, attrs),
				)
			} else if alEqual(hd, "reuse") {
				rv := func() any { if (xaireListLen(cl) == 2) { return nth(1, cl) }; return true }()
				return xaireParseClauses(alTail(xs), facts, src, alCons([]any{"reuse", (!(rv == nil))}, attrs))
			} else if alEqual(hd, "attr") {
				return xaireParseClauses(
					alTail(xs),
					facts,
					src,
					alCons([]any{xaireIdentStr(nth(1, cl)), nth(2, cl)}, attrs),
				)
			} else {
				return xaireParseClauses(alTail(xs), facts, src, attrs)
			}
		}
	}
}

// Parses one SSA destination binding as `name` (default val) or `(name type)`.
func xaireParseDstSpec(spec any) XaaeParseRes {
	if (symbolp(spec) || stringp(spec)) {
		nm := xaireValIdentStr(spec)
		if (nm == nil) {
			return xaireErr("invalid dst name")
		} else {
			return xaireOk([]any{nm, "val"})
		}
	} else if (pairp(spec) && alTruthy(xaireProperListP(spec)) && (xaireListLen(spec) == 2)) {
		nm := xaireValIdentStr(alHead(spec))
		tr := xaireParseType(nth(1, spec))
		if (nm == nil) {
			return xaireErr("invalid dst name")
		} else if alTruthy(xaireErrP(tr)) {
			return tr
		} else {
			return xaireOk([]any{nm, alTail(tr)})
		}
	} else {
		return xaireErr("malformed dst spec")
	}
}

// Parses a list of SSA destination specifications for multi-result instructions.
func xaireParseDstsLoop(xs XaaeAnyList, acc XaaeAnyList) XaaeParseRes {
	return xaireParseMapLoop(xaireParseDstSpec, xs, acc)
}

// Disambiguates a single typed destination `(x i64)` from a 2-destination list `(x y)` where `y` is not a type.
func xaireSingleTypedDstP(dstForm any) bool {
	return alAnd(
		pairp(dstForm),
		func() any {
			return alAnd(
				xaireProperListP(dstForm),
				func() any {
					return ((xaireListLen(dstForm) == 2) &&
						(!(xaireValIdentStr(alHead(dstForm)) == nil)) &&
						(!(alTruthy(xaireErrP(xaireParseType(nth(1, dstForm)))))))
				},
			)
		},
	)
}

// Parses the LHS destination specification of `(= dsts (op ...))` (empty, single bare/typed, or multi-result list).
func xaireParseDsts(dstForm any) XaaeParseRes {
	if (dstForm == nil) {
		return xaireOk(nil)
	} else if symbolp(dstForm) {
		nm := xaireValIdentStr(dstForm)
		if (nm == nil) {
			return xaireErr("invalid dst")
		} else {
			return xaireOk([]any{[]any{nm, "val"}})
		}
	} else if alTruthy(xaireSingleTypedDstP(dstForm)) {
		tr := xaireParseType(nth(1, dstForm))
		return xaireOk([]any{[]any{xaireValIdentStr(alHead(dstForm)), alTail(tr)}})
	} else if (pairp(dstForm) && alTruthy(xaireProperListP(dstForm))) {
		return xaireParseDstsLoop(dstForm, nil)
	} else {
		return xaireErr("malformed dst list")
	}
}

// Cache the opcode for case dispatch while retaining the spelling for traps and sub-operations.
// local
func xaireInstTag(head any, op *string) any {
	if symbolp(head) {
		return head
	} else if (op == nil) {
		return nil
	} else {
		tag := alSym(op)
		if alEqual(alStr(tag), op) {
			return tag
		} else {
			return nil
		}
	}
}

// Parses a non-terminator AIR instruction (`(= dsts (op ...))` or void `(op ...)`) with trailing clauses.
func xaireParseInst(form any) XaaeParseRes {
	if (!(pairp(form) && alTruthy(xaireProperListP(form)))) {
		return xaireErr("malformed instruction")
	} else {
		hd := xaireIdentStr(alHead(form))
		if alEqual(hd, "=") {
			if (xaireListLen(form) < 3) {
				return xaireErr("(= dst (op ...)) requires dst and op")
			} else {
				dr := xaireParseDsts(nth(1, form))
				opform := nth(2, form)
				clauses := alTail(alTail(alTail(form)))
				if alTruthy(xaireErrP(dr)) {
					return dr
				} else if (!(pairp(opform) && alTruthy(xaireProperListP(opform)))) {
					return xaireErr("expected (op ...) in =")
				} else {
					op := xaireIdentStr(alHead(opform))
					ar := func() any { if (op == nil) { return xaireErr("empty op") }; return xaireParseOpArgs(op, alTail(opform)) }()
					cr := xaireParseClauses(clauses, nil, nil, nil)
					if alTruthy(xaireErrP(ar)) {
						return ar
					} else if alTruthy(xaireErrP(cr)) {
						return cr
					} else {
						ci := alTail(cr)
						return xaireOk(
							[]any{
								xaireInstTag(alHead(opform), op),
								alTail(dr),
								op,
								alTail(ar),
								nth(0, ci),
								nth(1, ci),
								nth(2, ci),
							},
						)
					}
				}
			}
		} else {
			split := xaireSplitTailClauses(reverse(alTail(form)), nil)
			rawArgs := alHead(split)
			clauses := alTail(split)
			ar := func() any { if (hd == nil) { return xaireErr("empty op") }; return xaireParseOpArgs(hd, rawArgs) }()
			cr := xaireParseClauses(clauses, nil, nil, nil)
			if alTruthy(xaireErrP(ar)) {
				return ar
			} else if alTruthy(xaireErrP(cr)) {
				return cr
			} else {
				ci := alTail(cr)
				return xaireOk([]any{xaireInstTag(alHead(form), hd), nil, hd, alTail(ar), nth(0, ci), nth(1, ci), nth(2, ci)})
			}
		}
	}
}

// Splits flat ungrouped `switch` arms from the mandatory `(default target)` clause.
func xaireSplitSwitchFlat(xs XaaeAnyList, acc XaaeAnyList) XaaeParseRes {
	if (xs == nil) {
		return xaireErr("switch missing (default ...)")
	} else if alTruthy(xaireDefaultClauseP(alHead(xs))) {
		return xaireOk([]any{reverse(acc), alHead(xs), alTail(xs)})
	} else {
		return xaireSplitSwitchFlat(alTail(xs), alCons(alHead(xs), acc))
	}
}

// Parses a block terminator (`br`, `jump`, `switch`, `ret`, `tailcall*`, `h.catch-ret`, `trap`, `h.case`, `unreachable`).
func xaireParseTerm(form any) XaaeParseRes {
	if (!(pairp(form) && alTruthy(xaireProperListP(form)))) {
		return xaireErr("malformed terminator")
	} else {
		op := xaireIdentStr(alHead(form))
		if (op == nil) {
			return xaireErr("empty terminator op")
		} else if alEqual(op, "br") {
			raw := alTail(form)
			if (xaireListLen(raw) < 3) {
				return xaireErr("br requires cond and 2 targets")
			} else {
				cnd := xaireParseOperand(nth(0, raw))
				b1 := xaireParseBlkRef(nth(1, raw))
				b2 := xaireParseBlkRef(nth(2, raw))
				cr := xaireParseClauses(alTail(alTail(alTail(raw))), nil, nil, nil)
				if alTruthy(xaireErrP(cnd)) {
					return cnd
				} else if alTruthy(xaireErrP(b1)) {
					return b1
				} else if alTruthy(xaireErrP(b2)) {
					return b2
				} else if alTruthy(xaireErrP(cr)) {
					return cr
				} else {
					return xaireOk([]any{xaireInstTag(alHead(form), op), op, []any{alTail(cnd), alTail(b1), alTail(b2)}})
				}
			}
		} else if alEqual(op, "jump") {
			raw := alTail(form)
			if (raw == nil) {
				return xaireErr("jump requires target")
			} else {
				split := xaireSplitTailClauses(reverse(alTail(raw)), nil)
				ra := alCons(alHead(raw), alHead(split))
				cr := xaireParseClauses(alTail(split), nil, nil, nil)
				br1 := func() any {
					if ((xaireListLen(ra) == 1) && pairp(alHead(ra))) {
						return xaireParseBlkRef(alHead(ra))
					} else {
						bn := xaireIdentStr(alHead(ra))
						ar := xaireParseBlkRefArgs(alTail(ra), nil)
						if (bn == nil) {
							return xaireErr("invalid jump target")
						} else if alTruthy(xaireErrP(ar)) {
							return ar
						} else {
							return xaireOk([]any{alSym("blk-ref"), bn, alTail(ar)})
						}
					}
				}()
				if alTruthy(xaireErrP(br1)) {
					return br1
				} else if alTruthy(xaireErrP(cr)) {
					return cr
				} else {
					return xaireOk([]any{xaireInstTag(alHead(form), op), op, []any{alTail(br1)}, nth(2, alTail(cr))})
				}
			}
		} else if alEqual(op, "switch") {
			raw := alTail(form)
			if (xaireListLen(raw) < 2) {
				return xaireErr("switch requires value, arms, default")
			} else {
				vr := xaireParseOperand(alHead(raw))
				rest := alTail(raw)
				if alTruthy(xaireErrP(vr)) {
					return vr
				} else {
					r1 := alHead(rest)
					if (alTruthy(xaireGroupedSwArmsP(r1)) &&
						(xaireListLen(rest) >= 2) &&
						alTruthy(xaireDefaultClauseP(nth(1, rest)))) {
						ar := xaireParseSwArms(r1, nil)
						dr := xaireParseBlkRef(nth(1, nth(1, rest)))
						if alTruthy(xaireErrP(ar)) {
							return ar
						} else if alTruthy(xaireErrP(dr)) {
							return dr
						} else {
							return xaireOk(
								[]any{
									xaireInstTag(alHead(form), op),
									op,
									alCons(alTail(vr), xaireAppend(alTail(ar), []any{alTail(dr)})),
								},
							)
						}
					} else {
						sr := xaireSplitSwitchFlat(rest, nil)
						if alTruthy(xaireErrP(sr)) {
							return sr
						} else {
							si := alTail(sr)
							ar := xaireParseSwArms(nth(0, si), nil)
							dr := xaireParseBlkRef(nth(1, nth(1, si)))
							if alTruthy(xaireErrP(ar)) {
								return ar
							} else if alTruthy(xaireErrP(dr)) {
								return dr
							} else {
								return xaireOk(
									[]any{
										xaireInstTag(alHead(form), op),
										op,
										alCons(alTail(vr), xaireAppend(alTail(ar), []any{alTail(dr)})),
									},
								)
							}
						}
					}
				}
			}
		} else {
			split := xaireSplitTailClauses(reverse(alTail(form)), nil)
			ar := xaireParseOpArgs(op, alHead(split))
			cr := xaireParseClauses(alTail(split), nil, nil, nil)
			if alTruthy(xaireErrP(ar)) {
				return ar
			} else if alTruthy(xaireErrP(cr)) {
				return cr
			} else {
				return xaireOk([]any{xaireInstTag(alHead(form), op), op, alTail(ar), nth(2, alTail(cr))})
			}
		}
	}
}

// Parses a block's instruction sequence and final terminator, rejecting empty blocks without a terminator.
func xaireParseBlkBody(xs XaaeAnyList, acc XaaeAnyList) XaaeParseRes {
	if (xs == nil) {
		return xaireErr("block missing terminator")
	} else if (alTail(xs) == nil) {
		tr := xaireParseTerm(alHead(xs))
		if alTruthy(xaireErrP(tr)) {
			return tr
		} else {
			return xaireOk(alCons(reverse(acc), alTail(tr)))
		}
	} else {
		ir := xaireParseInst(alHead(xs))
		if alTruthy(xaireErrP(ir)) {
			return ir
		} else {
			return xaireParseBlkBody(alTail(xs), alCons(alTail(ir), acc))
		}
	}
}

// Parses `(block name (params...) [(attrs ...)] insts... term)` into a `blk` record with a vector of instructions.
func xaireParseBlock(form any) XaaeParseRes {
	if (!(pairp(form) && alTruthy(xaireProperListP(form)) && (xaireListLen(form) >= 4))) {
		return xaireErr("malformed block")
	} else {
		hd := xaireIdentStr(alHead(form))
		bname := xaireIdentStr(nth(1, form))
		pforms := nth(2, form)
		rest := alTail(alTail(alTail(form)))
		if (!(alEqual(hd, "block"))) {
			return xaireErr("expected (block ...)")
		} else if (bname == nil) {
			return xaireErr("invalid block name")
		} else if (!alTruthy(xaireProperListP(pforms))) {
			return xaireErr("block params must be list")
		} else {
			pr := xaireParseParamsLoop(pforms, nil)
			if alTruthy(xaireErrP(pr)) {
				return pr
			} else {
				hasAttrs := alAnd(
					pairp(rest),
					func() any {
						return alAnd(
							pairp(alHead(rest)),
							func() any {
								return alAnd(
									xaireProperListP(alHead(rest)),
									func() any {
										return alEqual(xaireIdentStr(alHead(alHead(rest))), "attrs")
									},
								)
							},
						)
					},
				)
				body := func() any { if alTruthy(hasAttrs) { return alTail(rest) }; return rest }()
				br1 := xaireParseBlkBody(body, nil)
				if alTruthy(xaireErrP(br1)) {
					return br1
				} else {
					return xaireOk([]any{alSym("blk"), bname, alTail(pr), xaireListToVec(alHead(alTail(br1))), alTail(alTail(br1))})
				}
			}
		}
	}
}

// Records declared parameter types into a function's `valtypes` map for width-sensitive AIR-L ops.
func xaireRegParamsTypes(params XaaeAnyList, valtypes XaaeStrMap) XaaeStrMap {
	if (params == nil) {
		return valtypes
	} else {
		p := alHead(params)
		return xaireRegParamsTypes(alTail(params), alPut(valtypes, nth(0, p), nth(1, p)))
	}
}

// Records declared SSA destination types into a function's `valtypes` map.
func xaireRegDstsTypes(dsts XaaeAnyList, op string, args XaaeAnyList, valtypes XaaeStrMap) XaaeStrMap {
	if (dsts == nil) {
		return valtypes
	} else {
		d := alHead(dsts)
		dname := nth(0, d)
		__th_1 := d
		__th_2 := nth(1, __th_1)
		__th_3 := alPut(valtypes, dname, __th_2)
		return xaireRegDstsTypes(alTail(dsts), op, args, __th_3)
	}
}

// Walks a block's instruction vector to register all SSA destination types in `valtypes`.
func xaireRegInstsTypes(insts XaaeAnyVec, i int64, n int64, valtypes XaaeStrMap) XaaeStrMap {
	if (i >= n) {
		return valtypes
	} else {
		ins := alVecRef(insts, i)
		return xaireRegInstsTypes(
			insts,
			alWrap((i + 1)),
			n,
			xaireRegDstsTypes(nth(1, ins), nth(2, ins), nth(3, ins), valtypes),
		)
	}
}

// Parses all basic blocks of a function into a block map, tracking the entry block name and accumulated `valtypes`.
func xaireParseBlocksLoop(bforms XaaeAnyList, blkMap XaaeStrMap, firstBlk any, valtypes XaaeStrMap) XaaeParseRes {
	if (bforms == nil) {
		return xaireOk([]any{blkMap, firstBlk, valtypes})
	} else {
		br1 := xaireParseBlock(alHead(bforms))
		if alTruthy(xaireErrP(br1)) {
			return br1
		} else {
			blk := alTail(br1)
			bn := nth(1, blk)
			fb := func() any { if (firstBlk == nil) { return bn }; return firstBlk }()
			vt1 := xaireRegParamsTypes(nth(2, blk), valtypes)
			insts := nth(3, blk)
			vt2 := xaireRegInstsTypes(insts, 0, alLen(insts), vt1)
			return xaireParseBlocksLoop(alTail(bforms), alPut(blkMap, bn, blk), fb, vt2)
		}
	}
}

// Parses `(func name (params...) [-> (rets...)] [(attrs ...)] blocks...)` into an executable `fn` record.
func xaireParseFunc(form any) XaaeParseRes {
	if (!(pairp(form) && alTruthy(xaireProperListP(form)) && (xaireListLen(form) >= 4))) {
		return xaireErr("malformed func")
	} else {
		hd := xaireIdentStr(alHead(form))
		fname := xaireIdentStr(nth(1, form))
		pforms := nth(2, form)
		afterP := alTail(alTail(alTail(form)))
		if (!(alEqual(hd, "func"))) {
			return xaireErr("expected (func ...)")
		} else if (fname == nil) {
			return xaireErr("invalid func name")
		} else if (!alTruthy(xaireProperListP(pforms))) {
			return xaireErr("func params must be list")
		} else {
			pr := xaireParseParamsLoop(pforms, nil)
			if alTruthy(xaireErrP(pr)) {
				return pr
			} else {
				hasArrow := (pairp(afterP) && alEqual(xaireIdentStr(alHead(afterP)), "->"))
				rr := func() any { if alTruthy(hasArrow) { return func() any { if (pairp(alTail(afterP)) && alTruthy(xaireProperListP(nth(1, afterP)))) { return xaireParseRetsLoop(nth(1, afterP), nil) }; return xaireErr("-> must be followed by return types") }() }; return xaireOk(nil) }()
				body0 := func() any { if alTruthy(hasArrow) { return alTail(alTail(afterP)) }; return afterP }()
				if alTruthy(xaireErrP(rr)) {
					return rr
				} else {
					hasAttrs := alAnd(
						pairp(body0),
						func() any {
							return alAnd(
								pairp(alHead(body0)),
								func() any {
									return alAnd(
										xaireProperListP(alHead(body0)),
										func() any {
											return alEqual(xaireIdentStr(alHead(alHead(body0))), "attrs")
										},
									)
								},
							)
						},
					)
					bforms := func() any { if alTruthy(hasAttrs) { return alTail(body0) }; return body0 }()
					if (bforms == nil) {
						return xaireErr("func requires at least one block")
					} else {
						br1 := xaireParseBlocksLoop(bforms, map[any]any{}, nil, xaireRegParamsTypes(alTail(pr), map[any]any{}))
						if alTruthy(xaireErrP(br1)) {
							return br1
						} else {
							bi := alTail(br1)
							return xaireOk(
								[]any{
									alSym("fn"),
									fname,
									alTail(pr),
									alTail(rr),
									nth(0, bi),
									nth(1, bi),
									nth(2, bi),
									func() any { if alTruthy(hasAttrs) { return alTail(alHead(body0)) }; return nil }(),
								},
							)
						}
					}
				}
			}
		}
	}
}

// Checks that a data payload element is an integer byte in 0..255.
func xaireByteIntP(x any) bool {
	return (numberp(x) && (!f64p(x)) && (x >= 0) && (x <= 255))
}

// Validates that a list contains only integer byte values 0..255.
func xaireByteListOkP(xs any) bool {
	if (xs == nil) {
		return true
	} else if pairp(xs) {
		if alTruthy(xaireByteIntP(alHead(xs))) {
			return xaireByteListOkP(alTail(xs))
		} else {
			panic("non-exhaustive")
		}
	} else {
		return nil
	}
}

// Validates and extracts byte elements 0..255 from a vector data payload.
func xaireByteVecToList(v XaaeAnyVec, i int64, n int64, acc XaaeIntList) (any, any) {
	if (i >= n) {
		return true, reverse(acc)
	} else {
		b := alVecRef(v, i)
		if alTruthy(xaireByteIntP(b)) {
			return xaireByteVecToList(v, alWrap((i + 1)), n, alCons(b, acc))
		} else {
			return nil, "invalid byte in vector"
		}
	}
}

// Accepts either a list or vector of bytes 0..255 for `bytes` and `raw` data declarations.
func xaireExtractByteList(payload any) any {
	if alTruthy(xaireByteListOkP(payload)) {
		return alValues(true, payload)
	} else if vecp(payload) {
		return xaireByteVecToList(payload, 0, alLen(payload), nil)
	} else {
		return alValues(nil, "expected list or vector of bytes 0..255")
	}
}

// Converts a list of byte integers into a host byte-string.
func xaireByteListToStrLoop(bs XaaeIntList, acc XaaeStrList) string {
	if (bs == nil) {
		return bytesConcat(reverse(acc))
	} else {
		return xaireByteListToStrLoop(alTail(bs), alCons(bytesByte(alHead(bs)), acc))
	}
}

// Encodes a host string as a NUL-terminated list of byte integers for `raw` data materialization.
func xaireStrToCbytesLoop(s string, i int64, n int64, acc XaaeIntList) XaaeIntList {
	if (i >= n) {
		return reverse(alCons(0, acc))
	} else {
		return xaireStrToCbytesLoop(s, alWrap((i + 1)), n, alCons(alAt(s, i), acc))
	}
}

// Resolves a `(data label kind payload)` declaration into its runtime value or deferred `xaire-raw-bytes` buffer.
func xaireResolveDataVal(kind string, payload any) any {
	if alEqual(kind, "string") {
		return alValues(true, func() any { if stringp(payload) { return payload }; return alStr(payload) }())
	} else if alEqual(kind, "bytes") {
		if stringp(payload) {
			return alValues(true, payload)
		} else {
			ok, bs := xaireExtractByteList(payload)
			if (ok == nil) {
				return alValues(nil, alCat("invalid bytes payload: ", bs))
			} else {
				return alValues(true, xaireByteListToStrLoop(bs, nil))
			}
		}
	} else if alEqual(kind, "raw") {
		if (numberp(payload) && (!f64p(payload))) {
			return alValues(true, xaireMkI64(payload))
		} else if stringp(payload) {
			return alValues(true, []any{alSym("xaire-raw-bytes"), xaireStrToCbytesLoop(payload, 0, alLen(payload), nil)})
		} else {
			ok, bs := xaireExtractByteList(payload)
			if (ok == nil) {
				return alValues(nil, alCat("invalid raw payload: ", bs))
			} else {
				return alValues(true, []any{alSym("xaire-raw-bytes"), bs})
			}
		}
	} else if alEqual(kind, "symbol") {
		return alValues(true, func() any { if symbolp(payload) { return payload }; return alSym(alStr(payload)) }())
	} else if alEqual(kind, "bigint") {
		return alValues(true, func() any {
			if numberp(payload) {
				return payload
			} else if stringp(payload) {
				return alInt(payload)
			} else {
				return alInt(alStr(payload))
			}
		}())
	} else if alEqual(kind, "f64") {
		return alValues(true, func() any {
			if f64p(payload) {
				return payload
			} else if numberp(payload) {
				return f64(payload)
			} else if stringp(payload) {
				fv := xaireParseF64Str(payload)
				if f64p(fv) {
					return fv
				} else {
					return f64(0)
				}
			} else {
				return f64(0)
			}
		}())
	} else if alEqual(kind, "vec") {
		return alValues(true, func() any {
			if vecp(payload) {
				return payload
			} else if (payload == nil) {
				return []any{}
			} else if alTruthy(xaireProperListP(payload)) {
				return xaireListToVec(payload)
			} else {
				return []any{payload}
			}
		}())
	} else if alEqual(kind, "pair") {
		return alValues(true, payload)
	} else {
		return alValues(true, payload)
	}
}

// Parses top-level `(air-module ...)` items (`attrs`, `data`, `func`) into data/function maps and declaration order.
func xaireParseModItems(items XaaeAnyList, dataMap XaaeStrMap, fnMap XaaeStrMap, fnOrder XaaeStrList) XaaeParseRes {
	if (items == nil) {
		return xaireOk([]any{dataMap, fnMap, reverse(fnOrder)})
	} else {
		it := alHead(items)
		if (!(pairp(it) && alTruthy(xaireProperListP(it)))) {
			return xaireErr("malformed module item")
		} else {
			hd := xaireIdentStr(alHead(it))
			if alEqual(hd, "attrs") {
				return xaireParseModItems(alTail(items), dataMap, fnMap, fnOrder)
			} else if alEqual(hd, "data") {
				if (!(xaireListLen(it) == 4)) {
					return xaireErr("(data LABEL KIND PAYLOAD) expects 3 args")
				} else {
					lbl := xaireIdentStr(nth(1, it))
					kind := xaireIdentStr(nth(2, it))
					pl := nth(3, it)
					if ((lbl == nil) || (kind == nil)) {
						return xaireErr("invalid data label/kind")
					} else {
						ok, dv := xaireResolveDataVal(kind, pl)
						if (ok == nil) {
							return xaireErr(dv)
						} else {
							return xaireParseModItems(alTail(items), alPut(dataMap, lbl, dv), fnMap, fnOrder)
						}
					}
				}
			} else if alEqual(hd, "func") {
				fr := xaireParseFunc(it)
				if alTruthy(xaireErrP(fr)) {
					return fr
				} else {
					fn := alTail(fr)
					return xaireParseModItems(
						alTail(items),
						dataMap,
						alPut(fnMap, nth(1, fn), fn),
						alCons(nth(1, fn), fnOrder),
					)
				}
			} else {
				return xaireErr(alCat("unknown module item ", func() any { if stringp(hd) { return hd }; return "" }()))
			}
		}
	}
}

// Parses a full AIR-H/AIR-L module string into a `mod` record, reporting syntax or schema errors without crashing.
func xaireParseModule(src any) XaaeParseRes {
	if (!stringp(src)) {
		return xaireErr("expected string AIR source")
	} else {
		pr := xaireSafeParseLisp(src)
		if alTruthy(xaireErrP(pr)) {
			return pr
		} else {
			forms := alTail(pr)
			if (forms == nil) {
				return xaireErr("empty AIR source")
			} else if pairp(alTail(forms)) {
				return xaireErr("expected single (air-module ...) form")
			} else {
				m := alHead(forms)
				if (!(pairp(m) &&
					alTruthy(xaireProperListP(m)) &&
					(xaireListLen(m) >= 2) &&
					alEqual(xaireIdentStr(alHead(m)), "air-module"))) {
					return xaireErr("expected (air-module NAME ...)")
				} else {
					ir := xaireParseModItems(alTail(alTail(m)), map[any]any{}, map[any]any{}, nil)
					if alTruthy(xaireErrP(ir)) {
						return ir
					} else {
						info := alTail(ir)
						return xaireOk([]any{alSym("mod"), xaireIdentStr(nth(1, m)), nth(0, info), nth(1, info), nth(2, info)})
					}
				}
			}
		}
	}
}

// Engine state is private to the interpreter; AIR values never observe this representation.
type XaaeState = []any

// Reads slot 0 of engine state: the currently executing function record.
// macro
func xaireStFn(st any) any {
	return alQuasiquote(alList(alSym("vec-ref"), alUnquote(st), 0))
}

// Reads slot 1 of engine state: the currently executing basic block record.
// macro
func xaireStBlk(st any) any {
	return alQuasiquote(alList(alSym("vec-ref"), alUnquote(st), 1))
}

// Reads slot 2 of engine state: the instruction index within the current block.
// macro
func xaireStPc(st any) any {
	return alQuasiquote(alList(alSym("vec-ref"), alUnquote(st), 2))
}

// Reads slot 3 of engine state: the SSA variable environment map (plus symbol-keyed MV result-count tables).
// macro
func xaireStEnv(st any) any {
	return alQuasiquote(alList(alSym("vec-ref"), alUnquote(st), 3))
}

// Reads slot 4 of engine state: the explicit call-return frame stack.
// local
func xaireStCstk(st XaaeState) XaaeAnyList {
	return alVecRef(st, 4)
}

// Reads slot 5 of engine state: the dynamic `h.catch.enter` handler stack.
// local
func xaireStKstk(st XaaeState) XaaeAnyList {
	return alVecRef(st, 5)
}

// Reads slot 6 of engine state: the active arena stack of `(gen-id . owner-fid)` pairs.
// macro
func xaireStAstk(st any) any {
	return alQuasiquote(alList(alSym("vec-ref"), alUnquote(st), 6))
}

// Reads slot 7 of engine state: the next monotonic arena generation counter.
// macro
func xaireStNgen(st any) any {
	return alQuasiquote(alList(alSym("vec-ref"), alUnquote(st), 7))
}

// Reads slot 8 of engine state: the map of exited/dead arena generations for UAF detection.
// macro
func xaireStDgen(st any) any {
	return alQuasiquote(alList(alSym("vec-ref"), alUnquote(st), 8))
}

// Reads slot 9 of engine state: the map from 8-byte aligned heap addresses to owning arena generations.
// local
func xaireStAgen(st XaaeState) XaaeIntMap {
	return alVecRef(st, 9)
}

// Reads slot 10 of engine state: the virtual memory map of 8-byte aligned addresses to words.
// macro
func xaireStMem(st any) any {
	return alQuasiquote(alList(alSym("vec-ref"), alUnquote(st), 10))
}

// Reads slot 11 of engine state: the virtual heap bump pointer.
// local
func xaireStHp(st XaaeState) any {
	return alVecRef(st, 11)
}

// Reads slot 12 of engine state: the simulated Thread Context slot map.
// macro
func xaireStTc(st any) any {
	return alQuasiquote(alList(alSym("vec-ref"), alUnquote(st), 12))
}

// Reads slot 13 of engine state: remaining execution fuel before trapping with `fuel`.
// macro
func xaireStFuel(st any) any {
	return alQuasiquote(alList(alSym("vec-ref"), alUnquote(st), 13))
}

// Reads slot 14 of engine state: the monotonic cycle counter returned by `l.cycles`.
// local
func xaireStCyc(st XaaeState) any {
	return alVecRef(st, 14)
}

// Reads slot 15 of engine state: the module `(data ...)` label-to-value map.
// macro
func xaireStData(st any) any {
	return alQuasiquote(alList(alSym("vec-ref"), alUnquote(st), 15))
}

// Reads slot 16 of engine state: the module function-name-to-record map.
// macro
func xaireStFmap(st any) any {
	return alQuasiquote(alList(alSym("vec-ref"), alUnquote(st), 16))
}

// Reads slot 17 of engine state: the `--check-facts` dynamic verification toggle.
// macro
func xaireStChkf(st any) any {
	return alQuasiquote(alList(alSym("vec-ref"), alUnquote(st), 17))
}

// Reads slot 18 of engine state: the next monotonic call frame id counter.
// local
func xaireStNfid(st XaaeState) int64 {
	return alVecRef(st, 18)
}

// Reads slot 19 of engine state: the current call frame id used to scope catch/arena frames and O(1) TCO.
// local
func xaireStCfid(st XaaeState) int64 {
	return alVecRef(st, 19)
}

// Reads slot 20 of engine state: the map from heap allocation base addresses to byte sizes for evacuation.
// local
func xaireStAsize(st XaaeState) XaaeIntMap {
	return alVecRef(st, 20)
}

// Reads slot 21 of engine state: the active closure value exposed by `l.clo.self`.
// local
func xaireStCurClo(st XaaeState) any {
	return alVecRef(st, 21)
}

// Advances engine state to the next block/PC/environment while decrementing fuel and incrementing cycles by 1.
// local
func xaireStWithPc(st XaaeState, fn XaaeAnyList, blk XaaeAnyList, pc int64, env XaaeEnvMap) XaaeState {
	return []any{
		fn,
		blk,
		pc,
		env,
		alVecRef(st, 4),
		alVecRef(st, 5),
		alVecRef(st, 6),
		alVecRef(st, 7),
		alVecRef(st, 8),
		alVecRef(st, 9),
		alVecRef(st, 10),
		alVecRef(st, 11),
		alVecRef(st, 12),
		(alVecRef(st, 13) - 1),
		(alVecRef(st, 14) + 1),
		alVecRef(st, 15),
		alVecRef(st, 16),
		alVecRef(st, 17),
		alVecRef(st, 18),
		alVecRef(st, 19),
		alVecRef(st, 20),
		alVecRef(st, 21),
	}
}

// Updates engine state after a memory, heap, or TC mutation while charging the operation's fuel cost.
// local
func xaireStWithMem(st XaaeState, pc int64, env XaaeEnvMap, agen XaaeIntMap, mem XaaeMemMap, hp any, tc XaaeMemMap, fuelCost any, asize XaaeIntMap) XaaeState {
	return []any{
		alVecRef(st, 0),
		alVecRef(st, 1),
		pc,
		env,
		alVecRef(st, 4),
		alVecRef(st, 5),
		alVecRef(st, 6),
		alVecRef(st, 7),
		alVecRef(st, 8),
		agen,
		mem,
		hp,
		tc,
		(alVecRef(st, 13) - fuelCost),
		(alVecRef(st, 14) + fuelCost),
		alVecRef(st, 15),
		alVecRef(st, 16),
		alVecRef(st, 17),
		alVecRef(st, 18),
		alVecRef(st, 19),
		asize,
		alVecRef(st, 21),
	}
}

// Unwraps an integer/pointer operand or returns a `type` trap naming the instruction.
func xaireReqInt(v any, op string) (any, any) {
	n := xaireUnwrapInt(v)
	if numberp(n) {
		return true, n
	} else {
		return nil, []any{alSym("trap"), "type", alCat(op, ": expected integer/ptr, got ", xaireFormatVal(v))}
	}
}

// Unwraps an f64 operand or returns a `type` trap naming the instruction.
func xaireReqF64(v any, op string) (any, any) {
	x := xaireUnwrapF64(v)
	if f64p(x) {
		return true, x
	} else {
		return nil, []any{alSym("trap"), "type", alCat(op, ": expected f64, got ", xaireFormatVal(v))}
	}
}

// Marks a failed environment lookup without confusing it with a bound AIR nil value.
// local
func xaireMissingOperand() any {
	return nil
}

// Evaluates a parsed AIR operand using one environment lookup, preserving bound nil and operand traps.
// local
func xaireEvalOp(op XaaeAnyList, env XaaeEnvMap, modData XaaeStrMap, valtypes XaaeStrMap) any {
	__xar_case_k := alHead(op)
	switch __xar_case_k {
	case alSym("var"):
		nm := alHead(alTail(op))
		v := alMapGetOr(env, nm, xaireMissingOperand)
		if alEq(v, xaireMissingOperand) {
			return alValues(nil, []any{alSym("trap"), "user", alCat("undefined SSA variable: ", nm)})
		} else {
			return alValues(true, v)
		}
	case alSym("imm-i"):
		return alValues(true, xaireMkI64(alHead(alTail(op))))
	case alSym("imm-f"):
		return alValues(true, xaireMkF64(alHead(alTail(op))))
	case alSym("imm-nil"):
		return alValues(true, nil)
	case alSym("imm-t"):
		return alValues(true, true)
	case alSym("imm-sym"):
		return alValues(true, alSym(alHead(alTail(op))))
	case alSym("imm-str"), alSym("imm-quote"):
		return alValues(true, alHead(alTail(op)))
	case alSym("imm-data"):
		lbl := alHead(alTail(op))
		v := alMapGetOr(modData, lbl, xaireMissingOperand)
		if alEq(v, xaireMissingOperand) {
			return alValues(nil, []any{alSym("trap"), "user", alCat("unknown data label: ", lbl)})
		} else {
			return alValues(true, v)
		}
	default:
		return alValues(nil, []any{alSym("trap"), "user", alCat("cannot evaluate operand ", formatSexp(op))})
	}
}

// Collects long operand lists without growing the host stack, trapping at the first undefined operand.
// local
func xaireEvalOpsLoop(ops XaaeAnyList, env XaaeEnvMap, modData XaaeStrMap, valtypes XaaeStrMap, acc XaaeAnyList) (any, any) {
	if (ops == nil) {
		return true, reverse(acc)
	} else {
		ok, v := xaireEvalOp(alHead(ops), env, modData, valtypes)
		if (ok == nil) {
			return nil, v
		} else {
			return xaireEvalOpsLoop(alTail(ops), env, modData, valtypes, alCons(v, acc))
		}
	}
}

// Build the common zero-, one- and two-operand lists directly, preserving left-to-right traps.
// local
func xaireEvalOps(ops XaaeAnyList, env XaaeEnvMap, modData XaaeStrMap, valtypes XaaeStrMap) (any, any) {
	if (ops == nil) {
		return true, nil
	} else {
		ok, a := xaireEvalOp(alHead(ops), env, modData, valtypes)
		if (ok == nil) {
			return nil, a
		} else {
			rest := alTail(ops)
			if (rest == nil) {
				return true, []any{a}
			} else {
				ok2, b := xaireEvalOp(alHead(rest), env, modData, valtypes)
				if (ok2 == nil) {
					return nil, b
				} else {
					tail := alTail(rest)
					if (tail == nil) {
						return true, []any{a, b}
					} else {
						return xaireEvalOpsLoop(tail, env, modData, valtypes, []any{b, a})
					}
				}
			}
		}
	}
}

// Determines an operand's static AIR type from `valtypes` (or immediate tag) for width-sensitive ops like `l.sext`/`l.store`.
func xaireOpValType(op XaaeAnyList, valtypes XaaeStrMap) any {
	tag := alHead(op)
	if alEq(tag, alSym("var")) {
		return alMapGetOr(valtypes, nth(1, op), "val")
	} else if alEq(tag, alSym("imm-i")) {
		return "i64"
	} else if alEq(tag, alSym("imm-f")) {
		return "f64"
	} else {
		return "val"
	}
}

// Binds all parameter names to argument values in parallel before fact checks so cross-param `(len-of ...)` sees new bindings.
// local
func xaireBindParamsEnv(params XaaeAnyList, vals XaaeAnyList, env XaaeEnvMap, ctx string) any {
	if ((params == nil) && (vals == nil)) {
		return alValues(true, env)
	} else if ((params == nil) || (vals == nil)) {
		return alValues(nil, []any{alSym("trap"), "arity", alCat(ctx, ": parameter arity mismatch")})
	} else {
		return xaireBindParamsEnv(
			alTail(params),
			alTail(vals),
			alPut(env, nth(0, alHead(params)), alHead(vals)),
			ctx,
		)
	}
}

// Runs `--check-facts` assertions on every parameter after the full parameter environment has been bound.
func xaireCheckParamsFacts(params XaaeAnyList, env XaaeEnvMap, deadGens XaaeGenSet, mem XaaeMemMap, ctx string) (any, any) {
	if (params == nil) {
		return true, nil
	} else {
		p := alHead(params)
		nm := nth(0, p)
		facts := nth(2, p)
		if (facts == nil) {
			return xaireCheckParamsFacts(alTail(params), env, deadGens, mem, ctx)
		} else {
			ok, err := xaireCheckFactsList(alGet(env, nm), facts, env, deadGens, mem, alCat(ctx, " param ", nm))
			if (ok == nil) {
				return nil, err
			} else {
				return xaireCheckParamsFacts(alTail(params), env, deadGens, mem, ctx)
			}
		}
	}
}

// Binds function or block parameters with arity checking and optional `--check-facts` verification.
func xaireBindParamsLoop(params XaaeAnyList, vals XaaeAnyList, env XaaeEnvMap, chkFacts bool, deadGens XaaeGenSet, mem XaaeMemMap, ctx string) any {
	ok, nenv := xaireBindParamsEnv(params, vals, env, ctx)
	if (ok == nil) {
		return alValues(nil, nenv)
	} else if (chkFacts == nil) {
		return alValues(true, nenv)
	} else {
		ok2, err := xaireCheckParamsFacts(params, nenv, deadGens, mem, ctx)
		if (ok2 == nil) {
			return alValues(nil, err)
		} else {
			return alValues(true, nenv)
		}
	}
}

// Binds instruction SSA destinations to result values and checks trailing `(facts ...)` on dst0 only.
// local
func xaireBindDstsLoop(dsts XaaeAnyList, vals XaaeAnyList, env XaaeEnvMap, facts XaaeAnyList, chkFacts bool, deadGens XaaeGenSet, mem XaaeMemMap, ctx string) any {
	if (dsts == nil) {
		return alValues(true, env)
	} else if (vals == nil) {
		return alValues(nil, []any{alSym("trap"), "arity", alCat(ctx, ": missing return value")})
	} else {
		d := alHead(dsts)
		nm := alHead(d)
		v := alHead(vals)
		env1 := alPut(env, nm, v)
		rest := alTail(dsts)
		if (alTruthy(chkFacts) && (!(facts == nil))) {
			ok, err := xaireCheckFactsList(v, facts, env1, deadGens, mem, alCat(ctx, " dst ", nm))
			if (ok == nil) {
				return alValues(nil, err)
			} else if (rest == nil) {
				return alValues(true, env1)
			} else {
				return xaireBindDstsLoop(rest, alTail(vals), env1, nil, chkFacts, deadGens, mem, ctx)
			}
		} else if (rest == nil) {
			return alValues(true, env1)
		} else {
			return xaireBindDstsLoop(rest, alTail(vals), env1, nil, chkFacts, deadGens, mem, ctx)
		}
	}
}

// Evaluates edge arguments, binds target block parameters (with parallel swap semantics), and transfers control.
func xaireJumpToBlk(st XaaeState, fn XaaeAnyList, bname string, edgeArgOps XaaeAnyList) (any, any) {
	blkMap := nth(4, fn)
	tblk := alGet(blkMap, bname)
	if (tblk == nil) {
		return nil, []any{alSym("trap"), "user", alCat("unknown block: ", bname)}
	} else {
		env := xaireStEnv(st)
		vt := nth(6, fn)
		mdata := xaireStData(st)
		ok, eargs := xaireEvalOps(edgeArgOps, env, mdata, vt)
		if (ok == nil) {
			return nil, eargs
		} else {
			ok2, nenv := xaireBindParamsLoop(
	nth(2, tblk),
	eargs,
	env,
	xaireStChkf(st),
	xaireStDgen(st),
	xaireStMem(st),
	alCat(nth(1, fn), ":", bname),
)
			if (ok2 == nil) {
				return nil, nenv
			} else {
				return true, xaireStWithPc(st, fn, tblk, 0, nenv)
			}
		}
	}
}

// Pops any stale `h.catch.enter` entries owned by frames deeper than the returning frame id.
func xaireDropCatchesForFrame(kstk XaaeAnyList, rfid int64) XaaeAnyList {
	if (kstk == nil) {
		return nil
	} else if (nth(0, alHead(kstk)) > rfid) {
		return xaireDropCatchesForFrame(alTail(kstk), rfid)
	} else {
		return kstk
	}
}

// Unwinds the arena stack down to a saved catch depth, marking all unwound arena generations dead.
func xaireUnwindArenasTo(astk XaaeArenaStack, targetDepth int64, dgen XaaeGenSet) struct{ Head XaaeArenaStack; Tail XaaeGenSet } {
	if (xaireListLen(astk) <= targetDepth) {
		return alCons(astk, dgen)
	} else {
		return xaireUnwindArenasTo(alTail(astk), targetDepth, alPut(dgen, alHead(alHead(astk)), true))
	}
}

// Tail-recursive 56-bit polynomial hash loop used to synthesize non-aliasing pseudo-addresses.
func xaireStrHash56Loop(s string, i int64, n int64, h int64) int64 {
	if (i >= n) {
		return (1 + alMod(h, 72057594037927935))
	} else {
		return xaireStrHash56Loop(
			s,
			alWrap((i + 1)),
			n,
			alMod(((h * 131) + (alAt(s, i) + 1)), 72057594037927936),
		)
	}
}

// Computes a deterministic nonzero 56-bit hash for `l.val.bits` and `l.sym.addr` synthetic pointers.
func xaireStrHash56(s string) int64 {
	return xaireStrHash56Loop(s, 0, alLen(s), 2166136261)
}

// Share boxed f64 arithmetic between AIR-H instructions and AIR-L runtime fallbacks.
func xaireBoxedF64Binop(op string, a float64, b float64, astk XaaeArenaStack) any {
	return xaireWrapArena(
		func() any {
			if (alEqual(op, "h.add") || alEqual(op, "rt_add2") || alEqual(op, "rt_b_add")) {
				return (a + b)
			} else if (alEqual(op, "h.sub") || alEqual(op, "rt_sub2") || alEqual(op, "rt_b_sub")) {
				return (a - b)
			} else if (alEqual(op, "h.mul") || alEqual(op, "rt_mul2") || alEqual(op, "rt_b_mul")) {
				return (a * b)
			} else {
				return (a / b)
			}
		}(),
		astk,
	)
}

// Share the IEEE ordered comparisons admitted by the dynamic numeric operations.
func xaireBoxedF64Cmp(op string, a float64, b float64) bool {
	if (alEqual(op, "h.lt") || alEqual(op, "rt_b_lt")) {
		return (a < b)
	} else if (alEqual(op, "h.gt") || alEqual(op, "rt_b_gt")) {
		return (a > b)
	} else {
		return (a == b)
	}
}

// Map a later direct-fold step's slow path (`rt_add2_fold`, `rt_sub2_fold`, `rt_mul2_fold`) to its binary routine:
// both trap on a mixed f64/non-f64 pair (only the native diagnostic text differs), so they share one implementation.
func xaireRtFoldBase(rname string) string {
	if alEqual(rname, "rt_add2_fold") {
		return "rt_add2"
	} else if alEqual(rname, "rt_sub2_fold") {
		return "rt_sub2"
	} else if alEqual(rname, "rt_mul2_fold") {
		return "rt_mul2"
	} else {
		return rname
	}
}

// Implements runtime numeric binary routines (`rt_add2`, `rt_b_add`, etc.) with BigInt arena wrapping and div0 traps.
func xaireRtNumBinop(rname string, vals XaaeAnyList, dgen XaaeGenSet, astk XaaeArenaStack, mem XaaeMemMap) (any, any) {
	if (!(xaireListLen(vals) == 2)) {
		return nil, []any{alSym("trap"), "arity", alCat(rname, " expects 2 args")}
	} else {
		ok1, a := xaireDerefMem(nth(0, vals), dgen, mem)
		if (ok1 == nil) {
			return nil, a
		} else {
			ok2, b := xaireDerefMem(nth(1, vals), dgen, mem)
			if (ok2 == nil) {
				return nil, b
			} else if (numberp(a) && numberp(b)) {
				if ((alEqual(rname, "rt_div2") || alEqual(rname, "rt_mod2")) && (b == 0)) {
					return nil, []any{alSym("trap"), "div0", alCat(rname, ": division by zero")}
				} else {
					r := func() any {
						if (alEqual(rname, "rt_add2") || alEqual(rname, "rt_b_add")) {
							return (a + b)
						} else if (alEqual(rname, "rt_sub2") || alEqual(rname, "rt_b_sub")) {
							return (a - b)
						} else if (alEqual(rname, "rt_mul2") || alEqual(rname, "rt_b_mul")) {
							return (a * b)
						} else if alEqual(rname, "rt_div2") {
							return alDiv(a, b)
						} else {
							return alMod(a, b)
						}
					}()
					return true, []any{func() any { if alTruthy(xaireFixnumP(r)) { return r }; return xaireWrapArena(r, astk) }()}
				}
			} else if (f64p(a) && f64p(b) && (!(alEqual(rname, "rt_mod2")))) {
				return true, []any{xaireBoxedF64Binop(rname, a, b, astk)}
			} else {
				return nil, []any{alSym("trap"), "type", alCat(rname, " expects matching numbers")}
			}
		}
	}
}

// Implements runtime numeric comparisons (`rt_b_lt`..`rt_b_num_eq`) over matching integers or f64s.
func xaireRtNumCmp(rname string, vals XaaeAnyList, dgen XaaeGenSet, mem XaaeMemMap) (any, any) {
	if (!(xaireListLen(vals) == 2)) {
		return nil, []any{alSym("trap"), "arity", alCat(rname, " expects 2 args")}
	} else {
		ok1, a := xaireDerefMem(nth(0, vals), dgen, mem)
		if (ok1 == nil) {
			return nil, a
		} else {
			ok2, b := xaireDerefMem(nth(1, vals), dgen, mem)
			if (ok2 == nil) {
				return nil, b
			} else if (numberp(a) && numberp(b)) {
				res := func() any {
					if alEqual(rname, "rt_b_lt") {
						return (a < b)
					} else if alEqual(rname, "rt_b_le") {
						return (a <= b)
					} else if alEqual(rname, "rt_b_gt") {
						return (a > b)
					} else if alEqual(rname, "rt_b_ge") {
						return (a >= b)
					} else {
						return (a == b)
					}
				}()
				return true, []any{func() any { if alTruthy(res) { return true }; return nil }()}
			} else if (f64p(a) && f64p(b) && (!(alEqual(rname, "rt_b_le") || alEqual(rname, "rt_b_ge")))) {
				return true, []any{func() any { if alTruthy(xaireBoxedF64Cmp(rname, a, b)) { return true }; return nil }()}
			} else {
				return nil, []any{alSym("trap"), "type", alCat(rname, " expects matching numbers")}
			}
		}
	}
}

// Dereferences and bounds-checks `(str/slice, i, j)` arguments for `rt_slice_chk` and `rt_str_range_*` routines.
func xaireCheckStrRange(sOp any, iOp any, jOp any, dgen XaaeGenSet, opname string) any {
	ok1, ds := xaireDeref(sOp, dgen)
	if (ok1 == nil) {
		return alValues(nil, ds)
	} else if (!(stringp(ds) || alTruthy(slicep(ds)))) {
		return alValues(nil, []any{alSym("trap"), "type", alCat(opname, ": expected string or slice")})
	} else {
		s0 := func() any { if alTruthy(slicep(ds)) { return sliceToString(ds) }; return ds }()
		slen := alLen(s0)
		ok2, di := xaireDeref(iOp, dgen)
		if (ok2 == nil) {
			return alValues(nil, di)
		} else {
			ok3, dj := xaireDeref(jOp, dgen)
			if (ok3 == nil) {
				return alValues(nil, dj)
			} else if ((!alTruthy(xaireFixnumP(di))) ||
				(!alTruthy(xaireFixnumP(dj))) ||
				(di < 0) ||
				(di > dj) ||
				(dj > slen)) {
				return alValues(nil, []any{alSym("trap"), "bounds", alCat(opname, ": range out of bounds")})
			} else {
				return alValues(true, []any{s0, di, dj})
			}
		}
	}
}

// Extracts total allocation byte size from the upper bits of an AIR-L heap object's header word.
func xaireHrefTotb(addr any, mem XaaeMemMap) any {
	w := alGet(mem, addr)
	if alTruthy(xaireTagHeadP(w, alSym("wraw"))) {
		return alDiv(nth(1, w), 256)
	} else if numberp(w) {
		return alDiv(w, 256)
	} else {
		return 0
	}
}

// Reads all boxed `val` elements of a tag-5 heap vector href (header kind 104) into a host list.
func xaireHrefVecToList(mem XaaeMemMap, addr any, i int64, n int64, acc XaaeAnyList) XaaeAnyList {
	if (i >= n) {
		return reverse(acc)
	} else {
		return xaireHrefVecToList(
			mem,
			addr,
			alWrap((i + 1)),
			n,
			alCons(xaireMemLoad(mem, (addr + 16 + (i * 8)), "val"), acc),
		)
	}
}

// Unboxes an f64 from a host float, integer, tag-5 kind-216 heap f64 href, or tag-6 heap BigInt href.
func xaireRtUnboxF64(v any, dgen XaaeGenSet, mem XaaeMemMap) any {
	okd, dv := xaireDeref(v, dgen)
	if (okd == nil) {
		return alValues(nil, dv)
	} else if f64p(dv) {
		return alValues(true, dv)
	} else if numberp(dv) {
		return alValues(true, f64(dv))
	} else if (alTruthy(xaireTagHeadP(dv, alSym("xaire-href"))) && (nth(2, dv) == 5)) {
		hk := xaireHrefHdrKind(nth(1, dv), mem)
		if (numberp(hk) && (hk == 216)) {
			return alValues(true, xaireUnwrapF64(xaireMemLoad(mem, (nth(1, dv) + 8), "f64")))
		} else {
			return alValues(nil, []any{alSym("trap"), "type", "expected f64 or number"})
		}
	} else if (alTruthy(xaireTagHeadP(dv, alSym("xaire-href"))) && (nth(2, dv) == 6)) {
		iv := xaireHrefBigintVal(nth(1, dv), mem)
		if numberp(iv) {
			sign := xaireUnwrapInt(xaireMemLoad(mem, (nth(1, dv) + 8), "i64"))
			return alValues(true, func() any { if ((iv == 0) && numberp(sign) && (sign < 0)) { return xaireF64NegZero() }; return f64(iv) }())
		} else {
			return alValues(nil, []any{alSym("trap"), "type", "expected f64 or number"})
		}
	} else {
		return alValues(nil, []any{alSym("trap"), "type", "expected f64 or number"})
	}
}

// Dereferences an index argument and requires a 61-bit fixnum (or raw i64), rejecting BigInts and non-integers.
func xaireReqFixnum(v any, dgen XaaeGenSet, opname string) any {
	ok, dv := xaireDeref(v, dgen)
	if (ok == nil) {
		return alValues(nil, dv)
	} else if alTruthy(xaireTagHeadP(dv, alSym("xaire-i64"))) {
		return alValues(true, nth(1, dv))
	} else if alTruthy(xaireFixnumP(dv)) {
		return alValues(true, dv)
	} else {
		return alValues(nil, []any{alSym("trap"), "type", alCat(opname, ": index must be fixnum")})
	}
}

// Evaluate string-find with the same index boundaries as the native runtime.
func xaireRtStringFind(vals XaaeAnyList, dgen XaaeGenSet) (any, any) {
	if (!(xaireListLen(vals) == 3)) {
		return nil, []any{alSym("trap"), "arity", "rt_b_string_find expects 3 args"}
	} else {
		okh, hay := xaireDeref(nth(0, vals), dgen)
		if (okh == nil) {
			return nil, hay
		} else {
			okn, needle := xaireDeref(nth(1, vals), dgen)
			if (okn == nil) {
				return nil, needle
			} else if (!(stringp(hay) && stringp(needle))) {
				return nil, []any{alSym("trap"), "type", "rt_b_string_find expects strings"}
			} else {
				oki, start := xaireReqFixnum(nth(2, vals), dgen, "rt_b_string_find")
				if (oki == nil) {
					return nil, start
				} else if (start > alLen(hay)) {
					return true, []any{-1}
				} else {
					from := func() any { if (start < 0) { return 0 }; return start }()
					return true, []any{stringFind(hay, needle, from)}
				}
			}
		}
	}
}

// Wraps a negative string index by adding length and clamps the result into [0, slen] for `rt_b_substring`.
func xaireClampStrIdx(idx int64, slen int64) int64 {
	i1 := func() any { if (idx < 0) { return (idx + slen) }; return idx }()
	if (i1 < 0) {
		return 0
	} else if (i1 > slen) {
		return slen
	} else {
		return i1
	}
}

// Tail-recursively indexes a list (host pairs or tag-1 hrefs) for `rt_b_nth`, returning nil past the end.
func xaireRtNthLoop(i int64, xs any, dgen XaaeGenSet, mem XaaeMemMap) any {
	ok, dv := xaireDerefMem(xs, dgen, mem)
	if (ok == nil) {
		return alValues(nil, dv)
	} else if (pairp(dv) && (!alTruthy(xaireRawP(dv))) && (!alTruthy(xaireSpecialValP(dv)))) {
		if (i == 0) {
			return alValues(true, []any{alHead(dv)})
		} else {
			return xaireRtNthLoop((i - 1), alTail(dv), dgen, mem)
		}
	} else {
		return alValues(true, []any{nil})
	}
}

// Tail-recursively reverses a list (host pairs or tag-1 hrefs) stopping at any non-pair, matching `rt_b_reverse`.
func xaireRtReverseLoop(xs any, acc XaaeAnyList, dgen XaaeGenSet, mem XaaeMemMap) any {
	ok, dv := xaireDerefMem(xs, dgen, mem)
	if (ok == nil) {
		return alValues(nil, dv)
	} else if (pairp(dv) && (!alTruthy(xaireRawP(dv))) && (!alTruthy(xaireSpecialValP(dv)))) {
		return xaireRtReverseLoop(alTail(dv), alCons(alHead(dv), acc), dgen, mem)
	} else {
		return alValues(true, acc)
	}
}

// Converts an f64 to a signed 64-bit integer with exact IEEE-754 range checks matching `rt_b_f64_to_int`.
func xaireRtF64ToInt(fv float64, astk XaaeArenaStack) any {
	bits := xaireF64ToBits(fv)
	absBits := alMod(bits, xaireI64Half())
	if (absBits >= 4890909195324358656) {
		if (bits == alBigInt("14114281232179134464")) {
			return alValues(true, []any{xaireWrapArena(xaireI64Min(), astk)})
		} else {
			return alValues(nil, []any{
				alSym("trap"),
				"overflow",
				"f64->int: value is NaN, infinite, or outside the 64-bit integer range",
			})
		}
	} else {
		iv := f64ToInt(fv)
		return alValues(true, []any{func() any { if alTruthy(xaireFixnumP(iv)) { return iv }; return xaireWrapArena(iv, astk) }()})
	}
}

// Resolve packed-vector, slice and builder entries to the trusted host builtins and their arities.
func xairePackedRtSpec(rname string) any {
	__xar_case_k := rname
	switch __xar_case_k {
	case "rt_b_i64_vec_from_list":
		return alCons(1, i64VecFromList)
	case "rt_b_i64_vec_make":
		return alCons(2, i64VecMake)
	case "rt_b_i64_vecp":
		return alCons(1, i64Vecp)
	case "rt_b_i64_vec_len":
		return alCons(1, i64VecLen)
	case "rt_b_i64_vec_ref":
		return alCons(2, i64VecRef)
	case "rt_b_i64_vec_set", "rt_fbip_i64_vec_set":
		return alCons(3, i64VecSet)
	case "rt_b_i64_vec_sum":
		return alCons(1, i64VecSum)
	case "rt_b_f64_vec_from_list":
		return alCons(1, f64VecFromList)
	case "rt_b_f64_vecp":
		return alCons(1, f64Vecp)
	case "rt_b_f64_vec_len":
		return alCons(1, f64VecLen)
	case "rt_b_f64_vec_ref":
		return alCons(2, f64VecRef)
	case "rt_b_f64_vec_set", "rt_fbip_f64_vec_set":
		return alCons(3, f64VecSet)
	case "rt_b_f64_vec_sum":
		return alCons(1, f64VecSum)
	case "rt_b_f64_vec_dot":
		return alCons(2, f64VecDot)
	case "rt_b_f64_vec_add":
		return alCons(2, f64VecAdd)
	case "rt_b_f64_vec_mul":
		return alCons(2, f64VecMul)
	case "rt_b_f64_vec_scale":
		return alCons(2, f64VecScale)
	case "rt_b_f64_vec_axpy", "rt_fbip_f64_vec_axpy":
		return alCons(3, f64VecAxpy)
	case "rt_b_f32_vec_from_list":
		return alCons(1, f32VecFromList)
	case "rt_b_f32_vec_make":
		return alCons(2, f32VecMake)
	case "rt_b_f32_vecp":
		return alCons(1, f32Vecp)
	case "rt_b_f32_vec_len":
		return alCons(1, f32VecLen)
	case "rt_b_f32_vec_ref":
		return alCons(2, f32VecRef)
	case "rt_b_f32_vec_set", "rt_fbip_f32_vec_set":
		return alCons(3, f32VecSet)
	case "rt_b_f32_vec_sum":
		return alCons(1, f32VecSum)
	case "rt_b_f32_vec_dot":
		return alCons(2, f32VecDot)
	case "rt_b_f32_vec_add":
		return alCons(2, f32VecAdd)
	case "rt_b_f32_vec_scale":
		return alCons(2, f32VecScale)
	case "rt_b_i32_vec_from_list":
		return alCons(1, i32VecFromList)
	case "rt_b_i32_vec_make":
		return alCons(2, i32VecMake)
	case "rt_b_i32_vecp":
		return alCons(1, i32Vecp)
	case "rt_b_i32_vec_len":
		return alCons(1, i32VecLen)
	case "rt_b_i32_vec_ref":
		return alCons(2, i32VecRef)
	case "rt_b_i32_vec_set", "rt_fbip_i32_vec_set":
		return alCons(3, i32VecSet)
	case "rt_b_i32_vec_sum":
		return alCons(1, i32VecSum)
	case "rt_b_i32_vec_dot":
		return alCons(2, i32VecDot)
	case "rt_b_i32_vec_add":
		return alCons(2, i32VecAdd)
	case "rt_b_u8_vec_from_list":
		return alCons(1, u8VecFromList)
	case "rt_b_u8_vec_make":
		return alCons(2, u8VecMake)
	case "rt_b_u8_vecp":
		return alCons(1, u8Vecp)
	case "rt_b_u8_vec_len":
		return alCons(1, u8VecLen)
	case "rt_b_u8_vec_ref":
		return alCons(2, u8VecRef)
	case "rt_b_u8_vec_set", "rt_fbip_u8_vec_set":
		return alCons(3, u8VecSet)
	case "rt_b_u8_vec_sum":
		return alCons(1, u8VecSum)
	case "rt_b_u8_vec_find":
		return alCons(3, u8VecFind)
	case "rt_b_slice":
		return alCons(3, slice)
	case "rt_b_slicep":
		return alCons(1, slicep)
	case "rt_b_slice_len":
		return alCons(1, sliceLen)
	case "rt_b_slice_ref":
		return alCons(2, sliceRef)
	case "rt_b_slice_to_string":
		return alCons(1, sliceToString)
	case "rt_b_slice_to_symbol":
		return alCons(1, sliceToSymbol)
	case "rt_b_slice_eq":
		return alCons(2, sliceEq)
	case "rt_b_strbuf_new":
		return alCons(1, strbufNew)
	case "rt_b_strbuf_len":
		return alCons(1, strbufLen)
	case "rt_b_strbuf_to_str":
		return alCons(1, strbufToStr)
	case "rt_b_strbuf_push_byte", "rt_fbip_strbuf_push_byte":
		return alCons(2, strbufPushByteBang)
	case "rt_b_strbuf_push_str", "rt_fbip_strbuf_push_str":
		return alCons(2, strbufPushStrBang)
	case "rt_b_strbuf_push_slice", "rt_fbip_strbuf_push_slice":
		return alCons(4, strbufPushSliceBang)
	case "rt_b_strbuf_push_i64", "rt_fbip_strbuf_push_i64":
		return alCons(2, strbufPushI64Bang)
	case "rt_b_strbuf_clear", "rt_fbip_strbuf_clear":
		return alCons(1, strbufClearBang)
	default:
		return nil
	}
}

// Check arena liveness before reifying a tag-1 heap cell or boxed lane from AIR-L memory.
func xairePackedDeref(x any, dgen XaaeGenSet, agen XaaeIntMap, mem XaaeMemMap) (any, any) {
	ok, dv := xaireDerefLiveHref(x, dgen, agen)
	if (ok == nil) {
		return nil, dv
	} else {
		return xaireDerefMem(dv, dgen, mem)
	}
}

// Dismantle the VM list spine first (including AIR-L heap pairs); never send VM wrappers to the host builtin.
func xairePackedList(xs any, dgen XaaeGenSet, agen XaaeIntMap, mem XaaeMemMap, acc XaaeAnyList) any {
	ok, dv := xairePackedDeref(xs, dgen, agen, mem)
	if (ok == nil) {
		return alValues(nil, dv)
	} else if (dv == nil) {
		return alValues(true, reverse(acc))
	} else if (pairp(dv) && (!alTruthy(xaireRawP(dv))) && (!alTruthy(xaireSpecialValP(dv)))) {
		return xairePackedList(alTail(dv), dgen, agen, mem, alCons(alHead(dv), acc))
	} else {
		return alValues(nil, []any{alSym("trap"), "pair", "Expected pair"})
	}
}

// Dereference argument values, reifying boxed f64 and preserving any VM arena-lifetime trap.
func xairePackedArgs(xs XaaeAnyList, dgen XaaeGenSet, agen XaaeIntMap, mem XaaeMemMap, acc XaaeAnyList) (any, any) {
	if (xs == nil) {
		return true, reverse(acc)
	} else {
		ok, dv := xairePackedDeref(alHead(xs), dgen, agen, mem)
		if (ok == nil) {
			return nil, dv
		} else {
			return xairePackedArgs(alTail(xs), dgen, agen, mem, alCons(dv, acc))
		}
	}
}

// Recover the native error type name for a virtual value passed to the host as a wrapper.
// local
func xaireVirtualTypeName(v any, mem XaaeMemMap) *string {
	if alTruthy(xaireTagHeadP(v, alSym("xaire-clo"))) {
		return "function"
	} else if alTruthy(xaireTagHeadP(v, alSym("xaire-struct"))) {
		if alEqual(nth(1, v), "vec") {
			return "vec"
		} else {
			return "struct"
		}
	} else if (alTruthy(xaireTagHeadP(v, alSym("xaire-fut"))) ||
		alTruthy(xaireTagHeadP(v, alSym("xaire-hamt-fallback")))) {
		return "object"
	} else if alTruthy(xaireTagHeadP(v, alSym("xaire-href"))) {
		__xar_case_k := nth(2, v)
		switch __xar_case_k {
		case 1:
			return "pair"
		case 2:
			return "string"
		case 3:
			return "symbol"
		case 4:
			return "function"
		case 6:
			return "integer"
		case 5:
			__xar_case_k_2 := xaireHrefHdrKind(nth(1, v), mem)
			switch __xar_case_k_2 {
			case 56:
				return "f64-vec"
			case 72:
				return "pid"
			case 88:
				return "f32-vec"
			case 104:
				return "vec"
			case 120, 152:
				return "struct"
			case 136:
				return "i64-vec"
			case 168:
				return "map"
			case 184:
				return "i32-vec"
			case 200:
				return "slice"
			case 216:
				return "f64"
			case 248:
				return "u8-vec"
			default:
				return "object"
			}
		default:
			return "object"
		}
	} else if alTruthy(else_) {
		return nil
	} else {
		panic("non-exhaustive")
	}
}

// Run a checked host builtin and translate its native error into a catchable interpreter trap.
// !caps: !try
func xairePackedApply(rname string, f any, args XaaeAnyList, astk XaaeArenaStack, mem XaaeMemMap) (any, any) {
	r := xaTry(
		func() any {
			return alApply(f, args)
		},
	)
	if alEq(alVecRef(r, 0), alSym("ok")) {
		v := alVecRef(r, 1)
		return true, []any{func() any { if ((v == nil) || symbolp(v) || alTruthy(xaireFixnumP(v))) { return v }; return xaireWrapArena(v, astk) }()}
	} else {
		raw := alVecRef(r, 1)
		n := func() any { if stringp(raw) { return alLen(raw) }; return 0 }()
		msg := func() any { if ((n > 0) && (alAt(raw, alWrap((n - 1))) == 10)) { return alSub(raw, 0, alWrap((n - 1))) }; return raw }()
		kind := func() any {
			if (alEqual(msg, "Index out of bounds") ||
				(stringp(msg) && (alLen(msg) >= 24) && alEqual(alSub(msg, 0, 24), "Vector size out of range"))) {
				return "bounds"
			} else if alEqual(msg, "Expected pair") {
				return "pair"
			} else {
				return "type"
			}
		}()
		strbufOp := alOr(
			stringEqAt(rname, 0, "rt_b_strbuf_"),
			func() any {
				return stringEqAt(rname, 0, "rt_fbip_strbuf_")
			},
		)
		prefix := "strbuf: expected builder, got "
		virtualType := func() any { if (alTruthy(strbufOp) && stringp(msg) && alTruthy(stringEqAt(msg, 0, prefix))) { return xaireVirtualTypeName(alHead(args), mem) }; return nil }()
		return nil, []any{
			alSym("trap"),
			kind,
			func() any {
				if alTruthy(virtualType) {
					return alCat(prefix, virtualType, "\n")
				} else if alTruthy(strbufOp) {
					return raw
				} else if alTruthy(else_) {
					return msg
				} else {
					return nil
				}
			}(),
		}
	}
}

// Dispatch constructor and accessor calls through the same fallback for AIR-H, AIR-L and builtin closures.
// !caps: !try
func xaireCallPackedRt(rname string, spec any, vals XaaeAnyList, st XaaeState) any {
	argc := alHead(spec)
	f := alTail(spec)
	dgen := xaireStDgen(st)
	agen := xaireStAgen(st)
	mem := xaireStMem(st)
	astk := xaireStAstk(st)
	if (!(xaireListLen(vals) == argc)) {
		return alValues(nil, []any{alSym("trap"), "arity", alCat(rname, " expects ", alStr(argc), " args")})
	} else if ((alLen(rname) >= 10) &&
		alEqual(alSub(rname, alWrap((alLen(rname) - 10)), alLen(rname)), "_from_list")) {
		ok, xs := xairePackedList(alHead(vals), dgen, agen, mem, nil)
		if (ok == nil) {
			return alValues(nil, xs)
		} else {
			ok2, elems := xairePackedArgs(xs, dgen, agen, mem, nil)
			if (ok2 == nil) {
				return alValues(nil, elems)
			} else {
				return xairePackedApply(rname, f, []any{elems}, astk, mem)
			}
		}
	} else {
		ok, args := xairePackedArgs(vals, dgen, agen, mem, nil)
		if (ok == nil) {
			return alValues(nil, args)
		} else {
			return xairePackedApply(rname, f, args, astk, mem)
		}
	}
}

// Recognize the same byte primitives from a direct runtime call or a first-class builtin closure.
func xaireByteOp(key string) any {
	__xar_case_k := key
	switch __xar_case_k {
	case "bytes-byte", "rt_b_bytes_byte":
		return []any{"rt_b_bytes_byte", 1, alSym("byte")}
	case "bytes-u32", "rt_b_bytes_u32":
		return []any{"rt_b_bytes_u32", 1, alSym("u32")}
	case "bytes-u64", "rt_b_bytes_u64":
		return []any{"rt_b_bytes_u64", 1, alSym("u64")}
	case "bytes-concat", "rt_b_bytes_concat":
		return []any{"rt_b_bytes_concat", 1, alSym("concat")}
	case "bytes-u32-at", "rt_b_bytes_u32_at":
		return []any{"rt_b_bytes_u32_at", 2, alSym("u32-at"), 4}
	case "bytes-u64-at", "rt_b_bytes_u64_at":
		return []any{"rt_b_bytes_u64_at", 2, alSym("u64-at"), 8}
	case "bytes-i64-at", "rt_b_bytes_i64_at":
		return []any{"rt_b_bytes_i64_at", 2, alSym("i64-at"), 8}
	case "bytes-patch-u32", "rt_b_bytes_patch_u32":
		return []any{"rt_b_bytes_patch_u32", 3, alSym("patch"), 4}
	case "bytes-skip-ws", "rt_b_bytes_skip_ws":
		return []any{"rt_b_bytes_skip_ws", 2, alSym("ws")}
	case "bytes-scan-atom", "rt_b_bytes_scan_atom":
		return []any{"rt_b_bytes_scan_atom", 2, alSym("atom")}
	case "bytes-find-byte", "rt_b_bytes_find_byte":
		return []any{"rt_b_bytes_find_byte", 3, alSym("find")}
	case "bytes-find-byte-in", "rt_b_bytes_find_byte_in":
		return []any{"rt_b_bytes_find_byte_in", 4, alSym("find-in")}
	case "bytes-find-json-special", "rt_b_bytes_find_json_special":
		return []any{"rt_b_bytes_find_json_special", 3, alSym("special")}
	case "bytes-skip-json-ws", "rt_b_bytes_skip_json_ws":
		return []any{"rt_b_bytes_skip_json_ws", 3, alSym("json-ws")}
	case "bytes-write-file", "rt_b_bytes_write_file":
		return []any{"rt_b_bytes_write_file", 3, alSym("write")}
	default:
		return nil
	}
}

// Resolve the interpreted cons spine and each arena-wrapped string before concatenating.
func xaireByteConcat(xs any, dgen XaaeGenSet, mem XaaeMemMap, acc XaaeStrList) any {
	ok, rest := xaireDerefMem(xs, dgen, mem)
	if (ok == nil) {
		return alValues(nil, rest)
	} else if (rest == nil) {
		return alValues(true, bytesConcat(reverse(acc)))
	} else if ((!pairp(rest)) || alTruthy(xaireRawP(rest)) || alTruthy(xaireSpecialValP(rest))) {
		return alValues(nil, []any{alSym("trap"), "type", "Expected pair"})
	} else {
		okItem, item := xaireDerefMem(alHead(rest), dgen, mem)
		if (okItem == nil) {
			return alValues(nil, item)
		} else if (!stringp(item)) {
			return alValues(nil, []any{alSym("trap"), "type", "Expected string"})
		} else {
			return xaireByteConcat(alTail(rest), dgen, mem, alCons(item, acc))
		}
	}
}

// Distinguish reader/patch range checks from scanner offsets (which clamp in the native primitive).
func xaireByteIndexed(op AlSym, width any, text string, args XaaeAnyList, dgen XaaeGenSet, astk XaaeArenaStack, mem XaaeMemMap) any {
	ok, i := xaireDerefMem(alHead(args), dgen, mem)
	if (ok == nil) {
		return alValues(nil, i)
	} else if ((!alTruthy(xaireFixnumP(i))) || (alTruthy(width) && ((i < 0) || ((i + width) > alLen(text))))) {
		return alValues(nil, []any{alSym("trap"), "bounds", "Index out of bounds"})
	} else if alEq(op, alSym("ws")) {
		return alValues(true, []any{bytesSkipWs(text, i)})
	} else if alEq(op, alSym("atom")) {
		return alValues(true, []any{bytesScanAtom(text, i)})
	} else if alEq(op, alSym("patch")) {
		okValue, n := xaireDerefMem(alHead(alTail(args)), dgen, mem)
		if (okValue == nil) {
			return alValues(nil, n)
		} else if (!numberp(n)) {
			return alValues(nil, []any{alSym("trap"), "type", "Expected integer"})
		} else {
			return alValues(true, []any{xaireWrapArena(bytesPatchU32(text, i, alMod(n, 4294967296)), astk)})
		}
	} else if (alEq(op, alSym("find-in")) || alEq(op, alSym("special")) || alEq(op, alSym("json-ws"))) {
		okEnd, end := xaireDerefMem(alHead(alTail(args)), dgen, mem)
		if (okEnd == nil) {
			return alValues(nil, end)
		} else if (!alTruthy(xaireFixnumP(end))) {
			return alValues(nil, []any{alSym("trap"), "bounds", "Index out of bounds"})
		} else if alEq(op, alSym("special")) {
			return alValues(true, []any{bytesFindJsonSpecial(text, i, end)})
		} else if alEq(op, alSym("json-ws")) {
			return alValues(true, []any{bytesSkipJsonWs(text, i, end)})
		} else {
			okByte, n := xaireDerefMem(nth(2, args), dgen, mem)
			if (okByte == nil) {
				return alValues(nil, n)
			} else if (!alTruthy(xaireFixnumP(n))) {
				return alValues(nil, []any{alSym("trap"), "bounds", "Index out of bounds"})
			} else {
				return alValues(true, []any{bytesFindByteIn(text, i, end, n)})
			}
		}
	} else if alEq(op, alSym("find")) {
		okByte, n := xaireDerefMem(alHead(alTail(args)), dgen, mem)
		if (okByte == nil) {
			return alValues(nil, n)
		} else if (!alTruthy(xaireFixnumP(n))) {
			return alValues(nil, []any{alSym("trap"), "bounds", "Index out of bounds"})
		} else {
			return alValues(true, []any{bytesFindByte(text, i, n)})
		}
	} else {
		n := func() any {
			__xar_case_k := op
			switch __xar_case_k {
			case alSym("u32-at"):
				return bytesU32At(text, i)
			case alSym("u64-at"):
				return bytesU64At(text, i)
			default:
				return bytesI64At(text, i)
			}
		}()
		return alValues(true, []any{func() any { if alTruthy(xaireFixnumP(n)) { return n }; return xaireWrapArena(n, astk) }()})
	}
}

// Interpret pure binary primitives without bypassing the interpreter's ban on host filesystem writes.
func xaireCallByteOp(spec XaaeAnyList, args XaaeAnyList, st XaaeState) any {
	rname := alHead(spec)
	arity := nth(1, spec)
	op := nth(2, spec)
	dgen := xaireStDgen(st)
	mem := xaireStMem(st)
	astk := xaireStAstk(st)
	if (!(xaireListLen(args) == arity)) {
		return alValues(nil, []any{alSym("trap"), "arity", alCat(rname, " expects ", alStr(arity), " args")})
	} else if alEq(op, alSym("write")) {
		return alValues(nil, []any{alSym("trap"), "cap", "bytes-write-file not permitted in interpreter"})
	} else if alEq(op, alSym("concat")) {
		ok, text := xaireByteConcat(alHead(args), dgen, mem, nil)
		if (ok == nil) {
			return alValues(nil, text)
		} else {
			return alValues(true, []any{xaireWrapArena(text, astk)})
		}
	} else if alEq(op, alSym("find-in")) {
		okByte, n := xaireDerefMem(nth(3, args), dgen, mem)
		if (okByte == nil) {
			return alValues(nil, n)
		} else if (!alTruthy(xaireFixnumP(n))) {
			return alValues(nil, []any{alSym("trap"), "bounds", "Index out of bounds"})
		} else {
			ok, v := xaireDerefMem(alHead(args), dgen, mem)
			if (ok == nil) {
				return alValues(nil, v)
			} else if (!stringp(v)) {
				return alValues(nil, []any{alSym("trap"), "type", "Expected string"})
			} else {
				return xaireByteIndexed(op, nth(3, spec), v, alTail(args), dgen, astk, mem)
			}
		}
	} else {
		ok, v := xaireDerefMem(alHead(args), dgen, mem)
		if (ok == nil) {
			return alValues(nil, v)
		} else if (arity == 1) {
			if (!numberp(v)) {
				return alValues(nil, []any{alSym("trap"), "type", "Expected integer"})
			} else {
				text := func() any {
					__xar_case_k := op
					switch __xar_case_k {
					case alSym("byte"):
						return bytesByte(alMod(v, 256))
					case alSym("u32"):
						return bytesU32(alMod(v, 4294967296))
					default:
						return bytesU64(alMod(v, alBigInt("18446744073709551616")))
					}
				}()
				return alValues(true, []any{func() any { if alEq(op, alSym("byte")) { return text }; return xaireWrapArena(text, astk) }()})
			}
		} else if (!stringp(v)) {
			return alValues(nil, []any{alSym("trap"), "type", "Expected string"})
		} else {
			return xaireByteIndexed(op, nth(3, spec), v, alTail(args), dgen, astk, mem)
		}
	}
}

// Reads a runtime operand without following references past the lifetime of their arena.
func xaireDerefLiveHref(v any, dgen XaaeGenSet, agen XaaeIntMap) (any, any) {
	ok, dv := xaireDeref(v, dgen)
	if (alTruthy(ok) && alTruthy(xaireTagHeadP(dv, alSym("xaire-href")))) {
		okl, res := xaireCheckAddrLive(nth(1, dv), dgen, agen)
		if alTruthy(okl) {
			return true, dv
		} else {
			return nil, res
		}
	} else {
		return ok, dv
	}
}

// Recognizes a user pair after shallow dereferencing (including AIR-L heap cons cells).
func xaireRtPairP(v any) bool {
	return (pairp(v) && (!alTruthy(xaireRawP(v))) && (!alTruthy(xaireSpecialValP(v))))
}

// Checks for a byte match using boxed source arguments and the public runtime errors.
func xaireRtStringEqAt(vals XaaeAnyList, dgen XaaeGenSet, mem XaaeMemMap) (any, any) {
	if (!(xaireListLen(vals) == 3)) {
		return nil, []any{alSym("trap"), "arity", "rt_b_string_eq_at expects 3 args"}
	} else {
		ok1, s := xaireDerefMem(nth(0, vals), dgen, mem)
		if (ok1 == nil) {
			return nil, s
		} else {
			ok2, i := xaireDerefMem(nth(1, vals), dgen, mem)
			if (ok2 == nil) {
				return nil, i
			} else {
				ok3, pat := xaireDerefMem(nth(2, vals), dgen, mem)
				if (ok3 == nil) {
					return nil, pat
				} else if ((!stringp(s)) || (!stringp(pat))) {
					return nil, []any{alSym("trap"), "type", "Expected string\n"}
				} else if (!numberp(i)) {
					return nil, []any{alSym("trap"), "type", "Expected integer\n"}
				} else {
					return true, []any{
						alAnd(
							xaireFixnumP(i),
							func() any {
								return alAnd((i >= 0), func() any { return stringEqAt(s, i, pat) })
							},
						),
					}
				}
			}
		}
	}
}

// Validates each cons cell and string independently, retaining the original first element for singleton joins.
func xaireRtJoinLoop(xs any, sep string, dgen XaaeGenSet, mem XaaeMemMap, astk XaaeArenaStack, first any, rev XaaeStrList) any {
	ok, v := xaireDerefMem(xs, dgen, mem)
	if (ok == nil) {
		return alValues(nil, v)
	} else if (v == nil) {
		return alValues(true, []any{
			func() any {
				if (rev == nil) {
					return ""
				} else if (alTail(rev) == nil) {
					return first
				} else {
					return xaireWrapArena(stringJoin(reverse(rev), sep), astk)
				}
			}(),
		})
	} else if (!alTruthy(xaireRtPairP(v))) {
		return alValues(nil, []any{alSym("trap"), "type", "Expected pair\n"})
	} else {
		oks, s := xaireDeref(alHead(v), dgen)
		if (oks == nil) {
			return alValues(nil, s)
		} else if (!stringp(s)) {
			return alValues(nil, []any{alSym("trap"), "type", "Expected string\n"})
		} else {
			return xaireRtJoinLoop(
				alTail(v),
				sep,
				dgen,
				mem,
				astk,
				func() any { if (rev == nil) { return alHead(v) }; return first }(),
				alCons(s, rev),
			)
		}
	}
}

// Validates separator and list elements for `rt_b_string_join` (both direct calls and closures).
func xaireRtStringJoin(vals XaaeAnyList, dgen XaaeGenSet, mem XaaeMemMap, astk XaaeArenaStack) (any, any) {
	if (!(xaireListLen(vals) == 2)) {
		return nil, []any{alSym("trap"), "arity", "rt_b_string_join expects 2 args"}
	} else {
		ok, sep := xaireDeref(nth(1, vals), dgen)
		if (ok == nil) {
			return nil, sep
		} else if (!stringp(sep)) {
			return nil, []any{alSym("trap"), "type", "Expected string\n"}
		} else {
			return xaireRtJoinLoop(alHead(vals), sep, dgen, mem, astk, nil, nil)
		}
	}
}

// Dispatches boxed sequence operations (`len`, `at`, `elt`), delegating packed vectors and slices to `xaire-call-packed-rt`.
// !caps: !try
func xaireRtSequence(rname string, vals XaaeAnyList, dgen XaaeGenSet, mem XaaeMemMap, st XaaeState) (any, any) {
	lenP := alEqual(rname, "rt_b_len")
	eltP := alEqual(rname, "rt_b_elt")
	n := func() any { if alTruthy(lenP) { return 1 }; return 2 }()
	if (!(xaireListLen(vals) == n)) {
		return nil, []any{alSym("trap"), "arity", alCat(rname, " expects ", alStr(n), " args")}
	} else {
		ok, v := xaireDerefLiveHref(alHead(vals), dgen, xaireStAgen(st))
		if (ok == nil) {
			return nil, v
		} else {
			href := xaireTagHeadP(v, alSym("xaire-href"))
			addr := func() any { if alTruthy(href) { return nth(1, v) }; return 0 }()
			hk := func() any { if (alTruthy(href) && (nth(2, v) == 5) && (!(mem == nil))) { return xaireHrefHdrKind(addr, mem) }; return nil }()
			hkm := func() any { if numberp(hk) { return hk }; return -1 }()
			vecLike := alOr(
				vecp(v),
				func() any {
					return alOr(
						xaireTagHeadP(v, alSym("xaire-struct")),
						func() any {
							return ((hkm == 104) || (hkm == 120) || (hkm == 152))
						},
					)
				},
			)
			listLike := alOr(
				(v == nil),
				func() any {
					return alOr(xaireRtPairP(v), func() any { return alAnd(href, func() any { return (nth(2, v) == 1) }) })
				},
			)
			if alTruthy(lenP) {
				if stringp(v) {
					return true, []any{alLen(v)}
				} else if alTruthy(slicep(v)) {
					return true, []any{alLen(v)}
				} else if mapp(v) {
					return true, []any{xaireMapCount(v)}
				} else if (hkm == 168) {
					return xaireCallRt("rt_b_map_len", vals, st)
				} else if ((hkm == 56) || (hkm == 88) || (hkm == 136) || (hkm == 184) || (hkm == 248)) {
					return true, []any{xaireUnwrapInt(xaireMemLoad(mem, (addr + 8), "i64"))}
				} else if (hkm == 200) {
					return true, []any{xaireUnwrapInt(xaireMemLoad(mem, (addr + 24), "i64"))}
				} else if i64Vecp(v) {
					return true, []any{alLen(v)}
				} else if i32Vecp(v) {
					return true, []any{alLen(v)}
				} else if u8Vecp(v) {
					return true, []any{alLen(v)}
				} else if f64Vecp(v) {
					return true, []any{alLen(v)}
				} else if f32Vecp(v) {
					return true, []any{alLen(v)}
				} else if alTruthy(vecLike) {
					return xaireCallRt("rt_b_vec_len", vals, st)
				} else if alTruthy(listLike) {
					return xaireRtListLength(v, dgen, mem, 0)
				} else {
					return nil, []any{
						alSym("trap"),
						"type",
						alCat("len expects str, vec, map, slice, or list, got ", xaireRtTypeName(v, mem), "\n"),
					}
				}
			} else if stringp(v) {
				return xaireCallRt(
					func() any { if alTruthy(eltP) { return "rt_b_string_ref" }; return "rt_b_char_code_at" }(),
					vals,
					st,
				)
			} else if alTruthy(vecLike) {
				return xaireCallRt("rt_b_vec_ref", vals, st)
			} else if ((!alTruthy(eltP)) && alTruthy(slicep(v))) {
				return xaireCallRt("rt_b_slice_ref", vals, st)
			} else if ((!alTruthy(eltP)) && i64Vecp(v)) {
				return xaireCallRt("rt_b_i64_vec_ref", vals, st)
			} else if ((!alTruthy(eltP)) && f64Vecp(v)) {
				return xaireCallRt("rt_b_f64_vec_ref", vals, st)
			} else if ((!alTruthy(eltP)) && f32Vecp(v)) {
				return xaireCallRt("rt_b_f32_vec_ref", vals, st)
			} else if ((!alTruthy(eltP)) && i32Vecp(v)) {
				return xaireCallRt("rt_b_i32_vec_ref", vals, st)
			} else if ((!alTruthy(eltP)) && u8Vecp(v)) {
				return xaireCallRt("rt_b_u8_vec_ref", vals, st)
			} else if (alTruthy(listLike) || alTruthy(eltP)) {
				return xaireCallRt("rt_b_nth", []any{nth(1, vals), v}, st)
			} else {
				return nil, []any{
					alSym("trap"),
					"type",
					alCat("at expects str, list, vec, typed vec, or slice, got ", xaireRtTypeName(v, mem), "\n"),
				}
			}
		}
	}
}

// Names boxed values (including AIR-L heap f64, BigInt, and map hrefs) in polymorphic collection diagnostics.
func xaireRtTypeName(v any, mem XaaeMemMap) string {
	if numberp(v) {
		return "integer"
	} else if f64p(v) {
		return "f64"
	} else if symbolp(v) {
		return "symbol"
	} else if mapp(v) {
		return "map"
	} else if alTruthy(strbufp(v)) {
		return "strbuf"
	} else if alTruthy(xaireTagHeadP(v, alSym("xaire-clo"))) {
		return "function"
	} else if alTruthy(xaireTagHeadP(v, alSym("xaire-href"))) {
		tg := nth(2, v)
		if (tg == 6) {
			return "integer"
		} else if (tg == 4) {
			return "function"
		} else if ((tg == 5) && (!(mem == nil))) {
			hk := xaireHrefHdrKind(nth(1, v), mem)
			if alEqual(hk, 216) {
				return "f64"
			} else if alEqual(hk, 168) {
				return "map"
			} else if alEqual(hk, 208) {
				return "strbuf"
			} else {
				return "object"
			}
		} else {
			return "object"
		}
	} else {
		return "object"
	}
}

// Reads either field without losing access to virtual heap-backed pairs.
func xaireRtPairField(v any, carP bool, dgen XaaeGenSet, mem XaaeMemMap) any {
	ok, p := xaireDerefMem(v, dgen, mem)
	if (ok == nil) {
		return alValues(nil, p)
	} else if (p == nil) {
		return alValues(true, nil)
	} else if (!alTruthy(xaireRtPairP(p))) {
		return alValues(nil, []any{alSym("trap"), "type", "Expected pair\n"})
	} else {
		return alValues(true, func() any { if alTruthy(carP) { return alHead(p) }; return alTail(p) }())
	}
}

// Implements pair accessors for both runtime calls and first-class closures.
func xaireRtAccessor(rname string, vals XaaeAnyList, dgen XaaeGenSet, mem XaaeMemMap) (any, any) {
	if (!(xaireListLen(vals) == 1)) {
		return nil, []any{alSym("trap"), "arity", alCat(rname, " expects 1 arg")}
	} else {
		ok, v := xaireRtPairField(
	alHead(vals),
	(alEqual(rname, "rt_b_car") || alEqual(rname, "rt_b_caar") || alEqual(rname, "rt_b_cdar")),
	dgen,
	mem,
)
		if (ok == nil) {
			return nil, v
		} else if (alEqual(rname, "rt_b_car") || alEqual(rname, "rt_b_cdr")) {
			return true, []any{v}
		} else {
			ok2, w := xaireRtPairField(v, (alEqual(rname, "rt_b_caar") || alEqual(rname, "rt_b_cadr")), dgen, mem)
			if alTruthy(ok2) {
				return true, []any{w}
			} else {
				return nil, w
			}
		}
	}
}

// Finds a member tail or association entry without copying it, preserving object identity.
func xaireRtListSearch(needle any, xs any, assocP bool, dgen XaaeGenSet, mem XaaeMemMap) any {
	ok, v := xaireDerefMem(xs, dgen, mem)
	if (ok == nil) {
		return alValues(nil, v)
	} else if (!alTruthy(xaireRtPairP(v))) {
		return alValues(true, []any{nil})
	} else {
		oke, entry := func() any { if alTruthy(assocP) { return xaireDerefMem(alHead(v), dgen, mem) }; return alValues(true, nil) }()
		if (oke == nil) {
			return alValues(nil, entry)
		} else if (alTruthy(assocP) && (!alTruthy(xaireRtPairP(entry)))) {
			return xaireRtListSearch(needle, alTail(v), assocP, dgen, mem)
		} else {
			okm, hit := xaireDeepEqualWl(
	[]any{alCons(needle, func() any { if alTruthy(assocP) { return alHead(entry) }; return alHead(v) }())},
	dgen,
	mem,
)
			if (okm == nil) {
				return alValues(nil, hit)
			} else if alTruthy(hit) {
				return alValues(true, []any{func() any { if alTruthy(assocP) { return alHead(v) }; return xs }()})
			} else {
				return xaireRtListSearch(needle, alTail(v), assocP, dgen, mem)
			}
		}
	}
}

// Moves a reversed prefix onto an arbitrary (possibly dotted) list tail.
func xaireRtAppendPrefix(rev XaaeAnyList, tail any) any {
	if (rev == nil) {
		return tail
	} else {
		return xaireRtAppendPrefix(alTail(rev), alCons(alHead(rev), tail))
	}
}

// Copies the cons prefixes of each argument except the final tail, which may be any value.
func xaireRtAppendLoop(cur any, rest XaaeAnyList, rev XaaeAnyList, dgen XaaeGenSet, mem XaaeMemMap, astk XaaeArenaStack) (any, any) {
	if (rest == nil) {
		return true, []any{func() any { if (rev == nil) { return cur }; return xaireWrapArena(xaireRtAppendPrefix(rev, cur), astk) }()}
	} else {
		ok, v := xaireDerefMem(cur, dgen, mem)
		if (ok == nil) {
			return nil, v
		} else if alTruthy(xaireRtPairP(v)) {
			return xaireRtAppendLoop(alTail(v), rest, alCons(alHead(v), rev), dgen, mem, astk)
		} else {
			return xaireRtAppendLoop(alHead(rest), alTail(rest), rev, dgen, mem, astk)
		}
	}
}

// Applies the pure collection calls whose result can be represented as a host map or list.
func xaireRtMapOp(rname string, vals XaaeAnyList, dgen XaaeGenSet, agen XaaeIntMap, mem XaaeMemMap, astk XaaeArenaStack) any {
	keysP := alEqual(rname, "rt_b_map_keys")
	pairsP := alEqual(rname, "rt_b_map_from_pairs")
	mergeP := alEqual(rname, "rt_b_map_merge")
	n := func() any { if (alTruthy(keysP) || alTruthy(pairsP)) { return 1 }; return 2 }()
	if (!(xaireListLen(vals) == n)) {
		return alValues(nil, []any{alSym("trap"), "arity", alCat(rname, " expects ", alStr(n), " args")})
	} else if alTruthy(pairsP) {
		return xaireRtMapPairs(alHead(vals), map[any]any{}, dgen, agen, mem, astk)
	} else {
		ok, m := xaireDerefMem(alHead(vals), dgen, mem)
		if (ok == nil) {
			return alValues(nil, m)
		} else if (!mapp(m)) {
			return alValues(nil, []any{alSym("trap"), "type", "Expected map\n"})
		} else if alTruthy(keysP) {
			return alValues(true, []any{xaireWrapArena(xaireMapOrigKeys(m), astk)})
		} else {
			ok2, k := xaireDerefMem(nth(1, vals), dgen, mem)
			if (ok2 == nil) {
				return alValues(nil, k)
			} else if alTruthy(mergeP) {
				if (!mapp(k)) {
					return alValues(nil, []any{alSym("trap"), "type", "Expected map\n"})
				} else {
					return alValues(true, []any{xaireWrapArena(xaireMapMerge(m, k), astk)})
				}
			} else {
				ok3, err := xaireCheckNoDeadWl([]any{nth(1, vals)}, dgen, agen)
				if alTruthy(ok3) {
					return alValues(true, []any{xaireWrapArena(alDel(m, xaireMapKey(k, mem)), astk)})
				} else {
					return alValues(nil, err)
				}
			}
		}
	}
}

// Builds the map in source order so the last occurrence of each key wins.
func xaireRtMapPairs(xs any, m XaaeEnvMap, dgen XaaeGenSet, agen XaaeIntMap, mem XaaeMemMap, astk XaaeArenaStack) any {
	ok, v := xaireDerefMem(xs, dgen, mem)
	if (ok == nil) {
		return alValues(nil, v)
	} else if (!alTruthy(xaireRtPairP(v))) {
		return alValues(true, []any{xaireWrapArena(m, astk)})
	} else {
		oke, entry := xaireDerefMem(alHead(v), dgen, mem)
		if (oke == nil) {
			return alValues(nil, entry)
		} else if (!alTruthy(xaireRtPairP(entry))) {
			return alValues(nil, []any{alSym("trap"), "type", "Expected pair\n"})
		} else {
			okc, err := xaireCheckNoDeadWl([]any{alHead(entry)}, dgen, agen)
			if (okc == nil) {
				return alValues(nil, err)
			} else {
				okk, key := xaireDerefMem(alHead(entry), dgen, mem)
				if alTruthy(okk) {
					return xaireRtMapPairs(alTail(v), xaireMapPutKey(m, key, alTail(entry), mem), dgen, agen, mem, astk)
				} else {
					return alValues(nil, key)
				}
			}
		}
	}
}

// Host closure sentinel substituted for VM closures during format-sexp/format-program so nested functions print as #<fn>.
func xaireFmtFnSentinel(x any) any {
	return x
}

// Unforgeable private closure tag marking pre-formatted opaque AIR-L heap values (e.g. kind-168 maps of any length).
func xaireFmtRawTag(x any) any {
	return alCons(x, nil)
}

// Formats non-structural tag-5 AIR-L heap objects (#<map:N>, packed vecs, pid, future, or #<obj>) in O(1).
func xaireHrefOpaqueSexp(addr any, hk int64, mem XaaeMemMap) string {
	if (hk == 168) {
		mlen := xaireUnwrapInt(xaireMemLoad(mem, (addr + 8), "i64"))
		if (numberp(mlen) && (mlen >= 0)) {
			return alCat("#<map:", alCat(numberToString(mlen), ">"))
		} else {
			return "#<obj>"
		}
	} else if ((hk == 136) || (hk == 56) || (hk == 88) || (hk == 184) || (hk == 248)) {
		vlen := xaireUnwrapInt(xaireMemLoad(mem, (addr + 8), "i64"))
		pfx := func() any {
			if (hk == 136) {
				return "#<i64-vec:"
			} else if (hk == 56) {
				return "#<f64-vec:"
			} else if (hk == 88) {
				return "#<f32-vec:"
			} else if (hk == 184) {
				return "#<i32-vec:"
			} else {
				return "#<u8-vec:"
			}
		}()
		if (numberp(vlen) && (vlen >= 0)) {
			return alCat(pfx, alCat(numberToString(vlen), ">"))
		} else {
			return "#<obj>"
		}
	} else if (hk == 176) {
		return "#<future>"
	} else if (hk == 72) {
		pv := xaireUnwrapInt(xaireMemLoad(mem, (addr + 8), "i64"))
		if numberp(pv) {
			u := xaireUwrap(pv, 64)
			hi := alDiv(u, 4294967296)
			lo := alMod(u, 4294967296)
			return alCat("#<pid:", alCat(numberToString(hi), alCat(".", alCat(numberToString(lo), ">"))))
		} else {
			return "#<obj>"
		}
	} else {
		return "#<obj>"
	}
}

// Walks a cons spine (host pairs or tag-1 heap hrefs) while checking arena liveness at each link.
// Returns (values ok elems-in-order dotted-tail), with dotted-tail nil for proper lists.
func xaireReifyCollectSpine(cur any, mem XaaeMemMap, dgen XaaeGenSet, agen XaaeIntMap, revAcc XaaeAnyList) any {
	ok, dv := xaireDerefLiveHref(cur, dgen, agen)
	if (ok == nil) {
		return alValues(nil, dv, nil)
	} else if (dv == nil) {
		return alValues(true, reverse(revAcc), nil)
	} else if (alTruthy(xaireTagHeadP(dv, alSym("xaire-href"))) && (nth(2, dv) == 1) && (!(mem == nil))) {
		addr := nth(1, dv)
		return xaireReifyCollectSpine(
			xaireMemLoad(mem, (addr + 16), "val"),
			mem,
			dgen,
			agen,
			alCons(xaireMemLoad(mem, (addr + 8), "val"), revAcc),
		)
	} else if alTruthy(xaireRtPairP(dv)) {
		return xaireReifyCollectSpine(alTail(dv), mem, dgen, agen, alCons(alHead(dv), revAcc))
	} else {
		return alValues(true, reverse(revAcc), dv)
	}
}

// Explicit-stack iterative state machine reifying VM wrappers, closures, and AIR-L heap values at arbitrary depth.
// Returns (values ok reified-val has-raw-p) without host-stack recursion.
func xaireReifySexpLoop(mode AlSym, v any, stk XaaeAnyList, hasRaw bool, mem XaaeMemMap, dgen XaaeGenSet, agen XaaeIntMap) any {
	if alEq(mode, alSym("enter")) {
		ok, dv := xaireDerefLiveHref(v, dgen, agen)
		if (ok == nil) {
			return alValues(nil, dv, nil)
		} else if alTruthy(xaireTagHeadP(dv, alSym("xaire-clo"))) {
			okc, err := xaireCheckNoDeadWl(nth(2, dv), dgen, agen)
			if (okc == nil) {
				return alValues(nil, err, nil)
			} else {
				return xaireReifySexpLoop(alSym("ret"), xaireFmtFnSentinel, stk, hasRaw, mem, dgen, agen)
			}
		} else if alTruthy(xaireTagHeadP(dv, alSym("xaire-fut"))) {
			okc, err := xaireCheckNoDeadWl([]any{nth(1, dv)}, dgen, agen)
			if (okc == nil) {
				return alValues(nil, err, nil)
			} else {
				return xaireReifySexpLoop(
					alSym("ret"),
					alCons(xaireFmtRawTag, "#<future>"),
					stk,
					true,
					mem,
					dgen,
					agen,
				)
			}
		} else if alTruthy(xaireTagHeadP(dv, alSym("xaire-struct"))) {
			sk := nth(1, dv)
			if (alEqual(sk, "vec") || alEqual(sk, "raw-f64-struct") || alEqual(sk, "raw-i64-struct")) {
				items := nth(2, dv)
				if (items == nil) {
					return xaireReifySexpLoop(alSym("ret"), []any{}, stk, hasRaw, mem, dgen, agen)
				} else {
					return xaireReifySexpLoop(
						alSym("enter"),
						alHead(items),
						alCons([]any{alSym("vec-items"), alTail(items), nil}, stk),
						hasRaw,
						mem,
						dgen,
						agen,
					)
				}
			} else {
				return xaireReifySexpLoop(alSym("ret"), alCons(xaireFmtRawTag, "#<obj>"), stk, true, mem, dgen, agen)
			}
		} else if alTruthy(xaireTagHeadP(dv, alSym("xaire-href"))) {
			addr := nth(1, dv)
			htag := nth(2, dv)
			if ((htag == 1) && (!(mem == nil))) {
				oks, elems, tail := xaireReifyCollectSpine(dv, mem, dgen, agen, nil)
				if (oks == nil) {
					return alValues(nil, elems, nil)
				} else {
					return xaireReifySexpLoop(
						alSym("enter"),
						alHead(elems),
						alCons([]any{alSym("list-elems"), alTail(elems), nil, (!(tail == nil)), tail}, stk),
						hasRaw,
						mem,
						dgen,
						agen,
					)
				}
			} else if (htag == 4) {
				return xaireReifySexpLoop(alSym("ret"), xaireFmtFnSentinel, stk, hasRaw, mem, dgen, agen)
			} else if ((htag == 5) && (!(mem == nil))) {
				hk := xaireHrefHdrKind(addr, mem)
				if (numberp(hk) && (hk == 104)) {
					vlen := xaireUnwrapInt(xaireMemLoad(mem, (addr + 8), "i64"))
					if (numberp(vlen) && (vlen >= 0)) {
						items := xaireHrefVecToList(mem, addr, 0, vlen, nil)
						if (items == nil) {
							return xaireReifySexpLoop(alSym("ret"), []any{}, stk, hasRaw, mem, dgen, agen)
						} else {
							return xaireReifySexpLoop(
								alSym("enter"),
								alHead(items),
								alCons([]any{alSym("vec-items"), alTail(items), nil}, stk),
								hasRaw,
								mem,
								dgen,
								agen,
							)
						}
					} else {
						return xaireReifySexpLoop(alSym("ret"), alCons(xaireFmtRawTag, "#<obj>"), stk, true, mem, dgen, agen)
					}
				} else if (numberp(hk) && ((hk == 120) || (hk == 152))) {
					totb := xaireHrefTotb(addr, mem)
					if (totb >= 16) {
						fs := xaireHrefRawStructFields(mem, addr, 16, totb, (hk == 120), nil)
						return xaireReifySexpLoop(
							alSym("enter"),
							xaireMemLoad(mem, (addr + 8), "val"),
							alCons([]any{alSym("raw-struct"), fs}, stk),
							hasRaw,
							mem,
							dgen,
							agen,
						)
					} else {
						return xaireReifySexpLoop(alSym("ret"), alCons(xaireFmtRawTag, "#<obj>"), stk, true, mem, dgen, agen)
					}
				} else if (numberp(hk) && (hk == 216)) {
					return xaireReifySexpLoop(
						alSym("ret"),
						xaireUnwrapF64(xaireMemLoad(mem, (addr + 8), "f64")),
						stk,
						hasRaw,
						mem,
						dgen,
						agen,
					)
				} else if numberp(hk) {
					return xaireReifySexpLoop(
						alSym("ret"),
						alCons(xaireFmtRawTag, xaireHrefOpaqueSexp(addr, hk, mem)),
						stk,
						true,
						mem,
						dgen,
						agen,
					)
				} else {
					return xaireReifySexpLoop(alSym("ret"), alCons(xaireFmtRawTag, "#<obj>"), stk, true, mem, dgen, agen)
				}
			} else if ((htag == 6) && (!(mem == nil))) {
				iv := xaireHrefBigintVal(addr, mem)
				if numberp(iv) {
					return xaireReifySexpLoop(alSym("ret"), iv, stk, hasRaw, mem, dgen, agen)
				} else {
					return xaireReifySexpLoop(alSym("ret"), alCons(xaireFmtRawTag, "#<obj>"), stk, true, mem, dgen, agen)
				}
			} else {
				return xaireReifySexpLoop(alSym("ret"), alCons(xaireFmtRawTag, "#<obj>"), stk, true, mem, dgen, agen)
			}
		} else if alTruthy(xaireRtPairP(dv)) {
			oks, elems, tail := xaireReifyCollectSpine(dv, mem, dgen, agen, nil)
			if (oks == nil) {
				return alValues(nil, elems, nil)
			} else {
				return xaireReifySexpLoop(
					alSym("enter"),
					alHead(elems),
					alCons([]any{alSym("list-elems"), alTail(elems), nil, (!(tail == nil)), tail}, stk),
					hasRaw,
					mem,
					dgen,
					agen,
				)
			}
		} else if vecp(dv) {
			items := xaireVecToList(dv)
			if (items == nil) {
				return xaireReifySexpLoop(alSym("ret"), []any{}, stk, hasRaw, mem, dgen, agen)
			} else {
				return xaireReifySexpLoop(
					alSym("enter"),
					alHead(items),
					alCons([]any{alSym("vec-items"), alTail(items), nil}, stk),
					hasRaw,
					mem,
					dgen,
					agen,
				)
			}
		} else if mapp(dv) {
			okm, err := xaireCheckNoDeadWl([]any{dv}, dgen, agen)
			if (okm == nil) {
				return alValues(nil, err, nil)
			} else {
				return xaireReifySexpLoop(alSym("ret"), xaireMapPlain(dv), stk, hasRaw, mem, dgen, agen)
			}
		} else {
			return xaireReifySexpLoop(alSym("ret"), dv, stk, hasRaw, mem, dgen, agen)
		}
	} else if (stk == nil) {
		return alValues(true, v, hasRaw)
	} else {
		fr := alHead(stk)
		rest := alTail(stk)
		ftag := alHead(fr)
		if alEq(ftag, alSym("vec-items")) {
			rem := nth(1, fr)
			ndone := alCons(v, nth(2, fr))
			if (rem == nil) {
				return xaireReifySexpLoop(alSym("ret"), xaireListToVec(reverse(ndone)), rest, hasRaw, mem, dgen, agen)
			} else {
				return xaireReifySexpLoop(
					alSym("enter"),
					alHead(rem),
					alCons([]any{alSym("vec-items"), alTail(rem), ndone}, rest),
					hasRaw,
					mem,
					dgen,
					agen,
				)
			}
		} else if alEq(ftag, alSym("raw-struct")) {
			return xaireReifySexpLoop(
				alSym("ret"),
				xaireListToVec(alCons(v, nth(1, fr))),
				rest,
				hasRaw,
				mem,
				dgen,
				agen,
			)
		} else if alEq(ftag, alSym("list-elems")) {
			rem := nth(1, fr)
			ndone := alCons(v, nth(2, fr))
			hasTail := nth(3, fr)
			rawTail := nth(4, fr)
			if (!(rem == nil)) {
				return xaireReifySexpLoop(
					alSym("enter"),
					alHead(rem),
					alCons([]any{alSym("list-elems"), alTail(rem), ndone, hasTail, rawTail}, rest),
					hasRaw,
					mem,
					dgen,
					agen,
				)
			} else if alTruthy(hasTail) {
				return xaireReifySexpLoop(
					alSym("enter"),
					rawTail,
					alCons([]any{alSym("list-tail"), ndone}, rest),
					hasRaw,
					mem,
					dgen,
					agen,
				)
			} else {
				return xaireReifySexpLoop(alSym("ret"), reverse(ndone), rest, hasRaw, mem, dgen, agen)
			}
		} else {
			return xaireReifySexpLoop(
				alSym("ret"),
				xaireRtAppendPrefix(nth(1, fr), v),
				rest,
				hasRaw,
				mem,
				dgen,
				agen,
			)
		}
	}
}

// Reifies VM wrappers, nested closures, and AIR-L heap objects iteratively for S-expression and program formatting.
func xaireReifySexpVal(v any, mem XaaeMemMap, dgen XaaeGenSet, agen XaaeIntMap) any {
	return xaireReifySexpLoop(alSym("enter"), v, nil, nil, mem, dgen, agen)
}

// Collects elements along a reified cons spine while stopping before any opaque `(xaire-fmt-raw-tag . text)` tail.
func xaireCollectReifiedPair(p any, acc XaaeAnyList) struct{ Head XaaeAnyList; Tail any } {
	if (pairp(p) && (!(alEq(alHead(p), xaireFmtRawTag)))) {
		return xaireCollectReifiedPair(alTail(p), alCons(alHead(p), acc))
	} else {
		return alCons(acc, p)
	}
}

// Verifies that a reified host value is a nil-terminated proper list without treating raw-tag cells as pairs.
func xaireReifyProperListP(xs any) bool {
	if (xs == nil) {
		return true
	} else if (pairp(xs) && (!(alEq(alHead(xs), xaireFmtRawTag)))) {
		return xaireReifyProperListP(alTail(xs))
	} else {
		return nil
	}
}

// Explicit-stack formatter matching native `format-sexp` at arbitrary nesting depth, including opaque AIR-L heap tags.
func xaireFormatSexpLoop(stk XaaeFmtStk, out XaaeStrList) string {
	if (stk == nil) {
		return bytesConcat(reverse(out))
	} else {
		top := alHead(stk)
		rem := alTail(stk)
		tag := alHead(top)
		item := alTail(top)
		if (tag == 0) {
			return xaireFormatSexpLoop(rem, alCons(item, out))
		} else if (pairp(item) && alEq(alHead(item), xaireFmtRawTag)) {
			return xaireFormatSexpLoop(rem, alCons(alTail(item), out))
		} else if pairp(item) {
			col := xaireCollectReifiedPair(item, nil)
			return xaireFormatSexpLoop(
				xairePushSepItems(
					reverse(alHead(col)),
					func() any { if (alTail(col) == nil) { return alCons(alCons(0, ")"), rem) }; return alCons(alCons(0, " . "), alCons(alCons(1, alTail(col)), alCons(alCons(0, ")"), rem))) }(),
				),
				alCons("(", out),
			)
		} else if vecp(item) {
			es := xaireVecToList(item)
			return xaireFormatSexpLoop(xairePushSepItems(es, alCons(alCons(0, ")"), rem)), alCons("#(", out))
		} else {
			return xaireFormatSexpLoop(rem, alCons(formatSexp(item), out))
		}
	}
}

// Formats a reified value into its canonical native S-expression string representation.
func xaireFormatSexpReified(rv any) string {
	return xaireFormatSexpLoop([]any{alCons(1, rv)}, nil)
}

// Picks a lowercase alphanumeric prefix absent from `flat` so placeholder symbols cannot collide with program text.
func xaireFreshRawPrefix(flat string, pfx string) string {
	if (stringFind(flat, pfx, 0) < 0) {
		return pfx
	} else {
		return xaireFreshRawPrefix(flat, alCat(pfx, "x"))
	}
}

// Replaces all occurrences of `needle` in `s` with `rep` tail-recursively.
func xaireStrReplaceLoop(s string, needle string, rep string, pos int64, acc XaaeStrList) string {
	hit := stringFind(s, needle, pos)
	if (hit < 0) {
		return bytesConcat(reverse(alCons(alSub(s, pos, alLen(s)), acc)))
	} else {
		return xaireStrReplaceLoop(
			s,
			needle,
			rep,
			(hit + alLen(needle)),
			alCons(rep, alCons(alSub(s, pos, hit), acc)),
		)
	}
}

// Substitutes recorded `(placeholder . raw-text)` pairs back into formatted program output.
func xaireApplyRawSubs(text string, subs XaaePairList[string, string]) string {
	if (subs == nil) {
		return text
	} else {
		pr := alHead(subs)
		return xaireApplyRawSubs(xaireStrReplaceLoop(text, alHead(pr), alTail(pr), 0, nil), alTail(subs))
	}
}

// Iteratively replaces `(xaire-fmt-raw-tag . text)` leaves with collision-free lowercase symbols for `format-program`.
func xaireSubstRawLoop(mode AlSym, v any, stk XaaeAnyList, pfx string, idx int64, subs XaaePairList[string, string]) any {
	if alEq(mode, alSym("enter")) {
		if (pairp(v) && alEq(alHead(v), xaireFmtRawTag)) {
			tok := alCat(pfx, alCat(numberToString(idx), "z"))
			return xaireSubstRawLoop(
				alSym("ret"),
				alSym(tok),
				stk,
				pfx,
				alWrap((idx + 1)),
				alCons(alCons(tok, alTail(v)), subs),
			)
		} else if pairp(v) {
			col := xaireCollectReifiedPair(v, nil)
			elems := reverse(alHead(col))
			tail := alTail(col)
			return xaireSubstRawLoop(
				alSym("enter"),
				alHead(elems),
				alCons([]any{alSym("list-elems"), alTail(elems), nil, (!(tail == nil)), tail}, stk),
				pfx,
				idx,
				subs,
			)
		} else if vecp(v) {
			items := xaireVecToList(v)
			if (items == nil) {
				return xaireSubstRawLoop(alSym("ret"), []any{}, stk, pfx, idx, subs)
			} else {
				return xaireSubstRawLoop(
					alSym("enter"),
					alHead(items),
					alCons([]any{alSym("vec-items"), alTail(items), nil}, stk),
					pfx,
					idx,
					subs,
				)
			}
		} else {
			return xaireSubstRawLoop(alSym("ret"), v, stk, pfx, idx, subs)
		}
	} else if (stk == nil) {
		return alValues(v, subs)
	} else {
		fr := alHead(stk)
		rest := alTail(stk)
		ftag := alHead(fr)
		if alEq(ftag, alSym("vec-items")) {
			rem := nth(1, fr)
			ndone := alCons(v, nth(2, fr))
			if (rem == nil) {
				return xaireSubstRawLoop(alSym("ret"), xaireListToVec(reverse(ndone)), rest, pfx, idx, subs)
			} else {
				return xaireSubstRawLoop(
					alSym("enter"),
					alHead(rem),
					alCons([]any{alSym("vec-items"), alTail(rem), ndone}, rest),
					pfx,
					idx,
					subs,
				)
			}
		} else if alEq(ftag, alSym("list-elems")) {
			rem := nth(1, fr)
			ndone := alCons(v, nth(2, fr))
			hasTail := nth(3, fr)
			rawTail := nth(4, fr)
			if (!(rem == nil)) {
				return xaireSubstRawLoop(
					alSym("enter"),
					alHead(rem),
					alCons([]any{alSym("list-elems"), alTail(rem), ndone, hasTail, rawTail}, rest),
					pfx,
					idx,
					subs,
				)
			} else if alTruthy(hasTail) {
				return xaireSubstRawLoop(
					alSym("enter"),
					rawTail,
					alCons([]any{alSym("list-tail"), ndone}, rest),
					pfx,
					idx,
					subs,
				)
			} else {
				return xaireSubstRawLoop(alSym("ret"), reverse(ndone), rest, pfx, idx, subs)
			}
		} else {
			return xaireSubstRawLoop(alSym("ret"), xaireRtAppendPrefix(nth(1, fr), v), rest, pfx, idx, subs)
		}
	}
}

// Formats a reified proper list of forms via host `format-program`, preserving any opaque AIR-L heap summaries.
func xaireFormatProgramReified(rv any, hasRaw bool) string {
	if (hasRaw == nil) {
		return formatProgram(rv)
	} else {
		pfx := xaireFreshRawPrefix(xaireFormatSexpReified(rv), "xairerawtok")
		clean, subs := xaireSubstRawLoop(alSym("enter"), rv, nil, pfx, 0, nil)
		return xaireApplyRawSubs(formatProgram(clean), subs)
	}
}

// Runs public conversion, reader, and digest builtins on dereferenced arguments with source-style traps.
func xaireRtTextOp(rname string, vals XaaeAnyList, dgen XaaeGenSet, agen XaaeIntMap, mem XaaeMemMap, astk XaaeArenaStack) (any, any) {
	hmacP := alEqual(rname, "rt_b_hmac_sha256")
	n := func() any { if alTruthy(hmacP) { return 2 }; return 1 }()
	op := alHead(vals)
	if (!(xaireListLen(vals) == n)) {
		return nil, []any{alSym("trap"), "arity", alCat(rname, " expects ", alStr(n), " args")}
	} else {
		okl, lv := xaireDerefLiveHref(op, dgen, agen)
		if (okl == nil) {
			return nil, lv
		} else {
			ok, v := xaireDerefMem(lv, dgen, mem)
			if (ok == nil) {
				return nil, v
			} else if alEqual(rname, "rt_b_number_to_string") {
				if numberp(v) {
					return true, []any{xaireWrapArena(numberToString(v), astk)}
				} else {
					return nil, []any{alSym("trap"), "type", "Expected integer\n"}
				}
			} else if alEqual(rname, "rt_b_symbol_to_string") {
				if ((v == nil) || symbolp(v)) {
					return true, []any{func() any { if (v == nil) { return "nil" }; return symbolToString(v) }()}
				} else {
					return nil, []any{alSym("trap"), "type", "Runtime type error\n"}
				}
			} else if (alEqual(rname, "rt_b_str") && stringp(v)) {
				return true, []any{op}
			} else if (alEqual(rname, "rt_b_str") &&
				(numberp(v) || f64p(v) || alTruthy(slicep(v)) || (v == nil) || symbolp(v))) {
				return true, []any{xaireWrapArena(alStr(v), astk)}
			} else if (alEqual(rname, "rt_b_format_sexp") ||
				alEqual(rname, "rt_b_str") ||
				alEqual(rname, "rt_b_format_program")) {
				okc, err := xaireCheckNoDeadWl([]any{op}, dgen, agen)
				if (okc == nil) {
					return nil, err
				} else {
					okr, rv, hasRaw := xaireReifySexpVal(op, mem, dgen, agen)
					if (okr == nil) {
						return nil, rv
					} else if alEqual(rname, "rt_b_format_program") {
						if alTruthy(xaireReifyProperListP(rv)) {
							return true, []any{xaireWrapArena(xaireFormatProgramReified(rv, hasRaw), astk)}
						} else {
							return nil, []any{alSym("trap"), "type", "Expected pair\n"}
						}
					} else {
						return true, []any{xaireWrapArena(xaireFormatSexpReified(rv), astk)}
					}
				}
			} else if (!stringp(v)) {
				return nil, []any{alSym("trap"), "type", "Expected string\n"}
			} else if alEqual(rname, "rt_b_parse_lisp") {
				r := xaireSafeParseLisp(v)
				if alTruthy(xaireErrP(r)) {
					return nil, []any{alSym("trap"), "user", alTail(r)}
				} else {
					return true, []any{xaireWrapArena(alTail(r), astk)}
				}
			} else if alTruthy(hmacP) {
				ok2, s := xaireDerefMem(nth(1, vals), dgen, mem)
				if (ok2 == nil) {
					return nil, s
				} else if (!stringp(s)) {
					return nil, []any{alSym("trap"), "type", "Expected string\n"}
				} else {
					return true, []any{xaireWrapArena(hmacSha256(v, s), astk)}
				}
			} else {
				return true, []any{xaireWrapArena(sha256(v), astk)}
			}
		}
	}
}

// Uses the host fixnum operations after checking source-level arity and operand types.
func xaireRtFx(op string, vals XaaeAnyList, dgen XaaeGenSet) (any, any) {
	n := xaireListLen(vals)
	unary := ((n == 1) && alEqual(op, "fx-"))
	if (!(alTruthy(unary) || (n == 2))) {
		return nil, []any{alSym("trap"), "arity", "Arity mismatch\n"}
	} else {
		ok, vs := xaireDerefList(vals, dgen, nil)
		if (ok == nil) {
			return nil, vs
		} else {
			a := func() any { if alTruthy(unary) { return 0 }; return alHead(vs) }()
			b := func() any { if alTruthy(unary) { return alHead(vs) }; return nth(1, vs) }()
			if (!(alTruthy(xaireFixnumP(a)) && alTruthy(xaireFixnumP(b)))) {
				return nil, []any{alSym("trap"), "type", "Expected integer\n"}
			} else if ((b == 0) && (alEqual(op, "fx/") || alEqual(op, "fxmod"))) {
				return nil, []any{alSym("trap"), "div0", "Division by zero\n"}
			} else {
				return true, []any{
					func() any {
						if alEqual(op, "fx+") {
							return alWrap((a + b))
						} else if alEqual(op, "fx-") {
							return alWrap((a - b))
						} else if alEqual(op, "fx*") {
							return alWrap((a * b))
						} else if alEqual(op, "fx/") {
							return alWrap(alDiv(a, b))
						} else if alEqual(op, "fxmod") {
							return alMod(a, b)
						} else if alEqual(op, "fx<") {
							return (a < b)
						} else if alEqual(op, "fx>") {
							return (a > b)
						} else if alEqual(op, "fx<=") {
							return (a <= b)
						} else if alEqual(op, "fx>=") {
							return (a >= b)
						} else if alEqual(op, "fx=") {
							return (a == b)
						} else if alEqual(op, "fxand") {
							return (a & b)
						} else if alEqual(op, "fxor") {
							return (a | b)
						} else if alEqual(op, "fxxor") {
							return (a ^ b)
						} else if alEqual(op, "fxshl") {
							return alWrap(alShl(a, b))
						} else {
							return alShr(a, b)
						}
					}(),
				}
			}
		}
	}
}

// Maps each fixnum runtime entry point to its source-level builtin name.
func xaireRtFxName(rname string) any {
	if alEqual(rname, "rt_b_fx_add") {
		return "fx+"
	} else if (alEqual(rname, "rt_b_fx_sub") || alEqual(rname, "rt_b_fx_sub_v")) {
		return "fx-"
	} else if alEqual(rname, "rt_b_fx_mul") {
		return "fx*"
	} else if alEqual(rname, "rt_b_fx_div") {
		return "fx/"
	} else if alEqual(rname, "rt_b_fx_mod") {
		return "fxmod"
	} else if alEqual(rname, "rt_b_fx_lt") {
		return "fx<"
	} else if alEqual(rname, "rt_b_fx_gt") {
		return "fx>"
	} else if alEqual(rname, "rt_b_fx_le") {
		return "fx<="
	} else if alEqual(rname, "rt_b_fx_ge") {
		return "fx>="
	} else if alEqual(rname, "rt_b_fx_eq") {
		return "fx="
	} else if alEqual(rname, "rt_b_fxand") {
		return "fxand"
	} else if alEqual(rname, "rt_b_fxor") {
		return "fxor"
	} else if alEqual(rname, "rt_b_fxxor") {
		return "fxxor"
	} else if alEqual(rname, "rt_b_fxshl") {
		return "fxshl"
	} else if alEqual(rname, "rt_b_fxshr") {
		return "fxshr"
	} else {
		return nil
	}
}

// Runtime routine fallback for call.rt / tailcall.rt
// !caps: !try
func xaireCallRt(rname string, vals XaaeAnyList, st XaaeState) any {
	astk := xaireStAstk(st)
	dgen := xaireStDgen(st)
	agen := xaireStAgen(st)
	mem := xaireStMem(st)
	if (alEqual(rname, "rt_b_car") ||
		alEqual(rname, "rt_b_cdr") ||
		alEqual(rname, "rt_b_caar") ||
		alEqual(rname, "rt_b_cadr") ||
		alEqual(rname, "rt_b_cdar") ||
		alEqual(rname, "rt_b_cddr")) {
		return xaireRtAccessor(rname, vals, dgen, mem)
	} else if (alEqual(rname, "rt_b_len") || alEqual(rname, "rt_b_at") || alEqual(rname, "rt_b_elt")) {
		return xaireRtSequence(rname, vals, dgen, mem, st)
	} else if (alEqual(rname, "rt_b_member") || alEqual(rname, "rt_b_assoc")) {
		if (xaireListLen(vals) == 2) {
			return xaireRtListSearch(alHead(vals), nth(1, vals), alEqual(rname, "rt_b_assoc"), dgen, mem)
		} else {
			return alValues(nil, []any{alSym("trap"), "arity", alCat(rname, " expects 2 args")})
		}
	} else if alEqual(rname, "rt_b_append") {
		return xaireRtAppendLoop(alHead(vals), alTail(vals), nil, dgen, mem, astk)
	} else if (alEqual(rname, "rt_b_map_keys") ||
		alEqual(rname, "rt_b_map_del") ||
		alEqual(rname, "rt_b_map_from_pairs") ||
		alEqual(rname, "rt_b_map_merge")) {
		return xaireRtMapOp(rname, vals, dgen, agen, mem, astk)
	} else if (alEqual(rname, "rt_b_str") ||
		alEqual(rname, "rt_b_number_to_string") ||
		alEqual(rname, "rt_b_symbol_to_string") ||
		alEqual(rname, "rt_b_format_sexp") ||
		alEqual(rname, "rt_b_format_program") ||
		alEqual(rname, "rt_b_parse_lisp") ||
		alEqual(rname, "rt_b_sha256") ||
		alEqual(rname, "rt_b_hmac_sha256")) {
		return xaireRtTextOp(rname, vals, dgen, agen, mem, astk)
	} else if alEqual(rname, "rt_b_future") {
		if (xaireListLen(vals) == 1) {
			okd, dc := xaireDeref(nth(0, vals), dgen)
			if (okd == nil) {
				return alValues(nil, dc)
			} else if (!(alTruthy(xaireTagHeadP(dc, alSym("xaire-clo"))))) {
				return alValues(nil, []any{alSym("trap"), "type", "rt_b_future expects closure"})
			} else {
				return alValues(true, []any{xaireWrapArena(xaireMkFut(nth(0, vals)), astk)})
			}
		} else {
			return alValues(nil, []any{alSym("trap"), "arity", "rt_b_future expects 1 arg"})
		}
	} else if (alEqual(rname, "rt_b_futurep") || alEqual(rname, "rt_b_strbufp")) {
		if (xaireListLen(vals) == 1) {
			kind := func() any { if alEqual(rname, "rt_b_strbufp") { return "strbuf" }; return "future" }()
			okk, res := xaireValIsKindP(alHead(vals), kind, dgen, mem)
			if (okk == nil) {
				return alValues(nil, res)
			} else {
				return alValues(true, []any{func() any { if alTruthy(res) { return true }; return nil }()})
			}
		} else {
			return alValues(nil, []any{alSym("trap"), "arity", alCat(rname, " expects 1 arg")})
		}
	} else if (alEqual(rname, "rt_cons_slow") || alEqual(rname, "rt_b_cons")) {
		if (xaireListLen(vals) == 2) {
			return alValues(true, []any{xaireWrapArena(alCons(nth(0, vals), nth(1, vals)), astk)})
		} else {
			return alValues(nil, []any{alSym("trap"), "arity", alCat(rname, " expects 2 args")})
		}
	} else if alEqual(rname, "rt_f64_box") {
		if (xaireListLen(vals) == 1) {
			fv := xaireUnwrapF64(nth(0, vals))
			if f64p(fv) {
				return alValues(true, []any{xaireWrapArena(fv, astk)})
			} else {
				return alValues(nil, []any{alSym("trap"), "type", "rt_f64_box expects f64"})
			}
		} else {
			return alValues(nil, []any{alSym("trap"), "arity", "rt_f64_box expects 1 arg"})
		}
	} else if alEqual(rname, "rt_f64_unbox") {
		if (xaireListLen(vals) == 1) {
			okf, fv := xaireRtUnboxF64(nth(0, vals), dgen, mem)
			if (okf == nil) {
				return alValues(nil, fv)
			} else {
				return alValues(true, []any{xaireMkF64(fv)})
			}
		} else {
			return alValues(nil, []any{alSym("trap"), "arity", "rt_f64_unbox expects 1 arg"})
		}
	} else if (alEqual(rname, "rt_val_to_i64") || alEqual(rname, "rt_val_to_raw_i64")) {
		if (xaireListLen(vals) == 1) {
			okd, dv := xaireDerefMem(nth(0, vals), dgen, mem)
			if (okd == nil) {
				return alValues(nil, dv)
			} else if (!numberp(dv)) {
				return alValues(nil, []any{alSym("trap"), "type", alCat(rname, " expects integer")})
			} else if ((dv < -9223372036854775808) || (dv > 9223372036854775807)) {
				return alValues(nil, []any{
					alSym("trap"),
					"overflow",
					func() any { if alEqual(rname, "rt_val_to_raw_i64") { return "i64 overflow: value is outside the 64-bit raw i64 range (-9223372036854775808 to 9223372036854775807)" }; return "rt_val_to_i64 integer out of i64 range" }(),
				})
			} else {
				return alValues(true, []any{xaireMkI64(dv)})
			}
		} else {
			return alValues(nil, []any{alSym("trap"), "arity", alCat(rname, " expects 1 arg")})
		}
	} else if alEqual(rname, "rt_i64_to_val") {
		if (xaireListLen(vals) == 1) {
			iv := xaireUnwrapInt(nth(0, vals))
			if numberp(iv) {
				return alValues(true, []any{func() any { if alTruthy(xaireFixnumP(iv)) { return iv }; return xaireWrapArena(iv, astk) }()})
			} else {
				return alValues(nil, []any{alSym("trap"), "type", "rt_i64_to_val expects i64"})
			}
		} else {
			return alValues(nil, []any{alSym("trap"), "arity", "rt_i64_to_val expects 1 arg"})
		}
	} else if alEqual(rname, "rt_w1d_in_nursery") {
		if (xaireListLen(vals) == 1) {
			return alValues(true, []any{xaireMkI64(0)})
		} else {
			return alValues(nil, []any{alSym("trap"), "arity", "rt_w1d_in_nursery expects 1 arg"})
		}
	} else if alTruthy(stringEqAt(rname, 0, "rt_b_fx")) {
		op := xaireRtFxName(rname)
		if (op == nil) {
			return alValues(nil, []any{alSym("trap"), "user", alCat("unknown runtime routine: ", rname)})
		} else {
			return xaireRtFx(op, vals, dgen)
		}
	} else if (alEqual(rname, "rt_b_f64_add") ||
		alEqual(rname, "rt_b_f64_sub") ||
		alEqual(rname, "rt_b_f64_mul") ||
		alEqual(rname, "rt_b_f64_div")) {
		if (xaireListLen(vals) == 2) {
			ok1, fa := xaireRtUnboxF64(nth(0, vals), dgen, mem)
			if (ok1 == nil) {
				return alValues(nil, fa)
			} else {
				ok2, fb := xaireRtUnboxF64(nth(1, vals), dgen, mem)
				if (ok2 == nil) {
					return alValues(nil, fb)
				} else {
					r := func() any {
						if alEqual(rname, "rt_b_f64_add") {
							return (fa + fb)
						} else if alEqual(rname, "rt_b_f64_sub") {
							return (fa - fb)
						} else if alEqual(rname, "rt_b_f64_mul") {
							return (fa * fb)
						} else {
							return (fa / fb)
						}
					}()
					return alValues(true, []any{xaireWrapArena(r, astk)})
				}
			}
		} else {
			return alValues(nil, []any{alSym("trap"), "arity", alCat(rname, " expects 2 args")})
		}
	} else if alEqual(rname, "rt_b_f64_sqrt") {
		if (xaireListLen(vals) == 1) {
			ok1, fa := xaireRtUnboxF64(nth(0, vals), dgen, mem)
			if (ok1 == nil) {
				return alValues(nil, fa)
			} else {
				return alValues(true, []any{xaireWrapArena(f64sqrt(fa), astk)})
			}
		} else {
			return alValues(nil, []any{alSym("trap"), "arity", "rt_b_f64_sqrt expects 1 arg"})
		}
	} else if (alEqual(rname, "rt_b_f64_lt") ||
		alEqual(rname, "rt_b_f64_gt") ||
		alEqual(rname, "rt_b_f64_eq")) {
		if (xaireListLen(vals) == 2) {
			ok1, fa := xaireRtUnboxF64(nth(0, vals), dgen, mem)
			if (ok1 == nil) {
				return alValues(nil, fa)
			} else {
				ok2, fb := xaireRtUnboxF64(nth(1, vals), dgen, mem)
				if (ok2 == nil) {
					return alValues(nil, fb)
				} else {
					res := func() any {
						if alEqual(rname, "rt_b_f64_lt") {
							return (fa < fb)
						} else if alEqual(rname, "rt_b_f64_gt") {
							return (fa > fb)
						} else {
							return (fa == fb)
						}
					}()
					return alValues(true, []any{func() any { if alTruthy(res) { return true }; return nil }()})
				}
			}
		} else {
			return alValues(nil, []any{alSym("trap"), "arity", alCat(rname, " expects 2 args")})
		}
	} else if (alEqual(rname, "rt_add2") ||
		alEqual(rname, "rt_sub2") ||
		alEqual(rname, "rt_mul2") ||
		alEqual(rname, "rt_div2") ||
		alEqual(rname, "rt_mod2") ||
		alEqual(rname, "rt_b_add") ||
		alEqual(rname, "rt_b_sub") ||
		alEqual(rname, "rt_b_mul")) {
		return xaireRtNumBinop(rname, vals, dgen, astk, mem)
	} else if (alEqual(rname, "rt_add2_fold") ||
		alEqual(rname, "rt_sub2_fold") ||
		alEqual(rname, "rt_mul2_fold")) {
		return xaireRtNumBinop(xaireRtFoldBase(rname), vals, dgen, astk, mem)
	} else if (alEqual(rname, "rt_b_lt") ||
		alEqual(rname, "rt_b_le") ||
		alEqual(rname, "rt_b_gt") ||
		alEqual(rname, "rt_b_ge") ||
		alEqual(rname, "rt_b_num_eq")) {
		return xaireRtNumCmp(rname, vals, dgen, mem)
	} else if alEqual(rname, "rt_b_equal") {
		if (xaireListLen(vals) == 2) {
			oke, eqr := xaireDeepEqualWl([]any{alCons(nth(0, vals), nth(1, vals))}, dgen, mem)
			if (oke == nil) {
				return alValues(nil, eqr)
			} else {
				return alValues(true, []any{func() any { if alTruthy(eqr) { return true }; return nil }()})
			}
		} else {
			return alValues(nil, []any{alSym("trap"), "arity", "rt_b_equal expects 2 args"})
		}
	} else if alEqual(rname, "rt_b_numberp") {
		if (xaireListLen(vals) == 1) {
			okd, dv := xaireDerefMem(nth(0, vals), dgen, mem)
			if (okd == nil) {
				return alValues(nil, dv)
			} else if alTruthy(xaireRawP(dv)) {
				return alValues(true, []any{nil})
			} else {
				return alValues(true, []any{func() any { if numberp(dv) { return true }; return nil }()})
			}
		} else {
			return alValues(nil, []any{alSym("trap"), "arity", "rt_b_numberp expects 1 arg"})
		}
	} else if alEqual(rname, "rt_b_vec") {
		return alValues(true, []any{xaireWrapArena(xaireListToVec(vals), astk)})
	} else if (alEqual(rname, "rt_b_vec_len") || alEqual(rname, "rt_b_length")) {
		if (xaireListLen(vals) == 1) {
			okd, dv := xaireDerefMem(nth(0, vals), dgen, mem)
			isLength := alEqual(rname, "rt_b_length")
			isHeapVec := alAnd(
				okd,
				func() any {
					return alAnd(xaireTagHeadP(dv, alSym("xaire-href")), func() any { return (nth(2, dv) == 5) })
				},
			)
			addr := func() any { if alTruthy(isHeapVec) { return nth(1, dv) }; return 0 }()
			hk := func() any { if alTruthy(isHeapVec) { return xaireHrefHdrKind(addr, mem) }; return nil }()
			if (okd == nil) {
				return alValues(nil, dv)
			} else if vecp(dv) {
				return alValues(true, []any{alLen(dv)})
			} else if alTruthy(xaireTagHeadP(dv, alSym("xaire-struct"))) {
				return alValues(true, []any{xaireListLen(nth(2, dv))})
			} else if alEqual(hk, 104) {
				return alValues(true, []any{xaireUnwrapInt(xaireMemLoad(mem, (addr + 8), "i64"))})
			} else if (alEqual(hk, 120) || alEqual(hk, 152)) {
				return alValues(true, []any{alDiv((xaireHrefTotb(addr, mem) - 8), 8)})
			} else if (alTruthy(isLength) && stringp(dv)) {
				return alValues(true, []any{alLen(dv)})
			} else if alTruthy(isLength) {
				return xaireRtListLength(dv, dgen, mem, 0)
			} else {
				return alValues(nil, []any{alSym("trap"), "type", "rt_b_vec_len expects vec or struct"})
			}
		} else {
			return alValues(nil, []any{alSym("trap"), "arity", alCat(rname, " expects 1 arg")})
		}
	} else if alEqual(rname, "rt_b_vec_ref") {
		if (xaireListLen(vals) == 2) {
			okd, dv := xaireDerefMem(nth(0, vals), dgen, mem)
			if (okd == nil) {
				return alValues(nil, dv)
			} else if vecp(dv) {
				oki, idx := xaireResolveIdx(nth(1, vals), alLen(dv), "rt_b_vec_ref")
				if (oki == nil) {
					return alValues(nil, idx)
				} else {
					return alValues(true, []any{alVecRef(dv, idx)})
				}
			} else if alTruthy(xaireTagHeadP(dv, alSym("xaire-struct"))) {
				fs := nth(2, dv)
				oki, idx := xaireResolveIdx(nth(1, vals), xaireListLen(fs), "rt_b_vec_ref")
				if (oki == nil) {
					return alValues(nil, idx)
				} else {
					return alValues(true, []any{nth(idx, fs)})
				}
			} else if (alTruthy(xaireTagHeadP(dv, alSym("xaire-href"))) && (nth(2, dv) == 5)) {
				addr := nth(1, dv)
				hk := xaireHrefHdrKind(addr, mem)
				if (numberp(hk) && (hk == 104)) {
					vlen := xaireUnwrapInt(xaireMemLoad(mem, (addr + 8), "i64"))
					oki, idx := xaireResolveIdx(nth(1, vals), vlen, "rt_b_vec_ref")
					if (oki == nil) {
						return alValues(nil, idx)
					} else {
						return alValues(true, []any{xaireMemLoad(mem, (addr + 16 + (idx * 8)), "val")})
					}
				} else if (numberp(hk) && ((hk == 120) || (hk == 152))) {
					nfields := alDiv((xaireHrefTotb(addr, mem) - 8), 8)
					oki, idx := xaireResolveIdx(nth(1, vals), nfields, "rt_b_vec_ref")
					if (oki == nil) {
						return alValues(nil, idx)
					} else if (idx == 0) {
						return alValues(true, []any{xaireMemLoad(mem, (addr + 8), "val")})
					} else if (hk == 120) {
						return alValues(true, []any{xaireWrapArena(xaireUnwrapF64(xaireMemLoad(mem, (addr + 16 + ((idx - 1) * 8)), "f64")), astk)})
					} else {
						iv := xaireUnwrapInt(xaireMemLoad(mem, (addr + 16 + ((idx - 1) * 8)), "i64"))
						return alValues(true, []any{func() any { if alTruthy(xaireFixnumP(iv)) { return iv }; return xaireWrapArena(iv, astk) }()})
					}
				} else {
					return alValues(nil, []any{alSym("trap"), "type", "rt_b_vec_ref expects vec or struct"})
				}
			} else {
				return alValues(nil, []any{alSym("trap"), "type", "rt_b_vec_ref expects vec or struct"})
			}
		} else {
			return alValues(nil, []any{alSym("trap"), "arity", "rt_b_vec_ref expects 2 args"})
		}
	} else if (alEqual(rname, "rt_b_vec_set") || alEqual(rname, "rt_fbip_vec_set")) {
		if (xaireListLen(vals) == 3) {
			okd, dv := xaireDerefMem(nth(0, vals), dgen, mem)
			if (okd == nil) {
				return alValues(nil, dv)
			} else if vecp(dv) {
				oki, idx := xaireResolveIdx(nth(1, vals), alLen(dv), rname)
				if (oki == nil) {
					return alValues(nil, idx)
				} else {
					return alValues(true, []any{xaireWrapArena(vecSet(dv, idx, nth(2, vals)), astk)})
				}
			} else if alTruthy(xaireTagHeadP(dv, alSym("xaire-struct"))) {
				fs := nth(2, dv)
				oki, idx := xaireResolveIdx(nth(1, vals), xaireListLen(fs), rname)
				if (oki == nil) {
					return alValues(nil, idx)
				} else {
					return alValues(true, []any{xaireWrapArena(xaireMkStruct(nth(1, dv), xaireListSet(fs, idx, nth(2, vals))), astk)})
				}
			} else if (alTruthy(xaireTagHeadP(dv, alSym("xaire-href"))) && (nth(2, dv) == 5)) {
				addr := nth(1, dv)
				hk := xaireHrefHdrKind(addr, mem)
				if (numberp(hk) && (hk == 104)) {
					vlen := xaireUnwrapInt(xaireMemLoad(mem, (addr + 8), "i64"))
					oki, idx := xaireResolveIdx(nth(1, vals), vlen, rname)
					if (oki == nil) {
						return alValues(nil, idx)
					} else {
						nv := xaireListToVec(xaireHrefVecToList(mem, addr, 0, vlen, nil))
						return alValues(true, []any{xaireWrapArena(vecSet(nv, idx, nth(2, vals)), astk)})
					}
				} else {
					return alValues(nil, []any{alSym("trap"), "type", alCat(rname, " expects vec or struct")})
				}
			} else {
				return alValues(nil, []any{alSym("trap"), "type", alCat(rname, " expects vec or struct")})
			}
		} else {
			return alValues(nil, []any{alSym("trap"), "arity", alCat(rname, " expects 3 args")})
		}
	} else if alEqual(rname, "rt_b_string_eq_at") {
		return xaireRtStringEqAt(vals, dgen, mem)
	} else if alEqual(rname, "rt_b_string_join") {
		return xaireRtStringJoin(vals, dgen, mem, astk)
	} else if alEqual(rname, "rt_b_string_length") {
		if (xaireListLen(vals) == 1) {
			okd, dv := xaireDerefMem(nth(0, vals), dgen, mem)
			if (okd == nil) {
				return alValues(nil, dv)
			} else if stringp(dv) {
				return alValues(true, []any{alLen(dv)})
			} else {
				return alValues(nil, []any{alSym("trap"), "type", "rt_b_string_length expects string"})
			}
		} else {
			return alValues(nil, []any{alSym("trap"), "arity", "rt_b_string_length expects 1 arg"})
		}
	} else if alEqual(rname, "rt_b_string_find") {
		return xaireRtStringFind(vals, dgen)
	} else if alEqual(rname, "rt_b_char_code_at") {
		if (xaireListLen(vals) == 2) {
			okd, dv := xaireDerefMem(nth(0, vals), dgen, mem)
			if (okd == nil) {
				return alValues(nil, dv)
			} else if (!stringp(dv)) {
				return alValues(nil, []any{alSym("trap"), "type", "rt_b_char_code_at expects string"})
			} else {
				oki, idx := xaireResolveIdx(nth(1, vals), alLen(dv), "rt_b_char_code_at")
				if (oki == nil) {
					return alValues(nil, idx)
				} else {
					return alValues(true, []any{alAt(dv, idx)})
				}
			}
		} else {
			return alValues(nil, []any{alSym("trap"), "arity", "rt_b_char_code_at expects 2 args"})
		}
	} else if alEqual(rname, "rt_b_string_ref") {
		if (xaireListLen(vals) == 2) {
			okd, dv := xaireDerefMem(nth(0, vals), dgen, mem)
			if (okd == nil) {
				return alValues(nil, dv)
			} else if (!stringp(dv)) {
				return alValues(nil, []any{alSym("trap"), "type", "rt_b_string_ref expects string"})
			} else {
				okf, iv := xaireReqFixnum(nth(1, vals), dgen, "rt_b_string_ref")
				if (okf == nil) {
					return alValues(nil, iv)
				} else {
					oki, idx := xaireResolveIdx(iv, alLen(dv), "rt_b_string_ref")
					if (oki == nil) {
						return alValues(nil, idx)
					} else {
						return alValues(true, []any{xaireWrapArena(stringRef(dv, idx), astk)})
					}
				}
			}
		} else {
			return alValues(nil, []any{alSym("trap"), "arity", "rt_b_string_ref expects 2 args"})
		}
	} else if alEqual(rname, "rt_b_char_code") {
		if (xaireListLen(vals) == 1) {
			okd, dv := xaireDerefMem(nth(0, vals), dgen, mem)
			if (okd == nil) {
				return alValues(nil, dv)
			} else if (!stringp(dv)) {
				return alValues(nil, []any{alSym("trap"), "type", "rt_b_char_code expects string"})
			} else {
				return alValues(true, []any{func() any { if (alLen(dv) == 0) { return 0 }; return charCode(dv) }()})
			}
		} else {
			return alValues(nil, []any{alSym("trap"), "arity", "rt_b_char_code expects 1 arg"})
		}
	} else if alEqual(rname, "rt_b_substring") {
		if (xaireListLen(vals) == 3) {
			okd, ds := xaireDerefMem(nth(0, vals), dgen, mem)
			if (okd == nil) {
				return alValues(nil, ds)
			} else if (!stringp(ds)) {
				return alValues(nil, []any{alSym("trap"), "type", "rt_b_substring expects string"})
			} else {
				ok1, s0 := xaireReqFixnum(nth(1, vals), dgen, "rt_b_substring")
				if (ok1 == nil) {
					return alValues(nil, s0)
				} else {
					ok2, e0 := xaireReqFixnum(nth(2, vals), dgen, "rt_b_substring")
					if (ok2 == nil) {
						return alValues(nil, e0)
					} else {
						slen := alLen(ds)
						si := xaireClampStrIdx(s0, slen)
						ei := xaireClampStrIdx(e0, slen)
						return alValues(true, []any{xaireWrapArena(func() any { if (ei <= si) { return "" }; return alSub(ds, si, ei) }(), astk)})
					}
				}
			}
		} else {
			return alValues(nil, []any{alSym("trap"), "arity", "rt_b_substring expects 3 args"})
		}
	} else if alEqual(rname, "rt_b_string_downcase") {
		if (xaireListLen(vals) == 1) {
			okd, dv := xaireDerefMem(nth(0, vals), dgen, mem)
			if (okd == nil) {
				return alValues(nil, dv)
			} else if (!stringp(dv)) {
				return alValues(nil, []any{alSym("trap"), "type", "rt_b_string_downcase expects string"})
			} else {
				return alValues(true, []any{xaireWrapArena(stringDowncase(dv), astk)})
			}
		} else {
			return alValues(nil, []any{alSym("trap"), "arity", "rt_b_string_downcase expects 1 arg"})
		}
	} else if alEqual(rname, "rt_b_string_to_number") {
		if (xaireListLen(vals) == 1) {
			okd, dv := xaireDerefMem(nth(0, vals), dgen, mem)
			if (okd == nil) {
				return alValues(nil, dv)
			} else if (!stringp(dv)) {
				return alValues(nil, []any{alSym("trap"), "type", "rt_b_string_to_number expects string"})
			} else {
				iv := stringToNumber(dv)
				return alValues(true, []any{func() any { if alTruthy(xaireFixnumP(iv)) { return iv }; return xaireWrapArena(iv, astk) }()})
			}
		} else {
			return alValues(nil, []any{alSym("trap"), "arity", "rt_b_string_to_number expects 1 arg"})
		}
	} else if alEqual(rname, "rt_b_string_to_symbol") {
		if (xaireListLen(vals) == 1) {
			okd, dv := xaireDerefMem(nth(0, vals), dgen, mem)
			if (okd == nil) {
				return alValues(nil, dv)
			} else if (!stringp(dv)) {
				return alValues(nil, []any{alSym("trap"), "type", "rt_b_string_to_symbol expects string"})
			} else {
				return alValues(true, []any{alSym(dv)})
			}
		} else {
			return alValues(nil, []any{alSym("trap"), "arity", "rt_b_string_to_symbol expects 1 arg"})
		}
	} else if alEqual(rname, "rt_b_sym") {
		if (xaireListLen(vals) == 1) {
			okd, dv := xaireDerefMem(nth(0, vals), dgen, mem)
			if (okd == nil) {
				return alValues(nil, dv)
			} else if ((!(dv == nil)) && symbolp(dv)) {
				return alValues(true, []any{dv})
			} else if stringp(dv) {
				return alValues(true, []any{alSym(dv)})
			} else if alTruthy(slicep(dv)) {
				return alValues(true, []any{alSym(sliceToString(dv))})
			} else {
				return alValues(nil, []any{alSym("trap"), "type", "rt_b_sym expects symbol, string, or slice"})
			}
		} else {
			return alValues(nil, []any{alSym("trap"), "arity", "rt_b_sym expects 1 arg"})
		}
	} else if alEqual(rname, "rt_b_int") {
		if (xaireListLen(vals) == 1) {
			okd, dv := xaireDerefMem(nth(0, vals), dgen, mem)
			if (okd == nil) {
				return alValues(nil, dv)
			} else if alTruthy(xaireRawP(dv)) {
				return alValues(nil, []any{alSym("trap"), "type", "rt_b_int expects number, f64, or string"})
			} else if (numberp(dv) && (!f64p(dv))) {
				return alValues(true, []any{func() any { if alTruthy(xaireFixnumP(dv)) { return dv }; return xaireWrapArena(dv, astk) }()})
			} else if stringp(dv) {
				iv := stringToNumber(dv)
				return alValues(true, []any{func() any { if alTruthy(xaireFixnumP(iv)) { return iv }; return xaireWrapArena(iv, astk) }()})
			} else if f64p(dv) {
				return xaireRtF64ToInt(dv, astk)
			} else {
				return alValues(nil, []any{alSym("trap"), "type", "rt_b_int expects number, f64, or string"})
			}
		} else {
			return alValues(nil, []any{alSym("trap"), "arity", "rt_b_int expects 1 arg"})
		}
	} else if alEqual(rname, "rt_b_f64") {
		if (xaireListLen(vals) == 1) {
			okd, dv := xaireDerefMem(nth(0, vals), dgen, mem)
			if (okd == nil) {
				return alValues(nil, dv)
			} else if alTruthy(xaireRawP(dv)) {
				return alValues(nil, []any{alSym("trap"), "type", "rt_b_f64 expects number or string"})
			} else if f64p(dv) {
				return alValues(true, []any{xaireWrapArena(dv, astk)})
			} else if numberp(dv) {
				return alValues(true, []any{xaireWrapArena(f64(dv), astk)})
			} else if stringp(dv) {
				return alValues(true, []any{xaireWrapArena(f64(dv), astk)})
			} else {
				return alValues(nil, []any{alSym("trap"), "type", "rt_b_f64 expects number or string"})
			}
		} else {
			return alValues(nil, []any{alSym("trap"), "arity", "rt_b_f64 expects 1 arg"})
		}
	} else if alEqual(rname, "rt_b_f64_to_int") {
		if (xaireListLen(vals) == 1) {
			okf, fv := xaireRtUnboxF64(nth(0, vals), dgen, mem)
			if (okf == nil) {
				return alValues(nil, fv)
			} else {
				return xaireRtF64ToInt(fv, astk)
			}
		} else {
			return alValues(nil, []any{alSym("trap"), "arity", "rt_b_f64_to_int expects 1 arg"})
		}
	} else if alEqual(rname, "rt_b_f64_to_str") {
		if (xaireListLen(vals) == 1) {
			okd, dv := xaireDerefLiveHref(nth(0, vals), dgen, agen)
			if (okd == nil) {
				return alValues(nil, dv)
			} else {
				okf, fv := xaireRtUnboxF64(dv, dgen, mem)
				if alTruthy(okf) {
					return alValues(true, []any{xaireWrapArena(f64ToStr(fv), astk)})
				} else if (alTruthy(xaireTagHeadP(fv, alSym("trap"))) && alEqual(nth(1, fv), "type")) {
					return alValues(nil, []any{alSym("trap"), "type", "Expected integer"})
				} else {
					return alValues(nil, fv)
				}
			}
		} else {
			return alValues(nil, []any{alSym("trap"), "arity", "rt_b_f64_to_str expects 1 arg"})
		}
	} else if alEqual(rname, "rt_f64_to_str_raw") {
		if (xaireListLen(vals) == 1) {
			fv := xaireUnwrapF64(nth(0, vals))
			if f64p(fv) {
				return alValues(true, []any{xaireWrapArena(f64ToStr(fv), astk)})
			} else {
				return alValues(nil, []any{alSym("trap"), "type", "rt_f64_to_str_raw expects f64"})
			}
		} else {
			return alValues(nil, []any{alSym("trap"), "arity", "rt_f64_to_str_raw expects 1 arg"})
		}
	} else if alEqual(rname, "rt_b_nth") {
		if (xaireListLen(vals) == 2) {
			okf, idx := xaireReqFixnum(nth(0, vals), dgen, "rt_b_nth")
			if (okf == nil) {
				return alValues(nil, idx)
			} else if (idx < 0) {
				return alValues(true, []any{nil})
			} else {
				return xaireRtNthLoop(idx, nth(1, vals), dgen, mem)
			}
		} else {
			return alValues(nil, []any{alSym("trap"), "arity", "rt_b_nth expects 2 args"})
		}
	} else if alEqual(rname, "rt_b_reverse") {
		if (xaireListLen(vals) == 1) {
			okr, revl := xaireRtReverseLoop(nth(0, vals), nil, dgen, mem)
			if (okr == nil) {
				return alValues(nil, revl)
			} else {
				return alValues(true, []any{xaireWrapArena(revl, astk)})
			}
		} else {
			return alValues(nil, []any{alSym("trap"), "arity", "rt_b_reverse expects 1 arg"})
		}
	} else if (alEqual(rname, "rt_str_append2") || alEqual(rname, "rt_b_string_append")) {
		if (alEqual(rname, "rt_str_append2") && (!(xaireListLen(vals) == 2))) {
			return alValues(nil, []any{alSym("trap"), "arity", "rt_str_append2 expects 2 args"})
		} else {
			okd, dvals := xaireDerefList(vals, dgen, nil)
			if (okd == nil) {
				return alValues(nil, dvals)
			} else if (!alTruthy(xaireAllStrsP(dvals))) {
				return alValues(nil, []any{alSym("trap"), "type", alCat(rname, " expects strings")})
			} else {
				return alValues(true, []any{xaireWrapArena(bytesConcat(dvals), astk)})
			}
		}
	} else if alEqual(rname, "rt_b_make_map") {
		if (xaireListLen(vals) == 0) {
			return alValues(true, []any{xaireWrapArena(map[any]any{}, astk)})
		} else {
			return alValues(nil, []any{alSym("trap"), "arity", "rt_b_make_map expects 0 args"})
		}
	} else if alEqual(rname, "rt_b_map_len") {
		if (xaireListLen(vals) == 1) {
			okm, dm := xaireDerefLiveHref(nth(0, vals), dgen, agen)
			if (okm == nil) {
				return alValues(nil, dm)
			} else if mapp(dm) {
				return alValues(true, []any{xaireMapCount(dm)})
			} else if (alTruthy(xaireTagHeadP(dm, alSym("xaire-href"))) && (nth(2, dm) == 5)) {
				addr := nth(1, dm)
				kind := xaireHrefHdrKind(addr, mem)
				if (numberp(kind) && (kind == 168)) {
					return alValues(true, []any{xaireUnwrapInt(xaireMemLoad(mem, (addr + 8), "i64"))})
				} else {
					return alValues(nil, []any{alSym("trap"), "type", "Expected map"})
				}
			} else {
				return alValues(nil, []any{alSym("trap"), "type", "Expected map"})
			}
		} else {
			return alValues(nil, []any{alSym("trap"), "arity", "rt_b_map_len expects 1 arg"})
		}
	} else if (alEqual(rname, "rt_b_map_get") ||
		alEqual(rname, "rt_b_map_get_sym_raw") ||
		alEqual(rname, "rt_b_map_get_raw")) {
		if (xaireListLen(vals) == 2) {
			okd, dm := xaireDerefMem(nth(0, vals), dgen, mem)
			if (okd == nil) {
				return alValues(nil, dm)
			} else {
				okc, err := xaireCheckNoDeadWl([]any{nth(1, vals)}, dgen, agen)
				if (okc == nil) {
					return alValues(nil, err)
				} else {
					okd2, dk := xaireDerefMem(nth(1, vals), dgen, mem)
					if (okd2 == nil) {
						return alValues(nil, dk)
					} else if (!mapp(dm)) {
						return alValues(nil, []any{alSym("trap"), "type", alCat(rname, " expects map")})
					} else {
						return alValues(true, []any{xaireMapGetKey(dm, dk, mem)})
					}
				}
			}
		} else {
			return alValues(nil, []any{alSym("trap"), "arity", alCat(rname, " expects 2 args")})
		}
	} else if (alEqual(rname, "rt_b_map_has") ||
		alEqual(rname, "rt_b_map_has_sym_raw") ||
		alEqual(rname, "rt_b_map_has_raw")) {
		if (xaireListLen(vals) == 2) {
			okd, dm := xaireDerefMem(nth(0, vals), dgen, mem)
			if (okd == nil) {
				return alValues(nil, dm)
			} else if (!mapp(dm)) {
				return alValues(nil, []any{alSym("trap"), "type", alCat(rname, " expects map")})
			} else {
				okc, err := xaireCheckNoDeadWl([]any{nth(1, vals)}, dgen, agen)
				if (okc == nil) {
					return alValues(nil, err)
				} else {
					okd2, dk := xaireDerefMem(nth(1, vals), dgen, mem)
					if (okd2 == nil) {
						return alValues(nil, dk)
					} else {
						return alValues(true, []any{func() any { if alHas(dm, xaireMapKey(dk, mem)) { return true }; return nil }()})
					}
				}
			}
		} else {
			return alValues(nil, []any{alSym("trap"), "arity", alCat(rname, " expects 2 args")})
		}
	} else if (alEqual(rname, "rt_b_map_put") || alEqual(rname, "rt_fbip_map_put")) {
		if (xaireListLen(vals) == 3) {
			okd, dm := xaireDerefMem(nth(0, vals), dgen, mem)
			if (okd == nil) {
				return alValues(nil, dm)
			} else {
				okc, err := xaireCheckNoDeadWl([]any{nth(1, vals)}, dgen, agen)
				if (okc == nil) {
					return alValues(nil, err)
				} else {
					okd2, dk := xaireDerefMem(nth(1, vals), dgen, mem)
					if (okd2 == nil) {
						return alValues(nil, dk)
					} else if (!mapp(dm)) {
						return alValues(nil, []any{alSym("trap"), "type", alCat(rname, " expects map")})
					} else {
						return alValues(true, []any{xaireWrapArena(xaireMapPutKey(dm, dk, nth(2, vals), mem), astk)})
					}
				}
			}
		} else {
			return alValues(nil, []any{alSym("trap"), "arity", alCat(rname, " expects 3 args")})
		}
	} else if alEqual(rname, "rt_fbip_reverse") {
		if ((xaireListLen(vals) < 1) || (xaireListLen(vals) > 2)) {
			return alValues(nil, []any{alSym("trap"), "arity", "rt_fbip_reverse expects 1 or 2 args"})
		} else {
			tail := func() any { if (xaireListLen(vals) >= 2) { return nth(1, vals) }; return nil }()
			okr, revl := xaireRevAppendDeref(nth(0, vals), tail, dgen, mem)
			if (okr == nil) {
				return alValues(nil, revl)
			} else {
				return alValues(true, []any{xaireWrapArena(revl, astk)})
			}
		}
	} else if alEqual(rname, "rt_slice_chk") {
		if (xaireListLen(vals) == 3) {
			oks, rinfo := xaireCheckStrRange(nth(0, vals), nth(1, vals), nth(2, vals), dgen, rname)
			if (oks == nil) {
				return alValues(nil, rinfo)
			} else {
				return alValues(true, []any{nil})
			}
		} else {
			return alValues(nil, []any{alSym("trap"), "arity", "rt_slice_chk expects 3 args"})
		}
	} else if alEqual(rname, "rt_str_range_to_str") {
		if (xaireListLen(vals) == 3) {
			oks, rinfo := xaireCheckStrRange(nth(0, vals), nth(1, vals), nth(2, vals), dgen, rname)
			if (oks == nil) {
				return alValues(nil, rinfo)
			} else {
				return alValues(true, []any{xaireWrapArena(alSub(nth(0, rinfo), nth(1, rinfo), nth(2, rinfo)), astk)})
			}
		} else {
			return alValues(nil, []any{alSym("trap"), "arity", "rt_str_range_to_str expects 3 args"})
		}
	} else if alEqual(rname, "rt_str_range_to_sym") {
		if (xaireListLen(vals) == 3) {
			oks, rinfo := xaireCheckStrRange(nth(0, vals), nth(1, vals), nth(2, vals), dgen, rname)
			if (oks == nil) {
				return alValues(nil, rinfo)
			} else {
				return alValues(true, []any{alSym(alSub(nth(0, rinfo), nth(1, rinfo), nth(2, rinfo)))})
			}
		} else {
			return alValues(nil, []any{alSym("trap"), "arity", "rt_str_range_to_sym expects 3 args"})
		}
	} else if alEqual(rname, "rt_map_get_str_range") {
		if (xaireListLen(vals) == 4) {
			okm, dm := xaireDerefMem(nth(0, vals), dgen, mem)
			if (okm == nil) {
				return alValues(nil, dm)
			} else if (!mapp(dm)) {
				return alValues(nil, []any{alSym("trap"), "type", "rt_map_get_str_range expects map"})
			} else {
				oks, rinfo := xaireCheckStrRange(nth(1, vals), nth(2, vals), nth(3, vals), dgen, rname)
				if (oks == nil) {
					return alValues(nil, rinfo)
				} else {
					return alValues(true, []any{xaireMkvVal(alGet(dm, alSub(nth(0, rinfo), nth(1, rinfo), nth(2, rinfo))))})
				}
			}
		} else {
			return alValues(nil, []any{alSym("trap"), "arity", "rt_map_get_str_range expects 4 args"})
		}
	} else if alEqual(rname, "rt_str_range_eq") {
		if (xaireListLen(vals) == 4) {
			oks, rinfo := xaireCheckStrRange(nth(0, vals), nth(1, vals), nth(2, vals), dgen, rname)
			if (oks == nil) {
				return alValues(nil, rinfo)
			} else {
				ok4, d4 := xaireDeref(nth(3, vals), dgen)
				if (ok4 == nil) {
					return alValues(nil, d4)
				} else if (stringp(d4) || alTruthy(slicep(d4))) {
					s4 := func() any { if alTruthy(slicep(d4)) { return sliceToString(d4) }; return d4 }()
					return alValues(true, []any{func() any { if alEqual(alSub(nth(0, rinfo), nth(1, rinfo), nth(2, rinfo)), s4) { return true }; return nil }()})
				} else {
					return alValues(true, []any{nil})
				}
			}
		} else {
			return alValues(nil, []any{alSym("trap"), "arity", "rt_str_range_eq expects 4 args"})
		}
	} else if alEqual(rname, "rt_b_put") {
		if (xaireListLen(vals) == 3) {
			okd, coll := xaireDerefMem(nth(0, vals), dgen, mem)
			if (okd == nil) {
				return alValues(nil, coll)
			} else if mapp(coll) {
				okc, err := xaireCheckNoDeadWl([]any{nth(1, vals)}, dgen, agen)
				if (okc == nil) {
					return alValues(nil, err)
				} else {
					ok2, dk := xaireDerefMem(nth(1, vals), dgen, mem)
					if (ok2 == nil) {
						return alValues(nil, dk)
					} else {
						return alValues(true, []any{xaireWrapArena(xaireMapPutKey(coll, dk, nth(2, vals), mem), astk)})
					}
				}
			} else if vecp(coll) {
				oki, idx := xaireResolveIdx(nth(1, vals), alLen(coll), "rt_b_put")
				if (oki == nil) {
					return alValues(nil, idx)
				} else {
					return alValues(true, []any{xaireWrapArena(vecSet(coll, idx, nth(2, vals)), astk)})
				}
			} else if (i64Vecp(coll) || f64Vecp(coll) || f32Vecp(coll) || i32Vecp(coll) || u8Vecp(coll)) {
				return xaireCallPackedRt(rname, alCons(3, put), vals, st)
			} else {
				return alValues(nil, []any{alSym("trap"), "type", "rt_b_put expects map or vec"})
			}
		} else {
			return alValues(nil, []any{alSym("trap"), "arity", "rt_b_put expects 3 args"})
		}
	} else {
		pspec := xairePackedRtSpec(rname)
		if (!(pspec == nil)) {
			return xaireCallPackedRt(rname, pspec, vals, st)
		} else {
			bspec := xaireByteOp(rname)
			if (bspec == nil) {
				return alValues(nil, []any{alSym("trap"), "user", alCat("unknown runtime routine: ", rname)})
			} else {
				return xaireCallByteOp(bspec, vals, st)
			}
		}
	}
}

// Checks that every element in a list is a host number.
func xaireAllNumsP(xs XaaeAnyList) bool {
	return xaireListEvery(
		func(x any) bool {
			return numberp(x)
		},
		xs,
	)
}

// Checks that every element in a list is a host string for string concatenation routines.
func xaireAllStrsP(xs XaaeAnyList) bool {
	return xaireListEvery(
		func(x any) bool {
			return stringp(x)
		},
		xs,
	)
}

// Dereferences every element of a list against `dead-gens`, trapping immediately on any dead arena object.
func xaireDerefList(xs XaaeAnyList, deadGens XaaeGenSet, acc XaaeAnyList) (bool, any) {
	if (xs == nil) {
		return true, reverse(acc)
	} else {
		ok, dv := xaireDeref(alHead(xs), deadGens)
		if (ok == nil) {
			return nil, dv
		} else {
			return xaireDerefList(alTail(xs), deadGens, alCons(dv, acc))
		}
	}
}

// Check integer index (raw i64 or val int) and support negative indexing
func xaireResolveIdx(iv any, lenN int64, opname string) any {
	idx := xaireUnwrapStrictInt(iv)
	if (idx == nil) {
		return alValues(nil, []any{alSym("trap"), "type", alCat(opname, ": index must be integer")})
	} else {
		idx1 := func() any { if (idx < 0) { return (lenN + idx) }; return idx }()
		if ((idx1 < 0) || (idx1 >= lenN)) {
			return alValues(nil, []any{
				alSym("trap"),
				"bounds",
				alCat(opname, ": index ", alCat(alStr(idx), alCat(" out of bounds [0..", alCat(alStr(lenN), ")")))),
			})
		} else {
			return alValues(true, idx1)
		}
	}
}

// Evaluate generic AIR-H arithmetic with the same integer/f64 split as native code.
func xaireEvalHNumOp(op string, a any, b any, astk XaaeArenaStack) any {
	if (f64p(a) && f64p(b) && (!(alEqual(op, "h.mod")))) {
		return alValues(true, xaireBoxedF64Binop(op, a, b, astk))
	} else if ((!numberp(a)) || (!numberp(b))) {
		return alValues(nil, []any{alSym("trap"), "type", alCat(op, ": expected integer operands")})
	} else if alEqual(op, "h.add") {
		r := (a + b)
		return alValues(true, func() any { if alTruthy(xaireFixnumP(r)) { return r }; return xaireWrapArena(r, astk) }())
	} else if alEqual(op, "h.sub") {
		r := (a - b)
		return alValues(true, func() any { if alTruthy(xaireFixnumP(r)) { return r }; return xaireWrapArena(r, astk) }())
	} else if alEqual(op, "h.mul") {
		r := (a * b)
		return alValues(true, func() any { if alTruthy(xaireFixnumP(r)) { return r }; return xaireWrapArena(r, astk) }())
	} else if alEqual(op, "h.div") {
		if (b == 0) {
			return alValues(nil, []any{alSym("trap"), "div0", "h.div division by zero"})
		} else {
			r := alDiv(a, b)
			return alValues(true, func() any { if alTruthy(xaireFixnumP(r)) { return r }; return xaireWrapArena(r, astk) }())
		}
	} else if alEqual(op, "h.mod") {
		if (b == 0) {
			return alValues(nil, []any{alSym("trap"), "div0", "h.mod division by zero"})
		} else {
			r := alMod(a, b)
			return alValues(true, func() any { if alTruthy(xaireFixnumP(r)) { return r }; return xaireWrapArena(r, astk) }())
		}
	} else {
		return alValues(nil, []any{alSym("trap"), "user", alCat("unknown h num op ", op)})
	}
}

// Evaluates 61-bit wrapping fixnum arithmetic and bitwise/shift-mod-64 ops (`h.fx.*`), trapping on non-fixnums or div0.
func xaireEvalHFxOp(op string, a any, b any) any {
	if ((!alTruthy(xaireFixnumP(a))) || (!alTruthy(xaireFixnumP(b)))) {
		return alValues(nil, []any{alSym("trap"), "type", alCat(op, ": expected fixnum operands")})
	} else if alEqual(op, "h.fx.add") {
		return alValues(true, xaireFxWrap((a + b)))
	} else if alEqual(op, "h.fx.sub") {
		return alValues(true, xaireFxWrap((a - b)))
	} else if alEqual(op, "h.fx.mul") {
		return alValues(true, xaireFxWrap((a * b)))
	} else if alEqual(op, "h.fx.div") {
		if (b == 0) {
			return alValues(nil, []any{alSym("trap"), "div0", "h.fx.div division by zero"})
		} else {
			return alValues(true, xaireFxWrap(alDiv(a, b)))
		}
	} else if alEqual(op, "h.fx.mod") {
		if (b == 0) {
			return alValues(nil, []any{alSym("trap"), "div0", "h.fx.mod division by zero"})
		} else {
			return alValues(true, xaireFxWrap(alMod(a, b)))
		}
	} else if alEqual(op, "h.fx.and") {
		return alValues(true, (a & b))
	} else if alEqual(op, "h.fx.or") {
		return alValues(true, (a | b))
	} else if alEqual(op, "h.fx.xor") {
		return alValues(true, (a ^ b))
	} else if alEqual(op, "h.fx.shl") {
		return alValues(true, alWrap(alShl(a, (b & 63))))
	} else if alEqual(op, "h.fx.shr") {
		return alValues(true, alShr(a, (b & 63)))
	} else {
		return alValues(nil, []any{alSym("trap"), "user", alCat("unknown h.fx op ", op)})
	}
}

// Evaluate AIR-H identity, deep equality, and fixnum or generic numeric comparisons.
func xaireEvalHCmp(op string, a any, b any, deadGens XaaeGenSet, mem XaaeMemMap) any {
	if alEqual(op, "h.eq") {
		res := func() any {
			if (alTruthy(xaireTagHeadP(a, alSym("xaire-href"))) &&
				alTruthy(xaireTagHeadP(b, alSym("xaire-href")))) {
				return ((nth(1, a) == nth(1, b)) && (nth(2, a) == nth(2, b)))
			} else {
				return alEq(a, b)
			}
		}()
		return alValues(true, xaireMkB1(res))
	} else if alEqual(op, "h.ne") {
		res := func() any {
			if (alTruthy(xaireTagHeadP(a, alSym("xaire-href"))) &&
				alTruthy(xaireTagHeadP(b, alSym("xaire-href")))) {
				return ((nth(1, a) == nth(1, b)) && (nth(2, a) == nth(2, b)))
			} else {
				return alEq(a, b)
			}
		}()
		return alValues(true, xaireMkB1((!alTruthy(res))))
	} else if alEqual(op, "h.equal") {
		oke, eqr := xaireDeepEqualWl([]any{alCons(a, b)}, deadGens, mem)
		if (oke == nil) {
			return alValues(nil, eqr)
		} else {
			return alValues(true, xaireMkB1(eqr))
		}
	} else if (alEqual(op, "h.fx.eq") ||
		alEqual(op, "h.fx.lt") ||
		alEqual(op, "h.fx.le") ||
		alEqual(op, "h.fx.gt") ||
		alEqual(op, "h.fx.ge")) {
		if ((!alTruthy(xaireFixnumP(a))) || (!alTruthy(xaireFixnumP(b)))) {
			return alValues(nil, []any{alSym("trap"), "type", alCat(op, ": expected fixnum operands")})
		} else {
			return alValues(true, xaireMkB1(
				func() any {
					if alEqual(op, "h.fx.eq") {
						return (a == b)
					} else if alEqual(op, "h.fx.lt") {
						return (a < b)
					} else if alEqual(op, "h.fx.le") {
						return (a <= b)
					} else if alEqual(op, "h.fx.gt") {
						return (a > b)
					} else if alEqual(op, "h.fx.ge") {
						return (a >= b)
					} else {
						return nil
					}
				}(),
			))
		}
	} else {
		oka, aa := xaireDerefMem(a, deadGens, mem)
		okb, bb := xaireDerefMem(b, deadGens, mem)
		if (oka == nil) {
			return alValues(nil, aa)
		} else if (okb == nil) {
			return alValues(nil, bb)
		} else if (numberp(aa) && numberp(bb)) {
			return alValues(true, xaireMkB1(
				func() any {
					if alEqual(op, "h.num.eq") {
						return (aa == bb)
					} else if alEqual(op, "h.lt") {
						return (aa < bb)
					} else if alEqual(op, "h.le") {
						return (aa <= bb)
					} else if alEqual(op, "h.gt") {
						return (aa > bb)
					} else if alEqual(op, "h.ge") {
						return (aa >= bb)
					} else {
						return nil
					}
				}(),
			))
		} else if ((alEqual(op, "h.num.eq") || alEqual(op, "h.lt") || alEqual(op, "h.gt")) &&
			f64p(aa) &&
			f64p(bb)) {
			return alValues(true, xaireMkB1(xaireBoxedF64Cmp(op, aa, bb)))
		} else {
			return alValues(nil, []any{alSym("trap"), "type", alCat(op, ": expected integer operands")})
		}
	}
}

// Evaluates width-masked AIR-L binary integer ops, including `l.sdiv`/`l.srem` INT64_MIN/-1
// edge cases, 128-bit high-half multiplies (`l.mulh`/`l.umulh`), and `l.rotr32`.
func xaireEvalLInt2(op string, a any, b any, w int64) any {
	if alEqual(op, "l.add") {
		return alValues(true, xaireMkIntTyped(
			(a + b),
			func() any { if (w == 64) { return "i64" }; return alCat("i", alStr(w)) }(),
		))
	} else if alEqual(op, "l.sub") {
		return alValues(true, xaireMkIntTyped(
			(a - b),
			func() any { if (w == 64) { return "i64" }; return alCat("i", alStr(w)) }(),
		))
	} else if alEqual(op, "l.mul") {
		return alValues(true, xaireMkIntTyped(
			(a * b),
			func() any { if (w == 64) { return "i64" }; return alCat("i", alStr(w)) }(),
		))
	} else if alEqual(op, "l.and") {
		return alValues(true, xaireMkIntTyped(
			xaireU64And(a, b),
			func() any { if (w == 64) { return "i64" }; return alCat("i", alStr(w)) }(),
		))
	} else if alEqual(op, "l.or") {
		return alValues(true, xaireMkIntTyped(
			xaireU64Or(a, b),
			func() any { if (w == 64) { return "i64" }; return alCat("i", alStr(w)) }(),
		))
	} else if alEqual(op, "l.xor") {
		return alValues(true, xaireMkIntTyped(
			xaireU64Xor(a, b),
			func() any { if (w == 64) { return "i64" }; return alCat("i", alStr(w)) }(),
		))
	} else if alEqual(op, "l.shl") {
		k := alMod(b, 64)
		res := xaireIntWrap((xaireUwrap(a, w) * xairePow2(k)), w)
		return alValues(true, xaireMkI64(res))
	} else if alEqual(op, "l.shr") {
		k := alMod(b, 64)
		res := xaireIntWrap(alDiv(xaireUwrap(a, w), xairePow2(k)), w)
		return alValues(true, xaireMkI64(res))
	} else if alEqual(op, "l.sar") {
		k := alMod(b, 64)
		res := xaireIntWrap(alDiv(xaireIntWrap(a, w), xairePow2(k)), w)
		return alValues(true, xaireMkI64(res))
	} else if alEqual(op, "l.sdiv") {
		sa := xaireIntWrap(a, w)
		sb := xaireIntWrap(b, w)
		wmin := (0 - xairePow2((w - 1)))
		if (sb == 0) {
			return alValues(nil, []any{alSym("trap"), "div0", "l.sdiv division by zero"})
		} else if ((sa == wmin) && (sb == -1)) {
			return alValues(true, xaireMkI64(wmin))
		} else {
			return alValues(true, xaireMkI64(xaireIntWrap(xaireTruncDiv(sa, sb), w)))
		}
	} else if alEqual(op, "l.srem") {
		sa := xaireIntWrap(a, w)
		sb := xaireIntWrap(b, w)
		wmin := (0 - xairePow2((w - 1)))
		if (sb == 0) {
			return alValues(nil, []any{alSym("trap"), "div0", "l.srem division by zero"})
		} else if ((sa == wmin) && (sb == -1)) {
			return alValues(true, xaireMkI64(0))
		} else {
			return alValues(true, xaireMkI64(xaireIntWrap(xaireTruncRem(sa, sb), w)))
		}
	} else if alEqual(op, "l.udiv") {
		ua := xaireUwrap(a, w)
		ub := xaireUwrap(b, w)
		if (ub == 0) {
			return alValues(nil, []any{alSym("trap"), "div0", "l.udiv division by zero"})
		} else {
			return alValues(true, xaireMkI64(xaireIntWrap(alDiv(ua, ub), w)))
		}
	} else if alEqual(op, "l.urem") {
		ua := xaireUwrap(a, w)
		ub := xaireUwrap(b, w)
		if (ub == 0) {
			return alValues(nil, []any{alSym("trap"), "div0", "l.urem division by zero"})
		} else {
			return alValues(true, xaireMkI64(xaireIntWrap(alMod(ua, ub), w)))
		}
	} else if alEqual(op, "l.mulh") {
		prod := (xaireI64Wrap(a) * xaireI64Wrap(b))
		return alValues(true, xaireMkI64(xaireI64Wrap(alDiv(prod, xaireU64Mod()))))
	} else if alEqual(op, "l.umulh") {
		prod := (xaireUwrap(a, 64) * xaireUwrap(b, 64))
		return alValues(true, xaireMkI64(xaireI64Wrap(alDiv(prod, xaireU64Mod()))))
	} else if alEqual(op, "l.rotr32") {
		return alValues(true, xaireMkI64(xaireRotr32(a, b, w)))
	} else {
		return alValues(nil, []any{alSym("trap"), "user", alCat("unknown l int2 op ", op)})
	}
}

// Maps a host boxed tag-5 value (vec, struct, map, f64, typed vecs, etc.) to its Alien heap header subtag byte.
func xaireHostTag5Subtag(dv any) any {
	if vecp(dv) {
		return 104
	} else if alTruthy(xaireTagHeadP(dv, alSym("xaire-struct"))) {
		ki := xaireKindInfo(nth(1, dv))
		if (ki == nil) {
			return 104
		} else {
			return nth(0, ki)
		}
	} else if mapp(dv) {
		return 168
	} else if f64p(dv) {
		return 216
	} else if alTruthy(slicep(dv)) {
		return 200
	} else if alTruthy(strbufp(dv)) {
		return 208
	} else if f64Vecp(dv) {
		return 56
	} else if f32Vecp(dv) {
		return 88
	} else if i64Vecp(dv) {
		return 136
	} else if i32Vecp(dv) {
		return 184
	} else if u8Vecp(dv) {
		return 248
	} else if alTruthy(pidp(dv)) {
		return 72
	} else if (alTruthy(futurep(dv)) || alTruthy(xaireTagHeadP(dv, alSym("xaire-fut")))) {
		return 176
	} else {
		return nil
	}
}

// Fast-path `l.load*` over host-represented boxed values (pairs, closures, f64, vecs, strings, maps, headers at -5).
func xaireHostLoadShortcut(op string, mty any, base any, off any, dgen XaaeGenSet) (any, any) {
	if (!(alEqual(op, "l.load") || alEqual(op, "l.load.imm") || alEqual(op, "l.load.vol"))) {
		return nil, nil
	} else {
		okd, dv := xaireDeref(base, dgen)
		if (okd == nil) {
			return alSym("err"), dv
		} else if (pairp(dv) && (!alTruthy(xaireRawP(dv))) && (!alTruthy(xaireSpecialValP(dv)))) {
			if (off == 7) {
				return true, alHead(dv)
			} else if (off == 15) {
				return true, alTail(dv)
			} else {
				return nil, nil
			}
		} else if alTruthy(xaireTagHeadP(dv, alSym("xaire-clo"))) {
			if ((off >= 36) && (alMod((off - 36), 8) == 0)) {
				idx := alDiv((off - 36), 8)
				caps := nth(2, dv)
				if ((idx >= 0) && (idx < xaireListLen(caps))) {
					return true, nth(idx, caps)
				} else {
					return nil, nil
				}
			} else {
				return nil, nil
			}
		} else if (f64p(dv) && (off == 3)) {
			return true, xaireMkF64(dv)
		} else if (vecp(dv) && (off == 3)) {
			return true, xaireMkI64(alLen(dv))
		} else if (vecp(dv) && (off >= 11) && (alMod((off - 11), 8) == 0)) {
			idx := alDiv((off - 11), 8)
			if ((idx >= 0) && (idx < alLen(dv))) {
				return true, alVecRef(dv, idx)
			} else {
				return nil, nil
			}
		} else if (i64Vecp(dv) && (off == 3)) {
			return true, xaireMkI64(alLen(dv))
		} else if (i64Vecp(dv) && alEqual(mty, "i64") && (off >= 11) && (alMod((off - 11), 8) == 0)) {
			idx := alDiv((off - 11), 8)
			if ((idx >= 0) && (idx < alLen(dv))) {
				return true, xaireMkI64(alVecRef(dv, idx))
			} else {
				return nil, nil
			}
		} else if (f64Vecp(dv) && (off == 3)) {
			return true, xaireMkI64(alLen(dv))
		} else if (f64Vecp(dv) && alEqual(mty, "f64") && (off >= 11) && (alMod((off - 11), 8) == 0)) {
			idx := alDiv((off - 11), 8)
			if ((idx >= 0) && (idx < alLen(dv))) {
				return true, xaireMkF64(alVecRef(dv, idx))
			} else {
				return nil, nil
			}
		} else if (f32Vecp(dv) && (off == 3)) {
			return true, xaireMkI64(alLen(dv))
		} else if (i32Vecp(dv) && (off == 3)) {
			return true, xaireMkI64(alLen(dv))
		} else if (u8Vecp(dv) && (off == 3)) {
			return true, xaireMkI64(alLen(dv))
		} else if (stringp(dv) && (off == 6)) {
			return true, xaireMkI64(alLen(dv))
		} else if (stringp(dv) && alEqual(mty, "i8") && (off >= 14)) {
			idx := (off - 14)
			if ((idx >= 0) && (idx < alLen(dv))) {
				return true, xaireMkIntTyped(alAt(dv, idx), "i8")
			} else if (idx == alLen(dv)) {
				return true, xaireMkIntTyped(0, "i8")
			} else {
				return nil, nil
			}
		} else if (stringp(dv) && alEqual(mty, "i64") && (off >= 14) && ((off - 14) < alLen(dv))) {
			return true, xaireMkI64(xaireStrWord(dv, (off - 14), 0, 1, 0))
		} else if (mapp(dv) && (off == 3)) {
			return true, xaireMkI64(xaireMapCount(dv))
		} else if (mapp(dv) && (off == 11)) {
			if (xaireMapCount(dv) == 0) {
				return true, nil
			} else {
				return true, []any{alSym("xaire-hamt-fallback")}
			}
		} else if (alTruthy(xaireTagHeadP(dv, alSym("xaire-hamt-fallback"))) && (off == 3)) {
			return true, xaireMkI64(4294967296)
		} else if ((alEq(dv, true) || ((!(dv == nil)) && symbolp(dv))) && alEqual(mty, "val") && (off == 5)) {
			return true, func() any { if alEq(dv, true) { return "t" }; return stringDowncase(symbolToString(dv)) }()
		} else if ((!(dv == nil)) && symbolp(dv) && (off == 13)) {
			return true, xaireMkI64(0)
		} else if (off == -5) {
			st5 := xaireHostTag5Subtag(dv)
			if (st5 == nil) {
				return nil, nil
			} else {
				totb := func() any {
					if vecp(dv) {
						return (16 + (alLen(dv) * 8))
					} else if alTruthy(xaireTagHeadP(dv, alSym("xaire-struct"))) {
						if alEqual(nth(1, dv), "vec") {
							return (16 + (xaireListLen(nth(2, dv)) * 8))
						} else {
							return ((1 + xaireListLen(nth(2, dv))) * 8)
						}
					} else {
						return 16
					}
				}()
				return true, xaireMkI64(((totb * 256) + st5))
			}
		} else {
			return nil, nil
		}
	}
}

// Fast-path indexed `l.loadx` over host vectors (scale 8, disp 11) and strings (i8, scale 1, disp 14).
func xaireHostLoadxShortcut(base any, idx any, scale any, disp any, mty any, dgen XaaeGenSet) any {
	okd, dv := xaireDeref(base, dgen)
	if (okd == nil) {
		return alValues(alSym("err"), dv)
	} else if (vecp(dv) &&
		alEqual(mty, "val") &&
		(scale == 8) &&
		(disp == 11) &&
		(idx >= 0) &&
		(idx < alLen(dv))) {
		return alValues(true, alVecRef(dv, idx))
	} else if (i64Vecp(dv) &&
		alEqual(mty, "i64") &&
		(scale == 8) &&
		(disp == 11) &&
		(idx >= 0) &&
		(idx < alLen(dv))) {
		return alValues(true, xaireMkI64(alVecRef(dv, idx)))
	} else if (f64Vecp(dv) &&
		alEqual(mty, "f64") &&
		(scale == 8) &&
		(disp == 11) &&
		(idx >= 0) &&
		(idx < alLen(dv))) {
		return alValues(true, xaireMkF64(alVecRef(dv, idx)))
	} else if (stringp(dv) &&
		alEqual(mty, "i8") &&
		(scale == 1) &&
		(disp == 14) &&
		(idx >= 0) &&
		(idx <= alLen(dv))) {
		return alValues(true, xaireMkIntTyped(func() any { if (idx < alLen(dv)) { return alAt(dv, idx) }; return 0 }(), "i8"))
	} else {
		return alValues(nil, nil)
	}
}

// Evaluates 64-bit overflow- and carry/borrow-flagging ops (`l.add.ovf`, `l.sub.ovf`, `l.mul.ovf`, `l.add.c`, `l.sub.c`).
func xaireEvalLOvf(op string, a any, b any) any {
	sa := xaireI64Wrap(a)
	sb := xaireI64Wrap(b)
	if alEqual(op, "l.add.ovf") {
		sum := (sa + sb)
		res := xaireI64Wrap(sum)
		return alValues(true, []any{xaireMkI64(res), xaireMkB1((!(sum == res)))})
	} else if alEqual(op, "l.sub.ovf") {
		diff := (sa - sb)
		res := xaireI64Wrap(diff)
		return alValues(true, []any{xaireMkI64(res), xaireMkB1((!(diff == res)))})
	} else if alEqual(op, "l.mul.ovf") {
		prod := (sa * sb)
		res := xaireI64Wrap(prod)
		return alValues(true, []any{xaireMkI64(res), xaireMkB1((!(prod == res)))})
	} else if alEqual(op, "l.add.c") {
		ua := xaireUwrap(a, 64)
		ub := xaireUwrap(b, 64)
		usum := (ua + ub)
		carry := (usum >= xaireU64Mod())
		return alValues(true, []any{xaireMkI64(xaireI64Wrap(usum)), xaireMkB1(carry)})
	} else if alEqual(op, "l.sub.c") {
		ua := xaireUwrap(a, 64)
		ub := xaireUwrap(b, 64)
		borrow := (ua < ub)
		return alValues(true, []any{xaireMkI64(xaireI64Wrap((ua - ub))), xaireMkB1(borrow)})
	} else {
		return alValues(nil, []any{alSym("trap"), "user", alCat("unknown ovf op ", op)})
	}
}

// Evaluates signed and unsigned 64-bit AIR-L integer comparisons (`l.eq`..`l.uge`) returning a `b1`.
func xaireEvalLCmp(op string, a any, b any) any {
	sa := xaireI64Wrap(a)
	sb := xaireI64Wrap(b)
	ua := xaireUwrap(a, 64)
	ub := xaireUwrap(b, 64)
	return xaireMkB1(
		func() any {
			if alEqual(op, "l.eq") {
				return (ua == ub)
			} else if alEqual(op, "l.ne") {
				return (!(ua == ub))
			} else if alEqual(op, "l.lt") {
				return (sa < sb)
			} else if alEqual(op, "l.le") {
				return (sa <= sb)
			} else if alEqual(op, "l.gt") {
				return (sa > sb)
			} else if alEqual(op, "l.ge") {
				return (sa >= sb)
			} else if alEqual(op, "l.ult") {
				return (ua < ub)
			} else if alEqual(op, "l.ule") {
				return (ua <= ub)
			} else if alEqual(op, "l.ugt") {
				return (ua > ub)
			} else if alEqual(op, "l.uge") {
				return (ua >= ub)
			} else {
				return nil
			}
		}(),
	)
}

// Evaluates AIR-L scalar IEEE-754 f64/f32 arithmetic, sqrt, exact FMA, and float/int conversions with INT64_MIN sentinel.
func xaireEvalLFloat(op string, args XaaeAnyList, d0ty any) any {
	isF32 := alEqual(d0ty, "f32")
	if alEqual(op, "l.fadd") {
		if (xaireListLen(args) < 2) {
			return alValues(nil, []any{alSym("trap"), "arity", "l.fadd expects 2 args"})
		} else {
			ok1, a := xaireReqF64(nth(0, args), op)
			if (ok1 == nil) {
				return alValues(nil, a)
			} else {
				ok2, b := xaireReqF64(nth(1, args), op)
				if (ok2 == nil) {
					return alValues(nil, b)
				} else {
					r := (a + b)
					return alValues(true, xaireMkF64(func() any { if alTruthy(isF32) { return xaireRoundF32(r) }; return r }()))
				}
			}
		}
	} else if alEqual(op, "l.fsub") {
		if (xaireListLen(args) < 2) {
			return alValues(nil, []any{alSym("trap"), "arity", "l.fsub expects 2 args"})
		} else {
			ok1, a := xaireReqF64(nth(0, args), op)
			if (ok1 == nil) {
				return alValues(nil, a)
			} else {
				ok2, b := xaireReqF64(nth(1, args), op)
				if (ok2 == nil) {
					return alValues(nil, b)
				} else {
					r := (a - b)
					return alValues(true, xaireMkF64(func() any { if alTruthy(isF32) { return xaireRoundF32(r) }; return r }()))
				}
			}
		}
	} else if alEqual(op, "l.fmul") {
		if (xaireListLen(args) < 2) {
			return alValues(nil, []any{alSym("trap"), "arity", "l.fmul expects 2 args"})
		} else {
			ok1, a := xaireReqF64(nth(0, args), op)
			if (ok1 == nil) {
				return alValues(nil, a)
			} else {
				ok2, b := xaireReqF64(nth(1, args), op)
				if (ok2 == nil) {
					return alValues(nil, b)
				} else {
					r := (a * b)
					return alValues(true, xaireMkF64(func() any { if alTruthy(isF32) { return xaireRoundF32(r) }; return r }()))
				}
			}
		}
	} else if alEqual(op, "l.fdiv") {
		if (xaireListLen(args) < 2) {
			return alValues(nil, []any{alSym("trap"), "arity", "l.fdiv expects 2 args"})
		} else {
			ok1, a := xaireReqF64(nth(0, args), op)
			if (ok1 == nil) {
				return alValues(nil, a)
			} else {
				ok2, b := xaireReqF64(nth(1, args), op)
				if (ok2 == nil) {
					return alValues(nil, b)
				} else {
					r := (a / b)
					return alValues(true, xaireMkF64(func() any { if alTruthy(isF32) { return xaireRoundF32(r) }; return r }()))
				}
			}
		}
	} else if alEqual(op, "l.fsqrt") {
		if (xaireListLen(args) < 1) {
			return alValues(nil, []any{alSym("trap"), "arity", "l.fsqrt expects 1 arg"})
		} else {
			ok1, a := xaireReqF64(nth(0, args), op)
			if (ok1 == nil) {
				return alValues(nil, a)
			} else {
				r := f64sqrt(a)
				return alValues(true, xaireMkF64(func() any { if alTruthy(isF32) { return xaireRoundF32(r) }; return r }()))
			}
		}
	} else if alEqual(op, "l.fma") {
		if (xaireListLen(args) < 3) {
			return alValues(nil, []any{alSym("trap"), "arity", "l.fma expects 3 args"})
		} else {
			ok1, a := xaireReqF64(nth(0, args), op)
			if (ok1 == nil) {
				return alValues(nil, a)
			} else {
				ok2, b := xaireReqF64(nth(1, args), op)
				if (ok2 == nil) {
					return alValues(nil, b)
				} else {
					ok3, c := xaireReqF64(nth(2, args), op)
					if (ok3 == nil) {
						return alValues(nil, c)
					} else {
						r := func() any { if alTruthy(isF32) { return xaireF32Fma(a, b, c) }; return xaireF64Fma(a, b, c) }()
						return alValues(true, xaireMkF64(r))
					}
				}
			}
		}
	} else if alEqual(op, "l.cvt.i64.f64") {
		if (xaireListLen(args) < 1) {
			return alValues(nil, []any{alSym("trap"), "arity", "l.cvt.i64.f64 expects 1 arg"})
		} else {
			ok1, a := xaireReqF64(nth(0, args), op)
			if (ok1 == nil) {
				return alValues(nil, a)
			} else {
				return alValues(true, xaireMkI64(xaireCvtF64ToI64(a)))
			}
		}
	} else if alEqual(op, "l.cvt.f64.i64") {
		if (xaireListLen(args) < 1) {
			return alValues(nil, []any{alSym("trap"), "arity", "l.cvt.f64.i64 expects 1 arg"})
		} else {
			ok1, a := xaireReqInt(nth(0, args), op)
			if (ok1 == nil) {
				return alValues(nil, a)
			} else {
				return alValues(true, xaireMkF64(f64(xaireI64Wrap(a))))
			}
		}
	} else if alEqual(op, "l.cvt.f32.f64") {
		if (xaireListLen(args) < 1) {
			return alValues(nil, []any{alSym("trap"), "arity", "l.cvt.f32.f64 expects 1 arg"})
		} else {
			ok1, a := xaireReqF64(nth(0, args), op)
			if (ok1 == nil) {
				return alValues(nil, a)
			} else {
				return alValues(true, xaireMkF64(xaireRoundF32(a)))
			}
		}
	} else if alEqual(op, "l.cvt.f64.f32") {
		if (xaireListLen(args) < 1) {
			return alValues(nil, []any{alSym("trap"), "arity", "l.cvt.f64.f32 expects 1 arg"})
		} else {
			ok1, a := xaireReqF64(nth(0, args), op)
			if (ok1 == nil) {
				return alValues(nil, a)
			} else {
				return alValues(true, xaireMkF64(a))
			}
		}
	} else {
		return alValues(nil, []any{alSym("trap"), "user", alCat("unknown float op ", op)})
	}
}

// SIMD helpers (float lanes stored as raw bits u64/u32)
// Decodes a raw binary32 or binary64 SIMD lane bit pattern into a host f64.
func xaireSimdLaneToF64(ety string, bits any) float64 {
	if alEqual(ety, "f32") {
		return xaireBits32ToF64(bits)
	} else {
		return xaireBitsToF64(bits)
	}
}

// Encodes a host f64 into a raw binary32 or binary64 SIMD lane bit pattern.
func xaireSimdF64ToLane(ety string, fv float64) any {
	if alEqual(ety, "f32") {
		return xaireF64ToBits32(fv)
	} else {
		return xaireF64ToBits(fv)
	}
}

// Computes single-lane SIMD addition with binary32/binary64 float rounding or width-masked integer wrap.
func xaireSimdLaneAdd(ety string, a any, b any) any {
	if (alEqual(ety, "f64") || alEqual(ety, "f32")) {
		fa := xaireSimdLaneToF64(ety, a)
		fb := xaireSimdLaneToF64(ety, b)
		return xaireSimdF64ToLane(
			ety,
			func() any {
				r := (fa + fb)
				if alEqual(ety, "f32") {
					return xaireRoundF32(r)
				} else {
					return r
				}
			}(),
		)
	} else {
		return xaireIntWrap((a + b), xaireTypeBits(ety))
	}
}

// Computes single-lane SIMD multiplication with binary32/binary64 float rounding or width-masked integer wrap.
func xaireSimdLaneMul(ety string, a any, b any) any {
	if (alEqual(ety, "f64") || alEqual(ety, "f32")) {
		fa := xaireSimdLaneToF64(ety, a)
		fb := xaireSimdLaneToF64(ety, b)
		return xaireSimdF64ToLane(
			ety,
			func() any {
				r := (fa * fb)
				if alEqual(ety, "f32") {
					return xaireRoundF32(r)
				} else {
					return r
				}
			}(),
		)
	} else {
		return xaireIntWrap((a * b), xaireTypeBits(ety))
	}
}

// Computes single-lane SIMD fused multiply-add using exact single-rounding FMA for floats or wrapped int math.
func xaireSimdLaneFma(ety string, a any, b any, c any) any {
	if (alEqual(ety, "f64") || alEqual(ety, "f32")) {
		fa := xaireSimdLaneToF64(ety, a)
		fb := xaireSimdLaneToF64(ety, b)
		fc := xaireSimdLaneToF64(ety, c)
		return xaireSimdF64ToLane(
			ety,
			func() any { if alEqual(ety, "f32") { return xaireF32Fma(fa, fb, fc) }; return xaireF64Fma(fa, fb, fc) }(),
		)
	} else {
		return xaireIntWrap(((a * b) + c), xaireTypeBits(ety))
	}
}

// Computes single-lane SIMD equality mask (all-ones bitmask on equal non-NaN lanes, 0 otherwise).
func xaireSimdLaneCmpeq(ety string, a any, b any) any {
	if (alEqual(ety, "f64") || alEqual(ety, "f32")) {
		fa := xaireSimdLaneToF64(ety, a)
		fb := xaireSimdLaneToF64(ety, b)
		eqp := ((fa == fa) && (fb == fb) && (fa == fb))
		if alTruthy(eqp) {
			if alEqual(ety, "f32") {
				return 4294967295
			} else {
				return alBigInt("18446744073709551615")
			}
		} else {
			return 0
		}
	} else if (a == b) {
		return -1
	} else {
		return 0
	}
}

// Applies a binary lane op (`v.add`, `v.mul`, `v.cmpeq`) pairwise across two SIMD lane lists.
func xaireSimdMap2(op string, ety string, xs XaaeAnyList, ys XaaeAnyList, acc XaaeAnyList) XaaeAnyList {
	if ((xs == nil) || (ys == nil)) {
		return reverse(acc)
	} else {
		a := alHead(xs)
		b := alHead(ys)
		r := func() any {
			if alEqual(op, "v.add") {
				return xaireSimdLaneAdd(ety, a, b)
			} else if alEqual(op, "v.mul") {
				return xaireSimdLaneMul(ety, a, b)
			} else {
				return xaireSimdLaneCmpeq(ety, a, b)
			}
		}()
		return xaireSimdMap2(op, ety, alTail(xs), alTail(ys), alCons(r, acc))
	}
}

// Applies `v.or` lane-wise: integer lanes OR their width-wrapped bits, float lanes OR their raw bit patterns.
func xaireSimdOrLoop(ety any, xs any, ys any, acc any) any {
	if ((xs == nil) || (ys == nil)) {
		return reverse(acc)
	} else {
		r := func() any {
			if (alEqual(ety, "f64") || alEqual(ety, "f32")) {
				return xaireU64Or(alHead(xs), alHead(ys))
			} else {
				w := xaireTypeBits(ety)
				return xaireIntWrap(xaireU64Or(xaireUwrap(alHead(xs), w), xaireUwrap(alHead(ys), w)), w)
			}
		}()
		return xaireSimdOrLoop(ety, alTail(xs), alTail(ys), alCons(r, acc))
	}
}

// Widens the n low lanes for `v.widen`: f32 bit patterns to f64 bit patterns, i32 lanes (already sign-wrapped) to i64.
func xaireSimdWidenLoop(sety any, dety any, xs any, n any, acc any) any {
	if ((n <= 0) || (xs == nil)) {
		return reverse(acc)
	} else {
		return xaireSimdWidenLoop(
			sety,
			dety,
			alTail(xs),
			(n - 1),
			alCons(func() any { if alEqual(dety, "f64") { return xaireSimdF64ToLane("f64", xaireSimdLaneToF64(sety, alHead(xs))) }; return alHead(xs) }(), acc),
		)
	}
}

// Drops the first k lanes of a lane list.
func xaireSimdDrop(xs any, k any) any {
	if ((k <= 0) || (xs == nil)) {
		return xs
	} else {
		return xaireSimdDrop(alTail(xs), (k - 1))
	}
}

// Takes the first n lanes of a lane list.
func xaireSimdTake(xs any, n any, acc any) any {
	if ((n <= 0) || (xs == nil)) {
		return reverse(acc)
	} else {
		return xaireSimdTake(alTail(xs), (n - 1), alCons(alHead(xs), acc))
	}
}

// Applies `xaire-simd-lane-fma` element-wise across three SIMD lane lists for `v.fma`.
func xaireSimdMap3(ety string, xs XaaeAnyList, ys XaaeAnyList, zs XaaeAnyList, acc XaaeAnyList) XaaeAnyList {
	if ((xs == nil) || (ys == nil) || (zs == nil)) {
		return reverse(acc)
	} else {
		return xaireSimdMap3(
			ety,
			alTail(xs),
			alTail(ys),
			alTail(zs),
			alCons(xaireSimdLaneFma(ety, alHead(xs), alHead(ys), alHead(zs)), acc),
		)
	}
}

// Builds a lane list of length n filled with a single broadcast scalar value.
func xaireSimdBcastLoop[A any](n int64, v A, acc []A) []A {
	if (n <= 0) {
		return acc
	} else {
		return xaireSimdBcastLoop((n - 1), v, alCons(v, acc))
	}
}

// Loads n contiguous little-endian SIMD lanes from virtual memory (keeping float lanes as raw bits).
func xaireSimdLoadLoop(mem XaaeMemMap, addr any, ety string, eb int64, i int64, n int64, acc XaaeAnyList) XaaeAnyList {
	if (i >= n) {
		return reverse(acc)
	} else {
		raw := func() any {
			if alEqual(ety, "f64") {
				return xaireReadBytesLeLoop(mem, (addr + (i * eb)), 0, 8, 0)
			} else if alEqual(ety, "f32") {
				return xaireReadBytesLeLoop(mem, (addr + (i * eb)), 0, 4, 0)
			} else {
				return xaireUnwrapInt(xaireMemLoad(mem, (addr + (i * eb)), ety))
			}
		}()
		return xaireSimdLoadLoop(mem, addr, ety, eb, alWrap((i + 1)), n, alCons(raw, acc))
	}
}

// Stores SIMD lane values contiguously into virtual memory in little-endian element order.
func xaireSimdStoreLoop(mem XaaeMemMap, addr any, ety string, eb int64, elems XaaeAnyList, i int64) XaaeMemMap {
	if (elems == nil) {
		return mem
	} else {
		nm := func() any {
			if alEqual(ety, "f64") {
				return xaireWriteBytesLeLoop(mem, (addr + (i * eb)), alHead(elems), 0, 8)
			} else if alEqual(ety, "f32") {
				return xaireWriteBytesLeLoop(mem, (addr + (i * eb)), alHead(elems), 0, 4)
			} else {
				return xaireMemStore(mem, (addr + (i * eb)), ety, xaireMkI64(alHead(elems)))
			}
		}()
		return xaireSimdStoreLoop(nm, addr, ety, eb, alTail(elems), alWrap((i + 1)))
	}
}

// Packs the sign/MSB bit of each SIMD lane into an integer bitmask for `v.movemask`.
func xaireSimdMovemaskLoop(ety string, elems XaaeAnyList, bit any, acc any) any {
	if (elems == nil) {
		return acc
	} else {
		el := alHead(elems)
		msb := func() any {
			if alEqual(ety, "f64") {
				return (xaireUwrap(el, 64) >= xaireI64Half())
			} else if alEqual(ety, "f32") {
				return (xaireUwrap(el, 32) >= 2147483648)
			} else {
				return (xaireIntWrap(el, xaireTypeBits(ety)) < 0)
			}
		}()
		return xaireSimdMovemaskLoop(
			ety,
			alTail(elems),
			(bit * 2),
			func() any { if alTruthy(msb) { return (acc + bit) }; return acc }(),
		)
	}
}

// Verifies that a SIMD vector value matches an optional explicit `(vec ETY LANES)` type operand.
func xaireSimdVecMatchesMtyP(v0 XaaeAnyList, mty any) bool {
	return ((mty == nil) ||
		(pairp(mty) &&
			alEq(alHead(mty), alSym("vec")) &&
			alEqual(nth(1, mty), nth(1, v0)) &&
			(nth(2, mty) == xaireListLen(nth(2, v0)))))
}

// Checks whether a horizontal `v.reduce` reduction operator is valid for integer or float lanes.
func xaireSimdReduceOpOkP(rop string, isFl bool) bool {
	if (alEqual(rop, "add") || alEqual(rop, "mul") || alEqual(rop, "min") || alEqual(rop, "max")) {
		return true
	} else if (alEqual(rop, "and") || alEqual(rop, "or") || alEqual(rop, "xor")) {
		return (!alTruthy(isFl))
	} else {
		return nil
	}
}

// Horizontally reduces SIMD lanes via add, mul, min, max, and, or, or xor for `v.reduce`.
func xaireSimdReduceLoop(rop string, ety string, elems XaaeAnyList, acc any) any {
	if (elems == nil) {
		return acc
	} else {
		raw := alHead(elems)
		isFl := (alEqual(ety, "f64") || alEqual(ety, "f32"))
		x := func() any { if alTruthy(isFl) { return xaireSimdLaneToF64(ety, raw) }; return raw }()
		nxt := func() any {
			if alEqual(rop, "mul") {
				if alTruthy(isFl) {
					r := (acc * x)
					if alEqual(ety, "f32") {
						return xaireRoundF32(r)
					} else {
						return r
					}
				} else {
					return xaireIntWrap((acc * x), xaireTypeBits(ety))
				}
			} else if alEqual(rop, "min") {
				if alTruthy(isFl) {
					if (x < acc) {
						return x
					} else {
						return acc
					}
				} else if (x < acc) {
					return x
				} else {
					return acc
				}
			} else if alEqual(rop, "max") {
				if alTruthy(isFl) {
					if (x > acc) {
						return x
					} else {
						return acc
					}
				} else if (x > acc) {
					return x
				} else {
					return acc
				}
			} else if alEqual(rop, "and") {
				return xaireIntWrap(xaireU64And(acc, x), xaireTypeBits(ety))
			} else if alEqual(rop, "or") {
				return xaireIntWrap(xaireU64Or(acc, x), xaireTypeBits(ety))
			} else if alEqual(rop, "xor") {
				return xaireIntWrap(xaireU64Xor(acc, x), xaireTypeBits(ety))
			} else {
				if alTruthy(isFl) {
					r := (acc + x)
					if alEqual(ety, "f32") {
						return xaireRoundF32(r)
					} else {
						return r
					}
				} else {
					return xaireIntWrap((acc + x), xaireTypeBits(ety))
				}
			}
		}()
		return xaireSimdReduceLoop(rop, ety, alTail(elems), nxt)
	}
}

// Models baseline x86-64 ISA capabilities reported by `l.cpu.has` (avx2, fma, sse2, sse4.2, lzcnt, tzcnt, popcnt, bmi1/2).
func xaireCpuHasP(feat string) bool {
	f := stringDowncase(feat)
	return (alEqual(f, "avx2") ||
		alEqual(f, "fma") ||
		alEqual(f, "sse2") ||
		alEqual(f, "sse4.2") ||
		alEqual(f, "lzcnt") ||
		alEqual(f, "tzcnt") ||
		alEqual(f, "popcnt") ||
		alEqual(f, "bmi1") ||
		alEqual(f, "bmi2"))
}

// Separates an optional leading `imm-type` operand from the remaining instruction operands.
func xaireExtractMtyAndRest(args XaaeAnyList, defaultTy any) struct{ Head any; Tail XaaeAnyList } {
	if (pairp(args) && alEq(alHead(alHead(args)), alSym("imm-type"))) {
		return alCons(nth(1, alHead(args)), alTail(args))
	} else {
		return alCons(defaultTy, args)
	}
}

// Performs width- and representation-exact equality comparison for atomic `l.cas` (bitwise for floats, width-masked for ints).
func xaireCasEqP(mty any, cur any, expv any) bool {
	if alEqual(mty, "val") {
		if (alTruthy(xaireTagHeadP(cur, alSym("xaire-href"))) &&
			alTruthy(xaireTagHeadP(expv, alSym("xaire-href")))) {
			return ((nth(1, cur) == nth(1, expv)) && (nth(2, cur) == nth(2, expv)))
		} else {
			return alEq(cur, expv)
		}
	} else if alEqual(mty, "f64") {
		fc := xaireUnwrapF64(cur)
		fe := xaireUnwrapF64(expv)
		return (f64p(fc) && f64p(fe) && (xaireF64ToBits(fc) == xaireF64ToBits(fe)))
	} else if alEqual(mty, "f32") {
		fc := xaireUnwrapF64(cur)
		fe := xaireUnwrapF64(expv)
		return (f64p(fc) && f64p(fe) && (xaireF64ToBits32(fc) == xaireF64ToBits32(fe)))
	} else if alEqual(mty, "b1") {
		return alEqual(xaireB1TrueP(cur), xaireB1TrueP(expv))
	} else {
		w := xaireTypeBits(mty)
		ic := xaireUnwrapInt(cur)
		ie := xaireUnwrapInt(expv)
		return (numberp(ic) && numberp(ie) && (xaireUwrap(ic, w) == xaireUwrap(ie, w)))
	}
}

// Executes AIR-L memory, heap allocation, tagging, atomic RMW/alignment, memcpy/memset (fuel-charged), and TC slot ops.
func xaireEvalLMem(inst XaaeAnyList, st XaaeState) any {
	op := nth(2, inst)
	args := nth(3, inst)
	dsts := nth(1, inst)
	facts := nth(4, inst)
	d0ty := func() any { if pairp(dsts) { return nth(1, alHead(dsts)) }; return "i64" }()
	fn := xaireStFn(st)
	blk := xaireStBlk(st)
	pc := xaireStPc(st)
	env := xaireStEnv(st)
	vt := nth(6, fn)
	dgen := xaireStDgen(st)
	agen := xaireStAgen(st)
	asize := xaireStAsize(st)
	mem := xaireStMem(st)
	hp := xaireStHp(st)
	tc := xaireStTc(st)
	chkf := xaireStChkf(st)
	mdata := xaireStData(st)
	if (alEqual(op, "l.alloc") || alEqual(op, "l.alloc.fill")) {
		need := func() any { if alEqual(op, "l.alloc.fill") { return 3 }; return 2 }()
		if (xaireListLen(args) < need) {
			return alValues(nil, []any{alSym("trap"), "arity", alCat(op, " missing args")})
		} else {
			ok, vals := xaireEvalOps(args, env, mdata, vt)
			if (ok == nil) {
				return alValues(nil, vals)
			} else {
				ok1, sz := xaireReqInt(nth(0, vals), op)
				if (ok1 == nil) {
					return alValues(nil, sz)
				} else {
					ok2, hdr := xaireReqInt(nth(1, vals), op)
					if (ok2 == nil) {
						return alValues(nil, hdr)
					} else if (sz < 0) {
						return alValues(nil, []any{alSym("trap"), "bounds", "l.alloc negative size"})
					} else {
						asz := func() any {
							a := (alDiv((sz + 7), 8) * 8)
							if (a < 8) {
								return 8
							} else {
								return a
							}
						}()
						words := alDiv(asz, 8)
						fcost := func() any { if alEqual(op, "l.alloc.fill") { return (1 + words) }; return 1 }()
						if ((xaireStFuel(st) - fcost) < 0) {
							return alValues(nil, []any{alSym("trap"), "fuel", alCat(op, " fuel limit exhausted")})
						} else {
							base := hp
							nhp := (hp + asz)
							m1 := xaireMemStore(mem, base, "i64", xaireMkI64(hdr))
							m2 := func() any { if alEqual(op, "l.alloc.fill") { return xaireAllocFillLoop(m1, base, 8, asz, nth(2, vals)) }; return m1 }()
							agen1 := func() any { if (xaireStAstk(st) == nil) { return agen }; return xaireRecordAllocGen(agen, base, 0, asz, alHead(alHead(xaireStAstk(st)))) }()
							asize1 := alPut(asize, base, asz)
							res := xaireMkPtr(base)
							ok3, nenv := xaireBindDstsLoop(dsts, []any{res}, env, facts, chkf, dgen, m2, nth(1, fn))
							if (ok3 == nil) {
								return alValues(nil, nenv)
							} else {
								return alValues(true, xaireStWithMem(st, alWrap((pc + 1)), nenv, agen1, m2, nhp, tc, fcost, asize1))
							}
						}
					}
				}
			}
		}
	} else if alEqual(op, "l.tag") {
		if (xaireListLen(args) < 2) {
			return alValues(nil, []any{alSym("trap"), "arity", "l.tag expects 2 args"})
		} else {
			ok, vals := xaireEvalOps(args, env, mdata, vt)
			if (ok == nil) {
				return alValues(nil, vals)
			} else {
				okb, addr := xaireBaseAddr(nth(0, vals), dgen, agen)
				if (okb == nil) {
					return alValues(nil, addr)
				} else {
					tg := xaireUnwrapInt(nth(1, vals))
					if ((tg == nil) || (tg < 0) || (tg > 7)) {
						return alValues(nil, []any{alSym("trap"), "bounds", "l.tag invalid tag"})
					} else {
						ok2, nenv := xaireBindDstsLoop(dsts, []any{xaireMkHref(addr, tg)}, env, facts, chkf, dgen, mem, nth(1, fn))
						if (ok2 == nil) {
							return alValues(nil, nenv)
						} else {
							return alValues(true, xaireStWithPc(st, fn, blk, alWrap((pc + 1)), nenv))
						}
					}
				}
			}
		}
	} else if alEqual(op, "l.addr") {
		if (xaireListLen(args) < 1) {
			return alValues(nil, []any{alSym("trap"), "arity", "l.addr expects 1 arg"})
		} else {
			ok, vals := xaireEvalOps(args, env, mdata, vt)
			if (ok == nil) {
				return alValues(nil, vals)
			} else {
				v0 := nth(0, vals)
				okd, dv := xaireDeref(v0, dgen)
				if (okd == nil) {
					return alValues(nil, dv)
				} else {
					addr := func() any {
						if alTruthy(xaireTagHeadP(dv, alSym("xaire-href"))) {
							return nth(1, dv)
						} else if alTruthy(xaireTagHeadP(dv, alSym("xaire-ptr"))) {
							p := nth(1, dv)
							return (p - alMod(p, 8))
						} else if (dv == nil) {
							return 0
						} else if alTruthy(xaireFixnumP(dv)) {
							return xaireUwrap((dv * 8), 64)
						} else {
							return 0
						}
					}()
					ok2, nenv := xaireBindDstsLoop(dsts, []any{xaireMkPtr(addr)}, env, facts, chkf, dgen, mem, nth(1, fn))
					if (ok2 == nil) {
						return alValues(nil, nenv)
					} else {
						return alValues(true, xaireStWithPc(st, fn, blk, alWrap((pc + 1)), nenv))
					}
				}
			}
		}
	} else if (alEqual(op, "l.load") ||
		alEqual(op, "l.load.imm") ||
		alEqual(op, "l.load.vol") ||
		alEqual(op, "l.load.acq") ||
		alEqual(op, "l.load.sc")) {
		mr := xaireExtractMtyAndRest(args, d0ty)
		mty := alHead(mr)
		rem := alTail(mr)
		if (xaireListLen(rem) < 2) {
			return alValues(nil, []any{alSym("trap"), "arity", alCat(op, " expects base and off")})
		} else {
			ok, vals := xaireEvalOps(rem, env, mdata, vt)
			if (ok == nil) {
				return alValues(nil, vals)
			} else {
				oko, off := xaireReqInt(nth(1, vals), op)
				if (oko == nil) {
					return alValues(nil, off)
				} else {
					okh, hres := xaireHostLoadShortcut(op, mty, nth(0, vals), off, dgen)
					if alEq(okh, alSym("err")) {
						return alValues(nil, hres)
					} else if (!(okh == nil)) {
						ok2, nenv := xaireBindDstsLoop(dsts, []any{hres}, env, facts, chkf, dgen, mem, nth(1, fn))
						if (ok2 == nil) {
							return alValues(nil, nenv)
						} else {
							return alValues(true, xaireStWithPc(st, fn, blk, alWrap((pc + 1)), nenv))
						}
					} else {
						okb, baddr := xaireBaseAddr(nth(0, vals), dgen, agen)
						if (okb == nil) {
							return alValues(nil, baddr)
						} else {
							eff := (baddr + off)
							w := xaireTypeBytes(mty)
							isAtom := (alEqual(op, "l.load.acq") || alEqual(op, "l.load.sc"))
							okl, eff1 := xaireCheckAddrLive(eff, dgen, agen)
							if (okl == nil) {
								return alValues(nil, eff1)
							} else if (alTruthy(isAtom) && (!(alMod(eff, w) == 0))) {
								return alValues(nil, []any{alSym("trap"), "bounds", alCat(op, ": unaligned atomic access")})
							} else {
								res := xaireMemLoad(mem, eff, mty)
								ok2, nenv := xaireBindDstsLoop(dsts, []any{res}, env, facts, chkf, dgen, mem, nth(1, fn))
								if (ok2 == nil) {
									return alValues(nil, nenv)
								} else {
									return alValues(true, xaireStWithPc(st, fn, blk, alWrap((pc + 1)), nenv))
								}
							}
						}
					}
				}
			}
		}
	} else if (alEqual(op, "l.store") ||
		alEqual(op, "l.store.rel") ||
		alEqual(op, "l.store.sc") ||
		alEqual(op, "l.store.wb")) {
		mr := xaireExtractMtyAndRest(
			args,
			func() any { if alEqual(op, "l.store.wb") { return "val" }; return nil }(),
		)
		mty0 := alHead(mr)
		rem := alTail(mr)
		if (xaireListLen(rem) < 3) {
			return alValues(nil, []any{alSym("trap"), "arity", alCat(op, " expects base, off, val")})
		} else {
			ok, vals := xaireEvalOps(rem, env, mdata, vt)
			if (ok == nil) {
				return alValues(nil, vals)
			} else {
				mty := func() any { if (mty0 == nil) { return xaireOpValType(nth(2, rem), vt) }; return mty0 }()
				okb, baddr := xaireBaseAddr(nth(0, vals), dgen, agen)
				if (okb == nil) {
					return alValues(nil, baddr)
				} else {
					oko, off := xaireReqInt(nth(1, vals), op)
					if (oko == nil) {
						return alValues(nil, off)
					} else {
						eff := (baddr + off)
						w := xaireTypeBytes(mty)
						isAtom := (alEqual(op, "l.store.rel") || alEqual(op, "l.store.sc"))
						okl, eff1 := xaireCheckAddrLive(eff, dgen, agen)
						if (okl == nil) {
							return alValues(nil, eff1)
						} else if (alTruthy(isAtom) && (!(alMod(eff, w) == 0))) {
							return alValues(nil, []any{alSym("trap"), "bounds", alCat(op, ": unaligned atomic access")})
						} else {
							oks, nm := xaireMemStoreSafe(mem, eff, mty, nth(2, vals), op)
							if (oks == nil) {
								return alValues(nil, nm)
							} else {
								return alValues(true, xaireStWithMem(st, alWrap((pc + 1)), env, agen, nm, hp, tc, 1, asize))
							}
						}
					}
				}
			}
		}
	} else if alEqual(op, "l.loadx") {
		mr := xaireExtractMtyAndRest(args, d0ty)
		mty := alHead(mr)
		rem := alTail(mr)
		if (xaireListLen(rem) < 2) {
			return alValues(nil, []any{alSym("trap"), "arity", "l.loadx expects base and idx"})
		} else {
			ok, vals := xaireEvalOps(rem, env, mdata, vt)
			if (ok == nil) {
				return alValues(nil, vals)
			} else {
				oki, idx := xaireReqInt(nth(1, vals), op)
				if (oki == nil) {
					return alValues(nil, idx)
				} else {
					scale := func() any { if (xaireListLen(vals) >= 3) { return xaireUnwrapInt(nth(2, vals)) }; return 8 }()
					disp := func() any { if (xaireListLen(vals) >= 4) { return xaireUnwrapInt(nth(3, vals)) }; return 0 }()
					if ((scale == nil) || (disp == nil)) {
						return alValues(nil, []any{alSym("trap"), "type", "l.loadx scale/disp must be integer"})
					} else {
						okh, hres := xaireHostLoadxShortcut(nth(0, vals), idx, scale, disp, mty, dgen)
						if alEq(okh, alSym("err")) {
							return alValues(nil, hres)
						} else if (!(okh == nil)) {
							ok2, nenv := xaireBindDstsLoop(dsts, []any{hres}, env, facts, chkf, dgen, mem, nth(1, fn))
							if (ok2 == nil) {
								return alValues(nil, nenv)
							} else {
								return alValues(true, xaireStWithPc(st, fn, blk, alWrap((pc + 1)), nenv))
							}
						} else {
							okb, baddr := xaireBaseAddr(nth(0, vals), dgen, agen)
							if (okb == nil) {
								return alValues(nil, baddr)
							} else {
								eff := (baddr + ((idx * scale) + disp))
								okl, eff1 := xaireCheckAddrLive(eff, dgen, agen)
								if (okl == nil) {
									return alValues(nil, eff1)
								} else {
									res := xaireMemLoad(mem, eff, mty)
									ok2, nenv := xaireBindDstsLoop(dsts, []any{res}, env, facts, chkf, dgen, mem, nth(1, fn))
									if (ok2 == nil) {
										return alValues(nil, nenv)
									} else {
										return alValues(true, xaireStWithPc(st, fn, blk, alWrap((pc + 1)), nenv))
									}
								}
							}
						}
					}
				}
			}
		}
	} else if alEqual(op, "l.storex") {
		mr := xaireExtractMtyAndRest(args, nil)
		mty0 := alHead(mr)
		rem := alTail(mr)
		if (xaireListLen(rem) < 3) {
			return alValues(nil, []any{alSym("trap"), "arity", "l.storex expects base, idx, val"})
		} else {
			ok, vals := xaireEvalOps(rem, env, mdata, vt)
			if (ok == nil) {
				return alValues(nil, vals)
			} else {
				okb, baddr := xaireBaseAddr(nth(0, vals), dgen, agen)
				if (okb == nil) {
					return alValues(nil, baddr)
				} else {
					oki, idx := xaireReqInt(nth(1, vals), op)
					if (oki == nil) {
						return alValues(nil, idx)
					} else {
						nvals := xaireListLen(vals)
						scale := func() any { if (nvals >= 4) { return xaireUnwrapInt(nth(2, vals)) }; return 8 }()
						disp := func() any { if (nvals >= 5) { return xaireUnwrapInt(nth(3, vals)) }; return 0 }()
						sval := alHead(reverse(vals))
						mty := func() any { if (mty0 == nil) { return xaireOpValType(alHead(reverse(rem)), vt) }; return mty0 }()
						if ((scale == nil) || (disp == nil)) {
							return alValues(nil, []any{alSym("trap"), "type", "l.storex scale/disp must be integer"})
						} else {
							eff := (baddr + ((idx * scale) + disp))
							okl, eff1 := xaireCheckAddrLive(eff, dgen, agen)
							if (okl == nil) {
								return alValues(nil, eff1)
							} else {
								oks, nm := xaireMemStoreSafe(mem, eff, mty, sval, op)
								if (oks == nil) {
									return alValues(nil, nm)
								} else {
									return alValues(true, xaireStWithMem(st, alWrap((pc + 1)), env, agen, nm, hp, tc, 1, asize))
								}
							}
						}
					}
				}
			}
		}
	} else if alEqual(op, "l.cas") {
		mr := xaireExtractMtyAndRest(args, d0ty)
		mty := alHead(mr)
		rem := alTail(mr)
		if (xaireListLen(rem) < 4) {
			return alValues(nil, []any{alSym("trap"), "arity", "l.cas expects base, off, old, new"})
		} else {
			ok, vals := xaireEvalOps(rem, env, mdata, vt)
			if (ok == nil) {
				return alValues(nil, vals)
			} else {
				okb, baddr := xaireBaseAddr(nth(0, vals), dgen, agen)
				if (okb == nil) {
					return alValues(nil, baddr)
				} else {
					oko, off := xaireReqInt(nth(1, vals), op)
					if (oko == nil) {
						return alValues(nil, off)
					} else {
						eff := (baddr + off)
						w := xaireTypeBytes(mty)
						okl, eff1 := xaireCheckAddrLive(eff, dgen, agen)
						if (okl == nil) {
							return alValues(nil, eff1)
						} else if (!(alMod(eff, w) == 0)) {
							return alValues(nil, []any{alSym("trap"), "bounds", "l.cas: unaligned atomic access"})
						} else {
							cur := xaireMemLoad(mem, eff, mty)
							expv := nth(2, vals)
							newv := nth(3, vals)
							eqp := xaireCasEqP(mty, cur, expv)
							oks, nm := func() any { if alTruthy(eqp) { return xaireMemStoreSafe(mem, eff, mty, newv, op) }; return alValues(true, mem) }()
							if (oks == nil) {
								return alValues(nil, nm)
							} else {
								res := func() any { if (xaireListLen(dsts) == 2) { return []any{cur, xaireMkB1(eqp)} }; return []any{cur} }()
								ok2, nenv := xaireBindDstsLoop(dsts, res, env, facts, chkf, dgen, nm, nth(1, fn))
								if (ok2 == nil) {
									return alValues(nil, nenv)
								} else {
									return alValues(true, xaireStWithMem(st, alWrap((pc + 1)), nenv, agen, nm, hp, tc, 1, asize))
								}
							}
						}
					}
				}
			}
		}
	} else if (alEqual(op, "l.xchg") || alEqual(op, "l.xadd")) {
		mr := xaireExtractMtyAndRest(args, d0ty)
		mty := alHead(mr)
		rem := alTail(mr)
		if (xaireListLen(rem) < 3) {
			return alValues(nil, []any{alSym("trap"), "arity", alCat(op, " expects base, off, val")})
		} else {
			ok, vals := xaireEvalOps(rem, env, mdata, vt)
			if (ok == nil) {
				return alValues(nil, vals)
			} else {
				okb, baddr := xaireBaseAddr(nth(0, vals), dgen, agen)
				if (okb == nil) {
					return alValues(nil, baddr)
				} else {
					oko, off := xaireReqInt(nth(1, vals), op)
					if (oko == nil) {
						return alValues(nil, off)
					} else {
						eff := (baddr + off)
						w := xaireTypeBytes(mty)
						okl, eff1 := xaireCheckAddrLive(eff, dgen, agen)
						if (okl == nil) {
							return alValues(nil, eff1)
						} else if (!(alMod(eff, w) == 0)) {
							return alValues(nil, []any{alSym("trap"), "bounds", alCat(op, ": unaligned atomic access")})
						} else if alEqual(op, "l.xchg") {
							cur := xaireMemLoad(mem, eff, mty)
							arg := nth(2, vals)
							oks, nm := xaireMemStoreSafe(mem, eff, mty, arg, op)
							if (oks == nil) {
								return alValues(nil, nm)
							} else {
								ok2, nenv := xaireBindDstsLoop(dsts, []any{cur}, env, facts, chkf, dgen, nm, nth(1, fn))
								if (ok2 == nil) {
									return alValues(nil, nenv)
								} else {
									return alValues(true, xaireStWithMem(st, alWrap((pc + 1)), nenv, agen, nm, hp, tc, 1, asize))
								}
							}
						} else {
							cur := xaireMemLoad(mem, eff, mty)
							arg := nth(2, vals)
							oka, ia := xaireReqInt(arg, op)
							if (oka == nil) {
								return alValues(nil, ia)
							} else {
								ic := xaireUnwrapInt(cur)
								newv := xaireMkIntTyped((func() any { if numberp(ic) { return ic }; return 0 }() + ia), mty)
								oks, nm := xaireMemStoreSafe(mem, eff, mty, newv, op)
								if (oks == nil) {
									return alValues(nil, nm)
								} else {
									ok2, nenv := xaireBindDstsLoop(dsts, []any{cur}, env, facts, chkf, dgen, nm, nth(1, fn))
									if (ok2 == nil) {
										return alValues(nil, nenv)
									} else {
										return alValues(true, xaireStWithMem(st, alWrap((pc + 1)), nenv, agen, nm, hp, tc, 1, asize))
									}
								}
							}
						}
					}
				}
			}
		}
	} else if alEqual(op, "l.memcpy") {
		if (xaireListLen(args) < 3) {
			return alValues(nil, []any{alSym("trap"), "arity", "l.memcpy expects 3 args"})
		} else {
			ok, vals := xaireEvalOps(args, env, mdata, vt)
			if (ok == nil) {
				return alValues(nil, vals)
			} else {
				ok1, daddr := xaireBaseAddr(nth(0, vals), dgen, agen)
				if (ok1 == nil) {
					return alValues(nil, daddr)
				} else {
					ok2, saddr := xaireBaseAddr(nth(1, vals), dgen, agen)
					if (ok2 == nil) {
						return alValues(nil, saddr)
					} else {
						okn, n := xaireReqInt(nth(2, vals), op)
						if (okn == nil) {
							return alValues(nil, n)
						} else if (n < 0) {
							return alValues(nil, []any{alSym("trap"), "bounds", "l.memcpy negative length"})
						} else if ((xaireStFuel(st) - (1 + n)) < 0) {
							return alValues(nil, []any{alSym("trap"), "fuel", "l.memcpy fuel limit exhausted"})
						} else {
							nm := xaireMemcpy(mem, daddr, saddr, n)
							return alValues(true, xaireStWithMem(st, alWrap((pc + 1)), env, agen, nm, hp, tc, (1 + n), asize))
						}
					}
				}
			}
		}
	} else if alEqual(op, "l.memset") {
		if (xaireListLen(args) < 3) {
			return alValues(nil, []any{alSym("trap"), "arity", "l.memset expects 3 args"})
		} else {
			ok, vals := xaireEvalOps(args, env, mdata, vt)
			if (ok == nil) {
				return alValues(nil, vals)
			} else {
				ok1, daddr := xaireBaseAddr(nth(0, vals), dgen, agen)
				if (ok1 == nil) {
					return alValues(nil, daddr)
				} else {
					okb, bv := xaireReqInt(nth(1, vals), op)
					if (okb == nil) {
						return alValues(nil, bv)
					} else {
						okn, n := xaireReqInt(nth(2, vals), op)
						if (okn == nil) {
							return alValues(nil, n)
						} else if (n < 0) {
							return alValues(nil, []any{alSym("trap"), "bounds", "l.memset negative length"})
						} else if ((xaireStFuel(st) - (1 + n)) < 0) {
							return alValues(nil, []any{alSym("trap"), "fuel", "l.memset fuel limit exhausted"})
						} else {
							nm := xaireMemsetLoop(mem, daddr, bv, 0, n)
							return alValues(true, xaireStWithMem(st, alWrap((pc + 1)), env, agen, nm, hp, tc, (1 + n), asize))
						}
					}
				}
			}
		}
	} else if alEqual(op, "l.tc.load") {
		mr := xaireExtractMtyAndRest(args, d0ty)
		mty := alHead(mr)
		rem := alTail(mr)
		nrem := xaireListLen(rem)
		sname := func() any { if (pairp(rem) && pairp(alHead(rem))) { return nth(1, alHead(rem)) }; return "" }()
		sinfo := xaireTcSlotInfo(sname)
		qw := xaireTcSlotQwords(sname)
		if (sinfo == nil) {
			return alValues(nil, []any{alSym("trap"), "user", alCat("unknown TC slot: ", sname)})
		} else if ((!(nrem == 1)) && (!(nrem == 2))) {
			return alValues(nil, []any{alSym("trap"), "arity", "l.tc.load expects slot [idx]"})
		} else {
			ok, ivals := xaireEvalOps(alTail(rem), env, mdata, vt)
			if (ok == nil) {
				return alValues(nil, ivals)
			} else {
				oki, idx := func() any { if pairp(ivals) { return xaireReqInt(alHead(ivals), op) }; return alValues(true, 0) }()
				if (oki == nil) {
					return alValues(nil, idx)
				} else if (pairp(ivals) && ((idx < 0) || (idx >= qw))) {
					return alValues(nil, []any{alSym("trap"), "bounds", alCat("l.tc.load index out of bounds for ", sname)})
				} else {
					key := (nth(0, sinfo) + (idx * 8))
					rawV := alGet(tc, key)
					res := func() any {
						if (!(rawV == nil)) {
							return rawV
						} else if alTruthy(nth(1, sinfo)) {
							return nil
						} else if alEqual(mty, "val") {
							return nil
						} else if alEqual(mty, "ptr") {
							return xaireMkPtr(0)
						} else if alEqual(mty, "f64") {
							return xaireMkF64(f64(0))
						} else {
							return xaireMkI64(0)
						}
					}()
					ok2, nenv := xaireBindDstsLoop(dsts, []any{res}, env, facts, chkf, dgen, mem, nth(1, fn))
					if (ok2 == nil) {
						return alValues(nil, nenv)
					} else {
						return alValues(true, xaireStWithPc(st, fn, blk, alWrap((pc + 1)), nenv))
					}
				}
			}
		}
	} else if alEqual(op, "l.tc.store") {
		mr := xaireExtractMtyAndRest(args, nil)
		rem := alTail(mr)
		sname := func() any { if (pairp(rem) && pairp(alHead(rem))) { return nth(1, alHead(rem)) }; return "" }()
		sinfo := xaireTcSlotInfo(sname)
		qw := xaireTcSlotQwords(sname)
		if (sinfo == nil) {
			return alValues(nil, []any{alSym("trap"), "user", alCat("unknown TC slot: ", sname)})
		} else {
			ok, vals := xaireEvalOps(alTail(rem), env, mdata, vt)
			if (ok == nil) {
				return alValues(nil, vals)
			} else if ((xaireListLen(vals) < 1) || (xaireListLen(vals) > 2)) {
				return alValues(nil, []any{alSym("trap"), "arity", "l.tc.store expects slot [idx] val"})
			} else {
				oki, idx := func() any { if (xaireListLen(vals) == 2) { return xaireReqInt(nth(0, vals), op) }; return alValues(true, 0) }()
				if (oki == nil) {
					return alValues(nil, idx)
				} else if ((xaireListLen(vals) == 2) && ((idx < 0) || (idx >= qw))) {
					return alValues(nil, []any{alSym("trap"), "bounds", alCat("l.tc.store index out of bounds for ", sname)})
				} else {
					sv := func() any { if (xaireListLen(vals) == 2) { return nth(1, vals) }; return nth(0, vals) }()
					key := (nth(0, sinfo) + (idx * 8))
					ntc := alPut(tc, key, sv)
					return alValues(true, xaireStWithMem(st, alWrap((pc + 1)), env, agen, mem, hp, ntc, 1, asize))
				}
			}
		}
	} else {
		return alValues(nil, []any{alSym("trap"), "user", alCat("unhandled mem op ", op)})
	}
}

// Initializes payload slots (from offset 8 to limit) of an `l.alloc.fill` allocation with a repeated fill value.
func xaireAllocFillLoop(mem XaaeMemMap, base any, off any, limit any, v any) XaaeMemMap {
	if (off >= limit) {
		return mem
	} else {
		return xaireAllocFillLoop(xaireMemStore(mem, (base + off), "val", v), base, (off + 8), limit, v)
	}
}

// Executes AIR-L SIMD vector instructions (`v.load`, `v.store`, `v.broadcast`, `v.add`, `v.mul`, `v.fma`,
// `v.cmpeq`, `v.movemask`, `v.reduce`, `v.or`, `v.widen`, `v.extract`, and the no-op `v.zeroupper`).
func xaireEvalSimd(inst XaaeAnyList, st XaaeState) any {
	op := nth(2, inst)
	args := nth(3, inst)
	dsts := nth(1, inst)
	facts := nth(4, inst)
	d0ty := func() any { if pairp(dsts) { return nth(1, alHead(dsts)) }; return nil }()
	fn := xaireStFn(st)
	blk := xaireStBlk(st)
	pc := xaireStPc(st)
	env := xaireStEnv(st)
	vt := nth(6, fn)
	dgen := xaireStDgen(st)
	agen := xaireStAgen(st)
	mem := xaireStMem(st)
	chkf := xaireStChkf(st)
	mdata := xaireStData(st)
	if alEqual(op, "v.load") {
		mr := xaireExtractMtyAndRest(args, d0ty)
		vty := alHead(mr)
		rem := alTail(mr)
		if ((!(pairp(vty) && alEq(alHead(vty), alSym("vec")))) || (xaireListLen(rem) < 2)) {
			return alValues(nil, []any{alSym("trap"), "type", "v.load invalid vector type or args"})
		} else {
			ety := nth(1, vty)
			lanes := nth(2, vty)
			eb := xaireTypeBytes(ety)
			ok, vals := xaireEvalOps(rem, env, mdata, vt)
			if (ok == nil) {
				return alValues(nil, vals)
			} else {
				okb, baddr := xaireBaseAddr(nth(0, vals), dgen, agen)
				if (okb == nil) {
					return alValues(nil, baddr)
				} else {
					oko, off := xaireReqInt(nth(1, vals), op)
					if (oko == nil) {
						return alValues(nil, off)
					} else {
						eff := (baddr + off)
						okl, eff1 := xaireCheckAddrLive(eff, dgen, agen)
						if (okl == nil) {
							return alValues(nil, eff1)
						} else {
							elems := xaireSimdLoadLoop(mem, eff, ety, eb, 0, lanes, nil)
							res := xaireMkVec(ety, elems)
							ok2, nenv := xaireBindDstsLoop(dsts, []any{res}, env, facts, chkf, dgen, mem, nth(1, fn))
							if (ok2 == nil) {
								return alValues(nil, nenv)
							} else {
								return alValues(true, xaireStWithPc(st, fn, blk, alWrap((pc + 1)), nenv))
							}
						}
					}
				}
			}
		}
	} else if alEqual(op, "v.store") {
		mr := xaireExtractMtyAndRest(args, nil)
		rem := alTail(mr)
		if (xaireListLen(rem) < 3) {
			return alValues(nil, []any{alSym("trap"), "arity", "v.store expects base, off, vec"})
		} else {
			ok, vals := xaireEvalOps(rem, env, mdata, vt)
			if (ok == nil) {
				return alValues(nil, vals)
			} else if (!(alTruthy(xaireTagHeadP(nth(2, vals), alSym("xaire-vec"))))) {
				return alValues(nil, []any{alSym("trap"), "type", "v.store expects vector value"})
			} else {
				okb, baddr := xaireBaseAddr(nth(0, vals), dgen, agen)
				if (okb == nil) {
					return alValues(nil, baddr)
				} else {
					oko, off := xaireReqInt(nth(1, vals), op)
					if (oko == nil) {
						return alValues(nil, off)
					} else {
						eff := (baddr + off)
						vv := nth(2, vals)
						ety := nth(1, vv)
						elems := nth(2, vv)
						okl, eff1 := xaireCheckAddrLive(eff, dgen, agen)
						if (okl == nil) {
							return alValues(nil, eff1)
						} else {
							nm := xaireSimdStoreLoop(mem, eff, ety, xaireTypeBytes(ety), elems, 0)
							return alValues(true, xaireStWithMem(
								st,
								alWrap((pc + 1)),
								env,
								agen,
								nm,
								alVecRef(st, 11),
								alVecRef(st, 12),
								1,
								alVecRef(st, 20),
							))
						}
					}
				}
			}
		}
	} else if alEqual(op, "v.broadcast") {
		mr := xaireExtractMtyAndRest(args, d0ty)
		vty := alHead(mr)
		rem := alTail(mr)
		if ((!(pairp(vty) && alEq(alHead(vty), alSym("vec")))) || (xaireListLen(rem) < 1)) {
			return alValues(nil, []any{alSym("trap"), "type", "v.broadcast invalid vector type or args"})
		} else {
			ety := nth(1, vty)
			lanes := nth(2, vty)
			ok, vals := xaireEvalOps(rem, env, mdata, vt)
			if (ok == nil) {
				return alValues(nil, vals)
			} else if (alEqual(ety, "f64") || alEqual(ety, "f32")) {
				okf, fv := xaireReqF64(nth(0, vals), op)
				if (okf == nil) {
					return alValues(nil, fv)
				} else {
					sv := xaireSimdF64ToLane(
						ety,
						func() any { if alEqual(ety, "f32") { return xaireRoundF32(fv) }; return fv }(),
					)
					res := xaireMkVec(ety, xaireSimdBcastLoop(lanes, sv, nil))
					ok2, nenv := xaireBindDstsLoop(dsts, []any{res}, env, facts, chkf, dgen, mem, nth(1, fn))
					if (ok2 == nil) {
						return alValues(nil, nenv)
					} else {
						return alValues(true, xaireStWithPc(st, fn, blk, alWrap((pc + 1)), nenv))
					}
				}
			} else {
				oki, iv := xaireReqInt(nth(0, vals), op)
				if (oki == nil) {
					return alValues(nil, iv)
				} else {
					sv := xaireIntWrap(iv, xaireTypeBits(ety))
					res := xaireMkVec(ety, xaireSimdBcastLoop(lanes, sv, nil))
					ok2, nenv := xaireBindDstsLoop(dsts, []any{res}, env, facts, chkf, dgen, mem, nth(1, fn))
					if (ok2 == nil) {
						return alValues(nil, nenv)
					} else {
						return alValues(true, xaireStWithPc(st, fn, blk, alWrap((pc + 1)), nenv))
					}
				}
			}
		}
	} else if (alEqual(op, "v.add") || alEqual(op, "v.mul") || alEqual(op, "v.cmpeq")) {
		if (xaireListLen(args) < 2) {
			return alValues(nil, []any{alSym("trap"), "arity", alCat(op, " expects 2 vectors")})
		} else {
			ok, vals := xaireEvalOps(args, env, mdata, vt)
			if (ok == nil) {
				return alValues(nil, vals)
			} else {
				v0 := nth(0, vals)
				v1 := nth(1, vals)
				if ((!(alTruthy(xaireTagHeadP(v0, alSym("xaire-vec"))))) ||
					(!(alTruthy(xaireTagHeadP(v1, alSym("xaire-vec"))))) ||
					(!(alEqual(nth(1, v0), nth(1, v1)))) ||
					(!(xaireListLen(nth(2, v0)) == xaireListLen(nth(2, v1))))) {
					return alValues(nil, []any{alSym("trap"), "type", alCat(op, " expects matching xaire-vec operands")})
				} else {
					ety := nth(1, v0)
					res := xaireMkVec(ety, xaireSimdMap2(op, ety, nth(2, v0), nth(2, v1), nil))
					ok2, nenv := xaireBindDstsLoop(dsts, []any{res}, env, facts, chkf, dgen, mem, nth(1, fn))
					if (ok2 == nil) {
						return alValues(nil, nenv)
					} else {
						return alValues(true, xaireStWithPc(st, fn, blk, alWrap((pc + 1)), nenv))
					}
				}
			}
		}
	} else if alEqual(op, "v.fma") {
		if (xaireListLen(args) < 3) {
			return alValues(nil, []any{alSym("trap"), "arity", "v.fma expects 3 vectors"})
		} else {
			ok, vals := xaireEvalOps(args, env, mdata, vt)
			if (ok == nil) {
				return alValues(nil, vals)
			} else {
				v0 := nth(0, vals)
				v1 := nth(1, vals)
				v2 := nth(2, vals)
				if ((!(alTruthy(xaireTagHeadP(v0, alSym("xaire-vec"))))) ||
					(!(alTruthy(xaireTagHeadP(v1, alSym("xaire-vec"))))) ||
					(!(alTruthy(xaireTagHeadP(v2, alSym("xaire-vec"))))) ||
					(!(alEqual(nth(1, v0), nth(1, v1)))) ||
					(!(alEqual(nth(1, v0), nth(1, v2))))) {
					return alValues(nil, []any{alSym("trap"), "type", "v.fma expects matching xaire-vec operands"})
				} else {
					ety := nth(1, v0)
					res := xaireMkVec(ety, xaireSimdMap3(ety, nth(2, v0), nth(2, v1), nth(2, v2), nil))
					ok2, nenv := xaireBindDstsLoop(dsts, []any{res}, env, facts, chkf, dgen, mem, nth(1, fn))
					if (ok2 == nil) {
						return alValues(nil, nenv)
					} else {
						return alValues(true, xaireStWithPc(st, fn, blk, alWrap((pc + 1)), nenv))
					}
				}
			}
		}
	} else if alEqual(op, "v.movemask") {
		hasTy := (pairp(args) && alEq(alHead(alHead(args)), alSym("imm-type")))
		mty := func() any { if alTruthy(hasTy) { return nth(1, alHead(args)) }; return nil }()
		rem := func() any { if alTruthy(hasTy) { return alTail(args) }; return args }()
		if (!(xaireListLen(rem) == 1)) {
			return alValues(nil, []any{alSym("trap"), "arity", "v.movemask expects exactly 1 vector"})
		} else {
			ok, vals := xaireEvalOps(rem, env, mdata, vt)
			if (ok == nil) {
				return alValues(nil, vals)
			} else {
				v0 := nth(0, vals)
				if (!(alTruthy(xaireTagHeadP(v0, alSym("xaire-vec"))))) {
					return alValues(nil, []any{alSym("trap"), "type", "v.movemask expects xaire-vec"})
				} else if (!(alTruthy(xaireSimdVecMatchesMtyP(v0, mty)))) {
					return alValues(nil, []any{alSym("trap"), "type", "v.movemask operand mismatches imm-type"})
				} else {
					mask := xaireSimdMovemaskLoop(nth(1, v0), nth(2, v0), 1, 0)
					ok2, nenv := xaireBindDstsLoop(dsts, []any{xaireMkI64(mask)}, env, facts, chkf, dgen, mem, nth(1, fn))
					if (ok2 == nil) {
						return alValues(nil, nenv)
					} else {
						return alValues(true, xaireStWithPc(st, fn, blk, alWrap((pc + 1)), nenv))
					}
				}
			}
		}
	} else if alEqual(op, "v.reduce") {
		hasRop := (pairp(args) && alEq(alHead(alHead(args)), alSym("imm-sym")))
		rop := func() any { if alTruthy(hasRop) { return stringDowncase(nth(1, alHead(args))) }; return "add" }()
		rem0 := func() any { if alTruthy(hasRop) { return alTail(args) }; return args }()
		hasTy := (pairp(rem0) && alEq(alHead(alHead(rem0)), alSym("imm-type")))
		mty := func() any { if alTruthy(hasTy) { return nth(1, alHead(rem0)) }; return nil }()
		rem := func() any { if alTruthy(hasTy) { return alTail(rem0) }; return rem0 }()
		if (!(xaireListLen(rem) == 1)) {
			return alValues(nil, []any{alSym("trap"), "arity", "v.reduce expects exactly 1 vector"})
		} else {
			ok, vals := xaireEvalOps(rem, env, mdata, vt)
			if (ok == nil) {
				return alValues(nil, vals)
			} else {
				v0 := nth(0, vals)
				if ((!(alTruthy(xaireTagHeadP(v0, alSym("xaire-vec"))))) || (nth(2, v0) == nil)) {
					return alValues(nil, []any{alSym("trap"), "type", "v.reduce expects non-empty xaire-vec"})
				} else if (!(alTruthy(xaireSimdVecMatchesMtyP(v0, mty)))) {
					return alValues(nil, []any{alSym("trap"), "type", "v.reduce operand mismatches imm-type"})
				} else {
					ety := nth(1, v0)
					es := nth(2, v0)
					isFl := (alEqual(ety, "f64") || alEqual(ety, "f32"))
					if (!(alTruthy(xaireSimdReduceOpOkP(rop, isFl)))) {
						return alValues(nil, []any{alSym("trap"), "type", alCat("v.reduce invalid reduction op ", rop)})
					} else {
						init := func() any { if alTruthy(isFl) { return xaireSimdLaneToF64(ety, alHead(es)) }; return alHead(es) }()
						red := xaireSimdReduceLoop(rop, ety, alTail(es), init)
						res := func() any { if alTruthy(isFl) { return xaireMkF64(red) }; return xaireMkIntTyped(red, ety) }()
						ok2, nenv := xaireBindDstsLoop(dsts, []any{res}, env, facts, chkf, dgen, mem, nth(1, fn))
						if (ok2 == nil) {
							return alValues(nil, nenv)
						} else {
							return alValues(true, xaireStWithPc(st, fn, blk, alWrap((pc + 1)), nenv))
						}
					}
				}
			}
		}
	} else if alEqual(op, "v.or") {
		if (xaireListLen(args) < 2) {
			return alValues(nil, []any{alSym("trap"), "arity", "v.or expects 2 vectors"})
		} else {
			ok, vals := xaireEvalOps(args, env, mdata, vt)
			if (ok == nil) {
				return alValues(nil, vals)
			} else {
				v0 := nth(0, vals)
				v1 := nth(1, vals)
				if ((!(alTruthy(xaireTagHeadP(v0, alSym("xaire-vec"))))) ||
					(!(alTruthy(xaireTagHeadP(v1, alSym("xaire-vec"))))) ||
					(!(alEqual(nth(1, v0), nth(1, v1)))) ||
					(!(xaireListLen(nth(2, v0)) == xaireListLen(nth(2, v1))))) {
					return alValues(nil, []any{alSym("trap"), "type", "v.or expects matching xaire-vec operands"})
				} else {
					ety := nth(1, v0)
					res := xaireMkVec(ety, xaireSimdOrLoop(ety, nth(2, v0), nth(2, v1), nil))
					ok2, nenv := xaireBindDstsLoop(dsts, []any{res}, env, facts, chkf, dgen, mem, nth(1, fn))
					if (ok2 == nil) {
						return alValues(nil, nenv)
					} else {
						return alValues(true, xaireStWithPc(st, fn, blk, alWrap((pc + 1)), nenv))
					}
				}
			}
		}
	} else if alEqual(op, "v.widen") {
		mr := xaireExtractMtyAndRest(args, d0ty)
		vty := alHead(mr)
		rem := alTail(mr)
		if ((!(pairp(vty) && alEq(alHead(vty), alSym("vec")))) || (!(xaireListLen(rem) == 1))) {
			return alValues(nil, []any{alSym("trap"), "type", "v.widen invalid vector type or args"})
		} else {
			ok, vals := xaireEvalOps(rem, env, mdata, vt)
			if (ok == nil) {
				return alValues(nil, vals)
			} else {
				v0 := nth(0, vals)
				if ((!(alTruthy(xaireTagHeadP(v0, alSym("xaire-vec"))))) ||
					(xaireListLen(nth(2, v0)) < nth(2, vty))) {
					return alValues(nil, []any{alSym("trap"), "type", "v.widen expects a xaire-vec with enough lanes"})
				} else {
					res := xaireMkVec(
						nth(1, vty),
						xaireSimdWidenLoop(nth(1, v0), nth(1, vty), nth(2, v0), nth(2, vty), nil),
					)
					ok2, nenv := xaireBindDstsLoop(dsts, []any{res}, env, facts, chkf, dgen, mem, nth(1, fn))
					if (ok2 == nil) {
						return alValues(nil, nenv)
					} else {
						return alValues(true, xaireStWithPc(st, fn, blk, alWrap((pc + 1)), nenv))
					}
				}
			}
		}
	} else if alEqual(op, "v.extract") {
		mr := xaireExtractMtyAndRest(args, d0ty)
		rty := alHead(mr)
		rem := alTail(mr)
		kOp := func() any { if (pairp(rem) && pairp(alTail(rem))) { return nth(1, rem) }; return nil }()
		k := func() any { if (pairp(kOp) && alEq(alHead(kOp), alSym("imm-i"))) { return nth(1, kOp) }; return -1 }()
		if ((rty == nil) || (k < 0) || (!(xaireListLen(rem) == 2))) {
			return alValues(nil, []any{alSym("trap"), "type", "v.extract expects a type, a vector and an immediate index"})
		} else {
			ok, vals := xaireEvalOpsLoop([]any{alHead(rem)}, env, mdata, vt, nil)
			if (ok == nil) {
				return alValues(nil, vals)
			} else {
				v0 := nth(0, vals)
				ety := func() any { if alTruthy(xaireTagHeadP(v0, alSym("xaire-vec"))) { return nth(1, v0) }; return nil }()
				es := func() any { if (ety == nil) { return nil }; return nth(2, v0) }()
				vecP := (pairp(rty) && alEq(alHead(rty), alSym("vec")))
				m := func() any { if alTruthy(vecP) { return nth(2, rty) }; return 1 }()
				first := (k * m)
				if ((ety == nil) || ((first + m) > xaireListLen(es))) {
					return alValues(nil, []any{alSym("trap"), "type", "v.extract lane or part out of range"})
				} else {
					part := xaireSimdTake(xaireSimdDrop(es, first), m, nil)
					lane := alHead(part)
					res := func() any {
						if alTruthy(vecP) {
							return xaireMkVec(ety, part)
						} else if (alEqual(ety, "f64") || alEqual(ety, "f32")) {
							return xaireMkF64(xaireSimdLaneToF64(ety, lane))
						} else {
							return xaireMkIntTyped(lane, ety)
						}
					}()
					ok2, nenv := xaireBindDstsLoop(dsts, []any{res}, env, facts, chkf, dgen, mem, nth(1, fn))
					if (ok2 == nil) {
						return alValues(nil, nenv)
					} else {
						return alValues(true, xaireStWithPc(st, fn, blk, alWrap((pc + 1)), nenv))
					}
				}
			}
		}
	} else if alEqual(op, "v.zeroupper") {
		return alValues(true, xaireStWithPc(st, fn, blk, alWrap((pc + 1)), env))
	} else {
		return alValues(nil, []any{alSym("trap"), "user", alCat("unknown simd op ", op)})
	}
}

// Tests whether a dereferenced scrutinee matches a parsed `switch` / `h.case` key descriptor.
func xaireMatchSwKeyP(v any, kdesc XaaeAnyList) bool {
	ktag := alHead(kdesc)
	if alEq(ktag, alSym("k-int")) {
		nv := xaireUnwrapStrictInt(v)
		return (numberp(nv) && (nv == nth(1, kdesc)))
	} else if alEq(ktag, alSym("k-sym")) {
		return ((!(v == nil)) && (!(alEq(v, true))) && symbolp(v) && alEqual(symbolToString(v), nth(1, kdesc)))
	} else if alEq(ktag, alSym("k-str")) {
		return (stringp(v) && alEqual(v, nth(1, kdesc)))
	} else if alEq(ktag, alSym("k-nil")) {
		return (v == nil)
	} else if alEq(ktag, alSym("k-t")) {
		return alEq(v, true)
	} else {
		return nil
	}
}

// Scans `switch` / `h.case` arms in order, returning the first matching target block or trailing default `blk-ref`.
func xaireMatchCaseArms(v any, arms XaaeAnyList, deadGens XaaeGenSet) any {
	if (arms == nil) {
		return nil
	} else {
		arm := alHead(arms)
		if alEq(alHead(arm), alSym("sw-arm")) {
			if alTruthy(xaireMatchSwKeyP(v, nth(1, arm))) {
				return nth(2, arm)
			} else {
				return xaireMatchCaseArms(v, alTail(arms), deadGens)
			}
		} else if alEq(alHead(arm), alSym("blk-ref")) {
			return arm
		} else {
			return xaireMatchCaseArms(v, alTail(arms), deadGens)
		}
	}
}

// Checks a function's attribute list for `var-results`, indicating variable-arity multi-value return padding.
func xaireVarResultsP(attrs XaaeAnyList) bool {
	if (attrs == nil) {
		return nil
	} else if alEqual(xaireIdentStr(alHead(attrs)), "var-results") {
		return true
	} else {
		return xaireVarResultsP(alTail(attrs))
	}
}

// Determines whether a call site should pad/truncate multi-value returns (indirect/MV/builtin calls or `var-results` callees).
func xaireCallFillsResultsP(calleeFn XaaeAnyList, st XaaeState) bool {
	ins := alVecRef(nth(3, xaireStBlk(st)), xaireStPc(st))
	op := nth(2, ins)
	args := nth(3, ins)
	rname := func() any { if (alEqual(op, "call.rt") && pairp(args)) { return nth(1, alHead(args)) }; return nil }()
	return alOr(
		alEqual(op, "call.clo"),
		func() any {
			return alOr(
				alEqual(op, "h.mv.call"),
				func() any {
					return alOr(
						alEqual(rname, "rt_b_funcall"),
						func() any {
							return alOr(
								alEqual(rname, "rt_b_apply"),
								func() any {
									return alOr(
										xaireVarResultsP(nth(7, calleeFn)),
										func() any {
											return (xaireListLen(nth(3, calleeFn)) >= 1)
										},
									)
								},
							)
						},
					)
				},
			)
		},
	)
}

// Removes any existing occurrence of guard kind `k` from a pending ret-guard list before move-to-front insertion.
func xaireRgRemove(k any, rgs any, acc any) any {
	if (rgs == nil) {
		return reverse(acc)
	} else if alEqual(k, alHead(rgs)) {
		return xaireRgRemove(k, alTail(rgs), acc)
	} else {
		return xaireRgRemove(k, alTail(rgs), alCons(alHead(rgs), acc))
	}
}

// Inserts guard kind `k` at the front of the active frame's pending ret-guard list (preserving inner-to-outer order).
func xaireRgAdd(k any, rgs any) any {
	if (k == nil) {
		return rgs
	} else {
		return alCons(k, xaireRgRemove(k, rgs, nil))
	}
}

// Extracts the string kind from a terminator's `(attr ret-guard <kind>)` attribute, or nil when absent.
func xaireTermRetguard(attrs any) any {
	if (attrs == nil) {
		return nil
	} else if (pairp(alHead(attrs)) &&
		alEqual(xaireIdentStr(alHead(alHead(attrs))), "ret-guard") &&
		pairp(alTail(alHead(attrs)))) {
		v := nth(1, alHead(attrs))
		if stringp(v) {
			return v
		} else if symbolp(v) {
			return symbolToString(v)
		} else {
			return nil
		}
	} else {
		return xaireTermRetguard(alTail(attrs))
	}
}

// Records a tailcall's ret-guard kind in O(1) space on the top call-stack frame (or a single `'root-rg` frame).
func xairePushTailRg(rg any, st any) any {
	if (rg == nil) {
		return st
	} else {
		cstk := xaireStCstk(st)
		ncstk := func() any {
			if (cstk == nil) {
				return []any{[]any{alSym("root-rg"), nil, nil, nil, nil, -1, nil, nil, []any{rg}}}
			} else if alEq(alHead(alHead(cstk)), alSym("root-rg")) {
				fr := alHead(cstk)
				return alCons([]any{alSym("root-rg"), nil, nil, nil, nil, -1, nil, nil, xaireRgAdd(rg, nth(8, fr))}, alTail(cstk))
			} else if alEq(alHead(alHead(cstk)), alSym("try-frame")) {
				fr := alHead(cstk)
				return alCons([]any{
					alSym("try-frame"),
					nth(1, fr),
					nth(2, fr),
					nth(3, fr),
					nth(4, fr),
					nth(5, fr),
					nth(6, fr),
					nth(7, fr),
					xaireRgAdd(rg, nth(8, fr)),
					nth(9, fr),
					nth(10, fr),
					nth(11, fr),
				}, alTail(cstk))
			} else {
				fr := alHead(cstk)
				return alCons([]any{
					nth(0, fr),
					nth(1, fr),
					nth(2, fr),
					nth(3, fr),
					nth(4, fr),
					nth(5, fr),
					nth(6, fr),
					nth(7, fr),
					xaireRgAdd(rg, nth(8, fr)),
				}, alTail(cstk))
			}
		}()
		return []any{
			alVecRef(st, 0),
			alVecRef(st, 1),
			alVecRef(st, 2),
			alVecRef(st, 3),
			ncstk,
			alVecRef(st, 5),
			alVecRef(st, 6),
			alVecRef(st, 7),
			alVecRef(st, 8),
			alVecRef(st, 9),
			alVecRef(st, 10),
			alVecRef(st, 11),
			alVecRef(st, 12),
			alVecRef(st, 13),
			alVecRef(st, 14),
			alVecRef(st, 15),
			alVecRef(st, 16),
			alVecRef(st, 17),
			alVecRef(st, 18),
			alVecRef(st, 19),
			alVecRef(st, 20),
			alVecRef(st, 21),
		}
	}
}

// Checks a single return value against a pending list of ret-guard kinds in inner-to-outer order, trapping on mismatch.
func xaireCheckRgsLoop(rgs any, v any, dgen any, mem any) any {
	if (rgs == nil) {
		return alValues(true, true)
	} else if alEqual(alHead(rgs), "any") {
		return xaireCheckRgsLoop(alTail(rgs), v, dgen, mem)
	} else {
		okm, hit := xaireValIsKindP(v, alHead(rgs), dgen, mem)
		if (okm == nil) {
			return alValues(nil, hit)
		} else if (hit == nil) {
			return alValues(nil, []any{alSym("trap"), "type", alCat("ret-guard failed: expected ", alHead(rgs))})
		} else {
			return xaireCheckRgsLoop(alTail(rgs), v, dgen, mem)
		}
	}
}

// Truncates multi-value results to one value and runs any pending frame ret-guards before resuming the caller.
func xaireApplyFrameRgs(rgs any, rvals any, dgen any, mem any) (any, any) {
	if (rgs == nil) {
		return true, rvals
	} else {
		v0 := func() any { if pairp(rvals) { return alHead(rvals) }; return nil }()
		ok, err := xaireCheckRgsLoop(rgs, v0, dgen, mem)
		if (ok == nil) {
			return nil, err
		} else {
			return true, []any{v0}
		}
	}
}

// Invokes an AIR function (with optional active closure), performing O(1) TCO frame replacement
// on tail calls and trapping if a tail call occurs inside an active catch or arena region.
func xaireExecCallClo(calleeFn XaaeAnyList, argVals XaaeAnyList, cloV any, dsts XaaeAnyList, isTail bool, st XaaeState) (any, any) {
	cfid := xaireStCfid(st)
	kstk := xaireStKstk(st)
	astk := xaireStAstk(st)
	if (alTruthy(isTail) &&
		((pairp(kstk) && (nth(0, alHead(kstk)) == cfid)) ||
			(pairp(astk) && (alTail(alHead(astk)) == cfid)))) {
		return nil, []any{alSym("trap"), "user", "tailcall illegal inside active catch or arena region"}
	} else {
		fparams := nth(2, calleeFn)
		bmap := nth(4, calleeFn)
		entryName := nth(5, calleeFn)
		eblk := alGet(bmap, entryName)
		ok, env1 := xaireBindParamsLoop(
	fparams,
	argVals,
	map[any]any{},
	xaireStChkf(st),
	xaireStDgen(st),
	xaireStMem(st),
	nth(1, calleeFn),
)
		if (ok == nil) {
			return nil, env1
		} else {
			ok2, env2 := xaireBindParamsLoop(
	nth(2, eblk),
	argVals,
	env1,
	xaireStChkf(st),
	xaireStDgen(st),
	xaireStMem(st),
	alCat(nth(1, calleeFn), ":entry"),
)
			if (ok2 == nil) {
				return nil, env2
			} else if alTruthy(isTail) {
				return true, []any{
					calleeFn,
					eblk,
					0,
					env2,
					alVecRef(st, 4),
					kstk,
					astk,
					alVecRef(st, 7),
					alVecRef(st, 8),
					alVecRef(st, 9),
					alVecRef(st, 10),
					alVecRef(st, 11),
					alVecRef(st, 12),
					(alVecRef(st, 13) - 1),
					(alVecRef(st, 14) + 1),
					alVecRef(st, 15),
					alVecRef(st, 16),
					alVecRef(st, 17),
					alVecRef(st, 18),
					cfid,
					alVecRef(st, 20),
					cloV,
				}
			} else {
				nfid := alVecRef(st, 18)
				retFrame := []any{
					xaireStFn(st),
					xaireStBlk(st),
					alWrap((xaireStPc(st) + 1)),
					xaireStEnv(st),
					dsts,
					cfid,
					xaireStCurClo(st),
					xaireCallFillsResultsP(calleeFn, st),
					nil,
				}
				return true, []any{
					calleeFn,
					eblk,
					0,
					env2,
					alCons(retFrame, alVecRef(st, 4)),
					kstk,
					astk,
					alVecRef(st, 7),
					alVecRef(st, 8),
					alVecRef(st, 9),
					alVecRef(st, 10),
					alVecRef(st, 11),
					alVecRef(st, 12),
					(alVecRef(st, 13) - 1),
					(alVecRef(st, 14) + 1),
					alVecRef(st, 15),
					alVecRef(st, 16),
					alVecRef(st, 17),
					(nfid + 1),
					nfid,
					alVecRef(st, 20),
					cloV,
				}
			}
		}
	}
}

// Direct non-closure wrapper around `xaire-exec-call-clo` for `call`, `call.u`, `tailcall`, and `tailcall.u`.
func xaireExecCall(calleeFn XaaeAnyList, argVals XaaeAnyList, dsts XaaeAnyList, isTail bool, st XaaeState) any {
	return xaireExecCallClo(calleeFn, argVals, nil, dsts, isTail, st)
}

// Left-folds variadic builtin arithmetic (`+`, `-`, `*`) through two-argument runtime routines.
// !caps: !try
func xaireFoldRtBinop(rname string, acc any, rest XaaeAnyList, st XaaeState) (any, any) {
	if (rest == nil) {
		return true, []any{acc}
	} else {
		ok, r := xaireCallRt(rname, []any{acc, alHead(rest)}, st)
		if (ok == nil) {
			return nil, r
		} else {
			return xaireFoldRtBinop(rname, alHead(r), alTail(rest), st)
		}
	}
}

// Puts flat alternating key/value closure arguments into acc for the first-class `map` builtin (rt_b_map_new).
// !caps: !try
func xaireMapNewLoop(acc any, kvs XaaeAnyList, st XaaeState) (any, any) {
	if (kvs == nil) {
		return true, []any{acc}
	} else {
		ok, r := xaireCallRt("rt_b_map_put", []any{acc, alHead(kvs), alHead(alTail(kvs))}, st)
		if (ok == nil) {
			return nil, r
		} else {
			return xaireMapNewLoop(alHead(r), alTail(alTail(kvs)), st)
		}
	}
}

// Translate the spelling of a first-class builtin to a packed runtime label, if it is supported.
func xairePackedBuiltinLabel(name string, i int64, acc XaaeStrList) string {
	if (i >= alLen(name)) {
		return alCat("rt_b_", bytesConcat(reverse(acc)))
	} else {
		ch := alAt(name, i)
		return xairePackedBuiltinLabel(
			name,
			alWrap((i + 1)),
			alCons(bytesByte(func() any { if (ch == 45) { return 95 }; return ch }()), acc),
		)
	}
}

// Dispatches `__xa_b_*` first-class builtin closures inside `call.clo`.
// !caps: !try
func xaireCallBuiltinVals(bname string, vals XaaeAnyList, st XaaeState) any {
	dgen := xaireStDgen(st)
	astk := xaireStAstk(st)
	mem := xaireStMem(st)
	if alEqual(bname, "vec") {
		return xaireCallRt("rt_b_vec", vals, st)
	} else if alEqual(bname, "map") {
		if ((xaireListLen(vals) & 1) == 1) {
			return alValues(nil, []any{alSym("trap"), "user", "map expects even number of key/value arguments\n"})
		} else {
			ok0, r0 := xaireCallRt("rt_b_make_map", nil, st)
			if (ok0 == nil) {
				return alValues(nil, r0)
			} else {
				return xaireMapNewLoop(alHead(r0), vals, st)
			}
		}
	} else if alEqual(bname, "error") {
		if (vals == nil) {
			return alValues(nil, []any{alSym("trap"), "user", "error"})
		} else {
			okf, parts := xaireFmtTrapVals(vals, dgen, mem, nil)
			if (okf == nil) {
				return alValues(nil, parts)
			} else {
				return alValues(nil, []any{alSym("trap"), "user", xaireJoinSp(parts)})
			}
		}
	} else if alEqual(bname, "+") {
		if (vals == nil) {
			return alValues(true, []any{0})
		} else if (alTail(vals) == nil) {
			return xaireCallRt("rt_add2", []any{alHead(vals), 0}, st)
		} else {
			return xaireFoldRtBinop("rt_add2", alHead(vals), alTail(vals), st)
		}
	} else if alEqual(bname, "-") {
		if (vals == nil) {
			return alValues(nil, []any{alSym("trap"), "arity", "- expects at least 1 arg"})
		} else if (alTail(vals) == nil) {
			return xaireCallRt("rt_sub2", []any{0, alHead(vals)}, st)
		} else {
			return xaireFoldRtBinop("rt_sub2", alHead(vals), alTail(vals), st)
		}
	} else if alEqual(bname, "*") {
		if (vals == nil) {
			return alValues(true, []any{1})
		} else if (alTail(vals) == nil) {
			return xaireCallRt("rt_mul2", []any{alHead(vals), 1}, st)
		} else {
			return xaireFoldRtBinop("rt_mul2", alHead(vals), alTail(vals), st)
		}
	} else if alEqual(bname, "/") {
		return xaireCallRt("rt_div2", vals, st)
	} else if alEqual(bname, "mod") {
		return xaireCallRt("rt_mod2", vals, st)
	} else if alEqual(bname, "<") {
		return xaireCallRt("rt_b_lt", vals, st)
	} else if alEqual(bname, "<=") {
		return xaireCallRt("rt_b_le", vals, st)
	} else if alEqual(bname, ">") {
		return xaireCallRt("rt_b_gt", vals, st)
	} else if alEqual(bname, ">=") {
		return xaireCallRt("rt_b_ge", vals, st)
	} else if alEqual(bname, "=") {
		return xaireCallRt("rt_b_num_eq", vals, st)
	} else if alEqual(bname, "equal") {
		return xaireCallRt("rt_b_equal", vals, st)
	} else if alEqual(bname, "eq") {
		if (xaireListLen(vals) == 2) {
			ok1, da := xaireDerefMem(nth(0, vals), dgen, mem)
			if (ok1 == nil) {
				return alValues(nil, da)
			} else {
				ok2, db := xaireDerefMem(nth(1, vals), dgen, mem)
				if (ok2 == nil) {
					return alValues(nil, db)
				} else {
					return alValues(true, []any{
						func() any {
							if (alTruthy(xaireTagHeadP(da, alSym("xaire-href"))) &&
								alTruthy(xaireTagHeadP(db, alSym("xaire-href")))) {
								if ((nth(1, da) == nth(1, db)) && (nth(2, da) == nth(2, db))) {
									return true
								} else {
									return nil
								}
							} else if alEq(da, db) {
								return true
							} else {
								return nil
							}
						}(),
					})
				}
			}
		} else {
			return alValues(nil, []any{alSym("trap"), "arity", "eq expects 2 args"})
		}
	} else if alEqual(bname, "cons") {
		return xaireCallRt("rt_b_cons", vals, st)
	} else if (alEqual(bname, "car") ||
		alEqual(bname, "cdr") ||
		alEqual(bname, "caar") ||
		alEqual(bname, "cadr") ||
		alEqual(bname, "cdar") ||
		alEqual(bname, "cddr")) {
		return xaireRtAccessor(alCat("rt_b_", bname), vals, dgen, mem)
	} else if alEqual(bname, "list") {
		return alValues(true, []any{xaireWrapArena(vals, astk)})
	} else if (alEqual(bname, "not") || alEqual(bname, "null")) {
		if (xaireListLen(vals) == 1) {
			okd, dv := xaireDerefMem(nth(0, vals), dgen, mem)
			if (okd == nil) {
				return alValues(nil, dv)
			} else {
				return alValues(true, []any{func() any { if (dv == nil) { return true }; return nil }()})
			}
		} else {
			return alValues(nil, []any{alSym("trap"), "arity", alCat(bname, " expects 1 arg")})
		}
	} else if alEqual(bname, "numberp") {
		return xaireCallRt("rt_b_numberp", vals, st)
	} else if alEqual(bname, "strbufp") {
		return xaireCallRt("rt_b_strbufp", vals, st)
	} else if alEqual(bname, "strbuf-push-byte!") {
		return xaireCallRt("rt_b_strbuf_push_byte", vals, st)
	} else if alEqual(bname, "strbuf-push-str!") {
		return xaireCallRt("rt_b_strbuf_push_str", vals, st)
	} else if alEqual(bname, "strbuf-push-slice!") {
		return xaireCallRt("rt_b_strbuf_push_slice", vals, st)
	} else if alEqual(bname, "strbuf-push-i64!") {
		return xaireCallRt("rt_b_strbuf_push_i64", vals, st)
	} else if alEqual(bname, "strbuf-clear!") {
		return xaireCallRt("rt_b_strbuf_clear", vals, st)
	} else if (alEqual(bname, "pairp") ||
		alEqual(bname, "stringp") ||
		alEqual(bname, "symbolp") ||
		alEqual(bname, "vecp") ||
		alEqual(bname, "mapp") ||
		alEqual(bname, "f64p") ||
		alEqual(bname, "slicep") ||
		alEqual(bname, "functionp") ||
		alEqual(bname, "pidp") ||
		alEqual(bname, "futurep")) {
		if (xaireListLen(vals) == 1) {
			k := func() any {
				if alEqual(bname, "functionp") {
					return "closure"
				} else if alEqual(bname, "stringp") {
					return "string"
				} else if alEqual(bname, "mapp") {
					return "map"
				} else {
					return alSub(bname, 0, alWrap((alLen(bname) - 1)))
				}
			}()
			okk, res := xaireValIsKindP(nth(0, vals), k, dgen, mem)
			if (okk == nil) {
				return alValues(nil, res)
			} else {
				return alValues(true, []any{func() any { if alTruthy(res) { return true }; return nil }()})
			}
		} else {
			return alValues(nil, []any{alSym("trap"), "arity", alCat(bname, " expects 1 arg")})
		}
	} else if alEqual(bname, "vec-len") {
		return xaireCallRt("rt_b_vec_len", vals, st)
	} else if alEqual(bname, "length") {
		return xaireCallRt("rt_b_length", vals, st)
	} else if alEqual(bname, "vec-ref") {
		return xaireCallRt("rt_b_vec_ref", vals, st)
	} else if alEqual(bname, "vec-set") {
		return xaireCallRt("rt_b_vec_set", vals, st)
	} else if (alEqual(bname, "string-eq-at") || alEqual(bname, "bytes-span-eq")) {
		return xaireCallRt("rt_b_string_eq_at", vals, st)
	} else if alEqual(bname, "string-join") {
		return xaireCallRt("rt_b_string_join", vals, st)
	} else if alEqual(bname, "string-length") {
		return xaireCallRt("rt_b_string_length", vals, st)
	} else if alEqual(bname, "string-find") {
		return xaireCallRt("rt_b_string_find", vals, st)
	} else if alEqual(bname, "string-ref") {
		return xaireCallRt("rt_b_string_ref", vals, st)
	} else if alEqual(bname, "char-code") {
		return xaireCallRt("rt_b_char_code", vals, st)
	} else if (alEqual(bname, "sub") || alEqual(bname, "substring")) {
		return xaireCallRt("rt_b_substring", vals, st)
	} else if alEqual(bname, "string-downcase") {
		return xaireCallRt("rt_b_string_downcase", vals, st)
	} else if alEqual(bname, "string-to-number") {
		return xaireCallRt("rt_b_string_to_number", vals, st)
	} else if alEqual(bname, "string-to-symbol") {
		return xaireCallRt("rt_b_string_to_symbol", vals, st)
	} else if alEqual(bname, "sym") {
		return xaireCallRt("rt_b_sym", vals, st)
	} else if alEqual(bname, "int") {
		return xaireCallRt("rt_b_int", vals, st)
	} else if alEqual(bname, "f64") {
		return xaireCallRt("rt_b_f64", vals, st)
	} else if alEqual(bname, "f64->int") {
		return xaireCallRt("rt_b_f64_to_int", vals, st)
	} else if alEqual(bname, "f64->str") {
		return xaireCallRt("rt_b_f64_to_str", vals, st)
	} else if alEqual(bname, "nth") {
		return xaireCallRt("rt_b_nth", vals, st)
	} else if (alEqual(bname, "char-code-at") || alEqual(bname, "byte")) {
		return xaireCallRt("rt_b_char_code_at", vals, st)
	} else if (alEqual(bname, "cat") || alEqual(bname, "string-append")) {
		return xaireCallRt("rt_b_string_append", vals, st)
	} else if alEqual(bname, "make-map") {
		return xaireCallRt("rt_b_make_map", vals, st)
	} else if alEqual(bname, "map-len") {
		return xaireCallRt("rt_b_map_len", vals, st)
	} else if (alEqual(bname, "get") || alEqual(bname, "map-get")) {
		return xaireCallRt("rt_b_map_get", vals, st)
	} else if (alEqual(bname, "has") || alEqual(bname, "map-has")) {
		return xaireCallRt("rt_b_map_has", vals, st)
	} else if alEqual(bname, "map-put") {
		return xaireCallRt("rt_b_map_put", vals, st)
	} else if alEqual(bname, "put") {
		return xaireCallRt("rt_b_put", vals, st)
	} else if alEqual(bname, "len") {
		return xaireCallRt("rt_b_len", vals, st)
	} else if alEqual(bname, "at") {
		return xaireCallRt("rt_b_at", vals, st)
	} else if alEqual(bname, "elt") {
		return xaireCallRt("rt_b_elt", vals, st)
	} else if alEqual(bname, "append") {
		return xaireCallRt("rt_b_append", vals, st)
	} else if alEqual(bname, "assoc") {
		return xaireCallRt("rt_b_assoc", vals, st)
	} else if alEqual(bname, "member") {
		return xaireCallRt("rt_b_member", vals, st)
	} else if alEqual(bname, "map-keys") {
		return xaireCallRt("rt_b_map_keys", vals, st)
	} else if (alEqual(bname, "del") || alEqual(bname, "map-del")) {
		return xaireCallRt("rt_b_map_del", vals, st)
	} else if alEqual(bname, "map-from-pairs") {
		return xaireCallRt("rt_b_map_from_pairs", vals, st)
	} else if alEqual(bname, "map-merge") {
		return xaireCallRt("rt_b_map_merge", vals, st)
	} else if alEqual(bname, "str") {
		return xaireCallRt("rt_b_str", vals, st)
	} else if alEqual(bname, "format-sexp") {
		return xaireCallRt("rt_b_format_sexp", vals, st)
	} else if alEqual(bname, "format-program") {
		return xaireCallRt("rt_b_format_program", vals, st)
	} else if alEqual(bname, "parse-lisp") {
		return xaireCallRt("rt_b_parse_lisp", vals, st)
	} else if alEqual(bname, "number-to-string") {
		return xaireCallRt("rt_b_number_to_string", vals, st)
	} else if alEqual(bname, "symbol-to-string") {
		return xaireCallRt("rt_b_symbol_to_string", vals, st)
	} else if alEqual(bname, "sha256") {
		return xaireCallRt("rt_b_sha256", vals, st)
	} else if alEqual(bname, "hmac-sha256") {
		return xaireCallRt("rt_b_hmac_sha256", vals, st)
	} else if (alEqual(bname, "fx+") ||
		alEqual(bname, "fx-") ||
		alEqual(bname, "fx*") ||
		alEqual(bname, "fx/") ||
		alEqual(bname, "fxmod") ||
		alEqual(bname, "fx<") ||
		alEqual(bname, "fx>") ||
		alEqual(bname, "fx<=") ||
		alEqual(bname, "fx>=") ||
		alEqual(bname, "fx=") ||
		alEqual(bname, "fxand") ||
		alEqual(bname, "fxor") ||
		alEqual(bname, "fxxor") ||
		alEqual(bname, "fxshl") ||
		alEqual(bname, "fxshr")) {
		return xaireRtFx(bname, vals, dgen)
	} else if alEqual(bname, "f64+") {
		return xaireCallRt("rt_b_f64_add", vals, st)
	} else if alEqual(bname, "f64-") {
		return xaireCallRt("rt_b_f64_sub", vals, st)
	} else if alEqual(bname, "f64*") {
		return xaireCallRt("rt_b_f64_mul", vals, st)
	} else if alEqual(bname, "f64/") {
		return xaireCallRt("rt_b_f64_div", vals, st)
	} else if alEqual(bname, "f64<") {
		return xaireCallRt("rt_b_f64_lt", vals, st)
	} else if alEqual(bname, "f64>") {
		return xaireCallRt("rt_b_f64_gt", vals, st)
	} else if alEqual(bname, "f64=") {
		return xaireCallRt("rt_b_f64_eq", vals, st)
	} else if alEqual(bname, "f64sqrt") {
		return xaireCallRt("rt_b_f64_sqrt", vals, st)
	} else if alEqual(bname, "reverse") {
		return xaireCallRt("rt_b_reverse", vals, st)
	} else {
		rname := xairePackedBuiltinLabel(bname, 0, nil)
		pspec := xairePackedRtSpec(rname)
		if (!(pspec == nil)) {
			return xaireCallPackedRt(rname, pspec, vals, st)
		} else {
			bspec := xaireByteOp(bname)
			if (bspec == nil) {
				return alValues(alSym("unknown"), nil)
			} else {
				return xaireCallByteOp(bspec, vals, st)
			}
		}
	}
}

// AIR SSA identifiers are strings. Symbol keys keep the result-count
// tables separate from every identifier the parser can introduce.
func xaireSaveResultCount(env XaaeEnvMap, kind AlSym, name string, count any) XaaeEnvMap {
	counts := alMapGetOr(env, kind, map[any]any{})
	return alPut(env, kind, alPut(counts, name, count))
}

// Looks up a recorded dynamic multi-value result count from an environment's symbol-keyed table.
func xaireReadResultCount(env XaaeEnvMap, kind AlSym, name string) any {
	counts := alGet(env, kind)
	if (counts == nil) {
		return nil
	} else {
		return alGet(counts, name)
	}
}

// Records the actual returned MV count for multi-destination calls so downstream `catch-result-count` attrs preserve arity.
func xaireSaveCallResultCount(dsts XaaeAnyList, rvals XaaeAnyList, env XaaeEnvMap) XaaeEnvMap {
	if ((dsts == nil) || (alTail(dsts) == nil)) {
		return env
	} else {
		return xaireSaveResultCount(
			env,
			alSym("xaire-call-results"),
			nth(0, alHead(dsts)),
			xaireListLen(rvals),
		)
	}
}

// Returns engine state with its Thread Context slot map replaced, preserving all other fields.
// local
func xaireStWithTc(st XaaeState, ntc XaaeMemMap) XaaeState {
	return []any{
		alVecRef(st, 0),
		alVecRef(st, 1),
		alVecRef(st, 2),
		alVecRef(st, 3),
		alVecRef(st, 4),
		alVecRef(st, 5),
		alVecRef(st, 6),
		alVecRef(st, 7),
		alVecRef(st, 8),
		alVecRef(st, 9),
		alVecRef(st, 10),
		alVecRef(st, 11),
		ntc,
		alVecRef(st, 13),
		alVecRef(st, 14),
		alVecRef(st, 15),
		alVecRef(st, 16),
		alVecRef(st, 17),
		alVecRef(st, 18),
		alVecRef(st, 19),
		alVecRef(st, 20),
		alVecRef(st, 21),
	}
}

// Scans a block's instruction vector for `l.clo.self` so `call.clo` distinguishes capture-loading lambdas from legacy arg-prepended ones.
func xaireInstsHasCloSelfP(insts XaaeAnyVec, i int64, n int64) bool {
	if (i >= n) {
		return nil
	} else if alEqual(nth(2, alVecRef(insts, i)), "l.clo.self") {
		return true
	} else {
		return xaireInstsHasCloSelfP(insts, alWrap((i + 1)), n)
	}
}

// Checks whether a parsed AIR function's entry block accesses its closure via `l.clo.self`.
func xaireFnUsesCloSelfP(fn XaaeAnyList) bool {
	eblk := alGet(nth(4, fn), nth(5, fn))
	if (eblk == nil) {
		return nil
	} else {
		insts := nth(3, eblk)
		return xaireInstsHasCloSelfP(insts, 0, alLen(insts))
	}
}

// Extracts the string error payload from a `(trap kind msg)` tuple for `xa-try`'s `#(err msg)` result.
func xaireTrapErrMsg(trapRes XaaeAnyList) string {
	m := nth(2, trapRes)
	if stringp(m) {
		return m
	} else {
		return xaireFormatVal(m)
	}
}

// Walks the call stack to locate the nearest enclosing `'try-frame` and its outer remainder.
func xaireFindTryFrame(cstk XaaeAnyList) any {
	if (cstk == nil) {
		return alValues(nil, nil)
	} else if alEq(alHead(alHead(cstk)), alSym("try-frame")) {
		return alValues(alHead(cstk), alTail(cstk))
	} else {
		return xaireFindTryFrame(alTail(cstk))
	}
}

// Restores saved caller state from a `'try-frame` while preserving live heap, TC, fuel, and cycle updates.
func xaireRestoreTrySt(tf XaaeAnyList, outerCstk XaaeAnyList, nastk XaaeArenaStack, ndgen XaaeGenSet, st XaaeState) XaaeState {
	return []any{
		nth(1, tf),
		nth(2, tf),
		nth(3, tf),
		nth(4, tf),
		outerCstk,
		nth(10, tf),
		nastk,
		xaireStNgen(st),
		ndgen,
		xaireStAgen(st),
		xaireStMem(st),
		xaireStHp(st),
		xaireStTc(st),
		xaireStFuel(st),
		xaireStCyc(st),
		xaireStData(st),
		xaireStFmap(st),
		xaireStChkf(st),
		xaireStNfid(st),
		nth(5, tf),
		xaireStAsize(st),
		nth(6, tf),
	}
}

// Unwinds arenas to a specific `'try-frame`'s saved depth and delivers `#(err msg)` to its continuation.
func xaireUnwindTrapFrame(trapRes XaaeAnyList, tf XaaeAnyList, outerCstk XaaeAnyList, st XaaeState) any {
	ua := xaireUnwindArenasTo(xaireStAstk(st), nth(11, tf), xaireStDgen(st))
	nastk := alHead(ua)
	ndgen := alTail(ua)
	stOut := xaireRestoreTrySt(tf, outerCstk, nastk, ndgen, st)
	errVec := xaireWrapArena([]any{alSym("err"), xaireTrapErrMsg(trapRes)}, nastk)
	return xaireReturnRvals([]any{errVec}, nth(7, tf), nth(9, tf), stOut)
}

// Catches non-fuel `'trap` outcomes into the nearest enclosing `'try-frame`; passes through `'done`, `'fact-fail`, `"fuel"`, and uncaught traps.
func xaireUnwindTrap(res XaaeAnyList, st XaaeState) (any, any) {
	if (pairp(res) && alEq(alHead(res), alSym("trap")) && (!(alEqual(nth(1, res), "fuel")))) {
		tf, outerCstk := xaireFindTryFrame(xaireStCstk(st))
		if (tf == nil) {
			return nil, res
		} else {
			return xaireUnwindTrapFrame(res, tf, outerCstk, st)
		}
	} else {
		return nil, res
	}
}

// Delivers runtime/builtin return values to the current call's destinations, or directly
// to the caller frame (popping stale catches and unwinding `'try-frame` boundaries) on tail calls.
func xaireReturnRvals(rvals XaaeAnyList, dsts XaaeAnyList, isTail bool, st XaaeState) (any, any) {
	fn := xaireStFn(st)
	blk := xaireStBlk(st)
	pc := xaireStPc(st)
	env := xaireStEnv(st)
	dgen := xaireStDgen(st)
	mem := xaireStMem(st)
	chkf := xaireStChkf(st)
	if (!alTruthy(isTail)) {
		ins := alVecRef(nth(3, blk), pc)
		facts := nth(4, ins)
		ok2, nenv := xaireBindDstsLoop(
	dsts,
	xaireFitMvVals(rvals, xaireListLen(dsts), nil),
	xaireSaveCallResultCount(dsts, rvals, env),
	facts,
	chkf,
	dgen,
	mem,
	nth(1, fn),
)
		if (ok2 == nil) {
			return xaireUnwindTrap(nenv, st)
		} else {
			return true, xaireStWithPc(st, fn, blk, alWrap((pc + 1)), nenv)
		}
	} else {
		cstk := xaireStCstk(st)
		if (cstk == nil) {
			return nil, alCons(alSym("done"), xaireReifyMemList(rvals, mem, dgen, nil))
		} else {
			fr := alHead(cstk)
			rgs := nth(8, fr)
			okrg, rvals1 := xaireApplyFrameRgs(rgs, rvals, dgen, mem)
			if alEq(alHead(fr), alSym("try-frame")) {
				if (okrg == nil) {
					return xaireUnwindTrapFrame(rvals1, fr, alTail(cstk), st)
				} else {
					ua := xaireUnwindArenasTo(xaireStAstk(st), nth(11, fr), dgen)
					nastk := alHead(ua)
					ndgen := alTail(ua)
					stOut := xaireRestoreTrySt(fr, alTail(cstk), nastk, ndgen, st)
					v0 := func() any { if pairp(rvals1) { return alHead(rvals1) }; return nil }()
					okVec := xaireWrapArena([]any{alSym("ok"), v0}, nastk)
					return xaireReturnRvals([]any{okVec}, nth(7, fr), nth(9, fr), stOut)
				}
			} else if (okrg == nil) {
				return xaireUnwindTrap(rvals1, st)
			} else if alEq(alHead(fr), alSym("root-rg")) {
				return nil, alCons(alSym("done"), xaireReifyMemList(rvals1, mem, dgen, nil))
			} else {
				rfn := nth(0, fr)
				rblk := nth(1, fr)
				rpc := nth(2, fr)
				renv := nth(3, fr)
				rdsts := nth(4, fr)
				rfid := nth(5, fr)
				rclo := nth(6, fr)
				nkstk := xaireDropCatchesForFrame(xaireStKstk(st), rfid)
				rins := alVecRef(nth(3, rblk), alWrap((rpc - 1)))
				rfacts := nth(4, rins)
				ok2, nenv := func() any {
	if (rdsts == nil) {
		return alValues(true, renv)
	} else {
		return xaireBindDstsLoop(
			rdsts,
			func() any { if alTruthy(nth(7, fr)) { return xaireFitMvVals(rvals1, xaireListLen(rdsts), nil) }; return rvals1 }(),
			xaireSaveCallResultCount(rdsts, rvals1, renv),
			rfacts,
			chkf,
			dgen,
			mem,
			nth(1, rfn),
		)
	}
}()
				if (ok2 == nil) {
					return xaireUnwindTrap(nenv, st)
				} else {
					return true, []any{
						rfn,
						rblk,
						rpc,
						nenv,
						alTail(cstk),
						nkstk,
						xaireStAstk(st),
						xaireStNgen(st),
						dgen,
						xaireStAgen(st),
						mem,
						xaireStHp(st),
						xaireStTc(st),
						(xaireStFuel(st) - 1),
						(xaireStCyc(st) + 1),
						xaireStData(st),
						xaireStFmap(st),
						chkf,
						alVecRef(st, 18),
						rfid,
						xaireStAsize(st),
						rclo,
					}
				}
			}
		}
	}
}

// Updates a raw-f64-struct (hk=120) or raw-i64-struct (hk=152) heap href per rt_vec_set_raw: preserves raw storage
// in a fresh virtual-heap copy for representable field writes (idx > 0), or materializes a boxed vector otherwise.
func xaireRawStructSet(addr any, hk int64, idxV any, repV any, opname string, st XaaeState) (any, any, any) {
	mem := xaireStMem(st)
	dgen := xaireStDgen(st)
	astk := xaireStAstk(st)
	totb := xaireHrefTotb(addr, mem)
	nfields := alDiv((totb - 8), 8)
	if (totb < 16) {
		return nil, []any{alSym("trap"), "type", alCat(opname, " expects vec or struct")}, st
	} else {
		oki, idx := xaireResolveIdx(idxV, nfields, opname)
		if (oki == nil) {
			return nil, idx, st
		} else {
			okv, drep := xaireDerefMem(repV, dgen, mem)
			if (okv == nil) {
				return nil, drep, st
			} else {
				isF64 := (hk == 120)
				rawOk := alAnd(
					(idx > 0),
					func() any {
						return func() any { if alTruthy(isF64) { return f64p(drep) }; return (numberp(drep) && (!f64p(drep)) && (drep >= xaireI64Min()) && (drep <= xaireI64Max())) }()
					},
				)
				if alTruthy(rawOk) {
					base := xaireStHp(st)
					nhp := (base + totb)
					m1 := xaireMemcpyWordsLoop(mem, base, addr, 0, totb)
					m2 := xaireMemStore(
						m1,
						(base + 8 + (idx * 8)),
						func() any { if alTruthy(isF64) { return "f64" }; return "i64" }(),
						func() any { if alTruthy(isF64) { return xaireMkF64(drep) }; return xaireMkI64(drep) }(),
					)
					agen0 := xaireStAgen(st)
					agen1 := func() any { if (astk == nil) { return agen0 }; return xaireRecordAllocGen(agen0, base, 0, totb, alHead(alHead(astk))) }()
					asize1 := alPut(xaireStAsize(st), base, totb)
					st1 := xaireStWithMem(st, xaireStPc(st), xaireStEnv(st), agen1, m2, nhp, xaireStTc(st), 0, asize1)
					return true, xaireMkHref(base, 5), st1
				} else {
					tagV := xaireMemLoad(mem, (addr + 8), "val")
					fs := alCons(tagV, xaireHrefRawStructFields(mem, addr, 16, totb, isF64, nil))
					nv := xaireListToVec(xaireListSet(fs, idx, repV))
					return true, xaireWrapArena(nv, astk), st
				}
			}
		}
	}
}

// Executes rt_b_vec_set / rt_fbip_vec_set / rt_b_put with virtual-heap state updates for raw-struct hrefs,
// delegating all other receivers to xaire-call-rt.
// !caps: !try
func xaireExecVecSetOrPut(rname string, vals XaaeAnyList, dsts XaaeAnyList, isTail bool, st XaaeState) (any, any) {
	if (xaireListLen(vals) == 3) {
		okd, dv := xaireDerefLiveHref(nth(0, vals), xaireStDgen(st), xaireStAgen(st))
		if (okd == nil) {
			return nil, dv
		} else if (alTruthy(xaireTagHeadP(dv, alSym("xaire-href"))) &&
			(nth(2, dv) == 5) &&
			(!(xaireStMem(st) == nil))) {
			addr := nth(1, dv)
			hk := xaireHrefHdrKind(addr, xaireStMem(st))
			if (alEqual(hk, 120) || alEqual(hk, 152)) {
				oks, res, st1 := xaireRawStructSet(addr, hk, nth(1, vals), nth(2, vals), rname, st)
				if (oks == nil) {
					return nil, res
				} else {
					return xaireReturnRvals([]any{res}, dsts, isTail, st1)
				}
			} else {
				okr, rvals := xaireCallRt(rname, vals, st)
				if (okr == nil) {
					return nil, rvals
				} else {
					return xaireReturnRvals(rvals, dsts, isTail, st)
				}
			}
		} else {
			okr, rvals := xaireCallRt(rname, vals, st)
			if (okr == nil) {
				return nil, rvals
			} else {
				return xaireReturnRvals(rvals, dsts, isTail, st)
			}
		}
	} else {
		okr, rvals := xaireCallRt(rname, vals, st)
		if (okr == nil) {
			return nil, rvals
		} else {
			return xaireReturnRvals(rvals, dsts, isTail, st)
		}
	}
}

// Executes `rt_b_write_stdout` / `__xa_b_write-stdout`, emitting raw bytes to stdout (or capturing into TC slot -3 in self-tests) and returning `t`.
// !caps: !io
func xaireExecWriteStdout(vals XaaeAnyList, dsts XaaeAnyList, isTail bool, st XaaeState) (any, any) {
	if (!(xaireListLen(vals) == 1)) {
		return nil, []any{alSym("trap"), "arity", "rt_b_write_stdout expects 1 arg"}
	} else {
		okd, dv := xaireDeref(nth(0, vals), xaireStDgen(st))
		if (okd == nil) {
			return nil, dv
		} else if (!stringp(dv)) {
			return nil, []any{alSym("trap"), "type", "rt_b_write_stdout expects string"}
		} else {
			tc := xaireStTc(st)
			cap_2 := alGet(tc, -3)
			st1 := func() any {
				if (pairp(cap_2) && alEq(alHead(cap_2), alSym("capture"))) {
					return xaireStWithTc(st, alPut(tc, -3, alCons(alSym("capture"), alCons(dv, alTail(cap_2)))))
				} else {
					writeStdout(dv)
					return st
				}
			}()
			okr, res := xaireReturnRvals([]any{true}, dsts, isTail, st1)
			if (!(okr == nil)) {
				return true, res
			} else {
				return nil, []any{alSym("xaire-halt"), res, xaireStTc(st1)}
			}
		}
	}
}

// Executes `rt_b_xa_try` / `__xa_b_xa-try`: validates closure before installing a `'try-frame` catch barrier and invokes the 0-arg thunk.
// !caps: (!io !try)
func xaireExecXaTry(vals XaaeAnyList, dsts XaaeAnyList, isTail bool, st XaaeState) (any, any) {
	if (!(xaireListLen(vals) == 1)) {
		return nil, []any{alSym("trap"), "arity", "rt_b_xa_try expects 1 arg"}
	} else {
		cloV := nth(0, vals)
		ok, dc := xaireDeref(cloV, xaireStDgen(st))
		if (ok == nil) {
			return nil, dc
		} else if (!(alTruthy(xaireTagHeadP(dc, alSym("xaire-clo"))))) {
			return nil, []any{alSym("trap"), "type", "xa-try expects a 0-arg function"}
		} else {
			nfid := xaireStNfid(st)
			tryFid := nfid
			astk := xaireStAstk(st)
			tf := []any{
				alSym("try-frame"),
				xaireStFn(st),
				xaireStBlk(st),
				xaireStPc(st),
				xaireStEnv(st),
				xaireStCfid(st),
				xaireStCurClo(st),
				dsts,
				nil,
				isTail,
				xaireStKstk(st),
				xaireListLen(astk),
			}
			stTry := []any{
				xaireStFn(st),
				xaireStBlk(st),
				xaireStPc(st),
				xaireStEnv(st),
				alCons(tf, xaireStCstk(st)),
				nil,
				astk,
				xaireStNgen(st),
				xaireStDgen(st),
				xaireStAgen(st),
				xaireStMem(st),
				xaireStHp(st),
				xaireStTc(st),
				xaireStFuel(st),
				xaireStCyc(st),
				xaireStData(st),
				xaireStFmap(st),
				xaireStChkf(st),
				(nfid + 1),
				tryFid,
				xaireStAsize(st),
				xaireStCurClo(st),
			}
			okc, res := xaireExecCloCall(cloV, nil, nil, true, stTry)
			if (!(okc == nil)) {
				return true, res
			} else {
				return xaireUnwindTrap(res, stTry)
			}
		}
	}
}

// Evaluates `rt_b_force` by invoking the future's wrapped closure thunk in either tail or non-tail position.
// !caps: (!io !try)
func xaireExecForce(vals XaaeAnyList, dsts XaaeAnyList, isTail bool, st XaaeState) (any, any) {
	if (!(xaireListLen(vals) == 1)) {
		return nil, []any{alSym("trap"), "arity", "rt_b_force expects 1 arg"}
	} else {
		okd, dv := xaireDeref(nth(0, vals), xaireStDgen(st))
		if (okd == nil) {
			return nil, dv
		} else if (!(alTruthy(xaireTagHeadP(dv, alSym("xaire-fut"))))) {
			return nil, []any{
				alSym("trap"),
				"type",
				alCat("rt_b_force: expected future, got ", xaireFormatVal(nth(0, vals))),
			}
		} else {
			cstk0 := xaireStCstk(st)
			fid0 := func() any { if alTruthy(isTail) { return xaireStCfid(st) }; return xaireStNfid(st) }()
			okc, nst := xaireExecCloCall(nth(1, dv), nil, dsts, isTail, st)
			if (okc == nil) {
				return okc, nst
			} else if alTruthy(isTail) {
				return true, xairePushTaskRec(
					nst,
					func() any { if pairp(cstk0) { return alHead(cstk0) }; return nil }(),
					fid0,
				)
			} else if (pairp(xaireStCstk(nst)) &&
				(!(alEq(xaireStCstk(nst), cstk0))) &&
				alEq(alTail(xaireStCstk(nst)), cstk0)) {
				return true, xairePushTaskRec(nst, alHead(xaireStCstk(nst)), fid0)
			} else {
				return true, nst
			}
		}
	}
}

// True when frame record fr is still on the call stack (compared by identity), i.e. the task returning through it
// has not returned or unwound yet; a nil record (a tail-forced task of the entry frame) stays live.
func xaireFrameLiveP(fr any, cstk XaaeAnyList) bool {
	if (fr == nil) {
		return true
	} else if (cstk == nil) {
		return nil
	} else if alEq(alHead(cstk), fr) {
		return true
	} else {
		return xaireFrameLiveP(fr, alTail(cstk))
	}
}

// Drops task records (innermost first) whose task already returned or unwound.
func xaireLiveTaskRecs(recs XaaeAnyList, cstk XaaeAnyList) XaaeAnyList {
	if (recs == nil) {
		return nil
	} else if alTruthy(xaireFrameLiveP(alHead(alHead(recs)), cstk)) {
		return recs
	} else {
		return xaireLiveTaskRecs(alTail(recs), cstk)
	}
}

// Records a forced future body as a task in TC slot -4: (return-frame . first-frame-id), so arenas it opens get the
// compiled runtime's fresh per-task with-arena budget (xaire-task-arena-depth).
func xairePushTaskRec(st XaaeState, fr any, fid int64) XaaeState {
	tc := xaireStTc(st)
	live := xaireLiveTaskRecs(alMapGetOr(tc, -4, nil), xaireStCstk(st))
	return xaireStWithTc(st, alPut(tc, -4, alCons(alCons(fr, fid), live)))
}

// Counts arena entries opened by frames with id >= fid (the frames of the innermost live task).
func xaireCountArenasFrom(astk XaaeArenaStack, fid int64, acc int64) int64 {
	if (astk == nil) {
		return acc
	} else if (alTail(alHead(astk)) >= fid) {
		return xaireCountArenasFrom(alTail(astk), fid, alWrap((acc + 1)))
	} else {
		return xaireCountArenasFrom(alTail(astk), fid, acc)
	}
}

// Depth that counts toward the 64-level with-arena limit: all open arenas, or inside a forced future body only the
// ones opened since that task began (the compiled runtime gives every task a fresh budget).
func xaireTaskArenaDepth(astk XaaeArenaStack, cstk XaaeAnyList, tc XaaeMemMap) int64 {
	n := xaireListLen(astk)
	if (n < 64) {
		return n
	} else {
		recs := xaireLiveTaskRecs(alMapGetOr(tc, -4, nil), cstk)
		if (recs == nil) {
			return n
		} else {
			return xaireCountArenasFrom(astk, alTail(alHead(recs)), 0)
		}
	}
}

// Dispatches closure calls to AIR module functions (matching explicit, captured, or self-passing
// arity) or to `__xa_b_*` builtin routines.
// !caps: (!io !try)
func xaireExecCloCall(cloV any, callArgs XaaeAnyList, dsts XaaeAnyList, isTail bool, st XaaeState) any {
	ok, dc := xaireDeref(cloV, xaireStDgen(st))
	if (ok == nil) {
		return alValues(nil, dc)
	} else if (!(alTruthy(xaireTagHeadP(dc, alSym("xaire-clo"))))) {
		return alValues(nil, []any{alSym("trap"), "type", alCat("call.clo: expected closure, got ", xaireFormatVal(cloV))})
	} else {
		cname := nth(1, dc)
		caps := nth(2, dc)
		isBclo := (pairp(alTail(alTail(alTail(dc)))) && alEq(nth(3, dc), alSym("builtin")))
		callee := func() any { if alTruthy(isBclo) { return nil }; return alGet(xaireStFmap(st), cname) }()
		if (!(callee == nil)) {
			nparams := xaireListLen(nth(2, callee))
			ncaps := xaireListLen(caps)
			nargs := xaireListLen(callArgs)
			if (nparams == nargs) {
				return xaireExecCallClo(callee, callArgs, cloV, dsts, isTail, st)
			} else if ((ncaps > 0) && (!alTruthy(xaireFnUsesCloSelfP(callee))) && (nparams == (ncaps + nargs))) {
				return xaireExecCallClo(callee, xaireAppend(caps, callArgs), cloV, dsts, isTail, st)
			} else if ((ncaps > 0) && (!alTruthy(xaireFnUsesCloSelfP(callee))) && (nparams == (1 + nargs))) {
				return xaireExecCallClo(callee, alCons(dc, callArgs), cloV, dsts, isTail, st)
			} else {
				return alValues(nil, []any{alSym("trap"), "arity", alCat("call.clo arity mismatch to ", cname)})
			}
		} else {
			bargs := xaireAppend(caps, callArgs)
			if alEqual(cname, "write-stdout") {
				return xaireExecWriteStdout(bargs, dsts, isTail, st)
			} else if alEqual(cname, "xa-try") {
				return xaireExecXaTry(bargs, dsts, isTail, st)
			} else if alEqual(cname, "force") {
				return xaireExecForce(bargs, dsts, isTail, st)
			} else if alEqual(cname, "vec-set") {
				return xaireExecVecSetOrPut("rt_b_vec_set", bargs, dsts, isTail, st)
			} else if alEqual(cname, "put") {
				return xaireExecVecSetOrPut("rt_b_put", bargs, dsts, isTail, st)
			} else if alEqual(cname, "funcall") {
				if (bargs == nil) {
					return alValues(nil, []any{alSym("trap"), "arity", "rt_b_funcall expects closure"})
				} else {
					return xaireExecCloCall(alHead(bargs), alTail(bargs), dsts, isTail, st)
				}
			} else if alEqual(cname, "apply") {
				if ((bargs == nil) || (alTail(bargs) == nil)) {
					return alValues(nil, []any{alSym("trap"), "arity", "rt_b_apply expects closure and args"})
				} else {
					oka, args := xaireFlattenApplyArgs(alTail(bargs), xaireStDgen(st), xaireStMem(st), nil)
					if alTruthy(oka) {
						return xaireExecCloCall(alHead(bargs), args, dsts, isTail, st)
					} else {
						return alValues(nil, args)
					}
				}
			} else {
				okb, rvals := xaireCallBuiltinVals(cname, bargs, st)
				if alEq(okb, alSym("unknown")) {
					return alValues(nil, []any{alSym("trap"), "user", alCat("call.clo: unknown closure target ", cname)})
				} else if (okb == nil) {
					return alValues(nil, rvals)
				} else {
					return xaireReturnRvals(rvals, dsts, isTail, st)
				}
			}
		}
	}
}

// Dereferences and flattens the trailing proper-list argument of `rt_b_apply` into individual call arguments.
func xaireFlattenApplyTail(xs any, dgen XaaeGenSet, mem XaaeMemMap, acc XaaeAnyList) any {
	ok, dv := xaireDerefMem(xs, dgen, mem)
	if (ok == nil) {
		return alValues(nil, dv)
	} else if (dv == nil) {
		return alValues(true, reverse(acc))
	} else if (pairp(dv) && (!alTruthy(xaireRawP(dv))) && (!alTruthy(xaireSpecialValP(dv)))) {
		ok1, el := xaireDeref(alHead(dv), dgen)
		if (ok1 == nil) {
			return alValues(nil, el)
		} else {
			return xaireFlattenApplyTail(alTail(dv), dgen, mem, alCons(el, acc))
		}
	} else {
		return alValues(nil, []any{alSym("trap"), "type", "rt_b_apply expects proper list"})
	}
}

// Collects leading positional arguments and appends the flattened final list argument for `rt_b_apply`.
func xaireFlattenApplyArgs(args XaaeAnyList, dgen XaaeGenSet, mem XaaeMemMap, acc XaaeAnyList) any {
	if (args == nil) {
		return alValues(nil, []any{alSym("trap"), "arity", "rt_b_apply expects closure and list"})
	} else if (alTail(args) == nil) {
		return xaireFlattenApplyTail(alHead(args), dgen, mem, acc)
	} else {
		return xaireFlattenApplyArgs(alTail(args), dgen, mem, alCons(alHead(args), acc))
	}
}

// Main instruction dispatcher executing one AIR-H or AIR-L non-terminator instruction and returning updated state or a trap.
// local
// !caps: (!io !try)
func xaireExecInst(inst XaaeAnyList, st XaaeState) any {
	dsts := nth(1, inst)
	op := nth(2, inst)
	args := nth(3, inst)
	facts := nth(4, inst)
	fn := xaireStFn(st)
	blk := xaireStBlk(st)
	pc := xaireStPc(st)
	env := xaireStEnv(st)
	vt := nth(6, fn)
	astk := xaireStAstk(st)
	ngen := xaireStNgen(st)
	dgen := xaireStDgen(st)
	mem := xaireStMem(st)
	chkf := xaireStChkf(st)
	mdata := xaireStData(st)
	fmap := xaireStFmap(st)
	__xar_case_k := alHead(inst)
	switch __xar_case_k {
	case alSym("h.const"):
		if (args == nil) {
			return alValues(nil, []any{alSym("trap"), "arity", "h.const expects 1 arg"})
		} else {
			op0 := nth(0, args)
			t0 := alHead(op0)
			if alEq(t0, alSym("imm-i")) {
				ok2, nenv := xaireBindDstsLoop(dsts, []any{nth(1, op0)}, env, facts, chkf, dgen, mem, nth(1, fn))
				if (ok2 == nil) {
					return alValues(nil, nenv)
				} else {
					return alValues(true, xaireStWithPc(st, fn, blk, alWrap((pc + 1)), nenv))
				}
			} else if alEq(t0, alSym("imm-f")) {
				ok2, nenv := xaireBindDstsLoop(dsts, []any{nth(1, op0)}, env, facts, chkf, dgen, mem, nth(1, fn))
				if (ok2 == nil) {
					return alValues(nil, nenv)
				} else {
					return alValues(true, xaireStWithPc(st, fn, blk, alWrap((pc + 1)), nenv))
				}
			} else {
				ok, vals := xaireEvalOps(args, env, mdata, vt)
				if (ok == nil) {
					return alValues(nil, vals)
				} else {
					ok2, nenv := xaireBindDstsLoop(dsts, vals, env, facts, chkf, dgen, mem, nth(1, fn))
					if (ok2 == nil) {
						return alValues(nil, nenv)
					} else {
						return alValues(true, xaireStWithPc(st, fn, blk, alWrap((pc + 1)), nenv))
					}
				}
			}
		}
	case alSym("h.null?"):
		if (xaireListLen(args) < 1) {
			return alValues(nil, []any{alSym("trap"), "arity", "h.null? expects 1 arg"})
		} else {
			ok, vals := xaireEvalOps(args, env, mdata, vt)
			if (ok == nil) {
				return alValues(nil, vals)
			} else {
				okd, dv := xaireDerefMem(nth(0, vals), dgen, mem)
				if (okd == nil) {
					return alValues(nil, dv)
				} else {
					ok2, nenv := xaireBindDstsLoop(dsts, []any{xaireMkB1((dv == nil))}, env, facts, chkf, dgen, mem, nth(1, fn))
					if (ok2 == nil) {
						return alValues(nil, nenv)
					} else {
						return alValues(true, xaireStWithPc(st, fn, blk, alWrap((pc + 1)), nenv))
					}
				}
			}
		}
	case alSym("h.is"):
		if ((xaireListLen(args) < 2) || (!(alEq(alHead(nth(0, args)), alSym("imm-kind"))))) {
			return alValues(nil, []any{alSym("trap"), "arity", "h.is expects kind and val"})
		} else {
			kname := nth(1, nth(0, args))
			ok, vals := xaireEvalOps(alTail(args), env, mdata, vt)
			if (ok == nil) {
				return alValues(nil, vals)
			} else {
				okk, res := xaireValIsKindP(nth(0, vals), kname, dgen, mem)
				if (okk == nil) {
					return alValues(nil, res)
				} else {
					ok2, nenv := xaireBindDstsLoop(dsts, []any{xaireMkB1(res)}, env, facts, chkf, dgen, mem, nth(1, fn))
					if (ok2 == nil) {
						return alValues(nil, nenv)
					} else {
						return alValues(true, xaireStWithPc(st, fn, blk, alWrap((pc + 1)), nenv))
					}
				}
			}
		}
	case alSym("h.check"):
		if ((xaireListLen(args) < 2) || (!(alEq(alHead(nth(0, args)), alSym("imm-kind"))))) {
			return alValues(nil, []any{alSym("trap"), "arity", "h.check expects kind and val"})
		} else {
			kname := nth(1, nth(0, args))
			ok, vals := xaireEvalOps(alTail(args), env, mdata, vt)
			if (ok == nil) {
				return alValues(nil, vals)
			} else {
				okk, res := xaireValIsKindP(nth(0, vals), kname, dgen, mem)
				if (okk == nil) {
					return alValues(nil, res)
				} else if (res == nil) {
					return alValues(nil, []any{alSym("trap"), "type", alCat("h.check failed: expected ", kname)})
				} else {
					ok2, nenv := xaireBindDstsLoop(dsts, vals, env, facts, chkf, dgen, mem, nth(1, fn))
					if (ok2 == nil) {
						return alValues(nil, nenv)
					} else {
						return alValues(true, xaireStWithPc(st, fn, blk, alWrap((pc + 1)), nenv))
					}
				}
			}
		}
	case alSym("h.refine"):
		if ((xaireListLen(args) < 2) || (!(alEq(alHead(nth(1, args)), alSym("imm-fact"))))) {
			return alValues(nil, []any{alSym("trap"), "arity", "h.refine expects val and fact"})
		} else {
			rfact := nth(1, nth(1, args))
			ok, val0 := xaireEvalOp(nth(0, args), env, mdata, vt)
			if (ok == nil) {
				return alValues(nil, val0)
			} else {
				okc, err := func() any { if alTruthy(chkf) { return xaireCheckFact(val0, rfact, env, dgen, mem, alCat(nth(1, fn), " h.refine")) }; return alValues(true, nil) }()
				if (okc == nil) {
					return alValues(nil, err)
				} else {
					ok2, nenv := xaireBindDstsLoop(dsts, []any{val0}, env, facts, chkf, dgen, mem, nth(1, fn))
					if (ok2 == nil) {
						return alValues(nil, nenv)
					} else {
						return alValues(true, xaireStWithPc(st, fn, blk, alWrap((pc + 1)), nenv))
					}
				}
			}
		}
	case alSym("h.add"), alSym("h.sub"), alSym("h.mul"), alSym("h.div"), alSym("h.mod"):
		if (xaireListLen(args) < 2) {
			return alValues(nil, []any{alSym("trap"), "arity", alCat(op, " expects 2 args")})
		} else {
			ok, vals := xaireEvalOps(args, env, mdata, vt)
			if (ok == nil) {
				return alValues(nil, vals)
			} else {
				ok1, dv0 := xaireDerefMem(nth(0, vals), dgen, mem)
				if (ok1 == nil) {
					return alValues(nil, dv0)
				} else {
					ok2, dv1 := xaireDerefMem(nth(1, vals), dgen, mem)
					if (ok2 == nil) {
						return alValues(nil, dv1)
					} else {
						ok3, res := xaireEvalHNumOp(op, dv0, dv1, astk)
						if (ok3 == nil) {
							return alValues(nil, res)
						} else {
							ok4, nenv := xaireBindDstsLoop(dsts, []any{res}, env, facts, chkf, dgen, mem, nth(1, fn))
							if (ok4 == nil) {
								return alValues(nil, nenv)
							} else {
								return alValues(true, xaireStWithPc(st, fn, blk, alWrap((pc + 1)), nenv))
							}
						}
					}
				}
			}
		}
	case alSym("h.fx.add"), alSym("h.fx.sub"), alSym("h.fx.mul"), alSym("h.fx.div"), alSym("h.fx.mod"), alSym("h.fx.and"), alSym("h.fx.or"), alSym("h.fx.xor"), alSym("h.fx.shl"), alSym("h.fx.shr"):
		if (xaireListLen(args) < 2) {
			return alValues(nil, []any{alSym("trap"), "arity", alCat(op, " expects 2 args")})
		} else {
			ok, vals := xaireEvalOps(args, env, mdata, vt)
			if (ok == nil) {
				return alValues(nil, vals)
			} else {
				okd, dvals := xaireDerefList(vals, dgen, nil)
				if (okd == nil) {
					return alValues(nil, dvals)
				} else {
					ok3, res := xaireEvalHFxOp(op, nth(0, dvals), nth(1, dvals))
					if (ok3 == nil) {
						return alValues(nil, res)
					} else {
						ok4, nenv := xaireBindDstsLoop(dsts, []any{res}, env, facts, chkf, dgen, mem, nth(1, fn))
						if (ok4 == nil) {
							return alValues(nil, nenv)
						} else {
							return alValues(true, xaireStWithPc(st, fn, blk, alWrap((pc + 1)), nenv))
						}
					}
				}
			}
		}
	case alSym("h.lt"), alSym("h.le"), alSym("h.gt"), alSym("h.ge"), alSym("h.num.eq"), alSym("h.fx.eq"), alSym("h.fx.lt"), alSym("h.fx.le"), alSym("h.fx.gt"), alSym("h.fx.ge"), alSym("h.eq"), alSym("h.ne"), alSym("h.equal"):
		if (xaireListLen(args) < 2) {
			return alValues(nil, []any{alSym("trap"), "arity", alCat(op, " expects 2 args")})
		} else {
			ok, vals := xaireEvalOps(args, env, mdata, vt)
			if (ok == nil) {
				return alValues(nil, vals)
			} else {
				okd, dvals := xaireDerefList(vals, dgen, nil)
				if (okd == nil) {
					return alValues(nil, dvals)
				} else {
					ok3, res := xaireEvalHCmp(op, nth(0, dvals), nth(1, dvals), dgen, mem)
					if (ok3 == nil) {
						return alValues(nil, res)
					} else {
						ok4, nenv := xaireBindDstsLoop(dsts, []any{res}, env, facts, chkf, dgen, mem, nth(1, fn))
						if (ok4 == nil) {
							return alValues(nil, nenv)
						} else {
							return alValues(true, xaireStWithPc(st, fn, blk, alWrap((pc + 1)), nenv))
						}
					}
				}
			}
		}
	case alSym("h.f64.box"):
		if (xaireListLen(args) < 1) {
			return alValues(nil, []any{alSym("trap"), "arity", "h.f64.box expects 1 arg"})
		} else {
			ok, vals := xaireEvalOps(args, env, mdata, vt)
			if (ok == nil) {
				return alValues(nil, vals)
			} else {
				fv := xaireUnwrapF64(nth(0, vals))
				if (!f64p(fv)) {
					return alValues(nil, []any{alSym("trap"), "type", "h.f64.box expects f64"})
				} else {
					res := xaireWrapArena(fv, astk)
					ok2, nenv := xaireBindDstsLoop(dsts, []any{res}, env, facts, chkf, dgen, mem, nth(1, fn))
					if (ok2 == nil) {
						return alValues(nil, nenv)
					} else {
						return alValues(true, xaireStWithPc(st, fn, blk, alWrap((pc + 1)), nenv))
					}
				}
			}
		}
	case alSym("h.f64.unbox"):
		if (xaireListLen(args) < 1) {
			return alValues(nil, []any{alSym("trap"), "arity", "h.f64.unbox expects 1 arg"})
		} else {
			ok, vals := xaireEvalOps(args, env, mdata, vt)
			if (ok == nil) {
				return alValues(nil, vals)
			} else {
				okd, dv := xaireDerefMem(nth(0, vals), dgen, mem)
				if (okd == nil) {
					return alValues(nil, dv)
				} else {
					fv := func() any {
						if f64p(dv) {
							return dv
						} else if numberp(dv) {
							return f64(dv)
						} else {
							return nil
						}
					}()
					if (!f64p(fv)) {
						return alValues(nil, []any{alSym("trap"), "type", "h.f64.unbox expects boxed f64 or int"})
					} else {
						ok2, nenv := xaireBindDstsLoop(dsts, []any{xaireMkF64(fv)}, env, facts, chkf, dgen, mem, nth(1, fn))
						if (ok2 == nil) {
							return alValues(nil, nenv)
						} else {
							return alValues(true, xaireStWithPc(st, fn, blk, alWrap((pc + 1)), nenv))
						}
					}
				}
			}
		}
	case alSym("h.cons"):
		if (xaireListLen(args) < 2) {
			return alValues(nil, []any{alSym("trap"), "arity", "h.cons expects 2 args"})
		} else {
			ok, vals := xaireEvalOps(args, env, mdata, vt)
			if (ok == nil) {
				return alValues(nil, vals)
			} else {
				res := xaireWrapArena(alCons(nth(0, vals), nth(1, vals)), astk)
				ok2, nenv := xaireBindDstsLoop(dsts, []any{res}, env, facts, chkf, dgen, mem, nth(1, fn))
				if (ok2 == nil) {
					return alValues(nil, nenv)
				} else {
					return alValues(true, xaireStWithPc(st, fn, blk, alWrap((pc + 1)), nenv))
				}
			}
		}
	case alSym("h.car"), alSym("h.cdr"):
		if (xaireListLen(args) < 1) {
			return alValues(nil, []any{alSym("trap"), "arity", alCat(op, " expects 1 arg")})
		} else {
			ok, vals := xaireEvalOps(args, env, mdata, vt)
			if (ok == nil) {
				return alValues(nil, vals)
			} else {
				okd, dv := xaireDerefMem(nth(0, vals), dgen, mem)
				if (okd == nil) {
					return alValues(nil, dv)
				} else if (dv == nil) {
					ok2, nenv := xaireBindDstsLoop(dsts, []any{nil}, env, facts, chkf, dgen, mem, nth(1, fn))
					if (ok2 == nil) {
						return alValues(nil, nenv)
					} else {
						return alValues(true, xaireStWithPc(st, fn, blk, alWrap((pc + 1)), nenv))
					}
				} else if ((!pairp(dv)) || alTruthy(xaireRawP(dv)) || alTruthy(xaireSpecialValP(dv))) {
					return alValues(nil, []any{alSym("trap"), "type", alCat(op, ": expected pair")})
				} else {
					res := func() any { if alEqual(op, "h.car") { return alHead(dv) }; return alTail(dv) }()
					ok2, nenv := xaireBindDstsLoop(dsts, []any{res}, env, facts, chkf, dgen, mem, nth(1, fn))
					if (ok2 == nil) {
						return alValues(nil, nenv)
					} else {
						return alValues(true, xaireStWithPc(st, fn, blk, alWrap((pc + 1)), nenv))
					}
				}
			}
		}
	case alSym("h.vec.new"):
		ok, vals := xaireEvalOps(args, env, mdata, vt)
		if (ok == nil) {
			return alValues(nil, vals)
		} else {
			res := xaireWrapArena(xaireListToVec(vals), astk)
			ok2, nenv := xaireBindDstsLoop(dsts, []any{res}, env, facts, chkf, dgen, mem, nth(1, fn))
			if (ok2 == nil) {
				return alValues(nil, nenv)
			} else {
				return alValues(true, xaireStWithPc(st, fn, blk, alWrap((pc + 1)), nenv))
			}
		}
	case alSym("h.vec.len"):
		if (xaireListLen(args) < 1) {
			return alValues(nil, []any{alSym("trap"), "arity", "h.vec.len expects 1 arg"})
		} else {
			ok, vals := xaireEvalOps(args, env, mdata, vt)
			if (ok == nil) {
				return alValues(nil, vals)
			} else {
				okd, dv := xaireDeref(nth(0, vals), dgen)
				if (okd == nil) {
					return alValues(nil, dv)
				} else if vecp(dv) {
					ok2, nenv := xaireBindDstsLoop(dsts, []any{alLen(dv)}, env, facts, chkf, dgen, mem, nth(1, fn))
					if (ok2 == nil) {
						return alValues(nil, nenv)
					} else {
						return alValues(true, xaireStWithPc(st, fn, blk, alWrap((pc + 1)), nenv))
					}
				} else if alTruthy(xaireTagHeadP(dv, alSym("xaire-struct"))) {
					ok2, nenv := xaireBindDstsLoop(
	dsts,
	[]any{xaireListLen(nth(2, dv))},
	env,
	facts,
	chkf,
	dgen,
	mem,
	nth(1, fn),
)
					if (ok2 == nil) {
						return alValues(nil, nenv)
					} else {
						return alValues(true, xaireStWithPc(st, fn, blk, alWrap((pc + 1)), nenv))
					}
				} else if (alTruthy(xaireTagHeadP(dv, alSym("xaire-href"))) && (nth(2, dv) == 5)) {
					addr := nth(1, dv)
					hk := xaireHrefHdrKind(addr, mem)
					vlen := func() any {
						if (numberp(hk) && (hk == 104)) {
							return xaireUnwrapInt(xaireMemLoad(mem, (addr + 8), "i64"))
						} else if (numberp(hk) && ((hk == 120) || (hk == 152))) {
							return alDiv((xaireHrefTotb(addr, mem) - 8), 8)
						} else {
							return nil
						}
					}()
					if (vlen == nil) {
						return alValues(nil, []any{alSym("trap"), "type", "h.vec.len expects vec or struct"})
					} else {
						ok2, nenv := xaireBindDstsLoop(dsts, []any{vlen}, env, facts, chkf, dgen, mem, nth(1, fn))
						if (ok2 == nil) {
							return alValues(nil, nenv)
						} else {
							return alValues(true, xaireStWithPc(st, fn, blk, alWrap((pc + 1)), nenv))
						}
					}
				} else {
					return alValues(nil, []any{alSym("trap"), "type", "h.vec.len expects vec or struct"})
				}
			}
		}
	case alSym("h.vec.ref"):
		if (xaireListLen(args) < 2) {
			return alValues(nil, []any{alSym("trap"), "arity", "h.vec.ref expects 2 args"})
		} else {
			ok, vals := xaireEvalOps(args, env, mdata, vt)
			if (ok == nil) {
				return alValues(nil, vals)
			} else {
				okd, dv := xaireDeref(nth(0, vals), dgen)
				if (okd == nil) {
					return alValues(nil, dv)
				} else if vecp(dv) {
					oki, idx := xaireResolveIdx(nth(1, vals), alLen(dv), "h.vec.ref")
					if (oki == nil) {
						return alValues(nil, idx)
					} else {
						ok2, nenv := xaireBindDstsLoop(dsts, []any{alVecRef(dv, idx)}, env, facts, chkf, dgen, mem, nth(1, fn))
						if (ok2 == nil) {
							return alValues(nil, nenv)
						} else {
							return alValues(true, xaireStWithPc(st, fn, blk, alWrap((pc + 1)), nenv))
						}
					}
				} else if alTruthy(xaireTagHeadP(dv, alSym("xaire-struct"))) {
					fs := nth(2, dv)
					oki, idx := xaireResolveIdx(nth(1, vals), xaireListLen(fs), "h.vec.ref")
					if (oki == nil) {
						return alValues(nil, idx)
					} else {
						ok2, nenv := xaireBindDstsLoop(dsts, []any{nth(idx, fs)}, env, facts, chkf, dgen, mem, nth(1, fn))
						if (ok2 == nil) {
							return alValues(nil, nenv)
						} else {
							return alValues(true, xaireStWithPc(st, fn, blk, alWrap((pc + 1)), nenv))
						}
					}
				} else if (alTruthy(xaireTagHeadP(dv, alSym("xaire-href"))) && (nth(2, dv) == 5)) {
					addr := nth(1, dv)
					hk := xaireHrefHdrKind(addr, mem)
					if (numberp(hk) && (hk == 104)) {
						vlen := xaireUnwrapInt(xaireMemLoad(mem, (addr + 8), "i64"))
						oki, idx := xaireResolveIdx(nth(1, vals), vlen, "h.vec.ref")
						if (oki == nil) {
							return alValues(nil, idx)
						} else {
							ok2, nenv := xaireBindDstsLoop(
	dsts,
	[]any{xaireMemLoad(mem, (addr + 16 + (idx * 8)), "val")},
	env,
	facts,
	chkf,
	dgen,
	mem,
	nth(1, fn),
)
							if (ok2 == nil) {
								return alValues(nil, nenv)
							} else {
								return alValues(true, xaireStWithPc(st, fn, blk, alWrap((pc + 1)), nenv))
							}
						}
					} else if (numberp(hk) && ((hk == 120) || (hk == 152))) {
						nfields := alDiv((xaireHrefTotb(addr, mem) - 8), 8)
						oki, idx := xaireResolveIdx(nth(1, vals), nfields, "h.vec.ref")
						if (oki == nil) {
							return alValues(nil, idx)
						} else {
							rv := func() any {
								if (idx == 0) {
									return xaireMemLoad(mem, (addr + 8), "val")
								} else if (hk == 120) {
									return xaireWrapArena(xaireUnwrapF64(xaireMemLoad(mem, (addr + 16 + ((idx - 1) * 8)), "f64")), astk)
								} else {
									iv := xaireUnwrapInt(xaireMemLoad(mem, (addr + 16 + ((idx - 1) * 8)), "i64"))
									if alTruthy(xaireFixnumP(iv)) {
										return iv
									} else {
										return xaireWrapArena(iv, astk)
									}
								}
							}()
							ok2, nenv := xaireBindDstsLoop(dsts, []any{rv}, env, facts, chkf, dgen, mem, nth(1, fn))
							if (ok2 == nil) {
								return alValues(nil, nenv)
							} else {
								return alValues(true, xaireStWithPc(st, fn, blk, alWrap((pc + 1)), nenv))
							}
						}
					} else {
						return alValues(nil, []any{alSym("trap"), "type", "h.vec.ref expects vec or struct"})
					}
				} else {
					return alValues(nil, []any{alSym("trap"), "type", "h.vec.ref expects vec or struct"})
				}
			}
		}
	case alSym("h.vec.set"), alSym("h.vec.set.reuse"):
		if (xaireListLen(args) < 3) {
			return alValues(nil, []any{alSym("trap"), "arity", alCat(op, " expects 3 args")})
		} else {
			ok, vals := xaireEvalOps(args, env, mdata, vt)
			if (ok == nil) {
				return alValues(nil, vals)
			} else {
				okd, dv := xaireDerefLiveHref(nth(0, vals), dgen, xaireStAgen(st))
				if (okd == nil) {
					return alValues(nil, dv)
				} else if vecp(dv) {
					oki, idx := xaireResolveIdx(nth(1, vals), alLen(dv), op)
					if (oki == nil) {
						return alValues(nil, idx)
					} else {
						res := xaireWrapArena(vecSet(dv, idx, nth(2, vals)), astk)
						ok2, nenv := xaireBindDstsLoop(dsts, []any{res}, env, facts, chkf, dgen, mem, nth(1, fn))
						if (ok2 == nil) {
							return alValues(nil, nenv)
						} else {
							return alValues(true, xaireStWithPc(st, fn, blk, alWrap((pc + 1)), nenv))
						}
					}
				} else if alTruthy(xaireTagHeadP(dv, alSym("xaire-struct"))) {
					fs := nth(2, dv)
					sk := nth(1, dv)
					oki, idx := xaireResolveIdx(nth(1, vals), xaireListLen(fs), op)
					if (oki == nil) {
						return alValues(nil, idx)
					} else {
						okv, drep := xaireDerefMem(nth(2, vals), dgen, mem)
						if (okv == nil) {
							return alValues(nil, drep)
						} else {
							keepRaw := func() any {
								if alEqual(sk, "raw-f64-struct") {
									return ((idx > 0) && f64p(drep))
								} else if alEqual(sk, "raw-i64-struct") {
									return ((idx > 0) &&
										numberp(drep) &&
										(!f64p(drep)) &&
										(drep >= xaireI64Min()) &&
										(drep <= xaireI64Max()))
								} else {
									return true
								}
							}()
							nfs := xaireListSet(fs, idx, nth(2, vals))
							res := xaireWrapArena(
								func() any { if alTruthy(keepRaw) { return xaireMkStruct(sk, nfs) }; return xaireListToVec(nfs) }(),
								astk,
							)
							ok2, nenv := xaireBindDstsLoop(dsts, []any{res}, env, facts, chkf, dgen, mem, nth(1, fn))
							if (ok2 == nil) {
								return alValues(nil, nenv)
							} else {
								return alValues(true, xaireStWithPc(st, fn, blk, alWrap((pc + 1)), nenv))
							}
						}
					}
				} else if (alTruthy(xaireTagHeadP(dv, alSym("xaire-href"))) && (nth(2, dv) == 5) && (!(mem == nil))) {
					addr := nth(1, dv)
					hk := xaireHrefHdrKind(addr, mem)
					if (numberp(hk) && (hk == 104)) {
						vlen := xaireUnwrapInt(xaireMemLoad(mem, (addr + 8), "i64"))
						oki, idx := xaireResolveIdx(nth(1, vals), vlen, op)
						if (oki == nil) {
							return alValues(nil, idx)
						} else {
							nv := xaireListToVec(xaireHrefVecToList(mem, addr, 0, vlen, nil))
							res := xaireWrapArena(vecSet(nv, idx, nth(2, vals)), astk)
							ok2, nenv := xaireBindDstsLoop(dsts, []any{res}, env, facts, chkf, dgen, mem, nth(1, fn))
							if (ok2 == nil) {
								return alValues(nil, nenv)
							} else {
								return alValues(true, xaireStWithPc(st, fn, blk, alWrap((pc + 1)), nenv))
							}
						}
					} else if (numberp(hk) && ((hk == 120) || (hk == 152))) {
						oks, res, st1 := xaireRawStructSet(addr, hk, nth(1, vals), nth(2, vals), op, st)
						if (oks == nil) {
							return alValues(nil, res)
						} else {
							ok2, nenv := xaireBindDstsLoop(dsts, []any{res}, env, facts, chkf, dgen, xaireStMem(st1), nth(1, fn))
							if (ok2 == nil) {
								return alValues(nil, nenv)
							} else {
								return alValues(true, xaireStWithPc(st1, fn, blk, alWrap((pc + 1)), nenv))
							}
						}
					} else {
						return alValues(nil, []any{alSym("trap"), "type", alCat(op, " expects vec or struct")})
					}
				} else {
					return alValues(nil, []any{alSym("trap"), "type", alCat(op, " expects vec or struct")})
				}
			}
		}
	case alSym("h.str.len"):
		if (xaireListLen(args) < 1) {
			return alValues(nil, []any{alSym("trap"), "arity", "h.str.len expects 1 arg"})
		} else {
			ok, vals := xaireEvalOps(args, env, mdata, vt)
			if (ok == nil) {
				return alValues(nil, vals)
			} else {
				okd, dv := xaireDeref(nth(0, vals), dgen)
				if (okd == nil) {
					return alValues(nil, dv)
				} else if (!stringp(dv)) {
					return alValues(nil, []any{alSym("trap"), "type", "h.str.len expects string"})
				} else {
					ok2, nenv := xaireBindDstsLoop(dsts, []any{alLen(dv)}, env, facts, chkf, dgen, mem, nth(1, fn))
					if (ok2 == nil) {
						return alValues(nil, nenv)
					} else {
						return alValues(true, xaireStWithPc(st, fn, blk, alWrap((pc + 1)), nenv))
					}
				}
			}
		}
	case alSym("h.str.byte"):
		if (xaireListLen(args) < 2) {
			return alValues(nil, []any{alSym("trap"), "arity", "h.str.byte expects 2 args"})
		} else {
			ok, vals := xaireEvalOps(args, env, mdata, vt)
			if (ok == nil) {
				return alValues(nil, vals)
			} else {
				okd, dv := xaireDeref(nth(0, vals), dgen)
				if (okd == nil) {
					return alValues(nil, dv)
				} else if (!stringp(dv)) {
					return alValues(nil, []any{alSym("trap"), "type", "h.str.byte expects string"})
				} else {
					oki, idx := xaireResolveIdx(nth(1, vals), alLen(dv), "h.str.byte")
					if (oki == nil) {
						return alValues(nil, idx)
					} else {
						ok2, nenv := xaireBindDstsLoop(dsts, []any{alAt(dv, idx)}, env, facts, chkf, dgen, mem, nth(1, fn))
						if (ok2 == nil) {
							return alValues(nil, nenv)
						} else {
							return alValues(true, xaireStWithPc(st, fn, blk, alWrap((pc + 1)), nenv))
						}
					}
				}
			}
		}
	case alSym("h.str.cat"):
		ok, vals := xaireEvalOps(args, env, mdata, vt)
		if (ok == nil) {
			return alValues(nil, vals)
		} else {
			okd, dvals := xaireDerefList(vals, dgen, nil)
			if (okd == nil) {
				return alValues(nil, dvals)
			} else if (!alTruthy(xaireAllStrsP(dvals))) {
				return alValues(nil, []any{alSym("trap"), "type", "h.str.cat expects strings"})
			} else {
				res := xaireWrapArena(bytesConcat(dvals), astk)
				ok2, nenv := xaireBindDstsLoop(dsts, []any{res}, env, facts, chkf, dgen, mem, nth(1, fn))
				if (ok2 == nil) {
					return alValues(nil, nenv)
				} else {
					return alValues(true, xaireStWithPc(st, fn, blk, alWrap((pc + 1)), nenv))
				}
			}
		}
	case alSym("h.map.get"):
		if (xaireListLen(args) < 2) {
			return alValues(nil, []any{alSym("trap"), "arity", "h.map.get expects 2 args"})
		} else {
			ok, vals := xaireEvalOps(args, env, mdata, vt)
			if (ok == nil) {
				return alValues(nil, vals)
			} else {
				okd, dm := xaireDeref(nth(0, vals), dgen)
				if (okd == nil) {
					return alValues(nil, dm)
				} else {
					okc, err := xaireCheckNoDeadWl([]any{nth(1, vals)}, dgen, xaireStAgen(st))
					if (okc == nil) {
						return alValues(nil, err)
					} else {
						okd2, dk := xaireDeref(nth(1, vals), dgen)
						if (okd2 == nil) {
							return alValues(nil, dk)
						} else if (!mapp(dm)) {
							return alValues(nil, []any{alSym("trap"), "type", "h.map.get expects map"})
						} else {
							ok2, nenv := xaireBindDstsLoop(
	dsts,
	[]any{xaireMapGetKey(dm, dk, mem)},
	env,
	facts,
	chkf,
	dgen,
	mem,
	nth(1, fn),
)
							if (ok2 == nil) {
								return alValues(nil, nenv)
							} else {
								return alValues(true, xaireStWithPc(st, fn, blk, alWrap((pc + 1)), nenv))
							}
						}
					}
				}
			}
		}
	case alSym("h.map.put"), alSym("h.map.put.reuse"):
		if (xaireListLen(args) < 3) {
			return alValues(nil, []any{alSym("trap"), "arity", alCat(op, " expects 3 args")})
		} else {
			ok, vals := xaireEvalOps(args, env, mdata, vt)
			if (ok == nil) {
				return alValues(nil, vals)
			} else {
				okd, dm := xaireDeref(nth(0, vals), dgen)
				if (okd == nil) {
					return alValues(nil, dm)
				} else {
					okc, err := xaireCheckNoDeadWl([]any{nth(1, vals)}, dgen, xaireStAgen(st))
					if (okc == nil) {
						return alValues(nil, err)
					} else {
						okd2, dk := xaireDeref(nth(1, vals), dgen)
						if (okd2 == nil) {
							return alValues(nil, dk)
						} else if (!mapp(dm)) {
							return alValues(nil, []any{alSym("trap"), "type", alCat(op, " expects map")})
						} else {
							res := xaireWrapArena(xaireMapPutKey(dm, dk, nth(2, vals), mem), astk)
							ok2, nenv := xaireBindDstsLoop(dsts, []any{res}, env, facts, chkf, dgen, mem, nth(1, fn))
							if (ok2 == nil) {
								return alValues(nil, nenv)
							} else {
								return alValues(true, xaireStWithPc(st, fn, blk, alWrap((pc + 1)), nenv))
							}
						}
					}
				}
			}
		}
	case alSym("h.rev.reuse"):
		if (xaireListLen(args) < 1) {
			return alValues(nil, []any{alSym("trap"), "arity", "h.rev.reuse expects 1 or 2 args"})
		} else {
			ok, vals := xaireEvalOps(args, env, mdata, vt)
			if (ok == nil) {
				return alValues(nil, vals)
			} else {
				tail := func() any { if (xaireListLen(vals) >= 2) { return nth(1, vals) }; return nil }()
				okr, revl := xaireRevAppendDeref(nth(0, vals), tail, dgen, mem)
				if (okr == nil) {
					return alValues(nil, revl)
				} else {
					res := xaireWrapArena(revl, astk)
					ok2, nenv := xaireBindDstsLoop(dsts, []any{res}, env, facts, chkf, dgen, mem, nth(1, fn))
					if (ok2 == nil) {
						return alValues(nil, nenv)
					} else {
						return alValues(true, xaireStWithPc(st, fn, blk, alWrap((pc + 1)), nenv))
					}
				}
			}
		}
	case alSym("h.struct.new"):
		hasK := (pairp(args) && alEq(alHead(nth(0, args)), alSym("imm-kind")))
		kname := func() any { if alTruthy(hasK) { return nth(1, nth(0, args)) }; return "vec" }()
		fargs := func() any { if alTruthy(hasK) { return alTail(args) }; return args }()
		ok, vals := xaireEvalOps(fargs, env, mdata, vt)
		if (ok == nil) {
			return alValues(nil, vals)
		} else {
			res := xaireWrapArena(xaireMkStruct(kname, vals), astk)
			ok2, nenv := xaireBindDstsLoop(dsts, []any{res}, env, facts, chkf, dgen, mem, nth(1, fn))
			if (ok2 == nil) {
				return alValues(nil, nenv)
			} else {
				return alValues(true, xaireStWithPc(st, fn, blk, alWrap((pc + 1)), nenv))
			}
		}
	case alSym("h.struct.get"):
		hasK := (pairp(args) && alEq(alHead(nth(0, args)), alSym("imm-kind")))
		kname := func() any { if alTruthy(hasK) { return nth(1, nth(0, args)) }; return nil }()
		rem := func() any { if alTruthy(hasK) { return alTail(args) }; return args }()
		if (xaireListLen(rem) < 2) {
			return alValues(nil, []any{alSym("trap"), "arity", "h.struct.get expects struct and index"})
		} else {
			ok, vals := xaireEvalOps(rem, env, mdata, vt)
			if (ok == nil) {
				return alValues(nil, vals)
			} else {
				okd, ds := xaireDeref(nth(0, vals), dgen)
				if (okd == nil) {
					return alValues(nil, ds)
				} else {
					idx := xaireUnwrapStrictInt(nth(1, vals))
					if (idx == nil) {
						return alValues(nil, []any{alSym("trap"), "type", "h.struct.get expects int index"})
					} else if alTruthy(xaireTagHeadP(ds, alSym("xaire-struct"))) {
						if ((!(kname == nil)) && (!(alEqual(kname, nth(1, ds))))) {
							return alValues(nil, []any{alSym("trap"), "type", alCat("h.struct.get kind mismatch: expected ", kname)})
						} else {
							fs := nth(2, ds)
							if ((idx < 0) || (idx >= xaireListLen(fs))) {
								return alValues(nil, []any{alSym("trap"), "bounds", "h.struct.get index out of bounds"})
							} else {
								ok2, nenv := xaireBindDstsLoop(dsts, []any{nth(idx, fs)}, env, facts, chkf, dgen, mem, nth(1, fn))
								if (ok2 == nil) {
									return alValues(nil, nenv)
								} else {
									return alValues(true, xaireStWithPc(st, fn, blk, alWrap((pc + 1)), nenv))
								}
							}
						}
					} else if vecp(ds) {
						if ((idx < 0) || (idx >= alLen(ds))) {
							return alValues(nil, []any{alSym("trap"), "bounds", "h.struct.get index out of bounds"})
						} else {
							ok2, nenv := xaireBindDstsLoop(dsts, []any{alVecRef(ds, idx)}, env, facts, chkf, dgen, mem, nth(1, fn))
							if (ok2 == nil) {
								return alValues(nil, nenv)
							} else {
								return alValues(true, xaireStWithPc(st, fn, blk, alWrap((pc + 1)), nenv))
							}
						}
					} else {
						return alValues(nil, []any{alSym("trap"), "type", "h.struct.get expects struct or vec"})
					}
				}
			}
		}
	case alSym("h.clo.new"):
		if ((xaireListLen(args) < 1) || (nth(1, nth(0, args)) == nil)) {
			return alValues(nil, []any{alSym("trap"), "arity", "h.clo.new expects closure fn name"})
		} else {
			cname := nth(1, nth(0, args))
			ok, caps := xaireEvalOps(alTail(args), env, mdata, vt)
			if (ok == nil) {
				return alValues(nil, caps)
			} else {
				clo := func() any { if (stringp(cname) && (alLen(cname) > 7) && alEqual(alSub(cname, 0, 7), "__xa_b_")) { return []any{alSym("xaire-clo"), alSub(cname, 7, alLen(cname)), caps, alSym("builtin")} }; return xaireMkClo(cname, caps) }()
				res := xaireWrapArena(clo, astk)
				ok2, nenv := xaireBindDstsLoop(dsts, []any{res}, env, facts, chkf, dgen, mem, nth(1, fn))
				if (ok2 == nil) {
					return alValues(nil, nenv)
				} else {
					return alValues(true, xaireStWithPc(st, fn, blk, alWrap((pc + 1)), nenv))
				}
			}
		}
	case alSym("h.catch.enter"):
		if ((xaireListLen(args) < 1) || (!(alEq(alHead(nth(0, args)), alSym("blk-ref"))))) {
			return alValues(nil, []any{alSym("trap"), "arity", "h.catch.enter expects handler block"})
		} else {
			bref := nth(0, args)
			hname := nth(1, bref)
			hargOps := nth(2, bref)
			ok, hargs := xaireEvalOps(hargOps, env, mdata, vt)
			if (ok == nil) {
				return alValues(nil, hargs)
			} else {
				nenv := xaireSaveResultCount(env, alSym("xaire-catch-results"), hname, nil)
				cf := []any{xaireStCfid(st), fn, hname, nenv, xaireListLen(astk), hargs, xaireStCurClo(st)}
				nkstk := alCons(cf, xaireStKstk(st))
				return alValues(true, []any{
					fn,
					blk,
					alWrap((pc + 1)),
					nenv,
					alVecRef(st, 4),
					nkstk,
					astk,
					ngen,
					dgen,
					alVecRef(st, 9),
					mem,
					alVecRef(st, 11),
					alVecRef(st, 12),
					(alVecRef(st, 13) - 1),
					(alVecRef(st, 14) + 1),
					mdata,
					fmap,
					chkf,
					alVecRef(st, 18),
					alVecRef(st, 19),
					alVecRef(st, 20),
					alVecRef(st, 21),
				})
			}
		}
	case alSym("h.catch.exit"):
		kstk := xaireStKstk(st)
		if ((kstk == nil) || (!(nth(0, alHead(kstk)) == xaireStCfid(st)))) {
			return alValues(nil, []any{alSym("trap"), "user", "h.catch.exit without active catch frame in current call"})
		} else {
			ok, vals := xaireEvalOps(args, env, mdata, vt)
			if (ok == nil) {
				return alValues(nil, vals)
			} else {
				ok2, nenv := func() any { if (dsts == nil) { return alValues(true, env) }; return xaireBindDstsLoop(dsts, vals, env, facts, chkf, dgen, mem, nth(1, fn)) }()
				if (ok2 == nil) {
					return alValues(nil, nenv)
				} else {
					return alValues(true, []any{
						fn,
						blk,
						alWrap((pc + 1)),
						xaireSaveResultCount(
							nenv,
							alSym("xaire-catch-results"),
							nth(2, alHead(kstk)),
							xaireResultCountAttr(nth(6, inst), args, env),
						),
						alVecRef(st, 4),
						alTail(kstk),
						astk,
						ngen,
						dgen,
						alVecRef(st, 9),
						mem,
						alVecRef(st, 11),
						alVecRef(st, 12),
						(alVecRef(st, 13) - 1),
						(alVecRef(st, 14) + 1),
						mdata,
						fmap,
						chkf,
						alVecRef(st, 18),
						alVecRef(st, 19),
						alVecRef(st, 20),
						alVecRef(st, 21),
					})
				}
			}
		}
	case alSym("h.arena.enter"):
		if (xaireTaskArenaDepth(astk, alVecRef(st, 4), alVecRef(st, 12)) >= 64) {
			return alValues(nil, []any{alSym("trap"), "user", "with-arena nesting depth exceeded"})
		} else {
			nastk := alCons(alCons(ngen, xaireStCfid(st)), astk)
			return alValues(true, []any{
				fn,
				blk,
				alWrap((pc + 1)),
				env,
				alVecRef(st, 4),
				alVecRef(st, 5),
				nastk,
				(ngen + 1),
				dgen,
				alVecRef(st, 9),
				mem,
				alVecRef(st, 11),
				alVecRef(st, 12),
				(alVecRef(st, 13) - 1),
				(alVecRef(st, 14) + 1),
				mdata,
				fmap,
				chkf,
				alVecRef(st, 18),
				alVecRef(st, 19),
				alVecRef(st, 20),
				alVecRef(st, 21),
			})
		}
	case alSym("h.arena.exit"):
		if ((astk == nil) || (!(alTail(alHead(astk)) == xaireStCfid(st)))) {
			return alValues(nil, []any{alSym("trap"), "user", "h.arena.exit without active arena in current frame"})
		} else {
			ok, vals := xaireEvalOps(args, env, mdata, vt)
			if (ok == nil) {
				return alValues(nil, vals)
			} else {
				curGen := alHead(alHead(astk))
				restAstk := alTail(astk)
				outerGen := func() any { if (restAstk == nil) { return 0 }; return alHead(alHead(restAstk)) }()
				evst := []any{mem, xaireStHp(st), xaireStAgen(st), xaireStAsize(st)}
				oke, eres := xaireEvacuateList(vals, dgen, outerGen, evst, nil)
				if (oke == nil) {
					return alValues(nil, eres)
				} else {
					evacVals := alHead(eres)
					nev := alTail(eres)
					nmem := nth(0, nev)
					nhp := nth(1, nev)
					nagen := nth(2, nev)
					nasize := nth(3, nev)
					ndgen := alPut(dgen, curGen, true)
					count := xaireResultCountAttr(nth(6, inst), args, env)
					renv := func() any { if (pairp(dsts) && pairp(alTail(dsts))) { return xaireSaveResultCount(env, alSym("xaire-call-results"), nth(0, alHead(dsts)), count) }; return env }()
					ok2, nenv := xaireBindDstsLoop(dsts, evacVals, renv, facts, chkf, ndgen, nmem, nth(1, fn))
					if (ok2 == nil) {
						return alValues(nil, nenv)
					} else {
						return alValues(true, []any{
							fn,
							blk,
							alWrap((pc + 1)),
							nenv,
							alVecRef(st, 4),
							alVecRef(st, 5),
							restAstk,
							ngen,
							ndgen,
							nagen,
							nmem,
							nhp,
							alVecRef(st, 12),
							(alVecRef(st, 13) - 1),
							(alVecRef(st, 14) + 1),
							mdata,
							fmap,
							chkf,
							alVecRef(st, 18),
							alVecRef(st, 19),
							nasize,
							alVecRef(st, 21),
						})
					}
				}
			}
		}
	case alSym("h.fuel"):
		ok1, amt := func() any {
	if (args == nil) {
		return alValues(true, 1)
	} else {
		okv, fv := xaireEvalOp(nth(0, args), env, mdata, vt)
		if (okv == nil) {
			return alValues(nil, fv)
		} else {
			iv := xaireUnwrapStrictInt(fv)
			if numberp(iv) {
				return alValues(true, iv)
			} else {
				return alValues(nil, []any{alSym("trap"), "type", "h.fuel expects integer amount"})
			}
		}
	}
}()
		if (ok1 == nil) {
			return alValues(nil, amt)
		} else if (amt < 0) {
			return alValues(nil, []any{alSym("trap"), "bounds", "h.fuel negative amount"})
		} else {
			cost := func() any { if (amt > 0) { return amt }; return 1 }()
			nf := (xaireStFuel(st) - cost)
			if (nf < 0) {
				return alValues(nil, []any{alSym("trap"), "fuel", "h.fuel exhausted"})
			} else {
				return alValues(true, []any{
					fn,
					blk,
					alWrap((pc + 1)),
					env,
					alVecRef(st, 4),
					alVecRef(st, 5),
					astk,
					ngen,
					dgen,
					alVecRef(st, 9),
					mem,
					alVecRef(st, 11),
					alVecRef(st, 12),
					nf,
					(alVecRef(st, 14) + cost),
					mdata,
					fmap,
					chkf,
					alVecRef(st, 18),
					alVecRef(st, 19),
					alVecRef(st, 20),
					alVecRef(st, 21),
				})
			}
		}
	case alSym("h.case"):
		if (xaireListLen(args) < 1) {
			return alValues(nil, []any{alSym("trap"), "arity", "h.case expects scrutinee"})
		} else {
			ok, v0 := xaireEvalOp(nth(0, args), env, mdata, vt)
			if (ok == nil) {
				return alValues(nil, v0)
			} else {
				okd, dv := xaireDeref(v0, dgen)
				if (okd == nil) {
					return alValues(nil, dv)
				} else {
					bref := xaireMatchCaseArms(dv, alTail(args), dgen)
					if (bref == nil) {
						return alValues(nil, []any{alSym("trap"), "bounds", "h.case: no matching arm and no default"})
					} else {
						return xaireJumpToBlk(st, fn, nth(1, bref), nth(2, bref))
					}
				}
			}
		}
	case alSym("call"), alSym("call.u"):
		if ((xaireListLen(args) < 1) || (nth(1, nth(0, args)) == nil)) {
			return alValues(nil, []any{alSym("trap"), "arity", alCat(op, " expects callee")})
		} else {
			cname := nth(1, nth(0, args))
			callee := alGet(fmap, cname)
			if (callee == nil) {
				return alValues(nil, []any{alSym("trap"), "user", alCat("unknown function: ", cname)})
			} else {
				ok, vals := xaireEvalOps(alTail(args), env, mdata, vt)
				if (ok == nil) {
					return alValues(nil, vals)
				} else {
					return xaireExecCall(callee, vals, dsts, nil, st)
				}
			}
		}
	case alSym("call.clo"):
		if (xaireListLen(args) < 1) {
			return alValues(nil, []any{alSym("trap"), "arity", "call.clo expects closure"})
		} else {
			ok, vals := xaireEvalOps(args, env, mdata, vt)
			if (ok == nil) {
				return alValues(nil, vals)
			} else {
				return xaireExecCloCall(alHead(vals), alTail(vals), dsts, nil, st)
			}
		}
	case alSym("call.ext"), alSym("call.ext.raw"):
		if ((xaireListLen(args) < 2) ||
			(!(alEq(alHead(nth(0, args)), alSym("imm-sym")))) ||
			(!(alEq(alHead(nth(1, args)), alSym("imm-i")))) ||
			(nth(1, nth(1, args)) < 0)) {
			return alValues(nil, []any{alSym("trap"), "arity", alCat(op, " expects (sym C_NAME) (i nfixed) metadata operands")})
		} else {
			cname := nth(1, nth(0, args))
			return alValues(nil, []any{alSym("trap"), "cap", alCat(op, " not supported in alien-air-eval interpreter: ", cname)})
		}
	case alSym("call.rt"):
		if ((xaireListLen(args) < 1) || (nth(1, nth(0, args)) == nil)) {
			return alValues(nil, []any{alSym("trap"), "arity", "call.rt expects runtime fn"})
		} else {
			rname := nth(1, nth(0, args))
			cfn := alGet(fmap, nth(1, nth(0, args)))
			ok, vals := xaireEvalOps(alTail(args), env, mdata, vt)
			if (ok == nil) {
				return alValues(nil, vals)
			} else if (!(cfn == nil)) {
				return xaireExecCall(cfn, vals, dsts, nil, st)
			} else if alEqual(rname, "rt_b_funcall") {
				if (xaireListLen(vals) < 1) {
					return alValues(nil, []any{alSym("trap"), "arity", "rt_b_funcall expects closure"})
				} else {
					return xaireExecCloCall(alHead(vals), alTail(vals), dsts, nil, st)
				}
			} else if alEqual(rname, "rt_b_apply") {
				if (xaireListLen(vals) < 2) {
					return alValues(nil, []any{alSym("trap"), "arity", "rt_b_apply expects closure and args"})
				} else {
					oka, fargs := xaireFlattenApplyArgs(alTail(vals), dgen, mem, nil)
					if (oka == nil) {
						return alValues(nil, fargs)
					} else {
						return xaireExecCloCall(alHead(vals), fargs, dsts, nil, st)
					}
				}
			} else if alEqual(rname, "rt_b_write_stdout") {
				return xaireExecWriteStdout(vals, dsts, nil, st)
			} else if alEqual(rname, "rt_b_xa_try") {
				return xaireExecXaTry(vals, dsts, nil, st)
			} else if alEqual(rname, "rt_b_force") {
				return xaireExecForce(vals, dsts, nil, st)
			} else if (alEqual(rname, "rt_b_vec_set") ||
				alEqual(rname, "rt_fbip_vec_set") ||
				alEqual(rname, "rt_b_put")) {
				return xaireExecVecSetOrPut(rname, vals, dsts, nil, st)
			} else {
				okr, rvals := xaireCallRt(rname, vals, st)
				if (okr == nil) {
					return alValues(nil, rvals)
				} else {
					ok2, nenv := xaireBindDstsLoop(dsts, rvals, env, facts, chkf, dgen, mem, nth(1, fn))
					if (ok2 == nil) {
						return alValues(nil, nenv)
					} else {
						return alValues(true, xaireStWithPc(st, fn, blk, alWrap((pc + 1)), nenv))
					}
				}
			}
		}
	case alSym("h.mv.call"):
		if (xaireListLen(args) < 1) {
			return alValues(nil, []any{alSym("trap"), "arity", "h.mv.call expects target"})
		} else {
			a0 := nth(0, args)
			if (alEq(alHead(a0), alSym("imm-sym")) || alEq(alHead(a0), alSym("imm-str"))) {
				cname := nth(1, a0)
				callee := alGet(fmap, cname)
				if (callee == nil) {
					return alValues(nil, []any{alSym("trap"), "user", alCat("h.mv.call unknown fn: ", cname)})
				} else {
					ok, vals := xaireEvalOps(alTail(args), env, mdata, vt)
					if (ok == nil) {
						return alValues(nil, vals)
					} else {
						return xaireExecCall(callee, vals, dsts, nil, st)
					}
				}
			} else {
				ok, vals := xaireEvalOps(args, env, mdata, vt)
				if (ok == nil) {
					return alValues(nil, vals)
				} else {
					return xaireExecCloCall(alHead(vals), alTail(vals), dsts, nil, st)
				}
			}
		}
	case alSym("l.add"), alSym("l.sub"), alSym("l.mul"), alSym("l.and"), alSym("l.or"), alSym("l.xor"), alSym("l.shl"), alSym("l.shr"), alSym("l.sar"), alSym("l.sdiv"), alSym("l.udiv"), alSym("l.srem"), alSym("l.urem"), alSym("l.mulh"), alSym("l.umulh"), alSym("l.rotr32"):
		if (xaireListLen(args) < 2) {
			return alValues(nil, []any{alSym("trap"), "arity", alCat(op, " expects 2 args")})
		} else {
			w := func() any { if pairp(dsts) { return xaireTypeBits(nth(1, alHead(dsts))) }; return 64 }()
			ok, vals := xaireEvalOps(args, env, mdata, vt)
			if (ok == nil) {
				return alValues(nil, vals)
			} else {
				ok1, ia := xaireReqInt(nth(0, vals), op)
				if (ok1 == nil) {
					return alValues(nil, ia)
				} else {
					ok2, ib := xaireReqInt(nth(1, vals), op)
					if (ok2 == nil) {
						return alValues(nil, ib)
					} else {
						ok3, res := xaireEvalLInt2(op, ia, ib, w)
						if (ok3 == nil) {
							return alValues(nil, res)
						} else {
							ok4, nenv := xaireBindDstsLoop(dsts, []any{res}, env, facts, chkf, dgen, mem, nth(1, fn))
							if (ok4 == nil) {
								return alValues(nil, nenv)
							} else {
								return alValues(true, xaireStWithPc(st, fn, blk, alWrap((pc + 1)), nenv))
							}
						}
					}
				}
			}
		}
	case alSym("l.add.ovf"), alSym("l.sub.ovf"), alSym("l.mul.ovf"), alSym("l.add.c"), alSym("l.sub.c"):
		if (xaireListLen(args) < 2) {
			return alValues(nil, []any{alSym("trap"), "arity", alCat(op, " expects 2 args")})
		} else {
			ok, vals := xaireEvalOps(args, env, mdata, vt)
			if (ok == nil) {
				return alValues(nil, vals)
			} else {
				ok1, ia := xaireReqInt(nth(0, vals), op)
				if (ok1 == nil) {
					return alValues(nil, ia)
				} else {
					ok2, ib := xaireReqInt(nth(1, vals), op)
					if (ok2 == nil) {
						return alValues(nil, ib)
					} else {
						ok3, res := xaireEvalLOvf(op, ia, ib)
						if (ok3 == nil) {
							return alValues(nil, res)
						} else {
							ok4, nenv := xaireBindDstsLoop(dsts, res, env, facts, chkf, dgen, mem, nth(1, fn))
							if (ok4 == nil) {
								return alValues(nil, nenv)
							} else {
								return alValues(true, xaireStWithPc(st, fn, blk, alWrap((pc + 1)), nenv))
							}
						}
					}
				}
			}
		}
	case alSym("l.not"), alSym("l.neg"), alSym("l.popcnt"), alSym("l.clz"), alSym("l.ctz"), alSym("l.bswap"):
		if (xaireListLen(args) < 1) {
			return alValues(nil, []any{alSym("trap"), "arity", alCat(op, " expects 1 arg")})
		} else {
			w := func() any { if pairp(dsts) { return xaireTypeBits(nth(1, alHead(dsts))) }; return 64 }()
			ok, vals := xaireEvalOps(args, env, mdata, vt)
			if (ok == nil) {
				return alValues(nil, vals)
			} else {
				ok1, a := xaireReqInt(nth(0, vals), op)
				if (ok1 == nil) {
					return alValues(nil, a)
				} else {
					rv := func() any {
						if alEqual(op, "l.not") {
							return xaireIntWrap(xaireU64Not(a, w), w)
						} else if alEqual(op, "l.neg") {
							return xaireIntWrap((0 - a), w)
						} else if alEqual(op, "l.popcnt") {
							return xairePopcnt(a, w)
						} else if alEqual(op, "l.clz") {
							return xaireClz64(a)
						} else if alEqual(op, "l.ctz") {
							return xaireCtz64(a)
						} else {
							return xaireBswap(a, w)
						}
					}()
					res := xaireMkIntTyped(
						rv,
						func() any { if pairp(dsts) { return nth(1, alHead(dsts)) }; return "i64" }(),
					)
					ok2, nenv := xaireBindDstsLoop(dsts, []any{res}, env, facts, chkf, dgen, mem, nth(1, fn))
					if (ok2 == nil) {
						return alValues(nil, nenv)
					} else {
						return alValues(true, xaireStWithPc(st, fn, blk, alWrap((pc + 1)), nenv))
					}
				}
			}
		}
	case alSym("l.eq"), alSym("l.ne"), alSym("l.lt"), alSym("l.le"), alSym("l.gt"), alSym("l.ge"), alSym("l.ult"), alSym("l.ule"), alSym("l.ugt"), alSym("l.uge"):
		if (xaireListLen(args) < 2) {
			return alValues(nil, []any{alSym("trap"), "arity", alCat(op, " expects 2 args")})
		} else {
			ok, vals := xaireEvalOps(args, env, mdata, vt)
			if (ok == nil) {
				return alValues(nil, vals)
			} else {
				ok1, ia := xaireReqInt(nth(0, vals), op)
				if (ok1 == nil) {
					return alValues(nil, ia)
				} else {
					ok2, ib := xaireReqInt(nth(1, vals), op)
					if (ok2 == nil) {
						return alValues(nil, ib)
					} else {
						res := xaireEvalLCmp(op, ia, ib)
						ok3, nenv := xaireBindDstsLoop(dsts, []any{res}, env, facts, chkf, dgen, mem, nth(1, fn))
						if (ok3 == nil) {
							return alValues(nil, nenv)
						} else {
							return alValues(true, xaireStWithPc(st, fn, blk, alWrap((pc + 1)), nenv))
						}
					}
				}
			}
		}
	case alSym("l.select"):
		if (xaireListLen(args) < 3) {
			return alValues(nil, []any{alSym("trap"), "arity", "l.select expects 3 args"})
		} else {
			ok, vals := xaireEvalOps(args, env, mdata, vt)
			if (ok == nil) {
				return alValues(nil, vals)
			} else {
				res := func() any { if alTruthy(xaireB1TrueP(nth(0, vals))) { return nth(1, vals) }; return nth(2, vals) }()
				ok2, nenv := xaireBindDstsLoop(dsts, []any{res}, env, facts, chkf, dgen, mem, nth(1, fn))
				if (ok2 == nil) {
					return alValues(nil, nenv)
				} else {
					return alValues(true, xaireStWithPc(st, fn, blk, alWrap((pc + 1)), nenv))
				}
			}
		}
	case alSym("l.zext"), alSym("l.sext"), alSym("l.trunc"):
		dty := func() any { if pairp(dsts) { return nth(1, alHead(dsts)) }; return "i64" }()
		mr := xaireExtractMtyAndRest(args, dty)
		mty := alHead(mr)
		rem := alTail(mr)
		if (xaireListLen(rem) < 1) {
			return alValues(nil, []any{alSym("trap"), "arity", alCat(op, " expects 1 operand")})
		} else {
			sty := xaireOpValType(alHead(rem), vt)
			ok, vals := xaireEvalOps(rem, env, mdata, vt)
			if (ok == nil) {
				return alValues(nil, vals)
			} else {
				ok1, raw := xaireReqInt(nth(0, vals), op)
				if (ok1 == nil) {
					return alValues(nil, raw)
				} else {
					sw := xaireTypeBits(sty)
					dw := xaireTypeBits(mty)
					rv := func() any {
						if alEqual(op, "l.zext") {
							return xaireIntWrap(xaireUwrap(raw, sw), dw)
						} else if alEqual(op, "l.sext") {
							return xaireIntWrap(xaireIntWrap(raw, sw), dw)
						} else {
							return xaireIntWrap(xaireUwrap(raw, dw), dw)
						}
					}()
					res := xaireMkIntTyped(rv, mty)
					ok2, nenv := xaireBindDstsLoop(dsts, []any{res}, env, facts, chkf, dgen, mem, nth(1, fn))
					if (ok2 == nil) {
						return alValues(nil, nenv)
					} else {
						return alValues(true, xaireStWithPc(st, fn, blk, alWrap((pc + 1)), nenv))
					}
				}
			}
		}
	case alSym("l.bitcast"):
		dty := func() any { if pairp(dsts) { return nth(1, alHead(dsts)) }; return "i64" }()
		mr := xaireExtractMtyAndRest(args, dty)
		mty := alHead(mr)
		rem := alTail(mr)
		if (xaireListLen(rem) < 1) {
			return alValues(nil, []any{alSym("trap"), "arity", "l.bitcast expects 1 operand"})
		} else {
			sty := xaireOpValType(alHead(rem), vt)
			ok, vals := xaireEvalOps(rem, env, mdata, vt)
			if (ok == nil) {
				return alValues(nil, vals)
			} else {
				v0 := nth(0, vals)
				okr, res := func() any {
	if (alEqual(mty, "f64") &&
		(alEqual(sty, "i64") || alTruthy(xaireTagHeadP(v0, alSym("xaire-i64"))))) {
		oki, iv := xaireReqInt(v0, op)
		if (oki == nil) {
			return alValues(nil, iv)
		} else {
			return alValues(true, xaireMkF64(xaireBitsToF64(iv)))
		}
	} else if (alEqual(mty, "i64") &&
		(alEqual(sty, "f64") || alTruthy(xaireTagHeadP(v0, alSym("xaire-f64"))))) {
		okf, fv := xaireReqF64(v0, op)
		if (okf == nil) {
			return alValues(nil, fv)
		} else {
			return alValues(true, xaireMkI64(xaireF64ToBits(fv)))
		}
	} else if (alEqual(mty, "f32") &&
		(alEqual(sty, "i32") || alTruthy(xaireTagHeadP(v0, alSym("xaire-i64"))))) {
		oki, iv := xaireReqInt(v0, op)
		if (oki == nil) {
			return alValues(nil, iv)
		} else {
			return alValues(true, xaireMkF64(xaireBits32ToF64(iv)))
		}
	} else if (alEqual(mty, "i32") &&
		(alEqual(sty, "f32") || alTruthy(xaireTagHeadP(v0, alSym("xaire-f64"))))) {
		okf, fv := xaireReqF64(v0, op)
		if (okf == nil) {
			return alValues(nil, fv)
		} else {
			return alValues(true, xaireMkIntTyped(xaireF64ToBits32(fv), "i32"))
		}
	} else if (alEqual(mty, "ptr") &&
		(alEqual(sty, "i64") || alTruthy(xaireTagHeadP(v0, alSym("xaire-i64"))))) {
		oki, iv := xaireReqInt(v0, op)
		if (oki == nil) {
			return alValues(nil, iv)
		} else {
			return alValues(true, xaireMkPtr(iv))
		}
	} else if (alEqual(mty, "i64") &&
		(alEqual(sty, "ptr") || alTruthy(xaireTagHeadP(v0, alSym("xaire-ptr"))))) {
		oki, iv := xaireReqInt(v0, op)
		if (oki == nil) {
			return alValues(nil, iv)
		} else {
			return alValues(true, xaireMkI64(iv))
		}
	} else if (alEqual(mty, "i64") && (alEqual(sty, "val") || (!alTruthy(xaireRawP(v0))))) {
		okd, dv := xaireDeref(v0, dgen)
		if (okd == nil) {
			return alValues(nil, dv)
		} else {
			return alValues(true, xaireMkI64(xaireValToWord64(dv)))
		}
	} else if (alEqual(mty, "val") &&
		(alEqual(sty, "i64") ||
			alTruthy(xaireTagHeadP(v0, alSym("xaire-i64"))) ||
			alTruthy(xaireTagHeadP(v0, alSym("xaire-ptr"))))) {
		oki, iv := xaireReqInt(v0, op)
		if (oki == nil) {
			return alValues(nil, iv)
		} else {
			return alValues(true, xaireWord64ToVal(xaireUwrap(iv, 64)))
		}
	} else {
		return alValues(true, v0)
	}
}()
				if (okr == nil) {
					return alValues(nil, res)
				} else {
					ok2, nenv := xaireBindDstsLoop(dsts, []any{res}, env, facts, chkf, dgen, mem, nth(1, fn))
					if (ok2 == nil) {
						return alValues(nil, nenv)
					} else {
						return alValues(true, xaireStWithPc(st, fn, blk, alWrap((pc + 1)), nenv))
					}
				}
			}
		}
	case alSym("l.val.bits"):
		if (xaireListLen(args) < 1) {
			return alValues(nil, []any{alSym("trap"), "arity", "l.val.bits expects 1 operand"})
		} else {
			ok, vals := xaireEvalOps(args, env, mdata, vt)
			if (ok == nil) {
				return alValues(nil, vals)
			} else {
				okd, dv := xaireDeref(nth(0, vals), dgen)
				if (okd == nil) {
					return alValues(nil, dv)
				} else {
					w64 := func() any {
						if (alTruthy(xaireTagHeadP(dv, alSym("xaire-href"))) ||
							alTruthy(xaireTagHeadP(dv, alSym("xaire-ptr"))) ||
							alTruthy(xaireTagHeadP(dv, alSym("xaire-i64"))) ||
							alTruthy(xaireTagHeadP(dv, alSym("xaire-f64"))) ||
							alTruthy(xaireTagHeadP(dv, alSym("xaire-b1"))) ||
							(dv == nil) ||
							alEq(dv, true) ||
							alTruthy(xaireFixnumP(dv))) {
							return xaireValToWord64(dv)
						} else if numberp(dv) {
							return ((xaireStrHash56(alCat("B:", alStr(dv))) * 8) + 6)
						} else if symbolp(dv) {
							return ((xaireStrHash56(alCat("S:", symbolToString(dv))) * 8) + 3)
						} else if stringp(dv) {
							return ((xaireStrHash56(alCat("T:", dv)) * 8) + 2)
						} else if alTruthy(xaireTagHeadP(dv, alSym("xaire-clo"))) {
							return ((xaireStrHash56(alCat("C:", formatSexp(dv))) * 8) + 4)
						} else if alTruthy(xaireTagHeadP(dv, alSym("xaire-hamt-fallback"))) {
							return 341
						} else if f64p(dv) {
							return ((xaireStrHash56(alCat("F:", alStr(xaireF64ToBits(dv)))) * 8) + 5)
						} else if (pairp(dv) && (!alTruthy(xaireRawP(dv))) && (!alTruthy(xaireSpecialValP(dv)))) {
							return ((xaireStrHash56(alCat("P:", xaireFormatVal(dv))) * 8) + 1)
						} else {
							okt, tg := xaireValTag(dv, dgen, mem)
							if (alTruthy(okt) && numberp(tg) && (tg >= 1) && (tg <= 6)) {
								return ((xaireStrHash56(alCat("V:", xaireFormatVal(dv))) * 8) + tg)
							} else {
								return 0
							}
						}
					}()
					ok2, nenv := xaireBindDstsLoop(dsts, []any{xaireMkI64(w64)}, env, facts, chkf, dgen, mem, nth(1, fn))
					if (ok2 == nil) {
						return alValues(nil, nenv)
					} else {
						return alValues(true, xaireStWithPc(st, fn, blk, alWrap((pc + 1)), nenv))
					}
				}
			}
		}
	case alSym("l.fix.word"):
		if (xaireListLen(args) < 1) {
			return alValues(nil, []any{alSym("trap"), "arity", "l.fix.word expects 1 operand"})
		} else {
			ok, vals := xaireEvalOps(args, env, mdata, vt)
			if (ok == nil) {
				return alValues(nil, vals)
			} else {
				oki, w := xaireReqInt(nth(0, vals), op)
				if (oki == nil) {
					return alValues(nil, w)
				} else {
					ok2, nenv := xaireBindDstsLoop(dsts, []any{xaireFixWordToVal(w)}, env, facts, chkf, dgen, mem, nth(1, fn))
					if (ok2 == nil) {
						return alValues(nil, nenv)
					} else {
						return alValues(true, xaireStWithPc(st, fn, blk, alWrap((pc + 1)), nenv))
					}
				}
			}
		}
	case alSym("l.fadd"), alSym("l.fsub"), alSym("l.fmul"), alSym("l.fdiv"), alSym("l.fsqrt"), alSym("l.fma"), alSym("l.cvt.i64.f64"), alSym("l.cvt.f64.i64"), alSym("l.cvt.f32.f64"), alSym("l.cvt.f64.f32"):
		d0ty := func() any { if pairp(dsts) { return nth(1, alHead(dsts)) }; return "f64" }()
		ok, vals := xaireEvalOps(args, env, mdata, vt)
		if (ok == nil) {
			return alValues(nil, vals)
		} else {
			ok3, res := xaireEvalLFloat(op, vals, d0ty)
			if (ok3 == nil) {
				return alValues(nil, res)
			} else {
				ok4, nenv := xaireBindDstsLoop(dsts, []any{res}, env, facts, chkf, dgen, mem, nth(1, fn))
				if (ok4 == nil) {
					return alValues(nil, nenv)
				} else {
					return alValues(true, xaireStWithPc(st, fn, blk, alWrap((pc + 1)), nenv))
				}
			}
		}
	case alSym("l.fcmp"):
		hasP := (pairp(args) && alEq(alHead(alHead(args)), alSym("imm-sym")))
		pred := func() any { if alTruthy(hasP) { return nth(1, alHead(args)) }; return "eq" }()
		rem := func() any { if alTruthy(hasP) { return alTail(args) }; return args }()
		if (xaireListLen(rem) < 2) {
			return alValues(nil, []any{alSym("trap"), "arity", "l.fcmp expects 2 float args"})
		} else {
			ok, vals := xaireEvalOps(rem, env, mdata, vt)
			if (ok == nil) {
				return alValues(nil, vals)
			} else {
				ok1, fa := xaireReqF64(nth(0, vals), op)
				if (ok1 == nil) {
					return alValues(nil, fa)
				} else {
					ok2, fb := xaireReqF64(nth(1, vals), op)
					if (ok2 == nil) {
						return alValues(nil, fb)
					} else {
						res := xaireMkB1(xaireFcmp(pred, fa, fb))
						ok3, nenv := xaireBindDstsLoop(dsts, []any{res}, env, facts, chkf, dgen, mem, nth(1, fn))
						if (ok3 == nil) {
							return alValues(nil, nenv)
						} else {
							return alValues(true, xaireStWithPc(st, fn, blk, alWrap((pc + 1)), nenv))
						}
					}
				}
			}
		}
	case alSym("l.cycles"):
		ok2, nenv := xaireBindDstsLoop(
	dsts,
	[]any{xaireMkI64(xaireStCyc(st))},
	env,
	facts,
	chkf,
	dgen,
	mem,
	nth(1, fn),
)
		if (ok2 == nil) {
			return alValues(nil, nenv)
		} else {
			return alValues(true, xaireStWithPc(st, fn, blk, alWrap((pc + 1)), nenv))
		}
	case alSym("l.clo.self"):
		cclo := xaireStCurClo(st)
		if (cclo == nil) {
			return alValues(nil, []any{alSym("trap"), "type", "l.clo.self called outside closure invocation"})
		} else {
			ok2, nenv := xaireBindDstsLoop(dsts, []any{cclo}, env, facts, chkf, dgen, mem, nth(1, fn))
			if (ok2 == nil) {
				return alValues(nil, nenv)
			} else {
				return alValues(true, xaireStWithPc(st, fn, blk, alWrap((pc + 1)), nenv))
			}
		}
	case alSym("l.cpu.has"):
		if ((xaireListLen(args) < 1) || (nth(1, nth(0, args)) == nil)) {
			return alValues(nil, []any{alSym("trap"), "arity", "l.cpu.has expects feature name"})
		} else {
			feat := nth(1, nth(0, args))
			ok2, nenv := xaireBindDstsLoop(
	dsts,
	[]any{xaireMkB1(xaireCpuHasP(feat))},
	env,
	facts,
	chkf,
	dgen,
	mem,
	nth(1, fn),
)
			if (ok2 == nil) {
				return alValues(nil, nenv)
			} else {
				return alValues(true, xaireStWithPc(st, fn, blk, alWrap((pc + 1)), nenv))
			}
		}
	case alSym("l.ptr.to.i64"):
		if (xaireListLen(args) < 1) {
			return alValues(nil, []any{alSym("trap"), "arity", "l.ptr.to.i64 expects 1 operand"})
		} else {
			ok, vals := xaireEvalOps(args, env, mdata, vt)
			if (ok == nil) {
				return alValues(nil, vals)
			} else {
				oki, iv := xaireReqInt(nth(0, vals), op)
				if (oki == nil) {
					return alValues(nil, iv)
				} else {
					ok2, nenv := xaireBindDstsLoop(dsts, []any{xaireMkI64(iv)}, env, facts, chkf, dgen, mem, nth(1, fn))
					if (ok2 == nil) {
						return alValues(nil, nenv)
					} else {
						return alValues(true, xaireStWithPc(st, fn, blk, alWrap((pc + 1)), nenv))
					}
				}
			}
		}
	case alSym("l.i64.to.ptr"):
		if (xaireListLen(args) < 1) {
			return alValues(nil, []any{alSym("trap"), "arity", "l.i64.to.ptr expects 1 operand"})
		} else {
			ok, vals := xaireEvalOps(args, env, mdata, vt)
			if (ok == nil) {
				return alValues(nil, vals)
			} else {
				oki, iv := xaireReqInt(nth(0, vals), op)
				if (oki == nil) {
					return alValues(nil, iv)
				} else {
					ok2, nenv := xaireBindDstsLoop(dsts, []any{xaireMkPtr(iv)}, env, facts, chkf, dgen, mem, nth(1, fn))
					if (ok2 == nil) {
						return alValues(nil, nenv)
					} else {
						return alValues(true, xaireStWithPc(st, fn, blk, alWrap((pc + 1)), nenv))
					}
				}
			}
		}
	case alSym("l.ptr.add"):
		if (xaireListLen(args) < 2) {
			return alValues(nil, []any{alSym("trap"), "arity", "l.ptr.add expects 2 operands"})
		} else {
			ok, vals := xaireEvalOps(args, env, mdata, vt)
			if (ok == nil) {
				return alValues(nil, vals)
			} else {
				okb, b := xaireReqInt(nth(0, vals), op)
				if (okb == nil) {
					return alValues(nil, b)
				} else {
					oko, off := xaireReqInt(nth(1, vals), op)
					if (oko == nil) {
						return alValues(nil, off)
					} else {
						ok2, nenv := xaireBindDstsLoop(dsts, []any{xaireMkPtr((b + off))}, env, facts, chkf, dgen, mem, nth(1, fn))
						if (ok2 == nil) {
							return alValues(nil, nenv)
						} else {
							return alValues(true, xaireStWithPc(st, fn, blk, alWrap((pc + 1)), nenv))
						}
					}
				}
			}
		}
	case alSym("l.val.from.i64"):
		if (xaireListLen(args) < 1) {
			return alValues(nil, []any{alSym("trap"), "arity", "l.val.from.i64 expects 1 operand"})
		} else {
			ok, vals := xaireEvalOps(args, env, mdata, vt)
			if (ok == nil) {
				return alValues(nil, vals)
			} else {
				oki, w := xaireReqInt(nth(0, vals), op)
				if (oki == nil) {
					return alValues(nil, w)
				} else {
					ok2, nenv := xaireBindDstsLoop(
	dsts,
	[]any{xaireWord64ToVal(xaireUwrap(w, 64))},
	env,
	facts,
	chkf,
	dgen,
	mem,
	nth(1, fn),
)
					if (ok2 == nil) {
						return alValues(nil, nenv)
					} else {
						return alValues(true, xaireStWithPc(st, fn, blk, alWrap((pc + 1)), nenv))
					}
				}
			}
		}
	case alSym("l.hp.get"):
		ok2, nenv := xaireBindDstsLoop(
	dsts,
	[]any{xaireMkI64(xaireStHp(st))},
	env,
	facts,
	chkf,
	dgen,
	mem,
	nth(1, fn),
)
		if (ok2 == nil) {
			return alValues(nil, nenv)
		} else {
			return alValues(true, xaireStWithPc(st, fn, blk, alWrap((pc + 1)), nenv))
		}
	case alSym("l.hp.set"):
		if (xaireListLen(args) < 1) {
			return alValues(nil, []any{alSym("trap"), "arity", "l.hp.set expects 1 operand"})
		} else {
			ok, vals := xaireEvalOps(args, env, mdata, vt)
			if (ok == nil) {
				return alValues(nil, vals)
			} else {
				oki, nhp := xaireReqInt(nth(0, vals), op)
				if (oki == nil) {
					return alValues(nil, nhp)
				} else {
					return alValues(true, xaireStWithMem(
						st,
						alWrap((pc + 1)),
						env,
						xaireStAgen(st),
						mem,
						xaireUwrap(nhp, 64),
						xaireStTc(st),
						1,
						xaireStAsize(st),
					))
				}
			}
		}
	case alSym("l.hl.get"):
		tc := xaireStTc(st)
		hl0 := alGet(tc, -1)
		hl := func() any {
			if numberp(hl0) {
				return hl0
			} else {
				ne := alGet(tc, 24)
				if numberp(ne) {
					return ne
				} else {
					return 268500992
				}
			}
		}()
		ok2, nenv := xaireBindDstsLoop(dsts, []any{xaireMkI64(hl)}, env, facts, chkf, dgen, mem, nth(1, fn))
		if (ok2 == nil) {
			return alValues(nil, nenv)
		} else {
			return alValues(true, xaireStWithPc(st, fn, blk, alWrap((pc + 1)), nenv))
		}
	case alSym("l.hl.set"):
		if (xaireListLen(args) < 1) {
			return alValues(nil, []any{alSym("trap"), "arity", "l.hl.set expects 1 operand"})
		} else {
			ok, vals := xaireEvalOps(args, env, mdata, vt)
			if (ok == nil) {
				return alValues(nil, vals)
			} else {
				oki, nhl := xaireReqInt(nth(0, vals), op)
				if (oki == nil) {
					return alValues(nil, nhl)
				} else {
					ntc := alPut(xaireStTc(st), -1, xaireUwrap(nhl, 64))
					return alValues(true, xaireStWithMem(
						st,
						alWrap((pc + 1)),
						env,
						xaireStAgen(st),
						mem,
						xaireStHp(st),
						ntc,
						1,
						xaireStAsize(st),
					))
				}
			}
		}
	case alSym("l.fp.get"):
		fp := (140737488355328 - ((1 + xaireStCfid(st)) * 64))
		ok2, nenv := xaireBindDstsLoop(dsts, []any{xaireMkI64(fp)}, env, facts, chkf, dgen, mem, nth(1, fn))
		if (ok2 == nil) {
			return alValues(nil, nenv)
		} else {
			return alValues(true, xaireStWithPc(st, fn, blk, alWrap((pc + 1)), nenv))
		}
	case alSym("l.sym.addr"):
		if ((xaireListLen(args) < 1) ||
			(!(alEq(alHead(nth(0, args)), alSym("imm-sym")))) ||
			(!(stringp(nth(1, nth(0, args)))))) {
			return alValues(nil, []any{alSym("trap"), "arity", "l.sym.addr expects (sym LABEL)"})
		} else {
			sname := nth(1, nth(0, args))
			addr := (4194304 + (xaireStrHash56(alCat("SYM:", sname)) * 8))
			ok2, nenv := xaireBindDstsLoop(dsts, []any{xaireMkI64(addr)}, env, facts, chkf, dgen, mem, nth(1, fn))
			if (ok2 == nil) {
				return alValues(nil, nenv)
			} else {
				return alValues(true, xaireStWithPc(st, fn, blk, alWrap((pc + 1)), nenv))
			}
		}
	case alSym("l.alloca"):
		if (xaireListLen(args) < 1) {
			return alValues(nil, []any{alSym("trap"), "arity", "l.alloca expects 1 operand"})
		} else {
			a0 := nth(0, args)
			if (!(alEq(alHead(a0), alSym("imm-i")))) {
				return alValues(nil, []any{alSym("trap"), "type", "l.alloca expects immediate integer size"})
			} else {
				sz := nth(1, a0)
				if ((!numberp(sz)) || f64p(sz) || (sz < 1) || (sz > 65536)) {
					return alValues(nil, []any{alSym("trap"), "bounds", "l.alloca size must be in 1..65536"})
				} else if ((xaireStFuel(st) - 1) < 0) {
					return alValues(nil, []any{alSym("trap"), "fuel", "l.alloca fuel limit exhausted"})
				} else {
					asz := (alDiv((sz + 15), 16) * 16)
					tc := xaireStTc(st)
					base := alMapGetOr(tc, -2, 536870912)
					nsp := (base + asz)
					m1 := xaireZeroMemLoop(mem, base, 0, asz)
					ntc := alPut(tc, -2, nsp)
					res := xaireMkPtr(base)
					ok2, nenv := xaireBindDstsLoop(dsts, []any{res}, env, facts, chkf, dgen, m1, nth(1, fn))
					if (ok2 == nil) {
						return alValues(nil, nenv)
					} else {
						return alValues(true, xaireStWithMem(
							st,
							alWrap((pc + 1)),
							nenv,
							xaireStAgen(st),
							m1,
							xaireStHp(st),
							ntc,
							1,
							xaireStAsize(st),
						))
					}
				}
			}
		}
	case alSym("l.icache.flush"):
		if (xaireListLen(args) < 2) {
			return alValues(nil, []any{alSym("trap"), "arity", "l.icache.flush expects 2 operands"})
		} else {
			ok, vals := xaireEvalOps(args, env, mdata, vt)
			if (ok == nil) {
				return alValues(nil, vals)
			} else {
				ok0, _b := xaireReqInt(nth(0, vals), op)
				if (ok0 == nil) {
					return alValues(nil, _b)
				} else {
					ok1, _l := xaireReqInt(nth(1, vals), op)
					if (ok1 == nil) {
						return alValues(nil, _l)
					} else {
						return alValues(true, xaireStWithPc(st, fn, blk, alWrap((pc + 1)), env))
					}
				}
			}
		}
	case alSym("l.fence"), alSym("l.spin-hint"):
		return alValues(true, xaireStWithPc(st, fn, blk, alWrap((pc + 1)), env))
	case alSym("l.sys"):
		sname := func() any { if (pairp(args) && stringp(nth(1, nth(0, args)))) { return nth(1, nth(0, args)) }; return "" }()
		return alValues(nil, []any{alSym("trap"), "cap", alCat("l.sys syscall not permitted in interpreter: ", sname)})
	case alSym("l.alloc"), alSym("l.alloc.fill"), alSym("l.tag"), alSym("l.addr"), alSym("l.load"), alSym("l.load.imm"), alSym("l.load.vol"), alSym("l.store"), alSym("l.loadx"), alSym("l.storex"), alSym("l.store.wb"), alSym("l.memcpy"), alSym("l.memset"), alSym("l.tc.load"), alSym("l.tc.store"), alSym("l.load.acq"), alSym("l.load.sc"), alSym("l.store.rel"), alSym("l.store.sc"), alSym("l.cas"), alSym("l.xchg"), alSym("l.xadd"):
		return xaireEvalLMem(inst, st)
	case alSym("v.load"), alSym("v.store"), alSym("v.add"), alSym("v.mul"), alSym("v.fma"), alSym("v.broadcast"), alSym("v.cmpeq"), alSym("v.movemask"), alSym("v.reduce"), alSym("v.or"), alSym("v.widen"), alSym("v.extract"), alSym("v.zeroupper"):
		return xaireEvalSimd(inst, st)
	default:
		return alValues(nil, []any{alSym("trap"), "user", alCat("unsupported instruction: ", op)})
	}
}

// Truncates excess multi-value results or pads missing slots with `nil` to match an exact target arity.
func xaireFitMvVals(xs XaaeAnyList, n int64, acc XaaeAnyList) XaaeAnyList {
	if (n <= 0) {
		return reverse(acc)
	} else if (xs == nil) {
		return xaireFitMvVals(nil, (n - 1), alCons(nil, acc))
	} else {
		return xaireFitMvVals(alTail(xs), (n - 1), alCons(alHead(xs), acc))
	}
}

// Pops any arenas owned by a returning call frame and marks their generations dead in `dead-gens`.
func xaireDropArenasForFrame(astk XaaeArenaStack, dgen XaaeGenSet, cfid int64) struct{ Head XaaeArenaStack; Tail XaaeGenSet } {
	if (pairp(astk) && (alTail(alHead(astk)) == cfid)) {
		return xaireDropArenasForFrame(alTail(astk), alPut(dgen, alHead(alHead(astk)), true), cfid)
	} else {
		return alCons(astk, dgen)
	}
}

// Resolves a `catch-result-count` attribute (literal count, prior `call`, `handler`, or `join`) for exact MV propagation.
func xaireResultCountAttr(attrs XaaeAnyList, args XaaeAnyList, env XaaeEnvMap) any {
	if (attrs == nil) {
		return nil
	} else {
		a := alHead(attrs)
		if alEqual(alHead(a), "catch-result-count") {
			v := nth(1, a)
			if (numberp(v) && (!f64p(v)) && (v >= 0) && (v <= 8)) {
				return v
			} else if (alEqual(v, "call") && pairp(args) && alEq(alHead(alHead(args)), alSym("var"))) {
				return xaireReadResultCount(env, alSym("xaire-call-results"), nth(1, alHead(args)))
			} else if (pairp(v) && pairp(alTail(v)) && stringp(nth(1, v))) {
				if alEqual(alHead(v), "handler") {
					return xaireReadResultCount(env, alSym("xaire-catch-results"), nth(1, v))
				} else if alEqual(alHead(v), "join") {
					return xaireReadResultCount(env, alSym("xaire-join-results"), nth(1, v))
				} else {
					return nil
				}
			} else {
				return nil
			}
		} else {
			return xaireResultCountAttr(alTail(attrs), args, env)
		}
	}
}

// Slices a returned value list down to the dynamic result count when fewer values were produced than static slots.
func xaireTakeResultCount(vals XaaeAnyList, count any) XaaeAnyList {
	n := xaireListLen(vals)
	if ((count == nil) || (count >= n)) {
		return vals
	} else {
		return xaireFitMvVals(vals, count, nil)
	}
}

// Reads a `catch-result-handler` attribute on `ret` to forward the dynamic MV count delivered to that catch handler.
func xaireRetResultCount(attrs XaaeAnyList, env XaaeEnvMap) any {
	if (attrs == nil) {
		return nil
	} else {
		a := alHead(attrs)
		if alEqual(alHead(a), "catch-result-handler") {
			handler := nth(1, a)
			if stringp(handler) {
				return xaireReadResultCount(env, alSym("xaire-catch-results"), handler)
			} else {
				return nil
			}
		} else {
			return xaireRetResultCount(alTail(attrs), env)
		}
	}
}

// Main terminator dispatcher for `jump`, `br`, `switch`, `ret`, `tailcall*`, `trap`, `h.case`,
// `unreachable`, and cross-function `h.catch-ret` with call-stack/arena unwinding and evacuation.
// local
// !caps: (!io !try)
func xaireExecTerm(term XaaeAnyList, st XaaeState) any {
	op := nth(1, term)
	args := nth(2, term)
	fn := xaireStFn(st)
	env := xaireStEnv(st)
	vt := nth(6, fn)
	dgen := xaireStDgen(st)
	mem := xaireStMem(st)
	chkf := xaireStChkf(st)
	mdata := xaireStData(st)
	fmap := xaireStFmap(st)
	__xar_case_k := alHead(term)
	switch __xar_case_k {
	case alSym("jump"):
		if ((xaireListLen(args) < 1) || (!(alEq(alHead(nth(0, args)), alSym("blk-ref"))))) {
			return alValues(nil, []any{alSym("trap"), "arity", "jump expects block ref"})
		} else {
			bref := nth(0, args)
			bname := nth(1, bref)
			bargs := nth(2, bref)
			attrs := nth(3, term)
			count := func() any { if (attrs == nil) { return nil }; return xaireResultCountAttr(attrs, bargs, env) }()
			nst := func() any {
				if ((count == nil) && (xaireReadResultCount(env, alSym("xaire-join-results"), bname) == nil)) {
					return st
				} else {
					return xaireStWithPc(
						st,
						fn,
						xaireStBlk(st),
						xaireStPc(st),
						xaireSaveResultCount(env, alSym("xaire-join-results"), bname, count),
					)
				}
			}()
			return xaireJumpToBlk(nst, fn, bname, bargs)
		}
	case alSym("br"):
		if (xaireListLen(args) < 3) {
			return alValues(nil, []any{alSym("trap"), "arity", "br expects cond and 2 targets"})
		} else {
			ok, cnd := xaireEvalOp(nth(0, args), env, mdata, vt)
			if (ok == nil) {
				return alValues(nil, cnd)
			} else {
				bref := func() any { if alTruthy(xaireB1TrueP(cnd)) { return nth(1, args) }; return nth(2, args) }()
				return xaireJumpToBlk(st, fn, nth(1, bref), nth(2, bref))
			}
		}
	case alSym("switch"):
		if (xaireListLen(args) < 1) {
			return alValues(nil, []any{alSym("trap"), "arity", "switch expects scrutinee"})
		} else {
			ok, v0 := xaireEvalOp(nth(0, args), env, mdata, vt)
			if (ok == nil) {
				return alValues(nil, v0)
			} else {
				okd, dv := xaireDeref(v0, dgen)
				if (okd == nil) {
					return alValues(nil, dv)
				} else {
					bref := xaireMatchCaseArms(dv, alTail(args), dgen)
					if (bref == nil) {
						return alValues(nil, []any{alSym("trap"), "bounds", "switch: no default block"})
					} else {
						return xaireJumpToBlk(st, fn, nth(1, bref), nth(2, bref))
					}
				}
			}
		}
	case alSym("ret"):
		ok, vals := xaireEvalOps(args, env, mdata, vt)
		if (ok == nil) {
			return alValues(nil, vals)
		} else {
			attrs := nth(3, term)
			count := alOr(
				xaireResultCountAttr(attrs, args, env),
				func() any {
					return xaireRetResultCount(attrs, env)
				},
			)
			rvals := xaireTakeResultCount(vals, count)
			cstk := xaireStCstk(st)
			if (cstk == nil) {
				return alValues(nil, alCons(alSym("done"), xaireReifyMemList(rvals, mem, dgen, nil)))
			} else {
				fr := alHead(cstk)
				rgs := nth(8, fr)
				if alEq(alHead(fr), alSym("try-frame")) {
					return xaireReturnRvals(rvals, nil, true, st)
				} else {
					okrg, rvals1 := xaireApplyFrameRgs(rgs, rvals, dgen, mem)
					if (okrg == nil) {
						return alValues(nil, rvals1)
					} else if alEq(alHead(fr), alSym("root-rg")) {
						return alValues(nil, alCons(alSym("done"), xaireReifyMemList(rvals1, mem, dgen, nil)))
					} else {
						rfn := nth(0, fr)
						rblk := nth(1, fr)
						rpc := nth(2, fr)
						renv := nth(3, fr)
						rdsts := nth(4, fr)
						rfid := nth(5, fr)
						rclo := nth(6, fr)
						nkstk := xaireDropCatchesForFrame(xaireStKstk(st), rfid)
						ad := xaireDropArenasForFrame(xaireStAstk(st), dgen, xaireStCfid(st))
						nastk := alHead(ad)
						ndgen := alTail(ad)
						rins := alVecRef(nth(3, rblk), alWrap((rpc - 1)))
						rfacts := nth(4, rins)
						ok2, nenv := func() any {
	if (rdsts == nil) {
		return alValues(true, renv)
	} else {
		return xaireBindDstsLoop(
			rdsts,
			func() any { if alTruthy(nth(7, fr)) { return xaireFitMvVals(rvals1, xaireListLen(rdsts), nil) }; return rvals1 }(),
			xaireSaveCallResultCount(rdsts, rvals1, renv),
			rfacts,
			chkf,
			ndgen,
			mem,
			nth(1, rfn),
		)
	}
}()
						if (ok2 == nil) {
							return alValues(nil, nenv)
						} else {
							return alValues(true, []any{
								rfn,
								rblk,
								rpc,
								nenv,
								alTail(cstk),
								nkstk,
								nastk,
								alVecRef(st, 7),
								ndgen,
								alVecRef(st, 9),
								mem,
								alVecRef(st, 11),
								alVecRef(st, 12),
								(alVecRef(st, 13) - 1),
								(alVecRef(st, 14) + 1),
								mdata,
								fmap,
								chkf,
								alVecRef(st, 18),
								rfid,
								alVecRef(st, 20),
								rclo,
							})
						}
					}
				}
			}
		}
	case alSym("tailcall"), alSym("tailcall.u"):
		if ((xaireListLen(args) < 1) || (nth(1, nth(0, args)) == nil)) {
			return alValues(nil, []any{alSym("trap"), "arity", alCat(op, " expects callee")})
		} else {
			cname := nth(1, nth(0, args))
			callee := alGet(fmap, cname)
			rg := xaireTermRetguard(nth(3, term))
			if (callee == nil) {
				return alValues(nil, []any{alSym("trap"), "user", alCat("tailcall unknown fn: ", cname)})
			} else {
				ok, vals := xaireEvalOps(alTail(args), env, mdata, vt)
				if (ok == nil) {
					return alValues(nil, vals)
				} else {
					return xaireExecCall(callee, vals, nil, true, xairePushTailRg(rg, st))
				}
			}
		}
	case alSym("tailcall.clo"):
		if (xaireListLen(args) < 1) {
			return alValues(nil, []any{alSym("trap"), "arity", "tailcall.clo expects closure"})
		} else {
			rg := xaireTermRetguard(nth(3, term))
			ok, vals := xaireEvalOps(args, env, mdata, vt)
			if (ok == nil) {
				return alValues(nil, vals)
			} else {
				return xaireExecCloCall(alHead(vals), alTail(vals), nil, true, xairePushTailRg(rg, st))
			}
		}
	case alSym("tailcall.rt"):
		if ((xaireListLen(args) < 1) || (nth(1, nth(0, args)) == nil)) {
			return alValues(nil, []any{alSym("trap"), "arity", "tailcall.rt expects runtime fn"})
		} else {
			cfid := xaireStCfid(st)
			kstk := xaireStKstk(st)
			astk := xaireStAstk(st)
			rg := xaireTermRetguard(nth(3, term))
			if ((pairp(kstk) && (nth(0, alHead(kstk)) == cfid)) ||
				(pairp(astk) && (alTail(alHead(astk)) == cfid))) {
				return alValues(nil, []any{alSym("trap"), "user", "tailcall.rt illegal inside active catch or arena region"})
			} else {
				rname := nth(1, nth(0, args))
				cfn := alGet(fmap, nth(1, nth(0, args)))
				st1 := xairePushTailRg(rg, st)
				ok, vals := xaireEvalOps(alTail(args), env, mdata, vt)
				if (ok == nil) {
					return alValues(nil, vals)
				} else if (!(cfn == nil)) {
					return xaireExecCall(cfn, vals, nil, true, st1)
				} else if alEqual(rname, "rt_b_funcall") {
					if (xaireListLen(vals) < 1) {
						return alValues(nil, []any{alSym("trap"), "arity", "rt_b_funcall expects closure"})
					} else {
						return xaireExecCloCall(alHead(vals), alTail(vals), nil, true, st1)
					}
				} else if alEqual(rname, "rt_b_apply") {
					if (xaireListLen(vals) < 2) {
						return alValues(nil, []any{alSym("trap"), "arity", "rt_b_apply expects closure and args"})
					} else {
						oka, fargs := xaireFlattenApplyArgs(alTail(vals), dgen, mem, nil)
						if (oka == nil) {
							return alValues(nil, fargs)
						} else {
							return xaireExecCloCall(alHead(vals), fargs, nil, true, st1)
						}
					}
				} else if alEqual(rname, "rt_b_write_stdout") {
					return xaireExecWriteStdout(vals, nil, true, st1)
				} else if alEqual(rname, "rt_b_xa_try") {
					return xaireExecXaTry(vals, nil, true, st1)
				} else if alEqual(rname, "rt_b_force") {
					return xaireExecForce(vals, nil, true, st1)
				} else if (alEqual(rname, "rt_b_vec_set") ||
					alEqual(rname, "rt_fbip_vec_set") ||
					alEqual(rname, "rt_b_put")) {
					return xaireExecVecSetOrPut(rname, vals, nil, true, st1)
				} else {
					okr, rvals := xaireCallRt(rname, vals, st1)
					if (okr == nil) {
						return alValues(nil, rvals)
					} else {
						return xaireReturnRvals(rvals, nil, true, st1)
					}
				}
			}
		}
	case alSym("h.catch-ret"):
		if (xaireStKstk(st) == nil) {
			return alValues(nil, []any{alSym("trap"), "user", "h.catch-ret with no active catch frame"})
		} else {
			ok, vals := xaireEvalOps(args, env, mdata, vt)
			if (ok == nil) {
				return alValues(nil, vals)
			} else {
				rvals := xaireTakeResultCount(vals, xaireResultCountAttr(nth(3, term), args, env))
				cf := alHead(xaireStKstk(st))
				nkstk := alTail(xaireStKstk(st))
				targetFid := nth(0, cf)
				targetFn := nth(1, cf)
				hname := nth(2, cf)
				senv := nth(3, cf)
				sadepth := nth(4, cf)
				extra := nth(5, cf)
				sclo := nth(6, cf)
				ncstk := xaireUnwindCstkTo(xaireStCstk(st), targetFid)
				outerAstk := xaireUnwindArenasTo(xaireStAstk(st), sadepth, dgen)
				nastk := alHead(outerAstk)
				ndgen := alTail(outerAstk)
				outerGen := func() any { if (nastk == nil) { return 0 }; return alHead(alHead(nastk)) }()
				evst := []any{mem, xaireStHp(st), xaireStAgen(st), xaireStAsize(st)}
				oke, eres := xaireEvacuateList(rvals, dgen, outerGen, evst, nil)
				if (oke == nil) {
					return alValues(nil, eres)
				} else {
					evacVals := alHead(eres)
					nev := alTail(eres)
					nmem := nth(0, nev)
					nhp := nth(1, nev)
					nagen := nth(2, nev)
					nasize := nth(3, nev)
					hblk := alGet(nth(4, targetFn), hname)
					if (hblk == nil) {
						return alValues(nil, []any{alSym("trap"), "user", alCat("catch handler block not found: ", hname)})
					} else {
						hparams := nth(2, hblk)
						np := xaireListLen(hparams)
						nv := xaireListLen(evacVals)
						ne := xaireListLen(extra)
						cand := func() any {
							if (np == 0) {
								return nil
							} else if ((ne > 0) && (np == nv)) {
								return evacVals
							} else if (ne > 0) {
								return xaireAppend(extra, evacVals)
							} else {
								return evacVals
							}
						}()
						bindVals := func() any { if (np == 0) { return nil }; return xaireFitMvVals(cand, np, nil) }()
						henv := xaireSaveResultCount(senv, alSym("xaire-catch-results"), hname, nv)
						ok2, nenv := xaireBindParamsLoop(
	hparams,
	bindVals,
	henv,
	chkf,
	ndgen,
	nmem,
	alCat(nth(1, targetFn), ":", hname),
)
						if (ok2 == nil) {
							return alValues(nil, nenv)
						} else {
							return alValues(true, []any{
								targetFn,
								hblk,
								0,
								nenv,
								ncstk,
								nkstk,
								nastk,
								alVecRef(st, 7),
								ndgen,
								nagen,
								nmem,
								nhp,
								alVecRef(st, 12),
								(alVecRef(st, 13) - 1),
								(alVecRef(st, 14) + 1),
								mdata,
								fmap,
								chkf,
								alVecRef(st, 18),
								targetFid,
								nasize,
								sclo,
							})
						}
					}
				}
			}
		}
	case alSym("trap"):
		kind := func() any { if (pairp(args) && stringp(nth(1, nth(0, args)))) { return nth(1, nth(0, args)) }; return "user" }()
		ok, rvals := func() any { if pairp(args) { return xaireEvalOps(alTail(args), env, mdata, vt) }; return alValues(true, nil) }()
		if (ok == nil) {
			return alValues(nil, rvals)
		} else if (rvals == nil) {
			return alValues(nil, []any{alSym("trap"), kind, kind})
		} else {
			okf, parts := xaireFmtTrapVals(rvals, dgen, mem, nil)
			if (okf == nil) {
				return alValues(nil, parts)
			} else {
				return alValues(nil, []any{alSym("trap"), kind, xaireJoinSp(parts)})
			}
		}
	case alSym("h.case"):
		if (xaireListLen(args) < 1) {
			return alValues(nil, []any{alSym("trap"), "arity", "h.case expects scrutinee"})
		} else {
			ok, v0 := xaireEvalOp(nth(0, args), env, mdata, vt)
			if (ok == nil) {
				return alValues(nil, v0)
			} else {
				okd, dv := xaireDeref(v0, dgen)
				if (okd == nil) {
					return alValues(nil, dv)
				} else {
					bref := xaireMatchCaseArms(dv, alTail(args), dgen)
					if (bref == nil) {
						return alValues(nil, []any{alSym("trap"), "bounds", "h.case: no matching arm and no default"})
					} else {
						return xaireJumpToBlk(st, fn, nth(1, bref), nth(2, bref))
					}
				}
			}
		}
	case alSym("unreachable"):
		return alValues(nil, []any{alSym("trap"), "user", "reached unreachable"})
	default:
		return alValues(nil, []any{alSym("trap"), "user", alCat("unsupported terminator: ", op)})
	}
}

// Unwinds the call stack down to the frame owning a `h.catch-ret` target handler, never crossing a `'try-frame`.
func xaireUnwindCstkTo(cstk XaaeAnyList, targetFid int64) XaaeAnyList {
	if (cstk == nil) {
		return nil
	} else {
		fr := alHead(cstk)
		if (alEq(alHead(fr), alSym("root-rg")) ||
			alEq(alHead(fr), alSym("try-frame")) ||
			(nth(5, fr) < targetFid)) {
			return cstk
		} else {
			return xaireUnwindCstkTo(alTail(cstk), targetFid)
		}
	}
}

// Formats a list of runtime values via `xaire-format-val` for multi-value output and trap messages.
func xaireFmtValsList(vals XaaeAnyList, acc XaaeStrList) XaaeStrList {
	return xaireListMapLoop(xaireFormatVal, vals, acc)
}

// Formats `(trap kind arg...)` operands with strings unquoted (matching `error` / `xa-try`) and arena/href deref.
func xaireFmtTrapVals(vals XaaeAnyList, dgen XaaeGenSet, mem XaaeMemMap, acc XaaeStrList) (any, any) {
	if (vals == nil) {
		return true, reverse(acc)
	} else {
		ok, dv := xaireDeref(alHead(vals), dgen)
		if (ok == nil) {
			return nil, dv
		} else {
			s := func() any { if stringp(dv) { return dv }; return xaireFormatVal(xaireReifyMemVal(dv, mem)) }()
			return xaireFmtTrapVals(alTail(vals), dgen, mem, alCons(s, acc))
		}
	}
}

// Syncs unpacked hot-loop registers `(fn, blk, pc, env, fuel, cyc)` back into the 22-slot engine state vector.
// local
func xaireSyncSt(st XaaeState, fn XaaeAnyList, blk XaaeAnyList, pc int64, env XaaeEnvMap, fuel int64, cyc int64) XaaeState {
	return []any{
		fn,
		blk,
		pc,
		env,
		alVecRef(st, 4),
		alVecRef(st, 5),
		alVecRef(st, 6),
		alVecRef(st, 7),
		alVecRef(st, 8),
		alVecRef(st, 9),
		alVecRef(st, 10),
		alVecRef(st, 11),
		alVecRef(st, 12),
		fuel,
		cyc,
		alVecRef(st, 15),
		alVecRef(st, 16),
		alVecRef(st, 17),
		alVecRef(st, 18),
		alVecRef(st, 19),
		alVecRef(st, 20),
		alVecRef(st, 21),
	}
}

// Fast-path lookup for a `'var` operand (or `'imm-i`/`'imm-nil`/`'imm-t`) in `xaire-bind-call-fast`/`xaire-bind-edge-fast`.
// local
func xaireEvalEdgeOp(op XaaeAnyList, srcEnv XaaeEnvMap, mdata XaaeStrMap, vt XaaeStrMap) (any, any) {
	if alEq(alHead(op), alSym("var")) {
		v := alMapGetOr(srcEnv, alHead(alTail(op)), xaireMissingOperand)
		if alEq(v, xaireMissingOperand) {
			return nil, nil
		} else {
			return true, v
		}
	} else {
		return xaireEvalOp(op, srcEnv, mdata, vt)
	}
}

// Evaluates 0..3 edge/call operands against `src-env` and binds them in parallel into `dst-env` without an intermediate list.
// local
func xaireBindEdgeFast(params XaaeAnyList, argOps XaaeAnyList, srcEnv XaaeEnvMap, dstEnv XaaeEnvMap, mdata XaaeStrMap, vt XaaeStrMap) any {
	if ((params == nil) && (argOps == nil)) {
		return alValues(true, dstEnv)
	} else if (pairp(params) && pairp(argOps)) {
		p1 := alTail(params)
		a1 := alTail(argOps)
		if ((p1 == nil) && (a1 == nil)) {
			ok0, v0 := xaireEvalEdgeOp(alHead(argOps), srcEnv, mdata, vt)
			if (ok0 == nil) {
				return alValues(nil, nil)
			} else {
				return alValues(true, alPut(dstEnv, alHead(alHead(params)), v0))
			}
		} else if (pairp(p1) && pairp(a1)) {
			p2 := alTail(p1)
			a2 := alTail(a1)
			if ((p2 == nil) && (a2 == nil)) {
				ok0, v0 := xaireEvalEdgeOp(alHead(argOps), srcEnv, mdata, vt)
				if (ok0 == nil) {
					return alValues(nil, nil)
				} else {
					ok1, v1 := xaireEvalEdgeOp(alHead(a1), srcEnv, mdata, vt)
					if (ok1 == nil) {
						return alValues(nil, nil)
					} else {
						return alValues(true, alPut(alPut(dstEnv, alHead(alHead(params)), v0), alHead(alHead(p1)), v1))
					}
				}
			} else if (pairp(p2) && (alTail(p2) == nil) && pairp(a2) && (alTail(a2) == nil)) {
				ok0, v0 := xaireEvalEdgeOp(alHead(argOps), srcEnv, mdata, vt)
				if (ok0 == nil) {
					return alValues(nil, nil)
				} else {
					ok1, v1 := xaireEvalEdgeOp(alHead(a1), srcEnv, mdata, vt)
					if (ok1 == nil) {
						return alValues(nil, nil)
					} else {
						ok2, v2 := xaireEvalEdgeOp(alHead(a2), srcEnv, mdata, vt)
						if (ok2 == nil) {
							return alValues(nil, nil)
						} else {
							return alValues(true, alPut(alPut(alPut(dstEnv, alHead(alHead(params)), v0), alHead(alHead(p1)), v1), alHead(alHead(p2)), v2))
						}
					}
				}
			} else {
				return alValues(nil, nil)
			}
		} else {
			return alValues(nil, nil)
		}
	} else {
		return alValues(nil, nil)
	}
}

// Evaluates 0..3 call operands against `src-env` and binds both `fparams` and `eparams` into a fresh frame map in one pass.
// local
func xaireBindCallFast(fparams XaaeAnyList, eparams XaaeAnyList, argOps XaaeAnyList, srcEnv XaaeEnvMap, mdata XaaeStrMap, vt XaaeStrMap) any {
	if ((fparams == nil) && (eparams == nil) && (argOps == nil)) {
		return alValues(true, map[any]any{})
	} else if (pairp(fparams) && pairp(eparams) && pairp(argOps)) {
		f1 := alTail(fparams)
		e1 := alTail(eparams)
		a1 := alTail(argOps)
		fn0 := alHead(alHead(fparams))
		en0 := alHead(alHead(eparams))
		if ((f1 == nil) && (e1 == nil) && (a1 == nil)) {
			op0 := alHead(argOps)
			v0 := func() any { if alEq(alHead(op0), alSym("var")) { return alMapGetOr(srcEnv, alHead(alTail(op0)), xaireMissingOperand) }; return xaireMissingOperand }()
			if (!(alEq(v0, xaireMissingOperand))) {
				m0 := alPut(map[any]any{}, fn0, v0)
				return alValues(true, func() any { if alEqual(fn0, en0) { return m0 }; return alPut(m0, en0, v0) }())
			} else {
				ok0, rv0 := xaireEvalOp(op0, srcEnv, mdata, vt)
				if (ok0 == nil) {
					return alValues(nil, nil)
				} else {
					m0 := alPut(map[any]any{}, fn0, rv0)
					return alValues(true, func() any { if alEqual(fn0, en0) { return m0 }; return alPut(m0, en0, rv0) }())
				}
			}
		} else if (pairp(f1) && pairp(e1) && pairp(a1)) {
			f2 := alTail(f1)
			e2 := alTail(e1)
			a2 := alTail(a1)
			fn1 := alHead(alHead(f1))
			en1 := alHead(alHead(e1))
			if ((f2 == nil) && (e2 == nil) && (a2 == nil)) {
				op0 := alHead(argOps)
				op1 := alHead(a1)
				v0 := func() any { if alEq(alHead(op0), alSym("var")) { return alMapGetOr(srcEnv, alHead(alTail(op0)), xaireMissingOperand) }; return xaireMissingOperand }()
				v1 := func() any { if alEq(alHead(op1), alSym("var")) { return alMapGetOr(srcEnv, alHead(alTail(op1)), xaireMissingOperand) }; return xaireMissingOperand }()
				if ((!(alEq(v0, xaireMissingOperand))) && (!(alEq(v1, xaireMissingOperand)))) {
					m0 := alPut(alPut(map[any]any{}, fn0, v0), fn1, v1)
					m1 := func() any { if alEqual(fn0, en0) { return m0 }; return alPut(m0, en0, v0) }()
					return alValues(true, func() any { if alEqual(fn1, en1) { return m1 }; return alPut(m1, en1, v1) }())
				} else {
					ok0, rv0 := xaireEvalOp(op0, srcEnv, mdata, vt)
					if (ok0 == nil) {
						return alValues(nil, nil)
					} else {
						ok1, rv1 := xaireEvalOp(op1, srcEnv, mdata, vt)
						if (ok1 == nil) {
							return alValues(nil, nil)
						} else {
							m0 := alPut(alPut(map[any]any{}, fn0, rv0), fn1, rv1)
							m1 := func() any { if alEqual(fn0, en0) { return m0 }; return alPut(m0, en0, rv0) }()
							return alValues(true, func() any { if alEqual(fn1, en1) { return m1 }; return alPut(m1, en1, rv1) }())
						}
					}
				}
			} else if (pairp(f2) &&
				(alTail(f2) == nil) &&
				pairp(e2) &&
				(alTail(e2) == nil) &&
				pairp(a2) &&
				(alTail(a2) == nil)) {
				fn2 := alHead(alHead(f2))
				en2 := alHead(alHead(e2))
				op0 := alHead(argOps)
				op1 := alHead(a1)
				op2 := alHead(a2)
				v0 := func() any { if alEq(alHead(op0), alSym("var")) { return alMapGetOr(srcEnv, alHead(alTail(op0)), xaireMissingOperand) }; return xaireMissingOperand }()
				v1 := func() any { if alEq(alHead(op1), alSym("var")) { return alMapGetOr(srcEnv, alHead(alTail(op1)), xaireMissingOperand) }; return xaireMissingOperand }()
				v2 := func() any { if alEq(alHead(op2), alSym("var")) { return alMapGetOr(srcEnv, alHead(alTail(op2)), xaireMissingOperand) }; return xaireMissingOperand }()
				if ((!(alEq(v0, xaireMissingOperand))) &&
					(!(alEq(v1, xaireMissingOperand))) &&
					(!(alEq(v2, xaireMissingOperand)))) {
					m0 := alPut(alPut(alPut(map[any]any{}, fn0, v0), fn1, v1), fn2, v2)
					m1 := func() any { if alEqual(fn0, en0) { return m0 }; return alPut(m0, en0, v0) }()
					m2 := func() any { if alEqual(fn1, en1) { return m1 }; return alPut(m1, en1, v1) }()
					return alValues(true, func() any { if alEqual(fn2, en2) { return m2 }; return alPut(m2, en2, v2) }())
				} else {
					ok0, rv0 := xaireEvalOp(op0, srcEnv, mdata, vt)
					if (ok0 == nil) {
						return alValues(nil, nil)
					} else {
						ok1, rv1 := xaireEvalOp(op1, srcEnv, mdata, vt)
						if (ok1 == nil) {
							return alValues(nil, nil)
						} else {
							ok2, rv2 := xaireEvalOp(op2, srcEnv, mdata, vt)
							if (ok2 == nil) {
								return alValues(nil, nil)
							} else {
								m0 := alPut(alPut(alPut(map[any]any{}, fn0, rv0), fn1, rv1), fn2, rv2)
								m1 := func() any { if alEqual(fn0, en0) { return m0 }; return alPut(m0, en0, rv0) }()
								m2 := func() any { if alEqual(fn1, en1) { return m1 }; return alPut(m1, en1, rv1) }()
								return alValues(true, func() any { if alEqual(fn2, en2) { return m2 }; return alPut(m2, en2, rv2) }())
							}
						}
					}
				}
			} else {
				return alValues(nil, nil)
			}
		} else {
			return alValues(nil, nil)
		}
	} else {
		return alValues(nil, nil)
	}
}

// Fast-path lookup macro for an SSA variable operand in `env`, returning `xaire-missing-operand` when non-var or unbound.
// macro
func xaireFastVar(op any, env any) any {
	return alQuasiquote(alList(alSym("let"), alList(alList(alSym("_xfv_op"), alUnquote(op))), alList(alSym("if"), alList(alSym("eq"), alList(alSym("car"), alSym("_xfv_op")), alList(alSym("quote"), alSym("var"))), alList(alSym("get-or"), alUnquote(env), alList(alSym("cadr"), alSym("_xfv_op")), alSym("xaire-missing-operand")), alSym("xaire-missing-operand"))))
}

// Cold fallback for instructions/terminators that mutate memory, stack, or take slow/trapping paths.
// local
// !caps: (!io !try)
func xaireStepSlowInst(inst XaaeAnyList, fn XaaeAnyList, blk XaaeAnyList, pc int64, env XaaeEnvMap, fuel int64, cyc int64, st XaaeState) any {
	st1 := xaireSyncSt(st, fn, blk, pc, env, fuel, cyc)
	ok, res := xaireExecInst(inst, st1)
	if (!(ok == nil)) {
		nfn := alVecRef(res, 0)
		nblk := alVecRef(res, 1)
		ninsts := nth(3, nblk)
		return xaireStepLoopFast(
			nfn,
			nblk,
			ninsts,
			alLen(ninsts),
			alVecRef(res, 2),
			alVecRef(res, 3),
			alVecRef(res, 13),
			alVecRef(res, 14),
			res,
		)
	} else {
		ok2, res2 := xaireUnwindTrap(res, st1)
		if (!(ok2 == nil)) {
			nfn := alVecRef(res2, 0)
			nblk := alVecRef(res2, 1)
			ninsts := nth(3, nblk)
			return xaireStepLoopFast(
				nfn,
				nblk,
				ninsts,
				alLen(ninsts),
				alVecRef(res2, 2),
				alVecRef(res2, 3),
				alVecRef(res2, 13),
				alVecRef(res2, 14),
				res2,
			)
		} else if (pairp(res2) && alEq(alHead(res2), alSym("xaire-halt"))) {
			return alValues(nth(1, res2), nth(2, res2))
		} else {
			return alValues(res2, xaireStTc(st1))
		}
	}
}

// Cold fallback for terminators not handled inline by `xaire-step-loop-fast`.
// local
// !caps: (!io !try)
func xaireStepSlowTerm(term XaaeAnyList, fn XaaeAnyList, blk XaaeAnyList, pc int64, env XaaeEnvMap, fuel int64, cyc int64, st XaaeState) any {
	st1 := xaireSyncSt(st, fn, blk, pc, env, fuel, cyc)
	ok, res := xaireExecTerm(term, st1)
	if (!(ok == nil)) {
		nfn := alVecRef(res, 0)
		nblk := alVecRef(res, 1)
		ninsts := nth(3, nblk)
		return xaireStepLoopFast(
			nfn,
			nblk,
			ninsts,
			alLen(ninsts),
			alVecRef(res, 2),
			alVecRef(res, 3),
			alVecRef(res, 13),
			alVecRef(res, 14),
			res,
		)
	} else {
		ok2, res2 := xaireUnwindTrap(res, st1)
		if (!(ok2 == nil)) {
			nfn := alVecRef(res2, 0)
			nblk := alVecRef(res2, 1)
			ninsts := nth(3, nblk)
			return xaireStepLoopFast(
				nfn,
				nblk,
				ninsts,
				alLen(ninsts),
				alVecRef(res2, 2),
				alVecRef(res2, 3),
				alVecRef(res2, 13),
				alVecRef(res2, 14),
				res2,
			)
		} else if (pairp(res2) && alEq(alHead(res2), alSym("xaire-halt"))) {
			return alValues(nth(1, res2), nth(2, res2))
		} else {
			return alValues(res2, xaireStTc(st1))
		}
	}
}

// Unpacked tail-recursive hot step loop keeping `(fn, blk, insts, ninsts, pc, env, fuel, cyc)` in registers
// and executing pure AIR-H arithmetic, comparisons, constants, branches, jumps, and tailcalls with zero state-vector copies.
// local
// !caps: (!io !try)
func xaireStepLoopFast(fn XaaeAnyList, blk XaaeAnyList, insts []any, ninsts int64, pc int64, env XaaeEnvMap, fuel int64, cyc int64, st XaaeState) any {
	if (fuel <= 0) {
		return alValues([]any{alSym("trap"), "fuel", "fuel limit exhausted"}, xaireStTc(st))
	} else if (pc < ninsts) {
		inst := alVecRef(insts, pc)
		tag := alHead(inst)
		dsts := alHead(alTail(inst))
		args := alHead(alTail(alTail(alTail(inst))))
		facts := alHead(alTail(alTail(alTail(alTail(inst)))))
		chkf := xaireStChkf(st)
		if (pairp(dsts) && (alTail(dsts) == nil) && ((chkf == nil) || (facts == nil))) {
			dnm := alHead(alHead(dsts))
			__xar_case_k := tag
			switch __xar_case_k {
			case alSym("h.const"):
				if pairp(args) {
					op0 := alHead(args)
					t0 := alHead(op0)
					if (alEq(t0, alSym("imm-i")) || alEq(t0, alSym("imm-f"))) {
						return xaireStepLoopFast(
							fn,
							blk,
							insts,
							ninsts,
							alWrap((pc + 1)),
							alPut(env, dnm, alHead(alTail(op0))),
							alWrap((fuel - 1)),
							alWrap((cyc + 1)),
							st,
						)
					} else {
						return xaireStepSlowInst(inst, fn, blk, pc, env, fuel, cyc, st)
					}
				} else {
					return xaireStepSlowInst(inst, fn, blk, pc, env, fuel, cyc, st)
				}
			case alSym("h.add"), alSym("h.sub"), alSym("h.mul"), alSym("h.div"), alSym("h.mod"):
				if (pairp(args) && pairp(alTail(args)) && (alTail(alTail(args)) == nil)) {
					v0 := xaireFastVar(alHead(args), env)
					v1 := xaireFastVar(alHead(alTail(args)), env)
					if (numberp(v0) &&
						numberp(v1) &&
						(((!(alEq(tag, alSym("h.div")))) && (!(alEq(tag, alSym("h.mod"))))) || (!(v1 == 0)))) {
						r := func() any {
							__xar_case_k_2 := tag
							switch __xar_case_k_2 {
							case alSym("h.add"):
								return (v0 + v1)
							case alSym("h.sub"):
								return (v0 - v1)
							case alSym("h.mul"):
								return (v0 * v1)
							case alSym("h.div"):
								return alDiv(v0, v1)
							default:
								return alMod(v0, v1)
							}
						}()
						if ((xaireStAstk(st) == nil) || alTruthy(xaireFixnumP(r))) {
							return xaireStepLoopFast(
								fn,
								blk,
								insts,
								ninsts,
								alWrap((pc + 1)),
								alPut(env, dnm, r),
								alWrap((fuel - 1)),
								alWrap((cyc + 1)),
								st,
							)
						} else {
							return xaireStepSlowInst(inst, fn, blk, pc, env, fuel, cyc, st)
						}
					} else {
						return xaireStepSlowInst(inst, fn, blk, pc, env, fuel, cyc, st)
					}
				} else {
					return xaireStepSlowInst(inst, fn, blk, pc, env, fuel, cyc, st)
				}
			case alSym("h.lt"), alSym("h.le"), alSym("h.gt"), alSym("h.ge"), alSym("h.num.eq"):
				if (pairp(args) && pairp(alTail(args)) && (alTail(alTail(args)) == nil)) {
					v0 := xaireFastVar(alHead(args), env)
					v1 := xaireFastVar(alHead(alTail(args)), env)
					if (numberp(v0) && numberp(v1)) {
						b := func() any {
							__xar_case_k_2 := tag
							switch __xar_case_k_2 {
							case alSym("h.lt"):
								return (v0 < v1)
							case alSym("h.le"):
								return (v0 <= v1)
							case alSym("h.gt"):
								return (v0 > v1)
							case alSym("h.ge"):
								return (v0 >= v1)
							default:
								return (v0 == v1)
							}
						}()
						return xaireStepLoopFast(
							fn,
							blk,
							insts,
							ninsts,
							alWrap((pc + 1)),
							alPut(env, dnm, func() any { if alTruthy(b) { return []any{alSym("xaire-b1"), true} }; return []any{alSym("xaire-b1"), nil} }()),
							alWrap((fuel - 1)),
							alWrap((cyc + 1)),
							st,
						)
					} else {
						return xaireStepSlowInst(inst, fn, blk, pc, env, fuel, cyc, st)
					}
				} else {
					return xaireStepSlowInst(inst, fn, blk, pc, env, fuel, cyc, st)
				}
			case alSym("h.fx.add"), alSym("h.fx.sub"), alSym("h.fx.mul"), alSym("h.fx.and"), alSym("h.fx.or"), alSym("h.fx.xor"), alSym("h.fx.shl"), alSym("h.fx.shr"):
				if (pairp(args) && pairp(alTail(args)) && (alTail(alTail(args)) == nil)) {
					v0 := xaireFastVar(alHead(args), env)
					v1 := xaireFastVar(alHead(alTail(args)), env)
					if (alTruthy(xaireFixnumP(v0)) && alTruthy(xaireFixnumP(v1))) {
						r := func() any {
							__xar_case_k_2 := tag
							switch __xar_case_k_2 {
							case alSym("h.fx.add"):
								return alWrap((v0 + v1))
							case alSym("h.fx.sub"):
								return alWrap((v0 - v1))
							case alSym("h.fx.mul"):
								return alWrap((v0 * v1))
							case alSym("h.fx.and"):
								return (v0 & v1)
							case alSym("h.fx.or"):
								return (v0 | v1)
							case alSym("h.fx.xor"):
								return (v0 ^ v1)
							case alSym("h.fx.shl"):
								return alWrap(alShl(v0, (v1 & 63)))
							default:
								return alShr(v0, (v1 & 63))
							}
						}()
						return xaireStepLoopFast(
							fn,
							blk,
							insts,
							ninsts,
							alWrap((pc + 1)),
							alPut(env, dnm, r),
							alWrap((fuel - 1)),
							alWrap((cyc + 1)),
							st,
						)
					} else {
						return xaireStepSlowInst(inst, fn, blk, pc, env, fuel, cyc, st)
					}
				} else {
					return xaireStepSlowInst(inst, fn, blk, pc, env, fuel, cyc, st)
				}
			case alSym("h.fx.eq"), alSym("h.fx.lt"), alSym("h.fx.le"), alSym("h.fx.gt"), alSym("h.fx.ge"):
				if (pairp(args) && pairp(alTail(args)) && (alTail(alTail(args)) == nil)) {
					v0 := xaireFastVar(alHead(args), env)
					v1 := xaireFastVar(alHead(alTail(args)), env)
					if (alTruthy(xaireFixnumP(v0)) && alTruthy(xaireFixnumP(v1))) {
						b := func() any {
							__xar_case_k_2 := tag
							switch __xar_case_k_2 {
							case alSym("h.fx.eq"):
								return (v0 == v1)
							case alSym("h.fx.lt"):
								return (v0 < v1)
							case alSym("h.fx.le"):
								return (v0 <= v1)
							case alSym("h.fx.gt"):
								return (v0 > v1)
							default:
								return (v0 >= v1)
							}
						}()
						return xaireStepLoopFast(
							fn,
							blk,
							insts,
							ninsts,
							alWrap((pc + 1)),
							alPut(env, dnm, func() any { if alTruthy(b) { return []any{alSym("xaire-b1"), true} }; return []any{alSym("xaire-b1"), nil} }()),
							alWrap((fuel - 1)),
							alWrap((cyc + 1)),
							st,
						)
					} else {
						return xaireStepSlowInst(inst, fn, blk, pc, env, fuel, cyc, st)
					}
				} else {
					return xaireStepSlowInst(inst, fn, blk, pc, env, fuel, cyc, st)
				}
			case alSym("h.eq"), alSym("h.ne"):
				if (pairp(args) && pairp(alTail(args)) && (alTail(alTail(args)) == nil)) {
					v0 := xaireFastVar(alHead(args), env)
					v1 := xaireFastVar(alHead(alTail(args)), env)
					if ((!(alEq(v0, xaireMissingOperand))) &&
						(!(alEq(v1, xaireMissingOperand))) &&
						(!pairp(v0)) &&
						(!pairp(v1))) {
						b := func() any { if alEq(tag, alSym("h.eq")) { return alEq(v0, v1) }; return (!(alEq(v0, v1))) }()
						return xaireStepLoopFast(
							fn,
							blk,
							insts,
							ninsts,
							alWrap((pc + 1)),
							alPut(env, dnm, func() any { if alTruthy(b) { return []any{alSym("xaire-b1"), true} }; return []any{alSym("xaire-b1"), nil} }()),
							alWrap((fuel - 1)),
							alWrap((cyc + 1)),
							st,
						)
					} else {
						return xaireStepSlowInst(inst, fn, blk, pc, env, fuel, cyc, st)
					}
				} else {
					return xaireStepSlowInst(inst, fn, blk, pc, env, fuel, cyc, st)
				}
			case alSym("h.null?"):
				if (pairp(args) && (alTail(args) == nil)) {
					v0 := xaireFastVar(alHead(args), env)
					if ((!(alEq(v0, xaireMissingOperand))) && (!pairp(v0))) {
						return xaireStepLoopFast(
							fn,
							blk,
							insts,
							ninsts,
							alWrap((pc + 1)),
							alPut(env, dnm, func() any { if (v0 == nil) { return []any{alSym("xaire-b1"), true} }; return []any{alSym("xaire-b1"), nil} }()),
							alWrap((fuel - 1)),
							alWrap((cyc + 1)),
							st,
						)
					} else {
						return xaireStepSlowInst(inst, fn, blk, pc, env, fuel, cyc, st)
					}
				} else {
					return xaireStepSlowInst(inst, fn, blk, pc, env, fuel, cyc, st)
				}
			default:
				return xaireStepSlowInst(inst, fn, blk, pc, env, fuel, cyc, st)
			}
		} else {
			return xaireStepSlowInst(inst, fn, blk, pc, env, fuel, cyc, st)
		}
	} else {
		term := nth(4, blk)
		ttag := alHead(term)
		targs := alHead(alTail(alTail(term)))
		chkf := xaireStChkf(st)
		if (!(chkf == nil)) {
			return xaireStepSlowTerm(term, fn, blk, pc, env, fuel, cyc, st)
		} else {
			__xar_case_k := ttag
			switch __xar_case_k {
			case alSym("br"):
				if (pairp(targs) && pairp(alTail(targs)) && pairp(alTail(alTail(targs)))) {
					cnd := xaireFastVar(alHead(targs), env)
					if alEq(cnd, xaireMissingOperand) {
						return xaireStepSlowTerm(term, fn, blk, pc, env, fuel, cyc, st)
					} else {
						bref := func() any { if alTruthy(xaireB1TrueP(cnd)) { return alHead(alTail(targs)) }; return alHead(alTail(alTail(targs))) }()
						tblk := alGet(nth(4, fn), alHead(alTail(bref)))
						if (tblk == nil) {
							return xaireStepSlowTerm(term, fn, blk, pc, env, fuel, cyc, st)
						} else {
							ok, nenv := xaireBindEdgeFast(
	nth(2, tblk),
	alHead(alTail(alTail(bref))),
	env,
	env,
	xaireStData(st),
	nth(6, fn),
)
							if (ok == nil) {
								return xaireStepSlowTerm(term, fn, blk, pc, env, fuel, cyc, st)
							} else {
								ni := nth(3, tblk)
								return xaireStepLoopFast(fn, tblk, ni, alLen(ni), 0, nenv, alWrap((fuel - 1)), alWrap((cyc + 1)), st)
							}
						}
					}
				} else {
					return xaireStepSlowTerm(term, fn, blk, pc, env, fuel, cyc, st)
				}
			case alSym("jump"):
				if ((alHead(alTail(alTail(alTail(term)))) == nil) &&
					pairp(targs) &&
					alEq(alHead(alHead(targs)), alSym("blk-ref")) &&
					(alMapGetOr(env, alSym("xaire-join-results"), nil) == nil)) {
					bref := alHead(targs)
					tblk := alGet(nth(4, fn), alHead(alTail(bref)))
					if (tblk == nil) {
						return xaireStepSlowTerm(term, fn, blk, pc, env, fuel, cyc, st)
					} else {
						ok, nenv := xaireBindEdgeFast(
	nth(2, tblk),
	alHead(alTail(alTail(bref))),
	env,
	env,
	xaireStData(st),
	nth(6, fn),
)
						if (ok == nil) {
							return xaireStepSlowTerm(term, fn, blk, pc, env, fuel, cyc, st)
						} else {
							ni := nth(3, tblk)
							return xaireStepLoopFast(fn, tblk, ni, alLen(ni), 0, nenv, alWrap((fuel - 1)), alWrap((cyc + 1)), st)
						}
					}
				} else {
					return xaireStepSlowTerm(term, fn, blk, pc, env, fuel, cyc, st)
				}
			case alSym("tailcall"), alSym("tailcall.u"):
				if ((alHead(alTail(alTail(alTail(term)))) == nil) &&
					(xaireStKstk(st) == nil) &&
					(xaireStAstk(st) == nil) &&
					pairp(targs) &&
					(!(alHead(alTail(alHead(targs))) == nil))) {
					callee := alGet(xaireStFmap(st), alHead(alTail(alHead(targs))))
					if (callee == nil) {
						return xaireStepSlowTerm(term, fn, blk, pc, env, fuel, cyc, st)
					} else {
						eblk := alGet(nth(4, callee), nth(5, callee))
						if (!(eblk == nil)) {
							ok, env2 := xaireBindCallFast(nth(2, callee), nth(2, eblk), alTail(targs), env, xaireStData(st), nth(6, fn))
							if (ok == nil) {
								return xaireStepSlowTerm(term, fn, blk, pc, env, fuel, cyc, st)
							} else {
								ni := nth(3, eblk)
								st2 := func() any { if (xaireStCurClo(st) == nil) { return st }; return alPut(st, 21, nil) }()
								return xaireStepLoopFast(
									callee,
									eblk,
									ni,
									alLen(ni),
									0,
									env2,
									alWrap((fuel - 1)),
									alWrap((cyc + 1)),
									st2,
								)
							}
						} else {
							return xaireStepSlowTerm(term, fn, blk, pc, env, fuel, cyc, st)
						}
					}
				} else {
					return xaireStepSlowTerm(term, fn, blk, pc, env, fuel, cyc, st)
				}
			default:
				return xaireStepSlowTerm(term, fn, blk, pc, env, fuel, cyc, st)
			}
		}
	}
}

// Main trampoline step loop (100% tail-recursive), returning (values outcome final-tc) with `xa-try` trap unwinding.
// local
// !caps: (!io !try)
func xaireStepLoop(st XaaeState) any {
	fn := xaireStFn(st)
	blk := xaireStBlk(st)
	insts := nth(3, blk)
	return xaireStepLoopFast(
		fn,
		blk,
		insts,
		alLen(insts),
		xaireStPc(st),
		xaireStEnv(st),
		xaireStFuel(st),
		xaireStCyc(st),
		st,
	)
}

// Coerces a parsed CLI literal argument into the raw AIR-L wrapper expected by an entry parameter's declared type.
func xaireCoerceCliArg(arg any, pty any) any {
	if alEqual(pty, "i64") {
		return xaireMkI64(func() any { if numberp(arg) { return arg }; return 0 }())
	} else if alEqual(pty, "i32") {
		return xaireMkIntTyped(func() any { if numberp(arg) { return arg }; return 0 }(), "i32")
	} else if alEqual(pty, "i16") {
		return xaireMkIntTyped(func() any { if numberp(arg) { return arg }; return 0 }(), "i16")
	} else if alEqual(pty, "i8") {
		return xaireMkIntTyped(func() any { if numberp(arg) { return arg }; return 0 }(), "i8")
	} else if alEqual(pty, "f64") {
		return xaireMkF64(
			func() any {
				if f64p(arg) {
					return arg
				} else if numberp(arg) {
					return f64(arg)
				} else {
					return f64(0)
				}
			}(),
		)
	} else if alEqual(pty, "f32") {
		return xaireMkF64(
			xaireRoundF32(
				func() any {
					if f64p(arg) {
						return arg
					} else if numberp(arg) {
						return f64(arg)
					} else {
						return f64(0)
					}
				}(),
			),
		)
	} else if alEqual(pty, "b1") {
		return xaireMkB1((!(arg == nil)))
	} else if alEqual(pty, "ptr") {
		return xaireMkPtr(func() any { if numberp(arg) { return arg }; return 0 }())
	} else {
		return arg
	}
}

// Coerces CLI arguments pairwise against the entry function's parameter list.
func xaireCoerceCliArgs(args XaaeAnyList, params XaaeAnyList, acc XaaeAnyList) XaaeAnyList {
	if (args == nil) {
		return reverse(acc)
	} else if (params == nil) {
		return xaireAppend(reverse(acc), args)
	} else {
		return xaireCoerceCliArgs(
			alTail(args),
			alTail(params),
			alCons(xaireCoerceCliArg(alHead(args), nth(1, alHead(params))), acc),
		)
	}
}

// Writes a `raw` data section's byte sequence into virtual memory and yields the updated memory and byte length.
func xaireWriteRawBytesLoop(mem XaaeMemMap, addr any, bs XaaeIntList, i int64) (any, any) {
	if (bs == nil) {
		return mem, i
	} else {
		return xaireWriteRawBytesLoop(
			xaireWriteByte(mem, (addr + i), alHead(bs)),
			addr,
			alTail(bs),
			alWrap((i + 1)),
		)
	}
}

// Allocates all `xaire-raw-bytes` module data buffers into virtual memory (8-byte aligned from
// 0x08000000) and rebinds their data labels to raw pointers.
func xaireMaterializeRawDataLoop(keys XaaeStrList, mdata XaaeStrMap, mem XaaeMemMap, dptr any) (any, any) {
	if (keys == nil) {
		return mdata, mem
	} else {
		k := alHead(keys)
		v := alGet(mdata, k)
		if alTruthy(xaireTagHeadP(v, alSym("xaire-raw-bytes"))) {
			nmem, nbytes := xaireWriteRawBytesLoop(mem, dptr, nth(1, v), 0)
			step := func() any { if (nbytes <= 0) { return 8 }; return (alDiv((nbytes + 7), 8) * 8) }()
			nmdata := alPut(mdata, k, xaireMkPtr(dptr))
			return xaireMaterializeRawDataLoop(alTail(keys), nmdata, nmem, (dptr + step))
		} else {
			return xaireMaterializeRawDataLoop(alTail(keys), mdata, mem, dptr)
		}
	}
}

// Extracts the concatenated stdout string recorded in TC slot -3 when running with I/O capture enabled.
func xaireTcCapturedStdout(tc XaaeMemMap) string {
	cap_2 := alGet(tc, -3)
	if (pairp(cap_2) && alEq(alHead(cap_2), alSym("capture"))) {
		return bytesConcat(reverse(alTail(cap_2)))
	} else {
		return ""
	}
}

// Materializes raw data, selects the entry function, binds coerced CLI args, and runs the step loop
// with optional stdout capture into TC slot -3 (returning `(values outcome captured-stdout)`).
// !caps: (!io !try)
func xaireEvalModuleOpts(mod XaaeAnyList, fnNameOpt *string, cliArgs XaaeAnyList, fuel any, checkFacts bool, captureIo bool) (XaaeAnyList, string) {
	mdata0 := nth(2, mod)
	fmap := nth(3, mod)
	forder := nth(4, mod)
	fname := func() any {
		if (!(fnNameOpt == nil)) {
			return fnNameOpt
		} else if alHas(fmap, "xa_main") {
			return "xa_main"
		} else if alHas(fmap, "main") {
			return "main"
		} else {
			return alListHeadOr(forder, "xa_main")
		}
	}()
	entryFn := alGet(fmap, fname)
	if (entryFn == nil) {
		return []any{alSym("trap"), "user", alCat("function not found: ", fname)}, ""
	} else {
		mdata, mem := xaireMaterializeRawDataLoop(mapKeys(mdata0), mdata0, map[any]any{}, 134217728)
		fparams := nth(2, entryFn)
		cargs := xaireCoerceCliArgs(cliArgs, fparams, nil)
		bmap := nth(4, entryFn)
		eblk := alGet(bmap, nth(5, entryFn))
		tc0 := xaireTcInit()
		tc := func() any { if alTruthy(captureIo) { return alPut(tc0, -3, alCons(alSym("capture"), nil)) }; return tc0 }()
		ok, env1 := xaireBindParamsLoop(fparams, cargs, map[any]any{}, checkFacts, map[any]any{}, mem, fname)
		if (ok == nil) {
			return env1, ""
		} else {
			ok2, env2 := xaireBindParamsLoop(
	nth(2, eblk),
	cargs,
	env1,
	checkFacts,
	map[any]any{},
	mem,
	alCat(fname, ":entry"),
)
			if (ok2 == nil) {
				return env2, ""
			} else {
				res, finalTc := xaireStepLoop(
	[]any{
		entryFn,
		eblk,
		0,
		env2,
		nil,
		nil,
		nil,
		1,
		map[any]any{},
		map[any]any{},
		mem,
		xaireHpInit(),
		tc,
		fuel,
		0,
		mdata,
		fmap,
		checkFacts,
		1,
		0,
		map[any]any{},
		nil,
	},
)
				erets := nth(3, entryFn)
				en := xaireListLen(erets)
				fres := func() any {
					if (pairp(res) &&
						alEq(alHead(res), alSym("done")) &&
						(!(alTruthy(xaireVarResultsP(nth(7, entryFn))))) &&
						(en >= 1) &&
						(xaireListLen(alTail(res)) < en)) {
						return alCons(alSym("done"), xaireFitMvVals(alTail(res), en, nil))
					} else {
						return res
					}
				}()
				return fres, xaireTcCapturedStdout(finalTc)
			}
		}
	}
}

// Materializes raw data, selects the entry function (`--call`, `xa_main`, `main`, or first func),
// binds coerced CLI args, and starts the trampoline step loop.
// !caps: (!io !try)
func xaireEvalModule(mod XaaeAnyList, fnNameOpt *string, cliArgs XaaeAnyList, fuel any, checkFacts bool) XaaeAnyList {
	res, _out := xaireEvalModuleOpts(mod, fnNameOpt, cliArgs, fuel, checkFacts, nil)
	return res
}

// Parses an AIR module source string and executes it, turning parse failures into `(trap "parse" ...)` results.
// !caps: (!io !try)
func xaireRunSrc(src any, fnName *string, args XaaeAnyList, fuel any, checkFacts bool) XaaeAnyList {
	mr := xaireParseModule(src)
	if alTruthy(xaireErrP(mr)) {
		return []any{alSym("trap"), "parse", alTail(mr)}
	} else {
		return xaireEvalModule(alTail(mr), fnName, args, fuel, checkFacts)
	}
}

// Parses and runs an AIR module with stdout capture enabled, returning `(values outcome captured-stdout)`.
// !caps: (!io !try)
func xaireRunSrcIo(src any, fnName *string, args XaaeAnyList, fuel any, checkFacts bool) (XaaeAnyList, string) {
	mr := xaireParseModule(src)
	if alTruthy(xaireErrP(mr)) {
		return []any{alSym("trap"), "parse", alTail(mr)}, ""
	} else {
		return xaireEvalModuleOpts(alTail(mr), fnName, args, fuel, checkFacts, true)
	}
}

// Formats a terminal interpreter outcome (`done`, `trap`, or `fact-fail`) into its canonical CLI/test output line.
func xaireResOkStr(res XaaeAnyList) string {
	if alEq(alHead(res), alSym("done")) {
		vs := alTail(res)
		if (vs == nil) {
			return "(values)"
		} else if (alTail(vs) == nil) {
			return xaireFormatVal(alHead(vs))
		} else {
			return alCat("(values ", alCat(xaireJoinSp(xaireFmtValsList(vs, nil)), ")"))
		}
	} else if alEq(alHead(res), alSym("trap")) {
		return alCat("(trap ", alCat(nth(1, res), alCat(" ", alCat(formatSexp(nth(2, res)), ")"))))
	} else {
		return alCat("(fact-fail ", alCat(formatSexp(nth(1, res)), ")"))
	}
}

// Executes one self-test AIR module against an expected result tag/value and records its pass/fail entry.
// local
// !caps: (!io !try)
func xaireStCheck(name string, src string, fn *string, args XaaeAnyList, fuel any, chk bool, expTag AlSym, expVal string, acc XaaeStList) XaaeStList {
	res, _out := xaireRunSrcIo(src, fn, args, fuel, chk)
	tag := alHead(res)
	pass := func() any {
		if (!(alEq(tag, expTag))) {
			return nil
		} else if alEq(expTag, alSym("done")) {
			return alEqual(xaireResOkStr(res), expVal)
		} else if alEq(expTag, alSym("trap")) {
			return alEqual(nth(1, res), expVal)
		} else if alEq(expTag, alSym("fact-fail")) {
			return true
		} else {
			return nil
		}
	}()
	return alCons([]any{name, pass, xaireResOkStr(res), expVal}, acc)
}

// Executes one self-test AIR module with stdout capture and verifies both outcome and exact stdout bytes.
// local
// !caps: (!io !try)
func xaireStCheckIo(name string, src string, fn *string, args XaaeAnyList, fuel any, chk bool, expTag AlSym, expVal string, expOut string, acc XaaeStList) XaaeStList {
	res, out := xaireRunSrcIo(src, fn, args, fuel, chk)
	tag := alHead(res)
	resOk := func() any {
		if (!(alEq(tag, expTag))) {
			return nil
		} else if alEq(expTag, alSym("done")) {
			return alEqual(xaireResOkStr(res), expVal)
		} else if alEq(expTag, alSym("trap")) {
			return alEqual(nth(1, res), expVal)
		} else if alEq(expTag, alSym("fact-fail")) {
			return true
		} else {
			return nil
		}
	}()
	pass := alAnd(resOk, func() any { return alEqual(out, expOut) })
	return alCons([]any{
		name,
		pass,
		alCat(xaireResOkStr(res), alCat(" stdout=", formatSexp(out))),
		alCat(expVal, alCat(" stdout=", formatSexp(expOut))),
	}, acc)
}

// Runs the built-in AIR-H, AIR-L, TCO, arena, catch-ret, IEEE-754/FMA, SIMD, atomic,
// fact-check, and privileged-op regression suite.
// !caps: (!io !try)
func xaireRunAllSelfTests() XaaeStList {
	acc := nil
	m1 := "(air-module m1\n                (func sum-list ((xs val) (acc val)) -> (val)\n                  (block entry ((xs val) (acc val))\n                    (= (c b1) (h.null? xs))\n                    (br c done step))\n                  (block done () (ret acc))\n                  (block step ()\n                    (= p (h.refine xs (kind pair)))\n                    (= tl (h.cdr p))\n                    (= hd (h.car p))\n                    (= s (h.add acc hd))\n                    (jump entry tl s)))\n                (func xa_main () -> (val)\n                  (block entry ()\n                    (= n0 (h.const nil))\n                    (= c4 (h.const 40)) (= l4 (h.cons c4 n0))\n                    (= c3 (h.const 30)) (= l3 (h.cons c3 l4))\n                    (= c2 (h.const 20)) (= l2 (h.cons c2 l3))\n                    (= c1 (h.const 10)) (= l1 (h.cons c1 l2))\n                    (= z (h.const 0))\n                    (= r (call sum-list l1 z))\n                    (ret r))))"
	acc_2 := xaireStCheck("1.airh_sum_list", m1, "xa_main", nil, 100000, true, alSym("done"), "100", acc)
	m2 := "(air-module m2\n                (func fact ((n val) (acc val)) -> (val)\n                  (block entry ((n val) (acc val))\n                    (= one (h.const 1))\n                    (= done? (h.le n one))\n                    (br done? bdone bstep))\n                  (block bdone () (ret acc))\n                  (block bstep ()\n                    (= one2 (h.const 1))\n                    (= n1 (h.sub n one2))\n                    (= acc1 (h.mul acc n))\n                    (tailcall fact n1 acc1)))\n                (func xa_main () -> (val)\n                  (block entry ()\n                    (= n (h.const 25))\n                    (= a (h.const 1))\n                    (= r (call fact n a))\n                    (ret r))))"
	acc_3 := xaireStCheck(
		"2.airh_fact25_bigint",
		m2,
		"xa_main",
		nil,
		100000,
		true,
		alSym("done"),
		"15511210043330985984000000",
		acc_2,
	)
	m3 := "(air-module m3\n                (func ping ((n val) (acc val)) -> (val)\n                  (block entry ((n val) (acc val))\n                    (= z (h.const 0))\n                    (= c (h.le n z))\n                    (br c done step))\n                  (block done () (ret acc))\n                  (block step ()\n                    (= one (h.const 1))\n                    (= n1 (h.sub n one))\n                    (= a1 (h.add acc one))\n                    (tailcall pong n1 a1)))\n                (func pong ((n val) (acc val)) -> (val)\n                  (block entry ((n val) (acc val))\n                    (= z (h.const 0))\n                    (= c (h.le n z))\n                    (br c done step))\n                  (block done () (ret acc))\n                  (block step ()\n                    (= one (h.const 1))\n                    (= n1 (h.sub n one))\n                    (= a1 (h.add acc one))\n                    (tailcall ping n1 a1)))\n                (func xa_main () -> (val)\n                  (block entry ()\n                    (= n (h.const 50000))\n                    (= z (h.const 0))\n                    (tailcall ping n z))))"
	acc_4 := xaireStCheck(
		"3.mutual_tco_50000",
		m3,
		"xa_main",
		nil,
		2000000,
		nil,
		alSym("done"),
		"50000",
		acc_3,
	)
	m4 := "(air-module m4\n                (func xa_main () -> (val val)\n                  (block entry ()\n                    (= m (h.const -1152921504606846976))\n                    (= neg1 (h.const -1))\n                    (= big (h.div m neg1))\n                    (= fxw (h.fx.div m neg1))\n                    (ret big fxw))))"
	acc_5 := xaireStCheck(
		"4.hdiv_vs_hfxdiv",
		m4,
		"xa_main",
		nil,
		10000,
		nil,
		alSym("done"),
		"(values 1152921504606846976 -1152921504606846976)",
		acc_4,
	)
	m5 := "(air-module m5\n                (func xa_main () -> (val)\n                  (block entry ()\n                    (= a (h.const 10)) (= b (h.const 0))\n                    (= r (h.div a b)) (ret r))))"
	acc_6 := xaireStCheck("5.hdiv_div0_trap", m5, "xa_main", nil, 1000, nil, alSym("trap"), "div0", acc_5)
	m6 := "(air-module m6\n                (func xa_main () -> (val)\n                  (block entry ()\n                    (= a (h.const 1152921504606846975))\n                    (= one (h.const 1))\n                    (= w (h.fx.add a one))\n                    (= s65 (h.const 65))\n                    (= sh (h.fx.shl one s65))\n                    (= xr (h.fx.xor sh one))\n                    (= res (h.fx.add w xr))\n                    (ret res))))"
	acc_7 := xaireStCheck(
		"6.hfx_wrap_shift64",
		m6,
		"xa_main",
		nil,
		1000,
		nil,
		alSym("done"),
		"-1152921504606846973",
		acc_6,
	)
	m7 := "(air-module m7\n                (func xa_main () -> (val)\n                  (block entry ()\n                    (= c1 (h.const 10)) (= c2 (h.const 20)) (= c3 (h.const 30))\n                    (= v (h.vec.new c1 c2 c3))\n                    (= neg1 (h.const -1))\n                    (= last (h.vec.ref v neg1))\n                    (= i1 (h.const 1)) (= c99 (h.const 99))\n                    (= v2 (h.vec.set.reuse v i1 c99))\n                    (= mid (h.vec.ref v2 i1))\n                    (= ln (h.vec.len v2))\n                    (= s1 (h.add last mid))\n                    (= s2 (h.add s1 ln))\n                    (ret s2))))"
	acc_8 := xaireStCheck("7.hvec_ops_neg_reuse", m7, "xa_main", nil, 1000, nil, alSym("done"), "132", acc_7)
	m7b := "(air-module m7b\n                 (func xa_main () -> (val)\n                   (block entry ()\n                     (= c1 (h.const 1))\n                     (= v (h.vec.new c1))\n                     (= i5 (h.const 5))\n                     (= r (h.vec.ref v i5))\n                     (ret r))))"
	acc_9 := xaireStCheck(
		"8.hvec_bounds_trap",
		m7b,
		"xa_main",
		nil,
		1000,
		nil,
		alSym("trap"),
		"bounds",
		acc_8,
	)
	m9 := "(air-module m9\n                (func add-k ((k val) (x val)) -> (val)\n                  (block entry ((k val) (x val))\n                    (= s (h.add k x)) (ret s)))\n                (func xa_main () -> (val)\n                  (block entry ()\n                    (= k (h.const 7))\n                    (= clo (h.clo.new add-k k))\n                    (= arg (h.const 35))\n                    (= cv (call.clo clo arg))\n                    (= s1 (h.const (str \"ab\"))) (= s2 (h.const (str \"cd\")))\n                    (= sc (h.str.cat s1 s2))\n                    (= sl (h.str.len sc))\n                    (= i2 (h.const 2))\n                    (= ch (h.str.byte sc i2))\n                    (= mp0 (h.const (quote nil)))\n                    (= r1 (h.add cv sl))\n                    (= r2 (h.add r1 ch))\n                    (ret r2))))"
	acc_10 := xaireStCheck("9.hclo_and_hstr", m9, "xa_main", nil, 1000, nil, alSym("done"), "145", acc_9)
	m9b := "(air-module m9b\n                 (func xa_main ((m val)) -> (val)\n                   (block entry ((m val))\n                     (= k1 (h.const (sym a))) (= v1 (h.const 11))\n                     (= k2 (h.const (sym b))) (= v2 (h.const 31))\n                     (= m1 (h.map.put m k1 v1))\n                     (= m2 (h.map.put.reuse m1 k2 v2))\n                     (= g1 (h.map.get m2 k1))\n                     (= g2 (h.map.get m2 k2))\n                     (= s (h.add g1 g2))\n                     (ret s))))"
	acc_11 := xaireStCheck(
		"10.hmap_put_get",
		m9b,
		"xa_main",
		[]any{map[any]any{}},
		1000,
		nil,
		alSym("done"),
		"42",
		acc_10,
	)
	m11 := "(air-module m11\n                 (func thrower ((x val) (y val)) -> (val)\n                   (block entry ((x val) (y val))\n                     (h.arena.enter)\n                     (= p (h.cons x y))\n                     (h.catch-ret x y p)))\n                 (func mid ((a val) (b val)) -> (val val val)\n                   (block entry ((a val) (b val))\n                     (= r (call thrower a b))\n                     (ret r r r)))\n                 (func xa_main () -> (val val val)\n                   (block entry ()\n                     (= a (h.const 10)) (= b (h.const 20))\n                     (h.catch.enter (blk caught))\n                     (= (r1 r2 r3) (call mid a b))\n                     (h.catch.exit)\n                     (ret r1 r2 r3))\n                   (block caught ((v0 val) (v1 val) (vp val))\n                     (= hd (h.car vp))\n                     (= tl (h.cdr vp))\n                     (= s (h.add hd tl))\n                     (ret v0 v1 s))))"
	acc_12 := xaireStCheck(
		"11.catch_ret_mv_unwind",
		m11,
		"xa_main",
		nil,
		1000,
		nil,
		alSym("done"),
		"(values 10 20 30)",
		acc_11,
	)
	m12 := "(air-module m12\n                 (func xa_main () -> (val)\n                   (block entry ()\n                     (h.arena.enter)\n                     (= a (h.const 11)) (= b (h.const 22))\n                     (= p (h.cons a b))\n                     (= p2 (h.arena.exit p))\n                     (= x (h.car p2))\n                     (= y (h.cdr p2))\n                     (= s (h.add x y))\n                     (ret s))))"
	acc_13 := xaireStCheck("12.arena_evac_ok", m12, "xa_main", nil, 1000, nil, alSym("done"), "33", acc_12)
	m12b := "(air-module m12b\n                  (func xa_main () -> (val)\n                    (block entry ()\n                      (h.arena.enter)\n                      (= a (h.const 11)) (= b (h.const 22))\n                      (= dead (h.cons a b))\n                      (= keep (h.const 7))\n                      (= _k (h.arena.exit keep))\n                      (= boom (h.car dead))\n                      (ret boom))))"
	acc_14 := xaireStCheck(
		"13.arena_uaf_trap",
		m12b,
		"xa_main",
		nil,
		1000,
		nil,
		alSym("trap"),
		"arena-use-after-free",
		acc_13,
	)
	m14 := "(air-module m14\n                 (func xa_main () -> (val val)\n                   (block entry ()\n                     (= a (h.const 1)) (= b (h.const 2))\n                     (jump swapped b a))\n                   (block swapped ((x val) (y val))\n                     (ret x y))))"
	acc_15 := xaireStCheck(
		"14.block_param_swap",
		m14,
		"xa_main",
		nil,
		1000,
		nil,
		alSym("done"),
		"(values 2 1)",
		acc_14,
	)
	m14b := "(air-module m14b\n                  (func xa_main () -> (val)\n                    (block entry () (jump loop))\n                    (block loop () (h.fuel) (jump loop))))"
	acc_16 := xaireStCheck("15.fuel_trap", m14b, "xa_main", nil, 200, nil, alSym("trap"), "fuel", acc_15)
	m16 := "(air-module m16\n                 (func xa_main () -> (i64 i64 i64)\n                   (block entry ()\n                     (= (p ptr) (l.alloc (i 24) (i 2056)))\n                     (l.store i64 p (i 8) (i 111))\n                     (l.store i64 p (i 16) (i 222))\n                     (= (v val) (l.tag p (i 1)))\n                     (= (c0 i64) (l.load i64 v (i 7)))\n                     (= (c1 i64) (l.load i64 v (i 15)))\n                     (= (hdr i64) (l.load i64 v (i -1)))\n                     (ret c0 c1 hdr))))"
	acc_17 := xaireStCheck(
		"16.airl_tag_folded_mem",
		m16,
		"xa_main",
		nil,
		1000,
		nil,
		alSym("done"),
		"(values 111 222 2056)",
		acc_16,
	)
	m17 := "(air-module m17\n                 (func xa_main () -> (i64 b1 i64 b1 i64 b1)\n                   (block entry ()\n                     (= ((s1 i64) (ov1 b1)) (l.add.ovf (i 9223372036854775807) (i 1)))\n                     (= ((p1 i64) (ov2 b1)) (l.mul.ovf (i 4294967296) (i 4294967296)))\n                     (= ((d1 i64) (bw b1)) (l.sub.c (i 1) (i 2)))\n                     (ret s1 ov1 p1 ov2 d1 bw))))"
	acc_18 := xaireStCheck(
		"17.airl_ovf_carry",
		m17,
		"xa_main",
		nil,
		1000,
		nil,
		alSym("done"),
		"(values -9223372036854775808 t 0 t -1 t)",
		acc_17,
	)
	m18 := "(air-module m18\n                 (func xa_main () -> (i64 i64 val val val val)\n                   (block entry ()\n                     (= (q i64) (l.sdiv (i -9223372036854775808) (i -1)))\n                     (= (r i64) (l.srem (i -9223372036854775808) (i -1)))\n                     (= lo (l.fix.word q) (facts fix))\n                     (= hi (l.fix.word (i 9223372036854775807)) (facts fix))\n                     (= neg (l.fix.word (i -7)) (facts fix))\n                     (= small (l.fix.word (i 15)) (facts fix))\n                     (ret q r lo hi neg small))))"
	acc_19 := xaireStCheck(
		"18.airl_sdiv_min_neg1",
		m18,
		"xa_main",
		nil,
		1000,
		true,
		alSym("done"),
		"(values -9223372036854775808 0 -1152921504606846976 1152921504606846975 -1 1)",
		acc_18,
	)
	m18b := "(air-module m18b\n                  (func xa_main () -> (i64)\n                    (block entry ()\n                      (= (q i64) (l.sdiv (i 7) (i 0)))\n                      (ret q))))"
	acc_20 := xaireStCheck(
		"19.airl_sdiv_div0",
		m18b,
		"xa_main",
		nil,
		1000,
		nil,
		alSym("trap"),
		"div0",
		acc_19,
	)
	m20 := "(air-module m20\n                 (func xa_main () -> (i64 i64 i64 i64)\n                   (block entry ()\n                     (= (z1 i64) (l.clz (i 0)))\n                     (= (z2 i64) (l.ctz (i 0)))\n                     (= (rr i64) (l.rotr32 (i 1) (i 1)))\n                     (= (pc i64) (l.popcnt (i 255)))\n                     (ret z1 z2 rr pc))))"
	acc_21 := xaireStCheck(
		"20.airl_clz_ctz_rotr32",
		m20,
		"xa_main",
		nil,
		1000,
		nil,
		alSym("done"),
		"(values 64 64 2147483648 8)",
		acc_20,
	)
	m21 := "(air-module m21\n                 (func xa_main () -> (i64 i64 i64)\n                   (block entry ()\n                     (= (i1 i64) (l.cvt.i64.f64 (f nan)))\n                     (= (i2 i64) (l.cvt.i64.f64 (f 1e30)))\n                     (= (a f64) (l.fadd (f 1.0) (f #x3cb0000000000000)))\n                     (= (b f64) (l.fsub (f 1.0) (f #x3cb0000000000000)))\n                     (= (fm f64) (l.fma a b (f -1.0)))\n                     (= (fb i64) (l.bitcast i64 fm))\n                     (ret i1 i2 fb))))"
	acc_22 := xaireStCheck(
		"21.airl_f64_sentinel_fma",
		m21,
		"xa_main",
		nil,
		1000,
		nil,
		alSym("done"),
		"(values -9223372036854775808 -9223372036854775808 -5084563979301289984)",
		acc_21,
	)
	m22 := "(air-module m22\n                 (func xa_main () -> (i64 b1 i64 i64)\n                   (block entry ()\n                     (= (p ptr) (l.alloc (i 16) (i 8)))\n                     (l.store i64 p (i 8) (i 10))\n                     (= ((old1 i64) (ok1 b1)) (l.cas i64 p (i 8) (i 10) (i 25)) (ord acqrel))\n                     (= (old2 i64) (l.xadd i64 p (i 8) (i 5)) (ord acqrel))\n                     (= (fin i64) (l.load.acq i64 p (i 8)) (ord acq))\n                     (ret old1 ok1 old2 fin))))"
	acc_23 := xaireStCheck(
		"22.airl_atomics",
		m22,
		"xa_main",
		nil,
		1000,
		nil,
		alSym("done"),
		"(values 10 t 25 30)",
		acc_22,
	)
	m22b := "(air-module m22b\n                  (func xa_main () -> (i64)\n                    (block entry ()\n                      (= (p ptr) (l.alloc (i 16) (i 8)))\n                      (= (r i64) (l.xadd i64 p (i 3) (i 1)) (ord acqrel))\n                      (ret r))))"
	acc_24 := xaireStCheck(
		"23.airl_atomic_misaligned",
		m22b,
		"xa_main",
		nil,
		1000,
		nil,
		alSym("trap"),
		"bounds",
		acc_23,
	)
	m24 := "(air-module m24\n                 (func xa_main () -> (i64)\n                   (block entry ()\n                     (= (va (v f64 4)) (v.broadcast (type (v f64 4)) (f 2.0)))\n                     (= (vb (v f64 4)) (v.broadcast (type (v f64 4)) (f 3.0)))\n                     (= (vc (v f64 4)) (v.broadcast (type (v f64 4)) (f 1.5)))\n                     (= (vd (v f64 4)) (v.fma va vb vc))\n                     (= (sum f64) (v.reduce add vd))\n                     (= (res i64) (l.cvt.i64.f64 sum))\n                     (ret res))))"
	acc_25 := xaireStCheck(
		"24.airl_simd_vfma_reduce",
		m24,
		"xa_main",
		nil,
		1000,
		nil,
		alSym("done"),
		"30",
		acc_24,
	)
	m25 := "(air-module m25\n                 (func xa_main ((xs val (kind pair)) (n val (fix (range 1 10) nonzero))) -> (val)\n                   (block entry ((xs val (kind pair)) (n val (fix (range 1 10) nonzero)))\n                     (= p (h.refine xs (tag 1)))\n                     (= hd (h.car p))\n                     (= s (h.add hd n))\n                     (ret s))))"
	acc_26 := xaireStCheck(
		"25.check_facts_pass",
		m25,
		"xa_main",
		[]any{alCons(32, nil), 10},
		1000,
		true,
		alSym("done"),
		"42",
		acc_25,
	)
	m25b := "(air-module m25b\n                  (func xa_main ((xs val)) -> (val)\n                    (block entry ((xs val))\n                      (= p (h.refine xs (kind pair)))\n                      (ret p))))"
	acc_27 := xaireStCheck(
		"26.check_facts_bad_kind",
		m25b,
		"xa_main",
		[]any{99},
		1000,
		true,
		alSym("fact-fail"),
		"",
		acc_26,
	)
	m25c := "(air-module m25c\n                  (func xa_main ((n val nonzero)) -> (val)\n                    (block entry ((n val nonzero)) (ret n))))"
	acc_28 := xaireStCheck(
		"27.check_facts_bad_nonzero",
		m25c,
		"xa_main",
		[]any{0},
		1000,
		true,
		alSym("fact-fail"),
		"",
		acc_27,
	)
	m25d := "(air-module m25d\n                  (func xa_main () -> (val)\n                    (block entry ()\n                      (= x (h.const 15) (facts (range 0 10)))\n                      (ret x))))"
	acc_29 := xaireStCheck(
		"28.check_facts_bad_range",
		m25d,
		"xa_main",
		nil,
		1000,
		true,
		alSym("fact-fail"),
		"",
		acc_28,
	)
	m26 := "(air-module m26\n                 (func xa_main () -> (val)\n                   (block entry ()\n                     (= c1 (h.const 1)) (= c2 (h.const 2)) (= c3 (h.const 3))\n                     (= v (h.vec.new c1 c2 c3))\n                     (= n (h.vec.len v) (facts (len-of v)))\n                     (ret n))))"
	acc_30 := xaireStCheck(
		"29.check_facts_len_of",
		m26,
		"xa_main",
		nil,
		1000,
		true,
		alSym("done"),
		"3",
		acc_29,
	)
	m30 := "(air-module m30\n                 (func xa_main () -> (i64 val)\n                   (block entry ()\n                     (= k (h.const (sym beta)))\n                     (h.case k ((alpha (b_a)) (beta (b_b))) (default (b_def))))\n                   (block b_a () (= r0 (h.const 1)) (ret (i 0) r0))\n                   (block b_b ()\n                     (= f1 (h.f64.box (f 3.5)))\n                     (= (f2 f64) (h.f64.unbox f1))\n                     (= (f7 f64) (l.fmul f2 (f 2.0)))\n                     (= (i2 i64) (l.cvt.i64.f64 f7))\n                     (= st (h.struct.new raw-i64-struct i2 (i 35)))\n                     (= (v1 i64) (h.struct.get raw-i64-struct st (i 0)))\n                     (= (v2 i64) (h.struct.get raw-i64-struct st (i 1)))\n                     (= (sum i64) (l.add v1 v2))\n                     (= c1 (h.const 1)) (= c2 (h.const 2)) (= cnil (h.const nil))\n                     (= xs1 (h.cons c2 cnil))\n                     (= xs (h.cons c1 xs1))\n                     (= rev (h.rev.reuse xs))\n                     (= h2 (h.car rev))\n                     (= c40 (h.const 40))\n                     (= res (h.add c40 h2))\n                     (ret sum res))\n                   (block b_def () (= r9 (h.const 0)) (ret (i 0) r9))))"
	acc_31 := xaireStCheck(
		"30.hcase_struct_f64_rev",
		m30,
		"xa_main",
		nil,
		1000,
		nil,
		alSym("done"),
		"(values 42 42)",
		acc_30,
	)
	m31 := "(air-module m31\n                 (func thrower ((x val)) -> (val)\n                   (block entry ((x val))\n                     (h.catch-ret x)))\n                 (func mid ((x val)) -> (val val val)\n                   (block entry ((x val))\n                     (h.catch.enter (blk caught))\n                     (= z (call thrower x))\n                     (h.catch.exit)\n                     (ret z z z))\n                   (block caught ((a val) (b val) (c val))\n                     (ret a b c)))\n                 (func xa_main () -> (val val val)\n                   (block entry ()\n                     (= v (h.const 42))\n                     (= (r1 r2 r3) (call mid v))\n                     (ret r1 r2 r3))))"
	acc_32 := xaireStCheck(
		"31.catch_ret_nonroot_mv_pad",
		m31,
		"xa_main",
		nil,
		1000,
		nil,
		alSym("done"),
		"(values 42 nil nil)",
		acc_31,
	)
	m31b := "(air-module m31b\n                  (func thrower () -> (val)\n                    (block entry ()\n                      (= a (h.const 1)) (= b (h.const 2)) (= c (h.const 3))\n                      (h.catch-ret a b c)))\n                  (func xa_main () -> (val val)\n                    (block entry ()\n                      (= ex (h.const 99))\n                      (h.catch.enter (blk caught ex))\n                      (= _r (call thrower))\n                      (h.catch.exit)\n                      (ret ex ex))\n                    (block caught ((k val) (v0 val))\n                      (ret k v0))))"
	acc_33 := xaireStCheck(
		"31b.catch_ret_extra_trunc",
		m31b,
		"xa_main",
		nil,
		1000,
		nil,
		alSym("done"),
		"(values 99 1)",
		acc_32,
	)
	m32 := "(air-module m32\n                 (func xa_main () -> (i64 i64 i64 i64)\n                   (block entry ()\n                     (= (a f64) (l.fadd (f 1.25) (f 0.0)))\n                     (= (b f64) (l.fadd (f #x3ff0000000000002) (f 0.0)))\n                     (= (f_neg f64) (l.fma a b (f #xb370000000000000)))\n                     (= (b_neg i64) (l.bitcast i64 f_neg))\n                     (= (sub32 i32) (l.bitcast i32 (f #x3800000000000000)))\n                     (= (sub64 i64) (l.zext i64 sub32))\n                     (= (c32 f64) (l.fsub (f #x3e70000000000000) (f #x3ca0000000000000)))\n                     (= (r32 f32) (l.fma (f #x3ff0000020000000) (f 1.0) c32))\n                     (= (rb32 i32) (l.bitcast i32 r32))\n                     (= (rb64 i64) (l.zext i64 rb32))\n                     (= (vf (v f32 2)) (v.broadcast (type (v f32 2)) (f #x3ff0000020000000)))\n                     (= (vone (v f32 2)) (v.broadcast (type (v f32 2)) (f 1.0)))\n                     (= (vc32 (v f32 2)) (v.broadcast (type (v f32 2)) c32))\n                     (= (vsum_v (v f32 2)) (v.fma vf vone vc32))\n                     (= (vsum f32) (v.reduce add vsum_v))\n                     (= (vsb i32) (l.bitcast i32 vsum))\n                     (= (vs64 i64) (l.zext i64 vsb))\n                     (ret b_neg sub64 rb64 vs64))))"
	acc_34 := xaireStCheck(
		"32.fma_sticky_f32subnorm_directf32",
		m32,
		"xa_main",
		nil,
		1000,
		nil,
		alSym("done"),
		"(values 4608308318706860034 4194304 1065353217 1073741826)",
		acc_33,
	)
	m33 := "(air-module m33\n                 (func xa_main () -> (i64 i64 i64)\n                   (block entry ()\n                     (= (va (v f64 2)) (v.broadcast (type (v f64 2)) (f 2.5)))\n                     (= (vb (v f64 2)) (v.broadcast (type (v f64 2)) (f 2.5)))\n                     (= (vc (v f64 2)) (v.cmpeq va vb))\n                     (= (m64 i64) (v.movemask vc))\n                     (= (fa (v f32 4)) (v.broadcast (type (v f32 4)) (f 1.5)))\n                     (= (fb (v f32 4)) (v.broadcast (type (v f32 4)) (f 1.5)))\n                     (= (fc (v f32 4)) (v.cmpeq fa fb))\n                     (= (m32 i64) (v.movemask (type (v f32 4)) fc))\n                     (= (rmin f64) (v.reduce (sym min) (type (v f64 2)) va))\n                     (= (ri i64) (l.cvt.i64.f64 rmin))\n                     (ret m64 m32 ri))))"
	acc_35 := xaireStCheck(
		"33.simd_float_cmpeq_movemask",
		m33,
		"xa_main",
		nil,
		1000,
		nil,
		alSym("done"),
		"(values 3 15 2)",
		acc_34,
	)
	m33a := "(air-module m33a\n                  (func xa_main () -> (i64 i64 i64 i64)\n                    (block entry ()\n                      (= (p ptr) (l.alloc (i 24) (i 8)))\n                      (l.store i64 p (i 0) (i 34359738363))\n                      (l.store i64 p (i 8) (i 47244640265))\n                      (= (a (v i32 4)) (v.load (type (v i32 4)) p (i 0)))\n                      (= (b (v i32 4)) (v.broadcast (type (v i32 4)) (i 16)))\n                      (= (o (v i32 4)) (v.or a b))\n                      (= (o0 i32) (v.extract (type i32) o (i 0)))\n                      (= (o1 i32) (v.extract (type i32) o (i 1)))\n                      (= (w (v i64 2)) (v.widen (type (v i64 2)) o))\n                      (= (w0 i64) (v.extract (type i64) w (i 0)))\n                      (= (fv (v f32 4)) (v.broadcast (type (v f32 4)) (f 1.5)))\n                      (= (fw (v f64 2)) (v.widen (type (v f64 2)) fv))\n                      (= (fr f64) (v.reduce add fw))\n                      (= (fri i64) (l.cvt.i64.f64 fr))\n                      (v.zeroupper)\n                      (= (o0w i64) (l.sext i64 o0))\n                      (= (o1w i64) (l.sext i64 o1))\n                      (ret o0w o1w w0 fri))))"
	acc_36 := xaireStCheck(
		"33a.simd_or_widen_extract",
		m33a,
		"xa_main",
		nil,
		1000,
		nil,
		alSym("done"),
		"(values -5 23 -5 3)",
		acc_35,
	)
	m33b := "(air-module m33b\n                  (func xa_main () -> (i64)\n                    (block entry ()\n                      (= (p ptr) (l.alloc (i 24) (i 8)))\n                      (l.store i64 p (i 0) (i 10))\n                      (l.store i64 p (i 8) (i 3))\n                      (= (v (v i64 2)) (v.load (type (v i64 2)) p (i 0)))\n                      (= (r i64) (v.reduce \"MIN\" v))\n                      (ret r))))"
	acc_37 := xaireStCheck(
		"33b.vreduce_upper_min",
		m33b,
		"xa_main",
		nil,
		1000,
		nil,
		alSym("done"),
		"3",
		acc_36,
	)
	m33c := "(air-module m33c\n                  (func xa_main () -> (f64)\n                    (block entry ()\n                      (= (vf (v f64 2)) (v.broadcast (type (v f64 2)) (f 2.5)))\n                      (= (r f64) (v.reduce (sym and) vf))\n                      (ret r))))"
	acc_38 := xaireStCheck(
		"33c.vreduce_float_and_trap",
		m33c,
		"xa_main",
		nil,
		1000,
		nil,
		alSym("trap"),
		"type",
		acc_37,
	)
	m33d := "(air-module m33d\n                  (func xa_main () -> (i64)\n                    (block entry ()\n                      (= (v (v i64 2)) (v.broadcast (type (v i64 2)) (i 5)))\n                      (= (r i64) (v.reduce (sym bogus) v))\n                      (ret r))))"
	acc_39 := xaireStCheck(
		"33d.vreduce_bogus_op_trap",
		m33d,
		"xa_main",
		nil,
		1000,
		nil,
		alSym("trap"),
		"type",
		acc_38,
	)
	m33e := "(air-module m33e\n                  (func xa_main () -> (i64)\n                    (block entry ()\n                      (= (v (v i64 2)) (v.broadcast (type (v i64 2)) (i 5)))\n                      (= (m i64) (v.movemask v (i 999)))\n                      (ret m))))"
	acc_40 := xaireStCheck(
		"33e.vmovemask_extra_arg_trap",
		m33e,
		"xa_main",
		nil,
		1000,
		nil,
		alSym("trap"),
		"arity",
		acc_39,
	)
	m33f := "(air-module m33f\n                  (func xa_main () -> (i64)\n                    (block entry ()\n                      (= (v (v i64 2)) (v.broadcast (type (v i64 2)) (i 5)))\n                      (= (m i64) (v.movemask (type (v i32 4)) v))\n                      (ret m))))"
	acc_41 := xaireStCheck(
		"33f.vmovemask_bad_mty_trap",
		m33f,
		"xa_main",
		nil,
		1000,
		nil,
		alSym("trap"),
		"type",
		acc_40,
	)
	m33g := "(air-module m33g\n                  (func xa_main () -> (i64)\n                    (block entry ()\n                      (= (v (v i64 2)) (v.broadcast (type (v i64 2)) (i 5)))\n                      (= (r i64) (v.reduce (sym min) (type (v i32 4)) v))\n                      (ret r))))"
	acc_42 := xaireStCheck(
		"33g.vreduce_bad_mty_trap",
		m33g,
		"xa_main",
		nil,
		1000,
		nil,
		alSym("trap"),
		"type",
		acc_41,
	)
	m34a := "(air-module m34a (func xa_main () -> (val) (block entry () (h.fuel -1) (= r (h.const 0)) (ret r))))"
	acc_43 := xaireStCheck(
		"34a.hfuel_neg_bounds",
		m34a,
		"xa_main",
		nil,
		100,
		nil,
		alSym("trap"),
		"bounds",
		acc_42,
	)
	m34b := "(air-module m34b (func xa_main () -> (val) (block entry () (= (p ptr) (l.alloc.fill (i 8000) (i 8) (i 0))) (= r (h.const 1)) (ret r))))"
	acc_44 := xaireStCheck(
		"34b.alloc_fill_fuel",
		m34b,
		"xa_main",
		nil,
		50,
		nil,
		alSym("trap"),
		"fuel",
		acc_43,
	)
	m34c := "(air-module m34c (func xa_main () -> (val) (block entry () (= (p ptr) (l.alloc (i 16) (i 8))) (l.memset p (i 0) (i 1000)) (= r (h.const 1)) (ret r))))"
	acc_45 := xaireStCheck("34c.memset_fuel", m34c, "xa_main", nil, 50, nil, alSym("trap"), "fuel", acc_44)
	m34d := "(air-module m34d (func xa_main () -> (val) (block entry () (= (p ptr) (l.alloc (i 16) (i 8))) (l.memcpy p p (i 1000)) (= r (h.const 1)) (ret r))))"
	acc_46 := xaireStCheck("34d.memcpy_fuel", m34d, "xa_main", nil, 50, nil, alSym("trap"), "fuel", acc_45)
	m35a := "(air-module m35a\n                  (func xa_main () -> (val)\n                    (block entry ()\n                      (= c1 (h.const 1)) (= c2 (h.const 2)) (= cnil (h.const nil))\n                      (h.arena.enter)\n                      (= x (h.cons c1 cnil))\n                      (= c0 (h.const 0))\n                      (= _k (h.arena.exit c0))\n                      (= w1 (h.cons x c2))\n                      (= w2 (h.cons x c2))\n                      (= (eq? b1) (h.equal w1 w2))\n                      (ret eq?))))"
	acc_47 := xaireStCheck(
		"35a.nested_dead_hequal",
		m35a,
		"xa_main",
		nil,
		1000,
		nil,
		alSym("trap"),
		"arena-use-after-free",
		acc_46,
	)
	m35b := "(air-module m35b\n                  (func xa_main () -> (val)\n                    (block entry ()\n                      (= c1 (h.const 1)) (= c2 (h.const 2)) (= cnil (h.const nil))\n                      (h.arena.enter)\n                      (= tl (h.cons c2 cnil))\n                      (= c0 (h.const 0))\n                      (= _k (h.arena.exit c0))\n                      (= lst (h.cons c1 tl))\n                      (= r (h.rev.reuse lst))\n                      (ret r))))"
	acc_48 := xaireStCheck(
		"35b.nested_dead_rev_reuse",
		m35b,
		"xa_main",
		nil,
		1000,
		nil,
		alSym("trap"),
		"arena-use-after-free",
		acc_47,
	)
	m35c := "(air-module m35c\n                  (func f ((a val) (b val)) -> (val) (block entry ((a val) (b val)) (= s (h.add a b)) (ret s)))\n                  (func xa_main () -> (b1 b1)\n                    (block entry ()\n                      (= c1k (h.const 1))\n                      (= c1 (h.clo.new f c1k))\n                      (= c2 (h.clo.new f c1k))\n                      (= (same b1) (h.equal c1 c1))\n                      (= (diff b1) (h.equal c1 c2))\n                      (ret same diff))))"
	acc_49 := xaireStCheck(
		"35c.closure_hequal_eq",
		m35c,
		"xa_main",
		nil,
		1000,
		nil,
		alSym("done"),
		"(values t nil)",
		acc_48,
	)
	m36a := "(air-module m36a (func xa_main () -> (i64) (block entry () (= (x i64) (l.add (i 1) (i 2))) (= r (h.refine x (tag 1))) (ret r))))"
	acc_50 := xaireStCheck(
		"36a.facts_raw_not_tag1",
		m36a,
		"xa_main",
		nil,
		1000,
		true,
		alSym("fact-fail"),
		"",
		acc_49,
	)
	m36b := "(air-module m36b (func xa_main () -> (val) (block entry () (= s (h.struct.new raw-i64-struct (i 1))) (= r (h.refine s (kind raw-f64-struct))) (ret r))))"
	acc_51 := xaireStCheck(
		"36b.facts_struct_kind",
		m36b,
		"xa_main",
		nil,
		1000,
		true,
		alSym("fact-fail"),
		"",
		acc_50,
	)
	m36c := "(air-module m36c (func xa_main () -> (val) (block entry () (= (p ptr) (l.alloc (i 24) (i 0))) (= (v val) (l.tag p (i 1))) (= r (h.refine v (kind pair))) (ret r))))"
	acc_52 := xaireStCheck(
		"36c.facts_uninit_href",
		m36c,
		"xa_main",
		nil,
		1000,
		true,
		alSym("fact-fail"),
		"",
		acc_51,
	)
	m36d := "(air-module m36d\n                  (func xa_main () -> (val)\n                    (block entry ()\n                      (= c1 (h.const 1)) (= c2 (h.const 2))\n                      (= v0 (h.vec.new c1 c2))\n                      (= n0 (h.const 2))\n                      (jump lp n0 v0))\n                    (block lp ((n val (len-of v)) (v val))\n                      (= k2 (h.const 2))\n                      (= (c b1) (h.fx.eq n k2))\n                      (br c step done))\n                    (block step ()\n                      (= c9 (h.const 9))\n                      (= v1 (h.vec.new c9))\n                      (= n1 (h.const 1))\n                      (jump lp n1 v1))\n                    (block done () (ret n))))"
	acc_53 := xaireStCheck(
		"36d.facts_backedge_len_of",
		m36d,
		"xa_main",
		nil,
		1000,
		true,
		alSym("done"),
		"1",
		acc_52,
	)
	m36e := "(air-module m36e (func xa_main () -> (val) (block entry () (= c1 (h.const 1)) (= (b b1) (h.eq c1 c1)) (= r (h.refine b (range 0 10))) (ret r))))"
	acc_54 := xaireStCheck(
		"36e.facts_reject_b1_range",
		m36e,
		"xa_main",
		nil,
		1000,
		true,
		alSym("fact-fail"),
		"",
		acc_53,
	)
	m36f := "(air-module m36f\n                  (func xa_main () -> (i64 b1)\n                    (block entry ()\n                      (= ((s i64) (ov b1)) (l.add.ovf (i 5) (i 6)) (facts (range 0 100)))\n                      (ret s ov))))"
	acc_55 := xaireStCheck(
		"36f.facts_dst0_only_ovf",
		m36f,
		"xa_main",
		nil,
		1000,
		true,
		alSym("done"),
		"(values 11 nil)",
		acc_54,
	)
	acc_56 := xaireStCheck(
		"37a.parse_dangling_quote",
		"(air-module m '",
		"xa_main",
		nil,
		100,
		nil,
		alSym("trap"),
		"parse",
		acc_55,
	)
	acc_57 := xaireStCheck(
		"37b.parse_bad_float",
		"(air-module m (func xa_main () -> (f64) (block entry () (ret (f \"not_a_float\")))))",
		"xa_main",
		nil,
		100,
		nil,
		alSym("trap"),
		"parse",
		acc_56,
	)
	m37c := "(air-module m37c (func xa_main () -> (i32) (block entry () (= (r i32) (l.sdiv (i 7) (i 4294967296))) (ret r))))"
	acc_58 := xaireStCheck(
		"37c.sdiv_i32_wrap_div0",
		m37c,
		"xa_main",
		nil,
		1000,
		nil,
		alSym("trap"),
		"div0",
		acc_57,
	)
	m38 := "(air-module m38\n                 (func xa_main () -> (i32 b1 val i64 val)\n                   (block entry ()\n                     (= (p ptr) (l.alloc (i 16) (i 8)))\n                     (l.store i32 p (i 8) (i 5))\n                     (= ((old i32) (ok b1)) (l.cas i32 p (i 8) (i 4294967301) (i 99)))\n                     (= (p1 ptr) (l.alloc (i 16) (i 8)))\n                     (= s_ok (h.const (str \"ok\")))\n                     (l.store val p1 (i 8) s_ok)\n                     (= (p2 ptr) (l.alloc (i 16) (i 8)))\n                     (l.memcpy p2 p1 (i 16))\n                     (= copied (l.load val p2 (i 8)))\n                     (= ct (h.const t))\n                     (= (tw i64) (l.bitcast i64 ct))\n                     (= tv (l.bitcast val (i 19)))\n                     (ret old ok copied tw tv))))"
	acc_59 := xaireStCheck(
		"38.cas_memcpy_wval_t_tag3",
		m38,
		"xa_main",
		nil,
		1000,
		nil,
		alSym("done"),
		"(values 5 t \"ok\" 19 t)",
		acc_58,
	)
	m39a := "(air-module m39a\n                  (func xa_main () -> (val)\n                    (block entry ()\n                      (h.arena.enter)\n                      (= (p ptr) (l.alloc (i 24) (i 8)))\n                      (= c123 (h.const 123))\n                      (l.store val p (i 8) c123)\n                      (= (v val) (l.tag p (i 1)))\n                      (= v2 (h.arena.exit v))\n                      (= out (l.load val v2 (i 7)))\n                      (ret out))))"
	acc_60 := xaireStCheck(
		"39a.arena_evac_href",
		m39a,
		"xa_main",
		nil,
		1000,
		nil,
		alSym("done"),
		"123",
		acc_59,
	)
	m39b := "(air-module m39b\n                  (func xa_main () -> (i64)\n                    (block entry ()\n                      (h.arena.enter)\n                      (= (p ptr) (l.alloc (i 24) (i 8)))\n                      (l.store i64 p (i 8) (i 123))\n                      (= c0 (h.const 0))\n                      (= _k (h.arena.exit c0))\n                      (= (boom i64) (l.load i64 p (i 8)))\n                      (ret boom))))"
	acc_61 := xaireStCheck(
		"39b.arena_interior_uaf",
		m39b,
		"xa_main",
		nil,
		1000,
		nil,
		alSym("trap"),
		"arena-use-after-free",
		acc_60,
	)
	m39c := "(air-module m39c\n                  (func xa_main () -> (val)\n                    (block entry ()\n                      (h.arena.enter)\n                      (= a (h.const 1152921504606846976))\n                      (= big (h.mul a a))\n                      (= c0 (h.const 0))\n                      (= _k (h.arena.exit c0))\n                      (= c1 (h.const 1))\n                      (= boom (h.add big c1))\n                      (ret boom))))"
	acc_62 := xaireStCheck(
		"39c.arena_bigint_uaf",
		m39c,
		"xa_main",
		nil,
		1000,
		nil,
		alSym("trap"),
		"arena-use-after-free",
		acc_61,
	)
	m40 := "(air-module m40\n                 (data dstr string \"frozen\")\n                 (func xa_main ((m val)) -> (val b1 b1 b1 val b1 b1 val)\n                   (block entry ((m val))\n                     (= knil (h.const nil))\n                     (h.case knil ((nil bnil)) (default bdef)))\n                   (block bdef ()\n                     (= z0 (h.const 0))\n                     (= b0 (l.eq (i 0) (i 1)))\n                     (ret z0 b0 b0 b0 z0 b0 b0 z0))\n                   (block bnil ()\n                     (= big1 (h.const 1152921504606846976))\n                     (= big2 (h.const 1152921504606846976))\n                     (= (neq b1) (h.num.eq big1 big2))\n                     (= c3 (h.const 3)) (= c5 (h.const 5))\n                     (= (flt b1) (h.fx.lt c3 c5))\n                     (= c7 (h.const 7))\n                     (= (isf b1) (h.is fix c7))\n                     (= c55 (h.const 55))\n                     (= m1 (call.rt rt_b_put m (sym k) c55))\n                     (= mv (h.map.get m1 (sym k)))\n                     (= (p ptr) (l.alloc (i 16) (i 8)))\n                     (= (pi i64) (l.bitcast i64 p))\n                     (= (p_ok b1) (l.gt pi (i 0)))\n                     (= s1 (h.const (data dstr)))\n                     (= s2 (h.const (data dstr)))\n                     (= (deq b1) (h.eq s1 s2))\n                     (= stv (h.struct.new raw-i64-struct (i 7)))\n                     (ret mv neq flt isf m1 p_ok deq stv))))"
	acc_63 := xaireStCheck(
		"40.hcase_nil_newops_rtbput_fmt",
		m40,
		"xa_main",
		[]any{map[any]any{}},
		1000,
		nil,
		alSym("done"),
		"(values 55 t t t #{k:55} t t #<struct raw-i64-struct 7>)",
		acc_62,
	)
	m40b := "(air-module m40b\n                  (func helper () -> (val) (block entry () (= r1 (h.const 1)) (ret r1)))\n                  (func xa_main () -> (val)\n                    (block entry ()\n                      (h.catch.enter (blk h))\n                      (tailcall helper))\n                    (block h () (= r2 (h.const 2)) (ret r2))))"
	acc_64 := xaireStCheck(
		"40b.tailcall_inside_catch_trap",
		m40b,
		"xa_main",
		nil,
		1000,
		nil,
		alSym("trap"),
		"user",
		acc_63,
	)
	m41 := "(air-module m41\n                 (func vec ((x val)) -> (val) (block entry ((x val)) (= r (h.add x x)) (ret r)))\n                 (func xa_main () -> (val val b1 b1 b1 b1 val val i64 i64 val val b1 val)\n                   (block entry ()\n                     (= cnil (h.const nil))\n                     (= nc (h.car cnil))\n                     (= nd (h.cdr cnil))\n                     (= sa (h.const (sym a)))\n                     (= sb (h.const (sym b)))\n                     (= (wa i64) (l.val.bits sa))\n                     (= (wb i64) (l.val.bits sb))\n                     (= (sym-diff b1) (l.ne wa wb))\n                     (= (sym-same b1) (l.eq wa wa))\n                     (= (lnil b1) (h.is list cnil))\n                     (= c1 (h.const 1))\n                     (= p (h.cons c1 cnil))\n                     (= (lpair b1) (h.is list p))\n                     (= hd (l.load val p (i 7)))\n                     (= tl (l.load val p (i 15)))\n                     (= v (call.rt rt_b_vec c1 c1))\n                     (= (vh i64) (l.load i64 v (i -5)))\n                     (= (vh_k i64) (l.and vh (i 248)))\n                     (= fv (h.f64.box (f 1.5)))\n                     (= (fh i64) (l.load i64 fv (i -5)))\n                     (= (fh_k i64) (l.and fh (i 248)))\n                     (= fnp (call.rt rt_b_numberp fv))\n                     (= inp (call.rt rt_b_numberp c1))\n                     (= (fnum b1) (h.is number fv))\n                     (= bclo (h.clo.new __xa_b_vec))\n                     (= bv (call.clo bclo c1 c1))\n                     (ret nc nd sym-diff sym-same lnil lpair hd tl vh_k fh_k fnp inp fnum bv))))"
	acc_65 := xaireStCheck(
		"41.m2_neon_eval_fixes",
		m41,
		"xa_main",
		nil,
		1000,
		nil,
		alSym("done"),
		"(values nil nil t t t t 1 nil 104 216 nil t t #(1 1))",
		acc_64,
	)
	m41b := "(air-module m41b\n                  (func xa_main () -> (val)\n                    (block entry ()\n                      (= c42 (h.const 42))\n                      (= r (h.car c42))\n                      (ret r))))"
	acc_66 := xaireStCheck(
		"41b.hcar_int_trap",
		m41b,
		"xa_main",
		nil,
		1000,
		nil,
		alSym("trap"),
		"type",
		acc_65,
	)
	m42 := "(air-module m42\n                 (func add_caps ((x val)) -> (val)\n                   (block entry ((x val))\n                     (= sc (l.clo.self))\n                     (= c0 (l.load val sc (i 36)))\n                     (= c1 (l.load val sc (i 44)))\n                     (= s0 (h.add c0 c1))\n                     (= s1 (h.add s0 x))\n                     (ret s1)))\n                 (func xa_main () -> (val)\n                   (block entry ()\n                     (= a (h.const 10))\n                     (= b (h.const 20))\n                     (= x (h.const 12))\n                     (= clo (h.clo.new add_caps a b))\n                     (= r (call.clo clo x))\n                     (ret r))))"
	acc_67 := xaireStCheck("42.l_clo_self", m42, "xa_main", nil, 1000, nil, alSym("done"), "42", acc_66)
	m43 := "(air-module m43\n                 (attrs privileged)\n                 (data d_bytes bytes \"abc\")\n                 (data d_raw raw (1 2 3))\n                 (func xa_main () -> (val val val i64 b1 b1 b1 b1 b1 i64)\n                   (block entry ()\n                     (= (hp0 i64) (l.hp.get))\n                     (= (hl0 i64) (l.hl.get))\n                     (= (fp0 i64) (l.fp.get))\n                     (= (fp_ok b1) (l.ne fp0 (i 0)))\n                     (= (sa1 i64) (l.sym.addr (sym rt_symtab)))\n                     (= (sa2 i64) (l.sym.addr (sym rt_symtab)))\n                     (= (sa3 i64) (l.sym.addr (sym rt_other)))\n                     (= (sa_eq b1) (l.eq sa1 sa2))\n                     (= (sa_ne b1) (l.ne sa1 sa3))\n                     (= (p0 ptr) (l.i64.to.ptr hp0))\n                     (= (p1 ptr) (l.ptr.add p0 (i 8)))\n                     (= (p2 ptr) (l.ptr.add p0 (i 16)))\n                     (= (i1 i64) (l.ptr.to.i64 p1))\n                     (= (delta i64) (l.sub i1 hp0))\n                     (l.store i64 p0 (i 0) (i 6152))\n                     (= c10 (h.const 10))\n                     (= c20 (h.const 20))\n                     (l.store val p1 (i 0) c10)\n                     (l.store val p2 (i 0) c20)\n                     (= (nhp i64) (l.add hp0 (i 24)))\n                     (l.hp.set nhp)\n                     (= (hp1 i64) (l.hp.get))\n                     (= (hp_ok b1) (l.eq hp1 nhp))\n                     (= (nhl i64) (l.add hl0 (i 4096)))\n                     (l.hl.set nhl)\n                     (= (hl1 i64) (l.hl.get))\n                     (= (hl_ok b1) (l.eq hl1 nhl))\n                     (= (tagw i64) (l.add hp0 (i 1)))\n                     (= (pv val) (l.val.from.i64 tagw))\n                     (= (v7 val) (l.val.from.i64 (i 56)))\n                     (= (vnil val) (l.val.from.i64 (i 7)))\n                     (l.tc.store i64 (sym gc-minor-cnt) (i 42))\n                     (= (mc i64) (l.tc.load i64 (sym gc-minor-cnt)))\n                     (ret pv v7 vnil delta fp_ok hp_ok sa_eq sa_ne hl_ok mc))))"
	acc_68 := xaireStCheck(
		"43.m4a_priv_ops_and_tc",
		m43,
		"xa_main",
		nil,
		1000,
		nil,
		alSym("done"),
		"(values (10 . 20) 7 nil 8 t t t t t 42)",
		acc_67,
	)
	m44 := "(air-module m44\n                 (func xa_main () -> (val)\n                   (block entry ()\n                     (= (v val) (l.tc.load extra-args (i -1)))\n                     (ret v))))"
	acc_69 := xaireStCheck("44.tc_oob_trap", m44, "xa_main", nil, 1000, nil, alSym("trap"), "bounds", acc_68)
	m45 := "(air-module m45\n                 (data db bytes (65 66 67))\n                 (func xa_main () -> (val)\n                   (block entry ()\n                     (= b (h.const (data db)))\n                     (ret b))))"
	acc_70 := xaireStCheck(
		"45.data_bytes_list",
		m45,
		"xa_main",
		nil,
		1000,
		nil,
		alSym("done"),
		"\"ABC\"",
		acc_69,
	)
	m46 := "(air-module m46\n                 (data dr raw (10 20 30 40))\n                 (func xa_main () -> (i64)\n                   (block entry ()\n                     (= (b0 i8) (l.load i8 (data dr) (i 0)))\n                     (= (b2 i8) (l.load i8 (data dr) (i 2)))\n                     (= (w0 i64) (l.zext i64 b0))\n                     (= (w2 i64) (l.zext i64 b2))\n                     (= (s i64) (l.add w0 w2))\n                     (ret s))))"
	acc_71 := xaireStCheck("46.data_raw_bytes", m46, "xa_main", nil, 1000, nil, alSym("done"), "40", acc_70)
	m47 := "(air-module m47\n                 (attrs privileged)\n                 (func xa_main () -> (i64 i64 i64 i64 b1)\n                   (attrs (effects read write sync) (caps))\n                   (block entry ()\n                     (= (buf ptr) (l.alloca (i 24)))\n                     (= (z0 i64) (l.load i64 buf (i 0)))\n                     (= (z1 i64) (l.load i64 buf (i 16)))\n                     (l.store i64 buf (i 0) (i 12345))\n                     (l.store i64 buf (i 8) (i 67890))\n                     (= (v0 i64) (l.load i64 buf (i 0)))\n                     (= (v1 i64) (l.load i64 buf (i 8)))\n                     (= (addr i64) (l.ptr.to.i64 buf))\n                     (= (rem i64) (l.urem addr (i 16)))\n                     (= (aligned b1) (l.eq rem (i 0)))\n                     (l.icache.flush addr (i 32))\n                     (ret z0 z1 v0 v1 aligned))))"
	acc_72 := xaireStCheck(
		"47.m4b_alloca_icache",
		m47,
		"xa_main",
		nil,
		1000,
		nil,
		alSym("done"),
		"(values 0 0 12345 67890 t)",
		acc_71,
	)
	m48 := "(air-module m48\n                 (data s1 string \"abcdefghij\")\n                 (func xa_main () -> (i64 i64 b1)\n                   (block entry ()\n                     (= x (h.const (data s1)))\n                     (= (w0 i64) (l.load i64 x (i 14)))\n                     (= (w1 i64) (l.load i64 x (i 22)))\n                     (= (m1 i64) (l.and w1 (i 65535)))\n                     (= (e b1) (l.eq m1 (i 27241)))\n                     (ret w0 w1 e))))"
	acc_73 := xaireStCheck(
		"48.str_word_load",
		m48,
		"xa_main",
		nil,
		1000,
		nil,
		alSym("done"),
		"(values 7523094288207667809 27241 t)",
		acc_72,
	)
	m48a := "(air-module m48a\n                  (func xa_main () -> (val val val)\n                    (block entry ()\n                      (= s1 (h.const (str \"hi\\n\")))\n                      (= s2 (h.const (str \"\")))\n                      (= s3 (h.const (str \"!\")))\n                      (= r1 (call.rt (sym rt_b_write_stdout) s1))\n                      (= r2 (call.rt (sym rt_b_write_stdout) s2))\n                      (= wclo (h.clo.new __xa_b_write-stdout))\n                      (= r3 (call.clo wclo s3))\n                      (ret r1 r2 r3))))"
	acc_74 := xaireStCheckIo(
		"48a.rt_write_stdout_ok",
		m48a,
		"xa_main",
		nil,
		1000,
		nil,
		alSym("done"),
		"(values t t t)",
		"hi\n!",
		acc_73,
	)
	m48b := "(air-module m48b\n                  (func xa_main () -> (val)\n                    (block entry ()\n                      (= s (h.const (str \"tail\")))\n                      (tailcall.rt (sym rt_b_write_stdout) s))))"
	acc_75 := xaireStCheckIo(
		"48b.rt_write_stdout_tail",
		m48b,
		"xa_main",
		nil,
		1000,
		nil,
		alSym("done"),
		"t",
		"tail",
		acc_74,
	)
	m48c := "(air-module m48c\n                  (func xa_main () -> (val)\n                    (block entry ()\n                      (= x (h.const 123))\n                      (= r (call.rt (sym rt_b_write_stdout) x))\n                      (ret r))))"
	acc_76 := xaireStCheck(
		"48c.rt_write_stdout_type_trap",
		m48c,
		"xa_main",
		nil,
		1000,
		nil,
		alSym("trap"),
		"type",
		acc_75,
	)
	m49a := "(air-module m49a\n                  (func xa_main () -> (val val val val val val val val val val val)\n                    (block entry ()\n                      (= s (h.const (str \"AbC\")))\n                      (= i0 (h.const 0)) (= ineg1 (h.const -1)) (= i1 (h.const 1)) (= i2 (h.const 2))\n                      (= c0 (call.rt (sym rt_b_string_ref) s i0))\n                      (= cm1 (call.rt (sym rt_b_string_ref) s ineg1))\n                      (= cc (call.rt (sym rt_b_char_code) c0))\n                      (= sub1 (call.rt (sym rt_b_substring) s i1 ineg1))\n                      (= low (call.rt (sym rt_b_string_downcase) s))\n                      (= numstr (h.const (str \"-42\")))\n                      (= nval (call.rt (sym rt_b_string_to_number) numstr))\n                      (= sym1 (call.rt (sym rt_b_string_to_symbol) low))\n                      (= sym2 (call.rt (sym rt_b_sym) (str \"Hi\")))\n                      (= iv (call.rt (sym rt_b_int) numstr))\n                      (= fv (call.rt (sym rt_b_f64) (str \"1.5\")))\n                      (= cn (h.const nil)) (= p2 (h.cons i2 cn)) (= p1 (h.cons i1 p2))\n                      (= rev (call.rt (sym rt_b_reverse) p1))\n                      (= nth0 (call.rt (sym rt_b_nth) i0 rev))\n                      (ret c0 cm1 cc sub1 low nval sym1 sym2 iv fv nth0))))"
	acc_77 := xaireStCheck(
		"49a.rt_string_ref_and_helpers",
		m49a,
		"xa_main",
		nil,
		1000,
		nil,
		alSym("done"),
		"(values \"A\" \"C\" 65 \"b\" \"abc\" -42 abc hi -42 1.5 2)",
		acc_76,
	)
	m49b := "(air-module m49b\n                  (func xa_main () -> (val)\n                    (block entry ()\n                      (= s (h.const (str \"abc\")))\n                      (= i3 (h.const 3))\n                      (= r (call.rt (sym rt_b_string_ref) s i3))\n                      (ret r))))"
	acc_78 := xaireStCheck(
		"49b.rt_string_ref_oob_hi",
		m49b,
		"xa_main",
		nil,
		1000,
		nil,
		alSym("trap"),
		"bounds",
		acc_77,
	)
	m49c := "(air-module m49c\n                  (func xa_main () -> (val)\n                    (block entry ()\n                      (= s (h.const (str \"abc\")))\n                      (= im4 (h.const -4))\n                      (= r (call.rt (sym rt_b_string_ref) s im4))\n                      (ret r))))"
	acc_79 := xaireStCheck(
		"49c.rt_string_ref_oob_lo",
		m49c,
		"xa_main",
		nil,
		1000,
		nil,
		alSym("trap"),
		"bounds",
		acc_78,
	)
	m49d := "(air-module m49d\n                  (func xa_main () -> (val)\n                    (block entry ()\n                      (= x (h.const 99))\n                      (= i0 (h.const 0))\n                      (= r (call.rt (sym rt_b_string_ref) x i0))\n                      (ret r))))"
	acc_80 := xaireStCheck(
		"49d.rt_string_ref_non_str",
		m49d,
		"xa_main",
		nil,
		1000,
		nil,
		alSym("trap"),
		"type",
		acc_79,
	)
	m49e := "(air-module m49e\n                  (func xa_main () -> (val)\n                    (block entry ()\n                      (= s (h.const (str \"abc\")))\n                      (= big (h.const 18446744073709551616))\n                      (= r (call.rt (sym rt_b_string_ref) s big))\n                      (ret r))))"
	acc_81 := xaireStCheck(
		"49e.rt_string_ref_bigint_idx",
		m49e,
		"xa_main",
		nil,
		1000,
		nil,
		alSym("trap"),
		"type",
		acc_80,
	)
	m50a := "(air-module m50a\n                  (func xa_main () -> (val val val val val val val)\n                    (block entry ()\n                      (= m0 (call.rt (sym rt_b_make_map)))\n                      (= ka (h.const (str \"a\"))) (= v1 (h.const 1))\n                      (= kb (h.const (str \"b\"))) (= vnil (h.const nil))\n                      (= kc (h.const (sym c))) (= v0 (h.const 0))\n                      (= kz (h.const (str \"z\")))\n                      (= m1 (h.map.put m0 ka v1))\n                      (= m2 (h.map.put m1 kb vnil))\n                      (= m3 (h.map.put m2 kc v0))\n                      (= h1 (call.rt (sym rt_b_map_has) m3 ka))\n                      (= h2 (call.rt (sym rt_b_map_has) m3 kb))\n                      (= h3 (call.rt (sym rt_b_map_has) m3 kz))\n                      (= h4 (call.rt (sym rt_b_map_has_raw) m3 kb))\n                      (= h5 (call.rt (sym rt_b_map_has_sym_raw) m3 kc))\n                      (= hclo (h.clo.new __xa_b_map-has))\n                      (= h6 (call.clo hclo m3 kb))\n                      (= h7 (call.clo hclo m3 kz))\n                      (ret h1 h2 h3 h4 h5 h6 h7))))"
	acc_82 := xaireStCheck(
		"50a.rt_map_has_present_nil_absent",
		m50a,
		"xa_main",
		nil,
		1000,
		nil,
		alSym("done"),
		"(values t t nil t t t nil)",
		acc_81,
	)
	m50b := "(air-module m50b\n                  (func xa_main () -> (val)\n                    (block entry ()\n                      (= x (h.const 42))\n                      (= k (h.const (str \"a\")))\n                      (= r (call.rt (sym rt_b_map_has) x k))\n                      (ret r))))"
	acc_83 := xaireStCheck(
		"50b.rt_map_has_type_trap",
		m50b,
		"xa_main",
		nil,
		1000,
		nil,
		alSym("trap"),
		"type",
		acc_82,
	)
	m51a := "(air-module m51a\n                  (func th_ok () -> (val) (block entry () (= a (h.const 1)) (= b (h.const 2)) (= s (h.add a b)) (ret s)))\n                  (func th_div0 () -> (val) (block entry () (= a (h.const 1)) (= z (h.const 0)) (= q (h.div a z)) (ret q)))\n                  (func th_err () -> (val) (block entry () (= m (h.const (str \"boom\"))) (trap (sym user) m)))\n                  (func th_oob () -> (val) (block entry () (= s (h.const (str \"a\"))) (= i5 (h.const 5)) (= r (call.rt (sym rt_b_string_ref) s i5)) (ret r)))\n                  (func th_arity ((x val)) -> (val) (block entry ((x val)) (ret x)))\n                  (func th_tail () -> (val) (block entry () (= c77 (h.const 77)) (ret c77)))\n                  (func xa_main () -> (val val val val val val)\n                    (block entry ()\n                      (= c1 (h.clo.new th_ok))\n                      (= r1 (call.rt (sym rt_b_xa_try) c1))\n                      (= c2 (h.clo.new th_div0))\n                      (= r2 (call.rt (sym rt_b_xa_try) c2))\n                      (= i0 (h.const 0)) (= t2 (h.vec.ref r2 i0))\n                      (= c3 (h.clo.new th_err))\n                      (= r3 (call.rt (sym rt_b_xa_try) c3))\n                      (= c4 (h.clo.new th_oob))\n                      (= r4 (call.rt (sym rt_b_xa_try) c4))\n                      (= t4 (h.vec.ref r4 i0))\n                      (= c5 (h.clo.new th_arity))\n                      (= r5 (call.rt (sym rt_b_xa_try) c5))\n                      (= t5 (h.vec.ref r5 i0))\n                      (= c6 (h.clo.new th_tail))\n                      (= tclo (h.clo.new __xa_b_xa-try))\n                      (= r6 (call.clo tclo c6))\n                      (ret r1 t2 r3 t4 t5 r6))))"
	acc_84 := xaireStCheck(
		"51a.rt_xa_try_ok_and_traps",
		m51a,
		"xa_main",
		nil,
		2000,
		nil,
		alSym("done"),
		"(values #(ok 3) err #(err \"boom\") err err #(ok 77))",
		acc_83,
	)
	m51b := "(air-module m51b\n                  (func xa_main () -> (val)\n                    (block entry ()\n                      (= x (h.const 42))\n                      (= r (call.rt (sym rt_b_xa_try) x))\n                      (ret r))))"
	acc_85 := xaireStCheck(
		"51b.rt_xa_try_nonfn_trap",
		m51b,
		"xa_main",
		nil,
		1000,
		nil,
		alSym("trap"),
		"type",
		acc_84,
	)
	m51c := "(air-module m51c\n                  (func th_inner_err () -> (val) (block entry () (= m (h.const (str \"inner\"))) (trap (sym user) m)))\n                  (func th_nested1 () -> (val) (block entry () (= ci (h.clo.new th_inner_err)) (tailcall.rt (sym rt_b_xa_try) ci)))\n                  (func th_ok1 () -> (val) (block entry () (= c1 (h.const 1)) (ret c1)))\n                  (func th_after () -> (val)\n                    (block entry ()\n                      (= c1 (h.clo.new th_ok1))\n                      (= _r (call.rt (sym rt_b_xa_try) c1))\n                      (= m (h.const (str \"after-inner\")))\n                      (trap (sym user) m)))\n                  (func th_nonfn () -> (val) (block entry () (= x (h.const 42)) (= r (call.rt (sym rt_b_xa_try) x)) (ret r)))\n                  (func th_ret_escape () -> (val) (block entry () (= c99 (h.const 99)) (h.catch-ret c99)))\n                  (func th_inner_catch () -> (val)\n                    (block entry ()\n                      (h.catch.enter (blk h))\n                      (= c99 (h.const 99))\n                      (h.catch-ret c99))\n                    (block h ((v val)) (ret v)))\n                  (func th_arena_err () -> (val)\n                    (block entry ()\n                      (h.arena.enter)\n                      (= s (h.const (str \"side\")))\n                      (= _w (call.rt (sym rt_b_write_stdout) s))\n                      (= m (h.const (str \"arena-boom\")))\n                      (trap (sym user) m)))\n                  (func th_bad_rg_helper () -> (val) (block entry () (= s (h.const (str \"not-fix\"))) (ret s)))\n                  (func th_bad_rg () -> (val) (block entry () (tailcall th_bad_rg_helper (attr ret-guard fix))))\n                  (func xa_main () -> (val val val val val val val)\n                    (block entry ()\n                      (= i0 (h.const 0))\n                      (= cn1 (h.clo.new th_nested1))\n                      (= r1 (call.rt (sym rt_b_xa_try) cn1))\n                      (= ca (h.clo.new th_after))\n                      (= r2 (call.rt (sym rt_b_xa_try) ca))\n                      (= cnf (h.clo.new th_nonfn))\n                      (= r3 (call.rt (sym rt_b_xa_try) cnf))\n                      (= t3 (h.vec.ref r3 i0))\n                      (h.catch.enter (blk ch))\n                      (= cre (h.clo.new th_ret_escape))\n                      (= r4 (call.rt (sym rt_b_xa_try) cre))\n                      (h.catch.exit)\n                      (jump cj r4))\n                    (block ch ((cv val)) (jump cj cv))\n                    (block cj ((cr val))\n                      (= i0b (h.const 0))\n                      (= t4 (h.vec.ref cr i0b))\n                      (= cic (h.clo.new th_inner_catch))\n                      (= r5 (call.rt (sym rt_b_xa_try) cic))\n                      (h.arena.enter)\n                      (= c10 (h.const 10)) (= c20 (h.const 20))\n                      (= outer_p (h.cons c10 c20))\n                      (= cae (h.clo.new th_arena_err))\n                      (= r6 (call.rt (sym rt_b_xa_try) cae))\n                      (= oh (h.car outer_p))\n                      (= _ev (h.arena.exit oh))\n                      (= crg (h.clo.new th_bad_rg))\n                      (= r7 (call.rt (sym rt_b_xa_try) crg))\n                      (= t7 (h.vec.ref r7 i0b))\n                      (ret r1 r2 t3 t4 r5 r6 t7))))"
	acc_86 := xaireStCheckIo(
		"51c.rt_xa_try_nested_barrier_arena_rg",
		m51c,
		"xa_main",
		nil,
		5000,
		nil,
		alSym("done"),
		"(values #(ok #(err \"inner\")) #(err \"after-inner\") err err #(ok 99) #(err \"arena-boom\") err)",
		"side",
		acc_85,
	)
	m51d := "(air-module m51d\n                  (func spin () -> (val) (block entry () (jump lp)) (block lp () (h.fuel) (jump lp)))\n                  (func xa_main () -> (val)\n                    (block entry ()\n                      (= cs (h.clo.new spin))\n                      (= r (call.rt (sym rt_b_xa_try) cs))\n                      (ret r))))"
	acc_87 := xaireStCheck(
		"51d.rt_xa_try_fuel_propagates",
		m51d,
		"xa_main",
		nil,
		200,
		nil,
		alSym("trap"),
		"fuel",
		acc_86,
	)
	m52 := "(air-module m52\n                 (func xa_main () -> (i64 i64 i64 i64 i64)\n                   (block entry ()\n                     (= s (h.const (sym FooBar)))\n                     (= nm (l.load val s (i 5)))\n                     (= (ln i64) (l.load i64 nm (i 6)))\n                     (= (b0 i8) (l.load i8 nm (i 14)))\n                     (= (b0z i64) (l.zext i64 b0))\n                     (= (i5 i64) (l.sub ln (i 1)))\n                     (= (bl i8) (l.loadx i8 nm i5 (i 1) (i 14)))\n                     (= (blz i64) (l.zext i64 bl))\n                     (= tv (h.const t))\n                     (= tnm (l.load val tv (i 5)))\n                     (= (tln i64) (l.load i64 tnm (i 6)))\n                     (= (tb i8) (l.load i8 tnm (i 14)))\n                     (= (tbz i64) (l.zext i64 tb))\n                     (ret ln b0z blz tln tbz))))"
	acc_88 := xaireStCheck(
		"52.sym_name_load",
		m52,
		"xa_main",
		nil,
		1000,
		nil,
		alSym("done"),
		"(values 6 102 114 1 116)",
		acc_87,
	)
	m52b := "(air-module m52b\n                  (func xa_main () -> (i64 i64 i64 i64)\n                    (block entry ()\n                      (= e (h.const (sym ||)))\n                      (= enm (l.load val e (i 5)))\n                      (= (eln i64) (l.load i64 enm (i 6)))\n                      (= (eb0 i8) (l.load i8 enm (i 14)))\n                      (= (eb0z i64) (l.zext i64 eb0))\n                      (= s (h.const (sym ab)))\n                      (= snm (l.load val s (i 5)))\n                      (= (snul i8) (l.load i8 snm (i 16)))\n                      (= (snulz i64) (l.zext i64 snul))\n                      (= (i2 i64) (l.add eln (i 2)))\n                      (= (sxnul i8) (l.loadx i8 snm i2 (i 1) (i 14)))\n                      (= (sxnulz i64) (l.zext i64 sxnul))\n                      (ret eln eb0z snulz sxnulz))))"
	acc_89 := xaireStCheck(
		"52b.empty_sym_name_nul",
		m52b,
		"xa_main",
		nil,
		1000,
		nil,
		alSym("done"),
		"(values 0 0 0 0)",
		acc_88,
	)
	m52c := "(air-module m52c\n                  (func xa_main () -> (i64)\n                    (block entry ()\n                      (= e (h.const (sym ||)))\n                      (= enm (l.load val e (i 5)))\n                      (= (oob i8) (l.load i8 enm (i 15)))\n                      (= (oobz i64) (l.zext i64 oob))\n                      (ret oobz))))"
	acc_90 := xaireStCheck(
		"52c.str_load_past_nul_traps",
		m52c,
		"xa_main",
		nil,
		1000,
		nil,
		alSym("trap"),
		"type",
		acc_89,
	)
	m52d := "(air-module m52d\n                  (func xa_main () -> (val)\n                    (block entry ()\n                      (= (v1 val) (h.const (i 1)))\n                      (= (v2 val) (h.const (i 2)))\n                      (= (vn val) (h.const nil))\n                      (= (p1 ptr) (l.alloc (i 24) (i 6152)))\n                      (l.store val p1 (i 8) v2)\n                      (l.store val p1 (i 16) vn)\n                      (= (c1 val) (l.tag p1 (i 1)))\n                      (= (p2 ptr) (l.alloc (i 24) (i 6152)))\n                      (l.store val p2 (i 8) v1)\n                      (l.store val p2 (i 16) c1)\n                      (= (c2 val) (l.tag p2 (i 1)))\n                      (= (rev val) (call.rt (sym rt_fbip_reverse) c2))\n                      (ret rev))))"
	acc_91 := xaireStCheck(
		"52d.fbip_reverse_href_pair",
		m52d,
		"xa_main",
		nil,
		1000,
		nil,
		alSym("done"),
		"(2 1)",
		acc_90,
	)
	m53 := "(air-module m53\n                  (func heap_count () -> (val)\n                    (block entry ()\n                      (= (p ptr) (l.alloc (i 24) (i 6313)))\n                      (l.store i64 p (i 8) (i 3))\n                      (= (m val) (l.tag p (i 5)))\n                      (= (n val) (call.rt (sym rt_b_map_len) m))\n                      (ret n)))\n                  (func dead_count () -> (val)\n                    (block entry ()\n                      (h.arena.enter)\n                      (= (p ptr) (l.alloc (i 24) (i 6312)))\n                      (l.store i64 p (i 8) (i 2))\n                      (= (m val) (l.tag p (i 5)))\n                      (= (out val) (h.arena.exit nil))\n                      (= (n val) (call.rt (sym rt_b_map_len) m))\n                      (ret n))))"
	m54 := "(air-module m54\n                  (func check_ok () -> (b1 b1 b1 val)\n                    (block entry ()\n                      (= vnil (h.const nil))\n                      (= v0 (h.const 0))\n                      (= vt (h.const t))\n                      (= (b_nil b1) (h.is (kind |nil|) vnil))\n                      (= (b_zero b1) (h.is (kind |nil|) v0))\n                      (= (b_true b1) (h.is (kind |nil|) vt))\n                      (= checked (h.check (kind |nil|) vnil))\n                      (ret b_nil b_zero b_true checked)))\n                  (func check_trap () -> (val)\n                    (block entry ()\n                      (= v42 (h.const 42))\n                      (= bad (h.check (kind |nil|) v42))\n                      (ret bad))))"
	m55 := "(air-module m55\n                  (func f64_href_flagged () -> (val)\n                    (block entry ()\n                      (= (p ptr) (l.alloc (i 16) (i 4313)))\n                      (l.store f64 p (i 8) (f 3.5))\n                      (= (v val) (l.tag p (i 5)))\n                      (= (s val) (call.rt (sym rt_b_f64_to_str) v))\n                      (ret s)))\n                  (func f64_href_dead () -> (val)\n                    (block entry ()\n                      (h.arena.enter)\n                      (= (p ptr) (l.alloc (i 16) (i 4312)))\n                      (l.store f64 p (i 8) (f 3.5))\n                      (= (v val) (l.tag p (i 5)))\n                      (= (out val) (h.arena.exit nil))\n                      (= (s val) (call.rt (sym rt_b_f64_to_str) v))\n                      (ret s)))\n                  (func bigint_hrefs () -> (val val val)\n                    (block entry ()\n                      (= (p1 ptr) (l.alloc (i 32) (i 8240)))\n                      (l.store i64 p1 (i 8) (i 1))\n                      (l.store i64 p1 (i 16) (i 1))\n                      (l.store i32 p1 (i 24) (i 42))\n                      (= (v1 val) (l.tag p1 (i 6)))\n                      (= (s1 val) (call.rt (sym rt_b_f64_to_str) v1))\n                      (= (p2 ptr) (l.alloc (i 32) (i 8241)))\n                      (l.store i64 p2 (i 8) (i -1))\n                      (l.store i64 p2 (i 16) (i 2))\n                      (l.store i32 p2 (i 24) (i 4294967295))\n                      (l.store i32 p2 (i 28) (i 1))\n                      (= (v2 val) (l.tag p2 (i 6)))\n                      (= (s2 val) (call.rt (sym rt_b_f64_to_str) v2))\n                      (= (p3 ptr) (l.alloc (i 32) (i 8241)))\n                      (l.store i64 p3 (i 8) (i 1))\n                      (l.store i64 p3 (i 16) (i 1))\n                      (l.store i32 p3 (i 24) (i 7))\n                      (= (v3 val) (l.tag p3 (i 6)))\n                      (= (s3 val) (call.rt (sym rt_b_f64_to_str) v3))\n                      (ret s1 s2 s3))))"
	m56 := "(air-module m56\n                  (func id ((x val)) -> (val) (block entry ((x val)) (ret x)))\n                  (func xa_main () -> (val val val val)\n                    (block entry ()\n                      (= f (h.clo.new id))\n                      (= c1 (h.const 1))\n                      (= vnil (h.const nil))\n                      (= tail (h.cons c1 vnil))\n                      (= lst (h.cons f tail))\n                      (= s1 (call.rt (sym rt_b_str) lst))\n                      (= v (h.vec.new f))\n                      (= s2 (call.rt (sym rt_b_format_sexp) v))\n                      (= (pf ptr) (l.alloc (i 32) (i 8313)))\n                      (= tf (h.const (sym __struct_v2)))\n                      (l.store val pf (i 8) tf)\n                      (l.store f64 pf (i 16) (f 1.5))\n                      (l.store f64 pf (i 24) (f 2.5))\n                      (= (vf val) (l.tag pf (i 5)))\n                      (= s3 (call.rt (sym rt_b_str) vf))\n                      (= (pi ptr) (l.alloc (i 32) (i 8344)))\n                      (= ti (h.const (sym __struct_p2)))\n                      (l.store val pi (i 8) ti)\n                      (l.store i64 pi (i 16) (i 7))\n                      (l.store i64 pi (i 24) (i -9))\n                      (= (vi val) (l.tag pi (i 5)))\n                      (= s4 (call.rt (sym rt_b_format_sexp) vi))\n                      (ret s1 s2 s3 s4))))"
	m57 := "(air-module m57\n                  (func id1 ((x val)) -> (val) (block entry ((x val)) (ret x)))\n                  (func id2 ((x val)) -> (val) (block entry ((x val)) (ret x)))\n                  (func wrap_h ((n i64) (x val)) -> (val)\n                    (block entry ((n i64) (x val)) (jump loop n x))\n                    (block loop ((k i64) (cur val))\n                      (= (z b1) (l.le k (i 0)))\n                      (br z (done cur) (step k cur)))\n                    (block step ((k i64) (cur val))\n                      (= vnil (h.const nil))\n                      (= nx (h.cons cur vnil))\n                      (= (k1 i64) (l.sub k (i 1)))\n                      (jump loop k1 nx))\n                    (block done ((res val)) (ret res)))\n                  (func wrap_l ((n i64) (x val)) -> (val)\n                    (block entry ((n i64) (x val)) (jump loop n x))\n                    (block loop ((k i64) (cur val))\n                      (= (z b1) (l.le k (i 0)))\n                      (br z (done cur) (step k cur)))\n                    (block step ((k i64) (cur val))\n                      (= (p ptr) (l.alloc (i 24) (i 6152)))\n                      (= vnil (h.const nil))\n                      (l.store val p (i 8) cur)\n                      (l.store val p (i 16) vnil)\n                      (= (nx val) (l.tag p (i 1)))\n                      (= (k1 i64) (l.sub k (i 1)))\n                      (jump loop k1 nx))\n                    (block done ((res val)) (ret res)))\n                  (func deep_clo () -> (val val val val val)\n                    (block entry ()\n                      (= f1 (h.clo.new id1))\n                      (= f2 (h.clo.new id2))\n                      (= a200 (call wrap_h (i 200) f1))\n                      (= b200 (call wrap_l (i 200) f2))\n                      (= sa (call.rt (sym rt_b_str) a200))\n                      (= sb (call.rt (sym rt_b_str) b200))\n                      (= eq200 (call.rt (sym rt_b_equal) sa sb))\n                      (= a500 (call wrap_l (i 500) f1))\n                      (= b500 (call wrap_h (i 500) f2))\n                      (= sc (call.rt (sym rt_b_str) a500))\n                      (= sd (call.rt (sym rt_b_str) b500))\n                      (= eq500 (call.rt (sym rt_b_equal) sc sd))\n                      (= len500 (call.rt (sym rt_b_len) sc))\n                      (= c500 (h.const 500))\n                      (= c505 (h.const 505))\n                      (= c1004 (h.const 1004))\n                      (= c1005 (h.const 1005))\n                      (= mid (call.rt (sym rt_b_substring) sc c500 c505))\n                      (= endc (call.rt (sym rt_b_substring) sc c1004 c1005))\n                      (ret eq200 eq500 len500 mid endc)))\n                  (func deep_data_dotted () -> (val val val val)\n                    (block entry ()\n                      (= c7 (h.const 7))\n                      (= d500 (call wrap_l (i 500) c7))\n                      (= sdata (call.rt (sym rt_b_str) d500))\n                      (= dlen (call.rt (sym rt_b_len) sdata))\n                      (= c500 (h.const 500))\n                      (= c501 (h.const 501))\n                      (= dmid (call.rt (sym rt_b_substring) sdata c500 c501))\n                      (= f1 (h.clo.new id1))\n                      (= c9 (h.const 9))\n                      (= (pd ptr) (l.alloc (i 24) (i 6152)))\n                      (l.store val pd (i 8) f1)\n                      (l.store val pd (i 16) c9)\n                      (= (dp val) (l.tag pd (i 1)))\n                      (= dd500 (call wrap_l (i 500) dp))\n                      (= sdot (call.rt (sym rt_b_format_sexp) dd500))\n                      (= dotlen (call.rt (sym rt_b_len) sdot))\n                      (= c511 (h.const 511))\n                      (= dotmid (call.rt (sym rt_b_substring) sdot c500 c511))\n                      (ret dlen dmid dotlen dotmid)))\n                  (func deep_top_ret () -> (val)\n                    (block entry ()\n                      (= c7 (h.const 7))\n                      (= r (call wrap_l (i 200) c7))\n                      (ret r)))\n                  (func deep_dead_uaf () -> (val)\n                    (block entry ()\n                      (h.arena.enter)\n                      (= (p ptr) (l.alloc (i 16) (i 4312)))\n                      (l.store f64 p (i 8) (f 1.25))\n                      (= (v val) (l.tag p (i 5)))\n                      (= (out val) (h.arena.exit nil))\n                      (= w (call wrap_l (i 200) v))\n                      (= s (call.rt (sym rt_b_str) w))\n                      (ret s))))"
	m58 := "(air-module m58\n                  (func big_maps () -> (val val val val)\n                    (block entry ()\n                      (= (p1 ptr) (l.alloc (i 24) (i 6313)))\n                      (l.store i64 p1 (i 8) (i 2000))\n                      (= (m1 val) (l.tag p1 (i 5)))\n                      (= (p2 ptr) (l.alloc (i 24) (i 6312)))\n                      (l.store i64 p2 (i 8) (i 1000000))\n                      (= (m2 val) (l.tag p2 (i 5)))\n                      (= n1 (call.rt (sym rt_b_map_len) m1))\n                      (= n2 (call.rt (sym rt_b_len) m1))\n                      (= s1 (call.rt (sym rt_b_str) m1))\n                      (= s2 (call.rt (sym rt_b_format_sexp) m2))\n                      (ret n1 n2 s1 s2)))\n                  (func big_map_nested () -> (val val val val)\n                    (block entry ()\n                      (= (p1 ptr) (l.alloc (i 24) (i 6313)))\n                      (l.store i64 p1 (i 8) (i 2000))\n                      (= (m1 val) (l.tag p1 (i 5)))\n                      (= vnil (h.const nil))\n                      (= c1 (h.const 1))\n                      (= lst (h.cons m1 vnil))\n                      (= dot (h.cons c1 m1))\n                      (= v (h.vec.new m1))\n                      (= s_lst (call.rt (sym rt_b_str) lst))\n                      (= s_dot (call.rt (sym rt_b_format_sexp) dot))\n                      (= s_vec (call.rt (sym rt_b_str) v))\n                      (= s_prg (call.rt (sym rt_b_format_program) lst))\n                      (ret s_lst s_dot s_vec s_prg)))\n                  (func big_map_dead () -> (val)\n                    (block entry ()\n                      (h.arena.enter)\n                      (= (p1 ptr) (l.alloc (i 24) (i 6312)))\n                      (l.store i64 p1 (i 8) (i 2000))\n                      (= (m1 val) (l.tag p1 (i 5)))\n                      (= (out val) (h.arena.exit nil))\n                      (= s (call.rt (sym rt_b_str) m1))\n                      (ret s))))"
	m59 := "(air-module m59\n                  (func xa_main () -> (val val val val val val val val)\n                    (block entry ()\n                      (= vnil (h.const nil))\n                      (= c10 (h.const 10))\n                      (= c20 (h.const 20))\n                      (= cm1 (h.const -1))\n                      (= c0 (h.const 0))\n                      (= c1 (h.const 1))\n                      (= c4 (h.const 4))\n                      (= c305 (h.const 305419896))\n                      (= t1 (h.cons c20 vnil))\n                      (= xs (h.cons c10 t1))\n                      (= iv (call.rt (sym rt_b_i64_vec_from_list) xs))\n                      (= iv_len (call.rt (sym rt_b_len) iv))\n                      (= iv_last (call.rt (sym rt_b_at) iv cm1))\n                      (= s0 (h.const (str \"xabc\")))\n                      (= sl (call.rt (sym rt_b_slice) s0 c1 c4))\n                      (= sl_len (call.rt (sym rt_b_len) sl))\n                      (= sl_last (call.rt (sym rt_b_at) sl cm1))\n                      (= el_last (call.rt (sym rt_b_elt) s0 cm1))\n                      (= b4 (call.rt (sym rt_b_bytes_u32) c305))\n                      (= u32v (call.rt (sym rt_b_bytes_u32_at) b4 c0))\n                      (= w1 (h.const (str \"ab\")))\n                      (= w2 (h.const (str \"cd\")))\n                      (= sep (h.const (str \"-\")))\n                      (= wt (h.cons w2 vnil))\n                      (= ws (h.cons w1 wt))\n                      (= bc (call.rt (sym rt_b_bytes_concat) ws))\n                      (= sj (call.rt (sym rt_b_string_join) ws sep))\n                      (ret iv_len iv_last sl_len sl_last el_last u32v bc sj))))"
	m60 := "(air-module m60\n                  (func thunk_add () -> (val)\n                    (block entry ()\n                      (= sclo (l.clo.self))\n                      (= c0 (l.load val sclo (i 36)))\n                      (= c1 (h.const 10))\n                      (= r (h.fx.add c0 c1))\n                      (ret r)))\n                  (func xa_main () -> (val val val val)\n                    (block entry ()\n                      (h.arena.enter)\n                      (= x (h.const 32))\n                      (= clo (h.clo.new thunk_add x))\n                      (= f0 (call.rt (sym rt_b_future) clo))\n                      (= f (h.arena.exit f0))\n                      (= fc (h.check (kind future) f))\n                      (= p1 (call.rt (sym rt_b_futurep) fc))\n                      (= p2 (call.rt (sym rt_b_futurep) x))\n                      (= v (call.rt (sym rt_b_force) fc))\n                      (= fs (call.rt (sym rt_b_str) fc))\n                      (ret p1 p2 v fs)))\n                  (func bad_force () -> (val)\n                    (block entry ()\n                      (= x (h.const 7))\n                      (= v (call.rt (sym rt_b_force) x))\n                      (ret v))))"
	m61 := "(air-module m61\n                  (func raw_nan_eq () -> (val val val)\n                    (block entry ()\n                      (= (p ptr) (l.alloc (i 24) (i 6264)))\n                      (= tg (h.const (sym __struct_fp)))\n                      (l.store val p (i 8) tg)\n                      (= (nan f64) (l.fdiv (f 0.0) (f 0.0)))\n                      (l.store f64 p (i 16) nan)\n                      (= (fp val) (l.tag p (i 5)))\n                      (= (eq1 b1) (h.equal fp fp))\n                      (= eq2 (call.rt (sym rt_b_equal) fp fp))\n                      (= (p2 ptr) (l.alloc (i 24) (i 6264)))\n                      (l.store val p2 (i 8) tg)\n                      (l.store f64 p2 (i 16) (f 1.0))\n                      (= (fp2 val) (l.tag p2 (i 5)))\n                      (= eq3 (call.rt (sym rt_b_equal) fp2 fp2))\n                      (= vt (h.const t))\n                      (= vf (h.const nil))\n                      (= b1v (l.select eq1 vt vf))\n                      (ret b1v eq2 eq3)))\n                  (func raw_vec_set () -> (val val val val val val)\n                    (block entry ()\n                      (= (pi ptr) (l.alloc (i 32) (i 8344)))\n                      (= tgi (h.const (sym __struct_pt)))\n                      (l.store val pi (i 8) tgi)\n                      (l.store i64 pi (i 16) (i 10))\n                      (l.store i64 pi (i 24) (i 20))\n                      (= (pt val) (l.tag pi (i 5)))\n                      (= c0 (h.const 0))\n                      (= c1 (h.const 1))\n                      (= c2 (h.const 2))\n                      (= c99 (h.const 99))\n                      (= c88 (h.const 88))\n                      (= sbad (h.const (str \"hi\")))\n                      (= oth (h.const (sym other)))\n                      (= pt1 (h.vec.set pt c1 c99))\n                      (= pt2 (call.rt (sym rt_b_put) pt c2 c88))\n                      (= pt3 (call.rt (sym rt_b_vec_set) pt c1 sbad))\n                      (= pt4 (call.rt (sym rt_b_vec_set) pt c0 oth))\n                      (= (pf ptr) (l.alloc (i 32) (i 8312)))\n                      (= tgf (h.const (sym __struct_fp)))\n                      (l.store val pf (i 8) tgf)\n                      (l.store f64 pf (i 16) (f 1.5))\n                      (l.store f64 pf (i 24) (f 2.5))\n                      (= (fp val) (l.tag pf (i 5)))\n                      (= f9 (h.f64.box (f 9.5)))\n                      (= fp1 (call.rt (sym rt_b_vec_set) fp c1 f9))\n                      (= fp2 (call.rt (sym rt_b_put) fp c2 c99))\n                      (ret pt1 pt2 pt3 pt4 fp1 fp2)))\n                  (func href_len_fact () -> (val val)\n                    (block entry ()\n                      (= (pi ptr) (l.alloc (i 32) (i 8344)))\n                      (= tgi (h.const (sym __struct_pt)))\n                      (l.store val pi (i 8) tgi)\n                      (l.store i64 pi (i 16) (i 1))\n                      (l.store i64 pi (i 24) (i 2))\n                      (= (pt val) (l.tag pi (i 5)))\n                      (= n (h.const 3) (facts (len-of pt)))\n                      (= (pv ptr) (l.alloc (i 32) (i 8296)))\n                      (l.store i64 pv (i 8) (i 2))\n                      (l.store val pv (i 16) tgi)\n                      (l.store val pv (i 24) n)\n                      (= (v val) (l.tag pv (i 5)))\n                      (= nv (h.const 2) (facts (len-of v)))\n                      (ret n nv))))"
	m62 := "(air-module m62\n                  (func nest ((n val)) -> (val)\n                    (block entry ((n val))\n                      (= z (h.const 0))\n                      (= (c b1) (h.le n z))\n                      (br c base deeper))\n                    (block base () (ret n))\n                    (block deeper ()\n                      (h.arena.enter)\n                      (= one (h.const 1))\n                      (= m (h.sub n one))\n                      (= r (call nest m))\n                      (= r2 (h.arena.exit r))\n                      (ret r2)))\n                  (func depth_ok () -> (val)\n                    (block entry () (= n (h.const 64)) (= r (call nest n)) (ret r)))\n                  (func depth_bad () -> (val)\n                    (block entry () (= n (h.const 65)) (= r (call nest n)) (ret r)))\n                  (func thunk10 () -> (val)\n                    (block entry () (= n (h.const 10)) (= r (call nest n)) (ret r)))\n                  (func thunk65 () -> (val)\n                    (block entry () (= n (h.const 65)) (= r (call nest n)) (ret r)))\n                  (func fut_nest ((n val) (th val)) -> (val)\n                    (block entry ((n val) (th val))\n                      (= z (h.const 0))\n                      (= (c b1) (h.le n z))\n                      (br c base deeper))\n                    (block base ()\n                      (= f (call.rt (sym rt_b_future) th))\n                      (= v (call.rt (sym rt_b_force) f))\n                      (ret v))\n                    (block deeper ()\n                      (h.arena.enter)\n                      (= one (h.const 1))\n                      (= m (h.sub n one))\n                      (= r (call fut_nest m th))\n                      (= r2 (h.arena.exit r))\n                      (ret r2)))\n                  (func fut_ok () -> (val)\n                    (block entry ()\n                      (= n (h.const 60))\n                      (= th (h.clo.new thunk10))\n                      (= r (call fut_nest n th))\n                      (ret r)))\n                  (func fut_bad () -> (val)\n                    (block entry ()\n                      (= n (h.const 2))\n                      (= th (h.clo.new thunk65))\n                      (= r (call fut_nest n th))\n                      (ret r)))\n                  (func map_clo () -> (val val val val)\n                    (block entry ()\n                      (= mc (h.clo.new map))\n                      (= ka (h.const (sym a))) (= kb (h.const (sym b)))\n                      (= v1 (h.const 1)) (= v2 (h.const 2)) (= v3 (h.const 3))\n                      (= m (call.clo mc ka v1 kb v2 ka v3))\n                      (= n (call.rt (sym rt_b_map_len) m))\n                      (= ga (h.map.get m ka))\n                      (= gb (h.map.get m kb))\n                      (= e (call.clo mc))\n                      (= ne (call.rt (sym rt_b_map_len) e))\n                      (ret n ga gb ne)))\n                  (func map_odd_thunk () -> (val)\n                    (block entry () (= mc (h.clo.new map)) (= ka (h.const (sym a))) (= r (call.clo mc ka)) (ret r)))\n                  (func err_thunk () -> (val)\n                    (block entry ()\n                      (= ec (h.clo.new error))\n                      (= s (h.const (str \"bad\")))\n                      (= v2 (h.const 2))\n                      (= y (h.const (sym y)))\n                      (= r (call.clo ec s v2 y))\n                      (ret r)))\n                  (func err0_thunk () -> (val)\n                    (block entry () (= ec (h.clo.new error)) (= r (call.clo ec)) (ret r)))\n                  (func clo_errs () -> (val val val)\n                    (block entry ()\n                      (= t1 (h.clo.new map_odd_thunk))\n                      (= r1 (call.rt (sym rt_b_xa_try) t1))\n                      (= t2 (h.clo.new err_thunk))\n                      (= r2 (call.rt (sym rt_b_xa_try) t2))\n                      (= t3 (h.clo.new err0_thunk))\n                      (= r3 (call.rt (sym rt_b_xa_try) t3))\n                      (ret r1 r2 r3))))"
	exp200 := xaireRepeatWrap(200, "7")
	__th_1 := acc_91
	__th_2 := xaireStCheck(
		"53a.rt_map_len_href",
		m53,
		"heap_count",
		nil,
		1000,
		nil,
		alSym("done"),
		"3",
		__th_1,
	)
	__th_3 := xaireStCheck(
		"53b.rt_map_len_dead_href",
		m53,
		"dead_count",
		nil,
		1000,
		nil,
		alSym("trap"),
		"arena-use-after-free",
		__th_2,
	)
	__th_4 := xaireStCheck(
		"54a.kind_nil_is_check",
		m54,
		"check_ok",
		nil,
		1000,
		nil,
		alSym("done"),
		"(values t nil nil nil)",
		__th_3,
	)
	__th_5 := xaireStCheck(
		"54b.kind_nil_check_trap",
		m54,
		"check_trap",
		nil,
		1000,
		nil,
		alSym("trap"),
		"type",
		__th_4,
	)
	__th_6 := xaireStCheck(
		"55a.rt_f64_to_str_flagged_href",
		m55,
		"f64_href_flagged",
		nil,
		1000,
		nil,
		alSym("done"),
		"\"3.5\"",
		__th_5,
	)
	__th_7 := xaireStCheck(
		"55b.rt_f64_to_str_dead_href",
		m55,
		"f64_href_dead",
		nil,
		1000,
		nil,
		alSym("trap"),
		"arena-use-after-free",
		__th_6,
	)
	__th_8 := xaireStCheck(
		"55c.rt_f64_to_str_bigint_href",
		m55,
		"bigint_hrefs",
		nil,
		1000,
		nil,
		alSym("done"),
		"(values \"42.0\" \"-8589934591.0\" \"7.0\")",
		__th_7,
	)
	__th_9 := xaireStCheck(
		"56.rt_str_nested_clo_and_raw_structs",
		m56,
		"xa_main",
		nil,
		1000,
		nil,
		alSym("done"),
		"(values \"(#<fn> 1)\" \"#(#<fn>)\" \"#(__struct_v2 1.5 2.5)\" \"#(__struct_p2 7 -9)\")",
		__th_8,
	)
	__th_10 := xaireStCheck(
		"57a.deep_reify_clo_200_500",
		m57,
		"deep_clo",
		nil,
		100000,
		nil,
		alSym("done"),
		"(values t t 1005 \"#<fn>\" \")\")",
		__th_9,
	)
	__th_11 := xaireStCheck(
		"57b.deep_reify_data_and_dotted_500",
		m57,
		"deep_data_dotted",
		nil,
		100000,
		nil,
		alSym("done"),
		"(values 1001 \"7\" 1011 \"(#<fn> . 9)\")",
		__th_10,
	)
	__th_12 := xaireStCheck(
		"57c.deep_reify_top_ret_200",
		m57,
		"deep_top_ret",
		nil,
		100000,
		nil,
		alSym("done"),
		exp200,
		__th_11,
	)
	__th_13 := xaireStCheck(
		"57d.deep_reify_dead_arena_200",
		m57,
		"deep_dead_uaf",
		nil,
		100000,
		nil,
		alSym("trap"),
		"arena-use-after-free",
		__th_12,
	)
	__th_14 := xaireStCheck(
		"58a.map_168_2000_str_and_len",
		m58,
		"big_maps",
		nil,
		1000,
		nil,
		alSym("done"),
		"(values 2000 2000 \"#<map:2000>\" \"#<map:1000000>\")",
		__th_13,
	)
	__th_15 := xaireStCheck(
		"58b.map_168_2000_nested_and_dotted",
		m58,
		"big_map_nested",
		nil,
		1000,
		nil,
		alSym("done"),
		"(values \"(#<map:2000>)\" \"(1 . #<map:2000>)\" \"#(#<map:2000>)\" \"#<map:2000>\\n\")",
		__th_14,
	)
	__th_16 := xaireStCheck(
		"58c.map_168_2000_dead_uaf",
		m58,
		"big_map_dead",
		nil,
		1000,
		nil,
		alSym("trap"),
		"arena-use-after-free",
		__th_15,
	)
	__th_17 := xaireStCheck(
		"59.seq_packed_slice_byte_compose",
		m59,
		"xa_main",
		nil,
		2000,
		nil,
		alSym("done"),
		"(values 2 20 3 99 \"c\" 305419896 \"abcd\" \"ab-cd\")",
		__th_16,
	)
	__th_18 := xaireStCheck(
		"60a.future_force_futurep",
		m60,
		"xa_main",
		nil,
		2000,
		nil,
		alSym("done"),
		"(values t nil 42 \"#<future>\")",
		__th_17,
	)
	__th_19 := xaireStCheck(
		"60b.force_non_future_trap",
		m60,
		"bad_force",
		nil,
		2000,
		nil,
		alSym("trap"),
		"type",
		__th_18,
	)
	__th_20 := xaireStCheck(
		"61a.raw_f64_struct_same_addr_nan_eq",
		m61,
		"raw_nan_eq",
		nil,
		1000,
		nil,
		alSym("done"),
		"(values nil nil t)",
		__th_19,
	)
	__th_21 := xaireStCheck(
		"61b.raw_struct_vec_set_and_put",
		m61,
		"raw_vec_set",
		nil,
		1000,
		nil,
		alSym("done"),
		"(values #(__struct_pt 99 20) #(__struct_pt 10 88) #(__struct_pt \"hi\" 20) #(other 10 20) #(__struct_fp 9.5 2.5) #(__struct_fp 1.5 99))",
		__th_20,
	)
	__th_22 := xaireStCheck(
		"61c.href_len_of_fact_check",
		m61,
		"href_len_fact",
		nil,
		1000,
		true,
		alSym("done"),
		"(values 3 2)",
		__th_21,
	)
	__th_23 := xaireStCheck(
		"62a.arena_depth_64_ok",
		m62,
		"depth_ok",
		nil,
		100000,
		nil,
		alSym("done"),
		"0",
		__th_22,
	)
	__th_24 := xaireStCheck(
		"62b.arena_depth_65_trap",
		m62,
		"depth_bad",
		nil,
		100000,
		nil,
		alSym("trap"),
		"user",
		__th_23,
	)
	__th_25 := xaireStCheck(
		"62c.forced_future_fresh_arena_budget",
		m62,
		"fut_ok",
		nil,
		100000,
		nil,
		alSym("done"),
		"0",
		__th_24,
	)
	__th_26 := xaireStCheck(
		"62d.forced_future_own_65_trap",
		m62,
		"fut_bad",
		nil,
		100000,
		nil,
		alSym("trap"),
		"user",
		__th_25,
	)
	__th_27 := xaireStCheck(
		"62e.first_class_map_clo",
		m62,
		"map_clo",
		nil,
		10000,
		nil,
		alSym("done"),
		"(values 2 3 2 0)",
		__th_26,
	)
	__th_28 := xaireStCheck(
		"62f.first_class_map_error_clo_msgs",
		m62,
		"clo_errs",
		nil,
		10000,
		nil,
		alSym("done"),
		"(values #(err \"map expects even number of key/value arguments\\n\") #(err \"bad 2 y\") #(err \"error\"))",
		__th_27,
	)
	return reverse(__th_28)
}

// Wraps `inner` in `n` nested parenthesis pairs for deep-reification self-test expectations.
func xaireRepeatWrap(n int64, inner string) string {
	return xaireRepeatWrapLoop(n, nil, []any{inner})
}

// Tail-recursively prepends `n` opening parens and appends `n` closing parens around the initial element of `closes`.
func xaireRepeatWrapLoop(n int64, opens XaaeStrList, closes XaaeStrList) string {
	if (n <= 0) {
		return bytesConcat(xaireAppend(opens, reverse(closes)))
	} else {
		return xaireRepeatWrapLoop(alWrap((n - 1)), alCons("(", opens), alCons(")", closes))
	}
}

// Little-endian 8-byte word of a host string's data from byte `idx` (bytes past the end read as the NUL terminator and
// zero padding of the 8-byte-rounded data area), modelling an i64 `l.load` at `14 + idx` on a string.
func xaireStrWord(s string, idx int64, k int64, mul any, acc any) any {
	if (k >= 8) {
		return acc
	} else {
		return xaireStrWord(
			s,
			idx,
			alWrap((k + 1)),
			(mul * 256),
			func() any { if ((idx + k) < alLen(s)) { return (acc + (alAt(s, (idx + k)) * mul)) }; return acc }(),
		)
	}
}

// Prints failing self-test diagnostics to stderr, prints the pass/total summary, and returns exit code 0 or 1.
// !caps: !io
func xaireReportSelfTests(results XaaeStList, passCnt int64, failCnt int64) int64 {
	if (results == nil) {
		print(alCat("AIR-EVAL SELF-TEST: ", alCat(alStr(passCnt), alCat("/", alCat(alStr((passCnt + failCnt)), " passed")))))
		if (failCnt == 0) {
			return 0
		} else {
			return 1
		}
	} else {
		r := alHead(results)
		nm := alAt(r, 0)
		ok := alAt(r, 1)
		got := alAt(r, 2)
		exp := alAt(r, 3)
		if alTruthy(ok) {
			return xaireReportSelfTests(alTail(results), alWrap((passCnt + 1)), failCnt)
		} else {
			printErr(alCat("FAIL ", alCat(nm, alCat(": got=", alCat(got, alCat(" expected=", exp))))))
			return xaireReportSelfTests(alTail(results), passCnt, alWrap((failCnt + 1)))
		}
	}
}

// Prints `alien-air-eval` CLI usage and supported flags to stdout and returns exit code 0.
// !caps: !io
func xairePrintHelp() int64 {
	print("Usage: alien-air-eval [OPTIONS]")
	print("  --self-test           Run built-in AIR-H + AIR-L + fact-check self-test suite")
	print("  --file <path>         Load AIR module from file")
	print("  --eval '<air-mod>'    Load AIR module from string")
	print("  --call <fn>           Entry function (default: xa_main or main)")
	print("  --args '(<arg> ...)'  Optional ALIEN literal args")
	print("  --check-facts         Assert dynamic facts (§4.2) at defs, h.refine & params")
	print("  --fuel <N>            Execution fuel limit (default: 10000000)")
	print("  --expect-trap <KIND>  Exit 0 when execution traps with KIND")
	print("  --help, -h            Show this help message")
	return 0
}

// Constructs the default CLI option map (including the default 10,000,000 fuel limit).
func xaireDefaultCfg() XaaeStrMap {
	m := map[any]any{}
	m_2 := alPut(m, "self-test", nil)
	m_3 := alPut(m_2, "file", nil)
	m_4 := alPut(m_3, "eval", nil)
	m_5 := alPut(m_4, "call", nil)
	m_6 := alPut(m_5, "args", nil)
	m_7 := alPut(m_6, "check-facts", nil)
	m_8 := alPut(m_7, "fuel", 10000000)
	m_9 := alPut(m_8, "expect-trap", nil)
	m_10 := alPut(m_9, "help", nil)
	return m_10
}

// Tail-recursively parses CLI flags (`--self-test`, `--file`, `--eval`, `--call`, `--args`,
// `--check-facts`, `--fuel`, `--expect-trap`, `--help`).
func xaireParseCli(args XaaeStrList, cfg XaaeStrMap) XaaeParseRes {
	if (args == nil) {
		return alCons(true, cfg)
	} else {
		a := alHead(args)
		rem := alTail(args)
		if (alEqual(a, "--help") || alEqual(a, "-h")) {
			return xaireParseCli(rem, alPut(cfg, "help", true))
		} else if alEqual(a, "--self-test") {
			return xaireParseCli(rem, alPut(cfg, "self-test", true))
		} else if alEqual(a, "--check-facts") {
			return xaireParseCli(rem, alPut(cfg, "check-facts", true))
		} else if alEqual(a, "--file") {
			if (rem == nil) {
				return alCons(nil, "missing value for --file")
			} else {
				return xaireParseCli(alTail(rem), alPut(cfg, "file", alHead(rem)))
			}
		} else if alEqual(a, "--eval") {
			if (rem == nil) {
				return alCons(nil, "missing value for --eval")
			} else {
				return xaireParseCli(alTail(rem), alPut(cfg, "eval", alHead(rem)))
			}
		} else if alEqual(a, "--call") {
			if (rem == nil) {
				return alCons(nil, "missing value for --call")
			} else {
				return xaireParseCli(alTail(rem), alPut(cfg, "call", alHead(rem)))
			}
		} else if alEqual(a, "--args") {
			if (rem == nil) {
				return alCons(nil, "missing value for --args")
			} else {
				return xaireParseCli(alTail(rem), alPut(cfg, "args", alHead(rem)))
			}
		} else if alEqual(a, "--fuel") {
			if (rem == nil) {
				return alCons(nil, "missing value for --fuel")
			} else {
				fv := xaireParseIntStr(alHead(rem))
				if ((fv == nil) || (fv < 0)) {
					return alCons(nil, alCat("invalid --fuel value: ", alHead(rem)))
				} else {
					return xaireParseCli(alTail(rem), alPut(cfg, "fuel", fv))
				}
			}
		} else if alEqual(a, "--expect-trap") {
			if (rem == nil) {
				return alCons(nil, "missing value for --expect-trap")
			} else {
				return xaireParseCli(alTail(rem), alPut(cfg, "expect-trap", alHead(rem)))
			}
		} else {
			return alCons(nil, alCat("unknown option: ", a))
		}
	}
}

// Parses the `--args` S-expression string into a proper list of entry arguments, rejecting malformed or dotted lists.
func xaireParseCliArgsStr(s *string) XaaeParseRes {
	if (s == nil) {
		return xaireOk(nil)
	} else {
		pr := xaireSafeParseLisp(s)
		if alTruthy(xaireErrP(pr)) {
			return pr
		} else {
			fs := alTail(pr)
			if (fs == nil) {
				return xaireOk(nil)
			} else if ((alTail(fs) == nil) && alTruthy(xaireProperListP(alHead(fs)))) {
				return xaireOk(alHead(fs))
			} else {
				return xaireErr("invalid --args: expected exactly one proper list")
			}
		}
	}
}

// Prints a CLI usage error to stderr and returns exit code 2.
// !caps: !io
func xaireUsageErr(msg string) int64 {
	printErr(alCat("alien-air-eval: error: ", msg))
	return 2
}

// Read an AIR module from a regular file, mapping stat/read failures to a CLI diagnostic.
// !caps: (!fs-ro !try)
func xaireReadCliFile(fp string) XaaeParseRes {
	r := xaTry(
		func() any {
			st := sysStat(fp)
			if (st == nil) {
				return xaireErr(alCat("file not found: ", fp))
			} else if (!((nth(2, st) & 61440) == 32768)) {
				return xaireErr(alCat("not a regular file: ", fp))
			} else {
				return xaireOk(readFile(fp))
			}
		},
	)
	if alEq(alAt(r, 0), alSym("ok")) {
		return alAt(r, 1)
	} else {
		return xaireErr(alCat("could not read file: ", fp, ": ", alStr(alAt(r, 1))))
	}
}

// Exported CLI entrypoint dispatching --help, --self-test, or a module run with --expect-trap.
// !caps: (!io !fs-ro !try)
func xaCliMain() int64 {
	pres := xaireParseCli(alTail(sysArgv()), xaireDefaultCfg())
	if (alHead(pres) == nil) {
		return xaireUsageErr(alTail(pres))
	} else {
		cfg := alTail(pres)
		if alTruthy(alGet(cfg, "help")) {
			return xairePrintHelp()
		} else if alTruthy(alGet(cfg, "self-test")) {
			return xaireReportSelfTests(xaireRunAllSelfTests(), 0, 0)
		} else if ((alGet(cfg, "file") == nil) && (alGet(cfg, "eval") == nil)) {
			return xaireUsageErr("must specify --self-test, --file <path>, or --eval '<air-module>'")
		} else if ((!(alGet(cfg, "file") == nil)) && (!(alGet(cfg, "eval") == nil))) {
			return xaireUsageErr("cannot specify both --file and --eval")
		} else {
			srcRes := func() any { if (!(alGet(cfg, "eval") == nil)) { return xaireOk(alGet(cfg, "eval")) }; return xaireReadCliFile(alGet(cfg, "file")) }()
			if alTruthy(xaireErrP(srcRes)) {
				printErr(alCat("alien-air-eval: error: ", alTail(srcRes)))
				return 1
			} else {
				ar := xaireParseCliArgsStr(alGet(cfg, "args"))
				if alTruthy(xaireErrP(ar)) {
					return xaireUsageErr(alTail(ar))
				} else {
					res := xaireRunSrc(
						alTail(srcRes),
						alGet(cfg, "call"),
						alTail(ar),
						alGet(cfg, "fuel"),
						alGet(cfg, "check-facts"),
					)
					out := xaireResOkStr(res)
					expTrap := alGet(cfg, "expect-trap")
					print(out)
					if alEq(alHead(res), alSym("done")) {
						if (expTrap == nil) {
							return 0
						} else {
							return 1
						}
					} else if alEq(alHead(res), alSym("trap")) {
						if ((!(expTrap == nil)) && alEqual(nth(1, res), expTrap)) {
							return 0
						} else {
							return 1
						}
					} else if alEq(alHead(res), alSym("fact-fail")) {
						if ((!(expTrap == nil)) && alEqual(expTrap, "fact-fail")) {
							return 0
						} else {
							return 1
						}
					} else {
						return 1
					}
				}
			}
		}
	}
}

