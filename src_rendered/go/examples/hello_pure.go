// [Alien pure view (go) | 11 fns, 3 structs | 0 effectful]
package alien

// Alien semantics helpers used below
type AlSym string

type AlPair struct {
	Head any
	Tail any
}

func alSym(s string) AlSym { return AlSym(s) }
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
func alDel(m map[any]any, k any) map[any]any {
	out := make(map[any]any, len(m))
	for mk, mv := range m { if mk != k { out[mk] = mv } }
	return out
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
			if func() bool { _, ok := __xar_v.Val.(AdtCore__Ok); return ok }() {
				n := __xar_v.Val.(AdtCore__Ok).Val
				_ = n
				if (n > 10) {
					return (n * 2)
				}
			}
		}
		if __xar_v, ok := __xar_m.(AdtCore__Some[AdtCore__Result[int64, string]]); ok {
			if func() bool { _, ok := __xar_v.Val.(AdtCore__Ok); return ok }() {
				n := __xar_v.Val.(AdtCore__Ok).Val
				_ = n
				if (n > 0) {
					return n
				}
			}
		}
		if __xar_v, ok := __xar_m.(AdtCore__Some[AdtCore__Result[int64, string]]); ok {
			if func() bool { _, ok := __xar_v.Val.(AdtCore__Ok); return ok }() {
				return 0
			}
		}
		if __xar_v, ok := __xar_m.(AdtCore__Some[AdtCore__Result[int64, string]]); ok {
			if func() bool { _, ok := __xar_v.Val.(AdtCore__Err); return ok }() {
				_msg := __xar_v.Val.(AdtCore__Err).Msg
				_ = _msg
				return 0
			}
		}
		panic("non-exhaustive")
	}()
	alAssert((result >= 0), "ensures")
	return result
}

// Fixed-element integer vector representing one agent's `(index, index^2)` entry.
type EntryVec = []int64

// Map associating string keys with 64-bit integer scores.
type ScoreMap = map[string]int64

// Map indexing agent name strings to their `EntryVec` pairs.
type EntryIndex = map[string]EntryVec

// Generic polymorphic pair swap demonstrating explicit function-level type parameters.
func swap[A any, B any](p struct{ Head A; Tail B }) struct{ Head B; Tail A } {
	return alCons(alTail(p), alHead(p))
}

// Applies a statically checked unary endomorphism twice to a polymorphic value.
func applyTwice[A any](f func(A) A, x A) A {
	return f(f(x))
}

// Caps a refined positive integer at 100 while preserving the >= 0 postcondition.
// local
func clampPos(x int64) int64 {
	alAssert((x > 0), "requires")
	result := func() int64 {
		if (x > 100) {
			return 100
		} else {
			return x
		}
	}()
	alAssert((result >= 0), "ensures")
	return result
}

// Populates a linear (!map str EntryVec) with "agent-<i>" -> #(i, i^2) entries using in-place (!vec i64) updates.
// local
// !unique: m: (!map str entryvec), -> (!map str entryvec)
func buildUniqueIndex(i int64, n int64, m map[string]EntryVec) map[string]EntryVec {
	if (i >= n) {
		return m
	} else {
		k := alCat("agent-", alStr(i))
		var v0 []int64 = []any{0, 0} // !unique
		var v1 []int64 = alPut(v0, 0, i) // !unique
		var v2 []int64 = alPut(v1, 1, (i * i)) // !unique
		return buildUniqueIndex((i + 1), n, alPut(m, k, v2))
	}
}

// Increments every element in [i, n) of a linear !i32-vec in place via tail recursion.
// local
// !unique: iv: !i32-vec, -> !i32-vec
func bumpI32(iv []int32, i int64, n int64) []int32 {
	if (i >= n) {
		return iv
	} else {
		return bumpI32(alPut(iv, i, (alAt(iv, i) + 1)), (i + 1), n)
	}
}

// Exercises packed f32-vec, !i32-vec, and u8-vec SIMD primitives and collects their scalar results.
// local
func simdSummary() []int64 {
	fv := alVecFromList([]any{f64(1), f64(2), f64(3), f64(4)})
	fv2 := f32VecScale(fv, f64(2))
	fdot := f64ToInt(f32VecDot(fv, fv2))
	var iv0 []int32 = i32VecMake(4, 10) // !unique
	var iv1 []int32 = bumpI32(iv0, 0, 4) // !unique
	isum := alVecSum(iv1)
	uv := alVecFromList([]any{65, 76, 73, 69, 78})
	uidx := u8VecFind(uv, 73, 0)
	usum := alVecSum(uv)
	return []any{fdot, isum, uidx, usum}
}

// Returns map length along with the indexed id and square for key as multiple return values.
// local
func stats(m EntryIndex, key string) (any, any, any) {
	var v EntryVec = alMapGetOr(m, key, []any{0, 0})
	return alLen(m), alVecGetOr(v, 0, 0), alVecGetOr(v, 1, 0)
}

// Looks up a default score from a typed ScoreMap with a non-negative fallback.
// local
func defaultScore(m ScoreMap, key string) int64 {
	return alMapGetOr(m, key, 0)
}

// End-to-end pure v2 showcase combining qualified ADTs, parameterized containers, generics,
// checked fn types, with-arena linear maps, SIMD vecs, and bytes-*.
func demo() any {
	seedPair := swap(alCons(0, 19))
	seedVal := applyTwice(
		func(n any) any {
			return (n + 1)
		},
		alHead(seedPair),
	)
	boxed := adt_core__makeBox(clampPos(seedVal))
	optHit := AdtCore__Some{Val: AdtCore__Ok{Val: adt_core__boxVal(boxed)}}
	optMiss := AdtCore__None{}
	var defaults ScoreMap = map[any]any{"fallback": 7}
	fallback := defaultScore(defaults, "fallback")
	arenaRes := func() any {
		// with-arena
		var m0 map[string]EntryVec = map[any]any{} // !unique
		var m1 map[string]EntryVec = buildUniqueIndex(0, 100, m0) // !unique
		origCnt := alLen(m1)
		var m2 map[string]EntryVec = alDel(m1, "agent-0") // !unique
		sScore := adt_core__scoreResult(optHit)
		sNone := adt_core__unwrapOr(optMiss, fallback)
		cnt, id, sq := stats(m2, "agent-42")
		return []any{origCnt, cnt, id, sq, sScore, sNone}
	}()
	hdr := bytesConcat([]any{"ALIN", bytesU32(1), bytesU64(42)})
	simd := simdSummary()
	return []any{
		alSym("pure-ok"),
		[]any{
			alSym("orig-len"),
			nth(0, arenaRes),
			alSym("after-del"),
			nth(1, arenaRes),
			alSym("id"),
			nth(2, arenaRes),
			alSym("sq"),
			nth(3, arenaRes),
		},
		[]any{alSym("adt-score"), nth(4, arenaRes), alSym("adt-none"), nth(5, arenaRes)},
		[]any{
			alSym("simd-f32-dot"),
			nth(0, simd),
			alSym("i32-sum"),
			nth(1, simd),
			alSym("u8-find"),
			nth(2, simd),
			alSym("u8-sum"),
			nth(3, simd),
		},
		[]any{
			alSym("bytes-len"),
			alLen(hdr),
			alSym("magic"),
			alSub(hdr, 0, 4),
			alSym("ver"),
			bytesU32At(hdr, 4),
			alSym("val"),
			bytesU64At(hdr, 8),
		},
	}
}

