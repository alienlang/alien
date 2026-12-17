// [Alien pure view (go) | 17 fns, 0 structs | 1 effectful]
package alien

// Alien semantics helpers used below
type AlSym string

type AlPair struct {
	Head any
	Tail any
}

func alSym(s string) AlSym { return AlSym(s) }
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
	case AlPair:
		y, ok := b.(AlPair)
		return ok && alEqual(x.Head, y.Head) && alEqual(x.Tail, y.Tail)
	default:
		return alEq(a, b)
	}
}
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
func alCons(h, t any) AlPair { return AlPair{Head: h, Tail: t} }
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
func alNarrow[T any](x any) T {
	var zero T
	if x == nil { return zero }
	if v, ok := x.(T); ok { return v }
	switch any(zero).(type) {
	case int64:
		if n, ok := x.(int); ok { return any(int64(n)).(T) }
		if p, ok := x.(*int64); ok && p != nil { return any(*p).(T) }
	case *int64:
		switch n := x.(type) {
		case int64: return any(&n).(T)
		case int: v := int64(n); return any(&v).(T)
		}
	case *string:
		if s, ok := x.(string); ok { return any(&s).(T) }
	case *bool:
		if b, ok := x.(bool); ok { return any(&b).(T) }
	case *float64:
		if f, ok := x.(float64); ok { return any(&f).(T) }
	}
	return x.(T)
}

// Alien `int` is an exact integer; this Go view spells it as 64-bit AlInt: int arithmetic is checked and
// panics past the int64 range, and an integer literal beyond it is a compile error.
type AlInt = int64

// import macros

// import result as result

// Map associating string keys with 64-bit integer scores for lookup demos.
type ScoreMap = map[string]int64

// Nullable score used by the nil-short-circuiting macro examples.
type OptScore = *int64

// Fixed-shape card pairing an entry label with its normalized score.
type ScoreCard = []any

// Closed-union payload of a parse-positive result: the accepted score or its error message.
type ParseOut = any /* int64 | string */

// Request record demonstrating Wave-T18A structural record patterns with an optional :timeout field.
type JobReq = map[any]any /* record {:kind string; :path string; :timeout?: int64} */

// Closed union matched exhaustively via nil, (: p T) type patterns, and open record patterns.
type EventPayload = any /* int64 | AlSym | *JobReq */

// Strict element type for tagged demo summary rows (zero explicit 'any').
type DemoAtom = any /* AlSym | AlInt | string | []AlInt | struct{ Head AlSym; Tail ParseOut } */

// Strict top-level entry in the demo summary list.
type DemoRow = any /* AlSym | []DemoAtom */

type Score int64

// Increments a number by 1; used as a bare-symbol step in some-> demos.
// local
func inc(n int64) int64 {
	return (n + 1)
}

// Doubles a number; used as a bare-symbol step in -> and cond-> demos.
// local
func dbl(n int64) int64 {
	return (n * 2)
}

// Returns the map value only when strictly positive, yielding nil otherwise as a typed (? i64).
// local
func lookupPos(m ScoreMap, key string) OptScore {
	v := alMapGetOr(m, key, 0)
	if (v > 0) {
		return v
	} else {
		panic("non-exhaustive")
	}
}

// Halves even integers and returns nil for odd ones as (? i64) to drive nil-short-circuiting pipelines.
// local
func safeHalf(n int64) OptScore {
	if (alMod(n, 2) == 0) {
		return alDiv(n, 2)
	} else {
		panic("non-exhaustive")
	}
}

// Narrows a nullable OptScore to a guaranteed i64 via flow-sensitive null checking.
// local
func scoreOr(v OptScore, fallback int64) int64 {
	if (!(v == nil)) {
		return v
	} else {
		return fallback
	}
}

// Splits an integer into quotient and remainder using statically checked multiple return values.
// local
func splitScore(n int64) (int64, int64) {
	return alDiv(n, 2), alMod(n, 2)
}

// Packs a label and narrowed optional score into a fixed-arity heterogeneous (tuple str i64).
// local
func makeScoreCard(label string, v OptScore) ScoreCard {
	return []any{label, scoreOr(v, 0)}
}

// Applies an effect-polymorphic unary transform (fn (i64) i64 !e) to an integer score.
// local
// !caps: !e
func applyScore(f func(int64) int64, n int64) int64 {
	return f(n)
}

// Wraps positive numbers in (ok . n) and others in (err . msg) to exercise let-ok unwrapping,
// widening each payload into the closed union (or i64 str).
// local
func parsePositive(n int64) struct{ Head AlSym; Tail ParseOut } {
	if (n > 0) {
		var v ParseOut = n
		return struct{ Head AlSym; Tail ParseOut }{Head: alSym("ok"), Tail: v}
	} else {
		var v ParseOut = "non-positive"
		return struct{ Head AlSym; Tail ParseOut }{Head: alSym("err"), Tail: v}
	}
}

// Narrows a let-ok payload to i64 by ruling out the str alternative, falling back to 0 on a message.
// local
func parseOutI64(v ParseOut) int64 {
	if stringp(v) {
		return 0
	} else {
		return v
	}
}

// Wraps positive integers in result/Ok and non-positive ones in result/Err for let-result demos.
// local
func checkPosRes(n int64) result.Result[int64, string] {
	if (n > 0) {
		return result.ok(n)
	} else {
		return result.err("non-positive")
	}
}

// Looks up a strictly positive score as a typed Option for let-some and do-with demos.
// local
func lookupPosOpt(m ScoreMap, key string) result.Option[int64] {
	v := alMapGetOr(m, key, 0)
	if (v > 0) {
		return result.some(v)
	} else {
		return result.none()
	}
}

// Routes a JobReq exhaustively using Wave-T18A structural record patterns and an :opt default.
// local
func routeJob(q JobReq) int64 {
	__xar_t18_tmp183 := q
	if (func(x any) bool { switch m := x.(type) { case map[any]any: return m != nil; case *map[any]any: return m != nil && *m != nil; case map[AlSym]any: return m != nil; case *map[AlSym]any: return m != nil && *m != nil; default: return false } }(__xar_t18_tmp183) &&
		(func(m any, k any) bool { switch mp := m.(type) { case map[any]any: _, ok := mp[k]; return ok; case *map[any]any: if mp == nil || *mp == nil { return false }; _, ok := (*mp)[k]; return ok; case map[AlSym]any: ks, ok := k.(AlSym); if !ok { return false }; _, ok = mp[ks]; return ok; case *map[AlSym]any: if mp == nil || *mp == nil { return false }; ks, ok := k.(AlSym); if !ok { return false }; _, ok = (*mp)[ks]; return ok; default: return false } }(__xar_t18_tmp183, alSym(":kind")) &&
			alEqual(func(m any, k any) any { switch mp := m.(type) { case map[any]any: return mp[k]; case *map[any]any: if mp == nil || *mp == nil { return nil }; return (*mp)[k]; case map[AlSym]any: ks, ok := k.(AlSym); if !ok { return nil }; return mp[ks]; case *map[AlSym]any: if mp == nil || *mp == nil { return nil }; ks, ok := k.(AlSym); if !ok { return nil }; return (*mp)[ks]; default: return nil } }(__xar_t18_tmp183, alSym(":kind")), "GET")) &&
		func(m any, k any) bool { switch mp := m.(type) { case map[any]any: _, ok := mp[k]; return ok; case *map[any]any: if mp == nil || *mp == nil { return false }; _, ok := (*mp)[k]; return ok; case map[AlSym]any: ks, ok := k.(AlSym); if !ok { return false }; _, ok = mp[ks]; return ok; case *map[AlSym]any: if mp == nil || *mp == nil { return false }; ks, ok := k.(AlSym); if !ok { return false }; _, ok = (*mp)[ks]; return ok; default: return false } }(__xar_t18_tmp183, alSym(":path")) &&
		(func(m any) int { switch mp := m.(type) { case map[any]any: return len(mp); case *map[any]any: if mp == nil || *mp == nil { return -1 }; return len(*mp); case map[AlSym]any: return len(mp); case *map[AlSym]any: if mp == nil || *mp == nil { return -1 }; return len(*mp); default: return -1 } }(__xar_t18_tmp183) == (func() int { if func(m any, k any) bool { switch mp := m.(type) { case map[any]any: _, ok := mp[k]; return ok; case *map[any]any: if mp == nil || *mp == nil { return false }; _, ok := (*mp)[k]; return ok; case map[AlSym]any: ks, ok := k.(AlSym); if !ok { return false }; _, ok = mp[ks]; return ok; case *map[AlSym]any: if mp == nil || *mp == nil { return false }; ks, ok := k.(AlSym); if !ok { return false }; _, ok = (*mp)[ks]; return ok; default: return false } }(__xar_t18_tmp183, alSym(":timeout")) { return 1 }; return 0 }() + (1) + (1)))) {
		__xar_t18_tmp184 := alNarrow[int64](func() any { if func(m any, k any) bool { switch mp := m.(type) { case map[any]any: _, ok := mp[k]; return ok; case *map[any]any: if mp == nil || *mp == nil { return false }; _, ok := (*mp)[k]; return ok; case map[AlSym]any: ks, ok := k.(AlSym); if !ok { return false }; _, ok = mp[ks]; return ok; case *map[AlSym]any: if mp == nil || *mp == nil { return false }; ks, ok := k.(AlSym); if !ok { return false }; _, ok = (*mp)[ks]; return ok; default: return false } }(__xar_t18_tmp183, alSym(":timeout")) { return func(m any, k any) any { switch mp := m.(type) { case map[any]any: return mp[k]; case *map[any]any: if mp == nil || *mp == nil { return nil }; return (*mp)[k]; case map[AlSym]any: ks, ok := k.(AlSym); if !ok { return nil }; return mp[ks]; case *map[AlSym]any: if mp == nil || *mp == nil { return nil }; ks, ok := k.(AlSym); if !ok { return nil }; return (*mp)[ks]; default: return nil } }(__xar_t18_tmp183, alSym(":timeout")) }; return 5000 }())
		p := func(x any) string { if p, ok := x.(*string); ok && p != nil { return *p }; return x.(string) }(func(m any, k any) any { switch mp := m.(type) { case map[any]any: return mp[k]; case *map[any]any: if mp == nil || *mp == nil { return nil }; return (*mp)[k]; case map[AlSym]any: ks, ok := k.(AlSym); if !ok { return nil }; return mp[ks]; case *map[AlSym]any: if mp == nil || *mp == nil { return nil }; ks, ok := k.(AlSym); if !ok { return nil }; return (*mp)[ks]; default: return nil } }(__xar_t18_tmp183, alSym(":path")))
		tmo := __xar_t18_tmp184
		return (alLen(p) + tmo)
	} else if (func(x any) bool { switch m := x.(type) { case map[any]any: return m != nil; case *map[any]any: return m != nil && *m != nil; case map[AlSym]any: return m != nil; case *map[AlSym]any: return m != nil && *m != nil; default: return false } }(__xar_t18_tmp183) &&
		func(m any, k any) bool { switch mp := m.(type) { case map[any]any: _, ok := mp[k]; return ok; case *map[any]any: if mp == nil || *mp == nil { return false }; _, ok := (*mp)[k]; return ok; case map[AlSym]any: ks, ok := k.(AlSym); if !ok { return false }; _, ok = mp[ks]; return ok; case *map[AlSym]any: if mp == nil || *mp == nil { return false }; ks, ok := k.(AlSym); if !ok { return false }; _, ok = (*mp)[ks]; return ok; default: return false } }(__xar_t18_tmp183, alSym(":kind")) &&
		func(m any, k any) bool { switch mp := m.(type) { case map[any]any: _, ok := mp[k]; return ok; case *map[any]any: if mp == nil || *mp == nil { return false }; _, ok := (*mp)[k]; return ok; case map[AlSym]any: ks, ok := k.(AlSym); if !ok { return false }; _, ok = mp[ks]; return ok; case *map[AlSym]any: if mp == nil || *mp == nil { return false }; ks, ok := k.(AlSym); if !ok { return false }; _, ok = (*mp)[ks]; return ok; default: return false } }(__xar_t18_tmp183, alSym(":path")) &&
		(func(m any) int { switch mp := m.(type) { case map[any]any: return len(mp); case *map[any]any: if mp == nil || *mp == nil { return -1 }; return len(*mp); case map[AlSym]any: return len(mp); case *map[AlSym]any: if mp == nil || *mp == nil { return -1 }; return len(*mp); default: return -1 } }(__xar_t18_tmp183) == (func() int { if func(m any, k any) bool { switch mp := m.(type) { case map[any]any: _, ok := mp[k]; return ok; case *map[any]any: if mp == nil || *mp == nil { return false }; _, ok := (*mp)[k]; return ok; case map[AlSym]any: ks, ok := k.(AlSym); if !ok { return false }; _, ok = mp[ks]; return ok; case *map[AlSym]any: if mp == nil || *mp == nil { return false }; ks, ok := k.(AlSym); if !ok { return false }; _, ok = (*mp)[ks]; return ok; default: return false } }(__xar_t18_tmp183, alSym(":timeout")) { return 1 }; return 0 }() + (1) + (1)))) {
		k := func(x any) string { if p, ok := x.(*string); ok && p != nil { return *p }; return x.(string) }(func(m any, k any) any { switch mp := m.(type) { case map[any]any: return mp[k]; case *map[any]any: if mp == nil || *mp == nil { return nil }; return (*mp)[k]; case map[AlSym]any: ks, ok := k.(AlSym); if !ok { return nil }; return mp[ks]; case *map[AlSym]any: if mp == nil || *mp == nil { return nil }; ks, ok := k.(AlSym); if !ok { return nil }; return (*mp)[ks]; default: return nil } }(__xar_t18_tmp183, alSym(":kind")))
		return alLen(k)
	} else {
		panic("Match failure")
	}
}

// Summarizes an EventPayload exhaustively via nil, (: p T) type patterns, and an open record pattern.
// local
func describePayload(v EventPayload) int64 {
	__xar_t18_tmp183 := v
	if func(x any) bool { switch p := x.(type) { case nil: return true; case bool: return !p; case *int64: return p == nil; case *int: return p == nil; case *float64: return p == nil; case *string: return p == nil; case *bool: return p == nil || !*p; case *AlSym: return p == nil; case *map[any]any: return p == nil; default: return false } }(__xar_t18_tmp183) {
		return 0
	} else if func(x any) bool { switch n := x.(type) { case int64: return n >= -(int64(1)<<60) && n < (int64(1)<<60); case int: m := int64(n); return m >= -(int64(1)<<60) && m < (int64(1)<<60); case *int64: return n != nil && *n >= -(int64(1)<<60) && *n < (int64(1)<<60); default: return false } }(__xar_t18_tmp183) {
		n := alNarrow[int64](__xar_t18_tmp183)
		return n
	} else if func(x any) bool { switch s := x.(type) { case AlSym: return true; case *AlSym: return s != nil; case bool: return s; case *bool: return s != nil && *s; default: return false } }(__xar_t18_tmp183) {
		tag := __xar_t18_tmp183
		return alLen(alStr(tag))
	} else if (func(x any) bool { switch m := x.(type) { case map[any]any: return m != nil; case *map[any]any: return m != nil && *m != nil; case map[AlSym]any: return m != nil; case *map[AlSym]any: return m != nil && *m != nil; default: return false } }(__xar_t18_tmp183) &&
		func(m any, k any) bool { switch mp := m.(type) { case map[any]any: _, ok := mp[k]; return ok; case *map[any]any: if mp == nil || *mp == nil { return false }; _, ok := (*mp)[k]; return ok; case map[AlSym]any: ks, ok := k.(AlSym); if !ok { return false }; _, ok = mp[ks]; return ok; case *map[AlSym]any: if mp == nil || *mp == nil { return false }; ks, ok := k.(AlSym); if !ok { return false }; _, ok = (*mp)[ks]; return ok; default: return false } }(__xar_t18_tmp183, alSym(":path"))) {
		p := func(m any, k any) any { switch mp := m.(type) { case map[any]any: return mp[k]; case *map[any]any: if mp == nil || *mp == nil { return nil }; return (*mp)[k]; case map[AlSym]any: ks, ok := k.(AlSym); if !ok { return nil }; return mp[ks]; case *map[AlSym]any: if mp == nil || *mp == nil { return nil }; ks, ok := k.(AlSym); if !ok { return nil }; return (*mp)[ks]; default: return nil } }(__xar_t18_tmp183, alSym(":path"))
		return alLen(p)
	} else {
		panic("Match failure")
	}
}

// Exercises Wave-T18A record patterns, :opt defaults, typed union match, and if-some/when-some/if-match.
// local
func demoT18a(scores ScoreMap) []DemoAtom {
	var getDflt JobReq = map[any]any{alSym(":kind"): "GET", alSym(":path"): "/jobs"}
	var getFast JobReq = map[any]any{alSym(":kind"): "GET", alSym(":path"): "/jobs", alSym(":timeout"): 75}
	var postReq JobReq = map[any]any{alSym(":kind"): "POST", alSym(":path"): "/jobs"}
	var pNil EventPayload = nil
	var pInt EventPayload = 17
	var pSym EventPayload = alSym("hello")
	var pReq EventPayload = getDflt
	rDflt := routeJob(getDflt)
	rFast := routeJob(getFast)
	rPost := routeJob(postReq)
	uSum := ((describePayload(pNil) + describePayload(pInt)) + (describePayload(pSym) + describePayload(pReq)))
	isChain := func() any {
		__xar_t18_tmp183 := lookupPos(scores, "alpha")
		__xar_t18_tmp184 := func() any {
			if func(x any) bool { switch p := x.(type) { case nil: return true; case bool: return !p; case *int64: return p == nil; case *int: return p == nil; case *float64: return p == nil; case *string: return p == nil; case *bool: return p == nil || !*p; case *AlSym: return p == nil; case *map[any]any: return p == nil; default: return false } }(__xar_t18_tmp183) {
				return nil
			} else {
				x := __xar_t18_tmp183
				return safeHalf(x)
			}
		}()
		if func(x any) bool { switch p := x.(type) { case nil: return true; case bool: return !p; case *int64: return p == nil; case *int: return p == nil; case *float64: return p == nil; case *string: return p == nil; case *bool: return p == nil || !*p; case *AlSym: return p == nil; case *map[any]any: return p == nil; default: return false } }(__xar_t18_tmp184) {
			return 0
		} else {
			y := __xar_t18_tmp184
			x := __xar_t18_tmp183
			return (x + y)
		}
	}()
	wsHit := func() any {
		__xar_t18_tmp183 := lookupPos(scores, "alpha")
		if func(x any) bool { switch p := x.(type) { case nil: return true; case bool: return !p; case *int64: return p == nil; case *int: return p == nil; case *float64: return p == nil; case *string: return p == nil; case *bool: return p == nil || !*p; case *AlSym: return p == nil; case *map[any]any: return p == nil; default: return false } }(__xar_t18_tmp183) {
			return nil
		} else {
			x := __xar_t18_tmp183
			return (x + 2)
		}
	}()
	imRec := func() any {
		__xar_t18_tmp183 := getDflt
		if (func(x any) bool { switch m := x.(type) { case map[any]any: return m != nil; case *map[any]any: return m != nil && *m != nil; case map[AlSym]any: return m != nil; case *map[AlSym]any: return m != nil && *m != nil; default: return false } }(__xar_t18_tmp183) &&
			(func(m any, k any) bool { switch mp := m.(type) { case map[any]any: _, ok := mp[k]; return ok; case *map[any]any: if mp == nil || *mp == nil { return false }; _, ok := (*mp)[k]; return ok; case map[AlSym]any: ks, ok := k.(AlSym); if !ok { return false }; _, ok = mp[ks]; return ok; case *map[AlSym]any: if mp == nil || *mp == nil { return false }; ks, ok := k.(AlSym); if !ok { return false }; _, ok = (*mp)[ks]; return ok; default: return false } }(__xar_t18_tmp183, alSym(":kind")) &&
				alEqual(func(m any, k any) any { switch mp := m.(type) { case map[any]any: return mp[k]; case *map[any]any: if mp == nil || *mp == nil { return nil }; return (*mp)[k]; case map[AlSym]any: ks, ok := k.(AlSym); if !ok { return nil }; return mp[ks]; case *map[AlSym]any: if mp == nil || *mp == nil { return nil }; ks, ok := k.(AlSym); if !ok { return nil }; return (*mp)[ks]; default: return nil } }(__xar_t18_tmp183, alSym(":kind")), "GET"))) {
			__xar_t18_tmp184 := alNarrow[int64](func() any { if func(m any, k any) bool { switch mp := m.(type) { case map[any]any: _, ok := mp[k]; return ok; case *map[any]any: if mp == nil || *mp == nil { return false }; _, ok := (*mp)[k]; return ok; case map[AlSym]any: ks, ok := k.(AlSym); if !ok { return false }; _, ok = mp[ks]; return ok; case *map[AlSym]any: if mp == nil || *mp == nil { return false }; ks, ok := k.(AlSym); if !ok { return false }; _, ok = (*mp)[ks]; return ok; default: return false } }(__xar_t18_tmp183, alSym(":timeout")) { return func(m any, k any) any { switch mp := m.(type) { case map[any]any: return mp[k]; case *map[any]any: if mp == nil || *mp == nil { return nil }; return (*mp)[k]; case map[AlSym]any: ks, ok := k.(AlSym); if !ok { return nil }; return mp[ks]; case *map[AlSym]any: if mp == nil || *mp == nil { return nil }; ks, ok := k.(AlSym); if !ok { return nil }; return (*mp)[ks]; default: return nil } }(__xar_t18_tmp183, alSym(":timeout")) }; return 250 }())
			tmo := __xar_t18_tmp184
			return tmo
		} else {
			return 0
		}
	}()
	imTy := func() any {
		__xar_t18_tmp183 := pInt
		if func(x any) bool { switch n := x.(type) { case int64: return n >= -(int64(1)<<60) && n < (int64(1)<<60); case int: m := int64(n); return m >= -(int64(1)<<60) && m < (int64(1)<<60); case *int64: return n != nil && *n >= -(int64(1)<<60) && *n < (int64(1)<<60); default: return false } }(__xar_t18_tmp183) {
			n := alNarrow[int64](__xar_t18_tmp183)
			return (n * 2)
		} else {
			return 0
		}
	}()
	return []any{
		alSym("t18a"),
		alSym("route-dflt"),
		rDflt,
		alSym("route-fast"),
		rFast,
		alSym("route-post"),
		rPost,
		alSym("union-sum"),
		uSum,
		alSym("if-some"),
		isChain,
		alSym("when-some"),
		scoreOr(wsHit, 0),
		alSym("if-match-rec"),
		imRec,
		alSym("if-match-ty"),
		imTy,
	}
}

// Widens any DemoAtom value uniformly so heterogeneous summary rows check under --strict-types.
// local
func da(x DemoAtom) DemoAtom {
	return x
}

// Exercises all 15 standard macros from lib/macros.aln alongside compiler-native newtype and typed forms.
func demo() []DemoRow {
	var scores ScoreMap = map[any]any{"alpha": 10, "beta": 0}
	a := when((3 > 2), 10, 11)
	b := unless(nil, 22)
	c := ifLet(v(lookupPos(scores, "alpha")), (v * 3), 0)
	d := whenLet(v(lookupPos(scores, "alpha")), (v + 5))
	e := to(3, 4, dbl)
	f := doto([]any{1, 2}, car(), cdr())
	g := letOk(
		x(parsePositive(7))(y(parsePositive((parseOutI64(x) + 3)))),
		alCons(alSym("ok"), (parseOutI64(y) * 2)),
	)
	h := condLet(
		v(lookupPos(scores, "beta"), (v + 100)),
		v(lookupPos(scores, "alpha"), (v + 5)),
		else_(0),
	)
	i := someTo(scores, lookupPos("alpha"), safeHalf, inc)
	j := someTo(scores, lookupPos("beta"), safeHalf, inc)
	k := asTo(3, n, (n + 7), (n * 2), (100 - n))
	l := condTo(10, (2 > 1), 5, (2 < 1), 99, true, dbl)
	m := andLetStar((x(lookupPos(scores, "alpha")))(y(safeHalf(x))), (x + y))
	nt := int64(Score(42))
	lr := letResult(x(checkPosRes(7))(y(checkPosRes((x + 3)))), result.ok((y * 2)))
	ls := letSome((x(lookupPosOpt(scores, "alpha")))(y(result.some(5))), result.some((x + y)))
	dw := doWith(
		result.optionAndThen,
		(x(lookupPosOpt(scores, "alpha")))(_(result.some(0)), y(result.some(2))),
		result.some((x * y)),
	)
	card := makeScoreCard("alpha", lookupPos(scores, "alpha"))
	boosted := applyScore(
		func(x int64) int64 {
			return (x + 1)
		},
		alAt(card, 1),
	)
	splitSum := func() any {
		q, r := splitScore(boosted)
		return (q + r)
	}()
	var r1 []DemoAtom = []any{
		da(alSym("when")),
		da(a),
		da(alSym("unless")),
		da(b),
		da(alSym("if-let")),
		da(c),
		da(alSym("when-let")),
		da(d),
	}
	var r2 []DemoAtom = []any{alSym("thread"), e, alSym("doto"), f, alSym("let-ok"), g, alSym("cond-let"), h}
	var r3 []DemoAtom = []any{
		da(alSym("some-ok")),
		da(i),
		da(alSym("some-nil")),
		da(j),
		da(alSym("as")),
		da(k),
		da(alSym("cond")),
		da(l),
		da(alSym("and-let")),
		da(m),
	}
	var r4 []DemoAtom = []any{
		da(alSym("newtype")),
		da(nt),
		da(alSym("let-result")),
		da(result.resultUnwrapOr(lr, 0)),
		da(alSym("let-some")),
		da(result.optionUnwrapOr(ls, 0)),
		da(alSym("do-with")),
		da(result.optionUnwrapOr(dw, 0)),
	}
	var r5 []DemoAtom = []any{
		alSym("card-label"),
		alAt(card, 0),
		alSym("boosted"),
		boosted,
		alSym("split-sum"),
		splitSum,
	}
	var r6 []DemoAtom = demoT18a(scores)
	return []any{alSym("macros-ok"), r1, r2, r3, r4, r5, r6}
}

