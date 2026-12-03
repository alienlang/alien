// [Alien pure view (go) | 525 fns, 0 structs | 0 effectful]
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

// Extracts set bit indices from a bitmask into an ascending integer list.
func xaAirRaBmToListLoop(m int64, v int64, acc XaAirRaIset) XaAirRaIset {
	if (m == 0) {
		return reverse(acc)
	} else {
		nacc := func() any { if (!((m & 1) == 0)) { return alCons(v, acc) }; return acc }()
		return xaAirRaBmToListLoop(alShr(m, 1), alWrap((v + 1)), nacc)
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

// Stable, polymorphic tail-recursive bottom-up merge sort parameterized by a checked comparator.
func xaAirRaSortBy[A any](xs []A, lt XaAirRaCmp[A]) []A {
	if ((xs == nil) || (alTail(xs) == nil)) {
		return xs
	} else {
		return xaAirRaMsortOuterBy(xaAirRaMsortWrap(xs, nil), lt)
	}
}

// Merges adjacent pairs of sorted runs for one bottom-up merge-sort level.
func xaAirRaMsortPass(runs []any, cmpKind any, acc []any) []any {
	if (runs == nil) {
		return reverse(acc)
	} else if (alTail(runs) == nil) {
		return reverse(alCons(alHead(runs), acc))
	} else {
		return xaAirRaMsortPass(
			alTail(alTail(runs)),
			cmpKind,
			alCons(xaAirRaMsortMerge(alHead(runs), alHead(alTail(runs)), cmpKind, nil), acc),
		)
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
		return xaAirRaSortBy(xs, xaAirRaCmpIvStartLt)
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

// Canonicalizes an arbitrary integer list into a sorted, deduplicated integer set.
func xaAirRaIsetFromList(xs XaAirRaIset) XaAirRaIset {
	if (xs == nil) {
		return nil
	} else {
		return xaAirRaDedupSortedIntLoop(xaAirRaSortBy(xs, xaAirRaCmpIntLt), 0, nil, nil)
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

// Constructs a target register descriptor with pre-indexed class maps and combined unprotected pools.
func xaAirRaMkTarget(name string, root XaAirRaRegList, rawsave XaAirRaRegList, scratch XaAirRaRegList, fp XaAirRaRegList, fpsave XaAirRaRegList, pinned XaAirRaRegList, reserved XaAirRaRegList, stackAlign int64, args XaAirRaRegList, rets XaAirRaRegList) []any {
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

// AIR -> Mock-MIR Bridge (xa-air-ra-from-air-fn)
// Assigns dense sequential vreg IDs to ordered AIR variables and builds name-to-vid and vid-to-rep maps.
func xaAirRaBridgeVregsLoop(vars any, valtbl any, vid any, vmap any, vrepM any, acc any) any {
	if (vars == nil) {
		return []any{vmap, vrepM, xaAirListToVec(reverse(acc))}
	} else {
		nm := alHead(vars)
		ty := xaAirVValType(nm, valtbl)
		rep := xaAirRaNormRep(func() any { if (ty == nil) { return "val" }; return ty }())
		return xaAirRaBridgeVregsLoop(
			alTail(vars),
			valtbl,
			alWrap((vid + 1)),
			alPut(vmap, nm, vid),
			alPut(vrepM, vid, rep),
			alCons(xaAirRaMkVreg(vid, nm, rep), acc),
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
		vid := alGet(vmap, nm)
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
		vid := alGet(vmap, xaAirVDstName(alHead(dsts)))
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
			vid := alGet(vmap, xaAirVOpArg1(a))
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
				rep0 := alGet(vrepM, vid)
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
		rep0 := alGet(vrepM, vid)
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
	cloCallP := (alEqual(opstr, "call.clo") || alEqual(opstr, "h.mv.call"))
	ngAttr := xaAirVGetAttr(attrs, "nogc")
	aeres := xaAirVAttrEffMask(attrs, 0, nil)
	nogcCallP := (alEqual(opstr, "call.rt") &&
		(!(ngAttr == nil)) &&
		(!(alTail(ngAttr) == nil)) &&
		((alTail(aeres) & 28) == 0) &&
		(xaAirVHasAttrP(attrs, "safepoint") == nil))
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
		if (alTruthy(callP) || alTruthy(arenaExitP) || alTruthy(safepointP) || alTruthy(arenaEnterP)) {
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
			vid := alGet(vmap, xaAirVOpArg1(aop))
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

// Returns true if any MIR instruction in a list has at least one bit set from the given flags mask.
func xaAirRaBridgeAnyFlagP(minsts any, mask any) any {
	if (minsts == nil) {
		return nil
	} else if (!((xaAirRaMinstFlags(alHead(minsts)) & mask) == 0)) {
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
		succs := xaAirRaIsetFromList(xaAppendFast(abnSuccs, xaAppendFast(alHead(hcaseRefs), alHead(trefs))))
		ecs := xaAppendFast(alTail(hcaseRefs), alTail(trefs))
		blkCatch := alOr(
			handlerP,
			func() any {
				return alOr(
					xaAirRaBridgeAnyFlagP(minsts, 64),
					func() any {
						return alOr(xaAirRaBridgeAnyFlagP(minsts, 128), func() any { return cretP })
					},
				)
			},
		)
		blkSp := alOr(blkCatch, func() any { return xaAirRaBridgeAnyFlagP(minsts, 1) })
		mblk := xaAirRaMkMblkH(i, bname, coldP, handlerP, params, minsts, succs, ecs)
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

// Heuristically identifies cold blocks (cold/handler attr, trap/tailcall terminator, or slow/err/oob label) to defer in layout.
func xaAirRaRpoColdBlkP(blk any) any {
	return alOr(
		xaAirRaMblkColdP(blk),
		func() any {
			return alOr(
				xaAirRaMblkHandlerP(blk),
				func() any {
					return func() any {
						minsts := xaAirRaMblkMinsts(blk)
						nm := alLen(minsts)
						tmOp := func() any { if (nm > 0) { return xaAirRaMinstOp(alVecRef(minsts, alWrap((nm - 1)))) }; return "" }()
						return alOr(
							xaAirVTailcallOpP(tmOp),
							func() any {
								return alOr(
									alEqual(tmOp, "trap"),
									func() any {
										return func() any {
											low := stringDowncase(alStr(xaAirRaMblkName(blk)))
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
			return xaAirRaRpoHeadsLoop(remStk, blks, nblks, vis, alPut(onstk, bid, nil), heads)
		} else {
			s := alHead(remSuccs)
			nstk := alCons(alCons(bid, alTail(remSuccs)), remStk)
			if ((s < 0) || (s >= nblks)) {
				return xaAirRaRpoHeadsLoop(nstk, blks, nblks, vis, onstk, heads)
			} else if (!(alGet(onstk, s) == nil)) {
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
			} else if alHas(vis, s) {
				return xaAirRaRpoHeadsLoop(nstk, blks, nblks, vis, onstk, heads)
			} else {
				return xaAirRaRpoHeadsLoop(
					alCons(alCons(s, xaAirRaMblkSuccs(alVecRef(blks, s))), nstk),
					blks,
					nblks,
					alPut(vis, s, true),
					alPut(onstk, s, true),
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
	ss := xaAirRaRpoSplitSuccs(xaAirRaMblkSuccs(alVecRef(blks, bid)), coldV, nil, nil)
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
			if ((s >= 0) && (s < nblks) && (!(alHas(vis, s)))) {
				ssuccs := xaAirRaRpoOrderSuccs(s, blks, coldV, heads, nblks)
				return xaAirRaRpoDfsLoop(
					alCons(alCons(s, ssuccs), nstk),
					blks,
					coldV,
					heads,
					nblks,
					alPut(vis, s, true),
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
	} else if (!(alHas(vis, i))) {
		ssuccs := xaAirRaRpoOrderSuccs(i, blks, coldV, heads, nblks)
		res := xaAirRaRpoDfsLoop([]any{alCons(i, ssuccs)}, blks, coldV, heads, nblks, alPut(vis, i, true), nil)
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
		coldP := xaAirRaMblkColdP(alVecRef(blks, bid))
		if alTruthy(coldP) {
			return xaAirRaRpoPartitionCold(alTail(order), blks, hotAcc, alCons(bid, coldAcc))
		} else {
			return xaAirRaRpoPartitionCold(alTail(order), blks, alCons(bid, hotAcc), coldAcc)
		}
	}
}

// Computes the linear block order for interval numbering with entry block 0 first and cold/unreachable blocks last.
func xaAirRaRpoOrder(mfn any) any {
	blks := xaAirRaMfnBlks(mfn)
	nblks := alLen(blks)
	if (nblks == 0) {
		return nil
	} else {
		coldV := xaAirRaRpoColdVecLoop(blks, 0, nblks, nil)
		heads := xaAirRaRpoHeadsLoop(
			[]any{alCons(0, xaAirRaMblkSuccs(alVecRef(blks, 0)))},
			blks,
			nblks,
			alPut(map[any]any{}, 0, true),
			alPut(map[any]any{}, 0, true),
			map[any]any{},
		)
		s0 := xaAirRaRpoOrderSuccs(0, blks, coldV, heads, nblks)
		res0 := xaAirRaRpoDfsLoop(
			[]any{alCons(0, s0)},
			blks,
			coldV,
			heads,
			nblks,
			alPut(map[any]any{}, 0, true),
			nil,
		)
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
		return xaAirRaLivOpndsVids(alTail(opnds), alCons(xaAirRaOpndVid(alHead(opnds)), acc))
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
		v := xaAirRaOpndVid(alHead(opnds))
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
		v := xaAirRaOpndVid(alHead(opnds))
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
		r1 := xaAirRaLivScanUseOpnds(xaAirRaMinstUses(mi), defM, useM, useAcc)
		r2 := xaAirRaLivScanDefOpnds(xaAirRaMinstDefs(mi), defM, defAcc)
		return xaAirRaLivBlkUdInsts(minsts, alWrap((i + 1)), n, alHead(r1), alHead(r2), alTail(r1), alTail(r2))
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

// Builds a per-successor map of sorted edge-copy source vreg sets for a block.
func xaAirRaLivEcMapLoop(ecs any, ecMap any) any {
	if (ecs == nil) {
		return ecMap
	} else {
		e := alHead(ecs)
		sbid := nth(0, e)
		srcs := xaAirRaIsetFromList(xaAirRaLivEcSrcs(nth(1, e), nil))
		prev := alGet(ecMap, sbid)
		merged := func() any { if (prev == nil) { return srcs }; return xaAirRaIsetUnion(prev, srcs) }()
		return xaAirRaLivEcMapLoop(alTail(ecs), alPut(ecMap, sbid, merged))
	}
}

// Populates reverse CFG predecessor lists so liveness changes propagate backward to predecessors.
func xaAirRaLivAddPreds(succs any, bid any, nblks any, predsMap any) any {
	if (succs == nil) {
		return predsMap
	} else {
		s := alHead(succs)
		if ((s >= 0) && (s < nblks)) {
			cur := alGet(predsMap, s)
			upd := func() any { if alTruthy(xaAirRaInListP(bid, cur)) { return cur }; return alCons(bid, cur) }()
			return xaAirRaLivAddPreds(alTail(succs), bid, nblks, alPut(predsMap, s, upd))
		} else {
			return xaAirRaLivAddPreds(alTail(succs), bid, nblks, predsMap)
		}
	}
}

// Precomputes per-block use, def, param, edge-copy, and predecessor tables before the general liveness worklist.
func xaAirRaLivPrecomputeLoop(blks any, i any, nblks any, useAcc any, defAcc any, paramAcc any, ecAcc any, predsMap any) any {
	if (i >= nblks) {
		return []any{
			xaAirListToVec(reverse(useAcc)),
			xaAirListToVec(reverse(defAcc)),
			xaAirListToVec(reverse(paramAcc)),
			xaAirListToVec(reverse(ecAcc)),
			predsMap,
		}
	} else {
		blk := alVecRef(blks, i)
		minsts := xaAirRaMblkMinsts(blk)
		ud := xaAirRaLivBlkUdInsts(minsts, 0, alLen(minsts), map[any]any{}, map[any]any{}, nil, nil)
		pIset := xaAirRaIsetFromList(xaAirRaMblkParams(blk))
		ecMap := xaAirRaLivEcMapLoop(xaAirRaMblkEdgeCopies(blk), map[any]any{})
		pm1 := xaAirRaLivAddPreds(xaAirRaMblkSuccs(blk), i, nblks, predsMap)
		return xaAirRaLivPrecomputeLoop(
			blks,
			alWrap((i + 1)),
			nblks,
			alCons(alHead(ud), useAcc),
			alCons(alTail(ud), defAcc),
			alCons(pIset, paramAcc),
			alCons(ecMap, ecAcc),
			pm1,
		)
	}
}

// Converts the predecessor adjacency map into a block-indexed vector for O(1) lookup during iteration.
func xaAirRaLivPredsVecLoop(i any, nblks any, predsMap any, acc any) any {
	if (i >= nblks) {
		return xaAirListToVec(reverse(acc))
	} else {
		cur := alGet(predsMap, i)
		return xaAirRaLivPredsVecLoop(
			alWrap((i + 1)),
			nblks,
			predsMap,
			alCons(func() any { if (cur == nil) { return nil }; return reverse(cur) }(), acc),
		)
	}
}

// Enqueues predecessor blocks onto the liveness FIFO queue while deduplicating via `in-wl`.
func xaAirRaLivQPush(bs any, q any, inWl any) any {
	if (bs == nil) {
		return alCons(q, inWl)
	} else {
		b := alHead(bs)
		if (!(alHas(inWl, b))) {
			return xaAirRaLivQPush(alTail(bs), xaAirRaQPush(b, q), alPut(inWl, b, true))
		} else {
			return xaAirRaLivQPush(alTail(bs), q, inWl)
		}
	}
}

// Evaluates `live-out(B) = U_{S in succs(B)} ((live-in(S) \ params(S)) U ec-srcs(B->S))` on sorted integer sets.
func xaAirRaLivComputeOut(succs any, nblks any, liveIn any, paramVec any, ecMap any, acc any) any {
	if (succs == nil) {
		return acc
	} else {
		s := alHead(succs)
		if ((s >= 0) && (s < nblks)) {
			sIn := alGet(liveIn, s)
			sParams := alVecRef(paramVec, s)
			ecSrcs := alGet(ecMap, s)
			edgeLive := xaAirRaIsetUnion(xaAirRaIsetDiff(sIn, sParams), ecSrcs)
			return xaAirRaLivComputeOut(
				alTail(succs),
				nblks,
				liveIn,
				paramVec,
				ecMap,
				xaAirRaIsetUnion(acc, edgeLive),
			)
		} else {
			return xaAirRaLivComputeOut(alTail(succs), nblks, liveIn, paramVec, ecMap, acc)
		}
	}
}

// Backward chaotic worklist computing sorted-set `live-in`/`live-out` fixpoints with an iteration cap against DoS.
func xaAirRaLivWlLoop(q any, inWl any, blks any, nblks any, useVec any, defVec any, paramVec any, ecVec any, predsVec any, liveIn any, liveOut any, iters any, maxIters any) any {
	if alTruthy(xaAirRaQEmptyP(q)) {
		return []any{liveIn, liveOut, iters, nil}
	} else if ((maxIters > 0) && (iters >= maxIters)) {
		return []any{liveIn, liveOut, iters, true}
	} else {
		pop := xaAirRaQPop(q)
		bid := alHead(pop)
		q1 := alTail(pop)
		inWl1 := alDel(inWl, bid)
		blk := alVecRef(blks, bid)
		succs := xaAirRaMblkSuccs(blk)
		ecMap := alVecRef(ecVec, bid)
		newOut := xaAirRaLivComputeOut(succs, nblks, liveIn, paramVec, ecMap, nil)
		newIn := xaAirRaIsetUnion(alVecRef(useVec, bid), xaAirRaIsetDiff(newOut, alVecRef(defVec, bid)))
		oldIn := alGet(liveIn, bid)
		oldOut := alGet(liveOut, bid)
		liveOut1 := func() any { if alTruthy(xaAirRaIsetEqP(oldOut, newOut)) { return liveOut }; return alPut(liveOut, bid, newOut) }()
		if alTruthy(xaAirRaIsetEqP(oldIn, newIn)) {
			return xaAirRaLivWlLoop(
				q1,
				inWl1,
				blks,
				nblks,
				useVec,
				defVec,
				paramVec,
				ecVec,
				predsVec,
				liveIn,
				liveOut1,
				alWrap((iters + 1)),
				maxIters,
			)
		} else {
			liveIn1 := alPut(liveIn, bid, newIn)
			pr := xaAirRaLivQPush(alVecRef(predsVec, bid), q1, inWl1)
			return xaAirRaLivWlLoop(
				alHead(pr),
				alTail(pr),
				blks,
				nblks,
				useVec,
				defVec,
				paramVec,
				ecVec,
				predsVec,
				liveIn1,
				liveOut1,
				alWrap((iters + 1)),
				maxIters,
			)
		}
	}
}

// Materializes a block-keyed liveness map into a dense vector indexed by block ID.
func xaAirRaLivMapToVecLoop(i any, n any, m any, acc any) any {
	if (i >= n) {
		return xaAirListToVec(reverse(acc))
	} else {
		return xaAirRaLivMapToVecLoop(alWrap((i + 1)), n, m, alCons(alGet(m, i), acc))
	}
}

// Checks whether every vreg ID fits in `0..59`, enabling the fast 60-bit fixnum bitmask liveness path.
func xaAirRaLivVregsBmOkP(vregs any, i any, n any) any {
	if (i >= n) {
		return true
	} else {
		vid := xaAirRaVregId(alVecRef(vregs, i))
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
		v := xaAirRaOpndVid(alHead(opnds))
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
		v := xaAirRaOpndVid(alHead(opnds))
		if ((!numberp(v)) || (v < 0) || (v >= 60)) {
			return -1
		} else {
			return xaAirRaLivBmScanDefs(alTail(opnds), (defBm | alWrap(alShl(1, v))))
		}
	}
}

// Computes a block's bitmask `(use-bm . def-bm)` pair, bailing out with `nil` if any vreg exceeds 59.
func xaAirRaLivBmBlkUdInsts(minsts any, i any, n any, useBm any, defBm any) any {
	if (i >= n) {
		return alCons(useBm, defBm)
	} else {
		mi := alVecRef(minsts, i)
		ubm := xaAirRaLivBmScanUses(xaAirRaMinstUses(mi), defBm, useBm)
		if (ubm < 0) {
			return nil
		} else {
			dbm := xaAirRaLivBmScanDefs(xaAirRaMinstDefs(mi), defBm)
			if (dbm < 0) {
				return nil
			} else {
				return xaAirRaLivBmBlkUdInsts(minsts, alWrap((i + 1)), n, ubm, dbm)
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

// Builds a per-successor map of edge-copy source bitmasks, returning `nil` if fallback to general sets is needed.
func xaAirRaLivBmEcMapLoop(ecs any, ecMap any) any {
	if (ecs == nil) {
		return ecMap
	} else {
		e := alHead(ecs)
		sbid := nth(0, e)
		srcs := xaAirRaLivBmEcSrcs(nth(1, e), 0)
		if (srcs < 0) {
			return nil
		} else {
			prev := alGet(ecMap, sbid)
			merged := func() any { if (prev == nil) { return srcs }; return (prev | srcs) }()
			return xaAirRaLivBmEcMapLoop(alTail(ecs), alPut(ecMap, sbid, merged))
		}
	}
}

// Precomputes bitmask use/def/param/edge-copy tables and predecessor lists for small-vreg functions.
func xaAirRaLivBmPrecomputeLoop(blks any, i any, nblks any, useAcc any, defAcc any, paramAcc any, ecAcc any, predsMap any) any {
	if (i >= nblks) {
		return []any{
			xaAirListToVec(reverse(useAcc)),
			xaAirListToVec(reverse(defAcc)),
			xaAirListToVec(reverse(paramAcc)),
			xaAirListToVec(reverse(ecAcc)),
			predsMap,
		}
	} else {
		blk := alVecRef(blks, i)
		minsts := xaAirRaMblkMinsts(blk)
		ud := xaAirRaLivBmBlkUdInsts(minsts, 0, alLen(minsts), 0, 0)
		if (ud == nil) {
			return nil
		} else {
			pBm := xaAirRaBmFromListLoop(xaAirRaMblkParams(blk), 0)
			if (pBm < 0) {
				return nil
			} else {
				ecMap := xaAirRaLivBmEcMapLoop(xaAirRaMblkEdgeCopies(blk), map[any]any{})
				if (ecMap == nil) {
					return nil
				} else {
					pm1 := xaAirRaLivAddPreds(xaAirRaMblkSuccs(blk), i, nblks, predsMap)
					return xaAirRaLivBmPrecomputeLoop(
						blks,
						alWrap((i + 1)),
						nblks,
						alCons(alHead(ud), useAcc),
						alCons(alTail(ud), defAcc),
						alCons(pBm, paramAcc),
						alCons(ecMap, ecAcc),
						pm1,
					)
				}
			}
		}
	}
}

// Evaluates `live-out(B)` via O(1) bitwise `andnot`/`or` operations over successor bitmasks.
func xaAirRaLivBmComputeOut(succs any, nblks any, liveIn any, paramVec any, ecMap any, acc any) any {
	if (succs == nil) {
		return acc
	} else {
		s := alHead(succs)
		if ((s >= 0) && (s < nblks)) {
			sIn0 := alGet(liveIn, s)
			sIn := func() any { if (sIn0 == nil) { return 0 }; return sIn0 }()
			sParams := alVecRef(paramVec, s)
			ec0 := alGet(ecMap, s)
			ecSrcs := func() any { if (ec0 == nil) { return 0 }; return ec0 }()
			edgeLive := (xaAirRaBmAndnot(sIn, sParams) | ecSrcs)
			return xaAirRaLivBmComputeOut(alTail(succs), nblks, liveIn, paramVec, ecMap, (acc | edgeLive))
		} else {
			return xaAirRaLivBmComputeOut(alTail(succs), nblks, liveIn, paramVec, ecMap, acc)
		}
	}
}

// Enqueues predecessor blocks onto the bitmask liveness queue using either a 60-bit or map worklist membership set.
func xaAirRaLivBmQPush(bs any, q any, inWl any, bmWlP any) any {
	if (bs == nil) {
		return alCons(q, inWl)
	} else {
		b := alHead(bs)
		if alTruthy(bmWlP) {
			bit := alWrap(alShl(1, b))
			if ((inWl & bit) == 0) {
				return xaAirRaLivBmQPush(alTail(bs), xaAirRaQPush(b, q), (inWl | bit), true)
			} else {
				return xaAirRaLivBmQPush(alTail(bs), q, inWl, true)
			}
		} else if (!(alHas(inWl, b))) {
			return xaAirRaLivBmQPush(alTail(bs), xaAirRaQPush(b, q), alPut(inWl, b, true), nil)
		} else {
			return xaAirRaLivBmQPush(alTail(bs), q, inWl, nil)
		}
	}
}

// Backward FIFO worklist solving liveness fixpoints using 60-bit integer bitmasks and bounded iterations.
func xaAirRaLivBmWlLoop(q any, inWl any, bmWlP any, blks any, nblks any, useVec any, defVec any, paramVec any, ecVec any, predsVec any, liveIn any, liveOut any, iters any, maxIters any) any {
	if alTruthy(xaAirRaQEmptyP(q)) {
		return []any{liveIn, liveOut, iters, nil}
	} else if ((maxIters > 0) && (iters >= maxIters)) {
		return []any{liveIn, liveOut, iters, true}
	} else {
		pop := xaAirRaQPop(q)
		bid := alHead(pop)
		q1 := alTail(pop)
		inWl1 := func() any { if alTruthy(bmWlP) { return xaAirRaBmAndnot(inWl, alWrap(alShl(1, bid))) }; return alDel(inWl, bid) }()
		blk := alVecRef(blks, bid)
		succs := xaAirRaMblkSuccs(blk)
		ecMap := alVecRef(ecVec, bid)
		newOut := xaAirRaLivBmComputeOut(succs, nblks, liveIn, paramVec, ecMap, 0)
		newIn := (alVecRef(useVec, bid) | xaAirRaBmAndnot(newOut, alVecRef(defVec, bid)))
		oldIn0 := alGet(liveIn, bid)
		oldIn := func() any { if (oldIn0 == nil) { return 0 }; return oldIn0 }()
		oldOut0 := alGet(liveOut, bid)
		oldOut := func() any { if (oldOut0 == nil) { return 0 }; return oldOut0 }()
		liveOut1 := func() any { if (oldOut == newOut) { return liveOut }; return alPut(liveOut, bid, newOut) }()
		if (oldIn == newIn) {
			return xaAirRaLivBmWlLoop(
				q1,
				inWl1,
				bmWlP,
				blks,
				nblks,
				useVec,
				defVec,
				paramVec,
				ecVec,
				predsVec,
				liveIn,
				liveOut1,
				alWrap((iters + 1)),
				maxIters,
			)
		} else {
			liveIn1 := alPut(liveIn, bid, newIn)
			pr := xaAirRaLivBmQPush(alVecRef(predsVec, bid), q1, inWl1, bmWlP)
			return xaAirRaLivBmWlLoop(
				alHead(pr),
				alTail(pr),
				bmWlP,
				blks,
				nblks,
				useVec,
				defVec,
				paramVec,
				ecVec,
				predsVec,
				liveIn1,
				liveOut1,
				alWrap((iters + 1)),
				maxIters,
			)
		}
	}
}

// Decodes each block's converged bitmask back into a canonical sorted integer-set list vector.
func xaAirRaLivBmMapToVecLoop(i any, n any, m any, acc any) any {
	if (i >= n) {
		return xaAirListToVec(reverse(acc))
	} else {
		return xaAirRaLivBmMapToVecLoop(alWrap((i + 1)), n, m, alCons(xaAirRaBmToList(alGet(m, i)), acc))
	}
}

// General unbounded-vreg backward liveness solver using sorted integer sets and a bounded FIFO worklist.
func xaAirRaLivenessGeneral(mfn any, order any, maxIters any) any {
	blks := xaAirRaMfnBlks(mfn)
	nblks := alLen(blks)
	pre := xaAirRaLivPrecomputeLoop(blks, 0, nblks, nil, nil, nil, nil, map[any]any{})
	useVec := nth(0, pre)
	defVec := nth(1, pre)
	paramVec := nth(2, pre)
	ecVec := nth(3, pre)
	predsVec := xaAirRaLivPredsVecLoop(0, nblks, nth(4, pre), nil)
	initFront := reverse(order)
	initQ := alCons(initFront, nil)
	initInWl := xaAirRaWlSetLoop(initFront, map[any]any{})
	effMax := func() any { if (numberp(maxIters) && (maxIters > 0)) { return maxIters }; return alWrap((nblks * 32)) }()
	res := xaAirRaLivWlLoop(
		initQ,
		initInWl,
		blks,
		nblks,
		useVec,
		defVec,
		paramVec,
		ecVec,
		predsVec,
		map[any]any{},
		map[any]any{},
		0,
		effMax,
	)
	return []any{
		xaAirRaLivMapToVecLoop(0, nblks, nth(0, res), nil),
		xaAirRaLivMapToVecLoop(0, nblks, nth(1, res), nil),
		nth(2, res),
		nth(3, res),
	}
}

// Top-level liveness entry point dispatching to the 60-bit bitmask solver when `<= 60` vregs else the general solver.
func xaAirRaLiveness(mfn any, order any, maxIters any) any {
	blks := xaAirRaMfnBlks(mfn)
	nblks := alLen(blks)
	vregs := xaAirRaMfnVregs(mfn)
	nv := alLen(vregs)
	if (nblks == 0) {
		return []any{[]any{}, []any{}, 0, nil}
	} else {
		bmPre := func() any { if ((nv <= 60) && alTruthy(xaAirRaLivVregsBmOkP(vregs, 0, nv))) { return xaAirRaLivBmPrecomputeLoop(blks, 0, nblks, nil, nil, nil, nil, map[any]any{}) }; return nil }()
		if (bmPre == nil) {
			return xaAirRaLivenessGeneral(mfn, order, maxIters)
		} else {
			useVec := nth(0, bmPre)
			defVec := nth(1, bmPre)
			paramVec := nth(2, bmPre)
			ecVec := nth(3, bmPre)
			predsVec := xaAirRaLivPredsVecLoop(0, nblks, nth(4, bmPre), nil)
			initFront := reverse(order)
			initQ := alCons(initFront, nil)
			bmWlP := (nblks <= 60)
			initInWl := func() any {
				if alTruthy(bmWlP) {
					b0 := xaAirRaBmFromListLoop(initFront, 0)
					if (b0 < 0) {
						return xaAirRaWlSetLoop(initFront, map[any]any{})
					} else {
						return b0
					}
				} else {
					return xaAirRaWlSetLoop(initFront, map[any]any{})
				}
			}()
			effBmWlP := alAnd(bmWlP, func() any { return numberp(initInWl) })
			effMax := func() any { if (numberp(maxIters) && (maxIters > 0)) { return maxIters }; return alWrap((nblks * 32)) }()
			res := xaAirRaLivBmWlLoop(
				initQ,
				initInWl,
				effBmWlP,
				blks,
				nblks,
				useVec,
				defVec,
				paramVec,
				ecVec,
				predsVec,
				map[any]any{},
				map[any]any{},
				0,
				effMax,
			)
			return []any{
				xaAirRaLivBmMapToVecLoop(0, nblks, nth(0, res), nil),
				xaAirRaLivBmMapToVecLoop(0, nblks, nth(1, res), nil),
				nth(2, res),
				nth(3, res),
			}
		}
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

// Accessor for the positive arena region ID where this vreg was defined, used for arena-exit scrubbing.
func xaAirRaIvArenaBorn(iv any) any {
	return alVecRef(iv, 8)
}

// Accessor for whether this vreg must reside in a stack slot (e.g. catch-handler live-in).
func xaAirRaIvMustSpill(iv any) any {
	return alVecRef(iv, 9)
}

// Accessor for the hole-aware crossed positions (calls, safepoints and clobbering instructions the vreg stays live
// across, ascending), or the symbol `span` when only the linear span is known (fast allocator, older records).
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

// Copy-class identity of an interval: its class root when it is a pure copy, else its own vreg ID.
func xaAirRaIvClass(iv any) any {
	r := xaAirRaIvCroot(iv)
	if (r == nil) {
		return xaAirRaIvVid(iv)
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
		fl := xaAirRaMinstFlags(alVecRef(minsts, i))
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
		minsts := xaAirRaMblkMinsts(blk)
		r := xaAirRaAssignArenaIdsInsts(minsts, 0, alLen(minsts), i, nextRid, idMap)
		return xaAirRaAssignArenaIdsBlks(blks, alWrap((i + 1)), n, alHead(r), alTail(r))
	}
}

// Forward CFG propagation of explicit arena region stack (list of enclosing rid ints, innermost at car)
// Steps the enclosing arena region stack through a block's `h.arena.enter` pushes and `h.arena.exit` pops.
func xaAirRaArenaBlkDeltaStk(minsts any, i any, n any, bid any, idMap any, stk any) any {
	if (i >= n) {
		return stk
	} else {
		fl := xaAirRaMinstFlags(alVecRef(minsts, i))
		if (!((fl & 16) == 0)) {
			rid0 := alGet(idMap, xaAirRaArenaIdKey(bid, i))
			rid := func() any { if (rid0 == nil) { return 1 }; return rid0 }()
			return xaAirRaArenaBlkDeltaStk(minsts, alWrap((i + 1)), n, bid, idMap, alCons(rid, stk))
		} else if (!((fl & 32) == 0)) {
			return xaAirRaArenaBlkDeltaStk(
				minsts,
				alWrap((i + 1)),
				n,
				bid,
				idMap,
				func() any { if pairp(stk) { return alTail(stk) }; return nil }(),
			)
		} else {
			return xaAirRaArenaBlkDeltaStk(minsts, alWrap((i + 1)), n, bid, idMap, stk)
		}
	}
}

// Propagates a block's exit arena stack to unvisited CFG successors on the BFS queue.
func xaAirRaArenaPropSuccs(succs any, outStk any, nblks any, arenaIn any, q any, vis any) any {
	if (succs == nil) {
		return []any{arenaIn, q, vis}
	} else {
		s := alHead(succs)
		if ((s >= 0) && (s < nblks) && (!(alHas(vis, s)))) {
			return xaAirRaArenaPropSuccs(
				alTail(succs),
				outStk,
				nblks,
				alPut(arenaIn, s, outStk),
				xaAirRaQPush(s, q),
				alPut(vis, s, true),
			)
		} else {
			return xaAirRaArenaPropSuccs(alTail(succs), outStk, nblks, arenaIn, q, vis)
		}
	}
}

// Forward CFG BFS computing each reachable block's entry arena region stack.
func xaAirRaArenaWlLoop(q any, vis any, blks any, nblks any, idMap any, arenaIn any) any {
	if alTruthy(xaAirRaQEmptyP(q)) {
		return arenaIn
	} else {
		pop := xaAirRaQPop(q)
		bid := alHead(pop)
		q1 := alTail(pop)
		blk := alVecRef(blks, bid)
		inStk := alGet(arenaIn, bid)
		minsts := xaAirRaMblkMinsts(blk)
		outStk := xaAirRaArenaBlkDeltaStk(minsts, 0, alLen(minsts), bid, idMap, inStk)
		res := xaAirRaArenaPropSuccs(xaAirRaMblkSuccs(blk), outStk, nblks, arenaIn, q1, vis)
		return xaAirRaArenaWlLoop(nth(1, res), nth(2, res), blks, nblks, idMap, nth(0, res))
	}
}

// Builds the `(id-map . arena-in)` arena region context needed to tag arena-born vregs and exit sites.
func xaAirRaComputeArenaCfg(blks any, order any) any {
	nblks := alLen(blks)
	if (nblks == 0) {
		return alCons(map[any]any{}, map[any]any{})
	} else {
		idMap := xaAirRaAssignArenaIdsBlks(blks, 0, nblks, 1, map[any]any{})
		if (alLen(idMap) == 0) {
			return alCons(idMap, map[any]any{})
		} else {
			initQ := xaAirRaQPush(0, alCons(nil, nil))
			initVis := alPut(map[any]any{}, 0, true)
			arenaIn := xaAirRaArenaWlLoop(initQ, initVis, blks, nblks, idMap, alPut(map[any]any{}, 0, nil))
			return alCons(idMap, arenaIn)
		}
	}
}

// Marks non-parameter vregs live-in to any catch handler block as must-spill so unwinding restores them safely.
func xaAirRaComputeMustSpillLoop(blks any, ord any, liveIn any, m any) any {
	if (ord == nil) {
		return m
	} else {
		bid := alHead(ord)
		blk := alVecRef(blks, bid)
		if alTruthy(xaAirRaMblkHandlerP(blk)) {
			lin := alVecRef(liveIn, bid)
			ps := xaAirRaIsetFromList(xaAirRaMblkParams(blk))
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

// Records span starts (when `st-p`) for an instruction's use operands at `ipos` and first fixed-register preferences.
func xaAirRaIvExtendUses(uses any, ipos any, stP any, spans any, fixedM any) any {
	if (uses == nil) {
		return alCons(spans, fixedM)
	} else {
		u := alHead(uses)
		vid := xaAirRaOpndVid(u)
		con := xaAirRaOpndCon(u)
		sp1 := func() any { if alTruthy(stP) { return xaAirRaIvNoteStart(vid, ipos, spans) }; return spans }()
		fm1 := func() any { if (pairp(con) && alEq(alHead(con), alSym("fixed")) && (!(alHas(fixedM, vid)))) { return alPut(fixedM, vid, nth(1, con)) }; return fixedM }()
		return xaAirRaIvExtendUses(alTail(uses), ipos, stP, sp1, fm1)
	}
}

// Records span starts (when `st-p`) for def operands (at `ipos` for early-clobber, `ipos+1` otherwise) plus fixed,
// tied, and arena metadata.
func xaAirRaIvExtendDefs(defs any, uses any, ipos any, curRid any, stP any, spans any, fixedM any, tiedM any, arenaM any) any {
	if (defs == nil) {
		return []any{spans, fixedM, tiedM, arenaM}
	} else {
		d := alHead(defs)
		vid := xaAirRaOpndVid(d)
		con := xaAirRaOpndCon(d)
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
		fm1 := func() any { if (pairp(con) && alEq(alHead(con), alSym("fixed")) && (!(alHas(fixedM, vid)))) { return alPut(fixedM, vid, nth(1, con)) }; return fixedM }()
		tm1 := func() any {
			if (pairp(con) && alEq(alHead(con), alSym("tied")) && pairp(alTail(con))) {
				uidx := nth(1, con)
				if (numberp(uidx) && (uidx >= 0) && (uidx < xaListLen(uses))) {
					return alPut(tiedM, vid, xaAirRaOpndVid(nth(uidx, uses)))
				} else {
					return tiedM
				}
			} else {
				return tiedM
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

// Linearly numbers one block's instructions (2 slots per inst) while tracking spans, flag ranges/clobbers, safepoints, calls, and arena exits.
func xaAirRaIvWalkInsts(minsts any, i any, n any, blkStart any, bid any, idMap any, astk any, stP any, spans any, fixedM any, tiedM any, arenaM any, cand any, flagOpen any, frAcc any, spAcc any, callAcc any, clobAcc any, aeAcc any, fclobAcc any) any {
	if (i >= n) {
		blkEnd := alWrap((blkStart + alWrap((2 * alWrap((n + 1))))))
		frAcc1 := func() any { if (flagOpen == nil) { return frAcc }; return alCons(alCons(flagOpen, blkEnd), frAcc) }()
		return []any{
			blkEnd,
			spans,
			fixedM,
			tiedM,
			arenaM,
			frAcc1,
			spAcc,
			callAcc,
			clobAcc,
			aeAcc,
			fclobAcc,
			cand,
		}
	} else {
		ipos := alWrap((blkStart + alWrap((2 * alWrap((i + 1))))))
		mi := alVecRef(minsts, i)
		uses := xaAirRaMinstUses(mi)
		defs := xaAirRaMinstDefs(mi)
		clobs := xaAirRaMinstClobbers(mi)
		fl := xaAirRaMinstFlags(mi)
		tcallP := func() any { if ((fl & 3) == 0) { return nil }; return xaAirVTailcallOpP(xaAirRaMinstOp(mi)) }()
		spP := ((!alTruthy(tcallP)) && (!((fl & 1) == 0)) && ((fl & 256) == 0))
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
		closingRid := func() any { if (alTruthy(aexitP) && pairp(astk)) { return alHead(astk) }; return nil }()
		astkAfterExit := func() any { if (alTruthy(aexitP) && pairp(astk)) { return alTail(astk) }; return astk }()
		defRid := func() any { if pairp(astkAfterExit) { return alHead(astkAfterExit) }; return nil }()
		ur := func() any { if (uses == nil) { return nil }; return xaAirRaIvExtendUses(uses, ipos, stP, spans, fixedM) }()
		sp1 := func() any { if (uses == nil) { return spans }; return alHead(ur) }()
		fm1 := func() any { if (uses == nil) { return fixedM }; return alTail(ur) }()
		dr := func() any { if (defs == nil) { return nil }; return xaAirRaIvExtendDefs(defs, uses, ipos, defRid, stP, sp1, fm1, tiedM, arenaM) }()
		copyP := alAnd(
			pairp(defs),
			func() any {
				return alAnd(
					(alTail(defs) == nil),
					func() any {
						return alAnd(
							pairp(uses),
							func() any {
								return alAnd((alTail(uses) == nil), func() any { return xaAirRaCopyOpP(xaAirRaMinstOp(mi)) })
							},
						)
					},
				)
			},
		)
		sp2 := func() any { if (defs == nil) { return sp1 }; return alVecRef(dr, 0) }()
		fm2 := func() any { if (defs == nil) { return fm1 }; return alVecRef(dr, 1) }()
		tm2 := func() any {
			if alTruthy(copyP) {
				return xaAirRaIvCopyHint(uses, defs, alVecRef(dr, 2))
			} else if (defs == nil) {
				return tiedM
			} else {
				return alVecRef(dr, 2)
			}
		}()
		cand1 := func() any { if (alTruthy(copyP) && (!(xaAirRaOpndVid(alHead(defs)) == xaAirRaOpndVid(alHead(uses))))) { return alPut(cand, xaAirRaOpndVid(alHead(defs)), xaAirRaOpndVid(alHead(uses))) }; return cand }()
		am2 := func() any { if (defs == nil) { return arenaM }; return alVecRef(dr, 3) }()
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
		)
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
// register, which linear scan can reuse when the source's interval ends at this instruction (no move).
func xaAirRaIvCopyHint(uses any, defs any, tiedM any) any {
	dv := xaAirRaOpndVid(alHead(defs))
	uv := xaAirRaOpndVid(alHead(uses))
	if (numberp(dv) && numberp(uv) && (uv >= 0) && (!(alHas(tiedM, dv)))) {
		return alPut(tiedM, dv, uv)
	} else {
		return tiedM
	}
}

// Walks blocks in RPO order to assign linear positions and accumulate span starts (when `st-p`), instruction
// metadata and the candidate pure copies `cand` (`d -> u`, see xa-air-ra-cc-roots).
func xaAirRaIvWalkBlks(ord any, blks any, liveIn any, liveOut any, idMap any, arenaIn any, curPos any, stP any, spans any, fixedM any, tiedM any, arenaM any, cand any, frAcc any, spAcc any, callAcc any, clobAcc any, aeAcc any, fclobAcc any, blkSpans any) any {
	if (ord == nil) {
		return []any{
			spans,
			fixedM,
			tiedM,
			arenaM,
			reverse(frAcc),
			reverse(spAcc),
			reverse(callAcc),
			reverse(clobAcc),
			reverse(aeAcc),
			reverse(fclobAcc),
			blkSpans,
			cand,
		}
	} else {
		bid := alHead(ord)
		blk := alVecRef(blks, bid)
		blkStart := curPos
		inVids := alVecRef(liveIn, bid)
		outVids := alVecRef(liveOut, bid)
		params := xaAirRaMblkParams(blk)
		minsts := xaAirRaMblkMinsts(blk)
		astk := func() any { if (alLen(arenaIn) == 0) { return nil }; return alGet(arenaIn, bid) }()
		inRid := func() any { if pairp(astk) { return alHead(astk) }; return nil }()
		sp1 := func() any { if alTruthy(stP) { return xaAirRaIvNoteStartVids(params, blkStart, xaAirRaIvNoteStartVids(inVids, blkStart, spans)) }; return spans }()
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
			fixedM,
			tiedM,
			am0,
			cand,
			nil,
			frAcc,
			spAcc,
			callAcc,
			clobAcc,
			aeAcc,
			fclobAcc,
		)
		blkEnd := alVecRef(wres, 0)
		sp2 := func() any { if alTruthy(stP) { return xaAirRaIvNoteStartVids(outVids, blkEnd, alVecRef(wres, 1)) }; return alVecRef(wres, 1) }()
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
			xaAirRaIvNoteEnd(xaAirRaOpndVid(alHead(uses)), pos, starts, spans),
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
			func() any { if alEq(xaAirRaOpndCon(d), alSym("early")) { return xaAirRaIvNoteEnd(xaAirRaOpndVid(d), ipos, starts, spans) }; return xaAirRaIvNoteEndMax(xaAirRaOpndVid(d), alWrap((ipos + 1)), starts, spans) }(),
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
		s1 := xaAirRaIvNoteEndDefs(xaAirRaMinstDefs(mi), ipos, starts, spans)
		return xaAirRaIvRevInsts(
			minsts,
			alWrap((i - 1)),
			blkStart,
			starts,
			xaAirRaIvNoteEndUses(xaAirRaMinstUses(mi), ipos, starts, s1),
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
		minsts := xaAirRaMblkMinsts(blk)
		s1 := xaAirRaIvNoteEndVids(alVecRef(liveOut, bid), alTail(bs), starts, spans)
		s2 := xaAirRaIvRevInsts(minsts, alWrap((alLen(minsts) - 1)), blkStart, starts, s1)
		s3 := xaAirRaIvNoteEndVids(xaAirRaMblkParams(blk), alWrap((blkStart + 1)), starts, s2)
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

// Kind bits of each ascending position of `ips` (1 = safepoint, 2 = call, 4 = cold safepoint, 0 = clobbers only),
// merging the ascending safepoint, call and cold-safepoint lists alongside.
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
			alCons(((func() any { if (pairp(s1) && (alHead(s1) == p)) { return 1 }; return 0 }() | func() any { if (pairp(c1) && (alHead(c1) == p)) { return 2 }; return 0 }()) | func() any { if (pairp(k1) && (alHead(k1) == p)) { return 4 }; return 0 }()), acc),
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
		minsts := xaAirRaMblkMinsts(alVecRef(blks, bid))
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
			func() any { if ((xaAirRaMinstFlags(alVecRef(minsts, i)) & 256) == 0) { return acc }; return alCons(alWrap((blkStart + alWrap((2 * alWrap((i + 1)))))), acc) }(),
		)
	}
}

// Records one edge copy `dst <- src` in the partner maps `(ein-m . eout-m)` (self-copies skipped).
func xaAirRaEcPartnerPairs(pairs any, einM any, eoutM any) any {
	if (pairs == nil) {
		return alCons(einM, eoutM)
	} else {
		d := alHead(alHead(pairs))
		sv := alTail(alHead(pairs))
		if (d == sv) {
			return xaAirRaEcPartnerPairs(alTail(pairs), einM, eoutM)
		} else {
			return xaAirRaEcPartnerPairs(
				alTail(pairs),
				alPut(einM, d, xaAirRaAddUnique(sv, alGet(einM, d))),
				alPut(eoutM, sv, xaAirRaAddUnique(d, alGet(eoutM, sv))),
			)
		}
	}
}

// Records every pair of one block's outgoing edge-copy lists in the partner maps.
func xaAirRaEcPartnerEcs(ecs any, einM any, eoutM any) any {
	if (ecs == nil) {
		return alCons(einM, eoutM)
	} else {
		r := xaAirRaEcPartnerPairs(nth(1, alHead(ecs)), einM, eoutM)
		return xaAirRaEcPartnerEcs(alTail(ecs), alHead(r), alTail(r))
	}
}

// Edge-copy partner maps over the block order: `(ein-m . eout-m)` with ein-m = block parameter vid -> the vregs copied
// into it and eout-m = vreg -> the block parameters it is copied into (copy-coalescing hints for linear scan).
func xaAirRaEcPartnerMaps(ord any, blks any, einM any, eoutM any) any {
	if (ord == nil) {
		return alCons(einM, eoutM)
	} else {
		r := xaAirRaEcPartnerEcs(xaAirRaMblkEdgeCopies(alVecRef(blks, alHead(ord))), einM, eoutM)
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

// Notes a use of `vid` at `pos`: opens its run there unless one is open.
func xaAirRaRngUse(vid any, pos any, rng any) any {
	ent := alGet(rng, vid)
	if ((!(ent == nil)) && alTruthy(alVecRef(ent, 0))) {
		return rng
	} else {
		return xaAirRaRngOpen(vid, pos, rng)
	}
}

// Notes an instruction's use operands at `ipos`.
func xaAirRaRngUses(uses any, ipos any, rng any) any {
	if (uses == nil) {
		return rng
	} else {
		return xaAirRaRngUses(alTail(uses), ipos, xaAirRaRngUse(xaAirRaOpndVid(alHead(uses)), ipos, rng))
	}
}

// Notes an instruction's defs (`ipos` for early-clobber, `ipos+1` otherwise): each closes its vreg's run.
func xaAirRaRngDefs(defs any, ipos any, rng any) any {
	if (defs == nil) {
		return rng
	} else {
		d := alHead(defs)
		p := func() any { if alEq(xaAirRaOpndCon(d), alSym("early")) { return ipos }; return alWrap((ipos + 1)) }()
		return xaAirRaRngDefs(alTail(defs), ipos, xaAirRaRngClose(xaAirRaOpndVid(d), p, p, rng))
	}
}

// Notes minsts[i] down to minsts[0] (block start `bs`), defs before uses of each instruction.
func xaAirRaRngInsts(minsts any, i any, bs any, rng any) any {
	if (i < 0) {
		return rng
	} else {
		mi := alVecRef(minsts, i)
		ipos := alWrap((bs + alWrap((2 * alWrap((i + 1))))))
		return xaAirRaRngInsts(
			minsts,
			alWrap((i - 1)),
			bs,
			xaAirRaRngUses(xaAirRaMinstUses(mi), ipos, xaAirRaRngDefs(xaAirRaMinstDefs(mi), ipos, rng)),
		)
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

// Closes the runs of every vreg of `vids` at block start `bs` (a never-sighted one covers [bs, hi0]).
func xaAirRaRngCloseVids(vids any, bs any, hi0 any, rng any) any {
	if (vids == nil) {
		return rng
	} else {
		return xaAirRaRngCloseVids(alTail(vids), bs, hi0, xaAirRaRngClose(alHead(vids), bs, hi0, rng))
	}
}

// Block boundary at `bs`: merges the sorted live-in set `a` of the block starting there with the sorted live-out set
// `b` of the block before it (ending at `hi` + 1). A run in both stays open; one only live-in closes at `bs`; a vreg
// only live-out opens a run at `hi`.
func xaAirRaRngBoundary(a any, b any, bs any, hi any, rng any) any {
	if (a == nil) {
		return xaAirRaRngOpenVids(b, hi, rng)
	} else if (b == nil) {
		return xaAirRaRngCloseVids(a, bs, bs, rng)
	} else if (alHead(a) == alHead(b)) {
		return xaAirRaRngBoundary(alTail(a), alTail(b), bs, hi, xaAirRaRngOpen(alHead(a), hi, rng))
	} else if (alHead(a) < alHead(b)) {
		return xaAirRaRngBoundary(alTail(a), b, bs, hi, xaAirRaRngClose(alHead(a), bs, bs, rng))
	} else {
		return xaAirRaRngBoundary(a, alTail(b), bs, hi, xaAirRaRngOpen(alHead(b), hi, rng))
	}
}

// Walks `rord`, the reversed linear block order (instructions, parameters, then the boundary with the block before).
func xaAirRaRngBlks(rord any, blks any, liveIn any, liveOut any, blkSpans any, rng any) any {
	if (rord == nil) {
		return rng
	} else {
		bid := alHead(rord)
		bs := alHead(alGet(blkSpans, bid))
		blk := alVecRef(blks, bid)
		minsts := xaAirRaMblkMinsts(blk)
		rng1 := xaAirRaRngCloseVids(
			xaAirRaMblkParams(blk),
			bs,
			alWrap((bs + 1)),
			xaAirRaRngInsts(minsts, alWrap((alLen(minsts) - 1)), bs, rng),
		)
		nxt := alTail(rord)
		return xaAirRaRngBlks(
			nxt,
			blks,
			liveIn,
			liveOut,
			blkSpans,
			func() any {
				if (nxt == nil) {
					return xaAirRaRngCloseVids(alVecRef(liveIn, bid), bs, bs, rng1)
				} else {
					return xaAirRaRngBoundary(
						alVecRef(liveIn, bid),
						alVecRef(liveOut, alHead(nxt)),
						bs,
						alWrap((bs - 1)),
						rng1,
					)
				}
			}(),
		)
	}
}

// Live range map of a multi-block function (see the section comment).
func xaAirRaRngBuild(rord any, blks any, liveIn any, liveOut any, blkSpans any) any {
	b0 := alHead(rord)
	return xaAirRaRngBlks(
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
	)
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

// Vregs whose definitions are counted: both ends of every candidate copy in `ds`.
func xaAirRaCcWant(ds any, cand any, m any) any {
	if (ds == nil) {
		return m
	} else {
		return xaAirRaCcWant(
			alTail(ds),
			cand,
			alPut(alPut(m, alHead(ds), true), alGet(cand, alHead(ds)), true),
		)
	}
}

// Adds one definition to the count of every vreg of `vids` that is in `want`.
func xaAirRaCcIcountVids(vids any, want any, m any) any {
	if (vids == nil) {
		return m
	} else if alHas(want, alHead(vids)) {
		c := alGet(m, alHead(vids))
		return xaAirRaCcIcountVids(
			alTail(vids),
			want,
			alPut(m, alHead(vids), func() any { if (c == nil) { return 1 }; return alWrap((c + 1)) }()),
		)
	} else {
		return xaAirRaCcIcountVids(alTail(vids), want, m)
	}
}

// Adds one definition to the count of every operand vreg of `opnds` that is in `want`.
func xaAirRaCcIcountOpnds(opnds any, want any, m any) any {
	if (opnds == nil) {
		return m
	} else {
		v := xaAirRaOpndVid(alHead(opnds))
		return xaAirRaCcIcountOpnds(
			alTail(opnds),
			want,
			func() any {
				if alHas(want, v) {
					c := alGet(m, v)
					return alPut(m, v, func() any { if (c == nil) { return 1 }; return alWrap((c + 1)) }())
				} else {
					return m
				}
			}(),
		)
	}
}

// Definition counts of the `want` vregs among minsts[i..n).
func xaAirRaCcIcountInsts(minsts any, i any, n any, want any, m any) any {
	if (i >= n) {
		return m
	} else {
		return xaAirRaCcIcountInsts(
			minsts,
			alWrap((i + 1)),
			n,
			want,
			xaAirRaCcIcountOpnds(xaAirRaMinstDefs(alVecRef(minsts, i)), want, m),
		)
	}
}

// Definition counts (parameters and instruction defs) of the `want` vregs over the block order.
func xaAirRaCcIcountBlks(ord any, blks any, want any, m any) any {
	if (ord == nil) {
		return m
	} else {
		blk := alVecRef(blks, alHead(ord))
		minsts := xaAirRaMblkMinsts(blk)
		return xaAirRaCcIcountBlks(
			alTail(ord),
			blks,
			want,
			xaAirRaCcIcountInsts(
				minsts,
				0,
				alLen(minsts),
				want,
				xaAirRaCcIcountVids(xaAirRaMblkParams(blk), want, m),
			),
		)
	}
}

// True when candidate `d` is a qualifying pure copy: it and its source are each defined exactly once.
func xaAirRaCcValidP(d any, cand any, cnt any) any {
	u := alGet(cand, d)
	return ((!(u == nil)) && alEqual(alGet(cnt, d), 1) && alEqual(alGet(cnt, u), 1))
}

// Class root reached from `v` through qualifying copies in at most `k` hops, or nil when the chain is deeper (that copy
// then forms its own class). The checker's xa-air-ra-chk-cc-follow applies the same limit, so both agree on every class.
func xaAirRaCcFollow(v any, cand any, cnt any, k any) any {
	if (!(alTruthy(xaAirRaCcValidP(v, cand, cnt)))) {
		return v
	} else if (k <= 0) {
		return nil
	} else {
		return xaAirRaCcFollow(alGet(cand, v), cand, cnt, alWrap((k - 1)))
	}
}

// Root map entries for the qualifying copies among `ds` (none for a copy more than 64 hops from its root).
func xaAirRaCcRootsLoop(ds any, cand any, cnt any, m any) any {
	if (ds == nil) {
		return m
	} else {
		r := func() any { if alTruthy(xaAirRaCcValidP(alHead(ds), cand, cnt)) { return xaAirRaCcFollow(alHead(ds), cand, cnt, 64) }; return nil }()
		return xaAirRaCcRootsLoop(
			alTail(ds),
			cand,
			cnt,
			func() any { if (r == nil) { return m }; return alPut(m, alHead(ds), r) }(),
		)
	}
}

// Copy-class root map `vid -> root` from the candidate copies `cand` (`d -> u`: a copy op with one def and one use,
// collected by the interval walk); definitions are counted only for vregs that take part in a candidate.
func xaAirRaCcRoots(ord any, blks any, cand any) any {
	ds := mapKeys(cand)
	if (ds == nil) {
		return cand
	} else {
		return xaAirRaCcRootsLoop(
			ds,
			cand,
			xaAirRaCcIcountBlks(ord, blks, xaAirRaCcWant(ds, cand, map[any]any{}), map[any]any{}),
			map[any]any{},
		)
	}
}

// Materializes the final list of interval records with hole-aware safepoint/call crossing flags and crossed positions.
func xaAirRaIvBuildListLoop(vregs any, i any, n any, spans any, fixedM any, tiedM any, arenaM any, mustSpillM any, xpc any, ecp any, rng any, croots any, hasFixed any, hasTied any, hasArena any, hasMs any, acc any) any {
	if (i >= n) {
		return reverse(acc)
	} else {
		vr := alVecRef(vregs, i)
		vid := xaAirRaVregId(vr)
		rep := xaAirRaVregRep(vr)
		rent := func() any { if (rng == nil) { return nil }; return alGet(rng, vid) }()
		rr := func() any { if (rent == nil) { return nil }; return xaAirRaRngFinal(rent) }()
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
				return alVecRef(rent, 3)
			} else if (sph == nil) {
				return -1
			} else {
				return alTail(sph)
			}
		}()
		xr := func() any {
			if ((xpc == nil) || (s < 0)) {
				return alCons(0, nil)
			} else {
				ipv := alVecRef(xpc, 0)
				return xaAirRaXpRanges(
					func() any { if pairp(rr) { return rr }; return []any{alCons(s, e)} }(),
					ipv,
					alVecRef(xpc, 1),
					alLen(ipv),
					0,
					nil,
				)
			}
		}()
		crossSp := (!((alHead(xr) & 1) == 0))
		crossCall := ((!((alHead(xr) & 2) == 0)) ||
			((!((alHead(xr) & 4) == 0)) && alEq(xaAirRaRepKind(rep), alSym("simd"))))
		fh := func() any { if alTruthy(hasFixed) { return alGet(fixedM, vid) }; return nil }()
		th := func() any { if alTruthy(hasTied) { return alGet(tiedM, vid) }; return nil }()
		ah := func() any { if alTruthy(hasArena) { return alGet(arenaM, vid) }; return nil }()
		msh := func() any { if alTruthy(hasMs) { return alHas(mustSpillM, vid) }; return nil }()
		return xaAirRaIvBuildListLoop(
			vregs,
			alWrap((i + 1)),
			n,
			spans,
			fixedM,
			tiedM,
			arenaM,
			mustSpillM,
			xpc,
			ecp,
			rng,
			croots,
			hasFixed,
			hasTied,
			hasArena,
			hasMs,
			alCons([]any{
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
				alTail(xr),
				func() any { if (ecp == nil) { return nil }; return alGet(alHead(ecp), vid) }(),
				func() any { if (ecp == nil) { return nil }; return alGet(alTail(ecp), vid) }(),
				rr,
				alGet(croots, vid),
			}, acc),
		)
	}
}

// Builds full `ra-ivinfo` (intervals, flag ranges, safepoints, calls, clobbers, arena exits), with a fast single-block bypass.
func xaAirRaBuildIntervalsCore(mfn any, order any, liveIn any, liveOut any, singleBlkP any) any {
	vregs := xaAirRaMfnVregs(mfn)
	blks := xaAirRaMfnBlks(mfn)
	acfg := func() any {
		if alTruthy(singleBlkP) {
			minsts0 := xaAirRaMblkMinsts(alVecRef(blks, 0))
			return alCons(alTail(xaAirRaAssignArenaIdsInsts(minsts0, 0, alLen(minsts0), 0, 1, map[any]any{})), map[any]any{})
		} else {
			return xaAirRaComputeArenaCfg(blks, order)
		}
	}()
	idMap := alHead(acfg)
	arenaIn := alTail(acfg)
	mustSpillM := func() any { if (alTruthy(singleBlkP) || (xaAirRaMfnHasCatch(mfn) == nil)) { return map[any]any{} }; return xaAirRaComputeMustSpillLoop(blks, order, liveIn, map[any]any{}) }()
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
	fixedM := alVecRef(wres, 1)
	tiedM := alVecRef(wres, 2)
	arenaM := alVecRef(wres, 3)
	frList := alVecRef(wres, 4)
	spList := alVecRef(wres, 5)
	callList := alVecRef(wres, 6)
	clobList := alVecRef(wres, 7)
	aeList := alVecRef(wres, 8)
	fclobList := alVecRef(wres, 9)
	blkSpans := alVecRef(wres, 10)
	rng := func() any { if alTruthy(singleBlkP) { return nil }; return xaAirRaRngBuild(reverse(order), blks, liveIn, liveOut, blkSpans) }()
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
	cspList := xaAirRaCspPositions(order, blks, blkSpans, nil)
	xpc := xaAirRaXpContext(spList, callList, clobList, cspList)
	ecp := func() any { if alTruthy(singleBlkP) { return nil }; return xaAirRaEcPartnerMaps(order, blks, map[any]any{}, map[any]any{}) }()
	croots := xaAirRaCcRoots(order, blks, alVecRef(wres, 11))
	ivs := xaAirRaIvBuildListLoop(
		vregs,
		0,
		alLen(vregs),
		spans1,
		fixedM,
		tiedM,
		arenaM,
		mustSpillM,
		xpc,
		ecp,
		rng,
		croots,
		(alLen(fixedM) > 0),
		(alLen(tiedM) > 0),
		(alLen(arenaM) > 0),
		(alLen(mustSpillM) > 0),
		nil,
	)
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
	}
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

// Classifies any location belonging to the unified FP/SIMD register-and-slot partition.
func xaAirRaParcopyFpSimdP(loc any) any {
	return alOr(xaAirRaParcopySimdLocP(loc), func() any { return xaAirRaParcopyFpRegP(loc) })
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

// Partition GPR vs unified FP/SIMD moves (with transitive slot-closure so shared raw-slots stay together)
func xaAirRaParcopyPartition(copies any) any {
	seeded := xaAirRaParcopySeed(copies, map[any]any{}, nil, nil)
	return xaAirRaParcopyExpand(nth(2, seeded), nth(0, seeded), nth(1, seeded), nil, nil)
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
		counts := xaAirRaParcopySrcCounts(rem, map[any]any{})
		ready := xaAirRaParcopyFindReady(rem, counts, nil)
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
	verr := xaAirRaParcopyValidate(copies, tmpReg, map[any]any{})
	if (!(verr == nil)) {
		return verr
	} else {
		filtered := xaAirRaParcopyFilterSelf(copies, nil)
		if (filtered == nil) {
			return nil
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

// Prepends `(ipos . vid)` under the register of every fixed-register use among `uses`.
func xaAirRaSoftUses(uses any, ipos any, m any) any {
	if (uses == nil) {
		return m
	} else {
		u := alHead(uses)
		con := xaAirRaOpndCon(u)
		return xaAirRaSoftUses(
			alTail(uses),
			ipos,
			func() any { if (pairp(con) && alEq(alHead(con), alSym("fixed"))) { return alPut(m, nth(1, con), alCons(alCons(ipos, xaAirRaOpndVid(u)), alGet(m, nth(1, con)))) }; return m }(),
		)
	}
}

// Collects the fixed-register uses of one block's non-call instructions (block start `bs`).
func xaAirRaSoftInsts(minsts any, i any, n any, bs any, m any) any {
	if (i >= n) {
		return m
	} else {
		mi := alVecRef(minsts, i)
		return xaAirRaSoftInsts(
			minsts,
			alWrap((i + 1)),
			n,
			bs,
			func() any { if ((xaAirRaMinstFlags(mi) & 2) == 0) { return xaAirRaSoftUses(xaAirRaMinstUses(mi), alWrap((bs + alWrap((2 * alWrap((i + 1)))))), m) }; return m }(),
		)
	}
}

// Collects fixed-register uses over the linear block order (latest first per register).
func xaAirRaSoftBlks(ord any, blks any, blkSpans any, m any) any {
	if (ord == nil) {
		return m
	} else {
		bid := alHead(ord)
		bsp := alGet(blkSpans, bid)
		minsts := xaAirRaMblkMinsts(alVecRef(blks, bid))
		return xaAirRaSoftBlks(
			alTail(ord),
			blks,
			blkSpans,
			func() any { if (bsp == nil) { return m }; return xaAirRaSoftInsts(minsts, 0, alLen(minsts), alHead(bsp), m) }(),
		)
	}
}

// Reverses every register's `(pos . vid)` list into ascending position order.
func xaAirRaSoftAsc(regs any, m any, out any) any {
	if (regs == nil) {
		return out
	} else {
		return xaAirRaSoftAsc(alTail(regs), m, alPut(out, alHead(regs), reverse(alGet(m, alHead(regs)))))
	}
}

// Extends a clobber structure with the soft fixed-operand map of `mfn` (element 3; unchanged when there is none).
func xaAirRaClobMapWithSoft(clobMap any, mfn any, order any, blkSpans any) any {
	m := xaAirRaSoftBlks(order, xaAirRaMfnBlks(mfn), blkSpans, map[any]any{})
	if (alLen(m) == 0) {
		return clobMap
	} else {
		return []any{
			alVecRef(clobMap, 0),
			alVecRef(clobMap, 1),
			alVecRef(clobMap, 2),
			xaAirRaSoftAsc(mapKeys(m), m, map[any]any{}),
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
		return xaAirRaRegClobberedP(preg, xaAirRaIvStart(iv), xaAirRaIvEnd(iv), clobMap)
	} else {
		return xaAirRaRegClobberedAtP(preg, xp, clobMap)
	}
}

// Allowed candidate register list for an interval (never pinned, never reserved)
// Raw values crossing EITHER safepoint OR call cannot live in scratch / fp!
// When allow-raw-root-p is true (zero safepoints & max-stage==0 guaranteed),
// tgt-root (rbx/r14/r15 on x64) are saved/restored in raw area and unlocked for raw-int/ptr.
func xaAirRaCandRegsOpt(iv any, target any, allowRawRootP any) any {
	rk := xaAirRaRepKind(xaAirRaIvRep(iv))
	spP := xaAirRaIvCrossesSp(iv)
	callP := xaAirRaIvCrossesCall(iv)
	mustSpill := xaAirRaIvMustSpill(iv)
	if alTruthy(mustSpill) {
		return nil
	} else {
		protectedP := alOr(spP, func() any { return callP })
		if alEq(rk, alSym("val")) {
			if alTruthy(protectedP) {
				return xaAirRaTgtRoot(target)
			} else {
				return xaAirRaTgtValUnprot(target)
			}
		} else if alEq(rk, alSym("raw-int")) {
			if alTruthy(protectedP) {
				if alTruthy(allowRawRootP) {
					return xaAppendFast(xaAirRaTgtRawsave(target), xaAirRaTgtRoot(target))
				} else {
					return xaAirRaTgtRawsave(target)
				}
			} else if alTruthy(allowRawRootP) {
				return xaAppendFast(xaAirRaTgtRawUnprot(target), xaAirRaTgtRoot(target))
			} else {
				return xaAirRaTgtRawUnprot(target)
			}
		} else if alEq(rk, alSym("fp")) {
			if alTruthy(protectedP) {
				return xaAirRaTgtFpsave(target)
			} else {
				return xaAirRaTgtFpUnprot(target)
			}
		} else if alEq(rk, alSym("simd")) {
			if alTruthy(protectedP) {
				return nil
			} else {
				return xaAirRaTgtFp(target)
			}
		} else {
			return nil
		}
	}
}

// Returns candidate registers for an interval under default policy (root registers withheld from raw ints).
func xaAirRaCandRegs(iv any, target any) any {
	return xaAirRaCandRegsOpt(iv, target, nil)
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

// True when no unexpired occupant in `occ` has a live range meeting the ranges `rs` of an interval starting at `s`.
func xaAirRaOccFitsP(occ any, rs any, s any) any {
	if (occ == nil) {
		return true
	} else if ((alHead(alHead(occ)) >= s) &&
		alTruthy(xaAirRaRangesMeetP(xaAirRaIvRanges(alTail(alHead(occ))), rs))) {
		return nil
	} else {
		return xaAirRaOccFitsP(alTail(occ), rs, s)
	}
}

// True when interval `iv` (starting at `s`) can share physical register `preg` with all of its current occupants.
func xaAirRaRegFitsP(preg any, iv any, s any, activeRegs any) any {
	return xaAirRaOccFitsP(alGet(activeRegs, preg), xaAirRaIvRanges(iv), s)
}

// True when every unexpired occupant of `occ` whose ranges meet `rs` belongs to copy class `cls` (it holds the same bits).
func xaAirRaOccFitsClassP(occ any, rs any, s any, cls any) any {
	if (occ == nil) {
		return true
	} else if ((alHead(alHead(occ)) >= s) &&
		(!(xaAirRaIvClass(alTail(alHead(occ))) == cls)) &&
		alTruthy(xaAirRaRangesMeetP(xaAirRaIvRanges(alTail(alHead(occ))), rs))) {
		return nil
	} else {
		return xaAirRaOccFitsClassP(alTail(occ), rs, s, cls)
	}
}

// True when pure copy `iv` may take its source's register `preg`: it is live across no call, safepoint or clobber (so
// no save plan or scrub ever sees two co-located copies) and conflicts only with members of its own copy class.
func xaAirRaCopyFitsP(preg any, iv any, s any, activeRegs any) any {
	r := xaAirRaIvCroot(iv)
	return alAnd(
		(!(r == nil)),
		func() any {
			return alAnd(
				(xaAirRaIvXp(iv) == nil),
				func() any {
					return xaAirRaOccFitsClassP(alGet(activeRegs, preg), xaAirRaIvRanges(iv), s, r)
				},
			)
		},
	)
}

// Unexpired occupants (span end at or after `s`) of an occupancy list.
func xaAirRaOccLive(occ any, s any, acc any) any {
	if (occ == nil) {
		return acc
	} else if (alHead(alHead(occ)) < s) {
		return xaAirRaOccLive(alTail(occ), s, acc)
	} else {
		return xaAirRaOccLive(alTail(occ), s, alCons(alHead(occ), acc))
	}
}

// Unexpired occupants whose live ranges meet `rs` (those a new interval starting at `s` conflicts with).
func xaAirRaOccConflicts(occ any, rs any, s any, acc any) any {
	if (occ == nil) {
		return acc
	} else if ((alHead(alHead(occ)) >= s) &&
		alTruthy(xaAirRaRangesMeetP(xaAirRaIvRanges(alTail(alHead(occ))), rs))) {
		return xaAirRaOccConflicts(alTail(occ), rs, s, alCons(alHead(occ), acc))
	} else {
		return xaAirRaOccConflicts(alTail(occ), rs, s, acc)
	}
}

// Occupancy list without the entry `ent` (identity).
func xaAirRaOccDrop(occ any, ent any, acc any) any {
	if (occ == nil) {
		return acc
	} else if alEq(alHead(occ), ent) {
		return xaAirRaOccDrop(alTail(occ), ent, acc)
	} else {
		return xaAirRaOccDrop(alTail(occ), ent, alCons(alHead(occ), acc))
	}
}

// True when the clobber structure carries any soft fixed-operand positions (see xa-air-ra-soft-clob-p).
func xaAirRaHasSoftP(clobMap any) any {
	return ((alLen(clobMap) > 3) && (alLen(alVecRef(clobMap, 3)) > 0))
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

// True when `preg` is a fixed operand register of another vreg at a non-call instruction `iv` is live across (e.g. a
// variable shift count in rcx): the backend would save and restore it around that instruction, so it is a soft clobber.
func xaAirRaSoftClobP(preg any, iv any, clobMap any) any {
	if (!alTruthy(xaAirRaHasSoftP(clobMap))) {
		return nil
	} else {
		ps := alGet(alVecRef(clobMap, 3), preg)
		if (ps == nil) {
			return nil
		} else {
			return xaAirRaSoftHitP(ps, xaAirRaIvVid(iv), xaAirRaIvRanges(iv))
		}
	}
}

// First candidate register `iv` fits in and is unclobbered wherever it is live across (skipping soft clobbers when
// `soft-p`).
func xaAirRaPickFreePass(cands any, iv any, s any, activeRegs any, clobMap any, softP any) any {
	if (cands == nil) {
		return nil
	} else {
		r := alHead(cands)
		if (alTruthy(xaAirRaRegFitsP(r, iv, s, activeRegs)) &&
			(!(alTruthy(xaAirRaIvClobberedP(r, iv, clobMap)))) &&
			((!alTruthy(softP)) || (!(alTruthy(xaAirRaSoftClobP(r, iv, clobMap)))))) {
			return r
		} else {
			return xaAirRaPickFreePass(alTail(cands), iv, s, activeRegs, clobMap, softP)
		}
	}
}

// Selects a free candidate register for `iv`, preferring one without soft fixed-operand clobbers.
func xaAirRaPickFreeReg(cands any, iv any, s any, activeRegs any, clobMap any) any {
	if alTruthy(xaAirRaHasSoftP(clobMap)) {
		r := xaAirRaPickFreePass(cands, iv, s, activeRegs, clobMap, true)
		if (r == nil) {
			return xaAirRaPickFreePass(cands, iv, s, activeRegs, clobMap, nil)
		} else {
			return r
		}
	} else {
		return xaAirRaPickFreePass(cands, iv, s, activeRegs, clobMap, nil)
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

// State for linear scan:
// (vec loc-map active-regs gc-act gc-free gc-next raw-act raw-free raw-next raw-sizes)
// Note: 16-byte SIMD raw slots are tracked separately in raw-sizes (sz=16) vs scalar (sz=8),
// and we never share a 16-byte raw slot with an 8-byte slot unless sized >= 16; even cleaner:
// separate raw-free / raw-simd or track max size in raw-sizes!
// Assigns a GC or raw spill slot (tracking 16-byte SIMD slot sizes) to an interval in the linear-scan state.
func xaAirRaLsSpillIv(iv any, allowGcP any, st any) any {
	vid := xaAirRaIvVid(iv)
	rk := xaAirRaRepKind(xaAirRaIvRep(iv))
	s := xaAirRaIvStart(iv)
	e := xaAirRaIvEnd(iv)
	locMap := alVecRef(st, 0)
	activeRegs := alVecRef(st, 1)
	gcAct := alVecRef(st, 2)
	gcFree := alVecRef(st, 3)
	gcNext := alVecRef(st, 4)
	rawAct := alVecRef(st, 5)
	rawFree := alVecRef(st, 6)
	rawNext := alVecRef(st, 7)
	rawSizes := alVecRef(st, 8)
	if (alTruthy(allowGcP) && alEq(rk, alSym("val"))) {
		ar := xaAirRaAllocSlot(gcAct, gcFree, gcNext, s, e)
		slot := nth(0, ar)
		loc := []any{alSym("gc-slot"), slot}
		return []any{
			alPut(locMap, vid, loc),
			activeRegs,
			nth(1, ar),
			nth(2, ar),
			nth(3, ar),
			rawAct,
			rawFree,
			rawNext,
			rawSizes,
		}
	} else {
		ar := xaAirRaAllocSlot(rawAct, rawFree, rawNext, s, e)
		slot := nth(0, ar)
		loc := []any{alSym("raw-slot"), slot}
		sz := func() any { if alEq(rk, alSym("simd")) { return 16 }; return 8 }()
		prevSz0 := alGet(rawSizes, slot)
		prevSz := func() any { if (prevSz0 == nil) { return 0 }; return prevSz0 }()
		rs1 := func() any { if (sz > prevSz) { return alPut(rawSizes, slot, sz) }; return rawSizes }()
		return []any{
			alPut(locMap, vid, loc),
			activeRegs,
			gcAct,
			gcFree,
			gcNext,
			nth(1, ar),
			nth(2, ar),
			nth(3, ar),
			rs1,
		}
	}
}

// Evicts the one non-fixed occupant of `preg` whose live ranges meet `iv`'s to a fresh spill slot and assigns `preg`
// to `iv` (occupants in `iv`'s holes keep the register); nil when that conflict set is not exactly one evictable interval.
func xaAirRaLsEvictAndTake(iv any, preg any, allowGcP any, st any) any {
	vid := xaAirRaIvVid(iv)
	s := xaAirRaIvStart(iv)
	e := xaAirRaIvEnd(iv)
	locMap := alVecRef(st, 0)
	activeRegs := alVecRef(st, 1)
	gcAct := alVecRef(st, 2)
	gcFree := alVecRef(st, 3)
	gcNext := alVecRef(st, 4)
	rawAct := alVecRef(st, 5)
	rawFree := alVecRef(st, 6)
	rawNext := alVecRef(st, 7)
	rawSizes := alVecRef(st, 8)
	occ := xaAirRaOccLive(alGet(activeRegs, preg), s, nil)
	conf := xaAirRaOccConflicts(occ, xaAirRaIvRanges(iv), s, nil)
	if (conf == nil) {
		return xaAirRaLsAssignReg(iv, preg, st)
	} else if (!(alTail(conf) == nil)) {
		return nil
	} else if (!(xaAirRaIvFixed(alTail(alHead(conf))) == nil)) {
		return nil
	} else {
		ah := alHead(conf)
		otherEnd := alHead(ah)
		otherIv := alTail(ah)
		otherVid := xaAirRaIvVid(otherIv)
		otherRk := xaAirRaRepKind(xaAirRaIvRep(otherIv))
		ar1 := alPut(activeRegs, preg, alCons(alCons(e, iv), xaAirRaOccDrop(occ, ah, nil)))
		if (alTruthy(allowGcP) && alEq(otherRk, alSym("val"))) {
			slot := gcNext
			oloc := []any{alSym("gc-slot"), slot}
			gcAct1 := xaAirRaHeapPush(gcAct, otherEnd, slot)
			lm1 := alPut(alPut(locMap, vid, preg), otherVid, oloc)
			return []any{lm1, ar1, gcAct1, gcFree, alWrap((gcNext + 1)), rawAct, rawFree, rawNext, rawSizes}
		} else {
			slot := rawNext
			oloc := []any{alSym("raw-slot"), slot}
			sz := func() any { if alEq(otherRk, alSym("simd")) { return 16 }; return 8 }()
			rs1 := alPut(rawSizes, slot, sz)
			rawAct1 := xaAirRaHeapPush(rawAct, otherEnd, slot)
			lm1 := alPut(alPut(locMap, vid, preg), otherVid, oloc)
			return []any{lm1, ar1, gcAct, gcFree, gcNext, rawAct1, rawFree, alWrap((rawNext + 1)), rs1}
		}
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
		sr := xaAirRaBeSuccsLoop(xaAirRaMblkSuccs(blk), srcPos, ordPos, beAcc, hdrM)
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
		return xaAirRaWOpnds(alTail(opnds), delta, xaAirRaWAdd(xaAirRaOpndVid(alHead(opnds)), delta, wm))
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
		__th_2 := xaAirRaWOpnds(xaAirRaMinstUses(mi), bw, __th_1)
		__th_3 := xaAirRaWOpnds(xaAirRaMinstDefs(mi), bw, __th_2)
		return xaAirRaWInsts(minsts, alWrap((i + 1)), n, bw, __th_3)
	}
}

// Accumulates loop-depth-weighted spill costs for all vregs across `order`.
func xaAirRaWBlks(ord any, blks any, ordPos any, backedges any, hdrM any, wm any) any {
	if (ord == nil) {
		return wm
	} else {
		bid := alHead(ord)
		blk := alVecRef(blks, bid)
		pos := alGet(ordPos, bid)
		bw := func() any {
			if alTruthy(xaAirRaMblkColdP(blk)) {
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
		}()
		params := xaAirRaMblkParams(blk)
		wm0 := func() any { if (pairp(params) && alHas(hdrM, bid)) { return xaAirRaWVids(params, alWrap((2 * bw)), wm) }; return xaAirRaWVids(params, bw, wm) }()
		minsts := xaAirRaMblkMinsts(blk)
		__th_1 := wm0
		__th_2 := xaAirRaWInsts(minsts, 0, alLen(minsts), bw, __th_1)
		__th_3 := xaAirRaWEcs(xaAirRaMblkEdgeCopies(blk), bw, __th_2)
		return xaAirRaWBlks(alTail(ord), blks, ordPos, backedges, hdrM, __th_3)
	}
}

// Computes per-vreg loop-depth-weighted spill costs for multi-block linear-scan eviction.
func xaAirRaComputeWeights(order any, blks any) any {
	ordPos := xaAirRaOrdPosLoop(order, 0, map[any]any{})
	ber := xaAirRaCollectBackedges(order, blks, ordPos, nil, map[any]any{})
	return xaAirRaWBlks(order, blks, ordPos, alHead(ber), alTail(ber), map[any]any{})
}

// Reads the accumulated spill weight for `vid`, defaulting to 0 when no weight table is active.
func xaAirRaIvWeight(vid any, weightM any) any {
	if (weightM == nil) {
		return 0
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
		w := xaAirRaIvWeight(xaAirRaIvVid(iv), weightM)
		if (w <= 0) {
			return 0
		} else {
			s := xaAirRaIvStart(iv)
			e := xaAirRaIvEnd(iv)
			span := func() any { if (e > s) { return alWrap((16 + alWrap((e - s)))) }; return 16 }()
			return alWrap(alDiv(alWrap((w * 1024)), span))
		}
	}
}

// Binds `iv` to physical register `preg` in `loc-map` and adds it to the register's occupants (expired ones dropped;
// an unreferenced interval occupies nothing).
func xaAirRaLsAssignReg(iv any, preg any, st any) any {
	vid := xaAirRaIvVid(iv)
	s := xaAirRaIvStart(iv)
	e := xaAirRaIvEnd(iv)
	lm1 := alPut(alVecRef(st, 0), vid, preg)
	ar := alVecRef(st, 1)
	ar1 := func() any { if (s < 0) { return ar }; return alPut(ar, preg, alCons(alCons(e, iv), xaAirRaOccLive(alGet(ar, preg), s, nil))) }()
	return []any{
		lm1,
		ar1,
		alVecRef(st, 2),
		alVecRef(st, 3),
		alVecRef(st, 4),
		alVecRef(st, 5),
		alVecRef(st, 6),
		alVecRef(st, 7),
		alVecRef(st, 8),
	}
}

// Density of the single non-fixed occupant in conflict set `conf` when evicting it for an interval of end `e` and
// density `iv-w` is worthwhile (`(oend > e && ow <= iv-w)` or `2 * ow < iv-w`), else -1.
func xaAirRaEvictOneW(conf any, e any, ivW any, weightM any) any {
	if ((conf == nil) || (!(alTail(conf) == nil)) || (!(xaAirRaIvFixed(alTail(alHead(conf))) == nil))) {
		return -1
	} else {
		oend := alHead(alHead(conf))
		ow := xaAirRaIvDensity(alTail(alHead(conf)), weightM)
		if (((oend > e) && (ow <= ivW)) || (alWrap((ow * 2)) < ivW)) {
			return ow
		} else {
			return -1
		}
	}
}

// Spill-density eviction heuristic: among unclobbered candidate registers where `iv` conflicts with exactly one
// non-fixed occupant worth evicting (xa-air-ra-evict-one-w), the lowest occupant density (farthest end on ties).
func xaAirRaLsFindEvictCand(cands any, iv any, e any, ivW any, activeRegs any, clobMap any, weightM any, locMap any, bestPreg any, bestW any, bestEnd any) any {
	if (cands == nil) {
		return bestPreg
	} else {
		r := alHead(cands)
		conf := func() any { if alTruthy(xaAirRaIvClobberedP(r, iv, clobMap)) { return nil }; return xaAirRaOccConflicts(alGet(activeRegs, r), xaAirRaIvRanges(iv), xaAirRaIvStart(iv), nil) }()
		ow := xaAirRaEvictOneW(conf, e, ivW, weightM)
		if ((ow >= 0) &&
			((bestPreg == nil) || (ow < bestW) || ((ow == bestW) && (alHead(alHead(conf)) > bestEnd)))) {
			return xaAirRaLsFindEvictCand(
				alTail(cands),
				iv,
				e,
				ivW,
				activeRegs,
				clobMap,
				weightM,
				locMap,
				r,
				ow,
				alHead(alHead(conf)),
			)
		} else {
			return xaAirRaLsFindEvictCand(
				alTail(cands),
				iv,
				e,
				ivW,
				activeRegs,
				clobMap,
				weightM,
				locMap,
				bestPreg,
				bestW,
				bestEnd,
			)
		}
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
		if (xaAirRaVregId(vr) == vid) {
			return xaAirRaVregRep(vr)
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
		p := alGet(prefM, xaAirRaIvVid(iv))
		if (p == nil) {
			return xaAirRaAddPrefs(alTail(ivs), prefM, left, alCons(iv, acc))
		} else {
			return xaAirRaAddPrefs(
				alTail(ivs),
				prefM,
				alWrap((left - 1)),
				alCons([]any{
					alVecRef(iv, 0),
					alVecRef(iv, 1),
					alVecRef(iv, 2),
					alVecRef(iv, 3),
					alVecRef(iv, 4),
					alVecRef(iv, 5),
					alVecRef(iv, 6),
					alVecRef(iv, 7),
					alVecRef(iv, 8),
					alVecRef(iv, 9),
					p,
					xaAirRaIvXp(iv),
					xaAirRaIvEin(iv),
					xaAirRaIvEout(iv),
					func() any { if (alLen(iv) > 14) { return alVecRef(iv, 14) }; return nil }(),
					xaAirRaIvCroot(iv),
				}, acc),
			)
		}
	}
}

// Attaches entry-parameter preferences so parameters stay in their incoming registers when those are free.
func xaAirRaPreferEntryParams(ivs any, mfn any, target any) any {
	blks := xaAirRaMfnBlks(mfn)
	params := func() any { if (alLen(blks) > 0) { return xaAirRaMblkParams(alVecRef(blks, 0)) }; return nil }()
	prefM := func() any { if (params == nil) { return nil }; return xaAirRaParamPrefs(params, xaAirRaMfnVregs(mfn), target, 0, 0, map[any]any{}) }()
	if ((prefM == nil) || (alLen(prefM) == 0)) {
		return ivs
	} else {
		return xaAirRaAddPrefs(ivs, prefM, alLen(prefM), nil)
	}
}

// Copy-coalescing register hint for `iv`: among the registers of its edge-copy partners (the sources copied into this
// block parameter, then the parameters it is copied into) that `iv` fits in, the one held by the most partners (each
// partner sharing it turns one edge copy into a self-move; a source live only up to its block's end-1 never meets the
// parameter's ranges); nil when none qualifies.
func xaAirRaPickPartnerReg(iv any, cands any, s any, activeRegs any, locMap any, clobMap any) any {
	locs := xaAirRaPartnerLocs(xaAirRaIvEout(iv), locMap, xaAirRaPartnerLocs(xaAirRaIvEin(iv), locMap, nil))
	if (locs == nil) {
		return nil
	} else {
		return xaAirRaPickPartnerBest(reverse(locs), locs, iv, cands, s, activeRegs, clobMap, nil, 0)
	}
}

// Prepends the register locations of the partners `ps` to `acc`.
func xaAirRaPartnerLocs(ps any, locMap any, acc any) any {
	if (ps == nil) {
		return acc
	} else {
		l := alGet(locMap, alHead(ps))
		return xaAirRaPartnerLocs(
			alTail(ps),
			locMap,
			func() any { if stringp(l) { return alCons(l, acc) }; return acc }(),
		)
	}
}

// Number of occurrences of `x` in `xs`.
func xaAirRaCountEq(x any, xs any, k any) any {
	if (xs == nil) {
		return k
	} else if alEqual(x, alHead(xs)) {
		return xaAirRaCountEq(x, alTail(xs), alWrap((k + 1)))
	} else {
		return xaAirRaCountEq(x, alTail(xs), k)
	}
}

// Scans partner registers `ps` (first-listed first) for the legal, fitting, unclobbered one with the highest partner
// count over `all`.
func xaAirRaPickPartnerBest(ps any, all any, iv any, cands any, s any, activeRegs any, clobMap any, best any, bestK any) any {
	if (ps == nil) {
		return best
	} else {
		r := alHead(ps)
		k := xaAirRaCountEq(r, all, 0)
		if ((k > bestK) &&
			alTruthy(xaAirRaInListP(r, cands)) &&
			alTruthy(xaAirRaRegFitsP(r, iv, s, activeRegs)) &&
			(!(alTruthy(xaAirRaIvClobberedP(r, iv, clobMap))))) {
			return xaAirRaPickPartnerBest(alTail(ps), all, iv, cands, s, activeRegs, clobMap, r, k)
		} else {
			return xaAirRaPickPartnerBest(alTail(ps), all, iv, cands, s, activeRegs, clobMap, best, bestK)
		}
	}
}

// Linear-scan allocation step honoring must-spill, fixed hints, tied coalescing, entry-parameter preferences,
// free regs, and density eviction.
func xaAirRaLsStep(iv any, target any, clobMap any, allowGcP any, allowRawRootP any, weightM any, st any) any {
	s := xaAirRaIvStart(iv)
	e := xaAirRaIvEnd(iv)
	cands := xaAirRaCandRegsOpt(iv, target, allowRawRootP)
	fixed := xaAirRaIvFixed(iv)
	tied := xaAirRaIvTied(iv)
	mustSpill := xaAirRaIvMustSpill(iv)
	activeRegs := alVecRef(st, 1)
	locMap := alVecRef(st, 0)
	tloc := func() any { if (tied == nil) { return nil }; return alGet(locMap, tied) }()
	pref := xaAirRaIvPref(iv)
	ppick := func() any { if (alTruthy(mustSpill) || (cands == nil) || (s < 0)) { return nil }; return xaAirRaPickPartnerReg(iv, cands, s, activeRegs, locMap, clobMap) }()
	if (alTruthy(mustSpill) || (cands == nil)) {
		return xaAirRaLsSpillIv(iv, allowGcP, st)
	} else if (s < 0) {
		return xaAirRaLsAssignReg(iv, alHead(cands), st)
	} else if ((!(fixed == nil)) &&
		alTruthy(xaAirRaInListP(fixed, cands)) &&
		(!(alTruthy(xaAirRaIvClobberedP(fixed, iv, clobMap))))) {
		if alTruthy(xaAirRaRegFitsP(fixed, iv, s, activeRegs)) {
			return xaAirRaLsAssignReg(iv, fixed, st)
		} else {
			alt := xaAirRaPickFreeReg(cands, iv, s, activeRegs, clobMap)
			if (!(alt == nil)) {
				return xaAirRaLsAssignReg(iv, alt, st)
			} else {
				ivW := xaAirRaIvDensity(iv, weightM)
				fconf := xaAirRaOccConflicts(alGet(activeRegs, fixed), xaAirRaIvRanges(iv), s, nil)
				evReg := func() any { if (xaAirRaEvictOneW(fconf, e, ivW, weightM) >= 0) { return fixed }; return xaAirRaLsFindEvictCand(cands, iv, e, ivW, activeRegs, clobMap, weightM, locMap, nil, 0, -1) }()
				if (!(evReg == nil)) {
					ev := xaAirRaLsEvictAndTake(iv, evReg, allowGcP, st)
					if (!(ev == nil)) {
						return ev
					} else {
						return xaAirRaLsSpillIv(iv, allowGcP, st)
					}
				} else {
					return xaAirRaLsSpillIv(iv, allowGcP, st)
				}
			}
		}
	} else if (stringp(tloc) &&
		alTruthy(xaAirRaInListP(tloc, cands)) &&
		(alTruthy(xaAirRaRegFitsP(tloc, iv, s, activeRegs)) ||
			alTruthy(xaAirRaCopyFitsP(tloc, iv, s, activeRegs))) &&
		(!(alTruthy(xaAirRaIvClobberedP(tloc, iv, clobMap))))) {
		return xaAirRaLsAssignReg(iv, tloc, st)
	} else if (!(ppick == nil)) {
		return xaAirRaLsAssignReg(iv, ppick, st)
	} else if ((!(pref == nil)) &&
		alTruthy(xaAirRaInListP(pref, cands)) &&
		alTruthy(xaAirRaRegFitsP(pref, iv, s, activeRegs)) &&
		(!(alTruthy(xaAirRaIvClobberedP(pref, iv, clobMap))))) {
		return xaAirRaLsAssignReg(iv, pref, st)
	} else {
		reg := xaAirRaPickFreeReg(cands, iv, s, activeRegs, clobMap)
		if (!(reg == nil)) {
			return xaAirRaLsAssignReg(iv, reg, st)
		} else {
			ivW := xaAirRaIvDensity(iv, weightM)
			evReg := xaAirRaLsFindEvictCand(cands, iv, e, ivW, activeRegs, clobMap, weightM, locMap, nil, 0, -1)
			if (!(evReg == nil)) {
				ev := xaAirRaLsEvictAndTake(iv, evReg, allowGcP, st)
				if (!(ev == nil)) {
					return ev
				} else {
					return xaAirRaLsSpillIv(iv, allowGcP, st)
				}
			} else {
				return xaAirRaLsSpillIv(iv, allowGcP, st)
			}
		}
	}
}

// Drives the linear-scan allocator across all intervals sorted by start position.
func xaAirRaLsLoop(sortedIvs any, target any, clobMap any, allowGcP any, allowRawRootP any, weightM any, st any) any {
	if (sortedIvs == nil) {
		return st
	} else {
		return xaAirRaLsLoop(
			alTail(sortedIvs),
			target,
			clobMap,
			allowGcP,
			allowRawRootP,
			weightM,
			xaAirRaLsStep(alHead(sortedIvs), target, clobMap, allowGcP, allowRawRootP, weightM, st),
		)
	}
}

// Collects the set of all physical registers actually assigned to at least one vreg.
func xaAirRaCollectUsedRegsMap(vregs []any, i int64, n int64, locMap map[any]any, usedM XaAirRaStrSet) XaAirRaStrSet {
	if (i >= n) {
		return usedM
	} else {
		vid := xaAirRaVregId(alVecRef(vregs, i))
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
		vid := xaAirRaVregId(alVecRef(vregs, i))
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
		vid := xaAirRaOpndVid(u)
		con := xaAirRaOpndCon(u)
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
		dvid := xaAirRaOpndVid(d)
		con := xaAirRaOpndCon(d)
		dpos := func() any { if alEq(con, alSym("early")) { return ipos }; return alWrap((ipos + 1)) }()
		dloc := alGet(locMap, dvid)
		inFlPost := xaAirRaInFlagPostSortedP(dpos, frCur)
		acc1 := func() any {
			if (pairp(con) && alEq(alHead(con), alSym("tied")) && pairp(alTail(con))) {
				uidx := nth(1, con)
				if (numberp(uidx) && (uidx >= 0) && (uidx < xaListLen(uses))) {
					uvid := xaAirRaOpndVid(nth(uidx, uses))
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
		uses := xaAirRaMinstUses(mi)
		defs := xaAirRaMinstDefs(mi)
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
		minsts := xaAirRaMblkMinsts(blk)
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
		vid := xaAirRaIvVid(iv)
		rk := xaAirRaRepKind(xaAirRaIvRep(iv))
		s := xaAirRaIvStart(iv)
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
		vid := xaAirRaIvVid(iv)
		rk := xaAirRaRepKind(xaAirRaIvRep(iv))
		abRid := xaAirRaIvArenaBorn(iv)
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

// Resolve edge-copies on all blocks using loc-map, tagging SIMD slots for class-safe cycle breaking
// Re-tags raw stack slots belonging to `simd` vregs as `simd-slot` so parallel-copy resolution uses 16-byte temps.
func xaAirRaParcopyTagLoc(vid any, loc any, vrepM any) any {
	if (alTruthy(xaAirRaRawSlotP(loc)) && (!(vrepM == nil))) {
		rep := alGet(vrepM, vid)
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
		acc1 := xaAirRaResolveBlkEcs(xaAirRaMblkEdgeCopies(blk), bid, locMap, vrepM, tmpReg, acc)
		return xaAirRaResolveAllParcopies(alTail(ord), blks, locMap, vrepM, tmpReg, acc1)
	}
}

// Shifts every `gc-slot` index in `loc-map` up by `k` to make room for saved-root GC slots.
func xaAirRaOffsetGcLocOnly(vregs any, i any, n any, k any, locMap any) any {
	if (i >= n) {
		return locMap
	} else {
		vid := xaAirRaVregId(alVecRef(vregs, i))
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
		rep := xaAirRaVregRep(vr)
		if alEqual(rep, "simd") {
			return xaAirRaBuildSimdVrepMap(vregs, alWrap((i + 1)), n, alPut(m, xaAirRaVregId(vr), rep))
		} else {
			return xaAirRaBuildSimdVrepMap(vregs, alWrap((i + 1)), n, m)
		}
	}
}

// Returns true if any block in `ord` carries parallel edge copies requiring resolution.
func xaAirRaHasAnyEcsP(ord any, blks any) any {
	if (ord == nil) {
		return nil
	} else if (!(xaAirRaMblkEdgeCopies(alVecRef(blks, alHead(ord))) == nil)) {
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
		return xaAirRaBuildVrepMap(vregs, alWrap((i + 1)), n, alPut(m, xaAirRaVregId(vr), xaAirRaVregRep(vr)))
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

// Adds save entry `ent` under every cold-safepoint position of `ps`.
func xaAirRaSaveAdd(ps any, cspM any, ent any, m any) any {
	if (ps == nil) {
		return m
	} else if alHas(cspM, alHead(ps)) {
		return xaAirRaSaveAdd(alTail(ps), cspM, ent, alPut(m, alHead(ps), alCons(ent, alGet(m, alHead(ps)))))
	} else {
		return xaAirRaSaveAdd(alTail(ps), cspM, ent, m)
	}
}

// Groups the intervals held in caller-saved registers (scratch or FP class) by the cold-safepoint positions they are
// live across (hole-aware crossed positions, else the linear span, kept only inside a live range so a register shared
// through lifetime holes is saved for the one vreg it holds there): `pos -> ((vid loc rk) ...)`.
func xaAirRaSaveGroup(ivs any, cspM any, cspV any, locMap any, target any, m any) any {
	if (ivs == nil) {
		return m
	} else {
		iv := alHead(ivs)
		vid := xaAirRaIvVid(iv)
		loc := alGet(locMap, vid)
		if (stringp(loc) &&
			(alTruthy(xaAirRaTgtIsScratchP(target, loc)) || alTruthy(xaAirRaTgtIsFpP(target, loc)))) {
			xp := xaAirRaIvXp(iv)
			return xaAirRaSaveGroup(
				alTail(ivs),
				cspM,
				cspV,
				locMap,
				target,
				xaAirRaSaveAdd(
					xaAirRaRangesKeepAcross(
						func() any { if alEq(xp, alSym("span")) { return xaAirRaSpanCsps(cspV, xaAirRaIvStart(iv), xaAirRaIvEnd(iv)) }; return xp }(),
						xaAirRaIvRanges(iv),
						nil,
					),
					cspM,
					[]any{vid, loc, xaAirRaRepKind(xaAirRaIvRep(iv))},
					m,
				),
			)
		} else {
			return xaAirRaSaveGroup(alTail(ivs), cspM, cspV, locMap, target, m)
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
		grp := xaAirRaSaveGroup(
			ivs,
			xaAirRaWlSetLoop(csps, map[any]any{}),
			xaAirListToVec(csps),
			locMap,
			target,
			map[any]any{},
		)
		if (alLen(grp) == 0) {
			return []any{nil, 0, 0}
		} else {
			return xaAirRaSavePlanLoop(csps, grp, gcBase, rawBase, 0, 0, nil)
		}
	}
}

// Computes final GC/raw frame layout, shifts GC slots past saved roots, lowers constraints, and builds scrub/parcopy plans.
func xaAirRaFinalizeFrameAndResOpts(mode any, mfn any, target any, order any, ivinfo any, ivs any, locMap any, gcNext any, rawNext any, rawSizes any, skipParcopyP any, needMovesP any) any {
	vregs := xaAirRaMfnVregs(mfn)
	nv := alLen(vregs)
	blks := xaAirRaMfnBlks(mfn)
	hasCatch := (!(xaAirRaMfnHasCatch(mfn) == nil))
	hasSp := alOr(
		(!(xaAirRaMfnHasSafepoint(mfn) == nil)),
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
	usedM := xaAirRaCollectUsedRegsMap(vregs, 0, nv, locMap, map[any]any{})
	savedRootNames := func() any { if alTruthy(hasCatch) { return xaAirRaTgtRoot(target) }; return xaAirRaFilterOrderedUsed(xaAirRaTgtRoot(target), usedM, nil) }()
	savedRawsave := func() any { if alTruthy(hasCatch) { return xaAirRaTgtRawsave(target) }; return xaAirRaFilterOrderedUsed(xaAirRaTgtRawsave(target), usedM, nil) }()
	savedFpsave := func() any { if alTruthy(hasCatch) { return xaAirRaTgtFpsave(target) }; return xaAirRaFilterOrderedUsed(xaAirRaTgtFpsave(target), usedM, nil) }()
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
	scrubPlan := func() any { if (aeList == nil) { return nil }; return xaAirRaBuildScrubPlan(aeList, ivs, finalLocMap, target, nil) }()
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
	blks := xaAirRaMfnBlks(mfn)
	if (!(alLen(blks) == 1)) {
		return nil
	} else {
		blk0 := alVecRef(blks, 0)
		return ((xaAirRaMblkSuccs(blk0) == nil) &&
			(xaAirRaMblkEdgeCopies(blk0) == nil) &&
			(xaAirRaMfnHasCatch(mfn) == nil) &&
			(!alTruthy(xaAirRaMblkHandlerP(blk0))))
	}
}

// Returns true if a call has any overflow/unfixed use operand requiring backend staging slots.
func xaAirRaUsesHasUnfixedP(uses any) any {
	if (uses == nil) {
		return nil
	} else {
		con := xaAirRaOpndCon(alHead(uses))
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
		op := xaAirRaMinstOp(mi)
		fl := xaAirRaMinstFlags(mi)
		if (alEqual(op, "tailcall.clo") ||
			(alEqual(op, "tailcall.rt") &&
				((!((fl & 1) == 0)) || alTruthy(xaAirRaUsesHasUnfixedP(xaAirRaMinstUses(mi))))) ||
			(alEqual(op, "trap") && (!((fl & 1) == 0))) ||
			alEqual(op, "call.clo") ||
			(alEqual(op, "call.rt") && alTruthy(xaAirRaUsesHasUnfixedP(xaAirRaMinstUses(mi)))) ||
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
		minsts := xaAirRaMblkMinsts(alVecRef(blks, i))
		if alTruthy(xaAirRaInstsMayStageP(minsts, 0, alLen(minsts))) {
			return true
		} else {
			return xaAirRaBlksMayStageP(blks, alWrap((i + 1)), n)
		}
	}
}

// Returns true if the MIR function contains ops that may stage through root-reserved areas.
func xaAirRaMfnMayStageP(mfn any) any {
	blks := xaAirRaMfnBlks(mfn)
	return xaAirRaBlksMayStageP(blks, 0, alLen(blks))
}

// True when no vreg used by minsts[i..n) is live into the block (each use reads a value defined earlier in it).
func xaAirRaMinstsNoLiveInP(minsts any, i any, n any, defs any) any {
	if (i >= n) {
		return true
	} else {
		mi := alVecRef(minsts, i)
		if alTruthy(xaAirRaOpndsDefinedP(xaAirRaMinstUses(mi), defs)) {
			return xaAirRaMinstsNoLiveInP(
				minsts,
				alWrap((i + 1)),
				n,
				xaAirRaOpndsAddDefs(xaAirRaMinstDefs(mi), defs),
			)
		} else {
			return nil
		}
	}
}

// True when every operand's vreg is in the `defs` set.
func xaAirRaOpndsDefinedP(opnds any, defs any) any {
	if (opnds == nil) {
		return true
	} else if alHas(defs, xaAirRaOpndVid(alHead(opnds))) {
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
		return xaAirRaOpndsAddDefs(alTail(opnds), alPut(defs, xaAirRaOpndVid(alHead(opnds)), true))
	}
}

// A non-entry, non-handler cold block with no successors, parameters or live-in vregs (an error exit such as a
// never-returning runtime call then `ret nil`, or a bare `trap`): moving it to the end lengthens no live interval.
func xaAirRaSinkableExitP(blk any, bid any) any {
	return alAnd(
		(!(bid == 0)),
		func() any {
			return alAnd(
				(xaAirRaMblkSuccs(blk) == nil),
				func() any {
					return alAnd(
						(xaAirRaMblkParams(blk) == nil),
						func() any {
							return alAnd(
								(!alTruthy(xaAirRaMblkHandlerP(blk))),
								func() any {
									return alAnd(
										xaAirRaRpoColdBlkP(blk),
										func() any {
											return func() any {
												minsts := xaAirRaMblkMinsts(blk)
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
func xaAirRaSinkExitsLoop(ord any, blks any, keep any, sink any) any {
	if (ord == nil) {
		if (sink == nil) {
			return reverse(keep)
		} else {
			return xaAppendFast(reverse(keep), reverse(sink))
		}
	} else {
		bid := alHead(ord)
		if alTruthy(xaAirRaSinkableExitP(alVecRef(blks, bid), bid)) {
			return xaAirRaSinkExitsLoop(alTail(ord), blks, keep, alCons(bid, sink))
		} else {
			return xaAirRaSinkExitsLoop(alTail(ord), blks, alCons(bid, keep), sink)
		}
	}
}

// RA/emission block order: reverse postorder with use-free cold exits last (their calls leave hot intervals) and cold
// traps reading live values right after their only predecessor (e.g. a failed parameter guard ends its live range).
func xaAirRaLinOrder(mfn any) any {
	blks := xaAirRaMfnBlks(mfn)
	ord0 := xaAirRaSinkExitsLoop(xaAirRaRpoOrder(mfn), blks, nil, nil)
	preds := xaAirRaUniquePredsLoop(blks, 0, alLen(blks), map[any]any{})
	hm := xaAirRaTrapHoistMap(ord0, blks, preds, map[any]any{}, map[any]any{})
	if (alLen(alHead(hm)) == 0) {
		return ord0
	} else {
		return xaAirRaHoistTrapsLoop(ord0, alHead(hm), alTail(hm), nil)
	}
}

// Maps each block id to its only predecessor, or -1 when it has several (from every block's successor list).
func xaAirRaUniquePredsLoop(blks any, i any, n any, m any) any {
	if (i >= n) {
		return m
	} else {
		return xaAirRaUniquePredsLoop(
			blks,
			alWrap((i + 1)),
			n,
			xaAirRaUniquePredsSuccs(xaAirRaMblkSuccs(alVecRef(blks, i)), i, m),
		)
	}
}

// Records predecessor `p` for each successor in `succs` (a second distinct predecessor turns the entry into -1).
func xaAirRaUniquePredsSuccs(succs any, p any, m any) any {
	if (succs == nil) {
		return m
	} else {
		s := alHead(succs)
		cur := alGet(m, s)
		return xaAirRaUniquePredsSuccs(
			alTail(succs),
			p,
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

// A cold `trap` exit reading live-in values, with one predecessor, no successors, parameters or handler role, and
// no call/safepoint/arena/catch op (flags 243): moving it after its predecessor makes no interval cross a call.
func xaAirRaHoistableTrapP(blk any, bid any, preds any) any {
	minsts := xaAirRaMblkMinsts(blk)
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
						alEqual(xaAirRaMinstOp(tm), "trap"),
						func() any {
							return alAnd(
								(xaAirRaMblkSuccs(blk) == nil),
								func() any {
									return alAnd(
										(xaAirRaMblkParams(blk) == nil),
										func() any {
											return alAnd(
												(!alTruthy(xaAirRaMblkHandlerP(blk))),
												func() any {
													return alAnd(
														xaAirRaRpoColdBlkP(blk),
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
	} else if (!((xaAirRaMinstFlags(alVecRef(minsts, i)) & mask) == 0)) {
		return true
	} else {
		return xaAirRaMinstsFlagP(minsts, alWrap((i + 1)), n, mask)
	}
}

// Collects (hoisted-set . pred -> reversed list of hoisted trap blocks) over a block order.
func xaAirRaTrapHoistMap(ord any, blks any, preds any, hset any, pm any) any {
	if (ord == nil) {
		return alCons(hset, pm)
	} else {
		bid := alHead(ord)
		if alTruthy(xaAirRaHoistableTrapP(alVecRef(blks, bid), bid, preds)) {
			p := alGet(preds, bid)
			return xaAirRaTrapHoistMap(
				alTail(ord),
				blks,
				preds,
				alPut(hset, bid, true),
				alPut(pm, p, alCons(bid, alGet(pm, p))),
			)
		} else {
			return xaAirRaTrapHoistMap(alTail(ord), blks, preds, hset, pm)
		}
	}
}

// Rebuilds a block order placing each hoisted trap block right after its predecessor (in original relative order).
func xaAirRaHoistTrapsLoop(ord any, hset any, pm any, acc any) any {
	if (ord == nil) {
		return reverse(acc)
	} else {
		bid := alHead(ord)
		if alHas(hset, bid) {
			return xaAirRaHoistTrapsLoop(alTail(ord), hset, pm, acc)
		} else {
			hs := alGet(pm, bid)
			return xaAirRaHoistTrapsLoop(
				alTail(ord),
				hset,
				pm,
				func() any { if (hs == nil) { return alCons(bid, acc) }; return xaAppendFast(hs, alCons(bid, acc)) }(),
			)
		}
	}
}

// Main full linear-scan register allocator: runs RPO, liveness (with fast-mode DoS fallback), intervals, allocation, and frame finalization.
func xaAirRaAllocateOpts(mfn any, target any, needMovesP any) any {
	if alTruthy(xaAirRaSingleBlkP(mfn)) {
		order := []any{0}
		emptyV := xaAirListToVec([]any{nil})
		ivinfo := xaAirRaBuildIntervalsCore(mfn, order, emptyV, emptyV, true)
		ivs := xaAirRaPreferEntryParams(xaAirRaIvinfoIvs(ivinfo), mfn, target)
		sortedIvs := xaAirRaSort(ivs, alSym("iv-start"))
		clobMap := xaAirRaClobMapWithSoft(
			xaAirRaBuildClobMap(
				target,
				xaAirRaIvinfoSafepoints(ivinfo),
				xaAirRaIvinfoCalls(ivinfo),
				xaAirRaIvinfoClobbers(ivinfo),
			),
			mfn,
			order,
			xaAirRaIvinfoBlkSpans(ivinfo),
		)
		allowGcP := ((!(xaAirRaMfnHasSafepoint(mfn) == nil)) ||
			(!(xaAirRaIvinfoSafepoints(ivinfo) == nil)) ||
			(!(xaAirRaIvinfoCsps(ivinfo) == nil)))
		allowRawRootP := ((!alTruthy(allowGcP)) && (!alTruthy(xaAirRaMfnMayStageP(mfn))))
		initSt := []any{map[any]any{}, map[any]any{}, nil, nil, 0, nil, nil, 0, map[any]any{}}
		st := xaAirRaLsLoop(sortedIvs, target, clobMap, allowGcP, allowRawRootP, nil, initSt)
		return xaAirRaFinalizeFrameAndResOpts(
			alSym("full"),
			mfn,
			target,
			order,
			ivinfo,
			ivs,
			alVecRef(st, 0),
			alVecRef(st, 4),
			alVecRef(st, 7),
			alVecRef(st, 8),
			true,
			needMovesP,
		)
	} else {
		order := xaAirRaLinOrder(mfn)
		liv := xaAirRaLiveness(mfn, order, 0)
		if (!(nth(3, liv) == nil)) {
			return xaAirRaAllocateFastOpts(mfn, target, needMovesP)
		} else {
			liveIn := nth(0, liv)
			liveOut := nth(1, liv)
			ivinfo := xaAirRaBuildIntervalsCore(mfn, order, liveIn, liveOut, nil)
			ivs := xaAirRaPreferEntryParams(xaAirRaIvinfoIvs(ivinfo), mfn, target)
			sortedIvs := xaAirRaSort(ivs, alSym("iv-start"))
			clobMap := xaAirRaClobMapWithSoft(
				xaAirRaBuildClobMap(
					target,
					xaAirRaIvinfoSafepoints(ivinfo),
					xaAirRaIvinfoCalls(ivinfo),
					xaAirRaIvinfoClobbers(ivinfo),
				),
				mfn,
				order,
				xaAirRaIvinfoBlkSpans(ivinfo),
			)
			allowGcP := ((!(xaAirRaMfnHasSafepoint(mfn) == nil)) ||
				(!(xaAirRaMfnHasCatch(mfn) == nil)) ||
				(!(xaAirRaIvinfoSafepoints(ivinfo) == nil)) ||
				(!(xaAirRaIvinfoCsps(ivinfo) == nil)))
			allowRawRootP := ((!alTruthy(allowGcP)) && (!alTruthy(xaAirRaMfnMayStageP(mfn))))
			weightM := xaAirRaComputeWeights(order, xaAirRaMfnBlks(mfn))
			initSt := []any{map[any]any{}, map[any]any{}, nil, nil, 0, nil, nil, 0, map[any]any{}}
			st := xaAirRaLsLoop(sortedIvs, target, clobMap, allowGcP, allowRawRootP, weightM, initSt)
			return xaAirRaFinalizeFrameAndResOpts(
				alSym("full"),
				mfn,
				target,
				order,
				ivinfo,
				ivs,
				alVecRef(st, 0),
				alVecRef(st, 4),
				alVecRef(st, 7),
				alVecRef(st, 8),
				nil,
				needMovesP,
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
		vid := xaAirRaOpndVid(u)
		con := xaAirRaOpndCon(u)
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
		vid := xaAirRaOpndVid(d)
		con := xaAirRaOpndCon(d)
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
		uses := xaAirRaMinstUses(mi)
		defs := xaAirRaMinstDefs(mi)
		clobs := xaAirRaMinstClobbers(mi)
		fl := xaAirRaMinstFlags(mi)
		tcallP := func() any { if ((fl & 3) == 0) { return nil }; return xaAirVTailcallOpP(xaAirRaMinstOp(mi)) }()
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
			xaAirRaMblkParams(blk),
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
		cm1 := xaAirRaFastMarkEcs(xaAirRaMblkEdgeCopies(blk), nth(1, pr))
		minsts := xaAirRaMblkMinsts(blk)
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
		vid := xaAirRaVregId(vr)
		rep := xaAirRaVregRep(vr)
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
	blks := xaAirRaMfnBlks(mfn)
	vregs := xaAirRaMfnVregs(mfn)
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
	allowGcP := ((!(xaAirRaMfnHasSafepoint(mfn) == nil)) ||
		(!(xaAirRaMfnHasCatch(mfn) == nil)) ||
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
		vid := xaAirRaVregId(alVecRef(vregs, i))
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
		vid := xaAirRaIvVid(iv)
		rk := xaAirRaRepKind(xaAirRaIvRep(iv))
		s := xaAirRaIvStart(iv)
		e := xaAirRaIvEnd(iv)
		crossSp := xaAirRaIvCrossesSp(iv)
		crossCall := xaAirRaIvCrossesCall(iv)
		mustSpill := xaAirRaIvMustSpill(iv)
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
			(xaAirRaIvStart(cur) <= xaAirRaIvEnd(prevIv)) &&
			(!((xaAirRaIvStart(cur) == xaAirRaIvEnd(prevIv)) &&
				alHas(adjM, alCons(xaAirRaIvVid(cur), xaAirRaIvVid(prevIv)))))) {
			return xaAirRaChkBucketSorted(
				alTail(sortedIvs),
				func() any { if (xaAirRaIvEnd(cur) >= xaAirRaIvEnd(prevIv)) { return cur }; return prevIv }(),
				loc,
				adjM,
				alCons(alCat("overlap at loc ", alCat(formatSexp(loc), alCat(" between vregs ", alCat(alStr(xaAirRaIvVid(prevIv)), alCat(" and ", alStr(xaAirRaIvVid(cur))))))), errs),
			)
		} else {
			return xaAirRaChkBucketSorted(
				alTail(sortedIvs),
				func() any { if ((prevIv == nil) || (xaAirRaIvEnd(cur) >= xaAirRaIvEnd(prevIv))) { return cur }; return prevIv }(),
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
		return xaAirRaChkAdjBlks(
			blks,
			alWrap((i + 1)),
			n,
			xaAirRaChkAdjEcs(xaAirRaMblkEdgeCopies(alVecRef(blks, i)), m),
		)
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
		vid := xaAirRaOpndVid(u)
		con := xaAirRaOpndCon(u)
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
		dvid := xaAirRaOpndVid(d)
		con := xaAirRaOpndCon(d)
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
				uvid := xaAirRaOpndVid(nth(uidx, uses))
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
		uses := xaAirRaMinstUses(mi)
		defs := xaAirRaMinstDefs(mi)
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
		minsts := xaAirRaMblkMinsts(blk)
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
		return xaAirRaChkLiveKill(alTail(opnds), alDel(live, xaAirRaOpndVid(alHead(opnds))))
	}
}

// Adds the vregs of `opnds` to the live set map.
func xaAirRaChkLiveGen(opnds any, live any) any {
	if (opnds == nil) {
		return live
	} else {
		return xaAirRaChkLiveGen(alTail(opnds), alPut(live, xaAirRaOpndVid(alHead(opnds)), true))
	}
}

// Checker definition counts: adds one definition to the count of every operand vreg in `opnds`.
func xaAirRaChkCcCountOpnds(opnds any, m any) any {
	if (opnds == nil) {
		return m
	} else {
		v := xaAirRaOpndVid(alHead(opnds))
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
			xaAirRaChkCcCountOpnds(xaAirRaMinstDefs(alVecRef(minsts, i)), m),
		)
	}
}

// Checker copy classes, computed independently of the allocator from the same linear block order: definition counts.
func xaAirRaChkCcCount(ord any, blks any, m any) any {
	if (ord == nil) {
		return m
	} else {
		blk := alVecRef(blks, alHead(ord))
		return xaAirRaChkCcCount(
			alTail(ord),
			blks,
			xaAirRaChkCcCountInsts(
				xaAirRaMblkMinsts(blk),
				0,
				alLen(xaAirRaMblkMinsts(blk)),
				xaAirRaChkCcCountVids(xaAirRaMblkParams(blk), m),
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
		defs := xaAirRaMinstDefs(mi)
		uses := xaAirRaMinstUses(mi)
		d := func() any { if (pairp(defs) && (alTail(defs) == nil)) { return xaAirRaOpndVid(alHead(defs)) }; return nil }()
		u := func() any { if (pairp(uses) && (alTail(uses) == nil)) { return xaAirRaOpndVid(alHead(uses)) }; return nil }()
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
					alTruthy(xaAirRaCopyOpP(xaAirRaMinstOp(mi)))) {
					return alPut(m, d, u)
				} else {
					return m
				}
			}(),
		)
	}
}

// Direct copy sources over the block order.
func xaAirRaChkCcSrc(ord any, blks any, cnt any, m any) any {
	if (ord == nil) {
		return m
	} else {
		minsts := xaAirRaMblkMinsts(alVecRef(blks, alHead(ord)))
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

// The checker's copy-class root map of `mfn` over the linear block order `ord` (64-hop limit, as in the allocator).
func xaAirRaChkCcRoots(mfn any, ord any) any {
	blks := xaAirRaMfnBlks(mfn)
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
		d := xaAirRaOpndVid(alHead(defs))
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
	} else if ((!(xaAirRaOpndVid(alHead(uses)) == d)) &&
		alEqual(alGet(locMap, xaAirRaOpndVid(alHead(uses))), dloc)) {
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
				if (alEq(xaAirRaOpndCon(alHead(defs)), alSym("early")) &&
					(!(alGet(locMap, xaAirRaOpndVid(alHead(defs))) == nil))) {
					return xaAirRaChkEarlyUses(
						xaAirRaOpndVid(alHead(defs)),
						alGet(locMap, xaAirRaOpndVid(alHead(defs))),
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
		d := xaAirRaOpndVid(alHead(defs))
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
		return xaAirRaChkOpndVids(alTail(opnds), alCons(xaAirRaOpndVid(alHead(opnds)), acc))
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
// save entries, and recording `ae-pos -> live val locations` at arena exits. Returns `(vec errs live occ ae-m)`.
func xaAirRaChkPreciseInsts(minsts any, i any, blkStart any, live any, occ any, locMap any, vrepM any, target any, countedP any, allCaller any, planM any, ccm any, aeM any, errs any) any {
	if (i < 0) {
		return []any{errs, live, occ, aeM}
	} else {
		mi := alVecRef(minsts, i)
		ipos := alWrap((blkStart + alWrap((2 * alWrap((i + 1))))))
		fl := xaAirRaMinstFlags(mi)
		tcallP := func() any { if ((fl & 3) == 0) { return nil }; return xaAirVTailcallOpP(xaAirRaMinstOp(mi)) }()
		cspP := (!((fl & 256) == 0))
		spP := ((!alTruthy(tcallP)) && (!alTruthy(cspP)) && (!((fl & 1) == 0)))
		callP := ((!alTruthy(tcallP)) && (!((fl & 2) == 0)))
		clobs0 := xaAirRaMinstClobbers(mi)
		clobs := func() any { if (alTruthy(callP) || (alTruthy(spP) && (clobs0 == nil))) { return allCaller }; return clobs0 }()
		defs := xaAirRaMinstDefs(mi)
		uses := xaAirRaMinstUses(mi)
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
		aeM1 := func() any { if ((fl & 32) == 0) { return aeM }; return alPut(aeM, ipos, xaAirRaChkAeLiveLocs(mapKeys(live), dset, locMap, vrepM, map[any]any{})) }()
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
			alTail(og),
		)
	}
}

// Independent hole-aware crossing and interference check over every block (live-out sets from the shared liveness
// solver); returns `(errs . ae-m)`.
func xaAirRaChkPreciseBlks(ord any, blks any, blkSpans any, liveOut any, locMap any, vrepM any, target any, countedP any, planM any, ccm any, aeM any, errs any) any {
	if (ord == nil) {
		return alCons(errs, aeM)
	} else {
		bid := alHead(ord)
		bs := alGet(blkSpans, bid)
		blk := alVecRef(blks, bid)
		minsts := xaAirRaMblkMinsts(blk)
		lo := func() any { if (bid < alLen(liveOut)) { return alVecRef(liveOut, bid) }; return nil }()
		if (bs == nil) {
			return xaAirRaChkPreciseBlks(
				alTail(ord),
				blks,
				blkSpans,
				liveOut,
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
				alTail(og),
			)
			errs1 := xaAirRaChkParamInterf(
				xaAirRaMblkParams(blk),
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
				liveOut,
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
		loc := alGet(locMap, xaAirRaVregId(alVecRef(vregs, i)))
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
		loc := alGet(locMap, xaAirRaVregId(alVecRef(vregs, i)))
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
func xaAirRaCheckResult(mfn any, target any, res any) any {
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
	vregs := xaAirRaMfnVregs(mfn)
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
	hasCatch := (!(xaAirRaMfnHasCatch(mfn) == nil))
	hasSp := alOr(
		(!(xaAirRaMfnHasSafepoint(mfn) == nil)),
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
		xaAirRaChkAdjBlks(xaAirRaMfnBlks(mfn), 0, alLen(xaAirRaMfnBlks(mfn)), map[any]any{}),
		errs10,
	)
	errs12 := xaAirRaChkMovesFlags(xaAirRaResMoves(res), xaAirRaIvinfoFlagRanges(ivinfo), errs11)
	errs13 := xaAirRaChkFlagClobs(xaAirRaIvinfoFlagClobs(ivinfo), errs12)
	mvMap := xaAirRaChkIndexMoves(xaAirRaResMoves(res), map[any]any{})
	errs14 := xaAirRaChkConstraintsBlks(
		xaAirRaMfnBlks(mfn),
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
	prec := xaAirRaChkPreciseBlks(
		order,
		xaAirRaMfnBlks(mfn),
		xaAirRaIvinfoBlkSpans(ivinfo),
		nth(1, liv),
		locMap,
		xaAirRaBuildVrepMap(vregs, 0, nv, map[any]any{}),
		target,
		countedP,
		xaAirRaChkPlanMap(plan, map[any]any{}),
		xaAirRaChkCcRoots(mfn, order),
		map[any]any{},
		errs15,
	)
	errs16 := xaAirRaChkArenaExits(
		xaAirRaIvinfoArenaExits(ivinfo),
		xaAirRaResScrubPlan(res),
		ivs,
		locMap,
		target,
		alTail(prec),
		alHead(prec),
	)
	errs18 := xaAirRaChkSavePlan(
		plan,
		-1,
		xaAirRaWlSetLoop(
			xaAirRaCspPositions(order, xaAirRaMfnBlks(mfn), xaAirRaIvinfoBlkSpans(ivinfo), nil),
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
		} else if ((!alTruthy(inArena)) && (acc == nil) && (alMod(bid, 10) == 6)) {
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

// Runs and verifies both `allocate` and `allocate-fast` on a MIR function and returns pass flags and frame metrics.
func xaAirRaBenchRun(mfn any, target any) any {
	rFull := xaAirRaAllocate(mfn, target)
	cFull := xaAirRaCheckResult(mfn, target, rFull)
	rFast := xaAirRaAllocateFast(mfn, target)
	cFast := xaAirRaCheckResult(mfn, target, rFast)
	return []any{
		nth(0, cFull),
		nth(0, cFast),
		alLen(xaAirRaMfnVregs(mfn)),
		alLen(xaAirRaMfnBlks(mfn)),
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
	} else if (xaAirRaIvClass(alHead(ivs)) == xaAirRaChkCls(xaAirRaIvVid(alHead(ivs)), ccm)) {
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
				(xaAirRaIvCrossesCall(nth(1, tcIvs)) == nil))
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
	livEqOk := (alEqual(nth(0, livBm), nth(0, livGen)) && alEqual(nth(1, livBm), nth(1, livGen)))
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
	chainOk := alAnd(
		xaAirRaChainCheck(64, tx64),
		func() any {
			return alAnd(
				xaAirRaChainCheck(65, tx64),
				func() any {
					return alAnd(
						xaAirRaChainCheck(66, tx64),
						func() any {
							return alAnd(
								xaAirRaChainCheck(64, ta64),
								func() any {
									return alAnd(xaAirRaChainCheck(65, ta64), func() any { return xaAirRaChainCheck(66, ta64) })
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
																																									chainOk,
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
		),
		[]any{alSym("parcopy"), pc1, pc2, pc3, pcA64SimdFpOk, pcErrTmp, pcErrDup},
		[]any{alSym("air-x64"), nth(0, bAirX64), nth(1, bAirX64), nth(4, bAirX64)},
		[]any{alSym("air-a64"), nth(0, bAirA64), nth(1, bAirA64), nth(4, bAirA64)},
		[]any{alSym("nested-arena"), arenaNestedOk},
		[]any{alSym("catch"), catchOk},
		[]any{alSym("raw-sp"), rawSpOk},
		[]any{alSym("rpo"), rpoOk},
		[]any{alSym("alloca"), allocaOk},
		[]any{alSym("tailcall-rpo"), tcOk},
		[]any{alSym("raw-root"), rawRootOk},
		[]any{alSym("liv-bm-eq"), livEqOk},
		[]any{alSym("neg-caught"), (nth(0, negChk) == nil)},
		[]any{alSym("copy-chain"), chainOk},
		[]any{alSym("stress-x64"), bStressX64},
		[]any{alSym("stress-a64"), bStressA64},
	}
}

