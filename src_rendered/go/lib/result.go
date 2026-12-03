// [Alien pure view (go) | 16 fns, 2 structs | 0 effectful]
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
	case map[any]any:
		return int64(len(x))
	default:
		return 0
	}
}
func alHead(x any) any { return x.(AlPair).Head }
func alGet(m map[any]any, k any) any { return m[k] }
func alHas(m map[any]any, k any) bool { _, ok := m[k]; return ok }

// module result

// export: option, none, some, option-p, none-p, some-p, some-val, result, ok, err, result-p, ok-p, err-p, ok-val, err-err, option-unwrap-or, option-map, option-and-then, option-or, result-unwrap-or, result-map, result-map-err, result-and-then, result-to-option, option-to-result, map-get-opt, vec-get-opt, pvec-get-opt, list-head-opt, from-try, parse-lisp-result

type Option[A any] interface {
	isOption()
}

type None[A any] struct{}

func (None[A]) isOption() {}

type Some[A any] struct {
	Val A
}

func (Some[A]) isOption() {}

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
	if func() bool { _, ok := __xar_m.(None); return ok }() {
		return default_
	} else if func() bool { _, ok := __xar_m.(Some); return ok }() {
		v := __xar_m.(Some).Val
		return v
	} else {
		return nil
	}
}

// Transforms a Some payload with a pure unary function while preserving None.
func optionMap[A any, B any](o Option[A], f func(A) B) Option[B] {
	__xar_m := o
	if func() bool { _, ok := __xar_m.(None); return ok }() {
		return None{}
	} else if func() bool { _, ok := __xar_m.(Some); return ok }() {
		v := __xar_m.(Some).Val
		return Some{Val: f(v)}
	} else {
		return nil
	}
}

// Chains a fallible Option-returning step over Some, short-circuiting on None.
func optionAndThen[A any, B any](o Option[A], f func(A) Option[B]) Option[B] {
	__xar_m := o
	if func() bool { _, ok := __xar_m.(None); return ok }() {
		return None{}
	} else if func() bool { _, ok := __xar_m.(Some); return ok }() {
		v := __xar_m.(Some).Val
		return f(v)
	} else {
		return nil
	}
}

// Returns the primary Option when present, falling back to an alternative Option on None.
func optionOr[A any](o Option[A], alt Option[A]) Option[A] {
	__xar_m := o
	if func() bool { _, ok := __xar_m.(None); return ok }() {
		return alt
	} else if func() bool { _, ok := __xar_m.(Some); return ok }() {
		return o
	} else {
		return nil
	}
}

// Extracts the payload from Ok or yields the fallback on Err without raising.
func resultUnwrapOr[Ok any, Err any](r Result[Ok, Err], default_ Ok) Ok {
	__xar_m := r
	if func() bool { _, ok := __xar_m.(Ok); return ok }() {
		v := __xar_m.(Ok).Val
		return v
	} else if func() bool { _, ok := __xar_m.(Err); return ok }() {
		_e := __xar_m.(Err).Err
		return default_
	} else {
		return nil
	}
}

// Transforms an Ok payload with a pure unary function while re-wrapping Err unchanged.
func resultMap[Ok any, Ok2 any, Err any](r Result[Ok, Err], f func(Ok) Ok2) Result[Ok2, Err] {
	__xar_m := r
	if func() bool { _, ok := __xar_m.(Ok); return ok }() {
		v := __xar_m.(Ok).Val
		return Ok{Val: f(v)}
	} else if func() bool { _, ok := __xar_m.(Err); return ok }() {
		e := __xar_m.(Err).Err
		return Err{Err: e}
	} else {
		return nil
	}
}

// Transforms an Err payload with a pure unary function while re-wrapping Ok unchanged.
func resultMapErr[Ok any, Err any, Err2 any](r Result[Ok, Err], f func(Err) Err2) Result[Ok, Err2] {
	__xar_m := r
	if func() bool { _, ok := __xar_m.(Ok); return ok }() {
		v := __xar_m.(Ok).Val
		return Ok{Val: v}
	} else if func() bool { _, ok := __xar_m.(Err); return ok }() {
		e := __xar_m.(Err).Err
		return Err{Err: f(e)}
	} else {
		return nil
	}
}

// Chains a fallible Result-returning step over Ok, short-circuiting and re-wrapping Err.
func resultAndThen[Ok any, Ok2 any, Err any](r Result[Ok, Err], f func(Ok) Result[Ok2, Err]) Result[Ok2, Err] {
	__xar_m := r
	if func() bool { _, ok := __xar_m.(Ok); return ok }() {
		v := __xar_m.(Ok).Val
		return f(v)
	} else if func() bool { _, ok := __xar_m.(Err); return ok }() {
		e := __xar_m.(Err).Err
		return Err{Err: e}
	} else {
		return nil
	}
}

// Converts Ok to Some and discards any Err payload as None.
func resultToOption[Ok any, Err any](r Result[Ok, Err]) Option[Ok] {
	__xar_m := r
	if func() bool { _, ok := __xar_m.(Ok); return ok }() {
		v := __xar_m.(Ok).Val
		return Some{Val: v}
	} else if func() bool { _, ok := __xar_m.(Err); return ok }() {
		_e := __xar_m.(Err).Err
		return None{}
	} else {
		return nil
	}
}

// Promotes an Option into a Result, supplying the given error value when absent.
func optionToResult[A any, Err any](o Option[A], e Err) Result[A, Err] {
	__xar_m := o
	if func() bool { _, ok := __xar_m.(None); return ok }() {
		return Err{Err: e}
	} else if func() bool { _, ok := __xar_m.(Some); return ok }() {
		v := __xar_m.(Some).Val
		return Ok{Val: v}
	} else {
		return nil
	}
}

// Safe map lookup returning Some even when the stored value is nil, or None if absent.
func mapGetOpt[K any, V any](m map[K]V, key K) Option[V] {
	if alHas(m, key) {
		return Some{Val: alGet(m, key)}
	} else {
		return None{}
	}
}

// Safe vector lookup supporting negative and arbitrary-precision indices; errors on non-integer index.
func vecGetOpt[A any](v []A, i any) Option[A] {
	if (numberp(i) == nil) {
		panic("vec-get-opt: expected integer index")
	} else {
		n := alLen(v)
		idx := func() any { if (i < 0) { return (i + n) }; return i }()
		if ((idx < 0) || (idx >= n)) {
			return None{}
		} else {
			return Some{Val: alVecRef(v, idx)}
		}
	}
}

// Safe persistent-vector lookup supporting negative and BigInt indices; errors on non-integer index.
// Calls the stdlib's private xa-pvec-len / xa-pvec-ref so a user pvec-len / pvec-ref override cannot hijack it.
func pvecGetOpt[A any](pv []A, i any) Option[A] {
	if (numberp(i) == nil) {
		panic("pvec-get-opt: expected integer index")
	} else {
		n := xaPvecLen(pv)
		idx := func() any { if (i < 0) { return (i + n) }; return i }()
		if ((idx < 0) || (idx >= n)) {
			return None{}
		} else {
			return Some{Val: xaPvecRef(pv, idx)}
		}
	}
}

// Safe list head extraction returning Some on pairs (including nil car) and None on nil.
func listHeadOpt[A any](xs []A) Option[A] {
	if pairp(xs) {
		return Some{Val: alHead(xs)}
	} else {
		return None{}
	}
}

// Adapts a runtime #(ok v) / #(err msg) try-vector into Result, returning Err on malformed inputs.
func fromTry(r any) Result[any, string] {
	if (vecp(r) && (alLen(r) == 2)) {
		tag := alVecRef(r, 0)
		payload := alVecRef(r, 1)
		if alEq(tag, alSym("ok")) {
			return Ok{Val: payload}
		} else if alEq(tag, alSym("err")) {
			return Err{Err: func() any { if stringp(payload) { return payload }; return formatSexp(payload) }()}
		} else {
			return Err{Err: "from-try: invalid try result"}
		}
	} else {
		return Err{Err: "from-try: invalid try result"}
	}
}

// Pure S-expression parser returning Ok forms or Err message without requiring !try; calls the stdlib's
// private reader core so a user try-parse-lisp override cannot hijack it.
func parseLispResult(src string) Result[any, string] {
	return fromTry(xaStdParseLispTry(src))
}

