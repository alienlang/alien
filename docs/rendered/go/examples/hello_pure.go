// [Alien pure view (go) | 23 fns, 3 structs | 1 effectful]
package alien

// Alien semantics helpers used below
type AlSym string

type AlPair struct {
	Head any
	Tail any
}

func alSym(s string) AlSym { return AlSym(s) }
func alDiv(a, b int64) int64 { q := a / b; if a%b != 0 && (a < 0) != (b < 0) { return q - 1 }; return q } // floored
func alMod(a, b int64) int64 { m := a % b; if m != 0 && (m < 0) != (b < 0) { return m + b }; return m } // floored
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
func alVecSum(v any) any {
	switch xs := v.(type) {
	case []float64:
		var s float64
		for _, x := range xs {
			s += x
		}
		return s
	case []float32:
		var s float64
		for _, x := range xs {
			s += float64(x)
		}
		return s
	case []int64:
		var s int64
		for _, x := range xs {
			s += x
		}
		return s
	case []int32:
		var s int64
		for _, x := range xs {
			s += int64(x)
		}
		return s
	case []uint8:
		var s int64
		for _, x := range xs {
			s += int64(x)
		}
		return s
	case []any:
		var sf float64
		var si int64
		isF := false
		for _, e := range xs {
			switch n := e.(type) {
			case float64:
				if !isF {
					sf = float64(si)
					isF = true
				}
				sf += n
			case int64:
				if isF {
					sf += float64(n)
				} else {
					si += n
				}
			case int:
				if isF {
					sf += float64(n)
				} else {
					si += int64(n)
				}
			}
		}
		if isF {
			return sf
		}
		return si
	default:
		return int64(0)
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

// module adt.core

// export: option, none, some, option-p, none-p, some-p, some-val, result, ok, err, result-p, ok-p, err-p, ok-val, err-msg, box, make-box, box-p, box-val, box-with-val, unwrap-or, score-result

// Optional value ADT representing either absence (`None`) or a present payload (`Some`).
type AdtCore__Option[A any] interface {
	isAdtCore__Option()
}

type AdtCore__None[A any] struct{}

func (AdtCore__None[A]) isAdtCore__Option() {}

type AdtCore__Some[A any] struct {
	Val A
}

func (AdtCore__Some[A]) isAdtCore__Option() {}

// Fallible outcome ADT representing either a success value (`Ok`) or an error message (`Err`).
type AdtCore__Result[Ok any, Err any] interface {
	isAdtCore__Result()
}

type AdtCore__Ok[Ok any, Err any] struct {
	Val Ok
}

func (AdtCore__Ok[Ok, Err]) isAdtCore__Result() {}

type AdtCore__Err[Ok any, Err any] struct {
	Msg Err
}

func (AdtCore__Err[Ok, Err]) isAdtCore__Result() {}

// Generic single-field immutable wrapper struct.
type AdtCore__Box[A any] struct {
	Val A
}

func adt_core__makeBox[A any](val A) AdtCore__Box[A] {
	return AdtCore__Box[A]{Val: val}
}

// Extracts a positive Some payload or falls back to preserve the >= 0 refinement postcondition.
func adt_core__unwrapOr(opt AdtCore__Option[int64], fallback int64) int64 {
	alAssert((fallback >= 0), "requires")
	result := func() int64 {
		__xar_m := opt
		if _, ok := __xar_m.(AdtCore__None[int64]); ok {
			return fallback
		}
		if __xar_v, ok := __xar_m.(AdtCore__Some[int64]); ok {
			v := __xar_v.Val
			_ = v
			if (v > 0) {
				return v
			}
		}
		if _, ok := __xar_m.(AdtCore__Some[int64]); ok {
			return fallback
		}
		panic("non-exhaustive")
	}()
	alAssert((result >= 0), "ensures")
	return result
}

// Demonstrates nested Option/Result pattern matching with :when guards and a non-negative refinement.
func adt_core__scoreResult(opt AdtCore__Option[AdtCore__Result[int64, string]]) int64 {
	result := func() int64 {
		__xar_m := opt
		if _, ok := __xar_m.(AdtCore__None[AdtCore__Result[int64, string]]); ok {
			return 0
		}
		if __xar_v, ok := __xar_m.(AdtCore__Some[AdtCore__Result[int64, string]]); ok {
			res := __xar_v.Val
			_ = res
			__xar_m_2 := res
			if __xar_v_2, ok := __xar_m_2.(AdtCore__Ok); ok {
				n := __xar_v_2.Val
				_ = n
				if ((n > 10) && (n <= 1000000)) {
					return (n * 2)
				}
			}
			if __xar_v_2, ok := __xar_m_2.(AdtCore__Ok); ok {
				n := __xar_v_2.Val
				_ = n
				if (n > 0) {
					return n
				}
			}
			if _, ok := __xar_m_2.(AdtCore__Ok); ok {
				return 0
			}
			if __xar_v_2, ok := __xar_m_2.(AdtCore__Err); ok {
				_msg := __xar_v_2.Msg
				_ = _msg
				return 0
			}
			panic("non-exhaustive")
		}
		panic("non-exhaustive")
	}()
	alAssert((result >= 0), "ensures")
	return result
}

// Non-negative 61-bit integer refinement alias.
type NonNegI64 = int64 /* refine n: (>= n 0) */

// Strictly positive 61-bit integer refinement alias.
type PosI64 = int64 /* refine n: (> n 0) */

// Closed singleton symbol union tagging the outcome of demo.
type PureStatus = AlSym /* 'pure-ok | 'pure-degraded */

// Optional integer score returning nil outside the supported tier range.
type OptScore = *int64

// Fixed 2-tuple pairing quotient and remainder scores.
type ScorePair = []any

// Fixed 6-tuple carrying budget, entry, and ADT scores produced inside the arena pass.
type ArenaReport = []any

// Fixed 4-tuple summarizing arena budget quotient, remainder, entry id, and squared id.
type ArenaStats = []any

// Fixed 2-tuple pairing scored Some/Ok and None fallback ADT outcomes.
type AdtStats = []any

// Fixed 4-tuple summarizing packed i32-vec and u8-vec SIMD dot, sum, and find results.
type SimdStats = []any

// Fixed 3-tuple packing magic tag, version number, and payload value.
type HeaderInfo = []any

// Top-level result tuple returned by demo combining status, arena, ADT, SIMD, and header summaries.
type DemoResult = []any

// Generic polymorphic tuple swap demonstrating explicit function-level type parameters.
func swap[A any, B any](p []any) []any {
	return []any{alVecRef(p, 1), alVecRef(p, 0)}
}

// Computes an optional tier bonus returning nil outside the supported 1..100 range.
// local
func lookupBonus(tier int64) OptScore {
	if ((tier > 0) && (tier <= 100)) {
		return (tier * 7)
	} else {
		panic("non-exhaustive")
	}
}

// Unwraps a nullable score via flow-sensitive narrowing to a guaranteed i64.
func scoreOr(opt OptScore, fallback int64) int64 {
	if (!(opt == nil)) {
		return opt
	} else {
		return fallback
	}
}

// Accepts any effect-annotated endomorphism and returns its seed value while preserving effect !e.
// !caps: !e
func keepSeed[A any](_f func(A) A, x A) A {
	return x
}

// Caps a refined positive integer at 100 while preserving the >= 0 postcondition.
// local
func clampPos(x PosI64) NonNegI64 {
	if (x > 100) {
		return 100
	} else {
		return x
	}
}

// Maps a closed PureStatus tag to its status code via exhaustive bare-key case (no catch-all arm).
// local
func statusCode(st PureStatus) int64 {
	__xar_case_k := st
	switch __xar_case_k {
	case alSym("pure-ok"):
		return 1
	case alSym("pure-degraded"):
		return 0
	default:
		panic("non-exhaustive")
	}
}

// Computes a boxed, clamped, and scored ADT value from a seed integer with verified refinements.
// local
func computeAdtScore(seed int64) int64 {
	clamped := func() any { if (seed > 0) { return clampPos(seed) }; return 0 }()
	boxed := adt_core__makeBox(clamped)
	return adt_core__scoreResult(AdtCore__Some{Val: AdtCore__Ok{Val: adt_core__boxVal(boxed)}})
}

// Unwraps an empty Option against a non-negative fallback with verified refinements.
// local
func computeAdtNone(fallback int64) int64 {
	return adt_core__unwrapOr(
		AdtCore__None{},
		func() any { if (fallback >= 0) { return fallback }; return 0 }(),
	)
}

// Increments elements [0, rem) of a linear 4-lane !i32-vec in place with verified bounds and termination.
// local
func bumpI32(iv []int32 /* len=4 */, rem NonNegI64) []int32 /* len=4 */ {
	// decreases: rem
	if (rem <= 0) {
		return iv
	} else {
		idx := (rem - 1)
		if ((idx >= 0) && (idx < alLen(iv))) {
			cur := alVecRef(iv, idx)
			return bumpI32(
				i32VecSet(
					iv,
					idx,
					func() any { if ((cur >= -1000000) && (cur <= 1000000)) { return (cur + 1) }; return cur }(),
				),
				idx,
			)
		} else {
			return iv
		}
	}
}

// Polymorphic bounded dot product requiring both packed i32 vectors to share the same static length N.
// local
func dotI32(a []int32 /* len=N */, b []int32 /* len=N */) NonNegI64 {
	raw := i32VecDot(a, b)
	if ((raw >= 0) && (raw <= 1000000)) {
		return raw
	} else {
		return 0
	}
}

// Allocates a 4-element !i32-vec initialized to 10 and increments every slot in place.
// local
func makeBumpedI32() []int32 /* len=4 */ {
	return bumpI32(i32VecMake(4, 10), 4)
}

// Allocates the 4-lane packed i32 weight vector consumed by the dot product.
// local
func makeWeightsI32() []int32 /* len=4 */ {
	return i32VecMake(4, 2)
}

// Builds the 5-byte u8 tag buffer carrying a marker byte at index 2.
// local
func makeTagsU8() []uint8 /* len=5 */ {
	return u8VecSet(u8VecMake(5, 65), 2, 73)
}

// Exercises packed length-indexed !i32-vec and u8-vec SIMD primitives and returns a fixed-arity SimdStats tuple.
// local
func simdSummary() SimdStats {
	w0 := makeWeightsI32()
	iv1 := makeBumpedI32()
	idot := dotI32(w0, iv1)
	isumRaw := alVecSum(iv1)
	isum := func() any { if ((isumRaw >= 0) && (isumRaw <= 1000000)) { return isumRaw }; return 0 }()
	uv1 := makeTagsU8()
	uidxRaw := u8VecFind(uv1, 73, 0)
	uidx := func() any { if ((uidxRaw >= -1) && (uidxRaw <= 1000000)) { return uidxRaw }; return -1 }()
	usumRaw := alVecSum(uv1)
	usum := func() any { if ((usumRaw >= 0) && (usumRaw <= 1000000)) { return usumRaw }; return 0 }()
	return []any{idot, isum, uidx, usum}
}

// Packs a fixed-arity heterogeneous header record as (tuple str i64 i64).
// local
func makeHeader(magic string, ver int64, val int64) HeaderInfo {
	return []any{magic, ver, val}
}

// Returns a pure typed closure incrementing bounded integers by 2.
// local
func makeStepper() func(int64) int64 {
	return func(n int64) int64 {
		if ((n >= -1000) && (n <= 1000)) {
			return (n + 2)
		} else {
			return 0
		}
	}
}

// Splits a bounded total into quotient and remainder via typed bind over (values ...).
// local
func splitBudget(total int64) ScorePair {
	if ((total >= 0) && (total <= 10000)) {
		q, r := alDiv(total, 4), alMod(total, 4)
		return []any{q, r}
	} else {
		return []any{0, 0}
	}
}

// Builds a 2-element length-indexed (vec i64 2) holding (id, id^2) for bounded id values.
// local
func makeEntry(id int64) []int64 /* len=2 */ {
	if ((id >= 0) && (id <= 100000)) {
		return []any{id, (id * id)}
	} else {
		return []any{0, 0}
	}
}

// Packs the 6 arena-pass integers into a fixed-arity ArenaReport tuple.
// local
func packArenaReport(q int64, r int64, id int64, sq int64, sScore int64, sNone int64) ArenaReport {
	return []any{q, r, id, sq, sScore, sNone}
}

// Runs the arena-scoped budget split, ADT scoring, and entry lookup, returning an ArenaReport tuple.
// local
func runArenaPass(seedVal int64, fallback int64) ArenaReport {
	// with-arena
	budget := splitBudget(170)
	sScore := computeAdtScore(seedVal)
	sNone := computeAdtNone(fallback)
	entry := makeEntry(42)
	q, r, id, sq := alVecRef(budget, 0), alVecRef(budget, 1), alVecGetOr(entry, 0, 0), alVecGetOr(entry, 1, 0)
	return packArenaReport(q, r, id, sq, sScore, sNone)
}

// End-to-end pure showcase combining qualified ADTs, strict types, nullable narrowing,
// heterogeneous tuples, typed bind/lambda, effect polymorphism, arenas, and SIMD vecs.
func demo() DemoResult {
	seedPair := swap([]any{0, 19})
	_stepper := makeStepper()
	s0 := alVecRef(seedPair, 0)
	seedVal := func() any { if ((s0 > 0) && (s0 <= 1000)) { return (s0 + 2) }; return 1 }()
	fallback := scoreOr(lookupBonus(1), 0)
	arenaRes := runArenaPass(seedVal, fallback)
	simd := simdSummary()
	hdr := makeHeader("ALIEN", 2, alVecRef(arenaRes, 2))
	st := func() any { if (statusCode(alSym("pure-ok")) == 1) { return alSym("pure-ok") }; return alSym("pure-degraded") }()
	return []any{
		st,
		[]any{
			alVecRef(arenaRes, 0),
			alVecRef(arenaRes, 1),
			alVecRef(arenaRes, 2),
			alVecRef(arenaRes, 3),
		},
		[]any{alVecRef(arenaRes, 4), alVecRef(arenaRes, 5)},
		simd,
		hdr,
	}
}

