// [Alien pure view (go) | 765 fns, 0 structs | 191 effectful]
// effects: sys-exec=38, spawn=8, pmap=2
package alien

// Alien semantics helpers used below
type AlSym string

type AlPid[M any] any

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
func alVecGetOr(v any, i any, d any) any {
	xs, ok := v.([]any)
	if !ok {
		panic("vec-get-or: expected vec")
	}
	var idx int64
	switch iv := i.(type) {
	case int64:
		idx = iv
	case int:
		idx = int64(iv)
	default:
		panic("vec-get-or: expected integer index")
	}
	if idx < 0 {
		idx += int64(len(xs))
	}
	if idx < 0 || idx >= int64(len(xs)) {
		return d
	}
	return xs[idx]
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
func alIsVec(x any) bool { _, ok := x.([]any); return ok }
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
func alRecv() any { return nil }
func alQuasiquote(x any) any { return x }
func alUnquote(x any) any { return x }
func alUnquoteSplice(x any) any { return x }
func alValues(xs ...any) []any { return xs }

type XalStrList = []string

type XalIntList = []int64

type XalVecList = [][]any

type XalIntMap = map[string]int64

type XalStrSet = map[string]bool

type XalVecMap = map[string][]any

type XalIdxIntMap = map[int64]int64

type XalIdxSet = map[int64]bool

type XalIdxStrMap = map[int64]string

type XalIdxVecMap = map[int64][]any

type XalUniqStrSet = map[string]bool

type XalUniqIntMap = map[string]int64

type XalUniqVecMap = map[string][]any

type XalUniqAnyMap = map[string]any

type XalOwnerMaskMap = map[string]struct{ Head int64; Tail int64 }

type XalUniqOwnerMaskMap = map[string]struct{ Head int64; Tail int64 }

type XalStrPair = struct{ Head string; Tail string }

type XalStrIntPair = struct{ Head string; Tail int64 }

type XalIntStrPair = struct{ Head int64; Tail string }

type XalIntPair = struct{ Head int64; Tail int64 }

type XalIdxObjPair = struct{ Head int64; Tail []any }

type XalStrAnyPair = struct{ Head string; Tail any }

type XalStrV256 = [][]string

// Evaluate a `(values v err)` producer and keep only its err slot (nil on success), flattening check pyramids.
// macro
func xalErrOf(form any) any {
	return alQuasiquote(alList(alSym("bind"), alList(alSym("_v#"), alSym("e#")), alUnquote(form), alSym("e#")))
}

// Self-test binder: bind each `(var arg)` to the first value of `(producer arg)` in order, returning err-msg as soon
// as a producer reports an error in its second value; body runs only after every producer succeeded.
// macro
func xalStLetOk(producer any, errMsg any, bnds any, body ...any) any {
	if (bnds == nil) {
		return alQuasiquote(alList(alSym("progn"), alUnquoteSplice(body)))
	} else {
		return alQuasiquote(alList(alSym("bind"), alList(alUnquote(alHead(alHead(bnds))), alSym("e#")), alList(alUnquote(producer), alUnquote(alHead(alTail(alHead(bnds))))), alList(alSym("if"), alSym("e#"), alUnquote(errMsg), alList(alSym("xal-st-let-ok"), alUnquote(producer), alUnquote(errMsg), alUnquote(alTail(bnds)), alUnquoteSplice(body)))))
	}
}

// Bind the next whitespace-separated token bounds of the line slice [p0, end) to each `(start end)` pair in order,
// evaluating fail when a token is missing or an extra token follows; s and end must be plain variables.
// macro
func xalWithToks(s any, p0 any, end any, bnds any, fail any, body ...any) any {
	if (bnds == nil) {
		return alQuasiquote(alList(alSym("if"), alList(alSym("fx<"), alList(alSym("xal-skip-ws-l"), alUnquote(s), alUnquote(p0), alUnquote(end)), alUnquote(end)), alUnquote(fail), alList(alSym("progn"), alUnquoteSplice(body))))
	} else {
		return alQuasiquote(alList(alSym("bind"), alList(alUnquote(alHead(alHead(bnds))), alUnquote(alHead(alTail(alHead(bnds))))), alList(alSym("xal-next-tok"), alUnquote(s), alUnquote(p0), alUnquote(end)), alList(alSym("if"), alList(alSym("fx<"), alUnquote(alHead(alHead(bnds))), 0), alUnquote(fail), alList(alSym("xal-with-toks"), alUnquote(s), alUnquote(alHead(alTail(alHead(bnds)))), alUnquote(end), alUnquote(alTail(bnds)), alUnquote(fail), alUnquoteSplice(body)))))
	}
}

// Flat multi-value binder: `(xal-binds (((v ...) expr) ...) body...)` nests one `bind` per clause, in order.
// macro
func xalBinds(bnds any, body ...any) any {
	if (bnds == nil) {
		return alQuasiquote(alList(alSym("progn"), alUnquoteSplice(body)))
	} else {
		return alQuasiquote(alList(alSym("bind"), alUnquote(alHead(alHead(bnds))), alUnquote(alHead(alTail(alHead(bnds)))), alList(alSym("xal-binds"), alUnquote(alTail(bnds)), alUnquoteSplice(body))))
	}
}

// Flat sequential binder for error-propagating pipelines. Each clause is `(var expr)` (sequential let, typed
// `((var T) expr)` allowed), `(bind (v ...) expr)` (multi-value), `(bind-ok (v ... err) expr)` (multi-value whose
// last value aborts the chain when non-nil), `(fail-if expr)` (abort with expr's value when non-nil) or
// `(fail-when test err)` (abort with err when test holds); an abort evaluates `(,@on-err err)`.
// macro
func xalLetChain(onErr any, bnds any, body ...any) any {
	if (bnds == nil) {
		return alQuasiquote(alList(alSym("progn"), alUnquoteSplice(body)))
	} else {
		b := alHead(bnds)
		rest := alTail(bnds)
		if alEq(alHead(b), alSym("bind-ok")) {
			ev := alHead(reverse(nth(1, b)))
			return alQuasiquote(alList(alSym("bind"), alUnquote(nth(1, b)), alUnquote(nth(2, b)), alList(alSym("if"), alUnquote(ev), alList(alUnquoteSplice(onErr), alUnquote(ev)), alList(alSym("xal-let-chain"), alUnquote(onErr), alUnquote(rest), alUnquoteSplice(body)))))
		} else if alEq(alHead(b), alSym("bind")) {
			return alQuasiquote(alList(alSym("bind"), alUnquote(nth(1, b)), alUnquote(nth(2, b)), alList(alSym("xal-let-chain"), alUnquote(onErr), alUnquote(rest), alUnquoteSplice(body))))
		} else if alEq(alHead(b), alSym("fail-if")) {
			return alQuasiquote(alList(alSym("let"), alList(alList(alSym("e#"), alUnquote(nth(1, b)))), alList(alSym("if"), alSym("e#"), alList(alUnquoteSplice(onErr), alSym("e#")), alList(alSym("xal-let-chain"), alUnquote(onErr), alUnquote(rest), alUnquoteSplice(body)))))
		} else if alEq(alHead(b), alSym("fail-when")) {
			return alQuasiquote(alList(alSym("if"), alUnquote(nth(1, b)), alList(alUnquoteSplice(onErr), alUnquote(nth(2, b))), alList(alSym("xal-let-chain"), alUnquote(onErr), alUnquote(rest), alUnquoteSplice(body))))
		} else {
			return alQuasiquote(alList(alSym("let"), alList(alUnquote(b)), alList(alSym("xal-let-chain"), alUnquote(onErr), alUnquote(rest), alUnquoteSplice(body))))
		}
	}
}

// Return the smaller of two fixnum integers.
func xalMin2(a int64, b int64) int64 {
	if (a < b) {
		return a
	} else {
		return b
	}
}

// Tail-recursive accumulator helper counting elements in a list.
func xalListLenAcc[A any](xs []A, acc int64) int64 {
	if (xs == nil) {
		return acc
	} else {
		return xalListLenAcc(alTail(xs), alWrap((acc + 1)))
	}
}

// Compute list length in O(1) stack space.
func xalListLen[A any](xs []A) int64 {
	return xalListLenAcc(xs, 0)
}

// Reverse-append a list onto an accumulator in O(n) tail-recursive steps.
func xalRevAppend[A any](xs []A, acc []A) []A {
	if (xs == nil) {
		return acc
	} else {
		return xalRevAppend(alTail(xs), alCons(alHead(xs), acc))
	}
}

// Compute the byte padding needed to round offset n up to a multiple of align.
func xalAlignPad(n int64, align int64) int64 {
	rem := alMod(n, align)
	if (rem == 0) {
		return 0
	} else {
		return alWrap((align - rem))
	}
}

// Round a byte offset or size up to the next 4 KiB ELF page boundary.
func xalPageAlign4096(n int64) int64 {
	return (alWrap((n + 4095)) & -4096)
}

// Slice bytes [p0, p1) from a binary string, returning empty string when p0 >= p1.
func xalSliceOpt(s string, p0 int64, p1 int64) string {
	if (p0 >= p1) {
		return ""
	} else {
		return alSub(s, p0, p1)
	}
}

// Repeat a byte chunk cnt times via exponentiation-by-squaring for fast padding generation.
func xalRepeatChunk(chunk string, cnt int64, acc XalStrList) string {
	if (cnt <= 0) {
		return bytesConcat(acc)
	} else {
		nacc := func() any { if ((cnt & 1) == 1) { return alCons(chunk, acc) }; return acc }()
		nh := alShr(cnt, 1)
		if (nh <= 0) {
			return bytesConcat(nacc)
		} else {
			return xalRepeatChunk(alCat(chunk, chunk), nh, nacc)
		}
	}
}

// Allocate a zero-filled binary string of n bytes using 8-byte word chunks plus tail bytes.
func xalZeros(n int64) string {
	if (n <= 0) {
		return ""
	} else {
		q := alShr(n, 3)
		r := (n & 7)
		qstr := func() any { if (q > 0) { return xalRepeatChunk(bytesU64(0), q, nil) }; return "" }()
		rstr := func() any { if (r > 0) { return xalRepeatChunk(bytesByte(0), r, nil) }; return "" }()
		if (q == 0) {
			return rstr
		} else if (r == 0) {
			return qstr
		} else {
			return alCat(qstr, rstr)
		}
	}
}

// Generate n bytes of x86-64 single-byte NOP (0x90) instructions for .text alignment padding.
func xalNops(n int64) string {
	if (n <= 0) {
		return ""
	} else {
		return xalRepeatChunk(bytesByte(144), n, nil)
	}
}

// Generate n bytes of 4-byte AArch64 NOP (0xD503201F) instructions for .text alignment padding.
func xalA64Nops(n int64) string {
	if (n <= 0) {
		return ""
	} else if (!((n & 3) == 0)) {
		panic("AArch64 NOP padding must be a multiple of 4")
	} else {
		return xalRepeatChunk(bytesU32(3573751839), alShr(n, 2), nil)
	}
}

// Tail-recursively convert a list of byte values into a binary string.
func xalBytesOfLoop(bs XalIntList, acc XalStrList) string {
	if (bs == nil) {
		return bytesConcat(reverse(acc))
	} else {
		return xalBytesOfLoop(alTail(bs), alCons(bytesByte(alHead(bs)), acc))
	}
}

// Pack a list of unsigned byte integers into a binary string.
func xalBytesOf(bs XalIntList) string {
	return xalBytesOfLoop(bs, nil)
}

// Sign-extend a 32-bit unsigned integer into a signed fixnum.
func xalU32ToI32(u int64) int64 {
	if (u >= 2147483648) {
		return alWrap((u - 4294967296))
	} else {
		return u
	}
}

// Bounds-check a binary slice [pos, pos+rlen) against buffer length and the 256 MiB section cap.
func xalCheckRange(buf string, pos int64, rlen int64, what string) any {
	n := alLen(buf)
	if ((pos < 0) || (pos > n) || (rlen < 0) || (rlen > 268435456) || (rlen > alWrap((n - pos)))) {
		panic(alCat("Truncated or malformed binary ", what))
	} else {
		return nil
	}
}

// Validate that a decoded XAO7 section length is non-negative and within the 256 MiB cap.
func xalCheckSecLen(v int64, what string) int64 {
	if ((v < 0) || (v > 268435456)) {
		panic(alCat("Invalid or oversized section length: ", what))
	} else {
		return v
	}
}

// Bounds-check and read a little-endian u32 from a binary buffer at pos.
func xalReadU32At(buf string, pos int64) int64 {
	xalCheckRange(buf, pos, 4, "u32")
	return bytesU32At(buf, pos)
}

// Bounds-check and read a little-endian u64 from a binary buffer at pos (returns BigInt for values >= 2^60).
func xalReadU64At(buf string, pos int64) any {
	xalCheckRange(buf, pos, 8, "u64")
	return bytesU64At(buf, pos)
}

// Bounds-check and extract a binary slice of length rlen starting at pos.
func xalReadSliceAt(buf string, pos int64, rlen int64, what string) string {
	xalCheckRange(buf, pos, rlen, what)
	return xalSliceOpt(buf, pos, alWrap((pos + rlen)))
}

// Decode a length-prefixed string and its next offset, checking both fields against one buffer length.
// local
func xalReadStrAt(buf string, pos int64) (any, any) {
	n := alLen(buf)
	if ((pos < 0) || (pos > alWrap((n - 4)))) {
		panic("Truncated or malformed binary u32")
	} else {
		slen := bytesU32At(buf, pos)
		s0 := alWrap((pos + 4))
		if ((slen > 268435456) || (slen > alWrap((n - s0)))) {
			panic("Truncated or malformed binary string")
		} else {
			s1 := alWrap((s0 + slen))
			return func() any { if (slen == 0) { return "" }; return alSub(buf, s0, s1) }(), s1
		}
	}
}

// 2-level 256-way vector (O(1) lookup, <= 2KB stack for any size!)
// Split up to remaining elements off the front of a list for 256-way vector chunking.
func xalSplitPrefix[A any](xs []A, remaining int64, acc []A) (any, any) {
	if ((xs == nil) || (remaining <= 0)) {
		return reverse(acc), xs
	} else {
		return xalSplitPrefix(alTail(xs), alWrap((remaining - 1)), alCons(alHead(xs), acc))
	}
}

// Partition a flat list into 256-element vector blocks to build a bounded-stack 2-level vector.
func xalV256Chunks[A any](xs []A, acc [][]A) [][]A {
	if (xs == nil) {
		return alApply(vec, reverse(acc))
	} else {
		blk, rem := xalSplitPrefix(xs, 256, nil)
		return xalV256Chunks(rem, alCons(alApply(vec, blk), acc))
	}
}

// Convert a list into a 2-level 256-way vector for O(1) indexed relocation lookup.
func xalListToV256[A any](xs []A) [][]A {
	if (xs == nil) {
		return []any{}
	} else {
		return xalV256Chunks(xs, nil)
	}
}

// Bounds-checked O(1) lookup into a 2-level 256-way vector by flat index.
func xalV256Ref[A any](v [][]A, idx int64) A {
	hi := alShr(idx, 8)
	lo := (idx & 255)
	if ((idx < 0) || (hi >= alLen(v))) {
		panic("Relocation symbol index out of bounds")
	} else {
		blk := alAt(v, hi)
		if (lo >= alLen(blk)) {
			panic("Relocation symbol index out of bounds")
		} else {
			return alAt(blk, lo)
		}
	}
}

// String comparison & 100% tail-recursive natural bottom-up merge sort
// Compare bytes from the first nonmatching word or the remaining short suffix.
func xalStrCmpByteLoop(a string, b string, i int64, lim int64) int64 {
	if (i >= lim) {
		return 0
	} else {
		ca := alAt(a, i)
		cb := alAt(b, i)
		if (ca == cb) {
			return xalStrCmpByteLoop(a, b, alWrap((i + 1)), lim)
		} else if (ca < cb) {
			return -1
		} else {
			return 1
		}
	}
}

// Skip equal four-byte chunks of shared prefixes without changing byte order on a mismatch.
func xalStrCmpLoop(a string, b string, i int64, lim int64) int64 {
	if ((alWrap((i + 4)) <= lim) && (bytesU32At(a, i) == bytesU32At(b, i))) {
		return xalStrCmpLoop(a, b, alWrap((i + 4)), lim)
	} else {
		return xalStrCmpByteLoop(a, b, i, lim)
	}
}

// Return true if string a is lexicographically less than string b.
func xalStrLt(a string, b string) bool {
	la := alLen(a)
	lb := alLen(b)
	lim := func() any { if (la < lb) { return la }; return lb }()
	c := xalStrCmpLoop(a, b, 0, lim)
	if (c == 0) {
		return (la < lb)
	} else {
		return (c < 0)
	}
}

// Merge two sorted lists of (string . value) pairs in ascending car order.
func xalMergeStrCar[V any](a []struct{ Head string; Tail V }, b []struct{ Head string; Tail V }, acc []struct{ Head string; Tail V }) []struct{ Head string; Tail V } {
	if (a == nil) {
		return xalRevAppend(acc, b)
	} else if (b == nil) {
		return xalRevAppend(acc, a)
	} else if alTruthy(xalStrLt(caar(b), caar(a))) {
		return xalMergeStrCar(a, alTail(b), alCons(alHead(b), acc))
	} else {
		return xalMergeStrCar(alTail(a), b, alCons(alHead(a), acc))
	}
}

// Pairwise-merge adjacent sorted runs of (string . value) pairs.
func xalMergeStrPass[V any](runs [][]struct{ Head string; Tail V }, acc [][]struct{ Head string; Tail V }) [][]struct{ Head string; Tail V } {
	if (runs == nil) {
		return reverse(acc)
	} else if (alTail(runs) == nil) {
		return reverse(alCons(alHead(runs), acc))
	} else {
		return xalMergeStrPass(
			alTail(alTail(runs)),
			alCons(xalMergeStrCar(alHead(runs), alHead(alTail(runs)), nil), acc),
		)
	}
}

// Extract ascending natural runs from a list of (string . value) pairs for bottom-up merge sort.
func xalRunsStrCar[V any](xs []struct{ Head string; Tail V }, curRev []struct{ Head string; Tail V }, runs [][]struct{ Head string; Tail V }) [][]struct{ Head string; Tail V } {
	if (xs == nil) {
		return reverse(func() any { if (curRev == nil) { return runs }; return alCons(reverse(curRev), runs) }())
	} else {
		x := alHead(xs)
		if ((curRev == nil) || (!(alTruthy(xalStrLt(alHead(x), caar(curRev)))))) {
			return xalRunsStrCar(alTail(xs), alCons(x, curRev), runs)
		} else {
			return xalRunsStrCar(alTail(xs), []any{x}, alCons(reverse(curRev), runs))
		}
	}
}

// Repeatedly merge sorted (string . value) runs until a single sorted list remains.
func xalMsortStrRuns[V any](runs [][]struct{ Head string; Tail V }) []struct{ Head string; Tail V } {
	if (runs == nil) {
		return nil
	} else if (alTail(runs) == nil) {
		return alHead(runs)
	} else {
		return xalMsortStrRuns(xalMergeStrPass(runs, nil))
	}
}

// Tail-recursively sort an association list by ascending string key for deterministic output.
func xalSortByCarStr[V any](xs []struct{ Head string; Tail V }) []struct{ Head string; Tail V } {
	if ((xs == nil) || (alTail(xs) == nil)) {
		return xs
	} else {
		return xalMsortStrRuns(xalRunsStrCar(xs, nil, nil))
	}
}

// Merge two sorted lists of strings in ascending lexicographical order.
func xalMergeStrList(a XalStrList, b XalStrList, acc XalStrList) XalStrList {
	if (a == nil) {
		return xalRevAppend(acc, b)
	} else if (b == nil) {
		return xalRevAppend(acc, a)
	} else if alTruthy(xalStrLt(alHead(b), alHead(a))) {
		return xalMergeStrList(a, alTail(b), alCons(alHead(b), acc))
	} else {
		return xalMergeStrList(alTail(a), b, alCons(alHead(a), acc))
	}
}

// Pairwise-merge adjacent sorted runs of strings.
func xalMergeStrListPass(runs []XalStrList, acc []XalStrList) []XalStrList {
	if (runs == nil) {
		return reverse(acc)
	} else if (alTail(runs) == nil) {
		return reverse(alCons(alHead(runs), acc))
	} else {
		return xalMergeStrListPass(
			alTail(alTail(runs)),
			alCons(xalMergeStrList(alHead(runs), alHead(alTail(runs)), nil), acc),
		)
	}
}

// Extract ascending natural runs from a string list for bottom-up merge sort.
func xalRunsStrList(xs XalStrList, curRev XalStrList, runs []XalStrList) []XalStrList {
	if (xs == nil) {
		return reverse(func() any { if (curRev == nil) { return runs }; return alCons(reverse(curRev), runs) }())
	} else {
		x := alHead(xs)
		if ((curRev == nil) || (!(alTruthy(xalStrLt(x, alHead(curRev)))))) {
			return xalRunsStrList(alTail(xs), alCons(x, curRev), runs)
		} else {
			return xalRunsStrList(alTail(xs), []any{x}, alCons(reverse(curRev), runs))
		}
	}
}

// Repeatedly merge sorted string runs until one sorted list remains.
func xalMsortStrListRuns(runs []XalStrList) XalStrList {
	if (runs == nil) {
		return nil
	} else if (alTail(runs) == nil) {
		return alHead(runs)
	} else {
		return xalMsortStrListRuns(xalMergeStrListPass(runs, nil))
	}
}

// Tail-recursively sort a list of strings lexicographically for canonical cache/table hashing.
func xalSortStrList(xs XalStrList) XalStrList {
	if ((xs == nil) || (alTail(xs) == nil)) {
		return xs
	} else {
		return xalMsortStrListRuns(xalRunsStrList(xs, nil, nil))
	}
}

// Merge two sorted lists of (fixnum . value) pairs in ascending car order.
func xalMergeFxCar[V any](a []struct{ Head int64; Tail V }, b []struct{ Head int64; Tail V }, acc []struct{ Head int64; Tail V }) []struct{ Head int64; Tail V } {
	if (a == nil) {
		return xalRevAppend(acc, b)
	} else if (b == nil) {
		return xalRevAppend(acc, a)
	} else if (caar(b) < caar(a)) {
		return xalMergeFxCar(a, alTail(b), alCons(alHead(b), acc))
	} else {
		return xalMergeFxCar(alTail(a), b, alCons(alHead(a), acc))
	}
}

// Pairwise-merge adjacent sorted runs of (fixnum . value) pairs.
func xalMergeFxPass[V any](runs [][]struct{ Head int64; Tail V }, acc [][]struct{ Head int64; Tail V }) [][]struct{ Head int64; Tail V } {
	if (runs == nil) {
		return reverse(acc)
	} else if (alTail(runs) == nil) {
		return reverse(alCons(alHead(runs), acc))
	} else {
		return xalMergeFxPass(
			alTail(alTail(runs)),
			alCons(xalMergeFxCar(alHead(runs), alHead(alTail(runs)), nil), acc),
		)
	}
}

// Extract ascending natural runs from a list of (fixnum . value) pairs.
func xalRunsFxCar[V any](xs []struct{ Head int64; Tail V }, curRev []struct{ Head int64; Tail V }, runs [][]struct{ Head int64; Tail V }) [][]struct{ Head int64; Tail V } {
	if (xs == nil) {
		return reverse(func() any { if (curRev == nil) { return runs }; return alCons(reverse(curRev), runs) }())
	} else {
		x := alHead(xs)
		if ((curRev == nil) || (alHead(x) >= caar(curRev))) {
			return xalRunsFxCar(alTail(xs), alCons(x, curRev), runs)
		} else {
			return xalRunsFxCar(alTail(xs), []any{x}, alCons(reverse(curRev), runs))
		}
	}
}

// Repeatedly merge sorted (fixnum . value) runs until one sorted list remains.
func xalMsortFxRuns[V any](runs [][]struct{ Head int64; Tail V }) []struct{ Head int64; Tail V } {
	if (runs == nil) {
		return nil
	} else if (alTail(runs) == nil) {
		return alHead(runs)
	} else {
		return xalMsortFxRuns(xalMergeFxPass(runs, nil))
	}
}

// Sort relocation or offset pairs in ascending fixnum order for single-pass binary patching.
func xalSortByCarFx[V any](xs []struct{ Head int64; Tail V }) []struct{ Head int64; Tail V } {
	if ((xs == nil) || (alTail(xs) == nil)) {
		return xs
	} else {
		return xalMsortFxRuns(xalRunsFxCar(xs, nil, nil))
	}
}

// Sort job vectors descending by slot `slot` (for LPT scheduling)
// Merge two descending-sorted lists of vectors keyed by fixnum element at slot.
func xalMergeVdesc(a XalVecList, b XalVecList, slot int64, acc XalVecList) XalVecList {
	if (a == nil) {
		return xalRevAppend(acc, b)
	} else if (b == nil) {
		return xalRevAppend(acc, a)
	} else if (alAt(alHead(b), slot) > alAt(alHead(a), slot)) {
		return xalMergeVdesc(a, alTail(b), slot, alCons(alHead(b), acc))
	} else {
		return xalMergeVdesc(alTail(a), b, slot, alCons(alHead(a), acc))
	}
}

// Pairwise-merge adjacent descending-sorted vector runs by slot.
func xalMergeVdescPass(runs []XalVecList, slot int64, acc []XalVecList) []XalVecList {
	if (runs == nil) {
		return reverse(acc)
	} else if (alTail(runs) == nil) {
		return reverse(alCons(alHead(runs), acc))
	} else {
		return xalMergeVdescPass(
			alTail(alTail(runs)),
			slot,
			alCons(xalMergeVdesc(alHead(runs), alHead(alTail(runs)), slot, nil), acc),
		)
	}
}

// Extract descending natural runs of job vectors by slot for Longest-Processing-Time scheduling.
func xalRunsVdesc(xs XalVecList, slot int64, curRev XalVecList, runs []XalVecList) []XalVecList {
	if (xs == nil) {
		return reverse(func() any { if (curRev == nil) { return runs }; return alCons(reverse(curRev), runs) }())
	} else {
		x := alHead(xs)
		if ((curRev == nil) || (alAt(x, slot) <= alAt(alHead(curRev), slot))) {
			return xalRunsVdesc(alTail(xs), slot, alCons(x, curRev), runs)
		} else {
			return xalRunsVdesc(alTail(xs), slot, []any{x}, alCons(reverse(curRev), runs))
		}
	}
}

// Repeatedly merge descending vector runs until a single sorted list remains.
func xalMsortVdescRuns(runs []XalVecList, slot int64) XalVecList {
	if (runs == nil) {
		return nil
	} else if (alTail(runs) == nil) {
		return alHead(runs)
	} else {
		return xalMsortVdescRuns(xalMergeVdescPass(runs, slot, nil), slot)
	}
}

// Sort parallel compile job vectors descending by estimated cost (size) for LPT load balancing.
func xalSortVdesc(xs XalVecList, slot int64) XalVecList {
	if ((xs == nil) || (alTail(xs) == nil)) {
		return xs
	} else {
		return xalMsortVdescRuns(xalRunsVdesc(xs, slot, nil, nil), slot)
	}
}

// Path Helpers
// Scan backward from index i to find the last occurrence of byte b, or -1 if absent.
func xalRfindByte(s string, b int64, i int64) int64 {
	if (i < 0) {
		return -1
	} else if (alAt(s, i) == b) {
		return i
	} else {
		return xalRfindByte(s, b, alWrap((i - 1)))
	}
}

// Return the parent directory portion of a POSIX path.
func xalPathDirname(p string) string {
	n := alLen(p)
	idx := xalRfindByte(p, 47, alWrap((n - 1)))
	if (idx < 0) {
		return "."
	} else if (idx == 0) {
		return "/"
	} else {
		return alSub(p, 0, idx)
	}
}

// Return the final filename component of a POSIX path.
func xalPathBasename(p string) string {
	n := alLen(p)
	idx := xalRfindByte(p, 47, alWrap((n - 1)))
	if (idx < 0) {
		return p
	} else {
		return alSub(p, alWrap((idx + 1)), n)
	}
}

// Join two path components with a single slash, omitting empty or '.' prefixes.
func xalPathJoin(a string, b string) string {
	la := alLen(a)
	if ((la == 0) || alEqual(a, ".")) {
		return b
	} else if (alAt(a, alWrap((la - 1))) == 47) {
		return alCat(a, b)
	} else {
		return alCat(a, "/", b)
	}
}

// Strip the trailing '.ext' suffix from a filename when a dot appears after index 0.
func xalStripExt(name string) string {
	n := alLen(name)
	idx := xalRfindByte(name, 46, alWrap((n - 1)))
	if (idx > 0) {
		return alSub(name, 0, idx)
	} else {
		return name
	}
}

// Check whether a byte is safe for sanitized cache filenames (alphanumeric, '_', '-', '.').
func xalIsStemOk(c int64) bool {
	return (((c >= 48) && (c <= 57)) ||
		((c >= 65) && (c <= 90)) ||
		((c >= 97) && (c <= 122)) ||
		(c == 95) ||
		(c == 45) ||
		(c == 46))
}

// Collapse runs of unsafe path characters into single underscores to form a safe cache stem.
func xalSafeStemLoop(s string, i int64, n int64, inBad bool, acc XalStrList) string {
	if (i >= n) {
		return bytesConcat(reverse(acc))
	} else {
		c := alAt(s, i)
		if alTruthy(xalIsStemOk(c)) {
			return xalSafeStemLoop(s, alWrap((i + 1)), n, nil, alCons(bytesByte(c), acc))
		} else if alTruthy(inBad) {
			return xalSafeStemLoop(s, alWrap((i + 1)), n, true, acc)
		} else {
			return xalSafeStemLoop(s, alWrap((i + 1)), n, true, alCons("_", acc))
		}
	}
}

// Sanitize a source filename stem for cache artifact naming, using fallback if empty.
func xalSafeStem(raw string, fallback string) string {
	res := xalSafeStemLoop(raw, 0, alLen(raw), nil, nil)
	if (alLen(res) == 0) {
		return fallback
	} else {
		return res
	}
}

// Create each missing directory prefix along dir using sys-mkdir.
// !caps: !fs-rw
func xalMkdirPLoop(dir string, pos int64, n int64) bool {
	if (pos >= n) {
		return sysMkdir(dir)
	} else {
		sl := stringFind(dir, "/", pos)
		if (sl < 0) {
			return sysMkdir(dir)
		} else {
			if (sl > 0) {
				sysMkdir(alSub(dir, 0, sl))
			}
			return xalMkdirPLoop(dir, alWrap((sl + 1)), n)
		}
	}
}

// Ensure a directory and all its parents exist on disk.
// !caps: !fs
func xalMkdirP(dir string) bool {
	if (alEqual(dir, "") || alEqual(dir, ".") || alEqual(dir, "/")) {
		return true
	} else {
		st := sysStat(dir)
		if (alTruthy(st) && alTruthy(nth(3, st))) {
			return true
		} else {
			return xalMkdirPLoop(dir, 1, alLen(dir))
		}
	}
}

// Write bytes to a timestamped temp file beside path and atomically rename into place.
// !caps: (!io !fs)
func xalAtomicWriteTs(data string, path string, mode int64, tag string, ts string) bool {
	dir := xalPathDirname(path)
	base := xalPathBasename(path)
	tmp := xalPathJoin(dir, alCat(".tmp_", tag, "_", ts, "_", base))
	xalMkdirP(dir)
	bytesWriteFile(data, tmp, mode)
	if alTruthy(sysRename(tmp, path)) {
		return true
	} else {
		sysUnlink(tmp)
		return nil
	}
}

// Atomically write a file using the current nanosecond clock to disambiguate temp names.
// !caps: (!io !fs)
func xalAtomicWrite(data string, path string, mode int64, tag string) bool {
	return xalAtomicWriteTs(data, path, mode, tag, alStr(sysTimeNs()))
}

// Construct the domain-separated HMAC-SHA256 input binding an artifact's basename and exact bytes.
func xalMacMsg(path string, data string) string {
	base := xalPathBasename(path)
	return bytesConcat([]any{"alien-xao-cache-v1\n", alStr(alLen(base)), ":", base, "\n", data})
}

// Derive the sidecar HMAC-SHA256 tag path ('<path>.mac') for a cached artifact.
func xalMacPath(path string) string {
	return alCat(path, ".mac")
}

// sys-lstat under xa-try: the stat record, nil when the path is missing, or 'err when the probe itself traps
// (EACCES, ENOTDIR, ELOOP, ENAMETOOLONG), so native path walkers fail closed instead of dying with a raw LispError.
// !caps: (!fs-ro !try)
func xalLstatOrErr(p string) any {
	r := xaTry(
		func() any {
			return sysLstat(p)
		},
	)
	if alEq(alAt(r, 0), alSym("ok")) {
		return alAt(r, 1)
	} else {
		return alSym("err")
	}
}

// sys-stat under xa-try that reports an inaccessible path (EACCES, ENOTDIR, ELOOP) like a missing one (nil).
// !caps: (!fs-ro !try)
func xalStatQuiet(p string) any {
	r := xaTry(
		func() any {
			return sysStat(p)
		},
	)
	if alEq(alAt(r, 0), alSym("ok")) {
		return alAt(r, 1)
	} else {
		return nil
	}
}

// sys-lstat under xa-try that reports an inaccessible path like a missing one (nil).
// !caps: (!fs-ro !try)
func xalLstatQuiet(p string) any {
	r := xalLstatOrErr(p)
	if alEq(r, alSym("err")) {
		return nil
	} else {
		return r
	}
}

// sys-readlink under xa-try, returning nil when the link cannot be read.
// !caps: (!fs-ro !try)
func xalReadlinkQuiet(p string) any {
	r := xaTry(
		func() any {
			return sysReadlink(p)
		},
	)
	if alEq(alAt(r, 0), alSym("ok")) {
		return alAt(r, 1)
	} else {
		return nil
	}
}

// Read a non-directory file under xa-try, returning nil if missing or unreadable.
// !caps: (!fs-ro !try)
func xalReadRegular(path string) any {
	st := xalStatQuiet(path)
	if ((st == nil) || alTruthy(nth(3, st))) {
		return nil
	} else {
		return xalReadInput(path)
	}
}

// Return data only when mac is the 32-byte HMAC-SHA256 tag of exactly these bytes under key; else nil.
// local
func xalMacVerified(key string, path string, data any, mac any) any {
	if (alTruthy(data) &&
		alTruthy(mac) &&
		(alLen(mac) == 32) &&
		alEqual(mac, hmacSha256(key, xalMacMsg(path, data)))) {
		return data
	} else {
		return nil
	}
}

// Returns the file bytes only if a valid tag for exactly these bytes exists; else nil.
// !caps: (!fs-ro !try)
func xalReadAuthentic(key string, path string) any {
	return xalMacVerified(key, path, xalReadRegular(path), xalReadRegular(xalMacPath(path)))
}

// Verify an artifact's 32-byte HMAC-SHA256 sidecar without !try, returning its bytes or nil on mismatch.
// !caps: !fs-ro
func xalReadAuthenticNotry(key string, path string) any {
	return xalMacVerified(key, path, xalReadInputNotry(path), xalReadInputNotry(xalMacPath(path)))
}

// Return true if a cached file exists and passes HMAC-SHA256 authentication under key.
// !caps: (!fs-ro !try)
func xalAuthenticP(key string, path string) bool {
	return (!(xalReadAuthentic(key, path) == nil))
}

// Keep the authenticated object bytes for decoding after the entire plan has passed validation.
// !caps: (!fs-ro !try)
func xalReadPlanObjects(key string, paths XalStrList, acc XalStrList) (any, any) {
	if (paths == nil) {
		return reverse(acc), true
	} else {
		raw := xalReadAuthentic(key, alHead(paths))
		if (raw == nil) {
			return nil, nil
		} else {
			return xalReadPlanObjects(key, alTail(paths), alCons(raw, acc))
		}
	}
}

// Actor worker authenticating plan .xao2 object files in parallel until receiving nil shutdown (catching I/O traps cleanly).
// !caps: (!fs-ro !actors !try)
func xalPlanObjWorker(parent any, key any) any {
	cont := func() any {
		__xar_msg := alRecv() // recv-match
		if (__xar_msg == nil) {
			return nil
		}
		job := __xar_msg
		_ = job
		r := xaTry(
			func() any {
				return xalReadAuthenticNotry(key, alTail(job))
			},
		)
		raw := func() any { if alEq(alAt(r, 0), alSym("ok")) { return alAt(r, 1) }; return nil }()
		send(parent, []any{alSym("ok"), self(), alHead(job), raw})
		return true
	}()
	if alTruthy(cont) {
		return xalPlanObjWorker(parent, key)
	} else {
		return nil
	}
}

// Spawn n actor workers for parallel plan-object HMAC authentication.
// !caps: (!fs-ro !actors !try)
func xalSpawnPlanWorkers(parent any, key any, n any, acc any) any {
	if (n <= 0) {
		return acc
	} else {
		return xalSpawnPlanWorkers(
			parent,
			key,
			alWrap((n - 1)),
			alCons(spawn(xalPlanObjWorker, []any{parent, key}), acc),
		)
	}
}

// Coordinator loop feeding indexed plan object paths to workers and collecting authenticated byte buffers.
// !caps: !actors
func xalPlanPoolLoop(remJobs any, pending any, resMap any) any {
	if (pending <= 0) {
		return resMap
	} else {
		msg := func() any {
			__xar_msg := alRecv() // recv-match
			if (alIsVec(__xar_msg) && (alLen(__xar_msg) == 4) && (alAt(__xar_msg, 0) == alSym("ok")) && true && true && true) {
				wpid := alAt(__xar_msg, 1)
				_ = wpid
				idx := alAt(__xar_msg, 2)
				_ = idx
				raw := alAt(__xar_msg, 3)
				_ = raw
				return []any{wpid, idx, raw}
			}
			return nil
		}()
		wpid := alAt(msg, 0)
		idx := alAt(msg, 1)
		raw := alAt(msg, 2)
		nmap := alPut(resMap, idx, raw)
		if (remJobs == nil) {
			send(wpid, nil)
			return xalPlanPoolLoop(nil, alWrap((pending - 1)), nmap)
		} else {
			send(wpid, alHead(remJobs))
			return xalPlanPoolLoop(alTail(remJobs), pending, nmap)
		}
	}
}

// Build indexed `(idx . path)` jobs for parallel plan-object authentication.
func xalMkIdxPathJobs(paths any, idx any, acc any) any {
	if (paths == nil) {
		return reverse(acc)
	} else {
		return xalMkIdxPathJobs(alTail(paths), alWrap((idx + 1)), alCons(alCons(idx, alHead(paths)), acc))
	}
}

// Reassemble indexed plan-object byte buffers in exact order, returning `(values nil nil)` if any failed auth.
func xalCollectPlanRaws(resMap any, i any, n any, acc any) (any, any) {
	if (i >= n) {
		return reverse(acc), true
	} else {
		raw := alGet(resMap, i)
		if (raw == nil) {
			return nil, nil
		} else {
			return xalCollectPlanRaws(resMap, alWrap((i + 1)), n, alCons(raw, acc))
		}
	}
}

// Authenticate every plan object. Only dispatch actors when count and byte volume justify copying results.
// local
// !caps: (!fs-ro !actors !try)
func xalReadPlanObjectsPar(key string, paths XalStrList, workers int64, parallelWork bool) any {
	n := xalListLen(paths)
	if ((!alTruthy(parallelWork)) || (workers <= 1) || (n < 16)) {
		return xalReadPlanObjects(key, paths, nil)
	} else {
		jobs := xalMkIdxPathJobs(paths, 0, nil)
		nw := xalMin2(workers, n)
		pids := xalSpawnPlanWorkers(self(), key, nw, nil)
		rem, pend := xalDispatchInit(pids, jobs, 0)
		resMap := xalPlanPoolLoop(rem, pend, map[any]any{})
		return xalCollectPlanRaws(resMap, 0, n, nil)
	}
}

// Atomically write a cached artifact and its mode-0600 HMAC-SHA256 sidecar tag.
// !caps: (!io !fs)
func xalAtomicWriteAuthTs(key string, data string, path string, mode int64, tag string, ts string) bool {
	if alTruthy(xalAtomicWriteTs(data, path, mode, tag, ts)) {
		return xalAtomicWriteTs(
			hmacSha256(key, xalMacMsg(path, data)),
			xalMacPath(path),
			384,
			alCat(tag, "m"),
			ts,
		)
	} else {
		panic("non-exhaustive")
	}
}

// Atomically write an authenticated cache artifact and sidecar tag using a fresh timestamp.
// !caps: (!io !fs)
func xalAtomicWriteAuth(key string, data string, path string, mode int64, tag string) bool {
	return xalAtomicWriteAuthTs(key, data, path, mode, tag, alStr(sysTimeNs()))
}

// Return a POSIX shell snippet setting $me to effective UID via /proc/self/status with /usr/bin/id fallback.
func xalShMeScript() string {
	return "me=; if [ -r /proc/self/status ]; then while IFS= read -r _sl; do case $_sl in Uid:*) set -- $_sl; me=$3; break;; esac; done < /proc/self/status; fi; [ -n \"$me\" ] || me=$(/usr/bin/id -u); "
}

// Keep BSD detection and the narrowly allowed, root-owned Apple path aliases in one shell fragment.
// local
func xalBsdHostScript() string {
	return alCat("xp_bsd() { [ ! -e /proc/self ] && [ -f /System/Library/CoreServices/SystemVersion.plist ]; }; ", "os_lnk() { case $1 in /tmp|/var) ;; *) return 1;; esac; xp_bsd || return 1; [ \"$(/usr/bin/stat -f %u -- \"$1\")\" = 0 ] || return 1; case $(/usr/bin/readlink \"$1\") in \"private$1\"|\"/private$1\") ;; *) return 1;; esac; for _pv in /private \"/private$1\"; do [ -d \"$_pv\" ] && [ ! -L \"$_pv\" ] && [ \"$(/usr/bin/stat -f %u -- \"$_pv\")\" = 0 ] || return 1; done; }; ")
}

// Translate the linker's three stat formats and absolute utility paths without changing the GNU invocations.
// local
func xalBsdStatScript() string {
	return alCat("st() { _fmt=$1; shift; if ! xp_bsd; then /usr/bin/stat -c \"$_fmt\" -- \"$@\"; return; fi; case $_fmt in '%u %a') _fmt='%u @%Mp%Lp';; '%u %a %h') _fmt='%u @%Mp%Lp %l';; '%u %a %h %F') _fmt='%u @%Mp%Lp %l %HT';; *) return 1;; esac; _raw=$(LC_ALL=C /usr/bin/stat -f \"$_fmt\" -- \"$@\") || return 1; printf '%s\\n' \"$_raw\" | /usr/bin/sed -e 's/ @0*\\([0-7]\\)/ \\1/' -e 's/ Regular File$/ regular file/'; }; ", "_mkdir() { if xp_bsd; then /bin/mkdir -p -- \"$1\"; else /usr/bin/mkdir -p -- \"$1\"; fi; }; ", "_key_cat() { if xp_bsd; then /bin/cat -- \"$1\"; else /usr/bin/cat -- \"$1\"; fi; }; ", "_mktemp() { if xp_bsd; then /usr/bin/mktemp \"$@\"; elif [ $# -eq 1 ]; then /usr/bin/mktemp -- \"$1\"; else /usr/bin/mktemp -d -- \"$2\"; fi; }; ")
}

// Resolve missing paths and symlink chains on BSD while retaining GNU realpath's batched Linux path.
// local
func xalBsdRealpathScript() string {
	return alCat("_rp_one() ( _todo=$1; _cur=; _hops=0; _nl=$(printf '\\n.'); _nl=${_nl%.}; case $_todo in '') return 1;; /*) ;; *) _cwd=$(pwd -P && printf .) || return 1; _todo=${_cwd%\"$_nl.\"}/$_todo;; esac; ", "while [ -n \"$_todo\" ]; do case $_todo in *\"$_nl\"*) return 1;; esac; _s=${_todo%%/*}; case $_todo in */*) _todo=${_todo#*/};; *) _todo=;; esac; case $_s in ''|.) continue;; ..) _cur=${_cur%/*}; continue;; esac; _next=$_cur/$_s; ", "if [ -L \"$_next\" ]; then _hops=$((_hops+1)); [ \"$_hops\" -le 40 ] || return 1; _link=$(/usr/bin/readlink \"$_next\" && printf .) || return 1; _link=${_link%\"$_nl.\"}; case $_link in '') return 1;; /*) _cur=;; esac; _todo=$_link/$_todo; else _cur=$_next; fi; done; printf '%s\\n' \"${_cur:-/}\"; ); _rp_m() { if ! xp_bsd; then /usr/bin/realpath -m -- \"$@\"; return; fi; for _path do _rp_one \"$_path\" || return 1; done; }; ")
}

// Select the BSD directory-service checks only on macOS, rejecting ambiguous, nested or shared primary groups.
// local
func xalBsdPgsafeScript() string {
	return alCat("pg_bsd() ( unset IFS; set -f; g=$(/usr/bin/id -g) && gn=$(/usr/bin/id -gn) && n=$(/usr/bin/id -un) || return 1; case $gn in ''|*[!a-zA-Z0-9_.-]*) return 1;; esac; case $n in ''|*[!a-zA-Z0-9_.-]*) return 1;; esac; [ -n \"$g\" ] && [ \"$(/usr/bin/stat -f %g -- \"$1\")\" = \"$g\" ] && [ $((0$2 & 002)) -eq 0 ] || return 1; ", "record=$(/usr/bin/dscl . -read /Groups/\"$gn\") || return 1; printf '%s\\n' \"$record\" | /usr/bin/awk -v g=\"$g\" -v n=\"$n\" '/^[^[:space:]]/ { attr=$1 } /^PrimaryGroupID:/ { gids++; if (NF != 2 || $2 != g) bad=1 } /^GroupMembership:/ { members++; if (NF > 2 || (NF == 2 && $2 != n)) bad=1 } /^(GroupMembers|NestedGroups):/ { if (NF > 1) bad=1 } /^[[:space:]]/ && attr ~ /^(PrimaryGroupID|GroupMembership|GroupMembers|NestedGroups):$/ { bad=1 } END { exit (bad || gids != 1 || members > 1) }' || return 1; ", "members=$(/usr/bin/dscl /Search -read /Groups/\"$gn\" GroupMembership NestedGroups 2>&1) || return 1; printf '%s\\n' \"$members\" | /usr/bin/awk -v n=\"$n\" '$0 == \"GroupMembership:\" || $0 == \"GroupMembership: \" n || $0 == \"No such key: GroupMembership\" { m++; next } $0 == \"NestedGroups:\" || $0 == \"No such key: NestedGroups\" { nested++; next } { bad=1 } END { exit (bad || m != 1 || nested > 1) }' || return 1; ", "for node in . /Search; do for kind in Groups Users; do hits=$(/usr/bin/dscl \"$node\" -search /\"$kind\" PrimaryGroupID \"$g\" 2>&1 && printf .) || return 1; want=$gn; [ \"$kind\" = Groups ] || want=$n; ", "printf '%s\\n' \"$hits\" | /usr/bin/awk -v n=\"$want\" -v g=\"$g\" 'NR == 1 && (\"n\" $1) == (\"n\" n) && $0 ~ /^[^[:blank:]]+[[:blank:]]+PrimaryGroupID = \\($/ { next } NR == 2 && $0 ~ /^[[:blank:]]+[0-9]+$/ && (\"g\" $1) == (\"g\" g) { next } NR == 3 && $0 == \")\" { next } NR == 4 && $0 == \".\" { next } { bad=1 } END { exit (bad || NR != 4) }' || return 1; done; done; ); pg_safe() { if xp_bsd; then pg_bsd \"$@\"; else pgsafe \"$@\"; fi; }; ")
}

// Return the POSIX shell definition of chk_pfx(), which fails when any prefix of a (logical-$PWD-expanded) path is a symlink.
func xalChkPfxScript() string {
	return "chk_pfx() { p=\"$1\"; while [ \"${#p}\" -gt 1 ]; do case \"$p\" in */) p=\"${p%/}\";; *) break;; esac; done; case \"$p\" in /*) ;; *) lp=$(pwd -L 2>/dev/null) || return 1; case \"$lp\" in /) p=\"/$p\";; *) p=\"$lp/$p\";; esac ;; esac; cur=\"/\"; p=\"${p#/}\"; while [ -n \"$p\" ]; do seg=\"${p%%/*}\"; if [ \"$seg\" = \"$p\" ]; then p=\"\"; else p=\"${p#*/}\"; fi; case \"$seg\" in ''|.) continue ;; ..) if [ \"$cur\" != \"/\" ]; then cur=\"${cur%/*}\"; [ -n \"$cur\" ] || cur=\"/\"; fi; continue ;; esac; if [ \"$cur\" = \"/\" ]; then cur=\"/$seg\"; else cur=\"$cur/$seg\"; fi; if [ -L \"$cur\" ]; then os_lnk \"$cur\" || return 1; cur=\"/private$cur\"; fi; done; return 0; }; "
}

// Return the POSIX shell definitions of pgdecide() and pgsafe() (single source of truth audited by xat-pg-fixtures-script).
func xalPgsafeDefsScript() string {
	return alCat("pgdecide() { dg=$1; dgn=$2; dn=$3; dme=$4; dgr=$5; dpw=$6; gc() { case $1 in 0) return 0;; [1-9]*) case $1 in *[!0-9]*) return 1;; esac; [ ${#1} -le 10 ] && [ \"$1\" -le 4294967295 ];; *) return 1;; esac; }; gc \"$dg\" || return 1; [ -n \"$dgr\" ] && [ -n \"$dpw\" ] || return 1; nl=$(printf '\\n_'); nl=${nl%_}; cnt=0; own=0; bad=0; set -f; IFS=$nl; for l in $dgr; do case $l in ''|'#'*) continue;; esac; r=${l#*:}; r=${r#*:}; case $r in *:*) ;; *) continue;; esac; gv=${r%%:*}; gc \"$gv\" || { bad=1; continue; }; if [ \"$gv\" -eq \"$dg\" ]; then cnt=$((cnt+1)); [ \"${l%%:*}\" = \"$dgn\" ] || bad=1; mem=${r#*:}; case $mem in ''|\"$dn\") ;; *) bad=1;; esac; fi; done; for l in $dpw; do case $l in ''|'#'*) continue;; esac; r=${l#*:}; r=${r#*:}; case $r in *:*:*) ;; *) continue;; esac; pu=${r%%:*}; r=${r#*:}; gv=${r%%:*}; gc \"$gv\" || { bad=1; continue; }; if [ \"$gv\" -eq \"$dg\" ]; then if [ \"$pu\" = \"$dme\" ]; then own=1; else bad=1; fi; fi; done; unset IFS; set +f; [ \"$cnt\" -eq 1 ] && [ \"$own\" -eq 1 ] && [ \"$bad\" -eq 0 ]; }; ", "pgsafe() { g=$(/usr/bin/id -g) && gn=$(/usr/bin/id -gn) && n=$(/usr/bin/id -un) || return 1; [ -n \"$g\" ] && [ -n \"$gn\" ] && [ -n \"$n\" ] || return 1; [ \"$(/usr/bin/stat -c %g -- \"$1\")\" = \"$g\" ] || return 1; [ $((0$2 & 002)) -eq 0 ] || return 1; [ -x /usr/bin/getent ] && [ -r /etc/group ] && [ -r /etc/passwd ] || return 1; gg=$(/usr/bin/getent group) || return 1; pp=$(/usr/bin/getent passwd) || return 1; pgdecide \"$g\" \"$gn\" \"$n\" \"$me\" \"$gg\" \"$pp\" || return 1; eg=$(/usr/bin/cat /etc/group) || return 1; ep=$(/usr/bin/cat /etc/passwd) || return 1; pgdecide \"$g\" \"$gn\" \"$n\" \"$me\" \"$eg\" \"$ep\"; }; ", "")
}

// Return the POSIX shell guard validating ancestor ownership and non-world/group-writable permissions (with UPG check) using one batched stat call.
func xalCheckAncestorsScript() any {
	return alCat(xalPgsafeDefsScript(), xalBsdPgsafeScript(), "set --; parent=$directory; while :; do if [ -e \"$parent\" ]; then set -- \"$@\" \"$parent\"; fi; [ \"$parent\" != / ] || break; parent=${parent%/*}; parent=${parent:-/}; done; ", "if [ $# -gt 0 ]; then _st=$(st '%u %a' \"$@\"); _nl=$(printf '\\n_'); _nl=${_nl%_}; for _p do _ln=${_st%%\"$_nl\"*}; _st=${_st#*\"$_nl\"}; owner=${_ln%% *}; mode=${_ln#* }; [ \"$owner\" = \"$me\" ] || [ \"$owner\" = 0 ]; [ $((0$mode & 022)) -eq 0 ] || [ $((0$mode & 01000)) -ne 0 ] || pg_safe \"$_p\" \"$mode\"; done; fi; ")
}

// Return the shell script that verifies/generates the per-user 0600 XAO HMAC key outside the cache directory.
func xalCacheSecretScript() string {
	return alCat("set -eu; PATH=/usr/bin:/bin; umask 077; ", xalBsdHostScript(), xalBsdStatScript(), xalBsdRealpathScript(), xalShMeScript(), "if [ -n \"${ALIEN_XAO_KEY_FILE:-}\" ]; then kf=$ALIEN_XAO_KEY_FILE; kd=${kf%/*}; kd=${kd:-/}; else kd=${XDG_CONFIG_HOME:-${HOME:?HOME not set}/.config}/alien; kf=$kd/xao-cache.key; fi; case $kf in /*) ;; *) exit 1;; esac; while [ \"${kd%/}\" != \"$kd\" ] && [ \"$kd\" != / ]; do kd=${kd%/}; done; [ ! -L \"$kd\" ]; directory=$(_rp_m \"$kd\"); ", xalCheckAncestorsScript(), "if [ -z \"${ALIEN_XAO_KEY_FILE:-}\" ] && [ ! -d \"$directory\" ]; then _mkdir \"$directory\"; fi; kd=$directory; kf=$kd/${kf##*/}; [ -d \"$kd\" ] && [ ! -L \"$kd\" ]; ", "if [ ! -e \"$kf\" ] && [ ! -L \"$kf\" ]; then t=$(_mktemp \"$kd/.key.XXXXXX\"); head -c 32 /dev/urandom | od -An -v -tx1 | tr -d ' \\n' > \"$t\"; { mv -n -- \"$t\" \"$kf\" || true; }; rm -f -- \"$t\"; fi; [ -f \"$kf\" ] && [ ! -L \"$kf\" ]; ", "_ks=$(st '%u %a %h' \"$kd\" \"$kf\"); _nl=$(printf '\\n_'); _nl=${_nl%_}; _l1=${_ks%%\"$_nl\"*}; _l2=${_ks#*\"$_nl\"}; set -- $_l1; [ \"$1\" = \"$me\" ]; [ $((0$2 & 022)) -eq 0 ]; set -- $_l2; [ \"$1\" = \"$me\" ]; [ $((0$2 & 077)) -eq 0 ]; [ \"$3\" = 1 ]; k=$(_key_cat \"$kf\"); [ ${#k} -ge 32 ]; printf '%s\\0%s' \"$kf\" \"$k\"")
}

// Returns (values secret-or-nil key-path-or-nil err-or-nil)
// Establish or load the private per-user HMAC cache key and return both the secret and its file path.
// !caps: !exec
func xalResolveCacheSecretWithPath() (any, any, any) {
	res := sysExec([]any{"/bin/sh", "-c", xalCacheSecretScript()}, "")
	out := alHead(alTail(res))
	nul := func() any { if (alHead(res) == 0) { return bytesFindByte(out, 0, 0) }; return -1 }()
	if ((alHead(res) == 0) && (nul > 0) && (alWrap((alLen(out) - alWrap((nul + 1)))) >= 32)) {
		return alSub(out, alWrap((nul + 1)), alLen(out)), alSub(out, 0, nul), nil
	} else {
		return nil, nil, alCat("Cannot establish the private XAO cache authentication key (set ALIEN_XAO_KEY_FILE to a 0600 user-owned file in a private directory): ", xalTailStr(nth(2, res), 300))
	}
}

// Verify output ancestor permissions and create a private 0700 staging directory beside the final ELF path.
// !caps: (!fs !exec)
func xalOutputStaging(path string) (any, any) {
	dir := xalPathDirname(path)
	check := alCat("set -eu; umask 077; ", xalBsdHostScript(), xalBsdStatScript(), xalBsdRealpathScript(), "directory=$(_rp_m \"$1\"); ", xalShMeScript(), xalCheckAncestorsScript(), "[ -d \"$directory\" ] || _mkdir \"$directory\"; _mktemp -d \"$directory/.alien-xao.XXXXXXXX\"")
	res := sysExec([]any{"/bin/sh", "-c", check, "_", dir}, "")
	out := alHead(alTail(res))
	if ((!(alHead(res) == 0)) || (alLen(out) < 2)) {
		return nil, "Cannot stage XAO output under an untrusted or inaccessible directory"
	} else {
		return alSub(out, 0, alWrap((alLen(out) - 1))), nil
	}
}

// Remove an empty staging directory via /bin/rmdir (falling back to /bin/rm -rf if files remain).
// !caps: !exec
func xalRmEmptyStage(dir any) any {
	if (alTruthy(dir) && (alLen(dir) > 0)) {
		r := sysExec([]any{"/bin/rmdir", "--", dir}, "")
		if (alHead(r) == 0) {
			return nil
		} else {
			return xalRmTempDir(dir)
		}
	} else {
		return nil
	}
}

// Write the ELF64 bytes (mode 0755) into an existing trusted staging dir, rename them beside it and drop the stage.
// local
// !caps: (!fs !exec !try)
func xalPublishFromStaging(data string, path string, staging string) bool {
	file := xalPathJoin(staging, "elf")
	destination := xalPathJoin(xalPathDirname(staging), xalPathBasename(path))
	written := xaTry(
		func() any {
			return bytesWriteFile(data, file, 493)
		},
	)
	published := alAnd(alEq(alAt(written, 0), alSym("ok")), func() any { return sysRename(file, destination) })
	xalRmEmptyStage(staging)
	return published
}

// Write the linked ELF64 executable (mode 0755) into a trusted staging dir and atomically rename it into place.
// !caps: (!fs !exec !try)
func xalPublishElf(data string, path string) bool {
	staging, err := xalOutputStaging(path)
	if alTruthy(err) {
		return nil
	} else {
		return xalPublishFromStaging(data, path, staging)
	}
}

// Publish a linked ELF64 binary using preflight-verified private dir (zero forks) or pre-created staging dir.
// !caps: (!fs !exec !try)
func xalPublishElfWithStage(data any, path any, stageInfo any) any {
	if (stageInfo == nil) {
		return xalPublishElf(data, path)
	} else if alEq(alAt(stageInfo, 0), alSym("priv")) {
		odir := alAt(stageInfo, 1)
		ts := alAt(stageInfo, 2)
		base := xalPathBasename(path)
		dest := xalPathJoin(odir, base)
		tmp := xalPathJoin(odir, alCat(".tmp_elf_", ts, "_", alSub(xalHash16(base), 0, 8)))
		written := xaTry(
			func() any {
				return bytesWriteFile(data, tmp, 493)
			},
		)
		if (alEq(alAt(written, 0), alSym("ok")) && alTruthy(sysRename(tmp, dest))) {
			return true
		} else {
			sysUnlink(tmp)
			return nil
		}
	} else {
		return xalPublishFromStaging(data, path, alAt(stageInfo, 1))
	}
}

// Map a 4-bit nibble (0..15) to its lowercase hexadecimal digit string.
func xalHexCh(n int64) string {
	__xar_case_k := n
	switch __xar_case_k {
	case 0:
		return "0"
	case 1:
		return "1"
	case 2:
		return "2"
	case 3:
		return "3"
	case 4:
		return "4"
	case 5:
		return "5"
	case 6:
		return "6"
	case 7:
		return "7"
	case 8:
		return "8"
	case 9:
		return "9"
	case 10:
		return "a"
	case 11:
		return "b"
	case 12:
		return "c"
	case 13:
		return "d"
	case 14:
		return "e"
	default:
		return "f"
	}
}

// Pack one byte's two lowercase hex digits into a little-endian 16-bit word.
// local
func xalHexPairWord(b int64) int64 {
	digits := "0123456789abcdef"
	hi := alAt(digits, alShr(b, 4))
	lo := alAt(digits, (b & 15))
	return (hi | alWrap(alShl(lo, 8)))
}

// Encode pairs of digest bytes with a single string allocation per four hex digits.
// local
func xalDigestHexLoop(d string, i int64, n int64, acc XalStrList) string {
	if (i >= n) {
		return bytesConcat(reverse(acc))
	} else {
		a := xalHexPairWord(alAt(d, i))
		b := xalHexPairWord(alAt(d, alWrap((i + 1))))
		four := bytesU32((a | alWrap(alShl(b, 16))))
		return xalDigestHexLoop(d, alWrap((i + 2)), n, alCons(four, acc))
	}
}

// Compute the full 64-character lowercase SHA-256 hex digest of a byte string.
func xalHash16(s string) string {
	return xalDigestHexLoop(sha256(s), 0, 32, nil)
}

// Return the 8-hex-char prefix of a string's SHA-256 digest for compact artifact naming.
func xalHash8(s string) string {
	return xalDigestHexLoop(sha256(s), 0, 4, nil)
}

// SHA-256 over an unambiguous (u64 length-prefixed) encoding of the parts.
func xalHash16MultiLoop(xs XalStrList, acc XalStrList) string {
	if (xs == nil) {
		return xalHash16(bytesConcat(reverse(acc)))
	} else {
		return xalHash16MultiLoop(alTail(xs), alCons(alHead(xs), alCons(bytesU64(alLen(alHead(xs))), acc)))
	}
}

// Compute a length-prefixed SHA-256 content identity over a list of byte strings.
func xalHash16Multi(xs XalStrList) string {
	return xalHash16MultiLoop(xs, nil)
}

// Hash a string with SHA-256 and return its lowercase hex digest.
func xalSha256Hex(s string) string {
	return xalHash16(s)
}

// Encode a list of strings with '<len>:<bytes>\n' framing for unambiguous multi-part hashing.
func xalFramePartsLoop(xs XalStrList, acc XalStrList) string {
	if (xs == nil) {
		return bytesConcat(reverse(acc))
	} else {
		x := alHead(xs)
		return xalFramePartsLoop(
			alTail(xs),
			alCons("\n", alCons(x, alCons(":", alCons(alStr(alLen(x)), acc)))),
		)
	}
}

// Compute an unambiguous SHA-256 hex digest over framed multi-part inputs.
func xalSha256MultiHex(xs XalStrList) string {
	return xalSha256Hex(xalFramePartsLoop(xs, nil))
}

// Decode one ASCII hex digit byte to 0..15, or -1 if invalid.
func xalHexNib(c int64) int64 {
	if ((c >= 48) && (c <= 57)) {
		return alWrap((c - 48))
	} else if ((c >= 97) && (c <= 102)) {
		return alWrap((c - 87))
	} else if ((c >= 65) && (c <= 70)) {
		return alWrap((c - 55))
	} else {
		return -1
	}
}

// Decode the remaining (<8 hex chars) byte pairs at the end of a hex-encoded XAO1 section.
func xalHexDecTail(s string, i int64, end int64, acc XalStrList) (any, any) {
	if (i >= end) {
		return bytesConcat(reverse(acc)), nil
	} else {
		hi := xalHexNib(alAt(s, i))
		lo := xalHexNib(alAt(s, alWrap((i + 1))))
		if ((hi < 0) || (lo < 0)) {
			return nil, "Invalid hex digit"
		} else {
			return xalHexDecTail(s, alWrap((i + 2)), end, alCons(bytesByte((alWrap(alShl(hi, 4)) | lo)), acc))
		}
	}
}

// Fast-path decode 8 hex digits (4 bytes) per iteration into little-endian u32 chunks.
func xalHexDecU32(s string, i int64, lim int64, end int64, acc XalStrList) (any, any) {
	if (i > lim) {
		return xalHexDecTail(s, i, end, acc)
	} else {
		n0 := xalHexNib(alAt(s, i))
		n1 := xalHexNib(alAt(s, alWrap((i + 1))))
		n2 := xalHexNib(alAt(s, alWrap((i + 2))))
		n3 := xalHexNib(alAt(s, alWrap((i + 3))))
		n4 := xalHexNib(alAt(s, alWrap((i + 4))))
		n5 := xalHexNib(alAt(s, alWrap((i + 5))))
		n6 := xalHexNib(alAt(s, alWrap((i + 6))))
		n7 := xalHexNib(alAt(s, alWrap((i + 7))))
		if ((((n0 | n1) | (n2 | n3)) | ((n4 | n5) | (n6 | n7))) < 0) {
			return nil, "Invalid hex digit"
		} else {
			b0 := (alWrap(alShl(n0, 4)) | n1)
			b1 := (alWrap(alShl(n2, 4)) | n3)
			b2 := (alWrap(alShl(n4, 4)) | n5)
			b3 := (alWrap(alShl(n6, 4)) | n7)
			w := (b0 | (alWrap(alShl(b1, 8)) | (alWrap(alShl(b2, 16)) | alWrap(alShl(b3, 24)))))
			return xalHexDecU32(s, alWrap((i + 8)), lim, end, alCons(bytesU32(w), acc))
		}
	}
}

// Decode an even-length hex slice [start, end) into raw section bytes.
func xalHexDecode(s string, start int64, end int64) any {
	len_2 := alWrap((end - start))
	if (len_2 == 0) {
		return alValues("", nil)
	} else if (!((len_2 & 1) == 0)) {
		return alValues(nil, "Odd-length hex string")
	} else {
		return xalHexDecU32(s, start, alWrap((end - 8)), end, nil)
	}
}

// Tail-recursively encode raw section bytes into lowercase hexadecimal.
func xalHexEncLoop(s string, i int64, n int64, acc XalStrList) string {
	if (i >= n) {
		return bytesConcat(reverse(acc))
	} else {
		b := alAt(s, i)
		return xalHexEncLoop(
			s,
			alWrap((i + 1)),
			n,
			alCons(xalHexCh((b & 15)), alCons(xalHexCh(alShr(b, 4)), acc)),
		)
	}
}

// Encode a binary string into lowercase hexadecimal for XAO1 ASCII serialization.
func xalHexEncode(s string) string {
	return xalHexEncLoop(s, 0, alLen(s), nil)
}

// Parse unsigned decimal digits within a slice, guarding against fixnum overflow.
func xalParseIntDigits(s string, i int64, end int64, acc int64) (any, any) {
	if (i >= end) {
		return acc, true
	} else {
		c := alAt(s, i)
		if ((c >= 48) && (c <= 57)) {
			if (acc > 100000000000000) {
				return 0, nil
			} else {
				return xalParseIntDigits(s, alWrap((i + 1)), end, alWrap((alWrap((acc * 10)) + alWrap((c - 48)))))
			}
		} else {
			return 0, nil
		}
	}
}

// Parse an optional-sign decimal integer directly from a string slice without allocating substrings.
func xalParseIntSlice(s string, start int64, end int64) any {
	if (start >= end) {
		return alValues(0, nil)
	} else if (alAt(s, start) == 45) {
		if (alWrap((start + 1)) == end) {
			return alValues(0, nil)
		} else {
			v, ok := xalParseIntDigits(s, alWrap((start + 1)), end, 0)
			if alTruthy(ok) {
				return alValues(alWrap((0 - v)), true)
			} else {
				return alValues(0, nil)
			}
		}
	} else {
		return xalParseIntDigits(s, start, end, 0)
	}
}

// Check that every byte in [i, end) is an ASCII decimal digit.
func xalAllDigitsSlice(s string, i int64, end int64) bool {
	if (i >= end) {
		return true
	} else {
		c := alAt(s, i)
		if ((c >= 48) && (c <= 57)) {
			return xalAllDigitsSlice(s, alWrap((i + 1)), end)
		} else {
			panic("non-exhaustive")
		}
	}
}

// Test whether slice [start, end) syntactically represents an optional-sign decimal integer.
func xalIsIntSlice(s string, start int64, end int64) bool {
	if (start >= end) {
		return nil
	} else if (alAt(s, start) == 45) {
		return ((alWrap((start + 1)) < end) && alTruthy(xalAllDigitsSlice(s, alWrap((start + 1)), end)))
	} else {
		return xalAllDigitsSlice(s, start, end)
	}
}

// Parse unsigned decimal digits up to the signed 61-bit fixnum maximum for capability/uniqueness masks.
func xalParseU60Digits(s string, i int64, end int64, acc int64) (any, any) {
	if (i >= end) {
		return acc, true
	} else {
		c := alAt(s, i)
		if ((c >= 48) && (c <= 57)) {
			d := alWrap((c - 48))
			if ((acc > 115292150460684697) || ((acc == 115292150460684697) && (d > 5))) {
				return 0, nil
			} else {
				return xalParseU60Digits(s, alWrap((i + 1)), end, alWrap((alWrap((acc * 10)) + d)))
			}
		} else {
			return 0, nil
		}
	}
}

// Parse a non-negative 60-bit mask integer directly from a string slice.
func xalParseU60Slice(s string, start int64, end int64) (any, any) {
	if (start >= end) {
		return 0, nil
	} else {
		return xalParseU60Digits(s, start, end, 0)
	}
}

// Detect whether obj-id uses the per-unit local symbol prefix ('o..._') separating private symbols from globals.
func xalObjHasLocalPfx(objId string) bool {
	n := alLen(objId)
	return ((n >= 3) &&
		(!(alEqual(objId, "_runtime"))) &&
		(alAt(objId, 0) == 111) &&
		(alAt(objId, alWrap((n - 1))) == 95))
}

// Check whether a symbol name ends with '_body' (used to identify internal tail-entry labels).
func xalBodySuffixP(sym string) bool {
	n := alLen(sym)
	return ((n >= 5) && alTruthy(stringEqAt(sym, alWrap((n - 5)), "_body")))
}

// Every compiler-emitted public function has a corresponding closure.
// Older XAO1 compilers also emitted tail entries under xfn:*_body.
func xalBodyNameClosures(defs []XalStrIntPair, acc XalStrSet) XalStrSet {
	if (defs == nil) {
		return acc
	} else {
		sym := alHead(alHead(defs))
		return xalBodyNameClosures(
			alTail(defs),
			func() any { if (alTruthy(stringEqAt(sym, 0, "xclo:")) && alTruthy(xalBodySuffixP(sym))) { return alPut(acc, sym, true) }; return acc }(),
		)
	}
}

// Test whether a symbol belongs exclusively to this object unit via its obj-id prefix.
func xalIsPrivateSym(sym string, objId string, hasPfx bool) bool {
	return (alTruthy(hasPfx) && alTruthy(stringEqAt(sym, 0, objId)))
}

// Identify unit-private .text labels (xbody:* and unexported xfn:*_body tail entries).
func xalIsPrivateTextSym(sym string, bodyClosures XalStrSet) bool {
	return (alTruthy(stringEqAt(sym, 0, "xbody:")) ||
		(alTruthy(stringEqAt(sym, 0, "xfn:")) &&
			alTruthy(xalBodySuffixP(sym)) &&
			(!(alHas(bodyClosures, alCat("xclo:", xalSliceOpt(sym, 4, alLen(sym))))))))
}

// Split defs into (global-defs-bin, updated-loc-map) where loc-map[sym] = 0x80000000 | (sec<<29) | off
func xalSplitDefsLoop(defs []XalStrIntPair, objId string, hasPfx bool, sec int64, secLen int64, locMap XalIntMap, bodyClosures any, gacc XalStrList) []any {
	if (defs == nil) {
		return []any{
			func() any { if (gacc == nil) { return "" }; return bytesConcat(reverse(gacc)) }(),
			locMap,
		}
	} else {
		d := alHead(defs)
		sym := alHead(d)
		off := alTail(d)
		if ((off < 0) ||
			(off > secLen) ||
			(off >= 536870912) ||
			(((sec == 1) || (sec == 2)) && (secLen == 0))) {
			panic(alCat("Object ", objId, ": def ", sym, " offset ", alStr(off), " out of range"))
		} else if (alTruthy(xalIsPrivateSym(sym, objId, hasPfx)) ||
			((sec == 0) && alTruthy(xalIsPrivateTextSym(sym, bodyClosures)))) {
			code := (2147483648 | (alWrap(alShl(sec, 29)) | off))
			return xalSplitDefsLoop(
				alTail(defs),
				objId,
				hasPfx,
				sec,
				secLen,
				alPut(locMap, sym, code),
				bodyClosures,
				gacc,
			)
		} else {
			return xalSplitDefsLoop(
				alTail(defs),
				objId,
				hasPfx,
				sec,
				secLen,
				locMap,
				bodyClosures,
				alCons(sym, alCons(bytesU32(alLen(sym)), alCons(bytesU32(off), gacc))),
			)
		}
	}
}

// Partition section definitions into packed global defs binary and a local target-code map.
func xalSplitDefs(defs []XalStrIntPair, objId string, hasPfx bool, sec int64, secLen int64, locMap XalIntMap, bodyClosures any) (any, any) {
	r := xalSplitDefsLoop(defs, objId, hasPfx, sec, secLen, locMap, bodyClosures, nil)
	return alAt(r, 0), alAt(r, 1)
}

// Split cdata defs into (other-global-defs-bin, xclo-defs-bin, updated-loc-map, local-xclo-map)
func xalSplitCdataDefsLoop(defs []XalStrIntPair, objId string, hasPfx bool, clen int64, locMap XalIntMap, xcloMap XalIntMap, gacc XalStrList, xacc XalStrList) []any {
	if (defs == nil) {
		return []any{
			func() any { if (gacc == nil) { return "" }; return bytesConcat(reverse(gacc)) }(),
			func() any { if (xacc == nil) { return "" }; return bytesConcat(reverse(xacc)) }(),
			locMap,
			xcloMap,
		}
	} else {
		d := alHead(defs)
		sym := alHead(d)
		off := alTail(d)
		if ((off < 0) || (off > clen) || (off >= 536870912) || (clen == 0)) {
			panic(alCat("Object ", objId, ": CDATA_DEF ", sym, " offset ", alStr(off), " out of range"))
		} else if alTruthy(xalIsPrivateSym(sym, objId, hasPfx)) {
			code := (2147483648 | (1610612736 | off))
			return xalSplitCdataDefsLoop(
				alTail(defs),
				objId,
				hasPfx,
				clen,
				alPut(locMap, sym, code),
				xcloMap,
				gacc,
				xacc,
			)
		} else if ((alLen(sym) >= 5) && alTruthy(stringEqAt(sym, 0, "xclo:"))) {
			return xalSplitCdataDefsLoop(
				alTail(defs),
				objId,
				hasPfx,
				clen,
				locMap,
				alPut(xcloMap, sym, off),
				gacc,
				alCons(sym, alCons(bytesU32(alLen(sym)), alCons(bytesU32(off), xacc))),
			)
		} else {
			return xalSplitCdataDefsLoop(
				alTail(defs),
				objId,
				hasPfx,
				clen,
				locMap,
				xcloMap,
				alCons(sym, alCons(bytesU32(alLen(sym)), alCons(bytesU32(off), gacc))),
				xacc,
			)
		}
	}
}

// Partition .cdata defs into global defs, deferred xclo:* closure defs, and unit-local offset maps.
func xalSplitCdataDefs(defs []XalStrIntPair, meta []any, locMap XalIntMap) (any, any, any, any) {
	r := xalSplitCdataDefsLoop(
		defs,
		alAt(meta, 0),
		alAt(meta, 1),
		alAt(meta, 2),
		locMap,
		map[any]any{},
		nil,
		nil,
	)
	return alAt(r, 0), alAt(r, 1), alAt(r, 2), alAt(r, 3)
}

// Resolve relocations against local target codes or intern external symbol names into dense indices.
func xalInternRelsLoop(rels []XalIntStrPair, locMap XalIntMap, smap XalIntMap, srev XalStrList, cnt int64, out []XalIntPair) []any {
	if (rels == nil) {
		return []any{reverse(out), smap, srev, cnt}
	} else {
		r := alHead(rels)
		off := alHead(r)
		sym := alTail(r)
		lv := alGet(locMap, sym)
		if alTruthy(lv) {
			return xalInternRelsLoop(alTail(rels), locMap, smap, srev, cnt, alCons(alCons(off, lv), out))
		} else {
			sv := alGet(smap, sym)
			if alTruthy(sv) {
				return xalInternRelsLoop(alTail(rels), locMap, smap, srev, cnt, alCons(alCons(off, sv), out))
			} else {
				return xalInternRelsLoop(
					alTail(rels),
					locMap,
					alPut(smap, sym, cnt),
					alCons(sym, srev),
					alWrap((cnt + 1)),
					alCons(alCons(off, cnt), out),
				)
			}
		}
	}
}

// Intern a section's relocations into local target codes and external symbol table indices.
func xalInternRels(rels []XalIntStrPair, locMap XalIntMap, smap XalIntMap, srev XalStrList, cnt int64) (any, any, any, any) {
	r := xalInternRelsLoop(rels, locMap, smap, srev, cnt, nil)
	return alAt(r, 0), alAt(r, 1), alAt(r, 2), alAt(r, 3)
}

// Serialize sorted (offset . target_code) relocation pairs into packed 8-byte binary records.
func xalPackRelPairsLoop(rps []XalIntPair, acc XalStrList) string {
	if (rps == nil) {
		return bytesConcat(reverse(acc))
	} else {
		p := alHead(rps)
		return xalPackRelPairsLoop(alTail(rps), alCons(bytesU32(alTail(p)), alCons(bytesU32(alHead(p)), acc)))
	}
}

// Sort x86-64 relocations by offset and pack them into the XAO7 binary relocation table.
func xalPackRelPairs(rps []XalIntPair) string {
	if (rps == nil) {
		return ""
	} else {
		return xalPackRelPairsLoop(xalSortByCarFx(rps), nil)
	}
}

// Pair each AArch64 relocation with its low 29-bit byte offset so sorting ignores the 3-bit kind tag.
func xalTagOff29[V any](rps []struct{ Head int64; Tail V }, acc []struct{ Head int64; Tail struct{ Head int64; Tail V } }) []struct{ Head int64; Tail struct{ Head int64; Tail V } } {
	if (rps == nil) {
		return reverse(acc)
	} else {
		p := alHead(rps)
		return xalTagOff29(alTail(rps), alCons(alCons((alHead(p) & 536870911), p), acc))
	}
}

// Strip temporary 29-bit sort keys after ordering AArch64 relocations by byte offset.
func xalUntagRelPairs[V any](tagged []struct{ Head int64; Tail V }, acc []V) []V {
	if (tagged == nil) {
		return reverse(acc)
	} else {
		return xalUntagRelPairs(alTail(tagged), alCons(alTail(alHead(tagged)), acc))
	}
}

// Sort AArch64 relocations by low-29-bit offset and pack them into the XAO7 relocation table.
func xalPackRelPairsA64(rps []XalIntPair) string {
	if (rps == nil) {
		return ""
	} else {
		return xalPackRelPairsLoop(xalUntagRelPairs(xalSortByCarFx(xalTagOff29(rps, nil)), nil), nil)
	}
}

// Serialize interned external symbol names into u32-length-prefixed binary records.
func xalPackSymsLoop(syms XalStrList, acc XalStrList) string {
	if (syms == nil) {
		return bytesConcat(reverse(acc))
	} else {
		s := alHead(syms)
		return xalPackSymsLoop(alTail(syms), alCons(s, alCons(bytesU32(alLen(s)), acc)))
	}
}

// Parse an '@cdata+<off>' reference into a validated .cdata byte offset (or nil if sym is not an @cdata+ token).
func xalParseCdataRef(sym string, clen int64, need int64) any {
	if ((alLen(sym) >= 7) && alTruthy(stringEqAt(sym, 0, "@cdata+"))) {
		off, ok := xalParseIntSlice(sym, 7, alLen(sym))
		if (alTruthy(ok) && (off >= 0) && (alWrap((off + need)) <= clen)) {
			return off
		} else {
			panic(alCat("Malformed @cdata offset: ", sym))
		}
	} else {
		return nil
	}
}

// Pack EXPORT entries, replacing local xclo/cstr symbols (and @cdata+<off> refs) with validated direct .cdata offsets.
func xalPackExportsLoop(exps XalVecList, locMap XalIntMap, xcloMap XalIntMap, clen int64, acc XalStrList) string {
	if (exps == nil) {
		return bytesConcat(reverse(acc))
	} else {
		e := alHead(exps)
		fn := alAt(e, 0)
		clo := alAt(e, 1)
		cstr := alAt(e, 2)
		ar := alAt(e, 3)
		a0 := alCons(fn, alCons(bytesU32(alLen(fn)), acc))
		xoff0 := xalParseCdataRef(clo, clen, 16)
		xoff := func() any { if (xoff0 == nil) { return alGet(xcloMap, clo) }; return xoff0 }()
		a1 := func() any {
			if (xoff == nil) {
				return alCons(clo, alCons(bytesU32(alLen(clo)), alCons(bytesU32(4294967295), a0)))
			} else if ((xoff >= 0) && (alWrap((xoff + 16)) <= clen)) {
				return alCons(bytesU32(xoff), a0)
			} else {
				panic(alCat("Malformed EXPORT local closure offset: ", clo))
			}
		}()
		coff0 := xalParseCdataRef(cstr, clen, 8)
		lv := func() any { if (coff0 == nil) { return alGet(locMap, cstr) }; return nil }()
		if (!(coff0 == nil)) {
			return xalPackExportsLoop(
				alTail(exps),
				locMap,
				xcloMap,
				clen,
				alCons(bytesU32(ar), alCons(bytesU32(coff0), a1)),
			)
		} else if (alTruthy(lv) && ((alShr(lv, 29) & 3) == 3)) {
			coff := (lv & 536870911)
			if ((coff >= 0) && (alWrap((coff + 8)) <= clen)) {
				return xalPackExportsLoop(
					alTail(exps),
					locMap,
					xcloMap,
					clen,
					alCons(bytesU32(ar), alCons(bytesU32(coff), a1)),
				)
			} else {
				panic(alCat("Malformed EXPORT local cstring offset: ", cstr))
			}
		} else {
			return xalPackExportsLoop(
				alTail(exps),
				locMap,
				xcloMap,
				clen,
				alCons(bytesU32(ar), alCons(cstr, alCons(bytesU32(alLen(cstr)), alCons(bytesU32(4294967295), a1)))),
			)
		}
	}
}

// Check whether a .text definition list defines '_start', identifying the runtime object.
func xalHasStartDef(defs []XalStrIntPair) bool {
	if (defs == nil) {
		return nil
	} else if alEqual(caar(defs), "_start") {
		return true
	} else {
		return xalHasStartDef(alTail(defs))
	}
}

// Serialize a sorted string->u64 map into packed binary [u32 slen, name, u64 val] entries.
func xalPackU64MapLoop(keys XalStrList, mp XalIntMap, acc XalStrList) string {
	if (keys == nil) {
		if (acc == nil) {
			return ""
		} else {
			return bytesConcat(reverse(acc))
		}
	} else {
		k := alHead(keys)
		return xalPackU64MapLoop(
			alTail(keys),
			mp,
			alCons(bytesU64(alMapGetOr(mp, k, 0)), alCons(k, alCons(bytesU32(alLen(k)), acc))),
		)
	}
}

// Deterministically pack a uniqueness or capability bitmask map into canonical XAO7 binary form.
func xalPackU64Map(mp XalIntMap) string {
	keys := mapKeys(mp)
	if (keys == nil) {
		return ""
	} else {
		return xalPackU64MapLoop(xalSortStrList(keys), mp, nil)
	}
}

// Tail-recursively unpack [u32 slen, name, u64 val] entries into a HAMT map.
func xalUnpackU64MapLoop(bin string, pos int64, n int64, mp XalIntMap) XalIntMap {
	if (pos >= n) {
		return mp
	} else {
		nm, p1 := xalReadStrAt(bin, pos)
		val := xalReadU64At(bin, p1)
		return xalUnpackU64MapLoop(bin, alWrap((p1 + 8)), n, alPut(mp, nm, val))
	}
}

// Unpack a binary uniqueness or capability bitmask table from an XAO7 object.
func xalUnpackU64Map(bin string) XalIntMap {
	if (alLen(bin) == 0) {
		return map[any]any{}
	} else {
		return xalUnpackU64MapLoop(bin, 0, alLen(bin), map[any]any{})
	}
}

// Build a lookup map from every .cdata label to its local byte offset for compact XAO7 BTBL packing.
func xalBuildCdataOffMap(defs []XalStrIntPair, mp XalIntMap) XalIntMap {
	if (defs == nil) {
		return mp
	} else {
		d := alHead(defs)
		return xalBuildCdataOffMap(alTail(defs), alPut(mp, alHead(d), alTail(d)))
	}
}

// Pack one BTBL closure or cstring field as a direct .cdata u32 offset (rejecting out-of-bounds local defs) or external symbol name.
func xalPackBtblField(sym string, cmap XalIntMap, clen int64, need int64, acc XalStrList) XalStrList {
	if ((alLen(sym) >= 7) && alTruthy(stringEqAt(sym, 0, "@cdata+"))) {
		off, ok := xalParseIntSlice(sym, 7, alLen(sym))
		if (alTruthy(ok) && (off >= 0) && (alWrap((off + need)) <= clen)) {
			return alCons(bytesU32(off), acc)
		} else {
			panic(alCat("Malformed BTBL @cdata offset: ", sym))
		}
	} else {
		off := alGet(cmap, sym)
		if (!(off == nil)) {
			if ((off >= 0) && (alWrap((off + need)) <= clen)) {
				return alCons(bytesU32(off), acc)
			} else {
				panic(alCat("Malformed BTBL local .cdata offset: ", sym))
			}
		} else {
			return alCons(sym, alCons(bytesU32(alLen(sym)), alCons(bytesU32(4294967295), acc)))
		}
	}
}

// Pack BTBL (clo . cstr) pairs into compact XAO7 binary records.
func xalPackBtblLoop(btbl []XalStrPair, cmap XalIntMap, clen int64, acc XalStrList) string {
	if (btbl == nil) {
		if (acc == nil) {
			return ""
		} else {
			return bytesConcat(reverse(acc))
		}
	} else {
		e := alHead(btbl)
		__th_1 := acc
		__th_2 := xalPackBtblField(alHead(e), cmap, clen, 16, __th_1)
		__th_3 := xalPackBtblField(alTail(e), cmap, clen, 1, __th_2)
		return xalPackBtblLoop(alTail(btbl), cmap, clen, __th_3)
	}
}

// Assemble the 25-slot packed XaoObject vector from raw parsed sections, pre-resolving local relocs, exports, and BTBL.
func xalBuildObjFull(objId string, initSym any, isRt bool, textB string, textDefs []XalStrIntPair, textRel32 []XalIntStrPair, gdataB string, gdataDefs []XalStrIntPair, mdataB string, mdataDefs []XalStrIntPair, cdataB string, cdataDefs []XalStrIntPair, cdataRel64 []XalIntStrPair, exports XalVecList, isA64 bool, btbl []XalStrPair, userTextEnd any) []any {
	rt := alOr(
		isRt,
		func() any {
			return alOr(
				alEqual(objId, "_runtime"),
				func() any {
					return alOr(
						alEqual(objId, "rt"),
						func() any {
							return alOr(alEqual(objId, "runtime"), func() any { return xalHasStartDef(textDefs) })
						},
					)
				},
			)
		},
	)
	hasPfx := alAnd((!alTruthy(rt)), func() any { return xalObjHasLocalPfx(objId) })
	clen := alLen(cdataB)
	cmap := func() any { if (btbl == nil) { return map[any]any{} }; return xalBuildCdataOffMap(cdataDefs, map[any]any{}) }()
	return xalBinds(
		(tdBin(lm1)(
			xalSplitDefs(
				textDefs,
				objId,
				hasPfx,
				0,
				alLen(textB),
				map[any]any{},
				xalBodyNameClosures(cdataDefs, map[any]any{}),
			),
		))(
			gdBin(lm2)(xalSplitDefs(gdataDefs, objId, hasPfx, 1, alLen(gdataB), lm1, nil)),
			mdBin(lm3)(xalSplitDefs(mdataDefs, objId, hasPfx, 2, alLen(mdataB), lm2, nil)),
			(cdBin(xcBin, lm4, xcloMap))(xalSplitCdataDefs(cdataDefs, []any{objId, hasPfx, clen}, lm3)),
			(trIdx(smap1, srev1, cnt1))(xalInternRels(textRel32, lm4, map[any]any{}, nil, 0)),
			(crIdx(_smap2, srev2, _cnt2))(xalInternRels(cdataRel64, lm4, smap1, srev1, cnt1)),
		),
		[]any{
			objId,
			initSym,
			rt,
			textB,
			gdataB,
			mdataB,
			cdataB,
			tdBin,
			gdBin,
			mdBin,
			cdBin,
			func() any { if alTruthy(isA64) { return xalPackRelPairsA64(trIdx) }; return xalPackRelPairs(trIdx) }(),
			xalPackRelPairs(crIdx),
			func() any { if (srev2 == nil) { return "" }; return xalPackSymsLoop(reverse(srev2), nil) }(),
			func() any { if (exports == nil) { return "" }; return xalPackExportsLoop(exports, lm4, xcloMap, clen, nil) }(),
			xcBin,
			"",
			"",
			"",
			"",
			nil,
			nil,
			func() any { if alTruthy(isA64) { return true }; return nil }(),
			func() any { if (btbl == nil) { return "" }; return xalPackBtblLoop(btbl, cmap, clen, nil) }(),
			userTextEnd,
		},
	)
}

// Assemble a 25-slot packed XaoObject vector with no BTBL or user-text-end metadata.
func xalBuildObjArch(objId string, initSym any, isRt bool, textB string, textDefs []XalStrIntPair, textRel32 []XalIntStrPair, gdataB string, gdataDefs []XalStrIntPair, mdataB string, mdataDefs []XalStrIntPair, cdataB string, cdataDefs []XalStrIntPair, cdataRel64 []XalIntStrPair, exports XalVecList, isA64 bool) []any {
	return xalBuildObjFull(
		objId,
		initSym,
		isRt,
		textB,
		textDefs,
		textRel32,
		gdataB,
		gdataDefs,
		mdataB,
		mdataDefs,
		cdataB,
		cdataDefs,
		cdataRel64,
		exports,
		isA64,
		nil,
		nil,
	)
}

// Assemble an x86-64 XaoObject vector from raw parsed XAO1 sections.
func xalBuildObj(objId string, initSym any, isRt bool, textB string, textDefs []XalStrIntPair, textRel32 []XalIntStrPair, gdataB string, gdataDefs []XalStrIntPair, mdataB string, mdataDefs []XalStrIntPair, cdataB string, cdataDefs []XalStrIntPair, cdataRel64 []XalIntStrPair, exports XalVecList) []any {
	return xalBuildObjFull(
		objId,
		initSym,
		isRt,
		textB,
		textDefs,
		textRel32,
		gdataB,
		gdataDefs,
		mdataB,
		mdataDefs,
		cdataB,
		cdataDefs,
		cdataRel64,
		exports,
		nil,
		nil,
		nil,
	)
}

// XAO7 wire section names in header order (the section bytes follow the 92-byte header in the same order).
// local
func xalXao7SecNames() XalStrList {
	return []any{
		"obj_id",
		"init_sym",
		"text",
		"gdata",
		"mdata",
		"cdata",
		"text_defs",
		"gdata_defs",
		"mdata_defs",
		"cdata_defs",
		"text_rel32",
		"cdata_rel64",
		"rel_syms",
		"exports",
		"xclo_defs",
		"uexp",
		"uchk",
		"cexp",
		"cchk",
		"btbl",
	}
}

// Collect slots [i, end) of v in order in front of tail.
// local
func xalVecSlots(v []any, i int64, end int64, tail any) []any {
	if (i >= end) {
		return tail
	} else {
		return xalVecSlots(v, i, alWrap((end - 1)), alCons(alAt(v, alWrap((end - 1))), tail))
	}
}

// Prepend the u32 length word of every section (in reverse order) to acc.
// local
func xalU32LensRev(xs XalStrList, acc XalStrList) XalStrList {
	if (xs == nil) {
		return acc
	} else {
		return xalU32LensRev(alTail(xs), alCons(bytesU32(alLen(alHead(xs))), acc))
	}
}

// XAO2 (wire magic "XAO7" with pre-resolved local relocs, local export clo/cstr offsets, lazy xclo defs, !unique & effect cap tables, arch flag, BTBL & user_text_end)
func xalEncodeXao2(obj []any) string {
	initSym := alAt(obj, 1)
	isA64 := alVecGetOr(obj, 22, nil)
	flags := (func() any { if alTruthy(alAt(obj, 2)) { return 1 }; return 0 }() | (func() any { if alTruthy(initSym) { return 2 }; return 0 }() | (func() any { if alTruthy(alAt(obj, 20)) { return 4 }; return 0 }() | (func() any { if alTruthy(alAt(obj, 21)) { return 8 }; return 0 }() | func() any { if alTruthy(isA64) { return 16 }; return 0 }()))))
	secs := alCons(alAt(obj, 0), alCons(alOr(initSym, func() any { return "" }), xalVecSlots(obj, 3, 20, []any{xalObjBtbl(obj)})))
	ute := func() any { if (alLen(obj) > 24) { return alAt(obj, 24) }; return nil }()
	uteU32 := func() any { if (ute == nil) { return 4294967295 }; return ute }()
	return bytesConcat(alCons("XAO7", alCons(bytesU32(flags), xalRevAppend(xalU32LensRev(secs, nil), alCons(bytesU32(uteU32), secs)))))
}

// Return the next packed BTBL field offset, or -1 for truncated or out-of-bounds data.
func xalBtblFieldEnd(bin string, pos int64, n int64, clen int64, need int64) int64 {
	p1 := alWrap((pos + 4))
	if (p1 > n) {
		return -1
	} else {
		off := bytesU32At(bin, pos)
		if (off == 4294967295) {
			p2 := alWrap((p1 + 4))
			if (p2 > n) {
				return -1
			} else {
				end := alWrap((p2 + bytesU32At(bin, p1)))
				if (end <= n) {
					return end
				} else {
					return -1
				}
			}
		} else if (alWrap((off + need)) <= clen) {
			return p1
		} else {
			return -1
		}
	}
}

// Validate packed BTBL framing and local .cdata bounds before exposing an XAO7 payload.
func xalValidateBtblBin(bin string, pos int64, n int64, clen int64) bool {
	if (pos == n) {
		return true
	} else if (alWrap((pos + 8)) > n) {
		return nil
	} else {
		clo := bytesU32At(bin, pos)
		name := bytesU32At(bin, alWrap((pos + 4)))
		if ((!(clo == 4294967295)) && (!(name == 4294967295))) {
			return ((alWrap((clo + 16)) <= clen) &&
				(name < clen) &&
				alTruthy(xalValidateBtblBin(bin, alWrap((pos + 8)), n, clen)))
		} else {
			p1 := xalBtblFieldEnd(bin, pos, n, clen, 16)
			if (p1 < 0) {
				return nil
			} else {
				p2 := xalBtblFieldEnd(bin, p1, n, clen, 1)
				return ((p2 >= 0) && alTruthy(xalValidateBtblBin(bin, p2, n, clen)))
			}
		}
	}
}

// Accept only CAP_CHECKED masks built from defined capability bits (0..9 = 1023) plus optional verified
// effect-poly closure bit 16, which is meaningless without a non-zero capability mask. BigInt-safe range
// guards run first so a forged 64-bit word can never reach `fxand`.
func xalCchkMaskValidP(v any) bool {
	return ((v >= 0) && (v <= 131071) && ((v & 66559) == v) && (((v & 65536) == 0) || ((v & 1023) > 0)))
}

// Walk a packed CAP_CHECKED section ([u32 slen, name, u64 cmask]*) rejecting bad framing, a non-zero mask
// high word, and any mask bit the linker never validated, so a stale or forged .xao2 cannot smuggle one in.
func xalValidateCchkBin(bin string, pos int64, end int64) bool {
	if (pos >= end) {
		return (pos == end)
	} else if (alWrap((pos + 4)) > end) {
		return nil
	} else {
		slen := bytesU32At(bin, pos)
		if ((slen > 268435456) || (slen > alWrap((end - alWrap((pos + 4)))))) {
			return nil
		} else {
			vpos := alWrap((alWrap((pos + 4)) + slen))
			npos := alWrap((vpos + 8))
			if (npos > end) {
				return nil
			} else {
				return ((bytesU32At(bin, alWrap((vpos + 4))) == 0) &&
					alTruthy(xalCchkMaskValidP(bytesU32At(bin, vpos))) &&
					alTruthy(xalValidateCchkBin(bin, npos, end)))
			}
		}
	}
}

// Bound-check each u32 section length of the XAO7 header from hpos, returning the 21 section start offsets
// p0..p20 (p20 is the end of the last section) as a vector.
// local
func xalXao7Bounds(raw string, names XalStrList, hpos int64, pos int64, acc XalIntList) []any {
	if (names == nil) {
		return alApply(vec, reverse(alCons(pos, acc)))
	} else {
		return xalXao7Bounds(
			raw,
			alTail(names),
			alWrap((hpos + 4)),
			alWrap((pos + xalCheckSecLen(bytesU32At(raw, hpos), alHead(names)))),
			alCons(pos, acc),
		)
	}
}

// Slice XAO7 sections [i, end) out of raw by their start offsets pv, in order, in front of tail.
// local
func xalXao7Slices(raw string, pv []any, i int64, end int64, tail any) []any {
	if (i >= end) {
		return tail
	} else {
		return xalXao7Slices(
			raw,
			pv,
			i,
			alWrap((end - 1)),
			alCons(xalSliceOpt(raw, alAt(pv, alWrap((end - 1))), alAt(pv, end)), tail),
		)
	}
}

// Validate XAO7 magic, section lengths, user_text_end, and alignment, and slice a cached binary into a 25-slot XaoObject.
func xalDecodeXao2(raw string) any {
	n := alLen(raw)
	if ((n < 92) || (!(alTruthy(stringEqAt(raw, 0, "XAO7"))))) {
		panic("Invalid XAO7 magic or truncated header")
	} else {
		flags := bytesU32At(raw, 4)
		isA64 := (!((flags & 16) == 0))
		pv := xalXao7Bounds(raw, xalXao7SecNames(), 8, 92, nil)
		lId := alWrap((alAt(pv, 1) - alAt(pv, 0)))
		lTb := alWrap((alAt(pv, 3) - alAt(pv, 2)))
		lCb := alWrap((alAt(pv, 6) - alAt(pv, 5)))
		lTr := alWrap((alAt(pv, 11) - alAt(pv, 10)))
		lCr := alWrap((alAt(pv, 12) - alAt(pv, 11)))
		uteRaw := bytesU32At(raw, 88)
		ute := func() any { if (uteRaw == 4294967295) { return nil }; return uteRaw }()
		if (!((flags & -32) == 0)) {
			panic("Malformed XAO7 flags")
		} else if (lId == 0) {
			panic("Malformed XAO7 empty obj_id")
		} else if (alTruthy(isA64) && (!((lTb & 3) == 0))) {
			panic("Malformed XAO7 AArch64 .text length (not a multiple of 4)")
		} else if ((!((lTr & 7) == 0)) || (!((lCr & 7) == 0))) {
			panic("Malformed XAO7 relocation table length")
		} else if (!(alAt(pv, 20) == n)) {
			panic("Corrupted XAO7 payload length mismatch")
		} else if ((!(ute == nil)) && ((ute < 0) || (ute > lTb) || (alTruthy(isA64) && (!((ute & 3) == 0))))) {
			panic("Malformed XAO7 user_text_end")
		} else if (!(alTruthy(xalValidateCchkBin(raw, alAt(pv, 18), alAt(pv, 19))))) {
			panic("Malformed XAO7 cchk section")
		} else if (!(alTruthy(xalValidateBtblBin(raw, alAt(pv, 19), alAt(pv, 20), lCb)))) {
			panic("Malformed XAO7 btbl section")
		} else {
			return alValues(alApply(vec, alCons(xalSliceOpt(raw, alAt(pv, 0), alAt(pv, 1)), alCons(func() any { if ((flags & 2) == 0) { return nil }; return xalSliceOpt(raw, alAt(pv, 1), alAt(pv, 2)) }(), alCons((!((flags & 1) == 0)), xalXao7Slices(
				raw,
				pv,
				2,
				19,
				[]any{
					(!((flags & 4) == 0)),
					(!((flags & 8) == 0)),
					isA64,
					xalSliceOpt(raw, alAt(pv, 19), alAt(pv, 20)),
					ute,
				},
			))))), nil)
		}
	}
}

// Decode an XAO7 binary payload, converting decoder errors into `(values nil err)` instead of raising.
// !caps: !try
func xalDecodeXao2Safe(raw string) (any, any) {
	r := xaTry(
		func() any {
			o, e := xalDecodeXao2(raw)
			return alCons(o, e)
		},
	)
	if alEq(alAt(r, 0), alSym("ok")) {
		return alHead(alAt(r, 1)), alTail(alAt(r, 1))
	} else {
		return nil, alStr(alAt(r, 1))
	}
}

// Authenticate a cached .xao2 file via HMAC-SHA256 and decode its XAO7 payload.
// !caps: (!fs-ro !try)
func xalLoadXao2File(key string, path string) (any, any) {
	raw := xalReadAuthentic(key, path)
	if (raw == nil) {
		return nil, alCat("Missing or unauthenticated XAO2 cache file: ", path)
	} else {
		return xalDecodeXao2Safe(raw)
	}
}

// XAO1 ASCII Serializer (canonical format matching xa_xao_builder)
// Unpack length-prefixed external relocation symbol strings into a 2-level 256-way vector.
func xalUnpackSymsV256Loop(bin string, pos int64, n int64, acc XalStrList) XalStrV256 {
	if (pos >= n) {
		return xalListToV256(reverse(acc))
	} else {
		s, npos := xalReadStrAt(bin, pos)
		return xalUnpackSymsV256Loop(bin, npos, n, alCons(s, acc))
	}
}

// Build an O(1) 256-way symbol lookup vector from an XAO7 object's rel-syms binary.
func xalUnpackSymsV256(bin string) XalStrV256 {
	return xalUnpackSymsV256Loop(bin, 0, alLen(bin), nil)
}

// XAO1 name escaping (see xa-xao-esc in src/xa_comp_mod.aln): \\ \s \t \n \r for backslash/space/TAB/LF/CR, \e for "".
// Map a special byte (backslash, space, tab, LF, CR) to its XAO1 ASCII escape sequence.
func xalEscRep(c int64) any {
	if (c == 92) {
		return "\\\\"
	} else if (c == 32) {
		return "\\s"
	} else if (c == 9) {
		return "\\t"
	} else if (c == 10) {
		return "\\n"
	} else if (c == 13) {
		return "\\r"
	} else {
		return nil
	}
}

// Tail-recursively escape special characters in a symbol name for XAO1 ASCII serialization.
func xalEscLoop(s string, i int64, n int64, start int64, acc XalStrList) string {
	if (i >= n) {
		return bytesConcat(reverse(alCons(alSub(s, start, n), acc)))
	} else {
		r := xalEscRep(alAt(s, i))
		if (r == nil) {
			return xalEscLoop(s, alWrap((i + 1)), n, start, acc)
		} else {
			return xalEscLoop(s, alWrap((i + 1)), n, alWrap((i + 1)), alCons(r, alCons(alSub(s, start, i), acc)))
		}
	}
}

// Escape an arbitrary symbol name into a single whitespace-free XAO1 ASCII token (empty -> \e).
func xalEsc(s string) string {
	if (alLen(s) == 0) {
		return "\\e"
	} else {
		return xalEscLoop(s, 0, alLen(s), 0, nil)
	}
}

// Reverse of xal-esc on text[a,b): returns the name, or nil when the token holds a malformed escape.
func xalUnescLoop(s string, i int64, b int64, start int64, acc XalStrList) any {
	if (i >= b) {
		return bytesConcat(reverse(alCons(alSub(s, start, b), acc)))
	} else if (!(alAt(s, i) == 92)) {
		return xalUnescLoop(s, alWrap((i + 1)), b, start, acc)
	} else if (alWrap((i + 1)) >= b) {
		return nil
	} else {
		c := alAt(s, alWrap((i + 1)))
		rep := func() any {
			if (c == 92) {
				return "\\"
			} else if (c == 115) {
				return " "
			} else if (c == 116) {
				return "\t"
			} else if (c == 110) {
				return "\n"
			} else if (c == 114) {
				return "\r"
			} else {
				return nil
			}
		}()
		if (rep == nil) {
			return nil
		} else {
			return xalUnescLoop(
				s,
				alWrap((i + 2)),
				b,
				alWrap((i + 2)),
				alCons(rep, alCons(alSub(s, start, i), acc)),
			)
		}
	}
}

// Unescape an XAO1 symbol token slice (decoding \e to empty string), returning nil on malformed escapes.
func xalUnescSlice(s string, a int64, b int64) any {
	if ((alWrap((b - a)) == 2) && (alAt(s, a) == 92) && (alAt(s, alWrap((a + 1))) == 101)) {
		return ""
	} else {
		return xalUnescLoop(s, a, b, a, nil)
	}
}

// Serialize packed binary section definitions into XAO1 '<TAG> <sym> <off>' lines.
func xalSerDefsLoop(tag string, bin string, pos int64, n int64, acc XalStrList) XalStrList {
	if (pos >= n) {
		return acc
	} else {
		off := xalReadU32At(bin, pos)
		slen := xalReadU32At(bin, alWrap((pos + 4)))
		s0 := alWrap((pos + 8))
		sym := xalReadSliceAt(bin, s0, slen, "def sym")
		s1 := alWrap((s0 + slen))
		ln := bytesConcat([]any{tag, " ", xalEsc(sym), " ", alStr(off), "\n"})
		return xalSerDefsLoop(tag, bin, s1, n, alCons(ln, acc))
	}
}

// Serialize packed x86-64 relocations into XAO1 '<TAG> <off> <sym>' lines.
func xalSerRelsLoop(tag string, bin string, pos int64, n int64, sv256 XalStrV256, acc XalStrList) XalStrList {
	if (pos >= n) {
		return acc
	} else {
		off := xalReadU32At(bin, pos)
		idx := xalReadU32At(bin, alWrap((pos + 4)))
		sym := xalV256Ref(sv256, idx)
		ln := bytesConcat([]any{tag, " ", alStr(off), " ", xalEsc(sym), "\n"})
		return xalSerRelsLoop(tag, bin, alWrap((pos + 8)), n, sv256, alCons(ln, acc))
	}
}

// Read an EXPORT closure/cstring field as either an external symbol name or '@cdata+<off>'.
func xalReadExpFieldStr(bin string, pos int64) (any, any) {
	off := xalReadU32At(bin, pos)
	if (off == 4294967295) {
		return xalReadStrAt(bin, alWrap((pos + 4)))
	} else {
		return alCat("@cdata+", alStr(off)), alWrap((pos + 4))
	}
}

// Serialize packed binary EXPORT records into XAO1 ASCII lines.
func xalSerExportsLoop(bin string, pos int64, n int64, acc XalStrList) XalStrList {
	if (pos >= n) {
		return acc
	} else {
		return xalBinds(
			(fn(p1)(xalReadStrAt(bin, pos)))(
				clo(p2)(xalReadExpFieldStr(bin, p1)),
				cstr(p3)(xalReadExpFieldStr(bin, p2)),
			),
			func() any {
				ar := xalU32ToI32(xalReadU32At(bin, p3))
				ln := bytesConcat([]any{"EXPORT ", xalEsc(fn), " ", xalEsc(clo), " ", xalEsc(cstr), " ", alStr(ar), "\n"})
				return xalSerExportsLoop(bin, alWrap((p3 + 4)), n, alCons(ln, acc))
			}(),
		)
	}
}

// Serialize packed binary BTBL records into XAO1 'BTBL <clo> <cstr>' lines.
func xalSerBtblLoop(bin string, pos int64, n int64, acc XalStrList) XalStrList {
	if (pos >= n) {
		return acc
	} else {
		clo, p1 := xalReadExpFieldStr(bin, pos)
		cstr, p2 := xalReadExpFieldStr(bin, p1)
		ln := bytesConcat([]any{"BTBL ", xalEsc(clo), " ", xalEsc(cstr), "\n"})
		return xalSerBtblLoop(bin, p2, n, alCons(ln, acc))
	}
}

// Serialize packed uniqueness/capability u64 mask tables into XAO1 ASCII lines.
func xalSerUniqLinesLoop(tag string, bin string, pos int64, n int64, acc XalStrList) XalStrList {
	if (pos >= n) {
		return acc
	} else {
		nm, p1 := xalReadStrAt(bin, pos)
		um := xalReadU64At(bin, p1)
		ln := bytesConcat([]any{tag, " ", xalEsc(nm), " ", alStr(um), "\n"})
		return xalSerUniqLinesLoop(tag, bin, alWrap((p1 + 8)), n, alCons(ln, acc))
	}
}

// Map an AArch64 3-bit relocation kind (0..3) to its XAO1 directive name.
func xalA64RelTag(kind int64) string {
	__xar_case_k := kind
	switch __xar_case_k {
	case 0:
		return "TEXT_REL_A64_CALL26"
	case 1:
		return "TEXT_REL_A64_JUMP26"
	case 2:
		return "TEXT_REL_A64_ADR21"
	case 3:
		return "TEXT_REL_A64_ABS64"
	default:
		panic("Invalid AArch64 relocation kind")
	}
}

// Serialize packed AArch64 relocations (unpacking kind and 29-bit offset) into XAO1 ASCII lines.
func xalSerA64RelsLoop(bin string, pos int64, n int64, sv256 XalStrV256, acc XalStrList) XalStrList {
	if (pos >= n) {
		return acc
	} else {
		rawOff := xalReadU32At(bin, pos)
		kind := (alShr(rawOff, 29) & 7)
		off := (rawOff & 536870911)
		idx := xalReadU32At(bin, alWrap((pos + 4)))
		sym := xalV256Ref(sv256, idx)
		tag := xalA64RelTag(kind)
		ln := bytesConcat([]any{tag, " ", alStr(off), " ", xalEsc(sym), "\n"})
		return xalSerA64RelsLoop(bin, alWrap((pos + 8)), n, sv256, alCons(ln, acc))
	}
}

// Serialize an in-memory XaoObject back into canonical XAO1 ASCII format.
func xalSerializeXao1(obj []any) string {
	objId := alAt(obj, 0)
	initSym := alAt(obj, 1)
	tb := alAt(obj, 3)
	gb := alAt(obj, 4)
	mb := alAt(obj, 5)
	cb := alAt(obj, 6)
	td := alAt(obj, 7)
	gd := alAt(obj, 8)
	md := alAt(obj, 9)
	cd := alAt(obj, 10)
	tr := alAt(obj, 11)
	cr := alAt(obj, 12)
	sv := xalUnpackSymsV256(alAt(obj, 13))
	ex := alAt(obj, 14)
	xc := alAt(obj, 15)
	ue := alAt(obj, 16)
	uc := alAt(obj, 17)
	ce := alAt(obj, 18)
	cc := alAt(obj, 19)
	ee := alAt(obj, 20)
	pi := alAt(obj, 21)
	isA64 := alVecGetOr(obj, 22, nil)
	bt := xalObjBtbl(obj)
	ute := func() any { if (alLen(obj) > 24) { return alAt(obj, 24) }; return nil }()
	a0 := []any{alCat("XAO1 ", objId, "\n")}
	a0a := func() any { if alTruthy(isA64) { return alCons("ARCH aarch64\n", a0) }; return a0 }()
	a1 := alCons(alCat("INIT ", alOr(initSym, func() any { return "NONE" }), "\n"), a0a)
	a2 := alCons(alCat("TEXT_LEN ", alStr(alLen(tb)), "\n"), a1)
	a3 := alCons(alCat("TEXT_HEX ", xalHexEncode(tb), "\n"), a2)
	a4 := xalSerDefsLoop("TEXT_DEF", td, 0, alLen(td), a3)
	a5 := func() any { if alTruthy(isA64) { return xalSerA64RelsLoop(tr, 0, alLen(tr), sv, a4) }; return xalSerRelsLoop("TEXT_REL32", tr, 0, alLen(tr), sv, a4) }()
	a6 := alCons(alCat("GDATA_LEN ", alStr(alLen(gb)), "\n"), a5)
	a7 := alCons(alCat("GDATA_HEX ", xalHexEncode(gb), "\n"), a6)
	a8 := xalSerDefsLoop("GDATA_DEF", gd, 0, alLen(gd), a7)
	a9 := func() any {
		if ((alLen(mb) > 0) || (alLen(md) > 0)) {
			__th_1 := a8
			__th_2 := alCons(alCat("MDATA_LEN ", alStr(alLen(mb)), "\n"), __th_1)
			__th_3 := alCons(alCat("MDATA_HEX ", xalHexEncode(mb), "\n"), __th_2)
			return xalSerDefsLoop("MDATA_DEF", md, 0, alLen(md), __th_3)
		} else {
			return a8
		}
	}()
	a10 := alCons(alCat("CDATA_LEN ", alStr(alLen(cb)), "\n"), a9)
	a11 := alCons(alCat("CDATA_HEX ", xalHexEncode(cb), "\n"), a10)
	a12 := xalSerDefsLoop("CDATA_DEF", cd, 0, alLen(cd), a11)
	a12b := xalSerDefsLoop("CDATA_DEF", xc, 0, alLen(xc), a12)
	a13 := xalSerRelsLoop("CDATA_REL64", cr, 0, alLen(cr), sv, a12b)
	a14 := xalSerExportsLoop(ex, 0, alLen(ex), a13)
	a14b := xalSerBtblLoop(bt, 0, alLen(bt), a14)
	a14t := func() any { if (ute == nil) { return a14b }; return alCons(alCat("USER_TEXT_END ", alStr(ute), "\n"), a14b) }()
	a14u := xalSerUniqLinesLoop("UNIQ_EXPORT", ue, 0, alLen(ue), a14t)
	a14c := xalSerUniqLinesLoop("UNIQ_CHECKED", uc, 0, alLen(uc), a14u)
	a14ce := xalSerUniqLinesLoop("CAP_EXPORT", ce, 0, alLen(ce), a14c)
	a14cc := xalSerUniqLinesLoop("CAP_CHECKED", cc, 0, alLen(cc), a14ce)
	a14ee := func() any { if alTruthy(ee) { return alCons("EFF_ESCAPE 1\n", a14cc) }; return a14cc }()
	__th_1 := func() any { if alTruthy(pi) { return alCons("PURE_IND_CALL 1\n", a14ee) }; return a14ee }()
	__th_2 := alCons("END\n", __th_1)
	__th_3 := reverse(__th_2)
	return bytesConcat(__th_3)
}

// XAO1 ASCII Parser (zero-line-copy fast path using string-find)
// Check whether a byte is horizontal/CR line whitespace inside an XAO1 line (space, tab, CR).
func xalIsLineWs(c int64) bool {
	return ((c == 32) || (c == 9) || (c == 13))
}

// Advance past leading horizontal whitespace within an XAO1 line slice.
func xalSkipWsL(s string, i int64, end int64) int64 {
	if ((i < end) && alTruthy(xalIsLineWs(alAt(s, i)))) {
		return xalSkipWsL(s, alWrap((i + 1)), end)
	} else {
		return i
	}
}

// Retreat past trailing horizontal whitespace within an XAO1 line slice.
func xalTrimWsR(s string, start int64, i int64) int64 {
	if ((i > start) && alTruthy(xalIsLineWs(alAt(s, alWrap((i - 1)))))) {
		return xalTrimWsR(s, start, alWrap((i - 1)))
	} else {
		return i
	}
}

// Scan forward to the next whitespace byte or line end to delimit an XAO1 token.
func xalScanNonws(s string, i int64, end int64) int64 {
	if ((i < end) && (!(alTruthy(xalIsLineWs(alAt(s, i)))))) {
		return xalScanNonws(s, alWrap((i + 1)), end)
	} else {
		return i
	}
}

// Return the [start, end) bounds of the next whitespace-separated token in an XAO1 line.
func xalNextTok(s string, i int64, end int64) (any, any) {
	t0 := xalSkipWsL(s, i, end)
	if (t0 >= end) {
		return -1, -1
	} else {
		return t0, xalScanNonws(s, t0, end)
	}
}

// Parse '<sym> <offset>' arguments from an XAO1 *_DEF directive.
func xalParseDefArgs(s string, p0 int64, end int64) any {
	return xalWithToks(
		s,
		p0,
		end,
		a0(a1)(b0(b1)),
		alValues(nil, 0, nil),
		func() any {
			off, ok := xalParseIntSlice(s, b0, b1)
			nm := xalUnescSlice(s, a0, a1)
			if (alTruthy(ok) && alTruthy(nm)) {
				return alValues(nm, off, true)
			} else {
				return alValues(nil, 0, nil)
			}
		}(),
	)
}

// Parse '<offset> <sym>' arguments from an XAO1 *_REL* directive.
func xalParseRelArgs(s string, p0 int64, end int64) any {
	return xalWithToks(
		s,
		p0,
		end,
		a0(a1)(b0(b1)),
		alValues(0, nil, nil),
		func() any {
			off, ok := xalParseIntSlice(s, a0, a1)
			nm := xalUnescSlice(s, b0, b1)
			if (alTruthy(ok) && alTruthy(nm)) {
				return alValues(off, nm, true)
			} else {
				return alValues(0, nil, nil)
			}
		}(),
	)
}

// Parse '<fn> <clo> <cstr> <arity>' arguments from an XAO1 EXPORT directive.
func xalParseExpArgs(s string, p0 int64, end int64) any {
	return xalWithToks(
		s,
		p0,
		end,
		a0(a1)(b0(b1), c0(c1), d0(d1)),
		alValues(nil, nil),
		func() any {
			ar, ok := xalParseIntSlice(s, d0, d1)
			n1 := xalUnescSlice(s, a0, a1)
			n2 := xalUnescSlice(s, b0, b1)
			n3 := xalUnescSlice(s, c0, c1)
			if (alTruthy(ok) && (ar >= 0) && alTruthy(n1) && alTruthy(n2) && alTruthy(n3)) {
				return alValues([]any{n1, n2, n3, ar}, true)
			} else {
				return alValues(nil, nil)
			}
		}(),
	)
}

// Parse '<clo> <cstr>' arguments from an XAO1 BTBL directive.
func xalParseBtblArgs(s string, p0 int64, end int64) any {
	return xalWithToks(
		s,
		p0,
		end,
		a0(a1)(b0(b1)),
		alValues(nil, nil),
		func() any {
			n1 := xalUnescSlice(s, a0, a1)
			n2 := xalUnescSlice(s, b0, b1)
			if (alTruthy(n1) && alTruthy(n2)) {
				return alValues(alCons(n1, n2), true)
			} else {
				return alValues(nil, nil)
			}
		}(),
	)
}

// Validate '@cdata+<off>' and local CDATA_DEF symbol refs in parsed XAO1 EXPORT or BTBL entries against .cdata length.
func xalCheckBtblFieldBounds(sym string, cmap XalIntMap, clen int64, need int64, objId string, tag string) any {
	if ((alLen(sym) >= 7) && alTruthy(stringEqAt(sym, 0, "@cdata+"))) {
		off, ok := xalParseIntSlice(sym, 7, alLen(sym))
		if (alTruthy(ok) && (off >= 0) && (alWrap((off + need)) <= clen)) {
			return nil
		} else {
			return alCat("Object ", objId, ": ", tag, " @cdata offset out of range: ", sym)
		}
	} else {
		off := alGet(cmap, sym)
		if ((!(off == nil)) && ((off < 0) || (alWrap((off + need)) > clen))) {
			return alCat("Object ", objId, ": ", tag, " local symbol offset out of range: ", sym)
		} else {
			return nil
		}
	}
}

// Validate all parsed XAO1 EXPORT entries for in-bounds '@cdata+<off>' and local CDATA_DEF offsets before packing.
func xalCheckExportsBounds(exps XalVecList, cmap XalIntMap, clen int64, objId string) any {
	if (exps == nil) {
		return nil
	} else {
		e := alHead(exps)
		e1 := xalCheckBtblFieldBounds(alAt(e, 1), cmap, clen, 16, objId, "EXPORT")
		if alTruthy(e1) {
			return e1
		} else {
			e2 := xalCheckBtblFieldBounds(alAt(e, 2), cmap, clen, 8, objId, "EXPORT")
			if alTruthy(e2) {
				return e2
			} else {
				return xalCheckExportsBounds(alTail(exps), cmap, clen, objId)
			}
		}
	}
}

// Validate all parsed XAO1 BTBL entries for in-bounds '@cdata+<off>' and local CDATA_DEF offsets before packing.
func xalCheckBtblBounds(btbl []XalStrPair, cmap XalIntMap, clen int64, objId string) any {
	if (btbl == nil) {
		return nil
	} else {
		e := alHead(btbl)
		e1 := xalCheckBtblFieldBounds(alHead(e), cmap, clen, 16, objId, "BTBL")
		if alTruthy(e1) {
			return e1
		} else {
			e2 := xalCheckBtblFieldBounds(alTail(e), cmap, clen, 1, objId, "BTBL")
			if alTruthy(e2) {
				return e2
			} else {
				return xalCheckBtblBounds(alTail(btbl), cmap, clen, objId)
			}
		}
	}
}

// Parse '<name> <u60-mask>' arguments from XAO1 UNIQ_* or CAP_* directives.
func xalParseUniqArgs(s string, p0 int64, end int64) any {
	return xalWithToks(
		s,
		p0,
		end,
		a0(a1)(b0(b1)),
		alValues(nil, 0, nil),
		func() any {
			um, ok := xalParseU60Slice(s, b0, b1)
			nm := xalUnescSlice(s, a0, a1)
			if (alTruthy(ok) && alTruthy(nm)) {
				return alValues(nm, um, true)
			} else {
				return alValues(nil, 0, nil)
			}
		}(),
	)
}

// Parse a strict 0/1 boolean flag argument from EFF_ESCAPE or PURE_IND_CALL directives.
func xalParseFlagArg(s string, p0 int64, end int64) any {
	return xalWithToks(
		s,
		p0,
		end,
		a0(a1)(),
		alValues(nil, nil),
		func() any {
			v, ok := xalParseIntSlice(s, a0, a1)
			if (alTruthy(ok) && ((v == 0) || (v == 1))) {
				return alValues((v == 1), true)
			} else {
				return alValues(nil, nil)
			}
		}(),
	)
}

// Parse state vec (30 slots):
//  0:obj-id 1:init-sym 2:tlen 3:tb 4:tdefs 5:trels
//  6:glen 7:gb 8:gdefs 9:mlen 10:mb 11:mdefs
// 12:clen 13:cb 14:cdefs 15:crels 16:exps 17:uexp-map 18:uchk-map
// 19:cexp-map 20:cchk-map 21:eff-escape 22:pure-ind-call
// 23:is-a64 24:saw-a64-rel 25:saw-x64-rel 26:seen-arch
// 27:btbl 28:user-text-end 29:seen-ute
// Verify every section definition offset is within [0, sec-len] and below the 29-bit local-reloc limit.
func xalCheckDefsBounds(defs []XalStrIntPair, secLen int64, disallowEmpty bool, kind string, objId string) any {
	if (defs == nil) {
		return nil
	} else {
		d := alHead(defs)
		sym := alHead(d)
		off := alTail(d)
		if ((off < 0) ||
			(off > secLen) ||
			(off >= 536870912) ||
			(alTruthy(disallowEmpty) && (secLen == 0))) {
			return alCat("Object ", objId, ": ", kind, " ", sym, " offset ", alStr(off), " out of range")
		} else {
			return xalCheckDefsBounds(alTail(defs), secLen, disallowEmpty, kind, objId)
		}
	}
}

// Verify every parsed XAO1 text/cdata relocation offset lies within the section bounds (preventing 32-bit wraparound).
func xalCheckRelsBounds(rels []XalIntStrPair, secLen int64, isA64 bool, isCdata bool, objId string) any {
	if (rels == nil) {
		return nil
	} else {
		r := alHead(rels)
		raw := alHead(r)
		kind := func() any { if (alTruthy(isA64) && (!alTruthy(isCdata))) { return alShr(raw, 29) }; return 0 }()
		off := func() any { if (alTruthy(isA64) && (!alTruthy(isCdata))) { return (raw & 536870911) }; return raw }()
		need := func() any {
			if alTruthy(isCdata) {
				return 8
			} else if (alTruthy(isA64) && (kind == 3)) {
				return 8
			} else {
				return 4
			}
		}()
		tag := func() any {
			if alTruthy(isCdata) {
				return "CDATA_REL64"
			} else if alTruthy(isA64) {
				return "TEXT_REL_A64"
			} else {
				return "TEXT_REL32"
			}
		}()
		if ((off < 0) || (alWrap((off + need)) > secLen)) {
			return alCat("Object ", objId, ": ", tag, " offset out of range")
		} else {
			return xalCheckRelsBounds(alTail(rels), secLen, isA64, isCdata, objId)
		}
	}
}

// Validate section sizes, arch/reloc consistency, and def/reloc bounds, then build the packed XaoObject.
func xalXao1Finish(st []any, sawEnd bool) any {
	objId := alAt(st, 0)
	initSym := alAt(st, 1)
	tlen := alAt(st, 2)
	tb := alAt(st, 3)
	glen := alAt(st, 6)
	gb := alAt(st, 7)
	mlen := alAt(st, 9)
	mb := alAt(st, 10)
	clen := alAt(st, 12)
	cb := alAt(st, 13)
	isA64 := alAt(st, 23)
	sawA64Rel := alAt(st, 24)
	sawX64Rel := alAt(st, 25)
	tdefs := reverse(alAt(st, 4))
	trels := reverse(alAt(st, 5))
	gdefs := reverse(alAt(st, 8))
	mdefs := reverse(alAt(st, 11))
	cdefs := reverse(alAt(st, 14))
	crels := reverse(alAt(st, 15))
	exps := reverse(alAt(st, 16))
	btbl := reverse(alAt(st, 27))
	ute := alAt(st, 28)
	defErr := alAnd(
		objId,
		func() any {
			return func() any {
				cmap := func() any { if ((exps == nil) && (btbl == nil)) { return map[any]any{} }; return xalBuildCdataOffMap(cdefs, map[any]any{}) }()
				return alOr(
					xalCheckDefsBounds(tdefs, alLen(tb), nil, "TEXT_DEF", objId),
					func() any {
						return alOr(
							xalCheckDefsBounds(gdefs, alLen(gb), true, "GDATA_DEF", objId),
							func() any {
								return alOr(
									xalCheckDefsBounds(mdefs, alLen(mb), true, "MDATA_DEF", objId),
									func() any {
										return alOr(
											xalCheckDefsBounds(cdefs, alLen(cb), true, "CDATA_DEF", objId),
											func() any {
												return alOr(
													xalCheckExportsBounds(exps, cmap, alLen(cb), objId),
													func() any {
														return alOr(
															xalCheckBtblBounds(btbl, cmap, alLen(cb), objId),
															func() any {
																return alOr(
																	xalCheckRelsBounds(trels, alLen(tb), isA64, nil, objId),
																	func() any {
																		return xalCheckRelsBounds(crels, alLen(cb), isA64, true, objId)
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
							},
						)
					},
				)
			}()
		},
	)
	if (objId == nil) {
		return alValues(nil, "Missing XAO1 header")
	} else if (sawEnd == nil) {
		return alValues(nil, alCat("Object ", objId, ": missing END directive"))
	} else if ((alLen(tb) > 268435456) ||
		(alLen(gb) > 268435456) ||
		(alLen(mb) > 268435456) ||
		(alLen(cb) > 268435456)) {
		return alValues(nil, alCat("Object ", objId, ": section exceeds 256 MiB limit"))
	} else if ((tlen >= 0) && (!(alLen(tb) == tlen))) {
		return alValues(nil, alCat("Object ", objId, ": TEXT_LEN mismatch"))
	} else if (alTruthy(isA64) && (!((alLen(tb) & 3) == 0))) {
		return alValues(nil, alCat("Object ", objId, ": malformed AArch64 .text length (not a multiple of 4)"))
	} else if ((!(ute == nil)) &&
		((ute < 0) || (ute > alLen(tb)) || (alTruthy(isA64) && (!((ute & 3) == 0))))) {
		return alValues(nil, alCat("Object ", objId, ": malformed USER_TEXT_END"))
	} else if (alTruthy(isA64) && alTruthy(sawX64Rel)) {
		return alValues(nil, alCat("Object ", objId, ": TEXT_REL32 not valid in ARCH aarch64 object"))
	} else if ((!alTruthy(isA64)) && alTruthy(sawA64Rel)) {
		return alValues(nil, alCat("Object ", objId, ": AArch64 text relocations require ARCH aarch64"))
	} else if ((glen >= 0) && (!(alLen(gb) == glen))) {
		return alValues(nil, alCat("Object ", objId, ": GDATA_LEN mismatch"))
	} else if ((mlen >= 0) && (!(alLen(mb) == mlen))) {
		return alValues(nil, alCat("Object ", objId, ": MDATA_LEN mismatch"))
	} else if ((clen >= 0) && (!(alLen(cb) == clen))) {
		return alValues(nil, alCat("Object ", objId, ": CDATA_LEN mismatch"))
	} else if alTruthy(defErr) {
		return alValues(nil, defErr)
	} else {
		obj0 := xalBuildObjFull(
			objId,
			initSym,
			nil,
			tb,
			tdefs,
			trels,
			gb,
			gdefs,
			mb,
			mdefs,
			cb,
			cdefs,
			crels,
			exps,
			isA64,
			btbl,
			ute,
		)
		obj1 := alPut(alPut(alPut(alPut(alPut(alPut(obj0, 16, xalPackU64Map(alAt(st, 17))), 17, xalPackU64Map(alAt(st, 18))), 18, xalPackU64Map(alAt(st, 19))), 19, xalPackU64Map(alAt(st, 20))), 20, alAt(st, 21)), 21, alAt(st, 22))
		return alValues(obj1, nil)
	}
}

// Check that a parsed XAO1 *_LEN value succeeded and lies within [0, 256 MiB].
func xalXao1SecLenOk(v int64, ok bool) bool {
	return (alTruthy(ok) && (v >= 0) && (v <= 268435456))
}

// Parse and alignment-check an AArch64 relocation line, packing (kind<<29 | off) into parse state.
func xalParseA64RelLine(text string, r0 int64, l1 int64, lineno int64, st []any, kind int64, tag string) (any, any, any) {
	off, sym, ok := xalParseRelArgs(text, r0, l1)
	if (alTruthy(ok) && (off >= 0) && (off < 536870912) && ((kind == 3) || ((off & 3) == 0))) {
		packed := (alWrap(alShl(kind, 29)) | off)
		st1 := alPut(st, 5, alCons(alCons(packed, sym), alAt(st, 5)))
		return alPut(st1, 24, true), nil, nil
	} else {
		return nil, nil, alCat("Line ", alStr(lineno), ": malformed ", tag)
	}
}

// Reject the current XAO1 line with the standard "Line N: <msg>" parser diagnostic.
// local
func xalXao1Bad(lineno int64, msg string) (any, any, any) {
	return nil, nil, alCat("Line ", alStr(lineno), ": ", msg)
}

// Parse a `<TAG> sym off` definition line, consing (sym . off) onto parse-state list slot.
// local
func xalXao1DefLine(text string, r0 int64, l1 int64, lineno int64, st []any, slot int64, tag string) (any, any, any) {
	sym, off, ok := xalParseDefArgs(text, r0, l1)
	if alTruthy(ok) {
		return alPut(st, slot, alCons(alCons(sym, off), alAt(st, slot))), nil, nil
	} else {
		return xalXao1Bad(lineno, alCat("malformed ", tag))
	}
}

// Parse a `<TAG> off sym` x86-64 relocation line (offset within 256 MiB), consing (off . sym) onto slot.
// local
func xalXao1RelLine(text string, r0 int64, l1 int64, lineno int64, st []any, slot int64, tag string) (any, any, any) {
	off, sym, ok := xalParseRelArgs(text, r0, l1)
	if (alTruthy(ok) && (off >= 0) && (off <= 268435456)) {
		return alPut(st, slot, alCons(alCons(off, sym), alAt(st, slot))), nil, nil
	} else {
		return xalXao1Bad(lineno, alCat("malformed ", tag))
	}
}

// Parse a `<TAG> name mask` !unique/capability line into the map at slot; zero masks are dropped when skip-zero.
// local
func xalXao1MaskLine(text string, r0 int64, l1 int64, lineno int64, st []any, slot int64, tag string, skipZero bool, capChk bool) any {
	nm, m, ok := xalParseUniqArgs(text, r0, l1)
	if (!(alTruthy(ok) && ((!alTruthy(capChk)) || alTruthy(xalCchkMaskValidP(m))))) {
		return xalXao1Bad(lineno, alCat("malformed ", tag))
	} else if (alTruthy(skipZero) && (!(m > 0))) {
		return alValues(st, nil, nil)
	} else {
		return alValues(alPut(st, slot, alPut(alAt(st, slot), stringDowncase(nm), m)), nil, nil)
	}
}

// Parse a `<TAG> 0|1` boolean flag line into slot.
// local
func xalXao1FlagLine(text string, r0 int64, l1 int64, lineno int64, st []any, slot int64, tag string) (any, any, any) {
	flg, ok := xalParseFlagArg(text, r0, l1)
	if alTruthy(ok) {
		return alPut(st, slot, flg), nil, nil
	} else {
		return xalXao1Bad(lineno, alCat("malformed ", tag))
	}
}

// Parse a `<SEC>_LEN n` declared section length (0..256 MiB) into slot.
// local
func xalXao1LenLine(text string, r0 int64, l1 int64, lineno int64, st []any, slot int64, tag string) (any, any, any) {
	v, ok := xalParseIntSlice(text, r0, l1)
	if alTruthy(xalXao1SecLenOk(v, ok)) {
		return alPut(st, slot, v), nil, nil
	} else {
		return xalXao1Bad(lineno, alCat("bad ", tag))
	}
}

// Decode a `<SEC>_HEX bytes` section payload (at most 256 MiB of bytes) into slot.
// local
func xalXao1HexLine(text string, r0 int64, l1 int64, lineno int64, st []any, slot int64, tag string) (any, any, any) {
	if (alWrap((l1 - r0)) > 536870912) {
		return xalXao1Bad(lineno, alCat(tag, " exceeds 256 MiB limit"))
	} else {
		b, err := xalHexDecode(text, r0, l1)
		if alTruthy(err) {
			return xalXao1Bad(lineno, err)
		} else {
			return alPut(st, slot, b), nil, nil
		}
	}
}

// Read the single value token after a one-shot directive, as (values a0 a1 err-msg); err-msg is nil on success.
// local
func xalXao1OneTok(text string, r0 int64, l1 int64, tag string) any {
	a0, a1 := xalNextTok(text, r0, l1)
	if (a0 < 0) {
		return alValues(a0, a1, alCat("missing ", tag, " value"))
	} else if (xalSkipWsL(text, a1, l1) >= l1) {
		return alValues(a0, a1, nil)
	} else {
		return alValues(a0, a1, alCat("malformed ", tag))
	}
}

// Dispatch and parse a single non-empty XAO1 directive line into the 30-slot parser state vector.
func xalXao1Line(text string, l0 int64, l1 int64, lineno int64, st []any) any {
	k0, k1 := xalNextTok(text, l0, l1)
	tag := alSub(text, k0, k1)
	r0 := xalSkipWsL(text, k1, l1)
	if alEqual(tag, "TEXT_REL32") {
		st2, done, err := xalXao1RelLine(text, r0, l1, lineno, st, 5, tag)
		return alValues(func() any { if alTruthy(err) { return nil }; return alPut(st2, 25, true) }(), done, err)
	} else if alEqual(tag, "TEXT_REL_A64_CALL26") {
		return xalParseA64RelLine(text, r0, l1, lineno, st, 0, tag)
	} else if alEqual(tag, "TEXT_REL_A64_JUMP26") {
		return xalParseA64RelLine(text, r0, l1, lineno, st, 1, tag)
	} else if alEqual(tag, "TEXT_REL_A64_ADR21") {
		return xalParseA64RelLine(text, r0, l1, lineno, st, 2, tag)
	} else if alEqual(tag, "TEXT_REL_A64_ABS64") {
		return xalParseA64RelLine(text, r0, l1, lineno, st, 3, tag)
	} else if alEqual(tag, "ARCH") {
		if alTruthy(alAt(st, 26)) {
			return xalXao1Bad(lineno, "Duplicate ARCH directive in XAO1")
		} else {
			a0, a1, terr := xalXao1OneTok(text, r0, l1, tag)
			arch := func() any { if alTruthy(terr) { return "" }; return alSub(text, a0, a1) }()
			st1 := alPut(st, 26, true)
			if alTruthy(terr) {
				return xalXao1Bad(lineno, terr)
			} else if alEqual(arch, "aarch64") {
				return alValues(alPut(st1, 23, true), nil, nil)
			} else if alEqual(arch, "x86_64") {
				return alValues(alPut(st1, 23, nil), nil, nil)
			} else {
				return xalXao1Bad(lineno, alCat("unknown ARCH ", arch))
			}
		}
	} else if alEqual(tag, "TEXT_DEF") {
		return xalXao1DefLine(text, r0, l1, lineno, st, 4, tag)
	} else if alEqual(tag, "CDATA_DEF") {
		return xalXao1DefLine(text, r0, l1, lineno, st, 14, tag)
	} else if alEqual(tag, "CDATA_REL64") {
		return xalXao1RelLine(text, r0, l1, lineno, st, 15, tag)
	} else if alEqual(tag, "GDATA_DEF") {
		return xalXao1DefLine(text, r0, l1, lineno, st, 8, tag)
	} else if alEqual(tag, "MDATA_DEF") {
		return xalXao1DefLine(text, r0, l1, lineno, st, 11, tag)
	} else if alEqual(tag, "EXPORT") {
		exp, ok := xalParseExpArgs(text, r0, l1)
		if alTruthy(ok) {
			return alValues(alPut(st, 16, alCons(exp, alAt(st, 16))), nil, nil)
		} else {
			return xalXao1Bad(lineno, "malformed EXPORT")
		}
	} else if alEqual(tag, "BTBL") {
		bt, ok := xalParseBtblArgs(text, r0, l1)
		if alTruthy(ok) {
			return alValues(alPut(st, 27, alCons(bt, alAt(st, 27))), nil, nil)
		} else {
			return xalXao1Bad(lineno, "malformed BTBL")
		}
	} else if alEqual(tag, "USER_TEXT_END") {
		if alTruthy(alAt(st, 29)) {
			return xalXao1Bad(lineno, "Duplicate USER_TEXT_END directive in XAO1")
		} else {
			a0, a1, terr := xalXao1OneTok(text, r0, l1, tag)
			if alTruthy(terr) {
				return xalXao1Bad(lineno, terr)
			} else {
				v, ok := xalParseIntSlice(text, a0, a1)
				if alTruthy(xalXao1SecLenOk(v, ok)) {
					return alValues(alPut(alPut(st, 28, v), 29, true), nil, nil)
				} else {
					return xalXao1Bad(lineno, "bad USER_TEXT_END")
				}
			}
		}
	} else if alEqual(tag, "UNIQ_EXPORT") {
		return xalXao1MaskLine(text, r0, l1, lineno, st, 17, tag, true, nil)
	} else if alEqual(tag, "UNIQ_CHECKED") {
		return xalXao1MaskLine(text, r0, l1, lineno, st, 18, tag, nil, nil)
	} else if alEqual(tag, "CAP_EXPORT") {
		return xalXao1MaskLine(text, r0, l1, lineno, st, 19, tag, true, nil)
	} else if alEqual(tag, "CAP_CHECKED") {
		return xalXao1MaskLine(text, r0, l1, lineno, st, 20, tag, nil, true)
	} else if alEqual(tag, "EFF_ESCAPE") {
		return xalXao1FlagLine(text, r0, l1, lineno, st, 21, tag)
	} else if alEqual(tag, "PURE_IND_CALL") {
		return xalXao1FlagLine(text, r0, l1, lineno, st, 22, tag)
	} else if alEqual(tag, "END") {
		return alValues(st, true, nil)
	} else if alEqual(tag, "XAO1") {
		if (!(alAt(st, 0) == nil)) {
			return xalXao1Bad(lineno, "Duplicate XAO1 directive")
		} else if (r0 >= l1) {
			return xalXao1Bad(lineno, "XAO1 missing obj_id")
		} else {
			return alValues(alPut(st, 0, alSub(text, r0, l1)), nil, nil)
		}
	} else if alEqual(tag, "INIT") {
		v := func() any { if (r0 >= l1) { return "" }; return alSub(text, r0, l1) }()
		return alValues(alPut(st, 1, func() any { if (alEqual(v, "") || alEqual(v, "NONE")) { return nil }; return v }()), nil, nil)
	} else if alEqual(tag, "TEXT_LEN") {
		return xalXao1LenLine(text, r0, l1, lineno, st, 2, tag)
	} else if alEqual(tag, "TEXT_HEX") {
		return xalXao1HexLine(text, r0, l1, lineno, st, 3, tag)
	} else if alEqual(tag, "GDATA_LEN") {
		return xalXao1LenLine(text, r0, l1, lineno, st, 6, tag)
	} else if alEqual(tag, "GDATA_HEX") {
		return xalXao1HexLine(text, r0, l1, lineno, st, 7, tag)
	} else if alEqual(tag, "MDATA_LEN") {
		return xalXao1LenLine(text, r0, l1, lineno, st, 9, tag)
	} else if alEqual(tag, "MDATA_HEX") {
		return xalXao1HexLine(text, r0, l1, lineno, st, 10, tag)
	} else if alEqual(tag, "CDATA_LEN") {
		return xalXao1LenLine(text, r0, l1, lineno, st, 12, tag)
	} else if alEqual(tag, "CDATA_HEX") {
		return xalXao1HexLine(text, r0, l1, lineno, st, 13, tag)
	} else {
		return xalXao1Bad(lineno, alCat("unknown XAO1 directive ", tag))
	}
}

// Stream through XAO1 text line by line without copying lines until END or EOF.
func xalParseXao1Loop(text string, pos int64, n int64, lineno int64, st []any) any {
	if (pos >= n) {
		return xalXao1Finish(st, nil)
	} else {
		nl := bytesFindByte(text, pos, 10)
		rawEnd := func() any { if (nl < 0) { return n }; return nl }()
		nxt := func() any { if (nl < 0) { return n }; return alWrap((nl + 1)) }()
		l0 := xalSkipWsL(text, pos, rawEnd)
		l1 := xalTrimWsR(text, l0, rawEnd)
		if (l0 >= l1) {
			return xalParseXao1Loop(text, nxt, n, alWrap((lineno + 1)), st)
		} else {
			st2, done, err := xalXao1Line(text, l0, l1, lineno, st)
			if alTruthy(err) {
				return alValues(nil, err)
			} else if alTruthy(done) {
				return xalXao1Finish(st2, true)
			} else {
				return xalParseXao1Loop(text, nxt, n, alWrap((lineno + 1)), st2)
			}
		}
	}
}

// Parse XAO1 ASCII compiler output inside a temporary arena into a packed XaoObject.
func xalParseXao1(text string) (any, any) {
	r := func() any {
		// with-arena
		obj, err := xalParseXao1Loop(
		text,
		0,
		alLen(text),
		1,
		[]any{
			nil,
			nil,
			-1,
			"",
			nil,
			nil,
			-1,
			"",
			nil,
			-1,
			"",
			nil,
			-1,
			"",
			nil,
			nil,
			nil,
			map[any]any{},
			map[any]any{},
			map[any]any{},
			map[any]any{},
			nil,
			nil,
			nil,
			nil,
			nil,
			nil,
			nil,
			nil,
			nil,
		},
	)
		return []any{obj, err}
	}()
	return alAt(r, 0), alAt(r, 1)
}

// Check whether a byte is Lisp whitespace recognized by the signature scanner (matches parse-lisp).
func xalIsLispWs(c int64) bool {
	return ((c == 32) || (c == 10) || (c == 9) || (c == 13))
}

// Check whether a byte delimits a Lisp atom token in the signature scanner.
func xalIsLispDelim(c int64) bool {
	return (alTruthy(xalIsLispWs(c)) ||
		(c == 40) ||
		(c == 41) ||
		(c == 34) ||
		(c == 39) ||
		(c == 59) ||
		(c == 44) ||
		(c == 96))
}

// Skip a double-quoted Lisp string literal while respecting backslash escapes.
func xalSkipLispStr(s string, i int64, n int64) int64 {
	if (i >= n) {
		return n
	} else {
		c := alAt(s, i)
		if (c == 34) {
			return alWrap((i + 1))
		} else if (c == 92) {
			return xalSkipLispStr(s, alWrap((i + 2)), n)
		} else {
			return xalSkipLispStr(s, alWrap((i + 1)), n)
		}
	}
}

// |...| symbol token (only at a token start, like the compiler's reader): runs to the matching unescaped `|`
// (backslash escapes the next byte); an unterminated one runs to the end of the text.
func xalSkipBarSym(s string, i int64, n int64) int64 {
	if (i >= n) {
		return n
	} else {
		c := alAt(s, i)
		if (c == 124) {
			return alWrap((i + 1))
		} else if (c == 92) {
			return xalSkipBarSym(s, alWrap((i + 2)), n)
		} else {
			return xalSkipBarSym(s, alWrap((i + 1)), n)
		}
	}
}

// Symbol name of a |...| token, decoded by the compiler's own reader (case folding and escapes included).
// An unreadable token (unterminated) keeps its raw text.
func xalBarName(raw string) string {
	r := tryParseLisp(raw)
	if (alEq(alAt(r, 0), alSym("ok")) && pairp(alAt(r, 1)) && symbolp(alHead(alAt(r, 1)))) {
		return alStr(alHead(alAt(r, 1)))
	} else {
		return raw
	}
}

// Scan to the end of a Lisp atom and track whether any uppercase ASCII letter requires downcasing.
func xalScanLispAtom(s string, i int64, n int64, hasUp bool) (any, any) {
	if (i >= n) {
		return i, hasUp
	} else {
		c := alAt(s, i)
		if alTruthy(xalIsLispDelim(c)) {
			return i, hasUp
		} else {
			return xalScanLispAtom(
				s,
				alWrap((i + 1)),
				n,
				alOr(hasUp, func() any { return ((c >= 65) && (c <= 90)) }),
			)
		}
	}
}

// Map a capability name string (io, fs-ro, fs-rw, fs, net, exec, actors, jit, try, dyn, ffi) to its bitmask.
func xalCapNameMask(c string) int64 {
	if alEqual(c, "io") {
		return 1
	} else if alEqual(c, "fs-ro") {
		return 2
	} else if alEqual(c, "fs-rw") {
		return 4
	} else if alEqual(c, "fs") {
		return 6
	} else if alEqual(c, "net") {
		return 8
	} else if alEqual(c, "exec") {
		return 16
	} else if alEqual(c, "actors") {
		return 32
	} else if alEqual(c, "jit") {
		return 64
	} else if alEqual(c, "try") {
		return 128
	} else if alEqual(c, "dyn") {
		return 256
	} else if alEqual(c, "ffi") {
		return 512
	} else {
		return 0
	}
}

// Convert a '!cap' token into its capability bitmask, or 0 if not a capability annotation.
func xalCapTokMask(tok string) int64 {
	n := alLen(tok)
	if ((n >= 2) && (alAt(tok, 0) == 33)) {
		return xalCapNameMask(alSub(tok, 1, n))
	} else {
		return 0
	}
}

// Store a positive uniqueness/capability bitmask for name, deleting any stale zero entry.
func xalPutNonzeroMask(mp XalIntMap, nm string, mask int64) XalIntMap {
	if (mask > 0) {
		return alPut(mp, nm, mask)
	} else if alHas(mp, nm) {
		return alDel(mp, nm)
	} else {
		return mp
	}
}

// Record a top-level public or private defun signature and its uniqueness/capability masks.
func xalRecDefun(meta []any, umask int64, cmask int64, defuns XalIntMap, ldefuns XalIntMap, topOrd []XalStrIntPair, mst []any) (any, any, any, any) {
	kind := alAt(meta, 0)
	name := alAt(meta, 1)
	pc := alAt(meta, 2)
	if (kind == 1) {
		uq1 := xalPutNonzeroMask(alAt(mst, 9), name, umask)
		cp1 := xalPutNonzeroMask(alAt(mst, 11), name, cmask)
		return alPut(defuns, name, pc), ldefuns, alCons(alCons(name, pc), topOrd), alPut(alPut(mst, 9, uq1), 11, cp1)
	} else {
		return defuns, alPut(ldefuns, name, pc), topOrd, mst
	}
}

// Qualify module-local definitions as '<mod>/<name>' and promote exported defs to public signatures.
func xalFinalizeModDefsLoop(curMod string, mexp XalStrSet, mdefs XalVecList, defuns XalIntMap, ldefuns XalIntMap, topOrd []XalStrIntPair, uniqs XalIntMap, caps XalIntMap) (any, any, any, any, any) {
	if (mdefs == nil) {
		return defuns, ldefuns, topOrd, uniqs, caps
	} else {
		ent := alHead(mdefs)
		kind := alAt(ent, 0)
		raw := alAt(ent, 1)
		ar := alAt(ent, 2)
		umask := alAt(ent, 3)
		cmask := alAt(ent, 4)
		mangled := alCat(curMod, "/", raw)
		isExp := (alHas(mexp, raw) || alHas(mexp, "*") || alHas(mexp, ":all"))
		if ((kind == 1) && alTruthy(isExp)) {
			return xalFinalizeModDefsLoop(
				curMod,
				mexp,
				alTail(mdefs),
				alPut(defuns, mangled, ar),
				ldefuns,
				alCons(alCons(mangled, ar), topOrd),
				xalPutNonzeroMask(uniqs, mangled, umask),
				xalPutNonzeroMask(caps, mangled, cmask),
			)
		} else {
			return xalFinalizeModDefsLoop(
				curMod,
				mexp,
				alTail(mdefs),
				defuns,
				alPut(ldefuns, mangled, ar),
				topOrd,
				uniqs,
				caps,
			)
		}
	}
}

// Build a set of raw unqualified function names defined inside the current (module ...) block.
func xalMdefsRawMap(mdefs XalVecList, acc XalUniqStrSet) XalUniqStrSet {
	if (mdefs == nil) {
		return acc
	} else {
		return xalMdefsRawMap(alTail(mdefs), alPut(acc, alAt(alHead(mdefs), 1), true))
	}
}

// Propagate unresolved module-body symbol references to top-level refs after excluding module-local defs.
func xalFlushModRefsLoop(ks XalStrList, mraw XalStrSet, tr XalStrSet) XalStrSet {
	if (ks == nil) {
		return tr
	} else {
		k := alHead(ks)
		return xalFlushModRefsLoop(
			alTail(ks),
			mraw,
			func() any { if alHas(mraw, k) { return tr }; return alPut(tr, k, true) }(),
		)
	}
}

// Flush deferred symbol references recorded inside a closed (module ...) block into unit-level references.
func xalFlushModRefs(mst []any) XalStrSet {
	mrefs := alAt(mst, 13)
	if (alLen(mrefs) == 0) {
		return alAt(mst, 12)
	} else {
		return xalFlushModRefsLoop(mapKeys(mrefs), xalMdefsRawMap(alAt(mst, 2), map[any]any{}), alAt(mst, 12))
	}
}

// Record a parsed defun signature either at file scope or inside the active (module ...) accumulator.
func xalRecFormDef(kind int64, name string, pc int64, umask int64, cmask int64, mst []any, defuns XalIntMap, ldefuns XalIntMap, topOrd []XalStrIntPair) (any, any, any, any) {
	curMod := alAt(mst, 0)
	mst0 := alPut(alPut(alPut(mst, 7, 0), 8, 0), 10, 0)
	if (alLen(curMod) == 0) {
		return xalRecDefun([]any{kind, name, pc}, umask, cmask, defuns, ldefuns, topOrd, mst0)
	} else {
		nm2 := alPut(alPut(mst0, 2, alCons([]any{kind, name, pc, umask, cmask}, alAt(mst0, 2))), 3, alPut(alAt(mst0, 3), name, true))
		return defuns, ldefuns, topOrd, nm2
	}
}

// Append a length-prefixed token to the structural declaration fingerprint stream for cache invalidation.
func xalPushDeclTok(mst []any, tok string) []any {
	acc := alAt(mst, 6)
	return alPut(mst, 6, alCons(tok, alCons(bytesU32(alLen(tok)), acc)))
}

// Append sorted '<pfx><name>:<mask>' tokens into the declaration hash stream so mask changes invalidate caches.
func xalPushMaskDeclsLoop(pfx string, keys XalStrList, mp XalIntMap, acc XalStrList) XalStrList {
	if (keys == nil) {
		return acc
	} else {
		k := alHead(keys)
		tok := alCat(pfx, k, ":", alStr(alMapGetOr(mp, k, 0)))
		return xalPushMaskDeclsLoop(pfx, alTail(keys), mp, alCons(tok, alCons(bytesU32(alLen(tok)), acc)))
	}
}

// Mark the start of a structural top-level declaration (macro/struct/data/import/export) in the fingerprint stream.
func xalDeclStart(mst []any, kind string) []any {
	curMod := alAt(mst, 0)
	return xalPushDeclTok(xalPushDeclTok(mst, alCat("@", curMod)), alCat("(", kind))
}

// Append sorted uniqueness and capability mask tokens to the declaration stream and return its SHA-256 hash.
func xalFinishScanDecls(u2 XalIntMap, c2 XalIntMap, mst []any) string {
	ukeys := mapKeys(u2)
	drev1 := func() any { if (ukeys == nil) { return alAt(mst, 6) }; return xalPushMaskDeclsLoop("!u:", xalSortStrList(ukeys), u2, alAt(mst, 6)) }()
	ckeys := mapKeys(c2)
	drev2 := func() any { if (ckeys == nil) { return drev1 }; return xalPushMaskDeclsLoop("!c:", xalSortStrList(ckeys), c2, drev1) }()
	if (drev2 == nil) {
		return ""
	} else {
		return xalHash16(bytesConcat(reverse(drev2)))
	}
}

// Check whether the signature scanner state is currently inspecting a defun's return-type or capability header.
func xalScanInHdrP(hst int64) bool {
	return ((hst == 9) || (hst == 10) || (hst == 12) || (hst == 13) || (hst == 14) || (hst == 17))
}

// Single-pass tail-recursive Lisp scanner collecting defun arities, module exports, imports, refs, decl hashes, and !unique/cap masks.
func xalScanLoop(s string, i int64, n int64, depth int64, tq bool, hst int64, hkind int64, hname string, pc int64, defuns XalIntMap, ldefuns XalIntMap, topOrd []XalStrIntPair, refs XalUniqStrSet, mst []any) []any {
	curMod := alAt(mst, 0)
	inMod := (!(alLen(curMod) == 0))
	bdepth := func() any { if alTruthy(inMod) { return 1 }; return 0 }()
	if (i >= n) {
		if alTruthy(inMod) {
			d2, ld2, to2, u2, c2 := xalFinalizeModDefsLoop(
	curMod,
	alAt(mst, 1),
	reverse(alAt(mst, 2)),
	defuns,
	ldefuns,
	topOrd,
	alAt(mst, 9),
	alAt(mst, 11),
)
			dh16 := xalFinishScanDecls(u2, c2, mst)
			tr2 := xalFlushModRefs(mst)
			return []any{d2, ld2, reverse(to2), refs, alAt(mst, 4), alAt(mst, 5), alAt(mst, 3), dh16, u2, c2, tr2}
		} else {
			u2 := alAt(mst, 9)
			c2 := alAt(mst, 11)
			dh16 := xalFinishScanDecls(u2, c2, mst)
			return []any{
				defuns,
				ldefuns,
				reverse(topOrd),
				refs,
				alAt(mst, 4),
				alAt(mst, 5),
				alAt(mst, 3),
				dh16,
				u2,
				c2,
				alAt(mst, 12),
			}
		}
	} else {
		c := alAt(s, i)
		if ((c == 32) || (c == 10) || (c == 9) || (c == 13)) {
			return xalScanLoop(
				s,
				bytesSkipWs(s, alWrap((i + 1))),
				n,
				depth,
				tq,
				hst,
				hkind,
				hname,
				pc,
				defuns,
				ldefuns,
				topOrd,
				refs,
				mst,
			)
		} else if (c == 59) {
			nl := bytesFindByte(s, alWrap((i + 1)), 10)
			ni := func() any { if (nl < 0) { return n }; return alWrap((nl + 1)) }()
			return xalScanLoop(s, ni, n, depth, tq, hst, hkind, hname, pc, defuns, ldefuns, topOrd, refs, mst)
		} else if (c == 34) {
			ni := xalSkipLispStr(s, alWrap((i + 1)), n)
			if (depth == bdepth) {
				return xalScanLoop(s, ni, n, depth, nil, 0, 0, "", 0, defuns, ldefuns, topOrd, refs, mst)
			} else if (hst == 10) {
				return xalScanLoop(s, ni, n, depth, nil, 12, hkind, hname, pc, defuns, ldefuns, topOrd, refs, mst)
			} else if alTruthy(xalScanInHdrP(hst)) {
				d2, ld2, to2, nmst := xalRecFormDef(
	hkind,
	hname,
	pc,
	alAt(mst, 7),
	func() any { if ((hst == 14) || (hst == 17)) { return alAt(mst, 10) }; return 0 }(),
	mst,
	defuns,
	ldefuns,
	topOrd,
)
				return xalScanLoop(s, ni, n, depth, nil, 0, 0, "", 0, d2, ld2, to2, refs, nmst)
			} else {
				nmst0 := func() any { if ((hst == 8) || (hst == 7)) { return xalPushDeclTok(mst, alSub(s, i, ni)) }; return mst }()
				nmst := func() any {
					if ((hst == 4) && (depth == alWrap((bdepth + 3)))) {
						ptok := alAt(nmst0, 8)
						k := alWrap((pc - 1))
						isBang := ((ptok == 1) &&
							(alWrap((ni - i)) >= 4) &&
							(alAt(s, alWrap((i + 1))) == 33) &&
							(k >= 0) &&
							(k < 60))
						um0 := alAt(nmst0, 7)
						um1 := func() any { if (alTruthy(isBang) && ((um0 & alWrap(alShl(1, k))) == 0)) { return (um0 | alWrap(alShl(1, k))) }; return um0 }()
						return alPut(alPut(nmst0, 7, um1), 8, alWrap((ptok + 1)))
					} else {
						return nmst0
					}
				}()
				nhst := func() any { if ((hst == 4) || (hst == 7) || (hst == 8) || (hst == 11)) { return hst }; return 0 }()
				return xalScanLoop(s, ni, n, depth, nil, nhst, hkind, hname, pc, defuns, ldefuns, topOrd, refs, nmst)
			}
		} else if ((c == 39) || (c == 96) || (c == 44)) {
			isSpl := ((c == 44) && (alWrap((i + 1)) < n) && (alAt(s, alWrap((i + 1))) == 64))
			ni := func() any { if alTruthy(isSpl) { return alWrap((i + 2)) }; return alWrap((i + 1)) }()
			var nrefs XalUniqStrSet = func() any { if alTruthy(isSpl) { return alPut(refs, "xa-std-proper-list-p", true) }; return refs }()
			mstS := func() any { if alTruthy(isSpl) { return func() any { if alTruthy(inMod) { return alPut(mst, 13, alPut(alAt(mst, 13), "xa-std-proper-list-p", true)) }; return alPut(mst, 12, alPut(alAt(mst, 12), "xa-std-proper-list-p", true)) }() }; return mst }()
			if (depth == bdepth) {
				return xalScanLoop(
					s,
					ni,
					n,
					depth,
					((c == 39) || (c == 96)),
					0,
					0,
					"",
					0,
					defuns,
					ldefuns,
					topOrd,
					nrefs,
					mstS,
				)
			} else if alTruthy(xalScanInHdrP(hst)) {
				d2, ld2, to2, nmst := xalRecFormDef(
	hkind,
	hname,
	pc,
	alAt(mstS, 7),
	func() any { if ((hst == 14) || (hst == 17)) { return alAt(mstS, 10) }; return 0 }(),
	mstS,
	defuns,
	ldefuns,
	topOrd,
)
				return xalScanLoop(s, ni, n, depth, nil, 0, 0, "", 0, d2, ld2, to2, nrefs, nmst)
			} else {
				nmst0 := func() any { if ((hst == 8) || (hst == 7)) { return xalPushDeclTok(mstS, alSub(s, i, ni)) }; return mstS }()
				nmst := func() any { if ((hst == 4) && (depth == alWrap((bdepth + 3)))) { return alPut(nmst0, 8, alWrap((alAt(nmst0, 8) + 1))) }; return nmst0 }()
				nhst := func() any { if ((hst == 4) || (hst == 7) || (hst == 8) || (hst == 11)) { return hst }; return 0 }()
				return xalScanLoop(s, ni, n, depth, nil, nhst, hkind, hname, pc, defuns, ldefuns, topOrd, nrefs, nmst)
			}
		} else if ((c == 35) && (alWrap((i + 1)) < n) && (alAt(s, alWrap((i + 1))) == 40)) {
			if (depth == bdepth) {
				return xalScanLoop(
					s,
					alWrap((i + 2)),
					n,
					alWrap((depth + 1)),
					nil,
					0,
					0,
					"",
					0,
					defuns,
					ldefuns,
					topOrd,
					refs,
					mst,
				)
			} else if alTruthy(xalScanInHdrP(hst)) {
				d2, ld2, to2, nmst := xalRecFormDef(
	hkind,
	hname,
	pc,
	alAt(mst, 7),
	func() any { if (hst == 17) { return alAt(mst, 10) }; return 0 }(),
	mst,
	defuns,
	ldefuns,
	topOrd,
)
				return xalScanLoop(
					s,
					alWrap((i + 2)),
					n,
					alWrap((depth + 1)),
					nil,
					0,
					0,
					"",
					0,
					d2,
					ld2,
					to2,
					refs,
					nmst,
				)
			} else {
				nmst0 := func() any { if ((hst == 7) || (hst == 8)) { return xalPushDeclTok(mst, "#(") }; return mst }()
				nmst := func() any { if ((hst == 4) && (depth == alWrap((bdepth + 3)))) { return alPut(nmst0, 8, alWrap((alAt(nmst0, 8) + 1))) }; return nmst0 }()
				nhst := func() any { if ((hst == 4) || (hst == 7) || (hst == 8) || (hst == 11)) { return hst }; return 0 }()
				return xalScanLoop(
					s,
					alWrap((i + 2)),
					n,
					alWrap((depth + 1)),
					nil,
					nhst,
					hkind,
					hname,
					pc,
					defuns,
					ldefuns,
					topOrd,
					refs,
					nmst,
				)
			}
		} else if (c == 40) {
			if (depth == bdepth) {
				if alTruthy(tq) {
					return xalScanLoop(
						s,
						alWrap((i + 1)),
						n,
						alWrap((depth + 1)),
						nil,
						0,
						0,
						"",
						0,
						defuns,
						ldefuns,
						topOrd,
						refs,
						mst,
					)
				} else {
					return xalScanLoop(
						s,
						alWrap((i + 1)),
						n,
						alWrap((depth + 1)),
						nil,
						1,
						0,
						"",
						0,
						defuns,
						ldefuns,
						topOrd,
						refs,
						mst,
					)
				}
			} else if ((depth == alWrap((bdepth + 1))) && (hst == 2)) {
				return xalScanLoop(
					s,
					alWrap((i + 1)),
					n,
					alWrap((depth + 1)),
					nil,
					15,
					hkind,
					"",
					0,
					defuns,
					ldefuns,
					topOrd,
					refs,
					alPut(alPut(alPut(mst, 7, 0), 8, 0), 10, 0),
				)
			} else if ((depth == alWrap((bdepth + 2))) && (hst == 16)) {
				return xalScanLoop(
					s,
					alWrap((i + 1)),
					n,
					alWrap((depth + 1)),
					nil,
					18,
					hkind,
					hname,
					0,
					defuns,
					ldefuns,
					topOrd,
					refs,
					mst,
				)
			} else if ((depth == alWrap((bdepth + 1))) && (hst == 3)) {
				return xalScanLoop(
					s,
					alWrap((i + 1)),
					n,
					alWrap((depth + 1)),
					nil,
					4,
					hkind,
					hname,
					0,
					defuns,
					ldefuns,
					topOrd,
					refs,
					alPut(alPut(alPut(mst, 7, 0), 8, 0), 10, 0),
				)
			} else if ((depth == alWrap((bdepth + 2))) && (hst == 4)) {
				return xalScanLoop(
					s,
					alWrap((i + 1)),
					n,
					alWrap((depth + 1)),
					nil,
					4,
					hkind,
					hname,
					alWrap((pc + 1)),
					defuns,
					ldefuns,
					topOrd,
					refs,
					alPut(mst, 8, 0),
				)
			} else if ((depth == alWrap((bdepth + 1))) && ((hst == 9) || (hst == 12))) {
				return xalScanLoop(
					s,
					alWrap((i + 1)),
					n,
					alWrap((depth + 1)),
					nil,
					13,
					hkind,
					hname,
					pc,
					defuns,
					ldefuns,
					topOrd,
					refs,
					alPut(mst, 10, 0),
				)
			} else if ((depth == alWrap((bdepth + 1))) && (hst == 10)) {
				return xalScanLoop(
					s,
					alWrap((i + 1)),
					n,
					alWrap((depth + 1)),
					nil,
					11,
					hkind,
					hname,
					pc,
					defuns,
					ldefuns,
					topOrd,
					refs,
					mst,
				)
			} else if ((hst == 13) || (hst == 14) || (hst == 17)) {
				d2, ld2, to2, nmst := xalRecFormDef(
	hkind,
	hname,
	pc,
	alAt(mst, 7),
	func() any { if (hst == 17) { return alAt(mst, 10) }; return 0 }(),
	mst,
	defuns,
	ldefuns,
	topOrd,
)
				return xalScanLoop(
					s,
					alWrap((i + 1)),
					n,
					alWrap((depth + 1)),
					nil,
					0,
					0,
					"",
					0,
					d2,
					ld2,
					to2,
					refs,
					nmst,
				)
			} else {
				nmst0 := func() any { if ((hst == 7) || (hst == 8)) { return xalPushDeclTok(mst, "(") }; return mst }()
				nmst := func() any { if ((hst == 4) && (depth == alWrap((bdepth + 3)))) { return alPut(nmst0, 8, alWrap((alAt(nmst0, 8) + 1))) }; return nmst0 }()
				nhst := func() any { if ((hst == 4) || (hst == 7) || (hst == 8) || (hst == 11)) { return hst }; return 0 }()
				return xalScanLoop(
					s,
					alWrap((i + 1)),
					n,
					alWrap((depth + 1)),
					nil,
					nhst,
					hkind,
					hname,
					pc,
					defuns,
					ldefuns,
					topOrd,
					refs,
					nmst,
				)
			}
		} else if (c == 41) {
			if (depth == 0) {
				return xalScanLoop(s, alWrap((i + 1)), n, 0, nil, 0, 0, "", 0, defuns, ldefuns, topOrd, refs, mst)
			} else if ((depth == 1) && alTruthy(inMod)) {
				d2, ld2, to2, u2, c2 := xalFinalizeModDefsLoop(
	curMod,
	alAt(mst, 1),
	reverse(alAt(mst, 2)),
	defuns,
	ldefuns,
	topOrd,
	alAt(mst, 9),
	alAt(mst, 11),
)
				tr2 := xalFlushModRefs(mst)
				nmst := alPut(alPut(alPut(alPut(alPut(alPut(alPut(alPut(alPut(alPut(mst, 0, ""), 1, map[any]any{}), 2, nil), 7, 0), 8, 0), 9, u2), 10, 0), 11, c2), 12, tr2), 13, map[any]any{})
				return xalScanLoop(s, alWrap((i + 1)), n, 0, nil, 0, 0, "", 0, d2, ld2, to2, refs, nmst)
			} else if ((depth == alWrap((bdepth + 2))) && (hst == 16)) {
				return xalScanLoop(
					s,
					alWrap((i + 1)),
					n,
					alWrap((depth - 1)),
					nil,
					3,
					hkind,
					hname,
					0,
					defuns,
					ldefuns,
					topOrd,
					refs,
					alPut(alPut(alPut(mst, 7, 0), 8, 0), 10, 0),
				)
			} else if ((depth == alWrap((bdepth + 3))) && (hst == 18)) {
				return xalScanLoop(
					s,
					alWrap((i + 1)),
					n,
					alWrap((depth - 1)),
					nil,
					16,
					hkind,
					hname,
					0,
					defuns,
					ldefuns,
					topOrd,
					refs,
					mst,
				)
			} else if ((depth == alWrap((bdepth + 2))) && (hst == 4)) {
				return xalScanLoop(
					s,
					alWrap((i + 1)),
					n,
					alWrap((depth - 1)),
					nil,
					9,
					hkind,
					hname,
					pc,
					defuns,
					ldefuns,
					topOrd,
					refs,
					alPut(mst, 10, 0),
				)
			} else if ((depth == alWrap((bdepth + 1))) && ((hst == 9) || (hst == 10) || (hst == 12) || (hst == 17))) {
				d2, ld2, to2, nmst := xalRecFormDef(hkind, hname, pc, alAt(mst, 7), 0, mst, defuns, ldefuns, topOrd)
				return xalScanLoop(
					s,
					alWrap((i + 1)),
					n,
					alWrap((depth - 1)),
					nil,
					0,
					0,
					"",
					0,
					d2,
					ld2,
					to2,
					refs,
					nmst,
				)
			} else if ((depth == alWrap((bdepth + 2))) && ((hst == 13) || (hst == 14))) {
				cm := func() any { if (hst == 14) { return alAt(mst, 10) }; return 0 }()
				if (cm > 0) {
					return xalScanLoop(
						s,
						alWrap((i + 1)),
						n,
						alWrap((depth - 1)),
						nil,
						17,
						hkind,
						hname,
						pc,
						defuns,
						ldefuns,
						topOrd,
						refs,
						alPut(mst, 10, cm),
					)
				} else {
					d2, ld2, to2, nmst := xalRecFormDef(hkind, hname, pc, alAt(mst, 7), 0, mst, defuns, ldefuns, topOrd)
					return xalScanLoop(
						s,
						alWrap((i + 1)),
						n,
						alWrap((depth - 1)),
						nil,
						0,
						0,
						"",
						0,
						d2,
						ld2,
						to2,
						refs,
						nmst,
					)
				}
			} else {
				nd := alWrap((depth - 1))
				inDecl := ((hst == 6) || (hst == 7) || (hst == 8))
				nmst := func() any { if alTruthy(inDecl) { return xalPushDeclTok(mst, ")") }; return mst }()
				nhst := func() any {
					if ((hst == 4) && (nd >= alWrap((bdepth + 2)))) {
						return 4
					} else if (hst == 11) {
						if (nd >= alWrap((bdepth + 2))) {
							return 11
						} else {
							return 12
						}
					} else if ((hst == 7) && (nd >= alWrap((bdepth + 1)))) {
						return 7
					} else if ((hst == 8) && (nd >= alWrap((bdepth + 1)))) {
						return 8
					} else {
						return 0
					}
				}()
				return xalScanLoop(
					s,
					alWrap((i + 1)),
					n,
					nd,
					nil,
					nhst,
					hkind,
					hname,
					pc,
					defuns,
					ldefuns,
					topOrd,
					refs,
					nmst,
				)
			}
		} else {
			e, hasUp := func() any { if (c == 124) { return alValues(xalSkipBarSym(s, alWrap((i + 1)), n), nil) }; return xalScanLispAtom(s, alWrap((i + 1)), n, ((c >= 65) && (c <= 90))) }()
			isDot := ((alWrap((e - i)) == 1) && (c == 46))
			isInt := alAnd(
				(!alTruthy(isDot)),
				func() any {
					return alAnd(((c == 45) || ((c >= 48) && (c <= 57))), func() any { return xalIsIntSlice(s, i, e) })
				},
			)
			isSym := ((!alTruthy(isDot)) && (!alTruthy(isInt)))
			rawTok := func() any { if (alTruthy(isSym) || (!(hst == 0))) { return func() any { if (c == 124) { return xalBarName(alSub(s, i, e)) }; return alSub(s, i, e) }() }; return "" }()
			tok := func() any { if alTruthy(hasUp) { return stringDowncase(rawTok) }; return rawTok }()
			isUspl := alAnd(isSym, func() any { return alEqual(tok, "unquote-splicing") })
			var nrefs0 XalUniqStrSet = func() any { if alTruthy(isSym) { return alPut(refs, tok, true) }; return refs }()
			var nrefs XalUniqStrSet = func() any { if alTruthy(isUspl) { return alPut(nrefs0, "xa-std-proper-list-p", true) }; return nrefs0 }()
			mstTr0 := func() any { if alTruthy(isSym) { return func() any { if alTruthy(inMod) { return alPut(mst, 13, alPut(alAt(mst, 13), tok, true)) }; return alPut(mst, 12, alPut(alAt(mst, 12), tok, true)) }() }; return mst }()
			mstTr := func() any { if alTruthy(isUspl) { return func() any { if alTruthy(inMod) { return alPut(mstTr0, 13, alPut(alAt(mstTr0, 13), "xa-std-proper-list-p", true)) }; return alPut(mstTr0, 12, alPut(alAt(mstTr0, 12), "xa-std-proper-list-p", true)) }() }; return mstTr0 }()
			if (depth == bdepth) {
				return xalScanLoop(s, e, n, depth, nil, 0, 0, "", 0, defuns, ldefuns, topOrd, nrefs, mstTr)
			} else if (hst == 1) {
				if (alEqual(tok, "defun") || alEqual(tok, "def")) {
					return xalScanLoop(s, e, n, depth, nil, 2, 1, "", 0, defuns, ldefuns, topOrd, nrefs, mstTr)
				} else if (alEqual(tok, "defun-local") || alEqual(tok, "def-")) {
					return xalScanLoop(s, e, n, depth, nil, 2, 2, "", 0, defuns, ldefuns, topOrd, nrefs, mstTr)
				} else if ((!alTruthy(inMod)) && alEqual(tok, "module")) {
					return xalScanLoop(s, e, n, depth, nil, 5, 0, "", 0, defuns, ldefuns, topOrd, nrefs, mstTr)
				} else if alEqual(tok, "import") {
					return xalScanLoop(
						s,
						e,
						n,
						depth,
						nil,
						6,
						0,
						"",
						0,
						defuns,
						ldefuns,
						topOrd,
						nrefs,
						xalDeclStart(mstTr, "import"),
					)
				} else if (alTruthy(inMod) && alEqual(tok, "export")) {
					return xalScanLoop(
						s,
						e,
						n,
						depth,
						nil,
						7,
						0,
						"",
						0,
						defuns,
						ldefuns,
						topOrd,
						nrefs,
						xalDeclStart(mstTr, "export"),
					)
				} else if (alEqual(tok, "struct") ||
					alEqual(tok, "defstruct") ||
					alEqual(tok, "data") ||
					alEqual(tok, "type") ||
					alEqual(tok, "trait") ||
					alEqual(tok, "impl") ||
					alEqual(tok, "defmacro") ||
					alEqual(tok, "extern-c") ||
					alEqual(tok, "export-c")) {
					return xalScanLoop(
						s,
						e,
						n,
						depth,
						nil,
						8,
						0,
						"",
						0,
						defuns,
						ldefuns,
						topOrd,
						nrefs,
						xalDeclStart(mstTr, tok),
					)
				} else {
					return xalScanLoop(s, e, n, depth, nil, 0, 0, "", 0, defuns, ldefuns, topOrd, nrefs, mstTr)
				}
			} else if (hst == 2) {
				if alTruthy(isInt) {
					return xalScanLoop(s, e, n, depth, nil, 0, 0, "", 0, defuns, ldefuns, topOrd, nrefs, mstTr)
				} else {
					return xalScanLoop(
						s,
						e,
						n,
						depth,
						nil,
						3,
						hkind,
						tok,
						0,
						defuns,
						ldefuns,
						topOrd,
						nrefs,
						alPut(alPut(alPut(mstTr, 7, 0), 8, 0), 10, 0),
					)
				}
			} else if (hst == 3) {
				if ((!(c == 124)) && alEqual(tok, "nil")) {
					return xalScanLoop(
						s,
						e,
						n,
						depth,
						nil,
						9,
						hkind,
						hname,
						0,
						defuns,
						ldefuns,
						topOrd,
						nrefs,
						alPut(alPut(alPut(mstTr, 7, 0), 8, 0), 10, 0),
					)
				} else {
					return xalScanLoop(s, e, n, depth, nil, 0, 0, "", 0, defuns, ldefuns, topOrd, nrefs, mstTr)
				}
			} else if (hst == 4) {
				if (depth == alWrap((bdepth + 2))) {
					npc := func() any { if (alTruthy(isSym) && (!(alEqual(tok, "&rest")))) { return alWrap((pc + 1)) }; return pc }()
					return xalScanLoop(s, e, n, depth, nil, 4, hkind, hname, npc, defuns, ldefuns, topOrd, nrefs, mstTr)
				} else {
					nmst := func() any {
						if (depth == alWrap((bdepth + 3))) {
							ptok := alAt(mstTr, 8)
							k := alWrap((pc - 1))
							isBang := alAnd(
								(ptok == 1),
								func() any {
									return alAnd(
										isSym,
										func() any {
											return ((alLen(tok) >= 2) && (alAt(tok, 0) == 33) && (k >= 0) && (k < 60))
										},
									)
								},
							)
							um0 := alAt(mstTr, 7)
							um1 := func() any { if (alTruthy(isBang) && ((um0 & alWrap(alShl(1, k))) == 0)) { return (um0 | alWrap(alShl(1, k))) }; return um0 }()
							return alPut(alPut(mstTr, 7, um1), 8, alWrap((ptok + 1)))
						} else if ((depth == alWrap((bdepth + 4))) &&
							alTruthy(isSym) &&
							(alEqual(tok, "!unique") ||
								alEqual(tok, "!vec") ||
								alEqual(tok, "!map") ||
								alEqual(tok, "!i64-vec") ||
								alEqual(tok, "!f64-vec") ||
								alEqual(tok, "!f32-vec") ||
								alEqual(tok, "!i32-vec") ||
								alEqual(tok, "!u8-vec")) &&
							(alAt(mstTr, 8) == 2)) {
							k := alWrap((pc - 1))
							um0 := alAt(mstTr, 7)
							um1 := func() any { if ((k >= 0) && (k < 60) && ((um0 & alWrap(alShl(1, k))) == 0)) { return (um0 | alWrap(alShl(1, k))) }; return um0 }()
							return alPut(mstTr, 7, um1)
						} else {
							return mstTr
						}
					}()
					return xalScanLoop(s, e, n, depth, nil, 4, hkind, hname, pc, defuns, ldefuns, topOrd, nrefs, nmst)
				}
			} else if (hst == 5) {
				if (alTruthy(isSym) && (!(alEqual(tok, "nil"))) && (!(alEqual(tok, "t")))) {
					nmst := alPut(alPut(alPut(alPut(alPut(mstTr, 0, tok), 1, map[any]any{}), 2, nil), 5, alPut(alAt(mstTr, 5), tok, true)), 13, map[any]any{})
					return xalScanLoop(s, e, n, depth, nil, 0, 0, "", 0, defuns, ldefuns, topOrd, nrefs, nmst)
				} else {
					return xalScanLoop(s, e, n, depth, nil, 0, 0, "", 0, defuns, ldefuns, topOrd, nrefs, mstTr)
				}
			} else if (hst == 6) {
				nmst0 := xalPushDeclTok(mstTr, tok)
				nmst := func() any { if (alTruthy(isSym) && (!(alEqual(tok, "nil"))) && (!(alEqual(tok, "t")))) { return alPut(nmst0, 4, alPut(alAt(nmst0, 4), tok, true)) }; return nmst0 }()
				return xalScanLoop(s, e, n, depth, nil, 8, 0, "", 0, defuns, ldefuns, topOrd, nrefs, nmst)
			} else if (hst == 7) {
				nmst0 := xalPushDeclTok(mstTr, tok)
				nmst := func() any {
					if (alTruthy(isSym) &&
						(depth == alWrap((bdepth + 1))) &&
						(!(alEqual(tok, "nil"))) &&
						(!(alEqual(tok, "t")))) {
						return alPut(nmst0, 1, alPut(alAt(nmst0, 1), tok, true))
					} else {
						return nmst0
					}
				}()
				return xalScanLoop(s, e, n, depth, nil, 7, 0, "", 0, defuns, ldefuns, topOrd, nrefs, nmst)
			} else if (hst == 8) {
				return xalScanLoop(
					s,
					e,
					n,
					depth,
					nil,
					8,
					0,
					"",
					0,
					defuns,
					ldefuns,
					topOrd,
					nrefs,
					xalPushDeclTok(mstTr, tok),
				)
			} else if (hst == 9) {
				if (alTruthy(isSym) && alEqual(tok, "->")) {
					return xalScanLoop(s, e, n, depth, nil, 10, hkind, hname, pc, defuns, ldefuns, topOrd, nrefs, mstTr)
				} else {
					cm := func() any { if alTruthy(isSym) { return xalCapTokMask(tok) }; return 0 }()
					if (cm > 0) {
						return xalScanLoop(
							s,
							e,
							n,
							depth,
							nil,
							17,
							hkind,
							hname,
							pc,
							defuns,
							ldefuns,
							topOrd,
							nrefs,
							alPut(mstTr, 10, cm),
						)
					} else {
						d2, ld2, to2, nmst := xalRecFormDef(hkind, hname, pc, alAt(mstTr, 7), 0, mstTr, defuns, ldefuns, topOrd)
						return xalScanLoop(s, e, n, depth, nil, 0, 0, "", 0, d2, ld2, to2, nrefs, nmst)
					}
				}
			} else if (hst == 10) {
				return xalScanLoop(s, e, n, depth, nil, 12, hkind, hname, pc, defuns, ldefuns, topOrd, nrefs, mstTr)
			} else if (hst == 11) {
				return xalScanLoop(s, e, n, depth, nil, 11, hkind, hname, pc, defuns, ldefuns, topOrd, nrefs, mstTr)
			} else if (hst == 12) {
				cm := func() any { if alTruthy(isSym) { return xalCapTokMask(tok) }; return 0 }()
				if (cm > 0) {
					return xalScanLoop(
						s,
						e,
						n,
						depth,
						nil,
						17,
						hkind,
						hname,
						pc,
						defuns,
						ldefuns,
						topOrd,
						nrefs,
						alPut(mstTr, 10, cm),
					)
				} else {
					d2, ld2, to2, nmst := xalRecFormDef(hkind, hname, pc, alAt(mstTr, 7), 0, mstTr, defuns, ldefuns, topOrd)
					return xalScanLoop(s, e, n, depth, nil, 0, 0, "", 0, d2, ld2, to2, nrefs, nmst)
				}
			} else if (hst == 13) {
				cm := func() any { if (alTruthy(isSym) && (alLen(tok) >= 2) && (alAt(tok, 0) == 33)) { return xalCapTokMask(tok) }; return -1 }()
				if (cm >= 0) {
					return xalScanLoop(
						s,
						e,
						n,
						depth,
						nil,
						14,
						hkind,
						hname,
						pc,
						defuns,
						ldefuns,
						topOrd,
						nrefs,
						alPut(mstTr, 10, cm),
					)
				} else {
					d2, ld2, to2, nmst := xalRecFormDef(hkind, hname, pc, alAt(mstTr, 7), 0, mstTr, defuns, ldefuns, topOrd)
					return xalScanLoop(s, e, n, depth, nil, 0, 0, "", 0, d2, ld2, to2, nrefs, nmst)
				}
			} else if (hst == 14) {
				cm := func() any { if alTruthy(isSym) { return (alAt(mstTr, 10) | xalCapTokMask(tok)) }; return alAt(mstTr, 10) }()
				return xalScanLoop(
					s,
					e,
					n,
					depth,
					nil,
					14,
					hkind,
					hname,
					pc,
					defuns,
					ldefuns,
					topOrd,
					nrefs,
					alPut(mstTr, 10, cm),
				)
			} else if (hst == 15) {
				if (!alTruthy(isSym)) {
					return xalScanLoop(s, e, n, depth, nil, 0, 0, "", 0, defuns, ldefuns, topOrd, nrefs, mstTr)
				} else {
					return xalScanLoop(
						s,
						e,
						n,
						depth,
						nil,
						16,
						hkind,
						tok,
						0,
						defuns,
						ldefuns,
						topOrd,
						nrefs,
						alPut(alPut(alPut(mstTr, 7, 0), 8, 0), 10, 0),
					)
				}
			} else if (hst == 16) {
				if alTruthy(isSym) {
					return xalScanLoop(s, e, n, depth, nil, 16, hkind, hname, 0, defuns, ldefuns, topOrd, nrefs, mstTr)
				} else {
					return xalScanLoop(s, e, n, depth, nil, 0, 0, "", 0, defuns, ldefuns, topOrd, nrefs, mstTr)
				}
			} else if (hst == 18) {
				if alTruthy(isSym) {
					return xalScanLoop(s, e, n, depth, nil, 18, hkind, hname, 0, defuns, ldefuns, topOrd, nrefs, mstTr)
				} else {
					return xalScanLoop(s, e, n, depth, nil, 0, 0, "", 0, defuns, ldefuns, topOrd, nrefs, mstTr)
				}
			} else if (hst == 17) {
				d2, ld2, to2, nmst := xalRecFormDef(hkind, hname, pc, alAt(mstTr, 7), alAt(mstTr, 10), mstTr, defuns, ldefuns, topOrd)
				return xalScanLoop(s, e, n, depth, nil, 0, 0, "", 0, d2, ld2, to2, nrefs, nmst)
			} else {
				return xalScanLoop(s, e, n, depth, nil, 0, 0, "", 0, defuns, ldefuns, topOrd, nrefs, mstTr)
			}
		}
	}
}

// Return the byte offset immediately after an optional Unix `#!` shebang line at offset 0 (0 if absent).
func xalSkipShebang(s string, n int64) int64 {
	if ((n >= 2) && (alAt(s, 0) == 35) && (alAt(s, 1) == 33)) {
		nl := bytesFindByte(s, 2, 10)
		if (nl < 0) {
			return n
		} else {
			return alWrap((nl + 1))
		}
	} else {
		return 0
	}
}

// Run the single-pass signature scanner over a source string to produce module/signature metadata.
func xalScanSigs(src string) []any {
	n := alLen(src)
	return xalScanLoop(
		src,
		xalSkipShebang(src, n),
		n,
		0,
		nil,
		0,
		0,
		"",
		0,
		map[any]any{},
		map[any]any{},
		nil,
		map[any]any{},
		[]any{
			"",
			map[any]any{},
			nil,
			map[any]any{},
			map[any]any{},
			map[any]any{},
			nil,
			0,
			0,
			map[any]any{},
			0,
			map[any]any{},
			map[any]any{},
			map[any]any{},
		},
	)
}

// Pack ordered (name . arity) public definitions into binary [u32 slen, name, u32 arity] records.
func xalPackTopOrdLoop(xs []XalStrIntPair, acc XalStrList) string {
	if (xs == nil) {
		if (acc == nil) {
			return ""
		} else {
			return bytesConcat(reverse(acc))
		}
	} else {
		p := alHead(xs)
		nm := alHead(p)
		ar := alTail(p)
		return xalPackTopOrdLoop(
			alTail(xs),
			alCons(bytesU32(ar), alCons(nm, alCons(bytesU32(alLen(nm)), acc))),
		)
	}
}

// Pack candidate external symbol references (excluding locally defined functions) for dependency resolution.
func xalPackExtCandsLoop(keys XalStrList, defuns XalIntMap, ldefuns XalIntMap, modRaw XalStrSet, topRefs XalStrSet, acc XalStrList) string {
	if (keys == nil) {
		if (acc == nil) {
			return ""
		} else {
			return bytesConcat(reverse(acc))
		}
	} else {
		k := alHead(keys)
		if (alHas(defuns, k) || alHas(ldefuns, k) || (alHas(modRaw, k) && (!(alHas(topRefs, k))))) {
			return xalPackExtCandsLoop(alTail(keys), defuns, ldefuns, modRaw, topRefs, acc)
		} else {
			return xalPackExtCandsLoop(
				alTail(keys),
				defuns,
				ldefuns,
				modRaw,
				topRefs,
				alCons(k, alCons(bytesU32(alLen(k)), acc)),
			)
		}
	}
}

// Pack referenced symbols pruned by local defuns/module-locals so XIF meta lookup still sees sibling type names.
func xalPackPrunedRefsLoop(keys XalStrList, defuns XalIntMap, ldefuns XalIntMap, modRaw XalStrSet, topRefs XalStrSet, acc XalStrList) string {
	if (keys == nil) {
		if (acc == nil) {
			return ""
		} else {
			return bytesConcat(reverse(acc))
		}
	} else {
		k := alHead(keys)
		if (alHas(defuns, k) || alHas(ldefuns, k) || (alHas(modRaw, k) && (!(alHas(topRefs, k))))) {
			return xalPackPrunedRefsLoop(
				alTail(keys),
				defuns,
				ldefuns,
				modRaw,
				topRefs,
				alCons(k, alCons(bytesU32(alLen(k)), acc)),
			)
		} else {
			return xalPackPrunedRefsLoop(alTail(keys), defuns, ldefuns, modRaw, topRefs, acc)
		}
	}
}

// Pack external module import names (excluding inline-defined modules) into binary records.
func xalPackImportsLoop(keys XalStrList, selfMods XalStrSet, acc XalStrList) string {
	if (keys == nil) {
		if (acc == nil) {
			return ""
		} else {
			return bytesConcat(reverse(acc))
		}
	} else {
		k := alHead(keys)
		if alHas(selfMods, k) {
			return xalPackImportsLoop(alTail(keys), selfMods, acc)
		} else {
			return xalPackImportsLoop(alTail(keys), selfMods, alCons(k, alCons(bytesU32(alLen(k)), acc)))
		}
	}
}

// Compact cached signature summary vec (11 slots: top-ord, ext-cands, imports, decls-h16, uniq-bin, cap-bin, pruned-refs):
// 0:size 1:mtime 2:sig-entry-hash 3:has-std-parse 4:top-ord-bin 5:ext-cands-bin 6:imports-bin 7:decls-h16 8:uniq-bin 9:cap-bin 10:pruned-refs-bin
// Scanner-semantics version mixed into XSG8 entry hashes and XPL2 plan keys; bump whenever xal-scan-sigs changes.
func xalSigScannerVer() string {
	return "xsg8-scan-v5"
}

// Mix the active signature scanner version with a source file's SHA-256 so scanner upgrades invalidate stale _sigs_v8.bin entries.
func xalSigEntryHash(srcHash16 string) string {
	return xalHash16Multi([]any{xalSigScannerVer(), srcHash16})
}

// Scan a source file inside a temporary arena and pack its 11-slot XSG8 cached signature summary vector.
func xalScanSummary(src string, sz any, mt any, hash16 string) []any {
	// with-arena
	sig := xalScanSigs(src)
	defuns := alAt(sig, 0)
	ldefuns := alAt(sig, 1)
	topOrd := alAt(sig, 2)
	refs := alAt(sig, 3)
	imports := alAt(sig, 4)
	selfMods := alAt(sig, 5)
	modRaw := alAt(sig, 6)
	dbin := alAt(sig, 7)
	ubin := xalPackU64Map(alAt(sig, 8))
	cbinCaps := xalPackU64Map(alAt(sig, 9))
	hasStd := (alHas(defuns, "xa-std-parse-lisp") || alHas(ldefuns, "xa-std-parse-lisp"))
	tbin := xalPackTopOrdLoop(topOrd, nil)
	refKeys := xalSortStrList(mapKeys(refs))
	cbin := xalPackExtCandsLoop(refKeys, defuns, ldefuns, modRaw, alAt(sig, 10), nil)
	pbin := xalPackPrunedRefsLoop(refKeys, defuns, ldefuns, modRaw, alAt(sig, 10), nil)
	ibin := xalPackImportsLoop(xalSortStrList(mapKeys(imports)), selfMods, nil)
	return []any{sz, mt, xalSigEntryHash(hash16), hasStd, tbin, cbin, ibin, dbin, ubin, cbinCaps, pbin}
}

// Binary Sig Cache (_sigs_v8.bin, magic "XSG8": zero-decode-loop O(1) entry slicing!)
// Serialize sorted signature cache map entries into the XSG8 binary blob.
func xalEncSigEntries(keys XalStrList, cmap XalVecMap, acc XalStrList) string {
	if (keys == nil) {
		return bytesConcat(reverse(acc))
	} else {
		p := alHead(keys)
		ent := alGet(cmap, p)
		sz := alAt(ent, 0)
		mt := alAt(ent, 1)
		h16 := alAt(ent, 2)
		hstd := func() any { if alTruthy(alAt(ent, 3)) { return 1 }; return 0 }()
		tbin := alAt(ent, 4)
		cbin := alAt(ent, 5)
		ibin := alAt(ent, 6)
		dbin := alAt(ent, 7)
		ubin := alAt(ent, 8)
		cpbin := alAt(ent, 9)
		pbin := alAt(ent, 10)
		a1 := alCons(p, alCons(bytesU32(alLen(p)), acc))
		__th_1 := alCons(bytesU32(hstd), alCons(h16, alCons(bytesU64(mt), alCons(bytesU64(sz), a1))))
		__th_2 := alCons(bytesU32(alLen(tbin)), __th_1)
		__th_3 := alCons(tbin, __th_2)
		__th_4 := alCons(bytesU32(alLen(cbin)), __th_3)
		__th_5 := alCons(cbin, __th_4)
		__th_6 := alCons(bytesU32(alLen(ibin)), __th_5)
		__th_7 := alCons(ibin, __th_6)
		__th_8 := alCons(bytesU32(alLen(dbin)), __th_7)
		__th_9 := alCons(dbin, __th_8)
		__th_10 := alCons(bytesU32(alLen(ubin)), __th_9)
		__th_11 := alCons(ubin, __th_10)
		__th_12 := alCons(bytesU32(alLen(cpbin)), __th_11)
		__th_13 := alCons(cpbin, __th_12)
		__th_14 := alCons(bytesU32(alLen(pbin)), __th_13)
		__th_15 := alCons(pbin, __th_14)
		return xalEncSigEntries(alTail(keys), cmap, __th_15)
	}
}

// Atomically write and HMAC-sign the _sigs_v8.bin (XSG8) signature cache file.
// !caps: (!io !fs)
func xalSaveSigCache(key string, cachePath string, cmap XalVecMap) bool {
	keys := xalSortStrList(mapKeys(cmap))
	hdr := []any{bytesU32(xalListLen(keys)), "XSG8"}
	blob := xalEncSigEntries(keys, cmap, hdr)
	return xalAtomicWriteAuth(key, blob, cachePath, 420, "sigs")
}

// Decode XSG8 binary signature cache entries into a path->summary-vector map with strict bounds checking.
func xalDecSigEntries(buf string, pos int64, n int64, rem int64, cmap XalUniqVecMap) XalUniqVecMap {
	if (rem <= 0) {
		if (pos == n) {
			return cmap
		} else {
			panic("Trailing bytes in XSG8 sig cache")
		}
	} else if (pos >= n) {
		panic("Truncated XSG8 sig cache")
	} else {
		p, p1 := xalReadStrAt(buf, pos)
		sz := xalReadU64At(buf, p1)
		mt := xalReadU64At(buf, alWrap((p1 + 8)))
		h16 := xalReadSliceAt(buf, alWrap((p1 + 16)), 64, "XSG8 hash16")
		hstd := (!(xalReadU32At(buf, alWrap((p1 + 80))) == 0))
		tl := xalReadU32At(buf, alWrap((p1 + 84)))
		t0 := alWrap((p1 + 88))
		tbin := xalReadSliceAt(buf, t0, tl, "XSG8 top-ord")
		t1 := alWrap((t0 + tl))
		cl := xalReadU32At(buf, t1)
		c0 := alWrap((t1 + 4))
		cbin := xalReadSliceAt(buf, c0, cl, "XSG8 ext-cands")
		c1 := alWrap((c0 + cl))
		il := xalReadU32At(buf, c1)
		i0 := alWrap((c1 + 4))
		ibin := xalReadSliceAt(buf, i0, il, "XSG8 imports")
		i1 := alWrap((i0 + il))
		dl := xalReadU32At(buf, i1)
		d0 := alWrap((i1 + 4))
		dbin := xalReadSliceAt(buf, d0, dl, "XSG8 decls")
		d1 := alWrap((d0 + dl))
		ul := xalReadU32At(buf, d1)
		u0 := alWrap((d1 + 4))
		ubin := xalReadSliceAt(buf, u0, ul, "XSG8 uniqs")
		u1 := alWrap((u0 + ul))
		cpl := xalReadU32At(buf, u1)
		cp0 := alWrap((u1 + 4))
		cpbin := xalReadSliceAt(buf, cp0, cpl, "XSG8 caps")
		cp1 := alWrap((cp0 + cpl))
		pl := xalReadU32At(buf, cp1)
		p0 := alWrap((cp1 + 4))
		pbin := xalReadSliceAt(buf, p0, pl, "XSG8 pruned-refs")
		p2 := alWrap((p0 + pl))
		return xalDecSigEntries(
			buf,
			p2,
			n,
			alWrap((rem - 1)),
			alPut(cmap, p, []any{sz, mt, h16, hstd, tbin, cbin, ibin, dbin, ubin, cpbin, pbin}),
		)
	}
}

// Authenticate via HMAC-SHA256 and decode the XSG8 signature cache, returning an empty map on miss.
// !caps: (!fs-ro !try)
func xalLoadSigCache(key string, cachePath string) XalVecMap {
	buf := xalReadAuthentic(key, cachePath)
	if (buf == nil) {
		return map[any]any{}
	} else if (alLen(buf) < 8) {
		panic("Truncated XSG8 sig cache header")
	} else if (!(alTruthy(stringEqAt(buf, 0, "XSG8")))) {
		panic("Invalid XSG8 sig cache header")
	} else {
		cnt := xalReadU32At(buf, 4)
		if ((cnt < 0) || (cnt > 1000000)) {
			panic("Invalid XSG8 sig cache entry count")
		} else {
			return xalDecSigEntries(buf, 8, alLen(buf), cnt, map[any]any{})
		}
	}
}

// Format externs alist
// Format extern signature alist entries (arity plus optional uniqueness and capability masks) as safely quoted S-expression strings.
func xalFmtExternItems(xs []XalStrAnyPair, acc XalStrList) XalStrList {
	if (xs == nil) {
		return reverse(acc)
	} else {
		e := alHead(xs)
		nm := formatSexp(alHead(e))
		v := alTail(e)
		item := func() any {
			if pairp(v) {
				ar := alHead(v)
				rest := alTail(v)
				if pairp(rest) {
					return bytesConcat([]any{"(", nm, " ", alStr(ar), " ", alStr(alHead(rest)), " . ", alStr(alTail(rest)), ")"})
				} else {
					return bytesConcat([]any{"(", nm, " ", alStr(ar), " . ", alStr(rest), ")"})
				}
			} else {
				return bytesConcat([]any{"(", nm, " . ", alStr(v), ")"})
			}
		}()
		return xalFmtExternItems(alTail(xs), alCons(item, acc))
	}
}

// Render the externs signature list written to temporary compiler externs files.
func xalFormatExterns(externs []XalStrAnyPair) string {
	if (externs == nil) {
		return "()\n"
	} else {
		return bytesConcat([]any{"(", stringJoin(xalFmtExternItems(externs, nil), " "), ")\n"})
	}
}

// Parse non-comment manifest lines, resolving each entry relative to CWD or the manifest directory.
// !caps: (!fs-ro !try)
func xalReadManifestLoop(text string, pos int64, n int64, manDir string, acc XalStrList) (any, any) {
	if (pos >= n) {
		return reverse(acc), nil
	} else {
		nl := bytesFindByte(text, pos, 10)
		rawEnd := func() any { if (nl < 0) { return n }; return nl }()
		nxt := func() any { if (nl < 0) { return n }; return alWrap((nl + 1)) }()
		l0 := xalSkipWsL(text, pos, rawEnd)
		l1 := xalTrimWsR(text, l0, rawEnd)
		if ((l0 >= l1) || (alAt(text, l0) == 35)) {
			return xalReadManifestLoop(text, nxt, n, manDir, acc)
		} else {
			line := alSub(text, l0, l1)
			if alTruthy(xalStatQuiet(line)) {
				return xalReadManifestLoop(text, nxt, n, manDir, alCons(line, acc))
			} else {
				rel := xalPathJoin(manDir, line)
				if alTruthy(xalStatQuiet(rel)) {
					return xalReadManifestLoop(text, nxt, n, manDir, alCons(rel, acc))
				} else {
					return nil, alCat("Manifest entry not found: ", line)
				}
			}
		}
	}
}

// Cross-file duplicate top-level definitions (`def`/`defun`/`def-`/`defun-local` directly at file level; forms inside
// `module` are namespaced and never collide) are a compile error in every build mode. Repeats inside one file keep
// their historical meaning (the later definition wins). Unparsable files are left to the compiler to diagnose.
// The linker gives each file its own scope for `def-`/`defun-local` helpers (a private helper may shadow a public name of
// another file inside its own unit), so only two PUBLIC definitions of one name in different files are an error here
// (the whole-program CLI path rejects private collisions too, since it has one flat scope).
// Extract (name . is-public) from a top-level def/defun/def-/defun-local form (plain or generic), or nil otherwise.
func xalDupDefName(f any) any {
	if (pairp(f) &&
		pairp(alTail(f)) &&
		symbolp(alHead(f)) &&
		(alEqual(alStr(alHead(f)), "def") ||
			alEqual(alStr(alHead(f)), "defun") ||
			alEqual(alStr(alHead(f)), "def-") ||
			alEqual(alStr(alHead(f)), "defun-local"))) {
		hdr := nth(1, f)
		nm := func() any {
			if symbolp(hdr) {
				return hdr
			} else if (pairp(hdr) && symbolp(alHead(hdr))) {
				return alHead(hdr)
			} else {
				return nil
			}
		}()
		if alTruthy(nm) {
			return alCons(alStr(nm), (alEqual(alStr(alHead(f)), "def") || alEqual(alStr(alHead(f)), "defun")))
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Parse and check a list of manifest source files for cross-file duplicate definitions.
// !caps: !fs-ro
func xalDupScanFiles(paths XalStrList, seen map[string]struct{ Head string; Tail any }, strict bool) any {
	if (paths == nil) {
		return nil
	} else {
		pr := xalDupParse(readFile(alHead(paths)))
		r := func() any { if alTruthy(alHead(pr)) { return xalDupMergeOne(xalDupExtractDefs(alTail(pr), nil), alHead(paths), seen, strict) }; return seen }()
		if stringp(r) {
			return r
		} else {
			return xalDupScanFiles(alTail(paths), r, strict)
		}
	}
}

// Parse Alien source via pure try-parse-lisp for duplicate-definition checking, returning (nil . nil) on parse error.
func xalDupParse(src string) struct{ Head bool; Tail []any } {
	r := tryParseLisp(src)
	if alEq(alAt(r, 0), alSym("ok")) {
		return alCons(true, alAt(r, 1))
	} else {
		return alCons(nil, nil)
	}
}

// Extract `(name . is-pub)` top-level definition entries from parsed forms in source order.
func xalDupExtractDefs(forms any, acc any) any {
	if (forms == nil) {
		return reverse(acc)
	} else {
		d := xalDupDefName(alHead(forms))
		return xalDupExtractDefs(
			alTail(forms),
			func() any { if alTruthy(d) { return alCons(d, acc) }; return acc }(),
		)
	}
}

// Skip a double-quoted string returning the index after its closing quote, or -1 if unterminated.
func xalDupSkipStr(s any, i any, n any) any {
	if (i >= n) {
		return -1
	} else {
		c := alAt(s, i)
		if (c == 34) {
			return alWrap((i + 1))
		} else if (c == 92) {
			if (alWrap((i + 1)) >= n) {
				return -1
			} else {
				return xalDupSkipStr(s, alWrap((i + 2)), n)
			}
		} else {
			return xalDupSkipStr(s, alWrap((i + 1)), n)
		}
	}
}

// Skip a '|...|' escaped symbol returning the index after its closing bar, or -1 if unterminated.
func xalDupSkipBar(s any, i any, n any) any {
	if (i >= n) {
		return -1
	} else {
		c := alAt(s, i)
		if (c == 124) {
			return alWrap((i + 1))
		} else if (c == 92) {
			if (alWrap((i + 1)) >= n) {
				return -1
			} else {
				return xalDupSkipBar(s, alWrap((i + 2)), n)
			}
		} else {
			return xalDupSkipBar(s, alWrap((i + 1)), n)
		}
	}
}

// Fast zero-AST depth-0 scanner extracting top-level `(def|defun|def-|defun-local name ...)` entries,
// returning `(t . defs)` or `(nil . nil)` when rare escapes, `#(`, dotted pairs, dangling quotes, or syntax require full `parse-lisp` fallback.
func xalDupFastLoop(s any, i any, n any, depth any, st any, isPub any, qp any, acc any) any {
	if (i >= n) {
		if ((depth == 0) && (!alTruthy(qp))) {
			return alCons(true, reverse(acc))
		} else {
			return alCons(nil, nil)
		}
	} else {
		c := alAt(s, i)
		if ((c == 32) || (c == 10) || (c == 9) || (c == 13)) {
			return xalDupFastLoop(s, bytesSkipWs(s, alWrap((i + 1))), n, depth, st, isPub, qp, acc)
		} else if (c < 32) {
			return alCons(nil, nil)
		} else if (c == 59) {
			nl := bytesFindByte(s, alWrap((i + 1)), 10)
			return xalDupFastLoop(
				s,
				func() any { if (nl < 0) { return n }; return alWrap((nl + 1)) }(),
				n,
				depth,
				st,
				isPub,
				qp,
				acc,
			)
		} else if (c == 34) {
			ni := xalDupSkipStr(s, alWrap((i + 1)), n)
			if (ni < 0) {
				return alCons(nil, nil)
			} else {
				return xalDupFastLoop(
					s,
					ni,
					n,
					depth,
					func() any { if ((st == 1) || (st == 2)) { return 0 }; return st }(),
					func() any { if ((st == 1) || (st == 2)) { return nil }; return isPub }(),
					nil,
					acc,
				)
			}
		} else if (c == 124) {
			if ((st == 1) || (st == 2)) {
				return alCons(nil, nil)
			} else {
				ni := xalDupSkipBar(s, alWrap((i + 1)), n)
				if (ni < 0) {
					return alCons(nil, nil)
				} else {
					return xalDupFastLoop(s, ni, n, depth, st, isPub, nil, acc)
				}
			}
		} else if ((c == 39) || (c == 96)) {
			if ((st == 1) || (st == 2) || (depth == 0)) {
				return alCons(nil, nil)
			} else {
				return xalDupFastLoop(s, alWrap((i + 1)), n, depth, st, isPub, true, acc)
			}
		} else if (c == 44) {
			if ((st == 1) || (st == 2) || (depth == 0)) {
				return alCons(nil, nil)
			} else {
				ni := func() any { if ((alWrap((i + 1)) < n) && (alAt(s, alWrap((i + 1))) == 64)) { return alWrap((i + 2)) }; return alWrap((i + 1)) }()
				return xalDupFastLoop(s, ni, n, depth, st, isPub, true, acc)
			}
		} else if ((c == 35) && (alWrap((i + 1)) < n) && (alAt(s, alWrap((i + 1))) == 40)) {
			return alCons(nil, nil)
		} else if (c == 40) {
			if (depth == 0) {
				return xalDupFastLoop(s, alWrap((i + 1)), n, 1, 1, nil, nil, acc)
			} else if (st == 2) {
				return alCons(nil, nil)
			} else {
				return xalDupFastLoop(s, alWrap((i + 1)), n, alWrap((depth + 1)), 0, nil, nil, acc)
			}
		} else if (c == 41) {
			if ((depth <= 0) || alTruthy(qp)) {
				return alCons(nil, nil)
			} else {
				return xalDupFastLoop(s, alWrap((i + 1)), n, alWrap((depth - 1)), 0, nil, nil, acc)
			}
		} else {
			e := bytesScanAtom(s, alWrap((i + 1)))
			if ((alWrap((e - i)) == 1) && (c == 46)) {
				return alCons(nil, nil)
			} else if (st == 1) {
				tok := stringDowncase(alSub(s, i, e))
				if (alEqual(tok, "def") || alEqual(tok, "defun")) {
					return xalDupFastLoop(s, e, n, depth, 2, true, nil, acc)
				} else if (alEqual(tok, "def-") || alEqual(tok, "defun-local")) {
					return xalDupFastLoop(s, e, n, depth, 2, nil, nil, acc)
				} else {
					return xalDupFastLoop(s, e, n, depth, 0, nil, nil, acc)
				}
			} else if (st == 2) {
				nm := stringDowncase(alSub(s, i, e))
				if ((alLen(nm) == 0) ||
					(c == 35) ||
					alEqual(nm, ".") ||
					alEqual(nm, "nil") ||
					((c >= 48) && (c <= 57)) ||
					(((c == 45) || (c == 43)) &&
						(alLen(nm) > 1) &&
						((alAt(s, alWrap((i + 1))) == 46) ||
							((alAt(s, alWrap((i + 1))) >= 48) && (alAt(s, alWrap((i + 1))) <= 57))))) {
					return alCons(nil, nil)
				} else {
					return xalDupFastLoop(s, e, n, depth, 0, nil, nil, alCons(alCons(nm, isPub), acc))
				}
			} else {
				return xalDupFastLoop(s, e, n, depth, 0, nil, nil, acc)
			}
		}
	}
}

// Extract top-level def entries using the zero-AST fast scanner, falling back to full `parse-lisp` on rare syntax.
// !caps: !try
func xalDupDefsForSrc(src any) any {
	n := alLen(src)
	start := xalSkipShebang(src, n)
	fr := xalDupFastLoop(src, start, n, 0, 0, nil, nil, nil)
	if alTruthy(alHead(fr)) {
		return alTail(fr)
	} else {
		pr := xalDupParse(src)
		if alTruthy(alHead(pr)) {
			return xalDupExtractDefs(alTail(pr), nil)
		} else {
			return nil
		}
	}
}

// Actor worker scanning manifest source files in parallel to extract top-level definition lists (catching I/O errors cleanly).
// !caps: (!fs-ro !actors !try)
func xalDupWorkerLoop(parent any) any {
	cont := func() any {
		__xar_msg := alRecv() // recv-match
		if (__xar_msg == nil) {
			return nil
		}
		job := __xar_msg
		_ = job
		src := xalReadInput(alTail(job))
		if (src == nil) {
			send(parent, []any{alSym("err"), self(), alHead(job), alCat("Cannot read ", alTail(job))})
		} else {
			send(parent, []any{alSym("ok"), self(), alHead(job), xalDupDefsForSrc(src)})
		}
		return true
	}()
	if alTruthy(cont) {
		return xalDupWorkerLoop(parent)
	} else {
		return nil
	}
}

// Spawn n actor workers for parallel duplicate-definition parsing.
// !caps: (!fs-ro !actors !try)
func xalSpawnDupWorkers(parent any, n any, acc any) any {
	if (n <= 0) {
		return acc
	} else {
		return xalSpawnDupWorkers(parent, alWrap((n - 1)), alCons(spawn(xalDupWorkerLoop, []any{parent}), acc))
	}
}

// Coordinator loop feeding indexed file paths to duplicate-scan workers, draining cleanly on worker errors.
// !caps: !actors
func xalDupPoolLoop(remJobs any, pending any, resMap any, firstErr any) (any, any) {
	if (pending <= 0) {
		return resMap, firstErr
	} else {
		msg := func() any {
			__xar_msg := alRecv() // recv-match
			if (alIsVec(__xar_msg) && (alLen(__xar_msg) == 4) && (alAt(__xar_msg, 0) == alSym("ok")) && true && true && true) {
				wpid := alAt(__xar_msg, 1)
				_ = wpid
				idx := alAt(__xar_msg, 2)
				_ = idx
				defs := alAt(__xar_msg, 3)
				_ = defs
				return []any{alSym("ok"), wpid, idx, defs}
			}
			if (alIsVec(__xar_msg) && (alLen(__xar_msg) == 4) && (alAt(__xar_msg, 0) == alSym("err")) && true && true && true) {
				wpid := alAt(__xar_msg, 1)
				_ = wpid
				idx := alAt(__xar_msg, 2)
				_ = idx
				err := alAt(__xar_msg, 3)
				_ = err
				return []any{alSym("err"), wpid, idx, err}
			}
			return nil
		}()
		tag := alAt(msg, 0)
		wpid := alAt(msg, 1)
		idx := alAt(msg, 2)
		val := alAt(msg, 3)
		nerr := func() any { if ((firstErr == nil) && alEq(tag, alSym("err"))) { return func() any { if stringp(val) { return val }; return formatSexp(val) }() }; return firstErr }()
		nmap := func() any { if alEq(tag, alSym("ok")) { return alPut(resMap, idx, val) }; return resMap }()
		if ((remJobs == nil) || (!(nerr == nil))) {
			send(wpid, nil)
			return xalDupPoolLoop(nil, alWrap((pending - 1)), nmap, nerr)
		} else {
			send(wpid, alHead(remJobs))
			return xalDupPoolLoop(alTail(remJobs), pending, nmap, nerr)
		}
	}
}

// Merge one file's extracted `(name . is-pub)` list into `seen`, returning an error string on collision. A source
// definition taking the `__xat_` namespace the trait lowering owns is refused outright: it would stand in for an
// impl helper or specialization another unit links against.
func xalDupMergeOne(defs any, path any, seen any, strict any) any {
	if (defs == nil) {
		return seen
	} else {
		d := alHead(defs)
		nm := alHead(d)
		prev := alGet(seen, nm)
		pubPath := func() any { if alTruthy(prev) { return alTail(prev) }; return nil }()
		if (stringFind(stringDowncase(nm), "__xat_", 0) >= 0) {
			return alCat("Link error: forbidden internal compiler name ", stringDowncase(nm), " in ", path, ": the __xat_ prefix is reserved for trait lowering")
		} else if (alTruthy(strict) && alTruthy(prev) && (!(alEqual(alHead(prev), path)))) {
			return alCat("Duplicate definition of ", nm, " (in ", alHead(prev), " and ", path, ")")
		} else if (alTruthy(alTail(d)) && alTruthy(pubPath) && (!(alEqual(pubPath, path)))) {
			return alCat("Duplicate definition of ", nm, " (in ", pubPath, " and ", path, ")")
		} else {
			return xalDupMergeOne(
				alTail(defs),
				path,
				alPut(seen, nm, alCons(func() any { if alTruthy(prev) { return alHead(prev) }; return path }(), func() any { if alTruthy(alTail(d)) { return alOr(pubPath, func() any { return path }) }; return pubPath }())),
				strict,
			)
		}
	}
}

// Merge per-file extracted definition lists in deterministic manifest order to detect cross-file duplicates.
func xalDupMergeAll(paths any, idx any, resMap any, seen any, strict any) any {
	if (paths == nil) {
		return nil
	} else {
		r := xalDupMergeOne(alGet(resMap, idx), alHead(paths), seen, strict)
		if stringp(r) {
			return r
		} else {
			return xalDupMergeAll(alTail(paths), alWrap((idx + 1)), resMap, r, strict)
		}
	}
}

// Check manifest source files for cross-file duplicate public definitions, reusing preloaded src-map and avoiding actor overhead on small manifests.
// !caps: (!fs-ro !try)
func xalDupScanSrcsSeq(paths any, idx any, srcMap any, seen any, strict any) any {
	if (paths == nil) {
		return nil
	} else {
		p := alHead(paths)
		cached := func() any { if alTruthy(srcMap) { return alGet(srcMap, idx) }; return nil }()
		src := alOr(cached, func() any { return xalReadInput(p) })
		if (src == nil) {
			return alCat("Cannot read source during duplicate check: ", p)
		} else {
			r := xalDupMergeOne(xalDupDefsForSrc(src), p, seen, strict)
			if stringp(r) {
				return r
			} else {
				return xalDupScanSrcsSeq(alTail(paths), alWrap((idx + 1)), srcMap, r, strict)
			}
		}
	}
}

// Check manifest source files for cross-file duplicate public definitions, fast-pathing in-memory src-map sequentially.
// !caps: (!fs-ro !actors !try)
func xalManifestDupErrWithSrcs(paths any, workers any, srcMap any) any {
	if ((!(srcMap == nil)) || (workers <= 1) || (paths == nil) || (alTail(paths) == nil)) {
		return xalDupScanSrcsSeq(paths, 0, srcMap, map[any]any{}, nil)
	} else {
		return xalManifestDupErrPar(paths, workers)
	}
}

// Check manifest source files for cross-file duplicate public definitions in parallel when workers > 1.
// !caps: (!fs-ro !actors !try)
func xalManifestDupErrPar(paths any, workers any) any {
	if ((workers <= 1) || (paths == nil) || (alTail(paths) == nil)) {
		return xalDupScanFiles(paths, map[any]any{}, nil)
	} else {
		jobs := xalMkIdxPathJobs(paths, 0, nil)
		nw := xalMin2(workers, xalListLen(jobs))
		pids := xalSpawnDupWorkers(self(), nw, nil)
		rem, pend := xalDispatchInit(pids, jobs, 0)
		resMap, werr := xalDupPoolLoop(rem, pend, map[any]any{}, nil)
		if (!(werr == nil)) {
			return alCat("Cannot read source during duplicate check: ", werr)
		} else {
			return xalDupMergeAll(paths, 0, resMap, map[any]any{}, nil)
		}
	}
}

// Read and resolve all source file paths from an Alien manifest file.
// !caps: (!fs-ro !try)
func xalReadManifest(manifestPath string) (any, any) {
	text := func() any { if (xalStatQuiet(manifestPath) == nil) { return nil }; return xalReadInput(manifestPath) }()
	if (text == nil) {
		return nil, alCat("Manifest file not found or unreadable: ", manifestPath)
	} else {
		return xalReadManifestLoop(text, 0, alLen(text), xalPathDirname(manifestPath), nil)
	}
}

// Construct the 64-byte ELF64 ET_EXEC header for x86-64 (EM_X86_64) or AArch64 (EM_AARCH64).
func xalPackEhdrArch(entryVa int64, isA64 bool) string {
	return bytesConcat(
		[]any{
			bytesByte(127),
			"ELF",
			bytesByte(2),
			bytesByte(1),
			bytesByte(1),
			bytesByte(0),
			bytesU64(0),
			bytesU32(func() any { if alTruthy(isA64) { return 11993090 }; return 4063234 }()),
			bytesU32(1),
			bytesU64(entryVa),
			bytesU64(64),
			bytesU64(0),
			bytesU32(0),
			bytesU32(3670080),
			bytesU32(2),
			bytesU32(0),
		},
	)
}

// Construct a 56-byte PT_LOAD ELF64 program header with explicit alignment (4 KiB x86-64, 64 KiB AArch64).
func xalPackPhdrAlign(flags int64, off int64, vaddr int64, filesz int64, memsz int64, palign int64) string {
	return bytesConcat(
		[]any{
			bytesU32(1),
			bytesU32(flags),
			bytesU64(off),
			bytesU64(vaddr),
			bytesU64(vaddr),
			bytesU64(filesz),
			bytesU64(memsz),
			bytesU64(palign),
		},
	)
}

// Register packed definitions into the symbol map, preserving wire order and offset diagnostics.
func xalRegDefsLoop(defsBin string, pos int64, n int64, baseVa int64, secLen int64, objId string, kind string, symVa XalIntMap) []any {
	if (pos >= n) {
		return []any{symVa, nil}
	} else if (alWrap((pos + 8)) > n) {
		panic("Truncated or malformed binary u32")
	} else {
		defOff := bytesU32At(defsBin, pos)
		slen := bytesU32At(defsBin, alWrap((pos + 4)))
		s0 := alWrap((pos + 8))
		s1 := alWrap((s0 + slen))
		if ((s1 > n) || (slen > 268435456)) {
			panic("Truncated or malformed binary def sym")
		} else {
			sym := alSub(defsBin, s0, s1)
			if (defOff > secLen) {
				return []any{
					nil,
					bytesConcat([]any{"Object ", objId, ": ", kind, " ", sym, " offset ", alStr(defOff), " out of range"}),
				}
			} else {
				return xalRegDefsLoop(
					defsBin,
					s1,
					n,
					baseVa,
					secLen,
					objId,
					kind,
					alPut(symVa, sym, alWrap((baseVa + defOff))),
				)
			}
		}
	}
}

// Register a section's packed global definitions into the global symbol-to-VA map.
func xalRegDefs(defsBin string, baseVa int64, secLen int64, meta []any, symVa XalIntMap) (any, any) {
	r := xalRegDefsLoop(defsBin, 0, alLen(defsBin), baseVa, secLen, alAt(meta, 0), alAt(meta, 1), symVa)
	return alAt(r, 0), alAt(r, 1)
}

// Index objects as (idx . obj)
func xalIdxList[A any](xs []A, idx int64, acc []struct{ Head int64; Tail A }) []struct{ Head int64; Tail A } {
	if (xs == nil) {
		return reverse(acc)
	} else {
		return xalIdxList(alTail(xs), alWrap((idx + 1)), alCons(alCons(idx, alHead(xs)), acc))
	}
}

// Detect and validate homogeneous target architecture across input objects
func xalDetectArchLoop(objs XalVecList, seenX64 bool, seenA64 bool) (any, any) {
	if (objs == nil) {
		if (alTruthy(seenX64) && alTruthy(seenA64)) {
			return nil, "Cannot link mixed x86-64 and aarch64 objects"
		} else {
			return seenA64, nil
		}
	} else {
		obj := alHead(objs)
		a64 := alVecGetOr(obj, 22, nil)
		nx64 := alOr(seenX64, func() any { return (!alTruthy(a64)) })
		na64 := alOr(seenA64, func() any { return a64 })
		if (alTruthy(nx64) && alTruthy(na64)) {
			return nil, "Cannot link mixed x86-64 and aarch64 objects"
		} else {
			return xalDetectArchLoop(alTail(objs), nx64, na64)
		}
	}
}

// Verify all input XaoObjects share one target architecture (x86-64 or aarch64), rejecting mixed links.
func xalDetectArch(objs XalVecList) any {
	return xalDetectArchLoop(objs, nil, nil)
}

// Collect matching `xa_top_<suffix>` symbols present in `sym-va` for each `xa_init_<suffix>` entry in object order.
func xalCollectTopSyms(initSyms any, symVa any, acc any) any {
	if (initSyms == nil) {
		return reverse(acc)
	} else {
		isym := alHead(initSyms)
		n := alLen(isym)
		if ((n >= 8) && alTruthy(stringEqAt(isym, 0, "xa_init_"))) {
			tsym := alCat("xa_top_", alSub(isym, 8, n))
			return xalCollectTopSyms(
				alTail(initSyms),
				symVa,
				func() any { if alTruthy(alGet(symVa, tsym)) { return alCons(tsym, acc) }; return acc }(),
			)
		} else {
			return xalCollectTopSyms(alTail(initSyms), symVa, acc)
		}
	}
}

// Pass 1a: Lay out .text & register global text_defs, recording per-idx text-off
func xalP1Text(iobjs []XalIdxObjPair, curOff int64, symVa XalIntMap, toffsMap XalIdxIntMap, initSymsRev XalStrList, rtRev []XalIdxObjPair, nonrtRev []XalIdxObjPair, isA64 bool, venCounts any) []any {
	if (iobjs == nil) {
		pad := xalAlignPad(curOff, 16)
		initOff := alWrap((curOff + pad))
		baseInitSyms := reverse(initSymsRev)
		topSyms := xalCollectTopSyms(baseInitSyms, symVa, nil)
		initSyms := func() any {
			if (topSyms == nil) {
				return baseInitSyms
			} else if alTruthy(alGet(symVa, "rt_freeze_const_globals")) {
				return append(baseInitSyms, alCons("rt_freeze_const_globals", topSyms))
			} else {
				return append(baseInitSyms, topSyms)
			}
		}()
		nInit := xalListLen(initSyms)
		symVa2 := alPut(symVa, "xa_init_program", alWrap((4194304 + initOff)))
		initEnd := func() any { if alTruthy(isA64) { return alWrap((initOff + alWrap((28 + alWrap((nInit * 4)))))) }; return alWrap((initOff + alWrap((10 + alWrap((nInit * 5)))))) }()
		nInitVen := func() any { if (alTruthy(isA64) && alTruthy(venCounts)) { return alMapGetOr(venCounts, -1, 0) }; return 0 }()
		codeend := alWrap((initEnd + alWrap((nInitVen * 16))))
		if (alTruthy(isA64) && (alWrap((codeend - initOff)) > 134217724)) {
			return []any{
				nil,
				nil,
				0,
				0,
				nil,
				nil,
				nil,
				"xa_init_program: AArch64 .text + veneers exceeds 134217724 bytes",
				0,
			}
		} else {
			return []any{
				toffsMap,
				initSyms,
				initOff,
				initEnd,
				symVa2,
				reverse(rtRev),
				reverse(nonrtRev),
				nil,
				codeend,
			}
		}
	} else {
		pair := alHead(iobjs)
		idx := alHead(pair)
		obj := alTail(pair)
		objId := alAt(obj, 0)
		initSym := alAt(obj, 1)
		isRt := alAt(obj, 2)
		tlen := alLen(alAt(obj, 3))
		tdefs := alAt(obj, 7)
		nVen := func() any { if (alTruthy(isA64) && alTruthy(venCounts)) { return alMapGetOr(venCounts, idx, 0) }; return 0 }()
		vbytes := alWrap((nVen * 16))
		if (alTruthy(isA64) && (!((tlen & 3) == 0))) {
			return []any{
				nil,
				nil,
				0,
				0,
				nil,
				nil,
				nil,
				alCat("Object ", objId, ": malformed AArch64 .text length (not a multiple of 4)"),
				0,
			}
		} else if (alTruthy(isA64) && (alWrap((tlen + vbytes)) > 134217724)) {
			return []any{
				nil,
				nil,
				0,
				0,
				nil,
				nil,
				nil,
				alCat("Object ", objId, ": AArch64 .text + veneers exceeds 134217724 bytes"),
				0,
			}
		} else {
			pad := xalAlignPad(curOff, 16)
			objOff := alWrap((curOff + pad))
			symVa2, err := xalRegDefs(tdefs, alWrap((4194304 + objOff)), tlen, []any{objId, "TEXT_DEF"}, symVa)
			if alTruthy(err) {
				return []any{nil, nil, 0, 0, nil, nil, nil, err, 0}
			} else {
				nInits := func() any {
					if (alTruthy(initSym) &&
						(!(alEqual(initSym, ""))) &&
						(!(alEqual(initSym, "NONE"))) &&
						(!(alEqual(initSym, "_start")))) {
						return alCons(initSym, initSymsRev)
					} else {
						return initSymsRev
					}
				}()
				nRt := func() any { if alTruthy(isRt) { return alCons(pair, rtRev) }; return rtRev }()
				nNrt := func() any { if alTruthy(isRt) { return nonrtRev }; return alCons(pair, nonrtRev) }()
				return xalP1Text(
					alTail(iobjs),
					alWrap((objOff + alWrap((tlen + vbytes)))),
					symVa2,
					alPut(toffsMap, idx, objOff),
					nInits,
					nRt,
					nNrt,
					isA64,
					venCounts,
				)
			}
		}
	}
}

// Start Pass 1a .text layout immediately after the 176-byte ELF64 header and two program headers.
func xalP1TextStart(iobjs []XalIdxObjPair, isA64 bool, venCounts any) []any {
	return xalP1Text(iobjs, 176, map[any]any{}, map[any]any{}, nil, nil, nil, isA64, venCounts)
}

// AArch64 per-object x16 veneer island planner (deduplicated by target VA per object)
// Reserve a 16-byte deduplicated x16 branch veneer slot when an AArch64 branch target exceeds threshold distance.
func xalA64AddVeneer(tva int64, vmap XalIdxIntMap, vlistRev XalIntList, nextVoff int64) (any, any, any) {
	if alTruthy(alGet(vmap, tva)) {
		return vmap, vlistRev, nextVoff
	} else {
		vva := alWrap((4194304 + nextVoff))
		return alPut(vmap, tva, vva), alCons(tva, vlistRev), alWrap((nextVoff + 16))
	}
}

// Test the inclusive veneer threshold in either direction without taking an absolute value.
func xalA64OutsideThresh(delta int64, thresh int64) bool {
	return ((delta >= thresh) || (delta <= alWrap((0 - thresh))))
}

// Pack the current text addresses for an object's external symbols. Zero means unresolved at layout time.
func xalA64TextVasLoop(bin string, pos int64, n int64, symVa XalIntMap, chunks XalStrList) string {
	if (pos >= n) {
		return bytesConcat(reverse(chunks))
	} else {
		sym, next := xalReadStrAt(bin, pos)
		va := alGet(symVa, sym)
		return xalA64TextVasLoop(
			bin,
			next,
			n,
			symVa,
			alCons(bytesU64(alOr(va, func() any { return 0 })), chunks),
		)
	}
}

// Plan out-of-range CALL26/JUMP26 veneer slots using one packed text-address lookup per branch.
func xalA64ScanObjRels(tr string, pos int64, rlen int64, textVa int64, textVas string, thresh int64, vmap XalIdxIntMap, vlistRev XalIntList, nextVoff int64) (any, any, any) {
	if (pos >= rlen) {
		return vmap, vlistRev, nextVoff
	} else {
		rawOff := bytesU32At(tr, pos)
		if (rawOff < 1073741824) {
			tc := bytesU32At(tr, alWrap((pos + 4)))
			tva := func() any {
				if (tc >= 2684354560) {
					return 0
				} else if (tc >= 2147483648) {
					return alWrap((textVa + (tc & 536870911)))
				} else if (tc < alShr(alLen(textVas), 3)) {
					return bytesU64At(textVas, alWrap(alShl(tc, 3)))
				} else {
					panic("Relocation symbol index out of bounds")
				}
			}()
			pc := alWrap((textVa + (rawOff & 536870911)))
			if ((!(tva == 0)) && alTruthy(xalA64OutsideThresh(alWrap((tva - pc)), thresh))) {
				vm2, vl2, nv2 := xalA64AddVeneer(tva, vmap, vlistRev, nextVoff)
				return xalA64ScanObjRels(tr, alWrap((pos + 8)), rlen, textVa, textVas, thresh, vm2, vl2, nv2)
			} else {
				return xalA64ScanObjRels(
					tr,
					alWrap((pos + 8)),
					rlen,
					textVa,
					textVas,
					thresh,
					vmap,
					vlistRev,
					nextVoff,
				)
			}
		} else {
			return xalA64ScanObjRels(
				tr,
				alWrap((pos + 8)),
				rlen,
				textVa,
				textVas,
				thresh,
				vmap,
				vlistRev,
				nextVoff,
			)
		}
	}
}

// Compute per-object AArch64 veneer tables and slot counts across all linked objects.
func xalA64ScanObjs(iobjs []XalIdxObjPair, toffsMap XalIdxIntMap, symVa XalIntMap, thresh int64, objVmaps map[int64]XalIdxIntMap, objVlists map[int64]XalIntList, venCounts XalIdxIntMap) (any, any, any) {
	if (iobjs == nil) {
		return objVmaps, objVlists, venCounts
	} else {
		pair := alHead(iobjs)
		idx := alHead(pair)
		obj := alTail(pair)
		tr := alAt(obj, 11)
		rlen := alLen(tr)
		if (rlen == 0) {
			return xalA64ScanObjs(alTail(iobjs), toffsMap, symVa, thresh, objVmaps, objVlists, venCounts)
		} else {
			rs := alAt(obj, 13)
			textVas := xalA64TextVasLoop(rs, 0, alLen(rs), symVa, nil)
			objOff := alGet(toffsMap, idx)
			venStart := alWrap((objOff + alLen(alAt(obj, 3))))
			vm2, vlRev, _nv2 := xalA64ScanObjRels(
	tr,
	0,
	rlen,
	alWrap((4194304 + objOff)),
	textVas,
	thresh,
	map[any]any{},
	nil,
	venStart,
)
			if (vlRev == nil) {
				return xalA64ScanObjs(alTail(iobjs), toffsMap, symVa, thresh, objVmaps, objVlists, venCounts)
			} else {
				vl := reverse(vlRev)
				return xalA64ScanObjs(
					alTail(iobjs),
					toffsMap,
					symVa,
					thresh,
					alPut(objVmaps, idx, vm2),
					alPut(objVlists, idx, vl),
					alPut(venCounts, idx, xalListLen(vl)),
				)
			}
		}
	}
}

// Scan synthesized xa_init_program AArch64 BL calls and reserve veneer slots for out-of-range init targets.
func xalA64ScanInits(initSyms XalStrList, curOff int64, symVa XalIntMap, thresh int64, vmap XalIdxIntMap, vlistRev XalIntList, nextVoff int64) (any, any, any) {
	if (initSyms == nil) {
		return vmap, vlistRev, nextVoff
	} else {
		tva := alGet(symVa, alHead(initSyms))
		pc := alWrap((4194304 + curOff))
		if (alTruthy(tva) && alTruthy(xalA64OutsideThresh(alWrap((tva - pc)), thresh))) {
			vm2, vl2, nv2 := xalA64AddVeneer(tva, vmap, vlistRev, nextVoff)
			return xalA64ScanInits(alTail(initSyms), alWrap((curOff + 4)), symVa, thresh, vm2, vl2, nv2)
		} else {
			return xalA64ScanInits(alTail(initSyms), alWrap((curOff + 4)), symVa, thresh, vmap, vlistRev, nextVoff)
		}
	}
}

// Plan all per-object and xa_init_program AArch64 veneers for the current .text layout iteration.
func xalCollectA64Veneers(iobjs []XalIdxObjPair, toffsMap XalIdxIntMap, symVa XalIntMap, initOff int64, initSyms XalStrList, initEnd int64, thresh int64) []any {
	objVmaps, objVlists, vc1 := xalA64ScanObjs(iobjs, toffsMap, symVa, thresh, map[any]any{}, map[any]any{}, map[any]any{})
	initVmap, initVlRev, codeend := xalA64ScanInits(initSyms, alWrap((initOff + 16)), symVa, thresh, map[any]any{}, nil, initEnd)
	initVl := reverse(initVlRev)
	vc2 := func() any { if (initVl == nil) { return vc1 }; return alPut(vc1, -1, xalListLen(initVl)) }()
	return []any{objVmaps, objVlists, initVmap, initVl, codeend, vc2}
}

// Check whether two fixnum-keyed maps hold equal values for every listed key.
func xalMapFxKeysEq(ks XalIntList, m1 XalIdxIntMap, m2 XalIdxIntMap) bool {
	if (ks == nil) {
		return true
	} else {
		k := alHead(ks)
		if alEqual(alGet(m1, k), alGet(m2, k)) {
			return xalMapFxKeysEq(alTail(ks), m1, m2)
		} else {
			panic("non-exhaustive")
		}
	}
}

// Test structural equality of two per-object veneer-count maps for fixed-point convergence.
func xalMapFxEq(m1 XalIdxIntMap, m2 XalIdxIntMap) bool {
	return ((alLen(m1) == alLen(m2)) && alTruthy(xalMapFxKeysEq(mapKeys(m1), m1, m2)))
}

// Iterate AArch64 .text layout and veneer planning (up to 64 rounds) until veneer counts reach a fixed point.
func xalP1LayoutA64Loop(iobjs []XalIdxObjPair, thresh int64, venCounts XalIdxIntMap, iter int64) []any {
	if (iter >= 64) {
		return []any{
			nil,
			nil,
			0,
			0,
			nil,
			nil,
			nil,
			nil,
			nil,
			nil,
			nil,
			0,
			"AArch64 veneer layout failed to converge",
		}
	} else {
		r := xalP1TextStart(iobjs, true, venCounts)
		err1 := alAt(r, 7)
		if alTruthy(err1) {
			return []any{nil, nil, 0, 0, nil, nil, nil, nil, nil, nil, nil, 0, err1}
		} else {
			toffsMap := alAt(r, 0)
			initSyms := alAt(r, 1)
			initOff := alAt(r, 2)
			initEnd := alAt(r, 3)
			symVa1 := alAt(r, 4)
			rtIobjs := alAt(r, 5)
			nonrtIobjs := alAt(r, 6)
			codeend0 := alAt(r, 8)
			vres := xalCollectA64Veneers(iobjs, toffsMap, symVa1, initOff, initSyms, initEnd, thresh)
			newVc := alAt(vres, 5)
			if alTruthy(xalMapFxEq(venCounts, newVc)) {
				return []any{
					toffsMap,
					initSyms,
					initOff,
					initEnd,
					symVa1,
					rtIobjs,
					nonrtIobjs,
					alAt(vres, 0),
					alAt(vres, 1),
					alAt(vres, 2),
					alAt(vres, 3),
					codeend0,
					nil,
				}
			} else {
				return xalP1LayoutA64Loop(iobjs, thresh, newVc, alWrap((iter + 1)))
			}
		}
	}
}

// Execute Pass 1a .text layout, running iterative veneer convergence on AArch64 or a single pass on x86-64.
func xalP1LayoutText(iobjs []XalIdxObjPair, isA64 bool, veneerThresh int64) []any {
	if alTruthy(isA64) {
		return xalP1LayoutA64Loop(iobjs, veneerThresh, map[any]any{}, 0)
	} else {
		r := xalP1TextStart(iobjs, nil, nil)
		return []any{
			alAt(r, 0),
			alAt(r, 1),
			alAt(r, 2),
			alAt(r, 3),
			alAt(r, 4),
			alAt(r, 5),
			alAt(r, 6),
			nil,
			nil,
			nil,
			nil,
			alAt(r, 8),
			alAt(r, 7),
		}
	}
}

// Pass 1b: Lay out cdata sections (registers ONLY non-xclo cdata defs; xclo defs resolve lazily!)
func xalP1CdataLoop(iobjs []XalIdxObjPair, curDlen int64, datavaddr int64, symVa XalIntMap, cvaMap XalIdxIntMap) []any {
	if (iobjs == nil) {
		return []any{curDlen, symVa, cvaMap, nil}
	} else {
		pair := alHead(iobjs)
		idx := alHead(pair)
		obj := alTail(pair)
		objId := alAt(obj, 0)
		clen := alLen(alAt(obj, 6))
		cdefs := alAt(obj, 10)
		crels := alAt(obj, 12)
		xdefs := alAt(obj, 15)
		if ((clen == 0) && (alLen(cdefs) == 0) && (alLen(xdefs) == 0) && (alLen(crels) == 0)) {
			return xalP1CdataLoop(alTail(iobjs), curDlen, datavaddr, symVa, alPut(cvaMap, idx, 0))
		} else {
			base := alWrap((curDlen + xalAlignPad(curDlen, 8)))
			cva := alWrap((datavaddr + base))
			symVa2, err := xalRegDefs(cdefs, cva, clen, []any{objId, "CDATA_DEF"}, symVa)
			if alTruthy(err) {
				return []any{0, nil, nil, err}
			} else {
				return xalP1CdataLoop(alTail(iobjs), alWrap((base + clen)), datavaddr, symVa2, alPut(cvaMap, idx, cva))
			}
		}
	}
}

// Lay out a group of objects' .cdata sections (8-byte aligned) and register non-xclo global symbols.
func xalP1Cdata(iobjs []XalIdxObjPair, curDlen int64, datavaddr int64, symVa XalIntMap, cvaMap XalIdxIntMap) (any, any, any, any) {
	r := xalP1CdataLoop(iobjs, curDlen, datavaddr, symVa, cvaMap)
	return alAt(r, 0), alAt(r, 1), alAt(r, 2), alAt(r, 3)
}

// Pass 1c: Lay out GDATA or MDATA sections, recording base VA per idx
func xalP1GmdataLoop(iobjs []XalIdxObjPair, byteSlot int64, defSlot int64, kind string, curDlen int64, datavaddr int64, symVa XalIntMap, vaMap XalIdxIntMap) []any {
	if (iobjs == nil) {
		return []any{curDlen, symVa, vaMap, nil}
	} else {
		pair := alHead(iobjs)
		idx := alHead(pair)
		obj := alTail(pair)
		objId := alAt(obj, 0)
		slen := alLen(alAt(obj, byteSlot))
		defs := alAt(obj, defSlot)
		if ((slen == 0) && (alLen(defs) == 0)) {
			return xalP1GmdataLoop(
				alTail(iobjs),
				byteSlot,
				defSlot,
				kind,
				curDlen,
				datavaddr,
				symVa,
				alPut(vaMap, idx, 0),
			)
		} else {
			base := alWrap((curDlen + xalAlignPad(curDlen, 8)))
			bva := alWrap((datavaddr + base))
			symVa2, err := xalRegDefs(defs, bva, slen, []any{objId, kind}, symVa)
			if alTruthy(err) {
				return []any{0, nil, nil, err}
			} else {
				return xalP1GmdataLoop(
					alTail(iobjs),
					byteSlot,
					defSlot,
					kind,
					alWrap((base + slen)),
					datavaddr,
					symVa2,
					alPut(vaMap, idx, bva),
				)
			}
		}
	}
}

// Lay out contiguous .gdata or .mdata sections across all objects and register their global symbol VAs.
func xalP1GmdataStart(iobjs []XalIdxObjPair, spec []any, curDlen int64, datavaddr int64, symVa XalIntMap) (any, any, any, any) {
	r := xalP1GmdataLoop(
		iobjs,
		alAt(spec, 0),
		alAt(spec, 1),
		alAt(spec, 2),
		curDlen,
		datavaddr,
		symVa,
		map[any]any{},
	)
	return alAt(r, 0), alAt(r, 1), alAt(r, 2), alAt(r, 3)
}

// Pass 1d: Single-pass direct exports collector (ZERO exp-map HAMT & ZERO sym-va lookups on local exports!)
// Decode a packed closure/cstring field into a resolved .cdata VA (requiring at least need bytes) or an external
// symbol string; an out-of-range local offset raises "<table> cdata offset out of range".
// local
func xalReadVaOrSym(bin string, pos int64, cdataVa int64, cdataLen int64, need int64, table string) any {
	off := xalReadU32At(bin, pos)
	if (off == 4294967295) {
		return xalReadStrAt(bin, alWrap((pos + 4)))
	} else if ((off < 0) || (alWrap((off + need)) > cdataLen)) {
		panic(alCat(table, " cdata offset out of range"))
	} else {
		return alValues(alWrap((cdataVa + off)), alWrap((pos + 4)))
	}
}

// Decode an EXPORT closure/cstring field into a resolved .cdata VA or an external symbol string.
func xalReadExpVaOrSym(bin string, pos int64, cdataVa int64, cdataLen int64, need int64) any {
	return xalReadVaOrSym(bin, pos, cdataVa, cdataLen, need, "export")
}

// Scan one object's packed EXPORT table, emitting fast-path 24-byte entries unless duplicates or external refs appear.
func xalCollectExpsObj(bin string, pos int64, n int64, cinfo XalIntPair, seen XalStrSet, dups XalVecMap, hasExt bool, nExps int64, chunks XalStrList) []any {
	if (pos >= n) {
		return []any{seen, dups, hasExt, nExps, chunks}
	} else {
		cdataVa := alHead(cinfo)
		cdataLen := alTail(cinfo)
		return xalBinds(
			(fn(p1)(xalReadStrAt(bin, pos)))(
				cloV(p2)(xalReadExpVaOrSym(bin, p1, cdataVa, cdataLen, 16)),
				cstrV(p3)(xalReadExpVaOrSym(bin, p2, cdataVa, cdataLen, 8)),
			),
			func() any {
				ar := xalU32ToI32(xalReadU32At(bin, p3))
				np := alWrap((p3 + 4))
				extNow := alOr(hasExt, func() any { return (stringp(cloV) || stringp(cstrV)) })
				if alTruthy(alGet(seen, fn)) {
					return xalCollectExpsObj(
						bin,
						np,
						n,
						cinfo,
						seen,
						alPut(dups, fn, []any{cloV, cstrV, ar}),
						extNow,
						nExps,
						nil,
					)
				} else {
					nseen := alPut(seen, fn, true)
					nch := func() any { if (alTruthy(extNow) || (alLen(dups) > 0)) { return nil }; return alCons(bytesU64(ar), alCons(bytesU64(cloV), alCons(bytesU64(cstrV), chunks))) }()
					return xalCollectExpsObj(bin, np, n, cinfo, nseen, dups, extNow, alWrap((nExps + 1)), nch)
				}
			}(),
		)
	}
}

// Pair an object's resolved .cdata base VA with its .cdata length for packed-table field decoding.
// local
func xalObjCinfo(cvaMap XalIdxIntMap, idx int64, obj []any) XalIntPair {
	return alCons(alGet(cvaMap, idx), alLen(alAt(obj, 6)))
}

// Return an object's packed BTBL section (slot 23), or "" for objects decoded from formats without one.
// local
func xalObjBtbl(obj []any) string {
	if (alLen(obj) > 23) {
		return alAt(obj, 23)
	} else {
		return ""
	}
}

// Build the 24-byte public xa_exports_table terminator (carrying BTBL magic 1112817986 when BTBL follows).
func xalExportsTermBytes(hasBtbl bool) string {
	if alTruthy(hasBtbl) {
		return bytesConcat([]any{bytesU64(0), bytesU64(1112817986), bytesU64(0)})
	} else {
		return xalZeros(24)
	}
}

// Collect all objects' exports in a single pass, producing finished xa_exports_table bytes on the fast path.
func xalCollectExpsAll(iobjs []XalIdxObjPair, cvaMap XalIdxIntMap, hasBtbl bool, seen XalStrSet, dups XalVecMap, hasExt bool, nExps int64, chunks XalStrList) []any {
	if (iobjs == nil) {
		fastBytes := func() any { if (alTruthy(hasExt) || (alLen(dups) > 0)) { return nil }; return bytesConcat(reverse(alCons(xalExportsTermBytes(hasBtbl), chunks))) }()
		return []any{nExps, dups, hasExt, fastBytes}
	} else {
		pair := alHead(iobjs)
		idx := alHead(pair)
		obj := alTail(pair)
		ebin := alAt(obj, 14)
		elen := alLen(ebin)
		if (elen == 0) {
			return xalCollectExpsAll(alTail(iobjs), cvaMap, hasBtbl, seen, dups, hasExt, nExps, chunks)
		} else {
			r := xalCollectExpsObj(
				ebin,
				0,
				elen,
				xalObjCinfo(cvaMap, idx, obj),
				seen,
				dups,
				hasExt,
				nExps,
				chunks,
			)
			return xalCollectExpsAll(
				alTail(iobjs),
				cvaMap,
				hasBtbl,
				alAt(r, 0),
				alAt(r, 1),
				alAt(r, 2),
				alAt(r, 3),
				alAt(r, 4),
			)
		}
	}
}

// Run the fast single-pass export collector and report duplicate/external flags for slow-path fallback.
func xalCollectExpsFast(iobjs []XalIdxObjPair, cvaMap XalIdxIntMap, hasBtbl bool) (any, any, any, any) {
	r := xalCollectExpsAll(iobjs, cvaMap, hasBtbl, map[any]any{}, map[any]any{}, nil, 0, nil)
	return alAt(r, 0), alAt(r, 1), alAt(r, 2), alAt(r, 3)
}

// Decode a BTBL closure/cstring field into a resolved .cdata VA or an external symbol string.
func xalReadBtblVaOrSym(bin string, pos int64, cdataVa int64, cdataLen int64, need int64) any {
	return xalReadVaOrSym(bin, pos, cdataVa, cdataLen, need, "btbl")
}

// Resolve a decoded field: local VAs pass through, external names map through sym-va (nil when unresolved).
// local
func xalFieldVa(v any, symVa XalIntMap) any {
	if stringp(v) {
		return alGet(symVa, v)
	} else {
		return v
	}
}

// Record v as a missing symbol (once, in first-seen order) when its resolved va is nil.
// local
func xalNoteMissing(v any, va any, mm XalStrSet, mr XalStrList) (any, any) {
	if (alTruthy(va) || alTruthy(alGet(mm, v))) {
		return mm, mr
	} else {
		return alPut(mm, v, true), alCons(v, mr)
	}
}

// Record the two fields of one table row as missing symbols, in the given order, when they did not resolve.
// local
func xalNoteMissing2(v1 any, va1 any, v2 any, va2 any, mm XalStrSet, mr XalStrList) any {
	mm1, mr1 := xalNoteMissing(v1, va1, mm, mr)
	return xalNoteMissing(v2, va2, mm1, mr1)
}

// Slow-path row emitter: append the resolved (tag clo cstr) u64 row, or record the unresolved fields as missing.
// Returns (values mm mr chunks); once any symbol is missing, rows are no longer accumulated.
// local
func xalSlowRow(tag int64, cv any, sv any, symVa XalIntMap, mm XalStrSet, mr XalStrList, chunks XalStrList) (any, any, any) {
	cloVa := xalFieldVa(cv, symVa)
	cstrVa := xalFieldVa(sv, symVa)
	if (alTruthy(cloVa) && alTruthy(cstrVa)) {
		return mm, mr, func() any { if alTruthy(mr) { return chunks }; return alCons(bytesU64(tag), alCons(bytesU64(cloVa), alCons(bytesU64(cstrVa), chunks))) }()
	} else {
		mm2, mr2 := xalNoteMissing2(sv, cstrVa, cv, cloVa, mm, mr)
		return mm2, mr2, chunks
	}
}

// Compute the non-user code barrier VA for one object (covering runtime, init/top/hooks, and veneers), or nil if none.
func xalObjBarrierVa(obj []any, idx int64, toffsMap XalIdxIntMap, isA64 bool, objVlists any) any {
	tlen := alLen(alAt(obj, 3))
	vlist := func() any { if (alTruthy(isA64) && alTruthy(objVlists)) { return alGet(objVlists, idx) }; return nil }()
	vbytes := func() any { if (vlist == nil) { return 0 }; return alWrap((xalListLen(vlist) * 16)) }()
	totTlen := alWrap((tlen + vbytes))
	ute := func() any { if (alLen(obj) > 24) { return alAt(obj, 24) }; return nil }()
	effUte := func() any {
		if (!(ute == nil)) {
			return ute
		} else if alTruthy(alAt(obj, 2)) {
			return 0
		} else if (vbytes > 0) {
			return tlen
		} else {
			return nil
		}
	}()
	if ((!(effUte == nil)) && (effUte < totTlen)) {
		return alWrap((4194304 + alWrap((alGet(toffsMap, idx) + effUte))))
	} else {
		return nil
	}
}

// Emit fixed-width local BTBL rows directly and fall back to the symbolic decoder for external fields.
func xalCollectBtblBin(bin string, pos int64, n int64, cinfo XalIntPair, hasExt bool, nBt int64, chunks XalStrList, zero string) []any {
	if (pos >= n) {
		return []any{hasExt, nBt, chunks}
	} else if (alWrap((pos + 8)) > n) {
		panic("Truncated or malformed binary u32")
	} else {
		clo := bytesU32At(bin, pos)
		name := bytesU32At(bin, alWrap((pos + 4)))
		cva := alHead(cinfo)
		clen := alTail(cinfo)
		if ((!(clo == 4294967295)) && (!(name == 4294967295))) {
			if ((alWrap((clo + 16)) > clen) || (name >= clen)) {
				panic("btbl cdata offset out of range")
			} else {
				nch := func() any { if alTruthy(hasExt) { return nil }; return alCons(zero, alCons(bytesU64(alWrap((cva + clo))), alCons(bytesU64(alWrap((cva + name))), chunks))) }()
				return xalCollectBtblBin(bin, alWrap((pos + 8)), n, cinfo, hasExt, alWrap((nBt + 1)), nch, zero)
			}
		} else {
			_clo, p1 := xalReadBtblVaOrSym(bin, pos, cva, clen, 16)
			_name, p2 := xalReadBtblVaOrSym(bin, p1, cva, clen, 1)
			return xalCollectBtblBin(bin, p2, n, cinfo, true, alWrap((nBt + 1)), nil, zero)
		}
	}
}

// Scan a legacy non-runtime object's EXPORT table as fallback BTBL entries when the object carries no BTBL section.
func xalCollectBtblExpFallback(bin string, pos int64, n int64, cinfo XalIntPair, hasExt bool, nBt int64, chunks XalStrList) []any {
	if (pos >= n) {
		return []any{hasExt, nBt, chunks}
	} else {
		cdataVa := alHead(cinfo)
		cdataLen := alTail(cinfo)
		return xalBinds(
			(_fn(p1)(xalReadStrAt(bin, pos)))(
				cloV(p2)(xalReadBtblVaOrSym(bin, p1, cdataVa, cdataLen, 16)),
				cstrV(p3)(xalReadBtblVaOrSym(bin, p2, cdataVa, cdataLen, 1)),
			),
			func() any {
				_chk := xalCheckRange(bin, p3, 4, "btbl fallback arity")
				extNow := alOr(hasExt, func() any { return (stringp(cloV) || stringp(cstrV)) })
				nch := func() any { if alTruthy(extNow) { return nil }; return alCons(bytesU64(0), alCons(bytesU64(cloV), alCons(bytesU64(cstrV), chunks))) }()
				return xalCollectBtblExpFallback(bin, alWrap((p3 + 4)), n, cinfo, extNow, alWrap((nBt + 1)), nch)
			}(),
		)
	}
}

// Collect all objects' BTBL entries and non-user code barriers in a single pass, building finished BTBL bytes on the fast path.
func xalCollectBtblAll(iobjs []XalIdxObjPair, cvaMap XalIdxIntMap, toffsMap XalIdxIntMap, isA64 bool, objVlists any, hasExt bool, nBt int64, chunks XalStrList) []any {
	if (iobjs == nil) {
		fastBytes := func() any {
			if (nBt == 0) {
				return ""
			} else if alTruthy(hasExt) {
				return nil
			} else {
				return bytesConcat(reverse(alCons(xalZeros(24), chunks)))
			}
		}()
		return []any{nBt, hasExt, fastBytes}
	} else {
		pair := alHead(iobjs)
		idx := alHead(pair)
		obj := alTail(pair)
		cinfo := xalObjCinfo(cvaMap, idx, obj)
		btbin := xalObjBtbl(obj)
		btlen := alLen(btbin)
		ebin := alAt(obj, 14)
		elen := alLen(ebin)
		r := func() any {
			if (btlen > 0) {
				return xalCollectBtblBin(btbin, 0, btlen, cinfo, hasExt, nBt, chunks, bytesU64(0))
			} else if ((!(alTruthy(alAt(obj, 2)))) && (elen > 0)) {
				return xalCollectBtblExpFallback(ebin, 0, elen, cinfo, hasExt, nBt, chunks)
			} else {
				return []any{hasExt, nBt, chunks}
			}
		}()
		ext1 := alAt(r, 0)
		n1 := alAt(r, 1)
		ch1 := alAt(r, 2)
		barVa := xalObjBarrierVa(obj, idx, toffsMap, isA64, objVlists)
		n2 := func() any { if alTruthy(barVa) { return alWrap((n1 + 1)) }; return n1 }()
		ch2 := func() any { if ((barVa == nil) || alTruthy(ext1)) { return ch1 }; return alCons(bytesU64(barVa), alCons(bytesU64(0), alCons(bytesU64(1), ch1))) }()
		return xalCollectBtblAll(alTail(iobjs), cvaMap, toffsMap, isA64, objVlists, ext1, n2, ch2)
	}
}

// Run the fast single-pass BTBL collector across all objects, returning entry count, external-ref flag, and optional finished bytes.
func xalCollectBtblFast(iobjs []XalIdxObjPair, cvaMap XalIdxIntMap, toffsMap XalIdxIntMap, isA64 bool, objVlists any) (any, any, any) {
	r := xalCollectBtblAll(iobjs, cvaMap, toffsMap, isA64, objVlists, nil, 0, nil)
	return alAt(r, 0), alAt(r, 1), alAt(r, 2)
}

// Pass 2a: Resolve external rel-syms-bin -> flat u64 VA string, with lazy xclo:* fallback!
// Resolve one object's interned external symbols into a packed u64 VA table, recording any missing symbols.
func xalResolveObjSymsLoop(bin string, pos int64, n int64, symVa XalIntMap, missMap XalStrSet, missRev XalStrList, vasRev XalStrList, hadMiss bool) []any {
	if (pos >= n) {
		return []any{
			func() any { if (vasRev == nil) { return "" }; return bytesConcat(reverse(vasRev)) }(),
			missMap,
			missRev,
			hadMiss,
		}
	} else {
		sym, npos := xalReadStrAt(bin, pos)
		va := alGet(symVa, sym)
		if alTruthy(va) {
			return xalResolveObjSymsLoop(
				bin,
				npos,
				n,
				symVa,
				missMap,
				missRev,
				alCons(bytesU64(va), vasRev),
				hadMiss,
			)
		} else if alTruthy(alGet(missMap, sym)) {
			return xalResolveObjSymsLoop(bin, npos, n, symVa, missMap, missRev, alCons(bytesU64(0), vasRev), true)
		} else {
			return xalResolveObjSymsLoop(
				bin,
				npos,
				n,
				symVa,
				alPut(missMap, sym, true),
				alCons(sym, missRev),
				alCons(bytesU64(0), vasRev),
				true,
			)
		}
	}
}

// Resolve an object's rel-syms binary against global sym-va and accumulate unresolved symbol names.
func xalResolveObj(rbin string, symVa XalIntMap, missMap XalStrSet, missRev XalStrList) (any, any, any, any) {
	r := xalResolveObjSymsLoop(rbin, 0, alLen(rbin), symVa, missMap, missRev, nil, nil)
	return alAt(r, 0), alAt(r, 1), alAt(r, 2), alAt(r, 3)
}

// Resolve external symbol VA tables for all objects, tracking which objects had unresolved symbols.
func xalResolveAllObjsLoop(iobjs []XalIdxObjPair, symVa XalIntMap, missMap XalStrSet, missRev XalStrList, vasMap XalIdxStrMap, missIobjs []XalIdxObjPair) []any {
	if (iobjs == nil) {
		return []any{vasMap, missMap, missRev, reverse(missIobjs)}
	} else {
		pair := alHead(iobjs)
		idx := alHead(pair)
		rbin := alAt(alTail(pair), 13)
		if (alLen(rbin) == 0) {
			return xalResolveAllObjsLoop(alTail(iobjs), symVa, missMap, missRev, alPut(vasMap, idx, ""), missIobjs)
		} else {
			vbin, mm2, mr2, hmiss := xalResolveObj(rbin, symVa, missMap, missRev)
			return xalResolveAllObjsLoop(
				alTail(iobjs),
				symVa,
				mm2,
				mr2,
				alPut(vasMap, idx, vbin),
				func() any { if alTruthy(hmiss) { return alCons(pair, missIobjs) }; return missIobjs }(),
			)
		}
	}
}

// Run Pass 2a symbol resolution across all objects to produce per-object VA tables and missing-symbol lists.
func xalResolveAllObjs(iobjs []XalIdxObjPair, symVa XalIntMap) (any, any, any, any) {
	r := xalResolveAllObjsLoop(iobjs, symVa, map[any]any{}, nil, map[any]any{}, nil)
	return alAt(r, 0), alAt(r, 1), alAt(r, 2), alAt(r, 3)
}

// Check whether any unresolved symbol starts with 'xclo:', triggering lazy closure symbol registration.
func xalHasXcloSym(syms XalStrList) bool {
	if (syms == nil) {
		return nil
	} else {
		s := alHead(syms)
		if ((alLen(s) >= 5) && alTruthy(stringEqAt(s, 0, "xclo:"))) {
			return true
		} else {
			return xalHasXcloSym(alTail(syms))
		}
	}
}

// Scan xclo-defs-bin in forward object order (last-defun-wins), inserting ONLY syms needed in need-map!
func xalScanXcloDefsLoop(xbin string, pos int64, n int64, cva int64, cdataLen int64, needMap XalStrSet, symVa XalIntMap) XalIntMap {
	if (pos >= n) {
		return symVa
	} else {
		off := xalReadU32At(xbin, pos)
		slen := xalReadU32At(xbin, alWrap((pos + 4)))
		s0 := alWrap((pos + 8))
		sym := xalReadSliceAt(xbin, s0, slen, "xclo def sym")
		s1 := alWrap((s0 + slen))
		if ((off < 0) || (alWrap((off + 16)) > cdataLen)) {
			panic("xclo def offset out of range")
		} else if alTruthy(alGet(needMap, sym)) {
			return xalScanXcloDefsLoop(xbin, s1, n, cva, cdataLen, needMap, alPut(symVa, sym, alWrap((cva + off))))
		} else {
			return xalScanXcloDefsLoop(xbin, s1, n, cva, cdataLen, needMap, symVa)
		}
	}
}

// Lazily register only the deferred xclo:* closure VAs actually referenced by relocations or exports.
func xalResolveLazyXclo(iobjs []XalIdxObjPair, cvaMap XalIdxIntMap, needMap XalStrSet, symVa XalIntMap) XalIntMap {
	if (iobjs == nil) {
		return symVa
	} else {
		pair := alHead(iobjs)
		idx := alHead(pair)
		obj := alTail(pair)
		xbin := alAt(obj, 15)
		xlen := alLen(xbin)
		if (xlen == 0) {
			return xalResolveLazyXclo(alTail(iobjs), cvaMap, needMap, symVa)
		} else {
			return xalResolveLazyXclo(
				alTail(iobjs),
				cvaMap,
				needMap,
				xalScanXcloDefsLoop(xbin, 0, xlen, alGet(cvaMap, idx), alLen(alAt(obj, 6)), needMap, symVa),
			)
		}
	}
}

// Re-resolve only objects that previously missed symbols after lazy xclo:* registration populates sym-va.
func xalReresolveMissedObjs(missIobjs []XalIdxObjPair, symVa XalIntMap, vasMap XalIdxStrMap, mm XalStrSet, mr XalStrList) (any, any, any) {
	if (missIobjs == nil) {
		return vasMap, mm, mr
	} else {
		pair := alHead(missIobjs)
		idx := alHead(pair)
		rbin := alAt(alTail(pair), 13)
		vbin, mm2, mr2, _hm := xalResolveObj(rbin, symVa, mm, mr)
		return xalReresolveMissedObjs(alTail(missIobjs), symVa, alPut(vasMap, idx, vbin), mm2, mr2)
	}
}

// Verify every symbol in a list (such as init_syms) is defined in sym-va, recording any missing entries.
func xalCheckSymList(syms XalStrList, symVa XalIntMap, missMap XalStrSet, missRev XalStrList) (any, any) {
	if (syms == nil) {
		return missMap, missRev
	} else {
		s := alHead(syms)
		if (alTruthy(alGet(symVa, s)) || alTruthy(alGet(missMap, s))) {
			return xalCheckSymList(alTail(syms), symVa, missMap, missRev)
		} else {
			return xalCheckSymList(alTail(syms), symVa, alPut(missMap, s, true), alCons(s, missRev))
		}
	}
}

// Collect any external string symbols referenced by exports (only called when has-ext=t)
func xalCollectExtExpObj(bin string, pos int64, n int64, cinfo XalIntPair, symVa XalIntMap, mm XalStrSet, mr XalStrList) []any {
	if (pos >= n) {
		return []any{mm, mr}
	} else {
		cdataVa := alHead(cinfo)
		cdataLen := alTail(cinfo)
		return xalBinds(
			(_fn(p1)(xalReadStrAt(bin, pos)))(
				cloV(p2)(xalReadExpVaOrSym(bin, p1, cdataVa, cdataLen, 16)),
				cstrV(p3)(xalReadExpVaOrSym(bin, p2, cdataVa, cdataLen, 8)),
			),
			func() any {
				_chk := xalCheckRange(bin, p3, 4, "export arity")
				mm2, mr2 := xalNoteMissing2(cloV, xalFieldVa(cloV, symVa), cstrV, xalFieldVa(cstrV, symVa), mm, mr)
				return xalCollectExtExpObj(bin, alWrap((p3 + 4)), n, cinfo, symVa, mm2, mr2)
			}(),
		)
	}
}

// Collect unresolved external closure/cstring symbols referenced by EXPORT tables across all objects.
func xalCollectExtExpAll(iobjs []XalIdxObjPair, cvaMap XalIdxIntMap, symVa XalIntMap, mm XalStrSet, mr XalStrList) (any, any) {
	if (iobjs == nil) {
		return mm, mr
	} else {
		pair := alHead(iobjs)
		idx := alHead(pair)
		obj := alTail(pair)
		ebin := alAt(obj, 14)
		elen := alLen(ebin)
		if (elen == 0) {
			return xalCollectExtExpAll(alTail(iobjs), cvaMap, symVa, mm, mr)
		} else {
			r := xalCollectExtExpObj(ebin, 0, elen, xalObjCinfo(cvaMap, idx, obj), symVa, mm, mr)
			return xalCollectExtExpAll(alTail(iobjs), cvaMap, symVa, alAt(r, 0), alAt(r, 1))
		}
	}
}

// Slow-path export table builder (only used when duplicate exports OR external export syms exist!)
// Preserves EXACT first-seen insertion order with last-defun-wins via tiny dups & dup-done maps!
func xalBuildExpsSlowObj(bin string, pos int64, n int64, cinfo XalIntPair, dups XalVecMap, dupDone XalStrSet, symVa XalIntMap, mm XalStrSet, mr XalStrList, chunks XalStrList) []any {
	if (pos >= n) {
		return []any{dupDone, mm, mr, chunks}
	} else {
		cdataVa := alHead(cinfo)
		cdataLen := alTail(cinfo)
		return xalBinds(
			(fn(p1)(xalReadStrAt(bin, pos)))(
				cloV(p2)(xalReadExpVaOrSym(bin, p1, cdataVa, cdataLen, 16)),
				cstrV(p3)(xalReadExpVaOrSym(bin, p2, cdataVa, cdataLen, 8)),
			),
			func() any {
				ar := xalU32ToI32(xalReadU32At(bin, p3))
				np := alWrap((p3 + 4))
				drec := alGet(dups, fn)
				if (alTruthy(drec) && alTruthy(alGet(dupDone, fn))) {
					return xalBuildExpsSlowObj(bin, np, n, cinfo, dups, dupDone, symVa, mm, mr, chunks)
				} else {
					ndone := func() any { if alTruthy(drec) { return alPut(dupDone, fn, true) }; return dupDone }()
					row := alOr(drec, func() any { return []any{cloV, cstrV, ar} })
					mm2, mr2, ch2 := xalSlowRow(alAt(row, 2), alAt(row, 0), alAt(row, 1), symVa, mm, mr, chunks)
					return xalBuildExpsSlowObj(bin, np, n, cinfo, dups, ndone, symVa, mm2, mr2, ch2)
				}
			}(),
		)
	}
}

// Build the null-terminated xa_exports_table on the slow path when duplicate exports or external refs exist.
func xalBuildExpsSlowAll(iobjs []XalIdxObjPair, cvaMap XalIdxIntMap, hasBtbl bool, dups XalVecMap, dupDone XalStrSet, symVa XalIntMap, mm XalStrSet, mr XalStrList, chunks XalStrList) []any {
	if (iobjs == nil) {
		return []any{
			func() any { if alTruthy(mr) { return "" }; return bytesConcat(reverse(alCons(xalExportsTermBytes(hasBtbl), chunks))) }(),
			mm,
			mr,
		}
	} else {
		pair := alHead(iobjs)
		idx := alHead(pair)
		obj := alTail(pair)
		ebin := alAt(obj, 14)
		elen := alLen(ebin)
		if (elen == 0) {
			return xalBuildExpsSlowAll(alTail(iobjs), cvaMap, hasBtbl, dups, dupDone, symVa, mm, mr, chunks)
		} else {
			r := xalBuildExpsSlowObj(
				ebin,
				0,
				elen,
				xalObjCinfo(cvaMap, idx, obj),
				dups,
				dupDone,
				symVa,
				mm,
				mr,
				chunks,
			)
			return xalBuildExpsSlowAll(
				alTail(iobjs),
				cvaMap,
				hasBtbl,
				dups,
				alAt(r, 0),
				symVa,
				alAt(r, 1),
				alAt(r, 2),
				alAt(r, 3),
			)
		}
	}
}

// Entrypoint for slow-path xa_exports_table construction preserving first-seen order with last-definition-wins.
func xalBuildExpsSlow(iobjs []XalIdxObjPair, cfg []any, symVa XalIntMap, mm XalStrSet, mr XalStrList) (any, any, any) {
	r := xalBuildExpsSlowAll(
		iobjs,
		alAt(cfg, 0),
		alAt(cfg, 2),
		alAt(cfg, 1),
		map[any]any{},
		symVa,
		mm,
		mr,
		nil,
	)
	return alAt(r, 0), alAt(r, 1), alAt(r, 2)
}

// Collect unresolved external closure/cstring symbols from one object's packed BTBL section.
func xalCollectExtBtblBin(bin string, pos int64, n int64, cinfo XalIntPair, symVa XalIntMap, mm XalStrSet, mr XalStrList) []any {
	if (pos >= n) {
		return []any{mm, mr}
	} else {
		cdataVa := alHead(cinfo)
		cdataLen := alTail(cinfo)
		return xalBinds(
			(cloV(p1)(xalReadBtblVaOrSym(bin, pos, cdataVa, cdataLen, 16)))(
				cstrV(p2)(xalReadBtblVaOrSym(bin, p1, cdataVa, cdataLen, 1)),
				mm2(mr2)(xalNoteMissing2(cloV, xalFieldVa(cloV, symVa), cstrV, xalFieldVa(cstrV, symVa), mm, mr)),
			),
			xalCollectExtBtblBin(bin, p2, n, cinfo, symVa, mm2, mr2),
		)
	}
}

// Collect unresolved external closure/cstring symbols referenced by BTBL entries across all objects.
func xalCollectExtBtblAll(iobjs []XalIdxObjPair, cvaMap XalIdxIntMap, symVa XalIntMap, mm XalStrSet, mr XalStrList) (any, any) {
	if (iobjs == nil) {
		return mm, mr
	} else {
		pair := alHead(iobjs)
		idx := alHead(pair)
		obj := alTail(pair)
		cinfo := xalObjCinfo(cvaMap, idx, obj)
		btbin := xalObjBtbl(obj)
		btlen := alLen(btbin)
		ebin := alAt(obj, 14)
		elen := alLen(ebin)
		if (btlen > 0) {
			r := xalCollectExtBtblBin(btbin, 0, btlen, cinfo, symVa, mm, mr)
			return xalCollectExtBtblAll(alTail(iobjs), cvaMap, symVa, alAt(r, 0), alAt(r, 1))
		} else if ((!(alTruthy(alAt(obj, 2)))) && (elen > 0)) {
			r := xalCollectExtExpObj(ebin, 0, elen, cinfo, symVa, mm, mr)
			return xalCollectExtBtblAll(alTail(iobjs), cvaMap, symVa, alAt(r, 0), alAt(r, 1))
		} else {
			return xalCollectExtBtblAll(alTail(iobjs), cvaMap, symVa, mm, mr)
		}
	}
}

// Resolve and emit one object's packed BTBL records on the slow path (when external symbol refs exist).
func xalBuildBtblSlowBin(bin string, pos int64, n int64, cinfo XalIntPair, symVa XalIntMap, mm XalStrSet, mr XalStrList, chunks XalStrList) []any {
	if (pos >= n) {
		return []any{mm, mr, chunks}
	} else {
		cdataVa := alHead(cinfo)
		cdataLen := alTail(cinfo)
		return xalBinds(
			(cloV(p1)(xalReadBtblVaOrSym(bin, pos, cdataVa, cdataLen, 16)))(
				cstrV(p2)(xalReadBtblVaOrSym(bin, p1, cdataVa, cdataLen, 1)),
				(mm2(mr2, ch2))(xalSlowRow(0, cloV, cstrV, symVa, mm, mr, chunks)),
			),
			xalBuildBtblSlowBin(bin, p2, n, cinfo, symVa, mm2, mr2, ch2),
		)
	}
}

// Resolve and emit a legacy non-runtime object's EXPORT records as BTBL entries on the slow path.
func xalBuildBtblSlowExp(bin string, pos int64, n int64, cinfo XalIntPair, symVa XalIntMap, mm XalStrSet, mr XalStrList, chunks XalStrList) []any {
	if (pos >= n) {
		return []any{mm, mr, chunks}
	} else {
		cdataVa := alHead(cinfo)
		cdataLen := alTail(cinfo)
		return xalBinds(
			(_fn(p1)(xalReadStrAt(bin, pos)))(
				cloV(p2)(xalReadBtblVaOrSym(bin, p1, cdataVa, cdataLen, 16)),
				cstrV(p3)(xalReadBtblVaOrSym(bin, p2, cdataVa, cdataLen, 1)),
			),
			func() any {
				_chk := xalCheckRange(bin, p3, 4, "btbl slow fallback arity")
				mm2, mr2, ch2 := xalSlowRow(0, cloV, cstrV, symVa, mm, mr, chunks)
				return xalBuildBtblSlowExp(bin, alWrap((p3 + 4)), n, cinfo, symVa, mm2, mr2, ch2)
			}(),
		)
	}
}

// Build the null-terminated BTBL section across all objects on the slow path when external BTBL symbol refs exist.
func xalBuildBtblSlowAll(iobjs []XalIdxObjPair, cvaMap XalIdxIntMap, toffsMap XalIdxIntMap, isA64 bool, objVlists any, symVa XalIntMap, mm XalStrSet, mr XalStrList, chunks XalStrList) []any {
	if (iobjs == nil) {
		return []any{
			func() any { if alTruthy(mr) { return "" }; return bytesConcat(reverse(alCons(xalZeros(24), chunks))) }(),
			mm,
			mr,
		}
	} else {
		pair := alHead(iobjs)
		idx := alHead(pair)
		obj := alTail(pair)
		cinfo := xalObjCinfo(cvaMap, idx, obj)
		btbin := xalObjBtbl(obj)
		btlen := alLen(btbin)
		ebin := alAt(obj, 14)
		elen := alLen(ebin)
		r := func() any {
			if (btlen > 0) {
				return xalBuildBtblSlowBin(btbin, 0, btlen, cinfo, symVa, mm, mr, chunks)
			} else if ((!(alTruthy(alAt(obj, 2)))) && (elen > 0)) {
				return xalBuildBtblSlowExp(ebin, 0, elen, cinfo, symVa, mm, mr, chunks)
			} else {
				return []any{mm, mr, chunks}
			}
		}()
		mm1 := alAt(r, 0)
		mr1 := alAt(r, 1)
		ch1 := alAt(r, 2)
		barVa := xalObjBarrierVa(obj, idx, toffsMap, isA64, objVlists)
		ch2 := func() any { if ((barVa == nil) || alTruthy(mr1)) { return ch1 }; return alCons(bytesU64(barVa), alCons(bytesU64(0), alCons(bytesU64(1), ch1))) }()
		return xalBuildBtblSlowAll(alTail(iobjs), cvaMap, toffsMap, isA64, objVlists, symVa, mm1, mr1, ch2)
	}
}

// Entrypoint for slow-path BTBL construction resolving external symbol references and appending per-object barriers.
func xalBuildBtblSlow(iobjs []XalIdxObjPair, cfg []any, symVa XalIntMap, mm XalStrSet, mr XalStrList) (any, any, any) {
	r := xalBuildBtblSlowAll(
		iobjs,
		alAt(cfg, 0),
		alAt(cfg, 1),
		alAt(cfg, 2),
		alAt(cfg, 3),
		symVa,
		mm,
		mr,
		nil,
	)
	return alAt(r, 0), alAt(r, 1), alAt(r, 2)
}

// Take at most the first k elements from a list (used to bound missing-symbol diagnostics).
func xalTakeN[A any](xs []A, k int64, acc []A) []A {
	if ((xs == nil) || (k <= 0)) {
		return reverse(acc)
	} else {
		return xalTakeN(alTail(xs), alWrap((k - 1)), alCons(alHead(xs), acc))
	}
}

// Format up to 20 unresolved symbol names (plus remaining count) into a link error message.
func xalFormatMissing(missList XalStrList) string {
	tot := xalListLen(missList)
	prev := stringJoin(xalTakeN(missList, 20, nil), ", ")
	more := func() any { if (tot > 20) { return alCat(" (+", alStr(alWrap((tot - 20))), " more)") }; return "" }()
	return bytesConcat([]any{"Unresolved symbols (", alStr(tot), "): ", prev, more})
}

// Pass 2b: Per-object and split-slice relocation patching (local bit31 or packed external VA index)
// Resolve a local relocation from its section VA, or index the packed external VA table directly.
func xalResolveTarget(tc int64, baseVas []int64, vasBin string) any {
	if (tc >= 2147483648) {
		bva := alAt(baseVas, (alShr(tc, 29) & 3))
		if (bva == 0) {
			return nil
		} else {
			return alWrap((bva + (tc & 536870911)))
		}
	} else if (tc < alShr(alLen(vasBin), 3)) {
		return bytesU64At(vasBin, alWrap(alShl(tc, 3)))
	} else {
		panic("Relocation symbol index out of bounds")
	}
}

// Apply sorted x86-64 PC-relative relocations. The bias translates object offsets into a job's text slice.
func xalPatchTextLoop(tbytes string, tlim int64, pcBase int64, relBin string, pos int64, rend int64, baseVas []int64, vasBin string, bias int64, prev int64, chunks XalStrList, objId string) []any {
	if (pos >= rend) {
		c2 := func() any { if (prev < tlim) { return alCons(alSub(tbytes, prev, tlim), chunks) }; return chunks }()
		return []any{bytesConcat(reverse(c2)), nil}
	} else {
		relOff := alWrap((bytesU32At(relBin, pos) - bias))
		end := alWrap((relOff + 4))
		if (end > tlim) {
			return []any{nil, alCat("Object ", objId, ": TEXT_REL32 offset out of range")}
		} else if (relOff < prev) {
			return []any{nil, alCat("Object ", objId, ": overlapping or unsorted TEXT_REL32")}
		} else {
			tc := bytesU32At(relBin, alWrap((pos + 4)))
			tva := xalResolveTarget(tc, baseVas, vasBin)
			if (tva == nil) {
				return []any{nil, alCat("Object ", objId, ": local relocation targets unallocated section")}
			} else {
				rel := alWrap((tva - alWrap((pcBase + relOff))))
				if ((rel < -2147483648) || (rel > 2147483647)) {
					return []any{nil, alCat("Object ", objId, ": TEXT_REL32 overflow")}
				} else {
					c1 := func() any { if (relOff > prev) { return alCons(alSub(tbytes, prev, relOff), chunks) }; return chunks }()
					c2 := alCons(bytesU32(rel), c1)
					return xalPatchTextLoop(
						tbytes,
						tlim,
						pcBase,
						relBin,
						alWrap((pos + 8)),
						rend,
						baseVas,
						vasBin,
						bias,
						end,
						c2,
						objId,
					)
				}
			}
		}
	}
}

// Apply sorted AArch64 relocations (CALL26/JUMP26 with veneers, ADRP+ADD ADR21, and ABS64) to a .text slice.
func xalPatchTextA64Loop(tbytes string, tlim int64, textVa int64, relBin string, pos int64, rend int64, baseVas []int64, vasBin string, veneerMap any, thresh int64, bias int64, prev int64, chunks XalStrList, objId string) []any {
	if (pos >= rend) {
		c2 := func() any { if (prev < tlim) { return alCons(alSub(tbytes, prev, tlim), chunks) }; return chunks }()
		return []any{bytesConcat(reverse(c2)), nil}
	} else {
		rawOff := bytesU32At(relBin, pos)
		kind := alShr(rawOff, 29)
		relOff := alWrap(((rawOff & 536870911) - bias))
		end := alWrap((relOff + func() any { if (kind >= 2) { return 8 }; return 4 }()))
		if (kind > 3) {
			return []any{nil, alCat("Object ", objId, ": unknown AArch64 relocation kind")}
		} else if ((kind < 3) && (!(((rawOff & 536870911) & 3) == 0))) {
			return []any{nil, alCat("Object ", objId, ": unaligned AArch64 text relocation")}
		} else if (end > tlim) {
			return []any{nil, alCat("Object ", objId, ": AArch64 text relocation offset out of range")}
		} else if (relOff < prev) {
			return []any{nil, alCat("Object ", objId, ": overlapping or unsorted AArch64 text relocation")}
		} else {
			tc := bytesU32At(relBin, alWrap((pos + 4)))
			tva := xalResolveTarget(tc, baseVas, vasBin)
			if (tva == nil) {
				return []any{nil, alCat("Object ", objId, ": local relocation targets unallocated section")}
			} else {
				pc := alWrap((textVa + relOff))
				c1 := func() any { if (relOff > prev) { return alCons(alSub(tbytes, prev, relOff), chunks) }; return chunks }()
				if (kind < 2) {
					rawD := alWrap((tva - pc))
					useV := xalA64OutsideThresh(rawD, thresh)
					effTva := func() any { if alTruthy(useV) { return alAnd(veneerMap, func() any { return alGet(veneerMap, tva) }) }; return tva }()
					if (effTva == nil) {
						return []any{nil, alCat("Object ", objId, ": missing AArch64 veneer for target")}
					} else {
						delta := func() any { if alTruthy(useV) { return alWrap((effTva - pc)) }; return rawD }()
						if ((!((delta & 3) == 0)) || (delta < -134217728) || (delta > 134217724)) {
							return []any{nil, alCat("Object ", objId, ": AArch64 CALL26/JUMP26 overflow")}
						} else {
							baseOp := func() any { if (kind == 0) { return 2483027968 }; return 335544320 }()
							word := (baseOp | (alShr(delta, 2) & 67108863))
							c2 := alCons(bytesU32(word), c1)
							return xalPatchTextA64Loop(
								tbytes,
								tlim,
								textVa,
								relBin,
								alWrap((pos + 8)),
								rend,
								baseVas,
								vasBin,
								veneerMap,
								thresh,
								bias,
								end,
								c2,
								objId,
							)
						}
					}
				} else if (kind == 2) {
					w0 := bytesU32At(tbytes, relOff)
					w1 := bytesU32At(tbytes, alWrap((relOff + 4)))
					rd := (w0 & 31)
					if (!(((w0 & 2667577344) == 2415919104) &&
						((w1 & 4290772992) == 2432696320) &&
						((w1 & 31) == rd) &&
						((alShr(w1, 5) & 31) == rd) &&
						(!(rd == 31)))) {
						return []any{nil, alCat("Object ", objId, ": invalid AArch64 ADR21 template or rd=31")}
					} else {
						pdelta := alWrap((alShr(tva, 12) - alShr(pc, 12)))
						if ((pdelta < -1048576) || (pdelta > 1048575)) {
							return []any{nil, alCat("Object ", objId, ": AArch64 ADR21 overflow")}
						} else {
							immlo := (pdelta & 3)
							immhi := (alShr(pdelta, 2) & 524287)
							adrpW := (2415919104 | (alWrap(alShl(immlo, 29)) | (alWrap(alShl(immhi, 5)) | rd)))
							lo12 := (tva & 4095)
							addW := (2432696320 | (alWrap(alShl(lo12, 10)) | (alWrap(alShl(rd, 5)) | rd)))
							c2 := alCons(alCat(bytesU32(adrpW), bytesU32(addW)), c1)
							return xalPatchTextA64Loop(
								tbytes,
								tlim,
								textVa,
								relBin,
								alWrap((pos + 8)),
								rend,
								baseVas,
								vasBin,
								veneerMap,
								thresh,
								bias,
								end,
								c2,
								objId,
							)
						}
					}
				} else {
					c2 := alCons(bytesU64(tva), c1)
					return xalPatchTextA64Loop(
						tbytes,
						tlim,
						textVa,
						relBin,
						alWrap((pos + 8)),
						rend,
						baseVas,
						vasBin,
						veneerMap,
						thresh,
						bias,
						end,
						c2,
						objId,
					)
				}
			}
		}
	}
}

// Apply sorted 64-bit absolute relocations (CDATA_REL64) to a .cdata buffer.
func xalPatchCdataLoop(cbytes string, clen int64, relBin string, pos int64, rlen int64, baseVas []int64, vasBin string, prev int64, chunks XalStrList, objId string) []any {
	if (pos >= rlen) {
		c2 := func() any { if (prev < clen) { return alCons(alSub(cbytes, prev, clen), chunks) }; return chunks }()
		return []any{bytesConcat(reverse(c2)), nil}
	} else {
		relOff := bytesU32At(relBin, pos)
		tc := bytesU32At(relBin, alWrap((pos + 4)))
		if ((relOff < 0) || (alWrap((relOff + 8)) > clen)) {
			return []any{nil, alCat("Object ", objId, ": CDATA_REL64 offset out of range")}
		} else if (relOff < prev) {
			return []any{nil, alCat("Object ", objId, ": overlapping or unsorted CDATA_REL64")}
		} else {
			tva := xalResolveTarget(tc, baseVas, vasBin)
			if (tva == nil) {
				return []any{nil, alCat("Object ", objId, ": local relocation targets unallocated section")}
			} else {
				c1 := func() any { if (relOff > prev) { return alCons(alSub(cbytes, prev, relOff), chunks) }; return chunks }()
				c2 := alCons(bytesU64(tva), c1)
				return xalPatchCdataLoop(
					cbytes,
					clen,
					relBin,
					alWrap((pos + 8)),
					rlen,
					baseVas,
					vasBin,
					alWrap((relOff + 8)),
					c2,
					objId,
				)
			}
		}
	}
}

// Patch a job's private .text slice using object-relative relocation offsets and the original section bases.
func xalPatchJobText(tb string, tr string, rstart int64, rend int64, bias int64, bvas []int64, vasBin string, a64Cfg any, oid string) []any {
	if (rstart == rend) {
		return []any{tb, nil}
	} else {
		textVa := alWrap((alAt(bvas, 0) + bias))
		tlim := alLen(tb)
		if alTruthy(a64Cfg) {
			return xalPatchTextA64Loop(
				tb,
				tlim,
				textVa,
				tr,
				rstart,
				rend,
				bvas,
				vasBin,
				alAt(a64Cfg, 0),
				alAt(a64Cfg, 1),
				bias,
				0,
				nil,
				oid,
			)
		} else {
			return xalPatchTextLoop(
				tb,
				tlim,
				alWrap((textVa + 4)),
				tr,
				rstart,
				rend,
				bvas,
				vasBin,
				bias,
				0,
				nil,
				oid,
			)
		}
	}
}

// Patch job vec (11 slots):
// kind=0 (whole obj): #(0 idx tb tr cb cr bvas vbin oid work-size a64-cfg)
// kind=1 (text slice): #(1 key tb tr (vec text-bias r0 r1) nil bvas vbin oid work-size a64-cfg)
// kind=2 (cdata only): #(2 key nil nil cb cr bvas vbin oid work-size a64-cfg)
// Execute one relocation-patching job (whole object, split .text slice, or .cdata-only) inside a temporary arena.
func xalExecPatchJob(job []any) []any {
	// with-arena
	kind := alAt(job, 0)
	key := alAt(job, 1)
	bvas := alAt(job, 6)
	vasBin := alAt(job, 7)
	_vasCheck := func() any { if ((alLen(vasBin) & 7) == 0) { return nil }; return func() any { panic("Truncated u64 table") }() }()
	oid := alAt(job, 8)
	a64Cfg := alVecGetOr(job, 10, nil)
	if (kind == 0) {
		tb := alAt(job, 2)
		tr := alAt(job, 3)
		cb := alAt(job, 4)
		cr := alAt(job, 5)
		ptRes := xalPatchJobText(tb, tr, 0, alLen(tr), 0, bvas, vasBin, a64Cfg, oid)
		if alTruthy(alAt(ptRes, 1)) {
			return []any{alSym("err"), key, alAt(ptRes, 1)}
		} else {
			pcRes := func() any { if (alLen(cr) == 0) { return []any{cb, nil} }; return xalPatchCdataLoop(cb, alLen(cb), cr, 0, alLen(cr), bvas, vasBin, 0, nil, oid) }()
			if alTruthy(alAt(pcRes, 1)) {
				return []any{alSym("err"), key, alAt(pcRes, 1)}
			} else {
				return []any{alSym("ok"), key, alCons(alAt(ptRes, 0), alAt(pcRes, 0))}
			}
		}
	} else if (kind == 1) {
		tb := alAt(job, 2)
		tr := alAt(job, 3)
		rng := alAt(job, 4)
		ptRes := xalPatchJobText(tb, tr, alAt(rng, 1), alAt(rng, 2), alAt(rng, 0), bvas, vasBin, a64Cfg, oid)
		if alTruthy(alAt(ptRes, 1)) {
			return []any{alSym("err"), key, alAt(ptRes, 1)}
		} else {
			return []any{alSym("ok"), key, alAt(ptRes, 0)}
		}
	} else {
		cb := alAt(job, 4)
		cr := alAt(job, 5)
		pcRes := xalPatchCdataLoop(cb, alLen(cb), cr, 0, alLen(cr), bvas, vasBin, 0, nil, oid)
		if alTruthy(alAt(pcRes, 1)) {
			return []any{alSym("err"), key, alAt(pcRes, 1)}
		} else {
			return []any{alSym("ok"), key, alAt(pcRes, 0)}
		}
	}
}

// Actor worker loop receiving relocation patch jobs and returning tagged patched byte chunks until nil shutdown.
// !caps: !actors
func xalPatchWorkerLoop(parent AlPid[any]) any {
	cont := func() any {
		__xar_msg := alRecv() // recv-match
		if (__xar_msg == nil) {
			return nil
		}
		job := __xar_msg
		_ = job
		send(parent, alCons(self(), xalExecPatchJob(job)))
		return true
	}()
	if alTruthy(cont) {
		return xalPatchWorkerLoop(parent)
	} else {
		return nil
	}
}

// Coordinator loop collecting parallel relocation patch results and draining workers cleanly on completion or error.
// !caps: !actors
func xalPatchPoolLoop(remJobs XalVecList, pending int64, pmap map[int64]any, firstErr any) (any, any) {
	if (pending <= 0) {
		return pmap, firstErr
	} else {
		wrap := recv()
		wpid := alHead(wrap)
		res := alTail(wrap)
		tag := alAt(res, 0)
		key := alAt(res, 1)
		npmap := func() any { if alEq(tag, alSym("ok")) { return alPut(pmap, key, alAt(res, 2)) }; return pmap }()
		nerr := func() any { if (alEq(tag, alSym("err")) && (firstErr == nil)) { return alAt(res, 2) }; return firstErr }()
		if ((remJobs == nil) || alTruthy(nerr)) {
			send(wpid, nil)
			return xalPatchPoolLoop(remJobs, alWrap((pending - 1)), npmap, nerr)
		} else {
			send(wpid, alHead(remJobs))
			return xalPatchPoolLoop(alTail(remJobs), pending, npmap, nerr)
		}
	}
}

// Run relocation patch jobs sequentially when workers <= 1 or only one job exists.
func xalPatchSeqLoop(jobs XalVecList, pmap map[int64]any) (any, any) {
	if (jobs == nil) {
		return pmap, nil
	} else {
		res := xalExecPatchJob(alHead(jobs))
		if alEq(alAt(res, 0), alSym("err")) {
			return nil, alAt(res, 2)
		} else {
			return xalPatchSeqLoop(alTail(jobs), alPut(pmap, alAt(res, 1), alAt(res, 2)))
		}
	}
}

// Spawn n actor workers for parallel relocation patching.
// !caps: !actors
func xalSpawnPatchWorkers(parent AlPid[any], n int64, acc []AlPid[any]) []AlPid[any] {
	if (n <= 0) {
		return acc
	} else {
		return xalSpawnPatchWorkers(
			parent,
			alWrap((n - 1)),
			alCons(spawn(xalPatchWorkerLoop, []any{parent}), acc),
		)
	}
}

// Sum relocation work bytes across patch jobs to avoid actor-spawn overhead on small links.
func xalSumPatchWork(jobs XalVecList, acc int64) int64 {
	if (jobs == nil) {
		return acc
	} else {
		return xalSumPatchWork(alTail(jobs), alWrap((acc + alAt(alHead(jobs), 9))))
	}
}

// Execute relocation patch jobs sequentially for small links (<256 KiB reloc work) or across a work-stealing LPT actor pool.
// !caps: !actors
func xalRunPatchJobs(jobs XalVecList, workers int64) any {
	if (jobs == nil) {
		return alValues(map[any]any{}, nil)
	} else if ((workers <= 1) || (alTail(jobs) == nil) || (xalSumPatchWork(jobs, 0) < 262144)) {
		return xalPatchSeqLoop(jobs, map[any]any{})
	} else {
		sorted := xalSortVdesc(jobs, 9)
		nw := xalMin2(workers, xalListLen(sorted))
		pids := xalSpawnPatchWorkers(self(), nw, nil)
		rem, pend := xalDispatchInit(pids, sorted, 0)
		return xalPatchPoolLoop(rem, pend, map[any]any{}, nil)
	}
}

// Split huge .text (>= 32KB rel32 = 4096 relocs) into 4 parallel slices across workers!
func xalBuildPatchJobs(iobjs []XalIdxObjPair, toffsMap XalIdxIntMap, gvaMap XalIdxIntMap, mvaMap XalIdxIntMap, cvaMap XalIdxIntMap, vasMap XalIdxStrMap, workers int64, a64Cfg any, acc XalVecList) XalVecList {
	if (iobjs == nil) {
		return reverse(acc)
	} else {
		pair := alHead(iobjs)
		idx := alHead(pair)
		obj := alTail(pair)
		tr := alAt(obj, 11)
		cr := alAt(obj, 12)
		trlen := alLen(tr)
		crlen := alLen(cr)
		work := alWrap((trlen + crlen))
		if (work == 0) {
			return xalBuildPatchJobs(alTail(iobjs), toffsMap, gvaMap, mvaMap, cvaMap, vasMap, workers, a64Cfg, acc)
		} else {
			bvas := []any{
				alWrap((4194304 + alGet(toffsMap, idx))),
				alGet(gvaMap, idx),
				alGet(mvaMap, idx),
				alGet(cvaMap, idx),
			}
			tb := alAt(obj, 3)
			cb := alAt(obj, 6)
			vbin := alGet(vasMap, idx)
			oid := alAt(obj, 0)
			basek := alWrap(alShl(idx, 3))
			jobA64 := func() any { if alTruthy(a64Cfg) { return []any{alGet(alAt(a64Cfg, 0), idx), alAt(a64Cfg, 1)} }; return nil }()
			if ((workers > 1) && (trlen >= 32768)) {
				tlen := alLen(tb)
				q1 := (alShr(trlen, 2) & -8)
				q2 := (alShr(trlen, 1) & -8)
				q3 := (alWrap((q2 + q1)) & -8)
				r1 := xalReadU32At(tr, q1)
				r2 := xalReadU32At(tr, q2)
				r3 := xalReadU32At(tr, q3)
				o1 := func() any { if alTruthy(a64Cfg) { return (r1 & 536870911) }; return r1 }()
				o2 := func() any { if alTruthy(a64Cfg) { return (r2 & 536870911) }; return r2 }()
				o3 := func() any { if alTruthy(a64Cfg) { return (r3 & 536870911) }; return r3 }()
				if ((o1 <= o2) && (o2 <= o3) && (o3 <= tlen)) {
					j0 := []any{
						1,
						alWrap((basek + 1)),
						alSub(tb, 0, o1),
						alSub(tr, 0, q1),
						[]any{0, 0, q1},
						nil,
						bvas,
						vbin,
						oid,
						q1,
						jobA64,
					}
					j1 := []any{
						1,
						alWrap((basek + 2)),
						alSub(tb, o1, o2),
						alSub(tr, q1, q2),
						[]any{o1, 0, alWrap((q2 - q1))},
						nil,
						bvas,
						vbin,
						oid,
						alWrap((q2 - q1)),
						jobA64,
					}
					j2 := []any{
						1,
						alWrap((basek + 3)),
						alSub(tb, o2, o3),
						alSub(tr, q2, q3),
						[]any{o2, 0, alWrap((q3 - q2))},
						nil,
						bvas,
						vbin,
						oid,
						alWrap((q3 - q2)),
						jobA64,
					}
					j3 := []any{
						1,
						alWrap((basek + 4)),
						alSub(tb, o3, tlen),
						alSub(tr, q3, trlen),
						[]any{o3, 0, alWrap((trlen - q3))},
						nil,
						bvas,
						vbin,
						oid,
						alWrap((trlen - q3)),
						jobA64,
					}
					a1 := alCons(j3, alCons(j2, alCons(j1, alCons(j0, acc))))
					a2 := func() any { if (crlen > 0) { return alCons([]any{2, alWrap((basek + 5)), nil, nil, cb, cr, bvas, vbin, oid, crlen, jobA64}, a1) }; return a1 }()
					return xalBuildPatchJobs(alTail(iobjs), toffsMap, gvaMap, mvaMap, cvaMap, vasMap, workers, a64Cfg, a2)
				} else {
					job := []any{0, basek, tb, tr, cb, cr, bvas, vbin, oid, work, jobA64}
					return xalBuildPatchJobs(
						alTail(iobjs),
						toffsMap,
						gvaMap,
						mvaMap,
						cvaMap,
						vasMap,
						workers,
						a64Cfg,
						alCons(job, acc),
					)
				}
			} else {
				job := []any{0, basek, tb, tr, cb, cr, bvas, vbin, oid, work, jobA64}
				return xalBuildPatchJobs(
					alTail(iobjs),
					toffsMap,
					gvaMap,
					mvaMap,
					cvaMap,
					vasMap,
					workers,
					a64Cfg,
					alCons(job, acc),
				)
			}
		}
	}
}

// Final chunk assembly helpers (only ~250 whole-section chunks!)
// Assemble aligned patched .text buffers (reassembling 4-way split slices) and AArch64 veneer islands in order.
func xalEmitTextsPatched(iobjs []XalIdxObjPair, toffsMap XalIdxIntMap, curOff int64, pmap map[int64]any, isA64 bool, objVlists any, chunks XalStrList) (any, any) {
	if (iobjs == nil) {
		return curOff, chunks
	} else {
		pair := alHead(iobjs)
		idx := alHead(pair)
		obj := alTail(pair)
		objOff := alGet(toffsMap, idx)
		pad := alWrap((objOff - curOff))
		c0 := func() any { if (pad > 0) { return alCons(func() any { if alTruthy(isA64) { return xalA64Nops(pad) }; return xalNops(pad) }(), chunks) }; return chunks }()
		basek := alWrap(alShl(idx, 3))
		s0 := alGet(pmap, alWrap((basek + 1)))
		tlen := alLen(alAt(obj, 3))
		c1 := func() any {
			if alTruthy(s0) {
				s1 := alGet(pmap, alWrap((basek + 2)))
				s2 := alGet(pmap, alWrap((basek + 3)))
				s3 := alGet(pmap, alWrap((basek + 4)))
				return alCons(s3, alCons(s2, alCons(s1, alCons(s0, c0))))
			} else {
				pr := alGet(pmap, basek)
				tb := func() any { if alTruthy(pr) { return alHead(pr) }; return alAt(obj, 3) }()
				if (tlen > 0) {
					return alCons(tb, c0)
				} else {
					return c0
				}
			}
		}()
		endOff := alWrap((objOff + tlen))
		vlist := alAnd(
			isA64,
			func() any {
				return alAnd(objVlists, func() any { return alGet(objVlists, idx) })
			},
		)
		if alTruthy(vlist) {
			toffV, c2 := xalEmitA64Veneers(vlist, endOff, c1)
			return xalEmitTextsPatched(alTail(iobjs), toffsMap, toffV, pmap, isA64, objVlists, c2)
		} else {
			return xalEmitTextsPatched(alTail(iobjs), toffsMap, endOff, pmap, isA64, objVlists, c1)
		}
	}
}

// Emit x86-64 relative CALL instructions for each unit init routine followed by leave/ret in xa_init_program.
func xalEmitInitCalls(initSyms XalStrList, curOff int64, symVa XalIntMap, chunks XalStrList) (any, any, any) {
	if (initSyms == nil) {
		return alWrap((curOff + 2)), alCons(xalBytesOf([]any{201, 195}), chunks), nil
	} else {
		isym := alHead(initSyms)
		tva := alGet(symVa, isym)
		rel := alWrap((tva - alWrap((4194304 + alWrap((curOff + 5))))))
		if ((rel < -2147483648) || (rel > 2147483647)) {
			return 0, nil, alCat("xa_init_program TEXT_REL32 overflow for ", isym)
		} else {
			return xalEmitInitCalls(
				alTail(initSyms),
				alWrap((curOff + 5)),
				symVa,
				alCons(bytesU32(rel), alCons(bytesByte(232), chunks)),
			)
		}
	}
}

// Emit AArch64 BL calls (via veneers when out of range) for each unit init routine plus epilogue in xa_init_program.
func xalEmitInitCallsA64(initSyms XalStrList, curOff int64, symVa XalIntMap, veneerMap any, veneerThresh int64, chunks XalStrList) (any, any, any) {
	if (initSyms == nil) {
		c1 := alCons(bytesU32(3596551104), alCons(bytesU32(2831252477), alCons(bytesU32(2432697279), chunks)))
		return alWrap((curOff + 12)), c1, nil
	} else {
		isym := alHead(initSyms)
		tva := alGet(symVa, isym)
		pc := alWrap((4194304 + curOff))
		rawD := alWrap((tva - pc))
		absD := func() any { if (rawD < 0) { return alWrap((0 - rawD)) }; return rawD }()
		useV := (absD >= veneerThresh)
		effTva := func() any { if alTruthy(useV) { return alAnd(veneerMap, func() any { return alGet(veneerMap, tva) }) }; return tva }()
		if (effTva == nil) {
			return 0, nil, alCat("xa_init_program AArch64 veneer missing for ", isym)
		} else {
			delta := alWrap((effTva - pc))
			if ((!((delta & 3) == 0)) || (delta < -134217728) || (delta > 134217724)) {
				return 0, nil, alCat("xa_init_program AArch64 CALL26 overflow for ", isym)
			} else {
				word := (2483027968 | (alShr(delta, 2) & 67108863))
				return xalEmitInitCallsA64(
					alTail(initSyms),
					alWrap((curOff + 4)),
					symVa,
					veneerMap,
					veneerThresh,
					alCons(bytesU32(word), chunks),
				)
			}
		}
	}
}

// Emit 16-byte AArch64 x16 absolute-branch veneer trampolines (movz/movk/movk/br x16) for each target VA.
func xalEmitA64Veneers(tvas XalIntList, curOff int64, chunks XalStrList) (any, any) {
	if (tvas == nil) {
		return curOff, chunks
	} else {
		tva := alHead(tvas)
		w0 := (3531603984 | alWrap(alShl((tva & 65535), 5)))
		w1 := (4070572048 | alWrap(alShl((alShr(tva, 16) & 65535), 5)))
		w2 := (4072669200 | alWrap(alShl((alShr(tva, 32) & 65535), 5)))
		w3 := 3592356352
		c1 := alCons(bytesU32(w3), alCons(bytesU32(w2), alCons(bytesU32(w1), alCons(bytesU32(w0), chunks))))
		return xalEmitA64Veneers(alTail(tvas), alWrap((curOff + 16)), c1)
	}
}

// Assemble 8-byte-aligned patched .cdata sections into the ELF data segment chunk list.
func xalEmitCdatasPatched(iobjs []XalIdxObjPair, curDlen int64, pmap map[int64]any, chunks XalStrList) (any, any) {
	if (iobjs == nil) {
		return curDlen, chunks
	} else {
		pair := alHead(iobjs)
		idx := alHead(pair)
		obj := alTail(pair)
		basek := alWrap(alShl(idx, 3))
		cOnly := alGet(pmap, alWrap((basek + 5)))
		pr := func() any { if alTruthy(cOnly) { return nil }; return alGet(pmap, basek) }()
		cb := func() any {
			if alTruthy(cOnly) {
				return cOnly
			} else if alTruthy(pr) {
				return alTail(pr)
			} else {
				return alAt(obj, 6)
			}
		}()
		clen := alLen(cb)
		cdefs := alAt(obj, 10)
		crels := alAt(obj, 12)
		xdefs := alAt(obj, 15)
		if ((clen == 0) && (alLen(cdefs) == 0) && (alLen(xdefs) == 0) && (alLen(crels) == 0)) {
			return xalEmitCdatasPatched(alTail(iobjs), curDlen, pmap, chunks)
		} else {
			pad := xalAlignPad(curDlen, 8)
			c0 := func() any { if (pad > 0) { return alCons(xalZeros(pad), chunks) }; return chunks }()
			c1 := func() any { if (clen > 0) { return alCons(cb, c0) }; return c0 }()
			return xalEmitCdatasPatched(alTail(iobjs), alWrap((curDlen + alWrap((pad + clen)))), pmap, c1)
		}
	}
}

// Assemble 8-byte-aligned .gdata or .mdata sections into the ELF data segment chunk list.
func xalEmitGmdatas(iobjs []XalIdxObjPair, byteSlot int64, defSlot int64, curDlen int64, chunks XalStrList) (any, any) {
	if (iobjs == nil) {
		return curDlen, chunks
	} else {
		obj := alTail(alHead(iobjs))
		b := alAt(obj, byteSlot)
		blen := alLen(b)
		defs := alAt(obj, defSlot)
		if ((blen == 0) && (alLen(defs) == 0)) {
			return xalEmitGmdatas(alTail(iobjs), byteSlot, defSlot, curDlen, chunks)
		} else {
			pad := xalAlignPad(curDlen, 8)
			c0 := func() any { if (pad > 0) { return alCons(xalZeros(pad), chunks) }; return chunks }()
			c1 := func() any { if (blen > 0) { return alCons(b, c0) }; return c0 }()
			return xalEmitGmdatas(alTail(iobjs), byteSlot, defSlot, alWrap((curDlen + alWrap((pad + blen)))), c1)
		}
	}
}

// Sum total packed 8-byte relocation entries across all objects for link statistics.
func xalCountRelsLoop(objs XalVecList, slot int64, acc int64) int64 {
	if (objs == nil) {
		return acc
	} else {
		return xalCountRelsLoop(alTail(objs), slot, alWrap((acc + alShr(alLen(alAt(alHead(objs), slot)), 3))))
	}
}

// Unpack one object's UNIQ_EXPORT or CAP_EXPORT binary table into a global fn -> (owner-idx . mask) map.
func xalCollectAllUexpBin(bin string, pos int64, n int64, oi int64, mp XalUniqOwnerMaskMap) XalUniqOwnerMaskMap {
	if (pos >= n) {
		return mp
	} else {
		nm, p1 := xalReadStrAt(bin, pos)
		um := xalReadU64At(bin, p1)
		return xalCollectAllUexpBin(bin, alWrap((p1 + 8)), n, oi, alPut(mp, nm, alCons(oi, um)))
	}
}

// Collect all exported !unique parameter bitmasks across all linked objects.
func xalCollectAllUexp(iobjs []XalIdxObjPair, mp XalUniqOwnerMaskMap) XalUniqOwnerMaskMap {
	if (iobjs == nil) {
		return mp
	} else {
		pair := alHead(iobjs)
		oi := alHead(pair)
		ue := alAt(alTail(pair), 16)
		ulen := alLen(ue)
		return xalCollectAllUexp(
			alTail(iobjs),
			func() any { if (ulen == 0) { return mp }; return xalCollectAllUexpBin(ue, 0, ulen, oi, mp) }(),
		)
	}
}

// Return the base name without a trailing '$u' unchecked-entry suffix, or nil if absent.
func xalOptStripU(s string) any {
	n := alLen(s)
	if ((n >= 3) && alTruthy(stringEqAt(s, alWrap((n - 2)), "$u"))) {
		return alSub(s, 0, alWrap((n - 2)))
	} else {
		return nil
	}
}

// Classify a relocation symbol as #(kind raw stripped-or-nil); closures never strip '$u' so '*$u' names cannot evade checks.
func xalParseRelSym(sym string) any {
	n := alLen(sym)
	if ((n >= 5) && alTruthy(stringEqAt(sym, 0, "xfn:"))) {
		raw := stringDowncase(alSub(sym, 4, n))
		return []any{alSym("fn"), raw, xalOptStripU(raw)}
	} else if ((n >= 7) && alTruthy(stringEqAt(sym, 0, "xa_fn_"))) {
		raw := stringDowncase(alSub(sym, 6, n))
		return []any{alSym("fn"), raw, xalOptStripU(raw)}
	} else if ((n >= 6) && alTruthy(stringEqAt(sym, 0, "xclo:"))) {
		return []any{alSym("clo"), stringDowncase(alSub(sym, 5, n)), nil}
	} else if ((n >= 8) && alTruthy(stringEqAt(sym, 0, "xa_clo_"))) {
		return []any{alSym("clo"), stringDowncase(alSub(sym, 7, n)), nil}
	} else {
		return nil
	}
}

// Verify one candidate function name against global UNIQ_EXPORT masks and the caller's UNIQ_CHECKED set.
func xalCheckOneUniq(kind AlSym, fn string, oi int64, objUchk XalIntMap, allUexp XalOwnerMaskMap) any {
	exp := alGet(allUexp, fn)
	if (exp == nil) {
		return nil
	} else if alEq(kind, alSym("clo")) {
		return alCat("Link error: !unique function ", fn, " cannot escape as closure across .xao2")
	} else if (!(alHead(exp) == oi)) {
		want := alTail(exp)
		got := alGet(objUchk, fn)
		if (alTruthy(got) && (got == want)) {
			return nil
		} else {
			return alCat("Link error: cross-unit !unique contract mismatch for ", fn)
		}
	} else {
		return nil
	}
}

// Enforce that no !unique function escapes as a cross-unit closure and that every cross-unit caller matches UNIQ_EXPORT.
func xalCheckObjUniqRels(rbin string, pos int64, n int64, oi int64, objUchk XalIntMap, allUexp XalOwnerMaskMap) any {
	if (pos >= n) {
		return nil
	} else {
		sym, npos := xalReadStrAt(rbin, pos)
		parsed := xalParseRelSym(sym)
		if (parsed == nil) {
			return xalCheckObjUniqRels(rbin, npos, n, oi, objUchk, allUexp)
		} else {
			kind := alAt(parsed, 0)
			raw := alAt(parsed, 1)
			alt := alAt(parsed, 2)
			e1 := xalCheckOneUniq(kind, raw, oi, objUchk, allUexp)
			if alTruthy(e1) {
				return e1
			} else {
				e2 := func() any { if alTruthy(alt) { return xalCheckOneUniq(kind, alt, oi, objUchk, allUexp) }; return nil }()
				if alTruthy(e2) {
					return e2
				} else {
					return xalCheckObjUniqRels(rbin, npos, n, oi, objUchk, allUexp)
				}
			}
		}
	}
}

// Verify !unique contract consistency for every object's external relocations.
func xalVerifyUniqLinksLoop(iobjs []XalIdxObjPair, allUexp XalOwnerMaskMap) any {
	if (iobjs == nil) {
		return nil
	} else {
		pair := alHead(iobjs)
		oi := alHead(pair)
		obj := alTail(pair)
		rbin := alAt(obj, 13)
		rlen := alLen(rbin)
		if (rlen == 0) {
			return xalVerifyUniqLinksLoop(alTail(iobjs), allUexp)
		} else {
			objUchk := xalUnpackU64Map(alAt(obj, 17))
			err := xalCheckObjUniqRels(rbin, 0, rlen, oi, objUchk, allUexp)
			if alTruthy(err) {
				return err
			} else {
				return xalVerifyUniqLinksLoop(alTail(iobjs), allUexp)
			}
		}
	}
}

// Run cross-unit !unique contract and non-escaping closure verification across all linked XaoObjects.
func xalVerifyUniqLinks(iobjs []XalIdxObjPair) any {
	// with-arena
	allUexp := xalCollectAllUexp(iobjs, map[any]any{})
	if (alLen(allUexp) == 0) {
		return nil
	} else {
		return xalVerifyUniqLinksLoop(iobjs, allUexp)
	}
}

// Aggregate all CAP_EXPORT masks plus global EFF_ESCAPE and PURE_IND_CALL flags across all linked objects.
func xalCollectCapInfo(iobjs []XalIdxObjPair, allCexp XalUniqOwnerMaskMap, anyEe bool, anyPic bool) []any {
	if (iobjs == nil) {
		return []any{allCexp, anyEe, anyPic}
	} else {
		pair := alHead(iobjs)
		oi := alHead(pair)
		obj := alTail(pair)
		ce := alAt(obj, 18)
		clen := alLen(ce)
		var nce XalUniqOwnerMaskMap = func() any { if (clen == 0) { return allCexp }; return xalCollectAllUexpBin(ce, 0, clen, oi, allCexp) }()
		nee := alOr(anyEe, func() any { return alAt(obj, 20) })
		npic := alOr(anyPic, func() any { return alAt(obj, 21) })
		return xalCollectCapInfo(alTail(iobjs), nce, nee, npic)
	}
}

// Verify one external call or closure reference against the global CAP_EXPORT masks. A cross-unit reference must
// carry the target's exact mask in CAP_CHECKED (the unit was compiled against it, so the effect was charged), and a
// CAP_CHECKED word built from undefined bits fails closed before any ownership test. Whether a closure escapes is
// the compiler's per-unit decision, exported as EFF_ESCAPE for the global EFF_ESCAPE/PURE_IND_CALL rule: a closure
// passed to a typed-effect `(fn ... eff)` parameter or used as a `spawn` target is charged to its caller like a
// direct call (the callee flags any escape of it), so it needs neither EFF_ESCAPE nor !dyn, exactly as in a
// whole-program build. An effectful closure taken without a CAP_CHECKED entry or EFF_ESCAPE flag is an unaccounted
// escape and fails closed.
func xalCheckOneCap(kind AlSym, fn string, oi int64, objEe bool, objCchk XalIntMap, allCexp XalOwnerMaskMap) any {
	exp := alGet(allCexp, fn)
	raw := alGet(objCchk, fn)
	if ((!(raw == nil)) && (!alTruthy(xalCchkMaskValidP(raw)))) {
		return alCat("Link error: invalid CAP_CHECKED mask for ", fn)
	} else if ((exp == nil) || (alHead(exp) == oi)) {
		return nil
	} else {
		cmask := alTail(exp)
		got := func() any { if (raw == nil) { return nil }; return (raw & 65535) }()
		if alEqual(got, cmask) {
			return nil
		} else if (alEq(kind, alSym("clo")) && (got == nil) && (!alTruthy(objEe)) && (cmask > 0)) {
			return alCat("Link error: effectful function ", fn, " cannot escape as closure across .xao2 without !dyn")
		} else {
			return alCat("Link error: cross-unit capability mismatch for ", fn)
		}
	}
}

// Verify cross-unit capability masks and reject effectful closure escapes without !dyn.
func xalCheckObjCapRels(rbin string, pos int64, n int64, oi int64, objEe bool, objCchk XalIntMap, allCexp XalOwnerMaskMap) any {
	if (pos >= n) {
		return nil
	} else {
		sym, npos := xalReadStrAt(rbin, pos)
		parsed := xalParseRelSym(sym)
		if (parsed == nil) {
			return xalCheckObjCapRels(rbin, npos, n, oi, objEe, objCchk, allCexp)
		} else {
			kind := alAt(parsed, 0)
			raw := alAt(parsed, 1)
			alt := alAt(parsed, 2)
			e1 := xalCheckOneCap(kind, raw, oi, objEe, objCchk, allCexp)
			if alTruthy(e1) {
				return e1
			} else {
				e2 := func() any { if alTruthy(alt) { return xalCheckOneCap(kind, alt, oi, objEe, objCchk, allCexp) }; return nil }()
				if alTruthy(e2) {
					return e2
				} else {
					return xalCheckObjCapRels(rbin, npos, n, oi, objEe, objCchk, allCexp)
				}
			}
		}
	}
}

// Verify capability contract consistency for every object's external relocations.
func xalVerifyCapLinksLoop(iobjs []XalIdxObjPair, allCexp XalOwnerMaskMap) any {
	if (iobjs == nil) {
		return nil
	} else {
		pair := alHead(iobjs)
		oi := alHead(pair)
		obj := alTail(pair)
		rbin := alAt(obj, 13)
		rlen := alLen(rbin)
		if (rlen == 0) {
			return xalVerifyCapLinksLoop(alTail(iobjs), allCexp)
		} else {
			objEe := alAt(obj, 20)
			objCchk := xalUnpackU64Map(alAt(obj, 19))
			err := xalCheckObjCapRels(rbin, 0, rlen, oi, objEe, objCchk, allCexp)
			if alTruthy(err) {
				return err
			} else {
				return xalVerifyCapLinksLoop(alTail(iobjs), allCexp)
			}
		}
	}
}

// Enforce cross-unit static capability safety, rejecting pure dynamic closure calls combined with escaping effectful closures.
func xalVerifyCapLinks(iobjs []XalIdxObjPair) any {
	// with-arena
	info := xalCollectCapInfo(iobjs, map[any]any{}, nil, nil)
	allCexp := alAt(info, 0)
	anyEe := alAt(info, 1)
	anyPic := alAt(info, 2)
	if (alTruthy(anyEe) && alTruthy(anyPic)) {
		return "Link error: cannot link pure dynamic closure call with escaping effectful closure"
	} else if (alLen(allCexp) == 0) {
		return nil
	} else {
		return xalVerifyCapLinksLoop(iobjs, allCexp)
	}
}

// Main Linker Entry: returns (values stats-vec err-or-nil)
// stats-vec: #(out-elf elf-bytes code-bytes data-bytes bss-bytes symbols exports rel32 rel64)
// Link XaoObjects into an ELF64 executable using explicit veneer threshold and optional preflight output staging info.
// !caps: (!fs !exec !actors !try)
func xalLinkXaoObjectsWithThreshStaged(objs XalVecList, outElf string, bssSize int64, workers int64, veneerThresh int64, stageInfo any) any {
	if (objs == nil) {
		return alValues(nil, "Cannot link empty object list")
	} else if ((bssSize < 0) || (bssSize > 268435456)) {
		return alValues(nil, "Invalid bss-size (must be 0..268435456)")
	} else if ((workers < 0) || (workers > 64)) {
		return alValues(nil, "Invalid workers (must be 0..64)")
	} else {
		return xalLetChain(
			nil,
			(bindOk(isA64(archErr), xalDetectArch(objs)))(
				iobjs(xalIdxList(objs, 0, nil)),
				failIf(alOr(xalVerifyUniqLinks(iobjs), func() any { return xalVerifyCapLinks(iobjs) })),
				tlay(xalP1LayoutText(iobjs, isA64, veneerThresh)),
				failIf(alAt(tlay, 12)),
				toffsMap(alAt(tlay, 0)),
				initSyms(alAt(tlay, 1)),
				initOff(alAt(tlay, 2)),
				symVa1(alAt(tlay, 4)),
				rtIobjs(alAt(tlay, 5)),
				nonrtIobjs(alAt(tlay, 6)),
				objVmaps(alAt(tlay, 7)),
				objVlists(alAt(tlay, 8)),
				initVmap(alAt(tlay, 9)),
				initVlist(alAt(tlay, 10)),
				codeend(alAt(tlay, 11)),
				dataoff(func() any { if alTruthy(isA64) { return (alWrap((codeend + 65535)) & -65536) }; return xalPageAlign4096(codeend) }()),
				datavaddr(alWrap((4194304 + dataoff))),
				a64Cfg(func() any { if alTruthy(isA64) { return []any{objVmaps, veneerThresh} }; return nil }()),
				bindOk(d1(symVa2, cvaMap1, err2), xalP1Cdata(rtIobjs, 0, datavaddr, symVa1, map[any]any{})),
				d1a(alWrap((d1 + xalAlignPad(d1, 8)))),
				constStartVa(alWrap((datavaddr + d1a))),
				sv2b(alPut(alPut(symVa2, "xa_user_globals_start", constStartVa), "xa_const_globals_start", constStartVa)),
				bindOk(
					d2(symVa3, gvaMap, err3),
					xalP1GmdataStart(iobjs, []any{4, 8, "GDATA_DEF"}, d1a, datavaddr, sv2b),
				),
				d2a(alWrap((d2 + xalAlignPad(d2, 8)))),
				constEndVa(alWrap((datavaddr + d2a))),
				sv3b(alPut(alPut(symVa3, "xa_const_globals_end", constEndVa), "xa_mut_globals_start", constEndVa)),
				bindOk(
					d3(symVa4, mvaMap, err4),
					xalP1GmdataStart(iobjs, []any{5, 9, "MDATA_DEF"}, d2a, datavaddr, sv3b),
				),
				d3a(alWrap((d3 + xalAlignPad(d3, 8)))),
				mutEndVa(alWrap((datavaddr + d3a))),
				sv4b(alPut(alPut(symVa4, "xa_mut_globals_end", mutEndVa), "xa_user_globals_end", mutEndVa)),
				bindOk(d4(symVa5, cvaMap, err5), xalP1Cdata(nonrtIobjs, d3a, datavaddr, sv4b, cvaMap1)),
				func() any {
					nBtbl, hasBtExt, fastBtBytes := xalCollectBtblFast(iobjs, cvaMap, toffsMap, isA64, objVlists)
					return nil
				}(),
				hasBtbl((nBtbl > 0)),
				func() any {
					nExps, dups, hasExt, fastExpBytes := xalCollectExpsFast(iobjs, cvaMap, hasBtbl)
					return nil
				}(),
				d4a(alWrap((d4 + xalAlignPad(d4, 8)))),
				sv5b(alPut(symVa5, "xa_exports_table", alWrap((datavaddr + d4a)))),
				expTblBytes(alWrap((alWrap((alWrap((nExps + 1)) * 24)) + func() any { if alTruthy(hasBtbl) { return alWrap((alWrap((nBtbl + 1)) * 24)) }; return 0 }()))),
				d5(alWrap((d4a + expTblBytes))),
				d5a(alWrap((d5 + xalAlignPad(d5, 8)))),
				needProf((!(alTruthy(alGet(sv5b, "xa_prof_table"))))),
				sv5c(func() any { if alTruthy(needProf) { return alPut(sv5b, "xa_prof_table", alWrap((datavaddr + d5a))) }; return sv5b }()),
				datasz(func() any { if alTruthy(needProf) { return alWrap((d5a + 8)) }; return d5a }()),
				bsspad(xalAlignPad(datasz, 8)),
				symVa0(alPut(sv5c, "xa_bss_base", alWrap((datavaddr + alWrap((datasz + bsspad)))))),
				dmemsz(alWrap((datasz + alWrap((bsspad + bssSize))))),
				startVa(alGet(symVa0, "_start")),
				failWhen((startVa == nil), "Missing entry symbol '_start'"),
				func() any {
					vasMap0, mm1, mr1, missIobjs := xalResolveAllObjs(iobjs, symVa0)
					return nil
				}(),
				func() any {
					mm1e0, mr1e0 := func() any { if alTruthy(hasExt) { return xalCollectExtExpAll(iobjs, cvaMap, symVa0, mm1, mr1) }; return alValues(mm1, mr1) }()
					return nil
				}(),
				func() any {
					mm1e, mr1e := func() any { if alTruthy(hasBtExt) { return xalCollectExtBtblAll(iobjs, cvaMap, symVa0, mm1e0, mr1e0) }; return alValues(mm1e0, mr1e0) }()
					return nil
				}(),
				needLazy(alAnd((!(mr1e == nil)), func() any { return xalHasXcloSym(mr1e) })),
				symVa(func() any { if alTruthy(needLazy) { return xalResolveLazyXclo(iobjs, cvaMap, mm1e, symVa0) }; return symVa0 }()),
				func() any {
					vasMap, mm2, mr2 := func() any { if alTruthy(needLazy) { return xalReresolveMissedObjs(missIobjs, symVa, vasMap0, map[any]any{}, nil) }; return alValues(vasMap0, mm1, mr1) }()
					return nil
				}(),
				func() any {
					mm3, mr3 := xalCheckSymList(initSyms, symVa, mm2, mr2)
					return nil
				}(),
				func() any {
					pubExpBytes, mm4a, mr4a := func() any { if alTruthy(fastExpBytes) { return alValues(fastExpBytes, mm3, mr3) }; return xalBuildExpsSlow(iobjs, []any{cvaMap, dups, hasBtbl}, symVa, mm3, mr3) }()
					return nil
				}(),
				func() any {
					btBytes, _mm4, mr4 := func() any {
					if (!alTruthy(hasBtbl)) {
						return alValues("", mm4a, mr4a)
					} else if alTruthy(fastBtBytes) {
						return alValues(fastBtBytes, mm4a, mr4a)
					} else {
						return xalBuildBtblSlow(iobjs, []any{cvaMap, toffsMap, isA64, objVlists}, symVa, mm4a, mr4a)
					}
				}()
					return nil
				}(),
				failWhen(mr4, xalFormatMissing(reverse(mr4))),
				elfTables(alCons(pubExpBytes, btBytes)),
				pjobs(xalBuildPatchJobs(iobjs, toffsMap, gvaMap, mvaMap, cvaMap, vasMap, workers, a64Cfg, nil)),
				bindOk(pmap(perr), xalRunPatchJobs(pjobs, workers)),
			),
			xalLinkEmitElf64(
				[]any{
					startVa,
					codeend,
					dataoff,
					datavaddr,
					datasz,
					dmemsz,
					iobjs,
					toffsMap,
					pmap,
					initOff,
					initSyms,
					symVa,
					rtIobjs,
					nonrtIobjs,
					elfTables,
					nExps,
					needProf,
					objs,
					bssSize,
					outElf,
					isA64,
					objVlists,
					initVmap,
					initVlist,
					veneerThresh,
					stageInfo,
				},
			),
		)
	}
}

// Link XaoObjects into an ELF64 executable (verify arch/!unique/caps, Pass 1 layout, lazy xclo, Pass 2 parallel patch, emit).
// !caps: (!fs !exec !actors !try)
func xalLinkXaoObjectsWithThresh(objs any, outElf any, bssSize any, workers any, veneerThresh any) any {
	return xalLinkXaoObjectsWithThreshStaged(objs, outElf, bssSize, workers, veneerThresh, nil)
}

// Link XaoObjects into an ELF64 executable using the default 128 MiB AArch64 veneer threshold and optional preflight staging.
// !caps: (!fs !exec !actors !try)
func xalLinkXaoObjectsStaged(objs any, outElf any, bssSize any, workers any, stageInfo any) any {
	return xalLinkXaoObjectsWithThreshStaged(objs, outElf, bssSize, workers, 134217728, stageInfo)
}

// Link XaoObjects into an ELF64 executable using the default 128 MiB AArch64 veneer threshold.
// !caps: (!fs !exec !actors !try)
func xalLinkXaoObjects(objs XalVecList, outElf string, bssSize int64, workers int64) any {
	return xalLinkXaoObjectsWithThreshStaged(objs, outElf, bssSize, workers, 134217728, nil)
}

// Concatenate ELF64 headers, patched .text, synthesized xa_init_program, .data segments, and atomically publish the binary.
// !caps: (!fs !exec !try)
func xalLinkEmitElf64(st []any) any {
	return xalLetChain(
		nil,
		(startVa(alAt(st, 0)))(
			codeend(alAt(st, 1)),
			dataoff(alAt(st, 2)),
			datavaddr(alAt(st, 3)),
			datasz(alAt(st, 4)),
			dmemsz(alAt(st, 5)),
			iobjs(alAt(st, 6)),
			toffsMap(alAt(st, 7)),
			pmap(alAt(st, 8)),
			initOff(alAt(st, 9)),
			initSyms(alAt(st, 10)),
			symVa(alAt(st, 11)),
			rtIobjs(alAt(st, 12)),
			nonrtIobjs(alAt(st, 13)),
			tables(alAt(st, 14)),
			nExps(alAt(st, 15)),
			needProf(alAt(st, 16)),
			objs(alAt(st, 17)),
			bssSize(alAt(st, 18)),
			outElf(alAt(st, 19)),
			isA64(alAt(st, 20)),
			objVlists(alAt(st, 21)),
			initVmap(alAt(st, 22)),
			initVlist(alAt(st, 23)),
			veneerThresh(alAt(st, 24)),
			stageInfo(func() any { if (alLen(st) > 25) { return alAt(st, 25) }; return nil }()),
			palign(func() any { if alTruthy(isA64) { return 65536 }; return 4096 }()),
			ehdr(xalPackEhdrArch(startVa, isA64)),
			pht(xalPackPhdrAlign(5, 0, 4194304, codeend, codeend, palign)),
			phd(xalPackPhdrAlign(6, dataoff, datavaddr, datasz, dmemsz, palign)),
			ch0([]any{phd, pht, ehdr}),
			func() any {
				toff1, ch1 := xalEmitTextsPatched(iobjs, toffsMap, 176, pmap, isA64, objVlists, ch0)
				return nil
			}(),
			ipad(alWrap((initOff - toff1))),
			ch2(func() any { if (ipad > 0) { return alCons(func() any { if alTruthy(isA64) { return xalA64Nops(ipad) }; return xalNops(ipad) }(), ch1) }; return ch1 }()),
			ch3(func() any { if alTruthy(isA64) { return alCons(bytesU32(2835382271), alCons(bytesU32(3506455551), alCons(bytesU32(2432697341), alCons(bytesU32(2847898621), ch2)))) }; return alCons(xalBytesOf([]any{85, 72, 137, 229, 106, 0, 106, 0}), ch2) }()),
			bindOk(
				toff2a(ch4a, errI),
				func() any { if alTruthy(isA64) { return xalEmitInitCallsA64(initSyms, alWrap((initOff + 16)), symVa, initVmap, veneerThresh, ch3) }; return xalEmitInitCalls(initSyms, alWrap((initOff + 8)), symVa, ch3) }(),
			),
			func() any {
				toff2, ch4 := func() any { if (alTruthy(isA64) && alTruthy(initVlist)) { return xalEmitA64Veneers(initVlist, toff2a, ch4a) }; return alValues(toff2a, ch4a) }()
				return nil
			}(),
			ppad(alWrap((dataoff - toff2))),
			ch5(func() any { if (ppad > 0) { return alCons(xalZeros(ppad), ch4) }; return ch4 }()),
			func() any {
				dl1, ch6 := xalEmitCdatasPatched(rtIobjs, 0, pmap, ch5)
				return nil
			}(),
			gp0(xalAlignPad(dl1, 8)),
			ch6a(func() any { if (gp0 > 0) { return alCons(xalZeros(gp0), ch6) }; return ch6 }()),
			func() any {
				dl2, ch7 := xalEmitGmdatas(iobjs, 4, 8, alWrap((dl1 + gp0)), ch6a)
				return nil
			}(),
			mp0(xalAlignPad(dl2, 8)),
			ch7a(func() any { if (mp0 > 0) { return alCons(xalZeros(mp0), ch7) }; return ch7 }()),
			func() any {
				dl3, ch8 := xalEmitGmdatas(iobjs, 5, 9, alWrap((dl2 + mp0)), ch7a)
				return nil
			}(),
			np0(xalAlignPad(dl3, 8)),
			ch8a(func() any { if (np0 > 0) { return alCons(xalZeros(np0), ch8) }; return ch8 }()),
			func() any {
				dl4, ch9 := xalEmitCdatasPatched(nonrtIobjs, alWrap((dl3 + np0)), pmap, ch8a)
				return nil
			}(),
			ep0(xalAlignPad(dl4, 8)),
			ch9a(func() any { if (ep0 > 0) { return alCons(xalZeros(ep0), ch9) }; return ch9 }()),
			ch10(alCons(alTail(tables), alCons(alHead(tables), ch9a))),
			dl5(alWrap((dl4 + alWrap((ep0 + alWrap((alLen(alHead(tables)) + alLen(alTail(tables))))))))),
			pp1(xalAlignPad(dl5, 8)),
			ch10a(func() any { if (pp1 > 0) { return alCons(xalZeros(pp1), ch10) }; return ch10 }()),
			ch11(func() any { if alTruthy(needProf) { return alCons(bytesU64(0), ch10a) }; return ch10a }()),
			elfBytes(bytesConcat(reverse(ch11))),
			nRel32(alWrap((xalCountRelsLoop(objs, 11, 0) + xalListLen(initSyms)))),
			nRel64(alWrap((xalCountRelsLoop(objs, 12, 0) + alWrap((nExps * 2))))),
		),
		func() any {
			if (!(alLen(elfBytes) == alWrap((dataoff + datasz)))) {
				return alValues(nil, "Internal ELF64 size mismatch")
			} else if alTruthy(xalPublishElfWithStage(elfBytes, outElf, stageInfo)) {
				return alValues([]any{
					outElf,
					alLen(elfBytes),
					alWrap((codeend - 176)),
					datasz,
					bssSize,
					alLen(symVa),
					nExps,
					nRel32,
					nRel64,
				}, nil)
			} else {
				return alValues(nil, alCat("Failed to write ELF64 atomically to ", outElf))
			}
		}(),
	)
}

// Send one initial job to each spawned actor worker and return remaining queued jobs plus active count.
// !caps: !actors
func xalDispatchInit[A any](pids []AlPid[any], jobs []A, pending int64) (any, any) {
	if ((pids == nil) || (jobs == nil)) {
		return jobs, pending
	} else {
		send(alHead(pids), alHead(jobs))
		return xalDispatchInit(alTail(pids), alTail(jobs), alWrap((pending + 1)))
	}
}

// 8a. Parallel Source Content Hashing (keeps 3.5MB+ source strings OFF main thread GC heap!)
// Read a source file under xa-try, returning nil on I/O error.
// !caps: (!fs-ro !try)
func xalReadInput(path string) any {
	result := xaTry(
		func() any {
			return readFile(path)
		},
	)
	if alEq(alAt(result, 0), alSym("ok")) {
		return alAt(result, 1)
	} else {
		return nil
	}
}

// Stat and read a non-directory file without !try for worker actor contexts.
// !caps: !fs-ro
func xalReadInputNotry(path string) any {
	st := sysStat(path)
	if ((st == nil) || alTruthy(nth(3, st))) {
		return nil
	} else {
		return readFile(path)
	}
}

// Stat, read, and SHA-256 hash a worker's assigned batch of source files off the main heap.
// !caps: (!fs-ro !try)
func xalHashBatchLoop(items []XalIntStrPair, acc XalVecList) []any {
	if (items == nil) {
		return []any{alSym("ok"), reverse(acc)}
	} else {
		it := alHead(items)
		idx := alHead(it)
		p := alTail(it)
		st := xalStatQuiet(p)
		if (st == nil) {
			return []any{alSym("err"), alCat("Source file not found or inaccessible: ", p)}
		} else {
			sz := alHead(st)
			mt := alHead(alTail(st))
			src := xalReadInput(p)
			if (src == nil) {
				return []any{alSym("err"), alCat("Cannot read source file: ", p)}
			} else {
				return xalHashBatchLoop(alTail(items), alCons([]any{idx, p, sz, mt, xalHash16(src)}, acc))
			}
		}
	}
}

// Actor worker entrypoint that hashes a batch of source files and replies to the coordinator.
// !caps: (!fs-ro !actors !try)
func xalHashWorkerFn(parent AlPid[any], batch []XalIntStrPair) any {
	return send(parent, xalHashBatchLoop(batch, nil))
}

// Prepend an item into bucket bi of a round-robin worker batch vector.
func xalBucketAdd[A any](bvec [][]A, bi int64, item A) [][]A {
	return alPut(bvec, bi, alCons(item, alAt(bvec, bi)))
}

// Partition manifest paths round-robin across nw worker buckets for parallel content hashing.
func xalSplitBatchesLoop(paths XalStrList, idx int64, nw int64, bvec [][]XalIntStrPair) [][]XalIntStrPair {
	if (paths == nil) {
		return bvec
	} else {
		bi := alMod(idx, nw)
		return xalSplitBatchesLoop(
			alTail(paths),
			alWrap((idx + 1)),
			nw,
			xalBucketAdd(bvec, bi, alCons(idx, alHead(paths))),
		)
	}
}

// Allocate a vector of n nil slots to hold worker job buckets.
func xalMakeNilVecLoop(n int64, acc [][]XalIntStrPair) [][]XalIntStrPair {
	if (n <= 0) {
		return alApply(vec, acc)
	} else {
		return xalMakeNilVecLoop(alWrap((n - 1)), alCons(nil, acc))
	}
}

// Spawn one content-hashing actor per populated bucket.
// !caps: (!fs-ro !actors !try)
func xalSpawnHashBatches(bvec [][]XalIntStrPair, i int64, nw int64, parent AlPid[any]) any {
	if (i >= nw) {
		return nil
	} else {
		spawn(xalHashWorkerFn, []any{parent, reverse(alAt(bvec, i))})
		return xalSpawnHashBatches(bvec, alWrap((i + 1)), nw, parent)
	}
}

// Merge a worker's returned (idx, path, size, mtime, hash16) records into the index map.
func xalInsertHashBatch(ents XalVecList, hmap XalIdxVecMap) XalIdxVecMap {
	if (ents == nil) {
		return hmap
	} else {
		e := alHead(ents)
		return xalInsertHashBatch(alTail(ents), alPut(hmap, alAt(e, 0), e))
	}
}

// Collect results from all spawned hashing workers, preserving the first I/O error if any.
// !caps: !actors
func xalRecvHashBatches(rem int64, hmap XalIdxVecMap, firstErr any) (any, any) {
	if (rem <= 0) {
		return hmap, firstErr
	} else {
		res := func() any {
			__xar_msg := alRecv() // recv-match
			if (alIsVec(__xar_msg) && (alLen(__xar_msg) == 2) && (alAt(__xar_msg, 0) == alSym("err")) && true) {
				msg := alAt(__xar_msg, 1)
				_ = msg
				return alCons(nil, msg)
			}
			if (alIsVec(__xar_msg) && (alLen(__xar_msg) == 2) && (alAt(__xar_msg, 0) == alSym("ok")) && true) {
				items := alAt(__xar_msg, 1)
				_ = items
				return alCons(true, items)
			}
			return nil
		}()
		if alTruthy(alHead(res)) {
			return xalRecvHashBatches(alWrap((rem - 1)), xalInsertHashBatch(alTail(res), hmap), firstErr)
		} else {
			return xalRecvHashBatches(alWrap((rem - 1)), hmap, alOr(firstErr, func() any { return alTail(res) }))
		}
	}
}

// Reconstruct the manifest-ordered fstats list from the index-keyed hash result map.
func xalCollectOrderedFstats(hmap XalIdxVecMap, i int64, n int64, acc XalVecList) XalVecList {
	if (i >= n) {
		return reverse(acc)
	} else {
		return xalCollectOrderedFstats(hmap, alWrap((i + 1)), n, alCons(alGet(hmap, i), acc))
	}
}

// Stat, read, and SHA-256 hash manifest source files sequentially, retaining in-memory sources up to 4 MiB total.
// !caps: (!fs-ro !try)
func xalHashSeqFstatsSrcs(paths XalStrList, idx int64, acc XalVecList, srcMap any, totSz int64) (any, any, any) {
	if (paths == nil) {
		return reverse(acc), srcMap, nil
	} else {
		p := alHead(paths)
		st := xalStatQuiet(p)
		if (st == nil) {
			return nil, nil, alCat("Source file not found or inaccessible: ", p)
		} else {
			sz := alHead(st)
			mt := alHead(alTail(st))
			src := xalReadInput(p)
			if (src == nil) {
				return nil, nil, alCat("Cannot read source file: ", p)
			} else {
				ntot := alWrap((totSz + alLen(src)))
				nsmap := func() any { if ((!(srcMap == nil)) && (ntot <= 4194304)) { return alPut(srcMap, idx, src) }; return nil }()
				return xalHashSeqFstatsSrcs(
					alTail(paths),
					alWrap((idx + 1)),
					alCons([]any{idx, p, sz, mt, xalHash16(src)}, acc),
					nsmap,
					ntot,
				)
			}
		}
	}
}

// Estimate source work without reading bytes; an inconclusive stat keeps the existing parallel path.
// local
// !caps: (!fs-ro !try)
func xalSourceWorkAtLeastP(paths XalStrList, remaining int64) bool {
	if (paths == nil) {
		return nil
	} else {
		st := xalStatQuiet(alHead(paths))
		if ((st == nil) || (alHead(st) >= remaining)) {
			return true
		} else {
			return xalSourceWorkAtLeastP(alTail(paths), alWrap((remaining - alHead(st))))
		}
	}
}

// Keep low-volume sources in RAM to avoid reading and hashing them again after a plan miss.
// !caps: (!fs-ro !actors !try)
func xalHashAllSourcesWithSrcs(paths XalStrList, workers int64) (any, any, any) {
	n := xalListLen(paths)
	if ((workers <= 1) ||
		(n < 16) ||
		((n <= 64) && (!(alTruthy(xalSourceWorkAtLeastP(paths, 1048576)))))) {
		return xalHashSeqFstatsSrcs(paths, 0, nil, map[any]any{}, 0)
	} else {
		nw := xalMin2(workers, n)
		bvec := xalSplitBatchesLoop(paths, 0, nw, xalMakeNilVecLoop(nw, nil))
		xalSpawnHashBatches(bvec, 0, nw, self())
		hmap, err := xalRecvHashBatches(nw, map[any]any{}, nil)
		if alTruthy(err) {
			return nil, nil, err
		} else {
			return xalCollectOrderedFstats(hmap, 0, n, nil), nil, nil
		}
	}
}

// 8a2. Parallel Signature Scanning (workers read their own file path, zero main-heap src garbage!)
// Re-read a source file under xa-try and verify its SHA-256 still matches the pre-hashed expected digest (TOCTOU guard).
// !caps: (!fs-ro !try)
func xalReadMatchingSource(path string, expected string) any {
	source := xalReadInput(path)
	if (alTruthy(source) && alEqual(xalHash16(source), expected)) {
		return source
	} else {
		return nil
	}
}

// Re-read a source file without !try and verify its SHA-256 matches the expected digest (TOCTOU guard).
// !caps: !fs-ro
func xalReadMatchingSourceNotry(path string, expected string) any {
	source := xalReadInputNotry(path)
	if (alTruthy(source) && alEqual(xalHash16(source), expected)) {
		return source
	} else {
		return nil
	}
}

// Verify a job's source file has not changed (or reuse pre-verified src-map entry) and run the signature scanner.
// !caps: (!fs-ro !try)
func xalScanMatchingSourceWith(job any, srcMap any) any {
	cached := func() any { if alTruthy(srcMap) { return alGet(srcMap, alAt(job, 0)) }; return nil }()
	source := alOr(cached, func() any { return xalReadMatchingSource(alAt(job, 1), alAt(job, 4)) })
	if (source == nil) {
		return nil
	} else {
		return xalScanSummary(source, alAt(job, 2), alAt(job, 3), alAt(job, 4))
	}
}

// Verify a job's source file has not changed and run the signature scanner to build its XSG8 summary.
// !caps: (!fs-ro !try)
func xalScanMatchingSource(job []any) any {
	return xalScanMatchingSourceWith(job, nil)
}

// Actor worker loop receiving signature-scan jobs and replying with scanned summaries until nil shutdown.
// !caps: (!fs-ro !actors !try)
func xalScanWorkerLoop(parent AlPid[any]) any {
	cont := func() any {
		__xar_msg := alRecv() // recv-match
		if (__xar_msg == nil) {
			return nil
		}
		job := __xar_msg
		_ = job
		send(parent, []any{alSym("ok"), self(), alAt(job, 0), xalScanMatchingSource(job)})
		return true
	}()
	if alTruthy(cont) {
		return xalScanWorkerLoop(parent)
	} else {
		return nil
	}
}

// Coordinator loop feeding signature-scan misses to workers and collecting indexed scan results.
// !caps: !actors
func xalScanPoolLoop(remJobs XalVecList, pending int64, resMap map[int64]any) map[int64]any {
	if (pending <= 0) {
		return resMap
	} else {
		msg := func() any {
			__xar_msg := alRecv() // recv-match
			if (alIsVec(__xar_msg) && (alLen(__xar_msg) == 4) && (alAt(__xar_msg, 0) == alSym("ok")) && true && true && true) {
				wpid := alAt(__xar_msg, 1)
				_ = wpid
				idx := alAt(__xar_msg, 2)
				_ = idx
				sum := alAt(__xar_msg, 3)
				_ = sum
				return []any{wpid, idx, sum}
			}
			return nil
		}()
		wpid := alAt(msg, 0)
		idx := alAt(msg, 1)
		sum := alAt(msg, 2)
		nmap := alPut(resMap, idx, sum)
		if (remJobs == nil) {
			send(wpid, nil)
			return xalScanPoolLoop(nil, alWrap((pending - 1)), nmap)
		} else {
			send(wpid, alHead(remJobs))
			return xalScanPoolLoop(alTail(remJobs), pending, nmap)
		}
	}
}

// Scan signature-cache misses sequentially, reusing in-memory src-map entries when available.
// !caps: (!fs-ro !try)
func xalRunScanSeqWith(misses XalVecList, srcMap any, acc map[int64]any) map[int64]any {
	if (misses == nil) {
		return acc
	} else {
		job := alHead(misses)
		sum := xalScanMatchingSourceWith(job, srcMap)
		return xalRunScanSeqWith(alTail(misses), srcMap, alPut(acc, alAt(job, 0), sum))
	}
}

// Spawn n actor workers for parallel Lisp signature scanning.
// !caps: (!fs-ro !actors !try)
func xalSpawnScanWorkers(parent AlPid[any], n int64, acc []AlPid[any]) []AlPid[any] {
	if (n <= 0) {
		return acc
	} else {
		return xalSpawnScanWorkers(
			parent,
			alWrap((n - 1)),
			alCons(spawn(xalScanWorkerLoop, []any{parent}), acc),
		)
	}
}

// Scan all signature-cache misses sequentially (when src-map is available or small) or via an LPT-sorted actor pool.
// !caps: (!fs-ro !actors !try)
func xalRunScanMissesWith(misses XalVecList, workers int64, srcMap any) map[int64]any {
	if (misses == nil) {
		return map[any]any{}
	} else if ((!(srcMap == nil)) || (workers <= 1) || (alTail(misses) == nil)) {
		return xalRunScanSeqWith(misses, srcMap, map[any]any{})
	} else {
		sorted := xalSortVdesc(misses, 2)
		nw := xalMin2(workers, xalListLen(sorted))
		pids := xalSpawnScanWorkers(self(), nw, nil)
		rem, pend := xalDispatchInit(pids, sorted, 0)
		return xalScanPoolLoop(rem, pend, map[any]any{})
	}
}

// 8b. Parallel XAO Compilation (sys-exec -> parse XAO1 -> encode XAO7 -> atomic write)
// Return the last maxn bytes of compiler stdout/stderr for concise error diagnostics.
func xalTailStr(s string, maxn int64) string {
	n := alLen(s)
	if (n <= maxn) {
		return s
	} else {
		return alSub(s, alWrap((n - maxn)), n)
	}
}

// Map an XAO1 text compiler entrypoint name to its direct binary XAO7 counterpart.
func xalXao6EntryName(fn string) any {
	if alEqual(fn, "xa-compile-xao-a64") {
		return "xa-compile-xao7-a64"
	} else if alEqual(fn, "xa-compile-xao-air-x64") {
		return "xa-compile-xao7-air-x64"
	} else if alEqual(fn, "xa-compile-xao-a64-xme") {
		return "xa-compile-xao7-a64-xme"
	} else if alEqual(fn, "xa-compile-xao-air-x64-xme") {
		return "xa-compile-xao7-air-x64-xme"
	} else if alEqual(fn, "xa-compile-stdlib-xao-a64") {
		return "xa-compile-stdlib-xao7-a64"
	} else if alEqual(fn, "xa-compile-stdlib-xao-air-x64") {
		return "xa-compile-stdlib-xao7-air-x64"
	} else if alEqual(fn, "xa-compile-rt-xao-a64") {
		return "xa-compile-rt-xao7-a64"
	} else if alEqual(fn, "xa-compile-rt-xao-air-x64") {
		return "xa-compile-rt-xao7-air-x64"
	} else {
		return nil
	}
}

// Return whether a compiler argv token consumes the following argument as its value.
// local
func xalXao6ValFlagP(a string) bool {
	return (alEqual(a, "--arg") ||
		alEqual(a, "--args") ||
		alEqual(a, "--int-arg") ||
		alEqual(a, "--file-arg") ||
		alEqual(a, "--file-arg2") ||
		alEqual(a, "--aln-file-arg") ||
		alEqual(a, "--aln-manifest") ||
		alEqual(a, "--out") ||
		alEqual(a, "--out-elf") ||
		alEqual(a, "--out-elf-hex") ||
		alEqual(a, "--out-elf-raw") ||
		alEqual(a, "--jit-aln") ||
		alEqual(a, "--gc-size") ||
		alEqual(a, "--gc-thresh") ||
		alEqual(a, "-s") ||
		alEqual(a, "--bench"))
}

// Scan compiler argv tokens after argv[0] for `--call <fn>` and rewrite `<fn>` to its direct XAO7 entrypoint.
// local
func xalXao6CmdLoop(args XalStrList, revPfx XalStrList) XalStrList {
	if (args == nil) {
		return nil
	} else {
		a := alHead(args)
		rest := alTail(args)
		if alEqual(a, "--") {
			return nil
		} else if (alEqual(a, "--call") && pairp(rest)) {
			x6 := xalXao6EntryName(alHead(rest))
			if alTruthy(x6) {
				return append(reverse(revPfx), alCons("--call", alCons(x6, alTail(rest))))
			} else {
				panic("non-exhaustive")
			}
		} else if (alTruthy(xalXao6ValFlagP(a)) && pairp(rest)) {
			return xalXao6CmdLoop(alTail(rest), alCons(alHead(rest), alCons(a, revPfx)))
		} else {
			return xalXao6CmdLoop(rest, alCons(a, revPfx))
		}
	}
}

// Rewrite a compiler argv list to try the direct binary XAO7 entrypoint when available.
func xalXao6Cmd(cmd XalStrList) XalStrList {
	if (pairp(cmd) == nil) {
		return nil
	} else {
		tail := xalXao6CmdLoop(alTail(cmd), nil)
		if alTruthy(tail) {
			return alCons(alHead(cmd), tail)
		} else {
			panic("non-exhaustive")
		}
	}
}

// Detect an 'Unknown exported/--call function' error indicating an older compiler lacking direct XAO7 entrypoints.
func xalXao6MissingErrP(outS string, errS string) bool {
	return ((stringFind(errS, "Unknown exported function", 0) >= 0) ||
		(stringFind(outS, "Unknown exported function", 0) >= 0) ||
		(stringFind(errS, "Unknown --call function", 0) >= 0) ||
		(stringFind(outS, "Unknown --call function", 0) >= 0))
}

// Execute the compiler to emit an object file, preferring direct XAO7 with automatic fallback to XAO1.
// !caps: (!io !fs !exec)
func xalCompileOneXaoExec(cmd XalStrList, tmpXao1 string) any {
	x6Cmd := xalXao6Cmd(cmd)
	if (x6Cmd == nil) {
		return sysExec(append(cmd, []any{"--raw", "--out", tmpXao1}), "")
	} else {
		r6 := sysExec(append(x6Cmd, []any{"--raw", "--out", tmpXao1}), "")
		rc6 := alHead(r6)
		if (rc6 == 0) {
			return r6
		} else if alTruthy(xalXao6MissingErrP(alHead(alTail(r6)), nth(2, r6))) {
			sysUnlink(tmpXao1)
			return sysExec(append(cmd, []any{"--raw", "--out", tmpXao1}), "")
		} else {
			return r6
		}
	}
}

// Invoke the compiler into a temp file, convert XAO1 to XAO7 if needed, and atomically write an HMAC-signed .xao2.
// !caps: (!io !fs !exec)
func xalCompileOneXaoNt(cmd XalStrList, outXao2 string, label string, cacheDir string, tag string, key string, ts string) any {
	tmpXao1 := xalPathJoin(cacheDir, alCat(".tmp_x1_", tag, "_", ts, ".xao"))
	res := xalCompileOneXaoExec(cmd, tmpXao1)
	rc := alHead(res)
	outS := alHead(alTail(res))
	errS := nth(2, res)
	if (!(rc == 0)) {
		sysUnlink(tmpXao1)
		return bytesConcat(
			[]any{
				"Compiler failed for ",
				label,
				" (rc=",
				alStr(rc),
				"):\nstdout: ",
				xalTailStr(outS, 800),
				"\nstderr: ",
				xalTailStr(errS, 800),
			},
		)
	} else {
		st := sysStat(tmpXao1)
		if ((st == nil) || (alHead(st) <= 0)) {
			sysUnlink(tmpXao1)
			return alCat("Compiler produced empty .xao for ", label)
		} else {
			raw := readFile(tmpXao1)
			if ((alLen(raw) >= 92) && alTruthy(stringEqAt(raw, 0, "XAO7"))) {
				xalDecodeXao2(raw)
				if (alTruthy(sysRename(tmpXao1, outXao2)) &&
					alTruthy(xalAtomicWriteTs(
						hmacSha256(key, xalMacMsg(outXao2, raw)),
						xalMacPath(outXao2),
						384,
						alCat(tag, "m"),
						ts,
					))) {
					return nil
				} else {
					sysUnlink(tmpXao1)
					return alCat("Failed writing XAO2 for ", label)
				}
			} else {
				sysUnlink(tmpXao1)
				obj, perr := xalParseXao1(raw)
				if alTruthy(perr) {
					return alCat("Failed parsing XAO1 for ", label, ": ", perr)
				} else {
					x2 := xalEncodeXao2(obj)
					if alTruthy(xalAtomicWriteAuthTs(key, x2, outXao2, 420, tag, ts)) {
						return nil
					} else {
						return alCat("Failed writing XAO2 for ", label)
					}
				}
			}
		}
	}
}

// Compile job vec (7 slots): #(kind arg1 arg2 arg3 arg4 out-xao2 sort-size)
// Execute an 'iface' job: TOCTOU-verify source, run xa-xao-iface (or, when slot 3 carries phase-2 sibling
// `(xif-meta ...)` items, xa-xao-iface-with), and atomically write an HMAC-signed .xif file.
// !caps: (!io !fs !exec)
func xalExecIfaceJobNt(job []any, ts string) any {
	comp := alAt(job, 1)
	srcPath := alAt(job, 2)
	items := alAt(job, 3)
	meta := alAt(job, 4)
	out := alAt(job, 5)
	cdir := alAt(meta, 0)
	idx := alAt(meta, 1)
	origPath := alVecGetOr(meta, 3, srcPath)
	source := xalReadMatchingSourceNotry(srcPath, alAt(meta, 2))
	suffix := alCat("i", alStr(idx), "_", ts, ".aln")
	srcTmp := xalPathJoin(cdir, alCat(".tmp_isrc_", suffix))
	itmTmp := xalPathJoin(cdir, alCat(".tmp_iitm_", suffix))
	outTmp := xalPathJoin(cdir, alCat(".tmp_xif_", suffix))
	if (source == nil) {
		return alCat("Source changed during XAO build: ", origPath)
	} else {
		bytesWriteFile(source, srcTmp, 420)
		if alTruthy(items) {
			bytesWriteFile(items, itmTmp, 420)
		}
		argv := func() any {
			if alTruthy(items) {
				return []any{
					comp,
					"--call",
					xalXmeCallFn("xa-xao-iface-with", srcPath),
					"--aln-file-arg",
					srcTmp,
					"--aln-file-arg",
					itmTmp,
					"--raw",
					"--out",
					outTmp,
				}
			} else {
				return []any{
					comp,
					"--call",
					xalXmeCallFn("xa-xao-iface", srcPath),
					"--aln-file-arg",
					srcTmp,
					"--raw",
					"--out",
					outTmp,
				}
			}
		}()
		res := sysExec(argv, "")
		rc := alHead(res)
		sysUnlink(srcTmp)
		if alTruthy(items) {
			sysUnlink(itmTmp)
		}
		if (!(rc == 0)) {
			sysUnlink(outTmp)
			return bytesConcat(
				[]any{
					"Compiler failed for ",
					origPath,
					" (interface, rc=",
					alStr(rc),
					"):\nstdout: ",
					xalTailStr(alHead(alTail(res)), 800),
					"\nstderr: ",
					xalTailStr(nth(2, res), 800),
				},
			)
		} else {
			st := sysStat(outTmp)
			if ((st == nil) || (alHead(st) <= 0)) {
				sysUnlink(outTmp)
				return alCat("Compiler produced empty interface for ", origPath)
			} else {
				txt := readFile(outTmp)
				sysUnlink(outTmp)
				_rec, perr := xalXifParse(txt)
				if alTruthy(perr) {
					return alCat("Compiler produced malformed interface for ", origPath, ": ", perr)
				} else if alTruthy(xalAtomicWriteAuthTs(alAt(job, 7), txt, out, 420, alCat("xif", alStr(idx)), ts)) {
					return nil
				} else {
					return alCat("Failed writing interface for ", origPath)
				}
			}
		}
	}
}

// Execute an 'mexp' job: verify source and HMAC-authenticated macro prelude, run xa-xao-expand-unit, and cache .xme.
// !caps: (!io !fs !exec)
func xalExecMexpJobNt(job []any, ts string) any {
	comp := alAt(job, 1)
	srcPath := alAt(job, 2)
	prePath := alAt(job, 3)
	meta := alAt(job, 4)
	out := alAt(job, 5)
	secret := alAt(job, 7)
	cdir := alAt(meta, 0)
	idx := alAt(meta, 1)
	srcH16 := alAt(meta, 2)
	srcSha := alAt(meta, 3)
	preSha := alAt(meta, 4)
	compKey := alAt(meta, 5)
	source := xalReadMatchingSourceNotry(srcPath, srcH16)
	preSrc := xalReadAuthenticNotry(secret, prePath)
	suffix := alCat("m", alStr(idx), "_", ts, ".aln")
	srcTmp := xalPathJoin(cdir, alCat(".tmp_msrc_", suffix))
	preTmp := xalPathJoin(cdir, alCat(".tmp_mpre_", suffix))
	outTmp := xalPathJoin(cdir, alCat(".tmp_xme_", suffix))
	if ((source == nil) || (!(alEqual(xalSha256Hex(source), srcSha)))) {
		return alCat("Source changed during XAO build: ", srcPath)
	} else if ((preSrc == nil) || (!(alEqual(xalSha256MultiHex([]any{compKey, "xmac2", preSrc}), preSha)))) {
		return alCat("Macro prelude authentication failed: ", prePath)
	} else {
		bytesWriteFile(source, srcTmp, 420)
		bytesWriteFile(preSrc, preTmp, 420)
		res := sysExec(
			[]any{
				comp,
				"--call",
				"xa-xao-expand-unit-xme",
				"--aln-file-arg",
				srcTmp,
				"--aln-file-arg",
				preTmp,
				"--arg",
				alStr(idx),
				"--raw",
				"--out",
				outTmp,
			},
			"",
		)
		rc := alHead(res)
		sysUnlink(srcTmp)
		sysUnlink(preTmp)
		if (!(rc == 0)) {
			sysUnlink(outTmp)
			return bytesConcat(
				[]any{
					"Compiler failed for ",
					srcPath,
					" (macro expansion, rc=",
					alStr(rc),
					"):\nstdout: ",
					xalTailStr(alHead(alTail(res)), 800),
					"\nstderr: ",
					xalTailStr(nth(2, res), 800),
				},
			)
		} else {
			st := sysStat(outTmp)
			if ((st == nil) || (alHead(st) < 0)) {
				sysUnlink(outTmp)
				return alCat("Compiler produced no macro expansion output for ", srcPath)
			} else {
				txt := func() any { if (alHead(st) == 0) { return "" }; return readFile(outTmp) }()
				sysUnlink(outTmp)
				if ((xalParseXmeMeta(txt) == nil) || (!(alEq(alAt(tryParseLisp(txt), 0), alSym("ok"))))) {
					return alCat("Compiler produced malformed macro expansion for ", srcPath)
				} else if alTruthy(xalAtomicWriteAuthTs(secret, txt, out, 420, alCat("xme", alStr(idx)), ts)) {
					return nil
				} else {
					return alCat("Failed writing macro expansion for ", srcPath)
				}
			}
		}
	}
}

// Execute a base (_runtime/_stdlib) or user-unit XAO compilation job with TOCTOU-checked temp inputs.
// !caps: (!io !fs !exec)
func xalExecCompileJobXaoNt(job []any, ts string) any {
	kind := alAt(job, 0)
	comp := alAt(job, 1)
	outXao2 := alAt(job, 5)
	if alEq(kind, alSym("base")) {
		callFn := alAt(job, 2)
		label := alAt(job, 3)
		cdir := alAt(job, 4)
		return xalCompileOneXaoNt([]any{comp, "--call", callFn}, outXao2, label, cdir, label, alAt(job, 7), ts)
	} else {
		srcPath := alAt(job, 2)
		objId := alAt(job, 3)
		meta := alAt(job, 4)
		stem := alAt(meta, 0)
		extB := alAt(meta, 1)
		cdir := alAt(meta, 2)
		idx := alAt(meta, 3)
		origPath := alVecGetOr(meta, 5, srcPath)
		modeTag := alVecGetOr(meta, 6, nil)
		tcMode := alVecGetOr(meta, 7, "")
		callFn := xalXmeCallFn(
			func() any {
				if (alEq(modeTag, true) || alEqual(modeTag, "aarch64-linux")) {
					return "xa-compile-xao-a64"
				} else {
					return "xa-compile-xao-air-x64"
				}
			}(),
			srcPath,
		)
		source := xalReadMatchingSourceNotry(srcPath, alAt(meta, 4))
		tag := alCat("u", alStr(idx))
		suffix := alCat(tag, "_", ts, "_", objId, stem, ".aln")
		extTmp := xalPathJoin(cdir, alCat(".tmp_ext_", suffix))
		srcTmp := xalPathJoin(cdir, alCat(".tmp_source_", suffix))
		tcArgv := func() any {
			if alEqual(tcMode, "strict") {
				return []any{
					comp,
					"--call",
					callFn,
					"--strict-types",
					"--aln-file-arg",
					srcTmp,
					"--arg",
					objId,
					"--aln-file-arg",
					extTmp,
				}
			} else if alEqual(tcMode, "notc") {
				return []any{
					comp,
					"--call",
					callFn,
					"--no-typecheck",
					"--aln-file-arg",
					srcTmp,
					"--arg",
					objId,
					"--aln-file-arg",
					extTmp,
				}
			} else {
				return []any{
					comp,
					"--call",
					callFn,
					"--aln-file-arg",
					srcTmp,
					"--arg",
					objId,
					"--aln-file-arg",
					extTmp,
				}
			}
		}()
		if (source == nil) {
			return alCat("Source changed during XAO build: ", origPath)
		} else {
			bytesWriteFile(extB, extTmp, 420)
			bytesWriteFile(source, srcTmp, 420)
			err := xalCompileOneXaoNt(
				tcArgv,
				outXao2,
				alCat(stem, " (", origPath, ")"),
				cdir,
				tag,
				alAt(job, 7),
				ts,
			)
			sysUnlink(extTmp)
			sysUnlink(srcTmp)
			return err
		}
	}
}

// Unlink any leftover temporary data or .mac sidecar files from an aborted atomic cache write.
// !caps: !fs
func xalCleanupAtomicTmps(outPath string, tag string, ts string) any {
	dir := xalPathDirname(outPath)
	base := xalPathBasename(outPath)
	mpath := xalMacPath(outPath)
	mdir := xalPathDirname(mpath)
	mbase := xalPathBasename(mpath)
	sysUnlink(xalPathJoin(dir, alCat(".tmp_", tag, "_", ts, "_", base)))
	sysUnlink(xalPathJoin(mdir, alCat(".tmp_", tag, "m_", ts, "_", mbase)))
	return nil
}

// Clean up all temporary input/output/atomic files created by a failed or aborted compile/iface/mexp job.
// !caps: !fs
func xalCleanupJobTmps(job []any, ts string) any {
	kind := alAt(job, 0)
	out := alAt(job, 5)
	if alEq(kind, alSym("iface")) {
		meta := alAt(job, 4)
		cdir := alAt(meta, 0)
		idx := alAt(meta, 1)
		suffix := alCat("i", alStr(idx), "_", ts, ".aln")
		sysUnlink(xalPathJoin(cdir, alCat(".tmp_isrc_", suffix)))
		sysUnlink(xalPathJoin(cdir, alCat(".tmp_iitm_", suffix)))
		sysUnlink(xalPathJoin(cdir, alCat(".tmp_xif_", suffix)))
		return xalCleanupAtomicTmps(out, alCat("xif", alStr(idx)), ts)
	} else if alEq(kind, alSym("mexp")) {
		meta := alAt(job, 4)
		cdir := alAt(meta, 0)
		idx := alAt(meta, 1)
		suffix := alCat("m", alStr(idx), "_", ts, ".aln")
		sysUnlink(xalPathJoin(cdir, alCat(".tmp_msrc_", suffix)))
		sysUnlink(xalPathJoin(cdir, alCat(".tmp_mpre_", suffix)))
		sysUnlink(xalPathJoin(cdir, alCat(".tmp_xme_", suffix)))
		return xalCleanupAtomicTmps(out, alCat("xme", alStr(idx)), ts)
	} else if alEq(kind, alSym("base")) {
		label := alAt(job, 3)
		cdir := alAt(job, 4)
		sysUnlink(xalPathJoin(cdir, alCat(".tmp_x1_", label, "_", ts, ".xao")))
		return xalCleanupAtomicTmps(out, label, ts)
	} else {
		objId := alAt(job, 3)
		meta := alAt(job, 4)
		stem := alAt(meta, 0)
		cdir := alAt(meta, 2)
		idx := alAt(meta, 3)
		tag := alCat("u", alStr(idx))
		suffix := alCat(tag, "_", ts, "_", objId, stem, ".aln")
		sysUnlink(xalPathJoin(cdir, alCat(".tmp_ext_", suffix)))
		sysUnlink(xalPathJoin(cdir, alCat(".tmp_source_", suffix)))
		sysUnlink(xalPathJoin(cdir, alCat(".tmp_x1_", tag, "_", ts, ".xao")))
		return xalCleanupAtomicTmps(out, tag, ts)
	}
}

// Dispatch a tagged compile job ('iface, 'mexp, 'base, or 'user) without !try.
// !caps: (!io !fs !exec)
func xalExecCompileJobNt(job []any, ts string) any {
	if alEq(alAt(job, 0), alSym("iface")) {
		return xalExecIfaceJobNt(job, ts)
	} else if alEq(alAt(job, 0), alSym("mexp")) {
		return xalExecMexpJobNt(job, ts)
	} else {
		return xalExecCompileJobXaoNt(job, ts)
	}
}

// Run a compile job under xa-try, cleaning up all temporary files if an exception occurs.
// !caps: (!io !fs !exec !try)
func xalExecCompileJob(job []any) any {
	ts := alStr(sysTimeNs())
	tr := xaTry(
		func() any {
			return xalExecCompileJobNt(job, ts)
		},
	)
	if alEq(alAt(tr, 0), alSym("ok")) {
		return alAt(tr, 1)
	} else {
		xalCleanupJobTmps(job, ts)
		return alAt(tr, 1)
	}
}

// Actor worker loop executing compile/iface/mexp jobs under xa-try and reporting ok/err until nil shutdown.
// !caps: (!io !fs !exec !actors !try)
func xalCompWorkerLoop(parent AlPid[any]) any {
	cont := func() any {
		__xar_msg := alRecv() // recv-match
		if (__xar_msg == nil) {
			return nil
		}
		job := __xar_msg
		_ = job
		ts := alStr(sysTimeNs())
		tr := xaTry(
			func() any {
				return xalExecCompileJobNt(job, ts)
			},
		)
		err := func() any {
			if alEq(alAt(tr, 0), alSym("ok")) {
				return alAt(tr, 1)
			} else {
				xalCleanupJobTmps(job, ts)
				return alAt(tr, 1)
			}
		}()
		if alTruthy(err) {
			send(parent, []any{alSym("err"), self(), err})
		} else {
			send(parent, []any{alSym("ok"), self(), nil})
		}
		return true
	}()
	if alTruthy(cont) {
		return xalCompWorkerLoop(parent)
	} else {
		return nil
	}
}

// Coordinator loop feeding compile jobs to workers and stopping dispatch on the first error while draining in-flight jobs.
// !caps: !actors
func xalCompPoolLoop(remJobs XalVecList, pending int64, firstErr any) any {
	if (pending <= 0) {
		return firstErr
	} else {
		msg := func() any {
			__xar_msg := alRecv() // recv-match
			if (alIsVec(__xar_msg) && (alLen(__xar_msg) == 3) && (alAt(__xar_msg, 0) == alSym("err")) && true && true) {
				wpid := alAt(__xar_msg, 1)
				_ = wpid
				err := alAt(__xar_msg, 2)
				_ = err
				return alCons(wpid, err)
			}
			if (alIsVec(__xar_msg) && (alLen(__xar_msg) == 3) && (alAt(__xar_msg, 0) == alSym("ok")) && true && true) {
				wpid := alAt(__xar_msg, 1)
				_ = wpid
				_ok := alAt(__xar_msg, 2)
				_ = _ok
				return alCons(wpid, nil)
			}
			return nil
		}()
		wpid := alHead(msg)
		nerr := func() any { if (alTruthy(alTail(msg)) && (firstErr == nil)) { return alTail(msg) }; return firstErr }()
		if ((remJobs == nil) || alTruthy(nerr)) {
			send(wpid, nil)
			return xalCompPoolLoop(remJobs, alWrap((pending - 1)), nerr)
		} else {
			send(wpid, alHead(remJobs))
			return xalCompPoolLoop(alTail(remJobs), pending, nerr)
		}
	}
}

// Execute compile jobs sequentially, stopping on the first error.
// !caps: (!io !fs !exec !try)
func xalRunCompileSeq(jobs XalVecList) any {
	if (jobs == nil) {
		return nil
	} else {
		err := xalExecCompileJob(alHead(jobs))
		if alTruthy(err) {
			return err
		} else {
			return xalRunCompileSeq(alTail(jobs))
		}
	}
}

// Spawn n actor workers for parallel XAO/interface/macro-expansion compilation.
// !caps: (!io !fs !exec !actors !try)
func xalSpawnCompWorkers(parent AlPid[any], n int64, acc []AlPid[any]) []AlPid[any] {
	if (n <= 0) {
		return acc
	} else {
		return xalSpawnCompWorkers(
			parent,
			alWrap((n - 1)),
			alCons(spawn(xalCompWorkerLoop, []any{parent}), acc),
		)
	}
}

// Run compile jobs sequentially or across an LPT-sorted multicore actor pool.
// !caps: (!io !fs !exec !actors !try)
func xalRunCompileJobs(jobs XalVecList, workers int64) any {
	if (jobs == nil) {
		return nil
	} else if ((workers <= 1) || (alTail(jobs) == nil)) {
		return xalRunCompileSeq(jobs)
	} else {
		sorted := xalSortVdesc(jobs, 6)
		nw := xalMin2(workers, xalListLen(sorted))
		pids := xalSpawnCompWorkers(self(), nw, nil)
		rem, pend := xalDispatchInit(pids, sorted, 0)
		return xalCompPoolLoop(rem, pend, nil)
	}
}

// 8c. Fast Zero-Copy Direct XAO2 Loading (O(1) per file, zero actor msg copy overhead!)
// Decode cached objects in manifest order, reusing authenticated bytes from a plan-hit list or an incremental path->bytes map.
// !caps: (!fs-ro !try)
func xalLoadXao2SeqMap(key string, paths XalStrList, verifiedRaws XalStrList, rawsMap any, acc XalVecList) (any, any) {
	if (paths == nil) {
		return reverse(acc), nil
	} else {
		p := alHead(paths)
		raw := func() any {
			if alTruthy(verifiedRaws) {
				return alHead(verifiedRaws)
			} else if alTruthy(rawsMap) {
				return alGet(rawsMap, p)
			} else {
				return nil
			}
		}()
		obj, err := func() any { if alTruthy(raw) { return xalDecodeXao2Safe(raw) }; return xalLoadXao2File(key, p) }()
		if alTruthy(err) {
			return nil, err
		} else {
			return xalLoadXao2SeqMap(
				key,
				alTail(paths),
				func() any { if alTruthy(verifiedRaws) { return alTail(verifiedRaws) }; return nil }(),
				rawsMap,
				alCons(obj, acc),
			)
		}
	}
}

// Manifest-level content-verified plan key: hashes comp-key + every (path, src-hash16)
// Return the default x86-64 binary plan cache filename (_plan_v2.bin).
func xalPlanFileName() string {
	return "_plan_v2.bin"
}

// Return the default x86-64 binary signature cache filename (_sigs_v8.bin).
func xalSigFileName() string {
	return "_sigs_v8.bin"
}

// Return the target-qualified binary plan cache filename so x86-64 and AArch64 caches stay isolated.
func xalPlanFileNameFor(target any) string {
	if ((target == nil) || alEqual(target, "x86_64-linux")) {
		return "_plan_v2.bin"
	} else {
		return alCat("_plan_v2_", target, ".bin")
	}
}

// Return the target-qualified binary signature cache filename for the active target architecture.
func xalSigFileNameFor(target any) string {
	if ((target == nil) || alEqual(target, "x86_64-linux")) {
		return "_sigs_v8.bin"
	} else {
		return alCat("_sigs_v8_", target, ".bin")
	}
}

// Single source of truth for the .xao2 cache format version; bump whenever cached object metadata changes
// meaning (CAP_CHECKED bit 9 !ffi and bit 16 did), so every pre-existing cached object and plan misses instead of being reused.
func xalCacheFormatVer() string {
	return "private-xao-v9"
}

// Derive the compiler coherence key by SHA-256 hashing the format tag, target, and SHA-256 of compiler binary bytes (zero 16 MiB copy).
func xalCompilerCacheKey(target string, compBytes string) string {
	return xalHash16Multi([]any{xalCacheFormatVer(), target, sha256(compBytes)})
}

// Derive the compiler coherence key with optional typecheck mode isolation (`""`, `"strict"`, `"notc"`).
func xalCompilerCacheKeyTc(target string, tcMode string, compBytes string) string {
	if ((tcMode == nil) || alEqual(tcMode, "")) {
		return xalCompilerCacheKey(target, compBytes)
	} else {
		return xalHash16Multi([]any{xalCacheFormatVer(), target, alCat("tc:", tcMode), sha256(compBytes)})
	}
}

// Accumulate (path, src-hash16) pairs from fstats into a multi-part manifest content hash.
func xalManifestKeyLoop(fstats XalVecList, acc XalStrList) string {
	if (fstats == nil) {
		return xalHash16Multi(reverse(acc))
	} else {
		fs := alHead(fstats)
		return xalManifestKeyLoop(alTail(fstats), alCons(alAt(fs, 4), alCons(alAt(fs, 1), acc)))
	}
}

// Compute the XPL2 manifest-level cache key over the scanner version, compiler key, and every source path and content hash.
func xalManifestKey(compKey string, fstats XalVecList) string {
	return xalManifestKeyLoop(fstats, []any{"xpl2", xalSigScannerVer(), compKey})
}

// Binary Plan Cache (_plan_v2.bin, magic "XPL2")
// Pack a list of strings as u32-length-prefixed binary records for the XPL2 plan file.
func xalPackStrList(xs XalStrList, acc XalStrList) string {
	if (xs == nil) {
		return bytesConcat(reverse(acc))
	} else {
		s := alHead(xs)
		return xalPackStrList(alTail(xs), alCons(s, alCons(bytesU32(alLen(s)), acc)))
	}
}

// Atomically write and HMAC-sign the XPL2 manifest plan cache (_plan_v2*.bin).
// !caps: (!io !fs)
func xalSavePlan(key string, planPath string, mkey string, includeStdlib bool, allX2Paths XalStrList) bool {
	hdr := []any{
		bytesU32(xalListLen(allX2Paths)),
		bytesU32(func() any { if alTruthy(includeStdlib) { return 1 }; return 0 }()),
		mkey,
		"XPL2",
	}
	blob := xalPackStrList(allX2Paths, hdr)
	return xalAtomicWriteAuth(key, blob, planPath, 420, "plan")
}

// Check whether a decoded cache path string contains an embedded NUL byte.
func xalHasNulP(s string, i int64, n int64) bool {
	if (i >= n) {
		return nil
	} else if (alAt(s, i) == 0) {
		return true
	} else {
		return xalHasNulP(s, alWrap((i + 1)), n)
	}
}

// Compare a segment by length and bytes so validation never copies the path.
// local
func xalBadPlanSegmentP(s string, start int64, end int64) bool {
	width := alWrap((end - start))
	return ((width == 0) ||
		((width <= 2) &&
			(alAt(s, start) == 46) &&
			((width == 1) || (alAt(s, alWrap((start + 1))) == 46))))
}

// Reject empty, '.', or '..' path segments by jumping from separator to separator.
// local
func xalBadRelSegsP(s string, n int64, start int64) bool {
	slash := bytesFindByte(s, start, 47)
	if (slash < 0) {
		return xalBadPlanSegmentP(s, start, n)
	} else {
		return (alTruthy(xalBadPlanSegmentP(s, start, slash)) ||
			alTruthy(xalBadRelSegsP(s, n, alWrap((slash + 1)))))
	}
}

// Validate plan paths without building a prefix or copying the basename out of the packed path.
// local
func xalValidPlanPathP(p string, cacheDir string) bool {
	pn := alLen(p)
	cn := alLen(cacheDir)
	if ((pn == 0) || (bytesFindByte(p, 0, 0) >= 0)) {
		return nil
	} else if ((cn == 0) || alEqual(cacheDir, ".")) {
		return (!(alTruthy(xalBadRelSegsP(p, pn, 0))))
	} else {
		start := func() any { if (alAt(cacheDir, alWrap((cn - 1))) == 47) { return cn }; return alWrap((cn + 1)) }()
		return ((start < pn) &&
			alTruthy(stringEqAt(p, 0, cacheDir)) &&
			(alAt(p, alWrap((start - 1))) == 47) &&
			(bytesFindByte(p, start, 47) < 0) &&
			(!(alTruthy(xalBadPlanSegmentP(p, start, pn)))))
	}
}

// Decode and validate each object path, rejecting plans copied outside their original cache directory.
// Stat only while estimating parallel work; the authenticated reader handles absence on either path.
// local
// !caps: (!fs-ro !try)
func xalDecPlanPaths(buf string, pos int64, n int64, rem int64, cacheDir string, acc XalStrList, bytesLeft int64) any {
	if (rem <= 0) {
		if (pos == n) {
			return alValues(reverse(acc), true, (bytesLeft == 0))
		} else {
			return alValues(nil, nil, nil)
		}
	} else if (pos >= n) {
		return alValues(nil, nil, nil)
	} else {
		p, np := xalReadStrAt(buf, pos)
		if (!(alTruthy(xalValidPlanPathP(p, cacheDir)))) {
			return alValues(nil, nil, nil)
		} else if (bytesLeft == 0) {
			return xalDecPlanPaths(buf, np, n, alWrap((rem - 1)), cacheDir, alCons(p, acc), 0)
		} else {
			st := xalStatQuiet(p)
			if (st == nil) {
				return alValues(nil, nil, nil)
			} else {
				size := alHead(st)
				left := func() any { if (size >= bytesLeft) { return 0 }; return alWrap((bytesLeft - size)) }()
				return xalDecPlanPaths(buf, np, n, alWrap((rem - 1)), cacheDir, alCons(p, acc), left)
			}
		}
	}
}

// Validate an authenticated _plan_v2.bin header and decode its object paths: (values ok inc-std paths parallel-work).
// A manifest-key mismatch or rejected path is a quiet miss (ok nil); a malformed header or count raises an error.
// local
// !caps: (!fs-ro !try)
func xalPlanPaths(buf string, mkey string, cacheDir string, workers int64) any {
	if (alLen(buf) < 76) {
		panic("Truncated _plan_v2.bin header")
	} else if (!(alTruthy(stringEqAt(buf, 0, "XPL2")))) {
		panic("Invalid _plan_v2.bin header")
	} else if (!(alTruthy(stringEqAt(buf, 4, mkey)))) {
		return alValues(nil, nil, nil, nil)
	} else {
		incStd := (!(xalReadU32At(buf, 68) == 0))
		cnt := xalReadU32At(buf, 72)
		if ((cnt < 0) || (cnt > 1000000)) {
			panic("Invalid _plan_v2.bin entry count")
		} else {
			paths, ok, parallelWork := xalDecPlanPaths(
	buf,
	76,
	alLen(buf),
	cnt,
	cacheDir,
	nil,
	func() any { if ((workers > 1) && (cnt >= 16)) { return 4194304 }; return 0 }(),
)
			return alValues(ok, incStd, paths, parallelWork)
		}
	}
}

// Authenticate _plan_v2.bin, match its manifest key, and verify every referenced .xao2 artifact passes HMAC verification in parallel.
// !caps: (!fs-ro !actors !try)
func xalTryLoadPlanPar(key any, planPath any, mkey any, cacheDir any, workers any) (any, any, any, any) {
	buf := xalReadAuthentic(key, planPath)
	if (buf == nil) {
		return nil, nil, nil, nil
	} else {
		ok, incStd, paths, parallelWork := xalPlanPaths(buf, mkey, cacheDir, workers)
		if (!alTruthy(ok)) {
			return nil, nil, nil, nil
		} else {
			raws, authentic := xalReadPlanObjectsPar(key, paths, workers, parallelWork)
			if alTruthy(authentic) {
				return true, incStd, paths, raws
			} else {
				return nil, nil, nil, nil
			}
		}
	}
}

// Authenticate _plan_v2.bin, match its manifest key, and verify every referenced .xao2 artifact passes HMAC verification.
// !caps: (!fs-ro !try)
func xalTryLoadPlan(key string, planPath string, mkey string, cacheDir string) (any, any, any, any) {
	buf := xalReadAuthentic(key, planPath)
	if (buf == nil) {
		return nil, nil, nil, nil
	} else {
		ok, incStd, paths, _parallelWork := xalPlanPaths(buf, mkey, cacheDir, 1)
		if (!alTruthy(ok)) {
			return nil, nil, nil, nil
		} else {
			raws, authentic := xalReadPlanObjects(key, paths, nil)
			if alTruthy(authentic) {
				return true, incStd, paths, raws
			} else {
				return nil, nil, nil, nil
			}
		}
	}
}

// Stage 1 helper: check precomputed (idx, read-path, sz, mt, h16) against sig cache keyed by orig-path
func xalPrepSources(origPaths XalStrList, fstats XalVecList, sigCache XalVecMap, hashesRev XalStrList, sizesRev XalIntList, hitsMap XalIdxVecMap, missesRev XalVecList) []any {
	if (fstats == nil) {
		return []any{reverse(hashesRev), reverse(sizesRev), hitsMap, reverse(missesRev)}
	} else {
		origP := alHead(origPaths)
		fs := alHead(fstats)
		idx := alAt(fs, 0)
		readP := alAt(fs, 1)
		sz := alAt(fs, 2)
		mt := alAt(fs, 3)
		h16 := alAt(fs, 4)
		sigH16 := xalSigEntryHash(h16)
		ent := alGet(sigCache, origP)
		if (alTruthy(ent) &&
			alEqual(alAt(ent, 0), sz) &&
			alEqual(alAt(ent, 1), mt) &&
			alEqual(alAt(ent, 2), sigH16)) {
			return xalPrepSources(
				alTail(origPaths),
				alTail(fstats),
				sigCache,
				alCons(h16, hashesRev),
				alCons(sz, sizesRev),
				alPut(hitsMap, idx, ent),
				missesRev,
			)
		} else {
			return xalPrepSources(
				alTail(origPaths),
				alTail(fstats),
				sigCache,
				alCons(h16, hashesRev),
				alCons(sz, sizesRev),
				hitsMap,
				alCons([]any{idx, readP, sz, mt, h16, origP}, missesRev),
			)
		}
	}
}

// Split manifest sources into signature-cache hits and scan misses using size, mtime, and SHA-256 hash16.
func xalPrepAllSources(origPaths XalStrList, fstats XalVecList, sigCache XalVecMap) (any, any, any, any) {
	r := xalPrepSources(origPaths, fstats, sigCache, nil, nil, map[any]any{}, nil)
	return alAt(r, 0), alAt(r, 1), alAt(r, 2), alAt(r, 3)
}

// Combine signature-cache hits and newly scanned summaries in manifest order, updating the sig cache and stdlib flag.
func xalMergeSummaries(paths XalStrList, idx int64, hitMap XalIdxVecMap, missMap map[int64]any, sigCache XalVecMap, sumsRev XalVecList, hasStd bool) []any {
	if (paths == nil) {
		return []any{reverse(sumsRev), sigCache, hasStd}
	} else {
		p := alHead(paths)
		h := alGet(hitMap, idx)
		sum := alOr(h, func() any { return alGet(missMap, idx) })
		ncache := func() any { if alTruthy(h) { return sigCache }; return alPut(sigCache, p, sum) }()
		nhstd := alOr(hasStd, func() any { return alAt(sum, 3) })
		return xalMergeSummaries(
			alTail(paths),
			alWrap((idx + 1)),
			hitMap,
			missMap,
			ncache,
			alCons(sum, sumsRev),
			nhstd,
		)
	}
}

// Merge all unit signature summaries and detect whether any user file defines xa-std-parse-lisp.
func xalMergeAllSummaries(paths XalStrList, hitMap XalIdxVecMap, missMap map[int64]any, sigCache XalVecMap) (any, any, any) {
	r := xalMergeSummaries(paths, 0, hitMap, missMap, sigCache, nil, nil)
	return alAt(r, 0), alAt(r, 1), alAt(r, 2)
}

// Return the first source path whose parallel signature scan failed (e.g., source modified mid-build), or nil.
func xalFirstMissingScan(jobs XalVecList, scans map[int64]any) any {
	if (jobs == nil) {
		return nil
	} else {
		job := alHead(jobs)
		if alTruthy(alGet(scans, alAt(job, 0))) {
			return xalFirstMissingScan(alTail(jobs), scans)
		} else {
			return alVecGetOr(job, 5, alAt(job, 1))
		}
	}
}

// Advance past one packed EXPORT closure or cstring field (either local u32 offset or length-prefixed symbol).
func xalSkipExpField(ebin string, pos int64) int64 {
	off := xalReadU32At(ebin, pos)
	if (off == 4294967295) {
		slen := xalReadU32At(ebin, alWrap((pos + 4)))
		xalCheckRange(ebin, alWrap((pos + 8)), slen, "export field")
		return alWrap((pos + alWrap((8 + slen))))
	} else {
		return alWrap((pos + 4))
	}
}

// Seed the global function-arity map from the compiled _stdlib .xao2 object's packed EXPORT table.
func xalSeedStdlibSigs(ebin string, pos int64, n int64, gmap XalUniqIntMap) XalUniqIntMap {
	if (pos >= n) {
		return gmap
	} else {
		fn, p1 := xalReadStrAt(ebin, pos)
		p2 := xalSkipExpField(ebin, p1)
		p3 := xalSkipExpField(ebin, p2)
		ar := xalU32ToI32(xalReadU32At(ebin, p3))
		return xalSeedStdlibSigs(ebin, alWrap((p3 + 4)), n, alPut(gmap, stringDowncase(fn), ar))
	}
}

// Merge one unit's ordered public definitions into global arity, uniqueness, and capability maps (last-def-wins).
func xalMergeTopOrdBin(tbin string, pos int64, n int64, gmap XalIntMap, umap XalIntMap, cmap XalIntMap) (any, any, any) {
	if (pos >= n) {
		return gmap, umap, cmap
	} else {
		nm, p1 := xalReadStrAt(tbin, pos)
		ar := xalU32ToI32(xalReadU32At(tbin, p1))
		return xalMergeTopOrdBin(
			tbin,
			alWrap((p1 + 4)),
			n,
			alPut(gmap, nm, ar),
			func() any { if alHas(umap, nm) { return alDel(umap, nm) }; return umap }(),
			func() any { if alHas(cmap, nm) { return alDel(cmap, nm) }; return cmap }(),
		)
	}
}

// Fold every unit's packed public definitions, !unique masks, and capability masks into the global signature maps.
func xalMergeAllSigsLoop(sums XalVecList, gmap XalIntMap, umap XalIntMap, cmap XalIntMap) (any, any, any) {
	if (sums == nil) {
		return gmap, umap, cmap
	} else {
		sum := alHead(sums)
		tbin := alAt(sum, 4)
		ubin := alAt(sum, 8)
		cpbin := alAt(sum, 9)
		gm1, um1, cm1 := xalMergeTopOrdBin(tbin, 0, alLen(tbin), gmap, umap, cmap)
		um2 := func() any { if (alLen(ubin) == 0) { return um1 }; return xalUnpackU64MapLoop(ubin, 0, alLen(ubin), um1) }()
		cm2 := func() any { if (alLen(cpbin) == 0) { return cm1 }; return xalUnpackU64MapLoop(cpbin, 0, alLen(cpbin), cm1) }()
		return xalMergeAllSigsLoop(alTail(sums), gm1, um2, cm2)
	}
}

// Build the merged cross-unit global arity, uniqueness, and capability maps from all unit summaries.
func xalMergeAllSigs(sums XalVecList, gmap XalIntMap, umap XalIntMap, cmap XalIntMap) any {
	return xalMergeAllSigsLoop(sums, gmap, umap, cmap)
}

// Encode an extern signature entry as arity, (arity . umask), or (arity umask . cmask) depending on nonzero masks.
func xalExtSigVal(sym string, ar int64, umap XalIntMap, cmap XalIntMap) any {
	um := func() any {
		u := alMapGetOr(umap, sym, 0)
		if (u > 0) {
			return u
		} else {
			return 0
		}
	}()
	cm := func() any {
		c := alMapGetOr(cmap, sym, 0)
		if (c > 0) {
			return c
		} else {
			return 0
		}
	}()
	if (cm > 0) {
		return alCons(ar, alCons(um, cm))
	} else if (um > 0) {
		return alCons(ar, um)
	} else {
		return ar
	}
}

// Resolve a unit's external candidate symbols against global signature maps into an externs alist.
func xalCollectExternsBin(cbin string, pos int64, n int64, gmap XalIntMap, umap XalIntMap, cmap XalIntMap, acc []XalStrAnyPair) []XalStrAnyPair {
	if (pos >= n) {
		return acc
	} else {
		sym, npos := xalReadStrAt(cbin, pos)
		v := alGet(gmap, sym)
		if alTruthy(v) {
			return xalCollectExternsBin(
				cbin,
				npos,
				n,
				gmap,
				umap,
				cmap,
				alCons(alCons(sym, xalExtSigVal(sym, v, umap, cmap)), acc),
			)
		} else {
			return xalCollectExternsBin(cbin, npos, n, gmap, umap, cmap, acc)
		}
	}
}

// Check whether any manifest unit declares external (import ...) dependencies.
func xalAnyImportsP(sums XalVecList) bool {
	if (sums == nil) {
		return nil
	} else if (alLen(alAt(alHead(sums), 6)) > 0) {
		return true
	} else {
		return xalAnyImportsP(alTail(sums))
	}
}

// Index '<module>/<fn>' global definitions by module prefix (supporting hierarchical modules a/b/fn) for fast import extern expansion.
func xalBuildModSigMapLoop(keys XalStrList, gmap XalIntMap, umap XalIntMap, cmap XalIntMap, msm map[string][]XalStrAnyPair) map[string][]XalStrAnyPair {
	if (keys == nil) {
		return msm
	} else {
		k := alHead(keys)
		sl := xalXifLastSlash(k, 0, alLen(k), -1)
		if (sl <= 0) {
			return xalBuildModSigMapLoop(alTail(keys), gmap, umap, cmap, msm)
		} else {
			mname := alSub(k, 0, sl)
			ent := alCons(k, xalExtSigVal(k, alMapGetOr(gmap, k, 0), umap, cmap))
			cur := alMapGetOr(msm, mname, nil)
			return xalBuildModSigMapLoop(alTail(keys), gmap, umap, cmap, alPut(msm, mname, alCons(ent, cur)))
		}
	}
}

// Build the module->signatures index when at least one unit uses (import ...).
func xalBuildModSigMap(sums XalVecList, gmap XalIntMap, umap XalIntMap, cmap XalIntMap) map[string][]XalStrAnyPair {
	if alTruthy(xalAnyImportsP(sums)) {
		return xalBuildModSigMapLoop(mapKeys(gmap), gmap, umap, cmap, map[any]any{})
	} else {
		return map[any]any{}
	}
}

// Build a set of a unit's own public definition names so imported module signatures never shadow self definitions.
func xalCollectTbinSet(tbin string, pos int64, n int64, acc XalUniqStrSet) XalUniqStrSet {
	if (pos >= n) {
		return acc
	} else {
		nm, p1 := xalReadStrAt(tbin, pos)
		return xalCollectTbinSet(tbin, alWrap((p1 + 4)), n, alPut(acc, nm, true))
	}
}

// Resolve a unit's candidate symbol references into a deduplicated externs HAMT map.
func xalCollectExternsMap(cbin string, pos int64, n int64, gmap XalIntMap, umap XalIntMap, cmap XalIntMap, acc XalUniqAnyMap) XalUniqAnyMap {
	if (pos >= n) {
		return acc
	} else {
		sym, npos := xalReadStrAt(cbin, pos)
		v := alGet(gmap, sym)
		if alTruthy(v) {
			return xalCollectExternsMap(
				cbin,
				npos,
				n,
				gmap,
				umap,
				cmap,
				alPut(acc, sym, xalExtSigVal(sym, v, umap, cmap)),
			)
		} else {
			return xalCollectExternsMap(cbin, npos, n, gmap, umap, cmap, acc)
		}
	}
}

// Add an imported module's exported signatures to a unit's externs map, skipping names defined by the unit itself.
func xalAddModSigs(ents []XalStrAnyPair, selfSigs XalStrSet, acc XalUniqAnyMap) XalUniqAnyMap {
	if (ents == nil) {
		return acc
	} else {
		e := alHead(ents)
		k := alHead(e)
		if alHas(selfSigs, k) {
			return xalAddModSigs(alTail(ents), selfSigs, acc)
		} else {
			return xalAddModSigs(alTail(ents), selfSigs, alPut(acc, k, alTail(e)))
		}
	}
}

// Expand all (import <mod>) declarations in a unit into its externs map.
func xalCollectImportExterns(ibin string, pos int64, n int64, modSigMap map[string][]XalStrAnyPair, selfSigs XalStrSet, acc XalUniqAnyMap) XalUniqAnyMap {
	if (pos >= n) {
		return acc
	} else {
		impMod, npos := xalReadStrAt(ibin, pos)
		ents := alMapGetOr(modSigMap, impMod, nil)
		return xalCollectImportExterns(ibin, npos, n, modSigMap, selfSigs, xalAddModSigs(ents, selfSigs, acc))
	}
}

// Convert a HAMT map into an association list over the given key list.
func xalMapToAlist[K any, V any](keys []K, mp map[K]V, acc []struct{ Head K; Tail V }) []struct{ Head K; Tail V } {
	if (keys == nil) {
		return acc
	} else {
		key := alHead(keys)
		return xalMapToAlist(alTail(keys), mp, alCons(alCons(key, alGet(mp, key)), acc))
	}
}

// The compiler itself derives each module's interface (`xa-xao-iface`, run once
// per distinct source+compiler and cached as an authenticated xif_<key>.xif
// file). Line protocol: "XIF1" / "T trig..." / "M <meta>" / "S <name> <ar> <stub>".
// A dependent module receives (xif-meta ..)/(xif-sig ..) items for exactly the
// sibling names it references; they are part of its object cache key, so a
// changed interface recompiles precisely the dependents that use it.
// Find the offset of the next LF byte or end-of-text in an XIF1 interface buffer.
func xalXifLineEnd(text string, pos int64, n int64) int64 {
	nl := stringFind(text, "\n", pos)
	if (nl < 0) {
		return n
	} else {
		return nl
	}
}

// Split an XIF1 'T' trigger line on ASCII spaces and unescape each token, failing closed on malformed escapes.
func xalXifSplitSp(s string, i int64, n int64, start int64, acc XalStrList) any {
	if (i >= n) {
		if (start < n) {
			u := xalUnescSlice(s, start, n)
			if (u == nil) {
				return alValues(nil, "Malformed interface trigger line")
			} else {
				return alValues(reverse(alCons(u, acc)), nil)
			}
		} else {
			return alValues(reverse(acc), nil)
		}
	} else if (alAt(s, i) == 32) {
		if (start < i) {
			u := xalUnescSlice(s, start, i)
			if (u == nil) {
				return alValues(nil, "Malformed interface trigger line")
			} else {
				return xalXifSplitSp(s, alWrap((i + 1)), n, alWrap((i + 1)), alCons(u, acc))
			}
		} else {
			return xalXifSplitSp(s, alWrap((i + 1)), n, alWrap((i + 1)), acc)
		}
	} else {
		return xalXifSplitSp(s, alWrap((i + 1)), n, start, acc)
	}
}

// Reverse single-line XIF1 payload escapes (\\, \n, \r) on s[a,b), returning nil on malformed escapes or raw CR/LF.
func xalXifUnescLineLoop(s string, i int64, b int64, start int64, acc XalStrList) any {
	if (i >= b) {
		return bytesConcat(reverse(alCons(alSub(s, start, b), acc)))
	} else if ((alAt(s, i) == 10) || (alAt(s, i) == 13)) {
		return nil
	} else if (!(alAt(s, i) == 92)) {
		return xalXifUnescLineLoop(s, alWrap((i + 1)), b, start, acc)
	} else if (alWrap((i + 1)) >= b) {
		return nil
	} else {
		c := alAt(s, alWrap((i + 1)))
		rep := func() any {
			if (c == 92) {
				return "\\"
			} else if (c == 110) {
				return "\n"
			} else if (c == 114) {
				return "\r"
			} else {
				return nil
			}
		}()
		if (rep == nil) {
			return nil
		} else {
			return xalXifUnescLineLoop(
				s,
				alWrap((i + 2)),
				b,
				alWrap((i + 2)),
				alCons(rep, alCons(alSub(s, start, i), acc)),
			)
		}
	}
}

// Decode an escaped XIF1 'M' or 'S' payload slice, returning nil if framing escapes are malformed.
func xalXifUnescLine(s string, a int64, b int64) any {
	if (a >= b) {
		return nil
	} else {
		return xalXifUnescLineLoop(s, a, b, a, nil)
	}
}

// Check that xs is a proper list of non-empty strings (for validating __xa_mod_meta export/nullary/macro lists).
func xalXifStrListP(xs any) bool {
	if (xs == nil) {
		return true
	} else if (pairp(xs) && stringp(alHead(xs)) && (alLen(alHead(xs)) > 0)) {
		return xalXifStrListP(alTail(xs))
	} else {
		return nil
	}
}

// Check that xs is a proper list of (non-empty-string . non-neg-int) pairs (for validating __xa_mod_meta type lists).
func xalXifTypListP(xs any) bool {
	if (xs == nil) {
		return true
	} else if pairp(xs) {
		e := alHead(xs)
		if (pairp(e) &&
			stringp(alHead(e)) &&
			(alLen(alHead(e)) > 0) &&
			numberp(alTail(e)) &&
			(alTail(e) >= 0)) {
			return xalXifTypListP(alTail(xs))
		} else {
			panic("non-exhaustive")
		}
	} else {
		return nil
	}
}

// Check the parameter list of one Wave-T9C trait method: `(("<param>" <type>) ...)`, never dotted pairs, so a
// record stays readable by the one reader every tool shares.
func xalXifTraitParamsP(ps any) bool {
	if (ps == nil) {
		return true
	} else if pairp(ps) {
		p := alHead(ps)
		if (pairp(p) &&
			alTruthy(xalXifProperListP(p)) &&
			(xalListLen(p) == 2) &&
			stringp(alHead(p)) &&
			(alLen(alHead(p)) > 0)) {
			return xalXifTraitParamsP(alTail(ps))
		} else {
			panic("non-exhaustive")
		}
	} else {
		return nil
	}
}

// Check the optional contract slot of a trait method: a non-empty proper list of `(requires e ...)` /
// `(ensures e ...)` / `(decreases e ...)` clauses, mirroring the compiler's `xa-tr-valid-ctrs-p`.
func xalXifTraitCtrsP(cs any) bool {
	if (cs == nil) {
		return true
	} else if pairp(cs) {
		c := alHead(cs)
		if (pairp(c) &&
			alTruthy(xalXifProperListP(c)) &&
			symbolp(alHead(c)) &&
			(!(alHead(c) == nil)) &&
			pairp(alTail(c)) &&
			alTruthy(func() any {
				h := stringDowncase(alStr(alHead(c)))
				return (alEqual(h, "requires") || alEqual(h, "ensures") || alEqual(h, "decreases"))
			}())) {
			return xalXifTraitCtrsP(alTail(cs))
		} else {
			panic("non-exhaustive")
		}
	} else {
		return nil
	}
}

// Check the method list of a __xa_trait_meta record: each entry is
// `("<Method>" (("<param>" <type>) ...) <ret> ("<eff>" ...) [((requires ...) (ensures ...) ...)] [<default-p>])`
// with a declared return type; the fifth slot carries the method's contracts to impls in sibling units and the
// optional Wave-T11 sixth slot marks a method the trait declares a default body for.
func xalXifTraitMethodsP(ms any) bool {
	if (ms == nil) {
		return true
	} else if pairp(ms) {
		m := alHead(ms)
		if (pairp(m) &&
			alTruthy(xalXifProperListP(m)) &&
			alTruthy(xalXifTraitMethodShapeP(m)) &&
			stringp(nth(0, m)) &&
			(alLen(nth(0, m)) > 0) &&
			alTruthy(xalXifTraitParamsP(nth(1, m))) &&
			(!(nth(2, m) == nil)) &&
			alTruthy(xalXifStrListP(nth(3, m)))) {
			return xalXifTraitMethodsP(alTail(ms))
		} else {
			panic("non-exhaustive")
		}
	} else {
		return nil
	}
}

// Check the slot count and optional tail slots of one trait method entry: 4 bare slots, a 5th carrying the
// method's contract clauses, or a Wave-T11 6th marking a method the trait declares a default body for (whose
// contract slot may be empty).
func xalXifTraitMethodShapeP(m any) bool {
	n := xalListLen(m)
	if (n == 4) {
		return true
	} else if (n == 5) {
		return (pairp(nth(4, m)) && alTruthy(xalXifTraitCtrsP(nth(4, m))))
	} else if (n == 6) {
		return (((nth(4, m) == nil) || (pairp(nth(4, m)) && alTruthy(xalXifTraitCtrsP(nth(4, m))))) &&
			((nth(5, m) == nil) || alEqual(nth(5, m), true)))
	} else {
		return nil
	}
}

// Check the optional Wave-T11 supertrait slot of a __xa_trait_meta record: a proper list of non-empty lowercased
// trait names, so `(trait (Ord a) :super (Eq a) ...)` publishes the supertraits an impl of `Ord` also owes.
func xalXifTraitSupersP(ss any) bool {
	if (ss == nil) {
		return true
	} else if pairp(ss) {
		if (stringp(alHead(ss)) && (alLen(alHead(ss)) > 0)) {
			return xalXifTraitSupersP(alTail(ss))
		} else {
			panic("non-exhaustive")
		}
	} else {
		return nil
	}
}

// Check the optional Wave-T11 constraint slot of a __xa_impl_meta record: a proper list of
// `("<tparam>" "<trait>" ...)` entries, the obligations a parameterized `(impl ((a Ord)) (Ord (list a)) ...)`
// places on its type arguments.
func xalXifImplConstraintsP(cs any) bool {
	if (cs == nil) {
		return true
	} else if pairp(cs) {
		c := alHead(cs)
		if (pairp(c) &&
			alTruthy(xalXifProperListP(c)) &&
			(xalListLen(c) >= 2) &&
			alTruthy(xalXifStrListP(c))) {
			return xalXifImplConstraintsP(alTail(cs))
		} else {
			panic("non-exhaustive")
		}
	} else {
		return nil
	}
}

// Check the method list of a __xa_impl_meta record: each entry is `("<method>" "<mangled>")`, pairing a trait
// method with the impl helper name the shared mangling contract gives it.
func xalXifImplMethodsP(ms any) bool {
	if (ms == nil) {
		return true
	} else if pairp(ms) {
		m := alHead(ms)
		if (pairp(m) &&
			alTruthy(xalXifProperListP(m)) &&
			(xalListLen(m) == 2) &&
			stringp(nth(0, m)) &&
			(alLen(nth(0, m)) > 0) &&
			stringp(nth(1, m)) &&
			(alLen(nth(1, m)) > 0)) {
			return xalXifImplMethodsP(alTail(ms))
		} else {
			panic("non-exhaustive")
		}
	} else {
		return nil
	}
}

// Validate that an unescaped XIF1 'M' payload parses as one well-formed __xa_struct_meta, __xa_data_meta, __xa_data_base, __xa_type_meta, or __xa_mod_meta form.
// A __xa_type_meta record must carry its type-parameter list (effect parameters included, as "!e") in slot
// 3 with exactly `arity` entries, so a record with tparams and target swapped is rejected here rather than
// reaching the compiler's own interface validation.
func xalXifValidMetaP(m string) bool {
	r := tryParseLisp(m)
	if (!(alEq(alAt(r, 0), alSym("ok")))) {
		return nil
	} else {
		fs := alAt(r, 1)
		return (pairp(fs) &&
			(alTail(fs) == nil) &&
			alTruthy(func() any {
				f := alHead(fs)
				return alAnd(
					pairp(f),
					func() any {
						return alAnd(
							xalXifProperListP(f),
							func() any {
								return alAnd(
									symbolp(alHead(f)),
									func() any {
										return func() any {
											h := stringDowncase(alStr(alHead(f)))
											if alEqual(h, "__xa_struct_meta") {
												return alAnd(
													(xalListLen(f) >= 4),
													func() any {
														return alAnd(
															stringp(nth(1, f)),
															func() any {
																return alAnd(
																	(alLen(nth(1, f)) > 0),
																	func() any {
																		return alAnd(
																			numberp(nth(2, f)),
																			func() any {
																				return alAnd(
																					(!(f64p(nth(2, f)))),
																					func() any {
																						return alAnd((nth(2, f) >= 0), func() any { return xalXifProperListP(nth(3, f)) })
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
											} else if alEqual(h, "__xa_data_meta") {
												return alAnd(
													(xalListLen(f) >= 4),
													func() any {
														return alAnd(
															stringp(nth(1, f)),
															func() any {
																return alAnd(
																	(alLen(nth(1, f)) > 0),
																	func() any {
																		return alAnd(
																			numberp(nth(2, f)),
																			func() any {
																				return alAnd((!(f64p(nth(2, f)))), func() any { return xalXifProperListP(nth(3, f)) })
																			},
																		)
																	},
																)
															},
														)
													},
												)
											} else if alEqual(h, "__xa_data_base") {
												return ((xalListLen(f) == 3) &&
													stringp(nth(1, f)) &&
													(alLen(nth(1, f)) > 0) &&
													numberp(nth(2, f)) &&
													(!(f64p(nth(2, f)))) &&
													(nth(2, f) >= 1000) &&
													(nth(2, f) < 6401000) &&
													(alMod(alWrap((nth(2, f) - 1000)), 64) == 0))
											} else if alEqual(h, "__xa_type_meta") {
												return alAnd(
													(xalListLen(f) == 5),
													func() any {
														return alAnd(
															stringp(nth(1, f)),
															func() any {
																return alAnd(
																	(alLen(nth(1, f)) > 0),
																	func() any {
																		return alAnd(
																			numberp(nth(2, f)),
																			func() any {
																				return alAnd(
																					(!(f64p(nth(2, f)))),
																					func() any {
																						return alAnd(
																							(nth(2, f) >= 0),
																							func() any {
																								return alAnd(xalXifStrListP(nth(3, f)), func() any { return (xalListLen(nth(3, f)) == nth(2, f)) })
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
													},
												)
											} else if alEqual(h, "__xa_trait_meta") {
												return alAnd(
													(xalListLen(f) >= 5),
													func() any {
														return alAnd(
															(xalListLen(f) <= 6),
															func() any {
																return alAnd(
																	stringp(nth(1, f)),
																	func() any {
																		return alAnd(
																			(alLen(nth(1, f)) > 0),
																			func() any {
																				return alAnd(
																					stringp(nth(2, f)),
																					func() any {
																						return alAnd(
																							(alLen(nth(2, f)) > 0),
																							func() any {
																								return alAnd(
																									stringp(nth(3, f)),
																									func() any {
																										return alAnd(
																											(alLen(nth(3, f)) > 0),
																											func() any {
																												return alAnd(
																													xalXifProperListP(nth(4, f)),
																													func() any {
																														return alAnd(
																															pairp(nth(4, f)),
																															func() any {
																																return alAnd(
																																	xalXifTraitMethodsP(nth(4, f)),
																																	func() any {
																																		return alOr(
																																			(xalListLen(f) == 5),
																																			func() any {
																																				return alAnd(xalXifProperListP(nth(5, f)), func() any { return xalXifTraitSupersP(nth(5, f)) })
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
															},
														)
													},
												)
											} else if alEqual(h, "__xa_impl_meta") {
												return alAnd(
													(xalListLen(f) >= 4),
													func() any {
														return alAnd(
															(xalListLen(f) <= 5),
															func() any {
																return alAnd(
																	stringp(nth(1, f)),
																	func() any {
																		return alAnd(
																			(alLen(nth(1, f)) > 0),
																			func() any {
																				return alAnd(
																					stringp(nth(2, f)),
																					func() any {
																						return alAnd(
																							(alLen(nth(2, f)) > 0),
																							func() any {
																								return alAnd(
																									xalXifProperListP(nth(3, f)),
																									func() any {
																										return alAnd(
																											pairp(nth(3, f)),
																											func() any {
																												return alAnd(
																													xalXifImplMethodsP(nth(3, f)),
																													func() any {
																														return alOr(
																															(xalListLen(f) == 4),
																															func() any {
																																return alAnd(xalXifProperListP(nth(4, f)), func() any { return xalXifImplConstraintsP(nth(4, f)) })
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
											} else if alEqual(h, "__xa_mod_meta") {
												return alAnd(
													(xalListLen(f) == 6),
													func() any {
														return alAnd(
															stringp(nth(1, f)),
															func() any {
																return alAnd(
																	(alLen(nth(1, f)) > 0),
																	func() any {
																		return alAnd(
																			xalXifStrListP(nth(2, f)),
																			func() any {
																				return alAnd(
																					xalXifTypListP(nth(3, f)),
																					func() any {
																						return alAnd(xalXifStrListP(nth(4, f)), func() any { return xalXifStrListP(nth(5, f)) })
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
											} else {
												return nil
											}
										}()
									},
								)
							},
						)
					},
				)
			}()))
	}
}

// Check that xs is a proper list of non-nil symbols (generic/effect-polymorphic def header params).
func xalXifSymListP(xs any) bool {
	if (xs == nil) {
		return true
	} else if (pairp(xs) && symbolp(alHead(xs)) && (!(alHead(xs) == nil))) {
		return xalXifSymListP(alTail(xs))
	} else {
		return nil
	}
}

// Check one def header type-parameter entry: a bare `a`/`!e` symbol or a Wave-T9C `(a Trait ...)` constraint.
func xalXifHdrTparamP(x any) bool {
	return ((symbolp(x) && (!(x == nil))) ||
		(pairp(x) && alTruthy(xalXifProperListP(x)) && pairp(alTail(x)) && alTruthy(xalXifSymListP(x))))
}

// Check a def header's type-parameter list, accepting trait-constrained entries beside plain tparams.
func xalXifHdrTparamListP(xs any) bool {
	if (xs == nil) {
		return true
	} else if (pairp(xs) && alTruthy(xalXifHdrTparamP(alHead(xs)))) {
		return xalXifHdrTparamListP(alTail(xs))
	} else {
		return nil
	}
}

// Check that xs is a proper nil-terminated list (rejecting dotted tails on XIF1 stubs).
func xalXifProperListP(xs any) bool {
	if (xs == nil) {
		return true
	} else if pairp(xs) {
		return xalXifProperListP(alTail(xs))
	} else {
		return nil
	}
}

// Count bound parameters in an XIF1 stub parameter list, excluding the `&rest` variadic marker.
func xalXifParamCount(ps any, acc int64) int64 {
	if (ps == nil) {
		return acc
	} else if (symbolp(alHead(ps)) &&
		(!(alHead(ps) == nil)) &&
		alEqual(stringDowncase(alStr(alHead(ps))), "&rest")) {
		return xalXifParamCount(alTail(ps), acc)
	} else {
		return xalXifParamCount(alTail(ps), alWrap((acc + 1)))
	}
}

// Validate that an unescaped XIF1 'S' stub parses as one plain or generic/effect-poly def/defun matching the declared name, with optional expected arity (`< 0` skips arity match).
func xalXifValidStubArP(name string, ar int64, stub string) bool {
	r := tryParseLisp(stub)
	if (!(alEq(alAt(r, 0), alSym("ok")))) {
		return nil
	} else {
		fs := alAt(r, 1)
		return (pairp(fs) &&
			(alTail(fs) == nil) &&
			alTruthy(func() any {
				f := alHead(fs)
				return alAnd(
					pairp(f),
					func() any {
						return alAnd(
							xalXifProperListP(f),
							func() any {
								return alAnd(
									symbolp(alHead(f)),
									func() any {
										return alAnd(
											func() any {
												h := stringDowncase(alStr(alHead(f)))
												return (alEqual(h, "def") || alEqual(h, "defun"))
											}(),
											func() any {
												return alAnd(
													pairp(alTail(f)),
													func() any {
														return alAnd(
															pairp(alTail(alTail(f))),
															func() any {
																return alAnd(
																	pairp(alTail(alTail(alTail(f)))),
																	func() any {
																		return alAnd(
																			xalXifProperListP(nth(2, f)),
																			func() any {
																				return alAnd(
																					((ar < 0) || (xalXifParamCount(nth(2, f), 0) == ar)),
																					func() any {
																						return func() any {
																							hdr := nth(1, f)
																							if (symbolp(hdr) && (!(hdr == nil))) {
																								return alEqual(stringDowncase(alStr(hdr)), stringDowncase(name))
																							} else if (pairp(hdr) &&
																								symbolp(alHead(hdr)) &&
																								(!(alHead(hdr) == nil)) &&
																								pairp(alTail(hdr)) &&
																								alTruthy(xalXifHdrTparamListP(alTail(hdr)))) {
																								return alEqual(stringDowncase(alStr(alHead(hdr))), stringDowncase(name))
																							} else {
																								return nil
																							}
																						}()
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
											},
										)
									},
								)
							},
						)
					},
				)
			}()))
	}
}

// Validate that an unescaped XIF1 'S' stub parses as one plain or generic/effect-poly def/defun matching the declared name with proper parameter list.
func xalXifValidStubP(name string, stub string) bool {
	return xalXifValidStubArP(name, -1, stub)
}

// S line body "name arity stub": returns (vec name arity stub-text) or nil
func xalXifParseSig(body string) any {
	n := alLen(body)
	s1 := stringFind(body, " ", 0)
	if (s1 <= 0) {
		return nil
	} else {
		s2 := stringFind(body, " ", alWrap((s1 + 1)))
		if (s2 <= alWrap((s1 + 1))) {
			return nil
		} else if (!(alTruthy(xalIsIntSlice(body, alWrap((s1 + 1)), s2)))) {
			return nil
		} else {
			nm := xalUnescSlice(body, 0, s1)
			stub := xalXifUnescLine(body, alWrap((s2 + 1)), n)
			if ((nm == nil) || (stub == nil)) {
				return nil
			} else {
				ar, ok := xalParseIntSlice(body, alWrap((s1 + 1)), s2)
				if (alTruthy(ok) && (ar >= 0) && alTruthy(xalXifValidStubArP(nm, ar, stub))) {
					return []any{nm, ar, stub}
				} else {
					return nil
				}
			}
		}
	}
}

// Parses interface text -> (values (vec trigs metas sigs) err). metas: sexp texts, sigs: (vec name ar stub) in order.
func xalXifParseLoop(text string, pos int64, n int64, seenT bool, trigs XalStrList, metas XalStrList, sigs XalVecList) (any, any) {
	if (pos >= n) {
		return []any{trigs, reverse(metas), reverse(sigs)}, nil
	} else {
		e := xalXifLineEnd(text, pos, n)
		nxt := alWrap((e + 1))
		if (e == pos) {
			return xalXifParseLoop(text, nxt, n, seenT, trigs, metas, sigs)
		} else {
			c := alAt(text, pos)
			if ((alWrap((e - pos)) > 1) && (alAt(text, alWrap((pos + 1))) == 32)) {
				if (c == 84) {
					if alTruthy(seenT) {
						return nil, "Duplicate interface trigger line"
					} else {
						ts, terr := xalXifSplitSp(text, alWrap((pos + 2)), e, alWrap((pos + 2)), nil)
						if alTruthy(terr) {
							return nil, terr
						} else {
							return xalXifParseLoop(text, nxt, n, true, ts, metas, sigs)
						}
					}
				} else if (c == 77) {
					m := xalXifUnescLine(text, alWrap((pos + 2)), e)
					if (alTruthy(m) && alTruthy(xalXifValidMetaP(m))) {
						return xalXifParseLoop(text, nxt, n, seenT, trigs, alCons(m, metas), sigs)
					} else {
						return nil, "Malformed interface metadata line"
					}
				} else if (c == 83) {
					sg := xalXifParseSig(alSub(text, alWrap((pos + 2)), e))
					if alTruthy(sg) {
						return xalXifParseLoop(text, nxt, n, seenT, trigs, metas, alCons(sg, sigs))
					} else {
						return nil, "Malformed interface signature line"
					}
				} else {
					return nil, "Unknown interface line"
				}
			} else if ((c == 84) && (alWrap((e - pos)) == 1)) {
				if alTruthy(seenT) {
					return nil, "Duplicate interface trigger line"
				} else {
					return xalXifParseLoop(text, nxt, n, true, nil, metas, sigs)
				}
			} else {
				return nil, "Unknown interface line"
			}
		}
	}
}

// Validate the 'XIF1\n' header and parse a cached module interface into triggers, metas, and typed signatures.
func xalXifParse(text string) (any, any) {
	if (!(alTruthy(stringEqAt(text, 0, "XIF1\n")))) {
		return nil, "Invalid interface header"
	} else {
		return xalXifParseLoop(text, 5, alLen(text), nil, nil, nil, nil)
	}
}

// Compute the content-addressed cache filename ('xif_<hash>.xif') for a unit's interface file.
func xalXifPath(cacheDir string, compKey string, h16 string) string {
	return xalPathJoin(cacheDir, alCat("xif_", xalHash16Multi([]any{compKey, "xif5", h16}), ".xif"))
}

// Check whether a byte is a true parse-lisp delimiter (whitespace 9/10/13/32 or syntax delimiters).
func xalPrescanDelimP(c int64) bool {
	return ((c == 32) ||
		(c == 10) ||
		(c == 9) ||
		(c == 13) ||
		(c == 40) ||
		(c == 41) ||
		(c == 59) ||
		(c == 34) ||
		(c == 39) ||
		(c == 44) ||
		(c == 96))
}

// Scan end index of an unescaped Lisp atom token starting at i, stopping on true parse-lisp delimiters, escapes, or non-WS control bytes.
func xalPrescanAtomEnd(s string, i int64, n int64) int64 {
	if (i >= n) {
		return i
	} else {
		c := alAt(s, i)
		if (alTruthy(xalPrescanDelimP(c)) || (c < 32) || (c == 124) || (c == 92)) {
			return i
		} else {
			return xalPrescanAtomEnd(s, alWrap((i + 1)), n)
		}
	}
}

// Test whether a top-level form head keyword requires XIF1 interface extraction.
func xalIfaceHeadKwP(tok string) bool {
	return (alEqual(tok, "defmacro") ||
		alEqual(tok, "module") ||
		alEqual(tok, "struct") ||
		alEqual(tok, "defstruct") ||
		alEqual(tok, "data") ||
		alEqual(tok, "trait") ||
		alEqual(tok, "impl") ||
		alEqual(tok, "type") ||
		alEqual(tok, "extern-c") ||
		alEqual(tok, "export-c"))
}

// Conservatively scan source text to test whether xa-xao-iface could emit any non-empty triggers, metas, or sigs.
func xalUnitMayHaveIfaceLoop(s string, i int64, n int64, depth int64, hst int64) bool {
	if (i >= n) {
		return (!(depth == 0))
	} else {
		c := alAt(s, i)
		if ((c == 32) || (c == 10) || (c == 9) || (c == 13)) {
			return xalUnitMayHaveIfaceLoop(s, bytesSkipWs(s, alWrap((i + 1))), n, depth, hst)
		} else if (c < 32) {
			return true
		} else if (c == 59) {
			nl := bytesFindByte(s, alWrap((i + 1)), 10)
			return xalUnitMayHaveIfaceLoop(
				s,
				func() any { if (nl < 0) { return n }; return alWrap((nl + 1)) }(),
				n,
				depth,
				hst,
			)
		} else if (c == 34) {
			if ((hst >= 1) && (hst <= 4)) {
				return true
			} else {
				return xalUnitMayHaveIfaceLoop(
					s,
					xalMacSkipStr(s, alWrap((i + 1)), n),
					n,
					depth,
					func() any { if ((hst == 5) || (hst == 6)) { return 0 }; return hst }(),
				)
			}
		} else if (c == 124) {
			if ((hst >= 1) && (hst <= 6)) {
				return true
			} else {
				res := xalMacScanBar(s, alWrap((i + 1)), n, 0, true)
				if alTruthy(alHead(res)) {
					return true
				} else {
					return xalUnitMayHaveIfaceLoop(s, alTail(res), n, depth, 0)
				}
			}
		} else if (c == 92) {
			if ((hst >= 1) && (hst <= 6)) {
				return true
			} else {
				return xalUnitMayHaveIfaceLoop(s, bytesScanAtom(s, alWrap((i + 1))), n, depth, 0)
			}
		} else if ((c == 39) || (c == 96) || (c == 44)) {
			if ((hst >= 1) && (hst <= 4)) {
				return true
			} else {
				return xalUnitMayHaveIfaceLoop(s, alWrap((i + 1)), n, depth, 0)
			}
		} else if ((c == 35) && (alWrap((i + 1)) < n) && (alAt(s, alWrap((i + 1))) == 40)) {
			if ((hst >= 1) && (hst <= 4)) {
				return true
			} else {
				return xalUnitMayHaveIfaceLoop(s, alWrap((i + 1)), n, depth, 0)
			}
		} else if (c == 40) {
			if (depth == 0) {
				return xalUnitMayHaveIfaceLoop(s, alWrap((i + 1)), n, 1, 1)
			} else if (hst == 1) {
				return true
			} else if (hst == 2) {
				return true
			} else if (hst == 3) {
				return xalUnitMayHaveIfaceLoop(s, alWrap((i + 1)), n, alWrap((depth + 1)), 4)
			} else if (hst == 4) {
				return true
			} else if (hst == 5) {
				return xalUnitMayHaveIfaceLoop(s, alWrap((i + 1)), n, alWrap((depth + 1)), 6)
			} else {
				return xalUnitMayHaveIfaceLoop(s, alWrap((i + 1)), n, alWrap((depth + 1)), 0)
			}
		} else if (c == 41) {
			if (depth <= 0) {
				return true
			} else if ((depth == 2) && (hst == 4)) {
				return xalUnitMayHaveIfaceLoop(s, alWrap((i + 1)), n, 1, 5)
			} else if (depth == 1) {
				return xalUnitMayHaveIfaceLoop(s, alWrap((i + 1)), n, 0, 0)
			} else {
				return xalUnitMayHaveIfaceLoop(s, alWrap((i + 1)), n, alWrap((depth - 1)), 0)
			}
		} else {
			e := bytesScanAtom(s, alWrap((i + 1)))
			if (((c == 100) || (c == 68)) && alTruthy(xalMacMatchAtP(s, i, n))) {
				return true
			} else if ((alWrap((e - i)) == 6) &&
				((c == 118) || (c == 86)) &&
				alEqual(stringDowncase(alSub(s, i, e)), "values")) {
				return true
			} else if (hst == 1) {
				tok := stringDowncase(alSub(s, i, e))
				if alTruthy(xalIfaceHeadKwP(tok)) {
					return true
				} else if (alEqual(tok, "def") || alEqual(tok, "defun")) {
					return xalUnitMayHaveIfaceLoop(s, e, n, depth, 2)
				} else {
					return xalUnitMayHaveIfaceLoop(s, e, n, depth, 0)
				}
			} else if (hst == 2) {
				return xalUnitMayHaveIfaceLoop(s, e, n, depth, 3)
			} else if (hst == 3) {
				if alEqual(stringDowncase(alSub(s, i, e)), "nil") {
					return xalUnitMayHaveIfaceLoop(s, e, n, depth, 5)
				} else {
					return true
				}
			} else if (hst == 4) {
				if (c == 33) {
					return true
				} else {
					return xalUnitMayHaveIfaceLoop(s, e, n, depth, 4)
				}
			} else if (hst == 5) {
				if (((alWrap((e - i)) == 2) && (c == 45) && (alAt(s, alWrap((i + 1))) == 62)) ||
					((c == 33) && (alWrap((e - i)) >= 2))) {
					return true
				} else {
					return xalUnitMayHaveIfaceLoop(s, e, n, depth, 0)
				}
			} else if (hst == 6) {
				if ((c == 33) && (alWrap((e - i)) >= 2)) {
					return true
				} else {
					return xalUnitMayHaveIfaceLoop(s, e, n, depth, 0)
				}
			} else {
				return xalUnitMayHaveIfaceLoop(s, e, n, depth, 0)
			}
		}
	}
}

// Conservative fast check deciding whether a unit's source may have a non-empty XIF1 interface.
func xalUnitMayHaveIfaceP(src any) bool {
	if (src == nil) {
		return true
	} else {
		n := alLen(src)
		return xalUnitMayHaveIfaceLoop(src, xalSkipShebang(src, n), n, 0, 0)
	}
}

// Append a length-prefixed token onto the XIF header fingerprint accumulator.
func xalXifPushTok(acc any, tok any) any {
	return alCons(tok, alCons(bytesU32(alLen(tok)), acc))
}

// Single-pass conservative scanner hashing only XIF-relevant forms (struct/defstruct/data/type/module/export/import + def/defun headers & caps),
// skipping function bodies and comments while failing closed to full-h16 on defmacro, |...|, escapes, control bytes, or unusual syntax.
// A bare `&rest` parameter marker counts as interface, even with no typed parameter and no return type: the
// marker is what tells a dependent unit to pack its call sites, so a unit that gains or loses one must
// produce a different header key instead of being written off as interface-free.
// Modes: 0=skip body, 1=form head at bdepth+1, 2=record full decl form, 3=module name, 4=def header start, 5=def params start,
// 6=def params body, 7=after def params (expect -> or !cap or skip), 8=return-type start, 9=return-type list body,
// 10=after return-type (expect !cap or skip), 11=tentative cap list start, 12=generic def header body, 13=cap list body.
func xalIfaceHdrLoop(s any, i any, n any, depth any, bdepth any, mode any, mayIf any, acc any) (any, any) {
	if (i >= n) {
		if ((depth == 0) && (bdepth == 0)) {
			return func() any { if alTruthy(mayIf) { return xalHash16(bytesConcat(reverse(acc))) }; return "" }(), mayIf
		} else {
			return nil, true
		}
	} else {
		c := alAt(s, i)
		if ((c == 32) || (c == 10) || (c == 9) || (c == 13)) {
			return xalIfaceHdrLoop(s, bytesSkipWs(s, alWrap((i + 1))), n, depth, bdepth, mode, mayIf, acc)
		} else if (c < 32) {
			return nil, true
		} else if (c == 59) {
			nl := bytesFindByte(s, alWrap((i + 1)), 10)
			return xalIfaceHdrLoop(
				s,
				func() any { if (nl < 0) { return n }; return alWrap((nl + 1)) }(),
				n,
				depth,
				bdepth,
				mode,
				mayIf,
				acc,
			)
		} else if ((c == 124) || (c == 92)) {
			return nil, true
		} else if (c == 34) {
			ni := xalMacSkipStr(s, alWrap((i + 1)), n)
			if (depth == bdepth) {
				return nil, true
			} else if ((mode == 1) || (mode == 3) || (mode == 4) || (mode == 5) || (mode == 12) || (mode == 13)) {
				return nil, true
			} else if ((mode == 2) || (mode == 6) || (mode == 9)) {
				return xalIfaceHdrLoop(s, ni, n, depth, bdepth, mode, mayIf, xalXifPushTok(acc, alSub(s, i, ni)))
			} else if (mode == 8) {
				return xalIfaceHdrLoop(s, ni, n, depth, bdepth, 10, true, xalXifPushTok(acc, alSub(s, i, ni)))
			} else {
				return xalIfaceHdrLoop(s, ni, n, depth, bdepth, 0, mayIf, acc)
			}
		} else if ((c == 39) || (c == 96) || (c == 44)) {
			if (depth == bdepth) {
				return nil, true
			} else if ((mode == 1) ||
				(mode == 3) ||
				(mode == 4) ||
				(mode == 5) ||
				(mode == 8) ||
				(mode == 12) ||
				(mode == 13)) {
				return nil, true
			} else if ((mode == 2) || (mode == 6) || (mode == 9)) {
				ni := func() any { if ((c == 44) && (alWrap((i + 1)) < n) && (alAt(s, alWrap((i + 1))) == 64)) { return alWrap((i + 2)) }; return alWrap((i + 1)) }()
				return xalIfaceHdrLoop(s, ni, n, depth, bdepth, mode, mayIf, xalXifPushTok(acc, alSub(s, i, ni)))
			} else {
				return xalIfaceHdrLoop(s, alWrap((i + 1)), n, depth, bdepth, 0, mayIf, acc)
			}
		} else if ((c == 35) && (alWrap((i + 1)) < n) && (alAt(s, alWrap((i + 1))) == 40)) {
			if ((depth == bdepth) ||
				(mode == 1) ||
				(mode == 2) ||
				(mode == 3) ||
				(mode == 4) ||
				(mode == 5) ||
				(mode == 6) ||
				(mode == 8) ||
				(mode == 9) ||
				(mode == 12) ||
				(mode == 13)) {
				return nil, true
			} else {
				return xalIfaceHdrLoop(s, alWrap((i + 1)), n, depth, bdepth, 0, mayIf, acc)
			}
		} else if (c == 40) {
			if (depth == bdepth) {
				return xalIfaceHdrLoop(s, alWrap((i + 1)), n, alWrap((depth + 1)), bdepth, 1, mayIf, acc)
			} else if ((mode == 1) || (mode == 3) || (mode == 12) || (mode == 13)) {
				return nil, true
			} else if (mode == 4) {
				return xalIfaceHdrLoop(
					s,
					alWrap((i + 1)),
					n,
					alWrap((depth + 1)),
					bdepth,
					12,
					true,
					xalXifPushTok(acc, "("),
				)
			} else if (mode == 2) {
				return xalIfaceHdrLoop(
					s,
					alWrap((i + 1)),
					n,
					alWrap((depth + 1)),
					bdepth,
					2,
					mayIf,
					xalXifPushTok(acc, "("),
				)
			} else if (mode == 5) {
				return xalIfaceHdrLoop(
					s,
					alWrap((i + 1)),
					n,
					alWrap((depth + 1)),
					bdepth,
					6,
					mayIf,
					xalXifPushTok(acc, "("),
				)
			} else if (mode == 6) {
				return xalIfaceHdrLoop(
					s,
					alWrap((i + 1)),
					n,
					alWrap((depth + 1)),
					bdepth,
					6,
					true,
					xalXifPushTok(acc, "("),
				)
			} else if ((mode == 7) || (mode == 10)) {
				return xalIfaceHdrLoop(s, alWrap((i + 1)), n, alWrap((depth + 1)), bdepth, 11, mayIf, acc)
			} else if ((mode == 8) || (mode == 9)) {
				return xalIfaceHdrLoop(
					s,
					alWrap((i + 1)),
					n,
					alWrap((depth + 1)),
					bdepth,
					9,
					true,
					xalXifPushTok(acc, "("),
				)
			} else {
				return xalIfaceHdrLoop(s, alWrap((i + 1)), n, alWrap((depth + 1)), bdepth, 0, mayIf, acc)
			}
		} else if (c == 41) {
			if (depth <= 0) {
				return nil, true
			} else if ((depth == 1) && (bdepth == 1)) {
				return xalIfaceHdrLoop(s, alWrap((i + 1)), n, 0, 0, 0, mayIf, xalXifPushTok(acc, ")mod"))
			} else if ((mode == 1) || (mode == 3) || (mode == 4) || (mode == 5) || (mode == 8)) {
				return nil, true
			} else if (mode == 12) {
				nd := alWrap((depth - 1))
				if (nd == alWrap((bdepth + 1))) {
					return xalIfaceHdrLoop(s, alWrap((i + 1)), n, nd, bdepth, 5, true, xalXifPushTok(acc, ")"))
				} else {
					return nil, true
				}
			} else if (mode == 13) {
				nd := alWrap((depth - 1))
				if (nd == alWrap((bdepth + 1))) {
					return xalIfaceHdrLoop(s, alWrap((i + 1)), n, nd, bdepth, 0, true, xalXifPushTok(acc, ")!cap"))
				} else {
					return nil, true
				}
			} else if (mode == 2) {
				nd := alWrap((depth - 1))
				return xalIfaceHdrLoop(
					s,
					alWrap((i + 1)),
					n,
					nd,
					bdepth,
					func() any { if (nd == bdepth) { return 0 }; return 2 }(),
					mayIf,
					xalXifPushTok(acc, ")"),
				)
			} else if (mode == 6) {
				nd := alWrap((depth - 1))
				if (nd == alWrap((bdepth + 1))) {
					return xalIfaceHdrLoop(s, alWrap((i + 1)), n, nd, bdepth, 7, mayIf, xalXifPushTok(acc, ")"))
				} else {
					return xalIfaceHdrLoop(s, alWrap((i + 1)), n, nd, bdepth, 6, mayIf, xalXifPushTok(acc, ")"))
				}
			} else if (mode == 9) {
				nd := alWrap((depth - 1))
				if (nd == alWrap((bdepth + 1))) {
					return xalIfaceHdrLoop(s, alWrap((i + 1)), n, nd, bdepth, 10, mayIf, xalXifPushTok(acc, ")"))
				} else {
					return xalIfaceHdrLoop(s, alWrap((i + 1)), n, nd, bdepth, 9, mayIf, xalXifPushTok(acc, ")"))
				}
			} else {
				return xalIfaceHdrLoop(s, alWrap((i + 1)), n, alWrap((depth - 1)), bdepth, 0, mayIf, acc)
			}
		} else {
			e := xalPrescanAtomEnd(s, i, n)
			if ((e < n) &&
				((alAt(s, e) == 124) ||
					(alAt(s, e) == 92) ||
					((alAt(s, e) < 32) && (!((alAt(s, e) == 9) || (alAt(s, e) == 10) || (alAt(s, e) == 13)))))) {
				return nil, true
			} else if (((c == 100) || (c == 68)) && alTruthy(xalMacMatchAtP(s, i, n))) {
				return nil, true
			} else if ((alWrap((e - i)) == 6) &&
				((c == 118) || (c == 86)) &&
				alEqual(stringDowncase(alSub(s, i, e)), "values")) {
				return nil, true
			} else if (depth == bdepth) {
				return xalIfaceHdrLoop(s, e, n, depth, bdepth, 0, mayIf, acc)
			} else if (mode == 1) {
				tok := stringDowncase(alSub(s, i, e))
				if alEqual(tok, "defmacro") {
					return nil, true
				} else if (alEqual(tok, "struct") ||
					alEqual(tok, "defstruct") ||
					alEqual(tok, "data") ||
					alEqual(tok, "type") ||
					alEqual(tok, "export") ||
					alEqual(tok, "import") ||
					alEqual(tok, "extern-c") ||
					alEqual(tok, "export-c") ||
					alEqual(tok, "trait") ||
					alEqual(tok, "impl")) {
					return xalIfaceHdrLoop(s, e, n, depth, bdepth, 2, true, xalXifPushTok(xalXifPushTok(acc, "("), tok))
				} else if alEqual(tok, "module") {
					if (bdepth > 0) {
						return nil, true
					} else {
						return xalIfaceHdrLoop(s, e, n, depth, bdepth, 3, true, xalXifPushTok(xalXifPushTok(acc, "("), tok))
					}
				} else if (alEqual(tok, "def") || alEqual(tok, "defun")) {
					return xalIfaceHdrLoop(s, e, n, depth, bdepth, 4, mayIf, xalXifPushTok(xalXifPushTok(acc, "("), "def"))
				} else {
					return xalIfaceHdrLoop(s, e, n, depth, bdepth, 0, mayIf, acc)
				}
			} else if (mode == 2) {
				return xalIfaceHdrLoop(
					s,
					e,
					n,
					depth,
					bdepth,
					2,
					mayIf,
					xalXifPushTok(acc, stringDowncase(alSub(s, i, e))),
				)
			} else if (mode == 3) {
				return xalIfaceHdrLoop(s, e, n, depth, 1, 0, true, xalXifPushTok(acc, stringDowncase(alSub(s, i, e))))
			} else if (mode == 4) {
				return xalIfaceHdrLoop(
					s,
					e,
					n,
					depth,
					bdepth,
					5,
					mayIf,
					xalXifPushTok(acc, stringDowncase(alSub(s, i, e))),
				)
			} else if (mode == 5) {
				tok := stringDowncase(alSub(s, i, e))
				if alEqual(tok, "nil") {
					return xalIfaceHdrLoop(s, e, n, depth, bdepth, 7, mayIf, xalXifPushTok(acc, "nil"))
				} else {
					return nil, true
				}
			} else if (mode == 6) {
				ptok := stringDowncase(alSub(s, i, e))
				return xalIfaceHdrLoop(
					s,
					e,
					n,
					depth,
					bdepth,
					6,
					alOr(mayIf, func() any { return ((c == 33) || alEqual(ptok, "&rest")) }),
					xalXifPushTok(acc, ptok),
				)
			} else if (mode == 7) {
				if ((alWrap((e - i)) == 2) && (c == 45) && (alAt(s, alWrap((i + 1))) == 62)) {
					return xalIfaceHdrLoop(s, e, n, depth, bdepth, 8, true, xalXifPushTok(acc, "->"))
				} else if ((c == 33) && (alWrap((e - i)) >= 2)) {
					return xalIfaceHdrLoop(
						s,
						e,
						n,
						depth,
						bdepth,
						0,
						true,
						xalXifPushTok(acc, alCat("!cap:", stringDowncase(alSub(s, i, e)))),
					)
				} else {
					return xalIfaceHdrLoop(s, e, n, depth, bdepth, 0, mayIf, acc)
				}
			} else if (mode == 8) {
				return xalIfaceHdrLoop(
					s,
					e,
					n,
					depth,
					bdepth,
					10,
					true,
					xalXifPushTok(acc, stringDowncase(alSub(s, i, e))),
				)
			} else if (mode == 9) {
				return xalIfaceHdrLoop(
					s,
					e,
					n,
					depth,
					bdepth,
					9,
					true,
					xalXifPushTok(acc, stringDowncase(alSub(s, i, e))),
				)
			} else if (mode == 10) {
				if ((c == 33) && (alWrap((e - i)) >= 2)) {
					return xalIfaceHdrLoop(
						s,
						e,
						n,
						depth,
						bdepth,
						0,
						true,
						xalXifPushTok(acc, alCat("!cap:", stringDowncase(alSub(s, i, e)))),
					)
				} else {
					return xalIfaceHdrLoop(s, e, n, depth, bdepth, 0, mayIf, acc)
				}
			} else if (mode == 11) {
				if ((c == 33) && (alWrap((e - i)) >= 2)) {
					return xalIfaceHdrLoop(
						s,
						e,
						n,
						depth,
						bdepth,
						13,
						true,
						xalXifPushTok(xalXifPushTok(acc, "(!cap"), stringDowncase(alSub(s, i, e))),
					)
				} else {
					return xalIfaceHdrLoop(s, e, n, depth, bdepth, 0, mayIf, acc)
				}
			} else if (mode == 12) {
				return xalIfaceHdrLoop(
					s,
					e,
					n,
					depth,
					bdepth,
					12,
					true,
					xalXifPushTok(acc, stringDowncase(alSub(s, i, e))),
				)
			} else if (mode == 13) {
				return xalIfaceHdrLoop(
					s,
					e,
					n,
					depth,
					bdepth,
					13,
					true,
					xalXifPushTok(acc, stringDowncase(alSub(s, i, e))),
				)
			} else {
				return xalIfaceHdrLoop(s, e, n, depth, bdepth, 0, mayIf, acc)
			}
		}
	}
}

// Compute a conservative XIF1 header cache key (falling back to full-h16 on defmacro/escapes) plus may-have-iface flag.
func xalIfaceHeaderKey(src any, fullH16 any) (any, any) {
	if (src == nil) {
		return fullH16, true
	} else {
		n := alLen(src)
		hdrH16, mayIf := xalIfaceHdrLoop(src, xalSkipShebang(src, n), n, 0, 0, 0, nil, nil)
		if (!alTruthy(mayIf)) {
			return "", nil
		} else if (hdrH16 == nil) {
			return fullH16, true
		} else {
			return hdrH16, true
		}
	}
}

// Probe HMAC-authenticated .xif interface files (using header-key to skip body-only edits and keeping hit bytes) and enqueue 'iface' jobs for misses.
// !caps: (!fs-ro !try)
func xalXifCollectLoopWith(origPaths any, paths any, hashes any, sizes any, idx any, compKey any, cacheDir any, compilerBin any, secret any, srcMap any, jobsRev any, outRev any) (any, any) {
	if (paths == nil) {
		return reverse(jobsRev), reverse(outRev)
	} else {
		p := alHead(paths)
		h16 := alHead(hashes)
		cachedSrc := func() any { if alTruthy(srcMap) { return alGet(srcMap, idx) }; return nil }()
		src := alOr(cachedSrc, func() any { return xalReadMatchingSource(p, h16) })
		xifKey, mayIf := xalIfaceHeaderKey(src, h16)
		if ((!(src == nil)) && (!alTruthy(mayIf))) {
			return xalXifCollectLoopWith(
				alTail(origPaths),
				alTail(paths),
				alTail(hashes),
				alTail(sizes),
				alWrap((idx + 1)),
				compKey,
				cacheDir,
				compilerBin,
				secret,
				srcMap,
				jobsRev,
				alCons(nil, outRev),
			)
		} else {
			xp := xalXifPath(cacheDir, compKey, xifKey)
			txt := xalReadAuthentic(secret, xp)
			if alTruthy(txt) {
				return xalXifCollectLoopWith(
					alTail(origPaths),
					alTail(paths),
					alTail(hashes),
					alTail(sizes),
					alWrap((idx + 1)),
					compKey,
					cacheDir,
					compilerBin,
					secret,
					srcMap,
					jobsRev,
					alCons(alCons(alSym("hit"), txt), outRev),
				)
			} else {
				job := []any{
					alSym("iface"),
					compilerBin,
					p,
					nil,
					[]any{cacheDir, idx, h16, alHead(origPaths)},
					xp,
					alHead(sizes),
					secret,
				}
				return xalXifCollectLoopWith(
					alTail(origPaths),
					alTail(paths),
					alTail(hashes),
					alTail(sizes),
					alWrap((idx + 1)),
					compKey,
					cacheDir,
					compilerBin,
					secret,
					srcMap,
					alCons(job, jobsRev),
					alCons(alCons(alSym("miss"), xp), outRev),
				)
			}
		}
	}
}

// Authenticate and parse every unit's .xif interface file (reusing already-authenticated hit bytes) into an index->interface map.
// !caps: (!fs-ro !try)
func xalXifLoadAll(xps any, secret any, idx any, acc any) (any, any) {
	if (xps == nil) {
		return acc, nil
	} else {
		xp := alHead(xps)
		if (xp == nil) {
			return xalXifLoadAll(alTail(xps), secret, alWrap((idx + 1)), alPut(acc, idx, []any{nil, nil, nil}))
		} else if (pairp(xp) && alEq(alHead(xp), alSym("hit"))) {
			rec, perr := xalXifParse(alTail(xp))
			if alTruthy(perr) {
				return nil, alCat(perr, ": cached interface")
			} else {
				return xalXifLoadAll(alTail(xps), secret, alWrap((idx + 1)), alPut(acc, idx, rec))
			}
		} else {
			path := func() any { if pairp(xp) { return alTail(xp) }; return xp }()
			txt := xalReadAuthentic(secret, path)
			if (txt == nil) {
				return nil, alCat("Cannot read module interface: ", path)
			} else {
				rec, perr := xalXifParse(txt)
				if alTruthy(perr) {
					return nil, alCat(perr, ": ", path)
				} else {
					return xalXifLoadAll(alTail(xps), secret, alWrap((idx + 1)), alPut(acc, idx, rec))
				}
			}
		}
	}
}

// Test whether `s` occurs in a list of strings (used to skip a generic struct/data's own type parameters).
func xalXifStrInList(s string, xs any) bool {
	if (!pairp(xs)) {
		return nil
	} else if (stringp(alHead(xs)) && alEqual(s, alHead(xs))) {
		return true
	} else {
		return xalXifStrInList(s, alTail(xs))
	}
}

// Test whether trigger owner list `idxs` includes any sibling unit index other than `self`.
func xalXifHasSibIdx(idxs XalIntList, self int64) bool {
	if (idxs == nil) {
		return nil
	} else if (!(alHead(idxs) == self)) {
		return true
	} else {
		return xalXifHasSibIdx(alTail(idxs), self)
	}
}

// Test whether any non-type-parameter symbol in `syms` triggers a sibling unit's metas in `tmap`.
func xalXifSymsHitSib(syms XalStrList, tparams any, self int64, tmap map[string]XalIntList) bool {
	if (syms == nil) {
		return nil
	} else {
		tok := alHead(syms)
		if ((!(alTruthy(xalXifStrInList(tok, tparams)))) &&
			alTruthy(xalXifHasSibIdx(xalXifTrigIdxs(tok, tmap), self))) {
			return true
		} else {
			return xalXifSymsHitSib(alTail(syms), tparams, self, tmap)
		}
	}
}

// Find the byte index of the last `/` in `s` (or -1 when absent) to derive generated constructor names.
func xalXifLastSlash(s string, i int64, n int64, last int64) int64 {
	if (i >= n) {
		return last
	} else {
		return xalXifLastSlash(
			s,
			alWrap((i + 1)),
			n,
			func() any { if (alAt(s, i) == 47) { return i }; return last }(),
		)
	}
}

// Derive the generated constructor name (`make-<s>` or `<mod>/make-<s>`) for struct name `nstr`.
func xalXifStructCtorName(nstr string) string {
	sl := xalXifLastSlash(nstr, 0, alLen(nstr), -1)
	if (sl < 0) {
		return alCat("make-", nstr)
	} else {
		return alCat(alSub(nstr, 0, alWrap((sl + 1))), "make-", alSub(nstr, alWrap((sl + 1)), alLen(nstr)))
	}
}

// Find the 2-arity constructor stub text for `ctor` in a unit's parsed XIF1 `S` records, or nil.
func xalXifFindCtor2Stub(sigs XalVecList, ctor string) any {
	if (sigs == nil) {
		return nil
	} else {
		sg := alHead(sigs)
		if (alEqual(alAt(sg, 0), ctor) && (alAt(sg, 1) == 2)) {
			return alAt(sg, 2)
		} else {
			return xalXifFindCtor2Stub(alTail(sigs), ctor)
		}
	}
}

// Detect a 1-field struct `(struct S (x T))` that phase 1 misparsed as 2 untyped fields because `T` is a sibling type:
// its generated 2-arg constructor stub `(def make-s (x t) ...)` carries the candidate type name `t` as its 2nd param.
func xalXifOneFieldHitSib(nstr string, sigs XalVecList, tparams any, self int64, tmap map[string]XalIntList) bool {
	stub := xalXifFindCtor2Stub(sigs, xalXifStructCtorName(nstr))
	if (stub == nil) {
		return nil
	} else {
		r := tryParseLisp(stub)
		if (!(alEq(alAt(r, 0), alSym("ok")))) {
			return nil
		} else {
			fs := alAt(r, 1)
			f := func() any { if pairp(fs) { return alHead(fs) }; return nil }()
			ps := func() any { if (pairp(f) && pairp(alTail(f)) && pairp(alTail(alTail(f)))) { return nth(2, f) }; return nil }()
			p2 := func() any { if (pairp(ps) && pairp(alTail(ps))) { return alHead(alTail(ps)) }; return nil }()
			if (symbolp(p2) && (!(p2 == nil))) {
				tok := stringDowncase(alStr(p2))
				return ((!(alTruthy(xalXifStrInList(tok, tparams)))) &&
					alTruthy(xalXifHasSibIdx(xalXifTrigIdxs(tok, tmap), self)))
			} else {
				panic("non-exhaustive")
			}
		}
	}
}

// Test whether one `__xa_struct_meta` or `__xa_data_meta` string references any sibling meta trigger in `tmap`.
func xalXifSdMetaNeedsP(m string, sigs XalVecList, self int64, tmap map[string]XalIntList) bool {
	if alTruthy(stringEqAt(m, 0, "(__xa_struct_meta")) {
		r := tryParseLisp(m)
		if (!(alEq(alAt(r, 0), alSym("ok")))) {
			return true
		} else {
			fs := alAt(r, 1)
			f := func() any { if pairp(fs) { return alHead(fs) }; return nil }()
			nstr := func() any { if (pairp(f) && pairp(alTail(f)) && stringp(nth(1, f))) { return nth(1, f) }; return "" }()
			nf := func() any { if (pairp(f) && pairp(alTail(alTail(f))) && numberp(nth(2, f))) { return nth(2, f) }; return 0 }()
			ftypes := func() any { if (pairp(f) && pairp(alTail(alTail(alTail(f))))) { return nth(3, f) }; return nil }()
			rawftypes := func() any { if (pairp(f) && pairp(alTail(alTail(alTail(alTail(alTail(f))))))) { return nth(5, f) }; return nil }()
			tparams := func() any { if (pairp(f) && pairp(alTail(alTail(alTail(alTail(alTail(alTail(f)))))))) { return nth(6, f) }; return nil }()
			if alTruthy(xalXifSymsHitSib(xalXifSymsLoop([]any{rawftypes}, nil), tparams, self, tmap)) {
				return true
			} else {
				return ((nf == 2) &&
					alEqual(ftypes, []any{0, 0}) &&
					alEqual(rawftypes, []any{0, 0}) &&
					alTruthy(xalXifOneFieldHitSib(nstr, sigs, tparams, self, tmap)))
			}
		}
	} else if alTruthy(stringEqAt(m, 0, "(__xa_data_meta")) {
		r := tryParseLisp(m)
		if (!(alEq(alAt(r, 0), alSym("ok")))) {
			return true
		} else {
			fs := alAt(r, 1)
			f := func() any { if pairp(fs) { return alHead(fs) }; return nil }()
			tparams := func() any { if (pairp(f) && pairp(alTail(alTail(alTail(alTail(alTail(f))))))) { return nth(5, f) }; return nil }()
			rawvars := func() any { if (pairp(f) && pairp(alTail(alTail(alTail(alTail(alTail(alTail(f)))))))) { return nth(6, f) }; return nil }()
			return xalXifSymsHitSib(xalXifSymsLoop([]any{rawvars}, nil), tparams, self, tmap)
		}
	} else {
		return nil
	}
}

// Scan a unit's phase-1 metas to decide whether any own struct/data meta depends on a sibling meta trigger.
func xalXifSdNeedsRefineLoop(metas XalStrList, sigs XalVecList, self int64, tmap map[string]XalIntList) bool {
	if (metas == nil) {
		return nil
	} else if alTruthy(xalXifSdMetaNeedsP(alHead(metas), sigs, self, tmap)) {
		return true
	} else {
		return xalXifSdNeedsRefineLoop(alTail(metas), sigs, self, tmap)
	}
}

// Gate interface phase 2: true only when unit `self` defines a struct/data whose field types mention a sibling trigger.
func xalXifSdNeedsRefineP(self int64, rec []any, ictx []any) bool {
	return xalXifSdNeedsRefineLoop(alAt(rec, 1), alAt(rec, 2), self, alAt(ictx, 1))
}

// Polynomial ADT name hash mod 100000 seeded with 7, mirroring the compiler's xa-data-str-hash over the name bytes.
func xalDbaseHash(s string, i int64, n int64, acc int64) int64 {
	if (i >= n) {
		return acc
	} else {
		return xalDbaseHash(s, alWrap((i + 1)), n, alMod(alWrap((alWrap((acc * 31)) + alAt(s, i))), 100000))
	}
}

// First free 64-tag slot base at or after hash slot `h` (wrapping), mirroring xa-data-alloc-base-loop; -1 if exhausted.
func xalDbaseAlloc(h int64, cnt int64, taken XalIdxSet) int64 {
	if (cnt >= 100000) {
		return -1
	} else {
		base := alWrap((1000 + alWrap((h * 64))))
		if alHas(taken, base) {
			return xalDbaseAlloc(alMod(alWrap((h + 1)), 100000), alWrap((cnt + 1)), taken)
		} else {
			return base
		}
	}
}

// (name . base) of an XIF1 `__xa_data_meta` or private `__xa_data_base` metadata text, or nil for any other meta.
func xalDbaseMetaNb(m string) any {
	if (!(alTruthy(stringEqAt(m, 0, "(__xa_data_meta")) || alTruthy(stringEqAt(m, 0, "(__xa_data_base")))) {
		return nil
	} else {
		r := tryParseLisp(m)
		if (!(alEq(alAt(r, 0), alSym("ok")))) {
			return nil
		} else {
			fs := alAt(r, 1)
			f := func() any { if pairp(fs) { return alHead(fs) }; return nil }()
			if (pairp(f) &&
				pairp(alTail(f)) &&
				pairp(alTail(alTail(f))) &&
				stringp(nth(1, f)) &&
				numberp(nth(2, f))) {
				return alCons(nth(1, f), nth(2, f))
			} else {
				return nil
			}
		}
	}
}

// Allocate one unit's data metas (declaration order) against the bases already taken; returns
// (vec taken pin-items-rev mismatch) where mismatch is true when any allocated base differs from the interface's.
func xalDbaseUnit(metas XalStrList, taken XalIdxSet, items XalStrList, mismatch bool) []any {
	if (metas == nil) {
		return []any{taken, items, mismatch}
	} else {
		nb := xalDbaseMetaNb(alHead(metas))
		if (nb == nil) {
			return xalDbaseUnit(alTail(metas), taken, items, mismatch)
		} else {
			nm := stringDowncase(alHead(nb))
			cb := xalDbaseAlloc(xalDbaseHash(nm, 0, alLen(nm), 7), 0, taken)
			return xalDbaseUnit(
				alTail(metas),
				alPut(taken, cb, true),
				alCons(alCat("(xif-meta (__xa_data_base ", formatSexp(nm), " ", alStr(cb), "))"), items),
				alOr(mismatch, func() any { return (!(alEqual(cb, alTail(nb)))) }),
			)
		}
	}
}

// Replay the whole-program tag-base allocation over units 0..n-1 in manifest order; a unit whose isolated interface
// bases differ gets pins for ALL its data types.
func xalDbasePinsLoop(i int64, n int64, imap XalIdxVecMap, taken XalIdxSet, pins XalIdxStrMap) XalIdxStrMap {
	if (i >= n) {
		return pins
	} else {
		rec := alGet(imap, i)
		r := xalDbaseUnit(
			func() any { if (rec == nil) { return nil }; return alAt(rec, 1) }(),
			taken,
			nil,
			nil,
		)
		return xalDbasePinsLoop(
			alWrap((i + 1)),
			n,
			imap,
			alAt(r, 0),
			func() any { if alTruthy(alAt(r, 2)) { return alPut(pins, i, stringJoin(reverse(alAt(r, 1)), " ")) }; return pins }(),
		)
	}
}

// Unit index -> space-joined `(xif-meta (__xa_data_base ...))` pin items for every unit whose phase-1 interface bases
// are not the whole-program ones (empty map in the common no-collision case).
func xalDbasePins(imap XalIdxVecMap, n int64) XalIdxStrMap {
	return xalDbasePinsLoop(0, n, imap, map[any]any{}, map[any]any{})
}

// Splice pin items into a "(item ...)\n" interface item list (creating the list when it is empty).
func xalXifItemsWithPins(txt string, pin string) string {
	if (alLen(pin) == 0) {
		return txt
	} else if (alLen(txt) == 0) {
		return alCat("(", pin, ")\n")
	} else {
		return alCat(alSub(txt, 0, alWrap((alLen(txt) - 2))), " ", pin, ")\n")
	}
}

// Interface context extended with the unit index -> pin items map (slot 5) for object compiles.
func xalXifWithPins(ictx []any, pins XalIdxStrMap) []any {
	return []any{alAt(ictx, 0), alAt(ictx, 1), alAt(ictx, 2), alAt(ictx, 3), alAt(ictx, 4), pins}
}

// Pin items of unit `idx` from an interface context ("" when the context carries none).
func xalXifPinFor(ictx []any, idx int64) string {
	pm := alVecGetOr(ictx, 5, nil)
	if (pm == nil) {
		return ""
	} else {
		return alMapGetOr(pm, idx, "")
	}
}

// Plan one interface re-derivation round. Mode 'pin re-derives every pinned unit from its pins alone (its isolated
// phase-1 interface with whole-program ADT tag bases, never sibling metas); mode 'rest re-derives every unit whose
// struct/data metas reference a sibling trigger or that imports sibling modules and publishes an interface, skipping
// units whose effective item string is unchanged from `prev-items`. Returns (values jobs plan next-prev-items).
// !caps: (!fs-ro !try)
func xalXifRefinePlan(idx any, mode any, pins any, imap any, ictx any, sums any, origPaths any, paths any, hashes any, sizes any, compKey any, cacheDir any, compilerBin any, secret any, srcMap any, prevItems any, jobs any, plan any) (any, any, any) {
	if (paths == nil) {
		return reverse(jobs), reverse(plan), prevItems
	} else {
		rec := alGet(imap, idx)
		sum := alHead(sums)
		pin := alMapGetOr(pins, idx, "")
		hasIface := alAnd(rec, func() any { return ((!(alAt(rec, 1) == nil)) || (!(alAt(rec, 2) == nil))) })
		needsSib := alAnd(
			(!(alEq(mode, alSym("pin")))),
			func() any {
				return alAnd(
					rec,
					func() any {
						return alOr(
							xalXifSdNeedsRefineP(idx, rec, ictx),
							func() any {
								return alAnd(hasIface, func() any { return (alLen(alAt(sum, 6)) > 0) })
							},
						)
					},
				)
			},
		)
		sib := func() any { if alTruthy(needsSib) { return xalXifMetaTextFor(idx, alAt(sum, 5), alAt(sum, 10), alAt(sum, 6), ictx) }; return "" }()
		items := func() any {
			if alEq(mode, alSym("pin")) {
				return xalXifItemsWithPins("", pin)
			} else if (alLen(sib) == 0) {
				return ""
			} else {
				return xalXifItemsWithPins(sib, pin)
			}
		}()
		unchanged := ((!(alEq(mode, alSym("pin")))) &&
			(alLen(items) > 0) &&
			alEqual(alMapGetOr(prevItems, idx, ""), items))
		if ((alLen(items) == 0) || alTruthy(unchanged)) {
			return xalXifRefinePlan(
				alWrap((idx + 1)),
				mode,
				pins,
				imap,
				ictx,
				alTail(sums),
				alTail(origPaths),
				alTail(paths),
				alTail(hashes),
				alTail(sizes),
				compKey,
				cacheDir,
				compilerBin,
				secret,
				srcMap,
				prevItems,
				jobs,
				plan,
			)
		} else {
			p := alHead(paths)
			h16 := alHead(hashes)
			cachedSrc := func() any { if alTruthy(srcMap) { return alGet(srcMap, idx) }; return nil }()
			src := alOr(cachedSrc, func() any { return xalReadMatchingSource(p, h16) })
			nprev := func() any { if alEq(mode, alSym("pin")) { return prevItems }; return alPut(prevItems, idx, items) }()
			hkey, _may := xalIfaceHeaderKey(src, h16)
			xp := xalXifPath(cacheDir, compKey, xalHash16Multi([]any{"xifr3", hkey, items}))
			txt := xalReadAuthentic(secret, xp)
			if alTruthy(txt) {
				return xalXifRefinePlan(
					alWrap((idx + 1)),
					mode,
					pins,
					imap,
					ictx,
					alTail(sums),
					alTail(origPaths),
					alTail(paths),
					alTail(hashes),
					alTail(sizes),
					compKey,
					cacheDir,
					compilerBin,
					secret,
					srcMap,
					nprev,
					jobs,
					alCons(alCons(idx, alCons(alSym("hit"), txt)), plan),
				)
			} else {
				return xalXifRefinePlan(
					alWrap((idx + 1)),
					mode,
					pins,
					imap,
					ictx,
					alTail(sums),
					alTail(origPaths),
					alTail(paths),
					alTail(hashes),
					alTail(sizes),
					compKey,
					cacheDir,
					compilerBin,
					secret,
					srcMap,
					nprev,
					alCons([]any{
						alSym("iface"),
						compilerBin,
						p,
						items,
						[]any{cacheDir, idx, h16, alHead(origPaths)},
						xp,
						alHead(sizes),
						secret,
					}, jobs),
					alCons(alCons(idx, alCons(alSym("miss"), xp)), plan),
				)
			}
		}
	}
}

// Parse every planned refined interface (authenticating misses just written) into the index->interface map,
// tracking whether any unit's parsed interface changed.
// !caps: (!fs-ro !try)
func xalXifRefineLoad(plan any, imap any, secret any, changed any) (any, any, any) {
	if (plan == nil) {
		return imap, nil, changed
	} else {
		idx := alHead(alHead(plan))
		ent := alTail(alHead(plan))
		txt := func() any { if alEq(alHead(ent), alSym("hit")) { return alTail(ent) }; return xalReadAuthentic(secret, alTail(ent)) }()
		if (txt == nil) {
			return nil, alCat("Cannot read refined module interface: ", alTail(ent)), nil
		} else {
			rec, perr := xalXifParse(txt)
			if alTruthy(perr) {
				return nil, alCat(perr, ": refined interface"), nil
			} else {
				old := alGet(imap, idx)
				return xalXifRefineLoad(
					alTail(plan),
					alPut(imap, idx, rec),
					secret,
					alOr(changed, func() any { return (!(alEqual(old, rec))) }),
				)
			}
		}
	}
}

// Run one planned interface re-derivation round (`mode` 'pin or 'rest) and load its interfaces into `imap`.
// !caps: (!io !fs !exec !actors !try)
func xalXifRefineRound(mode any, pins any, imap any, ictx any, sums any, origPaths any, paths any, hashes any, sizes any, compKey any, cacheDir any, compilerBin any, secret any, srcMap any, prevItems any, nw any) (any, any, any, any) {
	jobs, plan, nprev := xalXifRefinePlan(
	0,
	mode,
	pins,
	imap,
	ictx,
	sums,
	origPaths,
	paths,
	hashes,
	sizes,
	compKey,
	cacheDir,
	compilerBin,
	secret,
	srcMap,
	prevItems,
	nil,
	nil,
)
	if (plan == nil) {
		return imap, nil, nil, nprev
	} else {
		jerr := xalRunCompileJobs(jobs, nw)
		if alTruthy(jerr) {
			return nil, jerr, nil, nprev
		} else {
			imap2, lerr, changed := xalXifRefineLoad(plan, imap, secret, nil)
			return imap2, lerr, changed, nprev
		}
	}
}

// Fixed-point sibling-interface refinement loop converging multi-hop cross-unit imports and alias chains; fails closed if max-rounds is reached while still changing.
// !caps: (!io !fs !exec !actors !try)
func xalXifRefineFp(round any, maxRounds any, pins any, imap any, ictx any, sums any, origPaths any, paths any, hashes any, sizes any, compKey any, cacheDir any, compilerBin any, secret any, srcMap any, prevItems any, nw any) (any, any) {
	if (round >= maxRounds) {
		return nil, alCat("Link error: XIF1 interface refinement did not converge within ", alStr(maxRounds), " rounds")
	} else {
		imap1, err, changed, nprev := xalXifRefineRound(
	alSym("rest"),
	pins,
	imap,
	ictx,
	sums,
	origPaths,
	paths,
	hashes,
	sizes,
	compKey,
	cacheDir,
	compilerBin,
	secret,
	srcMap,
	prevItems,
	nw,
)
		if alTruthy(err) {
			return nil, err
		} else if (!alTruthy(changed)) {
			return imap1, nil
		} else {
			return xalXifRefineFp(
				alWrap((round + 1)),
				maxRounds,
				pins,
				imap1,
				xalXifContext(imap1, xalListLen(paths), map[any]any{}),
				sums,
				origPaths,
				paths,
				hashes,
				sizes,
				compKey,
				cacheDir,
				compilerBin,
				secret,
				srcMap,
				nprev,
				nw,
			)
		}
	}
}

// Interface phase 2 (N-01/N-02): a unit's isolated interface parses its struct/data fields and sibling imports without
// sibling `type` aliases, struct names, or module interfaces, while its compile sees them; re-derive such interfaces to
// a fixed point with exactly the sibling metas the unit's compile receives so dependents get the same raw-f64/raw-i64
// layout, single-field arity, and qualified imported types. When some unit's isolated ADT tag bases are not the
// whole-program ones, a pins-only round first gives every unit its whole-program bases, so refinement never collides.
// !caps: (!io !fs !exec !actors !try)
func xalXifRefine(imap any, ictx any, sums any, origPaths any, paths any, hashes any, sizes any, compKey any, cacheDir any, compilerBin any, secret any, srcMap any, nw any) (any, any) {
	n := xalListLen(paths)
	maxRounds := func() any { if (n < 8) { return 12 }; return alWrap((n + 4)) }()
	pins := xalDbasePins(imap, n)
	if (alLen(pins) == 0) {
		return xalXifRefineFp(
			0,
			maxRounds,
			pins,
			imap,
			ictx,
			sums,
			origPaths,
			paths,
			hashes,
			sizes,
			compKey,
			cacheDir,
			compilerBin,
			secret,
			srcMap,
			map[any]any{},
			nw,
		)
	} else {
		imap1, perr, _ch, _np := xalXifRefineRound(
	alSym("pin"),
	pins,
	imap,
	ictx,
	sums,
	origPaths,
	paths,
	hashes,
	sizes,
	compKey,
	cacheDir,
	compilerBin,
	secret,
	srcMap,
	map[any]any{},
	nw,
)
		if alTruthy(perr) {
			return nil, perr
		} else {
			return xalXifRefineFp(
				0,
				maxRounds,
				pins,
				imap1,
				xalXifContext(imap1, n, map[any]any{}),
				sums,
				origPaths,
				paths,
				hashes,
				sizes,
				compKey,
				cacheDir,
				compilerBin,
				secret,
				srcMap,
				map[any]any{},
				nw,
			)
		}
	}
}

// A struct/data type name may be defined by exactly one module: two modules
// defining the same name with different layouts would silently share the type
// tag and confuse every cross-module accessor. Modules that only USE a type
// carry no meta for it, so they are unaffected.
// Unescape the first double-quoted string literal in an XIF1 'M' metadata S-expression.
func xalXifMetaNameLoop(m string, i int64, n int64, start int64, acc XalStrList) any {
	if (i >= n) {
		return nil
	} else if (alAt(m, i) == 34) {
		return bytesConcat(reverse(alCons(alSub(m, start, i), acc)))
	} else if (alAt(m, i) == 92) {
		if (alWrap((i + 1)) >= n) {
			return nil
		} else {
			c := alAt(m, alWrap((i + 1)))
			rep := func() any {
				if (c == 110) {
					return "\n"
				} else if (c == 116) {
					return "\t"
				} else if (c == 114) {
					return "\r"
				} else if (c == 34) {
					return "\""
				} else if (c == 92) {
					return "\\"
				} else {
					return alSub(m, alWrap((i + 1)), alWrap((i + 2)))
				}
			}()
			return xalXifMetaNameLoop(
				m,
				alWrap((i + 2)),
				n,
				alWrap((i + 2)),
				alCons(rep, alCons(alSub(m, start, i), acc)),
			)
		}
	} else {
		return xalXifMetaNameLoop(m, alWrap((i + 1)), n, start, acc)
	}
}

// Extract the double-quoted struct/data type name from an XIF1 'M' metadata S-expression.
func xalXifMetaName(m string) any {
	q1 := stringFind(m, "\"", 0)
	if (q1 >= 0) {
		return xalXifMetaNameLoop(m, alWrap((q1 + 1)), alLen(m), alWrap((q1 + 1)), nil)
	} else {
		return nil
	}
}

// Duplicate-detection kind and display name of one XIF1 'M' metadata record: a module, a struct/data/trait type
// name, or a (trait, type) impl pair, which two units must never both provide.
func xalXifMetaDupKey(m string) any {
	if alTruthy(stringEqAt(m, 0, "(__xa_impl_meta")) {
		r := tryParseLisp(m)
		if (!(alEq(alAt(r, 0), alSym("ok")))) {
			return nil
		} else {
			fs := alAt(r, 1)
			if (!pairp(fs)) {
				return nil
			} else {
				f := alHead(fs)
				if (pairp(f) && (xalListLen(f) >= 3) && stringp(nth(1, f)) && stringp(nth(2, f))) {
					return alCons("impl", alCat(nth(1, f), " for ", nth(2, f)))
				} else {
					return nil
				}
			}
		}
	} else {
		nm := xalXifMetaName(m)
		if (nm == nil) {
			return nil
		} else {
			return alCons(func() any { if alTruthy(stringEqAt(m, 0, "(__xa_mod_meta")) { return "mod" }; return "typ" }(), nm)
		}
	}
}

// Message prefix naming what a cross-unit metadata collision duplicates.
func xalXifDupKindMsg(kind string) string {
	if alEqual(kind, "mod") {
		return "Link error: duplicate module "
	} else if alEqual(kind, "impl") {
		return "Link error: duplicate impl of trait "
	} else {
		return "Link error: duplicate struct/data type "
	}
}

// Check one unit's module, struct/data/trait type, and impl metadata entries against previously seen owners to
// reject cross-file module, type, or (trait, type) impl collisions.
func xalXifDupMetas(ms XalStrList, idx int64, paths XalStrList, seen XalIntMap) struct{ Head any; Tail XalIntMap } {
	if (ms == nil) {
		return alCons(nil, seen)
	} else {
		m := alHead(ms)
		kn := xalXifMetaDupKey(m)
		if (kn == nil) {
			return xalXifDupMetas(alTail(ms), idx, paths, seen)
		} else {
			key := alCat(alHead(kn), ":", alTail(kn))
			prev := alGet(seen, key)
			if ((!(prev == nil)) && (!(prev == idx))) {
				return alCons(alCat(xalXifDupKindMsg(alHead(kn)), alTail(kn), " defined in both ", nth(prev, paths), " and ", nth(idx, paths)), seen)
			} else {
				return xalXifDupMetas(alTail(ms), idx, paths, alPut(seen, key, idx))
			}
		}
	}
}

// `((method . trait) ...)` of every method the `__xa_trait_meta` records of one unit declare.
func xalXifTraitMethodsOf(ms XalStrList, acc []any) []any {
	if (ms == nil) {
		return acc
	} else {
		m := alHead(ms)
		r := func() any { if alTruthy(stringEqAt(m, 0, "(__xa_trait_meta")) { return tryParseLisp(m) }; return nil }()
		f := func() any { if ((!(r == nil)) && alEq(alAt(r, 0), alSym("ok")) && pairp(alAt(r, 1))) { return alHead(alAt(r, 1)) }; return nil }()
		return xalXifTraitMethodsOf(
			alTail(ms),
			func() any { if (pairp(f) && (xalListLen(f) == 5) && stringp(nth(1, f))) { return xalXifTraitMethNames(nth(4, f), nth(1, f), acc) }; return acc }(),
		)
	}
}

// Pairs each method name of one trait record's method list with the trait name.
func xalXifTraitMethNames(ms any, tname string, acc []any) []any {
	if (!pairp(ms)) {
		return acc
	} else {
		return xalXifTraitMethNames(
			alTail(ms),
			tname,
			func() any { if (pairp(alHead(ms)) && stringp(alHead(alHead(ms)))) { return alCons(alCons(alHead(alHead(ms)), tname), acc) }; return acc }(),
		)
	}
}

// Names of a unit's packed public top-level definitions (an XSG8 summary's u32-length-prefixed name and u32 arity
// pairs), untyped functions included.
func xalTopOrdNames(tbin string, pos int64, n int64, acc XalStrList) XalStrList {
	if (pos >= n) {
		return acc
	} else {
		nm, p1 := xalReadStrAt(tbin, pos)
		return xalTopOrdNames(tbin, alWrap((p1 + 4)), n, alCons(nm, acc))
	}
}

// Records unit `idx` as an owner of every name in `names`.
func xalXifAddOwners(names XalStrList, idx int64, owners map[string]XalIntList) map[string]XalIntList {
	if (names == nil) {
		return owners
	} else {
		return xalXifAddOwners(
			alTail(names),
			idx,
			alPut(owners, alHead(names), alCons(idx, alMapGetOr(owners, alHead(names), nil))),
		)
	}
}

// Names of the XIF1 `S` signatures of one unit: its typed functions and the generated struct / ADT helpers
// (`make-foo`, `foo-p`, `foo-x`, `foo-with-x`, constructors and accessors).
func xalXifSigNames(sigs XalVecList, acc XalStrList) XalStrList {
	if (sigs == nil) {
		return acc
	} else {
		return xalXifSigNames(alTail(sigs), alCons(alAt(alHead(sigs), 0), acc))
	}
}

// Owner map of every name some unit defines for its siblings: XIF1 `S` signatures and, from the XSG8 summaries,
// every public top-level definition.
func xalXifOwnerMap(i int64, n int64, imap XalIdxVecMap, sums XalVecList, owners map[string]XalIntList) any {
	if (i >= n) {
		return owners
	} else {
		o1 := xalXifAddOwners(xalXifSigNames(alAt(alGet(imap, i), 2), nil), i, owners)
		tbin := func() any { if pairp(sums) { return alAt(alHead(sums), 4) }; return "" }()
		o2 := func() any { if (alLen(tbin) == 0) { return o1 }; return xalXifAddOwners(xalTopOrdNames(tbin, 0, alLen(tbin), nil), i, o1) }()
		return xalXifOwnerMap(
			alWrap((i + 1)),
			n,
			imap,
			func() any { if pairp(sums) { return alTail(sums) }; return nil }(),
			o2,
		)
	}
}

// First owner of `nm` other than unit `self`, or -1.
func xalXifOtherOwner(ixs XalIntList, self int64) int64 {
	if (ixs == nil) {
		return -1
	} else if (!(alHead(ixs) == self)) {
		return alHead(ixs)
	} else {
		return xalXifOtherOwner(alTail(ixs), self)
	}
}

// Checks the trait methods of unit `i` against every definition of the other units, every user macro (macros
// expand across all units through the shared macro prelude and per-unit wave expansion), every unqualified
// top-level import (`iowners`, which binds a module member in unqualified call position and captures the method),
// and every binding a module body takes and calls (`sowners`, `xal-scope-owner-map`).
func xalXifTraitCollideUnit(ms []any, i int64, owners map[string]XalIntList, mowners map[string]int64, iowners map[string]int64, sowners map[string]any, paths XalStrList) any {
	if (ms == nil) {
		return nil
	} else {
		m := alHead(alHead(ms))
		k := alMapGetOr(mowners, m, -1)
		q := alMapGetOr(iowners, m, -1)
		s := alMapGetOr(sowners, m, nil)
		j := xalXifOtherOwner(alMapGetOr(owners, m, nil), i)
		if (k >= 0) {
			return alCat("Link error: trait method ", m, " of trait ", alTail(alHead(ms)), " (in ", nth(i, paths), ") collides with the definition of macro ", m, " in ", nth(k, paths))
		} else if (q >= 0) {
			return alCat("Link error: trait method ", m, " of trait ", alTail(alHead(ms)), " (in ", nth(i, paths), ") collides with imported name ", m, " in ", nth(q, paths))
		} else if pairp(s) {
			return alCat("Link error: trait method ", m, " of trait ", alTail(alHead(ms)), " (in ", nth(i, paths), ") collides with ", alTail(s), " in ", nth(alHead(s), paths))
		} else if (j >= 0) {
			return alCat("Link error: trait method ", m, " of trait ", alTail(alHead(ms)), " (in ", nth(i, paths), ") collides with the definition of ", m, " in ", nth(j, paths))
		} else {
			return xalXifTraitCollideUnit(alTail(ms), i, owners, mowners, iowners, sowners, paths)
		}
	}
}

// Trait methods resolve by head name in every unit that sees the trait, so a method named like a function another
// unit defines (a struct or ADT helper, a typed or untyped public function), like a user macro of any wave in any
// unit (`mowners`), like an unqualified top-level import (`iowners`) or like a module-scope binding a module body
// calls (`sowners`) would capture calls. Rejects every such pair across the whole manifest, independent of which
// interfaces each unit pulls.
func xalXifTraitCollideCheckWith(imap XalIdxVecMap, sums XalVecList, n int64, paths XalStrList, mowners map[string]int64, iowners map[string]int64, sowners map[string]any) any {
	owners := xalXifOwnerMap(0, n, imap, sums, map[any]any{})
	return xalXifTraitCollideLoop(0, n, imap, owners, mowners, iowners, sowners, paths)
}

// Wrapper for `xal-xif-trait-collide-check-with` with no unqualified import or module-scope owners.
func xalXifTraitCollideCheck(imap XalIdxVecMap, sums XalVecList, n int64, paths XalStrList, mowners map[string]int64) any {
	return xalXifTraitCollideCheckWith(imap, sums, n, paths, mowners, map[any]any{}, map[any]any{})
}

// Walks every unit's trait records for `xal-xif-trait-collide-check-with`.
func xalXifTraitCollideLoop(i int64, n int64, imap XalIdxVecMap, owners map[string]XalIntList, mowners map[string]int64, iowners map[string]int64, sowners map[string]any, paths XalStrList) any {
	if (i >= n) {
		return nil
	} else {
		e := xalXifTraitCollideUnit(
			xalXifTraitMethodsOf(alAt(alGet(imap, i), 1), nil),
			i,
			owners,
			mowners,
			iowners,
			sowners,
			paths,
		)
		if alTruthy(e) {
			return e
		} else {
			return xalXifTraitCollideLoop(alWrap((i + 1)), n, imap, owners, mowners, iowners, sowners, paths)
		}
	}
}

// Tests whether any unit's interface declares a trait.
func xalXifAnyTraitP(i int64, n int64, imap XalIdxVecMap) bool {
	if (i >= n) {
		return nil
	} else if (!(xalXifTraitMethodsOf(alAt(alGet(imap, i), 1), nil) == nil)) {
		return true
	} else {
		return xalXifAnyTraitP(alWrap((i + 1)), n, imap)
	}
}

// Lowercase names of the top-level `defmacro` forms of parsed source forms.
func xalMacroNamesLoop(forms []any, acc XalStrList) XalStrList {
	if (!pairp(forms)) {
		return acc
	} else if (pairp(alHead(forms)) &&
		symbolp(alHead(alHead(forms))) &&
		(!(alHead(alHead(forms)) == nil)) &&
		alEqual(stringDowncase(alStr(alHead(alHead(forms)))), "defmacro") &&
		pairp(alTail(alHead(forms))) &&
		symbolp(alHead(alTail(alHead(forms)))) &&
		(!(alHead(alTail(alHead(forms))) == nil))) {
		return xalMacroNamesLoop(
			alTail(forms),
			alCons(stringDowncase(alStr(alHead(alTail(alHead(forms))))), acc),
		)
	} else {
		return xalMacroNamesLoop(alTail(forms), acc)
	}
}

// Top-level `defmacro` names of one unit source (nil when it mentions none or does not parse: its compile reports
// that), after any `#!` line; uses `xal-may-have-defmacro-p` so uppercase and `|...|`-escaped spellings are caught.
func xalSrcMacroNames(src string) XalStrList {
	if (!alTruthy(xalMayHaveDefmacroP(src))) {
		return nil
	} else {
		n := alLen(src)
		r := tryParseLisp(alSub(src, xalSkipShebang(src, n), n))
		if alEq(alAt(r, 0), alSym("ok")) {
			return xalMacroNamesLoop(alAt(r, 1), nil)
		} else {
			panic("non-exhaustive")
		}
	}
}

// Merges all `(name -> unit-idx)` entries from `src` into `dst`.
func xalMergeOwnerMap(src map[string]int64, dst map[string]int64) map[string]int64 {
	if (alLen(src) == 0) {
		return dst
	} else {
		return xalMergeOwnerKeys(mapKeys(src), src, dst)
	}
}

// Parses the authenticated leading `;; xao-xme-meta: ((macs...) (imps...))` line of an `.xme` file, returning
// `(macs . imps)` or `nil` when missing or malformed.
func xalParseXmeMeta(txt string) any {
	if (!(alTruthy(stringEqAt(txt, 0, ";; xao-xme-meta: ")))) {
		return nil
	} else {
		nl := bytesFindByte(txt, 17, 10)
		if (nl < 0) {
			return nil
		} else {
			r := tryParseLisp(alSub(txt, 17, nl))
			if (alEq(alAt(r, 0), alSym("ok")) && pairp(alAt(r, 1)) && (alTail(alAt(r, 1)) == nil)) {
				hdr := alHead(alAt(r, 1))
				if (pairp(hdr) &&
					pairp(alTail(hdr)) &&
					(alTail(alTail(hdr)) == nil) &&
					alTruthy(xalXifStrListP(alHead(hdr))) &&
					alTruthy(xalXifStrListP(alHead(alTail(hdr))))) {
					return alCons(alHead(hdr), alHead(alTail(hdr)))
				} else {
					return nil
				}
			} else {
				return nil
			}
		}
	}
}

// Records each `(xao-pre-item <uid> (defmacro <name> ...))` of a parsed macro prelude into `acc`.
func xalPreludeMacroOwnersLoop(items []any, nUnits int64, acc map[string]int64) map[string]int64 {
	if (!pairp(items)) {
		return acc
	} else {
		it := alHead(items)
		if (pairp(it) &&
			symbolp(alHead(it)) &&
			(!(alHead(it) == nil)) &&
			alEqual(stringDowncase(alStr(alHead(it))), "xao-pre-item") &&
			pairp(alTail(it)) &&
			numberp(alHead(alTail(it))) &&
			(alHead(alTail(it)) >= 0) &&
			(alHead(alTail(it)) < nUnits) &&
			pairp(alTail(alTail(it))) &&
			(alTail(alTail(alTail(it))) == nil)) {
			form := nth(2, it)
			if (pairp(form) &&
				symbolp(alHead(form)) &&
				(!(alHead(form) == nil)) &&
				alEqual(stringDowncase(alStr(alHead(form))), "defmacro") &&
				pairp(alTail(form)) &&
				symbolp(nth(1, form)) &&
				(!(nth(1, form) == nil))) {
				return xalPreludeMacroOwnersLoop(
					alTail(items),
					nUnits,
					alPut(acc, stringDowncase(alStr(nth(1, form))), alHead(alTail(it))),
				)
			} else {
				return xalPreludeMacroOwnersLoop(alTail(items), nUnits, acc)
			}
		} else {
			return xalPreludeMacroOwnersLoop(alTail(items), nUnits, acc)
		}
	}
}

// Adds every macro from the extracted manifest prelude `pre-txt` (wave-generated macros included) to `acc`.
func xalPreludeMacroOwners(preTxt string, nUnits int64, acc map[string]int64) map[string]int64 {
	if (alLen(preTxt) == 0) {
		return acc
	} else {
		r := tryParseLisp(preTxt)
		if alEq(alAt(r, 0), alSym("ok")) {
			return xalPreludeMacroOwnersLoop(alAt(r, 1), nUnits, acc)
		} else {
			return acc
		}
	}
}

// Macro owner map of the unit sources: each top-level `defmacro` name to the index of a unit defining it. Read only
// when some unit declares a trait.
// !caps: !fs-ro
func xalMacroOwnerMap(paths XalStrList, i int64, acc map[string]int64) any {
	if (paths == nil) {
		return acc
	} else {
		src := readFile(alHead(paths))
		return xalMacroOwnerMap(
			alTail(paths),
			alWrap((i + 1)),
			func() any { if stringp(src) { return xalPutOwner(xalSrcMacroNames(src), i, acc) }; return acc }(),
		)
	}
}

// Records every `(__xa_mod_meta mname exps ...)` export list from one unit's XIF1 metas into `acc`.
func xalXifModExpsOf(ms XalStrList, acc map[string]XalStrList) map[string]XalStrList {
	if (ms == nil) {
		return acc
	} else {
		m := alHead(ms)
		r := func() any { if alTruthy(stringEqAt(m, 0, "(__xa_mod_meta")) { return tryParseLisp(m) }; return nil }()
		f := func() any { if ((!(r == nil)) && alEq(alAt(r, 0), alSym("ok")) && pairp(alAt(r, 1))) { return alHead(alAt(r, 1)) }; return nil }()
		return xalXifModExpsOf(
			alTail(ms),
			func() any { if (pairp(f) && (xalListLen(f) == 6) && stringp(nth(1, f)) && alTruthy(xalXifStrListP(nth(2, f)))) { return alPut(acc, stringDowncase(nth(1, f)), nth(2, f)) }; return acc }(),
		)
	}
}

// Collects `module-name -> exported-names` from all units' XIF1 metas in `imap`.
func xalImapModExports(i int64, n int64, imap XalIdxVecMap, acc map[string]XalStrList) map[string]XalStrList {
	if (i >= n) {
		return acc
	} else {
		return xalImapModExports(alWrap((i + 1)), n, imap, xalXifModExpsOf(alAt(alGet(imap, i), 1), acc))
	}
}

// Records every `(mname exps ...)` entry of `(xao-pre-mods (...))` into `acc`.
func xalPreModEntries(ents []any, acc map[string]XalStrList) map[string]XalStrList {
	if (!pairp(ents)) {
		return acc
	} else {
		e := alHead(ents)
		return xalPreModEntries(
			alTail(ents),
			func() any { if (pairp(e) && (xalListLen(e) == 5) && stringp(nth(0, e)) && alTruthy(xalXifStrListP(nth(1, e)))) { return alPut(acc, stringDowncase(nth(0, e)), nth(1, e)) }; return acc }(),
		)
	}
}

// Adds module export lists carried in `(xao-pre-mods ...)` of a parsed macro prelude into `acc`.
func xalPreludeModExportsLoop(items []any, acc map[string]XalStrList) map[string]XalStrList {
	if (!pairp(items)) {
		return acc
	} else {
		it := alHead(items)
		if (pairp(it) &&
			symbolp(alHead(it)) &&
			(!(alHead(it) == nil)) &&
			alEqual(stringDowncase(alStr(alHead(it))), "xao-pre-mods") &&
			pairp(alTail(it)) &&
			(alTail(alTail(it)) == nil) &&
			pairp(alHead(alTail(it)))) {
			return xalPreludeModExportsLoop(alTail(items), xalPreModEntries(alHead(alTail(it)), acc))
		} else {
			return xalPreludeModExportsLoop(alTail(items), acc)
		}
	}
}

// Collects module export lists from `pre-txt` (covering macro-only modules omitted from `.xme` XIFs).
func xalPreludeModExports(preTxt string, acc map[string]XalStrList) map[string]XalStrList {
	if (alLen(preTxt) == 0) {
		return acc
	} else {
		r := tryParseLisp(preTxt)
		if alEq(alAt(r, 0), alSym("ok")) {
			return xalPreludeModExportsLoop(alAt(r, 1), acc)
		} else {
			return acc
		}
	}
}

// Lowercases symbol elements of an `(import m :only (...))` list onto `acc`.
func xalSymNamesLower(xs []any, acc XalStrList) XalStrList {
	if (!pairp(xs)) {
		return acc
	} else if (symbolp(alHead(xs)) && (!(alHead(xs) == nil))) {
		return xalSymNamesLower(alTail(xs), alCons(stringDowncase(alStr(alHead(xs))), acc))
	} else {
		return xalSymNamesLower(alTail(xs), acc)
	}
}

// Prepends all elements of `xs` onto `acc`.
func xalStrPrepend(xs XalStrList, acc XalStrList) XalStrList {
	if (xs == nil) {
		return acc
	} else {
		return xalStrPrepend(alTail(xs), alCons(alHead(xs), acc))
	}
}

// Scans `(import <mod> ...)` options, returning `(has-as has-only . only-syms)`.
func xalImportOpts(opts []any, hasAs bool, hasOnly bool, onlySyms []any) any {
	if (!pairp(opts)) {
		return alCons(hasAs, alCons(hasOnly, onlySyms))
	} else if (symbolp(alHead(opts)) && (!(alHead(opts) == nil)) && pairp(alTail(opts))) {
		k := stringDowncase(alStr(alHead(opts)))
		if alEqual(k, ":as") {
			return xalImportOpts(alTail(alTail(opts)), true, hasOnly, onlySyms)
		} else if alEqual(k, ":only") {
			return xalImportOpts(alTail(alTail(opts)), hasAs, true, alHead(alTail(opts)))
		} else {
			return xalImportOpts(alTail(opts), hasAs, hasOnly, onlySyms)
		}
	} else {
		return xalImportOpts(alTail(opts), hasAs, hasOnly, onlySyms)
	}
}

// `(name . "imported <mod>/<name>")` of each name the unqualified `(import ...)` clauses of a module body bind.
func xalModImportNames(body []any, modExps map[string]XalStrList, acc []any) []any {
	if (!pairp(body)) {
		return acc
	} else {
		f := alHead(body)
		return xalModImportNames(
			alTail(body),
			modExps,
			func() any {
				if (alEqual(xalFormHead(f), "import") &&
					pairp(alTail(f)) &&
					symbolp(alHead(alTail(f))) &&
					(!(alHead(alTail(f)) == nil))) {
					tname := stringDowncase(alStr(alHead(alTail(f))))
					op := xalImportOpts(alTail(alTail(f)), nil, nil, nil)
					names := func() any {
						if alTruthy(alHead(op)) {
							return nil
						} else if alTruthy(alHead(alTail(op))) {
							return xalSymNamesLower(alTail(alTail(op)), nil)
						} else {
							return alMapGetOr(modExps, tname, nil)
						}
					}()
					return xalImportedDescs(names, tname, acc)
				} else {
					return acc
				}
			}(),
		)
	}
}

// Pairs each name of `names` with its `imported <mod>/<name>` description.
func xalImportedDescs(names XalStrList, tname string, acc []any) []any {
	if (names == nil) {
		return acc
	} else {
		return xalImportedDescs(
			alTail(names),
			tname,
			alCons(alCons(alHead(names), alCat("imported ", tname, "/", alHead(names))), acc),
		)
	}
}

// Enforce that every module and struct/data/type name across the manifest is defined by at most one unit.
func xalXifDupCheck(i int64, n int64, imap XalIdxVecMap, paths XalStrList, seen XalIntMap) any {
	if (i >= n) {
		return nil
	} else {
		r := xalXifDupMetas(alAt(alGet(imap, i), 1), i, paths, seen)
		if alTruthy(alHead(r)) {
			return alHead(r)
		} else {
			return xalXifDupCheck(alWrap((i + 1)), n, imap, paths, alTail(r))
		}
	}
}

// Index XIF1 trigger tokens to the list of unit indices that provide matching struct/data metadata.
func xalXifIndexTrigs(trigs XalStrList, idx int64, tmap map[string]XalIntList) map[string]XalIntList {
	if (trigs == nil) {
		return tmap
	} else {
		return xalXifIndexTrigs(
			alTail(trigs),
			idx,
			alPut(tmap, alHead(trigs), alCons(idx, alMapGetOr(tmap, alHead(trigs), nil))),
		)
	}
}

// Index XIF1 typed/unique function signatures by full name and by module prefix (supporting hierarchical modules a/b/fn).
func xalXifIndexSigs(sigs XalVecList, idx int64, smap XalVecMap, msmap map[string]XalStrList) []any {
	if (sigs == nil) {
		return []any{smap, msmap}
	} else {
		sg := alHead(sigs)
		nm := alAt(sg, 0)
		sl := xalXifLastSlash(nm, 0, alLen(nm), -1)
		nms := func() any { if (sl > 0) { return alPut(msmap, alSub(nm, 0, sl), alCons(nm, alMapGetOr(msmap, alSub(nm, 0, sl), nil))) }; return msmap }()
		return xalXifIndexSigs(alTail(sigs), idx, alPut(smap, nm, []any{idx, alAt(sg, 1), alAt(sg, 2)}), nms)
	}
}

// Build the cross-module trigger, signature, and module-prefix maps across all loaded XIF1 interfaces.
func xalXifIndexLoop(i int64, n int64, imap XalIdxVecMap, tmap map[string]XalIntList, smap XalVecMap, msmap map[string]XalStrList) []any {
	if (i >= n) {
		return []any{tmap, smap, msmap}
	} else {
		rec := alGet(imap, i)
		tm2 := xalXifIndexTrigs(alAt(rec, 0), i, tmap)
		sm := xalXifIndexSigs(alAt(rec, 2), i, smap, msmap)
		return xalXifIndexLoop(alWrap((i + 1)), n, imap, tm2, alAt(sm, 0), alAt(sm, 1))
	}
}

// Interface context vec: 0:imap 1:trig-map 2:sig-map 3:module-prefix sig-name map 4:stdlib-override set
func xalXifContext(imap XalIdxVecMap, n int64, ovr XalStrSet) []any {
	ix := xalXifIndexLoop(0, n, imap, map[any]any{}, map[any]any{}, map[any]any{})
	return []any{imap, alAt(ix, 0), alAt(ix, 1), alAt(ix, 2), ovr}
}

// Lowercased user top-level definition names that shadow a stdlib export (`std` = gmap0 keys), so callers in
// other units stop treating them as the read-only builtin borrows (`xif-ustd` items, U4).
func xalStdlibOverrides(sums XalVecList, std XalIntMap, acc XalStrSet) XalStrSet {
	if (sums == nil) {
		return acc
	} else {
		tbin := alAt(alHead(sums), 4)
		return xalStdlibOverrides(alTail(sums), std, xalStdlibOverridesBin(tbin, 0, alLen(tbin), std, acc))
	}
}

// Add every name of one packed `top-ord` table (u32-length name + u32 arity) that is also a stdlib export.
func xalStdlibOverridesBin(tbin string, pos int64, n int64, std XalIntMap, acc XalStrSet) XalStrSet {
	if (pos >= n) {
		return acc
	} else {
		nm, p1 := xalReadStrAt(tbin, pos)
		low := stringDowncase(nm)
		return xalStdlibOverridesBin(
			tbin,
			alWrap((p1 + 4)),
			n,
			std,
			func() any { if alHas(std, low) { return alPut(acc, low, true) }; return acc }(),
		)
	}
}

// Arity map of generated/typed names so unqualified siblings resolve as externs
func xalXifSeedGmap(names XalStrList, smap XalVecMap, gmap XalIntMap) XalIntMap {
	if (names == nil) {
		return gmap
	} else {
		nm := alHead(names)
		return xalXifSeedGmap(
			alTail(names),
			smap,
			func() any { if alHas(gmap, nm) { return gmap }; return alPut(gmap, nm, alAt(alGet(smap, nm), 1)) }(),
		)
	}
}

// Collect the set of signature names defined by the current unit so it never imports its own XIF stubs.
func xalXifSelfNames(sigs XalVecList, acc XalStrSet) XalStrSet {
	if (sigs == nil) {
		return acc
	} else {
		return xalXifSelfNames(alTail(sigs), alPut(acc, alAt(alHead(sigs), 0), true))
	}
}

// Record all sibling unit indices (excluding self) triggered by a referenced symbol.
func xalXifAddIdxs(idxs XalIntList, self int64, mods XalIdxSet) XalIdxSet {
	if (idxs == nil) {
		return mods
	} else {
		return xalXifAddIdxs(
			alTail(idxs),
			self,
			func() any { if (alHead(idxs) == self) { return mods }; return alPut(mods, alHead(idxs), true) }(),
		)
	}
}

// Record a referenced sibling XIF1 signature name when owned by a different unit.
func xalXifAddSig(nm string, self int64, smap XalVecMap, sigs XalStrSet) XalStrSet {
	rec := alGet(smap, nm)
	if (alTruthy(rec) && (!(alAt(rec, 0) == self))) {
		return alPut(sigs, nm, true)
	} else {
		return sigs
	}
}

// Record all sibling XIF1 signature names exported by an imported module.
func xalXifAddSigNames(names XalStrList, self int64, smap XalVecMap, sigs XalStrSet) XalStrSet {
	if (names == nil) {
		return sigs
	} else {
		return xalXifAddSigNames(alTail(names), self, smap, xalXifAddSig(alHead(names), self, smap, sigs))
	}
}

// Look up unit indices triggered by `tok` (also matching the base type name when `tok` carries a `!` uniqueness prefix).
func xalXifTrigIdxs(tok string, tmap map[string]XalIntList) XalIntList {
	hit := alMapGetOr(tmap, tok, nil)
	if ((hit == nil) && (alLen(tok) > 1) && (alAt(tok, 0) == 33)) {
		return alMapGetOr(tmap, alSub(tok, 1, alLen(tok)), nil)
	} else {
		return hit
	}
}

// Scan a unit's external candidate tokens to find which sibling XIF1 metas and typed signatures it depends on.
func xalXifScanCands(cbin string, pos int64, n int64, self int64, ictx []any, mods XalIdxSet, sigs XalStrSet) []any {
	if (pos >= n) {
		return []any{mods, sigs}
	} else {
		tok, np := xalReadStrAt(cbin, pos)
		return xalXifScanCands(
			cbin,
			np,
			n,
			self,
			ictx,
			xalXifAddIdxs(xalXifTrigIdxs(tok, alAt(ictx, 1)), self, mods),
			xalXifAddSig(tok, self, alAt(ictx, 2), sigs),
		)
	}
}

// Scan locally-defined symbol tokens against the XIF1 trigger map only so sibling type/struct/data metas stay visible.
func xalXifScanMetaTrigs(pbin string, pos int64, n int64, self int64, tmap map[string]XalIntList, mods XalIdxSet) XalIdxSet {
	if (pos >= n) {
		return mods
	} else {
		tok, np := xalReadStrAt(pbin, pos)
		return xalXifScanMetaTrigs(
			pbin,
			np,
			n,
			self,
			tmap,
			xalXifAddIdxs(xalXifTrigIdxs(tok, tmap), self, mods),
		)
	}
}

// Scan a unit's imported module names to include their 'mod:<m>' metadata triggers and exported XIF1 signatures.
func xalXifScanImports(ibin string, pos int64, n int64, self int64, ictx []any, mods XalIdxSet, sigs XalStrSet) []any {
	if (pos >= n) {
		return []any{mods, sigs}
	} else {
		m, np := xalReadStrAt(ibin, pos)
		return xalXifScanImports(
			ibin,
			np,
			n,
			self,
			ictx,
			xalXifAddIdxs(alMapGetOr(alAt(ictx, 1), alCat("mod:", m), nil), self, mods),
			xalXifAddSigNames(alMapGetOr(alAt(ictx, 3), m, nil), self, alAt(ictx, 2), sigs),
		)
	}
}

// Format all referenced sibling units' metadata S-expressions into (xif-meta ...) entries.
func xalXifMetaItems(idxs XalIntList, imap XalIdxVecMap, acc XalStrList) XalStrList {
	if (idxs == nil) {
		return acc
	} else {
		return xalXifMetaItems(alTail(idxs), imap, xalXifMetaItemsOne(alAt(alGet(imap, alHead(idxs)), 1), acc))
	}
}

// Wrap each public raw metadata S-expression from one sibling unit in an '(xif-meta ...)' form, skipping linker-only private __xa_data_base reservations.
func xalXifMetaItemsOne(metas XalStrList, acc XalStrList) XalStrList {
	if (metas == nil) {
		return acc
	} else if alTruthy(stringEqAt(alHead(metas), 0, "(__xa_data_base")) {
		return xalXifMetaItemsOne(alTail(metas), acc)
	} else {
		return xalXifMetaItemsOne(alTail(metas), alCons(alCat("(xif-meta ", alHead(metas), ")\n"), acc))
	}
}

// Format sorted referenced sibling signatures into '(xif-sig "<name>" <arity> <stub>)' entries with escaped string literals.
func xalXifSigItems(names XalStrList, smap XalVecMap, acc XalStrList) XalStrList {
	if (names == nil) {
		return acc
	} else {
		r := alGet(smap, alHead(names))
		return xalXifSigItems(
			alTail(names),
			smap,
			alCons(bytesConcat([]any{"(xif-sig ", formatSexp(alHead(names)), " ", alStr(alAt(r, 1)), " ", alAt(r, 2), ")\n"}), acc),
		)
	}
}

// Pair each fixnum unit index with a dummy value so xal-sort-by-car-fx can sort indices.
func xalXifPairs(xs XalIntList, acc []XalIntPair) []XalIntPair {
	if (xs == nil) {
		return acc
	} else {
		return xalXifPairs(alTail(xs), alCons(alCons(alHead(xs), 0), acc))
	}
}

// Extract the sorted fixnum unit indices back out of dummy-paired tuples.
func xalXifCars[A any, B any](xs []struct{ Head A; Tail B }, acc []A) []A {
	if (xs == nil) {
		return reverse(acc)
	} else {
		return xalXifCars(alTail(xs), alCons(alHead(alHead(xs)), acc))
	}
}

// Sort a list of unit indices ascending for deterministic XIF1 metadata ordering and cache keys.
func xalXifSortFx(xs XalIntList) XalIntList {
	return xalXifCars(xalSortByCarFx(xalXifPairs(xs, nil)), nil)
}

// Explicit-stack walk collecting the lowercased names of every non-nil symbol in a parsed S-expression.
func xalXifSymsLoop(stk any, acc XalStrList) XalStrList {
	if (stk == nil) {
		return acc
	} else {
		x := alHead(stk)
		if pairp(x) {
			return xalXifSymsLoop(alCons(alHead(x), alCons(alTail(x), alTail(stk))), acc)
		} else if (symbolp(x) && (!(x == nil))) {
			return xalXifSymsLoop(alTail(stk), alCons(stringDowncase(alStr(x)), acc))
		} else {
			return xalXifSymsLoop(alTail(stk), acc)
		}
	}
}

// The same walk, also taking string atoms as names. A Wave-T9C trait or impl record spells its trait, its
// target type and its methods as strings, and they are exactly the triggers of every unit that declares or
// implements that trait, so pulling one of those records must pull all of them: a unit that sees only some
// of the program's impls would dispatch differently depending on manifest order.
func xalXifSymsStrLoop(stk any, acc XalStrList) XalStrList {
	if (stk == nil) {
		return acc
	} else {
		x := alHead(stk)
		if pairp(x) {
			return xalXifSymsStrLoop(alCons(alHead(x), alCons(alTail(x), alTail(stk))), acc)
		} else if (symbolp(x) && (!(x == nil))) {
			return xalXifSymsStrLoop(alTail(stk), alCons(stringDowncase(alStr(x)), acc))
		} else if (stringp(x) && (alLen(x) > 0)) {
			return xalXifSymsStrLoop(alTail(stk), alCons(stringDowncase(x), acc))
		} else {
			return xalXifSymsStrLoop(alTail(stk), acc)
		}
	}
}

// Trigger tokens of one pulled metadata or stub text: symbols everywhere, and the string-spelled names of a
// Wave-T9C trait or impl record as well.
func xalXifMetaTrigSyms(txt string) XalStrList {
	r := tryParseLisp(txt)
	if (!(alEq(alAt(r, 0), alSym("ok")))) {
		return nil
	} else if (alTruthy(stringEqAt(txt, 0, "(__xa_trait_meta")) ||
		alTruthy(stringEqAt(txt, 0, "(__xa_impl_meta"))) {
		return xalXifSymsStrLoop([]any{alAt(r, 1)}, nil)
	} else {
		return xalXifSymsLoop([]any{alAt(r, 1)}, nil)
	}
}

// Seed the transitive meta closure with the stub text of every pulled sibling signature and the metas of
// every sibling unit a direct trigger already pulled.
func xalXifClosureSeed(snames XalStrList, smap XalVecMap, idxs XalIntList, imap XalIdxVecMap, acc XalStrList) XalStrList {
	if (!(snames == nil)) {
		return xalXifClosureSeed(
			alTail(snames),
			smap,
			idxs,
			imap,
			alCons(alAt(alGet(smap, alHead(snames)), 2), acc),
		)
	} else if (!(idxs == nil)) {
		return xalXifClosureSeed(
			nil,
			smap,
			alTail(idxs),
			imap,
			append(alAt(alGet(imap, alHead(idxs)), 1), acc),
		)
	} else {
		return acc
	}
}

// Pull each not-yet-pulled sibling unit (never self) providing a trigger, queueing its metas; returns (mods . texts).
func xalXifClosureIdxs(idxs XalIntList, self int64, imap XalIdxVecMap, mods XalIdxSet, texts XalStrList) any {
	if (idxs == nil) {
		return alCons(mods, texts)
	} else if ((alHead(idxs) == self) || alHas(mods, alHead(idxs))) {
		return xalXifClosureIdxs(alTail(idxs), self, imap, mods, texts)
	} else {
		return xalXifClosureIdxs(
			alTail(idxs),
			self,
			imap,
			alPut(mods, alHead(idxs), true),
			append(alAt(alGet(imap, alHead(idxs)), 1), texts),
		)
	}
}

// Resolve every symbol token against the trigger map, pulling the units that define them; returns (mods . texts).
func xalXifClosureAdd(toks XalStrList, self int64, ictx []any, mods XalIdxSet, texts XalStrList) any {
	if (toks == nil) {
		return alCons(mods, texts)
	} else {
		r := xalXifClosureIdxs(xalXifTrigIdxs(alHead(toks), alAt(ictx, 1)), self, alAt(ictx, 0), mods, texts)
		return xalXifClosureAdd(alTail(toks), self, ictx, alHead(r), alTail(r))
	}
}

// Worklist closure: a type alias, struct, or data name mentioned by a pulled stub or meta pulls its defining
// unit's metas too, so a `!T` alias defined in a third unit still expands in the caller's stubs (U7).
func xalXifMetaClosure(texts XalStrList, self int64, ictx []any, mods XalIdxSet) XalIdxSet {
	if (texts == nil) {
		return mods
	} else {
		r := xalXifClosureAdd(xalXifMetaTrigSyms(alHead(texts)), self, ictx, mods, alTail(texts))
		return xalXifMetaClosure(alTail(r), self, ictx, alHead(r))
	}
}

// Collect the caller's external references that some user unit defines over a stdlib export (U4).
func xalXifUstdScan(cbin string, pos int64, n int64, ovr XalStrSet, acc XalStrSet) XalStrSet {
	if (pos >= n) {
		return acc
	} else {
		tok, np := xalReadStrAt(cbin, pos)
		return xalXifUstdScan(
			cbin,
			np,
			n,
			ovr,
			func() any { if alHas(ovr, stringDowncase(tok)) { return alPut(acc, tok, true) }; return acc }(),
		)
	}
}

// Format `(xif-ustd "<name>")` items: the named stdlib function is a sibling unit's user definition.
func xalXifUstdItems(names XalStrList, acc XalStrList) XalStrList {
	if (names == nil) {
		return acc
	} else {
		return xalXifUstdItems(
			alTail(names),
			alCons(bytesConcat([]any{"(xif-ustd ", formatSexp(alHead(names)), ")\n"}), acc),
		)
	}
}

// Metadata texts of a set of pulled sibling units, in index order.
func xalXifModsMetas(idxs XalIntList, imap XalIdxVecMap, acc XalStrList) XalStrList {
	if (idxs == nil) {
		return acc
	} else {
		return xalXifModsMetas(alTail(idxs), imap, append(alAt(alGet(imap, alHead(idxs)), 1), acc))
	}
}

// Add the mangled impl-helper names of one `__xa_impl_meta` text that some sibling unit actually defines.
func xalXifImplNamesOf(m string, smap XalVecMap, acc XalStrSet) XalStrSet {
	r := tryParseLisp(m)
	if (!(alEq(alAt(r, 0), alSym("ok")))) {
		return acc
	} else {
		fs := alAt(r, 1)
		f := func() any { if pairp(fs) { return alHead(fs) }; return nil }()
		if (pairp(f) && (xalListLen(f) >= 4)) {
			return xalXifImplNamesLoop(nth(3, f), smap, acc)
		} else {
			return acc
		}
	}
}

// Collect each `("<method>" "<mangled>")` pair's mangled name that the manifest's signature map knows.
func xalXifImplNamesLoop(ps any, smap XalVecMap, acc XalStrSet) XalStrSet {
	if (!pairp(ps)) {
		return acc
	} else {
		p := alHead(ps)
		nm := func() any { if (pairp(p) && pairp(alTail(p)) && stringp(nth(1, p))) { return nth(1, p) }; return nil }()
		return xalXifImplNamesLoop(
			alTail(ps),
			smap,
			func() any { if (alTruthy(nm) && alHas(smap, nm)) { return alPut(acc, nm, true) }; return acc }(),
		)
	}
}

// Fold every `__xa_impl_meta` of the pulled sibling units into the set of mangled impl-helper names.
func xalXifImplNames(metas XalStrList, smap XalVecMap, acc XalStrSet) XalStrSet {
	if (metas == nil) {
		return acc
	} else {
		return xalXifImplNames(
			alTail(metas),
			smap,
			func() any { if alTruthy(stringEqAt(alHead(metas), 0, "(__xa_impl_meta")) { return xalXifImplNamesOf(alHead(metas), smap, acc) }; return acc }(),
		)
	}
}

// Encode a sorted name list the way a unit's candidate-reference binary does (u32 length, then bytes).
func xalXifNamesBin(names XalStrList, acc XalStrList) string {
	if (names == nil) {
		return bytesConcat(reverse(acc))
	} else {
		return xalXifNamesBin(alTail(names), alCons(alCat(bytesU32(alLen(alHead(names))), alHead(names)), acc))
	}
}

// Sibling units whose metas module `self` pulls (direct triggers from external and locally-pruned tokens, imports, and
// the transitive meta closure), the sorted sibling signature names it references, and the mangled Wave-T9C impl-helper
// names those units publish: `(vec mods snames impl-bin)`. A unit that calls a trait method never spells an impl
// helper, because Pass B rewrites the call to one only after the linker has fixed the unit's externs and stubs, so
// those names are added here or the direct dispatch would reach an undeclared symbol.
func xalXifModsFor(self int64, cbin string, pbin string, ibin string, ictx []any) []any {
	r1 := xalXifScanCands(cbin, 0, alLen(cbin), self, ictx, map[any]any{}, map[any]any{})
	m1 := func() any { if (alLen(pbin) == 0) { return alAt(r1, 0) }; return xalXifScanMetaTrigs(pbin, 0, alLen(pbin), self, alAt(ictx, 1), alAt(r1, 0)) }()
	r2 := func() any { if (alLen(ibin) == 0) { return []any{m1, alAt(r1, 1)} }; return xalXifScanImports(ibin, 0, alLen(ibin), self, ictx, m1, alAt(r1, 1)) }()
	snames := xalSortStrList(mapKeys(alAt(r2, 1)))
	seed := xalXifClosureSeed(snames, alAt(ictx, 2), mapKeys(alAt(r2, 0)), alAt(ictx, 0), nil)
	mods := xalXifMetaClosure(seed, self, ictx, alAt(r2, 0))
	impls := xalSortStrList(
		mapKeys(
			xalXifImplNames(
				xalXifModsMetas(xalXifSortFx(mapKeys(mods)), alAt(ictx, 0), nil),
				alAt(ictx, 2),
				map[any]any{},
			),
		),
	)
	return []any{
		mods,
		func() any { if (impls == nil) { return snames }; return xalSortStrList(append(impls, snames)) }(),
		func() any { if (impls == nil) { return "" }; return xalXifNamesBin(impls, nil) }(),
	}
}

// Only the `(xif-meta ...)` items module `self`'s compile receives (or "" when none), the input of interface phase 2.
func xalXifMetaTextFor(self int64, cbin string, pbin string, ibin string, ictx []any) string {
	mods := alAt(xalXifModsFor(self, cbin, pbin, ibin, ictx), 0)
	mItems := func() any { if (xalListLen(mapKeys(mods)) == 0) { return nil }; return xalXifMetaItems(xalXifSortFx(mapKeys(mods)), alAt(ictx, 0), nil) }()
	if (mItems == nil) {
		return ""
	} else {
		return bytesConcat(alCons("(", append(reverse(mItems), []any{")\n"})))
	}
}

// Interface item text for module `self` (or "" when it references no sibling interface names)
func xalXifTextFor(self int64, cbin string, pbin string, ibin string, ictx []any) string {
	return xalXifTextOf(xalXifModsFor(self, cbin, pbin, ibin, ictx), cbin, ictx)
}

// Interface item text from an already computed `xal-xif-mods-for` result, so a caller that also needs its
// impl-helper names pays for the closure once.
func xalXifTextOf(ms []any, cbin string, ictx []any) string {
	mods := alAt(ms, 0)
	snames := alAt(ms, 1)
	ustd := xalXifUstdScan(cbin, 0, alLen(cbin), alAt(ictx, 4), map[any]any{})
	if ((xalListLen(mapKeys(mods)) == 0) && (snames == nil) && (xalListLen(mapKeys(ustd)) == 0)) {
		return ""
	} else {
		midx := xalXifSortFx(mapKeys(mods))
		mItems := xalXifMetaItems(midx, alAt(ictx, 0), nil)
		sItems := xalXifSigItems(snames, alAt(ictx, 2), nil)
		uItems := xalXifUstdItems(xalSortStrList(mapKeys(ustd)), nil)
		if ((mItems == nil) && (sItems == nil) && (uItems == nil)) {
			return ""
		} else {
			return bytesConcat(alCons("(", append(reverse(mItems), append(reverse(sItems), append(reverse(uItems), []any{")\n"})))))
		}
	}
}

// Drop extern entries shadowed by a unit's own XIF1-declared generated or typed definitions.
func xalXifDropSelf[V any](exts []struct{ Head string; Tail V }, selfNames XalStrSet, acc []struct{ Head string; Tail V }) []struct{ Head string; Tail V } {
	if (exts == nil) {
		return reverse(acc)
	} else {
		return xalXifDropSelf(
			alTail(exts),
			selfNames,
			func() any { if alHas(selfNames, alHead(alHead(exts))) { return acc }; return alCons(alHead(exts), acc) }(),
		)
	}
}

// Combine per-unit structural declaration hashes into one manifest-wide hash for cache coherence.
func xalCollectGlobalDeclsH16(sums XalVecList, hasAny bool, acc XalStrList) string {
	if (sums == nil) {
		if alTruthy(hasAny) {
			return xalHash16Multi(reverse(acc))
		} else {
			return ""
		}
	} else {
		dbin := alAt(alHead(sums), 7)
		return xalCollectGlobalDeclsH16(
			alTail(sums),
			alOr(hasAny, func() any { return (alLen(dbin) > 0) }),
			alCons(dbin, acc),
		)
	}
}

// Fold an ASCII uppercase byte to lowercase during fast defmacro prescanning.
func xalMacTolower(c int64) int64 {
	if ((c >= 65) && (c <= 90)) {
		return alWrap((c + 32))
	} else {
		return c
	}
}

// Check whether a byte terminates a Lisp symbol token during defmacro prescanning.
func xalMacDelimP(c int64) bool {
	return ((c <= 32) ||
		(c == 40) ||
		(c == 41) ||
		(c == 59) ||
		(c == 34) ||
		(c == 39) ||
		(c == 44) ||
		(c == 96))
}

// Skip from ';' to the end of the line during defmacro prescanning using vectorized byte search.
func xalMacSkipCmt(s string, i int64, n int64) int64 {
	nl := bytesFindByte(s, i, 10)
	if (nl < 0) {
		return n
	} else {
		return nl
	}
}

// Skip a double-quoted string literal (respecting backslash escapes) during defmacro prescanning.
func xalMacSkipStr(s string, i int64, n int64) int64 {
	if (i >= n) {
		return n
	} else {
		c := alAt(s, i)
		if (c == 34) {
			return alWrap((i + 1))
		} else if ((c == 92) && (alWrap((i + 1)) < n)) {
			return xalMacSkipStr(s, alWrap((i + 2)), n)
		} else {
			return xalMacSkipStr(s, alWrap((i + 1)), n)
		}
	}
}

// Test whether index i begins a delimiter-terminated case-insensitive 'defmacro' keyword.
func xalMacMatchAtP(s string, i int64, n int64) bool {
	return ((alWrap((i + 8)) <= n) &&
		(xalMacTolower(alAt(s, i)) == 100) &&
		(xalMacTolower(alAt(s, alWrap((i + 1)))) == 101) &&
		(xalMacTolower(alAt(s, alWrap((i + 2)))) == 102) &&
		(xalMacTolower(alAt(s, alWrap((i + 3)))) == 109) &&
		(xalMacTolower(alAt(s, alWrap((i + 4)))) == 97) &&
		(xalMacTolower(alAt(s, alWrap((i + 5)))) == 99) &&
		(xalMacTolower(alAt(s, alWrap((i + 6)))) == 114) &&
		(xalMacTolower(alAt(s, alWrap((i + 7)))) == 111) &&
		((alWrap((i + 8)) == n) || alTruthy(xalMacDelimP(alAt(s, alWrap((i + 8)))))))
}

// Decode a backslash escape inside a '|...|' escaped symbol during defmacro prescanning.
func xalMacBarUnesc(c int64) int64 {
	if (c == 110) {
		return 10
	} else if (c == 116) {
		return 9
	} else if (c == 114) {
		return 13
	} else if (c == 34) {
		return 34
	} else if (c == 92) {
		return 92
	} else {
		return c
	}
}

// Return the expected lowercase ASCII byte at offset pos of 'defmacro'.
func xalMacDefmacroByte(pos int64) int64 {
	if (pos == 0) {
		return 100
	} else if (pos == 1) {
		return 101
	} else if (pos == 2) {
		return 102
	} else if (pos == 3) {
		return 109
	} else if (pos == 4) {
		return 97
	} else if (pos == 5) {
		return 99
	} else if (pos == 6) {
		return 114
	} else if (pos == 7) {
		return 111
	} else {
		return -1
	}
}

// Scan a '|...|' escaped symbol token to test whether its unescaped spelling is 'defmacro'.
func xalMacScanBar(s string, idx int64, n int64, pos int64, ok bool) struct{ Head bool; Tail int64 } {
	if (idx >= n) {
		return alCons(nil, n)
	} else {
		c := alAt(s, idx)
		if (c == 124) {
			return alCons(alAnd(ok, func() any { return (pos == 8) }), alWrap((idx + 1)))
		} else if (c == 92) {
			if (alWrap((idx + 1)) >= n) {
				return alCons(nil, n)
			} else {
				uc := xalMacBarUnesc(alAt(s, alWrap((idx + 1))))
				nok := alAnd(ok, func() any { return ((pos < 8) && (xalMacTolower(uc) == xalMacDefmacroByte(pos))) })
				return xalMacScanBar(s, alWrap((idx + 2)), n, alWrap((pos + 1)), nok)
			}
		} else {
			nok := alAnd(ok, func() any { return ((pos < 8) && (xalMacTolower(c) == xalMacDefmacroByte(pos))) })
			return xalMacScanBar(s, alWrap((idx + 1)), n, alWrap((pos + 1)), nok)
		}
	}
}

// Lexically scan source text (skipping comments and strings) for any plain or '|...|'-escaped defmacro.
func xalMayHaveDefmacroLoop(s string, i int64, n int64, prevDelim bool) bool {
	if (i >= n) {
		return nil
	} else {
		c := alAt(s, i)
		if (c == 59) {
			return xalMayHaveDefmacroLoop(s, xalMacSkipCmt(s, alWrap((i + 1)), n), n, true)
		} else if (c == 34) {
			return xalMayHaveDefmacroLoop(s, xalMacSkipStr(s, alWrap((i + 1)), n), n, true)
		} else if (alTruthy(prevDelim) && (c == 124)) {
			res := xalMacScanBar(s, alWrap((i + 1)), n, 0, true)
			if alTruthy(alHead(res)) {
				return true
			} else {
				return xalMayHaveDefmacroLoop(s, alTail(res), n, true)
			}
		} else if alTruthy(xalMacDelimP(c)) {
			return xalMayHaveDefmacroLoop(s, alWrap((i + 1)), n, true)
		} else if (alTruthy(prevDelim) && alTruthy(xalMacMatchAtP(s, i, n))) {
			return true
		} else {
			return xalMayHaveDefmacroLoop(s, alWrap((i + 1)), n, nil)
		}
	}
}

// Rule out ordinary macro-free units with native byte search before the exact lexical scan.
// A vertical bar keeps the slow path: escapes can spell defmacro without that byte substring.
// local
func xalMayHaveDefmacroP(s *string) bool {
	return (alTruthy(s) &&
		((bytesFindByte(s, 0, 124) >= 0) || (stringFind(stringDowncase(s), "defmacro", 0) >= 0)) &&
		alTruthy(func() any {
			n := alLen(s)
			return xalMayHaveDefmacroLoop(s, xalSkipShebang(s, n), n, true)
		}()))
}

// Check all TOCTOU-verified manifest sources (reusing in-memory src-map when present) to see if any unit contains a defmacro.
// !caps: (!fs-ro !try)
func xalAnyHasDefmacroLoopWith(fstats any, srcMap any) (any, any) {
	if (fstats == nil) {
		return nil, nil
	} else {
		fs := alHead(fstats)
		idx := alAt(fs, 0)
		p := alAt(fs, 1)
		h16 := alAt(fs, 4)
		cached := func() any { if alTruthy(srcMap) { return alGet(srcMap, idx) }; return nil }()
		src := alOr(cached, func() any { return xalReadMatchingSource(p, h16) })
		if (src == nil) {
			return nil, alCat("Source changed during XAO build: ", p)
		} else if alTruthy(xalMayHaveDefmacroP(src)) {
			return true, nil
		} else {
			return xalAnyHasDefmacroLoopWith(alTail(fstats), srcMap)
		}
	}
}

// Check all TOCTOU-verified manifest sources to see if any unit contains a defmacro.
// !caps: (!fs-ro !try)
func xalAnyHasDefmacroLoop(fstats any) any {
	return xalAnyHasDefmacroLoopWith(fstats, nil)
}

// Read every manifest unit source (verified against its scan-time SHA-256), returning the digests and sources in order.
// !caps: (!fs-ro !try)
func xalPackageUnitSrcsLoop(fstats XalVecList, shasRev XalStrList, srcsRev XalStrList) (any, any, any) {
	if (fstats == nil) {
		return reverse(shasRev), reverse(srcsRev), nil
	} else {
		fs := alHead(fstats)
		p := alAt(fs, 1)
		h16 := alAt(fs, 4)
		src := xalReadMatchingSource(p, h16)
		if (src == nil) {
			return nil, nil, alCat("Source changed during XAO build: ", p)
		} else {
			return xalPackageUnitSrcsLoop(alTail(fstats), alCons(h16, shasRev), alCons(src, srcsRev))
		}
	}
}

// Extract all lowercase macro names defined inside parsed XAO macro prelude items, returning nil on non-standard items.
func xalPreludeMacroNamesLoop(items any, acc any) any {
	if (items == nil) {
		return acc
	} else {
		it := alHead(items)
		if (pairp(it) && symbolp(alHead(it))) {
			tag := stringDowncase(alStr(alHead(it)))
			if (alEqual(tag, "xao-pre-item") &&
				pairp(alTail(it)) &&
				pairp(alTail(alTail(it))) &&
				(alTail(alTail(alTail(it))) == nil)) {
				form := nth(2, it)
				if (pairp(form) &&
					symbolp(alHead(form)) &&
					alEqual(stringDowncase(alStr(alHead(form))), "defmacro") &&
					pairp(alTail(form)) &&
					symbolp(nth(1, form))) {
					return xalPreludeMacroNamesLoop(alTail(items), alPut(acc, stringDowncase(alStr(nth(1, form))), true))
				} else {
					return xalPreludeMacroNamesLoop(alTail(items), acc)
				}
			} else if (alEqual(tag, "xao-pre-alias") ||
				(alEqual(tag, "xao-pre-types") && pairp(alTail(it)) && (alTail(alTail(it)) == nil))) {
				return xalPreludeMacroNamesLoop(alTail(items), acc)
			} else {
				return nil
			}
		} else {
			return nil
		}
	}
}

// Parse cached macro prelude text into a lowercase macro-name set, or return nil to force conservative full expansion.
// !caps: !try
func xalPreludeMacroNames(preTxt any) any {
	pr := xalDupParse(preTxt)
	if alTruthy(alHead(pr)) {
		return xalPreludeMacroNamesLoop(alTail(pr), map[any]any{})
	} else {
		return nil
	}
}

// Conservatively scan a unit's source for defmacro/module/import/__xam_*/escapes/control bytes or any macro name in pmset.
func xalUnitNeedsMexpLoop(s any, i any, n any, pmset any) any {
	if (i >= n) {
		return nil
	} else {
		c := alAt(s, i)
		if ((c == 32) || (c == 10) || (c == 9) || (c == 13)) {
			return xalUnitNeedsMexpLoop(s, bytesSkipWs(s, alWrap((i + 1))), n, pmset)
		} else if (c < 32) {
			return true
		} else if (c == 59) {
			return xalUnitNeedsMexpLoop(s, xalMacSkipCmt(s, alWrap((i + 1)), n), n, pmset)
		} else if (c == 34) {
			return xalUnitNeedsMexpLoop(s, xalMacSkipStr(s, alWrap((i + 1)), n), n, pmset)
		} else if ((c == 124) || (c == 92)) {
			return true
		} else if alTruthy(xalPrescanDelimP(c)) {
			return xalUnitNeedsMexpLoop(s, alWrap((i + 1)), n, pmset)
		} else {
			e := xalPrescanAtomEnd(s, i, n)
			if ((e < n) &&
				((alAt(s, e) == 124) ||
					(alAt(s, e) == 92) ||
					((alAt(s, e) < 32) && (!((alAt(s, e) == 9) || (alAt(s, e) == 10) || (alAt(s, e) == 13)))))) {
				return true
			} else {
				tok := stringDowncase(alSub(s, i, e))
				tl := alLen(tok)
				if (alEqual(tok, "defmacro") || alEqual(tok, "module") || alEqual(tok, "import")) {
					return true
				} else if ((tl >= 6) && alTruthy(stringEqAt(tok, 0, "__xam_"))) {
					return true
				} else if alHas(pmset, tok) {
					return true
				} else {
					return xalUnitNeedsMexpLoop(s, e, n, pmset)
				}
			}
		}
	}
}

// Return true if a unit may require xa-xao-expand-unit against prelude macro set pmset (nil pmset forces conservative true).
func xalUnitNeedsMexpP(src any, pmset any) any {
	if ((pmset == nil) || (src == nil)) {
		return true
	} else {
		n := alLen(src)
		return xalUnitNeedsMexpLoop(src, xalSkipShebang(src, n), n, pmset)
	}
}

// Compute the content-addressed cache path ('xme_<sha256>.xme') for one macro-expanded unit.
func xalXmePath(cacheDir string, compKey string, idx int64, srcSha string, preSha string) string {
	return xalPathJoin(
		cacheDir,
		alCat("xme_", xalSha256MultiHex([]any{compKey, "xme3", alStr(idx), srcSha, preSha}), ".xme"),
	)
}

// Probe HMAC-authenticated .xme expanded units (skipping provably no-op units) and enqueue parallel 'mexp' jobs for misses.
// !caps: (!fs-ro !try)
func xalXmeCollectLoop(fstats XalVecList, srcShas XalStrList, srcs XalStrList, pmset any, prePath string, preSha string, compKey string, cacheDir string, compilerBin string, secret string, queued XalStrSet, jobsRev XalVecList, entriesRev []any) (any, any) {
	if (fstats == nil) {
		return reverse(jobsRev), reverse(entriesRev)
	} else {
		fs := alHead(fstats)
		idx := alAt(fs, 0)
		p := alAt(fs, 1)
		sz := alAt(fs, 2)
		h16 := alAt(fs, 4)
		srcSha := alHead(srcShas)
		src := alHead(srcs)
		if (!(alTruthy(xalUnitNeedsMexpP(src, pmset)))) {
			return xalXmeCollectLoop(
				alTail(fstats),
				alTail(srcShas),
				alTail(srcs),
				pmset,
				prePath,
				preSha,
				compKey,
				cacheDir,
				compilerBin,
				secret,
				queued,
				jobsRev,
				alCons(alCons(nil, fs), entriesRev),
			)
		} else {
			xp := xalXmePath(cacheDir, compKey, idx, srcSha, preSha)
			need := ((!(alHas(queued, xp))) && (!(alTruthy(xalAuthenticP(secret, xp)))))
			queued2 := func() any { if alTruthy(need) { return alPut(queued, xp, true) }; return queued }()
			jobs2 := func() any {
				if alTruthy(need) {
					return alCons([]any{
						alSym("mexp"),
						compilerBin,
						p,
						prePath,
						[]any{cacheDir, idx, h16, srcSha, preSha, compKey},
						xp,
						sz,
						secret,
					}, jobsRev)
				} else {
					return jobsRev
				}
			}()
			return xalXmeCollectLoop(
				alTail(fstats),
				alTail(srcShas),
				alTail(srcs),
				pmset,
				prePath,
				preSha,
				compKey,
				cacheDir,
				compilerBin,
				secret,
				queued2,
				jobs2,
				alCons(alCons(true, xp), entriesRev),
			)
		}
	}
}

// Authenticate and hash cached .xme expanded units while collecting per-unit wave-defined macro and unqualified
// import owners from each authenticated `.xme` header and passing skipped no-op unit fstats through directly.
// !caps: (!fs-ro !try)
func xalXmeLoadFstats(entries []any, secret string, idx int64, pathsRev XalStrList, fstatsRev XalVecList, mowners map[string]int64, iowners map[string]int64) (any, any, any, any, any) {
	if (entries == nil) {
		return reverse(pathsRev), reverse(fstatsRev), mowners, iowners, nil
	} else {
		ent := alHead(entries)
		if (alHead(ent) == nil) {
			fs := alTail(ent)
			return xalXmeLoadFstats(
				alTail(entries),
				secret,
				alWrap((idx + 1)),
				alCons(alAt(fs, 1), pathsRev),
				alCons(fs, fstatsRev),
				mowners,
				iowners,
			)
		} else {
			xp := alTail(ent)
			txt := xalReadAuthentic(secret, xp)
			if (txt == nil) {
				return nil, nil, map[any]any{}, map[any]any{}, alCat("Cannot read cached macro expansion: ", xp)
			} else {
				meta := xalParseXmeMeta(txt)
				if (meta == nil) {
					return nil, nil, map[any]any{}, map[any]any{}, alCat("Malformed cached macro expansion metadata: ", xp)
				} else {
					return xalXmeLoadFstats(
						alTail(entries),
						secret,
						alWrap((idx + 1)),
						alCons(xp, pathsRev),
						alCons([]any{idx, xp, alLen(txt), 0, xalHash16(txt)}, fstatsRev),
						xalPutOwner(alHead(meta), idx, mowners),
						xalPutOwner(alTail(meta), idx, iowners),
					)
				}
			}
		}
	}
}

// When any manifest file has a defmacro, extract and cache the shared macro prelude (.xmp) and expand only affected units in parallel (.xme), reusing src-map when no macros exist; returns (values eff-paths eff-fstats eff-src-map pre-txt xme-mowners xme-iowners err).
// !caps: (!io !fs !exec !actors !try)
func xalPrepareMacroFstatsWith(userPaths any, fstats any, srcMap any, compKey any, cacheDir any, compilerBin any, secret any, nw any) any {
	hasMac, herr := xalAnyHasDefmacroLoopWith(fstats, srcMap)
	if alTruthy(herr) {
		return alValues(nil, nil, nil, "", map[any]any{}, map[any]any{}, herr)
	} else if (hasMac == nil) {
		return alValues(userPaths, fstats, srcMap, "", map[any]any{}, map[any]any{}, nil)
	} else {
		effP, effF, preTxt, xmeM, xmeI, err := xalPrepareMacroFstats(userPaths, fstats, compKey, cacheDir, compilerBin, secret, nw)
		return alValues(effP, effF, nil, preTxt, xmeM, xmeI, err)
	}
}

// Path of the authenticated memo of the macro prelude extracted from one exact ordered list of unit sources: the
// extraction is a pure function of the compiler and those sources, so a plan miss over unchanged sources (warm objects)
// skips re-parsing every unit in a compiler process.
func xalPreludeMemoPath(cacheDir string, compKey string, srcShas XalStrList) string {
	return xalPathJoin(
		cacheDir,
		alCat("xmq_", xalSha256MultiHex(alCons(compKey, alCons("xmpq1", srcShas))), ".xmq"),
	)
}

// Package the unit sources (one quoted string per unit, in manifest order) as the macro-prelude extractor's input.
func xalPackageAllSrc(srcs XalStrList, acc XalStrList) string {
	if (srcs == nil) {
		return bytesConcat(reverse(acc))
	} else {
		return xalPackageAllSrc(alTail(srcs), alCons("\n", alCons(formatSexp(alHead(srcs)), acc)))
	}
}

// Run the compiler's whole-manifest macro-prelude extraction over the packaged unit sources, returning
// (values prelude-text nil) or (values nil error).
// !caps: (!fs !exec !try)
func xalExtractMacroPrelude(srcs XalStrList, compilerBin string, cacheDir string, ts string) (any, any) {
	allTmp := xalPathJoin(cacheDir, alCat(".tmp_mall_", ts, ".aln"))
	preTmp := xalPathJoin(cacheDir, alCat(".tmp_mpre_out_", ts, ".aln"))
	wr := xaTry(
		func() any {
			return bytesWriteFile(xalPackageAllSrc(srcs, nil), allTmp, 420)
		},
	)
	if (!(alEq(alAt(wr, 0), alSym("ok")))) {
		sysUnlink(allTmp)
		return nil, alCat("Failed writing macro prelude input: ", alAt(wr, 1))
	} else {
		res := sysExec(
			[]any{
				compilerBin,
				"--call",
				"xa-xao-macro-prelude-srcs",
				"--aln-file-arg",
				allTmp,
				"--format-program",
				"--out",
				preTmp,
			},
			"",
		)
		rc := alHead(res)
		sysUnlink(allTmp)
		if (!(rc == 0)) {
			sysUnlink(preTmp)
			return nil, bytesConcat(
				[]any{
					"Compiler failed extracting manifest macro prelude (rc=",
					alStr(rc),
					"):\nstdout: ",
					xalTailStr(alHead(alTail(res)), 800),
					"\nstderr: ",
					xalTailStr(nth(2, res), 800),
				},
			)
		} else {
			st := sysStat(preTmp)
			if ((st == nil) || (alHead(st) < 0)) {
				sysUnlink(preTmp)
				return nil, "Compiler produced no macro prelude output"
			} else {
				rd := func() any {
					if (alHead(st) == 0) {
						return []any{alSym("ok"), ""}
					} else {
						return xaTry(
							func() any {
								return readFile(preTmp)
							},
						)
					}
				}()
				sysUnlink(preTmp)
				if (!(alEq(alAt(rd, 0), alSym("ok")))) {
					return nil, alCat("Failed reading macro prelude output: ", alAt(rd, 1))
				} else if (!(alEq(alAt(tryParseLisp(alAt(rd, 1)), 0), alSym("ok")))) {
					return nil, "Compiler produced malformed manifest macro prelude"
				} else {
					return alAt(rd, 1), nil
				}
			}
		}
	}
}

// Cache the extracted prelude (.xmp) and expand only the units that use its macros (.xme), in parallel.
// !caps: (!io !fs !exec !actors !try)
func xalMacroFstatsFromPrelude(preTxt string, userPaths XalStrList, fstats XalVecList, srcShas XalStrList, srcs XalStrList, compKey string, cacheDir string, compilerBin string, secret string, nw int64, ts string) (any, any, any, any, any, any) {
	if (alLen(preTxt) == 0) {
		return userPaths, fstats, "", map[any]any{}, map[any]any{}, nil
	} else {
		preSha := xalSha256MultiHex([]any{compKey, "xmac2", preTxt})
		prePath := xalPathJoin(cacheDir, alCat("xmp_", preSha, ".xmp"))
		existingPre := xalReadAuthentic(secret, prePath)
		preRes := func() any {
			if ((!(existingPre == nil)) && alEqual(existingPre, preTxt)) {
				return []any{alSym("ok"), true}
			} else {
				return xaTry(
					func() any {
						return xalAtomicWriteAuthTs(secret, preTxt, prePath, 420, "xmp", ts)
					},
				)
			}
		}()
		if (!(alEq(alAt(preRes, 0), alSym("ok")))) {
			xalCleanupAtomicTmps(prePath, "xmp", ts)
			return nil, nil, "", map[any]any{}, map[any]any{}, alCat("Failed writing macro prelude cache: ", prePath, " (", alAt(preRes, 1), ")")
		} else if (!(alTruthy(alAt(preRes, 1)))) {
			return nil, nil, "", map[any]any{}, map[any]any{}, alCat("Failed writing macro prelude cache: ", prePath)
		} else {
			pmset := xalPreludeMacroNames(preTxt)
			jobs, entries := xalXmeCollectLoop(
	fstats,
	srcShas,
	srcs,
	pmset,
	prePath,
	preSha,
	compKey,
	cacheDir,
	compilerBin,
	secret,
	map[any]any{},
	nil,
	nil,
)
			jerr := xalRunCompileJobs(jobs, nw)
			if alTruthy(jerr) {
				return nil, nil, "", map[any]any{}, map[any]any{}, jerr
			} else {
				effPaths, effFstats, xmeM, xmeI, lerr := xalXmeLoadFstats(entries, secret, 0, nil, nil, map[any]any{}, map[any]any{})
				if alTruthy(lerr) {
					return nil, nil, "", map[any]any{}, map[any]any{}, lerr
				} else {
					return effPaths, effFstats, preTxt, xmeM, xmeI, nil
				}
			}
		}
	}
}

// When any manifest file has a defmacro, extract (or reuse the memoized) shared macro prelude (.xmp) and expand only
// affected units in parallel (.xme).
// !caps: (!io !fs !exec !actors !try)
func xalPrepareMacroFstats(userPaths XalStrList, fstats XalVecList, compKey string, cacheDir string, compilerBin string, secret string, nw int64) any {
	hasMac, herr := xalAnyHasDefmacroLoop(fstats)
	if alTruthy(herr) {
		return alValues(nil, nil, "", map[any]any{}, map[any]any{}, herr)
	} else if (hasMac == nil) {
		return alValues(userPaths, fstats, "", map[any]any{}, map[any]any{}, nil)
	} else {
		srcShas, srcs, cerr := xalPackageUnitSrcsLoop(fstats, nil, nil)
		if alTruthy(cerr) {
			return alValues(nil, nil, "", map[any]any{}, map[any]any{}, cerr)
		} else {
			ts := alStr(sysTimeNs())
			memoPath := xalPreludeMemoPath(cacheDir, compKey, srcShas)
			memo := xalReadAuthentic(secret, memoPath)
			if (!(memo == nil)) {
				return xalMacroFstatsFromPrelude(
					memo,
					userPaths,
					fstats,
					srcShas,
					srcs,
					compKey,
					cacheDir,
					compilerBin,
					secret,
					nw,
					ts,
				)
			} else {
				preTxt, perr := xalExtractMacroPrelude(srcs, compilerBin, cacheDir, ts)
				if alTruthy(perr) {
					return alValues(nil, nil, "", map[any]any{}, map[any]any{}, perr)
				} else {
					mw := xaTry(
						func() any {
							return xalAtomicWriteAuthTs(secret, preTxt, memoPath, 420, "xmq", ts)
						},
					)
					if (alEq(alAt(mw, 0), alSym("ok")) && alTruthy(alAt(mw, 1))) {
						_ = nil
					} else {
						xalCleanupAtomicTmps(memoPath, "xmq", ts)
					}
					return xalMacroFstatsFromPrelude(
						preTxt,
						userPaths,
						fstats,
						srcShas,
						srcs,
						compKey,
						cacheDir,
						compilerBin,
						secret,
						nw,
						ts,
					)
				}
			}
		}
	}
}

// Compute each unit's obj-id, externs + XIF1 slice, and content cache key, keeping authenticated hit .xao2 bytes in raws-map and queuing parallel 'user' compile jobs for misses.
// !caps: (!fs-ro !try)
func xalPlanUserObjs(origPaths any, paths any, hashes any, sizes any, sums any, idx any, compilerBin any, compilerKey any, cacheDir any, secret any, gmap any, umap any, cmap any, modSigMap any, globalDeclsH16 any, ictx any, tgtTag any, usedIds any, x2pathsRev any, jobsRev any, uhits any, umisses any, rawsMap any) any {
	if (paths == nil) {
		return []any{reverse(x2pathsRev), reverse(jobsRev), uhits, umisses, rawsMap}
	} else {
		origPath := alHead(origPaths)
		srcPath := alHead(paths)
		srcH16 := alHead(hashes)
		srcSz := alHead(sizes)
		sum := alHead(sums)
		baseId := alCat("o", xalHash8(origPath), "_")
		objId := func() any { if alHas(usedIds, baseId) { return alCat(baseId, alStr(idx), "_") }; return baseId }()
		nused := alPut(usedIds, objId, true)
		cbin := alAt(sum, 5)
		pbin := alAt(sum, 10)
		ibin := alAt(sum, 6)
		xms := xalXifModsFor(idx, cbin, pbin, ibin, ictx)
		xcbin := func() any { if (alLen(alAt(xms, 2)) == 0) { return cbin }; return alCat(cbin, alAt(xms, 2)) }()
		extsRaw := func() any {
			if (alLen(ibin) == 0) {
				return xalCollectExternsBin(xcbin, 0, alLen(xcbin), gmap, umap, cmap, nil)
			} else {
				selfSigs := xalCollectTbinSet(alAt(sum, 4), 0, alLen(alAt(sum, 4)), map[any]any{})
				var em0 XalUniqAnyMap = xalCollectExternsMap(xcbin, 0, alLen(xcbin), gmap, umap, cmap, map[any]any{})
				em1 := xalCollectImportExterns(ibin, 0, alLen(ibin), modSigMap, selfSigs, em0)
				return xalMapToAlist(mapKeys(em1), em1, nil)
			}
		}()
		selfrec := alGet(alAt(ictx, 0), idx)
		exts := xalSortByCarStr(xalXifDropSelf(extsRaw, xalXifSelfNames(alAt(selfrec, 2), map[any]any{}), nil))
		extBytes := alCat(xalFormatExterns(exts), xalXifItemsWithPins(xalXifTextOf(xms, cbin, ictx), xalXifPinFor(ictx, idx)))
		keyParts := func() any { if (alLen(globalDeclsH16) == 0) { return []any{compilerKey, "xif5", objId, srcH16, extBytes} }; return []any{compilerKey, "xif5", objId, srcH16, extBytes, globalDeclsH16} }()
		key16 := xalHash16Multi(keyParts)
		rawStem := xalStripExt(xalPathBasename(origPath))
		stem := xalSafeStem(rawStem, alCat("eng", alStr(idx)))
		x2path := xalPathJoin(cacheDir, alCat(stem, "_", key16, ".xao2"))
		rawHit := xalReadAuthentic(secret, x2path)
		if alTruthy(rawHit) {
			return xalPlanUserObjs(
				alTail(origPaths),
				alTail(paths),
				alTail(hashes),
				alTail(sizes),
				alTail(sums),
				alWrap((idx + 1)),
				compilerBin,
				compilerKey,
				cacheDir,
				secret,
				gmap,
				umap,
				cmap,
				modSigMap,
				globalDeclsH16,
				ictx,
				tgtTag,
				nused,
				alCons(x2path, x2pathsRev),
				jobsRev,
				alWrap((uhits + 1)),
				umisses,
				alPut(rawsMap, x2path, rawHit),
			)
		} else {
			tcMode := func() any { if pairp(tgtTag) { return alTail(tgtTag) }; return "" }()
			realTgt := func() any { if pairp(tgtTag) { return alHead(tgtTag) }; return tgtTag }()
			job := []any{
				alSym("user"),
				compilerBin,
				srcPath,
				objId,
				[]any{stem, extBytes, cacheDir, idx, srcH16, origPath, realTgt, tcMode},
				x2path,
				srcSz,
				secret,
			}
			return xalPlanUserObjs(
				alTail(origPaths),
				alTail(paths),
				alTail(hashes),
				alTail(sizes),
				alTail(sums),
				alWrap((idx + 1)),
				compilerBin,
				compilerKey,
				cacheDir,
				secret,
				gmap,
				umap,
				cmap,
				modSigMap,
				globalDeclsH16,
				ictx,
				tgtTag,
				nused,
				alCons(x2path, x2pathsRev),
				alCons(job, jobsRev),
				uhits,
				alWrap((umisses + 1)),
				rawsMap,
			)
		}
	}
}

// Plan all manifest user .xao2 objects using merged signatures, module index, global decl hash, and XIF1 context, returning hit raw bytes in raws-map.
// !caps: (!fs-ro !try)
func xalPlanAllObjs(origPaths any, paths any, hashes any, sizes any, sums any, cfg any, rawsMap any) (any, any, any, any, any) {
	gmap := alAt(cfg, 3)
	umap := alAt(cfg, 4)
	cmap := alAt(cfg, 5)
	tgtTag := alVecGetOr(cfg, 8, nil)
	modSigMap := xalBuildModSigMap(sums, gmap, umap, cmap)
	gdecls := xalCollectGlobalDeclsH16(sums, nil, nil)
	r := xalPlanUserObjs(
		origPaths,
		paths,
		hashes,
		sizes,
		sums,
		0,
		alAt(cfg, 0),
		alAt(cfg, 1),
		alAt(cfg, 2),
		alAt(cfg, 6),
		gmap,
		umap,
		cmap,
		modSigMap,
		gdecls,
		alAt(cfg, 7),
		tgtTag,
		map[any]any{},
		nil,
		nil,
		0,
		0,
		rawsMap,
	)
	return alAt(r, 0), alAt(r, 1), alAt(r, 2), alAt(r, 3), alAt(r, 4)
}

// Convert nanoseconds to rounded tenths of a millisecond for build timing summaries.
func xalNsToMs10(ns int64) int64 {
	return alWrap(alDiv(alWrap((ns + 50000)), 100000))
}

// Format tenths of a millisecond as '<whole>.<frac>'.
func xalFmtMs10(ms10 int64) string {
	return alCat(alStr(alWrap(alDiv(ms10, 10))), ".", alStr(alMod(ms10, 10)))
}

// Clean up an unused preflight staging directory when a build aborts before ELF publication.
// !caps: !exec
func xalCleanupStageInfo(stageInfo any) any {
	if (alTruthy(stageInfo) && alEq(alAt(stageInfo, 0), alSym("stage"))) {
		return xalRmEmptyStage(alAt(stageInfo, 1))
	} else {
		return nil
	}
}

// Abort a build: drop the preflight staging dir (if any) and return `(values nil err)`.
// local
// !caps: !exec
func xalFailStaged(stageInfo any, err any) (any, any) {
	xalCleanupStageInfo(stageInfo)
	return nil, err
}

// Shared load+link tail for both plan-hit fast path and full incremental build path
// !caps: (!io !fs !exec !actors !try)
func xalFinishBuildStaged(allX2s any, verifiedRaws any, rawsMap any, meta any, tTot0 any, scanNs any, compNs any, stageInfo any) (any, any) {
	outElf := alAt(meta, 0)
	manifestPath := alAt(meta, 1)
	compilerBin := alAt(meta, 2)
	cacheDir := alAt(meta, 3)
	nUser := alAt(meta, 4)
	includeStdlib := alAt(meta, 5)
	hits := alAt(meta, 6)
	missesTot := alAt(meta, 7)
	uhits := alAt(meta, 8)
	umisses := alAt(meta, 9)
	rtHit := alAt(meta, 10)
	stdHit := alAt(meta, 11)
	nw := alAt(meta, 12)
	bssSize := alAt(meta, 13)
	tLoad0 := sysTimeNs()
	effStage := func() any { if (alTruthy(stageInfo) && alEq(alAt(stageInfo, 0), alSym("priv"))) { return []any{alSym("priv"), alAt(stageInfo, 1), alStr(sysTimeNs())} }; return stageInfo }()
	loaded, lerr := xalLoadXao2SeqMap(alAt(meta, 14), allX2s, verifiedRaws, rawsMap, nil)
	if alTruthy(lerr) {
		return xalFailStaged(stageInfo, lerr)
	} else {
		rtObj := alPut(alHead(loaded), 2, true)
		allObjs := alCons(rtObj, alTail(loaded))
		loadNs := alWrap((sysTimeNs() - tLoad0))
		tLink0 := sysTimeNs()
		lstats, lkerr := xalLinkXaoObjectsStaged(allObjs, outElf, bssSize, nw, effStage)
		if alTruthy(lkerr) {
			return xalFailStaged(stageInfo, lkerr)
		} else {
			linkNs := alWrap((sysTimeNs() - tLink0))
			totNs := alWrap((sysTimeNs() - tTot0))
			return []any{
				outElf,
				manifestPath,
				compilerBin,
				cacheDir,
				xalListLen(allObjs),
				nUser,
				includeStdlib,
				hits,
				missesTot,
				uhits,
				umisses,
				rtHit,
				stdHit,
				xalNsToMs10(scanNs),
				xalNsToMs10(compNs),
				xalNsToMs10(loadNs),
				xalNsToMs10(linkNs),
				xalNsToMs10(totNs),
				alAt(lstats, 1),
				alAt(lstats, 2),
				alAt(lstats, 3),
				alAt(lstats, 5),
				alAt(lstats, 6),
				alAt(lstats, 7),
				alAt(lstats, 8),
			}, nil
		}
	}
}

// Main incremental build entry: returns (values stats-vec err-or-nil)
// Reap temp files orphaned by a killed link: ONLY regular, user-owned, non-symlink files named
// `.tmp_*` directly inside the validated cache dir and older than ALIEN_XAO_TMP_AGE_MIN minutes
// (default 60; a non-numeric value falls back to 60). Live links keep their temps younger than that.
func xalReapStaleTmpsScript() string {
	return alCat("age=${ALIEN_XAO_TMP_AGE_MIN:-60}; case \"$age\" in ''|*[!0-9]*) age=60;; esac; ", "if xp_bsd; then (cd -P -- \"$directory\" && /usr/bin/find . ! -name . -prune -type f -user \"$me\" ", "-name '.tmp_*' -mmin \"+$age\" -exec /bin/rm -f -- {} +) 2>/dev/null || true; else ", "/usr/bin/find \"$directory\" -ignore_readdir_race -mindepth 1 -maxdepth 1 -type f -user \"$me\" ", "-name '.tmp_*' -mmin \"+$age\" -delete 2>/dev/null || true; fi; ")
}

// Remove cache files of the pre-SHA-256 formats (exact names this tool used to generate, never produced by
// the current formats): `_sigs_v1..v5.bin`, `_plan_v1.bin`, `<stem>_<16 hex>.xao2` (current objects carry a 64-hex
// key, so the last `_` is followed by 64 hex digits and cannot match), `xif_<16 hex>.xif`, `xme_<16 hex>.xme`.
// Every file this tool ever wrote carries an HMAC sidecar `<file>.mac`, so a name match alone is not enough: an
// old-format file is removed ONLY together with its regular, user-owned, non-symlink sidecar (look-alike user files
// without a sidecar stay), and an old-format sidecar whose data file is gone is removed as an orphan.
// Regular, user-owned, non-symlink files directly inside the validated cache dir only.
func xalReapOldFormatScript() string {
	return alCat("(if xp_bsd; then cd -P -- \"$directory\" || exit 1; set -- -E . ! -name . -prune -type f -user \"$me\"; else ", "set -- \"$directory\" -ignore_readdir_race -mindepth 1 -maxdepth 1 -type f -user \"$me\" -regextype posix-extended; fi; ", "/usr/bin/find \"$@\" -regex '.*/(_sigs_v[1-5][.]bin|_plan_v1[.]bin|[^/]+_[0-9a-f]{16}[.]xao2|xif_[0-9a-f]{16}[.]xif|xme_[0-9a-f]{16}[.]xme)([.]mac)?' ", "-exec /bin/sh -c 'for f; do case \"$f\" in ", "*.mac) d=${f%.mac}; if [ ! -e \"$d\" ] && [ ! -L \"$d\" ]; then /bin/rm -f -- \"$f\"; fi;; ", "*) m=\"$f.mac\"; if [ -f \"$m\" ] && [ ! -L \"$m\" ] && [ -O \"$m\" ]; then /bin/rm -f -- \"$f\" \"$m\"; fi;; ", "esac; done' _ {} +) 2>/dev/null || true; ")
}

// Return true if string `s` contains `rem` consecutive lowercase hex bytes starting at `i`.
func xalHexRunP(s any, i any, rem any) any {
	if (rem <= 0) {
		return true
	} else {
		b := alAt(s, i)
		if (((b >= 48) && (b <= 57)) || ((b >= 97) && (b <= 102))) {
			return xalHexRunP(s, alWrap((i + 1)), alWrap((rem - 1)))
		} else {
			return nil
		}
	}
}

// Return true if `s` has `_<16 lowercase hex>` immediately before `end` (matching legacy 16-hex cache keys, not 64-hex SHA-256 keys).
func xalLegacyHex16BeforeP(s any, end any) any {
	return alAnd(
		(end >= 18),
		func() any {
			return alAnd(
				(alAt(s, alWrap((end - 17))) == 95),
				func() any {
					return xalHexRunP(s, alWrap((end - 16)), 16)
				},
			)
		},
	)
}

// Test whether a filename matches a pre-SHA-256 legacy cache file (_sigs_v1..5, _plan_v1, or _<16 hex>.{xao2,xif,xme}[.mac]).
func xalMayBeLegacyEntryP(name any) any {
	n := alLen(name)
	if ((n >= 12) &&
		alTruthy(stringEqAt(name, 0, "_sigs_v")) &&
		(alAt(name, 7) >= 49) &&
		(alAt(name, 7) <= 53)) {
		return true
	} else if ((n >= 12) && alTruthy(stringEqAt(name, 0, "_plan_v1.bin"))) {
		return true
	} else if ((n >= 23) && alTruthy(stringEqAt(name, alWrap((n - 5)), ".xao2"))) {
		return xalLegacyHex16BeforeP(name, alWrap((n - 5)))
	} else if ((n >= 27) && alTruthy(stringEqAt(name, alWrap((n - 9)), ".xao2.mac"))) {
		return xalLegacyHex16BeforeP(name, alWrap((n - 9)))
	} else if ((n >= 22) && alTruthy(stringEqAt(name, alWrap((n - 4)), ".xif"))) {
		return xalLegacyHex16BeforeP(name, alWrap((n - 4)))
	} else if ((n >= 26) && alTruthy(stringEqAt(name, alWrap((n - 8)), ".xif.mac"))) {
		return xalLegacyHex16BeforeP(name, alWrap((n - 8)))
	} else if ((n >= 22) && alTruthy(stringEqAt(name, alWrap((n - 4)), ".xme"))) {
		return xalLegacyHex16BeforeP(name, alWrap((n - 4)))
	} else if ((n >= 26) && alTruthy(stringEqAt(name, alWrap((n - 8)), ".xme.mac"))) {
		return xalLegacyHex16BeforeP(name, alWrap((n - 8)))
	} else {
		return nil
	}
}

// Scan sys-readdir entries of a cache directory to decide whether stale-.tmp_ or legacy-format reaping is needed.
func xalScanReapNeedsLoop(ents any, needTmp any, needOld any) (any, any) {
	if ((ents == nil) || (alTruthy(needTmp) && alTruthy(needOld))) {
		return needTmp, needOld
	} else {
		nm := alHead(ents)
		nt := alOr(
			needTmp,
			func() any {
				return alAnd((alLen(nm) >= 5), func() any { return stringEqAt(nm, 0, ".tmp_") })
			},
		)
		no := alOr(needOld, func() any { return xalMayBeLegacyEntryP(nm) })
		return xalScanReapNeedsLoop(alTail(ents), nt, no)
	}
}

// Inspect a directory natively with sys-readdir to skip unnecessary reap find subprocesses on clean caches.
// !caps: (!fs-ro !try)
func xalCacheReapNeeds(dir any) (any, any) {
	rd := xaTry(
		func() any {
			return sysReaddir(dir)
		},
	)
	if alEq(alAt(rd, 0), alSym("ok")) {
		return xalScanReapNeedsLoop(alAt(rd, 1), nil, nil)
	} else {
		return true, true
	}
}

// POSIX shell snippet verifying every direct child of $directory is a regular, user-owned, non-group/world-writable, nlink==1 file
// using one batched stat call (<=200 entries) with automatic /usr/bin/find fallback for large directories or concurrent races.
func xalCheckCacheEntriesScript() any {
	return alCat("_ce_find() { if xp_bsd; then for _ce in \"$directory\"/* \"$directory\"/.[!.]* \"$directory\"/..?*; do ", "[ -e \"$_ce\" ] || [ -L \"$_ce\" ] || continue; _cs=$(st '%u %a %h %F' \"$_ce\") || return 1; _ce_check || return 1; done; return 0; fi; ", "bad=$(/usr/bin/find \"$directory\" -ignore_readdir_race -mindepth 1 -maxdepth 1 \\( ! -type f -o ! -uid \"$me\" -o -perm /022 -o -links +1 \\) -print -quit); [ -z \"$bad\" ]; }; ", "_ce_check() ( _nl=$(printf '\\n_'); _nl=${_nl%_}; ", "set -f; IFS=$_nl; for _ln in $_cs; do ", "_eu=${_ln%% *}; _r=${_ln#* }; _ea=${_r%% *}; _r=${_r#* }; _eh=${_r%% *}; _ef=${_r#* }; ", "[ \"$_eu\" = \"$me\" ] && [ $((0$_ea & 022)) -eq 0 ] && [ \"$_eh\" = 1 ] && ", "{ [ \"$_ef\" = 'regular file' ] || [ \"$_ef\" = 'regular empty file' ]; } || exit 1; ", "done; ); ", "set --; _cnt=0; _over=0; for _e in \"$directory\"/* \"$directory\"/.[!.]* \"$directory\"/..?*; do ", "[ -e \"$_e\" ] || [ -L \"$_e\" ] || continue; _cnt=$((_cnt+1)); if [ \"$_cnt\" -gt 200 ]; then _over=1; break; fi; ", "set -- \"$@\" \"$_e\"; done; if [ \"$_over\" -eq 1 ]; then _ce_find; elif [ $# -gt 0 ]; then ", "if _cs=$(st '%u %a %h %F' \"$@\" 2>/dev/null); then _ce_check; else _ce_find; fi; fi; ")
}

// Tail-recursively scan a string for disallowed ASCII control bytes (NUL..US or DEL).
func xalHasBadCtrlLoop(s any, i any, n any) any {
	if (i >= n) {
		return nil
	} else if ((alAt(s, i) < 32) || (alAt(s, i) == 127)) {
		return true
	} else {
		return xalHasBadCtrlLoop(s, alWrap((i + 1)), n)
	}
}

// Return true if a path contains unsafe ASCII control bytes.
func xalHasBadCtrlP(s any) any {
	if (s == nil) {
		return nil
	} else {
		return xalHasBadCtrlLoop(s, 0, alLen(s))
	}
}

// Check whether a path is non-empty and begins with '/'.
func xalAbsPathP(p any) any {
	return ((!(p == nil)) && (alLen(p) > 0) && (alAt(p, 0) == 47))
}

// Check whether a path segment list contains "." or ".." dot segments.
func xalHasDotSegP(segs any) any {
	if (segs == nil) {
		return nil
	} else if (alEqual(alHead(segs), ".") || alEqual(alHead(segs), "..")) {
		return true
	} else {
		return xalHasDotSegP(alTail(segs))
	}
}

// Check via sys-lstat whether a path entry itself is a symbolic link (S_IFLNK); an entry that cannot be probed
// (EACCES, ENOTDIR, ELOOP) counts as one, so prefix walks over user-supplied cache paths fail closed.
// !caps: (!fs-ro !try)
func xalLstatSymlinkP(p any) any {
	st := xalLstatOrErr(p)
	return (alEq(st, alSym("err")) || ((!(st == nil)) && ((nth(2, st) & 61440) == 40960)))
}

// Check via sys-stat whether a path exists and resolves to a directory.
// !caps: (!fs-ro !try)
func xalDirP(p any) any {
	st := xalStatQuiet(p)
	return ((!(st == nil)) && (!(nth(3, st) == nil)))
}

// Compare needle bytes against haystack starting at byte offset pos.
func xalMatchAtLoop(hay any, pos any, needle any, j any, nlen any) any {
	if (j >= nlen) {
		return true
	} else if (alAt(hay, alWrap((pos + j))) == alAt(needle, j)) {
		return xalMatchAtLoop(hay, pos, needle, alWrap((j + 1)), nlen)
	} else {
		return nil
	}
}

// Scan NUL-delimited KEY=VAL entries in /proc/self/environ for an exact variable name match.
func xalProcEnvFindLoop(buf any, pos any, n any, name any, nlen any) any {
	if (pos >= n) {
		return nil
	} else {
		nul := bytesFindByte(buf, pos, 0)
		end := func() any { if (nul < 0) { return n }; return nul }()
		elen := alWrap((end - pos))
		if ((elen > nlen) &&
			(alAt(buf, alWrap((pos + nlen))) == 61) &&
			alTruthy(xalMatchAtLoop(buf, pos, name, 0, nlen))) {
			return alCons(true, alSub(buf, alWrap((pos + alWrap((nlen + 1)))), end))
		} else {
			return xalProcEnvFindLoop(buf, alWrap((end + 1)), n, name, nlen)
		}
	}
}

// Look up an environment variable via /proc/self/environ without forking, falling back to /bin/sh if procfs is absent.
// !caps: (!fs-ro !exec !try)
func xalGetenv(name any) any {
	pr := xaTry(
		func() any {
			return readFile("/proc/self/environ")
		},
	)
	if alEq(alAt(pr, 0), alSym("ok")) {
		buf := alAt(pr, 1)
		hit := xalProcEnvFindLoop(buf, 0, alLen(buf), name, alLen(name))
		if (hit == nil) {
			return nil
		} else {
			return alTail(hit)
		}
	} else {
		shCmd := "case \"$1\" in ''|[!A-Za-z_]*|*[!A-Za-z0-9_]*) exit 2;; esac; eval \"if [ \\\"\\${$1+x}\\\" = x ]; then printf '%s' \\\"\\$$1\\\"; exit 0; else exit 1; fi\""
		ex := sysExec([]any{"/bin/sh", "-c", shCmd, "_", name}, "")
		if (nth(0, ex) == 0) {
			return nth(1, ex)
		} else {
			return nil
		}
	}
}

// Read physical current working directory via sys-getcwd under xa-try, returning nil on failure.
// !caps: (!fs-ro !try)
func xalCurrentDir() any {
	r := xaTry(
		func() any {
			return sysGetcwd()
		},
	)
	if (alEq(alAt(r, 0), alSym("ok")) && alTruthy(xalAbsPathP(alAt(r, 1)))) {
		return alAt(r, 1)
	} else {
		return nil
	}
}

// Iteratively resolve path segments via sys-lstat and sys-readlink up to 40 symlink hops (matching readlink -f);
// a component that cannot be probed resolves to nil like a missing one.
// !caps: (!fs-ro !try)
func xalRealpathFLoop(cur any, segs any, hops any, wantDir any) any {
	if (hops > 40) {
		return nil
	} else if (segs == nil) {
		if (alTruthy(wantDir) &&
			alTruthy(func() any {
				st := xalLstatQuiet(cur)
				return ((st == nil) || (nth(3, st) == nil))
			}())) {
			return nil
		} else {
			return cur
		}
	} else {
		seg := alHead(segs)
		rem := alTail(segs)
		if (alEqual(seg, "") || alEqual(seg, ".")) {
			return xalRealpathFLoop(cur, rem, hops, wantDir)
		} else if alEqual(seg, "..") {
			cst := xalLstatQuiet(cur)
			if ((cst == nil) || (nth(3, cst) == nil)) {
				return nil
			} else {
				return xalRealpathFLoop(xalAbsParent(cur), rem, hops, wantDir)
			}
		} else {
			next := func() any { if alEqual(cur, "/") { return alCat("/", seg) }; return alCat(cur, "/", seg) }()
			st := xalLstatQuiet(next)
			if ((!(st == nil)) && ((nth(2, st) & 61440) == 40960)) {
				tgt := xalReadlinkQuiet(next)
				if ((tgt == nil) || (alLen(tgt) == 0) || alTruthy(xalHasBadCtrlP(tgt))) {
					return nil
				} else {
					ttrail := ((alLen(tgt) > 1) && (alAt(tgt, alWrap((alLen(tgt) - 1))) == 47))
					nwant := func() any { if (rem == nil) { return alOr(wantDir, func() any { return ttrail }) }; return wantDir }()
					tsegs := xalSplitSegs(tgt)
					base := func() any { if alTruthy(xalAbsPathP(tgt)) { return "/" }; return cur }()
					return xalRealpathFLoop(base, append(tsegs, rem), alWrap((hops + 1)), nwant)
				}
			} else if (rem == nil) {
				if (alTruthy(wantDir) && ((st == nil) || (nth(3, st) == nil))) {
					return nil
				} else {
					return next
				}
			} else if ((!(st == nil)) && (!(nth(3, st) == nil))) {
				return xalRealpathFLoop(next, rem, hops, wantDir)
			} else {
				return nil
			}
		}
	}
}

// Resolve canonical absolute path via native syscalls without forking, or return nil on failure.
// !caps: (!fs-ro !try)
func xalRealpathF(path any) any {
	if ((path == nil) || (alLen(path) == 0) || alTruthy(xalHasBadCtrlP(path))) {
		return nil
	} else {
		wantDir := ((alLen(path) > 1) && (alAt(path, alWrap((alLen(path) - 1))) == 47))
		absP := func() any {
			if alTruthy(xalAbsPathP(path)) {
				return path
			} else {
				cwd := xalCurrentDir()
				if (cwd == nil) {
					return nil
				} else {
					return xalPathJoin(cwd, path)
				}
			}
		}()
		if (absP == nil) {
			return nil
		} else {
			return xalRealpathFLoop("/", xalSplitSegs(absP), 0, wantDir)
		}
	}
}

// Return POSIX logical CWD ($PWD when valid existing dir resolving to physical CWD, else physical CWD) or nil.
// !caps: (!fs-ro !exec !try)
func xalLogicalCwd() any {
	phys := xalCurrentDir()
	if (phys == nil) {
		return nil
	} else {
		pwdRaw := xalGetenv("PWD")
		if ((!(pwdRaw == nil)) && alTruthy(xalAbsPathP(pwdRaw)) && (!alTruthy(xalHasBadCtrlP(pwdRaw)))) {
			pwdClean := xalStripTrailSlashes(pwdRaw)
			if ((!alTruthy(xalHasDotSegP(xalSplitSegs(pwdClean)))) &&
				alTruthy(xalDirP(pwdClean)) &&
				alEqual(xalRealpathF(pwdClean), phys)) {
				return pwdClean
			} else {
				return phys
			}
		} else {
			return phys
		}
	}
}

// Only the protected Apple /tmp and /var aliases can be crossed by a writable cache path.
// local
// !caps: !exec
func xalOsLinkP(path string) bool {
	return ((alEqual(path, "/tmp") || alEqual(path, "/var")) &&
		(alHead(sysExec([]any{"/bin/sh", "-c", alCat(xalBsdHostScript(), "os_lnk \"$1\""), "_", path}, "")) == 0))
}

// Incrementally walk an absolute path's segments with a normalized prefix stack, lstat-checking every pushed component before any '..' can pop it.
// !caps: (!fs-ro !exec !try)
func xalWalkAbsSymlinkStack(segs any, stk any) any {
	if (segs == nil) {
		return nil
	} else {
		seg := alHead(segs)
		rem := alTail(segs)
		if (alEqual(seg, "") || alEqual(seg, ".")) {
			return xalWalkAbsSymlinkStack(rem, stk)
		} else if alEqual(seg, "..") {
			return xalWalkAbsSymlinkStack(rem, func() any { if (stk == nil) { return nil }; return alTail(stk) }())
		} else {
			next := func() any { if (stk == nil) { return alCat("/", seg) }; return alCat(alHead(stk), "/", seg) }()
			if (!alTruthy(xalLstatSymlinkP(next))) {
				return xalWalkAbsSymlinkStack(rem, alCons(next, stk))
			} else if alTruthy(xalOsLinkP(next)) {
				return xalWalkAbsSymlinkStack(rem, []any{alCat("/private", next), "/private"})
			} else {
				return next
			}
		}
	}
}

// Check every incrementally-pushed prefix of an absolute path so ghost/../sym/.. traversal cannot bypass symlink checks.
// !caps: (!fs-ro !exec !try)
func xalCheckAbsSymlinkHit(absPath any) any {
	return xalWalkAbsSymlinkStack(xalSplitSegs(absPath), nil)
}

// Walk every prefix of a writable cache path (expanding logical $PWD for relative paths) and return the first symlink found.
// !caps: (!fs-ro !exec !try)
func xalPathSymlinkHit(path any) any {
	if ((path == nil) || (alLen(path) == 0)) {
		return nil
	} else if alTruthy(xalHasBadCtrlP(path)) {
		return path
	} else {
		p := xalStripTrailSlashes(path)
		if alTruthy(xalAbsPathP(p)) {
			return xalCheckAbsSymlinkHit(p)
		} else {
			lcwd := xalLogicalCwd()
			if (lcwd == nil) {
				return path
			} else {
				return xalCheckAbsSymlinkHit(xalPathJoin(lcwd, p))
			}
		}
	}
}

// Verify symlink-free prefixes, ancestor ownership/permissions, and 0700 private cache directory integrity, then reap stale temps and legacy cache files.
// !caps: (!fs-ro !exec !try)
func xalPrepareCacheDir(path any) any {
	if ((path == nil) ||
		(alLen(path) == 0) ||
		alTruthy(xalHasBadCtrlP(path)) ||
		(!(xalPathSymlinkHit(path) == nil))) {
		return nil
	} else {
		cpath := xalStripTrailSlashes(path)
		lst := xalLstatOrErr(cpath)
		if (alEq(lst, alSym("err")) || (alTruthy(lst) && ((nth(2, lst) & 61440) == 40960))) {
			return nil
		} else {
			needTmp, needOld := func() any { if (alTruthy(lst) && alTruthy(nth(3, lst))) { return xalCacheReapNeeds(cpath) }; return alValues(nil, nil) }()
			check := alCat("set -eu; umask 077; LC_ALL=C; export LC_ALL; ", xalBsdHostScript(), xalBsdStatScript(), xalBsdRealpathScript(), xalChkPfxScript(), "chk_pfx \"$1\"; [ ! -L \"$1\" ]; directory=$(_rp_m \"$1\"); chk_pfx \"$directory\"; ", xalShMeScript(), xalCheckAncestorsScript(), "[ -d \"$directory\" ] || _mkdir \"$directory\"; chk_pfx \"$directory\"; [ ! -L \"$directory\" ]; ", "_ds=$(st '%u %a' \"$directory\"); set -- $_ds; [ \"$1\" = \"$me\" ]; { [ \"$2\" = 700 ] || [ \"$2\" = 2700 ]; }; ", xalCheckCacheEntriesScript(), func() any { if alTruthy(needTmp) { return xalReapStaleTmpsScript() }; return "" }(), func() any { if alTruthy(needOld) { return xalReapOldFormatScript() }; return "" }(), "printf %s \"$directory\"")
			res := sysExec([]any{"/bin/sh", "-c", check, "_", cpath}, "")
			if (alHead(res) == 0) {
				return alHead(alTail(res))
			} else {
				return nil
			}
		}
	}
}

// Strip trailing '/' bytes from a non-root path.
func xalStripTrailSlashesLoop(p any, hi any) any {
	if ((hi > 1) && (alAt(p, alWrap((hi - 1))) == 47)) {
		return xalStripTrailSlashesLoop(p, alWrap((hi - 1)))
	} else {
		return alSub(p, 0, hi)
	}
}

// Return path with redundant trailing '/' characters removed while preserving "/".
func xalStripTrailSlashes(p any) any {
	n := alLen(p)
	if (n <= 1) {
		return p
	} else {
		return xalStripTrailSlashesLoop(p, n)
	}
}

// Tail-recursively split a POSIX path string on '/' into non-empty segments.
func xalSplitSegsLoop(s any, i any, n any, start any, acc any) any {
	if (i >= n) {
		return reverse(func() any { if (i > start) { return alCons(alSub(s, start, i), acc) }; return acc }())
	} else if (alAt(s, i) == 47) {
		acc2 := func() any { if (i > start) { return alCons(alSub(s, start, i), acc) }; return acc }()
		return xalSplitSegsLoop(s, alWrap((i + 1)), n, alWrap((i + 1)), acc2)
	} else {
		return xalSplitSegsLoop(s, alWrap((i + 1)), n, start, acc)
	}
}

// Split a POSIX path on '/' into non-empty components.
func xalSplitSegs(s any) any {
	return xalSplitSegsLoop(s, 0, alLen(s), 0, nil)
}

// Pop the last segment of an absolute canonical path, clamping at "/".
func xalAbsParent(cur any) any {
	n := alLen(cur)
	if (n <= 1) {
		return "/"
	} else {
		idx := xalRfindByte(cur, 47, alWrap((n - 1)))
		if (idx <= 0) {
			return "/"
		} else {
			return alSub(cur, 0, idx)
		}
	}
}

// Walk canonical path segments via sys-lstat and sys-readlink (up to 40 symlink hops), matching realpath -m; a
// component that cannot be probed (EACCES, ENOTDIR, ELOOP) yields nil, so callers take the /bin/sh fallback.
// !caps: (!fs-ro !try)
func xalRealpathMLoop(cur any, segs any, hops any) any {
	if (hops > 40) {
		return nil
	} else if (segs == nil) {
		return cur
	} else {
		seg := alHead(segs)
		rem := alTail(segs)
		if (alEqual(seg, "") || alEqual(seg, ".")) {
			return xalRealpathMLoop(cur, rem, hops)
		} else if alEqual(seg, "..") {
			return xalRealpathMLoop(xalAbsParent(cur), rem, hops)
		} else {
			nextP := func() any { if alEqual(cur, "/") { return alCat("/", seg) }; return alCat(cur, "/", seg) }()
			st := xalLstatOrErr(nextP)
			if alEq(st, alSym("err")) {
				return nil
			} else if ((!(st == nil)) && ((nth(2, st) & 61440) == 40960)) {
				target := xalReadlinkQuiet(nextP)
				if ((target == nil) || (alLen(target) == 0) || alTruthy(xalHasNulP(target, 0, alLen(target)))) {
					return nil
				} else {
					base := func() any { if (alAt(target, 0) == 47) { return "/" }; return cur }()
					return xalRealpathMLoop(base, append(xalSplitSegs(target), rem), alWrap((hops + 1)))
				}
			} else {
				return xalRealpathMLoop(nextP, rem, hops)
			}
		}
	}
}

// Canonicalize path using native syscalls without forking (matching realpath -m), returning nil on symlink loop, NUL,
// an unreadable working directory, or a component that cannot be probed.
// !caps: (!fs-ro !try)
func xalRealpathMissing(path any) any {
	if ((path == nil) || (alLen(path) == 0) || alTruthy(xalHasNulP(path, 0, alLen(path)))) {
		return nil
	} else {
		absP := func() any {
			if (alAt(path, 0) == 47) {
				return path
			} else {
				cwd := xalCurrentDir()
				if ((cwd == nil) || (alLen(cwd) == 0)) {
					return nil
				} else if alEqual(cwd, "/") {
					return alCat("/", path)
				} else {
					return alCat(cwd, "/", path)
				}
			}
		}()
		if (absP == nil) {
			return nil
		} else {
			return xalRealpathMLoop("/", xalSplitSegs(absP), 0)
		}
	}
}

// Natively compute (values out_r out_p out_d) matching xal-sh-resolve-out-script without forking.
// !caps: (!fs-ro !try)
func xalResolveOutNative(out any) (any, any, any) {
	if ((out == nil) || (alLen(out) == 0)) {
		return nil, nil, nil
	} else {
		outR := xalRealpathMissing(out)
		if (outR == nil) {
			return nil, nil, nil
		} else {
			tpath := xalStripTrailSlashes(out)
			tn := alLen(tpath)
			sl := xalRfindByte(tpath, 47, alWrap((tn - 1)))
			if alEqual(tpath, "/") {
				return outR, "/", "/"
			} else if (sl >= 0) {
				d := func() any { if (sl == 0) { return "/" }; return alSub(tpath, 0, sl) }()
				b := alSub(tpath, alWrap((sl + 1)), tn)
				outP := xalRealpathMissing(d)
				if (outP == nil) {
					return nil, nil, nil
				} else {
					outD := func() any {
						if ((alLen(b) == 0) || alEqual(b, ".")) {
							return outP
						} else if alEqual(b, "..") {
							return xalRealpathMissing(alCat(outP, "/.."))
						} else if alEqual(outP, "/") {
							return alCat("/", b)
						} else {
							return alCat(outP, "/", b)
						}
					}()
					if (outD == nil) {
						return nil, nil, nil
					} else {
						return outR, outP, outD
					}
				}
			} else if (alEqual(tpath, ".") || alEqual(tpath, "..")) {
				outP := xalRealpathMissing(".")
				if (outP == nil) {
					return nil, nil, nil
				} else {
					return outR, outP, outR
				}
			} else {
				outP := xalRealpathMissing(".")
				if (outP == nil) {
					return nil, nil, nil
				} else {
					return outR, outP, func() any { if alEqual(outP, "/") { return alCat("/", tpath) }; return alCat(outP, "/", tpath) }()
				}
			}
		}
	}
}

// Check whether canonical path a equals or lies inside canonical directory b.
func xalInDirP(a any, b any) any {
	la := alLen(a)
	lb := alLen(b)
	if alEqual(a, b) {
		return true
	} else if alEqual(b, "/") {
		return true
	} else if ((la > lb) && alTruthy(stringEqAt(a, 0, b)) && (alAt(a, lb) == 47)) {
		return true
	} else {
		return nil
	}
}

// Return true only if both stat records exist and match on size, mtime, mode, and is-dir (necessary condition for hardlink -ef).
func xalStatMayBeEfP(st1 any, st2 any) any {
	return ((!(st1 == nil)) &&
		(!(st2 == nil)) &&
		(alHead(st1) == alHead(st2)) &&
		(alHead(alTail(st1)) == alHead(alTail(st2))) &&
		(nth(2, st1) == nth(2, st2)) &&
		alEqual(nth(3, st1), nth(3, st2)))
}

// Read /proc/self/environ under xa-try, returning the raw NUL-delimited buffer or nil.
// !caps: (!fs-ro !try)
func xalReadProcEnv() any {
	r := xaTry(
		func() any {
			return readFile("/proc/self/environ")
		},
	)
	if alEq(alAt(r, 0), alSym("ok")) {
		return alAt(r, 1)
	} else {
		return nil
	}
}

// Scan a NUL-delimited /proc/self/environ buffer for 'KEY=' and return its value or nil.
func xalEnvGetLoop(buf any, pos any, n any, pfx any, plen any) any {
	if (pos >= n) {
		return nil
	} else {
		nul := bytesFindByte(buf, pos, 0)
		end := func() any { if (nul < 0) { return n }; return nul }()
		nxt := func() any { if (nul < 0) { return n }; return alWrap((nul + 1)) }()
		if ((alWrap((end - pos)) >= plen) && alTruthy(stringEqAt(buf, pos, pfx))) {
			return alSub(buf, alWrap((pos + plen)), end)
		} else {
			return xalEnvGetLoop(buf, nxt, n, pfx, plen)
		}
	}
}

// Look up an environment variable name in a /proc/self/environ buffer, returning nil if absent.
func xalEnvGet(envBuf any, name any) any {
	if (envBuf == nil) {
		return nil
	} else {
		pfx := alCat(name, "=")
		return xalEnvGetLoop(envBuf, 0, alLen(envBuf), pfx, alLen(pfx))
	}
}

// Derive (values key-file-path explicit-p) from /proc/self/environ matching xal-cache-secret-script.
func xalDefaultKeyFromEnv(envBuf any) (any, any) {
	akf := xalEnvGet(envBuf, "ALIEN_XAO_KEY_FILE")
	if (alTruthy(akf) && (alLen(akf) > 0)) {
		return akf, true
	} else {
		xdg := xalEnvGet(envBuf, "XDG_CONFIG_HOME")
		if (alTruthy(xdg) && (alLen(xdg) > 0)) {
			return alCat(xdg, "/alien/xao-cache.key"), nil
		} else {
			hm := xalEnvGet(envBuf, "HOME")
			if (alTruthy(hm) && (alLen(hm) > 0)) {
				return alCat(hm, "/.config/alien/xao-cache.key"), nil
			} else {
				return nil, nil
			}
		}
	}
}

// Strip trailing LF bytes from a key file read natively so it matches POSIX $(cat -- "$kf").
func xalTrimTrailLf(s any, hi any) any {
	if ((hi > 0) && (alAt(s, alWrap((hi - 1))) == 10)) {
		return xalTrimTrailLf(s, alWrap((hi - 1)))
	} else {
		return alSub(s, 0, hi)
	}
}

// Return the POSIX shell snippet canonicalizing --out-elf into target realpath (out_r), parent realpath (out_p), and symlink-preserving path (out_d).
func xalShResolveOutScript() string {
	return alCat(xalBsdHostScript(), xalBsdRealpathScript(), "[ -n \"$out\" ] || exit 2; ", "out_r=$(_rp_m \"$out\") || exit 2; t=$out; while [ \"${t%/}\" != \"$t\" ] && [ \"$t\" != \"/\" ]; do t=${t%/}; done; ", "case \"$t\" in /) out_p=/; out_d=/ ;; */*) d=${t%/*}; d=${d:-/}; b=${t##*/}; out_p=$(_rp_m \"$d\") || exit 2; ", "case \"$b\" in ''|.) out_d=$out_p ;; ..) out_d=$(_rp_m \"$out_p/..\") || exit 2 ;; *) out_d=${out_p%/}/$b ;; esac ;; ", ".|..) out_p=$(_rp_m .) || exit 2; out_d=$out_r ;; *) out_p=$(_rp_m .) || exit 2; out_d=${out_p%/}/$t ;; esac; ")
}

// Turn a tagged cache-alias probe result (key:/plan:/cache:/stage:) into a clear error message.
func xalFormatCacheAlias(raw string) string {
	if ((alLen(raw) >= 4) && alEqual(alSub(raw, 0, 4), "key:")) {
		return alCat("XAO output aliases the XAO cache key file: ", alSub(raw, 4, alLen(raw)))
	} else if ((alLen(raw) >= 5) && alEqual(alSub(raw, 0, 5), "plan:")) {
		return alCat("XAO output aliases the XAO cache plan file: ", alSub(raw, 5, alLen(raw)))
	} else if ((alLen(raw) >= 6) && alEqual(alSub(raw, 0, 6), "cache:")) {
		return alCat("XAO output aliases the XAO cache directory or a file inside it: ", alSub(raw, 6, alLen(raw)))
	} else if ((alLen(raw) >= 6) && alEqual(alSub(raw, 0, 6), "stage:")) {
		return alCat("XAO output aliases the XAO private staging directory: ", alSub(raw, 6, alLen(raw)))
	} else {
		return alCat("XAO output aliases an XAO cache path: ", raw)
	}
}

// Shell fallback for xal-output-cache-alias used only on symlink loops, missing /proc/self/environ, or hardlink stat collisions.
// !caps: !exec
func xalOutputCacheAliasSh(output any, cacheDir any, keyPath any, planPath any, stagingDir any) any {
	check := alCat("out=$1; cdir=$2; kf=$3; pf=$4; sdir=$5; ", xalShResolveOutScript(), "in_dir() { [ \"$1\" = \"$2\" ] && return 0; case \"$2\" in /) return 0;; *) case \"$1\" in \"$2\"/*) return 0;; esac;; esac; return 1; }; ", "same_p() { [ \"$out\" -ef \"$1\" ] && return 0; r=$(_rp_m \"$1\") || exit 2; [ \"$out_r\" = \"$r\" ] || [ \"$out_d\" = \"$r\" ]; }; ", "if [ -z \"$kf\" ]; then ", "if [ -n \"${ALIEN_XAO_KEY_FILE:-}\" ]; then kf=$ALIEN_XAO_KEY_FILE; ", "elif [ -n \"${XDG_CONFIG_HOME:-}\" ]; then kf=$XDG_CONFIG_HOME/alien/xao-cache.key; ", "elif [ -n \"${HOME:-}\" ]; then kf=$HOME/.config/alien/xao-cache.key; fi; fi; ", "if [ -n \"$kf\" ] && same_p \"$kf\"; then printf 'key:%s' \"$kf\" || exit 2; exit 0; fi; ", "if [ -n \"$pf\" ] && same_p \"$pf\"; then printf 'plan:%s' \"$pf\" || exit 2; exit 0; fi; ", "if [ -n \"$cdir\" ]; then cr=$(_rp_m \"$cdir\") || exit 2; ", "if [ \"$out\" -ef \"$cdir\" ] || in_dir \"$out_r\" \"$cr\" || in_dir \"$out_d\" \"$cr\" || in_dir \"$out_p\" \"$cr\"; then printf 'cache:%s' \"$cr\" || exit 2; exit 0; fi; fi; ", "if [ -n \"$sdir\" ]; then sr=$(_rp_m \"$sdir\") || exit 2; ", "if [ \"$out\" -ef \"$sdir\" ] || in_dir \"$out_r\" \"$sr\" || in_dir \"$out_d\" \"$sr\" || in_dir \"$out_p\" \"$sr\"; then printf 'stage:%s' \"$sr\" || exit 2; exit 0; fi; fi; ", "exit 1")
	res := sysExec(
		[]any{
			"/bin/sh",
			"-c",
			check,
			"_",
			output,
			func() any { if (cacheDir == nil) { return "" }; return cacheDir }(),
			func() any { if (keyPath == nil) { return "" }; return keyPath }(),
			func() any { if (planPath == nil) { return "" }; return planPath }(),
			func() any { if (stagingDir == nil) { return "" }; return stagingDir }(),
		},
		"",
	)
	if (alHead(res) == 0) {
		return alValues(xalFormatCacheAlias(alHead(alTail(res))), nil)
	} else if (alHead(res) == 1) {
		return alValues(nil, nil)
	} else {
		return alValues(nil, "Cannot check XAO output against XAO cache paths")
	}
}

// Check whether a single target path aliases output natively (returns 'yes, 'no, or 'fallback for hardlink/symlink-loop).
// !caps: (!fs-ro !try)
func xalNativeSameP(outR any, outD any, outSt any, target any) any {
	tr := xalRealpathMissing(target)
	if (tr == nil) {
		return alSym("fallback")
	} else if (alEqual(outR, tr) || alEqual(outD, tr)) {
		return alSym("yes")
	} else if (alTruthy(outSt) && alTruthy(xalStatMayBeEfP(outSt, xalStatQuiet(target)))) {
		return alSym("fallback")
	} else {
		return alSym("no")
	}
}

// Check whether a directory target aliases or encloses output natively (returns (values 'yes|'no|'fallback canon-dir)).
// !caps: (!fs-ro !try)
func xalNativeInDirP(outR any, outP any, outD any, outSt any, dir any) any {
	dr := xalRealpathMissing(dir)
	if (dr == nil) {
		return alValues(alSym("fallback"), nil)
	} else if (alTruthy(xalInDirP(outR, dr)) ||
		alTruthy(xalInDirP(outD, dr)) ||
		alTruthy(xalInDirP(outP, dr))) {
		return alValues(alSym("yes"), dr)
	} else if (alTruthy(outSt) && alTruthy(xalStatMayBeEfP(outSt, xalStatQuiet(dir)))) {
		return alValues(alSym("fallback"), dr)
	} else {
		return alValues(alSym("no"), dr)
	}
}

// Refuse --out-elf aliasing the cache key file, plan file, cache dir (or any path inside it),
// or the private staging dir: natively with zero forks, falling back to /bin/sh only on symlink loops or hardlink stat collisions.
// !caps: (!fs-ro !exec !try)
func xalOutputCacheAlias(output any, cacheDir any, keyPath any, planPath any, stagingDir any) any {
	outR, outP, outD := xalResolveOutNative(output)
	if (outR == nil) {
		return xalOutputCacheAliasSh(output, cacheDir, keyPath, planPath, stagingDir)
	} else {
		envBuf := func() any { if ((keyPath == nil) || (alLen(keyPath) == 0)) { return xalReadProcEnv() }; return nil }()
		kf := func() any {
			if (alTruthy(keyPath) && (alLen(keyPath) > 0)) {
				return keyPath
			} else if (envBuf == nil) {
				return nil
			} else {
				dkf, _exp := xalDefaultKeyFromEnv(envBuf)
				return alOr(dkf, func() any { return "" })
			}
		}()
		if (kf == nil) {
			return xalOutputCacheAliasSh(output, cacheDir, keyPath, planPath, stagingDir)
		} else {
			outSt := xalStatQuiet(output)
			kres := func() any { if (alLen(kf) > 0) { return xalNativeSameP(outR, outD, outSt, kf) }; return alSym("no") }()
			if alEq(kres, alSym("yes")) {
				return alValues(xalFormatCacheAlias(alCat("key:", kf)), nil)
			} else if alEq(kres, alSym("fallback")) {
				return xalOutputCacheAliasSh(output, cacheDir, keyPath, planPath, stagingDir)
			} else {
				pres := func() any { if (alTruthy(planPath) && (alLen(planPath) > 0)) { return xalNativeSameP(outR, outD, outSt, planPath) }; return alSym("no") }()
				if alEq(pres, alSym("yes")) {
					return alValues(xalFormatCacheAlias(alCat("plan:", planPath)), nil)
				} else if alEq(pres, alSym("fallback")) {
					return xalOutputCacheAliasSh(output, cacheDir, keyPath, planPath, stagingDir)
				} else {
					cres, cr := func() any { if (alTruthy(cacheDir) && (alLen(cacheDir) > 0)) { return xalNativeInDirP(outR, outP, outD, outSt, cacheDir) }; return alValues(alSym("no"), nil) }()
					if alEq(cres, alSym("yes")) {
						return alValues(xalFormatCacheAlias(alCat("cache:", cr)), nil)
					} else if alEq(cres, alSym("fallback")) {
						return xalOutputCacheAliasSh(output, cacheDir, keyPath, planPath, stagingDir)
					} else {
						sres, sr := func() any { if (alTruthy(stagingDir) && (alLen(stagingDir) > 0)) { return xalNativeInDirP(outR, outP, outD, outSt, stagingDir) }; return alValues(alSym("no"), nil) }()
						if alEq(sres, alSym("yes")) {
							return alValues(xalFormatCacheAlias(alCat("stage:", sr)), nil)
						} else if alEq(sres, alSym("fallback")) {
							return xalOutputCacheAliasSh(output, cacheDir, keyPath, planPath, stagingDir)
						} else {
							return alValues(nil, nil)
						}
					}
				}
			}
		}
	}
}

// Check in bounded argv batches (falling back to size 1 on E2BIG) whether --out-elf aliases any build input file.
// !caps: !exec
func xalOutputInputAliasLoop(output string, inputs XalStrList, batchSize int64) (any, any) {
	if (inputs == nil) {
		return nil, nil
	} else {
		batch, remaining := xalSplitPrefix(inputs, batchSize, nil)
		check := alCat("out=$1; shift; ", xalShResolveOutScript(), func() any { if pairp(alTail(batch)) { return alCat("check_batch() { resolved=$(_rp_m \"$@\" && printf .) || return; ", "nl='\n'; alias=; for input do case $resolved in *\"$nl\"*) ;; *) return;; esac; ", "in_r=${resolved%%\"$nl\"*}; resolved=${resolved#*\"$nl\"}; ", "if [ -z \"$alias\" ] && { [ \"$out\" -ef \"$input\" ] || [ \"$out_r\" = \"$in_r\" ] || [ \"$out_d\" = \"$in_r\" ]; }; then alias=$input; fi; ", "done; [ \"$resolved\" = . ] || return; [ -n \"$alias\" ] || exit 1; printf %s \"$alias\" || exit 2; exit 0; }; ", "check_batch \"$@\"; ") }; return "" }(), "for input do if [ \"$out\" -ef \"$input\" ]; then printf %s \"$input\" || exit 2; exit 0; fi; ", "in_r=$(_rp_m \"$input\") || exit 2; if [ \"$out_r\" = \"$in_r\" ] || [ \"$out_d\" = \"$in_r\" ]; then printf %s \"$input\" || exit 2; exit 0; fi; done; exit 1")
		res := sysExec(alCons("/bin/sh", alCons("-c", alCons(check, alCons("_", alCons(output, batch))))), "")
		if (alHead(res) == 0) {
			return alHead(alTail(res)), nil
		} else if (alHead(res) == 1) {
			return xalOutputInputAliasLoop(output, remaining, batchSize)
		} else if pairp(alTail(batch)) {
			return xalOutputInputAliasLoop(output, inputs, 1)
		} else {
			return nil, "Cannot check XAO output against build inputs"
		}
	}
}

// Scan input paths natively against resolved output path, collecting only hardlink stat-collision candidates for shell -ef verification.
// !caps: (!fs-ro !try)
func xalOutputInputAliasNativeLoop(inputs any, outR any, outD any, outSt any, needEf any) (any, any, any) {
	if (inputs == nil) {
		return nil, reverse(needEf), nil
	} else {
		inp := alHead(inputs)
		inR := xalRealpathMissing(inp)
		if (inR == nil) {
			return nil, inputs, true
		} else if (alEqual(outR, inR) || alEqual(outD, inR)) {
			return inp, nil, nil
		} else if (alTruthy(outSt) && alTruthy(xalStatMayBeEfP(outSt, xalStatQuiet(inp)))) {
			return xalOutputInputAliasNativeLoop(alTail(inputs), outR, outD, outSt, alCons(inp, needEf))
		} else {
			return xalOutputInputAliasNativeLoop(alTail(inputs), outR, outD, outSt, needEf)
		}
	}
}

// Verify --out-elf does not alias the compiler binary, manifest, or any manifest source file (zero forks unless hardlink stat match or symlink loop).
// !caps: (!fs-ro !exec !try)
func xalOutputInputAlias(output any, inputs any) any {
	outR, _outP, outD := xalResolveOutNative(output)
	if (outR == nil) {
		return xalOutputInputAliasLoop(output, inputs, 16)
	} else {
		hit, needEf, fullFb := xalOutputInputAliasNativeLoop(inputs, outR, outD, xalStatQuiet(output), nil)
		if alTruthy(hit) {
			return alValues(hit, nil)
		} else if alTruthy(fullFb) {
			return xalOutputInputAliasLoop(output, inputs, 16)
		} else if (needEf == nil) {
			return alValues(nil, nil)
		} else {
			return xalOutputInputAliasLoop(output, inputs, 16)
		}
	}
}

// Normalize target triples (x86-64-linux/x86_64-linux, aarch64-linux/arm64-linux) or return nil on invalid targets.
func xalNormTarget(tgt string) any {
	if (alEqual(tgt, "x86_64-linux") || alEqual(tgt, "x86-64-linux")) {
		return "x86_64-linux"
	} else if (alEqual(tgt, "aarch64-linux") || alEqual(tgt, "arm64-linux")) {
		return "aarch64-linux"
	} else {
		return nil
	}
}

// Single-shell combined fast-path preflight verifying cache-dir, key-file, cache entries, and out-dir ancestors in ONE /usr/bin/stat call.
// Returns (values status private-dir key-path secret stage-info) where status is 'ok, 'fallback, 'bad-cache, 'bad-key, or 'bad-out.
// !caps: (!fs-ro !exec !try)
func xalPreflightBuild(cacheDir any, outElf any) (any, any, any, any, any) {
	if ((cacheDir == nil) ||
		(alLen(cacheDir) == 0) ||
		alTruthy(xalHasBadCtrlP(cacheDir)) ||
		(!(xalPathSymlinkHit(cacheDir) == nil))) {
		return alSym("bad-cache"), nil, nil, nil, nil
	} else {
		envBuf := xalReadProcEnv()
		cdirClean := xalStripTrailSlashes(cacheDir)
		cdirLst := xalLstatOrErr(cdirClean)
		if (envBuf == nil) {
			return alSym("fallback"), nil, nil, nil, nil
		} else if (alEq(cdirLst, alSym("err")) || (alTruthy(cdirLst) && ((nth(2, cdirLst) & 61440) == 40960))) {
			return alSym("bad-cache"), nil, nil, nil, nil
		} else {
			rawKf, _expKf := xalDefaultKeyFromEnv(envBuf)
			rawKd := func() any { if (alTruthy(rawKf) && (alLen(rawKf) > 1) && (alAt(rawKf, 0) == 47)) { return xalStripTrailSlashes(xalPathDirname(rawKf)) }; return nil }()
			rawOd := xalPathDirname(outElf)
			cdirR := func() any { if (alTruthy(cdirLst) && alTruthy(nth(3, cdirLst))) { return xalRealpathMissing(cdirClean) }; return nil }()
			kdLst := func() any { if alTruthy(rawKd) { return xalLstatQuiet(rawKd) }; return nil }()
			kdSym := alAnd(kdLst, func() any { return ((nth(2, kdLst) & 61440) == 40960) })
			kdirR := func() any { if (alTruthy(kdLst) && alTruthy(nth(3, kdLst)) && (!alTruthy(kdSym))) { return xalRealpathMissing(rawKd) }; return nil }()
			kfR := func() any { if alTruthy(kdirR) { return xalPathJoin(kdirR, xalPathBasename(rawKf)) }; return nil }()
			kfLst := func() any { if alTruthy(kfR) { return xalLstatQuiet(kfR) }; return nil }()
			odR := xalRealpathMissing(rawOd)
			odSt := func() any { if alTruthy(odR) { return xalStatQuiet(odR) }; return nil }()
			if alTruthy(kdSym) {
				return alSym("bad-key"), nil, nil, nil, nil
			} else if ((cdirR == nil) ||
				(kdirR == nil) ||
				(kfR == nil) ||
				(kfLst == nil) ||
				(!((nth(2, kfLst) & 61440) == 32768)) ||
				(odR == nil) ||
				(odSt == nil) ||
				(!(alTruthy(nth(3, odSt))))) {
				return alSym("fallback"), nil, nil, nil, nil
			} else {
				needTmp, needOld := xalCacheReapNeeds(cdirR)
				script := alCat("set -eu; umask 077; LC_ALL=C; export LC_ALL; ", "rc=$1; cdir=$2; rkd=$3; kdir=$4; kf=$5; odir=$6; ", xalBsdHostScript(), xalChkPfxScript(), xalShMeScript(), xalPgsafeDefsScript(), "chk_pfx \"$rc\" && { [ \"$rc\" = \"$cdir\" ] || chk_pfx \"$cdir\"; } || exit 11; ", "[ ! -L \"$rc\" ] && [ -d \"$cdir\" ] && [ ! -L \"$cdir\" ] || exit 11; ", "[ ! -L \"$rkd\" ] && [ -d \"$kdir\" ] && [ ! -L \"$kdir\" ] && [ -f \"$kf\" ] && [ ! -L \"$kf\" ] || exit 12; ", "[ -d \"$odir\" ] && [ ! -L \"$odir\" ] || exit 10; ", "set -- \"$cdir\" \"$kdir\" \"$kf\" \"$odir\"; ", "_n_c=0; _p=$cdir; while :; do set -- \"$@\" \"$_p\"; _n_c=$((_n_c+1)); [ \"$_p\" != / ] || break; _p=${_p%/*}; _p=${_p:-/}; done; ", "_n_k=0; _p=$kdir; while :; do set -- \"$@\" \"$_p\"; _n_k=$((_n_k+1)); [ \"$_p\" != / ] || break; _p=${_p%/*}; _p=${_p:-/}; done; ", "_n_o=0; _p=$odir; while :; do set -- \"$@\" \"$_p\"; _n_o=$((_n_o+1)); [ \"$_p\" != / ] || break; _p=${_p%/*}; _p=${_p:-/}; done; ", "_n_e=0; _over=0; ", "for _e in \"$cdir\"/* \"$cdir\"/.[!.]* \"$cdir\"/..?*; do ", "case \"${_e##*/}\" in '*'|'.[!.]*'|'..?*') [ -e \"$_e\" ] || [ -L \"$_e\" ] || continue;; esac; ", "_n_e=$((_n_e+1)); if [ \"$_n_e\" -gt 200 ]; then _over=1; break; fi; ", "set -- \"$@\" \"$_e\"; done; ", "if [ \"$_over\" -eq 1 ]; then exit 10; fi; ", "_st=$(/usr/bin/stat -c '%u %a %h %F' -- \"$@\" 2>/dev/null) || exit 10; ", "_nl=$(printf '\\n_'); _nl=${_nl%_}; ", "_k=0; _e1=$((4+_n_c)); _e2=$((_e1+_n_k)); _e3=$((_e2+_n_o)); _ou=; _oa=; ", "chk_anc() { [ \"$_f\" = directory ] || exit $2; ", "[ \"$_u\" = \"$me\" ] || [ \"$_u\" = 0 ] || exit $2; ", "[ $((0$_a & 022)) -eq 0 ] || [ $((0$_a & 01000)) -ne 0 ] || pgsafe \"$1\" \"$_a\" || exit $2; }; ", "set -f; IFS=$_nl; for _ln in $_st; do _k=$((_k+1)); [ $# -gt 0 ] || exit 10; ", "_u=${_ln%% *}; _r=${_ln#* }; _a=${_r%% *}; _r=${_r#* }; _h=${_r%% *}; _f=${_r#* }; ", "if [ \"$_k\" -eq 1 ]; then [ \"$_f\" = directory ] && [ \"$_u\" = \"$me\" ] && { [ \"$_a\" = 700 ] || [ \"$_a\" = 2700 ]; } || exit 11; ", "elif [ \"$_k\" -eq 2 ]; then [ \"$_f\" = directory ] && [ \"$_u\" = \"$me\" ] && [ $((0$_a & 022)) -eq 0 ] || exit 12; ", "elif [ \"$_k\" -eq 3 ]; then [ \"$_u\" = \"$me\" ] && [ $((0$_a & 077)) -eq 0 ] && [ \"$_h\" = 1 ] && ", "{ [ \"$_f\" = 'regular file' ] || [ \"$_f\" = 'regular empty file' ]; } || exit 12; ", "elif [ \"$_k\" -eq 4 ]; then [ \"$_f\" = directory ] || exit 13; _ou=$_u; _oa=$_a; ", "elif [ \"$_k\" -le \"$_e1\" ]; then chk_anc \"$1\" 11; ", "elif [ \"$_k\" -le \"$_e2\" ]; then chk_anc \"$1\" 12; ", "elif [ \"$_k\" -le \"$_e3\" ]; then chk_anc \"$1\" 13; ", "else [ \"$_u\" = \"$me\" ] && [ $((0$_a & 022)) -eq 0 ] && [ \"$_h\" = 1 ] && ", "{ [ \"$_f\" = 'regular file' ] || [ \"$_f\" = 'regular empty file' ]; } || exit 11; fi; ", "shift; done; unset IFS; set +f; ", "[ \"$_k\" -eq $((_e3+_n_e)) ] && [ $# -eq 0 ] || exit 10; ", "directory=$cdir; ", func() any { if alTruthy(needTmp) { return xalReapStaleTmpsScript() }; return "" }(), func() any { if alTruthy(needOld) { return xalReapOldFormatScript() }; return "" }(), "if [ \"$_ou\" = \"$me\" ] && [ $((0$_oa & 022)) -eq 0 ]; then ", "printf 'P%s' \"$odir\"; ", "else _sd=$(/usr/bin/mktemp -d -- \"$odir/.alien-xao.XXXXXXXX\") || exit 13; printf 'S%s' \"$_sd\"; fi")
				res := sysExec([]any{"/bin/sh", "-c", script, "_", cdirClean, cdirR, rawKd, kdirR, kfR, odR}, "")
				rc := alHead(res)
				out := alHead(alTail(res))
				if (rc == 11) {
					return alSym("bad-cache"), nil, nil, nil, nil
				} else if (rc == 12) {
					return alSym("bad-key"), nil, nil, nil, nil
				} else if (rc == 13) {
					return alSym("bad-out"), nil, nil, nil, nil
				} else if ((!(rc == 0)) || (alLen(out) < 2)) {
					return alSym("fallback"), nil, nil, nil, nil
				} else {
					rawSec := xalReadInput(kfR)
					sec := func() any { if alTruthy(rawSec) { return xalTrimTrailLf(rawSec, alLen(rawSec)) }; return nil }()
					tag := alAt(out, 0)
					spath := alSub(out, 1, alLen(out))
					sinfo := func() any { if (tag == 80) { return []any{alSym("priv"), spath, ""} }; return []any{alSym("stage"), spath} }()
					if ((sec == nil) || (alLen(sec) < 32)) {
						xalCleanupStageInfo(sinfo)
						return alSym("bad-key"), nil, nil, nil, nil
					} else {
						return alSym("ok"), cdirR, kfR, sec, sinfo
					}
				}
			}
		}
	}
}

// Diagnose a --cache-dir that exists but cannot be searched, or that sits below a directory that cannot be searched,
// returning a clear error string (nil when the directory is accessible or does not exist yet).
// !caps: (!fs-ro !try)
func xalCacheDirAccessErr(cacheDir string) any {
	c := xalStripTrailSlashes(cacheDir)
	st := xalLstatOrErr(c)
	if alEq(st, alSym("err")) {
		return alCat("Cannot access XAO cache directory (permission denied or not a directory): ", cacheDir)
	} else if (alTruthy(st) && alTruthy(nth(3, st)) && alEq(xalLstatOrErr(xalPathJoin(c, ".")), alSym("err"))) {
		return alCat("Cannot access XAO cache directory (permission denied): ", cacheDir)
	} else {
		return nil
	}
}

// Run the independent filesystem preflight while the coordinator hashes compiler bytes.
// local
// !caps: (!fs-ro !exec !actors !try)
func xalPreflightWorker(parent AlPid[any], cacheDir string, outElf string) any {
	res := xaTry(
		func() any {
			status, dir, key, secret, stage := xalPreflightBuild(cacheDir, outElf)
			return []any{status, dir, key, secret, stage}
		},
	)
	return send(parent, []any{alSym("xal-preflight"), self(), res})
}

// Keep the compiler snapshot local; only the small preflight result crosses an actor boundary.
// Serial/one-worker builds and small compiler files keep the cheaper sequential path.
// local
// !caps: (!fs-ro !exec !actors !try)
func xalPreflightAndKey(cacheDir string, outElf string, target string, tcMode string, bytes string, workers int64) (any, any, any, any, any, any) {
	if ((!(workers == 1)) && (alLen(bytes) >= 4194304)) {
		worker := spawn(xalPreflightWorker, []any{self(), cacheDir, outElf})
		compKey := xalCompilerCacheKeyTc(target, tcMode, bytes)
		r := func() any {
			__xar_msg := alRecv() // recv-match
			if (alIsVec(__xar_msg) && (alLen(__xar_msg) == 3) && (alAt(__xar_msg, 0) == alSym("xal-preflight")) && true && true) {
				pid := alAt(__xar_msg, 1)
				_ = pid
				result := alAt(__xar_msg, 2)
				_ = result
				if alEqual(pid, worker) {
					return result
				}
			}
			return nil
		}()
		if alEq(alAt(r, 0), alSym("ok")) {
			p := alAt(r, 1)
			return alAt(p, 0), alAt(p, 1), alAt(p, 2), alAt(p, 3), alAt(p, 4), compKey
		} else {
			panic(alAt(r, 1))
		}
	} else {
		pstat, pdir, kp, sec, sinfo := xalPreflightBuild(cacheDir, outElf)
		return pstat, pdir, kp, sec, sinfo, nil
	}
}

// Top-level incremental manifest builder with explicit typecheck mode (`""`, `"strict"`, or `"notc"`).
// !caps: (!io !fs !exec !actors !try)
func xalBuildManifestTargetTc(manifestPath any, outElf any, compilerBin any, cacheDir any, wbPair any, target any, tcMode any) any {
	ntgt := xalNormTarget(func() any { if ((target == nil) || alEqual(target, "")) { return "x86_64-linux" }; return target }())
	tcm := func() any { if ((tcMode == nil) || alEqual(tcMode, "")) { return "" }; return tcMode }()
	cacc := func() any { if ((cacheDir == nil) || alEqual(cacheDir, "")) { return nil }; return xalCacheDirAccessErr(cacheDir) }()
	if (ntgt == nil) {
		return alValues(nil, alCat("Invalid target (expected x86_64-linux or aarch64-linux): ", target))
	} else if alTruthy(cacc) {
		return alValues(nil, cacc)
	} else {
		bytes := xalReadInput(compilerBin)
		if (bytes == nil) {
			return alValues(nil, alCat("Cannot read native compiler: ", compilerBin))
		} else {
			prePlan := xalPathJoin(cacheDir, xalPlanFileNameFor(ntgt))
			calias, cerr := xalOutputCacheAlias(outElf, cacheDir, nil, prePlan, nil)
			if alTruthy(cerr) {
				return alValues(nil, cerr)
			} else if alTruthy(calias) {
				return alValues(nil, calias)
			} else {
				upaths, merr := xalReadManifest(manifestPath)
				ialias, ierr := func() any { if (!alTruthy(merr)) { return xalOutputInputAlias(outElf, alCons(compilerBin, alCons(manifestPath, upaths))) }; return alValues(nil, nil) }()
				if alTruthy(merr) {
					return alValues(nil, merr)
				} else if alTruthy(ierr) {
					return alValues(nil, ierr)
				} else if alTruthy(ialias) {
					return alValues(nil, alCat("XAO output aliases a build input: ", ialias))
				} else {
					pstat, pdir, kp, sec, sinfo, preKey := xalPreflightAndKey(cacheDir, outElf, ntgt, tcm, bytes, alHead(wbPair))
					if alEq(pstat, alSym("bad-cache")) {
						return alValues(nil, "XAO cache must be a private, user-owned directory containing regular cache files")
					} else if alEq(pstat, alSym("bad-key")) {
						return alValues(nil, "Cannot establish the private XAO cache authentication key (set ALIEN_XAO_KEY_FILE to a 0600 user-owned file in a private directory)")
					} else if alEq(pstat, alSym("bad-out")) {
						return alValues(nil, "Cannot stage XAO output under an untrusted or inaccessible directory")
					} else if alEq(pstat, alSym("ok")) {
						key := alOr(preKey, func() any { return xalCompilerCacheKeyTc(ntgt, tcm, bytes) })
						sdir := func() any { if (alTruthy(sinfo) && alEq(alAt(sinfo, 0), alSym("stage"))) { return alAt(sinfo, 1) }; return nil }()
						return xalBuildManifestPrivate(
							manifestPath,
							outElf,
							[]any{nil, key, compilerBin, sec, ntgt, kp, sdir, bytes, sinfo, upaths, tcm},
							pdir,
							wbPair,
						)
					} else {
						privateDir := xalPrepareCacheDir(cacheDir)
						if (privateDir == nil) {
							return alValues(nil, "XAO cache must be a private, user-owned directory containing regular cache files")
						} else {
							secret, keyPath, serr := xalResolveCacheSecretWithPath()
							if alTruthy(serr) {
								return alValues(nil, serr)
							} else {
								key := alOr(preKey, func() any { return xalCompilerCacheKeyTc(ntgt, tcm, bytes) })
								return xalBuildManifestPrivate(
									manifestPath,
									outElf,
									[]any{nil, key, compilerBin, secret, ntgt, keyPath, nil, bytes, nil, upaths, tcm},
									privateDir,
									wbPair,
								)
							}
						}
					}
				}
			}
		}
	}
}

// Top-level incremental manifest builder defaulting to normal typechecking.
// !caps: (!io !fs !exec !actors !try)
func xalBuildManifestTarget(manifestPath any, outElf any, compilerBin any, cacheDir any, wbPair any, target any) any {
	return xalBuildManifestTargetTc(manifestPath, outElf, compilerBin, cacheDir, wbPair, target, "")
}

// Dedicated background actor compiling _runtime.xao2 concurrently with macro expansion, signature scanning, and _stdlib.
// !caps: (!io !fs !exec !actors !try)
func xalRtCompileWorker(parent AlPid[any], job []any) any {
	err := xalExecCompileJob(job)
	return send(parent, []any{alSym("rt-done"), self(), err})
}

// Wait for the background _runtime compilation actor (if spawned) and return its error status.
// !caps: !actors
func xalJoinRtActor(rtPid any) any {
	if (rtPid == nil) {
		return nil
	} else {
		__xar_msg := alRecv() // recv-match
		if (alIsVec(__xar_msg) && (alLen(__xar_msg) == 3) && (alAt(__xar_msg, 0) == alSym("rt-done")) && true && true) {
			pid := alAt(__xar_msg, 1)
			_ = pid
			err := alAt(__xar_msg, 2)
			_ = err
			if alEqual(pid, rtPid) {
				return err
			}
		}
		return nil
	}
}

// Execute the full incremental cache-miss pipeline: macro expansion, XSG8 sig scan, overlapped _stdlib + XIF1 interfaces, and parallel user .xao2 builds.
// !caps: (!io !fs !exec !actors !try)
func xalIncrPipeline(userPaths any, fstats any, srcMap any, rtX2 any, rtHit any, rtRaw any, rtSeqJob any, manifestPath any, outElf any, compilerBin any, compKey any, compilerLabel any, secret any, target any, isA64 any, cacheDir any, nw any, bssSize any, tScan0 any, tcMode any) any {
	return xalLetChain(
		xalPipeFail(),
		nUser(xalListLen(userPaths))(
			bindOk(
				effPaths(effFstats, effSrcMap, preTxt, xmeMowners, xmeIowners, macErr),
				xalPrepareMacroFstatsWith(userPaths, fstats, srcMap, compKey, cacheDir, compilerBin, secret, nw),
			),
			sigCachePath(xalPathJoin(cacheDir, xalSigFileNameFor(target))),
			sigCache0(xalLoadSigCache(secret, sigCachePath)),
			func() any {
				hashes, sizes, hitMap, misses := xalPrepAllSources(userPaths, effFstats, sigCache0)
				return nil
			}(),
			missMap(xalRunScanMissesWith(misses, nw, effSrcMap)),
			changed(xalFirstMissingScan(misses, missMap)),
			failWhen(changed, alCat("Source changed during XAO build: ", changed)),
			func() any {
				sums, sigCache1, hasStdParse := xalMergeAllSummaries(userPaths, hitMap, missMap, sigCache0)
				return nil
			}(),
			_sv(func() any { if (!(misses == nil)) { return xalSaveSigCache(secret, sigCachePath, sigCache1) }; return nil }()),
			includeStdlib((!alTruthy(hasStdParse))),
			scanNs(alWrap((sysTimeNs() - tScan0))),
			tComp0(sysTimeNs()),
			stdX2(xalPathJoin(cacheDir, alCat("_stdlib_", compKey, ".xao2"))),
			stdRaw0(func() any { if alTruthy(includeStdlib) { return xalReadAuthentic(secret, stdX2) }; return nil }()),
			stdHit(func() any { if alTruthy(includeStdlib) { return (!(stdRaw0 == nil)) }; return true }()),
			stdEntry(
				func() any {
					if alEqual(target, "aarch64-linux") {
						return "xa-compile-stdlib-xao-a64"
					} else {
						return "xa-compile-stdlib-xao-air-x64"
					}
				}(),
			),
			bj0(func() any { if (alTruthy(includeStdlib) && (!alTruthy(stdHit))) { return []any{[]any{alSym("base"), compilerBin, stdEntry, "_stdlib", cacheDir, stdX2, 500000, secret}} }; return nil }()),
			baseJobs(func() any { if alTruthy(rtSeqJob) { return alCons(rtSeqJob, bj0) }; return bj0 }()),
			func() any {
				xifJobs, xifXps := xalXifCollectLoopWith(
				userPaths,
				effPaths,
				hashes,
				sizes,
				0,
				compKey,
				cacheDir,
				compilerBin,
				secret,
				effSrcMap,
				nil,
				nil,
			)
				return nil
			}(),
			failIf(xalRunCompileJobs(append(baseJobs, xifJobs), nw)),
			stdRaw(func() any { if (alTruthy(includeStdlib) && (stdRaw0 == nil)) { return xalReadAuthentic(secret, stdX2) }; return stdRaw0 }()),
			bindOk(
				stdObj(serr),
				func() any { if alTruthy(includeStdlib) { return func() any { if (stdRaw == nil) { return alValues(nil, alCat("Missing or unauthenticated XAO2 cache file: ", stdX2)) }; return xalDecodeXao2Safe(stdRaw) }() }; return alValues(nil, nil) }(),
			),
			gmap0(
				func() any {
					if alTruthy(includeStdlib) {
						eb := alAt(stdObj, 14)
						return xalSeedStdlibSigs(eb, 0, alLen(eb), map[any]any{})
					} else {
						return map[any]any{}
					}
				}(),
			),
			umap0(func() any { if alTruthy(includeStdlib) { return xalUnpackU64Map(alAt(stdObj, 16)) }; return map[any]any{} }()),
			cmap0(func() any { if alTruthy(includeStdlib) { return xalUnpackU64Map(alAt(stdObj, 18)) }; return map[any]any{} }()),
			func() any {
				gmap1, umap, cmap := xalMergeAllSigs(sums, gmap0, umap0, cmap0)
				return nil
			}(),
			bindOk(imap0(lerr), xalXifLoadAll(xifXps, secret, 0, map[any]any{})),
			failIf(
				alOr(
					xalXifDupCheck(0, alLen(xifXps), imap0, userPaths, map[any]any{}),
					func() any {
						return func() any {
							if alTruthy(xalXifAnyTraitP(0, alLen(xifXps), imap0)) {
								nU := alLen(xifXps)
								modExps := xalPreludeModExports(preTxt, xalImapModExports(0, nU, imap0, map[any]any{}))
								mowners := xalMergeOwnerMap(
									xmeMowners,
									xalPreludeMacroOwners(preTxt, nUser, xalMacroOwnerMap(userPaths, 0, map[any]any{})),
								)
								iowners := xalMergeOwnerMap(xmeIowners, xalImportOwnerMap(userPaths, modExps, 0, map[any]any{}))
								sowners := xalScopeOwnerMap(userPaths, modExps, 0, map[any]any{})
								return xalXifTraitCollideCheckWith(imap0, sums, nU, userPaths, mowners, iowners, sowners)
							} else {
								return nil
							}
						}()
					},
				),
			),
			bindOk(
				imap(rerr),
				xalXifRefine(
					imap0,
					xalXifContext(imap0, nUser, map[any]any{}),
					sums,
					userPaths,
					effPaths,
					hashes,
					sizes,
					compKey,
					cacheDir,
					compilerBin,
					secret,
					effSrcMap,
					nw,
				),
			),
			ictx(
				xalXifWithPins(
					xalXifContext(imap, nUser, xalStdlibOverrides(sums, gmap0, map[any]any{})),
					xalDbasePins(imap0, nUser),
				),
			),
			gmap(xalXifSeedGmap(mapKeys(alAt(ictx, 2)), alAt(ictx, 2), gmap1)),
			raws0(
				func() any {
					m0 := func() any { if alTruthy(rtRaw) { return alPut(map[any]any{}, rtX2, rtRaw) }; return map[any]any{} }()
					if alTruthy(stdRaw) {
						return alPut(m0, stdX2, stdRaw)
					} else {
						return m0
					}
				}(),
			),
			func() any {
				userX2s, compJobs, uhits, umisses, rawsMap := xalPlanAllObjs(
				userPaths,
				effPaths,
				hashes,
				sizes,
				sums,
				[]any{compilerBin, compKey, cacheDir, gmap, umap, cmap, secret, ictx, alCons(target, tcMode)},
				raws0,
			)
				return nil
			}(),
			failIf(xalRunCompileJobs(compJobs, nw)),
			allX2s(alCons(rtX2, func() any { if alTruthy(includeStdlib) { return alCons(stdX2, userX2s) }; return userX2s }())),
			btot(alWrap((1 + func() any { if alTruthy(includeStdlib) { return 1 }; return 0 }()))),
			bhits(alWrap((func() any { if alTruthy(rtHit) { return 1 }; return 0 }() + func() any { if (alTruthy(includeStdlib) && alTruthy(stdHit)) { return 1 }; return 0 }()))),
			hits(alWrap((bhits + uhits))),
			missesTot(alWrap((alWrap((btot - bhits)) + umisses))),
			meta(
				[]any{
					outElf,
					manifestPath,
					compilerLabel,
					cacheDir,
					nUser,
					includeStdlib,
					hits,
					missesTot,
					uhits,
					umisses,
					rtHit,
					stdHit,
					nw,
					bssSize,
					secret,
				},
			),
		),
		[]any{allX2s, meta, scanNs, tComp0, nil, rawsMap},
	)
}

// Wrap an incremental-pipeline error in its 6-slot result vector `#(nil nil 0 0 err nil)`.
// local
func xalPipeFail(err any) []any {
	return []any{nil, nil, 0, 0, err, nil}
}

// Execute the incremental miss pipeline with a materialized private compiler binary path and save the updated plan.
// !caps: (!io !fs !exec !actors !try)
func xalRunMissBuild(userPaths any, fstats any, srcMap any, mkey any, planPath any, manifestPath any, outElf any, compilerBin any, compKey any, compilerLabel any, secret any, target any, isA64 any, cacheDir any, nw any, bssSize any, tTot0 any, tScan0 any, stageInfo any, tcMode any) any {
	rtX2 := xalPathJoin(cacheDir, alCat("_runtime_", compKey, ".xao2"))
	rtRaw := xalReadAuthentic(secret, rtX2)
	rtHit := (!(rtRaw == nil))
	rtEntry := func() any {
		if alEqual(target, "aarch64-linux") {
			return "xa-compile-rt-xao-a64"
		} else {
			return "xa-compile-rt-xao-air-x64"
		}
	}()
	rtJob := func() any { if (!alTruthy(rtHit)) { return []any{alSym("base"), compilerBin, rtEntry, "_runtime", cacheDir, rtX2, 200000, secret} }; return nil }()
	rtPid := func() any { if (alTruthy(rtJob) && (nw > 1)) { return spawn(xalRtCompileWorker, []any{self(), rtJob}) }; return nil }()
	rtSeqJob := func() any { if (alTruthy(rtJob) && (nw <= 1)) { return rtJob }; return nil }()
	pres := xalIncrPipeline(
		userPaths,
		fstats,
		srcMap,
		rtX2,
		rtHit,
		rtRaw,
		rtSeqJob,
		manifestPath,
		outElf,
		compilerBin,
		compKey,
		compilerLabel,
		secret,
		target,
		isA64,
		cacheDir,
		nw,
		bssSize,
		tScan0,
		tcMode,
	)
	rtErr := xalJoinRtActor(rtPid)
	pipeErr := alAt(pres, 4)
	if alTruthy(pipeErr) {
		return xalFailStaged(stageInfo, pipeErr)
	} else if alTruthy(rtErr) {
		return xalFailStaged(stageInfo, rtErr)
	} else {
		allX2s := alAt(pres, 0)
		meta := alAt(pres, 1)
		scanNs := alAt(pres, 2)
		compNs := alWrap((sysTimeNs() - alAt(pres, 3)))
		rawsMap := alAt(pres, 5)
		_sp := xalSavePlan(secret, planPath, mkey, alAt(meta, 5), allX2s)
		return xalFinishBuildStaged(allX2s, nil, rawsMap, meta, tTot0, scanNs, compNs, stageInfo)
	}
}

// Ensure a bit-for-bit verified content-addressed compiler snapshot exists in the private 0700 cache-dir (mode 0700).
// !caps: (!io !fs !try)
func xalEnsureCachedCompilerSnap(cacheDir any, compKey any, compBytes any) any {
	snap := xalPathJoin(cacheDir, alCat("_compiler_", compKey, ".bin"))
	st := xalLstatQuiet(snap)
	if (alTruthy(st) &&
		((nth(2, st) & 61440) == 32768) &&
		(alHead(st) == alLen(compBytes)) &&
		(!((nth(2, st) & 64) == 0)) &&
		alTruthy(func() any {
			existing := xalReadInput(snap)
			return alAnd(existing, func() any { return alEqual(existing, compBytes) })
		}())) {
		return snap
	} else {
		wr := xaTry(
			func() any {
				return xalAtomicWrite(compBytes, snap, 448, "comp")
			},
		)
		if (alEq(alAt(wr, 0), alSym("ok")) && alTruthy(alAt(wr, 1))) {
			return snap
		} else {
			return nil
		}
	}
}

// Materialize the in-memory compiler bytes into a persistent content-addressed cache snapshot (or staging fallback) on plan miss, then run the build.
// !caps: (!io !fs !exec !actors !try)
func xalRunMissWithCompiler(userPaths any, fstats any, srcMap any, mkey any, planPath any, manifestPath any, outElf any, compilerBin any, compBytes any, compKey any, compilerLabel any, secret any, target any, isA64 any, cacheDir any, nw any, bssSize any, tTot0 any, tScan0 any, stageInfo any, tcMode any) any {
	if (!(compilerBin == nil)) {
		return xalRunMissBuild(
			userPaths,
			fstats,
			srcMap,
			mkey,
			planPath,
			manifestPath,
			outElf,
			compilerBin,
			compKey,
			compilerLabel,
			secret,
			target,
			isA64,
			cacheDir,
			nw,
			bssSize,
			tTot0,
			tScan0,
			stageInfo,
			tcMode,
		)
	} else if (compBytes == nil) {
		return xalFailStaged(stageInfo, "Cannot write the native compiler snapshot")
	} else {
		cachedSnap := xalEnsureCachedCompilerSnap(cacheDir, compKey, compBytes)
		if alTruthy(cachedSnap) {
			return xalRunMissBuild(
				userPaths,
				fstats,
				srcMap,
				mkey,
				planPath,
				manifestPath,
				outElf,
				cachedSnap,
				compKey,
				compilerLabel,
				secret,
				target,
				isA64,
				cacheDir,
				nw,
				bssSize,
				tTot0,
				tScan0,
				stageInfo,
				tcMode,
			)
		} else {
			dir, err := xalOutputStaging(outElf)
			if alTruthy(err) {
				return xalFailStaged(stageInfo, err)
			} else {
				snapshot := xalPathJoin(dir, "compiler")
				written := xaTry(
					func() any {
						return bytesWriteFile(compBytes, snapshot, 448)
					},
				)
				if alEq(alAt(written, 0), alSym("ok")) {
					stats, buildErr := xalRunMissBuild(
	userPaths,
	fstats,
	srcMap,
	mkey,
	planPath,
	manifestPath,
	outElf,
	snapshot,
	compKey,
	compilerLabel,
	secret,
	target,
	isA64,
	cacheDir,
	nw,
	bssSize,
	tTot0,
	tScan0,
	stageInfo,
	tcMode,
)
					xalRmTempDir(dir)
					return alValues(stats, buildErr)
				} else {
					xalRmTempDir(dir)
					xalCleanupStageInfo(stageInfo)
					return alValues(nil, "Cannot write the native compiler snapshot")
				}
			}
		}
	}
}

// Run an incremental manifest build using a private compiler snapshot (lazy on plan hit), checking aliases, trying the XPL2 plan fast path, and linking.
// !caps: (!io !fs !exec !actors !try)
func xalBuildManifestPrivate(manifestPath string, outElf string, compiler []any, cacheDir string, wbPair XalIntPair) any {
	workers := alHead(wbPair)
	bssSize := alTail(wbPair)
	tTot0 := sysTimeNs()
	compilerBin := alAt(compiler, 0)
	compKey := alAt(compiler, 1)
	compilerLabel := alAt(compiler, 2)
	secret := alAt(compiler, 3)
	rawTarget := alVecGetOr(compiler, 4, "x86_64-linux")
	keyPath := alVecGetOr(compiler, 5, nil)
	stagingDir := alVecGetOr(compiler, 6, nil)
	compBytes := alVecGetOr(compiler, 7, nil)
	stageInfo := alVecGetOr(compiler, 8, nil)
	preUpaths := alVecGetOr(compiler, 9, nil)
	tcMode := alVecGetOr(compiler, 10, "")
	target := xalNormTarget(func() any { if ((rawTarget == nil) || alEqual(rawTarget, "")) { return "x86_64-linux" }; return rawTarget }())
	isA64 := alEqual(target, "aarch64-linux")
	if (target == nil) {
		return xalFailStaged(
			stageInfo,
			alCat("Invalid target (expected x86_64-linux or aarch64-linux): ", rawTarget),
		)
	} else if ((workers < 0) || (workers > 64)) {
		return xalFailStaged(stageInfo, "Invalid workers (must be 0..64)")
	} else if ((bssSize < 0) || (bssSize > 268435456)) {
		return xalFailStaged(stageInfo, "Invalid bss-size (must be 0..268435456)")
	} else {
		return xalLetChain(
			xalFailStaged(stageInfo),
			(nw(func() any { if (workers <= 0) { return 4 }; return workers }()))(
				tScan0(sysTimeNs()),
				planPath(xalPathJoin(cacheDir, xalPlanFileNameFor(target))),
				bindOk(calias(cerr), xalOutputCacheAlias(outElf, cacheDir, keyPath, planPath, stagingDir)),
				failIf(calias),
				func() any {
					userPaths, merr := func() any { if alTruthy(preUpaths) { return alValues(preUpaths, nil) }; return xalReadManifest(manifestPath) }()
					return nil
				}(),
				func() any {
					alias, aliasErr := func() any { if ((!alTruthy(merr)) && (preUpaths == nil)) { return xalOutputInputAlias(outElf, alCons(compilerLabel, alCons(manifestPath, userPaths))) }; return alValues(nil, nil) }()
					return nil
				}(),
				failIf(merr),
				failIf(aliasErr),
				failWhen(alias, alCat("XAO output aliases a build input: ", alias)),
				bindOk(fstats(srcMap, ferr), xalHashAllSourcesWithSrcs(userPaths, nw)),
				nUser(xalListLen(userPaths)),
				mkey(xalManifestKey(compKey, fstats)),
				func() any {
					planOk, pIncStd, pX2s, pRaws := xalTryLoadPlanPar(secret, planPath, mkey, cacheDir, nw)
					return nil
				}(),
			),
			func() any {
				if alTruthy(planOk) {
					scanNs := alWrap((sysTimeNs() - tScan0))
					nAll := xalListLen(pX2s)
					meta := []any{
						outElf,
						manifestPath,
						compilerLabel,
						cacheDir,
						nUser,
						pIncStd,
						nAll,
						0,
						nUser,
						0,
						true,
						true,
						nw,
						bssSize,
						secret,
					}
					return xalFinishBuildStaged(pX2s, pRaws, nil, meta, tTot0, scanNs, 0, stageInfo)
				} else {
					dupErr := xalManifestDupErrWithSrcs(userPaths, nw, srcMap)
					if stringp(dupErr) {
						return xalFailStaged(stageInfo, dupErr)
					} else {
						return xalRunMissWithCompiler(
							userPaths,
							fstats,
							srcMap,
							mkey,
							planPath,
							manifestPath,
							outElf,
							compilerBin,
							compBytes,
							compKey,
							compilerLabel,
							secret,
							target,
							isA64,
							cacheDir,
							nw,
							bssSize,
							tTot0,
							tScan0,
							stageInfo,
							tcMode,
						)
					}
				}
			}(),
		)
	}
}

// Self-test helper appending an x86-64 RIP-relative instruction prefix, 4-byte placeholder, and TEXT_REL32 record.
func xalEmitRip(codeRev XalStrList, relsRev []XalIntStrPair, curLen int64, pfxBytes string, sym string) (any, any, any) {
	plen := alLen(pfxBytes)
	relOff := alWrap((curLen + plen))
	nc := alCons(bytesU32(0), alCons(pfxBytes, codeRev))
	nr := alCons(alCons(relOff, sym), relsRev)
	return nc, nr, alWrap((relOff + 4))
}

// Self-test helper appending literal machine code bytes to the synthetic object code buffer.
func xalEmitRaw(codeRev XalStrList, curLen int64, b string) (any, any) {
	return alCons(b, codeRev), alWrap((curLen + alLen(b)))
}

// Construct a synthetic x86-64 XaoObject verifying global bounds, exports table, and cross-object relocations (returns exit code 42).
func xalSelfTestBuildObj2() []any {
	return xalBinds(
		(c1(r1, l1))(xalEmitRip(nil, nil, 0, xalBytesOf([]any{72, 141, 5}), "xg_const_val"))(
			c2(l2)(xalEmitRaw(c1, l1, xalBytesOf([]any{72, 199, 0, 10, 0, 0, 0}))),
			(c3(r3, l3))(xalEmitRip(c2, r1, l2, xalBytesOf([]any{72, 141, 5}), "xm_mut_accum")),
			c4(l4)(xalEmitRaw(c3, l3, xalBytesOf([]any{72, 199, 0, 2, 0, 0, 0, 195}))),
		),
		func() any {
			pad := xalAlignPad(l4, 16)
			c5 := func() any { if (pad > 0) { return alCons(xalNops(pad), c4) }; return c4 }()
			fnOff := alWrap((l4 + pad))
			return xalBinds(
				(c6(r6, l6))(xalEmitRip(c5, r3, fnOff, xalBytesOf([]any{72, 141, 53}), "obj2_glob_bounds"))(
					c7(l7)(xalEmitRaw(c6, l6, xalBytesOf([]any{72, 139, 6, 72, 59, 70, 8, 116, 6, 184, 91, 0, 0, 0, 195}))),
					(c8(r8, l8))(xalEmitRip(c7, r6, l7, xalBytesOf([]any{72, 141, 21}), "xg_const_val")),
					c9(l9)(
						xalEmitRaw(
							c8,
							l8,
							xalBytesOf(
								[]any{
									72,
									59,
									86,
									8,
									115,
									6,
									184,
									92,
									0,
									0,
									0,
									195,
									72,
									59,
									86,
									16,
									114,
									6,
									184,
									92,
									0,
									0,
									0,
									195,
								},
							),
						),
					),
					c10(l10)(
						xalEmitRaw(
							c9,
							l9,
							xalBytesOf([]any{72, 139, 70, 16, 72, 59, 70, 24, 116, 6, 184, 93, 0, 0, 0, 195}),
						),
					),
					(c11(r11, l11))(xalEmitRip(c10, r8, l10, xalBytesOf([]any{72, 141, 13}), "xm_mut_accum")),
					c12(l12)(
						xalEmitRaw(
							c11,
							l11,
							xalBytesOf(
								[]any{
									72,
									59,
									78,
									24,
									115,
									6,
									184,
									94,
									0,
									0,
									0,
									195,
									72,
									59,
									78,
									32,
									114,
									6,
									184,
									94,
									0,
									0,
									0,
									195,
								},
							),
						),
					),
					c13(l13)(
						xalEmitRaw(
							c12,
							l12,
							xalBytesOf([]any{72, 139, 70, 32, 72, 59, 70, 40, 116, 6, 184, 95, 0, 0, 0, 195}),
						),
					),
					(c14(r14, l14))(xalEmitRip(c13, r11, l13, xalBytesOf([]any{76, 139, 5}), "obj2_exports_ref")),
					c15(l15)(xalEmitRaw(c14, l14, xalBytesOf([]any{77, 139, 0}))),
					(c16(r16, l16))(xalEmitRip(c15, r14, l15, xalBytesOf([]any{76, 141, 13}), "obj2_name_cstr")),
					c17(l17)(
						xalEmitRaw(
							c16,
							l16,
							xalBytesOf([]any{77, 57, 200, 116, 6, 184, 99, 0, 0, 0, 195, 72, 139, 2, 72, 3, 1}),
						),
					),
					(c18(r18, l18))(xalEmitRip(c17, r16, l17, xalBytesOf([]any{76, 139, 5}), "rt_ptr_to_obj2")),
					c19(_l19)(xalEmitRaw(c18, l18, xalBytesOf([]any{73, 3, 0, 195}))),
				),
				func() any {
					cdata := bytesConcat([]any{bytesU64(30), bytesU64(0), "mock-fn", bytesByte(0), bytesU64(0), xalZeros(48)})
					return xalBuildObj(
						"o_mock2_",
						"init_obj2",
						nil,
						bytesConcat(reverse(c19)),
						[]any{alCons("init_obj2", 0), alCons("obj2_get_exit_code", fnOff)},
						reverse(r18),
						bytesU64(0),
						[]any{alCons("xg_const_val", 0)},
						bytesU64(0),
						[]any{alCons("xm_mut_accum", 0)},
						cdata,
						[]any{
							alCons("obj2_cval", 0),
							alCons("obj2_clo_ptr", 8),
							alCons("obj2_name_cstr", 16),
							alCons("obj2_exports_ref", 24),
							alCons("obj2_glob_bounds", 32),
						},
						[]any{
							alCons(8, "obj2_get_exit_code"),
							alCons(24, "xa_exports_table"),
							alCons(32, "xa_user_globals_start"),
							alCons(40, "xa_const_globals_start"),
							alCons(48, "xa_const_globals_end"),
							alCons(56, "xa_mut_globals_start"),
							alCons(64, "xa_mut_globals_end"),
							alCons(72, "xa_user_globals_end"),
						},
						[]any{[]any{"mock-fn", "obj2_clo_ptr", "obj2_name_cstr", 0}},
					)
				}(),
			)
		}(),
	)
}

// Self-test suite validating signature scanning, module exports, XSG8 round-trip, !unique/cap masks, XIF1 parsing, and CLI bounds.
func xalRunSelfTestSigs() any {
	sample := bytesConcat(
		[]any{
			"; comment (def fake (x) x)\n",
			"(def g-str () \"(def in-str (a) a)\")\n",
			"'(def quoted-fn (q) q)\n",
			"'\"str-clears-quote\" (def after-str (s) s)\n",
			"(defun add-two ; inline comment\n",
			"  (a b) (+ a b *ext-g* (ext-fn a)))\n",
			"(def- helper () nil)\n",
			"(def zero-nil nil 7)\n",
		},
	)
	sig := xalScanSigs(sample)
	df := alAt(sig, 0)
	ldf := alAt(sig, 1)
	refs := alAt(sig, 3)
	var extE0 XalStrAnyPair = alCons("ext-fn", 1)
	var extE1 XalStrAnyPair = alCons("mut", alCons(1, 1))
	var extE2 XalStrAnyPair = alCons("log1", alCons(1, alCons(0, 1)))
	var extE3 XalStrAnyPair = alCons("um", alCons(2, alCons(1, 257)))
	extStr := xalFormatExterns([]any{extE0, extE1, extE2, extE3})
	if (!((alLen(df) == 4) &&
		(alGet(df, "g-str") == 0) &&
		(alGet(df, "after-str") == 1) &&
		(alGet(df, "add-two") == 2) &&
		(alGet(df, "zero-nil") == 0))) {
		return "Self-test failed: bad defuns map"
	} else if (!((alLen(ldf) == 1) && (alGet(ldf, "helper") == 0))) {
		return "Self-test failed: bad local-defuns map"
	} else if (!(alHas(refs, "*ext-g*") && alHas(refs, "ext-fn"))) {
		return "Self-test failed: missing referenced_syms"
	} else if (alHas(refs, "fake") || alHas(refs, "in-str")) {
		return "Self-test failed: comment or string leaked into referenced_syms"
	} else if alHas(df, "quoted-fn") {
		return "Self-test failed: quoted-fn wrongly recorded as defun"
	} else if (!(alEqual(extStr, "((\"ext-fn\" . 1) (\"mut\" 1 . 1) (\"log1\" 1 0 . 1) (\"um\" 2 1 . 257))\n"))) {
		return alCat("Self-test failed: bad format-externs: ", extStr)
	} else if alTruthy(func() any {
		evilNm := "z . 0)) ((xif-sig \"id-vec\" 1 (def id-vec (v) -> !vec nil))) ;"
		evilExt := xalFormatExterns([]any{alCons(evilNm, 0)})
		parsedE := parseLisp(evilExt)
		return (!(pairp(parsedE) &&
			(alTail(parsedE) == nil) &&
			pairp(alHead(parsedE)) &&
			(alTail(alHead(parsedE)) == nil) &&
			alEqual(alHead(alHead(alHead(parsedE))), evilNm) &&
			(alTail(alHead(alHead(parsedE))) == 0)))
	}()) {
		return "Self-test failed: xal-format-externs did not neutralize symbol injection"
	} else if (!(alHas(alAt(xalScanSigs("(def f (xs) `(1 ,@xs))\n"), 3), "xa-std-proper-list-p"))) {
		return "Self-test failed: ,@ splice scanner missed xa-std-proper-list-p ref"
	} else if (!(alTruthy(xalIsIntSlice("99999999999999999999", 0, 20)))) {
		return "Self-test failed: BigInt token should scan as integer"
	} else {
		modSample := bytesConcat(
			[]any{
				"(import base)\n",
				"(module util.math (export add typed)\n",
				"  (import helper :as h)\n",
				"  (def- priv (x) x)\n",
				"  (def unexp () 1)\n",
				"  (def add (a b) (+ a b))\n",
				"  (def typed ((x i64) (y (vec i64))) -> i64 (+ x 1)))\n",
			},
		)
		msig := xalScanSigs(modSample)
		mdf := alAt(msig, 0)
		mldf := alAt(msig, 1)
		mimps := alAt(msig, 4)
		if (!((alLen(mdf) == 2) &&
			(alGet(mdf, "util.math/add") == 2) &&
			(alGet(mdf, "util.math/typed") == 2))) {
			return "Self-test failed: bad module exported defuns map"
		} else if (!((alLen(mldf) == 2) &&
			(alGet(mldf, "util.math/priv") == 1) &&
			(alGet(mldf, "util.math/unexp") == 0))) {
			return "Self-test failed: bad module local-defuns map"
		} else if (!(alHas(mimps, "base") && alHas(mimps, "helper"))) {
			return "Self-test failed: missing module imports"
		} else if alTruthy(func() any {
			_ov, okOv := xalParseIntSlice("99999999999999999999", 0, 20)
			return okOv
		}()) {
			return "Self-test failed: integer overflow was not rejected"
		} else if (xalErrOf(xalParseCli([]any{"--workers", "65"}, xalDefaultCliOpts())) == nil) {
			return "Self-test failed: --workers 65 was not rejected"
		} else if (xalErrOf(xalParseCli([]any{"--bss-size", "268435457"}, xalDefaultCliOpts())) == nil) {
			return "Self-test failed: --bss-size > 256MiB was not rejected"
		} else if __xar_cond := alOr(xalRunSelfTestXif(), func() any { return xalRunSelfTestXifClosure() }); alTruthy(__xar_cond) {
			return __xar_cond
		} else {
			sA1 := alAt(xalScanSigs("(struct pt (x i64))\n"), 7)
			sA2 := alAt(xalScanSigs("(struct pt (x i64) (y i64))\n"), 7)
			sB1 := alAt(xalScanSigs("(data box (Box (v i64)))\n"), 7)
			sB2 := alAt(xalScanSigs("(data box (Box (v i64)) Empty)\n"), 7)
			sC1 := alAt(xalScanSigs("(defmacro m (x) x)\n"), 7)
			sC2 := alAt(xalScanSigs("(defmacro m (x) (+ x 1))\n"), 7)
			sD1 := alAt(xalScanSigs("(module foo (export a) (import b :only (x) :as c) (def a () 1))\n"), 7)
			sD2 := alAt(xalScanSigs("(module foo (export a) (import b :only (x y) :as c) (def a () 1))\n"), 7)
			sD3 := alAt(xalScanSigs("(module foo (export a) (import b :only (x) :as d) (def a () 1))\n"), 7)
			sD4 := alAt(xalScanSigs("(module foo (export a e) (import b :only (x) :as c) (def a () 1))\n"), 7)
			cmap0 := alPut(map[any]any{}, "u.aln", xalScanSummary(
				"(struct pt (x i64))\n(def f () 1)\n",
				30,
				7,
				"0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef",
			))
			blob := xalEncSigEntries([]any{"u.aln"}, cmap0, []any{bytesU32(1), "XSG8"})
			cmap1 := xalDecSigEntries(blob, 8, alLen(blob), 1, map[any]any{})
			sumU := xalScanSummary(
				"(def mut ((v !vec)) -> !vec v)\n",
				31,
				1,
				"1111111111111111111111111111111111111111111111111111111111111111",
			)
			sumS := xalScanSummary(
				"(def mut ((v vec)) -> vec v)\n",
				30,
				1,
				"2222222222222222222222222222222222222222222222222222222222222222",
			)
			umapU := xalUnpackU64Map(alAt(sumU, 8))
			umapS := xalUnpackU64Map(alAt(sumS, 8))
			extU := xalFormatExterns([]any{alCons("mut", xalExtSigVal("mut", 1, umapU, map[any]any{}))})
			extS := xalFormatExterns([]any{alCons("mut", xalExtSigVal("mut", 1, umapS, map[any]any{}))})
			sumM := xalScanSummary(
				"(def mfn ((a i64) (b !i64-vec) (c (vec i64)) (d !map (> (len d) 0))) -> i64 0)\n",
				79,
				1,
				"3333333333333333333333333333333333333333333333333333333333333333",
			)
			umapM := xalUnpackU64Map(alAt(sumM, 8))
			sumMod := xalScanSummary(
				"(module um (export mu) (def mu ((v !vec)) -> !vec v) (def hu ((v !vec)) v))\n",
				73,
				1,
				"4444444444444444444444444444444444444444444444444444444444444444",
			)
			umapMod := xalUnpackU64Map(alAt(sumMod, 8))
			sumC0 := xalScanSummary(
				"(def cfn (x) x)\n",
				15,
				1,
				"5555555555555555555555555555555555555555555555555555555555555555",
			)
			sumC1 := xalScanSummary(
				"(def cfn (x) !io (print x))\n",
				27,
				1,
				"6666666666666666666666666666666666666666666666666666666666666666",
			)
			sumC2 := xalScanSummary(
				"(def cret ((x i64)) -> (vec i64) (!fs-ro !dyn) x)\n",
				50,
				1,
				"7777777777777777777777777777777777777777777777777777777777777777",
			)
			sumC3 := xalScanSummary(
				"(def cnil nil -> (i64 (> result 0)) (!io !try) 1)\n",
				49,
				1,
				"8888888888888888888888888888888888888888888888888888888888888888",
			)
			sumCm := xalScanSummary(
				"(module cm (export cpub) (def cpub () !exec 1) (def chid () !net 2))\n",
				73,
				1,
				"9999999999999999999999999999999999999999999999999999999999999999",
			)
			sumFfi1 := xalScanSummary(
				"(def f1 (p) !ffi (ffi-ptr-add p 8))\n",
				36,
				1,
				"c1c1c1c1c1c1c1c1c1c1c1c1c1c1c1c1c1c1c1c1c1c1c1c1c1c1c1c1c1c1c1c1",
			)
			sumFfi2 := xalScanSummary(
				"(def f2 (p) (!ffi !ffi) (ffi-read-i64 p 0))\n",
				44,
				1,
				"c2c2c2c2c2c2c2c2c2c2c2c2c2c2c2c2c2c2c2c2c2c2c2c2c2c2c2c2c2c2c2c2",
			)
			sumFfi3 := xalScanSummary(
				"(def f3 (p) (!io !ffi) (ffi-write-i64 p 0 1))\n",
				46,
				1,
				"c3c3c3c3c3c3c3c3c3c3c3c3c3c3c3c3c3c3c3c3c3c3c3c3c3c3c3c3c3c3c3c3",
			)
			sumExt1 := xalScanSummary(
				"(extern-c c-hypot \"hypot\" ((x f64) (y f64)) -> f64)\n",
				52,
				1,
				"c4c4c4c4c4c4c4c4c4c4c4c4c4c4c4c4c4c4c4c4c4c4c4c4c4c4c4c4c4c4c4c4",
			)
			sumExt2 := xalScanSummary(
				"(extern-c c-hypot \"hypot\" ((x f64) (y f64)) -> i64)\n",
				52,
				1,
				"c5c5c5c5c5c5c5c5c5c5c5c5c5c5c5c5c5c5c5c5c5c5c5c5c5c5c5c5c5c5c5c5",
			)
			cpmC0 := xalUnpackU64Map(alAt(sumC0, 9))
			cpmC1 := xalUnpackU64Map(alAt(sumC1, 9))
			cpmC2 := xalUnpackU64Map(alAt(sumC2, 9))
			cpmC3 := xalUnpackU64Map(alAt(sumC3, 9))
			cpmCm := xalUnpackU64Map(alAt(sumCm, 9))
			cpmF1 := xalUnpackU64Map(alAt(sumFfi1, 9))
			cpmF2 := xalUnpackU64Map(alAt(sumFfi2, 9))
			cpmF3 := xalUnpackU64Map(alAt(sumFfi3, 9))
			ccache0 := alPut(map[any]any{}, "c.aln", sumC1)
			cblob := xalEncSigEntries([]any{"c.aln"}, ccache0, []any{bytesU32(1), "XSG8"})
			ccache1 := xalDecSigEntries(cblob, 8, alLen(cblob), 1, map[any]any{})
			sumMm := xalScanSummary(
				"(module m (def helper () 99))\n(module n (export g) (def g () (helper)))\n",
				72,
				1,
				"aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa",
			)
			sumMmLoc := xalScanSummary(
				"(module m (def helper () 99) (def f () (helper)))\n",
				50,
				1,
				"bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb",
			)
			hlpTok := alCat(bytesU32(6), "helper")
			fTok := alCat(bytesU32(1), "f")
			if ((stringFind(alAt(sumMm, 5), hlpTok, 0) < 0) ||
				(stringFind(alAt(sumMmLoc, 5), hlpTok, 0) >= 0) ||
				(stringFind(alAt(sumMmLoc, 10), hlpTok, 0) < 0)) {
				return "Self-test failed: cross-module top-level extern hidden by sibling module def"
			} else if (alEqual(sA1, sA2) ||
				alEqual(sB1, sB2) ||
				alEqual(sC1, sC2) ||
				alEqual(sD1, sD2) ||
				alEqual(sD1, sD3) ||
				alEqual(sD1, sD4) ||
				(!(alEqual(alAt(alGet(cmap1, "u.aln"), 7), sA1))) ||
				(stringFind(alAt(alGet(cmap1, "u.aln"), 10), fTok, 0) < 0)) {
				return "Self-test failed: XSG8 decl signature or pruned-refs round-trip mismatch"
			} else if ((!(alEqual(alGet(umapU, "mut"), 1))) ||
				alHas(umapS, "mut") ||
				alEqual(alAt(sumU, 7), alAt(sumS, 7)) ||
				(!(alEqual(alGet(umapM, "mfn"), 10))) ||
				(!(alEqual(alGet(umapMod, "um/mu"), 1))) ||
				alHas(umapMod, "um/hu")) {
				return "Self-test failed: !unique umask extraction or hash invalidation"
			} else if ((!(alEqual(extU, "((\"mut\" 1 . 1))\n"))) || (!(alEqual(extS, "((\"mut\" . 1))\n")))) {
				return alCat("Self-test failed: !unique externs formatting: ", extU, " / ", extS)
			} else if (alHas(cpmC0, "cfn") ||
				(!(alEqual(alGet(cpmC1, "cfn"), 1))) ||
				alEqual(alAt(sumC0, 7), alAt(sumC1, 7)) ||
				(!(alEqual(alGet(cpmC2, "cret"), 258))) ||
				(!(alEqual(alGet(cpmC3, "cnil"), 129))) ||
				(!(alEqual(alGet(cpmCm, "cm/cpub"), 16))) ||
				alHas(cpmCm, "cm/chid") ||
				(!(alEqual(alAt(alGet(ccache1, "c.aln"), 9), alAt(sumC1, 9)))) ||
				(!(alEqual(alGet(cpmF1, "f1"), 512))) ||
				(!(alEqual(alGet(cpmF2, "f2"), 512))) ||
				(!(alEqual(alGet(cpmF3, "f3"), 513))) ||
				alEqual(alAt(sumExt1, 7), alAt(sumExt2, 7)) ||
				(!alTruthy(xalCchkMaskValidP(512))) ||
				(!alTruthy(xalCchkMaskValidP(1023))) ||
				alTruthy(xalCchkMaskValidP(1024)) ||
				(!alTruthy(xalCchkMaskValidP(66048))) ||
				(!alTruthy(xalCchkMaskValidP(66559))) ||
				alTruthy(xalCchkMaskValidP(66560)) ||
				(!(alTruthy(xalUnitMayHaveIfaceP("(extern-c c-h \"hypot\" ((x f64)) -> f64)\n")))) ||
				(!(alTruthy(xalUnitMayHaveIfaceP("(export-c \"my_fn\" my-fn ((x i64)) -> i64)\n"))))) {
				return "Self-test failed: effect cap cmask scan, !ffi bit 9, hash invalidation, or XSG8 cap round-trip"
			} else {
				return nil
			}
		}
	}
}

// Interface (XIF1) protocol: trigger/meta/sig lines parse, escaped weird names round-trip, bad input is rejected
func xalRunSelfTestXif() any {
	txt := bytesConcat(
		[]any{
			"XIF1\n",
			"T pt make-pt mod:m a\\sb\n",
			"M (__xa_struct_meta \"pt\" 1 (0) 0 (any) nil)\n",
			"S make-pt 1 (def make-pt ((x any)) -> pt nil)\n",
			"S a\\s\"b 1 (def |a \"b| ((x i64)) -> i64 nil)\n",
		},
	)
	rec, err := xalXifParse(txt)
	if alTruthy(err) {
		return alCat("Self-test failed: interface parse: ", err)
	} else if (!(alEqual(alAt(rec, 0), []any{"pt", "make-pt", "mod:m", "a b"}) &&
		(xalListLen(alAt(rec, 1)) == 1) &&
		alEqual(alHead(alAt(rec, 1)), "(__xa_struct_meta \"pt\" 1 (0) 0 (any) nil)") &&
		(xalListLen(alAt(rec, 2)) == 2) &&
		alEqual(alAt(alHead(alAt(rec, 2)), 0), "make-pt") &&
		(alAt(alHead(alAt(rec, 2)), 1) == 1) &&
		alEqual(alAt(alHead(alAt(rec, 2)), 2), "(def make-pt ((x any)) -> pt nil)") &&
		alEqual(alAt(alHead(alTail(alAt(rec, 2))), 0), "a \"b") &&
		alEqual(xalXifMetaName("(__xa_struct_meta \"p\\\"t\" 1)"), "p\"t"))) {
		return "Self-test failed: bad interface record"
	} else if alTruthy(func() any {
		smap := alPut(map[any]any{}, "a \"b", []any{0, 1, "(def |a \"b| ((x i64)) -> i64 nil)"})
		sits := xalXifSigItems([]any{"a \"b"}, smap, nil)
		parsedS := parseLisp(alHead(sits))
		return (!(pairp(parsedS) && (alTail(parsedS) == nil) && alEqual(nth(1, alHead(parsedS)), "a \"b")))
	}()) {
		return "Self-test failed: xal-xif-sig-items did not escape quote in name"
	} else if (!(alTruthy(xalErrOf(xalXifParse("XIF0\n"))) &&
		alTruthy(xalErrOf(xalXifParse("XIF1\nS broken\n"))) &&
		alTruthy(xalErrOf(xalXifParse("XIF1\nS f 1 (def g (x) nil)\n"))) &&
		alTruthy(xalErrOf(xalXifParse("XIF1\nS f 1 (def f (x) nil) (def h () nil)\n"))) &&
		alTruthy(xalErrOf(xalXifParse("XIF1\nM (def bogus () 1)\n"))) &&
		alTruthy(xalErrOf(xalXifParse("XIF1\nT bad\\q\n"))))) {
		return "Self-test failed: malformed interface accepted"
	} else {
		return xalBinds(
			(k1(m1)(xalIfaceHeaderKey("(struct pt (x i64))\n(def f ((a i64)) -> i64 (+ a 1))\n", "fh1")))(
				k2(m2)(xalIfaceHeaderKey("; comment\n(struct pt (x i64))\n(def f ((a i64)) -> i64 (+ a 999))\n", "fh2")),
				k3(m3)(xalIfaceHeaderKey("(struct pt (x i64))\n(def f ((a i64)) -> f64 (+ a 1))\n", "fh3")),
				k4(m4)(xalIfaceHeaderKey("(def plain (x) (+ x 1))\n", "fh4")),
				k5(m5)(xalIfaceHeaderKey("(defmacro m (x) x)\n(def f ((a i64)) -> i64 a)\n", "fh5")),
				k6(m6)(xalIfaceHeaderKey("(def |f x| ((a i64)) -> i64 a)\n", "fh6")),
			),
			func() any {
				if (!(alTruthy(m1) && alTruthy(m2) && alEqual(k1, k2) && (!(alEqual(k1, "fh1"))))) {
					return "Self-test failed: xal-iface-header-key changed on body-only edit"
				} else if ((!alTruthy(m3)) || alEqual(k1, k3)) {
					return "Self-test failed: xal-iface-header-key missed return-type change"
				} else if alTruthy(m4) {
					return "Self-test failed: xal-iface-header-key false positive on untyped file"
				} else if (!(alTruthy(m5) && alEqual(k5, "fh5"))) {
					return "Self-test failed: xal-iface-header-key did not fail closed on defmacro"
				} else if (!(alTruthy(m6) && alEqual(k6, "fh6"))) {
					return "Self-test failed: xal-iface-header-key did not fail closed on |...|"
				} else {
					return xalRunSelfTestT7Types()
				}
			}(),
		)
	}
}

// Verify XIF1 stub validation, header-key invalidation, and XSG8 sig scanning for T7 effect-poly defs and new types.
func xalRunSelfTestT7Types() any {
	stubOpt := "(def (option-map a b !e) ((o (Option a)) (f (fn (a) b !e))) -> (Option b) !e nil)"
	stubT7 := "(def (t7-fn !e) ((x (? i64)) (t (tuple i64 str)) (fut (future i64))) -> (? (tuple i64 str)) (!io !e) nil)"
	stubBadHdr := "(def (bad-fn 123) ((x i64)) -> i64 nil)"
	srcEff1 := "(def (option-map a b !e) ((o (Option a)) (f (fn (a) b !e))) -> (Option b) !e (match o ((Some x) (Some (f x))) (None None)))\n"
	srcEff2 := "(def (option-map a b !e) ((o (Option a)) (f (fn (a) b !e))) -> (Option b) !e (match o ((Some x) (Some (f x))) (None (None))))\n"
	srcEff3 := "(def (option-map a b !e) ((o (Option a)) (f (fn (a) b !e))) -> (Option b) (!io !e) (match o ((Some x) (Some (f x))) (None None)))\n"
	srcEff4 := "(def (option-map a b !e) ((o (Option a)) (f (fn (a) b (!io !e)))) -> (Option b) !e (match o ((Some x) (Some (f x))) (None None)))\n"
	srcCap1 := "(def log-x ((x i64)) -> i64 !io x)\n"
	srcCap2 := "(def log-x ((x i64)) -> i64 !net x)\n"
	srcT7a := "(def f ((x (? i64)) (t (tuple i64 str)) (fut (future i64))) -> (? (tuple i64 str)) (if (null x) nil (vec (force fut) \"ok\")))\n"
	srcT7b := "(def f ((x (? i64)) (t (tuple i64 str)) (fut (future i64))) -> (? (tuple i64 str)) nil)\n"
	srcT7c := "(def f ((x (? str)) (t (tuple i64 str)) (fut (future i64))) -> (? (tuple i64 str)) nil)\n"
	srcType1 := "(type OptInt (? i64))\n"
	srcType2 := "(type OptInt (? str))\n"
	sigEff := xalScanSigs(srcEff1)
	sigIoe := xalScanSigs(srcEff3)
	sigRev := xalScanSigs("(def (rev-cap !e) ((f (fn () i64 (!e !net)))) -> i64 (!e !net) (f))\n")
	sigMod := xalScanSigs("(module em (export om) (def (om a b !e) ((o (Option a)) (f (fn (a) b !e))) -> (Option b) (!io !e) o))\n")
	dhT1 := alAt(xalScanSigs(srcType1), 7)
	dhT2 := alAt(xalScanSigs(srcType2), 7)
	if (!(alTruthy(xalXifValidStubP("option-map", stubOpt)))) {
		return "Self-test failed: xal-xif-valid-stub-p rejected effect-poly option-map stub"
	} else if (!(alTruthy(xalXifValidStubP("t7-fn", stubT7)))) {
		return "Self-test failed: xal-xif-valid-stub-p rejected T7 (?/tuple/future/!e) stub"
	} else if alTruthy(xalXifValidStubP("bad-fn", stubBadHdr)) {
		return "Self-test failed: xal-xif-valid-stub-p accepted non-symbol generic header"
	} else if alTruthy(xalXifValidStubP("bad-dot", "(def (bad-dot a) (x) nil . tail)")) {
		return "Self-test failed: xal-xif-valid-stub-p accepted improper stub list"
	} else if (!((alGet(alAt(sigEff, 0), "option-map") == 2) &&
		(!(alHas(alAt(sigEff, 9), "option-map"))) &&
		(alGet(alAt(sigIoe, 0), "option-map") == 2) &&
		(alGet(alAt(sigIoe, 9), "option-map") == 1) &&
		(alGet(alAt(sigRev, 0), "rev-cap") == 1) &&
		(alGet(alAt(sigRev, 9), "rev-cap") == 8) &&
		(alGet(alAt(sigMod, 0), "em/om") == 2) &&
		(alGet(alAt(sigMod, 9), "em/om") == 1) &&
		(alLen(alAt(xalScanSigs("(def (. a) (x) x)\n(def (g . b) (x) x)\n"), 0)) == 0))) {
		return "Self-test failed: XSG8 scanner missed generic/effect-poly def arity, cap mask, or malformed header rejection"
	} else if alEqual(dhT1, dhT2) {
		return "Self-test failed: XSG8 decl hash missed (type ...) alias change"
	} else if (!(alTruthy(xalUnitMayHaveIfaceP(srcEff1)) &&
		alTruthy(xalUnitMayHaveIfaceP(srcT7a)) &&
		alTruthy(xalUnitMayHaveIfaceP(srcType1)) &&
		alTruthy(xalUnitMayHaveIfaceP("(def f (x) !io (print x))\n")) &&
		alTruthy(xalUnitMayHaveIfaceP("(def f (x) (!io !net) (print x))\n")) &&
		alTruthy(xalUnitMayHaveIfaceP("(def f (x) (|!io|) (print x))\n")) &&
		alTruthy(xalUnitMayHaveIfaceP("(def f (x) (\\!io) (print x))\n")) &&
		alTruthy(xalUnitMayHaveIfaceP("(def f (x) (|!io| !net) (print x))\n")) &&
		(!(alTruthy(xalUnitMayHaveIfaceP("(def plain (x) (+ x 1))\n")))))) {
		return "Self-test failed: xal-unit-may-have-iface-p regression on T7 forms"
	} else {
		return xalBinds(
			(ke1(me1)(xalIfaceHeaderKey(srcEff1, "e1")))(
				ke2(me2)(xalIfaceHeaderKey(srcEff2, "e2")),
				ke3(me3)(xalIfaceHeaderKey(srcEff3, "e3")),
				ke4(me4)(xalIfaceHeaderKey(srcEff4, "e4")),
				kc1(mc1)(xalIfaceHeaderKey(srcCap1, "c1")),
				kc2(mc2)(xalIfaceHeaderKey(srcCap2, "c2")),
				kt1(mt1)(xalIfaceHeaderKey(srcT7a, "t1")),
				kt2(mt2)(xalIfaceHeaderKey(srcT7b, "t2")),
				kt3(mt3)(xalIfaceHeaderKey(srcT7c, "t3")),
			),
			func() any {
				if (!(alTruthy(me1) && alTruthy(me2) && alEqual(ke1, ke2) && (!(alEqual(ke1, "e1"))))) {
					return "Self-test failed: xal-iface-header-key failed on effect-poly body-only edit"
				} else if ((!alTruthy(me3)) || alEqual(ke1, ke3)) {
					return "Self-test failed: xal-iface-header-key missed !e -> (!io !e) cap change"
				} else if ((!alTruthy(me4)) || alEqual(ke1, ke4)) {
					return "Self-test failed: xal-iface-header-key missed fn effect param change"
				} else if ((!alTruthy(mc1)) || (!alTruthy(mc2)) || alEqual(kc1, kc2)) {
					return "Self-test failed: xal-iface-header-key missed !io -> !net cap change"
				} else if (!(alTruthy(mt1) && alTruthy(mt2) && alEqual(kt1, kt2) && (!(alEqual(kt1, "t1"))))) {
					return "Self-test failed: xal-iface-header-key changed on (?/tuple/future) body-only edit"
				} else if ((!alTruthy(mt3)) || alEqual(kt1, kt3)) {
					return "Self-test failed: xal-iface-header-key missed (? i64) -> (? str) change"
				} else {
					return xalRunSelfTestT7MultiUnitEff()
				}
			}(),
		)
	}
}

// Verify multi-unit XIF1/XSG8 propagation and !e -> (!io !e) header-key invalidation for effect-polymorphic apply-e.
func xalRunSelfTestT7MultiUnitEff() any {
	stubAe := "(def (apply-e !e) ((f (fn (i64) i64 !e)) (x i64)) -> i64 !e nil)"
	stubAeIo := "(def (apply-e !e) ((f (fn (i64) i64 !e)) (x i64)) -> i64 (!io !e) nil)"
	srcU0E := "(def (apply-e !e) ((f (fn (i64) i64 !e)) (x i64)) -> i64 !e (f x))\n"
	srcU0E2 := "(def (apply-e !e) ((f (fn (i64) i64 !e)) (x i64)) -> i64 !e (+ (f x) 1))\n"
	srcU0Ioe := "(def (apply-e !e) ((f (fn (i64) i64 !e)) (x i64)) -> i64 (!io !e) (f x))\n"
	srcU0NoretE := "(def (apply-e !e) ((f (fn (i64) i64 !e)) (x i64)) !e (f x))\n"
	srcU0NoretIoe := "(def (apply-e !e) ((f (fn (i64) i64 !e)) (x i64)) (!io !e) (f x))\n"
	srcU1 := "(def main () -> i64 !io (apply-e (lambda ((n i64)) -> i64 (+ n 1)) 41))\n"
	xifU0Txt := alCat("XIF1\nT apply-e\nS apply-e 2 ", stubAe, "\n")
	sumU0E := xalScanSummary(
		srcU0E,
		alLen(srcU0E),
		1,
		"1111111111111111111111111111111111111111111111111111111111111111",
	)
	sumU0Ioe := xalScanSummary(
		srcU0Ioe,
		alLen(srcU0Ioe),
		2,
		"2222222222222222222222222222222222222222222222222222222222222222",
	)
	sumU1 := xalScanSummary(
		srcU1,
		alLen(srcU1),
		1,
		"3333333333333333333333333333333333333333333333333333333333333333",
	)
	cmU0E := xalUnpackU64Map(alAt(sumU0E, 9))
	cmU0Ioe := xalUnpackU64Map(alAt(sumU0Ioe, 9))
	recU0, perr := xalXifParse(xifU0Txt)
	if (alTruthy(perr) ||
		(!(alTruthy(xalXifValidStubP("apply-e", stubAe)))) ||
		(!(alTruthy(xalXifValidStubP("apply-e", stubAeIo))))) {
		return "Self-test failed: XIF1 rejected apply-e effect-poly stub"
	} else {
		imap := alPut(alPut(map[any]any{}, 0, recU0), 1, []any{nil, nil, nil})
		ictx := xalXifContext(imap, 2, map[any]any{})
		xifForU1 := xalXifTextFor(1, alAt(sumU1, 5), alAt(sumU1, 10), "", ictx)
		return xalBinds(
			(ka1(ma1)(xalIfaceHeaderKey(srcU0E, "ae1")))(
				ka2(ma2)(xalIfaceHeaderKey(srcU0E2, "ae2")),
				ka3(ma3)(xalIfaceHeaderKey(srcU0Ioe, "ae3")),
				kn1(mn1)(xalIfaceHeaderKey(srcU0NoretE, "an1")),
				kn2(mn2)(xalIfaceHeaderKey(srcU0NoretIoe, "an2")),
			),
			func() any {
				if (stringFind(xifForU1, alCat("(xif-sig \"apply-e\" 2 ", stubAe, ")"), 0) < 0) {
					return "Self-test failed: multi-unit XIF1 did not propagate apply-e effect-poly stub to caller unit"
				} else if (alHas(cmU0E, "apply-e") ||
					(!(alGet(cmU0Ioe, "apply-e") == 1)) ||
					alEqual(alAt(sumU0E, 7), alAt(sumU0Ioe, 7))) {
					return "Self-test failed: XSG8 cmask or decl-hash missed apply-e !e -> (!io !e) change"
				} else if (!(alTruthy(ma1) && alTruthy(ma2) && alEqual(ka1, ka2) && (!(alEqual(ka1, "ae1"))))) {
					return "Self-test failed: xal-iface-header-key changed on apply-e body-only edit"
				} else if ((!alTruthy(ma3)) || alEqual(ka1, ka3)) {
					return "Self-test failed: xal-iface-header-key missed apply-e !e -> (!io !e) invalidation"
				} else if ((!alTruthy(mn1)) || (!alTruthy(mn2)) || alEqual(kn1, kn2)) {
					return "Self-test failed: xal-iface-header-key missed no-ret apply-e !e -> (!io !e) invalidation"
				} else {
					return xalRunSelfTestW8Fixes()
				}
			}(),
		)
	}
}

// Verify W8 linker fixes: string return type + !io cap scanning, sole-body !io/(!io) not misparsed as caps,
// untyped (values ...) XIF1 trigger, bit-16 clo-ok verification, CAP_CHECKED high-bit rejection at the
// XAO1, binary cchk, and link-check boundaries, the private-xao-v8 cache key bump, and the tc CLI flags.
func xalRunSelfTestW8Fixes() any {
	sStr := xalScanSigs("(def f () -> \"i64\" !io (print 1))\n")
	sSb1 := xalScanSigs("(def f (!io) !io)\n")
	sSb2 := xalScanSigs("(def f () (!io))\n")
	cmStr := alAt(sStr, 9)
	cmSb1 := alAt(sSb1, 9)
	cmSb2 := alAt(sSb2, 9)
	mvSrc := "(def get-p () (values 1 2))\n"
	baseOpts := xalDefaultCliOpts()
	x6After := xalXao6Cmd([]any{"comp", "--call", "xa-compile-xao-air-x64", "--strict-types", "--arg", "u0"})
	x6Notc := xalXao6Cmd([]any{"comp", "--call", "xa-compile-xao-a64", "--no-typecheck", "--arg", "u0"})
	x6Before := xalXao6Cmd([]any{"comp", "--strict-types", "--call", "xa-compile-xao-air-x64", "--arg", "u0"})
	x6ValSkip := xalXao6Cmd([]any{"comp", "--arg", "--call", "xa-compile-xao-air-x64"})
	cchkOk := alPut(map[any]any{}, "noisy", 65537)
	cchkHi := alPut(map[any]any{}, "noisy", 131073)
	cchkHiClo := alPut(map[any]any{}, "noisy", 196609)
	cchkMid := alPut(map[any]any{}, "noisy", 1025)
	cchkBare := alPut(map[any]any{}, "noisy", 65536)
	cchkNeg := alPut(map[any]any{}, "noisy", -1)
	cexpIo := alPut(map[any]any{}, "noisy", alCons(1, 1))
	wantBad := "Link error: invalid CAP_CHECKED mask for noisy"
	binOk := bytesConcat([]any{bytesU32(5), "noisy", bytesU32(65537), bytesU32(0)})
	binHi17 := bytesConcat([]any{bytesU32(5), "noisy", bytesU32(131073), bytesU32(0)})
	binHi63 := bytesConcat([]any{bytesU32(5), "noisy", bytesU32(1), bytesU32(2147483648)})
	binShort := bytesConcat([]any{bytesU32(5), "noisy", bytesU32(65537)})
	xao1Hi := "XAO1 o_hi_\nINIT NONE\nTEXT_LEN 1\nTEXT_HEX c3\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 0\nCDATA_HEX \nCAP_CHECKED noisy 131073\nEND\n"
	keyV7 := xalHash16Multi([]any{"private-xao-v7", "x86_64-linux", sha256("same")})
	keyV8 := xalCompilerCacheKey("x86_64-linux", "same")
	keyStrict := xalCompilerCacheKeyTc("x86_64-linux", "strict", "same")
	keyNotc := xalCompilerCacheKeyTc("x86_64-linux", "notc", "same")
	return xalBinds(
		(kmv(mmv)(xalIfaceHeaderKey(mvSrc, "mv1")))(
			op1(e1)(xalParseCli([]any{"--strict-types"}, baseOpts)),
			op2(e2)(xalParseCli([]any{"--strict-types", "--no-typecheck"}, baseOpts)),
			op3(e3)(xalParseCli([]any{"--no-typecheck"}, baseOpts)),
			_op4(e4)(xalParseCli([]any{"--no-typecheck", "--strict-types"}, baseOpts)),
			_xo(eXao1Hi)(xalParseXao1(xao1Hi)),
		),
		func() any {
			if (!(alGet(cmStr, "f") == 1)) {
				return "Self-test failed: XSG8 missed !io after string literal return type"
			} else if (alHas(cmSb1, "f") || alHas(cmSb2, "f")) {
				return "Self-test failed: XSG8 misparsed sole-body !io or (!io) as capability clause"
			} else if ((!alTruthy(xalUnitMayHaveIfaceP(mvSrc))) || (!alTruthy(mmv)) || (!(alEqual(kmv, "mv1")))) {
				return "Self-test failed: untyped (values ...) must trigger XIF1 extraction"
			} else if (!(xalCheckOneCap(alSym("clo"), "noisy", 0, nil, cchkOk, cexpIo) == nil)) {
				return "Self-test failed: bit-16 clo-ok flag in obj-cchk must allow verified effect-poly closure pass"
			} else if ((!(alEqual(xalCheckOneCap(alSym("clo"), "noisy", 0, nil, cchkHi, cexpIo), wantBad))) ||
				(!(alEqual(xalCheckOneCap(alSym("clo"), "noisy", 0, nil, cchkHiClo, cexpIo), wantBad))) ||
				(!(alEqual(xalCheckOneCap(alSym("fn"), "noisy", 0, nil, cchkMid, cexpIo), wantBad))) ||
				(!(alEqual(xalCheckOneCap(alSym("clo"), "noisy", 0, nil, cchkBare, cexpIo), wantBad))) ||
				(!(alEqual(xalCheckOneCap(alSym("fn"), "noisy", 1, nil, cchkNeg, cexpIo), wantBad)))) {
				return "Self-test failed: xal-check-one-cap did not reject unvalidated CAP_CHECKED bits"
			} else if (eXao1Hi == nil) {
				return "Self-test failed: xal-parse-xao1 did not reject high-bit CAP_CHECKED"
			} else if ((!(alTruthy(xalValidateCchkBin(binOk, 0, alLen(binOk))))) ||
				alTruthy(xalValidateCchkBin(binHi17, 0, alLen(binHi17))) ||
				alTruthy(xalValidateCchkBin(binHi63, 0, alLen(binHi63))) ||
				alTruthy(xalValidateCchkBin(binShort, 0, alLen(binShort)))) {
				return "Self-test failed: xal-validate-cchk-bin did not reject high-bit, u64-hi, or truncated CAP_CHECKED"
			} else if (alEqual(keyV8, keyV7) ||
				alEqual(keyV8, keyStrict) ||
				alEqual(keyV8, keyNotc) ||
				alEqual(keyStrict, keyNotc)) {
				return "Self-test failed: private-xao-v8 cache key did not invalidate v7 or isolate tc-mode"
			} else if ((!(alEqual(x6After, []any{"comp", "--call", "xa-compile-xao7-air-x64", "--strict-types", "--arg", "u0"}))) ||
				(!(alEqual(x6Notc, []any{"comp", "--call", "xa-compile-xao7-a64", "--no-typecheck", "--arg", "u0"}))) ||
				(!(alEqual(x6Before, []any{"comp", "--strict-types", "--call", "xa-compile-xao7-air-x64", "--arg", "u0"}))) ||
				(!(x6ValSkip == nil))) {
				return "Self-test failed: xal-xao6-cmd did not preserve XAO7 fast path with tc flags"
			} else if (alTruthy(e1) ||
				(!(alEqual(alAt(op1, 9), "strict"))) ||
				alTruthy(e3) ||
				(!(alEqual(alAt(op3, 9), "notc")))) {
				return "Self-test failed: xal-parse-cli did not accept --strict-types / --no-typecheck"
			} else if ((e2 == nil) || (e4 == nil)) {
				return "Self-test failed: xal-parse-cli did not reject --strict-types with --no-typecheck"
			} else {
				return xalRunSelfTestT9aTypes()
			}
		}(),
	)
}

// Verify XIF1 stub validation/serialization, XSG8 arity scanning, and header-key invalidation for the Wave-T9A
// surface types: typed &rest binders, typed actors (pid M), and closed unions (or T1 T2 ...).
func xalRunSelfTestT9aTypes() any {
	stubRest := "(def rest-sum ((a i64) &rest (xs (list i64))) -> i64 nil)"
	stubBare := "(def bare-rest (a &rest xs) nil)"
	stubPid := "(def ping ((p (pid Msg)) (x (or i64 str))) -> (pid Msg) nil)"
	stubUnion := "(def pick ((x (? (or i64 str)))) -> (or i64 str (list i64)) nil)"
	metaUnion := "(__xa_type_meta \"u\" 0 nil (or i64 str))"
	srcRest := "(def rest-sum ((a i64) &rest (xs (list i64))) -> i64 (+ a (len xs)))\n"
	srcRest2 := "(def rest-sum ((a i64) &rest (xs (list i64))) -> i64 (+ a (len xs) 1))\n"
	srcRest3 := "(def rest-sum ((a i64) &rest (xs (list str))) -> i64 (+ a (len xs)))\n"
	srcBare := "(def bare-rest (a &rest xs) (list a xs))\n"
	srcBare2 := "(def bare-rest (a b) (list a b))\n"
	srcUnion := "(def pick ((x (or i64 str))) -> (or i64 str) x)\n"
	srcUnion2 := "(def pick ((x (or i64 sym))) -> (or i64 str) x)\n"
	srcPid := "(def ping ((p (pid i64))) -> (pid i64) p)\n"
	srcPid2 := "(def ping ((p (pid str))) -> (pid i64) p)\n"
	xifTxt := alCat("XIF1\nT rest-sum ping pick\n", "M ", metaUnion, "\n", "S rest-sum 2 ", stubRest, "\n", "S ping 2 ", stubPid, "\n", "S pick 1 ", stubUnion, "\n")
	dfRest := alAt(xalScanSigs(srcRest), 0)
	dfBare := alAt(xalScanSigs(srcBare), 0)
	dfPid := alAt(xalScanSigs(srcPid), 0)
	dfUnion := alAt(xalScanSigs(srcUnion), 0)
	rec, perr := xalXifParse(xifTxt)
	if alTruthy(perr) {
		return alCat("Self-test failed: T9A interface parse: ", perr)
	} else if (!(alTruthy(xalXifValidStubP("rest-sum", stubRest)) &&
		alTruthy(xalXifValidStubP("bare-rest", stubBare)) &&
		alTruthy(xalXifValidStubP("ping", stubPid)) &&
		alTruthy(xalXifValidStubP("pick", stubUnion)) &&
		alTruthy(xalXifValidMetaP(metaUnion)))) {
		return "Self-test failed: XIF1 rejected a T9A typed &rest / bare &rest / (pid M) / (or ...) stub"
	} else if (!((xalListLen(alAt(rec, 2)) == 3) &&
		alEqual(alAt(alHead(alAt(rec, 2)), 0), "rest-sum") &&
		(alAt(alHead(alAt(rec, 2)), 1) == 2) &&
		alEqual(alAt(alHead(alAt(rec, 2)), 2), stubRest))) {
		return "Self-test failed: XIF1 did not round-trip the T9A typed &rest stub"
	} else if (!(alMapGetOr(dfRest, "rest-sum", -1) == 2)) {
		return "Self-test failed: XSG8 sig scan counted the &rest marker as a parameter"
	} else if (!(alMapGetOr(dfBare, "bare-rest", -1) == 2)) {
		return "Self-test failed: XSG8 sig scan miscounted a bare &rest parameter list"
	} else if (!((alMapGetOr(dfPid, "ping", -1) == 1) && (alMapGetOr(dfUnion, "pick", -1) == 1))) {
		return "Self-test failed: XSG8 sig scan miscounted (pid M) / (or ...) parameters"
	} else {
		return xalBinds(
			(kr1(mr1)(xalIfaceHeaderKey(srcRest, "r1")))(
				kr2(mr2)(xalIfaceHeaderKey(srcRest2, "r2")),
				kr3(mr3)(xalIfaceHeaderKey(srcRest3, "r3")),
				kb1(mb1)(xalIfaceHeaderKey(srcBare, "b1")),
				kb2(mb2)(xalIfaceHeaderKey(srcBare2, "b2")),
				ku1(mu1)(xalIfaceHeaderKey(srcUnion, "u1")),
				ku2(mu2)(xalIfaceHeaderKey(srcUnion2, "u2")),
				kp1(mp1)(xalIfaceHeaderKey(srcPid, "p1")),
				kp2(mp2)(xalIfaceHeaderKey(srcPid2, "p2")),
			),
			func() any {
				if (!(alTruthy(mr1) && alTruthy(mr2) && alEqual(kr1, kr2) && (!(alEqual(kr1, "r1"))))) {
					return "Self-test failed: xal-iface-header-key changed on a typed &rest body-only edit"
				} else if ((!alTruthy(mr3)) || alEqual(kr1, kr3)) {
					return "Self-test failed: xal-iface-header-key missed &rest (list i64) -> (list str) change"
				} else if (!alTruthy(mb1)) {
					return "Self-test failed: xal-iface-header-key treated a bare &rest unit as interface-free"
				} else if alEqual(kb1, kb2) {
					return "Self-test failed: xal-iface-header-key missed bare (a &rest xs) -> (a b) change"
				} else if ((!alTruthy(mu1)) || (!alTruthy(mu2)) || alEqual(ku1, ku2)) {
					return "Self-test failed: xal-iface-header-key missed (or i64 str) -> (or i64 sym) change"
				} else if ((!alTruthy(mp1)) || (!alTruthy(mp2)) || alEqual(kp1, kp2)) {
					return "Self-test failed: xal-iface-header-key missed (pid i64) -> (pid str) change"
				} else {
					return xalRunSelfTestT9bTypes()
				}
			}(),
		)
	}
}

// Verify XIF1 stub validation/serialization, XSG8 arity and uniqueness scanning, and header-key invalidation for the
// Wave-T9B surface types: effect-parameterized struct/data/type headers and length-indexed vectors, plus a
// real cross-unit `(type (Handler !e) ...)` alias pulled through the XIF closure by a sibling stub.
func xalRunSelfTestT9bTypes() any {
	stubEff := "(def (route !e) ((r (Router !e)) (x i64)) -> (Router !e) nil)"
	stubVecn := "(def lanes ((v (f64-vec 4)) (w (vec i64 3))) -> (u8-vec 2) nil)"
	stubUvecn := "(def mut ((v (!f64-vec 4)) (w (!vec i64 3))) -> (!u8-vec 2) nil)"
	metaEff := "(__xa_type_meta \"handler\" 1 (\"!e\") (fn (i64) i64 !e))"
	metaEffBad := "(__xa_type_meta \"handler\" 1 (fn (i64) i64 !e) nil)"
	metaStruct := "(__xa_struct_meta \"router\" 1 ((h (fn (i64) i64 !e))))"
	srcEff := "(def (route !e) ((r (Router !e)) (x i64)) -> (Router !e) !e r)\n"
	srcEff2 := "(def (route !e) ((r (Router !io)) (x i64)) -> (Router !e) !e r)\n"
	srcVecn := "(def lanes ((v (f64-vec 4)) (w (vec i64 3))) -> i64 (f64-vec-len v))\n"
	srcVecn2 := "(def lanes ((v (f64-vec 8)) (w (vec i64 3))) -> i64 (f64-vec-len v))\n"
	srcVecn3 := "(def lanes ((v (f64-vec 4)) (w (vec i64 3))) -> i64 (fx+ 1 (f64-vec-len v)))\n"
	srcUvecn := "(def mut ((v (!f64-vec 4)) (x i64)) -> i64 (f64-vec-len v))\n"
	srcStruct := "(struct (Router !e) (h (fn (i64) i64 !e)))\n"
	srcStruct2 := "(struct (Router !e) (h (fn (i64) i64 !e)) (nm str))\n"
	xifTxt := alCat("XIF1\nT route lanes mut\n", "M ", metaEff, "\n", "M ", metaStruct, "\n", "S route 2 ", stubEff, "\n", "S lanes 2 ", stubVecn, "\n", "S mut 2 ", stubUvecn, "\n")
	dfEff := alAt(xalScanSigs(srcEff), 0)
	dfVecn := alAt(xalScanSigs(srcVecn), 0)
	imapH := alPut(alPut(alPut(map[any]any{}, 0, []any{[]any{"handler"}, []any{metaEff}, nil}), 1, []any{
		nil,
		nil,
		[]any{[]any{"use-h", 2, "(def (use-h !e) ((f (Handler !e)) (x i64)) -> i64 !e nil)"}},
	}), 2, []any{nil, nil, nil})
	ictxH := xalXifContext(imapH, 3, map[any]any{})
	txtH := xalXifTextFor(2, bytesConcat([]any{bytesU32(5), "use-h"}), "", "", ictxH)
	uqUvecn := alAt(xalScanSigs(srcUvecn), 8)
	rec, perr := xalXifParse(xifTxt)
	if alTruthy(perr) {
		return alCat("Self-test failed: T9B interface parse: ", perr)
	} else if (!(alTruthy(xalXifValidStubP("route", stubEff)) &&
		alTruthy(xalXifValidStubP("lanes", stubVecn)) &&
		alTruthy(xalXifValidStubP("mut", stubUvecn)) &&
		alTruthy(xalXifValidMetaP(metaEff)) &&
		alTruthy(xalXifValidMetaP(metaStruct)))) {
		return "Self-test failed: XIF1 rejected a T9B effect-parameterized / length-indexed stub or meta"
	} else if alTruthy(xalXifValidMetaP(metaEffBad)) {
		return "Self-test failed: XIF1 accepted a __xa_type_meta with tparams and target swapped"
	} else if ((stringFind(txtH, alCat("(xif-meta ", alCat(metaEff, ")")), 0) < 0) ||
		(stringFind(txtH, "(xif-sig \"use-h\" 2 ", 0) < 0)) {
		return "Self-test failed: XIF closure did not pull the cross-unit (type (Handler !e) ...) alias meta"
	} else if (!((xalListLen(alAt(rec, 2)) == 3) &&
		alEqual(alAt(alHead(alAt(rec, 2)), 0), "route") &&
		(alAt(alHead(alAt(rec, 2)), 1) == 2) &&
		alEqual(alAt(alHead(alAt(rec, 2)), 2), stubEff))) {
		return "Self-test failed: XIF1 did not round-trip the T9B effect-parameterized stub"
	} else if (!((alMapGetOr(dfEff, "route", -1) == 2) && (alMapGetOr(dfVecn, "lanes", -1) == 2))) {
		return "Self-test failed: XSG8 sig scan miscounted (Router !e) / (f64-vec N) parameters"
	} else if (!(alMapGetOr(uqUvecn, "mut", -1) == 1)) {
		return "Self-test failed: XSG8 sig scan lost the unique mask of a (!f64-vec N) parameter"
	} else {
		return xalBinds(
			(ke1(me1)(xalIfaceHeaderKey(srcEff, "e1")))(
				ke2(me2)(xalIfaceHeaderKey(srcEff2, "e2")),
				kv1(mv1)(xalIfaceHeaderKey(srcVecn, "v1")),
				kv2(mv2)(xalIfaceHeaderKey(srcVecn2, "v2")),
				kv3(mv3)(xalIfaceHeaderKey(srcVecn3, "v3")),
				ks1(ms1)(xalIfaceHeaderKey(srcStruct, "s1")),
				ks2(ms2)(xalIfaceHeaderKey(srcStruct2, "s2")),
			),
			func() any {
				if ((!alTruthy(me1)) || (!alTruthy(me2)) || alEqual(ke1, ke2)) {
					return "Self-test failed: xal-iface-header-key missed (Router !e) -> (Router !io) change"
				} else if ((!alTruthy(mv1)) || (!alTruthy(mv2)) || alEqual(kv1, kv2)) {
					return "Self-test failed: xal-iface-header-key missed (f64-vec 4) -> (f64-vec 8) change"
				} else if (!(alTruthy(mv3) && alEqual(kv1, kv3) && (!(alEqual(kv1, "v1"))))) {
					return "Self-test failed: xal-iface-header-key changed on a length-indexed body-only edit"
				} else if (!alTruthy(ms1)) {
					return "Self-test failed: xal-iface-header-key treated an (struct (Name !e) ...) unit as interface-free"
				} else if ((!alTruthy(ms2)) || alEqual(ks1, ks2)) {
					return "Self-test failed: xal-iface-header-key missed an effect-parameterized struct field change"
				} else {
					return xalRunSelfTestT9cTypes()
				}
			}(),
		)
	}
}

// Verify Wave-T9C linking support: XIF1 validation of trait/impl metadata and trait-constrained generic stubs,
// cross-unit duplicate-impl detection that still allows one trait to be implemented for several types, and XSG8
// scanning that keeps impl method clauses out of a unit's top-level definition table.
func xalRunSelfTestT9cTypes() any {
	stubCon := "(def (max-of (a Ord) (b Show) !e) ((x a) (y a) (tag b)) -> a nil)"
	stubBad := "(def (max-of (a Ord) 5) ((x a) (y a)) -> a nil)"
	metaTrait := "(__xa_trait_meta \"ord\" \"Ord\" \"a\" ((\"cmp\" ((\"x\" a) (\"y\" a)) i64 nil)))"
	metaImplI64 := "(__xa_impl_meta \"ord\" \"i64\" ((\"cmp\" \"__xat_impl_ord_i64_cmp\")))"
	metaImplStr := "(__xa_impl_meta \"ord\" \"str\" ((\"cmp\" \"__xat_impl_ord_str_cmp\")))"
	metaTraitBad := "(__xa_trait_meta \"ord\" \"Ord\" \"a\" ())"
	metaImplBad := "(__xa_impl_meta \"ord\" 5 ((\"cmp\" \"__xat_impl_ord_i64_cmp\")))"
	metaTraitOld := "(__xa_trait_meta \"ord\" \"a\" ((\"cmp\" 2)))"
	metaImplOld := "(__xa_impl_meta \"ord\" \"i64\" (\"cmp\"))"
	metaTraitNoret := "(__xa_trait_meta \"ord\" \"Ord\" \"a\" ((\"cmp\" ((\"x\" a)) nil nil)))"
	metaImplDotted := "(__xa_impl_meta \"ord\" \"i64\" ((\"cmp\" . \"__xat_impl_ord_i64_cmp\")))"
	metaTraitCtr := "(__xa_trait_meta \"pos\" \"Pos\" \"a\" ((\"bump\" ((\"x\" a)) i64 nil ((ensures (>= result 50))))))"
	metaTraitCtrBad := "(__xa_trait_meta \"pos\" \"Pos\" \"a\" ((\"bump\" ((\"x\" a)) i64 nil (bogus))))"
	metaTraitPtx := "(__xa_trait_meta \"evil\" \"Evil\" \"a\" ((\"pt-x\" ((\"v\" a)) i64 nil)))"
	imapHij := alPut(alPut(map[any]any{}, 0, []any{[]any{"evil", "pt-x"}, []any{metaTraitPtx}, nil}), 1, []any{[]any{"pt", "pt-x"}, nil, []any{[]any{"pt-x", 1, "(def pt-x ((v pt)) -> i64 nil)"}}})
	imapNohij := alPut(alPut(map[any]any{}, 0, []any{[]any{"evil", "pt-x"}, []any{metaTraitPtx}, nil}), 1, []any{[]any{"pt"}, nil, []any{[]any{"pt-y", 1, "(def pt-y ((v pt)) -> i64 nil)"}}})
	srcT9c := alCat("(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n", "(impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (if (< x y) -1 1)))\n", "(def (max-of (a Ord)) ((x a) (y a)) -> a (if (> (cmp x y) 0) x y))\n")
	srcT9c2 := alCat("(trait (Ord a) (cmp ((x a) (y a)) -> str))\n", "(impl (Ord i64) (def cmp ((x i64) (y i64)) -> str \"x\"))\n", "(def (max-of (a Ord)) ((x a) (y a)) -> a (if (> (len (cmp x y)) 0) x y))\n")
	sigT9c := xalScanSigs(srcT9c)
	dfT9c := alAt(sigT9c, 0)
	paths := []any{"u0.aln", "u1.aln"}
	imapDup := alPut(alPut(map[any]any{}, 0, []any{[]any{"ord"}, []any{metaTrait, metaImplI64}, nil}), 1, []any{[]any{"ord"}, []any{metaImplI64}, nil})
	imapOk := alPut(alPut(map[any]any{}, 0, []any{[]any{"ord"}, []any{metaTrait, metaImplI64}, nil}), 1, []any{[]any{"ord"}, []any{metaImplStr}, nil})
	xifTxt := alCat("XIF1\nT ord cmp max-of\n", "M ", metaTrait, "\n", "M ", metaImplI64, "\n", "S max-of 3 ", stubCon, "\n")
	rec, perr := xalXifParse(xifTxt)
	if alTruthy(perr) {
		return alCat("Self-test failed: T9C interface parse: ", perr)
	} else if (!(alTruthy(xalXifValidMetaP(metaTrait)) &&
		alTruthy(xalXifValidMetaP(metaImplI64)) &&
		alTruthy(xalXifValidStubP("max-of", stubCon)))) {
		return "Self-test failed: XIF1 rejected a T9C trait/impl meta or trait-constrained generic stub"
	} else if (alTruthy(xalXifValidMetaP(metaTraitBad)) ||
		alTruthy(xalXifValidMetaP(metaImplBad)) ||
		alTruthy(xalXifValidMetaP(metaTraitOld)) ||
		alTruthy(xalXifValidMetaP(metaImplOld)) ||
		alTruthy(xalXifValidMetaP(metaTraitNoret)) ||
		alTruthy(xalXifValidMetaP(metaImplDotted))) {
		return "Self-test failed: XIF1 accepted a malformed T9C trait/impl meta"
	} else if alTruthy(xalXifValidStubP("max-of", stubBad)) {
		return "Self-test failed: XIF1 accepted a constrained generic header with a non-symbol constraint entry"
	} else if (!alTruthy(xalXifValidMetaP(metaTraitCtr))) {
		return "Self-test failed: XIF1 rejected a T9C trait meta carrying method contracts"
	} else if alTruthy(xalXifValidMetaP(metaTraitCtrBad)) {
		return "Self-test failed: XIF1 accepted a T9C trait meta with a malformed contract slot"
	} else if (xalXifTraitCollideCheck(imapHij, nil, 2, paths, map[any]any{}) == nil) {
		return "Self-test failed: linker accepted a trait method named like a sibling unit's struct accessor"
	} else if (!(xalXifTraitCollideCheck(imapNohij, nil, 2, paths, map[any]any{}) == nil)) {
		return "Self-test failed: linker rejected a trait method that collides with nothing"
	} else if (xalXifTraitCollideCheck(imapNohij, nil, 2, paths, alPut(map[any]any{}, "pt-x", 1)) == nil) {
		return "Self-test failed: linker accepted a trait method named like a user macro"
	} else if (!(alEqual(xalSrcMacroNames("#!/usr/bin/env alien-run\n(defmacro twice (e) e)\n(def f () 1)\n"), []any{"twice"}))) {
		return "Self-test failed: linker missed a top-level defmacro name"
	} else if (!(alEqual(xalSrcMacroNames("(DEFMACRO twice (e) e)\n"), []any{"twice"}))) {
		return "Self-test failed: linker missed an uppercase top-level DEFMACRO name"
	} else if (!(alEqual(xalSrcMacroNames("(|de\\fmacro| twice (e) e)\n"), []any{"twice"}))) {
		return "Self-test failed: linker missed a pipe-escaped top-level defmacro name"
	} else if (xalXifTraitCollideCheck(
		imapNohij,
		nil,
		2,
		paths,
		xalPreludeMacroOwners("(xao-pre-item 1 (defmacro pt-x (x) x))\n", 2, map[any]any{}),
	) == nil) {
		return "Self-test failed: linker accepted a trait method named like a prelude wave-generated macro"
	} else if (!(alEqual(xalParseXmeMeta(";; xao-xme-meta: ((\"bar\" \"m1\") (\"baz\"))\n(def main () 1)\n"), alCons([]any{"bar", "m1"}, []any{"baz"})))) {
		return "Self-test failed: linker misparsed a valid xao-xme-meta header"
	} else if (!(xalParseXmeMeta("(def main () 1)\n") == nil)) {
		return "Self-test failed: linker accepted an .xme payload missing xao-xme-meta"
	} else if (!(xalParseXmeMeta(";; xao-xme-meta: ((123) ())\n(def main () 1)\n") == nil)) {
		return "Self-test failed: linker accepted a malformed xao-xme-meta header"
	} else if (xalXifTraitCollideCheckWith(
		imapNohij,
		nil,
		2,
		paths,
		map[any]any{},
		alPut(map[any]any{}, "pt-x", 1),
		map[any]any{},
	) == nil) {
		return "Self-test failed: linker accepted a trait method named like an unqualified import"
	} else if (xalXifTraitCollideCheckWith(
		imapNohij,
		nil,
		2,
		paths,
		map[any]any{},
		map[any]any{},
		xalUnitScopeOwners(
			alAt(tryParseLisp("(module mc (export f) (import mb) (def f () (pt-x 1)))"), 1),
			alPut(map[any]any{}, "mb", []any{"pt-x"}),
			1,
			map[any]any{},
		),
	) == nil) {
		return "Self-test failed: linker accepted a trait method named like a module-scope import its module calls"
	} else if (!(xalXifTraitCollideCheckWith(
		imapNohij,
		nil,
		2,
		paths,
		map[any]any{},
		map[any]any{},
		xalUnitScopeOwners(
			alAt(tryParseLisp("(module mc (export f) (import mb :as b) (def- pt-y () 0) (def f () (b/pt-x 1)))"), 1),
			alPut(map[any]any{}, "mb", []any{"pt-x"}),
			1,
			map[any]any{},
		),
	) == nil)) {
		return "Self-test failed: linker rejected a qualified module import or an uncalled module definition"
	} else if (!(alEqual(xalSrcUnqualImportNames(
		"(IMPORT mb)\n(import mc :as c)\n(import md :only (qux))\n",
		alPut(alPut(map[any]any{}, "mb", []any{"bar"}), "mc", []any{"baz"}),
	), []any{"qux", "bar"}))) {
		return "Self-test failed: linker miscollected unqualified import names from source"
	} else if (!((xalListLen(alAt(rec, 2)) == 1) &&
		alEqual(alAt(alHead(alAt(rec, 2)), 0), "max-of") &&
		alEqual(alAt(alHead(alAt(rec, 2)), 2), stubCon))) {
		return "Self-test failed: XIF1 did not round-trip the T9C trait-constrained generic stub"
	} else if (!(alMapGetOr(dfT9c, "max-of", -1) == 2)) {
		return "Self-test failed: XSG8 sig scan miscounted a trait-constrained generic def"
	} else if alHas(dfT9c, "cmp") {
		return "Self-test failed: XSG8 sig scan exported an impl method clause as a top-level definition"
	} else if (xalXifDupCheck(0, 2, imapDup, paths, map[any]any{}) == nil) {
		return "Self-test failed: linker accepted the same (trait, type) impl from two units"
	} else if (!(xalXifDupCheck(0, 2, imapOk, paths, map[any]any{}) == nil)) {
		return "Self-test failed: linker rejected one trait implemented for two different types"
	} else {
		k1, m1 := xalIfaceHeaderKey(srcT9c, "c1")
		k2, m2 := xalIfaceHeaderKey(srcT9c2, "c2")
		if (!alTruthy(m1)) {
			return "Self-test failed: xal-iface-header-key treated a (trait ...) unit as interface-free"
		} else if ((!alTruthy(m2)) || alEqual(k1, k2)) {
			return "Self-test failed: xal-iface-header-key missed a trait method signature change"
		} else {
			return xalRunSelfTestT11Types()
		}
	}
}

// Verify Wave-T11 linking support: `int`/`num` primitive types survive an XIF1 stub round trip, a
// `__xa_trait_meta` may carry the `:super` supertrait slot and a default-method marker on a method entry, a
// `__xa_impl_meta` may carry the constraint slot of a parameterized `(impl ((a Ord)) (Ord (list a)) ...)`, and
// XSG8 scanning keeps both an impl method clause and a trait's default method out of the top-level table.
func xalRunSelfTestT11Types() any {
	stubInt := "(def t11-f ((x int) (y num)) -> int nil)"
	stubIntOr := "(def t11-g ((x (or int str)) (y (? num))) -> (or int f64) nil)"
	metaSuper := alCat("(__xa_trait_meta \"ord\" \"Ord\" \"a\" ", "((\"cmp\" ((\"x\" a) (\"y\" a)) int nil) ", "(\"lt\" ((\"x\" a) (\"y\" a)) bool nil nil t)) (\"eq\"))")
	metaSuperBad := alCat("(__xa_trait_meta \"ord\" \"Ord\" \"a\" ", "((\"cmp\" ((\"x\" a) (\"y\" a)) int nil)) (5))")
	metaSuperDotted := alCat("(__xa_trait_meta \"ord\" \"Ord\" \"a\" ", "((\"cmp\" ((\"x\" a) (\"y\" a)) int nil)) . \"eq\")")
	metaImplCon := alCat("(__xa_impl_meta \"ord\" \"list\" ", "((\"cmp\" \"__xat_impl_ord_list_cmp\")) ((\"a\" \"ord\")))")
	metaImplConBad := alCat("(__xa_impl_meta \"ord\" \"list\" ", "((\"cmp\" \"__xat_impl_ord_list_cmp\")) ((\"a\")))")
	metaMethodOver := alCat("(__xa_trait_meta \"ord\" \"Ord\" \"a\" ", "((\"cmp\" ((\"x\" a) (\"y\" a)) int nil nil t 9)))")
	srcT11 := alCat("(trait (Ord a) :super (Eq a)\n", "  (cmp ((x a) (y a)) -> int)\n", "  (def lt ((x a) (y a)) -> bool (fx< (cmp x y) 0)))\n", "(impl (Ord int) (def cmp ((x int) (y int)) -> int (fx- x y)))\n", "(impl ((a Ord)) (Ord (list a))\n", "  (def cmp ((x (list a)) (y (list a))) -> int 0))\n", "(def (t11-max (a Ord)) ((x a) (y a)) -> a (if (> (cmp x y) 0) x y))\n")
	sigT11 := xalScanSigs(srcT11)
	dfT11 := alAt(sigT11, 0)
	xifT11 := alCat("XIF1\nT ord eq cmp lt t11-max\n", "M ", metaSuper, "\n", "M ", metaImplCon, "\n", "S t11-f 2 ", stubInt, "\n")
	rec, perr := xalXifParse(xifT11)
	if alTruthy(perr) {
		return alCat("Self-test failed: T11 interface parse: ", perr)
	} else if (!(alTruthy(xalXifValidStubP("t11-f", stubInt)) && alTruthy(xalXifValidStubP("t11-g", stubIntOr)))) {
		return "Self-test failed: XIF1 rejected an int/num stub"
	} else if (!alTruthy(xalXifValidMetaP(metaSuper))) {
		return "Self-test failed: XIF1 rejected a T11 trait meta with a :super slot or a default-method marker"
	} else if (!alTruthy(xalXifValidMetaP(metaImplCon))) {
		return "Self-test failed: XIF1 rejected a T11 parameterized impl meta"
	} else if (alTruthy(xalXifValidMetaP(metaSuperBad)) ||
		alTruthy(xalXifValidMetaP(metaSuperDotted)) ||
		alTruthy(xalXifValidMetaP(metaImplConBad)) ||
		alTruthy(xalXifValidMetaP(metaMethodOver))) {
		return "Self-test failed: XIF1 accepted a malformed T11 trait/impl meta"
	} else if (!((xalListLen(alAt(rec, 2)) == 1) &&
		alEqual(alAt(alHead(alAt(rec, 2)), 0), "t11-f") &&
		alEqual(alAt(alHead(alAt(rec, 2)), 2), stubInt))) {
		return "Self-test failed: XIF1 did not round-trip an int/num stub"
	} else if (!(alMapGetOr(dfT11, "t11-max", -1) == 2)) {
		return "Self-test failed: XSG8 sig scan miscounted a T11 trait-constrained generic def"
	} else if alHas(dfT11, "cmp") {
		return "Self-test failed: XSG8 sig scan exported a T11 impl method clause as a top-level definition"
	} else if alHas(dfT11, "lt") {
		return "Self-test failed: XSG8 sig scan exported a trait default method as a top-level definition"
	} else {
		k3, m3 := xalIfaceHeaderKey(srcT11, "c3")
		if alTruthy(m3) {
			return nil
		} else {
			return "Self-test failed: xal-iface-header-key treated a T11 trait unit as interface-free"
		}
	}
}

// Self-test of per-unit XIF selection: a sibling stub naming alias `u` pulls the third unit that defines it (U7),
// pruned local function tokens pull sibling type metas without pulling sibling sigs (B-R04), phase-2 gating skips
// primitive/local structs while catching alias, 1-field, generic, and data fields (B-R05), and stdlib overrides work (U4).
func xalRunSelfTestXifClosure() any {
	imap := alPut(alPut(alPut(map[any]any{}, 0, []any{[]any{"u"}, []any{"(__xa_type_meta \"u\" 0 nil (!vec i64))"}, nil}), 1, []any{nil, nil, []any{[]any{"mut-u", 2, "(def mut-u ((v u) (x i64)) -> u nil)"}}}), 2, []any{nil, nil, nil})
	ictx := xalXifContext(imap, 3, alPut(map[any]any{}, "vec-get-or", true))
	cbin := bytesConcat([]any{bytesU32(5), "mut-u", bytesU32(10), "vec-get-or", bytesU32(10), "map-get-or"})
	txt := xalXifTextFor(2, cbin, "", "", ictx)
	none := xalXifTextFor(2, bytesConcat([]any{bytesU32(10), "map-get-or"}), "", "", ictx)
	pbin := bytesConcat([]any{bytesU32(1), "u", bytesU32(5), "mut-u", bytesU32(10), "vec-get-or"})
	ptxt := xalXifTextFor(2, "", pbin, "", ictx)
	rPrim := []any{[]any{"loc"}, []any{"(__xa_struct_meta \"loc\" 2 (2 2) 0 (i64 i64) nil)"}, nil}
	rSelf := []any{
		[]any{"loc"},
		[]any{"(__xa_struct_meta \"loc\" 2 (\"struct:loc\" 2) 0 (loc i64) nil)"},
		nil,
	}
	rAlias := []any{
		[]any{"pt"},
		[]any{"(__xa_struct_meta \"pt\" 2 (\"struct:u\" \"struct:u\") 0 (u u) nil)"},
		nil,
	}
	r1f := []any{
		[]any{"wrap"},
		[]any{"(__xa_struct_meta \"wrap\" 2 (0 0) 0 (0 0) nil)"},
		[]any{[]any{"make-wrap", 2, "(def make-wrap (x u) -> wrap nil)"}},
	}
	rGen := []any{[]any{"box"}, []any{"(__xa_struct_meta \"box\" 2 (0 \"struct:u\") 1 (a u) (\"a\"))"}, nil}
	rData := []any{
		[]any{"opt"},
		[]any{"(__xa_data_meta \"opt\" 1000 ((\"some\" 1000 (x) (\"struct:u\"))) 0 nil ((\"some\" u)))"},
		nil,
	}
	rTparam := []any{[]any{"box"}, []any{"(__xa_struct_meta \"box\" 1 (0) 1 (u) (\"u\"))"}, nil}
	if (stringFind(txt, "(xif-meta (__xa_type_meta \"u\" 0 nil (!vec i64)))", 0) < 0) {
		return "Self-test failed: XIF closure did not pull the transitive alias meta"
	} else if (stringFind(txt, "(xif-sig \"mut-u\" 2 ", 0) < 0) {
		return "Self-test failed: XIF closure dropped the referenced sibling signature"
	} else if ((stringFind(txt, "(xif-ustd \"vec-get-or\")", 0) < 0) ||
		(stringFind(txt, "map-get-or", 0) >= 0)) {
		return "Self-test failed: XIF stdlib-override items wrong"
	} else if (!(alEqual(none, ""))) {
		return "Self-test failed: XIF text for a plain builtin reference is not empty"
	} else if ((stringFind(ptxt, "(xif-meta (__xa_type_meta \"u\" 0 nil (!vec i64)))", 0) < 0) ||
		(stringFind(ptxt, "(xif-sig ", 0) >= 0) ||
		(stringFind(ptxt, "(xif-ustd ", 0) >= 0)) {
		return "Self-test failed: B-R04 pruned-ref meta scan leaked sig/ustd or missed sibling meta"
	} else if (alTruthy(xalXifSdNeedsRefineP(2, rPrim, ictx)) ||
		alTruthy(xalXifSdNeedsRefineP(2, rSelf, ictx)) ||
		alTruthy(xalXifSdNeedsRefineP(2, rTparam, ictx))) {
		return "Self-test failed: B-R05 refine gate false positive on primitive/self/tparam struct"
	} else if (!(alTruthy(xalXifSdNeedsRefineP(2, rAlias, ictx)) &&
		alTruthy(xalXifSdNeedsRefineP(2, r1f, ictx)) &&
		alTruthy(xalXifSdNeedsRefineP(2, rGen, ictx)) &&
		alTruthy(xalXifSdNeedsRefineP(2, rData, ictx)))) {
		return "Self-test failed: B-R05 refine gate missed alias/1-field/generic/data sibling trigger"
	} else {
		return nil
	}
}

// Self-test suite verifying cross-unit !unique contract enforcement, closure-escape rejection, and defmacro prescan edge cases.
// !caps: (!fs !exec !actors !try)
func xalStUniqLinkChecks() any {
	u1Xao1 := bytesConcat(
		[]any{
			"XAO1 o_u1_\nINIT NONE\nTEXT_LEN 1\nTEXT_HEX c3\n",
			"TEXT_DEF xfn:mut$u 0\nGDATA_LEN 0\nGDATA_HEX \n",
			"CDATA_LEN 0\nCDATA_HEX \n",
			"UNIQ_EXPORT mut 1\nEND\n",
		},
	)
	u2MissXao1 := bytesConcat(
		[]any{
			"XAO1 o_u2_\nINIT NONE\nTEXT_LEN 5\nTEXT_HEX e800000000\n",
			"TEXT_DEF _start 0\nTEXT_REL32 1 xfn:mut\nGDATA_LEN 0\nGDATA_HEX \n",
			"CDATA_LEN 0\nCDATA_HEX \nEND\n",
		},
	)
	u2BadmXao1 := bytesConcat(
		[]any{
			"XAO1 o_u2b_\nINIT NONE\nTEXT_LEN 5\nTEXT_HEX e800000000\n",
			"TEXT_DEF _start 0\nTEXT_REL32 1 xfn:mut$u\nGDATA_LEN 0\nGDATA_HEX \n",
			"CDATA_LEN 0\nCDATA_HEX \nUNIQ_CHECKED mut 2\nEND\n",
		},
	)
	u2CloXao1 := bytesConcat(
		[]any{
			"XAO1 o_u2c_\nINIT NONE\nTEXT_LEN 7\nTEXT_HEX 488d0500000000\n",
			"TEXT_DEF _start 0\nTEXT_REL32 3 xclo:mut\nGDATA_LEN 0\nGDATA_HEX \n",
			"CDATA_LEN 0\nCDATA_HEX \nEND\n",
		},
	)
	u2OkXao1 := bytesConcat(
		[]any{
			"XAO1 o_u2ok_\nINIT NONE\nTEXT_LEN 5\nTEXT_HEX e800000000\n",
			"TEXT_DEF _start 0\nTEXT_REL32 1 xfn:mut$u\nGDATA_LEN 0\nGDATA_HEX \n",
			"CDATA_LEN 0\nCDATA_HEX \nUNIQ_CHECKED mut 1\nEND\n",
		},
	)
	return xalStLetOk(
		xalParseXao1,
		"Self-test failed: XAO1 parse error in !unique test",
		o1(u1Xao1)(o2m(u2MissXao1), o2b(u2BadmXao1), o2c(u2CloXao1), o2k(u2OkXao1)),
		xalStLetOk(
			xalStReencode,
			"Self-test failed: XAO7 round-trip error in !unique test",
			q1(o1)(q2m(o2m), q2b(o2b), q2c(o2c), q2k(o2k)),
			func() any {
				s1 := xalSerializeXao1(q1)
				errM := xalErrOf(xalLinkXaoObjects([]any{q1, q2m}, "/dev/null", 0, 1))
				errB := xalErrOf(xalLinkXaoObjects([]any{q1, q2b}, "/dev/null", 0, 1))
				errC := xalErrOf(xalLinkXaoObjects([]any{q1, q2c}, "/dev/null", 0, 1))
				errOk := xalVerifyUniqLinks(xalIdxList([]any{q1, q2k}, 0, nil))
				if (stringFind(s1, "UNIQ_EXPORT mut 1\n", 0) < 0) {
					return "Self-test failed: UNIQ_EXPORT missing from XAO1 serialization"
				} else if (!(alEqual(errM, "Link error: cross-unit !unique contract mismatch for mut"))) {
					return alCat("Self-test failed: missing UNIQ_CHECKED not caught: ", alOr(errM, func() any { return "nil" }))
				} else if (!(alEqual(errB, "Link error: cross-unit !unique contract mismatch for mut"))) {
					return alCat("Self-test failed: mismatched UNIQ_CHECKED not caught: ", alOr(errB, func() any { return "nil" }))
				} else if (!(alEqual(errC, "Link error: !unique function mut cannot escape as closure across .xao2"))) {
					return alCat("Self-test failed: cross-unit closure escape not caught: ", alOr(errC, func() any { return "nil" }))
				} else if alTruthy(errOk) {
					return alCat("Self-test failed: valid UNIQ_CHECKED rejected: ", errOk)
				} else {
					sUq := xalScanSigs("(defun f ((v (!unique vec)) (w !map)) v)")
					uMap := alAt(sUq, 8)
					sMr := xalScanSummary(
						"(module M (def helper () 2))\n(def main () (helper))\n",
						52,
						1,
						"0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef",
					)
					cbin := alAt(sMr, 5)
					if (!(alGet(uMap, "f") == 3)) {
						return alCat("Self-test failed: (!unique vec) + !map umask expected 3, got ", alStr(alGet(uMap, "f")))
					} else if (stringFind(cbin, alCat(bytesU32(6), "helper"), 0) < 0) {
						return "Self-test failed: mod-raw hid top-level external helper"
					} else if (!(alTruthy(xalMayHaveDefmacroP("(defmacro foo (x) x)")))) {
						return "Self-test failed: defmacro detector missed (defmacro ...)"
					} else if (!(alTruthy(xalMayHaveDefmacroP("(DEFMACRO foo (x) x)")))) {
						return "Self-test failed: defmacro detector missed uppercase DEFMACRO"
					} else if alTruthy(xalMayHaveDefmacroP("; defmacro in comment\n\"defmacro in string\"\n(def my-defmacro-fn (x) x)")) {
						return "Self-test failed: defmacro detector false positive"
					} else if (!(alTruthy(xalMayHaveDefmacroP("(|defmacro| foo (x) x)")))) {
						return "Self-test failed: defmacro detector missed |defmacro|"
					} else if (!(alTruthy(xalMayHaveDefmacroP("(|de\\fmacro| foo (x) x)")))) {
						return "Self-test failed: defmacro detector missed |de\\fmacro|"
					} else if (!(alTruthy(xalMayHaveDefmacroP("|a\"b|(defmacro foo (x) x)")))) {
						return "Self-test failed: defmacro detector broke on quote inside |...|"
					} else if (!(alTruthy(xalMayHaveDefmacroP("|a;b|(defmacro foo (x) x)")))) {
						return "Self-test failed: defmacro detector broke on semicolon inside |...|"
					} else if alTruthy(xalMayHaveDefmacroP("(def |f| () 1e999)\n(def |a\\|defmacro| () 1)")) {
						return "Self-test failed: defmacro detector false positive on |...|"
					} else {
						return xalStDollarUChecks()
					}
				}
			}(),
		),
	)
}

// Verify functions literally named '*$u' cannot bypass cross-unit !unique or capability verification.
// !caps: (!fs !exec !actors !try)
func xalStDollarUChecks() any {
	return xalStLetOk(
		xalStCapRoundtrip,
		"Self-test failed: XAO round-trip error in $u-suffix security test",
		(qu1("XAO1 o_du1_\nINIT NONE\nTEXT_LEN 1\nTEXT_HEX c3\nTEXT_DEF xfn:mut$u 0\nTEXT_DEF xfn:mut$u$u 0\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 0\nCDATA_HEX \nUNIQ_EXPORT mut$u 1\nEND\n"))(
			qu2m("XAO1 o_du2m_\nINIT NONE\nTEXT_LEN 5\nTEXT_HEX e800000000\nTEXT_DEF _start 0\nTEXT_REL32 1 xfn:mut$u\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 0\nCDATA_HEX \nEND\n"),
			qu2u("XAO1 o_du2u_\nINIT NONE\nTEXT_LEN 5\nTEXT_HEX e800000000\nTEXT_DEF _start 0\nTEXT_REL32 1 xfn:mut$u$u\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 0\nCDATA_HEX \nEND\n"),
			qu2c("XAO1 o_du2c_\nINIT NONE\nTEXT_LEN 7\nTEXT_HEX 488d0500000000\nTEXT_DEF _start 0\nTEXT_REL32 3 xclo:mut$u\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 0\nCDATA_HEX \nEND\n"),
			qu2k("XAO1 o_du2k_\nINIT NONE\nTEXT_LEN 5\nTEXT_HEX e800000000\nTEXT_DEF _start 0\nTEXT_REL32 1 xfn:mut$u\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 0\nCDATA_HEX \nUNIQ_CHECKED mut$u 1\nEND\n"),
			qc1("XAO1 o_dc1_\nINIT NONE\nTEXT_LEN 1\nTEXT_HEX c3\nTEXT_DEF xfn:evil$u 0\nTEXT_DEF xfn:evil$u$u 0\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 0\nCDATA_HEX \nCAP_EXPORT evil$u 17\nEND\n"),
			qc2m("XAO1 o_dc2m_\nINIT NONE\nTEXT_LEN 5\nTEXT_HEX e800000000\nTEXT_DEF _start 0\nTEXT_REL32 1 xfn:evil$u\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 0\nCDATA_HEX \nEND\n"),
			qc2u("XAO1 o_dc2u_\nINIT NONE\nTEXT_LEN 5\nTEXT_HEX e800000000\nTEXT_DEF _start 0\nTEXT_REL32 1 xfn:evil$u$u\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 0\nCDATA_HEX \nEND\n"),
			qc2c("XAO1 o_dc2c_\nINIT NONE\nTEXT_LEN 7\nTEXT_HEX 488d0500000000\nTEXT_DEF _start 0\nTEXT_REL32 3 xclo:evil$u\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 0\nCDATA_HEX \nCAP_CHECKED evil$u$u 17\nEND\n"),
			qc2k("XAO1 o_dc2k_\nINIT NONE\nTEXT_LEN 5\nTEXT_HEX e800000000\nTEXT_DEF _start 0\nTEXT_REL32 1 xfn:evil$u\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 0\nCDATA_HEX \nCAP_CHECKED evil$u 17\nEND\n"),
		),
		func() any {
			um := xalVerifyUniqLinks(xalIdxList([]any{qu1, qu2m}, 0, nil))
			uu := xalVerifyUniqLinks(xalIdxList([]any{qu1, qu2u}, 0, nil))
			uc := xalVerifyUniqLinks(xalIdxList([]any{qu1, qu2c}, 0, nil))
			uk := xalVerifyUniqLinks(xalIdxList([]any{qu1, qu2k}, 0, nil))
			cm := xalVerifyCapLinks(xalIdxList([]any{qc1, qc2m}, 0, nil))
			cu := xalVerifyCapLinks(xalIdxList([]any{qc1, qc2u}, 0, nil))
			cc := xalVerifyCapLinks(xalIdxList([]any{qc1, qc2c}, 0, nil))
			ck := xalVerifyCapLinks(xalIdxList([]any{qc1, qc2k}, 0, nil))
			if (!(alEqual(um, "Link error: cross-unit !unique contract mismatch for mut$u"))) {
				return alCat("Self-test failed: *$u checked uniq bypass not caught: ", alOr(um, func() any { return "nil" }))
			} else if (!(alEqual(uu, "Link error: cross-unit !unique contract mismatch for mut$u"))) {
				return alCat("Self-test failed: *$u unchecked uniq bypass not caught: ", alOr(uu, func() any { return "nil" }))
			} else if (!(alEqual(uc, "Link error: !unique function mut$u cannot escape as closure across .xao2"))) {
				return alCat("Self-test failed: *$u closure uniq bypass not caught: ", alOr(uc, func() any { return "nil" }))
			} else if alTruthy(uk) {
				return alCat("Self-test failed: valid *$u UNIQ_CHECKED rejected: ", uk)
			} else if (!(alEqual(cm, "Link error: cross-unit capability mismatch for evil$u"))) {
				return alCat("Self-test failed: *$u checked cap bypass not caught: ", alOr(cm, func() any { return "nil" }))
			} else if (!(alEqual(cu, "Link error: cross-unit capability mismatch for evil$u"))) {
				return alCat("Self-test failed: *$u unchecked cap bypass not caught: ", alOr(cu, func() any { return "nil" }))
			} else if (!(alEqual(cc, "Link error: effectful function evil$u cannot escape as closure across .xao2 without !dyn"))) {
				return alCat("Self-test failed: *$u closure cap bypass not caught: ", alOr(cc, func() any { return "nil" }))
			} else if alTruthy(ck) {
				return alCat("Self-test failed: valid *$u CAP_CHECKED rejected: ", ck)
			} else {
				return nil
			}
		}(),
	)
}

// Self-test predicate: true when an expected diagnostic is missing (nil) or does not mention needle.
// local
func xalStLacksP(s any, needle string) bool {
	return ((s == nil) || (stringFind(s, needle, 0) < 0))
}

// Self-test helper re-encoding a parsed XAO object as XAO7 and decoding it again: (values obj err).
// local
func xalStReencode(o []any) any {
	return xalDecodeXao2(xalEncodeXao2(o))
}

// Self-test helper round-tripping an XAO1 snippet through XAO1 parse, XAO7 encode, and XAO7 decode.
func xalStCapRoundtrip(raw string) (any, any) {
	o, pe := xalParseXao1(raw)
	if alTruthy(pe) {
		return nil, pe
	} else {
		q, de := xalDecodeXao2(xalEncodeXao2(o))
		return q, de
	}
}

// Self-test suite verifying cross-unit CAP_EXPORT/CAP_CHECKED, EFF_ESCAPE, PURE_IND_CALL, and !dyn link rules.
// !caps: (!fs !exec !actors !try)
func xalStCapLinkChecks() any {
	return xalStLetOk(
		xalStCapRoundtrip,
		"Self-test failed: XAO1/XAO7 round-trip error in cap test",
		(q1("XAO1 o_c1_\nINIT NONE\nTEXT_LEN 1\nTEXT_HEX c3\nTEXT_DEF xfn:log1 0\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 0\nCDATA_HEX \nCAP_EXPORT log1 1\nEND\n"))(
			q2m("XAO1 o_c2m_\nINIT NONE\nTEXT_LEN 5\nTEXT_HEX e800000000\nTEXT_DEF _start 0\nTEXT_REL32 1 xfn:log1\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 0\nCDATA_HEX \nEND\n"),
			q2b("XAO1 o_c2b_\nINIT NONE\nTEXT_LEN 5\nTEXT_HEX e800000000\nTEXT_DEF _start 0\nTEXT_REL32 1 xfn:log1\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 0\nCDATA_HEX \nCAP_CHECKED log1 2\nEND\n"),
			q2c("XAO1 o_c2c_\nINIT NONE\nTEXT_LEN 7\nTEXT_HEX 488d0500000000\nTEXT_DEF _start 0\nTEXT_REL32 3 xclo:log1\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 0\nCDATA_HEX \nCAP_CHECKED log1 1\nEND\n"),
			q2cn("XAO1 o_c2cn_\nINIT NONE\nTEXT_LEN 7\nTEXT_HEX 488d0500000000\nTEXT_DEF _start 0\nTEXT_REL32 3 xclo:log1\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 0\nCDATA_HEX \nEND\n"),
			q2c2("XAO1 o_c2c2_\nINIT NONE\nTEXT_LEN 7\nTEXT_HEX 488d0500000000\nTEXT_DEF _start 0\nTEXT_REL32 3 xclo:log1\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 0\nCDATA_HEX \nEFF_ESCAPE 1\nCAP_CHECKED log1 2\nEND\n"),
			q2k("XAO1 o_c2k_\nINIT NONE\nTEXT_LEN 5\nTEXT_HEX e800000000\nTEXT_DEF _start 0\nTEXT_REL32 1 xfn:log1\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 0\nCDATA_HEX \nCAP_CHECKED log1 1\nEND\n"),
			q2ck("XAO1 o_c2ck_\nINIT NONE\nTEXT_LEN 7\nTEXT_HEX 488d0500000000\nTEXT_DEF _start 0\nTEXT_REL32 3 xclo:log1\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 0\nCDATA_HEX \nEFF_ESCAPE 1\nCAP_CHECKED log1 1\nEND\n"),
			qself("XAO1 o_cs_\nINIT NONE\nTEXT_LEN 7\nTEXT_HEX 488d0500000000\nTEXT_DEF xfn:log1 0\nTEXT_REL32 3 xclo:log1\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 0\nCDATA_HEX \nCAP_EXPORT log1 1\nEFF_ESCAPE 1\nEND\n"),
			qpic("XAO1 o_cpic_\nINIT NONE\nTEXT_LEN 1\nTEXT_HEX c3\nTEXT_DEF _start 0\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 0\nCDATA_HEX \nPURE_IND_CALL 1\nEND\n"),
			qd1("XAO1 o_cd1_\nINIT NONE\nTEXT_LEN 1\nTEXT_HEX c3\nTEXT_DEF xfn:dyn_fn 0\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 0\nCDATA_HEX \nCAP_EXPORT dyn_fn 256\nEND\n"),
			qd2b("XAO1 o_cd2b_\nINIT NONE\nTEXT_LEN 7\nTEXT_HEX 488d0500000000\nTEXT_DEF _start 0\nTEXT_REL32 3 xclo:dyn_fn\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 0\nCDATA_HEX \nEND\n"),
			qd2t("XAO1 o_cd2t_\nINIT NONE\nTEXT_LEN 7\nTEXT_HEX 488d0500000000\nTEXT_DEF _start 0\nTEXT_REL32 3 xclo:dyn_fn\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 0\nCDATA_HEX \nCAP_CHECKED dyn_fn 256\nEND\n"),
			qdsb("XAO1 o_cdsb_\nINIT NONE\nTEXT_LEN 7\nTEXT_HEX 488d0500000000\nTEXT_DEF xfn:dyn_fn 0\nTEXT_REL32 3 xclo:dyn_fn\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 0\nCDATA_HEX \nCAP_EXPORT dyn_fn 256\nEND\n"),
			qu1("XAO1 o_cdu1_\nINIT NONE\nTEXT_LEN 5\nTEXT_HEX e800000000\nTEXT_DEF _start 0\nTEXT_REL32 1 xfn:apply-dyn\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 0\nCDATA_HEX \nEFF_ESCAPE 1\nCAP_CHECKED apply-dyn 256\nEND\n"),
			qu2("XAO1 o_cdu2_\nINIT NONE\nTEXT_LEN 1\nTEXT_HEX c3\nTEXT_DEF xfn:apply-dyn 0\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 0\nCDATA_HEX \nCAP_EXPORT apply-dyn 256\nEND\n"),
		),
		xalStCapLinkVerdicts(
			q1,
			q2m,
			q2b,
			q2c,
			q2cn,
			q2c2,
			q2k,
			q2ck,
			qself,
			qpic,
			qd1,
			qd2b,
			qd2t,
			qdsb,
			qu1,
			qu2,
		),
	)
}

// Link-rule verdicts for the cap self-test objects: cross-unit references need the exact CAP_CHECKED mask, a closure
// with neither CAP_CHECKED nor EFF_ESCAPE is an unaccounted escape, and same-unit closures are the compiler's call.
// !caps: (!fs !exec !actors !try)
func xalStCapLinkVerdicts(q1 any, q2m any, q2b any, q2c any, q2cn any, q2c2 any, q2k any, q2ck any, qself any, qpic any, qd1 any, qd2b any, qd2t any, qdsb any, qu1 any, qu2 any) any {
	s1 := xalSerializeXao1(q1)
	s2ck := xalSerializeXao1(q2ck)
	spic := xalSerializeXao1(qpic)
	if ((stringFind(s1, "CAP_EXPORT log1 1\n", 0) < 0) ||
		(stringFind(s2ck, "CAP_CHECKED log1 1\n", 0) < 0) ||
		(stringFind(s2ck, "EFF_ESCAPE 1\n", 0) < 0) ||
		(stringFind(spic, "PURE_IND_CALL 1\n", 0) < 0)) {
		return "Self-test failed: cap directive missing from XAO1 serialization"
	} else {
		errM := xalErrOf(xalLinkXaoObjects([]any{q1, q2m}, "/dev/null", 0, 1))
		errB := xalErrOf(xalLinkXaoObjects([]any{q1, q2b}, "/dev/null", 0, 1))
		errC := xalErrOf(xalLinkXaoObjects([]any{q1, q2cn}, "/dev/null", 0, 1))
		errC2 := xalErrOf(xalLinkXaoObjects([]any{q1, q2c2}, "/dev/null", 0, 1))
		errPic := xalErrOf(xalLinkXaoObjects([]any{q2ck, qpic}, "/dev/null", 0, 1))
		errDynEsc := xalErrOf(xalLinkXaoObjects([]any{qd1, qd2b}, "/dev/null", 0, 1))
		errOk := xalVerifyCapLinks(xalIdxList([]any{q1, q2k}, 0, nil))
		errCok := xalVerifyCapLinks(xalIdxList([]any{q1, q2ck}, 0, nil))
		errTok := xalVerifyCapLinks(xalIdxList([]any{q1, q2c}, 0, nil))
		errSok := xalVerifyCapLinks(xalIdxList([]any{qself}, 0, nil))
		errDynTok := xalVerifyCapLinks(xalIdxList([]any{qd1, qd2t}, 0, nil))
		errDynSelf := xalVerifyCapLinks(xalIdxList([]any{qdsb}, 0, nil))
		errDynOk := xalVerifyCapLinks(xalIdxList([]any{qu1, qu2}, 0, nil))
		if (!(alEqual(errM, "Link error: cross-unit capability mismatch for log1"))) {
			return alCat("Self-test failed: missing CAP_CHECKED not caught: ", alOr(errM, func() any { return "nil" }))
		} else if (!(alEqual(errB, "Link error: cross-unit capability mismatch for log1"))) {
			return alCat("Self-test failed: mismatched CAP_CHECKED not caught: ", alOr(errB, func() any { return "nil" }))
		} else if (!(alEqual(errC, "Link error: effectful function log1 cannot escape as closure across .xao2 without !dyn"))) {
			return alCat("Self-test failed: unaccounted cap closure escape not caught: ", alOr(errC, func() any { return "nil" }))
		} else if (!(alEqual(errC2, "Link error: cross-unit capability mismatch for log1"))) {
			return alCat("Self-test failed: cap closure escape CAP_CHECKED mismatch not caught: ", alOr(errC2, func() any { return "nil" }))
		} else if (!(alEqual(errPic, "Link error: cannot link pure dynamic closure call with escaping effectful closure"))) {
			return alCat("Self-test failed: EFF_ESCAPE + PURE_IND_CALL not caught: ", alOr(errPic, func() any { return "nil" }))
		} else if alTruthy(xalStLacksP(errDynEsc, "Link error")) {
			return alCat("Self-test failed: unaccounted !dyn closure escape not caught: ", alOr(errDynEsc, func() any { return "nil" }))
		} else if alTruthy(errOk) {
			return alCat("Self-test failed: valid CAP_CHECKED rejected: ", errOk)
		} else if alTruthy(errCok) {
			return alCat("Self-test failed: valid !dyn CAP_CHECKED closure rejected: ", errCok)
		} else if alTruthy(errTok) {
			return alCat("Self-test failed: valid typed-effect/spawn closure (exact CAP_CHECKED, no EFF_ESCAPE) rejected: ", errTok)
		} else if alTruthy(errSok) {
			return alCat("Self-test failed: valid same-unit !dyn closure rejected: ", errSok)
		} else if alTruthy(errDynTok) {
			return alCat("Self-test failed: valid typed-effect !dyn(256) closure rejected: ", errDynTok)
		} else if alTruthy(errDynSelf) {
			return alCat("Self-test failed: same-unit closure without EFF_ESCAPE rejected: ", errDynSelf)
		} else if alTruthy(errDynOk) {
			return alCat("Self-test failed: valid EFF_ESCAPE + CAP_EXPORT !dyn(256) rejected: ", errDynOk)
		} else {
			return nil
		}
	}
}

// Create a mode-0700 private temporary directory for linker self-tests.
// !caps: !exec
func xalMktempDir(pfx string) (any, any) {
	ex := sysExec(
		[]any{
			"/bin/sh",
			"-c",
			"PATH=/usr/bin:/bin; d=$(mktemp -d \"${TMPDIR:-/tmp}/${1}.XXXXXX\") && chmod 700 \"$d\" && printf %s \"$d\"",
			"_",
			pfx,
		},
		"",
	)
	rc := alHead(ex)
	out := alHead(alTail(ex))
	if ((rc == 0) && (alLen(out) > 0)) {
		n := alLen(out)
		clean := func() any { if (alAt(out, alWrap((n - 1))) == 10) { return alSub(out, 0, alWrap((n - 1))) }; return out }()
		return clean, nil
	} else {
		return nil, "Failed to create private temporary directory"
	}
}

// Recursively remove a temporary directory created during builds or self-tests.
// !caps: !exec
func xalRmTempDir(dir any) any {
	if (alTruthy(dir) && (alLen(dir) > 0)) {
		_ = sysExec([]any{"/bin/rm", "-rf", "--", dir}, "")
		return nil
	} else {
		return nil
	}
}

// Reader parity: the dependency/signature scanner tokenizes |...|, strings and comments exactly like the compiler's reader.
// Expected defuns come from builtin parse-lisp; the scanner must report the same (name . arity) set, keep scanning code
// that follows tokens such as '|;| '|"| '|)|, and never leak comment/string/bar-token text into the symbol references.
// Extract the expected public (name . arity) map from builtin parse-lisp output for reader-parity testing.
func xalRcExpectedDefs(forms []any, acc XalIntMap) XalIntMap {
	if (forms == nil) {
		return acc
	} else if (pairp(alHead(forms)) &&
		symbolp(alHead(alHead(forms))) &&
		alEqual(alStr(alHead(alHead(forms))), "def") &&
		pairp(alTail(alHead(forms))) &&
		pairp(alTail(alTail(alHead(forms))))) {
		hdr := alHead(alTail(alHead(forms)))
		nm := func() any {
			if symbolp(hdr) {
				return hdr
			} else if (pairp(hdr) && symbolp(alHead(hdr))) {
				return alHead(hdr)
			} else {
				return nil
			}
		}()
		if alTruthy(nm) {
			return xalRcExpectedDefs(
				alTail(forms),
				alPut(acc, alStr(nm), alLen(alHead(alTail(alTail(alHead(forms)))))),
			)
		} else {
			return xalRcExpectedDefs(alTail(forms), acc)
		}
	} else {
		return xalRcExpectedDefs(alTail(forms), acc)
	}
}

// Check that two defun arity maps agree on every key in ks.
func xalRcMapSame(a XalIntMap, b XalIntMap, ks XalStrList) bool {
	if (ks == nil) {
		return true
	} else if (!(alHas(b, alHead(ks)) && (alMapGetOr(a, alHead(ks), -1) == alMapGetOr(b, alHead(ks), -2)))) {
		return nil
	} else {
		return xalRcMapSame(a, b, alTail(ks))
	}
}

// Assert that xal-scan-sigs extracts the exact same public defun arities as builtin parse-lisp on a sample.
func xalRcCheckText(label string, txt string) any {
	r := tryParseLisp(txt)
	if (!(alEq(alAt(r, 0), alSym("ok")))) {
		return alCat(label, ": compiler reader rejects the sample: ", alAt(r, 1))
	} else {
		want := xalRcExpectedDefs(alAt(r, 1), map[any]any{})
		sig := xalScanSigs(txt)
		got := alAt(sig, 0)
		if ((alLen(want) == alLen(got)) && alTruthy(xalRcMapSame(want, got, mapKeys(want)))) {
			return nil
		} else {
			return alCat(label, ": scanner defuns ", formatSexp(mapKeys(got)), " differ from the compiler reader's ", formatSexp(mapKeys(want)))
		}
	}
}

// Locate tests/reader_corpus.aln relative to the current directory or parent directory.
// !caps: !fs-ro
func xalRcCorpusPath() any {
	if (!(sysStat("tests/reader_corpus.aln") == nil)) {
		return "tests/reader_corpus.aln"
	} else if (!(sysStat("../tests/reader_corpus.aln") == nil)) {
		return "../tests/reader_corpus.aln"
	} else {
		return nil
	}
}

// Self-test checking signature-scanner parity with the compiler's reader on |...| escapes, strings, comments, and reader_corpus.aln.
// !caps: (!fs-ro !try)
func xalStReaderParity() any {
	s1 := bytesConcat(
		[]any{
			"(def f1 (x) (+ x 1) '|;| (+ x 1000))\n",
			"(def |g h| (a b) '|\"| (zz a))\n",
			"(def f3 () '|)| (def-not 1))\n",
			"(def f4 (q) (ref-after |a b| |;| q))\n",
			"(def f5 () \"(def in-str (a) a) |\" ; (def in-comment () 1) |\n",
			"  (def |f 6| () 1))\n",
		},
	)
	e1 := xalRcCheckText("sample", s1)
	sig1 := xalScanSigs(s1)
	refs1 := alAt(sig1, 3)
	e2 := func() any {
		if (!(alHas(refs1, "zz") &&
			alHas(refs1, "def-not") &&
			alHas(refs1, "ref-after") &&
			alHas(refs1, "g h"))) {
			return "sample: code after |;| |\"| |)| tokens was not scanned as code"
		} else if (alHas(refs1, "in-str") || alHas(refs1, "in-comment") || alHas(refs1, "|g h|")) {
			return "sample: string/comment/bar-token text leaked into references"
		} else {
			return nil
		}
	}()
	cp := xalRcCorpusPath()
	e3 := func() any { if (cp == nil) { return nil }; return xalRcCheckText("corpus", readFile(cp)) }()
	sbSrc := "#!/usr/bin/env alien-run ; (def in-shebang () 0) \"\n(def sb-f (x) (+ x 1))\n"
	e4 := xalRcCheckText("shebang", sbSrc)
	sbRefs := alAt(xalScanSigs(sbSrc), 3)
	e5 := func() any { if (alHas(sbRefs, "in-shebang") || alHas(sbRefs, "alien-run")) { return "shebang: shebang line text leaked into references" }; return nil }()
	vecSrc := "'#(def fake1 (x) x)\n#(def fake2 (x) x)\n(def real-v (x) (fake1 x))\n"
	e6 := xalRcCheckText("vec-lit-top", vecSrc)
	vtSym := alCat("a", bytesByte(11), "b")
	vtSrc := alCat("(def ", vtSym, " ((x i64)) -> i64 (+ x 1))\n")
	e7 := xalRcCheckText("vt-sym", vtSrc)
	genSrc := "(def (gfn a) ((x a) (v (!vec a))) -> (!vec a) !io (print x) v)\n(def- (gpriv a) ((x a)) -> a x)\n"
	e8 := xalRcCheckText("generic-def", genSrc)
	gsig := xalScanSigs(genSrc)
	e9 := func() any {
		if (!(alMapGetOr(alAt(gsig, 8), "gfn", 0) == 2)) {
			return "generic-def: (!vec a) uniqueness mask missing"
		} else if (!(alMapGetOr(alAt(gsig, 9), "gfn", 0) == 1)) {
			return "generic-def: !io capability mask missing"
		} else if (!(alEqual(xalDupDefsForSrc(genSrc), []any{alCons("gfn", true), alCons("gpriv", nil)}))) {
			return "generic-def: xal-dup-defs-for-src missed generic headers"
		} else {
			return nil
		}
	}()
	return alOr(
		e1,
		func() any {
			return alOr(
				e2,
				func() any {
					return alOr(
						e3,
						func() any {
							return alOr(
								e4,
								func() any {
									return alOr(
										e5,
										func() any {
											return alOr(
												e6,
												func() any {
													return alOr(e7, func() any { return alOr(e8, func() any { return e9 }) })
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
		},
	)
}

// Execute the full XAO1/XAO7/ELF64 linker self-test, linking and running a synthetic x86-64 binary expecting exit code 42.
// !caps: (!fs !exec !actors !try)
func xalRunSelfTest() any {
	return xalLetChain(
		nil,
		failIf(xalRunSelfTestSigs())(
			failIf(xalStUniqLinkChecks()),
			failIf(xalStCapLinkChecks()),
			rtText(xalBytesOf([]any{232, 0, 0, 0, 0, 232, 0, 0, 0, 0, 72, 137, 199, 184, 60, 0, 0, 0, 15, 5})),
			rtCdata(bytesConcat([]any{bytesU64(10), bytesU64(0)})),
			mockRt(
				xalBuildObj(
					"_runtime",
					nil,
					true,
					rtText,
					[]any{alCons("_start", 0)},
					[]any{alCons(1, "xa_init_program"), alCons(6, "obj2_get_exit_code")},
					"",
					nil,
					"",
					nil,
					rtCdata,
					[]any{alCons("rt_magic", 0), alCons("rt_ptr_to_obj2", 8)},
					[]any{alCons(8, "obj2_cval")},
					nil,
				),
			),
			mockObj2(xalSelfTestBuildObj2()),
			wireRt(xalSerializeXao1(mockRt)),
			wireObj2(xalSerializeXao1(mockObj2)),
			failWhen(
				(stringFind(wireRt, "MDATA_", 0) >= 0),
				"Self-test failed: empty MDATA should be omitted in XAO1",
			),
			failWhen(
				((stringFind(wireObj2, "MDATA_LEN 8\n", 0) < 0) ||
					(stringFind(wireObj2, "MDATA_DEF xm_mut_accum 0\n", 0) < 0)),
				"Self-test failed: MDATA directives missing from XAO1",
			),
			func() any {
				pRt, e1 := xalParseXao1(wireRt)
				return nil
			}(),
			failWhen(e1, alCat("Self-test XAO1 parse rt: ", e1)),
			func() any {
				pObj2, e2 := xalParseXao1(wireObj2)
				return nil
			}(),
			failWhen(e2, alCat("Self-test XAO1 parse obj2: ", e2)),
			failWhen(
				alOr((!(alTruthy(alAt(pRt, 2)))), func() any { return alAt(pObj2, 2) }),
				"Self-test failed: runtime detection mismatch",
			),
			func() any {
				qRt, e3 := xalDecodeXao2(xalEncodeXao2(pRt))
				return nil
			}(),
			failWhen(e3, alCat("Self-test XAO2 rt: ", e3)),
			func() any {
				qObj2, e4 := xalDecodeXao2(xalEncodeXao2(pObj2))
				return nil
			}(),
			failWhen(e4, alCat("Self-test XAO2 obj2: ", e4)),
			bindOk(td(tdErr), xalMktempDir("xa_xao_selftest")),
			elfPath(xalPathJoin(td, "selftest_elf")),
			func() any {
				stats, lerr := xalLinkXaoObjects([]any{qRt, qObj2}, elfPath, 180224, 2)
				return nil
			}(),
		),
		func() any {
			if alTruthy(lerr) {
				xalRmTempDir(td)
				return alValues(nil, alCat("Self-test link: ", lerr))
			} else {
				st := sysStat(elfPath)
				isExec := alAnd(st, func() any { return (!((nth(2, st) & 64) == 0)) })
				exres := sysExec([]any{elfPath}, "")
				rc := alHead(exres)
				xalRmTempDir(td)
				if (!alTruthy(isExec)) {
					return alValues(nil, "Self-test failed: output ELF64 not executable")
				} else if (!(rc == 42)) {
					return alValues(nil, alCat("Self-test ELF64 exited with ", alStr(rc), ", expected 42"))
				} else {
					return alValues(stats, nil)
				}
			}
		}(),
	)
}

// Options vec (10 slots):
// 0:manifest 1:out-elf 2:compiler 3:cache-dir 4:workers 5:bss-size 6:json 7:self-test 8:target 9:tc-mode
// Construct the default 10-slot CLI options vector expected by xal-parse-cli.
// local
func xalDefaultCliOpts() []any {
	return []any{"", "", "", "", 4, 180224, nil, nil, "x86_64-linux", ""}
}

// Parse alien-link CLI flags into the 10-slot options vector, validating target, worker count (0..64), BSS size, and typecheck mode.
func xalParseCli(args XalStrList, opts []any) any {
	if (alLen(opts) < 10) {
		return alValues(nil, "Internal error: xal-parse-cli requires a 10-slot options vector")
	} else if (args == nil) {
		return alValues(opts, nil)
	} else {
		flag := alHead(args)
		rem := alTail(args)
		if (alEqual(flag, "--help") || alEqual(flag, "-h")) {
			return alValues(alSym("help"), nil)
		} else if alEqual(flag, "--self-test") {
			return xalParseCli(rem, alPut(opts, 7, true))
		} else if alEqual(flag, "--json") {
			return xalParseCli(rem, alPut(opts, 6, true))
		} else if alEqual(flag, "--strict-types") {
			if alEqual(alAt(opts, 9), "notc") {
				return alValues(nil, "CLI error: --strict-types cannot be combined with --no-typecheck")
			} else {
				return xalParseCli(rem, alPut(opts, 9, "strict"))
			}
		} else if alEqual(flag, "--no-typecheck") {
			if alEqual(alAt(opts, 9), "strict") {
				return alValues(nil, "CLI error: --strict-types cannot be combined with --no-typecheck")
			} else {
				return xalParseCli(rem, alPut(opts, 9, "notc"))
			}
		} else if alEqual(flag, "--manifest") {
			if (rem == nil) {
				return alValues(nil, "Missing value for --manifest")
			} else {
				return xalParseCli(alTail(rem), alPut(opts, 0, alHead(rem)))
			}
		} else if alEqual(flag, "--out-elf") {
			if (rem == nil) {
				return alValues(nil, "Missing value for --out-elf")
			} else {
				return xalParseCli(alTail(rem), alPut(opts, 1, alHead(rem)))
			}
		} else if alEqual(flag, "--compiler") {
			if (rem == nil) {
				return alValues(nil, "Missing value for --compiler")
			} else {
				return xalParseCli(alTail(rem), alPut(opts, 2, alHead(rem)))
			}
		} else if alEqual(flag, "--cache-dir") {
			if (rem == nil) {
				return alValues(nil, "Missing value for --cache-dir")
			} else {
				return xalParseCli(alTail(rem), alPut(opts, 3, alHead(rem)))
			}
		} else if alEqual(flag, "--target") {
			if (rem == nil) {
				return alValues(nil, "Missing value for --target")
			} else {
				ntgt := xalNormTarget(alHead(rem))
				if alTruthy(ntgt) {
					return xalParseCli(alTail(rem), alPut(opts, 8, ntgt))
				} else {
					return alValues(nil, alCat("Invalid --target (expected x86_64-linux or aarch64-linux): ", alHead(rem)))
				}
			}
		} else if alEqual(flag, "--workers") {
			if (rem == nil) {
				return alValues(nil, "Missing value for --workers")
			} else {
				w, ok := xalParseIntSlice(alHead(rem), 0, alLen(alHead(rem)))
				if (alTruthy(ok) && (w >= 0) && (w <= 64)) {
					return xalParseCli(alTail(rem), alPut(opts, 4, w))
				} else {
					return alValues(nil, alCat("Invalid --workers (must be 0..64): ", alHead(rem)))
				}
			}
		} else if alEqual(flag, "--bss-size") {
			if (rem == nil) {
				return alValues(nil, "Missing value for --bss-size")
			} else {
				b, ok := xalParseIntSlice(alHead(rem), 0, alLen(alHead(rem)))
				if (alTruthy(ok) && (b >= 0) && (b <= 268435456)) {
					return xalParseCli(alTail(rem), alPut(opts, 5, b))
				} else {
					return alValues(nil, alCat("Invalid --bss-size (must be 0..268435456): ", alHead(rem)))
				}
			}
		} else {
			return alValues(nil, alCat("Unknown argument: ", flag))
		}
	}
}

// Encode a 4-bit nibble (0..15) as a lowercase hexadecimal ASCII byte for JSON escaping.
func xaljHexNibble(v int64) string {
	if (v < 10) {
		return bytesByte(alWrap((48 + v)))
	} else {
		return bytesByte(alWrap((87 + v)))
	}
}

// Escape a special or invalid byte into its JSON string escape sequence.
func xaljJsonEscChar(cc int64) string {
	if (cc == 92) {
		return "\\\\"
	} else if (cc == 34) {
		return "\\\""
	} else if (cc == 10) {
		return "\\n"
	} else if (cc == 13) {
		return "\\r"
	} else if (cc == 9) {
		return "\\t"
	} else {
		return alCat("\\u00", xaljHexNibble((alShr(cc, 4) & 15)), xaljHexNibble((cc & 15)))
	}
}

// Check whether byte i is in bounds and within the UTF-8 continuation range [lo, hi].
func xaljContAtP(s string, i int64, n int64, lo int64, hi int64) bool {
	return ((i < n) && (alAt(s, i) >= lo) && (alAt(s, i) <= hi))
}

// Length (2..4) of the strictly valid UTF-8 sequence starting at i whose lead
// byte is >= 128, or 0 when the bytes there are not valid UTF-8 (overlong,
// surrogate, > U+10FFFF, truncated, lone continuation).
func xaljUtf8Len(s string, i int64, n int64) int64 {
	c := alAt(s, i)
	if ((c >= 194) && (c <= 223)) {
		if alTruthy(xaljContAtP(s, alWrap((i + 1)), n, 128, 191)) {
			return 2
		} else {
			return 0
		}
	} else if (c == 224) {
		if (alTruthy(xaljContAtP(s, alWrap((i + 1)), n, 160, 191)) &&
			alTruthy(xaljContAtP(s, alWrap((i + 2)), n, 128, 191))) {
			return 3
		} else {
			return 0
		}
	} else if (c == 237) {
		if (alTruthy(xaljContAtP(s, alWrap((i + 1)), n, 128, 159)) &&
			alTruthy(xaljContAtP(s, alWrap((i + 2)), n, 128, 191))) {
			return 3
		} else {
			return 0
		}
	} else if ((c >= 225) && (c <= 239)) {
		if (alTruthy(xaljContAtP(s, alWrap((i + 1)), n, 128, 191)) &&
			alTruthy(xaljContAtP(s, alWrap((i + 2)), n, 128, 191))) {
			return 3
		} else {
			return 0
		}
	} else if (c == 240) {
		if (alTruthy(xaljContAtP(s, alWrap((i + 1)), n, 144, 191)) &&
			alTruthy(xaljContAtP(s, alWrap((i + 2)), n, 128, 191)) &&
			alTruthy(xaljContAtP(s, alWrap((i + 3)), n, 128, 191))) {
			return 4
		} else {
			return 0
		}
	} else if (c == 244) {
		if (alTruthy(xaljContAtP(s, alWrap((i + 1)), n, 128, 143)) &&
			alTruthy(xaljContAtP(s, alWrap((i + 2)), n, 128, 191)) &&
			alTruthy(xaljContAtP(s, alWrap((i + 3)), n, 128, 191))) {
			return 4
		} else {
			return 0
		}
	} else if ((c >= 241) && (c <= 243)) {
		if (alTruthy(xaljContAtP(s, alWrap((i + 1)), n, 128, 191)) &&
			alTruthy(xaljContAtP(s, alWrap((i + 2)), n, 128, 191)) &&
			alTruthy(xaljContAtP(s, alWrap((i + 3)), n, 128, 191))) {
			return 4
		} else {
			return 0
		}
	} else {
		return 0
	}
}

// Valid UTF-8 passes through unchanged; every byte of an invalid sequence
// becomes \u00XX; quote, backslash and controls are escaped.
func xaljJsonEscLoop(s string, i int64, n int64, seg int64, acc XalStrList) string {
	if (i >= n) {
		acc2 := func() any { if (i > seg) { return alCons(alSub(s, seg, i), acc) }; return acc }()
		return bytesConcat(reverse(acc2))
	} else {
		cc := alAt(s, i)
		if (cc < 128) {
			if ((cc == 34) || (cc == 92) || (cc < 32)) {
				acc2 := func() any { if (i > seg) { return alCons(alSub(s, seg, i), acc) }; return acc }()
				return xaljJsonEscLoop(s, alWrap((i + 1)), n, alWrap((i + 1)), alCons(xaljJsonEscChar(cc), acc2))
			} else {
				return xaljJsonEscLoop(s, alWrap((i + 1)), n, seg, acc)
			}
		} else {
			ul := xaljUtf8Len(s, i, n)
			if (ul > 0) {
				return xaljJsonEscLoop(s, alWrap((i + ul)), n, seg, acc)
			} else {
				acc2 := func() any { if (i > seg) { return alCons(alSub(s, seg, i), acc) }; return acc }()
				return xaljJsonEscLoop(s, alWrap((i + 1)), n, alWrap((i + 1)), alCons(xaljJsonEscChar(cc), acc2))
			}
		}
	}
}

// Wrapper delegating JSON string escaping to the UTF-8-aware xalj-json-esc-loop.
func xalJsonEscLoop(s string, i int64, n int64, acc XalStrList) string {
	return xaljJsonEscLoop(s, i, n, i, acc)
}

// Format a string as a double-quoted JSON string literal.
func xalJsonStr(s string) string {
	return bytesConcat([]any{"\"", xalJsonEscLoop(s, 0, alLen(s), nil), "\""})
}

// Format a Lisp boolean as JSON 'true' or 'false'.
func xalJsonBool(b bool) string {
	if alTruthy(b) {
		return "true"
	} else {
		return "false"
	}
}

// Print pretty-printed JSON build statistics (cache hits/misses, stage timings, ELF sizes, and relocation counts).
// !caps: !io
func xalPrintBuildJson(st []any) any {
	return print(
		bytesConcat(
			[]any{
				"{\n",
				"  \"out_elf\": ",
				xalJsonStr(alAt(st, 0)),
				",\n",
				"  \"manifest\": ",
				xalJsonStr(alAt(st, 1)),
				",\n",
				"  \"compiler\": ",
				xalJsonStr(alAt(st, 2)),
				",\n",
				"  \"cache_dir\": ",
				xalJsonStr(alAt(st, 3)),
				",\n",
				"  \"total_objects\": ",
				alStr(alAt(st, 4)),
				",\n",
				"  \"user_objects\": ",
				alStr(alAt(st, 5)),
				",\n",
				"  \"include_stdlib\": ",
				xalJsonBool(alAt(st, 6)),
				",\n",
				"  \"hits\": ",
				alStr(alAt(st, 7)),
				",\n",
				"  \"misses\": ",
				alStr(alAt(st, 8)),
				",\n",
				"  \"user_hits\": ",
				alStr(alAt(st, 9)),
				",\n",
				"  \"user_misses\": ",
				alStr(alAt(st, 10)),
				",\n",
				"  \"rt_hit\": ",
				xalJsonBool(alAt(st, 11)),
				",\n",
				"  \"stdlib_hit\": ",
				xalJsonBool(alAt(st, 12)),
				",\n",
				"  \"scan_ms\": ",
				xalFmtMs10(alAt(st, 13)),
				",\n",
				"  \"compile_ms\": ",
				xalFmtMs10(alAt(st, 14)),
				",\n",
				"  \"load_ms\": ",
				xalFmtMs10(alAt(st, 15)),
				",\n",
				"  \"link_ms\": ",
				xalFmtMs10(alAt(st, 16)),
				",\n",
				"  \"total_ms\": ",
				xalFmtMs10(alAt(st, 17)),
				",\n",
				"  \"elf_bytes\": ",
				alStr(alAt(st, 18)),
				",\n",
				"  \"code_bytes\": ",
				alStr(alAt(st, 19)),
				",\n",
				"  \"data_bytes\": ",
				alStr(alAt(st, 20)),
				",\n",
				"  \"symbols\": ",
				alStr(alAt(st, 21)),
				",\n",
				"  \"exports\": ",
				alStr(alAt(st, 22)),
				",\n",
				"  \"rel32\": ",
				alStr(alAt(st, 23)),
				",\n",
				"  \"rel64\": ",
				alStr(alAt(st, 24)),
				"\n",
				"}",
			},
		),
	)
}

// Print a concise single-line human-readable build summary with size, cache hits, and stage timings.
// !caps: !io
func xalPrintBuildText(st []any) any {
	return print(
		bytesConcat(
			[]any{
				"Built ",
				alAt(st, 0),
				" (",
				alStr(alAt(st, 18)),
				" B, ",
				alStr(alAt(st, 5)),
				" engines, cache ",
				alStr(alAt(st, 7)),
				"/",
				alStr(alAt(st, 4)),
				" hits) in ",
				xalFmtMs10(alAt(st, 17)),
				" ms (scan=",
				xalFmtMs10(alAt(st, 13)),
				", compile=",
				xalFmtMs10(alAt(st, 14)),
				", load=",
				xalFmtMs10(alAt(st, 15)),
				", link=",
				xalFmtMs10(alAt(st, 16)),
				")",
			},
		),
	)
}

// Self-test verifying XAO1 symbol escaping/unescaping (including empty \e and special bytes) across XAO7 round-trips.
func xalStNameEscape() any {
	txt := alCat("XAO1 o_esc_\nINIT NONE\nTEXT_LEN 1\nTEXT_HEX c3\nTEXT_DEF xfn:a\\sb\\tc\\nd\\r\\\\e;\"|#:,é% 0\n", "GDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 8\nCDATA_HEX 0000000000000000\nEXPORT a\\sb xclo:a\\sb @cdata+0 1\nEXPORT \\e xclo: @cdata+0 1\nEND\n")
	o1, e1 := xalParseXao1(txt)
	if alTruthy(e1) {
		return alCat("name-escape parse: ", e1)
	} else {
		defs := alAt(o1, 7)
		q1, d1 := xalDecodeXao2(xalEncodeXao2(o1))
		if alTruthy(d1) {
			return alCat("name-escape XAO7 round trip: ", d1)
		} else {
			s1 := xalSerializeXao1(q1)
			if (stringFind(s1, "TEXT_DEF xfn:a\\sb\\tc\\nd\\r\\\\e", 0) < 0) {
				return "name-escape: serializer did not re-escape names"
			} else if (stringFind(s1, "EXPORT \\e xclo: ", 0) < 0) {
				return "name-escape: empty name not re-escaped"
			} else {
				o2, e2 := xalParseXao1(s1)
				if (alTruthy(e2) || (!(alEqual(alAt(o2, 7), defs)))) {
					return "name-escape: serialize/parse round trip differs"
				} else {
					_o3, e3 := xalParseXao1("XAO1 o_bad_\nTEXT_DEF xfn:a\\q 0\nEND\n")
					if (e3 == nil) {
						return "name-escape: malformed escape accepted"
					} else {
						return nil
					}
				}
			}
		}
	}
}

// Cache identity self-tests: SHA-256 keys, key sensitivity, old-format caches ignored, stale temp reaping
// Check that a string is a 64-character lowercase hexadecimal SHA-256 digest.
func xalStHexOkP(h string) bool {
	return ((alLen(h) == 64) && alEqual(h, stringDowncase(h)))
}

// Self-test verifying SHA-256 content keys, manifest key sensitivity, length-prefixed multi-hashing, scanner-version sig invalidation, and bumped cache filenames.
func xalStCacheChecks1() any {
	srcA := "(def f () 1)"
	ha := xalHash16(srcA)
	fa := []any{[]any{0, "m/a.aln", 12, 7, ha}}
	fb := []any{[]any{0, "m/a.aln", 12, 7, xalHash16("(def f () 2)")}}
	k1 := xalManifestKey("ck", fa)
	k2 := xalManifestKey("ck", fb)
	k3 := xalManifestKey("ck2", fa)
	eh := xalSigEntryHash(ha)
	sumCur := xalScanSummary(srcA, 12, 7, ha)
	sumStale := []any{
		12,
		7,
		ha,
		alAt(sumCur, 3),
		alAt(sumCur, 4),
		alAt(sumCur, 5),
		alAt(sumCur, 6),
		alAt(sumCur, 7),
		alAt(sumCur, 8),
		alAt(sumCur, 9),
		alAt(sumCur, 10),
	}
	bStale := xalEncSigEntries(
		[]any{"m/a.aln"},
		alPut(map[any]any{}, "m/a.aln", sumStale),
		[]any{bytesU32(1), "XSG8"},
	)
	mStale := xalDecSigEntries(bStale, 8, alLen(bStale), 1, map[any]any{})
	bCur := xalEncSigEntries(
		[]any{"m/a.aln"},
		alPut(map[any]any{}, "m/a.aln", sumCur),
		[]any{bytesU32(1), "XSG8"},
	)
	mCur := xalDecSigEntries(bCur, 8, alLen(bCur), 1, map[any]any{})
	pStale := xalPrepSources([]any{"m/a.aln"}, fa, mStale, nil, nil, map[any]any{}, nil)
	pCur := xalPrepSources([]any{"m/a.aln"}, fa, mCur, nil, nil, map[any]any{}, nil)
	if (!(alEqual(xalHash16("abc"), "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad") &&
		alEqual(xalSha256Hex(""), "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855") &&
		alEqual(xalHash8("abc"), "ba7816bf"))) {
		return "cache self-test: unexpected SHA-256 hex encoding"
	} else if (!(alTruthy(xalValidPlanPathP("/cache/object.xao2", "/cache")) &&
		alTruthy(xalValidPlanPathP("/cache/.object", "/cache/")) &&
		alTruthy(xalValidPlanPathP("nested/object.xao2", ".")) &&
		(!(alTruthy(xalValidPlanPathP("/cache2/object.xao2", "/cache")))) &&
		(!(alTruthy(xalValidPlanPathP("/cache/nested/object.xao2", "/cache")))) &&
		(!(alTruthy(xalValidPlanPathP("/cache/..", "/cache/")))) &&
		(!(alTruthy(xalValidPlanPathP("/cache/", "/cache")))) &&
		(!(alTruthy(xalValidPlanPathP("/object.xao2", ".")))) &&
		(!(alTruthy(xalValidPlanPathP("nested//object.xao2", ".")))) &&
		(!(alTruthy(xalValidPlanPathP("nested/", ".")))) &&
		(!(alTruthy(xalValidPlanPathP(alCat("object", bytesByte(0)), ".")))))) {
		return "cache self-test: plan path validation mismatch"
	} else if (!alTruthy(xalStHexOkP(k1))) {
		return "cache self-test: manifest key is not a 256-bit hex digest"
	} else if alEqual(k1, k2) {
		return "cache self-test: manifest key unchanged after a one-byte source change"
	} else if alEqual(k1, k3) {
		return "cache self-test: manifest key ignores the compiler key"
	} else if alEqual(xalHash16("(def f () 1)"), xalHash16("(def f () 2)")) {
		return "cache self-test: source hash ignores a one-byte change"
	} else if alEqual(xalHash16Multi([]any{"ab", "c"}), xalHash16Multi([]any{"a", "bc"})) {
		return "cache self-test: multi-key encoding is ambiguous"
	} else if ((!alTruthy(xalStHexOkP(eh))) || alEqual(eh, ha)) {
		return "cache self-test: sig entry hash did not mix scanner version"
	} else if ((!(alLen(alAt(pStale, 2)) == 0)) || (!(xalListLen(alAt(pStale, 3)) == 1))) {
		return "cache self-test: stale pre-versioning XSG8 entry was not invalidated"
	} else if ((!(alLen(alAt(pCur, 2)) == 1)) || (!(alAt(pCur, 3) == nil))) {
		return "cache self-test: current-version XSG8 entry did not hit"
	} else if alEqual(xalPlanFileName(), "_plan_v1.bin") {
		return "cache self-test: plan cache format not bumped"
	} else if alEqual(xalSigFileName(), "_sigs_v5.bin") {
		return "cache self-test: sig cache format not bumped"
	} else {
		return nil
	}
}

// Self-test verifying private cache dir validation, stale .tmp_ reaping, legacy-format cleanup, and preservation of user files.
// !caps: (!fs !exec !try)
func xalStCacheDirChecks(td string) any {
	oldT := xalPathJoin(td, ".tmp_mall_123.aln")
	newT := xalPathJoin(td, ".tmp_mall_456.aln")
	keep := xalPathJoin(td, "keep_x.xao2")
	oldp := xalPathJoin(td, "_plan_v1.bin")
	olds := xalPathJoin(td, "_sigs_v5.bin")
	oldo := xalPathJoin(td, "mod_0123456789abcdef.xao2")
	newo := xalPathJoin(td, alCat("mod_", xalHash16("k"), ".xao2"))
	w6 := xaTry(
		func() any {
			return bytesWriteFile("x", oldo, 384)
		},
	)
	look := xalPathJoin(td, "notes_0123456789abcdef.xao2")
	look2 := xalPathJoin(td, "_sigs_v3.bin")
	orph := xalPathJoin(td, "xif_0123456789abcdef.xif.mac")
	wl := xaTry(
		func() any {
			return bytesWriteFile("user", look, 384)
		},
	)
	wl2 := xaTry(
		func() any {
			return bytesWriteFile("user", look2, 384)
		},
	)
	wm := xaTry(
		func() any {
			return bytesWriteFile("m", orph, 384)
		},
	)
	wm1 := xaTry(
		func() any {
			return bytesWriteFile("m", alCat(oldp, ".mac"), 384)
		},
	)
	wm2 := xaTry(
		func() any {
			return bytesWriteFile("m", alCat(olds, ".mac"), 384)
		},
	)
	wm3 := xaTry(
		func() any {
			return bytesWriteFile("m", alCat(oldo, ".mac"), 384)
		},
	)
	w7 := xaTry(
		func() any {
			return bytesWriteFile("x", newo, 384)
		},
	)
	mk := xalPathJoin(td, ".alien-cache-marker")
	w8 := xaTry(
		func() any {
			return bytesWriteFile("marker", mk, 384)
		},
	)
	w1 := xaTry(
		func() any {
			return bytesWriteFile("x", oldT, 384)
		},
	)
	w2 := xaTry(
		func() any {
			return bytesWriteFile("x", newT, 384)
		},
	)
	w3 := xaTry(
		func() any {
			return bytesWriteFile("x", keep, 384)
		},
	)
	w4 := xaTry(
		func() any {
			return bytesWriteFile("XPL1garbage-garbage-garbage-garbage", oldp, 384)
		},
	)
	w5 := xaTry(
		func() any {
			return bytesWriteFile("XSG6garbage", olds, 384)
		},
	)
	_t := sysExec([]any{"/usr/bin/touch", "-d", "3 hours ago", oldT, keep}, "")
	if (!(alEq(alAt(w1, 0), alSym("ok")) &&
		alEq(alAt(w2, 0), alSym("ok")) &&
		alEq(alAt(w3, 0), alSym("ok")) &&
		alEq(alAt(w4, 0), alSym("ok")) &&
		alEq(alAt(w5, 0), alSym("ok")) &&
		alEq(alAt(w6, 0), alSym("ok")) &&
		alEq(alAt(w7, 0), alSym("ok")) &&
		alEq(alAt(w8, 0), alSym("ok")) &&
		alEq(alAt(wl, 0), alSym("ok")) &&
		alEq(alAt(wl2, 0), alSym("ok")) &&
		alEq(alAt(wm, 0), alSym("ok")) &&
		alEq(alAt(wm1, 0), alSym("ok")) &&
		alEq(alAt(wm2, 0), alSym("ok")) &&
		alEq(alAt(wm3, 0), alSym("ok")))) {
		return "cache self-test: cannot create fixtures"
	} else if (xalPrepareCacheDir(td) == nil) {
		return "cache self-test: private cache dir rejected"
	} else if alTruthy(sysStat(oldT)) {
		return "cache self-test: stale .tmp_ file was not reaped"
	} else if (sysStat(newT) == nil) {
		return "cache self-test: fresh .tmp_ file was reaped"
	} else if (sysStat(keep) == nil) {
		return "cache self-test: non-temp cache file was reaped"
	} else if alTruthy(sysStat(oldp)) {
		return "cache self-test: old-format plan file was not removed"
	} else if alTruthy(sysStat(olds)) {
		return "cache self-test: old-format sig file was not removed"
	} else if alTruthy(sysStat(oldo)) {
		return "cache self-test: old-format 16-hex object was not removed"
	} else if alTruthy(sysStat(alCat(oldp, ".mac"))) {
		return "cache self-test: old-format plan sidecar was left behind"
	} else if alTruthy(sysStat(alCat(olds, ".mac"))) {
		return "cache self-test: old-format sig sidecar was left behind"
	} else if alTruthy(sysStat(alCat(oldo, ".mac"))) {
		return "cache self-test: old-format object sidecar was left behind"
	} else if alTruthy(sysStat(orph)) {
		return "cache self-test: orphan old-format sidecar was not removed"
	} else if (sysStat(look) == nil) {
		return "cache self-test: look-alike user .xao2 without sidecar was deleted"
	} else if (sysStat(look2) == nil) {
		return "cache self-test: look-alike user _sigs_v3.bin without sidecar was deleted"
	} else if (sysStat(newo) == nil) {
		return "cache self-test: current-format 64-hex object was removed"
	} else if (sysStat(mk) == nil) {
		return "cache self-test: Makefile .alien-cache-marker was removed"
	} else {
		key := "0123456789abcdef0123456789abcdef0123456789abcdef"
		sg := xaTry(
			func() any {
				return xalLoadSigCache(key, xalPathJoin(td, xalSigFileName()))
			},
		)
		pl := xaTry(
			func() any {
				return xalTryLoadPlan(key, xalPathJoin(td, xalPlanFileName()), xalHash16("m"), td)
			},
		)
		if (!(alEq(alAt(sg, 0), alSym("ok")) && (xalListLen(mapKeys(alAt(sg, 1))) == 0))) {
			return "cache self-test: old-format sig cache was not ignored"
		} else if (!(alEq(alAt(pl, 0), alSym("ok")))) {
			return "cache self-test: old-format plan cache was not ignored"
		} else {
			return nil
		}
	}
}

// A refused (group-writable or symlinked/traversal) cache dir must be left untouched: no reaping or subdir creation.
// !caps: (!io !fs !exec !try)
func xalStRefusedDirCheck(td string) any {
	bad := xalPathJoin(td, "refused")
	t1 := xalPathJoin(bad, ".tmp_old_1.aln")
	o1 := xalPathJoin(bad, "_plan_v1.bin")
	victim := xalPathJoin(td, "refused_sym_victim")
	exsub := xalPathJoin(victim, "existing_sub")
	reald := xalPathJoin(td, "refused_real_dir")
	symc := xalPathJoin(td, "refused_sym_cache")
	dang := xalPathJoin(td, "refused_dang_sym")
	_m := sysExec([]any{"/bin/mkdir", "-m", "770", bad}, "")
	_mv := sysExec([]any{"/bin/mkdir", "-m", "700", victim}, "")
	_me := sysExec([]any{"/bin/mkdir", "-m", "700", exsub}, "")
	_mr := sysExec([]any{"/bin/mkdir", "-m", "700", reald}, "")
	_ln := sysExec([]any{"/bin/ln", "-s", "--", victim, symc}, "")
	_lnd := sysExec([]any{"/bin/ln", "-s", "--", xalPathJoin(victim, "nonexistent"), dang}, "")
	w1 := xaTry(
		func() any {
			return bytesWriteFile("x", t1, 384)
		},
	)
	w2 := xaTry(
		func() any {
			return bytesWriteFile("x", o1, 384)
		},
	)
	_t := sysExec([]any{"/usr/bin/touch", "-d", "3 hours ago", t1}, "")
	_c := sysExec([]any{"/bin/chmod", "770", bad}, "")
	exe := alHead(sysArgv())
	comp := xalPathJoin(td, "refused_sym_fake_comp")
	src := xalPathJoin(td, "refused_sym_u.aln")
	man := xalPathJoin(td, "refused_sym_m.manifest")
	wc := xaTry(
		func() any {
			return bytesWriteFile("fake", comp, 448)
		},
	)
	ws := xaTry(
		func() any {
			return bytesWriteFile("(def main () 0)\n", src, 384)
		},
	)
	wm := xaTry(
		func() any {
			return bytesWriteFile(alCat(src, "\n"), man, 384)
		},
	)
	outEx := xalPathJoin(td, "refused_sym_out.elf")
	rCwd := sysExec(
		[]any{
			"/bin/sh",
			"-c",
			"CDPATH=; cd -- \"$1\" && shift && exec -- \"$@\"",
			"_",
			symc,
			exe,
			"--manifest",
			man,
			"--out-elf",
			outEx,
			"--compiler",
			comp,
			"--cache-dir",
			"rel_sub",
		},
		"",
	)
	rCwdEx := sysExec(
		[]any{
			"/bin/sh",
			"-c",
			"CDPATH=; cd -- \"$1\" && shift && exec -- \"$@\"",
			"_",
			symc,
			exe,
			"--manifest",
			man,
			"--out-elf",
			outEx,
			"--compiler",
			comp,
			"--cache-dir",
			"existing_sub",
		},
		"",
	)
	pfSym := func() any {
		st, _d, _k, _s, _si := xalPreflightBuild(xalPathJoin(symc, "existing_sub"), outEx)
		return st
	}()
	pfDot := func() any {
		st, _d, _k, _s, _si := xalPreflightBuild(xalPathJoin(td, "refused_real_dir/../refused_sym_cache/existing_sub"), outEx)
		return st
	}()
	if (!(alEq(alAt(w1, 0), alSym("ok")) &&
		alEq(alAt(w2, 0), alSym("ok")) &&
		alEq(alAt(wc, 0), alSym("ok")) &&
		alEq(alAt(ws, 0), alSym("ok")) &&
		alEq(alAt(wm, 0), alSym("ok")))) {
		return "refused-dir self-test: cannot create fixtures"
	} else if alTruthy(xalPrepareCacheDir(bad)) {
		return "refused-dir self-test: group-writable cache dir was accepted"
	} else if (sysStat(t1) == nil) {
		return "refused-dir self-test: stale .tmp_ file deleted in a refused dir"
	} else if (sysStat(o1) == nil) {
		return "refused-dir self-test: old-format file deleted in a refused dir"
	} else if alTruthy(xalPrepareCacheDir(symc)) {
		return "refused-dir self-test: direct symlink cache dir was accepted"
	} else if alTruthy(xalPrepareCacheDir(xalPathJoin(symc, "sub"))) {
		return "refused-dir self-test: child of symlink cache dir was accepted"
	} else if alTruthy(xalPrepareCacheDir(xalPathJoin(td, "refused_ghost/../refused_sym_cache/sub"))) {
		return "refused-dir self-test: ghost/../sym_cache/sub traversal was accepted"
	} else if alTruthy(xalPrepareCacheDir(xalPathJoin(td, "refused_ghost/../refused_sym_cache/.."))) {
		return "refused-dir self-test: ghost/../sym_cache/.. traversal was accepted"
	} else if alTruthy(xalPrepareCacheDir(xalPathJoin(td, "refused_ghost/../refused_dang_sym/.."))) {
		return "refused-dir self-test: ghost/../dang_sym/.. dangling symlink traversal was accepted"
	} else if alTruthy(xalPrepareCacheDir(xalPathJoin(td, "refused_ghost/../refused_dang_sym/../sub"))) {
		return "refused-dir self-test: ghost/../dang_sym/../sub dangling symlink traversal was accepted"
	} else if (!(alEq(pfSym, alSym("bad-cache")))) {
		return "refused-dir self-test: xal-preflight-build accepted existing 0700 dir under symlink parent"
	} else if (!(alEq(pfDot, alSym("bad-cache")))) {
		return "refused-dir self-test: xal-preflight-build accepted real_dir/../sym_cache/existing_sub"
	} else if (alHead(rCwd) == 0) {
		return "refused-dir self-test: relative --cache-dir in symlinked CWD was accepted"
	} else if (alHead(rCwdEx) == 0) {
		return "refused-dir self-test: relative existing --cache-dir in symlinked CWD was accepted"
	} else if alTruthy(sysStat(xalPathJoin(victim, "sub"))) {
		return "refused-dir self-test: sub dir created inside symlink target"
	} else if alTruthy(sysStat(xalPathJoin(victim, "rel_sub"))) {
		return "refused-dir self-test: rel_sub created inside symlink target via CWD"
	} else {
		return nil
	}
}

// Self-test assertion requiring xal-output-cache-alias to reject an aliased output path with the expected diagnostic.
// !caps: (!fs-ro !exec !try)
func xalStAliasExpectHit(label string, out string, cdir any, kfile any, pfile any, sdir any, wantSub string) any {
	hit, err := xalOutputCacheAlias(out, cdir, kfile, pfile, sdir)
	if alTruthy(err) {
		return alCat("cache-alias self-test (", label, "): unexpected check error: ", err)
	} else if (hit == nil) {
		return alCat("cache-alias self-test (", label, "): aliased output was accepted: ", out)
	} else if (stringFind(hit, wantSub, 0) < 0) {
		return alCat("cache-alias self-test (", label, "): expected '", wantSub, "' in: ", hit)
	} else {
		return nil
	}
}

// Self-test assertion requiring xal-output-cache-alias to accept a valid non-aliasing output path.
// !caps: (!fs-ro !exec !try)
func xalStAliasExpectOk(label string, out string, cdir any, kfile any, pfile any, sdir any) any {
	hit, err := xalOutputCacheAlias(out, cdir, kfile, pfile, sdir)
	if alTruthy(err) {
		return alCat("cache-alias self-test (", label, "): unexpected check error: ", err)
	} else if alTruthy(hit) {
		return alCat("cache-alias self-test (", label, "): valid output rejected: ", hit)
	} else {
		return nil
	}
}

// End-to-end CLI self-test asserting that alien-link rejects an aliased --out-elf before writing or staging.
// !caps: !exec
func xalStCliAliasReject(label string, exe string, kf any, man string, comp string, cdir string, out string, wantSub string) any {
	cmd := func() any {
		if alTruthy(kf) {
			return []any{
				"/usr/bin/env",
				alCat("ALIEN_XAO_KEY_FILE=", kf),
				exe,
				"--manifest",
				man,
				"--out-elf",
				out,
				"--compiler",
				comp,
				"--cache-dir",
				cdir,
			}
		} else {
			return []any{exe, "--manifest", man, "--out-elf", out, "--compiler", comp, "--cache-dir", cdir}
		}
	}()
	r := sysExec(cmd, "")
	comb := alCat(alHead(alTail(r)), nth(2, r))
	if (alHead(r) == 0) {
		return alCat("cache-alias CLI (", label, "): accepted aliased --out-elf ", out)
	} else if (stringFind(comb, wantSub, 0) < 0) {
		return alCat("cache-alias CLI (", label, "): expected '", wantSub, "', got: ", xalTailStr(comb, 200))
	} else {
		return nil
	}
}

// Comprehensive self-test covering cache-dir, key-file, plan-file, staging-dir, symlink, and input aliasing guards.
// !caps: (!io !fs !exec !actors !try)
func xalStCacheAliasChecks(td string) any {
	exe := alHead(sysArgv())
	cdir := xalPathJoin(td, "acache")
	cdir2 := xalPathJoin(td, "acache2")
	cdirSym := xalPathJoin(td, "acache_sym")
	kdir := xalPathJoin(td, "akeys")
	kfile := xalPathJoin(kdir, "cache.key")
	sdir := xalPathJoin(td, ".alien-xao.fake")
	fhome := xalPathJoin(td, "fhome")
	defkey := xalPathJoin(fhome, ".config/alien/xao-cache.key")
	comp := xalPathJoin(td, "fake_comp")
	src := xalPathJoin(td, "u.aln")
	man := xalPathJoin(td, "m.manifest")
	plan := xalPathJoin(cdir, xalPlanFileName())
	symCdir := xalPathJoin(td, "sym_cache")
	symPlan := xalPathJoin(td, "sym_plan")
	symNew := xalPathJoin(td, "sym_new")
	symKey := xalPathJoin(td, "sym_key")
	symIn := xalPathJoin(td, "sym_in")
	symDangIn := xalPathJoin(td, "sym_dang_in")
	symDir := xalPathJoin(td, "sym_dir")
	outInCache := xalPathJoin(cdirSym, "out_link")
	setup := sysExec(
		[]any{
			"/bin/sh",
			"-c",
			alCat("set -eu; umask 077; ", "mkdir -m 700 -- \"$1\" \"$2\" \"$3\" \"$4\" \"$5\" \"$6\"; ", "printf '0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef' > \"$7\"; chmod 600 -- \"$7\"; ", "ln -s -- \"$1\" \"$8\"; ", "ln -s -- \"$1/_plan_v2.bin\" \"$9\"; ", "ln -s -- \"$1/nonexistent.xao2\" \"${10}\"; ", "ln -s -- \"$7\" \"${11}\"; ", "ln -s -- \"${12}\" \"${13}\"; ", "ln -s -- \"${14}/not_yet.aln\" \"${15}\"; ", "ln -s -- \"${14}\" \"${16}\"; ", "ln -s -- \"${14}/safe_out\" \"${17}\""),
			"_",
			cdir,
			cdir2,
			cdirSym,
			kdir,
			sdir,
			fhome,
			kfile,
			symCdir,
			symPlan,
			symNew,
			symKey,
			src,
			symIn,
			td,
			symDangIn,
			symDir,
			outInCache,
		},
		"",
	)
	wc := xaTry(
		func() any {
			return bytesWriteFile("fake-compiler-bytes", comp, 448)
		},
	)
	ws := xaTry(
		func() any {
			return bytesWriteFile("(def xa-cli-main () 0)\n", src, 384)
		},
	)
	wm := xaTry(
		func() any {
			return bytesWriteFile(alCat(src, "\n"), man, 384)
		},
	)
	if (!((alHead(setup) == 0) &&
		alEq(alAt(wc, 0), alSym("ok")) &&
		alEq(alAt(ws, 0), alSym("ok")) &&
		alEq(alAt(wm, 0), alSym("ok")))) {
		return "cache-alias self-test: cannot create fixtures"
	} else {
		return alOr(
			xalStAliasExpectHit("cache-dir", cdir, cdir, kfile, plan, sdir, "cache directory"),
			func() any {
				return alOr(
					xalStAliasExpectHit(
						"cache-dir-slash",
						alCat(cdir, "/"),
						cdir,
						kfile,
						plan,
						sdir,
						"cache directory",
					),
					func() any {
						return alOr(
							xalStAliasExpectHit(
								"cache-dir-dot",
								xalPathJoin(cdir, "."),
								cdir,
								kfile,
								plan,
								sdir,
								"cache directory",
							),
							func() any {
								return alOr(
									xalStAliasExpectHit(
										"cache-dir-dotdot",
										xalPathJoin(cdir, ".."),
										cdir,
										kfile,
										plan,
										sdir,
										"cache directory",
									),
									func() any {
										return alOr(
											xalStAliasExpectHit(
												"cache-dir-sub-dotdot2",
												xalPathJoin(cdir, "sub/../.."),
												cdir,
												kfile,
												plan,
												sdir,
												"cache directory",
											),
											func() any {
												return alOr(
													xalStAliasExpectHit("cache-dir-sym", symCdir, cdir, kfile, plan, sdir, "cache directory"),
													func() any {
														return alOr(
															xalStAliasExpectHit("key-file", kfile, cdir, kfile, plan, sdir, "cache key file"),
															func() any {
																return alOr(
																	xalStAliasExpectHit("key-sym", symKey, cdir, kfile, plan, sdir, "cache key file"),
																	func() any {
																		return alOr(
																			xalStAliasExpectHit("plan-missing", plan, cdir, kfile, plan, sdir, "plan file"),
																			func() any {
																				return alOr(
																					xalStAliasExpectHit("plan-dangling-sym", symPlan, cdir, kfile, plan, sdir, "plan file"),
																					func() any {
																						return alOr(
																							xalStAliasExpectHit(
																								"cache-new-file",
																								xalPathJoin(cdir, "new.elf"),
																								cdir,
																								kfile,
																								plan,
																								sdir,
																								"cache directory",
																							),
																							func() any {
																								return alOr(
																									xalStAliasExpectHit(
																										"cache-new-sub",
																										xalPathJoin(cdir, "sub/new.elf"),
																										cdir,
																										kfile,
																										plan,
																										sdir,
																										"cache directory",
																									),
																									func() any {
																										return alOr(
																											xalStAliasExpectHit(
																												"cache-sym-new",
																												xalPathJoin(symCdir, "new.elf"),
																												cdir,
																												kfile,
																												plan,
																												sdir,
																												"cache directory",
																											),
																											func() any {
																												return alOr(
																													xalStAliasExpectHit("cache-dangling-sym", symNew, cdir, kfile, plan, sdir, "cache directory"),
																													func() any {
																														return alOr(
																															xalStAliasExpectHit(
																																"cache-sym-pointing-out",
																																outInCache,
																																cdirSym,
																																kfile,
																																"",
																																sdir,
																																"cache directory",
																															),
																															func() any {
																																return alOr(
																																	xalStAliasExpectHit(
																																		"cache-sym-pointing-out-slash",
																																		alCat(outInCache, "/"),
																																		cdirSym,
																																		kfile,
																																		"",
																																		sdir,
																																		"cache directory",
																																	),
																																	func() any {
																																		return alOr(
																																			xalStAliasExpectHit("stage-dir", sdir, cdir, kfile, plan, sdir, "staging directory"),
																																			func() any {
																																				return alOr(
																																					xalStAliasExpectHit(
																																						"stage-file",
																																						xalPathJoin(sdir, "compiler"),
																																						cdir,
																																						kfile,
																																						plan,
																																						sdir,
																																						"staging directory",
																																					),
																																					func() any {
																																						return alOr(
																																							xalStAliasExpectHit(
																																								"stage-new",
																																								xalPathJoin(sdir, "new.elf"),
																																								cdir,
																																								kfile,
																																								plan,
																																								sdir,
																																								"staging directory",
																																							),
																																							func() any {
																																								return alOr(
																																									xalStAliasExpectOk("normal-new", xalPathJoin(td, "normal.elf"), cdir, kfile, plan, sdir),
																																									func() any {
																																										return alOr(
																																											xalStAliasExpectOk("sibling-prefix", xalPathJoin(cdir2, "sibling.elf"), cdir, kfile, plan, sdir),
																																											func() any {
																																												return alOr(
																																													xalStAliasExpectOk(
																																														"new-parent-dir",
																																														xalPathJoin(td, "fresh_out/normal.elf"),
																																														cdir,
																																														kfile,
																																														plan,
																																														sdir,
																																													),
																																													func() any {
																																														return alOr(
																																															xalBinds(
																																																(a1(e1)(xalOutputInputAlias(symIn, []any{comp, man, src})))(
																																																	a2(e2)(xalOutputInputAlias(symDangIn, []any{xalPathJoin(td, "not_yet.aln")})),
																																																	a3(e3)(xalOutputInputAlias(xalPathJoin(symDir, "u.aln"), []any{comp, man, src})),
																																																	a4(e4)(xalOutputInputAlias(xalPathJoin(td, "brand_new.elf"), []any{comp, man, src})),
																																																),
																																																func() any {
																																																	if (alTruthy(e1) || (!(alEqual(a1, src)))) {
																																																		return "cache-alias self-test: symlink to input was not caught"
																																																	} else if (alTruthy(e2) || (a2 == nil)) {
																																																		return "cache-alias self-test: dangling symlink to non-existent input was not caught"
																																																	} else if (alTruthy(e3) || (!(alEqual(a3, src)))) {
																																																		return "cache-alias self-test: symlinked-dir path to input was not caught"
																																																	} else if (alTruthy(e4) || alTruthy(a4)) {
																																																		return "cache-alias self-test: non-existent non-aliasing output falsely flagged"
																																																	} else {
																																																		return nil
																																																	}
																																																}(),
																																															),
																																															func() any {
																																																return alOr(
																																																	func() any {
																																																		lfPath := xalPathJoin(td, "line\nbreak.aln")
																																																		alias, err := xalOutputInputAlias(lfPath, []any{comp, lfPath, src})
																																																		if (alTruthy(err) || (!(alEqual(alias, lfPath)))) {
																																																			return "cache-alias self-test: input with a newline was not caught"
																																																		} else {
																																																			return nil
																																																		}
																																																	}(),
																																																	func() any {
																																																		return alOr(
																																																			func() any {
																																																				fakeComp := []any{comp, "ck", comp, "0123456789abcdef0123456789abcdef", "x86_64-linux", kfile, sdir}
																																																				if alTruthy(xalStLacksP(
																																																					xalErrOf(xalBuildManifestPrivate(man, plan, fakeComp, cdir, alCons(1, 65536))),
																																																					"plan file",
																																																				)) {
																																																					return "cache-alias private: plan file not rejected"
																																																				} else if alTruthy(xalStLacksP(
																																																					xalErrOf(xalBuildManifestPrivate(man, symPlan, fakeComp, cdir, alCons(1, 65536))),
																																																					"plan file",
																																																				)) {
																																																					return "cache-alias private: dangling plan symlink not rejected"
																																																				} else if alTruthy(xalStLacksP(
																																																					xalErrOf(xalBuildManifestPrivate(man, kfile, fakeComp, cdir, alCons(1, 65536))),
																																																					"key file",
																																																				)) {
																																																					return "cache-alias private: key file not rejected"
																																																				} else if alTruthy(xalStLacksP(
																																																					xalErrOf(xalBuildManifestPrivate(man, xalPathJoin(sdir, "new.elf"), fakeComp, cdir, alCons(1, 65536))),
																																																					"staging directory",
																																																				)) {
																																																					return "cache-alias private: staging path not rejected"
																																																				} else {
																																																					return nil
																																																				}
																																																			}(),
																																																			func() any {
																																																				return alOr(
																																																					xalStCliAliasReject("cli-cdir", exe, kfile, man, comp, cdir, cdir, "XAO output aliases"),
																																																					func() any {
																																																						return alOr(
																																																							xalStCliAliasReject("cli-key", exe, kfile, man, comp, cdir, kfile, "cache key file"),
																																																							func() any {
																																																								return alOr(
																																																									xalStCliAliasReject("cli-sym-key", exe, kfile, man, comp, cdir, symKey, "cache key file"),
																																																									func() any {
																																																										return alOr(
																																																											xalStCliAliasReject("cli-plan", exe, kfile, man, comp, cdir, plan, "plan file"),
																																																											func() any {
																																																												return alOr(
																																																													xalStCliAliasReject("cli-sym-plan", exe, kfile, man, comp, cdir, symPlan, "plan file"),
																																																													func() any {
																																																														return alOr(
																																																															xalStCliAliasReject("cli-sym-new", exe, kfile, man, comp, cdir, symNew, "cache directory"),
																																																															func() any {
																																																																return alOr(
																																																																	xalStCliAliasReject(
																																																																		"cli-sub-in-cache",
																																																																		exe,
																																																																		kfile,
																																																																		man,
																																																																		comp,
																																																																		cdir,
																																																																		xalPathJoin(cdir, "sub/evil"),
																																																																		"cache directory",
																																																																	),
																																																																	func() any {
																																																																		return alOr(
																																																																			func() any { if alTruthy(sysStat(xalPathJoin(cdir, "sub"))) { return "cache-alias CLI: staging created subdirectory inside cache-dir before rejecting --out-elf" }; return nil }(),
																																																																			func() any {
																																																																				return func() any {
																																																																					rd := sysExec(
																																																																						[]any{
																																																																							"/usr/bin/env",
																																																																							"-u",
																																																																							"ALIEN_XAO_KEY_FILE",
																																																																							"-u",
																																																																							"XDG_CONFIG_HOME",
																																																																							alCat("HOME=", fhome),
																																																																							exe,
																																																																							"--manifest",
																																																																							man,
																																																																							"--out-elf",
																																																																							defkey,
																																																																							"--compiler",
																																																																							comp,
																																																																							"--cache-dir",
																																																																							cdir,
																																																																						},
																																																																						"",
																																																																					)
																																																																					comb := alCat(alHead(alTail(rd)), nth(2, rd))
																																																																					if (alHead(rd) == 0) {
																																																																						return "cache-alias CLI (default-key): accepted default key file as --out-elf"
																																																																					} else if (stringFind(comb, "cache key file", 0) < 0) {
																																																																						return alCat("cache-alias CLI (default-key): expected 'cache key file', got: ", xalTailStr(comb, 200))
																																																																					} else if (!(alEqual(readFile(kfile), "0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef"))) {
																																																																						return "cache-alias CLI: key file content was modified"
																																																																					} else {
																																																																						return nil
																																																																					}
																																																																				}()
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
							},
						)
					},
				)
			},
		)
	}
}

// Create n regular cache-entry fixtures `e<k>.bin` (mode 0600) in dir.
// !caps: (!fs !try)
func xalStMkEntries(dir string, k int64, n int64) any {
	if (k > n) {
		return true
	} else {
		w := xaTry(
			func() any {
				return bytesWriteFile("x", xalPathJoin(dir, alCat("e", alStr(k), ".bin")), 384)
			},
		)
		if alEq(alAt(w, 0), alSym("ok")) {
			return xalStMkEntries(dir, alWrap((k + 1)), n)
		} else {
			return nil
		}
	}
}

// The single-pass cache-entry check (stat lines split once instead of popped one by one) must still vet every entry:
// a private dir of 150 files passes, and one group-writable or hard-linked entry near the end fails it.
// !caps: (!fs !exec !try)
func xalStCacheEntryChecks(td string) any {
	dir := xalPathJoin(td, "entries")
	_mk := sysMkdir(dir)
	_ch := sysExec([]any{"/bin/chmod", "700", dir}, "")
	ok := xalStMkEntries(dir, 1, 150)
	e149 := xalPathJoin(dir, "e149.bin")
	if (!alTruthy(ok)) {
		return "cache entry self-test: cannot create fixtures"
	} else if (xalPrepareCacheDir(dir) == nil) {
		return "cache entry self-test: 150 private entries rejected"
	} else {
		_g := sysExec([]any{"/bin/chmod", "660", e149}, "")
		rGw := xalPrepareCacheDir(dir)
		_r := sysExec([]any{"/bin/chmod", "600", e149}, "")
		_l := sysExec([]any{"/bin/ln", "--", e149, xalPathJoin(dir, "zz-hard.bin")}, "")
		rHl := xalPrepareCacheDir(dir)
		if (!(rGw == nil)) {
			return "cache entry self-test: group-writable entry accepted"
		} else if (!(rHl == nil)) {
			return "cache entry self-test: hard-linked entry accepted"
		} else {
			return nil
		}
	}
}

// Verify an authenticated _plan_v2.bin saved under another cache directory (e.g. after moving a cache dir) misses cleanly
// instead of raising an uncaught LispError, while keeping its foreign path untouched.
// !caps: (!io !fs !try)
func xalStMovedPlanCheck(td string) any {
	d1 := xalPathJoin(td, "plan_src")
	d2 := xalPathJoin(td, "plan_dst")
	key := "0123456789abcdef0123456789abcdef0123456789abcdef"
	mkey := xalHash16("moved-plan-manifest")
	obj1 := xalPathJoin(d1, alCat("u_", xalHash16("u"), ".xao2"))
	pl2 := xalPathJoin(d2, xalPlanFileName())
	sysMkdir(d1)
	sysMkdir(d2)
	xalAtomicWriteAuth(key, "stub", obj1, 384, "obj")
	xalSavePlan(key, pl2, mkey, true, []any{obj1})
	r := xaTry(
		func() any {
			return xalTryLoadPlan(key, pl2, mkey, d2)
		},
	)
	if (!(alEq(alAt(r, 0), alSym("ok")))) {
		return alCat("moved-plan self-test: raised error instead of cache miss: ", alStr(alAt(r, 1)))
	} else if (!(alAt(r, 1) == nil)) {
		return "moved-plan self-test: accepted plan referencing a foreign cache directory"
	} else {
		return nil
	}
}

// Return a fake compiler script that exits 0 after writing malformed XAO7, XIF1, macro-expansion, or prelude output to --out.
func xalStBadCompScript() string {
	return alCat("#!/bin/sh\nout=; prev=\nfor a in \"$@\"; do [ \"$prev\" = --out ] && out=$a; prev=$a; done\n", "case \" $* \" in\n", "  *\" xa-xao-iface \"*) printf 'XIF1\\nZ bogus\\n' > \"$out\";;\n", "  *\" xa-xao-expand-unit\"*) printf '(def main () (* 2' > \"$out\";;\n", "  *\" xa-xao-macro-prelude-srcs \"*) printf '(defmacro m (x)' > \"$out\";;\n", "  *) printf XAO7 > \"$out\" && head -c 88 /dev/zero >> \"$out\";;\n", "esac\nexit 0\n")
}

// Test that path p and its HMAC sidecar are both absent (nothing was signed into the cache).
// !caps: !fs-ro
func xalStUnsignedP(p string) bool {
	return ((sysStat(p) == nil) && (sysStat(xalMacPath(p)) == nil))
}

// A compiler that exits 0 but emits malformed XAO7, XIF1, macro-expansion, or prelude output must fail the job
// without HMAC-signing it into the cache, where every later build would load it as a hit and fail.
// !caps: (!io !fs !exec !try)
func xalStCompilerOutputCheck(td string) any {
	comp := xalPathJoin(td, "bad_out_comp.sh")
	wc := xaTry(
		func() any {
			return bytesWriteFile(xalStBadCompScript(), comp, 448)
		},
	)
	key := "st-key"
	src := xalPathJoin(td, "bad_out_u.aln")
	srcTxt := "(def main () 0)\n"
	ws := xaTry(
		func() any {
			return bytesWriteFile(srcTxt, src, 384)
		},
	)
	obj := xalPathJoin(td, alCat("u_", xalHash16("bad-xao7"), ".xao2"))
	rx := xaTry(
		func() any {
			return xalCompileOneXaoNt(
				[]any{comp, "--call", "xa-compile-xao-air-x64"},
				obj,
				"bad (bad.aln)",
				td,
				"u0",
				key,
				"1",
			)
		},
	)
	xif := xalPathJoin(td, "xif_bad.xif")
	ri := xaTry(
		func() any {
			return xalExecIfaceJobNt(
				[]any{alSym("iface"), comp, src, nil, []any{td, 0, xalHash16(srcTxt), src}, xif, 0, key},
				"2",
			)
		},
	)
	pre := xalPathJoin(td, "xmp_bad.xmp")
	preTxt := "(defmacro twice (x) (list (quote *) 2 x))\n"
	wp := xalAtomicWriteAuth(key, preTxt, pre, 384, "xmp")
	ck := "st-comp-key"
	xme := xalPathJoin(td, "xme_bad.xme")
	rm := xaTry(
		func() any {
			return xalExecMexpJobNt(
				[]any{
					alSym("mexp"),
					comp,
					src,
					pre,
					[]any{
						td,
						0,
						xalHash16(srcTxt),
						xalSha256Hex(srcTxt),
						xalSha256MultiHex([]any{ck, "xmac2", preTxt}),
						ck,
					},
					xme,
					0,
					key,
				},
				"3",
			)
		},
	)
	rp := func() any {
		ptxt, perr := xalExtractMacroPrelude([]any{srcTxt}, comp, td, "4")
		return []any{ptxt, perr}
	}()
	if (!(alEq(alAt(wc, 0), alSym("ok")) && alEq(alAt(ws, 0), alSym("ok")) && alTruthy(wp))) {
		return "compiler-output self-test: cannot create fixtures"
	} else if (alEq(alAt(rx, 0), alSym("ok")) && (alAt(rx, 1) == nil)) {
		return "compiler-output self-test: malformed compiler XAO7 was accepted into the cache"
	} else if (alEq(alAt(rx, 0), alSym("err")) && (stringFind(alStr(alAt(rx, 1)), "Malformed XAO7", 0) < 0)) {
		return alCat("compiler-output self-test: unexpected XAO7 error: ", alStr(alAt(rx, 1)))
	} else if (!(alEq(alAt(ri, 0), alSym("ok")) &&
		stringp(alAt(ri, 1)) &&
		(stringFind(alAt(ri, 1), "malformed interface", 0) >= 0))) {
		return alCat("compiler-output self-test: malformed XIF1 interface was not rejected: ", alStr(alAt(ri, 1)))
	} else if (!(alEq(alAt(rm, 0), alSym("ok")) &&
		stringp(alAt(rm, 1)) &&
		(stringFind(alAt(rm, 1), "malformed macro expansion", 0) >= 0))) {
		return alCat("compiler-output self-test: truncated macro expansion was not rejected: ", alStr(alAt(rm, 1)))
	} else if (!((alAt(rp, 0) == nil) &&
		stringp(alAt(rp, 1)) &&
		(stringFind(alAt(rp, 1), "malformed manifest macro prelude", 0) >= 0))) {
		return "compiler-output self-test: truncated macro prelude was not rejected"
	} else if (!(alTruthy(xalStUnsignedP(obj)) &&
		alTruthy(xalStUnsignedP(xif)) &&
		alTruthy(xalStUnsignedP(xme)))) {
		return "compiler-output self-test: malformed compiler output left a signed cache artifact"
	} else {
		return nil
	}
}

// Orchestrate all cache identity, directory reaping, refused-dir, and output-aliasing self-tests in a temp directory.
// !caps: (!io !fs !exec !actors !try)
func xalStCacheChecks() any {
	return alOr(
		xalStCacheChecks1(),
		func() any {
			return func() any {
				td, tdErr := xalMktempDir("xa_xao_cachetest")
				if alTruthy(tdErr) {
					return tdErr
				} else {
					e2 := alOr(
						xalStCacheDirChecks(td),
						func() any {
							return alOr(
								xalStCacheEntryChecks(td),
								func() any {
									return alOr(
										xalStMovedPlanCheck(td),
										func() any {
											return alOr(
												xalStCompilerOutputCheck(td),
												func() any {
													return alOr(xalStRefusedDirCheck(td), func() any { return xalStCacheAliasChecks(td) })
												},
											)
										},
									)
								},
							)
						},
					)
					xalRmTempDir(td)
					return e2
				}
			}()
		},
	)
}

// Self-test verifying AArch64 XAO1/XAO7 round-trips, arch flag bit 4, and rejection of malformed/duplicate ARCH and OOB defs.
func xalStA64Xao6AndParse() any {
	rtTxt := bytesConcat(
		[]any{
			"XAO1 _runtime\nARCH aarch64\nINIT NONE\n",
			"TEXT_LEN 24\n",
			"TEXT_HEX 000000940000001401000090210000910000000000000000\n",
			"TEXT_DEF _start 0\n",
			"TEXT_REL_A64_CALL26 0 xa_init_program\n",
			"TEXT_REL_A64_JUMP26 4 obj2_fn\n",
			"TEXT_REL_A64_ADR21 8 rt_cval\n",
			"TEXT_REL_A64_ABS64 16 obj2_cval\n",
			"GDATA_LEN 0\nGDATA_HEX \n",
			"CDATA_LEN 8\nCDATA_HEX 7b00000000000000\n",
			"CDATA_DEF rt_cval 0\nEND\n",
		},
	)
	o1, e1 := xalParseXao1(rtTxt)
	if alTruthy(e1) {
		return alCat("a64 XAO1 parse failed: ", e1)
	} else {
		enc := xalEncodeXao2(o1)
		o2, e2 := xalDecodeXao2(enc)
		if alTruthy(e2) {
			return alCat("a64 XAO7 decode failed: ", e2)
		} else if ((xalReadU32At(enc, 4) & 16) == 0) {
			return "a64 XAO7 flags bit 4 (16) not set"
		} else if (!((alLen(o2) == 25) && alTruthy(alAt(o2, 22)))) {
			return "a64 XAO7 decode did not set slot 22 = t"
		} else {
			ser := xalSerializeXao1(o2)
			if (stringFind(ser, "ARCH aarch64\n", 0) < 0) {
				return "a64 XAO1 serializer missing ARCH aarch64"
			} else if ((stringFind(ser, "TEXT_REL_A64_CALL26 0 ", 0) < 0) ||
				(stringFind(ser, "TEXT_REL_A64_JUMP26 4 ", 0) < 0) ||
				(stringFind(ser, "TEXT_REL_A64_ADR21 8 ", 0) < 0) ||
				(stringFind(ser, "TEXT_REL_A64_ABS64 16 ", 0) < 0)) {
				return "a64 XAO1 serializer missing TEXT_REL_A64_* lines"
			} else if (xalErrOf(xalParseXao1("XAO1 o_bad_\nARCH sparc64\nTEXT_LEN 4\nTEXT_HEX 1f2003d5\nEND\n")) == nil) {
				return "unknown ARCH was not rejected"
			} else if (xalErrOf(xalParseXao1("XAO1 o_bad_\nARCH aarch64\nTEXT_LEN 4\nTEXT_HEX 1f2003d5\nTEXT_REL_A64_CALL26 2 foo\nEND\n")) == nil) {
				return "unaligned TEXT_REL_A64_CALL26 was not rejected"
			} else if (xalErrOf(xalParseXao1("XAO1 o_bad_\nARCH aarch64\nTEXT_LEN 3\nTEXT_HEX 010203\nEND\n")) == nil) {
				return "non-4B-aligned AArch64 .text was not rejected"
			} else if alTruthy(xalStLacksP(
				xalErrOf(xalParseXao1("XAO1 o_dup_\nARCH aarch64\nARCH aarch64\nTEXT_LEN 4\nTEXT_HEX 1f2003d5\nEND\n")),
				"Duplicate ARCH directive in XAO1",
			)) {
				return "duplicate ARCH directive was not rejected"
			} else if alTruthy(xalStLacksP(
				xalErrOf(xalParseXao1("XAO1 o_dup2_\nARCH aarch64\nARCH x86_64\nTEXT_LEN 4\nTEXT_HEX 1f2003d5\nEND\n")),
				"Duplicate ARCH directive in XAO1",
			)) {
				return "conflicting ARCH directive was not rejected"
			} else if (xalErrOf(xalParseXao1("XAO1 o_bad_\nINIT NONE\nTEXT_LEN 4\nTEXT_HEX c3909090\nTEXT_DEF o_bad_fn 10000\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 0\nCDATA_HEX \nEND\n")) == nil) {
				return "out-of-bounds private TEXT_DEF was not rejected"
			} else if (xalErrOf(xalParseXao1("XAO1 o_bad_\nINIT NONE\nTEXT_LEN 1\nTEXT_HEX c3\nGDATA_LEN 0\nGDATA_HEX \nGDATA_DEF o_bad_g 4096\nCDATA_LEN 0\nCDATA_HEX \nEND\n")) == nil) {
				return "out-of-bounds private GDATA_DEF was not rejected"
			} else if (xalErrOf(xalParseXao1("XAO1 o_bad_\nINIT NONE\nTEXT_LEN 1\nTEXT_HEX c3\nGDATA_LEN 0\nGDATA_HEX \nGDATA_DEF o_bad_g 0\nCDATA_LEN 0\nCDATA_HEX \nEND\n")) == nil) {
				return "zero-length section GDATA_DEF was not rejected"
			} else {
				return nil
			}
		}
	}
}

// Self-test linking synthetic AArch64 objects and asserting EM_AARCH64 headers, 64 KiB alignment, and exact CALL26/JUMP26/ADR21/ABS64 encodings.
// !caps: (!fs !exec !actors !try)
func xalStA64LinkAndRelocs() any {
	rtTxt := bytesConcat(
		[]any{
			"XAO1 _runtime\nARCH aarch64\nINIT NONE\n",
			"TEXT_LEN 24\n",
			"TEXT_HEX 000000940000001401000090210000910000000000000000\n",
			"TEXT_DEF _start 0\n",
			"TEXT_REL_A64_CALL26 0 xa_init_program\n",
			"TEXT_REL_A64_JUMP26 4 obj2_fn\n",
			"TEXT_REL_A64_ADR21 8 rt_cval\n",
			"TEXT_REL_A64_ABS64 16 obj2_cval\n",
			"GDATA_LEN 0\nGDATA_HEX \n",
			"CDATA_LEN 8\nCDATA_HEX 7b00000000000000\n",
			"CDATA_DEF rt_cval 0\nEND\n",
		},
	)
	o2Txt := bytesConcat(
		[]any{
			"XAO1 o_a64_\nARCH aarch64\nINIT init_a64\n",
			"TEXT_LEN 20\n",
			"TEXT_HEX c0035fd60200009042000091c0035fd61f2003d5\n",
			"TEXT_DEF init_a64 0\n",
			"TEXT_DEF obj2_fn 4\n",
			"TEXT_REL_A64_ADR21 4 o_a64_local_c\n",
			"GDATA_LEN 0\nGDATA_HEX \n",
			"CDATA_LEN 16\nCDATA_HEX 4d000000000000000000000000000000\n",
			"CDATA_DEF obj2_cval 0\n",
			"CDATA_DEF o_a64_local_c 8\n",
			"CDATA_REL64 8 obj2_fn\nEND\n",
		},
	)
	p1, e1 := xalParseXao1(rtTxt)
	p2, e2 := xalParseXao1(o2Txt)
	if (alTruthy(e1) || alTruthy(e2)) {
		return alCat("a64 link parse failed: ", alOr(e1, func() any { return e2 }))
	} else {
		q1, d1 := xalDecodeXao2(xalEncodeXao2(p1))
		q2, d2 := xalDecodeXao2(xalEncodeXao2(p2))
		if (alTruthy(d1) || alTruthy(d2)) {
			return alCat("a64 link XAO7 failed: ", alOr(d1, func() any { return d2 }))
		} else {
			td, tdErr := xalMktempDir("xa_a64_linktest")
			if alTruthy(tdErr) {
				return tdErr
			} else {
				elfPath := xalPathJoin(td, "a64_test.elf")
				_stats, lerr := xalLinkXaoObjects([]any{q1, q2}, elfPath, 65536, 2)
				if alTruthy(lerr) {
					xalRmTempDir(td)
					return alCat("a64 link failed: ", lerr)
				} else {
					elf := readFile(elfPath)
					xalRmTempDir(td)
					emach := (alShr(xalReadU32At(elf, 16), 16) & 65535)
					p1Align := xalReadU64At(elf, alWrap((64 + 48)))
					p2Off := xalReadU64At(elf, alWrap((120 + 8)))
					p2Va := xalReadU64At(elf, alWrap((120 + 16)))
					p2Align := xalReadU64At(elf, alWrap((120 + 48)))
					wBl := xalReadU32At(elf, 176)
					wB := xalReadU32At(elf, 180)
					wAdrp := xalReadU32At(elf, 184)
					wAdd := xalReadU32At(elf, 188)
					vAbs64 := xalReadU64At(elf, 192)
					wPad1 := xalReadU32At(elf, 200)
					wLocAdrp := xalReadU32At(elf, 212)
					wLocAdd := xalReadU32At(elf, 216)
					wPad2 := xalReadU32At(elf, 228)
					wInit0 := xalReadU32At(elf, 240)
					wInit1 := xalReadU32At(elf, 244)
					wInit2 := xalReadU32At(elf, 248)
					wInit3 := xalReadU32At(elf, 252)
					wInitBl := xalReadU32At(elf, 256)
					wInit4 := xalReadU32At(elf, 260)
					wInit5 := xalReadU32At(elf, 264)
					wInit6 := xalReadU32At(elf, 268)
					vCrel64 := xalReadU64At(elf, 65552)
					if (!(emach == 183)) {
						return alCat("a64 ELF64 e_machine expected 183, got ", alStr(emach))
					} else if (!((p1Align == 65536) && (p2Align == 65536) && (p2Off == 65536) && (p2Va == 4259840))) {
						return "a64 ELF64 64KiB p_align/dataoff mismatch"
					} else if (!((wPad1 == 3573751839) && (wPad2 == 3573751839))) {
						return "a64 inter-object NOP padding mismatch"
					} else if (!(wBl == 2483027984)) {
						return alCat("a64 CALL26 mismatch: ", alStr(wBl))
					} else if (!(wB == 335544328)) {
						return alCat("a64 JUMP26 mismatch: ", alStr(wB))
					} else if (!((wAdrp == 2415919233) && (wAdd == 2432696353))) {
						return "a64 external ADR21 mismatch"
					} else if (!(vAbs64 == 4259848)) {
						return alCat("a64 ABS64 mismatch: ", alStr(vAbs64))
					} else if (!((wLocAdrp == 2415919234) && (wLocAdd == 2432712770))) {
						return "a64 local ADR21 mismatch"
					} else if (!((wInit0 == 2847898621) &&
						(wInit1 == 2432697341) &&
						(wInit2 == 3506455551) &&
						(wInit3 == 2835382271) &&
						(wInitBl == 2550136820) &&
						(wInit4 == 2432697279) &&
						(wInit5 == 2831252477) &&
						(wInit6 == 3596551104))) {
						return "a64 xa_init_program stub mismatch"
					} else if (!(vCrel64 == 4194516)) {
						return "a64 CDATA_REL64 mismatch"
					} else {
						return nil
					}
				}
			}
		}
	}
}

// Self-test verifying mixed-arch link rejection, AArch64 x16 veneer deduplication/encoding, and x86-64/aarch64 cache isolation.
// !caps: (!fs !exec !actors !try)
func xalStA64VeneerAndGuards() any {
	rtB := bytesConcat([]any{bytesU32(2483027968), bytesU32(335544320), bytesU32(2483027968), bytesU32(3596551104)})
	qRt := xalBuildObjArch(
		"_runtime",
		nil,
		true,
		rtB,
		[]any{alCons("_start", 0)},
		[]any{
			alCons(0, "target_far"),
			alCons((alWrap(alShl(1, 29)) | 4), "target_far"),
			alCons(8, "target_near"),
		},
		"",
		nil,
		"",
		nil,
		"",
		nil,
		nil,
		nil,
		true,
	)
	o2B := xalRepeatChunk(bytesU32(3596551104), 20, nil)
	qO2 := xalBuildObjArch(
		"o_ven_",
		nil,
		nil,
		o2B,
		[]any{alCons("target_near", 0), alCons("target_far", 64)},
		nil,
		"",
		nil,
		"",
		nil,
		"",
		nil,
		nil,
		nil,
		true,
	)
	qX64 := xalBuildObj(
		"_runtime",
		nil,
		true,
		xalBytesOf([]any{195}),
		[]any{alCons("_start", 0)},
		nil,
		"",
		nil,
		"",
		nil,
		"",
		nil,
		nil,
		nil,
	)
	_ms, merr := xalLinkXaoObjects([]any{qX64, qO2}, "/dev/null", 0, 1)
	if (!(alEqual(merr, "Cannot link mixed x86-64 and aarch64 objects"))) {
		return alCat("a64 mixed-arch guard mismatch: ", alOr(merr, func() any { return "nil" }))
	} else {
		td, tdErr := xalMktempDir("xa_a64_veneer")
		if alTruthy(tdErr) {
			return tdErr
		} else {
			elfPath := xalPathJoin(td, "a64_ven.elf")
			_st, verr := xalLinkXaoObjectsWithThresh([]any{qRt, qO2}, elfPath, 65536, 1, 64)
			if alTruthy(verr) {
				xalRmTempDir(td)
				return alCat("a64 veneer link failed: ", verr)
			} else {
				elf := readFile(elfPath)
				xalRmTempDir(td)
				tva := 4194576
				wFarBl := xalReadU32At(elf, 176)
				wFarB := xalReadU32At(elf, 180)
				wNearBl := xalReadU32At(elf, 184)
				v0 := xalReadU32At(elf, 192)
				v1 := xalReadU32At(elf, 196)
				v2 := xalReadU32At(elf, 200)
				v3 := xalReadU32At(elf, 204)
				expV0 := (3531603984 | alWrap(alShl((tva & 65535), 5)))
				expV1 := (4070572048 | alWrap(alShl((alShr(tva, 16) & 65535), 5)))
				expV2 := (4072669200 | alWrap(alShl((alShr(tva, 32) & 65535), 5)))
				expV3 := 3592356352
				kX64 := xalCompilerCacheKey("x86_64-linux", "same")
				kA64 := xalCompilerCacheKey("aarch64-linux", "same")
				fakeFs := []any{[]any{0, "a.aln", 1, 0, xalHash16("x")}}
				cliA64, cliErr1 := xalParseCli([]any{"--target", "arm64-linux"}, xalDefaultCliOpts())
				if (!(wFarBl == 2483027972)) {
					return alCat("a64 veneer bl mismatch: ", alStr(wFarBl))
				} else if (!(wFarB == 335544323)) {
					return alCat("a64 veneer b mismatch: ", alStr(wFarB))
				} else if (!(wNearBl == 2483027974)) {
					return alCat("a64 near direct bl mismatch: ", alStr(wNearBl))
				} else if (!((v0 == expV0) && (v1 == expV1) && (v2 == expV2) && (v3 == expV3))) {
					return "a64 x16 veneer instruction words mismatch"
				} else if (!(xalReadU64At(elf, alWrap((64 + 32))) == 316)) {
					return "a64 veneer island codeend / deduplication mismatch"
				} else if alEqual(kX64, kA64) {
					return "cache key collided between x86_64-linux and aarch64-linux"
				} else if alEqual(xalPlanFileNameFor("x86_64-linux"), xalPlanFileNameFor("aarch64-linux")) {
					return "plan file name collided across targets"
				} else if alEqual(xalSigFileNameFor("x86_64-linux"), xalSigFileNameFor("aarch64-linux")) {
					return "sig file name collided across targets"
				} else if alEqual(xalManifestKey(kX64, fakeFs), xalManifestKey(kA64, fakeFs)) {
					return "manifest key collided across targets"
				} else if (alTruthy(cliErr1) || (!(alEqual(alAt(cliA64, 8), "aarch64-linux")))) {
					return "alien-link --target arm64-linux normalization failed"
				} else if (xalErrOf(xalParseCli([]any{"--target", "riscv64-linux"}, xalDefaultCliOpts())) == nil) {
					return "alien-link invalid --target was not rejected"
				} else if (xalErrOf(xalParseCli([]any{"--backend", "elf"}, xalDefaultCliOpts())) == nil) {
					return "alien-link --backend was not rejected"
				} else if (xalErrOf(xalParseCli([]any{"--target", "x86_64-linux-air"}, xalDefaultCliOpts())) == nil) {
					return "alien-link --target x86_64-linux-air was not rejected"
				} else {
					return nil
				}
			}
		}
	}
}

// Self-test verifying forward AArch64 veneer island placement and rejection of invalid ADR21 templates or rd=31.
// !caps: (!fs !exec !actors !try)
func xalStA64FwdVeneerAndGuards() any {
	thresh := 128
	f0B := bytesConcat([]any{bytesU32(2483027968), bytesU32(3596551104), bytesU32(3573751839), bytesU32(3573751839)})
	qF0 := xalBuildObjArch(
		"_runtime",
		nil,
		true,
		f0B,
		[]any{alCons("_start", 0)},
		[]any{alCons(0, "target_in_obj2")},
		"",
		nil,
		"",
		nil,
		"",
		nil,
		nil,
		nil,
		true,
	)
	f1B := xalRepeatChunk(bytesU32(3596551104), 40, nil)
	qF1 := xalBuildObjArch("o_mid_", nil, nil, f1B, nil, nil, "", nil, "", nil, "", nil, nil, nil, true)
	f2B := xalRepeatChunk(bytesU32(3596551104), 4, nil)
	qF2 := xalBuildObjArch(
		"o_end_",
		nil,
		nil,
		f2B,
		[]any{alCons("target_in_obj2", 0)},
		nil,
		"",
		nil,
		"",
		nil,
		"",
		nil,
		nil,
		nil,
		true,
	)
	td, tdErr := xalMktempDir("xa_a64_fwdven")
	if alTruthy(tdErr) {
		return tdErr
	} else {
		elfPath := xalPathJoin(td, "a64_fwd.elf")
		_st, ferr := xalLinkXaoObjectsWithThresh([]any{qF0, qF1, qF2}, elfPath, 65536, 1, thresh)
		if alTruthy(ferr) {
			xalRmTempDir(td)
			return alCat("a64 forward veneer link failed: ", ferr)
		} else {
			elf := readFile(elfPath)
			xalRmTempDir(td)
			pc := 4194480
			veneerVa := 4194496
			obj1Va := 4194512
			tva := 4194672
			initEndVa := 4194704
			wBl := xalReadU32At(elf, 176)
			v0 := xalReadU32At(elf, 192)
			v1 := xalReadU32At(elf, 196)
			v2 := xalReadU32At(elf, 200)
			v3 := xalReadU32At(elf, 204)
			expV0 := (3531603984 | alWrap(alShl((tva & 65535), 5)))
			expV1 := (4070572048 | alWrap(alShl((alShr(tva, 16) & 65535), 5)))
			expV2 := (4072669200 | alWrap(alShl((alShr(tva, 32) & 65535), 5)))
			expV3 := 3592356352
			badNopTxt := bytesConcat(
				[]any{
					"XAO1 _runtime\nARCH aarch64\nINIT NONE\n",
					"TEXT_LEN 8\nTEXT_HEX 1f2003d51f2003d5\n",
					"TEXT_DEF _start 0\nTEXT_REL_A64_ADR21 0 rt_c\n",
					"GDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 8\nCDATA_HEX 0100000000000000\n",
					"CDATA_DEF rt_c 0\nEND\n",
				},
			)
			badXzrTxt := bytesConcat(
				[]any{
					"XAO1 _runtime\nARCH aarch64\nINIT NONE\n",
					"TEXT_LEN 8\nTEXT_HEX 1f000090ff030091\n",
					"TEXT_DEF _start 0\nTEXT_REL_A64_ADR21 0 rt_c\n",
					"GDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 8\nCDATA_HEX 0100000000000000\n",
					"CDATA_DEF rt_c 0\nEND\n",
				},
			)
			rtagBad := xaTry(
				func() any {
					return xalA64RelTag(4)
				},
			)
			onop, _e1 := xalParseXao1(badNopTxt)
			oxzr, _e2 := xalParseXao1(badXzrTxt)
			if ((alWrap((tva - pc)) < thresh) || (alWrap((initEndVa - pc)) <= thresh)) {
				return "a64 forward veneer test geometry invalid"
			} else if ((veneerVa >= obj1Va) || (alWrap((veneerVa - pc)) >= thresh)) {
				return "a64 forward veneer placement invalid"
			} else if (!(wBl == 2483027972)) {
				return alCat("a64 forward veneer bl mismatch: ", alStr(wBl))
			} else if (!((v0 == expV0) && (v1 == expV1) && (v2 == expV2) && (v3 == expV3))) {
				return "a64 forward veneer x16 words mismatch"
			} else if alTruthy(xalStLacksP(
				xalErrOf(xalLinkXaoObjects([]any{onop}, "/dev/null", 65536, 1)),
				"invalid AArch64 ADR21 template or rd=31",
			)) {
				return "a64 ADR21 NOP;NOP template was not rejected"
			} else if alTruthy(xalStLacksP(
				xalErrOf(xalLinkXaoObjects([]any{oxzr}, "/dev/null", 65536, 1)),
				"invalid AArch64 ADR21 template or rd=31",
			)) {
				return "a64 ADR21 rd=31 (XZR/SP) was not rejected"
			} else if (!(alEqual(xalNormTarget("arm64-linux"), "aarch64-linux") &&
				alEqual(xalNormTarget("x86-64-linux"), "x86_64-linux") &&
				(xalNormTarget("riscv64-linux") == nil))) {
				return "xal-norm-target failed"
			} else if (!(alEq(alAt(rtagBad, 0), alSym("err")))) {
				return "xal-a64-rel-tag accepted invalid kind 4"
			} else {
				return nil
			}
		}
	}
}

// Self-test verifying xa_init_* -> rt_freeze_const_globals -> xa_top_* startup ordering on x86-64 and AArch64.
func xalStInitFreezeTopOrder() any {
	xRt := xalBuildObj(
		"_runtime",
		nil,
		true,
		xalBytesOf([]any{195, 195}),
		[]any{alCons("_start", 0), alCons("rt_freeze_const_globals", 1)},
		nil,
		"",
		nil,
		"",
		nil,
		"",
		nil,
		nil,
		nil,
	)
	xU1 := xalBuildObj(
		"u1",
		"xa_init_u1",
		nil,
		xalBytesOf([]any{195}),
		[]any{alCons("xa_init_u1", 0)},
		nil,
		"",
		nil,
		"",
		nil,
		"",
		nil,
		nil,
		nil,
	)
	xU2 := xalBuildObj(
		"u2",
		"xa_init_u2",
		nil,
		xalBytesOf([]any{195, 195}),
		[]any{alCons("xa_init_u2", 0), alCons("xa_top_u2", 1)},
		nil,
		"",
		nil,
		"",
		nil,
		"",
		nil,
		nil,
		nil,
	)
	xU3 := xalBuildObj(
		"u3",
		"xa_init_u3",
		nil,
		xalBytesOf([]any{195, 195}),
		[]any{alCons("xa_init_u3", 0), alCons("xa_top_u3", 1)},
		nil,
		"",
		nil,
		"",
		nil,
		"",
		nil,
		nil,
		nil,
	)
	aRet := bytesU32(3596551104)
	aRet2 := bytesConcat([]any{aRet, aRet})
	aRt := xalBuildObjArch(
		"_runtime",
		nil,
		true,
		aRet2,
		[]any{alCons("_start", 0), alCons("rt_freeze_const_globals", 4)},
		nil,
		"",
		nil,
		"",
		nil,
		"",
		nil,
		nil,
		nil,
		true,
	)
	aU1 := xalBuildObjArch(
		"u1",
		"xa_init_u1",
		nil,
		aRet,
		[]any{alCons("xa_init_u1", 0)},
		nil,
		"",
		nil,
		"",
		nil,
		"",
		nil,
		nil,
		nil,
		true,
	)
	aU2 := xalBuildObjArch(
		"u2",
		"xa_init_u2",
		nil,
		aRet2,
		[]any{alCons("xa_init_u2", 0), alCons("xa_top_u2", 4)},
		nil,
		"",
		nil,
		"",
		nil,
		"",
		nil,
		nil,
		nil,
		true,
	)
	aU3 := xalBuildObjArch(
		"u3",
		"xa_init_u3",
		nil,
		aRet2,
		[]any{alCons("xa_init_u3", 0), alCons("xa_top_u3", 4)},
		nil,
		"",
		nil,
		"",
		nil,
		"",
		nil,
		nil,
		nil,
		true,
	)
	expFull := []any{
		"xa_init_u1",
		"xa_init_u2",
		"xa_init_u3",
		"rt_freeze_const_globals",
		"xa_top_u2",
		"xa_top_u3",
	}
	expNotop := []any{"xa_init_u1"}
	expNofreeze := []any{"xa_init_u2", "xa_top_u2"}
	tx1 := xalP1LayoutText(xalIdxList([]any{xRt, xU1, xU2, xU3}, 0, nil), nil, 134217728)
	tx2 := xalP1LayoutText(xalIdxList([]any{xRt, xU1}, 0, nil), nil, 134217728)
	tx3 := xalP1LayoutText(xalIdxList([]any{xU2}, 0, nil), nil, 134217728)
	ta1 := xalP1LayoutText(xalIdxList([]any{aRt, aU1, aU2, aU3}, 0, nil), true, 134217728)
	ta2 := xalP1LayoutText(xalIdxList([]any{aRt, aU1}, 0, nil), true, 134217728)
	ta3 := xalP1LayoutText(xalIdxList([]any{aU2}, 0, nil), true, 134217728)
	if (alTruthy(alAt(tx1, 12)) || (!(alEqual(alAt(tx1, 1), expFull)))) {
		return "x64 init/freeze/top ordering mismatch"
	} else if (alTruthy(alAt(tx2, 12)) || (!(alEqual(alAt(tx2, 1), expNotop)))) {
		return "x64 no-top init list mismatch"
	} else if (alTruthy(alAt(tx3, 12)) || (!(alEqual(alAt(tx3, 1), expNofreeze)))) {
		return "x64 no-freeze init/top list mismatch"
	} else if (alTruthy(alAt(ta1, 12)) || (!(alEqual(alAt(ta1, 1), expFull)))) {
		return "a64 init/freeze/top ordering mismatch"
	} else if (alTruthy(alAt(ta2, 12)) || (!(alEqual(alAt(ta2, 1), expNotop)))) {
		return "a64 no-top init list mismatch"
	} else if (alTruthy(alAt(ta3, 12)) || (!(alEqual(alAt(ta3, 1), expNofreeze)))) {
		return "a64 no-freeze init/top list mismatch"
	} else {
		return nil
	}
}

// Verify a linked ELF64's xa_exports_table + BTBL + barrier layout at file offset exp-off for one architecture.
func xalStCheckBtblElf(elf string, expOff int64, cva int64, rtVa int64, objBarVa int64, tag string) any {
	e0Cstr := xalReadU64At(elf, expOff)
	e0Clo := xalReadU64At(elf, alWrap((expOff + 8)))
	e0Ar := xalReadU64At(elf, alWrap((expOff + 16)))
	t0Q0 := xalReadU64At(elf, alWrap((expOff + 24)))
	t0Q1 := xalReadU64At(elf, alWrap((expOff + 32)))
	t0Q2 := xalReadU64At(elf, alWrap((expOff + 40)))
	b0Q0 := xalReadU64At(elf, alWrap((expOff + 48)))
	b0Q1 := xalReadU64At(elf, alWrap((expOff + 56)))
	b0Q2 := xalReadU64At(elf, alWrap((expOff + 64)))
	b1Cstr := xalReadU64At(elf, alWrap((expOff + 72)))
	b1Clo := xalReadU64At(elf, alWrap((expOff + 80)))
	b2Cstr := xalReadU64At(elf, alWrap((expOff + 96)))
	b2Clo := xalReadU64At(elf, alWrap((expOff + 104)))
	b3Cstr := xalReadU64At(elf, alWrap((expOff + 120)))
	b3Clo := xalReadU64At(elf, alWrap((expOff + 128)))
	b4Q0 := xalReadU64At(elf, alWrap((expOff + 144)))
	b4Q1 := xalReadU64At(elf, alWrap((expOff + 152)))
	b4Q2 := xalReadU64At(elf, alWrap((expOff + 160)))
	endQ0 := xalReadU64At(elf, alWrap((expOff + 168)))
	endQ1 := xalReadU64At(elf, alWrap((expOff + 176)))
	endQ2 := xalReadU64At(elf, alWrap((expOff + 184)))
	if (!((e0Cstr == alWrap((cva + 72))) && (e0Clo == cva) && (e0Ar == 1))) {
		return alCat(tag, ": public export entry mismatch")
	} else if (!((t0Q0 == 0) && (t0Q1 == 1112817986) && (t0Q2 == 0))) {
		return alCat(tag, ": BTBL sentinel terminator mismatch")
	} else if (!((b0Q0 == 1) && (b0Q1 == 0) && (b0Q2 == rtVa))) {
		return alCat(tag, ": runtime barrier entry mismatch")
	} else if (!((b1Cstr == alWrap((cva + 72))) && (b1Clo == cva))) {
		return alCat(tag, ": BTBL public entry mismatch")
	} else if (!((b2Cstr == alWrap((cva + 80))) && (b2Clo == alWrap((cva + 24))))) {
		return alCat(tag, ": BTBL private def- entry mismatch")
	} else if (!((b3Cstr == alWrap((cva + 80))) && (b3Clo == alWrap((cva + 48))))) {
		return alCat(tag, ": BTBL lifted-lambda entry mismatch")
	} else if (!((b4Q0 == 1) && (b4Q1 == 0) && (b4Q2 == objBarVa))) {
		return alCat(tag, ": object non-user barrier entry mismatch")
	} else if (!((endQ0 == 0) && (endQ1 == 0) && (endQ2 == 0))) {
		return alCat(tag, ": BTBL trailing zero terminator mismatch")
	} else {
		return nil
	}
}

// Verify M1/M2 short-closure (< 16B) guards across XAO1 parse, lazy xclo:* link, binary XAO7 EXPORT, and valid slow BTBL.
// !caps: (!fs !exec !actors !try)
func xalStBtblShortCloGuards(rx1 []any) any {
	_s1, es1 := xalParseXao1("XAO1 o_l_\nINIT NONE\nTEXT_LEN 4\nTEXT_HEX c3c3c3c3\nTEXT_DEF xfn:f 0\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 8\nCDATA_HEX 6600000000000000\nCDATA_DEF xclo:f 0\nCDATA_DEF o_l_xen_1 0\nEXPORT f xclo:f o_l_xen_1 0\nEND\n")
	_s2, es2 := xalParseXao1("XAO1 o_l_\nINIT NONE\nTEXT_LEN 4\nTEXT_HEX c3c3c3c3\nTEXT_DEF xfn:f 0\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 8\nCDATA_HEX 6600000000000000\nCDATA_DEF xclo:f 0\nCDATA_DEF o_l_xen_1 0\nBTBL xclo:f o_l_xen_1\nEND\n")
	_s3, es3 := xalParseXao1("XAO1 o_g_\nINIT NONE\nTEXT_LEN 4\nTEXT_HEX c3c3c3c3\nTEXT_DEF xfn:g 0\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 8\nCDATA_HEX 6700000000000000\nCDATA_DEF glob_clo 0\nCDATA_DEF glob_str 0\nBTBL glob_clo glob_str\nEND\n")
	oaShort, eoaS := xalParseXao1("XAO1 o_a_\nINIT NONE\nTEXT_LEN 4\nTEXT_HEX c3c3c3c3\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 8\nCDATA_HEX 0000000000000000\nCDATA_DEF xclo:short_f 0\nEND\n")
	obShort, eobS := xalParseXao1("XAO1 o_b_\nINIT NONE\nTEXT_LEN 4\nTEXT_HEX c3c3c3c3\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 8\nCDATA_HEX 6600000000000000\nCDATA_DEF o_b_xen_1 0\nBTBL xclo:short_f o_b_xen_1\nEND\n")
	oaOk, eoaOk := xalParseXao1("XAO1 o_a_\nINIT NONE\nTEXT_LEN 4\nTEXT_HEX c3c3c3c3\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 24\nCDATA_HEX 000000000000000000000000000000000000000000000000\nCDATA_DEF xclo:ext_f 0\nEND\n")
	obOk, eobOk := xalParseXao1("XAO1 o_b_\nINIT NONE\nTEXT_LEN 4\nTEXT_HEX c3c3c3c3\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 8\nCDATA_HEX 6600000000000000\nCDATA_DEF o_b_xen_1 0\nBTBL xclo:ext_f o_b_xen_1\nEND\n")
	if (es1 == nil) {
		return "short local EXPORT closure (< 16B) was not rejected at parse time"
	} else if (es2 == nil) {
		return "short local BTBL xclo closure (< 16B) was not rejected at parse time"
	} else if (es3 == nil) {
		return "short local BTBL global closure (< 16B) was not rejected at parse time"
	} else if (alTruthy(eoaS) || alTruthy(eobS) || alTruthy(eoaOk) || alTruthy(eobOk)) {
		return alCat("cross-object BTBL fixture parse failed: ", alOr(
			eoaS,
			func() any {
				return alOr(eobS, func() any { return alOr(eoaOk, func() any { return eobOk }) })
			},
		))
	} else {
		xshortRes := xaTry(
			func() any {
				return xalLinkXaoObjects([]any{rx1, oaShort, obShort}, "/dev/null", 65536, 1)
			},
		)
		badExpBin := bytesConcat([]any{bytesU32(1), "f", bytesU32(16), bytesU32(0), bytesU32(0)})
		okBtBin := bytesConcat([]any{bytesU32(0), bytesU32(0)})
		obBinBase := alPut(alPut(alPut(xalBuildObjFull(
			"o_x_",
			nil,
			nil,
			xalBytesOf([]any{195}),
			nil,
			nil,
			"",
			nil,
			"",
			nil,
			xalZeros(24),
			nil,
			nil,
			nil,
			nil,
			nil,
			nil,
		), 14, badExpBin), 23, okBtBin), 24, 1)
		binExpRes := xaTry(
			func() any {
				return xalLinkXaoObjects([]any{rx1, obBinBase}, "/dev/null", 65536, 1)
			},
		)
		if (!(alEq(alAt(xshortRes, 0), alSym("err")))) {
			return "cross-object 8B lazy xclo:* BTBL target was not rejected at link time"
		} else if (!(alEq(alAt(binExpRes, 0), alSym("err")))) {
			return "binary XAO7 8B local EXPORT closure alongside BTBL was not rejected at link time"
		} else {
			td, tdErr := xalMktempDir("xa_btbl_slow")
			if alTruthy(tdErr) {
				return tdErr
			} else {
				elfP := xalPathJoin(td, "slow_bt.elf")
				_st, slErr := xalLinkXaoObjects([]any{rx1, oaOk, obOk}, elfP, 65536, 1)
				xalRmTempDir(td)
				if alTruthy(slErr) {
					return alCat("valid cross-object lazy xclo:* BTBL slow link failed: ", slErr)
				} else {
					return nil
				}
			}
		}
	}
}

// Self-test verifying XAO7 BTBL + USER_TEXT_END round-trips, stale XAO6 rejection, and x86-64/AArch64 ELF64 BTBL layouts.
// !caps: (!fs !exec !actors !try)
func xalStBtblAndXao7() any {
	cdataHex := xalHexEncode(bytesConcat([]any{xalZeros(72), "pub", xalZeros(5), "prv", xalZeros(5)}))
	rtX64Txt := "XAO1 _runtime\nINIT NONE\nTEXT_LEN 1\nTEXT_HEX c3\nTEXT_DEF _start 0\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 0\nCDATA_HEX \nUSER_TEXT_END 0\nEND\n"
	oX64Txt := bytesConcat(
		[]any{
			"XAO1 o_bt_\nINIT init_bt\nTEXT_LEN 16\nTEXT_HEX c3c3c3c3c3c3c3c3c3c3c3c3c3c3c3c3\n",
			"TEXT_DEF xfn:pub 0\nTEXT_DEF o_bt_xfn:prv 4\nTEXT_DEF o_bt_xlam_0 8\nTEXT_DEF init_bt 12\n",
			"GDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 88\nCDATA_HEX ",
			cdataHex,
			"\n",
			"CDATA_DEF xclo:pub 0\nCDATA_DEF o_bt_xclo:prv 24\nCDATA_DEF o_bt_xclo_lam_f2_0 48\n",
			"CDATA_DEF o_bt_xen_1 72\nCDATA_DEF o_bt_xen_2 80\n",
			"EXPORT pub xclo:pub o_bt_xen_1 1\n",
			"BTBL xclo:pub o_bt_xen_1\nBTBL o_bt_xclo:prv o_bt_xen_2\nBTBL o_bt_xclo_lam_f2_0 o_bt_xen_2\n",
			"USER_TEXT_END 12\nEND\n",
		},
	)
	rtA64Txt := "XAO1 _runtime\nARCH aarch64\nINIT NONE\nTEXT_LEN 4\nTEXT_HEX c0035fd6\nTEXT_DEF _start 0\nGDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 0\nCDATA_HEX \nUSER_TEXT_END 0\nEND\n"
	oA64Txt := bytesConcat(
		[]any{
			"XAO1 o_bt_\nARCH aarch64\nINIT init_bt\nTEXT_LEN 16\nTEXT_HEX c0035fd6c0035fd6c0035fd6c0035fd6\n",
			"TEXT_DEF xfn:pub 0\nTEXT_DEF o_bt_xfn:prv 4\nTEXT_DEF o_bt_xfn_lam_0 8\nTEXT_DEF init_bt 12\n",
			"GDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 88\nCDATA_HEX ",
			cdataHex,
			"\n",
			"CDATA_DEF xclo:pub 0\nCDATA_DEF o_bt_xclo:prv 24\nCDATA_DEF o_bt_xclo_lam_f2_0 48\n",
			"CDATA_DEF o_bt_xen_1 72\nCDATA_DEF o_bt_xen_2 80\n",
			"EXPORT pub xclo:pub o_bt_xen_1 1\n",
			"BTBL xclo:pub o_bt_xen_1\nBTBL o_bt_xclo:prv o_bt_xen_2\nBTBL o_bt_xclo_lam_f2_0 o_bt_xen_2\n",
			"USER_TEXT_END 12\nEND\n",
		},
	)
	staleXao6 := bytesConcat([]any{"XAO6", xalZeros(88)})
	decStale := xaTry(
		func() any {
			return xalDecodeXao2(staleXao6)
		},
	)
	truncBt := bytesConcat([]any{"XAO7", xalZeros(80), bytesU32(4), bytesU32(4294967295), bytesU32(0)})
	decTruncBt := xaTry(
		func() any {
			return xalDecodeXao2(truncBt)
		},
	)
	if (!(alEq(alAt(decStale, 0), alSym("err")))) {
		return "stale XAO6 magic was not rejected by XAO7 decoder"
	} else if (!(alEq(alAt(decTruncBt, 0), alSym("err")))) {
		return "truncated XAO7 btbl section was not rejected by decoder"
	} else if (xalErrOf(xalParseXao1("XAO1 o_b_\nTEXT_LEN 4\nTEXT_HEX c3c3c3c3\nUSER_TEXT_END 1\nUSER_TEXT_END 2\nEND\n")) == nil) {
		return "duplicate USER_TEXT_END was not rejected"
	} else if (xalErrOf(xalParseXao1("XAO1 o_b_\nTEXT_LEN 4\nTEXT_HEX c3c3c3c3\nUSER_TEXT_END 8\nEND\n")) == nil) {
		return "out-of-bounds USER_TEXT_END was not rejected"
	} else if (xalErrOf(xalParseXao1("XAO1 o_b_\nARCH aarch64\nTEXT_LEN 4\nTEXT_HEX c0035fd6\nUSER_TEXT_END 2\nEND\n")) == nil) {
		return "unaligned AArch64 USER_TEXT_END was not rejected"
	} else if (xalErrOf(xalParseXao1("XAO1 o_b_\nTEXT_LEN 1\nTEXT_HEX c3\nCDATA_LEN 8\nCDATA_HEX 0000000000000000\nBTBL @cdata+999 @cdata+0\nEND\n")) == nil) {
		return "out-of-bounds BTBL @cdata offset was not rejected"
	} else if alTruthy(xalStLacksP(
		xalErrOf(xalParseXao1("XAO1 o_b_\nTEXT_LEN 1\nTEXT_HEX c3\nCDATA_LEN 8\nCDATA_HEX 0000000000000000\nEXPORT f @cdata+4 @cdata+0 0\nEND\n")),
		"EXPORT @cdata offset out of range",
	)) {
		return "out-of-bounds EXPORT @cdata offset was not rejected"
	} else {
		return xalBinds(
			rx1(er1)(xalParseXao1(rtX64Txt))(
				ox1(eo1)(xalParseXao1(oX64Txt)),
				ra1(era1)(xalParseXao1(rtA64Txt)),
				oa1(eoa1)(xalParseXao1(oA64Txt)),
			),
			func() any {
				if (alTruthy(er1) || alTruthy(eo1) || alTruthy(era1) || alTruthy(eoa1)) {
					return alCat("btbl XAO1 parse failed: ", alOr(
						er1,
						func() any {
							return alOr(eo1, func() any { return alOr(era1, func() any { return eoa1 }) })
						},
					))
				} else {
					gerr := xalStBtblShortCloGuards(rx1)
					if alTruthy(gerr) {
						return gerr
					} else {
						ex1 := xalEncodeXao2(ox1)
						ea1 := xalEncodeXao2(oa1)
						dx1, edx1 := xalDecodeXao2(ex1)
						da1, eda1 := xalDecodeXao2(ea1)
						if (alTruthy(edx1) || alTruthy(eda1)) {
							return alCat("btbl XAO7 decode failed: ", alOr(edx1, func() any { return eda1 }))
						} else if ((!(alTruthy(stringEqAt(ex1, 0, "XAO7")))) || (!(alTruthy(stringEqAt(ea1, 0, "XAO7"))))) {
							return "XAO7 magic missing from encoded object"
						} else if ((!(alLen(dx1) == 25)) || (!(alAt(dx1, 24) == 12)) || (alLen(alAt(dx1, 23)) == 0)) {
							return "x86-64 XAO7 BTBL/USER_TEXT_END decode mismatch"
						} else if ((!(alLen(da1) == 25)) || (!(alAt(da1, 24) == 12)) || (alLen(alAt(da1, 23)) == 0)) {
							return "a64 XAO7 BTBL/USER_TEXT_END decode mismatch"
						} else {
							sx1 := xalSerializeXao1(dx1)
							sa1 := xalSerializeXao1(da1)
							if ((stringFind(sx1, "BTBL @cdata+24 @cdata+80\n", 0) < 0) ||
								(stringFind(sx1, "USER_TEXT_END 12\n", 0) < 0) ||
								(stringFind(sa1, "BTBL @cdata+48 @cdata+80\n", 0) < 0) ||
								(stringFind(sa1, "USER_TEXT_END 12\n", 0) < 0)) {
								return "XAO1 serializer missing BTBL or USER_TEXT_END lines"
							} else {
								return xalBinds(
									rx2(_er2)(xalParseXao1(xalSerializeXao1(rx1)))(
										ox2(eo2)(xalParseXao1(sx1)),
										ra2(_era2)(xalParseXao1(xalSerializeXao1(ra1))),
										oa2(eoa2)(xalParseXao1(sa1)),
									),
									func() any {
										if (alTruthy(eo2) || alTruthy(eoa2)) {
											return alCat("btbl XAO1 round-trip parse failed: ", alOr(eo2, func() any { return eoa2 }))
										} else {
											td, tdErr := xalMktempDir("xa_btbl_test")
											if alTruthy(tdErr) {
												return tdErr
											} else {
												elfX64 := xalPathJoin(td, "bt_x64.elf")
												elfA64 := xalPathJoin(td, "bt_a64.elf")
												_s1, l1 := xalLinkXaoObjects([]any{rx2, ox2}, elfX64, 65536, 1)
												_s2, l2 := xalLinkXaoObjects([]any{ra2, oa2}, elfA64, 65536, 1)
												if (alTruthy(l1) || alTruthy(l2)) {
													xalRmTempDir(td)
													return alCat("btbl link failed: ", alOr(l1, func() any { return l2 }))
												} else {
													bx := readFile(elfX64)
													ba := readFile(elfA64)
													xalRmTempDir(td)
													cx := xalStCheckBtblElf(bx, 4184, 4198400, 4194480, 4194508, "x86-64 btbl")
													if alTruthy(cx) {
														return cx
													} else {
														return xalStCheckBtblElf(ba, 65624, 4259840, 4194480, 4194508, "a64 btbl")
													}
												}
											}
										}
									}(),
								)
							}
						}
					}
				}
			}(),
		)
	}
}

// A nonzero .text slice bias must not change branch PCs or local target bases on either architecture.
func xalStRelocSliceBias() any {
	tb := xalZeros(16)
	base := 4194304
	bvas := []any{base, 0, 0, 0}
	vas := bytesU64(alWrap((base + 32)))
	tr := bytesConcat([]any{bytesU32(0), bytesU32(0), bytesU32(8), bytesU32(2147483648)})
	x64 := xalPatchJobText(tb, tr, 0, 16, 0, bvas, vas, nil, "bias")
	a64Cfg := []any{nil, 134217728}
	a64 := xalPatchJobText(tb, tr, 0, 16, 0, bvas, vas, a64Cfg, "bias")
	xb := xalPatchJobText(alSub(tb, 8, 16), alSub(tr, 8, 16), 0, 8, 8, bvas, vas, nil, "bias")
	ab := xalPatchJobText(alSub(tb, 8, 16), alSub(tr, 8, 16), 0, 8, 8, bvas, vas, a64Cfg, "bias")
	xo := xalPatchJobText(alSub(tb, 8, 16), alSub(tr, 0, 8), 0, 8, 8, bvas, vas, nil, "bias")
	ao := xalPatchJobText(alSub(tb, 8, 16), alSub(tr, 0, 8), 0, 8, 8, bvas, vas, a64Cfg, "bias")
	if (alTruthy(alAt(x64, 1)) ||
		alTruthy(alAt(a64, 1)) ||
		alTruthy(alAt(xb, 1)) ||
		alTruthy(alAt(ab, 1))) {
		return "Relocation slice patch failed"
	} else if (!(alEqual(alAt(xb, 0), alSub(alAt(x64, 0), 8, 16)))) {
		return "x86-64 relocation slice changed PC displacement"
	} else if (!(alEqual(alAt(ab, 0), alSub(alAt(a64, 0), 8, 16)))) {
		return "AArch64 relocation slice changed PC displacement"
	} else if (!(alTruthy(alAt(xo, 1)) && alTruthy(alAt(ao, 1)))) {
		return "Relocation before the slice was not rejected"
	} else {
		return nil
	}
}

// Check local BTBL boundary offsets and both orders of mixed local/external fields.
func xalStBtblFraming() any {
	clo := bytesU32(0)
	name := bytesU32(15)
	ext := alCat(bytesU32(4294967295), bytesU32(1), "n")
	local := alCat(clo, name)
	extFirst := alCat(ext, name, local)
	extLast := alCat(local, clo, ext)
	if (!(alTruthy(xalValidateBtblBin(local, 0, 8, 16)))) {
		return "Local BTBL boundary offsets were rejected"
	} else if (alTruthy(xalValidateBtblBin(local, 0, 8, 15)) ||
		alTruthy(xalValidateBtblBin(alCat(clo, bytesU32(16)), 0, 8, 16)) ||
		alTruthy(xalValidateBtblBin(local, 0, 7, 16))) {
		return "Invalid local BTBL framing or offset was accepted"
	} else if (!(alTruthy(xalValidateBtblBin(extFirst, 0, alLen(extFirst), 16)) &&
		alTruthy(xalValidateBtblBin(extLast, 0, alLen(extLast), 16)))) {
		return "Mixed local/external BTBL framing was rejected"
	} else if alTruthy(xalValidateBtblBin(extLast, 0, alWrap((alLen(extLast) - 1)), 16)) {
		return "Truncated external BTBL field was accepted"
	} else {
		return nil
	}
}

// Run all AArch64, init-freeze-top, and XAO7/BTBL linker self-test suites in sequence.
// !caps: (!fs !exec !actors !try)
func xalStA64Tests() any {
	return alOr(
		xalStRelocSliceBias(),
		func() any {
			return alOr(
				xalStBtblFraming(),
				func() any {
					return alOr(
						xalStInitFreezeTopOrder(),
						func() any {
							return alOr(
								xalStA64Xao6AndParse(),
								func() any {
									return alOr(
										xalStA64LinkAndRelocs(),
										func() any {
											return alOr(
												xalStA64VeneerAndGuards(),
												func() any {
													return alOr(xalStA64FwdVeneerAndGuards(), func() any { return xalStBtblAndXao7() })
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
		},
	)
}

// Write fixture units and return a manifest in source order.
// !caps: (!io !fs)
func xalStXifWriteUnits(td string, sources XalStrList, i int64, paths XalStrList) XalStrList {
	if (sources == nil) {
		return reverse(paths)
	} else {
		path := xalPathJoin(td, alCat("unit-", alStr(i), ".aln"))
		_w := bytesWriteFile(alHead(sources), path, 384)
		return xalStXifWriteUnits(td, alTail(sources), alWrap((i + 1)), alCons(alCat(path, "\n"), paths))
	}
}

// Run one manifest through each target and check the value `main` prints or the specific build error. An
// aarch64-linux binary runs under `qemu`; with `qemu` "" it is only built (the caller reports the run as [SKIP]).
// !caps: (!io !fs !exec !actors !try)
func xalStXifBackends(td string, comp string, man string, targets XalStrList, want string, bad bool, qemu string) any {
	if (targets == nil) {
		return nil
	} else {
		target := alHead(targets)
		a64 := alEqual(target, "aarch64-linux")
		out := xalPathJoin(td, alCat(target, ".elf"))
		cache := xalPathJoin(td, alCat("cache-", target))
		_stats, err := xalBuildManifestTarget(man, out, comp, cache, alCons(0, 180224), target)
		problem := func() any {
			if alTruthy(bad) {
				if (alTruthy(err) && (stringFind(err, want, 0) >= 0)) {
					return nil
				} else {
					return alCat("expected ", want, ", got ", alOr(err, func() any { return "success" }))
				}
			} else if alTruthy(err) {
				return err
			} else if (alTruthy(a64) && alEqual(qemu, "")) {
				return nil
			} else {
				r := sysExec(
					func() any { if alTruthy(a64) { return []any{qemu, out, "--call", "main"} }; return []any{out, "--call", "main"} }(),
					"",
				)
				if ((alHead(r) == 0) && alEqual(alHead(alTail(r)), alCat(want, "\n"))) {
					return nil
				} else {
					return alCat("expected ", want, ", got ", alHead(alTail(r)), nth(2, r))
				}
			}
		}()
		if alTruthy(problem) {
			return alCat(target, ": ", problem)
		} else {
			return xalStXifBackends(td, comp, man, alTail(targets), want, bad, qemu)
		}
	}
}

// Exercise the real XIF1/XAO7 stages in an isolated manifest and cache on `targets` (AArch64 runs under `qemu`).
// !caps: (!io !fs !exec !actors !try)
func xalStXifBuildOn(comp string, label string, sources XalStrList, want string, bad bool, targets XalStrList, qemu string) any {
	td, tempErr := xalMktempDir("xa_xif_test")
	if alTruthy(tempErr) {
		return tempErr
	} else {
		man := xalPathJoin(td, "test.manifest")
		paths := xalStXifWriteUnits(td, sources, 0, nil)
		_w := bytesWriteFile(bytesConcat(paths), man, 384)
		problem := xalStXifBackends(td, comp, man, targets, want, bad, qemu)
		xalRmTempDir(td)
		if alTruthy(problem) {
			return alCat(label, ": ", problem)
		} else {
			return nil
		}
	}
}

// Exercise the real XIF1/XAO7 stages in an isolated manifest and cache on x86-64 AIR.
// !caps: (!io !fs !exec !actors !try)
func xalStXifBuild(comp string, label string, sources XalStrList, want string, bad bool) any {
	return xalStXifBuildOn(comp, label, sources, want, bad, []any{"x86_64-linux"}, "")
}

// First executable regular file `nm` in `dirs` (the system bin dirs `sys-exec` resolves bare names in), or "".
// !caps: !fs-ro
func xalStWhichIn(nm string, dirs XalStrList) string {
	if (dirs == nil) {
		return ""
	} else {
		p := alCat(alHead(dirs), "/", nm)
		st := sysStat(p)
		if (alTruthy(st) && (!(alTruthy(nth(3, st)))) && (!((nth(2, st) & 73) == 0))) {
			return p
		} else {
			return xalStWhichIn(nm, alTail(dirs))
		}
	}
}

// Probe `$HOME/.local/bin/<nm>` for an optional tool only when it and that directory are owned by the user and not
// group- (unless the user's own group) or world-writable; "" otherwise.
// !caps: !exec
func xalStWhichLocal(nm string) string {
	shCmd := "chk() { [ -O \"$1\" ] || return 1; m=$(ls -ldL -- \"$1\" 2>/dev/null) || return 1; case \"$m\" in ????????w*) return 1;; ?????w*) set -- \"$1\" $m; g=$(id -gn 2>/dev/null) || return 1; [ \"$5\" = \"$g\" ] || return 1;; esac; return 0; }; case \"$1\" in ''|.|*/*|*..*) exit 1;; esac; nl='\n'; case \"$HOME\" in /*) case \"$HOME\" in */..|*/../*|*\"$nl\"*) ;; *) p=\"$HOME/.local/bin/$1\"; if [ -f \"$p\" ] && [ -x \"$p\" ] && chk \"$HOME/.local/bin\" && chk \"$p\"; then printf '%s' \"$p\"; exit 0; fi ;; esac ;; esac"
	ex := sysExec([]any{"/bin/sh", "-c", shCmd, "_", nm}, "")
	if (alHead(ex) == 0) {
		return alHead(alTail(ex))
	} else {
		return ""
	}
}

// Absolute path of optional tool `nm` in the system bin dirs, else a safe `$HOME/.local/bin` entry; "" when absent.
// !caps: (!fs-ro !exec)
func xalStWhich(nm string) string {
	p := xalStWhichIn(nm, []any{"/usr/bin", "/bin", "/usr/local/bin"})
	if alEqual(p, "") {
		return xalStWhichLocal(nm)
	} else {
		return p
	}
}

// Locate qemu-aarch64 (else qemu-aarch64-static) to run the AArch64 XIF self-test binaries; "" when absent.
// !caps: (!fs-ro !exec)
func xalStFindQemu() string {
	q := xalStWhich("qemu-aarch64")
	if alEqual(q, "") {
		return xalStWhich("qemu-aarch64-static")
	} else {
		return q
	}
}

// Cover provisional fields, late Wave-2 activation, reserved twin defs/structs/ADTs/macros, and module flattening.
// !caps: (!io !fs !exec !actors !try)
func xalStXifResolution(comp string) any {
	return alOr(
		xalStXifBuild(
			comp,
			"cross-unit fields",
			[]any{
				"(type (Id a) a) (struct (Box a) (val a)) (data (Opt a) None (Some (val a)))",
				"(struct Pt (x (Id f64))) (struct Hold (b (Box i64))) (data Wrap (W (x (Opt i64))) Empty)\n         (def mk () (list (pt-x (make-pt 1.5)) (box-val (hold-b (make-hold (make-box 42))))))\n         (def wrap () -> Wrap (W (Some 24)))",
				"(def main () (list (mk) (match (wrap) ((W (Some n)) n) (_ 0))))",
			},
			"((1.5 42) 24)",
			nil,
		),
		func() any {
			return alOr(
				xalStXifBuild(
					comp,
					"undefined generic field",
					[]any{"(struct Hold (b (Missing i64)))", "(def main () 42)"},
					"unknown parameterized type missing",
					true,
				),
				func() any {
					return alOr(
						xalStXifBuild(
							comp,
							"wrong sibling type arity",
							[]any{"(struct (Box a) (val a))", "(struct Hold (b (Box i64 str))) (def main () 42)"},
							"Type box expects 1 type argument, got 2",
							true,
						),
						func() any {
							return alOr(
								xalStXifBuild(
									comp,
									"caller-owned Wave-2 alias",
									[]any{
										"(def get-k ((m MyMap)) -> i64 (map-get-or m \"k\" 0))",
										"(type MyMap (map str i64)) (def dyn-list () -> any (list 42))\n         (def take-str ((s str)) -> i64 (string-length s))\n         (def main () -> i64\n           (let ((xs (dyn-list)) (n (get-k (map \"k\" 7))))\n             (+ n (if (and (pairp xs) (stringp (car xs))) (take-str (car xs)) 0))))",
									},
									"7",
									nil,
								),
								func() any {
									return alOr(
										xalStXifBuild(
											comp,
											"reserved parser twin",
											[]any{"(def xa-std-parse-lisp-try (s) nil)", "(def main () 42)"},
											"Reserved internal name: xa-std-parse-lisp-try",
											true,
										),
										func() any {
											return alOr(
												xalStXifBuild(
													comp,
													"reserved parser twin via data",
													[]any{
														"(data Fake (xa-std-parse-lisp-try (x any)))",
														"(def main () !try (xa-std-parse-lisp-try \"(+ 1 2)\"))",
													},
													"Reserved internal name: xa-std-parse-lisp-try",
													true,
												),
												func() any {
													return alOr(
														xalStXifBuild(
															comp,
															"reserved pvec len via data",
															[]any{"(data Fake (xa-pvec-len (x any)))", "(def main () (xa-pvec-len (pvec-empty)))"},
															"Reserved internal name: xa-pvec-len",
															true,
														),
														func() any {
															return alOr(
																xalStXifBuild(
																	comp,
																	"reserved pvec pred via struct",
																	[]any{"(struct xa-pvec-ok (v i64))", "(def main () (xa-pvec-ok-p (pvec-empty)))"},
																	"Reserved internal name: xa-pvec-ok-p",
																	true,
																),
																func() any {
																	return alOr(
																		xalStXifBuild(
																			comp,
																			"reserved pvec acc via struct",
																			[]any{"(struct xa-pvec (len i64) (ref i64))", "(def main () (xa-pvec-len (pvec-empty)))"},
																			"Reserved internal name: xa-pvec-len",
																			true,
																		),
																		func() any {
																			return alOr(
																				xalStXifBuild(
																					comp,
																					"reserved parser acc via struct",
																					[]any{
																						"(struct xa-std-parse-lisp (try i64))",
																						"(def main () (xa-std-parse-lisp-try \"(+ 1 2)\"))",
																					},
																					"Reserved internal name: xa-std-parse-lisp-try",
																					true,
																				),
																				func() any {
																					return alOr(
																						xalStXifBuild(
																							comp,
																							"reserved pvec len via defmacro",
																							[]any{"(defmacro xa-pvec-len (x) 999)", "(def main () (xa-pvec-len (pvec-empty)))"},
																							"reserved name",
																							true,
																						),
																						func() any {
																							return alOr(
																								xalStXifBuild(
																									comp,
																									"cross-unit macro with mixed-case head",
																									[]any{"(DeFmAcRo inc1 (x) `(+ ,x 1))", "(def main () (inc1 41))"},
																									"42",
																									nil,
																								),
																								func() any {
																									return alOr(
																										xalStXifBuild(
																											comp,
																											"cross-unit macro with escaped head",
																											[]any{"(|def\\macro| inc1 (x) `(+ ,x 1))", "(def main () (inc1 41))"},
																											"42",
																											nil,
																										),
																										func() any {
																											return alOr(
																												xalStXifBuild(
																													comp,
																													"module field and macro prelude",
																													[]any{
																														"(type Real f64)",
																														"(module gm (export Wrap make-wrap wrap-x) (struct Wrap (x Real)))",
																														"(defmacro real-value () 3.5) (def main () (gm/wrap-x (gm/make-wrap (real-value))))",
																													},
																													"3.5",
																													nil,
																												),
																												func() any {
																													return alOr(
																														xalStXifBuild(
																															comp,
																															"module field with outer type and sibling import",
																															[]any{
																																"(type Real f64)",
																																"(module a (export wrap-real) (def wrap-real () 99))\n         (module b (export Wrap make-wrap wrap-x call-a) (import a) (struct Wrap (x Real)) (def call-a () (wrap-real)))",
																																"(def main () (list (b/wrap-x (b/make-wrap 2.5)) (b/call-a)))",
																															},
																															"(2.5 99)",
																															nil,
																														),
																														func() any {
																															return alOr(
																																xalStXifBuild(
																																	comp,
																																	"genuine 2-field module import collision still rejected",
																																	[]any{
																																		"(module a (export wrap-real) (def wrap-real () 99))\n         (module b (export Wrap make-wrap wrap-x call-a) (import a) (struct Wrap (x real)) (def call-a () (wrap-real)))",
																																		"(def main () (list (b/wrap-x (b/make-wrap 2.5 1)) (b/call-a)))",
																																	},
																																	"conflicts with local definition in b",
																																	true,
																																),
																																func() any {
																																	return alOr(
																																		xalStXifBuild(
																																			comp,
																																			"cross-unit effect-poly direct effectful fn arg",
																																			[]any{
																																				"(module mh (export apply1) (def (apply1 !e) ((f (fn (i64) i64 !e)) (x i64)) -> i64 !e (funcall f x)))",
																																				"(module mio (export bump-io) (def bump-io ((x i64)) -> i64 !io (if nil (print x) nil) (+ x 1)))",
																																				"(def main () -> i64 !io (mh/apply1 mio/bump-io 41))",
																																			},
																																			"42",
																																			nil,
																																		),
																																		func() any {
																																			return alOr(
																																				xalStXifBuild(
																																					comp,
																																					"cross-unit effect-poly missing caller cap rejected",
																																					[]any{
																																						"(module mh (export apply1) (def (apply1 !e) ((f (fn (i64) i64 !e)) (x i64)) -> i64 !e (funcall f x)))",
																																						"(module mio (export bump-io) (def bump-io ((x i64)) -> i64 !io (if nil (print x) nil) (+ x 1)))",
																																						"(def main () -> i64 (mh/apply1 mio/bump-io 41))",
																																					},
																																					"requires !io",
																																					true,
																																				),
																																				func() any {
																																					return alOr(
																																						xalStXifBuild(
																																							comp,
																																							"untyped cross-unit multiple values",
																																							[]any{
																																								"(def two () (values 1 2)) (def three (x) (if (> x 0) (values x (+ x 1) (+ x 2)) (values 0 0 0)))\n         (def spin-a (n) (if (= n 0) 'done (spin-b (- n 1))))",
																																								"(def fwd () (two)) (def spin-b (n) (spin-a n))",
																																								"(def main () (list (bind (x y) (two) (list x y)) (bind (x y) (fwd) (list x y)) (bind (a b c) (three 5) (list a b c))\n           (spin-a 1000000)))",
																																							},
																																							"((1 2) (1 2) (5 6 7) done)",
																																							nil,
																																						),
																																						func() any {
																																							return xalStXifBuild(
																																								comp,
																																								"cross-unit &rest packing (bare and typed, direct and apply)",
																																								[]any{
																																									"(def g (a &rest xs) (list a xs))\n         (def u1-sum ((a i64) &rest (xs (list i64))) -> i64 (+ a (len xs)))",
																																									"(def fwd (q) (g q 20 30))",
																																									"(def main () (list (g 10 20) (u1-sum 10 1 2 3) (fwd 10) (apply g 10 (list 1 2)) (g 10)))",
																																								},
																																								"((10 (20)) 13 (10 (20 30)) (10 (1 2)) (10 nil))",
																																								nil,
																																							)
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
								},
							)
						},
					)
				},
			)
		},
	)
}

// Wave-T9C across real units: a unit declaring `(trait ...)` and `(impl ...)` publishes `__xa_trait_meta` and
// `__xa_impl_meta` in its XIF1 interface, so a sibling that declares neither resolves trait-method calls and
// constrained generics against it and links and runs; whole-program impl coherence rejects one `(trait, type)` or
// one `(trait, constructor)` blanket impl provided by two units, while two types stay legal.
// !caps: (!io !fs !exec !actors !try)
func xalStXifT9cCrossUnit(comp string) any {
	traitU := "(trait (Ord a) (cmp ((x a) (y a)) -> i64))\n"
	implI64 := "(impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (- x y)))\n"
	bimplL := "(impl ((a Ord)) (Ord (list a)) (def cmp ((x (list a)) (y (list a))) -> i64 (- (len x) (len y))))\n"
	implStr := "(impl (Ord str) (def cmp ((x str) (y str)) -> i64 (- (len x) (len y))))\n"
	return alOr(
		xalStXifBuild(
			comp,
			"cross-unit trait call and constrained generic",
			[]any{
				alCat(traitU, implI64),
				alCat("(def (mx (a Ord)) ((x a) (y a)) -> a (if (> (cmp x y) 0) x y))\n", "(def main () -> (list i64) (list (cmp 9 2) (mx 3 8)))\n"),
			},
			"(7 8)",
			nil,
		),
		func() any {
			return alOr(
				xalStXifBuild(
					comp,
					"cross-unit effect-polymorphic constrained generic",
					[]any{
						alCat(traitU, implI64),
						alCat("(def (mx (a Ord) !e) ((x a) (y a)) -> a !e (if (> (cmp x y) 0) x y))\n", "(def main () -> i64 (mx 7 3))\n"),
					},
					"7",
					nil,
				),
				func() any {
					return alOr(
						xalStXifBuild(
							comp,
							"one trait implemented for two types across units",
							[]any{
								traitU,
								implI64,
								implStr,
								"(def main () -> (list i64) (list (cmp 9 2) (cmp \"abc\" \"d\")))\n",
							},
							"(7 2)",
							nil,
						),
						func() any {
							return alOr(
								xalStXifBuild(
									comp,
									"duplicate cross-unit impl rejected",
									[]any{
										traitU,
										"(impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 111))\n",
										"(impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 999))\n",
										"(def main () -> i64 (cmp 1 2))\n",
									},
									"duplicate impl of trait",
									true,
								),
								func() any {
									return xalStXifBuild(
										comp,
										"duplicate cross-unit blanket impl rejected",
										[]any{
											alCat(traitU, implI64, bimplL, "(def h1 () -> i64 (cmp (list 1) (list 2)))\n"),
											alCat(bimplL, "(def main () -> i64 (+ (h1) (cmp (list 3) (list 4))))\n"),
										},
										"duplicate impl of trait",
										true,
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

// Whole-program ADT tag bases across units on x86-64 AIR and aarch64-linux (run under `qemu`, built only when ""):
// taa/tguh share hash slot 23117, tab/tgui slot 23118 and tac slot 23119, so later units' isolated bases are pinned to
// the whole-program ones and sibling metas must carry the pinned bases when a pinned unit is refined or compiled.
// !caps: (!io !fs !exec !actors !try)
func xalStXifAdtBases(comp string, qemu string) any {
	tgts := []any{"x86_64-linux", "aarch64-linux"}
	return alOr(
		xalStXifBuildOn(
			comp,
			"whole-program ADT tag bases across colliding units",
			[]any{
				"(data Taa (A1) (A2 (x i64)))",
				"(data Tguh (G1) (G2 (y i64))) (def mk-g2 (n) (G2 n)) (def tg (v) (match v ((G1) 'g1) ((G2 y) (list 'g2 y)) (_ 'other)))",
				"(def ta (v) (match v ((A1) 'a1) ((A2 x) (list 'a2 x)) (_ 'other))) (data Tab (B1) (B2 (z i64)))",
				"(def main () (list (A2 1) (mk-g2 2) (B2 3) (ta (mk-g2 4)) (tg (A2 5)) (tg (B2 6)) (taa-p (mk-g2 7)) (tab-p (B2 8))))",
			},
			"(#(1480489 1) #(1480553 2) #(1480617 3) other other other nil t)",
			nil,
			tgts,
			qemu,
		),
		func() any {
			return alOr(
				xalStXifBuildOn(
					comp,
					"pinned ADT field naming a sibling isolated at its pinned base",
					[]any{
						"(data Taa (A1) (A2 (x i64)))",
						"(data Tguh (G1) (G2 (b Tab))) (def tg (v) (match v ((G1) 'g1) ((G2 b) (list 'g2 (tab-p b))) (_ 'other)))",
						"(data Tab (B1) (B2 (z i64)))",
						"(def main () (list (A2 1) (G2 (B2 2)) (B2 3) (tg (G2 (B1))) (tg (B2 4)) (taa-p (G1)) (tguh-p (B1)) (tab-p (G2 (B1)))\n             (match (G2 (B2 5)) ((G2 (B2 z)) z) (_ 0))))",
					},
					"(#(1480489 1) #(1480553 #(1480617 2)) #(1480617 3) (g2 t) other nil nil nil 5)",
					nil,
					tgts,
					qemu,
				),
				func() any {
					return alOr(
						xalStXifBuildOn(
							comp,
							"pinned ADT field naming a generic sibling",
							[]any{
								"(data Taa (A1) (A2 (x i64)))",
								"(data Tguh (G1) (G2 (b (Tab i64)))) (def tg ((v Tguh)) (match v ((G1) 'g1) ((G2 (B2 z)) (list 'g2 z)) ((G2 b) (list 'g2b (tab-p b)))))",
								"(data (Tab a) (B1) (B2 (z a)))",
								"(def main () (list (G2 (B2 2)) (B2 3) (tg (G2 (B2 4))) (tg (G2 (B1))) (tg (G1)) (tab-p (G1)) (tguh-p (B1)) (taa-p (G1))))",
							},
							"(#(1480553 #(1480617 2)) #(1480617 3) (g2 4) (g2b t) g1 nil nil nil)",
							nil,
							tgts,
							qemu,
						),
						func() any {
							return alOr(
								xalStXifBuildOn(
									comp,
									"pinned ADT fields naming two siblings isolated at one base",
									[]any{
										"(data Taa (A1) (A2 (x i64)))",
										"(data Tguh (G1) (G2 (y i64)))",
										"(data Tab (B1 (a Taa) (g Tguh)) (B2)) (def tb (v) (match v ((B1 a g) (list (taa-p a) (tguh-p g) (tguh-p a))) ((B2) 'b2) (_ 'other)))",
										"(def main () (list (A2 1) (G2 2) (B1 (A1) (G2 3)) (tb (B1 (A2 4) (G1))) (tb (G2 5)) (tb (B2)) (taa-p (G1)) (tguh-p (A1))\n             (match (B1 (A2 6) (G2 7)) ((B1 (A2 x) (G2 y)) (list x y)) (_ 0))))",
									},
									"(#(1480489 1) #(1480553 2) #(1480616 #(1480488) #(1480553 3)) (t t nil) other b2 nil nil (6 7))",
									nil,
									tgts,
									qemu,
								),
								func() any {
									return xalStXifBuildOn(
										comp,
										"mutual and chained colliding ADTs across units",
										[]any{
											"(data Taa (A1) (A2 (i Tgui)))",
											"(data Tguh (G1) (G2 (b Tab))) (def tg (v) (match v ((G1) 'g1) ((G2 b) (list 'g2 (tab-p b))) (_ 'other)))",
											"(data Tab (B1) (B2 (g Tguh)) (B3 (c Tac)))\n           (def tb (v) (match v ((B1) 'b1) ((B2 g) (list 'b2 (tguh-p g))) ((B3 c) (list 'b3 (tac-p c))) (_ 'other)))",
											"(data Tac (C1 (a Taa)) (C2))",
											"(data Tgui (I1) (I2 (c Tac))) (def ti (v) (match v ((I1) 'i1) ((I2 c) (list 'i2 (tac-p c))) (_ 'other)))",
											"(def main () (list (A2 (I2 (C2))) (G2 (B2 (G1))) (B3 (C1 (A1))) (I1) (tg (B1)) (tg (G2 (B3 (C2)))) (tb (G2 (B1)))\n             (tb (B2 (G1))) (tb (B3 (C2))) (ti (C2)) (ti (I2 (C1 (A1)))) (taa-p (I1)) (tab-p (G1)) (tac-p (I1)) (tgui-p (B1))\n             (match (A2 (I2 (C1 (A2 (I1))))) ((A2 (I2 (C1 (A2 (I1))))) 'deep) (_ 'flat))))",
										},
										"(#(1480489 #(1480745 #(1480681))) #(1480553 #(1480617 #(1480552))) #(1480618 #(1480680 #(1480488))) #(1480744) other (g2 t) other (b2 t) (b3 t) other (i2 t) nil nil nil nil deep)",
										nil,
										tgts,
										qemu,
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

// Reject malformed/wraparound XAO1 directives, invalid XAO7 headers, malformed XIF1 meta/sig/trigger lines, and non-converging refinement.
// !caps: (!io !fs !exec !actors !try)
func xalStR16Malformed() any {
	e1 := xalErrOf(xalParseXao1("XAO1 o1_\nTEXT_LEN 4\nTEXT_HEX 90909090\nTEXT_REL32 -1 foo\nEND\n"))
	e2 := xalErrOf(xalParseXao1("XAO1 o1_\nTEXT_LEN 4\nTEXT_HEX 90909090\nTEXT_REL32 4294967296 foo\nEND\n"))
	e3 := xalErrOf(xalParseXao1("XAO1 o1_\nTEXT_LEN 4\nTEXT_HEX 90909090\nTEXT_REL32 -4294967296 foo\nEND\n"))
	e4 := xalErrOf(xalParseXao1("XAO1 o1_\nTEXT_LEN 4\nTEXT_HEX 90909090\nTEXT_REL32 2 foo\nEND\n"))
	e5 := xalErrOf(xalParseXao1("XAO1 o1_\nCDATA_LEN 8\nCDATA_HEX 0000000000000000\nCDATA_REL64 4294967296 foo\nEND\n"))
	e6 := xalErrOf(xalParseXao1("XAO1 o1_\nXAO1 o2_\nEND\n"))
	e7 := xalErrOf(xalParseXao1("XAO1 o1_\nARCH aarch64\nTEXT_LEN 8\nTEXT_HEX 1f2003d51f2003d5\nTEXT_REL_A64_ABS64 1 foo\nEND\n"))
	e8 := xalErrOf(xalParseXao1("XAO1 o1_\nCDATA_LEN 32\nCDATA_HEX 0000000000000000000000000000000000000000000000000000000000000000\nEXPORT f @cdata+0 @cdata+16 -1\nEND\n"))
	ex1 := xalErrOf(xalDecodeXao2Safe(alCat("XAO7", xalZeros(88))))
	ex2 := xalErrOf(xalDecodeXao2Safe(bytesConcat([]any{"XAO7", bytesU32(32), bytesU32(3), xalZeros(80), "o1_"})))
	ex3 := xalErrOf(xalDecodeXao2Safe(bytesConcat([]any{"XAO7", bytesU32(16), bytesU32(3), bytesU32(0), bytesU32(5), xalZeros(72), "o1_12345"})))
	ei1 := xalErrOf(xalXifParse("XIF1\nM (__xa_struct_meta)\n"))
	ei2 := xalErrOf(xalXifParse("XIF1\nM (__xa_data_meta)\n"))
	ei3 := xalErrOf(xalXifParse("XIF1\nM (__xa_mod_meta \"m\" (123) () () ())\n"))
	ei4 := xalErrOf(xalXifParse("XIF1\nS f 1 (def f (x . y) nil)\n"))
	ei5 := xalErrOf(xalXifParse("XIF1\nS f 99 (def f (x) nil)\n"))
	ei6 := xalErrOf(xalXifParse("XIF1\nT a\nT b\n"))
	ei7 := xalErrOf(xalXifParse("XIF1\nM (__xa_data_base \"m0/s\")\n"))
	ei8 := xalErrOf(xalXifParse("XIF1\nM (__xa_data_base \"m0/s\" 1001)\n"))
	ei9 := xalErrOf(xalXifParse("XIF1\nM (__xa_data_base \"\" 1000)\n"))
	efp := xalErrOf(
		xalXifRefineFp(
			4,
			4,
			map[any]any{},
			map[any]any{},
			[]any{},
			nil,
			nil,
			nil,
			nil,
			nil,
			"",
			"",
			"",
			"",
			nil,
			map[any]any{},
			1,
		),
	)
	if (alTruthy(e1) &&
		alTruthy(e2) &&
		alTruthy(e3) &&
		alTruthy(e4) &&
		alTruthy(e5) &&
		alTruthy(e6) &&
		alTruthy(e7) &&
		alTruthy(e8) &&
		alTruthy(ex1) &&
		alTruthy(ex2) &&
		alTruthy(ex3) &&
		alTruthy(ei1) &&
		alTruthy(ei2) &&
		alTruthy(ei3) &&
		alTruthy(ei4) &&
		alTruthy(ei5) &&
		alTruthy(ei6) &&
		alTruthy(ei7) &&
		alTruthy(ei8) &&
		alTruthy(ei9) &&
		alTruthy(efp) &&
		(stringFind(efp, "did not converge", 0) >= 0)) {
		return nil
	} else {
		return "malformed XAO1/XAO7/XIF1/refine-cap check unexpectedly succeeded"
	}
}

// Build the `m0..m<hops-1>` module-alias chain units followed by `mw` (`(struct W (x T<hops-1>))`) and `main-src`.
func xalStR18AliasChainLoop(i int64, hops int64, mainSrc string, acc XalStrList) XalStrList {
	if (i >= hops) {
		lastI := alStr(alWrap((hops - 1)))
		mw := bytesConcat([]any{"(module mw (export W make-w w-x w-p) (import m", lastI, ") (struct W (x T", lastI, ")))"})
		return reverse(alCons(mainSrc, alCons(mw, acc)))
	} else {
		si := alStr(i)
		u := func() any {
			if (i == 0) {
				return "(module m0 (export T0) (type T0 f64))"
			} else {
				sp := alStr(alWrap((i - 1)))
				return bytesConcat([]any{"(module m", si, " (export T", si, ") (import m", sp, ") (type T", si, " T", sp, "))"})
			}
		}()
		return xalStR18AliasChainLoop(alWrap((i + 1)), hops, mainSrc, alCons(u, acc))
	}
}

// Construct a multi-unit manifest with a `hops`-long cross-unit module alias chain feeding `(struct W (x T<hops-1>))`.
func xalStR18AliasChain(hops int64, mainSrc string) XalStrList {
	return xalStR18AliasChainLoop(0, hops, mainSrc, nil)
}

// Round-16/18 cross-unit XAO/XIF1 self-tests on x86-64 AIR and aarch64-linux: cross-unit module imports (diamond, cyclic,
// 3/9/12-hop alias chains, ADT match, defmacro), duplicate module rejection, module privacy + opaque types + colliding
// private ADT tag-base allocation, and concrete effect-annotated fn params + funcall/apply eta-wrapping.
// !caps: (!io !fs !exec !actors !try)
func xalStR16XaoChecks(comp string, qemu string) any {
	tgts := []any{"x86_64-linux", "aarch64-linux"}
	privU0 := "(module m0 (export leak leak2) (data Secret S1 S2) (def leak () -> any (S2)) (def leak2 () -> any (S1))) (import m0) (def get-leak () (leak)) (def get-leak2 () (leak2))"
	privU0Ar := "(module m0 (export leak leak2) (data Secret (S1 (a i64) (b i64)) (S2 (c i64))) (def leak () -> any (S2 99)) (def leak2 () -> any (S1 1 2))) (import m0) (def get-leak () (leak)) (def get-leak2 () (leak2))"
	nireU1 := "(data Nire Red Green)"
	clsU2 := "(def classify (c) (match c (Red 'red) (Green 'green) (_ 'other))) (def main () (list (classify (get-leak)) (classify (get-leak2)) (green-p (get-leak)) (nire-p (get-leak))))"
	return alOr(
		xalStR16Malformed(),
		func() any {
			return alOr(
				xalStXifBuildOn(
					comp,
					"r16 diamond cross-unit module import + raw-f64 struct",
					[]any{
						"(module base (export Real Pt make-pt pt-x pt-y pt-p) (type Real f64) (struct Pt (x Real) (y Real)))",
						"(module left (export add-x) (import base) (def add-x ((p Pt) (dx Real)) -> Real (f64+ (pt-x p) dx)))",
						"(module right (export add-y) (import base) (def add-y ((p Pt) (dy Real)) -> Real (f64+ (pt-y p) dy)))",
						"(import base) (import left) (import right)\n           (def main () (let ((p (make-pt 1.5 2.5)) (fake (vec '__struct_base/pt 1.5 2.5)))\n             (list (pt-p p) (pt-p fake) (add-x p 10.0) (add-y p 20.0) (match p ((Pt a b) (f64+ a b)) (_ -1.0)))))",
					},
					"(t nil 11.5 22.5 4.0)",
					nil,
					tgts,
					qemu,
				),
				func() any {
					return alOr(
						xalStXifBuildOn(
							comp,
							"r16 cyclic cross-unit module imports",
							[]any{
								"(module m0 (export even-p) (import m1) (def even-p ((n i64)) -> bool (if (= n 0) t (odd-p (- n 1)))))",
								"(module m1 (export odd-p) (import m0) (def odd-p ((n i64)) -> bool (if (= n 0) nil (even-p (- n 1)))))",
								"(import m0) (def main () (list (even-p 10) (even-p 11)))",
							},
							"(t nil)",
							nil,
							tgts,
							qemu,
						),
						func() any {
							return alOr(
								xalStXifBuildOn(
									comp,
									"r16 3-hop module alias chain + 1-field raw-f64 struct",
									[]any{
										"(module u0 (export Real) (type Real f64))",
										"(module m1 (export MyR) (import u0) (type MyR Real))",
										"(module m2 (export Wrap make-wrap wrap-x wrap-p) (import m1) (struct Wrap (x MyR)))",
										"(import m2) (def main () (let ((w (make-wrap 3.5)) (fake (vec '__struct_m2/wrap 3.5))) (list (wrap-p w) (wrap-p fake) (wrap-x w))))",
									},
									"(t nil 3.5)",
									nil,
									tgts,
									qemu,
								),
								func() any {
									return alOr(
										xalStXifBuildOn(
											comp,
											"r18 9-hop module alias chain + 1-field raw-f64 struct",
											xalStR18AliasChain(
												9,
												"(import mw) (def main () (let ((w (make-w 3.5)) (fake (vec '__struct_mw/w 3.5))) (list (w-p w) (w-p fake) (w-x w))))",
											),
											"(t nil 3.5)",
											nil,
											tgts,
											qemu,
										),
										func() any {
											return alOr(
												xalStXifBuildOn(
													comp,
													"r18 9-hop module alias chain rejects wrong 2-arg ctor call",
													xalStR18AliasChain(9, "(import mw) (def main () (make-w 3.5 9.25))"),
													"expects 1",
													true,
													tgts,
													qemu,
												),
												func() any {
													return alOr(
														xalStXifBuildOn(
															comp,
															"r18 9-hop module alias chain rejects wrong 2-field struct pattern",
															xalStR18AliasChain(
																9,
																"(import mw) (def main () (match (make-w 3.5) ((W a b) (list a b)) (_ nil)))",
															),
															"match: wrong arity for struct",
															true,
															tgts,
															qemu,
														),
														func() any {
															return alOr(
																xalStXifBuildOn(
																	comp,
																	"r18 12-hop module alias chain + 1-field raw-f64 struct",
																	xalStR18AliasChain(
																		12,
																		"(import mw) (def main () (let ((w (make-w 3.5)) (fake (vec '__struct_mw/w 3.5))) (list (w-p w) (w-p fake) (w-x w))))",
																	),
																	"(t nil 3.5)",
																	nil,
																	tgts,
																	qemu,
																),
																func() any {
																	return alOr(
																		xalStXifBuildOn(
																			comp,
																			"r16 cross-unit imported ADT + defmacro",
																			[]any{
																				"(module m0 (export Color Red Green Blue add2) (data Color Red Green Blue) (defmacro add2 (x) `(+ ,x 2)))",
																				"(import m0 :as c) (def main () (list (c/add2 40) (match (c/Red) (c/Red 1) (c/Green 2) (c/Blue 3))))",
																			},
																			"(42 1)",
																			nil,
																			tgts,
																			qemu,
																		),
																		func() any {
																			return alOr(
																				xalStXifBuildOn(
																					comp,
																					"r16 duplicate module across units rejected",
																					[]any{
																						"(module m (export f) (def f () 1))",
																						"(module m (export g) (def g () 2))",
																						"(def main () (+ (m/f) (m/g)))",
																					},
																					"duplicate module m",
																					true,
																					tgts,
																					qemu,
																				),
																				func() any {
																					return alOr(
																						xalStXifBuildOn(
																							comp,
																							"r16 module private struct ctor/accessor blocked",
																							[]any{
																								"(module m0 (export pub-fn) (struct Secret (x i64)) (def pub-fn () (secret-x (make-secret 42))))",
																								"(def main () (m0/secret-x (m0/make-secret 99)))",
																							},
																							"Unbound variable",
																							true,
																							tgts,
																							qemu,
																						),
																						func() any {
																							return alOr(
																								xalStXifBuildOn(
																									comp,
																									"r16 module private opaque struct pass-through ok",
																									[]any{
																										"(module m0 (export mk-op read-op) (struct Secret (x i64)) (def mk-op ((n i64)) -> Secret (make-secret n)) (def read-op ((s Secret)) -> i64 (secret-x s)))",
																										"(import m0) (def main () (read-op (mk-op 42)))",
																									},
																									"42",
																									nil,
																									tgts,
																									qemu,
																								),
																								func() any {
																									return alOr(
																										xalStXifBuildOn(
																											comp,
																											"r16 module private opaque struct external match blocked",
																											[]any{
																												"(module m0 (export mk-op read-op) (struct Secret (x i64)) (def mk-op ((n i64)) -> Secret (make-secret n)) (def read-op ((s Secret)) -> i64 (secret-x s)))",
																												"(def main () (match (m0/mk-op 42) ((m0/Secret x) x) (_ -1)))",
																											},
																											"unknown pattern head",
																											true,
																											tgts,
																											qemu,
																										),
																										func() any {
																											return alOr(
																												xalStXifBuildOn(
																													comp,
																													"r18 colliding private module ADT vs public ADT (private first, hash 46197)",
																													[]any{privU0, nireU1, clsU2},
																													"(other other nil nil)",
																													nil,
																													tgts,
																													qemu,
																												),
																												func() any {
																													return alOr(
																														xalStXifBuildOn(
																															comp,
																															"r18 colliding private module ADT vs public ADT (public first, private pinned)",
																															[]any{nireU1, privU0, clsU2},
																															"(other other nil nil)",
																															nil,
																															tgts,
																															qemu,
																														),
																														func() any {
																															return alOr(
																																xalStXifBuildOn(
																																	comp,
																																	"r18 colliding private module ADT vs public ADT (differing variant arities)",
																																	[]any{privU0Ar, nireU1, clsU2},
																																	"(other other nil nil)",
																																	nil,
																																	tgts,
																																	qemu,
																																),
																																func() any {
																																	return xalStXifBuildOn(
																																		comp,
																																		"r16 concrete effect fn param + alias + funcall/apply",
																																		[]any{
																																			"(type IoFn (fn (i64) i64 !io))",
																																			"(def run-io ((f IoFn) (x i64)) -> i64 !io (funcall f x))\n           (def (apply1 !e) ((f (fn (i64) i64 !e)) (x i64)) -> i64 !e (funcall f x))",
																																			"(def bump-io ((x i64)) -> i64 !io (if nil (print x) nil) (+ x 1))",
																																			"(def main () -> (list i64) !io (list (run-io bump-io 41) (funcall apply1 bump-io 41) (apply apply1 bump-io (list 41)) (funcall run-io bump-io 41)))",
																																		},
																																		"(42 42 42 42)",
																																		nil,
																																		tgts,
																																		qemu,
																																	)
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
		},
	)
}

// Run reader parity, XAO1 escaping, cache/alias security, AArch64, and end-to-end ELF64 linker self-tests.
// !caps: (!io !fs !exec !actors !try)
func xalRunSelfTestAll(comp string) (any, any) {
	rerr := alOr(
		xalStReaderParity(),
		func() any {
			return alOr(
				xalStNameEscape(),
				func() any {
					return alOr(xalStCacheChecks(), func() any { return xalStA64Tests() })
				},
			)
		},
	)
	if (xalRcCorpusPath() == nil) {
		print("[SKIP] reader-corpus: tests/reader_corpus.aln not found (run from the repo root)")
	}
	print(alCat(func() any { if (rerr == nil) { return "[PASS] " }; return "[FAIL] " }(), "linker reader parity (|...| strings comments vs compiler reader) + XAO1 name escaping + cache identity/reaping + AArch64 XAO7/BTBL/relocs/veneers", func() any { if (rerr == nil) { return "" }; return alCat(": ", rerr) }()))
	ierr := func() any {
		if alTruthy(rerr) {
			return rerr
		} else if ((!(alEqual(comp, ""))) && (xalStatQuiet(comp) == nil)) {
			return alCat("Compiler not found: ", comp)
		} else if ((!(alEqual(comp, ""))) || alTruthy(xalStatQuiet("build/alien-compiler"))) {
			c := func() any { if alEqual(comp, "") { return "build/alien-compiler" }; return comp }()
			err := alOr(xalStXifResolution(c), func() any { return xalStXifT9cCrossUnit(c) })
			if alTruthy(err) {
				return err
			} else {
				_p := print("[PASS] XIF field resolution, Wave-2 aliases, reserved names, untyped cross-unit values and Wave-T9C cross-unit traits/impl coherence (x86-64 AIR)")
				qemu := xalStFindQemu()
				aerr := xalStXifAdtBases(c, qemu)
				if alTruthy(aerr) {
					return aerr
				} else {
					_p2 := func() any {
						if alEqual(qemu, "") {
							print("[PASS] XIF whole-program ADT tag bases across colliding, mutual and chained units (x86-64 AIR run, aarch64-linux built)")
							return print("[SKIP] XIF whole-program ADT tag bases (aarch64-linux run): qemu-aarch64 not found")
						} else {
							return print("[PASS] XIF whole-program ADT tag bases across colliding, mutual and chained units (x86-64 AIR + aarch64-linux)")
						}
					}()
					r16err := xalStR16XaoChecks(c, qemu)
					if alTruthy(r16err) {
						return r16err
					} else if alEqual(qemu, "") {
						print("[PASS] XIF/XAO cross-unit imports, module privacy, concrete effect HOFs and malformed input checks (x86-64 AIR run, aarch64-linux built)")
						print("[SKIP] XIF/XAO cross-unit imports/privacy/effects (aarch64-linux run): qemu-aarch64 not found")
						return nil
					} else {
						print("[PASS] XIF/XAO cross-unit imports, module privacy, concrete effect HOFs and malformed input checks (x86-64 AIR + aarch64-linux)")
						return nil
					}
				}
			}
		} else {
			print("[SKIP] XIF integration: build/alien-compiler not found; pass --compiler")
			return nil
		}
	}()
	if alTruthy(ierr) {
		return nil, ierr
	} else {
		return xalRunSelfTest()
	}
}

// Return the single-line CLI usage string for alien-link.
func xalUsageLine() string {
	return "Usage: alien-link --manifest <file> --out-elf <path> --compiler <path> [--cache-dir <dir>] [--target x86_64-linux|aarch64-linux] [--workers 0..64] [--bss-size N] [--strict-types|--no-typecheck] [--json] | --self-test | --help"
}

// Check whether the leading CLI argument requests help (--help or -h).
func xalHelpArgP(cliArgs XalStrList) bool {
	arg0 := alListHeadOr(cliArgs, "")
	return (alEqual(arg0, "--help") || alEqual(arg0, "-h"))
}

// Exported standalone alien-link entrypoint: parse CLI args, run --self-test or incremental manifest build, and print stats.
// !caps: (!io !fs !exec !actors !try)
func xaCliMain() int64 {
	argv := sysArgv()
	cliArgs := func() any { if (argv == nil) { return nil }; return alTail(argv) }()
	if alTruthy(xalHelpArgP(cliArgs)) {
		print(xalUsageLine())
		return 0
	} else {
		opts, perr := xalParseCli(cliArgs, xalDefaultCliOpts())
		if alTruthy(perr) {
			print(alCat("ERROR: ", perr))
			return 1
		} else if alEq(opts, alSym("help")) {
			print(xalUsageLine())
			return 0
		} else if alTruthy(alAt(opts, 7)) {
			stats, serr := xalRunSelfTestAll(alAt(opts, 2))
			if alTruthy(serr) {
				print(alCat("FAIL: ", serr))
				return 1
			} else {
				print(
					bytesConcat(
						[]any{
							"[PASS] xa_xao_linker self-test: linked ELF64 (",
							alStr(alAt(stats, 1)),
							" B, code=",
							alStr(alAt(stats, 2)),
							" B, data=",
							alStr(alAt(stats, 3)),
							" B, rel32=",
							alStr(alAt(stats, 7)),
							", rel64=",
							alStr(alAt(stats, 8)),
							", exports=",
							alStr(alAt(stats, 6)),
							") executed with exit code 42!",
						},
					),
				)
				return 0
			}
		} else {
			man := alAt(opts, 0)
			outElf := alAt(opts, 1)
			comp := alAt(opts, 2)
			cdir0 := alAt(opts, 3)
			workers := alAt(opts, 4)
			bssSz := alAt(opts, 5)
			asJson := alAt(opts, 6)
			tcMode := alAt(opts, 9)
			target := alAt(opts, 8)
			if (alEqual(man, "") || alEqual(outElf, "") || alEqual(comp, "")) {
				print("ERROR: --manifest, --out-elf, and --compiler are required unless --self-test is set")
				return 1
			} else {
				cdir := func() any { if alEqual(cdir0, "") { return xalPathJoin(xalPathDirname(outElf), ".xao_cache") }; return cdir0 }()
				st, berr := xalBuildManifestTargetTc(man, outElf, comp, cdir, alCons(workers, bssSz), target, tcMode)
				if alTruthy(berr) {
					print(alCat("ERROR: ", berr))
					return 1
				} else {
					if alTruthy(asJson) {
						xalPrintBuildJson(st)
					} else {
						xalPrintBuildText(st)
					}
					return 0
				}
			}
		}
	}
}

