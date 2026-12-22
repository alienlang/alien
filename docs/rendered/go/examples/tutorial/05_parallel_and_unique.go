// [Alien pure view (go) | 5 fns, 0 structs | 1 effectful]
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

// Sums elements in [i, n) of a borrowed &i64-vec without copying.
// local
// &borrow: v: &i64-vec
func sumRange(v []int64, i int64, n int64, acc int64) int64 {
	if (i >= n) {
		return acc
	} else {
		return sumRange(v, (i + 1), n, (acc + alVecRef(v, i)))
	}
}

// Pure helper summing a borrowed batch of expense amounts via pure par-let (scheduled across available cores when beneficial).
// &borrow: v: &i64-vec
func parSumBatch(v []int64) int64 {
	n := alLen(v)
	mid := alDiv(n, 2)
	// par-let
	lo := sumRange(v, 0, mid, 0)
	hi := sumRange(v, mid, n, 0)
	return (lo + hi)
}

// Fills a uniquely owned !i64-vec in place (zero extra copies; each i64-vec-set returns the unique handle).
// !unique: buf: !i64-vec, -> !i64-vec
func fillBuckets(buf []int64, i int64, n int64) []int64 {
	if (i >= n) {
		return buf
	} else {
		return fillBuckets(i64VecSet(buf, i, ((i + 1) * 100)), (i + 1), n)
	}
}

// Builds two unique !i64-vec buffers in place, sums both concurrently with pure par-let,
// then updates slot 0 of buffer a in place (FBIP) and re-sums with zero copies.
func analyzeParallel() []any {
	var a []int64 = fillBuckets(i64VecMake(4, 0), 0, 4) // !unique
	var b []int64 = fillBuckets(i64VecMake(6, 0), 0, 6) // !unique
	totals := func() any {
		// par-let
		ta := parSumBatch(a)
		tb := parSumBatch(b)
		return []any{ta, tb}
	}()
	var a2 []int64 = i64VecSet(a, 0, 500) // !unique
	afterA := parSumBatch(a2)
	return []any{alVecRef(totals, 0), alVecRef(totals, 1), afterA}
}

// Prints deterministic parallel totals and post-FBIP sum.
// !caps: !io
func main() int64 {
	res := analyzeParallel()
	print(alCat("Batch A=", alStr(alVecRef(res, 0)), " Batch B=", alStr(alVecRef(res, 1)), " After in-place update=", alStr(alVecRef(res, 2))))
	return 0
}

