// [Alien pure view (go) | 8 fns, 3 structs | 0 effectful]
package alien

// Alien semantics helpers used below
type AlSym string

func alSym(s string) AlSym { return AlSym(s) }
func alAt(v any, i int64) any {
	switch x := v.(type) {
	case string:
		if i < 0 { i += int64(len(x)) }
		return int64(x[i])
	case []any:
		if i < 0 { i += int64(len(x)) }
		return x[i]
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
func alDel(m map[any]any, k any) map[any]any {
	out := make(map[any]any, len(m))
	for mk, mv := range m { if mk != k { out[mk] = mv } }
	return out
}
func alAssert(ok bool, kind string) { if !ok { panic(kind + " contract failed") } }

// module adt.core

// export: option, none, some, option-p, none-p, some-p, some-val, result, ok, err, result-p, ok-p, err-p, ok-val, err-msg, box, make-box, box-p, box-val, box-with-val, unwrap-or, score-result

type AdtCore__Option[A any] interface {
	isAdtCore__Option()
}

type AdtCore__None[A any] struct{}

func (AdtCore__None[A]) isAdtCore__Option() {}

type AdtCore__Some[A any] struct {
	Val A
}

func (AdtCore__Some[A]) isAdtCore__Option() {}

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
		if func() bool { _, ok := __xar_m.(AdtCore__None); return ok }() {
			return fallback
		} else if func() bool { _, ok := __xar_m.(AdtCore__Some); return ok }() && func(v any) bool { return (v > 0) }(__xar_m.(AdtCore__Some).Val) {
			v := __xar_m.(AdtCore__Some).Val
			return v
		} else if func() bool { _, ok := __xar_m.(AdtCore__Some); return ok }() {
			return fallback
		} else {
			return nil
		}
	}()
	alAssert((result >= 0), "ensures")
	return result
}

// Demonstrates nested Option/Result pattern matching with :when guards and a non-negative refinement.
func adt_core__scoreResult(opt AdtCore__Option[AdtCore__Result[int64, string]]) int64 {
	result := func() int64 {
		__xar_m := opt
		if func() bool { _, ok := __xar_m.(AdtCore__None); return ok }() {
			return 0
		} else if (func() bool { _, ok := __xar_m.(AdtCore__Some); return ok }() && func() bool { _, ok := __xar_m.(AdtCore__Some).Val.(AdtCore__Ok); return ok }()) && func(n any) bool { return (n > 10) }(__xar_m.(AdtCore__Some).Val.(AdtCore__Ok).Val) {
			n := __xar_m.(AdtCore__Some).Val.(AdtCore__Ok).Val
			return (n * 2)
		} else if (func() bool { _, ok := __xar_m.(AdtCore__Some); return ok }() && func() bool { _, ok := __xar_m.(AdtCore__Some).Val.(AdtCore__Ok); return ok }()) && func(n any) bool { return (n > 0) }(__xar_m.(AdtCore__Some).Val.(AdtCore__Ok).Val) {
			n := __xar_m.(AdtCore__Some).Val.(AdtCore__Ok).Val
			return n
		} else if (func() bool { _, ok := __xar_m.(AdtCore__Some); return ok }() && func() bool { _, ok := __xar_m.(AdtCore__Some).Val.(AdtCore__Ok); return ok }()) {
			return 0
		} else if (func() bool { _, ok := __xar_m.(AdtCore__Some); return ok }() && func() bool { _, ok := __xar_m.(AdtCore__Some).Val.(AdtCore__Err); return ok }()) {
			_msg := __xar_m.(AdtCore__Some).Val.(AdtCore__Err).Msg
			return 0
		} else {
			return nil
		}
	}()
	alAssert((result >= 0), "ensures")
	return result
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

// Populates a linear !map with "agent-<i>" -> #(i, i^2) entries using in-place !vec updates.
// local
// !unique: m: !map, -> !map
func buildUniqueIndex(i int64, n int64, m map[any]any) map[any]any {
	if (i >= n) {
		return m
	} else {
		k := alCat("agent-", alStr(i))
		var v0 []any = []any{0, 0} // !unique
		var v1 []any = alPut(v0, 0, i) // !unique
		var v2 []any = alPut(v1, 1, (i * i)) // !unique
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
func simdSummary() any {
	fv := f32VecFromList([]any{f64(1), f64(2), f64(3), f64(4)})
	fv2 := f32VecScale(fv, f64(2))
	fdot := f64ToInt(f32VecDot(fv, fv2))
	var iv0 []int32 = i32VecMake(4, 10) // !unique
	var iv1 []int32 = bumpI32(iv0, 0, 4) // !unique
	isum := i32VecSum(iv1)
	uv := u8VecFromList([]any{65, 76, 73, 69, 78})
	uidx := u8VecFind(uv, 73, 0)
	usum := u8VecSum(uv)
	return []any{fdot, isum, uidx, usum}
}

// Returns map length along with the indexed id and square for key as multiple return values.
// local
func stats(m map[any]any, key string) (any, any, any) {
	var v []any = alGet(m, key)
	return alLen(m), alAt(v, 0), alAt(v, 1)
}

// End-to-end pure v2 showcase combining qualified ADTs, with-arena linear maps, SIMD vecs, and bytes-*.
func demo() any {
	boxed := adt_core__makeBox(clampPos(21))
	optHit := AdtCore__Some{Val: AdtCore__Ok{Val: adt_core__boxVal(boxed)}}
	optMiss := AdtCore__None{}
	arenaRes := func() any {
	// with-arena
	var m0 map[any]any = map[any]any{} // !unique
	var m1 map[any]any = buildUniqueIndex(0, 100, m0) // !unique
	origCnt := alLen(m1)
	var m2 map[any]any = alDel(m1, "agent-0") // !unique
	sScore := adt_core__scoreResult(optHit)
	sNone := adt_core__unwrapOr(optMiss, 7)
	cnt, id, sq := stats(m2, "agent-42")
	return []any{origCnt, cnt, id, sq, sScore, sNone}
}()
	hdr := bytesConcat([]any{"ALIN", bytesU32(1), bytesU64(42)})
	simd := simdSummary()
	return []any{alSym("pure-ok"), []any{alSym("orig-len"), nth(0, arenaRes), alSym("after-del"), nth(1, arenaRes), alSym("id"), nth(2, arenaRes), alSym("sq"), nth(3, arenaRes)}, []any{alSym("adt-score"), nth(4, arenaRes), alSym("adt-none"), nth(5, arenaRes)}, []any{alSym("simd-f32-dot"), nth(0, simd), alSym("i32-sum"), nth(1, simd), alSym("u8-find"), nth(2, simd), alSym("u8-sum"), nth(3, simd)}, []any{alSym("bytes-len"), alLen(hdr), alSym("magic"), alSub(hdr, 0, 4), alSym("ver"), bytesU32At(hdr, 4), alSym("val"), bytesU64At(hdr, 8)}}
}

