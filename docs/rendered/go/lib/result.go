// [Alien pure view (go) | 17 fns, 2 structs | 6 effectful]
package result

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
func alInt(x any) int64 {
	switch v := x.(type) {
	case int64:
		return v
	case int:
		return int64(v)
	case float64:
		return int64(v)
	case string:
		var n int64
		neg := false
		i := 0
		if i < len(v) && v[i] == '-' { neg = true; i++ }
		for ; i < len(v) && v[i] >= '0' && v[i] <= '9'; i++ { n = n*10 + int64(v[i]-'0') }
		if neg { return -n }
		return n
	default:
		return 0
	}
}
func alHead(x any) any { return x.(AlPair).Head }
func alHas(m any, k any) bool { if mp, ok := m.(map[any]any); ok { _, ok := mp[k]; return ok }; panic("map-has: expected map") }

// module result

// export: option, none, some, option-p, none-p, some-p, some-val, result, ok, err, result-p, ok-p, err-p, ok-val, err-err, option-unwrap-or, option-map, option-and-then, option-or, result-unwrap-or, result-map, result-map-err, result-and-then, result-or-else, result-to-option, option-to-result, map-get-opt, vec-get-opt, pvec-get-opt, list-head-opt, from-try, parse-lisp-result

// Optional value ADT representing either absence (`None`) or a present payload (`Some`).
type Option[A any] interface {
	isOption()
}

type None[A any] struct{}

func (None[A]) isOption() {}

type Some[A any] struct {
	Val A
}

func (Some[A]) isOption() {}

// Fallible outcome ADT representing either a success value (`Ok`) or an error payload (`Err`).
type Result[Ok any, Err any] interface {
	isResult()
}

type Ok[Ok any, Err any] struct {
	Val Ok
}

func (Ok[Ok, Err]) isResult() {}

type Err[Ok any, Err any] struct {
	Err Err
}

func (Err[Ok, Err]) isResult() {}

// Extracts the payload from Some or yields the fallback on None without raising.
func optionUnwrapOr[A any](o Option[A], default_ A) A {
	__xar_m := o
	if _, ok := __xar_m.(None[A]); ok {
		return default_
	}
	if __xar_v, ok := __xar_m.(Some[A]); ok {
		v := __xar_v.Val
		_ = v
		return v
	}
	panic("non-exhaustive")
}

// Transforms a Some payload with a unary function (propagating its effects) while preserving None.
// !caps: !e
func optionMap[A any, B any](o Option[A], f func(A) B) Option[B] {
	__xar_m := o
	if _, ok := __xar_m.(None[A]); ok {
		return None[B]{}
	}
	if __xar_v, ok := __xar_m.(Some[A]); ok {
		v := __xar_v.Val
		_ = v
		return Some[B]{Val: f(v)}
	}
	panic("non-exhaustive")
}

// Chains a fallible Option-returning step over Some (propagating its effects), short-circuiting on None.
// !caps: !e
func optionAndThen[A any, B any](o Option[A], f func(A) Option[B]) Option[B] {
	__xar_m := o
	if _, ok := __xar_m.(None[A]); ok {
		return None[B]{}
	}
	if __xar_v, ok := __xar_m.(Some[A]); ok {
		v := __xar_v.Val
		_ = v
		return f(v)
	}
	panic("non-exhaustive")
}

// Returns the primary Option when present, falling back to an alternative Option on None.
func optionOr[A any](o Option[A], alt Option[A]) Option[A] {
	__xar_m := o
	if _, ok := __xar_m.(None[A]); ok {
		return alt
	}
	if _, ok := __xar_m.(Some[A]); ok {
		return o
	}
	panic("non-exhaustive")
}

// Extracts the payload from Ok or yields the fallback on Err without raising.
func resultUnwrapOr[Ok any, Err any](r Result[Ok, Err], default_ Ok) Ok {
	__xar_m := r
	if __xar_v, ok := __xar_m.(Ok[Ok, Err]); ok {
		v := __xar_v.Val
		_ = v
		return v
	}
	if _, ok := __xar_m.(Err[Ok, Err]); ok {
		return default_
	}
	panic("non-exhaustive")
}

// Transforms an Ok payload with a unary function (propagating its effects) while re-wrapping Err unchanged.
// !caps: !e
func resultMap[Ok any, Ok2 any, Err any](r Result[Ok, Err], f func(Ok) Ok2) Result[Ok2, Err] {
	__xar_m := r
	if __xar_v, ok := __xar_m.(Ok[Ok, Err]); ok {
		v := __xar_v.Val
		_ = v
		return Ok[Ok2, Err]{Val: f(v)}
	}
	if __xar_v, ok := __xar_m.(Err[Ok, Err]); ok {
		e := __xar_v.Err
		_ = e
		return Err[Ok2, Err]{Err: e}
	}
	panic("non-exhaustive")
}

// Transforms an Err payload with a unary function (propagating its effects) while re-wrapping Ok unchanged.
// !caps: !e
func resultMapErr[Ok any, Err any, Err2 any](r Result[Ok, Err], f func(Err) Err2) Result[Ok, Err2] {
	__xar_m := r
	if __xar_v, ok := __xar_m.(Ok[Ok, Err]); ok {
		v := __xar_v.Val
		_ = v
		return Ok[Ok, Err2]{Val: v}
	}
	if __xar_v, ok := __xar_m.(Err[Ok, Err]); ok {
		e := __xar_v.Err
		_ = e
		return Err[Ok, Err2]{Err: f(e)}
	}
	panic("non-exhaustive")
}

// Chains a fallible Result-returning step over Ok (propagating its effects), short-circuiting and re-wrapping Err.
// !caps: !e
func resultAndThen[Ok any, Ok2 any, Err any](r Result[Ok, Err], f func(Ok) Result[Ok2, Err]) Result[Ok2, Err] {
	__xar_m := r
	if __xar_v, ok := __xar_m.(Ok[Ok, Err]); ok {
		v := __xar_v.Val
		_ = v
		return f(v)
	}
	if __xar_v, ok := __xar_m.(Err[Ok, Err]); ok {
		e := __xar_v.Err
		_ = e
		return Err[Ok2, Err]{Err: e}
	}
	panic("non-exhaustive")
}

// Recovers from Err with an effect-polymorphic callback, preserving a successful payload unchanged.
// !caps: !e
func resultOrElse[Ok any, Err any, Err2 any](r Result[Ok, Err], f func(Err) Result[Ok, Err2]) Result[Ok, Err2] {
	__xar_m := r
	if __xar_v, ok := __xar_m.(Ok[Ok, Err]); ok {
		v := __xar_v.Val
		_ = v
		return Ok[Ok, Err2]{Val: v}
	}
	if __xar_v, ok := __xar_m.(Err[Ok, Err]); ok {
		e := __xar_v.Err
		_ = e
		return f(e)
	}
	panic("non-exhaustive")
}

// Converts Ok to Some and discards any Err payload as None.
func resultToOption[Ok any, Err any](r Result[Ok, Err]) Option[Ok] {
	__xar_m := r
	if __xar_v, ok := __xar_m.(Ok[Ok, Err]); ok {
		v := __xar_v.Val
		_ = v
		return Some[Ok]{Val: v}
	}
	if __xar_v, ok := __xar_m.(Err[Ok, Err]); ok {
		_e := __xar_v.Err
		_ = _e
		return None[Ok]{}
	}
	panic("non-exhaustive")
}

// Promotes an Option into a Result, supplying the given error value when absent.
func optionToResult[A any, Err any](o Option[A], e Err) Result[A, Err] {
	__xar_m := o
	if _, ok := __xar_m.(None[A]); ok {
		return Err[A, Err]{Err: e}
	}
	if __xar_v, ok := __xar_m.(Some[A]); ok {
		v := __xar_v.Val
		_ = v
		return Ok[A, Err]{Val: v}
	}
	panic("non-exhaustive")
}

// Safe map lookup returning Some even when the stored value is nil, or None if absent;
// uses one HAMT lookup on the common non-nil hit path and re-probes only on nil.
func mapGetOpt[K any, V any](m map[K]V, key K) Option[V] {
	val := m[key]
	if ((!(val == nil)) || alHas(m, key)) {
		return Some[V]{Val: val}
	} else {
		return None[V]{}
	}
}

// Checks a generic index without narrowing exact BigInts to fixnums at the function boundary.
func vecGetOpt[A any, Index any](v []A, i Index) Option[A] {
	if (numberp(i) == nil) {
		panic("vec-get-opt: expected integer index")
	} else {
		n := alLen(v)
		pos := alInt(i)
		idx := func() any { if (pos < 0) { return (pos + n) }; return pos }()
		if ((idx < 0) || (idx >= n)) {
			return None[A]{}
		} else {
			return Some[A]{Val: alVecRef(v, idx)}
		}
	}
}

// Safe persistent-vector lookup supporting negative and BigInt indices; errors on non-integer index.
// Calls the stdlib's private xa-pvec-len / xa-pvec-ref so a user pvec-len / pvec-ref override cannot hijack it.
func pvecGetOpt[A any, Index any](pv []A, i Index) Option[A] {
	if (numberp(i) == nil) {
		panic("pvec-get-opt: expected integer index")
	} else {
		n := xaPvecLen(pv)
		pos := alInt(i)
		idx := func() any { if (pos < 0) { return (pos + n) }; return pos }()
		if ((idx < 0) || (idx >= n)) {
			return None[A]{}
		} else {
			return Some[A]{Val: xaPvecRef(pv, idx)}
		}
	}
}

// Safe list head extraction returning Some on pairs (including nil car) and None on nil.
func listHeadOpt[A any](xs []A) Option[A] {
	if pairp(xs) {
		return Some[A]{Val: alHead(xs)}
	} else {
		return None[A]{}
	}
}

// Adapts a runtime #(ok v) / #(err msg) try-vector into Result, returning Err on malformed inputs.
// The input stays an unconstrained type parameter so any runtime value still reaches the Err path
// instead of a parameter type guard, and the Ok payload type b is chosen by the caller's context.
func fromTry[A any, B any](r A) Result[B, string] {
	if (vecp(r) && (alLen(r) == 2)) {
		tag := alVecRef(r, 0)
		if alEq(tag, alSym("ok")) {
			k := 1
			return Ok[B, string]{Val: alVecRef([]any{0, alVecRef(r, 1)}, k)}
		} else if alEq(tag, alSym("err")) {
			payload := alVecRef(r, 1)
			return Err[B, string]{Err: func() any { if stringp(payload) { return payload }; return formatSexp(payload) }()}
		} else {
			return Err[B, string]{Err: "from-try: invalid try result"}
		}
	} else {
		return Err[B, string]{Err: "from-try: invalid try result"}
	}
}

// Pure S-expression parser returning Ok forms or Err message without requiring !try; calls the stdlib's
// private reader core so a user try-parse-lisp override cannot hijack it. The form payload stays generic.
func parseLispResult[A any](src string) Result[A, string] {
	return fromTry(xaStdParseLispTry(src))
}

