// [Alien pure view (go) | 13 fns, 1 structs | 0 effectful]
package alien

// Alien semantics helpers used below
type AlPair struct {
	Head any
	Tail any
}

func alDiv(a, b int64) int64 { q := a / b; if a%b != 0 && (a < 0) != (b < 0) { return q - 1 }; return q } // floored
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
	case AlPair:
		var n int64
		cur := v
		for p, ok := cur.(AlPair); ok; p, ok = cur.(AlPair) {
			n++
			cur = p.Tail
		}
		if s, ok := cur.([]any); ok {
			n += int64(len(s))
		}
		return n
	default:
		return 0
	}
}
func alAssert(ok bool, kind string) { if !ok { panic(kind + " contract failed") } }
func alVecMaxLen[T any](v []T) int {
	switch any(v).(type) {
	case []uint8:
		return 268435456
	case []int32, []float32:
		return 134217724
	default:
		return 33554432
	}
}
func alVecAppend[T any](a, b []T) []T {
	if len(a)+len(b) > alVecMaxLen(a) {
		panic("vector size limit exceeded")
	}
	out := make([]T, len(a)+len(b))
	copy(out, a)
	copy(out[len(a):], b)
	return out
}
func alVecPush[T any](v []T, x T) []T {
	if len(v) >= 33554432 {
		panic("vector size limit exceeded")
	}
	out := make([]T, len(v)+1)
	copy(out, v)
	out[len(v)] = x
	return out
}
func alVecSub[T any](v []T, lo, hi int64) []T {
	if lo < 0 || hi < lo || hi > int64(len(v)) {
		panic("Index out of bounds")
	}
	out := make([]T, hi-lo)
	copy(out, v[lo:hi])
	return out
}
func alVecTake[T any](v []T, k int64) []T { return alVecSub(v, 0, k) }
func alVecDrop[T any](v []T, k int64) []T { return alVecSub(v, k, int64(len(v))) }
func alVecTail[T any](v []T) []T { return alVecSub(v, 1, int64(len(v))) }

// Alien `int` is an exact integer; this Go view spells it as 64-bit AlInt: int arithmetic is checked and
// panics past the int64 range, and an integer literal beyond it is a compile error.
type AlInt = int64

func alIntAdd(a, b AlInt) AlInt {
	r := a + b
	if (b > 0 && r < a) || (b < 0 && r > a) {
		panic("Alien int overflow: exceeds the Go view's 64-bit range")
	}
	return r
}

func alIntSub(a, b AlInt) AlInt {
	r := a - b
	if (b < 0 && r < a) || (b > 0 && r > a) {
		panic("Alien int overflow: exceeds the Go view's 64-bit range")
	}
	return r
}

func alIntMul(a, b AlInt) AlInt {
	if a == 0 || b == 0 {
		return 0
	}
	r := a * b
	if r/b != a || (a == -1 && b == -1<<63) || (b == -1 && a == -1<<63) {
		panic("Alien int overflow: exceeds the Go view's 64-bit range")
	}
	return r
}

// Structured summary returned by main so both compiled modes and Lean 4 share a typed result.
type LinearReport struct {
	JoinedLen int64
	TailLen int64
	LeftLen int64
	RightLen int64
	MidLen int64
	MidHead AlInt
	RejoinLen int64
	ShiftedTail AlInt
	DoubleLen int64
	FbipTotal AlInt
}

func makeLinearreport(joinedLen int64, tailLen int64, leftLen int64, rightLen int64, midLen int64, midHead AlInt, rejoinLen int64, shiftedTail AlInt, doubleLen int64, fbipTotal AlInt) LinearReport {
	return LinearReport{JoinedLen: joinedLen, TailLen: tailLen, LeftLen: leftLen, RightLen: rightLen, MidLen: midLen, MidHead: midHead, RejoinLen: rejoinLen, ShiftedTail: shiftedTail, DoubleLen: doubleLen, FbipTotal: fbipTotal}
}

// Concatenates two length-indexed i64 vectors into one of exact static length (+ M N).
func joinTracks(a []int64 /* len=M */, b []int64 /* len=N */) []int64 /* len=(+ M N) */ {
	alAssert(((alLen(a) + alLen(b)) <= 33554432), "requires")
	return alVecAppend(a, b)
}

// Appends one sample to a length-N vector, producing exact static length (+ N 1).
func pushSample(v []int64 /* len=N */, x int64) []int64 /* len=(+ N 1) */ {
	alAssert((alLen(v) < 33554432), "requires")
	return alVecPush(v, x)
}

// Drops the leading element of a length-N vector, producing exact static length (- N 1).
func dropFirst(v []int64 /* len=N */) []int64 /* len=(- N 1) */ {
	return alVecTail(v)
}

// Extracts the left length-M prefix from a combined (+ M N) vector via vec-take.
func splitLeft(ab []int64 /* len=(+ M N) */, a []int64 /* len=M */, b []int64 /* len=N */) []int64 /* len=M */ {
	return alVecTake(ab, alLen(a))
}

// Extracts the right length-N suffix from a combined (+ M N) vector via vec-drop.
func splitRight(ab []int64 /* len=(+ M N) */, a []int64 /* len=M */, b []int64 /* len=N */) []int64 /* len=N */ {
	return alVecDrop(ab, alLen(a))
}

// Extracts an interior length-N window from a (+ M N 2) buffer via vec-sub.
func windowMid(v []int64 /* len=(+ M N 2) */, a []int64 /* len=M */, b []int64 /* len=N */) []int64 /* len=N */ {
	return alVecSub(v, (alLen(a) + 1), ((alLen(a) + alLen(b)) + 1))
}

// Splits a combined (+ M N) vector at (len a) and rejoins both halves, preserving (+ M N).
func splitRejoin(ab []int64 /* len=(+ M N) */, a []int64 /* len=M */, b []int64 /* len=N */) []int64 /* len=(+ M N) */ {
	alAssert(((alLen(a) + alLen(b)) <= 33554432), "requires")
	return alVecAppend(alVecTake(ab, alLen(a)), alVecDrop(ab, alLen(a)))
}

// Pushes one value and drops the head, statically returning to length N.
func shiftWindow(v []int64 /* len=N */, x int64) []int64 /* len=N */ {
	alAssert((alLen(v) < 33554432), "requires")
	return alVecTail(alVecPush(v, x))
}

// Verifies a 2*N length relationship anchored by parameter a of length N.
func doubleLenCheck(a []int64 /* len=N */, b []int64 /* len=(* 2 N) */) int64 {
	result := alLen(b)
	alAssert((result == (2 * alLen(a))), "ensures")
	return result
}

// Sums positive elements in [i, i+rem) of a borrowed &i64-vec, proving non-negativity and termination.
// local
// &borrow: v: &i64-vec
func sumPosRange(v []int64, i int64, rem int64, acc AlInt) AlInt {
	// decreases: rem
	alAssert(((i >= 0) && (rem >= 0) && ((i + rem) <= alLen(v)) && ((i + rem) <= 33554432) && (acc >= 0)), "requires")
	result := func() AlInt {
		if (rem <= 0) {
			return acc
		} else if (i < alLen(v)) {
			x := alVecRef(v, i)
			if (x > 0) {
				return sumPosRange(v, (i + 1), (rem - 1), alIntAdd(acc, x))
			} else {
				return sumPosRange(v, (i + 1), (rem - 1), acc)
			}
		} else {
			return acc
		}
	}()
	alAssert((result >= 0), "ensures")
	return result
}

// Reads both halves of a borrowed &i64-vec concurrently inside pure par-let without copying.
// &borrow: v: &i64-vec
func parSumBorrowed(v []int64) AlInt {
	n := alLen(v)
	if (n <= 33554432) {
		mid := alDiv(n, 2)
		// par-let
		lo := sumPosRange(v, 0, mid, 0)
		hi := sumPosRange(v, mid, (n - mid), 0)
		return alIntAdd(lo, hi)
	} else {
		return 0
	}
}

// Borrows a unique !i64-vec concurrently in par-let, updates slot idx in place via FBIP, and re-sums in parallel.
// !unique: v: !i64-vec
func parBorrowFbip(v []int64, idx int64, val int64) AlInt {
	alAssert(((idx >= 0) && (idx < alLen(v)) && (alLen(v) <= 33554432)), "requires")
	n := alLen(v)
	before := func() any {
		// par-let
		s := sumPosRange(v, 0, n, 0)
		cur := alVecRef(v, idx)
		return alIntAdd(s, cur)
	}()
	var v2 []int64 = i64VecSet(v, idx, val) // !unique
	after := parSumBorrowed(v2)
	return alIntAdd(before, after)
}

// Runs the linear-length vector algebra and zero-copy par-let borrow + FBIP reuse showcase.
func main() LinearReport {
	a := i64VecSet(i64VecMake(2, 10), 1, 20)
	b := i64VecSet(i64VecSet(i64VecMake(3, 30), 1, 40), 2, 50)
	ab := joinTracks(a, b)
	abP := pushSample(ab, 60)
	tailV := dropFirst(abP)
	leftV := splitLeft(ab, a, b)
	rightV := splitRight(ab, a, b)
	padded := pushSample(pushSample(ab, 70), 80)
	midV := windowMid(padded, a, b)
	rejoined := splitRejoin(ab, a, b)
	shifted := shiftWindow(a, 99)
	dblN := doubleLenCheck(a, joinTracks(a, a))
	var u0 []int64 = i64VecMake(6, 1) // !unique
	var u1 []int64 = i64VecSet(i64VecSet(i64VecSet(u0, 1, 2), 2, 3), 3, 4) // !unique
	var uniq []int64 = i64VecSet(i64VecSet(u1, 4, 5), 5, 6) // !unique
	fbipTotal := parBorrowFbip(uniq, 2, 13)
	return makeLinearreport(
		alLen(ab),
		alLen(tailV),
		alLen(leftV),
		alLen(rightV),
		alLen(midV),
		func() any { if (alLen(midV) > 0) { return alVecRef(midV, 0) }; return 0 }(),
		alLen(rejoined),
		func() any { if (alLen(shifted) > 1) { return alVecRef(shifted, 1) }; return 0 }(),
		dblN,
		fbipTotal,
	)
}

