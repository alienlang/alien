// [Alien pure view (go) | 771 fns, 0 structs | 0 effectful]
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
func alVecFromList(xs any) []any {
	if s, ok := xs.([]any); ok {
		out := make([]any, len(s))
		copy(out, s)
		return out
	}
	var out []any
	for p, ok := xs.(AlPair); ok; p, ok = xs.(AlPair) {
		out = append(out, p.Head)
		xs = p.Tail
	}
	return out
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
func alTail(x any) any { return x.(AlPair).Tail }
func alGet(m map[any]any, k any) any { return m[k] }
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

// List of physical register names for target register descriptors and ABI pools.
type XaAirRaRegList = []string

// Canonical sorted ascending deduplicated integer set used by liveness and CFG passes.
type XaAirRaIset = []int64

// Sorted integer position vector used for safepoint, call, and clobber binary searches.
type XaAirRaIntVec = []int64

// Register-name to 0-based index map used by target descriptors.
type XaAirRaRegIdxMap = map[string]int64

// Integer membership set used by worklists and handler must-spill maps.
type XaAirRaIntSet = map[int64]bool

// String/register membership set used for physical register tracking.
type XaAirRaStrSet = map[string]bool

// Integer-to-integer map alias (e.g. block order positions, raw slot sizes).
type XaAirRaIntMap = map[int64]int64

// Pair of fixnum integers (e.g. `[start . end]` live spans and slot tallies).
type XaAirRaIntPair = struct{ Head int64; Tail int64 }

// Map from vreg ID to its `[start . end]` linear live-interval span pair.
type XaAirRaSpanMap = map[int64]XaAirRaIntPair

// Amortized-O(1) two-list FIFO queue `(cons front back)` parameterized by element type.
type XaAirRaQueue[A any] = struct{ Head []A; Tail []A }

// Checked strict-less-than comparator function type for polymorphic sorting.
type XaAirRaCmp[A any] = func(A, A) bool

// Normalizes a list or vector into a vector for O(1) indexed access in RA passes.
func xaAirRaToVec(xs any) []any {
	if vecp(xs) {
		return xs
	} else {
		return xaAirListToVec(xs)
	}
}

// Returns the element count of either a vector or a plain list.
func xaAirRaVlen(v any) int64 {
	if vecp(v) {
		return alLen(v)
	} else {
		return xaListLen(v)
	}
}

// Indexed element lookup that works uniformly over vectors and lists.
func xaAirRaVref(v any, i int64) any {
	if vecp(v) {
		return alVecRef(v, i)
	} else {
		return nth(i, v)
	}
}

// Structural membership predicate over a list using `equal`.
func xaAirRaInListP[A any](x A, xs []A) bool {
	if (xs == nil) {
		return nil
	} else if alEqual(x, alHead(xs)) {
		return true
	} else {
		return xaAirRaInListP(x, alTail(xs))
	}
}

// Prepends an element to a list only if an `equal` entry is not already present.
func xaAirRaAddUnique[A any](x A, xs []A) []A {
	if alTruthy(xaAirRaInListP(x, xs)) {
		return xs
	} else {
		return alCons(x, xs)
	}
}

// Tail-recursively drops all elements `equal` to the target while preserving order.
func xaAirRaFilterNeq[A any](x A, xs []A, acc []A) []A {
	if (xs == nil) {
		return reverse(acc)
	} else if alEqual(x, alHead(xs)) {
		return xaAirRaFilterNeq(x, alTail(xs), acc)
	} else {
		return xaAirRaFilterNeq(x, alTail(xs), alCons(alHead(xs), acc))
	}
}

// Accumulator loop indexing list elements to their 0-based positions for O(1) class lookup.
func xaAirRaMapFromListLoop[A any](xs []A, idx int64, m map[A]int64) map[A]int64 {
	if (xs == nil) {
		return m
	} else {
		return xaAirRaMapFromListLoop(alTail(xs), alWrap((idx + 1)), alPut(m, alHead(xs), idx))
	}
}

// Builds an element-to-index map from a register or symbol list for fast membership tests.
func xaAirRaMapFromList[A any](xs []A) map[A]int64 {
	return xaAirRaMapFromListLoop(xs, 0, map[any]any{})
}

// Inserts every item of a list into a boolean set map used by worklists and checks.
func xaAirRaWlSetLoop[A any](xs []A, m map[A]bool) map[A]bool {
	if (xs == nil) {
		return m
	} else {
		return xaAirRaWlSetLoop(alTail(xs), alPut(m, alHead(xs), true))
	}
}

// Rounds a byte size up to the next multiple of the required stack alignment boundary.
func xaAirRaAlignUp(n int64, align int64) int64 {
	if ((align <= 1) || (n <= 0)) {
		if (n < 0) {
			return 0
		} else {
			return n
		}
	} else {
		rem := alMod(n, align)
		if (rem == 0) {
			return n
		} else {
			return alWrap((n + alWrap((align - rem))))
		}
	}
}

// Fixnum maximum used for extending live-interval endpoints and frame alignment.
func xaAirRaMax2(a int64, b int64) int64 {
	if (a >= b) {
		return a
	} else {
		return b
	}
}

// Fixnum minimum used for tracking earliest live-interval start positions.
func xaAirRaMin2(a int64, b int64) int64 {
	if (a <= b) {
		return a
	} else {
		return b
	}
}

// Two-list FIFO queue: (cons front back)
// Returns true when both front and back stacks of the amortized-O(1) FIFO queue are empty.
func xaAirRaQEmptyP[A any](q XaAirRaQueue[A]) bool {
	return ((alHead(q) == nil) && (alTail(q) == nil))
}

// Enqueues an item at the back of the two-list FIFO worklist queue in O(1).
func xaAirRaQPush[A any](x A, q XaAirRaQueue[A]) XaAirRaQueue[A] {
	return alCons(alHead(q), alCons(x, alTail(q)))
}

// Enqueues every element of a list in order onto the FIFO worklist queue.
func xaAirRaQPushList[A any](xs []A, q XaAirRaQueue[A]) XaAirRaQueue[A] {
	if (xs == nil) {
		return q
	} else {
		return xaAirRaQPushList(alTail(xs), xaAirRaQPush(alHead(xs), q))
	}
}

// Dequeues the head item and returns `(cons item next-queue)`, reversing the back stack when needed.
func xaAirRaQPop[A any](q XaAirRaQueue[A]) struct{ Head A; Tail XaAirRaQueue[A] } {
	front := alHead(q)
	back := alTail(q)
	if (!(front == nil)) {
		return alCons(alHead(front), alCons(alTail(front), back))
	} else {
		nf := reverse(back)
		return alCons(alHead(nf), alCons(alTail(nf), front))
	}
}

// Sorted ascending integer lists (deduplicated)
// Two-pointer merge loop computing the deduplicated union of two sorted integer sets.
func xaAirRaIsetUnionLoop(a XaAirRaIset, b XaAirRaIset, acc XaAirRaIset) XaAirRaIset {
	if (a == nil) {
		return xaRevPrepend(acc, b)
	} else if (b == nil) {
		return xaRevPrepend(acc, a)
	} else {
		x := alHead(a)
		y := alHead(b)
		if (x < y) {
			return xaAirRaIsetUnionLoop(alTail(a), b, alCons(x, acc))
		} else if (x > y) {
			return xaAirRaIsetUnionLoop(a, alTail(b), alCons(y, acc))
		} else {
			return xaAirRaIsetUnionLoop(alTail(a), alTail(b), alCons(x, acc))
		}
	}
}

// Computes the sorted set union of two deduplicated integer lists for dataflow liveness.
func xaAirRaIsetUnion(a XaAirRaIset, b XaAirRaIset) XaAirRaIset {
	if (a == nil) {
		return b
	} else if (b == nil) {
		return a
	} else {
		return xaAirRaIsetUnionLoop(a, b, nil)
	}
}

// Two-pointer merge loop subtracting sorted integer set `b` from `a`.
func xaAirRaIsetDiffLoop(a XaAirRaIset, b XaAirRaIset, acc XaAirRaIset) XaAirRaIset {
	if (a == nil) {
		return reverse(acc)
	} else if (b == nil) {
		return xaRevPrepend(acc, a)
	} else {
		x := alHead(a)
		y := alHead(b)
		if (x < y) {
			return xaAirRaIsetDiffLoop(alTail(a), b, alCons(x, acc))
		} else if (x > y) {
			return xaAirRaIsetDiffLoop(a, alTail(b), acc)
		} else {
			return xaAirRaIsetDiffLoop(alTail(a), alTail(b), acc)
		}
	}
}

// Computes the sorted set difference `a \ b` used for live-out minus block defs/params.
func xaAirRaIsetDiff(a XaAirRaIset, b XaAirRaIset) XaAirRaIset {
	if (a == nil) {
		return nil
	} else if (b == nil) {
		return a
	} else {
		return xaAirRaIsetDiffLoop(a, b, nil)
	}
}

// Merge loop of xa-air-ra-iset-union-diff: `x` the remaining set to keep, `a` the remaining set to filter by the
// sorted set `b`, `out` the reversed result.
func xaAirRaIsetUdLoop(x XaAirRaIset, a XaAirRaIset, b XaAirRaIset, out XaAirRaIset) XaAirRaIset {
	if (a == nil) {
		return xaRevPrepend(out, x)
	} else {
		v := alHead(a)
		if (pairp(b) && (alHead(b) < v)) {
			return xaAirRaIsetUdLoop(x, a, alTail(b), out)
		} else if (pairp(b) && (alHead(b) == v)) {
			return xaAirRaIsetUdLoop(x, alTail(a), alTail(b), out)
		} else if (pairp(x) && (alHead(x) < v)) {
			return xaAirRaIsetUdLoop(alTail(x), a, b, alCons(alHead(x), out))
		} else if (pairp(x) && (alHead(x) == v)) {
			return xaAirRaIsetUdLoop(alTail(x), alTail(a), b, alCons(v, out))
		} else {
			return xaAirRaIsetUdLoop(x, alTail(a), b, alCons(v, out))
		}
	}
}

// Computes `x U (a \ b)` on sorted deduplicated integer sets in one merge pass (the liveness transfer function
// without the intermediate difference list).
func xaAirRaIsetUnionDiff(x XaAirRaIset, a XaAirRaIset, b XaAirRaIset) XaAirRaIset {
	if (a == nil) {
		return x
	} else if (b == nil) {
		return xaAirRaIsetUnion(x, a)
	} else if (x == nil) {
		return xaAirRaIsetDiff(a, b)
	} else {
		return xaAirRaIsetUdLoop(x, a, b, nil)
	}
}

// Linear equality check on canonical sorted integer sets for liveness fixpoint detection.
func xaAirRaIsetEqP(a XaAirRaIset, b XaAirRaIset) bool {
	if ((a == nil) && (b == nil)) {
		return true
	} else if ((a == nil) || (b == nil)) {
		return nil
	} else if (alHead(a) == alHead(b)) {
		return xaAirRaIsetEqP(alTail(a), alTail(b))
	} else {
		return nil
	}
}

// Early-exit membership test on a sorted ascending integer set.
func xaAirRaIsetHasP(a XaAirRaIset, x int64) bool {
	if (a == nil) {
		return nil
	} else if (alHead(a) == x) {
		return true
	} else if (alHead(a) > x) {
		return nil
	} else {
		return xaAirRaIsetHasP(alTail(a), x)
	}
}

// 60-bit fixnum bitmask helpers (valid for element IDs in 0..59)
// Computes bitwise `a & ~b` on 60-bit fixnum bitmasks for fast small-CFG liveness.
func xaAirRaBmAndnot(a int64, b int64) int64 {
	return (a ^ (a & b))
}

// Encodes integer IDs into a 60-bit bitmask, returning `-1` if any ID falls outside `0..59`.
func xaAirRaBmFromListLoop(xs []any, acc int64) int64 {
	if (xs == nil) {
		return acc
	} else {
		x := alHead(xs)
		if ((!numberp(x)) || (x < 0) || (x >= 60)) {
			return -1
		} else {
			return xaAirRaBmFromListLoop(alTail(xs), (acc | alWrap(alShl(1, x))))
		}
	}
}

// Extracts set bit indices from a bitmask into an ascending integer list, skipping 8 zero bits at a time.
func xaAirRaBmToListLoop(m int64, v int64, acc XaAirRaIset) XaAirRaIset {
	if (m == 0) {
		return reverse(acc)
	} else if ((m & 255) == 0) {
		return xaAirRaBmToListLoop(alShr(m, 8), alWrap((v + 8)), acc)
	} else if ((m & 15) == 0) {
		return xaAirRaBmToListLoop(alShr(m, 4), alWrap((v + 4)), acc)
	} else {
		return xaAirRaBmToListLoop(
			alShr(m, 1),
			alWrap((v + 1)),
			func() any { if (!((m & 1) == 0)) { return alCons(v, acc) }; return acc }(),
		)
	}
}

// Conses the set bit indices of bitmask `m`, biased by the current bit offset `v`, onto `acc` and returns it
// unreversed (descending order), for callers that already hold a reversed accumulator.
func xaAirRaBmToListRev(m int64, v int64, acc XaAirRaIset) XaAirRaIset {
	if (m == 0) {
		return acc
	} else if ((m & 255) == 0) {
		return xaAirRaBmToListRev(alShr(m, 8), alWrap((v + 8)), acc)
	} else if ((m & 15) == 0) {
		return xaAirRaBmToListRev(alShr(m, 4), alWrap((v + 4)), acc)
	} else {
		return xaAirRaBmToListRev(
			alShr(m, 1),
			alWrap((v + 1)),
			func() any { if (!((m & 1) == 0)) { return alCons(v, acc) }; return acc }(),
		)
	}
}

// Converts a 60-bit liveness bitmask back into the canonical sorted integer-set list.
func xaAirRaBmToList(m any) XaAirRaIset {
	if ((m == nil) || (m == 0)) {
		return nil
	} else {
		return xaAirRaBmToListLoop(m, 0, nil)
	}
}

// Tail-recursive bottom-up merge sort
// Strict-less-than comparator for ascending integer sorting.
func xaAirRaCmpIntLt(a int64, b int64) bool {
	return (a < b)
}

// Strict-less-than comparator ordering live intervals by start position, breaking ties by vreg ID.
func xaAirRaCmpIvStartLt(a []any, b []any) bool {
	sa := alVecRef(a, 2)
	sb := alVecRef(b, 2)
	if (sa == sb) {
		return (alVecRef(a, 0) < alVecRef(b, 0))
	} else {
		return (sa < sb)
	}
}

// Strict-less-than comparator ordering pairs by their integer `car`.
func xaAirRaCmpPairCarLt(a AlPair, b AlPair) bool {
	return (alHead(a) < alHead(b))
}

// Strict-less-than comparator ordering strings via fast length-first reverse-byte order.
func xaAirRaCmpStrLt(a string, b string) bool {
	return (xaStrCmp(a, b) < 0)
}

// Dispatches strict-less-than comparison for merge sort across ints, interval starts, pairs, and strings.
func xaAirRaCmpLt(cmpKind any, a any, b any) bool {
	if alEq(cmpKind, alSym("int")) {
		return xaAirRaCmpIntLt(a, b)
	} else if alEq(cmpKind, alSym("iv-start")) {
		return xaAirRaCmpIvStartLt(a, b)
	} else if alEq(cmpKind, alSym("pair-car-int")) {
		return xaAirRaCmpPairCarLt(a, b)
	} else if alEq(cmpKind, alSym("str")) {
		return xaAirRaCmpStrLt(a, b)
	} else {
		return nil
	}
}

// Tail-recursive stable merge of two sorted runs under a checked comparator function.
func xaAirRaMsortMergeBy[A any](xs []A, ys []A, lt XaAirRaCmp[A], acc []A) []A {
	if (xs == nil) {
		return xaRevPrepend(acc, ys)
	} else if (ys == nil) {
		return xaRevPrepend(acc, xs)
	} else if alTruthy(lt(alHead(ys), alHead(xs))) {
		return xaAirRaMsortMergeBy(xs, alTail(ys), lt, alCons(alHead(ys), acc))
	} else {
		return xaAirRaMsortMergeBy(alTail(xs), ys, lt, alCons(alHead(xs), acc))
	}
}

// Tail-recursive stable merge of two sorted runs under the selected comparator kind.
func xaAirRaMsortMerge(a []any, b []any, cmpKind any, acc []any) []any {
	if (a == nil) {
		return xaRevPrepend(acc, b)
	} else if (b == nil) {
		return xaRevPrepend(acc, a)
	} else if alTruthy(xaAirRaCmpLt(cmpKind, alHead(b), alHead(a))) {
		return xaAirRaMsortMerge(a, alTail(b), cmpKind, alCons(alHead(b), acc))
	} else {
		return xaAirRaMsortMerge(alTail(a), b, cmpKind, alCons(alHead(a), acc))
	}
}

// Wraps each input element into a singleton run to seed bottom-up merge sort.
func xaAirRaMsortWrap[A any](xs []A, acc [][]A) [][]A {
	if (xs == nil) {
		return reverse(acc)
	} else {
		return xaAirRaMsortWrap(alTail(xs), alCons([]any{alHead(xs)}, acc))
	}
}

// Merges adjacent pairs of sorted runs for one bottom-up merge-sort level using a checked comparator.
func xaAirRaMsortPassBy[A any](runs [][]A, lt XaAirRaCmp[A], acc [][]A) [][]A {
	if (runs == nil) {
		return reverse(acc)
	} else if (alTail(runs) == nil) {
		return reverse(alCons(alHead(runs), acc))
	} else {
		return xaAirRaMsortPassBy(
			alTail(alTail(runs)),
			lt,
			alCons(xaAirRaMsortMergeBy(alHead(runs), alHead(alTail(runs)), lt, nil), acc),
		)
	}
}

// Repeatedly merges runs until a single fully sorted list remains under a checked comparator.
func xaAirRaMsortOuterBy[A any](runs [][]A, lt XaAirRaCmp[A]) []A {
	if (runs == nil) {
		return nil
	} else if (alTail(runs) == nil) {
		return alHead(runs)
	} else {
		return xaAirRaMsortOuterBy(xaAirRaMsortPassBy(runs, lt, nil), lt)
	}
}

// Collects an ascending run (no element less than its predecessor) from `xs` after `prev`, reversed in `acc`;
// returns `(reversed-run . rest)`.
func xaAirRaNatAsc[A any](xs []A, lt XaAirRaCmp[A], prev any, acc []A) AlPair {
	if ((xs == nil) || alTruthy(lt(alHead(xs), prev))) {
		return alCons(acc, xs)
	} else {
		return xaAirRaNatAsc(alTail(xs), lt, alHead(xs), alCons(alHead(xs), acc))
	}
}

// Collects a strictly descending run from `xs` after `prev` (accumulating it in ascending order); returns
// `(ascending-run . rest)`.
func xaAirRaNatDesc[A any](xs []A, lt XaAirRaCmp[A], prev any, acc []A) AlPair {
	if (pairp(xs) && alTruthy(lt(alHead(xs), prev))) {
		return xaAirRaNatDesc(alTail(xs), lt, alHead(xs), alCons(alHead(xs), acc))
	} else {
		return alCons(acc, xs)
	}
}

// Splits `xs` into its maximal natural runs, each ascending (strictly descending runs are reversed, so equal elements
// keep their order), returned in order: nearly sorted input (intervals by start, mostly ascending vreg lists) yields a
// few long runs instead of one singleton run per element.
func xaAirRaNatRuns[A any](xs []A, lt XaAirRaCmp[A], acc [][]A) [][]A {
	if (xs == nil) {
		return reverse(acc)
	} else if (pairp(alTail(xs)) && alTruthy(lt(alHead(alTail(xs)), alHead(xs)))) {
		r := xaAirRaNatDesc(alTail(xs), lt, alHead(xs), []any{alHead(xs)})
		return xaAirRaNatRuns(alTail(r), lt, alCons(alHead(r), acc))
	} else {
		r := xaAirRaNatAsc(alTail(xs), lt, alHead(xs), []any{alHead(xs)})
		return xaAirRaNatRuns(alTail(r), lt, alCons(reverse(alHead(r)), acc))
	}
}

// Collects an ascending run of pairs by integer `car` from `xs` after car `prev`, reversed in `acc`;
// returns `(reversed-run . rest)`.
func xaAirRaCsortAsc(xs any, prev any, acc any) any {
	if ((xs == nil) || (alHead(alHead(xs)) < prev)) {
		return alCons(acc, xs)
	} else {
		return xaAirRaCsortAsc(alTail(xs), alHead(alHead(xs)), alCons(alHead(xs), acc))
	}
}

// Collects a strictly descending run of pairs by integer `car` (accumulated ascending); returns `(run . rest)`.
func xaAirRaCsortDesc(xs any, prev any, acc any) any {
	if (pairp(xs) && (alHead(alHead(xs)) < prev)) {
		return xaAirRaCsortDesc(alTail(xs), alHead(alHead(xs)), alCons(alHead(xs), acc))
	} else {
		return alCons(acc, xs)
	}
}

// Natural runs of a pair list by integer `car`, each ascending, in order.
func xaAirRaCsortRuns(xs any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else if (pairp(alTail(xs)) && (alHead(alHead(alTail(xs))) < alHead(alHead(xs)))) {
		r := xaAirRaCsortDesc(alTail(xs), alHead(alHead(xs)), []any{alHead(xs)})
		return xaAirRaCsortRuns(alTail(r), alCons(alHead(r), acc))
	} else {
		r := xaAirRaCsortAsc(alTail(xs), alHead(alHead(xs)), []any{alHead(xs)})
		return xaAirRaCsortRuns(alTail(r), alCons(reverse(alHead(r)), acc))
	}
}

// Stable merge of two pair lists ascending by integer `car` (ties keep `a` first).
func xaAirRaCsortMerge(a any, b any, acc any) any {
	if (a == nil) {
		return xaRevPrepend(acc, b)
	} else if (b == nil) {
		return xaRevPrepend(acc, a)
	} else if (alHead(alHead(b)) < alHead(alHead(a))) {
		return xaAirRaCsortMerge(a, alTail(b), alCons(alHead(b), acc))
	} else {
		return xaAirRaCsortMerge(alTail(a), b, alCons(alHead(a), acc))
	}
}

// One pairwise merge pass over the runs.
func xaAirRaCsortPass(runs any, acc any) any {
	if (runs == nil) {
		return reverse(acc)
	} else if (alTail(runs) == nil) {
		return reverse(alCons(alHead(runs), acc))
	} else {
		return xaAirRaCsortPass(
			alTail(alTail(runs)),
			alCons(xaAirRaCsortMerge(alHead(runs), alHead(alTail(runs)), nil), acc),
		)
	}
}

// Merges the runs until one remains.
func xaAirRaCsortOuter(runs any) any {
	if (alTail(runs) == nil) {
		return alHead(runs)
	} else {
		return xaAirRaCsortOuter(xaAirRaCsortPass(runs, nil))
	}
}

// Stable natural merge sort of pairs by integer `car`, specialized (no comparator call) for the interval walk's
// vid-keyed hint events.
func xaAirRaSortCar(xs any) any {
	if ((xs == nil) || (alTail(xs) == nil)) {
		return xs
	} else {
		return xaAirRaCsortOuter(xaAirRaCsortRuns(xs, nil))
	}
}

// Drops the leading events of `vid`.
func xaAirRaEvDropEq(evs any, vid any) any {
	if (pairp(evs) && (alHead(alHead(evs)) == vid)) {
		return xaAirRaEvDropEq(alTail(evs), vid)
	} else {
		return evs
	}
}

// Value of the first leading event of `vid`, or nil.
func xaAirRaEvFirst(evs any, vid any) any {
	if (pairp(evs) && (alHead(alHead(evs)) == vid)) {
		return alTail(alHead(evs))
	} else {
		return nil
	}
}

// Folds the leading tied-hint events of `vid` in program order: `(vid . src)` (a tied def) sets the hint, `(vid src)`
// (a pure copy) sets it only while unset.
func xaAirRaEvTied(evs any, vid any, acc any) any {
	if (pairp(evs) && (alHead(alHead(evs)) == vid)) {
		x := alTail(alHead(evs))
		return xaAirRaEvTied(
			alTail(evs),
			vid,
			func() any { if pairp(x) { return func() any { if (acc == nil) { return alHead(x) }; return acc }() }; return x }(),
		)
	} else {
		return acc
	}
}

// Folds the leading partner events of `vid` in program order into a list of distinct partners (newest first).
func xaAirRaEvUniq(evs any, vid any, acc any) any {
	if (pairp(evs) && (alHead(alHead(evs)) == vid)) {
		return xaAirRaEvUniq(alTail(evs), vid, xaAirRaAddUnique(alTail(alHead(evs)), acc))
	} else {
		return acc
	}
}

// Stable, polymorphic tail-recursive natural merge sort parameterized by a checked comparator (adjacent natural runs
// merge pairwise until one remains).
func xaAirRaSortBy[A any](xs []A, lt XaAirRaCmp[A]) []A {
	if ((xs == nil) || (alTail(xs) == nil)) {
		return xs
	} else {
		return xaAirRaMsortOuterBy(xaAirRaNatRuns(xs, lt, nil), lt)
	}
}

// Merge intervals by (start, vreg ID), keeping the left run first on exact ties. This is the hot merge
// path; avoid dispatching a comparator closure for each pair of interval heads.
// local
func xaAirRaIvsortMerge(a []any, b []any, acc []any) []any {
	if (a == nil) {
		return xaRevPrepend(acc, b)
	} else if (b == nil) {
		return xaRevPrepend(acc, a)
	} else {
		av := alHead(a)
		bv := alHead(b)
		ap := alVecRef(av, 2)
		bp := alVecRef(bv, 2)
		if ((bp < ap) || ((bp == ap) && (alVecRef(bv, 0) < alVecRef(av, 0)))) {
			return xaAirRaIvsortMerge(a, alTail(b), alCons(bv, acc))
		} else {
			return xaAirRaIvsortMerge(alTail(a), b, alCons(av, acc))
		}
	}
}

// Collects an ascending run of intervals (none ordered before its predecessor by (start, vreg ID), the order of
// xa-air-ra-cmp-iv-start-lt) from `xs` after `prev`, reversed in `acc`; returns `(reversed-run . rest)`.
// local
func xaAirRaIvsortAsc(xs any, prev any, sp int64, acc any) any {
	if (xs == nil) {
		return alCons(acc, xs)
	} else {
		x := alHead(xs)
		sx := alVecRef(x, 2)
		if ((sx < sp) || ((sx == sp) && (alVecRef(x, 0) < alVecRef(prev, 0)))) {
			return alCons(acc, xs)
		} else {
			return xaAirRaIvsortAsc(alTail(xs), x, sx, alCons(x, acc))
		}
	}
}

// Collects a strictly descending run of intervals by (start, vreg ID) (accumulated ascending); returns `(run . rest)`.
// local
func xaAirRaIvsortDesc(xs any, prev any, sp int64, acc any) any {
	if (xs == nil) {
		return alCons(acc, xs)
	} else {
		x := alHead(xs)
		sx := alVecRef(x, 2)
		if ((sx < sp) || ((sx == sp) && (alVecRef(x, 0) < alVecRef(prev, 0)))) {
			return xaAirRaIvsortDesc(alTail(xs), x, sx, alCons(x, acc))
		} else {
			return alCons(acc, xs)
		}
	}
}

// Natural ascending runs of an interval list by (start, vreg ID), in order: xa-air-ra-nat-runs specialized to the
// interval order so the hot interval sort makes no comparator call per element.
func xaAirRaIvsortRuns(xs any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else {
		x0 := alHead(xs)
		rest := alTail(xs)
		s0 := alVecRef(x0, 2)
		if (pairp(rest) &&
			alTruthy(func() any {
				x1 := alHead(rest)
				s1 := alVecRef(x1, 2)
				return ((s1 < s0) || ((s1 == s0) && (alVecRef(x1, 0) < alVecRef(x0, 0))))
			}())) {
			r := xaAirRaIvsortDesc(rest, x0, s0, []any{x0})
			return xaAirRaIvsortRuns(alTail(r), alCons(alHead(r), acc))
		} else {
			r := xaAirRaIvsortAsc(rest, x0, s0, []any{x0})
			return xaAirRaIvsortRuns(alTail(r), alCons(reverse(alHead(r)), acc))
		}
	}
}

// Merges adjacent pairs of sorted runs for one bottom-up merge-sort level.
func xaAirRaMsortPass(runs []any, cmpKind any, acc []any) []any {
	if (runs == nil) {
		return reverse(acc)
	} else if (alTail(runs) == nil) {
		return reverse(alCons(alHead(runs), acc))
	} else {
		a := alHead(runs)
		tail := alTail(runs)
		b := alHead(tail)
		ab := func() any { if alEq(cmpKind, alSym("iv-start")) { return xaAirRaIvsortMerge(a, b, nil) }; return xaAirRaMsortMerge(a, b, cmpKind, nil) }()
		return xaAirRaMsortPass(alTail(tail), cmpKind, alCons(ab, acc))
	}
}

// Repeatedly merges runs until a single fully sorted list remains.
func xaAirRaMsortOuter(runs []any, cmpKind any) []any {
	if (runs == nil) {
		return nil
	} else if (alTail(runs) == nil) {
		return alHead(runs)
	} else {
		return xaAirRaMsortOuter(xaAirRaMsortPass(runs, cmpKind, nil), cmpKind)
	}
}

// Stable, tail-recursive bottom-up merge sort used to order intervals and integer sets.
func xaAirRaSort(xs []any, cmpKind any) []any {
	if ((xs == nil) || (alTail(xs) == nil)) {
		return xs
	} else if alEq(cmpKind, alSym("int")) {
		return xaAirRaSortBy(xs, xaAirRaCmpIntLt)
	} else if alEq(cmpKind, alSym("iv-start")) {
		return xaAirRaMsortOuter(xaAirRaIvsortRuns(xs, nil), cmpKind)
	} else if alEq(cmpKind, alSym("pair-car-int")) {
		return xaAirRaSortBy(xs, xaAirRaCmpPairCarLt)
	} else if alEq(cmpKind, alSym("str")) {
		return xaAirRaSortBy(xs, xaAirRaCmpStrLt)
	} else {
		return xaAirRaMsortOuter(xaAirRaMsortWrap(xs, nil), cmpKind)
	}
}

// Collapses adjacent duplicate integers in an already-sorted list.
func xaAirRaDedupSortedIntLoop(xs XaAirRaIset, prev int64, hasPrev bool, acc XaAirRaIset) XaAirRaIset {
	if (xs == nil) {
		return reverse(acc)
	} else {
		x := alHead(xs)
		if (alTruthy(hasPrev) && (x == prev)) {
			return xaAirRaDedupSortedIntLoop(alTail(xs), prev, hasPrev, acc)
		} else {
			return xaAirRaDedupSortedIntLoop(alTail(xs), x, true, alCons(x, acc))
		}
	}
}

// Collects an ascending (non-decreasing) integer run from `xs` after `prev`, reversed in `acc`; returns
// `(reversed-run . rest)`.
func xaAirRaIsortAsc(xs any, prev any, acc any) any {
	if ((xs == nil) || (alHead(xs) < prev)) {
		return alCons(acc, xs)
	} else {
		return xaAirRaIsortAsc(alTail(xs), alHead(xs), alCons(alHead(xs), acc))
	}
}

// Collects a strictly descending integer run (accumulated ascending); returns `(run . rest)`.
func xaAirRaIsortDesc(xs any, prev any, acc any) any {
	if (pairp(xs) && (alHead(xs) < prev)) {
		return xaAirRaIsortDesc(alTail(xs), alHead(xs), alCons(alHead(xs), acc))
	} else {
		return alCons(acc, xs)
	}
}

// Natural ascending runs of an integer list, in order.
func xaAirRaIsortRuns(xs any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else if (pairp(alTail(xs)) && (alHead(alTail(xs)) < alHead(xs))) {
		r := xaAirRaIsortDesc(alTail(xs), alHead(xs), []any{alHead(xs)})
		return xaAirRaIsortRuns(alTail(r), alCons(alHead(r), acc))
	} else {
		r := xaAirRaIsortAsc(alTail(xs), alHead(xs), []any{alHead(xs)})
		return xaAirRaIsortRuns(alTail(r), alCons(reverse(alHead(r)), acc))
	}
}

// Merge of two ascending integer lists.
func xaAirRaIsortMerge(a any, b any, acc any) any {
	if (a == nil) {
		return xaRevPrepend(acc, b)
	} else if (b == nil) {
		return xaRevPrepend(acc, a)
	} else if (alHead(b) < alHead(a)) {
		return xaAirRaIsortMerge(a, alTail(b), alCons(alHead(b), acc))
	} else {
		return xaAirRaIsortMerge(alTail(a), b, alCons(alHead(a), acc))
	}
}

// One pairwise merge pass over integer runs.
func xaAirRaIsortPass(runs any, acc any) any {
	if (runs == nil) {
		return reverse(acc)
	} else if (alTail(runs) == nil) {
		return reverse(alCons(alHead(runs), acc))
	} else {
		return xaAirRaIsortPass(
			alTail(alTail(runs)),
			alCons(xaAirRaIsortMerge(alHead(runs), alHead(alTail(runs)), nil), acc),
		)
	}
}

// Merges integer runs until one remains.
func xaAirRaIsortOuter(runs any) any {
	if (alTail(runs) == nil) {
		return alHead(runs)
	} else {
		return xaAirRaIsortOuter(xaAirRaIsortPass(runs, nil))
	}
}

// Ascending natural merge sort of an integer list, specialized (no comparator call) for vreg sets.
func xaAirRaIsort(xs any) any {
	if ((xs == nil) || (alTail(xs) == nil)) {
		return xs
	} else {
		return xaAirRaIsortOuter(xaAirRaIsortRuns(xs, nil))
	}
}

// Canonicalizes an arbitrary integer list into a sorted, deduplicated integer set.
func xaAirRaIsetFromList(xs XaAirRaIset) XaAirRaIset {
	if (xs == nil) {
		return nil
	} else {
		return xaAirRaDedupSortedIntLoop(xaAirRaIsort(xs), 0, nil, nil)
	}
}

// Iterative tail-recursive skew min-heap: node = (vec key val left right)
// Min-heap ordering comparator breaking key ties deterministically on numeric values.
func xaAirRaHeapLt(k1 int64, v1 any, k2 int64, v2 any) bool {
	if (k1 == k2) {
		if (numberp(v1) && numberp(v2)) {
			return (v1 < v2)
		} else {
			panic("non-exhaustive")
		}
	} else {
		return (k1 < k2)
	}
}

// Rebuilds skew-heap nodes along the merge spine while swapping children to preserve amortized balance.
func xaAirRaHeapUp(acc any, stk []any) any {
	if (stk == nil) {
		return acc
	} else {
		fr := alHead(stk)
		return xaAirRaHeapUp([]any{alVecRef(fr, 0), alVecRef(fr, 1), acc, alVecRef(fr, 2)}, alTail(stk))
	}
}

// Iteratively descends the right spines of two skew heaps onto an explicit continuation stack.
func xaAirRaHeapDown(h1 any, h2 any, stk []any) any {
	if (h1 == nil) {
		return xaAirRaHeapUp(h2, stk)
	} else if (h2 == nil) {
		return xaAirRaHeapUp(h1, stk)
	} else if alTruthy(xaAirRaHeapLt(alVecRef(h1, 0), alVecRef(h1, 1), alVecRef(h2, 0), alVecRef(h2, 1))) {
		return xaAirRaHeapDown(
			alVecRef(h1, 3),
			h2,
			alCons([]any{alVecRef(h1, 0), alVecRef(h1, 1), alVecRef(h1, 2)}, stk),
		)
	} else {
		return xaAirRaHeapDown(
			h1,
			alVecRef(h2, 3),
			alCons([]any{alVecRef(h2, 0), alVecRef(h2, 1), alVecRef(h2, 2)}, stk),
		)
	}
}

// Merges two skew min-heaps in amortized O(log n) for spill-slot expiration and recycling.
func xaAirRaHeapMerge(h1 any, h2 any) any {
	if (h1 == nil) {
		return h2
	} else if (h2 == nil) {
		return h1
	} else {
		return xaAirRaHeapDown(h1, h2, nil)
	}
}

// Inserts a `(key, val)` entry into the skew min-heap by merging a singleton node.
func xaAirRaHeapPush(h any, k int64, v any) []any {
	return xaAirRaHeapMerge(h, []any{k, v, nil, nil})
}

// Reads the minimum key at the root of a non-empty skew min-heap.
func xaAirRaHeapMinKey(h []any) int64 {
	return alVecRef(h, 0)
}

// Reads the payload value associated with the root of a non-empty skew min-heap.
func xaAirRaHeapMinVal(h []any) any {
	return alVecRef(h, 1)
}

// Removes the minimum root node by merging its left and right sub-heaps.
func xaAirRaHeapPop(h []any) any {
	return xaAirRaHeapMerge(alVecRef(h, 2), alVecRef(h, 3))
}

// Binary search on sorted int vector: returns t iff any x in v satisfies lo < x < hi
func xaAirRaVecAnyBetweenLoop(v XaAirRaIntVec, lo int64, hi int64, l int64, r int64) bool {
	if (l > r) {
		return nil
	} else {
		mid := alShr(alWrap((l + r)), 1)
		x := alVecRef(v, mid)
		if (x <= lo) {
			return xaAirRaVecAnyBetweenLoop(v, lo, hi, alWrap((mid + 1)), r)
		} else if (x >= hi) {
			return xaAirRaVecAnyBetweenLoop(v, lo, hi, l, alWrap((mid - 1)))
		} else {
			return true
		}
	}
}

// Entry point checking via binary search whether any sorted position lies strictly inside `(lo, hi)`.
// Used to detect safepoint, call, and register-clobber crossings over a live interval.
func xaAirRaVecAnyBetweenP(v any, lo int64, hi int64) bool {
	if ((v == nil) || (alLen(v) == 0) || (alWrap((lo + 1)) >= hi)) {
		return nil
	} else {
		return xaAirRaVecAnyBetweenLoop(v, lo, hi, 0, alWrap((alLen(v) - 1)))
	}
}

// Binary search over sorted int vector index range [l, r): index of the first element strictly greater than `x`
// (`r` when none is).
func xaAirRaVecFirstGt(v XaAirRaIntVec, x int64, l int64, r int64) int64 {
	if (l >= r) {
		return l
	} else {
		mid := alShr(alWrap((l + r)), 1)
		if (alVecRef(v, mid) <= x) {
			return xaAirRaVecFirstGt(v, x, alWrap((mid + 1)), r)
		} else {
			return xaAirRaVecFirstGt(v, x, l, mid)
		}
	}
}

// Membership test on a sorted int vector (nil or empty vectors contain nothing).
func xaAirRaVecHasP(v any, x int64) bool {
	if ((v == nil) || (alLen(v) == 0)) {
		return nil
	} else {
		k := xaAirRaVecFirstGt(v, alWrap((x - 1)), 0, alLen(v))
		return ((k < alLen(v)) && (alVecRef(v, k) == x))
	}
}

// Constructs a target register descriptor with pre-indexed class maps and combined unprotected pools, plus the
// register numbering the linear scan works in (slots 23..27: index -> name vector, name -> index map, caller-saved
// mask, and the nine candidate pools as index lists with their masks, see xa-air-ra-lx-cand-code).
func xaAirRaMkTarget(name string, root XaAirRaRegList, rawsave XaAirRaRegList, scratch XaAirRaRegList, fp XaAirRaRegList, fpsave XaAirRaRegList, pinned XaAirRaRegList, reserved XaAirRaRegList, stackAlign int64, args XaAirRaRegList, rets XaAirRaRegList) []any {
	names := xaAppendFast(root, xaAppendFast(rawsave, xaAppendFast(scratch, xaAppendFast(fp, fpsave))))
	_lim := func() any { if (xaListLen(names) > 60) { return func() any { panic(alCat("air-ra: more than 60 allocatable registers on ", name)) }() }; return nil }()
	idxM := xaAirRaMapFromList(names)
	pools := []any{
		root,
		xaAppendFast(scratch, root),
		rawsave,
		xaAppendFast(rawsave, root),
		xaAppendFast(scratch, rawsave),
		xaAppendFast(xaAppendFast(scratch, rawsave), root),
		fpsave,
		xaAppendFast(fp, fpsave),
		fp,
	}
	ipools := xaAirRaTgtIdxPools(pools, idxM, nil)
	return []any{
		alSym("ra-target"),
		name,
		root,
		rawsave,
		scratch,
		fp,
		fpsave,
		pinned,
		reserved,
		stackAlign,
		args,
		rets,
		xaAirRaMapFromList(root),
		xaAirRaMapFromList(rawsave),
		xaAirRaMapFromList(scratch),
		xaAirRaMapFromList(fp),
		xaAirRaMapFromList(fpsave),
		xaAirRaMapFromList(pinned),
		xaAirRaMapFromList(reserved),
		xaAppendFast(scratch, root),
		xaAppendFast(scratch, rawsave),
		xaAppendFast(fp, fpsave),
		xaAppendFast(scratch, fp),
		xaAirListToVec(names),
		idxM,
		xaAirRaTgtIdxMask(xaAppendFast(scratch, fp), idxM, 0),
		xaAirListToVec(ipools),
		xaAirListToVec(xaAirRaTgtPoolMasks(ipools, nil)),
	}
}

// Register indices of every name list in `pools`, in order (names outside the numbering are dropped).
func xaAirRaTgtIdxPools(pools any, idxM any, acc any) any {
	if (pools == nil) {
		return reverse(acc)
	} else {
		return xaAirRaTgtIdxPools(
			alTail(pools),
			idxM,
			alCons(xaAirRaTgtIdxList(alHead(pools), idxM, nil), acc),
		)
	}
}

// Register indices of a name list, in order.
func xaAirRaTgtIdxList(regs any, idxM any, acc any) any {
	if (regs == nil) {
		return reverse(acc)
	} else {
		i := alGet(idxM, alHead(regs))
		return xaAirRaTgtIdxList(
			alTail(regs),
			idxM,
			func() any { if (i == nil) { return acc }; return alCons(i, acc) }(),
		)
	}
}

// Fixnum register mask of a name list.
func xaAirRaTgtIdxMask(regs any, idxM any, acc any) any {
	if (regs == nil) {
		return acc
	} else {
		i := alGet(idxM, alHead(regs))
		return xaAirRaTgtIdxMask(
			alTail(regs),
			idxM,
			func() any { if (i == nil) { return acc }; return (acc | alWrap(alShl(1, i))) }(),
		)
	}
}

// Fixnum masks of index lists.
func xaAirRaTgtPoolMasks(ipools any, acc any) any {
	if (ipools == nil) {
		return reverse(acc)
	} else {
		return xaAirRaTgtPoolMasks(alTail(ipools), alCons(xaAirRaIdxListMask(alHead(ipools), 0), acc))
	}
}

// Fixnum mask of a register index list.
func xaAirRaIdxListMask(xs any, acc any) any {
	if (xs == nil) {
		return acc
	} else {
		return xaAirRaIdxListMask(alTail(xs), (acc | alWrap(alShl(1, alHead(xs)))))
	}
}

// Accessor for the target architecture name (e.g. `"x86-64"` or `"aarch64"`).
func xaAirRaTgtName(tgt []any) string {
	return alVecRef(tgt, 1)
}

// Accessor for callee-saved GPRs scanned as GC roots across safepoints.
func xaAirRaTgtRoot(tgt []any) XaAirRaRegList {
	return alVecRef(tgt, 2)
}

// Accessor for callee-saved GPRs reserved for raw non-GC integers across calls/safepoints.
func xaAirRaTgtRawsave(tgt []any) XaAirRaRegList {
	return alVecRef(tgt, 3)
}

// Accessor for caller-saved GPRs clobbered across calls and safepoints.
func xaAirRaTgtScratch(tgt []any) XaAirRaRegList {
	return alVecRef(tgt, 4)
}

// Accessor for caller-saved FP/SIMD registers clobbered across calls and safepoints.
func xaAirRaTgtFp(tgt []any) XaAirRaRegList {
	return alVecRef(tgt, 5)
}

// Accessor for callee-saved FP registers preserved across calls and safepoints.
func xaAirRaTgtFpsave(tgt []any) XaAirRaRegList {
	return alVecRef(tgt, 6)
}

// Accessor for ABI/runtime-pinned registers (e.g. heap/frame/stack pointers) never allocatable.
func xaAirRaTgtPinned(tgt []any) XaAirRaRegList {
	return alVecRef(tgt, 7)
}

// Accessor for dedicated scratch registers reserved for parallel-copy cycle breaking and fixups.
func xaAirRaTgtReserved(tgt []any) XaAirRaRegList {
	return alVecRef(tgt, 8)
}

// Accessor for the target's minimum stack frame alignment in bytes (8 on x86-64, 16 on AArch64).
func xaAirRaTgtStackAlign(tgt []any) int64 {
	return alVecRef(tgt, 9)
}

// Accessor for the ordered integer ABI argument registers used when lowering call uses.
func xaAirRaTgtArgs(tgt []any) XaAirRaRegList {
	return alVecRef(tgt, 10)
}

// Accessor for the ordered integer ABI return registers used when lowering call/ret defs.
func xaAirRaTgtRets(tgt []any) XaAirRaRegList {
	return alVecRef(tgt, 11)
}

// Accessor for the pre-concatenated `scratch + root` register pool for non-crossing GC values.
func xaAirRaTgtValUnprot(tgt []any) XaAirRaRegList {
	return alVecRef(tgt, 19)
}

// Accessor for the pre-concatenated `scratch + rawsave` register pool for non-crossing raw ints.
func xaAirRaTgtRawUnprot(tgt []any) XaAirRaRegList {
	return alVecRef(tgt, 20)
}

// Accessor for the pre-concatenated `fp + fpsave` register pool for non-crossing FP values.
func xaAirRaTgtFpUnprot(tgt []any) XaAirRaRegList {
	return alVecRef(tgt, 21)
}

// Accessor for the pre-concatenated `scratch + fp` caller-saved register clobber list.
func xaAirRaTgtAllCaller(tgt []any) XaAirRaRegList {
	return alVecRef(tgt, 22)
}

// Accessor for the allocatable register names by linear-scan register index (root, rawsave, scratch, fp, fpsave).
func xaAirRaTgtRegNames(tgt []any) []any {
	return alVecRef(tgt, 23)
}

// Accessor for the register name -> linear-scan index map.
func xaAirRaTgtRegIdxMap(tgt []any) any {
	return alVecRef(tgt, 24)
}

// Accessor for the fixnum mask of the caller-saved registers (scratch and fp) a call or default safepoint clobbers.
func xaAirRaTgtCallerMask(tgt []any) int64 {
	return alVecRef(tgt, 25)
}

// Accessor for the nine candidate pools as register index lists (see xa-air-ra-lx-cand-code for the numbering).
func xaAirRaTgtIdxPoolsVec(tgt []any) []any {
	return alVecRef(tgt, 26)
}

// Accessor for the fixnum masks of the nine candidate pools.
func xaAirRaTgtPoolMaskVec(tgt []any) []any {
	return alVecRef(tgt, 27)
}

// O(1) predicate testing whether a physical register belongs to the target's GC root class.
func xaAirRaTgtIsRootP(tgt []any, r any) bool {
	return alHas(alVecRef(tgt, 12), r)
}

// O(1) predicate testing whether a physical register belongs to the callee-saved raw GPR class.
func xaAirRaTgtIsRawsaveP(tgt []any, r any) bool {
	return alHas(alVecRef(tgt, 13), r)
}

// O(1) predicate testing whether a physical register belongs to the caller-saved GPR class.
func xaAirRaTgtIsScratchP(tgt []any, r any) bool {
	return alHas(alVecRef(tgt, 14), r)
}

// O(1) predicate testing whether a physical register belongs to the caller-saved FP/SIMD class.
func xaAirRaTgtIsFpP(tgt []any, r any) bool {
	return alHas(alVecRef(tgt, 15), r)
}

// O(1) predicate testing whether a physical register belongs to the callee-saved FP class.
func xaAirRaTgtIsFpsaveP(tgt []any, r any) bool {
	return alHas(alVecRef(tgt, 16), r)
}

// O(1) predicate testing whether a physical register is runtime-pinned and forbidden to RA.
func xaAirRaTgtIsPinnedP(tgt []any, r any) bool {
	return alHas(alVecRef(tgt, 17), r)
}

// O(1) predicate testing whether a physical register is reserved for lowering temporaries.
func xaAirRaTgtIsReservedP(tgt []any, r any) bool {
	return alHas(alVecRef(tgt, 18), r)
}

// Classifies a physical register name into its target register class symbol for legality checks.
func xaAirRaTgtRegClass(tgt []any, r any) AlSym {
	if alTruthy(xaAirRaTgtIsRootP(tgt, r)) {
		return alSym("root")
	} else if alTruthy(xaAirRaTgtIsRawsaveP(tgt, r)) {
		return alSym("rawsave")
	} else if alTruthy(xaAirRaTgtIsScratchP(tgt, r)) {
		return alSym("scratch")
	} else if alTruthy(xaAirRaTgtIsFpP(tgt, r)) {
		return alSym("fp")
	} else if alTruthy(xaAirRaTgtIsFpsaveP(tgt, r)) {
		return alSym("fpsave")
	} else if alTruthy(xaAirRaTgtIsPinnedP(tgt, r)) {
		return alSym("pinned")
	} else if alTruthy(xaAirRaTgtIsReservedP(tgt, r)) {
		return alSym("reserved")
	} else {
		return alSym("unknown")
	}
}

// Defines the x86-64 target register descriptor (root `rbx/r14/r15`, pinned `r12/r13/rbp/rsp`, reserved `r11`).
func xaAirRaTargetX64() any {
	return xaAirRaMkTarget(
		"x86-64",
		[]any{"rbx", "r14", "r15"},
		nil,
		[]any{"rax", "rcx", "rdx", "rsi", "rdi", "r8", "r9", "r10"},
		[]any{
			"xmm0",
			"xmm1",
			"xmm2",
			"xmm3",
			"xmm4",
			"xmm5",
			"xmm6",
			"xmm7",
			"xmm8",
			"xmm9",
			"xmm10",
			"xmm11",
			"xmm12",
			"xmm13",
			"xmm14",
			"xmm15",
		},
		nil,
		[]any{"r12", "r13", "rbp", "rsp"},
		[]any{"r11"},
		8,
		[]any{"rdi", "rsi", "rdx", "rcx", "r8", "r9"},
		[]any{"rax", "rdx", "rcx", "r8"},
	)
}

// Defines the x86-64 r15-pinned-TC descriptor (x86-64 Android: root `rbx/r14`, pinned `r12/r13/r15/rbp/rsp`).
func xaAirRaTargetX64R15() any {
	return xaAirRaMkTarget(
		"x86-64",
		[]any{"rbx", "r14"},
		nil,
		[]any{"rax", "rcx", "rdx", "rsi", "rdi", "r8", "r9", "r10"},
		[]any{
			"xmm0",
			"xmm1",
			"xmm2",
			"xmm3",
			"xmm4",
			"xmm5",
			"xmm6",
			"xmm7",
			"xmm8",
			"xmm9",
			"xmm10",
			"xmm11",
			"xmm12",
			"xmm13",
			"xmm14",
			"xmm15",
		},
		nil,
		[]any{"r12", "r13", "r15", "rbp", "rsp"},
		[]any{"r11"},
		8,
		[]any{"rdi", "rsi", "rdx", "rcx", "r8", "r9"},
		[]any{"rax", "rdx", "rcx", "r8"},
	)
}

// Defines the Windows x64 descriptor (root `rbx/r14`, pinned `r12/r13/r15/rbp/rsp`, volatile FP `xmm0..xmm5` only).
func xaAirRaTargetWin64() any {
	return xaAirRaMkTarget(
		"x86-64",
		[]any{"rbx", "r14"},
		nil,
		[]any{"rax", "rcx", "rdx", "rsi", "rdi", "r8", "r9", "r10"},
		[]any{"xmm0", "xmm1", "xmm2", "xmm3", "xmm4", "xmm5"},
		nil,
		[]any{"r12", "r13", "r15", "rbp", "rsp"},
		[]any{"r11"},
		8,
		[]any{"rdi", "rsi", "rdx", "rcx", "r8", "r9"},
		[]any{"rax", "rdx", "rcx", "r8"},
	)
}

// Select the appropriate x86-64 RA target descriptor for a canonical target descriptor (or nil for default Linux).
func xaAirRaTargetForX64Td(td any) any {
	if ((!(td == nil)) && alTruthy(xaTgtWin64AbiP(td))) {
		return xaAirRaTargetWin64()
	} else if ((!(td == nil)) && alTruthy(xaTgtTcR15P(td))) {
		return xaAirRaTargetX64R15()
	} else {
		return xaAirRaTargetX64()
	}
}

// Defines the AArch64 target register descriptor (root `x19..x22`, rawsave `x23..x25`, fpsave `d8..d15`, reserved `x16/x17`).
func xaAirRaTargetA64() any {
	return xaAirRaMkTarget(
		"aarch64",
		[]any{"x19", "x20", "x21", "x22"},
		[]any{"x23", "x24", "x25"},
		[]any{
			"x0",
			"x1",
			"x2",
			"x3",
			"x4",
			"x5",
			"x6",
			"x7",
			"x8",
			"x9",
			"x10",
			"x11",
			"x12",
			"x13",
			"x14",
			"x15",
		},
		[]any{
			"d0",
			"d1",
			"d2",
			"d3",
			"d4",
			"d5",
			"d6",
			"d7",
			"d16",
			"d17",
			"d18",
			"d19",
			"d20",
			"d21",
			"d22",
			"d23",
			"d24",
			"d25",
			"d26",
			"d27",
			"d28",
			"d29",
		},
		[]any{"d8", "d9", "d10", "d11", "d12", "d13", "d14", "d15"},
		[]any{"x26", "x27", "x28", "x29", "x30", "sp", "x18"},
		[]any{"x16", "x17"},
		16,
		[]any{"x0", "x1", "x2", "x3", "x4", "x5", "x6", "x7"},
		[]any{"x0", "x1", "x2", "x3", "x4", "x5", "x6", "x7"},
	)
}

// vreg: (vec vid name rep-type)
// Constructs a virtual register record after normalizing its AIR representation type.
func xaAirRaMkVreg(vid any, name any, repType any) any {
	return []any{vid, name, xaAirRaNormRep(repType)}
}

// Accessor for the dense integer virtual register ID.
func xaAirRaVregId(v any) any {
	return alVecRef(v, 0)
}

// Accessor for the source AIR variable name associated with a vreg.
func xaAirRaVregName(v any) any {
	return alVecRef(v, 1)
}

// Accessor for the normalized representation string (`"val"`, `"i64"`, `"f64"`, `"ptr"`, `"b1"`, `"simd"`).
func xaAirRaVregRep(v any) any {
	return alVecRef(v, 2)
}

// use / def operands
// Constructs an instruction use operand pairing a vreg ID with its register constraint.
func xaAirRaMkUse(vid any, constraint any) any {
	return []any{alSym("use"), vid, constraint}
}

// Constructs an instruction def operand pairing a vreg ID with its register/tied/early constraint.
func xaAirRaMkDef(vid any, constraint any) any {
	return []any{alSym("def"), vid, constraint}
}

// Accessor for the vreg ID inside a MIR use or def operand.
func xaAirRaOpndVid(o any) any {
	return alVecRef(o, 1)
}

// Accessor for the allocation constraint (`'any`, `'fp`, `'scratch`, `'early`, `(fixed r)`, `(tied i)`) on an operand.
func xaAirRaOpndCon(o any) any {
	return alVecRef(o, 2)
}

// minst: (vec op uses defs clobbers flags)
// flags bitmask: 1=safepoint, 2=call, 4=flag-def, 8=flag-use,
//                16=arena-enter, 32=arena-exit, 64=catch-enter, 128=catch-exit
func xaAirRaMkMinst(op any, uses any, defs any, clobbers any, flags any) any {
	return []any{op, uses, defs, clobbers, flags}
}

// Accessor for the MIR instruction opcode string.
func xaAirRaMinstOp(mi any) any {
	return alVecRef(mi, 0)
}

// Accessor for the MIR instruction's list of use operands.
func xaAirRaMinstUses(mi any) any {
	return alVecRef(mi, 1)
}

// Accessor for the MIR instruction's list of def operands.
func xaAirRaMinstDefs(mi any) any {
	return alVecRef(mi, 2)
}

// Accessor for the list of physical registers explicitly clobbered by a MIR instruction.
func xaAirRaMinstClobbers(mi any) any {
	return alVecRef(mi, 3)
}

// Accessor for the MIR instruction's effect/control bitmask (safepoint, call, flags, arena, catch).
func xaAirRaMinstFlags(mi any) any {
	return alVecRef(mi, 4)
}

// mblk: (vec bid name cold-p params minsts succs edge-copies handler-p)
// Constructs a standard (non-handler) MIR basic block with its instructions stored as a vector.
func xaAirRaMkMblk(bid any, name any, coldP any, params any, minsts any, succs any, edgeCopies any) any {
	return []any{bid, name, coldP, params, xaAirRaToVec(minsts), succs, edgeCopies, nil}
}

// Constructs a MIR basic block with an explicit catch-handler flag for must-spill enforcement.
func xaAirRaMkMblkH(bid any, name any, coldP any, handlerP any, params any, minsts any, succs any, edgeCopies any) any {
	return []any{bid, name, coldP, params, xaAirRaToVec(minsts), succs, edgeCopies, (!(handlerP == nil))}
}

// Constructs a MIR basic block with an explicit catch-handler flag and optional `h.catch.enter` target list
// `((inst-idx . handler-bid) ...)` so arena-CFG analysis snapshots each handler's entry stack at `h.catch.enter`.
// Every successor of a block built here is a normal successor; one with abnormal catch edges uses
// xa-air-ra-mk-mblk-hca.
func xaAirRaMkMblkHc(bid any, name any, coldP any, handlerP any, params any, minsts any, succs any, edgeCopies any, catchEnters any) any {
	if pairp(catchEnters) {
		return []any{
			bid,
			name,
			coldP,
			params,
			xaAirRaToVec(minsts),
			succs,
			edgeCopies,
			(!(handlerP == nil)),
			catchEnters,
		}
	} else {
		return []any{bid, name, coldP, params, xaAirRaToVec(minsts), succs, edgeCopies, (!(handlerP == nil))}
	}
}

// Constructs a MIR basic block whose normal successors `norm-succs` (ascending, a subset of `succs`) are given
// explicitly, for hand-built fixtures: `succs` minus `norm-succs` are abnormal catch edges, and slot 9 keeps the
// normal successors only when some successor is reached solely by such an edge.
func xaAirRaMkMblkHn(bid any, name any, coldP any, handlerP any, params any, minsts any, succs any, normSuccs any, edgeCopies any, catchEnters any) any {
	if (!(alEq(normSuccs, succs) || alTruthy(xaAirRaIsetEqP(normSuccs, succs)))) {
		return xaAirRaMkMblkHca(
			bid,
			name,
			coldP,
			handlerP,
			params,
			minsts,
			succs,
			edgeCopies,
			catchEnters,
			normSuccs,
		)
	} else {
		return xaAirRaMkMblkHc(bid, name, coldP, handlerP, params, minsts, succs, edgeCopies, catchEnters)
	}
}

// Constructs a MIR basic block carrying both `catch-enters` and the exact normal successor list `norm-succs`
// (excluding abnormal catch-unwind edges) whenever abnormal edges are present on the block.
func xaAirRaMkMblkHca(bid any, name any, coldP any, handlerP any, params any, minsts any, succs any, edgeCopies any, catchEnters any, normSuccs any) any {
	return []any{
		bid,
		name,
		coldP,
		params,
		xaAirRaToVec(minsts),
		succs,
		edgeCopies,
		(!(handlerP == nil)),
		catchEnters,
		normSuccs,
	}
}

// Accessor for the dense integer block ID.
func xaAirRaMblkId(b any) any {
	return alVecRef(b, 0)
}

// Accessor for the symbolic/string block label name.
func xaAirRaMblkName(b any) any {
	return alVecRef(b, 1)
}

// Accessor for the cold-block attribute used to push slow paths to the end of RPO layout.
func xaAirRaMblkColdP(b any) any {
	return alVecRef(b, 2)
}

// Accessor for the block's SSA parameter vreg IDs.
func xaAirRaMblkParams(b any) any {
	return alVecRef(b, 3)
}

// Accessor for the block's vector of MIR instructions (including its lowered terminator).
func xaAirRaMblkMinsts(b any) any {
	return alVecRef(b, 4)
}

// Accessor for the block's sorted successor block IDs (including abnormal catch edges).
func xaAirRaMblkSuccs(b any) any {
	return alVecRef(b, 5)
}

// Accessor for outgoing SSA block-argument parallel copies `((succ-bid ((dst . src) ...)) ...)`.
func xaAirRaMblkEdgeCopies(b any) any {
	return alVecRef(b, 6)
}

// Returns true if the block carries the catch-handler flag at index 7.
func xaAirRaMblkHandlerP(b any) any {
	return alVecRef(b, 7)
}

// Returns the ascending `((inst-idx . handler-bid) ...)` list of `h.catch.enter` targets in `b`, or nil.
func xaAirRaMblkCatchEnters(b any) any {
	if (alLen(b) > 8) {
		return alVecRef(b, 8)
	} else {
		return nil
	}
}

// Returns true when the block carries an explicit normal-successor list (slot 9) separate from abnormal catch edges.
func xaAirRaMblkHasNormSuccsP(b any) any {
	return (alLen(b) > 9)
}

// Returns the block's normal CFG successor IDs (excluding abnormal catch-unwind edges when slot 9 is populated).
func xaAirRaMblkNormSuccs(b any) any {
	if (alLen(b) > 9) {
		return alVecRef(b, 9)
	} else {
		return alVecRef(b, 5)
	}
}

// mfn: (vec 'ra-mfn name vregs blks has-safepoint has-catch attrs)
// Constructs a MIR function record with vreg and block vectors plus safepoint/catch summary flags.
func xaAirRaMkMfn(name any, vregs any, blks any, hasSafepoint any, hasCatch any, attrs any) any {
	return []any{
		alSym("ra-mfn"),
		name,
		xaAirRaToVec(vregs),
		xaAirRaToVec(blks),
		hasSafepoint,
		hasCatch,
		attrs,
	}
}

// Accessor for the MIR function name.
func xaAirRaMfnName(f any) any {
	return alVecRef(f, 1)
}

// Accessor for the MIR function's vreg descriptor vector.
func xaAirRaMfnVregs(f any) any {
	return alVecRef(f, 2)
}

// Accessor for the MIR function's MIR basic block vector.
func xaAirRaMfnBlks(f any) any {
	return alVecRef(f, 3)
}

// Accessor for whether the function contains any safepoint (forcing a GC-counted frame).
func xaAirRaMfnHasSafepoint(f any) any {
	return alVecRef(f, 4)
}

// Accessor for whether the function uses exception catching (forcing full callee-saved preservation).
func xaAirRaMfnHasCatch(f any) any {
	return alVecRef(f, 5)
}

// Accessor for the function-level AIR attributes propagated onto the MIR function.
func xaAirRaMfnAttrs(f any) any {
	return alVecRef(f, 6)
}

// Canonicalizes AIR value types (including narrow ints, f32/f64, and vector forms) to allocator rep strings.
// Already-canonical lowercase spellings (the common case) return without allocating a downcased copy.
func xaAirRaNormRep(ty any) any {
	if stringp(ty) {
		if alEqual(ty, "val") {
			return "val"
		} else if alEqual(ty, "i64") {
			return "i64"
		} else if alEqual(ty, "ptr") {
			return "ptr"
		} else if alEqual(ty, "f64") {
			return "f64"
		} else if alEqual(ty, "b1") {
			return "b1"
		} else {
			return xaAirRaNormRepSlow(ty)
		}
	} else if symbolp(ty) {
		return xaAirRaNormRep(stringDowncase(symbolToString(ty)))
	} else if (pairp(ty) && (alEqual(alHead(ty), alSym("vec")) || alEqual(alHead(ty), alSym("v")))) {
		return "simd"
	} else {
		return "val"
	}
}

// Case-insensitive fallback of `xa-air-ra-norm-rep` for string types outside the canonical fast path.
func xaAirRaNormRepSlow(ty any) any {
	s := stringDowncase(ty)
	if alEqual(s, "val") {
		return "val"
	} else if (alEqual(s, "i64") || alEqual(s, "i32") || alEqual(s, "i16") || alEqual(s, "i8")) {
		return "i64"
	} else if (alEqual(s, "f64") || alEqual(s, "f32")) {
		return "f64"
	} else if alEqual(s, "ptr") {
		return "ptr"
	} else if alEqual(s, "b1") {
		return "b1"
	} else if alEqual(s, "simd") {
		return "simd"
	} else {
		return "val"
	}
}

// Maps a normalized rep string into the allocator's four register/spill classes: `val`, `fp`, `simd`, or `raw-int`.
func xaAirRaRepKind(rep any) any {
	nr := xaAirRaNormRep(rep)
	if alEqual(nr, "val") {
		return alSym("val")
	} else if alEqual(nr, "f64") {
		return alSym("fp")
	} else if alEqual(nr, "simd") {
		return alSym("simd")
	} else {
		return alSym("raw-int")
	}
}

// Vreg id of AIR variable `nm` in a name table: a name -> id map, or a function value table whose `(vid ty ...)` entries
// carry the bridge ids (see `xa-air-ra-bridge-vregs-v`); nil when absent.
func xaAirRaVmapGet(vmap any, nm any) any {
	v := alGet(vmap, nm)
	if pairp(v) {
		return alHead(v)
	} else {
		return v
	}
}

// Representation of vreg `vid` in a rep table: a vector indexed by vreg id, or a vid -> rep map; nil when absent.
func xaAirRaVrepGet(vrep any, vid any) any {
	if vecp(vrep) {
		if (numberp(vid) && (vid >= 0) && (vid < alLen(vrep))) {
			return alVecRef(vrep, vid)
		} else {
			return nil
		}
	} else {
		return alGet(vrep, vid)
	}
}

// Bridge vregs for the ordered variables `vars` with no map insert per variable: `(list vmap vrep vregs)` with the same
// ids as `xa-air-ra-bridge-vregs-loop`, where vrep is the rep vector indexed by vreg id and vmap is `valtbl` itself
// when its entries already carry every variable's position as their id (a freshly rebuilt table holding exactly the
// variables), else a name -> id map. Read both through `xa-air-ra-vmap-get` and `xa-air-ra-vrep-get`.
func xaAirRaBridgeVregsV(vars any, valtbl any) any {
	r := xaAirRaBridgeVregsScan(vars, valtbl, 0, true, nil, nil)
	return []any{
		func() any { if (alTruthy(alVecRef(r, 0)) && (!(valtbl == nil)) && (alLen(valtbl) == alVecRef(r, 1))) { return valtbl }; return xaAirRaBridgeVmapLoop(vars, 0, map[any]any{}) }(),
		xaAirListToVec(reverse(alVecRef(r, 2))),
		xaAirListToVec(reverse(alVecRef(r, 3))),
	}
}

// One pass of `xa-air-ra-bridge-vregs-v`: `(vec ok n reps-rev vregs-rev)`, `ok` while each variable's value-table
// entry holds its own position as the id.
func xaAirRaBridgeVregsScan(vars any, valtbl any, vid any, ok any, reps any, acc any) any {
	if (vars == nil) {
		return []any{ok, vid, reps, acc}
	} else {
		nm := alHead(vars)
		ent := func() any { if (valtbl == nil) { return nil }; return alGet(valtbl, nm) }()
		ty := nth(1, ent)
		rep := xaAirRaNormRep(func() any { if (ty == nil) { return "val" }; return ty }())
		return xaAirRaBridgeVregsScan(
			alTail(vars),
			valtbl,
			alWrap((vid + 1)),
			alAnd(ok, func() any { return (pairp(ent) && alEq(alHead(ent), vid)) }),
			alCons(rep, reps),
			alCons([]any{vid, nm, rep}, acc),
		)
	}
}

// Name -> vreg id map of the ordered variables `vars` (a later duplicate name keeps the later id).
func xaAirRaBridgeVmapLoop(vars any, vid any, vmap any) any {
	if (vars == nil) {
		return vmap
	} else {
		return xaAirRaBridgeVmapLoop(alTail(vars), alWrap((vid + 1)), alPut(vmap, alHead(vars), vid))
	}
}

// AIR -> Mock-MIR Bridge (xa-air-ra-from-air-fn)
// Assigns dense sequential vreg IDs to ordered AIR variables and builds name-to-vid and vid-to-rep maps.
func xaAirRaBridgeVregsLoop(vars any, valtbl any, vid any, vmap any, vrepM any, acc any) any {
	if (vars == nil) {
		return []any{vmap, vrepM, xaAirListToVec(reverse(acc))}
	} else {
		nm := alHead(vars)
		ty := nth(1, func() any { if (valtbl == nil) { return nil }; return alGet(valtbl, nm) }())
		rep := xaAirRaNormRep(func() any { if (ty == nil) { return "val" }; return ty }())
		return xaAirRaBridgeVregsLoop(
			alTail(vars),
			valtbl,
			alWrap((vid + 1)),
			alPut(vmap, nm, vid),
			alPut(vrepM, vid, rep),
			alCons([]any{vid, nm, rep}, acc),
		)
	}
}

// Maps every AIR block label name to its dense integer block ID.
func xaAirRaBridgeBlkMapLoop(blocks any, i any, n any, bmap any) any {
	if (i >= n) {
		return bmap
	} else {
		blk := xaAirVBlkAt(blocks, i)
		bname := xaAirBlkName(blk)
		return xaAirRaBridgeBlkMapLoop(blocks, alWrap((i + 1)), n, alPut(bmap, bname, i))
	}
}

// Resolves an AIR block's formal parameter names to their assigned MIR vreg IDs.
func xaAirRaBridgeParamVids(params any, vmap any, acc any) any {
	if (params == nil) {
		return reverse(acc)
	} else {
		nm := xaAirVParamName(alHead(params))
		vid := xaAirRaVmapGet(vmap, nm)
		return xaAirRaBridgeParamVids(
			alTail(params),
			vmap,
			func() any { if (vid == nil) { return acc }; return alCons(vid, acc) }(),
		)
	}
}

// Builds a block-indexed vector of formal parameter vreg ID lists for edge-copy construction.
func xaAirRaBridgeBlkParamVidsLoop(blocks any, i any, n any, vmap any, acc any) any {
	if (i >= n) {
		return xaAirListToVec(reverse(acc))
	} else {
		blk := xaAirVBlkAt(blocks, i)
		return xaAirRaBridgeBlkParamVidsLoop(
			blocks,
			alWrap((i + 1)),
			n,
			vmap,
			alCons(xaAirRaBridgeParamVids(xaAirBlkParams(blk), vmap, nil), acc),
		)
	}
}

// Classifies high-level AIR heap/runtime ops that may trigger GC and therefore act as safepoints.
func xaAirRaBridgeIsHGcOpP(opstr any) any {
	return (alEqual(opstr, "h.cons") ||
		alEqual(opstr, "h.vec.new") ||
		alEqual(opstr, "h.vec.set") ||
		alEqual(opstr, "h.vec.set.reuse") ||
		alEqual(opstr, "h.map.put") ||
		alEqual(opstr, "h.map.put.reuse") ||
		alEqual(opstr, "h.rev.reuse") ||
		alEqual(opstr, "h.str.cat") ||
		alEqual(opstr, "h.struct.new") ||
		alEqual(opstr, "h.clo.new") ||
		alEqual(opstr, "h.f64.box") ||
		alEqual(opstr, "h.add") ||
		alEqual(opstr, "h.sub") ||
		alEqual(opstr, "h.mul") ||
		alEqual(opstr, "h.div") ||
		alEqual(opstr, "h.mod") ||
		alEqual(opstr, "h.equal") ||
		alEqual(opstr, "l.alloc") ||
		alEqual(opstr, "l.alloc.fill") ||
		alEqual(opstr, "h.car") ||
		alEqual(opstr, "h.cdr") ||
		alEqual(opstr, "h.vec.ref") ||
		alEqual(opstr, "h.map.get") ||
		alEqual(opstr, "h.catch.exit"))
}

// Classifies AIR comparison and overflow-arithmetic ops that define hardware condition flags.
func xaAirRaBridgeIsFlagDefOpP(opstr any) any {
	return (alEqual(opstr, "l.add.ovf") ||
		alEqual(opstr, "l.sub.ovf") ||
		alEqual(opstr, "l.mul.ovf") ||
		alEqual(opstr, "l.add.c") ||
		alEqual(opstr, "l.sub.c") ||
		alEqual(opstr, "l.eq") ||
		alEqual(opstr, "l.ne") ||
		alEqual(opstr, "l.lt") ||
		alEqual(opstr, "l.le") ||
		alEqual(opstr, "l.gt") ||
		alEqual(opstr, "l.ge") ||
		alEqual(opstr, "l.ult") ||
		alEqual(opstr, "l.ule") ||
		alEqual(opstr, "l.ugt") ||
		alEqual(opstr, "l.uge") ||
		alEqual(opstr, "l.fcmp") ||
		alEqual(opstr, "h.is") ||
		alEqual(opstr, "h.null?") ||
		alEqual(opstr, "h.lt") ||
		alEqual(opstr, "h.le") ||
		alEqual(opstr, "h.gt") ||
		alEqual(opstr, "h.ge") ||
		alEqual(opstr, "h.eq") ||
		alEqual(opstr, "h.ne"))
}

// Classifies AIR binary ops lowered to destructive two-address x86-64 instructions needing a tied def.
func xaAirRaBridgeIsX642addrP(opstr any) any {
	return (alEqual(opstr, "l.add") ||
		alEqual(opstr, "l.sub") ||
		alEqual(opstr, "l.and") ||
		alEqual(opstr, "l.or") ||
		alEqual(opstr, "l.xor") ||
		alEqual(opstr, "l.shl") ||
		alEqual(opstr, "l.shr") ||
		alEqual(opstr, "l.sar") ||
		alEqual(opstr, "l.add.ovf") ||
		alEqual(opstr, "l.sub.ovf") ||
		alEqual(opstr, "h.fx.add") ||
		alEqual(opstr, "h.fx.sub") ||
		alEqual(opstr, "h.fx.and") ||
		alEqual(opstr, "h.fx.or") ||
		alEqual(opstr, "h.fx.xor") ||
		alEqual(opstr, "l.fadd") ||
		alEqual(opstr, "l.fsub") ||
		alEqual(opstr, "l.fmul") ||
		alEqual(opstr, "l.fdiv"))
}

// Resolves an AIR instruction's destination names to their MIR vreg IDs.
func xaAirRaBridgeDstVids(dsts any, vmap any, acc any) any {
	if (dsts == nil) {
		return reverse(acc)
	} else {
		vid := xaAirRaVmapGet(vmap, xaAirVDstName(alHead(dsts)))
		return xaAirRaBridgeDstVids(
			alTail(dsts),
			vmap,
			func() any { if (vid == nil) { return acc }; return alCons(vid, acc) }(),
		)
	}
}

// Build uses preserving raw argument positions!
// For calls: handles closure arg0 (`clo-reg`) + separate GPR vs FP arg register indices.
func xaAirRaBridgeBuildUsesRaw(rawArgs any, rawIdx any, vmap any, vrepM any, opstr any, target any, callP any, cloCallP any, x64P any, gidx any, fidx any, acc any) any {
	if (rawArgs == nil) {
		return reverse(acc)
	} else {
		a := alHead(rawArgs)
		if (!(alEq(xaAirVOpTag(a), alSym("var")))) {
			return xaAirRaBridgeBuildUsesRaw(
				alTail(rawArgs),
				alWrap((rawIdx + 1)),
				vmap,
				vrepM,
				opstr,
				target,
				callP,
				cloCallP,
				x64P,
				gidx,
				fidx,
				acc,
			)
		} else {
			vid := xaAirRaVmapGet(vmap, xaAirVOpArg1(a))
			if (vid == nil) {
				return xaAirRaBridgeBuildUsesRaw(
					alTail(rawArgs),
					alWrap((rawIdx + 1)),
					vmap,
					vrepM,
					opstr,
					target,
					callP,
					cloCallP,
					x64P,
					gidx,
					fidx,
					acc,
				)
			} else {
				rep0 := xaAirRaVrepGet(vrepM, vid)
				rep := func() any { if (rep0 == nil) { return "val" }; return rep0 }()
				rk := xaAirRaRepKind(rep)
				targs := xaAirRaTgtArgs(target)
				tfp := xaAirRaTgtFp(target)
				cloReg := func() any { if alTruthy(x64P) { return "r10" }; return "x9" }()
				sdivP := (alEqual(opstr, "l.sdiv") ||
					alEqual(opstr, "l.udiv") ||
					alEqual(opstr, "l.srem") ||
					alEqual(opstr, "l.urem"))
				mulhP := (alEqual(opstr, "l.mulh") || alEqual(opstr, "l.umulh"))
				shiftP := (alEqual(opstr, "l.shl") || alEqual(opstr, "l.shr") || alEqual(opstr, "l.sar"))
				con := func() any {
					if (alTruthy(cloCallP) && (rawIdx == 0)) {
						return []any{alSym("fixed"), cloReg}
					} else if alTruthy(callP) {
						if alEq(rk, alSym("fp")) {
							if (fidx < 8) {
								return []any{alSym("fixed"), nth(fidx, tfp)}
							} else {
								return alSym("fp")
							}
						} else if alEq(rk, alSym("simd")) {
							return alSym("fp")
						} else {
							if (gidx < xaListLen(targs)) {
								return []any{alSym("fixed"), nth(gidx, targs)}
							} else {
								return alSym("any")
							}
						}
					} else if (alTruthy(x64P) && (alTruthy(sdivP) || alTruthy(mulhP)) && (rawIdx == 0)) {
						return []any{alSym("fixed"), "rax"}
					} else if (alTruthy(x64P) && alTruthy(sdivP) && (rawIdx == 1)) {
						return alSym("scratch")
					} else if (alTruthy(x64P) && alTruthy(shiftP) && (rawIdx == 1)) {
						return []any{alSym("fixed"), "rcx"}
					} else if (alEq(rk, alSym("fp")) || alEq(rk, alSym("simd"))) {
						return alSym("fp")
					} else {
						return alSym("any")
					}
				}()
				gidx1 := func() any {
					if (alTruthy(callP) &&
						(!(alTruthy(cloCallP) && (rawIdx == 0))) &&
						(!(alEq(rk, alSym("fp")))) &&
						(!(alEq(rk, alSym("simd"))))) {
						return alWrap((gidx + 1))
					} else {
						return gidx
					}
				}()
				fidx1 := func() any { if (alTruthy(callP) && alEq(rk, alSym("fp"))) { return alWrap((fidx + 1)) }; return fidx }()
				return xaAirRaBridgeBuildUsesRaw(
					alTail(rawArgs),
					alWrap((rawIdx + 1)),
					vmap,
					vrepM,
					opstr,
					target,
					callP,
					cloCallP,
					x64P,
					gidx1,
					fidx1,
					alCons(xaAirRaMkUse(vid, con), acc),
				)
			}
		}
	}
}

// Build defs separating GPR vs FP return regs and checking raw arg0 for tied0
func xaAirRaBridgeBuildDefs(dvids any, idx any, vrepM any, opstr any, target any, callP any, retP any, tied0Ok any, x64P any, gidx any, fidx any, acc any) any {
	if (dvids == nil) {
		return reverse(acc)
	} else {
		vid := alHead(dvids)
		rep0 := xaAirRaVrepGet(vrepM, vid)
		rep := func() any { if (rep0 == nil) { return "val" }; return rep0 }()
		rk := xaAirRaRepKind(rep)
		trets := xaAirRaTgtRets(target)
		tfp := xaAirRaTgtFp(target)
		sdivP := (alEqual(opstr, "l.sdiv") || alEqual(opstr, "l.udiv"))
		sremP := (alEqual(opstr, "l.srem") || alEqual(opstr, "l.urem"))
		mulhP := (alEqual(opstr, "l.mulh") || alEqual(opstr, "l.umulh"))
		con := func() any {
			if ((idx == 0) && alTruthy(x64P) && alTruthy(sdivP)) {
				return []any{alSym("fixed"), "rax"}
			} else if ((idx == 0) && alTruthy(x64P) && (alTruthy(sremP) || alTruthy(mulhP))) {
				return []any{alSym("fixed"), "rdx"}
			} else if ((idx == 0) && alTruthy(tied0Ok)) {
				return []any{alSym("tied"), 0}
			} else if (alTruthy(callP) || alTruthy(retP)) {
				if alEq(rk, alSym("fp")) {
					if (fidx < 8) {
						return []any{alSym("fixed"), nth(fidx, tfp)}
					} else {
						return alSym("fp")
					}
				} else if alEq(rk, alSym("simd")) {
					return alSym("fp")
				} else {
					if (gidx < xaListLen(trets)) {
						return []any{alSym("fixed"), nth(gidx, trets)}
					} else {
						return alSym("any")
					}
				}
			} else if (alEq(rk, alSym("fp")) || alEq(rk, alSym("simd"))) {
				return alSym("fp")
			} else {
				return alSym("any")
			}
		}()
		gidx1 := func() any {
			if ((alTruthy(callP) || alTruthy(retP)) &&
				(!(alEq(rk, alSym("fp")))) &&
				(!(alEq(rk, alSym("simd"))))) {
				return alWrap((gidx + 1))
			} else {
				return gidx
			}
		}()
		fidx1 := func() any { if ((alTruthy(callP) || alTruthy(retP)) && alEq(rk, alSym("fp"))) { return alWrap((fidx + 1)) }; return fidx }()
		return xaAirRaBridgeBuildDefs(
			alTail(dvids),
			alWrap((idx + 1)),
			vrepM,
			opstr,
			target,
			callP,
			retP,
			tied0Ok,
			x64P,
			gidx1,
			fidx1,
			alCons(xaAirRaMkDef(vid, con), acc),
		)
	}
}

// Checks whether raw argument 0 is a variable operand so x86-64 two-address ops can legally tie def0 to use0.
func xaAirRaBridgeRawArg0VarP(rawArgs any) any {
	return (pairp(rawArgs) && alEq(xaAirVOpTag(alHead(rawArgs)), alSym("var")))
}

// Lowers one AIR instruction into a MIR instruction with ABI constraints, clobber sets, and effect flags.
func xaAirRaBridgeInst(ins any, vmap any, vrepM any, target any) any {
	op := xaAirInstOp(ins)
	opstr := alStr(op)
	x64P := alEqual(xaAirRaTgtName(target), "x86-64")
	rawArgs := xaAirInstArgs(ins)
	defVids := xaAirRaBridgeDstVids(xaAirInstDsts(ins), vmap, nil)
	attrs := xaAirInstAttrs(ins)
	callP := xaAirVAnyCallOpP(opstr)
	extCallP := alEqual(opstr, "call.ext")
	extRawP := alEqual(opstr, "call.ext.raw")
	cloCallP := (alEqual(opstr, "call.clo") || alEqual(opstr, "h.mv.call"))
	ngAttr := xaAirVGetAttr(attrs, "nogc")
	aeres := xaAirVAttrEffMask(attrs, 0, nil)
	nogcCallP := alOr(
		extRawP,
		func() any {
			return (alEqual(opstr, "call.rt") &&
				(!(ngAttr == nil)) &&
				(!(alTail(ngAttr) == nil)) &&
				((alTail(aeres) & 28) == 0) &&
				(xaAirVHasAttrP(attrs, "safepoint") == nil))
		},
	)
	arenaEnterP := alEqual(opstr, "h.arena.enter")
	arenaExitP := alEqual(opstr, "h.arena.exit")
	catchEnterP := alEqual(opstr, "h.catch.enter")
	catchExitP := alEqual(opstr, "h.catch.exit")
	safepointP := alOr(
		alAnd(callP, func() any { return (!alTruthy(nogcCallP)) }),
		func() any {
			return alOr(
				arenaExitP,
				func() any {
					return alOr(
						catchEnterP,
						func() any {
							return alOr(catchExitP, func() any { return xaAirRaBridgeIsHGcOpP(opstr) })
						},
					)
				},
			)
		},
	)
	flagDefP := xaAirRaBridgeIsFlagDefOpP(opstr)
	flagUseP := alEqual(opstr, "l.select")
	f0 := func() any { if alTruthy(safepointP) { return 1 }; return 0 }()
	f1 := func() any { if alTruthy(callP) { return (f0 | 2) }; return f0 }()
	f2 := func() any { if alTruthy(flagDefP) { return (f1 | 4) }; return f1 }()
	f3 := func() any { if alTruthy(flagUseP) { return (f2 | 8) }; return f2 }()
	f4 := func() any { if alTruthy(arenaEnterP) { return (f3 | 16) }; return f3 }()
	f5 := func() any { if alTruthy(arenaExitP) { return (f4 | 32) }; return f4 }()
	f6 := func() any { if alTruthy(catchEnterP) { return (f5 | 64) }; return f5 }()
	flags := func() any { if alTruthy(catchExitP) { return (f6 | 128) }; return f6 }()
	sdivP := (alEqual(opstr, "l.sdiv") ||
		alEqual(opstr, "l.udiv") ||
		alEqual(opstr, "l.srem") ||
		alEqual(opstr, "l.urem"))
	mulClobP := (alEqual(opstr, "l.mulh") ||
		alEqual(opstr, "l.umulh") ||
		alEqual(opstr, "l.mul.ovf") ||
		alEqual(opstr, "h.fx.div") ||
		alEqual(opstr, "h.fx.mod"))
	sysP := alEqual(opstr, "l.sys")
	clobbers := func() any {
		if alTruthy(extCallP) {
			return append(xaAirRaTgtAllCaller(target), xaAirRaTgtRoot(target))
		} else if (alTruthy(callP) || alTruthy(arenaExitP) || alTruthy(safepointP) || alTruthy(arenaEnterP)) {
			return xaAirRaTgtAllCaller(target)
		} else if (alTruthy(x64P) && alTruthy(sysP)) {
			return []any{"rax", "rcx", "r11"}
		} else if alTruthy(sysP) {
			return xaAirRaTgtScratch(target)
		} else if (alTruthy(x64P) && (alTruthy(sdivP) || alTruthy(mulClobP))) {
			return []any{"rax", "rdx"}
		} else {
			return nil
		}
	}()
	uses := xaAirRaBridgeBuildUsesRaw(
		rawArgs,
		0,
		vmap,
		vrepM,
		opstr,
		target,
		callP,
		cloCallP,
		x64P,
		0,
		0,
		nil,
	)
	tied0Ok := alAnd(
		x64P,
		func() any {
			return alAnd(
				xaAirRaBridgeIsX642addrP(opstr),
				func() any {
					return alAnd(xaAirRaBridgeRawArg0VarP(rawArgs), func() any { return (pairp(uses) && pairp(defVids)) })
				},
			)
		},
	)
	defs := xaAirRaBridgeBuildDefs(defVids, 0, vrepM, opstr, target, callP, nil, tied0Ok, x64P, 0, 0, nil)
	return xaAirRaMkMinst(opstr, uses, defs, clobbers, flags)
}

// Lowers all body instructions of an AIR block into an ordered list of MIR instructions.
func xaAirRaBridgeInstsLoop(insts any, i any, n any, vmap any, vrepM any, target any, acc any) any {
	if (i >= n) {
		return reverse(acc)
	} else {
		return xaAirRaBridgeInstsLoop(
			insts,
			alWrap((i + 1)),
			n,
			vmap,
			vrepM,
			target,
			alCons(xaAirRaBridgeInst(xaAirVInstAt(insts, i), vmap, vrepM, target), acc),
		)
	}
}

// Zips successor block parameter vregs with branch variable arguments to form `(dst . src)` edge-copy pairs.
func xaAirRaBridgeEdgePairs(params any, args any, vmap any, acc any) any {
	if ((params == nil) || (args == nil)) {
		return reverse(acc)
	} else {
		pvid := alHead(params)
		aop := alHead(args)
		if alEq(xaAirVOpTag(aop), alSym("var")) {
			vid := xaAirRaVmapGet(vmap, xaAirVOpArg1(aop))
			if (vid == nil) {
				return xaAirRaBridgeEdgePairs(alTail(params), alTail(args), vmap, acc)
			} else {
				return xaAirRaBridgeEdgePairs(alTail(params), alTail(args), vmap, alCons(alCons(pvid, vid), acc))
			}
		} else {
			return xaAirRaBridgeEdgePairs(alTail(params), alTail(args), vmap, acc)
		}
	}
}

// Extracts successor block IDs and edge-copy lists from branch/switch target operands.
func xaAirRaBridgeBlkRefsLoop(xs any, bmap any, bpvids any, vmap any, succsAcc any, ecAcc any) any {
	if (xs == nil) {
		return alCons(reverse(succsAcc), reverse(ecAcc))
	} else {
		it := alHead(xs)
		bref := func() any { if alEq(xaAirVOpTag(it), alSym("sw-arm")) { return xaAirVOpArg2(it) }; return it }()
		if alEq(xaAirVOpTag(bref), alSym("blk-ref")) {
			bname := xaAirVOpArg1(bref)
			bargs := xaAirVOpArg2(bref)
			sbid := alGet(bmap, bname)
			if (sbid == nil) {
				return xaAirRaBridgeBlkRefsLoop(alTail(xs), bmap, bpvids, vmap, succsAcc, ecAcc)
			} else {
				sparams := func() any { if (vecp(bpvids) && (sbid < alLen(bpvids))) { return alVecRef(bpvids, sbid) }; return nil }()
				pairs := xaAirRaBridgeEdgePairs(sparams, bargs, vmap, nil)
				return xaAirRaBridgeBlkRefsLoop(
					alTail(xs),
					bmap,
					bpvids,
					vmap,
					alCons(sbid, succsAcc),
					func() any { if (pairs == nil) { return ecAcc }; return alCons([]any{sbid, pairs}, ecAcc) }(),
				)
			}
		} else {
			return xaAirRaBridgeBlkRefsLoop(alTail(xs), bmap, bpvids, vmap, succsAcc, ecAcc)
		}
	}
}

// Scans block body instructions for `h.case` dispatch ops to collect their target successors and edge copies.
func xaAirRaBridgeHcaseRefsInsts(insts any, i any, n any, bmap any, bpvids any, vmap any, succsAcc any, ecAcc any) any {
	if (i >= n) {
		return alCons(succsAcc, ecAcc)
	} else {
		ins := xaAirVInstAt(insts, i)
		opstr := alStr(xaAirInstOp(ins))
		if alEqual(opstr, "h.case") {
			refs := xaAirRaBridgeBlkRefsLoop(xaAirInstArgs(ins), bmap, bpvids, vmap, nil, nil)
			return xaAirRaBridgeHcaseRefsInsts(
				insts,
				alWrap((i + 1)),
				n,
				bmap,
				bpvids,
				vmap,
				xaAppendFast(succsAcc, alHead(refs)),
				xaAppendFast(ecAcc, alTail(refs)),
			)
		} else {
			return xaAirRaBridgeHcaseRefsInsts(insts, alWrap((i + 1)), n, bmap, bpvids, vmap, succsAcc, ecAcc)
		}
	}
}

// Compute catch handler targets & active catch stack per block on air-fn
// Simulates `h.catch.enter`/`h.catch.exit` stack updates across a block and records abnormal edges to active handlers.
func xaAirRaBridgeCatchStepInsts(insts any, i any, n any, bmap any, cstk any, abnAcc any, htargetsAcc any, pushedFull any) any {
	if (i >= n) {
		return []any{cstk, abnAcc, htargetsAcc}
	} else {
		ins := xaAirVInstAt(insts, i)
		opstr := alStr(xaAirInstOp(ins))
		if alEqual(opstr, "h.catch.enter") {
			refs := xaAirRaBridgeBlkRefsLoop(xaAirInstArgs(ins), bmap, []any{}, map[any]any{}, nil, nil)
			hid := func() any { if pairp(alHead(refs)) { return alHead(alHead(refs)) }; return nil }()
			if (hid == nil) {
				return xaAirRaBridgeCatchStepInsts(
					insts,
					alWrap((i + 1)),
					n,
					bmap,
					cstk,
					abnAcc,
					htargetsAcc,
					pushedFull,
				)
			} else {
				return xaAirRaBridgeCatchStepInsts(
					insts,
					alWrap((i + 1)),
					n,
					bmap,
					alCons(hid, cstk),
					alCons(hid, abnAcc),
					alCons([]any{hid, cstk}, htargetsAcc),
					nil,
				)
			}
		} else if alEqual(opstr, "h.catch.exit") {
			return xaAirRaBridgeCatchStepInsts(
				insts,
				alWrap((i + 1)),
				n,
				bmap,
				func() any { if pairp(cstk) { return alTail(cstk) }; return nil }(),
				abnAcc,
				htargetsAcc,
				nil,
			)
		} else {
			callP := xaAirVAnyCallOpP(opstr)
			if (alTruthy(callP) && pairp(cstk)) {
				if alTruthy(pushedFull) {
					return xaAirRaBridgeCatchStepInsts(insts, alWrap((i + 1)), n, bmap, cstk, abnAcc, htargetsAcc, true)
				} else {
					return xaAirRaBridgeCatchStepInsts(
						insts,
						alWrap((i + 1)),
						n,
						bmap,
						cstk,
						xaAppendFast(cstk, abnAcc),
						htargetsAcc,
						true,
					)
				}
			} else {
				return xaAirRaBridgeCatchStepInsts(
					insts,
					alWrap((i + 1)),
					n,
					bmap,
					cstk,
					abnAcc,
					htargetsAcc,
					pushedFull,
				)
			}
		}
	}
}

// Collects normal CFG successors of an AIR block for forward catch-stack propagation.
func xaAirRaBridgeCatchSuccs(blocks any, blk any, bmap any) any {
	insts := xaAirBlkInsts(blk)
	term := xaAirBlkTerm(blk)
	hr := xaAirRaBridgeHcaseRefsInsts(
		insts,
		0,
		xaAirVNinsts(insts),
		bmap,
		[]any{},
		map[any]any{},
		nil,
		nil,
	)
	tr := func() any { if (term == nil) { return alCons(nil, nil) }; return xaAirRaBridgeBlkRefsLoop(xaAirTermArgs(term), bmap, []any{}, map[any]any{}, nil, nil) }()
	return xaAirRaIsetFromList(xaAppendFast(alHead(hr), alHead(tr)))
}

// Seeds unvisited successor blocks onto the catch-stack BFS worklist with the outgoing catch stack.
func xaAirRaBridgeCatchWlPush(targets any, cstk any, cstkIn any, q any, vis any) any {
	if (targets == nil) {
		return []any{cstkIn, q, vis}
	} else {
		tb := alHead(targets)
		if (!(alHas(vis, tb))) {
			return xaAirRaBridgeCatchWlPush(
				alTail(targets),
				cstk,
				alPut(cstkIn, tb, cstk),
				xaAirRaQPush(tb, q),
				alPut(vis, tb, true),
			)
		} else {
			return xaAirRaBridgeCatchWlPush(alTail(targets), cstk, cstkIn, q, vis)
		}
	}
}

// Enqueues newly discovered catch handler blocks with the enclosing catch stack active before `h.catch.enter`.
func xaAirRaBridgeCatchPropHandlers(htargets any, cstkIn any, q any, vis any) any {
	if (htargets == nil) {
		return []any{cstkIn, q, vis}
	} else {
		h := alHead(htargets)
		res := xaAirRaBridgeCatchWlPush([]any{nth(0, h)}, nth(1, h), cstkIn, q, vis)
		return xaAirRaBridgeCatchPropHandlers(alTail(htargets), nth(0, res), nth(1, res), nth(2, res))
	}
}

// Runs forward BFS over the AIR CFG to compute abnormal control-flow edges from throwing blocks to active handlers.
func xaAirRaBridgeCatchWl(q any, vis any, blocks any, bmap any, cstkIn any, abnEdgesM any) any {
	if alTruthy(xaAirRaQEmptyP(q)) {
		return abnEdgesM
	} else {
		pop := xaAirRaQPop(q)
		bid := alHead(pop)
		q1 := alTail(pop)
		blk := xaAirVBlkAt(blocks, bid)
		insts := xaAirBlkInsts(blk)
		term := xaAirBlkTerm(blk)
		tmOp := func() any { if (term == nil) { return "" }; return alStr(xaAirTermOp(term)) }()
		stk0 := alGet(cstkIn, bid)
		sr := xaAirRaBridgeCatchStepInsts(insts, 0, xaAirVNinsts(insts), bmap, stk0, nil, nil, nil)
		stk1 := nth(0, sr)
		abn0 := nth(1, sr)
		htargets := nth(2, sr)
		abn2 := func() any { if (pairp(stk1) && alEqual(tmOp, "h.catch-ret")) { return xaAppendFast(stk1, abn0) }; return abn0 }()
		abnM1 := func() any { if (abn2 == nil) { return abnEdgesM }; return alPut(abnEdgesM, bid, xaAirRaIsetFromList(abn2)) }()
		succs := xaAirRaBridgeCatchSuccs(blocks, blk, bmap)
		pr1 := xaAirRaBridgeCatchWlPush(succs, stk1, cstkIn, q1, vis)
		pr2 := xaAirRaBridgeCatchPropHandlers(htargets, nth(0, pr1), nth(1, pr1), nth(2, pr1))
		return xaAirRaBridgeCatchWl(nth(1, pr2), nth(2, pr2), blocks, bmap, nth(0, pr2), abnM1)
	}
}

// Scans AIR block body instructions for `h.catch.enter` sites and returns `(inst-idx . handler-bid)` pairs in order.
func xaAirRaBridgeCatchEntersInsts(insts any, i any, n any, bmap any, acc any) any {
	if (i >= n) {
		return reverse(acc)
	} else {
		ins := xaAirVInstAt(insts, i)
		op := xaAirInstOp(ins)
		if (alEq(op, alSym("h.catch.enter")) || alEqual(op, "h.catch.enter")) {
			refs := xaAirRaBridgeBlkRefsLoop(xaAirInstArgs(ins), bmap, []any{}, map[any]any{}, nil, nil)
			hid := func() any { if pairp(alHead(refs)) { return alHead(alHead(refs)) }; return nil }()
			return xaAirRaBridgeCatchEntersInsts(
				insts,
				alWrap((i + 1)),
				n,
				bmap,
				func() any { if (hid == nil) { return acc }; return alCons(alCons(i, hid), acc) }(),
			)
		} else {
			return xaAirRaBridgeCatchEntersInsts(insts, alWrap((i + 1)), n, bmap, acc)
		}
	}
}

// Returns true if any MIR instruction in a list has at least one bit set from the given flags mask.
func xaAirRaBridgeAnyFlagP(minsts any, mask any) any {
	if (minsts == nil) {
		return nil
	} else if (!((alVecRef(alHead(minsts), 4) & mask) == 0)) {
		return true
	} else {
		return xaAirRaBridgeAnyFlagP(alTail(minsts), mask)
	}
}

// Lowers every AIR block (body, terminator, normal/abnormal successors, edge copies) and tracks function-wide safepoint/catch flags.
func xaAirRaBridgeBlocksLoop(blocks any, i any, n any, bmap any, bpvids any, vmap any, vrepM any, abnEdgesM any, target any, blkAcc any, spP any, catchP any) any {
	if (i >= n) {
		return []any{xaAirListToVec(reverse(blkAcc)), spP, catchP}
	} else {
		blk := xaAirVBlkAt(blocks, i)
		bname := xaAirBlkName(blk)
		battrs := xaAirBlkAttrs(blk)
		coldP := xaAirVHasAttrP(battrs, "cold")
		handlerP := xaAirVHasAttrP(battrs, "handler")
		params := alVecRef(bpvids, i)
		insts := xaAirBlkInsts(blk)
		minstsBody := xaAirRaBridgeInstsLoop(insts, 0, xaAirVNinsts(insts), vmap, vrepM, target, nil)
		tm := xaAirBlkTerm(blk)
		tmOp := alStr(xaAirTermOp(tm))
		tmArgs := xaAirTermArgs(tm)
		tcallP := xaAirVTailcallOpP(tmOp)
		cloTcallP := alEqual(tmOp, "tailcall.clo")
		retP := alEqual(tmOp, "ret")
		brP := alEqual(tmOp, "br")
		cretP := alEqual(tmOp, "h.catch-ret")
		userTrapP := (alEqual(tmOp, "trap") && pairp(tmArgs) && alEqual(xaAirVOpArg1(alHead(tmArgs)), "user"))
		x64P := alEqual(xaAirRaTgtName(target), "x86-64")
		tmUses := xaAirRaBridgeBuildUsesRaw(
			tmArgs,
			0,
			vmap,
			vrepM,
			tmOp,
			target,
			alOr(retP, func() any { return tcallP }),
			cloTcallP,
			x64P,
			0,
			0,
			nil,
		)
		tmFlags := (func() any { if alTruthy(brP) { return 8 }; return 0 }() | func() any { if (alTruthy(cretP) || alTruthy(userTrapP)) { return 1 }; return 0 }())
		tmMinst := xaAirRaMkMinst(tmOp, tmUses, nil, nil, tmFlags)
		minsts := xaAppendFast(minstsBody, []any{tmMinst})
		hcaseRefs := xaAirRaBridgeHcaseRefsInsts(insts, 0, xaAirVNinsts(insts), bmap, bpvids, vmap, nil, nil)
		trefs := xaAirRaBridgeBlkRefsLoop(tmArgs, bmap, bpvids, vmap, nil, nil)
		abnSuccs := alGet(abnEdgesM, i)
		normSuccs := xaAirRaIsetFromList(xaAppendFast(alHead(hcaseRefs), alHead(trefs)))
		succs := func() any { if (abnSuccs == nil) { return normSuccs }; return xaAirRaIsetUnion(abnSuccs, normSuccs) }()
		ecs := xaAppendFast(alTail(hcaseRefs), alTail(trefs))
		hasCe := xaAirRaBridgeAnyFlagP(minstsBody, 64)
		ceTargets := func() any { if alTruthy(hasCe) { return xaAirRaBridgeCatchEntersInsts(insts, 0, xaAirVNinsts(insts), bmap, nil) }; return nil }()
		blkCatch := alOr(
			handlerP,
			func() any {
				return alOr(
					hasCe,
					func() any {
						return alOr(xaAirRaBridgeAnyFlagP(minsts, 128), func() any { return cretP })
					},
				)
			},
		)
		blkSp := alOr(blkCatch, func() any { return xaAirRaBridgeAnyFlagP(minsts, 1) })
		mblk := func() any { if (abnSuccs == nil) { return xaAirRaMkMblkHc(i, bname, coldP, handlerP, params, minsts, succs, ecs, ceTargets) }; return xaAirRaMkMblkHca(i, bname, coldP, handlerP, params, minsts, succs, ecs, ceTargets, normSuccs) }()
		return xaAirRaBridgeBlocksLoop(
			blocks,
			alWrap((i + 1)),
			n,
			bmap,
			bpvids,
			vmap,
			vrepM,
			abnEdgesM,
			target,
			alCons(mblk, blkAcc),
			alOr(spP, func() any { return blkSp }),
			alOr(catchP, func() any { return blkCatch }),
		)
	}
}

// Fast pre-check detecting whether any AIR block has the `handler` attribute so non-catching functions skip catch BFS.
func xaAirRaBlocksHaveHandlerP(blocks any, i any, n any) any {
	if (i >= n) {
		return nil
	} else if alTruthy(xaAirVHasAttrP(xaAirBlkAttrs(xaAirVBlkAt(blocks, i)), "handler")) {
		return true
	} else {
		return xaAirRaBlocksHaveHandlerP(blocks, alWrap((i + 1)), n)
	}
}

// Top-level AIR-to-MIR bridge producing a complete `ra-mfn` ready for RPO, liveness, and register allocation.
func xaAirRaFromAirFn(airFn any, target any) any {
	blocks := xaAirFnBlocks(airFn)
	nblks := xaAirVNblks(blocks)
	valtbl := xaAirFnValtbl(airFn)
	vars := xaAirVOrderedVars(airFn)
	vr := xaAirRaBridgeVregsLoop(vars, valtbl, 0, map[any]any{}, map[any]any{}, nil)
	vmap := nth(0, vr)
	vrepM := nth(1, vr)
	vregs := nth(2, vr)
	bmap := xaAirRaBridgeBlkMapLoop(blocks, 0, nblks, map[any]any{})
	bpvids := xaAirRaBridgeBlkParamVidsLoop(blocks, 0, nblks, vmap, nil)
	abnEdgesM := func() any {
		if ((nblks == 0) || (!(alTruthy(xaAirRaBlocksHaveHandlerP(blocks, 0, nblks))))) {
			return map[any]any{}
		} else {
			return xaAirRaBridgeCatchWl(
				xaAirRaQPush(0, alCons(nil, nil)),
				alPut(map[any]any{}, 0, true),
				blocks,
				bmap,
				alPut(map[any]any{}, 0, nil),
				map[any]any{},
			)
		}
	}()
	bres := xaAirRaBridgeBlocksLoop(
		blocks,
		0,
		nblks,
		bmap,
		bpvids,
		vmap,
		vrepM,
		abnEdgesM,
		target,
		nil,
		nil,
		nil,
	)
	return xaAirRaMkMfn(
		xaAirFnName(airFn),
		vregs,
		nth(0, bres),
		nth(1, bres),
		nth(2, bres),
		xaAirFnAttrs(airFn),
	)
}

// Returns true if `needle` occurs anywhere inside `hay` (non-allocating native substring search).
func xaAirRaStrHasP(hay any, needle any) any {
	return (stringFind(hay, needle, 0) >= 0)
}

// True when all bytes of `s` from index `i` to `n` are ASCII digits `0..9`.
func xaAirRaAllDigitsP(s any, i any, n any) any {
	if (i >= n) {
		return true
	} else {
		c := alAt(s, i)
		if ((c >= 48) && (c <= 57)) {
			return xaAirRaAllDigitsP(s, alWrap((i + 1)), n)
		} else {
			return nil
		}
	}
}

// Fast negative filter for compiler-generated `<2..3 lowercase letters>_<digits>` block names (such as `lb_0`,
// `cth_1`, `cel_2`, `thn_0`, `els_1`, `ifj_3`, `and_2`, `or_3`, `entry`) that cannot contain slow/err/trap/oob/fail.
func xaAirRaColdNameP(nm any) any {
	n := alLen(nm)
	if (n < 3) {
		return nil
	} else if ((n == 5) && alEqual(nm, "entry")) {
		return nil
	} else if ((n >= 4) && (alAt(nm, 2) == 95) && alTruthy(xaAirRaAllDigitsP(nm, 3, n))) {
		return nil
	} else if ((n >= 5) &&
		(alAt(nm, 3) == 95) &&
		alTruthy(xaAirRaAllDigitsP(nm, 4, n)) &&
		alTruthy(func() any {
			c0 := alAt(nm, 0)
			return ((!(c0 == 101)) && (!(c0 == 69)) && (!(c0 == 111)) && (!(c0 == 79)))
		}())) {
		return nil
	} else {
		low := stringDowncase(nm)
		return alOr(
			xaAirRaStrHasP(low, "slow"),
			func() any {
				return alOr(
					xaAirRaStrHasP(low, "err"),
					func() any {
						return alOr(
							xaAirRaStrHasP(low, "trap"),
							func() any {
								return alOr(xaAirRaStrHasP(low, "oob"), func() any { return xaAirRaStrHasP(low, "fail") })
							},
						)
					},
				)
			},
		)
	}
}

// Heuristically identifies cold blocks (cold/handler attr, trap/tailcall terminator, or slow/err/oob label) to defer in layout.
func xaAirRaRpoColdBlkP(blk any) any {
	return alOr(
		alVecRef(blk, 2),
		func() any {
			return alOr(
				alVecRef(blk, 7),
				func() any {
					return func() any {
						minsts := alVecRef(blk, 4)
						nm := alLen(minsts)
						tmOp := func() any { if (nm > 0) { return alVecRef(alVecRef(minsts, alWrap((nm - 1))), 0) }; return "" }()
						return alOr(
							xaAirVTailcallOpP(tmOp),
							func() any {
								return alOr(
									alEqual(tmOp, "trap"),
									func() any {
										return func() any {
											bn := alVecRef(blk, 1)
											return xaAirRaColdNameP(func() any { if stringp(bn) { return bn }; return alStr(bn) }())
										}()
									},
								)
							},
						)
					}()
				},
			)
		},
	)
}

// Evaluates `xa-air-ra-rpo-cold-blk-p` once per block into a vector so successor ordering never re-derives it per edge.
func xaAirRaRpoColdVecLoop(blks any, i any, n any, acc any) any {
	if (i >= n) {
		return xaAirListToVec(reverse(acc))
	} else {
		return xaAirRaRpoColdVecLoop(
			blks,
			alWrap((i + 1)),
			n,
			alCons(xaAirRaRpoColdBlkP(alVecRef(blks, i)), acc),
		)
	}
}

// Orders DFS successors with cold blocks pushed first so reverse postorder places hot paths before cold paths
// (`cold-v` holds the precomputed per-block cold predicate).
func xaAirRaRpoSplitSuccs(succs any, coldV any, hotAcc any, coldAcc any) any {
	if (succs == nil) {
		return xaAppendFast(reverse(coldAcc), reverse(hotAcc))
	} else {
		s := alHead(succs)
		coldP := alAnd(
			(s >= 0),
			func() any {
				return alAnd((s < alLen(coldV)), func() any { return alVecRef(coldV, s) })
			},
		)
		if alTruthy(coldP) {
			return xaAirRaRpoSplitSuccs(alTail(succs), coldV, hotAcc, alCons(s, coldAcc))
		} else {
			return xaAirRaRpoSplitSuccs(alTail(succs), coldV, alCons(s, hotAcc), coldAcc)
		}
	}
}

// Block-id sets for the DFS walks: a fixnum bitmask when the function has at most 60 blocks, else a persistent
// i64-vec of 32-bit words (an update copies only nblks/32 words, no map node).
func xaAirRaBsetNew(nblks any) any {
	if (nblks <= 60) {
		return 0
	} else {
		return i64VecMake(alWrap((alShr(nblks, 5) + 1)), 0)
	}
}

// True when block `b` is in block set `bs`.
func xaAirRaBsetHas(bs any, b any) any {
	if numberp(bs) {
		return (!((bs & alWrap(alShl(1, b))) == 0))
	} else {
		return (!((alVecRef(bs, alShr(b, 5)) & alWrap(alShl(1, (b & 31)))) == 0))
	}
}

// Block set `bs` with `b` added.
func xaAirRaBsetAdd(bs any, b any) any {
	if numberp(bs) {
		return (bs | alWrap(alShl(1, b)))
	} else {
		w := alShr(b, 5)
		return i64VecSet(bs, w, (alVecRef(bs, w) | alWrap(alShl(1, (b & 31)))))
	}
}

// Block set `bs` with `b` removed.
func xaAirRaBsetDel(bs any, b any) any {
	if numberp(bs) {
		return xaAirRaBmAndnot(bs, alWrap(alShl(1, b)))
	} else {
		w := alShr(b, 5)
		return i64VecSet(bs, w, xaAirRaBmAndnot(alVecRef(bs, w), alWrap(alShl(1, (b & 31)))))
	}
}

// Returns the DFS-path successor of loop header `hd` on the explicit stack (frames top first): the block of the
// frame directly above hd's frame, i.e. the successor of hd whose subtree just closed a back edge to hd.
func xaAirRaRpoPathChild(frames any, hd any) any {
	if (frames == nil) {
		return nil
	} else if (alHead(alHead(frames)) == hd) {
		return hd
	} else if (pairp(alTail(frames)) && (alHead(alHead(alTail(frames))) == hd)) {
		return alHead(alHead(frames))
	} else {
		return xaAirRaRpoPathChild(alTail(frames), hd)
	}
}

// Finds loop headers by an explicit-stack DFS from entry: a successor still on the stack closes a back edge, and the
// header's successor on the current DFS path is recorded as inside the loop (`heads`: header -> in-loop successors).
func xaAirRaRpoHeadsLoop(stk any, blks any, nblks any, vis any, onstk any, heads any) any {
	if (stk == nil) {
		return heads
	} else {
		top := alHead(stk)
		remStk := alTail(stk)
		bid := alHead(top)
		remSuccs := alTail(top)
		if (remSuccs == nil) {
			return xaAirRaRpoHeadsLoop(remStk, blks, nblks, vis, xaAirRaBsetDel(onstk, bid), heads)
		} else {
			s := alHead(remSuccs)
			nstk := alCons(alCons(bid, alTail(remSuccs)), remStk)
			if ((s < 0) || (s >= nblks)) {
				return xaAirRaRpoHeadsLoop(nstk, blks, nblks, vis, onstk, heads)
			} else if alTruthy(xaAirRaBsetHas(onstk, s)) {
				child := xaAirRaRpoPathChild(nstk, s)
				cur := alGet(heads, s)
				return xaAirRaRpoHeadsLoop(
					nstk,
					blks,
					nblks,
					vis,
					onstk,
					alPut(heads, s, func() any { if (child == nil) { return cur }; return alCons(child, cur) }()),
				)
			} else if alTruthy(xaAirRaBsetHas(vis, s)) {
				return xaAirRaRpoHeadsLoop(nstk, blks, nblks, vis, onstk, heads)
			} else {
				return xaAirRaRpoHeadsLoop(
					alCons(alCons(s, alVecRef(alVecRef(blks, s), 5)), nstk),
					blks,
					nblks,
					xaAirRaBsetAdd(vis, s),
					xaAirRaBsetAdd(onstk, s),
					heads,
				)
			}
		}
	}
}

// Membership test of a block id in a small id list.
func xaAirRaRpoMemP(x any, xs any) any {
	if (xs == nil) {
		return nil
	} else if (alHead(xs) == x) {
		return true
	} else {
		return xaAirRaRpoMemP(x, alTail(xs))
	}
}

// Splits a loop header's successors into those outside the loop and the in-loop ones (recorded DFS path children).
func xaAirRaRpoLoopSplit(succs any, inl any, outAcc any, inAcc any) any {
	if (succs == nil) {
		return xaAppendFast(reverse(outAcc), reverse(inAcc))
	} else {
		s := alHead(succs)
		if alTruthy(xaAirRaRpoMemP(s, inl)) {
			return xaAirRaRpoLoopSplit(alTail(succs), inl, outAcc, alCons(s, inAcc))
		} else {
			return xaAirRaRpoLoopSplit(alTail(succs), inl, alCons(s, outAcc), inAcc)
		}
	}
}

// DFS successor order of block `bid`: cold successors first, then hot ones; at a loop header the successors leaving
// the loop precede those inside it, so reverse postorder lays the loop body out right after its header (intervals of
// loop-carried values then cover only the loop, not the code after it).
func xaAirRaRpoOrderSuccs(bid any, blks any, coldV any, heads any, nblks any) any {
	ss := xaAirRaRpoSplitSuccs(alVecRef(alVecRef(blks, bid), 5), coldV, nil, nil)
	if (pairp(ss) && pairp(alTail(ss)) && alHas(heads, bid)) {
		return xaAirRaRpoLoopSplit(ss, alGet(heads, bid), nil, nil)
	} else {
		return ss
	}
}

// Iterative explicit-stack DFS building reverse postorder over reachable CFG blocks.
func xaAirRaRpoDfsLoop(stk any, blks any, coldV any, heads any, nblks any, vis any, rpo any) any {
	if (stk == nil) {
		return alCons(vis, rpo)
	} else {
		top := alHead(stk)
		remStk := alTail(stk)
		bid := alHead(top)
		remSuccs := alTail(top)
		if (remSuccs == nil) {
			return xaAirRaRpoDfsLoop(remStk, blks, coldV, heads, nblks, vis, alCons(bid, rpo))
		} else {
			s := alHead(remSuccs)
			nstk := alCons(alCons(bid, alTail(remSuccs)), remStk)
			if ((s >= 0) && (s < nblks) && (!(alTruthy(xaAirRaBsetHas(vis, s))))) {
				ssuccs := xaAirRaRpoOrderSuccs(s, blks, coldV, heads, nblks)
				return xaAirRaRpoDfsLoop(
					alCons(alCons(s, ssuccs), nstk),
					blks,
					coldV,
					heads,
					nblks,
					xaAirRaBsetAdd(vis, s),
					rpo,
				)
			} else {
				return xaAirRaRpoDfsLoop(nstk, blks, coldV, heads, nblks, vis, rpo)
			}
		}
	}
}

// Appends RPO traversals of any unreachable blocks after reachable blocks so every block gets a linear span.
func xaAirRaRpoUnreachedLoop(i any, nblks any, blks any, coldV any, heads any, vis any, acc any) any {
	if (i >= nblks) {
		return acc
	} else if (!(alTruthy(xaAirRaBsetHas(vis, i)))) {
		ssuccs := xaAirRaRpoOrderSuccs(i, blks, coldV, heads, nblks)
		res := xaAirRaRpoDfsLoop(
			[]any{alCons(i, ssuccs)},
			blks,
			coldV,
			heads,
			nblks,
			xaAirRaBsetAdd(vis, i),
			nil,
		)
		return xaAirRaRpoUnreachedLoop(
			alWrap((i + 1)),
			nblks,
			blks,
			coldV,
			heads,
			alHead(res),
			xaAppendFast(acc, alTail(res)),
		)
	} else {
		return xaAirRaRpoUnreachedLoop(alWrap((i + 1)), nblks, blks, coldV, heads, vis, acc)
	}
}

// Stable partition separating non-cold blocks ahead of explicitly `cold`-marked blocks.
func xaAirRaRpoPartitionCold(order any, blks any, hotAcc any, coldAcc any) any {
	if (order == nil) {
		return xaAppendFast(reverse(hotAcc), reverse(coldAcc))
	} else {
		bid := alHead(order)
		coldP := alVecRef(alVecRef(blks, bid), 2)
		if alTruthy(coldP) {
			return xaAirRaRpoPartitionCold(alTail(order), blks, hotAcc, alCons(bid, coldAcc))
		} else {
			return xaAirRaRpoPartitionCold(alTail(order), blks, alCons(bid, hotAcc), coldAcc)
		}
	}
}

// Computes the linear block order for interval numbering with entry block 0 first and cold/unreachable blocks last.
func xaAirRaRpoOrder(mfn any) any {
	blks := alVecRef(mfn, 3)
	return xaAirRaRpoOrderCv(mfn, xaAirRaRpoColdVecLoop(blks, 0, alLen(blks), nil))
}

// In-place block set of `nblks` (more than 60) blocks holding block 0.
// local
// !unique: -> !i64-vec
func xaAirRaBsetU0(nblks any) []int64 {
	return i64VecSet(i64VecMake(alWrap((alShr(nblks, 5) + 1)), 0), 0, 1)
}

// xa-air-ra-rpo-heads-loop over in-place block sets (`vis`, `onstk`: unique bsets of more than 60 blocks).
// local
// !unique: vis: !i64-vec, onstk: !i64-vec
func xaAirRaRpoHeadsLoopU(stk any, blks any, nblks any, vis []int64, onstk []int64, heads any) any {
	if (stk == nil) {
		return heads
	} else {
		top := alHead(stk)
		remStk := alTail(stk)
		bid := alHead(top)
		remSuccs := alTail(top)
		if (remSuccs == nil) {
			return xaAirRaRpoHeadsLoopU(
				remStk,
				blks,
				nblks,
				vis,
				i64VecSet(
					onstk,
					alShr(bid, 5),
					xaAirRaBmAndnot(alVecRef(onstk, alShr(bid, 5)), alWrap(alShl(1, (bid & 31)))),
				),
				heads,
			)
		} else {
			s := alHead(remSuccs)
			nstk := alCons(alCons(bid, alTail(remSuccs)), remStk)
			if ((s < 0) || (s >= nblks)) {
				return xaAirRaRpoHeadsLoopU(nstk, blks, nblks, vis, onstk, heads)
			} else if (!((alVecRef(onstk, alShr(s, 5)) & alWrap(alShl(1, (s & 31)))) == 0)) {
				child := xaAirRaRpoPathChild(nstk, s)
				cur := alGet(heads, s)
				return xaAirRaRpoHeadsLoopU(
					nstk,
					blks,
					nblks,
					vis,
					onstk,
					alPut(heads, s, func() any { if (child == nil) { return cur }; return alCons(child, cur) }()),
				)
			} else if (!((alVecRef(vis, alShr(s, 5)) & alWrap(alShl(1, (s & 31)))) == 0)) {
				return xaAirRaRpoHeadsLoopU(nstk, blks, nblks, vis, onstk, heads)
			} else {
				return xaAirRaRpoHeadsLoopU(
					alCons(alCons(s, alVecRef(alVecRef(blks, s), 5)), nstk),
					blks,
					nblks,
					i64VecSet(vis, alShr(s, 5), (alVecRef(vis, alShr(s, 5)) | alWrap(alShl(1, (s & 31))))),
					i64VecSet(onstk, alShr(s, 5), (alVecRef(onstk, alShr(s, 5)) | alWrap(alShl(1, (s & 31))))),
					heads,
				)
			}
		}
	}
}

// xa-air-ra-rpo-dfs-loop then xa-air-ra-rpo-unreached-loop over an in-place visited set `vis` (more than 60 blocks):
// a finished traversal `rpo` is appended to `acc`, then the next unvisited block from `i` on starts another; returns
// the whole order.
// local
// !unique: vis: !i64-vec
func xaAirRaRpoDfsAllU(stk any, i any, blks any, coldV any, heads any, nblks any, vis []int64, rpo any, acc any) any {
	if (stk == nil) {
		acc1 := func() any { if (rpo == nil) { return acc }; return xaAppendFast(acc, rpo) }()
		if (i >= nblks) {
			return acc1
		} else if ((alVecRef(vis, alShr(i, 5)) & alWrap(alShl(1, (i & 31)))) == 0) {
			return xaAirRaRpoDfsAllU(
				[]any{alCons(i, xaAirRaRpoOrderSuccs(i, blks, coldV, heads, nblks))},
				alWrap((i + 1)),
				blks,
				coldV,
				heads,
				nblks,
				i64VecSet(vis, alShr(i, 5), (alVecRef(vis, alShr(i, 5)) | alWrap(alShl(1, (i & 31))))),
				nil,
				acc1,
			)
		} else {
			return xaAirRaRpoDfsAllU(nil, alWrap((i + 1)), blks, coldV, heads, nblks, vis, nil, acc1)
		}
	} else {
		top := alHead(stk)
		remStk := alTail(stk)
		bid := alHead(top)
		remSuccs := alTail(top)
		if (remSuccs == nil) {
			return xaAirRaRpoDfsAllU(remStk, i, blks, coldV, heads, nblks, vis, alCons(bid, rpo), acc)
		} else {
			s := alHead(remSuccs)
			nstk := alCons(alCons(bid, alTail(remSuccs)), remStk)
			if ((s >= 0) && (s < nblks) && ((alVecRef(vis, alShr(s, 5)) & alWrap(alShl(1, (s & 31)))) == 0)) {
				return xaAirRaRpoDfsAllU(
					alCons(alCons(s, xaAirRaRpoOrderSuccs(s, blks, coldV, heads, nblks)), nstk),
					i,
					blks,
					coldV,
					heads,
					nblks,
					i64VecSet(vis, alShr(s, 5), (alVecRef(vis, alShr(s, 5)) | alWrap(alShl(1, (s & 31))))),
					rpo,
					acc,
				)
			} else {
				return xaAirRaRpoDfsAllU(nstk, i, blks, coldV, heads, nblks, vis, rpo, acc)
			}
		}
	}
}

// xa-air-ra-rpo-order with the per-block cold predicates `cold-v` already computed (in-place visited and on-stack
// sets above 60 blocks).
func xaAirRaRpoOrderCv(mfn any, coldV any) any {
	blks := alVecRef(mfn, 3)
	nblks := alLen(blks)
	if (nblks == 0) {
		return nil
	} else if (nblks > 60) {
		heads := xaAirRaRpoHeadsLoopU(
			[]any{alCons(0, alVecRef(alVecRef(blks, 0), 5))},
			blks,
			nblks,
			xaAirRaBsetU0(nblks),
			xaAirRaBsetU0(nblks),
			map[any]any{},
		)
		s0 := xaAirRaRpoOrderSuccs(0, blks, coldV, heads, nblks)
		return xaAirRaRpoDfsAllU(
			[]any{alCons(0, s0)},
			1,
			blks,
			coldV,
			heads,
			nblks,
			xaAirRaBsetU0(nblks),
			nil,
			nil,
		)
	} else {
		s00 := xaAirRaBsetAdd(xaAirRaBsetNew(nblks), 0)
		heads := xaAirRaRpoHeadsLoop(
			[]any{alCons(0, alVecRef(alVecRef(blks, 0), 5))},
			blks,
			nblks,
			s00,
			s00,
			map[any]any{},
		)
		s0 := xaAirRaRpoOrderSuccs(0, blks, coldV, heads, nblks)
		res0 := xaAirRaRpoDfsLoop([]any{alCons(0, s0)}, blks, coldV, heads, nblks, s00, nil)
		reachRpo := alTail(res0)
		allRpo := xaAirRaRpoUnreachedLoop(1, nblks, blks, coldV, heads, alHead(res0), reachRpo)
		return allRpo
	}
}

// Extracts all vreg IDs from a MIR operand list for per-block use/def scanning.
func xaAirRaLivOpndsVids(opnds any, acc any) any {
	if (opnds == nil) {
		return acc
	} else {
		return xaAirRaLivOpndsVids(alTail(opnds), alCons(alVecRef(alHead(opnds), 1), acc))
	}
}

// Records upward-exposed uses (vregs read before being defined earlier in the same block).
func xaAirRaLivScanUses(uvids any, defM any, useM any, useAcc any) any {
	if (uvids == nil) {
		return alCons(useM, useAcc)
	} else {
		v := alHead(uvids)
		if ((!(alHas(defM, v))) && (!(alHas(useM, v)))) {
			return xaAirRaLivScanUses(alTail(uvids), defM, alPut(useM, v, true), alCons(v, useAcc))
		} else {
			return xaAirRaLivScanUses(alTail(uvids), defM, useM, useAcc)
		}
	}
}

// Records vregs defined within a block so later uses in the block are not marked upward-exposed.
func xaAirRaLivScanDefs(dvids any, defM any, defAcc any) any {
	if (dvids == nil) {
		return alCons(defM, defAcc)
	} else {
		v := alHead(dvids)
		if (!(alHas(defM, v))) {
			return xaAirRaLivScanDefs(alTail(dvids), alPut(defM, v, true), alCons(v, defAcc))
		} else {
			return xaAirRaLivScanDefs(alTail(dvids), defM, defAcc)
		}
	}
}

// Records upward-exposed uses directly from MIR use operands without allocating an intermediate vid list.
func xaAirRaLivScanUseOpnds(opnds any, defM any, useM any, useAcc any) any {
	if (opnds == nil) {
		return alCons(useM, useAcc)
	} else {
		v := alVecRef(alHead(opnds), 1)
		if ((!(alHas(defM, v))) && (!(alHas(useM, v)))) {
			return xaAirRaLivScanUseOpnds(alTail(opnds), defM, alPut(useM, v, true), alCons(v, useAcc))
		} else {
			return xaAirRaLivScanUseOpnds(alTail(opnds), defM, useM, useAcc)
		}
	}
}

// Records block definitions directly from MIR def operands without allocating an intermediate vid list.
func xaAirRaLivScanDefOpnds(opnds any, defM any, defAcc any) any {
	if (opnds == nil) {
		return alCons(defM, defAcc)
	} else {
		v := alVecRef(alHead(opnds), 1)
		if (!(alHas(defM, v))) {
			return xaAirRaLivScanDefOpnds(alTail(opnds), alPut(defM, v, true), alCons(v, defAcc))
		} else {
			return xaAirRaLivScanDefOpnds(alTail(opnds), defM, defAcc)
		}
	}
}

// Computes a block's sorted `(use-set . def-set)` summary by scanning its MIR instructions forward.
func xaAirRaLivBlkUdInsts(minsts any, i any, n any, useM any, defM any, useAcc any, defAcc any) any {
	if (i >= n) {
		return alCons(xaAirRaIsetFromList(useAcc), xaAirRaIsetFromList(defAcc))
	} else {
		mi := alVecRef(minsts, i)
		r1 := xaAirRaLivScanUseOpnds(alVecRef(mi, 1), defM, useM, useAcc)
		r2 := xaAirRaLivScanDefOpnds(alVecRef(mi, 2), defM, defAcc)
		return xaAirRaLivBlkUdInsts(minsts, alWrap((i + 1)), n, alHead(r1), alHead(r2), alTail(r1), alTail(r2))
	}
}

// True when integer `x` occurs in list `xs`.
func xaAirRaMemqInt(x any, xs any) any {
	if (xs == nil) {
		return nil
	} else if (alHead(xs) == x) {
		return true
	} else {
		return xaAirRaMemqInt(x, alTail(xs))
	}
}

// Prepends the use operands of `opnds` not defined earlier in the block (`defs`, a plain list) to `acc`.
func xaAirRaLivSmallUses(opnds any, defs any, acc any) any {
	if (opnds == nil) {
		return acc
	} else {
		v := alVecRef(alHead(opnds), 1)
		return xaAirRaLivSmallUses(
			alTail(opnds),
			defs,
			func() any { if alTruthy(xaAirRaMemqInt(v, defs)) { return acc }; return alCons(v, acc) }(),
		)
	}
}

// Prepends the def operands of `opnds` to `acc`.
func xaAirRaLivSmallDefs(opnds any, acc any) any {
	if (opnds == nil) {
		return acc
	} else {
		return xaAirRaLivSmallDefs(alTail(opnds), alCons(alVecRef(alHead(opnds), 1), acc))
	}
}

// Small-block form of xa-air-ra-liv-blk-ud-insts with plain lists for the def set (a short block's linear membership
// test beats map updates); the final sorted sets are identical.
func xaAirRaLivSmallUdInsts(minsts any, i any, n any, useAcc any, defAcc any) any {
	if (i >= n) {
		return alCons(xaAirRaIsetFromList(useAcc), xaAirRaIsetFromList(defAcc))
	} else {
		mi := alVecRef(minsts, i)
		return xaAirRaLivSmallUdInsts(
			minsts,
			alWrap((i + 1)),
			n,
			xaAirRaLivSmallUses(alVecRef(mi, 1), defAcc, useAcc),
			xaAirRaLivSmallDefs(alVecRef(mi, 2), defAcc),
		)
	}
}

// Bitset form of xa-air-ra-liv-scan-use-opnds over vreg ids `0..lim-1` (`use-s` / `def-s`: block sets, see
// xa-air-ra-bset-has); returns `(use-s . use-acc)`, or nil at an operand id that is not a fixnum in range.
func xaAirRaLivBsScanUses(opnds any, lim any, defS any, useS any, useAcc any) any {
	if (opnds == nil) {
		return alCons(useS, useAcc)
	} else {
		v := alVecRef(alHead(opnds), 1)
		if ((!numberp(v)) || (v < 0) || (v >= lim)) {
			return nil
		} else if (alTruthy(xaAirRaBsetHas(defS, v)) || alTruthy(xaAirRaBsetHas(useS, v))) {
			return xaAirRaLivBsScanUses(alTail(opnds), lim, defS, useS, useAcc)
		} else {
			return xaAirRaLivBsScanUses(alTail(opnds), lim, defS, xaAirRaBsetAdd(useS, v), alCons(v, useAcc))
		}
	}
}

// Bitset form of xa-air-ra-liv-scan-def-opnds; returns `(def-s . def-acc)`, or nil at an out-of-range operand id.
func xaAirRaLivBsScanDefs(opnds any, lim any, defS any, defAcc any) any {
	if (opnds == nil) {
		return alCons(defS, defAcc)
	} else {
		v := alVecRef(alHead(opnds), 1)
		if ((!numberp(v)) || (v < 0) || (v >= lim)) {
			return nil
		} else if alTruthy(xaAirRaBsetHas(defS, v)) {
			return xaAirRaLivBsScanDefs(alTail(opnds), lim, defS, defAcc)
		} else {
			return xaAirRaLivBsScanDefs(alTail(opnds), lim, xaAirRaBsetAdd(defS, v), alCons(v, defAcc))
		}
	}
}

// Bitset form of xa-air-ra-liv-blk-ud-insts (a set update copies lim/32 words instead of a map path); nil when an
// operand id falls outside `0..lim-1`.
func xaAirRaLivBsUdInsts(minsts any, i any, n any, lim any, useS any, defS any, useAcc any, defAcc any) any {
	if (i >= n) {
		return alCons(xaAirRaIsetFromList(useAcc), xaAirRaIsetFromList(defAcc))
	} else {
		mi := alVecRef(minsts, i)
		r1 := xaAirRaLivBsScanUses(alVecRef(mi, 1), lim, defS, useS, useAcc)
		if (r1 == nil) {
			return nil
		} else {
			r2 := xaAirRaLivBsScanDefs(alVecRef(mi, 2), lim, defS, defAcc)
			if (r2 == nil) {
				return nil
			} else {
				return xaAirRaLivBsUdInsts(
					minsts,
					alWrap((i + 1)),
					n,
					lim,
					alHead(r1),
					alHead(r2),
					alTail(r1),
					alTail(r2),
				)
			}
		}
	}
}

// A block's sorted `(use-set . def-set)`: lists for blocks of at most 12 instructions, beyond them block sets over the
// vreg ids `0..lim-1` when `lim` is positive and every operand id is in range, else maps.
func xaAirRaLivBlkUd(minsts any, lim any) any {
	n := alLen(minsts)
	if (n <= 12) {
		return xaAirRaLivSmallUdInsts(minsts, 0, n, nil, nil)
	} else {
		r := func() any { if (lim > 0) { return xaAirRaLivBsUdInsts(minsts, 0, n, lim, xaAirRaBsetNew(lim), xaAirRaBsetNew(lim), nil, nil) }; return nil }()
		if (r == nil) {
			return xaAirRaLivBlkUdInsts(minsts, 0, n, map[any]any{}, map[any]any{}, nil, nil)
		} else {
			return r
		}
	}
}

// Collects source vreg IDs read by outgoing SSA edge copies on a single CFG edge.
func xaAirRaLivEcSrcs(pairs any, acc any) any {
	if (pairs == nil) {
		return acc
	} else {
		return xaAirRaLivEcSrcs(alTail(pairs), alCons(alTail(alHead(pairs)), acc))
	}
}

// Value of integer key `k` in association list `al`, or nil.
func xaAirRaAlistGetInt(k any, al any) any {
	if (al == nil) {
		return nil
	} else if (alHead(alHead(al)) == k) {
		return alTail(alHead(al))
	} else {
		return xaAirRaAlistGetInt(k, alTail(al))
	}
}

// Association list `al` with integer key `k` bound to `v` (an existing binding is replaced where it stands).
func xaAirRaAlistPutInt(k any, v any, al any, acc any) any {
	if (al == nil) {
		return alCons(alCons(k, v), reverse(acc))
	} else if (alHead(alHead(al)) == k) {
		return xaRevPrepend(acc, alCons(alCons(k, v), alTail(al)))
	} else {
		return xaAirRaAlistPutInt(k, v, alTail(al), alCons(alHead(al), acc))
	}
}

// Builds a per-successor association list of sorted edge-copy source vreg sets for a block (a block has few
// successors, so a list beats a map).
func xaAirRaLivEcMapLoop(ecs any, ecMap any) any {
	if (ecs == nil) {
		return ecMap
	} else {
		e := alHead(ecs)
		sbid := nth(0, e)
		srcs := xaAirRaIsetFromList(xaAirRaLivEcSrcs(nth(1, e), nil))
		prev := xaAirRaAlistGetInt(sbid, ecMap)
		merged := func() any { if (prev == nil) { return srcs }; return xaAirRaIsetUnion(prev, srcs) }()
		return xaAirRaLivEcMapLoop(alTail(ecs), xaAirRaAlistPutInt(sbid, merged, ecMap, nil))
	}
}

// Total length of the successor lists of blocks `i..n-1`: an upper bound on the predecessor entries.
func xaAirRaLpNsucc(blks any, i any, n any, acc any) any {
	if (i >= n) {
		return acc
	} else {
		return xaAirRaLpNsucc(
			blks,
			alWrap((i + 1)),
			n,
			alWrap((acc + xaListLen(alVecRef(alVecRef(blks, i), 5)))),
		)
	}
}

// Counts block `b1 - 1` once in `pv[s]` for each in-range successor `s` of `succs`.
// local
// !unique: pv: !i64-vec, -> !i64-vec
func xaAirRaLpCountSuccs(succs any, b1 any, n any, pv []int64) []int64 {
	if (succs == nil) {
		return pv
	} else {
		s := alHead(succs)
		if ((s >= 0) && (s < n) && (!(alVecRef(pv, alWrap((n + s))) == b1))) {
			return xaAirRaLpCountSuccs(
				alTail(succs),
				b1,
				n,
				i64VecSet(i64VecSet(pv, s, alWrap((alVecRef(pv, s) + 1))), alWrap((n + s)), b1),
			)
		} else {
			return xaAirRaLpCountSuccs(alTail(succs), b1, n, pv)
		}
	}
}

// Predecessor counts from the successor lists of blocks `i..n-1`.
// local
// !unique: pv: !i64-vec, -> !i64-vec
func xaAirRaLpCount(blks any, i any, n any, pv []int64) []int64 {
	if (i >= n) {
		return pv
	} else {
		return xaAirRaLpCount(
			blks,
			alWrap((i + 1)),
			n,
			xaAirRaLpCountSuccs(alVecRef(alVecRef(blks, i), 5), alWrap((i + 1)), n, pv),
		)
	}
}

// Replaces the counts of blocks `i..n-1` by their first entry index (`acc`: the running total), clearing the scratch.
// local
// !unique: pv: !i64-vec, -> !i64-vec
func xaAirRaLpStarts(pv []int64, i any, n any, acc any) []int64 {
	if (i >= n) {
		return pv
	} else {
		c := alVecRef(pv, i)
		return xaAirRaLpStarts(
			i64VecSet(i64VecSet(pv, i, acc), alWrap((n + i)), 0),
			alWrap((i + 1)),
			n,
			alWrap((acc + c)),
		)
	}
}

// Appends block `b1 - 1` to the entries of each in-range successor `s` of `succs` (`pv[s]`: its next free entry).
// local
// !unique: pv: !i64-vec, -> !i64-vec
func xaAirRaLpFillSuccs(succs any, b1 any, n any, pv []int64) []int64 {
	if (succs == nil) {
		return pv
	} else {
		s := alHead(succs)
		if ((s >= 0) && (s < n) && (!(alVecRef(pv, alWrap((n + s))) == b1))) {
			k := alVecRef(pv, s)
			return xaAirRaLpFillSuccs(
				alTail(succs),
				b1,
				n,
				i64VecSet(
					i64VecSet(i64VecSet(pv, alWrap((alWrap((2 * n)) + k)), alWrap((b1 - 1))), s, alWrap((k + 1))),
					alWrap((n + s)),
					b1,
				),
			)
		} else {
			return xaAirRaLpFillSuccs(alTail(succs), b1, n, pv)
		}
	}
}

// Fills the predecessor entries from the successor lists of blocks `i..n-1`.
// local
// !unique: pv: !i64-vec, -> !i64-vec
func xaAirRaLpFill(blks any, i any, n any, pv []int64) []int64 {
	if (i >= n) {
		return pv
	} else {
		return xaAirRaLpFill(
			blks,
			alWrap((i + 1)),
			n,
			xaAirRaLpFillSuccs(alVecRef(alVecRef(blks, i), 5), alWrap((i + 1)), n, pv),
		)
	}
}

// Prepends `(s . b)` for each in-range successor `s` of `succs` (block `b`) not already listed earlier in `succs`
// (`seen`: the successors emitted for `b` so far).
func xaAirRaLpEdgesSuccs(succs any, b any, n any, seen any, acc any) any {
	if (succs == nil) {
		return acc
	} else {
		s := alHead(succs)
		if ((s >= 0) && (s < n) && (!(alTruthy(xaAirRaMemqInt(s, seen))))) {
			return xaAirRaLpEdgesSuccs(alTail(succs), b, n, alCons(s, seen), alCons(alCons(s, b), acc))
		} else {
			return xaAirRaLpEdgesSuccs(alTail(succs), b, n, seen, acc)
		}
	}
}

// The `(succ . pred)` CFG edges of blocks `i..n-1` in ascending predecessor order (reversed in `acc` until done).
func xaAirRaLpEdges(blks any, i any, n any, acc any) any {
	if (i >= n) {
		return reverse(acc)
	} else {
		return xaAirRaLpEdges(
			blks,
			alWrap((i + 1)),
			n,
			xaAirRaLpEdgesSuccs(alVecRef(alVecRef(blks, i), 5), i, n, nil, acc),
		)
	}
}

// Predecessors of the edges `es` (sorted by successor), in order, consed onto `tail`.
func xaAirRaLpDat(es any, acc any, tail any) any {
	if (es == nil) {
		return xaRevPrepend(acc, tail)
	} else {
		return xaAirRaLpDat(alTail(es), alCons(alTail(alHead(es)), acc), tail)
	}
}

// Entry end offsets of blocks `s..n-1` from the edges `es` sorted by successor (`k`: the running end, `acc`: the reversed
// ends so far), consed onto `tail`.
func xaAirRaLpEnds(es any, s any, n any, k any, acc any, tail any) any {
	if (s >= n) {
		return xaRevPrepend(acc, tail)
	} else if (pairp(es) && (alHead(alHead(es)) == s)) {
		return xaAirRaLpEnds(alTail(es), s, n, alWrap((k + 1)), acc, tail)
	} else {
		return xaAirRaLpEnds(es, alWrap((s + 1)), n, k, alCons(k, acc), tail)
	}
}

// Predecessor table of the `n` blocks of `blks` (see the section comment).
func xaAirRaLivPredsPv(blks any, n any) any {
	nsucc := xaAirRaLpNsucc(blks, 0, n, 0)
	if ((nsucc > 6) && (alWrap((alWrap((2 * n)) + nsucc)) <= 4000)) {
		return xaAirRaLpFill(
			blks,
			0,
			n,
			xaAirRaLpStarts(
				xaAirRaLpCount(blks, 0, n, i64VecMake(alWrap((alWrap((2 * n)) + nsucc)), 0)),
				0,
				n,
				0,
			),
		)
	} else {
		es := xaAirRaSortCar(xaAirRaLpEdges(blks, 0, n, nil))
		return alVecFromList(xaAirRaLpEnds(es, 0, n, 0, nil, xaAirRaPaRep(0, n, xaAirRaLpDat(es, nil, nil))))
	}
}

// Index (relative to `2 * nblks`) of the first predecessor entry of block `b` in table `pv`.
func xaAirRaLpStart(pv any, b any) any {
	if (b == 0) {
		return 0
	} else {
		return alVecRef(pv, alWrap((b - 1)))
	}
}

// In-place fill of a fresh block-set word vector with the blocks of `bs` (the word form of xa-air-ra-bset-add).
// local
// !unique: w: !i64-vec, -> !i64-vec
func xaAirRaBsetFill(bs any, w []int64) []int64 {
	if (bs == nil) {
		return w
	} else {
		b := alHead(bs)
		k := alShr(b, 5)
		return xaAirRaBsetFill(alTail(bs), i64VecSet(w, k, (alVecRef(w, k) | alWrap(alShl(1, (b & 31))))))
	}
}

// Persistent block-indexed arrays of the general liveness solver: a vector of 32-slot chunk vectors, so an update
// copies one chunk and the chunk vector instead of a map path. `n` nil entries, all chunks sharing one empty chunk.
func xaAirRaPaNew(n any) any {
	return xaAirListToVec(xaAirRaPaRep(xaAirListToVec(xaAirRaLxNils(32, nil)), alShr(alWrap((n + 31)), 5), nil))
}

// `k` copies of `x` consed onto `acc`.
func xaAirRaPaRep(x any, k any, acc any) any {
	if (k <= 0) {
		return acc
	} else {
		return xaAirRaPaRep(x, alWrap((k - 1)), alCons(x, acc))
	}
}

// Entry `i` of persistent array `pa`.
func xaAirRaPaRef(pa any, i any) any {
	return alVecRef(alVecRef(pa, alShr(i, 5)), (i & 31))
}

// Persistent array `pa` with entry `i` set to `v`.
func xaAirRaPaSet(pa any, i any, v any) any {
	c := alShr(i, 5)
	return vecSet(pa, c, vecSet(alVecRef(pa, c), (i & 31), v))
}

// Block-indexed vector of the entries `[i, n)` of persistent array `pa`.
func xaAirRaPaToVec(pa any, i any, n any, acc any) any {
	if (i >= n) {
		return xaAirListToVec(reverse(acc))
	} else {
		return xaAirRaPaToVec(pa, alWrap((i + 1)), n, alCons(xaAirRaPaRef(pa, i), acc))
	}
}

// Precomputes per-block use, def, param and edge-copy tables before the general liveness worklist (`lim`: the vreg id
// bound of the block-set use/def scan, 0 for maps).
func xaAirRaLivPrecomputeLoop(blks any, i any, nblks any, lim any, useAcc any, defAcc any, paramAcc any, ecAcc any) any {
	if (i >= nblks) {
		return []any{
			xaAirListToVec(reverse(useAcc)),
			xaAirListToVec(reverse(defAcc)),
			xaAirListToVec(reverse(paramAcc)),
			xaAirListToVec(reverse(ecAcc)),
		}
	} else {
		blk := alVecRef(blks, i)
		minsts := alVecRef(blk, 4)
		ud := xaAirRaLivBlkUd(minsts, lim)
		pIset := xaAirRaIsetFromList(alVecRef(blk, 3))
		ecMap := xaAirRaLivEcMapLoop(alVecRef(blk, 6), nil)
		return xaAirRaLivPrecomputeLoop(
			blks,
			alWrap((i + 1)),
			nblks,
			lim,
			alCons(alHead(ud), useAcc),
			alCons(alTail(ud), defAcc),
			alCons(pIset, paramAcc),
			alCons(ecMap, ecAcc),
		)
	}
}

// Initial queued-block set of the liveness worklists holding the blocks of `bs`: a fixnum bitmask for at most 60
// blocks, else a block-set word vector (xa-air-ra-bset-has).
func xaAirRaLivWlInit(bs any, nblks any) any {
	if (nblks <= 60) {
		return xaAirRaBmFromListLoop(bs, 0)
	} else {
		return xaAirRaBsetFill(bs, i64VecMake(alWrap((alShr(nblks, 5) + 1)), 0))
	}
}

// Enqueues the predecessor entries `pv[base + k]` (`k` in [k, e)) not already in the queued-block set `in-wl`; returns
// `(cons q in-wl)`.
func xaAirRaLivQPushPv(pv any, base any, k any, e any, q any, inWl any) any {
	if (k >= e) {
		return alCons(q, inWl)
	} else {
		b := alVecRef(pv, alWrap((base + k)))
		if alTruthy(xaAirRaBsetHas(inWl, b)) {
			return xaAirRaLivQPushPv(pv, base, alWrap((k + 1)), e, q, inWl)
		} else {
			return xaAirRaLivQPushPv(pv, base, alWrap((k + 1)), e, xaAirRaQPush(b, q), xaAirRaBsetAdd(inWl, b))
		}
	}
}

// Evaluates `live-out(B) = U_{S in succs(B)} ((live-in(S) \ params(S)) U ec-srcs(B->S))` on sorted integer sets
// (`live-in`: a persistent array, xa-air-ra-pa-ref).
func xaAirRaLivComputeOut(succs any, nblks any, liveIn any, paramVec any, ecMap any, acc any) any {
	if (succs == nil) {
		return acc
	} else {
		s := alHead(succs)
		if ((s >= 0) && (s < nblks)) {
			sIn := xaAirRaPaRef(liveIn, s)
			ecSrcs := xaAirRaAlistGetInt(s, ecMap)
			acc1 := func() any { if (sIn == nil) { return acc }; return xaAirRaIsetUnionDiff(acc, sIn, alVecRef(paramVec, s)) }()
			return xaAirRaLivComputeOut(
				alTail(succs),
				nblks,
				liveIn,
				paramVec,
				ecMap,
				func() any { if (ecSrcs == nil) { return acc1 }; return xaAirRaIsetUnion(acc1, ecSrcs) }(),
			)
		} else {
			return xaAirRaLivComputeOut(alTail(succs), nblks, liveIn, paramVec, ecMap, acc)
		}
	}
}

// Backward chaotic worklist computing sorted-set `live-in`/`live-out` fixpoints (persistent arrays) with an iteration
// cap against DoS; predecessors come from the table `pv`, queued blocks are the block set `in-wl`.
func xaAirRaLivWlLoop(q any, inWl any, blks any, nblks any, useVec any, defVec any, paramVec any, ecVec any, pv any, liveIn any, liveOut any, iters any, maxIters any) any {
	if alTruthy(xaAirRaQEmptyP(q)) {
		return []any{liveIn, liveOut, iters, nil}
	} else if ((maxIters > 0) && (iters >= maxIters)) {
		return []any{liveIn, liveOut, iters, true}
	} else {
		pop := xaAirRaQPop(q)
		bid := alHead(pop)
		q1 := alTail(pop)
		inWl1 := xaAirRaBsetDel(inWl, bid)
		blk := alVecRef(blks, bid)
		newOut := xaAirRaLivComputeOut(alVecRef(blk, 5), nblks, liveIn, paramVec, alVecRef(ecVec, bid), nil)
		oldIn := xaAirRaPaRef(liveIn, bid)
		oldOut := xaAirRaPaRef(liveOut, bid)
		outSame := xaAirRaIsetEqP(oldOut, newOut)
		keepIn := alAnd(outSame, func() any { return (!(oldIn == nil)) })
		newIn := func() any { if alTruthy(keepIn) { return oldIn }; return xaAirRaIsetUnionDiff(alVecRef(useVec, bid), newOut, alVecRef(defVec, bid)) }()
		liveOut1 := func() any { if alTruthy(outSame) { return liveOut }; return xaAirRaPaSet(liveOut, bid, newOut) }()
		if (alTruthy(keepIn) || alTruthy(xaAirRaIsetEqP(oldIn, newIn))) {
			return xaAirRaLivWlLoop(
				q1,
				inWl1,
				blks,
				nblks,
				useVec,
				defVec,
				paramVec,
				ecVec,
				pv,
				liveIn,
				liveOut1,
				alWrap((iters + 1)),
				maxIters,
			)
		} else {
			pr := xaAirRaLivQPushPv(
				pv,
				alWrap((2 * nblks)),
				xaAirRaLpStart(pv, bid),
				alVecRef(pv, bid),
				q1,
				inWl1,
			)
			return xaAirRaLivWlLoop(
				alHead(pr),
				alTail(pr),
				blks,
				nblks,
				useVec,
				defVec,
				paramVec,
				ecVec,
				pv,
				xaAirRaPaSet(liveIn, bid, newIn),
				liveOut1,
				alWrap((iters + 1)),
				maxIters,
			)
		}
	}
}

// Checks whether every vreg ID fits in `0..59`, enabling the fast 60-bit fixnum bitmask liveness path.
func xaAirRaLivVregsBmOkP(vregs any, i any, n any) any {
	if (i >= n) {
		return true
	} else {
		vid := alVecRef(alVecRef(vregs, i), 0)
		if (numberp(vid) && (vid >= 0) && (vid < 60)) {
			return xaAirRaLivVregsBmOkP(vregs, alWrap((i + 1)), n)
		} else {
			return nil
		}
	}
}

// Accumulates upward-exposed uses into a 60-bit bitmask, returning `-1` on out-of-range vreg IDs.
func xaAirRaLivBmScanUses(opnds any, defBm any, useBm any) any {
	if (opnds == nil) {
		return useBm
	} else if (useBm < 0) {
		return -1
	} else {
		v := alVecRef(alHead(opnds), 1)
		if ((!numberp(v)) || (v < 0) || (v >= 60)) {
			return -1
		} else {
			bit := alWrap(alShl(1, v))
			if ((defBm & bit) == 0) {
				return xaAirRaLivBmScanUses(alTail(opnds), defBm, (useBm | bit))
			} else {
				return xaAirRaLivBmScanUses(alTail(opnds), defBm, useBm)
			}
		}
	}
}

// Accumulates block definitions into a 60-bit bitmask, returning `-1` on out-of-range vreg IDs.
func xaAirRaLivBmScanDefs(opnds any, defBm any) any {
	if (opnds == nil) {
		return defBm
	} else {
		v := alVecRef(alHead(opnds), 1)
		if ((!numberp(v)) || (v < 0) || (v >= 60)) {
			return -1
		} else {
			return xaAirRaLivBmScanDefs(alTail(opnds), (defBm | alWrap(alShl(1, v))))
		}
	}
}

// Scans one block's instructions into `(use-bm def-bm has-arena)` bitmasks, returning `nil` if any vreg ID >= 60.
func xaAirRaLivBmBlkUdInsts(minsts any, i any, n any, useBm any, defBm any, hasA any) any {
	if (i >= n) {
		return []any{useBm, defBm, hasA}
	} else {
		mi := alVecRef(minsts, i)
		ha := alOr(hasA, func() any { return (!((alVecRef(mi, 4) & 16) == 0)) })
		ubm := xaAirRaLivBmScanUses(alVecRef(mi, 1), defBm, useBm)
		if (ubm < 0) {
			return nil
		} else {
			dbm := xaAirRaLivBmScanDefs(alVecRef(mi, 2), defBm)
			if (dbm < 0) {
				return nil
			} else {
				return xaAirRaLivBmBlkUdInsts(minsts, alWrap((i + 1)), n, ubm, dbm, ha)
			}
		}
	}
}

// Encodes outgoing edge-copy source vregs into a 60-bit bitmask for the fast liveness path.
func xaAirRaLivBmEcSrcs(pairs any, acc any) any {
	if (pairs == nil) {
		return acc
	} else {
		v := alTail(alHead(pairs))
		if ((!numberp(v)) || (v < 0) || (v >= 60)) {
			return -1
		} else {
			return xaAirRaLivBmEcSrcs(alTail(pairs), (acc | alWrap(alShl(1, v))))
		}
	}
}

// Builds a per-successor association list of edge-copy source bitmasks (`(vec)` when the block has no edge copies),
// returning `nil` if fallback to general sets is needed.
func xaAirRaLivBmEcMapLoop(ecs any, ecMap any) any {
	if (ecs == nil) {
		if (ecMap == nil) {
			return []any{}
		} else {
			return ecMap
		}
	} else {
		e := alHead(ecs)
		sbid := nth(0, e)
		srcs := xaAirRaLivBmEcSrcs(nth(1, e), 0)
		if (srcs < 0) {
			return nil
		} else {
			prev := func() any { if vecp(ecMap) { return nil }; return xaAirRaAlistGetInt(sbid, ecMap) }()
			merged := func() any { if (prev == nil) { return srcs }; return (prev | srcs) }()
			return xaAirRaLivBmEcMapLoop(
				alTail(ecs),
				xaAirRaAlistPutInt(
					sbid,
					merged,
					func() any { if vecp(ecMap) { return nil }; return ecMap }(),
					nil,
				),
			)
		}
	}
}

// Precomputes bitmask use/def/param/edge-copy tables and arena presence for small-vreg functions; returns
// `(use-vec def-vec param-vec ec-vec has-arena)` or nil when an id needs the general solver.
func xaAirRaLivBmPrecomputeLoop(blks any, i any, nblks any, useAcc any, defAcc any, paramAcc any, ecAcc any, hasA any) any {
	if (i >= nblks) {
		return []any{
			xaAirListToVec(reverse(useAcc)),
			xaAirListToVec(reverse(defAcc)),
			xaAirListToVec(reverse(paramAcc)),
			xaAirListToVec(reverse(ecAcc)),
			hasA,
		}
	} else {
		blk := alVecRef(blks, i)
		minsts := alVecRef(blk, 4)
		ud := xaAirRaLivBmBlkUdInsts(minsts, 0, alLen(minsts), 0, 0, hasA)
		if (ud == nil) {
			return nil
		} else {
			pBm := xaAirRaBmFromListLoop(alVecRef(blk, 3), 0)
			if (pBm < 0) {
				return nil
			} else {
				ecMap := xaAirRaLivBmEcMapLoop(alVecRef(blk, 6), nil)
				if (ecMap == nil) {
					return nil
				} else {
					return xaAirRaLivBmPrecomputeLoop(
						blks,
						alWrap((i + 1)),
						nblks,
						alCons(nth(0, ud), useAcc),
						alCons(nth(1, ud), defAcc),
						alCons(pBm, paramAcc),
						alCons(ecMap, ecAcc),
						nth(2, ud),
					)
				}
			}
		}
	}
}

// Initial bitmask-solver state: `2W*n + n + W` zeros with the queued flags of `bs` set when `wl` is -1.
// local
// !unique: -> !i64-vec
func xaAirRaLivStNew(bs any, wl any, w any, n any) []int64 {
	var st []int64 = i64VecMake(alWrap((alWrap((alWrap((alWrap((2 * w)) * n)) + n)) + w)), 0) // !unique
	if (wl < 0) {
		return xaAirRaLivStFlags(bs, alWrap((alWrap((2 * w)) * n)), st)
	} else {
		return st
	}
}

// Sets the queued flags (base slot `base`) of the blocks of `bs`.
// local
// !unique: st: !i64-vec, -> !i64-vec
func xaAirRaLivStFlags(bs any, base any, st []int64) []int64 {
	if (bs == nil) {
		return st
	} else {
		return xaAirRaLivStFlags(alTail(bs), base, i64VecSet(st, alWrap((base + alHead(bs))), 1))
	}
}

// Initial queued set `wl` of a bitmask solver: the fixnum mask of `bs` for at most 60 blocks, else -1 (flags in `st`).
func xaAirRaLivStWl(bs any, nblks any) any {
	if (nblks <= 60) {
		b0 := xaAirRaBmFromListLoop(bs, 0)
		if (b0 < 0) {
			return -1
		} else {
			return b0
		}
	} else {
		return -1
	}
}

// 60-bit live-out of a block: ORs `(live-in(S) & ~params(S)) | ec-srcs(B->S)` over its successors `succs` into the
// scratch slot `st[3n]`.
// local
// !unique: st: !i64-vec, -> !i64-vec
func xaAirRaLivBmOut(succs any, n any, paramVec any, ecMap any, acc any, st []int64) []int64 {
	if (succs == nil) {
		return i64VecSet(st, alWrap((3 * n)), acc)
	} else {
		s := alHead(succs)
		if ((s >= 0) && (s < n)) {
			ec0 := func() any { if vecp(ecMap) { return nil }; return xaAirRaAlistGetInt(s, ecMap) }()
			edgeLive := (xaAirRaBmAndnot(alVecRef(st, s), alVecRef(paramVec, s)) | func() any { if (ec0 == nil) { return 0 }; return ec0 }())
			return xaAirRaLivBmOut(alTail(succs), n, paramVec, ecMap, (acc | edgeLive), st)
		} else {
			return xaAirRaLivBmOut(alTail(succs), n, paramVec, ecMap, acc, st)
		}
	}
}

// 60-bit worklist (see the section comment): one state read per successor and at most two writes per work item.
// local
// !unique: st: !i64-vec
func xaAirRaLivBmWlLoop(q any, wl any, k any, e any, blks any, n any, useVec any, defVec any, paramVec any, ecVec any, pv any, st []int64, iters any, maxIters any) any {
	if (k < e) {
		b := alVecRef(pv, alWrap((alWrap((2 * n)) + k)))
		if (wl >= 0) {
			bit := alWrap(alShl(1, b))
			if ((wl & bit) == 0) {
				return xaAirRaLivBmWlLoop(
					xaAirRaQPush(b, q),
					(wl | bit),
					alWrap((k + 1)),
					e,
					blks,
					n,
					useVec,
					defVec,
					paramVec,
					ecVec,
					pv,
					st,
					iters,
					maxIters,
				)
			} else {
				return xaAirRaLivBmWlLoop(
					q,
					wl,
					alWrap((k + 1)),
					e,
					blks,
					n,
					useVec,
					defVec,
					paramVec,
					ecVec,
					pv,
					st,
					iters,
					maxIters,
				)
			}
		} else if (alVecRef(st, alWrap((alWrap((2 * n)) + b))) == 0) {
			return xaAirRaLivBmWlLoop(
				xaAirRaQPush(b, q),
				wl,
				alWrap((k + 1)),
				e,
				blks,
				n,
				useVec,
				defVec,
				paramVec,
				ecVec,
				pv,
				i64VecSet(st, alWrap((alWrap((2 * n)) + b)), 1),
				iters,
				maxIters,
			)
		} else {
			return xaAirRaLivBmWlLoop(
				q,
				wl,
				alWrap((k + 1)),
				e,
				blks,
				n,
				useVec,
				defVec,
				paramVec,
				ecVec,
				pv,
				st,
				iters,
				maxIters,
			)
		}
	} else if alTruthy(xaAirRaQEmptyP(q)) {
		return []any{st, iters, nil}
	} else if ((maxIters > 0) && (iters >= maxIters)) {
		return []any{st, iters, true}
	} else {
		pop := xaAirRaQPop(q)
		bid := alHead(pop)
		q1 := alTail(pop)
		var st1 []int64 = func() any { if (wl < 0) { return i64VecSet(st, alWrap((alWrap((2 * n)) + bid)), 0) }; return st }() // !unique
		var st2 []int64 = xaAirRaLivBmOut(alVecRef(alVecRef(blks, bid), 5), n, paramVec, alVecRef(ecVec, bid), 0, st1) // !unique
		newOut := alVecRef(st2, alWrap((3 * n)))
		newIn := (alVecRef(useVec, bid) | xaAirRaBmAndnot(newOut, alVecRef(defVec, bid)))
		sameIn := (newIn == alVecRef(st2, bid))
		var st3 []int64 = func() any { if (alTruthy(sameIn) && (newOut == alVecRef(st2, alWrap((n + bid))))) { return st2 }; return i64VecSet(i64VecSet(st2, bid, newIn), alWrap((n + bid)), newOut) }() // !unique
		wl1 := func() any { if (wl < 0) { return wl }; return xaAirRaBmAndnot(wl, alWrap(alShl(1, bid))) }()
		if alTruthy(sameIn) {
			return xaAirRaLivBmWlLoop(
				q1,
				wl1,
				0,
				0,
				blks,
				n,
				useVec,
				defVec,
				paramVec,
				ecVec,
				pv,
				st3,
				alWrap((iters + 1)),
				maxIters,
			)
		} else {
			return xaAirRaLivBmWlLoop(
				q1,
				wl1,
				xaAirRaLpStart(pv, bid),
				alVecRef(pv, bid),
				blks,
				n,
				useVec,
				defVec,
				paramVec,
				ecVec,
				pv,
				st3,
				alWrap((iters + 1)),
				maxIters,
			)
		}
	}
}

// Decodes the live-in and live-out masks of blocks [i, n) of a 60-bit solver state `st` in one pass.
func xaAirRaLivBmDecode(i any, n any, st any, ins any, outs any) any {
	if (i >= n) {
		return alCons(xaAirListToVec(reverse(ins)), xaAirListToVec(reverse(outs)))
	} else {
		return xaAirRaLivBmDecode(
			alWrap((i + 1)),
			n,
			st,
			alCons(xaAirRaBmToList(alVecRef(st, i)), ins),
			alCons(xaAirRaBmToList(alVecRef(st, alWrap((n + i)))), outs),
		)
	}
}

// General unbounded-vreg backward liveness solver using sorted integer sets and a bounded FIFO worklist.
func xaAirRaLivenessGeneral(mfn any, order any, maxIters any) any {
	blks := alVecRef(mfn, 3)
	nblks := alLen(blks)
	vregs := alVecRef(mfn, 2)
	nv := alLen(vregs)
	lim := func() any { if ((nv <= 1024) && alTruthy(xaAirRaLivVregsLimOkP(vregs, 0, nv, nv))) { return nv }; return 0 }()
	pre := xaAirRaLivPrecomputeLoop(blks, 0, nblks, lim, nil, nil, nil, nil)
	initFront := reverse(order)
	effMax := func() any { if (numberp(maxIters) && (maxIters > 0)) { return maxIters }; return alWrap((nblks * 32)) }()
	res := xaAirRaLivWlLoop(
		alCons(initFront, nil),
		xaAirRaLivWlInit(initFront, nblks),
		blks,
		nblks,
		nth(0, pre),
		nth(1, pre),
		nth(2, pre),
		nth(3, pre),
		xaAirRaLivPredsPv(blks, nblks),
		xaAirRaPaNew(nblks),
		xaAirRaPaNew(nblks),
		0,
		effMax,
	)
	return []any{
		xaAirRaPaToVec(nth(0, res), 0, nblks, nil),
		xaAirRaPaToVec(nth(1, res), 0, nblks, nil),
		nth(2, res),
		nth(3, res),
		true,
	}
}

// Checks whether all vregs carry valid IDs in `0..lim-1` so a fixed-width bitmask liveness solver applies.
func xaAirRaLivVregsLimOkP(vregs any, i any, n any, lim any) any {
	if (i >= n) {
		return true
	} else {
		vid := alVecRef(alVecRef(vregs, i), 0)
		if (numberp(vid) && (vid >= 0) && (vid < lim)) {
			return xaAirRaLivVregsLimOkP(vregs, alWrap((i + 1)), n, lim)
		} else {
			return nil
		}
	}
}

// 2-word (120-bit) bitmask liveness helpers for functions with 61..120 vregs.
// Scans instruction use operands into a 2-word `(lo . hi)` use bitmask, skipping vregs already defined in the block.
func xaAirRaLivBm2ScanUses(opnds any, d0 any, d1 any, u0 any, u1 any) any {
	if (opnds == nil) {
		return alCons(u0, u1)
	} else {
		v := alVecRef(alHead(opnds), 1)
		if ((!numberp(v)) || (v < 0) || (v >= 120)) {
			return nil
		} else if (v < 60) {
			bit := alWrap(alShl(1, v))
			return xaAirRaLivBm2ScanUses(
				alTail(opnds),
				d0,
				d1,
				func() any { if ((d0 & bit) == 0) { return (u0 | bit) }; return u0 }(),
				u1,
			)
		} else {
			bit := alWrap(alShl(1, alWrap((v - 60))))
			return xaAirRaLivBm2ScanUses(
				alTail(opnds),
				d0,
				d1,
				u0,
				func() any { if ((d1 & bit) == 0) { return (u1 | bit) }; return u1 }(),
			)
		}
	}
}

// Scans instruction def operands into a 2-word `(lo . hi)` def bitmask.
func xaAirRaLivBm2ScanDefs(opnds any, d0 any, d1 any) any {
	if (opnds == nil) {
		return alCons(d0, d1)
	} else {
		v := alVecRef(alHead(opnds), 1)
		if ((!numberp(v)) || (v < 0) || (v >= 120)) {
			return nil
		} else if (v < 60) {
			return xaAirRaLivBm2ScanDefs(alTail(opnds), (d0 | alWrap(alShl(1, v))), d1)
		} else {
			return xaAirRaLivBm2ScanDefs(alTail(opnds), d0, (d1 | alWrap(alShl(1, alWrap((v - 60))))))
		}
	}
}

// Computes 2-word `(use-pair def-pair has-arena)` for one block's instructions.
func xaAirRaLivBm2BlkUd(minsts any, i any, n any, u0 any, u1 any, d0 any, d1 any, hasA any) any {
	if (i >= n) {
		return []any{alCons(u0, u1), alCons(d0, d1), hasA}
	} else {
		mi := alVecRef(minsts, i)
		ha := alOr(hasA, func() any { return (!((alVecRef(mi, 4) & 16) == 0)) })
		ur := xaAirRaLivBm2ScanUses(alVecRef(mi, 1), d0, d1, u0, u1)
		if (ur == nil) {
			return nil
		} else {
			dr := xaAirRaLivBm2ScanDefs(alVecRef(mi, 2), d0, d1)
			if (dr == nil) {
				return nil
			} else {
				return xaAirRaLivBm2BlkUd(
					minsts,
					alWrap((i + 1)),
					n,
					alHead(ur),
					alTail(ur),
					alHead(dr),
					alTail(dr),
					ha,
				)
			}
		}
	}
}

// Encodes a list of vreg IDs in `0..119` into a 2-word `(lo . hi)` bitmask, or nil on out-of-range.
func xaAirRaBm2FromList(xs any, w0 any, w1 any) any {
	if (xs == nil) {
		return alCons(w0, w1)
	} else {
		v := alHead(xs)
		if ((!numberp(v)) || (v < 0) || (v >= 120)) {
			return nil
		} else if (v < 60) {
			return xaAirRaBm2FromList(alTail(xs), (w0 | alWrap(alShl(1, v))), w1)
		} else {
			return xaAirRaBm2FromList(alTail(xs), w0, (w1 | alWrap(alShl(1, alWrap((v - 60))))))
		}
	}
}

// Encodes edge-copy source vreg IDs in `0..119` into a 2-word `(lo . hi)` bitmask, or nil on out-of-range.
func xaAirRaLivBm2EcSrcs(pairs any, w0 any, w1 any) any {
	if (pairs == nil) {
		return alCons(w0, w1)
	} else {
		v := alTail(alHead(pairs))
		if ((!numberp(v)) || (v < 0) || (v >= 120)) {
			return nil
		} else if (v < 60) {
			return xaAirRaLivBm2EcSrcs(alTail(pairs), (w0 | alWrap(alShl(1, v))), w1)
		} else {
			return xaAirRaLivBm2EcSrcs(alTail(pairs), w0, (w1 | alWrap(alShl(1, alWrap((v - 60))))))
		}
	}
}

// Builds a per-successor assoc list of 2-word edge-copy source bitmasks, or nil if out-of-range.
func xaAirRaLivBm2EcMap(ecs any, ecMap any) any {
	if (ecs == nil) {
		if (ecMap == nil) {
			return []any{}
		} else {
			return ecMap
		}
	} else {
		e := alHead(ecs)
		sbid := nth(0, e)
		srcs := xaAirRaLivBm2EcSrcs(nth(1, e), 0, 0)
		if (srcs == nil) {
			return nil
		} else {
			prev := func() any { if vecp(ecMap) { return nil }; return xaAirRaAlistGetInt(sbid, ecMap) }()
			merged := func() any { if (prev == nil) { return srcs }; return alCons((alHead(prev) | alHead(srcs)), (alTail(prev) | alTail(srcs))) }()
			return xaAirRaLivBm2EcMap(
				alTail(ecs),
				xaAirRaAlistPutInt(
					sbid,
					merged,
					func() any { if vecp(ecMap) { return nil }; return ecMap }(),
					nil,
				),
			)
		}
	}
}

// Precomputes 2-word bitmask tables and arena presence across all blocks; returns
// `(use-vec def-vec param-vec ec-vec has-arena)` or nil.
func xaAirRaLivBm2Precompute(blks any, i any, nblks any, useAcc any, defAcc any, paramAcc any, ecAcc any, hasA any) any {
	if (i >= nblks) {
		return []any{
			xaAirListToVec(reverse(useAcc)),
			xaAirListToVec(reverse(defAcc)),
			xaAirListToVec(reverse(paramAcc)),
			xaAirListToVec(reverse(ecAcc)),
			hasA,
		}
	} else {
		blk := alVecRef(blks, i)
		minsts := alVecRef(blk, 4)
		ud := xaAirRaLivBm2BlkUd(minsts, 0, alLen(minsts), 0, 0, 0, 0, hasA)
		if (ud == nil) {
			return nil
		} else {
			pBm := xaAirRaBm2FromList(alVecRef(blk, 3), 0, 0)
			if (pBm == nil) {
				return nil
			} else {
				ecMap := xaAirRaLivBm2EcMap(alVecRef(blk, 6), nil)
				if (ecMap == nil) {
					return nil
				} else {
					return xaAirRaLivBm2Precompute(
						blks,
						alWrap((i + 1)),
						nblks,
						alCons(nth(0, ud), useAcc),
						alCons(nth(1, ud), defAcc),
						alCons(pBm, paramAcc),
						alCons(ecMap, ecAcc),
						nth(2, ud),
					)
				}
			}
		}
	}
}

// 120-bit live-out of a block over its successors `succs` (live-in words `st[2s]`, `st[2s+1]`) into the scratch
// slots `st[5n]`, `st[5n+1]`.
// local
// !unique: st: !i64-vec, -> !i64-vec
func xaAirRaLivBm2Out(succs any, n any, paramVec any, ecMap any, a0 any, a1 any, st []int64) []int64 {
	if (succs == nil) {
		return i64VecSet(i64VecSet(st, alWrap((5 * n)), a0), alWrap((alWrap((5 * n)) + 1)), a1)
	} else {
		s := alHead(succs)
		if ((s >= 0) && (s < n)) {
			sp := alVecRef(paramVec, s)
			ec := func() any { if vecp(ecMap) { return nil }; return xaAirRaAlistGetInt(s, ecMap) }()
			e0 := (xaAirRaBmAndnot(alVecRef(st, alWrap((2 * s))), alHead(sp)) | func() any { if (ec == nil) { return 0 }; return alHead(ec) }())
			e1 := (xaAirRaBmAndnot(alVecRef(st, alWrap((alWrap((2 * s)) + 1))), alTail(sp)) | func() any { if (ec == nil) { return 0 }; return alTail(ec) }())
			return xaAirRaLivBm2Out(alTail(succs), n, paramVec, ecMap, (a0 | e0), (a1 | e1), st)
		} else {
			return xaAirRaLivBm2Out(alTail(succs), n, paramVec, ecMap, a0, a1, st)
		}
	}
}

// 120-bit worklist (see the bitmask solver section comment, W = 2).
// local
// !unique: st: !i64-vec
func xaAirRaLivBm2WlLoop(q any, wl any, k any, e any, blks any, n any, useVec any, defVec any, paramVec any, ecVec any, pv any, st []int64, iters any, maxIters any) any {
	if (k < e) {
		b := alVecRef(pv, alWrap((alWrap((2 * n)) + k)))
		if (wl >= 0) {
			bit := alWrap(alShl(1, b))
			if ((wl & bit) == 0) {
				return xaAirRaLivBm2WlLoop(
					xaAirRaQPush(b, q),
					(wl | bit),
					alWrap((k + 1)),
					e,
					blks,
					n,
					useVec,
					defVec,
					paramVec,
					ecVec,
					pv,
					st,
					iters,
					maxIters,
				)
			} else {
				return xaAirRaLivBm2WlLoop(
					q,
					wl,
					alWrap((k + 1)),
					e,
					blks,
					n,
					useVec,
					defVec,
					paramVec,
					ecVec,
					pv,
					st,
					iters,
					maxIters,
				)
			}
		} else if (alVecRef(st, alWrap((alWrap((4 * n)) + b))) == 0) {
			return xaAirRaLivBm2WlLoop(
				xaAirRaQPush(b, q),
				wl,
				alWrap((k + 1)),
				e,
				blks,
				n,
				useVec,
				defVec,
				paramVec,
				ecVec,
				pv,
				i64VecSet(st, alWrap((alWrap((4 * n)) + b)), 1),
				iters,
				maxIters,
			)
		} else {
			return xaAirRaLivBm2WlLoop(
				q,
				wl,
				alWrap((k + 1)),
				e,
				blks,
				n,
				useVec,
				defVec,
				paramVec,
				ecVec,
				pv,
				st,
				iters,
				maxIters,
			)
		}
	} else if alTruthy(xaAirRaQEmptyP(q)) {
		return []any{st, iters, nil}
	} else if ((maxIters > 0) && (iters >= maxIters)) {
		return []any{st, iters, true}
	} else {
		pop := xaAirRaQPop(q)
		bid := alHead(pop)
		q1 := alTail(pop)
		var st1 []int64 = func() any { if (wl < 0) { return i64VecSet(st, alWrap((alWrap((4 * n)) + bid)), 0) }; return st }() // !unique
		var st2 []int64 = xaAirRaLivBm2Out(alVecRef(alVecRef(blks, bid), 5), n, paramVec, alVecRef(ecVec, bid), 0, 0, st1) // !unique
		no0 := alVecRef(st2, alWrap((5 * n)))
		no1 := alVecRef(st2, alWrap((alWrap((5 * n)) + 1)))
		uv := alVecRef(useVec, bid)
		dv := alVecRef(defVec, bid)
		ni0 := (alHead(uv) | xaAirRaBmAndnot(no0, alHead(dv)))
		ni1 := (alTail(uv) | xaAirRaBmAndnot(no1, alTail(dv)))
		ib := alWrap((2 * bid))
		ob := alWrap((alWrap((2 * n)) + ib))
		inSame := ((ni0 == alVecRef(st2, ib)) && (ni1 == alVecRef(st2, alWrap((ib + 1)))))
		outSame := ((no0 == alVecRef(st2, ob)) && (no1 == alVecRef(st2, alWrap((ob + 1)))))
		var st3 []int64 = func() any { if alTruthy(outSame) { return st2 }; return i64VecSet(i64VecSet(st2, ob, no0), alWrap((ob + 1)), no1) }() // !unique
		var st4 []int64 = func() any { if alTruthy(inSame) { return st3 }; return i64VecSet(i64VecSet(st3, ib, ni0), alWrap((ib + 1)), ni1) }() // !unique
		wl1 := func() any { if (wl < 0) { return wl }; return xaAirRaBmAndnot(wl, alWrap(alShl(1, bid))) }()
		if alTruthy(inSame) {
			return xaAirRaLivBm2WlLoop(
				q1,
				wl1,
				0,
				0,
				blks,
				n,
				useVec,
				defVec,
				paramVec,
				ecVec,
				pv,
				st4,
				alWrap((iters + 1)),
				maxIters,
			)
		} else {
			return xaAirRaLivBm2WlLoop(
				q1,
				wl1,
				xaAirRaLpStart(pv, bid),
				alVecRef(pv, bid),
				blks,
				n,
				useVec,
				defVec,
				paramVec,
				ecVec,
				pv,
				st4,
				alWrap((iters + 1)),
				maxIters,
			)
		}
	}
}

// Decodes the 2-word sets of blocks [i, n) at word base `base` of a 120-bit solver state `st` into canonical
// ascending integer-set lists (a block vector).
func xaAirRaLivBm2Decode(st any, base any, i any, n any, acc any) any {
	if (i >= n) {
		return xaAirListToVec(reverse(acc))
	} else {
		k := alWrap((base + alWrap((2 * i))))
		return xaAirRaLivBm2Decode(
			st,
			base,
			alWrap((i + 1)),
			n,
			alCons(reverse(
				xaAirRaBmToListRev(
					alVecRef(st, alWrap((k + 1))),
					60,
					xaAirRaBmToListRev(alVecRef(st, k), 0, nil),
				),
			), acc),
		)
	}
}

// 4-word (240-bit) bitmask liveness helpers for functions with 121..240 vregs (zero inner loops).
// Scans use operands into a 4-word `(vec u0 u1 u2 u3)` bitmask, skipping vregs already defined in the block.
func xaAirRaLivBm4ScanUses(opnds any, d0 any, d1 any, d2 any, d3 any, u0 any, u1 any, u2 any, u3 any) any {
	if (opnds == nil) {
		return []any{u0, u1, u2, u3}
	} else {
		v := alVecRef(alHead(opnds), 1)
		if ((!numberp(v)) || (v < 0) || (v >= 240)) {
			return nil
		} else if (v < 120) {
			if (v < 60) {
				bit := alWrap(alShl(1, v))
				return xaAirRaLivBm4ScanUses(
					alTail(opnds),
					d0,
					d1,
					d2,
					d3,
					func() any { if ((d0 & bit) == 0) { return (u0 | bit) }; return u0 }(),
					u1,
					u2,
					u3,
				)
			} else {
				bit := alWrap(alShl(1, alWrap((v - 60))))
				return xaAirRaLivBm4ScanUses(
					alTail(opnds),
					d0,
					d1,
					d2,
					d3,
					u0,
					func() any { if ((d1 & bit) == 0) { return (u1 | bit) }; return u1 }(),
					u2,
					u3,
				)
			}
		} else if (v < 180) {
			bit := alWrap(alShl(1, alWrap((v - 120))))
			return xaAirRaLivBm4ScanUses(
				alTail(opnds),
				d0,
				d1,
				d2,
				d3,
				u0,
				u1,
				func() any { if ((d2 & bit) == 0) { return (u2 | bit) }; return u2 }(),
				u3,
			)
		} else {
			bit := alWrap(alShl(1, alWrap((v - 180))))
			return xaAirRaLivBm4ScanUses(
				alTail(opnds),
				d0,
				d1,
				d2,
				d3,
				u0,
				u1,
				u2,
				func() any { if ((d3 & bit) == 0) { return (u3 | bit) }; return u3 }(),
			)
		}
	}
}

// Scans def operands into a 4-word `(vec d0 d1 d2 d3)` bitmask.
func xaAirRaLivBm4ScanDefs(opnds any, d0 any, d1 any, d2 any, d3 any) any {
	if (opnds == nil) {
		return []any{d0, d1, d2, d3}
	} else {
		v := alVecRef(alHead(opnds), 1)
		if ((!numberp(v)) || (v < 0) || (v >= 240)) {
			return nil
		} else if (v < 120) {
			if (v < 60) {
				return xaAirRaLivBm4ScanDefs(alTail(opnds), (d0 | alWrap(alShl(1, v))), d1, d2, d3)
			} else {
				return xaAirRaLivBm4ScanDefs(alTail(opnds), d0, (d1 | alWrap(alShl(1, alWrap((v - 60))))), d2, d3)
			}
		} else if (v < 180) {
			return xaAirRaLivBm4ScanDefs(alTail(opnds), d0, d1, (d2 | alWrap(alShl(1, alWrap((v - 120))))), d3)
		} else {
			return xaAirRaLivBm4ScanDefs(alTail(opnds), d0, d1, d2, (d3 | alWrap(alShl(1, alWrap((v - 180))))))
		}
	}
}

// Computes 4-word `(use-vec def-vec has-arena)` for one block's instructions.
func xaAirRaLivBm4BlkUd(minsts any, i any, n any, u0 any, u1 any, u2 any, u3 any, d0 any, d1 any, d2 any, d3 any, hasA any) any {
	if (i >= n) {
		return []any{[]any{u0, u1, u2, u3}, []any{d0, d1, d2, d3}, hasA}
	} else {
		mi := alVecRef(minsts, i)
		ha := alOr(hasA, func() any { return (!((alVecRef(mi, 4) & 16) == 0)) })
		ur := xaAirRaLivBm4ScanUses(alVecRef(mi, 1), d0, d1, d2, d3, u0, u1, u2, u3)
		if (ur == nil) {
			return nil
		} else {
			dr := xaAirRaLivBm4ScanDefs(alVecRef(mi, 2), d0, d1, d2, d3)
			if (dr == nil) {
				return nil
			} else {
				return xaAirRaLivBm4BlkUd(
					minsts,
					alWrap((i + 1)),
					n,
					alVecRef(ur, 0),
					alVecRef(ur, 1),
					alVecRef(ur, 2),
					alVecRef(ur, 3),
					alVecRef(dr, 0),
					alVecRef(dr, 1),
					alVecRef(dr, 2),
					alVecRef(dr, 3),
					ha,
				)
			}
		}
	}
}

// Encodes integer IDs in `0..239` into a 4-word vector bitmask, or nil on out-of-range.
func xaAirRaBm4FromList(xs any, w0 any, w1 any, w2 any, w3 any) any {
	if (xs == nil) {
		return []any{w0, w1, w2, w3}
	} else {
		v := alHead(xs)
		if ((!numberp(v)) || (v < 0) || (v >= 240)) {
			return nil
		} else if (v < 120) {
			if (v < 60) {
				return xaAirRaBm4FromList(alTail(xs), (w0 | alWrap(alShl(1, v))), w1, w2, w3)
			} else {
				return xaAirRaBm4FromList(alTail(xs), w0, (w1 | alWrap(alShl(1, alWrap((v - 60))))), w2, w3)
			}
		} else if (v < 180) {
			return xaAirRaBm4FromList(alTail(xs), w0, w1, (w2 | alWrap(alShl(1, alWrap((v - 120))))), w3)
		} else {
			return xaAirRaBm4FromList(alTail(xs), w0, w1, w2, (w3 | alWrap(alShl(1, alWrap((v - 180))))))
		}
	}
}

// Encodes edge-copy source vreg IDs in `0..239` into a 4-word vector bitmask, or nil on out-of-range.
func xaAirRaLivBm4EcSrcs(pairs any, w0 any, w1 any, w2 any, w3 any) any {
	if (pairs == nil) {
		return []any{w0, w1, w2, w3}
	} else {
		v := alTail(alHead(pairs))
		if ((!numberp(v)) || (v < 0) || (v >= 240)) {
			return nil
		} else if (v < 120) {
			if (v < 60) {
				return xaAirRaLivBm4EcSrcs(alTail(pairs), (w0 | alWrap(alShl(1, v))), w1, w2, w3)
			} else {
				return xaAirRaLivBm4EcSrcs(alTail(pairs), w0, (w1 | alWrap(alShl(1, alWrap((v - 60))))), w2, w3)
			}
		} else if (v < 180) {
			return xaAirRaLivBm4EcSrcs(alTail(pairs), w0, w1, (w2 | alWrap(alShl(1, alWrap((v - 120))))), w3)
		} else {
			return xaAirRaLivBm4EcSrcs(alTail(pairs), w0, w1, w2, (w3 | alWrap(alShl(1, alWrap((v - 180))))))
		}
	}
}

// Builds a per-successor assoc list of 4-word edge-copy source bitmasks, or nil if out-of-range.
func xaAirRaLivBm4EcMap(ecs any, ecMap any) any {
	if (ecs == nil) {
		if (ecMap == nil) {
			return []any{}
		} else {
			return ecMap
		}
	} else {
		e := alHead(ecs)
		sbid := nth(0, e)
		srcs := xaAirRaLivBm4EcSrcs(nth(1, e), 0, 0, 0, 0)
		if (srcs == nil) {
			return nil
		} else {
			prev := func() any { if vecp(ecMap) { return nil }; return xaAirRaAlistGetInt(sbid, ecMap) }()
			merged := func() any {
				if (prev == nil) {
					return srcs
				} else {
					return []any{
						(alVecRef(prev, 0) | alVecRef(srcs, 0)),
						(alVecRef(prev, 1) | alVecRef(srcs, 1)),
						(alVecRef(prev, 2) | alVecRef(srcs, 2)),
						(alVecRef(prev, 3) | alVecRef(srcs, 3)),
					}
				}
			}()
			return xaAirRaLivBm4EcMap(
				alTail(ecs),
				xaAirRaAlistPutInt(
					sbid,
					merged,
					func() any { if vecp(ecMap) { return nil }; return ecMap }(),
					nil,
				),
			)
		}
	}
}

// Precomputes 4-word bitmask tables and arena presence across all blocks; returns
// `(use-vec def-vec param-vec ec-vec has-arena)` or nil.
func xaAirRaLivBm4Precompute(blks any, i any, nblks any, useAcc any, defAcc any, paramAcc any, ecAcc any, hasA any) any {
	if (i >= nblks) {
		return []any{
			xaAirListToVec(reverse(useAcc)),
			xaAirListToVec(reverse(defAcc)),
			xaAirListToVec(reverse(paramAcc)),
			xaAirListToVec(reverse(ecAcc)),
			hasA,
		}
	} else {
		blk := alVecRef(blks, i)
		minsts := alVecRef(blk, 4)
		ud := xaAirRaLivBm4BlkUd(minsts, 0, alLen(minsts), 0, 0, 0, 0, 0, 0, 0, 0, hasA)
		if (ud == nil) {
			return nil
		} else {
			pBm := xaAirRaBm4FromList(alVecRef(blk, 3), 0, 0, 0, 0)
			if (pBm == nil) {
				return nil
			} else {
				ecMap := xaAirRaLivBm4EcMap(alVecRef(blk, 6), nil)
				if (ecMap == nil) {
					return nil
				} else {
					return xaAirRaLivBm4Precompute(
						blks,
						alWrap((i + 1)),
						nblks,
						alCons(nth(0, ud), useAcc),
						alCons(nth(1, ud), defAcc),
						alCons(pBm, paramAcc),
						alCons(ecMap, ecAcc),
						nth(2, ud),
					)
				}
			}
		}
	}
}

// 240-bit live-out of a block over its successors `succs` (live-in words `st[4s..4s+3]`) into the scratch slots
// `st[9n..9n+3]`.
// local
// !unique: st: !i64-vec, -> !i64-vec
func xaAirRaLivBm4Out(succs any, n any, paramVec any, ecMap any, a0 any, a1 any, a2 any, a3 any, st []int64) []int64 {
	if (succs == nil) {
		x := alWrap((9 * n))
		return i64VecSet(
			i64VecSet(i64VecSet(i64VecSet(st, x, a0), alWrap((x + 1)), a1), alWrap((x + 2)), a2),
			alWrap((x + 3)),
			a3,
		)
	} else {
		s := alHead(succs)
		if ((s >= 0) && (s < n)) {
			sp := alVecRef(paramVec, s)
			ec := func() any { if vecp(ecMap) { return nil }; return xaAirRaAlistGetInt(s, ecMap) }()
			b := alWrap((4 * s))
			e0 := (xaAirRaBmAndnot(alVecRef(st, b), alVecRef(sp, 0)) | func() any { if (ec == nil) { return 0 }; return alVecRef(ec, 0) }())
			e1 := (xaAirRaBmAndnot(alVecRef(st, alWrap((b + 1))), alVecRef(sp, 1)) | func() any { if (ec == nil) { return 0 }; return alVecRef(ec, 1) }())
			e2 := (xaAirRaBmAndnot(alVecRef(st, alWrap((b + 2))), alVecRef(sp, 2)) | func() any { if (ec == nil) { return 0 }; return alVecRef(ec, 2) }())
			e3 := (xaAirRaBmAndnot(alVecRef(st, alWrap((b + 3))), alVecRef(sp, 3)) | func() any { if (ec == nil) { return 0 }; return alVecRef(ec, 3) }())
			return xaAirRaLivBm4Out(
				alTail(succs),
				n,
				paramVec,
				ecMap,
				(a0 | e0),
				(a1 | e1),
				(a2 | e2),
				(a3 | e3),
				st,
			)
		} else {
			return xaAirRaLivBm4Out(alTail(succs), n, paramVec, ecMap, a0, a1, a2, a3, st)
		}
	}
}

// 240-bit worklist (see the bitmask solver section comment, W = 4).
// local
// !unique: st: !i64-vec
func xaAirRaLivBm4WlLoop(q any, wl any, k any, e any, blks any, n any, useVec any, defVec any, paramVec any, ecVec any, pv any, st []int64, iters any, maxIters any) any {
	if (k < e) {
		b := alVecRef(pv, alWrap((alWrap((2 * n)) + k)))
		if (wl >= 0) {
			bit := alWrap(alShl(1, b))
			if ((wl & bit) == 0) {
				return xaAirRaLivBm4WlLoop(
					xaAirRaQPush(b, q),
					(wl | bit),
					alWrap((k + 1)),
					e,
					blks,
					n,
					useVec,
					defVec,
					paramVec,
					ecVec,
					pv,
					st,
					iters,
					maxIters,
				)
			} else {
				return xaAirRaLivBm4WlLoop(
					q,
					wl,
					alWrap((k + 1)),
					e,
					blks,
					n,
					useVec,
					defVec,
					paramVec,
					ecVec,
					pv,
					st,
					iters,
					maxIters,
				)
			}
		} else if (alVecRef(st, alWrap((alWrap((8 * n)) + b))) == 0) {
			return xaAirRaLivBm4WlLoop(
				xaAirRaQPush(b, q),
				wl,
				alWrap((k + 1)),
				e,
				blks,
				n,
				useVec,
				defVec,
				paramVec,
				ecVec,
				pv,
				i64VecSet(st, alWrap((alWrap((8 * n)) + b)), 1),
				iters,
				maxIters,
			)
		} else {
			return xaAirRaLivBm4WlLoop(
				q,
				wl,
				alWrap((k + 1)),
				e,
				blks,
				n,
				useVec,
				defVec,
				paramVec,
				ecVec,
				pv,
				st,
				iters,
				maxIters,
			)
		}
	} else if alTruthy(xaAirRaQEmptyP(q)) {
		return []any{st, iters, nil}
	} else if ((maxIters > 0) && (iters >= maxIters)) {
		return []any{st, iters, true}
	} else {
		pop := xaAirRaQPop(q)
		bid := alHead(pop)
		q1 := alTail(pop)
		var st1 []int64 = func() any { if (wl < 0) { return i64VecSet(st, alWrap((alWrap((8 * n)) + bid)), 0) }; return st }() // !unique
		var st2 []int64 = xaAirRaLivBm4Out(
			alVecRef(alVecRef(blks, bid), 5),
			n,
			paramVec,
			alVecRef(ecVec, bid),
			0,
			0,
			0,
			0,
			st1,
		) // !unique
		x := alWrap((9 * n))
		no0 := alVecRef(st2, x)
		no1 := alVecRef(st2, alWrap((x + 1)))
		no2 := alVecRef(st2, alWrap((x + 2)))
		no3 := alVecRef(st2, alWrap((x + 3)))
		uv := alVecRef(useVec, bid)
		dv := alVecRef(defVec, bid)
		ni0 := (alVecRef(uv, 0) | xaAirRaBmAndnot(no0, alVecRef(dv, 0)))
		ni1 := (alVecRef(uv, 1) | xaAirRaBmAndnot(no1, alVecRef(dv, 1)))
		ni2 := (alVecRef(uv, 2) | xaAirRaBmAndnot(no2, alVecRef(dv, 2)))
		ni3 := (alVecRef(uv, 3) | xaAirRaBmAndnot(no3, alVecRef(dv, 3)))
		ib := alWrap((4 * bid))
		ob := alWrap((alWrap((4 * n)) + ib))
		inSame := ((ni0 == alVecRef(st2, ib)) &&
			(ni1 == alVecRef(st2, alWrap((ib + 1)))) &&
			(ni2 == alVecRef(st2, alWrap((ib + 2)))) &&
			(ni3 == alVecRef(st2, alWrap((ib + 3)))))
		outSame := ((no0 == alVecRef(st2, ob)) &&
			(no1 == alVecRef(st2, alWrap((ob + 1)))) &&
			(no2 == alVecRef(st2, alWrap((ob + 2)))) &&
			(no3 == alVecRef(st2, alWrap((ob + 3)))))
		var st3 []int64 = func() any {
			if alTruthy(outSame) {
				return st2
			} else {
				return i64VecSet(
					i64VecSet(i64VecSet(i64VecSet(st2, ob, no0), alWrap((ob + 1)), no1), alWrap((ob + 2)), no2),
					alWrap((ob + 3)),
					no3,
				)
			}
		}() // !unique
		var st4 []int64 = func() any {
			if alTruthy(inSame) {
				return st3
			} else {
				return i64VecSet(
					i64VecSet(i64VecSet(i64VecSet(st3, ib, ni0), alWrap((ib + 1)), ni1), alWrap((ib + 2)), ni2),
					alWrap((ib + 3)),
					ni3,
				)
			}
		}() // !unique
		wl1 := func() any { if (wl < 0) { return wl }; return xaAirRaBmAndnot(wl, alWrap(alShl(1, bid))) }()
		if alTruthy(inSame) {
			return xaAirRaLivBm4WlLoop(
				q1,
				wl1,
				0,
				0,
				blks,
				n,
				useVec,
				defVec,
				paramVec,
				ecVec,
				pv,
				st4,
				alWrap((iters + 1)),
				maxIters,
			)
		} else {
			return xaAirRaLivBm4WlLoop(
				q1,
				wl1,
				xaAirRaLpStart(pv, bid),
				alVecRef(pv, bid),
				blks,
				n,
				useVec,
				defVec,
				paramVec,
				ecVec,
				pv,
				st4,
				alWrap((iters + 1)),
				maxIters,
			)
		}
	}
}

// Decodes the 4-word sets of blocks [i, n) at word base `base` of a 240-bit solver state `st` into canonical
// ascending integer-set lists (a block vector).
func xaAirRaLivBm4Decode(st any, base any, i any, n any, acc any) any {
	if (i >= n) {
		return xaAirListToVec(reverse(acc))
	} else {
		k := alWrap((base + alWrap((4 * i))))
		return xaAirRaLivBm4Decode(
			st,
			base,
			alWrap((i + 1)),
			n,
			alCons(reverse(
				xaAirRaBmToListRev(
					alVecRef(st, alWrap((k + 3))),
					180,
					xaAirRaBmToListRev(
						alVecRef(st, alWrap((k + 2))),
						120,
						xaAirRaBmToListRev(
							alVecRef(st, alWrap((k + 1))),
							60,
							xaAirRaBmToListRev(alVecRef(st, k), 0, nil),
						),
					),
				),
			), acc),
		)
	}
}

// General-solver liveness of `mfn` reporting the arena presence `has-a` found by a bitmask precompute (the fallback of
// the bitmask solvers for functions whose state vector would exceed the in-place size cap).
func xaAirRaLivenessGeneralHa(mfn any, order any, maxIters any, hasA any) any {
	g := xaAirRaLivenessGeneral(mfn, order, maxIters)
	return []any{nth(0, g), nth(1, g), nth(2, g), nth(3, g), hasA}
}

// Top-level liveness entry point dispatching to 60-bit, 120-bit, or 240-bit bitmask solvers before falling back
// to sorted integer sets; returns `(live-in live-out iters truncated-p has-arena-p)`. A bitmask solver keeps its
// in-place state vector within 4000 slots (larger vectors leave the nursery, where every in-place update copies).
func xaAirRaLiveness(mfn any, order any, maxIters any) any {
	blks := alVecRef(mfn, 3)
	nblks := alLen(blks)
	vregs := alVecRef(mfn, 2)
	nv := alLen(vregs)
	if (nblks == 0) {
		return []any{[]any{}, []any{}, 0, nil, nil}
	} else if ((nv <= 60) && alTruthy(xaAirRaLivVregsBmOkP(vregs, 0, nv))) {
		pre := xaAirRaLivBmPrecomputeLoop(blks, 0, nblks, nil, nil, nil, nil, nil)
		if (pre == nil) {
			return xaAirRaLivenessGeneral(mfn, order, maxIters)
		} else if (nblks > 1333) {
			return xaAirRaLivenessGeneralHa(mfn, order, maxIters, nth(4, pre))
		} else {
			initFront := reverse(order)
			wl := xaAirRaLivStWl(initFront, nblks)
			effMax := func() any { if (numberp(maxIters) && (maxIters > 0)) { return maxIters }; return alWrap((nblks * 32)) }()
			res := xaAirRaLivBmWlLoop(
				alCons(initFront, nil),
				wl,
				0,
				0,
				blks,
				nblks,
				nth(0, pre),
				nth(1, pre),
				nth(2, pre),
				nth(3, pre),
				xaAirRaLivPredsPv(blks, nblks),
				xaAirRaLivStNew(initFront, wl, 1, nblks),
				0,
				effMax,
			)
			sets := xaAirRaLivBmDecode(0, nblks, nth(0, res), nil, nil)
			return []any{alHead(sets), alTail(sets), nth(1, res), nth(2, res), nth(4, pre)}
		}
	} else if ((nv <= 120) && alTruthy(xaAirRaLivVregsLimOkP(vregs, 0, nv, 120))) {
		pre := xaAirRaLivBm2Precompute(blks, 0, nblks, nil, nil, nil, nil, nil)
		if (pre == nil) {
			return xaAirRaLivenessGeneral(mfn, order, maxIters)
		} else if (nblks > 799) {
			return xaAirRaLivenessGeneralHa(mfn, order, maxIters, nth(4, pre))
		} else {
			initFront := reverse(order)
			wl := xaAirRaLivStWl(initFront, nblks)
			effMax := func() any { if (numberp(maxIters) && (maxIters > 0)) { return maxIters }; return alWrap((nblks * 32)) }()
			res := xaAirRaLivBm2WlLoop(
				alCons(initFront, nil),
				wl,
				0,
				0,
				blks,
				nblks,
				nth(0, pre),
				nth(1, pre),
				nth(2, pre),
				nth(3, pre),
				xaAirRaLivPredsPv(blks, nblks),
				xaAirRaLivStNew(initFront, wl, 2, nblks),
				0,
				effMax,
			)
			st := nth(0, res)
			return []any{
				xaAirRaLivBm2Decode(st, 0, 0, nblks, nil),
				xaAirRaLivBm2Decode(st, alWrap((2 * nblks)), 0, nblks, nil),
				nth(1, res),
				nth(2, res),
				nth(4, pre),
			}
		}
	} else if ((nv <= 240) && alTruthy(xaAirRaLivVregsLimOkP(vregs, 0, nv, 240))) {
		pre := xaAirRaLivBm4Precompute(blks, 0, nblks, nil, nil, nil, nil, nil)
		if (pre == nil) {
			return xaAirRaLivenessGeneral(mfn, order, maxIters)
		} else if (nblks > 443) {
			return xaAirRaLivenessGeneralHa(mfn, order, maxIters, nth(4, pre))
		} else {
			initFront := reverse(order)
			wl := xaAirRaLivStWl(initFront, nblks)
			effMax := func() any { if (numberp(maxIters) && (maxIters > 0)) { return maxIters }; return alWrap((nblks * 32)) }()
			res := xaAirRaLivBm4WlLoop(
				alCons(initFront, nil),
				wl,
				0,
				0,
				blks,
				nblks,
				nth(0, pre),
				nth(1, pre),
				nth(2, pre),
				nth(3, pre),
				xaAirRaLivPredsPv(blks, nblks),
				xaAirRaLivStNew(initFront, wl, 4, nblks),
				0,
				effMax,
			)
			st := nth(0, res)
			return []any{
				xaAirRaLivBm4Decode(st, 0, 0, nblks, nil),
				xaAirRaLivBm4Decode(st, alWrap((4 * nblks)), 0, nblks, nil),
				nth(1, res),
				nth(2, res),
				nth(4, pre),
			}
		}
	} else {
		return xaAirRaLivenessGeneral(mfn, order, maxIters)
	}
}

// Accessor for the virtual register ID of a live interval.
func xaAirRaIvVid(iv any) any {
	return alVecRef(iv, 0)
}

// Accessor for the normalized representation string of a live interval.
func xaAirRaIvRep(iv any) any {
	return alVecRef(iv, 1)
}

// Accessor for the first linear program position where the interval is live (`-1` if unreferenced).
func xaAirRaIvStart(iv any) any {
	return alVecRef(iv, 2)
}

// Accessor for the last linear program position where the interval is live.
func xaAirRaIvEnd(iv any) any {
	return alVecRef(iv, 3)
}

// Accessor for whether the interval strictly spans at least one GC safepoint position.
func xaAirRaIvCrossesSp(iv any) any {
	return alVecRef(iv, 4)
}

// Accessor for whether the interval strictly spans at least one call position.
func xaAirRaIvCrossesCall(iv any) any {
	return alVecRef(iv, 5)
}

// Accessor for the interval's first fixed physical-register preference hint, or `nil`.
func xaAirRaIvFixed(iv any) any {
	return alVecRef(iv, 6)
}

// Accessor for the source vreg ID that this interval prefers to coalesce with for two-address ops.
func xaAirRaIvTied(iv any) any {
	return alVecRef(iv, 7)
}

// Accessor for the positive arena region ID where this vreg was defined (nil when not arena-born), used for arena-exit scrubbing.
func xaAirRaIvArenaBorn(iv any) any {
	return alVecRef(iv, 8)
}

// Accessor for whether this vreg must reside in a stack slot (e.g. catch-handler live-in).
func xaAirRaIvMustSpill(iv any) any {
	return alVecRef(iv, 9)
}

// Accessor for crossed call, safepoint and clobber positions. Checked intervals carry a list; allocator records
// carry nil, `crossed` or `csp` (includes a cold safepoint); `span` means only the linear span is known.
func xaAirRaIvXp(iv any) any {
	if (alLen(iv) > 11) {
		return alVecRef(iv, 11)
	} else {
		return alSym("span")
	}
}

// Accessor for the vregs edge-copied into this interval's block parameter (its copy sources), or nil.
func xaAirRaIvEin(iv any) any {
	if (alLen(iv) > 12) {
		return alVecRef(iv, 12)
	} else {
		return nil
	}
}

// Accessor for the block parameters this interval's vreg is edge-copied into, or nil.
func xaAirRaIvEout(iv any) any {
	if (alLen(iv) > 13) {
		return alVecRef(iv, 13)
	} else {
		return nil
	}
}

// Accessor for the exact live ranges `((lo . hi) ...)` (ascending, disjoint, closed), or the single span range when the
// record carries none (single-block and fast-allocator intervals).
func xaAirRaIvRanges(iv any) any {
	rs := func() any { if (alLen(iv) > 14) { return alVecRef(iv, 14) }; return nil }()
	if (rs == nil) {
		return []any{alCons(alVecRef(iv, 2), alVecRef(iv, 3))}
	} else {
		return rs
	}
}

// Accessor for the copy-class root: the single-def vreg whose bits this pure re-typing copy holds, or nil.
func xaAirRaIvCroot(iv any) any {
	if (alLen(iv) > 15) {
		return alVecRef(iv, 15)
	} else {
		return nil
	}
}

// Secondary tie of an interval (x86-64 commutative ops): the second operand, whose register the destination takes
// when the first operand's is busy (the backend then operates on it in place), or nil.
func xaAirRaIvTied2(iv any) any {
	if (alLen(iv) > 17) {
		return alVecRef(iv, 17)
	} else {
		return nil
	}
}

// Copy-class identity of an interval: its class root when it is a pure copy, else its own vreg ID.
func xaAirRaIvClass(iv any) any {
	r := xaAirRaIvCroot(iv)
	if (r == nil) {
		return alVecRef(iv, 0)
	} else {
		return r
	}
}

// Accessor for the list of all built live intervals inside an `ra-ivinfo` bundle.
func xaAirRaIvinfoIvs(info any) any {
	return alVecRef(info, 1)
}

// Accessor for the list of `(start . end)` hardware condition-flag live ranges.
func xaAirRaIvinfoFlagRanges(info any) any {
	return alVecRef(info, 2)
}

// Accessor for the ordered list of linear safepoint instruction positions.
func xaAirRaIvinfoSafepoints(info any) any {
	return alVecRef(info, 3)
}

// Accessor for the ordered list of linear non-tail call instruction positions.
func xaAirRaIvinfoCalls(info any) any {
	return alVecRef(info, 4)
}

// Accessor for explicit `(pos . reg-list)` clobber records collected during interval numbering.
func xaAirRaIvinfoClobbers(info any) any {
	return alVecRef(info, 5)
}

// Accessor for `(ae-pos res-vids closing-rid)` descriptors driving arena-exit root scrubbing.
func xaAirRaIvinfoArenaExits(info any) any {
	return alVecRef(info, 6)
}

// Accessor for the map from block ID to `(blk-start . blk-end)` linear position bounds.
func xaAirRaIvinfoBlkSpans(info any) any {
	return alVecRef(info, 7)
}

// Accessor for the set map of vregs forced to spill due to catch-handler live-in requirements.
func xaAirRaIvinfoMustSpillM(info any) any {
	return alVecRef(info, 8)
}

// Accessor for linear positions where a MIR op illegally clobbers live hardware flags.
func xaAirRaIvinfoFlagClobs(info any) any {
	return alVecRef(info, 9)
}

// Accessor for the ascending cold-safepoint positions (nil for bundles built before the full interval walk).
func xaAirRaIvinfoCsps(info any) any {
	if (alLen(info) > 10) {
		return alVecRef(info, 10)
	} else {
		return nil
	}
}

// Accessor for the soft fixed-operand uses `(reg pos . vid)` of non-call instructions, latest first (nil for bundles
// built without the interval walk).
func xaAirRaIvinfoSoft(info any) any {
	if (alLen(info) > 11) {
		return alVecRef(info, 11)
	} else {
		return nil
	}
}

// Accessor for the clobber structure built with the intervals for a target (records in compact crossing form with
// clobber masks), or nil for the checker's bundles.
func xaAirRaIvinfoClobMap(info any) any {
	if (alLen(info) > 12) {
		return alVecRef(info, 12)
	} else {
		return nil
	}
}

// Assign unique deterministic integer region IDs (1, 2, ...) to each arena-enter site (bid . idx)
// Packs a `(bid, inst-idx)` arena-enter coordinate into a unique integer map key.
func xaAirRaArenaIdKey(bid any, idx any) any {
	return alWrap((alWrap((bid * 65536)) + idx))
}

// Scans one block's instructions and assigns sequential positive region IDs to each `h.arena.enter` site.
func xaAirRaAssignArenaIdsInsts(minsts any, i any, n any, bid any, nextRid any, idMap any) any {
	if (i >= n) {
		return alCons(nextRid, idMap)
	} else {
		fl := alVecRef(alVecRef(minsts, i), 4)
		if (!((fl & 16) == 0)) {
			return xaAirRaAssignArenaIdsInsts(
				minsts,
				alWrap((i + 1)),
				n,
				bid,
				alWrap((nextRid + 1)),
				alPut(idMap, xaAirRaArenaIdKey(bid, i), nextRid),
			)
		} else {
			return xaAirRaAssignArenaIdsInsts(minsts, alWrap((i + 1)), n, bid, nextRid, idMap)
		}
	}
}

// Assigns deterministic integer arena region IDs across all blocks of a MIR function.
func xaAirRaAssignArenaIdsBlks(blks any, i any, n any, nextRid any, idMap any) any {
	if (i >= n) {
		return idMap
	} else {
		blk := alVecRef(blks, i)
		minsts := alVecRef(blk, 4)
		r := xaAirRaAssignArenaIdsInsts(minsts, 0, alLen(minsts), i, nextRid, idMap)
		return xaAirRaAssignArenaIdsBlks(blks, alWrap((i + 1)), n, alHead(r), alTail(r))
	}
}

// Forward CFG propagation of explicit arena region stack (list of enclosing rid ints, innermost at car).
// Steps enclosing arena and catch stacks through a block's instructions, snapshotting `(hid astk cstk)` at each
// `h.catch.enter` site (`ce-rem`: ascending `(inst-idx . handler-bid)`); returns `(vec astk cstk snapshots)`.
func xaAirRaArenaBlkStep(minsts any, i any, n any, bid any, idMap any, astk any, cstk any, ceRem any, hAcc any) any {
	if (i >= n) {
		return []any{astk, cstk, reverse(hAcc)}
	} else {
		fl := xaAirRaMinstFlags(alVecRef(minsts, i))
		ceHit := (pairp(ceRem) && (alHead(alHead(ceRem)) == i))
		ceNext := func() any { if alTruthy(ceHit) { return alTail(ceRem) }; return ceRem }()
		hAcc1 := func() any { if alTruthy(ceHit) { return alCons([]any{alTail(alHead(ceRem)), astk, cstk}, hAcc) }; return hAcc }()
		cstk1 := func() any {
			if alTruthy(ceHit) {
				return alCons(alTail(alHead(ceRem)), cstk)
			} else if (!((fl & 128) == 0)) {
				if pairp(cstk) {
					return alTail(cstk)
				} else {
					return nil
				}
			} else {
				return cstk
			}
		}()
		astk1 := func() any {
			if (!((fl & 16) == 0)) {
				rid0 := alGet(idMap, xaAirRaArenaIdKey(bid, i))
				rid := func() any { if (rid0 == nil) { return 1 }; return rid0 }()
				return alCons(rid, astk)
			} else if (!((fl & 32) == 0)) {
				if pairp(astk) {
					return alTail(astk)
				} else {
					return nil
				}
			} else {
				return astk
			}
		}()
		return xaAirRaArenaBlkStep(minsts, alWrap((i + 1)), n, bid, idMap, astk1, cstk1, ceNext, hAcc1)
	}
}

// Propagates handler entry arena and catch stacks captured at `h.catch.enter` sites to unvisited handlers.
func xaAirRaArenaPropHandlers(hEdges any, nblks any, arenaIn any, cstkIn any, q any, vis any) any {
	if (hEdges == nil) {
		return []any{arenaIn, cstkIn, q, vis}
	} else {
		he := alHead(hEdges)
		s := nth(0, he)
		hAstk := nth(1, he)
		hCstk := nth(2, he)
		if ((s >= 0) && (s < nblks) && (!(alHas(vis, s)))) {
			return xaAirRaArenaPropHandlers(
				alTail(hEdges),
				nblks,
				alPut(arenaIn, s, hAstk),
				alPut(cstkIn, s, hCstk),
				xaAirRaQPush(s, q),
				alPut(vis, s, true),
			)
		} else {
			return xaAirRaArenaPropHandlers(alTail(hEdges), nblks, arenaIn, cstkIn, q, vis)
		}
	}
}

// Propagates a block's exit arena and catch stacks to unvisited normal CFG successors on the BFS queue. Its
// abnormal catch edges are not among them: their handlers enter with the snapshot of their own `h.catch.enter`.
func xaAirRaArenaPropSuccs(succs any, outAstk any, outCstk any, nblks any, arenaIn any, cstkIn any, q any, vis any) any {
	if (succs == nil) {
		return []any{arenaIn, cstkIn, q, vis}
	} else {
		s := alHead(succs)
		if ((s >= 0) && (s < nblks) && (!(alHas(vis, s)))) {
			return xaAirRaArenaPropSuccs(
				alTail(succs),
				outAstk,
				outCstk,
				nblks,
				alPut(arenaIn, s, outAstk),
				alPut(cstkIn, s, outCstk),
				xaAirRaQPush(s, q),
				alPut(vis, s, true),
			)
		} else {
			return xaAirRaArenaPropSuccs(alTail(succs), outAstk, outCstk, nblks, arenaIn, cstkIn, q, vis)
		}
	}
}

// Forward CFG BFS computing each reachable block's entry arena region stack and active catch stack.
func xaAirRaArenaWlLoop(q any, vis any, blks any, nblks any, idMap any, arenaIn any, cstkIn any) any {
	if alTruthy(xaAirRaQEmptyP(q)) {
		return alCons(arenaIn, cstkIn)
	} else {
		pop := xaAirRaQPop(q)
		bid := alHead(pop)
		q1 := alTail(pop)
		blk := alVecRef(blks, bid)
		inAstk := alGet(arenaIn, bid)
		inCstk := alGet(cstkIn, bid)
		minsts := xaAirRaMblkMinsts(blk)
		step := xaAirRaArenaBlkStep(
			minsts,
			0,
			alLen(minsts),
			bid,
			idMap,
			inAstk,
			inCstk,
			xaAirRaMblkCatchEnters(blk),
			nil,
		)
		r1 := xaAirRaArenaPropHandlers(alVecRef(step, 2), nblks, arenaIn, cstkIn, q1, vis)
		res := xaAirRaArenaPropSuccs(
			xaAirRaMblkNormSuccs(blk),
			alVecRef(step, 0),
			alVecRef(step, 1),
			nblks,
			alVecRef(r1, 0),
			alVecRef(r1, 1),
			alVecRef(r1, 2),
			alVecRef(r1, 3),
		)
		return xaAirRaArenaWlLoop(
			alVecRef(res, 2),
			alVecRef(res, 3),
			blks,
			nblks,
			idMap,
			alVecRef(res, 0),
			alVecRef(res, 1),
		)
	}
}

// True when two arena region stacks are the same list of region ids.
func xaAirRaArenaStkEqP(a any, b any) any {
	if (a == nil) {
		return (b == nil)
	} else if (b == nil) {
		return nil
	} else if (!(alHead(a) == alHead(b))) {
		return nil
	} else {
		return xaAirRaArenaStkEqP(alTail(a), alTail(b))
	}
}

// True when target block `s` is in range and was either never reached by the forward pass or reached with a
// different region stack than `stk`, leaving its entry region undetermined.
func xaAirRaArenaSnapConflictP(s any, stk any, nblks any, arenaIn any) any {
	return ((s >= 0) &&
		(s < nblks) &&
		((!(alHas(arenaIn, s))) || (!(alTruthy(xaAirRaArenaStkEqP(alGet(arenaIn, s), stk))))))
}

// Returns the first handler block id whose `h.catch.enter` snapshot disagrees with its recorded entry stack, or nil.
func xaAirRaArenaHsnapConflictBlk(hsnaps any, nblks any, arenaIn any) any {
	if (hsnaps == nil) {
		return nil
	} else {
		he := alHead(hsnaps)
		s := nth(0, he)
		if alTruthy(xaAirRaArenaSnapConflictP(s, nth(1, he), nblks, arenaIn)) {
			return s
		} else {
			return xaAirRaArenaHsnapConflictBlk(alTail(hsnaps), nblks, arenaIn)
		}
	}
}

// Returns the first normal successor block id whose recorded entry stack is missing or disagrees with `stk`, or nil.
// A jump, branch or back edge into a handler is checked like any other edge; an abnormal catch edge is not in the
// list, since its unwind leaves from inside the block and xa-air-ra-arena-hsnap-conflict-blk settles its snapshot.
func xaAirRaArenaSuccConflictBlk(succs any, stk any, nblks any, arenaIn any) any {
	if (succs == nil) {
		return nil
	} else {
		s := alHead(succs)
		if ((s < 0) || (s >= nblks)) {
			return xaAirRaArenaSuccConflictBlk(alTail(succs), stk, nblks, arenaIn)
		} else if ((!(alHas(arenaIn, s))) || (!(alTruthy(xaAirRaArenaStkEqP(alGet(arenaIn, s), stk))))) {
			return s
		} else {
			return xaAirRaArenaSuccConflictBlk(alTail(succs), stk, nblks, arenaIn)
		}
	}
}

// Returns the target block id of the first merge reached with two different arena region stacks, else nil.
// Checks `h.catch.enter` snapshots and normal edges (xa-air-ra-mblk-norm-succs) strictly over reached blocks, so an
// unreachable `h.catch.enter` exempts nothing and no normal edge into a handler is skipped.
func xaAirRaArenaConflictBlk(blks any, i any, nblks any, idMap any, arenaIn any, cstkIn any) any {
	if (i >= nblks) {
		return nil
	} else if (!(alHas(arenaIn, i))) {
		return xaAirRaArenaConflictBlk(blks, alWrap((i + 1)), nblks, idMap, arenaIn, cstkIn)
	} else {
		blk := alVecRef(blks, i)
		minsts := xaAirRaMblkMinsts(blk)
		step := xaAirRaArenaBlkStep(
			minsts,
			0,
			alLen(minsts),
			i,
			idMap,
			alGet(arenaIn, i),
			alGet(cstkIn, i),
			xaAirRaMblkCatchEnters(blk),
			nil,
		)
		hc := xaAirRaArenaHsnapConflictBlk(alVecRef(step, 2), nblks, arenaIn)
		if (!(hc == nil)) {
			return hc
		} else {
			sc := xaAirRaArenaSuccConflictBlk(xaAirRaMblkNormSuccs(blk), alVecRef(step, 0), nblks, arenaIn)
			if (!(sc == nil)) {
				return sc
			} else {
				return xaAirRaArenaConflictBlk(blks, alWrap((i + 1)), nblks, idMap, arenaIn, cstkIn)
			}
		}
	}
}

// Runs the forward region pass over a MIR block vector and returns `(id-map arena-in conflict-bid cstk-in)` without
// refusing anything, so the allocator can raise the refusal while self-tests and checkers inspect conflicts cleanly.
func xaAirRaArenaCfgProbe(blks any) any {
	nblks := alLen(blks)
	if (nblks == 0) {
		return []any{map[any]any{}, map[any]any{}, nil, map[any]any{}}
	} else {
		idMap := xaAirRaAssignArenaIdsBlks(blks, 0, nblks, 1, map[any]any{})
		if (alLen(idMap) == 0) {
			return []any{idMap, map[any]any{}, nil, map[any]any{}}
		} else {
			initQ := xaAirRaQPush(0, alCons(nil, nil))
			initVis := alPut(map[any]any{}, 0, true)
			wl := xaAirRaArenaWlLoop(
				initQ,
				initVis,
				blks,
				nblks,
				idMap,
				alPut(map[any]any{}, 0, nil),
				alPut(map[any]any{}, 0, nil),
			)
			arenaIn := alHead(wl)
			cstkIn := alTail(wl)
			return []any{idMap, arenaIn, xaAirRaArenaConflictBlk(blks, 0, nblks, idMap, arenaIn, cstkIn), cstkIn}
		}
	}
}

// Builds the `(id-map . arena-in)` arena region context needed to tag arena-born vregs and exit sites, raising
// when an edge disagrees about its target's stack. Guessing the first stack seen leaves dead roots of the other
// region rooted into rewound memory, and widening every region into one lets the fast allocator zero live values.
func xaAirRaComputeArenaCfg(blks any, order any) any {
	pr := xaAirRaArenaCfgProbe(blks)
	bid := nth(2, pr)
	if (bid == nil) {
		return alCons(nth(0, pr), nth(1, pr))
	} else {
		panic(alCat("air-ra: ambiguous arena region stack at block ", alCat(alStr(bid), alCat(" (", alCat(alStr(xaAirRaMblkName(alVecRef(blks, bid))), "): it is reached with two different enclosing with-arena regions")))))
	}
}

// Marks non-parameter vregs live-in to any catch handler block as must-spill so unwinding restores them safely.
func xaAirRaComputeMustSpillLoop(blks any, ord any, liveIn any, m any) any {
	if (ord == nil) {
		return m
	} else {
		bid := alHead(ord)
		blk := alVecRef(blks, bid)
		if alTruthy(alVecRef(blk, 7)) {
			lin := alVecRef(liveIn, bid)
			ps := xaAirRaIsetFromList(alVecRef(blk, 3))
			nonp := xaAirRaIsetDiff(lin, ps)
			return xaAirRaComputeMustSpillLoop(blks, alTail(ord), liveIn, xaAirRaWlSetLoop(nonp, m))
		} else {
			return xaAirRaComputeMustSpillLoop(blks, alTail(ord), liveIn, m)
		}
	}
}

// Widens a vreg's `[start, end]` linear span to include `pos`, initializing it if first seen.
func xaAirRaIvExtendSpan(vid int64, pos int64, spans XaAirRaSpanMap) XaAirRaSpanMap {
	sp := alGet(spans, vid)
	if (sp == nil) {
		return alPut(spans, vid, alCons(pos, pos))
	} else {
		s0 := alHead(sp)
		e0 := alTail(sp)
		if ((pos >= s0) && (pos <= e0)) {
			return spans
		} else {
			return alPut(spans, vid, alCons(xaAirRaMin2(s0, pos), xaAirRaMax2(e0, pos)))
		}
	}
}

// Records a vreg's span start at its first sighting; the forward interval walk visits positions in non-decreasing
// order, so the first sighting is the minimum (span ends are found by the reverse pass `xa-air-ra-iv-rev-blks`).
func xaAirRaIvNoteStart(vid int64, pos int64, starts XaAirRaIntMap) XaAirRaIntMap {
	if alHas(starts, vid) {
		return starts
	} else {
		return alPut(starts, vid, pos)
	}
}

// Start update for an early-clobber def at `ipos`: the only event that can sit below an already-recorded start,
// namely a normal def (`ipos+1`) of the same vreg listed earlier in the same instruction; keeps the minimum.
func xaAirRaIvNoteStartMin(vid any, pos any, starts any) any {
	cur := alGet(starts, vid)
	if ((cur == nil) || (pos < cur)) {
		return alPut(starts, vid, pos)
	} else {
		return starts
	}
}

// Records span starts for every vreg ID in a list (such as block live-in or live-out sets) at `pos`.
func xaAirRaIvNoteStartVids(vids XaAirRaIset, pos int64, starts XaAirRaIntMap) XaAirRaIntMap {
	if (vids == nil) {
		return starts
	} else {
		return xaAirRaIvNoteStartVids(alTail(vids), pos, xaAirRaIvNoteStart(alHead(vids), pos, starts))
	}
}

// Records span starts (when `st-p`) for an instruction's use operands at `ipos` and prepends a `(vid . reg)` event
// to `fixed-ev` per fixed-register use (the first one per vreg in program order becomes its preference).
func xaAirRaIvExtendUses(uses any, ipos any, stP any, spans any, fixedEv any) any {
	if (uses == nil) {
		return alCons(spans, fixedEv)
	} else {
		u := alHead(uses)
		vid := alVecRef(u, 1)
		con := alVecRef(u, 2)
		sp1 := func() any { if alTruthy(stP) { return xaAirRaIvNoteStart(vid, ipos, spans) }; return spans }()
		fe1 := func() any { if (pairp(con) && alEq(alHead(con), alSym("fixed"))) { return alCons(alCons(vid, nth(1, con)), fixedEv) }; return fixedEv }()
		return xaAirRaIvExtendUses(alTail(uses), ipos, stP, sp1, fe1)
	}
}

// Records span starts (when `st-p`) for def operands (at `ipos` for early-clobber, `ipos+1` otherwise), fixed and
// tied hint events (`(vid . reg)`, `(vid . src)`), and arena metadata.
func xaAirRaIvExtendDefs(defs any, uses any, ipos any, curRid any, stP any, spans any, fixedEv any, tiedEv any, arenaM any) any {
	if (defs == nil) {
		return []any{spans, fixedEv, tiedEv, arenaM}
	} else {
		d := alHead(defs)
		vid := alVecRef(d, 1)
		con := alVecRef(d, 2)
		dpos := func() any { if alEq(con, alSym("early")) { return ipos }; return alWrap((ipos + 1)) }()
		sp1 := func() any {
			if (!alTruthy(stP)) {
				return spans
			} else if alEq(con, alSym("early")) {
				return xaAirRaIvNoteStartMin(vid, dpos, spans)
			} else {
				return xaAirRaIvNoteStart(vid, dpos, spans)
			}
		}()
		fm1 := func() any { if (pairp(con) && alEq(alHead(con), alSym("fixed"))) { return alCons(alCons(vid, nth(1, con)), fixedEv) }; return fixedEv }()
		tm1 := func() any {
			if (pairp(con) && alEq(alHead(con), alSym("tied")) && pairp(alTail(con))) {
				uidx := nth(1, con)
				if (numberp(uidx) && (uidx >= 0) && (uidx < xaListLen(uses))) {
					return alCons(alCons(vid, alVecRef(nth(uidx, uses), 1)), tiedEv)
				} else {
					return tiedEv
				}
			} else {
				return tiedEv
			}
		}()
		am1 := func() any { if (!(curRid == nil)) { return alPut(arenaM, vid, curRid) }; return arenaM }()
		return xaAirRaIvExtendDefs(alTail(defs), uses, ipos, curRid, stP, sp1, fm1, tm1, am1)
	}
}

// Tags a block's formal parameter vregs with the innermost enclosing arena region ID active on block entry.
func xaAirRaIvMarkVidsArena(vids any, rid any, arenaM any) any {
	if ((vids == nil) || (rid == nil)) {
		return arenaM
	} else {
		return xaAirRaIvMarkVidsArena(alTail(vids), rid, alPut(arenaM, alHead(vids), rid))
	}
}

// True when no operand of `opnds` carries a pair constraint (`(fixed r)` / `(tied k)`), so the interval walk has no
// hint to record for them.
func xaAirRaOpndsPlainP(opnds any) any {
	if (opnds == nil) {
		return true
	} else if pairp(alVecRef(alHead(opnds), 2)) {
		return nil
	} else {
		return xaAirRaOpndsPlainP(alTail(opnds))
	}
}

// Prepends `(reg pos . vid)` for every fixed-register use among `uses` at `ipos` (soft fixed-operand clobbers of a
// non-call instruction, see xa-air-ra-clob-map-with-soft).
func xaAirRaWalkSoftUses(uses any, ipos any, acc any) any {
	if (uses == nil) {
		return acc
	} else {
		u := alHead(uses)
		con := alVecRef(u, 2)
		return xaAirRaWalkSoftUses(
			alTail(uses),
			ipos,
			func() any { if (pairp(con) && alEq(alHead(con), alSym("fixed"))) { return alCons(alCons(nth(1, con), alCons(ipos, alVecRef(u, 1))), acc) }; return acc }(),
		)
	}
}

// Linearly numbers one block's instructions (2 slots per inst) while tracking spans, fixed/tied hint events (newest
// first), flag ranges/clobbers, safepoints, calls, arena exits, and (fused into the same pass) cold-safepoint positions
// `csp-acc`, soft fixed-operand uses `soft-acc`, defined vregs `dlist` and the candidate pure copies `cand-l`.
// local
func xaAirRaIvWalkInsts(minsts []any, i int64, n int64, blkStart int64, bid int64, idMap any, astk any, stP any, spans any, fixedEv any, tiedEv any, arenaM any, cand any, flagOpen any, frAcc any, spAcc any, callAcc any, clobAcc any, aeAcc any, fclobAcc any, cspAcc any, softAcc any, dlist any, candL any, x64P any, coldP any, tied2Ev any) any {
	if (i >= n) {
		blkEnd := alWrap((blkStart + alWrap((2 * alWrap((n + 1))))))
		frAcc1 := func() any { if (flagOpen == nil) { return frAcc }; return alCons(alCons(flagOpen, blkEnd), frAcc) }()
		return []any{
			blkEnd,
			spans,
			fixedEv,
			tiedEv,
			arenaM,
			frAcc1,
			spAcc,
			callAcc,
			clobAcc,
			aeAcc,
			fclobAcc,
			cand,
			cspAcc,
			softAcc,
			dlist,
			candL,
			tied2Ev,
		}
	} else {
		mi := alVecRef(minsts, i)
		clobs := alVecRef(mi, 3)
		fl := alVecRef(mi, 4)
		if ((fl == 0) && (clobs == nil) && (astk == nil)) {
			ipos := alWrap((blkStart + alWrap((2 * alWrap((i + 1))))))
			uses := alVecRef(mi, 1)
			defs := alVecRef(mi, 2)
			ur := func() any {
				if ((uses == nil) ||
					((!alTruthy(stP)) &&
						alTruthy(func() any { if (alTail(uses) == nil) { return (!(pairp(alVecRef(alHead(uses), 2)))) }; return xaAirRaOpndsPlainP(uses) }()))) {
					return nil
				} else {
					return xaAirRaIvExtendUses(uses, ipos, stP, spans, fixedEv)
				}
			}()
			sp1 := func() any { if (ur == nil) { return spans }; return alHead(ur) }()
			fm1 := func() any { if ((ur == nil) || alTruthy(coldP)) { return fixedEv }; return alTail(ur) }()
			dr := func() any {
				if ((defs == nil) ||
					((!alTruthy(stP)) &&
						alTruthy(func() any { if (alTail(defs) == nil) { return (!(pairp(alVecRef(alHead(defs), 2)))) }; return xaAirRaOpndsPlainP(defs) }()))) {
					return nil
				} else {
					return xaAirRaIvExtendDefs(defs, uses, ipos, nil, stP, sp1, fm1, tiedEv, arenaM)
				}
			}()
			oneDef := (pairp(defs) && (alTail(defs) == nil))
			ohk := func() any { if (alTruthy(oneDef) && pairp(uses)) { return xaAirRaOpHintKind(alVecRef(mi, 0), x64P, (alTail(uses) == nil)) }; return 0 }()
			copyP := (ohk == 4)
			hk0 := func() any { if alTruthy(copyP) { return 0 }; return ohk }()
			hk := func() any {
				if (hk0 == 0) {
					return 0
				} else if (!(pairp(alVecRef(alHead(defs), 2)))) {
					return hk0
				} else if ((hk0 == 2) && pairp(alTail(uses))) {
					return 2
				} else {
					return 0
				}
			}()
			tm1 := func() any { if (dr == nil) { return tiedEv }; return alVecRef(dr, 2) }()
			tm2 := func() any { if (alTruthy(copyP) || (hk == 1) || (hk == 3)) { return xaAirRaIvCopyHint(uses, defs, tm1) }; return tm1 }()
			t2e := func() any {
				if ((hk >= 2) &&
					pairp(alTail(uses)) &&
					(!(alVecRef(alHead(uses), 1) == alVecRef(alHead(alTail(uses)), 1)))) {
					return alCons(alCons(alVecRef(alHead(defs), 1), alVecRef(alHead(alTail(uses)), 1)), tied2Ev)
				} else {
					return tied2Ev
				}
			}()
			candNewP := alAnd(copyP, func() any { return (!(alVecRef(alHead(defs), 1) == alVecRef(alHead(uses), 1))) })
			return xaAirRaIvWalkInsts(
				minsts,
				alWrap((i + 1)),
				n,
				blkStart,
				bid,
				idMap,
				astk,
				stP,
				func() any { if (dr == nil) { return sp1 }; return alVecRef(dr, 0) }(),
				func() any { if (dr == nil) { return fm1 }; return alVecRef(dr, 1) }(),
				tm2,
				func() any { if (dr == nil) { return arenaM }; return alVecRef(dr, 3) }(),
				func() any { if alTruthy(candNewP) { return alPut(cand, alVecRef(alHead(defs), 1), alVecRef(alHead(uses), 1)) }; return cand }(),
				flagOpen,
				frAcc,
				spAcc,
				callAcc,
				clobAcc,
				aeAcc,
				fclobAcc,
				cspAcc,
				func() any { if (ur == nil) { return softAcc }; return xaAirRaWalkSoftUses(uses, ipos, softAcc) }(),
				func() any {
					if (defs == nil) {
						return dlist
					} else if alTruthy(oneDef) {
						return alCons(alVecRef(alHead(defs), 1), dlist)
					} else {
						return xaAirRaLivSmallDefs(defs, dlist)
					}
				}(),
				func() any { if alTruthy(candNewP) { return alCons(alVecRef(alHead(defs), 1), candL) }; return candL }(),
				x64P,
				coldP,
				t2e,
			)
		} else {
			ipos := alWrap((blkStart + alWrap((2 * alWrap((i + 1))))))
			uses := alVecRef(mi, 1)
			defs := alVecRef(mi, 2)
			tcallP := func() any { if ((fl & 3) == 0) { return nil }; return xaAirVTailcallOpP(alVecRef(mi, 0)) }()
			spP := ((!alTruthy(tcallP)) && (!((fl & 1) == 0)) && ((fl & 256) == 0))
			callP := ((!alTruthy(tcallP)) && (!((fl & 2) == 0)))
			fdefP := (!((fl & 4) == 0))
			fuseP := (!((fl & 8) == 0))
			aenterP := (!((fl & 16) == 0))
			aexitP := (!((fl & 32) == 0))
			fclobAcc1 := func() any {
				if ((!(flagOpen == nil)) &&
					(!alTruthy(fuseP)) &&
					(alTruthy(fdefP) ||
						alTruthy(callP) ||
						(pairp(clobs) && alTruthy(xaAirRaInListP("flags", clobs))))) {
					return alCons(ipos, fclobAcc)
				} else {
					return fclobAcc
				}
			}()
			frAcc1 := func() any { if (alTruthy(fuseP) && (!(flagOpen == nil))) { return alCons(alCons(flagOpen, ipos), frAcc) }; return frAcc }()
			flagOpen1 := func() any {
				if alTruthy(fdefP) {
					return ipos
				} else if alTruthy(fuseP) {
					return nil
				} else {
					return flagOpen
				}
			}()
			closingRid := func() any { if (alTruthy(aexitP) && pairp(astk)) { return alHead(astk) }; return nil }()
			astkAfterExit := func() any { if (alTruthy(aexitP) && pairp(astk)) { return alTail(astk) }; return astk }()
			defRid := func() any { if pairp(astkAfterExit) { return alHead(astkAfterExit) }; return nil }()
			ur := func() any {
				if ((uses == nil) ||
					((!alTruthy(stP)) &&
						((alTruthy(coldP) && (!((fl & 2) == 0))) ||
							alTruthy(func() any { if (alTail(uses) == nil) { return (!(pairp(alVecRef(alHead(uses), 2)))) }; return xaAirRaOpndsPlainP(uses) }())))) {
					return nil
				} else {
					return xaAirRaIvExtendUses(uses, ipos, stP, spans, fixedEv)
				}
			}()
			sp1 := func() any { if (ur == nil) { return spans }; return alHead(ur) }()
			fm1 := func() any { if ((ur == nil) || alTruthy(coldP)) { return fixedEv }; return alTail(ur) }()
			dr := func() any {
				if ((defs == nil) ||
					((!alTruthy(stP)) &&
						(defRid == nil) &&
						alTruthy(func() any { if (alTail(defs) == nil) { return (!(pairp(alVecRef(alHead(defs), 2)))) }; return xaAirRaOpndsPlainP(defs) }()))) {
					return nil
				} else {
					return xaAirRaIvExtendDefs(defs, uses, ipos, defRid, stP, sp1, fm1, tiedEv, arenaM)
				}
			}()
			oneDef := (pairp(defs) && (alTail(defs) == nil))
			ohk := func() any { if (alTruthy(oneDef) && pairp(uses)) { return xaAirRaOpHintKind(alVecRef(mi, 0), x64P, (alTail(uses) == nil)) }; return 0 }()
			copyP := (ohk == 4)
			hk0 := func() any { if alTruthy(copyP) { return 0 }; return ohk }()
			hk := func() any {
				if (hk0 == 0) {
					return 0
				} else if (!(pairp(alVecRef(alHead(defs), 2)))) {
					return hk0
				} else if ((hk0 == 2) && pairp(alTail(uses))) {
					return 2
				} else {
					return 0
				}
			}()
			sp2 := func() any { if (dr == nil) { return sp1 }; return alVecRef(dr, 0) }()
			fm2 := func() any { if (dr == nil) { return fm1 }; return alVecRef(dr, 1) }()
			tm1 := func() any { if (dr == nil) { return tiedEv }; return alVecRef(dr, 2) }()
			tm2 := func() any { if (alTruthy(copyP) || (hk == 1) || (hk == 3)) { return xaAirRaIvCopyHint(uses, defs, tm1) }; return tm1 }()
			t2e := func() any {
				if ((hk >= 2) &&
					pairp(alTail(uses)) &&
					(!(alVecRef(alHead(uses), 1) == alVecRef(alHead(alTail(uses)), 1)))) {
					return alCons(alCons(alVecRef(alHead(defs), 1), alVecRef(alHead(alTail(uses)), 1)), tied2Ev)
				} else {
					return tied2Ev
				}
			}()
			candNewP := alAnd(copyP, func() any { return (!(alVecRef(alHead(defs), 1) == alVecRef(alHead(uses), 1))) })
			cand1 := func() any { if alTruthy(candNewP) { return alPut(cand, alVecRef(alHead(defs), 1), alVecRef(alHead(uses), 1)) }; return cand }()
			am2 := func() any { if (dr == nil) { return arenaM }; return alVecRef(dr, 3) }()
			astkNext := func() any {
				if alTruthy(aenterP) {
					rid0 := alGet(idMap, xaAirRaArenaIdKey(bid, i))
					rid := func() any { if (rid0 == nil) { return 1 }; return rid0 }()
					return alCons(rid, astkAfterExit)
				} else {
					return astkAfterExit
				}
			}()
			spAcc1 := func() any { if alTruthy(spP) { return alCons(ipos, spAcc) }; return spAcc }()
			callAcc1 := func() any { if alTruthy(callP) { return alCons(ipos, callAcc) }; return callAcc }()
			clobAcc1 := func() any { if (clobs == nil) { return clobAcc }; return alCons(alCons(ipos, clobs), clobAcc) }()
			aeAcc1 := func() any { if alTruthy(aexitP) { return alCons([]any{ipos, xaAirRaLivOpndsVids(defs, nil), closingRid}, aeAcc) }; return aeAcc }()
			cspAcc1 := func() any { if ((fl & 256) == 0) { return cspAcc }; return alCons(ipos, cspAcc) }()
			softAcc1 := func() any { if ((!((fl & 2) == 0)) || (ur == nil)) { return softAcc }; return xaAirRaWalkSoftUses(uses, ipos, softAcc) }()
			dlist1 := func() any {
				if (defs == nil) {
					return dlist
				} else if alTruthy(oneDef) {
					return alCons(alVecRef(alHead(defs), 1), dlist)
				} else {
					return xaAirRaLivSmallDefs(defs, dlist)
				}
			}()
			return xaAirRaIvWalkInsts(
				minsts,
				alWrap((i + 1)),
				n,
				blkStart,
				bid,
				idMap,
				astkNext,
				stP,
				sp2,
				fm2,
				tm2,
				am2,
				cand1,
				flagOpen1,
				frAcc1,
				spAcc1,
				callAcc1,
				clobAcc1,
				aeAcc1,
				fclobAcc1,
				cspAcc1,
				softAcc1,
				dlist1,
				func() any { if alTruthy(candNewP) { return alCons(alVecRef(alHead(defs), 1), candL) }; return candL }(),
				x64P,
				coldP,
				t2e,
			)
		}
	}
}

// Fused single-dispatch hint classification for a single-def instruction: 4 for pure re-typing copies (when 1 use),
// 1 for x86-64 unary in-place ops, 2 for x86-64 commutative ALU ops, 3 for x86-64 l.mul, else 0.
func xaAirRaOpHintKind(op any, x64P any, oneUseP any) any {
	n := alLen(op)
	if ((n < 4) || (!(alAt(op, 0) == 108)) || (!(alAt(op, 1) == 46))) {
		return 0
	} else {
		c := alAt(op, 2)
		if (alTruthy(oneUseP) &&
			(n >= 10) &&
			(((c == 118) && (alEqual(op, "l.val.bits") || alEqual(op, "l.val.from.i64"))) ||
				((c == 105) && alEqual(op, "l.i64.to.ptr")) ||
				((c == 112) && alEqual(op, "l.ptr.to.i64")))) {
			return 4
		} else if (!alTruthy(x64P)) {
			return 0
		} else if (c == 97) {
			if (alEqual(op, "l.add") || alEqual(op, "l.and")) {
				return 2
			} else {
				return 0
			}
		} else if (c == 111) {
			if alEqual(op, "l.or") {
				return 2
			} else {
				return 0
			}
		} else if (c == 120) {
			if alEqual(op, "l.xor") {
				return 2
			} else {
				return 0
			}
		} else if (c == 109) {
			if alEqual(op, "l.mul") {
				return 3
			} else {
				return 0
			}
		} else if (c == 110) {
			if (alEqual(op, "l.not") || alEqual(op, "l.neg")) {
				return 1
			} else {
				return 0
			}
		} else if (c == 98) {
			if alEqual(op, "l.bswap") {
				return 1
			} else {
				return 0
			}
		} else {
			return 0
		}
	}
}

// x86-64 two-address hint kind of an AIR-L op: 1 when the backend copies operand 0 into the destination before an
// in-place unary op (`l.not`, `l.neg`, `l.bswap`), 2 for commutative ALU ops it can also apply in place to operand 1
// (`l.add`, `l.and`, `l.or`, `l.xor`, already tied to operand 0), 3 for `l.mul` (both), else 0.
func xaAirRaX64HintKind(op any) any {
	if ((alLen(op) < 4) || (!(alAt(op, 0) == 108)) || (!(alAt(op, 1) == 46))) {
		return 0
	} else {
		c := alAt(op, 2)
		if (c == 97) {
			if (alEqual(op, "l.add") || alEqual(op, "l.and")) {
				return 2
			} else {
				return 0
			}
		} else if (c == 111) {
			if alEqual(op, "l.or") {
				return 2
			} else {
				return 0
			}
		} else if (c == 120) {
			if alEqual(op, "l.xor") {
				return 2
			} else {
				return 0
			}
		} else if (c == 109) {
			if alEqual(op, "l.mul") {
				return 3
			} else {
				return 0
			}
		} else if (c == 110) {
			if (alEqual(op, "l.not") || alEqual(op, "l.neg")) {
				return 1
			} else {
				return 0
			}
		} else if (c == 98) {
			if alEqual(op, "l.bswap") {
				return 1
			} else {
				return 0
			}
		} else {
			return 0
		}
	}
}

// Returns true for AIR-L ops that only re-type a register (the backend lowers them to a move or nothing).
func xaAirRaCopyOpP(op any) any {
	return ((alLen(op) >= 10) &&
		(alAt(op, 0) == 108) &&
		(alEqual(op, "l.i64.to.ptr") ||
			alEqual(op, "l.ptr.to.i64") ||
			alEqual(op, "l.val.bits") ||
			alEqual(op, "l.val.from.i64")))
}

// Records a coalescing preference for a re-typing op with one def and one use: the def prefers the source's
// register, which linear scan can reuse when the source's interval ends at this instruction (no move). Prepends a
// `(dv uv)` event, which applies only while the def has no tied hint yet (see xa-air-ra-ev-tied).
func xaAirRaIvCopyHint(uses any, defs any, tiedEv any) any {
	dv := alVecRef(alHead(defs), 1)
	uv := alVecRef(alHead(uses), 1)
	if (numberp(dv) && numberp(uv) && (uv >= 0)) {
		return alCons(alCons(dv, []any{uv}), tiedEv)
	} else {
		return tiedEv
	}
}

// Walks blocks in RPO order to assign linear positions and accumulate span starts (when `st-p`), instruction
// metadata, the candidate pure copies `cand` (`d -> u`, see xa-air-ra-cc-roots; `cand-l` lists their defs), cold
// safepoints, soft fixed-operand uses, the defined vregs (parameters included) for copy-class def counting and, for
// x86-64 (`x64-p`), two-address hints (secondary ties in `tied2-ev`).
func xaAirRaIvWalkBlks(ord any, blks any, liveIn any, liveOut any, idMap any, arenaIn any, curPos any, stP any, spans any, fixedEv any, tiedEv any, arenaM any, cand any, frAcc any, spAcc any, callAcc any, clobAcc any, aeAcc any, fclobAcc any, blkSpans any, cspAcc any, softAcc any, dlist any, candL any, x64P any, tied2Ev any) any {
	if (ord == nil) {
		return []any{
			spans,
			fixedEv,
			tiedEv,
			arenaM,
			reverse(frAcc),
			reverse(spAcc),
			reverse(callAcc),
			reverse(clobAcc),
			reverse(aeAcc),
			reverse(fclobAcc),
			blkSpans,
			cand,
			reverse(cspAcc),
			softAcc,
			dlist,
			candL,
			curPos,
			tied2Ev,
		}
	} else {
		bid := alHead(ord)
		blk := alVecRef(blks, bid)
		blkStart := curPos
		params := alVecRef(blk, 3)
		minsts := alVecRef(blk, 4)
		astk := func() any { if (alLen(arenaIn) == 0) { return nil }; return alGet(arenaIn, bid) }()
		inRid := func() any { if pairp(astk) { return alHead(astk) }; return nil }()
		sp1 := func() any {
			if alTruthy(stP) {
				return xaAirRaIvNoteStartVids(
					params,
					blkStart,
					xaAirRaIvNoteStartVids(alVecRef(liveIn, bid), blkStart, spans),
				)
			} else {
				return spans
			}
		}()
		am0 := xaAirRaIvMarkVidsArena(params, inRid, arenaM)
		wres := xaAirRaIvWalkInsts(
			minsts,
			0,
			alLen(minsts),
			blkStart,
			bid,
			idMap,
			astk,
			stP,
			sp1,
			fixedEv,
			tiedEv,
			am0,
			cand,
			nil,
			frAcc,
			spAcc,
			callAcc,
			clobAcc,
			aeAcc,
			fclobAcc,
			cspAcc,
			softAcc,
			xaRevPrepend(params, dlist),
			candL,
			x64P,
			alVecRef(blk, 2),
			tied2Ev,
		)
		blkEnd := alVecRef(wres, 0)
		sp2 := func() any { if alTruthy(stP) { return xaAirRaIvNoteStartVids(alVecRef(liveOut, bid), blkEnd, alVecRef(wres, 1)) }; return alVecRef(wres, 1) }()
		bs1 := alPut(blkSpans, bid, alCons(blkStart, blkEnd))
		return xaAirRaIvWalkBlks(
			alTail(ord),
			blks,
			liveIn,
			liveOut,
			idMap,
			arenaIn,
			blkEnd,
			stP,
			sp2,
			alVecRef(wres, 2),
			alVecRef(wres, 3),
			alVecRef(wres, 4),
			alVecRef(wres, 11),
			alVecRef(wres, 5),
			alVecRef(wres, 6),
			alVecRef(wres, 7),
			alVecRef(wres, 8),
			alVecRef(wres, 9),
			alVecRef(wres, 10),
			bs1,
			alVecRef(wres, 12),
			alVecRef(wres, 13),
			alVecRef(wres, 14),
			alVecRef(wres, 15),
			x64P,
			alVecRef(wres, 16),
		)
	}
}

// Records a vreg's final `(start . end)` span at its first sighting in the reverse walk (= its last forward position).
func xaAirRaIvNoteEnd(vid any, pos any, starts any, spans any) any {
	if alHas(spans, vid) {
		return spans
	} else {
		return alPut(spans, vid, alCons(alGet(starts, vid), pos))
	}
}

// Reverse-walk span ends for every vreg ID in a list at `pos`.
func xaAirRaIvNoteEndVids(vids any, pos any, starts any, spans any) any {
	if (vids == nil) {
		return spans
	} else {
		return xaAirRaIvNoteEndVids(
			alTail(vids),
			pos,
			starts,
			xaAirRaIvNoteEnd(alHead(vids), pos, starts, spans),
		)
	}
}

// Reverse-walk span ends for MIR operands sitting at `pos` (instruction uses).
func xaAirRaIvNoteEndUses(uses any, pos any, starts any, spans any) any {
	if (uses == nil) {
		return spans
	} else {
		return xaAirRaIvNoteEndUses(
			alTail(uses),
			pos,
			starts,
			xaAirRaIvNoteEnd(alVecRef(alHead(uses), 1), pos, starts, spans),
		)
	}
}

// Reverse-walk end update for a normal def at `ipos+1`: the only event that can sit above an already-recorded end,
// namely an early-clobber def (`ipos`) of the same vreg listed earlier in the same instruction; keeps the maximum.
func xaAirRaIvNoteEndMax(vid any, pos any, starts any, spans any) any {
	cur := alGet(spans, vid)
	if (cur == nil) {
		return alPut(spans, vid, alCons(alGet(starts, vid), pos))
	} else if (alTail(cur) < pos) {
		return alPut(spans, vid, alCons(alHead(cur), pos))
	} else {
		return spans
	}
}

// Reverse-walk span ends for def operands (`ipos` for early-clobber, `ipos+1` otherwise).
func xaAirRaIvNoteEndDefs(defs any, ipos any, starts any, spans any) any {
	if (defs == nil) {
		return spans
	} else {
		d := alHead(defs)
		return xaAirRaIvNoteEndDefs(
			alTail(defs),
			ipos,
			starts,
			func() any { if alEq(alVecRef(d, 2), alSym("early")) { return xaAirRaIvNoteEnd(alVecRef(d, 1), ipos, starts, spans) }; return xaAirRaIvNoteEndMax(alVecRef(d, 1), alWrap((ipos + 1)), starts, spans) }(),
		)
	}
}

// Visits one block's instructions last-to-first (defs before uses) recording span ends.
func xaAirRaIvRevInsts(minsts any, i any, blkStart any, starts any, spans any) any {
	if (i < 0) {
		return spans
	} else {
		ipos := alWrap((blkStart + alWrap((2 * alWrap((i + 1))))))
		mi := alVecRef(minsts, i)
		s1 := xaAirRaIvNoteEndDefs(alVecRef(mi, 2), ipos, starts, spans)
		return xaAirRaIvRevInsts(
			minsts,
			alWrap((i - 1)),
			blkStart,
			starts,
			xaAirRaIvNoteEndUses(alVecRef(mi, 1), ipos, starts, s1),
		)
	}
}

// Reverse of the forward interval walk over `rord` (reversed block order): live-out, instructions, params
// (`blk-start+1`), live-in; yields each vreg's `(min . max)` position span with one map insert per vreg.
func xaAirRaIvRevBlks(rord any, blks any, liveIn any, liveOut any, blkSpans any, starts any, spans any) any {
	if (rord == nil) {
		return spans
	} else {
		bid := alHead(rord)
		blk := alVecRef(blks, bid)
		bs := alGet(blkSpans, bid)
		blkStart := alHead(bs)
		minsts := alVecRef(blk, 4)
		s1 := xaAirRaIvNoteEndVids(alVecRef(liveOut, bid), alTail(bs), starts, spans)
		s2 := xaAirRaIvRevInsts(minsts, alWrap((alLen(minsts) - 1)), blkStart, starts, s1)
		s3 := xaAirRaIvNoteEndVids(alVecRef(blk, 3), alWrap((blkStart + 1)), starts, s2)
		return xaAirRaIvRevBlks(
			alTail(rord),
			blks,
			liveIn,
			liveOut,
			blkSpans,
			starts,
			xaAirRaIvNoteEndVids(alVecRef(liveIn, bid), blkStart, starts, s3),
		)
	}
}

// Positions of the `(pos . regs)` explicit clobber records, in record order.
func xaAirRaXpClobPoss(clobList any, acc any) any {
	if (clobList == nil) {
		return reverse(acc)
	} else {
		return xaAirRaXpClobPoss(alTail(clobList), alCons(alHead(alHead(clobList)), acc))
	}
}

// Sorted, deduplicated positions of every instruction that is a call, a safepoint or declares register clobbers.
func xaAirRaXpPositions(spList any, callList any, clobList any) any {
	return xaAirRaIsetUnion(
		xaAirRaIsetUnion(xaAirRaEnsureIset(spList), xaAirRaEnsureIset(callList)),
		xaAirRaEnsureIset(xaAirRaXpClobPoss(clobList, nil)),
	)
}

// Drops the elements below `p` from the front of an ascending list.
func xaAirRaXpDropBelow(xs any, p any) any {
	if (pairp(xs) && (alHead(xs) < p)) {
		return xaAirRaXpDropBelow(alTail(xs), p)
	} else {
		return xs
	}
}

// Merges position kinds: bit 0 is a safepoint, bit 1 a call, bit 2 a cold safepoint, and bit 3 any crossing.
// The last bit preserves explicit-clobber-only positions in the compact interval record.
func xaAirRaXpKinds(ips any, sps any, calls any, csps any, acc any) any {
	if (ips == nil) {
		return reverse(acc)
	} else {
		p := alHead(ips)
		s1 := xaAirRaXpDropBelow(sps, p)
		c1 := xaAirRaXpDropBelow(calls, p)
		k1 := xaAirRaXpDropBelow(csps, p)
		return xaAirRaXpKinds(
			alTail(ips),
			s1,
			c1,
			k1,
			alCons(((func() any { if (pairp(s1) && (alHead(s1) == p)) { return 9 }; return 8 }() | func() any { if (pairp(c1) && (alHead(c1) == p)) { return 2 }; return 0 }()) | func() any { if (pairp(k1) && (alHead(k1) == p)) { return 4 }; return 0 }()), acc),
		)
	}
}

// Collects the positions ipv[k..] below `hi`, OR-ing their kind bits; returns `(bits . positions-reversed)`.
func xaAirRaXpRangeScan(hi any, ipv any, kv any, k any, n any, bits any, acc any) any {
	if ((k >= n) || (alVecRef(ipv, k) >= hi)) {
		return alCons(bits, acc)
	} else {
		return xaAirRaXpRangeScan(
			hi,
			ipv,
			kv,
			alWrap((k + 1)),
			n,
			(bits | alVecRef(kv, k)),
			alCons(alVecRef(ipv, k), acc),
		)
	}
}

// Crossing scan of one vreg over its ascending live ranges `rs`: the interesting positions strictly inside a range.
// Returns `(kind-bits . positions)`, positions ascending.
func xaAirRaXpRanges(rs any, ipv any, kv any, n any, bits any, acc any) any {
	if (rs == nil) {
		return alCons(bits, reverse(acc))
	} else {
		r := xaAirRaXpRangeScan(
			alTail(alHead(rs)),
			ipv,
			kv,
			xaAirRaVecFirstGt(ipv, alHead(alHead(rs)), 0, n),
			n,
			bits,
			acc,
		)
		return xaAirRaXpRanges(alTail(rs), ipv, kv, n, alHead(r), alTail(r))
	}
}

// Builds the crossing context `(vec ipv kv)` (interesting positions and their kind bits) from the interval walk
// results, or nil when the function has no call, safepoint or clobbering instruction. Cold-safepoint positions
// (`csp-list`) get kind bit 4.
func xaAirRaXpContext(spList any, callList any, clobList any, cspList any) any {
	sps := xaAirRaEnsureIset(spList)
	calls := xaAirRaEnsureIset(callList)
	csps := xaAirRaEnsureIset(cspList)
	ips := xaAirRaIsetUnion(xaAirRaXpPositions(sps, calls, clobList), csps)
	if (ips == nil) {
		return nil
	} else {
		return []any{xaAirListToVec(ips), xaAirListToVec(xaAirRaXpKinds(ips, sps, calls, csps, nil))}
	}
}

// Linear positions of the cold-safepoint instructions (MIR flag 256: GC and caller-saved clobbers only on an
// out-of-line slow path whose live caller-saved registers the backend saves per the RA save plan), ascending.
func xaAirRaCspPositions(ord any, blks any, blkSpans any, acc any) any {
	if (ord == nil) {
		return reverse(acc)
	} else {
		bid := alHead(ord)
		bs := alGet(blkSpans, bid)
		minsts := alVecRef(alVecRef(blks, bid), 4)
		return xaAirRaCspPositions(
			alTail(ord),
			blks,
			blkSpans,
			func() any { if (bs == nil) { return acc }; return xaAirRaCspInsts(minsts, 0, alLen(minsts), alHead(bs), acc) }(),
		)
	}
}

// Prepends the positions of one block's cold-safepoint instructions (reversed accumulation).
func xaAirRaCspInsts(minsts any, i any, n any, blkStart any, acc any) any {
	if (i >= n) {
		return acc
	} else {
		return xaAirRaCspInsts(
			minsts,
			alWrap((i + 1)),
			n,
			blkStart,
			func() any { if ((alVecRef(alVecRef(minsts, i), 4) & 256) == 0) { return acc }; return alCons(alWrap((blkStart + alWrap((2 * alWrap((i + 1)))))), acc) }(),
		)
	}
}

// Prepends the partner events of one edge-copy list (`(dst . src)` to `ein`, `(src . dst)` to `eout`; self-copies
// skipped).
func xaAirRaEcPartnerPairs(pairs any, ein any, eout any) any {
	if (pairs == nil) {
		return alCons(ein, eout)
	} else {
		d := alHead(alHead(pairs))
		sv := alTail(alHead(pairs))
		if (d == sv) {
			return xaAirRaEcPartnerPairs(alTail(pairs), ein, eout)
		} else {
			return xaAirRaEcPartnerPairs(alTail(pairs), alCons(alCons(d, sv), ein), alCons(alCons(sv, d), eout))
		}
	}
}

// Prepends the partner events of every pair of one block's outgoing edge-copy lists.
func xaAirRaEcPartnerEcs(ecs any, ein any, eout any) any {
	if (ecs == nil) {
		return alCons(ein, eout)
	} else {
		r := xaAirRaEcPartnerPairs(nth(1, alHead(ecs)), ein, eout)
		return xaAirRaEcPartnerEcs(alTail(ecs), alHead(r), alTail(r))
	}
}

// Edge-copy partner events over the block order, each list sorted by vid (program order kept per vid): `(ein . eout)`
// with `(param . vreg copied into it)` and `(vreg . param it is copied into)` events (copy-coalescing hints for linear
// scan, folded per vreg by xa-air-ra-ev-uniq).
func xaAirRaEcPartnerMaps(ord any, blks any, ein any, eout any) any {
	if (ord == nil) {
		return alCons(xaAirRaSortCar(reverse(ein)), xaAirRaSortCar(reverse(eout)))
	} else {
		r := xaAirRaEcPartnerEcs(alVecRef(alVecRef(blks, alHead(ord)), 6), ein, eout)
		return xaAirRaEcPartnerMaps(alTail(ord), blks, alHead(r), alTail(r))
	}
}

// Prepends range [lo, hi] to the ascending ranges `rest` (all after it), merging when the first one starts at hi+1.
func xaAirRaRngAdd(lo any, hi any, rest any) any {
	if (pairp(rest) && (alWrap((hi + 1)) >= alHead(alHead(rest)))) {
		return alCons(alCons(lo, xaAirRaMax2(hi, alTail(alHead(rest)))), alTail(rest))
	} else {
		return alCons(alCons(lo, hi), rest)
	}
}

// Opens a run of `vid` ending at `hi` (its last position in the current block).
func xaAirRaRngOpen(vid any, hi any, rng any) any {
	ent := alGet(rng, vid)
	if (ent == nil) {
		return alPut(rng, vid, []any{true, hi, nil, hi})
	} else if alTruthy(alVecRef(ent, 0)) {
		return rng
	} else {
		return alPut(rng, vid, []any{true, hi, alVecRef(ent, 2), alVecRef(ent, 3)})
	}
}

// Closes `vid`'s open run at `lo`; with no open run, adds [lo, hi0] (a dead def or parameter) unless already covered.
func xaAirRaRngClose(vid any, lo any, hi0 any, rng any) any {
	ent := alGet(rng, vid)
	if (ent == nil) {
		return alPut(rng, vid, []any{nil, 0, []any{alCons(lo, hi0)}, hi0})
	} else if alTruthy(alVecRef(ent, 0)) {
		return alPut(rng, vid, []any{nil, 0, xaAirRaRngAdd(lo, alVecRef(ent, 1), alVecRef(ent, 2)), alVecRef(ent, 3)})
	} else if (pairp(alVecRef(ent, 2)) &&
		(alHead(alHead(alVecRef(ent, 2))) <= lo) &&
		(hi0 <= alTail(alHead(alVecRef(ent, 2))))) {
		return rng
	} else {
		return alPut(rng, vid, []any{nil, 0, xaAirRaRngAdd(lo, hi0, alVecRef(ent, 2)), alVecRef(ent, 3)})
	}
}

// Removes key `k` from a small association list `al` (preserving order of remaining entries).
func xaAirRaAlistDelInt(k any, al any, acc any) any {
	if (al == nil) {
		return reverse(acc)
	} else if (alHead(alHead(al)) == k) {
		return xaRevPrepend(acc, alTail(al))
	} else {
		return xaAirRaAlistDelInt(k, alTail(al), alCons(alHead(al), acc))
	}
}

// Converts a small `(vid . pos)` association list into a map once local open runs exceed 16.
func xaAirRaLmAlistToMap(al any, m any) any {
	if (al == nil) {
		return m
	} else {
		return xaAirRaLmAlistToMap(alTail(al), alPut(m, alHead(alHead(al)), alTail(alHead(al))))
	}
}

// Looks up `vid` in hybrid block-local map `lm` (nil, small assoc list, or map).
func xaAirRaLmGet(lm any, vid any) any {
	if (lm == nil) {
		return nil
	} else if pairp(lm) {
		return xaAirRaAlistGetInt(vid, lm)
	} else {
		return alGet(lm, vid)
	}
}

// Inserts absent `vid -> pos` into hybrid block-local map `lm` (promoting to map past 16 entries).
func xaAirRaLmPut(lm any, nlm any, vid any, pos any) any {
	if ((lm == nil) || pairp(lm)) {
		if (nlm < 16) {
			return alCons(alCons(vid, pos), lm)
		} else {
			return alPut(xaAirRaLmAlistToMap(lm, map[any]any{}), vid, pos)
		}
	} else {
		return alPut(lm, vid, pos)
	}
}

// Deletes `vid` from hybrid block-local map `lm`.
func xaAirRaLmDel(lm any, vid any) any {
	if (lm == nil) {
		return nil
	} else if pairp(lm) {
		return xaAirRaAlistDelInt(vid, lm, nil)
	} else {
		return alDel(lm, vid)
	}
}

// Collects the vreg keys of the association-list form `al` of a hybrid block-local map onto `acc`.
func xaAirRaLmKeysAl(al any, acc any) any {
	if (al == nil) {
		return acc
	} else {
		return xaAirRaLmKeysAl(alTail(al), alCons(alHead(alHead(al)), acc))
	}
}

// Returns all keys currently held in hybrid block-local map `lm`.
func xaAirRaLmKeys(lm any) any {
	if (lm == nil) {
		return nil
	} else if pairp(lm) {
		return xaAirRaLmKeysAl(lm, nil)
	} else {
		return mapKeys(lm)
	}
}

// Backward walk over one block, closing defs before opening uses at each instruction. Keep both
// operand cursors to load each MIR instruction once. `i` counts instructions not yet loaded.
// local
func xaAirRaRnglInsts(minsts []any, i int64, defs any, uses any, ipos int64, rng any, lm any, nlm any, lout any) any {
	if pairp(defs) {
		d := alHead(defs)
		vid := alVecRef(d, 1)
		p := func() any { if alEq(alVecRef(d, 2), alSym("early")) { return ipos }; return alWrap((ipos + 1)) }()
		h := func() any { if (nlm == 0) { return nil }; return xaAirRaLmGet(lm, vid) }()
		if (h == nil) {
			return xaAirRaRnglInsts(
				minsts,
				i,
				alTail(defs),
				uses,
				ipos,
				xaAirRaRngClose(vid, p, p, rng),
				lm,
				nlm,
				lout,
			)
		} else {
			return xaAirRaRnglInsts(
				minsts,
				i,
				alTail(defs),
				uses,
				ipos,
				rng,
				xaAirRaLmDel(lm, vid),
				alWrap((nlm - 1)),
				alCons(alCons(vid, alCons(p, h)), lout),
			)
		}
	} else if pairp(uses) {
		vid := alVecRef(alHead(uses), 1)
		if ((nlm > 0) && (!(xaAirRaLmGet(lm, vid) == nil))) {
			return xaAirRaRnglInsts(minsts, i, nil, alTail(uses), ipos, rng, lm, nlm, lout)
		} else {
			ent := alGet(rng, vid)
			if ((!(ent == nil)) && alTruthy(alVecRef(ent, 0))) {
				return xaAirRaRnglInsts(minsts, i, nil, alTail(uses), ipos, rng, lm, nlm, lout)
			} else {
				return xaAirRaRnglInsts(
					minsts,
					i,
					nil,
					alTail(uses),
					ipos,
					rng,
					xaAirRaLmPut(lm, nlm, vid, ipos),
					alWrap((nlm + 1)),
					lout,
				)
			}
		}
	} else if (i <= 0) {
		return []any{rng, lm, nlm, lout}
	} else {
		j := alWrap((i - 1))
		mi := alVecRef(minsts, j)
		return xaAirRaRnglInsts(
			minsts,
			j,
			alVecRef(mi, 2),
			alVecRef(mi, 1),
			alWrap((ipos - 2)),
			rng,
			lm,
			nlm,
			lout,
		)
	}
}

// Closes the runs of the block parameters `ps` at block start `bs` (a never-sighted one covers [bs, bs+1]); returns
// `(vec rng lm nlm lout)`.
func xaAirRaRnglParams(ps any, bs any, rng any, lm any, nlm any, lout any) any {
	if (ps == nil) {
		return []any{rng, lm, nlm, lout}
	} else {
		v := alHead(ps)
		h := func() any { if (nlm == 0) { return nil }; return xaAirRaLmGet(lm, v) }()
		if (h == nil) {
			return xaAirRaRnglParams(alTail(ps), bs, xaAirRaRngClose(v, bs, alWrap((bs + 1)), rng), lm, nlm, lout)
		} else {
			return xaAirRaRnglParams(
				alTail(ps),
				bs,
				rng,
				xaAirRaLmDel(lm, v),
				alWrap((nlm - 1)),
				alCons(alCons(v, alCons(bs, h)), lout),
			)
		}
	}
}

// Moves the local run of `vid` opened at `h` into `rng` (it continues into the previous block).
func xaAirRaRnglTransfer(vid any, h any, rng any) any {
	ent := alGet(rng, vid)
	if (ent == nil) {
		return alPut(rng, vid, []any{true, h, nil, h})
	} else {
		return alPut(rng, vid, []any{true, h, alVecRef(ent, 2), xaAirRaMax2(h, alVecRef(ent, 3))})
	}
}

// Closes at `bs` the runs of the live-in vregs `a` that are not live out of the previous block (local runs emit a
// segment; parameters are already closed); returns `(vec rng lout nloc)`, `nloc` counting the local runs closed.
func xaAirRaRnglCloseIns(a any, bs any, params any, rng any, lm any, lout any, nloc any) any {
	if (a == nil) {
		return []any{rng, lout, nloc}
	} else {
		v := alHead(a)
		h := func() any { if (lm == nil) { return nil }; return xaAirRaLmGet(lm, v) }()
		if (!(h == nil)) {
			return xaAirRaRnglCloseIns(
				alTail(a),
				bs,
				params,
				rng,
				lm,
				alCons(alCons(v, alCons(bs, h)), lout),
				alWrap((nloc + 1)),
			)
		} else if ((!(params == nil)) && alTruthy(xaAirRaMemqInt(v, params))) {
			return xaAirRaRnglCloseIns(alTail(a), bs, params, rng, lm, lout, nloc)
		} else {
			return xaAirRaRnglCloseIns(alTail(a), bs, params, xaAirRaRngClose(v, bs, bs, rng), lm, lout, nloc)
		}
	}
}

// Opens runs for every vreg of `vids` at `hi`.
func xaAirRaRngOpenVids(vids any, hi any, rng any) any {
	if (vids == nil) {
		return rng
	} else {
		return xaAirRaRngOpenVids(alTail(vids), hi, xaAirRaRngOpen(alHead(vids), hi, rng))
	}
}

// Fast-path block boundary when `lm` is empty and the block has no parameters (zero `lm` or `params` checks).
func xaAirRaRnglBoundaryFast(a any, b any, bs any, hi any, rng any) any {
	if (a == nil) {
		return xaAirRaRngOpenVids(b, hi, rng)
	} else if (b == nil) {
		return xaAirRaRnglCloseInsFast(a, bs, rng)
	} else if (alHead(a) == alHead(b)) {
		return xaAirRaRnglBoundaryFast(alTail(a), alTail(b), bs, hi, rng)
	} else if (alHead(a) < alHead(b)) {
		return xaAirRaRnglBoundaryFast(alTail(a), b, bs, hi, xaAirRaRngClose(alHead(a), bs, bs, rng))
	} else {
		return xaAirRaRnglBoundaryFast(a, alTail(b), bs, hi, xaAirRaRngOpen(alHead(b), hi, rng))
	}
}

// Fast-path close of live-in vregs `a` at `bs` when `lm` and `params` are both empty.
func xaAirRaRnglCloseInsFast(a any, bs any, rng any) any {
	if (a == nil) {
		return rng
	} else {
		return xaAirRaRnglCloseInsFast(alTail(a), bs, xaAirRaRngClose(alHead(a), bs, bs, rng))
	}
}

// Block boundary at `bs`: merges the sorted live-in set `a` of the block starting there (local runs `lm`) with the
// sorted live-out set `b` of the block before it (ending at `hi` + 1). A run in both stays open (a local one moves into
// `rng`), one only live-in closes at `bs`, a vreg only live-out opens a run at `hi`. Returns `(vec rng lout nloc)`.
func xaAirRaRnglBoundary(a any, b any, bs any, hi any, params any, rng any, lm any, lout any, nloc any) any {
	if (a == nil) {
		return []any{xaAirRaRngOpenVids(b, hi, rng), lout, nloc}
	} else if (b == nil) {
		return xaAirRaRnglCloseIns(a, bs, params, rng, lm, lout, nloc)
	} else if (alHead(a) == alHead(b)) {
		v := alHead(a)
		h := func() any { if (lm == nil) { return nil }; return xaAirRaLmGet(lm, v) }()
		if (!(h == nil)) {
			return xaAirRaRnglBoundary(
				alTail(a),
				alTail(b),
				bs,
				hi,
				params,
				xaAirRaRnglTransfer(v, h, rng),
				lm,
				lout,
				alWrap((nloc + 1)),
			)
		} else if ((!(params == nil)) && alTruthy(xaAirRaMemqInt(v, params))) {
			return xaAirRaRnglBoundary(
				alTail(a),
				alTail(b),
				bs,
				hi,
				params,
				xaAirRaRngOpen(v, hi, rng),
				lm,
				lout,
				nloc,
			)
		} else {
			return xaAirRaRnglBoundary(alTail(a), alTail(b), bs, hi, params, rng, lm, lout, nloc)
		}
	} else if (alHead(a) < alHead(b)) {
		v := alHead(a)
		h := func() any { if (lm == nil) { return nil }; return xaAirRaLmGet(lm, v) }()
		if (!(h == nil)) {
			return xaAirRaRnglBoundary(
				alTail(a),
				b,
				bs,
				hi,
				params,
				rng,
				lm,
				alCons(alCons(v, alCons(bs, h)), lout),
				alWrap((nloc + 1)),
			)
		} else if ((!(params == nil)) && alTruthy(xaAirRaMemqInt(v, params))) {
			return xaAirRaRnglBoundary(alTail(a), b, bs, hi, params, rng, lm, lout, nloc)
		} else {
			return xaAirRaRnglBoundary(
				alTail(a),
				b,
				bs,
				hi,
				params,
				xaAirRaRngClose(v, bs, bs, rng),
				lm,
				lout,
				nloc,
			)
		}
	} else {
		return xaAirRaRnglBoundary(
			a,
			alTail(b),
			bs,
			hi,
			params,
			xaAirRaRngOpen(alHead(b), hi, rng),
			lm,
			lout,
			nloc,
		)
	}
}

// Local runs of `ks` (keys of `lm`) not in the sorted live-in set `ins` (only with inconsistent liveness): they stay
// open into the previous block (moved into `rng`), or close at position 0 after the entry block (`entry-p`, segments).
func xaAirRaRnglLeftovers(ks any, ins any, lm any, entryP any, rng any, lout any) any {
	if (ks == nil) {
		return alCons(rng, lout)
	} else if alTruthy(xaAirRaMemqInt(alHead(ks), ins)) {
		return xaAirRaRnglLeftovers(alTail(ks), ins, lm, entryP, rng, lout)
	} else if alTruthy(entryP) {
		return xaAirRaRnglLeftovers(
			alTail(ks),
			ins,
			lm,
			entryP,
			rng,
			alCons(alCons(alHead(ks), alCons(0, xaAirRaLmGet(lm, alHead(ks)))), lout),
		)
	} else {
		return xaAirRaRnglLeftovers(
			alTail(ks),
			ins,
			lm,
			entryP,
			xaAirRaRnglTransfer(alHead(ks), xaAirRaLmGet(lm, alHead(ks)), rng),
			lout,
		)
	}
}

// Walks `rord`, the reversed linear block order (instructions, parameters, then the boundary with the block before),
// threading the range map `rng` and the local segments `lout`; returns `(rng . lout)`.
func xaAirRaRngBlks(rord any, blks any, liveIn any, liveOut any, blkSpans any, rng any, lout any) any {
	if (rord == nil) {
		return alCons(rng, lout)
	} else {
		bid := alHead(rord)
		bs := alHead(alGet(blkSpans, bid))
		blk := alVecRef(blks, bid)
		minsts := alVecRef(blk, 4)
		n := alLen(minsts)
		params := alVecRef(blk, 3)
		r1 := func() any {
			if (n == 0) {
				return []any{rng, nil, 0, lout}
			} else {
				return xaAirRaRnglInsts(
					minsts,
					n,
					nil,
					nil,
					alWrap((bs + alWrap((2 * alWrap((n + 1)))))),
					rng,
					nil,
					0,
					lout,
				)
			}
		}()
		r2 := func() any {
			if (params == nil) {
				return r1
			} else {
				return xaAirRaRnglParams(
					params,
					bs,
					alVecRef(r1, 0),
					alVecRef(r1, 1),
					alVecRef(r1, 2),
					alVecRef(r1, 3),
				)
			}
		}()
		rng2 := alVecRef(r2, 0)
		lm := alVecRef(r2, 1)
		nlm := alVecRef(r2, 2)
		lout2 := alVecRef(r2, 3)
		ins := alVecRef(liveIn, bid)
		nxt := alTail(rord)
		if ((nlm == 0) && (params == nil)) {
			rng3 := func() any { if (nxt == nil) { return xaAirRaRnglCloseInsFast(ins, bs, rng2) }; return xaAirRaRnglBoundaryFast(ins, alVecRef(liveOut, alHead(nxt)), bs, alWrap((bs - 1)), rng2) }()
			return xaAirRaRngBlks(nxt, blks, liveIn, liveOut, blkSpans, rng3, lout2)
		} else {
			r3 := func() any {
				if (nxt == nil) {
					return xaAirRaRnglCloseIns(ins, bs, params, rng2, lm, lout2, 0)
				} else {
					return xaAirRaRnglBoundary(
						ins,
						alVecRef(liveOut, alHead(nxt)),
						bs,
						alWrap((bs - 1)),
						params,
						rng2,
						lm,
						lout2,
						0,
					)
				}
			}()
			r4 := func() any { if (alVecRef(r3, 2) < nlm) { return xaAirRaRnglLeftovers(xaAirRaLmKeys(lm), ins, lm, (nxt == nil), alVecRef(r3, 0), alVecRef(r3, 1)) }; return alCons(alVecRef(r3, 0), alVecRef(r3, 1)) }()
			return xaAirRaRngBlks(nxt, blks, liveIn, liveOut, blkSpans, alHead(r4), alTail(r4))
		}
	}
}

// Live ranges of a multi-block function (see the section comment): `(rng . segs)`, the range map of the runs crossing
// a block boundary and the block-local segments `(vid lo . hi)` sorted by vid (ascending positions per vid).
func xaAirRaRngBuild(rord any, blks any, liveIn any, liveOut any, blkSpans any) any {
	b0 := alHead(rord)
	r := xaAirRaRngBlks(
		rord,
		blks,
		liveIn,
		liveOut,
		blkSpans,
		xaAirRaRngOpenVids(
			alVecRef(liveOut, b0),
			alWrap((alTail(alGet(blkSpans, b0)) - 1)),
			map[any]any{},
		),
		nil,
	)
	return alCons(alHead(r), xaAirRaSortCar(alTail(r)))
}

// Union of two ascending range lists, merging overlapping or adjacent (hi + 1 >= lo) ranges.
func xaAirRaRngUnion(a any, b any, acc any) any {
	if ((a == nil) && (b == nil)) {
		return reverse(acc)
	} else {
		takeA := ((b == nil) || (pairp(a) && (alHead(alHead(a)) <= alHead(alHead(b)))))
		r := func() any { if alTruthy(takeA) { return alHead(a) }; return alHead(b) }()
		return xaAirRaRngUnion(
			func() any { if alTruthy(takeA) { return alTail(a) }; return a }(),
			func() any { if alTruthy(takeA) { return b }; return alTail(b) }(),
			func() any { if (pairp(acc) && (alWrap((alTail(alHead(acc)) + 1)) >= alHead(r))) { return alCons(alCons(alHead(alHead(acc)), xaAirRaMax2(alTail(alHead(acc)), alTail(r))), alTail(acc)) }; return alCons(r, acc) }(),
		)
	}
}

// The leading local segments of `vid` in `segs` as an ascending range list (in reverse in `acc` until done).
func xaAirRaLsegTake(segs any, vid any, acc any) any {
	if (pairp(segs) && (alHead(alHead(segs)) == vid)) {
		return xaAirRaLsegTake(alTail(segs), vid, alCons(alTail(alHead(segs)), acc))
	} else {
		return reverse(acc)
	}
}

// Largest end of the ranges `rs`, at least `m`.
func xaAirRaRangesMaxHi(rs any, m any) any {
	if (rs == nil) {
		return m
	} else {
		return xaAirRaRangesMaxHi(alTail(rs), xaAirRaMax2(m, alTail(alHead(rs))))
	}
}

// Ranges and last position `(rs . emax)` of a vreg from its range map entry `rent` (or nil) and its block-local
// segments `locs` (an ascending range list, or nil).
func xaAirRaRngJoin(rent any, locs any) any {
	if (locs == nil) {
		if (rent == nil) {
			return nil
		} else {
			return alCons(xaAirRaRngFinal(rent), alVecRef(rent, 3))
		}
	} else if (rent == nil) {
		if (alTail(locs) == nil) {
			return alCons(locs, alTail(alHead(locs)))
		} else {
			u := xaAirRaRngUnion(locs, nil, nil)
			return alCons(u, xaAirRaRangesMaxHi(u, -1))
		}
	} else {
		return alCons(xaAirRaRngUnion(xaAirRaRngFinal(rent), locs, nil), xaAirRaRangesMaxHi(locs, alVecRef(rent, 3)))
	}
}

// Final ascending ranges of a range map entry (a still-open run closes at position 0).
func xaAirRaRngFinal(ent any) any {
	if alTruthy(alVecRef(ent, 0)) {
		return xaAirRaRngAdd(0, alVecRef(ent, 1), alVecRef(ent, 2))
	} else {
		return alVecRef(ent, 2)
	}
}

// True when some range of `rs` holds position `p` strictly inside it (the vreg is live across an instruction at `p`).
func xaAirRaRangesAcrossP(rs any, p any) any {
	if (rs == nil) {
		return nil
	} else if (alHead(alHead(rs)) >= p) {
		return nil
	} else if (alTail(alHead(rs)) > p) {
		return true
	} else {
		return xaAirRaRangesAcrossP(alTail(rs), p)
	}
}

// Initializes zero counts for both ends of every candidate copy in `ds` so `cc-count-list` uses one lookup per def.
func xaAirRaCcWant(ds any, cand any, m any) any {
	if (ds == nil) {
		return m
	} else {
		return xaAirRaCcWant(alTail(ds), cand, alPut(alPut(m, alHead(ds), 0), alGet(cand, alHead(ds)), 0))
	}
}

// Definition counts of the tracked vregs (pre-seeded to 0 in `cnt`) among the defined vregs `dlist`.
func xaAirRaCcCountList(dlist any, cnt any) any {
	if (dlist == nil) {
		return cnt
	} else {
		v := alHead(dlist)
		c := alGet(cnt, v)
		return xaAirRaCcCountList(
			alTail(dlist),
			func() any { if (c == nil) { return cnt }; return alPut(cnt, v, alWrap((c + 1))) }(),
		)
	}
}

// Definition count of tracked vreg `v` in `cnt`, a map or a dense i64-vec (-1 for an untracked id); nil if untracked.
func xaAirRaCcCnt(cnt any, v any) any {
	if i64Vecp(cnt) {
		c := alVecRef(cnt, v)
		if (c < 0) {
			return nil
		} else {
			return c
		}
	} else {
		return alGet(cnt, v)
	}
}

// True when candidate `d` is a qualifying pure copy: it and its source are each defined exactly once.
func xaAirRaCcValidP(d any, cand any, cnt any) any {
	u := alGet(cand, d)
	return ((!(u == nil)) && alEqual(xaAirRaCcCnt(cnt, d), 1) && alEqual(xaAirRaCcCnt(cnt, u), 1))
}

// Class root of qualifying copy `v`: follows copy sources while they qualify, at most `k` hops (the checker's
// xa-air-ra-chk-cc-follow bound); nil when the chain is longer, which leaves the copy a class of its own.
func xaAirRaCcFollow(v any, cand any, cnt any, k any) any {
	if (!(alTruthy(xaAirRaCcValidP(v, cand, cnt)))) {
		return v
	} else if (k <= 0) {
		return nil
	} else {
		return xaAirRaCcFollow(alGet(cand, v), cand, cnt, alWrap((k - 1)))
	}
}

// Prepends root events `(d . root)` for the qualifying copies among `ds` (copies whose root lies more than 64 hops away
// get none).
func xaAirRaCcRootsLoop(ds any, cand any, cnt any, acc any) any {
	if (ds == nil) {
		return acc
	} else if alTruthy(xaAirRaCcValidP(alHead(ds), cand, cnt)) {
		r := xaAirRaCcFollow(alHead(ds), cand, cnt, 64)
		return xaAirRaCcRootsLoop(
			alTail(ds),
			cand,
			cnt,
			func() any { if (r == nil) { return acc }; return alCons(alCons(alHead(ds), r), acc) }(),
		)
	} else {
		return xaAirRaCcRootsLoop(alTail(ds), cand, cnt, acc)
	}
}

// True when every candidate copy def of `ds` and its source (`cand`) is a fixnum vreg id in `0..n-1`, so the
// definition counts fit a dense vector.
func xaAirRaCcdOkP(ds any, cand any, n any) any {
	if (ds == nil) {
		return true
	} else {
		d := alHead(ds)
		u := alGet(cand, alHead(ds))
		if (numberp(d) && (d >= 0) && (d < n) && numberp(u) && (u >= 0) && (u < n)) {
			return xaAirRaCcdOkP(alTail(ds), cand, n)
		} else {
			return nil
		}
	}
}

// Dense xa-air-ra-cc-want: seeds the counts of both ends of every candidate copy of `ds` to 0 (untracked ids hold -1).
// local
// !unique: cnt: !i64-vec, -> !i64-vec
func xaAirRaCcdWant(ds any, cand any, cnt []int64) []int64 {
	if (ds == nil) {
		return cnt
	} else {
		return xaAirRaCcdWant(
			alTail(ds),
			cand,
			i64VecSet(i64VecSet(cnt, alHead(ds), 0), alGet(cand, alHead(ds)), 0),
		)
	}
}

// Dense xa-air-ra-cc-count-list: counts the definitions in `dlist` of the tracked vreg ids below `n`, in place.
// local
// !unique: cnt: !i64-vec, -> !i64-vec
func xaAirRaCcdCount(dlist any, n any, cnt []int64) []int64 {
	if (dlist == nil) {
		return cnt
	} else {
		v := alHead(dlist)
		if (numberp(v) && (v >= 0) && (v < n) && (alVecRef(cnt, v) >= 0)) {
			return xaAirRaCcdCount(alTail(dlist), n, i64VecSet(cnt, v, alWrap((alVecRef(cnt, v) + 1))))
		} else {
			return xaAirRaCcdCount(alTail(dlist), n, cnt)
		}
	}
}

// Materializes only the single-definition copy links. Subsequent walks need no map lookups or count checks.
// local
// !unique: links: !i64-vec, -> !i64-vec
func xaAirRaCcdLinks(ds any, cand any, cnt []int64, links []int64) []int64 {
	if (ds == nil) {
		return links
	} else {
		d := alHead(ds)
		u := alGet(cand, d)
		return xaAirRaCcdLinks(
			alTail(ds),
			cand,
			cnt,
			func() any { if ((alVecRef(cnt, d) == 1) && (alVecRef(cnt, u) == 1)) { return i64VecSet(links, d, u) }; return links }(),
		)
	}
}

// Same 64-hop cutoff as the checker, including cycles and exactly-64-hop paths to a terminal root.
// local
func xaAirRaCcdFollow(v int64, links []int64, k int64) int64 {
	u := alVecRef(links, v)
	if (u < 0) {
		return v
	} else if (k <= 0) {
		return -1
	} else {
		return xaAirRaCcdFollow(u, links, alWrap((k - 1)))
	}
}

// Looks up qualifying copy roots in the dense link table; emits events in the same order as the sparse walk.
// local
func xaAirRaCcdRoots(ds any, links []int64, acc any) any {
	if (ds == nil) {
		return acc
	} else {
		d := alHead(ds)
		u := alVecRef(links, d)
		r := func() any { if (u < 0) { return -1 }; return xaAirRaCcdFollow(u, links, 63) }()
		return xaAirRaCcdRoots(
			alTail(ds),
			links,
			func() any { if (r < 0) { return acc }; return alCons(alCons(d, r), acc) }(),
		)
	}
}

// Copy-class roots as vid-sorted `(vid . root)` events from the candidate copies `cand` (`d -> u`: a copy op with one
// def and one use, collected by the interval walk with their defs in `cand-l`). Use dense tables only for in-range IDs
// and sufficiently many candidates to amortize initialization; preserve the sparse walk for all other cases.
func xaAirRaCcRoots(cand any, candL any, dlist any, n any) any {
	if (candL == nil) {
		return nil
	} else {
		return xaAirRaSortCar(
			func() any {
				if ((n <= 4000) && alTruthy(xaAirRaCcdOkP(candL, cand, n))) {
					cnt := xaAirRaCcdCount(dlist, n, xaAirRaCcdWant(candL, cand, i64VecMake(n, -1)))
					if pairp(alTail(alTail(alTail(alTail(candL))))) {
						return xaAirRaCcdRoots(candL, xaAirRaCcdLinks(candL, cand, cnt, i64VecMake(n, -1)), nil)
					} else {
						return xaAirRaCcRootsLoop(candL, cand, cnt, nil)
					}
				} else {
					return xaAirRaCcRootsLoop(
						candL,
						cand,
						xaAirRaCcCountList(dlist, xaAirRaCcWant(candL, cand, map[any]any{})),
						nil,
					)
				}
			}(),
		)
	}
}

// Next sparse-table level from `v`: `w[i] = v[i] | v[i + half]` for i in [0, n - half).
func xaAirRaStLevel(v any, half any, i any, n any, acc any) any {
	if (alWrap((i + half)) >= n) {
		return xaAirListToVec(reverse(acc))
	} else {
		return xaAirRaStLevel(
			v,
			half,
			alWrap((i + 1)),
			n,
			alCons((alVecRef(v, i) | alVecRef(v, alWrap((i + half)))), acc),
		)
	}
}

// Remaining levels from `prev` (level j-1, `half` = 2^(j-1)) while the next one is non-empty.
func xaAirRaStBuildLoop(prev any, half any, acc any) any {
	if (half >= alLen(prev)) {
		return reverse(acc)
	} else {
		w := xaAirRaStLevel(prev, half, 0, alLen(prev), nil)
		return xaAirRaStBuildLoop(w, alWrap((half * 2)), alCons(w, acc))
	}
}

// Range-OR sparse table of fixnum vector `v`: a vector of levels, level j holding the OR of each window of 2^j elements.
func xaAirRaStBuild(v any) any {
	return xaAirListToVec(xaAirRaStBuildLoop(v, 1, []any{v}))
}

// floor(log2 n) for n >= 1.
func xaAirRaIlog2(n any, acc any) any {
	if (n <= 1) {
		return acc
	} else {
		return xaAirRaIlog2(alShr(n, 1), alWrap((acc + 1)))
	}
}

// OR of the table's base elements [lo, hi) (lo < hi) from two overlapping power-of-two windows,
// fast-pathing lengths 1 and 2 without computing ilog2.
func xaAirRaStQuery(st any, lo any, hi any) any {
	d := alWrap((hi - lo))
	if (d == 1) {
		return alVecRef(alVecRef(st, 0), lo)
	} else if (d == 2) {
		lv0 := alVecRef(st, 0)
		return (alVecRef(lv0, lo) | alVecRef(lv0, alWrap((lo + 1))))
	} else {
		j := xaAirRaIlog2(d, 0)
		lv := alVecRef(st, j)
		return (alVecRef(lv, lo) | alVecRef(lv, alWrap((hi - alWrap(alShl(1, j))))))
	}
}

// Packs kind bits (low 4 bits) and clobber register mask (bits 4..) per interesting position into one 61-bit fixnum.
func xaAirRaXqPackedVals(ipv any, kv any, k any, n any, cspV any, posMask any, caller any, acc any) any {
	if (k >= n) {
		return xaAirListToVec(reverse(acc))
	} else {
		p := alVecRef(ipv, k)
		m0 := func() any { if alTruthy(xaAirRaVecHasP(cspV, p)) { return caller }; return 0 }()
		pm := func() any { if (posMask == nil) { return nil }; return alGet(posMask, p) }()
		mk := func() any { if (pm == nil) { return m0 }; return (m0 | pm) }()
		return xaAirRaXqPackedVals(
			ipv,
			kv,
			alWrap((k + 1)),
			n,
			cspV,
			posMask,
			caller,
			alCons((alWrap(alShl(mk, 4)) | alVecRef(kv, k)), acc),
		)
	}
}

// Clobber masks of the interesting positions `ipv[k..n)`: every caller-saved register at a call or default safepoint
// (`csp-v`), plus the registers explicitly clobbered there (`pos-mask`, nil when none).
func xaAirRaXqPosMasks(ipv any, k any, n any, cspV any, posMask any, caller any, acc any) any {
	if (k >= n) {
		return xaAirListToVec(reverse(acc))
	} else {
		p := alVecRef(ipv, k)
		m0 := func() any { if alTruthy(xaAirRaVecHasP(cspV, p)) { return caller }; return 0 }()
		pm := func() any { if (posMask == nil) { return nil }; return alGet(posMask, p) }()
		return xaAirRaXqPosMasks(
			ipv,
			alWrap((k + 1)),
			n,
			cspV,
			posMask,
			caller,
			alCons(func() any { if (pm == nil) { return m0 }; return (m0 | pm) }(), acc),
		)
	}
}

// Fills the next-position table in place for positions `p..maxp`: `nv[p]` is the index of the first interesting
// position of `ipv` above `p`.
// local
// !unique: nv: !i64-vec, -> !i64-vec
func xaAirRaXqNextFill(nv []int64, ipv any, n any, k any, p any, maxp any) []int64 {
	if (p > maxp) {
		return nv
	} else if ((k < n) && (alVecRef(ipv, k) <= p)) {
		return xaAirRaXqNextFill(nv, ipv, n, alWrap((k + 1)), p, maxp)
	} else {
		return xaAirRaXqNextFill(i64VecSet(nv, p, k), ipv, n, k, alWrap((p + 1)), maxp)
	}
}

// Compact crossing context `(vec ipv n table-a table-b nil next-v)`, `next-v` an i64-vec: when the target has <= 56
// numbered registers (both x86-64 and AArch64), packs `(mask << 4) | kind` into one sparse table (`table-b = nil`) to
// halve build/query work.
func xaAirRaXqContext(xpc any, clobMap any, target any, maxp any) any {
	ipv := alVecRef(xpc, 0)
	kv := alVecRef(xpc, 1)
	n := alLen(ipv)
	expM := alVecRef(clobMap, 2)
	posMask := func() any { if (alLen(expM) == 0) { return nil }; return xaAirRaLxPosMasks(mapKeys(expM), expM, xaAirRaTgtRegIdxMap(target), map[any]any{}) }()
	cspV := alVecRef(clobMap, 1)
	caller := xaAirRaTgtCallerMask(target)
	nextV := xaAirRaXqNextFill(
		i64VecMake(func() any { if (maxp < 0) { return 0 }; return alWrap((maxp + 1)) }(), 0),
		ipv,
		n,
		0,
		0,
		maxp,
	)
	if (alLen(xaAirRaTgtRegNames(target)) <= 56) {
		return []any{
			ipv,
			n,
			xaAirRaStBuild(xaAirRaXqPackedVals(ipv, kv, 0, n, cspV, posMask, caller, nil)),
			nil,
			nil,
			nextV,
		}
	} else {
		return []any{
			ipv,
			n,
			xaAirRaStBuild(kv),
			xaAirRaStBuild(xaAirRaXqPosMasks(ipv, 0, n, cspV, posMask, caller, nil)),
			nil,
			nextV,
		}
	}
}

// Queries the packed `(mask << 4) | kind` sparse table over ascending live ranges, accumulating OR in `acc`.
func xaAirRaXqRangesPacked(rs any, nv any, pt any, acc any) any {
	if (rs == nil) {
		if (acc == 0) {
			return nil
		} else {
			return alCons((acc & 15), alShr(acc, 4))
		}
	} else {
		r0 := alHead(rs)
		lo := alHead(r0)
		hi := alTail(r0)
		if (alWrap((hi - lo)) < 2) {
			return xaAirRaXqRangesPacked(alTail(rs), nv, pt, acc)
		} else {
			k0 := alVecRef(nv, lo)
			k1 := alVecRef(nv, alWrap((hi - 1)))
			return xaAirRaXqRangesPacked(
				alTail(rs),
				nv,
				pt,
				func() any { if (k0 < k1) { return (acc | xaAirRaStQuery(pt, k0, k1)) }; return acc }(),
			)
		}
	}
}

// Queries the kinds and clobber mask strictly inside the live ranges; returns `(bits . mask)` or nil.
// When `mt` is nil, `kt` is a single packed `(mask << 4) | kind` sparse table.
func xaAirRaXqRanges(rs any, nv any, kt any, mt any, bits any, mask any) any {
	if (mt == nil) {
		if (pairp(rs) && (alTail(rs) == nil)) {
			r0 := alHead(rs)
			lo := alHead(r0)
			hi := alTail(r0)
			if (alWrap((hi - lo)) < 2) {
				return nil
			} else {
				k0 := alVecRef(nv, lo)
				k1 := alVecRef(nv, alWrap((hi - 1)))
				if (k0 < k1) {
					pv := xaAirRaStQuery(kt, k0, k1)
					if (pv == 0) {
						return nil
					} else {
						return alCons((pv & 15), alShr(pv, 4))
					}
				} else {
					return nil
				}
			}
		} else {
			return xaAirRaXqRangesPacked(rs, nv, kt, 0)
		}
	} else if (rs == nil) {
		if (bits == 0) {
			return nil
		} else {
			return alCons(bits, mask)
		}
	} else {
		lo := alHead(alHead(rs))
		hi := alTail(alHead(rs))
		if (alWrap((hi - lo)) < 2) {
			return xaAirRaXqRanges(alTail(rs), nv, kt, mt, bits, mask)
		} else {
			k0 := alVecRef(nv, lo)
			k1 := alVecRef(nv, alWrap((hi - 1)))
			if (k0 < k1) {
				return xaAirRaXqRanges(
					alTail(rs),
					nv,
					kt,
					mt,
					(bits | xaAirRaStQuery(kt, k0, k1)),
					(mask | xaAirRaStQuery(mt, k0, k1)),
				)
			} else {
				return xaAirRaXqRanges(alTail(rs), nv, kt, mt, bits, mask)
			}
		}
	}
}

// Cold-safepoint positions of the sorted vector `cv` strictly inside the ascending ranges `rs`, ascending.
func xaAirRaXqCsps(rs any, cv any, acc any) any {
	if (rs == nil) {
		return reverse(acc)
	} else {
		return xaAirRaXqCsps(
			alTail(rs),
			cv,
			xaAirRaXqCspsScan(
				cv,
				xaAirRaVecFirstGt(cv, alHead(alHead(rs)), 0, alLen(cv)),
				alTail(alHead(rs)),
				acc,
			),
		)
	}
}

// Prepends the positions `cv[k..]` below `hi`.
func xaAirRaXqCspsScan(cv any, k any, hi any, acc any) any {
	if ((k >= alLen(cv)) || (alVecRef(cv, k) >= hi)) {
		return acc
	} else {
		return xaAirRaXqCspsScan(cv, alWrap((k + 1)), hi, alCons(alVecRef(cv, k), acc))
	}
}

// True when the interval is live across some call, safepoint or clobbering instruction (compact, list or span form).
func xaAirRaIvCrossesAnyP(iv any) any {
	return (!(xaAirRaIvXp(iv) == nil))
}

// Folds vid-sorted hint events into a map `vid -> hint` (`kind`: 'first, 'tied, 'uniq or 'segs; the fallback for vregs
// whose ids are not their indices).
func xaAirRaEvToMap(evs any, kind any, m any) any {
	if (evs == nil) {
		return m
	} else {
		vid := alHead(alHead(evs))
		v := func() any {
			if alEq(kind, alSym("tied")) {
				return xaAirRaEvTied(evs, vid, nil)
			} else if alEq(kind, alSym("uniq")) {
				return xaAirRaEvUniq(evs, vid, nil)
			} else if alEq(kind, alSym("segs")) {
				return xaAirRaLsegTake(evs, vid, nil)
			} else {
				return xaAirRaEvFirst(evs, vid)
			}
		}()
		return xaAirRaEvToMap(
			xaAirRaEvDropEq(evs, vid),
			kind,
			func() any { if (v == nil) { return m }; return alPut(m, vid, v) }(),
		)
	}
}

// Materializes the final list of interval records with hole-aware safepoint/call crossing flags and crossed positions
// (compact form with a clobber mask when `xq-mode` is set: `xq` the compact context, or nil without interesting
// positions; such records also carry the secondary tie in slot 17). The fixed/tied/edge-copy/copy-root/secondary-tie
// hints `fe te ie oe ce t2e` and the local range segments `le` are vid-sorted event lists zipped in vreg order while
// `zip-p` (returning 'restart at the first vreg whose id is not its index), else maps of the folded hints.
// local
func xaAirRaIvBuildListLoop(vregs []any, i int64, n int64, spans any, arenaM any, mustSpillM any, xpc any, rng any, hasArena any, hasMs any, xqMode any, xq any, zipP any, fe any, te any, ie any, oe any, ce any, le any, t2e any, acc any) any {
	if (i >= n) {
		return reverse(acc)
	} else {
		vr := alVecRef(vregs, i)
		vid := alVecRef(vr, 0)
		rep := alVecRef(vr, 2)
		rent := func() any { if (rng == nil) { return nil }; return alGet(rng, vid) }()
		lP := alAnd(zipP, func() any { return (pairp(le) && (alHead(alHead(le)) == vid)) })
		locs := func() any {
			if alTruthy(lP) {
				return xaAirRaLsegTake(le, vid, nil)
			} else if alTruthy(zipP) {
				return nil
			} else {
				return alGet(le, vid)
			}
		}()
		rj := func() any { if (rng == nil) { return nil }; return xaAirRaRngJoin(rent, locs) }()
		rr := func() any { if (rj == nil) { return nil }; return alHead(rj) }()
		sph := func() any { if (rng == nil) { return alGet(spans, vid) }; return nil }()
		s := func() any {
			if pairp(rr) {
				return alHead(alHead(rr))
			} else if (sph == nil) {
				return -1
			} else {
				return alHead(sph)
			}
		}()
		e := func() any {
			if pairp(rr) {
				return alTail(rj)
			} else if (sph == nil) {
				return -1
			} else {
				return alTail(sph)
			}
		}()
		rs := func() any {
			if pairp(rr) {
				return rr
			} else if (s < 0) {
				return nil
			} else {
				return []any{alCons(s, e)}
			}
		}()
		xr := func() any {
			if alTruthy(xqMode) {
				if ((xq == nil) || (s < 0)) {
					return nil
				} else {
					return xaAirRaXqRanges(rs, alVecRef(xq, 5), alVecRef(xq, 2), alVecRef(xq, 3), 0, 0)
				}
			} else if ((xpc == nil) || (s < 0)) {
				return alCons(0, nil)
			} else {
				ipv := alVecRef(xpc, 0)
				return xaAirRaXpRanges(rs, ipv, alVecRef(xpc, 1), alLen(ipv), 0, nil)
			}
		}()
		kbits := func() any { if (xr == nil) { return 0 }; return alHead(xr) }()
		crossSp := (!((kbits & 1) == 0))
		crossCall := ((!((kbits & 2) == 0)) || ((!((kbits & 4) == 0)) && alEq(xaAirRaRepKind(rep), alSym("simd"))))
		xp := func() any {
			if alTruthy(xqMode) {
				if (xr == nil) {
					return nil
				} else if ((kbits & 4) == 0) {
					return alSym("crossed")
				} else {
					return alSym("csp")
				}
			} else {
				return alTail(xr)
			}
		}()
		fP := alAnd(zipP, func() any { return (pairp(fe) && (alHead(alHead(fe)) == vid)) })
		tP := alAnd(zipP, func() any { return (pairp(te) && (alHead(alHead(te)) == vid)) })
		iP := alAnd(zipP, func() any { return (pairp(ie) && (alHead(alHead(ie)) == vid)) })
		oP := alAnd(zipP, func() any { return (pairp(oe) && (alHead(alHead(oe)) == vid)) })
		cP := alAnd(zipP, func() any { return (pairp(ce) && (alHead(alHead(ce)) == vid)) })
		fh := func() any {
			if alTruthy(fP) {
				return alTail(alHead(fe))
			} else if alTruthy(zipP) {
				return nil
			} else {
				return alGet(fe, vid)
			}
		}()
		th := func() any {
			if alTruthy(tP) {
				return xaAirRaEvTied(te, vid, nil)
			} else if alTruthy(zipP) {
				return nil
			} else {
				return alGet(te, vid)
			}
		}()
		ah := func() any { if alTruthy(hasArena) { return alGet(arenaM, vid) }; return nil }()
		msh := func() any { if alTruthy(hasMs) { return alHas(mustSpillM, vid) }; return nil }()
		ein := func() any {
			if alTruthy(iP) {
				return xaAirRaEvUniq(ie, vid, nil)
			} else if alTruthy(zipP) {
				return nil
			} else {
				return alGet(ie, vid)
			}
		}()
		eout := func() any {
			if alTruthy(oP) {
				return xaAirRaEvUniq(oe, vid, nil)
			} else if alTruthy(zipP) {
				return nil
			} else {
				return alGet(oe, vid)
			}
		}()
		cr := func() any {
			if alTruthy(cP) {
				return alTail(alHead(ce))
			} else if alTruthy(zipP) {
				return nil
			} else {
				return alGet(ce, vid)
			}
		}()
		t2P := alAnd(zipP, func() any { return (pairp(t2e) && (alHead(alHead(t2e)) == vid)) })
		t2 := func() any {
			if alTruthy(t2P) {
				return alTail(alHead(t2e))
			} else if alTruthy(zipP) {
				return nil
			} else {
				return alGet(t2e, vid)
			}
		}()
		if (alTruthy(zipP) && (!(vid == i))) {
			return alSym("restart")
		} else {
			return xaAirRaIvBuildListLoop(
				vregs,
				alWrap((i + 1)),
				n,
				spans,
				arenaM,
				mustSpillM,
				xpc,
				rng,
				hasArena,
				hasMs,
				xqMode,
				xq,
				zipP,
				func() any { if alTruthy(fP) { return xaAirRaEvDropEq(alTail(fe), vid) }; return fe }(),
				func() any { if alTruthy(tP) { return xaAirRaEvDropEq(alTail(te), vid) }; return te }(),
				func() any { if alTruthy(iP) { return xaAirRaEvDropEq(alTail(ie), vid) }; return ie }(),
				func() any { if alTruthy(oP) { return xaAirRaEvDropEq(alTail(oe), vid) }; return oe }(),
				func() any { if alTruthy(cP) { return xaAirRaEvDropEq(alTail(ce), vid) }; return ce }(),
				func() any { if alTruthy(lP) { return xaAirRaEvDropEq(alTail(le), vid) }; return le }(),
				func() any { if alTruthy(t2P) { return xaAirRaEvDropEq(alTail(t2e), vid) }; return t2e }(),
				alCons(func() any {
					if alTruthy(xqMode) {
						return []any{
							vid,
							rep,
							s,
							e,
							crossSp,
							crossCall,
							fh,
							th,
							ah,
							msh,
							nil,
							xp,
							ein,
							eout,
							rs,
							cr,
							func() any { if (xr == nil) { return 0 }; return alTail(xr) }(),
							t2,
						}
					} else {
						return []any{vid, rep, s, e, crossSp, crossCall, fh, th, ah, msh, nil, xp, ein, eout, rs, cr}
					}
				}(), acc),
			)
		}
	}
}

// Builds full `ra-ivinfo` (intervals, flag ranges, safepoints, calls, clobbers, arena exits), with a fast single-block bypass.
func xaAirRaBuildIntervalsCore(mfn any, order any, liveIn any, liveOut any, singleBlkP any) any {
	return xaAirRaBuildIntervalsTgt(mfn, order, liveIn, liveOut, singleBlkP, nil)
}

// xa-air-ra-build-intervals-core for the allocator of `target` (nil: the checker's explicit records): the records get
// the compact crossing form with clobber masks and the bundle carries the clobber structure (slot 12).
// When `has-arena-p` is nil, skips the whole-function arena-CFG scan.
func xaAirRaBuildIntervalsTgtOpt(mfn any, order any, liveIn any, liveOut any, singleBlkP any, target any, hasArenaP any) any {
	vregs := alVecRef(mfn, 2)
	blks := alVecRef(mfn, 3)
	acfg := func() any {
		if (!alTruthy(hasArenaP)) {
			return alCons(map[any]any{}, map[any]any{})
		} else if alTruthy(singleBlkP) {
			minsts0 := alVecRef(alVecRef(blks, 0), 4)
			return alCons(alTail(xaAirRaAssignArenaIdsInsts(minsts0, 0, alLen(minsts0), 0, 1, map[any]any{})), map[any]any{})
		} else {
			return xaAirRaComputeArenaCfg(blks, order)
		}
	}()
	idMap := alHead(acfg)
	arenaIn := alTail(acfg)
	mustSpillM := func() any { if (alTruthy(singleBlkP) || (alVecRef(mfn, 5) == nil)) { return map[any]any{} }; return xaAirRaComputeMustSpillLoop(blks, order, liveIn, map[any]any{}) }()
	x64P := ((!(target == nil)) && alEqual(xaAirRaTgtName(target), "x86-64"))
	wres := xaAirRaIvWalkBlks(
		order,
		blks,
		liveIn,
		liveOut,
		idMap,
		arenaIn,
		0,
		singleBlkP,
		map[any]any{},
		nil,
		nil,
		map[any]any{},
		map[any]any{},
		nil,
		nil,
		nil,
		nil,
		nil,
		nil,
		map[any]any{},
		nil,
		nil,
		nil,
		nil,
		x64P,
		nil,
	)
	arenaM := alVecRef(wres, 3)
	frList := alVecRef(wres, 4)
	spList := alVecRef(wres, 5)
	callList := alVecRef(wres, 6)
	clobList := alVecRef(wres, 7)
	aeList := alVecRef(wres, 8)
	fclobList := alVecRef(wres, 9)
	blkSpans := alVecRef(wres, 10)
	rngs := func() any { if alTruthy(singleBlkP) { return nil }; return xaAirRaRngBuild(reverse(order), blks, liveIn, liveOut, blkSpans) }()
	rng := func() any { if alTruthy(singleBlkP) { return nil }; return alHead(rngs) }()
	segs := func() any { if alTruthy(singleBlkP) { return nil }; return alTail(rngs) }()
	spans1 := func() any {
		if alTruthy(singleBlkP) {
			return xaAirRaIvRevBlks(
				reverse(order),
				blks,
				liveIn,
				liveOut,
				blkSpans,
				alVecRef(wres, 0),
				map[any]any{},
			)
		} else {
			return nil
		}
	}()
	cspList := alVecRef(wres, 12)
	xpc := xaAirRaXpContext(spList, callList, clobList, cspList)
	clobMap := func() any { if (target == nil) { return nil }; return xaAirRaBuildClobMap(target, spList, callList, clobList) }()
	xq := func() any { if ((target == nil) || (xpc == nil)) { return nil }; return xaAirRaXqContext(xpc, clobMap, target, alVecRef(wres, 16)) }()
	ecp := func() any { if alTruthy(singleBlkP) { return alCons(nil, nil) }; return xaAirRaEcPartnerMaps(order, blks, nil, nil) }()
	fixedEv := xaAirRaSortCar(reverse(alVecRef(wres, 1)))
	tiedEv := xaAirRaSortCar(reverse(alVecRef(wres, 2)))
	tied2Ev := xaAirRaSortCar(reverse(alVecRef(wres, 17)))
	croots := xaAirRaCcRoots(alVecRef(wres, 11), alVecRef(wres, 15), alVecRef(wres, 14), alLen(vregs))
	nv := alLen(vregs)
	hasArena := (alLen(arenaM) > 0)
	hasMs := (alLen(mustSpillM) > 0)
	ivs0 := xaAirRaIvBuildListLoop(
		vregs,
		0,
		nv,
		spans1,
		arenaM,
		mustSpillM,
		xpc,
		rng,
		hasArena,
		hasMs,
		(!(target == nil)),
		xq,
		true,
		fixedEv,
		tiedEv,
		alHead(ecp),
		alTail(ecp),
		croots,
		segs,
		tied2Ev,
		nil,
	)
	ivs := func() any {
		if alEq(ivs0, alSym("restart")) {
			return xaAirRaIvBuildListLoop(
				vregs,
				0,
				nv,
				spans1,
				arenaM,
				mustSpillM,
				xpc,
				rng,
				hasArena,
				hasMs,
				(!(target == nil)),
				xq,
				nil,
				xaAirRaEvToMap(fixedEv, alSym("first"), map[any]any{}),
				xaAirRaEvToMap(tiedEv, alSym("tied"), map[any]any{}),
				xaAirRaEvToMap(alHead(ecp), alSym("uniq"), map[any]any{}),
				xaAirRaEvToMap(alTail(ecp), alSym("uniq"), map[any]any{}),
				xaAirRaEvToMap(croots, alSym("first"), map[any]any{}),
				xaAirRaEvToMap(segs, alSym("segs"), map[any]any{}),
				xaAirRaEvToMap(tied2Ev, alSym("first"), map[any]any{}),
				nil,
			)
		} else {
			return ivs0
		}
	}()
	return []any{
		alSym("ra-ivinfo"),
		ivs,
		frList,
		spList,
		callList,
		clobList,
		aeList,
		blkSpans,
		mustSpillM,
		fclobList,
		cspList,
		alVecRef(wres, 13),
		clobMap,
	}
}

// Compatibility wrapper for `xa-air-ra-build-intervals-tgt-opt` with arena scanning enabled.
func xaAirRaBuildIntervalsTgt(mfn any, order any, liveIn any, liveOut any, singleBlkP any, target any) any {
	return xaAirRaBuildIntervalsTgtOpt(mfn, order, liveIn, liveOut, singleBlkP, target, true)
}

// Multi-block interval-construction entry point wrapping `xa-air-ra-build-intervals-core`.
func xaAirRaBuildIntervals(mfn any, order any, liveIn any, liveOut any) any {
	return xaAirRaBuildIntervalsCore(mfn, order, liveIn, liveOut, nil)
}

// Returns true when a parallel-copy location is a stack/memory slot (`gc-slot`, `raw-slot`, `simd-slot`, or `scratch-slot`).
func xaAirRaParcopySlotP(loc any) any {
	return (pairp(loc) &&
		(alEq(alHead(loc), alSym("gc-slot")) ||
			alEq(alHead(loc), alSym("raw-slot")) ||
			alEq(alHead(loc), alSym("simd-slot")) ||
			alEq(alHead(loc), alSym("scratch-slot"))))
}

// Prefix-matching helper used to classify FP and SIMD register names (non-allocating).
func xaAirRaParcopyStartsWithP(s any, pfx any) any {
	return stringEqAt(s, 0, pfx)
}

// Checks whether an ASCII code point is a decimal digit `'0'..'9'`.
func xaAirRaParcopyDigitP(cc any) any {
	return ((cc >= 48) && (cc <= 57))
}

// Identifies scalar/vector FP register names (`xmm*` on x86-64, `d<digit>*` on AArch64).
func xaAirRaParcopyFpRegP(loc any) any {
	return alAnd(
		stringp(loc),
		func() any {
			return alOr(
				xaAirRaParcopyStartsWithP(loc, "xmm"),
				func() any {
					return alAnd(
						(alLen(loc) >= 2),
						func() any {
							return alAnd((alAt(loc, 0) == 100), func() any { return xaAirRaParcopyDigitP(alAt(loc, 1)) })
						},
					)
				},
			)
		},
	)
}

// Identifies 128-bit+ SIMD locations (tagged SIMD slots, `ymm*`/`zmm*`, or AArch64 `q*`/`v*` regs).
func xaAirRaParcopySimdLocP(loc any) any {
	if pairp(loc) {
		return (alEq(alHead(loc), alSym("simd-slot")) ||
			(alEq(alHead(loc), alSym("raw-slot")) &&
				pairp(alTail(alTail(loc))) &&
				alEq(nth(2, loc), alSym("simd"))))
	} else if stringp(loc) {
		return alOr(
			xaAirRaParcopyStartsWithP(loc, "ymm"),
			func() any {
				return alOr(
					xaAirRaParcopyStartsWithP(loc, "zmm"),
					func() any {
						return alAnd(
							(alLen(loc) >= 2),
							func() any {
								return alAnd(
									((alAt(loc, 0) == 113) || (alAt(loc, 0) == 118)),
									func() any {
										return xaAirRaParcopyDigitP(alAt(loc, 1))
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
}

// True when the list `xs` has at most `k` elements; walks at most k+1 cells.
func xaAirRaLenLeP(xs any, k any) any {
	if (xs == nil) {
		return true
	} else if (k <= 0) {
		return nil
	} else {
		return xaAirRaLenLeP(alTail(xs), alWrap((k - 1)))
	}
}

// xa-air-ra-parcopy-validate for a short copy list: the destinations seen so far live in a list compared with `equal`,
// as the map keys compare, so the verdict and its order are unchanged without hashing every location.
func xaAirRaParcopyValidateL(copies any, tmpReg any, seen any) any {
	if (copies == nil) {
		return nil
	} else {
		p := alHead(copies)
		d := alHead(p)
		s := alTail(p)
		if (alEqual(d, tmpReg) || alEqual(s, tmpReg)) {
			return []any{alSym("err"), alCat("parcopy tmp-reg conflict: ", formatSexp(tmpReg))}
		} else if alTruthy(xaAirRaInListP(d, seen)) {
			return []any{alSym("err"), alCat("parcopy duplicate destination: ", formatSexp(d))}
		} else {
			return xaAirRaParcopyValidateL(alTail(copies), tmpReg, alCons(d, seen))
		}
	}
}

// Rejects parallel copies that touch the reserved cycle-break temp register or assign the same destination twice.
func xaAirRaParcopyValidate(copies any, tmpReg any, dsts any) any {
	if (copies == nil) {
		return nil
	} else {
		p := alHead(copies)
		d := alHead(p)
		s := alTail(p)
		if (alEqual(d, tmpReg) || alEqual(s, tmpReg)) {
			return []any{alSym("err"), alCat("parcopy tmp-reg conflict: ", formatSexp(tmpReg))}
		} else if alHas(dsts, d) {
			return []any{alSym("err"), alCat("parcopy duplicate destination: ", formatSexp(d))}
		} else {
			return xaAirRaParcopyValidate(alTail(copies), tmpReg, alPut(dsts, d, true))
		}
	}
}

// Drops trivial `dst == src` identity moves before parallel-copy scheduling.
func xaAirRaParcopyFilterSelf(copies any, acc any) any {
	if (copies == nil) {
		return reverse(acc)
	} else {
		p := alHead(copies)
		d := alHead(p)
		s := alTail(p)
		if alEqual(d, s) {
			return xaAirRaParcopyFilterSelf(alTail(copies), acc)
		} else {
			return xaAirRaParcopyFilterSelf(alTail(copies), alCons(p, acc))
		}
	}
}

// Classifies any location belonging to the unified FP/SIMD register-and-slot partition: SIMD slots and the register
// names `xmm*`/`ymm*`/`zmm*` and `d`/`q`/`v` followed by a digit (`simd-loc-p` or `fp-reg-p`, dispatched on the
// first character so general-purpose register names cost one test).
func xaAirRaParcopyFpSimdP(loc any) any {
	if pairp(loc) {
		return xaAirRaParcopySimdLocP(loc)
	} else if stringp(loc) {
		n := alLen(loc)
		if (n == 0) {
			return nil
		} else {
			c0 := alAt(loc, 0)
			if (c0 == 120) {
				return xaAirRaParcopyStartsWithP(loc, "xmm")
			} else if (c0 == 121) {
				return xaAirRaParcopyStartsWithP(loc, "ymm")
			} else if (c0 == 122) {
				return xaAirRaParcopyStartsWithP(loc, "zmm")
			} else if ((c0 == 113) || (c0 == 118) || (c0 == 100)) {
				return alAnd((n >= 2), func() any { return xaAirRaParcopyDigitP(alAt(loc, 1)) })
			} else {
				return nil
			}
		}
	} else {
		return nil
	}
}

// Checks whether an FP/SIMD copy partition touches any 16-byte SIMD location to select wide scratch temporaries.
func xaAirRaParcopyHasSimdP(copies any) any {
	if (copies == nil) {
		return nil
	} else if (alTruthy(xaAirRaParcopySimdLocP(alHead(alHead(copies)))) ||
		alTruthy(xaAirRaParcopySimdLocP(alTail(alHead(copies))))) {
		return true
	} else {
		return xaAirRaParcopyHasSimdP(alTail(copies))
	}
}

// Checks whether a copy partition names a 256-bit "ymm" register (x86-64 edges carrying AVX vectors), whose cycles
// must break through the 32-byte `ymm-tmp` rather than a 16-byte temp.
func xaAirRaParcopyHasYmmP(copies any) any {
	if (copies == nil) {
		return nil
	} else if ((stringp(alHead(alHead(copies))) &&
			alTruthy(xaAirRaParcopyStartsWithP(alHead(alHead(copies)), "ymm"))) ||
		(stringp(alTail(alHead(copies))) &&
			alTruthy(xaAirRaParcopyStartsWithP(alTail(alHead(copies)), "ymm")))) {
		return true
	} else {
		return xaAirRaParcopyHasYmmP(alTail(copies))
	}
}

// Splits parallel copies into initial FP/SIMD and GPR buckets while seeding the set of FP/SIMD-touched locations.
func xaAirRaParcopySeed(copies any, fpLocs any, fpSimdAcc any, gprAcc any) any {
	if (copies == nil) {
		return []any{fpLocs, fpSimdAcc, reverse(gprAcc)}
	} else {
		p := alHead(copies)
		d := alHead(p)
		s := alTail(p)
		if (alTruthy(xaAirRaParcopyFpSimdP(d)) || alTruthy(xaAirRaParcopyFpSimdP(s))) {
			return xaAirRaParcopySeed(
				alTail(copies),
				alPut(alPut(fpLocs, d, true), s, true),
				alCons(p, fpSimdAcc),
				gprAcc,
			)
		} else {
			return xaAirRaParcopySeed(alTail(copies), fpLocs, fpSimdAcc, alCons(p, gprAcc))
		}
	}
}

// Iterates transitive closure over shared slots so any move touching an FP/SIMD-connected slot stays in the FP/SIMD partition.
func xaAirRaParcopyExpand(rem any, fpLocs any, fpSimdAcc any, gprAcc any, changed any) any {
	if (rem == nil) {
		if alTruthy(changed) {
			return xaAirRaParcopyExpand(reverse(gprAcc), fpLocs, fpSimdAcc, nil, nil)
		} else {
			return []any{reverse(gprAcc), reverse(fpSimdAcc)}
		}
	} else {
		p := alHead(rem)
		d := alHead(p)
		s := alTail(p)
		if (alHas(fpLocs, d) || alHas(fpLocs, s)) {
			return xaAirRaParcopyExpand(
				alTail(rem),
				alPut(alPut(fpLocs, d, true), s, true),
				alCons(p, fpSimdAcc),
				gprAcc,
				true,
			)
		} else {
			return xaAirRaParcopyExpand(alTail(rem), fpLocs, fpSimdAcc, alCons(p, gprAcc), changed)
		}
	}
}

// Partition GPR vs unified FP/SIMD moves (with transitive slot-closure so shared raw-slots stay together); without an
// FP/SIMD move no location can join that partition, so the closure is skipped.
func xaAirRaParcopyPartition(copies any) any {
	seeded := xaAirRaParcopySeed(copies, map[any]any{}, nil, nil)
	if (nth(1, seeded) == nil) {
		return []any{nth(2, seeded), nil}
	} else {
		return xaAirRaParcopyExpand(nth(2, seeded), nth(0, seeded), nth(1, seeded), nil, nil)
	}
}

// Counts how many pending parallel copies still read each source location to find safe overwrite targets.
func xaAirRaParcopySrcCounts(rem any, counts any) any {
	if (rem == nil) {
		return counts
	} else {
		s := alTail(alHead(rem))
		c0 := alGet(counts, s)
		c := func() any { if (c0 == nil) { return 0 }; return c0 }()
		return xaAirRaParcopySrcCounts(alTail(rem), alPut(counts, s, alWrap((c + 1))))
	}
}

// Finds a pending copy whose destination has zero remaining readers so it can be emitted without clobbering live inputs.
func xaAirRaParcopyFindReady(rem any, counts any, prevRev any) any {
	if (rem == nil) {
		return nil
	} else {
		p := alHead(rem)
		d := alHead(p)
		c0 := alGet(counts, d)
		c := func() any { if (c0 == nil) { return 0 }; return c0 }()
		if (c == 0) {
			return alCons(p, xaRevPrepend(prevRev, alTail(rem)))
		} else {
			return xaAirRaParcopyFindReady(alTail(rem), counts, alCons(p, prevRev))
		}
	}
}

// True when some pending copy of `rem` reads location `d`.
func xaAirRaParcopyReadP(rem any, d any) any {
	if (rem == nil) {
		return nil
	} else if alEqual(alTail(alHead(rem)), d) {
		return true
	} else {
		return xaAirRaParcopyReadP(alTail(rem), d)
	}
}

// xa-air-ra-parcopy-find-ready for a short pending list `all`: a copy is ready when no pending copy reads its
// destination (a zero source count), found by scanning instead of building the count map; same pick and order.
func xaAirRaParcopyFindReadyL(rem any, all any, prevRev any) any {
	if (rem == nil) {
		return nil
	} else {
		p := alHead(rem)
		if alTruthy(xaAirRaParcopyReadP(all, alHead(p))) {
			return xaAirRaParcopyFindReadyL(alTail(rem), all, alCons(p, prevRev))
		} else {
			return alCons(p, xaRevPrepend(prevRev, alTail(rem)))
		}
	}
}

// Picks a slot-targeted copy within a cycle so x86-64 can break memory cycles via `scratch-slot` instead of starving `r11`.
func xaAirRaParcopyFindSlotPair(rem any) any {
	if (rem == nil) {
		return nil
	} else if alTruthy(xaAirRaParcopySlotP(alHead(alHead(rem)))) {
		return alHead(rem)
	} else {
		return xaAirRaParcopyFindSlotPair(alTail(rem))
	}
}

// Redirects all pending copies reading `old-src` to read from the cycle-break temporary `new-src`.
func xaAirRaParcopyRewriteSrc(rem any, oldSrc any, newSrc any, acc any) any {
	if (rem == nil) {
		return reverse(acc)
	} else {
		p := alHead(rem)
		if alEqual(alTail(p), oldSrc) {
			return xaAirRaParcopyRewriteSrc(alTail(rem), oldSrc, newSrc, alCons(alCons(alHead(p), newSrc), acc))
		} else {
			return xaAirRaParcopyRewriteSrc(alTail(rem), oldSrc, newSrc, alCons(p, acc))
		}
	}
}

// Emit move lowering mem-to-mem via `mem-tmp` (never emitting mem-to-mem directly!)
func xaAirRaParcopyEmitMov(dst any, src any, memTmp any, acc any) any {
	if (alTruthy(xaAirRaParcopySlotP(dst)) && alTruthy(xaAirRaParcopySlotP(src))) {
		return alCons([]any{alSym("mov"), dst, memTmp}, alCons([]any{alSym("mov"), memTmp, src}, acc))
	} else {
		return alCons([]any{alSym("mov"), dst, src}, acc)
	}
}

// Sequentializes a register-class copy partition by emitting ready moves and breaking remaining cycles with bounded steps.
func xaAirRaParcopyLoop(rem any, cycleTmp any, memTmp any, slotCycleTmp any, steps any, maxSteps any, acc any) any {
	if (rem == nil) {
		return reverse(acc)
	} else if (steps >= maxSteps) {
		return []any{alSym("err"), "parcopy iteration cap exceeded"}
	} else {
		ready := func() any { if alTruthy(xaAirRaLenLeP(rem, 8)) { return xaAirRaParcopyFindReadyL(rem, rem, nil) }; return xaAirRaParcopyFindReady(rem, xaAirRaParcopySrcCounts(rem, map[any]any{}), nil) }()
		if (!(ready == nil)) {
			p := alHead(ready)
			nrem := alTail(ready)
			return xaAirRaParcopyLoop(
				nrem,
				cycleTmp,
				memTmp,
				slotCycleTmp,
				alWrap((steps + 1)),
				maxSteps,
				xaAirRaParcopyEmitMov(alHead(p), alTail(p), memTmp, acc),
			)
		} else {
			slotP := xaAirRaParcopyFindSlotPair(rem)
			useSlotBreak := ((!(slotP == nil)) && (!(slotCycleTmp == nil)))
			p0 := func() any { if alTruthy(useSlotBreak) { return slotP }; return alHead(rem) }()
			d0 := alHead(p0)
			ctmp := func() any { if alTruthy(useSlotBreak) { return slotCycleTmp }; return cycleTmp }()
			nrem := xaAirRaParcopyRewriteSrc(rem, d0, ctmp, nil)
			acc1 := xaAirRaParcopyEmitMov(ctmp, d0, memTmp, acc)
			return xaAirRaParcopyLoop(nrem, cycleTmp, memTmp, slotCycleTmp, alWrap((steps + 1)), maxSteps, acc1)
		}
	}
}

// Runs the parallel-copy scheduler on one non-empty class partition with a `4*(N+1)` step bound.
func xaAirRaParcopyRunPart(part any, cycleTmp any, memTmp any, slotCycleTmp any) any {
	if (part == nil) {
		return nil
	} else {
		return xaAirRaParcopyLoop(
			part,
			cycleTmp,
			memTmp,
			slotCycleTmp,
			0,
			alWrap((4 * alWrap((1 + xaListLen(part))))),
			nil,
		)
	}
}

// Top-level parallel-copy resolver validating inputs, partitioning GPR vs FP/SIMD copies, and emitting mem-to-mem-free moves.
func xaAirRaResolveParcopy(copies any, tmpReg any) any {
	verr := func() any { if alTruthy(xaAirRaLenLeP(copies, 8)) { return xaAirRaParcopyValidateL(copies, tmpReg, nil) }; return xaAirRaParcopyValidate(copies, tmpReg, map[any]any{}) }()
	if (!(verr == nil)) {
		return verr
	} else {
		filtered := xaAirRaParcopyFilterSelf(copies, nil)
		if (filtered == nil) {
			return nil
		} else if (alTail(filtered) == nil) {
			d := alHead(alHead(filtered))
			s := alTail(alHead(filtered))
			return reverse(
				xaAirRaParcopyEmitMov(
					d,
					s,
					func() any {
						if (!(alTruthy(xaAirRaParcopyFpSimdP(d)) || alTruthy(xaAirRaParcopyFpSimdP(s)))) {
							if alEqual(tmpReg, "x16") {
								return "x17"
							} else {
								return tmpReg
							}
						} else if (alTruthy(xaAirRaParcopySimdLocP(d)) || alTruthy(xaAirRaParcopySimdLocP(s))) {
							return []any{alSym("simd-tmp2")}
						} else {
							return []any{alSym("fp-tmp2")}
						}
					}(),
					nil,
				),
			)
		} else {
			parts := xaAirRaParcopyPartition(filtered)
			gprPart := nth(0, parts)
			fpSimdPart := nth(1, parts)
			isA64 := alEqual(tmpReg, "x16")
			gprMemTmp := func() any { if alTruthy(isA64) { return "x17" }; return tmpReg }()
			gprSlotTmp := func() any { if alTruthy(isA64) { return nil }; return []any{alSym("scratch-slot")} }()
			rGpr := xaAirRaParcopyRunPart(gprPart, tmpReg, gprMemTmp, gprSlotTmp)
			if (pairp(rGpr) && alEq(alHead(rGpr), alSym("err"))) {
				return rGpr
			} else {
				hasYmm := xaAirRaParcopyHasYmmP(fpSimdPart)
				hasSimd := xaAirRaParcopyHasSimdP(fpSimdPart)
				fpCycleTmp := func() any {
					if alTruthy(hasYmm) {
						return []any{alSym("ymm-tmp")}
					} else if alTruthy(hasSimd) {
						return []any{alSym("simd-tmp")}
					} else {
						return []any{alSym("fp-tmp")}
					}
				}()
				fpMemTmp := func() any { if alTruthy(hasSimd) { return []any{alSym("simd-tmp2")} }; return []any{alSym("fp-tmp2")} }()
				rFpSimd := xaAirRaParcopyRunPart(fpSimdPart, fpCycleTmp, fpMemTmp, nil)
				if (pairp(rFpSimd) && alEq(alHead(rFpSimd), alSym("err"))) {
					return rFpSimd
				} else {
					return xaAppendFast(rGpr, rFpSimd)
				}
			}
		}
	}
}

// Result record:
// (vec 'ra-result mode target-name loc-map loc-vec counted-p n-gc-slots
//      saved-roots saved-rawsave saved-fpsave raw-bytes total-frame-bytes
//      scrub-plan parcopies moves order ivinfo save-plan)
// Accessor for the allocator mode (`'full` or `'fast`) recorded in an `ra-result`.
func xaAirRaResMode(r any) any {
	return alVecRef(r, 1)
}

// Accessor for the target architecture name recorded in an `ra-result`.
func xaAirRaResTargetName(r any) any {
	return alVecRef(r, 2)
}

// Accessor for the vreg-ID-to-location map (physical register or stack slot) in an `ra-result`.
func xaAirRaResLocMap(r any) any {
	return alVecRef(r, 3)
}

// Accessor for the dense vreg-index-ordered location vector in an `ra-result`.
func xaAirRaResLocVec(r any) any {
	return alVecRef(r, 4)
}

// Accessor for whether the function requires a GC-counted root frame.
func xaAirRaResCountedP(r any) any {
	return alVecRef(r, 5)
}

// Accessor for the total number of GC root slots (saved roots plus GC spills and alignment padding).
func xaAirRaResNGcSlots(r any) any {
	return alVecRef(r, 6)
}

// Accessor for callee-saved root registers (paired with GC slot indices when counted, bare names otherwise).
func xaAirRaResSavedRoots(r any) any {
	return alVecRef(r, 7)
}

// Accessor for callee-saved raw GPRs that must be preserved in the raw frame area.
func xaAirRaResSavedRawsave(r any) any {
	return alVecRef(r, 8)
}

// Accessor for callee-saved FP registers that must be preserved in the raw frame area.
func xaAirRaResSavedFpsave(r any) any {
	return alVecRef(r, 9)
}

// Accessor for the aligned byte size of the non-GC raw spill and callee-save frame area.
func xaAirRaResRawBytes(r any) any {
	return alVecRef(r, 10)
}

// Accessor for the aligned total stack frame size (GC header + GC slots + raw area).
func xaAirRaResTotalFrameBytes(r any) any {
	return alVecRef(r, 11)
}

// Accessor for the per-`h.arena.exit` list of dead root locations to zero before releasing an arena.
func xaAirRaResScrubPlan(r any) any {
	return alVecRef(r, 12)
}

// Accessor for the resolved per-edge sequentialized move lists for all CFG block arguments.
func xaAirRaResParcopies(r any) any {
	return alVecRef(r, 13)
}

// Accessor for pre/post-instruction constraint fixup, reload, spill, and tied-copy move records.
func xaAirRaResMoves(r any) any {
	return alVecRef(r, 14)
}

// Accessor for the RPO block order used to linearize and allocate the function.
func xaAirRaResOrder(r any) any {
	return alVecRef(r, 15)
}

// Accessor for the `ra-ivinfo` interval and instruction metadata bundle.
func xaAirRaResIvinfo(r any) any {
	return alVecRef(r, 16)
}

// Accessor for the cold-safepoint save plan `((pos (reg save-loc rk) ...) ...)` (ascending positions; nil if none).
func xaAirRaResSavePlan(r any) any {
	if (alLen(r) > 17) {
		return alVecRef(r, 17)
	} else {
		return nil
	}
}

// Returns true if a location is a GC-traced stack slot `(gc-slot idx)`.
func xaAirRaGcSlotP(loc any) any {
	return (pairp(loc) && alEq(alHead(loc), alSym("gc-slot")))
}

// Returns true if a location is an untraced raw stack slot `(raw-slot idx)`.
func xaAirRaRawSlotP(loc any) any {
	return (pairp(loc) && alEq(alHead(loc), alSym("raw-slot")))
}

// Returns true if a location is either a GC stack slot or a raw stack slot.
func xaAirRaAnySlotP(loc any) any {
	return alOr(xaAirRaGcSlotP(loc), func() any { return xaAirRaRawSlotP(loc) })
}

// Flag-liveness checks:
// pre-inst moves (reload, fixup-in, tied-copy) at ipos: fstart < ipos <= fend
// post-inst moves (spill, fixup-out) at dpos: fstart < dpos < fend
func xaAirRaInFlagPreP(pos any, flagRanges any) any {
	if (flagRanges == nil) {
		return nil
	} else if alTruthy(func() any {
		fr := alHead(flagRanges)
		return ((alHead(fr) < pos) && (pos <= alTail(fr)))
	}()) {
		return true
	} else {
		return xaAirRaInFlagPreP(pos, alTail(flagRanges))
	}
}

// Checks via linear scan whether a post-instruction move at `pos` lies strictly inside any live condition-flag range.
func xaAirRaInFlagPostP(pos any, flagRanges any) any {
	if (flagRanges == nil) {
		return nil
	} else if alTruthy(func() any {
		fr := alHead(flagRanges)
		return ((alHead(fr) < pos) && (pos < alTail(fr)))
	}()) {
		return true
	} else {
		return xaAirRaInFlagPostP(pos, alTail(flagRanges))
	}
}

// Advances a sorted flag-range cursor past ranges that ended strictly before `pos` for amortized-O(1) queries.
func xaAirRaAdvanceFr(pos any, frs any) any {
	if (pairp(frs) && (alTail(alHead(frs)) < pos)) {
		return xaAirRaAdvanceFr(pos, alTail(frs))
	} else {
		return frs
	}
}

// Fast sorted-cursor flag-liveness test (`fstart < pos <= fend`) for pre-instruction moves.
func xaAirRaInFlagPreSortedP(pos any, frs any) any {
	if (frs == nil) {
		return nil
	} else {
		fr := alHead(frs)
		if (alHead(fr) >= pos) {
			return nil
		} else if (pos <= alTail(fr)) {
			return true
		} else {
			return xaAirRaInFlagPreSortedP(pos, alTail(frs))
		}
	}
}

// Fast sorted-cursor flag-liveness test (`fstart < pos < fend`) for post-instruction moves.
func xaAirRaInFlagPostSortedP(pos any, frs any) any {
	if (frs == nil) {
		return nil
	} else {
		fr := alHead(frs)
		if (alHead(fr) >= pos) {
			return nil
		} else if (pos < alTail(fr)) {
			return true
		} else {
			return xaAirRaInFlagPostSortedP(pos, alTail(frs))
		}
	}
}

// Build compact clobber structure: (vec target call-sp-vec explicit-clob-map)
// Calls and default safepoints (safepoints without explicit clobbers) share one sorted vector
// for all scratch+fp regs instead of duplicating & sorting 24+ times per function.
func xaAirRaClobAddRegs(regs any, pos any, cmap any) any {
	if (regs == nil) {
		return cmap
	} else {
		r := alHead(regs)
		cur := alGet(cmap, r)
		return xaAirRaClobAddRegs(alTail(regs), pos, alPut(cmap, r, alCons(pos, cur)))
	}
}

// Records instruction-specific clobber lists and tracks which positions supplied explicit clobbers.
func xaAirRaClobAddExplicit(clobList any, tgtAll any, allPtr any, allPos any, cmap any, posM any) any {
	if (clobList == nil) {
		return []any{cmap, posM, reverse(allPos)}
	} else {
		it := alHead(clobList)
		pos := alHead(it)
		regs := alTail(it)
		if ((!(allPtr == nil)) && alEq(regs, allPtr)) {
			return xaAirRaClobAddExplicit(
				alTail(clobList),
				tgtAll,
				allPtr,
				alCons(pos, allPos),
				cmap,
				alPut(posM, pos, true),
			)
		} else if alEqual(regs, tgtAll) {
			return xaAirRaClobAddExplicit(
				alTail(clobList),
				tgtAll,
				regs,
				alCons(pos, allPos),
				cmap,
				alPut(posM, pos, true),
			)
		} else {
			return xaAirRaClobAddExplicit(
				alTail(clobList),
				tgtAll,
				allPtr,
				allPos,
				xaAirRaClobAddRegs(regs, pos, cmap),
				alPut(posM, pos, true),
			)
		}
	}
}

// Applies default caller-saved clobbers at safepoints that did not declare an explicit clobber list.
func xaAirRaClobFilterSps(sps any, explicitPosM any, acc any) any {
	if (sps == nil) {
		return reverse(acc)
	} else {
		p := alHead(sps)
		if alHas(explicitPosM, p) {
			return xaAirRaClobFilterSps(alTail(sps), explicitPosM, acc)
		} else {
			return xaAirRaClobFilterSps(alTail(sps), explicitPosM, alCons(p, acc))
		}
	}
}

// Checks whether an integer list is already strictly ascending after `prev`.
func xaAirRaStrictAscLoop(xs any, prev any) any {
	if (xs == nil) {
		return true
	} else if (alHead(xs) <= prev) {
		return nil
	} else {
		return xaAirRaStrictAscLoop(alTail(xs), alHead(xs))
	}
}

// Normalizes an integer list into a strictly ascending sorted set, returning it unchanged when already canonical.
func xaAirRaEnsureIset(xs any) any {
	if (xs == nil) {
		return nil
	} else if (alTail(xs) == nil) {
		return xs
	} else if alTruthy(xaAirRaStrictAscLoop(alTail(xs), alHead(xs))) {
		return xs
	} else {
		return xaAirRaIsetFromList(xs)
	}
}

// Sorts, deduplicates, and converts each register's clobber positions into a binary-searchable vector.
func xaAirRaClobFinalizeRegs(regs any, cmap any, out any) any {
	if (regs == nil) {
		return out
	} else {
		r := alHead(regs)
		h := alGet(cmap, r)
		if (h == nil) {
			return xaAirRaClobFinalizeRegs(alTail(regs), cmap, out)
		} else {
			sorted := xaAirRaIsetFromList(h)
			return xaAirRaClobFinalizeRegs(alTail(regs), cmap, alPut(out, r, xaAirListToVec(sorted)))
		}
	}
}

// Builds the per-physical-register sorted clobber position table from calls, safepoints, and explicit clobbers.
func xaAirRaBuildClobMap(target any, safepoints any, calls any, clobList any) any {
	hasExp := (!(clobList == nil))
	tgtAll := xaAirRaTgtAllCaller(target)
	er := func() any { if alTruthy(hasExp) { return xaAirRaClobAddExplicit(clobList, tgtAll, nil, nil, map[any]any{}, map[any]any{}) }; return []any{map[any]any{}, map[any]any{}, nil} }()
	expRaw := nth(0, er)
	expPosM := nth(1, er)
	allPos := nth(2, er)
	defSps := func() any { if alTruthy(hasExp) { return xaAirRaClobFilterSps(safepoints, expPosM, nil) }; return safepoints }()
	csp0 := xaAirRaIsetUnion(xaAirRaEnsureIset(calls), xaAirRaEnsureIset(defSps))
	cspList := func() any { if (allPos == nil) { return csp0 }; return xaAirRaIsetUnion(csp0, xaAirRaEnsureIset(allPos)) }()
	cspVec := func() any { if (cspList == nil) { return nil }; return xaAirListToVec(cspList) }()
	expOut := func() any { if (alLen(expRaw) == 0) { return map[any]any{} }; return xaAirRaClobFinalizeRegs(mapKeys(expRaw), expRaw, map[any]any{}) }()
	return []any{target, cspVec, expOut}
}

// Groups soft fixed-operand uses `(reg pos . vid)` (latest first) into `reg -> ((pos . vid) ...)` lists in ascending
// position order.
func xaAirRaSoftGroup(evs any, m any) any {
	if (evs == nil) {
		return m
	} else {
		ev := alHead(evs)
		r := alHead(ev)
		return xaAirRaSoftGroup(alTail(evs), alPut(m, r, alCons(alTail(ev), alGet(m, r))))
	}
}

// Extends a clobber structure with the soft fixed-operand map built from the interval walk's soft uses `soft-l`
// (element 3; unchanged when there is none).
func xaAirRaClobMapWithSoft(clobMap any, softL any) any {
	if (softL == nil) {
		return clobMap
	} else {
		return []any{
			alVecRef(clobMap, 0),
			alVecRef(clobMap, 1),
			alVecRef(clobMap, 2),
			xaAirRaSoftGroup(softL, map[any]any{}),
		}
	}
}

// Tests via binary search whether physical register `preg` is clobbered strictly inside live interval `(s, e)`.
func xaAirRaRegClobberedP(preg any, s any, e any, clobMap any) any {
	if (s < 0) {
		return nil
	} else {
		tgt := alVecRef(clobMap, 0)
		cspV := alVecRef(clobMap, 1)
		expM := alVecRef(clobMap, 2)
		if ((!(cspV == nil)) &&
			(alTruthy(xaAirRaTgtIsScratchP(tgt, preg)) || alTruthy(xaAirRaTgtIsFpP(tgt, preg))) &&
			alTruthy(xaAirRaVecAnyBetweenP(cspV, s, e))) {
			return true
		} else if (alLen(expM) == 0) {
			return nil
		} else {
			v := alGet(expM, preg)
			if (v == nil) {
				return nil
			} else {
				return xaAirRaVecAnyBetweenP(v, s, e)
			}
		}
	}
}

// Walks crossed positions `ps`: a call or default safepoint (in `csp-v`) clobbers every scratch/FP register (`all-p`),
// an explicit clobber list only the registers indexed in `ev`.
func xaAirRaRegClobberedAtLoop(ps any, allP any, cspV any, ev any) any {
	if (ps == nil) {
		return nil
	} else if (alTruthy(allP) && alTruthy(xaAirRaVecHasP(cspV, alHead(ps)))) {
		return true
	} else if ((!(ev == nil)) && alTruthy(xaAirRaVecHasP(ev, alHead(ps)))) {
		return true
	} else {
		return xaAirRaRegClobberedAtLoop(alTail(ps), allP, cspV, ev)
	}
}

// True when physical register `preg` is clobbered at any of the positions in `ps`.
func xaAirRaRegClobberedAtP(preg any, ps any, clobMap any) any {
	if (ps == nil) {
		return nil
	} else {
		tgt := alVecRef(clobMap, 0)
		cspV := alVecRef(clobMap, 1)
		expM := alVecRef(clobMap, 2)
		allP := alAnd(
			(!(cspV == nil)),
			func() any {
				return alOr(xaAirRaTgtIsScratchP(tgt, preg), func() any { return xaAirRaTgtIsFpP(tgt, preg) })
			},
		)
		return xaAirRaRegClobberedAtLoop(
			ps,
			allP,
			cspV,
			func() any { if (alLen(expM) == 0) { return nil }; return alGet(expM, preg) }(),
		)
	}
}

// True when `preg` is clobbered by an instruction interval `iv` is live across: its hole-aware crossed positions when
// known, else any clobber strictly inside its linear span.
func xaAirRaIvClobberedP(preg any, iv any, clobMap any) any {
	xp := xaAirRaIvXp(iv)
	if alEq(xp, alSym("span")) {
		return xaAirRaRegClobberedP(preg, alVecRef(iv, 2), alVecRef(iv, 3), clobMap)
	} else {
		return xaAirRaRegClobberedAtP(preg, xp, clobMap)
	}
}

// True when two ascending closed range lists `((lo . hi) ...)` share a position.
func xaAirRaRangesMeetP(a any, b any) any {
	if ((a == nil) || (b == nil)) {
		return nil
	} else if (alTail(alHead(a)) < alHead(alHead(b))) {
		return xaAirRaRangesMeetP(alTail(a), b)
	} else if (alTail(alHead(b)) < alHead(alHead(a))) {
		return xaAirRaRangesMeetP(a, alTail(b))
	} else {
		return true
	}
}

// True when ascending range list `a` intersects single closed range `[lo, hi]`.
func xaAirRaRangesMeet1P(a any, lo any, hi any) any {
	if (a == nil) {
		return nil
	} else if (alTail(alHead(a)) < lo) {
		return xaAirRaRangesMeet1P(alTail(a), lo, hi)
	} else if (alHead(alHead(a)) <= hi) {
		return true
	} else {
		return nil
	}
}

// Fast-path occupancy fit check for a single closed range `[lo, hi]`.
func xaAirRaLxFits1P(occ any, lo any, hi any) any {
	if (occ == nil) {
		return true
	} else {
		e0 := alHead(occ)
		oend := alHead(e0)
		if (oend < lo) {
			return xaAirRaLxFits1P(alTail(occ), lo, hi)
		} else {
			ors := alHead(alTail(e0))
			if (alTail(ors) == nil) {
				if (alHead(alHead(ors)) <= hi) {
					return nil
				} else {
					return xaAirRaLxFits1P(alTail(occ), lo, hi)
				}
			} else if alTruthy(xaAirRaRangesMeet1P(ors, lo, hi)) {
				return nil
			} else {
				return xaAirRaLxFits1P(alTail(occ), lo, hi)
			}
		}
	}
}

// True when no unexpired occupant in `occ` has a live range meeting the ranges `rs` of an interval starting at `s`.
func xaAirRaLxFitsP(occ any, rs any, s any) any {
	if (occ == nil) {
		return true
	} else if (pairp(rs) && (alTail(rs) == nil)) {
		return xaAirRaLxFits1P(occ, alHead(alHead(rs)), alTail(alHead(rs)))
	} else if ((alHead(alHead(occ)) >= s) && alTruthy(xaAirRaRangesMeetP(alHead(alTail(alHead(occ))), rs))) {
		return nil
	} else {
		return xaAirRaLxFitsP(alTail(occ), rs, s)
	}
}

// True when every unexpired occupant of `occ` whose ranges meet `rs` belongs to copy class `cls` (it holds the same bits).
func xaAirRaLxFitsClassP(occ any, rs any, s any, cls any) any {
	if (occ == nil) {
		return true
	} else if ((alHead(alHead(occ)) >= s) &&
		(!(xaAirRaIvClass(alTail(alTail(alHead(occ)))) == cls)) &&
		alTruthy(xaAirRaRangesMeetP(alHead(alTail(alHead(occ))), rs))) {
		return nil
	} else {
		return xaAirRaLxFitsClassP(alTail(occ), rs, s, cls)
	}
}

// True when pure copy `iv` may take its source's register (occupancy `occ`): it is live across no call, safepoint or
// clobber (so no save plan or scrub ever sees two co-located copies) and conflicts only with members of its copy class.
func xaAirRaLxCopyFitsP(occ any, iv any, rs any, s any) any {
	r := xaAirRaIvCroot(iv)
	return alAnd(
		(!(r == nil)),
		func() any {
			return alAnd(
				(!alTruthy(xaAirRaIvCrossesAnyP(iv))),
				func() any {
					return xaAirRaLxFitsClassP(occ, rs, s, r)
				},
			)
		},
	)
}

// Unexpired occupants (span end at or after `s`) of an occupancy list (reversed).
func xaAirRaOccLive(occ any, s any, acc any) any {
	if (occ == nil) {
		return acc
	} else if (alHead(alHead(occ)) < s) {
		return xaAirRaOccLive(alTail(occ), s, acc)
	} else if ((acc == nil) && (alTail(occ) == nil)) {
		return occ
	} else {
		return xaAirRaOccLive(alTail(occ), s, alCons(alHead(occ), acc))
	}
}

// Returns nil for no conflict, the only conflicting occupancy record, or 'many. Eviction can never
// take a second conflicting occupant, so stop there instead of materializing and traversing a list.
// local
func xaAirRaLxConflict(occ any, rs any, s any, first any) any {
	if (occ == nil) {
		return first
	} else if ((alHead(alHead(occ)) >= s) && alTruthy(xaAirRaRangesMeetP(alHead(alTail(alHead(occ))), rs))) {
		if (first == nil) {
			return xaAirRaLxConflict(alTail(occ), rs, s, alHead(occ))
		} else {
			return alSym("many")
		}
	} else {
		return xaAirRaLxConflict(alTail(occ), rs, s, first)
	}
}

// Occupancy list without the entry `ent` (identity), reversed.
func xaAirRaOccDrop(occ any, ent any, acc any) any {
	if (occ == nil) {
		return acc
	} else if alEq(alHead(occ), ent) {
		return xaAirRaOccDrop(alTail(occ), ent, acc)
	} else {
		return xaAirRaOccDrop(alTail(occ), ent, alCons(alHead(occ), acc))
	}
}

// True when an ascending `(pos . vid)` list holds a position strictly inside a range of `rs` that belongs to another vreg.
func xaAirRaSoftHitP(ps any, vid any, rs any) any {
	if ((ps == nil) || (rs == nil)) {
		return nil
	} else if (alTail(alHead(rs)) <= alHead(alHead(ps))) {
		return xaAirRaSoftHitP(ps, vid, alTail(rs))
	} else if (alHead(alHead(rs)) >= alHead(alHead(ps))) {
		return xaAirRaSoftHitP(alTail(ps), vid, rs)
	} else if (alTail(alHead(ps)) == vid) {
		return xaAirRaSoftHitP(alTail(ps), vid, rs)
	} else {
		return true
	}
}

// First register of index list `cands` that interval `vid` (ranges `rs`, start `s`, clobber mask `cm`) fits in and is
// unclobbered at, skipping soft fixed-operand clobbers (a variable shift count in rcx: the backend saves and restores
// that register around the instruction) when `softv` (index -> ascending `(pos . vid)` list) is given; -1 if none.
func xaAirRaLxFreePass(cands any, active any, rs any, s any, cm any, softv any, vid any) any {
	if (cands == nil) {
		return -1
	} else {
		i := alHead(cands)
		if (((cm & alWrap(alShl(1, i))) == 0) &&
			alTruthy(func() any {
				occ := alVecRef(active, i)
				return alOr((occ == nil), func() any { return xaAirRaLxFitsP(occ, rs, s) })
			}()) &&
			((softv == nil) ||
				alTruthy(func() any {
					ps := alVecRef(softv, i)
					return ((ps == nil) || (!(alTruthy(xaAirRaSoftHitP(ps, vid, rs)))))
				}()))) {
			return i
		} else {
			return xaAirRaLxFreePass(alTail(cands), active, rs, s, cm, softv, vid)
		}
	}
}

// Free candidate register index for an interval, preferring one without soft fixed-operand clobbers; -1 if none.
func xaAirRaLxPickFree(cands any, active any, rs any, s any, cm any, softv any, vid any) any {
	if (softv == nil) {
		return xaAirRaLxFreePass(cands, active, rs, s, cm, nil, vid)
	} else {
		i := xaAirRaLxFreePass(cands, active, rs, s, cm, softv, vid)
		if (i < 0) {
			return xaAirRaLxFreePass(cands, active, rs, s, cm, nil, vid)
		} else {
			return i
		}
	}
}

// Moves stack slots whose active intervals ended strictly before `s` from the active min-heap to the free-slot heap.
func xaAirRaExpireSlots(actHeap any, freeHeap any, s any) any {
	if ((actHeap == nil) || (xaAirRaHeapMinKey(actHeap) >= s)) {
		return alCons(actHeap, freeHeap)
	} else {
		slot := xaAirRaHeapMinVal(actHeap)
		return xaAirRaExpireSlots(xaAirRaHeapPop(actHeap), xaAirRaHeapPush(freeHeap, slot, slot), s)
	}
}

// Allocates the lowest-indexed recycled stack slot available at `s`, or allocates a fresh slot index.
func xaAirRaAllocSlot(actHeap any, freeHeap any, nextIdx any, s any, e any) any {
	exp := xaAirRaExpireSlots(actHeap, freeHeap, s)
	act1 := alHead(exp)
	free1 := alTail(exp)
	if (!(free1 == nil)) {
		slot := xaAirRaHeapMinVal(free1)
		free2 := xaAirRaHeapPop(free1)
		act2 := xaAirRaHeapPush(act1, e, slot)
		return []any{slot, act2, free2, nextIdx}
	} else {
		act2 := xaAirRaHeapPush(act1, e, nextIdx)
		return []any{nextIdx, act2, free1, alWrap((nextIdx + 1))}
	}
}

// Linear scan records register locations immediately and queues spills for a separate, start-ordered slot pass.
// An eviction spills the occupant's whole interval, including its history before the current scan position.
// State: `(vec loc-map active spills wst used)`; only a weighted eviction materializes the lazy spill weights.
func xaAirRaLsSpillIv(iv any, st any) any {
	return []any{
		alVecRef(st, 0),
		alVecRef(st, 1),
		alCons(iv, alVecRef(st, 2)),
		alVecRef(st, 3),
		alVecRef(st, 4),
	}
}

// Assigns a register to `iv`, spilling the one non-fixed interfering occupant when necessary.
func xaAirRaLxEvictAndTake(iv any, rs any, i any, nm any, st any) any {
	s := alVecRef(iv, 2)
	occ := alVecRef(alVecRef(st, 1), i)
	ent := xaAirRaLxConflict(occ, rs, s, nil)
	if (ent == nil) {
		return xaAirRaLxAssign(iv, rs, i, nm, st)
	} else if alEq(ent, alSym("many")) {
		return nil
	} else {
		other := alTail(alTail(ent))
		if (!(alVecRef(other, 6) == nil)) {
			return nil
		} else {
			active := alPut(alVecRef(st, 1), i, xaAirRaOccDrop(occ, ent, nil))
			evicted := []any{
				alDel(alVecRef(st, 0), alVecRef(other, 0)),
				active,
				alVecRef(st, 2),
				alVecRef(st, 3),
				alVecRef(st, 4),
			}
			return xaAirRaLsSpillIv(other, xaAirRaLxAssign(iv, rs, i, nm, evicted))
		}
	}
}

// Pack spill homes by closed intervals, never reusing a slot at a touching boundary. Keep traced and raw homes separate.
// Doing this after all evictions gives every spill the same reuse opportunities, regardless of discovery order.
func xaAirRaPackSpillSlots(ivs any, allowGcP any, locs any, ga any, gf any, gn any, ra any, rf any, rn any, sizes any) any {
	if (ivs == nil) {
		return []any{locs, gn, rn, sizes}
	} else {
		iv := alHead(ivs)
		vid := alVecRef(iv, 0)
		rk := xaAirRaRepKind(alVecRef(iv, 1))
		s := alVecRef(iv, 2)
		e := alVecRef(iv, 3)
		if (alTruthy(allowGcP) && alEq(rk, alSym("val"))) {
			a := xaAirRaAllocSlot(ga, gf, gn, s, e)
			return xaAirRaPackSpillSlots(
				alTail(ivs),
				allowGcP,
				alPut(locs, vid, []any{alSym("gc-slot"), alHead(a)}),
				nth(1, a),
				nth(2, a),
				nth(3, a),
				ra,
				rf,
				rn,
				sizes,
			)
		} else {
			a := xaAirRaAllocSlot(ra, rf, rn, s, e)
			slot := alHead(a)
			return xaAirRaPackSpillSlots(
				alTail(ivs),
				allowGcP,
				alPut(locs, vid, []any{alSym("raw-slot"), slot}),
				ga,
				gf,
				gn,
				nth(1, a),
				nth(2, a),
				nth(3, a),
				func() any { if alEq(rk, alSym("simd")) { return alPut(sizes, slot, 16) }; return sizes }(),
			)
		}
	}
}

// Build the final spill map only after register choices are fixed; keep the no-spill path allocation-free.
func xaAirRaLxSpillHomes(st any, allowGcP any) any {
	spills := alVecRef(st, 2)
	locs := alVecRef(st, 0)
	if (spills == nil) {
		return []any{locs, 0, 0, map[any]any{}}
	} else {
		return xaAirRaPackSpillSlots(
			xaAirRaSort(spills, alSym("iv-start")),
			allowGcP,
			locs,
			nil,
			nil,
			0,
			nil,
			nil,
			0,
			map[any]any{},
		)
	}
}

// Builds a map from block ID to RPO position index for back-edge detection.
func xaAirRaOrdPosLoop(ord any, idx any, m any) any {
	if (ord == nil) {
		return m
	} else {
		return xaAirRaOrdPosLoop(alTail(ord), alWrap((idx + 1)), alPut(m, alHead(ord), idx))
	}
}

// Appends backward CFG edges `(hdr-pos . latch-pos)` and marks loop-header block IDs for one block's successors.
func xaAirRaBeSuccsLoop(succs any, srcPos any, ordPos any, beAcc any, hdrM any) any {
	if (succs == nil) {
		return alCons(beAcc, hdrM)
	} else {
		sbid := alHead(succs)
		spos := alGet(ordPos, sbid)
		if ((!(spos == nil)) && (spos <= srcPos)) {
			return xaAirRaBeSuccsLoop(
				alTail(succs),
				srcPos,
				ordPos,
				alCons(alCons(spos, srcPos), beAcc),
				alPut(hdrM, sbid, true),
			)
		} else {
			return xaAirRaBeSuccsLoop(alTail(succs), srcPos, ordPos, beAcc, hdrM)
		}
	}
}

// Collects all backward RPO index ranges `(lo . hi)` and loop-header block IDs across `order`.
func xaAirRaCollectBackedges(ord any, blks any, ordPos any, beAcc any, hdrM any) any {
	if (ord == nil) {
		return alCons(beAcc, hdrM)
	} else {
		bid := alHead(ord)
		blk := alVecRef(blks, bid)
		srcPos := alGet(ordPos, bid)
		sr := xaAirRaBeSuccsLoop(alVecRef(blk, 5), srcPos, ordPos, beAcc, hdrM)
		return xaAirRaCollectBackedges(alTail(ord), blks, ordPos, alHead(sr), alTail(sr))
	}
}

// Counts enclosing back-edge spans containing RPO index `pos` (clamped at depth 2).
func xaAirRaLoopDepth(pos any, backedges any, depth any) any {
	if ((backedges == nil) || (depth >= 2)) {
		return depth
	} else {
		be := alHead(backedges)
		if ((alHead(be) <= pos) && (pos <= alTail(be))) {
			return xaAirRaLoopDepth(pos, alTail(backedges), alWrap((depth + 1)))
		} else {
			return xaAirRaLoopDepth(pos, alTail(backedges), depth)
		}
	}
}

// Adds `delta` to `vid`'s accumulated spill weight in `wm`.
func xaAirRaWAdd(vid any, delta any, wm any) any {
	cur := alGet(wm, vid)
	return alPut(wm, vid, func() any { if (cur == nil) { return delta }; return alWrap((cur + delta)) }())
}

// Adds `delta` spill weight for every operand vreg in `opnds`.
func xaAirRaWOpnds(opnds any, delta any, wm any) any {
	if (opnds == nil) {
		return wm
	} else {
		return xaAirRaWOpnds(alTail(opnds), delta, xaAirRaWAdd(alVecRef(alHead(opnds), 1), delta, wm))
	}
}

// Adds `delta` spill weight for every vreg ID in `vids`.
func xaAirRaWVids(vids any, delta any, wm any) any {
	if (vids == nil) {
		return wm
	} else {
		return xaAirRaWVids(alTail(vids), delta, xaAirRaWAdd(alHead(vids), delta, wm))
	}
}

// Adds `delta` spill weight for source and destination vregs of edge-copy pairs.
func xaAirRaWEcPairs(pairs any, delta any, wm any) any {
	if (pairs == nil) {
		return wm
	} else {
		p := alHead(pairs)
		return xaAirRaWEcPairs(
			alTail(pairs),
			delta,
			xaAirRaWAdd(alHead(p), delta, xaAirRaWAdd(alTail(p), delta, wm)),
		)
	}
}

// Adds `delta` spill weight across all outgoing edge copies of a block.
func xaAirRaWEcs(ecs any, delta any, wm any) any {
	if (ecs == nil) {
		return wm
	} else {
		return xaAirRaWEcs(alTail(ecs), delta, xaAirRaWEcPairs(nth(1, alHead(ecs)), delta, wm))
	}
}

// Accumulates per-vreg spill weights across one block's MIR instructions.
func xaAirRaWInsts(minsts any, i any, n any, bw any, wm any) any {
	if (i >= n) {
		return wm
	} else {
		mi := alVecRef(minsts, i)
		__th_1 := wm
		__th_2 := xaAirRaWOpnds(alVecRef(mi, 1), bw, __th_1)
		__th_3 := xaAirRaWOpnds(alVecRef(mi, 2), bw, __th_2)
		return xaAirRaWInsts(minsts, alWrap((i + 1)), n, bw, __th_3)
	}
}

// Loop-depth weight of block `blk` at RPO index `pos`: 1 when cold, else 8 / 128 / 2048 at depth 0 / 1 / 2+.
func xaAirRaWBlkBw(blk any, pos any, backedges any) any {
	if alTruthy(alVecRef(blk, 2)) {
		return 1
	} else if (backedges == nil) {
		return 8
	} else {
		d := xaAirRaLoopDepth(pos, backedges, 0)
		if (d == 0) {
			return 8
		} else if (d == 1) {
			return 128
		} else {
			return 2048
		}
	}
}

// Accumulates loop-depth-weighted spill costs for all vregs across `order`.
func xaAirRaWBlks(ord any, blks any, ordPos any, backedges any, hdrM any, wm any) any {
	if (ord == nil) {
		return wm
	} else {
		bid := alHead(ord)
		blk := alVecRef(blks, bid)
		bw := xaAirRaWBlkBw(blk, alGet(ordPos, bid), backedges)
		params := alVecRef(blk, 3)
		wm0 := func() any { if (pairp(params) && alHas(hdrM, bid)) { return xaAirRaWVids(params, alWrap((2 * bw)), wm) }; return xaAirRaWVids(params, bw, wm) }()
		minsts := alVecRef(blk, 4)
		__th_1 := wm0
		__th_2 := xaAirRaWInsts(minsts, 0, alLen(minsts), bw, __th_1)
		__th_3 := xaAirRaWEcs(alVecRef(blk, 6), bw, __th_2)
		return xaAirRaWBlks(alTail(ord), blks, ordPos, backedges, hdrM, __th_3)
	}
}

// Dense twin of xa-air-ra-w-add on a unique vid-indexed weight vector, updated in place. A vid outside the vector
// names no vreg record (the length covers every vreg id), so it owns no interval and its weight is never read.
// local
// !unique: wm: !i64-vec, -> !i64-vec
func xaAirRaWvAdd(vid any, delta any, wm []int64) []int64 {
	if (numberp(vid) && (vid >= 0) && (vid < alLen(wm))) {
		return i64VecSet(wm, vid, alWrap((alVecRef(wm, vid) + delta)))
	} else {
		return wm
	}
}

// Dense twin of xa-air-ra-w-opnds (operand vids read in place, each added as xa-air-ra-wv-add does).
// local
// !unique: wm: !i64-vec, -> !i64-vec
func xaAirRaWvOpnds(opnds any, delta any, wm []int64) []int64 {
	if (opnds == nil) {
		return wm
	} else {
		vid := alVecRef(alHead(opnds), 1)
		if (numberp(vid) && (vid >= 0) && (vid < alLen(wm))) {
			return xaAirRaWvOpnds(alTail(opnds), delta, i64VecSet(wm, vid, alWrap((alVecRef(wm, vid) + delta))))
		} else {
			return xaAirRaWvOpnds(alTail(opnds), delta, wm)
		}
	}
}

// Dense twin of xa-air-ra-w-vids.
// local
// !unique: wm: !i64-vec, -> !i64-vec
func xaAirRaWvVids(vids any, delta any, wm []int64) []int64 {
	if (vids == nil) {
		return wm
	} else {
		return xaAirRaWvVids(alTail(vids), delta, xaAirRaWvAdd(alHead(vids), delta, wm))
	}
}

// Dense twin of xa-air-ra-w-ec-pairs.
// local
// !unique: wm: !i64-vec, -> !i64-vec
func xaAirRaWvEcPairs(pairs any, delta any, wm []int64) []int64 {
	if (pairs == nil) {
		return wm
	} else {
		p := alHead(pairs)
		return xaAirRaWvEcPairs(
			alTail(pairs),
			delta,
			xaAirRaWvAdd(alHead(p), delta, xaAirRaWvAdd(alTail(p), delta, wm)),
		)
	}
}

// Dense twin of xa-air-ra-w-ecs.
// local
// !unique: wm: !i64-vec, -> !i64-vec
func xaAirRaWvEcs(ecs any, delta any, wm []int64) []int64 {
	if (ecs == nil) {
		return wm
	} else {
		return xaAirRaWvEcs(alTail(ecs), delta, xaAirRaWvEcPairs(nth(1, alHead(ecs)), delta, wm))
	}
}

// Dense twin of xa-air-ra-w-insts (uses and defs of each MIR instruction).
// local
// !unique: wm: !i64-vec, -> !i64-vec
func xaAirRaWvInsts(minsts any, i any, n any, bw any, wm []int64) []int64 {
	if (i >= n) {
		return wm
	} else {
		mi := alVecRef(minsts, i)
		return xaAirRaWvInsts(
			minsts,
			alWrap((i + 1)),
			n,
			bw,
			xaAirRaWvOpnds(alVecRef(mi, 2), bw, xaAirRaWvOpnds(alVecRef(mi, 1), bw, wm)),
		)
	}
}

// Dense twin of xa-air-ra-w-blks: the same sums (accumulation order is irrelevant) without a map update per operand.
// local
// !unique: wm: !i64-vec, -> !i64-vec
func xaAirRaWvBlks(ord any, blks any, ordPos any, backedges any, hdrM any, wm []int64) []int64 {
	if (ord == nil) {
		return wm
	} else {
		bid := alHead(ord)
		blk := alVecRef(blks, bid)
		bw := xaAirRaWBlkBw(blk, alGet(ordPos, bid), backedges)
		params := alVecRef(blk, 3)
		minsts := alVecRef(blk, 4)
		return xaAirRaWvBlks(
			alTail(ord),
			blks,
			ordPos,
			backedges,
			hdrM,
			xaAirRaWvEcs(
				alVecRef(blk, 6),
				bw,
				xaAirRaWvInsts(
					minsts,
					0,
					alLen(minsts),
					bw,
					xaAirRaWvVids(
						params,
						func() any { if (pairp(params) && alHas(hdrM, bid)) { return alWrap((2 * bw)) }; return bw }(),
						wm,
					),
				),
			),
		)
	}
}

// Dense weight-vector length (one past the largest vreg id), or -1 when an id is not a non-negative fixnum or the ids
// are too sparse to index densely (the map-based weights then apply).
func xaAirRaWDenseLen(vregs any, i any, n any, hi any) any {
	if (i >= n) {
		if (hi > alWrap((alWrap((4 * n)) + 1024))) {
			return -1
		} else {
			return hi
		}
	} else {
		vid := alVecRef(alVecRef(vregs, i), 0)
		if (numberp(vid) && (vid >= 0)) {
			return xaAirRaWDenseLen(
				vregs,
				alWrap((i + 1)),
				n,
				func() any { if (vid >= hi) { return alWrap((vid + 1)) }; return hi }(),
			)
		} else {
			return -1
		}
	}
}

// Computes per-vreg loop-depth-weighted spill costs for multi-block linear-scan eviction: a dense vid-indexed vector
// when the vreg ids of `vregs` allow it (the normal case), else a map.
func xaAirRaComputeWeights(order any, blks any, vregs any) any {
	ordPos := xaAirRaOrdPosLoop(order, 0, map[any]any{})
	ber := xaAirRaCollectBackedges(order, blks, ordPos, nil, map[any]any{})
	n := func() any { if vecp(vregs) { return xaAirRaWDenseLen(vregs, 0, alLen(vregs), 0) }; return -1 }()
	if (n < 0) {
		return xaAirRaWBlks(order, blks, ordPos, alHead(ber), alTail(ber), map[any]any{})
	} else {
		return xaAirRaWvBlks(order, blks, ordPos, alHead(ber), alTail(ber), i64VecMake(n, 0))
	}
}

// Reads the accumulated spill weight for `vid` from a dense weight vector or map, defaulting to 0 when no weight
// table is active.
func xaAirRaIvWeight(vid any, weightM any) any {
	if (weightM == nil) {
		return 0
	} else if i64Vecp(weightM) {
		if (numberp(vid) && (vid >= 0) && (vid < alLen(weightM))) {
			return alVecRef(weightM, vid)
		} else {
			return 0
		}
	} else {
		w := alGet(weightM, vid)
		if (w == nil) {
			return 0
		} else {
			return w
		}
	}
}

// Computes the smoothed spill-density `weight * 1024 / (16 + max(0, e - s))` (with block weights
// 1/8/128/2048 for cold/depth0/depth1/depth2+) for linear-scan eviction decisions.
func xaAirRaIvDensity(iv any, weightM any) any {
	if (weightM == nil) {
		return 0
	} else {
		w := xaAirRaIvWeight(alVecRef(iv, 0), weightM)
		if (w <= 0) {
			return 0
		} else {
			s := alVecRef(iv, 2)
			e := alVecRef(iv, 3)
			span := func() any { if (e > s) { return alWrap((16 + alWrap((e - s)))) }; return 16 }()
			return alWrap(alDiv(alWrap((w * 1024)), span))
		}
	}
}

// Binds `iv` to register index `i` (name `nm`) in `loc-map` and adds it, with its live ranges `rs`, to the register's
// occupants (expired ones dropped; an unreferenced interval occupies nothing).
func xaAirRaLxAssign(iv any, rs any, i any, nm any, st any) any {
	s := alVecRef(iv, 2)
	active := alVecRef(st, 1)
	ar1 := func() any { if (s < 0) { return active }; return alPut(active, i, alCons(alCons(alVecRef(iv, 3), alCons(rs, iv)), xaAirRaOccLive(alVecRef(active, i), s, nil))) }()
	return []any{
		alPut(alVecRef(st, 0), alVecRef(iv, 0), nm),
		ar1,
		alVecRef(st, 2),
		alVecRef(st, 3),
		(alVecRef(st, 4) | alWrap(alShl(1, i))),
	}
}

// Density of the sole non-fixed conflict `ent` when spilling it is worthwhile, or -1 when
// `ent` is nil, 'many, fixed, or too valuable to evict.
func xaAirRaEvictOneW(ent any, e any, ivW any, weightM any) any {
	if ((!pairp(ent)) || (!(alVecRef(alTail(alTail(ent)), 6) == nil))) {
		return -1
	} else {
		oend := alHead(ent)
		ow := xaAirRaIvDensity(alTail(alTail(ent)), weightM)
		if (((oend > e) && (ow <= ivW)) || (alWrap((ow * 2)) < ivW)) {
			return ow
		} else {
			return -1
		}
	}
}

// Spill-density eviction heuristic: among unclobbered candidate registers where the interval conflicts with exactly one
// non-fixed occupant worth evicting (xa-air-ra-evict-one-w), the lowest occupant density (farthest end on ties); -1
// when none qualifies.
func xaAirRaLxFindEvict(cands any, active any, rs any, s any, cm any, e any, ivW any, weightM any, best any, bestW any, bestEnd any) any {
	if (cands == nil) {
		return best
	} else {
		i := alHead(cands)
		ent := func() any { if ((cm & alWrap(alShl(1, i))) == 0) { return xaAirRaLxConflict(alVecRef(active, i), rs, s, nil) }; return nil }()
		ow := xaAirRaEvictOneW(ent, e, ivW, weightM)
		if ((ow >= 0) && ((best < 0) || (ow < bestW) || ((ow == bestW) && (alHead(ent) > bestEnd)))) {
			return xaAirRaLxFindEvict(alTail(cands), active, rs, s, cm, e, ivW, weightM, i, ow, alHead(ent))
		} else {
			return xaAirRaLxFindEvict(alTail(cands), active, rs, s, cm, e, ivW, weightM, best, bestW, bestEnd)
		}
	}
}

// Spill weights of a linear-scan state, computed on first use from its lazy `(vec 'lazy order blks vregs)` marker
// (most functions never evict, so they never pay for the weights); nil when the state carries no weights.
func xaAirRaLxWeights(st any) any {
	w := alVecRef(st, 3)
	if vecp(w) {
		return xaAirRaComputeWeights(
			alVecRef(w, 1),
			alVecRef(w, 2),
			func() any { if (alLen(w) > 3) { return alVecRef(w, 3) }; return nil }(),
		)
	} else {
		return w
	}
}

// The state with its weight slot holding the materialized spill weight map.
func xaAirRaLxWithWeights(st any, wm any) any {
	if alEq(wm, alVecRef(st, 3)) {
		return st
	} else {
		return alPut(st, 3, wm)
	}
}

// Accessor for an interval's soft register preference (an entry parameter's incoming ABI register), or `nil`.
func xaAirRaIvPref(iv any) any {
	return alVecRef(iv, 10)
}

// Representation of vreg vid (vregs are indexed by their dense IDs), or nil when the vector disagrees.
func xaAirRaVidRep(vregs any, vid any) any {
	if (numberp(vid) && (vid >= 0) && (vid < alLen(vregs))) {
		vr := alVecRef(vregs, vid)
		if (alVecRef(vr, 0) == vid) {
			return alVecRef(vr, 2)
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Maps entry-block parameter vregs to their incoming registers: GPR-class params take the target's integer
// argument registers in order, FP/SIMD params the first 8 FP registers (the backends' entry ABI split).
// A parameter whose representation is unknown stops the mapping (no guesses past it).
func xaAirRaParamPrefs(params any, vregs any, target any, gidx any, fidx any, m any) any {
	if (params == nil) {
		return m
	} else {
		vid := alHead(params)
		rep := xaAirRaVidRep(vregs, vid)
		if (rep == nil) {
			return m
		} else {
			rk := xaAirRaRepKind(rep)
			fpP := (alEq(rk, alSym("fp")) || alEq(rk, alSym("simd")))
			args := xaAirRaTgtArgs(target)
			reg := func() any {
				if alTruthy(fpP) {
					if (fidx < 8) {
						return nth(fidx, xaAirRaTgtFp(target))
					} else {
						return nil
					}
				} else if (gidx < xaListLen(args)) {
					return nth(gidx, args)
				} else {
					return nil
				}
			}()
			return xaAirRaParamPrefs(
				alTail(params),
				vregs,
				target,
				func() any { if alTruthy(fpP) { return gidx }; return alWrap((gidx + 1)) }(),
				func() any { if alTruthy(fpP) { return alWrap((fidx + 1)) }; return fidx }(),
				func() any { if (reg == nil) { return m }; return alPut(m, vid, reg) }(),
			)
		}
	}
}

// Stores a soft register preference in slot 10 of the intervals in pref-m, copying only the list prefix
// up to the last annotated interval (left counts the preferences still to place).
func xaAirRaAddPrefs(ivs any, prefM any, left any, acc any) any {
	if ((ivs == nil) || (left <= 0)) {
		return xaRevPrepend(acc, ivs)
	} else {
		iv := alHead(ivs)
		p := alGet(prefM, alVecRef(iv, 0))
		if (p == nil) {
			return xaAirRaAddPrefs(alTail(ivs), prefM, left, alCons(iv, acc))
		} else {
			return xaAirRaAddPrefs(alTail(ivs), prefM, alWrap((left - 1)), alCons(alPut(iv, 10, p), acc))
		}
	}
}

// Attaches entry-parameter preferences so parameters stay in their incoming registers when those are free.
func xaAirRaPreferEntryParams(ivs any, mfn any, target any) any {
	blks := alVecRef(mfn, 3)
	params := func() any { if (alLen(blks) > 0) { return alVecRef(alVecRef(blks, 0), 3) }; return nil }()
	prefM := func() any { if (params == nil) { return nil }; return xaAirRaParamPrefs(params, alVecRef(mfn, 2), target, 0, 0, map[any]any{}) }()
	if ((prefM == nil) || (alLen(prefM) == 0)) {
		return ivs
	} else {
		return xaAirRaAddPrefs(ivs, prefM, alLen(prefM), nil)
	}
}

// Copy-coalescing register hint (index) for `iv`: among the registers of its edge-copy partners (the sources copied
// into this block parameter, then the parameters it is copied into) that `iv` fits in, the one held by the most
// partners (each partner sharing it turns one edge copy into a self-move; a source live only up to its block's end-1
// never meets the parameter's ranges); -1 when none qualifies.
func xaAirRaLxPartner(iv any, cmask any, active any, rs any, s any, cm any, locMap any, idxM any) any {
	ein := xaAirRaIvEin(iv)
	eout := xaAirRaIvEout(iv)
	if ((ein == nil) && (eout == nil)) {
		return -1
	} else {
		locs := func() any {
			if (eout == nil) {
				return xaAirRaLxPartnerIdxs(ein, locMap, idxM, nil)
			} else {
				return xaAirRaLxPartnerIdxs(
					eout,
					locMap,
					idxM,
					func() any { if (ein == nil) { return nil }; return xaAirRaLxPartnerIdxs(ein, locMap, idxM, nil) }(),
				)
			}
		}()
		if (locs == nil) {
			return -1
		} else {
			eligible := xaAirRaBmAndnot(cmask, cm)
			if (eligible == 0) {
				return -1
			} else if (alTail(locs) == nil) {
				i := alHead(locs)
				if ((!((eligible & alWrap(alShl(1, i))) == 0)) &&
					alTruthy(xaAirRaLxFitsP(alVecRef(active, i), rs, s))) {
					return i
				} else {
					return -1
				}
			} else {
				counts := func() any {
					if (nth(8, locs) == nil) {
						return locs
					} else {
						var a []int64 = i64VecMake(alLen(active), 0) // !unique
						return xaAirRaLxPartnerHist(locs, a)
					}
				}()
				return xaAirRaLxPartnerBest(reverse(locs), counts, eligible, active, rs, s, -1, 0)
			}
		}
	}
}

// Prepends the register indices of the partners `ps` held in registers to `acc`.
func xaAirRaLxPartnerIdxs(ps any, locMap any, idxM any, acc any) any {
	if (ps == nil) {
		return acc
	} else {
		l := alGet(locMap, alHead(ps))
		i := func() any { if stringp(l) { return alGet(idxM, l) }; return nil }()
		return xaAirRaLxPartnerIdxs(
			alTail(ps),
			locMap,
			idxM,
			func() any { if (i == nil) { return acc }; return alCons(i, acc) }(),
		)
	}
}

// Number of occurrences of register index `x` in a short partner list.
func xaAirRaLxCountEq(x any, xs any, k any) any {
	if (xs == nil) {
		return k
	} else if (x == alHead(xs)) {
		return xaAirRaLxCountEq(x, alTail(xs), alWrap((k + 1)))
	} else {
		return xaAirRaLxCountEq(x, alTail(xs), k)
	}
}

// Count a large fan-in once in a dense register-indexed histogram. The vector is unique while building it.
// local
// !unique: counts: !i64-vec, -> !i64-vec
func xaAirRaLxPartnerHist(ps any, counts []int64) []int64 {
	if (ps == nil) {
		return counts
	} else {
		i := alHead(ps)
		n := alVecRef(counts, i)
		return xaAirRaLxPartnerHist(alTail(ps), i64VecSet(counts, i, alWrap((n + 1))))
	}
}

// Visit only the first occurrence of each eligible register. A strict count comparison preserves
// the original edge order as the tie breaker, including when some candidate registers do not fit.
func xaAirRaLxPartnerBest(ps any, all any, eligible any, active any, rs any, s any, best any, bestK any) any {
	if ((ps == nil) || (eligible == 0)) {
		return best
	} else {
		i := alHead(ps)
		bit := alWrap(alShl(1, i))
		if ((eligible & bit) == 0) {
			return xaAirRaLxPartnerBest(alTail(ps), all, eligible, active, rs, s, best, bestK)
		} else {
			k := func() any { if pairp(all) { return xaAirRaLxCountEq(i, all, 0) }; return alVecRef(all, i) }()
			restMask := alWrap((eligible - bit))
			if ((k > bestK) && alTruthy(xaAirRaLxFitsP(alVecRef(active, i), rs, s))) {
				return xaAirRaLxPartnerBest(alTail(ps), all, restMask, active, rs, s, i, k)
			} else {
				return xaAirRaLxPartnerBest(alTail(ps), all, restMask, active, rs, s, best, bestK)
			}
		}
	}
}

// Linear-scan context `(vec target clob-map allow-gc-p allow-raw-root-p names idx-map pools pool-masks csp-v pos-mask
// caller-mask softv)`: the register numbering of `target`, the clobber structure's call/default-safepoint vector, its
// explicit clobbers as position -> register mask (nil when none, or when `masks-p`: every record carries its clobber
// mask) and its soft fixed-operand uses by register index (nil when none).
func xaAirRaLxContext(target any, clobMap any, allowGcP any, allowRawRootP any, masksP any) any {
	names := xaAirRaTgtRegNames(target)
	idxM := xaAirRaTgtRegIdxMap(target)
	expM := alVecRef(clobMap, 2)
	softM := func() any { if (alLen(clobMap) > 3) { return alVecRef(clobMap, 3) }; return nil }()
	return []any{
		target,
		clobMap,
		allowGcP,
		allowRawRootP,
		names,
		idxM,
		xaAirRaTgtIdxPoolsVec(target),
		xaAirRaTgtPoolMaskVec(target),
		alVecRef(clobMap, 1),
		func() any { if (alTruthy(masksP) || (alLen(expM) == 0)) { return nil }; return xaAirRaLxPosMasks(mapKeys(expM), expM, idxM, map[any]any{}) }(),
		xaAirRaTgtCallerMask(target),
		func() any { if ((softM == nil) || (alLen(softM) == 0)) { return nil }; return xaAirRaLxSoftVec(0, alLen(names), names, softM, nil) }(),
	}
}

// Adds the register bit of every numbered register in `regs` at each of its explicit clobber positions (`exp-m`:
// register -> ascending position vector) to the position -> register mask map `m`.
func xaAirRaLxPosMasks(regs any, expM any, idxM any, m any) any {
	if (regs == nil) {
		return m
	} else {
		i := alGet(idxM, alHead(regs))
		return xaAirRaLxPosMasks(
			alTail(regs),
			expM,
			idxM,
			func() any { if (i == nil) { return m }; return xaAirRaLxPosMasksV(alGet(expM, alHead(regs)), 0, alWrap(alShl(1, i)), m) }(),
		)
	}
}

// Adds register bit `bit` at every position of vector `v` from index `k`.
func xaAirRaLxPosMasksV(v any, k any, bit any, m any) any {
	if (k >= alLen(v)) {
		return m
	} else {
		p := alVecRef(v, k)
		c := alGet(m, p)
		return xaAirRaLxPosMasksV(
			v,
			alWrap((k + 1)),
			bit,
			alPut(m, p, func() any { if (c == nil) { return bit }; return (c | bit) }()),
		)
	}
}

// Vector of the soft fixed-operand `(pos . vid)` lists by register index (registers `names[i..n)`).
func xaAirRaLxSoftVec(i any, n any, names any, softM any, acc any) any {
	if (i >= n) {
		return xaAirListToVec(reverse(acc))
	} else {
		return xaAirRaLxSoftVec(
			alWrap((i + 1)),
			n,
			names,
			softM,
			alCons(alGet(softM, alVecRef(names, i)), acc),
		)
	}
}

// Fixnum mask of the registers clobbered where `iv` is live across an instruction: its hole-aware crossed positions
// against the calls and default safepoints (every caller-saved register) and the explicit per-position clobbers; a
// span-only record (xp = `span`) falls back to the per-register span test.
func xaAirRaLxClobMask(iv any, cx any) any {
	xp := xaAirRaIvXp(iv)
	if (alLen(iv) > 16) {
		return alVecRef(iv, 16)
	} else if (xp == nil) {
		return 0
	} else if alEq(xp, alSym("span")) {
		return xaAirRaLxSpanMask(iv, alVecRef(cx, 1), alVecRef(cx, 4), 0, 0)
	} else {
		return xaAirRaLxXpMask(xp, alVecRef(cx, 8), alVecRef(cx, 9), alVecRef(cx, 10), 0)
	}
}

// Clobber mask over ascending crossed positions `xp` (`csp-v`: call/default-safepoint positions clobbering the caller
// mask `caller`; `pos-mask`: explicit clobbers by position, or nil).
func xaAirRaLxXpMask(xp any, cspV any, posMask any, caller any, acc any) any {
	if (xp == nil) {
		return acc
	} else {
		p := alHead(xp)
		a1 := func() any { if alTruthy(xaAirRaVecHasP(cspV, p)) { return (acc | caller) }; return acc }()
		pm := func() any { if (posMask == nil) { return nil }; return alGet(posMask, p) }()
		return xaAirRaLxXpMask(
			alTail(xp),
			cspV,
			posMask,
			caller,
			func() any { if (pm == nil) { return a1 }; return (a1 | pm) }(),
		)
	}
}

// Span-only clobber mask: bit i is set when xa-air-ra-reg-clobbered-p holds for register `names[i]` over the span.
func xaAirRaLxSpanMask(iv any, clobMap any, names any, i any, acc any) any {
	if (i >= alLen(names)) {
		return acc
	} else {
		return xaAirRaLxSpanMask(
			iv,
			clobMap,
			names,
			alWrap((i + 1)),
			func() any { if alTruthy(xaAirRaRegClobberedP(alVecRef(names, i), alVecRef(iv, 2), alVecRef(iv, 3), clobMap)) { return (acc | alWrap(alShl(1, i))) }; return acc }(),
		)
	}
}

// Candidate pool number of an interval (nil: spill), indexing the target's pool vectors: 0 val crossing, 1 val, 2/3
// raw crossing (without/with the root registers), 4/5 raw (without/with the root registers), 6 fp crossing, 7 fp,
// 8 simd; must-spill intervals and SIMD values crossing a call or safepoint get none. Raw values crossing a call or
// safepoint never use scratch or fp; `allow-raw-root-p` (no safepoints, no staging) unlocks the root registers.
func xaAirRaLxCandCode(iv any, allowRawRootP any) any {
	if alTruthy(alVecRef(iv, 9)) {
		return nil
	} else {
		rk := xaAirRaRepKind(alVecRef(iv, 1))
		protectedP := alOr(alVecRef(iv, 4), func() any { return alVecRef(iv, 5) })
		if alEq(rk, alSym("val")) {
			if alTruthy(protectedP) {
				return 0
			} else {
				return 1
			}
		} else if alEq(rk, alSym("raw-int")) {
			if alTruthy(protectedP) {
				if alTruthy(allowRawRootP) {
					return 3
				} else {
					return 2
				}
			} else if alTruthy(allowRawRootP) {
				return 5
			} else {
				return 4
			}
		} else if alEq(rk, alSym("fp")) {
			if alTruthy(protectedP) {
				return 6
			} else {
				return 7
			}
		} else if alEq(rk, alSym("simd")) {
			if alTruthy(protectedP) {
				return nil
			} else {
				return 8
			}
		} else {
			return nil
		}
	}
}

// Register index of name `r` when it is a candidate (mask `cmask`), else -1.
func xaAirRaLxCandIdx(r any, idxM any, cmask any) any {
	if (r == nil) {
		return -1
	} else {
		i := alGet(idxM, r)
		if ((!(i == nil)) && (!((cmask & alWrap(alShl(1, i))) == 0))) {
			return i
		} else {
			return -1
		}
	}
}

// Evicts for `iv` into register index `ev` (xa-air-ra-lx-evict-and-take), spilling `iv` when `ev` is -1 or the eviction
// is refused.
func xaAirRaLxEvictOrSpill(iv any, rs any, ev any, cx any, st any) any {
	if (ev < 0) {
		return xaAirRaLsSpillIv(iv, st)
	} else {
		r := xaAirRaLxEvictAndTake(iv, rs, ev, alVecRef(alVecRef(cx, 4), ev), st)
		if (r == nil) {
			return xaAirRaLsSpillIv(iv, st)
		} else {
			return r
		}
	}
}

// Linear-scan allocation step honoring must-spill, fixed hints, tied coalescing, edge-copy partners, entry-parameter
// preferences, free registers and density eviction, in that order.
func xaAirRaLsStep(iv any, cx any, st any) any {
	s := alVecRef(iv, 2)
	code := xaAirRaLxCandCode(iv, alVecRef(cx, 3))
	cands := func() any { if (code == nil) { return nil }; return alVecRef(alVecRef(cx, 6), code) }()
	if (cands == nil) {
		return xaAirRaLsSpillIv(iv, st)
	} else if (s < 0) {
		return xaAirRaLxAssign(iv, nil, alHead(cands), alVecRef(alVecRef(cx, 4), alHead(cands)), st)
	} else {
		return xaAirRaLxStepLive(iv, s, cands, alVecRef(alVecRef(cx, 7), code), cx, st)
	}
}

// ls-step for a referenced interval with candidate index list `cands` (mask `cmask`): the fixed hint first.
func xaAirRaLxStepLive(iv any, s any, cands any, cmask any, cx any, st any) any {
	e := alVecRef(iv, 3)
	rs := xaAirRaIvRanges(iv)
	cm := xaAirRaLxClobMask(iv, cx)
	active := alVecRef(st, 1)
	names := alVecRef(cx, 4)
	fi := xaAirRaLxCandIdx(alVecRef(iv, 6), alVecRef(cx, 5), cmask)
	if ((fi >= 0) && ((cm & alWrap(alShl(1, fi))) == 0)) {
		if alTruthy(xaAirRaLxFitsP(alVecRef(active, fi), rs, s)) {
			return xaAirRaLxAssign(iv, rs, fi, alVecRef(names, fi), st)
		} else {
			alt := xaAirRaLxPickFree(cands, active, rs, s, cm, alVecRef(cx, 11), alVecRef(iv, 0))
			if (alt >= 0) {
				return xaAirRaLxAssign(iv, rs, alt, alVecRef(names, alt), st)
			} else {
				wm := xaAirRaLxWeights(st)
				st1 := xaAirRaLxWithWeights(st, wm)
				ivW := xaAirRaIvDensity(iv, wm)
				fconf := xaAirRaLxConflict(alVecRef(active, fi), rs, s, nil)
				ev := func() any { if (xaAirRaEvictOneW(fconf, e, ivW, wm) >= 0) { return fi }; return xaAirRaLxFindEvict(cands, active, rs, s, cm, e, ivW, wm, -1, 0, -1) }()
				return xaAirRaLxEvictOrSpill(iv, rs, ev, cx, st1)
			}
		}
	} else {
		return xaAirRaLxStepHints(iv, s, e, rs, cm, cands, cmask, cx, st)
	}
}

// Hint tiers after the fixed hint: the tied source's register (a pure copy may also share it), then the secondary tie's
// (x86-64 commutative ops), then xa-air-ra-lx-step-rest.
func xaAirRaLxStepHints(iv any, s any, e any, rs any, cm any, cands any, cmask any, cx any, st any) any {
	active := alVecRef(st, 1)
	locMap := alVecRef(st, 0)
	names := alVecRef(cx, 4)
	idxM := alVecRef(cx, 5)
	tied := alVecRef(iv, 7)
	tloc := func() any { if (tied == nil) { return nil }; return alGet(locMap, tied) }()
	ti := func() any { if stringp(tloc) { return xaAirRaLxCandIdx(tloc, idxM, cmask) }; return -1 }()
	if ((ti >= 0) &&
		((cm & alWrap(alShl(1, ti))) == 0) &&
		alTruthy(func() any {
			tocc := alVecRef(active, ti)
			return alOr(xaAirRaLxFitsP(tocc, rs, s), func() any { return xaAirRaLxCopyFitsP(tocc, iv, rs, s) })
		}())) {
		return xaAirRaLxAssign(iv, rs, ti, alVecRef(names, ti), st)
	} else {
		t2 := xaAirRaIvTied2(iv)
		t2loc := func() any { if (t2 == nil) { return nil }; return alGet(locMap, t2) }()
		t2i := func() any { if stringp(t2loc) { return xaAirRaLxCandIdx(t2loc, idxM, cmask) }; return -1 }()
		if ((t2i >= 0) &&
			((cm & alWrap(alShl(1, t2i))) == 0) &&
			alTruthy(xaAirRaLxFitsP(alVecRef(active, t2i), rs, s))) {
			return xaAirRaLxAssign(iv, rs, t2i, alVecRef(names, t2i), st)
		} else {
			return xaAirRaLxStepRest(iv, s, e, rs, cm, cands, cmask, cx, st)
		}
	}
}

// Hint tiers after the ties: an edge-copy partner's register, the entry-parameter preference, then a free candidate,
// else density eviction or a spill.
func xaAirRaLxStepRest(iv any, s any, e any, rs any, cm any, cands any, cmask any, cx any, st any) any {
	active := alVecRef(st, 1)
	names := alVecRef(cx, 4)
	idxM := alVecRef(cx, 5)
	pp := xaAirRaLxPartner(iv, cmask, active, rs, s, cm, alVecRef(st, 0), idxM)
	if (pp >= 0) {
		return xaAirRaLxAssign(iv, rs, pp, alVecRef(names, pp), st)
	} else {
		pf := xaAirRaLxCandIdx(alVecRef(iv, 10), idxM, cmask)
		if ((pf >= 0) &&
			((cm & alWrap(alShl(1, pf))) == 0) &&
			alTruthy(xaAirRaLxFitsP(alVecRef(active, pf), rs, s))) {
			return xaAirRaLxAssign(iv, rs, pf, alVecRef(names, pf), st)
		} else {
			r := xaAirRaLxPickFree(cands, active, rs, s, cm, alVecRef(cx, 11), alVecRef(iv, 0))
			if (r >= 0) {
				return xaAirRaLxAssign(iv, rs, r, alVecRef(names, r), st)
			} else {
				wm := xaAirRaLxWeights(st)
				st1 := xaAirRaLxWithWeights(st, wm)
				ivW := xaAirRaIvDensity(iv, wm)
				ev := xaAirRaLxFindEvict(cands, active, rs, s, cm, e, ivW, wm, -1, 0, -1)
				return xaAirRaLxEvictOrSpill(iv, rs, ev, cx, st1)
			}
		}
	}
}

// Drives the linear-scan allocator across all intervals sorted by start position.
func xaAirRaLsLoop(sortedIvs any, cx any, st any) any {
	if (sortedIvs == nil) {
		return st
	} else {
		return xaAirRaLsLoop(alTail(sortedIvs), cx, xaAirRaLsStep(alHead(sortedIvs), cx, st))
	}
}

// Initial linear-scan state for `target` (one empty occupancy list per numbered register) with weight slot `wst`.
func xaAirRaLxInitSt(target any, wst any) any {
	return []any{
		map[any]any{},
		xaAirListToVec(xaAirRaLxNils(alLen(xaAirRaTgtRegNames(target)), nil)),
		nil,
		wst,
		0,
	}
}

// A list of `n` nils.
func xaAirRaLxNils(n any, acc any) any {
	if (n <= 0) {
		return acc
	} else {
		return xaAirRaLxNils(alWrap((n - 1)), alCons(nil, acc))
	}
}

// Collects the set of all physical registers actually assigned to at least one vreg.
func xaAirRaCollectUsedRegsMap(vregs []any, i int64, n int64, locMap map[any]any, usedM XaAirRaStrSet) XaAirRaStrSet {
	if (i >= n) {
		return usedM
	} else {
		vid := alVecRef(alVecRef(vregs, i), 0)
		loc := alGet(locMap, vid)
		if stringp(loc) {
			return xaAirRaCollectUsedRegsMap(vregs, alWrap((i + 1)), n, locMap, alPut(usedM, loc, true))
		} else {
			return xaAirRaCollectUsedRegsMap(vregs, alWrap((i + 1)), n, locMap, usedM)
		}
	}
}

// Filters a target callee-saved register list down to registers used by the allocation, preserving canonical ABI order.
func xaAirRaFilterOrderedUsed(regs XaAirRaRegList, usedM XaAirRaStrSet, acc XaAirRaRegList) XaAirRaRegList {
	if (regs == nil) {
		return reverse(acc)
	} else {
		r := alHead(regs)
		if alHas(usedM, r) {
			return xaAirRaFilterOrderedUsed(alTail(regs), usedM, alCons(r, acc))
		} else {
			return xaAirRaFilterOrderedUsed(alTail(regs), usedM, acc)
		}
	}
}

// Shifts spilled `(gc-slot i)` indices up by `k` to reserve low GC slots `0..k-1` for callee-saved root registers.
func xaAirRaOffsetGcLocMap(vregs any, i any, n any, k any, locMap any, accM any, accList any) any {
	if (i >= n) {
		return alCons(accM, xaAirListToVec(reverse(accList)))
	} else {
		vid := alVecRef(alVecRef(vregs, i), 0)
		loc := alGet(locMap, vid)
		nloc := func() any { if ((k > 0) && alTruthy(xaAirRaGcSlotP(loc))) { return []any{alSym("gc-slot"), alWrap((k + nth(1, loc)))} }; return loc }()
		return xaAirRaOffsetGcLocMap(
			vregs,
			alWrap((i + 1)),
			n,
			k,
			locMap,
			alPut(accM, vid, nloc),
			alCons(nloc, accList),
		)
	}
}

// Post-allocation constraint-lowering pass over every minst (shared by BOTH allocate and allocate-fast!):
// - Pre-inst: (use vid (fixed preg)) where loc != preg -> (ipos, vid, 'fixup-in, preg, loc, in-fl-pre, 'mov-noflags)
// - Pre-inst: (use vid any/...) where loc is a slot -> (ipos, vid, 'reload, 'scratch-tmp, loc, in-fl-pre, 'mov-noflags)
// - Pre-inst: (def dvid (tied use-idx)) where loc(dvid) != loc(uvid) -> (ipos, dvid, 'tied-copy, loc(dvid), loc(uvid), in-fl-pre, 'mov-noflags)
// - Post-inst: (def dvid (fixed preg)) where loc != preg -> (dpos, dvid, 'fixup-out, loc, preg, in-fl-post, 'mov-noflags)
// - Post-inst: (def dvid non-fixed) where loc is a slot -> (dpos, dvid, 'spill, loc, 'scratch-tmp, in-fl-post, 'mov-noflags)
func xaAirRaLowerUses(uses any, ipos any, locMap any, inFlPre any, acc any) any {
	if (uses == nil) {
		return acc
	} else {
		u := alHead(uses)
		vid := alVecRef(u, 1)
		con := alVecRef(u, 2)
		loc := alGet(locMap, vid)
		if (pairp(con) && alEq(alHead(con), alSym("fixed"))) {
			preg := nth(1, con)
			if alEqual(loc, preg) {
				return xaAirRaLowerUses(alTail(uses), ipos, locMap, inFlPre, acc)
			} else {
				return xaAirRaLowerUses(
					alTail(uses),
					ipos,
					locMap,
					inFlPre,
					alCons([]any{ipos, vid, alSym("fixup-in"), preg, loc, inFlPre, alSym("mov-noflags")}, acc),
				)
			}
		} else if alTruthy(xaAirRaAnySlotP(loc)) {
			return xaAirRaLowerUses(
				alTail(uses),
				ipos,
				locMap,
				inFlPre,
				alCons([]any{ipos, vid, alSym("reload"), alSym("scratch-tmp"), loc, inFlPre, alSym("mov-noflags")}, acc),
			)
		} else {
			return xaAirRaLowerUses(alTail(uses), ipos, locMap, inFlPre, acc)
		}
	}
}

// Emits pre-inst `tied-copy` moves and post-inst `fixup-out`/`spill` moves for each instruction's def operands.
func xaAirRaLowerDefs(defs any, uses any, ipos any, locMap any, frCur any, inFlPre any, acc any) any {
	if (defs == nil) {
		return acc
	} else {
		d := alHead(defs)
		dvid := alVecRef(d, 1)
		con := alVecRef(d, 2)
		dpos := func() any { if alEq(con, alSym("early")) { return ipos }; return alWrap((ipos + 1)) }()
		dloc := alGet(locMap, dvid)
		inFlPost := xaAirRaInFlagPostSortedP(dpos, frCur)
		acc1 := func() any {
			if (pairp(con) && alEq(alHead(con), alSym("tied")) && pairp(alTail(con))) {
				uidx := nth(1, con)
				if (numberp(uidx) && (uidx >= 0) && (uidx < xaListLen(uses))) {
					uvid := alVecRef(nth(uidx, uses), 1)
					uloc := alGet(locMap, uvid)
					if alEqual(dloc, uloc) {
						return acc
					} else {
						return alCons([]any{ipos, dvid, alSym("tied-copy"), dloc, uloc, inFlPre, alSym("mov-noflags")}, acc)
					}
				} else {
					return acc
				}
			} else {
				return acc
			}
		}()
		acc2 := func() any {
			if (pairp(con) && alEq(alHead(con), alSym("fixed"))) {
				preg := nth(1, con)
				if alEqual(dloc, preg) {
					return acc1
				} else {
					return alCons([]any{dpos, dvid, alSym("fixup-out"), dloc, preg, inFlPost, alSym("mov-noflags")}, acc1)
				}
			} else if alTruthy(xaAirRaAnySlotP(dloc)) {
				return alCons([]any{dpos, dvid, alSym("spill"), dloc, alSym("scratch-tmp"), inFlPost, alSym("mov-noflags")}, acc1)
			} else {
				return acc1
			}
		}()
		return xaAirRaLowerDefs(alTail(defs), uses, ipos, locMap, frCur, inFlPre, acc2)
	}
}

// Walks one block's instructions in order to lower use and def operand constraints while tracking flag liveness.
func xaAirRaLowerInsts(minsts any, i any, n any, bstart any, locMap any, frCur any, acc any) any {
	if (i >= n) {
		return alCons(acc, frCur)
	} else {
		ipos := alWrap((bstart + alWrap((2 * alWrap((i + 1))))))
		frCur1 := xaAirRaAdvanceFr(ipos, frCur)
		mi := alVecRef(minsts, i)
		uses := alVecRef(mi, 1)
		defs := alVecRef(mi, 2)
		inFlPre := xaAirRaInFlagPreSortedP(ipos, frCur1)
		__th_1 := acc
		__th_2 := xaAirRaLowerUses(uses, ipos, locMap, inFlPre, __th_1)
		__th_3 := xaAirRaLowerDefs(defs, uses, ipos, locMap, frCur1, inFlPre, __th_2)
		return xaAirRaLowerInsts(minsts, alWrap((i + 1)), n, bstart, locMap, frCur1, __th_3)
	}
}

// Runs the post-allocation constraint-lowering pass across all blocks in RPO order.
func xaAirRaLowerConstraintsBlks(blks any, ord any, blkSpans any, locMap any, frCur any, acc any) any {
	if (ord == nil) {
		return reverse(acc)
	} else {
		bid := alHead(ord)
		blk := alVecRef(blks, bid)
		bstart := alHead(alGet(blkSpans, bid))
		minsts := alVecRef(blk, 4)
		ir := xaAirRaLowerInsts(minsts, 0, alLen(minsts), bstart, locMap, frCur, acc)
		return xaAirRaLowerConstraintsBlks(blks, alTail(ord), blkSpans, locMap, alTail(ir), alHead(ir))
	}
}

// Segregate 16-byte SIMD slots on 16-byte boundaries before 8-byte scalar slots
func xaAirRaRawLayoutStats(i any, rawNext any, rawSizes any, n16 any, n8 any) any {
	if (i >= rawNext) {
		return alCons(n16, n8)
	} else {
		sz0 := alGet(rawSizes, i)
		sz := func() any { if (sz0 == nil) { return 8 }; return sz0 }()
		if (sz > 8) {
			return xaAirRaRawLayoutStats(alWrap((i + 1)), rawNext, rawSizes, alWrap((n16 + 1)), n8)
		} else {
			return xaAirRaRawLayoutStats(alWrap((i + 1)), rawNext, rawSizes, n16, alWrap((n8 + 1)))
		}
	}
}

// Pairs each saved GC root register with its dedicated low GC slot index `0..k-1`.
func xaAirRaMkSavedRootSlots(roots any, idx any, acc any) any {
	if (roots == nil) {
		return reverse(acc)
	} else {
		return xaAirRaMkSavedRootSlots(
			alTail(roots),
			alWrap((idx + 1)),
			alCons(alCons(idx, alHead(roots)), acc),
		)
	}
}

// Region-based arena-exit scrub plan:
// - live-locs: ONLY locations of vregs truly live ACROSS ae-pos (inside one of their live ranges) (NEVER res-vids!)
// - scrub-locs: locations of ALL val vregs born in closing-rid (regardless of linear position!)
//               not live across ae-pos.
func xaAirRaLiveAcrossAeLocs(ivs any, aePos any, locMap any, accM any) any {
	if (ivs == nil) {
		return accM
	} else {
		iv := alHead(ivs)
		vid := alVecRef(iv, 0)
		rk := xaAirRaRepKind(alVecRef(iv, 1))
		s := alVecRef(iv, 2)
		liveP := alAnd(
			(s >= 0),
			func() any {
				return alAnd((s < aePos), func() any { return xaAirRaRangesAcrossP(xaAirRaIvRanges(iv), aePos) })
			},
		)
		if (alTruthy(liveP) && alEq(rk, alSym("val"))) {
			loc := alGet(locMap, vid)
			if (!(loc == nil)) {
				return xaAirRaLiveAcrossAeLocs(alTail(ivs), aePos, locMap, alPut(accM, loc, true))
			} else {
				return xaAirRaLiveAcrossAeLocs(alTail(ivs), aePos, locMap, accM)
			}
		} else {
			return xaAirRaLiveAcrossAeLocs(alTail(ivs), aePos, locMap, accM)
		}
	}
}

// Collects GC slots and root registers holding dead `val` vregs born in `closing-rid` that must be zeroed at arena exit.
func xaAirRaScrubLocsForAe(ivs any, closingRid any, resVids any, liveLocs any, locMap any, target any, seen any, acc any) any {
	if (ivs == nil) {
		return reverse(acc)
	} else {
		iv := alHead(ivs)
		vid := alVecRef(iv, 0)
		rk := xaAirRaRepKind(alVecRef(iv, 1))
		abRid := alVecRef(iv, 8)
		matchesRegion := ((!(abRid == nil)) && ((closingRid == nil) || (abRid == closingRid)))
		if (alTruthy(matchesRegion) &&
			alEq(rk, alSym("val")) &&
			(!(alTruthy(xaAirRaInListP(vid, resVids))))) {
			loc := alGet(locMap, vid)
			if (loc == nil) {
				return xaAirRaScrubLocsForAe(alTail(ivs), closingRid, resVids, liveLocs, locMap, target, seen, acc)
			} else {
				scrubbable := alOr(
					xaAirRaGcSlotP(loc),
					func() any {
						return alAnd(stringp(loc), func() any { return xaAirRaTgtIsRootP(target, loc) })
					},
				)
				if (alTruthy(scrubbable) && (!(alHas(liveLocs, loc))) && (!(alHas(seen, loc)))) {
					return xaAirRaScrubLocsForAe(
						alTail(ivs),
						closingRid,
						resVids,
						liveLocs,
						locMap,
						target,
						alPut(seen, loc, true),
						alCons(loc, acc),
					)
				} else {
					return xaAirRaScrubLocsForAe(alTail(ivs), closingRid, resVids, liveLocs, locMap, target, seen, acc)
				}
			}
		} else {
			return xaAirRaScrubLocsForAe(alTail(ivs), closingRid, resVids, liveLocs, locMap, target, seen, acc)
		}
	}
}

// Builds the `(ae-pos scrub-locs)` scrub plan for every `h.arena.exit` instruction in the function.
func xaAirRaBuildScrubPlan(aeList any, ivs any, locMap any, target any, acc any) any {
	if (aeList == nil) {
		return reverse(acc)
	} else {
		ae := alHead(aeList)
		aePos := nth(0, ae)
		resVids := nth(1, ae)
		closingRid := nth(2, ae)
		liveLocs := xaAirRaLiveAcrossAeLocs(ivs, aePos, locMap, map[any]any{})
		scrubLocs := xaAirRaScrubLocsForAe(ivs, closingRid, resVids, liveLocs, locMap, target, map[any]any{}, nil)
		return xaAirRaBuildScrubPlan(alTail(aeList), ivs, locMap, target, alCons([]any{aePos, scrubLocs}, acc))
	}
}

// Returns the suffix of `ord` whose first block's linear span `[lo, hi)` contains `pos` (nil when none does).
// Arena exits are visited in ascending position order, so each lookup resumes from the previous suffix (O(B + E)).
func xaAirRaFindPosBlkRest(ord any, blkSpans any, pos any) any {
	if (ord == nil) {
		return nil
	} else {
		sp := alGet(blkSpans, alHead(ord))
		if ((!(sp == nil)) && (pos >= alHead(sp)) && (pos < alTail(sp))) {
			return ord
		} else {
			return xaAirRaFindPosBlkRest(alTail(ord), blkSpans, pos)
		}
	}
}

// Moves the pending arena-exit candidates read by `opnds` from `pend` into `live`; returns `(vec pend live)`.
func xaAirRaAeMarkUses(opnds any, pend any, live any) any {
	if (opnds == nil) {
		return []any{pend, live}
	} else {
		v := alVecRef(alHead(opnds), 1)
		if alHas(pend, v) {
			return xaAirRaAeMarkUses(alTail(opnds), alDel(pend, v), alPut(live, v, true))
		} else {
			return xaAirRaAeMarkUses(alTail(opnds), pend, live)
		}
	}
}

// Drops the pending candidates redefined by `opnds` (block params or defs): they are dead on this path.
func xaAirRaAeKillVids(vids any, pend any) any {
	if (vids == nil) {
		return pend
	} else if alHas(pend, alHead(vids)) {
		return xaAirRaAeKillVids(alTail(vids), alDel(pend, alHead(vids)))
	} else {
		return xaAirRaAeKillVids(alTail(vids), pend)
	}
}

// Scans `minsts[i..n-1]` once for every pending candidate (uses before defs, like the exact checker), stopping early
// when nothing is pending; returns `(vec pend live steps)`.
func xaAirRaAeMscan(minsts any, i any, n any, pend any, live any, steps any) any {
	if ((i >= n) || (alLen(pend) == 0)) {
		return []any{pend, live, steps}
	} else {
		mi := alVecRef(minsts, i)
		ul := xaAirRaAeMarkUses(alVecRef(mi, 1), pend, live)
		p1 := xaAirRaAeKillVids(xaAirRaLivOpndsVids(alVecRef(mi, 2), nil), alVecRef(ul, 0))
		return xaAirRaAeMscan(minsts, alWrap((i + 1)), n, p1, alVecRef(ul, 1), alWrap((steps + 1)))
	}
}

// Moves pending candidates read as sources by the outgoing edge-copy pairs `pairs` into `live`; returns `(vec pend live)`.
func xaAirRaAeMarkEcPairs(pairs any, pend any, live any) any {
	if (pairs == nil) {
		return []any{pend, live}
	} else {
		v := alTail(alHead(pairs))
		if alHas(pend, v) {
			return xaAirRaAeMarkEcPairs(alTail(pairs), alDel(pend, v), alPut(live, v, true))
		} else {
			return xaAirRaAeMarkEcPairs(alTail(pairs), pend, live)
		}
	}
}

// Applies every outgoing edge-copy list of a block (they read at block end) to the pending set; returns `(vec pend live)`.
func xaAirRaAeMarkEcs(ecs any, pend any, live any) any {
	if (ecs == nil) {
		return []any{pend, live}
	} else {
		r := xaAirRaAeMarkEcPairs(nth(1, alHead(ecs)), pend, live)
		return xaAirRaAeMarkEcs(alTail(ecs), alVecRef(r, 0), alVecRef(r, 1))
	}
}

// Pushes `(succ . pend)` worklist entries for every successor of a block that still has pending candidates.
func xaAirRaAePushSuccs(succs any, pend any, wl any) any {
	if (succs == nil) {
		return wl
	} else {
		return xaAirRaAePushSuccs(alTail(succs), pend, alCons(alCons(alHead(succs), pend), wl))
	}
}

// Returns the keys `ks` of a pending set that were not yet propagated through a block entry (`seen-b` may be nil).
func xaAirRaAeUnseen(ks any, seenB any, acc any) any {
	if (ks == nil) {
		return acc
	} else if ((!(seenB == nil)) && alHas(seenB, alHead(ks))) {
		return xaAirRaAeUnseen(alTail(ks), seenB, acc)
	} else {
		return xaAirRaAeUnseen(alTail(ks), seenB, alPut(acc, alHead(ks), true))
	}
}

// Adds the keys `ks` to the per-block seen set `seen-b` (nil when empty).
func xaAirRaAeSeenAdd(ks any, seenB any) any {
	if (ks == nil) {
		return seenB
	} else {
		return xaAirRaAeSeenAdd(
			alTail(ks),
			alPut(func() any { if (seenB == nil) { return map[any]any{} }; return seenB }(), alHead(ks), true),
		)
	}
}

// Forward worklist of one arena exit's liveness pass: each `(bid . pend)` entry only propagates candidates not yet seen
// at that block entry, so every (block, candidate) pair is scanned at most once. Returns `(vec live steps)`, or nil once
// `steps` exceeds `budget` (the caller then falls back to the linear-span check).
func xaAirRaAePassLoop(blks any, wl any, seen any, live any, ncand any, steps any, budget any) any {
	if ((wl == nil) || (alLen(live) >= ncand)) {
		return []any{live, steps}
	} else if (steps > budget) {
		return nil
	} else {
		ent := alHead(wl)
		b := alHead(ent)
		seenB := alGet(seen, b)
		new_2 := xaAirRaAeUnseen(mapKeys(alTail(ent)), seenB, map[any]any{})
		if (alLen(new_2) == 0) {
			return xaAirRaAePassLoop(blks, alTail(wl), seen, live, ncand, alWrap((steps + 1)), budget)
		} else {
			blk := alVecRef(blks, b)
			seen1 := alPut(seen, b, xaAirRaAeSeenAdd(mapKeys(new_2), seenB))
			p0 := xaAirRaAeKillVids(alVecRef(blk, 3), new_2)
			minsts := alVecRef(blk, 4)
			sc := xaAirRaAeMscan(minsts, 0, alLen(minsts), p0, live, alWrap((steps + 1)))
			ec := xaAirRaAeMarkEcs(alVecRef(blk, 6), alVecRef(sc, 0), alVecRef(sc, 1))
			pend := alVecRef(ec, 0)
			return xaAirRaAePassLoop(
				blks,
				func() any { if (alLen(pend) == 0) { return alTail(wl) }; return xaAirRaAePushSuccs(alVecRef(blk, 5), pend, alTail(wl)) }(),
				seen1,
				alVecRef(ec, 1),
				ncand,
				alVecRef(sc, 2),
				budget,
			)
		}
	}
}

// Steps the active catch stack through `minsts[i..lim-1]` (before an arena exit) and returns `(cstk . ce-rem)`.
func xaAirRaAePostCstkPre(minsts any, i any, lim any, cstk any, ceRem any) any {
	if (i >= lim) {
		return alCons(cstk, ceRem)
	} else {
		fl := xaAirRaMinstFlags(alVecRef(minsts, i))
		ceHit := (pairp(ceRem) && (alHead(alHead(ceRem)) == i))
		ceNext := func() any { if alTruthy(ceHit) { return alTail(ceRem) }; return ceRem }()
		cstk1 := func() any {
			if alTruthy(ceHit) {
				return alCons(alTail(alHead(ceRem)), cstk)
			} else if (!((fl & 128) == 0)) {
				if pairp(cstk) {
					return alTail(cstk)
				} else {
					return nil
				}
			} else {
				return cstk
			}
		}()
		return xaAirRaAePostCstkPre(minsts, alWrap((i + 1)), lim, cstk1, ceNext)
	}
}

// Collects abnormal handler targets reachable from `minsts[i..n-1]` (strictly after an arena exit).
func xaAirRaAePostAbnSuf(minsts any, i any, n any, cstk any, ceRem any, abnAcc any) any {
	if (i >= n) {
		return abnAcc
	} else {
		mi := alVecRef(minsts, i)
		fl := xaAirRaMinstFlags(mi)
		ceHit := (pairp(ceRem) && (alHead(alHead(ceRem)) == i))
		ceNext := func() any { if alTruthy(ceHit) { return alTail(ceRem) }; return ceRem }()
		if alTruthy(ceHit) {
			hid := alTail(alHead(ceRem))
			return xaAirRaAePostAbnSuf(minsts, alWrap((i + 1)), n, alCons(hid, cstk), ceNext, alCons(hid, abnAcc))
		} else if (!((fl & 128) == 0)) {
			return xaAirRaAePostAbnSuf(
				minsts,
				alWrap((i + 1)),
				n,
				func() any { if pairp(cstk) { return alTail(cstk) }; return nil }(),
				ceNext,
				abnAcc,
			)
		} else if (pairp(cstk) && ((!((fl & 2) == 0)) || alEqual(alVecRef(mi, 0), "h.catch-ret"))) {
			return xaAirRaAePostAbnSuf(minsts, alWrap((i + 1)), n, cstk, ceNext, xaAppendFast(cstk, abnAcc))
		} else {
			return xaAirRaAePostAbnSuf(minsts, alWrap((i + 1)), n, cstk, ceNext, abnAcc)
		}
	}
}

// Exact successor list reachable strictly after instruction index `i0 - 1` (`h.arena.exit`) in a block carrying
// abnormal catch edges: all normal successors plus handlers active at calls or catches in `minsts[i0..n-1]`.
func xaAirRaAePostSuccs(blk any, inCstk any, i0 any) any {
	minsts := xaAirRaMblkMinsts(blk)
	n := alLen(minsts)
	iLim := func() any {
		if (i0 < 0) {
			return 0
		} else if (i0 > n) {
			return n
		} else {
			return i0
		}
	}()
	pre := xaAirRaAePostCstkPre(minsts, 0, iLim, inCstk, xaAirRaMblkCatchEnters(blk))
	abn := xaAirRaAePostAbnSuf(minsts, iLim, n, alHead(pre), alTail(pre), nil)
	ns := xaAirRaMblkNormSuccs(blk)
	if (abn == nil) {
		return ns
	} else {
		return xaAirRaIsetUnion(ns, xaAirRaIsetFromList(abn))
	}
}

// Adds every vreg in `vids` not in `excl` to live map `m`.
func xaAirRaAeAddLiveVids(vids any, excl any, m any) any {
	if (vids == nil) {
		return m
	} else if alHas(excl, alHead(vids)) {
		return xaAirRaAeAddLiveVids(alTail(vids), excl, m)
	} else {
		return xaAirRaAeAddLiveVids(alTail(vids), excl, alPut(m, alHead(vids), true))
	}
}

// Adds edge-copy source vregs from `pairs` into live map `m`.
func xaAirRaAeAddEcPairs(pairs any, m any) any {
	if (pairs == nil) {
		return m
	} else {
		return xaAirRaAeAddEcPairs(alTail(pairs), alPut(m, alTail(alHead(pairs)), true))
	}
}

// Adds outgoing edge-copy sources for edges targeting any block in `ps-m` into live map `m`.
func xaAirRaAeAddEcs(ecs any, psM any, m any) any {
	if (ecs == nil) {
		return m
	} else {
		e := alHead(ecs)
		return xaAirRaAeAddEcs(
			alTail(ecs),
			psM,
			func() any { if alHas(psM, nth(0, e)) { return xaAirRaAeAddEcPairs(nth(1, e), m) }; return m }(),
		)
	}
}

// Builds the exact live-out map for successors `succs` (excluding each successor's formal block parameters).
func xaAirRaAeSuccsLiveOut(succs any, blks any, nblks any, liveIn any, m any) any {
	if (succs == nil) {
		return m
	} else {
		s := alHead(succs)
		if ((s >= 0) && (s < nblks) && (s < alLen(liveIn))) {
			lin := alVecRef(liveIn, s)
			pm := xaAirRaWlSetLoop(alVecRef(alVecRef(blks, s), 3), map[any]any{})
			return xaAirRaAeSuccsLiveOut(alTail(succs), blks, nblks, liveIn, xaAirRaAeAddLiveVids(lin, pm, m))
		} else {
			return xaAirRaAeSuccsLiveOut(alTail(succs), blks, nblks, liveIn, m)
		}
	}
}

// Backward live-set scan over `minsts[i..stop]` (from block end down to `stop = i_ae + 1`).
func xaAirRaAeBwdScan(minsts any, i any, stop any, live any) any {
	if (i < stop) {
		return live
	} else {
		mi := alVecRef(minsts, i)
		__th_1 := live
		__th_2 := xaAirRaChkLiveKill(alVecRef(mi, 2), __th_1)
		__th_3 := xaAirRaChkLiveGen(alVecRef(mi, 1), __th_2)
		return xaAirRaAeBwdScan(minsts, alWrap((i - 1)), stop, __th_3)
	}
}

// Exact locations of `val` vregs truly live across `h.arena.exit` at index `i-ae` in a block carrying abnormal catch
// edges, excluding handlers that are no longer reachable from the block suffix `minsts[i-ae+1..n-1]`.
func xaAirRaAeExactLiveLocs(blks any, bid any, iAe any, liveIn any, cstkIn any, locMap any, vrepM any) any {
	blk := alVecRef(blks, bid)
	minsts := alVecRef(blk, 4)
	n := alLen(minsts)
	i0 := alWrap((iAe + 1))
	ps := xaAirRaAePostSuccs(blk, alGet(cstkIn, bid), i0)
	psM := xaAirRaWlSetLoop(ps, map[any]any{})
	lo0 := xaAirRaAeSuccsLiveOut(ps, blks, alLen(blks), liveIn, map[any]any{})
	lo1 := xaAirRaAeAddEcs(alVecRef(blk, 6), psM, lo0)
	liveAfter := xaAirRaAeBwdScan(minsts, alWrap((n - 1)), i0, lo1)
	dset := func() any { if ((iAe >= 0) && (iAe < n)) { return xaAirRaChkLiveGen(alVecRef(alVecRef(minsts, iAe), 2), map[any]any{}) }; return map[any]any{} }()
	return xaAirRaChkAeLiveLocs(mapKeys(liveAfter), dset, locMap, vrepM, map[any]any{})
}

// True when any `h.arena.exit` in `ae-list` resides in a block carrying abnormal catch edges (slot 9 present).
func xaAirRaAeAnyAbnP(aeList any, blks any, ordRem any, blkSpans any) any {
	if (aeList == nil) {
		return nil
	} else {
		ord1 := xaAirRaFindPosBlkRest(ordRem, blkSpans, nth(0, alHead(aeList)))
		if (ord1 == nil) {
			return xaAirRaAeAnyAbnP(alTail(aeList), blks, ordRem, blkSpans)
		} else if alTruthy(xaAirRaMblkHasNormSuccsP(alVecRef(blks, alHead(ord1)))) {
			return true
		} else {
			return xaAirRaAeAnyAbnP(alTail(aeList), blks, ord1, blkSpans)
		}
	}
}

// Builds the full-allocator scrub plan when at least one `h.arena.exit` shares a block with abnormal catch edges,
// using exact post-exit suffix liveness there so dead arena-born roots are scrubbed after an earlier `h.catch.exit`.
func xaAirRaBuildScrubPlanAbn(aeList any, blks any, ordRem any, blkSpans any, ivs any, locMap any, target any, liveIn any, cstkIn any, vrepM any, acc any) any {
	if (aeList == nil) {
		return reverse(acc)
	} else {
		ae := alHead(aeList)
		aePos := nth(0, ae)
		resVids := nth(1, ae)
		closingRid := nth(2, ae)
		ord1 := xaAirRaFindPosBlkRest(ordRem, blkSpans, aePos)
		aeBid := func() any { if (ord1 == nil) { return nil }; return alHead(ord1) }()
		liveLocs := func() any {
			if ((!(aeBid == nil)) && alTruthy(xaAirRaMblkHasNormSuccsP(alVecRef(blks, aeBid)))) {
				return xaAirRaAeExactLiveLocs(
					blks,
					aeBid,
					alWrap((alWrap(alDiv(alWrap((aePos - alHead(alGet(blkSpans, aeBid)))), 2)) - 1)),
					liveIn,
					cstkIn,
					locMap,
					vrepM,
				)
			} else {
				return xaAirRaLiveAcrossAeLocs(ivs, aePos, locMap, map[any]any{})
			}
		}()
		scrubLocs := xaAirRaScrubLocsForAe(ivs, closingRid, resVids, liveLocs, locMap, target, map[any]any{}, nil)
		return xaAirRaBuildScrubPlanAbn(
			alTail(aeList),
			blks,
			func() any { if (ord1 == nil) { return ordRem }; return ord1 }(),
			blkSpans,
			ivs,
			locMap,
			target,
			liveIn,
			cstkIn,
			vrepM,
			alCons([]any{aePos, scrubLocs}, acc),
		)
	}
}

// One exact forward liveness pass for ALL candidates `cands` (vid -> t) of the arena exit at `ae-pos` in block `ae-bid`:
// scans the rest of the exit block from the instruction after the exit, then the reachable CFG (filtering abnormal
// catch edges that are no longer reachable from the block suffix). Returns `(vec live steps)`, or nil on budget exhaust.
func xaAirRaAeLivePass(blks any, aeBid any, aeBs any, aePos any, cands any, cstkIn any, steps any, budget any) any {
	blk := alVecRef(blks, aeBid)
	minsts := alVecRef(blk, 4)
	n := alLen(minsts)
	i0 := alWrap(alDiv(alWrap((aePos - aeBs)), 2))
	sc := xaAirRaAeMscan(
		minsts,
		func() any { if (i0 < 0) { return 0 }; return i0 }(),
		n,
		cands,
		map[any]any{},
		alWrap((steps + 1)),
	)
	ec := xaAirRaAeMarkEcs(alVecRef(blk, 6), alVecRef(sc, 0), alVecRef(sc, 1))
	pend := alVecRef(ec, 0)
	if (alLen(pend) == 0) {
		return []any{alVecRef(ec, 1), alVecRef(sc, 2)}
	} else {
		ps := func() any { if alTruthy(xaAirRaMblkHasNormSuccsP(blk)) { return xaAirRaAePostSuccs(blk, alGet(cstkIn, aeBid), i0) }; return alVecRef(blk, 5) }()
		if (ps == nil) {
			return []any{alVecRef(ec, 1), alVecRef(sc, 2)}
		} else {
			return xaAirRaAePassLoop(
				blks,
				xaAirRaAePushSuccs(ps, pend, nil),
				map[any]any{},
				alVecRef(ec, 1),
				alLen(cands),
				alVecRef(sc, 2),
				budget,
			)
		}
	}
}

// Collects the `val` vregs whose linear span crosses `ae-pos` as `(vec cands vid->loc)` liveness candidates.
func xaAirRaAeSpanCands(ivs any, aePos any, locMap any, cands any, locs any) any {
	if (ivs == nil) {
		return []any{cands, locs}
	} else {
		iv := alHead(ivs)
		vid := alVecRef(iv, 0)
		s := alVecRef(iv, 2)
		loc := alGet(locMap, vid)
		if ((s >= 0) &&
			(s < aePos) &&
			alEq(xaAirRaRepKind(alVecRef(iv, 1)), alSym("val")) &&
			(!(loc == nil)) &&
			alTruthy(xaAirRaRangesAcrossP(xaAirRaIvRanges(iv), aePos))) {
			return xaAirRaAeSpanCands(alTail(ivs), aePos, locMap, alPut(cands, vid, true), alPut(locs, vid, loc))
		} else {
			return xaAirRaAeSpanCands(alTail(ivs), aePos, locMap, cands, locs)
		}
	}
}

// Maps the live candidate vids `ks` to the set of their locations.
func xaAirRaAeLiveLocs(ks any, locs any, acc any) any {
	if (ks == nil) {
		return acc
	} else {
		return xaAirRaAeLiveLocs(alTail(ks), locs, alPut(acc, alGet(locs, alHead(ks)), true))
	}
}

// Total MIR instruction count of `blks[i..n-1]`, sizing the fast scrub-plan step budget.
func xaAirRaAeCountInsts(blks any, i any, n any, acc any) any {
	if (i >= n) {
		return acc
	} else {
		return xaAirRaAeCountInsts(
			blks,
			alWrap((i + 1)),
			n,
			alWrap((acc + alWrap((1 + alLen(alVecRef(alVecRef(blks, i), 4)))))),
		)
	}
}

// Builds the `(ae-pos scrub-locs)` scrub plan for the fast allocator with exact forward liveness and catch-stack-aware
// abnormal edge filtering (`cstk-in`), sharing one O(N) step budget across all exits.
func xaAirRaBuildScrubPlanFastCs(aeList any, blks any, ordRem any, blkSpans any, ivs any, locMap any, target any, cstkIn any, steps any, budget any, acc any) any {
	if (aeList == nil) {
		return reverse(acc)
	} else {
		ae := alHead(aeList)
		aePos := nth(0, ae)
		resVids := nth(1, ae)
		closingRid := nth(2, ae)
		ord1 := xaAirRaFindPosBlkRest(ordRem, blkSpans, aePos)
		aeBid := func() any { if (ord1 == nil) { return nil }; return alHead(ord1) }()
		cl := xaAirRaAeSpanCands(ivs, aePos, locMap, map[any]any{}, map[any]any{})
		cands := alVecRef(cl, 0)
		pass := func() any {
			if ((aeBid == nil) || (steps > budget) || (alLen(cands) == 0)) {
				return nil
			} else {
				return xaAirRaAeLivePass(
					blks,
					aeBid,
					alHead(alGet(blkSpans, aeBid)),
					aePos,
					cands,
					cstkIn,
					steps,
					budget,
				)
			}
		}()
		liveLocs := func() any {
			if (!(pass == nil)) {
				return xaAirRaAeLiveLocs(mapKeys(alVecRef(pass, 0)), alVecRef(cl, 1), map[any]any{})
			} else if (alLen(cands) == 0) {
				return map[any]any{}
			} else {
				return xaAirRaLiveAcrossAeLocs(ivs, aePos, locMap, map[any]any{})
			}
		}()
		steps1 := func() any {
			if (!(pass == nil)) {
				return alVecRef(pass, 1)
			} else if ((aeBid == nil) || (alLen(cands) == 0)) {
				return steps
			} else {
				return alWrap((budget + 1))
			}
		}()
		scrubLocs := xaAirRaScrubLocsForAe(ivs, closingRid, resVids, liveLocs, locMap, target, map[any]any{}, nil)
		return xaAirRaBuildScrubPlanFastCs(
			alTail(aeList),
			blks,
			func() any { if (ord1 == nil) { return ordRem }; return ord1 }(),
			blkSpans,
			ivs,
			locMap,
			target,
			cstkIn,
			steps1,
			budget,
			alCons([]any{aePos, scrubLocs}, acc),
		)
	}
}

// Builds the `(ae-pos scrub-locs)` scrub plan for the fast allocator with one exact forward liveness pass per arena exit,
// so cold/catch siblings laid out after an exit never suppress its scrubs. All passes share one step budget linear in the
// function size (keeping the fallback allocator strictly O(N)); exits left once it runs out use the linear-span check.
func xaAirRaBuildScrubPlanFast(aeList any, blks any, ordRem any, blkSpans any, ivs any, locMap any, target any, steps any, budget any, acc any) any {
	return xaAirRaBuildScrubPlanFastCs(
		aeList,
		blks,
		ordRem,
		blkSpans,
		ivs,
		locMap,
		target,
		map[any]any{},
		steps,
		budget,
		acc,
	)
}

// Resolve edge-copies on all blocks using loc-map, tagging SIMD slots for class-safe cycle breaking
// Re-tags raw stack slots belonging to `simd` vregs as `simd-slot` so parallel-copy resolution uses 16-byte temps.
func xaAirRaParcopyTagLoc(vid any, loc any, vrepM any) any {
	if (alTruthy(xaAirRaRawSlotP(loc)) && (!(vrepM == nil))) {
		rep := xaAirRaVrepGet(vrepM, vid)
		if ((!(rep == nil)) && alEqual(rep, "simd")) {
			return []any{alSym("simd-slot"), nth(1, loc)}
		} else {
			return loc
		}
	} else {
		return loc
	}
}

// Maps `(dst-vid . src-vid)` edge-copy pairs into allocated physical locations with SIMD slot tagging.
func xaAirRaMapEcPairs(pairs any, locMap any, vrepM any, acc any) any {
	if (pairs == nil) {
		return reverse(acc)
	} else {
		p := alHead(pairs)
		dvid := alHead(p)
		svid := alTail(p)
		dloc := alGet(locMap, dvid)
		sloc := alGet(locMap, svid)
		if ((!(dloc == nil)) && (!(sloc == nil))) {
			return xaAirRaMapEcPairs(
				alTail(pairs),
				locMap,
				vrepM,
				alCons(alCons(xaAirRaParcopyTagLoc(dvid, dloc, vrepM), xaAirRaParcopyTagLoc(svid, sloc, vrepM)), acc),
			)
		} else {
			return xaAirRaMapEcPairs(alTail(pairs), locMap, vrepM, acc)
		}
	}
}

// Resolves every outgoing SSA edge-copy list of one block into sequentialized move lists.
func xaAirRaResolveBlkEcs(ecs any, bid any, locMap any, vrepM any, tmpReg any, acc any) any {
	if (ecs == nil) {
		return acc
	} else {
		e := alHead(ecs)
		sbid := nth(0, e)
		locPairs := xaAirRaMapEcPairs(nth(1, e), locMap, vrepM, nil)
		movs := xaAirRaResolveParcopy(locPairs, tmpReg)
		return xaAirRaResolveBlkEcs(
			alTail(ecs),
			bid,
			locMap,
			vrepM,
			tmpReg,
			alCons([]any{bid, sbid, movs}, acc),
		)
	}
}

// Resolves all CFG edge-copies across the function in RPO order using the target's reserved temp register.
func xaAirRaResolveAllParcopies(ord any, blks any, locMap any, vrepM any, tmpReg any, acc any) any {
	if (ord == nil) {
		return reverse(acc)
	} else {
		bid := alHead(ord)
		blk := alVecRef(blks, bid)
		acc1 := xaAirRaResolveBlkEcs(alVecRef(blk, 6), bid, locMap, vrepM, tmpReg, acc)
		return xaAirRaResolveAllParcopies(alTail(ord), blks, locMap, vrepM, tmpReg, acc1)
	}
}

// Shifts every `gc-slot` index in `loc-map` up by `k` to make room for saved-root GC slots.
func xaAirRaOffsetGcLocOnly(vregs any, i any, n any, k any, locMap any) any {
	if (i >= n) {
		return locMap
	} else {
		vid := alVecRef(alVecRef(vregs, i), 0)
		loc := alGet(locMap, vid)
		if alTruthy(xaAirRaGcSlotP(loc)) {
			return xaAirRaOffsetGcLocOnly(
				vregs,
				alWrap((i + 1)),
				n,
				k,
				alPut(locMap, vid, []any{alSym("gc-slot"), alWrap((k + nth(1, loc)))}),
			)
		} else {
			return xaAirRaOffsetGcLocOnly(vregs, alWrap((i + 1)), n, k, locMap)
		}
	}
}

// Builds a sparse vreg-ID map containing only `"simd"` entries for fast edge-copy slot tagging.
func xaAirRaBuildSimdVrepMap(vregs any, i any, n any, m any) any {
	if (i >= n) {
		return m
	} else {
		vr := alVecRef(vregs, i)
		rep := alVecRef(vr, 2)
		if alEqual(rep, "simd") {
			return xaAirRaBuildSimdVrepMap(vregs, alWrap((i + 1)), n, alPut(m, alVecRef(vr, 0), rep))
		} else {
			return xaAirRaBuildSimdVrepMap(vregs, alWrap((i + 1)), n, m)
		}
	}
}

// Returns true if any block in `ord` carries parallel edge copies requiring resolution.
func xaAirRaHasAnyEcsP(ord any, blks any) any {
	if (ord == nil) {
		return nil
	} else if (!(alVecRef(alVecRef(blks, alHead(ord)), 6) == nil)) {
		return true
	} else {
		return xaAirRaHasAnyEcsP(alTail(ord), blks)
	}
}

// Indexes each vreg ID to its normalized rep string for SIMD slot tagging during edge-copy resolution.
func xaAirRaBuildVrepMap(vregs any, i any, n any, m any) any {
	if (i >= n) {
		return m
	} else {
		vr := alVecRef(vregs, i)
		return xaAirRaBuildVrepMap(vregs, alWrap((i + 1)), n, alPut(m, alVecRef(vr, 0), alVecRef(vr, 2)))
	}
}

// Cold-safepoint positions strictly inside the linear span (s, e), for span-only (fast allocator) intervals.
func xaAirRaSpanCspsLoop(v any, k any, e any, acc any) any {
	if ((k >= alLen(v)) || (alVecRef(v, k) >= e)) {
		return reverse(acc)
	} else {
		return xaAirRaSpanCspsLoop(v, alWrap((k + 1)), e, alCons(alVecRef(v, k), acc))
	}
}

// Cold-safepoint positions an interval with only a linear span (s, e) may be live across.
func xaAirRaSpanCsps(cspV any, s any, e any) any {
	if (s < 0) {
		return nil
	} else {
		return xaAirRaSpanCspsLoop(cspV, xaAirRaVecFirstGt(cspV, s, 0, alLen(cspV)), e, nil)
	}
}

// Adds save entry `ent` under every cold-safepoint position of `ps` (`csp-m`: the cold-safepoint position set, or nil
// when every position of `ps` is known to be one).
func xaAirRaSaveAdd(ps any, cspM any, ent any, m any) any {
	if (ps == nil) {
		return m
	} else if ((cspM == nil) || alHas(cspM, alHead(ps))) {
		return xaAirRaSaveAdd(alTail(ps), cspM, ent, alPut(m, alHead(ps), alCons(ent, alGet(m, alHead(ps)))))
	} else {
		return xaAirRaSaveAdd(alTail(ps), cspM, ent, m)
	}
}

// Groups the intervals held in caller-saved registers (scratch or FP class) by the cold-safepoint positions they are
// live across (hole-aware crossed positions, else the linear span, kept only inside a live range so a register shared
// through lifetime holes is saved for the one vreg it holds there): `pos -> ((vid loc rk) ...)`. Span and compact
// (`csp`) records draw their positions from `csp-v` itself; only an explicit crossed-position list needs the position
// set `csp-m` of `csps`, built on first use (nil until then).
func xaAirRaSaveGroup(ivs any, csps any, cspM any, cspV any, locMap any, target any, m any) any {
	if (ivs == nil) {
		return m
	} else {
		iv := alHead(ivs)
		xp0 := xaAirRaIvXp(iv)
		xp := func() any { if alEq(xp0, alSym("crossed")) { return nil }; return xp0 }()
		vid := alVecRef(iv, 0)
		loc := func() any { if (xp == nil) { return nil }; return alGet(locMap, vid) }()
		if (stringp(loc) &&
			(alTruthy(xaAirRaTgtIsScratchP(target, loc)) || alTruthy(xaAirRaTgtIsFpP(target, loc)))) {
			listP := ((!(alEq(xp, alSym("span")))) && (!(alEq(xp, alSym("csp")))))
			cm := func() any { if (alTruthy(listP) && (cspM == nil)) { return xaAirRaWlSetLoop(csps, map[any]any{}) }; return cspM }()
			return xaAirRaSaveGroup(
				alTail(ivs),
				csps,
				cm,
				cspV,
				locMap,
				target,
				xaAirRaSaveAdd(
					xaAirRaRangesKeepAcross(
						func() any {
							if alEq(xp, alSym("span")) {
								return xaAirRaSpanCsps(cspV, alVecRef(iv, 2), alVecRef(iv, 3))
							} else if alEq(xp, alSym("csp")) {
								return xaAirRaXqCsps(xaAirRaIvRanges(iv), cspV, nil)
							} else {
								return xp
							}
						}(),
						xaAirRaIvRanges(iv),
						nil,
					),
					func() any { if alTruthy(listP) { return cm }; return nil }(),
					[]any{vid, loc, xaAirRaRepKind(alVecRef(iv, 1))},
					m,
				),
			)
		} else {
			return xaAirRaSaveGroup(alTail(ivs), csps, cspM, cspV, locMap, target, m)
		}
	}
}

// The positions of ascending `ps` lying strictly inside some range of `rs`, in order.
func xaAirRaRangesKeepAcross(ps any, rs any, acc any) any {
	if ((ps == nil) || (rs == nil)) {
		return reverse(acc)
	} else if (alTail(alHead(rs)) <= alHead(ps)) {
		return xaAirRaRangesKeepAcross(ps, alTail(rs), acc)
	} else if (alHead(alHead(rs)) >= alHead(ps)) {
		return xaAirRaRangesKeepAcross(alTail(ps), rs, acc)
	} else {
		return xaAirRaRangesKeepAcross(alTail(ps), rs, alCons(alHead(ps), acc))
	}
}

// Assigns one position's save slots: `val` entries take GC save slots gc-base.., other scalars raw save slots
// raw-base..; returns `(pairs kv kr)` with pairs `((loc save-loc rk) ...)`. A SIMD entry fails closed (SIMD values
// never stay in registers across a cold safepoint).
func xaAirRaSaveAssign(ents any, gcBase any, rawBase any, kv any, kr any, acc any) any {
	if (ents == nil) {
		return []any{reverse(acc), kv, kr}
	} else {
		ent := alHead(ents)
		loc := nth(1, ent)
		rk := nth(2, ent)
		if alEq(rk, alSym("val")) {
			return xaAirRaSaveAssign(
				alTail(ents),
				gcBase,
				rawBase,
				alWrap((kv + 1)),
				kr,
				alCons([]any{loc, []any{alSym("gc-slot"), alWrap((gcBase + kv))}, rk}, acc),
			)
		} else if alEq(rk, alSym("simd")) {
			panic(alCat("air-ra: SIMD register live across a cold safepoint: ", loc))
		} else {
			return xaAirRaSaveAssign(
				alTail(ents),
				gcBase,
				rawBase,
				kv,
				alWrap((kr + 1)),
				alCons([]any{loc, []any{alSym("raw-slot"), alWrap((rawBase + kr))}, rk}, acc),
			)
		}
	}
}

// Builds the save plan over ascending cold-safepoint positions: `(plan k-gc k-raw)` with plan
// `((pos (loc save-loc rk) ...) ...)` and the save slot counts (maximum over positions; slots are shared).
func xaAirRaSavePlanLoop(poss any, grp any, gcBase any, rawBase any, kg any, kr any, acc any) any {
	if (poss == nil) {
		return []any{reverse(acc), kg, kr}
	} else {
		ents := alGet(grp, alHead(poss))
		if (ents == nil) {
			return xaAirRaSavePlanLoop(alTail(poss), grp, gcBase, rawBase, kg, kr, acc)
		} else {
			r := xaAirRaSaveAssign(reverse(ents), gcBase, rawBase, 0, 0, nil)
			return xaAirRaSavePlanLoop(
				alTail(poss),
				grp,
				gcBase,
				rawBase,
				xaAirRaMax2(kg, nth(1, r)),
				xaAirRaMax2(kr, nth(2, r)),
				alCons(alCons(alHead(poss), nth(0, r)), acc),
			)
		}
	}
}

// Save plan of a finished allocation (`(plan k-gc k-raw)`, all empty without cold safepoints); `gc-base` is the
// first free final GC slot index (after saved roots and GC spill slots), `raw-base` the first free raw slot.
func xaAirRaBuildSavePlan(csps any, ivs any, locMap any, target any, gcBase any, rawBase any) any {
	if (csps == nil) {
		return []any{nil, 0, 0}
	} else {
		grp := xaAirRaSaveGroup(ivs, csps, nil, xaAirListToVec(csps), locMap, target, map[any]any{})
		if (alLen(grp) == 0) {
			return []any{nil, 0, 0}
		} else {
			return xaAirRaSavePlanLoop(csps, grp, gcBase, rawBase, 0, 0, nil)
		}
	}
}

// Callee-saved registers of `regs` (canonical order kept) set in the linear scan's used-register mask.
func xaAirRaFilterMaskUsed(regs any, idxM any, mask any, acc any) any {
	if (regs == nil) {
		return reverse(acc)
	} else {
		i := alGet(idxM, alHead(regs))
		return xaAirRaFilterMaskUsed(
			alTail(regs),
			idxM,
			mask,
			func() any { if ((!(i == nil)) && (!((mask & alWrap(alShl(1, i))) == 0))) { return alCons(alHead(regs), acc) }; return acc }(),
		)
	}
}

// Computes final GC/raw frame layout, shifts GC slots past saved roots, lowers constraints, and builds scrub/parcopy plans.
func xaAirRaFinalizeFrameAndResOpts(mode any, mfn any, target any, order any, ivinfo any, ivs any, locMap any, gcNext any, rawNext any, rawSizes any, skipParcopyP any, needMovesP any) any {
	return xaAirRaFinalizeFrameAndResUsed(
		mode,
		mfn,
		target,
		order,
		ivinfo,
		ivs,
		locMap,
		gcNext,
		rawNext,
		rawSizes,
		skipParcopyP,
		needMovesP,
		nil,
	)
}

// xa-air-ra-finalize-frame-and-res-opts with the linear scan's used-register mask `used-mask` (nil: derive the used
// registers from `loc-map`).
func xaAirRaFinalizeFrameAndResUsed(mode any, mfn any, target any, order any, ivinfo any, ivs any, locMap any, gcNext any, rawNext any, rawSizes any, skipParcopyP any, needMovesP any, usedMask any) any {
	return xaAirRaFinalizeFrameAndResLive(
		mode,
		mfn,
		target,
		order,
		ivinfo,
		ivs,
		locMap,
		gcNext,
		rawNext,
		rawSizes,
		skipParcopyP,
		needMovesP,
		usedMask,
		nil,
	)
}

// Frame finalizer with optional `live-in` table for exact post-`h.arena.exit` scrubbing in catch-bearing blocks.
func xaAirRaFinalizeFrameAndResLive(mode any, mfn any, target any, order any, ivinfo any, ivs any, locMap any, gcNext any, rawNext any, rawSizes any, skipParcopyP any, needMovesP any, usedMask any, liveIn any) any {
	vregs := alVecRef(mfn, 2)
	nv := alLen(vregs)
	blks := alVecRef(mfn, 3)
	hasCatch := (!(alVecRef(mfn, 5) == nil))
	hasSp := alOr(
		(!(alVecRef(mfn, 4) == nil)),
		func() any {
			return alOr(
				(!(xaAirRaIvinfoSafepoints(ivinfo) == nil)),
				func() any {
					return alOr(
						(!(xaAirRaIvinfoCsps(ivinfo) == nil)),
						func() any {
							return alOr(hasCatch, func() any { return (gcNext > 0) })
						},
					)
				},
			)
		},
	)
	usedM := func() any { if (alTruthy(hasCatch) || numberp(usedMask)) { return nil }; return xaAirRaCollectUsedRegsMap(vregs, 0, nv, locMap, map[any]any{}) }()
	idxM := xaAirRaTgtRegIdxMap(target)
	savedRootNames := func() any {
		if alTruthy(hasCatch) {
			return xaAirRaTgtRoot(target)
		} else if numberp(usedMask) {
			return xaAirRaFilterMaskUsed(xaAirRaTgtRoot(target), idxM, usedMask, nil)
		} else {
			return xaAirRaFilterOrderedUsed(xaAirRaTgtRoot(target), usedM, nil)
		}
	}()
	savedRawsave := func() any {
		if alTruthy(hasCatch) {
			return xaAirRaTgtRawsave(target)
		} else if numberp(usedMask) {
			return xaAirRaFilterMaskUsed(xaAirRaTgtRawsave(target), idxM, usedMask, nil)
		} else {
			return xaAirRaFilterOrderedUsed(xaAirRaTgtRawsave(target), usedM, nil)
		}
	}()
	savedFpsave := func() any {
		if alTruthy(hasCatch) {
			return xaAirRaTgtFpsave(target)
		} else if numberp(usedMask) {
			return xaAirRaFilterMaskUsed(xaAirRaTgtFpsave(target), idxM, usedMask, nil)
		} else {
			return xaAirRaFilterOrderedUsed(xaAirRaTgtFpsave(target), usedM, nil)
		}
	}()
	kRoots := xaListLen(savedRootNames)
	countedP := (!(hasSp == nil))
	kShift := func() any { if alTruthy(countedP) { return kRoots }; return 0 }()
	splan := xaAirRaBuildSavePlan(
		xaAirRaIvinfoCsps(ivinfo),
		ivs,
		locMap,
		target,
		alWrap((kShift + gcNext)),
		rawNext,
	)
	_splanOk := func() any { if ((!alTruthy(countedP)) && (nth(1, splan) > 0)) { return func() any { panic("air-ra: cold-safepoint GC save slots need a counted frame") }() }; return nil }()
	gcNextS := alWrap((gcNext + nth(1, splan)))
	rawNextS := alWrap((rawNext + nth(2, splan)))
	locPair := func() any { if alTruthy(needMovesP) { return xaAirRaOffsetGcLocMap(vregs, 0, nv, kShift, locMap, map[any]any{}, nil) }; return alCons(func() any { if ((kShift > 0) && (gcNext > 0)) { return xaAirRaOffsetGcLocOnly(vregs, 0, nv, kShift, locMap) }; return locMap }(), nil) }()
	finalLocMap := alHead(locPair)
	finalLocVec := alTail(locPair)
	align := xaAirRaTgtStackAlign(target)
	nGcRaw := func() any { if alTruthy(countedP) { return alWrap((kRoots + gcNextS)) }; return 0 }()
	nGcSlots := func() any { if (alTruthy(countedP) && (align == 16) && (alMod(alWrap((1 + nGcRaw)), 2) == 1)) { return alWrap((nGcRaw + 1)) }; return nGcRaw }()
	savedRoots := func() any { if alTruthy(countedP) { return xaAirRaMkSavedRootSlots(savedRootNames, 0, nil) }; return savedRootNames }()
	rlay := xaAirRaRawLayoutStats(0, rawNextS, rawSizes, 0, 0)
	n16 := alHead(rlay)
	n8 := alTail(rlay)
	effAlign := func() any { if (n16 > 0) { return xaAirRaMax2(16, align) }; return align }()
	spillRawBytes := alWrap((alWrap((16 * n16)) + alWrap((8 * n8))))
	saveRawBytes := alWrap((8 * alWrap((func() any { if alTruthy(countedP) { return 0 }; return kRoots }() + alWrap((xaListLen(savedRawsave) + xaListLen(savedFpsave)))))))
	rawBytes := xaAirRaAlignUp(alWrap((spillRawBytes + saveRawBytes)), effAlign)
	hdrGcBytes := func() any { if alTruthy(countedP) { return alWrap((8 * alWrap((1 + nGcSlots)))) }; return 0 }()
	totalFrameBytes := xaAirRaAlignUp(alWrap((hdrGcBytes + rawBytes)), effAlign)
	flagRanges := xaAirRaIvinfoFlagRanges(ivinfo)
	blkSpans := xaAirRaIvinfoBlkSpans(ivinfo)
	moves := func() any { if alTruthy(needMovesP) { return xaAirRaLowerConstraintsBlks(blks, order, blkSpans, finalLocMap, flagRanges, nil) }; return nil }()
	aeList := xaAirRaIvinfoArenaExits(ivinfo)
	scrubPlan := func() any {
		if (aeList == nil) {
			return nil
		} else if alEq(mode, alSym("fast")) {
			cstkIn := func() any { if alTruthy(xaAirRaAeAnyAbnP(aeList, blks, order, blkSpans)) { return nth(3, xaAirRaArenaCfgProbe(blks)) }; return map[any]any{} }()
			return xaAirRaBuildScrubPlanFastCs(
				aeList,
				blks,
				order,
				blkSpans,
				ivs,
				finalLocMap,
				target,
				cstkIn,
				0,
				alWrap((4096 + alWrap((64 * xaAirRaAeCountInsts(blks, 0, alLen(blks), 0))))),
				nil,
			)
		} else if ((!(liveIn == nil)) && alTruthy(xaAirRaAeAnyAbnP(aeList, blks, order, blkSpans))) {
			return xaAirRaBuildScrubPlanAbn(
				aeList,
				blks,
				order,
				blkSpans,
				ivs,
				finalLocMap,
				target,
				liveIn,
				nth(3, xaAirRaArenaCfgProbe(blks)),
				xaAirRaBuildVrepMap(vregs, 0, nv, map[any]any{}),
				nil,
			)
		} else {
			return xaAirRaBuildScrubPlan(aeList, ivs, finalLocMap, target, nil)
		}
	}()
	parcopies := func() any {
		if (alTruthy(skipParcopyP) || (!(alTruthy(xaAirRaHasAnyEcsP(order, blks))))) {
			return nil
		} else {
			resv := xaAirRaTgtReserved(target)
			tmpReg := func() any { if (resv == nil) { return "r11" }; return alHead(resv) }()
			vrepM := xaAirRaBuildSimdVrepMap(vregs, 0, nv, map[any]any{})
			return xaAirRaResolveAllParcopies(order, blks, finalLocMap, vrepM, tmpReg, nil)
		}
	}()
	return []any{
		alSym("ra-result"),
		mode,
		xaAirRaTgtName(target),
		finalLocMap,
		finalLocVec,
		countedP,
		nGcSlots,
		savedRoots,
		savedRawsave,
		savedFpsave,
		rawBytes,
		totalFrameBytes,
		scrubPlan,
		parcopies,
		moves,
		order,
		ivinfo,
		nth(0, splan),
	}
}

// Finalizes frame layout and RA result with optional parcopy skipping while always building move lists.
func xaAirRaFinalizeFrameAndResOpt(mode any, mfn any, target any, order any, ivinfo any, ivs any, locMap any, gcNext any, rawNext any, rawSizes any, skipParcopyP any) any {
	return xaAirRaFinalizeFrameAndResOpts(
		mode,
		mfn,
		target,
		order,
		ivinfo,
		ivs,
		locMap,
		gcNext,
		rawNext,
		rawSizes,
		skipParcopyP,
		true,
	)
}

// Standard frame-finalization entry point with full edge-copy resolution enabled.
func xaAirRaFinalizeFrameAndRes(mode any, mfn any, target any, order any, ivinfo any, ivs any, locMap any, gcNext any, rawNext any, rawSizes any) any {
	return xaAirRaFinalizeFrameAndResOpts(
		mode,
		mfn,
		target,
		order,
		ivinfo,
		ivs,
		locMap,
		gcNext,
		rawNext,
		rawSizes,
		nil,
		true,
	)
}

// Accumulates 16-byte-aligned stack offsets for constant-sized `l.alloca` instructions in one AIR block.
func xaAirRaScanAllocasInsts(insts any, i any, n any, tot any, offsM any) any {
	if (i >= n) {
		return alCons(tot, offsM)
	} else {
		inst := xaAirVInstAt(insts, i)
		opstr := alStr(xaAirInstOp(inst))
		if alEqual(opstr, "l.alloca") {
			dsts := xaAirInstDsts(inst)
			args := xaAirInstArgs(inst)
			d0 := func() any { if pairp(dsts) { return xaAirVDstName(alHead(dsts)) }; return nil }()
			a0 := func() any { if pairp(args) { return alHead(args) }; return nil }()
			sz := func() any { if ((!(a0 == nil)) && alEq(xaAirVOpTag(a0), alSym("imm-i"))) { return xaAirVOpArg1(a0) }; return 0 }()
			asz := func() any { if (sz > 0) { return xaAirRaAlignUp(sz, 16) }; return 0 }()
			if ((!(d0 == nil)) && (asz > 0)) {
				return xaAirRaScanAllocasInsts(insts, alWrap((i + 1)), n, alWrap((tot + asz)), alPut(offsM, d0, tot))
			} else {
				return xaAirRaScanAllocasInsts(insts, alWrap((i + 1)), n, tot, offsM)
			}
		} else {
			return xaAirRaScanAllocasInsts(insts, alWrap((i + 1)), n, tot, offsM)
		}
	}
}

// Scans all AIR blocks to compute total static `l.alloca` bytes and per-destination stack offsets.
func xaAirRaScanAllocasBlks(blocks any, b any, nb any, tot any, offsM any) any {
	if (b >= nb) {
		return alCons(tot, offsM)
	} else {
		blk := xaAirVBlkAt(blocks, b)
		insts := xaAirBlkInsts(blk)
		res := xaAirRaScanAllocasInsts(insts, 0, xaAirVNinsts(insts), tot, offsM)
		return xaAirRaScanAllocasBlks(blocks, alWrap((b + 1)), nb, alHead(res), alTail(res))
	}
}

// Entry point computing `(total-bytes . dst-offset-map)` for fixed-size `l.alloca` buffers in an AIR function.
func xaAirRaScanAllocas(fn any) any {
	blocks := xaAirFnBlocks(fn)
	return xaAirRaScanAllocasBlks(blocks, 0, xaAirVNblks(blocks), 0, map[any]any{})
}

// Detects trivial single-block functions (no edges, edge copies, or catch) that can bypass RPO and liveness.
func xaAirRaSingleBlkP(mfn any) any {
	blks := alVecRef(mfn, 3)
	if (!(alLen(blks) == 1)) {
		return nil
	} else {
		blk0 := alVecRef(blks, 0)
		return ((alVecRef(blk0, 5) == nil) &&
			(alVecRef(blk0, 6) == nil) &&
			(alVecRef(mfn, 5) == nil) &&
			(!(alTruthy(alVecRef(blk0, 7)))))
	}
}

// Returns true if a call has any overflow/unfixed use operand requiring backend staging slots.
func xaAirRaUsesHasUnfixedP(uses any) any {
	if (uses == nil) {
		return nil
	} else {
		con := alVecRef(alHead(uses), 2)
		if (pairp(con) && alEq(alHead(con), alSym("fixed"))) {
			return xaAirRaUsesHasUnfixedP(alTail(uses))
		} else {
			return true
		}
	}
}

// Checks whether any instruction in a block may need backend staging slots (which prevents unlocking root regs for raw ints).
func xaAirRaInstsMayStageP(minsts any, i any, n any) any {
	if (i >= n) {
		return nil
	} else {
		mi := alVecRef(minsts, i)
		op := alVecRef(mi, 0)
		fl := alVecRef(mi, 4)
		if (alEqual(op, "tailcall.clo") ||
			(alEqual(op, "tailcall.rt") &&
				((!((fl & 1) == 0)) || alTruthy(xaAirRaUsesHasUnfixedP(alVecRef(mi, 1))))) ||
			(alEqual(op, "trap") && (!((fl & 1) == 0))) ||
			alEqual(op, "call.clo") ||
			(alEqual(op, "call.rt") && alTruthy(xaAirRaUsesHasUnfixedP(alVecRef(mi, 1)))) ||
			alEqual(op, "h.mv.call") ||
			alEqual(op, "h.arena.exit") ||
			alEqual(op, "h.clo.new") ||
			alEqual(op, "l.alloc") ||
			alEqual(op, "l.alloc.fill")) {
			return true
		} else {
			return xaAirRaInstsMayStageP(minsts, alWrap((i + 1)), n)
		}
	}
}

// Scans all MIR blocks to detect whether any instruction requires backend argument/call staging.
func xaAirRaBlksMayStageP(blks any, i any, n any) any {
	if (i >= n) {
		return nil
	} else {
		minsts := alVecRef(alVecRef(blks, i), 4)
		if alTruthy(xaAirRaInstsMayStageP(minsts, 0, alLen(minsts))) {
			return true
		} else {
			return xaAirRaBlksMayStageP(blks, alWrap((i + 1)), n)
		}
	}
}

// Returns true if the MIR function contains ops that may stage through root-reserved areas.
func xaAirRaMfnMayStageP(mfn any) any {
	blks := alVecRef(mfn, 3)
	return xaAirRaBlksMayStageP(blks, 0, alLen(blks))
}

// True when no vreg used by minsts[i..n) is live into the block (each use reads a value defined earlier in it).
func xaAirRaMinstsNoLiveInP(minsts any, i any, n any, defs any) any {
	if (i >= n) {
		return true
	} else {
		mi := alVecRef(minsts, i)
		if alTruthy(xaAirRaOpndsDefinedP(alVecRef(mi, 1), defs)) {
			return xaAirRaMinstsNoLiveInP(minsts, alWrap((i + 1)), n, xaAirRaOpndsAddDefs(alVecRef(mi, 2), defs))
		} else {
			return nil
		}
	}
}

// True when every operand's vreg is in the `defs` set.
func xaAirRaOpndsDefinedP(opnds any, defs any) any {
	if (opnds == nil) {
		return true
	} else if alHas(defs, alVecRef(alHead(opnds), 1)) {
		return xaAirRaOpndsDefinedP(alTail(opnds), defs)
	} else {
		return nil
	}
}

// Adds every operand's vreg to the `defs` set.
func xaAirRaOpndsAddDefs(opnds any, defs any) any {
	if (opnds == nil) {
		return defs
	} else {
		return xaAirRaOpndsAddDefs(alTail(opnds), alPut(defs, alVecRef(alHead(opnds), 1), true))
	}
}

// A non-entry, non-handler cold block with no successors, parameters or live-in vregs (an error exit such as a
// never-returning runtime call then `ret nil`, or a bare `trap`): moving it to the end lengthens no live interval.
func xaAirRaSinkableExitP(blk any, bid any, coldV any) any {
	return alAnd(
		(!(bid == 0)),
		func() any {
			return alAnd(
				(alVecRef(blk, 5) == nil),
				func() any {
					return alAnd(
						(alVecRef(blk, 3) == nil),
						func() any {
							return alAnd(
								(!(alTruthy(alVecRef(blk, 7)))),
								func() any {
									return alAnd(
										alVecRef(coldV, bid),
										func() any {
											return func() any {
												minsts := alVecRef(blk, 4)
												return xaAirRaMinstsNoLiveInP(minsts, 0, alLen(minsts), map[any]any{})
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
}

// Stable partition of a block order into the kept blocks followed by the sinkable exit blocks.
func xaAirRaSinkExitsLoop(ord any, blks any, coldV any, keep any, sink any) any {
	if (ord == nil) {
		if (sink == nil) {
			return reverse(keep)
		} else {
			return xaAppendFast(reverse(keep), reverse(sink))
		}
	} else {
		bid := alHead(ord)
		if alTruthy(xaAirRaSinkableExitP(alVecRef(blks, bid), bid, coldV)) {
			return xaAirRaSinkExitsLoop(alTail(ord), blks, coldV, keep, alCons(bid, sink))
		} else {
			return xaAirRaSinkExitsLoop(alTail(ord), blks, coldV, alCons(bid, keep), sink)
		}
	}
}

// RA/emission block order: reverse postorder with use-free cold exits last (their calls leave hot intervals) and cold
// traps reading live values right after their only predecessor (e.g. a failed parameter guard ends its live range).
func xaAirRaLinOrder(mfn any) any {
	blks := alVecRef(mfn, 3)
	coldV := xaAirRaRpoColdVecLoop(blks, 0, alLen(blks), nil)
	ord0 := xaAirRaSinkExitsLoop(xaAirRaRpoOrderCv(mfn, coldV), blks, coldV, nil, nil)
	cands := xaAirRaTrapCands(ord0, blks, coldV, nil)
	if (cands == nil) {
		return ord0
	} else {
		nb := alLen(blks)
		want := xaAirRaLivWlInit(cands, nb)
		preds := xaAirRaUniquePredsLoop(blks, 0, nb, want, map[any]any{})
		e0 := xaAirRaBsetNew(nb)
		hm := xaAirRaTrapHoistMap(ord0, blks, want, preds, coldV, e0, e0, map[any]any{}, 0)
		if (alVecRef(hm, 0) == 0) {
			return ord0
		} else {
			return xaAirRaHoistTrapsLoop(ord0, alVecRef(hm, 1), alVecRef(hm, 2), alVecRef(hm, 3), nil)
		}
	}
}

// Maps each block id of the block set `want` (xa-air-ra-bset-new) to its only predecessor, or -1 when it has several
// (from every block's successor list).
func xaAirRaUniquePredsLoop(blks any, i any, n any, want any, m any) any {
	if (i >= n) {
		return m
	} else {
		return xaAirRaUniquePredsLoop(
			blks,
			alWrap((i + 1)),
			n,
			want,
			xaAirRaUniquePredsSuccs(alVecRef(alVecRef(blks, i), 5), i, n, want, m),
		)
	}
}

// Records predecessor `p` for each successor in `succs` that is a block id below `n` in the block set `want` (a second
// distinct predecessor turns the entry into -1).
func xaAirRaUniquePredsSuccs(succs any, p any, n any, want any, m any) any {
	if (succs == nil) {
		return m
	} else {
		s := alHead(succs)
		if (!((s >= 0) && (s < n) && alTruthy(xaAirRaBsetHas(want, s)))) {
			return xaAirRaUniquePredsSuccs(alTail(succs), p, n, want, m)
		} else {
			cur := alGet(m, s)
			return xaAirRaUniquePredsSuccs(
				alTail(succs),
				p,
				n,
				want,
				func() any {
					if (cur == nil) {
						return alPut(m, s, p)
					} else if (cur == p) {
						return m
					} else {
						return alPut(m, s, -1)
					}
				}(),
			)
		}
	}
}

// The blocks of `ord` passing the predecessor-independent tests of xa-air-ra-hoistable-trap-p (cold `trap` exits
// without successors, parameters or handler role), consed onto `acc`.
func xaAirRaTrapCands(ord any, blks any, coldV any, acc any) any {
	if (ord == nil) {
		return acc
	} else {
		bid := alHead(ord)
		blk := alVecRef(blks, bid)
		minsts := alVecRef(blk, 4)
		nm := alLen(minsts)
		return xaAirRaTrapCands(
			alTail(ord),
			blks,
			coldV,
			func() any {
				if ((!(bid == 0)) &&
					(nm > 0) &&
					alTruthy(alVecRef(coldV, bid)) &&
					(alVecRef(blk, 5) == nil) &&
					(alVecRef(blk, 3) == nil) &&
					(!(alTruthy(alVecRef(blk, 7)))) &&
					alEqual(alVecRef(alVecRef(minsts, alWrap((nm - 1))), 0), "trap")) {
					return alCons(bid, acc)
				} else {
					return acc
				}
			}(),
		)
	}
}

// A cold `trap` exit reading live-in values, with one predecessor, no successors, parameters or handler role, and
// no call/safepoint/arena/catch op (flags 243): moving it after its predecessor makes no interval cross a call.
func xaAirRaHoistableTrapP(blk any, bid any, preds any, coldV any) any {
	minsts := alVecRef(blk, 4)
	nm := alLen(minsts)
	tm := func() any { if (nm > 0) { return alVecRef(minsts, alWrap((nm - 1))) }; return nil }()
	p := alGet(preds, bid)
	return alAnd(
		(!(bid == 0)),
		func() any {
			return alAnd(
				(!(tm == nil)),
				func() any {
					return alAnd(
						alEqual(alVecRef(tm, 0), "trap"),
						func() any {
							return alAnd(
								(alVecRef(blk, 5) == nil),
								func() any {
									return alAnd(
										(alVecRef(blk, 3) == nil),
										func() any {
											return alAnd(
												(!(alTruthy(alVecRef(blk, 7)))),
												func() any {
													return alAnd(
														alVecRef(coldV, bid),
														func() any {
															return (numberp(p) &&
																(p >= 0) &&
																(!(alTruthy(xaAirRaMinstsFlagP(minsts, 0, nm, 243)))) &&
																(!(alTruthy(xaAirRaMinstsNoLiveInP(minsts, 0, nm, map[any]any{})))))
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

// True when some MIR instruction in minsts[i..n) has a bit of `mask` set in its flags.
func xaAirRaMinstsFlagP(minsts any, i any, n any, mask any) any {
	if (i >= n) {
		return nil
	} else if (!((alVecRef(alVecRef(minsts, i), 4) & mask) == 0)) {
		return true
	} else {
		return xaAirRaMinstsFlagP(minsts, alWrap((i + 1)), n, mask)
	}
}

// Hoisted trap blocks of `ord` as `(vec k hs ps pm)`: their count `k`, their block set `hs`, the block set `ps` of the
// predecessors to place traps right after and, per such predecessor, the traps (`pm`); only the candidate blocks of the
// block set `want` (xa-air-ra-trap-cands) can pass xa-air-ra-hoistable-trap-p.
func xaAirRaTrapHoistMap(ord any, blks any, want any, preds any, coldV any, hs any, ps any, pm any, k any) any {
	if (ord == nil) {
		return []any{k, hs, ps, pm}
	} else {
		bid := alHead(ord)
		if (alTruthy(xaAirRaBsetHas(want, bid)) &&
			alTruthy(xaAirRaHoistableTrapP(alVecRef(blks, bid), bid, preds, coldV))) {
			p := alGet(preds, bid)
			return xaAirRaTrapHoistMap(
				alTail(ord),
				blks,
				want,
				preds,
				coldV,
				xaAirRaBsetAdd(hs, bid),
				func() any { if alTruthy(xaAirRaBsetHas(ps, p)) { return ps }; return xaAirRaBsetAdd(ps, p) }(),
				alPut(pm, p, alCons(bid, alGet(pm, p))),
				alWrap((k + 1)),
			)
		} else {
			return xaAirRaTrapHoistMap(alTail(ord), blks, want, preds, coldV, hs, ps, pm, k)
		}
	}
}

// Rebuilds the block order without the hoisted traps (block set `hs`), placing each predecessor's traps (`pm`, keyed
// by the block set `ps`) right after it.
func xaAirRaHoistTrapsLoop(ord any, hs any, ps any, pm any, acc any) any {
	if (ord == nil) {
		return reverse(acc)
	} else {
		bid := alHead(ord)
		if alTruthy(xaAirRaBsetHas(hs, bid)) {
			return xaAirRaHoistTrapsLoop(alTail(ord), hs, ps, pm, acc)
		} else {
			hl := func() any { if alTruthy(xaAirRaBsetHas(ps, bid)) { return alGet(pm, bid) }; return nil }()
			return xaAirRaHoistTrapsLoop(
				alTail(ord),
				hs,
				ps,
				pm,
				func() any { if (hl == nil) { return alCons(bid, acc) }; return xaAppendFast(hl, alCons(bid, acc)) }(),
			)
		}
	}
}

// Main full linear-scan register allocator: runs RPO, liveness (with fast-mode DoS fallback), intervals, allocation, and frame finalization.
func xaAirRaAllocateOpts(mfn any, target any, needMovesP any) any {
	if alTruthy(xaAirRaSingleBlkP(mfn)) {
		order := []any{0}
		emptyV := xaAirListToVec([]any{nil})
		ivinfo := xaAirRaBuildIntervalsTgt(mfn, order, emptyV, emptyV, true, target)
		ivs := xaAirRaPreferEntryParams(xaAirRaIvinfoIvs(ivinfo), mfn, target)
		sortedIvs := xaAirRaSort(ivs, alSym("iv-start"))
		clobMap := xaAirRaClobMapWithSoft(xaAirRaIvinfoClobMap(ivinfo), xaAirRaIvinfoSoft(ivinfo))
		allowGcP := ((!(alVecRef(mfn, 4) == nil)) ||
			(!(xaAirRaIvinfoSafepoints(ivinfo) == nil)) ||
			(!(xaAirRaIvinfoCsps(ivinfo) == nil)))
		allowRawRootP := ((!alTruthy(allowGcP)) && (!alTruthy(xaAirRaMfnMayStageP(mfn))))
		st := xaAirRaLsLoop(
			sortedIvs,
			xaAirRaLxContext(target, clobMap, allowGcP, allowRawRootP, true),
			xaAirRaLxInitSt(target, nil),
		)
		homes := xaAirRaLxSpillHomes(st, allowGcP)
		return xaAirRaFinalizeFrameAndResUsed(
			alSym("full"),
			mfn,
			target,
			order,
			ivinfo,
			ivs,
			alVecRef(homes, 0),
			alVecRef(homes, 1),
			alVecRef(homes, 2),
			alVecRef(homes, 3),
			true,
			needMovesP,
			alVecRef(st, 4),
		)
	} else {
		order := xaAirRaLinOrder(mfn)
		liv := xaAirRaLiveness(mfn, order, 0)
		if (!(nth(3, liv) == nil)) {
			return xaAirRaAllocateFastOpts(mfn, target, needMovesP)
		} else {
			liveIn := nth(0, liv)
			liveOut := nth(1, liv)
			hasArenaP := func() any { if (xaListLen(liv) > 4) { return nth(4, liv) }; return true }()
			ivinfo := xaAirRaBuildIntervalsTgtOpt(mfn, order, liveIn, liveOut, nil, target, hasArenaP)
			ivs := xaAirRaPreferEntryParams(xaAirRaIvinfoIvs(ivinfo), mfn, target)
			sortedIvs := xaAirRaSort(ivs, alSym("iv-start"))
			clobMap := xaAirRaClobMapWithSoft(xaAirRaIvinfoClobMap(ivinfo), xaAirRaIvinfoSoft(ivinfo))
			allowGcP := ((!(alVecRef(mfn, 4) == nil)) ||
				(!(alVecRef(mfn, 5) == nil)) ||
				(!(xaAirRaIvinfoSafepoints(ivinfo) == nil)) ||
				(!(xaAirRaIvinfoCsps(ivinfo) == nil)))
			allowRawRootP := ((!alTruthy(allowGcP)) && (!alTruthy(xaAirRaMfnMayStageP(mfn))))
			st := xaAirRaLsLoop(
				sortedIvs,
				xaAirRaLxContext(target, clobMap, allowGcP, allowRawRootP, true),
				xaAirRaLxInitSt(target, []any{alSym("lazy"), order, alVecRef(mfn, 3), alVecRef(mfn, 2)}),
			)
			homes := xaAirRaLxSpillHomes(st, allowGcP)
			return xaAirRaFinalizeFrameAndResLive(
				alSym("full"),
				mfn,
				target,
				order,
				ivinfo,
				ivs,
				alVecRef(homes, 0),
				alVecRef(homes, 1),
				alVecRef(homes, 2),
				alVecRef(homes, 3),
				nil,
				needMovesP,
				alVecRef(st, 4),
				liveIn,
			)
		}
	}
}

// Full linear-scan register allocator entry point with move-list generation enabled.
func xaAirRaAllocate(mfn any, target any) any {
	return xaAirRaAllocateOpts(mfn, target, true)
}

// Marks all vregs participating in a block's edge copies as cross-block so the fast allocator assigns them slots.
func xaAirRaFastMarkEcs(ecs any, crossM any) any {
	if (ecs == nil) {
		return crossM
	} else {
		pairs := nth(1, alHead(ecs))
		return xaAirRaFastMarkEcs(alTail(ecs), xaAirRaFastMarkEcPairs(pairs, crossM))
	}
}

// Adds both destination and source vregs of edge-copy pairs into the cross-block spill map.
func xaAirRaFastMarkEcPairs(pairs any, crossM any) any {
	if (pairs == nil) {
		return crossM
	} else {
		p := alHead(pairs)
		cm1 := alPut(alPut(crossM, alTail(p), true), alHead(p), true)
		return xaAirRaFastMarkEcPairs(alTail(pairs), cm1)
	}
}

// Single-pass O(N) use scanner detecting cross-block, safepoint-crossing, and call-crossing vregs without liveness fixpoint.
func xaAirRaFastScanUses(uses any, ipos any, bid any, spCnt any, callCnt any, defBlk any, crossM any, spCrossM any, callCrossM any, defSpM any, defCallM any, fixedM any, spans any) any {
	if (uses == nil) {
		return []any{crossM, spCrossM, callCrossM, fixedM, spans}
	} else {
		u := alHead(uses)
		vid := alVecRef(u, 1)
		con := alVecRef(u, 2)
		db := alGet(defBlk, vid)
		crossP := ((db == nil) || (!(db == bid)))
		cm1 := func() any { if alTruthy(crossP) { return alPut(crossM, vid, true) }; return crossM }()
		dsp := alGet(defSpM, vid)
		dc := alGet(defCallM, vid)
		spm1 := func() any { if ((!(dsp == nil)) && (spCnt > dsp)) { return alPut(spCrossM, vid, true) }; return spCrossM }()
		clm1 := func() any { if ((!(dc == nil)) && (callCnt > dc)) { return alPut(callCrossM, vid, true) }; return callCrossM }()
		fm1 := func() any { if (pairp(con) && alEq(alHead(con), alSym("fixed")) && (!(alHas(fixedM, vid)))) { return alPut(fixedM, vid, nth(1, con)) }; return fixedM }()
		sp1 := xaAirRaIvExtendSpan(vid, ipos, spans)
		return xaAirRaFastScanUses(
			alTail(uses),
			ipos,
			bid,
			spCnt,
			callCnt,
			defBlk,
			cm1,
			spm1,
			clm1,
			defSpM,
			defCallM,
			fm1,
			sp1,
		)
	}
}

// Single-pass O(N) def scanner recording defining block, safepoint/call counters, arena region, and non-SSA redefinitions.
func xaAirRaFastScanDefs(defs any, ipos any, bid any, spCnt any, callCnt any, curRid any, defBlk any, crossM any, defSpM any, defCallM any, arenaM any, fixedM any, spans any) any {
	if (defs == nil) {
		return []any{defBlk, crossM, defSpM, defCallM, arenaM, fixedM, spans}
	} else {
		d := alHead(defs)
		vid := alVecRef(d, 1)
		con := alVecRef(d, 2)
		dpos := func() any { if alEq(con, alSym("early")) { return ipos }; return alWrap((ipos + 1)) }()
		cm1 := func() any { if alHas(defBlk, vid) { return alPut(crossM, vid, true) }; return crossM }()
		db1 := alPut(defBlk, vid, bid)
		dsp1 := alPut(defSpM, vid, spCnt)
		dc1 := alPut(defCallM, vid, callCnt)
		am1 := func() any { if (!(curRid == nil)) { return alPut(arenaM, vid, curRid) }; return arenaM }()
		fm1 := func() any { if (pairp(con) && alEq(alHead(con), alSym("fixed")) && (!(alHas(fixedM, vid)))) { return alPut(fixedM, vid, nth(1, con)) }; return fixedM }()
		sp1 := xaAirRaIvExtendSpan(vid, dpos, spans)
		return xaAirRaFastScanDefs(
			alTail(defs),
			ipos,
			bid,
			spCnt,
			callCnt,
			curRid,
			db1,
			cm1,
			dsp1,
			dc1,
			am1,
			fm1,
			sp1,
		)
	}
}

// Scans one block's instructions in O(N) to gather spans, crossing flags, flag ranges, safepoints, calls, and arena exits.
func xaAirRaFastScanInsts(minsts any, i any, n any, blkStart any, bid any, idMap any, spCnt any, callCnt any, astk any, flagOpen any, defBlk any, crossM any, spCrossM any, callCrossM any, defSpM any, defCallM any, arenaM any, fixedM any, spans any, frAcc any, spAcc any, callAcc any, clobAcc any, aeAcc any, fclobAcc any) any {
	if (i >= n) {
		blkEnd := alWrap((blkStart + alWrap((2 * alWrap((n + 1))))))
		frAcc1 := func() any { if (flagOpen == nil) { return frAcc }; return alCons(alCons(flagOpen, blkEnd), frAcc) }()
		return []any{
			blkEnd,
			defBlk,
			crossM,
			spCrossM,
			callCrossM,
			defSpM,
			defCallM,
			arenaM,
			fixedM,
			spans,
			frAcc1,
			spAcc,
			callAcc,
			clobAcc,
			aeAcc,
			fclobAcc,
		}
	} else {
		ipos := alWrap((blkStart + alWrap((2 * alWrap((i + 1))))))
		mi := alVecRef(minsts, i)
		uses := alVecRef(mi, 1)
		defs := alVecRef(mi, 2)
		clobs := alVecRef(mi, 3)
		fl := alVecRef(mi, 4)
		tcallP := func() any { if ((fl & 3) == 0) { return nil }; return xaAirVTailcallOpP(alVecRef(mi, 0)) }()
		spP := ((!alTruthy(tcallP)) && (!((fl & 1) == 0)))
		callP := ((!alTruthy(tcallP)) && (!((fl & 2) == 0)))
		fdefP := (!((fl & 4) == 0))
		fuseP := (!((fl & 8) == 0))
		aenterP := (!((fl & 16) == 0))
		aexitP := (!((fl & 32) == 0))
		fclobAcc1 := func() any {
			if ((!(flagOpen == nil)) &&
				(!alTruthy(fuseP)) &&
				(alTruthy(fdefP) || alTruthy(callP) || alTruthy(xaAirRaInListP("flags", clobs)))) {
				return alCons(ipos, fclobAcc)
			} else {
				return fclobAcc
			}
		}()
		frAcc1 := func() any { if (alTruthy(fuseP) && (!(flagOpen == nil))) { return alCons(alCons(flagOpen, ipos), frAcc) }; return frAcc }()
		flagOpen1 := func() any {
			if alTruthy(fdefP) {
				return ipos
			} else if alTruthy(fuseP) {
				return nil
			} else {
				return flagOpen
			}
		}()
		ur := xaAirRaFastScanUses(
			uses,
			ipos,
			bid,
			spCnt,
			callCnt,
			defBlk,
			crossM,
			spCrossM,
			callCrossM,
			defSpM,
			defCallM,
			fixedM,
			spans,
		)
		cross1 := nth(0, ur)
		spCross1 := nth(1, ur)
		callCross1 := nth(2, ur)
		fixed1 := nth(3, ur)
		spans1 := nth(4, ur)
		spCnt1 := func() any { if alTruthy(spP) { return alWrap((spCnt + 1)) }; return spCnt }()
		callCnt1 := func() any { if alTruthy(callP) { return alWrap((callCnt + 1)) }; return callCnt }()
		closingRid := func() any { if (alTruthy(aexitP) && pairp(astk)) { return alHead(astk) }; return nil }()
		astkAfterExit := func() any { if (alTruthy(aexitP) && pairp(astk)) { return alTail(astk) }; return astk }()
		defRid := func() any { if pairp(astkAfterExit) { return alHead(astkAfterExit) }; return nil }()
		dr := xaAirRaFastScanDefs(
			defs,
			ipos,
			bid,
			spCnt1,
			callCnt1,
			defRid,
			defBlk,
			cross1,
			defSpM,
			defCallM,
			arenaM,
			fixed1,
			spans1,
		)
		defBlk1 := nth(0, dr)
		cross2 := nth(1, dr)
		defSp1 := nth(2, dr)
		defCall1 := nth(3, dr)
		arena1 := nth(4, dr)
		fixed2 := nth(5, dr)
		spans2 := nth(6, dr)
		astkNext := func() any {
			if alTruthy(aenterP) {
				rid0 := alGet(idMap, xaAirRaArenaIdKey(bid, i))
				rid := func() any { if (rid0 == nil) { return 1 }; return rid0 }()
				return alCons(rid, astkAfterExit)
			} else {
				return astkAfterExit
			}
		}()
		spAcc1 := func() any { if alTruthy(spP) { return alCons(ipos, spAcc) }; return spAcc }()
		callAcc1 := func() any { if alTruthy(callP) { return alCons(ipos, callAcc) }; return callAcc }()
		clobAcc1 := func() any { if (clobs == nil) { return clobAcc }; return alCons(alCons(ipos, clobs), clobAcc) }()
		aeAcc1 := func() any { if alTruthy(aexitP) { return alCons([]any{ipos, xaAirRaLivOpndsVids(defs, nil), closingRid}, aeAcc) }; return aeAcc }()
		return xaAirRaFastScanInsts(
			minsts,
			alWrap((i + 1)),
			n,
			blkStart,
			bid,
			idMap,
			spCnt1,
			callCnt1,
			astkNext,
			flagOpen1,
			defBlk1,
			cross2,
			spCross1,
			callCross1,
			defSp1,
			defCall1,
			arena1,
			fixed2,
			spans2,
			frAcc1,
			spAcc1,
			callAcc1,
			clobAcc1,
			aeAcc1,
			fclobAcc1,
		)
	}
}

// Marks block parameters as cross-block (forcing dedicated slots) and records their entry spans and arena region.
func xaAirRaFastScanParams(params any, bid any, spCnt any, callCnt any, blkStart any, inRid any, defBlk any, crossM any, defSpM any, defCallM any, arenaM any, spans any) any {
	if (params == nil) {
		return []any{defBlk, crossM, defSpM, defCallM, arenaM, spans}
	} else {
		vid := alHead(params)
		sp1 := xaAirRaIvExtendSpan(vid, blkStart, xaAirRaIvExtendSpan(vid, alWrap((blkStart + 1)), spans))
		return xaAirRaFastScanParams(
			alTail(params),
			bid,
			spCnt,
			callCnt,
			blkStart,
			inRid,
			alPut(defBlk, vid, bid),
			alPut(crossM, vid, true),
			alPut(defSpM, vid, spCnt),
			alPut(defCallM, vid, callCnt),
			func() any { if (!(inRid == nil)) { return alPut(arenaM, vid, inRid) }; return arenaM }(),
			sp1,
		)
	}
}

// Walks blocks in RPO order to collect all single-pass metadata needed by the O(N) fast allocator.
func xaAirRaFastScanBlks(blks any, ord any, idMap any, arenaIn any, curPos any, defBlk any, crossM any, spCrossM any, callCrossM any, defSpM any, defCallM any, arenaM any, fixedM any, spans any, frAcc any, spAcc any, callAcc any, clobAcc any, aeAcc any, fclobAcc any, blkSpans any) any {
	if (ord == nil) {
		return []any{
			defBlk,
			crossM,
			spCrossM,
			callCrossM,
			arenaM,
			fixedM,
			spans,
			reverse(frAcc),
			reverse(spAcc),
			reverse(callAcc),
			reverse(clobAcc),
			reverse(aeAcc),
			reverse(fclobAcc),
			blkSpans,
		}
	} else {
		bid := alHead(ord)
		blk := alVecRef(blks, bid)
		blkStart := curPos
		astk := alGet(arenaIn, bid)
		inRid := func() any { if pairp(astk) { return alHead(astk) }; return nil }()
		pr := xaAirRaFastScanParams(
			alVecRef(blk, 3),
			bid,
			0,
			0,
			blkStart,
			inRid,
			defBlk,
			crossM,
			defSpM,
			defCallM,
			arenaM,
			spans,
		)
		cm1 := xaAirRaFastMarkEcs(alVecRef(blk, 6), nth(1, pr))
		minsts := alVecRef(blk, 4)
		ir := xaAirRaFastScanInsts(
			minsts,
			0,
			alLen(minsts),
			blkStart,
			bid,
			idMap,
			0,
			0,
			astk,
			nil,
			nth(0, pr),
			cm1,
			spCrossM,
			callCrossM,
			nth(2, pr),
			nth(3, pr),
			nth(4, pr),
			fixedM,
			nth(5, pr),
			frAcc,
			spAcc,
			callAcc,
			clobAcc,
			aeAcc,
			fclobAcc,
		)
		blkEnd := nth(0, ir)
		bs1 := alPut(blkSpans, bid, alCons(blkStart, blkEnd))
		return xaAirRaFastScanBlks(
			blks,
			alTail(ord),
			idMap,
			arenaIn,
			blkEnd,
			nth(1, ir),
			nth(2, ir),
			nth(3, ir),
			nth(4, ir),
			nth(5, ir),
			nth(6, ir),
			nth(7, ir),
			nth(8, ir),
			nth(9, ir),
			nth(10, ir),
			nth(11, ir),
			nth(12, ir),
			nth(13, ir),
			nth(14, ir),
			nth(15, ir),
			bs1,
		)
	}
}

// Pops the next unclobbered local scratch/FP register from a block's per-block register pool.
func xaAirRaFastPickLocal(pool any, s any, e any, clobMap any) any {
	if (pool == nil) {
		return nil
	} else {
		r := alHead(pool)
		if alTruthy(xaAirRaRegClobberedP(r, s, e, clobMap)) {
			return xaAirRaFastPickLocal(alTail(pool), s, e, clobMap)
		} else {
			return alCons(r, alTail(pool))
		}
	}
}

// Assigns dedicated spill slots to cross-block/safepoint/call vregs and unique per-block scratch/FP regs to block-local vregs.
func xaAirRaFastAssignSafe(vregs any, i any, n any, target any, crossM any, spCrossM any, callCrossM any, arenaM any, fixedM any, spans any, defBlk any, clobMap any, allowGcP any, locMap any, gcNext any, rawNext any, rawSizes any, ivAcc any, blkPools any) any {
	if (i >= n) {
		return []any{locMap, gcNext, rawNext, rawSizes, reverse(ivAcc)}
	} else {
		vr := alVecRef(vregs, i)
		vid := alVecRef(vr, 0)
		rep := alVecRef(vr, 2)
		rk := xaAirRaRepKind(rep)
		sph := alGet(spans, vid)
		s := func() any { if (sph == nil) { return -1 }; return alHead(sph) }()
		e := func() any { if (sph == nil) { return -1 }; return alTail(sph) }()
		crossBlkP := alHas(crossM, vid)
		crossSpP := alOr(crossBlkP, func() any { return alHas(spCrossM, vid) })
		crossCallP := alOr(crossBlkP, func() any { return alHas(callCrossM, vid) })
		abRid := alGet(arenaM, vid)
		fixed := alGet(fixedM, vid)
		iv := []any{vid, rep, s, e, crossSpP, crossCallP, fixed, nil, abRid, crossBlkP, nil, alSym("span")}
		myBlk0 := alGet(defBlk, vid)
		myBlk := func() any { if (myBlk0 == nil) { return -1 }; return myBlk0 }()
		ph := alGet(blkPools, myBlk)
		lscr := func() any { if (ph == nil) { return xaAirRaTgtScratch(target) }; return alHead(ph) }()
		lfp := func() any { if (ph == nil) { return xaAirRaTgtFp(target) }; return alTail(ph) }()
		if (alTruthy(crossBlkP) || alTruthy(crossSpP) || alTruthy(crossCallP) || (s < 0)) {
			if (alTruthy(allowGcP) && alEq(rk, alSym("val"))) {
				return xaAirRaFastAssignSafe(
					vregs,
					alWrap((i + 1)),
					n,
					target,
					crossM,
					spCrossM,
					callCrossM,
					arenaM,
					fixedM,
					spans,
					defBlk,
					clobMap,
					allowGcP,
					alPut(locMap, vid, []any{alSym("gc-slot"), gcNext}),
					alWrap((gcNext + 1)),
					rawNext,
					rawSizes,
					alCons(iv, ivAcc),
					blkPools,
				)
			} else {
				sz := func() any { if alEq(rk, alSym("simd")) { return 16 }; return 8 }()
				return xaAirRaFastAssignSafe(
					vregs,
					alWrap((i + 1)),
					n,
					target,
					crossM,
					spCrossM,
					callCrossM,
					arenaM,
					fixedM,
					spans,
					defBlk,
					clobMap,
					allowGcP,
					alPut(locMap, vid, []any{alSym("raw-slot"), rawNext}),
					gcNext,
					alWrap((rawNext + 1)),
					alPut(rawSizes, rawNext, sz),
					alCons(iv, ivAcc),
					blkPools,
				)
			}
		} else if (alEq(rk, alSym("fp")) || alEq(rk, alSym("simd"))) {
			pick := xaAirRaFastPickLocal(lfp, s, e, clobMap)
			if (!(pick == nil)) {
				return xaAirRaFastAssignSafe(
					vregs,
					alWrap((i + 1)),
					n,
					target,
					crossM,
					spCrossM,
					callCrossM,
					arenaM,
					fixedM,
					spans,
					defBlk,
					clobMap,
					allowGcP,
					alPut(locMap, vid, alHead(pick)),
					gcNext,
					rawNext,
					rawSizes,
					alCons(iv, ivAcc),
					alPut(blkPools, myBlk, alCons(lscr, alTail(pick))),
				)
			} else {
				sz := func() any { if alEq(rk, alSym("simd")) { return 16 }; return 8 }()
				return xaAirRaFastAssignSafe(
					vregs,
					alWrap((i + 1)),
					n,
					target,
					crossM,
					spCrossM,
					callCrossM,
					arenaM,
					fixedM,
					spans,
					defBlk,
					clobMap,
					allowGcP,
					alPut(locMap, vid, []any{alSym("raw-slot"), rawNext}),
					gcNext,
					alWrap((rawNext + 1)),
					alPut(rawSizes, rawNext, sz),
					alCons(iv, ivAcc),
					blkPools,
				)
			}
		} else {
			pick := xaAirRaFastPickLocal(lscr, s, e, clobMap)
			if (!(pick == nil)) {
				return xaAirRaFastAssignSafe(
					vregs,
					alWrap((i + 1)),
					n,
					target,
					crossM,
					spCrossM,
					callCrossM,
					arenaM,
					fixedM,
					spans,
					defBlk,
					clobMap,
					allowGcP,
					alPut(locMap, vid, alHead(pick)),
					gcNext,
					rawNext,
					rawSizes,
					alCons(iv, ivAcc),
					alPut(blkPools, myBlk, alCons(alTail(pick), lfp)),
				)
			} else if (alTruthy(allowGcP) && alEq(rk, alSym("val"))) {
				return xaAirRaFastAssignSafe(
					vregs,
					alWrap((i + 1)),
					n,
					target,
					crossM,
					spCrossM,
					callCrossM,
					arenaM,
					fixedM,
					spans,
					defBlk,
					clobMap,
					allowGcP,
					alPut(locMap, vid, []any{alSym("gc-slot"), gcNext}),
					alWrap((gcNext + 1)),
					rawNext,
					rawSizes,
					alCons(iv, ivAcc),
					blkPools,
				)
			} else {
				return xaAirRaFastAssignSafe(
					vregs,
					alWrap((i + 1)),
					n,
					target,
					crossM,
					spCrossM,
					callCrossM,
					arenaM,
					fixedM,
					spans,
					defBlk,
					clobMap,
					allowGcP,
					alPut(locMap, vid, []any{alSym("raw-slot"), rawNext}),
					gcNext,
					alWrap((rawNext + 1)),
					alPut(rawSizes, rawNext, 8),
					alCons(iv, ivAcc),
					blkPools,
				)
			}
		}
	}
}

// Strict O(N) fallback/sandbox register allocator requiring no backward liveness iteration while preserving all GC/ABI invariants.
func xaAirRaAllocateFastOpts(mfn any, target any, needMovesP any) any {
	blks := alVecRef(mfn, 3)
	vregs := alVecRef(mfn, 2)
	order := xaAirRaLinOrder(mfn)
	acfg := xaAirRaComputeArenaCfg(blks, order)
	idMap := alHead(acfg)
	arenaIn := alTail(acfg)
	scan := xaAirRaFastScanBlks(
		blks,
		order,
		idMap,
		arenaIn,
		0,
		map[any]any{},
		map[any]any{},
		map[any]any{},
		map[any]any{},
		map[any]any{},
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
		map[any]any{},
	)
	defBlk := nth(0, scan)
	crossM := nth(1, scan)
	spCrossM := nth(2, scan)
	callCrossM := nth(3, scan)
	arenaM := nth(4, scan)
	fixedM := nth(5, scan)
	spans := nth(6, scan)
	frList := nth(7, scan)
	spList := nth(8, scan)
	callList := nth(9, scan)
	clobList := nth(10, scan)
	aeList := nth(11, scan)
	fclobList := nth(12, scan)
	blkSpans := nth(13, scan)
	clobMap := xaAirRaBuildClobMap(target, spList, callList, clobList)
	csps := xaAirRaCspPositions(order, blks, blkSpans, nil)
	allowGcP := ((!(alVecRef(mfn, 4) == nil)) ||
		(!(alVecRef(mfn, 5) == nil)) ||
		(!(spList == nil)) ||
		(!(csps == nil)))
	ares := xaAirRaFastAssignSafe(
		vregs,
		0,
		alLen(vregs),
		target,
		crossM,
		spCrossM,
		callCrossM,
		arenaM,
		fixedM,
		spans,
		defBlk,
		clobMap,
		allowGcP,
		map[any]any{},
		0,
		0,
		map[any]any{},
		nil,
		map[any]any{},
	)
	ivs := nth(4, ares)
	ivinfo := []any{
		alSym("ra-ivinfo"),
		ivs,
		frList,
		spList,
		callList,
		clobList,
		aeList,
		blkSpans,
		map[any]any{},
		fclobList,
		csps,
	}
	return xaAirRaFinalizeFrameAndResOpts(
		alSym("fast"),
		mfn,
		target,
		order,
		ivinfo,
		ivs,
		nth(0, ares),
		nth(1, ares),
		nth(2, ares),
		nth(3, ares),
		nil,
		needMovesP,
	)
}

// Fast O(N) sandbox register allocator entry point with move-list generation enabled.
func xaAirRaAllocateFast(mfn any, target any) any {
	return xaAirRaAllocateFastOpts(mfn, target, true)
}

// Note: val in raw-slot is ONLY permitted when (not counted-p) (leaf/noalloc with zero safepoints & zero catch)
// Raw values (raw-int/fp/simd) crossing EITHER safepoint OR call may NEVER use scratch or fp!
func xaAirRaChkLocAllowedP(rk any, crossSp any, crossCall any, countedP any, loc any, target any) any {
	if alEq(rk, alSym("val")) {
		if alTruthy(xaAirRaGcSlotP(loc)) {
			return countedP
		} else if alTruthy(xaAirRaRawSlotP(loc)) {
			return (!alTruthy(countedP))
		} else if stringp(loc) {
			cls := xaAirRaTgtRegClass(target, loc)
			if alEq(cls, alSym("root")) {
				return true
			} else if alEq(cls, alSym("scratch")) {
				return ((!alTruthy(crossSp)) && (!alTruthy(crossCall)))
			} else {
				return nil
			}
		} else {
			return nil
		}
	} else if alEq(rk, alSym("raw-int")) {
		if alTruthy(xaAirRaRawSlotP(loc)) {
			return true
		} else if alTruthy(xaAirRaGcSlotP(loc)) {
			return nil
		} else if stringp(loc) {
			cls := xaAirRaTgtRegClass(target, loc)
			if alEq(cls, alSym("rawsave")) {
				return true
			} else if alEq(cls, alSym("root")) {
				return (!alTruthy(countedP))
			} else if alEq(cls, alSym("scratch")) {
				return ((!alTruthy(crossSp)) && (!alTruthy(crossCall)))
			} else {
				return nil
			}
		} else {
			return nil
		}
	} else if alEq(rk, alSym("fp")) {
		if alTruthy(xaAirRaRawSlotP(loc)) {
			return true
		} else if alTruthy(xaAirRaGcSlotP(loc)) {
			return nil
		} else if stringp(loc) {
			cls := xaAirRaTgtRegClass(target, loc)
			if alEq(cls, alSym("fpsave")) {
				return true
			} else if alEq(cls, alSym("fp")) {
				return ((!alTruthy(crossSp)) && (!alTruthy(crossCall)))
			} else {
				return nil
			}
		} else {
			return nil
		}
	} else if alEq(rk, alSym("simd")) {
		if alTruthy(xaAirRaRawSlotP(loc)) {
			return true
		} else if alTruthy(xaAirRaGcSlotP(loc)) {
			return nil
		} else if stringp(loc) {
			cls := xaAirRaTgtRegClass(target, loc)
			return (alEq(cls, alSym("fp")) && (!alTruthy(crossSp)) && (!alTruthy(crossCall)))
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Builds a set map of physical register names listed in `saved-roots` (unwrapping `(slot . reg)` pairs when counted).
func xaAirRaChkSavedRootsSet(savedRoots any, countedP any, m any) any {
	if (savedRoots == nil) {
		return m
	} else {
		it := alHead(savedRoots)
		r := func() any { if (alTruthy(countedP) && pairp(it)) { return alTail(it) }; return it }()
		return xaAirRaChkSavedRootsSet(alTail(savedRoots), countedP, alPut(m, r, true))
	}
}

// Verifies that every required callee-saved register (e.g. under `has-catch`) is present in the result's saved set.
func xaAirRaChkAllPresent(regs any, savedM any, label any, errs any) any {
	if (regs == nil) {
		return errs
	} else {
		r := alHead(regs)
		if (!(alHas(savedM, r))) {
			return xaAirRaChkAllPresent(
				alTail(regs),
				savedM,
				label,
				alCons(alCat(label, alCat(": missing saved reg ", r)), errs),
			)
		} else {
			return xaAirRaChkAllPresent(alTail(regs), savedM, label, errs)
		}
	}
}

// Verifies exact element-by-element agreement between the result's `loc-vec` and `loc-map`.
func xaAirRaChkLocVec(vregs any, i any, n any, locVec any, locMap any, errs any) any {
	if (i >= n) {
		return errs
	} else {
		vid := alVecRef(alVecRef(vregs, i), 0)
		mloc := alGet(locMap, vid)
		vloc := alVecRef(locVec, i)
		if alEqual(mloc, vloc) {
			return xaAirRaChkLocVec(vregs, alWrap((i + 1)), n, locVec, locMap, errs)
		} else {
			return xaAirRaChkLocVec(
				vregs,
				alWrap((i + 1)),
				n,
				locVec,
				locMap,
				alCons(alCat("loc-vec mismatch at index ", alStr(i)), errs),
			)
		}
	}
}

// Audits every interval for completeness, R1/R2 legality, must-spill, R4 callee-save/GC-slot bounds, clobbers, and overlap buckets.
func xaAirRaChkIvsLoop(ivs any, locMap any, target any, countedP any, kRoots any, nGcSlots any, savedRootM any, savedRawM any, savedFpM any, clobMap any, buckets any, rawSizes any, errs any) any {
	if (ivs == nil) {
		return []any{buckets, rawSizes, errs}
	} else {
		iv := alHead(ivs)
		vid := alVecRef(iv, 0)
		rk := xaAirRaRepKind(alVecRef(iv, 1))
		s := alVecRef(iv, 2)
		e := alVecRef(iv, 3)
		crossSp := alVecRef(iv, 4)
		crossCall := alVecRef(iv, 5)
		mustSpill := alVecRef(iv, 9)
		loc := alGet(locMap, vid)
		if (loc == nil) {
			return xaAirRaChkIvsLoop(
				alTail(ivs),
				locMap,
				target,
				countedP,
				kRoots,
				nGcSlots,
				savedRootM,
				savedRawM,
				savedFpM,
				clobMap,
				buckets,
				rawSizes,
				alCons(alCat("missing allocation for vreg ", alStr(vid)), errs),
			)
		} else {
			errs1 := func() any {
				if (stringp(loc) &&
					(alTruthy(xaAirRaTgtIsPinnedP(target, loc)) || alTruthy(xaAirRaTgtIsReservedP(target, loc)))) {
					return alCons(alCat("pinned/reserved reg assigned to vreg ", alCat(alStr(vid), alCat(": ", loc))), errs)
				} else {
					return errs
				}
			}()
			errs2 := func() any { if (!(alTruthy(xaAirRaChkLocAllowedP(rk, crossSp, crossCall, countedP, loc, target)))) { return alCons(alCat("R1/R2 violation on vreg ", alCat(alStr(vid), alCat(" loc=", formatSexp(loc)))), errs1) }; return errs1 }()
			errs3 := func() any { if (alTruthy(mustSpill) && (!alTruthy(xaAirRaAnySlotP(loc)))) { return alCons(alCat("catch handler live-in not spilled for vreg ", alStr(vid)), errs2) }; return errs2 }()
			errs4 := func() any {
				if stringp(loc) {
					if (alTruthy(xaAirRaTgtIsRootP(target, loc)) && (!(alHas(savedRootM, loc)))) {
						return alCons(alCat("R4 violation: used root reg not in saved-roots: ", loc), errs3)
					} else if (alTruthy(xaAirRaTgtIsRawsaveP(target, loc)) && (!(alHas(savedRawM, loc)))) {
						return alCons(alCat("used rawsave reg not in saved-rawsave: ", loc), errs3)
					} else if (alTruthy(xaAirRaTgtIsFpsaveP(target, loc)) && (!(alHas(savedFpM, loc)))) {
						return alCons(alCat("used fpsave reg not in saved-fpsave: ", loc), errs3)
					} else {
						return errs3
					}
				} else {
					return errs3
				}
			}()
			errs5 := func() any {
				if (alTruthy(xaAirRaGcSlotP(loc)) &&
					((!alTruthy(countedP)) || (nth(1, loc) < kRoots) || (nth(1, loc) >= nGcSlots))) {
					return alCons(alCat("R4 violation: gc-slot out of range or collides with saved-roots: ", formatSexp(loc)), errs4)
				} else {
					return errs4
				}
			}()
			errs6 := func() any { if (stringp(loc) && (s >= 0) && alTruthy(xaAirRaIvClobberedP(loc, iv, clobMap))) { return alCons(alCat("clobber violation on vreg ", alCat(alStr(vid), alCat(" reg=", loc))), errs5) }; return errs5 }()
			rawSizes1 := func() any {
				if alTruthy(xaAirRaRawSlotP(loc)) {
					slot := nth(1, loc)
					sz := func() any { if alEq(rk, alSym("simd")) { return 16 }; return 8 }()
					prevSz0 := alGet(rawSizes, slot)
					prevSz := func() any { if (prevSz0 == nil) { return 0 }; return prevSz0 }()
					if (sz > prevSz) {
						return alPut(rawSizes, slot, sz)
					} else {
						return rawSizes
					}
				} else {
					return rawSizes
				}
			}()
			buckets1 := func() any {
				if ((s >= 0) && (!stringp(loc))) {
					cur := alGet(buckets, loc)
					return alPut(buckets, loc, alCons(iv, cur))
				} else {
					return buckets
				}
			}()
			return xaAirRaChkIvsLoop(
				alTail(ivs),
				locMap,
				target,
				countedP,
				kRoots,
				nGcSlots,
				savedRootM,
				savedRawM,
				savedFpM,
				clobMap,
				buckets1,
				rawSizes1,
				errs6,
			)
		}
	}
}

// Checks a location's start-sorted interval list for any overlapping live intervals assigned to the same register or
// slot. The one tolerated touch: a block parameter starting exactly where an edge-copy source of it ends (`adj-m` holds
// `(param . source)` pairs), which shares the register by making that edge copy a self-move.
func xaAirRaChkBucketSorted(sortedIvs any, prevIv any, loc any, adjM any, errs any) any {
	if (sortedIvs == nil) {
		return errs
	} else {
		cur := alHead(sortedIvs)
		if ((!(prevIv == nil)) &&
			(alVecRef(cur, 2) <= alVecRef(prevIv, 3)) &&
			(!((alVecRef(cur, 2) == alVecRef(prevIv, 3)) &&
				alHas(adjM, alCons(alVecRef(cur, 0), alVecRef(prevIv, 0)))))) {
			return xaAirRaChkBucketSorted(
				alTail(sortedIvs),
				func() any { if (alVecRef(cur, 3) >= alVecRef(prevIv, 3)) { return cur }; return prevIv }(),
				loc,
				adjM,
				alCons(alCat("overlap at loc ", alCat(formatSexp(loc), alCat(" between vregs ", alCat(alStr(alVecRef(prevIv, 0)), alCat(" and ", alStr(alVecRef(cur, 0))))))), errs),
			)
		} else {
			return xaAirRaChkBucketSorted(
				alTail(sortedIvs),
				func() any { if ((prevIv == nil) || (alVecRef(cur, 3) >= alVecRef(prevIv, 3))) { return cur }; return prevIv }(),
				loc,
				adjM,
				errs,
			)
		}
	}
}

// Collects `(param . source)` pairs of every block's edge copies (self-copies skipped).
func xaAirRaChkAdjPairs(pairs any, m any) any {
	if (pairs == nil) {
		return m
	} else if (alHead(alHead(pairs)) == alTail(alHead(pairs))) {
		return xaAirRaChkAdjPairs(alTail(pairs), m)
	} else {
		return xaAirRaChkAdjPairs(
			alTail(pairs),
			alPut(m, alCons(alHead(alHead(pairs)), alTail(alHead(pairs))), true),
		)
	}
}

// Builds the `(param . source)` edge-copy pair set over all blocks.
func xaAirRaChkAdjBlks(blks any, i any, n any, m any) any {
	if (i >= n) {
		return m
	} else {
		return xaAirRaChkAdjBlks(blks, alWrap((i + 1)), n, xaAirRaChkAdjEcs(alVecRef(alVecRef(blks, i), 6), m))
	}
}

// Adds one block's edge-copy lists to the pair set.
func xaAirRaChkAdjEcs(ecs any, m any) any {
	if (ecs == nil) {
		return m
	} else {
		return xaAirRaChkAdjEcs(alTail(ecs), xaAirRaChkAdjPairs(nth(1, alHead(ecs)), m))
	}
}

// Runs non-overlap verification across every physical register and stack slot bucket.
func xaAirRaChkAllBuckets(keys any, buckets any, adjM any, errs any) any {
	if (keys == nil) {
		return errs
	} else {
		loc := alHead(keys)
		ivs := alGet(buckets, loc)
		sorted := xaAirRaSort(ivs, alSym("iv-start"))
		errs1 := xaAirRaChkBucketSorted(sorted, nil, loc, adjM, errs)
		return xaAirRaChkAllBuckets(alTail(keys), buckets, adjM, errs1)
	}
}

// Verifies that counted-frame `saved-roots` occupy contiguous GC slot indices `0..k-1` in order.
func xaAirRaChkSavedRootSlotsOrder(savedRoots any, idx any, errs any) any {
	if (savedRoots == nil) {
		return errs
	} else {
		it := alHead(savedRoots)
		if (pairp(it) && (alHead(it) == idx)) {
			return xaAirRaChkSavedRootSlotsOrder(alTail(savedRoots), alWrap((idx + 1)), errs)
		} else {
			return xaAirRaChkSavedRootSlotsOrder(
				alTail(savedRoots),
				alWrap((idx + 1)),
				alCons(alCat("R4 violation: saved-root slot mismatch at index ", alStr(idx)), errs),
			)
		}
	}
}

// Verifies that every pre/post move emitted inside a live hardware condition-flag range is marked `mov-noflags`.
func xaAirRaChkMovesFlags(moves any, flagRanges any, errs any) any {
	if (moves == nil) {
		return errs
	} else {
		mv := alHead(moves)
		pos := nth(0, mv)
		kind := nth(2, mv)
		inFlFlag := nth(5, mv)
		flav := nth(6, mv)
		isPre := (alEq(kind, alSym("reload")) || alEq(kind, alSym("fixup-in")) || alEq(kind, alSym("tied-copy")))
		needNoflags := func() any { if alTruthy(isPre) { return xaAirRaInFlagPreP(pos, flagRanges) }; return xaAirRaInFlagPostP(pos, flagRanges) }()
		if (alTruthy(needNoflags) && ((!alTruthy(inFlFlag)) || (!(alEq(flav, alSym("mov-noflags")))))) {
			return xaAirRaChkMovesFlags(
				alTail(moves),
				flagRanges,
				alCons(alCat("flag-liveness violation at pos ", alStr(pos)), errs),
			)
		} else {
			return xaAirRaChkMovesFlags(alTail(moves), flagRanges, errs)
		}
	}
}

// Reports any MIR instruction recorded as illegally clobbering hardware flags inside an open flag-live range.
func xaAirRaChkFlagClobs(fclobs any, errs any) any {
	if (fclobs == nil) {
		return errs
	} else {
		return xaAirRaChkFlagClobs(
			alTail(fclobs),
			alCons(alCat("flag-clobbering MIR op inside flag-live range at pos ", alStr(alHead(fclobs))), errs),
		)
	}
}

// Index moves by (list pos vid kind) for O(1) lookup of fixup-in / fixup-out / tied-copy
func xaAirRaChkIndexMoves(moves any, m any) any {
	if (moves == nil) {
		return m
	} else {
		mv := alHead(moves)
		k := []any{nth(0, mv), nth(1, mv), nth(2, mv)}
		return xaAirRaChkIndexMoves(alTail(moves), alPut(m, k, mv))
	}
}

// Verifies that every fixed-register use constraint is either directly satisfied or backed by a matching `fixup-in` move.
func xaAirRaChkInstUsesCon(uses any, ipos any, locMap any, mvMap any, errs any) any {
	if (uses == nil) {
		return errs
	} else {
		u := alHead(uses)
		vid := alVecRef(u, 1)
		con := alVecRef(u, 2)
		if (pairp(con) && alEq(alHead(con), alSym("fixed"))) {
			preg := nth(1, con)
			loc := alGet(locMap, vid)
			if alEqual(loc, preg) {
				return xaAirRaChkInstUsesCon(alTail(uses), ipos, locMap, mvMap, errs)
			} else {
				mv := alGet(mvMap, []any{ipos, vid, alSym("fixup-in")})
				if ((!(mv == nil)) && alEqual(nth(3, mv), preg) && alEqual(nth(4, mv), loc)) {
					return xaAirRaChkInstUsesCon(alTail(uses), ipos, locMap, mvMap, errs)
				} else {
					return xaAirRaChkInstUsesCon(
						alTail(uses),
						ipos,
						locMap,
						mvMap,
						alCons(alCat("fixed use constraint unlowered for vreg ", alCat(alStr(vid), alCat(" at pos ", alStr(ipos)))), errs),
					)
				}
			}
		} else {
			return xaAirRaChkInstUsesCon(alTail(uses), ipos, locMap, mvMap, errs)
		}
	}
}

// Verifies that every fixed or tied def constraint is either directly satisfied or backed by a matching `fixup-out`/`tied-copy` move.
func xaAirRaChkInstDefsCon(defs any, uses any, ipos any, locMap any, mvMap any, errs any) any {
	if (defs == nil) {
		return errs
	} else {
		d := alHead(defs)
		dvid := alVecRef(d, 1)
		con := alVecRef(d, 2)
		dpos := func() any { if alEq(con, alSym("early")) { return ipos }; return alWrap((ipos + 1)) }()
		dloc := alGet(locMap, dvid)
		if (pairp(con) && alEq(alHead(con), alSym("fixed"))) {
			preg := nth(1, con)
			if alEqual(dloc, preg) {
				return xaAirRaChkInstDefsCon(alTail(defs), uses, ipos, locMap, mvMap, errs)
			} else {
				mv := alGet(mvMap, []any{dpos, dvid, alSym("fixup-out")})
				if ((!(mv == nil)) && alEqual(nth(3, mv), dloc) && alEqual(nth(4, mv), preg)) {
					return xaAirRaChkInstDefsCon(alTail(defs), uses, ipos, locMap, mvMap, errs)
				} else {
					return xaAirRaChkInstDefsCon(
						alTail(defs),
						uses,
						ipos,
						locMap,
						mvMap,
						alCons(alCat("fixed def constraint unlowered for vreg ", alCat(alStr(dvid), alCat(" at pos ", alStr(dpos)))), errs),
					)
				}
			}
		} else if (pairp(con) && alEq(alHead(con), alSym("tied")) && pairp(alTail(con))) {
			uidx := nth(1, con)
			if (numberp(uidx) && (uidx >= 0) && (uidx < xaListLen(uses))) {
				uvid := alVecRef(nth(uidx, uses), 1)
				uloc := alGet(locMap, uvid)
				if alEqual(dloc, uloc) {
					return xaAirRaChkInstDefsCon(alTail(defs), uses, ipos, locMap, mvMap, errs)
				} else {
					mv := alGet(mvMap, []any{ipos, dvid, alSym("tied-copy")})
					if ((!(mv == nil)) && alEqual(nth(3, mv), dloc) && alEqual(nth(4, mv), uloc)) {
						return xaAirRaChkInstDefsCon(alTail(defs), uses, ipos, locMap, mvMap, errs)
					} else {
						return xaAirRaChkInstDefsCon(
							alTail(defs),
							uses,
							ipos,
							locMap,
							mvMap,
							alCons(alCat("tied def constraint unlowered for vreg ", alCat(alStr(dvid), alCat(" at pos ", alStr(ipos)))), errs),
						)
					}
				}
			} else {
				return xaAirRaChkInstDefsCon(alTail(defs), uses, ipos, locMap, mvMap, errs)
			}
		} else {
			return xaAirRaChkInstDefsCon(alTail(defs), uses, ipos, locMap, mvMap, errs)
		}
	}
}

// Audits operand constraint satisfaction across every instruction in one basic block.
func xaAirRaChkConstraintsInsts(minsts any, i any, n any, bstart any, locMap any, mvMap any, errs any) any {
	if (i >= n) {
		return errs
	} else {
		ipos := alWrap((bstart + alWrap((2 * alWrap((i + 1))))))
		mi := alVecRef(minsts, i)
		uses := alVecRef(mi, 1)
		defs := alVecRef(mi, 2)
		__th_1 := errs
		__th_2 := xaAirRaChkInstUsesCon(uses, ipos, locMap, mvMap, __th_1)
		__th_3 := xaAirRaChkInstDefsCon(defs, uses, ipos, locMap, mvMap, __th_2)
		return xaAirRaChkConstraintsInsts(minsts, alWrap((i + 1)), n, bstart, locMap, mvMap, __th_3)
	}
}

// Audits operand constraint lowering across all blocks in RPO order.
func xaAirRaChkConstraintsBlks(blks any, ord any, blkSpans any, locMap any, mvMap any, errs any) any {
	if (ord == nil) {
		return errs
	} else {
		bid := alHead(ord)
		blk := alVecRef(blks, bid)
		bh := alGet(blkSpans, bid)
		bstart := func() any { if (bh == nil) { return 0 }; return alHead(bh) }()
		minsts := alVecRef(blk, 4)
		return xaAirRaChkConstraintsBlks(
			blks,
			alTail(ord),
			blkSpans,
			locMap,
			mvMap,
			xaAirRaChkConstraintsInsts(minsts, 0, alLen(minsts), bstart, locMap, mvMap, errs),
		)
	}
}

// Looks up the scrub-plan entry corresponding to an `h.arena.exit` linear position.
func xaAirRaChkAeFind(aePos any, scrubPlan any) any {
	if (scrubPlan == nil) {
		return nil
	} else if (nth(0, alHead(scrubPlan)) == aePos) {
		return alHead(scrubPlan)
	} else {
		return xaAirRaChkAeFind(aePos, alTail(scrubPlan))
	}
}

// Reports any dead arena-born root location omitted from an `h.arena.exit` scrub list.
func xaAirRaChkAeMissing(expected any, scrubM any, aePos any, errs any) any {
	if (expected == nil) {
		return errs
	} else {
		loc := alHead(expected)
		if (!(alHas(scrubM, loc))) {
			return xaAirRaChkAeMissing(
				alTail(expected),
				scrubM,
				aePos,
				alCons(alCat("arena-exit scrub missing loc ", alCat(formatSexp(loc), alCat(" at pos ", alStr(aePos)))), errs),
			)
		} else {
			return xaAirRaChkAeMissing(alTail(expected), scrubM, aePos, errs)
		}
	}
}

// Reports any `h.arena.exit` scrub entry that would erroneously overwrite a value still live across the exit.
func xaAirRaChkAeLive(scrubLocs any, liveLocs any, aePos any, errs any) any {
	if (scrubLocs == nil) {
		return errs
	} else {
		loc := alHead(scrubLocs)
		if alHas(liveLocs, loc) {
			return xaAirRaChkAeLive(
				alTail(scrubLocs),
				liveLocs,
				aePos,
				alCons(alCat("arena-exit scrub overwrites live loc ", alCat(formatSexp(loc), alCat(" at pos ", alStr(aePos)))), errs),
			)
		} else {
			return xaAirRaChkAeLive(alTail(scrubLocs), liveLocs, aePos, errs)
		}
	}
}

// Verifies each `h.catch.enter` handler edge from `bid` agrees with the handler block's entry arena stack.
func xaAirRaChkArenaHEdges(hEdges any, bid any, nblks any, arenaIn any, errs any) any {
	if (hEdges == nil) {
		return errs
	} else {
		he := alHead(hEdges)
		hid := nth(0, he)
		hStk := nth(1, he)
		if ((hid >= 0) &&
			(hid < nblks) &&
			((!(alHas(arenaIn, hid))) || (!(alEqual(alGet(arenaIn, hid), hStk))))) {
			return xaAirRaChkArenaHEdges(
				alTail(hEdges),
				bid,
				nblks,
				arenaIn,
				alCons(alCat("arena-cfg handler stack mismatch from block ", alCat(alStr(bid), alCat(" to ", alStr(hid)))), errs),
			)
		} else {
			return xaAirRaChkArenaHEdges(alTail(hEdges), bid, nblks, arenaIn, errs)
		}
	}
}

// Verifies every normal successor edge from `bid` (xa-air-ra-mblk-norm-succs) agrees with `out-stk` on its target's
// entry arena stack, a jump into a handler included; abnormal catch edges are left to xa-air-ra-chk-arena-h-edges.
func xaAirRaChkArenaSuccEdges(succs any, bid any, outStk any, nblks any, arenaIn any, errs any) any {
	if (succs == nil) {
		return errs
	} else {
		s := alHead(succs)
		if ((s >= 0) && (s < nblks) && ((!(alHas(arenaIn, s))) || (!(alEqual(alGet(arenaIn, s), outStk))))) {
			return xaAirRaChkArenaSuccEdges(
				alTail(succs),
				bid,
				outStk,
				nblks,
				arenaIn,
				alCons(alCat("arena-cfg edge stack mismatch from block ", alCat(alStr(bid), alCat(" to ", alStr(s)))), errs),
			)
		} else {
			return xaAirRaChkArenaSuccEdges(alTail(succs), bid, outStk, nblks, arenaIn, errs)
		}
	}
}

// Walks reachable blocks in `ord` to confirm every normal and `h.catch.enter` edge agrees on arena-region stacks.
func xaAirRaChkArenaCfgBlks(ord any, blks any, nblks any, idMap any, arenaIn any, cstkIn any, errs any) any {
	if (ord == nil) {
		return errs
	} else {
		bid := alHead(ord)
		if (!(alHas(arenaIn, bid))) {
			return xaAirRaChkArenaCfgBlks(alTail(ord), blks, nblks, idMap, arenaIn, cstkIn, errs)
		} else {
			blk := alVecRef(blks, bid)
			minsts := xaAirRaMblkMinsts(blk)
			step := xaAirRaArenaBlkStep(
				minsts,
				0,
				alLen(minsts),
				bid,
				idMap,
				alGet(arenaIn, bid),
				alGet(cstkIn, bid),
				xaAirRaMblkCatchEnters(blk),
				nil,
			)
			__th_1 := errs
			__th_2 := xaAirRaChkArenaHEdges(alVecRef(step, 2), bid, nblks, arenaIn, __th_1)
			__th_3 := xaAirRaChkArenaSuccEdges(
				xaAirRaMblkNormSuccs(blk),
				bid,
				alVecRef(step, 0),
				nblks,
				arenaIn,
				__th_2,
			)
			return xaAirRaChkArenaCfgBlks(alTail(ord), blks, nblks, idMap, arenaIn, cstkIn, __th_3)
		}
	}
}

// Independent region-based scrub verification
// Recomputes expected arena-exit scrub sets from the checker's precise live locations (`ae-m`: ae-pos -> locations of
// val vregs live across it) and checks every exit for missing scrubs and live-value clobbers.
func xaAirRaChkArenaExits(aeList any, scrubPlan any, ivs any, locMap any, target any, aeM any, errs any) any {
	if (aeList == nil) {
		return errs
	} else {
		ae := alHead(aeList)
		aePos := nth(0, ae)
		resVids := nth(1, ae)
		closingRid := nth(2, ae)
		lm0 := alGet(aeM, aePos)
		liveLocs := func() any { if (lm0 == nil) { return map[any]any{} }; return lm0 }()
		expected := xaAirRaScrubLocsForAe(ivs, closingRid, resVids, liveLocs, locMap, target, map[any]any{}, nil)
		entry := xaAirRaChkAeFind(aePos, scrubPlan)
		if (entry == nil) {
			return xaAirRaChkArenaExits(
				alTail(aeList),
				scrubPlan,
				ivs,
				locMap,
				target,
				aeM,
				alCons(alCat("missing scrub-plan entry for arena-exit at pos ", alStr(aePos)), errs),
			)
		} else {
			slocs := nth(1, entry)
			sm := xaAirRaWlSetLoop(slocs, map[any]any{})
			__th_1 := errs
			__th_2 := xaAirRaChkAeMissing(expected, sm, aePos, __th_1)
			__th_3 := xaAirRaChkAeLive(slocs, liveLocs, aePos, __th_2)
			return xaAirRaChkArenaExits(alTail(aeList), scrubPlan, ivs, locMap, target, aeM, __th_3)
		}
	}
}

// Verifies that a sequentialized parallel-copy move list contains zero illegal memory-to-memory moves.
func xaAirRaChkParcopyMovs(movs any, errs any) any {
	if (movs == nil) {
		return errs
	} else {
		m := alHead(movs)
		if (pairp(m) &&
			alEq(alHead(m), alSym("mov")) &&
			alTruthy(xaAirRaParcopySlotP(nth(1, m))) &&
			alTruthy(xaAirRaParcopySlotP(nth(2, m)))) {
			return xaAirRaChkParcopyMovs(alTail(movs), alCons("parcopy emitted illegal mem-to-mem mov", errs))
		} else {
			return xaAirRaChkParcopyMovs(alTail(movs), errs)
		}
	}
}

// Audits all resolved edge parallel copies for resolver errors and forbidden memory-to-memory moves.
func xaAirRaChkParcopies(pcs any, errs any) any {
	if (pcs == nil) {
		return errs
	} else {
		movs := nth(2, alHead(pcs))
		if (pairp(movs) && alEq(alHead(movs), alSym("err"))) {
			return xaAirRaChkParcopies(alTail(pcs), alCons(alCat("parcopy error: ", nth(1, movs)), errs))
		} else {
			return xaAirRaChkParcopies(alTail(pcs), xaAirRaChkParcopyMovs(movs, errs))
		}
	}
}

// Tallies 16-byte SIMD vs 8-byte scalar raw slots observed by the checker to independently validate `raw-bytes`.
func xaAirRaChkSumRawSizes(keys XaAirRaIset, rawSizes XaAirRaIntMap, n16 int64, n8 int64) XaAirRaIntPair {
	if (keys == nil) {
		return alCons(n16, n8)
	} else {
		sz := alGet(rawSizes, alHead(keys))
		if (sz > 8) {
			return xaAirRaChkSumRawSizes(alTail(keys), rawSizes, alWrap((n16 + 1)), n8)
		} else {
			return xaAirRaChkSumRawSizes(alTail(keys), rawSizes, n16, alWrap((n8 + 1)))
		}
	}
}

// True when save-plan entries `ents` hold a `(loc save-loc rk)` pair saving register `loc` with kind `rk`.
func xaAirRaChkPlanHasP(ents any, loc any, rk any) any {
	if (ents == nil) {
		return nil
	} else if (alEqual(nth(0, alHead(ents)), loc) && alEq(nth(2, alHead(ents)), rk)) {
		return true
	} else {
		return xaAirRaChkPlanHasP(alTail(ents), loc, rk)
	}
}

// Checks the vregs live across one checker-visited instruction (independent of the interval builder): across a call
// or safepoint they need a location legal there (R1/R2 rules with both crossing flags set); across a cold safepoint a
// caller-saved register must be saved by the plan (never a SIMD value); and no clobbered register may hold them.
func xaAirRaChkPreciseVids(vids any, defs any, spP any, callP any, cspP any, clobs any, ents any, locMap any, vrepM any, target any, countedP any, ipos any, errs any) any {
	if (vids == nil) {
		return errs
	} else {
		vid := alHead(vids)
		loc := alGet(locMap, vid)
		rk := xaAirRaRepKind(alGet(vrepM, vid))
		csaveP := alAnd(
			cspP,
			func() any {
				return alAnd(
					stringp(loc),
					func() any {
						return alOr(xaAirRaTgtIsScratchP(target, loc), func() any { return xaAirRaTgtIsFpP(target, loc) })
					},
				)
			},
		)
		errs1 := func() any {
			if ((loc == nil) || alHas(defs, vid)) {
				return errs
			} else if ((alTruthy(spP) || alTruthy(callP) || (alTruthy(cspP) && (!alTruthy(csaveP)))) &&
				(!(alTruthy(xaAirRaChkLocAllowedP(rk, alOr(spP, func() any { return cspP }), callP, countedP, loc, target))))) {
				return alCons(alCat("live-across violation on vreg ", alCat(alStr(vid), alCat(" loc=", alCat(formatSexp(loc), alCat(" at pos ", alStr(ipos)))))), errs)
			} else if (stringp(loc) && alTruthy(xaAirRaInListP(loc, clobs))) {
				return alCons(alCat("live-across clobber of vreg ", alCat(alStr(vid), alCat(" reg=", alCat(loc, alCat(" at pos ", alStr(ipos)))))), errs)
			} else if (alTruthy(csaveP) &&
				(alEq(rk, alSym("simd")) || (!(alTruthy(xaAirRaChkPlanHasP(ents, loc, rk)))))) {
				return alCons(alCat("cold-safepoint save missing for vreg ", alCat(alStr(vid), alCat(" reg=", alCat(loc, alCat(" at pos ", alStr(ipos)))))), errs)
			} else {
				return errs
			}
		}()
		return xaAirRaChkPreciseVids(
			alTail(vids),
			defs,
			spP,
			callP,
			cspP,
			clobs,
			ents,
			locMap,
			vrepM,
			target,
			countedP,
			ipos,
			errs1,
		)
	}
}

// Removes the vregs of `opnds` from the live set map.
func xaAirRaChkLiveKill(opnds any, live any) any {
	if (opnds == nil) {
		return live
	} else {
		return xaAirRaChkLiveKill(alTail(opnds), alDel(live, alVecRef(alHead(opnds), 1)))
	}
}

// Adds the vregs of `opnds` to the live set map.
func xaAirRaChkLiveGen(opnds any, live any) any {
	if (opnds == nil) {
		return live
	} else {
		return xaAirRaChkLiveGen(alTail(opnds), alPut(live, alVecRef(alHead(opnds), 1), true))
	}
}

// Checker definition counts: adds one definition to the count of every operand vreg in `opnds`.
func xaAirRaChkCcCountOpnds(opnds any, m any) any {
	if (opnds == nil) {
		return m
	} else {
		v := alVecRef(alHead(opnds), 1)
		c := alGet(m, v)
		return xaAirRaChkCcCountOpnds(
			alTail(opnds),
			alPut(m, v, func() any { if (c == nil) { return 1 }; return alWrap((c + 1)) }()),
		)
	}
}

// Adds one definition to the count of every vreg in `vids` (block parameters).
func xaAirRaChkCcCountVids(vids any, m any) any {
	if (vids == nil) {
		return m
	} else {
		c := alGet(m, alHead(vids))
		return xaAirRaChkCcCountVids(
			alTail(vids),
			alPut(m, alHead(vids), func() any { if (c == nil) { return 1 }; return alWrap((c + 1)) }()),
		)
	}
}

// Definition counts of minsts[i..n).
func xaAirRaChkCcCountInsts(minsts any, i any, n any, m any) any {
	if (i >= n) {
		return m
	} else {
		return xaAirRaChkCcCountInsts(
			minsts,
			alWrap((i + 1)),
			n,
			xaAirRaChkCcCountOpnds(alVecRef(alVecRef(minsts, i), 2), m),
		)
	}
}

// Checker copy classes, computed independently of the allocator: definition counts over the blocks of the linear
// order `ord` (the blocks the allocator numbers).
func xaAirRaChkCcCount(ord any, blks any, m any) any {
	if (ord == nil) {
		return m
	} else {
		blk := alVecRef(blks, alHead(ord))
		return xaAirRaChkCcCount(
			alTail(ord),
			blks,
			xaAirRaChkCcCountInsts(
				alVecRef(blk, 4),
				0,
				alLen(alVecRef(blk, 4)),
				xaAirRaChkCcCountVids(alVecRef(blk, 3), m),
			),
		)
	}
}

// Direct sources `d -> u` of the pure copies (one def, one use, both vregs defined exactly once) in minsts[i..n).
func xaAirRaChkCcSrcInsts(minsts any, i any, n any, cnt any, m any) any {
	if (i >= n) {
		return m
	} else {
		mi := alVecRef(minsts, i)
		defs := alVecRef(mi, 2)
		uses := alVecRef(mi, 1)
		d := func() any { if (pairp(defs) && (alTail(defs) == nil)) { return alVecRef(alHead(defs), 1) }; return nil }()
		u := func() any { if (pairp(uses) && (alTail(uses) == nil)) { return alVecRef(alHead(uses), 1) }; return nil }()
		return xaAirRaChkCcSrcInsts(
			minsts,
			alWrap((i + 1)),
			n,
			cnt,
			func() any {
				if ((!(d == nil)) &&
					(!(u == nil)) &&
					(!(d == u)) &&
					alEqual(alGet(cnt, d), 1) &&
					alEqual(alGet(cnt, u), 1) &&
					alTruthy(xaAirRaCopyOpP(alVecRef(mi, 0)))) {
					return alPut(m, d, u)
				} else {
					return m
				}
			}(),
		)
	}
}

// Direct copy sources over the blocks of `ord`.
func xaAirRaChkCcSrc(ord any, blks any, cnt any, m any) any {
	if (ord == nil) {
		return m
	} else {
		minsts := alVecRef(alVecRef(blks, alHead(ord)), 4)
		return xaAirRaChkCcSrc(alTail(ord), blks, cnt, xaAirRaChkCcSrcInsts(minsts, 0, alLen(minsts), cnt, m))
	}
}

// Follows copy sources from `v` to the class root (at most `k` hops; past that the copy `v0` is its own class).
func xaAirRaChkCcFollow(v0 any, v any, src any, k any) any {
	u := alGet(src, v)
	if (u == nil) {
		return v
	} else if (k <= 0) {
		return v0
	} else {
		return xaAirRaChkCcFollow(v0, u, src, alWrap((k - 1)))
	}
}

// Root map `vid -> root` for every copy in `ds`.
func xaAirRaChkCcRootsLoop(ds any, src any, m any) any {
	if (ds == nil) {
		return m
	} else {
		return xaAirRaChkCcRootsLoop(
			alTail(ds),
			src,
			alPut(m, alHead(ds), xaAirRaChkCcFollow(alHead(ds), alHead(ds), src, 64)),
		)
	}
}

// The checker's copy-class root map of `mfn` over its linear block order `ord`.
func xaAirRaChkCcRoots(mfn any, ord any) any {
	blks := alVecRef(mfn, 3)
	src := xaAirRaChkCcSrc(ord, blks, xaAirRaChkCcCount(ord, blks, map[any]any{}), map[any]any{})
	return xaAirRaChkCcRootsLoop(mapKeys(src), src, map[any]any{})
}

// Copy class of `v` (its root, or itself).
func xaAirRaChkCls(v any, ccm any) any {
	r := alGet(ccm, v)
	if (r == nil) {
		return v
	} else {
		return r
	}
}

// A vreg among `ws` other than `v` that is live, not defined by the instruction and of another copy class, or nil.
func xaAirRaChkOccFoe(ws any, v any, cls any, live any, dset any, ccm any) any {
	if (ws == nil) {
		return nil
	} else if ((!(alHead(ws) == v)) &&
		alHas(live, alHead(ws)) &&
		(!(alHas(dset, alHead(ws)))) &&
		(!(xaAirRaChkCls(alHead(ws), ccm) == cls))) {
		return alHead(ws)
	} else {
		return xaAirRaChkOccFoe(alTail(ws), v, cls, live, dset, ccm)
	}
}

// Number of live vregs among `ws`.
func xaAirRaChkLiveCount(ws any, live any, k any) any {
	if (ws == nil) {
		return k
	} else if alHas(live, alHead(ws)) {
		return xaAirRaChkLiveCount(alTail(ws), live, alWrap((k + 1)))
	} else {
		return xaAirRaChkLiveCount(alTail(ws), live, k)
	}
}

// Reports defs whose location holds another vreg (of another copy class) live after the instruction, or another def's
// location.
func xaAirRaChkDefInterf(defs any, dset any, live any, occ any, locMap any, ccm any, seen any, ipos any, errs any) any {
	if (defs == nil) {
		return errs
	} else {
		d := alVecRef(alHead(defs), 1)
		loc := alGet(locMap, d)
		w := func() any { if (loc == nil) { return nil }; return xaAirRaChkOccFoe(alGet(occ, loc), d, xaAirRaChkCls(d, ccm), live, dset, ccm) }()
		errs1 := func() any {
			if (loc == nil) {
				return errs
			} else if alHas(seen, loc) {
				return alCons(alCat("interference: two defs share ", alCat(formatSexp(loc), alCat(" at pos ", alStr(ipos)))), errs)
			} else if (!(w == nil)) {
				return alCons(alCat("interference: def of vreg ", alCat(alStr(d), alCat(" overwrites live vreg ", alCat(alStr(w), alCat(" in ", alCat(formatSexp(loc), alCat(" at pos ", alStr(ipos)))))))), errs)
			} else {
				return errs
			}
		}()
		return xaAirRaChkDefInterf(
			alTail(defs),
			dset,
			live,
			occ,
			locMap,
			ccm,
			func() any { if (loc == nil) { return seen }; return alPut(seen, loc, true) }(),
			ipos,
			errs1,
		)
	}
}

// Reports an early-clobber def sharing the location of another vreg the same instruction reads.
func xaAirRaChkEarlyUses(d any, dloc any, uses any, locMap any, ipos any, errs any) any {
	if (uses == nil) {
		return errs
	} else if ((!(alVecRef(alHead(uses), 1) == d)) && alEqual(alGet(locMap, alVecRef(alHead(uses), 1)), dloc)) {
		return xaAirRaChkEarlyUses(
			d,
			dloc,
			alTail(uses),
			locMap,
			ipos,
			alCons(alCat("interference: early-clobber def of vreg ", alCat(alStr(d), alCat(" shares a use location at pos ", alStr(ipos)))), errs),
		)
	} else {
		return xaAirRaChkEarlyUses(d, dloc, alTail(uses), locMap, ipos, errs)
	}
}

// Applies xa-air-ra-chk-early-uses to every early-clobber def.
func xaAirRaChkEarlyInterf(defs any, uses any, locMap any, ipos any, errs any) any {
	if (defs == nil) {
		return errs
	} else {
		return xaAirRaChkEarlyInterf(
			alTail(defs),
			uses,
			locMap,
			ipos,
			func() any {
				if (alEq(alVecRef(alHead(defs), 2), alSym("early")) &&
					(!(alGet(locMap, alVecRef(alHead(defs), 1)) == nil))) {
					return xaAirRaChkEarlyUses(
						alVecRef(alHead(defs), 1),
						alGet(locMap, alVecRef(alHead(defs), 1)),
						uses,
						locMap,
						ipos,
						errs,
					)
				} else {
					return errs
				}
			}(),
		)
	}
}

// List `ws` without `v`.
func xaAirRaChkListDrop(ws any, v any, acc any) any {
	if (ws == nil) {
		return acc
	} else if (alHead(ws) == v) {
		return xaAirRaChkListDrop(alTail(ws), v, acc)
	} else {
		return xaAirRaChkListDrop(alTail(ws), v, alCons(alHead(ws), acc))
	}
}

// Removes defs from the location occupancy map (going backward a def ends its vreg's liveness).
func xaAirRaChkOccKill(defs any, occ any, locMap any) any {
	if (defs == nil) {
		return occ
	} else {
		d := alVecRef(alHead(defs), 1)
		loc := alGet(locMap, d)
		ws := func() any { if (loc == nil) { return nil }; return alGet(occ, loc) }()
		return xaAirRaChkOccKill(
			alTail(defs),
			func() any {
				if (ws == nil) {
					return occ
				} else {
					ws1 := xaAirRaChkListDrop(ws, d, nil)
					if (ws1 == nil) {
						return alDel(occ, loc)
					} else {
						return alPut(occ, loc, ws1)
					}
				}
			}(),
			locMap,
		)
	}
}

// Adds the vregs of `vids` (now live) to the occupancy map, reporting a location already held by a live vreg of another
// copy class; returns `(occ . errs)`.
func xaAirRaChkOccGen(vids any, live any, occ any, locMap any, ccm any, ipos any, errs any) any {
	if (vids == nil) {
		return alCons(occ, errs)
	} else {
		v := alHead(vids)
		loc := alGet(locMap, v)
		if (loc == nil) {
			return xaAirRaChkOccGen(alTail(vids), live, occ, locMap, ccm, ipos, errs)
		} else {
			ws := alGet(occ, loc)
			w := xaAirRaChkOccFoe(ws, v, xaAirRaChkCls(v, ccm), live, map[any]any{}, ccm)
			occ1 := func() any { if alTruthy(xaAirRaInListP(v, ws)) { return occ }; return alPut(occ, loc, alCons(v, ws)) }()
			return xaAirRaChkOccGen(
				alTail(vids),
				live,
				occ1,
				locMap,
				ccm,
				ipos,
				func() any { if (w == nil) { return errs }; return alCons(alCat("interference: live vregs ", alCat(alStr(w), alCat(" and ", alCat(alStr(v), alCat(" share ", alCat(formatSexp(loc), alCat(" at pos ", alStr(ipos)))))))), errs) }(),
			)
		}
	}
}

// Use-operand vreg IDs of `opnds`.
func xaAirRaChkOpndVids(opnds any, acc any) any {
	if (opnds == nil) {
		return acc
	} else {
		return xaAirRaChkOpndVids(alTail(opnds), alCons(alVecRef(alHead(opnds), 1), acc))
	}
}

// Reports block parameters sharing a location with each other or with another vreg live at the block start.
func xaAirRaChkParamInterf(params any, live any, occ any, locMap any, ccm any, seen any, bstart any, errs any) any {
	if (params == nil) {
		return errs
	} else {
		p := alHead(params)
		loc := alGet(locMap, p)
		w := func() any { if (loc == nil) { return nil }; return xaAirRaChkOccFoe(alGet(occ, loc), p, -1, live, map[any]any{}, ccm) }()
		errs1 := func() any {
			if (loc == nil) {
				return errs
			} else if alHas(seen, loc) {
				return alCons(alCat("interference: two block parameters share ", alCat(formatSexp(loc), alCat(" at pos ", alStr(bstart)))), errs)
			} else if (!(w == nil)) {
				return alCons(alCat("interference: block parameter ", alCat(alStr(p), alCat(" overwrites live vreg ", alCat(alStr(w), alCat(" in ", alCat(formatSexp(loc), alCat(" at pos ", alStr(bstart)))))))), errs)
			} else {
				return errs
			}
		}()
		return xaAirRaChkParamInterf(
			alTail(params),
			live,
			occ,
			locMap,
			ccm,
			func() any { if (loc == nil) { return seen }; return alPut(seen, loc, true) }(),
			bstart,
			errs1,
		)
	}
}

// Reports locations holding two live vregs (pure copies of one value) across a call, safepoint, cold safepoint or
// clobbering instruction, where save plans, scrubs and GC root updates assume one vreg per location.
func xaAirRaChkColoc(vids any, live any, occ any, locMap any, ipos any, errs any) any {
	if (vids == nil) {
		return errs
	} else {
		loc := alGet(locMap, alHead(vids))
		return xaAirRaChkColoc(
			alTail(vids),
			live,
			occ,
			locMap,
			ipos,
			func() any { if ((!(loc == nil)) && (xaAirRaChkLiveCount(alGet(occ, loc), live, 0) > 1)) { return alCons(alCat("interference: co-located copies live across pos ", alCat(alStr(ipos), alCat(" in ", formatSexp(loc)))), errs) }; return errs }(),
		)
	}
}

// Checks one cold safepoint's save entries `((reg save-loc rk) ...)`: each register saved once and holding exactly one
// vreg live across the instruction (live after, not defined by it), of kind `rk`, so no save slot gets a stale value.
func xaAirRaChkPlanEnts(ents any, dset any, live any, occ any, vrepM any, seen any, ipos any, errs any) any {
	if (ents == nil) {
		return errs
	} else {
		reg := nth(0, alHead(ents))
		rk := nth(2, alHead(ents))
		ws := alGet(occ, reg)
		w := func() any { if pairp(ws) { return alHead(ws) }; return nil }()
		bad := func() any {
			if alHas(seen, reg) {
				return "register saved twice"
			} else if ((w == nil) || (!(alTail(ws) == nil)) || (!(alHas(live, w))) || alHas(dset, w)) {
				return "saved register holds no single live-across vreg"
			} else if (!(alEq(xaAirRaRepKind(alGet(vrepM, w)), rk))) {
				return "save kind differs from the live vreg's"
			} else {
				return nil
			}
		}()
		return xaAirRaChkPlanEnts(
			alTail(ents),
			dset,
			live,
			occ,
			vrepM,
			alPut(seen, reg, true),
			ipos,
			func() any { if (bad == nil) { return errs }; return alCons(alCat("cold-safepoint plan: ", alCat(bad, alCat(" (", alCat(alStr(reg), alCat(") at pos ", alStr(ipos)))))), errs) }(),
		)
	}
}

// Locations of the `val` vregs among `vids` that are not defined by the instruction (live across an arena exit).
func xaAirRaChkAeLiveLocs(vids any, dset any, locMap any, vrepM any, m any) any {
	if (vids == nil) {
		return m
	} else {
		v := alHead(vids)
		loc := alGet(locMap, v)
		return xaAirRaChkAeLiveLocs(
			alTail(vids),
			dset,
			locMap,
			vrepM,
			func() any { if ((!(loc == nil)) && (!(alHas(dset, v))) && alEq(xaAirRaRepKind(alGet(vrepM, v)), alSym("val"))) { return alPut(m, loc, true) }; return m }(),
		)
	}
}

// Backward per-instruction liveness over one block from its live-out set, checking every vreg live across each
// non-tail call, safepoint, cold safepoint or clobbering instruction (calls and default safepoints clobber every
// caller-saved register; `plan-m` maps cold-safepoint positions to their save entries), precise interference, the
// save entries, and recording `ae-pos -> live val locations` at arena exits (using `abn-ctx` for exact suffix
// liveness when the block carries abnormal catch edges). Returns `(vec errs live occ ae-m)`.
func xaAirRaChkPreciseInsts(minsts any, i any, blkStart any, live any, occ any, locMap any, vrepM any, target any, countedP any, allCaller any, planM any, ccm any, aeM any, abnCtx any, errs any) any {
	if (i < 0) {
		return []any{errs, live, occ, aeM}
	} else {
		mi := alVecRef(minsts, i)
		ipos := alWrap((blkStart + alWrap((2 * alWrap((i + 1))))))
		fl := alVecRef(mi, 4)
		tcallP := func() any { if ((fl & 3) == 0) { return nil }; return xaAirVTailcallOpP(alVecRef(mi, 0)) }()
		cspP := (!((fl & 256) == 0))
		spP := ((!alTruthy(tcallP)) && (!alTruthy(cspP)) && (!((fl & 1) == 0)))
		callP := ((!alTruthy(tcallP)) && (!((fl & 2) == 0)))
		clobs0 := alVecRef(mi, 3)
		clobs := func() any { if (alTruthy(callP) || (alTruthy(spP) && (clobs0 == nil))) { return allCaller }; return clobs0 }()
		defs := alVecRef(mi, 2)
		uses := alVecRef(mi, 1)
		dset := xaAirRaChkLiveGen(defs, map[any]any{})
		specialP := alOr(
			(!(clobs == nil)),
			func() any {
				return alOr(
					spP,
					func() any {
						return alOr(callP, func() any { return alOr(cspP, func() any { return (!((fl & 32) == 0)) }) })
					},
				)
			},
		)
		errs1 := func() any {
			if (!alTruthy(specialP)) {
				return errs
			} else {
				__th_1 := errs
				__th_2 := xaAirRaChkPreciseVids(
					mapKeys(live),
					dset,
					spP,
					callP,
					cspP,
					clobs,
					func() any { if alTruthy(cspP) { return alGet(planM, ipos) }; return nil }(),
					locMap,
					vrepM,
					target,
					countedP,
					ipos,
					__th_1,
				)
				return xaAirRaChkColoc(mapKeys(live), xaAirRaChkLiveKill(defs, live), occ, locMap, ipos, __th_2)
			}
		}()
		errs2 := func() any {
			__th_1 := errs1
			__th_2 := xaAirRaChkDefInterf(defs, dset, live, occ, locMap, ccm, map[any]any{}, ipos, __th_1)
			return xaAirRaChkEarlyInterf(defs, uses, locMap, ipos, __th_2)
		}()
		errs3 := func() any { if alTruthy(cspP) { return xaAirRaChkPlanEnts(alGet(planM, ipos), dset, live, occ, vrepM, map[any]any{}, ipos, errs2) }; return errs2 }()
		aeM1 := func() any {
			if ((fl & 32) == 0) {
				return aeM
			} else {
				return alPut(aeM, ipos, func() any {
					if (!(abnCtx == nil)) {
						return xaAirRaAeExactLiveLocs(
							nth(0, abnCtx),
							nth(1, abnCtx),
							i,
							nth(2, abnCtx),
							nth(3, abnCtx),
							locMap,
							vrepM,
						)
					} else {
						return xaAirRaChkAeLiveLocs(mapKeys(live), dset, locMap, vrepM, map[any]any{})
					}
				}())
			}
		}()
		live1 := xaAirRaChkLiveKill(defs, live)
		live2 := xaAirRaChkLiveGen(uses, live1)
		og := xaAirRaChkOccGen(
			xaAirRaChkOpndVids(uses, nil),
			live2,
			xaAirRaChkOccKill(defs, occ, locMap),
			locMap,
			ccm,
			ipos,
			errs3,
		)
		return xaAirRaChkPreciseInsts(
			minsts,
			alWrap((i - 1)),
			blkStart,
			live2,
			alHead(og),
			locMap,
			vrepM,
			target,
			countedP,
			allCaller,
			planM,
			ccm,
			aeM1,
			abnCtx,
			alTail(og),
		)
	}
}

// Independent hole-aware crossing and interference check over every block (live-in/live-out sets from the shared
// liveness solver and `cstk-in` for exact post-arena-exit suffix liveness); returns `(errs . ae-m)`.
func xaAirRaChkPreciseBlks(ord any, blks any, blkSpans any, liveIn any, liveOut any, cstkIn any, locMap any, vrepM any, target any, countedP any, planM any, ccm any, aeM any, errs any) any {
	if (ord == nil) {
		return alCons(errs, aeM)
	} else {
		bid := alHead(ord)
		bs := alGet(blkSpans, bid)
		blk := alVecRef(blks, bid)
		minsts := alVecRef(blk, 4)
		lo := func() any { if (bid < alLen(liveOut)) { return alVecRef(liveOut, bid) }; return nil }()
		if (bs == nil) {
			return xaAirRaChkPreciseBlks(
				alTail(ord),
				blks,
				blkSpans,
				liveIn,
				liveOut,
				cstkIn,
				locMap,
				vrepM,
				target,
				countedP,
				planM,
				ccm,
				aeM,
				errs,
			)
		} else {
			live0 := xaAirRaWlSetLoop(lo, map[any]any{})
			og := xaAirRaChkOccGen(lo, live0, map[any]any{}, locMap, ccm, alTail(bs), errs)
			abnCtx := func() any { if alTruthy(xaAirRaMblkHasNormSuccsP(blk)) { return []any{blks, bid, liveIn, cstkIn} }; return nil }()
			r := xaAirRaChkPreciseInsts(
				minsts,
				alWrap((alLen(minsts) - 1)),
				alHead(bs),
				live0,
				alHead(og),
				locMap,
				vrepM,
				target,
				countedP,
				xaAirRaTgtAllCaller(target),
				planM,
				ccm,
				aeM,
				abnCtx,
				alTail(og),
			)
			errs1 := xaAirRaChkParamInterf(
				alVecRef(blk, 3),
				alVecRef(r, 1),
				alVecRef(r, 2),
				locMap,
				ccm,
				map[any]any{},
				alHead(bs),
				alVecRef(r, 0),
			)
			return xaAirRaChkPreciseBlks(
				alTail(ord),
				blks,
				blkSpans,
				liveIn,
				liveOut,
				cstkIn,
				locMap,
				vrepM,
				target,
				countedP,
				planM,
				ccm,
				alVecRef(r, 3),
				errs1,
			)
		}
	}
}

// Save plan sanity: positions ascending, unique and cold safepoints (`csp-m`), every save slot a dedicated location
// (a GC slot at or above `gc-floor` and below `n-gc-slots`, or a non-negative raw slot no vreg owns) never shared by
// two saves of one position, every saved register caller-saved.
func xaAirRaChkSavePlan(plan any, prev any, cspM any, gcFloor any, nGcSlots any, ownedM any, target any, errs any) any {
	if (plan == nil) {
		return errs
	} else {
		ent := alHead(plan)
		pos := alHead(ent)
		__th_1 := func() any {
			if (pos <= prev) {
				return alCons(alCat("save plan position out of order: ", alStr(pos)), errs)
			} else if (!(alHas(cspM, pos))) {
				return alCons(alCat("save plan position is no cold safepoint: ", alStr(pos)), errs)
			} else {
				return errs
			}
		}()
		__th_2 := xaAirRaChkSaveSlots(alTail(ent), gcFloor, nGcSlots, ownedM, target, map[any]any{}, pos, __th_1)
		return xaAirRaChkSavePlan(alTail(plan), pos, cspM, gcFloor, nGcSlots, ownedM, target, __th_2)
	}
}

// Checks one position's `(reg save-loc rk)` pairs (see xa-air-ra-chk-save-plan).
func xaAirRaChkSaveSlots(pairs any, gcFloor any, nGcSlots any, ownedM any, target any, seen any, pos any, errs any) any {
	if (pairs == nil) {
		return errs
	} else {
		reg := nth(0, alHead(pairs))
		sl := nth(1, alHead(pairs))
		rk := nth(2, alHead(pairs))
		bad := func() any {
			if (!(stringp(reg) &&
				(alTruthy(xaAirRaTgtIsScratchP(target, reg)) || alTruthy(xaAirRaTgtIsFpP(target, reg))))) {
				return "saved register not caller-saved"
			} else if alHas(seen, sl) {
				return "shared save slot"
			} else if alHas(ownedM, sl) {
				return "save slot owned by a vreg"
			} else if alEq(rk, alSym("val")) {
				if (alTruthy(xaAirRaGcSlotP(sl)) && (nth(1, sl) >= gcFloor) && (nth(1, sl) < nGcSlots)) {
					return nil
				} else {
					return "val save outside the GC save area"
				}
			} else if (alTruthy(xaAirRaRawSlotP(sl)) && (nth(1, sl) >= 0)) {
				return nil
			} else {
				return "raw save not in a raw slot"
			}
		}()
		return xaAirRaChkSaveSlots(
			alTail(pairs),
			gcFloor,
			nGcSlots,
			ownedM,
			target,
			alPut(seen, sl, true),
			pos,
			func() any { if (bad == nil) { return errs }; return alCons(alCat(bad, alCat(" at pos ", alStr(pos))), errs) }(),
		)
	}
}

// Adds the raw save slots of a save plan (8 bytes each) to the checker's raw slot size map so the raw area must
// cover them too.
func xaAirRaChkPlanRawSizes(plan any, m any) any {
	if (plan == nil) {
		return m
	} else {
		return xaAirRaChkPlanRawSizes(alTail(plan), xaAirRaChkPairsRawSizes(alTail(alHead(plan)), m))
	}
}

// Adds one position's raw save slots to the raw slot size map (see xa-air-ra-chk-plan-raw-sizes).
func xaAirRaChkPairsRawSizes(pairs any, m any) any {
	if (pairs == nil) {
		return m
	} else if (alTruthy(xaAirRaRawSlotP(nth(1, alHead(pairs)))) &&
		(!(alHas(m, nth(1, nth(1, alHead(pairs))))))) {
		return xaAirRaChkPairsRawSizes(alTail(pairs), alPut(m, nth(1, nth(1, alHead(pairs))), 8))
	} else {
		return xaAirRaChkPairsRawSizes(alTail(pairs), m)
	}
}

// Collects every stack slot location assigned to a vreg.
func xaAirRaChkOwnedSlots(vregs any, i any, n any, locMap any, m any) any {
	if (i >= n) {
		return m
	} else {
		loc := alGet(locMap, alVecRef(alVecRef(vregs, i), 0))
		return xaAirRaChkOwnedSlots(
			vregs,
			alWrap((i + 1)),
			n,
			locMap,
			func() any { if alTruthy(xaAirRaAnySlotP(loc)) { return alPut(m, loc, true) }; return m }(),
		)
	}
}

// One past the highest GC slot index any vreg owns, and at least `floor` (the first free GC save slot index).
func xaAirRaChkGcFloor(vregs any, i any, n any, locMap any, floor any) any {
	if (i >= n) {
		return floor
	} else {
		loc := alGet(locMap, alVecRef(alVecRef(vregs, i), 0))
		return xaAirRaChkGcFloor(
			vregs,
			alWrap((i + 1)),
			n,
			locMap,
			func() any { if (alTruthy(xaAirRaGcSlotP(loc)) && (nth(1, loc) >= floor)) { return alWrap((nth(1, loc) + 1)) }; return floor }(),
		)
	}
}

// Indexes a save plan by position.
func xaAirRaChkPlanMap(plan any, m any) any {
	if (plan == nil) {
		return m
	} else {
		return xaAirRaChkPlanMap(alTail(plan), alPut(m, alHead(alHead(plan)), alTail(alHead(plan))))
	}
}

// Independent post-allocation soundness verifier checking liveness, R1/R2/R4 invariants, overlaps, alignment, constraints, flags, parcopies, and scrubs.
// Post-RA soundness checker entry point. The arena region pass refuses an ambiguous function by raising, which
// must not escape a verifier whose contract is `(ok-p errs)`, so that case is reported here as an ordinary error.
func xaAirRaCheckResult(mfn any, target any, res any) any {
	pr := xaAirRaArenaCfgProbe(xaAirRaMfnBlks(mfn))
	bid := nth(2, pr)
	if (bid == nil) {
		return xaAirRaCheckResultCore(mfn, target, res, pr)
	} else {
		return []any{nil, []any{alCat("arena-cfg ambiguous region stack at block ", alStr(bid))}}
	}
}

// Full post-RA soundness check of one allocation, reached once the arena region CFG probe `pr` is unambiguous.
func xaAirRaCheckResultCore(mfn any, target any, res any, pr any) any {
	order := xaAirRaLinOrder(mfn)
	liv := xaAirRaLiveness(mfn, order, 0)
	errs0 := func() any { if (!(nth(3, liv) == nil)) { return []any{"liveness worklist truncated before fixpoint"} }; return nil }()
	ivinfo := xaAirRaBuildIntervals(mfn, order, nth(0, liv), nth(1, liv))
	ivs := xaAirRaIvinfoIvs(ivinfo)
	clobMap := xaAirRaBuildClobMap(
		target,
		xaAirRaIvinfoSafepoints(ivinfo),
		xaAirRaIvinfoCalls(ivinfo),
		xaAirRaIvinfoClobbers(ivinfo),
	)
	vregs := alVecRef(mfn, 2)
	nv := alLen(vregs)
	locMap := xaAirRaResLocMap(res)
	locVec := xaAirRaResLocVec(res)
	countedP := xaAirRaResCountedP(res)
	nGcSlots := xaAirRaResNGcSlots(res)
	savedRoots := xaAirRaResSavedRoots(res)
	savedRawsave := xaAirRaResSavedRawsave(res)
	savedFpsave := xaAirRaResSavedFpsave(res)
	kRoots := xaListLen(savedRoots)
	savedRootM := xaAirRaChkSavedRootsSet(savedRoots, countedP, map[any]any{})
	savedRawM := xaAirRaWlSetLoop(savedRawsave, map[any]any{})
	savedFpM := xaAirRaWlSetLoop(savedFpsave, map[any]any{})
	rawBytes := xaAirRaResRawBytes(res)
	totBytes := xaAirRaResTotalFrameBytes(res)
	align := xaAirRaTgtStackAlign(target)
	hasCatch := (!(alVecRef(mfn, 5) == nil))
	hasSp := alOr(
		(!(alVecRef(mfn, 4) == nil)),
		func() any {
			return alOr(
				(!(xaAirRaIvinfoSafepoints(ivinfo) == nil)),
				func() any {
					return alOr((!(xaAirRaIvinfoCsps(ivinfo) == nil)), func() any { return hasCatch })
				},
			)
		},
	)
	errs1 := func() any {
		if alTruthy(countedP) {
			return xaAirRaChkSavedRootSlotsOrder(savedRoots, 0, errs0)
		} else if (!(nGcSlots == 0)) {
			return alCons("uncounted frame must have n-gc-slots = 0", errs0)
		} else {
			return errs0
		}
	}()
	errs2 := func() any { if (alTruthy(hasSp) && (!alTruthy(countedP))) { return alCons("safepointing/catch function must have counted frame", errs1) }; return errs1 }()
	errs3 := func() any {
		if alTruthy(hasCatch) {
			__th_1 := errs2
			__th_2 := xaAirRaChkAllPresent(xaAirRaTgtRoot(target), savedRootM, "has-catch root", __th_1)
			__th_3 := xaAirRaChkAllPresent(xaAirRaTgtRawsave(target), savedRawM, "has-catch rawsave", __th_2)
			return xaAirRaChkAllPresent(xaAirRaTgtFpsave(target), savedFpM, "has-catch fpsave", __th_3)
		} else {
			return errs2
		}
	}()
	errs4 := func() any { if ((!vecp(locVec)) || (!(alLen(locVec) == nv))) { return alCons("loc-vec length mismatch", errs3) }; return xaAirRaChkLocVec(vregs, 0, nv, locVec, locMap, errs3) }()
	chk := xaAirRaChkIvsLoop(
		ivs,
		locMap,
		target,
		countedP,
		kRoots,
		nGcSlots,
		savedRootM,
		savedRawM,
		savedFpM,
		clobMap,
		map[any]any{},
		map[any]any{},
		errs4,
	)
	buckets := nth(0, chk)
	rawSizes := xaAirRaChkPlanRawSizes(xaAirRaResSavePlan(res), nth(1, chk))
	errs5 := nth(2, chk)
	rstats := xaAirRaChkSumRawSizes(mapKeys(rawSizes), rawSizes, 0, 0)
	n16 := alHead(rstats)
	n8 := alTail(rstats)
	effAlign := func() any { if (n16 > 0) { return xaAirRaMax2(16, align) }; return align }()
	saveRawBytes := alWrap((8 * alWrap((func() any { if alTruthy(countedP) { return 0 }; return kRoots }() + alWrap((xaListLen(savedRawsave) + xaListLen(savedFpsave)))))))
	reqRaw := xaAirRaAlignUp(
		alWrap((alWrap((16 * n16)) + alWrap((alWrap((8 * n8)) + saveRawBytes)))),
		effAlign,
	)
	hdrGcBytes := func() any { if alTruthy(countedP) { return alWrap((8 * alWrap((1 + nGcSlots)))) }; return 0 }()
	errs6 := func() any { if (!(alMod(rawBytes, effAlign) == 0)) { return alCons(alCat("raw-bytes not aligned to ", alStr(effAlign)), errs5) }; return errs5 }()
	errs7 := func() any { if (rawBytes < reqRaw) { return alCons(alCat("raw-bytes too small: ", alCat(alStr(rawBytes), alCat(" < ", alStr(reqRaw)))), errs6) }; return errs6 }()
	errs8 := func() any { if (totBytes < alWrap((hdrGcBytes + rawBytes))) { return alCons("total-frame-bytes smaller than hdr+gc+raw", errs7) }; return errs7 }()
	errs9 := func() any { if ((align == 16) && (!(alMod(totBytes, 16) == 0))) { return alCons("A64 total frame bytes not 16-byte aligned", errs8) }; return errs8 }()
	errs10 := func() any { if ((align == 16) && alTruthy(countedP) && (!(alMod(hdrGcBytes, 16) == 0))) { return alCons("A64 counted GC area not 16-byte aligned", errs9) }; return errs9 }()
	errs11 := xaAirRaChkAllBuckets(
		mapKeys(buckets),
		buckets,
		xaAirRaChkAdjBlks(alVecRef(mfn, 3), 0, alLen(alVecRef(mfn, 3)), map[any]any{}),
		errs10,
	)
	errs12 := xaAirRaChkMovesFlags(xaAirRaResMoves(res), xaAirRaIvinfoFlagRanges(ivinfo), errs11)
	errs13 := xaAirRaChkFlagClobs(xaAirRaIvinfoFlagClobs(ivinfo), errs12)
	mvMap := xaAirRaChkIndexMoves(xaAirRaResMoves(res), map[any]any{})
	errs14 := xaAirRaChkConstraintsBlks(
		alVecRef(mfn, 3),
		order,
		xaAirRaIvinfoBlkSpans(ivinfo),
		locMap,
		mvMap,
		errs13,
	)
	errs15 := xaAirRaChkParcopies(xaAirRaResParcopies(res), errs14)
	plan := xaAirRaResSavePlan(res)
	ownedM := xaAirRaChkOwnedSlots(vregs, 0, nv, locMap, map[any]any{})
	gcFloor := xaAirRaChkGcFloor(vregs, 0, nv, locMap, kRoots)
	acfgIdMap := nth(0, pr)
	acfgArenaIn := nth(1, pr)
	acfgCstkIn := nth(3, pr)
	prec := xaAirRaChkPreciseBlks(
		order,
		alVecRef(mfn, 3),
		xaAirRaIvinfoBlkSpans(ivinfo),
		nth(0, liv),
		nth(1, liv),
		acfgCstkIn,
		locMap,
		xaAirRaBuildVrepMap(vregs, 0, nv, map[any]any{}),
		target,
		countedP,
		xaAirRaChkPlanMap(plan, map[any]any{}),
		xaAirRaChkCcRoots(mfn, order),
		map[any]any{},
		errs15,
	)
	errs16a := xaAirRaChkArenaExits(
		xaAirRaIvinfoArenaExits(ivinfo),
		xaAirRaResScrubPlan(res),
		ivs,
		locMap,
		target,
		alTail(prec),
		alHead(prec),
	)
	errs16 := func() any {
		if (alLen(acfgIdMap) == 0) {
			return errs16a
		} else {
			return xaAirRaChkArenaCfgBlks(
				order,
				xaAirRaMfnBlks(mfn),
				alLen(xaAirRaMfnBlks(mfn)),
				acfgIdMap,
				acfgArenaIn,
				acfgCstkIn,
				errs16a,
			)
		}
	}()
	errs18 := xaAirRaChkSavePlan(
		plan,
		-1,
		xaAirRaWlSetLoop(
			xaAirRaCspPositions(order, alVecRef(mfn, 3), xaAirRaIvinfoBlkSpans(ivinfo), nil),
			map[any]any{},
		),
		gcFloor,
		nGcSlots,
		ownedM,
		target,
		errs16,
	)
	finalErrs := reverse(errs18)
	return []any{(finalErrs == nil), finalErrs}
}

// Deterministic 50% `val` / 30% `i64` / 10% `f64` / 10% `simd` rep selector for synthetic stress benchmarks.
func xaAirRaGenRepFor(idx any) any {
	m := alMod(idx, 10)
	if (m < 5) {
		return "val"
	} else if (m < 8) {
		return "i64"
	} else if (m == 8) {
		return "f64"
	} else {
		return "simd"
	}
}

// Synthesizes a block's batch of typed virtual register descriptors for stress testing.
func xaAirRaGenBlkVregs(vid any, count any, baseIdx any, acc any) any {
	if (count <= 0) {
		return reverse(acc)
	} else {
		rep := xaAirRaGenRepFor(alWrap((baseIdx + count)))
		vr := xaAirRaMkVreg(vid, alCat("v", alStr(vid)), rep)
		return xaAirRaGenBlkVregs(alWrap((vid + 1)), alWrap((count - 1)), baseIdx, alCons(vr, acc))
	}
}

// Synthesizes mixed GC, call, arithmetic, flag-def, FP, SIMD, and arena enter/exit instructions for one stress block.
func xaAirRaGenBlkInsts(vids any, liveVal any, liveI64 any, liveF64 any, liveSimd any, bid any, inArena any, acc any) any {
	if (vids == nil) {
		return reverse(acc)
	} else {
		vid := alHead(vids)
		rest := alTail(vids)
		idx := alWrap((bid + vid))
		rep := xaAirRaGenRepFor(vid)
		isLast := (rest == nil)
		if (alTruthy(inArena) && alTruthy(isLast) && (alMod(bid, 10) == 7)) {
			return xaAirRaGenBlkInsts(
				rest,
				vid,
				liveI64,
				liveF64,
				liveSimd,
				bid,
				nil,
				alCons(xaAirRaMkMinst(
					"h.arena.exit",
					[]any{xaAirRaMkUse(liveVal, alSym("any"))},
					[]any{xaAirRaMkDef(vid, alSym("any"))},
					nil,
					33,
				), acc),
			)
		} else if ((!alTruthy(inArena)) && (acc == nil) && (alMod(bid, 10) == 4)) {
			return xaAirRaGenBlkInsts(
				rest,
				vid,
				liveI64,
				liveF64,
				liveSimd,
				bid,
				true,
				alCons(xaAirRaMkMinst(
					"h.cons",
					[]any{xaAirRaMkUse(liveVal, alSym("any"))},
					[]any{xaAirRaMkDef(vid, alSym("any"))},
					nil,
					1,
				), alCons(xaAirRaMkMinst("h.arena.enter", nil, nil, nil, 16), acc)),
			)
		} else if alEqual(rep, "val") {
			isCall := (alMod(idx, 5) == 0)
			isSp := (alMod(idx, 3) == 0)
			return xaAirRaGenBlkInsts(
				rest,
				vid,
				liveI64,
				liveF64,
				liveSimd,
				bid,
				inArena,
				alCons(xaAirRaMkMinst(
					func() any {
						if alTruthy(isCall) {
							return "call"
						} else if alTruthy(isSp) {
							return "h.cons"
						} else {
							return "h.car"
						}
					}(),
					[]any{xaAirRaMkUse(liveVal, alSym("any"))},
					[]any{xaAirRaMkDef(vid, alSym("any"))},
					nil,
					func() any {
						if alTruthy(isCall) {
							return 3
						} else if alTruthy(isSp) {
							return 1
						} else {
							return 0
						}
					}(),
				), acc),
			)
		} else if alEqual(rep, "i64") {
			isFdef := alAnd(isLast, func() any { return (alMod(bid, 10) == 4) })
			return xaAirRaGenBlkInsts(
				rest,
				liveVal,
				vid,
				liveF64,
				liveSimd,
				bid,
				inArena,
				alCons(xaAirRaMkMinst(
					func() any { if alTruthy(isFdef) { return "l.add.ovf" }; return "l.add" }(),
					[]any{xaAirRaMkUse(liveI64, alSym("any"))},
					[]any{xaAirRaMkDef(vid, alSym("any"))},
					nil,
					func() any { if alTruthy(isFdef) { return 4 }; return 0 }(),
				), acc),
			)
		} else if alEqual(rep, "f64") {
			return xaAirRaGenBlkInsts(
				rest,
				liveVal,
				liveI64,
				vid,
				liveSimd,
				bid,
				inArena,
				alCons(xaAirRaMkMinst(
					"l.fadd",
					[]any{xaAirRaMkUse(liveF64, alSym("fp"))},
					[]any{xaAirRaMkDef(vid, alSym("fp"))},
					nil,
					0,
				), acc),
			)
		} else {
			return xaAirRaGenBlkInsts(
				rest,
				liveVal,
				liveI64,
				liveF64,
				vid,
				bid,
				inArena,
				alCons(xaAirRaMkMinst(
					"v.add",
					[]any{xaAirRaMkUse(liveSimd, alSym("fp"))},
					[]any{xaAirRaMkDef(vid, alSym("fp"))},
					nil,
					0,
				), acc),
			)
		}
	}
}

// Generates a contiguous list of sequential vreg IDs for stress-block parameters or body defs.
func xaAirRaGenVidList(start int64, cnt int64, acc XaAirRaIset) XaAirRaIset {
	if (cnt <= 0) {
		return reverse(acc)
	} else {
		return xaAirRaGenVidList(alWrap((start + 1)), alWrap((cnt - 1)), alCons(start, acc))
	}
}

// Constructs a cyclic CFG with loops, diamonds, cold blocks, arena regions, and swapping edge copies for stress testing.
func xaAirRaGenStressLoop(bid any, nBlks any, vpb any, nextVid any, liveVal any, liveI64 any, liveF64 any, liveSimd any, vregAcc any, blkAcc any) any {
	if (bid >= nBlks) {
		return xaAirRaMkMfn(
			"stress_fn",
			xaAirListToVec(reverse(vregAcc)),
			xaAirListToVec(reverse(blkAcc)),
			true,
			nil,
			nil,
		)
	} else {
		isEntry := (bid == 0)
		remBlks := alWrap((nBlks - bid))
		mod10 := alMod(bid, 10)
		isLoopHdr := ((!alTruthy(isEntry)) && (mod10 == 2) && (remBlks >= 3))
		isLoopBody := ((!alTruthy(isEntry)) && (mod10 == 3) && (bid >= 3))
		isDiamondSplit := ((!alTruthy(isEntry)) && (mod10 == 4) && (remBlks >= 4))
		isDiamondJoin := ((!alTruthy(isEntry)) && (mod10 == 7))
		isCold := ((!alTruthy(isEntry)) && (mod10 == 9) && (alWrap((bid + 1)) < nBlks))
		nParams := func() any {
			if alTruthy(isEntry) {
				return 4
			} else if (alTruthy(isLoopHdr) || alTruthy(isDiamondJoin)) {
				return 2
			} else {
				return 0
			}
		}()
		nBody := xaAirRaMax2(2, alWrap((vpb - nParams)))
		pvids := xaAirRaGenVidList(nextVid, nParams, nil)
		bvids := xaAirRaGenVidList(alWrap((nextVid + nParams)), nBody, nil)
		pVregs := func() any {
			if alTruthy(isEntry) {
				return []any{
					xaAirRaMkVreg(nth(0, pvids), "p_val", "val"),
					xaAirRaMkVreg(nth(1, pvids), "p_i64", "i64"),
					xaAirRaMkVreg(nth(2, pvids), "p_f64", "f64"),
					xaAirRaMkVreg(nth(3, pvids), "p_simd", "simd"),
				}
			} else if (nParams == 2) {
				return []any{
					xaAirRaMkVreg(nth(0, pvids), alCat("p", alStr(nth(0, pvids))), "val"),
					xaAirRaMkVreg(nth(1, pvids), alCat("p", alStr(nth(1, pvids))), "val"),
				}
			} else {
				return nil
			}
		}()
		bVregs := xaAirRaGenBlkVregs(alWrap((nextVid + nParams)), nBody, bid, nil)
		lv0 := func() any {
			if alTruthy(isEntry) {
				return nth(0, pvids)
			} else if (nParams == 2) {
				return nth(0, pvids)
			} else {
				return liveVal
			}
		}()
		li0 := func() any { if alTruthy(isEntry) { return nth(1, pvids) }; return liveI64 }()
		lf0 := func() any { if alTruthy(isEntry) { return nth(2, pvids) }; return liveF64 }()
		ls0 := func() any { if alTruthy(isEntry) { return nth(3, pvids) }; return liveSimd }()
		inArena0 := (mod10 == 7)
		bodyInsts := xaAirRaGenBlkInsts(bvids, lv0, li0, lf0, ls0, bid, inArena0, nil)
		lastBvid := nth(alWrap((nBody - 1)), bvids)
		retInst := func() any {
			if (alWrap((bid + 1)) == nBlks) {
				return []any{xaAirRaMkMinst("ret", []any{xaAirRaMkUse(lv0, alSym("any"))}, nil, nil, 0)}
			} else {
				return []any{
					xaAirRaMkMinst(
						func() any { if alTruthy(isDiamondSplit) { return "br" }; return "jump" }(),
						[]any{xaAirRaMkUse(lastBvid, alSym("any"))},
						nil,
						nil,
						func() any { if alTruthy(isDiamondSplit) { return 8 }; return 0 }(),
					),
				}
			}
		}()
		minsts := xaAppendFast(bodyInsts, retInst)
		nextBid := alWrap((bid + 1))
		succs := func() any {
			if (nextBid == nBlks) {
				return nil
			} else if alTruthy(isLoopBody) {
				return []any{alWrap((bid - 1)), nextBid}
			} else if alTruthy(isDiamondSplit) {
				return []any{nextBid, alWrap((bid + 2))}
			} else if ((mod10 == 5) && (alWrap((bid + 2)) < nBlks)) {
				return []any{alWrap((bid + 2))}
			} else {
				return []any{nextBid}
			}
		}()
		ecs := func() any {
			if alTruthy(isLoopBody) {
				hdrP0 := alWrap((nextVid - vpb))
				hdrP1 := alWrap((hdrP0 + 1))
				return []any{[]any{alWrap((bid - 1)), []any{alCons(hdrP0, hdrP1), alCons(hdrP1, hdrP0)}}}
			} else if ((alMod(nextBid, 10) == 2) && (alWrap((nextBid + 3)) <= nBlks)) {
				np0 := alWrap((nextVid + alWrap((nParams + nBody))))
				np1 := alWrap((np0 + 1))
				return []any{[]any{nextBid, []any{alCons(np0, lv0), alCons(np1, lv0)}}}
			} else if ((alMod(nextBid, 10) == 7) && (nextBid < nBlks)) {
				np0 := alWrap((nextVid + alWrap((nParams + nBody))))
				np1 := alWrap((np0 + 1))
				return []any{[]any{nextBid, []any{alCons(np0, lv0), alCons(np1, lv0)}}}
			} else if ((mod10 == 5) && (alWrap((bid + 2)) < nBlks) && (alMod(alWrap((bid + 2)), 10) == 7)) {
				np0 := alWrap((nextVid + alWrap((nParams + alWrap((nBody + vpb))))))
				np1 := alWrap((np0 + 1))
				return []any{[]any{alWrap((bid + 2)), []any{alCons(np0, lv0), alCons(np1, lv0)}}}
			} else {
				return nil
			}
		}()
		blk := xaAirRaMkMblk(bid, alCat("b", alStr(bid)), isCold, pvids, minsts, succs, ecs)
		vregAcc1 := xaRevPrepend(bVregs, xaRevPrepend(pVregs, vregAcc))
		return xaAirRaGenStressLoop(
			alWrap((bid + 1)),
			nBlks,
			vpb,
			alWrap((nextVid + alWrap((nParams + nBody)))),
			lv0,
			li0,
			lf0,
			ls0,
			vregAcc1,
			alCons(blk, blkAcc),
		)
	}
}

// Builds a parameterized synthetic MIR stress function (minimum 6 blocks, 4 vregs/block) for benchmarking and verification.
func xaAirRaGenStressMfn(nBlks any, vregsPerBlk any) any {
	nb := xaAirRaMax2(6, nBlks)
	vpb := xaAirRaMax2(4, vregsPerBlk)
	return xaAirRaGenStressLoop(0, nb, vpb, 0, 0, 1, 2, 3, nil, nil)
}

// Pure benchmark runner & self-test suite (covers all 12 audit fixes!)
// Sums the total sequentialized moves emitted across all resolved CFG edge parallel copies for benchmark stats.
func xaAirRaCountParcopyMovs(pcs any, acc any) any {
	if (pcs == nil) {
		return acc
	} else {
		return xaAirRaCountParcopyMovs(alTail(pcs), alWrap((acc + xaListLen(nth(2, alHead(pcs))))))
	}
}

// `v[i] = l.val.bits v[i-1]` for i in [i, n] (the copy chain of xa-air-ra-cc-chain-mfn), in order.
func xaAirRaCcChainInsts(i any, n any, acc any) any {
	if (i > n) {
		return reverse(acc)
	} else {
		return xaAirRaCcChainInsts(
			alWrap((i + 1)),
			n,
			alCons(xaAirRaMkMinst(
				"l.val.bits",
				[]any{xaAirRaMkUse(alWrap((i - 1)), alSym("any"))},
				[]any{xaAirRaMkDef(i, alSym("any"))},
				nil,
				0,
			), acc),
		)
	}
}

// Vregs `0..n` of the copy-chain test function.
func xaAirRaCcChainVregs(i any, n any, acc any) any {
	if (i > n) {
		return reverse(acc)
	} else {
		return xaAirRaCcChainVregs(
			alWrap((i + 1)),
			n,
			alCons(xaAirRaMkVreg(i, alCat("c", numberToString(i)), "i64"), acc),
		)
	}
}

// Two-block function whose entry chains `n` pure copies off parameter 0 (each copy's class root lies one hop further
// away), the exit returning the last copy and the parameter: copy classes deeper than 64 hops must fall back to
// singletons in both the allocator and the checker.
func xaAirRaCcChainMfn(n any) any {
	return xaAirRaMkMfn(
		"cc_chain",
		xaAirListToVec(xaAirRaCcChainVregs(0, n, nil)),
		xaAirListToVec(
			[]any{
				xaAirRaMkMblk(
					0,
					"entry",
					nil,
					[]any{0},
					xaAirListToVec(xaAppendFast(xaAirRaCcChainInsts(1, n, nil), []any{xaAirRaMkMinst("jump", nil, nil, nil, 0)})),
					[]any{1},
					nil,
				),
				xaAirRaMkMblk(
					1,
					"exit",
					nil,
					nil,
					xaAirListToVec(
						[]any{
							xaAirRaMkMinst(
								"ret",
								[]any{xaAirRaMkUse(n, alSym("any")), xaAirRaMkUse(0, alSym("any"))},
								nil,
								nil,
								0,
							),
						},
					),
					nil,
					nil,
				),
			},
		),
		nil,
		nil,
		nil,
	)
}

// True when the full allocation of the `n`-copy chain passes the checker on `target`.
func xaAirRaCcChainOkP(n any, target any) any {
	mfn := xaAirRaCcChainMfn(n)
	return (!(nth(0, xaAirRaCheckResult(mfn, target, xaAirRaAllocate(mfn, target))) == nil))
}

// Compare both root walkers directly so the test cannot take the sparse dispatch in both arms.
// local
func xaAirRaCcdParityP(cand any, ds any, defs any, n any, expected any) any {
	cnt := xaAirRaCcdCount(defs, n, xaAirRaCcdWant(ds, cand, i64VecMake(n, -1)))
	links := xaAirRaCcdLinks(ds, cand, cnt, i64VecMake(n, -1))
	dense := xaAirRaSortCar(xaAirRaCcdRoots(ds, links, nil))
	sparseCnt := xaAirRaCcCountList(defs, xaAirRaCcWant(ds, cand, map[any]any{}))
	sparse := xaAirRaSortCar(xaAirRaCcRootsLoop(ds, cand, sparseCnt, nil))
	return (alEqual(dense, sparse) && alEqual(dense, expected))
}

// Build a chain rooted at 0. The 64th copy qualifies and the 65th must not get a root event.
// local
func xaAirRaCcdTestChain(d int64, cand any, ds any, expected any) any {
	if (d == 0) {
		return xaAirRaCcdParityP(cand, ds, alCons(0, ds), 66, expected)
	} else {
		return xaAirRaCcdTestChain(
			alWrap((d - 1)),
			alPut(cand, d, alWrap((d - 1))),
			alCons(d, ds),
			func() any { if (d <= 64) { return alCons(alCons(d, 0), expected) }; return expected }(),
		)
	}
}

// Exercise the hop boundary, a cycle, and links with redefined or missing sources.
// local
func xaAirRaCcdTestP() any {
	return alAnd(
		xaAirRaCcdTestChain(65, map[any]any{}, nil, nil),
		func() any {
			return xaAirRaCcdParityP(
				map[any]any{0: 1, 1: 2, 2: 3, 3: 4, 4: 5, 6: 7, 7: 6, 8: 9},
				[]any{0, 1, 2, 3, 4, 6, 7, 8},
				[]any{0, 1, 2, 3, 4, 5, 5, 6, 7, 8},
				10,
				[]any{alCons(0, 4), alCons(1, 4), alCons(2, 4), alCons(3, 4)},
			)
		},
	)
}

// Runs and verifies both `allocate` and `allocate-fast` on a MIR function and returns pass flags and frame metrics.
func xaAirRaBenchRun(mfn any, target any) any {
	rFull := xaAirRaAllocate(mfn, target)
	cFull := xaAirRaCheckResult(mfn, target, rFull)
	rFast := xaAirRaAllocateFast(mfn, target)
	cFast := xaAirRaCheckResult(mfn, target, rFast)
	return []any{
		nth(0, cFull),
		nth(0, cFast),
		alLen(alVecRef(mfn, 2)),
		alLen(alVecRef(mfn, 3)),
		xaAirRaResNGcSlots(rFull),
		xaAirRaResNGcSlots(rFast),
		xaAirRaResRawBytes(rFull),
		xaAirRaCountParcopyMovs(xaAirRaResParcopies(rFull), 0),
		nth(1, cFull),
		nth(1, cFast),
	}
}

// Executes a resolved sequential move list against a symbolic register/slot environment for parallel-copy testing.
func xaAirRaSimParcopyApply(movs any, env any) any {
	if (movs == nil) {
		return env
	} else {
		m := alHead(movs)
		dst := nth(1, m)
		src := nth(2, m)
		val := func() any { if alHas(env, src) { return alGet(env, src) }; return src }()
		return xaAirRaSimParcopyApply(alTail(movs), alPut(env, dst, val))
	}
}

// Populates distinct symbolic initial values for every location referenced by a parallel-copy test case.
func xaAirRaSimInitEnv(copies any, env any) any {
	if (copies == nil) {
		return env
	} else {
		p := alHead(copies)
		d := alHead(p)
		s := alTail(p)
		e1 := func() any { if alHas(env, d) { return env }; return alPut(env, d, alCat("V_", formatSexp(d))) }()
		e2 := func() any { if alHas(e1, s) { return e1 }; return alPut(e1, s, alCat("V_", formatSexp(s))) }()
		return xaAirRaSimInitEnv(alTail(copies), e2)
	}
}

// Checks that each parallel-copy destination ends up holding the exact initial symbolic value of its source.
func xaAirRaSimVerifyCopies(copies any, initEnv any, endEnv any) any {
	if (copies == nil) {
		return true
	} else {
		p := alHead(copies)
		d := alHead(p)
		s := alTail(p)
		want := alGet(initEnv, s)
		got := alGet(endEnv, d)
		if alEqual(want, got) {
			return xaAirRaSimVerifyCopies(alTail(copies), initEnv, endEnv)
		} else {
			return nil
		}
	}
}

// Predicate asserting that a simulated parallel-copy move sequence contains no direct slot-to-slot moves.
func xaAirRaSimNoMem2mem(movs any) any {
	if (movs == nil) {
		return true
	} else if (pairp(alHead(movs)) &&
		alEq(alHead(alHead(movs)), alSym("mov")) &&
		alTruthy(xaAirRaParcopySlotP(nth(1, alHead(movs)))) &&
		alTruthy(xaAirRaParcopySlotP(nth(2, alHead(movs))))) {
		return nil
	} else {
		return xaAirRaSimNoMem2mem(alTail(movs))
	}
}

// End-to-end oracle testing `xa-air-ra-resolve-parcopy` for error-free, mem-to-mem-free semantic equivalence.
func xaAirRaSimParcopyCheckP(copies any, tmpReg any) any {
	movs := xaAirRaResolveParcopy(copies, tmpReg)
	if (pairp(movs) && alEq(alHead(movs), alSym("err"))) {
		return nil
	} else {
		initEnv := xaAirRaSimInitEnv(copies, map[any]any{})
		endEnv := xaAirRaSimParcopyApply(movs, initEnv)
		return alAnd(
			xaAirRaSimNoMem2mem(movs),
			func() any {
				return xaAirRaSimVerifyCopies(copies, initEnv, endEnv)
			},
		)
	}
}

// Test helper retrieving the scrub-location list at a given `h.arena.exit` position from a scrub plan.
func xaAirRaFindScrubEntry(aePos any, plan any) any {
	if (plan == nil) {
		return nil
	} else if (nth(0, alHead(plan)) == aePos) {
		return nth(1, alHead(plan))
	} else {
		return xaAirRaFindScrubEntry(aePos, alTail(plan))
	}
}

// Test helper checking whether an allocation's move list contains at least one move of a given kind.
func xaAirRaHasMoveKindP(moves any, kind any) any {
	if (moves == nil) {
		return nil
	} else if alEq(nth(2, alHead(moves)), kind) {
		return true
	} else {
		return xaAirRaHasMoveKindP(alTail(moves), kind)
	}
}

// Self-test: the chain links c1..cN (l.i64.to.ptr / l.ptr.to.i64 alternately, each copying the previous) from `i`.
func xaAirRaChainInsts(i any, n any, acc any) any {
	if (i > n) {
		return acc
	} else {
		return xaAirRaChainInsts(
			alWrap((i + 1)),
			n,
			alCat(acc, alCat("(= (c", alCat(alStr(i), alCat(func() any { if ((i & 1) == 1) { return " ptr) (l.i64.to.ptr " }; return " i64) (l.ptr.to.i64 " }(), alCat(func() any { if (i == 1) { return "x" }; return alCat("c", alStr(alWrap((i - 1)))) }(), ")) "))))),
		)
	}
}

// Self-test: AIR source of a function chaining `n` pure re-typing copies of its parameter `x`, with `x` and the last
// link both live at the end (every link overlaps `x`, so copy classes decide whether a link may share its register).
func xaAirRaChainSrc(n any) any {
	return alCat("(func copy_chain ((x i64)) -> (i64) (attrs (effects read) (caps)) (block entry ((x i64)) ", alCat(xaAirRaChainInsts(1, n, ""), alCat(func() any { if ((n & 1) == 0) { return alCat("(= (s i64) (l.add x c", alCat(alStr(n), ")) ")) }; return alCat("(= (r i64) (l.load (type i64) c", alCat(alStr(n), " (i 0))) (= (s i64) (l.add x r)) ")) }(), "(ret s)))")))
}

// Self-test: true when every interval's copy class (allocator) equals the checker's class of its vreg.
func xaAirRaChainClsAgreeP(ivs any, ccm any) any {
	if (ivs == nil) {
		return true
	} else if (xaAirRaIvClass(alHead(ivs)) == xaAirRaChkCls(alVecRef(alHead(ivs), 0), ccm)) {
		return xaAirRaChainClsAgreeP(alTail(ivs), ccm)
	} else {
		return nil
	}
}

// Self-test: a copy chain of `n` links allocates and passes the post-RA check on `target` (full and fast allocators),
// and the allocator's copy classes equal the checker's (both stop a chain at 64 hops).
func xaAirRaChainCheck(n any, target any) any {
	fn := alTail(xaAirParseFunc(alHead(xaStdParseLisp(xaAirRaChainSrc(n)))))
	mfn := xaAirRaFromAirFn(fn, target)
	res := xaAirRaAllocate(mfn, target)
	fast := xaAirRaAllocateFast(mfn, target)
	return alAnd(
		nth(0, xaAirRaCheckResult(mfn, target, res)),
		func() any {
			return alAnd(
				nth(0, xaAirRaCheckResult(mfn, target, fast)),
				func() any {
					return xaAirRaChainClsAgreeP(
						xaAirRaIvinfoIvs(xaAirRaResIvinfo(res)),
						xaAirRaChkCcRoots(mfn, xaAirRaResOrder(res)),
					)
				},
			)
		},
	)
}

// Reuses a spill home for disjoint intervals but not for a touching interval; traced and raw homes never alias.
func xaAirRaSpillHomesTest() any {
	gc0 := []any{0, "val", 0, 2}
	raw0 := []any{1, "i64", 1, 2}
	gc1 := []any{2, "val", 2, 4}
	gc2 := []any{3, "val", 3, 4}
	simd0 := []any{4, "simd", 3, 4}
	st := []any{map[any]any{}, nil, []any{gc1, simd0, gc2, raw0, gc0}, nil, 0}
	homes := xaAirRaLxSpillHomes(st, true)
	locs := alVecRef(homes, 0)
	return ((alVecRef(homes, 1) == 2) &&
		(alVecRef(homes, 2) == 1) &&
		(alGet(alVecRef(homes, 3), 0) == 16) &&
		alEqual(alGet(locs, 0), alGet(locs, 3)) &&
		(!(alEqual(alGet(locs, 0), alGet(locs, 2)))) &&
		alEqual(alGet(locs, 1), alGet(locs, 4)) &&
		(!(alEqual(alGet(locs, 0), alGet(locs, 1)))))
}

// Builds a synthetic `nv`-vreg 3-block diamond/loop MIR function to verify multi-word bitmask liveness equals general.
func xaAirRaMkLivTestVregs(i any, nv any, acc any) any {
	if (i >= nv) {
		return xaAirListToVec(reverse(acc))
	} else {
		return xaAirRaMkLivTestVregs(
			alWrap((i + 1)),
			nv,
			alCons(xaAirRaMkVreg(i, alCat("v", alStr(i)), "i64"), acc),
		)
	}
}

// Verifies `xa-air-ra-liveness` matches `xa-air-ra-liveness-general` identically for `nv` vregs (covering 120- and 240-bit paths).
func xaAirRaLivMultiOkP(nv any) any {
	hi := alWrap((nv - 1))
	mid := alWrap(alDiv(nv, 2))
	b0 := xaAirRaMkMblk(
		0,
		"entry",
		nil,
		[]any{0},
		xaAirListToVec(
			[]any{
				xaAirRaMkMinst(
					"l.add",
					[]any{xaAirRaMkUse(0, alSym("any"))},
					[]any{xaAirRaMkDef(mid, alSym("any"))},
					nil,
					0,
				),
				xaAirRaMkMinst("br", []any{xaAirRaMkUse(mid, alSym("any"))}, nil, nil, 0),
			},
		),
		[]any{1, 2},
		nil,
	)
	b1 := xaAirRaMkMblk(
		1,
		"loop",
		nil,
		[]any{1},
		xaAirListToVec(
			[]any{
				xaAirRaMkMinst(
					"l.add",
					[]any{xaAirRaMkUse(1, alSym("any")), xaAirRaMkUse(mid, alSym("any"))},
					[]any{xaAirRaMkDef(hi, alSym("any"))},
					nil,
					0,
				),
				xaAirRaMkMinst("br", []any{xaAirRaMkUse(hi, alSym("any"))}, nil, nil, 0),
			},
		),
		[]any{1, 2},
		[]any{[]any{1, []any{alCons(1, hi)}}},
	)
	b2 := xaAirRaMkMblk(
		2,
		"done",
		nil,
		nil,
		xaAirListToVec(
			[]any{
				xaAirRaMkMinst(
					"ret",
					[]any{xaAirRaMkUse(0, alSym("any")), xaAirRaMkUse(hi, alSym("any"))},
					nil,
					nil,
					0,
				),
			},
		),
		nil,
		nil,
	)
	mfn := xaAirRaMkMfn("liv_multi", xaAirRaMkLivTestVregs(0, nv, nil), []any{b0, b1, b2}, nil, nil, nil)
	ord := []any{0, 1, 2}
	lbm := xaAirRaLiveness(mfn, ord, 0)
	lgn := xaAirRaLivenessGeneral(mfn, ord, 0)
	return (alEqual(nth(0, lbm), nth(0, lgn)) && alEqual(nth(1, lbm), nth(1, lgn)))
}

// A clobber-only point inside a range is still interesting even when it clobbers only a reserved register.
func xaAirRaCompactCrossingTest(target any) any {
	clobs := []any{alCons(2, xaAirRaTgtReserved(target))}
	xpc := xaAirRaXpContext(nil, nil, clobs, nil)
	xq := xaAirRaXqContext(xpc, xaAirRaBuildClobMap(target, nil, nil, clobs), target, 4)
	next := alVecRef(xq, 5)
	kinds := alVecRef(xq, 2)
	masks := alVecRef(xq, 3)
	return (alEqual(xaAirRaXqRanges([]any{alCons(0, 4)}, next, kinds, masks, 0, 0), alCons(8, 0)) &&
		(xaAirRaXqRanges([]any{alCons(2, 4)}, next, kinds, masks, 0, 0) == nil))
}

// The `(ae-pos res-vids closing-rid)` descriptor of the arena exit that closes region `rid`, for self-tests.
func xaAirRaAeWithRid(aes any, rid any) any {
	if (aes == nil) {
		return nil
	} else if alEqual(nth(2, alHead(aes)), rid) {
		return alHead(aes)
	} else {
		return xaAirRaAeWithRid(alTail(aes), rid)
	}
}

// True when the scrub plan of arena exit `ae` covers the allocated location of every vreg id in `vids`, which is
// how a self-test asserts that a dead arena-born root is actually zeroed before the region is rewound.
func xaAirRaAeScrubsP(res any, ae any, vids any) any {
	entry := xaAirRaChkAeFind(nth(0, ae), xaAirRaResScrubPlan(res))
	if (entry == nil) {
		return nil
	} else {
		return xaAirRaAeScrubsLocsP(xaAirRaResLocMap(res), nth(1, entry), vids)
	}
}

// Tail-recursive membership half of the arena-exit scrub assertion over a vreg id list.
func xaAirRaAeScrubsLocsP(locMap any, locs any, vids any) any {
	if (vids == nil) {
		return true
	} else if (alGet(locMap, alHead(vids)) == nil) {
		return nil
	} else if (!(alTruthy(xaAirRaInListP(alGet(locMap, alHead(vids)), locs)))) {
		return nil
	} else {
		return xaAirRaAeScrubsLocsP(locMap, locs, alTail(vids))
	}
}

// The cold handler block `hnd` (id `bid`) of the arena-edge fixtures, jumping to block `succ`.
func xaAirRaArenaEdgeHnd(bid any, succ any) any {
	return xaAirRaMkMblkH(
		bid,
		"hnd",
		true,
		true,
		nil,
		[]any{xaAirRaMkMinst("jump", nil, nil, nil, 0)},
		[]any{succ},
		nil,
	)
}

// The returning exit block (id `bid`) of the arena-edge fixtures.
func xaAirRaArenaEdgeRet(bid any) any {
	return xaAirRaMkMblk(bid, "exit", nil, nil, []any{xaAirRaMkMinst("ret", nil, nil, nil, 0)}, nil, nil)
}

// An arena-edge fixture `(mfn . blamed-block)` over `blocks`, with two spare val vregs.
func xaAirRaArenaEdgeMfn(nm any, blocks any, blame any) any {
	return alCons(xaAirRaMkMfn(
		nm,
		xaAirListToVec([]any{xaAirRaMkVreg(0, "ev0", "val"), xaAirRaMkVreg(1, "ev1", "val")}),
		xaAirListToVec(blocks),
		true,
		true,
		nil,
	), blame)
}

// Hand-built MIR functions probing which edges into a snapshot-seeded handler `hnd` the region checks compare, as
// `(mfn . blamed-block)` (nil: accepted); each block lists its normal successors, the rest of its successors being
// abnormal catch edges. `"diamond"` and `"loop"` jump into `hnd` normally (one arm, one back edge) after its frame
// closed, `"open"` jumps in from inside the frame from a block with no call, `"reenter"` unwinds to `hnd` and then
// jumps there after closing the frame and opening a region, `"unreached"` merges two stacks into a handler only an
// unreachable `h.catch.enter` names, and `"m3"` / `"m4"` jump into `hnd` from inside its own open frame after
// opening a region (with and without a call). Accepted: `"closed"` unwinds from a block that closes the frame with
// the handler's stack restored, `"m1"` opens a region around the whole frame in one block, and `"m2"` opens a region
// after closing the frame, so each unwind edge's block exit stack differs from the handler's snapshot.
func xaAirRaArenaEdgeFixture(which any) any {
	ce := xaAirRaMkMinst("h.catch.enter", nil, nil, nil, 65)
	cx := xaAirRaMkMinst("h.catch.exit", nil, nil, nil, 129)
	ae := xaAirRaMkMinst("h.arena.enter", nil, nil, nil, 16)
	ax := xaAirRaMkMinst("h.arena.exit", nil, nil, nil, 33)
	call := xaAirRaMkMinst("call", nil, nil, nil, 3)
	jmp := xaAirRaMkMinst("jump", nil, nil, nil, 0)
	br := xaAirRaMkMinst("br", nil, nil, nil, 0)
	if alEqual(which, "diamond") {
		return xaAirRaArenaEdgeMfn(
			"arena_edge_diamond",
			[]any{
				xaAirRaMkMblkHn(
					0,
					"entry",
					nil,
					nil,
					nil,
					[]any{ce, call, cx, br},
					[]any{1, 2, 3},
					[]any{1, 2},
					nil,
					[]any{alCons(0, 3)},
				),
				xaAirRaMkMblk(1, "left", nil, nil, []any{ae, jmp}, []any{3}, nil),
				xaAirRaMkMblk(2, "right", nil, nil, []any{jmp}, []any{4}, nil),
				xaAirRaArenaEdgeHnd(3, 4),
				xaAirRaArenaEdgeRet(4),
			},
			3,
		)
	} else if alEqual(which, "loop") {
		return xaAirRaArenaEdgeMfn(
			"arena_edge_loop",
			[]any{
				xaAirRaMkMblkHn(
					0,
					"entry",
					nil,
					nil,
					nil,
					[]any{ce, call, cx, jmp},
					[]any{1, 2},
					[]any{2},
					nil,
					[]any{alCons(0, 1)},
				),
				xaAirRaArenaEdgeHnd(1, 2),
				xaAirRaMkMblk(2, "body", nil, nil, []any{ae, call, br}, []any{1, 3}, nil),
				xaAirRaArenaEdgeRet(3),
			},
			1,
		)
	} else if alEqual(which, "open") {
		return xaAirRaArenaEdgeMfn(
			"arena_edge_open",
			[]any{
				xaAirRaMkMblkHn(
					0,
					"entry",
					nil,
					nil,
					nil,
					[]any{ce, br},
					[]any{1, 2, 3},
					[]any{1, 2},
					nil,
					[]any{alCons(0, 3)},
				),
				xaAirRaMkMblk(1, "left", nil, nil, []any{ae, jmp}, []any{3}, nil),
				xaAirRaMkMblk(2, "right", nil, nil, []any{cx, jmp}, []any{4}, nil),
				xaAirRaArenaEdgeHnd(3, 4),
				xaAirRaArenaEdgeRet(4),
			},
			3,
		)
	} else if alEqual(which, "reenter") {
		return xaAirRaArenaEdgeMfn(
			"arena_edge_reenter",
			[]any{
				xaAirRaMkMblkHn(
					0,
					"entry",
					nil,
					nil,
					nil,
					[]any{ce, call, cx, ae, jmp},
					[]any{1},
					[]any{1},
					nil,
					[]any{alCons(0, 1)},
				),
				xaAirRaArenaEdgeHnd(1, 2),
				xaAirRaArenaEdgeRet(2),
			},
			1,
		)
	} else if alEqual(which, "unreached") {
		return xaAirRaArenaEdgeMfn(
			"arena_edge_unreached",
			[]any{
				xaAirRaMkMblk(0, "entry", nil, nil, []any{br}, []any{1, 2}, nil),
				xaAirRaMkMblk(1, "left", nil, nil, []any{ae, jmp}, []any{3}, nil),
				xaAirRaMkMblk(2, "right", nil, nil, []any{jmp}, []any{3}, nil),
				xaAirRaMkMblkH(
					3,
					"hnd",
					true,
					true,
					nil,
					[]any{xaAirRaMkMinst("ret", nil, nil, nil, 0)},
					nil,
					nil,
				),
				xaAirRaMkMblkHn(
					4,
					"dead",
					nil,
					nil,
					nil,
					[]any{ce, jmp},
					[]any{3},
					[]any{3},
					nil,
					[]any{alCons(0, 3)},
				),
			},
			3,
		)
	} else if alEqual(which, "m3") {
		return xaAirRaArenaEdgeMfn(
			"arena_edge_m3",
			[]any{
				xaAirRaMkMblkHn(
					0,
					"entry",
					nil,
					nil,
					nil,
					[]any{ce, ae, call, jmp},
					[]any{1},
					[]any{1},
					nil,
					[]any{alCons(0, 1)},
				),
				xaAirRaArenaEdgeHnd(1, 2),
				xaAirRaArenaEdgeRet(2),
			},
			1,
		)
	} else if alEqual(which, "m4") {
		return xaAirRaArenaEdgeMfn(
			"arena_edge_m4",
			[]any{
				xaAirRaMkMblkHn(
					0,
					"entry",
					nil,
					nil,
					nil,
					[]any{ce, ae, jmp},
					[]any{1},
					[]any{1},
					nil,
					[]any{alCons(0, 1)},
				),
				xaAirRaArenaEdgeHnd(1, 2),
				xaAirRaArenaEdgeRet(2),
			},
			1,
		)
	} else if alEqual(which, "m1") {
		return xaAirRaArenaEdgeMfn(
			"arena_edge_m1",
			[]any{
				xaAirRaMkMblkHn(
					0,
					"entry",
					nil,
					nil,
					nil,
					[]any{ae, ce, call, cx, ax, jmp},
					[]any{1, 2},
					[]any{2},
					nil,
					[]any{alCons(1, 1)},
				),
				xaAirRaMkMblkH(1, "hnd", true, true, nil, []any{ax, jmp}, []any{2}, nil),
				xaAirRaArenaEdgeRet(2),
			},
			nil,
		)
	} else if alEqual(which, "m2") {
		return xaAirRaArenaEdgeMfn(
			"arena_edge_m2",
			[]any{
				xaAirRaMkMblkHn(
					0,
					"entry",
					nil,
					nil,
					nil,
					[]any{ce, call, cx, ae, jmp},
					[]any{1, 2},
					[]any{2},
					nil,
					[]any{alCons(0, 1)},
				),
				xaAirRaArenaEdgeHnd(1, 3),
				xaAirRaMkMblk(2, "b1", nil, nil, []any{ax, jmp}, []any{3}, nil),
				xaAirRaArenaEdgeRet(3),
			},
			nil,
		)
	} else {
		return xaAirRaArenaEdgeMfn(
			"arena_edge_closed",
			[]any{
				xaAirRaMkMblkHn(
					0,
					"entry",
					nil,
					nil,
					nil,
					[]any{
						ce,
						ae,
						xaAirRaMkMinst("call", nil, []any{xaAirRaMkDef(0, alSym("any"))}, nil, 3),
						xaAirRaMkMinst(
							"h.arena.exit",
							[]any{xaAirRaMkUse(0, alSym("any"))},
							[]any{xaAirRaMkDef(1, alSym("any"))},
							nil,
							33,
						),
						cx,
						jmp,
					},
					[]any{1, 2},
					[]any{2},
					nil,
					[]any{alCons(0, 1)},
				),
				xaAirRaArenaEdgeHnd(1, 2),
				xaAirRaMkMblk(2, "join", nil, nil, []any{xaAirRaMkMinst("ret", nil, nil, nil, 0)}, nil, nil),
			},
			nil,
		)
	}
}

// AIR source of arena-edge shape `which` (`"m1"` .. `"m4"` of xa-air-ra-arena-edge-fixture, and `"m5"`: a block
// inside the handler's open frame, with no catch edge of its own, opening a region and jumping into the handler) for
// the AIR-to-MIR bridge and the backend MIR builders, which derive each block's exact normal successors themselves.
func xaAirRaArenaEdgeAir(which any) any {
	hd := "(func f ((x val)) -> (val) (attrs (effects alloc move hp trap) (caps)) (block entry ((x val)) "
	tl := " (block hnd () (attrs handler) (jump join)) (block join () (ret x)))"
	if alEqual(which, "m1") {
		return alCat(hd, "(h.arena.enter) (h.catch.enter (blk hnd)) (= (y val) (call.clo x)) (h.catch.exit)", " (= (z val) (h.arena.exit y)) (jump join))", " (block hnd () (attrs handler) (= (w val) (h.arena.exit x)) (jump join)) (block join () (ret x)))")
	} else if alEqual(which, "m2") {
		return alCat(hd, "(h.catch.enter (blk hnd)) (= (y val) (call.clo x)) (h.catch.exit) (h.arena.enter) (jump b1))", " (block b1 () (= (z val) (h.arena.exit x)) (jump join))", tl)
	} else if alEqual(which, "m3") {
		return alCat(hd, "(h.catch.enter (blk hnd)) (h.arena.enter) (= (y val) (call.clo x)) (jump hnd))", tl)
	} else if alEqual(which, "m5") {
		return alCat(hd, "(h.catch.enter (blk hnd)) (jump b1)) (block b1 () (h.arena.enter) (jump hnd))", tl)
	} else {
		return alCat(hd, "(h.catch.enter (blk hnd)) (h.arena.enter) (jump hnd))", tl)
	}
}

// Allocates fixture `which` of xa-air-ra-arena-edge-fixture (prefix `fast-`: the fast allocator, `a64-`: AArch64,
// `air-`: the AIR form of xa-air-ra-arena-edge-air through the AIR-to-MIR bridge, else linear scan for x86-64) and
// returns the post-RA checker's `(ok-p errs)`; a fixture whose regions disagree raises the allocator's ambiguous
// arena-CFG refusal instead, which a regression test observes through `--call`.
func xaAirRaArenaEdgeRefusal(which any) any {
	fastP := alAnd((alLen(which) > 5), func() any { return stringEqAt(which, 0, "fast-") })
	a64P := alAnd((alLen(which) > 4), func() any { return stringEqAt(which, 0, "a64-") })
	n0 := func() any {
		if alTruthy(fastP) {
			return alSub(which, 5, alLen(which))
		} else if alTruthy(a64P) {
			return alSub(which, 4, alLen(which))
		} else {
			return which
		}
	}()
	airP := alAnd((alLen(n0) > 4), func() any { return stringEqAt(n0, 0, "air-") })
	name := func() any { if alTruthy(airP) { return alSub(n0, 4, alLen(n0)) }; return n0 }()
	tgt := func() any { if alTruthy(a64P) { return xaAirRaTargetA64() }; return xaAirRaTargetX64() }()
	mfn := func() any { if alTruthy(airP) { return xaAirRaFromAirFn(alTail(xaAirParseFunc(alHead(xaStdParseLisp(xaAirRaArenaEdgeAir(name))))), tgt) }; return alHead(xaAirRaArenaEdgeFixture(name)) }()
	res := func() any { if alTruthy(fastP) { return xaAirRaAllocateFast(mfn, tgt) }; return xaAirRaAllocate(mfn, tgt) }()
	return xaAirRaCheckResult(mfn, tgt, res)
}

// The block the region probe blames for AIR arena-edge shape `which` (xa-air-ra-arena-edge-air) built by the
// AIR-to-MIR bridge for `target`, or nil when every edge agrees on its target's region stack.
func xaAirRaArenaEdgeAirBlame(which any, target any) any {
	return nth(
		2,
		xaAirRaArenaCfgProbe(
			xaAirRaMfnBlks(
				xaAirRaFromAirFn(
					alTail(xaAirParseFunc(alHead(xaStdParseLisp(xaAirRaArenaEdgeAir(which))))),
					target,
				),
			),
		),
	)
}

// True when the region probe blames fixture `which`'s handler and the post-RA checker reports that ambiguity as an
// ordinary error; the allocator raises on the probe's verdict (xa-air-ra-compute-arena-cfg).
func xaAirRaArenaEdgeRefusedP(which any, target any) any {
	fx_2 := xaAirRaArenaEdgeFixture(which)
	chk := xaAirRaCheckResult(alHead(fx_2), target, nil)
	return ((!(alTail(fx_2) == nil)) &&
		alEqual(nth(2, xaAirRaArenaCfgProbe(xaAirRaMfnBlks(alHead(fx_2)))), alTail(fx_2)) &&
		(nth(0, chk) == nil) &&
		alEqual(nth(1, chk), []any{alCat("arena-cfg ambiguous region stack at block ", alStr(alTail(fx_2)))}))
}

// Self-test suite verifying arena-CFG conflict detection (unreachable catch-enter, normal edge to snapshotted
// handler in both BFS orders, same-block catch+branch into handler, exact target block reporting) and post-`h.catch.exit`
// arena-exit root scrubbing across x86-64 and AArch64 (both full and fast allocators).
func xaAirRaArenaAuditTests(tx64 any, ta64 any) any {
	vregs := xaAirListToVec(
		[]any{
			xaAirRaMkVreg(0, "av0", "val"),
			xaAirRaMkVreg(1, "av1", "val"),
			xaAirRaMkVreg(2, "av2", "val"),
			xaAirRaMkVreg(3, "av3", "val"),
		},
	)
	mDeadCe := xaAirRaMkMfn(
		"audit_dead_ce",
		vregs,
		xaAirListToVec(
			[]any{
				xaAirRaMkMblk(
					0,
					"entry",
					nil,
					nil,
					[]any{xaAirRaMkMinst("br", nil, nil, nil, 0)},
					[]any{1, 2},
					nil,
				),
				xaAirRaMkMblk(
					1,
					"left",
					nil,
					nil,
					[]any{
						xaAirRaMkMinst("h.arena.enter", nil, nil, nil, 16),
						xaAirRaMkMinst("jump", nil, nil, nil, 0),
					},
					[]any{3},
					nil,
				),
				xaAirRaMkMblk(
					2,
					"right",
					nil,
					nil,
					[]any{
						xaAirRaMkMinst("h.arena.enter", nil, nil, nil, 16),
						xaAirRaMkMinst("jump", nil, nil, nil, 0),
					},
					[]any{3},
					nil,
				),
				xaAirRaMkMblkH(
					3,
					"hjoin",
					nil,
					true,
					nil,
					[]any{
						xaAirRaMkMinst(
							"h.arena.exit",
							[]any{xaAirRaMkUse(0, alSym("any"))},
							[]any{xaAirRaMkDef(1, alSym("any"))},
							nil,
							33,
						),
						xaAirRaMkMinst("ret", []any{xaAirRaMkUse(1, alSym("any"))}, nil, nil, 0),
					},
					nil,
					nil,
				),
				xaAirRaMkMblkHn(
					4,
					"dead_ce",
					nil,
					nil,
					nil,
					[]any{
						xaAirRaMkMinst("h.catch.enter", nil, nil, nil, 64),
						xaAirRaMkMinst("ret", nil, nil, nil, 0),
					},
					[]any{3},
					nil,
					nil,
					[]any{alCons(0, 3)},
				),
			},
		),
		true,
		true,
		nil,
	)
	deadCeBid := nth(2, xaAirRaArenaCfgProbe(xaAirRaMfnBlks(mDeadCe)))
	bCe := xaAirRaMkMblkHn(
		1,
		"ce_blk",
		nil,
		nil,
		nil,
		[]any{
			xaAirRaMkMinst("h.catch.enter", nil, nil, nil, 64),
			xaAirRaMkMinst("call", nil, []any{xaAirRaMkDef(0, alSym("any"))}, nil, 3),
			xaAirRaMkMinst("h.catch.exit", nil, nil, nil, 128),
			xaAirRaMkMinst("ret", []any{xaAirRaMkUse(0, alSym("any"))}, nil, nil, 0),
		},
		[]any{3},
		nil,
		nil,
		[]any{alCons(0, 3)},
	)
	bBad := xaAirRaMkMblk(
		2,
		"bad_norm",
		nil,
		nil,
		[]any{
			xaAirRaMkMinst("h.arena.enter", nil, nil, nil, 16),
			xaAirRaMkMinst("jump", nil, nil, nil, 0),
		},
		[]any{3},
		nil,
	)
	bHnd := xaAirRaMkMblkH(
		3,
		"hblk",
		nil,
		true,
		nil,
		[]any{xaAirRaMkMinst("ret", nil, nil, nil, 0)},
		nil,
		nil,
	)
	mOrd12 := xaAirRaMkMfn(
		"audit_ord12",
		vregs,
		xaAirListToVec(
			[]any{
				xaAirRaMkMblk(
					0,
					"entry",
					nil,
					nil,
					[]any{xaAirRaMkMinst("br", nil, nil, nil, 0)},
					[]any{1, 2},
					nil,
				),
				bCe,
				bBad,
				bHnd,
			},
		),
		true,
		true,
		nil,
	)
	mOrd21 := xaAirRaMkMfn(
		"audit_ord21",
		vregs,
		xaAirListToVec(
			[]any{
				xaAirRaMkMblk(
					0,
					"entry",
					nil,
					nil,
					[]any{xaAirRaMkMinst("br", nil, nil, nil, 0)},
					[]any{2, 1},
					nil,
				),
				bCe,
				bBad,
				bHnd,
			},
		),
		true,
		true,
		nil,
	)
	ord12Bid := nth(2, xaAirRaArenaCfgProbe(xaAirRaMfnBlks(mOrd12)))
	ord21Bid := nth(2, xaAirRaArenaCfgProbe(xaAirRaMfnBlks(mOrd21)))
	airNorm := "(func audit_inner_norm ((c b1)) -> (val)\n                      (attrs (effects alloc trap) (caps))\n                      (block entry ((c b1))\n                        (h.catch.enter (blk hblk))\n                        (h.arena.enter)\n                        (br c nout hblk))\n                      (block nout ()\n                        (= x (h.const (i 1)))\n                        (= ev (h.arena.exit x))\n                        (h.catch.exit)\n                        (ret ev))\n                      (block hblk () (attrs handler)\n                        (= r (h.const (i 2)))\n                        (ret r)))"
	airJump := "(func audit_jump_to_h ((c b1)) -> (val)\n                      (attrs (effects alloc trap) (caps))\n                      (block entry ((c b1))\n                        (br c ce_blk bad_jmp))\n                      (block ce_blk ()\n                        (h.catch.enter (blk hblk))\n                        (= x (h.const (i 1)))\n                        (h.catch.exit)\n                        (ret x))\n                      (block bad_jmp ()\n                        (h.arena.enter)\n                        (= y (h.const (i 2)))\n                        (jump hblk))\n                      (block hblk () (attrs handler)\n                        (= r (h.const (i 3)))\n                        (ret r)))"
	mNorm := xaAirRaFromAirFn(alTail(xaAirParseFunc(alHead(xaStdParseLisp(airNorm)))), tx64)
	mJump := xaAirRaFromAirFn(alTail(xaAirParseFunc(alHead(xaStdParseLisp(airJump)))), tx64)
	normBid := nth(2, xaAirRaArenaCfgProbe(xaAirRaMfnBlks(mNorm)))
	jumpBid := nth(2, xaAirRaArenaCfgProbe(xaAirRaMfnBlks(mJump)))
	chkNorm := xaAirRaCheckResult(mNorm, tx64, nil)
	chkJump := xaAirRaCheckResult(mJump, tx64, nil)
	airCeAe := "(func audit_ce_then_ae ((x val)) -> (val)\n                       (attrs (effects read write alloc move hp trap div sync) (caps dyn))\n                       (block entry ((x val))\n                         (h.arena.enter)\n                         (= (p0 ptr) (l.alloc (i 24) (i 6152)))\n                         (l.store (type val) p0 (i 8) x)\n                         (l.store (type val) p0 (i 16) x)\n                         (= (v0 val) (l.tag p0 (i 1)))\n                         (h.catch.enter (blk hblk))\n                         (= (v1 val) (call.clo x v0))\n                         (h.catch.exit)\n                         (= (v2 val) (h.arena.exit v1))\n                         (= (p3 ptr) (l.alloc (i 24) (i 6152)))\n                         (l.store (type val) p3 (i 8) v2)\n                         (l.store (type val) p3 (i 16) v2)\n                         (= (v3 val) (l.tag p3 (i 1)))\n                         (ret v3))\n                       (block hblk () (attrs handler)\n                         (= (pr ptr) (l.alloc (i 24) (i 6152)))\n                         (l.store (type val) pr (i 8) v0)\n                         (l.store (type val) pr (i 16) v0)\n                         (= (r0 val) (l.tag pr (i 1)))\n                         (= (r1 val) (h.arena.exit r0))\n                         (ret r1)))"
	afCa := alTail(xaAirParseFunc(alHead(xaStdParseLisp(airCeAe))))
	mxCa := xaAirRaFromAirFn(afCa, tx64)
	maCa := xaAirRaFromAirFn(afCa, ta64)
	rxF := xaAirRaAllocate(mxCa, tx64)
	rxQ := xaAirRaAllocateFast(mxCa, tx64)
	raF := xaAirRaAllocate(maCa, ta64)
	raQ := xaAirRaAllocateFast(maCa, ta64)
	aexF := alHead(xaAirRaIvinfoArenaExits(xaAirRaResIvinfo(rxF)))
	aexQ := alHead(xaAirRaIvinfoArenaExits(xaAirRaResIvinfo(rxQ)))
	aeaF := alHead(xaAirRaIvinfoArenaExits(xaAirRaResIvinfo(raF)))
	aeaQ := alHead(xaAirRaIvinfoArenaExits(xaAirRaResIvinfo(raQ)))
	sp0 := xaAirRaResScrubPlan(rxF)
	badSp := alCons([]any{nth(0, alHead(sp0)), nil}, alTail(sp0))
	badRx := []any{
		alSym("ra-result"),
		alSym("full"),
		"x86-64",
		xaAirRaResLocMap(rxF),
		xaAirRaResLocVec(rxF),
		xaAirRaResCountedP(rxF),
		xaAirRaResNGcSlots(rxF),
		xaAirRaResSavedRoots(rxF),
		xaAirRaResSavedRawsave(rxF),
		xaAirRaResSavedFpsave(rxF),
		xaAirRaResRawBytes(rxF),
		xaAirRaResTotalFrameBytes(rxF),
		badSp,
		xaAirRaResParcopies(rxF),
		xaAirRaResMoves(rxF),
		xaAirRaResOrder(rxF),
		xaAirRaResIvinfo(rxF),
		xaAirRaResSavePlan(rxF),
	}
	return alAnd(
		alEqual(deadCeBid, 3),
		func() any {
			return alAnd(
				alEqual(ord12Bid, 3),
				func() any {
					return alAnd(
						alEqual(ord21Bid, 3),
						func() any {
							return alAnd(
								alEqual(normBid, 2),
								func() any {
									return alAnd(
										alEqual(jumpBid, 3),
										func() any {
											return alAnd(
												(nth(0, chkNorm) == nil),
												func() any {
													return alAnd(
														(nth(0, chkJump) == nil),
														func() any {
															return alAnd(
																alHead(xaAirVerifyFn(afCa, nil, map[any]any{})),
																func() any {
																	return alAnd(
																		nth(0, xaAirRaCheckResult(mxCa, tx64, rxF)),
																		func() any {
																			return alAnd(
																				nth(0, xaAirRaCheckResult(mxCa, tx64, rxQ)),
																				func() any {
																					return alAnd(
																						nth(0, xaAirRaCheckResult(maCa, ta64, raF)),
																						func() any {
																							return alAnd(
																								nth(0, xaAirRaCheckResult(maCa, ta64, raQ)),
																								func() any {
																									return alAnd(
																										(nth(0, xaAirRaCheckResult(mxCa, tx64, badRx)) == nil),
																										func() any {
																											return alAnd(
																												xaAirRaAeScrubsP(rxF, aexF, []any{2, 3}),
																												func() any {
																													return alAnd(
																														xaAirRaAeScrubsP(rxQ, aexQ, []any{2, 3}),
																														func() any {
																															return alAnd(
																																xaAirRaAeScrubsP(raF, aeaF, []any{2, 3}),
																																func() any {
																																	return xaAirRaAeScrubsP(raQ, aeaQ, []any{2, 3})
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

// Self-test and benchmark suite covering parallel copies, AIR bridging, nested arenas, catch handlers, raw safepoints, RPO, allocas, tailcalls, copy chains, and 100-block stress.
func xaAirRaBenchSuite() any {
	tx64 := xaAirRaTargetX64()
	ta64 := xaAirRaTargetA64()
	pc1 := xaAirRaSimParcopyCheckP(
		[]any{alCons("rax", "rbx"), alCons("rbx", "rax"), alCons("rcx", "rax"), alCons("rdx", "rdx")},
		"r11",
	)
	pc2 := xaAirRaSimParcopyCheckP(
		[]any{
			alCons("x0", "x1"),
			alCons("x1", "x2"),
			alCons("x2", "x0"),
			alCons([]any{alSym("gc-slot"), 0}, []any{alSym("gc-slot"), 1}),
			alCons([]any{alSym("gc-slot"), 1}, []any{alSym("gc-slot"), 0}),
		},
		"x16",
	)
	pc3 := xaAirRaSimParcopyCheckP(
		[]any{
			alCons([]any{alSym("gc-slot"), 0}, []any{alSym("gc-slot"), 1}),
			alCons([]any{alSym("gc-slot"), 1}, []any{alSym("gc-slot"), 0}),
			alCons("xmm0", "xmm1"),
			alCons("xmm1", "xmm0"),
			alCons([]any{alSym("simd-slot"), 0}, []any{alSym("simd-slot"), 1}),
			alCons([]any{alSym("simd-slot"), 1}, []any{alSym("simd-slot"), 0}),
		},
		"r11",
	)
	pcA64SimdFpMovs := xaAirRaResolveParcopy(
		[]any{alCons([]any{alSym("simd-slot"), 0}, "d0"), alCons("d0", "d1")},
		"x16",
	)
	pcA64SimdFpOk := alAnd(
		alEqual(pcA64SimdFpMovs, []any{[]any{alSym("mov"), []any{alSym("simd-slot"), 0}, "d0"}, []any{alSym("mov"), "d0", "d1"}}),
		func() any {
			return alAnd(
				xaAirRaSimParcopyCheckP(
					[]any{alCons([]any{alSym("simd-slot"), 0}, "d0"), alCons("d0", "d1"), alCons("d1", "d0")},
					"x16",
				),
				func() any {
					return alAnd(
						xaAirRaSimParcopyCheckP(
							[]any{
								alCons("d0", []any{alSym("raw-slot"), 0}),
								alCons([]any{alSym("raw-slot"), 0}, []any{alSym("raw-slot"), 1}),
							},
							"x16",
						),
						func() any {
							return alEqual(xaAirRaResolveParcopy(
								[]any{alCons([]any{alSym("simd-slot"), 0}, "xmm0"), alCons("xmm0", "xmm1")},
								"r11",
							), []any{
								[]any{alSym("mov"), []any{alSym("simd-slot"), 0}, "xmm0"},
								[]any{alSym("mov"), "xmm0", "xmm1"},
							})
						},
					)
				},
			)
		},
	)
	pcErrTmp := alEq(alHead(xaAirRaResolveParcopy([]any{alCons("rax", "r11")}, "r11")), alSym("err"))
	pcErrDup := alEq(alHead(xaAirRaResolveParcopy([]any{alCons("rax", "rbx"), alCons("rax", "rcx")}, "r11")), alSym("err"))
	airSrc := "(func sum_loop ((xs val) (acc val)) -> (val)\n                     (attrs (effects alloc trap) (caps))\n                     (block entry ((xs val) (acc val))\n                       (= c (h.null? xs))\n                       (br c (done) (step)))\n                     (block done ()\n                       (ret acc))\n                     (block step ()\n                       (= hd (h.car xs))\n                       (= tl (h.cdr xs))\n                       (= s (h.add acc hd))\n                       (jump entry tl s)))"
	airFn := alTail(xaAirParseFunc(alHead(xaStdParseLisp(airSrc))))
	mfnX64 := xaAirRaFromAirFn(airFn, tx64)
	mfnA64 := xaAirRaFromAirFn(airFn, ta64)
	bAirX64 := xaAirRaBenchRun(mfnX64, tx64)
	bAirA64 := xaAirRaBenchRun(mfnA64, ta64)
	avregs := xaAirListToVec(
		[]any{
			xaAirRaMkVreg(0, "v_outer", "val"),
			xaAirRaMkVreg(1, "v_a1", "val"),
			xaAirRaMkVreg(2, "v_a2_cold", "val"),
			xaAirRaMkVreg(3, "v_res2", "val"),
			xaAirRaMkVreg(4, "v_res1", "val"),
		},
	)
	ab0 := xaAirRaMkMblk(
		0,
		"entry",
		nil,
		[]any{0},
		[]any{
			xaAirRaMkMinst("h.arena.enter", nil, nil, nil, 16),
			xaAirRaMkMinst(
				"h.cons",
				[]any{xaAirRaMkUse(0, alSym("any"))},
				[]any{xaAirRaMkDef(1, alSym("any"))},
				nil,
				1,
			),
			xaAirRaMkMinst("h.arena.enter", nil, nil, nil, 16),
			xaAirRaMkMinst("br", []any{xaAirRaMkUse(1, alSym("any"))}, nil, nil, 0),
		},
		[]any{2, 1},
		nil,
	)
	ab1 := xaAirRaMkMblk(
		1,
		"inner_cold",
		true,
		nil,
		[]any{
			xaAirRaMkMinst(
				"h.cons",
				[]any{xaAirRaMkUse(1, alSym("any"))},
				[]any{xaAirRaMkDef(2, alSym("any"))},
				nil,
				1,
			),
			xaAirRaMkMinst("call", nil, nil, nil, 3),
			xaAirRaMkMinst("h.car", []any{xaAirRaMkUse(2, alSym("any"))}, nil, nil, 0),
			xaAirRaMkMinst("jump", nil, nil, nil, 0),
		},
		[]any{2},
		nil,
	)
	ab2 := xaAirRaMkMblk(
		2,
		"exits",
		nil,
		nil,
		[]any{
			xaAirRaMkMinst(
				"h.arena.exit",
				[]any{xaAirRaMkUse(1, alSym("any"))},
				[]any{xaAirRaMkDef(3, alSym("any"))},
				nil,
				33,
			),
			xaAirRaMkMinst(
				"h.arena.exit",
				[]any{xaAirRaMkUse(3, alSym("any"))},
				[]any{xaAirRaMkDef(4, alSym("any"))},
				nil,
				33,
			),
			xaAirRaMkMinst(
				"h.cons",
				[]any{xaAirRaMkUse(0, alSym("any")), xaAirRaMkUse(4, alSym("any"))},
				[]any{xaAirRaMkDef(4, alSym("any"))},
				nil,
				1,
			),
			xaAirRaMkMinst(
				"ret",
				[]any{xaAirRaMkUse(0, alSym("any")), xaAirRaMkUse(4, alSym("any"))},
				nil,
				nil,
				0,
			),
		},
		nil,
		nil,
	)
	amfn := xaAirRaMkMfn("nested_arena_cold", avregs, xaAirListToVec([]any{ab0, ab1, ab2}), true, nil, nil)
	arX64 := xaAirRaAllocate(amfn, tx64)
	acX64 := xaAirRaCheckResult(amfn, tx64, arX64)
	arFast := xaAirRaAllocateFast(amfn, tx64)
	acFast := xaAirRaCheckResult(amfn, tx64, arFast)
	v2Loc := alGet(xaAirRaResLocMap(arX64), 2)
	v0Loc := alGet(xaAirRaResLocMap(arX64), 0)
	v1Loc := alGet(xaAirRaResLocMap(arX64), 1)
	ae0Scrubs := nth(1, nth(0, xaAirRaResScrubPlan(arX64)))
	arenaNestedOk := alAnd(
		nth(0, acX64),
		func() any {
			return alAnd(
				nth(0, acFast),
				func() any {
					return alAnd(
						xaAirRaInListP(v2Loc, ae0Scrubs),
						func() any {
							return ((!(alTruthy(xaAirRaInListP(v0Loc, ae0Scrubs)))) &&
								(!(alTruthy(xaAirRaInListP(v1Loc, ae0Scrubs)))))
						},
					)
				},
			)
		},
	)
	hvregs := xaAirListToVec(
		[]any{
			xaAirRaMkVreg(0, "hv0", "val"),
			xaAirRaMkVreg(1, "hv_in", "val"),
			xaAirRaMkVreg(2, "hvd", "val"),
			xaAirRaMkVreg(3, "hv_t", "val"),
			xaAirRaMkVreg(4, "hv_h", "val"),
			xaAirRaMkVreg(5, "hv_c", "val"),
			xaAirRaMkVreg(6, "hv_e", "val"),
		},
	)
	hb0Insts := []any{
		xaAirRaMkMinst("h.arena.enter", nil, nil, nil, 16),
		xaAirRaMkMinst("call", nil, []any{xaAirRaMkDef(0, alSym("any"))}, nil, 3),
		xaAirRaMkMinst("h.catch.enter", nil, nil, nil, 64),
		xaAirRaMkMinst("call", nil, []any{xaAirRaMkDef(5, alSym("any"))}, nil, 3),
		xaAirRaMkMinst(
			"call",
			[]any{xaAirRaMkUse(0, alSym("any")), xaAirRaMkUse(5, alSym("any"))},
			[]any{xaAirRaMkDef(1, alSym("any"))},
			nil,
			3,
		),
		xaAirRaMkMinst("br", []any{xaAirRaMkUse(1, alSym("any"))}, nil, nil, 0),
	}
	hb1 := xaAirRaMkMblkH(
		1,
		"hblk",
		nil,
		true,
		[]any{4},
		[]any{
			xaAirRaMkMinst("call", nil, []any{xaAirRaMkDef(2, alSym("any"))}, nil, 3),
			xaAirRaMkMinst(
				"call",
				[]any{xaAirRaMkUse(4, alSym("any"))},
				[]any{xaAirRaMkDef(3, alSym("any"))},
				nil,
				3,
			),
			xaAirRaMkMinst(
				"call",
				[]any{xaAirRaMkUse(2, alSym("any")), xaAirRaMkUse(3, alSym("any"))},
				[]any{xaAirRaMkDef(1, alSym("any"))},
				nil,
				3,
			),
			xaAirRaMkMinst("jump", []any{xaAirRaMkUse(1, alSym("any"))}, nil, nil, 0),
		},
		[]any{2},
		nil,
	)
	hb2 := xaAirRaMkMblk(
		2,
		"join",
		nil,
		[]any{1},
		[]any{
			xaAirRaMkMinst(
				"h.arena.exit",
				[]any{xaAirRaMkUse(1, alSym("any"))},
				[]any{xaAirRaMkDef(6, alSym("any"))},
				nil,
				33,
			),
			xaAirRaMkMinst("ret", []any{xaAirRaMkUse(6, alSym("any"))}, nil, nil, 0),
		},
		nil,
		nil,
	)
	hmfnCe := xaAirRaMkMfn(
		"arena_handler_def_ce",
		hvregs,
		xaAirListToVec(
			[]any{
				xaAirRaMkMblkHn(
					0,
					"entry",
					nil,
					nil,
					nil,
					hb0Insts,
					[]any{1, 2},
					[]any{2},
					nil,
					[]any{alCons(2, 1)},
				),
				hb1,
				hb2,
			},
		),
		true,
		true,
		nil,
	)
	hmfnNo := xaAirRaMkMfn(
		"arena_handler_def_no_ce",
		hvregs,
		xaAirListToVec([]any{xaAirRaMkMblkH(0, "entry", nil, nil, nil, hb0Insts, []any{1, 2}, nil), hb1, hb2}),
		true,
		true,
		nil,
	)
	hrCe := xaAirRaAllocate(hmfnCe, tx64)
	hrNo := xaAirRaAllocate(hmfnNo, tx64)
	haeCe := xaAirRaAeWithRid(xaAirRaIvinfoArenaExits(xaAirRaResIvinfo(hrCe)), 1)
	haeNo := xaAirRaAeWithRid(xaAirRaIvinfoArenaExits(xaAirRaResIvinfo(hrNo)), 1)
	arenaHandlerOk := alAnd(
		nth(0, xaAirRaCheckResult(hmfnCe, tx64, hrCe)),
		func() any {
			return alAnd(
				nth(0, xaAirRaCheckResult(hmfnNo, tx64, hrNo)),
				func() any {
					return alAnd(
						(!(haeCe == nil)),
						func() any {
							return alAnd(
								(!(haeNo == nil)),
								func() any {
									return alAnd(
										xaAirRaAeScrubsP(hrCe, haeCe, []any{0, 2}),
										func() any {
											return alAnd(
												xaAirRaAeScrubsP(hrNo, haeNo, []any{0, 2}),
												func() any {
													return alAnd(
														(nth(2, xaAirRaArenaCfgProbe(xaAirRaMfnBlks(hmfnCe))) == nil),
														func() any {
															return alAnd(
																(nth(2, xaAirRaArenaCfgProbe(xaAirRaMfnBlks(hmfnNo))) == nil),
																func() any {
																	return alAnd(
																		alEqual(nth(
																			2,
																			xaAirRaArenaCfgProbe(
																				xaAirListToVec(
																					[]any{
																						xaAirRaMkMblk(
																							0,
																							"entry",
																							nil,
																							nil,
																							[]any{xaAirRaMkMinst("br", nil, nil, nil, 0)},
																							[]any{1, 2},
																							nil,
																						),
																						xaAirRaMkMblk(
																							1,
																							"left",
																							nil,
																							nil,
																							[]any{
																								xaAirRaMkMinst("h.arena.enter", nil, nil, nil, 16),
																								xaAirRaMkMinst("jump", nil, nil, nil, 0),
																							},
																							[]any{3},
																							nil,
																						),
																						xaAirRaMkMblk(
																							2,
																							"right",
																							nil,
																							nil,
																							[]any{
																								xaAirRaMkMinst("h.arena.enter", nil, nil, nil, 16),
																								xaAirRaMkMinst("jump", nil, nil, nil, 0),
																							},
																							[]any{3},
																							nil,
																						),
																						xaAirRaMkMblk(
																							3,
																							"join",
																							nil,
																							[]any{1},
																							[]any{
																								xaAirRaMkMinst(
																									"h.arena.exit",
																									[]any{xaAirRaMkUse(1, alSym("any"))},
																									[]any{xaAirRaMkDef(6, alSym("any"))},
																									nil,
																									33,
																								),
																								xaAirRaMkMinst("ret", []any{xaAirRaMkUse(6, alSym("any"))}, nil, nil, 0),
																							},
																							nil,
																							nil,
																						),
																					},
																				),
																			),
																		), 3),
																		func() any {
																			return xaAirRaArenaAuditTests(tx64, ta64)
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
	arenaEdgeOk := alAnd(
		xaAirRaArenaEdgeRefusedP("diamond", tx64),
		func() any {
			return alAnd(
				xaAirRaArenaEdgeRefusedP("loop", tx64),
				func() any {
					return alAnd(
						xaAirRaArenaEdgeRefusedP("open", ta64),
						func() any {
							return alAnd(
								xaAirRaArenaEdgeRefusedP("reenter", tx64),
								func() any {
									return alAnd(
										xaAirRaArenaEdgeRefusedP("unreached", ta64),
										func() any {
											return alAnd(
												xaAirRaArenaEdgeRefusedP("m3", tx64),
												func() any {
													return alAnd(
														xaAirRaArenaEdgeRefusedP("m4", ta64),
														func() any {
															return (alEqual(xaAirRaArenaEdgeAirBlame("m5", tx64), 2) &&
																alEqual(xaAirRaArenaEdgeAirBlame("m5", ta64), 2) &&
																(xaAirRaArenaEdgeAirBlame("m2", tx64) == nil) &&
																alEqual(xaAirRaArenaEdgeRefusal("closed"), []any{true, nil}) &&
																alEqual(xaAirRaArenaEdgeRefusal("fast-closed"), []any{true, nil}) &&
																alEqual(xaAirRaArenaEdgeRefusal("a64-closed"), []any{true, nil}) &&
																alEqual(xaAirRaArenaEdgeRefusal("m1"), []any{true, nil}) &&
																alEqual(xaAirRaArenaEdgeRefusal("fast-m2"), []any{true, nil}) &&
																alEqual(xaAirRaArenaEdgeRefusal("air-m1"), []any{true, nil}) &&
																alEqual(xaAirRaArenaEdgeRefusal("a64-air-m2"), []any{true, nil}))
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
	airCatch := "(func catch_test ((x val) (n i64)) -> (val)\n                       (attrs (effects alloc trap) (caps))\n                       (block entry ((x val) (n i64))\n                         (h.catch.enter (blk hblk))\n                         (= (sh i64) (l.shl (i 1) n))\n                         (= y (call.clo x sh))\n                         (h.catch.exit)\n                         (ret y))\n                       (block hblk () (attrs handler)\n                         (= r (h.cons x x))\n                         (ret r)))"
	afCatch := alTail(xaAirParseFunc(alHead(xaStdParseLisp(airCatch))))
	mcX64 := xaAirRaFromAirFn(afCatch, tx64)
	mcA64 := xaAirRaFromAirFn(afCatch, ta64)
	rcX64 := xaAirRaAllocate(mcX64, tx64)
	rcA64 := xaAirRaAllocate(mcA64, ta64)
	rcFast := xaAirRaAllocateFast(mcX64, tx64)
	ccX64 := xaAirRaCheckResult(mcX64, tx64, rcX64)
	ccA64 := xaAirRaCheckResult(mcA64, ta64, rcA64)
	ccFast := xaAirRaCheckResult(mcX64, tx64, rcFast)
	catchOk := alAnd(
		nth(0, ccX64),
		func() any {
			return alAnd(
				nth(0, ccA64),
				func() any {
					return alAnd(
						nth(0, ccFast),
						func() any {
							return alAnd(
								xaAirRaResCountedP(rcX64),
								func() any {
									return alAnd(
										(xaListLen(xaAirRaResSavedRoots(rcA64)) == 4),
										func() any {
											return alAnd(
												(xaListLen(xaAirRaResSavedRawsave(rcA64)) == 3),
												func() any {
													return alAnd(
														(xaListLen(xaAirRaResSavedFpsave(rcA64)) == 8),
														func() any {
															return xaAirRaGcSlotP(alGet(xaAirRaResLocMap(rcX64), 0))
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
	lvregs := xaAirListToVec([]any{xaAirRaMkVreg(0, "a", "val"), xaAirRaMkVreg(1, "b", "i64"), xaAirRaMkVreg(2, "c", "f64")})
	linsts := xaAirListToVec(
		[]any{
			xaAirRaMkMinst(
				"h.cons",
				[]any{xaAirRaMkUse(0, alSym("any"))},
				[]any{xaAirRaMkDef(0, alSym("any"))},
				nil,
				1,
			),
			xaAirRaMkMinst(
				"ret",
				[]any{
					xaAirRaMkUse(0, alSym("any")),
					xaAirRaMkUse(1, alSym("any")),
					xaAirRaMkUse(2, alSym("fp")),
				},
				nil,
				nil,
				0,
			),
		},
	)
	rawSpMfn := xaAirRaMkMfn(
		"raw_across_sp",
		lvregs,
		xaAirListToVec([]any{xaAirRaMkMblk(0, "entry", nil, []any{0, 1, 2}, linsts, nil, nil)}),
		true,
		nil,
		nil,
	)
	rspX64 := xaAirRaAllocate(rawSpMfn, tx64)
	rspA64 := xaAirRaAllocate(rawSpMfn, ta64)
	rawSpOk := alAnd(
		nth(0, xaAirRaCheckResult(rawSpMfn, tx64, rspX64)),
		func() any {
			return alAnd(
				nth(0, xaAirRaCheckResult(rawSpMfn, ta64, rspA64)),
				func() any {
					return alAnd(
						xaAirRaRawSlotP(alGet(xaAirRaResLocMap(rspX64), 1)),
						func() any {
							return xaAirRaRawSlotP(alGet(xaAirRaResLocMap(rspX64), 2))
						},
					)
				},
			)
		},
	)
	unrMfn := xaAirRaMkMfn(
		"unreach",
		xaAirListToVec([]any{xaAirRaMkVreg(0, "v0", "val")}),
		xaAirListToVec(
			[]any{
				xaAirRaMkMblk(
					0,
					"entry",
					nil,
					[]any{0},
					[]any{xaAirRaMkMinst("jump", nil, nil, nil, 0)},
					[]any{2},
					nil,
				),
				xaAirRaMkMblk(1, "dead", nil, nil, []any{xaAirRaMkMinst("ret", nil, nil, nil, 0)}, nil, nil),
				xaAirRaMkMblk(
					2,
					"exit",
					nil,
					nil,
					[]any{xaAirRaMkMinst("ret", []any{xaAirRaMkUse(0, alSym("any"))}, nil, nil, 0)},
					nil,
					nil,
				),
			},
		),
		nil,
		nil,
		nil,
	)
	unrOrd := xaAirRaRpoOrder(unrMfn)
	rpoOk := alEqual(unrOrd, []any{0, 2, 1})
	rX64 := xaAirRaAllocate(mfnX64, tx64)
	badLm := alPut(xaAirRaResLocMap(rX64), 1, "rax")
	badRes := []any{
		alSym("ra-result"),
		alSym("full"),
		"x86-64",
		badLm,
		xaAirRaResLocVec(rX64),
		true,
		xaAirRaResNGcSlots(rX64),
		xaAirRaResSavedRoots(rX64),
		nil,
		nil,
		xaAirRaResRawBytes(rX64),
		xaAirRaResTotalFrameBytes(rX64),
		xaAirRaResScrubPlan(rX64),
		xaAirRaResParcopies(rX64),
		xaAirRaResMoves(rX64),
		xaAirRaResOrder(rX64),
		xaAirRaResIvinfo(rX64),
	}
	negChk := xaAirRaCheckResult(mfnX64, tx64, badRes)
	airAlloca := "(func alloca_test ((n i64)) -> (i64)\n                        (attrs (effects sync) (caps))\n                        (block entry ((n i64))\n                          (= (b0 ptr) (l.alloca (i 24)))\n                          (= (b1 ptr) (l.alloca (i 8)))\n                          (= (a0 i64) (l.ptr.to.i64 b0))\n                          (l.icache.flush a0 n)\n                          (ret a0)))"
	afAlloca := alTail(xaAirParseFunc(alHead(xaStdParseLisp(airAlloca))))
	alScan := xaAirRaScanAllocas(afAlloca)
	alTot := alHead(alScan)
	alM := alTail(alScan)
	maX64 := xaAirRaFromAirFn(afAlloca, tx64)
	maA64 := xaAirRaFromAirFn(afAlloca, ta64)
	baX64 := xaAirRaBenchRun(maX64, tx64)
	baA64 := xaAirRaBenchRun(maA64, ta64)
	allocaOk := alAnd(
		(alTot == 48),
		func() any {
			return alAnd(
				alHas(alM, "b0"),
				func() any {
					return alAnd(
						(alGet(alM, "b0") == 0),
						func() any {
							return alAnd(
								alHas(alM, "b1"),
								func() any {
									return alAnd(
										(alGet(alM, "b1") == 32),
										func() any {
											return alAnd(
												nth(0, baX64),
												func() any {
													return alAnd(
														nth(1, baX64),
														func() any {
															return alAnd(nth(0, baA64), func() any { return nth(1, baA64) })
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
	stress := xaAirRaGenStressMfn(100, 10)
	bStressX64 := xaAirRaBenchRun(stress, tx64)
	bStressA64 := xaAirRaBenchRun(stress, ta64)
	airTcall := "(func tcall_fast ((x i64) (y i64) (cond b1)) -> (i64)\n                       (attrs (effects) (caps))\n                       (block entry ((x i64) (y i64) (cond b1))\n                         (br cond slow fast))\n                       (block slow ()\n                         (tailcall \"rt_slow\" x))\n                       (block fast ()\n                         (= (s i64) (l.add x y))\n                         (ret s)))"
	afTc := alTail(xaAirParseFunc(alHead(xaStdParseLisp(airTcall))))
	mtcX64 := xaAirRaFromAirFn(afTc, tx64)
	rtcX64 := xaAirRaAllocate(mtcX64, tx64)
	ctcX64 := xaAirRaCheckResult(mtcX64, tx64, rtcX64)
	tcOrd := xaAirRaResOrder(rtcX64)
	tcIvs := xaAirRaIvinfoIvs(xaAirRaResIvinfo(rtcX64))
	tcOk := alAnd(
		nth(0, ctcX64),
		func() any {
			return (alEqual(tcOrd, []any{0, 2, 1}) &&
				(xaAirRaIvinfoCalls(xaAirRaResIvinfo(rtcX64)) == nil) &&
				(alVecRef(nth(1, tcIvs), 5) == nil))
		},
	)
	ngVregs := xaAirListToVec([]any{xaAirRaMkVreg(0, "a", "i64"), xaAirRaMkVreg(1, "b", "i64")})
	ngInsts := xaAirListToVec(
		[]any{
			xaAirRaMkMinst(
				"call.rt",
				[]any{xaAirRaMkUse(0, []any{alSym("fixed"), "rdi"})},
				[]any{xaAirRaMkDef(0, []any{alSym("fixed"), "rax"})},
				xaAirRaTgtAllCaller(tx64),
				2,
			),
			xaAirRaMkMinst(
				"l.add",
				[]any{xaAirRaMkUse(0, alSym("any")), xaAirRaMkUse(1, alSym("any"))},
				[]any{xaAirRaMkDef(0, alSym("any"))},
				nil,
				0,
			),
			xaAirRaMkMinst("ret", []any{xaAirRaMkUse(0, []any{alSym("fixed"), "rax"})}, nil, nil, 0),
		},
	)
	ngMfn := xaAirRaMkMfn(
		"nogc_raw_root",
		ngVregs,
		xaAirListToVec([]any{xaAirRaMkMblk(0, "entry", nil, []any{0, 1}, ngInsts, nil, nil)}),
		nil,
		nil,
		nil,
	)
	rngX64 := xaAirRaAllocate(ngMfn, tx64)
	cngX64 := xaAirRaCheckResult(ngMfn, tx64, rngX64)
	locB := alGet(xaAirRaResLocMap(rngX64), 1)
	badNgRes := []any{
		alSym("ra-result"),
		alSym("full"),
		"x86-64",
		xaAirRaResLocMap(rngX64),
		xaAirRaResLocVec(rngX64),
		true,
		1,
		[]any{alCons(0, locB)},
		nil,
		nil,
		0,
		16,
		nil,
		nil,
		nil,
		xaAirRaResOrder(rngX64),
		xaAirRaResIvinfo(rngX64),
	}
	negRawRoot := xaAirRaCheckResult(ngMfn, tx64, badNgRes)
	rawRootOk := alAnd(
		nth(0, cngX64),
		func() any {
			return alAnd(
				(!alTruthy(xaAirRaResCountedP(rngX64))),
				func() any {
					return alAnd(
						stringp(locB),
						func() any {
							return alAnd(
								xaAirRaTgtIsRootP(tx64, locB),
								func() any {
									return alAnd(
										xaAirRaInListP(locB, xaAirRaResSavedRoots(rngX64)),
										func() any {
											return (nth(0, negRawRoot) == nil)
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
	livBm := xaAirRaLiveness(mtcX64, tcOrd, 0)
	livGen := xaAirRaLivenessGeneral(mtcX64, tcOrd, 0)
	livEqOk := alAnd(
		alEqual(nth(0, livBm), nth(0, livGen)),
		func() any {
			return alAnd(
				alEqual(nth(1, livBm), nth(1, livGen)),
				func() any {
					return alAnd(xaAirRaLivMultiOkP(90), func() any { return xaAirRaLivMultiOkP(180) })
				},
			)
		},
	)
	csMfn := xaAirRaMkMfn(
		"csp_neg",
		xaAirListToVec([]any{xaAirRaMkVreg(0, "x", "i64"), xaAirRaMkVreg(1, "p", "ptr")}),
		xaAirListToVec(
			[]any{
				xaAirRaMkMblk(
					0,
					"entry",
					nil,
					[]any{0},
					xaAirListToVec(
						[]any{
							xaAirRaMkMinst("l.alloc", nil, []any{xaAirRaMkDef(1, alSym("any"))}, []any{"rax", "rcx"}, 257),
							xaAirRaMkMinst("ret", []any{xaAirRaMkUse(0, alSym("any"))}, nil, nil, 0),
						},
					),
					nil,
					nil,
				),
			},
		),
		true,
		nil,
		nil,
	)
	csRes := xaAirRaAllocate(csMfn, tx64)
	csReg := alGet(xaAirRaResLocMap(csRes), 0)
	csBad := []any{
		alSym("ra-result"),
		alSym("full"),
		"x86-64",
		xaAirRaResLocMap(csRes),
		xaAirRaResLocVec(csRes),
		xaAirRaResCountedP(csRes),
		xaAirRaResNGcSlots(csRes),
		xaAirRaResSavedRoots(csRes),
		nil,
		nil,
		0,
		xaAirRaResTotalFrameBytes(csRes),
		xaAirRaResScrubPlan(csRes),
		xaAirRaResParcopies(csRes),
		xaAirRaResMoves(csRes),
		xaAirRaResOrder(csRes),
		xaAirRaResIvinfo(csRes),
		[]any{alCons(2, []any{[]any{csReg, []any{alSym("raw-slot"), -5}, alSym("raw-int")}})},
	}
	bsMfn := xaAirRaMkMfn(
		"csp_bare",
		xaAirListToVec([]any{xaAirRaMkVreg(0, "v", "val"), xaAirRaMkVreg(1, "n", "i64"), xaAirRaMkVreg(2, "p", "ptr")}),
		xaAirListToVec(
			[]any{
				xaAirRaMkMblk(
					0,
					"entry",
					nil,
					[]any{0, 1},
					xaAirListToVec(
						[]any{
							xaAirRaMkMinst("l.alloc", nil, []any{xaAirRaMkDef(2, alSym("any"))}, []any{"rax", "rcx"}, 256),
							xaAirRaMkMinst(
								"ret",
								[]any{xaAirRaMkUse(0, alSym("any")), xaAirRaMkUse(1, alSym("any"))},
								nil,
								nil,
								0,
							),
						},
					),
					nil,
					nil,
				),
			},
		),
		nil,
		nil,
		nil,
	)
	bsRes := xaAirRaAllocate(bsMfn, tx64)
	bsBad := []any{
		alSym("ra-result"),
		alSym("full"),
		"x86-64",
		alPut(alPut(alPut(map[any]any{}, 0, []any{alSym("raw-slot"), 0}), 1, "rbx"), 2, "rax"),
		[]any{[]any{alSym("raw-slot"), 0}, "rbx", "rax"},
		nil,
		0,
		[]any{"rbx"},
		nil,
		nil,
		16,
		16,
		nil,
		nil,
		nil,
		[]any{0},
		xaAirRaBuildIntervalsCore(bsMfn, []any{0}, []any{nil}, []any{nil}, true),
		nil,
	}
	cspOk := alAnd(
		nth(0, xaAirRaCheckResult(csMfn, tx64, csRes)),
		func() any {
			return alAnd(
				stringp(csReg),
				func() any {
					return alAnd(
						(nth(0, xaAirRaCheckResult(csMfn, tx64, csBad)) == nil),
						func() any {
							return alAnd(
								nth(0, xaAirRaCheckResult(bsMfn, tx64, bsRes)),
								func() any {
									return alAnd(
										xaAirRaResCountedP(bsRes),
										func() any {
											return (nth(0, xaAirRaCheckResult(bsMfn, tx64, bsBad)) == nil)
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
	ccChainOk := alAnd(
		xaAirRaCcdTestP(),
		func() any {
			return alAnd(
				xaAirRaCcChainOkP(64, tx64),
				func() any {
					return alAnd(
						xaAirRaCcChainOkP(65, tx64),
						func() any {
							return alAnd(xaAirRaCcChainOkP(64, ta64), func() any { return xaAirRaCcChainOkP(65, ta64) })
						},
					)
				},
			)
		},
	)
	fastAeMfn := xaAirRaMkMfn(
		"fast_ae_cold",
		xaAirListToVec([]any{xaAirRaMkVreg(0, "a", "val"), xaAirRaMkVreg(1, "b", "val"), xaAirRaMkVreg(2, "r", "val")}),
		xaAirListToVec(
			[]any{
				xaAirRaMkMblk(
					0,
					"entry",
					nil,
					nil,
					xaAirListToVec(
						[]any{
							xaAirRaMkMinst("h.arena.enter", nil, nil, nil, 16),
							xaAirRaMkMinst("l.alloc", nil, []any{xaAirRaMkDef(0, alSym("any"))}, nil, 257),
							xaAirRaMkMinst("l.alloc", nil, []any{xaAirRaMkDef(1, alSym("any"))}, nil, 257),
							xaAirRaMkMinst("br", []any{xaAirRaMkUse(0, alSym("any"))}, nil, nil, 0),
						},
					),
					[]any{1, 2},
					nil,
				),
				xaAirRaMkMblk(
					1,
					"mid",
					nil,
					nil,
					xaAirListToVec(
						[]any{
							xaAirRaMkMinst(
								"h.arena.exit",
								[]any{xaAirRaMkUse(0, alSym("any"))},
								[]any{xaAirRaMkDef(2, alSym("any"))},
								nil,
								33,
							),
							xaAirRaMkMinst("jmp", nil, nil, nil, 0),
						},
					),
					[]any{3},
					nil,
				),
				xaAirRaMkMblk(
					2,
					"cold",
					true,
					nil,
					xaAirListToVec([]any{xaAirRaMkMinst("ret", []any{xaAirRaMkUse(1, alSym("any"))}, nil, nil, 0)}),
					nil,
					nil,
				),
				xaAirRaMkMblk(
					3,
					"exit",
					nil,
					nil,
					xaAirListToVec([]any{xaAirRaMkMinst("ret", []any{xaAirRaMkUse(2, alSym("any"))}, nil, nil, 0)}),
					nil,
					nil,
				),
			},
		),
		true,
		nil,
		nil,
	)
	fastAeX64 := xaAirRaAllocateFast(fastAeMfn, tx64)
	fastAeA64 := xaAirRaAllocateFast(fastAeMfn, ta64)
	fastAeChkX64 := xaAirRaCheckResult(fastAeMfn, tx64, fastAeX64)
	fastAeChkA64 := xaAirRaCheckResult(fastAeMfn, ta64, fastAeA64)
	fastAeIv := xaAirRaResIvinfo(fastAeX64)
	fastAeLinPlan := xaAirRaBuildScrubPlan(
		xaAirRaIvinfoArenaExits(fastAeIv),
		xaAirRaIvinfoIvs(fastAeIv),
		xaAirRaResLocMap(fastAeX64),
		tx64,
		nil,
	)
	fastAeB0Plan := xaAirRaBuildScrubPlanFast(
		xaAirRaIvinfoArenaExits(fastAeIv),
		alVecRef(fastAeMfn, 3),
		xaAirRaResOrder(fastAeX64),
		xaAirRaIvinfoBlkSpans(fastAeIv),
		xaAirRaIvinfoIvs(fastAeIv),
		xaAirRaResLocMap(fastAeX64),
		tx64,
		0,
		0,
		nil,
	)
	fastAeOk := alAnd(
		alEqual(xaAirRaResOrder(fastAeX64), []any{0, 1, 3, 2}),
		func() any {
			return alAnd(
				alEqual(xaAirRaResOrder(fastAeA64), []any{0, 1, 3, 2}),
				func() any {
					return alAnd(
						nth(0, fastAeChkX64),
						func() any {
							return alAnd(
								nth(0, fastAeChkA64),
								func() any {
									return (alEqual(fastAeB0Plan, fastAeLinPlan) &&
										(!(alEqual(xaAirRaResScrubPlan(fastAeX64), fastAeLinPlan))))
								},
							)
						},
					)
				},
			)
		},
	)
	ceArMfn := xaAirRaMkMfn(
		"catch_arena_snap",
		xaAirListToVec(
			[]any{
				xaAirRaMkVreg(0, "d0", "val"),
				xaAirRaMkVreg(1, "in_r", "val"),
				xaAirRaMkVreg(2, "out_r", "val"),
			},
		),
		xaAirListToVec(
			[]any{
				xaAirRaMkMblkHn(
					0,
					"entry",
					nil,
					nil,
					nil,
					[]any{
						xaAirRaMkMinst("h.arena.enter", nil, nil, nil, 16),
						xaAirRaMkMinst("l.alloc", nil, []any{xaAirRaMkDef(0, alSym("any"))}, nil, 257),
						xaAirRaMkMinst("h.catch.enter", nil, nil, nil, 65),
						xaAirRaMkMinst("h.arena.enter", nil, nil, nil, 16),
						xaAirRaMkMinst("jump", nil, nil, nil, 0),
					},
					[]any{1, 4},
					[]any{1},
					nil,
					[]any{alCons(2, 4)},
				),
				xaAirRaMkMblkHn(
					1,
					"inner_a",
					nil,
					nil,
					nil,
					[]any{xaAirRaMkMinst("call", nil, nil, nil, 3), xaAirRaMkMinst("jump", nil, nil, nil, 0)},
					[]any{2, 4},
					[]any{2},
					nil,
					nil,
				),
				xaAirRaMkMblkHn(
					2,
					"inner_b",
					nil,
					nil,
					nil,
					[]any{
						xaAirRaMkMinst(
							"h.arena.exit",
							[]any{xaAirRaMkUse(0, alSym("any"))},
							[]any{xaAirRaMkDef(1, alSym("any"))},
							nil,
							33,
						),
						xaAirRaMkMinst("h.catch.exit", nil, nil, nil, 129),
						xaAirRaMkMinst("jump", nil, nil, nil, 0),
					},
					[]any{3},
					[]any{3},
					nil,
					nil,
				),
				xaAirRaMkMblkHn(
					3,
					"join_exit",
					nil,
					nil,
					nil,
					[]any{
						xaAirRaMkMinst(
							"h.arena.exit",
							[]any{xaAirRaMkUse(1, alSym("any"))},
							[]any{xaAirRaMkDef(2, alSym("any"))},
							nil,
							33,
						),
						xaAirRaMkMinst("ret", []any{xaAirRaMkUse(2, alSym("any"))}, nil, nil, 0),
					},
					nil,
					nil,
					nil,
					nil,
				),
				xaAirRaMkMblkHn(
					4,
					"catch_h",
					true,
					true,
					nil,
					[]any{xaAirRaMkMinst("jump", nil, nil, nil, 0)},
					[]any{3},
					[]any{3},
					nil,
					nil,
				),
			},
		),
		true,
		true,
		nil,
	)
	ceArCfg := xaAirRaComputeArenaCfg(xaAirRaMfnBlks(ceArMfn), xaAirRaLinOrder(ceArMfn))
	ceArX64 := xaAirRaAllocate(ceArMfn, tx64)
	ceArA64 := xaAirRaAllocate(ceArMfn, ta64)
	ceArFx64 := xaAirRaAllocateFast(ceArMfn, tx64)
	ceArFa64 := xaAirRaAllocateFast(ceArMfn, ta64)
	ceArOk := alAnd(
		alEqual(alGet(alTail(ceArCfg), 4), []any{1}),
		func() any {
			return alAnd(
				alEqual(alGet(alTail(ceArCfg), 3), []any{1}),
				func() any {
					return alAnd(
						nth(0, xaAirRaCheckResult(ceArMfn, tx64, ceArX64)),
						func() any {
							return alAnd(
								nth(0, xaAirRaCheckResult(ceArMfn, ta64, ceArA64)),
								func() any {
									return alAnd(
										nth(0, xaAirRaCheckResult(ceArMfn, tx64, ceArFx64)),
										func() any {
											return alAnd(
												nth(0, xaAirRaCheckResult(ceArMfn, ta64, ceArFa64)),
												func() any {
													return alAnd(
														xaAirRaInListP(
															alGet(xaAirRaResLocMap(ceArX64), 0),
															nth(1, nth(1, xaAirRaResScrubPlan(ceArX64))),
														),
														func() any {
															return xaAirRaInListP(
																alGet(xaAirRaResLocMap(ceArA64), 0),
																nth(1, nth(1, xaAirRaResScrubPlan(ceArA64))),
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
	return []any{
		alAnd(
			pc1,
			func() any {
				return alAnd(
					pc2,
					func() any {
						return alAnd(
							pc3,
							func() any {
								return alAnd(
									pcA64SimdFpOk,
									func() any {
										return alAnd(
											pcErrTmp,
											func() any {
												return alAnd(
													pcErrDup,
													func() any {
														return alAnd(
															nth(0, bAirX64),
															func() any {
																return alAnd(
																	nth(1, bAirX64),
																	func() any {
																		return alAnd(
																			nth(0, bAirA64),
																			func() any {
																				return alAnd(
																					nth(1, bAirA64),
																					func() any {
																						return alAnd(
																							arenaNestedOk,
																							func() any {
																								return alAnd(
																									arenaHandlerOk,
																									func() any {
																										return alAnd(
																											arenaEdgeOk,
																											func() any {
																												return alAnd(
																													catchOk,
																													func() any {
																														return alAnd(
																															rawSpOk,
																															func() any {
																																return alAnd(
																																	rpoOk,
																																	func() any {
																																		return alAnd(
																																			allocaOk,
																																			func() any {
																																				return alAnd(
																																					tcOk,
																																					func() any {
																																						return alAnd(
																																							rawRootOk,
																																							func() any {
																																								return alAnd(
																																									livEqOk,
																																									func() any {
																																										return alAnd(
																																											cspOk,
																																											func() any {
																																												return alAnd(
																																													ccChainOk,
																																													func() any {
																																														return alAnd(
																																															fastAeOk,
																																															func() any {
																																																return alAnd(
																																																	ceArOk,
																																																	func() any {
																																																		return alAnd(
																																																			xaAirRaSpillHomesTest(),
																																																			func() any {
																																																				return alAnd(
																																																					xaAirRaCompactCrossingTest(tx64),
																																																					func() any {
																																																						return alAnd(
																																																							xaAirRaCompactCrossingTest(ta64),
																																																							func() any {
																																																								return alAnd(
																																																									(nth(0, negChk) == nil),
																																																									func() any {
																																																										return alAnd(
																																																											nth(0, bStressX64),
																																																											func() any {
																																																												return alAnd(
																																																													nth(1, bStressX64),
																																																													func() any {
																																																														return alAnd(nth(0, bStressA64), func() any { return nth(1, bStressA64) })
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
		),
		[]any{alSym("parcopy"), pc1, pc2, pc3, pcA64SimdFpOk, pcErrTmp, pcErrDup},
		[]any{alSym("air-x64"), nth(0, bAirX64), nth(1, bAirX64), nth(4, bAirX64)},
		[]any{alSym("air-a64"), nth(0, bAirA64), nth(1, bAirA64), nth(4, bAirA64)},
		[]any{alSym("nested-arena"), arenaNestedOk},
		[]any{alSym("arena-handler"), arenaHandlerOk},
		[]any{alSym("arena-edge"), arenaEdgeOk},
		[]any{alSym("catch"), catchOk},
		[]any{alSym("raw-sp"), rawSpOk},
		[]any{alSym("rpo"), rpoOk},
		[]any{alSym("alloca"), allocaOk},
		[]any{alSym("tailcall-rpo"), tcOk},
		[]any{alSym("raw-root"), rawRootOk},
		[]any{alSym("liv-bm-eq"), livEqOk},
		[]any{alSym("cc-chain"), ccChainOk},
		[]any{alSym("fast-ae"), fastAeOk, fastAeChkX64, fastAeChkA64},
		[]any{alSym("catch-arena-snap"), ceArOk},
		[]any{alSym("neg-caught"), (nth(0, negChk) == nil)},
		[]any{alSym("stress-x64"), bStressX64},
		[]any{alSym("stress-a64"), bStressA64},
	}
}

